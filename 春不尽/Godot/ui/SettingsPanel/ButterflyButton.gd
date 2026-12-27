extends TextureButton
## 保持原图的静态构图。交互仍由 SeasonUI 在蝶翼的透明蒙版内识别。
func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	var mask := BitMap.new()
	mask.create_from_image_alpha(texture_normal.get_image(), 0.15)
	mask.grow_mask(3, Rect2i(Vector2i.ZERO, mask.get_size()))
	texture_click_mask = mask
