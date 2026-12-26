class_name RosterManifest
extends Resource
## Master list of game data. Loading this one file loads every fighter, chapter and suit,
## which keeps exported builds safe: nothing relies on listing folders at runtime.

@export var characters: Array[CharacterData] = []
@export var chapters: Array[ChapterData] = []
@export var suits: Array[SuitData] = []
