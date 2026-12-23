extends Screen
## Title screen.

@onready var _stage: FighterStage = %Stage
@onready var _settings: SettingsPanel = %Settings
@onready var _fighter: Label = %Fighter
@onready var _record: Label = %Record


func _ready() -> void:
	Sound.play_music(&"menu")
	_stage.show_fighter(Save.selected_character(), Save.worn_suit(Save.selected))
	_fighter.text = Save.selected_character().display_name
	_retranslate()
	%Tournament.pressed.connect(_open.bind(Game.BRACKET))
	%Fighters.pressed.connect(_open.bind(Game.SELECT))
	%Workshop.pressed.connect(_open.bind(Game.SHOP))
	%Endless.pressed.connect(func() -> void:
		Sound.play(&"flare", 0.0)
		Game.start_endless())
	%SettingsButton.pressed.connect(func() -> void:
		Sound.play(&"tap")
		_settings.open())


func _retranslate() -> void:
	_record.text = tr("Nights won: %d of %d") % [Save.nights_cleared, Roster.chapters.size()]
	if Save.best_wave > 0:
		_record.text += "     " + tr("Best wave: %d") % Save.best_wave


func _open(path: String) -> void:
	Sound.play(&"tap")
	Game.go_to(path)


func _go_back() -> void:
	if _settings.visible:
		_settings.close()
	elif OS.has_feature("mobile"):
		Save.save_game()
		get_tree().quit()
