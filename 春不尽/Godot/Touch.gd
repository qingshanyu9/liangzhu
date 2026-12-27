extends RefCounted
# 触墙时，先减速再从肩前探测能摸到的表面。触点保存在世界空间，镜头旋转不移动手。
const UP=Vector3.UP
const HARD=["Bark","Timber","Wood","Lacquered","Plaster","Brick","Limestone","Arch","Cliff","Rungs","Jade","Stone"]
var progress=.0
var hold_time=.0
var left=1.
var spot=Vector3.ZERO
var normal=Vector3.ZERO
var surface=""
var active=false
var passage={}
var linger=.0
var dt_pose=1./60.
var edge_space:PhysicsShapeQueryParameters3D
var folded={"L_":.0,"R_":.0}
func reset():
    hold_time=.0
    progress=.0
    active=false
    passage.clear()
    folded={"L_":.0,"R_":.0}
    linger=.0
    surface=""
# 留出从跑步过渡到站姿的最后半步，避免身体已经停住而鞋尖还在往树根里迈。
func stride(a,delta,dir):
    var speed=delta.length()
    if speed<.08:return speed
    # 实际滑动可能已经朝侧面，靠墙收步需跟随玩家要去的方向。
    var toward=dir.normalized() if dir.length_squared()>.01 else delta/speed
    var drive=maxf(a.velocity.length(),speed)
    if a.field.motor.is_on_wall() and drive>1.26 and delta.dot(toward)<drive*.53:return .0
    var reach=.337+drive*.093
    for h in [.45,1.07]:
        var p=a.location+UP*h
        var obstacle=a.field.trace(p,p+toward*reach)
        if not obstacle or obstacle.normal.dot(toward)>-.73:continue
        if obstacle.collider.get_meta(&"surface","") in HARD:return .0
    return speed
func probe(a,dir):
    var facing=a.body.global_basis.z
    if facing.dot(dir)<.65:return false
    var best=.47
    var contact={}
    var side=left
    for u in [.114,-.114,.042,-.042]:
        if progress>.12 and u*left<.0:continue
        var origin=a.location+UP*1.262+a.body.global_basis.x*u
        var wall=a.field.trace(origin,origin+dir*.493)
        if not wall or wall.normal.dot(dir)>-.47 or absf(wall.normal.y)>.48:continue
        if wall.collider.get_meta(&"surface","") not in HARD:continue
        var arm=origin.distance_to(wall.position)+.036*(1.-absf(u)/.114)
        if arm>=best:continue
        best=arm
        contact=wall
        side=signf(u)
    if not contact:return false
    if progress<.014 or spot.distance_to(contact.position)>.061:
        spot=contact.position
        normal=contact.normal
    left=side
    surface=contact.collider.get_meta(&"surface","")
    return true
# 掌心和指尖各有厚度。用掌骨中线和食指到小指的连线确定手掌转角。
const PADS={"Hand":.0295,"Index1":.0145,"Index2":.011,"Index3":.010,"Mid1":.0165,"Mid2":.012,"Mid3":.011,"Ring1":.0145,"Ring2":.011,"Ring3":.010,"Pinky1":.014,"Pinky2":.010,"Pinky3":.009,"Thumb1":.014,"Thumb2":.016,"Thumb3":.014}
const LOOSE={"Hand":.042,"Mid1":.022,"Mid3":.034,"Index3":.036,"Ring3":.033,"Pinky3":.031,"Thumb3":.031}
# 跃起时手指会扫过额枋和窗格的下沿。侧面的关节先于指尖碰到棱角。
const AIR_PADS={"Hand":.043,"Mid1":.023,"Mid2":.018,"Mid3":.034,"Index1":.019,"Index2":.018,"Index3":.036,"Ring1":.019,"Ring2":.018,"Ring3":.033,"Pinky1":.018,"Pinky2":.017,"Pinky3":.031,"Thumb1":.022,"Thumb2":.021,"Thumb3":.031}
func flat_hand(g,prefix,w):
    var wrist=prefix+"Hand"
    var mid=prefix+"Mid1"
    var index=prefix+"Index1"
    var little=prefix+"Pinky1"
    if g.joints[mid]<0 or g.joints[index]<0 or g.joints[little]<0:return
    var along=(g.point(mid)-g.point(wrist)).normalized()
    var across=(g.point(index)-g.point(little)).slide(along).normalized()
    if across.length_squared()<.9:return
    var initial=Basis(across,along,across.cross(along))
    var space=g.sk.global_basis.orthonormalized().inverse()
    var out=(space*normal).normalized()
    var rise=(space*UP).slide(out).normalized()
    var aim=(rise.rotated(out,left*.084)-out*.097).normalized()
    var thumb=-left*out.cross(aim).normalized()
    var target=Basis(thumb,aim,thumb.cross(aim))
    g.pivot(wrist,target*initial.transposed(),w)
    # 拇指从掌面向外展开，避免原待机的半握姿势先顶进柱子。
    for j in [1,2]:
        var i0=prefix+"Thumb"+str(j)
        var i1=prefix+"Thumb"+str(j+1)
        if g.joints[i0]>=0 and g.joints[i1]>=0:
            var delta=thumb*(.85 if j==1 else .42)+aim*(.53 if j==1 else .87)+out*.16
            g.align_joint(i0,i1,g.point(i0)+delta*.04,w)
    for pair in [["Index",.088],["Mid",.0],["Ring",-.067],["Pinky",-.155]]:
        var key=prefix+pair[0]
        var axis=(aim+thumb*pair[1]).normalized()
        for j in [1,2]:
            var from=key+str(j)
            var to=key+str(j+1)
            if g.joints[from]<0 or g.joints[to]<0:continue
            g.align_joint(from,to,g.point(from)+axis*.04,w*.83)
# 抬臂、落手或斜擦树干时，肘部和袖口会比手腕更早遇到物体。
# 以胸口为起点看向肘部，将上臂旋转至障碍外，在肘关节中补回原来的腕部朝向。
func clear_elbow(a,g,prefix,chest):
    var elbow=prefix+"Forearm"
    var sk=g.sk
    var hand=prefix+"Hand"
    var wrist=g.point(hand)
    var bend=g.point(elbow)
    var correction=Vector3.ZERO
    var along=.0
    for t in [.0,.34,.61,.79]:
        var p=sk.to_global(bend.lerp(wrist,t))
        var toward=(p-chest).normalized()
        # 宽袖最鼓的地方在前臂中段，袖口随着抬手收紧。
        var radius=.138 if t<.72 else .087
        if progress>.0 and prefix==("L_" if left>0. else "R_"):
            radius-=(.032+t*.04)*smoothstep(.15,.85,progress)
        # 斜擦树皮时，沿手臂方向量出的距离比垂距大。预留一小段后再按切面解算。
        var contact=a.field.trace(chest,p+toward*(radius+.074))
        if not contact:continue
        var n=contact.normal
        if n.dot(toward)>.0:n=-n
        if n.length_squared()<.5:n=-toward
        var gap=clampf(radius+(contact.position-p).dot(n),.0,.208)
        if gap>correction.length():
            correction=n*gap
            along=t
    if correction.length_squared()<.000004:return false
    var turn=sk.get_bone_global_pose(g.joints[hand]).basis.orthonormalized()
    var offset=sk.global_basis.inverse()*correction
    g.align_joint(prefix+"Upperarm",elbow,bend+offset,1.)
    g.align_joint(elbow,hand,wrist+offset*minf(1.,along*2.),1.)
    g.pivot(hand,turn*sk.get_bone_global_pose(g.joints[hand]).basis.orthonormalized().inverse())
    return true
# 腾空时袖子沿墙滑动，以上一帧实际解算出的姿态为起点。
# 先限制上臂、前臂、手掌转速，再做接触修正，避免棱角法线变化时手臂翻到另一边。
func approach_beam(a,g,prefix,side):
    if edge_space==null:
        var shape=CapsuleShape3D.new()
        shape.radius=.405
        shape.height=1.28
        edge_space=PhysicsShapeQueryParameters3D.new()
        edge_space.shape=shape
        edge_space.collision_mask=1
    # 肩外侧预留半步距离。遇到低梁时，先收肘让袖子从下方通过。
    var risk=false
    if a.phase=="air" or a.phase=="load":
        var ahead=Vector3(a.velocity.x,.0,a.velocity.z).limit_length(3.)*.06
        var rise=clampf(a.velocity.y*.061,-.204,.32) if a.phase=="air" else .16
        var test=g.sk.to_global(Vector3(side*.311,1.204+rise,.03))+ahead
        edge_space.transform=Transform3D(Basis.IDENTITY,test)
        risk=not a.field.world.direct_space_state.intersect_shape(edge_space,1).is_empty()
    folded[prefix]=move_toward(folded[prefix],1. if risk else .0,dt_pose*(10.5 if risk else 6.9))
    if folded[prefix]<=.0:return
    var w=smoothstep(.0,1.,folded[prefix])
    var lift=clampf(a.velocity.y/7.,-1.,1.)
    var hand=prefix+"Hand"
    var chest=g.point("Spine02")
    var target=Vector3(side*(.22+.013*lift),chest.y-.295+.038*lift,.067+.018*side+.015*lift)
    g.chain(prefix+"Upperarm",prefix+"Forearm",hand,target,Vector3(.49*side,-.35,-.79),w*.945)
    if g.joints[prefix+"Mid1"]>=0:
        g.align_joint(hand,prefix+"Mid1",g.point(hand)+Vector3(.006*side,-.08,.036),w*.935)
func follow_arm(g,prefix):
    var targets=[]
    var sk=g.sk
    for segment in ["Upperarm","Forearm","Hand"]:
        var bone=prefix+segment
        var id=g.joints[bone]
        var goal=sk.get_bone_global_pose(id).basis.orthonormalized().get_rotation_quaternion()
        if passage.has(id):
            var start=passage[id]
            var arc=start.angle_to(goal)
            var speed=7.6 if segment=="Upperarm" else (9.1 if segment=="Forearm" else 10.6)
            if arc>speed*dt_pose:goal=start.slerp(goal,speed*dt_pose/arc).normalized()
        targets.append([bone,id,goal])
    for target in targets:
        var basis=sk.get_bone_global_pose(target[1]).basis.orthonormalized()
        g.pivot(target[0],Basis(target[2])*basis.transposed())
# 现有动作把屈膝、提脚的幅度做满。斜撞树根或栏杆时，沿实际腿长收起超出净空的部分。
# 测试点随姿势走，只有碰到侧面时才动，不把台阶和脚下的落点当作一面墙。
func leg_clearance(a,g,name,radius):
    var j=g.sk.to_global(g.point(name))
    var root=Vector3(a.location.x,j.y,a.location.z)
    var span=j-root
    if span.length_squared()<.012 or j.y<a.location.y+.045:return Vector3.ZERO
    var axis=span.normalized()
    var hit=a.field.trace(root,j+axis*radius)
    if not hit or absf(hit.normal.y)>.65 or hit.collider.get_meta(&"surface","") not in HARD:return Vector3.ZERO
    return -axis*maxf(.0,(j-hit.position).dot(axis)+radius)
func draw_back(g,parent,child,move):
    var base=g.sk.to_global(g.point(parent))
    var before=g.sk.to_global(g.point(child))-base
    var plane=(before+move).slide(UP)
    var drop=sqrt(maxf(.0,before.length_squared()-plane.length_squared()))
    var goal=base+plane+UP*(drop if before.y>.0 else -drop)
    g.align_joint(parent,child,g.sk.to_local(goal),1.)
func guard_leg(a,g,prefix):
    var hip=prefix+"Thigh"
    var knee=prefix+"Calf"
    var foot=prefix+"Foot"
    var toe=prefix+"ToeBase"
    if g.joints[hip]<0 or g.joints[knee]<0 or g.joints[foot]<0:return
    var old_foot=g.sk.get_bone_global_pose(g.joints[foot]).basis.orthonormalized()
    for i in range(3):
        var shift=leg_clearance(a,g,knee,.081)
        var changed=shift.length_squared()>.000001
        if changed:
            var old_knee=g.sk.get_bone_global_pose(g.joints[knee]).basis.orthonormalized()
            draw_back(g,hip,knee,shift)
            var bent=g.sk.get_bone_global_pose(g.joints[knee]).basis.orthonormalized()
            g.pivot(knee,old_knee*bent.inverse())
        var pull=leg_clearance(a,g,foot,.066)
        var tip=leg_clearance(a,g,toe,.072) if g.joints[toe]>=0 else Vector3.ZERO
        if tip.length_squared()>pull.length_squared():pull=tip
        if pull.length_squared()>.000001:
            draw_back(g,knee,foot,pull)
            var facing=g.sk.get_bone_global_pose(g.joints[foot]).basis.orthonormalized()
            g.pivot(foot,old_foot*facing.inverse())
        elif not changed:break
func space_for_sleeves(a):
    # 做完骨骼插值再检查实际姿势。树瘤、收分柱和低扶手都有可能在途中擦到指尖。
    var g=a.grips
    g.prepare()
    var sk=g.sk
    if a.phase in ["air","load"]:linger=.195
    else:linger=maxf(linger-dt_pose,.0)
    if linger==.0:passage.clear()
    var chest=a.location+UP*1.13
    for side in [1.,-1.]:
        var prefix="L_" if side>0. else "R_"
        if a.phase in ["load","air"]:guard_leg(a,g,prefix)
        var hand=prefix+"Hand"
        if g.joints[hand]<0:continue
        var elbow=prefix+"Forearm"
        var palm=g.joints[hand]
        if linger>.0:
            approach_beam(a,g,prefix,side)
            if not passage.is_empty():follow_arm(g,prefix)
        var pressing=side==left and progress>.0
        # 探手时指尖先于最后一节指骨接近墙面。摊开手掌后再收至掌垫厚度。
        var flat=smoothstep(.68,1.,progress)
        var pads=PADS if pressing else (AIR_PADS if a.phase=="air" else LOOSE)
        for pass_no in range(4):
            var bent=clear_elbow(a,g,prefix,chest)
            var move=Vector3.ZERO
            for mark in pads:
                var id=g.joints[prefix+mark]
                if id<0:continue
                var p=sk.to_global(sk.get_bone_global_pose(id).origin)
                var radius=pads[mark]
                if pressing and LOOSE.has(mark):radius=lerpf(LOOSE[mark],radius,flat)
                var norm=-normal if pressing else (p-chest).normalized()
                var hit=a.field.trace(p-norm*.21 if pressing else chest,p+norm*radius)
                # 贴在墙角或窗沿时，另一面墙可能和掌法线平行，需从胸前再向指尖检查一次。
                if pressing:
                    var across=(p-chest).normalized()
                    var side_hit=a.field.trace(chest,p+across*radius)
                    if side_hit and (not hit or absf(side_hit.normal.dot(norm))<.81):
                        norm=across
                        hit=side_hit
                if not hit:continue
                var surface_normal=hit.normal
                if surface_normal.dot(norm)>.0:surface_normal=-surface_normal
                if surface_normal.length_squared()<.6:surface_normal=-norm
                var gap=clampf(radius+(hit.position-p).dot(surface_normal),.0,.23)
                if gap>move.length():move=surface_normal*gap
            if move.length_squared()<.000001:
                if bent and pass_no<2:continue
                break
            var rotation=sk.get_bone_global_pose(palm).basis.orthonormalized()
            var end=g.point(hand)+sk.global_basis.inverse()*move
            var pole=g.point(elbow)-g.point(prefix+"Upperarm")
            g.chain(prefix+"Upperarm",elbow,hand,end,pole.normalized()+Vector3(.052*side,-.07,-.03),1.)
            var now=sk.get_bone_global_pose(palm).basis.orthonormalized()
            g.pivot(hand,rotation*now.inverse())
        if linger>.0:
            for part in ["Upperarm","Forearm","Hand"]:
                var id=g.joints[prefix+part]
                passage[id]=sk.get_bone_global_pose(id).basis.orthonormalized().get_rotation_quaternion()
func step(a,dt,direction,moved):
    dt_pose=dt
    if not a.backed() or a.puppet:
        if a.phase=="swim":reset()
        hold_time=.0
        progress=.0
        active=false
        surface=""
        return
    var push=direction.length_squared()>.095
    var dir=direction.normalized()
    var slow=moved.dot(dir)<.46 and moved.length()<.91
    hold_time=minf(hold_time+dt,.45) if push and slow else .0
    active=hold_time>.038 and probe(a,dir)
    progress=move_toward(progress,1. if active else .0,dt*(4.43 if active else 5.02))
    if progress<=.0:return
    var g=a.grips
    g.prepare()
    var sk=g.sk
    var local=sk.to_local(spot)
    var front=clampf(inverse_lerp(.01,.143,local.z),.0,1.)
    var w=smoothstep(.0,1.,progress)*front
    if w<.003:return
    # 手腕留出掌厚，指节往上。肘部下垂，躯干轻微后收。
    g.pivot("Waist",Basis(Vector3.RIGHT,-.049)*Basis(UP,-.131*left),w)
    g.pivot("Head",Basis(Vector3.RIGHT,.085)*Basis(UP,.235*left),w*.8)
    var wrist=sk.to_local(spot+normal*.029-UP.slide(normal).normalized()*.071)
    wrist.z=maxf(.076,wrist.z)
    var prefix="L_" if left>0 else "R_"
    g.chain(prefix+"Upperarm",prefix+"Forearm",prefix+"Hand",wrist,Vector3(.48*left,-.92,-.38),w)
    flat_hand(g,prefix,w)

