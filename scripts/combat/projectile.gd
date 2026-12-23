class_name Projectile
extends Area3D
## A thrown ember. Flies straight, and a well-timed block sends it back.

const LIFETIME := 3.0

var velocity: Vector3 = Vector3.ZERO
var multiplier: float = 1.0
var source: Fighter

var _life: float = LIFETIME
var _arena: Arena


static func launch(from: Fighter, direction: Vector3, speed: float, p_multiplier: float) -> Projectile:
	var projectile := Projectile.new()
	projectile.source = from
	projectile._arena = from.arena
	projectile.velocity = direction.normalized() * speed
	projectile.multiplier = p_multiplier
	from.arena.world.add_child(projectile)
	projectile.global_position = from.global_position + direction.normalized() * 0.9 + Vector3.UP * 0.95
	return projectile


func _ready() -> void:
	collision_layer = 0
	_aim_mask()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.38
	shape.shape = sphere
	add_child(shape)
	var color := ElementLibrary.color(source.data.element)
	MeshKit.add(self, MeshKit.ball(0.2), MeshKit.paper(ElementLibrary.accent(source.data.element), color, 2.4))
	MeshKit.halo(self, Color(color, 0.8), 1.5)
	body_entered.connect(_on_body_entered)


func _aim_mask() -> void:
	collision_mask = Fighter.LAYER_PROP | (Fighter.LAYER_ENEMY if source.is_player else Fighter.LAYER_PLAYER)


func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	_life -= delta
	if _life <= 0.0 or Vector2(global_position.x, global_position.z).length() > Arena.RADIUS + 1.0:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if not body.has_method(&"receive_hit") or not is_instance_valid(source):
		queue_free()
		return
	var fighter := body as Fighter
	if fighter != null and fighter.invulnerable > 0.0:
		return
	if fighter is PlayerFighter and fighter.state == Fighter.State.BLOCK and fighter.state_time <= Fighter.PARRY_WINDOW * 1.5:
		_reflect(fighter)
		return
	var info := source.make_hit(multiplier, velocity.normalized() * 5.0)
	info.origin = global_position - velocity.normalized() * 2.0
	source.deal(body, info)
	Vfx.burst(_arena.world, global_position, source.data.element, 10)
	queue_free()


func _reflect(fighter: Fighter) -> void:
	velocity = fighter.direction_to_flat(source.global_position) * velocity.length() * 1.6
	source = fighter
	multiplier *= 1.8
	_life = LIFETIME
	_aim_mask.call_deferred()
	fighter.gain_flare(8.0)
	Sound.play(&"parry")
	Vfx.ring(_arena.world, fighter.global_position, Color.WHITE, 1.8, 0.25)
