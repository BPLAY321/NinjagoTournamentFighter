extends Node
## Autoload "Game": remembers what the player chose and moves between screens.

enum Mode { TOURNAMENT, ENDLESS, SWARM }

const MENU := "res://scenes/ui/main_menu.tscn"
const SELECT := "res://scenes/ui/character_select.tscn"
const SHOP := "res://scenes/ui/shop.tscn"
const BRACKET := "res://scenes/ui/tournament_select.tscn"
const ARENA := "res://scenes/arena/arena.tscn"
const SWARM := "res://scenes/arena/swarm.tscn"

var mode: Mode = Mode.TOURNAMENT
var chapter: int = 1

var _hitstop_id: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply_quality()


func _exit_tree() -> void:
	MeshKit.clear()
	Vfx.clear()
	Ruins.clear()
	SwarmModel.clear()
	AnimeBody.clear()
	FighterRig.clear()


func go_to(path: String) -> void:
	get_tree().paused = false
	_hitstop_id += 1
	Engine.time_scale = 1.0
	if path == ARENA or path == SWARM:
		Backstage.leave()
	get_tree().change_scene_to_file.call_deferred(path)


func start_tournament(number: int) -> void:
	mode = Mode.TOURNAMENT
	chapter = number
	go_to(ARENA)


func start_endless() -> void:
	mode = Mode.ENDLESS
	chapter = clampi(Save.nights_cleared + 1, 1, Roster.chapters.size())
	go_to(ARENA)


func start_swarm() -> void:
	mode = Mode.SWARM
	chapter = clampi(Save.nights_cleared + 1, 1, Roster.chapters.size())
	go_to(SWARM)


## The same fight from the beginning.
func restart() -> void:
	go_to(SWARM if mode == Mode.SWARM else ARENA)


## A few frozen frames when a heavy blow lands.
func hitstop(seconds: float) -> void:
	_hitstop_id += 1
	var my_id := _hitstop_id
	Engine.time_scale = 0.08
	await get_tree().create_timer(seconds, true, false, true).timeout
	if my_id == _hitstop_id:
		Engine.time_scale = 1.0


func vibrate(milliseconds: int) -> void:
	if Save.settings.get("vibration", true):
		Input.vibrate_handheld(milliseconds)


func apply_quality() -> void:
	var high: bool = Save.settings.get("high_quality", true)
	var viewport := get_viewport()
	viewport.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	viewport.scaling_3d_scale = 1.0 if high else 0.7


func is_high_quality() -> bool:
	return Save.settings.get("high_quality", true)
