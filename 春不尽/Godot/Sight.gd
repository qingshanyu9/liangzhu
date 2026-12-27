extends RefCounted
## 跟拍只跟随位移。除手动环顾和章节结尾外，无自动横摇、切机、变焦或回正。
const UP=Vector3.UP
var g
var tr
var yaw=0.
var pitch=.304
var yaw_now=.0
var pitch_now=.304
var length=5.18
var boom=5.18
var focus=Vector3.ZERO
var current=Vector3.RIGHT
var drag=false
var initialized=false
var pinned=true
var ease_out=0.
var motion=Vector3.ZERO
var radial_speed=.0
var targets=[]
var footing=0.
func setup(scene):
    g=scene
    tr=g.traveller
    center()
    reset()
func reset():
    initialized=false
    ease_out=.0
    radial_speed=.0
    drag=false
    motion=Vector3.ZERO
    yaw_now=yaw
    pitch_now=pitch
    current=Vector3(cos(yaw),0,sin(yaw))
func forward():return current
func center():
    yaw=.0
    pitch=.304
    length=5.18
func engage(_unused=false):pass
func turn(dx,dy):
    yaw=wrapf(yaw+dx,-PI,PI)
    pitch=clampf(pitch+dy,-.62,1.12)
func input(e):
    if e is InputEventMouseButton:
        if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:drag=e.pressed
        if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            length=clampf(length-.42*e.factor*(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1),2.62,8.84)
    if e is InputEventMouseMotion and drag:
        turn(e.relative.x*.0038,e.relative.y*.0032)
    if e is InputEventPanGesture:turn(e.delta.x*.038,e.delta.y*.032)
    if e is InputEventMagnifyGesture:length=clampf(length/e.factor,2.62,8.84)
    if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_C:center()
    if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_RIGHT_STICK:center()
func free_arm(eye,arm,right):
    var safe=length
    var max_arm=eye+arm*length
    for side in [Vector3.ZERO,right*.134,-right*.134,UP*.145,-UP*.143]:
        var hit=g.habitat.trace(eye+arm*.24+side,max_arm+side,1)
        if hit.is_empty():continue
        var hit_d=(hit.position-eye).dot(arm)
        var kind=hit.collider.get_meta(&"surface","")
        if kind in ["Gold","Envelope"]:continue
        if kind=="Pedestal" and tr.location.x>hit.collider.position.x+1.18:continue
        # Thin eaves do not pull the lens behind a post and out again.
        if hit_d<.58 and hit.normal.dot(arm)>0.:continue
        safe=minf(safe,maxf(.64,hit_d-.17))
    return safe
# 支桥与正路垂直相交，右边的梁柱和尽头的柳枝会从画面侧面经过。
# 在接近这两处实体之前就给摇臂留出缓冲段。保持镜头朝向、肩位和视角。
func gallery_clearance(p,arm,gap):
    if g.stage!=2 or g.flying or p.x<60. or p.x>69. or p.z< -2.6 or arm.x>-.78:return gap
    var side=tr.velocity.z
    var lead=clampf(side*.183,-.82,.82)
    for node in [Vector3(61.84,0.,.92),Vector3(62.47,0.,9.71)]:
        var distance=(node.x-p.x)/arm.x
        var ordinate=p.z+arm.z*distance-node.z
        var cross=minf(absf(ordinate),absf(ordinate+lead))
        var span=1.53 if node.z<2. and ordinate<0. else 3.12
        var weight=(1.-smoothstep(.68,span,cross))*smoothstep(1.3,2.44,distance)
        var desired=maxf(2.915 if node.z<2. else 2.976,distance-.50)
        if desired<gap:gap=lerpf(gap,desired,weight)
    return gap
func follow(dt):
    # 窗口从后台恢复或短时间丢帧时，限制单次弹簧积分步长，避免近景突然穿过主角。
    dt=minf(dt,.08333)
    if not Input.get_connected_joypads().is_empty():
        var id=Input.get_connected_joypads()[0]
        var pad=Vector2(Input.get_joy_axis(id,JOY_AXIS_RIGHT_X),Input.get_joy_axis(id,JOY_AXIS_RIGHT_Y))
        if pad.length()>.17:turn(pad.x*dt*2.,pad.y*dt*1.45)
    var ease=1.-exp(-dt*17.5)
    yaw_now=lerp_angle(yaw_now,yaw,ease)
    pitch_now=lerpf(pitch_now,pitch,ease)
    current=Vector3(cos(yaw_now),0,sin(yaw_now))
    var air=tr.phase=="air" and not g.flying and g.acts.fall<0.
    var h=1.03 if not g.flying else 1.12
    var ahead=.28 if g.flying else .51
    var right=current.cross(UP)
    # 同侧留景。只跟位移，角色不会随每一步左右换肩。
    var shoulder=.69 if not g.flying else .27
    var desired=tr.location+UP*h+current*ahead+right*shoulder
    if not air or not initialized:footing=tr.location.y
    # 跨阶时保留脚下的落点，跳起幅度由角色在画框中表现。
    var diving=g.stage==4 and g.acts.fall>=0.
    var path_factor=.0
    if diving:
        var fall_time=g.acts.dive_progress
        path_factor=smoothstep(.0,.26,fall_time)*(1.-smoothstep(.736,.976,fall_time))
    if air:
        desired.y-=.601*clampf(tr.location.y-footing,0.,1.67)
        # 下落时提前看向脚下，落地瞬间无需跟随向下的全速惯性。
        desired.y-=smoothstep(.0,7.9,-tr.velocity.y)*.788
    if not initialized or focus.distance_squared_to(desired)>36.:
        focus=desired
        motion=Vector3.ZERO
    else:
        # Critically damped spring. A lower vertical bandwidth rejects footfalls and stair jitter.
        var speed_y=lerpf(13.5 if air else (14. if g.flying else 13.),19.,path_factor)
        for dim in 3:
            var speed=speed_y if dim==1 else 25.
            var dx=focus[dim]-desired[dim]
            var v=motion[dim]
            var k=exp(-speed*dt)
            var m=(v+speed*dx)*dt
            motion[dim]=(v-speed*m)*k
            focus[dim]=desired[dim]+(dx+m)*k
    var arm=-current*cos(pitch_now)+UP*sin(pitch_now)
    # 跳至高台和落到低处时，按身体与画框的偏移量柔和限制弹簧滞后。
    # 不改弹簧内部位置、镜头朝向和视角，避免着陆一帧突然回弹。
    var pivot=focus
    if not g.flying:
        var lag=focus.y-(tr.location.y+h)
        var room=lerpf(.586,.34,path_factor)
        if absf(lag)>room:
            var rest=absf(lag)-room
            var cushion=lerpf(.403,.14,path_factor)
            var slack=rest/sqrt(1.+rest*rest/(cushion*cushion))
            pivot.y=tr.location.y+h+signf(lag)*(room+slack)
    var gap=gallery_clearance(pivot,arm,free_arm(pivot,arm,right))
    if g.stage==4 and g.acts.fall>=0.:
        var t=g.acts.dive_progress
        gap=minf(gap,length-1.12*smoothstep(.0,.255,t)*(1.-smoothstep(.56,.93,t)))
    if not initialized:
        boom=gap
        initialized=true
    else:
        if gap<boom-.07:ease_out=.24
        else:ease_out=maxf(0.,ease_out-dt)
        var rate=11.5 if gap<boom else (1.25 if ease_out>0. else 3.8)
        var v=clampf((gap-boom)*rate,-5.7,3.24)
        radial_speed=move_toward(radial_speed,v,dt*39.)
        boom+=radial_speed*dt
    # The pivot must never move inside a character, even inside a narrow alcove.
    boom=maxf(1.86 if g.flying else 2.45,boom)
    # 缩臂时画面可用高度变小，以头顶和足底在相机空间的投影柔和收紧垂直余量。
    if not g.flying and not diving and boom<5.04 and absf(pitch_now)<.75:
        var fore=(pivot-tr.location).dot(current)
        var sn=sin(pitch_now)
        var cs=cos(pitch_now)
        var s=.365
        var lo=1.86-(s*boom+fore*(sn-s*cs))/(cs+s*sn)
        var hi=-.035+(s*boom-fore*(sn+s*cs))/(cs-s*sn)
        var mid=(lo+hi)*.5-.031*(1.-smoothstep(2.95,3.86,boom))
        var reach=maxf(0.,(hi-lo)*.5)
        var delta=pivot.y-tr.location.y-mid
        if reach<.001:pivot.y=tr.location.y+mid
        elif absf(delta)>reach*.74:
            var spill=absf(delta)-.74*reach
            var limit=.26*reach
            pivot.y=tr.location.y+mid+signf(delta)*(.74*reach+spill/sqrt(1.+spill*spill/(limit*limit)))
    var eye=pivot+arm*boom
    var water=g.habitat.water(eye)
    if eye.y<water+.21 and not g.flying:eye.y=water+.21
    g.cam.position=eye
    g.cam.fov=48.
    g.cam.look_at(pivot,UP)

