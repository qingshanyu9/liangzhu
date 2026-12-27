extends RefCounted
var g
var stepping
var tr
var st
var groups=[]
var returning=false
var ride=-1.
var ride_i=-1
var ride_progress=0.
var ride_span=4.8
var ride_from=Vector3.ZERO
var ride_lateral=0.
var ride_end=false
var disembark=false
var silk_id=-1
var silk_open=-1.
var silk_ready=false
var fall=-1.
var fallen=false
var gusts=[]
var prev_glide=0.
var past=[]
var timer=0.
var held=0.
var kicked=0.
var wakes=[]
var signals=[]
var extras=[]
var paid=false
var dive_progress=0.
var hint=false
func setup(garden):
    g=garden
    st=g.stage
    tr=g.traveller
    for i in g.spec.path.size():
        var items=[]
        for ob in g.land.get_children():
            if ob.name.ends_with("_Track%02d"%i):items.append(ob)
        groups.append(items)
        if g.spec.path[i][7]=="brocade":silk_id=i
    if st==1:
        stepping=preload("res://SteppingStones.gd").new()
        stepping.setup(g,groups)
    ride_i={2:4,3:2}.get(st,-1)
    ride_span=4.83 if st==2 else 2.84
    restart()
func restart():
    timer=0.
    returning=false
    dive_progress=0.
    ride=-1.
    held=0.
    prev_glide=0.
    ride_progress=0.
    ride_end=false
    disembark=false
    fall=-1.
    fallen=false
    silk_ready=false
    silk_open=-1.
    hint=false
    tr.hidden={}
    for i in groups.size():
        set_offset(i,Vector3.ZERO)
        for ob in groups[i]:
            ob.visible=true
            ob.rotation=Vector3.ZERO
            ob.scale=Vector3.ONE
    if silk_id>=0:
        tr.hidden[silk_id]=true
        for ob in groups[silk_id]:ob.visible=false
    if st==1:
        stepping.reset()
func set_offset(i,v):
    tr.motion[i]=v
    for ob in groups[i]:ob.position=v
func seek(x):
    if st==1:
        stepping.still(x)
    if silk_id>=0:
        for ob in groups[silk_id]:ob.visible=true
        tr.hidden[silk_id]=false
        silk_ready=true
    if st==2 and x>25.:
        set_offset(4,ferry(clampf((x-25.)/23.,.0,1.)))
    if st==3 and x>11.57:set_offset(2,Vector3.UP*4.52)
    if st==4:
        fallen=x>=9.29
        dive_progress=1. if fallen else 0.
        for ob in groups[2]:ob.visible=not fallen
func ferry(a):
    return Vector3(23.*a,.045*sin(PI*4.*a),1.84*smoothstep(.0,1.,a)-sin(a*TAU)*2.34)
func road(x):
    var ref=g.center(x)
    if st==2 and x>21.09 and x<52.13:
        if x>=24.1 and x<=49.1:
            var ff=ferry(clampf((x-25.)/23.,.0,1.))
            ref.y=-.28
            ref.z=-.67+ff.z
        if x>49.1:
            ref.z=lerpf(1.17,1.25,clampf((x-50.42)/1.71,.0,1.))
            ref.y=lerpf(-.28,-.16,clampf((x-50.42)/1.71,.0,1.))
    if st==3 and x>7.88 and x<12.32:
        ref.y=.32+tr.motion[2].y if x>=8.72 else lerpf(-.06,.32+tr.motion[2].y,clampf((x-7.88)/.84,.0,1.))
    if st==4:
        if fall>=0.:ref.y=tr.location.y
        elif fallen and x<12.38:ref.y=-8.51
        elif not fallen and x>7.34:ref.y=.39
    return ref
func on_arrival():
    return ride_i>=0 and ride<0. and tr.onto(ride_i) and (ride_end or disembark)
func trigger():
    if on_arrival():
        # 回到原处可再出发。乘客仅在第一次登船时自动开航。
        returning=ride_end
        ride=ride_span if returning else 0.
        ride_end=false
        disembark=false
        held=.0
        g.on_event("ride",ride_i)
        return
    if silk_id<0 or silk_ready or silk_open>=0.:return
    if near_silk(5.2):
        silk_open=0.
        for ob in groups[silk_id]:ob.visible=true
        g.on_event("weave",silk_id)
func near_silk(d):
    if silk_id<0 or not tr.dry() or tr.field.category=="Gold":return false
    var path=tr.platforms[silk_id]
    for end in [path[0],path[1]]:
        var dp=tr.location-end
        if absf(dp.y)<(2.91 if tr.field.category=="Pedestal" else 1.07) and absf(dp.x)<d and absf(dp.z)<2.12:return true
    return false
func bridge(dt):
    if silk_id<0:return
    var s=tr.platforms[silk_id]
    hint=near_silk(4.1) and not silk_ready
    if silk_ready or silk_open<0.:return
    silk_open=minf(1.,silk_open+dt*1.95)
    var k=smoothstep(.0,1.,silk_open)
    for ob in groups[silk_id]:
        ob.scale.x=maxf(.002,k)
        ob.position=Vector3(s[0].x*(1.-k),sin(k*PI)*.31,0.)
    if silk_open>=.996:
        silk_ready=true
        tr.hidden[silk_id]=false
        hint=false
func animate_road(dt):
    if st==1:
        stepping.tick(dt)
    if st==2:
        var amount=.082*sin(timer*2.42)
        set_offset(2,Vector3.UP*amount)
        if ride>=.0 or ride_end:
            var v=ferry(ride_progress)
            set_offset(4,v+Vector3.UP*(amount*.63))
        else:set_offset(4,Vector3.UP*amount*.63)
    if st==3 and ride>=.0:set_offset(2,Vector3.UP*ride_progress*4.52)
    if st==4 and fallen:
        set_offset(2,Vector3.DOWN*11.5)
        tr.hidden[2]=true
func travel(dt):
    if ride_i<0:return
    var path=tr.platforms[ride_i]
    var riding=tr.onto(ride_i)
    if disembark and not riding and tr.backed():disembark=false
    if ride_end:
        # 乘客落水或离开下方站台时，空船与升降台能自行返回。
        if not riding and tr.location.distance_to(path[0])<5.6:
            held+=dt
            if held>1.02:
                ride=ride_span
                ride_end=false
                returning=true
                held=0.
        else:held=0.
    if ride<0.:
        if not ride_end and not disembark and riding and tr.location.x>path[0].x+.23 and absf(tr.location.y-path[0].y)<.57:
            ride=.0
            tr.checkpoint=ride_i
            g.on_event("ride",ride_i)
        else:return
    ride+=dt*(-1. if returning else 1.)
    var a=clampf(ride/ride_span,0.,1.)
    ride_progress=smoothstep(0.,1.,a)
    if st==2:ride_progress=lerpf(ride_progress,a,.34)
    if a>=1. and not returning:
        ride_end=true
        ride=-1.
    if a<=0. and returning:
        returning=false
        ride_end=false
        disembark=riding
        ride=-1.
        set_offset(ride_i,Vector3.ZERO)
func dive(dt):
    if st!=4 or fallen:return false
    if fall<0.:
        if tr.location.x<8.31 or not tr.onto(2) or absf(tr.location.y-.39)>.31:return false
        fall=.0
        tr.velocity=Vector3.ZERO
        ride_from=tr.location
        tr.phase="air"
        tr.body.begin_jump()
        g.on_event("dive",2)
    fall+=dt
    var a=clampf(fall/2.38,.0,1.)
    dive_progress=a
    # 相邻台板随机关短暂回退，给后方跟拍留出垂直开口。
    var retract=smoothstep(.015,.281,a)*(1.-smoothstep(.607,.945,a))
    set_offset(1,Vector3(-2.52,-.58,0.)*retract)
    var k=a*a*(1.59-.59*a)
    var to=g.center(10.32)
    tr.location=ride_from.lerp(to,smoothstep(.0,.79,a))
    tr.location.y=lerpf(ride_from.y,to.y,k)+.21*sin(PI*a)
    tr.body.position=tr.location
    tr.body.rotation.y=PI*.5-.99*sin(a*PI)+.45*sin(a*TAU)
    tr.body.jump_pose(.26+a*.74)
    # 转轴在台板与廊道的接缝。先翻下，再离开镜头，人物的惯性把她送进开口。
    var pivot=tr.platforms[2][0]
    var rot=Basis(Vector3.BACK,-smoothstep(.0,.426,a)*1.513)
    var transform=Transform3D(rot,pivot-rot*pivot-Vector3.UP*smoothstep(.32,.93,a)*5.94)
    tr.hidden[2]=true
    for ob in groups[2]:
        ob.transform=transform
        ob.visible=a<.56
    if a>=1.:
        for ob in groups[2]:ob.visible=false
        tr.phase="land"
        tr.index=3
        tr.elapsed=.0
        tr.checkpoint=3
        tr.baseheight=to.y
        tr.grace=.13
        tr.jumping=false
        tr.queue=.0
        tr.body.land()
        fall=-1.
        fallen=true
        g.on_event("land",3)
    return true
# 镜头跟着升降台与翻板穿过真实开口。屋顶、上层地面和装饰始终保留。
func play(dt):
    timer+=dt
    bridge(dt)
    var i=tr.index
    var offset=tr.motion[i] if i>=0 else Vector3.ZERO
    travel(dt)
    animate_road(dt)
    if dive(dt):
        tr.field.sync()
        tr.field.motor.position=tr.location
        return
    tr.field.sync()
    if i>=0 and tr.dry() and not tr.hidden.get(i,false):tr.location+=tr.motion[i]-offset
    tr.step(dt)
