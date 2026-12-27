extends Node3D
## 《春不尽》第一章 · 可独立复用的角色表现层。正面 +Z，根节点在脚底。
## 外部 CharacterBody3D 控制位移时调用 locomotion() 和 jump_pose()。

const INK := preload("res://zyt_ch1/Willow.gdshader")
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
var _palms := []
var _stop_blend := 0.0
var _stop_from: StringName = &""

func _ready() -> void:
    for key in LOOPING:
        player.get_animation(key).loop_mode = Animation.LOOP_LINEAR
    apply_materials()
    for side in ["L", "R"]:
        var joints := PackedInt32Array()
        for suffix in ["Index1","Mid1","Pinky1","Index2","Thumb1"]:
            joints.append(skeleton.find_bone(side + "_" + suffix))
        _palms.append(joints)
    player.mixer_applied.connect(_ease_opposition)
    play_clip(starting_action, 0.0, true)

func _ease_opposition() -> void:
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
        var src := mesh.mesh.surface_get_material(0) as StandardMaterial3D
        if painted_materials:
            var surf := ShaderMaterial.new()
            var part := str(mesh.name)
            var finish := 0
            if part.begins_with("ScholarCap"):
                finish = 1
            elif part.begins_with("Trousers"):
                finish = 6
            surf.shader = preload("res://zyt_ch1/WillowSkin.gdshader") if finish == 1 and RenderingServer.get_current_rendering_method() == "forward_plus" else INK
            if src.albedo_texture:
                surf.set_shader_parameter("cloth", src.albedo_texture)
            surf.set_shader_parameter("has_texture", src.albedo_texture != null)
            surf.set_shader_parameter("finish", finish)
            mesh.set_surface_override_material(0, surf)
        else:
            var lit := src.duplicate() as StandardMaterial3D
            lit.vertex_color_use_as_albedo = true
            lit.vertex_color_is_srgb = false
            mesh.set_surface_override_material(0, lit)

func play_clip(clip: StringName, blend := 0.10, restart := false) -> void:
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
    player.play(clip, blend)
    if cycle > 0.0 or restart:
        player.seek(cycle * player.current_animation_length, true)
    player.advance(0.0)

func locomotion(horizontal_speed: float, accelerated: bool) -> void:
    var speed := absf(horizontal_speed)
    var tag := &"Idle"
    if speed > 0.05:
        tag = &"Sprint" if accelerated else &"Run"
    play_clip(tag, 0.095)
    var nominal := SPRINT_SPEED if accelerated else RUN_SPEED
    player.speed_scale = 1.0 if tag == &"Idle" else clampf(speed / nominal, 0.18, 2.2)

func sample_clip(tag: StringName, seconds: float) -> void:
    if player.assigned_animation != tag:
        play_clip(tag, 0.0, true)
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
        var belt := skeleton.get_bone_global_pose(skeleton.find_bone("Waist")).basis.inverse()
        for column in range(-3, 4):
            var panel := cos(column * TAU / 16.)
            for band in range(2, 5):
                var j := skeleton.find_bone("Robe_%02d_%02d" % [posmod(column, 16) + 1, band])
                var weight := 1. if band == 3 else .51
                var offset := belt * (Vector3.BACK * (panel * room * weight))
                skeleton.set_bone_pose_position(j, skeleton.get_bone_pose_position(j) + offset)

func jump_pose(air_fraction: float) -> void:
    ## 用游戏里的腾空进度取样，不重复加跳高。着陆后接 land()。
    sample_clip(&"Jump", lerpf(TAKEOFF, TOUCHDOWN, clampf(air_fraction, 0.0, 1.0)))

func land() -> void:
    player.speed_scale = 1.0
    play_clip(&"Jump", 0.0, true)
    player.seek(TOUCHDOWN, true)

