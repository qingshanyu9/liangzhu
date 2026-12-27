extends RefCounted
# 低分辨率的实景镜面。一处池面只使用一架反射相机。
var vp:SubViewport
var mirror:Camera3D
var g
var wet
var last_level=-100.
var quality=true
var mobile=OS.has_feature("mobile") or RenderingServer.get_current_rendering_method()=="mobile"
var liquid={}
var tier=3
var last_camera=Vector3(9999.,0.,0.)
var last_forward=Vector3.ZERO
var last_tick:int=-900
var local_light=[]
var geo=[]
var leaves
var marks=[]
var last_size=Vector2i.ZERO
var level:MeshInstance3D
var wake=Vector2.ZERO
var wake_origin=Vector2.ZERO
var last_step=Vector3.ZERO
var impact_age=4.
var impact_origin=Vector2.ZERO
var in_water=false
func setup(garden,pond,sheet):
    g=garden
    level=sheet
    level.mesh.size=Vector2(1184.,1184.)
    level.mesh.subdivide_width=11
    level.mesh.subdivide_depth=11
    wet=pond
    for id in ["glint","lagoon","wave_map"]:
        liquid[id]=pond.get_shader_parameter(id)
    quality=DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("simple")
    wet.set_shader_parameter("season",g.stage)
    if not quality:return
    vp=SubViewport.new()
    vp.size=Vector2i(704,317)
    vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
    vp.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
    vp.disable_3d=false
    vp.world_3d=g.get_world_3d()
    vp.use_hdr_2d=true
    vp.msaa_3d=Viewport.MSAA_DISABLED
    vp.mesh_lod_threshold=8.
    g.root.add_child(vp)
    mirror=Camera3D.new()
    mirror.cull_mask=1 | (1<<14)
    vp.add_child(mirror)
    mirror.near=.28
    mirror.far=215.
    mirror.current=true
    var e=g.env.duplicate()
    e.glow_enabled=false
    e.ssao_enabled=false
    e.ssr_enabled=false
    e.ssil_enabled=false
    e.volumetric_fog_enabled=false
    e.background_energy_multiplier*=.73
    mirror.environment=e
    wet.set_shader_parameter("image",vp.get_texture())
    for object in g.root.get_children():
        if object is OmniLight3D:local_light.append(object)
        if object.has_method("season_detail"):leaves=object
        if object is MultiMeshInstance3D:marks.append(object)
    for obj in g.land.find_children("*","MeshInstance3D",true,false):
        geo.append([obj,String(obj.name).get_slice("_",0)])
    for forest in g.land.find_children("RidgeStand*","MultiMeshInstance3D",true,false):marks.append(forest)
    var setting=g.get("quality")
    set_quality(int(setting) if setting!=null else (1 if mobile else 3))

func set_quality(requested):
    tier=clampi(int(requested),0,3)
    if not quality or not is_instance_valid(vp):return
    var channel=preload("res://PoolLite.gdshader") if tier==0 else preload("res://Pool.gdshader")
    if wet.shader!=channel:
        wet.shader=channel
        for key in liquid:wet.set_shader_parameter(key,liquid[key])
        if tier:
            wet.set_shader_parameter("image",vp.get_texture())
            wet.set_shader_parameter("season",g.stage)
    wet.set_shader_parameter("available",tier>0)
    wet.set_shader_parameter("quality_level",tier)
    vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
    vp.mesh_lod_threshold=[14.,11.,8.,5.4][tier]
    last_size=Vector2i.ZERO
    last_level=-128.
    last_tick=-900
    for light in local_light:
        if not is_instance_valid(light):continue
        light.distance_fade_enabled=true
        light.distance_fade_begin=[4.,7.2,10.5,14.8][tier]
        light.distance_fade_length=[2.1,3.1,4.1,4.8][tier]
    var mult=[.39,.57,.8,1.][tier]
    for item in geo:
        var ob=item[0]
        if not is_instance_valid(ob):continue
        var tag=item[1]
        var distance=0.
        var lod=.91
        match tag:
            "Kiln","Frieze","Brass":
                distance=31.
                lod=.37
            "Jade","Timber","Tile","Limestone","Ceramic","Porcelain":
                distance=0.
                lod=.84
            "Blade","Litter","Shoot","Tuft","Shingle":
                distance=25.4
                lod=.72
            "Tripo","Lotus","Lily","Glow":
                distance=0. if tag=="Tripo" else 86.
                lod=.73
            "Gilt","Leaf","Bloom","Grass":
                distance=0. if tag=="Leaf" else (55. if String(ob.name).contains("Track") else 41.)
                lod=.64
            "Ground","Veils","Veil","Canopy","Twig":
                distance=0.
                if tag=="Ground":
                    ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier>=2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
                lod=.76
            "Peak":
                lod=.39
            "Meadow","Cliff":
                lod=.68
        if tag=="Rungs":lod=.84
        if tag=="Pines":lod=.59
        if distance>0.:
            ob.visibility_range_end=distance*mult
            ob.visibility_range_end_margin=2.4
        ob.lod_bias=lod*[.54,.72,.94,1.][tier]
    if is_instance_valid(leaves):leaves.season_detail(tier)
    for node in marks:
        if is_instance_valid(node) and node.multimesh:
            node.multimesh.visible_instance_count=roundi(node.multimesh.instance_count*mult)
    for m in g.mats.values():m.set_shader_parameter("quality_level",tier)
func reflect():
    var v=g.cam.global_position
    var a=g.traveller
    var p=a.location
    var rest=g.spec.water
    if absf(v.x-level.position.x)>38. or absf(v.z-level.position.z)>38.:
        level.position=Vector3(snappedf(v.x,31.),level.position.y,snappedf(v.z,31.))
    var h=g.habitat.water(p)
    var waterline=h
    if g.stage==2 and level.position.y<rest-.001:h=level.position.y
    if quality and tier>0 and g.stage==1 and (v.x>28. or v.y>10.):
        h=dominant_pond(v,rest)
    # 以真实位移计算尾流。碰到岸或停下时水纹自行散掉，干燥地面没有水特效。
    var dt=maxf(g.elapsed_frame,.001)
    var shift=Vector2(p.x-last_step.x,p.z-last_step.z)/dt
    var current=Vector2.ZERO
    var swimming=a.phase=="swim" or (a.dry() and p.y<waterline-.21)
    if swimming!=in_water:
        impact_age=0.
        impact_origin=Vector2(p.x,p.z)
        in_water=swimming
    if impact_age<1.83:
        impact_age+=dt
        wet.set_shader_parameter("impact",Vector4(impact_origin.x,impact_origin.y,impact_age,1.-smoothstep(.05,1.78,impact_age)))
    if swimming:
        if shift.length()<8.:current=shift.limit_length(2.6)
        wake_origin=Vector2(p.x,p.z)
    wake=wake.lerp(current,1.-exp(-dt*(8.9 if current.length()>.05 else 4.68)))
    wet.set_shader_parameter("wake",Vector4(wake_origin.x,wake_origin.y,wake.x,wake.y))
    last_step=p
    if not quality or tier<1:return
    var size=Vector2i(g.get_viewport().get_visible_rect().size)
    if size!=last_size and size.y>0:
        var width=([0,278,384,512] if mobile else [0,336,504,736])[tier]
        vp.size=Vector2i(width,roundi(float(width)*size.y/size.x))
        last_size=size
    var f=-g.cam.global_basis.z
    var tick=Engine.get_process_frames()
    var delta=tick-last_tick
    var limit=([0,5,3,2] if mobile else [0,4,2,1])[tier]
    var moving=v.distance_squared_to(last_camera)>.0009 or f.dot(last_forward)<.999945
    var change=absf(h-last_level)>.01
    if not change and delta<(limit if moving else [0,9,5,3][tier]):return
    if change:
        for m in g.mats.values():m.set_shader_parameter("mirror_y",h)
        wet.set_shader_parameter("mirror_y",h)
        last_level=h
    last_camera=v
    last_forward=f
    last_tick=tick
    f.y=-f.y
    v.y=2.*h-v.y
    mirror.position=v
    mirror.look_at(v+f,Vector3.UP if absf(f.y)<.999 else Vector3.FORWARD)
    mirror.fov=g.cam.fov
    mirror.keep_aspect=g.cam.keep_aspect
    vp.render_target_update_mode=SubViewport.UPDATE_ONCE

# 池塘门内外相差三米。用镜头向两块真实水面投射九条射线，优先反射视野中较大的一池。
# 给边缘留出回差，防止镜头在池界附近轻微摆动时反射高度反复跳动。
func dominant_pond(eye:Vector3,low:float)->float:
    const TOP=1.761
    if eye.y<TOP+.014:return low
    var basis:Basis=g.cam.global_basis
    var rise=tan(deg_to_rad(g.cam.fov)*.5)
    var width=rise*g.get_viewport().get_visible_rect().size.aspect()
    var coverage=0
    for h in [-.76,-.33,.02]:
        var line=-basis.z+basis.y*(rise*h)
        for w in [-.68,.0,.68]:
            var dir=line+basis.x*(width*w)
            if dir.y>-.007:continue
            var at=eye+dir*((TOP-eye.y)/dir.y)
            if absf(at.x-60.56)<13. and absf(at.z-1.89)<12.7:
                coverage+=2 if w==.0 else 1
    var threshold=5 if last_level>1.6 else 7
    if eye.y<9.5 and absf(eye.z-1.89)<11. and (eye.x>47. or -basis.z.x>.44):
        threshold-=2
    return TOP if coverage>=threshold else low
