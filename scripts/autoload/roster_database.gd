extends Node
## Autoload "Roster": read-only access to every fighter, chapter and suit.

const MANIFEST_PATH := "res://data/roster.tres"

var characters: Array[CharacterData] = []
var chapters: Array[ChapterData] = []
var suits: Array[SuitData] = []

var _by_id: Dictionary = {}
var _suit_by_id: Dictionary = {}


func _ready() -> void:
	var manifest := load(MANIFEST_PATH) as RosterManifest
	if manifest == null:
		push_error("Roster manifest could not be loaded from %s" % MANIFEST_PATH)
		return
	characters = manifest.characters
	chapters = manifest.chapters
	suits = manifest.suits
	for character in characters:
		_by_id[character.id] = character
	for suit in suits:
		_suit_by_id[suit.id] = suit


func has_character(id: StringName) -> bool:
	return _by_id.has(id)


func character(id: StringName) -> CharacterData:
	return _by_id.get(id) as CharacterData


func suit(id: StringName) -> SuitData:
	return _suit_by_id.get(id, suits[0]) as SuitData


func has_suit(id: StringName) -> bool:
	return _suit_by_id.has(id)


func chapter(number: int) -> ChapterData:
	return chapters[clampi(number, 1, chapters.size()) - 1]


func playable() -> Array[CharacterData]:
	return characters.filter(func(c: CharacterData) -> bool: return c.is_playable())


func playable_with(type: CharacterData.WeaponType) -> Array[CharacterData]:
	return characters.filter(func(c: CharacterData) -> bool: return c.is_playable() and c.weapon_type() == type)
