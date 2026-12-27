extends Node3D
## 一次进入创建一座独立小境，离开时连同空间、碰撞及镜像一起释放。
signal event(name:String,detail:int)
const INK=preload("res://Ink.gdshader")
const POOL=preload("res://Pool.gdshader")
const Brush=preload("res://Brush.gd")
const Traverse=preload("res://Traverse.gd")
var routes=JSON.parse_string(FileAccess.get_file_as_string("res://routes.json"))
var stage=1
var spec
var land:Node3D
var actor
var cam:Camera3D
var env:Environment
var root:Node3D
var sun:DirectionalLight3D
var mats={}
var pos=Vector3.ZERO
var t=0.
var loading=false
var traveller
var habitat
var sight
var guide
var elapsed_frame=.01667
var petals
var stars
var breeze=0.
var acts
var surface
var flying=false
var still=false
var palm_mat=""
var last_clock=0
var quality=3
var droplets
var defaults:Dictionary
var floor_light: float = 1.
var waters: Array = []
var shoal
var approach
func span(label):
    if OS.has_feature("editor") and OS.get_cmdline_user_args().has("timings"):
        var now=Time.get_ticks_msec()
        print("TIMING ",stage," ",label," ",now-last_clock,"ms [mesh, surface, draw, specialized] ",
            [Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
             Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)])
        last_clock=now
func make_stage(id:int,options:Dictionary):
    advance_light(0.)
    stage=id
    loading=DisplayServer.get_name()!="headless"
    quality=options.quality
    get_viewport().mesh_lod_threshold=2.
    last_clock=Time.get_ticks_msec()
    span("enter")
    if is_instance_valid(root):
        remove_child(root)
        root.queue_free()
    mats={}
    palm_mat=""
    spec=routes[stage-1]
    root=Node3D.new()
    root.visible=not loading
    add_child(root)
    land=load("res://land/Garden%02d.glb"%stage).instantiate()
    root.add_child(land)
    span("meshes")
    for ob in land.find_children("*","MeshInstance3D",true,false):
        var tag=ob.name.get_slice("_",0)
        if not mats.has(tag):
            var m=ShaderMaterial.new()
            preload("res://SpringFamily.gd").bind(m,INK,0)
            if tag in ["Wood","Bark","Shoot"]:m.set_shader_parameter("kind",1)
            if tag in ["Stone","Tile","Jade","Moss","Plaster"]:m.set_shader_parameter("kind",2)
            if tag in ["Leaf","Canopy","Veil","Bloom","Grass"]:
                m.set_shader_parameter("kind",3)
                m.set_shader_parameter("wind",{"Leaf":.018,"Canopy":.063,"Veil":.10,"Bloom":.018,"Grass":.027}[tag])
            if tag in ["Canopy","Petals"]:
                m.set_shader_parameter("kind",5 if tag=="Canopy" else 6)
                m.set_shader_parameter("wind",.049)
            m.set_shader_parameter("richness",1.075)
            if tag=="Gilt":m.set_shader_parameter("kind",4)
            if tag in ["Glow","Pearl"]:m.set_shader_parameter("luminous",(2.81 if stage==3 else 4.1) if tag=="Glow" else 1.3)
            if tag in ["Ground","Begonia","Orchid","Veils"]:
                m=ShaderMaterial.new()
                preload("res://SpringFamily.gd").bind(m,preload("res://Thicket.gdshader"),1)
                m.set_shader_parameter("garden_paint",load("res://paint/"+tag+".png"))
                m.set_shader_parameter("palette",stage)
                m.set_shader_parameter("plant",["Ground","Begonia","Orchid","Veils"].find(tag))
                m.set_shader_parameter("gust",{"Ground":.024,"Veils":.098,"Begonia":.037,"Orchid":.031}[tag])
            var timber={"Timber":0,"Wood":0,"Lacquered":1,"Plaster":2,"Limestone":3,"Jade":3,"Arch":3,"Porcelain":3,"Tile":4,"Kiln":4,"Ceramic":4,"Frieze":5,"Brick":6,"Brass":7,"Gilt":7,"Bark":8,"Twig":8,"Plank":9,"Rungs":0}
            if timber.has(tag):
                m=ShaderMaterial.new()
                m.shader=preload("res://Joinery.gdshader")
                m.set_shader_parameter("paint",preload("res://paint/Frieze.png"))
                m.set_shader_parameter("kind",timber[tag])
                m.set_shader_parameter("season",stage)
            var bank={"Cliff":0,"Peak":1,"Meadow":2,"Blade":3,"Landing":4,"Stone":0,"Lily":5,"Lotus":6}
            if bank.has(tag):
                m=ShaderMaterial.new()
                m.shader=preload("res://StoneGarden.gdshader")
                m.set_shader_parameter("layer",bank[tag])
                m.set_shader_parameter("season",stage)
                m.set_shader_parameter("waterline",spec.water)
            if tag in ["MilkyWay","Woven","Vapour"]:
                m=ShaderMaterial.new()
                m.shader=preload("res://MoonRiver.gdshader")
                m.set_shader_parameter("mode",["MilkyWay","Woven","Vapour"].find(tag))
                m.set_shader_parameter("chapter",stage)
            mats[tag]=m
        ob.material_override=mats[tag]
        ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
        if tag in ["Grass","Veil","Glow","Litter","Blade","Peak","Vapour"]:ob.cast_shadow=0
        if tag in ["Blade","Ground","Grass","Litter","Shoot","Gilt","Frieze","Brass"]:ob.layers=2
    if stage<=3 and not OS.has_feature("mobile") and not (OS.has_feature("editor") and OS.get_cmdline_user_args().has("touch")) and DisplayServer.get_name()!="headless":
        droplets=preload("res://shoal/Dew.gd").new()
        droplets.plant(self)
        preload("res://shoal/Corolla.gd").plant(self)
    var water=MeshInstance3D.new()
    var pl=PlaneMesh.new()
    pl.size=Vector2(258.,258.)
    water.mesh=pl
    water.position=Vector3(22.,spec.water,0.)
    water.cast_shadow=0
    water.layers=2
    var pond=ShaderMaterial.new()
    pond.shader=POOL
    water.material_override=pond
    root.add_child(water)
    waters.append(water)
    if stage==1:
        var basin=MeshInstance3D.new()
        var floor_plane=PlaneMesh.new()
        floor_plane.size=Vector2(26.,25.4)
        basin.mesh=floor_plane
        basin.position=Vector3(60.56,1.761,1.89)
        basin.cast_shadow=0
        basin.layers=2
        basin.material_override=pond
        root.add_child(basin)
        waters.append(basin)
    var world=WorldEnvironment.new()
    root.add_child(world)
    env=Environment.new()
    world.environment=env
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("#fff2da")
    env.background_energy_multiplier=1.56
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("#b4cbf7")
    env.ambient_light_energy=.53
    env.tonemap_mode=Environment.TONE_MAPPER_ACES
    env.tonemap_white=5.08
    env.tonemap_exposure=1.14
    env.fog_enabled=true
    env.fog_mode=Environment.FOG_MODE_DEPTH
    env.fog_depth_begin=4.
    env.fog_depth_end=74.
    env.fog_density=.94
    env.fog_depth_curve=1.54
    env.fog_light_color=Color("#ffdfd6")
    env.fog_light_energy=1.32
    env.fog_height=.02
    env.fog_height_density=.0
    env.glow_enabled=true
    env.glow_intensity=.75
    env.glow_strength=1.
    env.glow_hdr_threshold=1.01
    env.glow_bloom=.028
    env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
    env.ssao_enabled=RenderingServer.get_current_rendering_method()=="forward_plus"
    env.ssao_radius=.96
    env.ssao_intensity=2.
    env.ssao_power=1.51
    env.ssr_enabled=false
    env.ssr_max_steps=38
    sun=DirectionalLight3D.new()
    root.add_child(sun)
    sun.look_at(Vector3(-.53,-.81,-.62))
    sun.light_color=Color("#ffe2c2")
    sun.light_energy=2.98
    sun.shadow_enabled=true
    sun.directional_shadow_max_distance=32
    sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.shadow_normal_bias=1.1
    sun.light_angular_distance=.69 if stage in [1,2] else .0
    cam=Camera3D.new()
    root.add_child(cam)
    cam.near=.075
    cam.far=160.
    cam.current=true
    cam.cull_mask=3
    span("materials")
    if stage in [1,3,4]:
        var garden_flowers=preload("res://BlossomGrove.gd").new()
        root.add_child(garden_flowers)
        garden_flowers.setup(self)
    span("flowers")
    actor=load("res://zyt_ch%d/ZhuYingtai.tscn"%stage).instantiate()
    root.add_child(actor)
    actor.rotation.y=PI*.5
    if actor.has_method("live_hair"):actor.live_hair(not still,true)
    petals=Brush.cloud(root,stage,false)
    stars=Brush.cloud(root,stage,true)
    Brush.lights(root,stage)
    preload("res://Dream.gd").grade(self,pond)
    surface=preload("res://Ripple.gd").new()
    surface.setup(self,pond,water)
    span("actor")
    habitat=preload("res://Habitat.gd").new()
    await habitat.setup(self)
    span("physics")
    traveller=Traverse.new()
    traveller.setup(self)
    acts=preload("res://Acts.gd").new()
    acts.setup(self)
    sight=preload("res://Sight.gd").new()
    sight.setup(self)
    habitat.sync()
    if stage==1 or stage==2:
        shoal=preload("res://shoal/Shoal.gd").new()
        shoal.setup(self)
    defaults={"exposure":env.tonemap_exposure,"fog":env.fog_density,"sky":env.fog_sky_affect,
        "ssao":env.ssao_enabled,"ssr":env.ssr_enabled,"gi":env.ssil_enabled,"shadow":sun.directional_shadow_max_distance,
        "glow":env.glow_enabled,"vol":env.volumetric_fog_enabled}
    grade(options)
    loading=false
    root.visible=true
    pos=traveller.location
    frame(1./60.)
    span("ready")
func grade(options):
    var q=int(options.quality)
    quality=q
    if approach and approach.garden:approach.garden.grade(q)
    if droplets:droplets.level(q)
    var device=OS.has_feature("mobile") or (OS.has_feature("editor") and OS.get_cmdline_user_args().has("touch"))
    var full=RenderingServer.get_current_rendering_method()=="forward_plus"
    var v=get_viewport()
    v.mesh_lod_threshold=[5.5,3.6,2.15,1.36][q]
    v.msaa_3d=[0,0,1,1 if device else 2][q]
    if RenderingServer.get_current_rendering_method()!="gl_compatibility":
        v.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if q in [0,1] else Viewport.SCREEN_SPACE_AA_DISABLED
    adapt_size()
    adjust_light(options)
    env.ssao_enabled=full and q>=1 and defaults.ssao
    env.ssr_enabled=full and q>=2 and defaults.ssr
    env.ssil_enabled=full and q==3 and defaults.gi
    env.glow_enabled=q>0 and defaults.glow
    sun.shadow_enabled=q>0
    sun.directional_shadow_max_distance=defaults.shadow*[.4,.65,.88,1.][q]
    if actor.has_method("live_hair"):actor.live_hair(q>0,true)
    if surface.has_method("set_quality"):surface.set_quality(q)
func adapt_size():
    var q=int(quality)
    var v=get_viewport()
    var device=OS.has_feature("mobile") or (OS.has_feature("editor") and OS.get_cmdline_user_args().has("touch"))
    var actual=float(maxi(1,DisplayServer.window_get_size().y))
    var render_scale=[.61,.77,.91,1.][q] if device else [.64,.82,.96,1.][q]
    if device:render_scale=minf(render_scale, [540.,740.,976.,1232.][q]/actual)
    else:render_scale=minf(render_scale, [860.,1120.,1512.,2304.][q]/actual)
    v.scaling_3d_scale=clampf(render_scale,.4,1.)
func adjust_light(options):
    var q=int(quality)
    var full=RenderingServer.get_current_rendering_method()=="forward_plus"
    env.tonemap_exposure=defaults.exposure*pow(2.,(float(options.brightness)-.5)*1.48)
    env.fog_enabled=int(options.fog)>0
    env.fog_density=defaults.fog*(.54 if int(options.fog)==1 else 1.)
    env.volumetric_fog_enabled=full and q>=2 and defaults.vol and int(options.fog)==2
func on_event(what,idx):
    if what=="land" or what=="launch":
        breeze=.16 if what=="land" else .08
    event.emit(what,idx)
func advance_light(dt):
    t+=dt
    RenderingServer.global_shader_parameter_set(&"spring_time",t)
func tick(dt):
    elapsed_frame=dt
    advance_light(dt)
    breeze=maxf(0.,breeze-dt*1.58)
    if flying:
        acts.timer+=dt
        acts.animate_road(dt)
        habitat.sync()
    else:acts.play(dt)
    pos=traveller.location
func frame(dt):
    sight.follow(dt)
    reflections()
func reflections():
    if shoal!=null:shoal.update()
    surface.reflect()
    for m in mats.values():
        m.set_shader_parameter("hero",traveller.location)
    # 只有正在接触的木石材质需要局部遮光。手离开时复原。
    var contact=traveller.touch
    var mat_key=contact.surface if contact.progress>0. else ""
    if palm_mat!=mat_key:
        if mats.has(palm_mat):mats[palm_mat].set_shader_parameter("resting_hand",Vector4.ZERO)
        palm_mat=mat_key
    if mats.has(mat_key):
        var point=contact.spot
        mats[mat_key].set_shader_parameter("resting_hand",Vector4(point.x,point.y,point.z,smoothstep(.42,1.,contact.progress)))
    petals.set_shader_parameter("wake",traveller.location)
    petals.set_shader_parameter("gust",breeze)

func edge(seg,ending):
    var idx=1 if ending else 0
    return Vector3(seg[idx],seg[2+idx],seg[4+idx])
func center(d):
    var a=edge(spec.path[0],false)
    for seg in spec.path:
        var p=edge(seg,false)
        var q=edge(seg,true)
        if d<p.x:return a.lerp(p,clampf((d-a.x)/maxf(.01,p.x-a.x),0.,1.))
        if d<=q.x:
            var amount=(d-p.x)/(q.x-p.x)
            var base=p.lerp(q,amount)
            if stage==1 and seg[7]=="stairs":base.y+=.49*sin(amount*PI)
            if seg[7]=="river":
                base.y+=2.86*sin(PI*amount)+.47*sin(TAU*amount)
                base.z+=2.04*sin(TAU*amount)-.44*sin(TAU*2.*amount)
            return base
        a=q
    return a
