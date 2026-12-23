extends Node
## Autoload "Sound": every sound effect and both music loops are synthesised in code,
## on a worker thread, so the game ships without a single audio file.

const RATE := 22050
const MUSIC_RATE := 16000
const VOICES := 10

## Hirajoshi-flavoured scale, in semitones from the root.
const SCALE: Array[int] = [0, 2, 3, 7, 8, 12, 14, 15, 19, 20]

var _effects: Dictionary = {}
var _songs: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _music: AudioStreamPlayer
var _wanted_song: StringName = &""
var _task: int = -1
var _last_played: Dictionary = {}
## The worker thread has its own generator so it never disturbs gameplay randomness.
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	apply_volume()
	_task = WorkerThreadPool.add_task(_synthesise_all, false, "Synthesise audio")


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func apply_volume() -> void:
	var music: float = Save.settings.get("music", 0.7)
	var sfx: float = Save.settings.get("sfx", 0.9)
	_music.volume_db = linear_to_db(maxf(music * 0.55, 0.0001))
	for player in _players:
		player.volume_db = linear_to_db(maxf(sfx, 0.0001))


func play(sound: StringName, pitch_spread: float = 0.08) -> void:
	var stream := _effects.get(sound) as AudioStreamWAV
	if stream == null:
		return
	# Identical sounds in the same instant only add noise.
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sound, -100)) < 35:
		return
	_last_played[sound] = now
	var player := _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	player.stream = stream
	player.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	player.play()


func play_music(song: StringName) -> void:
	if _wanted_song == song and _music.playing:
		return
	_wanted_song = song
	_start_song()


func _start_song() -> void:
	var stream := _songs.get(_wanted_song) as AudioStreamWAV
	if stream == null:
		return
	_music.stream = stream
	_music.play()


# --- Synthesis (worker thread) -------------------------------------------------

func _synthesise_all() -> void:
	var made := {
		&"swing": _noise_sweep(0.16, 0.5, 0.12, 0.35),
		&"swing_heavy": _noise_sweep(0.26, 0.6, 0.05, 0.25),
		&"hit": _thump(0.16, 210.0, 70.0, 0.5),
		&"hit_heavy": _thump(0.34, 150.0, 38.0, 0.7),
		&"hurt": _thump(0.22, 320.0, 110.0, 0.3),
		&"block": _bell(0.22, [880.0, 1320.0, 2090.0], 18.0, 0.35),
		&"parry": _bell(0.5, [1174.0, 1760.0, 2637.0], 7.0, 0.45),
		&"break": _crunch(0.32),
		&"glim": _bell(0.18, [1568.0, 2349.0], 16.0, 0.28),
		&"heal": _arpeggio([523.0, 659.0, 784.0], 0.07, 0.35),
		&"jump": _chirp(0.16, 260.0, 520.0, 0.3),
		&"dodge": _noise_sweep(0.2, 0.35, 0.25, 0.08),
		&"slam": _thump(0.5, 120.0, 30.0, 0.8),
		&"flare": _arpeggio([392.0, 523.0, 622.0, 784.0, 1046.0], 0.06, 0.5),
		&"warn": _bell(0.3, [622.0, 659.0], 9.0, 0.3),
		&"tap": _bell(0.09, [740.0, 1109.0], 40.0, 0.3),
		&"buy": _arpeggio([659.0, 880.0, 1318.0], 0.08, 0.4),
		&"deny": _chirp(0.18, 220.0, 150.0, 0.35),
		&"win": _arpeggio([392.0, 466.0, 587.0, 784.0, 932.0, 1174.0], 0.13, 0.5),
		&"lose": _arpeggio([392.0, 311.0, 294.0, 196.0], 0.2, 0.45),
	}
	_publish_effects.call_deferred(made)
	_publish_song.call_deferred(&"menu", _compose_menu())
	_publish_song.call_deferred(&"battle", _compose_battle())


func _publish_effects(made: Dictionary) -> void:
	_effects = made


func _publish_song(song: StringName, stream: AudioStreamWAV) -> void:
	_songs[song] = stream
	if song == _wanted_song:
		_start_song()


func _to_wav(samples: PackedFloat32Array, rate: int, looped: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav


func _buffer(seconds: float, rate: int = RATE) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * rate))
	return samples


func _noise_sweep(length: float, gain: float, from: float, to: float) -> AudioStreamWAV:
	var out := _buffer(length)
	var low := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		low += (_rng.randf_range(-1.0, 1.0) - low) * lerpf(from, to, t)
		out[i] = low * sin(t * PI) * gain * 1.6
	return _to_wav(out, RATE, false)


func _thump(length: float, from: float, to: float, noise: float) -> AudioStreamWAV:
	var out := _buffer(length)
	var phase := 0.0
	var low := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		phase += TAU * lerpf(to, from, exp(-t * 7.0)) / RATE
		low += (_rng.randf_range(-1.0, 1.0) - low) * 0.3
		out[i] = (sin(phase) * 0.75 + low * noise * exp(-t * 14.0)) * exp(-t * 5.0) * 0.9
	return _to_wav(out, RATE, false)


func _crunch(length: float) -> AudioStreamWAV:
	var out := _buffer(length)
	var low := 0.0
	var gate := 1.0
	for i in out.size():
		var t := float(i) / out.size()
		if i % 380 == 0:
			gate = _rng.randf_range(0.2, 1.0)
		low += (_rng.randf_range(-1.0, 1.0) - low) * 0.45
		out[i] = low * gate * exp(-t * 6.0) * 0.8
	return _to_wav(out, RATE, false)


func _bell(length: float, partials: Array, decay: float, gain: float) -> AudioStreamWAV:
	var out := _buffer(length)
	for i in out.size():
		var t := float(i) / RATE
		var value := 0.0
		for n in partials.size():
			value += sin(TAU * partials[n] * t) * exp(-t * decay * (1.0 + n * 0.6)) / (n + 1.0)
		out[i] = value * gain * minf(1.0, float(out.size() - i) / 200.0)
	return _to_wav(out, RATE, false)


func _chirp(length: float, from: float, to: float, gain: float) -> AudioStreamWAV:
	var out := _buffer(length)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		phase += TAU * lerpf(from, to, t) / RATE
		out[i] = (sin(phase) + sin(phase * 2.0) * 0.3) * sin(t * PI) * gain
	return _to_wav(out, RATE, false)


func _arpeggio(notes: Array, step: float, gain: float) -> AudioStreamWAV:
	var out := _buffer(step * notes.size() + 0.5)
	for n in notes.size():
		_pluck(out, RATE, n * step, notes[n], 0.5, gain)
	return _to_wav(out, RATE, false)


## Adds one plucked-string note into the buffer, wrapping round for seamless loops.
func _pluck(out: PackedFloat32Array, rate: int, start: float, pitch: float, length: float, gain: float) -> void:
	var first := int(start * rate)
	var step := TAU * pitch / rate
	var count := int(length * rate)
	var size := out.size()
	for i in count:
		var t := float(i) / rate
		var fade := exp(-t * 4.5 / length) * minf(1.0, i / 60.0) * minf(1.0, (count - i) / 200.0)
		var wave := sin(step * i) + 0.45 * sin(step * 2.0 * i) * exp(-t * 6.0) + 0.2 * sin(step * 3.01 * i) * exp(-t * 11.0)
		var at := (first + i) % size
		out[at] += wave * fade * gain


func _drum(out: PackedFloat32Array, rate: int, start: float, from: float, to: float, length: float, noise: float, gain: float) -> void:
	var first := int(start * rate)
	var count := int(length * rate)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += TAU * lerpf(to, from, exp(-t * 9.0)) / rate
		var value := sin(phase) * (1.0 - noise) + _rng.randf_range(-1.0, 1.0) * noise
		out[(first + i) % out.size()] += value * exp(-t * 6.0) * gain * minf(1.0, (count - i) / 100.0)


func _note(root: float, degree: int) -> float:
	return root * pow(2.0, SCALE[degree] / 12.0)


## Slow and sparse: an evening market before the crowds arrive.
func _compose_menu() -> AudioStreamWAV:
	var beat := 60.0 / 76.0
	var out := _buffer(beat * 32.0, MUSIC_RATE)
	var melody: Array[Vector2i] = [
		Vector2i(0, 5), Vector2i(3, 4), Vector2i(4, 3), Vector2i(8, 2), Vector2i(10, 3), Vector2i(11, 1),
		Vector2i(16, 5), Vector2i(18, 7), Vector2i(20, 6), Vector2i(23, 4), Vector2i(24, 3), Vector2i(28, 1),
		Vector2i(30, 2),
	]
	for note in melody:
		_pluck(out, MUSIC_RATE, note.x * beat, _note(293.66, note.y), 2.4, 0.2)
		_pluck(out, MUSIC_RATE, note.x * beat + beat * 0.5, _note(587.32, note.y), 1.2, 0.05)
	var bass: Array[int] = [0, 4, 3, 1]
	for bar in 8:
		_pluck(out, MUSIC_RATE, bar * 4.0 * beat, _note(73.42, bass[bar / 2 % 4]), 3.0, 0.26)
		_pluck(out, MUSIC_RATE, (bar * 4.0 + 2.5) * beat, _note(146.84, bass[bar / 2 % 4]), 1.6, 0.12)
	return _to_wav(out, MUSIC_RATE, true)


## Hand drums and a restless plucked riff for the arena.
func _compose_battle() -> AudioStreamWAV:
	var step := 60.0 / 124.0 / 2.0
	var out := _buffer(step * 64.0, MUSIC_RATE)
	var riff: Array[int] = [0, -1, 2, 0, -1, 3, 2, -1, 0, -1, 4, 3, -1, 2, 1, -1]
	var answer: Array[int] = [5, -1, 4, -1, 3, 4, -1, 2, 3, -1, 1, -1, 2, 1, 0, -1]
	for i in 64:
		var bar := i / 16
		var line := riff if bar % 2 == 0 else answer
		var degree := line[i % 16]
		if degree >= 0:
			_pluck(out, MUSIC_RATE, i * step, _note(220.0, degree), 0.42, 0.15)
			if bar == 3:
				_pluck(out, MUSIC_RATE, i * step, _note(440.0, degree), 0.3, 0.07)
		if i % 8 == 0 or i % 8 == 3 or i % 16 == 14:
			_drum(out, MUSIC_RATE, i * step, 130.0, 46.0, 0.3, 0.05, 0.42)
		if i % 8 == 4:
			_drum(out, MUSIC_RATE, i * step, 240.0, 150.0, 0.18, 0.45, 0.24)
		if i % 2 == 1:
			_drum(out, MUSIC_RATE, i * step, 900.0, 700.0, 0.05, 0.8, 0.07)
		if i % 16 == 0:
			_pluck(out, MUSIC_RATE, i * step, _note(55.0, [0, 3, 4, 1][bar]), 1.4, 0.3)
	return _to_wav(out, MUSIC_RATE, true)
