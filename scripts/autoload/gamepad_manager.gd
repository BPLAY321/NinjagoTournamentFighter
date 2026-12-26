extends Node
## Autoload "GamepadManager": knows what the player is holding (a touch screen, an Xbox,
## PlayStation or Nintendo pad, or a keyboard), what its buttons are called, and which control
## of the open menu has the focus.

signal device_changed(device: Device)
## The pad in use was switched off or ran out of battery.
signal pad_lost

enum Device { TOUCH, XBOX, PLAYSTATION, NINTENDO, KEYBOARD }

## What a pad has to report before we believe a hand is on it.
const STICK_WAKE := 0.45
const REPEAT_AFTER := 0.42
const REPEAT_EVERY := 0.11
## How long a list is kept scrolled to a newly focused control. Lists that have just been filled
## do not know yet how long they are, so scrolling once would not be enough.
const SETTLE := 0.5
const GAME_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down", &"attack", &"heavy", &"jump", &"guard", &"flare",
	&"pause", &"tab_left", &"tab_right",
]
const MENU_ACTIONS: Array[StringName] = [&"ui_accept", &"ui_cancel", &"ui_left", &"ui_right", &"ui_up", &"ui_down"]
const STEPS: Array[StringName] = [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]

## Names by Godot's button index, which counts positions: 0 is always the lowest face button.
const FACES: Dictionary = {
	Device.XBOX: ["A", "B", "X", "Y"],
	Device.PLAYSTATION: ["✕", "○", "□", "△"],
	Device.NINTENDO: ["B", "A", "Y", "X"],
}
const SHOULDERS: Dictionary = {
	Device.XBOX: ["LB", "RB", "LT", "RT", "Menu"],
	Device.PLAYSTATION: ["L1", "R1", "L2", "R2", "Options"],
	Device.NINTENDO: ["L", "R", "ZL", "ZR", "+"],
}

var device: Device = Device.TOUCH
## The pad in use, or -1.
var pad: int = -1

var _scopes: Array[Dictionary] = []
var _held: StringName = &""
var _repeat_left: float = 0.0
var _focused: Control
var _settle_left: float = 0.0
var _glow: FocusGlow


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection)
	var layer := CanvasLayer.new()
	layer.name = "FocusLayer"
	layer.layer = 90
	add_child(layer)
	_glow = FocusGlow.new()
	layer.add_child(_glow)
	apply_confirm()


# --- What is in the player's hands ---------------------------------------------

## "Xbox Series X Controller" -> XBOX. Unknown pads get Xbox names, the common default.
static func classify(joy_name: String) -> Device:
	var text := joy_name.to_lower()
	for word: String in ["xbox", "x-box", "xinput", "microsoft"]:
		if text.contains(word):
			return Device.XBOX
	for word: String in ["nintendo", "switch", "joy-con", "joycon", "joy con", "pro controller"]:
		if text.contains(word):
			return Device.NINTENDO
	# A DualShock 4 calls itself plain "Wireless Controller".
	for word: String in ["playstation", "dualshock", "dualsense", "sony", "ps3", "ps4", "ps5", "wireless controller"]:
		if text.contains(word):
			return Device.PLAYSTATION
	return Device.XBOX


func is_pad() -> bool:
	return device in [Device.XBOX, Device.PLAYSTATION, Device.NINTENDO]


## Menus show focus and prompts for anything that is not a finger.
func wants_focus() -> bool:
	return device != Device.TOUCH


func use(next: Device, joy: int = -1) -> void:
	pad = joy
	if next == device:
		return
	device = next
	apply_confirm()
	device_changed.emit(device)


func _on_joy_connection(joy: int, connected: bool) -> void:
	if not connected and joy == pad:
		use(Device.TOUCH)
		pad_lost.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if (event as InputEventScreenTouch).pressed:
			use(Device.TOUCH)
		return
	var joy := -1
	if event is InputEventJoypadButton and event.is_pressed():
		joy = event.device
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > STICK_WAKE:
		joy = event.device
	elif event is InputEventKey and event.is_pressed() and _is_ours(event):
		use(Device.KEYBOARD)
	if joy >= 0:
		use(classify(Input.get_joy_name(joy)), joy)
	# The first press in a menu only shows where you are.
	if wants_focus() and event.is_pressed() and _is_menu_press(event) and focus_menu():
		get_viewport().set_input_as_handled()


func _is_ours(event: InputEvent) -> bool:
	for action in GAME_ACTIONS + MENU_ACTIONS:
		if event.is_action(action):
			return true
	return false


func _is_menu_press(event: InputEvent) -> bool:
	for action in MENU_ACTIONS:
		if action != &"ui_cancel" and event.is_action_pressed(action):
			return true
	return false


# --- Confirm and cancel --------------------------------------------------------

## Xbox and PlayStation confirm with the lowest button, Nintendo with the right one. The setting
## turns that round for pads that report themselves wrongly.
func confirm_swapped() -> bool:
	return (device == Device.NINTENDO) != bool(Save.settings.get("swap_confirm", false))


func apply_confirm() -> void:
	var swapped := confirm_swapped()
	_bind(&"ui_accept", JOY_BUTTON_B if swapped else JOY_BUTTON_A)
	_bind(&"ui_cancel", JOY_BUTTON_A if swapped else JOY_BUTTON_B)


func _bind(action: StringName, button: JoyButton) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			InputMap.action_erase_event(action, event)
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.device = -1
	InputMap.action_add_event(action, event)


# --- What the buttons are called -----------------------------------------------

## What to draw for an action: {"shape": face|pill|key|stick, "slot": int, "text": String}.
func glyph(action: StringName, on: int = -1) -> Dictionary:
	var kind := device if on < 0 else on as Device
	if action == &"move":
		return {"shape": &"key", "slot": 0, "text": "WASD"} if kind in [Device.KEYBOARD, Device.TOUCH] else {"shape": &"stick", "slot": 0, "text": "L"}
	for event in InputMap.action_get_events(action):
		if kind in [Device.KEYBOARD, Device.TOUCH]:
			if event is InputEventKey:
				var key := event as InputEventKey
				var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
				var text := OS.get_keycode_string(code)
				return {"shape": &"key", "slot": 0, "text": "Esc" if text == "Escape" else text}
		elif event is InputEventJoypadButton:
			var index := (event as InputEventJoypadButton).button_index
			if index <= JOY_BUTTON_Y:
				return {"shape": &"face", "slot": index, "text": FACES[kind][index]}
			if index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
				return {"shape": &"pill", "slot": 0, "text": SHOULDERS[kind][index - JOY_BUTTON_LEFT_SHOULDER]}
			if index == JOY_BUTTON_START:
				return {"shape": &"pill", "slot": 0, "text": SHOULDERS[kind][4]}
		elif event is InputEventJoypadMotion:
			var axis := (event as InputEventJoypadMotion).axis
			if axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
				return {"shape": &"pill", "slot": 0, "text": SHOULDERS[kind][2 + axis - JOY_AXIS_TRIGGER_LEFT]}
	return {"shape": &"key", "slot": 0, "text": "?"}


func prompt(action: StringName, on: int = -1) -> String:
	return glyph(action, on)["text"]


# --- Which menu the focus belongs to -------------------------------------------

## Gives the focus to `root` until close_scope(). `first` returns the control to start on.
## Everything behind the menu stops taking focus, so a stick can never wander off into it.
func open_scope(root: Control, first: Callable, modal: bool = false) -> void:
	close_scope(root)
	var scope := {"root": root, "first": first, "fenced": [], "before": root.get_viewport().gui_get_focus_owner()}
	if modal:
		_fence(root.get_tree().root, root, scope["fenced"])
	_scopes.append(scope)
	if not root.tree_exiting.is_connected(close_scope.bind(root)):
		root.tree_exiting.connect(close_scope.bind(root), CONNECT_ONE_SHOT)
	if wants_focus():
		focus_menu.call_deferred()


func close_scope(root: Control) -> void:
	for i in range(_scopes.size() - 1, -1, -1):
		if _scopes[i]["root"] != root:
			continue
		var scope := _scopes[i]
		_scopes.remove_at(i)
		for pair: Array in scope["fenced"]:
			if is_instance_valid(pair[0]):
				(pair[0] as Control).focus_mode = pair[1]
		var before: Variant = scope["before"]
		if wants_focus() and not scope["fenced"].is_empty() and is_instance_valid(before) and (before as Control).is_visible_in_tree():
			(before as Control).grab_focus()


func _fence(node: Node, inside: Control, fenced: Array) -> void:
	if node == inside:
		return
	var control := node as Control
	if control != null and control.focus_mode != Control.FOCUS_NONE:
		fenced.append([control, control.focus_mode])
		control.focus_mode = Control.FOCUS_NONE
	for child in node.get_children():
		_fence(child, inside, fenced)


func current_scope() -> Control:
	for i in range(_scopes.size() - 1, -1, -1):
		var root: Variant = _scopes[i]["root"]
		if is_instance_valid(root) and (root as Control).is_visible_in_tree():
			return root
	return null


## Puts the focus into the open menu if it is not there already. True if it had to move.
func focus_menu() -> bool:
	var root := current_scope()
	if root == null:
		return false
	var owner_now := root.get_viewport().gui_get_focus_owner()
	if owner_now != null and owner_now.is_visible_in_tree() and root.is_ancestor_of(owner_now):
		return false
	for scope in _scopes:
		if scope["root"] == root:
			var first: Control = (scope["first"] as Callable).call()
			if first != null and first.is_visible_in_tree() and first.focus_mode != Control.FOCUS_NONE:
				first.grab_focus()
				return true
	return false


func _process(delta: float) -> void:
	if not wants_focus():
		_held = &""
		return
	# Rows that are rebuilt after a purchase take the focus down with them.
	focus_menu()
	_keep_in_sight(delta)
	_tick_repeat(delta)


func _keep_in_sight(delta: float) -> void:
	var root := current_scope()
	var owner_now := root.get_viewport().gui_get_focus_owner() if root != null else null
	if owner_now != _focused:
		_focused = owner_now
		_settle_left = SETTLE
	if owner_now == null or _settle_left <= 0.0:
		return
	_settle_left -= delta
	var above := owner_now.get_parent()
	while above != null and above != root:
		if above is ScrollContainer:
			(above as ScrollContainer).ensure_control_visible(owner_now)
		above = above.get_parent()


## A held direction walks through a list by itself.
func _tick_repeat(delta: float) -> void:
	var now: StringName = &""
	# Sliders repeat by themselves.
	if is_pad() and current_scope() != null and not get_viewport().gui_get_focus_owner() is Range:
		for action in STEPS:
			if Input.get_action_strength(action) > 0.5:
				now = action
	if now != _held:
		_held = now
		_repeat_left = REPEAT_AFTER
		return
	if _held == &"":
		return
	_repeat_left -= delta
	if _repeat_left <= 0.0:
		_repeat_left = REPEAT_EVERY
		var step := InputEventAction.new()
		step.action = _held
		step.pressed = true
		get_viewport().push_input(step)
