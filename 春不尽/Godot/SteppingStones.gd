extends RefCounted
# 桥从进场起即存在。动画仅作用于水上的三处踏石，各自越过触发点后独立计时。
const IDS=[1,2,5]
const TRIGGER=[2.34,7.44,25.13]
const DURATION=[1.28,1.35,1.49]
var g
var tr
var groups
var ink
var mat
var stones={}
var wake
var spill=[]
func setup(owner,parts):
    g=owner
    tr=g.traveller
    groups=parts
    mat=StandardMaterial3D.new()
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.vertex_color_use_as_albedo=true
    mat.no_depth_test=false
    mat.render_priority=2
    ink=ImmediateMesh.new()
    var block=MeshInstance3D.new()
    block.mesh=ink
    block.cast_shadow=0
    block.layers=2
    g.root.add_child(block)
    wake=RandomNumberGenerator.new()
    wake.seed=3162
    for i in 3:
        var at=tr.platforms[IDS[i]]
        var c=(at[0]+at[1])*.5
        var r=at[4]*.5
        for j in 68:
            var axis=Vector3(1.,0,0).rotated(Vector3.UP,TAU*j/68.)
            spill.append([i,c,axis,r*wake.randf_range(.85,1.),wake.randf_range(.084,.36),wake.randf_range(1.7,3.05),wake.randf_range(.014,.044)])
func reset():
    stones={1:-1.,2:-1.,5:-1.}
    for i in IDS:rock(i,0.)
    ink.clear_surfaces()
func still(x):
    # 单帧检查也遵守行走触发条件，不能让入口的水面提前冒石。
    for idx in IDS.size():
        var active=x>=TRIGGER[idx]
        stones[IDS[idx]]=1.6 if active else -1.
        rock(IDS[idx],1. if active else .0)
    ink.clear_surfaces()
func face(objs,pose,show):
    for item in objs:
        item.transform=pose
        item.visible=show
func rock(i,t):
    var tri=tr.platforms[i]
    var center=(tri[0]+tri[1])*.5
    var y=tr.data.water-1.22-center.y
    var axis=Vector3(.29 if i==1 else -.24,.0,1.).normalized()
    var k=smoothstep(.088,.859,t)
    var bend=(-.296 if i==1 else .265)*(1.-k)+.037*sin(PI*(t-.31)*3.)*sin(PI*t)
    var arc=Vector3(.28,0.,.15 if i==1 else -.31)*(1.-k)
    var height=y*(1.-k)+.098*sin((t-.55)*PI*2.22)*sin(PI*t)
    var off=arc+Vector3.UP*height
    var turn=Basis(axis,bend)*Basis(Vector3.UP,.11*(1.-k))
    face(groups[i],Transform3D(turn,center+off-turn*center),t>.12)
    tr.motion[i]=off
    tr.hidden[i]=t<.78
func tick(dt):
    ink.clear_surfaces()
    var run=false
    var x=tr.location.x
    for idx in IDS.size():
        var j=IDS[idx]
        var t=stones[j]
        var start=TRIGGER[idx]
        var far=tr.platforms[j][1].x+1.74
        var p=tr.garden.center(x)
        var close=absf(tr.location.z-p.z)<2.31 and tr.location.y>p.y-.68 and tr.location.y<p.y+2.16
        if t<0. and x>=start and x<=far and close and tr.phase!="swim":
            t=0.
            g.on_event("surface",j)
        if t>=0. and t<1.52:
            var d=DURATION[idx]
            stones[j]=t+dt/d
            if t<1.03:rock(j,minf(1.,stones[j]))
            run=true
    if not run or DisplayServer.get_name()=="headless":return
    ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
    for j in IDS:
        if stones[j]>=0. and stones[j]<1.52:disturb(j,stones[j])
    for w in spill:
        var t=stones[IDS[w[0]]]-w[4]-.27
        if t<.0 or t>.8:continue
        var height=t*w[5]-5.8*t*t
        if height<0.:continue
        var p=w[1]+w[2]*(w[3]+1.6*t)
        p.y=height+g.spec.water+.046
        var c=Color(1.57,2.,2.1,.76*(1.-smoothstep(.25,.62,t)))
        var v1=Vector3.UP*w[6]*1.91
        # A small octahedral drop retains its volume in the reflected view.
        var drop=[Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD]
        for k in 4:
            var v2=drop[k]*w[6]*.52
            var v3=drop[(k+1)%4]*w[6]*.52
            for v in [p-v1,p+v2,p+v3,p+v1,p+v3,p+v2]:
                ink.surface_set_color(c)
                ink.surface_add_vertex(v)
    var q=Vector3(.0,-11.,.0)
    quad(q,q,q,q,Color.TRANSPARENT,Color.TRANSPARENT)
    ink.surface_end()
func quad(p,q,a1,b1,c1,c2):
    ink.surface_set_color(c1)
    ink.surface_add_vertex(p)
    ink.surface_add_vertex(q)
    ink.surface_set_color(c2)
    ink.surface_add_vertex(a1)
    ink.surface_set_color(c1)
    ink.surface_add_vertex(p)
    ink.surface_set_color(c2)
    ink.surface_add_vertex(a1)
    ink.surface_add_vertex(b1)
func disturb(j,t):
    var x=(tr.platforms[j][0]+tr.platforms[j][1])*.5
    x.y=g.spec.water+.013
    for n in 3:
        var f=t-float(n)*.148
        if f<0. or f>1.24:continue
        var radius=.25+3.78*(1.-pow(1.-f*.72,2.))
        var w=.025*(1.-smoothstep(.3,1.23,f))+.005
        var q1=x
        var q2=x
        var c1=Color.TRANSPARENT
        for k in 85:
            var s=TAU*k/84.
            var off=Vector3(cos(s),0.,sin(s))
            var v1=radius+.073*cos(5.*s+2.2*f+n)+.04*sin(9.*s+n*.18)
            var t1=x+off*v1
            var t2=t1+off*w*(1.73+sin(13.*s-t*5.))
            var fade=smoothstep(.0,.12,f)*(1.-smoothstep(.47,1.22,f))
            var glimmer=.5+.31*cos(7.*s+3.3*f)+.19*cos(12.*s-7.8*f)
            var c2=Color(.82,1.23,1.14,.6*fade*smoothstep(.22,.8,glimmer))
            if k>0:quad(q1,q2,t2,t1,c1,c2)
            q1=t1
            q2=t2
            c1=c2
