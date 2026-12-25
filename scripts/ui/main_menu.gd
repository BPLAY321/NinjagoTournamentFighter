extends Screen
## Title screen.

@onready var _stage: FighterStage = %Stage
@onready var _settings: SettingsPanel = %Settings
@onready var _fighter: Label = %Fighter
@onready var _record: Label = %Record


func _ready() -> void:
	AudioManager.play_music(&"main_hub")
	_stage.show_fighter(Save.selected_character(), Save.worn_suit(Save.selected))
	_fighter.text = Save.selected_character().display_name
	%FighterTitle.text = Save.selected_character().title
	Badge.fill(%Badges, Save.selected_character())
	_retranslate()
	%Tournament.pressed.connect(_open.bind(Game.BRACKET))
	%Fighters.pressed.connect(_open.bind(Game.SELECT))
	%Workshop.pressed.connect(_open.bind(Game.SHOP))
	%Endless.pressed.connect(func() -> void:
		AudioManager.play(&"flare")
		Game.start_endless())
	%Swarm.pressed.connect(func() -> void:
		AudioManager.play(&"tap")
		Game.go_to(Game.SWARM_SELECT))
	%Idle.pressed.connect(func() -> void:
		AudioManager.play(&"open")
		Game.go_to(Game.IDLE))
	%SettingsButton.pressed.connect(func() -> void:
		AudioManager.play(&"tap")
		_settings.open())
	arrive()
	UiMotion.cascade(%Tournament.get_parent(), 0.06, 0.15)
	UiMotion.glide_in(%Plate, Vector2(40, 0), 0.6, 0.5)


func _hints() -> Array:
	return [[&"ui_accept", "Select"]]


func _first_focus() -> Control:
	return %Tournament


func _link_focus() -> void:
	UiFocus.rows([
		[%Tournament], [%Swarm], [%Idle], [%Endless, %Fighters, %Workshop, %SettingsButton],
		$Safe/Columns/Menu/Languages.get_children(),
	])


func _retranslate() -> void:
	if _record == null:
		return
	_record.text = tr("Nights won: %d of %d") % [Save.nights_cleared, Roster.chapters.size()]
	if Save.best_wave > 0:
		_record.text += "     " + tr("Best wave: %d") % Save.best_wave
	if Save.swarm_time > 0:
		_record.text += "     " + tr("Swarm: %s") % SwarmPanel.clock_text(Save.swarm_time)


func _open(path: String) -> void:
	AudioManager.play(&"tap")
	Game.go_to(path)


func _go_back() -> void:
	if _settings.visible:
		_settings.close()
	elif OS.has_feature("mobile"):
		Save.save_game()
		get_tree().quit()
