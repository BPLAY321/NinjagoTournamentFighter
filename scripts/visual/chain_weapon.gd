class_name ChainWeapon
extends Node3D
## Nunchaku, flails and anchor chains: a string of solid pieces that hangs, drags and whips
## round behind the hand. A small rope simulation; swings pull it straight.

const GRAVITY := 16.0
const STEPS := 2

## Pull towards a straight line out of the hand: 0 hangs free, 1 is stiff.
var tension: float = 0.0

var _hand: Node3D
var _grip: float = 0.1
var _lengths := PackedFloat32Array()
var _points := PackedVector3Array()
var _before := PackedVector3Array()
var _pieces: Array[MeshInstance3D] = []
var _size: float = 1.0


## `pieces` is a list of [mesh, length], from the hand outwards.
func setup(hand: Node3D, grip: float, pieces: Array, size: float) -> void:
	top_level = true
	_hand = hand
	_grip = grip
	_size = size
	for piece: Array in pieces:
		var body := MeshInstance3D.new()
		body.mesh = piece[0]
		add_child(body)
		_pieces.append(body)
		_lengths.append(float(piece[1]) * size)
	reset()


func parts() -> Array[MeshInstance3D]:
	return _pieces


## Hangs the chain straight down, after a teleport or on the first frame.
func reset() -> void:
	_points.clear()
	var at := _root() if _hand.is_inside_tree() else Vector3.ZERO
	_points.append(at)
	for length in _lengths:
		at.y -= length
		_points.append(at)
	_before = _points.duplicate()


func _root() -> Vector3:
	return _hand.global_transform * Vector3(0, 0, -_grip)


## The outer end, for trails: [inner point, tip].
func tip() -> Array[Vector3]:
	var last := _points.size() - 1
	var out: Array[Vector3] = [_points[last].lerp(_points[maxi(0, last - 2)], 0.8), _points[last]]
	return out


func advance(delta: float, floor_height: float) -> void:
	if delta <= 0.0 or not _hand.is_inside_tree():
		return
	var root := _root()
	if root.distance_to(_points[0]) > 2.5:
		reset()
	var out := -_hand.global_basis.z.normalized()
	var step := delta / STEPS
	for s in STEPS:
		_points[0] = _points[0].lerp(root, 1.0 / (STEPS - s))
		var along := 0.0
		for i in range(1, _points.size()):
			along += _lengths[i - 1]
			var speed := (_points[i] - _before[i]) * 0.965
			_before[i] = _points[i]
			var next := _points[i] + speed.limit_length(0.5) + Vector3.DOWN * GRAVITY * (1.0 - tension) * step * step
			if tension > 0.0:
				# The outer pieces trail behind the inner ones, which bends the chain into a whip.
				var lag := 1.0 - 0.55 * float(i) / _points.size()
				next = next.lerp(_points[0] + out * along, 1.0 - exp(-38.0 * tension * lag * step))
			var from := _points[i - 1]
			var offset := next - from
			next = from + (offset.normalized() if offset.length_squared() > 0.000001 else Vector3.DOWN) * _lengths[i - 1]
			next.y = maxf(next.y, floor_height + 0.05 * _size)
			_points[i] = next
	_place()


func _place() -> void:
	global_transform = Transform3D.IDENTITY
	for i in _pieces.size():
		var from := _points[i]
		var to := _points[i + 1]
		var along := to - from
		if along.length_squared() < 0.000001:
			continue
		var up := Vector3.UP if absf(along.normalized().y) < 0.95 else Vector3.RIGHT
		# Pieces are modelled along -Z from their inner end. Chain links alternate a quarter turn.
		_pieces[i].global_transform = Transform3D(Basis.looking_at(along, up).scaled(Vector3.ONE * _size), from)
