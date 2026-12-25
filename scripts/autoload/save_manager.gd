extends Node
## Autoload "Save": everything the player keeps, stored as JSON in user://save_data.json.

signal glims_changed(total: int)
signal roster_changed

const SAVE_VERSION := 1
const MAX_LEVEL := 30
const STATS: Array[String] = ["health", "power", "speed", "flare"]
const STAT_NAMES: Dictionary = {
	"health": "Wax", "power": "Heat", "speed": "Draught", "flare": "Flare",
}
const STAT_TEXT: Dictionary = {
	"health": "+8% health", "power": "+7% damage", "speed": "+2% speed", "flare": "+6% Flare gain",
}
const STARTERS: Array[String] = ["tamsin_wick", "bodkin_rudd"]

## Tests point this somewhere else so they never touch a real save.
var save_path: String = "user://save_data.json"

var glims: int = 0
var unlocked: Array[String] = []
var suits_owned: Dictionary = {}
var suits_worn: Dictionary = {}
var upgrades: Dictionary = {}
var selected: String = STARTERS[0]
var nights_cleared: int = 0
var best_wave: int = 0
## The Abyssal Swarm: longest time survived (s) and how often it was beaten.
var swarm_time: int = 0
var swarm_wins: int = 0
var settings: Dictionary = {}


func _ready() -> void:
	load_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func reset() -> void:
	glims = 0
	unlocked = STARTERS.duplicate()
	suits_owned = {}
	suits_worn = {}
	upgrades = {}
	selected = STARTERS[0]
	nights_cleared = 0
	best_wave = 0
	swarm_time = 0
	swarm_wins = 0
	settings = {
		"music": 0.7, "sfx": 0.9, "vibration": true, "high_quality": true, "language": "", "swap_confirm": false,
		# Phones: cap the frame rate to save battery and heat, and draw at a lower
		# resolution when the GPU struggles. 0 fps means "as fast as it can".
		"fps_limit": 60, "render_scale": 1.0, "swarm_endless": false,
	}


func load_game() -> void:
	reset()
	for path: String in [save_path, save_path + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
			push_warning("Save file %s is damaged, trying the backup." % path)
			continue
		_apply(json.data)
		break
	glims_changed.emit(glims)
	roster_changed.emit()


## Writes to a temporary file first so a crash can never leave half a save behind.
func save_game() -> bool:
	var data := {
		"version": SAVE_VERSION,
		"glims": glims,
		"unlocked": unlocked,
		"suits_owned": suits_owned,
		"suits_worn": suits_worn,
		"upgrades": upgrades,
		"selected": selected,
		"nights_cleared": nights_cleared,
		"best_wave": best_wave,
		"swarm_time": swarm_time,
		"swarm_wins": swarm_wins,
		"settings": settings,
	}
	var temp_path := save_path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write the save file: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(save_path, save_path + ".bak")
		DirAccess.remove_absolute(save_path)
	return DirAccess.rename_absolute(temp_path, save_path) == OK


func _apply(data: Dictionary) -> void:
	glims = maxi(0, _to_int(data.get("glims"), 0))
	nights_cleared = clampi(_to_int(data.get("nights_cleared"), 0), 0, Roster.chapters.size())
	best_wave = maxi(0, _to_int(data.get("best_wave"), 0))
	swarm_time = maxi(0, _to_int(data.get("swarm_time"), 0))
	swarm_wins = maxi(0, _to_int(data.get("swarm_wins"), 0))
	if data.get("unlocked") is Array:
		for id: Variant in data["unlocked"]:
			if id is String and _is_playable(id) and not unlocked.has(id):
				unlocked.append(id)
	if data.get("suits_owned") is Dictionary:
		for id: Variant in data["suits_owned"]:
			var owned: Variant = data["suits_owned"][id]
			if _is_playable(str(id)) and owned is Array:
				suits_owned[str(id)] = owned.filter(func(s: Variant) -> bool: return Roster.has_suit(str(s)))
	if data.get("suits_worn") is Dictionary:
		for id: Variant in data["suits_worn"]:
			var worn := str(data["suits_worn"][id])
			if owns_suit(str(id), worn):
				suits_worn[str(id)] = worn
	if data.get("upgrades") is Dictionary:
		for id: Variant in data["upgrades"]:
			var levels: Variant = data["upgrades"][id]
			if not _is_playable(str(id)) or not levels is Dictionary:
				continue
			var clean := {}
			for stat in STATS:
				clean[stat] = clampi(_to_int(levels.get(stat), 0), 0, MAX_LEVEL)
			upgrades[str(id)] = clean
	if data.get("selected") is String and unlocked.has(data["selected"]):
		selected = data["selected"]
	if data.get("settings") is Dictionary:
		var saved: Dictionary = data["settings"]
		for key: String in settings:
			var value: Variant = saved.get(key)
			if settings[key] is bool and value is bool:
				settings[key] = value
			elif settings[key] is String and value is String:
				settings[key] = value
			elif settings[key] is int and (value is float or value is int):
				settings[key] = int(value)
			elif settings[key] is float and (value is float or value is int):
				settings[key] = float(value)
		# JSON numbers arrive as floats, so everything is put back in range here.
		settings["music"] = clampf(settings["music"], 0.0, 1.0)
		settings["sfx"] = clampf(settings["sfx"], 0.0, 1.0)
		settings["render_scale"] = clampf(settings["render_scale"], 0.5, 1.0)
		settings["fps_limit"] = clampi(settings["fps_limit"], 0, 120)


func _to_int(value: Variant, fallback: int) -> int:
	return int(value) if value is float or value is int else fallback


func _is_playable(id: String) -> bool:
	return Roster.has_character(id) and Roster.character(id).is_playable()


# --- Glims -------------------------------------------------------------------

func add_glims(amount: int) -> void:
	glims = maxi(0, glims + amount)
	glims_changed.emit(glims)


func spend(amount: int) -> bool:
	if amount < 0 or glims < amount:
		return false
	add_glims(-amount)
	return true


# --- Fighters ----------------------------------------------------------------

func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


func unlock(id: String) -> bool:
	if is_unlocked(id) or not _is_playable(id) or not spend(Roster.character(id).price):
		return false
	unlocked.append(id)
	save_game()
	roster_changed.emit()
	return true


func select(id: String) -> void:
	if is_unlocked(id):
		selected = id
		save_game()
		roster_changed.emit()


func selected_character() -> CharacterData:
	return Roster.character(selected)


# --- Upgrades ----------------------------------------------------------------

func level(id: String, stat: String) -> int:
	return int((upgrades.get(id, {}) as Dictionary).get(stat, 0))


func upgrade_cost(id: String, stat: String) -> int:
	var next := level(id, stat) + 1
	return 60 * next + 15 * next * next


func upgrade(id: String, stat: String) -> bool:
	if not is_unlocked(id) or not STATS.has(stat) or level(id, stat) >= MAX_LEVEL:
		return false
	if not spend(upgrade_cost(id, stat)):
		return false
	var levels: Dictionary = upgrades.get(id, {})
	levels[stat] = level(id, stat) + 1
	upgrades[id] = levels
	save_game()
	roster_changed.emit()
	return true


# --- Suits -------------------------------------------------------------------

func owns_suit(id: String, suit_id: String) -> bool:
	return suit_id == "everyday" or (suits_owned.get(id, []) as Array).has(suit_id)


func buy_suit(id: String, suit_id: String) -> bool:
	if not is_unlocked(id) or owns_suit(id, suit_id) or not Roster.has_suit(suit_id):
		return false
	if not spend(Roster.suit(suit_id).price):
		return false
	var owned: Array = suits_owned.get(id, [])
	owned.append(suit_id)
	suits_owned[id] = owned
	wear_suit(id, suit_id)
	return true


func wear_suit(id: String, suit_id: String) -> void:
	if owns_suit(id, suit_id):
		suits_worn[id] = suit_id
		save_game()
		roster_changed.emit()


func worn_suit(id: String) -> SuitData:
	return Roster.suit(StringName(suits_worn.get(id, "everyday")))


# --- Progress ----------------------------------------------------------------

func is_night_open(number: int) -> bool:
	return number <= nights_cleared + 1


func clear_night(number: int) -> void:
	nights_cleared = maxi(nights_cleared, number)
	save_game()


func record_wave(wave: int) -> bool:
	if wave <= best_wave:
		return false
	best_wave = wave
	save_game()
	return true


## Returns true for a new record.
func record_swarm(seconds: int, won: bool) -> bool:
	var record := seconds > swarm_time
	swarm_time = maxi(swarm_time, seconds)
	if won:
		swarm_wins += 1
	save_game()
	return record


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	save_game()
