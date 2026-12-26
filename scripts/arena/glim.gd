class_name Glim
extends Node3D
## A spinning sliver of light: the currency. Pops out, bounces, then flies to the player.
## Oil flasks share the same behaviour but restore health instead.

const MAGNET := 3.4
const GRAB := 0.8

var value: int = 5
var is_oil: bool = false
var arena: Arena
var rush: bool = false

var _velocity: Vector3
var _age: float = 0.0


func _ready() -> void:
	_velocity = Vector3(randf_range(-4.5, 4.5), randf_range(5.0, 8.5), randf_range(-4.5, 4.5))
	rotation.y = randf() * TAU
	if is_oil:
		var glass := MeshKit.paper(Color("ffb0a0"), Color("ff5a4a"), 1.4)
		MeshKit.add(self, MeshKit.prism(0.2, 0.24, 0.32, 8), glass)
		MeshKit.add(self, MeshKit.prism(0.07, 0.09, 0.16, 8), MeshKit.lacquer(Color("d9a441"), 0.6), Vector3(0, 0.24, 0))
		MeshKit.halo(self, Color(1.0, 0.4, 0.3, 0.5), 1.3)
		return
	var color := Color("ffd45a") if value < 20 else Color("7fe8ff")
	var lit := MeshKit.paper(color.lightened(0.3), color, 1.5)
	MeshKit.add(self, MeshKit.prism(0.0, 0.16, 0.24, 4), lit, Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(1, 1, 0.5))
	MeshKit.add(self, MeshKit.prism(0.16, 0.0, 0.24, 4), lit, Vector3(0, -0.12, 0), Vector3.ZERO, Vector3(1, 1, 0.5))
	MeshKit.halo(self, Color(color, 0.35), 0.9)


func _physics_process(delta: float) -> void:
	_age += delta
	rotation.y += delta * 6.0
	var player := arena.player
	if _age > 0.45 and is_instance_valid(player) and not player.is_out():
		var target := player.global_position + Vector3.UP * 0.8
		var offset := target - global_position
		var distance := offset.length()
		if distance < GRAB:
			arena.collect(self)
			return
		if rush or distance < MAGNET or _age > 9.0:
			_velocity = _velocity.lerp(offset.normalized() * (22.0 if rush else 15.0), 1.0 - exp(-10.0 * delta))
			global_position += _velocity * delta
			return
	_velocity.y -= 22.0 * delta
	global_position += _velocity * delta
	if global_position.y < 0.35:
		global_position.y = 0.35
		_velocity.y = absf(_velocity.y) * 0.45 if absf(_velocity.y) > 1.5 else 0.0
		_velocity.x *= 0.6
		_velocity.z *= 0.6
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > arena.radius - 0.8:
		flat = flat.normalized() * (arena.radius - 0.8)
		global_position.x = flat.x
		global_position.z = flat.y
