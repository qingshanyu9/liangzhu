extends Node3D
## 蓝粉朱尾蝶。局部 -Z 朝前，+Y 朝背；原点在胸部。位移交给外部控制器。
## 可单独移动本目录。光尘与光带按世界坐标记录，不需要场景开启辉光。

const WING := preload("WingLight.gdshader")
const DUST := preload("MoonDust.gdshader")
const SILK := preload("Filament.gdshader")
const SX := .80 / 1112.0
const CAPACITY := 740
const SAMPLE := 1.0 / 60.0
const PALETTE := [Color("87eaff"), Color("4ecbff"), Color("a0b4ff"), Color("d9faff"),
    Color("ff709c"), Color("ffb0ba"), Color("ff7799"), Color("ffe6c0"), Color("fff7df")]
const HEART := Color("73dcff")
const PINK := Color("ff668e")

@export_group("蝶翼")
@export_enum("Fly","Hover","Glide") var initial_clip: String = "Fly"
@export_range(0.0, 2.0, .01) var playback_rate: float = 1.0
@export_range(0.0, 2.0, .01) var glow: float = 1.0
@export var automatic: bool = true
@export_group("光尘")
@export var trail_enabled: bool = true
@export var fine_threads: bool = true
@export_range(0.0, 2.0, .01) var density: float = 1.0
@export_range(0.1, 2.0, .01) var persistence: float = 1.0
@export_range(0, 1000000) var seed_value: int = 90511

@onready var rig: Node3D = $Rig
@onready var skeleton: Skeleton3D = rig.find_child("Skeleton3D",true,false) as Skeleton3D
@onready var player: AnimationPlayer = rig.get_node("AnimationPlayer") as AnimationPlayer

class Particle:
    var origin: Vector3
    var drift: Vector3
    var gravity: Vector3
    var age: float
    var span: float
    var life: float
    var phase: float
    var hue: Color
    var flare: bool
    var power: float

class TracePoint:
    var at: Vector3
    var lateral: Vector3
    var vertical: Vector3
    var phase: float
    var age: float

class Source:
    var joint: int
    var offset: Vector3
    var previous: Vector3
    var current: Vector3
    var remainder: float

var _emitters: Dictionary = {}
var _random := RandomNumberGenerator.new()
var _dust: Array[Particle] = []
var _history: Array[TracePoint] = []
var _skin: Array[ShaderMaterial] = []
static var _shared_atlas: WeakRef
var _stars: MultiMeshInstance3D
var _mm: MultiMesh
var _ribbon: MeshInstance3D
var _lines: ImmediateMesh
var _drawn := 0
var _clock := 0.0
var _trace_clock := 0.0
var _size := 1.0
var _reset := true
var _anchor := Vector3.ZERO
var _last_position := Vector3.ZERO
var _speed := 0.0
var _last_trail := true

func _ready() -> void:
    _random.seed = seed_value
    _materials()
    _effects()
    _source(&"body","Thorax",0,514,0)
    _source(&"end","Abdomen03",0,757,-17)
    for side in ["L","R"]:
        var s := 1.0 if side=="R" else -1.0
        _source("tail"+side,"Tail04."+side,519*s,1096,-23)
        _source("gem"+side,"Lobe."+side,317*s,837,2)
        _source("tip"+side,"Apex."+side,544*s,170,-37)
        _source("front"+side,"Radius."+side,267*s,390,22)
        _source("outer"+side,"Apex."+side,481*s,299,-5)
        _source("back"+side,"Fan."+side,209*s,694,13)
        _source("stripe"+side,"Fore."+side,126*s,474,14)
        _source("lead"+side,"Apex."+side,406*s,246,-10)
        _source("rib"+side,"Radius."+side,290*s,326,7)
        _source("edge"+side,"Apex."+side,435*s,407,20)
        _source("lace"+side,"Lobe."+side,333*s,704,16)
        _source("notch"+side,"Fan."+side,163*s,806,6)
    player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    for title in [&"Fly",&"Hover",&"Glide"]:
        player.get_animation(title).loop_mode = Animation.LOOP_LINEAR
    play_motion(initial_clip,0.)
    process_priority = 40
    step(0.)

func _source(id: StringName, bone_name: StringName,x:float,y:float,z:float) -> void:
    var marker := Source.new()
    marker.joint = skeleton.find_bone(bone_name)
    assert(marker.joint >= 0)
    marker.offset = skeleton.get_bone_global_rest(marker.joint).affine_inverse() * (Vector3(x,z,y-514.)*SX)
    marker.remainder = _random.randf()
    _emitters[id]=marker

func _materials() -> void:
    # 按原画在内存中生成逐级缩小的采样图，减少远处翅脉闪烁。
    var atlas: Texture2D = _shared_atlas.get_ref() if _shared_atlas else null
    for ob in rig.find_children("*","MeshInstance3D",true,false):
        var mesh_node := ob as MeshInstance3D
        mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mesh_node.extra_cull_margin = .64
        for i in mesh_node.mesh.get_surface_count():
            var mat := mesh_node.mesh.surface_get_material(i) as StandardMaterial3D
            if mat == null or mat.resource_name not in ["Gauze","Velvet"]:
                continue
            var ix:= 1 if mat.resource_name == "Velvet" else 0
            while _skin.size()<2: _skin.append(null)
            if _skin[ix] == null:
                var light := ShaderMaterial.new()
                light.shader = WING
                if atlas==null:
                    atlas=mat.albedo_texture
                    var img:=atlas.get_image()
                    if img and not img.has_mipmaps() and not img.is_compressed():
                        if img.generate_mipmaps()==OK:
                            atlas=ImageTexture.create_from_image(img)
                    _shared_atlas=weakref(atlas)
                light.set_shader_parameter("drawing",atlas)
                light.set_shader_parameter("underside",float(ix))
                _skin[ix]=light
            mesh_node.set_surface_override_material(i,_skin[ix])

## 光点共用一个 MultiMesh。光带与已释放的粒子都保留在世界空间。
func _effects() -> void:
    var orb := SphereMesh.new()
    orb.radius=.5
    orb.height=1.
    orb.radial_segments=9
    orb.rings=4
    var material := ShaderMaterial.new()
    material.shader=DUST
    material.render_priority=2
    orb.material=material
    _mm=MultiMesh.new()
    _mm.transform_format=MultiMesh.TRANSFORM_3D
    _mm.use_colors=true
    _mm.use_custom_data=true
    _mm.mesh=orb
    _mm.instance_count=CAPACITY
    _mm.visible_instance_count=0
    _stars=MultiMeshInstance3D.new()
    _stars.name="Scales"
    _stars.multimesh=_mm
    _stars.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _stars.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    add_child(_stars)
    _stars.top_level=true
    _lines=ImmediateMesh.new()
    _ribbon=MeshInstance3D.new()
    _ribbon.name="Silk"
    _ribbon.mesh=_lines
    _ribbon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _ribbon.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    var silk_mat:=ShaderMaterial.new()
    silk_mat.shader=SILK
    silk_mat.render_priority=1
    _ribbon.material_override=silk_mat
    add_child(_ribbon)
    _ribbon.top_level=true

func _process(delta: float) -> void:
    if automatic:
        if not is_visible_in_tree():
            if not _reset:clear_trail()
            return
        step(delta)

## Fly、Hover 或 Glide。只控制动作，不在此处改角色位置。
func play_motion(clip: StringName, blend_time: float = .14) -> void:
    if clip not in [&"Fly", &"Hover", &"Glide"]:
        push_warning("无此蝶翼动作 " + str(clip))
        return
    if player.current_animation!=clip:
        player.play(clip,maxf(blend_time,0.0))

## 传送、瞬移、切换场景或重新显示角色时清除上一处的残光。
func clear_trail() -> void:
    _reset=true
    _trace_clock=0.
    _speed=0.
    _history.clear()
    _dust.clear()
    if _lines!=null: _lines.clear_surfaces()
    if _mm!=null: _mm.visible_instance_count=0

func _point(id:StringName) -> Vector3:
    var e:Source=_emitters[id]
    return e.current

## 关闭 automatic 后，每次更新位置与朝向，再调用 step(delta)。
func step(delta:float) -> void:
    var dt:=clampf(delta,0.,.10)
    player.advance(dt*playback_rate)
    _clock+=dt
    _size=maxf(.0001,global_basis.get_scale().length()/sqrt(3.0))
    _anchor=global_position
    var dist:=_last_position.distance_to(_anchor)
    if dist>2.8*_size or (not trail_enabled and _last_trail):
        clear_trail()
    _last_trail=trail_enabled
    var sxf:=skeleton.global_transform
    for entry:Source in _emitters.values():
        entry.previous=entry.current
        entry.current=sxf*(skeleton.get_bone_global_pose(entry.joint)*entry.offset)
        if _reset:entry.previous=entry.current
    if dt>0.0 and not _reset:
        _speed=lerpf(_speed,dist/(dt*_size),1.0-exp(-dt*9.))
    _last_position=_anchor
    _reset=false
    var pos:=Transform3D(Basis.IDENTITY,_anchor)
    _stars.global_transform=pos
    _ribbon.global_transform=pos
    _drawn=0
    var pulse:=.5+.5*sin(_clock*5.1+.3)
    for sh in _skin:
        if sh:
            sh.set_shader_parameter("phase",fmod(_clock*1.64,TAU))
            sh.set_shader_parameter("shimmer",pulse)
            sh.set_shader_parameter("light_power",glow)
    if glow>.0001:
        _shine(pulse)
    if trail_enabled:
        if dt>0.:
            var rate:=.42+.58*clampf(_speed*.85,0.,1.26)
            _emit(&"end",dt,rate*206.,0)
            for s in ["L","R"]:
                _emit("tail"+s,dt,rate*44.,1)
                _emit("gem"+s,dt,rate*22.,2)
                _emit("tip"+s,dt,rate*21.,3)
        _particles(dt)
        _traces(dt)
    _mm.visible_instance_count=_drawn
    var extent:=maxf(1.5,_size*(1.8+_speed*persistence*2.2))
    _mm.custom_aabb=AABB(-Vector3.ONE*extent,Vector3.ONE*(2.*extent))
    _ribbon.custom_aabb=_mm.custom_aabb

func _light_orb(p:Vector3,radius:float,hue:Color,energy:float,glyph:float) -> void:
    if _drawn>=CAPACITY or radius<.000001 or energy<.001:return
    _mm.set_instance_transform(_drawn,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(2.0*radius)),p-_anchor))
    _mm.set_instance_custom_data(_drawn, Color(hue.r,hue.g,hue.b,clampf(.5*energy,0.,1.)))
    _mm.set_instance_color(_drawn,Color(1.,1.,1.,glyph))
    _drawn+=1

## 取各段翼骨的当前姿势，校准朱尾、前翅和斑点上的发光位置。
func _shine(p:float) -> void:
    var power:=glow*(.93+.15*p)
    _light_orb(_point(&"body"),.43*_size,Color("7ccfff"),.176*power,0.)
    _light_orb(_point(&"body"),.20*_size,Color("a0e4ff"),.23*power,0.)
    _light_orb(_point(&"end"),.115*_size,HEART,.385*power,0.)
    _light_orb(_point(&"end"),.044*_size,HEART,1.18*power,1.)
    for s in ["L","R"]:
        _light_orb(_point("front"+s),.154*_size,HEART,.183*power,0.)
        _light_orb(_point("outer"+s),.174*_size,PINK,.254*power,0.)
        _light_orb(_point("stripe"+s),.165*_size,HEART,.216*power,0.)
        _light_orb(_point("back"+s),.186*_size,HEART,.241*power,0.)
        _light_orb(_point("lead"+s),.153*_size,Color("b5c4ff"),.145*power,0.)
        _light_orb(_point("rib"+s),.137*_size,HEART,.142*power,0.)
        _light_orb(_point("edge"+s),.148*_size,Color("ff8aa7"),.14*power,0.)
        _light_orb(_point("lace"+s),.148*_size,Color("b6cbff"),.157*power,0.)
        _light_orb(_point("notch"+s),.145*_size,HEART,.138*power,0.)
        _light_orb(_point("tip"+s),.103*_size,Color("b7d4ff"),.247*power,0.)
        _light_orb(_point("tip"+s),.038*_size,Color("b7d4ff"),1.29*power,1.)
        _light_orb(_point("gem"+s),.094*_size,HEART,.376*power,0.)
        _light_orb(_point("gem"+s),.052*_size,HEART,1.56*power,1.)
        _light_orb(_point("tail"+s),.072*_size,PINK,.445*power,0.)
        _light_orb(_point("tail"+s),.038*_size,Color("ffbacb"),1.36*power,1.)

func _emit(id:StringName,dt:float,rate:float,kind:int) -> void:
    var src:Source=_emitters[id]
    var count:=src.remainder+dt*rate*density
    src.remainder=fmod(count,1.)
    var b:=global_basis.orthonormalized()
    for i in int(count):
        if _dust.size()>=CAPACITY-32:break
        var p:=Particle.new()
        var f:=clampf((float(i)+1.-(count-dt*rate*density))/maxf(.00001,dt*rate*density),0.,1.)
        p.age=(1.-f)*dt
        p.life=_random.randf_range(.53,1.25)*persistence*[1.13,.79,.66,.46][kind]
        p.phase=_random.randf()*TAU
        p.span=_size*_random.randf_range(.009,.030)*[1.21,1.,.84,.67][kind]
        p.flare=_random.randf()>.857
        p.power=_random.randf_range(.81,1.92)
        var col:=_random.randi_range(0,8)
        if kind==1 and _random.randf()<.62:col=_random.randi_range(4,6)
        elif kind==2 or kind==3:col=_random.randi_range(0,3)
        p.hue=PALETTE[col]
        var jitter:=.032 if kind==0 else .009
        p.origin=src.previous.lerp(src.current,f)+b*Vector3(_random.randfn(0.,jitter),_random.randfn(0.,jitter*.68),_random.randfn(0.,jitter)) * _size
        var breathe:=.22 if kind==0 else .09
        p.drift=b*Vector3(_random.randfn(0.,breathe),_random.randfn(.015,breathe),_random.randf_range(.02,.16))*_size
        p.gravity=Vector3(0.,-_random.randf_range(.035,.17),0.)*_size
        _dust.append(p)

func _particles(dt:float) -> void:
    var j:=0
    for p in _dust:
        var t:=p.age
        if t>=p.life:continue
        _dust[j]=p
        j+=1
        var u:=t/p.life
        var flutter:=Vector3(sin(6.*t+p.phase),cos(4.2*t+p.phase),sin(4.5*t+.7*p.phase))
        var pt:=p.origin+p.drift*(1.-exp(-t*2.7))*.37+p.gravity*t*t+flutter*.029*_size*t
        var fade:=sqrt(minf(u*14.,1.))*pow(1.-u*u,.86)
        var bright:=p.power*(.86+.14*sin(t*14.+p.phase))*(1.-u*.74)
        _light_orb(pt,p.span*fade,p.hue,bright,1. if p.flare else .5)
        p.age+=dt
    _dust.resize(j)

## 用固定时间间隔重采样腹端经过的位置，转弯时光带随后舒展。
func _traces(dt:float) -> void:
    _lines.clear_surfaces()
    if not fine_threads:
        _history.clear()
        return
    var duration:=.891*persistence
    for tp in _history:tp.age+=dt
    while not _history.is_empty() and _history.back().age>duration:
        _history.pop_back()
    _trace_clock+=dt
    var src:Source=_emitters[&"end"]
    var b:=global_basis.orthonormalized()
    while _trace_clock>=SAMPLE:
        _trace_clock-=SAMPLE
        var rp:=TracePoint.new()
        rp.at=src.current.lerp(src.previous,_trace_clock/maxf(.00001,dt))
        rp.vertical=b.y*_size
        rp.lateral=b.x*_size
        rp.phase=(_clock-_trace_clock)*2.08
        rp.age=_trace_clock
        _history.push_front(rp)
    if _speed<.025 or _history.size()<3:return
    var speed_gain:=smoothstep(.025,.51,_speed)
    for strand in 2:
        var signum:=1. if strand==0 else -1.
        var color:=Color("68d4ff") if strand==0 else Color("ff8aaa")
        color.a=.90*speed_gain
        var buf:=PackedVector3Array()
        for tp in _history:
            var u:=tp.age/duration
            var lateral:=signum*(.009+.084*sin(5.46*u+.21*sin(tp.phase))*sin(PI*.71*u))
            lateral+=.03*u*sin(6.*u+tp.phase)
            var height:=.056*u*sin(6.*u+tp.phase+1.2*strand)-.04*u*u
            buf.append(tp.at+tp.lateral*lateral+tp.vertical*height)
        # Parallel transport keeps the two fine threads round at every camera angle.
        _lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
        var normal:=Vector3.UP
        var prev:=PackedVector3Array()
        var axes:=PackedVector3Array()
        var last_t:=.0
        var sides:=6
        for i in buf.size():
            var t:float=_history[i].age/duration
            var center:=buf[i]
            var dir:Vector3=buf[mini(i+1,buf.size()-1)]-buf[maxi(i-1,0)]
            if dir.length_squared()<.000000001:continue
            dir=dir.normalized()
            if absf(normal.dot(dir))>.995:normal=Vector3.FORWARD if absf(dir.z)<.96 else Vector3.RIGHT
            var edge:=dir.cross(normal).normalized()
            normal=edge.cross(dir).normalized()
            var ring:=PackedVector3Array()
            var cur:=PackedVector3Array()
            var radius:=_size*.0081*(1.-.69*t)
            for j in sides:
                var angle:=TAU*float(j)/sides
                var axis:=edge*cos(angle)+normal*sin(angle)
                cur.append(axis)
                ring.append(center+axis*radius-_anchor)
            if not prev.is_empty():
                for j in sides:
                    var k:=(j+1)%sides
                    for q in [j,k,k+sides,j,k+sides,j+sides]:
                        var index:int=q%sides
                        var now:bool=q>=sides
                        _lines.surface_set_color(color)
                        _lines.surface_set_uv(Vector2(float(index)/sides,t if now else last_t))
                        _lines.surface_set_normal(cur[index] if now else axes[index])
                        _lines.surface_add_vertex(ring[index] if now else prev[index])
            prev=ring
            axes=cur
            last_t=t
        if prev.is_empty() or last_t<.000001:
            for j in 3:
                _lines.surface_set_normal(Vector3.UP)
                _lines.surface_set_color(Color.TRANSPARENT)
                _lines.surface_set_uv(Vector2.ONE)
                _lines.surface_add_vertex(Vector3.ZERO)
        _lines.surface_end()

