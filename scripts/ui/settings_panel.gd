class_name SettingsPanel
extends Control
## Volume, vibration, picture quality and starting over. Shown on top of the main menu.

@onready var _music: HSlider = %Music
@onready var _sfx: HSlider = %Sfx
@onready var _vibration: CheckButton = %Vibration
@onready var _quality: CheckButton = %Quality
@onready var _fps: OptionButton = %Fps
@onready var _scale: OptionButton = %Scale
@onready var _reset: Button = %Reset

var _sure: bool = false
var _swap: CheckButton


func _ready() -> void:
	hide()
	_music.value_changed.connect(_on_volume.bind("music"))
	_sfx.value_changed.connect(_on_volume.bind("sfx"))
	_sfx.drag_ended.connect(func(_changed: bool) -> void: AudioManager.play(&"glim"))
	_vibration.toggled.connect(func(on: bool) -> void: Save.set_setting("vibration", on))
	_quality.toggled.connect(_on_quality)
	_fps.item_selected.connect(_on_fps)
	_scale.item_selected.connect(_on_scale)
	_reset.pressed.connect(_on_reset)
	_swap = CheckButton.new()
	_swap.name = "SwapConfirm"
	_swap.text = "Swap confirm and cancel"
	_swap.custom_minimum_size = _quality.custom_minimum_size
	_swap.toggled.connect(func(on: bool) -> void:
		Save.set_setting("swap_confirm", on)
		GamepadManager.apply_confirm()
		GamepadManager.device_changed.emit(GamepadManager.device))
	_quality.add_sibling(_swap)
	_reset.get_parent().add_sibling(PromptBar.make([[&"ui_accept", "Select"], [&"ui_cancel", "Back"]]))
	# Only a pad has two buttons that could be swapped.
	GamepadManager.device_changed.connect(func(_device: int) -> void: _link_focus())
	%Close.pressed.connect(close)


func open() -> void:
	_sure = false
	_reset.text = "Erase progress"
	_music.set_value_no_signal(Save.settings["music"])
	_sfx.set_value_no_signal(Save.settings["sfx"])
	_vibration.set_pressed_no_signal(Save.settings["vibration"])
	_quality.set_pressed_no_signal(Save.settings["high_quality"])
	_pick(_fps, int(Save.settings["fps_limit"]))
	_pick(_scale, roundi(float(Save.settings["render_scale"]) * 100.0))
	_swap.set_pressed_no_signal(Save.settings["swap_confirm"])
	show()
	_link_focus()
	GamepadManager.open_scope(self, func() -> Control: return _music, true)
	AudioManager.play(&"open")
	UiMotion.wire(self)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)


func close() -> void:
	Save.save_game()
	AudioManager.play(&"back")
	hide()
	GamepadManager.close_scope(self)


func _link_focus() -> void:
	_swap.visible = GamepadManager.is_pad()
	UiFocus.rows([find_child("Languages").get_children(), [_music], [_sfx], [_fps], [_scale], [_vibration], [_quality], [_swap], [_reset, %Close]])


func _on_volume(value: float, key: String) -> void:
	Save.settings[key] = value
	AudioManager.apply_volume()


## Selects the item whose id is nearest the saved value.
func _pick(box: OptionButton, value: int) -> void:
	var best := 0
	var gap := 100000
	for i in box.item_count:
		var distance := absi(box.get_item_id(i) - value)
		if distance < gap:
			gap = distance
			best = i
	box.select(best)


func _on_fps(index: int) -> void:
	Save.set_setting("fps_limit", _fps.get_item_id(index))
	Game.apply_frame_rate()
	AudioManager.play(&"glim")


func _on_scale(index: int) -> void:
	Save.set_setting("render_scale", clampf(_scale.get_item_id(index) / 100.0, 0.5, 1.0))
	Game.apply_quality()
	AudioManager.play(&"glim")


func _on_quality(on: bool) -> void:
	Save.set_setting("high_quality", on)
	Game.apply_quality()
	Backstage.leave()
	Backstage.enter(&"menu")
	Backstage.show_fighter(Save.selected_character(), Save.worn_suit(Save.selected))


## Needs two taps, and says so.
func _on_reset() -> void:
	if not _sure:
		_sure = true
		_reset.text = "Tap again to erase everything"
		AudioManager.play(&"warn")
		return
	var language: String = Save.settings["language"]
	Save.reset()
	Save.settings["language"] = language
	Save.save_game()
	AudioManager.apply_volume()
	Game.apply_quality()
	Game.go_to(Game.MENU)
