class_name SwarmPlayer
extends PlayerFighter
## The player's fighter in the Abyssal Swarm. The weapon strikes by itself whenever somebody is
## in reach, and never stops the feet; the player steers, dashes and lets the ultimate loose.

const SHOT_REACH := 9.5
## In a crowd a blade needs more room than in a duel.
const ELBOW_ROOM := 1.3

var _swarm: SwarmArena
var _own_speed: float = 7.0
var _last_kick: float = 0.0


func _ready() -> void:
	super()
	_swarm = arena as SwarmArena
	_own_speed = move_speed


func _think(delta: float) -> void:
	for action: StringName in _buffer.keys():
		_buffer[action] -= delta
		if _buffer[action] <= 0.0:
			_buffer.erase(action)
	_combo_left = maxf(0.0, _combo_left - delta)
	_last_kick -= delta
	move_speed = _own_speed * _swarm.arsenal.swiftness()
	tempo_scale = 1.12 / _swarm.arsenal.attack_speed()
	var stick := _touch_move + Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	wish_direction = Vector3(stick.x, 0, stick.y).limit_length(1.0)
	if not state in [State.IDLE, State.ATTACK]:
		return
	if _wants(&"flare") and flare >= FLARE_MAX:
		_use(&"flare")
		_start_flare()
	elif (_wants(&"guard") or _wants(&"jump")) and can_dodge():
		_use(&"guard")
		_use(&"jump")
		start_dodge(wish_direction if wish_direction.length_squared() > 0.04 else facing)
	elif state == State.IDLE and _swarm.closest_foe(global_position, _strike_reach()) != null:
		_begin_attack()


func _strike_reach() -> float:
	return SHOT_REACH if data.shoots() else attack_reach() + 0.45


## Mastery and the lens make the weapon reach further.
func attack_reach() -> float:
	var arsenal := _swarm.arsenal if _swarm != null else null
	return super() * ELBOW_ROOM * (1.0 if arsenal == null else (1.0 + arsenal.total(&"art", "area")) * arsenal.reach())


func _aim_assist() -> void:
	var foe := _swarm.closest_foe(global_position, _strike_reach() + 1.0)
	if foe != null:
		face(direction_to_flat(foe.global_position))


func _update_state(delta: float) -> void:
	var looking := facing
	super(delta)
	if state == State.ATTACK:
		_drive = wish_direction * current_speed() * 0.94
		facing = looking


func _update_rig(delta: float) -> void:
	super(delta)
	if state == State.ATTACK:
		rig.stride = clampf(Vector2(_drive.x, _drive.z).length() / 6.0, 0.0, 1.0)


func _attack_finished() -> void:
	var finished := is_finisher()
	super()
	if finished and _swarm.arsenal.awakened.has(&"art"):
		_swarm.fx.circle(SwarmFx.Circle.WAVE, global_position, 5.6 * _swarm.arsenal.reach(), rig.glow, 0.45)
		_swarm.strike_circle(global_position, 5.0 * _swarm.arsenal.reach(), power * 1.6, 9.0, true)
		_swarm.sound(&"shockwave")


## Mastery makes every blow stronger, and any of them may be a lucky one.
func make_hit(multiplier: float, knockback: Vector3) -> HitInfo:
	var info := super(multiplier * 0.85 * (1.0 + _swarm.arsenal.total(&"art", "damage")), knockback)
	if _swarm.arsenal.roll_crit():
		info.damage *= SwarmRelics.CRIT
	return info


## Shots come from the swarm's pool: the crowd has no bodies a physics area could find.
func _fire() -> void:
	var last := is_finisher()
	var amount := make_hit(float(move()["damage"]) * float(data.weapon_stats()["damage"]), Vector3.ZERO).damage
	var look := SwarmShots.Look.ORB
	var spread := PackedFloat32Array([-14.0, 0.0, 14.0] if last else [0.0])
	match data.weapon_model:
		&"pistols", &"rapier_flintlock":
			look = SwarmShots.Look.NEEDLE
			spread = PackedFloat32Array([-12.0, -4.0, 4.0, 12.0] if last else [-3.0, 3.0])
		&"rifle", &"bow":
			look = SwarmShots.Look.NEEDLE
			spread = PackedFloat32Array([-10.0, 0.0, 10.0] if last else [0.0])
		&"cards":
			look = SwarmShots.Look.CARD
			spread = PackedFloat32Array([-24.0, -12.0, 0.0, 12.0, 24.0] if last else [-8.0, 0.0, 8.0])
	var share := amount / pow(spread.size(), 0.7)
	for angle in spread:
		var shot := _swarm.shots.launch(look, global_position + Vector3.UP * 0.95 + facing * 0.5, facing.rotated(Vector3.UP, deg_to_rad(angle)), 20.0, share, rig.glow)
		if shot == null:
			break
		shot.life = 0.62
		shot.radius = 0.45 * _swarm.arsenal.reach()
		shot.pierce = 2 if data.weapon_model in [&"rifle", &"bow"] else 1
		shot.homing = 2.5
		shot.knock = 3.5
		shot.heavy = last
		shot.size = 1.5 if look == SwarmShots.Look.NEEDLE else 1.0
	_swarm.sound(MoveSet.sound(data, last))
	gain_flare(0.5)


func _on_hit_landed(target: Node3D, _damage: float, heavy: bool) -> void:
	if not target is Fighter:
		return
	hit_chain += 1
	best_chain = maxi(best_chain, hit_chain)
	gain_flare(0.35 if target is SwarmFoe else 1.6)
	if heavy and _last_kick <= 0.0:
		_last_kick = 0.25
		_swarm.sound(MoveSet.hit_sound(data))
		arena.camera.kick(direction_to_flat(target.global_position), 0.07)


## In a crowd every touch would interrupt the fight; only the great ones can.
func should_flinch(info: HitInfo) -> bool:
	return info.heavy and info.source != null and state != State.FLARE
