extends RefCounted
## 原莲花节点保留在地形中，供第二章崩塌时计算轴心。只在桌面标准和极致画质替换花冠。
## 不改原始网格、荷叶、露珠、莲蓬金饰、碰撞，低档即时恢复原来的绘制层。

class Batch:
    var holder:MultiMeshInstance3D
    var batch:MultiMesh
    var used:int=0
    var bounds:AABB

    func make(anchor:Node3D,shape:Mesh,paint:ShaderMaterial,capacity:int,id:int,mask:int):
        holder=MultiMeshInstance3D.new()
        holder.name="Bud%d"%id
        holder.visible=false
        batch=MultiMesh.new()
        batch.transform_format=MultiMesh.TRANSFORM_3D
        batch.use_colors=true
        batch.mesh=shape
        batch.instance_count=capacity
        batch.visible_instance_count=0
        holder.multimesh=batch
        holder.material_override=paint
        holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        holder.lod_bias=2.8 if id<2 else 1.72
        holder.layers=mask
        anchor.add_child(holder)

    func put(at:Transform3D,tint:Color):
        if used==0:
            bounds=AABB(at.origin,Vector3.ZERO)
        else:
            bounds=bounds.expand(at.origin)
        batch.set_instance_transform(used,at)
        batch.set_instance_color(used,tint)
        used+=1

    func flush():
        if used>0:holder.custom_aabb=bounds.grow(.48)
        batch.visible_instance_count=used
        holder.visible=used>0

class Beds:
    extends Node
    const RECORDS=preload("res://shoal/CorollaRows.gd").BEDS
    const LABELS=["OpenNear","CupNear","OpenMid","CupMid","OpenFar","CupFar","Anther"]
    var host
    var sites:Array=[]
    var flowers:Array=[]
    var pools:Array=[]
    var last_quality:int=-1
    var last_eye:Vector3=Vector3.ZERO
    var last_fov:float=-1.
    var last_forward:Vector3=Vector3.ZERO

    func _collect()->bool:
        var rows:Dictionary=RECORDS[host.stage]
        var roots:Dictionary={}
        for tag in rows:
            var obj=host.land.find_child(tag,true,false)
            if not (obj is MeshInstance3D) or obj.mesh==null:return false
            roots[tag]=obj
        var path="res://shoal/LotusMoon.glb" if host.stage==3 else "res://shoal/LotusRose.glb"
        if not ResourceLoader.exists(path):return false
        var resource=load(path)
        if not (resource is PackedScene):return false
        var sample=resource.instantiate()
        var shapes:Dictionary={}
        for node in sample.find_children("*","MeshInstance3D",true,false):
            if node.mesh:shapes[String(node.name)]=node.mesh
        sample.free()
        for label in LABELS:
            if not shapes.has(label):return false
        var paint:ShaderMaterial=host.mats["Lotus"]
        for tag in rows:
            var obj:MeshInstance3D=roots[tag]
            # 保持灯光剔除层不变，细节与原花冠为相邻节点。崩塌中只同步变换。
            var anchor=Node3D.new()
            anchor.name="Petals_"+str(tag)
            anchor.transform=obj.transform
            obj.get_parent().add_child(anchor)
            var count:int=rows[tag].size()
            var blocks:Array=[]
            for id in LABELS.size():
                var capacity:int=count
                if id<2:capacity=mini(3,count)
                elif id<4:capacity=mini(8,count)
                elif id==6:capacity=mini(11,count)*12
                var block=Batch.new()
                block.make(anchor,shapes[LABELS[id]],paint,capacity,id,obj.layers)
                blocks.append(block)
                pools.append(block)
            sites.append([obj,obj.visible,anchor])
            for row in rows[tag]:
                var p=Vector3(row[0],row[1],row[2])
                var radius:float=row[3]
                var basis=Basis(Vector3.UP,row[4]).scaled(Vector3.ONE*radius)
                var bloom=Transform3D(basis,p)
                var pigment=Color(row[6],row[7],row[8],1.)
                var tips:Array=[]
                for j in 12:
                    var angle=TAU*j/12.
                    var tip=p+radius*Vector3(.22*cos(angle),row[9+j],.22*sin(angle))
                    var dir=(tip-p-Vector3.UP*.21*radius).normalized()
                    var side=Vector3.UP.cross(dir).normalized()
                    var axis=Basis(side,dir,side.cross(dir))
                    var size=Vector3(.0121,.0185,.0119)*(1.+.036*sin(angle*4.+p.x))
                    var stem=Basis(axis.x*size.x,axis.y*size.y,axis.z*size.z)
                    tips.append(Transform3D(stem,tip-.0012*dir))
                flowers.append({"p":p,"size2":radius*radius,"kind":int(row[5]),"model":bloom,"dye":pigment,
                    "tips":tips,"pools":blocks,"detail":-1,"rank":0.})
        return not flowers.is_empty()

    func _largest(a:Dictionary,b:Dictionary)->bool:
        return a.rank>b.rank

    func _sort(eye:Vector3,forward:Vector3,fov:float,tier:int,force:bool):
        # 以投影花径分档，已选中的花略微延后降档，避免机位小幅摆动时反复切换。
        var zoom=clampf(.44523/maxf(.01,tan(deg_to_rad(fov)*.5)),.61,1.53)
        var near_edge=(.078 if tier==3 else .113)/zoom
        var mid_edge=(.027 if tier==3 else .04)/zoom
        var close_left=3 if tier==3 else 1
        var mid_left=8 if tier==3 else 5
        for flower in flowers:
            var retain=1.24 if flower.detail==0 else (1.13 if flower.detail==1 else 1.)
            # 反射画面仍会使用远景整花，但镜头背后的花不应抢走眼前的精细模型。
            var delta:Vector3=flower.p-eye
            var distance2=maxf(.0025,delta.length_squared())
            var facing=delta.dot(forward)/sqrt(distance2)
            var emphasis=.003+.997*smoothstep(.34,.84,facing)
            flower.rank=retain*flower.size2*emphasis/distance2
        flowers.sort_custom(_largest)
        var changed=force
        for flower in flowers:
            var next=2
            if close_left>0 and flower.rank>near_edge*near_edge:
                next=0
                close_left-=1
            elif mid_left>0 and flower.rank>mid_edge*mid_edge:
                next=1
                mid_left-=1
            if next!=flower.detail:changed=true
            flower.detail=next
        if not changed:return
        for group in pools:group.used=0
        for flower in flowers:
            flower.pools[2*flower.detail+flower.kind].put(flower.model,flower.dye)
            if flower.detail<2:
                for tip in flower.tips:flower.pools[6].put(tip,Color.WHITE)
        for group in pools:group.flush()

    func _restore():
        for pair in sites:
            if is_instance_valid(pair[0]):pair[0].visible=pair[1]
        for group in pools:
            if is_instance_valid(group.holder):group.holder.visible=false

    func _process(_dt:float):
        if not is_instance_valid(host) or host.loading or not is_instance_valid(host.cam):return
        var tier=int(host.quality)
        if tier<2:
            if last_quality>=2:_restore()
            last_quality=tier
            return
        if pools.is_empty() and not _collect():
            _restore()
            set_process(false)
            push_warning("精细荷花资源缺失，沿用场景自带花冠。")
            return
        if host.stage==2:
            for pair in sites:
                if pair[2].transform!=pair[0].transform:pair[2].transform=pair[0].transform
        var eye:Vector3=host.land.to_local(host.cam.global_position)
        var fov:float=host.cam.fov
        var forward:Vector3=host.land.global_basis.inverse()*(-host.cam.global_basis.z)
        if tier==last_quality and absf(fov-last_fov)<.24 and eye.distance_squared_to(last_eye)<.0081 and forward.dot(last_forward)>.99975:return
        _sort(eye,forward,fov,tier,tier!=last_quality)
        if last_quality<2:
            for pair in sites:pair[0].visible=false
        last_quality=tier
        last_eye=eye
        last_fov=fov
        last_forward=forward

    func _exit_tree():
        _restore()
        last_quality=-1

static func plant(g):
    if g.stage<1 or g.stage>3 or not g.mats.has("Lotus"):return
    if OS.has_feature("mobile") or DisplayServer.get_name()=="headless":return
    if OS.has_feature("editor") and OS.get_cmdline_user_args().has("touch"):return
    if g.root.has_node("LotusDetail"):return
    var controller=Beds.new()
    controller.name="LotusDetail"
    controller.host=g
    g.root.add_child(controller)
