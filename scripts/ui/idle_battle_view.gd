extends Control
## The Idle Realm battle screen: five against five, played out by IdleBattle. Each fighter has a
## name plate, a health bar and a Rage bar; hits throw floating numbers, Ultimates flash the row,
## and the speed can be turned up to 3x or skipped outright.

signal finished(won: bool)

const ROW_SIZE := Vector2(300, 62)

var battle: IdleBattle
var title_text: String = ""
var _rows: Dictionary = {}
var _log: Label
var _banner: Label
var _continue: Button
var _speeds: Array[Button] = []
var _skip: Button
var _done: bool = false
var _shown: float = 0.0


func open(new_battle: IdleBattle, headline: String) -> void:
	battle = new_battle
	title_text = headline
	_done = false
	AudioManager.play_music(&"idle_battle")
	_build()
	_set_speed(Idle.speed)
	_refresh_all()
	GamepadManager.open_scope(self, _first_focus, true)


func _first_focus() -> Control:
	return _continue if _done else _speeds[clampi(Idle.speed - 1, 0, 2)]


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.90)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		safe.add_theme_constant_override("margin_" + side, 26)
	for side: String in ["top", "bottom"]:
		safe.add_theme_constant_override("margin_" + side, 16)
	add_child(safe)
	var page := VBoxContainer.new()
	page.name = "Page"
	page.add_theme_constant_override("separation", 8)
	safe.add_child(page)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	page.add_child(top)
	var heading := Label.new()
	heading.theme_type_variation = &"PanelHeading"
	heading.text = title_text
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	_banner = Label.new()
	_banner.theme_type_variation = &"Heading"
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_banner)
	for rate in 3:
		var button := Button.new()
		button.text = "%dx" % (rate + 1)
		button.theme_type_variation = &"QuietButton"
		button.custom_minimum_size = Vector2(64, 46)
		button.pressed.connect(_set_speed.bind(rate + 1))
		top.add_child(button)
		_speeds.append(button)
	_skip = Button.new()
	_skip.text = tr("Skip")
	_skip.theme_type_variation = &"QuietButton"
	_skip.custom_minimum_size = Vector2(96, 46)
	_skip.pressed.connect(_on_skip)
	top.add_child(_skip)

	var field := HBoxContainer.new()
	field.add_theme_constant_override("separation", 18)
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(field)
	field.add_child(_side_column(0))
	var versus := Label.new()
	versus.text = "VS"
	versus.theme_type_variation = &"Banner"
	versus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	field.add_child(versus)
	field.add_child(_side_column(1))

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	page.add_child(bottom)
	_log = Label.new()
	_log.theme_type_variation = &"PanelText"
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.text = tr("The formations close.")
	bottom.add_child(_log)
	_continue = Button.new()
	_continue.text = tr("Continue")
	_continue.custom_minimum_size = Vector2(190, 54)
	_continue.disabled = true
	_continue.pressed.connect(_on_continue)
	bottom.add_child(_continue)


func _side_column(side: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.theme_type_variation = &"PanelSmall"
	label.text = tr("Your squad") if side == 0 else tr("The enemy")
	column.add_child(label)
	var units: Array[Dictionary] = battle.allies if side == 0 else battle.foes
	for unit: Dictionary in units:
		column.add_child(_unit_row(unit))
	if units.is_empty():
		var empty := Label.new()
		empty.theme_type_variation = &"PanelText"
		empty.text = tr("Nobody here")
		column.add_child(empty)
	return column


func _unit_row(unit: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	panel.custom_minimum_size = ROW_SIZE
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	panel.add_child(rows)
	var name_line := Label.new()
	name_line.theme_type_variation = &"PanelSmall"
	name_line.text = "%s  Lv %d" % [unit["name"], int(unit["level"])]
	if bool(unit.get("boss", false)):
		name_line.text = "★ " + name_line.text
	var character := Roster.character(StringName(unit["id"]))
	if character != null:
		var rarity := IdleData.rarity_of(character)
		if rarity >= IdleData.Rarity.SSR:
			name_line.add_theme_color_override("font_color", IdleData.rarity_color(rarity))
	rows.add_child(name_line)
	var hp := ProgressBar.new()
	hp.theme_type_variation = &"StatBar"
	hp.show_percentage = false
	hp.custom_minimum_size = Vector2(0, 16)
	hp.max_value = 1.0
	hp.value = 1.0
	rows.add_child(hp)
	var rage := ProgressBar.new()
	rage.theme_type_variation = &"BossBar"
	rage.show_percentage = false
	rage.custom_minimum_size = Vector2(0, 7)
	rage.max_value = IdleBattle.RAGE_MAX
	rage.value = 0.0
	rows.add_child(rage)
	_rows["%d:%d" % [int(unit["side"]), int(unit["slot"])]] = {"panel": panel, "hp": hp, "rage": rage, "name": name_line}
	return panel


func _unit_of(side: int, slot: int) -> Dictionary:
	for unit: Dictionary in (battle.allies if side == 0 else battle.foes):
		if int(unit["slot"]) == slot:
			return unit
	return {}


func _refresh_all() -> void:
	for side in 2:
		var units: Array[Dictionary] = battle.allies if side == 0 else battle.foes
		for unit: Dictionary in units:
			_refresh(unit)


func _refresh(unit: Dictionary) -> void:
	var row: Dictionary = _rows.get("%d:%d" % [int(unit["side"]), int(unit["slot"])], {})
	if row.is_empty():
		return
	var hp: ProgressBar = row["hp"]
	hp.value = float(unit["hp"]) / maxf(1.0, float(unit["max_hp"]))
	var rage: ProgressBar = row["rage"]
	rage.value = float(unit["rage"])
	var panel: PanelContainer = row["panel"]
	panel.modulate = Color(1, 1, 1, 1) if bool(unit["alive"]) else Color(0.5, 0.5, 0.58, 0.75)


func _set_speed(rate: int) -> void:
	Idle.speed = clampi(rate, 1, 3)
	battle.speed = float(Idle.speed)
	for i in _speeds.size():
		_speeds[i].disabled = i + 1 == Idle.speed


func _process(delta: float) -> void:
	if battle == null or _done:
		return
	battle.speed = float(Idle.speed)
	var events := battle.step(delta)
	for event: Dictionary in events:
		_show(event)
	if not events.is_empty():
		_refresh_all()
	if battle.over:
		_finish()


func _show(event: Dictionary) -> void:
	var side := int(event.get("side", 0))
	var slot := int(event.get("slot", 0))
	var unit := _unit_of(side, slot)
	match String(event.get("kind", "")):
		"hit", "block":
			_float_number(side, slot, str(event.get("amount", 0)), Color(1.0, 0.72, 0.58))
		"heal":
			_float_number(side, slot, "+" + str(event.get("amount", 0)), Color(0.55, 1.0, 0.66))
		"down":
			_log.text = tr("%s falls") % String(unit.get("name", "?"))
			_float_number(side, slot, tr("Down"), Color(1.0, 0.45, 0.45))
		"ult":
			var name := String(unit.get("name", "?"))
			var character := Roster.character(StringName(unit.get("id", "")))
			_log.text = tr("%s unleashes %s") % [name, tr(character.ultimate_title)] if character != null else tr("%s unleashes an Ultimate") % name
			_flash(side)
		"end":
			pass


func _float_number(side: int, slot: int, text: String, tone: Color) -> void:
	var row: Dictionary = _rows.get("%d:%d" % [side, slot], {})
	if row.is_empty():
		return
	var label := Label.new()
	label.theme_type_variation = &"PanelBold"
	label.text = text
	label.add_theme_color_override("font_color", tone)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 0.9))
	add_child(label)
	var panel: Control = row["panel"]
	label.global_position = panel.global_position + Vector2(panel.size.x * 0.5, panel.size.y * 0.1)
	var drift := Vector2(randf_range(-14.0, 14.0), -46.0)
	var tween := create_tween()
	tween.set_parallel()
	tween.tween_property(label, "global_position", label.global_position + drift, 0.75).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.75).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)


func _flash(side: int) -> void:
	var units: Array[Dictionary] = battle.allies if side == 0 else battle.foes
	for unit: Dictionary in units:
		var row: Dictionary = _rows.get("%d:%d" % [int(unit["side"]), int(unit["slot"])], {})
		if row.is_empty():
			continue
		var panel: Control = row["panel"]
		var tween := create_tween()
		tween.tween_property(panel, "modulate", Color(1.6, 1.35, 0.9, 1.0), 0.10)
		tween.tween_property(panel, "modulate", Color(1, 1, 1, 1), 0.30)


func _on_skip() -> void:
	if battle == null or _done:
		return
	battle.settle()
	_refresh_all()
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	_refresh_all()
	_skip.disabled = true
	for button in _speeds:
		button.disabled = true
	_continue.disabled = false
	_banner.text = tr("Victory") if battle.won else tr("Defeat")
	_banner.add_theme_color_override("font_color", Color(0.62, 1.0, 0.7) if battle.won else Color(1.0, 0.55, 0.55))
	_log.text = tr("The stage is yours") if battle.won else tr("Your squad was beaten")
	if GamepadManager.wants_focus():
		_continue.grab_focus()


func _on_continue() -> void:
	var result := battle != null and battle.won
	AudioManager.play_music(&"idle_lobby")
	finished.emit(result)
	if is_instance_valid(self):
		GamepadManager.close_scope(self)
		queue_free()
