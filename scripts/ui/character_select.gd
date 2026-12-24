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

var _viewing: String = ""


func _ready() -> void:
	AudioManager.play_music(&"menu")
	%Back.pressed.connect(_go_back)
	%SuitPrevious.pressed.connect(_cycle_suit.bind(-1))
	%SuitNext.pressed.connect(_cycle_suit.bind(1))
	_action.pressed.connect(_on_action)
	_browser.picked.connect(_view)
	_browser.choose(Save.selected)
	_view(Save.selected)
	arrive()


func _view(id: String) -> void:
	_viewing = id
	var data := Roster.character(id)
	var open := Save.is_unlocked(id)
	_stage.show_fighter(data, Save.worn_suit(id))
	_name.text = data.display_name
	_title.text = "%s  ·  %s" % [tr(data.title), tr(data.role_name())]
	Badge.fill(%Badges, data)
	_kit.text = "%s  ·  %s" % [tr(data.weapon_name()), tr(data.ultimate_name())]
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
