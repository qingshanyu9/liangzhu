extends RefCounted
## 场景内唯一的金球。用视线切平面拖动，滚轮或双指捏合改变深度。
const UP=Vector3.UP
const BODY=preload("res://orb/gold.glb")
const SURFACE=preload("res://orb/GoldSurface.gd")
const R=.674
var radius=R
var g
var ui
var user
var audio
var tr
var target
var body:StaticBody3D
var item
var visible=false
var position=Vector3.ZERO
var selected=false
var mobile=false
var pointer=-1
var contact=-1
var pinch_second=Vector2.ZERO
var centroid_at=Vector2.ZERO
var anchor_at=Vector2.ZERO
var dragging=false
var initial=Vector2.ZERO
var press=Vector2.ZERO
var gap=0.
var original_dist=0.
var depth=.0
var touched=false
var stranded=false
var hold=.0
var manual=false
var moved=false
var close_enough=false
var grabbing=false
var placed=false
var far_guide
var last_screen=Vector2.ZERO
var showed=false
var screen_offset=Vector2.ZERO
var previewing=false
var start_hold=0
func init(scene,archive,hud,sound,terraces,touch):
    g=scene
    mobile=touch
    tr=g.traveller
    user=archive
    ui=hud
    audio=sound
    target=terraces
    body=StaticBody3D.new()
    body.name="LotusCenser"
    body.set_meta("track",-1)
    body.set_meta("surface","Gold")
    body.collision_mask=0
    body.collision_layer=0
    body.visible=false
    g.root.add_child(body)
    item=BODY.instantiate()
    item.scale=Vector3.ONE*R
    item.rotation.y=-.38
    SURFACE.install(item)
    body.add_child(item)
    # The uppermost rosette is walkable; bevelled rest of shell slides like the curved casting.
    var hull=ConvexPolygonShape3D.new()
    var pts=PackedVector3Array()
    for tier in [[-1.,.04],[-.85,.537],[-.52,.853],[.0,1.],[.48,.879],[.79,.66],[.94,.585]]:
        for i in 24:
            var a=i*TAU/24.
            pts.append(Vector3(tier[1]*cos(a),tier[0],tier[1]*sin(a))*R)
    hull.margin=.004
    hull.points=pts
    var c=CollisionShape3D.new()
    c.shape=hull
    body.add_child(c)
    var lamp=OmniLight3D.new()
    lamp.light_color=Color("ffbf54")
    lamp.light_energy=.41
    lamp.omni_range=2.37
    lamp.omni_attenuation=1.58
    lamp.position=UP*.63
    body.add_child(lamp)
    if user.state.ball_chapter==g.stage:
        set_pos(user.ball_pos())
        stranded=true
        moved=true
        place()
func set_pos(p):
    if not p.is_finite():return
    position=p
    body.position=position
    body.visible=true
    visible=true
func projected():
    var cam=g.cam
    var screen=cam.get_viewport().get_visible_rect().size
    if cam.is_position_behind(position):
        var local=cam.to_local(position)
        return Vector2(48. if local.x<=0. else screen.x-48.,screen.y*.52)
    var p=cam.unproject_position(position)
    if Rect2(Vector2.ZERO,screen).has_point(p):return p
    return p.clamp(Vector2(55.,72.),screen-Vector2(55.,69.))
func size_px():
    if g.cam.is_position_behind(position):return 25.
    var d=g.cam.unproject_position(position+g.cam.global_basis.x*R).distance_to(g.cam.unproject_position(position))
    return clampf(d,21.,244.)
func hit_test(p):
    if not visible:return false
    if p.distance_to(projected())<maxf(size_px()+10.,44. if mobile else 24.):return true
    return false
func active_chapter():
    return user.state.ball_chapter==g.stage
func activate():
    if user.state.ball_chapter!=0:return
    var fwd=g.sight.forward()
    var side=fwd.cross(UP)
    var candidate=tr.location+fwd*2.1+side*1.49+UP*.84
    if target.nearby():
        candidate=target.focus_seat()+side*1.30+UP*.60
    set_pos(candidate)
    audio.sound("metal",-6.)
    select(true)
    previewing=true
    placed=false
    body.collision_layer=0
    moved=false
    user.park(g.stage,position)
    show_target()
func select(enabled):
    selected=enabled and visible
    if not selected:
        ui.target_ball(Vector2.ZERO,false)
    else:
        depth=maxf(.95,-g.cam.to_local(position).z)
        g.sight.drag=false
        show_target()
func place():
    if not visible:return
    previewing=false
    placed=true
    body.collision_layer=1
    body.constant_linear_velocity=Vector3.ZERO
    body.constant_angular_velocity=Vector3.ZERO
func stop(deselect):
    if dragging or previewing:commit()
    pointer=-1
    contact=-1
    hold=0.
    if deselect:select(false)
func commit():
    if not visible:return
    dragging=false
    previewing=false
    pointer=-1
    contact=-1
    place()
    user.park(g.stage,position)
    if moved:audio.sound("rest",-11.)
func recover():
    if not visible:return
    audio.sound("metal",-9.,.12)
    select(false)
    pointer=-1
    contact=-1
    dragging=false
    previewing=false
    stranded=false
    visible=false
    placed=false
    manual=false
    body.collision_layer=0
    body.visible=false
    user.park(0,Vector3.ZERO)
func selected_drag():
    return dragging
func draw_to(p,depth_only=false):
    var cam=g.cam
    var proposed=cam.project_position(p,depth)
    close_enough=false
    var seat=target.focus_seat()
    if target.nearby() and not depth_only and not cam.is_position_behind(seat):
        var on_screen=cam.unproject_position(seat)
        var soft=(62. if g.stage<=3 else 31.)*(1.24 if mobile else 1.)
        if on_screen.distance_to(p)<soft:
            proposed=seat
            close_enough=true
    if proposed.is_finite():
        body.collision_layer=0
        set_pos(proposed)
        moved=true
        stranded=false
func start_pointer(pos,id):
    if not visible:return false
    if pointer!=-1 and id>=0 and id!=pointer:
        if contact!=-1:return true
        contact=id
        pinch_second=pos
        centroid_at=(press+pos)*.5
        anchor_at=projected()
        original_dist=maxf(18.,pos.distance_to(press))
        depth=maxf(.95,-g.cam.to_local(position).z)
        gap=depth
        dragging=true
        return true
    if hit_test(pos):
        select(true)
        initial=pos
        press=pos
        screen_offset=projected()-pos
        pointer=id
        return true
    if selected:
        stop(true)
        return true
    return false
func move_pointer(pos,id):
    if not selected or pointer==-1:return false
    if contact!=-1 and (id==contact or id==pointer):
        if id==contact:pinch_second=pos
        else:press=pos
        depth=maxf(.95,gap*original_dist/maxf(18.,pinch_second.distance_to(press)))
        dragging=true
        draw_to(anchor_at+(press+pinch_second)*.5-centroid_at,true)
        return true
    if pointer!=id:return false
    press=pos
    if not dragging and pos.distance_to(initial)<4.:return true
    dragging=true
    draw_to(pos+screen_offset)
    return true
func release_pointer(id):
    if id==-1:return false
    if contact!=-1 and (id==pointer or id==contact):
        if id==pointer:
            pointer=contact
            press=pinch_second
        contact=-1
        initial=press
        screen_offset=projected()-press
        return true
    if id!=pointer:return false
    pointer=-1
    if dragging:
        commit()
        select(false)
    return true
func motion(e):
    if not visible:return false
    if e is InputEventMouseMotion and pointer==-2:
        return move_pointer(e.position,-2)
    if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed and pointer==-2:
        return release_pointer(-2)
    if e is InputEventScreenDrag and pointer>=0:
        return move_pointer(e.position,e.index)
    if e is InputEventScreenTouch and not e.pressed and pointer>=0:
        return release_pointer(e.index)
    return false
func input(e):
    if not visible:return false
    if e is InputEventMouseButton and e.pressed:
        if e.button_index==MOUSE_BUTTON_LEFT:return start_pointer(e.position,-2)
        if selected and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            var sign_d=-1. if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.
            depth=maxf(.95,depth*exp(.055*e.factor*sign_d))
            draw_to(projected(),true)
            if not dragging:commit()
            return true
    if e is InputEventScreenTouch and e.pressed:return start_pointer(e.position,e.index)
    return false
func show_target():
    if selected and visible:ui.target_ball(projected(),true,size_px())
func can_find():
    if not visible:return false
    var p=projected()
    if g.cam.is_position_behind(position) or g.cam.unproject_position(position).distance_to(p)>29.:return true
    if position.distance_to(tr.location)>7.:return true
    var hit=g.habitat.trace(g.cam.global_position,position)
    return not hit.is_empty() and hit.collider!=body
func find_here():
    if not visible:return
    select(true)
    audio.sound("rest",-13.)
    manual=true
func update(_dt):
    if visible and selected:show_target()
