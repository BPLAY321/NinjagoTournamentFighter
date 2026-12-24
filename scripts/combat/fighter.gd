class_name Fighter
extends CharacterBody3D
## Shared body for the player and every enemy: movement, the weapon's combo,
## taking hits, elemental statuses and being knocked out. Subclasses decide what to do.

signal health_changed(current: float, maximum: float)
signal hit_landed(target: Node3D, damage: float, heavy: bool)
signal knocked_out(fighter: Fighter)

enum State { IDLE, ATTACK, AIR, SLAM, DODGE, BLOCK, HURT, FLARE, OUT }

const GRAVITY := 30.0
const JUMP_SPEED := 11.5
const DODGE_TIME := 0.34
const DODGE_SPEED := 15.0
const PARRY_WINDOW := 0.2
const SLAM_RADIUS := 3.4
const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_ENEMY := 4
const LAYER_PROP := 8

# Foes of the Abyssal Swarm are Fighters without a body of their own.
@onready var rig: FighterRig = get_node_or_null("Rig")
@onready var body_shape: CollisionShape3D = get_node_or_null("Shape")

var arena: Arena
var data: CharacterData
var suit: SuitData

var max_health: float = 100.0
var health: float = 100.0
var power: float = 10.0
var move_speed: float = 7.0
var defense: float = 0.0
var is_player: bool = false

var state: State = State.IDLE
var state_time: float = 0.0
var wish_direction: Vector3 = Vector3.ZERO
var facing: Vector3 = Vector3.FORWARD
var combo_step: int = 0
var invulnerable: float = 0.0
var slow_left: float = 0.0
var tempo_scale: float = 1.0

var _attack_length: float = 0.4
var _attack_windup: float = 0.0
var _attack_started: bool = false
var _has_fired: bool = false
var _already_hit: Array[Node3D] = []
## Which of a multi-hit blow's hits is being dealt.
var _pulse: int = 0
var _moves: Array = []
var _push: Vector3 = Vector3.ZERO
var _drive: Vector3 = Vector3.ZERO
var _stun: float = 0.0
var _dodge_ready: float = 0.0
var _burn_left: float = 0.0
var _burn_tick: float = 0.0
var _burn_damage: float = 0.0
var _burn_source: Fighter


func setup(p_arena: Arena, character: CharacterData, p_suit: SuitData = null) -> void:
	arena = p_arena
	data = character
	suit = p_suit


func _ready() -> void:
	_moves = MoveSet.of(data)
	max_health = data.health
	power = data.power
	move_speed = data.speed
	defense = data.defense
	_apply_bonuses()
	health = max_health
	rig.build(data, suit)

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42 * data.scale * data.girth()
	capsule.height = maxf(1.8 * data.scale, capsule.radius * 2.0 + 0.1)
	body_shape.shape = capsule
	body_shape.position.y = capsule.height * 0.5

	collision_layer = LAYER_PLAYER if is_player else LAYER_ENEMY
	collision_mask = LAYER_WORLD | LAYER_PROP | (LAYER_ENEMY if is_player else (LAYER_PLAYER | LAYER_ENEMY))
	health_changed.emit(health, max_health)


## Overridden by subclasses to add upgrades, suit perks or wave scaling.
func _apply_bonuses() -> void:
	pass


## Overridden: read input or run AI. Called once per physics frame.
func _think(_delta: float) -> void:
	pass


func attack_reach() -> float:
	return float(data.weapon_stats()["reach"]) * lerpf(1.0, data.scale, 0.8)


func is_out() -> bool:
	return state == State.OUT


func is_busy() -> bool:
	return state != State.IDLE


func flat_distance_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


func direction_to_flat(point: Vector3) -> Vector3:
	var offset := point - global_position
	offset.y = 0.0
	return offset.normalized() if offset.length_squared() > 0.0001 else facing


func face(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0, direction.z)
	if flat.length_squared() > 0.0001:
		facing = flat.normalized()


# --- Frame loop --------------------------------------------------------------

func _physics_process(delta: float) -> void:
	state_time += delta
	invulnerable = maxf(0.0, invulnerable - delta)
	_dodge_ready = maxf(0.0, _dodge_ready - delta)
	_tick_status(delta)
	if state == State.OUT:
		_apply_motion(delta)
		return
	_think(delta)
	_update_state(delta)
	_apply_motion(delta)
	_update_rig(delta)


func _update_state(delta: float) -> void:
	_drive = Vector3.ZERO
	match state:
		State.IDLE:
			_drive = wish_direction * current_speed()
			if wish_direction.length_squared() > 0.01:
				face(wish_direction)
			if not is_on_floor():
				_enter(State.AIR)
		State.AIR:
			_drive = wish_direction * current_speed() * 0.9
			if wish_direction.length_squared() > 0.01:
				face(wish_direction)
			if is_on_floor() and velocity.y <= 0.0 and state_time > 0.05:
				Vfx.ring(arena.world, global_position, Color(1, 1, 1, 0.35), 0.9, 0.22)
				_enter(State.IDLE)
				rig.play(&"idle")
		State.ATTACK:
			_update_attack()
		State.SLAM:
			if state_time < 0.12:
				velocity.y = 2.0
			else:
				velocity.y = -30.0
				if is_on_floor():
					_land_slam()
		State.DODGE:
			_drive = facing * DODGE_SPEED * (1.0 - 0.55 * state_time / DODGE_TIME)
			if state_time >= DODGE_TIME:
				_dodge_ready = data.weapon_stats()["dodge"]
				_enter(State.IDLE)
				rig.play(&"idle")
		State.HURT:
			if state_time >= _stun:
				_enter(State.IDLE)
				rig.play(&"idle")
		State.FLARE:
			_drive = wish_direction * current_speed() * 0.8
		State.BLOCK:
			pass


func _apply_motion(delta: float) -> void:
	velocity.x = _drive.x + _push.x
	velocity.z = _drive.z + _push.z
	_push *= exp(-7.0 * delta)
	if state != State.SLAM:
		velocity.y = maxf(velocity.y - GRAVITY * delta, -40.0) if not is_on_floor() or velocity.y > 0.0 else -0.5
	move_and_slide()
	var flat := Vector2(global_position.x, global_position.z)
	var limit := arena.radius - 0.6
	if flat.length() > limit:
		flat = flat.normalized() * limit
		global_position.x = flat.x
		global_position.z = flat.y
	if global_position.y < -3.0:
		global_position.y = 0.5


func _update_rig(delta: float) -> void:
	var target := atan2(-facing.x, -facing.z)
	rig.rotation.y = lerp_angle(rig.rotation.y, target, 1.0 - exp(-20.0 * delta))
	var flat_speed := Vector2(_drive.x, _drive.z).length()
	rig.stride = clampf(flat_speed / 6.0, 0.0, 1.0) if state == State.IDLE or state == State.FLARE else 0.0
	rig.airborne = state == State.AIR


func _enter(next: State) -> void:
	state = next
	state_time = 0.0


func current_speed() -> float:
	return move_speed * (0.55 if slow_left > 0.0 else 1.0)


# --- Actions -----------------------------------------------------------------

## The blow being struck.
func move() -> Dictionary:
	return _moves[combo_step]


func last_step() -> int:
	return _moves.size() - 1


func is_finisher() -> bool:
	return combo_step == _moves.size() - 1


## Starts one step of the combo. `windup` adds a readable pause first (enemies use it).
func start_attack(step: int, windup: float = 0.0) -> void:
	combo_step = step % _moves.size()
	_attack_windup = windup
	_attack_length = move()["length"] * data.weapon_stats()["tempo"] * tempo_scale
	_attack_started = false
	_has_fired = false
	_pulse = 0
	_already_hit.clear()
	_enter(State.ATTACK)
	if windup > 0.0:
		rig.play(&"windup")
		rig.telegraph(windup)


func _update_attack() -> void:
	if state_time < _attack_windup:
		return
	var t := state_time - _attack_windup
	if not _attack_started:
		_attack_started = true
		rig.play_attack(combo_step, _attack_length)
		if not _fires():
			AudioManager.play(MoveSet.sound(data, is_finisher()))
	var progress := t / _attack_length
	if progress < FighterRig.STRIKE_TO:
		_drive = facing * float(move()["lunge"]) * float(data.weapon_stats()["lunge"]) * (0.35 if progress < FighterRig.STRIKE_FROM else 1.0)
	var until: float = move().get("until", MoveSet.DEFAULT_UNTIL)
	if progress >= FighterRig.STRIKE_FROM and progress <= until:
		_strike((progress - FighterRig.STRIKE_FROM) / (until - FighterRig.STRIKE_FROM))
	if progress >= 1.0:
		_attack_finished()


## Overridden by the player to chain into the next combo step.
func _attack_finished() -> void:
	_enter(State.IDLE)
	rig.play(&"idle")


## This blow is a shot, not a swing.
func _fires() -> bool:
	return data.shoots() or (data.weapon_model == &"rapier_flintlock" and is_finisher())


## `along` runs from 0 to 1 while the blow can land.
func _strike(along: float) -> void:
	if _fires():
		if not _has_fired:
			_has_fired = true
			_fire()
		return
	var blow := move()
	var hits: int = blow.get("hits", 1)
	var pulse := mini(int(along * hits), hits - 1)
	if pulse != _pulse:
		_pulse = pulse
		_already_hit.clear()
	if blow.get("wave", false) and not _has_fired and along > 0.35:
		_has_fired = true
		_ground_wave(attack_reach() * float(blow.get("reach", 1.0)))
	var stats := data.weapon_stats()
	for target in arena.targets_for(self):
		if _already_hit.has(target):
			continue
		var offset := target.global_position - global_position
		if absf(offset.y) > 2.2 * maxf(1.0, data.scale):
			continue
		offset.y = 0.0
		if not MoveSet.reaches(blow, attack_reach(), facing, offset, _girth_of(target)):
			continue
		_already_hit.append(target)
		var away := direction_to_flat(target.global_position).lerp(facing, 0.5).normalized()
		var last := pulse == hits - 1
		var info := make_hit(blow["damage"] * stats["damage"], away * float(blow["knock"]) * float(stats["knock"]) * (1.0 if last else 0.25))
		info.heavy = blow.get("heavy", false) and last
		info.apply_status = info.heavy
		info.stun = 0.5 if info.heavy else 0.3
		info.lift = blow.get("lift", 0.0)
		deal(target, info)


func _girth_of(target: Node3D) -> float:
	var other := target as Fighter
	return other.body_radius() if other != null else 0.5


func body_radius() -> float:
	return 0.42 * data.scale * data.girth()


## A fist driven into the floor: a ring, dust and a crack of light.
func _ground_wave(radius: float) -> void:
	var at := global_position + facing * 0.5
	at.y = 0.0
	AudioManager.play(&"shockwave")
	Vfx.shockwave(arena.world, at, rig.glow, radius)
	Vfx.burst(arena.world, at + Vector3.UP * 0.2, data.element, 18, 1.1)
	if is_player:
		arena.camera.kick(Vector3.DOWN, 0.22)


## One volley from a gun, bow, deck of cards or catalyst. The third step is the big one.
func _fire() -> void:
	var last := is_finisher()
	var base: float = float(move()["damage"]) * float(data.weapon_stats()["damage"])
	var kind: StringName = &"orb"
	var spread := PackedFloat32Array([0.0])
	match data.weapon_model:
		&"pistols":
			kind = &"bullet"
			spread = PackedFloat32Array([-9.0, -3.0, 3.0, 9.0] if last else [-1.5, 1.5])
		&"rapier_flintlock":
			kind = &"bullet"
			spread = PackedFloat32Array([-6.0, 0.0, 6.0])
		&"rifle":
			kind = &"note"
		&"bow":
			kind = &"arrow"
			spread = PackedFloat32Array([-10.0, 0.0, 10.0] if last else [0.0])
		&"cards":
			kind = &"card"
			spread = PackedFloat32Array([-22.0, -11.0, 0.0, 11.0, 22.0] if last else [-7.0, 0.0, 7.0])
		_:
			if last and is_player:
				_conjure_blast(base)
				return
			spread = PackedFloat32Array([-14.0, 0.0, 14.0] if last else [0.0])
	# Several shots share the damage, but a volley that lands in full is worth a little more.
	var share := base / pow(spread.size(), 0.8)
	var speed := 0.0 if is_player else 10.5
	for i in spread.size():
		var shot := Projectile.launch(self, facing.rotated(Vector3.UP, deg_to_rad(spread[i])), speed, share, kind, rig.muzzle(i % 2 == 1))
		shot.heavy = last
		shot.knock = float(move()["knock"]) * float(data.weapon_stats()["knock"])
	AudioManager.play(&"shot_heavy" if data.weapon_model == &"rapier_flintlock" else MoveSet.sound(data, last))


## The arcane finisher: magic erupts under the nearest foe ahead, or a few steps in front.
func _conjure_blast(multiplier: float) -> void:
	var at := global_position + facing * 3.6
	var nearest := CharacterData.SHOT_RANGE
	for enemy in arena.fighters_against(self):
		var distance := flat_distance_to(enemy.global_position)
		if distance < nearest and facing.dot(direction_to_flat(enemy.global_position)) > 0.3:
			nearest = distance
			at = enemy.global_position
	at.y = 0.0
	var radius := 2.7
	Vfx.ring(arena.world, at, rig.glow, radius)
	Vfx.pillar(arena.world, at, rig.glow, 0.9, 0.4)
	Vfx.burst(arena.world, at + Vector3.UP * 0.6, data.element, 22, 1.4)
	AudioManager.play(&"cast_heavy")
	for enemy in arena.fighters_against(self):
		var offset := enemy.global_position - at
		offset.y = 0.0
		if offset.length() < radius + 0.4:
			var info := make_hit(multiplier, (offset.normalized() if offset.length() > 0.1 else facing) * 9.0 + Vector3.UP * 2.0)
			info.heavy = true
			info.apply_status = true
			info.stun = 0.5
			deal(enemy, info)


func make_hit(multiplier: float, knockback: Vector3) -> HitInfo:
	return HitInfo.create(power * multiplier, knockback, self, data.element)


func deal(target: Node3D, info: HitInfo) -> void:
	var landed: bool = target.call(&"receive_hit", info)
	if landed:
		hit_landed.emit(target, info.damage, info.heavy)


func start_jump() -> void:
	velocity.y = JUMP_SPEED
	_enter(State.AIR)
	rig.play(&"idle")
	AudioManager.play(&"jump")


func start_slam() -> void:
	_enter(State.SLAM)
	rig.play(&"slam")
	AudioManager.play(MoveSet.sound(data, true) if not data.shoots() else &"swing_great_heavy")


func _land_slam() -> void:
	_enter(State.HURT)
	_stun = 0.22
	rig.play(&"slam")
	AudioManager.play(&"slam")
	Vfx.shockwave(arena.world, global_position, rig.glow, SLAM_RADIUS)
	Vfx.burst(arena.world, global_position + Vector3.UP * 0.3, data.element, 26, 1.2)
	arena.camera.kick(Vector3.DOWN, 0.35)
	hit_around(global_position, SLAM_RADIUS, 1.6, 9.0, true)


func start_dodge(direction: Vector3) -> void:
	if direction.length_squared() > 0.01:
		face(direction)
	_enter(State.DODGE)
	invulnerable = maxf(invulnerable, DODGE_TIME * 0.85)
	rig.play(&"dodge", DODGE_TIME)
	AudioManager.play(&"dodge")
	rig.leave_afterimages(DODGE_TIME)


func start_block() -> void:
	_enter(State.BLOCK)
	rig.play(&"block")


func can_dodge() -> bool:
	return _dodge_ready <= 0.0


## Hits every opponent and prop inside a circle.
func hit_around(center: Vector3, radius: float, multiplier: float, knock: float, heavy: bool) -> int:
	var count := 0
	for target in arena.targets_for(self):
		var offset := target.global_position - center
		offset.y = 0.0
		if offset.length() > radius + 0.4:
			continue
		var away := offset.normalized() if offset.length_squared() > 0.01 else facing
		var info := make_hit(multiplier, away * knock)
		info.heavy = heavy
		info.apply_status = heavy
		info.stun = 0.45 if heavy else 0.25
		deal(target, info)
		count += 1
	return count


# --- Being hit ---------------------------------------------------------------

func receive_hit(info: HitInfo) -> bool:
	if state == State.OUT or invulnerable > 0.0:
		return false
	var toward := direction_to_flat(info.origin)
	if state == State.BLOCK and not info.unblockable and facing.dot(toward) > -0.2:
		_block_hit(info, toward)
		return false
	var damage := info.damage * 100.0 / (100.0 + maxf(0.0, defense))
	info.damage = damage
	_take(damage, info.heavy)
	_push += info.knockback * knock_factor()
	rig.flash()
	Vfx.impact(arena.world, global_position + Vector3.UP * 1.0 * data.scale + toward * 0.35 * data.girth(), info.element, -toward, info.heavy)
	AudioManager.play(StringName(info.sound + "_heavy") if info.heavy else info.sound)
	if info.apply_status and is_instance_valid(info.source):
		_apply_status(info)
	if health <= 0.0:
		_go_out(info)
		return true
	if should_flinch(info):
		_stun = info.stun
		_enter(State.HURT)
		rig.play(&"hurt" if info.stun < 0.7 else &"stunned", minf(info.stun, 0.5))
		face(toward)
		if info.lift > 0.0 and knock_factor() > 0.7:
			velocity.y = info.lift
			_stun = maxf(_stun, info.lift / GRAVITY * 2.0 + 0.1)
			AudioManager.play(&"launch")
	return true


func _block_hit(info: HitInfo, toward: Vector3) -> void:
	face(toward)
	if state_time <= PARRY_WINDOW:
		AudioManager.play(&"parry")
		Vfx.ring(arena.world, global_position, Color.WHITE, 2.2, 0.3)
		Vfx.number(arena.world, rig.head_position(), tr("PARRY"), Color("fff0c2"), true)
		_on_parry(info)
		return
	AudioManager.play(&"block")
	_push += info.knockback * 0.35
	_take(info.damage * 0.2 * 100.0 / (100.0 + maxf(0.0, defense)), false)
	Vfx.burst(arena.world, global_position + facing * 0.6 + Vector3.UP, ElementLibrary.Element.BRASS, 6, 0.7)
	if health <= 0.0:
		_go_out(info)


## Overridden by the player to reward good timing.
func _on_parry(info: HitInfo) -> void:
	if is_instance_valid(info.source) and info.source.flat_distance_to(global_position) < 5.0:
		info.source.stagger(1.1)


func stagger(seconds: float) -> void:
	if state == State.OUT or invulnerable > 0.0:
		return
	_stun = seconds
	_enter(State.HURT)
	rig.play(&"stunned")


func should_flinch(_info: HitInfo) -> bool:
	return state != State.FLARE


func knock_factor() -> float:
	return 1.0 / maxf(0.6, data.scale * data.girth())


func _take(damage: float, heavy: bool) -> void:
	health = maxf(0.0, health - damage)
	health_changed.emit(health, max_health)
	Vfx.number(arena.world, rig.head_position(), str(maxi(1, roundi(damage))), Color("ff8a70") if is_player else Color("fff0c2"), heavy)


func heal(amount: float) -> void:
	if state == State.OUT:
		return
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)


func _go_out(info: HitInfo) -> void:
	_enter(State.OUT)
	_drive = Vector3.ZERO
	_push = info.knockback * 1.4
	velocity.y = 4.0
	collision_layer = 0
	collision_mask = LAYER_WORLD
	rig.airborne = false
	rig.stride = 0.0
	rig.play(&"ko", 1.0)
	knocked_out.emit(self)


# --- Elemental statuses ------------------------------------------------------

func _apply_status(info: HitInfo) -> void:
	var source := info.source
	match ElementLibrary.status(info.element):
		ElementLibrary.Status.BURN:
			_burn_left = 2.0
			_burn_tick = 0.5
			_burn_damage = source.power * 0.22
			_burn_source = source
		ElementLibrary.Status.SLOW:
			slow_left = 2.2
		ElementLibrary.Status.CHAIN:
			_chain_from(source)
		ElementLibrary.Status.STAGGER:
			info.stun += 0.45
		ElementLibrary.Status.DRAIN:
			source.heal(info.damage * 0.18)
		ElementLibrary.Status.PUSH:
			_push += info.knockback * 0.55 * knock_factor()
		ElementLibrary.Status.KINDLE:
			source.gain_flare(3.0)


## Overridden by the player.
func gain_flare(_amount: float) -> void:
	pass


func _chain_from(source: Fighter) -> void:
	var jumps := 0
	for other in arena.fighters_against(source):
		if other == self or other.flat_distance_to(global_position) > 5.0:
			continue
		Vfx.arc(arena.world, global_position + Vector3.UP, other.global_position + Vector3.UP, source.rig.glow)
		# A bare hit without status, so an arc can never set off another arc.
		var info := source.make_hit(0.45, Vector3.ZERO)
		info.stun = 0.25
		other.receive_hit(info)
		jumps += 1
		if jumps >= 2:
			break


func _tick_status(delta: float) -> void:
	slow_left = maxf(0.0, slow_left - delta)
	if _burn_left <= 0.0 or state == State.OUT:
		return
	_burn_left -= delta
	_burn_tick -= delta
	if _burn_tick > 0.0:
		return
	_burn_tick = 0.5
	Vfx.burst(arena.world, global_position + Vector3.UP * 0.8, ElementLibrary.Element.FLAME, 5, 0.6)
	_take(_burn_damage, false)
	if health <= 0.0:
		_go_out(HitInfo.create(0.0, Vector3.ZERO, _burn_source if is_instance_valid(_burn_source) else null, ElementLibrary.Element.FLAME))
