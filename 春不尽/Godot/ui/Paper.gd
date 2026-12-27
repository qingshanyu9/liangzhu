extends Control
## Stationery composed from separate sheets, angled seals and a letterpress grid.
## The glyph layout is live text. No source sentence is rasterised or shortened.
const STOCK := preload("res://ui/Xuan.gdshader")
const SONG := preload("res://ui/fonts/Song.res")
const INK := preload("res://ui/fonts/Ink.res")
const FLY := preload("res://ui/SettingsPanel/art/butterfly.png")
const INDIGO := Color("21202a")
const VERMILION := Color("933729")
const GILD := Color("ac8050")
const ANTIQUE := Color("72502d")
const IVORY := Color("fff5dc")
const SHADOW := Color("130f1d")
const SHEET := Vector2(462,548)
const TAB := Vector2(708,360)
var mode := "letter"
var _message := ""
var _heading := ""
var _leaf: Control
var _type: Control
var _count: Control
var _current := 0
var _total := 0
var _cols: Array[String] = []
var _turn: Tween
var _dust: Control
var _clock := 0.0
var _origin := Vector2(869,338)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1600,720)
	if mode == "letter":
		_dust = _surface(self,size)
		_dust.draw.connect(_motes)
		var packet := _sheet(self,Vector2(692,343),Vector2(443,523),Color("ddbc8c"),-10.8,2.0)
		packet.draw.connect(_envelope.bind(packet))
		var back := _sheet(self,Vector2(895,338),Vector2(440,536),Color("ead8b8"),4.7,6.0)
		back.draw.connect(_reverse.bind(back))
		_leaf = _sheet(self,_origin,SHEET,Color("fff8e7"),1.4,8.0)
		_type = _surface(_leaf,SHEET)
		_type.draw.connect(_page)
		_count = _surface(self,size)
		_count.draw.connect(_pagination)
	else:
		_leaf = _sheet(self,Vector2(800,360),TAB,Color("fef4e4"),0.0,4.0,false)
		_type = _surface(_leaf,TAB)
		_type.draw.connect(_dialog)
		set_process(false)

func _surface(owner_: Control, extent: Vector2) -> Control:
	var layer := Control.new()
	layer.size = extent
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	owner_.add_child(layer)
	return layer

func _sheet(parent: Control, center: Vector2, extent: Vector2, color: Color, deg: float, salt: float, creased := true) -> Control:
	var layer := _surface(parent,extent)
	layer.position = center-extent*0.5
	layer.pivot_offset = extent*0.5
	layer.rotation_degrees = deg
	layer.draw.connect(_shade.bind(layer,extent))
	var art := ColorRect.new()
	art.size = extent
	art.mouse_filter = MOUSE_FILTER_IGNORE
	var stock := ShaderMaterial.new()
	stock.shader = STOCK
	stock.set_shader_parameter("dye",color)
	stock.set_shader_parameter("extent",extent)
	stock.set_shader_parameter("seed",salt)
	stock.set_shader_parameter("pressed",1.0 if creased else 0.0)
	art.material = stock
	layer.add_child(art)
	# Expose the printed surface separately so paper tint never affects the ink.
	if salt == 2.0 or salt == 6.0:
		return _surface(layer,extent)
	return layer

func _shade(layer: Control, extent: Vector2) -> void:
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color.TRANSPARENT
	shadow.draw_center = false
	shadow.shadow_size = 26
	shadow.shadow_offset = Vector2(-4,12)
	shadow.shadow_color = Color(SHADOW,0.47)
	layer.draw_style_box(shadow,Rect2(Vector2.ZERO,extent))
	layer.draw_rect(Rect2(Vector2(-2,2),extent+Vector2(2,2)),Color(SHADOW,0.15))

func _process(delta: float) -> void:
	_clock += delta
	if is_visible_in_tree():
		_dust.queue_redraw()

func _motes() -> void:
	for i in range(62):
		var p := Vector2(fposmod(i*457.6+sin(_clock*0.22+i)*23,1600),fposmod(i*251.3-_clock*(1.4+i%7),730))
		var v := (0.6+0.4*cos(_clock*1.35+i*51.2))*0.49
		_dust.draw_circle(p,0.43+i%5*0.23,Color(IVORY,v),true,-1,true)
		if i%7 == 0:
			_dust.draw_circle(p,5.6,Color(IVORY,v*0.13),true,-1,true)

func page(text: String, n: int, total: int, dir: int) -> void:
	_current = n
	_total = total
	_message = text
	_cols = columns(text)
	_type.queue_redraw()
	_count.queue_redraw()
	if _turn:
		_turn.kill()
	var duration := 0.28 if dir == 0 else 0.21
	_leaf.rotation_degrees = 1.4+dir*2.15
	_leaf.modulate.a = 0.27
	_leaf.position = _origin-SHEET*0.5+Vector2(39*dir,12.0)
	_turn = _leaf.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_turn.tween_property(_leaf,"position",_origin-SHEET*0.5,duration)
	_turn.tween_property(_leaf,"rotation_degrees",1.4,duration)
	_turn.tween_property(_leaf,"modulate:a",1.0,duration*0.78)

func prompt(title: String, content: String) -> void:
	_heading = title
	_message = content
	_type.queue_redraw()

func _middle(dst: Control, face: Font, px: int, center: Vector2, txt: String, c: Color) -> void:
	var y := center.y+(face.get_ascent(px)-face.get_descent(px))*0.5
	dst.draw_string(face,Vector2(center.x-480,y),txt,HORIZONTAL_ALIGNMENT_CENTER,960,px,c)

func _keyline(dst: Control, r: Rect2, color: Color, corner: float, w: float = 1.0) -> void:
	var a := r.position
	var b := r.end
	var k := corner
	var path := PackedVector2Array([a+Vector2(k,0),Vector2(b.x-k,a.y),Vector2(b.x,a.y+k),b-Vector2(0,k),
		b-Vector2(k,0),Vector2(a.x+k,b.y),Vector2(a.x,b.y-k),a+Vector2(0,k),a+Vector2(k,0)])
	dst.draw_polyline(path,color,w,true)
	for center in [a, Vector2(a.x,b.y), b, Vector2(b.x,a.y)]:
		var x := 1 if center.x == a.x else -1
		var y := 1 if center.y == a.y else -1
		dst.draw_circle(center+Vector2(x,y)*k*0.26,1.4,color,true,-1,true)
		dst.draw_line(center+Vector2(0,y*k*0.65),center+Vector2(x*k*0.65,0),color,w,true)

func _envelope(dst: Control) -> void:
	var w := dst.size.x
	var h := dst.size.y
	var shade := Color("65453585")
	var r := Rect2(34,36,w-68,h-72)
	_keyline(dst,r,Color(VERMILION,0.59),13,1.2)
	_keyline(dst,r.grow(-5),Color(VERMILION,0.38),11,0.82)
	var crease := PackedVector2Array([Vector2(0,2),Vector2(w*0.5,119),Vector2(w,2)])
	dst.draw_polyline(crease,shade,1.3,true)
	dst.draw_colored_polygon(crease,Color("edca972b"))
	var lines := Rect2(53,115,65,260)
	_keyline(dst,lines,Color(VERMILION,0.4),8)
	for i in range(4):
		_middle(dst,INK,43,Vector2(lines.get_center().x,165+i*52),"英台亲启"[i],Color("903c32ce"))
	dst.draw_texture_rect(FLY, Rect2(24,h-104,118,79),false,Color(0.84,0.52,0.34,0.16))

func _reverse(dst: Control) -> void:
	_keyline(dst,Rect2(Vector2(21,20),dst.size-Vector2(42,40)),Color(ANTIQUE,0.31),12)
	for i in range(7):
		var x := 66.5+i*51
		dst.draw_line(Vector2(x,27),Vector2(x,dst.size.y-27),Color(ANTIQUE,0.23),0.7,true)

static func _length(s: String) -> int:
	var n := 0
	for glyph in s:
		if not glyph in "。，、！？":
			n += 1
	return n

static func columns(text: String) -> Array[String]:
	# Reserve a narrow punctuation margin next to the preceding character.
	# A break at a clause boundary is favoured over a one-character orphan.
	var out: Array[String] = []
	for paragraph in text.split("\n",false):
		var s := String(paragraph)
		while _length(s)>12:
			var n := 0
			var br := 0
			var last := 0
			for i in range(s.length()):
				if s[i] in "。，、！？":
					if n >= 7:
						last = i+1
					continue
				n += 1
				if n == 13:
					br = i
					break
			if last > 0:
				br = last
			elif _length(s) <= 14:
				br = 10
			out.append(s.substr(0,br))
			s = s.substr(br)
		if not s.is_empty():
			out.append(s)
	return out

func _page() -> void:
	var outer := Rect2(Vector2(20.5,23), SHEET-Vector2(41,46))
	_keyline(_type,outer, Color(ANTIQUE,0.55),12,1.0)
	_keyline(_type,outer.grow(-4), Color(GILD,0.42),10,0.77)
	var grid := outer.grow(-8)
	var count := maxi(8,_cols.size())
	var step := grid.size.x/count
	for i in range(1,count):
		var x := grid.position.x + i*step
		_type.draw_line(Vector2(x,grid.position.y),Vector2(x,grid.end.y),Color("ac825051"),0.79,true)
	var spacing := 38.2
	var px := mini(35,floori(step-8.0))
	if _cols.is_empty():
		_cols = ["尚未拾得书信"]
	for i in range(_cols.size()):
		var slot := 0
		var x := grid.end.x - step * (i+0.5)
		for ch in _cols[i]:
			if ch in "。，、！？":
				var spot := Vector2(x+px*0.44,56+(slot-1)*spacing+18)
				if ch == "。":
					_type.draw_arc(spot,2.9,0,TAU,12,INDIGO,1.5,true)
				else:
					_type.draw_circle(spot,1.7,INDIGO,true,-1,true)
					_type.draw_line(spot,spot+Vector2(-1.9,3.9),INDIGO,1.5,true)
			else:
				var pos := Vector2(x+0.66*cos(slot*0.8+i),56+slot*spacing)
				_middle(_type,INK,px,pos,ch,INDIGO)
				slot += 1

func _pagination() -> void:
	var number := "第 %d 封" % _current
	var txt := "已收集 %d 封" % _total
	var p := Vector2(800,658)
	if _total == 0:
		_middle(_count,SONG,23,p,txt,IVORY)
		return
	var left := Vector2(722,658)
	var right := Vector2(874,658)
	for pair in [[left,number],[right,txt]]:
		_middle(_count,SONG,23,pair[0]+Vector2(0,2),pair[1],SHADOW)
		_middle(_count,SONG,23,pair[0],pair[1],IVORY)
	p.x -= 9
	_count.draw_colored_polygon(PackedVector2Array([p+Vector2(-3,0),p+Vector2(0,-5),p+Vector2(3,0),p+Vector2(0,5)]),Color("e5b975"))

func _dialog() -> void:
	_keyline(_type,Rect2(Vector2(9,9),TAB-Vector2(18,18)),Color("835634"),16,1.65)
	_keyline(_type,Rect2(Vector2(15,15),TAB-Vector2(30,30)),Color("b2855a"),13,0.8)
	var center := TAB*0.5
	_middle(_type,INK,45,Vector2(center.x,66),_heading,VERMILION)
	var hw := _heading.length()*22.5+30
	for sign_x in [-1.0,1.0]:
		var start: float = center.x+sign_x*hw
		var dest: float = center.x+sign_x*(hw+91)
		_type.draw_line(Vector2(start,67),Vector2(dest,67),Color(GILD,0.77),0.9,true)
		_type.draw_circle(Vector2(start,67),2,VERMILION,true,-1,true)
		_type.draw_circle(Vector2(dest,67),2,Color(GILD,0.76),true,-1,true)
	var rows := _message.split("\n")
	if _heading == "公告":
		var mid := center.x-15.0
		for i in range(rows.size()):
			var col := rows[i].split("\t")
			if col.size() != 2:
				continue
			var y := 120.0+i*36.0
			var base := y+(SONG.get_ascent(21)-SONG.get_descent(21))*0.5
			_type.draw_string(SONG,Vector2(mid-168,base),col[0],HORIZONTAL_ALIGNMENT_RIGHT,138,21,ANTIQUE)
			_type.draw_string(SONG,Vector2(mid+30,base),col[1],HORIZONTAL_ALIGNMENT_LEFT,216,21,INDIGO)
			var p := Vector2(mid,y)
			_type.draw_colored_polygon(PackedVector2Array([p+Vector2(-2.7,0),p+Vector2(0,-4.1),p+Vector2(2.7,0),p+Vector2(0,4.1)]),GILD)
		return
	for i in range(rows.size()):
		var y := 172.0+(i-0.5*(rows.size()-1))*39
		_middle(_type,SONG,21,Vector2(center.x,y),rows[i],INDIGO)

