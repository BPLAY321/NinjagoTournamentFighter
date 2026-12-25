class_name WaveDirector
extends Node
## Feeds enemies into the arena. Tournament Nights are a fixed three-round bracket;
## the Endless Dojo asks EndlessWaves for a new, harder wave every time the last one falls.

signal round_changed(round_number: int, total: int, title: String)

const MAX_ON_FLOOR := 6
const BOSS_GAP := 1.4
const SPAWN_GAP := 0.55

var wave: int = 0
var fighting: bool = false
## Which minions a champion may summon.
var minion_pool: PackedStringArray = PackedStringArray()

var _arena: Arena
var _waves: Array[Dictionary] = []
var _queue: Array[Dictionary] = []
var _on_floor: int = MAX_ON_FLOOR
var _entry: int = 0
var _sent: int = 0
var _squad_size: int = 0
## Extra walking speed and eagerness of the current wave; Nights leave both alone.
var speed_scale: float = 1.0
var aggression: float = 0.0
var endless: EndlessWaves
var _health_scale: float = 1.0
var _power_scale: float = 1.0
var _spawn_left: float = 0.0
var _stopped: bool = false


func setup(arena: Arena) -> void:
	_arena = arena
	minion_pool = arena.chapter.minions
	if Game.mode == Game.Mode.TOURNAMENT:
		_waves = bracket_for(arena.chapter)
		for plan in _waves:
			_prepare(plan["foes"])
	else:
		endless = EndlessWaves.new()


## Has everybody of a wave sculpted before they are needed.
func _prepare(foes: Array) -> void:
	for foe: Variant in foes:
		FighterRig.prepare(Roster.character(StringName(foe["id"] if foe is Dictionary else foe)))


func start() -> void:
	_next_wave(1.6)


func stop() -> void:
	_stopped = true
	fighting = false
	_queue.clear()


func waiting() -> int:
	return _queue.size()


func total_waves() -> int:
	return _waves.size() if Game.mode == Game.Mode.TOURNAMENT else 0


## Foes grow tougher night by night, but the curve flattens at the end of the run:
## thirty-two Nights of steady growth would leave the last champion untouchable.
static func tournament_scale(chapter_number: int) -> Dictionary:
	return {
		"health": minf(1.0 + 0.11 * (chapter_number - 1), 3.6),
		"power": minf(1.0 + 0.045 * (chapter_number - 1), 2.2),
	}


## The bracket for one Night: the gang, the rival with an escort, then the champion.
static func bracket_for(chapter: ChapterData) -> Array[Dictionary]:
	var first := StringName(chapter.minions[0])
	var second := StringName(chapter.minions[1])
	var rival := Roster.character(chapter.rival)
	var champion := Roster.character(chapter.champion)
	var gang := rival.faction
	# A milestone Night ends with two champions in the ring at once.
	var final: Array = [chapter.champion]
	var detail := champion.display_name
	if chapter.has_twin():
		final.append(chapter.twin_champion)
		# Static, so the whole-project translation call rather than tr().
		detail = TranslationServer.translate("%s and %s") % [
			champion.display_name, Roster.character(chapter.twin_champion).display_name]
	return [
		{"round": 1, "title": "Round 1", "detail": gang, "foes": [first, first, first, first]},
		{"round": 1, "title": "", "detail": "", "foes": [first, second, first, second, first, first]},
		{"round": 2, "title": "Round 2", "detail": rival.display_name, "foes": [chapter.rival, first, second]},
		{"round": 3, "title": "Final", "detail": detail, "foes": final},
	]


func _next_wave(delay: float) -> void:
	wave += 1
	fighting = false
	var plan: Dictionary
	if Game.mode == Game.Mode.TOURNAMENT:
		if wave > _waves.size():
			wave = _waves.size()
			_arena.finish(true)
			return
		plan = _waves[wave - 1]
		var scales := tournament_scale(_arena.chapter.number)
		_health_scale = scales["health"]
		_power_scale = scales["power"]
	else:
		plan = endless.write(wave)
		plan["round"] = wave
		_prepare(plan["foes"])
		var scales := EndlessWaves.scales(wave)
		_health_scale = scales["health"]
		_power_scale = scales["power"]
		_on_floor = scales["on_floor"]
		speed_scale = scales["speed"]
		aggression = scales["aggression"]
		_entry = plan["entry"]
		_refill_pool(plan["foes"])
	if plan["title"] != "":
		if wave > 1:
			_arena.player.heal(_arena.player.max_health * (0.35 if Game.mode == Game.Mode.TOURNAMENT else 0.12))
			_arena.restock_props()
		_arena.announce(plan["title"], plan["detail"])
		AudioManager.play(&"wave")
		round_changed.emit(plan["round"], 3 if Game.mode == Game.Mode.TOURNAMENT else 0, plan["detail"])
	await get_tree().create_timer(delay, false, true).timeout
	if _stopped:
		return
	_queue.clear()
	for foe: Variant in plan["foes"]:
		_queue.append(foe if foe is Dictionary else {"id": StringName(foe), "rank": -1, "affixes": []})
	_sent = 0
	_squad_size = _queue.size()
	_spawn_left = 0.0
	fighting = true


func _physics_process(delta: float) -> void:
	if not fighting or _stopped:
		return
	_spawn_left -= delta
	if not _queue.is_empty():
		if _spawn_left <= 0.0 and _arena.enemies.size() < _on_floor:
			_send(_queue.pop_front())
	elif _arena.enemies.is_empty():
		fighting = false
		_arena.sweep_glims()
		_next_wave(1.8)


func _send(foe: Dictionary) -> void:
	var at := Vector3.INF
	if endless != null:
		at = endless.entry_point(_entry, _sent, _squad_size, _arena.player.global_position, _arena.player.facing)
	_sent += 1
	var rank: int = foe["rank"]
	_spawn_left = BOSS_GAP if rank == CharacterData.Role.BOSS else SPAWN_GAP
	_arena.spawn_enemy(foe["id"], _health_scale, _power_scale, at, rank, foe["affixes"])


## A summoning boss calls whoever the wave is made of.
func _refill_pool(foes: Array[Dictionary]) -> void:
	var ids := PackedStringArray()
	for foe in foes:
		if foe["rank"] == CharacterData.Role.MINION and not String(foe["id"]) in ids:
			ids.append(String(foe["id"]))
	if ids.is_empty():
		for id in endless.squad(EndlessWaves.Squad.SWARM):
			ids.append(String(id))
	minion_pool = ids
