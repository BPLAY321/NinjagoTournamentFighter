class_name LanternBackdrop
extends Control
## Menu background: a dusk sky with paper lanterns drifting upwards.

const COUNT := 24

var _lamps: Array[Dictionary] = []
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in COUNT:
		var depth := (i + 1.0) / COUNT
		_lamps.append({
			"x": randf(), "y": randf(), "depth": depth, "phase": randf() * TAU,
			"color": [Color("ff9a4a"), Color("ffc46a"), Color("e8653a"), Color("ff7a6a")][i % 4],
		})


func _process(delta: float) -> void:
	_time += delta
	for lamp in _lamps:
		lamp["y"] = fposmod(lamp["y"] + 0.12 - delta * (0.012 + 0.03 * lamp["depth"]), 1.24) - 0.12
	queue_redraw()


func _draw() -> void:
	var top := Color("120f26")
	var middle := Color("33234f")
	var low := Color("7a3a4a")
	var half := size.y * 0.62
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, half), Vector2(0, half)], [top, top, middle, middle])
	draw_polygon([Vector2(0, half), Vector2(size.x, half), size, Vector2(0, size.y)], [middle, middle, low, low])
	for lamp in _lamps:
		var depth: float = lamp["depth"]
		var unit := lerpf(5.0, 24.0, depth)
		var at := Vector2(lamp["x"] * size.x + sin(_time * 0.6 + lamp["phase"]) * unit * 1.4, lamp["y"] * size.y)
		var color: Color = (lamp["color"] as Color).lerp(middle, 0.55 - depth * 0.4)
		for ring in 3:
			draw_circle(at, unit * (3.0 - ring * 0.7), Color(color, 0.05))
		_poly(at, unit, [Vector2(-0.6, -0.9), Vector2(0.6, -0.9), Vector2(0.85, 0), Vector2(0.55, 0.9), Vector2(-0.55, 0.9), Vector2(-0.85, 0)], color)
		_poly(at, unit, [Vector2(-0.35, -0.7), Vector2(0.35, -0.7), Vector2(0.45, 0), Vector2(0.3, 0.75), Vector2(-0.3, 0.75), Vector2(-0.45, 0)], color.lightened(0.35))
		_poly(at, unit, [Vector2(-0.6, -0.9), Vector2(-0.3, -1.15), Vector2(0.3, -1.15), Vector2(0.6, -0.9)], color.darkened(0.55))


func _poly(at: Vector2, unit: float, points: Array, color: Color) -> void:
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(at + point * unit)
	draw_colored_polygon(out, color)
