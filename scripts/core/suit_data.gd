class_name SuitData
extends Resource
## A wearable suit. Suits re-colour the robe, can add a mantle or headgear, and give a small perk.

enum Mantle { NONE, PADS, CAPE, SCARF, WINGS }

@export var id: StringName
@export var display_name: String = ""
@export var perk: String = ""
@export var price: int = 0

@export_group("Look")
## With tint at 0 the fighter keeps their own robe colour.
@export_range(0.0, 1.0) var tint: float = 0.0
@export var robe: Color = Color.WHITE
@export var trim: Color = Color.WHITE
@export var mantle: Mantle = Mantle.NONE
@export_range(0.0, 1.0) var metallic: float = 0.0
## -1 keeps the fighter's own headgear.
@export var headgear: int = -1

@export_group("Perks")
@export var health_mult: float = 1.0
@export var power_mult: float = 1.0
@export var speed_mult: float = 1.0
@export var defense_bonus: float = 0.0
@export var flare_mult: float = 1.0
@export var glim_mult: float = 1.0
