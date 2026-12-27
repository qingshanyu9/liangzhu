extends Node3D
## 《春不尽》祝英台 · 可独立复用的角色表现层。正面 +Z，根节点在脚底。
## 外部 CharacterBody3D 控制位移时调用 locomotion() 和 jump_pose()。

const CHAPTER := 2
const HAIR := preload("res://zyt_ch2/TressSpring.gd")
## 1 为本次调校的强度，0 仅使用文件中的动画。
@export_range(0.,1.,.01) var hair_response := 1.:
    set(value):
        hair_response=clampf(value,0.,1.)
        if _tresses:
            _tresses.set_level(hair_response)
            _tresses.simulate(_live_hair)
var _tresses:SpringBoneSimulator3D
var _live_hair:=false
var _heading_speed:=0.
const CONTACT := preload("res://zyt_ch2/SoleContact.gd")
const PUPPET := false
const INK := preload("res://zyt_ch1/Willow.gdshader")
const WALK_SPEED := 0.57
const RUN_SPEED := 2.65
const SPRINT_SPEED := 4.35
const LOOPING := [&"Idle", &"Run", &"Sprint"]
const TAKEOFF := 0.15
const TOUCHDOWN := 0.80
@export var painted_materials := true:
    set(value):
        painted_materials = value
        if is_node_ready():
            apply_materials()
@export_enum("Idle", "Run", "Sprint", "Jump", "JumpArc") var starting_action := "Idle"
@onready var player: AnimationPlayer = $Model/AnimationPlayer
@onready var skeleton: Skeleton3D = $Model/Skeleton3D
@onready var _display:Node3D=$Model
var _soles:=PackedInt32Array()
var _palms := []
var _stop_blend := 0.0
var _stop_from: StringName = &""
var _ease_from: StringName = &""
var _ease_target: StringName = &""
var _ease_duration := 0.
var _ease_at := 0.

func _ready() -> void:
    for key in LOOPING:
        player.get_animation(key).loop_mode = Animation.LOOP_LINEAR
    apply_materials()
    for side in ["L", "R"]:
        _soles.append(skeleton.find_bone(side+"_Foot"))
        _soles.append(skeleton.find_bone(side+"_ToeBase"))
        var joints := PackedInt32Array()
        for suffix in ["Index1","Mid1","Pinky1","Index2","Thumb1"]:
            joints.append(skeleton.find_bone(side + "_" + suffix))
        _palms.append(joints)
    player.mixer_applied.connect(_ease_opposition)
    play_clip(starting_action, 0.0, true)
    _tresses=HAIR.new()
    _tresses.name="TressSpring"
    skeleton.add_child(_tresses)
    _tresses.prepare(CHAPTER)
    _tresses.set_level(hair_response)
    _tresses.simulate(_live_hair)


# Critical damping for the visible model's heading. The physics capsule, X speed
# and takeoff stay on their own timeline. Δ=π uses the same back turn every time.
func facing_angle(current:float, target:float, dt:float)->float:
    if dt<=0.:return current
    var arc:=angle_difference(current,target)
    if absf(absf(arc)-PI)<.0005:
        arc=PI if sin(current)>0. else -PI
    var omega:float=16.00 if PUPPET else 15.00
    var drift:=(_heading_speed-omega*arc)*dt
    var decay:=exp(-omega*dt)
    _heading_speed=(_heading_speed-omega*drift)*decay
    return current+arc+(drift-arc)*decay

func live_hair(enabled:bool, use_physics:=false)->void:
    ## 实操开启惯性，拖动检视与逐帧拍摄使用可精确复现的烘焙状态。
    if _live_hair!=enabled:_heading_speed=0.
    _live_hair=enabled
    if _tresses:
        skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS if use_physics else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
        _tresses.simulate(enabled)

func _ease_opposition() -> void:
    # 混合过程中的足弓会短暂低于脚底基准面。跟随绣鞋的真实支撑点，
    # 只给显示层补足陷入的高度，角色胶囊体、空中位移与单帧取样保持独立。
    _display.position.y=CONTACT.lift(skeleton,_soles) if player.is_playing() else 0.0
    if _ease_duration>0. and player.assigned_animation==_ease_target:
        var passed:=fposmod(player.current_animation_position-_ease_at+0.000001,player.current_animation_length)
        if passed>=_ease_duration or not player.is_playing():
            _ease_duration=0.
        elif passed>0.00002:
            _crossing(passed/_ease_duration)
    if _stop_blend > 0.0:
        var t := player.current_animation_position / _stop_blend
        if player.assigned_animation != &"Idle" or t >= 1.20 or not player.is_playing():
            _stop_blend = 0.0
        else:
            _open_space(t * ENTRY_BLEND, _stop_from, true)
    # 手指由松握过渡到张开时，拇指先沿掌侧让开食指。反向过渡时最后收拇指。
    # 角度在手掌局部坐标内计算，整段跑步、跳跃和待机的原始关键帧保持不变。
    for joints in _palms:
        var index := skeleton.get_bone_pose_position(joints[0])
        var middle := skeleton.get_bone_pose_position(joints[1])
        var little := skeleton.get_bone_pose_position(joints[2])
        var palm := (index + middle + little).normalized()
        var first := skeleton.get_bone_pose_rotation(joints[0]) * skeleton.get_bone_pose_position(joints[3])
        var angle := rad_to_deg(palm.angle_to(first))
        if angle <= 24.0 or angle >= 57.0:
            continue
        var open := smoothstep(24., 41., angle) * (1. - smoothstep(51.5, 57., angle))
        var axis := palm.cross(index - little).normalized()
        var swing := Quaternion(axis, deg_to_rad(11.0) * open)
        var thumb := skeleton.get_bone_pose_rotation(joints[4])
        skeleton.set_bone_pose_rotation(joints[4], (swing * thumb).normalized())

func apply_materials() -> void:
    # Both paths keep the linear vertex tint on the ribbons, hair and turned hem.
    for mesh in skeleton.find_children("*", "MeshInstance3D", true, false):
        # Bounds must contain the entire animated body. A close camera tracking
        # JumpArc can otherwise cull the waist, sleeves and loose hair at the apex.
        mesh.custom_aabb=AABB(Vector3(-.96,-.13,-1.02),Vector3(1.92,3.93 if PUPPET else 3.17,2.04))
        var src := mesh.mesh.surface_get_material(0) as StandardMaterial3D
        if painted_materials:
            var surf := ShaderMaterial.new()
            var part := str(mesh.name)
            var finish := 0
            if part.begins_with("InkLocks"):
                finish = 2
            else:
                match part:
                    "Begonia","Peony","Vermilion","Hands","MoonHand","Forearms","Collarbone": finish = 1
                    "Embroidered","Silkwork","SatinBacking": finish = 3
                    "Pearls": finish = 4
                    "Threads": finish = 5
                    "Handle","Linen","Lotus": finish = 6
                    "Filigree": finish = 7
            surf.shader = preload("res://zyt_ch1/WillowSkin.gdshader") if finish == 1 and RenderingServer.get_current_rendering_method() == "forward_plus" else INK
            if src.albedo_texture:
                surf.set_shader_parameter("cloth", src.albedo_texture)
            surf.set_shader_parameter("has_texture", src.albedo_texture != null)
            surf.set_shader_parameter("finish", finish)
            # 用原模型的静止顶点给无 UV 襦裙建立材质空间，不写回网格和骨架。
            if finish == 0 and not src.albedo_texture:
                var cast := mesh.mesh as ArrayMesh
                if cast:
                    var rest : PackedVector3Array = cast.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
                    var rows := ceili(float(rest.size()) / 128.0)
                    rest.resize(rows * 128)
                    var silk_map := Image.create_from_data(128, rows, false, Image.FORMAT_RGBF, rest.to_byte_array())
                    silk_map.convert(Image.FORMAT_RGBAH)
                    surf.set_shader_parameter("rest_map", ImageTexture.create_from_image(silk_map))
            mesh.set_surface_override_material(0, surf)
        else:
            var lit := src.duplicate() as StandardMaterial3D
            lit.vertex_color_use_as_albedo = true
            lit.vertex_color_is_srgb = false
            mesh.set_surface_override_material(0, lit)

func play_clip(clip: StringName, blend := 0.10, restart := false) -> void:
    if PUPPET and clip in [&"Sprint",&"Run"]:clip = &"Walk"
    if not player.has_animation(clip):
        push_error("找不到动作 " + str(clip))
        return
    var previous := player.current_animation
    if previous == clip and player.is_playing() and not restart:
        return
    var cycle := 0.0
    if not restart and previous in [&"Run", &"Sprint"] and clip in [&"Run", &"Sprint"]:
        cycle = player.current_animation_position / player.current_animation_length
    if restart and previous == clip:
        player.stop(true)
    _stop_blend = blend if clip == &"Idle" and previous in [&"Run", &"Sprint"] else 0.0
    _stop_from = previous
    _ease_from = previous
    _ease_target = clip
    _ease_duration = 0.
    player.play(clip, blend)
    if cycle > 0.0 or restart:
        player.seek(cycle * player.current_animation_length, true)
    player.advance(0.0)
    _ease_at=player.current_animation_position
    _ease_duration = blend if not PUPPET and previous != clip and not previous.is_empty() and (&"Sprint" in [previous,clip] or (clip==&"Jump" and previous==&"Run")) else 0.

func locomotion(horizontal_speed: float, accelerated: bool) -> void:
    var speed := minf(absf(horizontal_speed), WALK_SPEED) if PUPPET else absf(horizontal_speed)
    var tag := &"Idle"
    if speed > 0.05:
        tag = &"Walk" if PUPPET else (&"Sprint" if accelerated else &"Run")
    play_clip(tag, 0.095)
    var nominal := WALK_SPEED if PUPPET else (SPRINT_SPEED if accelerated else RUN_SPEED)
    player.speed_scale = 1.0 if tag == &"Idle" else clampf(speed / nominal, 0.18, 2.2)

func sample_clip(tag: StringName, seconds: float) -> void:
    if PUPPET and tag in [&"Run",&"Sprint"]:tag = &"Walk"
    # A direct scrub is an exact pose request. Drop any pending crossfade first.
    _stop_blend=0.
    _ease_duration=0.
    player.stop(true)
    player.play(tag,0.)
    player.pause()
    player.seek(clampf(seconds, 0.0, player.get_animation(tag).length), true)

var _entry_from: StringName = &""
const ENTRY_BLEND := 0.135

func begin_jump() -> void:
    ## 完整起跳时从当前的步态接入，保留前 0.15 秒蓄力。
    _entry_from = player.assigned_animation
    player.speed_scale = 1.0
    play_clip(&"Jump", ENTRY_BLEND)

func adjust_takeoff(elapsed: float) -> void:
    ## 手动播放完整跳跃时，在 advance 之后调用。只修正跑跳过渡的姿势。
    _open_space(elapsed, _entry_from, false)

func _open_space(elapsed: float, from_clip: StringName, slowing: bool) -> void:
    if from_clip not in [&"Run", &"Sprint"] or elapsed <= 0.0 or elapsed >= 0.162:
        return
    var gather := pow(sin(PI * elapsed / 0.162), 2.0)
    for side in ["L", "R"]:
        # 牵引手和袖布绕过腰带。相对父骨骼旋转，保留当前指形。
        var i := skeleton.find_bone(side + "_Upperarm")
        var parent := skeleton.get_bone_parent(i)
        var axes := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion().normalized()
        var degrees := 6.65 if side == "L" else -4.3
        if slowing:degrees = 6.1 if side == "L" else -6.1
        var opening := deg_to_rad(degrees) * gather
        var local := axes.inverse() * Quaternion(Vector3.BACK, opening) * axes
        skeleton.set_bone_pose_rotation(i, (local * skeleton.get_bone_pose_rotation(i)).normalized())
    if from_clip == &"Sprint" and elapsed < ENTRY_BLEND:
        # 屈膝时给前幅留出少量余量。首尾归零，保持腰线和下摆位置。
        var room := (0.023 if slowing else 0.0145) * pow(sin(PI * elapsed / ENTRY_BLEND), 2.0)
        var belt := skeleton.get_bone_global_pose(skeleton.find_bone("Spine01")).basis.inverse()
        for column in range(-3, 4):
            var panel := cos(column * TAU / 16.)
            for band in range(2, 5):
                var j := skeleton.find_bone("Silk_%02d_%02d" % [posmod(column, 16) + 1, band])
                var weight := 1. if band == 3 else .51
                var offset := belt * (Vector3.BACK * (panel * room * weight))
                skeleton.set_bone_pose_position(j, skeleton.get_bone_pose_position(j) + offset)

func _crossing(fraction:float)->void:
    # A short transition between differently bent knees can move a leg outside
    # both sampled silhouettes. Ease the front out only for the mixed pose.
    var bump:=pow(sin(PI*clampf(fraction,0.,1.)),1.72)
    var upper:=CHAPTER==5
    if &"Sprint" in [_ease_from,_ease_target]:
        var basis:=skeleton.get_bone_global_pose(skeleton.find_bone("Spine01")).basis.inverse()
        var room:float=(.024 if upper else .011)*bump
        if upper and _ease_from==&"Sprint" and _ease_target==&"Run":
            room+=.0045*bump
        for i in range(-4,5):
            var a:=TAU*i/16.
            var out:=basis*Vector3(sin(a),0.,cos(a))*room*clampf((cos(a)+.124)*2.4,0.,1.)
            for h in 5:
                var bone:=skeleton.find_bone("Silk_%02d_%02d"%[posmod(i,16)+1,h+1])
                var gain:float=[.38,.83,1.,.76,.59][h]
                skeleton.set_bone_pose_position(bone,skeleton.get_bone_pose_position(bone)+out*gain)
    if _ease_target==&"Idle":return
    # Inertia at the turn of the elbow keeps the loose cuff outside the waist.
    for side in ["L","R"]:
        var idx:=skeleton.find_bone(side+"_Upperarm")
        var axes:=skeleton.get_bone_global_pose(skeleton.get_bone_parent(idx)).basis.get_rotation_quaternion().normalized()
        var angle:=deg_to_rad(4.85 if upper else 3.1)*bump*(1. if side=="L" else -1.)
        var q:=axes.inverse()*Quaternion(Vector3.BACK,angle)*axes
        skeleton.set_bone_pose_rotation(idx,(q*skeleton.get_bone_pose_rotation(idx)).normalized())

func jump_pose(air_fraction: float) -> void:
    ## 用游戏里的腾空进度取样，不重复加跳高。着陆后接 land()。
    sample_clip(&"Jump", lerpf(TAKEOFF, TOUCHDOWN, clampf(air_fraction, 0.0, 1.0)))

func land() -> void:
    player.speed_scale = 1.0
    play_clip(&"Jump", 0.0, true)
    player.seek(TOUCHDOWN, true)

