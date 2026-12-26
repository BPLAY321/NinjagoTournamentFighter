class_name IdleData
extends RefCounted
## The rules of Digital Girls-style Idle Realm: factions, rarities, squad slots, stage scaling and
## the achievements. Numbers live here so the autoload can stay about state and the screens about
## buttons.

## Five elemental factions, each with a slice of the fourteen elements of the arena.
enum Faction { CRIMSON, AZURE, VERDANT, SOLAR, ABYSS }

const FACTION_NAMES: Array[String] = ["Crimson", "Azure", "Verdant", "Solar", "Abyss"]
const FACTION_COLORS: Array[Color] = [
	Color(0.86, 0.28, 0.24), Color(0.26, 0.55, 0.90), Color(0.30, 0.76, 0.42),
	Color(0.95, 0.78, 0.30), Color(0.60, 0.36, 0.88),
]
## The ring each faction is strong against: Crimson > Verdant > Azure > Solar > Abyss > Crimson.
const BEATS: Array[int] = [Faction.VERDANT, Faction.SOLAR, Faction.AZURE, Faction.ABYSS, Faction.CRIMSON]
const ADVANTAGE := 1.25
const DISADVANTAGE := 0.82

## Rarities, worst first.
enum Rarity { R, SR, SSR, UR }
const RARITY_NAMES: Array[String] = ["R", "SR", "SSR", "UR"]
## R is blue, SR violet, SSR gold and UR a crimson that catches the light.
const RARITY_COLORS: Array[Color] = [
	Color(0.42, 0.68, 0.96), Color(0.70, 0.50, 0.98), Color(1.0, 0.78, 0.32), Color(1.0, 0.32, 0.42),
]
const RARITY_POWER: Array[float] = [1.0, 1.14, 1.30, 1.48]
## Chance of each rarity from the Astral Gate, in percent.
const RARITY_CHANCE: Array[int] = [56, 28, 13, 3]
## Price at which a fighter is considered a certain rarity: the shop already says how grand they are.
const RARITY_PRICE: Array[int] = [0, 1700, 2200, 2800]

## Squad: two in front, three behind.
const FRONT_SLOTS := 2
const SLOTS := 5
const SLOT_NAMES: Array[String] = ["Front left", "Front right", "Back left", "Back middle", "Back right"]

## Levelling and gear.
const MAX_LEVEL := 100
const MAX_STARS := 10
const GEAR_SLOTS: Array[String] = ["Weapon", "Armor", "Helm", "Boots"]
const GEAR_MAX := 10
const STAR_CAP := 0.08
const GEAR_CAP := 0.04

## The AFK chest: it fills at this rate per second and never holds more than a day.
const AFK_CAP := 86400.0
const AFK_GOLD := 0.34
const AFK_GOLD_PER_STAGE := 0.045
const AFK_EXP := 0.20
const AFK_EXP_PER_STAGE := 0.028
const AFK_MATS := 0.015
const AFK_MATS_PER_STAGE := 0.0012

## Summoning.
const SUMMON_COST := 100
const SUMMON_TEN_COST := 900
const PITY_UR := 60
const PITY_SSR := 10
const DUPLICATE_SHARDS: Array[int] = [4, 8, 14, 24]

## Ranked arena.
const ARENA_POINTS_WIN := 30
const ARENA_POINTS_LOSS := 10
const ARENA_DAILY_GEM_WINS := 5
const ARENA_GEMS_WIN := 25
const DIVISIONS: Array[String] = ["Bronze", "Silver", "Golden", "Platinum", "Diamond", "Mythic"]
const DIVISION_AT: Array[int] = [0, 400, 900, 1500, 2200, 3000]

## Achievements: id, what it counts, how many, gems paid, and the English line to translate.
const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "first_gate", "goal": 1, "gems": 100, "title": "Open the Astral Gate once"},
	{"id": "ten_gate", "goal": 10, "gems": 300, "title": "Open the Astral Gate ten times"},
	{"id": "first_clear", "goal": 1, "gems": 80, "title": "Clear your first stage"},
	{"id": "stage_10", "goal": 10, "gems": 200, "title": "Clear stage 1-10"},
	{"id": "stage_25", "goal": 25, "gems": 400, "title": "Clear stage 2-5"},
	{"id": "stage_50", "goal": 50, "gems": 800, "title": "Clear stage 5-10"},
	{"id": "level_20", "goal": 20, "gems": 150, "title": "Raise a hero to level 20"},
	{"id": "level_50", "goal": 50, "gems": 400, "title": "Raise a hero to level 50"},
	{"id": "level_100", "goal": 100, "gems": 1000, "title": "Raise a hero to level 100"},
	{"id": "star_5", "goal": 5, "gems": 250, "title": "Awaken a hero to five stars"},
	{"id": "star_10", "goal": 10, "gems": 900, "title": "Awaken a hero to ten stars"},
	{"id": "gear_5", "goal": 5, "gems": 200, "title": "Forge any gear piece to level 5"},
	{"id": "arena_win", "goal": 1, "gems": 120, "title": "Win in the Arena once"},
	{"id": "arena_10", "goal": 10, "gems": 500, "title": "Win in the Arena ten times"},
	{"id": "power_5000", "goal": 5000, "gems": 300, "title": "Reach a squad power of 5,000"},
	{"id": "power_20000", "goal": 20000, "gems": 1200, "title": "Reach a squad power of 20,000"},
]

## Variants: a summon may bring a fighter in one of these guises, better each time.
const VARIANTS: Array[String] = ["", "Dawn", "Dusk", "Astral"]
const VARIANT_BONUS: Array[float] = [0.0, 0.05, 0.10, 0.18]
const VARIANT_CHANCE: Array[int] = [70, 18, 9, 3]


static func faction_of_element(element: int) -> int:
	match element:
		0, 2, 9:
			return Faction.CRIMSON
		1, 5, 6, 10:
			return Faction.VERDANT
		3, 4:
			return Faction.AZURE
		11, 12:
			return Faction.SOLAR
		_:
			return Faction.ABYSS


static func faction_of(character: CharacterData) -> int:
	return faction_of_element(int(character.element))


static func faction_name(faction: int) -> String:
	return FACTION_NAMES[clampi(faction, 0, FACTION_NAMES.size() - 1)]


static func faction_color(faction: int) -> Color:
	return FACTION_COLORS[clampi(faction, 0, FACTION_COLORS.size() - 1)]


static func rarity_of(character: CharacterData) -> int:
	var rarity := Rarity.R
	for i in RARITY_PRICE.size():
		if character.price >= RARITY_PRICE[i]:
			rarity = i
	return rarity


static func rarity_name(rarity: int) -> String:
	return RARITY_NAMES[clampi(rarity, 0, RARITY_NAMES.size() - 1)]


static func rarity_color(rarity: int) -> Color:
	return RARITY_COLORS[clampi(rarity, 0, RARITY_COLORS.size() - 1)]


## Frontline if they fight with their hands or a great weight; backline if they cast or shoot.
static func prefers_front(character: CharacterData) -> bool:
	match character.weapon_type():
		CharacterData.WeaponType.FISTS, CharacterData.WeaponType.GREAT, CharacterData.WeaponType.SPEAR:
			return true
		_:
			return false


## How many of each faction, for the team aura.
static func factions_of(ids: Array) -> Dictionary:
	var counts := {}
	for id: String in ids:
		var character := Roster.character(StringName(id))
		if character == null:
			continue
		var faction := faction_of(character)
		counts[faction] = int(counts.get(faction, 0)) + 1
	return counts


## The aura the whole squad gets: five of a kind is the prize.
static func aura_of(counts: Dictionary) -> Dictionary:
	var best := 0
	for faction: int in counts:
		best = maxi(best, int(counts[faction]))
	match best:
		5:
			return {"bonus": 0.18, "text": "Five of one faction: +18% health and attack"}
		4:
			return {"bonus": 0.12, "text": "Four of one faction: +12% health and attack"}
		3:
			return {"bonus": 0.07, "text": "Three of one faction: +7% health and attack"}
		2:
			return {"bonus": 0.03, "text": "Two of one faction: +3% health and attack"}
		_:
			return {"bonus": 0.0, "text": "Mixed squad: no faction aura"}


## Which stage shows as "chapter-wave": 1-1, 1-2 ... and 2-1 after ten.
static func stage_label(stage: int) -> String:
	var number := maxi(stage, 1)
	return "%d-%d" % [(number - 1) / 10 + 1, (number - 1) % 10 + 1]


static func is_boss_stage(stage: int) -> bool:
	return maxi(stage, 1) % 10 == 0


## Enemies of a stage: the same stage always fields the same five, so a retry is fair.
static func stage_enemies(stage: int) -> Array[Dictionary]:
	var number := maxi(stage, 1)
	var pool := Roster.playable()
	var made: Array[Dictionary] = []
	if pool.is_empty():
		return made
	var random := RandomNumberGenerator.new()
	random.seed = 9973 * number
	var boss := is_boss_stage(number)
	var count := SLOTS
	for i in count:
		var character: CharacterData = pool[random.randi_range(0, pool.size() - 1)]
		if boss and i == 0:
			# The stage boss: the grandest fighter the pool has to hand.
			character = pool[random.randi_range(0, pool.size() - 1)]
		var level := clampi(1 + int(number * 0.85) + random.randi_range(0, 2), 1, MAX_LEVEL)
		made.append({
			"id": String(character.id),
			"level": level,
			"front": i < FRONT_SLOTS,
			"boss": boss and i == 0,
		})
	return made
