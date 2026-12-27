extends BaseButton
## Compact custom-painted brass, jade and red lacquer controls. The transparent margin
## belongs to the hit target, so thin strokes and cords never need pixel-perfect taps.

const FACE = preload("res://ui/fonts/Song.res")
const BROCADE = preload("res://ui/filigree/butterfly.png")
const RELIEF = preload("res://ui/filigree/carved.png")
const BASIN = preload("res://ui/filigree/lake.svg")
const THUMB = preload("res://ui/filigree/pearl.svg")
const SPRING = preload("res://ui/filigree/spring.svg")
const WREATH = preload("res://ui/filigree/wreath.svg")
const GLAZE = preload("res://ui/filigree/enamel.svg")
const HUMAN = preload("res://ui/filigree/human.svg")
const WIND = preload("res://ui/filigree/breeze.svg")
const ARROW = preload("res://ui/filigree/soar.svg")
const GOLD = Color("eed6a4")
const PALE = Color("fff7d7")
const SHADOW = Color("151522")
const OXIDE = Color("973928")
const INK = Color("252636")
const PARCHMENT = Color("fff8e6")

var motif: String = "blank"
var phrase: String = ""
var mark := false:
	set(value):
		if mark != value:
			mark = value
			queue_redraw()
var forced := false:
	set(value):
		if forced != value:
			forced = value
			queue_redraw()
var stick := Vector2.ZERO:
	set(value):
		stick = value
		queue_redraw()
var _hover := false
var _lit := 0.0
var _pulse: Tween

func _ready() -> void:
	pivot_offset = size * 0.5
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(_center)
	mouse_entered.connect(_roll.bind(true))
	mouse_exited.connect(_roll.bind(false))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	button_down.connect(_depress.bind(true))
	button_up.connect(_depress.bind(false))
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _center() -> void:
	pivot_offset = size * 0.5

func _roll(over: bool) -> void:
	_hover = over
	_depress(is_pressed())

func _depress(pressed: bool) -> void:
	if disabled or motif == "blank" or motif == "joystick":
		return
	if _pulse:
		_pulse.kill()
	_pulse = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var accent := (1.035 if _hover else 1.0)
	_pulse.tween_property(self, "scale", Vector2.ONE * (0.944 if pressed else accent), 0.125)
	_pulse.tween_method(_brightness, _lit, 1.0 if _hover or pressed else 0.0, 0.12)

func _brightness(value: float) -> void:
	_lit = value
	queue_redraw()

func _line(a: Vector2, b: Vector2, c: Color, amount: float = 1.25) -> void:
	draw_line(a, b, c, amount, true)

func _ring(origin: Vector2, radius: float, c: Color, amount: float = 1.0) -> void:
	draw_arc(origin, radius, 0, TAU, 72, c, amount, true)

func _fill(points: Array, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), c)

func _diamond(origin: Vector2, w: float, h: float, color: Color) -> void:
	_fill([origin + Vector2(-w,0), origin + Vector2(0,-h), origin + Vector2(w,0), origin + Vector2(0,h)], color)

func _keyline(origin: Vector2, half: Vector2, gap: float) -> PackedVector2Array:
	var a := half.x
	var b := half.y
	var outline := PackedVector2Array()
	for point in [Vector2(-a+gap,-b), Vector2(a-gap,-b), Vector2(a-gap*0.77,-b+gap*0.57),
			Vector2(a,-b+gap), Vector2(a,b-gap), Vector2(a-gap*0.77,b-gap*0.57),
			Vector2(a-gap,b), Vector2(-a+gap,b), Vector2(-a+gap*0.77,b-gap*0.57),
			Vector2(-a,b-gap), Vector2(-a,-b+gap), Vector2(-a+gap*0.77,-b+gap*0.57), Vector2(-a+gap,-b)]:
		outline.append(point + origin)
	return outline

func _cartouche(origin: Vector2, half: Vector2, body: Color, edge: Color, focus: bool) -> void:
	var path := _keyline(origin, half, 9.0)
	draw_colored_polygon(_keyline(origin + Vector2(0,2), half+Vector2(1,1), 9), Color(SHADOW, 0.19))
	draw_colored_polygon(path, body)
	draw_polyline(path, edge, 1.3, true)
	draw_polyline(_keyline(origin, half - Vector2(3.2,3.2), 6.8), Color(edge, 0.68), 0.92, true)
	for side in [-1,1]:
		var end := origin + Vector2(side * (half.x-13), 0)
		_diamond(end, 3.2 if focus else 2.2, 5.2 if focus else 3.4, edge)
		if focus:
			draw_circle(end, 1.4, PALE, true, -1, true)

func _caption(txt: String, center: Vector2, px: int, c: Color) -> void:
	var base := center.y + (FACE.get_ascent(px)-FACE.get_descent(px))*0.5
	draw_string(FACE, Vector2(roundf(center.x - 140), roundf(base)), txt, HORIZONTAL_ALIGNMENT_CENTER, 280, px, c)

func _mail(center: Vector2, c: Color) -> void:
	var w := 15.5
	var h := 10.5
	var r := Rect2(center.x-w, center.y-h, w*2, h*2)
	draw_rect(r, Color("dec695"))
	draw_rect(r, c, false, 1.0, true)
	var peak := center + Vector2(0, 3.0)
	for side in [-1,1]:
		_line(center + Vector2(w*side,h), center + Vector2(4.5*side,0), Color("906d4a"), 1.2)
	_fill([center + Vector2(-w,-h), center + Vector2(w,-h), peak], c)
	draw_polyline(PackedVector2Array([center + Vector2(-w,-h),peak,center + Vector2(w,-h)]), Color("875437"),1.5,true)
	draw_circle(peak,3.8,Color("9d392d"),true,-1,true)
	_diamond(peak,1.7,2.1,Color("f9ba83"))

func _wheel(center: Vector2, c: Color) -> void:
	for i in range(8):
		var a := TAU * i / 8.0
		var points: Array[Vector2] = []
		for p in [Vector2(8.2,-3.85),Vector2(11.0,-3.0),Vector2(14.7,-2.2),Vector2(14.7,2.2),Vector2(11.0,3.0),Vector2(8.2,3.85)]:
			points.append(center + p.rotated(a))
		_fill(points,c)
	_ring(center,9.5,c,3.0)
	_ring(center,5.5,c,1.6)
	_diamond(center,2.5,2.5,c)

func _lock(center: Vector2) -> void:
	draw_arc(center+Vector2(0,-3),4.6,PI,TAU,18,Color("ffedbd"),2.1,true)
	draw_rect(Rect2(center+Vector2(-7,-3.7),Vector2(14,10.8)),PALE)
	draw_circle(center+Vector2(0,0.5),1.9,OXIDE,true,-1,true)
	_diamond(center+Vector2(0,2.0),1.1,3.1,OXIDE)

func _arrow(center: Vector2, side: int, c: Color) -> void:
	var v := Vector2(16*side,0)
	var tail := center - v * 0.92
	var tip := center + v * 0.87
	_line(tail, tip, c, 2.0)
	draw_polyline(PackedVector2Array([center + Vector2(1,-11),tip,center + Vector2(1,11)]), c, 2.1, true)
	_diamond(tail, 3.8, 3.8, c)

func _dial(center: Vector2, r: float, c: Color, edge: Color, accent: float) -> void:
	draw_circle(center+Vector2(0,2.1), r+1.9, Color(SHADOW, 0.25), true, -1, true)
	draw_circle(center, r+0.7, Color(SHADOW, 0.46), true, -1, true)
	draw_circle(center, r, c.lerp(Color("7f593c"), 0.25*accent), true, -1, true)
	_ring(center, r, Color(edge, 0.93),1.3)
	_ring(center, r-3.4, Color(edge, 0.46),0.74)
	for i in range(4):
		var angle := PI*0.5*i
		draw_arc(center,r-1.6,angle - 0.26,angle+0.26,12,Color(edge,0.8),1.5,true)
		_diamond(center+Vector2.from_angle(angle)*r, 2.2, 2.2,edge)

func _sprite(tex: Texture2D, center: Vector2, diameter: float, angle := 0.0, tint := Color.WHITE) -> void:
	var span := Vector2.ONE*diameter
	if angle != 0.0:
		draw_set_transform(center,angle)
		draw_texture_rect(tex,Rect2(-span*0.5,span),false,tint)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(tex,Rect2(center-span*0.5,span),false,tint)

func _silk(center: Vector2, span: float, angle: float, _light: float) -> void:
	_sprite(BROCADE,center+Vector2(0,span*.03),span*1.035,angle,Color("071834a6"))
	_sprite(BROCADE,center,span,angle,Color.WHITE)

func _lotus_stick(ctr: Vector2) -> void:
	var size_x := size.x
	var distance := stick.length()
	_sprite(BASIN,ctr,size_x)
	if distance > .01:
		var a := stick.angle()
		draw_arc(ctr,size_x*.272,a-.45,a+.45,24,Color(PALE,distance*.6),6,true)
		draw_arc(ctr,size_x*.272,a-.43,a+.43,24,PALE,2.2,true)
		var tip := ctr+Vector2.from_angle(a)*size_x*.323
		_diamond(tip,3.6,4.7,PALE)
	_silk(ctr+Vector2(.235,-.284)*size_x,size_x*.354,.52,distance*.4)
	_sprite(THUMB,ctr+stick*size_x*.297,size_x*(.346-distance*.013))

func _form(ctr: Vector2, edge: Color, accent: float) -> void:
	var touch := size.x > 84.0
	var locked := motif == "binding"
	var r := size.x * (.379 if touch else .368)
	var tone := Color(1.0+accent*.25,1.0+accent*.22,1.0+accent*.2)
	if touch:
		_sprite(GLAZE,ctr,size.x*.934,0,tone)
	else:
		_dial(ctr,r,Color("1e2131d7"),edge,accent)
	if not locked:
		_sprite(WREATH,ctr,r*2.89,0,tone)
	if not locked and phrase == "还身":
		_sprite(HUMAN,ctr,r*2.38,0,tone)
	else:
		var shift := Vector2(-.09,-.065) if locked else Vector2.ZERO
		var s := ctr+shift*r
		if touch:
			_sprite(RELIEF,s+Vector2(0,2.4),r*1.58,-.14,Color("100E2Bce"))
			_sprite(RELIEF,s+Vector2(.1,.94),r*1.55,-.14,Color("f8839a"))
			_sprite(RELIEF,s,r*1.55,-.14,Color("fff1bf").lerp(Color.WHITE,accent))
			_diamond(s+Vector2(-1.2,-4.7),2.6,5.1,Color("de405f"))
		else:
			_sprite(RELIEF,s,r*1.43,-.12,Color("fff1cb").lerp(Color.WHITE,accent))
	if locked:
		var badge := ctr+Vector2(.62,.61)*r
		var scale_factor := (1.19 if touch else .96)
		draw_set_transform(badge,0.0,Vector2.ONE*scale_factor)
		_dial(Vector2.ZERO,12.0,OXIDE,edge,accent)
		_lock(Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)

func _touch_action(ctr: Vector2, accent: float) -> void:
	var d := size.x
	var bright := Color(1.0+accent*.32,1.0+accent*.35,1.0+accent*.28)
	if motif == "jump":
		_sprite(SPRING,ctr,d,-.02,bright)
		_silk(ctr+Vector2(.012,.058)*d,d*(.65+.06*accent),-.19,accent)
	else:
		_sprite(GLAZE,ctr,d*(1.0-accent*.037),0,bright)
		match motif:
			"run":
				_sprite(WIND,ctr,d*.96,0,bright)
			"ascend","descend":
				_sprite(ARROW,ctr,d*.96,PI if motif=="descend" else .0,bright)
			_:
				_caption(phrase,ctr+Vector2(0,2),22,SHADOW)
				_caption(phrase,ctr,22,PALE)
	if forced:
		_ring(ctr,d*.438,Color("fff1b5e3"),1.85)
		_ring(ctr,d*.466,Color("fffed485"),1.1)

func _draw() -> void:
	if motif == "blank":
		return
	var ctr := size*0.5
	var accent := 1.0 if forced or has_focus() else _lit
	var event_focus := accent > 0.45
	var fore := GOLD.lerp(Color("fffbe7"),0.66+0.34*accent)
	var border := Color("d8b884").lerp(PALE,accent)
	var glass := Color("1e2131c2")
	if motif == "normal" or motif == "primary":
		var high := motif == "primary"
		var bg := OXIDE if high else PARCHMENT
		var edge := Color("edce94") if high else Color("ac825c")
		bg = bg.lerp(Color("e1ab6d"),0.17*_lit)
		_cartouche(ctr,size*0.5-Vector2(4,5),bg,edge,event_focus)
		_caption(phrase, ctr, 21, PALE if high else Color("392a25"))
		if forced:
			_diamond(ctr+Vector2(0,size.y*0.5+2),6.0,4.0,OXIDE)
		return
	if motif == "transform" or motif == "binding":
		_form(ctr,border,accent)
		return
	if motif == "joystick":
		_lotus_stick(ctr)
		return
	if motif in ["jump","ascend","descend","run","touch"]:
		_touch_action(ctr,accent)
		return
	if motif == "route":
		if accent <= 0.05:
			return
		var path := _keyline(ctr, size*0.5-Vector2(7.5,8.5), 10)
		draw_colored_polygon(path,Color(1,0.89,0.68,0.055*accent))
		draw_polyline(path, Color(PALE,0.94*accent),1.4,true)
		for d in [-1.0,1.0]:
			_diamond(ctr+Vector2(0,d*size.y*0.48),4.4,7.5,Color(OXIDE, 0.85*accent))
		return
	if motif == "prev" or motif == "next":
		var side := -1.0 if motif == "prev" else 1.0
		# The edge of a folded arrow and a glint of the same warm brass as the grid.
		for j in range(2):
			var a := ctr+Vector2((7.0-j*12.0)*side,0)
			var v := Vector2(-17*side,16)
			var p := PackedVector2Array([a+v, a, a+Vector2(v.x,-v.y)])
			draw_polyline(p,Color("24192778"),5,true)
			draw_polyline(p,Color(fore,1.0-j*0.36),2.55-j*0.6,true)
		_diamond(ctr + Vector2(12.5*side,0),4,4,fore)
		_diamond(ctr - Vector2(15.5*side,0),2.8,2.8,fore)
		return
	var radius := minf(size.x,size.y)*0.368
	if motif == "return_ball" or motif == "close":
		_dial(ctr, radius, Color("9a342b"),border,accent)
		for d in [-1,1]:
			_line(ctr+Vector2(-8,-8*d),ctr+Vector2(8,8*d),PALE,2.1)
		return
	_dial(ctr, radius, glass,border,accent)
	match motif:
		"letter":
			_mail(ctr,fore)
			if mark:
				var dot := ctr + Vector2(0.69,-0.69)*radius
				draw_circle(dot,7.3,Color("fff0c3"),true,-1,true)
				draw_circle(dot,5.8,Color("cf2f20"),true,-1,true)
				draw_circle(dot+Vector2(-1,-1),1.4,Color("f7a385"),true,-1,true)
		"settings":
			_wheel(ctr,fore)
		"home":
			_arrow(ctr,-1,fore)
		"play":
			if mark:
				draw_rect(Rect2(ctr-Vector2(8,8),Vector2(16,16)),fore)
			else:
				_fill([ctr+Vector2(-6,-11),ctr+Vector2(12,0),ctr+Vector2(-6,11)],fore)
		_:
			_caption(phrase,ctr,21,fore)


