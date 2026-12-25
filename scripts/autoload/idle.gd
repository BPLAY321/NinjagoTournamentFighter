extends Node
## Autoload "Idle": Digital Girls-style Idle Realm. The player owns fighters, raises them to level
## one hundred and ten stars, equips four pieces of gear each, sets a squad of five in a formation
## of two in front and three behind, clears endless campaign stages, summons from the Astral Gate
## and climbs the ranked arena against bot squads.
##
## Currencies are deliberately separate: Upgrade Gold, Hero EXP and Awakening Materials come from
## the AFK chest and from battle; Astral Gems only ever come from achievements and the arena.
##
## Kept in its own file (user://idle_rpg.json) so idle progress can never damage a fight's save.

signal changed

const PATH := "user://idle_rpg.json"
const VERSION := 2
## How often the file is written, in seconds.
const SAVE_EVERY := 20.0
const STARTING_GEMS := 300

## Tests point this somewhere else so they never touch a real file.
var save_path: String = PATH

var gold: float = 0.0
var hero_exp: float = 0.0
var mats: float = 0.0
var gems: int = STARTING_GEMS
## id -> {"level", "stars", "shards", "gear": [4 levels], "variant": int}
var heroes: Dictionary = {}
## Five ids, or "" for an empty slot.
var squad: Array[String] = ["", "", "", "", ""]
var featured: String = ""
var stage: int = 1
var best_stage: int = 1
## What the chest is holding, and when it last paid out.
var banked: Dictionary = {"gold": 0.0, "exp": 0.0, "mats": 0.0}
var afk_at: float = 0.0
var summons: int = 0
var pity: int = 0
var arena: Dictionary = {"points": 0, "wins": 0, "losses": 0, "day": 0, "gem_wins": 0}
var claims: Dictionary = {}
var auto_stage: bool = true
var speed: int = 1

var _clock: float = 0.0
var _tick: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_idle()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_idle()


func _process(delta: float) -> void:
	_clock += delta
	_tick += delta
	if _clock >= SAVE_EVERY:
		_clock = 0.0
		save_idle()
	if _tick >= 1.0:
		_tick = 0.0
		# The chest is alive: the screen shows it filling without asking every frame.
		changed.emit()


# --- Money --------------------------------------------------------------------

func add_gold(amount: float) -> void:
	gold = maxf(0.0, gold + amount)
	changed.emit()


func add_exp(amount: float) -> void:
	hero_exp = maxf(0.0, hero_exp + amount)
	changed.emit()


func add_mats(amount: float) -> void:
	mats = maxf(0.0, mats + amount)
	changed.emit()


func add_gems(amount: int) -> void:
	gems = maxi(0, gems + amount)
	changed.emit()


func spend_gold(amount: int) -> bool:
	if gold < float(amount):
		return false
	gold -= float(amount)
	changed.emit()
	return true


func spend_exp(amount: int) -> bool:
	if hero_exp < float(amount):
		return false
	hero_exp -= float(amount)
	changed.emit()
	return true


func spend_mats(amount: int) -> bool:
	if mats < float(amount):
		return false
	mats -= float(amount)
	changed.emit()
	return true


func spend_gems(amount: int) -> bool:
	if gems < amount:
		return false
	gems -= amount
	changed.emit()
	return true


# --- The AFK chest ------------------------------------------------------------

## Seconds of gathering the chest is holding, capped at a day.
func afk_seconds() -> float:
	if afk_at <= 0.0:
		return 0.0
	return clampf(Time.get_unix_time_from_system() - afk_at, 0.0, IdleData.AFK_CAP)


## What the chest will pay right now: banked plus everything gathered since the last claim.
func chest() -> Dictionary:
	var seconds := afk_seconds()
	var stage_bonus := float(maxi(best_stage, 1))
	var gold_now := float(banked.get("gold", 0.0)) + seconds * (IdleData.AFK_GOLD + IdleData.AFK_GOLD_PER_STAGE * stage_bonus)
	var exp_now := float(banked.get("exp", 0.0)) + seconds * (IdleData.AFK_EXP + IdleData.AFK_EXP_PER_STAGE * stage_bonus)
	var mats_now := float(banked.get("mats", 0.0)) + seconds * (IdleData.AFK_MATS + IdleData.AFK_MATS_PER_STAGE * stage_bonus)
	return {
		"seconds": seconds,
		"gold": int(gold_now),
		"exp": int(exp_now),
		"mats": int(mats_now),
		"full": seconds >= IdleData.AFK_CAP - 1.0,
	}


func chest_empty() -> bool:
	var now := chest()
	return int(now["gold"]) <= 0 and int(now["exp"]) <= 0 and int(now["mats"]) <= 0


## Takes everything the chest holds. Gold, EXP and Materials only: never a gem.
func claim_chest() -> Dictionary:
	var now := chest()
	if int(now["gold"]) <= 0 and int(now["exp"]) <= 0 and int(now["mats"]) <= 0:
		return {"gold": 0, "exp": 0, "mats": 0}
	add_gold(float(now["gold"]))
	add_exp(float(now["exp"]))
	add_mats(float(now["mats"]))
	banked = {"gold": 0.0, "exp": 0.0, "mats": 0.0}
	afk_at = Time.get_unix_time_from_system()
	save_idle()
	return {"gold": int(now["gold"]), "exp": int(now["exp"]), "mats": int(now["mats"])}


# --- Heroes -------------------------------------------------------------------

func owns(id: String) -> bool:
	return heroes.has(id)


func hero(id: String) -> Dictionary:
	return heroes.get(id, {})


func level_of(id: String) -> int:
	return int(hero(id).get("level", 1))


func stars_of(id: String) -> int:
	return int(hero(id).get("stars", 1))


func shards_of(id: String) -> int:
	return int(hero(id).get("shards", 0))


func variant_of(id: String) -> int:
	return int(hero(id).get("variant", 0))


func gear_of(id: String) -> Array:
	var gear: Array = hero(id).get("gear", [])
	if gear.size() != IdleData.GEAR_SLOTS.size():
		gear = [0, 0, 0, 0]
	return gear


## Ten levels for every star: a one-star fighter stops at ten.
func level_cap(id: String) -> int:
	return clampi(stars_of(id) * 10, 10, IdleData.MAX_LEVEL)


## The stat block a hero fights with, after level, stars, gear, rarity and variant.
func hero_stats(id: String) -> Dictionary:
	var character := Roster.character(StringName(id))
	if character == null:
		return {"hp": 1.0, "atk": 1.0, "defence": 1.0, "speed": 1.0}
	var level := level_of(id)
	var stars := stars_of(id)
	var rarity := IdleData.rarity_of(character)
	var grade: float = IdleData.RARITY_POWER[rarity] * (1.0 + IdleData.STAR_CAP * (stars - 1))
	grade *= 1.0 + IdleData.VARIANT_BONUS[variant_of(id)]
	var gear: Array = gear_of(id)
	var gear_total := 0
	for piece: int in gear:
		gear_total += int(piece)
	var hp := (240.0 + 46.0 * level) * grade * (1.0 + IdleData.GEAR_CAP * gear_total)
	var atk := (34.0 + 6.4 * level) * grade * (1.0 + IdleData.GEAR_CAP * gear_total * 0.8)
	var defence := (14.0 + 2.2 * level) * (1.0 + 0.02 * stars)
	var spd := 58.0 + float(character.speed) * 3.2 + float(stars) * 0.8
	return {"hp": hp, "atk": atk, "defence": defence, "speed": spd}


## One number for the whole squad, for the arena and the achievements.
func power_of(id: String) -> int:
	var stats := hero_stats(id)
	return int(float(stats["atk"]) * 2.0 + float(stats["hp"]) * 0.22 + float(stats["defence"]) * 1.4)


func squad_power() -> int:
	var total := 0
	for id: String in squad:
		if id != "" and owns(id):
			total += power_of(id)
	return total


func level_cost(id: String) -> Dictionary:
	var level := level_of(id)
	return {"gold": 40 + int(pow(level, 1.6) * 6.0), "exp": 30 + level * 12, "mats": 0}


func can_level(id: String) -> bool:
	if not owns(id):
		return false
	if level_of(id) >= level_cap(id):
		return false
	var cost := level_cost(id)
	return gold >= float(cost["gold"]) and hero_exp >= float(cost["exp"])


func level_up(id: String) -> bool:
	if not can_level(id):
		return false
	var cost := level_cost(id)
	if not spend_gold(int(cost["gold"])):
		return false
	if not spend_exp(int(cost["exp"])):
		add_gold(float(cost["gold"]))
		return false
	var entry: Dictionary = heroes[id]
	entry["level"] = mini(level_cap(id), int(entry.get("level", 1)) + 1)
	heroes[id] = entry
	changed.emit()
	return true


## Awakening needs materials and duplicate shards, and raises the level cap by ten.
func star_cost(id: String) -> Dictionary:
	var stars := stars_of(id)
	return {"mats": 20 * stars + 10, "shards": stars * 2}


func can_star(id: String) -> bool:
	if not owns(id) or stars_of(id) >= IdleData.MAX_STARS:
		return false
	var cost := star_cost(id)
	return mats >= float(cost["mats"]) and shards_of(id) >= int(cost["shards"])


func star_up(id: String) -> bool:
	if not can_star(id):
		return false
	var cost := star_cost(id)
	if not spend_mats(int(cost["mats"])):
		return false
	var entry: Dictionary = heroes[id]
	if int(entry.get("shards", 0)) < int(cost["shards"]):
		add_mats(float(cost["mats"]))
		return false
	entry["shards"] = int(entry.get("shards", 0)) - int(cost["shards"])
	entry["stars"] = int(entry.get("stars", 1)) + 1
	heroes[id] = entry
	changed.emit()
	return true


func gear_cost(id: String, slot: int) -> Dictionary:
	var level := int(gear_of(id)[clampi(slot, 0, 3)])
	return {"gold": 60 + level * 45, "mats": 4 + level * 3}


func can_gear(id: String, slot: int) -> bool:
	if not owns(id):
		return false
	var gear: Array = gear_of(id)
	if int(gear[clampi(slot, 0, 3)]) >= IdleData.GEAR_MAX:
		return false
	var cost := gear_cost(id, slot)
	return gold >= float(cost["gold"]) and mats >= float(cost["mats"])


func gear_up(id: String, slot: int) -> bool:
	if not can_gear(id, slot):
		return false
	var cost := gear_cost(id, slot)
	if not spend_gold(int(cost["gold"])):
		return false
	if not spend_mats(int(cost["mats"])):
		add_gold(float(cost["gold"]))
		return false
	var entry: Dictionary = heroes[id]
	var gear: Array = gear_of(id)
	gear[clampi(slot, 0, 3)] = int(gear[clampi(slot, 0, 3)]) + 1
	entry["gear"] = gear
	heroes[id] = entry
	changed.emit()
	return true


## Adds a hero, or turns a duplicate into shards.
func offer(id: String, variant: int = 0) -> String:
	if heroes.has(id):
		var entry: Dictionary = heroes[id]
		var rarity := IdleData.rarity_of(Roster.character(StringName(id)))
		entry["shards"] = int(entry.get("shards", 0)) + IdleData.DUPLICATE_SHARDS[rarity]
		heroes[id] = entry
		changed.emit()
		return "shards"
	heroes[id] = {"level": 1, "stars": 1, "shards": 0, "gear": [0, 0, 0, 0], "variant": clampi(variant, 0, 3)}
	if featured == "":
		featured = id
	changed.emit()
	return "new"


func set_featured(id: String) -> void:
	if owns(id):
		featured = id
		changed.emit()


# --- Formation ----------------------------------------------------------------

func set_slot(slot: int, id: String) -> bool:
	if slot < 0 or slot >= IdleData.SLOTS:
		return false
	if id != "" and not owns(id):
		return false
	if id != "" and squad.has(id):
		var was := squad.find(id)
		squad[was] = squad[slot]
	squad[slot] = id
	changed.emit()
	return true


## Fills every empty slot with the strongest spare fighter.
func auto_squad() -> void:
	var spare: Array[String] = []
	for id: String in heroes:
		if not squad.has(id):
			spare.append(id)
	spare.sort_custom(func(a: String, b: String) -> bool: return power_of(a) > power_of(b))
	for slot in IdleData.SLOTS:
		if squad[slot] == "" and not spare.is_empty():
			squad[slot] = spare.pop_front()
	changed.emit()


func squad_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in squad:
		if id != "" and owns(id):
			out.append(id)
	return out


func faction_counts() -> Dictionary:
	return IdleData.factions_of(squad_ids())


func aura() -> Dictionary:
	return IdleData.aura_of(faction_counts())


## The squad as battle units, with the faction aura already folded in.
func squad_units() -> Array[Dictionary]:
	var bonus := float(aura()["bonus"])
	var units: Array[Dictionary] = []
	var slot := 0
	for index in IdleData.SLOTS:
		var id := squad[index]
		if id == "" or not owns(id):
			continue
		var character := Roster.character(StringName(id))
		if character == null:
			continue
		var stats := hero_stats(id)
		stats["hp"] = float(stats["hp"]) * (1.0 + bonus)
		stats["atk"] = float(stats["atk"]) * (1.0 + bonus)
		var unit := IdleBattle.make_unit(character, level_of(id), stats, 0, slot, index < IdleData.FRONT_SLOTS)
		slot += 1
		units.append(unit)
	return units


## The enemy five of a stage, on the same rules.
func stage_units(number: int) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	var enemies := IdleData.stage_enemies(number)
	var slot := 0
	for foe: Dictionary in enemies:
		var character := Roster.character(StringName(foe["id"]))
		if character == null:
			continue
		var level := int(foe["level"])
		var rarity := IdleData.rarity_of(character)
		var grade: float = IdleData.RARITY_POWER[rarity]
		var stats := {
			"hp": (230.0 + 44.0 * level) * grade * (1.0 + 0.02 * maxi(number - 10, 0)),
			"atk": (32.0 + 6.0 * level) * grade,
			"defence": (13.0 + 2.0 * level) * grade,
			"speed": 56.0 + float(character.speed) * 3.0,
		}
		var unit := IdleBattle.make_unit(character, level, stats, 1, slot, bool(foe["front"]))
		unit["boss"] = bool(foe["boss"])
		slot += 1
		units.append(unit)
	return units


# --- Campaign -----------------------------------------------------------------

func make_stage_battle(number: int = -1) -> IdleBattle:
	var which := stage if number < 0 else number
	var battle := IdleBattle.new()
	battle.setup(squad_units(), stage_units(which), which * 31 + 7)
	return battle


## Called when a stage is won: progress, and the reward that goes with it.
func clear_stage() -> Dictionary:
	var cleared := stage
	var reward := stage_reward(cleared)
	add_gold(reward["gold"])
	add_exp(reward["exp"])
	add_mats(reward["mats"])
	best_stage = maxi(best_stage, cleared)
	if auto_stage:
		stage = cleared + 1
	else:
		stage = cleared
	changed.emit()
	save_idle()
	return reward


func stage_reward(number: int) -> Dictionary:
	return {
		"gold": 60 + number * 22,
		"exp": 45 + number * 16,
		"mats": 3 + number / 2,
	}


func set_stage(number: int) -> void:
	stage = clampi(number, 1, maxi(best_stage, 1))
	changed.emit()


# --- The Astral Gate ----------------------------------------------------------

## One pull. Pity guarantees an SSR every ten and a UR every sixty.
func pull() -> Dictionary:
	summons += 1
	pity += 1
	var rarity := IdleData.Rarity.R
	var roll := randi_range(1, 100)
	var running := 0
	for tier in IdleData.RARITY_CHANCE.size():
		running += IdleData.RARITY_CHANCE[tier]
		if roll <= running:
			rarity = tier
			break
	if pity >= IdleData.PITY_UR:
		rarity = IdleData.Rarity.UR
	if pity >= IdleData.PITY_SSR and rarity < IdleData.Rarity.SSR:
		rarity = IdleData.Rarity.SSR
	if rarity >= IdleData.Rarity.SSR:
		pity = 0
	var pool: Array[CharacterData] = []
	for character in Roster.playable():
		if IdleData.rarity_of(character) == rarity:
			pool.append(character)
	if pool.is_empty():
		pool = Roster.playable()
	var character: CharacterData = pool[randi_range(0, pool.size() - 1)]
	var variant := 0
	var variant_roll := randi_range(1, 100)
	running = 0
	for tier in IdleData.VARIANT_CHANCE.size():
		running += IdleData.VARIANT_CHANCE[tier]
		if variant_roll <= running:
			variant = tier
			break
	var kind := offer(String(character.id), variant)
	return {
		"id": String(character.id),
		"name": character.display_name,
		"rarity": rarity,
		"variant": variant,
		"kind": kind,
		"shards": IdleData.DUPLICATE_SHARDS[rarity],
	}


func summon(count: int = 1) -> Array[Dictionary]:
	var cost := IdleData.SUMMON_COST if count < 10 else IdleData.SUMMON_TEN_COST
	var pulls := count if count < 10 else 10
	if not spend_gems(cost):
		return []
	var results: Array[Dictionary] = []
	for i in pulls:
		results.append(pull())
	changed.emit()
	save_idle()
	return results


func can_summon(count: int = 1) -> bool:
	return gems >= (IdleData.SUMMON_COST if count < 10 else IdleData.SUMMON_TEN_COST)


# --- Ranked arena -------------------------------------------------------------

func division() -> int:
	var points := int(arena.get("points", 0))
	var grade := 0
	for i in IdleData.DIVISION_AT.size():
		if points >= IdleData.DIVISION_AT[i]:
			grade = i
	return grade


func division_name() -> String:
	return IdleData.DIVISIONS[division()]


## Three squads to choose from, each near the player's own power.
func arena_offers() -> Array[Dictionary]:
	var power := maxi(squad_power(), 400)
	var offers: Array[Dictionary] = []
	var pool := Roster.playable()
	if pool.is_empty():
		return offers
	var seed_value := int(Time.get_unix_time_from_system() / 30.0)
	var random := RandomNumberGenerator.new()
	random.seed = seed_value * 17 + 3
	for i in 3:
		var level := clampi(int(power / 260.0) + random.randi_range(-2, 3), 1, IdleData.MAX_LEVEL)
		var grade := clampi(division() + random.randi_range(-1, 1), 0, IdleData.Rarity.UR)
		offers.append({"index": i, "level": level, "grade": grade, "power": power_target(power, i), "seed": seed_value * 31 + i})
	return offers


static func power_target(power: int, index: int) -> int:
	return int(float(power) * [1.06, 0.98, 0.90][clampi(index, 0, 2)])


## The bot squad of an offer: five fighters of the same grade, around the player's level.
func arena_units(offer: Dictionary) -> Array[Dictionary]:
	var pool := Roster.playable()
	var units: Array[Dictionary] = []
	if pool.is_empty():
		return units
	var random := RandomNumberGenerator.new()
	random.seed = int(offer.get("seed", 1))
	var grade := int(offer.get("grade", 1))
	var level := int(offer.get("level", 1))
	var boss_like := clampi(grade, 0, IdleData.Rarity.UR)
	for i in IdleData.SLOTS:
		var picking: Array[CharacterData] = []
		for character in pool:
			if IdleData.rarity_of(character) == boss_like:
				picking.append(character)
		if picking.is_empty():
			picking = pool
		var character: CharacterData = picking[random.randi_range(0, picking.size() - 1)]
		var scale := 1.0 + 0.04 * grade
		var stats := {
			"hp": (240.0 + 46.0 * level) * scale,
			"atk": (33.0 + 6.2 * level) * scale,
			"defence": (14.0 + 2.1 * level) * scale,
			"speed": 58.0 + float(character.speed) * 3.0,
		}
		units.append(IdleBattle.make_unit(character, level, stats, 1, i, i < IdleData.FRONT_SLOTS))
	return units


## Fights an offer right through and pays out. Returns {"won", "gems", "points", "battle"}.
func arena_fight(offer: Dictionary) -> Dictionary:
	_turn_arena_day()
	var battle := IdleBattle.new()
	var mine := squad_units()
	if mine.is_empty():
		return {"won": false, "gems": 0, "points": 0, "battle": battle, "no_squad": true}
	battle.setup(mine, arena_units(offer), int(offer.get("seed", 3)) + 101)
	var won := battle.settle(600.0)
	var points := 0
	var gem_gain := 0
	var wins := int(arena.get("wins", 0))
	var gem_wins := int(arena.get("gem_wins", 0))
	if won:
		wins += 1
		points = IdleData.ARENA_POINTS_WIN
		if gem_wins < IdleData.ARENA_DAILY_GEM_WINS:
			gem_wins += 1
			gem_gain = IdleData.ARENA_GEMS_WIN + division() * 5
		arena["wins"] = wins
	else:
		points = -IdleData.ARENA_POINTS_LOSS
		arena["losses"] = int(arena.get("losses", 0)) + 1
	arena["points"] = maxi(0, int(arena.get("points", 0)) + points)
	arena["gem_wins"] = gem_wins
	if gem_gain > 0:
		add_gems(gem_gain)
	changed.emit()
	save_idle()
	return {"won": won, "gems": gem_gain, "points": points, "battle": battle, "division": division_name()}


func _turn_arena_day() -> void:
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	if int(arena.get("day", 0)) != day:
		arena["day"] = day
		arena["gem_wins"] = 0


func arena_gem_wins() -> int:
	_turn_arena_day()
	return int(arena.get("gem_wins", 0))


# --- Achievements -------------------------------------------------------------

## Progress towards one achievement, as a number to compare with its goal.
func achievement_progress(id: String) -> int:
	match id:
		"first_gate", "ten_gate":
			return summons
		"first_clear", "stage_10", "stage_25", "stage_50":
			return best_stage
		"level_20", "level_50", "level_100":
			var best := 0
			for hero_id: String in heroes:
				best = maxi(best, level_of(hero_id))
			return best
		"star_5", "star_10":
			var stars := 0
			for hero_id: String in heroes:
				stars = maxi(stars, stars_of(hero_id))
			return stars
		"gear_5":
			var gear := 0
			for hero_id: String in heroes:
				for piece: int in gear_of(hero_id):
					gear = maxi(gear, int(piece))
			return gear
		"arena_win", "arena_10":
			return int(arena.get("wins", 0))
		"power_5000", "power_20000":
			return squad_power()
		_:
			return 0


func achievement_done(id: String) -> bool:
	for entry: Dictionary in IdleData.ACHIEVEMENTS:
		if String(entry["id"]) == id:
			return achievement_progress(id) >= int(entry["goal"])
	return false


func achievement_claimed(id: String) -> bool:
	return bool(claims.get(id, false))


func claim_achievement(id: String) -> int:
	if achievement_claimed(id) or not achievement_done(id):
		return 0
	for entry: Dictionary in IdleData.ACHIEVEMENTS:
		if String(entry["id"]) != id:
			continue
		claims[id] = true
		add_gems(int(entry["gems"]))
		save_idle()
		return int(entry["gems"])
	return 0


func claimable_achievements() -> int:
	var total := 0
	for entry: Dictionary in IdleData.ACHIEVEMENTS:
		var id := String(entry["id"])
		if achievement_done(id) and not achievement_claimed(id):
			total += 1
	return total


# --- Storing ------------------------------------------------------------------

func reset() -> void:
	gold = 0.0
	hero_exp = 0.0
	mats = 0.0
	gems = STARTING_GEMS
	heroes = {}
	squad = ["", "", "", "", ""]
	featured = ""
	stage = 1
	best_stage = 1
	banked = {"gold": 0.0, "exp": 0.0, "mats": 0.0}
	afk_at = Time.get_unix_time_from_system()
	summons = 0
	pity = 0
	arena = {"points": 0, "wins": 0, "losses": 0, "day": 0, "gem_wins": 0}
	claims = {}
	auto_stage = true
	speed = 1


func load_idle() -> void:
	reset()
	if not FileAccess.file_exists(save_path):
		# A new player gets a small squad to start with, so the hub is never an empty room.
		for id: String in ["tamsin_wick", "bodkin_rudd", "alice"]:
			if Roster.has_character(StringName(id)):
				offer(id, 0)
		auto_squad()
		save_idle()
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK or not (json.data is Dictionary):
		push_warning("The idle realm file is damaged; starting it again.")
		save_idle()
		return
	var data: Dictionary = json.data
	gold = maxf(0.0, float(data.get("gold", 0.0)))
	hero_exp = maxf(0.0, float(data.get("exp", 0.0)))
	mats = maxf(0.0, float(data.get("mats", 0.0)))
	gems = maxi(0, int(data.get("gems", STARTING_GEMS)))
	heroes = data.get("heroes", {}) if data.get("heroes", {}) is Dictionary else {}
	featured = String(data.get("featured", ""))
	stage = maxi(1, int(data.get("stage", 1)))
	best_stage = maxi(1, int(data.get("best", 1)))
	banked = data.get("banked", {"gold": 0.0, "exp": 0.0, "mats": 0.0}) if data.get("banked", {}) is Dictionary else {"gold": 0.0, "exp": 0.0, "mats": 0.0}
	afk_at = float(data.get("afk_at", 0.0))
	summons = maxi(0, int(data.get("summons", 0)))
	pity = maxi(0, int(data.get("pity", 0)))
	arena = data.get("arena", arena) if data.get("arena", {}) is Dictionary else arena
	claims = data.get("claims", {}) if data.get("claims", {}) is Dictionary else {}
	auto_stage = bool(data.get("auto", true))
	speed = clampi(int(data.get("speed", 1)), 1, 3)
	squad = ["", "", "", "", ""]
	var stored: Array = data.get("squad", [])
	for i in mini(IdleData.SLOTS, stored.size()):
		squad[i] = String(stored[i])
	if afk_at <= 0.0:
		afk_at = Time.get_unix_time_from_system()
	if heroes.is_empty():
		for id: String in ["tamsin_wick", "bodkin_rudd", "alice"]:
			if Roster.has_character(StringName(id)):
				offer(id, 0)
		auto_squad()


func save_idle() -> bool:
	var data := {
		"version": VERSION,
		"gold": gold,
		"exp": hero_exp,
		"mats": mats,
		"gems": gems,
		"heroes": heroes,
		"squad": squad,
		"featured": featured,
		"stage": stage,
		"best": best_stage,
		"banked": banked,
		"afk_at": afk_at,
		"summons": summons,
		"pity": pity,
		"arena": arena,
		"claims": claims,
		"auto": auto_stage,
		"speed": speed,
	}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write the idle realm: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true
