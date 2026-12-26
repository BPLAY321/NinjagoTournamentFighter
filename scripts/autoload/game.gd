extends Node
## Autoload "Game": remembers what the player chose and moves between screens.

enum Mode { TOURNAMENT, ENDLESS, SWARM }

const MENU := "res://scenes/ui/main_menu.tscn"
const SELECT := "res://scenes/ui/character_select.tscn"
const SHOP := "res://scenes/ui/shop.tscn"
const BRACKET := "res://scenes/ui/tournament_select.tscn"
const ARENA := "res://scenes/arena/arena.tscn"
const SWARM := "res://scenes/arena/swarm.tscn"
const IDLE := "res://scenes/ui/idle_realm.tscn"
const SWARM_SELECT := "res://scenes/ui/swarm_select.tscn"

var mode: Mode = Mode.TOURNAMENT
var chapter: int = 1
## Which of the SwarmMaps a run is fought in, and whether it goes on past the tenth wave.
var swarm_map: int = 0
var swarm_endless: bool = false

var _hitstop_id: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply_quality()


## A phone that comes back from the background can come back with a different
## refresh rate, and Android is free to forget the cap while asleep.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		apply_frame_rate()


func _exit_tree() -> void:
	MeshKit.clear()
	Vfx.clear()
	Ruins.clear()
	SwarmModel.clear()
	AnimeBody.clear()
	FighterRig.clear()


## Every screen change goes through the loading curtain: it covers the swap, builds the
## next scene on a worker thread, and lifts once the scene is standing.
func go_to(path: String) -> void:
	get_tree().paused = false
	_hitstop_id += 1
	Engine.time_scale = 1.0
	if path == ARENA or path == SWARM:
		Backstage.leave()
	Curtain.transition_to(path)


func start_tournament(number: int) -> void:
	mode = Mode.TOURNAMENT
	chapter = number
	go_to(ARENA)


func start_endless() -> void:
	mode = Mode.ENDLESS
	chapter = clampi(Save.nights_cleared + 1, 1, Roster.chapters.size())
	go_to(ARENA)


func start_swarm(map: int = 0, endless: bool = false) -> void:
	mode = Mode.SWARM
	chapter = clampi(Save.nights_cleared + 1, 1, Roster.chapters.size())
	swarm_map = posmod(map, SwarmMaps.count())
	swarm_endless = endless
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
	# Render scale is the knob for weak GPUs: the 3D picture is drawn smaller and
	# stretched to fit, which costs almost nothing on the processor. Low quality
	# caps it, so the two settings never fight each other.
	var scale := float(Save.settings.get("render_scale", 1.0))
	if not high:
		scale = minf(scale, 0.8)
	scale = clampf(scale, 0.5, 1.0)
	viewport.scaling_3d_scale = scale
	# FSR keeps edges sharp when the picture is drawn below the screen resolution.
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	apply_frame_rate()


## Caps the frame rate (0 means uncapped). Called on start, from the settings
## panel, and whenever the game comes back to the foreground after a phone call.
func apply_frame_rate() -> void:
	var limit := int(Save.settings.get("fps_limit", 60))
	Engine.max_fps = clampi(limit, 0, 240)


func is_high_quality() -> bool:
	return Save.settings.get("high_quality", true)
