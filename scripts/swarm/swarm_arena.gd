class_name SwarmArena
extends Arena
## A run of the Abyssal Swarm. Keeps everything an Arena gives its fighters, so ultimates,
## champions and danger zones work as they always do, and adds the crowd, the shots, the shards
## and the drafts. The whole simulation is stepped from here, in a fixed order.

signal draft_wanted(offers: Array[Dictionary], from_chest: bool)

const SWARM_PLAYER := preload("res://scenes/fighters/swarm_player.tscn")
const HIGH_VIEW := Vector3(0, 13.6, 9.6)
const WIN_BONUS := 400

var crowd: SwarmCrowd
var shots: SwarmShots
var gems: SwarmGems
var fx: SwarmFx
var arsenal: SwarmArsenal
var damage_dealt: float = 0.0

## Seconds of peace before the Grimoire opens for the first time.
const FIRST_PAGE := 1.4

var _drafts: int = 0
var _first_draft: bool = true
var _chests: int = 0
var _heard: Dictionary = {}
var _targets: Array[Fighter] = []
var _targets_from: int = -1


func _ready() -> void:
	Backstage.leave()
	Game.mode = Game.Mode.SWARM
	radius = SwarmField.RADIUS
	chapter = Roster.chapter(Game.chapter)
	SwarmField.build(self)
	_spawn_player()
	fx = SwarmFx.new()
	world.add_child(fx)
	crowd = SwarmCrowd.new()
	world.add_child(crowd)
	crowd.setup(self)
	crowd.fallen.connect(_on_foe_fallen)
	shots = SwarmShots.new()
	world.add_child(shots)
	shots.setup(self)
	gems = SwarmGems.new()
	world.add_child(gems)
	gems.setup(self)
	arsenal = SwarmArsenal.new()
	world.add_child(arsenal)
	arsenal.setup(self)
	arsenal.levelled.connect(func(_level: int) -> void: _drafts += 1)
	hud.setup(self)
	camera.offset = HIGH_VIEW
	camera.leash = 0.97
	camera.target = player
	camera.snap_to_target()
	AudioManager.set_arena(true)
	AudioManager.play_music(&"abyssal_swarm")
	Vfx.prewarm(world, Vector3(0, 0.2, -3), [player.data.element, ElementLibrary.Element.BRASS] as Array[int])
	_warm_up()
	director.setup(self)
	director.start()


## Shows one of everything under the opening banner, so phones build the shaders now.
func _warm_up() -> void:
	for kind: SwarmModel.Kind in SwarmModel.Kind.values():
		crowd.spawn(kind, Vector3(-5 + kind * 2, 0, -9))
	for look: int in SwarmShots.Look.values():
		shots.launch(look, Vector3(look, 0.4, -8), Vector3.FORWARD, 2.0, 0.0, Color(0.3, 0.3, 0.4))
	for circle: int in SwarmFx.Circle.values():
		fx.circle(circle, Vector3(circle, 0, -8), 0.3, Color(1, 1, 1, 0.1), 0.2)
	fx.pillar(Vector3(0, 0, -8), 0.1, 0.5, Color(1, 1, 1, 0.1), 0.2)
	fx.bolt(Vector3(0, 0.2, -8), Vector3(0.5, 0.2, -8), Color(1, 1, 1, 0.1))
	fx.shatter(Vector3(0, 0.2, -8), Color("3a3050"), 2, 0.3)


func _spawn_player() -> void:
	player = SWARM_PLAYER.instantiate() as PlayerFighter
	player.setup(self, Save.selected_character(), Save.worn_suit(Save.selected))
	player.position = Vector3(0, 0.1, 0)
	world.add_child(player)
	player.knocked_out.connect(_on_player_out)


func director_of_swarm() -> SwarmDirector:
	return director as SwarmDirector


# --- One step ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	crowd.tick(delta)
	shots.tick(delta)
	gems.tick(delta)
	if not over:
		arsenal.tick(delta)
		_offer_drafts()


func _process(delta: float) -> void:
	fx.tick(delta)
	crowd.draw()
	shots.draw()
	gems.draw()


## Level-ups wait their turn: never in the middle of an ultimate, and one after the other.
func _offer_drafts() -> void:
	if player.is_out() or player.state == Fighter.State.FLARE or get_tree().paused:
		return
	if _first_draft:
		if director_of_swarm().time > FIRST_PAGE:
			_first_draft = false
			AudioManager.play(&"open")
			_open_draft(arsenal.first_offers(), false)
	elif _chests > 0:
		_chests -= 1
		AudioManager.play(&"open")
		_open_draft(arsenal.draw_offers(3, true), true)
	elif _drafts > 0:
		_drafts -= 1
		AudioManager.play(&"flare_ready")
		_open_draft(arsenal.draw_offers(3), false)


func _open_draft(offers: Array[Dictionary], from_chest: bool) -> void:
	draft_wanted.emit(offers, from_chest)
	# Once the cards have settled nothing on the screen moves.
	get_tree().create_timer(0.45, true).timeout.connect(director_of_swarm().prepare_guest)


func open_chest(chest: SwarmChest) -> void:
	_chests += 1
	fx.pillar(chest.global_position, 0.9, 6.0, Color("ffcf5a"), 0.7)
	fx.shatter(chest.global_position + Vector3.UP * 0.5, Color("ffcf5a"), 10, 1.8)
	chest.queue_free()
	add_purse(25)
	player.heal(player.max_health * 0.15)
	# A chest also calls in everything that is still lying on the field.
	gems.call_all()


func add_purse(value: int) -> void:
	_bank(value)


# --- Who can hit whom --------------------------------------------------------

## The list is made once per frame, however many blows ask for it.
func fighters_against(fighter: Fighter) -> Array[Fighter]:
	if fighter != null and not fighter.is_player:
		return super(fighter)
	var frame := Engine.get_physics_frames()
	if frame != _targets_from:
		_targets_from = frame
		_targets = []
		for enemy in enemies:
			if is_instance_valid(enemy) and not enemy.is_out():
				_targets.append(enemy)
		for foe in crowd.foes:
			if foe.active and foe.age > SwarmCrowd.RISE * 0.6:
				_targets.append(foe)
	return _targets


## Crowd and champions whose bodies reach into the circle.
func foes_near(at: Vector3, reach: float) -> Array[Fighter]:
	var found: Array[Fighter] = []
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.is_out() and enemy.flat_distance_to(at) < reach + enemy.body_radius():
			found.append(enemy)
	for foe in crowd.near(at, reach):
		found.append(foe)
	return found


func closest_foe(at: Vector3, reach: float, except: Array = []) -> Fighter:
	var best: Fighter = crowd.nearest(at, reach, except)
	var best_gap := INF if best == null else best.flat_distance_to(at)
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.is_out() or enemy in except:
			continue
		var gap := enemy.flat_distance_to(at) - enemy.body_radius()
		if gap < reach and gap < best_gap:
			best_gap = gap
			best = enemy
	return best


## Up to `amount` places where many foes stand together, not too far away.
func crowded_spots(amount: int) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var around := foes_near(player.global_position, 10.5)
	if around.is_empty():
		return spots
	for i in amount:
		var best := around[randi() % around.size()].global_position
		var best_count := crowd.near(best, 2.0).size()
		for attempt in 3:
			var other := around[randi() % around.size()].global_position
			var count := crowd.near(other, 2.0).size()
			if count > best_count and spots.all(func(s: Vector3) -> bool: return s.distance_to(other) > 1.8):
				best = other
				best_count = count
		spots.append(Vector3(best.x, 0, best.z))
	return spots


## A blow from a skill. Skills use the player's luck but none of the weapon's own strength.
func strike(target: Fighter, amount: float, knockback: Vector3, heavy: bool = false) -> void:
	var lucky := arsenal.roll_crit()
	if lucky:
		amount *= SwarmRelics.CRIT
	var foe := target as SwarmFoe
	if foe != null:
		if lucky and foe.max_health > 30.0:
			fx.number(foe.position + Vector3.UP * 1.3 * foe.size, str(roundi(amount)), Color("ffe07a"), true)
		crowd.hurt(foe, amount, knockback, heavy)
		return
	var info := HitInfo.create(amount, knockback * 0.2, player, player.data.element)
	info.sound = &"hit_magic"
	if target.receive_hit(info):
		damage_dealt += amount


func strike_circle(at: Vector3, reach: float, amount: float, knock: float, heavy: bool = false) -> int:
	var struck := foes_near(at, reach)
	for foe in struck:
		var away := foe.global_position - at
		away.y = 0.0
		strike(foe, amount, away.normalized() * knock, heavy)
	return struck.size()


# --- What happens when they fall ---------------------------------------------

func _on_foe_fallen(foe: SwarmFoe) -> void:
	knockouts += 1
	var spec := SwarmCrowd.KINDS[foe.kind]
	var at := foe.position
	fx.shatter(at + Vector3.UP * 0.6 * foe.size, spec["color"], 14 if foe.elite else 4, 2.4 if foe.elite else 1.4, foe.push * 0.06)
	gems.drop(at, foe.worth)
	player.gain_flare(0.25)
	sound(&"break")
	if foe.elite:
		fx.circle(SwarmFx.Circle.WAVE, at, 3.4, Color("ffcf5a"), 0.5)
		var chest := SwarmChest.new()
		chest.arena = self
		chest.position = at
		world.add_child.call_deferred(chest)
		add_purse(15)
		camera.shake(0.25)
	elif knockouts % 15 == 0:
		add_purse(3 + director.wave / 2)


## A champion leaves a chest and a heap of shards, as well as the usual Glims.
func _on_enemy_out(fighter: Fighter) -> void:
	super(fighter)
	var chest := SwarmChest.new()
	chest.arena = self
	chest.position = Vector3(fighter.global_position.x, 0, fighter.global_position.z).limit_length(radius - 2.0)
	world.add_child.call_deferred(chest)
	for i in 8:
		gems.drop(fighter.global_position + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5)), 8)


func summon_minions(caller: EnemyFighter, count: int) -> void:
	for i in count * 3:
		var turn := TAU * i / (count * 3)
		crowd.spawn(SwarmModel.Kind.INKLING, caller.global_position + Vector3(sin(turn), 0, cos(turn)) * 2.6)


func may_attack(_candidate: EnemyFighter) -> bool:
	return true


## The same sound at most every 70 ms, or a hundred blows would drown the music.
func sound(what: StringName) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_heard.get(what, -1000)) < 70:
		return
	_heard[what] = now
	AudioManager.play(what, 0.7)


# --- The end -----------------------------------------------------------------

func finish(won: bool) -> void:
	if over:
		return
	over = true
	director.stop()
	crowd.disperse()
	_bank_everything_left()
	var time := director_of_swarm().time
	var bonus := director.wave * 15 + knockouts / 5 + (WIN_BONUS if won else 0)
	if won:
		player.invulnerable = 99.0
		player.rig.play(&"cheer")
		AudioManager.play(&"win")
	Save.add_glims(glims_earned + bonus)
	var new_best := Save.record_swarm(int(time), won)
	Save.save_game()
	var result := {
		"won": won, "glims": glims_earned, "bonus": bonus, "knockouts": knockouts,
		"best_chain": player.best_chain, "wave": director.wave, "new_best": new_best,
		"first_clear": false, "chapter": chapter.number, "time": int(time), "level": arsenal.level,
	}
	await get_tree().create_timer(1.6, false).timeout
	match_ended.emit(result)
