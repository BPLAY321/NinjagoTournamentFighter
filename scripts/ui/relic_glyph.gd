class_name RelicGlyph
extends Control
## The picture of a skill or relic, drawn from simple shapes so it is sharp at any size.

var id: StringName = &"":
	set(value):
		id = value
		queue_redraw()
var level: int = 0:
	set(value):
		level = value
		queue_redraw()
var awakened: bool = false:
	set(value):
		awakened = value
		queue_redraw()


static func make(for_id: StringName, unit: float) -> RelicGlyph:
	var glyph := RelicGlyph.new()
	glyph.id = for_id
	glyph.custom_minimum_size = Vector2.ONE * unit
	return glyph


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var middle := size * 0.5
	var reach := minf(size.x, size.y) * 0.5
	var tint := SwarmRelics.color(id)
	var gold := Color("ffd45a")
	draw_circle(middle, reach, Color("0b0d19"))
	draw_circle(middle, reach * 0.88, Color(tint, 0.24))
	draw_arc(middle, reach - 1.5, 0, TAU, 40, gold if awakened else Color(tint, 0.9), 3.0 if awakened else 2.0, true)
	if awakened:
		draw_arc(middle, reach + 2.5, 0, TAU, 40, Color(gold, 0.35), 3.0, true)
	draw_set_transform(middle, 0.0, Vector2.ONE * reach / 32.0)
	_picture(tint.lightened(0.45), tint)
	draw_set_transform(Vector2.ZERO)
	# One pip per level along the lower edge.
	var most := SwarmRelics.SKILL_LEVELS if SwarmRelics.SKILLS.has(id) else SwarmRelics.RELIC_LEVELS
	if level > 0 and not awakened and size.x < 60.0:
		for i in most:
			var turn := PI * 0.5 + (i - (most - 1) * 0.5) * -0.30
			draw_circle(middle + Vector2(cos(turn), sin(turn)) * (reach - 1.5), 2.6, gold if i < level else Color("39415c"))


func _shape(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


## Drawn in a circle of radius 32.
func _picture(ink: Color, tint: Color) -> void:
	match id:
		&"art":
			_shape([Vector2(14, -22), Vector2(18, -18), Vector2(-4, 8), Vector2(-8, 4)], ink)
			_shape([Vector2(-14, 0), Vector2(2, 14), Vector2(-1, 17), Vector2(-17, 3)], tint)
			_shape([Vector2(-10, 9), Vector2(-7, 12), Vector2(-17, 22), Vector2(-20, 19)], ink)
		&"blades":
			for i in 3:
				var out := Vector2.UP.rotated(TAU * i / 3.0 + 0.3)
				var side := out.orthogonal()
				_shape([out * 15 + side * 16, out * 22 + side * 1, out * 11 - side * 9, out * 9 + side * 3], ink)
			draw_circle(Vector2.ZERO, 5.0, tint)
		&"totem":
			_shape([Vector2(4, -24), Vector2(-12, 3), Vector2(-2, 3), Vector2(-6, 24), Vector2(13, -6), Vector2(2, -6)], ink)
		&"frost":
			for i in 6:
				var out := Vector2.UP.rotated(TAU * i / 6.0)
				draw_line(Vector2.ZERO, out * 22, ink, 3.0, true)
				for side: float in [-1.0, 1.0]:
					draw_line(out * 13, out * 19 + out.orthogonal() * 6 * side, ink, 2.2, true)
		&"cards":
			for i in 3:
				var turn := (i - 1) * 0.42
				var corners := []
				for corner: Vector2 in [Vector2(-8, -18), Vector2(8, -18), Vector2(8, 8), Vector2(-8, 8)]:
					corners.append((corner + Vector2(0, -2)).rotated(turn) + Vector2((i - 1) * 7, 6))
				_shape(corners, ink if i == 1 else ink.darkened(0.3))
			_shape([Vector2(0, -7), Vector2(5, 0), Vector2(0, 7), Vector2(-5, 0)], tint.darkened(0.35))
		&"meteor":
			_shape([Vector2(22, -22), Vector2(4, 8), Vector2(-6, -2)], tint)
			_shape([Vector2(12, -24), Vector2(0, 0), Vector2(-8, -4)], Color(tint, 0.6))
			draw_circle(Vector2(-6, 8), 11.0, ink)
			draw_circle(Vector2(-9, 5), 3.5, tint)
		&"bullets":
			draw_polyline(PackedVector2Array([Vector2(-22, 14), Vector2(-6, -14), Vector2(8, 12), Vector2(17, -6)]), Color(tint, 0.6), 2.5, true)
			var along := Vector2(9, -18).normalized()
			var side := along.orthogonal()
			var at := Vector2(16, -8)
			_shape([at + along * 14, at + along * 7 + side * 5, at - along * 7 + side * 5, at - along * 7 - side * 5, at + along * 7 - side * 5], ink)
		&"escapement":
			_gear(Vector2.ZERO, 17.0, 8, ink)
			draw_circle(Vector2.ZERO, 7.0, tint.darkened(0.45))
		&"lens":
			draw_arc(Vector2(-4, -4), 14, 0, TAU, 36, ink, 4.0, true)
			draw_circle(Vector2(-4, -4), 11, Color(tint, 0.4))
			_shape([Vector2(5, 9), Vector2(9, 5), Vector2(22, 18), Vector2(18, 22)], ink)
		&"boots":
			_shape([Vector2(-10, -20), Vector2(4, -20), Vector2(4, 4), Vector2(18, 10), Vector2(20, 18), Vector2(-10, 18)], ink)
			_shape([Vector2(-10, -20), Vector2(4, -20), Vector2(4, -14), Vector2(-10, -14)], tint)
			for i in 3:
				_shape([Vector2(-11, -10 + i * 6), Vector2(-22 + i * 2, -16 + i * 7), Vector2(-11, -5 + i * 6)], tint)
		&"lodestone":
			draw_arc(Vector2(0, -2), 14, PI, TAU, 24, ink, 9.0, true)
			for side: float in [-1.0, 1.0]:
				draw_rect(Rect2(14 * side - 4.5, -2, 9, 12), ink)
				draw_rect(Rect2(14 * side - 4.5, 10, 9, 7), tint)
		&"rose":
			for i in 5:
				draw_circle(Vector2(0, -8) + Vector2.UP.rotated(TAU * i / 5.0) * 7.5, 7.0, ink if i % 2 == 0 else ink.darkened(0.15))
			draw_circle(Vector2(0, -8), 5.5, tint)
			draw_line(Vector2(0, 4), Vector2(0, 23), Color("8fd08a"), 3.0, true)
			_shape([Vector2(1, 14), Vector2(12, 8), Vector2(10, 17)], Color("8fd08a"))
		&"eye":
			_shape([Vector2(-23, 0), Vector2(-10, -12), Vector2(0, -15), Vector2(10, -12), Vector2(23, 0), Vector2(10, 12), Vector2(0, 15), Vector2(-10, 12)], ink)
			draw_circle(Vector2.ZERO, 10.0, tint.darkened(0.3))
			draw_circle(Vector2.ZERO, 5.0, Color("14101c"))
			draw_circle(Vector2(-3, -4), 2.4, Color.WHITE)
		&"watch":
			draw_rect(Rect2(-3, -24, 6, 7), tint)
			draw_circle(Vector2(0, 2), 18, tint)
			draw_circle(Vector2(0, 2), 14.5, ink)
			draw_line(Vector2(0, 2), Vector2(0, -8), Color("1a1630"), 3.0, true)
			draw_line(Vector2(0, 2), Vector2(8, 5), Color("1a1630"), 3.0, true)
		&"feast":
			_shape([Vector2(0, -24), Vector2(9, -8), Vector2(15, 6), Vector2(9, 19), Vector2(-9, 19), Vector2(-15, 6), Vector2(-9, -8)], ink)
			_shape([Vector2(0, -4), Vector2(6, 7), Vector2(3, 15), Vector2(-3, 15), Vector2(-6, 7)], tint)
		&"purse":
			for at: Vector2 in [Vector2(-9, 6), Vector2(9, 6), Vector2(0, -8)]:
				_shape([at + Vector2(0, -13), at + Vector2(8, 0), at + Vector2(0, 13), at + Vector2(-8, 0)], ink)
				_shape([at + Vector2(0, -13), at + Vector2(0, 13), at + Vector2(-8, 0)], tint)


func _gear(at: Vector2, reach: float, teeth: int, color: Color) -> void:
	var points := []
	for i in teeth * 4:
		var turn := TAU * i / (teeth * 4)
		points.append(at + Vector2(cos(turn), sin(turn)) * (reach + 5.0 if i % 4 < 2 else reach))
	_shape(points, color)
