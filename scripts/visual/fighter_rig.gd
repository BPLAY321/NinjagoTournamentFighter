class_name FighterRig
extends Node3D
## A lantern puppet built and animated entirely in code: a faceted paper lantern for a head,
## a bell-shaped robe, clogs, and two hands that float free of the body.
## The rig faces -Z. One unit is one metre and a scale-1 fighter is about 1.9 m tall.

const REST_RIGHT := Vector3(0.5, 0.72, -0.12)
const REST_LEFT := Vector3(-0.5, 0.72, -0.12)
const STRIKE_FROM := 0.28
const STRIKE_TO := 0.6

## Swing styles for each hit of the three-hit combo, per weapon.
const COMBOS: Array[Array] = [
	[&"slash_right", &"slash_left", &"overhead"],
	[&"slash_right", &"slash_left", &"cross"],
	[&"thrust", &"slash_left", &"whirl"],
	[&"slash_right", &"slash_left", &"overhead"],
	[&"thrust", &"thrust", &"whirl"],
	[&"slash_right", &"slash_left", &"whirl"],
	[&"slash_left", &"slash_right", &"overhead"],
	[&"slash_right", &"slash_left", &"whirl"],
	[&"punch_right", &"punch_left", &"uppercut"],
]

var data: CharacterData
var glow: Color
## 0 to 1: how fast the fighter is running, drives the walk cycle.
var stride: float = 0.0
var airborne: bool = false

var _body: Node3D
var _head: Node3D
var _right: Node3D
var _left: Node3D
var _foot_right: Node3D
var _foot_left: Node3D
var _eyes: Node3D
var _spinner: Node3D
var _swoosh: MeshInstance3D
var _swoosh_material: StandardMaterial3D
var _telegraph: MeshInstance3D
var _parts: Array[MeshInstance3D] = []
var _flash: StandardMaterial3D

var _anim: StringName = &"idle"
var _anim_time: float = 0.0
var _anim_length: float = 1.0
var _swooshed: bool = false
var _time: float = 0.0
var _walk: float = 0.0
var _flash_left: float = 0.0
var _telegraph_left: float = 0.0
var _telegraph_total: float = 1.0
var _blink: float = 2.0

# Pose targets, refilled every frame.
var _t_body := Vector3.ZERO
var _t_body_rot := Vector3.ZERO
var _t_head_rot := Vector3.ZERO
var _t_right := REST_RIGHT
var _t_right_rot := Vector3.ZERO
var _t_left := REST_LEFT
var _t_left_rot := Vector3.ZERO
var _t_foot_right := Vector3.ZERO
var _t_foot_left := Vector3.ZERO
var _stiffness: float = 14.0


func build(character: CharacterData, suit: SuitData = null) -> void:
	data = character
	for child in get_children():
		child.free()
	_parts.clear()
	var suit_id := "everyday"
	var robe := character.robe
	var trim := character.trim
	var headgear: int = character.headgear
	var metallic := 0.0
	var mantle := SuitData.Mantle.NONE
	if suit != null:
		suit_id = suit.id
		robe = robe.lerp(suit.robe, suit.tint)
		trim = trim.lerp(suit.trim, suit.tint)
		metallic = suit.metallic
		mantle = suit.mantle
		if suit.headgear >= 0:
			headgear = suit.headgear
	if character.role == CharacterData.Role.BOSS and mantle == SuitData.Mantle.NONE:
		mantle = SuitData.Mantle.CAPE
	glow = ElementLibrary.color(character.element)
	_time = randf() * 10.0
	_flash = MeshKit.make_light(Color(1, 1, 1, 0.75), false)

	var key := "rig:%s:%s:" % [character.id, suit_id]
	_spinner = MeshKit.pivot(self, "Spinner")
	_spinner.scale = Vector3.ONE * character.scale
	_body = MeshKit.pivot(_spinner, "Body")
	_part(_body, key + "body", _build_body.bind(robe, trim, metallic, mantle, character.girth))
	_head = MeshKit.pivot(_body, "Head", Vector3(0, 1.0, 0))
	_part(_head, key + "head", _build_head.bind(character, headgear, robe, trim))
	_eyes = MeshKit.pivot(_head, "Eyes", Vector3(0, 0.37, -0.375))
	_part(_eyes, key + "eyes", _build_eyes.bind(character))
	if character.role != CharacterData.Role.MINION:
		MeshKit.halo(_head, Color(glow, 0.3), 1.9, Vector3(0, 0.38, 0))
	_right = MeshKit.pivot(_spinner, "RightHand", REST_RIGHT)
	_part(_right, key + "right", _build_hand.bind(character, trim, true))
	_left = MeshKit.pivot(_spinner, "LeftHand", REST_LEFT)
	_part(_left, key + "left", _build_hand.bind(character, trim, WeaponBuilder.is_paired(character.weapon)))
	_foot_right = MeshKit.pivot(_spinner, "RightFoot", Vector3(0.18 * character.girth, 0, 0))
	_foot_left = MeshKit.pivot(_spinner, "LeftFoot", Vector3(-0.18 * character.girth, 0, 0))
	for foot: Node3D in [_foot_right, _foot_left]:
		_part(foot, "rig:foot:" + trim.to_html(), _build_foot.bind(trim))

	_swoosh_material = MeshKit.make_light(glow)
	var reach: float = character.weapon_stats()["reach"]
	_swoosh = MeshKit.add(_spinner, MeshKit.crescent(reach * 0.45, reach, 150.0), _swoosh_material, Vector3(0, 0.78, 0))
	_swoosh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swoosh.visible = false
	_telegraph = MeshKit.halo(_head, Color(1.0, 0.25, 0.15, 0.9), 2.4, Vector3(0, 0.38, 0))
	_telegraph.visible = false


func play(anim: StringName, length: float = 1.0) -> void:
	_anim = anim
	_anim_time = 0.0
	_anim_length = maxf(length, 0.05)
	_swooshed = false


func play_attack(step: int, length: float) -> void:
	play(COMBOS[data.weapon][step % 3], length)


func current() -> StringName:
	return _anim


func flash() -> void:
	_flash_left = 0.09
	for part in _parts:
		part.material_overlay = _flash


## A red pulse around the lantern that says "I am about to hit you".
func telegraph(seconds: float) -> void:
	_telegraph_left = seconds
	_telegraph_total = maxf(seconds, 0.05)
	_telegraph.visible = true


func head_position() -> Vector3:
	return _head.global_position + Vector3.UP * 0.4 * data.scale


func hand_position() -> Vector3:
	return _right.global_position


func _part(parent: Node3D, key: String, builder: Callable) -> void:
	_parts.append(MeshKit.baked(parent, key, builder))


# --- Building ----------------------------------------------------------------

func _build_body(node: Node3D, robe: Color, trim: Color, metallic: float, mantle: int, girth: float) -> void:
	var cloth := MeshKit.lacquer(robe, metallic)
	var brass := MeshKit.lacquer(trim, 0.55, 0.3)
	var dark := MeshKit.lacquer(robe.darkened(0.4), metallic)
	var g := girth
	MeshKit.add(node, MeshKit.prism(0.23 * g, 0.42 * g, 0.72, 8), cloth, Vector3(0, 0.56, 0))
	MeshKit.add(node, MeshKit.prism(0.43 * g, 0.45 * g, 0.08, 8), brass, Vector3(0, 0.22, 0))
	MeshKit.add(node, MeshKit.prism(0.315 * g, 0.345 * g, 0.13, 8), dark, Vector3(0, 0.6, 0))
	MeshKit.add(node, MeshKit.box(Vector3(0.13, 0.13, 0.06)), brass, Vector3(0, 0.6, -0.33 * g))
	MeshKit.add(node, MeshKit.box(Vector3(0.11, 0.26, 0.03)), dark, Vector3(0.05, 0.42, -0.37 * g), Vector3(-14, 0, 6))
	MeshKit.add(node, MeshKit.prism(0.27 * g, 0.24 * g, 0.09, 8), brass, Vector3(0, 0.94, 0))
	# A crossed collar.
	for side: float in [-1.0, 1.0]:
		MeshKit.add(node, MeshKit.box(Vector3(0.07, 0.34, 0.03)), brass, Vector3(0.07 * side, 0.79, -0.265 * g), Vector3(-15, 0, -24 * side))
		MeshKit.add(node, MeshKit.ball(0.17, 0.85), cloth, Vector3(0.29 * g * side, 0.86, 0))
	match mantle:
		SuitData.Mantle.PADS:
			for side: float in [-1.0, 1.0]:
				MeshKit.add(node, MeshKit.prism(0.12, 0.26, 0.16, 6), brass, Vector3(0.36 * g * side, 0.94, 0), Vector3(0, 0, -22 * side))
				MeshKit.add(node, MeshKit.prism(0.2, 0.3, 0.1, 6), cloth, Vector3(0.42 * g * side, 0.84, 0), Vector3(0, 0, -26 * side))
			MeshKit.add(node, MeshKit.box(Vector3(0.4 * g, 0.26, 0.08)), brass, Vector3(0, 0.78, -0.27 * g), Vector3(-14, 0, 0))
		SuitData.Mantle.CAPE:
			for i in 5:
				MeshKit.add(node, MeshKit.box(Vector3(0.2, 0.84, 0.03)), dark if i % 2 == 0 else cloth, Vector3((i - 2) * 0.17 * g, 0.54, 0.4 * g - absf(i - 2) * 0.05), Vector3(-16, (i - 2) * -14, (i - 2) * 4))
			MeshKit.add(node, MeshKit.prism(0.34 * g, 0.4 * g, 0.1, 8), brass, Vector3(0, 0.96, 0.03))
		SuitData.Mantle.SCARF:
			MeshKit.add(node, MeshKit.prism(0.32 * g, 0.36 * g, 0.15, 8), brass, Vector3(0, 0.98, 0))
			MeshKit.add(node, MeshKit.box(Vector3(0.16, 0.62, 0.03)), brass, Vector3(0.12, 0.72, 0.36 * g), Vector3(-24, 0, 10))
			MeshKit.add(node, MeshKit.box(Vector3(0.14, 0.5, 0.03)), brass, Vector3(-0.08, 0.78, 0.37 * g), Vector3(-30, 0, -12))
		SuitData.Mantle.WINGS:
			var lit := MeshKit.paper(trim, trim, 0.9)
			for side: float in [-1.0, 1.0]:
				for i in 4:
					MeshKit.add(node, MeshKit.box(Vector3(0.2, 0.9 - i * 0.14, 0.025)), lit if i % 2 == 0 else cloth, Vector3((0.3 + i * 0.2) * side, 1.0 - i * 0.07, 0.34 + i * 0.05), Vector3(-10, 14 * side, (-34 - i * 16) * side))


func _build_head(node: Node3D, character: CharacterData, headgear: int, robe: Color, trim: Color) -> void:
	var sides := character.lantern_sides
	var paper := MeshKit.paper(character.paper, character.paper.lerp(glow, 0.55), 0.95)
	var brass := MeshKit.lacquer(trim, 0.55, 0.3)
	# Every lantern shape gets the same width across its front face.
	var radius := 0.36 / cos(PI / sides)
	MeshKit.add(node, MeshKit.prism(radius * 0.86, radius * 0.6, 0.09, sides), brass, Vector3(0, 0.045, 0))
	MeshKit.add(node, MeshKit.prism(radius, radius * 0.88, 0.34, sides), paper, Vector3(0, 0.26, 0))
	MeshKit.add(node, MeshKit.prism(radius * 0.84, radius, 0.24, sides), paper, Vector3(0, 0.55, 0))
	MeshKit.add(node, MeshKit.prism(radius * 0.4, radius * 1.12, 0.11, sides), brass, Vector3(0, 0.72, 0))
	if sides <= 8:
		for i in sides:
			var angle := TAU * (i + 0.5) / sides
			MeshKit.add(node, MeshKit.box(Vector3(0.035, 0.36, 0.035)), brass, Vector3(sin(angle) * radius * 0.95, 0.27, cos(angle) * radius * 0.95), Vector3(0, rad_to_deg(angle), 0))
	else:
		for height: float in [0.18, 0.4, 0.58]:
			MeshKit.add(node, MeshKit.ring(radius * (1.0 if height < 0.5 else 0.93) + 0.012, 0.03, 16), brass, Vector3(0, height, 0))
	var top := MeshKit.pivot(node, "Top", Vector3(0, 0.77, 0))
	HeadgearBuilder.build(top, headgear, robe, trim, glow)


func _build_eyes(node: Node3D, character: CharacterData) -> void:
	var ink := MeshKit.lacquer(Color("1b1020"), 0.0, 0.2)
	var glint := MeshKit.paper(Color.WHITE, Color.WHITE, 1.2)
	match character.role:
		CharacterData.Role.HERO:
			for side: float in [-1.0, 1.0]:
				MeshKit.add(node, MeshKit.ball(0.068, 1.55), ink, Vector3(0.14 * side, 0, 0), Vector3.ZERO, Vector3(1, 1, 0.5))
				MeshKit.add(node, MeshKit.ball(0.02), glint, Vector3(0.14 * side + 0.022, 0.04, -0.034))
		CharacterData.Role.MINION:
			for side: float in [-1.0, 1.0]:
				MeshKit.add(node, MeshKit.box(Vector3(0.14, 0.05, 0.05)), ink, Vector3(0.13 * side, 0, 0), Vector3(0, 0, 14 * side))
		_:
			for side: float in [-1.0, 1.0]:
				MeshKit.add(node, MeshKit.box(Vector3(0.17, 0.085, 0.05)), ink, Vector3(0.14 * side, 0, 0), Vector3(0, 0, 24 * side))
				MeshKit.add(node, MeshKit.box(Vector3(0.05, 0.03, 0.03)), MeshKit.paper(glow, glow, 2.5), Vector3(0.13 * side, -0.005, -0.028), Vector3(0, 0, 24 * side))


func _build_hand(node: Node3D, character: CharacterData, trim: Color, armed: bool) -> void:
	var glove := MeshKit.lacquer(character.robe.lerp(Color("f3e3c3"), 0.72), 0.0, 0.5)
	MeshKit.add(node, MeshKit.ball(0.125), glove, Vector3.ZERO)
	MeshKit.add(node, MeshKit.prism(0.1, 0.13, 0.09, 6), MeshKit.lacquer(trim, 0.55, 0.3), Vector3(0, 0, 0.12), Vector3(-90, 0, 0))
	if armed:
		WeaponBuilder.build(node, character.weapon, trim, glow)


func _build_foot(node: Node3D, trim: Color) -> void:
	MeshKit.add(node, MeshKit.box(Vector3(0.21, 0.09, 0.36)), MeshKit.lacquer(Color("6b4226")), Vector3(0, 0.13, -0.04))
	for offset: float in [-0.13, 0.07]:
		MeshKit.add(node, MeshKit.box(Vector3(0.19, 0.09, 0.06)), MeshKit.lacquer(Color("4a2c1a")), Vector3(0, 0.045, offset))
	MeshKit.add(node, MeshKit.box(Vector3(0.22, 0.03, 0.07)), MeshKit.lacquer(trim, 0.55, 0.3), Vector3(0, 0.18, -0.08))


# --- Animation ---------------------------------------------------------------

func _process(delta: float) -> void:
	if data == null:
		return
	_time += delta
	_anim_time += delta
	_walk += delta * lerpf(6.0, 15.0, stride)
	_solve()
	var blend := 1.0 - exp(-_stiffness * delta)
	_body.position = _body.position.lerp(_t_body, blend)
	_body.rotation = _body.rotation.lerp(_t_body_rot, blend)
	_head.rotation = _head.rotation.lerp(_t_head_rot, blend)
	_right.position = _right.position.lerp(_t_right, blend)
	_right.rotation = _mix_angles(_right.rotation, _t_right_rot, blend)
	_left.position = _left.position.lerp(_t_left, blend)
	_left.rotation = _mix_angles(_left.rotation, _t_left_rot, blend)
	_foot_right.position = _foot_right.position.lerp(_t_foot_right, blend)
	_foot_left.position = _foot_left.position.lerp(_t_foot_left, blend)
	_tick_face(delta)


func _mix_angles(from: Vector3, to: Vector3, weight: float) -> Vector3:
	return Vector3(lerp_angle(from.x, to.x, weight), lerp_angle(from.y, to.y, weight), lerp_angle(from.z, to.z, weight))


func _tick_face(delta: float) -> void:
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(1.8, 4.5)
	_eyes.scale.y = 0.12 if _blink < 0.1 or _anim == &"ko" else 1.0
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			for part in _parts:
				part.material_overlay = null
	if _telegraph_left > 0.0:
		_telegraph_left -= delta
		var t := 1.0 - _telegraph_left / _telegraph_total
		_telegraph.scale = Vector3.ONE * lerpf(1.5, 0.5, t)
		_telegraph.visible = _telegraph_left > 0.0


func _solve() -> void:
	var p := clampf(_anim_time / _anim_length, 0.0, 1.0)
	var bob := sin(_time * 2.6) * 0.025
	var foot_x: float = 0.18 * data.girth
	_stiffness = 14.0
	_t_body = Vector3(0, bob, 0)
	_t_body_rot = Vector3.ZERO
	_t_head_rot = Vector3(0, 0, sin(_time * 1.7) * 0.04)
	_t_right = REST_RIGHT + Vector3(0.0, bob * 1.6, 0.0)
	_t_right_rot = Vector3(0.75, 0.15, 0.0)
	_t_left = REST_LEFT + Vector3(0.0, bob * 1.6, 0.0)
	_t_left_rot = Vector3(0.75, -0.15, 0.0)
	_t_foot_right = Vector3(foot_x, 0, 0)
	_t_foot_left = Vector3(-foot_x, 0, 0)
	_walk_cycle(foot_x)
	match _anim:
		&"slash_right": _sweep(p, 125.0, -75.0)
		&"slash_left": _sweep(p, -105.0, 95.0)
		&"overhead": _chop(p)
		&"thrust": _thrust(p, true)
		&"punch_right": _thrust(p, true)
		&"punch_left": _thrust(p, false)
		&"uppercut": _uppercut(p)
		&"cross": _cross(p)
		&"whirl": _whirl(p)
		&"windup": _windup()
		&"slam": _slam()
		&"block": _guard()
		&"dodge": _tumble(p)
		&"hurt": _flinch(p)
		&"stunned": _dizzy()
		&"cast": _cast()
		&"channel": _channel()
		&"cheer": _cheer()
		&"ko": _collapse(p)
	if _anim != &"whirl" and _anim != &"dodge" and _anim != &"ko":
		_spinner.rotation = Vector3.ZERO
		_spinner.position = Vector3.ZERO


func _walk_cycle(foot_x: float) -> void:
	if airborne:
		_t_foot_right = Vector3(foot_x, 0.2, 0.12)
		_t_foot_left = Vector3(-foot_x, 0.1, -0.16)
		_t_body_rot.x = -0.12
		_t_right += Vector3(0.12, 0.28, 0)
		_t_left += Vector3(-0.12, 0.28, 0)
	elif stride > 0.05:
		var s := sin(_walk) * stride
		var c := cos(_walk) * stride
		_t_foot_right = Vector3(foot_x, maxf(0.0, c) * 0.22, -s * 0.34)
		_t_foot_left = Vector3(-foot_x, maxf(0.0, -c) * 0.22, s * 0.34)
		_t_body = Vector3(0, absf(c) * 0.07, 0)
		_t_body_rot = Vector3(-0.2 * stride, s * 0.12, s * 0.05)
		_t_head_rot.x = 0.1 * stride
		_t_right += Vector3(0, 0, s * 0.26)
		_t_left += Vector3(0, 0, -s * 0.26)
		_t_right_rot.x = 0.45
		_t_left_rot.x = 0.45
		_stiffness = 22.0


func _sweep(p: float, from: float, to: float) -> void:
	var degrees: float
	if p < STRIKE_FROM:
		degrees = lerpf(30.0, from, ease(p / STRIKE_FROM, 0.4))
	elif p < STRIKE_TO:
		degrees = lerpf(from, to, ease((p - STRIKE_FROM) / (STRIKE_TO - STRIKE_FROM), 0.45))
		_show_swoosh(to < from)
	else:
		degrees = lerpf(to, to * 0.45, (p - STRIKE_TO) / (1.0 - STRIKE_TO))
	var angle := deg_to_rad(degrees)
	_stiffness = 45.0
	_t_right = Vector3(sin(angle) * 0.66, 0.76, -cos(angle) * 0.66)
	_t_right_rot = Vector3(0, -angle, 0)
	_t_body_rot = Vector3(-0.1, -angle * 0.3, 0)
	_t_left = Vector3(-0.42, 0.66, 0.2)
	if WeaponBuilder.is_paired(data.weapon):
		_t_left = Vector3(sin(angle - 0.7) * 0.6, 0.66, -cos(angle - 0.7) * 0.6)
		_t_left_rot = Vector3(0, -angle + 0.7, 0)


func _chop(p: float) -> void:
	_stiffness = 42.0
	var angle: float
	if p < STRIKE_FROM:
		angle = lerpf(0.6, 2.3, ease(p / STRIKE_FROM, 0.4))
	elif p < STRIKE_TO:
		angle = lerpf(2.3, -0.45, ease((p - STRIKE_FROM) / (STRIKE_TO - STRIKE_FROM), 0.5))
		_show_swoosh(true)
	else:
		angle = lerpf(-0.45, 0.3, (p - STRIKE_TO) / (1.0 - STRIKE_TO))
	_t_right = Vector3(0.12, 1.0 + sin(angle) * 0.62, -cos(angle) * 0.62)
	_t_left = _t_right + Vector3(-0.22, -0.06, 0.12)
	_t_right_rot = Vector3(angle, 0, 0)
	_t_left_rot = Vector3(angle, 0, 0)
	_t_body_rot = Vector3(angle * 0.16 - 0.12, 0, 0)
	_t_body.y = maxf(0.0, sin(p * PI)) * 0.12


func _thrust(p: float, right: bool) -> void:
	_stiffness = 48.0
	var push := -0.1
	if p < STRIKE_FROM:
		push = lerpf(0.0, 0.42, ease(p / STRIKE_FROM, 0.4))
	elif p < STRIKE_TO:
		push = lerpf(0.42, -1.0, ease((p - STRIKE_FROM) / (STRIKE_TO - STRIKE_FROM), 0.35))
		_show_swoosh(right)
	else:
		push = lerpf(-1.0, -0.2, (p - STRIKE_TO) / (1.0 - STRIKE_TO))
	var hand := Vector3(0.2 if right else -0.2, 0.8, push)
	var guard := Vector3(-0.32 if right else 0.32, 0.86, -0.32)
	_t_right = hand if right else guard
	_t_left = guard if right else hand
	_t_right_rot = Vector3.ZERO
	_t_left_rot = Vector3.ZERO
	_t_body_rot = Vector3(-0.15, (0.35 if right else -0.35) * -push, 0)


func _uppercut(p: float) -> void:
	_stiffness = 45.0
	var t := clampf((p - STRIKE_FROM) / (STRIKE_TO - STRIKE_FROM), 0.0, 1.0)
	_t_right = Vector3(0.2, lerpf(0.35, 1.5, ease(t, 0.4)), lerpf(0.1, -0.6, t))
	_t_right_rot = Vector3(lerpf(-0.4, 1.4, t), 0, 0)
	_t_body.y = sin(clampf(p * 1.2, 0.0, 1.0) * PI) * 0.3
	_t_body_rot = Vector3(0.2 * t, 0.5 * t, 0)
	if t > 0.0:
		_show_swoosh(true)


func _cross(p: float) -> void:
	_stiffness = 45.0
	var t := clampf((p - STRIKE_FROM) / (STRIKE_TO - STRIKE_FROM), 0.0, 1.0)
	var angle := lerpf(2.1, -0.9, ease(t, 0.45))
	_t_right = Vector3(sin(angle) * 0.66, 0.82, -cos(angle) * 0.66)
	_t_right_rot = Vector3(0, -angle, 0)
	_t_left = Vector3(-sin(angle) * 0.66, 0.7, -cos(angle) * 0.66)
	_t_left_rot = Vector3(0, angle, 0)
	_t_body_rot.x = -0.25 * t
	if t > 0.0:
		_show_swoosh(true)


func _whirl(p: float) -> void:
	_stiffness = 40.0
	_t_right = Vector3(0.68, 0.78, 0)
	_t_right_rot = Vector3(0, -PI * 0.5, 0)
	_t_left = Vector3(-0.6, 0.78, 0)
	_t_left_rot = Vector3(0, PI * 0.5, 0)
	var t := clampf((p - STRIKE_FROM * 0.6) / (STRIKE_TO + 0.1 - STRIKE_FROM * 0.6), 0.0, 1.0)
	_spinner.rotation.y = ease(t, 0.6) * TAU
	if t > 0.15:
		_show_swoosh(true)


func _windup() -> void:
	_stiffness = 12.0
	var shake := sin(_time * 46.0) * 0.025
	_t_right = Vector3(0.62 + shake, 1.15, 0.36)
	_t_right_rot = Vector3(1.5, -0.7, 0)
	_t_left = Vector3(-0.36, 0.8, -0.38)
	_t_body_rot = Vector3(0.16, -0.45, 0)


func _slam() -> void:
	_stiffness = 30.0
	_t_right = Vector3(0.16, 0.5, -0.55)
	_t_left = Vector3(-0.16, 0.5, -0.55)
	_t_right_rot = Vector3(-1.1, 0, 0)
	_t_left_rot = Vector3(-1.1, 0, 0)
	_t_body_rot = Vector3(-0.6, 0, 0)


func _guard() -> void:
	_stiffness = 34.0
	_t_right = Vector3(0.24, 0.92, -0.5)
	_t_right_rot = Vector3(0.5, 1.25, 0.2)
	_t_left = Vector3(-0.28, 0.84, -0.48)
	_t_left_rot = Vector3(0.4, -1.0, 0)
	_t_body = Vector3(0, -0.07, 0)
	_t_head_rot.x = -0.18


func _tumble(p: float) -> void:
	_stiffness = 30.0
	_t_right = Vector3(0.3, 0.6, -0.25)
	_t_left = Vector3(-0.3, 0.6, -0.25)
	# Roll around the middle of the body rather than the feet.
	var angle := -ease(p, 0.7) * TAU
	var middle := Vector3(0, 0.85 * data.scale, 0)
	_spinner.rotation = Vector3(angle, 0, 0)
	_spinner.position = middle - Basis(Vector3.RIGHT, angle) * middle
	_spinner.position.y -= sin(p * PI) * 0.35


func _flinch(p: float) -> void:
	_stiffness = 36.0
	var kick := 1.0 - p
	_t_body_rot = Vector3(0.45 * kick, 0.25 * kick, 0)
	_t_head_rot = Vector3(0.35 * kick, 0, 0.3 * kick)
	_t_right = REST_RIGHT + Vector3(0.16, 0.2, 0.2) * kick
	_t_left = REST_LEFT + Vector3(-0.16, 0.2, 0.2) * kick


func _dizzy() -> void:
	_t_head_rot = Vector3(sin(_time * 5.0) * 0.25, 0, cos(_time * 5.0) * 0.25)
	_t_right = REST_RIGHT + Vector3(0, -0.22, 0)
	_t_left = REST_LEFT + Vector3(0, -0.22, 0)
	_t_right_rot = Vector3(-0.8, 0, 0)


func _cast() -> void:
	_stiffness = 20.0
	var lift := sin(_time * 9.0) * 0.05
	_t_right = Vector3(0.52, 1.75 + lift, -0.1)
	_t_left = Vector3(-0.52, 1.75 - lift, -0.1)
	_t_right_rot = Vector3(1.4, 0, 0)
	_t_left_rot = Vector3(1.4, 0, 0)
	_t_body = Vector3(0, 0.25, 0)
	_t_body_rot.x = 0.15


func _channel() -> void:
	_stiffness = 24.0
	var shake := sin(_time * 40.0) * 0.02
	_t_right = Vector3(0.2 + shake, 0.95, -0.72)
	_t_left = Vector3(-0.2 + shake, 0.95, -0.72)
	_t_right_rot = Vector3.ZERO
	_t_left_rot = Vector3.ZERO
	_t_body_rot.x = 0.12


func _cheer() -> void:
	var hop := absf(sin(_time * 6.0))
	_t_body = Vector3(0, hop * 0.24, 0)
	_t_right = Vector3(0.45, 1.6 + hop * 0.2, -0.1)
	_t_right_rot = Vector3(1.4, 0, 0)
	_t_left = Vector3(-0.45, 1.35 + hop * 0.2, -0.1)
	_t_foot_right.y = hop * 0.2
	_t_foot_left.y = hop * 0.2


func _collapse(p: float) -> void:
	_stiffness = 18.0
	_spinner.rotation = Vector3(ease(minf(1.0, p * 1.6), 0.5) * 1.45, 0, 0)
	_spinner.position = Vector3(0, sin(minf(1.0, p * 1.6) * PI) * 0.4, 0)
	_t_right = Vector3(0.75, 0.6, 0.2)
	_t_left = Vector3(-0.75, 0.6, 0.2)
	if p > 0.7:
		_spinner.scale = Vector3.ONE * data.scale * maxf(0.01, 1.0 - (p - 0.7) / 0.3)


func _show_swoosh(leftwards: bool) -> void:
	if _swooshed:
		return
	_swooshed = true
	_swoosh.visible = true
	_swoosh.scale = Vector3(-1.0 if leftwards else 1.0, 1.0, 1.0)
	_swoosh.rotation.y = 0.5 if leftwards else -0.5
	_swoosh_material.albedo_color = Color(glow.lightened(0.25), 0.9)
	var tween := create_tween().set_parallel()
	tween.tween_property(_swoosh, "rotation:y", -0.4 if leftwards else 0.4, 0.16)
	tween.tween_property(_swoosh_material, "albedo_color:a", 0.0, 0.18).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void: _swoosh.visible = false)
