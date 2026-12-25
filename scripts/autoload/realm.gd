extends Node
## Autoload "Realm": the Idle Realm, which gathers Glims for the player whether or not the game
## is running. The player spends Glims on keepers (who raise the rate) and lanterns (which raise
## how much light can be stored while away).
##
## Kept in its own file, so idle progress can never damage a fight's save and the two can be
## balanced separately.

signal changed

const PATH := "user://idle_realm.json"
const VERSION := 1
## Glims per second from an empty realm. Small on purpose: it is pocket money, not a living.
const BASE_RATE := 0.012
## Each keeper adds this fraction of the base rate.
const KEEPER_GAIN := 0.55
const KEEPER_MAX := 24
## Each lantern adds this many hours to the offline cap.
const LANTERN_HOURS := 0.75
const LANTERN_MAX := 20
const BASE_HOURS := 2.0
const KEEPER_COST := 150
const LANTERN_COST := 220
## How often the stored total is written to disk, in seconds.
const SAVE_EVERY := 20.0

## Glims waiting to be collected, and the fractions of a Glim not yet counted.
var stored: float = 0.0
var keepers: int = 0
var lanterns: int = 0
## Unix time of the last write, so time away can be worked out after the game was closed.
var last_seen: float = 0.0

## Tests point this somewhere else so they never touch a real file.
var save_path: String = PATH

var _clock: float = 0.0
var _dirty: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_realm()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_realm()


# --- Numbers -------------------------------------------------------------------

## Glims per second the realm gathers right now.
func rate() -> float:
	return BASE_RATE * (1.0 + KEEPER_GAIN * keepers)


## How long the realm keeps gathering while the player is away, in seconds.
func cap_seconds() -> float:
	return (BASE_HOURS + LANTERN_HOURS * lanterns) * 3600.0


## How many Glims are waiting. Nothing beyond the cap is ever paid, however the file was written.
func waiting() -> int:
	return int(minf(stored, rate() * cap_seconds()))


func is_full() -> bool:
	return stored >= rate() * minf(cap_seconds(), _away_seconds())


func keeper_cost() -> int:
	return KEEPER_COST * (keepers + 1)


func lantern_cost() -> int:
	return LANTERN_COST * (lanterns + 1)


func can_buy_keepers() -> bool:
	return keepers < KEEPER_MAX


func can_buy_lanterns() -> bool:
	return lanterns < LANTERN_MAX


## Glims per hour at the current rate, for the panel.
func per_hour() -> float:
	return rate() * 3600.0


## Hours until the store is full from empty.
func fill_hours() -> float:
	return cap_seconds() / 3600.0


# --- Playing -------------------------------------------------------------------

func _process(delta: float) -> void:
	# Time only counts up to the cap: an idle realm is a trickle, not a bank.
	var cap := rate() * cap_seconds()
	if stored < cap:
		stored = minf(cap, stored + rate() * delta)
		_dirty = true
	_clock += delta
	if _clock >= SAVE_EVERY:
		_clock = 0.0
		save_realm()


## Takes everything that has gathered and returns it. The caller adds it to the purse.
func collect() -> int:
	var amount := waiting()
	stored = maxf(0.0, stored - amount)
	last_seen = Time.get_unix_time_from_system()
	save_realm()
	changed.emit()
	return amount


func buy_keeper() -> bool:
	if not can_buy_keepers() or not Save.spend(keeper_cost()):
		return false
	keepers += 1
	last_seen = Time.get_unix_time_from_system()
	save_realm()
	changed.emit()
	return true


func buy_lantern() -> bool:
	if not can_buy_lanterns() or not Save.spend(lantern_cost()):
		return false
	lanterns += 1
	last_seen = Time.get_unix_time_from_system()
	save_realm()
	changed.emit()
	return true


func reset() -> void:
	stored = 0.0
	keepers = 0
	lanterns = 0
	last_seen = Time.get_unix_time_from_system()


# --- Storing -------------------------------------------------------------------

func _away_seconds() -> float:
	if last_seen <= 0.0:
		return 0.0
	return maxf(0.0, Time.get_unix_time_from_system() - last_seen)


func load_realm() -> void:
	reset()
	if not FileAccess.file_exists(save_path):
		last_seen = Time.get_unix_time_from_system()
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK or not (json.data is Dictionary):
		push_warning("The idle realm file is damaged; starting it again.")
		last_seen = Time.get_unix_time_from_system()
		return
	var data: Dictionary = json.data
	keepers = clampi(int(data.get("keepers", 0)), 0, KEEPER_MAX)
	lanterns = clampi(int(data.get("lanterns", 0)), 0, LANTERN_MAX)
	last_seen = float(data.get("last_seen", 0.0))
	# Time away is paid for now, at the rate the realm had when the game closed.
	var away := _away_seconds()
	stored = clampf(float(data.get("stored", 0.0)) + rate() * minf(away, cap_seconds()), 0.0, rate() * cap_seconds())
	last_seen = Time.get_unix_time_from_system()


func save_realm() -> bool:
	var data := {
		"version": VERSION,
		"stored": stored,
		"keepers": keepers,
		"lanterns": lanterns,
		"last_seen": Time.get_unix_time_from_system(),
	}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write the idle realm: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	# Storing counts as "seen now", so closing the game does not pay the same minutes twice.
	last_seen = data["last_seen"]
	_dirty = false
	return true
