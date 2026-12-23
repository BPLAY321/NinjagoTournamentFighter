@tool
class_name TouchButton
extends Control
## Round action button. Listens to raw touches, so it reacts on the very first frame
## and works alongside the stick and other buttons at the same time.

signal pressed
signal released

enum Icon { ATTACK, JUMP, GUARD, FLARE }

@export var icon: Icon = Icon.ATTACK:
	set(value):
		icon = value
		queue_redraw()
@export var tint: Color = Color("c8402f"):
	set(value):
		tint = value
		queue_redraw()

## 0 to 1. Only the Flare button shows it, as a ring that fills up.
var charge: float = 1.0:
	set(value):
		if not is_equal_approx(charge, value):
			charge = value
			queue_redraw()

var _finger: int = -1
var _pulse: float = 0.0


func is_held() -> bool:
	return _finger != -1


func reset() -> void:
	if _finger != -1:
		_finger = -1
		released.emit()
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if icon == Icon.FLARE and charge >= 1.0:
		_pulse += delta
		queue_redraw()


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not event is InputEventScreenTouch:
		return
	var touch := event as InputEventScreenTouch
	if touch.pressed and _finger == -1:
		var center := global_position + size * 0.5
		if touch.position.distance_to(center) <= size.x * 0.5 + 12.0:
			_finger = touch.index
			pressed.emit()
			queue_redraw()
	elif not touch.pressed and touch.index == _finger:
		reset()


func _draw() -> void:
	var center := size * 0.5
	var radius := size.x * 0.5
	var held := _finger != -1
	var ready := charge >= 1.0
	var fill := tint if ready else tint.lerp(Color("2a2446"), 0.75)
	if held:
		radius *= 0.93
		fill = fill.lightened(0.25)
	draw_circle(center + Vector2(0, 5), radius, Color(0.07, 0.05, 0.13, 0.45))
	draw_circle(center, radius, Color(fill.darkened(0.3), 0.92))
	draw_circle(center, radius - 6.0, Color(fill, 0.92))
	if icon == Icon.FLARE:
		draw_arc(center, radius - 3.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(charge, 0.0, 1.0), 48, Color("ffd45a"), 7.0, true)
		if ready:
			var swell := 0.5 + 0.5 * sin(_pulse * 6.0)
			draw_arc(center, radius + 5.0 + swell * 5.0, 0, TAU, 48, Color(1.0, 0.83, 0.35, 0.75 - swell * 0.4), 4.0, true)
	var ink := Color("fff0d0") if ready else Color("a898b8")
	_draw_icon(center, radius / 74.0, ink)


func _draw_icon(center: Vector2, unit: float, ink: Color) -> void:
	match icon:
		Icon.ATTACK:
			var along := Vector2(0.7071, -0.7071) * unit
			var across := along.orthogonal()
			_polygon(center, [along * 44, along * 32 + across * 8, along * -12 + across * 8, along * -12 - across * 8, along * 32 - across * 8], ink)
			_polygon(center, [along * -12 + across * 22, along * -20 + across * 22, along * -20 - across * 22, along * -12 - across * 22], ink)
			_polygon(center, [along * -20 + across * 5, along * -38 + across * 5, along * -38 - across * 5, along * -20 - across * 5], ink)
		Icon.JUMP:
			for lift: float in [-16.0, 14.0]:
				var u := unit
				_polygon(center + Vector2(0, lift) * u, [Vector2(0, -24) * u, Vector2(34, 10) * u, Vector2(24, 20) * u, Vector2(0, -4) * u, Vector2(-24, 20) * u, Vector2(-34, 10) * u], ink)
		Icon.GUARD:
			var u := unit
			_polygon(center, [Vector2(0, -40) * u, Vector2(32, -28) * u, Vector2(30, 6) * u, Vector2(18, 26) * u, Vector2(0, 40) * u, Vector2(-18, 26) * u, Vector2(-30, 6) * u, Vector2(-32, -28) * u], ink)
			_polygon(center, [Vector2(0, -26) * u, Vector2(0, 26) * u, Vector2(-11, 17) * u, Vector2(-19, 3) * u, Vector2(-21, -19) * u], tint.darkened(0.2))
		Icon.FLARE:
			var u := unit
			_polygon(center, [Vector2(4, -46) * u, Vector2(14, -22) * u, Vector2(28, -8) * u, Vector2(31, 14) * u, Vector2(20, 34) * u, Vector2(0, 41) * u, Vector2(-20, 34) * u, Vector2(-31, 14) * u, Vector2(-27, -6) * u, Vector2(-15, -12) * u, Vector2(-8, -26) * u], ink)
			_polygon(center, [Vector2(3, -8) * u, Vector2(14, 12) * u, Vector2(11, 27) * u, Vector2(0, 32) * u, Vector2(-11, 27) * u, Vector2(-14, 13) * u], tint)


func _polygon(at: Vector2, points: Array, color: Color) -> void:
	var moved := PackedVector2Array()
	for point: Vector2 in points:
		moved.append(at + point)
	draw_colored_polygon(moved, color)
