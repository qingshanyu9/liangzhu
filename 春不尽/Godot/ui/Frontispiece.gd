extends Control
## Fluttering motes and the slide between the two letter colours follow the
## compositing coordinates of the supplied main menu, at half nominal size.
const TITLE := preload("res://ui/menu/title.png")
const PINYIN := preload("res://ui/menu/phonetic.png")
const LIGHT := preload("res://ui/menu/light.png")
const WINGS := preload("res://ui/menu/particle.png")
const X := 1278.0
const Y := 366.5
const STEP := 46.0
var letters: Array[Texture2D] = []
var active: Array[Texture2D] = []
var has_save := false
var focus := 0
var cursor := 0.0
var phase := 0.0
var flash := 0.0
var stamp := 0.0
var _from := 0.0
var _time := 1.0
var _duration := 0.18

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1600,720)
	for i in range(5):
		letters.append(load("res://ui/menu/text-%d.png" % i))
		active.append(load("res://ui/menu/text-%d-active.png" % i))

func enter(saved: bool, animate := true) -> void:
	has_save = saved
	phase = 0.0 if animate else 3.0
	flash = 0.0
	cursor = 0.0
	focus = 0
	_time = 1.0
	queue_redraw()

func choose(i: int) -> void:
	if focus == i or (i == 1 and not has_save):
		return
	focus = i
	_from = cursor
	_duration = 0.17 + minf(absf(_from-focus)*0.034,0.12)
	_time = 0.0
	phase = maxf(phase,1.4)

func release() -> void:
	flash = 1.0
	stamp = Y + STEP*focus

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	phase += delta
	flash = maxf(0.0,flash - delta*1.55)
	_time = minf(1.0, _time + delta/_duration)
	cursor = lerpf(_from,float(focus),1.0-pow(1.0-_time,3))
	queue_redraw()

func _draw() -> void:
	var s := smoothstep(0.0, 0.83, phase)
	draw_texture_rect(TITLE,Rect2(980.5,51.0+18*(1-s),570,253),false,Color(Color.WHITE,s))
	var sub := smoothstep(0.27,0.86,phase)
	draw_texture_rect(PINYIN,Rect2(1118,295.5+11*(1-sub),320,32),false,Color(Color.WHITE,sub))
	var position_y := Y + cursor*STEP
	var jump := minf(1.0,absf(float(focus)-cursor))
	var glow := smoothstep(0.56,1.06,phase)
	draw_texture_rect(LIGHT,Rect2(X-256,position_y-56,512,112),false,Color(1,1,1,(1-jump*0.26)*glow))
	for sign_x in [-1.0,1.0]:
		var phi: float = phase*3.65+sign_x*0.42
		var flap := (0.84+0.16*cos(phi*1.58))*(1.0-0.18*jump)
		var stretch := (1.05 if sign_x < 0 else 0.94)*(1.0+flash*0.16)
		var wing_pos := Vector2(X+sign_x*(178+3.5*jump+5*flash),position_y+sin(phi)*1.3-8.5*jump+sign_x)
		draw_set_transform(wing_pos, sign_x*(0.39+0.062*sin(phi+0.2)), Vector2(flap,1)*stretch)
		draw_texture_rect(WINGS,Rect2(-32,-30,64,60),false,Color(Color.WHITE,glow))
		draw_set_transform(Vector2.ZERO)
		for i in range(24):
			var t := fposmod(phase*(0.275+(i%7)*0.032)+i*0.618+sign_x*0.04+1,1.0)
			var p := wing_pos + Vector2(sign_x*sin(i*15.27)*57*t,-t*(9.5+17*cos(i*10.03))-t*t*4.5)
			draw_circle(p,0.52+(i%3)*0.33,Color(Color.WHITE,(0.53+jump*0.33)*sin(t*PI)*glow),true,-1,true)
		if flash > 0.0:
			for i in range(26):
				var p := Vector2(X+sign_x*178,stamp)
				var v := Vector2.from_angle(i*2.41+sign_x)*(14+(i*43)%63)
				p += Vector2(v.x*(1-flash*flash), (v.y*0.55-13)*(1-flash))
				draw_circle(p,0.6+(i%4)*0.26,Color(Color.WHITE,flash),true,-1,true)
	for i in range(5):
		var a := smoothstep(0.41+i*0.088,0.95+i*0.088,phase)
		var amt := maxf(0,1.0-absf(i-cursor)*2.3)*glow
		var r := Rect2(X-90,Y+i*STEP-23+14*(1.0-a),180,46)
		if i == 1 and not has_save:
			a *= 0.5
		draw_texture_rect(letters[i],r,false,Color(Color.WHITE,a*(1.0-amt)))
		if amt > 0.0:
			draw_texture_rect(active[i],r,false,Color(Color.WHITE,a*amt))

