extends Node
## Autoload "Backstage": the 3D scene behind every menu. It outlives the individual screens, so
## the camera can travel from one to the next. The chosen fighter idles on a lit pedestal among
## the ruins; the arena sends the whole thing away.

## yaw and pitch in degrees, distance in metres, height the camera looks at, and where across the
## screen the fighter stands (-1 left edge, 1 right edge).
const VIEWS: Dictionary = {
	&"menu": {"yaw": 14.0, "pitch": 4.0, "distance": 5.4, "height": 1.12, "across": 0.36},
	&"roster": {"yaw": -6.0, "pitch": 3.0, "distance": 5.6, "height": 1.02, "across": -0.135},
	&"shop": {"yaw": -20.0, "pitch": 5.0, "distance": 5.0, "height": 1.06, "across": -0.56},
	&"weapon": {"yaw": -54.0, "pitch": 8.0, "distance": 3.7, "height": 1.02, "across": -0.60},
	&"suit": {"yaw": 16.0, "pitch": 1.0, "distance": 4.1, "height": 1.18, "across": -0.56},
	&"bracket": {"yaw": 38.0, "pitch": 15.0, "distance": 8.6, "height": 1.7, "across": 0.10},
}
const FOV := 34.0
const TRAVEL := 1.1
const STONE := Color("332f45")
const LIGHT := Color("f0a850")

var _set: Node3D
var _camera: Camera3D
var _turntable: Node3D
var _rig: FighterRig
var _shown: String = ""
var _view: StringName = &""
var _tween: Tween
var _time: float = 0.0
## Current framing, eased towards the wanted view.
var _yaw: float = 40.0
var _pitch: float = 12.0
var _distance: float = 9.0
var _height: float = 1.4
var _across: float = 0.0
var _size_factor: float = 1.0
var _spin: float = 0.0
var _dragging: bool = false
var _swing_left: float = 3.0
var _swing_step: int = 0
var _high: bool = true


## Shows the stage and lets the camera travel to `view`.
func enter(view: StringName) -> void:
	if _set != null and _high != Game.is_high_quality():
		leave()
	if _set == null:
		_build()
		_view = &""
	focus(view)


func focus(view: StringName) -> void:
	if view == _view or _set == null:
		return
	var goal: Dictionary = VIEWS[view]
	var first := _view == &""
	_view = view
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if first else Tween.EASE_IN_OUT)
	var seconds := 1.7 if first else TRAVEL
	for part: String in ["yaw", "pitch", "distance", "height", "across"]:
		_tween.tween_property(self, "_" + part, goal[part], seconds)
	_tween.tween_property(self, "_spin", 0.0, seconds)


func view() -> StringName:
	return _view


func is_open() -> bool:
	return _set != null


## Frees everything, so a fight never pays for the menu.
func leave() -> void:
	if _tween != null:
		_tween.kill()
	if _set != null:
		_set.queue_free()
	_set = null
	_rig = null
	_camera = null
	_shown = ""
	_view = &""


func show_fighter(data: CharacterData, suit: SuitData) -> void:
	if _set == null:
		return
	var key := "%s:%s" % [data.id, suit.id if suit != null else &"everyday"]
	if key == _shown:
		return
	var first := _shown == ""
	_shown = key
	if _rig == null:
		_rig = FighterRig.new()
		_turntable.add_child(_rig)
		_rig.rotation.y = PI
	_rig.build(data, suit)
	_rig.play(&"cheer")
	_swing_left = 1.5
	_swing_step = 0
	_size_factor = maxf(1.0, data.scale)
	if not first:
		Vfx.ring(_set, Vector3(0, 0.05, 0), ElementLibrary.color(data.element), 1.7, 0.45)
		Vfx.burst(_set, Vector3(0, 0.9, 0), data.element, 14, 0.8)


func drag(amount: float) -> void:
	_spin += amount * 0.010


func hold(on: bool) -> void:
	_dragging = on


# --- The set -----------------------------------------------------------------

func _build() -> void:
	_high = Game.is_high_quality()
	_set = Node3D.new()
	_set.name = "Set"
	add_child(_set)
	var sky := WorldEnvironment.new()
	sky.environment = Ruins.environment(Color("070a1a"), Color("2c2747"), LIGHT, 13.0, 70.0)
	_set.add_child(sky)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.far = 160.0
	_set.add_child(_camera)
	_camera.make_current()
	_lights()

	var reach := 7.5
	Ruins.place(_set, Ruins.disc(reach, 48), Ruins.floor_material(STONE, LIGHT, reach), Vector3(0, -0.42, 0))
	var step := Ruins.stone_material(LIGHT, Color("8fa8ff"))
	Ruins.place(_set, MeshKit.prism(1.75, 1.95, 0.22, 12), step, Vector3(0, -0.31, 0), Vector3.ZERO, true)
	Ruins.place(_set, MeshKit.prism(1.28, 1.42, 0.22, 12), step, Vector3(0, -0.11, 0), Vector3.ZERO, true)
	Ruins.place(_set, MeshKit.ring(1.16, 0.022, 48), MeshKit.light(Color(LIGHT * 1.8, 1.0)), Vector3(0, 0.004, 0))
	Ruins.place(_set, MeshKit.ring(1.62, 0.014, 48), MeshKit.light(Color(0.75, 1.6, 1.9, 1.0)), Vector3(0, -0.196, 0))

	var glass := Ruins.stone_material(LIGHT, Color("9fb4ff"))
	var hovering := Ruins.stone_material(Color("67d8ee"), Color("9fb4ff"), true)
	# angle, distance, height, width, lean: placed by hand so no view is ever blocked.
	for spot: Array in [
		[150.0, 5.6, 5.2, 0.52, 4.0], [176.0, 8.8, 8.4, 0.85, -3.0], [205.0, 6.4, 3.4, 0.55, 9.0], [128.0, 8.2, 7.0, 0.8, -6.0],
		[232.0, 9.0, 7.8, 0.9, 5.0], [100.0, 10.5, 6.0, 0.9, 7.0], [262.0, 11.0, 6.6, 0.95, -5.0], [190.0, 14.0, 11.0, 1.2, 3.0], [160.0, 15.0, 12.0, 1.3, -4.0],
	]:
		var angle := deg_to_rad(spot[0])
		Ruins.place(_set, Ruins.pillar(int(spot[0]), spot[2], spot[3]), glass, Vector3(sin(angle) * spot[1], -0.9, cos(angle) * spot[1]), Vector3(spot[4], spot[0] * 3.0, spot[4] * 0.6))
	for spot: Array in [[166.0, 7.4, 3.6, 2.0], [194.0, 10.4, 5.2, 3.2], [142.0, 10.8, 4.4, 2.8], [218.0, 8.0, 4.0, 2.0], [118.0, 9.4, 3.2, 1.9], [246.0, 10.0, 5.0, 2.6]]:
		var angle := deg_to_rad(spot[0])
		Ruins.place(_set, Ruins.monolith(int(spot[0]), spot[3], spot[3] * 0.20), hovering, Vector3(sin(angle) * spot[1], spot[2], cos(angle) * spot[1]), Vector3(6, spot[0], -5))
	MeshKit.halo(_set, Color(LIGHT, 0.20), 7.0, Vector3(0, 1.2, -4.2))

	Ruins.embers(_set, LIGHT, Vector3(9, 4, 8), 70, Vector3(0, 1.4, -0.5))
	Ruins.wind(_set, Color("c8d8ff"), Vector3(12, 4, 7), 9, Vector3(-2, 1.8, -1.5))
	_turntable = Node3D.new()
	_set.add_child(_turntable)


## Warm key from the front left, two cold lights behind that draw the edge of the figure.
func _lights() -> void:
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe2bd")
	key.light_energy = 1.25
	key.light_specular = 0.35
	key.rotation_degrees = Vector3(-38, 32, 0)
	key.shadow_enabled = _high
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 14.0
	key.shadow_opacity = 0.8
	_set.add_child(key)
	for side: float in [-1.0, 1.0]:
		var rim := OmniLight3D.new()
		rim.light_color = Color("7fb4ff") if side < 0.0 else Color("ff9a5c")
		rim.light_energy = 2.6
		rim.light_specular = 0.3
		rim.omni_range = 6.0
		rim.position = Vector3(2.1 * side, 2.3, -1.9)
		_set.add_child(rim)


# --- Every frame -------------------------------------------------------------

func _process(delta: float) -> void:
	if _set == null:
		return
	_time += delta
	_frame()
	if _rig == null:
		return
	if not _dragging:
		_spin = lerpf(_spin, 0.0, 1.0 - exp(-0.9 * delta))
	_turntable.rotation.y = _spin + sin(_time * 0.45) * 0.10
	_swing_left -= delta
	if _swing_left > 0.0:
		return
	var steps := MoveSet.of(_rig.data).size()
	if _swing_step < steps and _rig.current() != &"cheer":
		var length: float = maxf(0.42, MoveSet.of(_rig.data)[_swing_step]["length"])
		_rig.play_attack(_swing_step, length)
		_swing_step += 1
		_swing_left = length
	else:
		_rig.play(&"idle")
		_swing_step = 0
		_swing_left = 5.5


func _frame() -> void:
	var yaw := deg_to_rad(_yaw + sin(_time * 0.23) * 1.8)
	var pitch := deg_to_rad(_pitch + sin(_time * 0.31 + 1.0) * 0.7)
	var reach := _distance * _size_factor + sin(_time * 0.17) * 0.08
	var at := Vector3(0, _height * _size_factor, 0)
	_camera.position = at + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * reach
	_camera.look_at(at)
	# Slide the picture sideways instead of turning, so the figure keeps its proportions.
	var screen := get_viewport().get_visible_rect().size
	var half := reach * tan(deg_to_rad(FOV * 0.5)) * screen.x / maxf(1.0, screen.y)
	_camera.h_offset = -_across * half
