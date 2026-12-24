extends Node
## Autoload "LocalizationManager": registers every language with the TranslationServer at startup
## and remembers which one the player picked.
##
## The English text itself is the lookup key, so a string nobody has translated yet simply stays
## English. Each data/locale/<code>.json is a flat {"English": "translation"} dictionary.

signal language_changed(code: String)

## Code -> the language's own name, in the order the picker shows them.
const LANGUAGES: Dictionary = {
	"en": "English", "ru": "Русский", "zh_CN": "简体中文", "ja": "日本語", "ko": "한국어",
}
const FOLDER := "res://data/locale/"
## Chinese and Japanese draw many of the same characters differently, so the font of the current
## language has to be asked first.
const FONT_FOR: Dictionary = {
	"zh_CN": "res://assets/fonts/NotoSansSC-Subset.ttf",
	"ja": "res://assets/fonts/MPLUSRounded1c-Subset.ttf",
	"ko": "res://assets/fonts/NotoSansKR-Subset.ttf",
}

var language: String = "en"


func _ready() -> void:
	var keys: Dictionary = {}
	for code: String in LANGUAGES:
		if code == "en":
			continue
		var messages := load_messages(code)
		_register(code, messages)
		for key: String in messages:
			keys[key] = key
	_register("en", keys)
	apply_saved()


## The messages of one language. Empty, with a warning, if the file is missing or damaged.
static func load_messages(code: String) -> Dictionary:
	var path := FOLDER + code + ".json"
	var json := JSON.new()
	if not FileAccess.file_exists(path) or json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_warning("No translations could be read from %s." % path)
		return {}
	return json.data


## The language in the save file, or the phone's own language on the first launch.
func apply_saved() -> void:
	var saved := str(Save.settings.get("language", ""))
	_apply(saved if LANGUAGES.has(saved) else match_locale(OS.get_locale()))


## Switches the whole game and remembers the choice.
func choose(code: String) -> void:
	if not LANGUAGES.has(code):
		return
	Save.set_setting("language", code)
	_apply(code)


## "ru_RU" -> "ru", "zh_Hans_CN" -> "zh_CN", anything unknown -> "en".
static func match_locale(locale: String) -> String:
	var prefix := locale.replace("-", "_").get_slice("_", 0).to_lower()
	for code: String in LANGUAGES:
		if code.get_slice("_", 0) == prefix:
			return code
	return "en"


func _register(code: String, messages: Dictionary) -> void:
	var translation := Translation.new()
	translation.locale = code
	for key: String in messages:
		translation.add_message(key, str(messages[key]))
	TranslationServer.add_translation(translation)


func _apply(code: String) -> void:
	language = code
	_order_fonts(code)
	TranslationServer.set_locale(code)
	language_changed.emit(code)


func _order_fonts(code: String) -> void:
	var theme := ThemeDB.get_project_theme()
	if theme == null or not FONT_FOR.has(code):
		return
	var first := load(FONT_FOR[code]) as Font
	for type: StringName in [&"Label", &"PanelBold", &"Button"]:
		var font := theme.get_font(&"font", type)
		var order: Array[Font] = [first]
		for other in font.fallbacks:
			if other != first:
				order.append(other)
		font.fallbacks = order
