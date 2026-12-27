extends RefCounted
const BUTTERFLY=preload("res://zyt_butterfly/Butterfly.tscn")
const UP=Vector3.UP
var g
var tr
var wing
var motor:CharacterBody3D
var up=false
var down=false
var velocity=Vector3.ZERO
var at=Vector3.ZERO
var yaw=-PI*.5
var glide=.0
var shift=0.
var last_safe
var line:MeshInstance3D
var path:ImmediateMesh
var route_material:StandardMaterial3D
var destination=Vector3.ZERO
var ordinary=false
var ribbon_tick=0.
var targets=[]
var beat=.0
func init(game,goal,permanent,pads):
    g=game
    tr=g.traveller
    destination=goal
    ordinary=permanent
    targets=pads.raised
    if ordinary:spread()
func configure():
    wing=BUTTERFLY.instantiate()
    wing.automatic=false
    wing.density=.76 if g.quality>1 else .41
    wing.glow=.91
    wing.persistence=.85
    wing.scale=Vector3.ONE*1.31
    g.root.add_child(wing)
    motor=CharacterBody3D.new()
    motor.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
    motor.collision_layer=0
    motor.collision_mask=1
    var shell=SphereShape3D.new()
    shell.radius=.188
    var cs=CollisionShape3D.new()
    cs.shape=shell
    motor.add_child(cs)
    g.root.add_child(motor)
    if not ordinary:return
    line=MeshInstance3D.new()
    path=ImmediateMesh.new()
    line.mesh=path
    line.cast_shadow=0
    line.layers=2
    route_material=StandardMaterial3D.new()
    route_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    route_material.cull_mode=BaseMaterial3D.CULL_DISABLED
    route_material.vertex_color_use_as_albedo=true
    route_material.albedo_color=Color(1.5,1.1,1.1)
    g.root.add_child(line)
func spread():
    if wing==null:configure()
    tr.grips.cancel()
    tr.touch.reset()
    tr.interaction=false
    tr.jumping=false
    tr.queue=0.
    tr.step_time=0.
    tr.index=-1
    tr.phase="wing"
    tr.velocity=Vector3.ZERO
    if g.stage==4 and g.acts.fall>=0.:
        g.acts.fall=-1.
        g.acts.set_offset(1,Vector3.ZERO)
        g.acts.fallen=true
        for ob in g.acts.groups[2]:ob.visible=false
    last_safe=tr.location
    g.actor.visible=false
    g.flying=true
    wing.visible=true
    at=tr.location+UP*1.08
    yaw=atan2(-sin(tr.heading),-cos(tr.heading))
    motor.position=at
    velocity=Vector3.ZERO
    wing.position=at
    wing.rotation.y=yaw
    wing.clear_trail()
    wing.play_motion("Hover")
    shift=.95
    if ordinary:red_thread()
func human():
    if ordinary:return false
    var foot=at-UP*.986
    var clearance=g.habitat.vertical(at,.24,1.02)
    if clearance and clearance.normal.y>.43 and clearance.position.y<=at.y+.16:
        foot=clearance.position+UP*.025
    var found=false
    for delta in [Vector3.ZERO,UP*.19,-UP*.32,UP*.51,-UP*.57,UP*.88,-UP*.81,Vector3(.37,0,0),Vector3(-.37,0,0)]:
        if g.habitat.has_room(foot+delta):
            foot+=delta
            found=true
            break
    if not found:return false
    if g.stage==4 and foot.x>0. and foot.y< -3.:
        g.acts.fallen=true
        for ob in g.acts.groups[2]:ob.visible=false
    wing.clear_trail()
    wing.visible=false
    g.actor.visible=true
    g.flying=false
    tr.stand(foot)
    tr.heading=atan2(-sin(yaw),-cos(yaw))
    tr.body.rotation.y=tr.heading
    tr.phase="air"
    tr.grace=0.
    tr.elapsed=tr.duration*.5
    tr.velocity=velocity.slide(UP)*.45
    tr.body.begin_jump()
    tr.body.jump_pose(.5)
    tr.touch.reset()
    up=false
    down=false
    return true
func tick(dt):
    tr.controls()
    var direction=tr.direction()
    var climb=float(up or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_E))
    var dive=float(down or Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_SHIFT))
    if Input.get_connected_joypads().size():
        var joy=Input.get_connected_joypads()[0]
        if Input.is_joy_button_pressed(joy,JOY_BUTTON_A):climb=1.
        if Input.is_joy_button_pressed(joy,JOY_BUTTON_B):dive=1.
    var desired=direction*5.96+UP*((climb-dive)*4.07)
    velocity=velocity.lerp(desired,1.-exp(-dt*7.4))
    var old=at
    motor.position=at
    motor.velocity=velocity
    motor.move_and_slide()
    at=motor.position
    at.y=clampf(at.y,g.habitat.water(at)+.57,24.7)
    if g.approach and g.approach.courtyard:
        at.x=clampf(at.x,g.approach.data.start.x-6.,g.approach.data.gate.x+.22)
        if at.x>g.approach.data.gate.x-1.:at.y=minf(at.y,g.approach.data.gate.y+6.)
    else:at.x=clampf(at.x,-17.,destination.x+19.)
    at.z=clampf(at.z,-31.,31.)
    if g.stage==4 and not g.acts.fallen and at.x>7.1:
        # Flight opens the same physical passage to the lower valley, without moving the player.
        g.acts.fallen=true
        for ob in g.acts.groups[2]:ob.visible=false
    if direction.length_squared()>.001:yaw=lerp_angle(yaw,atan2(-direction.x,-direction.z),1.-exp(-dt*8.))
    var h=direction.dot(g.sight.forward().cross(UP))
    var roll=clampf((desired-velocity).dot(Vector3(cos(yaw),0,-sin(yaw)))*-.13-h*.18,-.55,.55)
    var rise=clampf((at.y-old.y)/dt,-5.,5.)
    beat+=dt
    wing.rotation.y=yaw
    wing.rotation.x=lerp_angle(wing.rotation.x,.14+rise*.088,1.-exp(-dt*6.7))
    wing.rotation.z=lerp_angle(wing.rotation.z,roll,1.-exp(-dt*7.3))
    wing.position=at+UP*(.056*sin(beat*3.55)+.024*sin(beat*6.13))
    tr.location=at-UP*1.08
    tr.body.position=tr.location
    g.habitat.motor.position=tr.location
    if absf(rise)<.5 and velocity.length()>4.5:glide+=dt
    else:glide=0.
    wing.play_motion("Hover" if velocity.length()<.17 else ("Glide" if glide>.84 and fposmod(glide,3.2)<1.83 else "Fly"))
    wing.step(dt)
    ribbon_tick-=dt
    if ordinary and ribbon_tick<=0.:
        ribbon_tick=1./60. if g.quality>=2 else 1./30.
        red_thread()
func guide(x):
    if g.approach and g.approach.courtyard:
        return g.approach.point(x)+UP*1.35
    var p=g.acts.road(x)
    if g.stage==3 and x>8.:
        p.y=maxf(p.y,lerpf(.52,5.54,smoothstep(8.17,11.24,x)))
    if g.stage==4:
        p.y=lerpf(.48,-8.1,smoothstep(7.7,10.18,x)) if x<12.38 else p.y
    for pad in targets:
        var u=1.-smoothstep(1.45,3.43,absf(pad.top.x-x))
        p.y=lerpf(p.y,pad.top.y,u)
    if g.stage==1 and x>46.4:
        var mix_d=smoothstep(46.45,destination.x,x)
        p=Vector3(x,2.12,lerpf(2.23,destination.z,mix_d))
    var u=smoothstep(destination.x-4.,destination.x,x)
    return Vector3(x,p.y+1.38,p.z).lerp(destination+UP*1.04,u)
func red_thread():
    path.clear_surfaces()
    var goal=(g.approach.data.gate if g.approach and g.approach.courtyard else destination)+UP
    var d=at.distance_to(goal)
    if d<1.3:return
    var n=clampi(ceili(d*2.55),26,156)
    var points=PackedVector3Array()
    var fwd=Vector3(-sin(yaw),0,-cos(yaw))
    var start=wing.position+fwd*.25
    # 靠近蝶翼取密集样点，远端保留路线的走势。与终点同一横坐标时也能折返。
    for j in n+1:
        var f=float(j)/n
        var u=f*(.356+.644*sqrt(f))
        var x=lerpf(at.x,goal.x,u)
        var p=start.lerp(goal,u).lerp(guide(x),smoothstep(.0,5.1,u*d)*smoothstep(.0,5.3,(1.-u)*d))
        var swell=smoothstep(.07,1.41,u*d)*smoothstep(.0,1.12,(1.-u)*d)
        p+=Vector3(.026*sin(x),.103*sin(1.17*x-2.58*beat),.162*sin(.8*x-1.79*beat))*swell
        points.append(p)
    # 将台阶与两段桥相接处的锐角变成软弯，保留两端的实际世界位置。
    for iteration in 4:
        var last=points[0]
        for j in range(1,n):
            var cur=points[j]
            points[j]=cur*.5+(last+points[j+1])*.25
            last=cur
    path.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,route_material)
    var prev=PackedVector3Array()
    var tint=PackedColorArray()
    var normal=UP
    var distance=.0
    # 截面沿曲线平行传输。相邻截面用退化三角形衔接，避免段与段之间留缝。
    var sides=7
    for j in n+1:
        if j:distance+=points[j].distance_to(points[j-1])
        var tangent=points[mini(j+1,n)]-points[maxi(j-1,0)]
        if tangent.length_squared()<.000001:tangent=fwd
        tangent=tangent.normalized()
        if absf(normal.dot(tangent))>.993:
            normal=Vector3.FORWARD if absf(tangent.z)<.93 else Vector3.RIGHT
        var r=tangent.cross(normal).normalized()
        normal=r.cross(tangent).normalized()
        var size=.0147+smoothstep(0.,19.,distance)*.019
        var ring=PackedVector3Array()
        var colors=PackedColorArray()
        var flux=pow(maxf(.0,cos(distance*1.13-beat*5.1)),10.)
        for k in sides:
            var theta=k*TAU/sides
            var outward=r*cos(theta)+normal*sin(theta)
            ring.append(points[j]+outward*size*(1.+.216*flux))
            var pearl=pow(.5+.5*cos(theta+.79),3.)
            colors.append(Color(.71+.28*pearl,.007+.023*pearl+.126*flux,.021+.027*pearl+.062*flux))
        if j>0:
            if j>1:
                path.surface_add_vertex(prev[0])
                path.surface_add_vertex(prev[0])
            for k in sides+1:
                var m=k%sides
                path.surface_set_color(tint[m])
                path.surface_add_vertex(prev[m])
                path.surface_set_color(colors[m])
                path.surface_add_vertex(ring[m])
        prev=ring
        tint=colors
    path.surface_end()
