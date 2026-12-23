class_name FighterPortrait
extends RefCounted
## Head-and-shoulders pictures of every fighter, baked from the 3D models into one atlas by
## tools/render_portraits.tscn. Fighters without a cell yet get a coloured crest instead.

const ATLAS := preload("res://assets/portraits/atlas.png")
const CELL := Vector2(176, 192)
const COLUMNS := 10


## Draws a fighter centred on `center`; `unit` is roughly half the width of the head.
static func draw(canvas: CanvasItem, center: Vector2, unit: float, data: CharacterData, locked: bool) -> void:
	var area := Vector2(CELL.x / CELL.y, 1.0) * unit * 3.6
	var target := Rect2(center - area * 0.5, area)
	var tint := Color(0.52, 0.48, 0.66) if locked else Color.WHITE
	if data.portrait < 0:
		_crest(canvas, center, unit, data, locked)
		return
	var cell := Vector2(data.portrait % COLUMNS, data.portrait / COLUMNS)
	canvas.draw_texture_rect_region(ATLAS, target, Rect2(cell * CELL, CELL), tint)


static func _crest(canvas: CanvasItem, center: Vector2, unit: float, data: CharacterData, locked: bool) -> void:
	var tone := ElementLibrary.color(data.element)
	if locked:
		tone = tone.darkened(0.6)
	canvas.draw_circle(center, unit * 1.15, tone.darkened(0.35))
	canvas.draw_circle(center, unit * 0.95, tone)
	canvas.draw_colored_polygon([center + Vector2(0, -0.7) * unit, center + Vector2(0.5, 0) * unit, center + Vector2(0, 0.7) * unit, center + Vector2(-0.5, 0) * unit], Color("fff3d6"))
