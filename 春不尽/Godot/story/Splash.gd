extends RefCounted
## 白沫、弧形涌浪和重力水珠全部有体积。落点按石块真实起落速度解算。
const UP=Vector3.UP
const Z=Vector3.BACK
var g
var audio
var pool
var rings
var sparks=[]
var wakes=[]
var played=0
var random=RandomNumberGenerator.new()
func build(parent,mesh,count,tint,spec,brightness):
    var inst=MultiMeshInstance3D.new()
    var batch=MultiMesh.new()
    batch.transform_format=MultiMesh.TRANSFORM_3D
    batch.use_colors=true
    batch.mesh=mesh
    batch.instance_count=count
    batch.visible_instance_count=0
    var m=ShaderMaterial.new()
    preload("res://SpringFamily.gd").bind(m,preload("res://Ink.gdshader"),0)
    m.set_shader_parameter("wash",Color(tint))
    m.set_shader_parameter("tint",1.)
    m.set_shader_parameter("luminous",brightness)
    m.set_shader_parameter("richness",1.+spec*.12)
    inst.multimesh=batch
    inst.material_override=m
    inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    inst.layers=2
    inst.custom_aabb=AABB(Vector3(58.,-16.,-24.),Vector3(43.,29.,36.))
    parent.add_child(inst)
    return batch
func crown():
    # 不等高的水冠。外圈有间断，随波峰衰落先后沉入水下。
    var wave=SurfaceTool.new()
    wave.begin(Mesh.PRIMITIVE_TRIANGLES)
    var count=86
    for j in count:
        var a=TAU*j/count
        var curl=.047*cos(5.*a)+.025*sin(11.*a)+.022*sin(17.*a+.43)
        var r=1.+curl
        var h=.076+.044*cos(5.*a)+.058*sin(17.*a+.1)+.021*cos(37.*a+.36)
        var edge=Vector3(cos(a),0.,sin(a))
        var section=[edge*(r-.152)-UP*.068,edge*(r-.044)+UP*(h*.49),edge*r+UP*h,edge*(r+.085)-UP*.057]
        for k in 4:
            var value=.49+.26*(k/3.)+.15*maxf(.0,sin(a*13.))
            wave.set_color(Color(value*.89,value*.975,value))
            wave.add_vertex(section[k])
    for j in count:
        if j in [5,6,7,13,14,21,24,25,36,37,38,47,48,55,62,67,68,69,73,82]:continue
        for k in 3:
            var p=j*4+k
            var q=(j+1)%count*4+k
            for id in [p,q,p+1,q,q+1,p+1]:wave.add_index(id)
    wave.generate_normals()
    return wave.commit()
func prepare(world,parent,sound,bits):
    g=world
    audio=sound
    random.seed=96351
    var used=[]
    for c in bits:
        var v=c[3]
        var origin=c[1].origin
        if origin.x<72. or origin.x>83.3 or origin.y<g.spec.water+.22:continue
        var duration=(v.y+sqrt(v.y*v.y+4.*6.23*(origin.y-g.spec.water)))/12.46
        var point=origin+v*duration-UP*6.23*duration*duration
        var moment=c[2]+duration
        if moment>1.69:continue
        var seen=false
        for p in used:
            if point.distance_squared_to(p)<1.79:seen=true
        if seen:continue
        used.append(point)
        var scale=random.randf_range(.52,.92) if origin.y<.7 else random.randf_range(.76,1.27)
        wakes.append({"point":point,"delay":moment,"weight":scale,"hit":false})
        var iterations=19 if g.quality<=1 else 42
        for j in iterations:
            var theta=j*2.399963+random.randf_range(-.14,.14)
            var axis=Vector3(cos(theta),0.,sin(theta))
            var speed=scale*random.randf_range(1.4,3.32)
            var high=scale*random.randf_range(1.4,6.33)
            var size=random.randf_range(.013,.038)*(1.87 if j%5==1 else 1.)
            var pulse=random.randf_range(.0,.142)
            var shade=random.randf_range(.68,1.)
            sparks.append([point+axis*random.randf_range(.16,.42),speed*axis+UP*high,moment+pulse,size,Color(shade,shade,shade)])
        if used.size()>=(9 if g.quality<=1 else 18):break
    var drop=SphereMesh.new()
    drop.radius=1.
    drop.height=2.
    drop.radial_segments=6
    drop.rings=3
    pool=build(parent,drop,maxi(1,sparks.size()),"d3f2f0",.21,.13)
    rings=build(parent,crown(),maxi(1,wakes.size()),"b8e4da",.33,.126)
func apply(t,water):
    if wakes.is_empty():return
    var n=0
    for w in wakes:
        var age=t-w.delay
        if age<.0 or age>.96:continue
        if not w.hit:
            w.hit=true
            if played in [0,3,7,10]:audio.sound("surface",-9.-float(played)*.3,.17)
            if played%4==0:
                g.surface.impact_origin=Vector2(w.point.x,w.point.z)
                g.surface.impact_age=.0
            played+=1
        var r=.25+1.50*pow(age,.76)*w.weight
        var now=w.point
        var strength=1.-smoothstep(.014,.82,age)
        now.y=water-.024-.030*(1.-strength)
        var tone=.53+strength*.41
        rings.set_instance_color(n,Color(tone,tone,tone))
        var crest=(Basis(UP,w.point.z*2.11+age*.21)*Basis.IDENTITY.scaled(Vector3(r,1.24*strength*w.weight+.09,r*(.896+.092*sin(w.point.x)))))
        rings.set_instance_transform(n,Transform3D(crest,now))
        n+=1
    rings.visible_instance_count=n
    var used=0
    for dot in sparks:
        var age=t-dot[2]
        if age<.0:continue
        var at=dot[0]+dot[1]*age-UP*5.56*age*age
        if at.y<water-.04 or age>1.28:continue
        var v=dot[1]-UP*11.12*age
        var u=v.normalized()
        var a=u.cross(Z).normalized()
        var r=dot[3]*(1.-smoothstep(.44,1.29,age))
        var basis=Basis(a*r,u*r*(1.+v.length()*.44),a.cross(u)*r)
        pool.set_instance_color(used,dot[4])
        pool.set_instance_transform(used,Transform3D(basis,at))
        used+=1
    pool.visible_instance_count=used
    if t>3.03:
        pool.visible_instance_count=0
        rings.visible_instance_count=0
        sparks.clear()
        wakes.clear()

