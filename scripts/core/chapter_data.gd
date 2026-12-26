class_name ChapterData
extends Resource
## One "Night" of the tournament: its arena look, its gang, its rival and its champion.

enum Backdrop {
	STALLS, ORCHARD, CURTAINS, PAPER_PEAKS, SPIRES, MOTH_LAMPS, REEDS, KITES,
	FURNACES, SHELVES, MUSHROOMS, BIG_TOP, MIRRORS, MASTS, CANDLES, ECLIPSE,
}

@export_range(1, 40) var number: int = 1
@export var title: String = ""
@export_multiline var blurb: String = ""
@export_enum("The Long Night", "Afterglow", "The Last Lantern") var saga: int = 0

@export_group("Arena")
@export var backdrop: Backdrop = Backdrop.STALLS
@export_range(4, 32) var floor_sides: int = 8
@export var floor_color: Color = Color("5b4a5e")
@export var inlay_color: Color = Color("c8873e")
@export var sky_top: Color = Color("0d1026")
@export var sky_horizon: Color = Color("3b2a4f")
@export var key_light: Color = Color("ffd2a0")
@export var props: PackedStringArray = PackedStringArray(["jar", "crate", "lantern"])
@export var hazard: ElementLibrary.Element = ElementLibrary.Element.FLAME
## Seconds between arena hazards. 0 turns them off.
@export var hazard_interval: float = 0.0

@export_group("Bracket")
@export var minions: PackedStringArray = PackedStringArray()
@export var rival: StringName
@export var champion: StringName
## A second champion who shares the last round on the hardest milestone Nights.
@export var twin_champion: StringName
@export var reward: int = 300


## Milestone Nights throw two champions into the final round at once.
func has_twin() -> bool:
	return twin_champion != &"" and Roster.has_character(twin_champion)


const SAGA_NAMES: Array[String] = ["The Long Night", "Afterglow", "The Last Lantern"]


func saga_name() -> String:
	return SAGA_NAMES[clampi(saga, 0, SAGA_NAMES.size() - 1)]
