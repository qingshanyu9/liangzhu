extends RefCounted
## 续境只布置景物。所有台面均取 LongRoad.plan 的顶边和宽度，世界坐标不随相机改变。
## 细节批次按河段裁剪，以实例色区分物种、石色和木纹，近远镜头共用同一份几何。
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const WHITE=Color.WHITE
const METRES={"bank":3.57,"rock":2.18,"ridge":9.1}
const TAG={
    "brace":"Timber","head":"Timber","beam":"Timber","socket":"Limestone",
    "verge":"Brass","trailing":"Leaf","plume":"Bloom","bowl":"Bloom",
    "court":"Limestone","deck":"Plank","pier":"Limestone","post":"Lacquered",
    "stepping":"Landing","crownpost":"Timber","rail":"Lacquered","pins":"Gilt",
    "toro":"Limestone","wick":"Glow","lantern":"Lacquered","paper":"Glow",
    "wall":"Plaster","frame":"Lacquered","gild":"Gilt","coping":"Tile",
    "roof":"Tile","house":"Lacquered","glaze":"Tile","casement":"Timber",
    "lattice":"Glow","base":"Limestone","block":"Plaster","skiff":"Timber",
    "ridge":"Peak","bank":"Cliff","rock":"Cliff","trunk":"Bark","sprays":"Twig",
    "canopy":"Leaf","bloom":"Bloom","wisp":"Leaf","pine":"Pines",
    "sedge":"Leaf","orchid":"Bloom","rosette":"Brass","vase":"Jade",
    "bench":"Timber","pads":"Leaf","lotus":"Bloom","drift":"Silk","mast":"Lacquered"
}
# 极低、流畅、标准、极致的可见距离。距离从批次的包围盒中心计算，0 保持可见。
const END=[
    [0.,0.,0.,0.],
    [51.,66.,93.,113.],
    [37.,46.,61.,85.],
    [25.,31.,48.,56.],
    [-1.,22.,32.,43.],
    [-1.,-1.,26.,36.],
]
const CLASS={
    "brace":1,"head":1,"beam":1,"socket":2,
    "verge":2,"bowl":3,"trailing":5,"plume":4,
    "ridge":0,"wall":0,"coping":0,"frame":0,"block":0,"roof":0,"house":0,
    "base":0,"lattice":1,"casement":1,"bank":0,"pine":2,"toro":2,"wick":2,
    "paper":2,"pier":1,"stepping":0,"deck":0,"court":0,"crownpost":2,
    "trunk":1,"canopy":1,"rock":2,"post":2,"rail":2,"skiff":2,"mast":2,
    "lantern":2,"sedge":3,"orchid":3,"bloom":4,"sprays":3,"wisp":3,
    "pins":5,"gild":2,"glaze":4,"vase":3,"bench":3,"pads":3,"lotus":3,
    "rosette":4,"drift":4
}
const REFLECT=["brace","head","beam","socket","ridge","bank","trunk","canopy","stepping","deck","court","base","block","roof","house","pier","skiff","wall","frame","rock","paper","lattice","wick"]
const CAST=["brace","head","bowl","plume","house","roof","casement","wall","frame","coping","base","block","bank","post","rail","pier","deck","stepping","court","trunk","canopy","toro","rock","skiff","vase","pine","bench","mast"]
const STONE=["fffbef","f9fff9","d6ebff","ffdbc6","f0deff"]
const BOARDS=["fff3e6","efe4da","e3deff","ffc8b7","ece1ff"]
const LACQUER=["ffe9d3","edccb0","d1ccff","ffaaa5","ebd4ff"]
const LAMPS=["ffe0a8","fff1be","ffbc77","dd170e","ffb0ca"]
const LAMPS2=["ffe3a9","ffefba","9fefff","ff9531","d3c7ff"]
const LEAVES=[
    ["fd9199","ffccda","f37194","fff0e6","71b76a"],
    ["6cbd62","aadc59","8cbe56","78cc93","afdb87"],
    ["75beff","5f9cfd","83e4ff","8d98f9","52b5bd"],
    ["ee4838","ffa33b","e84c19","ff7933","edae39"],
    ["9f86fe","da8af5","a3bcff","e8bdff","916bff"]]
const LITTER=["ffa8bd","cbe85b","91eaff","ff8030","efadff"]
const FOREST=["97d399","8bc899","79c7ff","ffd77f","c5c2ff"]
var library={}
var batches={}
var portable_meshes={}
var draws=[]
var lights=[]
var dust=[]
var root:Node3D
var mats:Dictionary
var rng=RandomNumberGenerator.new()
var stage:int
var season:int
var water:float
var start_x:float
var lane:Array
var branches:Array
var flags:Array
var gate:Vector3
var quality:int=-1
var masonry:Color
var wood:Color
var paint:Color
var fall:Color
var pine:Color
var handmade:SurfaceTool
var grounds={}
var miter_count=0

func _c(hex:String)->Color:
    return Color(hex).srgb_to_linear()

func _u(a:float,b:float)->float:
    return rng.randf_range(a,b)

func _tint(c:Color,v:float)->Color:
    return Color(c.r*v,c.g*v,c.b*v)

func _form(axis:Vector3,size:Vector3)->Basis:
    var z=axis.cross(UP).normalized()
    return Basis(axis*size.x,UP*size.y,z*size.z)

func _spin(angle:float,size:Vector3=Vector3.ONE)->Basis:
    return Basis(UP,angle).scaled_local(size)

func _put(model:String,p:Vector3,b:Basis=Basis.IDENTITY,color:Color=WHITE):
    # 石材按近似米制坐标生成，便于复用原庭的岩层与苔痕采样密度。
    if METRES.has(model):b=b.scaled_local(Vector3.ONE/float(METRES[model]))
    var d=CLASS[model]
    var span=43. if d<=1 else (26. if d==2 else 16.)
    var zone=floori((p.x-start_x)/span)
    var key=model+"_"+str(zone)
    if not batches.has(key):batches[key]=[]
    batches[key].append([Transform3D(b,p),color])

func _build_batches():
    for key in batches:
        var model=key.get_slice("_",0)
        var rows=batches[key]
        var mm=MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.use_colors=true
        mm.mesh=library[model]
        mm.instance_count=rows.size()
        for i in rows.size():
            mm.set_instance_transform(i,rows[i][0])
            mm.set_instance_color(i,rows[i][1])
        var ob=MultiMeshInstance3D.new()
        ob.name="Scenery_"+key
        ob.multimesh=mm
        # 移动端月门的筒瓦由实体曲面塑形，没有供条带贴图读取的平铺 UV。
        ob.material_override=mats["Limestone"] if model=="coping" and RenderingServer.get_current_rendering_method()=="mobile" else mats[TAG[model]]
        ob.extra_cull_margin=.28
        root.add_child(ob)
        draws.append([ob,int(CLASS[model]),model in CAST,model in REFLECT,model])
    batches.clear()

func grade(q:int):
    if quality==q:return
    quality=clampi(q,0,3)
    var portable=quality<=1
    if portable_meshes.is_empty():
        var packed=load("res://garden_loop/Portable.glb").instantiate()
        for item in packed.find_children("*","MeshInstance3D",true,false):
            portable_meshes[String(item.name)]=item.mesh
        packed.free()
    for row in draws:
        var ob:MultiMeshInstance3D=row[0]
        if not is_instance_valid(ob):continue
        var model:String=row[4]
        if portable_meshes.has(model):
            var remote=(model=="ridge" or (model=="pine" and quality<3))
            var mesh=portable_meshes[model] if portable or remote else library[model]
            if ob.multimesh.mesh!=mesh:ob.multimesh.mesh=mesh
        var d:int=row[1]
        var distance:float=END[d][quality]
        ob.visible=distance>=0. and not (portable and model in ["glaze","sprays"])
        if model=="pine":
            ob.multimesh.visible_instance_count=roundi(ob.multimesh.instance_count*[.34,.49,.756,.87][quality])
        ob.visibility_range_end=maxf(0.,distance)
        ob.visibility_range_end_margin=2.6 if distance>0. else .0
        ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if row[2] and quality>0 and (not portable or d<2) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        ob.layers=1 if row[3] and (not portable or d==0) else 2
        ob.lod_bias=[.177,.32,.69,1.06][quality]
    for s in lights:
        if is_instance_valid(s):s.visible=quality>=1
    for group in dust:
        if is_instance_valid(group):
            group.multimesh.visible_instance_count=int(group.multimesh.instance_count*[.17,.44,.75,1.][quality])

func build(g,root:Node3D,data:Dictionary):
    self.root=root
    draws.clear()
    lights.clear()
    dust.clear()
    batches.clear()
    quality=-1
    stage=data.stage
    season=stage-1
    rng.seed=387632+stage*8779
    lane=data.main
    branches=data.spurs
    flags=data.flags
    gate=data.gate
    water=data.water
    start_x=lane[0].a.x
    masonry=_c(STONE[season])
    wood=_c(BOARDS[season])
    paint=_c(LACQUER[season])
    fall=_c(LITTER[season])
    pine=_c(FOREST[season])
    mats=g.mats.duplicate()
    if not mats.has("Plank"):mats["Plank"]=mats.get("Woven",mats["Timber"])
    if not mats.has("Landing"):mats["Landing"]=mats["Cliff"]
    if not mats.has("Pines"):mats["Pines"]=mats["Leaf"]
    if not mats.has("Jade"):mats["Jade"]=mats["Limestone"]
    for k in ["Silk","Bloom","Leaf"]:
        if not mats.has(k):mats[k]=mats.get("Canopy",mats["Timber"])
    if not mats.has("Plaster"):mats["Plaster"]=mats["Limestone"]
    # 移动端的原图可能省去一种木作或低精细描金，回退仍复用同章的实体材质。
    for tag in TAG.values():
        if not mats.has(tag):
            mats[tag]=mats["Timber"] if tag in ["Bark","Twig","Lacquered","Wood"] else mats["Limestone"]
    var prefab=load("res://garden_loop/Forms.glb").instantiate()
    for item in prefab.find_children("*","MeshInstance3D",true,false):
        library[String(item.name)]=item.mesh
    prefab.free()
    # 沿不规则山石的模型表面定位根部。只在布景时投到局部网格，无碰撞体、物理查询或逐帧重算。
    for name in ["bank","rock"]:
        var tm=TriangleMesh.new()
        var faces=library[name].get_faces()
        for i in faces.size():faces[i]/=float(METRES[name])
        tm.create_from_faces(faces)
        grounds[name]=tm
    handmade=SurfaceTool.new()
    handmade.begin(Mesh.PRIMITIVE_TRIANGLES)
    miter_count=0
    for i in lane.size():
        _path(lane[i],null if i==0 else lane[i-1],false)
    for i in branches.size():
        _path(branches[i],null if i%2==0 else branches[i-1],true)
    if miter_count>0:
        var ob=MeshInstance3D.new()
        ob.mesh=handmade.commit()
        ob.name="Quoins"
        ob.material_override=mats["Limestone"]
        root.add_child(ob)
    handmade=null
    _moongate()
    _watershed()
    _riparian()
    _build_batches()
    grounds.clear()
    for motes in [false,true]:
        _air(g,motes)
    grade(int(g.quality))

func _light(p:Vector3,c:Color,amount:float):
    if stage<=2 and amount<.91:return
    var l=OmniLight3D.new()
    l.light_color=c
    l.position=p
    l.light_energy=amount*[.49,.51,1.11,1.02,1.09][season]
    l.light_volumetric_fog_energy=.29
    l.light_specular=.48
    l.omni_range=2.71+amount*.67
    l.distance_fade_enabled=true
    l.distance_fade_begin=11.8
    l.distance_fade_length=3.84
    root.add_child(l)
    lights.append(l)

func _lamp(p:Vector3,scale:float,hot:bool=false):
    var b=_spin(.111,Vector3.ONE*scale)
    _put("toro",p,b,masonry)
    _put("wick",p,b,_c(LAMPS2[season]))
    if hot:
        _light(p+UP*.63*scale,Color(["ffbe68","ffd28d","80dfff","ff7844","d5b5ff"][season]),.79)

func _pendant(p:Vector3,r:float,hot:bool=false):
    var b=_spin(0.,Vector3.ONE*r)
    _put("lantern",p,b,paint)
    _put("paper",p,b,_c(LAMPS[season]))
    if hot:_light(p,Color("ff5728" if stage==4 else "ffb069"),1.0)

func _pole(p:Vector3,outward:Vector3):
    var b=Basis(UP.cross(outward),UP,outward)
    _put("mast",p,b,paint)
    _pendant(p+UP*1.817+outward*.727,.633,stage>=3)

func _pot(p:Vector3):
    var b=_spin(_u(0,TAU),Vector3.ONE*.817)
    _put("vase",p,b,masonry)
    _put("bowl",p+.532*UP,b,_tint(_c(["ffe1e5","d9ffcb","bce8ff","ffc487","eabfff"][season]),1.02))

func _joint(a:Vector3,b:Vector3,c:Vector3):
    var v=(b-a).cross(c-a)
    if v.length_squared()<1.e-8:return
    var n=v.normalized()
    var stamp=Color("b2a693").srgb_to_linear() if absf(n.y)>.6 else Color("645957").srgb_to_linear()
    var invert=n.y<-.7
    if invert:n=-n
    for p in ([a,b,c] if invert else [a,c,b]):
        handmade.set_color(stamp)
        handmade.set_normal(n)
        handmade.add_vertex(p)
    miter_count+=1

# 切角踏石只在连续接缝的一端增加承口。真实跳点两侧始终保持原断面。
func _seat(edge:Vector3,inward:Vector3,z:Vector3,width:float):
    var bank=edge-UP*.013
    var outer=z*(width*.497)
    var inner=inward*.194
    var bottom=UP*.294
    var a=bank-outer
    var b=bank+outer
    var c=b+inner
    var d=a+inner
    _joint(a,b,c)
    _joint(a,c,d)
    for side in [[a,b],[b,c],[c,d],[d,a]]:
        var u:Vector3=side[0]
        var v:Vector3=side[1]
        _joint(u,v,v-bottom)
        _joint(u,v-bottom,u-bottom)
    _joint(a-bottom,c-bottom,b-bottom)
    _joint(a-bottom,d-bottom,c-bottom)

func _join(a:Vector3,width:float,d:Vector3,prev):
    var old:Vector3=(prev.b-prev.a).normalized().cross(UP).normalized()
    if old.dot(d)>.99989:return
    for side in [-1.,1.]:
        var p=a+old*prev.width*.498*side
        var n=a+d*width*.498*side
        if (n-p).dot(UP.cross(old))<=.01:continue
        var h=UP*.012
        var k=UP*.317
        _joint(a-h,p-h,n-h)
        _joint(p-h,p-k,n-k)
        _joint(p-h,n-k,n-h)
        _joint(a-k,n-k,p-k)

func _struts(at:Vector3,axis:Vector3,span:float,height:float):
    if height<2.421:return
    var length=height-1.189
    var n=maxi(1,roundi(length/2.813))
    for i in n:
        var pos=at-UP*(.836+i*length/n)
        _put("brace",pos,_form(axis,Vector3(span/3.,(length/n)/2.2,1.)),wood)

func _supports(p:Vector3,b:Basis,width:float,total:float,kind:String):
    if kind=="stone":
        var top=maxf(.63,(p.y-water-.294)*.972)
        var bottom=Vector3(p.x,water-.31,p.z)
        _put("rock",bottom,_spin(_u(.0,.426),Vector3(total*.46,top,width*.463)),masonry)
        if top>3.22:
            for s in [-1.,1.]:
                var plumb=bottom+Vector3(s*.375,0.,s*.614)
                var lift=top*(.661+s*.163)
                _put("rock",plumb,_spin(s*.108,Vector3(total*.28,lift,width*.29)),masonry)
        return
    # 两道纵梁穿过各跨。横枋直接落在柱顶，斜撑按落差分层，柱脚套水磨青石础。
    var narrow=width<2.65
    var count=1 if total<2.882 else 2
    var span=width*.694
    var rise=p.y-water
    for s in [-1.,1.]:
        var mod=p+b.z*span*.5*s
        _put("beam",mod,_form(b.x,Vector3(total/3.,1.,1.)),wood)
        if count>1:_struts(mod,b.x,total*.668,rise)
    for j in count:
        var x=.0 if count==1 else (-.334 if j==0 else .334)*total
        var joint=p+b.x*x
        _put("head",joint,_form(b.z,Vector3(span/3.,1.,1.)),wood)
        _struts(joint,b.z,span,joint.y-water)
        for s in [-1.,1.]:
            var foot=joint+b.z*span*.5*s-UP*.206
            var drop=maxf(.87,foot.y-water+1.075)
            var r=.71 if narrow else 1.
            var facing=_form(b.z,Vector3(r,drop,r))
            _put("pier",foot,facing,masonry)
            if drop>1.61:_put("crownpost",foot+UP*.22,_form(b.x,Vector3(r,r,r)),wood)
            _put("socket",Vector3(foot.x,water,foot.z),_form(b.z,Vector3(r,1.,r)),masonry)

func _path(part,prev,spur:bool):
    var a:Vector3=part.a
    var b:Vector3=part.b
    var width:float=part.width
    var kind:String=part.kind
    var idx:int=part.id
    var style:int=part.style
    var vec=b-a
    var total=Vector2(vec.x,vec.z).length()
    var axis=vec/total
    var side=axis.cross(UP).normalized()
    var face=UP.cross(side)
    var hw=width*.50
    var p=a.lerp(b,.5)
    var continuous=prev!=null and prev.b.distance_squared_to(a)<.008
    var planks=kind in ["bridge","walk","spur"] or (kind=="ramp" and (style+stage)%3!=0)
    var step=kind=="stone"
    var alcove=kind=="alcove"
    var basis=Basis(axis,UP,side)
    if continuous:
        _join(a,width,side,prev)
        if prev.kind=="stone":
            var old_dir:Vector3=prev.b-prev.a
            _seat(prev.b,-old_dir,old_dir.cross(UP).normalized(),float(prev.width))
        if step:
            _seat(a,vec,side,width)
    _supports(p,basis,width,total,kind)
    if step:
        var rock=_form(axis,Vector3(total/3.,1.,width/3.70))
        _put("stepping",p,rock,_tint(masonry,_u(.87,1.126)))
        _put("verge",p+UP*.001,rock,_tint(masonry,.813))
    else:
        var bottom=a-.072*axis if continuous else a
        var count=maxi(1,roundi(total/3.1))
        var length=total+(.072 if continuous else .0)
        var texture=wood if planks else masonry
        # 交界处让支栈比正路低几毫米，固定消除共面闪烁。
        var bias=(-.009 if kind=="spur" else .0013*(idx%2))
        for j in count:
            var q=bottom+axis*(j+.5)*length/count+UP*bias
            var module=_form(axis,Vector3(length/count/3.,1.,width/3.70))
            _put("deck" if planks else "court",q,module,_tint(texture,_u(.927,1.078)))
            if planks:_put("pins",q,module,masonry)
            if not spur and rng.randf()<.71:
                _put("drift",q+UP*.002+side*(hw-.493)*(-1. if rng.randf()<.5 else 1.),_form(axis,Vector3(length/count/3.,1.,1.)),fall)
    if not step and kind in ["hall","gate","garden","alcove"] and (idx%2==0 or alcove or kind=="gate"):
        var radius=.892 if not alcove else .786
        _put("rosette",p+UP*.0035,_form(axis,Vector3(radius,1.,radius)),masonry)
    var turn=0
    if not spur:
        for piece in branches:
            if piece.id==idx:
                turn=signf(piece.b.z-piece.a.z)
                break
    if kind=="gate":return
    if alcove:
        var back=b-axis*.312
        for s in [-1.,1.]:
            var edge=back+side*(hw-.361)*s
            if edge.x>p.x:
                if idx%3!=0:_pot(edge)
                elif stage in [4,5]:_pole(edge,face)
                else:_lamp(edge,.84,true)
            else:
                _lamp(edge,.636,false)
        return
    if step or spur:return
    var fence=(kind in ["walk","bridge","hall"]) or (kind=="ramp" and idx%3!=0)
    for s in [-1.,1.]:
        if s==turn:continue
        var off=side*(hw-.149)*s
        if fence:
            var margin=.543 if kind=="hall" else .498
            var n=maxi(1,roundi((total-2.*margin)/2.517))
            var dx=(total-2.*margin)/n
            for j in n+1:
                var knot=a+off+axis*(margin+j*dx)
                _put("post",knot,_form(face,Vector3.ONE),paint)
                if j<n:_put("rail",knot+axis*.5*dx,_form(axis,Vector3(dx/2.4,1.,1.)),paint)
        elif kind=="garden":
            var q=p+side*(hw-.345)*s
            if (idx+season)%3==0:_pot(q+axis*1.237)
            if (idx+style)%2==0:_lamp(q-axis*1.48,.907,turn!=0)
            elif stage==4 or idx%3==1:_pole(q,side*s)
        if idx==0:
            _lamp(b-axis*.98+side*(hw-.581)*s,1.16,true)
        elif not fence and kind=="ramp" and s<0:_lamp(p+off+side*.157,.719)

func _moongate():
    # 月洞净高约四米，环两面的金边都是真实断面。回望时沿另一侧照常遮光。
    for key in ["wall","frame","gild","coping"]:
        _put(key,gate,Basis.IDENTITY,paint if key=="frame" else masonry)
    for side in [-1.,1.]:
        var s=Z*side
        var b=gate+5.014*s
        var footing=Vector3(b.x,water-.83,b.z)
        var bank_frame=_spin(.0,Vector3(1.83,b.y-water+.84,4.59))
        _put("bank",footing,bank_frame,masonry)
        for j in 5:
            var gx=-.806-.132*sin(float(j))
            var place=_plant_on("bank",footing,bank_frame,Vector3(gx,0.,j-2.))
            _put("plume",place-UP*.052,_spin(j*2.399,Vector3.ONE*(.83+.23*cos(float(j)))),_c(["ffdbcb","f2ffc4","ace7ff","ffd396","efc3ff"][season]))
        for j in 7:
            var mote=b+s*(j-3)*.838
            var h=maxf(.91,b.y-water)
            _put("rock",Vector3(mote.x-.47,water-.317,mote.z),_spin(_u(-.4,.4),Vector3(_u(.621,1.16),h+_u(.19,.53),_u(.693,1.28))),masonry)
        _pendant(gate-X*.69+3.042*s+UP*4.105,.978,true)
        _pendant(gate-X*.69+7.371*s+UP*4.334,.826)
        if stage==4:
            for j in 3:_pendant(gate-X*.69+(4.101+j*1.068)*s+UP*4.179,.829)
        var size=1.102 if stage==3 else .913
        _tree(gate+X*.55+8.51*s-UP*.52,size,_u(0.,TAU),false)
        _put("rock",Vector3(gate.x+.55,water-.518,gate.z+8.51*side),_spin(.372,Vector3(3.14,gate.y-water+.351,2.57)),masonry)
        # 门柱与行走边界之间留足正向镜头净空。
        _lamp(gate-X*1.732+2.549*s,1.109,true)
        if stage==5:_light(gate-X*.84+2.214*s+UP*2.326,Color("9d80ff"),.864)
    # 朦胧远岸。从洞门里看到下段世界的廊屋和湖山。
    var beyond=gate+X*17.62
    # 门后栈桥只属于退场取景，角色在前方门槛切入旧景。
    for i in 4:
        var q=gate+X*(3.00+3.16*i)
        _put("deck",q,_form(X,Vector3(3.16/3.,1.,.784)),wood)
        _supports(q,Basis.IDENTITY,2.898,3.16,"bridge")
        for side in [-1.,1.]:
            var end=q+side*Z*1.292
            _put("rail",end,_form(X,Vector3(3.16/2.4,1.,1.)),paint)
            _put("post",end-1.58*X,Basis.IDENTITY,paint)
            if i==3:_put("post",end+1.58*X,Basis.IDENTITY,paint)
    _isle(beyond-UP*.446,7.088,5.914,4,false)
    _pavilion(beyond,1.121,.31,false,1,true)
    if stage in [3,5]:
        var ob=MeshInstance3D.new()
        var sphere=SphereMesh.new()
        sphere.radius=11.817 if stage==3 else 16.37
        sphere.height=sphere.radius*2.
        sphere.radial_segments=54
        sphere.rings=31
        ob.mesh=sphere
        var material=ShaderMaterial.new()
        material.shader=preload("res://Pearl.gdshader")
        if stage==5:
            material.set_shader_parameter("shell",Color("c698ff"))
            material.set_shader_parameter("core",Color("fff0be"))
        ob.material_override=material
        ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        ob.position=Vector3(4.,26.61,14.1) if stage==3 else Vector3(-15.,32.11,-19.35)
        ob.name="远岫明月"
        root.add_child(ob)

func _pavilion(base:Vector3,size:float,angle:float,closed:bool,levels:int,detail:bool):
    var p=base
    var s=size
    for level in levels:
        var b=_spin(angle,Vector3.ONE*s)
        _put("base",p,b,masonry)
        _put("house",p,b,paint)
        _put("roof",p,b,_c("b9ccdc") if stage==2 else masonry)
        if detail:_put("glaze",p,b,WHITE)
        if closed or level>0:
            _put("casement",p,b,wood)
            var window_color=_tint(_c("ffcd95" if stage!=4 else "ff8e65"),[.227,.241,.349,.317,.371][season])
            _put("lattice",p,b,window_color)
        if detail and level==0:
            for i in 4:
                var at=Vector3(-2.191 if i<2 else 2.191,3.114,2.191 if i%2==0 else -2.191)
                _pendant(p+b*at,s*.749,stage>=3 and i==0)
            if not closed:
                _put("bench",p+b*Vector3(0,0,-1.541),b,wood)
        p+=UP*4.176*s
        s*=.773

func _tree(p:Vector3,size:float,yaw:float,lush:bool):
    var b=_spin(yaw,Vector3(size,_u(1.019,1.241)*size,size*_u(.813,1.157)))
    var choice=rng.randi_range(0,4)
    var color=_tint(_c(LEAVES[season][choice]),_u(.862,1.151))
    _put("trunk",p,b,_tint(wood,1.09))
    _put("sprays",p,b,wood)
    _put("canopy",p,b,color)
    if stage in [2,5] or (stage==3 and lush):
        var strand=_c(["ffe1ef","addb6f","9fdcff","ea9b56","eeadff"][season])
        _put("wisp",p,b,strand)
        if stage!=3:_put("trailing",p,b,_tint(strand,1.18))
    if stage!=2 and (stage!=4 or lush):
        var color2=Color("ffe8e6") if stage==1 else Color("ffd684") if stage==4 else Color("e1f8ff") if stage==3 else Color("ffd8ff")
        _put("bloom",p,b,color2.srgb_to_linear())

func _plant_on(model:String,base:Vector3,b:Basis,delta:Vector3)->Vector3:
    var local=b.inverse()*delta
    var probe:Dictionary=grounds[model].intersect_segment(Vector3(local.x,1.52,local.z),Vector3(local.x,-.68,local.z))
    return base+b*probe.position if not probe.is_empty() else base+delta

func _evergreen(p:Vector3,s:float):
    _put("pine",p,_spin(_u(0.,TAU),Vector3(_u(.713,1.239),_u(.727,1.218),_u(.768,1.218))*s),_tint(pine,_u(.668,1.12)))

func _reed(p:Vector3,d:float,flower:bool):
    var color=_c(["fff6ec","d8ffca","aeecff","ffb680","d3c7ff"][season])
    _put("orchid" if flower else "sedge",p,_spin(_u(0,TAU),Vector3.ONE*d),color)

func _isle(base:Vector3,rx:float,rz:float,count:int,wild:bool):
    var depth=maxf(.64,base.y-water+.231)
    var where=Vector3(base.x,water-.14,base.z)
    _put("bank",where,_spin(0.,Vector3(rx,depth,rz)),_tint(masonry,_u(.789,.977)))
    var count_reed=3 if wild else 1
    for i in count:
        var t=i*TAU/count+_u(-.277,.227)
        var edge=Vector3(cos(t)*rx,0.,sin(t)*rz)
        var radius=_u(.397,.914)*minf(rx,rz)*.6
        var foot=where+edge*_u(.741,1.035)
        # 堆叠层理湖石由水面长到岸边。岸草扎进石缝，不悬在顶点上方。
        var h=_u(.369,.952)*depth+.184
        var frame=_spin(-t+_u(-.321,.316),Vector3(radius,h,radius*_u(.841,1.71)))
        _put("rock",foot,frame,_tint(masonry,_u(.763,1.176)))
        if wild and i%2==1:
            var delta=Vector3(_u(-.297,.297),0.,_u(-.297,.297))*radius
            var foothold=_plant_on("rock",foot,frame,delta+UP*h*.89)-UP*.048
            _reed(foothold,_u(.817,1.617),i%4==1)
        if wild and i<count_reed:
            var pebbles=foot+edge*.229
            var rim=_spin(_u(0,TAU),Vector3(_u(.263,.672),_u(.28,.739),_u(.38,.716)))
            _put("rock",pebbles,rim,masonry)
            _reed(_plant_on("rock",pebbles,rim,X*.056)-UP*.072,_u(.812,1.376),false)

func _shore_x(p:Vector3,s:float,radius:float)->float:
    # 将枝稍、亭柱与路径分开。这里是空间留白，不用于角色的物理检测。
    var bound=p.z*s
    for entries in [lane,branches]:
        for a in entries:
            var gap=radius+float(a.width)*.536
            if p.x<minf(a.a.x,a.b.x)-gap-5.23 or p.x>maxf(a.a.x,a.b.x)+gap:continue
            bound=maxf(bound,maxf(a.a.z*s,a.b.z*s)+a.width*.53)
    return (bound+radius)*s

func _waterflowers(q:Vector3):
    if stage>=4:return
    var p=Vector3(q.x,water+.011,q.z)
    var b=_spin(_u(0,TAU),Vector3.ONE*_u(.737,1.233))
    _put("pads",p,b,_c("d0ecff") if stage==3 else WHITE)
    _put("lotus",p,b,_c("c4deff") if stage==3 else WHITE)

func _skiff(p:Vector3,a:float):
    var b=_spin(a,Vector3.ONE*_u(.898,1.153))
    var o=Vector3(p.x,water-.031,p.z)
    _put("skiff",o,b,wood)
    _pendant(o+b*Vector3(.596,.901,0.),.46,false)

func _riparian():
    # 不同章节保留不同的视线开合，不沿河道等距复制柱列。
    var order=lane.size()
    for side in [-1.,1.]:
        var skip=0
        for j in order-1:
            var section=lane[j]
            var style=section.style
            var p:Vector3=section.a.lerp(section.b,_u(.19,.778))
            var tree_here=(j+stage)%4!=1
            if j>0 and skip>0:
                skip-=1
                continue
            var want=posmod(j+stage*3+(1 if side>0 else 4),8)
            var palace=want==2 or (stage==4 and want==6)
            var water_open=want==5 or (stage==2 and want==3)
            var gradient=.741 if stage==2 else 1. 
            if j==0:
                # 首屏两侧以一树一亭构图，镜头后方与前六米不立横梁。
                palace=side>0 and stage!=5
                water_open=false
                tree_here=true
                p.x=start_x+(8.76 if palace else 2.331)
            if j>=order-3:
                palace=false
                water_open=false
                tree_here=true
            if palace:
                var r=_u(.943,1.273)
                p.z=_shore_x(p,side,4.476*r)+side*_u(1.886,3.714)
                p.y=maxf(water+.621,p.y+_u(-1.41,.984))
                _isle(p-UP*.328,4.061*r,4.282*r,10,false)
                _pavilion(p,r,_u(-.47,.423),stage==4 or (j+season)%3==2,2 if (stage in [3,4,5] and j%2==0) else 1,true)
                var tree=p+Vector3(3.361*side,-.45,3.663*side)
                _isle(tree,1.932,2.093,5,true)
                _tree(tree,_u(.817,1.034),_u(0.,TAU),true)
                skip=1
            elif water_open:
                p.z=_shore_x(p,side,2.434)+side*_u(1.763,3.21)
                if stage<=2 and j<order-4:_skiff(p,_u(-.739,.63))
                for i in 3:
                    _waterflowers(p+Vector3(_u(-2.113,2.605),0.,-side*_u(1.14,2.96)))
            else:
                var width=_u(2.18,3.763)*gradient
                var size=_u(.842,1.312)*(1.163 if stage==5 else 1.)
                p.z=_shore_x(p,side,maxf(3.781*size,width*1.13))+side*_u(.381,1.65)
                if j==0 and side<0:p.z=side*maxf(p.z*side,section.a.z*side+7.786)
                p.y=maxf(water+.59,p.y+_u(-1.327,.686))
                if not tree_here:p.y+=_u(.378,1.424)
                var dep=width*_u(.765,1.15)
                var origin=Vector3(p.x,water-.14,p.z)
                var plateau=_spin(.0,Vector3(width,p.y-water+.231,dep))
                _isle(p,width,dep,8,true)
                if tree_here:
                    _tree(p-UP*.106,size,_u(0.,TAU),true)
                    for stem_id in 6:
                        var angle=2.397*stem_id+p.x
                        var rooted=_plant_on("bank",origin,plateau,Vector3(cos(angle)*width*.49,0.,sin(angle)*dep*.496))
                        _put("sedge",rooted-UP*.06,_spin(angle,Vector3.ONE*(.841+.29*cos(angle))),pine)
                        if stem_id%3==0:
                            _put("plume",rooted-UP*.042,_spin(angle,Vector3.ONE*(1.14+.21*sin(angle))),_c(["ffdeed","ecffaf","b5e8ff","ffd188","f4beff"][season]))
                    if rng.randf()<.319:
                        var plant=_plant_on("bank",origin,plateau,Vector3(1.124,-.238,side*1.057))
                        _evergreen(plant-UP*.121,_u(.68,1.104))
                else:
                    for i in 3:
                        var spike=p+Vector3(_u(-.34,.641),-.504,_u(-.68,.55))
                        _put("rock",spike,_spin(_u(0.,TAU),Vector3(_u(.721,1.31),_u(1.117,3.477),_u(.72,1.26))),masonry)
                    _evergreen(_plant_on("bank",origin,plateau,side*Z*.961)-UP*.162,_u(1.1,1.437))
                if j%2==1:
                    _waterflowers(p-Z*side*(width+.698))
                if style in [2,3] and rng.randf()<.334:skip=1
    # 各条支路尽头的水边，露出一角荷丛或一座低矮的嶙峋石台。
    for i in flags.size():
        var a=branches[i*2+1]
        var center:Vector3=a.b
        var s=signf(a.b.z-a.a.z)
        if stage<=3 and i%2==0:
            _waterflowers(center+Z*s*1.328)
            _waterflowers(center+X*1.382+Z*s*.696)
        elif (stage+i)%2==1:
            var o=center+s*Z*2.267
            o.y=maxf(o.y-.418,water+.716)
            _isle(o,1.566,1.422,5,true)
            _lamp(o,.962,true)

func _watershed():
    # 远处水面沿河谷两岸由三重山围合，坡脚与天际线错开。
    var rock_color=_c(["91adb4","86b4b3","839bc9","c8846c","a19fc9"][season])
    for side in [-1.,1.]:
        var x=start_x-49.
        while x<gate.x+76.:
            var z=_u(62.,81.)*side
            var big=_u(28.,47.)
            var h=_u(19.,48.)
            _put("ridge",Vector3(x,water-1.326,z),_spin(_u(0.,TAU),Vector3(big,h,big*_u(.91,1.36))),rock_color)
            x+=_u(13.,22.)
        x=start_x-21.
        while x<gate.x+28.:
            var off=_u(35.5,46.8)
            var width=_u(14.,19.)
            var height=_u(8.629,19.327)+1.451*(stage-1)
            var base=Vector3(x,water-.71,off*side)
            _put("ridge",base,_spin(_u(.0,TAU),Vector3(width,height,width*_u(.821,1.107))),_tint(rock_color,_u(.73,1.07)))
            for i in 5:
                var p=base+Vector3(_u(-5.5,5.5),-.4,-side*_u(7.,10.9))
                var d=_u(3.91,7.27)
                var h=_u(2.18,8.71)
                var b=_spin(_u(0,TAU),Vector3(d,h,d*_u(.71,1.25)))
                _put("rock",p,b,_tint(rock_color,_u(.78,1.09)))
                for k in 3:
                    var offset=Vector3(_u(-.331,.331)*d,h*.792,_u(-.394,.394)*d)
                    _evergreen(_plant_on("rock",p,b,offset)-UP*.091,_u(.796,1.918))
            x+=_u(11.12,15.415)
        # 远处粉墙黛瓦群落与各章独有的地标高塔。
        var shore_count=3 if stage==4 else (2 if stage!=5 else 1)
        for i in shore_count:
            var at=lerpf(start_x,gate.x,(i+(.60 if side>0 else .26))/float(shore_count))
            var base=Vector3(at,water+_u(2.286,5.86),side*_u(22.481,26.71))
            _isle(base,10.81,6.448,6,false)
            var angle=_u(-.282,.332)
            var long=_spin(angle)
            var height=3 if stage==4 or stage==5 else 2
            if side>0 or i==0:
                _pavilion(base,_u(1.034,1.493),angle,true,height,false)
            else:
                _put("block",base,_spin(angle,Vector3(1.26,1.33,1.27)),_tint(masonry,.879))
            for k in [-1.,1.]:
                var p=base+long.x*(6.836*k)
                p.y-=.596
                var bank_size=_spin(0.,Vector3(10.81,base.y-water+.231,6.448))
                var bottom=Vector3(base.x,water-.14,base.z)
                p=_plant_on("bank",bottom,bank_size,p-bottom)-UP*.374
                _put("block",p,_spin(angle,Vector3(_u(.681,.889),_u(.881,1.414),.968)),_tint(masonry,_u(.718,1.)))
                var stem=_plant_on("bank",bottom,bank_size,p-bottom+long.z*(2.371*side))
                _evergreen(stem-UP*.091,_u(.91,1.361))
    for s in [-1.,1.]:
        var x=(start_x-38.13) if s<0 else gate.x+67.
        for j in range(-4,5):
            var p=Vector3(x+_u(-6.,5.),water-1.03,15.39*j)
            var h=_u(6.148,14.53)+absf(j)*_u(1.114,4.27)
            _put("ridge",p,_spin(_u(0.,TAU),Vector3(26.,h,29.)),rock_color)

func _air(g,motes:bool):
    var mat=g.stars if motes else g.petals
    if mat==null:return
    var mesh=preload("res://Brush.gd").petal(motes)
    var count_per_meter=[14.,12.,11.,13.,19.][season] if not motes else [5.,6.,10.,8.,12.][season]
    var x=start_x-6.18
    var id=0
    while x<gate.x+1.:
        var span=minf(34.,gate.x+6.393-x)
        var mm=MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.use_custom_data=true
        mm.mesh=mesh
        mm.instance_count=ceili(span*count_per_meter)
        for i in mm.instance_count:
            var loc=Vector3(x+_u(0.,span),_u(0.,17.3),_u(-11.2,11.2))
            mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,loc))
            mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
        var ob=MultiMeshInstance3D.new()
        ob.name=("Motes" if motes else "Petals")+str(id)
        ob.multimesh=mm
        ob.material_override=mat
        ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        ob.extra_cull_margin=12.
        ob.visibility_range_end=49.
        ob.layers=2
        root.add_child(ob)
        dust.append(ob)
        x+=span
        id+=1
