class_name LanternPortrait
extends Control
## Draws a fighter's lantern head in 2D. FighterCard and the bracket screen use the same drawing.

var data: CharacterData:
	set(value):
		data = value
		queue_redraw()
var dimmed: bool = false:
	set(value):
		dimmed = value
		queue_redraw()


func _draw() -> void:
	if data != null:
		draw_lantern(self, size * 0.5 + Vector2(0, size.y * 0.06), minf(size.x, size.y) * 0.34, data, dimmed)


## `unit` is roughly half the height of the lantern.
static func draw_lantern(canvas: CanvasItem, center: Vector2, unit: float, data: CharacterData, dim: bool) -> void:
	var shade := func(color: Color) -> Color: return color.lerp(Color("2a2446"), 0.72) if dim else color
	var glow := ElementLibrary.color(data.element)
	var paper: Color = shade.call(data.paper)
	var trim: Color = shade.call(data.trim)
	var robe: Color = shade.call(data.robe)
	var ink := Color("1b1020")
	if not dim:
		for i in 4:
			canvas.draw_circle(center, unit * (1.75 - i * 0.2), Color(glow, 0.1))
	# Shoulders.
	_poly(canvas, center, unit, [Vector2(-0.95, 1.55), Vector2(-0.55, 1.05), Vector2(0.55, 1.05), Vector2(0.95, 1.55)], robe)
	# Lantern body; fewer sides means a boxier outline.
	var bulge: float = {4: 0.0, 6: 0.14, 8: 0.2}.get(data.lantern_sides, 0.26)
	var body: Array[Vector2] = [
		Vector2(-0.62, -0.72), Vector2(0.62, -0.72), Vector2(0.72 + bulge * 0.7, -0.3), Vector2(0.72 + bulge, 0.1),
		Vector2(0.7 + bulge * 0.4, 0.55), Vector2(0.58, 0.88), Vector2(-0.58, 0.88), Vector2(-0.7 - bulge * 0.4, 0.55),
		Vector2(-0.72 - bulge, 0.1), Vector2(-0.72 - bulge * 0.7, -0.3),
	]
	_poly(canvas, center, unit, body, paper.lerp(shade.call(glow), 0.35))
	var inner: Array[Vector2] = []
	for point in body:
		inner.append(point * Vector2(0.78, 0.8))
	_poly(canvas, center, unit, inner, paper)
	_poly(canvas, center, unit, [Vector2(-0.5, 0.86), Vector2(0.5, 0.86), Vector2(0.4, 1.06), Vector2(-0.4, 1.06)], trim)
	_poly(canvas, center, unit, [Vector2(-0.34, -0.96), Vector2(0.34, -0.96), Vector2(0.82, -0.68), Vector2(-0.82, -0.68)], trim)
	_eyes(canvas, center, unit, data, ink)
	_hat(canvas, center + Vector2(0, -0.96 * unit), unit, data, robe, trim, shade.call(glow))


static func _eyes(canvas: CanvasItem, center: Vector2, unit: float, data: CharacterData, ink: Color) -> void:
	for side: float in [-1.0, 1.0]:
		if data.role == CharacterData.Role.HERO:
			var points: Array[Vector2] = []
			for i in 12:
				points.append(Vector2(0.32 * side, 0.08) + Vector2(cos(TAU * i / 12.0) * 0.13, sin(TAU * i / 12.0) * 0.22))
			_poly(canvas, center, unit, points, ink)
		elif data.role == CharacterData.Role.MINION:
			_poly(canvas, center, unit, [Vector2(0.14 * side, 0.0), Vector2(0.5 * side, -0.02), Vector2(0.5 * side, 0.12), Vector2(0.14 * side, 0.14)], ink)
		else:
			_poly(canvas, center, unit, [Vector2(0.12 * side, 0.12), Vector2(0.56 * side, -0.16), Vector2(0.54 * side, 0.12), Vector2(0.2 * side, 0.27)], ink)


static func _hat(canvas: CanvasItem, top: Vector2, u: float, data: CharacterData, robe: Color, trim: Color, glow: Color) -> void:
	match data.headgear:
		CharacterData.Headgear.CREST:
			for i in 5:
				_poly(canvas, top, u, [Vector2(-0.3 + i * 0.12, 0), Vector2(-0.18 + i * 0.12, 0), Vector2(-0.12 + i * 0.13, -0.62 + absf(i - 2) * 0.1), Vector2(-0.24 + i * 0.13, -0.55 + absf(i - 2) * 0.1)], glow if i % 2 == 0 else robe)
		CharacterData.Headgear.STRAW:
			_poly(canvas, top, u, [Vector2(0, -0.5), Vector2(1.25, 0.3), Vector2(-1.25, 0.3)], Color("d9b46a"))
		CharacterData.Headgear.HORNS:
			for s: float in [-1.0, 1.0]:
				_poly(canvas, top, u, [Vector2(0.4 * s, 0.14), Vector2(0.72 * s, 0.2), Vector2(0.98 * s, -0.18), Vector2(0.9 * s, -0.66), Vector2(0.72 * s, -0.2)], trim)
		CharacterData.Headgear.TOPKNOT:
			canvas.draw_circle(top + Vector2(0, -0.26) * u, 0.26 * u, robe.darkened(0.4))
			_poly(canvas, top, u, [Vector2(-0.55, -0.12), Vector2(0.55, -0.44), Vector2(0.57, -0.36), Vector2(-0.53, -0.04)], glow)
		CharacterData.Headgear.HOOD:
			_poly(canvas, top, u, [Vector2(0, -0.42), Vector2(0.7, -0.05), Vector2(1.02, 0.6), Vector2(0.92, 1.6), Vector2(0.78, 0.5), Vector2(0.5, 0.2), Vector2(-0.5, 0.2), Vector2(-0.78, 0.5), Vector2(-0.92, 1.6), Vector2(-1.02, 0.6), Vector2(-0.7, -0.05)], robe)
		CharacterData.Headgear.CROWN:
			_poly(canvas, top, u, [Vector2(-0.52, 0.05), Vector2(-0.62, -0.5), Vector2(-0.3, -0.22), Vector2(0, -0.62), Vector2(0.3, -0.22), Vector2(0.62, -0.5), Vector2(0.52, 0.05)], trim)
		CharacterData.Headgear.ANTLERS:
			for s: float in [-1.0, 1.0]:
				_poly(canvas, top, u, [Vector2(0.34 * s, 0.1), Vector2(0.48 * s, 0.1), Vector2(0.78 * s, -0.7), Vector2(0.7 * s, -0.72)], trim.darkened(0.3))
				_poly(canvas, top, u, [Vector2(0.54 * s, -0.12), Vector2(1.05 * s, -0.42), Vector2(0.6 * s, -0.26)], trim.darkened(0.3))
		CharacterData.Headgear.SHROOM:
			var dome: Array[Vector2] = []
			for i in 13:
				dome.append(Vector2(-cos(PI * i / 12.0) * 1.08, -sin(PI * i / 12.0) * 0.62 + 0.24))
			_poly(canvas, top, u, dome, robe)
			for i in 3:
				canvas.draw_circle(top + Vector2(-0.5 + i * 0.5, -0.02 - (i % 2) * 0.2) * u, 0.13 * u, glow)
		CharacterData.Headgear.TOPHAT:
			_poly(canvas, top, u, [Vector2(-0.42, 0), Vector2(-0.52, -0.82), Vector2(0.52, -0.82), Vector2(0.42, 0)], robe.darkened(0.45))
			_poly(canvas, top, u, [Vector2(-0.44, -0.12), Vector2(-0.46, -0.28), Vector2(0.46, -0.28), Vector2(0.44, -0.12)], glow)
			_poly(canvas, top, u, [Vector2(-0.85, 0.12), Vector2(-0.85, 0), Vector2(0.85, 0), Vector2(0.85, 0.12)], robe.darkened(0.45))
		CharacterData.Headgear.HALO:
			canvas.draw_arc(top + Vector2(0, 0.42) * u, 1.12 * u, PI * 1.08, TAU * 0.96, 24, glow, 0.1 * u, true)
			for i in 5:
				var a := lerpf(PI * 1.12, PI * 1.88, i / 4.0)
				canvas.draw_line(top + Vector2(0, 0.42) * u + Vector2.from_angle(a) * 1.2 * u, top + Vector2(0, 0.42) * u + Vector2.from_angle(a) * 1.42 * u, trim, 0.1 * u, true)
		CharacterData.Headgear.FIN:
			_poly(canvas, top, u, [Vector2(-0.12, 0.05), Vector2(0.2, -0.85), Vector2(0.36, 0.05)], robe)
		CharacterData.Headgear.VEIL:
			_poly(canvas, top, u, [Vector2(-0.8, 0.25), Vector2(-0.62, -0.14), Vector2(0.62, -0.14), Vector2(0.8, 0.25)], trim)
			for s: float in [-1.0, 1.0]:
				_poly(canvas, top, u, [Vector2(0.72 * s, 0.2), Vector2(0.94 * s, 0.3), Vector2(1.06 * s, 1.7), Vector2(0.8 * s, 1.75)], robe)
		CharacterData.Headgear.GEAR:
			for i in 6:
				_poly(canvas, top, u, [Vector2(-0.5 + i * 0.18, -0.12), Vector2(-0.4 + i * 0.18, -0.12), Vector2(-0.4 + i * 0.18, -0.36), Vector2(-0.5 + i * 0.18, -0.36)], trim)
			_poly(canvas, top, u, [Vector2(-0.55, 0.05), Vector2(-0.55, -0.22), Vector2(0.55, -0.22), Vector2(0.55, 0.05)], trim)
		_:
			canvas.draw_circle(top + Vector2(0, -0.12) * u, 0.13 * u, trim)
			canvas.draw_arc(top + Vector2(0, -0.36) * u, 0.15 * u, 0, TAU, 16, trim, 0.06 * u, true)


static func _poly(canvas: CanvasItem, at: Vector2, unit: float, points: Array, color: Color) -> void:
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(at + point * unit)
	canvas.draw_colored_polygon(out, color)
