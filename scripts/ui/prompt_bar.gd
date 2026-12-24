class_name PromptBar
extends HBoxContainer
## A footer that says what the buttons do here: [A] Select  [B] Back. Empty for touch players.


static func make(entries: Array) -> PromptBar:
	var bar := PromptBar.new()
	bar.fill(entries)
	return bar


func _init() -> void:
	name = "PromptBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 7)
	alignment = BoxContainer.ALIGNMENT_END


func _ready() -> void:
	GamepadManager.device_changed.connect(func(_device: int) -> void: visible = GamepadManager.wants_focus())
	visible = GamepadManager.wants_focus()


## Entries are [action, text]; two actions sharing one text are given as [[a, b], text].
func fill(entries: Array) -> void:
	for child in get_children():
		child.queue_free()
	for entry: Array in entries:
		for action: StringName in (entry[0] if entry[0] is Array else [entry[0]]):
			add_child(PromptBadge.make(action, 28.0))
		var label := Label.new()
		label.theme_type_variation = &"HudText"
		label.add_theme_font_size_override(&"font_size", 18)
		label.text = entry[1]
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size_flags_vertical = Control.SIZE_FILL
		add_child(label)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(9, 0)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(gap)
