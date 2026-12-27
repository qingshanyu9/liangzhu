extends RefCounted

# 五章共用曝光曲线，光源、空气散射色和天色分别设定。镜面相机只取实景，
# 倒影和真实物体的环境光方向保持一致。
static func grade(g,pond):
    var e:Environment=g.env
    var s:DirectionalLight3D=g.sun
    var i:int=g.stage-1
    var dark=i==2 or i==4
    g.cam.far=272.
    var full=RenderingServer.get_current_rendering_method()=="forward_plus"
    var sky=Sky.new()
    var sky_mat=ShaderMaterial.new()
    sky_mat.shader=preload("res://Atmosphere.gdshader")
    sky_mat.set_shader_parameter("horizon",Color(["ffdbbc","dbeadb","486086","ffc265","726294"][i]))
    sky_mat.set_shader_parameter("zenith",Color(["68afd3","6facbf","081633","d75c40","1b173e"][i]))
    sky_mat.set_shader_parameter("beam",Color(["ffcf9c","fae6b5","577aba","ffc16a","9272c6"][i]))
    sky_mat.set_shader_parameter("nocturne",dark)
    var direction:Vector3=[Vector3(.39,-.74,-.47),Vector3(-.63,-.7,.64),Vector3(-.25,-.85,-.36),Vector3(-.73,-.68,-.58),Vector3(-.64,-.61,-.46)][i].normalized()
    sky_mat.set_shader_parameter("star_dir",-direction)
    sky.sky_material=sky_mat
    sky.process_mode=Sky.PROCESS_MODE_QUALITY
    sky.radiance_size=Sky.RADIANCE_SIZE_128
    e.sky=sky
    e.background_mode=Environment.BG_SKY
    e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
    e.background_energy_multiplier=[1.23,1.25,.56,1.15,.65][i]
    e.fog_light_color=Color(["ffe1c8","c1e6db","4b7fa4","f6b378","8276bb"][i])
    e.fog_density=[.967,.979,.951,.987,.964][i]
    e.fog_sky_affect=.083 if dark else .41
    e.fog_depth_curve=[1.09,1.14,1.16,1.21,1.18][i]
    e.fog_depth_begin=[7.2,6.13,4.91,5.82,6.76][i]
    e.fog_depth_end=[133.,152.,132.,127.,153.][i]
    e.fog_light_energy=[.92,.84,.47,.84,.63][i]
    e.volumetric_fog_enabled=full
    e.volumetric_fog_albedo=Color(["ffe3dc","d8fcff","80b4ec","ffd3aa","aea7ec"][i])
    e.volumetric_fog_density=[.0055,.0064,.0079,.0074,.0079][i]
    e.volumetric_fog_length=54.
    e.volumetric_fog_sky_affect=.16
    e.volumetric_fog_anisotropy=.46
    e.volumetric_fog_ambient_inject=.4
    e.volumetric_fog_temporal_reprojection_enabled=true
    e.volumetric_fog_temporal_reprojection_amount=.68
    e.ssao_enabled=full
    e.ssao_intensity=2.78
    e.ssao_power=1.57
    e.ssao_radius=.76
    e.ssao_detail=.53
    e.ssao_light_affect=.29
    e.ssil_enabled=full
    e.ssil_radius=3.18
    e.ssil_intensity=.87
    e.ssil_sharpness=.84
    e.ssil_normal_rejection=.87
    e.ssr_enabled=false # 水面由独立的离屏反射相机渲染，避免重复做 SSR。
    s.light_color=Color(["fff0d8","ffeabf","94dfff","ffbb7d","ffcded"][i])
    s.light_energy=[1.52,1.78,1.43,1.74,1.65][i]
    s.light_volumetric_fog_energy=[1.18,1.11,1.24,1.43,1.11][i]
    s.light_angular_distance=.0
    s.shadow_blur=1.15
    s.directional_shadow_max_distance=37.4
    s.directional_shadow_blend_splits=true
    s.directional_shadow_split_1=.39
    s.shadow_bias=.071
    s.shadow_normal_bias=.91
    s.look_at(direction)
    e.ambient_light_color=Color(["b5c5dc","b5cfdc","7493c4","eab6ae","a3a4eb"][i])
    e.ambient_light_energy=[.55,.52,.34,.53,.395][i]
    e.glow_bloom=[.011,.015,.018,.017,.021][i]
    e.glow_intensity=[.63,.63,.78,.69,.82][i]
    e.glow_hdr_threshold=[1.11,1.08,.92,1.,.98][i]
    e.tonemap_mode=Environment.TONE_MAPPER_ACES
    e.tonemap_white=6.68
    e.tonemap_exposure=[.912,.938,.947,.955,.979][i]
    e.adjustment_enabled=true
    e.adjustment_saturation=.931
    e.adjustment_contrast=1.041
    e.adjustment_brightness=.988
    # 无法使用 Vulkan 的设备采用 sRGB 灯光。对白天廊下和夜间山谷分别补足间接光，
    # 保留屋檐与花木分界，避免自动降级后全黑。Forward+ 与 Mobile 的曝光不变。
    if RenderingServer.get_current_rendering_method()=="gl_compatibility":
        e.ambient_light_energy=[.72,.68,.76,.62,.65][i]
        e.tonemap_exposure=[.88,.89,1.052,.88,1.045][i]
        s.light_energy*=[.81,.74,.87,.80,.75][i]
        e.adjustment_contrast=.957
        e.adjustment_saturation=.86
        e.fog_light_energy=[.87,.87,.73,.79,.79][i]
        e.fog_depth_end*=(.76 if dark else .9)
    pond.set_shader_parameter("lagoon",Color(["196862","2b897c","103950","655349","2d3664"][i]))
    pond.set_shader_parameter("glint",Color(["88cdbc","aadbd0","6ba3b8","e9ba73","bd94c6"][i]))
    pond.set_shader_parameter("wave_map",preload("res://paint/Tide.png"))
    for tag in ["Moss","Shingle"]:
        if not g.mats.has(tag):continue
        var mat:ShaderMaterial=g.mats[tag]
        mat.shader=preload("res://StoneGarden.gdshader")
        mat.set_shader_parameter("layer",7 if tag=="Moss" else 0)
        mat.set_shader_parameter("season",g.stage)
        mat.set_shader_parameter("waterline",g.spec.water)
    if g.mats.has("Tuft"):
        var grass:ShaderMaterial=g.mats["Tuft"]
        preload("res://SpringFamily.gd").bind(grass,preload("res://Thicket.gdshader"),1)
        grass.set_shader_parameter("plant",5)
        grass.set_shader_parameter("gust",.093)
        grass.set_shader_parameter("palette",g.stage)
    if i==2 and g.mats.has("Tripo"):
        g.mats["Tripo"].set_shader_parameter("kind",7)
    if g.mats.has("Pines"):
        g.mats["Pines"].set_shader_parameter("kind",3)
        g.mats["Pines"].set_shader_parameter("wind",.024)
    if g.mats.has("Woven"):
        var boards:ShaderMaterial=g.mats["Woven"]
        boards.shader=preload("res://Joinery.gdshader")
        boards.set_shader_parameter("kind",9)
        boards.set_shader_parameter("season",g.stage)
        boards.set_shader_parameter("paint",preload("res://paint/Frieze.png"))
    for mat in g.mats.values():
        mat.set_shader_parameter("weave",preload("res://paint/Weave.png"))
    if dark:
        var orb=MeshInstance3D.new()
        var qm=SphereMesh.new()
        var shader=ShaderMaterial.new()
        shader.shader=preload("res://Pearl.gdshader")
        if i==4:
            shader.set_shader_parameter("shell",Color("bcabf3"))
            shader.set_shader_parameter("core",Color("ffe5bd"))
        qm.radius=13.7 if i==2 else 23.8
        qm.height=2.*qm.radius
        qm.radial_segments=72
        qm.rings=36
        qm.material=shader
        orb.name="望月"
        orb.mesh=qm
        orb.position=Vector3(76.,15.34,1.2) if i==2 else Vector3(110.5,23.4,.6)
        orb.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        g.root.add_child(orb)
    for ob in g.land.find_children("*","MeshInstance3D",true,false):
        var tag=ob.name.get_slice("_",0)
        if tag in ["Cascade","Foam"]:
            var mat=g.mats[tag]
            mat.shader=preload("res://Cascade.gdshader")
            mat.set_shader_parameter("foam",tag=="Foam")
            mat.set_shader_parameter("mist",Color("ddf8ef" if i<=1 else "8ac6e9"))
            mat.set_shader_parameter("wave_map",preload("res://paint/Tide.png"))
            ob.material_override=mat
            ob.cast_shadow=0
        if tag in ["Glow","Gilt","Pearl","Silk","Brass","Blade","Twig","Frieze","Tile","Kiln","Shoot","Orchid","Porcelain","Grass","Litter","Ground","Veils","Lotus","Pines","Tuft","Shingle"]:
            ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        # 反射相机中剔除檐钉、远山边饰、隐藏层和暂用的散射体。
        if tag in ["Brass","Kiln","Tile","Litter","Frieze","Pearl","Gilt","Porcelain","Shoot","Blade","Grass","Clouds","Twig","Tuft","Shingle"]:
            ob.layers=2
        if tag=="Clouds" or ob.name=="Pearl_SeaCloud":
            ob.visible=false
    if i==2:
        for l in [Vector3(3.,2.,1.),Vector3(8.,3.,-.2),Vector3(11.,7.,-1.),Vector3(23.,7.6,.45)]:
            var light=OmniLight3D.new()
            light.position=l
            light.light_color=Color("74dcff")
            light.light_energy=.68 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else .94
            light.light_volumetric_fog_energy=.59
            light.omni_range=5.41
            g.root.add_child(light)

        # 石灯笼的暖光洒到花朵和桥栏上。右侧末灯随花轿让位。
        for site in [Vector3(23.34,6.71,-2.31),Vector3(23.34,6.71,.51),Vector3(26.19,6.71,-1.56),Vector3(26.19,6.71,2.11)]:
            var lamp=OmniLight3D.new()
            lamp.position=site
            lamp.light_color=Color("ff9f4a")
            lamp.light_energy=.52 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else .83
            lamp.light_volumetric_fog_energy=.21
            lamp.omni_range=2.67
            g.root.add_child(lamp)
    attach_hills(g)

# 林缘始终附着在坡面的局部坐标内。崩落或远摄时随地表整片移动。
static func attach_hills(g):
    if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("bare_terrain"):return
    var path="res://land/woods%02d.res"%g.stage
    if not ResourceLoader.exists(path):return
    var group=g.land.find_child("Peak_Watershed",true,false)
    if not is_instance_valid(group):return
    var pack=load(path)
    var parts=pack.get_meta(&"groves",[])
    if parts.is_empty():return
    var marker=g.land.find_child("Pines_Watershed",true,false)
    if is_instance_valid(marker):marker.visible=false
    var portable=OS.has_feature("mobile") or RenderingServer.get_current_rendering_method()!="forward_plus"
    var stand=0
    for item in parts:
        var mm=MultiMeshInstance3D.new()
        var species=int(item[0])
        var stone=species==3
        mm.multimesh=item[1]
        mm.name="RidgeStand%d"%stand
        stand+=1
        mm.material_override=g.mats["Cliff" if stone else "Pines"]
        mm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mm.lod_bias=.62 if portable else 1.
        mm.layers=2 if portable or species==2 else 1
        mm.extra_cull_margin=1.2
        group.add_child(mm)
