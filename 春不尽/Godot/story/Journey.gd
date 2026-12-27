extends Node
## 关内输入的唯一宿主。固定物理步推进世界，镜头在渲染帧跟随。
signal notice(text:String,span:float)
signal changed()
const Terraces=preload("res://story/Terraces.gd")
const Incense=preload("res://story/Incense.gd")
const Letters=preload("res://story/Letters.gd")
const Wings=preload("res://story/Wings.gd")
const Finale=preload("res://story/Finale.gd")
var g
var tr
var user
var ui
var audio
var mobile=false
var pads
var orb
var mail
var wings
var ending
var finished=false
var ready_to_walk=false
var stopped=true
var t=.0
var spawn=Vector3.ZERO
var tip_time=.0
var last_use=false
var touched_gold=false
var hold_id=-1
var finger_time=0.
var hold_point=Vector2.ZERO
var touch_camera=-1
var intro_time=.0
var last_motion=.0
var reset_at=-10.
var jump_taught=false
var settings_drawn=false
var phase_before=""
var consumed=false
var reminder=.0
var was_dragging=false
var prior_actor_mode=Node.PROCESS_MODE_INHERIT
func freeze_hair(state):
    if state==was_dragging:return
    if state:
        prior_actor_mode=g.actor.process_mode
        g.actor.process_mode=Node.PROCESS_MODE_DISABLED
    else:g.actor.process_mode=prior_actor_mode
    was_dragging=state

func setup(game,archive,hud,sound,touch):
    g=game
    tr=g.traveller
    mobile=touch
    ui=hud
    user=archive
    audio=sound
    pads=Terraces.new()
    pads.init(g)
    ending=Finale.new()
    ending.init(g,audio)
    g.approach=preload("res://story/OuterWalk.gd").new()
    g.approach.build(g)
    pads.last_safe=tr.location
    pads.gate_safe=tr.location
    pads.last_stable=tr.location
    orb=Incense.new()
    orb.init(g,user,ui,audio,pads,mobile)
    mail=Letters.new()
    mail.init(g,user,pads)
    wings=Wings.new()
    wings.init(g,ending.destination,user.state.ordinary,pads)
    g.event.connect(evt)
    spawn=tr.location
    ready_to_walk=true
    g.frame(1./60.)

func activate():
    stopped=false
    if g.flying:
        notice.emit("用摇杆飞行，按右侧双翼升降" if mobile else "W A S D 飞行　空格上升　按住 Shift 下降",5.2)
    elif orb.visible:
        notice.emit("金球留在了这里，长按空白处可定位" if mobile else "金球留在了这里，按 F 可定位",4.4)
    elif user.state.ball_chapter!=0:
        var control="用系统返回打开设置" if mobile else "按 Esc 打开设置"
        notice.emit("金球留在第%s章　%s，退出关卡后可回去取"%[chapter_name(),control],5.8)
    elif g.stage==4:
        notice.emit("轻触锁住的蝴蝶，可以化蝶",4.2)
    elif g.stage==3:notice.emit("提线牵身，只能缓行与跳跃",3.25)
    elif g.stage==2 and not user.state.done:notice.emit("沿岸寻信，登舟渡水",2.9)

func chapter_name():
    return ["","一","二","三","四","五"][user.state.ball_chapter]
func swim_return():
    return tr.phase=="swim" and tr.swim_time>2.2 and tr.grips.target_hint.is_empty() and g.stage<=2
func can_use():
    return not g.flying and ((g.approach and g.approach.can_go_back()) or g.acts.hint or g.acts.on_arrival() or not tr.grips.target_hint.is_empty() or tr.phase=="swim")
func release_keys():
    if not ready_to_walk:return
    g.sight.drag=false
    tr.stick=Vector2.ZERO
    tr.axis=Vector2.ZERO
    tr.jumping=false
    tr.interaction=false
    tr.held_run=false
    tr.queue=0.
    touch_camera=-1
    hold_id=-1
    wings.up=false
    wings.down=false
    if orb.selected_drag() or orb.pointer!=-1:orb.stop(false)
    freeze_hair(false)
func halt():
    if stopped or not ready_to_walk:return
    stopped=true
    release_keys()
    orb.stop(true)
func resume():
    stopped=false
func dispose():
    if not ready_to_walk:return
    halt()
    if g.event.is_connected(evt):g.event.disconnect(evt)
    ready_to_walk=false
    pads=null
    orb=null
    mail=null
    wings=null
    ending=null
func deselect_ball():
    if not orb.visible or not orb.selected:return false
    orb.stop(true)
    return true
func evt(what,idx):
    match what:
        "launch":
            jump_taught=true
            pads.launch(orb)
            audio.sound("jump",-9.)
        "land":
            audio.step(g,-7.)
        "water","ride","surface":audio.sound("surface",-7.)
        "mantle","grip_tree","grip_ladder":audio.sound("jump",-12.)
        "weave":audio.sound("board1",-5.)
        "dive":audio.sound("jump",-4.)
        "cross":
            audio.sound("rest",-8.)
            touched_gold=true
            if g.stage==1 and user.state.tutorial<5 and user.state.picked[0].size()==2 and jump_taught:
                user.set_tutorial(4)
        "reset":
            reset_at=t
            if idx>=0 and not g.flying:tr.stand(pads.last_safe)

func can_toggle():
    return user.state.hidden and not user.state.ordinary and user.state.tutorial>=5
func command(what,v):
    if not ready_to_walk or stopped:return
    match what:
        "activate_ball":
            if user.state.ball_chapter==0:
                orb.activate()
                changed.emit()
        "return_ball":
            if orb.visible:
                orb.recover()
                if g.stage==1 and user.state.tutorial==4 and user.state.picked[0].size()==2:
                    user.set_tutorial(5)
                    notice.emit("再遇断阶，也要记得收回金球",3.0)
                changed.emit()
        "toggle_form":
            if not can_toggle() or orb.selected_drag():return
            orb.stop(true)
            release_keys()
            if g.flying:
                if not wings.human():
                    notice.emit("这里太窄了，飞到空旷处试试",2.3)
                    return
            else:
                wings.spread()
                if not settings_drawn:
                    notice.emit("用摇杆飞行，按右侧双翼升降" if mobile else "空格上升　Shift 下降　再次点击蝴蝶可还原",3.5)
                    settings_drawn=true
            audio.sound("wings",-7.)
            changed.emit()
        "move":tr.stick=v
        "look":
            if not orb.selected_drag() and orb.pointer==-1:
                g.sight.turn(v.x*.0037,v.y*.0027)
        "jump":
            if v and not g.flying and not orb.selected_drag():tr.jumping=true
        "use":
            if v and not g.flying and not orb.selected_drag():
                if g.approach.can_go_back():g.approach.start_cross(true)
                elif swim_return():pads.reset_safe()
                else:tr.engage()
        "run":tr.held_run=v
        "ascend":wings.up=v
        "descend":wings.down=v

func emulated(e):
    return e is InputEventMouse and e.device==InputEvent.DEVICE_ID_EMULATION
func pointer_motion(e):
    if stopped or emulated(e):return false
    if orb.motion(e):return true
    if e is InputEventMouseButton and not e.pressed and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:
        g.sight.drag=false
    if e is InputEventScreenDrag and e.index==touch_camera:
        if e.position.distance_to(hold_point)>9.:hold_id=-1
        if not orb.selected_drag():g.sight.turn(e.relative.x*.0037,e.relative.y*.0029)
        return true
    if e is InputEventScreenTouch and not e.pressed and e.index==touch_camera:
        touch_camera=-1
        hold_id=-1
        return true
    return false
func input(e):
    if stopped or emulated(e):return false
    if orb.input(e):return true
    if orb.selected_drag():return true
    if e is InputEventScreenTouch and e.pressed and mobile and orb.visible:
        hold_point=e.position
        touch_camera=e.index
        hold_id=e.index
        finger_time=0.
        return true
    if e is InputEventKey and e.pressed and not e.echo:
        match e.physical_keycode if e.physical_keycode else e.keycode:
            KEY_SPACE:
                command("jump",true)
                return true
            KEY_E:
                command("use",true)
                return true
            KEY_F:
                if orb.visible:orb.find_here()
                return true
    if e is InputEventJoypadButton and e.pressed:
        if e.button_index==JOY_BUTTON_A:command("jump",true)
        if e.button_index==JOY_BUTTON_X:command("use",true)
    g.sight.input(e)
    return false
func lesson():
    if g.stage!=1 or user.state.tutorial>=5:return
    var s=user.state
    if s.tutorial==0 and spawn.distance_to(tr.location)>.86:user.set_tutorial(1)
    if s.tutorial<=1 and s.picked[0].size()>0:user.set_tutorial(2)
    if s.tutorial<=2 and s.picked[0].size()==2 and jump_taught:user.set_tutorial(3)
    if s.tutorial==3 and touched_gold and orb.visible and tr.backed() and not pads.on_ball:user.set_tutorial(4)
func tick(dt):
    if stopped or not ready_to_walk:return
    if g.approach.fade_step(dt,self):return
    if tr.interaction and g.approach.can_go_back():
        tr.interaction=false
        g.approach.start_cross(true)
        return
    if hold_id!=-1:
        finger_time+=dt
        if finger_time>.68:
            if orb.visible:orb.find_here()
            hold_id=-1
    orb.update(dt)
    if orb.selected_drag():
        freeze_hair(true)
        tr.jumping=false
        tr.queue=0.
        return
    if was_dragging:
        freeze_hair(false)
        tr.velocity=tr.velocity.project(Vector3.UP)
        tr.step_time=0.
    t+=dt
    var where=tr.location
    if g.flying:wings.tick(dt)
    g.tick(dt)
    pads.tick(dt)
    g.approach.tick(dt,self)
    if g.stage==1 and g.approach.courtyard and user.state.tutorial<5:
        if pads.on_ball:touched_gold=true
        if touched_gold and tr.backed() and not pads.on_ball and user.state.picked[0].size()==2 and user.state.tutorial==3:
            user.set_tutorial(4)
    if where.distance_to(tr.location)>.012:last_motion=t
    if mail.tick(dt,not g.flying)>0:
        audio.sound("paper",-6.)
        changed.emit()
    lesson()
    pads.lesson_active=false
    if g.stage==1 and g.approach.courtyard and user.state.tutorial==3 and not pads.on_ball:
        var tgt=g.approach.data.main[7]
        var prior=g.approach.data.main[6]
        var gap_center=(tgt.a+prior.b)*.5
        # 先在教学断口摆一次，错过时在附近的平地上也能练习。
        if tr.location.x>gap_center.x-4. and tr.location.x<gap_center.x-.36:
            pads.lesson_active=true
            pads.lesson_seat=gap_center+Vector3.UP*.12
        elif tr.backed() and tr.location.x<prior.a.x and not touched_gold:
            pads.lesson_active=true
            pads.lesson_seat=g.approach.point(minf(tr.location.x+2.42,prior.b.x))+Vector3.UP*.12
    pads.update_guide(not orb.visible or orb.selected or orb.position.distance_to(pads.focus_seat())>1.)
    audio.walking(g,dt)
    var usable=can_use()
    if last_use!=usable:
        last_use=usable
        changed.emit()
    if (pads.passed==2 or g.flying) and (g.stage!=1 or user.state.tutorial>=5) and ending.reached():
        finished=true

func present(dt):
    if orb.selected_drag():return
    g.frame(dt)
    if orb.selected:orb.show_target()
func hint():
    if orb.selected_drag():
        return "松手放下金球　双指调整远近" if mobile else "松开放下金球　滚轮调整远近"
    if orb.selected:
        return "拖动金球到空中，点叉收回" if mobile else "左键拖动金球　滚轮调整远近　点叉收回"
    if g.flying:return ""
    if g.approach.crossing:return ""
    if swim_return():
        return "跳跃攀岸　互动返回落脚处" if mobile else "空格攀岸　E 返回落脚处"
    var approach_hint=g.approach.hint(self)
    if not approach_hint.is_empty():return approach_hint
    if g.approach.courtyard:return ""
    var step=user.state.tutorial
    if g.stage==1 and step<5:
        if step==0:return "拨动左侧摇杆，走向前方的信" if mobile else "用 W A S D 移动，走向前方的信"
        var already=user.state.picked[0]
        if step<=2 and not already.has(0) and tr.location.x>3.86:
            return "廊下还留着一封信，回去靠近它" if tr.location.x<7.25 else "第一封信落在来时的长廊里"
        if step==1:return "靠近信封，就能收下书信"
        if step==2:
            if mail.flash>1.58 and user.state.picked[0].size()==1:return "信已收下　轻触左上角的信封可阅读"
            if not already.has(1) and tr.location.x>9.95:return "第二封信在第一座莲台前的石阶上"
            if tr.location.x<7.56 and not already.has(1):
                return "朝信封助跑，在廊边轻触跳跃键" if mobile else "对准石阶助跑，在廊边按空格跳跃"
            if not jump_taught:return "轻触右侧跳跃键" if mobile else "按空格跳跃"
            if already.size()<2:return "走近石阶上的第二封信"
        if step==4:
            if orb.visible:
                if orb.can_find():return "长按空白处定位金球，点叉收回" if mobile else "按 F 定位金球，点叉收回"
                return "点一下金球，再点虚线框上的叉收回"
            return "再次取出金球，点中后用叉收回"
    if pads.recent>0.:return "需借金球跃上莲台"
    if pads.on_ball:
        if g.stage==5:return "摇杆推到底，朝莲台起跳" if mobile else "对准莲台，按住 Shift 起跳"
        return "朝莲台再跳一次"
    if g.acts.hint:
        return "轻触互动键展开栈桥" if mobile else "按 E 展开栈桥"
    if g.acts.on_arrival():
        if g.stage==2:return "轻触互动键返航" if mobile else "按 E 返航"
        return "轻触互动键启动升降台" if mobile else "按 E 启动升降台"
    if tr.grips.help!="":
        if not mobile:return tr.grips.help
        return tr.grips.help.replace("W / S","摇杆上下").replace("E","互动").replace("空格","跳跃")
    if pads.nearby() or (g.stage==1 and step==3):
        if not orb.visible:
            if user.state.ball_chapter:
                return ("用系统返回打开设置，回第%s章收回金球" if mobile else "按 Esc 打开设置，回第%s章收回金球")%chapter_name()
            if g.stage==1 and step==3:
                return "连点三次左上角设置，取出金球" if mobile else "用鼠标右键双击左上角的设置，取出金球"
            return "连点三次设置取出金球" if mobile else "右键双击设置，借金球跃上莲台"
        if orb.can_find():return "长按空白处定位金球，点叉收回" if mobile else "按 F 定位金球，点叉收回"
        if not pads.current().is_empty() and orb.position.distance_to(pads.current().seat)>.48:
            return "拖动金球，将球心对准金色光环"
        if g.stage==5:return "摇杆推到底，助跑跳上金球" if mobile else "按住 Shift 助跑，跳上金球"
        return "朝金球跳，再从球上跃向莲台"
    if orb.visible and pads.passed>0 and orb.can_find() and t-last_motion>3.5:
        return "长按空白处定位金球" if mobile else "按 F 定位金球"
    return ""

