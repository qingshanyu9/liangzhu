extends RefCounted
## 每关两组实体断阶。三个坐标分别是台顶、起跳区、金球推荐球心。
## 人形需从球面亲自跳上台。路侧与屋顶的自由探索不计为通过断阶。
const DESIGN=[
    [[14.56,2.01,-1.66, 9.35,-.28,-.03, 11.68,.22,-.81],
     [32.76,3.88,-.84, 27.95,1.65,-2.69, 30.16,2.14,-1.86]],
    [[14.29,2.28,2.45, 9.19,.02,1.29, 11.54,.50,2.04],
     [53.91,2.04,1.03, 48.82,-.28,1.16, 51.11,.23,1.08]],
    [[6.72,2.25,.32, 3.93,.08,.91, 4.91,.47,.70],
     [18.98,8.35,-2.44, 16.13,6.06,-2.66, 17.16,6.54,-2.56]],
    [[14.85,-6.00,-.20, 11.64,-8.51,.21, 12.91,-7.86,.04],
     [22.93,-5.15,.04, 19.68,-7.74,-.69, 20.94,-7.07,-.42]],
    [[15.92,4.68,-.83, 10.47,1.54,.18, 13.01,2.68,-.44],
     [25.85,4.95,-1.42, 20.33,2.19,-1.2, 22.77,2.93,-1.31]]
]
const STONE=preload("res://story/carved.glb")
const UP=Vector3.UP
var g
var tr
var raised:Array=[]
var passed=0
var from_gold=-1
var on_ball=false
var last_touched=-1
var linger=.0
var blocked=false
var recent=.0
var last_safe=Vector3.ZERO
var gate_safe=Vector3.ZERO
var enabled=true
var last_stable=Vector3.ZERO
var stable=.0
var assist=Vector3.ZERO
var assist_left=0.
var assist_target=Vector3.ZERO
var max_speed=0.
var hover_material:StandardMaterial3D
var marks:Node3D
var pulse=.0
var pad_gems=[]
var pedestals=[]
# 落脚后收回莲座，保留石雕顶部作为回程踏石，避免穿过跟拍镜头。
const REST_HEIGHTS=[[.055,1.245],[-.181,-.115],[-.03,5.986],[-8.11,-7.54],[2.601,2.842]]
var at_pad=-1
var lesson_seat=Vector3.ZERO
var lesson_active=false
var lesson_from=Vector3.ZERO
var in_water=0.
var material_cache={}
func init(scene):
    g=scene
    tr=g.traveller
    last_safe=tr.location
    gate_safe=last_safe
    last_stable=last_safe
    raised=[]
    for data in DESIGN[g.stage-1]:
        raised.append({"top":Vector3(data[0],data[1],data[2]),"takeoff":Vector3(data[3],data[4],data[5]),
            "seat":Vector3(data[6],data[7],data[8])})
    for i in raised.size():carve(i)
    marks=Node3D.new()
    marks.name="CenserGuide"
    g.root.add_child(marks)
    hover_material=StandardMaterial3D.new()
    hover_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    hover_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    hover_material.albedo_color=Color(1.8,1.03,.36,.55)
    # Twelve broken-gold beads in a spatial ring give a depth reference when placing the sphere.
    var beads=MultiMeshInstance3D.new()
    var bead=SphereMesh.new()
    bead.radius=.024
    bead.height=.048
    bead.radial_segments=8
    bead.rings=4
    bead.material=hover_material
    var mm=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.mesh=bead
    mm.instance_count=48
    for k in 48:
        var a=k*TAU/48.
        var p=Vector3(cos(a)*.75,.022*sin(a*4.),sin(a)*.75)
        if k%4==0:p.y=.079
        mm.set_instance_transform(k,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(1.18 if k%4==0 else .62)),p))
    beads.multimesh=mm
    beads.cast_shadow=0
    marks.add_child(beads)
    marks.visible=false
func carve(i):
    var top=raised[i].top
    var pillar=STONE.instantiate()
    pillar.name="LotusPlinth%d"%i
    g.root.add_child(pillar)
    pillar.position=top
    var radial=1.05 if g.stage in [1,2,5] else .83
    pillar.scale=Vector3(radial,1.,radial)
    var color=["5d7974","71534a","2a5675","7c2e20","626884"][g.stage-1]
    var trim=["96b2a0","be9469","75aac7","ca8452","a993b6"][g.stage-1]
    var light
    for part in pillar.find_children("*","MeshInstance3D",true,false):
        var key=String(part.name).get_slice(".",0)
        if key in ["RiverStone","PetalCarving","Nephrite","CloudTop","Inlay"]:
            if not key in material_cache:
                var s=ShaderMaterial.new()
                s.shader=preload("res://story/Etching.gdshader")
                s.set_shader_parameter("tone",Color(color if key=="RiverStone" else trim))
                s.set_shader_parameter("factor",{"RiverStone":.96,"Nephrite":.83,"PetalCarving":1.18,"CloudTop":1.27,"Inlay":.24}[key])
                s.set_shader_parameter("stone",g.stage in [1,3,5])
                material_cache[key]=s
            part.material_override=material_cache[key]
        if key=="Lit":
            light=part.mesh.surface_get_material(0).duplicate()
            light.emission_energy_multiplier=.72
            part.material_override=light
    pad_gems.append(light)
    var column=StaticBody3D.new()
    column.name="StoneSeat%d"%i
    column.position=top
    column.collision_layer=1
    column.collision_mask=0
    column.set_meta("track",-1)
    column.set_meta("surface","Pedestal")
    column.set_meta("seat",i)
    var hull=ConvexPolygonShape3D.new()
    var points=PackedVector3Array()
    for tier in [[0.,1.246],[-.18,1.257],[-.53,1.07],[-1.54,.82],[-3.1,.89]]:
        for k in 32:
            var a=k*TAU/32.
            points.append(Vector3(cos(a)*tier[1]*radial,tier[0],sin(a)*tier[1]*radial))
    hull.points=points
    hull.margin=.005
    var cs=CollisionShape3D.new()
    cs.shape=hull
    column.add_child(cs)
    g.root.add_child(column)
    pedestals.append({"frame":pillar,"solid":column,"age":-1.,"base":top.y,"y":top.y})
func descend(dt):
    for i in passed:
        var v=pedestals[i]
        if v.age>=1.:continue
        var step=raised[i]
        if v.age<0.:
            if tr.location.x<step.top.x+.98 or tr.dry() and seat_index()==i:continue
            v.age=.0
        var target_height=REST_HEIGHTS[g.stage-1][i]
        v.age=minf(1.,v.age+dt*1.21)
        var h=lerpf(v.base,target_height,smoothstep(.0,1.,v.age))
        var dy=h-v.y
        v.y=h
        v.frame.position.y=h
        v.solid.position.y=h
        if tr.backed() and seat_index()==i:
            tr.location.y+=dy
            tr.body.position.y+=dy
            g.habitat.motor.position.y+=dy
        for k in [0,1]:
            var point=last_safe if k==0 else gate_safe
            if (point-step.top).slide(UP).length()<1.51 and point.y>=target_height-.1 and point.y<=v.base+.2:
                if k==0:last_safe.y=h+.014
                else:gate_safe.y=h+.014
func current():
    return raised[passed] if passed<raised.size() else {}
func focus_seat():
    return lesson_seat if lesson_active else (current().seat if current() else Vector3.ZERO)
func nearby():
    if lesson_active:return true
    var step=current()
    if not step:return false
    var p=tr.location-step.takeoff
    return p.x> -3.75 and p.x<4.5 and absf(p.z)<4.4 and absf(p.y)<3.7
func update_guide(active):
    var step=current()
    marks.visible=not g.flying and nearby() and active
    if marks.visible:
        marks.position=focus_seat()
        marks.rotation.y=g.t*.46
        hover_material.albedo_color=Color(1.98,1.19,.44,.56+.24*sin(4.1*g.t))
func seat_index():
    var s=g.habitat.support
    return s.collider.get_meta("seat",-1) if s and g.habitat.category=="Pedestal" else -1
func _jump_toward(target,duration_sec,speed):
    tr.step_target=target
    tr.step_time=duration_sec
    tr.step_speed=speed
func launch(orb):
    from_gold=-1
    tr.step_time=0.
    var step=current()
    if not step or not orb.visible or g.flying:return
    var here=tr.location
    var on_top=tr.takeoff_gold
    if on_top:from_gold=passed
    var target=step.top if on_top else orb.position+UP*orb.radius
    var delta=target-here
    var dy=delta.y
    var ground=delta.slide(UP)
    var dist=ground.length()
    var aim=tr.direction()
    if aim.length_squared()<.06 or aim.normalized().dot(ground.normalized())<(.62 if g.stage<=3 else .84):return
    var limit=(2.2 if tr.puppet else (4.7 if tr.boost else 3.75))
    if g.stage>=4:limit=(1.96 if tr.puppet else (5.14 if tr.boost else 3.76))
    var v=tr.g*tr.duration*.5
    var D=v*v-2.*tr.g*dy
    if D<.0:return
    var land_t=(v+sqrt(D))/tr.g
    var slack=(.39 if g.stage<=3 else .14) if not on_top else (.68 if tr.puppet else .93)
    if dist>limit*land_t+slack or dist<.18:return
    # Take off under continuous gravity. Only damp horizontal overshoot on a chosen landing.
    _jump_toward(target,land_t,limit)
func reset_safe():
    tr.grips.cancel()
    tr.touch.reset()
    tr.stand(last_safe)
    tr.step_time=0.
    tr.resets+=1
    tr.swim_time=.0
    tr.jumping=false
    tr.settle=.17
    tr.index=-1
    tr.last_shore=last_safe
    from_gold=-1
    on_ball=false
    stable=0.
    g.sight.reset()
    g.on_event("reset",-1)
func tick(dt):
    blocked=false
    last_touched=-1
    descend(dt)
    var step=current()
    var p=tr.location
    recent=maxf(0.,recent-dt)
    if g.flying:
        on_ball=false
        from_gold=-1
        if step and p.x>step.top.x-.13:
            passed+=1
            _illuminate(passed-1)
        return
    at_pad=seat_index()
    var was=on_ball
    on_ball=tr.backed() and g.habitat.category=="Gold"
    if on_ball and not was:
        tr.velocity=Vector3.ZERO
        tr.settle=.19
        tr.step_time=0.
    if tr.backed() and not on_ball:
        if step and at_pad==passed and from_gold==passed:
            last_touched=passed
            passed+=1
            _illuminate(last_touched)
            tr.settle=.12
            last_safe=raised[last_touched].top+UP*.017
            from_gold=-1
            gate_safe=last_safe
            step=current()
            g.on_event("cross",last_touched)
        elif tr.elapsed>.05:from_gold=-1
        if p.distance_squared_to(last_stable)>.64 or tr.phase=="land":
            last_stable=p
            stable=0.
        stable+=dt
        var steady=tr.index<0 or tr.platforms[tr.index][5] not in ["drop","lift","ferry"]
        if tr.index==g.acts.ride_i and tr.index>=0:steady=g.acts.ride_end and not g.acts.returning
        if stable>=.095 and steady and g.habitat.category not in ["Gold","Rungs","Bark",""]:
            if not step or p.x<step.top.x-1.1:
                last_safe=p+UP*.009
                if not step or p.x<step.takeoff.x+1.:gate_safe=last_safe
    else:stable=.0
    if step and p.x>step.top.x+(.20 if tr.backed() else .90) and passed<2:
        # A diversion over a roof or around the banks cannot flag the next stretch as complete.
        blocked=true
        last_safe=gate_safe
        reset_safe()
        recent=3.4
        return
    if tr.phase=="swim":in_water+=dt
    else:in_water=.0
    var voided=(g.stage in [3,4,5] and p.y<g.spec.water-.75)
    var left_limit=g.approach.data.start.x-5. if g.approach and g.approach.courtyard else -24.
    if voided or p.x<left_limit or absf(p.z)>46. or p.x>g.spec.end+34. or not p.is_finite():
        reset_safe()
func _illuminate(i):
    if pad_gems[i]!=null:pad_gems[i].emission_energy_multiplier=3.5

