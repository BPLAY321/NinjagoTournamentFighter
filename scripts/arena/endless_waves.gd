class_name EndlessWaves
extends RefCounted
## Writes the waves of the Endless Dojo: which squads, from where, which boss and how strong.

enum Squad { SWARM, FLANKERS, BRUTES, SHARPSHOOTERS, CHAINS, CASTERS }
enum Entry { SCATTERED, SURROUND, PINCER, FRONT, BEHIND }

const TITLES: Dictionary = {
	Squad.SWARM: "Street gang", Squad.FLANKERS: "Swift flankers", Squad.BRUTES: "Armoured brutes",
	Squad.SHARPSHOOTERS: "Sharpshooters", Squad.CHAINS: "Chain skirmishers", Squad.CASTERS: "Casters",
}
const BOSS_GAP_MIN := 3
const BOSS_GAP_MAX := 5
const DUO_FROM := 10
## Bosses remembered so the same one does not come back at once.
const MEMORY := 12

var rng := RandomNumberGenerator.new()
var next_boss: int = 0

var _squads: Dictionary = {}
var _recent: Array[StringName] = []


func _init(seed_number: int = -1) -> void:
	if seed_number >= 0:
		rng.seed = seed_number
	else:
		rng.randomize()
	for squad: int in Squad.values():
		_squads[squad] = [] as Array[StringName]
	for data in Roster.characters:
		if data.role == CharacterData.Role.MINION:
			_squads[squad_of(data)].append(data.id)
	next_boss = rng.randi_range(BOSS_GAP_MIN, BOSS_GAP_MAX)


static func squad_of(data: CharacterData) -> Squad:
	if data.behaviour == CharacterData.Behaviour.BRUTE:
		return Squad.BRUTES
	match data.weapon_type():
		CharacterData.WeaponType.CHAIN: return Squad.CHAINS
		CharacterData.WeaponType.ARCANE: return Squad.CASTERS
		CharacterData.WeaponType.RANGED: return Squad.SHARPSHOOTERS
		CharacterData.WeaponType.DUAL, CharacterData.WeaponType.BLADES: return Squad.FLANKERS
	return Squad.SWARM


func squad(kind: Squad) -> Array[StringName]:
	return _squads[kind]


## Every number grows smoothly; the ones that would make a fight unfair level off.
static func scales(wave: int) -> Dictionary:
	var n := float(wave - 1)
	return {
		"health": 1.0 + 0.085 * n + 0.0035 * n * n,
		"power": 1.0 + 0.042 * n,
		"speed": 1.0 + 0.24 * (1.0 - exp(-n / 14.0)),
		"aggression": 1.0 - exp(-n / 13.0),
		"on_floor": mini(4 + wave / 4, 8),
	}


static func head_count(wave: int) -> int:
	return clampi(roundi(3.0 + wave * 0.62), 3, 16)


## { title, detail, foes: [{ id, rank, affixes }], entry }
func write(wave: int) -> Dictionary:
	var foes: Array[Dictionary] = []
	var detail := ""
	var boss_wave := wave >= next_boss
	var bosses := 0
	if boss_wave:
		next_boss = wave + rng.randi_range(BOSS_GAP_MIN, BOSS_GAP_MAX)
		bosses = 2 if wave >= DUO_FROM and rng.randf() < 0.45 else 1
		for i in bosses:
			var traits := 1 if wave < 14 or rng.randf() < 0.5 else 2
			foes.append({"id": _pick_boss(), "rank": CharacterData.Role.BOSS, "affixes": BossAffix.roll(rng, traits)})
		detail = "Two bosses at once" if bosses == 2 else "Boss wave"
	elif wave >= 4 and rng.randf() < 0.22:
		bosses = 1
		foes.append({"id": _pick_boss(), "rank": CharacterData.Role.RIVAL, "affixes": BossAffix.roll(rng, 1 if rng.randf() < 0.5 else 0)})
		detail = "A challenger cuts in"
	var count := head_count(wave)
	if boss_wave:
		count = clampi(wave / 4, 1, 5) if bosses == 1 else 0
	elif bosses == 1:
		count = maxi(2, count - 3)
	var kinds := _pick_squads(wave)
	for i in count:
		var pool := squad(kinds[i % kinds.size()])
		foes.append({"id": pool[rng.randi() % pool.size()], "rank": CharacterData.Role.MINION, "affixes": []})
	return {
		"title": tr("Wave %d") % wave, "detail": detail if detail != "" else TITLES[kinds[0]],
		"foes": foes, "entry": rng.randi() % Entry.size(), "boss": boss_wave,
	}


## One kind of squad at first, two from wave 3 and three from wave 8. Brutes wait for wave 3.
func _pick_squads(wave: int) -> Array[int]:
	var open: Array[int] = []
	for kind: int in Squad.values():
		if not squad(kind).is_empty() and (kind != Squad.BRUTES or wave >= 3):
			open.append(kind)
	var wanted := 1 if wave < 3 else (2 if wave < 8 else 3)
	var picked: Array[int] = []
	while picked.size() < wanted and not open.is_empty():
		picked.append(open.pop_at(rng.randi() % open.size()))
	return picked


## Anyone playable except whoever the player is right now.
func _pick_boss() -> StringName:
	var pool: Array[StringName] = []
	for data in Roster.playable():
		if data.id != StringName(Save.selected) and not data.id in _recent:
			pool.append(data.id)
	var picked := pool[rng.randi() % pool.size()]
	_recent.append(picked)
	if _recent.size() > MEMORY:
		_recent.pop_front()
	return picked


## Where number `index` of `count` steps in, seen from the player.
func entry_point(entry: Entry, index: int, count: int, player: Vector3, facing: Vector3) -> Vector3:
	var ahead := atan2(facing.x, facing.z)
	var angle := 0.0
	match entry:
		Entry.SURROUND: angle = ahead + TAU * index / maxi(count, 1)
		Entry.PINCER: angle = ahead + (PI * 0.5 if index % 2 == 0 else -PI * 0.5) + rng.randf_range(-0.35, 0.35)
		Entry.FRONT: angle = ahead + rng.randf_range(-0.6, 0.6)
		Entry.BEHIND: angle = ahead + PI + rng.randf_range(-0.6, 0.6)
		_: angle = rng.randf() * TAU
	var spot := Vector3.ZERO
	# Turn until the spot lies inside the ring and is not on top of the player.
	for attempt in 12:
		var reach := rng.randf_range(6.5, 9.5)
		spot = Vector3(player.x + sin(angle) * reach, 0.0, player.z + cos(angle) * reach)
		if spot.length() < Arena.RADIUS - 1.2:
			break
		angle += 0.55
	spot = spot.limit_length(Arena.RADIUS - 1.5)
	spot.y = 0.1
	return spot
