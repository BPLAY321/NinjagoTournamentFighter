class_name SettingsPanel
extends Control
## Volume, vibration, picture quality and starting over. Shown on top of the main menu.

@onready var _music: HSlider = %Music
@onready var _sfx: HSlider = %Sfx
@onready var _vibration: CheckButton = %Vibration
@onready var _quality: CheckButton = %Quality
@onready var _reset: Button = %Reset

var _sure: bool = false


func _ready() -> void:
	hide()
	_music.value_changed.connect(_on_volume.bind("music"))
	_sfx.value_changed.connect(_on_volume.bind("sfx"))
	_sfx.drag_ended.connect(func(_changed: bool) -> void: Sound.play(&"glim"))
	_vibration.toggled.connect(func(on: bool) -> void: Save.set_setting("vibration", on))
	_quality.toggled.connect(_on_quality)
	_reset.pressed.connect(_on_reset)
	%Close.pressed.connect(close)


func open() -> void:
	_sure = false
	_reset.text = "Erase progress"
	_music.set_value_no_signal(Save.settings["music"])
	_sfx.set_value_no_signal(Save.settings["sfx"])
	_vibration.set_pressed_no_signal(Save.settings["vibration"])
	_quality.set_pressed_no_signal(Save.settings["high_quality"])
	show()


func close() -> void:
	Save.save_game()
	Sound.play(&"tap")
	hide()


func _on_volume(value: float, key: String) -> void:
	Save.settings[key] = value
	Sound.apply_volume()


func _on_quality(on: bool) -> void:
	Save.set_setting("high_quality", on)
	Game.apply_quality()


## Needs two taps, and says so.
func _on_reset() -> void:
	if not _sure:
		_sure = true
		_reset.text = "Tap again to erase everything"
		Sound.play(&"warn")
		return
	var language: String = Save.settings["language"]
	Save.reset()
	Save.settings["language"] = language
	Save.save_game()
	Sound.apply_volume()
	Game.apply_quality()
	Game.go_to(Game.MENU)
