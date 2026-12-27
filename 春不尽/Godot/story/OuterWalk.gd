extends RefCounted
## 两庭共用同一角色、世界、存档和机关。在月洞前后短暂收光，不再读取场景。
const UP=Vector3.UP
const Road=preload("res://story/LongRoad.gd")
var data:Dictionary={}
var g
var tr
var arch:Node3D
var garden
var inner=Vector3.ZERO
var courtyard=true
var time=0.
var crossing=false
var through=false
var direction_out=false
var hold=0.
var blocks=[]
var targets=[]
var back_at=Vector3.ZERO
var particle_banks=[]
var clouds=[]
var mounted=false
var fader
var return_mark
var quiet=.0
var reached_door=false
var main_nodes=[]
var tutorial_done=false
var task_ring
var packet
var current_section=-1
var previously_visited=false

func build(scene):
    g=scene
    tr=g.traveller
    inner=tr.location
    data=Road.plan(g.stage)
    arch=Node3D.new()
    arch.name="Approach"
    g.root.add_child(arch)
    var env_script="res://garden_loop/Environs.gd"
    if ResourceLoader.exists(env_script) and DisplayServer.get_name()!="headless":
        garden=load(env_script).new()
        garden.build(g,arch,data)
    var previous=null
    for p in data.main:
        var extend=.0
        if previous and p.a.distance_to(previous.b)<.01:
            # 衔接折角。坡面仅扩展四厘米，以免在相邻踏面顶出横棱。
            var u=(previous.b-previous.a).normalized()
            var v=(p.b-p.a).normalized()
            extend=.045
            if absf(v.y)<.001:extend+=minf(.72,absf(u.cross(v).y)*.84)
        add_platform(p,extend)
        previous=p
    for p in data.spurs:add_platform(p,.03)
    for child in g.root.get_children():
        if child is MultiMeshInstance3D and child.multimesh and child.multimesh.mesh:
            var m=child.multimesh.mesh.surface_get_material(0)
            if m==g.petals or m==g.stars:particle_banks.append(child)
        if child is Node3D and (child==g.land or child.name in ["Destination","望月"] or child.get_script()==preload("res://BlossomGrove.gd")):
            main_nodes.append(child)
    # 见门两侧的光尘，使玩家能沿原门折返探访。
    return_mark=Node3D.new()
    g.root.add_child(return_mark)
    return_mark.position=inner+Vector3(-1.73,.045,0.)
    var tor=TorusMesh.new()
    tor.inner_radius=.746
    tor.outer_radius=.768
    tor.rings=48
    tor.ring_segments=6
    var tint=StandardMaterial3D.new()
    tint.albedo_color=Color("ffe8af")
    tint.emission_enabled=true
    tint.emission=Color("f8a854")
    tint.emission_energy_multiplier=1.15
    tor.material=tint
    var ring=MeshInstance3D.new()
    ring.mesh=tor
    ring.cast_shadow=0
    return_mark.add_child(ring)
    var arc=SphereMesh.new()
    arc.radius=.024
    arc.height=.048
    arc.radial_segments=6
    arc.rings=3
    arc.material=tint
    var points=MultiMesh.new()
    points.transform_format=MultiMesh.TRANSFORM_3D
    points.mesh=arc
    points.instance_count=35
    var halo=MultiMeshInstance3D.new()
    halo.multimesh=points
    halo.cast_shadow=0
    return_mark.add_child(halo)
    for i in 35:
        var a=TAU*i/35.
        points.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(.66*cos(a),.12+.16*pow(sin(a*2.5),2.),.66*sin(a))))
    mounted=true
    show_region(true)
    tr.stand(data.start+UP*.015)
    tr.last_shore=tr.location
    tr.heading=PI*.5
    tr.body.rotation.y=tr.heading
    g.sight.reset()
    g.pos=tr.location
    g.cam.far=340.
    update_air()
    g.frame(1./60.)
func add_platform(p,extend):
    var raw=p.b-p.a
    var tangent=raw.normalized()
    var side=tangent.cross(UP).normalized()
    var normal=side.cross(tangent)
    var body=StaticBody3D.new()
    body.name="Plinth%03d"%blocks.size()
    body.set_meta("track",-1)
    body.set_meta("surface","Stone" if p.kind in ["stone","garden","ramp","alcove","hall","gate"] else "Plank")
    body.set_meta("section",p.id)
    body.collision_layer=1
    body.collision_mask=0
    var shape=CollisionShape3D.new()
    var box=BoxShape3D.new()
    box.size=Vector3(raw.length()+extend,.44,p.width)
    shape.shape=box
    body.transform=Transform3D(Basis(tangent,normal,side),(p.a+p.b)*.5-normal*.22-tangent*extend*.5)
    body.add_child(shape)
    arch.add_child(body)
    blocks.append(body)
    if not garden and DisplayServer.get_name()!="headless":
        var mesh=BoxMesh.new()
        mesh.size=box.size
        var sample=MeshInstance3D.new()
        sample.mesh=mesh
        body.add_child(sample)
func show_region(outside):
    courtyard=outside
    arch.visible=outside
    g.habitat.active_region(not outside)
    for n in main_nodes:n.visible=not outside
    return_mark.visible=not outside
    if g.waters.size()>1:g.waters[1].visible=not outside
    for p in blocks:p.collision_layer=1 if outside else 0
    for p in particle_banks:p.visible=not outside
    g.cam.far=340. if outside else 160.
    if garden and garden.has_method("grade"):garden.grade(g.quality)
func update_air():
    if not courtyard:return
    # 外庭各段有自己的立体花雨及光尘，不搬动内庭粒子。
    if garden and garden.has_method("advance"):garden.advance(tr.location)
func point(x):
    var before=data.main[0].a
    for p in data.main:
        if x<p.a.x:
            var u=clampf((x-before.x)/maxf(.001,p.a.x-before.x),0.,1.)
            return before.lerp(p.a,u)
        if x<=p.b.x:return p.a.lerp(p.b,(x-p.a.x)/(p.b.x-p.a.x))
        before=p.b
    return data.gate
func ready_gate():
    var p=tr.location
    return p.x>=data.gate.x-.94 and absf(p.z-data.gate.z)<2.35 and absf(p.y-data.gate.y)<(6.5 if g.flying else 2.18)
func can_go_back():
    return not courtyard and tr.location.distance_to(return_mark.position)<1.59 and not g.flying and tr.backed() and hold<.001
func start_cross(to_outer):
    if crossing or hold>0.:return
    direction_out=to_outer
    crossing=true
    time=0.
    through=false
func move_to(outer,run):
    show_region(outer)
    var p=(data.gate-Vector3(3.37,0.,0.) if outer else inner)+UP*.017
    var face=-1. if outer else 1.
    tr.grips.cancel()
    tr.touch.reset()
    if g.flying:
        var w=run.wings
        w.velocity=Vector3.ZERO
        w.at=p+UP*1.08
        w.motor.position=w.at
        w.wing.position=w.at
        w.wing.clear_trail()
        w.yaw=-face*PI*.5
        w.wing.rotation.y=w.yaw
        tr.location=p
        tr.body.position=p
        g.habitat.motor.position=p
        if w.ordinary:w.red_thread()
    else:
        tr.stand(p)
    tr.velocity=Vector3.ZERO
    tr.heading=face*PI*.5
    tr.body.rotation.y=tr.heading
    tr.step_time=0.
    tr.last_shore=p
    tr.swim_time=0.
    tr.index=-1
    g.pos=p
    run.pads.last_safe=p
    run.pads.last_stable=p
    run.pads.gate_safe=p
    run.pads.from_gold=-1
    run.pads.on_ball=false
    run.pads.stable=0.
    g.sight.center()
    if outer:g.sight.yaw=PI
    g.sight.reset()
    update_air()
    g.frame(1./60.)
    hold=1.15
    previously_visited=true
func fade_step(dt,run):
    if not crossing:return false
    time+=dt
    var black=smoothstep(0.,.29,time)*(1.-smoothstep(.34,.79,time))
    if is_instance_valid(fader):fader.color.a=black
    if not through and time>=.295:
        run.orb.stop(true)
        move_to(direction_out,run)
        through=true
    if time>=.79:
        if is_instance_valid(fader):fader.color.a=0.
        crossing=false
    return true
func tick(dt,run):
    hold=maxf(.0,hold-dt)
    if courtyard:
        update_air()
        if g.habitat.support and tr.backed():
            current_section=g.habitat.support.collider.get_meta("section",current_section)
        # 石阶落水时回到已站稳的上一块。水岸保留游水和主动上岸。
        if tr.phase=="swim" and (g.stage>=3 or tr.swim_time>3.25):
            run.pads.reset_safe()
            return
        if ready_gate() and (g.flying or tr.backed()):
            if g.stage!=1 or run.user.state.picked[0].size()==2 or run.user.state.tutorial>=5:
                start_cross(false)
            return
        if tr.location.x>data.gate.x+1.4 and not g.flying:run.pads.reset_safe()
    elif can_go_back() and tr.location.x<inner.x-1.6 and tr.direction().x<-.15:
        start_cross(true)
    if not courtyard:return_mark.rotation.y+=dt*.36
func hint(run):
    if not courtyard:
        if can_go_back() and tr.location.x<inner.x-.48:
            return "轻触互动，回到来时的长径" if run.mobile else "按 E 回到来时的长径"
        return ""
    if g.flying:return ""
    var s=run.user.state
    var p=tr.location
    if g.stage==1 and s.tutorial<5:
        var keys="拨动左侧摇杆" if run.mobile else "用 W A S D 移动"
        if s.tutorial==0:return keys+"，前面左手边有条小径"
        if s.picked[0].size()<2:
            if run.mail.flash>1.58 and s.picked[0].size()==1:return "信已收下　轻触左上角的信封可阅读"
            var id=0 if not s.picked[0].has(0) else 1
            var letter=run.mail.all_positions[id]
            if absf(letter.x-p.x)<3.12 and absf(letter.z-p.z)<3.0:return "走近信封，即可收下书信"
            if p.x>letter.x+3.04:return "身后的小径尽头还有一封信，沿原路回去找找"
            if id==0:return "向左走到小径尽头，拾取第一封信"
            if not run.jump_taught and p.x<data.main[3].a.x:
                return "在岸边轻触跳跃键，越过水面" if run.mobile else "向前跑，在岸边按空格跃过水面"
            return "第二封信在前方右侧的小径尽头"
        if s.tutorial==4:
            if run.orb.visible:return "点一下金球，再点虚线框上的叉收回"
            return "连点三次设置，再次取出金球" if run.mobile else "右键双击设置，再次取出金球"
        if s.tutorial==3 and p.x<data.main[9].b.x:
            if run.orb.visible:
                if run.pads.on_ball:return "再向前跳到石台上，收回金球"
                return "把球心对准金色光环，松手后跳上去"
            return "连点三次设置，取出金球" if run.mobile else "用右键双击左上角的设置，取出金球"
    if ready_gate() or (data.gate.x-p.x<6. and p.x>data.gate.x-7.):return "穿过月门，走入内庭"
    if current_section>=0 and current_section+1<data.main.size():
        var plank=data.main[current_section]
        var next=data.main[current_section+1]
        if next.a.x-plank.b.x>.2 and plank.b.x-p.x<2.1:
            return "到边缘再起跳" if tr.puppet else ("往前跑，轻触跳跃" if run.mobile else "向前跑，按空格跳跃")
    return ""

