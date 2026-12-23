class_name FighterCard
extends Button
## One fighter in a grid: portrait, name and, while locked, the price.

const SIZE := Vector2(134, 168)

var data: CharacterData
var chosen: bool = false


func setup(character: CharacterData) -> void:
	data = character
	custom_minimum_size = SIZE
	# PASS lets a drag that starts on a card scroll the list behind it.
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = character.display_name
	for style: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	refresh("")


func refresh(chosen_id: String) -> void:
	chosen = chosen_id == String(data.id)
	queue_redraw()


func _draw() -> void:
	var open := Save.is_unlocked(String(data.id))
	var frame := Rect2(Vector2.ZERO, size)
	var element := ElementLibrary.color(data.element)
	var back := StyleBoxFlat.new()
	back.set_corner_radius_all(10)
	back.bg_color = Color("2a2446") if not open else Color("2a2446").lerp(element, 0.24)
	back.border_width_bottom = 5
	back.border_color = element.darkened(0.25) if open else Color("443c62")
	if chosen:
		back.set_border_width_all(4)
		back.border_color = Color("ffd45a")
	if button_pressed or is_pressed():
		back.bg_color = back.bg_color.lightened(0.15)
	draw_style_box(back, frame)
	FighterPortrait.draw(self, Vector2(size.x * 0.5, 61), 32.0, data, not open)
	var font := get_theme_font(&"font", &"InkBold")
	draw_rect(Rect2(5, 108, size.x - 10, 52), Color(0.09, 0.07, 0.16, 0.72))
	draw_multiline_string(font, Vector2(6, 128), tr(data.display_name), HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, 18, 2, Color("f3e3c3") if open else Color("b8acc8"), TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	if not open:
		var price := Screen.grouped(data.price)
		var width := font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 34
		var tag := Rect2(size.x - width - 5, 6, width, 26)
		draw_rect(tag, Color("120f22"))
		draw_glim(self, tag.position + Vector2(13, 13), 9.0)
		draw_string(font, tag.position + Vector2(25, 20), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("ffd45a"))


static func draw_glim(canvas: CanvasItem, at: Vector2, unit: float) -> void:
	canvas.draw_colored_polygon([at + Vector2(0, -1.15) * unit, at + Vector2(0.72, 0) * unit, at + Vector2(0, 1.15) * unit, at + Vector2(-0.72, 0) * unit], Color("ffd45a"))
	canvas.draw_colored_polygon([at + Vector2(0, -1.15) * unit, at + Vector2(0, 1.15) * unit, at + Vector2(-0.72, 0) * unit], Color("fff0b8"))
