class_name SwarmArsenal
extends Node3D
## What the player has gathered during this run, and the skills that fight on their own. Each
## skill has its own clock; the relics change what all of them do.

signal learned(experience: int, needed: int, level: int)
signal levelled(level: int)
signal changed

## Seconds between two cuts of the same blade ring on the same foe.
const BLADE_REST := 0.45
const TOTEM_LIFE := 6.0
const MOST_TOTEMS := 3
const EMBER_TIME := 2.4

var arena: SwarmArena
## id -> level. Order is the order they were found in.
var skills: Dictionary = {&"art": 1}
var relics: Dictionary = {}
var awakened: Dictionary = {}
var level: int = 1
var experience: int = 0

var _rest: Dictionary = {}
var _might: float = 1.0
var _base_health: float = 100.0
var _regen: float = 0.0
var _spin: float = 0.0
var _blades: MultiMeshInstance3D
var _totems: Array[Dictionary] = []
## Falling stars and burning ground: {"at", "left", "radius", "damage"}.
var _falling: Array[Dictionary] = []
var _embers: Array[Dictionary] = []


func setup(p_arena: SwarmArena) -> void:
	arena = p_arena
	var player := arena.player
	_base_health = player.max_health
	# A well-trained fighter also throws better cards, but not in full proportion.
	_might = pow(player.power / 11.0, 0.65)
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.mesh = _blade_mesh()
	copies.instance_count = 24
	copies.visible_instance_count = 0
	_blades = MultiMeshInstance3D.new()
	_blades.multimesh = copies
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/swarm/gleam.gdshader")
	_blades.material_override = paint
	_blades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blades.custom_aabb = AABB(Vector3(-60, -4, -60), Vector3(120, 12, 120))
	add_child(_blades)
	for i in MOST_TOTEMS:
		_totems.append({"model": _totem_model(), "left": 0.0, "zap": 0.0})


# --- Experience --------------------------------------------------------------

static func needed_for(at_level: int) -> int:
	return roundi(5.0 + at_level * 5.0 + at_level * at_level * 0.55)


func learn(amount: int) -> void:
	experience += amount
	while experience >= needed_for(level):
		experience -= needed_for(level)
		level += 1
		levelled.emit(level)
	learned.emit(experience, needed_for(level), level)


# --- What the relics add up to -----------------------------------------------

func relic(id: StringName) -> float:
	return float(relics.get(id, 0)) * float(SwarmRelics.RELICS[id]["each"])


func reach() -> float:
	return 1.0 + relic(&"lens")


func magnet() -> float:
	return 2.6 * (1.0 + relic(&"lodestone"))


func attack_speed() -> float:
	return 1.0 + relic(&"escapement")


func swiftness() -> float:
	return 1.0 + relic(&"boots")


## Doubles a blow now and then.
func roll_crit() -> bool:
	return randf() < 0.04 + relic(&"eye")


func total(id: StringName, key: String) -> float:
	var sum := 0.0
	var steps: Array = SwarmRelics.SKILLS[id]["steps"]
	for i in mini(int(skills.get(id, 0)), steps.size()):
		sum += float((steps[i] as Dictionary).get(key, 0.0))
	return sum


func damage(id: StringName) -> float:
	return float(SwarmRelics.SKILLS[id]["damage"]) * (1.0 + total(id, "damage")) * _might * (1.5 if awakened.has(id) else 1.0)


func area(id: StringName) -> float:
	return float(SwarmRelics.SKILLS[id].get("area", 1.0)) * (1.0 + total(id, "area")) * reach()


func count(id: StringName) -> int:
	return int(SwarmRelics.SKILLS[id].get("count", 0)) + int(total(id, "count"))


func rest(id: StringName) -> float:
	return float(SwarmRelics.SKILLS[id]["rest"]) * (1.0 - total(id, "rest")) * (1.0 - relic(&"watch"))


# --- Drafts ------------------------------------------------------------------

func can_awaken(id: StringName) -> bool:
	return not awakened.has(id) and int(skills.get(id, 0)) >= SwarmRelics.SKILL_LEVELS and relics.has(SwarmRelics.SKILLS[id]["pair"])


## What the Grimoire opens with: three skills to begin the night with.
func first_offers() -> Array[Dictionary]:
	var ids := SwarmRelics.SKILLS.keys().filter(func(id: StringName) -> bool: return id != &"art")
	ids.shuffle()
	var offers: Array[Dictionary] = []
	for id: StringName in ids.slice(0, 3):
		offers.append({"kind": &"skill", "id": id, "level": 1})
	return offers


## Up to `amount` different choices: {"kind": skill|relic|awaken|gift, "id", "level"}.
## A chest only holds more of what the player already carries.
func draw_offers(amount: int, from_chest: bool = false) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	for id: StringName in skills:
		if can_awaken(id):
			offers.append({"kind": &"awaken", "id": id, "level": 0})
	var pool: Array[Dictionary] = []
	for id: StringName in SwarmRelics.SKILLS:
		var have := int(skills.get(id, 0))
		if have >= SwarmRelics.SKILL_LEVELS or (have == 0 and (from_chest or skills.size() > SwarmRelics.MAX_SKILLS)):
			continue
		pool.append({"kind": &"skill", "id": id, "level": have + 1, "weight": 1.3 if have > 0 else 1.0})
	for id: StringName in SwarmRelics.RELICS:
		var have := int(relics.get(id, 0))
		if have >= SwarmRelics.RELIC_LEVELS or (have == 0 and (from_chest or relics.size() >= SwarmRelics.MAX_RELICS)):
			continue
		# What would awaken a skill turns up a little more often.
		var wanted := false
		for skill: StringName in skills:
			wanted = wanted or (SwarmRelics.SKILLS[skill]["pair"] == id and have == 0)
		pool.append({"kind": &"relic", "id": id, "level": have + 1, "weight": 1.35 if wanted else 0.85})
	while offers.size() < amount and not pool.is_empty():
		offers.append(_pick(pool))
	for id: StringName in SwarmRelics.GIFTS:
		if offers.size() < amount:
			offers.append({"kind": &"gift", "id": id, "level": 0})
	return offers.slice(0, amount)


static func _pick(pool: Array[Dictionary]) -> Dictionary:
	var whole := 0.0
	for offer in pool:
		whole += float(offer["weight"])
	var mark := randf() * whole
	for i in pool.size():
		mark -= float(pool[i]["weight"])
		if mark <= 0.0 or i == pool.size() - 1:
			var found := pool[i]
			pool.remove_at(i)
			return found
	return {}


func take(offer: Dictionary) -> void:
	var id: StringName = offer["id"]
	match offer["kind"]:
		&"skill":
			skills[id] = int(skills.get(id, 0)) + 1
			_rest[id] = minf(float(_rest.get(id, 0.0)), 0.4)
		&"relic":
			relics[id] = int(relics.get(id, 0)) + 1
			_apply_relics()
		&"awaken":
			awakened[id] = true
			_rest[id] = 0.2
			var player := arena.player
			arena.fx.circle(SwarmFx.Circle.WAVE, player.global_position, 7.0, SwarmRelics.color(id), 0.7)
			arena.fx.pillar(player.global_position, 1.3, 7.0, SwarmRelics.color(id), 0.8)
			arena.camera.shake(0.4)
		&"gift":
			if id == &"feast":
				arena.player.heal(arena.player.max_health * 0.34)
			else:
				arena.add_purse(60)
	changed.emit()


func _apply_relics() -> void:
	var player := arena.player
	var health := _base_health * (1.0 + relic(&"rose"))
	if health > player.max_health:
		var more := health - player.max_health
		player.max_health = health
		player.heal(more)
	_regen = 0.55 * float(relics.get(&"rose", 0)) * _base_health / 100.0


# --- Fighting ----------------------------------------------------------------

func tick(delta: float) -> void:
	var player := arena.player
	if player.is_out():
		_blades.multimesh.visible_instance_count = 0
		return
	if _regen > 0.0 and player.health < player.max_health:
		player.heal(_regen * delta)
	for id: StringName in skills:
		if id == &"art" or id == &"blades":
			continue
		_rest[id] = float(_rest.get(id, 0.0)) - delta
		if float(_rest[id]) > 0.0:
			continue
		if _use(id):
			_rest[id] = rest(id)
		else:
			# Nobody to aim at yet.
			_rest[id] = 0.2
	if skills.has(&"blades"):
		_tick_blades(delta)
	_tick_totems(delta)
	_tick_stars(delta)


func _use(id: StringName) -> bool:
	match id:
		&"totem": return _plant_totem()
		&"frost": return _frost()
		&"cards": return _cards()
		&"meteor": return _meteor()
		&"bullets": return _bullets()
	return false


# --- Orbiting Mirror Blades

func _tick_blades(delta: float) -> void:
	_spin += delta * 3.3
	var center := arena.player.global_position + Vector3.UP * 0.75
	var rings: Array[Vector3] = [Vector3(2.15 * area(&"blades"), 1.0, count(&"blades"))]
	if awakened.has(&"blades"):
		rings.append(Vector3(3.9 * area(&"blades"), -0.75, count(&"blades") + 3))
	var copies := _blades.multimesh
	var shown := 0
	var hurt := damage(&"blades")
	for ring in rings:
		var many := int(ring.z)
		for i in many:
			if shown >= copies.instance_count:
				break
			var turn := _spin * ring.y + TAU * i / many
			var out := Vector3(sin(turn), 0, cos(turn))
			var at := center + out * ring.x
			var along := Vector3(out.z, 0, -out.x) * signf(ring.y)
			copies.set_instance_transform(shown, Transform3D(Basis(out * 1.1, Vector3.UP * 1.1, -along * 1.1), at))
			copies.set_instance_color(shown, SwarmRelics.color(&"blades"))
			shown += 1
			for foe in arena.crowd.near(at, 0.55):
				if foe.blade_ready > arena.fx.now:
					continue
				foe.blade_ready = arena.fx.now + BLADE_REST
				arena.strike(foe, hurt, out * 2.5)
				arena.fx.shatter(foe.position + Vector3.UP * 0.8, SwarmRelics.color(&"blades"), 1, 0.7)
			for boss in arena.enemies:
				if not boss.is_out() and boss.flat_distance_to(at) < 0.55 + boss.body_radius() and float(boss.get_meta(&"blade_ready", 0.0)) <= arena.fx.now:
					boss.set_meta(&"blade_ready", arena.fx.now + BLADE_REST)
					arena.strike(boss, hurt, Vector3.ZERO)
	copies.visible_instance_count = shown


static func _blade_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A long splinter of mirror, point first (-Z), with a ridge along the middle.
	var tip := Vector3(0, 0, -0.62)
	var tail := Vector3(0, 0, 0.34)
	for side: float in [-1.0, 1.0]:
		var edge := Vector3(0.17 * side, 0, 0.02)
		for lift: float in [-1.0, 1.0]:
			var ridge := Vector3(0, 0.055 * lift, 0.06)
			var turned := side * lift > 0.0
			for corner: Vector3 in ([tip, ridge, edge, edge, ridge, tail] if turned else [tip, edge, ridge, edge, tail, ridge]):
				tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()


# --- Chain Lightning Totem

func _totem_model() -> Node3D:
	var root := MeshKit.pivot(self, "Totem")
	var stone := MeshKit.lacquer(Color("3b3460"), 0.1, 0.6)
	var brass := MeshKit.lacquer(Color("c79a52"), 0.7, 0.3)
	var lit := MeshKit.paper(Color("e9d8ff"), SwarmRelics.color(&"totem"), 2.2)
	MeshKit.add(root, MeshKit.prism(0.34, 0.46, 0.24, 6), brass, Vector3(0, 0.12, 0))
	MeshKit.add(root, MeshKit.prism(0.20, 0.32, 1.10, 6), stone, Vector3(0, 0.78, 0))
	MeshKit.add(root, MeshKit.prism(0.30, 0.24, 0.12, 6), brass, Vector3(0, 1.36, 0))
	MeshKit.add(root, MeshKit.prism(0.0, 0.17, 0.34, 4), lit, Vector3(0, 1.86, 0))
	MeshKit.add(root, MeshKit.prism(0.17, 0.0, 0.26, 4), lit, Vector3(0, 1.56, 0))
	for i in 3:
		var turn := TAU * i / 3.0
		MeshKit.add(root, MeshKit.prism(0.0, 0.07, 0.62, 4), brass, Vector3(sin(turn) * 0.27, 1.66, cos(turn) * 0.27), Vector3(cos(turn) * 16, 0, -sin(turn) * 16))
	MeshKit.halo(root, Color(SwarmRelics.color(&"totem"), 0.6), 1.7, Vector3(0, 1.7, 0))
	root.visible = false
	return root


func _plant_totem() -> bool:
	var allowed := MOST_TOTEMS if awakened.has(&"totem") else 1
	var oldest := _totems[0]
	for i in allowed:
		if float(_totems[i]["left"]) < float(oldest["left"]):
			oldest = _totems[i]
	var at := arena.player.global_position + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6))
	at.y = 0.0
	oldest["left"] = TOTEM_LIFE + (5.0 if awakened.has(&"totem") else 0.0)
	oldest["zap"] = 0.25
	var model: Node3D = oldest["model"]
	model.position = at.limit_length(arena.radius - 1.0)
	model.visible = true
	model.scale = Vector3.ONE * 0.01
	create_tween().tween_property(model, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	arena.fx.circle(SwarmFx.Circle.WAVE, at, 1.8, SwarmRelics.color(&"totem"), 0.4)
	arena.sound(&"launch")
	return true


func _tick_totems(delta: float) -> void:
	for totem in _totems:
		if float(totem["left"]) <= 0.0:
			continue
		totem["left"] = float(totem["left"]) - delta
		var model: Node3D = totem["model"]
		if float(totem["left"]) <= 0.0:
			model.visible = false
			arena.fx.shatter(model.position + Vector3.UP, Color("8a7ac0"), 8)
			continue
		totem["zap"] = float(totem["zap"]) - delta
		if float(totem["zap"]) <= 0.0:
			totem["zap"] = 0.45 if awakened.has(&"totem") else 0.80
			_zap(model.position + Vector3.UP * 1.75)


func _zap(from: Vector3) -> void:
	var struck: Array[Fighter] = []
	var here := from
	var leaps := count(&"totem") + (4 if awakened.has(&"totem") else 0)
	for i in leaps:
		var next := arena.closest_foe(here, (7.0 if i == 0 else 4.2) * reach(), struck)
		if next == null:
			break
		struck.append(next)
		var there := next.global_position + Vector3.UP * 0.8
		arena.fx.bolt(here, there, SwarmRelics.color(&"totem"), 0.42)
		arena.strike(next, damage(&"totem"), Vector3.ZERO, true)
		here = there
	if not struck.is_empty():
		arena.sound(&"thunder")


# --- Frost Nova Pulse

func _frost() -> bool:
	var at := arena.player.global_position
	var cold := awakened.has(&"frost")
	var wide := area(&"frost") * (1.6 if cold else 1.0)
	if arena.closest_foe(at, wide) == null:
		return false
	arena.fx.circle(SwarmFx.Circle.FROST, at, wide * 1.05, SwarmRelics.color(&"frost"), 0.9)
	arena.fx.circle(SwarmFx.Circle.WAVE, at, wide * 1.1, Color.WHITE, 0.4)
	for foe in arena.crowd.near(at, wide):
		foe.slow_left = maxf(foe.slow_left, 2.6)
		if cold:
			foe.stun_left = maxf(foe.stun_left, 1.3 / foe.mass)
	arena.strike_circle(at, wide, damage(&"frost"), 4.0)
	arena.sound(&"cast_heavy")
	return true


# --- Seeking Arcane Cards

func _cards() -> bool:
	var player := arena.player
	var first := arena.closest_foe(player.global_position, 11.0)
	if first == null:
		return false
	var many := count(&"cards") + (3 if awakened.has(&"cards") else 0)
	var toward := player.direction_to_flat(first.global_position)
	for i in many:
		var spread := deg_to_rad((i - (many - 1) * 0.5) * 24.0)
		var card := arena.shots.launch(SwarmShots.Look.CARD, player.global_position + Vector3.UP * 0.9, toward.rotated(Vector3.UP, spread), 13.0, damage(&"cards"), SwarmRelics.color(&"cards"))
		if card == null:
			break
		card.homing = 7.0
		card.life = 1.5
		card.radius = 0.4
		if awakened.has(&"cards"):
			card.burst = 1.5 * reach()
	arena.sound(&"card")
	return true


# --- Meteor Flame Pillar

func _meteor() -> bool:
	var stars := 5 if awakened.has(&"meteor") else count(&"meteor")
	var marks := arena.crowded_spots(stars)
	if marks.is_empty():
		return false
	var wide := area(&"meteor")
	for i in marks.size():
		var wait := 0.55 + i * 0.13
		_falling.append({"at": marks[i], "left": wait, "radius": wide, "damage": damage(&"meteor")})
		arena.fx.circle(SwarmFx.Circle.WARNING, marks[i], wide, SwarmRelics.color(&"meteor"), wait)
	return true


func _tick_stars(delta: float) -> void:
	for i in range(_falling.size() - 1, -1, -1):
		var star := _falling[i]
		star["left"] = float(star["left"]) - delta
		if float(star["left"]) > 0.0:
			continue
		_falling.remove_at(i)
		var at: Vector3 = star["at"]
		var wide: float = star["radius"]
		var tint := SwarmRelics.color(&"meteor")
		arena.fx.pillar(at, wide * 0.55, 9.0, tint, 0.55)
		arena.fx.circle(SwarmFx.Circle.WAVE, at, wide * 1.25, tint, 0.45)
		arena.fx.circle(SwarmFx.Circle.EMBERS, at, wide * 0.95, Color("ff6a2a"), EMBER_TIME)
		arena.fx.shatter(at + Vector3.UP * 0.3, Color("6a4a42"), 6, 2.0)
		arena.strike_circle(at, wide, star["damage"], 6.0, true)
		arena.camera.kick(Vector3.DOWN, 0.10)
		arena.sound(&"slam")
		_embers.append({"at": at, "left": EMBER_TIME, "beat": 0.4, "radius": wide * 0.9, "damage": float(star["damage"]) * 0.13})
	for i in range(_embers.size() - 1, -1, -1):
		var patch := _embers[i]
		patch["left"] = float(patch["left"]) - delta
		patch["beat"] = float(patch["beat"]) - delta
		if float(patch["beat"]) <= 0.0:
			patch["beat"] = 0.4
			arena.strike_circle(patch["at"], patch["radius"], patch["damage"], 0.0)
		if float(patch["left"]) <= 0.0:
			_embers.remove_at(i)


# --- Ricochet Silver Bullets

func _bullets() -> bool:
	var player := arena.player
	var many := count(&"bullets") + (1 if awakened.has(&"bullets") else 0)
	var aimed: Array[Fighter] = []
	for i in many:
		var foe := arena.closest_foe(player.global_position, 12.0, aimed)
		if foe == null:
			break
		aimed.append(foe)
		var bullet := arena.shots.launch(SwarmShots.Look.NEEDLE, player.global_position + Vector3.UP * 0.9, player.direction_to_flat(foe.global_position), 24.0, damage(&"bullets"), SwarmRelics.color(&"bullets"))
		if bullet == null:
			break
		bullet.life = 0.8
		bullet.size = 1.3
		bullet.knock = 3.0
		bullet.bounces = int(SwarmRelics.SKILLS[&"bullets"]["bounces"]) + int(total(&"bullets", "bounces")) + (7 if awakened.has(&"bullets") else 0)
	if aimed.is_empty():
		return false
	arena.sound(&"shot")
	return true
