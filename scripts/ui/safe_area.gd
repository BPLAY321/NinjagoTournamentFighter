class_name SafeArea
extends MarginContainer
## Keeps its contents clear of camera cut-outs and rounded corners.

@export var padding: int = 20


func _ready() -> void:
	get_viewport().size_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var margins := Vector4.ZERO
	if OS.has_feature("mobile"):
		var window := Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if window.x > 0.0 and window.y > 0.0 and safe.has_area():
			var ratio := get_viewport_rect().size / window
			margins = Vector4(
				maxf(0.0, safe.position.x) * ratio.x,
				maxf(0.0, safe.position.y) * ratio.y,
				maxf(0.0, window.x - safe.end.x) * ratio.x,
				maxf(0.0, window.y - safe.end.y) * ratio.y
			)
	add_theme_constant_override(&"margin_left", padding + int(margins.x))
	add_theme_constant_override(&"margin_top", padding + int(margins.y))
	add_theme_constant_override(&"margin_right", padding + int(margins.z))
	add_theme_constant_override(&"margin_bottom", padding + int(margins.w))
