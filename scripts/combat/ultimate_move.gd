class_name UltimateMove
extends Node3D
## The player's Flare. Eight kinds, chosen by CharacterData.ultimate. Each one runs as a small
## timeline: _physics_process advances the clock and calls the matching _tick function.

signal finished

const LENGTHS: Array[float] = [2.8, 1.5, 1.6, 1.7, 2.2, 3.2, 1.3, 1.5]

var owner_fighter: PlayerFighter

var _kind: int = 0
var _time: float = 0.0
var _pulse: float = 0.0
var _step: int = 0
var _done: bool = false
var _color: Color
var _parts: Array[Node3D] = []
var _aura: GPUParticles3D
var _struck: Dictionary = {}


func begin(fighter: PlayerFighter) -> void:
	owner_fighter = fighter
	_kind = fighter.data.ultimate
	_color = fighter.rig.glow


func _ready() -> void:
	global_position = owner_fighter.global_position
	owner_fighter.invulnerable = LENGTHS[_kind] + 0.3
	_aura = Vfx.aura(owner_fighter, owner_fighter.data.element, 40)
	AudioManager.play(&"flare")
	Vfx.ring(_world(), global_position, _color, 4.0, 0.5)
	match _kind:
		CharacterData.Ultimate.ORBIT: _build_orbit()
		CharacterData.Ultimate.BEAM: _build_beam()
		CharacterData.Ultimate.WYRM: _build_wyrm()
		CharacterData.Ultimate.QUAKE:
			owner_fighter.velocity.y = 15.0
			owner_fighter.rig.play(&"cast")
		CharacterData.Ultimate.TETHER, CharacterData.Ultimate.RAIN: owner_fighter.rig.play(&"cast")
		CharacterData.Ultimate.NOVA: owner_fighter.rig.play(&"channel")


func cancel() -> void:
	_finish()


func _world() -> Node3D:
	return owner_fighter.arena.world


func _foes() -> Array[Fighter]:
	return owner_fighter.arena.fighters_against(owner_fighter)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_time += delta
	_pulse -= delta
	match _kind:
		CharacterData.Ultimate.ORBIT: _tick_orbit()
		CharacterData.Ultimate.QUAKE: _tick_quake()
		CharacterData.Ultimate.DASH: _tick_dash()
		CharacterData.Ultimate.BEAM: _tick_beam()
		CharacterData.Ultimate.RAIN: _tick_rain()
		CharacterData.Ultimate.WYRM: _tick_wyrm(delta)
		CharacterData.Ultimate.NOVA: _tick_nova()
		CharacterData.Ultimate.TETHER: _tick_tether(delta)
	if _time >= LENGTHS[_kind]:
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if is_instance_valid(_aura):
		_aura.queue_free()
	finished.emit()
	queue_free()


func _hit(target: Node3D, multiplier: float, knockback: Vector3, heavy: bool = false) -> void:
	var info := owner_fighter.make_hit(multiplier, knockback)
	info.heavy = heavy
	info.apply_status = heavy
	info.stun = 0.5
	owner_fighter.deal(target, info)


# --- Wisp Carousel -------------------------------------------------------------

func _build_orbit() -> void:
	owner_fighter.rig.play(&"cheer")
	var paper := MeshKit.paper(ElementLibrary.accent(owner_fighter.data.element), _color, 2.2)
	var cap := MeshKit.lacquer(owner_fighter.data.look.metal, 0.55, 0.3)
	for i in 6:
		var wisp := MeshKit.pivot(self, "Wisp%d" % i)
		MeshKit.add(wisp, MeshKit.prism(0.2, 0.16, 0.36, 6), paper)
		MeshKit.add(wisp, MeshKit.prism(0.08, 0.24, 0.08, 6), cap, Vector3(0, 0.22, 0))
		MeshKit.halo(wisp, Color(_color, 0.7), 1.6)
		_parts.append(wisp)


func _tick_orbit() -> void:
	global_position = owner_fighter.global_position
	var grow := smoothstep(0.0, 0.5, _time)
	var radius := lerpf(0.6, 3.1, grow) + sin(_time * 5.0) * 0.4
	for i in _parts.size():
		var angle := _time * 7.5 + TAU * i / _parts.size()
		_parts[i].position = Vector3(sin(angle) * radius, 0.95 + sin(_time * 8.0 + i) * 0.25, cos(angle) * radius)
	if _pulse <= 0.0:
		_pulse = 0.24
		AudioManager.play(&"cast")
		owner_fighter.hit_around(owner_fighter.global_position, radius + 0.5, 0.75, 4.0, false)
	if _time > LENGTHS[_kind] - 0.05:
		owner_fighter.hit_around(owner_fighter.global_position, 4.5, 1.8, 13.0, true)
		Vfx.ring(_world(), global_position, _color, 4.5)
		_time = LENGTHS[_kind]


# --- Kettledrum ----------------------------------------------------------------

func _tick_quake() -> void:
	if _step == 0:
		if _time < 0.5:
			return
		owner_fighter.velocity.y = -34.0
		if not owner_fighter.is_on_floor() and _time < 1.1:
			return
		owner_fighter.rig.play(&"slam")
		_step = 1
		_time = 0.7
		_pulse = 0.0
	if _step <= 3 and _pulse <= 0.0:
		var radius := 3.5 * _step
		AudioManager.play(&"slam")
		owner_fighter.arena.camera.shake(0.45)
		Vfx.shockwave(_world(), owner_fighter.global_position, _color, radius, 0.5)
		Vfx.burst(_world(), owner_fighter.global_position + Vector3.UP * 0.3, owner_fighter.data.element, 26, 1.4)
		owner_fighter.hit_around(owner_fighter.global_position, radius, 2.3, 9.0, true)
		_step += 1
		_pulse = 0.22


# --- Threadneedle ----------------------------------------------------------------

func _tick_dash() -> void:
	if _pulse > 0.0:
		return
	_pulse = 0.17
	var best: Fighter = null
	var fewest := INF
	for foe in _foes():
		var score: float = _struck.get(foe, 0) * 100.0 + owner_fighter.flat_distance_to(foe.global_position)
		if score < fewest:
			fewest = score
			best = foe
	if best == null:
		return
	_struck[best] = int(_struck.get(best, 0)) + 1
	var from := owner_fighter.global_position
	var direction := owner_fighter.direction_to_flat(best.global_position)
	var spot := best.global_position - direction * 1.3
	spot.y = maxf(0.05, best.global_position.y)
	owner_fighter.global_position = spot
	owner_fighter.face(direction)
	owner_fighter.rig.play_attack(_step, 0.2)
	owner_fighter.rig.leave_afterimages(0.2)
	_step += 1
	Vfx.arc(_world(), from + Vector3.UP * 0.9, spot + Vector3.UP * 0.9, _color)
	AudioManager.play(MoveSet.sound(owner_fighter.data, false))
	_hit(best, 1.5, direction * 3.0, _step % 4 == 0)


# --- Lighthouse --------------------------------------------------------------------

func _build_beam() -> void:
	owner_fighter.rig.play(&"channel")
	for layer: Array in [[0.55, Color(_color, 0.45)], [0.24, Color(1, 1, 1, 0.9)]]:
		var beam := MeshKit.add(self, MeshKit.prism(layer[0], layer[0] * 0.5, 16.0, 10), MeshKit.light(layer[1]), Vector3(0, 1.0, -8.8), Vector3(-90, 0, 0))
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parts.append(beam)


func _tick_beam() -> void:
	owner_fighter.wish_direction *= 0.25
	var stick := owner_fighter.wish_direction
	if stick.length_squared() > 0.001:
		owner_fighter.face(owner_fighter.facing.slerp(stick.normalized(), 0.05) if owner_fighter.facing.dot(stick.normalized()) > -0.95 else stick)
	global_position = owner_fighter.global_position
	rotation.y = atan2(-owner_fighter.facing.x, -owner_fighter.facing.z)
	var width := smoothstep(0.0, 0.25, _time) * smoothstep(LENGTHS[_kind], LENGTHS[_kind] - 0.25, _time)
	for beam in _parts:
		beam.scale = Vector3(width * (1.0 + sin(_time * 60.0) * 0.12), 1, width)
	if _pulse > 0.0 or _time < 0.2:
		return
	_pulse = 0.14
	owner_fighter.arena.camera.shake(0.12)
	AudioManager.play(&"hit_magic")
	for target in owner_fighter.arena.targets_for(owner_fighter):
		var offset := target.global_position - owner_fighter.global_position
		offset.y = 0.0
		var along := offset.dot(owner_fighter.facing)
		if along > 0.0 and along < 16.0 and (offset - owner_fighter.facing * along).length() < 1.5:
			_hit(target, 0.85, owner_fighter.facing * 3.5, fmod(_time, 0.6) < 0.15)


# --- Falling Festival ----------------------------------------------------------------

func _tick_rain() -> void:
	if _pulse > 0.0 or _time > LENGTHS[_kind] - 0.4:
		return
	_pulse = 0.12
	var foes := _foes()
	var spot := owner_fighter.global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
	if not foes.is_empty() and randf() < 0.85:
		spot = foes[_step % foes.size()].global_position
	_step += 1
	spot.y = 0.0
	var lamp := MeshKit.pivot(_world(), "FallingLantern")
	MeshKit.add(lamp, MeshKit.prism(0.34, 0.26, 0.6, 6), MeshKit.paper(ElementLibrary.accent(owner_fighter.data.element), _color, 2.4))
	MeshKit.halo(lamp, Color(_color, 0.8), 2.4)
	lamp.global_position = spot + Vector3(randf_range(-2, 2), 11, randf_range(-2, 2))
	var tween := lamp.create_tween()
	tween.tween_property(lamp, "global_position", spot, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(_lamp_landed.bind(lamp, spot))


func _lamp_landed(lamp: Node3D, spot: Vector3) -> void:
	lamp.queue_free()
	if not is_instance_valid(owner_fighter) or owner_fighter.is_out():
		return
	Vfx.burst(_world(), spot + Vector3.UP * 0.3, owner_fighter.data.element, 18, 1.2)
	Vfx.ring(_world(), spot, _color, 2.3, 0.25)
	AudioManager.play(&"hit_magic_heavy")
	owner_fighter.arena.camera.shake(0.12)
	owner_fighter.hit_around(spot, 2.1, 1.35, 5.0, true)


# --- Paper Wyrm ------------------------------------------------------------------------

func _build_wyrm() -> void:
	owner_fighter.rig.play(&"cast")
	var skin := MeshKit.paper(ElementLibrary.accent(owner_fighter.data.element), _color, 1.6)
	var brass := MeshKit.lacquer(owner_fighter.data.look.metal, 0.55, 0.3)
	var cloth := MeshKit.lacquer(owner_fighter.data.look.main)
	for i in 13:
		var piece := MeshKit.pivot(self, "Segment%d" % i)
		var size := 0.62 - i * 0.033
		MeshKit.add(piece, MeshKit.prism(size, size, 0.62, 8), skin, Vector3.ZERO, Vector3(90, 0, 0))
		MeshKit.add(piece, MeshKit.prism(size * 1.06, size * 1.06, 0.1, 8), brass, Vector3(0, 0, 0.3), Vector3(90, 0, 0))
		MeshKit.add(piece, MeshKit.box(Vector3(0.06, 0.4, 0.4)), cloth, Vector3(0, size + 0.1, 0), Vector3(-30, 0, 0))
		if i == 0:
			MeshKit.add(piece, MeshKit.prism(0.3, 0.6, 0.6, 8), skin, Vector3(0, -0.05, -0.55), Vector3(-90, 0, 0))
			for side: float in [-1.0, 1.0]:
				MeshKit.add(piece, MeshKit.ball(0.14), MeshKit.lacquer(Color("1b1020")), Vector3(0.36 * side, 0.32, -0.42))
				MeshKit.add(piece, MeshKit.prism(0.0, 0.1, 0.7, 6), brass, Vector3(0.3 * side, 0.75, 0.1), Vector3(35, 0, -18 * side))
			MeshKit.halo(piece, Color(_color, 0.6), 4.0)
		_parts.append(piece)


func _wyrm_point(t: float) -> Vector3:
	var clamped := maxf(t, 0.0)
	var angle := clamped * 4.6
	# The serpent coils out to the arena it is in, not to the size of a tournament ring.
	var reach := owner_fighter.arena.radius if owner_fighter != null and owner_fighter.arena != null else Arena.RADIUS
	var radius := minf(1.2 + clamped * 3.2, reach - 3.0)
	return Vector3(sin(angle) * radius, 1.0 + sin(clamped * 6.0) * 0.55, cos(angle) * radius)


func _tick_wyrm(_delta: float) -> void:
	for i in _parts.size():
		var t := _time - i * 0.075
		var here := _wyrm_point(t)
		var ahead := _wyrm_point(t + 0.05)
		_parts[i].position = here
		_parts[i].visible = t > 0.0
		if t > 0.0:
			_parts[i].look_at(_parts[i].global_position + ahead - here, Vector3.UP)
	if _pulse > 0.0:
		return
	_pulse = 0.1
	if int(_time * 10.0) % 4 == 0:
		owner_fighter.arena.camera.shake(0.12)
		AudioManager.play(&"swing_great_heavy")
	for foe in owner_fighter.arena.targets_for(owner_fighter):
		if _time - float(_struck.get(foe, -1.0)) < 0.35:
			continue
		for piece in _parts:
			if not piece.visible:
				continue
			var offset := foe.global_position - piece.global_position
			offset.y = 0.0
			if offset.length() < 1.9:
				_struck[foe] = _time
				_hit(foe, 1.7, offset.normalized() * 6.0, true)
				break


# --- Bright Out ----------------------------------------------------------------------------

func _tick_nova() -> void:
	if _step == 0 and _time < 0.75:
		owner_fighter.wish_direction *= 0.2
		if _pulse <= 0.0:
			_pulse = 0.15
			Vfx.ring(_world(), owner_fighter.global_position, _color, 1.4, 0.15)
		return
	if _step == 0:
		_step = 1
		owner_fighter.rig.play(&"cast")
		owner_fighter.arena.camera.shake(0.7)
		AudioManager.play(&"slam")
		for i in 3:
			Vfx.ring(_world(), owner_fighter.global_position, _color.lightened(i * 0.25), 10.0 - i * 2.0, 0.4 + i * 0.12)
		Vfx.burst(_world(), owner_fighter.global_position + Vector3.UP, owner_fighter.data.element, 48, 2.2)
		Vfx.pillar(_world(), owner_fighter.global_position, _color, 2.0, 0.6)
		owner_fighter.hit_around(owner_fighter.global_position, 9.5, 5.2, 14.0, true)


# --- Moth to Flame ---------------------------------------------------------------------------

func _tick_tether(delta: float) -> void:
	var center := owner_fighter.global_position + owner_fighter.facing * 1.6
	if _time < 0.85:
		for foe in _foes():
			var offset := center - foe.global_position
			offset.y = 0.0
			if offset.length() > 0.6 and offset.length() < 13.0:
				var champion := foe as EnemyFighter
				var strength := 0.35 if champion != null and champion.rank == CharacterData.Role.BOSS else 1.0
				foe.global_position += offset.normalized() * minf(offset.length(), 15.0 * strength * delta)
		if _pulse <= 0.0:
			_pulse = 0.16
			AudioManager.play(&"cast")
			var threads := 0
			for foe in _foes():
				if foe.flat_distance_to(center) < 13.0:
					threads += 1
					# A whole swarm would need a hundred threads; eight tell the story.
					if threads <= 8:
						Vfx.arc(_world(), owner_fighter.global_position + Vector3.UP * 1.4, foe.global_position + Vector3.UP, _color)
					_hit(foe, 0.3, Vector3.ZERO)
	elif _step == 0:
		_step = 1
		owner_fighter.rig.play(&"channel")
		owner_fighter.arena.camera.shake(0.6)
		AudioManager.play(&"slam")
		Vfx.ring(_world(), center, _color, 5.5, 0.4)
		Vfx.burst(_world(), center + Vector3.UP * 0.8, owner_fighter.data.element, 44, 1.9)
		owner_fighter.hit_around(center, 5.0, 4.6, 14.0, true)
