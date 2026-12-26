class_name IdleBattle
extends RefCounted
## A 5v5 formation battle, fought by an Active Time Battle clock: every fighter fills a gauge at
## their own speed, and whoever fills first acts. Actions build Rage; at full Rage a fighter spends
## it on their Ultimate -- a burst, a cleave, a full sweep, a heal or a shield, depending on what
## they fight with. Elemental factions are strong and weak in a ring.
##
## Nothing here draws anything: it makes events and the battle view plays them.

const RAGE_MAX := 100.0
const RAGE_PER_ACTION := 24.0
## A fighter with speed 100 fills their gauge in about four seconds.
const GAUGE_PER_SPEED := 0.0075
const MAX_ACTIONS_PER_FRAME := 12

var allies: Array[Dictionary] = []
var foes: Array[Dictionary] = []
var events: Array[Dictionary] = []
var time: float = 0.0
## 1x, 2x or 3x, chosen by the player.
var speed: float = 1.0
var over: bool = false
var won: bool = false
var _random := RandomNumberGenerator.new()
## The last amount of damage that landed, for the floating numbers.
var _last_amount: float = 0.0


func setup(squad: Array[Dictionary], enemy: Array[Dictionary], seed_value: int = 7) -> void:
	_random.seed = seed_value
	allies = squad
	foes = enemy
	time = 0.0
	over = false
	won = false
	events.clear()
	for unit: Dictionary in allies + foes:
		unit["gauge"] = _random.randf_range(0.0, 0.35)
		unit["rage"] = 0.0
		unit["burn"] = 0.0
		unit["alive"] = true
		unit["shield"] = 0.0


static func make_unit(character: CharacterData, level: int, stats: Dictionary, side: int, slot: int, front: bool) -> Dictionary:
	return {
		"id": String(character.id),
		"name": character.display_name,
		"level": level,
		"side": side,
		"slot": slot,
		"front": front,
		"hp": float(stats["hp"]),
		"max_hp": float(stats["hp"]),
		"atk": float(stats["atk"]),
		"defense": float(stats["defence"]),
		"spd": float(stats["speed"]),
		"element": int(character.element),
		"faction": IdleData.faction_of(character),
		"ultimate": int(character.ultimate),
		"weapon": int(character.weapon_type()),
		"rarity": IdleData.rarity_of(character),
		"boss": false,
	}


## Role of a fighter, from what they carry.
static func role_of(unit: Dictionary) -> String:
	match int(unit.get("weapon", 0)):
		CharacterData.WeaponType.ARCANE:
			return "support"
		CharacterData.WeaponType.RANGED:
			return "mage"
		CharacterData.WeaponType.GREAT, CharacterData.WeaponType.FISTS, CharacterData.WeaponType.SPEAR:
			return "tank" if int(unit.get("rarity", 0)) >= 1 else "bruiser"
		_:
			return "dps"


static func element_multiplier(attacker: int, defender: int) -> float:
	var a := IdleData.faction_of_element(attacker)
	var d := IdleData.faction_of_element(defender)
	if IdleData.BEATS[a] == d:
		return IdleData.ADVANTAGE
	if IdleData.BEATS[d] == a:
		return IdleData.DISADVANTAGE
	return 1.0


# --- The clock ----------------------------------------------------------------

## Advances the battle by `delta` real seconds at the chosen speed. Returns the events since the
## last call; they are cleared on the next one.
func step(delta: float) -> Array[Dictionary]:
	events.clear()
	if over:
		return events
	var span := delta * speed
	time += span
	_tick_status(span)
	# Everyone's clock runs at once; whoever fills first gets to act, and may act again at once
	# if their gauge was already past the line.
	for unit: Dictionary in allies + foes:
		if unit["alive"]:
			unit["gauge"] = float(unit["gauge"]) + float(unit["spd"]) * GAUGE_PER_SPEED * span
	var actions := 0
	while actions < MAX_ACTIONS_PER_FRAME:
		var ready := _ready_unit()
		if ready.is_empty():
			break
		_act(ready)
		actions += 1
	_check_end()
	return events


func _ready_unit() -> Dictionary:
	var best: Dictionary = {}
	var most := 0.0
	for unit: Dictionary in allies + foes:
		if not unit["alive"]:
			continue
		if float(unit["gauge"]) >= 1.0 and float(unit["gauge"]) > most:
			best = unit
			most = float(unit["gauge"])
	return best


func _tick_status(delta: float) -> void:
	for unit: Dictionary in allies + foes:
		if not unit["alive"]:
			continue
		if float(unit.get("burn", 0.0)) > 0.0:
			unit["burn"] = float(unit["burn"]) - delta
			# A burn ticks twice a second: small numbers, on purpose.
			if _random.randf() < delta * 2.0:
				_damage(unit, float(unit["atk"]) * 0.08, 0)
		if float(unit.get("shield", 0.0)) > 0.0:
			unit["shield"] = maxf(0.0, float(unit["shield"]) - delta * 40.0)


func _living(side: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for unit: Dictionary in (allies if side == 0 else foes):
		if unit["alive"]:
			out.append(unit)
	return out


## Front row first, as in any formation: the back line is safe until the front falls.
func _targets(side: int) -> Array[Dictionary]:
	var all := _living(side)
	var front: Array[Dictionary] = []
	for unit: Dictionary in all:
		if bool(unit["front"]):
			front.append(unit)
	return front if not front.is_empty() else all


func _act(actor: Dictionary) -> void:
	actor["gauge"] = float(actor["gauge"]) - 1.0
	var enemy_side := 1 - int(actor["side"])
	if _living(enemy_side).is_empty():
		return
	if float(actor["rage"]) >= RAGE_MAX:
		actor["rage"] = 0.0
		_ultimate(actor, enemy_side)
	else:
		actor["rage"] = minf(RAGE_MAX, float(actor["rage"]) + RAGE_PER_ACTION)
		var targets := _targets(enemy_side)
		var victim: Dictionary = targets[_random.randi_range(0, targets.size() - 1)]
		_strike(actor, victim, 1.0)
		events.append({"kind": "hit", "side": int(victim["side"]), "slot": int(victim["slot"]), "from": int(actor["side"]),
			"from_slot": int(actor["slot"]), "amount": int(_last_amount)})


func _strike(actor: Dictionary, victim: Dictionary, multiplier: float) -> void:
	var roll := _random.randf_range(0.92, 1.08)
	var raw := float(actor["atk"]) * multiplier * element_multiplier(int(actor["element"]), int(victim["element"])) * roll
	_damage(victim, raw, int(actor["side"]))


func _damage(victim: Dictionary, raw: float, from_side: int) -> void:
	var mitigation := float(victim["defense"]) / (float(victim["defense"]) + 320.0)
	var dealt := maxf(1.0, raw * (1.0 - mitigation))
	var shield := float(victim.get("shield", 0.0))
	if shield > 0.0:
		var soaked := minf(shield, dealt)
		victim["shield"] = shield - soaked
		dealt -= soaked
		if soaked > 0.0:
			events.append({"kind": "block", "side": int(victim["side"]), "slot": int(victim["slot"]), "amount": int(soaked)})
	if dealt <= 0.0:
		return
	victim["hp"] = maxf(0.0, float(victim["hp"]) - dealt)
	_last_amount = dealt
	if float(victim["hp"]) <= 0.0 and bool(victim["alive"]):
		victim["alive"] = false
		events.append({"kind": "down", "side": int(victim["side"]), "slot": int(victim["slot"]), "amount": int(dealt)})


func _heal(unit: Dictionary, amount: float) -> void:
	if not unit["alive"]:
		return
	var before := float(unit["hp"])
	unit["hp"] = minf(float(unit["max_hp"]), before + amount)
	var gained := float(unit["hp"]) - before
	if gained >= 1.0:
		events.append({"kind": "heal", "side": int(unit["side"]), "slot": int(unit["slot"]), "amount": int(gained)})


## Full Rage: the flashy one. What it does depends on the fighter's weapon and Ultimate.
func _ultimate(actor: Dictionary, enemy_side: int) -> void:
	var role := role_of(actor)
	events.append({"kind": "ult", "side": int(actor["side"]), "slot": int(actor["slot"]), "role": role})
	if role == "support":
		for friend: Dictionary in _living(int(actor["side"])):
			_heal(friend, float(actor["atk"]) * 1.1)
			friend["rage"] = minf(RAGE_MAX, float(friend["rage"]) + 12.0)
	var targets := _targets(enemy_side)
	match int(actor["ultimate"]):
		0:  # Orbit: three quick hits wherever they land.
			for i in 3:
				var living := _living(enemy_side)
				if living.is_empty():
					return
				_strike(actor, living[_random.randi_range(0, living.size() - 1)], 0.62)
		1:  # Quake: everything in the ring.
			for victim: Dictionary in targets:
				_strike(actor, victim, 1.05)
		2:  # Dash: one brutal hit, and the next turn comes sooner.
			_strike(actor, targets[_random.randi_range(0, targets.size() - 1)], 1.9)
			actor["gauge"] = float(actor["gauge"]) + 0.45
		3:  # Beam: single-target burst.
			_strike(actor, targets[_random.randi_range(0, targets.size() - 1)], 2.5)
		4:  # Rain: a wide, weaker sweep over everyone.
			for victim: Dictionary in targets:
				_strike(actor, victim, 0.82)
		5:  # Wyrm: burn them all.
			for victim: Dictionary in targets:
				_strike(actor, victim, 0.95)
				victim["burn"] = maxf(float(victim.get("burn", 0.0)), 6.0)
		6:  # Nova: the big sweep.
			for victim: Dictionary in targets:
				_strike(actor, victim, 1.55)
		7:  # Tether: drag one down and keep the Rage coming.
			_strike(actor, targets[_random.randi_range(0, targets.size() - 1)], 1.6)
			actor["rage"] = minf(RAGE_MAX, 40.0)
		_:  # A shield for the whole line.
			for friend: Dictionary in _living(int(actor["side"])):
				friend["shield"] = float(friend.get("shield", 0.0)) + float(actor["atk"]) * 0.9


func _check_end() -> void:
	if over:
		return
	if _living(1).is_empty():
		over = true
		won = true
		events.append({"kind": "end", "side": 0, "won": true})
	elif _living(0).is_empty():
		over = true
		won = false
		events.append({"kind": "end", "side": 1, "won": false})


## Runs the whole battle with no animation, for tests and for the arena's instant result.
func settle(limit: float = 400.0) -> bool:
	var elapsed := 0.0
	while not over and elapsed < limit:
		step(0.2)
		elapsed += 0.2
	return won
