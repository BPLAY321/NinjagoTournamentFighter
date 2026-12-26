class_name DraftCard
extends Button
## One choice of a draft: picture, name, what it does. Bigger than it needs to be, so a thumb
## in a hurry still hits it.

const SIZE := Vector2(330, 316)

var offer: Dictionary = {}


func setup(new_offer: Dictionary, fighter: CharacterData) -> void:
	offer = new_offer
	custom_minimum_size = SIZE
	for style: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var id: StringName = offer["id"]
	var level: int = offer["level"]
	var words := _words(id, level, fighter)
	var rows := VBoxContainer.new()
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override(&"separation", 8)
	add_child(rows)
	var glyph := RelicGlyph.make(id, 96)
	glyph.awakened = offer["kind"] == &"awaken"
	glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(glyph)
	_line(rows, words[0], &"PanelBold", 25, Color("fbf3df"))
	_line(rows, words[1], &"PanelSmall", 18, SwarmRelics.color(id).lightened(0.25) if offer["kind"] != &"awaken" else Color("ffd45a"))
	_line(rows, words[2], &"PanelText", 19, Color("c9d2e6"))


## Name, kind and text, all in the player's language.
func _words(id: StringName, level: int, fighter: CharacterData) -> Array[String]:
	match offer["kind"]:
		&"skill":
			var spec := SwarmRelics.skill(id)
			var title := tr(fighter.art) if id == &"art" else tr(spec["name"])
			if level == 1:
				return [title, tr("New skill"), tr(spec["text"])]
			return [title, tr("Skill, level %d of %d") % [level, SwarmRelics.SKILL_LEVELS], SwarmRelics.step_text(id, level)]
		&"relic":
			return [tr(SwarmRelics.RELICS[id]["name"]), tr("New relic") if level == 1 else tr("Relic, level %d of %d") % [level, SwarmRelics.RELIC_LEVELS], SwarmRelics.relic_text(id, level)]
		&"awaken":
			var spec := SwarmRelics.skill(id)
			return [tr(spec["awakened"]), tr("Awakening"), tr(spec["awakened_text"])]
	return [tr(SwarmRelics.GIFTS[id]["name"]), tr("Gift"), tr(SwarmRelics.GIFTS[id]["text"])]


func _line(rows: Node, text: String, style: StringName, points: int, color: Color) -> void:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.theme_type_variation = style
	label.add_theme_font_size_override(&"font_size", points)
	label.add_theme_color_override(&"font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(label)


func _draw() -> void:
	var tint := SwarmRelics.color(offer.get("id", &"art"))
	var special: bool = offer.get("kind", &"") == &"awaken"
	var lit := is_hovered() or has_focus() or is_pressed()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("141a2b").lerp(tint, 0.20 if lit else 0.10)
	box.border_color = Color("ffd45a") if special else Color(tint, 1.0 if lit else 0.55)
	box.set_border_width_all(3 if special or lit else 2)
	box.set_corner_radius_all(8)
	box.shadow_color = Color(box.border_color, 0.35 if special else 0.18)
	box.shadow_size = 18 if special else 10
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	draw_circle(Vector2(size.x * 0.5, 66), 74, Color(tint, 0.10))
