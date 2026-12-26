class_name Projectile
extends Area3D
## Anything that flies: bullets, arrows, cards, homing orbs and thrown embers.
## A well-timed block sends it back.

const LIFETIME := 3.0
## speed (m/s), radius, homing (radians/s), how many targets it passes through, seconds of flight
const KINDS: Dictionary = {
	&"ember": {"speed": 9.5, "radius": 0.38, "homing": 0.0, "pierce": 0, "life": 3.0},
	&"bullet": {"speed": 26.0, "radius": 0.34, "homing": 0.6, "pierce": 0, "life": 0.45},
	&"note": {"speed": 24.0, "radius": 0.46, "homing": 0.4, "pierce": 3, "life": 0.55},
	&"arrow": {"speed": 24.0, "radius": 0.36, "homing": 0.5, "pierce": 1, "life": 0.5},
	&"card": {"speed": 19.0, "radius": 0.36, "homing": 1.2, "pierce": 0, "life": 0.5},
	&"orb": {"speed": 13.0, "radius": 0.50, "homing": 4.5, "pierce": 0, "life": 1.1},
}

var velocity: Vector3 = Vector3.ZERO
var multiplier: float = 1.0
var knock: float = 5.0
var heavy: bool = false
var source: Fighter
var kind: StringName = &"ember"

var _life: float = LIFETIME
var _pierce: int = 0
var _hit: Array[Node3D] = []
var _model: Node3D
var _arena: Arena


## `speed` of 0 uses the usual speed for this kind of shot.
static func launch(from: Fighter, direction: Vector3, speed: float, p_multiplier: float, p_kind: StringName = &"ember", at: Vector3 = Vector3.INF) -> Projectile:
	var projectile := Projectile.new()
	projectile.source = from
	projectile.kind = p_kind
	projectile._arena = from.arena
	var spec: Dictionary = KINDS[p_kind]
	projectile.velocity = direction.normalized() * (speed if speed > 0.0 else float(spec["speed"]))
	projectile.multiplier = p_multiplier
	projectile._pierce = spec["pierce"]
	projectile._life = spec["life"] if from.is_player else LIFETIME
	from.arena.world.add_child(projectile)
	var start := from.global_position + direction.normalized() * 0.6 + Vector3.UP * 1.0
	if at != Vector3.INF:
		# Leave from the weapon, but never from behind a target that is already touching us.
		start.y = clampf(at.y, 0.6, 1.5)
		start += (Vector3(at.x, start.y, at.z) - start) * 0.35
	projectile.global_position = start
	return projectile


func _ready() -> void:
	collision_layer = 0
	_aim_mask()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = KINDS[kind]["radius"]
	shape.shape = sphere
	add_child(shape)
	_build()
	body_entered.connect(_on_body_entered)


func _build() -> void:
	var color := ElementLibrary.color(source.data.element)
	var hot := MeshKit.paper(ElementLibrary.accent(source.data.element), color, 2.4)
	_model = MeshKit.pivot(self, "Model")
	match kind:
		&"bullet":
			MeshKit.add(_model, MeshKit.ball(0.09), hot, Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 5.5))
		&"note":
			MeshKit.add(_model, MeshKit.ring(0.24, 0.05, 16), hot, Vector3.ZERO, Vector3(90, 0, 0))
			MeshKit.add(_model, MeshKit.ring(0.15, 0.04, 16), hot, Vector3(0, 0, 0.22), Vector3(90, 0, 0))
		&"arrow":
			MeshKit.add(_model, MeshKit.prism(0.0, 0.10, 0.34, 4), hot, Vector3(0, 0, -0.42), Vector3(-90, 0, 0))
			MeshKit.add(_model, MeshKit.box(Vector3(0.035, 0.035, 0.75)), hot)
		&"card":
			var paper := MeshKit.paper(Color("fbf6ec"), color, 0.5)
			MeshKit.add(_model, MeshKit.box(Vector3(0.24, 0.02, 0.36)), paper)
			MeshKit.add(_model, MeshKit.box(Vector3(0.10, 0.03, 0.10)), hot, Vector3.ZERO, Vector3(0, 45, 0))
		_:
			MeshKit.add(_model, MeshKit.ball(0.2 if kind == &"ember" else 0.17), hot)
	MeshKit.halo(self, Color(color, 0.75), 1.5 if kind in [&"ember", &"orb"] else 0.9)
	_turn_model()


func _turn_model() -> void:
	if velocity.length_squared() > 0.01:
		_model.look_at_from_position(_model.global_position, _model.global_position + velocity, Vector3.UP)


func _aim_mask() -> void:
	collision_mask = Fighter.LAYER_PROP | (Fighter.LAYER_ENEMY if source.is_player else Fighter.LAYER_PLAYER)


func _physics_process(delta: float) -> void:
	if is_instance_valid(source):
		_steer(delta)
	global_position += velocity * delta
	if kind == &"card":
		_model.rotate_object_local(Vector3.UP, delta * 22.0)
	_life -= delta
	if _life <= 0.0 or Vector2(global_position.x, global_position.z).length() > _arena.radius + 1.0:
		queue_free()


## Player shots curve gently towards whoever is nearest to their path.
func _steer(delta: float) -> void:
	var turn: float = KINDS[kind]["homing"]
	if turn <= 0.0 or not source.is_player:
		return
	var best: Node3D = null
	var best_score := 0.5
	for enemy in _arena.fighters_against(source):
		if _hit.has(enemy):
			continue
		var score := velocity.normalized().dot(source_flat(enemy.global_position))
		if score > best_score:
			best_score = score
			best = enemy
	if best != null:
		var speed := velocity.length()
		velocity = velocity.normalized().slerp(source_flat(best.global_position), clampf(turn * delta, 0.0, 1.0)) * speed
		if kind != &"card":
			_turn_model()


func source_flat(to: Vector3) -> Vector3:
	var offset := to - global_position
	offset.y = 0.0
	return offset.normalized() if offset.length_squared() > 0.001 else Vector3.FORWARD


func _on_body_entered(body: Node3D) -> void:
	if not body.has_method(&"receive_hit") or not is_instance_valid(source):
		queue_free()
		return
	if _hit.has(body):
		return
	var fighter := body as Fighter
	if fighter != null and fighter.invulnerable > 0.0:
		return
	if fighter is PlayerFighter and fighter.state == Fighter.State.BLOCK and fighter.state_time <= Fighter.PARRY_WINDOW * 1.5:
		_reflect(fighter)
		return
	_hit.append(body)
	var info := source.make_hit(multiplier, velocity.normalized() * knock)
	info.origin = global_position - velocity.normalized() * 2.0
	info.heavy = heavy
	info.apply_status = heavy or not source.is_player
	if source.is_player:
		info.stun = 0.45 if heavy else 0.24
	source.deal(body, info)
	Vfx.burst(_arena.world, global_position, source.data.element, 10)
	if _pierce > 0:
		_pierce -= 1
		return
	queue_free()


func _reflect(fighter: Fighter) -> void:
	velocity = fighter.direction_to_flat(source.global_position) * maxf(velocity.length(), 10.0) * 1.6
	source = fighter
	multiplier *= 1.8
	_life = LIFETIME
	_hit.clear()
	_turn_model()
	_aim_mask.call_deferred()
	fighter.gain_flare(8.0)
	AudioManager.play(&"parry")
	Vfx.ring(_arena.world, fighter.global_position, Color.WHITE, 1.8, 0.25)
