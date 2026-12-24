class_name PlayerFighter
extends Fighter
## The fighter under the player's thumb. Touch buttons, the keyboard, a gamepad and the
## tests all drive it through the same few calls: set_move(), press() and release().

signal flare_changed(current: float, maximum: float)
signal combo_changed(count: int)
signal heavy_changed(ready: float)

const FLARE_MAX := 100.0
const BUFFER_TIME := 0.22
const COMBO_WINDOW := 0.45
const HIT_CHAIN_TIME := 2.2
const LOCK_ON_RANGE := 4.6
## Rest between two heavy attacks (s). A heavy is the finisher without the combo in front of it.
const HEAVY_REST := 2.4
## How long a finisher freezes the action, per weapon type (s).
const HITSTOP: Array[float] = [0.045, 0.060, 0.040, 0.035, 0.040, 0.055, 0.045, 0.050]

var flare: float = 0.0
var hit_chain: int = 0
var best_chain: int = 0
var glim_multiplier: float = 1.0

var _touch_move: Vector2 = Vector2.ZERO
var _buffer: Dictionary = {}
var _block_held: bool = false
var _combo_left: float = 0.0
var _chain_left: float = 0.0
var _flare_multiplier: float = 1.0
var _heavy_left: float = 0.0
var _ultimate: UltimateMove
var _marker: MeshInstance3D


func _ready() -> void:
	is_player = true
	super()
	hit_landed.connect(_on_hit_landed)
	# A gold ring on the floor, so you never lose yourself in a crowd.
	_marker = MeshKit.add(self, MeshKit.ring(0.95, 0.1, 32), MeshKit.light(Color(1.0, 0.82, 0.35, 0.85)), Vector3.UP * 0.05, Vector3.ZERO, Vector3(1, 0.3, 1))
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare_changed.emit(flare, FLARE_MAX)


func _process(_delta: float) -> void:
	_marker.global_position.y = 0.05


func _apply_bonuses() -> void:
	var id := String(data.id)
	max_health *= 1.0 + 0.08 * Save.level(id, "health")
	power *= 1.0 + 0.07 * Save.level(id, "power")
	move_speed *= 1.0 + 0.02 * Save.level(id, "speed")
	_flare_multiplier = data.flare * (1.0 + 0.06 * Save.level(id, "flare"))
	if suit != null:
		max_health *= suit.health_mult
		power *= suit.power_mult
		move_speed *= suit.speed_mult
		defense += suit.defense_bonus
		_flare_multiplier *= suit.flare_mult
		glim_multiplier = suit.glim_mult


# --- Input -------------------------------------------------------------------

## Stick direction in screen space: x is right, y is down.
func set_move(stick: Vector2) -> void:
	_touch_move = stick


func press(action: StringName) -> void:
	_buffer[action] = BUFFER_TIME
	if action == &"guard":
		_block_held = true


func release(action: StringName) -> void:
	if action == &"guard":
		_block_held = false


func _unhandled_input(event: InputEvent) -> void:
	for action: StringName in [&"attack", &"heavy", &"jump", &"guard", &"flare"]:
		if event.is_action_pressed(action):
			press(action)
		elif event.is_action_released(action):
			release(action)


func _wants(action: StringName) -> bool:
	return _buffer.get(action, 0.0) > 0.0


func _use(action: StringName) -> void:
	_buffer.erase(action)


func _think(delta: float) -> void:
	for action: StringName in _buffer.keys():
		_buffer[action] -= delta
		if _buffer[action] <= 0.0:
			_buffer.erase(action)
	_tick_chains(delta)
	if _heavy_left > 0.0:
		_heavy_left = maxf(0.0, _heavy_left - delta)
		heavy_changed.emit(1.0 - _heavy_left / HEAVY_REST)
	var stick := _touch_move + Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	wish_direction = Vector3(stick.x, 0, stick.y).limit_length(1.0)

	if _wants(&"flare") and flare >= FLARE_MAX and state in [State.IDLE, State.AIR, State.ATTACK, State.BLOCK]:
		_use(&"flare")
		_start_flare()
		return
	match state:
		State.IDLE:
			_think_on_ground()
		State.AIR:
			if _wants(&"attack") or _wants(&"heavy"):
				_use(&"attack")
				_use(&"heavy")
				start_slam()
		State.ATTACK:
			_think_in_attack()
		State.BLOCK:
			if not _block_held:
				_enter(State.IDLE)
				rig.play(&"idle")
			elif wish_direction.length() > 0.6 and can_dodge() and state_time > 0.15:
				start_dodge(wish_direction)
			elif _wants_heavy():
				_begin_heavy()
			elif _wants(&"attack"):
				_begin_attack()


func _think_on_ground() -> void:
	if _wants(&"guard"):
		if wish_direction.length() > 0.25:
			if can_dodge():
				_use(&"guard")
				start_dodge(wish_direction)
		else:
			_use(&"guard")
			start_block()
	elif _block_held and wish_direction.length() < 0.15:
		start_block()
	elif _wants(&"jump"):
		_use(&"jump")
		start_jump()
	elif _wants_heavy():
		_begin_heavy()
	elif _wants(&"attack"):
		_begin_attack()


## Any attack can be cancelled into a dodge or jump once its blow has landed.
func _think_in_attack() -> void:
	if state_time < _attack_length * (FighterRig.STRIKE_TO + 0.05):
		return
	if _wants(&"guard") and can_dodge():
		_use(&"guard")
		start_dodge(wish_direction)
	elif _wants(&"jump"):
		_use(&"jump")
		start_jump()
	elif _wants_heavy() and not is_finisher():
		_begin_heavy()
	elif _wants(&"attack") and state_time > _attack_length * 0.78:
		_begin_attack()


func _begin_attack() -> void:
	_use(&"attack")
	var continuing := _combo_left > 0.0 or state == State.ATTACK
	var step := (combo_step + 1) % _moves.size() if continuing else 0
	_aim_assist()
	start_attack(step)
	_combo_left = _attack_length + COMBO_WINDOW


func _wants_heavy() -> bool:
	return _heavy_left <= 0.0 and _wants(&"heavy")


func _begin_heavy() -> void:
	_use(&"heavy")
	_heavy_left = HEAVY_REST
	heavy_changed.emit(0.0)
	_aim_assist()
	start_attack(last_step())
	_combo_left = 0.0


func _attack_finished() -> void:
	super()
	# The finisher always ends the string.
	_combo_left = 0.0 if is_finisher() else COMBO_WINDOW


## Turns towards the nearest sensible target, so thumbs do not have to be exact.
func _aim_assist() -> void:
	if wish_direction.length_squared() > 0.04:
		face(wish_direction)
	var best: Node3D = null
	var best_score := INF
	for enemy in arena.fighters_against(self):
		var distance := flat_distance_to(enemy.global_position)
		if distance > (CharacterData.SHOT_RANGE if data.shoots() else LOCK_ON_RANGE + attack_reach() * 0.5):
			continue
		var alignment := facing.dot(direction_to_flat(enemy.global_position))
		if alignment < 0.1 and distance > 2.4:
			continue
		var score := distance - alignment * 2.0
		if score < best_score:
			best_score = score
			best = enemy
	if best != null:
		face(direction_to_flat(best.global_position))


# --- Flare (the ultimate) ----------------------------------------------------

func gain_flare(amount: float) -> void:
	if state == State.FLARE or state == State.OUT:
		return
	var was_full := flare >= FLARE_MAX
	flare = clampf(flare + amount * _flare_multiplier, 0.0, FLARE_MAX)
	flare_changed.emit(flare, FLARE_MAX)
	if flare >= FLARE_MAX and not was_full:
		AudioManager.play(&"flare_ready")
		Vfx.ring(arena.world, global_position, rig.glow, 2.4)


func _start_flare() -> void:
	flare = 0.0
	flare_changed.emit(flare, FLARE_MAX)
	_enter(State.FLARE)
	velocity.y = 0.0
	_ultimate = UltimateMove.new()
	_ultimate.begin(self)
	_ultimate.finished.connect(_on_flare_finished)
	arena.world.add_child(_ultimate)
	arena.announce_flare(data)
	Game.vibrate(60)


func _on_flare_finished() -> void:
	_ultimate = null
	if state == State.FLARE:
		_enter(State.IDLE)
		rig.play(&"idle")
		invulnerable = 0.4


# --- Results of hits ---------------------------------------------------------

func _tick_chains(delta: float) -> void:
	_combo_left = maxf(0.0, _combo_left - delta)
	if _chain_left > 0.0:
		_chain_left -= delta
		if _chain_left <= 0.0:
			hit_chain = 0
			combo_changed.emit(0)


func _on_hit_landed(target: Node3D, _damage: float, heavy: bool) -> void:
	if not target is Fighter:
		return
	hit_chain += 1
	best_chain = maxi(best_chain, hit_chain)
	_chain_left = HIT_CHAIN_TIME
	combo_changed.emit(hit_chain)
	gain_flare(6.5 if heavy else 3.8)
	if heavy:
		# 35 to 60 milliseconds, longer for heavier weapons.
		Game.hitstop(HITSTOP[data.weapon_type()])
		Game.vibrate(18)
		arena.camera.kick(direction_to_flat(target.global_position), 0.20)
	else:
		arena.camera.kick(direction_to_flat(target.global_position), 0.045)


func _on_parry(info: HitInfo) -> void:
	super(info)
	gain_flare(12.0)
	invulnerable = 0.3
	Game.hitstop(0.09)
	Game.vibrate(30)


func receive_hit(info: HitInfo) -> bool:
	var landed := super(info)
	if landed:
		hit_chain = 0
		combo_changed.emit(0)
		AudioManager.play(&"hurt")
		arena.camera.kick(-direction_to_flat(info.origin), 0.30 if info.heavy else 0.18)
		Game.vibrate(40 if info.heavy else 22)
		gain_flare(4.0)
		if state != State.OUT:
			invulnerable = maxf(invulnerable, 0.45)
	return landed


func _go_out(info: HitInfo) -> void:
	if is_instance_valid(_ultimate):
		_ultimate.cancel()
	super(info)
