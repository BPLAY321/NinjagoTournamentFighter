@tool
class_name TouchButton
extends Control
## Round action button. Listens to raw touches, so it reacts on the very first frame
## and works alongside the stick and other buttons at the same time.

signal pressed
signal released

enum Icon { ATTACK, JUMP, GUARD, FLARE, HEAVY, DASH }

@export var icon: Icon = Icon.ATTACK:
	set(value):
		icon = value
		queue_redraw()
@export var tint: Color = Color("c8402f"):
	set(value):
		tint = value
		queue_redraw()

## A picture on the skill bar instead of something to touch.
@export var passive: bool = false

## 0 to 1. Flare and Heavy show it as a ring that fills up.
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
	if Engine.is_editor_hint() or passive or not is_visible_in_tree() or not event is InputEventScreenTouch:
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
	var edge := tint if ready else tint.lerp(Color("4a566c"), 0.7)
	var glass := Color("0b0f18").lerp(tint, 0.34 if held else 0.13)
	if held:
		radius *= 0.93
		edge = edge.lightened(0.3)
	draw_circle(center, radius, Color(glass, 0.78))
	draw_circle(center, radius * 0.74, Color(edge, 0.30 if held else 0.12))
	draw_arc(center, radius - 2.0, 0, TAU, 56, Color(edge, 0.95), 2.5, true)
	# Four short ticks, like the rune rings on the arena floor.
	for i in 4:
		var middle := PI * 0.25 + i * PI * 0.5
		draw_arc(center, radius - 9.0, middle - 0.22, middle + 0.22, 8, Color(edge, 0.7), 3.0, true)
	if icon == Icon.FLARE:
		draw_arc(center, radius - 3.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(charge, 0.0, 1.0), 48, Color("ffd45a"), 7.0, true)
		if ready:
			var swell := 0.5 + 0.5 * sin(_pulse * 6.0)
			draw_arc(center, radius + 5.0 + swell * 5.0, 0, TAU, 48, Color(1.0, 0.83, 0.35, 0.75 - swell * 0.4), 4.0, true)
	var ink := Color("f3f6fb") if ready else Color("8d99ae")
	if icon == Icon.HEAVY and not ready:
		draw_arc(center, radius - 3.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(charge, 0.0, 1.0), 40, Color(tint, 0.9), 5.0, true)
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
			_polygon(center, [Vector2(0, -26) * u, Vector2(0, 26) * u, Vector2(-11, 17) * u, Vector2(-19, 3) * u, Vector2(-21, -19) * u], Color("0b0f18").lerp(tint, 0.45))
		Icon.FLARE:
			var u := unit
			_polygon(center, [Vector2(4, -46) * u, Vector2(14, -22) * u, Vector2(28, -8) * u, Vector2(31, 14) * u, Vector2(20, 34) * u, Vector2(0, 41) * u, Vector2(-20, 34) * u, Vector2(-31, 14) * u, Vector2(-27, -6) * u, Vector2(-15, -12) * u, Vector2(-8, -26) * u], ink)
			_polygon(center, [Vector2(3, -8) * u, Vector2(14, 12) * u, Vector2(11, 27) * u, Vector2(0, 32) * u, Vector2(-11, 27) * u, Vector2(-14, 13) * u], tint)
		Icon.DASH:
			for shift: float in [-20.0, 6.0]:
				var u := unit
				_polygon(center + Vector2(shift, 0) * u, [Vector2(-8, -30) * u, Vector2(6, -30) * u, Vector2(28, 0) * u, Vector2(6, 30) * u, Vector2(-8, 30) * u, Vector2(12, 0) * u], ink)
		Icon.HEAVY:
			# A blade coming down on cracked ground.
			var u := unit
			_polygon(center, [Vector2(-9, -44) * u, Vector2(9, -44) * u, Vector2(12, 4) * u, Vector2(0, 22) * u, Vector2(-12, 4) * u], ink)
			for side: float in [-1.0, 1.0]:
				_polygon(center, [Vector2(6 * side, 30) * u, Vector2(26 * side, 12) * u, Vector2(22 * side, 26) * u, Vector2(42 * side, 24) * u, Vector2(20 * side, 40) * u], ink)


func _polygon(at: Vector2, points: Array, color: Color) -> void:
	var moved := PackedVector2Array()
	for point: Vector2 in points:
		moved.append(at + point)
	draw_colored_polygon(moved, color)
