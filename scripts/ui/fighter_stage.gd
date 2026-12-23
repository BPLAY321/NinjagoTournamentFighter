class_name FighterStage
extends SubViewportContainer
## Live 3D preview of a fighter on a plinth. Drag sideways to turn them.

@onready var _viewport: SubViewport = $Viewport
@onready var _turntable: Node3D = $Viewport/Turntable
@onready var _camera: Camera3D = $Viewport/Camera

var _rig: FighterRig
var _shown: String = ""
var _spin: float = 0.0
var _dragging: bool = false
var _swing_left: float = 3.0
var _swing_step: int = 0


func _ready() -> void:
	MeshKit.add(_turntable, MeshKit.prism(1.05, 1.2, 0.22, 8), MeshKit.lacquer(Color("4a3a5e")), Vector3(0, -0.12, 0))
	MeshKit.add(_turntable, MeshKit.prism(0.92, 0.92, 0.03, 8), MeshKit.lacquer(Color("d9a441"), 0.5, 0.3), Vector3(0, 0.0, 0))
	MeshKit.add(_turntable, MeshKit.prism(0.82, 0.82, 0.03, 8), MeshKit.lacquer(Color("6a5080")), Vector3(0, 0.01, 0))


func show_fighter(data: CharacterData, suit: SuitData) -> void:
	var key := "%s:%s" % [data.id, suit.id if suit != null else &"everyday"]
	if key == _shown:
		return
	_shown = key
	if _rig == null:
		_rig = FighterRig.new()
		_turntable.add_child(_rig)
		_rig.rotation.y = PI
	_rig.build(data, suit)
	_rig.play(&"cheer")
	_swing_left = 1.3
	var size_factor := maxf(1.0, data.scale)
	# Far enough back for a polearm held overhead.
	_camera.position = Vector3(0, 1.30 * size_factor + 0.35, 4.7 * size_factor)
	_camera.look_at(Vector3(0, 1.22 * size_factor, 0))


func _process(delta: float) -> void:
	if _rig == null:
		return
	if not _dragging:
		_spin = lerpf(_spin, sin(Time.get_ticks_msec() * 0.0006) * 0.45, 1.0 - exp(-1.5 * delta))
	_turntable.rotation.y = _spin
	_swing_left -= delta
	if _swing_left <= 0.0:
		if _swing_step < 3 and _rig.current() != &"cheer":
			_rig.play_attack(_swing_step, 0.42)
			_swing_step += 1
			_swing_left = 0.42
		else:
			_rig.play(&"idle")
			_swing_step = 0
			_swing_left = 3.2


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_dragging = (event as InputEventMouseButton).pressed
	elif event is InputEventMouseMotion and _dragging:
		_spin += (event as InputEventMouseMotion).relative.x * 0.012
