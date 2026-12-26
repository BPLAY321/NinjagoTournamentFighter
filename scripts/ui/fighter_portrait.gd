class_name FighterPortrait
extends RefCounted
## Head-and-shoulders pictures of every fighter. The pictures are painted from each fighter's own
## look by PortraitIconCache and kept there, so a fighter no longer needs a hand-picked cell in a
## baked atlas: every card, shop tile, bracket slot and battle bar gets a face.

## Kept for the old cell proportions, which the layouts still expect.
const CELL := Vector2(176, 192)


## Draws a fighter centred on `center`; `unit` is roughly half the width of the head.
static func draw(canvas: CanvasItem, center: Vector2, unit: float, data: CharacterData, locked: bool,
		variant: int = 0) -> void:
	PortraitIconCache.draw(canvas, center, unit, data, locked, variant)
