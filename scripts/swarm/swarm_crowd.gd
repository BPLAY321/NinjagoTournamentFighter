class_name SwarmCrowd
extends Node3D
## Everybody who comes crawling out of the Blighted Mirror. A fixed pool of foes, moved in one
## loop and drawn with one MultiMesh per kind. A grid over the field answers "who is near?"
## without anybody having to look at the whole crowd.

signal fallen(foe: SwarmFoe)

const MAX := 128
## Seconds it takes to climb out of the ground.
const RISE := 0.55
const KINDS: Array[Dictionary] = [
	{"health": 11.0, "speed": 2.7, "damage": 7.0, "girth": 0.36, "worth": 1, "mass": 1.0, "color": Color("6d4fb0")},
	{"health": 7.0, "speed": 4.5, "damage": 5.0, "girth": 0.32, "worth": 1, "mass": 0.7, "color": Color("a0a6bd")},
	{"health": 24.0, "speed": 3.3, "damage": 10.0, "girth": 0.45, "worth": 2, "mass": 1.3, "color": Color("7a4a62")},
	{"health": 42.0, "speed": 2.0, "damage": 12.0, "girth": 0.46, "worth": 3, "mass": 1.8, "color": Color("d9b8c8")},
	{"health": 20.0, "speed": 2.4, "damage": 8.0, "girth": 0.42, "worth": 3, "mass": 0.9, "color": Color("9fe8ff")},
	{"health": 110.0, "speed": 1.8, "damage": 17.0, "girth": 0.62, "worth": 6, "mass": 4.0, "color": Color("7d9560")},
]
const _CELL := 2.0
const _SIDE := 40
const _HALF := 40.0
## Beyond this they are lost in the dark, and come back somewhere closer.
const _TOO_FAR := 27.0
const _TOUCH_REST := 0.8
## After one touch the others have to wait this long, or a closed ring would be the end at once.
const _MERCY := 0.42

var arena: SwarmArena
var foes: Array[SwarmFoe] = []
var health_scale: float = 1.0
var power_scale: float = 1.0
var speed_scale: float = 1.0
var kills: int = 0

var _spare: Array[SwarmFoe] = []
var _pictures: Array[MultiMeshInstance3D] = []
var _shadows: MultiMeshInstance3D
var _heads: PackedInt32Array = PackedInt32Array()
var _links: PackedInt32Array = PackedInt32Array()
var _turn: int = 0
var _mercy: float = 0.0


func setup(p_arena: SwarmArena) -> void:
	arena = p_arena
	_heads.resize(_SIDE * _SIDE)
	_links.resize(MAX)
	_heads.fill(-1)
	for i in MAX:
		var foe := SwarmFoe.new()
		foe.crowd = self
		foe.arena = arena
		foe.data = arena.player.data
		add_child(foe)
		_spare.append(foe)
	for kind in KINDS.size():
		_pictures.append(_picture(SwarmModel.body(kind), SwarmModel.paint(kind), true))
	var blob := PlaneMesh.new()
	blob.size = Vector2(1, 1)
	_shadows = _picture(blob, _shadow_paint(), false)


func _picture(mesh: Mesh, paint: Material, custom: bool) -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = custom
	copies.mesh = mesh
	copies.instance_count = MAX
	copies.visible_instance_count = 0
	var picture := MultiMeshInstance3D.new()
	picture.multimesh = copies
	picture.material_override = paint
	picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	picture.custom_aabb = AABB(Vector3(-60, -4, -60), Vector3(120, 12, 120))
	add_child(picture)
	return picture


static func _shadow_paint() -> Material:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(0.02, 0.01, 0.05, 0.62)
	paint.albedo_texture = MeshKit.soft_dot()
	paint.disable_receive_shadows = true
	return paint


# --- Coming and going --------------------------------------------------------

func has_room() -> bool:
	return not _spare.is_empty()


func spawn(kind: SwarmModel.Kind, at: Vector3, elite: bool = false) -> SwarmFoe:
	if _spare.is_empty():
		return null
	var foe: SwarmFoe = _spare.pop_back()
	var spec := KINDS[kind]
	foe.kind = kind
	foe.elite = elite
	foe.active = true
	foe.state = Fighter.State.IDLE
	foe.age = 0.0
	foe.size = randf_range(0.92, 1.1) * (1.85 if elite else 1.0)
	foe.mass = float(spec["mass"]) * (3.5 if elite else 1.0)
	foe.max_health = float(spec["health"]) * health_scale * (13.0 if elite else 1.0)
	foe.health = foe.max_health
	foe.power = float(spec["damage"]) * power_scale * (1.5 if elite else 1.0)
	foe.move_speed = float(spec["speed"]) * speed_scale * randf_range(0.9, 1.1) * (0.95 if elite else 1.0)
	foe.worth = int(spec["worth"]) * (12 if elite else 1)
	foe.phase = randf() * TAU
	foe.steer = Vector3.ZERO
	foe.push = Vector3.ZERO
	foe.glint = 0.0
	foe.stun_left = 0.0
	foe.slow_left = 0.0
	foe.burn_left = 0.0
	foe.blade_ready = 0.0
	foe.touch_left = 0.0
	foe.trick_rest = randf_range(1.0, 3.0)
	foe.trick_left = 0.0
	foe.position = Vector3(at.x, 0.0, at.z).limit_length(arena.radius - 1.0)
	var toward := arena.player.position - foe.position
	foe.heading = atan2(-toward.x, -toward.z)
	foes.append(foe)
	return foe


## Takes `damage` off, and lets go of it when nothing is left.
func hurt(foe: SwarmFoe, damage: float, knockback: Vector3, heavy: bool = false) -> void:
	if not foe.active:
		return
	foe.health -= damage
	foe.glint = 1.0
	foe.push += Vector3(knockback.x, 0, knockback.z) * (0.75 / foe.mass)
	arena.damage_dealt += damage
	if foe.health <= 0.0:
		foe.active = false
		foe.state = Fighter.State.OUT
		kills += 1
		fallen.emit(foe)
	elif heavy:
		foe.stun_left = maxf(foe.stun_left, 0.25 / foe.mass)


## Everything vanishes at once: the night is over.
func disperse() -> void:
	for foe in foes:
		if foe.active:
			foe.active = false
			foe.state = Fighter.State.OUT
			arena.fx.shatter(foe.position + Vector3.UP * 0.7, KINDS[foe.kind]["color"], 2)


# --- Who is near -------------------------------------------------------------

func _cell(x: float, z: float) -> int:
	return clampi(int((x + _HALF) / _CELL), 0, _SIDE - 1) + clampi(int((z + _HALF) / _CELL), 0, _SIDE - 1) * _SIDE


func _sort_into_grid() -> void:
	_heads.fill(-1)
	for i in foes.size():
		var at := foes[i].position
		var cell := _cell(at.x, at.z)
		_links[i] = _heads[cell]
		_heads[cell] = i


## Everybody whose body reaches into the circle.
func near(at: Vector3, reach: float) -> Array[SwarmFoe]:
	var found: Array[SwarmFoe] = []
	var wide := reach + 1.2
	var from_x := clampi(int((at.x - wide + _HALF) / _CELL), 0, _SIDE - 1)
	var to_x := clampi(int((at.x + wide + _HALF) / _CELL), 0, _SIDE - 1)
	var from_z := clampi(int((at.z - wide + _HALF) / _CELL), 0, _SIDE - 1)
	var to_z := clampi(int((at.z + wide + _HALF) / _CELL), 0, _SIDE - 1)
	for z in range(from_z, to_z + 1):
		for x in range(from_x, to_x + 1):
			var i := _heads[x + z * _SIDE]
			while i >= 0:
				var foe := foes[i]
				i = _links[i]
				if not foe.active or foe.age < RISE * 0.6:
					continue
				var limit := reach + foe.body_radius()
				var offset := foe.position - at
				if offset.x * offset.x + offset.z * offset.z <= limit * limit:
					found.append(foe)
	return found


## The closest one within `reach` that is not in `except`.
func nearest(at: Vector3, reach: float, except: Array = []) -> SwarmFoe:
	var best: SwarmFoe = null
	var best_gap := INF
	for foe in near(at, reach):
		if foe in except:
			continue
		var gap := Vector2(foe.position.x - at.x, foe.position.z - at.z).length_squared()
		if gap < best_gap:
			best_gap = gap
			best = foe
	return best


# --- Moving ------------------------------------------------------------------

func tick(delta: float) -> void:
	_bury_the_fallen()
	_sort_into_grid()
	_turn += 1
	_mercy -= delta
	var player := arena.player
	var goal := player.position
	var limit := arena.radius - 0.8
	var chase := not player.is_out()
	for i in foes.size():
		var foe := foes[i]
		foe.age += delta
		foe.glint = maxf(0.0, foe.glint - delta * 7.0)
		if foe.age < RISE or not foe.active:
			continue
		foe.touch_left -= delta
		foe.slow_left -= delta
		foe.stun_left -= delta
		if foe.burn_left > 0.0:
			_burn(foe, delta)
		var at := foe.position
		var toward := Vector3(goal.x - at.x, 0.0, goal.z - at.z)
		var gap := toward.length()
		# A third of the crowd thinks again each frame; the others keep walking.
		if (i + _turn) % 3 == 0:
			foe.steer = _steer(foe, i, toward, gap) if chase else -toward / maxf(gap, 0.01) * 0.6
		var pace := foe.move_speed * (0.5 if foe.slow_left > 0.0 else 1.0)
		var walk := foe.steer * pace
		if foe.trick_left > 0.0 or foe.trick_rest <= 0.0 or foe.kind in [SwarmModel.Kind.BLIGHT_WOLF, SwarmModel.Kind.MIRROR_WISP]:
			walk = _do_trick(foe, delta, toward, gap, walk)
		if foe.stun_left > 0.0:
			walk = Vector3.ZERO
		at += (walk + foe.push) * delta
		foe.push *= maxf(0.0, 1.0 - 7.0 * delta)
		var out := at.x * at.x + at.z * at.z
		if out > limit * limit:
			at = at.limit_length(limit)
		at.y = 0.0
		foe.position = at
		if walk.x * walk.x + walk.z * walk.z > 0.04:
			foe.heading = lerp_angle(foe.heading, atan2(-walk.x, -walk.z), minf(1.0, delta * 9.0))
		if gap < foe.body_radius() + 0.62 and foe.touch_left <= 0.0 and chase and foe.stun_left <= 0.0:
			_touch(foe, toward)
		elif gap > _TOO_FAR and not foe.elite:
			foe.position = arena.director_of_swarm().spot_ahead()
			foe.age = 0.0


## Towards the player, but not through each other.
func _steer(foe: SwarmFoe, index: int, toward: Vector3, gap: float) -> Vector3:
	var wish := toward / maxf(gap, 0.01)
	if foe.kind == SwarmModel.Kind.MIRROR_WISP:
		# Wisps keep their distance and drift sideways.
		var side := Vector3(-wish.z, 0, wish.x) * (1.0 if index % 2 == 0 else -1.0)
		wish = wish * clampf((gap - 7.0) * 0.5, -1.0, 1.0) + side * 0.5
	var at := foe.position
	var own := foe.body_radius()
	var away := Vector3.ZERO
	var x := clampi(int((at.x + _HALF) / _CELL), 0, _SIDE - 1)
	var z := clampi(int((at.z + _HALF) / _CELL), 0, _SIDE - 1)
	var looked := 0
	for dz in range(maxi(0, z - 1), mini(_SIDE - 1, z + 1) + 1):
		for dx in range(maxi(0, x - 1), mini(_SIDE - 1, x + 1) + 1):
			var k := _heads[dx + dz * _SIDE]
			while k >= 0 and looked < 14:
				if k != index:
					looked += 1
					var other := foes[k]
					var offset := at - other.position
					var room := (own + other.body_radius()) * 1.15
					var apart := offset.x * offset.x + offset.z * offset.z
					if apart < room * room:
						apart = sqrt(maxf(apart, 0.0004))
						away += offset / apart * (1.0 - apart / room) * minf(2.0, other.mass / foe.mass)
				k = _links[k]
	return (wish + away * 2.4).limit_length(1.35)


## Wolves crouch and leap; wisps stop and spit a splinter.
func _do_trick(foe: SwarmFoe, delta: float, toward: Vector3, gap: float, walk: Vector3) -> Vector3:
	if foe.trick_left > 0.0:
		foe.trick_left -= delta
		if foe.kind == SwarmModel.Kind.BLIGHT_WOLF:
			return Vector3.ZERO if foe.trick_left > 0.42 else foe.trick_aim * 11.0
		return Vector3.ZERO
	foe.trick_rest -= delta
	if foe.trick_rest > 0.0 or foe.stun_left > 0.0:
		return walk
	if foe.kind == SwarmModel.Kind.BLIGHT_WOLF and gap < 5.5 and gap > 1.5:
		foe.trick_left = 0.95
		foe.trick_rest = randf_range(3.0, 4.6)
		foe.trick_aim = toward / gap
	elif foe.kind == SwarmModel.Kind.MIRROR_WISP and gap < 11.0:
		foe.trick_left = 0.4
		foe.trick_rest = randf_range(2.8, 4.2)
		arena.shots.fire_at_player(foe.position + Vector3.UP * 0.8 * foe.size, toward / gap, foe.power, foe)
	else:
		foe.trick_rest = 0.3
	return walk


func _burn(foe: SwarmFoe, delta: float) -> void:
	var before := int(foe.burn_left * 3.0)
	foe.burn_left -= delta
	if int(foe.burn_left * 3.0) != before:
		hurt(foe, foe.burn_hurt, Vector3.ZERO)


func _touch(foe: SwarmFoe, toward: Vector3) -> void:
	foe.touch_left = _TOUCH_REST
	var player := arena.player
	if player.global_position.y > 1.1 or _mercy > 0.0:
		return
	_mercy = _MERCY
	var info := HitInfo.create(foe.power, toward.normalized() * 2.0, null, ElementLibrary.Element.FLAME)
	info.origin = foe.position
	info.unblockable = true
	player.receive_hit(info)


func _bury_the_fallen() -> void:
	var i := foes.size() - 1
	while i >= 0:
		if not foes[i].active:
			_spare.append(foes[i])
			foes[i] = foes[-1]
			foes.pop_back()
		i -= 1


# --- Drawing -----------------------------------------------------------------

func draw() -> void:
	var buffers: Array[PackedFloat32Array] = []
	var counts := PackedInt32Array()
	counts.resize(KINDS.size())
	for kind in KINDS.size():
		var buffer := PackedFloat32Array()
		buffer.resize(MAX * 16)
		buffers.append(buffer)
	var blobs := PackedFloat32Array()
	blobs.resize(MAX * 12)
	var shown := 0
	for foe in foes:
		if not foe.active:
			continue
		var at := foe.position
		var size := foe.size
		var turn_x := cos(foe.heading) * size
		var turn_z := sin(foe.heading) * size
		var slot := counts[foe.kind] * 16
		counts[foe.kind] += 1
		var buffer := buffers[foe.kind]
		buffer[slot] = turn_x
		buffer[slot + 2] = turn_z
		buffer[slot + 3] = at.x
		buffer[slot + 5] = size
		buffer[slot + 8] = -turn_z
		buffer[slot + 10] = turn_x
		buffer[slot + 11] = at.z
		buffer[slot + 12] = foe.glint
		buffer[slot + 13] = foe.phase
		var risen := minf(1.0, foe.age / RISE)
		buffer[slot + 14] = risen
		var lean := clampf((foe.trick_left - 0.42) * 4.0, 0.0, 1.0) if foe.kind == SwarmModel.Kind.BLIGHT_WOLF else 0.0
		buffer[slot + 15] = lean + (2.0 if foe.elite else 0.0)
		buffers[foe.kind] = buffer
		var wide := foe.body_radius() * 3.4 * risen
		slot = shown * 12
		blobs[slot] = wide
		blobs[slot + 3] = at.x
		blobs[slot + 5] = 1.0
		blobs[slot + 7] = 0.05
		blobs[slot + 10] = wide
		blobs[slot + 11] = at.z
		shown += 1
	for kind in KINDS.size():
		var copies := _pictures[kind].multimesh
		copies.visible_instance_count = counts[kind]
		if counts[kind] > 0:
			copies.buffer = buffers[kind]
	_shadows.multimesh.visible_instance_count = shown
	if shown > 0:
		_shadows.multimesh.buffer = blobs
