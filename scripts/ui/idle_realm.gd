extends Screen
## The Idle Realm, in the shape of a gacha team RPG: a hub with the featured fighter and the AFK
## chest, and tabs for the campaign, the roster, the formation, the Astral Gate, the ranked arena
## and the achievements. Everything is built in code, so it needs no art beyond the theme.
##
## Gold, Hero EXP and Awakening Materials come from the chest and from battles. Astral Gems only
## ever come from achievements and the arena -- never from idling.

const TAB_HUB := 0
const TAB_BATTLE := 1
const TAB_HEROES := 2
const TAB_FORMATION := 3
const TAB_SUMMON := 4
const TAB_ARENA := 5
const TAB_ACHIEVEMENTS := 6
const TAB_NAMES: Array[String] = ["Hub", "Battle", "Heroes", "Formation", "Summon", "Arena", "Achievements"]
## How many heroes the roster list shows at once: enough to see a squad, not enough to lag a phone.
const LIST_LIMIT := 40

var _tabs: TabContainer
var _back: Button
var _gold: Label
var _exp: Label
var _mats: Label
var _gems: Label
## Hub.
var _stage_label: Label
var _chest_time: Label
var _chest_gold: Label
var _chest_exp: Label
var _chest_mats: Label
var _claim: Button
var _chest_pulse: Tween
var _pulsing: bool = false
var _chest_art: RealmChest
var _podium: HeroPodium
var _reveal: SummonReveal
var _squad_power: Label
var _aura: Label
var _featured_name: Label
var _featured_note: Label
## Battle.
var _battle_stage: Label
var _battle_note: Label
var _battle_fight: Button
var _auto: CheckButton
var _speed_buttons: Array[Button] = []
var _battle_result: Label
## Heroes.
var _hero_list: VBoxContainer
var _hero_detail: VBoxContainer
var _hero_note: Label
var _picked_hero: String = ""
## Formation.
var _slot_buttons: Array[Button] = []
var _slot_picked: int = 0
var _formation_note: Label
var _formation_aura: Label
var _assign_list: VBoxContainer
## Summon.
var _summon_note: Label
var _summon_one: Button
var _summon_ten: Button
var _summon_results: VBoxContainer
## Arena.
var _arena_note: Label
var _arena_points: Label
var _arena_offers: VBoxContainer
var _arena_result: Label
## Achievements.
var _achievements: VBoxContainer
var _achievement_note: Label
var _battle_view: Control
var _dirty: bool = false


func _ready() -> void:
	AudioManager.play_music(&"idle_lobby")
	_build()
	_back.pressed.connect(_go_back)
	Idle.changed.connect(_on_idle_changed)
	# The wallet and the chest are the only things that move on their own: a slow beat is plenty,
	# and a light one keeps a phone from heating up while the player reads a menu.
	var beat := Timer.new()
	beat.wait_time = 0.5
	beat.timeout.connect(_on_beat)
	add_child(beat)
	beat.start()
	_refresh_wallet()
	_refresh_hub()
	_refresh_battle()
	_show_featured()
	arrive()
	UiMotion.cascade(_tabs.get_current_tab_control(), 0.05, 0.15)
	_rebuild_heroes()
	_rebuild_formation()
	_rebuild_achievements()
	_refresh_summon()
	_rebuild_arena()


func _hints() -> Array:
	return [[&"ui_accept", "Select"], [&"ui_cancel", "Back"], [&"tab_left", "Page"]]


func _on_idle_changed() -> void:
	_dirty = true


func _on_beat() -> void:
	if _dirty:
		_dirty = false
		_refresh_wallet()
		_refresh_hub()
		_link_focus.call_deferred()


# --- Building -----------------------------------------------------------------

func _build() -> void:
	var safe := MarginContainer.new()
	safe.name = "Safe"
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.add_theme_constant_override("margin_left", 22)
	safe.add_theme_constant_override("margin_right", 22)
	safe.add_theme_constant_override("margin_top", 12)
	safe.add_theme_constant_override("margin_bottom", 12)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var page := VBoxContainer.new()
	page.name = "Page"
	page.add_theme_constant_override("separation", 8)
	safe.add_child(page)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	page.add_child(top)
	_back = Button.new()
	_back.name = "Back"
	_back.text = tr("Back")
	_back.theme_type_variation = &"QuietButton"
	_back.custom_minimum_size = Vector2(130, 50)
	top.add_child(_back)
	var heading := Label.new()
	heading.theme_type_variation = &"Heading"
	heading.text = tr("Idle Realm")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	_gold = _coin(top, &"Gold")
	_exp = _coin(top, &"Exp")
	_mats = _coin(top, &"Mats")
	_gems = _coin(top, &"Gems")

	_tabs = TabContainer.new()
	_tabs.name = "Pages"
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_constant_override("side_margin", 0)
	page.add_child(_tabs)
	for name in TAB_NAMES:
		var scroll := ScrollContainer.new()
		scroll.name = name
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		var body := VBoxContainer.new()
		body.name = "Body"
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 8)
		scroll.add_child(body)
		_tabs.add_child(scroll)
	_tabs.set_tab_title(TAB_HUB, tr("Hub"))
	_tabs.set_tab_title(TAB_BATTLE, tr("Battle"))
	_tabs.set_tab_title(TAB_HEROES, tr("Heroes"))
	_tabs.set_tab_title(TAB_FORMATION, tr("Formation"))
	_tabs.set_tab_title(TAB_SUMMON, tr("Summon"))
	_tabs.set_tab_title(TAB_ARENA, tr("Arena"))
	_tabs.set_tab_title(TAB_ACHIEVEMENTS, tr("Achievements"))
	_build_hub(_body(TAB_HUB))
	_build_battle(_body(TAB_BATTLE))
	_build_heroes(_body(TAB_HEROES))
	_build_formation(_body(TAB_FORMATION))
	_build_summon(_body(TAB_SUMMON))
	_build_arena(_body(TAB_ARENA))
	_build_achievements(_body(TAB_ACHIEVEMENTS))
	_tabs.tab_changed.connect(_on_tab_changed)
	_tabs.current_tab = TAB_HUB


func _body(index: int) -> VBoxContainer:
	return _tabs.get_child(index).get_node("Body") as VBoxContainer


func _coin(parent: Control, which: StringName) -> Label:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	parent.add_child(box)
	var title := Label.new()
	title.theme_type_variation = &"PanelSmall"
	match which:
		&"Gold":
			title.text = tr("Gold")
		&"Exp":
			title.text = tr("EXP")
		&"Mats":
			title.text = tr("Mats")
		_:
			title.text = tr("Gems")
	box.add_child(title)
	var value := Label.new()
	value.theme_type_variation = &"PanelBold"
	value.custom_minimum_size = Vector2(84, 0)
	box.add_child(value)
	return value


func _panel(parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	panel.add_child(body)
	return body


func _line(parent: Control, text: String, variation: StringName = &"PanelText", size: int = 0) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if size > 0:
		label.add_theme_font_size_override(&"font_size", size)
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, height: int = 46) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, height)
	button.add_theme_font_size_override(&"font_size", 22)
	parent.add_child(button)
	return button


# --- Hub ----------------------------------------------------------------------

func _build_hub(body: VBoxContainer) -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	body.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	columns.add_child(right)

	var chest := _panel(left)
	_line(chest, tr("AFK Chest"), &"PanelHeading", 26)
	_chest_art = RealmChest.new()
	_chest_art.name = "Chest"
	_chest_art.tapped.connect(_on_chest_tapped)
	chest.add_child(_chest_art)
	_stage_label = _line(chest, "", &"PanelBold", 22)
	_chest_time = _line(chest, "", &"PanelSmall")
	_chest_gold = _line(chest, "", &"PanelText")
	_chest_exp = _line(chest, "", &"PanelText")
	_chest_mats = _line(chest, "", &"PanelText")
	_claim = _button(chest, tr("Claim"), 52)
	_claim.pressed.connect(_on_claim)
	# The chest pulses while there is something in it: the one thing on this screen that wants a tap.
	_chest_pulse = create_tween().set_loops()
	_chest_pulse.tween_property(_claim, "modulate", Color(1.25, 1.18, 1.0, 1.0), 0.85).set_trans(Tween.TRANS_SINE)
	_chest_pulse.tween_property(_claim, "modulate", Color(1, 1, 1, 1), 0.85).set_trans(Tween.TRANS_SINE)
	_chest_pulse.pause()

	var squad := _panel(right)
	_line(squad, tr("Your squad"), &"PanelHeading", 26)
	_podium = HeroPodium.new()
	_podium.name = "Podium"
	squad.add_child(_podium)
	_squad_power = _line(squad, "", &"PanelBold", 22)
	_aura = _line(squad, "", &"PanelText")
	_featured_name = _line(squad, "", &"PanelBold", 24)
	_featured_note = _line(squad, "", &"PanelSmall")

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	body.add_child(nav)
	var shortcuts: Array = [
		[tr("Battle"), TAB_BATTLE], [tr("Heroes"), TAB_HEROES], [tr("Formation"), TAB_FORMATION],
		[tr("Summon"), TAB_SUMMON], [tr("Arena"), TAB_ARENA], [tr("Achievements"), TAB_ACHIEVEMENTS],
	]
	for pair: Array in shortcuts:
		var button := _button(nav, String(pair[0]), 44)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = &"QuietButton"
		button.pressed.connect(_go_tab.bind(int(pair[1])))


# --- Battle -------------------------------------------------------------------

func _build_battle(body: VBoxContainer) -> void:
	var panel := _panel(body)
	_battle_stage = _line(panel, "", &"PanelHeading", 30)
	_battle_note = _line(panel, "", &"PanelText")
	_battle_fight = _button(panel, tr("Fight the stage"), 58)
	_battle_fight.pressed.connect(_on_fight)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	panel.add_child(tools)
	for rate in 3:
		var button := _button(tools, "%dx" % (rate + 1), 46)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = &"QuietButton"
		button.pressed.connect(_set_speed.bind(rate + 1))
		_speed_buttons.append(button)
	_auto = CheckButton.new()
	_auto.text = tr("Auto-advance stage")
	_auto.button_pressed = Idle.auto_stage
	_auto.toggled.connect(func(on: bool) -> void: Idle.auto_stage = on)
	panel.add_child(_auto)
	var stepping := HBoxContainer.new()
	stepping.add_theme_constant_override("separation", 8)
	panel.add_child(stepping)
	var back_stage := _button(stepping, tr("Earlier stage"), 46)
	back_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_stage.theme_type_variation = &"QuietButton"
	back_stage.pressed.connect(_step_stage.bind(-1))
	var next_stage := _button(stepping, tr("Later stage"), 46)
	next_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_stage.theme_type_variation = &"QuietButton"
	next_stage.pressed.connect(_step_stage.bind(1))
	_battle_result = _line(panel, "", &"PanelBold", 22)


# --- Heroes -------------------------------------------------------------------

func _build_heroes(body: VBoxContainer) -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	body.add_child(columns)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(430, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	columns.add_child(scroll)
	_hero_list = VBoxContainer.new()
	_hero_list.add_theme_constant_override("separation", 6)
	_hero_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_hero_list)
	_hero_detail = VBoxContainer.new()
	_hero_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_detail.add_theme_constant_override("separation", 8)
	columns.add_child(_hero_detail)
	_hero_note = _line(body, "", &"PanelSmall")


func _rebuild_heroes() -> void:
	if _hero_list == null:
		return
	for child in _hero_list.get_children():
		child.queue_free()
	var ids: Array[String] = []
	for id: String in Idle.heroes:
		ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool: return Idle.power_of(a) > Idle.power_of(b))
	var shown := 0
	for id: String in ids:
		if shown >= LIST_LIMIT:
			break
		var character := Roster.character(StringName(id))
		if character == null:
			continue
		var stars := ""
		for i in Idle.stars_of(id):
			stars += "★"
		var button := Button.new()
		button.text = "%s  Lv %d  %s" % [character.display_name, Idle.level_of(id), stars]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 44)
		button.add_theme_font_size_override(&"font_size", 20)
		button.add_theme_color_override("font_color", IdleData.rarity_color(IdleData.rarity_of(character)))
		button.icon = PortraitIconCache.texture(character, Idle.variant_of(id))
		button.add_theme_constant_override("icon_max_width", 30)
		button.pressed.connect(_pick_hero.bind(id, button))
		_hero_list.add_child(button)
		shown += 1
	if _picked_hero == "" and not ids.is_empty():
		_picked_hero = ids[0]
	_show_hero()
	_hero_note.text = tr("%d heroes, showing %d") % [ids.size(), mini(ids.size(), LIST_LIMIT)]


func _pick_hero(id: String, button: Button) -> void:
	_picked_hero = id
	AudioManager.play(&"tap")
	_link_focus.call_deferred()
	for sibling in _hero_list.get_children():
		if sibling is Button:
			(sibling as Button).button_pressed = sibling == button
	_show_hero()


func _show_hero() -> void:
	if _hero_detail == null:
		return
	for child in _hero_detail.get_children():
		child.queue_free()
	var character := Roster.character(StringName(_picked_hero))
	if character == null or not Idle.owns(_picked_hero):
		_line(_hero_detail, tr("Pick a hero"), &"PanelHeading", 26)
		return
	var rarity := IdleData.rarity_of(character)
	var head := _line(_hero_detail, character.display_name, &"PanelHeading", 30)
	head.add_theme_color_override("font_color", IdleData.rarity_color(rarity))
	_line(_hero_detail, "%s  ·  %s" % [tr(character.title), IdleData.rarity_name(rarity)], &"PanelSmall")
	_line(_hero_detail, tr("Level %d of %d") % [Idle.level_of(_picked_hero), Idle.level_cap(_picked_hero)], &"PanelBold", 22)
	var stats := Idle.hero_stats(_picked_hero)
	_line(_hero_detail, tr("Health %d   Attack %d   Defence %d") % [roundi(stats["hp"]), roundi(stats["atk"]), roundi(stats["defence"])], &"PanelText")
	_line(_hero_detail, tr("Power %d") % Idle.power_of(_picked_hero), &"PanelBold")
	var cost := Idle.level_cost(_picked_hero)
	var level_button := _button(_hero_detail, tr("Level up  %d gold, %d EXP") % [int(cost["gold"]), int(cost["exp"])], 48)
	level_button.disabled = not Idle.can_level(_picked_hero)
	level_button.pressed.connect(_on_level)
	var star_cost := Idle.star_cost(_picked_hero)
	var star_button := _button(_hero_detail, tr("Star up  %d materials, %d shards") % [int(star_cost["mats"]), int(star_cost["shards"])], 48)
	star_button.disabled = not Idle.can_star(_picked_hero)
	star_button.pressed.connect(_on_star)
	_line(_hero_detail, tr("Shards: %d of the %d needed") % [Idle.shards_of(_picked_hero), int(star_cost["shards"])], &"PanelSmall")
	var gear := Idle.gear_of(_picked_hero)
	var gear_row := HBoxContainer.new()
	gear_row.add_theme_constant_override("separation", 6)
	_hero_detail.add_child(gear_row)
	for slot in IdleData.GEAR_SLOTS.size():
		var piece := Button.new()
		piece.text = "%s %d" % [tr(IdleData.GEAR_SLOTS[slot]), int(gear[slot])]
		piece.custom_minimum_size = Vector2(0, 44)
		piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piece.add_theme_font_size_override(&"font_size", 18)
		piece.theme_type_variation = &"QuietButton"
		piece.disabled = not Idle.can_gear(_picked_hero, slot)
		piece.pressed.connect(_on_gear.bind(slot))
		gear_row.add_child(piece)
	var featured := _button(_hero_detail, tr("Show in the hub"), 44)
	featured.theme_type_variation = &"QuietButton"
	featured.pressed.connect(func() -> void:
		Idle.set_featured(_picked_hero)
		_show_featured())


# --- Formation ----------------------------------------------------------------

func _build_formation(body: VBoxContainer) -> void:
	var panel := _panel(body)
	_line(panel, tr("Two in front, three behind"), &"PanelHeading", 26)
	var rows := HBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)
	for slot in IdleData.SLOTS:
		var button := _button(rows, IdleData.SLOT_NAMES[slot], 62)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_pick_slot.bind(slot))
		_slot_buttons.append(button)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	panel.add_child(tools)
	var auto := _button(tools, tr("Fill the empty slots"), 46)
	auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto.theme_type_variation = &"QuietButton"
	auto.pressed.connect(func() -> void:
		Idle.auto_squad()
		_rebuild_formation())
	_formation_aura = _line(panel, "", &"PanelBold", 22)
	_formation_note = _line(panel, "", &"PanelSmall")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 190)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	_assign_list = VBoxContainer.new()
	_assign_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_assign_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_assign_list)


func _pick_slot(slot: int) -> void:
	_slot_picked = clampi(slot, 0, IdleData.SLOTS - 1)
	AudioManager.play(&"tap")
	_rebuild_formation()
	_link_focus.call_deferred()


func _rebuild_formation() -> void:
	if _assign_list == null:
		return
	for slot in IdleData.SLOTS:
		var id := Idle.squad[slot]
		var character: CharacterData = Roster.character(StringName(id)) if id != "" else null
		var name := tr("Empty") if character == null else "%s  Lv %d" % [character.display_name, Idle.level_of(id)]
		_slot_buttons[slot].text = "%s%s" % [IdleData.SLOT_NAMES[slot], "\n" + name]
		_slot_buttons[slot].theme_type_variation = &"Button" if slot == _slot_picked else &"QuietButton"
	var aura := Idle.aura()
	_formation_aura.text = tr(String(aura["text"]))
	_formation_note.text = tr("Filling %s") % IdleData.SLOT_NAMES[_slot_picked]
	for child in _assign_list.get_children():
		child.queue_free()
	var ids: Array[String] = []
	for id: String in Idle.heroes:
		ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool: return Idle.power_of(a) > Idle.power_of(b))
	var shown := 0
	for id: String in ids:
		if shown >= LIST_LIMIT:
			break
		var character := Roster.character(StringName(id))
		if character == null:
			continue
		var label := "%s  Lv %d  ·  %s" % [character.display_name, Idle.level_of(id), IdleData.faction_name(IdleData.faction_of(character))]
		var button := _button(_assign_list, label, 42)
		button.theme_type_variation = &"QuietButton"
		button.add_theme_font_size_override(&"font_size", 19)
		button.icon = PortraitIconCache.texture(character, Idle.variant_of(id))
		button.add_theme_constant_override("icon_max_width", 28)
		button.pressed.connect(_assign.bind(id))
		if Idle.squad.has(id):
			button.add_theme_color_override("font_color", IdleData.rarity_color(IdleData.rarity_of(character)))
		shown += 1


func _assign(id: String) -> void:
	Idle.set_slot(_slot_picked, id)
	AudioManager.play(&"tap")
	_rebuild_formation()


# --- Summon -------------------------------------------------------------------

func _build_summon(body: VBoxContainer) -> void:
	var panel := _panel(body)
	_line(panel, tr("Astral Gate"), &"PanelHeading", 28)
	_line(panel, tr("R: 56%   SR: 28%   SSR: 13%   UR: 3%"), &"PanelText")
	_line(panel, tr("Gems come from achievements and the arena, never from idling."), &"PanelSmall")
	_summon_note = _line(panel, "", &"PanelBold", 22)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	_summon_one = _button(row, "", 56)
	_summon_one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summon_one.pressed.connect(_on_summon.bind(1))
	_summon_ten = _button(row, "", 56)
	_summon_ten.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summon_ten.pressed.connect(_on_summon.bind(10))
	_summon_results = VBoxContainer.new()
	_summon_results.add_theme_constant_override("separation", 4)
	body.add_child(_summon_results)


func _refresh_summon() -> void:
	if _summon_one == null:
		return
	_summon_one.text = tr("Summon once  %d") % IdleData.SUMMON_COST
	_summon_ten.text = tr("Summon ten  %d") % IdleData.SUMMON_TEN_COST
	_summon_one.disabled = not Idle.can_summon(1)
	_summon_ten.disabled = not Idle.can_summon(10)
	_summon_note.text = tr("Pity: %d of %d pulls towards a UR") % [Idle.pity, IdleData.PITY_UR]


func _on_summon(count: int) -> void:
	var results := Idle.summon(count)
	if results.is_empty():
		AudioManager.play(&"deny")
		return
	AudioManager.play(&"glim")
	for child in _summon_results.get_children():
		child.queue_free()
	if _reveal != null:
		_reveal.queue_free()
	_reveal = SummonReveal.new()
	_reveal.name = "Reveal"
	add_child(_reveal)
	_reveal.closed.connect(_on_reveal_closed)
	_reveal.open(results)
	for offer: Dictionary in results:
		var rarity := int(offer["rarity"])
		var variant := String(IdleData.VARIANTS[int(offer["variant"])])
		var text := "%s  %s" % [IdleData.rarity_name(rarity), String(offer["name"])]
		if variant != "":
			text = "%s  %s %s" % [IdleData.rarity_name(rarity), variant, String(offer["name"])]
		var suffix := tr("new") if String(offer["kind"]) == "new" else "+%d %s" % [int(offer["shards"]), tr("shards")]
		var line := _line(_summon_results, "%s   %s" % [text, suffix], &"PanelText", 20)
		line.add_theme_color_override("font_color", IdleData.rarity_color(rarity))
	_refresh_summon()
	_refresh_wallet()
	_rebuild_heroes()
	_rebuild_formation()
	_save()


## Back to the lobby once the cards have been read.
func _on_reveal_closed() -> void:
	_reveal = null
	_show_featured()
	_link_focus.call_deferred()


# --- Arena --------------------------------------------------------------------

func _build_arena(body: VBoxContainer) -> void:
	var panel := _panel(body)
	_line(panel, tr("Ranked Arena"), &"PanelHeading", 28)
	_arena_points = _line(panel, "", &"PanelBold", 22)
	_arena_note = _line(panel, "", &"PanelSmall")
	_arena_offers = VBoxContainer.new()
	_arena_offers.add_theme_constant_override("separation", 6)
	panel.add_child(_arena_offers)
	_arena_result = _line(panel, "", &"PanelBold", 22)


func _rebuild_arena() -> void:
	if _arena_offers == null:
		return
	_arena_points.text = tr("Division: %s   Points: %d   Wins: %d") % [tr(Idle.division_name()), int(Idle.arena.get("points", 0)), int(Idle.arena.get("wins", 0))]
	_arena_note.text = tr("Gems won today: %d of %d") % [Idle.arena_gem_wins(), IdleData.ARENA_DAILY_GEM_WINS]
	for child in _arena_offers.get_children():
		child.queue_free()
	if Idle.squad_ids().is_empty():
		_line(_arena_offers, tr("Set a squad before you fight"), &"PanelText")
		return
	var offers := Idle.arena_offers()
	for offer: Dictionary in offers:
		var button := _button(_arena_offers, tr("Fight a squad of %d power") % int(offer["power"]), 50)
		button.theme_type_variation = &"QuietButton"
		button.pressed.connect(_on_arena_fight.bind(offer))


func _on_arena_fight(offer: Dictionary) -> void:
	var result := Idle.arena_fight(offer)
	AudioManager.play(&"win" if bool(result["won"]) else &"lose")
	var points := int(result["points"])
	_arena_result.text = tr("You won: +%d points, +%d Gems") % [points, int(result["gems"])] if bool(result["won"]) else tr("You lost: %d points") % absi(points)
	_rebuild_arena()
	_refresh_wallet()
	_save()


# --- Achievements -------------------------------------------------------------

func _build_achievements(body: VBoxContainer) -> void:
	_achievement_note = _line(body, "", &"PanelBold", 22)
	_achievements = VBoxContainer.new()
	_achievements.add_theme_constant_override("separation", 6)
	body.add_child(_achievements)


func _rebuild_achievements() -> void:
	if _achievements == null:
		return
	for child in _achievements.get_children():
		child.queue_free()
	_achievement_note.text = tr("%d achievements are ready to claim") % Idle.claimable_achievements()
	for entry: Dictionary in IdleData.ACHIEVEMENTS:
		var id := String(entry["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_achievements.add_child(row)
		var text := _line(row, tr(String(entry["title"])), &"PanelText", 20)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var progress := mini(Idle.achievement_progress(id), int(entry["goal"]))
		var counter := Label.new()
		counter.theme_type_variation = &"PanelSmall"
		counter.text = "%d / %d" % [progress, int(entry["goal"])]
		counter.custom_minimum_size = Vector2(110, 0)
		row.add_child(counter)
		var claim := Button.new()
		claim.custom_minimum_size = Vector2(180, 40)
		claim.add_theme_font_size_override(&"font_size", 18)
		claim.theme_type_variation = &"QuietButton"
		if Idle.achievement_claimed(id):
			claim.text = tr("Claimed")
			claim.disabled = true
		elif Idle.achievement_done(id):
			claim.text = tr("Claim %d Gems") % int(entry["gems"])
		else:
			claim.text = tr("Locked")
			claim.disabled = true
		claim.pressed.connect(_on_claim_achievement.bind(id))
		row.add_child(claim)


func _on_claim_achievement(id: String) -> void:
	if Idle.claim_achievement(id) > 0:
		AudioManager.play(&"buy")
		_rebuild_achievements()
		_refresh_wallet()
		_refresh_summon()


# --- Actions ------------------------------------------------------------------

func _on_claim() -> void:
	var got := Idle.claim_chest()
	if int(got["gold"]) <= 0:
		AudioManager.play(&"deny")
		return
	AudioManager.play(&"glim")
	_chest_art.burst()
	_battle_result.text = tr("Chest claimed: %d gold, %d EXP, %d materials") % [int(got["gold"]), int(got["exp"]), int(got["mats"])]
	_refresh_wallet()
	_refresh_hub()
	_rebuild_heroes()
	_show_hero()
	_rebuild_formation()
	_save()


## The chest is the button. The Claim button stays for pads and for people who like buttons.
func _on_chest_tapped() -> void:
	if Idle.chest_empty():
		AudioManager.play(&"deny")
		return
	_on_claim()


func _on_fight() -> void:
	var battle := Idle.make_stage_battle()
	if battle.allies.is_empty():
		AudioManager.play(&"deny")
		_battle_result.text = tr("Set a squad before you fight")
		return
	_open_battle(battle, tr("Stage %s") % IdleData.stage_label(Idle.stage))


func _open_battle(battle: IdleBattle, headline: String) -> void:
	if _battle_view != null:
		_battle_view.queue_free()
	_battle_view = preload("res://scripts/ui/idle_battle_view.gd").new()
	add_child(_battle_view)
	_battle_view.finished.connect(_on_battle_finished)
	_battle_view.open(battle, headline)


func _on_battle_finished(won: bool) -> void:
	_battle_view = null
	if won:
		var reward := Idle.clear_stage()
		_battle_result.text = tr("Stage cleared: +%d gold, +%d EXP, +%d materials") % [int(reward["gold"]), int(reward["exp"]), int(reward["mats"])]
		AudioManager.play(&"win")
	else:
		_battle_result.text = tr("The stage holds. Make the squad stronger.")
		AudioManager.play(&"lose")
	GamepadManager.open_scope(self, _first_focus)
	_refresh_wallet()
	_refresh_hub()
	_refresh_battle()
	_rebuild_heroes()
	_rebuild_formation()
	_rebuild_achievements()
	_save()


func _set_speed(rate: int) -> void:
	Idle.speed = clampi(rate, 1, 3)
	_refresh_battle()


func _step_stage(step: int) -> void:
	Idle.set_stage(Idle.stage + step)
	_refresh_battle()


func _on_level() -> void:
	if Idle.level_up(_picked_hero):
		AudioManager.play(&"buy")
	else:
		AudioManager.play(&"deny")
	_rebuild_heroes()
	_rebuild_formation()
	_refresh_wallet()
	_save()


func _on_star() -> void:
	if Idle.star_up(_picked_hero):
		AudioManager.play(&"boss_arrive")
		_rebuild_achievements()
	else:
		AudioManager.play(&"deny")
	_rebuild_heroes()
	_rebuild_formation()
	_refresh_wallet()
	_save()


func _on_gear(slot: int) -> void:
	if Idle.gear_up(_picked_hero, slot):
		AudioManager.play(&"buy")
	else:
		AudioManager.play(&"deny")
	_show_hero()
	_refresh_wallet()
	_save()


# --- Refreshing ---------------------------------------------------------------

func _refresh_wallet() -> void:
	_gold.text = Screen.grouped(int(Idle.gold))
	_exp.text = Screen.grouped(int(Idle.hero_exp))
	_mats.text = Screen.grouped(int(Idle.mats))
	_gems.text = Screen.grouped(Idle.gems)


func _refresh_hub() -> void:
	if _claim == null:
		return
	var chest := Idle.chest()
	_stage_label.text = tr("Campaign stage %s") % IdleData.stage_label(Idle.stage)
	var seconds := int(chest["seconds"])
	_chest_time.text = tr("Gathering for %d h %d min") % [seconds / 3600, (seconds % 3600) / 60]
	if bool(chest["full"]):
		_chest_time.text = tr("The chest is full: claim it")
	_chest_gold.text = "%s %s" % [tr("Upgrade Gold"), Screen.grouped(int(chest["gold"]))]
	_chest_exp.text = "%s %s" % [tr("Hero EXP"), Screen.grouped(int(chest["exp"]))]
	_chest_mats.text = "%s %s" % [tr("Awakening Materials"), Screen.grouped(int(chest["mats"]))]
	_claim.disabled = Idle.chest_empty()
	_chest_art.set_full(not _claim.disabled)
	if _claim.disabled and _pulsing:
		_pulsing = false
		_chest_pulse.pause()
		_claim.modulate = Color(1, 1, 1, 1)
	elif not _claim.disabled and not _pulsing:
		_pulsing = true
		_chest_pulse.play()
	_squad_power.text = tr("Squad power %d") % Idle.squad_power()
	_aura.text = tr(String(Idle.aura()["text"]))
	_refresh_featured()


func _refresh_featured() -> void:
	var id := Idle.featured
	var character: CharacterData = Roster.character(StringName(id)) if id != "" else null
	if character == null:
		_featured_name.text = tr("No hero yet")
		_featured_note.text = tr("Summon one from the Astral Gate")
		return
	_featured_name.text = character.display_name
	_featured_note.text = tr("%s, level %d of %d") % [tr(character.title), Idle.level_of(id), Idle.level_cap(id)]
	_podium.show_hero(character, Idle.variant_of(id))


func _show_featured() -> void:
	_refresh_featured()
	var id := Idle.featured
	if id == "" or not Idle.owns(id):
		return
	var character := Roster.character(StringName(id))
	if character == null:
		return
	var stage := get_node_or_null("Stage")
	if stage != null and stage.has_method("show_fighter"):
		stage.show_fighter(character, Save.worn_suit(id))


func _refresh_battle() -> void:
	if _battle_stage == null:
		return
	_battle_stage.text = tr("Stage %s") % IdleData.stage_label(Idle.stage)
	var boss := IdleData.is_boss_stage(Idle.stage)
	_battle_note.text = tr("Boss stage: five enemies, one of them a champion") if boss else tr("Five enemies, two in front and three behind")
	for i in _speed_buttons.size():
		_speed_buttons[i].theme_type_variation = &"Button" if i + 1 == Idle.speed else &"QuietButton"
	_auto.button_pressed = Idle.auto_stage


func _on_tab_changed(index: int) -> void:
	AudioManager.play(&"tap")
	match index:
		TAB_HUB:
			_refresh_hub()
		TAB_BATTLE:
			_refresh_battle()
		TAB_HEROES:
			_rebuild_heroes()
		TAB_FORMATION:
			_rebuild_formation()
		TAB_SUMMON:
			_refresh_summon()
		TAB_ARENA:
			_rebuild_arena()
		TAB_ACHIEVEMENTS:
			_rebuild_achievements()
	_link_focus.call_deferred()


func _go_tab(index: int) -> void:
	_tabs.current_tab = clampi(index, 0, _tabs.get_tab_count() - 1)


func _save() -> void:
	Idle.save_idle()


# --- Screen hooks -------------------------------------------------------------

func _tab_box() -> TabContainer:
	return _tabs


func _first_focus() -> Control:
	var page: Control = _tabs.get_current_tab_control() if _tabs != null else null
	var found: Array[Control] = _selectable(page) if page != null else []
	return found[0] if not found.is_empty() else _back


## Shoulder buttons turn the page; the focus then moves to the first thing on the new page.
func _on_page_turned() -> void:
	_link_focus.call_deferred()
	if GamepadManager.wants_focus():
		(func() -> void:
			var next := _first_focus()
			if next != null:
				next.grab_focus()).call_deferred()


## Everything on the open page a stick can land on, in reading order.
func _selectable(page: Node) -> Array[Control]:
	var found: Array[Control] = []
	for node in page.find_children("*", "Control", true, false):
		var control := node as Control
		if control == null or not control.is_visible_in_tree() or control.focus_mode != Control.FOCUS_ALL:
			continue
		if control is BaseButton:
			if (control as BaseButton).disabled:
				continue
			found.append(control)
		elif control is Range:
			found.append(control)
	found.sort_custom(func(a: Control, b: Control) -> bool:
		if absf(a.global_position.y - b.global_position.y) > 10.0:
			return a.global_position.y < b.global_position.y
		return a.global_position.x < b.global_position.x)
	return found


## The whole page is linked in one grid, so a button added to a tab is reachable without a second
## map to keep in step with it.
func _link_focus() -> void:
	if _tabs == null:
		return
	var page: Control = _tabs.get_current_tab_control()
	var rows: Array = [[_back]]
	if page != null:
		var line: Array = []
		var last_y := -100000.0
		for control: Control in _selectable(page):
			if not line.is_empty() and absf(control.global_position.y - last_y) > 10.0:
				rows.append(line)
				line = []
			line.append(control)
			last_y = control.global_position.y
		if not line.is_empty():
			rows.append(line)
	UiFocus.rows(rows)


func _retranslate() -> void:
	if not is_node_ready() or _tabs == null:
		return
	_back.text = tr("Back")
	_tabs.set_tab_title(TAB_HUB, tr("Hub"))
	_tabs.set_tab_title(TAB_BATTLE, tr("Battle"))
	_tabs.set_tab_title(TAB_HEROES, tr("Heroes"))
	_tabs.set_tab_title(TAB_FORMATION, tr("Formation"))
	_tabs.set_tab_title(TAB_SUMMON, tr("Summon"))
	_tabs.set_tab_title(TAB_ARENA, tr("Arena"))
	_tabs.set_tab_title(TAB_ACHIEVEMENTS, tr("Achievements"))
	_auto.text = tr("Auto-advance stage")
	_refresh_hub()
	_refresh_battle()
	_refresh_summon()
	_rebuild_heroes()
	_rebuild_formation()
	_rebuild_arena()
	_rebuild_achievements()


func _go_back() -> void:
	AudioManager.play(&"back")
	Idle.save_idle()
	Game.go_to(Game.MENU)
