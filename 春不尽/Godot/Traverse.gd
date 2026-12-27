extends RefCounted
# 移动完全由输入、重力和碰撞体决定。路径数据只负责分镜、测试和机关。
const UP=Vector3.UP
var field
var grips
var touch=preload("res://Touch.gd").new()
var interaction=false
var swim_time=.0
var last_shore=Vector3.ZERO
var swim_depth=.937
var last_depth=0.
var low_clearance=false
var takeoff_branch=false
var takeoff_gold=false
var apex_time=.0
var footstep_cooldown=.0
var last_dir=Vector3.RIGHT
var stuck=0.
var normal=Vector3.UP
var goal=false
var settle=0.
var world_input=false
var garden
var body
var data
var stage:int
var puppet=false
var location=Vector3.ZERO
var velocity=Vector3.ZERO
var phase="ground"
var elapsed=0.
var duration=.83
var g=19.1
var queue=0.
var index=0
var checkpoint=0
var grace=.0
var anim
var start_y=0.
var heading=PI*.5
var platforms=[]
var hidden={}
var passed={}
var resets=0
var leaps=0
var impacts=0
var manual=false
var jumping=false
var step_target=Vector3.ZERO
var step_time=.0
var step_speed=.0
var axis=Vector2.ZERO
var stick=Vector2.ZERO
var held_run=false
var boost=false
var finish=false
var motion=[]
var baseheight=.0

func setup(where):
    garden=where
    field=garden.habitat
    grips=preload("res://Grip.gd").new()
    grips.setup(self)
    data=garden.spec
    stage=garden.stage
    body=garden.actor
    puppet=stage in [3,4]
    g=16.9 if puppet else 18.75
    duration=.86 if puppet else .842
    anim=body.player
    anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    for i in range(data.path.size()):
        var section=data.path[i]
        var a=garden.edge(section,false)
        var b=garden.edge(section,true)
        var line3=Vector3(b.x-a.x,0,b.z-a.z)
        platforms.append([a,b,line3.normalized(),line3.length(),section[6],section[7]])
        motion.append(Vector3.ZERO)
    restart()
func restart():
    touch.reset()
    interaction=false
    settle=0.
    grips.cancel()
    goal=false
    swim_time=0.
    stuck=0.
    put_on(0,float(data.start))
    last_shore=location
    checkpoint=0
    finish=false
    leaps=0
    resets=0
    impacts=0
    jumping=false
    axis=Vector2.ZERO
    boost=false
    passed={}
    hidden={}
func put_on(i,d):
    index=i
    location=garden.center(d)+motion[i]
    baseheight=location.y
    field.motor.position=location
    heading=atan2(platforms[i][2].x,platforms[i][2].z)
    velocity=Vector3.ZERO
    grace=.115
    phase="ground"
    elapsed=0.
    queue=0.
    body.position=location
    body.rotation.y=heading
    body.play_clip(&"Idle",.0,true)
    body.player.speed_scale=1.0
    body.player.advance(.0)
func respawn():
    resets+=1
    var d=0. if not checkpoint else (platforms[checkpoint][0].x+platforms[checkpoint][1].x)*.5
    put_on(checkpoint,d)
    garden.on_event("reset",checkpoint)
func foot(i,p,slack=.0):
    if i<0 or i>=platforms.size() or hidden.get(i,false):return null
    var s=platforms[i]
    if s[5]=="river":
        if p.x<s[0].x-.038-slack or p.x>s[1].x+.038+slack:return null
        var ref=garden.center(clampf(p.x,s[0].x,s[1].x))
        if absf(p.z-ref.z)>s[4]*.5+slack:return null
        return ref.y
    var v=p-s[0]-motion[i]
    var along=v.dot(s[2])
    var t=along/s[3]
    if along<-.095-slack or along>s[3]+.095+slack:return null
    var width=s[4]*.5
    var near_edge=absf(v.dot(s[2].cross(Vector3.UP)))
    if s[5] in ["rock","outcrop"]:
        var q=clampf((t-.5)*2.,-.986,.986)
        width*=maxf(.31,sqrt(1.-q*q))
    if near_edge>width-.024+slack:return null
    var y=lerpf(s[0].y,s[1].y,clampf(t,.0,1.))
    if stage==1 and s[5]=="bank":
        var bounds=[38.03,39.22,40.43,41.56,42.73,43.79,44.65,45.61,46.61,47.37,48.18]
        var from=36.75
        for j in bounds.size():
            if p.x<=bounds[j]:
                if j==6:y=1.878
                elif j in [7,8]:y=1.966
                elif j>=9:y=1.956
                else:y=lerpf(s[0].y,s[1].y,((from+bounds[j])*.5-s[0].x)/(s[1].x-s[0].x))
                break
            from=bounds[j]
    if stage==1 and s[5]=="stairs":
        y+=.49*sin(clampf(t,0.,1.)*PI)
    elif s[5]=="stairs":
        var n=maxi(1,roundi(s[3]/.36))
        y=lerpf(s[0].y,s[1].y,clampf((floor(t*n)+.5)/n,.0,1.))
    return y+motion[i].y
func key(positive,negative):
    return float(Input.is_physical_key_pressed(positive))-float(Input.is_physical_key_pressed(negative))
func controls():
    if manual:return
    axis=Vector2(key(KEY_W,KEY_S)+key(KEY_UP,KEY_DOWN),key(KEY_D,KEY_A)+key(KEY_RIGHT,KEY_LEFT))
    axis=axis.limit_length()
    if stick.length_squared()>.01:axis=Vector2(-stick.y,stick.x).limit_length()
    boost=held_run or Input.is_key_pressed(KEY_SHIFT) or (garden.stage==5 and stick.length()>=.89)
    if Input.get_connected_joypads().size():
        var j=Input.get_connected_joypads()[0]
        var v=Vector2(-Input.get_joy_axis(j,JOY_AXIS_LEFT_Y),Input.get_joy_axis(j,JOY_AXIS_LEFT_X))
        if v.length()>.18:axis=v.limit_length()
        boost=boost or Input.is_joy_button_pressed(j,JOY_BUTTON_RIGHT_SHOULDER)
func dry():
    return phase in ["ground","land","load"]
func backed():
    return phase in ["ground","land"]
func onto(i):
    return index==i and backed() and not hidden.get(i,false)
func direction():
    if world_input:return Vector3(axis.x,0.,axis.y)
    var fwd=garden.sight.forward()
    return (axis.x*fwd+axis.y*fwd.cross(UP)).limit_length()
func stand(p):
    takeoff_gold=false
    location=p
    velocity=Vector3.ZERO
    field.motor.position=p
    phase="ground"
    elapsed=0.
    grace=.10
    queue=0.
    index=-1
    body.position=p
    body.play_clip(&"Idle",.057)
    anim.speed_scale=1.
    anim.advance(.0)
func launch_from_grip(d):
    takeoff_gold=false
    phase="air"
    velocity=d*(1.6 if puppet else 2.79)
    velocity.y=g*duration*.32
    elapsed=.095
    queue=0.
    grace=0.
    index=-1
    body.begin_jump()
    leaps+=1
    garden.on_event("launch",-1)
func engage():
    interaction=true
func step(dt):
    controls()
    elapsed+=dt
    if phase!="air":
        low_clearance=false
        apex_time=duration*.5
    elif low_clearance and elapsed<duration*.5:
        # 低檐会提前结束上升。让姿势连续追上下落进度，手臂不会一帧跨过半段跳跃。
        elapsed=minf(elapsed+dt*.78,duration*.5)
    queue=maxf(.0,queue-dt)
    if jumping:
        queue=.179
        jumping=false
    var use=interaction
    interaction=false
    var dir=direction()
    if dir.length_squared()>.009:last_dir=dir.normalized()
    if grips.step(dt,use,dir):
        touch.reset()
        return
    if use:garden.acts.trigger()
    if settle>0.:
        settle=maxf(.0,settle-dt)
        if dir.length()<.1 or queue>0.:settle=.0
        dir*=1.-smoothstep(.0,.185,settle)
    var sprint=boost and not puppet
    var speed=1.34 if puppet else (5.15 if sprint else 3.75)
    if puppet and phase=="air":speed=1.96
    if phase=="swim":speed=1.16 if puppet else (2.49 if sprint else 1.82)
    elif garden.acts.ride>=.0 and onto(garden.acts.ride_i):
        if not sprint:speed=minf(1.21,speed)
    var accel=32. if not puppet else 12.
    var v=Vector2(velocity.x,velocity.z)
    var damp=.51 if phase=="swim" else (.67 if phase=="air" else 1.)
    var planar=v.move_toward(Vector2(dir.x,dir.z)*speed,accel*damp*dt)
    velocity.x=planar.x
    velocity.z=planar.y
    if phase=="air" and step_time>0.:
        var need=(step_target-location).slide(UP)
        var release=dir.length_squared()>.06 and dir.dot(need.normalized())<-.32
        if not release:
            var v_guided=(need/maxf(step_time,dt)).limit_length(step_speed)
            velocity.x=v_guided.x
            velocity.z=v_guided.z
            step_time=maxf(.0,step_time-dt)
        else:step_time=.0
    if phase=="load" and field.category=="Gold":
        velocity.x*=.27
        velocity.z*=.27
    if planar.length()>.044:heading=atan2(velocity.x,velocity.z)
    body.rotation.y=lerp_angle(body.rotation.y,heading,1.-exp(-dt*17.))
    if queue>0. and (phase=="ground" or (phase=="land" and elapsed>.04) or (phase=="air" and grace>0.)):
        takeoff_branch=field.category=="Bark"
        takeoff_gold=field.category=="Gold" and backed()
        phase="load"
        queue=.0
        grace=.0
        elapsed=.0
        body.begin_jump()
    var before=location
    var water=field.water(location)
    var motion_step=velocity
    if phase=="swim":
        swim_time+=dt
        var surface=water-swim_depth+.044*sin(swim_time*3.41)
        velocity.y=clampf((surface-location.y)*8.,-1.65,2.6)
        motion_step.y=velocity.y
    elif phase=="air":
        grace=maxf(.0,grace-dt)
        motion_step.y-=g*dt*.5
        velocity.y=maxf(velocity.y-g*dt,-25.)
    else:
        velocity.y=.0
        motion_step.y=-.96
    if phase=="air" or phase=="load":
        motion_step=field.jump_space(location,motion_step,dt,body.global_basis.z,phase,elapsed,duration)
    location=field.walk(location,motion_step,dt,dry())
    var grounded=field.motor.is_on_floor()
    if field.motor.is_on_ceiling() and velocity.y>0.:
        velocity.y=.0
        low_clearance=true
    water=field.water(location)
    var prev_index=index
    index=field.track()
    if grounded and velocity.y<=.001 and location.y>=water-swim_depth-.12:
        normal=field.motor.get_floor_normal()
        if phase=="air":
            phase="land"
            elapsed=.0
            body.land()
            step_time=.0
            impacts+=1
            garden.on_event("land",index)
        elif phase=="swim":
            phase="ground"
            elapsed=.0
        velocity.y=0.
        baseheight=location.y
        if phase!="load":grace=.111
        if index>=0 and platforms[index][5] not in ["brocade","drop","lift","ferry","raft"]:checkpoint=index
        if field.category not in ["Bark","Rungs"] and not hidden.get(index,false) and location.y>water-.20:
            last_shore=location
    elif location.y<=water-swim_depth and velocity.y<=.0:
        if phase!="swim":
            swim_time=0.
            elapsed=0.
            queue=0.
            phase="swim"
            velocity.y=maxf(velocity.y*.14,-1.36)
            garden.on_event("water",-1)
        index=-1
        grace=.0
    elif dry() and phase!="load":
        phase="air"
        elapsed=duration*.5
        velocity.y=.0
        body.begin_jump()
    elif phase=="load":index=prev_index
    if phase=="air":
        var k=elapsed/duration
        if apex_time>.0 and apex_time<duration*.5:
            k=.5*elapsed/apex_time if elapsed<=apex_time else .5+(elapsed-apex_time)/duration
        body.jump_pose(clampf(k,.0,1.))
    elif phase=="load":
        anim.advance(dt)
        body.adjust_takeoff(elapsed)
        if elapsed>=.133:
            phase="air"
            velocity.y=g*duration*.5
            if takeoff_branch:
                velocity.y=field.branch_impulse(location,velocity.slide(UP),g,velocity.y)
                apex_time=velocity.y/g
            start_y=location.y
            elapsed=0.
            leaps+=1
            garden.on_event("launch",index)
    elif phase=="land":
        anim.advance(dt)
        if elapsed>.103:phase="ground"
    elif phase=="swim":
        grips.swim(swim_time,planar.length()/speed,dt)
    else:
        var actual=Vector3(location.x-before.x,.0,location.z-before.z)/dt
        var stride_speed=touch.stride(self,actual,dir)
        if stride_speed<.05 and planar.length()>.49:
            # 挤近障碍时让跑步尾帧快一点收住，朝向仍沿用原先的转身缓动。
            body.play_clip(&"Idle",.073)
            anim.speed_scale=1.
        else:
            body.locomotion(minf(planar.length(),stride_speed),sprint)
        anim.advance(dt)
    # 人物胶囊沿平滑的瓦沟行走，鞋底落在半圆形的筒瓦上。
    body.position=location+Vector3.UP*(.046 if field.category=="Ceramic" and backed() else .0)
    touch.step(self,dt,dir,(location-before)/dt)
    if phase!="swim":touch.space_for_sleeves(self)
    if location.y<water-3.1 or not location.is_finite():
        stand(last_shore)
        resets+=1
        garden.on_event("reset",-1)
