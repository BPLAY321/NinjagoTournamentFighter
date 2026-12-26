class_name Screen
extends Control
## Base for the full-screen menus: handles the Android back gesture and Escape in one place.


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_retranslate()


## Panels glide in and buttons get their motion. Screens call this at the end of _ready().
func arrive() -> void:
	UiMotion.wire(self)
	var safe := get_node_or_null("Safe") as Control
	if safe != null:
		UiMotion.glide_in(safe, Vector2(0, 26))
	var hints := _hints()
	var page := get_node_or_null("Safe/Page")
	if page == null:
		page = get_node_or_null("Safe/Columns/Menu")
	if page != null and not hints.is_empty():
		page.add_child(PromptBar.make(hints))
	for list: ScrollContainer in find_children("*", "ScrollContainer", true, false):
		list.follow_focus = true
	var tabs := _tab_box()
	if tabs != null:
		# Shoulder buttons turn the pages, so the stick only ever meets what is on them.
		tabs.tab_focus_mode = Control.FOCUS_NONE
		tabs.tab_changed.connect(_on_page_turned.unbind(1))
	_link_focus()
	GamepadManager.open_scope(self, _first_focus)


# --- Pads and keyboards ------------------------------------------------------

## What the footer explains, as PromptBar entries.
func _hints() -> Array:
	return [[&"ui_accept", "Select"], [&"ui_cancel", "Back"]]


## The control a pad starts on.
func _first_focus() -> Control:
	return UiFocus.first_in(self)


## Screens spell out their focus neighbours here, and call it again when their lists change.
func _link_focus() -> void:
	pass


## The tabs the shoulder buttons turn, if there are any.
func _tab_box() -> TabContainer:
	return null


func _on_page_turned() -> void:
	_link_focus.call_deferred()
	if GamepadManager.wants_focus():
		(func() -> void:
			var next := UiFocus.first_in(_tab_box().get_current_tab_control())
			if next != null:
				next.grab_focus()).call_deferred()


## Labels with fixed text follow the language on their own. Screens that build text from numbers
## and names, and can be open while the language changes, rebuild it here.
func _retranslate() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()
	var tabs := _tab_box()
	if tabs == null:
		return
	for turn: Array in [[&"tab_left", -1], [&"tab_right", 1]]:
		if event.is_action_pressed(turn[0]):
			get_viewport().set_input_as_handled()
			tabs.current_tab = posmod(tabs.current_tab + int(turn[1]), tabs.get_tab_count())


func _go_back() -> void:
	AudioManager.play(&"back")
	Game.go_to(Game.MENU)


## 12345 becomes "12,345".
static func grouped(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" if value < 0 else "") + out
