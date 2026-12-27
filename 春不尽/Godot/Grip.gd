extends RefCounted
# 攀爬使用树干截面的中心和半径。手脚在相邻支点间交替换握。
const UP=Vector3.UP
var owner:WeakRef
var tr:
    get:return owner.get_ref()
var field
var sk:Skeleton3D
var joints={}
var hold={}
var mode=""
var h=.0
var entry=Vector3.ZERO
var n=Vector3.RIGHT
var initial_n=Vector3.RIGHT
var start=Vector3.ZERO
var dest=Vector3.ZERO
var lip=Vector3.ZERO
var time=0.
var span=.63
var start_h=0.
var end_h=0.
var reversed=false
var source_index=-1
var blocked=.0
var climb_len=.0
var help=""
var last_exit=Vector3.ZERO
var target_hint={}
var view_angle=0.
var route
var solved={}
var reason=""

func setup(traveller):
    owner=weakref(traveller)
    field=tr.field
func cancel():
    mode=""
    hold={}
    route=null
    help=""
    target_hint={}
    time=.0
    reversed=false
    blocked=.0
    source_index=-1
func prepare():
    if sk and is_instance_valid(sk):return
    sk=tr.body.skeleton
    for b in ["Hip","Waist","Spine01","Spine02","Head","L_Upperarm","R_Upperarm","L_Forearm","R_Forearm","L_Hand","R_Hand","L_Mid1","R_Mid1","L_Index2","R_Index2","L_Mid2","R_Mid2","L_Pinky1","R_Pinky1","L_Thigh","R_Thigh","L_Calf","R_Calf","L_Foot","R_Foot","L_ToeBase","R_ToeBase"]:
        joints[b]=sk.find_bone(b)
    for side in ["L_","R_"]:
        for k in ["Thumb","Index","Mid","Ring","Pinky"]:
            for j in [1,2,3]:
                var key=side+k+str(j)
                joints[key]=sk.find_bone(key)
func sample_idle(dt):
    prepare()
    tr.body.play_clip(&"Idle",.0)
    tr.anim.speed_scale=1.
    tr.anim.advance(dt)
func pivot(j,r,weight=1.):
    var b=joints[j]
    if b<0:return
    var p=sk.get_bone_parent(b)
    var mat=sk.get_bone_global_pose(p).basis.orthonormalized()
    var delta=(mat.inverse()*r*mat).get_rotation_quaternion()
    var original=sk.get_bone_pose_rotation(b)
    sk.set_bone_pose_rotation(b,original.slerp((delta*original).normalized(),clampf(weight,0.,1.)))
func point(j):
    return sk.get_bone_global_pose(joints[j]).origin
func align_joint(a,b,q,weight):
    var base=point(a)
    var v0=(point(b)-base).normalized()
    var v1=(q-base).normalized()
    if v1.length_squared()>.99 and v0.length_squared()>.99:
        pivot(a,Basis(Quaternion(v0,v1)),weight)
func chain(a,b,c,target,pole,weight):
    if joints[a]<0 or joints[b]<0 or joints[c]<0 or weight<.0001:return
    var p=point(a)
    var ab=point(b).distance_to(p)
    var bc=point(c).distance_to(point(b))
    var aim=(target-p).normalized()
    var span_len=clampf(p.distance_to(target),absf(ab-bc)+.003,ab+bc-.004)
    var x=(ab*ab+span_len*span_len-bc*bc)/maxf(.001,2.*span_len)
    var y=sqrt(maxf(.0,ab*ab-x*x))
    var elbow=p+aim*x+(pole-aim*aim.dot(pole)).normalized()*y
    align_joint(a,b,elbow,weight)
    align_joint(b,c,target,weight)
func arm(side,target,w):
    var prefix="L_" if side>0. else "R_"
    chain(prefix+"Upperarm",prefix+"Forearm",prefix+"Hand",target,Vector3(.64*side,-.76,-.26),w)
func leg(side,target,w):
    var prefix="L_" if side>0. else "R_"
    chain(prefix+"Thigh",prefix+"Calf",prefix+"Foot",target,Vector3(.53*side,.06,.89),w)
func swim(clock,speed,dt):
    sample_idle(dt)
    var q=clampf(clock*4.,.0,1.)
    var a=clock*3.12
    pivot("Waist",Basis(Vector3.RIGHT,.13+.16*speed),q)
    pivot("Head",Basis(Vector3.RIGHT,-.12-.11*speed),q)
    for s in [1.,-1.]:
        arm(s,Vector3((.36+.176*sin(a))*s,1.16+.089*cos(a),.156+.229*cos(a+.31)),q*.98)
        leg(s,Vector3(s*.127,.21+.059*s*cos(a),-.26-.154*s*sin(a)),q*.86)
func climb_pose(clock,w,dt):
    sample_idle(dt)
    var a=clock*PI/.304
    pivot("Waist",Basis(Vector3.RIGHT,.092),w)
    pivot("Head",Basis(Vector3.RIGHT,-.26),w)
    for s in [1.,-1.]:
        var reach=sin(a)*s
        var release=maxf(.0,cos(a)*s)
        arm(s,Vector3(s*.167,1.48+.164*reach,.317-.126*release),w)
        leg(s,Vector3(s*.131,.245-.139*reach,.188-.081*maxf(.0,-cos(a)*s)),w)
func rise_pose(k,dt):
    sample_idle(dt)
    var w=sin(PI*clampf(k,.0,1.))
    pivot("Waist",Basis(Vector3.RIGHT,.48),w)
    pivot("Head",Basis(Vector3.RIGHT,-.26),w)
    for s in [1.,-1.]:
        var th=smoothstep(.19,.72,k-(s+1.)*.062)
        arm(s,Vector3(s*.184,1.52-.63*th,.365-.103*th),minf(w*1.97,1.))
        leg(s,Vector3(.162*s,.197+th*(.31 if s>0 else .107),.16+.115*s),w*.9)
func nearest():
    var p=tr.location
    var best=1.68
    var out={}
    var id=-1
    for item in field.climbs:
        id+=1
        var platform=item.get("footing",item.exit)
        var top=p.distance_to(platform)
        if top<.88 and top<best and tr.backed() and absf(p.y-platform.y)<.47:
            if not field.trace(p+UP*.83,platform+UP*.83):
                if top<.36:return {"item":item,"id":id,"descending":true}
                best=top
                out={"item":item,"id":id,"descending":true}
        if p.y<item.base.y-(1.49 if tr.phase=="swim" and item.kind=="ladder" else 1.23) or p.y>item.points[-1].y-.55:continue
        var cp=point_at(item,p.y+.64)
        var flat=Vector3(p.x-cp.x,0.,p.z-cp.z)
        var r=radius_at(item,p.y+.64)
        var distance=flat.length()-r
        if distance>1.05 or distance>=best:continue
        if item.kind=="ladder" and flat.dot(item.face)<-.114:continue
        var block=field.trace(p+UP*.85,cp+UP*.18)
        if block and block.collider.get_meta(&"surface","") not in ["Bark","Rungs"]:continue
        best=distance
        out={"item":item,"id":id,"descending":false}
    return out
func point_at(item,y):
    var points=item.points
    for j in range(1,points.size()):
        var a=points[j-1]
        var b=points[j]
        if y<=b.y:return a.lerp(b,clampf((y-a.y)/maxf(.001,b.y-a.y),0.,1.))
    return points[-1]
func radius_at(item,y):
    var f=item.curve
    for j in range(1,f.size()):
        if y<=f[j][1]:return lerpf(f[j-1][3],f[j][3],clampf((y-f[j-1][1])/maxf(.01,f[j][1]-f[j-1][1]),0.,1.))
    return f[-1][3]
func on_stem(y):
    if route:return route.at(y)
    var q=point_at(hold,y+.81)
    var r=radius_at(hold,y+.81)+(.29 if hold.kind=="ladder" else .327)
    return Vector3(q.x,y,q.z)+n*r
func mount(info):
    hold=info.item
    source_index=info.id
    reversed=info.descending
    var p=tr.location
    var stem=point_at(hold,p.y+.73)
    var radial=Vector3(p.x-stem.x,0.,p.z-stem.z).normalized()
    if radial.length_squared()<.8 or hold.kind=="ladder":radial=hold.face
    var landing=find_exit()
    if landing==null:
        cancel()
        reason="exit"
        return false
    if reversed and solved.has(source_index) and solved[source_index].exit.distance_to(p)<.22:
        route=solved[source_index]
    else:
        route=preload("res://Ascent.gd").new()
        if not route.solve(self,hold.face if reversed else radial,reversed,p if reversed else landing):
            reason="clearance "+route.debug
            cancel()
            return false
    reason=""
    solved[source_index]=route
    start_h=route.floor_h
    end_h=route.edge_h
    h=end_h if reversed else clampf(p.y,start_h,end_h)
    n=route.face(h)
    initial_n=n
    entry=p
    start=p
    time=.0
    mode="down" if reversed else "grab"
    span=.83 if reversed else clampf(p.distance_to(on_stem(h))/1.76,.19,.73)
    tr.phase="climb"
    tr.velocity=Vector3.ZERO
    tr.index=-1
    tr.queue=.0
    tr.grace=.0
    tr.elapsed=.0
    tr.garden.on_event("grip_"+hold.kind,source_index)
    if reversed:
        dest=on_stem(h)
        start=p
        lip=hold.get("footing",hold.exit)
    var view=tr.garden.sight
    view.engage()
    if not view.pinned and not reversed:
        # 入梯时只调整自动跟拍的机位，手动拖动镜头可随时接管。
        var face=-n
        view.yaw=atan2(face.z,face.x)+.53
        view.pitch=.183
    return true
func find_exit():
    var p=hold.exit
    var trials=[p]
    if hold.kind=="tree" and hold.has("branch"):
        for k in [4,6,3,7,2]:
            trials.append(field.vec(hold.branch[k])+UP*.19)
    else:
        for k in [.23,-.19,.46,.69,-.36]:trials.append(p-hold.face*k)
    for anchor in trials:
        var hit=field.vertical(anchor,.58,.83)
        if not hit or hit.normal.y<.57:continue
        if hold.kind=="tree" and hit.collider.get_meta(&"surface","")!="Bark":continue
        var q=hit.position+UP*.057
        if field.has_room(q):
            hold["footing"]=q
            return q
    return null
func release(jump,dir):
    var d=n if dir.length()<.14 or dir.dot(n)<-.26 else dir.normalized()
    if jump:
        tr.launch_from_grip(d)
    else:
        tr.phase="air"
        tr.body.begin_jump()
        tr.velocity=n*.57
        tr.elapsed=tr.duration*.5
        tr.index=-1
        tr.grace=.0
        tr.queue=.0
    cancel()
    blocked=.42
func pull(q,edge,reach):
    dest=q
    lip=edge
    start=tr.location
    time=.0
    mode="up"
    tr.phase="mantle"
    span=clampf(.35+reach*.202,.38,.81)
    tr.queue=.0
    tr.index=-1
    tr.velocity=Vector3.ZERO
    tr.garden.sight.engage()
func try_rim(dir):
    if field.category=="Gold":return false
    var axis=dir.normalized() if dir.length()>.1 else Vector3(sin(tr.heading),0.,cos(tr.heading))
    var reach=1.73 if tr.phase!="swim" else 2.28
    var edge=field.rim(tr.location,axis,reach,.32)
    if not edge:return false
    if edge.collider.get_meta("surface","")=="Pedestal":return false
    if tr.phase=="air" and tr.velocity.y< -6.9:return false
    pull(edge.target,edge.edge,edge.target.y-tr.location.y)
    tr.garden.on_event("mantle",-1)
    return true
func step(dt,use,dir):
    time+=dt
    blocked=maxf(0.,blocked-dt)
    if not mode:
        help=""
        if blocked>0.:return false
        target_hint=nearest()
        if target_hint:
            help="E  ·  下去" if target_hint.descending else ("E  ·  攀树" if target_hint.item.kind=="tree" else "E  ·  扶梯")
            if use:
                if mount(target_hint):return true
                if tr.garden.guide:tr.garden.guide.notice("换一侧靠近",1.21)
                use=false
        if use and not tr.garden.acts.hint and not tr.garden.acts.on_arrival() and try_rim(dir):return true
        if tr.phase=="swim":
            if not target_hint:help="空格  ·  上岸"
            if tr.queue>0.:
                tr.queue=.0
                if try_rim(dir):return true
        return false
    if mode in ["climb","grab"]:
        help="W / S  ·  攀爬     空格  ·  跳离"
        if use or tr.queue>.0:
            release(tr.queue>0.,dir)
            return true
    else:help=""
    var face=-n
    if mode=="grab":
        var k=smoothstep(.0,1.,time/span)
        tr.location=entry.lerp(on_stem(h),k)
        climb_pose(h-start_h,k,dt)
        if time>=span:
            mode="climb"
            time=.0
    elif mode=="climb":
        var step_dir=tr.axis.x
        if reversed and time<.27:step_dir=minf(-.56,step_dir)
        var s=1.07 if tr.puppet else (1.73 if tr.boost else 1.31)
        h=clampf(h+step_dir*dt*s,start_h,end_h)
        n=route.face(h)
        face=-n
        tr.location=on_stem(h)
        climb_pose(h-start_h,1.,dt)
        if h<=start_h+.001 and step_dir<-.1:
            mode="alight"
            start=tr.location
            dest=route.foot
            time=.0
            span=clampf(start.distance_to(dest)*.63,.224,.82)
        elif h>=end_h-.001 and step_dir>.1:
            var q=route.exit
            if q!=null:
                last_exit=q
                pull(q,hold.points[-1],q.y-tr.location.y)
                span=clampf(.384+q.distance_to(tr.location)*.269,.685,1.03)
            else:help="上方受阻   ·   空格跳离"
    elif mode=="alight":
        var k=smoothstep(.0,1.,time/span)
        tr.location=start.lerp(dest,k)
        climb_pose(h-start_h,1.-k,dt)
        if time>=span:
            if route.water:
                tr.phase="swim"
                tr.velocity=Vector3.ZERO
                tr.elapsed=.0
                tr.swim_time=.0
            else:tr.stand(dest)
            cancel()
            blocked=.31
    else:
        var k=clampf(time/span,.0,1.)
        var down=mode=="down"
        var a=dest if down else start
        var b=start if down else dest
        var u=1.-k if down else k
        # 在手先扣住边缘后抬膝，再翻身把重心移过边缘。
        if route:
            tr.location=route.arc(u)
            if down:tr.location+=(start-route.exit)*(1.-smoothstep(.0,.43,k))
        else:
            tr.location=a.lerp(b,smoothstep(.49,.977,u))
            tr.location.y=lerpf(a.y,b.y,smoothstep(.0,.609,u))+.126*sin(PI*u)
        face=Vector3(b.x-a.x,0.,b.z-a.z).normalized()
        rise_pose(u,dt)
        if time>=span:
            if down:
                mode="climb"
                time=.0
            else:
                tr.stand(dest)
                tr.garden.on_event("perch",source_index)
                cancel()
                blocked=.34
                tr.settle=.232
    if face.length_squared()>.004:
        tr.heading=atan2(face.x,face.z)
        tr.body.rotation.y=lerp_angle(tr.body.rotation.y,tr.heading,1.-exp(-dt*11.))
    tr.body.position=tr.location
    field.motor.position=tr.location
    return true

