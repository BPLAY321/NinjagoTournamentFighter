class_name FighterLook
extends Resource
## How a fighter looks: colours plus lists of modular pieces. Every name in `hair` and `outfit`
## is a method of AnimeBody (hair_<name>, wear_<name>), so new pieces only need a new method.

@export_group("Colours")
@export var skin: Color = Color("f7d7c2")
@export var eyes: Color = Color("5a8fd6")
@export var hair_color: Color = Color("4a3428")
@export var hair_tip: Color = Color("6b4c38")
@export var main: Color = Color("7a2b3a")
@export var second: Color = Color("2b2433")
@export var accent: Color = Color("f2e6d6")
@export var metal: Color = Color("d9a441")

@export_group("Pieces")
@export var hair: PackedStringArray = PackedStringArray(["cap", "bangs", "short"])
@export var outfit: PackedStringArray = PackedStringArray(["trousers", "tunic", "belt", "boots"])
## calm, fierce, sleepy, smug or masked.
@export var mood: StringName = &"calm"
## Things that hover around the fighter: cards, ice, glass, notes, embers or petals.
@export var floating: StringName = &""
## 0.8 slender to 1.4 hulking.
@export_range(0.8, 1.5, 0.05) var build: float = 1.0
## 0 broad-chested to 1 curvy. Below zero it is guessed from the clothes and hair.
@export_range(-1.0, 1.0, 0.1) var curve: float = -1.0


func figure() -> float:
	if curve >= 0.0:
		return curve
	if hair.has("beard"):
		return 0.0
	for piece: String in ["corset", "gown", "skirt", "apron", "tiara"]:
		if outfit.has(piece):
			return 1.0
	for piece: String in ["twin_tails", "wavy", "long", "bun"]:
		if hair.has(piece):
			return 0.8 if build < 1.1 else 0.3
	return 0.0
