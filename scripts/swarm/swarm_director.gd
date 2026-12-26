class_name SwarmDirector
extends WaveDirector
## The clock of an Abyssal Swarm run. Ten waves of 42 seconds, each with more and other foes than
## the last; elites with chests in between, a champion of the Nights at the end of every second
## wave, and one last great shadow once the clock runs out.

const WAVES := 10
const WAVE_TIME := 42.0
const ELITE_TIME := 24.0

## Which kinds come, by wave: weights in the order of SwarmModel.Kind.
const MIX: Array[Array] = [
	[1.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[1.0, 0.8, 0.0, 0.0, 0.0, 0.0],
	[1.0, 0.5, 0.4, 0.0, 0.0, 0.0],
	[0.8, 1.0, 0.3, 0.3, 0.0, 0.0],
	[0.8, 0.5, 0.5, 0.4, 0.25, 0.0],
	[0.6, 1.2, 0.5, 0.4, 0.25, 0.08],
	[0.6, 0.6, 0.8, 0.5, 0.3, 0.14],
	[0.5, 1.2, 0.6, 0.6, 0.3, 0.2],
	[0.5, 0.8, 0.9, 0.7, 0.35, 0.25],
	[0.6, 1.0, 1.0, 0.7, 0.4, 0.3],
]
## How many are on the field at once.
const CROWD: Array[int] = [20, 28, 38, 48, 58, 70, 82, 94, 106, 118]

var time: float = 0.0
var last_stand: bool = false
## An endless run never reaches the last stand: the waves keep coming until the player falls.
## (The plan generator on the wave director is already called `endless`, so this one is `restless`.)
var restless: bool = false

var _swarm: SwarmArena
var _spawn_rest: float = 0.0
var _elite_left: float = ELITE_TIME
var _ring_left: float = 34.0
var _guests: Array[StringName] = []
var _great_one: EnemyFighter


func setup(arena: Arena) -> void:
	_arena = arena
	_swarm = arena as SwarmArena
	restless = Game.mode == Game.Mode.SWARM and Game.swarm_endless
	minion_pool = arena.chapter.minions
	var own := arena.player.data.id
	for chapter in Roster.chapters:
		for id: StringName in [StringName(chapter.rival), StringName(chapter.champion)]:
			if id != own and not id in _guests:
				_guests.append(id)
	_guests.shuffle()


## Sculpts the next champion. The arena calls this while a draft holds the fight anyway.
func prepare_guest() -> void:
	# Somebody who chose at once is fighting again: leave it to the next draft.
	if not get_tree().paused:
		return
	FighterRig.prepare(Roster.character(_guests.back()))


func start() -> void:
	fighting = true
	_begin_wave(1)


func total_waves() -> int:
	return WAVES


func waiting() -> int:
	return 0


## How tough the crowd is in a wave.
static func strength(number: int) -> Dictionary:
	var n := number - 1
	return {"health": 1.0 + 0.28 * n + 0.045 * n * n, "power": 1.0 + 0.085 * n, "speed": 1.0 + 0.022 * n}


func most_on_field() -> int:
	return roundi(CROWD[clampi(wave, 1, WAVES) - 1] * (1.0 if Game.is_high_quality() else 0.72))


## How many waves an endless run has survived, for the HUD.
func waves_survived() -> int:
	return wave


func _begin_wave(number: int) -> void:
	wave = number
	var scales := strength(number)
	_swarm.crowd.health_scale = scales["health"]
	_swarm.crowd.power_scale = scales["power"]
	_swarm.crowd.speed_scale = scales["speed"]
	_arena.announce(tr("Wave %d") % number, "The Mirror cracks open." if number == 1 else "")
	AudioManager.play(&"wave")
	round_changed.emit(number, 0 if restless else WAVES, "")


func _physics_process(delta: float) -> void:
	if not fighting or _stopped:
		return
	time += delta
	if not last_stand:
		if not restless and time >= WAVES * WAVE_TIME:
			_begin_last_stand()
		elif int(time / WAVE_TIME) + 1 > wave:
			_begin_wave(int(time / WAVE_TIME) + 1)
			if wave % 2 == 1 and wave > 1:
				_send_champion(CharacterData.Role.RIVAL)
	elif not is_instance_valid(_great_one) or _great_one.is_out():
		_arena.finish(true)
		return
	_tick_elites(delta)
	_spawn_rest -= delta
	if _spawn_rest > 0.0:
		return
	_spawn_rest = 0.22
	var missing := most_on_field() * (0.6 if last_stand else 1.0) - _swarm.crowd.foes.size()
	for i in mini(5, ceili(missing * 0.2)) if missing > 0.0 else 0:
		_swarm.crowd.spawn(_any_kind(), spot_ahead())


func _any_kind() -> SwarmModel.Kind:
	var weights := MIX[clampi(wave, 1, WAVES) - 1]
	var whole := 0.0
	for weight: float in weights:
		whole += weight
	var mark := randf() * whole
	for kind in weights.size():
		mark -= float(weights[kind])
		if mark <= 0.0:
			return kind as SwarmModel.Kind
	return SwarmModel.Kind.INKLING


## Just outside the picture, a little more often in the direction the player is going.
func spot_ahead() -> Vector3:
	var player := _arena.player
	var turn := randf() * TAU
	if player.wish_direction.length_squared() > 0.1 and randf() < 0.45:
		turn = atan2(player.wish_direction.x, player.wish_direction.z) + randf_range(-0.9, 0.9)
	for attempt in 6:
		var spot := player.global_position + Vector3(sin(turn), 0, cos(turn)) * randf_range(12.0, 17.5)
		spot.y = 0.0
		if spot.length() < _arena.radius - 1.5:
			return spot
		turn += TAU / 6.0
	return (player.global_position * 0.3).limit_length(8.0)


## An oversized one with a chest every now and then, and sometimes a whole ring at once.
func _tick_elites(delta: float) -> void:
	_elite_left -= delta
	if _elite_left <= 0.0:
		_elite_left = ELITE_TIME * randf_range(0.9, 1.2)
		var kind := _any_kind()
		if wave < 5 and kind == SwarmModel.Kind.TIN_RAT:
			kind = SwarmModel.Kind.INKLING
		if _swarm.crowd.spawn(kind, spot_ahead(), true) != null:
			_arena.announce("An Unbroken One approaches", "It is carrying a relic chest.")
			AudioManager.play(&"warn")
	_ring_left -= delta
	if _ring_left <= 0.0 and wave >= 2 and not last_stand:
		_ring_left = randf_range(30.0, 42.0)
		var many := 12 + wave
		for i in many:
			var turn := TAU * i / many
			var spot := _arena.player.global_position + Vector3(sin(turn), 0, cos(turn)) * 9.0
			if spot.length() < _arena.radius - 1.0:
				_swarm.crowd.spawn(SwarmModel.Kind.INKLING if wave < 6 else SwarmModel.Kind.HOLLOW_DOLL, spot)
		AudioManager.play(&"warn")


## One of the Nights' fighters, drawn in by the Mirror.
func _send_champion(rank: int) -> EnemyFighter:
	var id: StringName = _guests.pop_back()
	if _guests.is_empty():
		_guests.append(id)
	var scales := strength(wave)
	var affixes: Array = []
	if rank == CharacterData.Role.BOSS:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		affixes = BossAffix.roll(rng, 2)
	return _arena.spawn_enemy(id, (0.9 if rank == CharacterData.Role.RIVAL else 1.5) * float(scales["health"]), 0.8 * float(scales["power"]), spot_ahead().move_toward(_arena.player.global_position, 4.0) + Vector3.UP * 0.1, rank, affixes)


func _begin_last_stand() -> void:
	last_stand = true
	_arena.announce("The Mirror itself", "Break its champion and the night is yours.")
	_great_one = _send_champion(CharacterData.Role.BOSS)
