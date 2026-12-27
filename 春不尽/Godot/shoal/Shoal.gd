extends RefCounted
## 红白与黄写。鱼身按脊柱逐节侧弯，玩家入水时附近的鱼加速下潜。
const UP=Vector3.UP
const BAYS=preload("res://shoal/Reaches.gd").LIST
var g
var holder
var fish=[]
var eye
var last=-1.
func setup(stage):
    g=stage
    var stock=[load("res://shoal/Kohaku.glb"),load("res://shoal/KiUtsuri.glb")]
    var coat=ShaderMaterial.new()
    preload("res://SpringFamily.gd").bind(coat,preload("res://Ink.gdshader"),0)
    coat.set_shader_parameter("luminous",.258)
    coat.set_shader_parameter("richness",1.06)
    holder=Node3D.new()
    holder.name="Carp"
    g.root.add_child(holder)
    var rng=RandomNumberGenerator.new()
    rng.seed=872+g.stage
    for bay in BAYS[g.stage-1]:
        var home=Vector3(bay[0],bay[1],bay[2])
        var group=2 if bay[3]>=1.21 else 1
        var signum=1. if rng.randf()>.5 else -1.
        var phase=rng.randf()*TAU
        var orbit=signum*rng.randf_range(.51,.73)/sqrt(bay[3]*bay[4])
        for i in group:
            var color=int(i==1 or (group==1 and rng.randf()>.46))
            var rig=stock[color].instantiate()
            rig.name="Pond%02d"%fish.size()
            holder.add_child(rig)
            var skeleton=rig.find_children("*","Skeleton3D",true,false)[0]
            var joints=PackedInt32Array()
            for k in 12:
                var id=skeleton.find_bone(("Vertebra%02d"%k) if k<10 else ("Pectoral%d"%(k-10)))
                assert(id>=0)
                joints.append(id)
            for mesh in rig.find_children("*","MeshInstance3D",true,false):
                mesh.material_override=coat
                mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
                mesh.layers=2
                mesh.custom_aabb=AABB(Vector3(-.47,-.24,-.32),Vector3(.88,.5,.64))
                mesh.lod_bias=.8
            var reach=Vector2(bay[3],bay[4])*(.97 if i==0 else .79)
            var speed=rng.randf_range(.82,1.16)
            var size=rng.randf_range(.84,1.08) if i==0 else rng.randf_range(.66,.9)
            if bay[3]<1.:size*=.81
            fish.append({"rig":rig,"arm":skeleton,"j":joints,"base":home,"range":reach,"pulse":rng.randf()*TAU,
                "pace":orbit,"angle":phase-i*signum*.86,"speed":speed,"beat":rng.randf()*TAU,"dive":0.,"size":size,
                "depth":rng.randf_range(.159,.244)+.045*i})
func update():
    var t=g.t
    if is_equal_approx(last,t):return
    var dt=clampf(t-last,0.,.084) if last>=0. else 0.
    last=t
    eye=g.cam.position
    if g.stage==2:holder.position.y=g.waters[0].position.y-g.spec.water
    for carp in fish:
        var distance=carp.base.distance_squared_to(eye)
        var limit=[100.,196.,340.,530.][g.quality]
        var active=distance<limit
        carp.rig.visible=active
        var phase=carp.pulse
        var swim_speed=carp.speed*(.86+.19*cos(.91*t+phase))+.9*carp.dive
        carp.angle+=dt*carp.pace*swim_speed
        carp.beat+=dt*(6.9*swim_speed+1.54)
        if not active:continue
        var u=carp.angle
        var x=carp.range.x*cos(u)
        var z=carp.range.y*sin(u)
        var natural=sin(.81*t+phase)
        var skim=Vector3(x,-carp.depth+.034*natural,z)
        var p=carp.base+skim
        var wariness=1.-smoothstep(.29,1.75,p.distance_to(g.traveller.location))
        carp.dive=lerpf(carp.dive,wariness,1.-exp(-dt*(6. if wariness>carp.dive else 1.2)))
        p.y-=.31*carp.dive
        var v=Vector3(-carp.range.x*sin(u)*carp.pace,.024*cos(.81*t+phase)-(wariness-carp.dive)*.26,
            carp.range.y*cos(u)*carp.pace).normalized()
        var side=v.cross(UP).normalized()
        var axial=Basis(v,side.cross(v),side)
        var roll=.066*sin(carp.beat)*(.8+carp.dive)
        carp.rig.transform=Transform3D(axial*Basis(Vector3.RIGHT,roll)*Basis(Vector3.UP,.048*sin(carp.beat-.34))*carp.size,p)
        var arm=carp.arm
        for j in 10:
            var bend=(.013+.04*carp.dive+.20*pow(float(j)/9.,2.6))*sin(carp.beat-.61*j)
            if j>=3 and j<=7:bend+=.027*signf(carp.pace)
            arm.set_bone_pose_rotation(carp.j[j],Quaternion(UP,bend))
        for j in 2:
            var swing=(.14+.26*sin(carp.beat*.73+j*.07))*(1 if j==1 else -1)
            arm.set_bone_pose_rotation(carp.j[10+j],Quaternion(Vector3.RIGHT,swing))

