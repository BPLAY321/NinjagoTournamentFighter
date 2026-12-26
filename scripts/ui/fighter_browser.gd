class_name FighterBrowser
extends TabContainer
## Every playable fighter in tabs: "All", then one tab per weapon type. A tab's cards are only
## built the first time it is opened.

signal picked(id: String)
## The cards were laid out anew, so their focus neighbours have to be linked again.
signal arranged

const ICONS: Array[Texture2D] = [
	preload("res://assets/ui/weapon_all.svg"), preload("res://assets/ui/weapon_blades.svg"),
	preload("res://assets/ui/weapon_great.svg"), preload("res://assets/ui/weapon_dual.svg"),
	preload("res://assets/ui/weapon_ranged.svg"), preload("res://assets/ui/weapon_arcane.svg"),
	preload("res://assets/ui/weapon_fists.svg"), preload("res://assets/ui/weapon_chain.svg"),
	preload("res://assets/ui/weapon_spear.svg"),
]
const SHORT_NAMES: Array[String] = ["All", "Blades", "Great", "Dual", "Ranged", "Arcane", "Fists", "Chain", "Spear"]

var chosen: String = ""

var _filled: Dictionary = {}
var _cards: Array[FighterCard] = []


func _ready() -> void:
	clip_tabs = false
	for tab in ICONS.size():
		var page := VBoxContainer.new()
		page.name = SHORT_NAMES[tab]
		page.add_theme_constant_override(&"separation", 8)
		add_child(page)
		# Nine tabs only fit as icons; the heading below names the open one.
		set_tab_title(tab, "")
		set_tab_tooltip(tab, SHORT_NAMES[tab])
		set_tab_icon(tab, ICONS[tab])
		set_tab_icon_max_width(tab, 30)
	tab_changed.connect(_fill)
	resized.connect(_fit_columns)
	_fill(0)


func choose(id: String) -> void:
	chosen = id
	refresh()


func refresh() -> void:
	for card in _cards:
		card.refresh(chosen)


func _fill(tab: int) -> void:
	if _filled.has(tab):
		return
	_filled[tab] = true
	var page := get_tab_control(tab)
	var heading := Label.new()
	heading.theme_type_variation = &"PanelBold"
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fighters: Array[CharacterData]
	if tab == 0:
		fighters = Roster.playable()
		heading.text = tr("All %d fighters") % fighters.size()
	else:
		var type := (tab - 1) as CharacterData.WeaponType
		fighters = Roster.playable_with(type)
		heading.text = "%s: %s" % [tr(CharacterData.TYPE_NAMES[type]), tr(CharacterData.TYPE_TEXT[type])]
	page.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	page.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 10)
	scroll.add_child(grid)
	for fighter in fighters:
		var card := FighterCard.new()
		card.setup(fighter)
		card.refresh(chosen)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_on_card_pressed.bind(String(fighter.id)))
		grid.add_child(card)
		_cards.append(card)
	_fit_columns()


func _on_card_pressed(id: String) -> void:
	AudioManager.play(&"tap")
	choose(id)
	picked.emit(id)


func _fit_columns() -> void:
	var columns := maxi(2, int((size.x - 44.0) / (FighterCard.SIZE.x + 10.0)))
	for card in _cards:
		(card.get_parent() as GridContainer).columns = columns
	arranged.emit()


## The cards of the open tab, in order.
func open_cards() -> Array:
	var page := get_current_tab_control()
	return _cards.filter(func(card: FighterCard) -> bool: return page.is_ancestor_of(card))


func open_columns() -> int:
	var cards := open_cards()
	return 1 if cards.is_empty() else ((cards[0] as FighterCard).get_parent() as GridContainer).columns


## The card of the chosen fighter on the open tab, or the first one.
func current_card() -> Control:
	var cards := open_cards()
	for card: FighterCard in cards:
		if String(card.data.id) == chosen:
			return card
	return null if cards.is_empty() else cards[0]
