extends RefCounted
# 场景和脚下的碰撞面使用同一份几何。可动的物体只在真正可踩时参与碰撞。
const SOLIDS=["Meadow","Cliff","Peak","Bark","Jade","Plank","Timber","Wood","Lacquered",
    "Plaster","Limestone","Brick","Arch","Porcelain","Ceramic","Landing","Stone",
    "Woven","MilkyWay","Rungs","Tripo","Moss"]
const R=.232
const HEIGHT=1.62
const UP=Vector3.UP
var g
var motor:CharacterBody3D
var capsule:CapsuleShape3D
var moving=[]
var old_bodies=[]
var interior=true
var climbs=[]
var support={}
var triangles=0
var surfaces=0
var active_seconds=0.
var world:World3D
var category=""
var last_floor=Vector3.ZERO

static func vec(v):
    return Vector3(v[0],v[1],v[2])
func setup(game):
    g=game
    world=g.root.get_world_3d()
    var access="res://land/access%02d.json"%g.stage
    if FileAccess.file_exists(access):
        for entry in JSON.parse_string(FileAccess.get_file_as_string(access)):
            entry.base=vec(entry.base)
            entry.exit=vec(entry.exit)
            entry.face=vec(entry.face).normalized()
            var points=PackedVector3Array()
            for p in entry.curve:points.append(vec(p))
            entry.points=points
            climbs.append(entry)
    # 保持开场动画和退出键有响应。每次只处理一小批完整物件，不在网格中间切断。
    var plinths={}
    var columns="res://land/columns%02d.json"%g.stage
    if FileAccess.file_exists(columns):
        for axis in JSON.parse_string(FileAccess.get_file_as_string(columns)):
            if not plinths.has(axis[0]):plinths[axis[0]]=[]
            plinths[axis[0]].append(axis)
    # 只替换预先校核的非交互网格。主路、活动台面、攀爬梯、柱脚仍用原网格。
    var optimized={}
    var hull_path="res://land/hulls%02d.res"%g.stage
    if ResourceLoader.exists(hull_path) and not OS.get_cmdline_user_args().has("full_collision"):
        var cache=load(hull_path)
        if cache:optimized=cache.get_meta("parts",{})
    var batch=Time.get_ticks_msec()
    for ob in g.land.find_children("*","MeshInstance3D",true,false):
        if g.loading and Time.get_ticks_msec()-batch>=26:
            await RenderingServer.frame_post_draw
            batch=Time.get_ticks_msec()
        var tag=ob.name.get_slice("_",0)
        # 细枝、灯罩和垂下来的穗子都参与取景避让。它们不让衣服绊住，也不承重。
        var optical=tag in ["Twig","Glow","Frieze","Silk"]
        if tag not in SOLIDS and not optical:continue
        var part=ob.name.get_slice("_",1)
        var track=int(part.substr(5)) if part.begins_with("Track") else -1
        var part_data=optimized.get(String(ob.name),[])
        var faces:PackedVector3Array
        if part_data.size()==2 and ob.mesh is ArrayMesh and ob.mesh.get_surface_count()==1 and ob.mesh.surface_get_array_index_len(0)==int(part_data[0])*3:
            faces=part_data[1]
        else:
            faces=ob.mesh.get_faces()
        if faces.is_empty():continue
        var shape=ConcavePolygonShape3D.new()
        shape.backface_collision=true
        shape.set_faces(faces)
        var body=StaticBody3D.new()
        body.name="Solid_"+ob.name
        body.collision_layer=2 if optical else 1
        body.set_meta(&"layer",body.collision_layer)
        body.collision_mask=0
        body.set_meta(&"track",track)
        body.set_meta(&"surface",tag)
        var physical=CollisionShape3D.new()
        physical.shape=shape
        body.add_child(physical)
        body.transform=g.root.global_transform.affine_inverse()*ob.global_transform
        g.root.add_child(body)
        old_bodies.append(body)
        surfaces+=1
        triangles+=faces.size()/3
        if track>=0 or part in ["Hood","Drape"]:
            moving.append([ob,body,track])
        if tag=="Lacquered" and plinths.has(part):
            add_plinths(plinths[part],body,ob,track,part)
            plinths.erase(part)
    motor=CharacterBody3D.new()
    motor.name="TravellerCollision"
    motor.collision_layer=4
    motor.collision_mask=1|8
    motor.safe_margin=.004
    motor.floor_max_angle=deg_to_rad(51.)
    motor.floor_snap_length=.295
    motor.floor_stop_on_slope=true
    motor.floor_constant_speed=false
    motor.floor_block_on_wall=true
    motor.max_slides=7
    motor.platform_floor_layers=0
    capsule=CapsuleShape3D.new()
    capsule.radius=R
    capsule.height=HEIGHT
    var cs=CollisionShape3D.new()
    cs.shape=capsule
    cs.position=UP*(HEIGHT*.5)
    motor.add_child(cs)
    g.root.add_child(motor)
    print("HABITAT ",g.stage," ",surfaces," surfaces ",triangles," triangles ",climbs.size()," holds")

# 脚边的莲覆盆窄于一只鞋。给步行胶囊一段连续收分的碰撞面，不能踩住装饰圈。
# 仅第 4 层参与角色运动，镜头、掌心和脚下的射线仍读取雕好的实物表面。
func add_plinths(axes,body,ob,track,part):
    var lip=StaticBody3D.new()
    lip.name="ColumnFoot_"+part
    lip.collision_layer=8
    lip.collision_mask=0
    lip.set_meta(&"surface","Limestone")
    lip.set_meta(&"layer",8)
    lip.set_meta(&"track",track)
    lip.transform=body.transform
    var profiles={}
    for axis in axes:
        var r=float(axis[4])
        if not profiles.has(r):
            var points=PackedVector3Array()
            for band in [[.0,1.98,.59],[.116,1.98,.59],[.33,1.79,1.],[1.04,.96,1.]]:
                for i in 24:
                    var v=Vector2.from_angle(i*TAU/24.)
                    var x=signf(v.x)*pow(absf(v.x),band[2])
                    var z=signf(v.y)*pow(absf(v.y),band[2])
                    points.append(Vector3(x*band[1],band[0]/.18,z*band[1])*r)
            var shape=ConvexPolygonShape3D.new()
            shape.points=points
            shape.margin=.002
            profiles[r]=shape
        var part_shape=CollisionShape3D.new()
        part_shape.shape=profiles[r]
        part_shape.position=Vector3(axis[1],axis[2],axis[3])
        lip.add_child(part_shape)
    g.root.add_child(lip)
    old_bodies.append(lip)
    if track>=0 or part in ["Hood","Drape"]:moving.append([ob,lip,track])
func active_region(inner):
    # 旧场景的远山可能横跨外院，隐藏时连同镜头避让和足底射线一起切出。
    if inner==interior:return
    interior=inner
    for body in old_bodies:body.collision_layer=body.get_meta(&"layer",1) if inner else 0
    if inner:sync()
func sync():
    if not interior:return
    for m in moving:
        var ob=m[0]
        var active=ob.visible and not g.traveller.hidden.get(m[2],false)
        if active:
            # A fully sized solid follows the render geometry during every physics tick.
            if m[1].global_transform!=ob.global_transform:m[1].global_transform=ob.global_transform
            if not m[1].collision_layer:m[1].collision_layer=m[1].get_meta(&"layer",1)
        elif m[1].collision_layer:m[1].collision_layer=0
func water(p):
    if g.stage==1 and p.x>=47.56 and p.x<73.56 and absf(p.z-1.89)<12.7:return 1.761
    return g.spec.water
func trace(a,b,mask=1):
    if a.distance_squared_to(b)<.00000001:return {}
    var ray=PhysicsRayQueryParameters3D.create(a,b,mask)
    ray.hit_back_faces=true
    return world.direct_space_state.intersect_ray(ray)
func vertical(p,above,below):
    return trace(p+UP*above,p-UP*below)
func has_room(p):
    var opt=PhysicsShapeQueryParameters3D.new()
    opt.shape=capsule
    opt.transform=Transform3D(Basis.IDENTITY,p+UP*(HEIGHT*.5+.027))
    opt.collision_mask=1|8
    return world.direct_space_state.intersect_shape(opt,1).is_empty()
func heavy_hit(collision):
    for i in collision.get_collision_count():
        if collision.get_collider(i).collision_layer==8:return false
    for i in collision.get_collision_count():
        if collision.get_normal(i).y<.982:return true
    return false
# 只在树杈起跳时，沿预期抛物线测量树冠下的净空。枝下蹬离，枝外仍能高跳。
func branch_impulse(p,planar,gravity,launch):
    var allowed=launch
    var peak=launch/gravity
    var right=planar.normalized().cross(UP)*.125
    for side in [Vector3.ZERO,right,-right]:
        for k in [.22,.42,.61,.8,1.,1.22,1.43]:
            var t=peak*k
            var at=p+planar*t+side
            var head=at+UP*1.608
            var height=(launch-gravity*t*.5)*t
            var limb=trace(head-UP*.11,head+UP*(height+.19),3)
            if not limb:continue
            var cover=limb.collider.get_meta(&"surface","")
            if cover not in ["Bark","Twig","Flora","Timber","Wood","Ceramic"]:continue
            var margin=.012 if cover=="Flora" else .088
            var gap=maxf(.0,limb.position.y-head.y-margin)
            allowed=minf(allowed,gap/t+gravity*t*.5)
    return maxf(allowed,minf(launch,sqrt(gravity*.57)))

# 跳跃时，迈出的膝盖、鞋尖和衣摆会探出直立胶囊体。
# 预先测下一步在前方的净空，只收掉朝实体的移动分量。上升和下落由原来的重力计算。
func jump_space(p,v,dt,front,phase,elapsed,duration):
    var direction=front.slide(UP).normalized()
    var side=direction.cross(UP)
    var amount=.0
    var spread=.0
    if phase=="load":
        amount=smoothstep(.0,.133,elapsed)
    elif phase=="air":
        amount=1.
        spread=smoothstep(.0,.215,elapsed)*(1.-smoothstep(duration-.195,duration,elapsed))
    else:return v
    var length=.237+.157*amount+.124*spread
    var drive=v.dot(direction)
    if drive< -2.35:return v
    var offset=v*dt
    var reach=length+.12
    var forward=offset.dot(direction)
    var profile=p+offset-direction*forward
    var max_travel=forward
    for level in [.42,.77,.22]:
        for x in [.0,.098,-.098]:
            var origin=profile+UP*level+side*x
            var edge=trace(origin,origin+direction*reach)
            if not edge or absf(edge.normal.y)>.55 or edge.normal.dot(direction)>-.42:continue
            var tag=edge.collider.get_meta(&"surface","")
            if tag not in ["Bark","Lacquered","Timber","Wood","Plaster","Brick","Arch","Limestone","Rungs"]:continue
            var gap=(edge.position-origin).dot(direction)
            max_travel=minf(max_travel,gap-length+absf(x)*.077)
    if max_travel>=forward:return v
    # 收腿可以小幅后让，移动仍交由实体碰撞求解，不直接改角色坐标。
    return v+direction*(maxf(max_travel/dt,-2.35)-drive)
func walk(p,v,dt,can_step):
    motor.position=p
    var lateral=Vector3(v.x,0.,v.z)
    var horizontal=lateral.length()
    # 先探测立面，再在脚前检查踏面和头顶余量。限制单阶高度，护栏要翻越。
    if can_step and horizontal>.08:
        var contact=KinematicCollision3D.new()
        var axis=lateral.normalized()
        var blocked=motor.test_move(motor.global_transform,lateral*dt+axis*.022,contact,.003,false,4)
        # 鞋尖会先碰到方趺，单看最早碰撞会将它误当成一级台阶。
        var low=p+UP*.24
        var base=trace(low,low+axis*(R+.124+horizontal*dt),8) if blocked else {}
        if base:
            var face=base.normal.slide(UP).normalized()
            var along=clampf(inverse_lerp(.974,.812,-face.dot(axis)),.0,1.)
            # 径直走向柱脚时摩擦抵消细小的侧滑，斜向走仍可顺着柱缘绕过去。
            v-=lateral.slide(face)*(1.-along)
        elif blocked and heavy_hit(contact):
            var floor_hit=vertical(p+axis*(R+.068+horizontal*dt),.337,.013)
            if floor_hit and floor_hit.normal.y>.625:
                var h=floor_hit.position.y-p.y
                # 脚够到还不够，身体也要能站到踏面上。莲花柱础的边沿不能作台阶。
                if h>.028 and h<.323 and not trace(floor_hit.position+UP*.027,floor_hit.position+UP*(HEIGHT+.01)):
                    var lift=UP*(h+.016)
                    var raised=motor.global_transform.translated(lift)
                    if has_room(p+lift) and not motor.test_move(raised,lateral*dt):
                        motor.position+=lift
    motor.velocity=v
    motor.move_and_slide()
    if can_step and v.y<=0. and not motor.is_on_floor():motor.apply_floor_snap()
    if motor.is_on_floor():
        last_floor=motor.position
        support=vertical(motor.position,.154,.366)
        if not support:
            for k in motor.get_slide_collision_count():
                var hit=motor.get_slide_collision(k)
                if hit.get_normal().y>.60:
                    support={"collider":hit.get_collider(),"position":hit.get_position(),"normal":hit.get_normal()}
                    break
        category=support.collider.get_meta(&"surface","") if support else ""
    else:
        support={}
        category=""
    return motor.position
func track():
    if support:return support.collider.get_meta(&"track",-1)
    return -1
func rim(p,direction,reach,min_h):
    # 寻找双手够得到且能够直立的边沿。上方有檐或头顶太低的洞穴不能穿过。
    var headroom=trace(p+UP*(HEIGHT-.1),p+UP*(HEIGHT+reach*.82))
    var maxrise=reach
    if headroom:maxrise=minf(maxrise,headroom.position.y-p.y-HEIGHT+.12)
    if maxrise<min_h:return {}
    for d in [.33,.48,.66,.87,1.05]:
        var q=p+direction*d
        var h=vertical(q,maxrise+.03,.02)
        if not h or h.normal.y<.585:continue
        var dy=h.position.y-p.y
        if dy>maxrise or dy<min_h:continue
        if h.collider.get_meta(&"surface","") in ["Bark","Rungs"]:continue
        var edge=h.position
        for inset in [.22,.11,.0]:
            var landing=vertical(edge+direction*inset,.19,.22)
            if not landing or landing.normal.y<.63 or landing.position.y-p.y>maxrise:continue
            var dest=landing.position+UP*.025
            if not has_room(dest):continue
            if trace(p+UP*(dy+.19),dest+UP*.13):continue
            if trace(p+UP*(dy+1.43),dest+UP*1.39):continue
            return {"target":dest,"edge":edge,"collider":landing.collider}
    return {}

