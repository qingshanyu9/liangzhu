extends Node3D
# 同一枝上的花共享风向和坐标。镜头走近时只换几何精度，保持花梗和花心位置。
const FLOWER=preload("res://Floret.gdshader")
var foliage=ShaderMaterial.new()
var positions=PackedVector3Array()
var scales=PackedFloat32Array()
var kinds=PackedInt32Array()
var tiers=PackedInt32Array()
var frames:Array[Transform3D]=[]
var paint:Array[Color]=[]
var slots:Array[MultiMesh]=[]
var draw_calls:Array[MultiMeshInstance3D]=[]
var order=[]
var find_index=PackedInt32Array()
var seen=Vector3(1234.,5678.,1234.)
var facing=Vector3.FORWARD
var counts=[]
var ids:int=0
var variant_count:int=6
var done=false
var anchor:Camera3D
var fidelity:int=3
func season_detail(request:int):
    fidelity=request
    if not done:return
    for i in draw_calls.size():
        var draw=draw_calls[i]
        if not is_instance_valid(draw):continue
        var level=i%4
        draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if fidelity>=1 and level<=2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        draw.layers=1 if fidelity>=2 and level>=2 else 2
    update()

func v(a):
    return Vector3(a[0],a[1],a[2])
func setup(g):
    var path="res://land/Flora%02d.glb"%g.stage
    if not ResourceLoader.exists(path):return
    name="花枝"
    anchor=g.cam
    preload("res://SpringFamily.gd").bind(foliage,FLOWER,2)
    foliage.set_shader_parameter("chapter",g.stage)
    g.mats["Petalwood"]=foliage
    var source=JSON.parse_string(FileAccess.get_file_as_string("res://land/flora%02d.json"%g.stage))
    for twig in source:variant_count=maxi(variant_count,int(twig[0])+1)
    counts.resize(variant_count)
    counts.fill(0)
    ids=source.size()
    find_index.resize(ids)
    tiers.resize(ids)
    tiers.fill(-1)
    for twig in source:
        var kind=int(twig[0])
        counts[kind]+=1
        var base=v(twig[1])
        var u=v(twig[2])
        var n=v(twig[3])
        var w=v(twig[4])
        var c=twig[5]
        kinds.append(kind)
        frames.append(Transform3D(Basis(u,n,w),base))
        paint.append(Color(c[0],c[1],c[2],twig[6]))
        positions.append(base+n*.603 if kind<6 else base)
        scales.append(clampf((n.length()+w.length()+u.length())*.33,.56,1.54))
    # 无界面的镜头测试也要经过同一片花冠。省下绘制，只保留遮挡体积。
    if DisplayServer.get_name()=="headless":
        shield()
        return
    var templates=load(path).instantiate()
    slots.resize(variant_count*4)
    draw_calls.resize(variant_count*4)
    for j in slots.size():order.append([])
    for ob in templates.find_children("*","MeshInstance3D",true,false):
        var label=ob.name.get_slice("_",1)
        var kind=int(label[1])
        var level=int(label[3])
        var draw=MultiMeshInstance3D.new()
        draw.name=label
        add_child(draw)
        var batch=MultiMesh.new()
        batch.transform_format=MultiMesh.TRANSFORM_3D
        batch.use_custom_data=true
        batch.use_colors=RenderingServer.get_current_rendering_method()=="gl_compatibility"
        batch.mesh=ob.mesh
        batch.instance_count=counts[kind]
        if batch.use_colors:
            # 保持各株的实例色为白，叶和瓣的原染色来自 GLB 顶点。
            for k in counts[kind]:batch.set_instance_color(k,Color.WHITE)
        batch.visible_instance_count=0
        draw.multimesh=batch
        draw.material_override=foliage
        draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if level<3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        slots[kind*4+level]=batch
        draw_calls[kind*4+level]=draw
        draw.visible=false
    templates.free()
    shield()
    done=true
    print("BLOSSOM ",g.stage," sprays=",ids," groups=",counts)
    update()
func _process(_delta):
    if done and (anchor.global_position.distance_squared_to(seen)>.124 or -anchor.global_basis.z.dot(facing)<.981):update()
func place(slot:int,k:int,i:int):
    slots[slot].set_instance_transform(k,frames[i])
    slots[slot].set_instance_custom_data(k,paint[i])
    find_index[i]=k
func update():
    if not done:return
    var factor:float=[.28,.49,.79,1.][fidelity]
    var dist:float=[26.,34.5,49.,67.][fidelity]
    if anchor.global_position.y>11.5:dist=maxf(dist,122.)
    var ratio=anchor.get_viewport().get_visible_rect().size.aspect() if anchor.get_viewport() else 2.22
    var fov=cos(atan(tan(deg_to_rad(anchor.fov*.5))*ratio)+.19)
    seen=anchor.global_position
    facing=-anchor.global_basis.z
    var view=Vector3(facing.x,0.,facing.z)
    var outside=absf(facing.y)<.83
    var changed=PackedByteArray()
    changed.resize(slots.size())
    for i:int in ids:
        var delta:Vector3=positions[i]-seen
        var d:float=delta.length_squared()
        var previous:int=tiers[i]
        var size:float=scales[i]
        var tier:int=4
        if d<dist*dist and (not outside or delta.dot(view)>-7.8):
            var along:float=delta.dot(facing)
            var margin:float=along+1.61*size-fov*sqrt(d)
            var r0:float=1.58*size*factor+.27+(.29 if previous==0 else .0)
            var r1:float=3.73*size*factor+.71+(.54 if previous==1 else .0)
            var r2:float=9.46*size*factor+2.18+(.90 if previous==2 else .0)
            tier=0 if d<r0*r0 else (1 if d<r1*r1 else (2 if d<r2*r2 else 3))
            if fidelity<2:tier=maxi(1,tier)
            if margin<0.:tier=3 if d<114. else 4
        if previous==tier:continue
        var base:int=kinds[i]*4
        if previous>=0 and previous<4:
            var old=base+previous
            var at:int=find_index[i]
            var tail:int=order[old].pop_back()
            if tail!=i:
                order[old][at]=tail
                place(old,at,tail)
            changed[old]=1
        if tier<4:
            var slot=base+tier
            var count:int=order[slot].size()
            order[slot].append(i)
            place(slot,count,i)
            changed[slot]=1
        tiers[i]=tier
    for j in slots.size():
        if not changed[j]:continue
        var count:int=order[j].size()
        draw_calls[j].visible=count>0
        slots[j].visible_instance_count=count


func shield():
    # 只让镜头感知花枝最稠密的区域。此层不承重、不挡玩家，也不改变花瓣的透明度。
    var faces=PackedVector3Array()
    faces.resize(ids*24)
    var j=0
    for i in ids:
        var center=positions[i]
        var basis=frames[i].basis
        var single=kinds[i]>=6
        var w=basis.x*(.167 if single else .536)
        var h=basis.y*(.074 if single else .575)
        var d=basis.z*(.167 if single else .39)
        var hoop=[w,d,-w,-d,w]
        for k in 4:
            faces[j]=center+h
            faces[j+1]=center+hoop[k]
            faces[j+2]=center+hoop[k+1]
            faces[j+3]=center-h
            faces[j+4]=center+hoop[k+1]
            faces[j+5]=center+hoop[k]
            j+=6
    var volume=ConcavePolygonShape3D.new()
    volume.backface_collision=true
    volume.set_faces(faces)
    var shell=CollisionShape3D.new()
    shell.shape=volume
    var body=StaticBody3D.new()
    body.name="花序相机避让"
    body.set_meta(&"surface","Flora")
    body.collision_layer=2
    body.collision_mask=0
    body.add_child(shell)
    add_child(body)

