class_name CharacterData
extends Resource
## Everything that defines one fighter. Every roster entry is a .tres of this type
## in res://data/characters, so fighters can be tuned from the Godot inspector.

enum Role { HERO, RIVAL, BOSS, MINION }
enum Behaviour { BRAWLER, SLINGER, BRUTE, DUELIST, BOSS }
enum Weapon { BLADE, TWIN, STAFF, HAMMER, SPEAR, FAN, FLAIL, SCYTHE, GAUNTLETS }
enum Headgear {
	FINIAL, CREST, STRAW, HORNS, TOPKNOT, HOOD, CROWN, ANTLERS, SHROOM, TOPHAT, HALO, FIN, VEIL, GEAR,
}
enum Ultimate { ORBIT, QUAKE, DASH, BEAM, RAIN, WYRM, NOVA, TETHER }

const ROLE_NAMES: Array[String] = ["Hero", "Rival", "Champion", "Minion"]
const WEAPON_NAMES: Array[String] = [
	"Blade", "Twin Blades", "Staff", "Hammer", "Spear", "War Fan", "Flail", "Scythe", "Gauntlets",
]
const ULTIMATE_NAMES: Array[String] = [
	"Wisp Carousel", "Kettledrum", "Threadneedle", "Lighthouse",
	"Falling Festival", "Paper Wyrm", "Bright Out", "Moth to Flame",
]
const ULTIMATE_TEXT: Array[String] = [
	"Six wisps orbit you, scorching everything they touch.",
	"Leap, then hammer the ground for three shockwaves.",
	"Blink from foe to foe, striking each in turn.",
	"Pour your flame into one long, steerable beam.",
	"Burning lanterns fall on every foe in the arena.",
	"A festival wyrm uncoils and sweeps the whole ring.",
	"Hold your breath, then let everything go at once.",
	"Drag every foe towards you, then burst.",
]
## reach (m), swing time multiplier, damage multiplier, knockback multiplier
const WEAPON_STATS: Array[Dictionary] = [
	{"reach": 2.1, "tempo": 1.0, "damage": 1.0, "knock": 1.0},
	{"reach": 1.8, "tempo": 0.82, "damage": 0.84, "knock": 0.8},
	{"reach": 2.4, "tempo": 1.0, "damage": 0.94, "knock": 1.05},
	{"reach": 2.2, "tempo": 1.24, "damage": 1.4, "knock": 1.5},
	{"reach": 2.8, "tempo": 1.06, "damage": 0.98, "knock": 0.9},
	{"reach": 2.0, "tempo": 0.88, "damage": 0.88, "knock": 1.2},
	{"reach": 2.6, "tempo": 1.14, "damage": 1.12, "knock": 1.2},
	{"reach": 2.5, "tempo": 1.12, "damage": 1.18, "knock": 1.0},
	{"reach": 1.7, "tempo": 0.78, "damage": 0.86, "knock": 1.0},
]

@export var id: StringName
@export var display_name: String = ""
@export var title: String = ""
@export_multiline var bio: String = ""
@export_range(1, 16) var chapter: int = 1
@export var faction: String = ""
@export var role: Role = Role.HERO
@export var behaviour: Behaviour = Behaviour.BRAWLER
@export var element: ElementLibrary.Element = ElementLibrary.Element.FLAME
@export var ultimate: Ultimate = Ultimate.ORBIT
## Boss-only: which special patterns this champion cycles through.
@export var patterns: PackedStringArray = PackedStringArray()

@export_group("Look")
@export var weapon: Weapon = Weapon.BLADE
@export var headgear: Headgear = Headgear.FINIAL
## Number of sides on the lantern head: 4 is a box lamp, 6 a hex lamp, 16 is round.
@export_range(3, 16) var lantern_sides: int = 6
@export var paper: Color = Color("ffd9a0")
@export var robe: Color = Color("7a2b2b")
@export var trim: Color = Color("d9a441")
@export_range(0.6, 2.2, 0.05) var scale: float = 1.0
@export_range(0.7, 1.6, 0.05) var girth: float = 1.0

@export_group("Stats")
@export var health: float = 120.0
@export var power: float = 12.0
@export var speed: float = 7.0
@export var defense: float = 10.0
@export var flare: float = 1.0

@export_group("Shop")
@export var price: int = 0


func is_playable() -> bool:
	return role != Role.MINION


func weapon_stats() -> Dictionary:
	return WEAPON_STATS[weapon]


func weapon_name() -> String:
	return WEAPON_NAMES[weapon]


func role_name() -> String:
	return ROLE_NAMES[role]


func ultimate_name() -> String:
	return ULTIMATE_NAMES[ultimate]


func ultimate_text() -> String:
	return ULTIMATE_TEXT[ultimate]
