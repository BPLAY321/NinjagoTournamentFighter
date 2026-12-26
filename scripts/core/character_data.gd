class_name CharacterData
extends Resource
## Everything that defines one fighter. Every roster entry is a .tres of this type
## in res://data/characters, so fighters can be tuned from the Godot inspector.

enum Role { HERO, RIVAL, BOSS, MINION }
enum Behaviour { BRAWLER, SLINGER, BRUTE, DUELIST, BOSS }
## The eight fighting styles the roster is sorted by. MoveSet holds the combo of each.
enum WeaponType { BLADES, GREAT, DUAL, RANGED, ARCANE, FISTS, CHAIN, SPEAR }
enum Ultimate { ORBIT, QUAKE, DASH, BEAM, RAIN, WYRM, NOVA, TETHER }

const ROLE_NAMES: Array[String] = ["Hero", "Rival", "Champion", "Minion"]
const TYPE_NAMES: Array[String] = [
	"Blades & Katanas", "Greatweapons & Polearms", "Dual Weapons & Claws", "Ranged & Firearms", "Arcane & Catalysts",
	"Gauntlets & Martial Arts", "Nunchaku & Chains", "Spears & Lances",
]
const TYPE_TEXT: Array[String] = [
	"Fast combos and dashing slashes.",
	"Slow, heavy sweeps that send crowds flying.",
	"Rapid hits and quick, cheap dodges.",
	"Shots and bursts from a safe distance.",
	"Homing spells and wide blasts of magic.",
	"Lightning-fast punches, launching uppercuts and ground slams.",
	"Spinning flurries that hit again and again on every side.",
	"Long thrusts, wide sweeps and a dashing lunge.",
]
## Which type each weapon model belongs to, and what it is called.
const MODELS: Dictionary = {
	&"katana": [WeaponType.BLADES, "Katana"],
	&"vorpal": [WeaponType.BLADES, "Vorpal Blade"],
	&"sabre": [WeaponType.BLADES, "Sabre"],
	&"scythe": [WeaponType.GREAT, "Folding Scythe"],
	&"greatsword": [WeaponType.GREAT, "Crystal Greatsword"],
	&"halberd": [WeaponType.GREAT, "Halberd"],
	&"hammer": [WeaponType.GREAT, "War Hammer"],
	&"twin_blades": [WeaponType.DUAL, "Twin Blades"],
	&"claws": [WeaponType.DUAL, "Claws"],
	&"rapier_flintlock": [WeaponType.DUAL, "Rapier & Flintlock"],
	&"fan": [WeaponType.DUAL, "War Fans"],
	&"pistols": [WeaponType.RANGED, "Twin Pistols"],
	&"rifle": [WeaponType.RANGED, "Flute-Rifle"],
	&"bow": [WeaponType.RANGED, "Longbow"],
	&"cards": [WeaponType.RANGED, "Razor Cards"],
	&"staff": [WeaponType.ARCANE, "Sceptre"],
	&"mirror": [WeaponType.ARCANE, "Dark Mirror"],
	&"lantern": [WeaponType.ARCANE, "Spirit Lantern"],
	&"gauntlets": [WeaponType.FISTS, "Gauntlets"],
	&"beast_claws": [WeaponType.FISTS, "Beast-Claw Gauntlets"],
	&"piledrivers": [WeaponType.FISTS, "Clockwork Piledrivers"],
	&"wind_gauntlets": [WeaponType.FISTS, "Whirlwind Gauntlets"],
	&"nunchaku": [WeaponType.CHAIN, "Nunchaku"],
	&"chain_flail": [WeaponType.CHAIN, "Chain Flail"],
	&"braid_flail": [WeaponType.CHAIN, "Severed Braid"],
	&"anchor_chain": [WeaponType.CHAIN, "Anchor Chain"],
	&"trident": [WeaponType.SPEAR, "Trident"],
	&"lance": [WeaponType.SPEAR, "Dragon Lance"],
	&"spear": [WeaponType.SPEAR, "Winged Spear"],
}
const ULTIMATE_TEXT: Array[String] = [
	"Six wisps orbit you and scorch everything they touch.",
	"Leap, then strike the ground for three shockwaves.",
	"Blink from foe to foe, striking each in turn.",
	"One long beam of power that you can steer.",
	"Ruin falls from the sky on every foe in the arena.",
	"A serpent of light uncoils and sweeps the whole ring.",
	"Hold your breath, then let everything go at once.",
	"Drag every foe towards you, then burst.",
]
## reach (m), swing time multiplier, damage multiplier, knockback multiplier, dash along each blow,
## and the shortest pause between two dodges (s).
const TYPE_STATS: Array[Dictionary] = [
	{"reach": 2.2, "tempo": 0.90, "damage": 1.0, "knock": 0.9, "lunge": 1.4, "dodge": 0.30},
	{"reach": 2.7, "tempo": 1.20, "damage": 1.36, "knock": 1.45, "lunge": 0.9, "dodge": 0.42},
	{"reach": 1.9, "tempo": 0.76, "damage": 0.80, "knock": 0.8, "lunge": 1.2, "dodge": 0.16},
	{"reach": 1.8, "tempo": 0.96, "damage": 0.74, "knock": 0.7, "lunge": 0.0, "dodge": 0.30},
	{"reach": 2.0, "tempo": 1.06, "damage": 0.86, "knock": 1.0, "lunge": 0.0, "dodge": 0.36},
	{"reach": 1.7, "tempo": 0.70, "damage": 0.72, "knock": 0.9, "lunge": 1.3, "dodge": 0.14},
	{"reach": 2.8, "tempo": 0.98, "damage": 0.82, "knock": 0.9, "lunge": 1.0, "dodge": 0.30},
	{"reach": 3.0, "tempo": 0.98, "damage": 0.98, "knock": 1.05, "lunge": 1.1, "dodge": 0.32},
]
## How far shots stay useful, for aiming.
const SHOT_RANGE := 9.0

@export var id: StringName
@export var display_name: String = ""
@export var title: String = ""
@export_multiline var bio: String = ""
## The tournament night this fighter first appears on. Story only: menus group by weapon type.
@export_range(1, 16) var chapter: int = 1
@export var faction: String = ""
## What this fighter calls their weapon art and their Flare. Minions have neither.
@export var art: String = ""
@export var ultimate_title: String = ""
@export var role: Role = Role.HERO
@export var behaviour: Behaviour = Behaviour.BRAWLER
@export var element: ElementLibrary.Element = ElementLibrary.Element.FLAME
@export var ultimate: Ultimate = Ultimate.ORBIT
## Boss-only: which special patterns this champion cycles through.
@export var patterns: PackedStringArray = PackedStringArray()

@export_group("Look")
@export var look: FighterLook
## A key of MODELS. It decides the 3D model, the attack animations and the weapon type.
@export var weapon_model: StringName = &"katana"
## Was a cell in a baked atlas. The portraits are painted from the look now; kept for old data.
@export var portrait: int = -1
@export_range(0.6, 2.2, 0.05) var scale: float = 1.0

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


func weapon_type() -> WeaponType:
	return MODELS[weapon_model][0]


func weapon_stats() -> Dictionary:
	return TYPE_STATS[weapon_type()]


func weapon_name() -> String:
	return MODELS[weapon_model][1]


func type_name() -> String:
	return TYPE_NAMES[weapon_type()]


## Ranged and arcane fighters attack with shots instead of swings.
func shoots() -> bool:
	return weapon_type() in [WeaponType.RANGED, WeaponType.ARCANE]


func girth() -> float:
	return look.build if look != null else 1.0


func role_name() -> String:
	return ROLE_NAMES[role]


func ultimate_name() -> String:
	return ultimate_title


func ultimate_text() -> String:
	return ULTIMATE_TEXT[ultimate]
