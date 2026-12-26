class_name UiMotion
extends RefCounted
## Small movements shared by every menu: panels glide in, buttons lift on hover and sink on press.

const _WIRED := &"ui_motion"


## Call once per screen, and again for buttons made later.
static func wire(root: Node) -> void:
	for node in root.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button is Button and not button.has_meta(_WIRED):
			button.set_meta(_WIRED, true)
			button.mouse_entered.connect(_hover.bind(button))
			button.mouse_exited.connect(_scale.bind(button, 1.0, 0.16))
			button.focus_entered.connect(func() -> void:
				if GamepadManager.wants_focus():
					_scale(button, 1.02, 0.12))
			button.focus_exited.connect(_scale.bind(button, 1.0, 0.16))
			button.button_down.connect(_scale.bind(button, 0.955, 0.06))
			button.button_up.connect(_scale.bind(button, 1.0, 0.22))


static func _hover(button: BaseButton) -> void:
	if button.disabled:
		return
	AudioManager.play(&"hover", 0.5)
	_scale(button, 1.02, 0.12)


static func _scale(button: BaseButton, amount: float, seconds: float) -> void:
	if not button.is_inside_tree():
		return
	button.pivot_offset = button.size * 0.5
	# get_meta() reports an error for a missing key when the fallback is null.
	var running: Variant = button.get_meta(&"ui_tween") if button.has_meta(&"ui_tween") else null
	if running is Tween and (running as Tween).is_valid():
		(running as Tween).kill()
	var tween := button.create_tween()
	tween.tween_property(button, "scale", Vector2.ONE * amount, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	button.set_meta(&"ui_tween", tween)


## Slides a free-standing control in from `offset` while it fades in. Moves the anchor offsets, not
## `position`: that would also pin the size, and labels are still settling on theirs at this point.
static func glide_in(control: Control, offset: Vector2, seconds: float = 0.45, wait: float = 0.0) -> void:
	control.modulate.a = 0.0
	var tween := control.create_tween().set_parallel()
	tween.tween_property(control, "modulate:a", 1.0, seconds * 0.8).set_delay(wait)
	for side: Array in [["offset_left", offset.x], ["offset_right", offset.x], ["offset_top", offset.y], ["offset_bottom", offset.y]]:
		if is_zero_approx(side[1]):
			continue
		var home: float = control.get(side[0])
		control.set(side[0], home + side[1])
		tween.tween_property(control, side[0], home, seconds).set_delay(wait).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Buttons in a list appear one after another.
static func cascade(list: Node, gap: float = 0.05, wait: float = 0.1) -> void:
	var index := 0
	for child in list.get_children():
		var control := child as Control
		if control == null or not control.visible:
			continue
		control.modulate.a = 0.0
		control.create_tween().tween_property(control, "modulate:a", 1.0, 0.28).set_delay(wait + gap * index)
		index += 1
