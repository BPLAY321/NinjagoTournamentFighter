class_name SwarmRelics
extends RefCounted
## What the Shattered Grimoire offers during a run of the Abyssal Swarm: skills that fight by
## themselves, relics that make everything better, and what a skill awakens to when it is fully
## learned and its relic is at hand.
##
## A skill's `steps` say what every further level adds. Their names are the keys of STEP_TEXT.

const MAX_SKILLS := 5
const MAX_RELICS := 5
const SKILL_LEVELS := 6
const RELIC_LEVELS := 5
const CRIT := 2.0

## "art" is the fighter's own weapon; its names come from the fighter.
const SKILLS: Dictionary = {
	&"art": {
		"name": "Weapon Mastery", "text": "Your own weapon strikes harder and wider.",
		"pair": &"boots", "awakened": "Awakened Weapon", "awakened_text": "Every finisher sends a shockwave through the whole crowd around you.",
		"color": Color("ffd98a"), "damage": 1.0, "rest": 0.0,
		"steps": [{}, {"damage": 0.20}, {"area": 0.12}, {"damage": 0.25}, {"area": 0.12}, {"damage": 0.35}],
	},
	&"blades": {
		"name": "Orbiting Mirror Blades", "text": "Splinters of the Blighted Mirror circle you and cut whatever they touch.",
		"pair": &"lens", "awakened": "Hall of a Thousand Mirrors", "awakened_text": "A second ring of blades turns the other way, further out.",
		"color": Color("9feaff"), "damage": 8.0, "rest": 0.0, "count": 2,
		"steps": [{}, {"count": 1}, {"damage": 0.25}, {"count": 1, "area": 0.12}, {"damage": 0.30}, {"count": 1, "area": 0.12}],
	},
	&"totem": {
		"name": "Chain Lightning Totem", "text": "Plants a totem whose lightning leaps from foe to foe.",
		"pair": &"watch", "awakened": "Cathedral of Storms", "awakened_text": "Three totems at once, and their lightning hardly ever ends.",
		"color": Color("c9a6ff"), "damage": 11.0, "rest": 7.0, "count": 3,
		"steps": [{}, {"count": 1}, {"damage": 0.25}, {"rest": 0.15}, {"count": 2}, {"damage": 0.35}],
	},
	&"frost": {
		"name": "Frost Nova Pulse", "text": "A ring of northern winter bursts from you and slows everyone it reaches.",
		"pair": &"rose", "awakened": "Winter Without End", "awakened_text": "The cold reaches much further and freezes the crowd where it stands.",
		"color": Color("8fdcff"), "damage": 12.0, "rest": 4.4, "area": 3.1,
		"steps": [{}, {"area": 0.15}, {"damage": 0.30}, {"rest": 0.15}, {"area": 0.20}, {"damage": 0.40}],
	},
	&"cards": {
		"name": "Seeking Arcane Cards", "text": "Cards from a deck without a queen seek out the nearest foes.",
		"pair": &"eye", "awakened": "The Queen's Last Hand", "awakened_text": "More cards, and every one of them bursts where it lands.",
		"color": Color("ff8fb0"), "damage": 10.0, "rest": 1.7, "count": 2,
		"steps": [{}, {"count": 1}, {"damage": 0.25}, {"rest": 0.15}, {"count": 1}, {"damage": 0.30, "count": 1}],
	},
	&"meteor": {
		"name": "Meteor Flame Pillar", "text": "A falling star strikes where the crowd is thickest and leaves the ground burning.",
		"pair": &"lodestone", "awakened": "Choir of Falling Stars", "awakened_text": "The stars come down in fives.",
		"color": Color("ff9a4d"), "damage": 30.0, "rest": 4.0, "count": 1, "area": 2.1,
		"steps": [{}, {"damage": 0.25}, {"area": 0.18}, {"count": 1}, {"rest": 0.18}, {"damage": 0.35}],
	},
	&"bullets": {
		"name": "Ricochet Silver Bullets", "text": "Blessed silver that jumps from one beast to the next.",
		"pair": &"escapement", "awakened": "Silver Requiem", "awakened_text": "Three bullets at a time, and none of them wants to stop.",
		"color": Color("e8eef8"), "damage": 13.0, "rest": 2.0, "count": 1, "bounces": 2,
		"steps": [{}, {"bounces": 1}, {"damage": 0.25}, {"count": 1}, {"bounces": 2}, {"damage": 0.35}],
	},
}

## `each` is what one level gives, as a share of the whole; its text takes it in percent.
const RELICS: Dictionary = {
	&"escapement": {"name": "Restless Escapement", "text": "Your weapon strikes %d%% faster.", "each": 0.09, "color": Color("d9a45a")},
	&"lens": {"name": "Cartographer's Lens", "text": "Everything you do reaches %d%% further.", "each": 0.09, "color": Color("7fe0d0")},
	&"boots": {"name": "Seven-League Boots", "text": "You move %d%% faster.", "each": 0.07, "color": Color("b7e27a")},
	&"lodestone": {"name": "Lodestone Heart", "text": "Shards come to you from %d%% further away.", "each": 0.35, "color": Color("ff7f8c")},
	&"rose": {"name": "Rose Under Glass", "text": "Health +%d%%, and wounds close by themselves.", "each": 0.12, "color": Color("ff6f91")},
	&"eye": {"name": "Huntsman's Eye", "text": "+%d%% chance to strike twice as hard.", "each": 0.07, "color": Color("ffe07a")},
	&"watch": {"name": "Hare's Pocket Watch", "text": "Skills are ready again %d%% sooner.", "each": 0.07, "color": Color("a9b8ff")},
}

## Texts for level steps. Shares become percent, the others are plain numbers.
const STEP_TEXT: Dictionary = {
	"damage": "Damage +%d%%", "area": "Reach +%d%%", "rest": "Rest -%d%%", "count": "+%d more at once", "bounces": "+%d more bounces",
}

## When there is nothing left to learn.
const GIFTS: Dictionary = {
	&"feast": {"name": "Lantern Oil", "text": "Restores a third of your health.", "color": Color("ff9a86")},
	&"purse": {"name": "Pouch of Glims", "text": "60 Glims to take home.", "color": Color("ffd45a")},
}


static func skill(id: StringName) -> Dictionary:
	return SKILLS[id]


static func color(id: StringName) -> Color:
	for table: Dictionary in [SKILLS, RELICS, GIFTS]:
		if table.has(id):
			return table[id]["color"]
	return Color.WHITE


## What the next level of a skill brings, in the player's language: "Damage +25%, Reach +12%".
static func step_text(id: StringName, level: int) -> String:
	var parts := PackedStringArray()
	var step: Dictionary = SKILLS[id]["steps"][level - 1]
	for key: String in step:
		var amount: float = step[key]
		parts.append(TranslationServer.translate(STEP_TEXT[key]) % (int(amount) if key in ["count", "bounces"] else roundi(amount * 100.0)))
	return ", ".join(parts)


static func relic_text(id: StringName, level: int) -> String:
	var spec: Dictionary = RELICS[id]
	return String(TranslationServer.translate(spec["text"])) % roundi(float(spec["each"]) * level * 100.0)
