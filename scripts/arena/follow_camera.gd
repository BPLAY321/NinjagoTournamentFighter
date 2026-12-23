class_name FollowCamera
extends Camera3D
## Fixed three-quarter view that follows the player, leans towards the action and shakes.

const OFFSET := Vector3(0, 10.2, 9.4)

var target: Node3D
var focus: Node3D

var _shake: float = 0.0
var _center: Vector3 = Vector3.ZERO


func _ready() -> void:
	fov = 48.0
	_place(Vector3.ZERO)


func snap_to_target() -> void:
	if target != null:
		_center = target.global_position
		_place(Vector3.ZERO)


func shake(amount: float) -> void:
	_shake = minf(0.9, maxf(_shake, amount))


func _process(delta: float) -> void:
	if is_instance_valid(target):
		var goal := target.global_position
		goal.y *= 0.35
		if is_instance_valid(focus):
			goal = goal.lerp(focus.global_position, 0.25)
		# Stay a little inside the ring so the edge never fills half the screen.
		goal.x *= 0.88
		goal.z *= 0.88
		_center = _center.lerp(goal, 1.0 - exp(-6.0 * delta))
	_shake = maxf(0.0, _shake - delta * 1.6)
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * _shake * 1.1
	_place(jitter)


func _place(jitter: Vector3) -> void:
	global_position = _center + OFFSET
	look_at(_center + Vector3(0, 0.9, 0))
	global_position += global_basis * jitter
