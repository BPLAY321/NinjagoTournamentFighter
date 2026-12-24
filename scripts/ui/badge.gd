class_name Badge
extends PanelContainer
## A small plate with an icon and a word: weapon type, element, affix.


static func make(icon: Texture2D, text: String, tone: Color) -> Badge:
	var badge := Badge.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(tone.darkened(0.78), 0.82)
	box.border_color = Color(tone, 0.75)
	box.set_border_width_all(1)
	box.border_width_left = 3
	box.set_corner_radius_all(3)
	box.content_margin_left = 9
	box.content_margin_right = 10
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	badge.add_theme_stylebox_override(&"panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(row)
	if icon != null:
		var picture := TextureRect.new()
		picture.texture = icon
		picture.custom_minimum_size = Vector2(20, 20)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.modulate = tone.lightened(0.45)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(picture)
	var label := Label.new()
	label.theme_type_variation = &"PanelBold"
	label.add_theme_font_size_override(&"font_size", 17)
	label.add_theme_color_override(&"font_color", tone.lightened(0.55))
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return badge


## Weapon type and element of a fighter.
static func fill(row: Container, data: CharacterData) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var type := data.weapon_type()
	row.add_child(make(FighterBrowser.ICONS[type + 1], FighterBrowser.SHORT_NAMES[type + 1], Color("f0b856")))
	row.add_child(make(null, ElementLibrary.title(data.element), ElementLibrary.color(data.element)))
