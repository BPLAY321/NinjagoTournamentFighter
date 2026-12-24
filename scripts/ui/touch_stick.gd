class_name TouchStick
extends Control
## Floating joystick. It appears wherever the thumb lands inside this control's area
## and trails along if the thumb drifts too far.

signal moved(direction: Vector2)

const RADIUS := 92.0
const KNOB := 40.0
const DEAD_ZONE := 0.14

var _finger: int = -1
var _base: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO


func reset() -> void:
	_finger = -1
	_knob = Vector2.ZERO
	moved.emit(Vector2.ZERO)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger == -1 and get_global_rect().has_point(touch.position):
			_finger = touch.index
			_base = touch.position - global_position
			_knob = Vector2.ZERO
			queue_redraw()
		elif not touch.pressed and touch.index == _finger:
			reset()
	elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _finger:
		_drag_to((event as InputEventScreenDrag).position - global_position)


func _drag_to(point: Vector2) -> void:
	var offset := point - _base
	if offset.length() > RADIUS * 1.35:
		_base = point - offset.normalized() * RADIUS * 1.35
		offset = point - _base
	_knob = offset.limit_length(RADIUS)
	var strength := _knob.length() / RADIUS
	if strength < DEAD_ZONE:
		moved.emit(Vector2.ZERO)
	else:
		moved.emit(_knob.normalized() * smoothstep(DEAD_ZONE, 0.8, strength))
	queue_redraw()


func _draw() -> void:
	var held := _finger != -1
	var center := _base if held else Vector2(170, size.y - 160)
	var fade := 1.0 if held else 0.45
	draw_circle(center, RADIUS, Color(0.04, 0.06, 0.10, 0.50 * fade))
	draw_arc(center, RADIUS, 0, TAU, 48, Color(0.40, 0.85, 0.93, 0.55 * fade), 2.5, true)
	for i in 4:
		var direction := Vector2.RIGHT.rotated(i * PI * 0.5)
		var tip := center + direction * (RADIUS - 12)
		var side := direction.orthogonal() * 8.0
		draw_colored_polygon([tip, tip - direction * 11 + side, tip - direction * 11 - side], Color(0.40, 0.85, 0.93, 0.6 * fade))
	draw_circle(center + _knob, KNOB, Color(0.40, 0.85, 0.93, 0.85 * fade))
	draw_circle(center + _knob, KNOB - 3, Color(0.06, 0.10, 0.16, 0.92 * fade))
