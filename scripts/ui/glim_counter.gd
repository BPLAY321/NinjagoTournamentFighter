class_name GlimCounter
extends Control
## Glim icon and total. Follows the save balance unless show_value() has been used.

var _value: int = 0
var _own_value: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(150, 44)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Save.glims_changed.connect(_on_save_changed)
	if not _own_value:
		_value = Save.glims


func show_value(value: int) -> void:
	_own_value = true
	_value = value
	queue_redraw()


func _on_save_changed(total: int) -> void:
	if not _own_value:
		_value = total
		queue_redraw()


func _draw() -> void:
	var font := get_theme_font(&"font", &"Heading")
	var text := Screen.grouped(_value)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var left := size.x - width - 44.0
	draw_rect(Rect2(left - 10, 2, width + 54, 40), Color(0.04, 0.05, 0.08, 0.72))
	FighterCard.draw_glim(self, Vector2(left + 12, 22), 14.0)
	draw_string(font, Vector2(left + 34, 33), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("ffd45a"))
