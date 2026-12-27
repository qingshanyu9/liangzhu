extends RefCounted
## 在现有地形上续接水榭、将倒的桥、花轿、归冢与高台。
const UP=Vector3.UP
const Z=Vector3.BACK
const X=Vector3.RIGHT
const GOALS=[
    Vector3(61.13,2.20,5.94),
    Vector3(70.60,1.36,-1.38),
    Vector3(25.79,5.80,-.285),
    Vector3(26.36,-7.59,.42),
    Vector3(71.47,6.035,.0)]
var g
var sound
var destination=Vector3.ZERO
var parts:Array=[]
var broken:Array=[]
var time=.0
var marks:Node3D
var random=RandomNumberGenerator.new()
var shading={}
var light:OmniLight3D
var crack=[]
var water_colors=[]
var flare
var filaments
var scene
var spindrift
var whole_bridge:Node3D
var bridge_parts:Node3D
var task_done=false
func init(game,audio):
    g=game
    sound=audio
    random.seed=1886
    destination=GOALS[g.stage-1]
    marks=Node3D.new()
    marks.name="Destination"
    g.root.add_child(marks)
    match g.stage:
        1:boardwalk()
        2:bridge()
        3:chair()
        4:memorial()
        5:summit()
    var p=destination+UP*1.56
    var focus=OmniLight3D.new()
    focus.position=p+Vector3(-1.,1.1,1.13)
    focus.light_color=Color("ffd69e")
    focus.light_energy=[.32,.30,1.64,1.05,.71][g.stage-1]
    focus.omni_range=5.1
    focus.omni_attenuation=1.52
    marks.add_child(focus)
    light=focus
func reached():
    var p=g.traveller.location
    var delta=p-destination
    if g.flying:
        return delta.slide(UP).length()<2.24 and delta.y<4.45 and delta.y> -1.
    if not g.traveller.backed():return false
    if absf(delta.y)>.82:return false
    if g.stage==1:return delta.slide(UP).length()<1.01
    return delta.x>=-.53 and delta.x<=1.67 and absf(delta.z)<(1.8 if g.stage==5 else 1.58)
func palette(key):
    if not key in shading:
        if key in ["lamp","gold","moss","earth","silk"]:
            var simple=StandardMaterial3D.new()
            simple.albedo_color=Color({"lamp":"ffca88","gold":"c49b57","moss":"6f834e","earth":"725946","silk":"ad2618"}[key])
            simple.roughness=.28 if key=="gold" else .86
            simple.metallic=.72 if key=="gold" else .02
            if key=="lamp":
                simple.emission_enabled=true
                simple.emission=Color("ffbc6d")
                simple.emission_energy_multiplier=2.31
            shading[key]=simple
        else:
            var material=ShaderMaterial.new()
            material.shader=preload("res://story/Etching.gdshader")
            material.set_shader_parameter("tone",Color(key))
            material.set_shader_parameter("factor",1.)
            material.set_shader_parameter("stone",not key in ["965d42","986448","814334","905438","85503b"])
            shading[key]=material
    return shading[key]
func part(parent,mesh,p,key,basis=Basis.IDENTITY):
    var obj=MeshInstance3D.new()
    parent.add_child(obj)
    obj.transform=Transform3D(basis,p)
    obj.mesh=mesh
    obj.material_override=palette(key)
    return obj
func box(parent,p,size,key,basis=Basis.IDENTITY):
    var m=BoxMesh.new()
    m.size=size
    return part(parent,m,p,key,basis)
func cyl(parent,p,r,t,h,key,faces=16):
    var m=CylinderMesh.new()
    m.height=h
    m.top_radius=t
    m.bottom_radius=r
    m.radial_segments=faces
    m.rings=1
    return part(parent,m,p,key)
func wall(p,size,basis=Basis.IDENTITY,surface="Plank"):
    var obj=StaticBody3D.new()
    obj.transform=Transform3D(basis,p)
    obj.collision_layer=1
    obj.collision_mask=0
    obj.set_meta("surface",surface)
    obj.set_meta("track",-1)
    var cs=CollisionShape3D.new()
    var mesh=BoxShape3D.new()
    mesh.size=size
    cs.shape=mesh
    obj.add_child(cs)
    marks.add_child(obj)
func craft(name,position=Vector3.ZERO,orient=Basis.IDENTITY):
    var model=load("res://story/"+name+".glb").instantiate()
    model.transform=Transform3D(orient,position)
    marks.add_child(model)
    for elem in model.find_children("*","MeshInstance3D",true,false):
        var tag=String(elem.name).get_slice("_",0)
        var key="Craft"+tag
        if not g.mats.has(key):
            var paint=ShaderMaterial.new()
            paint.shader=preload("res://story/Craft.gdshader")
            var codes=["Stone","Wood","Lacquer","Gilt","Copper","Glow","Earth","Moss","Floret"]
            paint.set_shader_parameter("grain_class",codes.find(tag))
            g.mats[key]=paint
        elem.material_override=g.mats[key]
        if tag in ["Glow","Floret"]:elem.cast_shadow=0
        if tag in ["Moss","Earth","Floret"]:elem.layers=2
    return model
func point_light(where,tint,strength,radius):
    var source=OmniLight3D.new()
    source.position=where
    source.light_energy=strength
    source.light_color=Color(tint)
    source.omni_range=radius
    source.omni_attenuation=1.35
    source.distance_fade_enabled=true
    source.distance_fade_begin=13.
    source.distance_fade_length=6.
    marks.add_child(source)
    return source
func boardwalk():
    craft("landing")
    var points=[Vector3(47.61,2.026,2.16),Vector3(51.07,2.026,2.47),Vector3(56.92,2.026,3.68),Vector3(60.53,2.026,5.13),Vector3(62.21,2.026,6.64)]
    for j in range(1,points.size()):
        var a=points[j-1]
        var b=points[j]
        var f=(b-a).normalized()
        var side=f.cross(UP)
        var basis=Basis(f,UP,side)
        var width=2.27
        var span=a.distance_to(b)
        wall((a+b)*.5-UP*.10,Vector3(span+.13,.20,width),basis)
        if j==4:continue
        for sign_z in [-1.,1.]:
            var edge=side*sign_z*1.012
            wall((a+b)*.5+edge+UP*.34,Vector3(span,.67,.11),basis,"Wood")
            if j==3 or j==1:point_light(a+edge+UP*1.16,"ffbe75",.74,2.15)
func fragment(p,delay,kinetic=1.):
    var obj=Node3D.new()
    obj.position=p
    if bridge_parts!=null and not task_done:bridge_parts.add_child(obj)
    else:marks.add_child(obj)
    var velocity=Vector3(random.randf_range(-1.3,1.3),random.randf_range(.32,2.43),random.randf_range(-2.16,2.16))*kinetic
    var spin=Vector3(random.randf_range(-2.3,2.3),random.randf_range(-1.,1.),random.randf_range(-1.55,1.55))
    parts.append([obj,obj.transform,delay,velocity,spin])
    return obj
func bridge():
    var a=Vector3(71.88,1.35,-1.40)
    var b=Vector3(83.69,1.35,-6.10)
    var f=(b-a).normalized()
    var side=f.cross(UP)
    var basis=Basis(f,UP,side)
    var span=a.distance_to(b)
    # 远观、行走和水中倒影只画五个材质批次。每块石头的独立轴心留到塌桥时启用。
    if ResourceLoader.exists("res://story/intact_bridge.glb"):
        whole_bridge=craft("intact_bridge",a,basis)
        bridge_parts=Node3D.new()
        bridge_parts.name="BridgeFragments"
        bridge_parts.visible=false
        marks.add_child(bridge_parts)
    var model=craft("broken_bridge",a,basis)
    var rails={}
    for obj in model.find_children("*","MeshInstance3D",true,false):
        var u=clampf(obj.position.x/span,.0,1.)
        var q=obj.position
        var name_tag=String(obj.name).get_slice("_",1)
        var pivot
        if name_tag in ["Cap","Glass","Trim","Shaft"]:
            var no=String(obj.name).get_slice("_",2)
            if not rails.has(no):
                pivot=fragment(obj.global_position-UP*.35,.0375+u*.76,1.61)
                rails[no]=pivot
            pivot=rails[no]
        else:
            pivot=fragment(obj.global_position,.075+u*.99+random.randf_range(0.,.102),1.19 if name_tag=="Rail" else .85)
        obj.reparent(pivot,true)
        if name_tag=="Glass" and u<.5:crack.append(point_light(obj.global_position,"ffd398",1.02,2.7))
    spindrift=preload("res://story/Splash.gd").new()
    spindrift.prepare(g,marks,sound,parts)
    task_done=true
    var size=span/32.
    for k in 32:
        var u=(k+.5)/32.
        var p=a.lerp(b,u)+UP*1.39*pow(sin(u*PI),1.46)
        wall(p-UP*.115,Vector3(size+.004,.23,3.385),basis,"Stone")
    # Prepare the invisible broken copy during the load. The ordinary hall is still
    # a single set of static meshes. No new shader or mesh loading on first impact.
    var stage=load("res://story/falls.glb").instantiate()
    stage.visible=false
    scene=stage
    marks.add_child(stage)
    for ob in stage.find_children("*","MeshInstance3D",true,false):
        var name_tag=String(ob.name).get_slice("_",0)
        if g.mats.has(name_tag):ob.material_override=g.mats[name_tag]
        ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
        var q=ob.position
        var off=q-destination
        var dist=off.slide(UP).length()
        var roof=q.y>4.11
        var ground=name_tag=="Plank"
        var rim=signf(off.z)
        if rim==.0:rim=1.
        var delay=.40+.16*random.randf()+clampf(dist*.036,.0,.44)
        var lateral=Vector3(-.348,0,rim).normalized()
        if ground:
            delay=1.19+.091*random.randf()+maxf(.0,3.75-absf(off.x))*.24
            if absf(off.x)<1.21:delay=3.18
            lateral.x*=.078
        elif roof:delay+=random.randf_range(-.09,.14)
        var strength=1.08 if ground else (random.randf_range(6.,10.) if roof else random.randf_range(3.78,6.04))
        var v=lateral*strength+UP*(random.randf_range(1.86,3.67) if roof else random.randf_range(-.4,.734))
        var spin=Vector3(random.randf_range(1.11,2.44)*rim,random.randf_range(-.42,.48),random.randf_range(-1.4,1.61))
        if ground:spin*=.43
        parts.append([ob,ob.transform,delay,v,spin])
func prop(name,at,scale,rot):
    var src="res://orb/"+name+".glb"
    if not ResourceLoader.exists(src):return null
    var asset=load(src).instantiate()
    marks.add_child(asset)
    asset.position=at
    asset.scale=Vector3.ONE*scale
    asset.rotation.y=rot
    return asset
func chair():
    var at=Vector3(27.74,5.821,.903)
    prop("palanquin",at,1.,PI*.5-.31)
    wall(at+UP*1.08,Vector3(1.23,2.15,1.34),Basis(UP,-.31),"Wood")
    for side in [-1,1]:
        point_light(Vector3(26.19,6.71,.275+1.835*side),"ff965c",1.72,2.98)
    point_light(at+Vector3(-1.14,2.78,-.78),"ffe2a3",1.07,2.95)
func memorial():
    var at=Vector3(27.77,-7.575,.93)
    var monument=prop("stele",at,1.,PI*.5-.12)
    if monument:
        var script="梁山伯之墓"
        for i in script.length():
            var carving=TextMesh.new()
            carving.text=script[i]
            carving.font=preload("res://ui/fonts/Ink.res")
            carving.font_size=98
            carving.pixel_size=.00191
            carving.depth=.0056
            carving.curve_step=.36
            part(monument,carving,Vector3(.0,.906+(2-i)*.196,-.224),"30261e",Basis(UP,PI))
    wall(at+UP*.99,Vector3(.55,2.,1.26),Basis(UP,-.12),"Stone")
    craft("memorial",at,Basis(UP,-.12))
    point_light(at+Vector3(-.827,.592,.41),"ffb366",1.06,1.95)
    point_light(at+Vector3(-1.23,2.47,-.3),"b5d2f3",.96,3.16)
func summit():
    var at=Vector3(71.47,5.58,.0)
    for j in 3:
        var h=.15
        var radius=2.54-j*.34
        var p=at+UP*(j+.5)*h
        cyl(marks,p,radius+.031,radius,h,"788896",48)
        cyl(marks,p+UP*.061,radius+.016,radius+.016,.021,"gold",48)
        var body=StaticBody3D.new()
        var shape=CylinderShape3D.new()
        shape.radius=radius
        shape.height=h
        var cs=CollisionShape3D.new()
        cs.shape=shape
        body.add_child(cs)
        body.position=p
        body.set_meta("surface","Jade")
        body.set_meta("track",-1)
        marks.add_child(body)
    var ornate=preload("res://story/carved.glb").instantiate()
    ornate.position=at+UP*.461
    ornate.scale=Vector3(1.38,.102,1.38)
    marks.add_child(ornate)
func prepare_crash():
    sound.sound("break",-.4,0.)
    var cut=g.traveller.location
    if is_instance_valid(whole_bridge):
        whole_bridge.visible=false
        bridge_parts.visible=true
    scene.visible=true
    for node in g.land.find_children("*","MeshInstance3D",true,false):
        var center=node.global_transform*node.get_aabb().get_center()
        var tag=String(node.name).get_slice("_",1)
        if tag=="Track07":
            node.visible=false
            continue
        var distance=center.distance_to(cut)
        var onset=.69+minf(.96,distance/47.)+random.randf_range(.0,.37)
        if tag in ["Willows03","Willows02","Estuary","WillowQuay","GardenSteps"]:
            onset=.72+random.randf_range(.0,.275)
        var amp=Vector3(random.randf_range(-.22,.18),random.randf_range(-.14,.129),random.randf_range(-.31,.31))
        var v=(center-cut).slide(UP).normalized()*random.randf_range(1.7,3.34)+UP*random.randf_range(-3.,.5)
        var base=g.land.global_transform.affine_inverse()*center
        broken.append([node,node.transform,onset,v,amp,base])
    for i in 2:
        var marker=g.root.get_node_or_null("LotusPlinth%d"%i)
        if marker:parts.append([marker,marker.transform,1.16+.35*i,Vector3(-1.,0.,0.),Vector3(.6,-.24,-.92)])
    for obj in g.root.get_children():
        if obj is Node3D and (String(obj.name).begins_with("Letter") or obj.name=="LotusCenser"):
            parts.append([obj,obj.transform,1.31,Vector3(-.14,.77,.23),Vector3(.65,.38,-.83)])
    for i in (84 if g.quality<=1 else 178):
        var a=i*2.3999
        var p=destination+Vector3(cos(a),.0,sin(a))*random.randf_range(1.42,10.7)-UP*.27
        var q=fragment(p,random.randf_range(.72,2.84),1.84)
        q.visible=false
        var r=random.randf_range(.037,.21)
        box(q,Vector3.ZERO,Vector3(r*.56,r*1.94,r*random.randf_range(.5,2.96)),["c5b18c","956542","536763","924833"][i%4])
    # Keep the light on the witness as the timber and banks fall away.
    light.light_color=Color("ffddbe")
    light.position=cut+Vector3(.88,2.14,-1.37)
    light.omni_range=4.9
func crash(t):
    for c in parts:
        var k=maxf(.0,t-c[2])
        if k<=0.:continue
        c[0].visible=true
        c[0].transform=Transform3D(Basis.from_euler(c[4]*k)*c[1].basis,c[1].origin+c[3]*k-UP*6.23*k*k)
    for c in broken:
        var k=maxf(.0,t-c[2])
        if k<=0.:continue
        var rot=Basis.from_euler(c[4]*k)
        var pivot=c[5]
        c[0].transform=Transform3D(rot*c[1].basis,pivot+rot*(c[1].origin-pivot)+c[3]*k-UP*9.14*k*k)
    for item in crack:item.light_energy=1.06*(1.-smoothstep(.24,1.,t))
    var water_y=g.spec.water-34.*smoothstep(1.58,3.53,t)
    for water in g.waters:water.position.y=water_y
    spindrift.apply(t,water_y)
    g.env.fog_light_energy=lerpf(.84,.091,smoothstep(.87,3.52,t))
    g.env.background_energy_multiplier=lerpf(1.25,.09,smoothstep(1.34,3.54,t))
    g.sun.light_energy=lerpf(1.78,.18,smoothstep(.87,3.57,t))
    light.light_energy=lerpf(.37,3.95,smoothstep(.31,2.6,t))
func perform(veil=null):
    if DisplayServer.get_name()=="headless":return
    var cam=g.cam
    var start=cam.global_position
    var player=g.traveller.location
    var opening=start-cam.global_basis.z*maxf(1.,start.distance_to(player+UP))
    var start_fov=cam.fov
    var over=[4.62,3.64,4.64,4.82,5.32][g.stage-1]
    var close_letters=[]
    if g.stage in [1,3,4,5]:
        for ob in g.root.get_children():
            if ob is Node3D and String(ob.name).begins_with("Letter") and ob.position.distance_to(player)<7.:
                close_letters.append([ob,ob.scale])
    var old_density=g.env.fog_density
    var old_end=g.env.fog_depth_end
    var mist=g.env.volumetric_fog_density
    var offset=start-(player+UP)
    var angle=atan2(offset.z,offset.x)
    var ratio=cam.get_viewport().get_visible_rect().size.aspect()
    if g.stage==2:prepare_crash()
    if not g.flying:
        g.actor.play_clip(&"Idle",.21)
        g.actor.player.speed_scale=1.
    while time<over:
        await g.get_tree().process_frame
        if not is_instance_valid(g):return
        var dt=minf(g.get_process_delta_time(),.0667)
        time+=dt
        g.elapsed_frame=dt
        g.advance_light(dt)
        var u=clampf(time/over,0.,1.)
        if not g.flying:g.actor.player.advance(dt)
        var ease=smoothstep(.0,1.,u)
        for pair in close_letters:
            if is_instance_valid(pair[0]):
                pair[0].scale=pair[1]*maxf(.003,1.-smoothstep(.015,.41,time))
                if time>.4:pair[0].visible=false
        if g.stage==1:
            var pull=Vector3(37.,66.,25.)
            var point=Vector3(31.,1.28,1.8)
            var lift=start.lerp(Vector3(57.,16.49,6.61),smoothstep(0.,.42,u))
            var boom=smoothstep(.185,.975,u)
            cam.position=lift.lerp(pull,boom)
            var look=opening.lerp(Vector3(60.,1.91,4.),smoothstep(.03,.365,u))
            cam.look_at(look.lerp(point,smoothstep(.19,.942,u)),UP)
            var end_fov=clampf(rad_to_deg(2.*atan(46.1/(ratio*pull.distance_to(point)))),32.,65.)
            cam.fov=lerpf(start_fov,end_fov,ease)
            g.env.fog_density=lerpf(old_density,minf(old_density,.26),ease)
            g.env.volumetric_fog_density=lerpf(mist,minf(.00166,mist),smoothstep(.33,.92,u))
            g.env.fog_depth_end=lerpf(old_end,159.,ease)
        elif g.stage==2:
            crash(time)
            var swing=smoothstep(.208,.995,u)
            var r=lerpf(offset.slide(UP).length(),23.14,swing)
            var a=angle+1.478*PI*swing
            var aim=player+UP
            if time>3.18 and not g.flying:
                var free=time-3.18
                g.actor.position=player-UP*6.23*free*free
                aim.y-=6.23*free*free
            # 屋檐坠落期间提前升高，随后平缓衔接环绕轨迹。
            var arch=2.42*smoothstep(.174,.391,u)*(1.-smoothstep(.39,.75,u))
            cam.position=aim+Vector3(cos(a)*r,lerpf(offset.y,16.74,smoothstep(.115,.918,u))+arch,sin(a)*r)
            cam.look_at(opening.lerp(aim,smoothstep(.04,.32,u)),UP)
            cam.fov=lerpf(start_fov,48.8,ease)
        else:
            # 先沿终点后上方升机，再缓慢移向全景。保留花轿、坟茔和高台在视线内。
            var j=g.stage-3
            # 先沿中轴退出门廊，越过树梢后再向侧面转，一直朝向建筑和来路。
            var point=[Vector3(14.68,3.06,-.28),Vector3(14.26,-3.04,-.15),Vector3(37.4,2.9,-1.01)][j]
            var front=player+Vector3(.48,.92,.0)
            var focus=opening.lerp(front,smoothstep(.028,.40,u))
            var path=smoothstep(.32,.946,u)
            focus=focus.lerp(point,path)
            var rise=[27.8,26.1,60.][j]
            var yaw=smoothstep(.45,.967,u)*[1.59,1.52,1.43][j]
            var span=lerpf([5.8,5.36,11.37][j],[4.7,5.03,12.14][j],path)
            var h=lerpf([4.35,5.84,5.12][j],rise,smoothstep(.202,.94,u))
            var arm=Vector3(-span*cos(yaw),h,span*sin(yaw))
            cam.position=start.lerp(focus+arm,smoothstep(.0,.353,u))
            cam.look_at(focus,UP)
            var horizon=[20.05,20.1,45.8][j]
            var end_fov=clampf(rad_to_deg(2.*atan(horizon/(ratio*rise))),32.,65.)
            cam.fov=lerpf(start_fov,end_fov,ease)
            g.env.fog_density=lerpf(old_density,minf(old_density,.24),ease)
            g.env.volumetric_fog_density=lerpf(mist,minf(.00168,mist),smoothstep(.25,.88,u))
            g.env.fog_depth_end=lerpf(old_end,160.,ease)
        if veil:veil.color.a=smoothstep(over-(.58 if g.stage!=2 else .44),over,time)
        g.reflections()
    if veil:veil.color.a=1.

