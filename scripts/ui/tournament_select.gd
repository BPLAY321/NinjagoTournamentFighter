extends Screen
## Pick a Night, see its bracket, step into the ring.

@onready var _list: VBoxContainer = %NightList
@onready var _title: Label = %NightTitle
@onready var _blurb: Label = %Blurb
@onready var _bracket: BracketView = %Bracket
@onready var _reward: Label = %Reward
@onready var _start: Button = %Start

var _night: int = 1
var _group: ButtonGroup = ButtonGroup.new()


func _ready() -> void:
	AudioManager.play_music(&"menu")
	%Back.pressed.connect(_go_back)
	_start.pressed.connect(_on_start)
	_night = clampi(Save.nights_cleared + 1, 1, Roster.chapters.size())
	var saga := -1
	for chapter in Roster.chapters:
		if chapter.saga != saga:
			saga = chapter.saga
			var heading := Label.new()
			heading.theme_type_variation = &"Heading"
			heading.add_theme_font_size_override(&"font_size", 26)
			heading.text = chapter.saga_name()
			_list.add_child(heading)
		_add_night(chapter)
	_show_night(_night)
	_scroll_to_current.call_deferred()
	%Stage.show_fighter(Save.selected_character(), Save.worn_suit(Save.selected))
	arrive()


func _add_night(chapter: ChapterData) -> void:
	var button := Button.new()
	button.theme_type_variation = &"QuietButton"
	button.toggle_mode = true
	button.button_group = _group
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 58)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var open := Save.is_night_open(chapter.number)
	var mark := "" if open else "   " + tr("(locked)")
	if chapter.number <= Save.nights_cleared:
		mark = "   " + tr("(won)")
	button.text = "%d. %s%s" % [chapter.number, tr(chapter.title), mark]
	button.disabled = not open
	button.button_pressed = chapter.number == _night
	button.name = "Night%d" % chapter.number
	button.pressed.connect(func() -> void:
		AudioManager.play(&"tap")
		_show_night(chapter.number)
		if GamepadManager.wants_focus():
			_start.grab_focus())
	button.focus_entered.connect(func() -> void:
		if GamepadManager.wants_focus() and not button.disabled and _night != chapter.number:
			button.set_pressed_no_signal(true)
			_show_night(chapter.number))
	_list.add_child(button)


func _hints() -> Array:
	return [[&"ui_accept", "Select"], [&"attack", "Start"], [&"ui_cancel", "Back"]]


func _first_focus() -> Control:
	return _night_button()


func _night_button() -> Control:
	return _list.get_node_or_null("Night%d" % _night) as Control


func _link_focus() -> void:
	var nights := UiFocus.all_in(_list)
	for i in nights.size():
		UiFocus.link(nights[i], SIDE_TOP, nights[i - 1] if i > 0 else %Back)
		UiFocus.link(nights[i], SIDE_BOTTOM, nights[mini(i + 1, nights.size() - 1)])
		UiFocus.link(nights[i], SIDE_LEFT, nights[i])
		UiFocus.link(nights[i], SIDE_RIGHT, _start)
	UiFocus.link(%Back, SIDE_BOTTOM, nights[0])
	UiFocus.link(_start, SIDE_TOP, %Back)
	_start.focus_entered.connect(func() -> void: UiFocus.link(_start, SIDE_LEFT, _night_button()))


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event.is_action_pressed(&"attack"):
		get_viewport().set_input_as_handled()
		_on_start()


func _scroll_to_current() -> void:
	var button := _list.get_node_or_null("Night%d" % _night) as Control
	if button != null:
		(_list.get_parent() as ScrollContainer).ensure_control_visible(button)


func _show_night(number: int) -> void:
	_night = number
	var chapter := Roster.chapter(number)
	_title.text = tr("Night %d: %s") % [number, tr(chapter.title)]
	_blurb.text = chapter.blurb
	_bracket.show_chapter(chapter)
	var cleared := number <= Save.nights_cleared
	_reward.text = tr("Purse: %s Glims") % grouped(chapter.reward / 3 if cleared else chapter.reward) + ("  " + tr("(rematch)") if cleared else "")


func _on_start() -> void:
	AudioManager.play(&"flare")
	Game.start_tournament(_night)
