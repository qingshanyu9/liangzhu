extends Control
## 《春不尽》独立设置面板。由宿主连接音频、渲染、存档与关卡切换。

signal butterfly_pressed
signal settings_changed(values: Dictionary)
signal close_requested
signal exit_level_requested

const QUALITY := ["极低", "流畅", "标准", "极致"]
const FOG := ["关", "低", "高"]

@onready var panel: Control = $Panel
@onready var music: HSlider = $Panel/Music/Input
@onready var sfx: HSlider = $Panel/SFX/Input
@onready var brightness: HSlider = $Panel/Brightness/Input
@onready var auto_save: BaseButton = $Panel/AutoSave
@onready var quality: Control = $Panel/Quality
@onready var fog: Control = $Panel/Fog
var _restoring := false

func _ready() -> void:
	resized.connect(_fit)
	_fit()
	$Panel/ButterflyButton.pressed.connect(butterfly_pressed.emit)
	$Panel/Close.pressed.connect(_close)
	$Panel/SettingsTitle.pressed.connect(_close)
	$Panel/LeaveLevel.pressed.connect(exit_level_requested.emit)
	for btn in [$Panel/SettingsTitle, $Panel/Close, $Panel/LeaveLevel, auto_save]:
		_connect_tint(btn)
	for slider in [music, sfx, brightness]:
		slider.value_changed.connect(_changed.unbind(1))
		var handle: Control = slider.get_parent().get_node("Thumb")
		slider.focus_entered.connect(_tint.bind(handle, true))
		slider.focus_exited.connect(_tint.bind(handle, false))
	for row in [quality, fog]:
		for btn in row.get_children():
			_connect_tint(btn)
			btn.toggled.connect(_selection_changed)
	auto_save.toggled.connect(_changed.unbind(1))
	_redraw_values()

func _connect_tint(btn: BaseButton) -> void:
	btn.mouse_entered.connect(_tint.bind(btn, true))
	btn.mouse_exited.connect(_tint.bind(btn, false))
	btn.focus_entered.connect(_tint.bind(btn, true))
	btn.focus_exited.connect(_tint.bind(btn, false))

func _fit() -> void:
	var factor := minf(size.x / 3200.0, size.y / 1440.0)
	panel.scale = Vector2.ONE * factor
	panel.position = (size - panel.size * factor) * 0.5

func _tint(target: Control, active: bool) -> void:
	target.modulate = Color(1.15, 1.10, 1.03) if active else Color.WHITE

func _close() -> void:
	hide()
	close_requested.emit()

func _selection_changed(selected: bool) -> void:
	if selected and not _restoring:
		_changed()

func _choice(row: Control, labels: Array) -> String:
	for button in row.get_children():
		if button.button_pressed:
			return labels[button.get_index()]
	return ""

func get_settings() -> Dictionary:
	return {
		"music": int(music.value), "sfx": int(sfx.value),
		"brightness": int(brightness.value), "auto_save": auto_save.button_pressed,
		"quality": _choice(quality, QUALITY), "fog": _choice(fog, FOG)
	}

## 节点就绪后，可恢复全部或部分设置。恢复过程不触发 settings_changed。
func set_settings(values: Dictionary) -> void:
	_restoring = true
	music.set_value_no_signal(float(values.get("music", music.value)))
	sfx.set_value_no_signal(float(values.get("sfx", sfx.value)))
	brightness.set_value_no_signal(float(values.get("brightness", brightness.value)))
	auto_save.set_pressed_no_signal(values.get("auto_save", auto_save.button_pressed))
	var q := QUALITY.find(values.get("quality", ""))
	var f := FOG.find(values.get("fog", ""))
	if q >= 0:
		quality.get_child(q).button_pressed = true
	if f >= 0:
		fog.get_child(f).button_pressed = true
	_restoring = false
	_redraw_values()

func _changed() -> void:
	_redraw_values()
	settings_changed.emit(get_settings())

func _redraw_values() -> void:
	for slider in [music, sfx, brightness]:
		var line: Control = slider.get_parent()
		var distance := roundf(slider.value * 9.85)
		line.get_node("Fill").size.x = 29.0 + distance
		line.get_node("Thumb").position.x = 1103.0 + distance
		line.get_node("Value").frame = int(slider.value)
	auto_save.get_node("Mark").visible = auto_save.button_pressed
