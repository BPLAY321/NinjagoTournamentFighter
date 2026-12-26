extends Screen
## The Workshop: train stats, buy suits and recruit fighters.

@onready var _stage: FighterStage = %Stage
@onready var _name: Label = %FighterName
@onready var _hint: Label = %Hint
@onready var _tabs: TabContainer = %Tabs
@onready var _training: VBoxContainer = %TrainingList
@onready var _wardrobe: VBoxContainer = %SuitList
@onready var _recruits: VBoxContainer = %RecruitList

var _viewing: String = ""


func _ready() -> void:
	AudioManager.play_music(&"menu")
	%Back.pressed.connect(_go_back)
	%Previous.pressed.connect(_cycle.bind(-1))
	%Next.pressed.connect(_cycle.bind(1))
	_viewing = Save.selected
	_tabs.tab_changed.connect(_on_tab)
	_refresh()
	arrive()


## Training looks at the weapon, suits at the clothes, recruiting at the whole fighter.
func _on_tab(tab: int) -> void:
	AudioManager.play(&"tap")
	_stage.look([&"weapon", &"suit", &"shop"][tab])


func _hints() -> Array:
	return [[&"ui_accept", "Select"], [[&"tab_left", &"tab_right"], "Page"], [&"ui_cancel", "Back"]]


func _tab_box() -> TabContainer:
	return _tabs


func _first_focus() -> Control:
	return UiFocus.first_in(_tabs.get_current_tab_control())


func _link_focus() -> void:
	var rows := UiFocus.all_in(_tabs.get_current_tab_control())
	for i in rows.size():
		UiFocus.link(rows[i], SIDE_TOP, rows[i - 1] if i > 0 else %Back)
		UiFocus.link(rows[i], SIDE_BOTTOM, rows[mini(i + 1, rows.size() - 1)])
		UiFocus.link(rows[i], SIDE_LEFT, %Next)
		UiFocus.link(rows[i], SIDE_RIGHT, rows[i])
	UiFocus.link(%Previous, SIDE_RIGHT, %Next)
	UiFocus.link(%Previous, SIDE_LEFT, %Previous)
	UiFocus.link(%Next, SIDE_LEFT, %Previous)
	for button: Button in [%Previous, %Next]:
		UiFocus.link(button, SIDE_TOP, %Back)
	UiFocus.link(%Back, SIDE_BOTTOM, %Previous)
	if not rows.is_empty():
		for button: Button in [%Back, %Next]:
			UiFocus.link(button, SIDE_RIGHT, rows[0])


## Which row of the open page has the focus, or -1.
func _focused_row() -> int:
	var owner_now := get_viewport().gui_get_focus_owner()
	return UiFocus.all_in(_tabs.get_current_tab_control()).find(owner_now) if owner_now != null else -1


## Every purchase rebuilds the rows; the focus stays on the line it was on.
func _restore_focus(row: int) -> void:
	_link_focus()
	var rows := UiFocus.all_in(_tabs.get_current_tab_control())
	if row >= 0 and not rows.is_empty() and GamepadManager.wants_focus():
		rows[mini(row, rows.size() - 1)].grab_focus()


func _cycle(step: int) -> void:
	var order: Array[String] = []
	for fighter in Roster.playable():
		if Save.is_unlocked(String(fighter.id)):
			order.append(String(fighter.id))
	_viewing = order[posmod(order.find(_viewing) + step, order.size())]
	AudioManager.play(&"tap")
	_refresh()


func _refresh() -> void:
	var row := _focused_row() if is_node_ready() else -1
	var data := Roster.character(_viewing)
	_stage.show_fighter(data, Save.worn_suit(_viewing))
	_name.text = data.display_name
	Badge.fill(%Badges, data)
	# The Workshop names the fighter's art as well as the element's temperament.
	_hint.text = ElementLibrary.status_text(data.element)
	if data.art != "":
		_hint.text = tr(data.art) + "  ·  " + _hint.text
	_fill_training()
	_fill_wardrobe()
	_fill_recruits()
	UiMotion.wire(_tabs)
	if is_node_ready():
		_restore_focus.call_deferred(row)


func _clear(list: Node) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()


## A strip: text on the left, one button on the right.
func _row(list: Node, heading: String, detail: String, button_text: String, enabled: bool, action: Callable,
		swatch: Color = Color.TRANSPARENT, fighter: CharacterData = null) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(row)
	if fighter != null:
		# A face, where there used to be only a coloured bar.
		var face := PortraitChip.new()
		face.show_fighter(fighter, not enabled)
		row.add_child(face)
	elif swatch.a > 0.0:
		var chip := ColorRect.new()
		chip.color = swatch
		chip.custom_minimum_size = Vector2(14, 0)
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(chip)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(words)
	for line: Array in [[heading, &"PanelBold"], [detail, &"PanelSmall"]]:
		var label := Label.new()
		label.text = line[0]
		label.theme_type_variation = line[1]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(label)
	var button := Button.new()
	button.text = button_text
	button.disabled = not enabled
	button.custom_minimum_size = Vector2(168, 54)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(action)
	row.add_child(button)
	list.add_child(panel)


func _fill_training() -> void:
	_clear(_training)
	for stat in Save.STATS:
		var level := Save.level(_viewing, stat)
		var cost := Save.upgrade_cost(_viewing, stat)
		var full := level >= Save.MAX_LEVEL
		_row(
			_training, "%s   %d / %d" % [tr(Save.STAT_NAMES[stat]), level, Save.MAX_LEVEL], tr("%s per level") % tr(Save.STAT_TEXT[stat]),
			"Full" if full else tr("Train  %s") % grouped(cost), not full and Save.glims >= cost, _train.bind(stat)
		)


func _train(stat: String) -> void:
	AudioManager.play(&"buy" if Save.upgrade(_viewing, stat) else &"deny")
	_refresh.call_deferred()


func _fill_wardrobe() -> void:
	_clear(_wardrobe)
	for suit in Roster.suits:
		var id := String(suit.id)
		var owned := Save.owns_suit(_viewing, id)
		var worn := Save.worn_suit(_viewing) == suit
		var text := "Wearing" if worn else ("Wear" if owned else tr("Buy  %s") % grouped(suit.price))
		var swatch := Roster.character(_viewing).look.main.lerp(suit.robe, suit.tint)
		_row(_wardrobe, suit.display_name, suit.perk, text, not worn and (owned or Save.glims >= suit.price), _dress.bind(id), swatch)


func _dress(suit_id: String) -> void:
	if Save.owns_suit(_viewing, suit_id):
		Save.wear_suit(_viewing, suit_id)
		AudioManager.play(&"tap")
	else:
		AudioManager.play(&"buy" if Save.buy_suit(_viewing, suit_id) else &"deny")
	_refresh.call_deferred()


func _fill_recruits() -> void:
	_clear(_recruits)
	var locked := Roster.playable().filter(func(c: CharacterData) -> bool: return not Save.is_unlocked(String(c.id)))
	locked.sort_custom(func(a: CharacterData, b: CharacterData) -> bool: return a.price < b.price)
	if locked.is_empty():
		var label := Label.new()
		label.theme_type_variation = &"PanelBold"
		label.text = "Every fighter has joined you."
		_recruits.add_child(label)
		return
	for fighter: CharacterData in locked:
		var detail := "%s  ·  %s  ·  %s" % [tr(ElementLibrary.title(fighter.element)), tr(fighter.weapon_name()), tr(fighter.ultimate_name())]
		_row(_recruits, fighter.display_name, detail, tr("Unlock  %s") % grouped(fighter.price), Save.glims >= fighter.price,
			_recruit.bind(String(fighter.id)), ElementLibrary.color(fighter.element), fighter)


func _recruit(id: String) -> void:
	if Save.unlock(id):
		AudioManager.play(&"buy")
		_viewing = id
	else:
		AudioManager.play(&"deny")
	_refresh.call_deferred()
