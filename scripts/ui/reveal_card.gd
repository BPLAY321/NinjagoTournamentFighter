class_name RevealCard
extends Control
## One fighter on a Summon screen: a rarity-lit frame, their painted bust, their name and what the
## pull was worth. Small for a ten-pull, large for a single one.

var character: CharacterData
var variant: int = 0
var rarity: int = 0
var kind: String = "new"
var shards: int = 0
var _flash: float = 0.0


func setup(data: CharacterData, new_variant: int, new_rarity: int, new_kind: String, new_shards: int) -> void:
	character = data
	variant = new_variant
	rarity = new_rarity
	kind = new_kind
	shards = new_shards
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## The moment a card turns over.
func reveal(delay: float, loud: bool) -> void:
	modulate = Color(1, 1, 1, 0)
	scale = Vector2(0.04, 1.0)
	pivot_offset = size * 0.5
	var seconds := 0.34 if loud else 0.24
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(self, "modulate:a", 1.0, 0.14)
	tween.parallel().tween_property(self, "scale", Vector2.ONE, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_on_flipped)
	tween.tween_method(_set_flash, 1.0, 0.0, 0.4)


func _on_flipped() -> void:
	_flash = 1.0
	queue_redraw()


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _draw() -> void:
	if character == null:
		return
	var tone := IdleData.rarity_color(rarity)
	var frame := Rect2(Vector2.ZERO, size)
	var back := StyleBoxFlat.new()
	back.set_corner_radius_all(8)
	back.bg_color = Color(Color(0.05, 0.06, 0.10).lerp(tone, 0.16), 0.97)
	back.set_border_width_all(2 if rarity < 2 else 3)
	back.border_color = tone
	draw_style_box(back, frame)
	# A halo of the rarity colour behind the bust.
	draw_circle(Vector2(size.x * 0.5, size.y * 0.42), size.x * 0.42, Color(tone, 0.20))
	draw_circle(Vector2(size.x * 0.5, size.y * 0.42), size.x * 0.34, Color(tone, 0.14))
	var unit := size.x * 0.19
	PortraitIconCache.draw(self, Vector2(size.x * 0.5, size.y * 0.44), unit, character, false, variant)
	var font := get_theme_font(&"font", &"PanelSmall")
	var bold := get_theme_font(&"font", &"PanelBold")
	var big := maxi(13, int(size.y * 0.075))
	var small := maxi(10, int(size.y * 0.052))
	draw_string(bold, Vector2(0, size.y * 0.78), IdleData.rarity_name(rarity), HORIZONTAL_ALIGNMENT_CENTER,
		size.x, big, tone)
	draw_string(font, Vector2(0, size.y * 0.86), tr(character.display_name), HORIZONTAL_ALIGNMENT_CENTER,
		size.x - 8, small, Color(0.88, 0.93, 1.0))
	var variant_name := IdleData.VARIANTS[clampi(variant, 0, IdleData.VARIANTS.size() - 1)]
	if variant_name != "":
		draw_string(font, Vector2(0, size.y * 0.925), tr(variant_name), HORIZONTAL_ALIGNMENT_CENTER,
			size.x, small, Color(0.72, 0.86, 1.0))
	var worth := tr("new") if kind == "new" else "+%d %s" % [shards, tr("shards")]
	draw_string(font, Vector2(0, size.y - 6), worth, HORIZONTAL_ALIGNMENT_CENTER, size.x, small,
		Color(1.0, 0.86, 0.45) if kind == "new" else Color(0.7, 0.76, 0.86))
	if _flash > 0.01:
		draw_rect(frame, Color(1, 1, 1, _flash * 0.55))
