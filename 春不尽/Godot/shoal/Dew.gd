extends RefCounted
## 露珠是附在荷叶三角面上的微型实体，叶柄、叶面与珠体共用相同的水面起伏函数。
var clusters:Array[MultiMeshInstance3D]=[]
func plant(g):
    if g.stage>3 or not g.mats.has("Lily"):return
    var data=JSON.parse_string(FileAccess.get_file_as_string("res://land/dew.json"))[str(g.stage)]
    var sphere=SphereMesh.new()
    sphere.radius=1.
    sphere.height=2.
    sphere.radial_segments=10
    sphere.rings=5
    var m=g.mats["Lily"].duplicate()
    m.set_shader_parameter("layer",8)
    g.mats["Dew"]=m
    for leaf in g.land.find_children("Lily_*","MeshInstance3D",true,false):
        var key=String(leaf.name)
        if not data.has(key):continue
        for drops in data[key]:
            var mesh=MultiMesh.new()
            mesh.mesh=sphere
            mesh.transform_format=MultiMesh.TRANSFORM_3D
            mesh.instance_count=drops.size()
            for i in drops.size():
                var a=drops[i]
                var p=Vector3(a[0],a[1],a[2])
                var normal=Vector3(a[3],a[4],a[5]).normalized()
                var t=normal.cross(Vector3.FORWARD).normalized()
                var axis=Basis(t,normal,t.cross(normal))
                var size=a[6]
                axis=axis*Basis.from_scale(Vector3(size,size*.69,size*.903))
                mesh.set_instance_transform(i,Transform3D(axis,p))
            var cluster=MultiMeshInstance3D.new()
            cluster.multimesh=mesh
            cluster.material_override=m
            cluster.visibility_range_end=10.7
            cluster.visibility_range_end_margin=.38
            cluster.extra_cull_margin=.048
            cluster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            cluster.layers=2
            leaf.add_child(cluster)
            clusters.append(cluster)
func level(tier:int):
    for cluster in clusters:
        cluster.visible=tier>=2
        cluster.visibility_range_end=10.7 if tier==3 else 6.2
