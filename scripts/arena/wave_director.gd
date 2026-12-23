class_name WaveDirector
extends Node
## Feeds enemies into the arena. Tournament Nights are a fixed three-round bracket;
## the Endless Vigil writes a new, harder wave every time the last one falls.

signal round_changed(round_number: int, total: int, title: String)

const MAX_ON_FLOOR := 6
const SPAWN_GAP := 0.55

var wave: int = 0
var fighting: bool = false
## Which minions a champion may summon.
var minion_pool: PackedStringArray = PackedStringArray()

var _arena: Arena
var _waves: Array[Dictionary] = []
var _queue: Array[StringName] = []
var _health_scale: float = 1.0
var _power_scale: float = 1.0
var _spawn_left: float = 0.0
var _stopped: bool = false


func setup(arena: Arena) -> void:
	_arena = arena
	minion_pool = arena.chapter.minions
	if Game.mode == Game.Mode.TOURNAMENT:
		_waves = bracket_for(arena.chapter)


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


static func tournament_scale(chapter_number: int) -> Dictionary:
	return {"health": 1.0 + 0.13 * (chapter_number - 1), "power": 1.0 + 0.05 * (chapter_number - 1)}


## The bracket for one Night: the gang, the rival with an escort, then the champion.
static func bracket_for(chapter: ChapterData) -> Array[Dictionary]:
	var first := StringName(chapter.minions[0])
	var second := StringName(chapter.minions[1])
	var rival := Roster.character(chapter.rival)
	var champion := Roster.character(chapter.champion)
	var gang := rival.faction
	return [
		{"round": 1, "title": "Round 1", "detail": gang, "foes": [first, first, first, first]},
		{"round": 1, "title": "", "detail": "", "foes": [first, second, first, second, first, first]},
		{"round": 2, "title": "Round 2", "detail": rival.display_name, "foes": [chapter.rival, first, second]},
		{"round": 3, "title": "Final", "detail": champion.display_name, "foes": [chapter.champion]},
	]


func _endless_wave(number: int) -> Dictionary:
	var pool_size := clampi(Save.nights_cleared + 1, 1, Roster.chapters.size())
	var source := Roster.chapter((number - 1) / 5 % pool_size + 1)
	minion_pool = source.minions
	var foes: Array[StringName] = []
	if number % 5 == 0:
		foes.append(source.champion)
	elif number % 5 == 3:
		foes.append(source.rival)
	var count := mini(3 + number / 2, 14) if number % 5 != 0 else mini(number / 5, 5)
	for i in count:
		foes.append(StringName(source.minions[1] if i % 3 == 2 else source.minions[0]))
	var detail := "Champion wave" if number % 5 == 0 else ("A rival steps in" if number % 5 == 3 else source.title)
	return {"round": number, "title": tr("Wave %d") % number, "detail": detail, "foes": foes}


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
		plan = _endless_wave(wave)
		_health_scale = 1.0 + 0.09 * (wave - 1) + 0.004 * wave * wave
		_power_scale = 1.0 + 0.045 * (wave - 1)
	if plan["title"] != "":
		if wave > 1:
			_arena.player.heal(_arena.player.max_health * (0.35 if Game.mode == Game.Mode.TOURNAMENT else 0.12))
			_arena.restock_props()
		_arena.announce(plan["title"], plan["detail"])
		round_changed.emit(plan["round"], 3 if Game.mode == Game.Mode.TOURNAMENT else 0, plan["detail"])
	await get_tree().create_timer(delay, false, true).timeout
	if _stopped:
		return
	_queue.assign(plan["foes"])
	_spawn_left = 0.0
	fighting = true


func _physics_process(delta: float) -> void:
	if not fighting or _stopped:
		return
	_spawn_left -= delta
	if not _queue.is_empty():
		if _spawn_left <= 0.0 and _arena.enemies.size() < MAX_ON_FLOOR:
			_spawn_left = SPAWN_GAP
			_arena.spawn_enemy(_queue.pop_front(), _health_scale, _power_scale)
	elif _arena.enemies.is_empty():
		fighting = false
		_arena.sweep_glims()
		_next_wave(1.8)
