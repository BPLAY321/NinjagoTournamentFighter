class_name PromptBadge
extends Control
## Draws the button that triggers an action, the way it looks on the pad in the player's hands.
## Hidden while the game is played by touch.

## Xbox colours its letters, PlayStation its shapes; Nintendo's buttons are all alike.
const INKS: Dictionary = {
	GamepadManager.Device.XBOX: [Color("7ed957"), Color("ff5f57"), Color("4db4ff"), Color("ffd13b")],
	GamepadManager.Device.PLAYSTATION: [Color("8fb4ff"), Color("ff7b7b"), Color("f39ad9"), Color("5fe0b8")],
	GamepadManager.Device.NINTENDO: [Color("f0f2f7"), Color("f0f2f7"), Color("f0f2f7"), Color("f0f2f7")],
}

var action: StringName = &"ui_accept":
	set(value):
		action = value
		_fit()
## Shown even for touch: the controls page of the settings.
var always: bool = false
var unit: float = 30.0


static func make(for_action: StringName, height: float = 30.0) -> PromptBadge:
	var badge := PromptBadge.new()
	badge.unit = height
	badge.action = for_action
	return badge


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	GamepadManager.device_changed.connect(_on_device)
	_on_device(GamepadManager.device)


func _on_device(_device: int) -> void:
	visible = always or GamepadManager.wants_focus()
	_fit()


func _font() -> Font:
	return get_theme_font(&"font", &"PanelBold")


func _fit() -> void:
	var what := GamepadManager.glyph(action)
	var wide := unit
	if what["shape"] != &"face" and what["shape"] != &"stick" and is_inside_tree():
		wide = maxf(unit, _font().get_string_size(what["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, int(unit * 0.56)).x + unit * 0.5)
	custom_minimum_size = Vector2(wide, unit)
	queue_redraw()


func _draw() -> void:
	var what := GamepadManager.glyph(action)
	var center := size * 0.5
	var radius := unit * 0.5
	var ink := Color("f0f2f7")
	match what["shape"]:
		&"face":
			ink = INKS[GamepadManager.device][what["slot"]]
			draw_circle(center, radius, Color("0a0d16"))
			draw_arc(center, radius - 1.5, 0, TAU, 40, ink, 2.2, true)
			if GamepadManager.device == GamepadManager.Device.PLAYSTATION:
				_draw_shape(what["slot"], center, radius * 0.46, ink)
				return
		&"stick":
			draw_circle(center, radius, Color("0a0d16"))
			draw_arc(center, radius - 1.5, 0, TAU, 40, ink, 2.2, true)
			draw_circle(center, radius * 0.60, Color("39435a"))
		_:
			var box := StyleBoxFlat.new()
			box.bg_color = Color("0a0d16")
			box.border_color = ink
			box.set_border_width_all(2)
			box.set_corner_radius_all(int(radius * (0.9 if what["shape"] == &"pill" else 0.35)))
			draw_style_box(box, Rect2(Vector2.ZERO, size))
	var font := _font()
	var points := int(unit * 0.56)
	var wide := font.get_string_size(what["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var line := (font.get_ascent(points) - font.get_descent(points)) * 0.5
	draw_string(font, center + Vector2(-wide * 0.5, line), what["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, points, ink)


## Cross, circle, square and triangle are drawn, so no font has to contain them.
func _draw_shape(slot: int, at: Vector2, reach: float, ink: Color) -> void:
	match slot:
		0:
			draw_line(at - Vector2.ONE * reach * 0.8, at + Vector2.ONE * reach * 0.8, ink, 2.6, true)
			draw_line(at + Vector2(-0.8, 0.8) * reach, at + Vector2(0.8, -0.8) * reach, ink, 2.6, true)
		1:
			draw_arc(at, reach * 0.9, 0, TAU, 28, ink, 2.6, true)
		2:
			draw_rect(Rect2(at - Vector2.ONE * reach * 0.8, Vector2.ONE * reach * 1.6), ink, false, 2.6)
		3:
			var top := at + Vector2(0, -reach)
			var left := at + Vector2(-reach * 0.95, reach * 0.65)
			var right := at + Vector2(reach * 0.95, reach * 0.65)
			draw_polyline(PackedVector2Array([top, right, left, top, right]), ink, 2.6, true)
