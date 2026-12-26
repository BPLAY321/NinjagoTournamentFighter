extends Screen
## Choose where an Abyssal Swarm run happens and whether it ever ends. Built in code so the
## five maps in SwarmMaps need no scene of their own.

var _back: Button
var _list: VBoxContainer
var _note: Label
var _endless: CheckButton
var _start: Button
var _group: ButtonGroup = ButtonGroup.new()
var _map: int = 0


func _ready() -> void:
	AudioManager.play_music(&"menu")
	_build()
	_map = clampi(Game.swarm_map, 0, SwarmMaps.count() - 1)
	_back.pressed.connect(_go_back)
	_start.pressed.connect(_on_start)
	_endless.toggled.connect(func(on: bool) -> void: Save.set_setting("swarm_endless", on))
	_endless.set_pressed_no_signal(bool(Save.settings.get("swarm_endless", false)))
	for i in SwarmMaps.count():
		_add_map(i)
	_show(_map)
	%Stage.show_fighter(Save.selected_character(), Save.worn_suit(Save.selected))
	arrive()
	UiMotion.cascade(_list, 0.06, 0.12)


func _build() -> void:
	var safe := MarginContainer.new()
	safe.name = "Safe"
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		safe.add_theme_constant_override("margin_" + side, 44)
	for side: String in ["top", "bottom"]:
		safe.add_theme_constant_override("margin_" + side, 20)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var page := VBoxContainer.new()
	page.name = "Page"
	page.custom_minimum_size = Vector2(560, 0)
	page.add_theme_constant_override("separation", 8)
	safe.add_child(page)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	var back := Button.new()
	back.name = "Back"
	back.text = tr("Back")
	back.theme_type_variation = &"QuietButton"
	back.custom_minimum_size = Vector2(150, 58)
	row.add_child(back)
	_back = back
	var heading := Label.new()
	heading.theme_type_variation = &"Title"
	heading.add_theme_font_size_override("font_size", 52)
	heading.text = tr("Abyssal Swarm")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heading)

	var tagline := Label.new()
	tagline.theme_type_variation = &"PanelText"
	tagline.text = tr("Ten waves, a champion every second one, and a draft every level. Pick a place.")
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(tagline)

	_list = VBoxContainer.new()
	_list.name = "Maps"
	_list.add_theme_constant_override("separation", 8)
	page.add_child(_list)

	_note = Label.new()
	_note.name = "Note"
	_note.theme_type_variation = &"PanelText"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(0, 46)
	page.add_child(_note)

	_endless = CheckButton.new()
	_endless.name = "Endless"
	_endless.custom_minimum_size = Vector2(0, 52)
	_endless.text = tr("Endless run: the waves never stop")
	page.add_child(_endless)

	_start = Button.new()
	_start.name = "Start"
	_start.custom_minimum_size = Vector2(0, 66)
	_start.add_theme_font_size_override("font_size", 30)
	_start.text = tr("Enter the Swarm")
	page.add_child(_start)


func _add_map(index: int) -> void:
	var button := Button.new()
	button.name = "Map%d" % index
	button.theme_type_variation = &"QuietButton"
	button.toggle_mode = true
	button.button_group = _group
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 58)
	button.text = "   " + tr(SwarmMaps.map_name(index))
	button.pressed.connect(func() -> void:
		AudioManager.play(&"tap")
		_show(index))
	button.focus_entered.connect(func() -> void:
		if GamepadManager.wants_focus():
			button.set_pressed_no_signal(true)
			_show(index))
	_list.add_child(button)


func _show(index: int) -> void:
	_map = index
	_note.text = tr(SwarmMaps.map_note(index))
	var button := _list.get_node_or_null("Map%d" % index) as Button
	if button != null:
		button.set_pressed_no_signal(true)


func _hints() -> Array:
	return [[&"ui_accept", "Select"], [&"ui_cancel", "Back"]]


func _first_focus() -> Control:
	return _list.get_node_or_null("Map%d" % _map) as Control


func _link_focus() -> void:
	var maps := UiFocus.all_in(_list)
	for i in maps.size():
		UiFocus.link(maps[i], SIDE_TOP, maps[i - 1] if i > 0 else _back)
		# The last map leads on to the endless switch, or the switch would have no way back up.
		UiFocus.link(maps[i], SIDE_BOTTOM, maps[i + 1] if i + 1 < maps.size() else _endless)
	UiFocus.link(_back, SIDE_BOTTOM, maps[0] if not maps.is_empty() else _start)
	UiFocus.link(_endless, SIDE_TOP, maps[maps.size() - 1] if not maps.is_empty() else _back)
	UiFocus.link(_endless, SIDE_BOTTOM, _start)
	UiFocus.link(_start, SIDE_TOP, _endless)
	UiFocus.link(_start, SIDE_BOTTOM, _back)


func _retranslate() -> void:
	if not is_node_ready() or _list == null:
		return
	_back.text = tr("Back")
	_start.text = tr("Enter the Swarm")
	_endless.text = tr("Endless run: the waves never stop")
	_note.text = tr(SwarmMaps.map_note(_map))
	for i in SwarmMaps.count():
		var button := _list.get_node_or_null("Map%d" % i) as Button
		if button != null:
			button.text = "   " + tr(SwarmMaps.map_name(i))


func _on_start() -> void:
	AudioManager.play(&"flare")
	Game.start_swarm(_map, _endless.button_pressed)


func _go_back() -> void:
	AudioManager.play(&"back")
	Game.go_to(Game.MENU)
