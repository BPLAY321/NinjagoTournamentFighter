extends Screen
## Browse every fighter, unlock them, pick a suit and choose who fights.

@onready var _glims: GlimCounter = %Glims
@onready var _stage: FighterStage = %Stage
@onready var _browser: FighterBrowser = %Browser
@onready var _name: Label = %FighterName
@onready var _title: Label = %FighterTitle
@onready var _kit: Label = %Kit
@onready var _bio: Label = %Bio
@onready var _stats: GridContainer = %Stats
@onready var _suit_row: HBoxContainer = %SuitRow
@onready var _suit_name: Label = %SuitName
@onready var _action: Button = %Action

## Sizes the texts may take, largest first.
const TEXT_SIZES: Array[int] = [19, 18, 17, 16, 15, 14]

var _viewing: String = ""


func _ready() -> void:
	AudioManager.play_music(&"menu")
	%Back.pressed.connect(_go_back)
	%SuitPrevious.pressed.connect(_cycle_suit.bind(-1))
	%SuitNext.pressed.connect(_cycle_suit.bind(1))
	_action.pressed.connect(_on_action)
	_browser.picked.connect(_view)
	_browser.arranged.connect(_link_focus)
	_browser.choose(Save.selected)
	_view(Save.selected)
	arrive()
	# The footer for pads takes room as well.
	GamepadManager.device_changed.connect(_fit_texts.unbind(1))
	_fit_texts()


func _hints() -> Array:
	return [[&"ui_accept", "Look"], [&"attack", "Choose"], [[&"tab_left", &"tab_right"], "Weapon type"], [&"ui_cancel", "Back"]]


func _tab_box() -> TabContainer:
	return _browser


func _first_focus() -> Control:
	return _browser.current_card()


func _link_focus() -> void:
	UiFocus.grid(_browser.open_cards(), _browser.open_columns(), _action, %Back)
	var card := _browser.current_card()
	for button: Button in [%Back, %SuitNext, _action]:
		UiFocus.link(button, SIDE_RIGHT, card)
	var suits: bool = _suit_row.visible
	UiFocus.link(%Back, SIDE_BOTTOM, %SuitPrevious if suits else _action)
	UiFocus.link(_action, SIDE_TOP, %SuitPrevious if suits else %Back)
	UiFocus.link(_action, SIDE_BOTTOM, _action)
	UiFocus.link(_action, SIDE_LEFT, _action)
	for button: Button in [%SuitPrevious, %SuitNext]:
		UiFocus.link(button, SIDE_TOP, %Back)
		UiFocus.link(button, SIDE_BOTTOM, _action)
	UiFocus.link(%SuitPrevious, SIDE_LEFT, %SuitPrevious)
	UiFocus.link(%SuitPrevious, SIDE_RIGHT, %SuitNext)
	UiFocus.link(%SuitNext, SIDE_LEFT, %SuitPrevious)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event.is_action_pressed(&"attack") and not _action.disabled:
		get_viewport().set_input_as_handled()
		_on_action()


func _view(id: String) -> void:
	_viewing = id
	var data := Roster.character(id)
	var open := Save.is_unlocked(id)
	_stage.show_fighter(data, Save.worn_suit(id))
	_name.text = data.display_name
	_title.text = "%s  ·  %s" % [tr(data.title), tr(data.role_name())]
	Badge.fill(%Badges, data)
	_kit.text = "%s  ·  %s\n%s" % [tr(data.weapon_name()), tr(data.art), tr(data.ultimate_name())]
	_kit.add_theme_color_override(&"font_color", ElementLibrary.color(data.element).lightened(0.25))
	_bio.text = data.bio
	StatBars.fill(_stats, data)
	_suit_row.visible = open
	_suit_name.text = Save.worn_suit(id).display_name
	if not open:
		_action.text = tr("Unlock for %s") % grouped(data.price)
		_action.disabled = Save.glims < data.price
	elif Save.selected == id:
		_action.text = "Chosen"
		_action.disabled = true
	else:
		_action.text = "Choose"
		_action.disabled = false
	_fit_texts()
	_link_focus()


## Some stories are longer than others, and every language runs differently: takes the largest
## size at which the page still fits the screen, footer for pads included.
func _fit_texts() -> void:
	# The rows of the last fighter are only gone, and the new texts only wrapped, a frame later.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var safe := $Safe as Control
	for points in TEXT_SIZES:
		for label: Label in [_kit, _bio]:
			label.add_theme_font_size_override(&"font_size", points)
			# A label does not report a new height by itself when only its font changes.
			label.update_minimum_size()
		if safe.get_combined_minimum_size().y <= get_viewport_rect().size.y:
			return


func _on_action() -> void:
	if Save.is_unlocked(_viewing):
		Save.select(_viewing)
		AudioManager.play(&"tap")
	elif Save.unlock(_viewing):
		Save.select(_viewing)
		AudioManager.play(&"buy")
	else:
		AudioManager.play(&"deny")
	_browser.refresh()
	_view(_viewing)


func _cycle_suit(step: int) -> void:
	var owned: Array[String] = []
	for suit in Roster.suits:
		if Save.owns_suit(_viewing, String(suit.id)):
			owned.append(String(suit.id))
	if owned.size() < 2:
		_suit_name.text = "More in the Workshop"
		AudioManager.play(&"deny")
		return
	var index := owned.find(String(Save.worn_suit(_viewing).id))
	Save.wear_suit(_viewing, owned[posmod(index + step, owned.size())])
	AudioManager.play(&"tap")
	_view(_viewing)
