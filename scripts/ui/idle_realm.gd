extends Screen
## The Idle Realm: a quiet room where lamps gather Glims on their own. The player collects
## what has gathered and spends it on keepers (more Glims per second) and lanterns (more hours
## kept while away). Built in code so it needs no art beyond the theme.

const CARD_MIN := Vector2(0, 116)

var _lantern: Lampart
var _back: Button
var _keeper_text: Label
var _lantern_text: Label
var _waiting: Label
var _rate: Label
var _fill: Label
var _glow: Label
var _keepers: Button
var _lanterns: Button
var _take: Button


## The lantern drawn behind the numbers: a slow flame and a halo of motes.
class Lampart extends Control:
	var light: Color = Color("f0a850")
	var glow: Color = Color("ffd8a0")
	var time: float = 0.0
	var amount: float = 0.0

	func _process(delta: float) -> void:
		time += delta
		queue_redraw()

	func _draw() -> void:
		var middle := size * 0.5
		var unit := minf(size.x, size.y) * 0.5
		var swell := 0.92 + 0.08 * sin(time * 1.7) + 0.04 * sin(time * 3.1)
		# Halo.
		for i in 7:
			var radius := unit * (0.34 + 0.085 * i) * swell
			draw_circle(middle, radius, Color(glow, 0.030 * (7 - i) / 7.0 * (0.6 + amount)))
		# Motes drifting up out of the flame.
		for i in 14:
			var phase := fmod(time * (0.16 + 0.05 * (i % 5)) + i * 0.37, 1.0)
			var across := sin(i * 2.3 + time * 0.6) * unit * 0.30
			var at := middle + Vector2(across, unit * (0.36 - phase * 1.1))
			draw_circle(at, unit * 0.016 * (1.0 - phase), Color(glow, 0.7 * (1.0 - phase) * (0.4 + amount)))
		# The lantern body: a paper shell with ribs and a brass cap.
		var body := Rect2(middle - Vector2(unit * 0.26, unit * 0.24), Vector2(unit * 0.52, unit * 0.56))
		draw_rect(body, Color(light, 0.22 + 0.16 * amount), true)
		draw_rect(body, Color(glow, 0.55), false, unit * 0.012)
		for i in 5:
			var y := body.position.y + body.size.y * (i + 1) / 6.0
			draw_line(Vector2(body.position.x, y), Vector2(body.end.x, y), Color(glow, 0.20), unit * 0.006)
		var flame := middle + Vector2(0, unit * 0.10)
		for i in 5:
			var tall := unit * (0.10 - i * 0.016) * (1.0 + 0.12 * sin(time * 6.0 + i))
			draw_circle(flame + Vector2(0, -i * tall * 0.5), tall, Color(glow, 0.16 + 0.05 * i))
		draw_line(middle - Vector2(0, unit * 0.30), middle - Vector2(0, unit * 0.36), Color(glow, 0.7), unit * 0.012)
		draw_circle(middle - Vector2(0, unit * 0.38), unit * 0.030, Color(light, 0.9))


func _ready() -> void:
	AudioManager.play_music(&"menu")
	_build()
	_back.pressed.connect(_go_back)
	_take.pressed.connect(_on_collect)
	_keepers.pressed.connect(_on_keeper)
	_lanterns.pressed.connect(_on_lantern)
	Realm.changed.connect(_refresh)
	_refresh()
	%Stage.show_fighter(Save.selected_character(), Save.worn_suit(Save.selected))
	arrive()
	UiMotion.cascade(page(), 0.07, 0.2)


func _build() -> void:
	var safe := MarginContainer.new()
	safe.name = "Safe"
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.add_theme_constant_override("margin_left", 44)
	safe.add_theme_constant_override("margin_right", 44)
	safe.add_theme_constant_override("margin_top", 36)
	safe.add_theme_constant_override("margin_bottom", 36)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var page := VBoxContainer.new()
	page.name = "Page"
	page.add_theme_constant_override("separation", 14)
	safe.add_child(page)

	var row := HBoxContainer.new()
	row.name = "Row"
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
	heading.add_theme_font_size_override("font_size", 54)
	heading.text = tr("Idle Realm")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heading)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(520, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	columns.add_child(left)

	_lantern = Lampart.new()
	_lantern.name = "Lamp"
	_lantern.custom_minimum_size = Vector2(0, 300)
	_lantern.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_lantern)

	_waiting = Label.new()
	_waiting.name = "Waiting"
	_waiting.theme_type_variation = &"Title"
	_waiting.add_theme_font_size_override("font_size", 66)
	_waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_waiting)

	_glow = Label.new()
	_glow.name = "Gather"
	_glow.theme_type_variation = &"PanelText"
	_glow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_glow)

	var take := Button.new()
	take.name = "Collect"
	take.custom_minimum_size = Vector2(0, 78)
	take.add_theme_font_size_override("font_size", 32)
	take.text = tr("Gather the light")
	left.add_child(take)
	_take = take

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(520, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 16)
	columns.add_child(right)

	var rate_card := _card(right, "Rate")
	_rate = _label(rate_card, "Rate")
	_fill = _label(rate_card, "Fill")

	_keepers = _upgrade(right, "Keeper")
	_lanterns = _upgrade(right, "Lantern")


## A small panel with a heading; returns its body VBox.
func _card(parent: Control, id: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = id + "Panel"
	panel.theme_type_variation = &"RowPanel"
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	panel.add_child(body)
	return body


func _label(parent: Control, id: String) -> Label:
	var line := Label.new()
	line.name = id
	line.theme_type_variation = &"PanelText"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(line)
	return line


func _upgrade(parent: Control, id: String) -> Button:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	panel.add_child(body)
	var line := _label(body, id + "Text")
	if id == "Keeper":
		_keeper_text = line
	else:
		_lantern_text = line
	var button := Button.new()
	button.name = id
	button.custom_minimum_size = Vector2(0, 62)
	button.theme_type_variation = &"QuietButton"
	button.add_theme_font_size_override("font_size", 24)
	body.add_child(button)
	return button


func page() -> Node:
	return get_node_or_null("Safe/Page")


func _hints() -> Array:
	return [[&"ui_accept", "Select"], [&"ui_cancel", "Back"]]


func _first_focus() -> Control:
	return _take


func _link_focus() -> void:
	UiFocus.rows([[_back], [_take, _keepers, _lanterns]])


func _retranslate() -> void:
	if not is_node_ready() or _waiting == null:
		return
	_back.text = tr("Back")
	_take.text = tr("Gather the light")
	_refresh()


func _refresh() -> void:
	if _waiting == null:
		return
	var amount := Realm.waiting()
	_waiting.text = str(amount)
	_glow.text = tr("Light gathered while you were away") if amount > 0 else tr("The lamps are thinking")
	_lantern.amount = clampf(float(amount) / 600.0, 0.0, 1.0)
	_take.disabled = amount <= 0
	_rate.text = tr("Each hour brings about %d Glims") % roundi(Realm.per_hour())
	_fill.text = tr("The store holds %s of light") % _hours(Realm.fill_hours())
	_keeper_text.text = tr("Keepers: %d. Each one gathers more.") % Realm.keepers
	_keepers.text = tr("Hire a keeper  %d") % Realm.keeper_cost() if Realm.can_buy_keepers() else tr("No more room for keepers")
	_keepers.disabled = not Realm.can_buy_keepers() or Save.glims < Realm.keeper_cost()
	_lantern_text.text = tr("Lanterns: %d. Each one keeps another hour.") % Realm.lanterns
	_lanterns.text = tr("Hang a lantern  %d") % Realm.lantern_cost() if Realm.can_buy_lanterns() else tr("The rafters are full")
	_lanterns.disabled = not Realm.can_buy_lanterns() or Save.glims < Realm.lantern_cost()


func _hours(value: float) -> String:
	return tr("%.1f hours") % value


func _on_collect() -> void:
	var amount := Realm.collect()
	if amount > 0:
		Save.add_glims(amount)
		AudioManager.play(&"glim")
		UiMotion.glide_in(_waiting, Vector2(0, 12), 0.3)
	_refresh()


func _on_keeper() -> void:
	if Realm.buy_keeper():
		AudioManager.play(&"buy")
		_refresh()


func _on_lantern() -> void:
	if Realm.buy_lantern():
		AudioManager.play(&"buy")
		_refresh()


func _go_back() -> void:
	AudioManager.play(&"back")
	Realm.save_realm()
	Save.save_game()
	Game.go_to(Game.MENU)
