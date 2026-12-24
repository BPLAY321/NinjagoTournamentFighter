class_name LanguagePicker
extends HBoxContainer
## One button per language, each written in its own language. Used by the main menu, the settings
## and the pause menu.

@export var font_size: int = 18

var _group := ButtonGroup.new()


func _ready() -> void:
	add_theme_constant_override(&"separation", 6)
	for code: String in LocalizationManager.LANGUAGES:
		var button := Button.new()
		button.name = code
		button.text = LocalizationManager.LANGUAGES[code]
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.theme_type_variation = &"QuietButton"
		button.add_theme_font_size_override(&"font_size", font_size)
		button.toggle_mode = true
		button.button_group = _group
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.set_pressed_no_signal(code == LocalizationManager.language)
		button.pressed.connect(_pick.bind(code))
		add_child(button)
	LocalizationManager.language_changed.connect(_mark)


func _pick(code: String) -> void:
	AudioManager.play(&"tap")
	LocalizationManager.choose(code)


func _mark(code: String) -> void:
	for button: Button in get_children():
		button.set_pressed_no_signal(button.name == code)
