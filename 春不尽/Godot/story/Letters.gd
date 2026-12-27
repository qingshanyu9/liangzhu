extends RefCounted
## 位置由本周目的种子决定，信文的顺序只取决于已拾取数。
## 每个候选点均落在可站稳的路面上。选点与已读状态分别保存。
const LETTER=preload("res://story/missive.glb")
const UP=Vector3.UP
# 编号固定的是候选地形，与信文的获得次序完全独立。
# 第二章五个主线路标中的三个在新长径，两个在渡口之后。
const DECK=[2,12,25]
const PIER=[[59.72,.95,-.85],[65.97,1.36,-1.38]]
static func spread(_stage,_x):return Vector2(.14,.19)
var g
var user
var spawned=[]
var all_positions=[]
var flash=0.
var burst
var last_id=0
var ink
func init(scene,archive,pads=null):
    g=scene
    user=archive
    var random=RandomNumberGenerator.new()
    random.seed=int(user.state.random)+g.stage*3011
    var plan=g.approach.data
    var entries=[]
    var options=plan.flags.duplicate()
    if g.stage==1:
        entries=[plan.flags[0],plan.flags[1]]
    if g.stage==2:
        for idx in DECK:
            var board=plan.main[idx]
            entries.append(board.a.lerp(board.b,.5))
        for v in PIER:entries.append(Vector3(v[0],v[1],v[2]))
    var amount=user.count(g.stage)
    while entries.size()<amount and not options.is_empty():
        entries.append(options.pop_at(random.randi_range(0,options.size()-1)))
    assert(entries.size()==amount)
    ink=StandardMaterial3D.new()
    ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    ink.albedo_color=Color(2.65,1.58,.46)
    for i in entries.size():
        var v=entries[i]
        var p=v
        if not g.stage==1 and (g.stage!=2 or i>=5):
            var width=spread(g.stage,p.x)
            p+=Vector3(random.randf_range(-width.x,width.x),0.,random.randf_range(-width.y,width.y))
        all_positions.append(p)
        if i in user.state.picked[g.stage-1]:continue
        var letter=LETTER.instantiate()
        g.root.add_child(letter)
        letter.name="Letter%02d"%i
        letter.position=p+UP*.95
        # Each object has a raised flap, lacquer seal and an actual hanging braid.
        # 粒子随机序列和信件坐标独立，读档时略过已拾取的信也不移动下一封。
        var sparkle=RandomNumberGenerator.new()
        sparkle.seed=int(user.state.random)+g.stage*13927+i*81457
        var halo=MultiMeshInstance3D.new()
        var mote=SphereMesh.new()
        mote.radius=.011
        mote.height=.023
        mote.rings=3
        mote.radial_segments=6
        mote.material=ink
        var mm=MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.mesh=mote
        mm.instance_count=11
        for j in 11:
            var size=.39+.81*sparkle.randf()
            var at=Vector3(sparkle.randf_range(-.18,.18),sparkle.randf_range(-.37,.4),sparkle.randf_range(-.41,.41))
            mm.set_instance_transform(j,Transform3D(Basis.IDENTITY.scaled(Vector3(size,1.6*size,size)),at))
        halo.multimesh=mm
        halo.cast_shadow=0
        letter.add_child(halo)
        var pad=null
        if pads:
            for j in pads.raised.size():
                if pads.raised[j].top.distance_to(p)<.8:pad=pads.pedestals[j]
        spawned.append({"pad":pad,"index":i,"base":p,"obj":letter,"halo":halo,"angle":i*2.73,"away":-1.})
func tick(dt,can_collect):
    var found=0
    var p=g.traveller.location
    for note in spawned:
        if note.away>.48:continue
        var t=g.t*1.84+note.angle
        var obj=note.obj
        if note.pad:note.base.y=note.pad.y
        var off=Vector3(.008*sin(t),.99+.072*sin(t),.041*cos(t*.7))
        if note.away>=0.:
            note.away+=dt
            var k=smoothstep(.0,.45,note.away)
            obj.position=(note.base+off).lerp(p+UP*1.47,k)+UP*.49*sin(k*PI)
            obj.rotation.y=1.6*k
            obj.scale=Vector3.ONE*(1.-.995*k)
            if note.away>.48:obj.queue_free()
            continue
        obj.position=note.base+off
        obj.rotation=Vector3(.058*sin(t*.83),.29*sin(t*.55),-.064+.062*cos(t))
        note.halo.rotation.y=-t*.65
        if can_collect and found==0:
            var offset=p-note.base
            if absf(offset.y)<1.45 and offset.slide(UP).length_squared()<.94:
                found=user.collect(g.stage,note.index)
                if found:
                    note.away=0.
                    last_id=found
                    flash=2.7
    flash=maxf(.0,flash-dt)
    return found

