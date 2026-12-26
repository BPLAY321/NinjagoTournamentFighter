class_name PortraitChip
extends Control
## A small painted head-and-shoulders of one fighter, for lists that used to show a coloured square:
## the shop's recruits, and anywhere else a name is better with a face beside it.

var data: CharacterData
var locked: bool = false
var variant: int = 0


func show_fighter(character: CharacterData, is_locked: bool = false, new_variant: int = 0) -> void:
	data = character
	locked = is_locked
	variant = new_variant
	custom_minimum_size = Vector2(52, 56)
	mouse_filter = Control.MOUSE_FILTER_PASS
	queue_redraw()


func _draw() -> void:
	if data == null:
		return
	var unit := minf(size.x, size.y) * 0.30
	PortraitIconCache.draw(self, size * 0.5, unit, data, locked, variant)
