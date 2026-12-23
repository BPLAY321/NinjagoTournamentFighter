class_name FighterBrowser
extends TabContainer
## Every playable fighter in tabs: "All", then one tab per Night. A tab's cards are only
## built the first time it is opened.

signal picked(id: String)

var chosen: String = ""

var _filled: Dictionary = {}
var _cards: Array[FighterCard] = []


func _ready() -> void:
	clip_tabs = true
	for number in range(0, Roster.chapters.size() + 1):
		var page := VBoxContainer.new()
		page.name = "All" if number == 0 else str(number)
		page.add_theme_constant_override(&"separation", 8)
		add_child(page)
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
	heading.theme_type_variation = &"InkBold"
	var fighters: Array[CharacterData]
	if tab == 0:
		fighters = Roster.playable()
		heading.text = "All %d fighters" % fighters.size()
	else:
		var chapter := Roster.chapter(tab)
		fighters = Roster.playable_in_chapter(tab)
		heading.text = "Night %d: %s   (%s)" % [tab, chapter.title, chapter.saga_name()]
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
		card.pressed.connect(_on_card_pressed.bind(String(fighter.id)))
		grid.add_child(card)
		_cards.append(card)
	_fit_columns()


func _on_card_pressed(id: String) -> void:
	Sound.play(&"tap")
	choose(id)
	picked.emit(id)


func _fit_columns() -> void:
	var columns := maxi(2, int((size.x - 44.0) / (FighterCard.SIZE.x + 10.0)))
	for card in _cards:
		(card.get_parent() as GridContainer).columns = columns
