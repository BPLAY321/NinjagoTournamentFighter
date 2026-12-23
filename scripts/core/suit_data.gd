class_name SuitData
extends Resource
## A wearable suit. Suits re-colour the clothes, can add pieces, and give a small perk.

## Pieces that sit on top of the head: a suit's hat replaces whichever of these a fighter wears.
const HATS: Array[String] = [
	"hood", "tricorn", "crown", "tiara", "ribbon", "top_hat", "straw_hat", "horns", "headband", "halo",
]
## Hats that close over the top of the head, and the hair that has to tuck in under them.
const COVERS_HAIR: Array[String] = ["hood", "straw_hat"]
const TALL_HAIR: Array[String] = ["crest", "topknot", "spikes"]

@export var id: StringName
@export var display_name: String = ""
@export var perk: String = ""
@export var price: int = 0

@export_group("Look")
## With tint at 0 the fighter keeps their own colours.
@export_range(0.0, 1.0) var tint: float = 0.0
@export var robe: Color = Color.WHITE
@export var trim: Color = Color.WHITE
## Clothing added on top, by AnimeBody piece name.
@export var extra: PackedStringArray = PackedStringArray()
## Replaces the fighter's own hat. Empty keeps it.
@export var hat: String = ""

@export_group("Perks")
@export var health_mult: float = 1.0
@export var power_mult: float = 1.0
@export var speed_mult: float = 1.0
@export var defense_bonus: float = 0.0
@export var flare_mult: float = 1.0
@export var glim_mult: float = 1.0


## The fighter's own look with this suit's colours and mantle laid over it.
func dress(look: FighterLook) -> FighterLook:
	var out: FighterLook = look.duplicate()
	out.main = look.main.lerp(robe, tint)
	out.second = look.second.lerp(robe.darkened(0.55), tint)
	out.metal = look.metal.lerp(trim, tint)
	var pieces: Array[String] = []
	for piece in look.outfit:
		if hat == "" or not HATS.has(piece):
			pieces.append(piece)
	for piece in extra:
		if not pieces.has(piece):
			pieces.append(piece)
	if hat != "":
		pieces.append(hat)
	if hat in COVERS_HAIR:
		# Tall hair would poke through the crown of the hat.
		var hair: Array[String] = []
		for piece in look.hair:
			if not TALL_HAIR.has(piece):
				hair.append(piece)
			elif not hair.has("bangs"):
				hair.append("bangs")
		out.hair = PackedStringArray(hair)
	out.outfit = PackedStringArray(pieces)
	return out
