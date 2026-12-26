class_name FollowCamera
extends Camera3D
## Fixed three-quarter view that follows the player, leans towards the action, shakes, and
## recoils along the direction of a blow.

const OFFSET := Vector3(0, 8.6, 8.2)

var offset: Vector3 = OFFSET
## How closely the view follows towards the rim: 1 is all the way.
var leash: float = 0.88

var target: Node3D
var focus: Node3D

var _shake: float = 0.0
var _center: Vector3 = Vector3.ZERO
var _recoil: Vector3 = Vector3.ZERO
var _recoil_speed: Vector3 = Vector3.ZERO


func _ready() -> void:
	fov = 48.0
	_place(Vector3.ZERO)


func snap_to_target() -> void:
	if target != null:
		_center = target.global_position
		_place(Vector3.ZERO)


func shake(amount: float) -> void:
	_shake = minf(0.9, maxf(_shake, amount))


## A short nudge along `direction` that springs straight back: the weight of one blow.
func kick(direction: Vector3, amount: float) -> void:
	if direction.length_squared() > 0.0001:
		_recoil_speed = (_recoil_speed + direction.normalized() * amount * 24.0).limit_length(16.0)


func _process(delta: float) -> void:
	if is_instance_valid(target):
		var goal := target.global_position
		goal.y *= 0.35
		if is_instance_valid(focus):
			goal = goal.lerp(focus.global_position, 0.25)
		# Stay a little inside the ring so the edge never fills half the screen.
		goal.x *= leash
		goal.z *= leash
		_center = _center.lerp(goal, 1.0 - exp(-6.0 * delta))
	_shake = maxf(0.0, _shake - delta * 1.6)
	var step := minf(delta, 0.033)
	_recoil_speed += (_recoil * -480.0 - _recoil_speed * 20.0) * step
	_recoil += _recoil_speed * step
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * _shake * 1.1
	_place(jitter)


func _place(jitter: Vector3) -> void:
	global_position = _center + offset
	look_at(_center + Vector3(0, 0.9, 0))
	global_position += global_basis * jitter + _recoil
