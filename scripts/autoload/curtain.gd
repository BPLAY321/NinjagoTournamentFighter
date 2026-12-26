extends CanvasLayer
## Autoload "Curtain": the loading screen that covers every trip between screens.
##
## A phone builds the fighters, the ruins and the arena out of code, which takes a
## moment. Without something on screen the game looks frozen. So every scene change
## goes through here: the curtain falls, the next scene is loaded on a worker thread
## while the lantern glows and a hint is shown, and the curtain lifts when it is ready.

signal curtain_closed

const TITLE := "Wickborn"
const TAGLINE := "The sun is out. You are not."

const HINTS: Array[String] = [
	"Hold guard to soak a blow, then strike while the attacker is still turning.",
	"Flare is earned by fighting, not by waiting. Keep the pressure on.",
	"A heavy attack breaks a guard. A light one does not.",
	"Every night ends with a champion. Learn their pattern before you swing.",
	"Suits change your stats. The Workshop sells them for Glims.",
	"Level up Wax, Heat, Draught or Flare in the roster screen.",
	"The Abyssal Swarm never ends. Surviving is the whole score.",
	"In the swarm, keep moving. Standing still is how a crowd swallows you.",
	"The Idle Realm fills its chest with gold, EXP and materials for a day while you are away.",
	"Swap buttons any time in Settings if your pad feels backwards.",
]

## How long the curtain takes to fall and to lift, in seconds.
const FALL := 0.24
const LIFT := 0.30

var _back: ColorRect
var _lantern: ColorRect
var _mark: Label
var _tagline: Label
var _hint: Label
var _bar: ProgressBar
var _percent: Label
var _busy: bool = false
var _tip: int = 0


func _ready() -> void:
	layer = 200
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_hide_curtain()


func _build() -> void:
	_back = ColorRect.new()
	_back.name = "Back"
	_back.color = Color("12101f")
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_back)
	# A warm pool of lantern light behind the words, so the screen is not a flat black.
	_lantern = ColorRect.new()
	_lantern.name = "Lantern"
	_lantern.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lantern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := Gradient.new()
	glow.set_color(0, Color(0.94, 0.66, 0.31, 0.30))
	glow.set_color(1, Color(0.12, 0.10, 0.20, 0.0))
	glow.add_point(0.45, Color(0.55, 0.35, 0.45, 0.10))
	var fill := GradientTexture2D.new()
	fill.gradient = glow
	fill.fill = GradientTexture2D.FILL_RADIAL
	fill.fill_from = Vector2(0.5, 0.46)
	fill.fill_to = Vector2(1.0, 1.0)
	fill.width = 256
	fill.height = 256
	var art := TextureRect.new()
	art.texture = fill
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lantern.add_child(art)
	add_child(_lantern)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var rows := VBoxContainer.new()
	rows.name = "Rows"
	rows.custom_minimum_size = Vector2(620, 0)
	rows.add_theme_constant_override("separation", 14)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(rows)

	_mark = Label.new()
	_mark.name = "Mark"
	_mark.text = TITLE
	_mark.theme_type_variation = &"Title"
	_mark.add_theme_font_size_override("font_size", 72)
	_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_mark)

	_tagline = Label.new()
	_tagline.name = "Tagline"
	_tagline.theme_type_variation = &"Heading"
	_tagline.add_theme_font_size_override("font_size", 24)
	_tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_tagline)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	rows.add_child(gap)

	_bar = ProgressBar.new()
	_bar.name = "Bar"
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	var empty := StyleBoxFlat.new()
	empty.bg_color = Color(1, 1, 1, 0.10)
	empty.set_corner_radius_all(5)
	var full := StyleBoxFlat.new()
	full.bg_color = Color("f0a850")
	full.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("background", empty)
	_bar.add_theme_stylebox_override("fill", full)
	rows.add_child(_bar)

	_percent = Label.new()
	_percent.name = "Percent"
	_percent.theme_type_variation = &"HudText"
	_percent.add_theme_font_size_override("font_size", 18)
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_percent)

	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 34)
	rows.add_child(gap2)

	_hint = Label.new()
	_hint.name = "Hint"
	_hint.theme_type_variation = &"PanelText"
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(620, 0)
	rows.add_child(_hint)


## Reads the current language again, so the loading screen is never stuck in English.
func _retranslate() -> void:
	_mark.text = tr(TITLE)
	_tagline.text = tr(TAGLINE)
	_hint.text = tr(HINTS[_tip])


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _mark != null:
		_retranslate()


func _hide_curtain() -> void:
	_back.modulate.a = 1.0
	_lantern.modulate.a = 1.0
	visible = false
	set_process(true)


## Covers the screen and brings the next scene up behind it.
## `path` is a scene path. Safe to call from anywhere, including mid-fight.
func transition_to(path: String) -> void:
	if _busy:
		return
	_busy = true
	get_tree().paused = false
	Engine.time_scale = 1.0
	_tip = (_tip + 1 + randi() % (HINTS.size() - 1)) % HINTS.size()
	_retranslate()
	_bar.value = 0.0
	_percent.text = "0%"
	_lantern.modulate.a = 0.0
	_lantern.pivot_offset = _size() * 0.5
	_lantern.scale = Vector2(0.92, 0.92)
	visible = true
	var fade := create_tween().set_parallel()
	fade.tween_property(_back, "modulate:a", 1.0, FALL).from(0.0)
	fade.tween_property(_lantern, "modulate:a", 1.0, FALL * 1.6).from(0.0)
	await get_tree().create_timer(FALL, true, false, true).timeout
	await _load(path)
	fade = create_tween().set_parallel()
	fade.tween_property(_back, "modulate:a", 0.0, LIFT)
	fade.tween_property(_lantern, "modulate:a", 0.0, LIFT * 0.7)
	await get_tree().create_timer(LIFT, true, false, true).timeout
	_hide_curtain()
	_busy = false
	curtain_closed.emit()


func is_busy() -> bool:
	return _busy


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


## Loads the scene on a worker thread, keeping the arrow and the number moving, then swaps it in.
func _load(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("No scene at %s" % path)
		return
	var error := ResourceLoader.load_threaded_request(path, "PackedScene")
	if error != OK:
		# A threaded load can still be refused (an already-queued path, say); a plain load
		# costs one long frame but never leaves the player staring at a frozen screen.
		var scene := load(path) as PackedScene
		if scene != null:
			get_tree().change_scene_to_packed(scene)
		return
	while true:
		var progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		var amount: float = progress[0] if not progress.is_empty() else 0.0
		# Hold the bar below the end until the scene is really there.
		_bar.value = lerpf(_bar.value, clampf(amount, 0.0, 0.97), 0.2)
		_percent.text = "%d%%" % roundi(_bar.value * 100.0)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("Could not load %s" % path)
			break
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	if scene == null:
		scene = load(path) as PackedScene
	_bar.value = 1.0
	_percent.text = "100%"
	if scene != null:
		get_tree().change_scene_to_packed(scene)
	# One frame so the new scene's _ready() runs before the curtain lifts.
	await get_tree().process_frame
