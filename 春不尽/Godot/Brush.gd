extends RefCounted
# 花瓣和流萤都是空间实体。瓣身弯曲，尖端微凹，正反面由场景光照决定。
static func petal(mote:bool):
    var st=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    if mote:
        var compass=[Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.UP,Vector3.DOWN]
        for p in compass:st.add_vertex(p)
        for k in 4:
            for id in [4,k,(k+1)%4,5,(k+1)%4,k]:st.add_index(id)
    else:
        for i in 5:
            var t=i*.25
            var width=[.056,.25,.349,.323,.179][i]
            for j in 3:
                var e=j-1.
                var v=Vector3(e*width,.15*t*t+.083*e*e+.064*t*e,t-.5)
                if i==4 and j==1:v.z-=.049
                st.set_uv(Vector2(j*.5,t))
                st.add_vertex(v)
                if i and j:
                    var id=i*3+j
                    for k in [id-4,id-3,id,id-4,id,id-1]:st.add_index(k)
    st.generate_normals()
    return st.commit()
static func cloud(root,st,motes):
    var inst=MultiMeshInstance3D.new()
    var mesh=petal(motes)
    var mat=ShaderMaterial.new()
    var rng=RandomNumberGenerator.new()
    rng.seed=568+st*234
    preload("res://SpringFamily.gd").bind(mat,preload("res://Fall.gdshader"),3)
    mat.set_shader_parameter("motes",motes)
    var d=st-1
    mat.set_shader_parameter("shadeA",Color((["fffdaa","adffec","88eaff","ffe15e","64eefe"] if motes else ["ff879a","9fc367","9bbfff","ffbc39","bb81fe"])[d]))
    mat.set_shader_parameter("shadeB",Color((["ffcade","fff3bb","d8faff","ffc4b0","ffbffe"] if motes else ["fff3e8","c7fe9e","e0eaff","ffda6c","feace9"])[d]))
    mesh.surface_set_material(0,mat)
    var mm=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.use_custom_data=true
    mm.mesh=mesh
    var mobile=OS.has_feature("mobile")
    var count=[1170,932,603,1060,1584][d] if not motes else [410,563,576,573,820][d]
    mm.instance_count=int(count*(.57 if mobile else 1.))
    inst.cast_shadow=0
    var floor_y=[-1.31,-.98,-1.1,-9.5,-3.57][d]
    mat.set_shader_parameter("floor_y",floor_y)
    mat.set_shader_parameter("terrace",st==1)
    var limit=[62.,79.,44.,42.,84.][d]
    for j in mm.instance_count:
        var p=Vector3(rng.randf_range(-4.,limit),rng.randf_range(.0,17.),rng.randf_range(-11.,11.))
        mm.set_instance_transform(j,Transform3D(Basis.IDENTITY,p))
        mm.set_instance_custom_data(j,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
    inst.multimesh=mm
    inst.layers=2 if motes else 1
    root.add_child(inst)
    inst.extra_cull_margin=24.
    return mat

static func lights(root,st):
    var records=JSON.parse_string(FileAccess.get_file_as_string("res://land/light%02d.json"%st))
    var ret=[]
    for key in records:
        var l=OmniLight3D.new()
        l.position=Vector3(key[0],key[1],key[2])
        l.light_color=Color("ff683d" if key[4] else "ffac4d")
        l.light_energy=[.79,.72,1.48,1.38,1.49][st-1]*key[3]
        l.light_volumetric_fog_energy=.26
        l.light_specular=.41
        l.omni_range=2.68*key[3] if OS.has_feature("mobile") else 3.41*key[3]
        l.distance_fade_enabled=true
        l.distance_fade_begin=8.4 if OS.has_feature("mobile") else 14.3
        l.distance_fade_length=5.
        root.add_child(l)
        ret.append(l)
    return ret
