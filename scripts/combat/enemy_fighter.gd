class_name EnemyFighter
extends Fighter
## AI opponent. Closes in, circles while waiting its turn, winds up in plain sight, strikes,
## then backs off. Champions mix in the telegraphed patterns listed in their CharacterData.

enum Plan { ARRIVE, APPROACH, CIRCLE, ATTACK, PATTERN, RECOVER }

var plan: Plan = Plan.ARRIVE
var health_scale: float = 1.0
var power_scale: float = 1.0
var glim_value: int = 6
## What this fighter counts as here. The Endless Dojo turns heroes and rivals into bosses.
var rank: int = CharacterData.Role.MINION
var behaviour: int = CharacterData.Behaviour.BRAWLER
var patterns: PackedStringArray = PackedStringArray()
var affixes: Array[int] = []
var speed_scale: float = 1.0
## 0 to 1: shorter wind-ups and rests, and more enemies attacking at once.
var aggression: float = 0.0

var _plan_time: float = 0.0
var _plan_length: float = 0.6
var _side: float = 1.0
var _combo_goal: int = 1
var _strings_since_pattern: int = 0
var _pattern_index: int = 0
var _pattern_serial: int = 0
var _enraged: bool = false
var _stuck_time: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _poise: float = 0.0
var _storm_left: float = 0.0
var _flanker: bool = false

const STORM_INTERVAL := 5.0
## Patterns a borrowed boss may use, by what its weapon is good at.
## Plain arrays on purpose: Godot 4.3 does not convert literals nested in a constant.
const _BORROWED: Array[Array] = [
	["charge", "slam", "cross"], ["slam", "ring", "charge"], ["charge", "hunt", "cross"], ["volley", "hunt", "cross"],
	["volley", "ring", "hunt"], ["slam", "charge", "ring"], ["ring", "cross", "charge"], ["charge", "cross", "slam"],
]


## Call after setup() and before the fighter enters the tree.
func cast_as(new_rank: int, traits: Array) -> void:
	rank = data.role if new_rank < 0 else new_rank
	behaviour = data.behaviour
	patterns = data.patterns
	affixes.assign(traits)
	if rank == CharacterData.Role.BOSS:
		behaviour = CharacterData.Behaviour.BOSS
		if patterns.is_empty():
			patterns = PackedStringArray(_BORROWED[data.weapon_type()])
	elif rank == CharacterData.Role.RIVAL:
		behaviour = CharacterData.Behaviour.DUELIST
	_flanker = rank == CharacterData.Role.MINION and EndlessWaves.squad_of(data) == EndlessWaves.Squad.FLANKERS


func _ready() -> void:
	super()
	_side = 1.0 if randf() < 0.5 else -1.0
	_plan_length = randf_range(0.45, 0.8)
	if rank == CharacterData.Role.MINION:
		tempo_scale = 1.25
	elif rank == CharacterData.Role.RIVAL:
		tempo_scale = 1.1
	else:
		tempo_scale = 1.15
	tempo_scale *= 1.0 - 0.14 * aggression
	if affixes.has(BossAffix.Kind.FRENZIED):
		tempo_scale *= 0.76
	for kind in affixes:
		Vfx.aura(self, BossAffix.element(kind), 14)
	_storm_left = STORM_INTERVAL * 0.7
	Vfx.pillar(arena.world, global_position, rig.glow, 0.7 * data.scale)


func _apply_bonuses() -> void:
	match rank:
		CharacterData.Role.RIVAL:
			max_health *= 2.4
			power *= 0.62
			move_speed *= 0.82
		CharacterData.Role.BOSS:
			max_health *= 3.9
			power *= 0.62
			move_speed *= 0.72
			# Heroes and rivals are built lighter than the champions.
			if data.role != CharacterData.Role.BOSS:
				max_health *= 1.35
				defense += 6.0
	max_health *= health_scale
	power *= power_scale
	move_speed *= speed_scale * (1.0 + 0.18 * float(_flanker))
	if affixes.has(BossAffix.Kind.IRONCLAD):
		max_health *= 1.4
		defense += 10.0
	if affixes.has(BossAffix.Kind.FRENZIED):
		move_speed *= 1.15


func is_heavyweight() -> bool:
	return rank == CharacterData.Role.BOSS or behaviour == CharacterData.Behaviour.BRUTE


## Big enemies shrug off light blows; anyone can be interrupted once their poise is gone.
func should_flinch(info: HitInfo) -> bool:
	if state == State.FLARE:
		return false
	if not is_heavyweight() and rank != CharacterData.Role.RIVAL:
		return true
	_poise += info.damage * (1.6 if info.heavy else 1.0)
	var limit := max_health * (0.16 if rank == CharacterData.Role.BOSS else 0.2)
	if affixes.has(BossAffix.Kind.IRONCLAD):
		limit *= 1.9
	if _poise < limit:
		return false
	_poise = 0.0
	info.stun = maxf(info.stun, 0.7)
	return true


func knock_factor() -> float:
	return super() * (0.25 if rank == CharacterData.Role.BOSS else (0.5 if is_heavyweight() else 1.0))


func receive_hit(info: HitInfo) -> bool:
	var landed := super(info)
	if landed and state == State.HURT:
		_set_plan(Plan.RECOVER, 0.25)
	if landed and rank == CharacterData.Role.BOSS and not _enraged and health < max_health * 0.5 and state != State.OUT:
		_enrage()
	return landed


func _enrage() -> void:
	_enraged = true
	tempo_scale *= 0.85
	move_speed *= 1.2
	_strings_since_pattern = 99
	Vfx.ring(arena.world, global_position, rig.glow, 6.0, 0.6)
	Vfx.aura(self, data.element, 30)
	AudioManager.play(&"warn")
	arena.announce(tr("%s burns brighter!") % tr(data.display_name))


func _set_plan(next: Plan, length: float) -> void:
	plan = next
	_plan_time = 0.0
	_plan_length = length


func _think(delta: float) -> void:
	_plan_time += delta
	wish_direction = Vector3.ZERO
	if state == State.HURT:
		return
	var target := arena.player
	if target == null or target.is_out():
		if state == State.IDLE and rig.current() != &"cheer":
			rig.play(&"cheer")
		return
	var distance := flat_distance_to(target.global_position)
	if affixes.has(BossAffix.Kind.STORM_CHARGED):
		_tick_storm(target, delta)
	match plan:
		Plan.ARRIVE:
			if _plan_time > _plan_length:
				_set_plan(Plan.APPROACH, 6.0)
		Plan.APPROACH:
			_think_approach(target, distance, delta)
		Plan.CIRCLE:
			_think_circle(target, distance)
		Plan.ATTACK:
			if state == State.IDLE:
				_set_plan(Plan.RECOVER, _recover_time())
			elif state == State.ATTACK and state_time < _attack_windup * 0.8:
				face(direction_to_flat(target.global_position))
		Plan.PATTERN:
			# Patterns run in State.FLARE. Finding ourselves idle means one was broken by a parry.
			if state == State.IDLE:
				_set_plan(Plan.RECOVER, 0.4)
		Plan.RECOVER:
			if state == State.IDLE:
				face(direction_to_flat(target.global_position))
				if distance < 3.0 and rank != CharacterData.Role.BOSS:
					wish_direction = -direction_to_flat(target.global_position) * 0.55
			if _plan_time > _plan_length and state == State.IDLE:
				_set_plan(Plan.CIRCLE if randf() < 0.5 else Plan.APPROACH, randf_range(0.6, 1.6))


func _recover_time() -> float:
	var base := randf_range(0.7, 1.3)
	if rank == CharacterData.Role.RIVAL:
		base *= 0.75
	elif rank == CharacterData.Role.BOSS:
		base *= 0.8
	if affixes.has(BossAffix.Kind.FRENZIED):
		base *= 0.55
	return base * (0.7 if _enraged else 1.0) * (1.0 - 0.4 * aggression)


func _think_approach(target: Fighter, distance: float, delta: float) -> void:
	if state != State.IDLE:
		return
	if rank == CharacterData.Role.BOSS and _strings_since_pattern >= 2 and not patterns.is_empty():
		_start_pattern()
		return
	var slinger := behaviour == CharacterData.Behaviour.SLINGER
	var strike_range := 9.0 if slinger else (6.5 if data.shoots() else attack_reach() * 0.85 + 0.5)
	if distance <= strike_range:
		if not arena.may_attack(self):
			_set_plan(Plan.CIRCLE, randf_range(0.6, 1.4))
			return
		face(direction_to_flat(target.global_position))
		if slinger:
			_start_throw()
		else:
			_start_string()
		return
	var inward := direction_to_flat(target.global_position)
	if _flanker and distance < 7.0:
		# Swing wide towards the player's back instead of running into the blade.
		var exposed := target.facing.dot(-inward)
		if exposed > 0.1:
			inward = (inward + inward.cross(Vector3.UP) * _side * 1.5 * exposed).normalized()
	wish_direction = (inward + _separation()).normalized()
	_break_through(delta)


func _think_circle(target: Fighter, distance: float) -> void:
	if state != State.IDLE:
		return
	var inward := direction_to_flat(target.global_position)
	var keep := 8.0 if behaviour == CharacterData.Behaviour.SLINGER else (5.6 if data.shoots() else 4.2)
	var sideways := inward.cross(Vector3.UP) * _side
	wish_direction = (sideways + inward * clampf((distance - keep) * 0.5, -1.0, 1.0) + _separation()).limit_length(1.0) * 0.6
	if _plan_time > _plan_length:
		if randf() < 0.3:
			_side = -_side
		_set_plan(Plan.APPROACH, 6.0)


## Attacks whatever prop is in the way if walking has got us nowhere.
func _break_through(delta: float) -> void:
	if global_position.distance_to(_last_position) < current_speed() * delta * 0.3:
		_stuck_time += delta
	else:
		_stuck_time = 0.0
	_last_position = global_position
	if _stuck_time > 0.4:
		_stuck_time = 0.0
		face(wish_direction)
		start_attack(last_step(), 0.2)
		_set_plan(Plan.ATTACK, 1.0)


func _separation() -> Vector3:
	var push := Vector3.ZERO
	for other in arena.enemies:
		if other == self or not is_instance_valid(other):
			continue
		var offset := global_position - other.global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > 0.01 and distance < 1.9:
			push += offset / distance * (1.9 - distance) * 0.7
	return push


func _haste() -> float:
	return (1.0 - 0.22 * aggression) * (0.85 if affixes.has(BossAffix.Kind.FRENZIED) else 1.0)


## Lightning on the player and around the boss, always marked in advance.
func _tick_storm(target: Fighter, delta: float) -> void:
	_storm_left -= delta
	if _storm_left > 0.0:
		return
	_storm_left = STORM_INTERVAL * randf_range(0.85, 1.2)
	AudioManager.play(&"thunder")
	var hurt := power * 1.1
	DangerZone.place_neutral(arena, target.global_position, 1.9, 1.0, hurt, ElementLibrary.Element.STORM)
	var turn := randf() * TAU
	for i in 4:
		var angle := turn + TAU * i / 4.0
		DangerZone.place_neutral(arena, global_position + Vector3(sin(angle), 0, cos(angle)) * randf_range(2.6, 4.2), 1.6, 1.15, hurt, ElementLibrary.Element.STORM)


# --- Melee strings and throws ------------------------------------------------

func _start_string() -> void:
	_set_plan(Plan.ATTACK, 3.0)
	_strings_since_pattern += 1
	match behaviour:
		CharacterData.Behaviour.BRUTE:
			_combo_goal = 1
			start_attack(last_step(), 0.85 * _haste())
		CharacterData.Behaviour.DUELIST:
			_combo_goal = _moves.size()
			start_attack(0, 0.42 * _haste())
		CharacterData.Behaviour.BOSS:
			_combo_goal = _moves.size() if randf() < 0.65 else 2
			start_attack(0, (0.5 if _enraged else 0.62) * _haste())
		_:
			_combo_goal = 1 if randf() < 0.6 else 2
			start_attack(0, 0.55 * _haste())


func _attack_finished() -> void:
	if behaviour != CharacterData.Behaviour.BRUTE and combo_step + 1 < _combo_goal:
		face(direction_to_flat(arena.player.global_position))
		start_attack(combo_step + 1, 0.12)
		return
	super()


func _start_throw() -> void:
	_pattern_serial += 1
	_set_plan(Plan.PATTERN, 2.0)
	_enter(State.FLARE)
	rig.play(&"windup")
	rig.telegraph(0.7)
	_run_throw()


func _run_throw() -> void:
	if not await _pause(0.7):
		return
	face(direction_to_flat(arena.player.global_position))
	rig.play_attack(0, 0.4)
	AudioManager.play(MoveSet.sound(data, false))
	Projectile.launch(self, facing, 9.5, 1.1)
	if not await _pause(0.4):
		return
	_end_pattern(randf_range(1.2, 2.2))


# --- Champion patterns -------------------------------------------------------
# Every pattern is a short coroutine. _pause() returns false if the enemy was
# knocked out, staggered or removed in the meantime, and the pattern stops there.

func _start_pattern() -> void:
	_strings_since_pattern = 0
	_pattern_serial += 1
	var pattern := patterns[_pattern_index % patterns.size()]
	_pattern_index += 1
	_set_plan(Plan.PATTERN, 8.0)
	_enter(State.FLARE)
	AudioManager.play(&"warn")
	match pattern:
		"slam": _pattern_slam()
		"volley": _pattern_volley()
		"ring": _pattern_ring()
		"hunt": _pattern_hunt()
		"charge": _pattern_charge()
		"summon": _pattern_summon()
		_: _pattern_cross()


func _pause(seconds: float) -> bool:
	var serial := _pattern_serial
	await get_tree().create_timer(seconds, false, true).timeout
	return is_inside_tree() and serial == _pattern_serial and state == State.FLARE and not arena.player.is_out()


func _end_pattern(rest: float) -> void:
	if state == State.FLARE:
		_enter(State.IDLE)
		rig.play(&"idle")
	_set_plan(Plan.RECOVER, rest)


func _pattern_slam() -> void:
	for i in 3 if _enraged else 2:
		rig.play(&"cast")
		rig.telegraph(0.8)
		var spot := arena.player.global_position
		DangerZone.place(self, spot, 3.2, 0.85, 1.7)
		if not await _pause(0.45):
			return
		velocity.y = 13.0
		_push = (spot - global_position) * 2.6
		_push.y = 0.0
		if not await _pause(0.4):
			return
		velocity.y = -25.0
		rig.play(&"slam")
		arena.camera.shake(0.4)
		if not await _pause(0.5):
			return
	_end_pattern(1.4)


func _pattern_volley() -> void:
	for wave in 3 if _enraged else 2:
		rig.play(&"windup")
		rig.telegraph(0.55)
		face(direction_to_flat(arena.player.global_position))
		if not await _pause(0.55):
			return
		face(direction_to_flat(arena.player.global_position))
		rig.play_attack(1, 0.4)
		AudioManager.play(MoveSet.sound(data, true))
		var spread := 5 + wave
		for i in spread:
			var angle := deg_to_rad((i - (spread - 1) * 0.5) * 16.0)
			Projectile.launch(self, facing.rotated(Vector3.UP, angle), 8.5, 0.95)
		if not await _pause(0.45):
			return
	_end_pattern(1.2)


func _pattern_ring() -> void:
	rig.play(&"channel")
	for wave in 3:
		rig.telegraph(0.7)
		var radius := 3.0 + wave * 3.6
		var count := 6 + wave * 5
		for i in count:
			var angle := TAU * i / count + wave * 0.3
			DangerZone.place(self, global_position + Vector3(sin(angle), 0, cos(angle)) * radius, 1.5, 0.95, 1.2)
		if not await _pause(0.6):
			return
	if not await _pause(0.6):
		return
	_end_pattern(1.3)


func _pattern_hunt() -> void:
	rig.play(&"cast")
	for i in 7 if _enraged else 5:
		var lead := arena.player.global_position + arena.player.velocity * 0.25
		DangerZone.place(self, lead, 1.9, 0.75, 1.2)
		if not await _pause(0.42):
			return
	if not await _pause(0.5):
		return
	_end_pattern(1.3)


func _pattern_charge() -> void:
	for i in 3 if _enraged else 2:
		rig.play(&"windup")
		rig.telegraph(0.65)
		face(direction_to_flat(arena.player.global_position))
		if not await _pause(0.65):
			return
		_already_hit.clear()
		rig.play(&"channel")
		AudioManager.play(&"dodge")
		_push = facing * 34.0
		for tick in 8:
			if flat_distance_to(arena.player.global_position) < 1.5 * data.scale and not _already_hit.has(arena.player):
				_already_hit.append(arena.player)
				var info := make_hit(1.6, facing * 13.0)
				info.heavy = true
				deal(arena.player, info)
			Vfx.burst(arena.world, global_position + Vector3.UP * 0.5, data.element, 5, 0.6)
			if not await _pause(0.06):
				return
		if not await _pause(0.35):
			return
	_end_pattern(1.3)


func _pattern_summon() -> void:
	rig.play(&"cast")
	rig.telegraph(0.9)
	if not await _pause(0.9):
		return
	if arena.enemies.size() < 5:
		arena.summon_minions(self, 3 if _enraged else 2)
	Vfx.ring(arena.world, global_position, rig.glow, 5.0, 0.5)
	_end_pattern(1.6)


func _pattern_cross() -> void:
	rig.play(&"channel")
	for wave in 2:
		rig.telegraph(0.8)
		var tilt := arena.player.global_position - global_position
		var base := atan2(tilt.x, tilt.z) + wave * PI * 0.25
		for arm in 4:
			for step in range(1, 7):
				var angle := base + arm * PI * 0.5
				DangerZone.place(self, global_position + Vector3(sin(angle), 0, cos(angle)) * step * 2.4, 1.35, 0.8 + step * 0.05, 1.3)
		if not await _pause(0.95):
			return
	if not await _pause(0.4):
		return
	_end_pattern(1.2)
