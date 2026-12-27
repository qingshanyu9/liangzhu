extends CharacterBody3D
## Optional X/Y platform controller. The hand, cords and clothing are visual only.
## Disable keyboard_input and call drive() for a touch joystick or an external controller.
signal took_off
signal touched_down
enum Phase { GROUND, LOAD, AIR, LAND }
@export var keyboard_input:=true
@export var facing_right:=true
@export_range(.25,3.,.05) var jump_height:=1.1
@export_range(.32,1.50,.01) var flight_seconds:=.65
@onready var visual:Node3D=$ZhuYingtai
@onready var animator:AnimationPlayer=$ZhuYingtai/Model/AnimationPlayer
var _phase:=Phase.GROUND
var _elapsed:=0.
var _queue:=0.
var _axis:=0.
var _boost:=false
var _direction:=1.

func _ready()->void:
    _direction=1. if facing_right else -1.
    visual.rotation.y=_direction*PI*.5
    visual.live_hair(true,true)
    animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func drive(axis:float,accelerate:=false,jump_pressed:=false)->void:
    _axis=clampf(axis,-1.,1.)
    _boost=accelerate and not visual.PUPPET
    if jump_pressed:_queue=.15

func _physics_process(dt:float)->void:
    if keyboard_input:
        var keys:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
        drive(Input.get_axis("ui_left","ui_right")+keys,Input.is_key_pressed(KEY_SHIFT),Input.is_action_just_pressed("ui_accept"))
    var base:float=visual.WALK_SPEED if visual.PUPPET else (visual.SPRINT_SPEED if _boost else visual.RUN_SPEED)
    var accel:=3.38 if visual.PUPPET else (10. if _phase==Phase.AIR else 27.)
    velocity.x=move_toward(velocity.x,_axis*base,dt*accel)
    velocity.z=0.
    if absf(velocity.x)>.04:_direction=signf(velocity.x)
    visual.rotation.y=visual.facing_angle(visual.rotation.y,_direction*PI*.5,dt)
    if _queue>0. and is_on_floor() and _phase==Phase.GROUND:
        _queue=0.
        _phase=Phase.LOAD
        _elapsed=0.
        visual.begin_jump()
    _queue=maxf(0.,_queue-dt)
    var gravity:=8.*jump_height/(flight_seconds*flight_seconds)
    if _phase==Phase.AIR:
        velocity.y-=gravity*dt
    else:
        velocity.y=-.12
    move_and_slide()
    if is_on_floor() and _phase==Phase.AIR:
        _phase=Phase.LAND
        _elapsed=0.
        visual.land()
        touched_down.emit()
    elif not is_on_floor() and _phase!=Phase.AIR:
        # A step off a ledge begins directly in the descending phase.
        _phase=Phase.AIR
        _elapsed=flight_seconds*.5
    match _phase:
        Phase.GROUND:
            visual.locomotion(velocity.x,absf(velocity.x)>3.5)
            animator.advance(dt)
        Phase.LOAD:
            _elapsed+=dt
            animator.advance(dt)
            visual.adjust_takeoff(_elapsed)
            if _elapsed>=visual.TAKEOFF-.00001:
                _phase=Phase.AIR
                _elapsed=0.
                # Half-step correction for semi-implicit Euler integration.
                velocity.y=4.*jump_height/flight_seconds+.5*gravity*dt
                took_off.emit()
        Phase.AIR:
            _elapsed+=dt
            if is_on_ceiling():_elapsed=maxf(_elapsed,flight_seconds*.50)
            visual.jump_pose(_elapsed/flight_seconds)
        Phase.LAND:
            _elapsed+=dt
            animator.advance(dt)
            if _elapsed>=(.1 if absf(velocity.x)>.05 else .188):
                _phase=Phase.GROUND
