extends Control
## 《春不尽》游戏内界面。状态只由 sync 注入，不保管存档、物理进度或语音播放设备。
## 适配以画面中心为基准，内部布局坐标为 1600 × 720。
signal command(action: String, value: Variant)

const ButtonArt = preload("res://ui/Charm.gd")
const Front = preload("res://ui/Frontispiece.gd")
const LetterArt = preload("res://ui/Paper.gd")
const Defocus = preload("res://ui/Defocus.gdshader")
const Settings = preload("res://ui/SettingsPanel/SettingsPanel.tscn")
const Letters = preload("res://ui/Letters.gd")
const FONT = preload("res://ui/fonts/Song.res")
const BASE := Vector2(1600,720)
const CHAPTERS := [
	Rect2(218,220,94,197), Rect2(449,439,94,197), Rect2(652,88,94,197),
	Rect2(922,491,94,197), Rect2(1065,132,94,197)]
const ACTIONS := ["new","continue","settings","notice","exit"]
const DEFAULTS := {"music":0.8, "sfx":0.6, "auto":true, "brightness":0.5, "quality":2, "fog":1}
const QUALITY := ["极低","流畅","标准","极致"]
const FOG := ["关","低","高"]
const MOVE_ACTIONS := ["jump","use","run","ascend","descend"]
const FORM_ACTIONS := ["Ordinary","Free"]
var state: Dictionary = {
	"has_save":false, "letters":[], "read":[], "has_voice":[], "voice":0,
	"chapter":1, "hidden":false, "ordinary":false, "fly":false, "ball":false,
	"can_hide":false, "mobile":OS.has_feature("mobile"), "can_use":false, "stranded":false,
	"config":DEFAULTS.duplicate()
}
var screen := ""
var overlay := ""
var _stage: Control
var _view: Control
var _modal: Control
var _shade: Control
var _menu
var _buttons: Dictionary = {}
var _chapter := 0
var _unlocked := 1
var _letter := 0
var _paper
var _play
var _panel
var _prompt := ""
var _options: Array = []
var _choice := 0
var _game := false
var _ball_point := Vector2.ZERO
var _ball_radius := 44.0
var _ball_visible := false
var _selection: Control
var _hint: Control
var _hint_label: Label
var _hint_text := ""
var _fingers: Dictionary = {}
var _scene_contacts: Dictionary = {}
var _lift_forms := false
var _actions: Dictionary = {}
var _tap_timer: Timer
var _tap_count := 0
var _last_gear := -1000
var _last_butterfly := -1000
var _butterflies := 0
var _page_down := Vector2.ZERO
var _page_finger := -1
var _pending := false
var _bounds := Rect2(Vector2.ZERO, BASE)
var _canvas := Rect2(Vector2.ZERO,BASE)
var _intro: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage = _layer(self,"Stage")
	_view = _layer(_stage,"Scene")
	_modal = _layer(_stage,"Overlay")
	_shade = _layer(_stage,"Dialog")
	_tap_timer = Timer.new()
	_tap_timer.one_shot = true
	_tap_timer.wait_time = 0.355
	_tap_timer.timeout.connect(_gear_timeout)
	add_child(_tap_timer)
	_fit()
	resized.connect(_fit)
	visible = false

func _layer(parent: Control, id: String) -> Control:
	var box := Control.new()
	box.name = id
	box.size = BASE
	box.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(box)
	return box

func _fit() -> void:
	# Translate letterbox cutouts into logical bounds; the image never crops.
	if size.x < 1.0 or size.y < 1.0:
		return
	var ratio := minf(size.x / BASE.x, size.y / BASE.y)
	_stage.scale = Vector2.ONE * ratio
	_stage.position = 0.5*(size - BASE * ratio)
	_canvas = Rect2(-_stage.position/ratio,size/ratio)
	_bounds = _canvas
	for layer in [_modal,_shade]:
		var veil := layer.get_node_or_null("Veil") as ColorRect
		if veil:
			veil.position = _canvas.position
			veil.size = _canvas.size
	if OS.has_feature("mobile"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var win := Vector2(DisplayServer.window_get_size())
		if safe.has_area() and win.x > 0 and win.y > 0:
			var f := minf(win.x / BASE.x, win.y / BASE.y)
			var corner := (win-BASE*f)*0.5
			_bounds = _bounds.intersection(Rect2((safe.position-corner)/f,safe.size/f))
			if _bounds.size.x < 1200 or _bounds.size.y < 520:
				_bounds = Rect2(Vector2.ZERO,BASE)
	_layout_safe()

func _layout_safe() -> void:
	for node in _buttons.values():
		if is_instance_valid(node) and node.has_meta("nominal"):
			var r: Rect2 = node.get_meta("nominal")
			var base := r.position
			if r.get_center().x < 350:
				base.x += _bounds.position.x
			elif r.get_center().x > 1250:
				base.x -= BASE.x - _bounds.end.x
			if r.get_center().y < 120:
				base.y += _bounds.position.y
			elif r.get_center().y > 380:
				base.y -= BASE.y - _bounds.end.y
			node.position = base
	if screen == "hud" and is_instance_valid(_hint):
		_hint.position = Vector2(_bounds.get_center().x - _hint.size.x*.5,_bounds.end.y - _hint.size.y - 24)
		_position_forms()

func _position_forms() -> void:
	# Desktop icons stay aligned with the envelope. The two mobile badges sit on
	# the upper arc around the jump key, clear of both vertical flight controls.
	if not _buttons.has("Ordinary"):
		return
	var pair: bool = _buttons.Ordinary.visible and _buttons.Free.visible
	var slot := 0
	for name_ in FORM_ACTIONS:
		var button: BaseButton = _buttons[name_]
		if not button.visible:
			continue
		if state.mobile:
			button.size = Vector2(114,114)
			var x := (192.0 if slot == 0 else 70.0) if pair else 131.0
			var y := _bounds.position.y + 76 if _lift_forms and _ball_visible else _bounds.end.y - 340
			button.position = Vector2(_bounds.end.x-x,y)-button.size*.5
			button.mouse_filter = MOUSE_FILTER_IGNORE
		else:
			button.size = Vector2(72,72)
			button.position = _bounds.position + Vector2((182 if _buttons.Settings.visible else 102)+80*slot,18)
			button.mouse_filter = MOUSE_FILTER_STOP
		slot += 1

func _button(parent: Control, key: String, box: Rect2, style: String, phrase: String = "", safe: bool = false):
	var btn = ButtonArt.new()
	btn.motif = style
	btn.phrase = phrase
	btn.name = key
	btn.size = box.size
	btn.position = box.position
	if safe:
		btn.set_meta("nominal",box)
	parent.add_child(btn)
	_buttons[key] = btn
	return btn

func _emit(action: String, value: Variant = null) -> void:
	command.emit(action,value)

func _flush(layer: Control) -> void:
	for obj in layer.get_children():
		layer.remove_child(obj)
		obj.queue_free()
	if layer == _view:
		_buttons.clear()
	else:
		for key in _buttons.keys():
			if not is_instance_valid(_buttons[key]) or not _buttons[key].is_inside_tree():
				_buttons.erase(key)
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	layer.modulate = Color.WHITE

func _veil(layer: Control, opacity: float) -> void:
	layer.mouse_filter = MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	if layer == _modal and overlay == "book" and int(state.config.quality) >= 2:
		var defocus := ShaderMaterial.new()
		defocus.shader = Defocus
		defocus.set_shader_parameter("amount",0.485)
		bg.material = defocus
	else:
		bg.color = Color(0.055,0.065,0.095,opacity)
	bg.name = "Veil"
	bg.size = _canvas.size
	bg.position = _canvas.position
	bg.mouse_filter = MOUSE_FILTER_STOP
	layer.add_child(bg)

func _settle(layer: Control, span := 0.18, distance := 0.0) -> void:
	var t := layer.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	layer.modulate.a = 0.0
	t.tween_property(layer,"modulate:a",1.0,span)
	if distance != 0.0:
		var end := layer.position.y
		layer.position.y += distance
		t.tween_property(layer,"position:y",end,span)

func _reset_keys() -> void:
	_tap_timer.stop()
	_tap_count = 0
	_last_gear = -1000
	_last_butterfly = -1000
	_butterflies = 0
	_page_finger = -1
	_release_fingers()

func _close_dialog() -> void:
	_flush(_shade)
	_prompt = ""
	_options.clear()
	_choice = 0
	_pending = false

func _close_overlay() -> void:
	_reset_keys()
	_close_dialog()
	_flush(_modal)
	overlay = ""
	_panel = null
	_paper = null
	_play = null

func _screen(name_: String) -> void:
	_close_overlay()
	_flush(_view)
	_view.visible = true
	if _intro:
		_intro.kill()
	_intro = null
	_menu = null
	_hint = null
	_hint_label = null
	_selection = null
	screen = name_
	visible = not screen.is_empty()
	if screen != "hud":
		_ball_visible = false
		_hint_text = ""

func clear() -> void:
	_screen("")

func is_modal() -> bool:
	return not overlay.is_empty() or not _prompt.is_empty() or screen == "menu" or screen == "chapters"

func sync(values: Dictionary) -> void:
	for key in values:
		if key == "config":
			for k in values.config:
				state.config[k] = values.config[k]
		elif key == "letters" or key == "read" or key == "has_voice":
			var ids: Array[int] = []
			for id in values[key]:
				if int(id) > 0 and int(id) <= 27 and not ids.has(int(id)):
					ids.append(int(id))
			state[key] = ids
		else:
			state[key] = values[key]
	if not is_node_ready():
		return
	if screen == "menu":
		_menu.has_save = state.has_save
	elif screen == "hud":
		_update_hud()
	if overlay == "settings":
		_update_panel()
	elif overlay == "book":
		_sync_play()

func menu(has_save: bool) -> void:
	state.has_save = has_save
	if screen == "menu":
		_close_overlay()
		_view.visible = true
		_menu.has_save = has_save
		_menu.queue_redraw()
		return
	_screen("menu")
	_game = false
	_view.mouse_filter = MOUSE_FILTER_STOP
	_menu = Front.new()
	_view.add_child(_menu)
	_menu.enter(has_save)
	for i in range(5):
		var key: String = "Menu%d" % i
		var btn = _button(_view,key,Rect2(1060,343.5+46*i,436,46),"blank")
		btn.mouse_entered.connect(_hover_menu.bind(i))
		btn.pressed.connect(_select_menu.bind(i))
		btn.accessibility_name = ["新游戏","继续游戏","设置","公告","退出游戏"][i]

func _hover_menu(index: int) -> void:
	if screen == "menu" and overlay.is_empty() and _prompt.is_empty() and not _pending and _menu.phase > 0.45:
		_menu.choose(index)

func _step_menu(direction: int) -> void:
	var i: int = posmod(_menu.focus + direction,5)
	if not state.has_save and i == 1:
		i += direction
	_menu.choose(i)

func _select_menu(index: int) -> void:
	if screen != "menu" or _pending or not overlay.is_empty() or not _prompt.is_empty():
		return
	if index == 1 and not state.has_save:
		return
	_menu.choose(index)
	_menu.release()
	_pending = true
	_intro = _menu.create_tween()
	_intro.tween_interval(0.16)
	_intro.tween_callback(_commit_menu.bind(index))

func _commit_menu(index: int) -> void:
	_pending = false
	match index:
		0:
			if state.has_save:
				_dialog("new")
			else:
				_emit("new")
		3: _dialog("notice")
		4: _dialog("exit")
		_: _emit(ACTIONS[index])

func chapters(max_unlocked: int) -> void:
	_screen("chapters")
	_game = false
	_unlocked = clampi(max_unlocked,1,5)
	_chapter = _unlocked-1
	_view.mouse_filter = MOUSE_FILTER_STOP
	var art := TextureRect.new()
	art.name = "ChapterGarden"
	art.texture = load("res://ui/chapters/%d.png" % _unlocked)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.size = BASE
	art.mouse_filter = MOUSE_FILTER_IGNORE
	_view.add_child(art)
	for i in range(5):
		var btn = _button(_view,"Route%d"%i,CHAPTERS[i].grow(12.0),"route")
		btn.accessibility_name = ["海棠酣","烟柳渡","月迟迟","锦盈庭","蝶弄影"][i]
		if i < _unlocked:
			btn.mouse_entered.connect(_mark_chapter.bind(i))
			btn.pressed.connect(_chapter_pick.bind(i))
		else:
			btn.disabled = true
			btn.mouse_default_cursor_shape = CURSOR_ARROW
	_mark_chapter(_chapter)
	var exit = _button(_view,"ReturnHome",Rect2(22,15,74,74),"home","",true)
	exit.accessibility_name = "退出选关"
	exit.pressed.connect(_emit.bind("home"))
	_layout_safe()
	_settle(_view,0.34)

func _mark_chapter(index: int) -> void:
	if screen != "chapters" or index >= _unlocked or index < 0:
		return
	_chapter = index
	for i in range(5):
		_buttons["Route%d"%i].forced = i == index

func _chapter_pick(index: int) -> void:
	if screen == "chapters" and index >= 0 and index < _unlocked and not _pending:
		_pending = true
		_emit("chapter",index+1)
		# Input during a host transition can be ignored. Never leave the selector locked.
		if screen == "chapters":
			var unlock := _view.create_tween()
			unlock.tween_interval(0.55)
			unlock.tween_callback(_resume_chapters)


func _resume_chapters() -> void:
	if screen == "chapters":
		_pending = false

func hud() -> void:
	if screen == "hud":
		_close_overlay()
		_view.visible = true
		_update_hud()
		return
	_screen("hud")
	_game = true
	_selection = _layer(_view,"Selection")
	_selection.draw.connect(_draw_selection)
	var mail = _button(_view,"Letters",Rect2(22,18,72,72),"letter","",true)
	mail.accessibility_name = "书信"
	mail.pressed.connect(_emit.bind("letters"))
	var gear = _button(_view,"Settings",Rect2(102,18,72,72),"settings","",true)
	gear.accessibility_name = "设置"
	gear.gui_input.connect(_gear_input)
	gear.pressed.connect(_gear_pressed)
	var binding = _button(_view,"Ordinary",Rect2(182,18,72,72),"binding","化蝶")
	binding.accessibility_name = "化蝶"
	binding.pressed.connect(_dialog.bind("ordinary"))
	var free = _button(_view,"Free",Rect2(262,18,72,72),"transform","化蝶")
	free.accessibility_name = "化蝶"
	free.pressed.connect(_emit.bind("toggle_form"))
	var close = _button(_view,"ReturnBall",Rect2(0,0,57,57),"return_ball")
	close.accessibility_name = "还原设置"
	close.pressed.connect(_emit.bind("return_ball"))
	_button(_view,"move",Rect2(39,404,286,286),"joystick","移动",true)
	_button(_view,"jump",Rect2(1370,479,192,192),"jump","跳跃",true)
	_button(_view,"use",Rect2(1223,537,114,114),"touch","互动",true)
	_button(_view,"run",Rect2(1262,396,120,120),"run","疾行",true)
	_button(_view,"ascend",Rect2(1405,444,128,128),"ascend","上升",true)
	_button(_view,"descend",Rect2(1405,574,128,128),"descend","下降",true)
	for key in MOVE_ACTIONS + ["move"]:
		_buttons[key].mouse_filter = MOUSE_FILTER_IGNORE
		_buttons[key].accessibility_name = _buttons[key].phrase
	_hint = _layer(_view,"Hint")
	_hint.size = Vector2(800,60)
	_hint.draw.connect(_draw_hint)
	_hint_label = _label(_hint,"",21,Color("fff6dd"))
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_color_override("font_shadow_color", Color("171425"))
	_hint_label.add_theme_constant_override("shadow_offset_y",1)
	_hint_label.add_theme_constant_override("shadow_outline_size",2)
	_layout_safe()
	hint(_hint_text)
	_update_hud()

func _label(parent: Control, txt: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text = txt
	parent.add_child(label)
	return label

func _update_hud() -> void:
	var unread := false
	for id in state.letters:
		if not state.read.has(id):
			unread = true
			break
	_buttons.Letters.mark = unread
	_buttons.Settings.visible = not state.ball
	_buttons.Ordinary.visible = int(state.chapter)==4 and not state.ordinary
	_buttons.Free.visible = state.hidden and not state.ordinary
	var title := "还身" if state.fly else "化蝶"
	if _buttons.Free.phrase != title:
		_buttons.Free.accessibility_name = title
		_buttons.Free.phrase = title
		_buttons.Free.queue_redraw()
	if not state.ball:
		_ball_visible = false
		_scene_contacts.clear()
	if not _ball_visible:
		_lift_forms = false
	_position_forms()
	_contact_priority()
	var active: bool = state.mobile and not _ball_visible
	_buttons.move.visible = active
	_buttons.jump.visible = active and not state.fly
	_buttons.use.visible = active and not state.fly and state.can_use
	_buttons.run.visible = active and not state.fly and int(state.chapter) in [1,2,5]
	_buttons.ascend.visible = active and state.fly
	_buttons.descend.visible = active and state.fly
	_buttons.ReturnBall.visible = _ball_visible
	_selection.visible = _ball_visible
	for id in _fingers.keys():
		var key: String = _fingers[id]
		if key == "look" and _ball_visible:
			_fingers.erase(id)
		elif _buttons.has(key) and not _buttons[key].visible:
			_release_finger(id)

func _gear_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not state.ball:
		var now := Time.get_ticks_msec()
		if event.double_click or now - _last_gear <= 420:
			_last_gear = -1000
			_tap_timer.stop()
			_tap_count = 0
			_emit("activate_ball")
		else:
			_last_gear = now
		accept_event()

func _gear_pressed() -> void:
	if state.ball or is_modal():
		return
	if not state.mobile:
		_emit("settings")
		return
	_tap_count += 1
	if _tap_count >= 3:
		_tap_count = 0
		_tap_timer.stop()
		_emit("activate_ball")
	else:
		_tap_timer.start()

func _gear_timeout() -> void:
	_tap_count = 0
	if screen == "hud" and not is_modal() and not state.ball:
		_emit("settings")

func _contact_priority() -> void:
	# While manipulating the censer, the second finger belongs to the world even
	# when it crosses the envelope or the return mark. Both remain visible.
	if not _buttons.has("ReturnBall"):
		return
	var grip: bool = state.mobile and _ball_visible and not _scene_contacts.is_empty()
	for key in ["Letters","ReturnBall"]:
		_buttons[key].mouse_filter = MOUSE_FILTER_IGNORE if grip else MOUSE_FILTER_STOP

func _protect_orb() -> void:
	# Avoid covering the selected censer. Require clear improvement before
	# moving a pair, so a large, close sphere cannot cause alternating anchors.
	if not state.mobile:
		return
	var clear_here := INF
	var clear_there := INF
	for key in FORM_ACTIONS:
		var button: BaseButton = _buttons[key]
		if not button.visible:
			continue
		var center := button.get_rect().get_center()
		clear_here = minf(clear_here,center.distance_to(_ball_point))
		center.y = _bounds.end.y - 340 if _lift_forms else _bounds.position.y + 76
		clear_there = minf(clear_there,center.distance_to(_ball_point))
	if clear_here < 58.0+minf(120.,_ball_radius) and clear_there > clear_here+24.0:
		_lift_forms = not _lift_forms
		_position_forms()

func target_ball(point: Vector2, selected: bool, radius: float = 44.0) -> void:
	if screen != "hud":
		return
	var changed := selected != _ball_visible
	_ball_visible = selected
	if changed:
		_update_hud()
	if not selected:
		return
	_ball_radius = clampf(radius+6.5,36.0,260.0)
	_ball_point = _stage.get_global_transform().affine_inverse()*point
	_protect_orb()
	var close_size: Vector2 = _buttons.ReturnBall.size
	var hi := _bounds.end - close_size*.5 - Vector2(5,5)
	var lo := _bounds.position + close_size*.5 + Vector2(5,5)
	# With the ball parked the four corners can coincide with either hand's
	# controls. Prefer another free corner to covering an existing action.
	var chosen := Vector2.ZERO
	var score := INF
	for offset in [Vector2(1,-1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
		var desired: Vector2 = _ball_point + offset*_ball_radius
		var corner := desired.clamp(lo,hi)
		var cost := desired.distance_to(corner)
		for key in ["Letters","Ordinary","Free"]:
			var key_button: BaseButton = _buttons[key]
			if key_button.visible and key_button.get_rect().get_center().distance_to(corner) < (key_button.size.x+close_size.x)*.5+3:
				cost += 500.0
		if cost < score:
			score = cost
			chosen = corner
			if cost < .01:
				break
	if score >= 500.0:
		if chosen.x < _bounds.get_center().x:
			chosen.y = _bounds.position.y + 131.0
		else:
			chosen.x = _bounds.end.x - 294.0
	# Whole-pixel offsets preserve the original hit area under repeated projection.
	_buttons.ReturnBall.position = (chosen.clamp(lo,hi) - close_size*.5).round()
	_selection.queue_redraw()

func _draw_selection() -> void:
	if not _ball_visible:
		return
	var box := Rect2(_ball_point-Vector2.ONE*_ball_radius,Vector2.ONE*(_ball_radius*2))
	var p := [box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]
	for j in range(4):
		_selection.draw_dashed_line(p[j],p[(j+1)%4],Color("201722b9"),4.2,7,true,true)
		_selection.draw_dashed_line(p[j],p[(j+1)%4],Color("fff2cc"),1.75,7,true,true)

func hint(text: String) -> void:
	_hint_text = text
	if screen != "hud":
		return
	_hint.visible = not text.strip_edges().is_empty()
	if not _hint.visible:
		_hint_label.text = ""
		return
	if _hint_label.text == text:
		return
	var rows := 0
	var limit := minf(682.0,_bounds.size.x-886.0) if state.mobile else 1060.0
	var w := 0.0
	for line in text.split("\n"):
		var width := FONT.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
		rows += maxi(1,ceili(width/limit))
		w = maxf(w,minf(limit,width+6))
	var h := maxf(57.0,rows*34+18)
	_hint.size = Vector2(w+118,h)
	_hint.position = Vector2(_bounds.get_center().x-_hint.size.x*0.5,_bounds.end.y-h-24)
	_hint_label.size = Vector2(w,h)
	_hint_label.position = Vector2(59,0)
	_hint_label.text = text
	_hint.queue_redraw()
	_settle(_hint,0.2)

func _draw_hint() -> void:
	var w := _hint.size.x
	var h := _hint.size.y
	var y := h*0.5
	var gold := Color("e7c993")
	var vertices := PackedVector2Array([Vector2(0,y),Vector2(29,3),Vector2(w-29,3),Vector2(w,y),Vector2(w-29,h-3),Vector2(29,h-3)])
	_hint.draw_colored_polygon(vertices, Color("181928c4"))
	for i in [1,4]:
		_hint.draw_line(vertices[i],vertices[i+1],Color(gold,0.68),1.0,true)
	for x in [27.0,w-27]:
		_hint.draw_colored_polygon(PackedVector2Array([Vector2(x-5,y),Vector2(x,y-6),Vector2(x+5,y),Vector2(x,y+6)]),gold)
		_hint.draw_circle(Vector2(x,y),2.4,Color("ad3728"),true,-1,true)


func settings(in_game: bool) -> void:
	if overlay == "settings" and _game == in_game:
		_close_dialog()
		return
	_close_overlay()
	_game = in_game
	overlay = "settings"
	visible = true
	_view.visible = false
	_veil(_modal,0.33)
	_panel = Settings.instantiate()
	_modal.add_child(_panel)
	_panel.close_requested.connect(_request_close)
	_panel.exit_level_requested.connect(_emit.bind("leave"))
	_panel.settings_changed.connect(_config_changed)
	_panel.get_node("Panel/LeaveLevel").visible = in_game
	var butterfly: BaseButton = _panel.get_node("Panel/ButterflyButton")
	butterfly.gui_input.connect(_butterfly_mouse)
	butterfly.pressed.connect(_butterfly_touch)
	_restore_config()
	_update_panel()
	_settle(_modal,0.185)

func _restore_config() -> void:
	var cfg: Dictionary = state.config
	_panel.set_settings({
		"music":roundi(cfg.music*100), "sfx":roundi(cfg.sfx*100), "brightness":roundi(cfg.brightness*100),
		"auto_save":cfg.auto, "quality":QUALITY[clampi(int(cfg.quality),0,3)], "fog":FOG[clampi(int(cfg.fog),0,2)]
	})

func _update_panel() -> void:
	if not is_instance_valid(_panel):
		return
	_panel.get_node("Panel/ButterflyButton").visible = not state.hidden or state.ordinary

func _config_changed(cfg: Dictionary) -> void:
	state.config = {"music":cfg.music/100.0, "sfx":cfg.sfx/100.0, "brightness":cfg.brightness/100.0,
		"auto":cfg.auto_save,"quality":QUALITY.find(cfg.quality),"fog":FOG.find(cfg.fog)}
	_emit("config",state.config.duplicate())

func _can_transform() -> bool:
	return _game and state.can_hide and not state.ordinary and not state.hidden and overlay == "settings" and _prompt.is_empty()

func _butterfly_mouse(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and _can_transform():
		var now := Time.get_ticks_msec()
		if event.double_click or now - _last_butterfly <= 420:
			_last_butterfly = -1000
			_emit("unlock_hidden")
		else:
			_last_butterfly = now
		accept_event()

func _butterfly_touch() -> void:
	if not state.mobile or not _can_transform():
		return
	var now := Time.get_ticks_msec()
	_butterflies = _butterflies+1 if now-_last_butterfly <= 410 else 1
	_last_butterfly = now
	if _butterflies >= 3:
		_butterflies = 0
		_emit("unlock_hidden")

func _request_close() -> void:
	if screen == "hud":
		hint("")
	_close_overlay()
	_view.visible = true
	_emit("close")

func book() -> void:
	_close_overlay()
	overlay = "book"
	visible = true
	_view.visible = false
	_veil(_modal,0.58)
	_paper = LetterArt.new()
	_paper.mode = "letter"
	_modal.add_child(_paper)
	var close = _button(_modal,"CloseLetter",Rect2(25,20,76,76),"close","",true)
	close.accessibility_name = "关闭书信"
	close.pressed.connect(_request_close)
	var previous = _button(_modal,"Previous",Rect2(241,316,88,88),"prev")
	previous.accessibility_name = "上一封"
	previous.pressed.connect(_turn_page.bind(-1))
	var following = _button(_modal,"Next",Rect2(1271,316,88,88),"next")
	following.accessibility_name = "下一封"
	following.pressed.connect(_turn_page.bind(1))
	_play = _button(_modal,"Play",Rect2(1110,88,79,79),"play")
	_play.accessibility_name = "播放书信"
	_play.pressed.connect(_replay)
	_layout_safe()
	_letter = 0
	for i in range(state.letters.size()):
		if not state.read.has(state.letters[i]):
			_letter = i
			break
	_display_page(0)
	_settle(_modal,0.22)

func _turn_page(step: int) -> void:
	if overlay != "book" or state.letters.is_empty():
		return
	var page := clampi(_letter+step,0,state.letters.size()-1)
	if page == _letter:
		return
	_letter = page
	_display_page(step)

func _display_page(step: int) -> void:
	var n: int = state.letters.size()
	_buttons.Previous.visible = _letter > 0
	_buttons.Next.visible = _letter+1 < n
	if n == 0:
		_paper.page("",0,0,step)
		_play.visible = false
		return
	var id: int = state.letters[_letter]
	_paper.page(Letters.TEXT[id-1],_letter+1,n,step)
	_sync_play()
	_emit("read",id)

func _sync_play() -> void:
	if not is_instance_valid(_play):
		return
	if _letter >= state.letters.size():
		_play.visible = false
		return
	var id: int = state.letters[_letter]
	_play.visible = state.has_voice.has(id)
	_play.mark = state.voice == id
	_play.accessibility_name = "停止朗读" if _play.mark else "播放书信"

func _replay() -> void:
	if _letter < state.letters.size() and _play.visible:
		_emit("play",state.letters[_letter])

func write_error(reason: String) -> void:
	_dialog("retry_"+reason)

func ask_save(full_exit := false) -> void:
	_dialog("save_app" if full_exit else "save")

func _dialog(kind: String) -> void:
	_reset_keys()
	_close_dialog()
	_prompt = kind
	get_viewport().gui_release_focus()
	visible = true
	_veil(_shade,0.54)
	var card = LetterArt.new()
	card.mode = "card"
	_shade.add_child(card)
	var title: String
	var text: String
	var labels: Array
	match kind:
		"new":
			title = "重启新篇"
			text = "开始新游戏将清空全部存档、书信和设置。\n确定从第一章重新开始吗？"
			labels = ["取消","重新开始"]
		"save","save_app":
			title = "退出游戏" if kind == "save_app" else "退出关卡"
			text = "是否保存本次进度？\n再次进入时，将从关卡起点出发。"
			labels = ["不保存","保存并退出"]
		"ordinary":
			title = "化蝶"
			text = "愿舍前世与来生，换今生双宿双飞吗？\n确认后将化蝶飞入第五章。"
			labels = ["再想想","确认化蝶"]
		"retry_save","retry_new","retry_config":
			title = "未能保存"
			text = "请检查设备的剩余空间和目录权限。\n当前进度仍保留在游戏内。"
			if kind == "retry_new":
				text = "请检查设备的剩余空间和目录权限。\n本次尚未开始新游戏。"
			if kind == "retry_config":
				text = "请检查设备的剩余空间和目录权限。\n当前设置尚未写入设备。"
			labels = ["取消","重试"]
		"notice":
			title = "公告"
			text = "开发软件\tGodot 4.7.1\n游戏版本\t1.1.0\n开发团队\t喵呜喵呜\n开发者\t青山雨"
			labels = ["知道了"]
		"exit":
			title = "退出游戏"
			text = "确定离开《春不尽》吗？"
			labels = ["取消","退出游戏"]
		_:
			_close_dialog()
			return
	card.prompt(title,text)
	for i in range(labels.size()):
		var x := 800.0+(i-(labels.size()-1)*0.5)*238
		var btn = _button(_shade,"Option%d"%i,Rect2(x-101,445,202,67),"primary" if i == labels.size()-1 else "normal",labels[i])
		btn.pressed.connect(_select_option.bind(i))
		btn.mouse_entered.connect(_hover_option.bind(i))
		_options.append(btn)
	_choice = 1 if kind.begins_with("save") else 0
	var cross = _button(_shade,"CancelDialog",Rect2(1096,184,65,65),"close")
	cross.accessibility_name = "取消"
	cross.pressed.connect(_cancel_option)
	_settle(_shade,0.16)

func _hover_option(which: int) -> void:
	_choice = which
	for btn in _options:
		btn.forced = false

func _select_option(which: int) -> void:
	var kind := _prompt
	if kind.is_empty():
		return
	_close_dialog()
	if kind == "notice" or (which == 0 and not kind.begins_with("save")):
		return
	if kind.begins_with("save"):
		_emit("save",which == 1)
	else:
		_emit(kind)

func _cancel_option() -> void:
	var cancel_save := _prompt.begins_with("save")
	_close_dialog()
	if cancel_save:
		_request_close()

func back() -> bool:
	if not _prompt.is_empty():
		_cancel_option()
	elif not overlay.is_empty():
		_request_close()
	elif screen == "chapters":
		_emit("home")
	elif screen == "menu":
		if not _pending:
			_dialog("exit")
	else:
		return false
	return true


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if not event.pressed and _scene_contacts.erase(event.index):
			_contact_priority()
			return
		if not event.pressed and _fingers.has(event.index):
			_finish_touch(event.index,_local(event.position),event.canceled)
			get_viewport().set_input_as_handled()
			return
		if overlay == "book" and _prompt.is_empty():
			var p := _local(event.position)
			if event.pressed and Rect2(450,40,642,608).has_point(p):
				_page_down = p
				_page_finger = event.index
			elif not event.pressed and event.index == _page_finger:
				var d := p-_page_down
				_page_finger = -1
				if absf(d.x)>72.0 and absf(d.x)>absf(d.y)*1.5:
					_turn_page(-signi(int(d.x)))
					get_viewport().set_input_as_handled()
			return
		if event.pressed and screen == "hud" and not is_modal() and state.mobile:
			var spot := _local(event.position)
			if _ball_visible and not _scene_contacts.is_empty():
				_scene_contacts[event.index] = true
				return
			if _press_touch(event.index,spot):
				get_viewport().set_input_as_handled()
			elif _ball_visible or state.stranded:
				if _buttons.ReturnBall.visible and _buttons.ReturnBall.get_rect().has_point(spot):
					return
				if _buttons.Letters.get_rect().has_point(spot):
					return
				_scene_contacts[event.index] = true
				_contact_priority()
		return
	if event is InputEventScreenDrag:
		if not _fingers.has(event.index):
			return
		var key: String = _fingers[event.index]
		if key == "move":
			_move_stick(_local(event.position))
		elif key == "look" and not _ball_visible:
			_emit("look",event.relative)
		get_viewport().set_input_as_handled()
		return
	# Desktop touch preview uses physical mouse presses on the movement controls.
	if state.mobile and screen == "hud" and not is_modal() and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and _press_touch(-2,_local(event.position)):
				get_viewport().set_input_as_handled()
				return
			if not event.pressed and _fingers.has(-2):
				_finish_touch(-2,_local(event.position))
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventMouseMotion and _fingers.has(-2):
			if _fingers[-2] == "move":
				_move_stick(_local(event.position))
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed and overlay == "book":
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_turn_page(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			get_viewport().set_input_as_handled()
			return
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return
	if not event.is_pressed() or event.is_echo() or not is_modal():
		return
	if _keyboard(event):
		get_viewport().set_input_as_handled()

func _keyboard(event: InputEvent) -> bool:
	var left := event.is_action_pressed("ui_left")
	var right := event.is_action_pressed("ui_right")
	var up := event.is_action_pressed("ui_up")
	var down := event.is_action_pressed("ui_down")
	var enter := event.is_action_pressed("ui_accept")
	var step := int(right or down)-int(left or up)
	if not _prompt.is_empty():
		if step != 0:
			_choice = posmod(_choice+step,_options.size())
			for i in range(_options.size()):
				_options[i].forced = i == _choice
		elif enter:
			_select_option(_choice)
		else:
			return false
		return true
	if overlay == "book":
		if step != 0:
			_turn_page(step)
		elif enter:
			_replay()
		else:
			return false
		return true
	if not overlay.is_empty() or _pending:
		return false
	if screen == "menu":
		if step != 0:
			_step_menu(step)
		elif enter:
			_select_menu(_menu.focus)
		else:
			return false
		return true
	if screen == "chapters":
		if step != 0:
			_mark_chapter(posmod(_chapter+step,_unlocked))
		elif enter:
			_chapter_pick(_chapter)
		else:
			return false
		return true
	return false

func _local(viewport_point: Vector2) -> Vector2:
	return _stage.get_global_transform().affine_inverse()*viewport_point

func _press_touch(index: int, p: Vector2) -> bool:
	if _fingers.has(index):
		_release_finger(index)
	if _buttons.ReturnBall.visible and _buttons.ReturnBall.get_rect().has_point(p):
		return false
	for key in MOVE_ACTIONS+FORM_ACTIONS+["move"]:
		var btn := _buttons[key] as BaseButton
		if not btn.visible or not btn.get_rect().has_point(p):
			continue
		if key != "move" and btn.get_rect().get_center().distance_to(p) > btn.size.x*.5:
			continue
		_fingers[index] = key
		if key == "move":
			_move_stick(p)
		elif not _actions.has(key):
			_actions[key] = true
			_buttons[key].forced = true
			if key not in FORM_ACTIONS:
				_emit(key,true)
		return true
	return false

func _finish_touch(index: int, p: Vector2, canceled := false) -> void:
	# A second finger can change form while the first is still steering. A
	# canceled gesture, a drag off the seal or application focus loss cannot.
	var key: String = _fingers[index]
	_release_finger(index)
	if canceled or key not in FORM_ACTIONS or key in _fingers.values() or is_modal():
		return
	var button: BaseButton = _buttons[key]
	if not button.visible or not button.get_rect().has_point(p):
		return
	if key == "Ordinary":
		_dialog("ordinary")
	else:
		_emit("toggle_form")
		if "move" in _fingers.values() and _buttons.move.visible:
			_emit("move",_buttons.move.stick)

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_modal() or not state.mobile or screen != "hud" or _ball_visible or state.stranded:
		return
	if event is InputEventScreenTouch and event.pressed and not _fingers.has(event.index):
		var p := _local(event.position)
		if p.x > BASE.x*0.5:
			_fingers[event.index] = "look"
			# Do not consume the initial touch. The host may claim it for the ball.

func _move_stick(point: Vector2) -> void:
	var stick = _buttons.move
	var axis: Vector2 = ((point-stick.get_rect().get_center())/(stick.size.x*0.36)).limit_length(1.0)
	if axis.length() < 0.09:
		axis = Vector2.ZERO
	stick.stick = axis
	_emit("move",axis)

func _release_finger(index: int) -> void:
	if not _fingers.has(index):
		return
	var key: String = _fingers[index]
	_fingers.erase(index)
	if key in _fingers.values():
		return
	if key == "move":
		if _buttons.has("move"):
			_buttons.move.stick = Vector2.ZERO
		_emit("move",Vector2.ZERO)
	elif key != "look":
		_actions.erase(key)
		if _buttons.has(key):
			_buttons[key].forced = false
		if key not in FORM_ACTIONS:
			_emit(key,false)

func _release_fingers() -> void:
	for index in _fingers.keys():
		_release_finger(index)
	_fingers.clear()
	_actions.clear()
	_scene_contacts.clear()
	_contact_priority()

func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED) and is_node_ready():
		_fit.call_deferred()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready():
			_reset_keys()

