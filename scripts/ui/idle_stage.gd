class_name IdleStage
extends SubViewportContainer
## The Idle Realm's battle ring, rendered for real: a lit 3D arena with five fighters on each side,
## two in front and three behind. Fighters lean out of their slots when they act, casters throw
## glowing elemental shots across the ring, hits flash and throw numbers, and an Ultimate dims the
## world for a heartbeat while its burst goes off.
##
## Everything heavy is shared: the arena meshes are built once in this node, and every fighter's
## body, hair and face come from AnimeBody's static cache, so two copies of the same fighter cost
## one mesh between them. The viewport stops rendering the moment the screen is put away.

const ROWS := {
	0: {"front": [Vector3(-2.05, 0, 0.95), Vector3(-2.05, 0, -0.95)],
		"back": [Vector3(-3.75, 0, 1.85), Vector3(-3.75, 0, 0.0), Vector3(-3.75, 0, -1.85)]},
	1: {"front": [Vector3(2.05, 0, -0.95), Vector3(2.05, 0, 0.95)],
		"back": [Vector3(3.75, 0, -1.85), Vector3(3.75, 0, 0.0), Vector3(3.75, 0, 1.85)]},
}
const FACE_ANGLE := 1.07
const STONE := Color("2c2740")
const LIGHT := Color("f0a850")
const COLD := Color("8fb4ff")
const CHEST := 1.02

## "side:slot" -> what the stage knows about that fighter.
var units: Dictionary = {}
var view: SubViewport
var camera: Camera3D
var world: Node3D
var running: bool = true

var _shake: float = 0.0
var _shot_time: float = 0.0
var _high: bool = false
## Bursts allowed in this frame: at 3x speed a whole round can land at once.
var _budget: int = 6


func _ready() -> void:
	stretch = true
	stretch_shrink = 1
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


# --- Building ------------------------------------------------------------------

## Fills the ring from a prepared IdleBattle. Safe to call once.
func build(battle: IdleBattle) -> void:
	_high = Game.is_high_quality()
	view = SubViewport.new()
	view.name = "Ring"
	view.own_world_3d = true
	view.handle_input_locally = false
	view.audio_listener_enable_3d = false
	view.msaa_3d = Viewport.MSAA_2X if _high else Viewport.MSAA_DISABLED
	view.size = Vector2i(960, 540)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)

	world = Node3D.new()
	world.name = "Arena"
	view.add_child(world)
	var sky := WorldEnvironment.new()
	sky.environment = Ruins.environment(Color("0a0c1a"), Color("33284a"), LIGHT, 15.0, 60.0)
	world.add_child(sky)

	camera = Camera3D.new()
	camera.fov = 44.0
	camera.far = 90.0
	world.add_child(camera)
	camera.position = Vector3(0, 4.1, 8.6)
	camera.look_at(Vector3(0, 1.05, 0))
	camera.make_current()
	_lights()
	_ground()
	for unit: Dictionary in battle.allies + battle.foes:
		_add_fighter(unit)


func _exit_tree() -> void:
	units.clear()
	world = null
	camera = null
	view = null


## Stops or restarts the renderer: the phone pays nothing while the ring is off screen.
func pause() -> void:
	running = false
	if view != null:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func resume() -> void:
	running = true
	if view != null:
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _lights() -> void:
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe6c4")
	key.light_energy = 1.15
	key.light_specular = 0.3
	key.rotation_degrees = Vector3(-46, 38, 0)
	key.shadow_enabled = _high
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 18.0
	world.add_child(key)
	for side: int in [0, 1]:
		var lamp := OmniLight3D.new()
		lamp.light_color = LIGHT if side == 0 else COLD
		lamp.light_energy = 3.2
		lamp.omni_range = 9.0
		lamp.position = Vector3(-4.2 if side == 0 else 4.2, 2.6, 3.4)
		world.add_child(lamp)
	var back := OmniLight3D.new()
	back.light_color = Color("b06bff")
	back.light_energy = 2.4
	back.omni_range = 11.0
	back.position = Vector3(0, 3.4, -5.0)
	world.add_child(back)


func _ground() -> void:
	Ruins.place(world, Ruins.disc(9.0, 44), Ruins.floor_material(STONE, LIGHT, 9.0), Vector3(0, -0.02, 0))
	var stone := Ruins.stone_material(LIGHT, COLD)
	Ruins.place(world, MeshKit.prism(5.4, 5.9, 0.18, 32), stone, Vector3(0, -0.10, 0), Vector3.ZERO, true)
	Ruins.place(world, MeshKit.ring(5.55, 0.03, 56), MeshKit.light(Color(LIGHT * 1.6, 1.0)), Vector3(0, 0.01, 0))
	# A line down the middle of the ring, so the two sides read as sides.
	Ruins.place(world, MeshKit.ring(5.1, 0.012, 56), MeshKit.light(Color(1.4, 1.5, 2.0, 1.0)), Vector3(0, 0.006, 0))
	# A pool of each side's colour under their feet.
	for side: int in [0, 1]:
		var tone := LIGHT if side == 0 else COLD
		var pool := MeshKit.ring(2.5, 0.02, 40)
		Ruins.place(world, pool, MeshKit.light(Color(tone * 0.9, 0.55)), Vector3(-2.9 if side == 0 else 2.9, 0.015, 0))
	# Standing stones behind the ring, to give the depth something to read against.
	for spot: Array in [[-6.4, 2.2, 4.2, 0.9], [6.4, 2.6, 4.6, 1.0], [-2.2, 3.0, -6.0, 1.2], [2.6, 2.4, -6.4, 1.1], [0.0, 3.4, -7.4, 1.4]]:
		Ruins.place(world, Ruins.monolith(int(spot[0] * 9.0), spot[3], spot[3] * 0.22), MeshKit.light(Color(COLD * 0.6, 0.5)),
			Vector3(spot[0], spot[1], spot[2]), Vector3(0, spot[0] * 12.0, 0))
	Ruins.embers(world, LIGHT, Vector3(13, 5, 10), 60 if _high else 26, Vector3(0, 1.4, 0))
	MeshKit.halo(world, Color(LIGHT, 0.16), 6.2, Vector3(0, 1.1, -3.4))


func _add_fighter(unit: Dictionary) -> void:
	var key := "%d:%d" % [int(unit["side"]), int(unit["slot"])]
	var character := Roster.character(StringName(unit["id"]))
	if character == null:
		return
	var holder := Node3D.new()
	holder.name = "Fighter_" + key.replace(":", "_")
	holder.position = _home(unit)
	holder.set_meta("home", holder.position)
	holder.rotation.y = FACE_ANGLE if int(unit["side"]) == 0 else -FACE_ANGLE
	world.add_child(holder)
	var rig := FighterRig.new()
	holder.add_child(rig)
	rig.build(character, Save.worn_suit(String(unit["id"])))
	rig.play(&"cheer", 1.6)
	# A soft ring of the fighter's own element, so the two teams are told apart at a glance.
	var tone := ElementLibrary.color(character.element)
	Ruins.place(world, MeshKit.ring(0.46, 0.02, 24), MeshKit.light(Color(tone * 1.2, 0.75)), holder.position + Vector3(0, 0.02, 0))
	units[key] = {
		"unit": unit,
		"character": character,
		"holder": holder,
		"rig": rig,
		"home": holder.position,
		"element": int(character.element),
		"tone": tone,
		"down": false,
	}


## Where a fighter stands, from its side and whether it is in the front row.
static func _home(unit: Dictionary) -> Vector3:
	var rows: Dictionary = ROWS[int(unit["side"])]
	var front := bool(unit["front"])
	var slots: Array = rows["front"] if front else rows["back"]
	var index := int(unit["slot"])
	if not front:
		index = int(unit["slot"]) - slots.size()
	return slots[clampi(index, 0, slots.size() - 1)]


# --- Where a fighter is on screen ----------------------------------------------

func has_unit(side: int, slot: int) -> bool:
	return units.has("%d:%d" % [side, slot])


func chest_of(side: int, slot: int) -> Vector3:
	var info: Dictionary = units.get("%d:%d" % [side, slot], {})
	if info.is_empty():
		return Vector3.ZERO
	var holder: Node3D = info["holder"]
	var character: CharacterData = info["character"]
	return holder.position + Vector3(0, CHEST * character.scale, 0)


## The point above a fighter's head, in this container's pixels, for the health bars.
func screen_above(side: int, slot: int) -> Vector2:
	var info: Dictionary = units.get("%d:%d" % [side, slot], {})
	if info.is_empty() or camera == null or view == null:
		return Vector2(-99, -99)
	var character: CharacterData = info["character"]
	var holder: Node3D = info["holder"]
	var at := holder.position + Vector3(0, 2.02 * character.scale, 0)
	var point := camera.unproject_position(at)
	var scale := size / Vector2(maxf(1.0, float(view.size.x)), maxf(1.0, float(view.size.y)))
	return point * scale


func visible_on_screen(side: int, slot: int) -> bool:
	var info: Dictionary = units.get("%d:%d" % [side, slot], {})
	return not info.is_empty() and not bool(info["down"])


# --- What the battle does to the ring ------------------------------------------

## A swing: the attacker dashes a step towards its target and the target takes the hit.
func strike(from_side: int, from_slot: int, to_side: int, to_slot: int, amount: int, ranged: bool) -> void:
	var actor: Dictionary = units.get("%d:%d" % [from_side, from_slot], {})
	var victim: Dictionary = units.get("%d:%d" % [to_side, to_slot], {})
	if actor.is_empty():
		return
	var rig: FighterRig = actor["rig"]
	rig.play_attack(randi() % 3, 0.34)
	var holder: Node3D = actor["holder"]
	if ranged:
		rig.play(&"cast", 0.3)
		_shoot(actor, victim)
	else:
		var toward: Vector3 = (victim["holder"].position if not victim.is_empty() else holder.position) - holder.position
		_dash(holder, holder.position + toward.normalized() * 0.62, 0.11)
	if not victim.is_empty():
		_hit(victim, amount, actor.get("tone", Color.WHITE))


func _hit(victim: Dictionary, amount: int, tone: Color) -> void:
	var rig: FighterRig = victim["rig"]
	rig.flash()
	var holder: Node3D = victim["holder"]
	var at: Vector3 = holder.position + Vector3(0, CHEST * 1.25, 0)
	if _budget > 0:
		_budget -= 1
		Vfx.burst(world, at, int(victim["element"]), 10 if _high else 5, 0.7)
	Vfx.number(world, at + Vector3(0, 0.34, 0), str(amount), Color(1.0, 0.82, 0.6), amount > 400)
	# A small recoil away from the middle of the ring, so the hit lands somewhere.
	var push := Vector3(0.16 * signf(holder.position.x + 0.001), 0, 0.05)
	_dash(holder, holder.position + push, 0.06, 0.14)


## A shield swallowed the hit: a pale number and a flash, no blood.
func blocked(side: int, slot: int, amount: int) -> void:
	var info: Dictionary = units.get("%d:%d" % [side, slot], {})
	if info.is_empty():
		return
	(info["rig"] as FighterRig).flash()
	var at: Vector3 = info["holder"].position + Vector3(0, CHEST * 1.35, 0)
	Vfx.ring(world, at, Color(0.7, 0.9, 1.0, 0.9), 0.7, 0.35)
	Vfx.number(world, at + Vector3(0, 0.3, 0), "-%d" % amount, Color(0.72, 0.88, 1.0))


func heal_burst(side: int, slot: int, amount: int) -> void:
	var info: Dictionary = units.get("%d:%d" % [side, slot], {})
	if info.is_empty():
		return
	var at: Vector3 = info["holder"].position + Vector3(0, CHEST * 1.3, 0)
	Vfx.ring(world, at, Color(0.5, 1.0, 0.65, 0.9), 0.9, 0.5)
	Vfx.number(world, at + Vector3(0, 0.34, 0), "+%d" % amount, Color(0.6, 1.0, 0.7))


## Full Rage: the world dims, a pillar of the fighter's element goes up, dust rolls outwards.
func ultimate(side: int, slot: int) -> void:
	var info: Dictionary = units.get("%d:%d" % [side, slot], {})
	if info.is_empty():
		return
	var rig: FighterRig = info["rig"]
	var holder: Node3D = info["holder"]
	var tone: Color = info["tone"]
	rig.play(&"cast", 0.6)
	rig.set_aura(tone, 1.1)
	_shake = maxf(_shake, 0.22)
	var base := holder.position
	Vfx.pillar(world, base + Vector3(0, 0.1, 0), tone, 1.1, 0.65)
	Vfx.shockwave(world, base + Vector3(0, 0.06, 0), tone, 3.4, 0.6)
	Vfx.burst(world, base + Vector3(0, 1.0, 0), int(info["element"]), 26 if _high else 12, 1.4)
	Vfx.ring(world, base + Vector3(0, 0.8, 0), tone, 2.0, 0.5)
	rig.leave_afterimages(0.5)
	rig.play_attack(randi() % 3, 0.5)


func down(side: int, slot: int) -> void:
	var info: Dictionary = units.get("%d:%d" % [side, slot], {})
	if info.is_empty():
		return
	info["down"] = true
	var rig: FighterRig = info["rig"]
	rig.play(&"ko", 1.2)
	var holder: Node3D = info["holder"]
	Vfx.shards(world, holder.position + Vector3(0, 0.9, 0), info["tone"], 12, 0.14)
	Vfx.number(world, holder.position + Vector3(0, 1.6, 0), tr("Down"), Color(1.0, 0.5, 0.5), true)
	var tween := create_tween()
	tween.tween_property(holder, "rotation:z", 0.45 * signf(-holder.position.x) * -1.0, 0.4).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(holder, "position:y", -0.25, 0.4).set_ease(Tween.EASE_IN)


func victory() -> void:
	for key: String in units.keys():
		var info: Dictionary = units[key]
		if int(info["unit"]["side"]) == 0 and bool(info["unit"]["alive"]):
			(info["rig"] as FighterRig).play(&"cheer", 1.4)


# --- Motion --------------------------------------------------------------------

func _dash(holder: Node3D, to: Vector3, seconds: float, back: float = 0.18) -> void:
	var rig_root: Node3D = holder
	var tween := create_tween()
	tween.tween_property(rig_root, "position", to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(rig_root, "position", rig_root.get_meta("home", rig_root.position), back).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _shoot(actor: Dictionary, victim: Dictionary) -> void:
	if victim.is_empty() or not bool(victim["unit"]["alive"]):
		return
	var tone: Color = actor["tone"]
	var from: Vector3 = actor["holder"].position + Vector3(0, CHEST * 1.15, 0)
	var to: Vector3 = victim["holder"].position + Vector3(0, CHEST * 1.15, 0)
	var shot := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	mesh.radial_segments = 10
	mesh.rings = 5
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tone.lightened(0.35)
	material.emission_enabled = true
	material.emission = tone
	material.emission_energy_multiplier = 3.0
	mesh.material = material
	shot.mesh = mesh
	shot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := OmniLight3D.new()
	lamp.light_color = tone
	lamp.light_energy = 2.2
	lamp.omni_range = 3.0
	shot.add_child(lamp)
	world.add_child(shot)
	shot.position = from
	Vfx.arc(world, from, to, tone)
	var seconds := maxf(0.12, from.distance_to(to) / 26.0)
	var tween := create_tween()
	tween.tween_property(shot, "position", to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		Vfx.burst(world, to, int(victim["element"]), 8, 0.7)
		shot.queue_free())


func _process(delta: float) -> void:
	if world == null or camera == null or not running:
		return
	_shot_time += delta
	_budget = 6
	# A breath of camera drift, and the shake from an Ultimate.
	var drift := Vector3(sin(_shot_time * 0.31) * 0.22, sin(_shot_time * 0.23 + 1.0) * 0.09, 0)
	_shake = maxf(0.0, _shake - delta * 0.7)
	var jolt := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0) * _shake * 0.16
	camera.position = Vector3(0, 4.1, 8.6) + drift + jolt
	camera.look_at(Vector3(0, 1.05, 0) + drift * 0.4)
