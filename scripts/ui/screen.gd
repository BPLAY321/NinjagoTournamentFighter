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


## Labels with fixed text follow the language on their own. Screens that build text from numbers
## and names, and can be open while the language changes, rebuild it here.
func _retranslate() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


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
