class_name BossAffix
extends RefCounted
## Extra traits a boss of the Endless Dojo can arrive with.

enum Kind { FRENZIED, IRONCLAD, STORM_CHARGED }

const ALL: Array[int] = [Kind.FRENZIED, Kind.IRONCLAD, Kind.STORM_CHARGED]

const _INFO: Dictionary = {
	Kind.FRENZIED: ["Frenzied", "Attacks faster and rests less", Color("ff5a4a"), ElementLibrary.Element.FLAME],
	Kind.IRONCLAD: ["Ironclad", "More health and much harder to stagger", Color("f0bd55"), ElementLibrary.Element.BRASS],
	Kind.STORM_CHARGED: ["Storm-Charged", "Calls down lightning every few seconds", Color("6fc4ff"), ElementLibrary.Element.STORM],
}


static func title(kind: int) -> String:
	return _INFO[kind][0]


static func detail(kind: int) -> String:
	return _INFO[kind][1]


static func color(kind: int) -> Color:
	return _INFO[kind][2]


static func element(kind: int) -> int:
	return _INFO[kind][3]


## `count` different affixes.
static func roll(rng: RandomNumberGenerator, count: int) -> Array[int]:
	var left := ALL.duplicate()
	var picked: Array[int] = []
	while picked.size() < count and not left.is_empty():
		picked.append(left.pop_at(rng.randi() % left.size()))
	return picked
