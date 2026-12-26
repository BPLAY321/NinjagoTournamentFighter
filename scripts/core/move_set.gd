class_name MoveSet
extends RefCounted
## Every fighting style's combo, blow by blow. The last blow of a string is its finisher.
##
## length: seconds, before the weapon's tempo. damage, knock, lunge: times the weapon's own.
## shape: what the blow reaches. "arc" is a fan of `angle` degrees to either side, "line" a lane
##   `width` metres across, "circle" everything around. reach: times the weapon's reach.
## hits: how often the blow lands. until: how long into the swing it keeps landing (0 to 1).
## lift: throws light foes into the air. wave: a shockwave rolls out from the fist.

const DEFAULT_UNTIL := 0.68

const STYLES: Array[Array] = [
	# Blades
	[
		{"length": 0.34, "damage": 1.0, "knock": 3.5, "lunge": 5.5, "shape": &"arc", "angle": 78.0},
		{"length": 0.34, "damage": 1.1, "knock": 4.0, "lunge": 5.5, "shape": &"arc", "angle": 78.0},
		{"length": 0.52, "damage": 1.9, "knock": 12.0, "lunge": 8.0, "shape": &"arc", "angle": 62.0, "reach": 1.15, "heavy": true},
	],
	# Greatweapons
	[
		{"length": 0.34, "damage": 1.0, "knock": 3.5, "lunge": 5.5, "shape": &"arc", "angle": 98.0},
		{"length": 0.34, "damage": 1.1, "knock": 4.0, "lunge": 5.5, "shape": &"arc", "angle": 98.0},
		{"length": 0.54, "damage": 1.9, "knock": 12.0, "lunge": 8.0, "shape": &"arc", "angle": 88.0, "reach": 1.12, "heavy": true},
	],
	# Dual weapons
	[
		{"length": 0.34, "damage": 1.0, "knock": 3.0, "lunge": 5.5, "shape": &"arc", "angle": 84.0},
		{"length": 0.34, "damage": 1.1, "knock": 3.5, "lunge": 5.5, "shape": &"arc", "angle": 84.0},
		{"length": 0.52, "damage": 1.05, "knock": 8.0, "lunge": 8.0, "shape": &"arc", "angle": 90.0, "hits": 2, "heavy": true},
	],
	# Ranged
	[
		{"length": 0.34, "damage": 1.0, "knock": 3.5, "lunge": 0.0},
		{"length": 0.34, "damage": 1.1, "knock": 4.0, "lunge": 0.0},
		{"length": 0.52, "damage": 1.9, "knock": 12.0, "lunge": 0.0, "heavy": true},
	],
	# Arcane
	[
		{"length": 0.34, "damage": 1.0, "knock": 3.5, "lunge": 0.0},
		{"length": 0.34, "damage": 1.1, "knock": 4.0, "lunge": 0.0},
		{"length": 0.52, "damage": 1.9, "knock": 12.0, "lunge": 0.0, "heavy": true},
	],
	# Fists: jab, roundhouse kick, launching uppercut, ground slam
	[
		{"length": 0.32, "damage": 0.80, "knock": 2.0, "lunge": 6.5, "shape": &"line", "width": 1.7},
		{"length": 0.36, "damage": 0.95, "knock": 3.0, "lunge": 6.0, "shape": &"arc", "angle": 80.0, "reach": 1.1},
		{"length": 0.42, "damage": 1.20, "knock": 1.5, "lunge": 4.5, "shape": &"arc", "angle": 65.0, "lift": 9.0},
		{"length": 0.66, "damage": 1.85, "knock": 11.0, "lunge": 5.0, "shape": &"circle", "reach": 1.65, "wave": true, "heavy": true},
	],
	# Chains: flurry, whip sweep, returning flurry, cyclone
	[
		{"length": 0.46, "damage": 0.40, "knock": 1.2, "lunge": 3.2, "shape": &"circle", "reach": 0.85, "hits": 3, "until": 0.86},
		{"length": 0.40, "damage": 1.00, "knock": 5.0, "lunge": 2.0, "shape": &"arc", "angle": 118.0, "reach": 1.20},
		{"length": 0.46, "damage": 0.40, "knock": 1.2, "lunge": 3.2, "shape": &"circle", "reach": 0.85, "hits": 3, "until": 0.86},
		{"length": 0.84, "damage": 0.55, "knock": 9.0, "lunge": 3.0, "shape": &"circle", "reach": 1.18, "hits": 4, "until": 0.88, "heavy": true},
	],
	# Spears: two thrusts, a polearm sweep, a dashing lunge
	[
		{"length": 0.30, "damage": 0.90, "knock": 3.0, "lunge": 4.0, "shape": &"line", "width": 1.3},
		{"length": 0.30, "damage": 0.95, "knock": 3.0, "lunge": 5.0, "shape": &"line", "width": 1.3, "reach": 1.05},
		{"length": 0.42, "damage": 1.15, "knock": 7.0, "lunge": 2.0, "shape": &"arc", "angle": 108.0, "reach": 0.92},
		{"length": 0.60, "damage": 2.00, "knock": 13.0, "lunge": 15.0, "shape": &"line", "width": 1.9, "reach": 1.10, "until": 0.74, "heavy": true},
	],
]
## Sounds of each style: an ordinary swing, the finisher, and what a hit sounds like.
const SWING_SOUNDS: Array[Array] = [
	[&"swing_blade", &"swing_blade_heavy", &"hit_cut"],
	[&"swing_great", &"swing_great_heavy", &"hit_cut"],
	[&"swing_dual", &"swing_blade_heavy", &"hit_cut"],
	[&"shot", &"shot_heavy", &"hit_cut"],
	[&"cast", &"cast_heavy", &"hit_magic"],
	[&"swing_fist", &"swing_fist_heavy", &"hit_fist"],
	[&"swing_chain", &"swing_chain_heavy", &"hit_blunt"],
	[&"swing_spear", &"swing_spear_heavy", &"hit_cut"],
]
## Weapons that do not sound like the rest of their style.
const ODD_SOUNDS: Dictionary = {
	&"hammer": [&"swing_great", &"swing_great_heavy", &"hit_blunt"],
	&"bow": [&"bow", &"bow", &"hit_cut"],
	&"cards": [&"card", &"card", &"hit_cut"],
	&"rifle": [&"cast", &"shot_heavy", &"hit_magic"],
	&"fan": [&"swing_dual", &"swing_dual", &"hit_cut"],
	&"beast_claws": [&"swing_fist", &"swing_fist_heavy", &"hit_cut"],
}


static func of(data: CharacterData) -> Array:
	return STYLES[data.weapon_type()]


static func sound(data: CharacterData, heavy: bool) -> StringName:
	return _sounds(data)[1 if heavy else 0]


static func hit_sound(data: CharacterData) -> StringName:
	return _sounds(data)[2]


static func _sounds(data: CharacterData) -> Array:
	return ODD_SOUNDS.get(data.weapon_model, SWING_SOUNDS[data.weapon_type()])


## True if a body of radius `girth` at `offset` (flat, from the attacker) is caught by a blow.
static func reaches(move: Dictionary, reach: float, facing: Vector3, offset: Vector3, girth: float) -> bool:
	var length := reach * float(move.get("reach", 1.0))
	var distance := offset.length()
	if distance - girth > length:
		return false
	match move.get("shape", &"arc"):
		&"circle":
			return true
		&"line":
			var ahead := offset.dot(facing)
			return ahead > -girth * 0.5 and (offset - facing * ahead).length() - girth < float(move["width"]) * 0.5
	# Whoever is touching us is always in front of us.
	if distance < girth + 0.35:
		return true
	var half := deg_to_rad(float(move.get("angle", 80.0))) + asin(clampf(girth / distance, 0.0, 1.0))
	return facing.angle_to(offset) < half
