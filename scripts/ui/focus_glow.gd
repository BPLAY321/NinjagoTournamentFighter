class_name FocusGlow
extends Control
## The bright frame round whatever a pad or the keyboard has selected. It glides from one control
## to the next, and is gone the moment a finger touches the screen.

const GAP := 5.0

var _box := StyleBoxFlat.new()
var _rect := Rect2()
var _time: float = 0.0
var _last: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_box.draw_center = false
	_box.set_border_width_all(3)
	_box.set_corner_radius_all(8)
	_box.anti_aliasing_size = 1.2


func _process(delta: float) -> void:
	_time += delta
	var owner_now := get_viewport().gui_get_focus_owner()
	if not GamepadManager.wants_focus() or owner_now == null or not owner_now.is_visible_in_tree():
		_last = null
		if visible:
			hide()
		return
	var goal := owner_now.get_global_rect().grow(GAP)
	if _last == null:
		_rect = goal
	elif _last != owner_now:
		AudioManager.play(&"hover", 0.6)
	_last = owner_now
	var ease_in := 1.0 - exp(-26.0 * delta)
	_rect.position = _rect.position.lerp(goal.position, ease_in)
	_rect.size = _rect.size.lerp(goal.size, ease_in)
	show()
	queue_redraw()


func _draw() -> void:
	var swell := 0.5 + 0.5 * sin(_time * 5.0)
	_box.border_color = Color("ffe08a").lerp(Color("8ff0ff"), swell * 0.45)
	_box.shadow_color = Color(1.0, 0.80, 0.36, 0.30 + 0.22 * swell)
	_box.shadow_size = int(9.0 + 6.0 * swell)
	draw_style_box(_box, _rect)
