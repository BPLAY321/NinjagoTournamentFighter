extends Node
## Autoload "AudioManager": music that crossfades between moods, and pools of sound effects.
## Every file lives in assets/audio and was composed by tools/compose_audio.py.
## Buses: Master, BGM, SFX (stone-hall reverb while in the arena) and UI.

const SONGS: Dictionary = {
	&"menu": "res://assets/audio/music/menu.ogg",
	&"battle": "res://assets/audio/music/battle.ogg",
	&"boss": "res://assets/audio/music/boss.ogg",
	&"main_hub": "res://assets/audio/bgm/main_hub.ogg",
	&"idle_lobby": "res://assets/audio/bgm/idle_lobby.ogg",
	&"idle_battle": "res://assets/audio/bgm/idle_battle.ogg",
	&"action_crimson": "res://assets/audio/bgm/action_crimson.ogg",
	&"action_martial": "res://assets/audio/bgm/action_martial.ogg",
	&"courtroom": "res://assets/audio/bgm/courtroom.ogg",
	&"boss_theme": "res://assets/audio/bgm/boss_theme.ogg",
	&"abyssal_swarm": "res://assets/audio/bgm/abyssal_swarm.ogg",
}
## Which fight music a fighter's element calls for: fire and light burn, wind and storm march,
## water, ice, moon and the void argue their case in a dark courtroom.
const ELEMENT_SONGS: Array[StringName] = [
	&"action_crimson", &"action_martial", &"action_crimson", &"courtroom", &"courtroom", &"action_martial",
	&"action_martial", &"courtroom", &"courtroom", &"action_crimson", &"action_martial",
	&"action_crimson", &"action_crimson", &"courtroom",
]
const SFX_PATH := "res://assets/audio/sfx/%s_%d.wav"
## How many recordings there are of each sound. One is picked at random every time.
const SFX: Dictionary = {
	&"swing_blade": 4, &"swing_blade_heavy": 3, &"swing_great": 4, &"swing_great_heavy": 3,
	&"swing_dual": 4, &"swing_fist": 4, &"swing_fist_heavy": 3, &"swing_chain": 4,
	&"swing_chain_heavy": 3, &"swing_spear": 4, &"swing_spear_heavy": 3,
	&"cast": 4, &"cast_heavy": 3, &"shot": 4, &"shot_heavy": 3, &"bow": 3, &"card": 4,
	&"hit_cut": 4, &"hit_cut_heavy": 3, &"hit_blunt": 4, &"hit_blunt_heavy": 3,
	&"hit_fist": 5, &"hit_fist_heavy": 3, &"hit_magic": 4, &"hit_magic_heavy": 3,
	&"hurt": 3, &"block": 3, &"parry": 2, &"armor": 3, &"slam": 3, &"shockwave": 2, &"launch": 2,
	&"break": 4, &"dodge": 4, &"jump": 3, &"land": 3, &"step": 5,
	&"flare": 1, &"flare_ready": 1, &"warn": 2, &"thunder": 3, &"boss_arrive": 1, &"wave": 1,
	&"glim": 5, &"heal": 1, &"win": 1, &"lose": 1,
	&"tap": 3, &"hover": 2, &"back": 1, &"open": 1, &"buy": 1, &"deny": 1,
}
## Menu sounds go to their own bus and are never pitched about.
const UI_SOUNDS: Array[StringName] = [&"tap", &"hover", &"back", &"open", &"buy", &"deny"]
## Sounds that must always sound the same.
const STEADY: Array[StringName] = [&"flare", &"flare_ready", &"boss_arrive", &"wave", &"heal", &"win", &"lose", &"parry"]

const VOICES := 16
const UI_VOICES := 4
const PITCH_LOW := 0.90
const PITCH_HIGH := 1.12
const CROSSFADE := 1.6
const SILENCE_DB := -60.0

var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _ui_voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _next_ui: int = 0
## Two decks: one fades out while the other fades in.
var _decks: Array[AudioStreamPlayer] = []
var _deck: int = 0
var _song: StringName = &""
var _songs: Dictionary = {}
var _fade: Tween
var _task: int = -1
var _last_played: Dictionary = {}
var _last_take: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		_voices.append(_make_player(&"SFX"))
	for i in UI_VOICES:
		_ui_voices.append(_make_player(&"UI"))
	for i in 2:
		var deck := _make_player(&"BGM")
		deck.volume_db = SILENCE_DB
		_decks.append(deck)
	apply_volume()
	# Reading a hundred and fifty small files on the main thread would hold up the first frame.
	_task = WorkerThreadPool.add_task(_load_all, false, "Load audio")


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _load_all() -> void:
	for song: StringName in SONGS:
		_publish_song.call_deferred(song, load(SONGS[song]) as AudioStream)
	var made := {}
	for sound: StringName in SFX:
		var takes: Array[AudioStream] = []
		for i in SFX[sound]:
			takes.append(load(SFX_PATH % [sound, i + 1]) as AudioStream)
		made[sound] = takes
	_publish.call_deferred(made)


func _publish(made: Dictionary) -> void:
	_streams = made


func _publish_song(song: StringName, stream: AudioStream) -> void:
	# A freshly added track imports without a loop point, and every song here has to loop.
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_songs[song] = stream
	if song == _song:
		_start_song()


## True once every sound is ready to play.
func is_loaded() -> bool:
	return not _streams.is_empty() and _songs.size() == SONGS.size()


## Settings store 0 to 1; menu sounds follow the effects slider.
func apply_volume() -> void:
	var music: float = Save.settings.get("music", 0.7)
	var sfx: float = Save.settings.get("sfx", 0.9)
	_set_bus(&"BGM", music * 0.62)
	_set_bus(&"SFX", sfx * 0.8)
	_set_bus(&"UI", sfx * 0.8)


func _set_bus(bus: StringName, amount: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(amount, 0.0001)))
	AudioServer.set_bus_mute(index, amount <= 0.001)


## The arena rings like a stone hall; menus are dry.
func set_arena(on: bool) -> void:
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"SFX"), 0, on)


# --- Effects -----------------------------------------------------------------

func play(sound: StringName, volume: float = 1.0) -> void:
	var takes: Array = _streams.get(sound, [])
	if takes.is_empty():
		return
	# Identical sounds in the same instant only add noise.
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sound, -100)) < 32:
		return
	_last_played[sound] = now
	var take := randi() % takes.size()
	if takes.size() > 1 and take == int(_last_take.get(sound, -1)):
		take = (take + 1) % takes.size()
	_last_take[sound] = take
	var player: AudioStreamPlayer
	if sound in UI_SOUNDS:
		player = _ui_voices[_next_ui]
		_next_ui = (_next_ui + 1) % UI_VOICES
	else:
		player = _free_voice()
	player.stream = takes[take]
	if sound in UI_SOUNDS or sound in STEADY:
		player.pitch_scale = 1.0
		player.volume_db = linear_to_db(maxf(volume, 0.001))
	else:
		player.pitch_scale = randf_range(PITCH_LOW, PITCH_HIGH)
		player.volume_db = linear_to_db(maxf(volume, 0.001)) + randf_range(-2.5, 0.5)
	player.play()


## An idle voice if there is one, otherwise the one that started longest ago.
func _free_voice() -> AudioStreamPlayer:
	for i in VOICES:
		var player := _voices[(_next_voice + i) % VOICES]
		if not player.playing:
			_next_voice = (_next_voice + i + 1) % VOICES
			return player
	var oldest := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	return oldest


# --- Music -------------------------------------------------------------------

func play_music(song: StringName) -> void:
	if _song == song:
		return
	_song = song
	_start_song()


func current_song() -> StringName:
	return _song


## The track for a mode, and for the fight inside it: "hub", "idle", "idle_battle", "arena",
## "swarm". A boss overrides everything, and an element picks the flavour of the fight music.
func music_for(mode: StringName, element: int = -1, boss: bool = false) -> StringName:
	if boss:
		return &"boss_theme"
	match mode:
		&"hub":
			return &"main_hub"
		&"idle":
			return &"idle_lobby"
		&"idle_battle":
			return &"idle_battle"
		&"swarm":
			return &"abyssal_swarm"
		&"arena":
			if element >= 0 and element < ELEMENT_SONGS.size():
				return ELEMENT_SONGS[element]
			return &"action_crimson"
		_:
			return &"menu"


## Plays the track the mode calls for, crossfading if another one is playing.
func set_mode(mode: StringName, element: int = -1, boss: bool = false) -> void:
	play_music(music_for(mode, element, boss))


func _start_song() -> void:
	var stream := _songs.get(_song) as AudioStream
	if stream == null:
		return
	var old := _decks[_deck]
	_deck = 1 - _deck
	var fresh := _decks[_deck]
	fresh.stream = stream
	fresh.volume_db = SILENCE_DB if old.playing else -8.0
	fresh.play()
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel()
	# Fades in fast and out slowly, so the middle of the change never sags.
	_fade.tween_property(fresh, "volume_db", 0.0, CROSSFADE).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	if old.playing:
		_fade.tween_property(old, "volume_db", SILENCE_DB, CROSSFADE).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
		_fade.chain().tween_callback(old.stop)
