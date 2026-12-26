class_name HeroPodium
extends Control
## The hero the player favours, standing on a lit dais in the middle of the Idle lobby. Their bust
## floats a little, the runes of the dais turn, and the light under them is the colour of their
## element and the glow of their rarity, so the lobby is never a still picture.

var character: CharacterData
var variant: int = 0
var _time: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(0, 118)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_hero(data: CharacterData, new_variant: int = 0) -> void:
	character = data
	variant = new_variant
	queue_redraw()


func _process(delta: float) -> void:
	if character == null or not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	if character == null:
		return
	var tone := ElementLibrary.color(character.element)
	var rarity := IdleData.rarity_color(IdleData.rarity_of(character))
	var centre := Vector2(size.x * 0.5, size.y * 0.62)
	var dais := Vector2(size.x * 0.34, size.y * 0.09)
	# Light on the floor of the dais.
	for i in 6:
		draw_circle(centre + Vector2(0, dais.y * 0.5), dais.x * (0.5 + i * 0.14),
			Color(tone, 0.05 * (6 - i) * 0.6))
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(-dais.x, dais.y * 0.2), centre + Vector2(dais.x, dais.y * 0.2),
		centre + Vector2(dais.x * 0.84, dais.y), centre + Vector2(-dais.x * 0.84, dais.y)]),
		Color(0.10, 0.09, 0.15, 0.9))
	draw_line(centre + Vector2(-dais.x, dais.y * 0.2), centre + Vector2(dais.x, dais.y * 0.2), rarity, 2.0)
	# Runes on the rim, turning slowly.
	for i in 12:
		var angle := _time * 0.5 + TAU * float(i) / 12.0
		var at := centre + Vector2(cos(angle) * dais.x * 1.06, dais.y * 0.55 + sin(angle) * dais.y * 0.42)
		draw_circle(at, 1.8 + 1.1 * absf(sin(_time * 2.0 + i)), Color(tone.lightened(0.4), 0.35 + 0.3 * absf(sin(_time * 1.4 + i))))
	# The hero, breathing on the dais.
	var bob := sin(_time * 1.1) * size.y * 0.012
	var unit := minf(size.x * 0.30, size.y * 0.34)
	PortraitIconCache.draw(self, centre + Vector2(0, -unit * 1.35 + bob), unit, character, false, variant)
	# A halo of their rarity behind the head.
	var halo := centre + Vector2(0, -unit * 2.4 + bob)
	draw_arc(halo, unit * 1.35, 0.0, TAU, 40, Color(rarity, 0.35), 2.0)
	draw_arc(halo, unit * 1.5, 0.0, TAU, 40, Color(tone, 0.22), 1.4)
