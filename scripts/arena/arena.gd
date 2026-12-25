class_name Arena
extends Node3D
## Runs one match: builds the ring, spawns fighters, tracks Glims and decides win or loss.

signal glims_collected(total: int)
signal announced(text: String, detail: String)
signal foes_changed(left: int)
signal champion_arrived(fighter: Fighter)
signal match_ended(result: Dictionary)

const RADIUS := 15.0
const MAX_GLIMS_ON_FLOOR := 70
const PROP_COUNT := 13

const PLAYER_SCENE := preload("res://scenes/fighters/player.tscn")
const ENEMY_SCENE := preload("res://scenes/fighters/enemy.tscn")

@onready var world: Node3D = $World
@onready var stage: Node3D = $Stage
@onready var camera: FollowCamera = $Camera
@onready var director: WaveDirector = $WaveDirector
@onready var hud: Hud = $Hud
@onready var environment: WorldEnvironment = $Environment
@onready var sun: DirectionalLight3D = $Sun

## How far from the middle anyone may go.
var radius: float = RADIUS
var chapter: ChapterData
var player: PlayerFighter
var enemies: Array[EnemyFighter] = []
var glims_earned: int = 0
var knockouts: int = 0
var over: bool = false

var _props: Array[BreakableProp] = []
var _glims: Array[Glim] = []
var _hazard_left: float = 0.0


func _ready() -> void:
	Backstage.leave()
	chapter = Roster.chapter(Game.chapter)
	ArenaBuilder.build(self)
	_fill_props(PROP_COUNT)
	_spawn_player()
	hud.setup(self)
	camera.target = player
	camera.snap_to_target()
	_hazard_left = chapter.hazard_interval + 4.0
	AudioManager.set_arena(true)
	AudioManager.set_mode(&"arena", int(player.data.element))
	var elements: Array[int] = [player.data.element, chapter.hazard, ElementLibrary.Element.BRASS]
	Vfx.prewarm(world, Vector3(0, 0.2, -3), elements)
	director.setup(self)
	director.start()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		hud.toggle_pause()
	elif what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready() and not over:
		hud.pause()


func _physics_process(delta: float) -> void:
	if over or chapter.hazard_interval <= 0.0 or not director.fighting:
		return
	_hazard_left -= delta
	if _hazard_left <= 0.0:
		_hazard_left = chapter.hazard_interval * randf_range(0.8, 1.25)
		_drop_hazard()


func _drop_hazard() -> void:
	var damage := 9.0 + chapter.number * 0.8
	for i in 3:
		var angle := randf() * TAU
		var spot := Vector3(sin(angle), 0, cos(angle)) * randf_range(1.0, RADIUS - 3.0)
		if i == 0:
			spot = player.global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		DangerZone.place_neutral(self, spot, 2.1, 1.15, damage, chapter.hazard)


# --- Spawning ----------------------------------------------------------------

func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate() as PlayerFighter
	player.setup(self, Save.selected_character(), Save.worn_suit(Save.selected))
	player.position = Vector3(0, 0.1, 3)
	world.add_child(player)
	player.knocked_out.connect(_on_player_out)


func spawn_enemy(id: StringName, health_scale: float, power_scale: float, at: Vector3 = Vector3.INF, rank: int = -1, affixes: Array = []) -> EnemyFighter:
	var data := Roster.character(id)
	if data == null:
		push_error("Unknown fighter '%s' in a wave." % id)
		return null
	var enemy := ENEMY_SCENE.instantiate() as EnemyFighter
	enemy.setup(self, data)
	enemy.cast_as(rank, affixes)
	enemy.speed_scale = director.speed_scale
	enemy.aggression = director.aggression
	enemy.health_scale = health_scale
	enemy.power_scale = power_scale
	enemy.position = at if at != Vector3.INF else _spawn_point()
	match enemy.rank:
		CharacterData.Role.RIVAL: enemy.glim_value = 14
		CharacterData.Role.BOSS: enemy.glim_value = 28
		_: enemy.glim_value = 6 if data.behaviour == CharacterData.Behaviour.BRUTE else 4
	world.add_child(enemy)
	enemies.append(enemy)
	enemy.knocked_out.connect(_on_enemy_out)
	enemy.face(player.global_position - enemy.global_position)
	if enemy.rank != CharacterData.Role.MINION:
		champion_arrived.emit(enemy)
		camera.focus = enemy
	if enemy.rank == CharacterData.Role.BOSS:
		AudioManager.play_music(&"boss_theme")
		AudioManager.play(&"boss_arrive")
		camera.shake(0.45)
		Vfx.shockwave(world, enemy.global_position, ElementLibrary.color(data.element), 5.0)
	foes_changed.emit(enemies.size() + director.waiting())
	return enemy


func summon_minions(caller: EnemyFighter, count: int) -> void:
	for i in count:
		var id := StringName(chapter.minions[0] if director.minion_pool.is_empty() else director.minion_pool[i % director.minion_pool.size()])
		var angle := TAU * i / count
		var at := caller.global_position + Vector3(sin(angle), 0, cos(angle)) * 2.6
		at.y = 0.1
		spawn_enemy(id, caller.health_scale * 0.7, caller.power_scale * 0.9, at)


func _spawn_point() -> Vector3:
	var best := Vector3.ZERO
	var best_distance := -1.0
	for attempt in 6:
		var angle := randf() * TAU
		var spot := Vector3(sin(angle), 0, cos(angle)) * randf_range(6.0, RADIUS - 2.5)
		spot.y = 0.1
		var distance := spot.distance_to(player.global_position)
		if distance > 5.0 and distance < 13.0:
			return spot
		if distance > best_distance:
			best_distance = distance
			best = spot
	return best


func _fill_props(count: int) -> void:
	for i in count:
		_place_prop()


func _place_prop() -> void:
	for attempt in 12:
		var angle := randf() * TAU
		var spot := Vector3(sin(angle), 0, cos(angle)) * randf_range(7.5, RADIUS - 1.4)
		var clear := player == null or spot.distance_to(player.global_position) > 3.0
		for prop in _props:
			if is_instance_valid(prop) and prop.position.distance_to(spot) < 2.0:
				clear = false
				break
		if clear:
			var prop := BreakableProp.new()
			prop.setup(self, chapter.props[randi() % chapter.props.size()])
			prop.position = spot
			prop.rotation.y = randf() * TAU
			world.add_child(prop)
			_props.append(prop)
			return


func prop_broken(prop: BreakableProp) -> void:
	_props.erase(prop)


## Fresh furniture between waves.
func restock_props() -> void:
	_fill_props(maxi(0, PROP_COUNT - _props.size()))


# --- Who can hit whom --------------------------------------------------------

func fighters_against(fighter: Fighter) -> Array[Fighter]:
	var found: Array[Fighter] = []
	if fighter == null or fighter.is_player:
		for enemy in enemies:
			if is_instance_valid(enemy) and not enemy.is_out():
				found.append(enemy)
	elif not player.is_out():
		found.append(player)
	return found


## Opponents plus breakable props.
func targets_for(fighter: Fighter) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for foe in fighters_against(fighter):
		found.append(foe)
	for prop in _props:
		if is_instance_valid(prop):
			found.append(prop)
	return found


## Only a couple of enemies may swing at once, so a crowd never becomes a blender.
func may_attack(candidate: EnemyFighter) -> bool:
	var busy := 0
	for enemy in enemies:
		if enemy != candidate and is_instance_valid(enemy) and enemy.plan in [EnemyFighter.Plan.ATTACK, EnemyFighter.Plan.PATTERN]:
			busy += 1
	var most := 2 if chapter.number < 6 else 3
	if Game.mode == Game.Mode.ENDLESS:
		most = 2 + roundi(director.aggression * 2.0)
	return busy < most


func _on_enemy_out(fighter: Fighter) -> void:
	var enemy := fighter as EnemyFighter
	enemies.erase(enemy)
	knockouts += 1
	drop_glims(enemy.global_position, enemy.glim_value)
	if enemy.rank != CharacterData.Role.MINION:
		drop_oil(enemy.global_position)
		Game.hitstop(0.16)
		camera.shake(0.7)
		Vfx.pillar(world, enemy.global_position, enemy.rig.glow, 1.4, 0.8)
	if camera.focus == enemy:
		camera.focus = _champion_left()
	if enemy.rank == CharacterData.Role.BOSS and not _boss_left():
		AudioManager.set_mode(&"arena", int(player.data.element))
	Vfx.burst(world, enemy.global_position + Vector3.UP, enemy.data.element, 26, 1.4)
	var tween := enemy.create_tween()
	tween.tween_interval(1.05)
	tween.tween_callback(enemy.queue_free)
	foes_changed.emit(enemies.size() + director.waiting())


func _champion_left() -> EnemyFighter:
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.rank != CharacterData.Role.MINION:
			return enemy
	return null


func _boss_left() -> bool:
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.rank == CharacterData.Role.BOSS:
			return true
	return false


func _exit_tree() -> void:
	AudioManager.set_arena(false)


# --- Glims -------------------------------------------------------------------

func drop_glims(at: Vector3, count: int) -> void:
	var value := 5 + chapter.number / 2
	for i in count:
		if _glims.size() >= MAX_GLIMS_ON_FLOOR:
			_bank(value)
			continue
		var glim := Glim.new()
		glim.arena = self
		glim.value = value
		if randf() < 0.06:
			glim.value = value * 4
		_drop(glim, at)


func drop_oil(at: Vector3) -> void:
	var flask := Glim.new()
	flask.arena = self
	flask.is_oil = true
	_drop(flask, at)


func _drop(glim: Glim, at: Vector3) -> void:
	world.add_child.call_deferred(glim)
	glim.position = at + Vector3.UP * 0.8
	_glims.append(glim)


func collect(glim: Glim) -> void:
	_glims.erase(glim)
	if glim.is_oil:
		player.heal(player.max_health * 0.14)
		AudioManager.play(&"heal")
		Vfx.burst(world, glim.global_position, ElementLibrary.Element.THORN, 12)
	else:
		_bank(glim.value)
		player.gain_flare(0.5)
		AudioManager.play(&"glim")
	glim.queue_free()


func _bank(value: int) -> void:
	glims_earned += maxi(1, roundi(value * player.glim_multiplier))
	glims_collected.emit(glims_earned)


## Everything on the floor flies to the player at once.
func sweep_glims() -> void:
	for glim in _glims:
		if is_instance_valid(glim):
			glim.rush = true


func _bank_everything_left() -> void:
	for glim in _glims:
		if is_instance_valid(glim) and not glim.is_oil:
			_bank(glim.value)
		if is_instance_valid(glim):
			glim.queue_free()
	_glims.clear()


# --- Messages and results ----------------------------------------------------

func announce(text: String, detail: String = "") -> void:
	announced.emit(text, detail)


func announce_flare(data: CharacterData) -> void:
	announced.emit(data.ultimate_name(), "")


func _on_player_out(_fighter: Fighter) -> void:
	AudioManager.play(&"lose")
	finish(false)


func finish(won: bool) -> void:
	if over:
		return
	over = true
	director.stop()
	_bank_everything_left()
	var bonus := 0
	var new_best := false
	var first_clear := false
	if Game.mode == Game.Mode.TOURNAMENT:
		if won:
			first_clear = Save.nights_cleared < chapter.number
			bonus = chapter.reward if first_clear else chapter.reward / 3
	else:
		bonus = director.wave * 12
	if won:
		player.rig.play(&"cheer")
		AudioManager.play(&"win")
	Save.add_glims(glims_earned + bonus)
	if won and Game.mode == Game.Mode.TOURNAMENT:
		Save.clear_night(chapter.number)
	elif Game.mode == Game.Mode.ENDLESS:
		new_best = Save.record_wave(director.wave)
	Save.save_game()
	var result := {
		"won": won, "glims": glims_earned, "bonus": bonus, "knockouts": knockouts,
		"best_chain": player.best_chain, "wave": director.wave, "new_best": new_best,
		"first_clear": first_clear, "chapter": chapter.number,
	}
	await get_tree().create_timer(1.6, false).timeout
	match_ended.emit(result)
