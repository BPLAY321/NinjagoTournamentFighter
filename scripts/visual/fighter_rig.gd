class_name FighterRig
extends Node3D
## An anime fighter built and animated entirely in code. AnimeBody sculpts the skinned mesh,
## WeaponForge the weapons; this script poses the skeleton with two-bone IK towards the hands
## and feet, swings capes, skirts and tails, and draws the weapon trail.
## The rig faces -Z. One unit is one metre and a scale-1 fighter is about 1.8 m tall.

const REST_RIGHT := Vector3(0.30, 0.84, -0.14)
const REST_LEFT := Vector3(-0.30, 0.84, -0.12)
const STRIKE_FROM := 0.28
const STRIKE_TO := 0.6
const UPPER_ARM := 0.255
const FOREARM := 0.250
const THIGH := 0.39 * AnimeFigure.LEGS
const SHIN := 0.37 * AnimeFigure.LEGS
## Poses are written for the figure's plain measurements; this is how much higher its shoulders are.
const RAISE := Vector3(0, AnimeFigure.LIFT, 0)

## The animation of each blow, per weapon model. As long as the combo in MoveSet.
const COMBOS: Dictionary = {
	&"katana": [&"slash_right", &"slash_left", &"overhead"],
	&"vorpal": [&"slash_right", &"thrust", &"whirl"],
	&"sabre": [&"slash_left", &"slash_right", &"thrust"],
	&"scythe": [&"slash_right", &"slash_left", &"whirl"],
	&"greatsword": [&"slash_right", &"slash_left", &"overhead"],
	&"halberd": [&"slash_right", &"thrust", &"overhead"],
	&"hammer": [&"slash_right", &"slash_left", &"overhead"],
	&"twin_blades": [&"slash_right", &"slash_left", &"cross"],
	&"claws": [&"cross", &"slash_left", &"uppercut"],
	&"rapier_flintlock": [&"thrust", &"thrust", &"shoot_left"],
	&"pistols": [&"shoot_right", &"shoot_left", &"shoot_both"],
	&"rifle": [&"aim", &"aim", &"aim"],
	&"bow": [&"draw", &"draw", &"draw"],
	&"cards": [&"toss_right", &"toss_left", &"cross"],
	&"staff": [&"conjure", &"conjure", &"overhead"],
	&"mirror": [&"conjure", &"slash_left", &"raise"],
	&"lantern": [&"conjure", &"slash_left", &"raise"],
	&"fan": [&"slash_right", &"slash_left", &"whirl"],
	&"gauntlets": [&"punch_right", &"kick", &"uppercut", &"pound"],
	&"beast_claws": [&"slash_right", &"slash_left", &"uppercut", &"pound"],
	&"piledrivers": [&"punch_right", &"punch_left", &"uppercut", &"pound"],
	&"wind_gauntlets": [&"punch_left", &"kick", &"uppercut", &"pound"],
	&"nunchaku": [&"flurry", &"whip", &"flurry_back", &"cyclone"],
	&"chain_flail": [&"flurry", &"whip", &"flurry_back", &"cyclone"],
	&"braid_flail": [&"whip", &"flurry", &"flurry_back", &"cyclone"],
	&"anchor_chain": [&"flurry_back", &"whip", &"flurry", &"cyclone"],
	&"trident": [&"stab", &"stab_low", &"pole_sweep", &"lance_charge"],
	&"lance": [&"stab", &"stab_low", &"pole_sweep", &"lance_charge"],
	&"spear": [&"stab_low", &"stab", &"pole_sweep", &"lance_charge"],
}
## Swung with both hands on the shaft.
const TWO_HANDED: Array[StringName] = [&"scythe", &"greatsword", &"halberd", &"hammer", &"staff", &"trident", &"lance", &"spear"]
const FISTS: Array[StringName] = [&"gauntlets", &"claws", &"beast_claws", &"piledrivers", &"wind_gauntlets"]
## Animations that turn the whole body round.
const SPINS: Array[StringName] = [&"whirl", &"cyclone", &"kick", &"dodge", &"ko"]
const SWINGS: Array[StringName] = [
	&"slash_right", &"slash_left", &"overhead", &"thrust", &"punch_right", &"punch_left",
	&"uppercut", &"cross", &"whirl", &"toss_right", &"toss_left", &"kick", &"pound", &"flurry",
	&"flurry_back", &"whip", &"cyclone", &"stab", &"stab_low", &"pole_sweep", &"lance_charge",
]
## Swings that keep cutting almost to the end, and so leave a longer trail.
const LONG_SWINGS: Array[StringName] = [&"flurry", &"flurry_back", &"cyclone", &"lance_charge"]
## Blows that run along the weapon, so a ribbon behind the edge would show nothing.
const THRUSTS: Array[StringName] = [&"thrust", &"stab", &"stab_low", &"lance_charge", &"punch_right", &"punch_left"]

var data: CharacterData
var glow: Color
## 0 to 1: how fast the fighter is running, drives the walk cycle.
var stride: float = 0.0
var airborne: bool = false

var _spinner: Node3D
var _bones: Skeleton3D
var _face: MeshInstance3D
var _right: Node3D
var _left: Node3D
var _telegraph: MeshInstance3D
var _parts: Array[GeometryInstance3D] = []
var _trails: Array[WeaponTrail] = []
var _sparks: Array[GPUParticles3D] = []
var _model: StringName = &"katana"
var _span := Vector2(0.3, 1.1)
var _chains: Array[ChainWeapon] = []
var _rush: MeshInstance3D
var _rush_tone: ShaderMaterial
var _ghosts_left: float = 0.0
var _ghost_wait: float = 0.0

var _orbiters: Array[MeshInstance3D] = []

var _anim: StringName = &"idle"
var _anim_time: float = 0.0
var _anim_length: float = 1.0
var _time: float = 0.0
var _walk: float = 0.0
var _flash_left: float = 0.0
var _telegraph_left: float = 0.0
var _telegraph_total: float = 1.0
var _blink: float = 2.0
var _shrink: float = 1.0

# Current pose, eased towards the targets below.
var _hips := Vector3.ZERO
var _hips_rot := Vector3.ZERO
var _chest_rot := Vector3.ZERO
var _head_rot := Vector3.ZERO
var _foot_right := Vector3(0.10, 0, 0)
var _foot_left := Vector3(-0.10, 0, 0)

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

# Cloth: how far capes and tails lag behind the body.
var _last_at := Vector3.ZERO
var _drag := Vector3.ZERO
var _sway := Vector3.ZERO
## The same, a moment later: what the tips of hair and coat-tails still follow.
var _late := Vector3.ZERO
var _hands: Array[MeshInstance3D] = []
## The single parent of every hair piece, sitting where the head is.
var _hair_anchor: Node3D


## Sculpts a fighter ahead of time, so that nothing stutters when they walk in later. Takes a
## moment: only call it while nothing moves. (Not from another thread: that crashes in 4.3.)
static func prepare(character: CharacterData) -> void:
	if character == null:
		return
	var look := character.look if character.look != null else FighterLook.new()
	var glow := ElementLibrary.color(character.element)
	var crest := Factions.emblem(character.faction)
	AnimeBody.body("%s:everyday" % character.id, look, glow, crest)
	AnimeBody.hair_mesh("%s:everyday" % character.id, look, glow, crest)


func build(character: CharacterData, suit: SuitData = null) -> void:
	data = character
	for child in get_children():
		child.free()
	_parts.clear()
	_trails.clear()
	_sparks.clear()
	_orbiters.clear()
	_chains.clear()
	_hands.clear()
	_ghosts_left = 0.0
	glow = ElementLibrary.color(character.element)
	_model = character.weapon_model
	_time = randf() * 10.0
	_shrink = 1.0
	var look := character.look if character.look != null else FighterLook.new()
	var suit_id := "everyday"
	if suit != null:
		suit_id = suit.id
		look = suit.dress(look)
	var key := "%s:%s" % [character.id, suit_id]

	_spinner = MeshKit.pivot(self, "Spinner")
	_spinner.scale = Vector3.ONE * character.scale
	_bones = AnimeBody.skeleton()
	_bones.name = "Bones"
	_spinner.add_child(_bones)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = AnimeBody.body(key, look, glow, Factions.emblem(character.faction))
	body.skin = AnimeBody.skin()
	_bones.add_child(body)
	body.skeleton = NodePath("..")
	body.extra_cull_margin = 1.0
	_parts.append(body)
	# Every strand of hair lives here and nowhere else, hung off the head rather than the body.
	_hair_anchor = MeshKit.pivot(_bones, "HeadHairAnchor")
	_hair_anchor.position = AnimeFigure.head_center()
	var hair := MeshInstance3D.new()
	hair.name = "Hair"
	hair.mesh = AnimeBody.hair_mesh(key, look, glow, Factions.emblem(character.faction))
	hair.skin = AnimeBody.skin()
	hair.position = -AnimeFigure.head_center()
	hair.extra_cull_margin = 1.0
	_hair_anchor.add_child(hair)
	hair.skeleton = hair.get_path_to(_bones)
	_parts.append(hair)
	_face = MeshInstance3D.new()
	_face.name = "Face"
	_face.mesh = AnimeBody.face(key, look)
	_spinner.add_child(_face)
	_parts.append(_face)

	_right = _make_hand("RightHand", look, 1.0)
	_left = _make_hand("LeftHand", look, -1.0)
	_right.position = REST_RIGHT + RAISE
	_left.position = REST_LEFT + RAISE
	for part in _parts:
		part.set_instance_shader_parameter(&"trim_color", look.metal)
	if look.floating != &"":
		for i in 5:
			var prop := MeshInstance3D.new()
			prop.mesh = WeaponForge.floater(look.floating, look.main, glow)
			prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_spinner.add_child(prop)
			_parts.append(prop)
			_orbiters.append(prop)
	_rush_tone = ShaderMaterial.new()
	_rush_tone.shader = preload("res://shaders/thrust.gdshader")
	_rush_tone.set_shader_parameter("tint", glow.lightened(0.2))
	_rush = MeshInstance3D.new()
	_rush.mesh = Vfx.spindle()
	_rush.material_override = _rush_tone
	_rush.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rush.visible = false
	_spinner.add_child(_rush)
	_telegraph = MeshKit.halo(_spinner, Color(1.0, 0.25, 0.15, 0.9), 1.9, AnimeFigure.head_center())
	_telegraph.visible = false
	_last_at = global_position if is_inside_tree() else Vector3.ZERO
	_anim = &"idle"
	_solve()
	_apply(1.0)


func _make_hand(node_name: String, look: FighterLook, side: float) -> Node3D:
	var hand := MeshKit.pivot(_spinner, node_name)
	var kind := &"bare"
	for piece: String in ["gloves", "coat", "tattered_coat"]:
		if look.outfit.has(piece):
			kind = &"glove"
	for piece: String in ["bracers", "armor", "lamellar", "crest_pauldron"]:
		if look.outfit.has(piece):
			kind = &"steel"
	var gripping := WeaponForge.in_hand(_model, side) or _model in FISTS
	var key := "%s:%s:%d:%s:%s:%s" % [kind, gripping, int(side), look.skin.to_html(), look.second.to_html(), look.metal.to_html()]
	if not _hand_meshes.has(key):
		_hand_meshes[key] = AnimeFigure.hand_mesh(kind, gripping, side, look.skin, look.second.lerp(Color("5a3524"), 0.18), look.metal)
	var fingers := MeshInstance3D.new()
	fingers.name = "Fingers"
	fingers.mesh = _hand_meshes[key]
	fingers.set_meta(&"gripping", gripping)
	hand.add_child(fingers)
	_hands.append(fingers)
	_parts.append(fingers)
	if WeaponForge.in_hand(_model, side):
		var info := WeaponForge.info(_model)
		var size: float = info.get("size", 1.0)
		var weapon := MeshInstance3D.new()
		weapon.name = "Weapon"
		weapon.mesh = WeaponForge.mesh(_model, side, look.main, look.metal, glow)
		weapon.scale = Vector3.ONE * size
		hand.add_child(weapon)
		_parts.append(weapon)
		_span = Vector2(info["base"], info["tip"])
		var links := WeaponForge.chain(_model, look.main, look.metal, glow)
		if not links.is_empty():
			var chain := ChainWeapon.new()
			add_child(chain)
			chain.setup(hand, float(info["grip"]), links, data.scale)
			_parts.append_array(chain.parts())
			_chains.append(chain)
		var trail := WeaponTrail.new()
		trail.setup(glow)
		add_child(trail)
		trail.set_meta(&"hand", hand)
		_trails.append(trail)
		# Minions come in crowds, so only named fighters shed sparks.
		if data.role != CharacterData.Role.MINION:
			_sparks.append(Vfx.weapon_sparks(hand, data.element, Vector3(0, 0, -_span.y * 0.85)))
	return hand


static var _hand_meshes: Dictionary = {}


static func clear() -> void:
	_hand_meshes.clear()


func play(anim: StringName, length: float = 1.0) -> void:
	_anim = anim
	_anim_time = 0.0
	_anim_length = maxf(length, 0.05)


func play_attack(step: int, length: float) -> void:
	var swings: Array = COMBOS.get(_model, COMBOS[&"katana"])
	play(swings[step % swings.size()], length)


func current() -> StringName:
	return _anim


func flash() -> void:
	_flash_left = 0.09
	_set_flash(0.75)


func _set_flash(amount: float) -> void:
	for part in _parts:
		part.set_instance_shader_parameter(&"flash", amount)


## Tints the rim light, used while a fighter is charged up.
func set_aura(color: Color, amount: float) -> void:
	for part in _parts:
		part.set_instance_shader_parameter(&"aura_color", Color(color, amount))


## Leaves translucent copies behind for a moment, while dashing.
func leave_afterimages(seconds: float) -> void:
	_ghosts_left = seconds
	_ghost_wait = 0.0


func _tick_ghosts(delta: float) -> void:
	if _ghosts_left <= 0.0:
		return
	_ghosts_left -= delta
	_ghost_wait -= delta
	if _ghost_wait > 0.0 or not is_visible_in_tree():
		return
	_ghost_wait = 0.075 if Game.is_high_quality() else 0.14
	var tone := ShaderMaterial.new()
	tone.shader = preload("res://shaders/ghost.gdshader")
	tone.set_shader_parameter("tint", glow.lightened(0.15))
	var ghost := Node3D.new()
	ghost.top_level = true
	add_child(ghost)
	ghost.global_transform = _spinner.global_transform
	var bones := AnimeBody.skeleton()
	ghost.add_child(bones)
	for bone in bones.get_bone_count():
		bones.set_bone_pose_position(bone, _bones.get_bone_pose_position(bone))
		bones.set_bone_pose_rotation(bone, _bones.get_bone_pose_rotation(bone))
	var body := MeshInstance3D.new()
	body.mesh = (_bones.get_node(^"Body") as MeshInstance3D).mesh
	body.skin = AnimeBody.skin()
	body.material_override = tone
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bones.add_child(body)
	body.skeleton = NodePath("..")
	var hair_node := _bones.get_node_or_null(^"HeadHairAnchor/Hair") as MeshInstance3D
	if hair_node != null and hair_node.mesh != null:
		var hair := MeshInstance3D.new()
		hair.mesh = hair_node.mesh
		hair.skin = AnimeBody.skin()
		hair.material_override = tone
		hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bones.add_child(hair)
		hair.skeleton = NodePath("..")
	for hand: Node3D in [_right, _left]:
		var weapon := hand.get_node_or_null(^"Weapon") as MeshInstance3D
		if weapon != null:
			var copy := MeshInstance3D.new()
			copy.mesh = weapon.mesh
			copy.material_override = tone
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ghost.add_child(copy)
			copy.transform = hand.transform * weapon.transform
	var tween := ghost.create_tween()
	tween.tween_method(func(t: float) -> void: tone.set_shader_parameter("strength", t), 0.62, 0.0, 0.30)
	tween.tween_callback(ghost.queue_free)


## A red pulse around the head that says "I am about to hit you".
func telegraph(seconds: float) -> void:
	_telegraph_left = seconds
	_telegraph_total = maxf(seconds, 0.05)
	_telegraph.visible = true


## Where hats, masks and hair effects are attached.
func hair_anchor() -> Node3D:
	return _hair_anchor


func head_position() -> Vector3:
	return _face.global_position + Vector3.UP * 0.3 * data.scale


func hand_position() -> Vector3:
	return _right.global_position


## Where shots and spells leave the weapon.
func muzzle(left_hand: bool = false) -> Vector3:
	var hand := _left if left_hand or not WeaponForge.in_hand(_model, 1.0) else _right
	return hand.global_transform * Vector3(0, 0, -_span.y * 0.9)


# --- Posing ------------------------------------------------------------------

func _process(delta: float) -> void:
	if data == null:
		return
	_time += delta
	_anim_time += delta
	_walk += delta * lerpf(6.0, 14.0, stride)
	_solve()
	_apply(1.0 - exp(-_stiffness * delta))
	_tick_cloth(delta)
	_tick_face(delta)
	_tick_chains(delta)
	_tick_trails(delta)
	_tick_orbit()
	_tick_ghosts(delta)


func _apply(blend: float) -> void:
	_hips = _hips.lerp(_t_body, blend)
	_hips_rot = _hips_rot.lerp(_t_body_rot * 0.35, blend)
	_chest_rot = _chest_rot.lerp(_t_body_rot * 0.85, blend)
	_head_rot = _head_rot.lerp(_t_head_rot - _t_body_rot * 0.75, blend)
	_foot_right = _foot_right.lerp(_t_foot_right, blend)
	_foot_left = _foot_left.lerp(_t_foot_left, blend)
	_right.position = _right.position.lerp(_t_right + RAISE, blend)
	_right.rotation = _mix_angles(_right.rotation, _t_right_rot, blend)
	_left.position = _left.position.lerp(_t_left + RAISE, blend)
	_left.rotation = _mix_angles(_left.rotation, _t_left_rot, blend)
	_pose_bones()


func _mix_angles(from: Vector3, to: Vector3, weight: float) -> Vector3:
	return Vector3(lerp_angle(from.x, to.x, weight), lerp_angle(from.y, to.y, weight), lerp_angle(from.z, to.z, weight))


func _rest(bone: int) -> Vector3:
	return AnimeFigure.rest(bone)


func _pose_bones() -> void:
	# Knees give a little, more when the hips drop or the feet are far apart.
	var spread := absf(_foot_right.z - _foot_left.z) * 0.10 + absf(_foot_right.x - _foot_left.x - 0.2) * 0.08
	var hips := Transform3D(Basis.from_euler(_hips_rot), _rest(AnimeBody.Bone.HIPS) + _hips - Vector3(0, 0.025 + spread, 0))
	_put(AnimeBody.Bone.HIPS, Transform3D.IDENTITY, hips)
	var chest := hips * Transform3D(Basis.from_euler(_chest_rot - _hips_rot), _rest(AnimeBody.Bone.CHEST) - _rest(AnimeBody.Bone.HIPS))
	_put(AnimeBody.Bone.CHEST, hips, chest)
	var head := chest * Transform3D(Basis.from_euler(_head_rot), _rest(AnimeBody.Bone.HEAD) - _rest(AnimeBody.Bone.CHEST))
	_put(AnimeBody.Bone.HEAD, chest, head)
	_face.transform = head * Transform3D(Basis.from_scale(Vector3.ONE * AnimeFigure.HEAD_SIZE), AnimeFigure.head_center() - _rest(AnimeBody.Bone.HEAD))
	_face.set_instance_shader_parameter(&"shut", 1.0 if _eyes_shut() else 0.0)
	_telegraph.position = head.origin + Vector3(0, 0.2, 0)
	for side: float in [1.0, -1.0]:
		_pose_arm(side, chest)
		_pose_leg(side, hips)
	_pose_cloth(hips, chest, head)


func _put(bone: int, parent: Transform3D, pose: Transform3D) -> void:
	var local := parent.affine_inverse() * pose
	_bones.set_bone_pose_position(bone, local.origin)
	_bones.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())


## Aims a bone that rests pointing straight down.
func _aim(from: Vector3, to: Vector3, hinge: Vector3) -> Transform3D:
	var down := (to - from).normalized()
	var side := hinge - down * hinge.dot(down)
	if side.length_squared() < 0.0001:
		side = Vector3.RIGHT
	side = side.normalized()
	return Transform3D(Basis(side, -down, side.cross(-down)).orthonormalized(), from)


## Middle joint of a two-bone limb, bent towards `pole`.
func _joint(from: Vector3, to: Vector3, upper: float, lower: float, pole: Vector3) -> Vector3:
	var span := to - from
	var length := clampf(span.length(), 0.02, upper + lower - 0.002)
	var along := span.normalized()
	var reach := (upper * upper - lower * lower + length * length) / (2.0 * length)
	var out := pole - along * pole.dot(along)
	out = out.normalized() if out.length_squared() > 0.0001 else Vector3.BACK
	return from + along * reach + out * sqrt(maxf(0.0, upper * upper - reach * reach))


func _pose_arm(side: float, chest: Transform3D) -> void:
	var upper := AnimeBody.Bone.ARM_R if side > 0.0 else AnimeBody.Bone.ARM_L
	var fore := AnimeBody.Bone.FOREARM_R if side > 0.0 else AnimeBody.Bone.FOREARM_L
	var hand := _right if side > 0.0 else _left
	var shoulder := chest * (_rest(upper) - _rest(AnimeBody.Bone.CHEST))
	# Hands never leave the arm, however far an animation throws them.
	var most := UPPER_ARM + FOREARM - 0.006
	var offset := hand.position - shoulder
	if offset.length() > most:
		hand.position = shoulder + offset.normalized() * most
	var elbow := _joint(shoulder, hand.position, UPPER_ARM, FOREARM, chest.basis * Vector3(0.55 * side, -0.75, 0.55))
	var hinge := chest.basis.x
	var top := _aim(shoulder, elbow, hinge)
	_put(upper, chest, top)
	# The forearm stops at the wrist; the hand itself fills the last few centimetres.
	_put(fore, top, _aim(elbow, hand.position, hinge))
	_pose_fingers(hand, side, elbow)


## Turns the hand round its weapon until the wrist meets the forearm.
func _pose_fingers(hand: Node3D, side: float, elbow: Vector3) -> void:
	var fingers := hand.get_node(^"Fingers") as MeshInstance3D
	var back := hand.basis.inverse() * (elbow - hand.position).normalized()
	if not fingers.get_meta(&"gripping"):
		# An empty hand simply carries on from the forearm, its back turned outwards.
		var out := hand.basis.inverse() * Vector3(side, 0.15, -0.25)
		var knuckles := (out - back * out.dot(back)).normalized()
		fingers.transform = Transform3D(Basis(knuckles * side, back, (knuckles * side).cross(back)), back * 0.036)
		return
	# Some of the bend along the weapon is taken by the wrist, the rest is turned away.
	var wrist := Vector3(back.x, back.y, back.z * 0.55)
	if Vector2(back.x, back.y).length() < 0.30:
		wrist += Vector3(0, 0.30, 0)
	wrist = wrist.normalized()
	var across := wrist.cross(Vector3.BACK).normalized()
	fingers.transform = Transform3D(Basis(across, wrist, across.cross(wrist)), Vector3.ZERO)


func _pose_leg(side: float, hips: Transform3D) -> void:
	var thigh := AnimeBody.Bone.THIGH_R if side > 0.0 else AnimeBody.Bone.THIGH_L
	var shin := AnimeBody.Bone.SHIN_R if side > 0.0 else AnimeBody.Bone.SHIN_L
	var foot := AnimeBody.Bone.FOOT_R if side > 0.0 else AnimeBody.Bone.FOOT_L
	var root := hips * (_rest(thigh) - _rest(AnimeBody.Bone.HIPS))
	var goal := (_foot_right if side > 0.0 else _foot_left) + Vector3(0, AnimeFigure.ANKLE, 0)
	var offset := goal - root
	if offset.length() > THIGH + SHIN - 0.004:
		goal = root + offset.normalized() * (THIGH + SHIN - 0.004)
	var knee := _joint(root, goal, THIGH, SHIN, Vector3(0.22 * side, 0.1, -1.0))
	var upper := _aim(root, knee, Vector3.RIGHT)
	var lower := _aim(knee, goal, Vector3.RIGHT)
	_put(thigh, hips, upper)
	_put(shin, upper, lower)
	var lift := clampf(goal.y - 0.08, 0.0, 0.3)
	_put(foot, lower, Transform3D(Basis.from_euler(Vector3(-lift * 2.2, -0.16 * side, 0)), goal))


func _pose_cloth(hips: Transform3D, chest: Transform3D, head: Transform3D) -> void:
	var wind := sin(_time * 2.1) * 0.05
	var flutter := sin(_time * 7.3) * 0.05 * clampf(_drag.length(), 0.0, 1.0)
	var back := clampf(_drag.z, -0.35, 1.0)
	_put(AnimeBody.Bone.CAPE, chest, chest * Transform3D(
		Basis.from_euler(Vector3(-0.05 - maxf(back, 0.0) * 0.48 - _drag.y * 0.30 + wind * 0.4 - _chest_rot.x, _drag.x * 0.2, _drag.x * 0.30)),
		_rest(AnimeBody.Bone.CAPE) - _rest(AnimeBody.Bone.CHEST)))
	var cape := _bones.get_bone_global_pose(AnimeBody.Bone.CAPE)
	_put(AnimeBody.Bone.CAPE_TIP, cape, cape * Transform3D(
		Basis.from_euler(Vector3(-maxf(back, 0.0) * 0.28 + wind + flutter, 0, _drag.x * 0.25)),
		_rest(AnimeBody.Bone.CAPE_TIP) - _rest(AnimeBody.Bone.CAPE)))
	# The skirt opens over whichever knee is raised.
	var forward := 0.05 + maxf(0.0, maxf(-_foot_right.z, -_foot_left.z)) * 1.15 + maxf(0.0, maxf(_foot_right.y, _foot_left.y)) * 0.8
	var behind := maxf(0.0, maxf(_foot_right.z, _foot_left.z)) * 0.9
	var lift := clampf(-_drag.y * 0.35, -0.1, 0.4)
	var turns := {
		AnimeBody.Bone.SKIRT_F: Vector3(forward + lift + minf(0.0, -back) * 0.25, 0, 0),
		AnimeBody.Bone.SKIRT_B: Vector3(-behind - lift - maxf(back, 0.0) * 0.5 + wind * 0.5, 0, 0),
		AnimeBody.Bone.SKIRT_R: Vector3(-back * 0.2, 0, 0.05 + lift + maxf(_drag.x, 0.0) * 0.4),
		AnimeBody.Bone.SKIRT_L: Vector3(-back * 0.2, 0, -0.05 - lift + minf(_drag.x, 0.0) * 0.4),
	}
	for bone: int in turns:
		_put(bone, hips, hips * Transform3D(Basis.from_euler(turns[bone]), _rest(bone) - _rest(AnimeBody.Bone.HIPS)))
	# Tips follow what the body did a moment ago, so every strand whips.
	var whip := _drag - _late
	var breeze := sin(_time * 1.7) * 0.030 + sin(_time * 2.9 + 1.0) * 0.016
	for side: float in [1.0, -1.0]:
		var tail := AnimeBody.Bone.TAIL_R if side > 0.0 else AnimeBody.Bone.TAIL_L
		var tail_tip := AnimeBody.Bone.TAIL_TIP_R if side > 0.0 else AnimeBody.Bone.TAIL_TIP_L
		_hang(tail, head, AnimeBody.Bone.HEAD, Vector3(-back * 0.7 - _head_rot.x + wind + flutter, 0, 0.06 * side + _drag.x * 0.4 - _drag.y * 0.25 * side))
		_hang(tail_tip, _global(tail), tail, Vector3(-_late.z * 0.45 + whip.z * 0.5 + breeze * 2.0, 0, _late.x * 0.35 - whip.y * 0.3 * side + breeze * side))
		# Temple locks brush against the cheek and swing out when the head turns.
		var lock := AnimeBody.Bone.LOCK_R if side > 0.0 else AnimeBody.Bone.LOCK_L
		_hang(lock, head, AnimeBody.Bone.HEAD, Vector3(clampf(-back * 0.45 - _head_rot.x * 0.8 + breeze, -0.55, 0.12), 0, clampf(_drag.x * 0.30 - _drag.y * 0.14 * side + breeze * 0.7 * side, -0.30 if side > 0.0 else -0.45, 0.45 if side > 0.0 else 0.30)))
		var coat := AnimeBody.Bone.COAT_R if side > 0.0 else AnimeBody.Bone.COAT_L
		var coat_tip := AnimeBody.Bone.COAT_TIP_R if side > 0.0 else AnimeBody.Bone.COAT_TIP_L
		var step := maxf(0.0, _foot_right.z if side > 0.0 else _foot_left.z)
		_hang(coat, hips, AnimeBody.Bone.HIPS, Vector3(-0.03 - step * 0.75 - maxf(back, 0.0) * 0.72 - lift + wind * 0.4 - _hips_rot.x, 0, 0.04 * side + _drag.x * 0.30 + lift * 0.3 * side))
		_hang(coat_tip, _global(coat), coat, Vector3(-_late.z * 0.42 + whip.z * 0.55 + breeze * 1.6 + flutter, 0, _late.x * 0.30 + breeze * side))
	_hang(AnimeBody.Bone.FRINGE, head, AnimeBody.Bone.HEAD, Vector3(clampf(back * 0.10 + breeze * 0.8 - _drag.y * 0.10, -0.10, 0.16), 0, clampf(_drag.x * 0.14 + breeze * 0.6, -0.14, 0.14)))
	var hair := AnimeBody.Bone.HAIR
	_hang(hair, head, AnimeBody.Bone.HEAD, Vector3(clampf(-maxf(back, 0.0) * 0.62 - _drag.y * 0.30 - _head_rot.x * 0.9 - _chest_rot.x * 0.8 + wind * 0.5, -1.2, 0.10), 0, _drag.x * 0.32 - _head_rot.z * 0.7))
	# Long hair and braids flow in a slow sinusoid wave, out of phase with the breeze.
	var wave := sin(_time * 2.6) * 0.055
	var swell := sin(_time * 2.6 + 1.3) * 0.045
	_hang(AnimeBody.Bone.HAIR_TIP, _global(hair), hair, Vector3(clampf(-_late.z * 0.40 + whip.z * 0.55 + breeze * 1.8 + flutter + swell, -0.9, 0.16), 0, _late.x * 0.30 + breeze * 0.8 + wave))


func _global(bone: int) -> Transform3D:
	return _bones.get_bone_global_pose(bone)


## Turns a hanging bone round its own root.
func _hang(bone: int, parent: Transform3D, parent_bone: int, turn: Vector3) -> void:
	_put(bone, parent, parent * Transform3D(Basis.from_euler(turn), _rest(bone) - _rest(parent_bone)))


func _tick_cloth(delta: float) -> void:
	if delta <= 0.0:
		return
	var moved := (global_position - _last_at) / delta
	_last_at = global_position
	if moved.length() > 40.0:
		moved = Vector3.ZERO
	# Local space: running forwards (-Z) pushes cloth towards +Z.
	var local := global_basis.inverse() * moved
	var target := Vector3(-local.x, -local.y, -local.z) / 8.0
	target.y = clampf(target.y, -1.0, 1.0)
	if _anim in [&"whirl", &"cyclone", &"dodge", &"pound"]:
		target += Vector3(0, -0.5, 0.6)
	_sway += (target.limit_length(1.4) - _drag) * delta * 70.0
	_sway *= exp(-9.0 * delta)
	_drag = (_drag + _sway * delta).limit_length(1.6)
	_late = _late.lerp(_drag, 1.0 - exp(-7.0 * delta))


func _eyes_shut() -> bool:
	return _blink < 0.1 or _anim in [&"ko", &"hurt"]


func _tick_face(delta: float) -> void:
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(1.8, 4.5)
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_set_flash(0.0)
	if _telegraph_left > 0.0:
		_telegraph_left -= delta
		var t := 1.0 - _telegraph_left / _telegraph_total
		_telegraph.scale = Vector3.ONE * lerpf(1.5, 0.5, t)
		_telegraph.visible = _telegraph_left > 0.0


## Floating props hang in a fan behind the shoulders and spin out during attacks.
func _tick_orbit() -> void:
	var active := 1.0 if _anim in SWINGS or _anim in [&"conjure", &"raise", &"cast", &"channel"] else 0.0
	for i in _orbiters.size():
		var turn := (i - 2) * 0.62 + sin(_time * 0.8) * 0.12
		var at := Vector3(sin(turn) * 0.62, 1.36 + cos(turn) * 0.34 + sin(_time * 2.0 + i * 1.3) * 0.035, 0.34)
		var spin := _time * 5.0 + TAU * i / 5.0
		var ring := Vector3(sin(spin) * 0.85, 1.05 + sin(spin * 2.0) * 0.12, -cos(spin) * 0.85)
		var prop := _orbiters[i]
		prop.position = prop.position.lerp(ring if active > 0.0 else at, 0.16)
		prop.rotation = Vector3(0.0, 0.0, -turn * 0.7) if active == 0.0 else Vector3(0.4, -spin, _time * 9.0)


func _rush_transform(out: Vector3, wide: float, long: float, at: Vector3) -> Transform3D:
	var side := out.cross(Vector3.UP).normalized()
	return Transform3D(Basis(side * wide, out * long, side.cross(out) * wide), at)


func _tick_chains(delta: float) -> void:
	if _chains.is_empty() or not is_inside_tree():
		return
	var pull := 0.0
	if _anim in SWINGS:
		var p := _anim_time / _anim_length
		pull = smoothstep(0.0, STRIKE_FROM * 0.6, p) * (1.0 - smoothstep(0.86, 1.0, p))
	elif _anim in [&"block", &"cast", &"channel"]:
		pull = 0.35
	for chain in _chains:
		chain.tension = pull
		chain.advance(delta, global_position.y if not airborne else -10.0)


func _tick_trails(delta: float) -> void:
	var p := _anim_time / _anim_length
	var until := 0.92 if _anim in LONG_SWINGS else STRIKE_TO + 0.12
	var swinging := _anim in SWINGS and p > STRIKE_FROM * 0.7 and p < until
	for spark in _sparks:
		if spark.emitting != swinging:
			spark.emitting = swinging
	for i in _trails.size():
		var trail := _trails[i]
		if swinging and is_inside_tree():
			var hand: Node3D = trail.get_meta(&"hand")
			if i < _chains.size():
				var end := _chains[i].tip()
				trail.feed(end[0], end[1])
			elif _anim == &"kick":
				if i == 0:
					var foot := _bones.global_transform * _bones.get_bone_global_pose(AnimeBody.Bone.FOOT_R)
					var knee := _bones.global_transform * _bones.get_bone_global_pose(AnimeBody.Bone.SHIN_R)
					trail.feed(knee.origin.lerp(foot.origin, 0.5), foot.origin + (foot.origin - knee.origin).normalized() * 0.12)
			else:
				trail.feed(hand.global_transform * Vector3(0, 0, -_span.x), hand.global_transform * Vector3(0, 0, -_span.y))
		trail.advance(delta)
	_rush.visible = _anim in THRUSTS and p > STRIKE_FROM and p < 0.92
	if _rush.visible:
		_rush_tone.set_shader_parameter("progress", smoothstep(STRIKE_FROM, 0.92, p))
		var fists := _anim in [&"punch_right", &"punch_left"]
		var hand := _left if _anim == &"punch_left" else _right
		var long := 0.9 if fists else 1.5
		var wide := 0.42 if fists else 0.34
		var out := -(hand.transform.basis.z.normalized())
		var at := hand.position + out * (_span.y - long * 0.30)
		_rush.transform = _rush_transform(out, wide, long, at)


# --- Animation ---------------------------------------------------------------

func _solve() -> void:
	var p := clampf(_anim_time / _anim_length, 0.0, 1.0)
	var breath := sin(_time * 2.4)
	_stiffness = 14.0
	_t_body = Vector3(0, breath * 0.008 - 0.02, 0)
	_t_body_rot = Vector3(breath * 0.02, 0, 0)
	_t_head_rot = Vector3(0, sin(_time * 0.7) * 0.08, sin(_time * 1.3) * 0.02)
	_t_foot_right = Vector3(0.14, 0, 0.07)
	_t_foot_left = Vector3(-0.13, 0, -0.08)
	_stance(breath)
	_walk_cycle()
	match _anim:
		&"slash_right": _sweep(p, 125.0, -75.0)
		&"slash_left": _sweep(p, -105.0, 95.0)
		&"overhead": _chop(p)
		&"thrust", &"punch_right": _thrust(p, true)
		&"punch_left": _thrust(p, false)
		&"uppercut": _uppercut(p)
		&"cross": _cross(p)
		&"whirl": _whirl(p)
		&"kick": _kick(p)
		&"pound": _pound(p)
		&"flurry": _flurry(p, 1.0)
		&"flurry_back": _flurry(p, -1.0)
		&"whip": _whip(p)
		&"cyclone": _cyclone(p)
		&"stab": _stab(p, 1.16)
		&"stab_low": _stab(p, 0.92)
		&"pole_sweep": _pole_sweep(p)
		&"lance_charge": _lance_charge(p)
		&"shoot_right": _shoot(p, true, false)
		&"shoot_left": _shoot(p, false, true)
		&"shoot_both": _shoot(p, true, true)
		&"aim": _aim_rifle(p)
		&"draw": _draw_bow(p)
		&"toss_right": _toss(p, 1.0)
		&"toss_left": _toss(p, -1.0)
		&"conjure": _conjure(p)
		&"raise": _raise(p)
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
		&"portrait":
			# Hands down so that nothing covers the face.
			_t_right = Vector3(0.30, 0.70, -0.05)
			_t_right_rot = Vector3(-1.2, 0, 0)
			_t_left = Vector3(-0.30, 0.70, -0.05)
			_t_left_rot = Vector3(-1.2, 0, 0)
			_t_body_rot = Vector3(0, 0.12, 0)
			_t_head_rot = Vector3(0.02, -0.10, -0.04)
	if not _anim in SPINS:
		_spinner.rotation = Vector3.ZERO
		_spinner.position = Vector3.ZERO
		_spinner.scale = Vector3.ONE * data.scale


## How each weapon is carried when nothing is happening.
func _stance(breath: float) -> void:
	var bob := Vector3(0, breath * 0.012, 0)
	_t_right = REST_RIGHT + bob
	_t_right_rot = Vector3(-0.35, -0.25, 0.0)
	_t_left = REST_LEFT + bob
	_t_left_rot = Vector3(-0.35, 0.25, 0.0)
	match _model:
		&"scythe", &"greatsword", &"halberd", &"hammer":
			# Over the shoulder, one hand low on the grip.
			_t_right = Vector3(0.26, 1.06, -0.20) + bob
			_t_right_rot = Vector3(2.15, -0.30, 0.15)
			_t_body_rot.y = -0.18
			if _model == &"greatsword":
				_t_right = Vector3(0.34, 0.78, 0.02) + bob
				_t_right_rot = Vector3(-0.55, 2.55, 0.0)
		&"trident", &"lance", &"spear":
			# Levelled across the body, both hands on the shaft.
			_t_right = Vector3(0.27, 0.90, 0.02) + bob
			_t_right_rot = Vector3(0.30, 0.42, 0.0)
			_t_left = _t_right + Basis.from_euler(_t_right_rot) * Vector3(-0.02, 0, -0.44)
			_t_left_rot = _t_right_rot
			_t_body_rot.y = -0.34
			_t_head_rot.y += 0.26
			_t_foot_left = Vector3(-0.12, 0, -0.17)
			_t_foot_right = Vector3(0.17, 0, 0.15)
		&"nunchaku", &"chain_flail", &"braid_flail", &"anchor_chain":
			_t_right = Vector3(0.36, 1.08, -0.20) + bob
			_t_right_rot = Vector3(-0.5, -0.45, 0.0)
			_t_left = Vector3(-0.26, 1.10, -0.30) + bob
			_t_left_rot = Vector3(0.5, -0.4, 0.0)
			_t_body_rot.y = 0.22
			_t_head_rot.y -= 0.18
			_t_foot_left = Vector3(-0.16, 0, -0.14)
			_t_foot_right = Vector3(0.17, 0, 0.12)
		&"staff":
			# Upright at the side like a banner.
			_t_right = Vector3(0.36, 0.98, -0.16) + bob
			_t_right_rot = Vector3(PI * 0.5 - 0.12, 0.0, 0.0)
		&"katana", &"sabre":
			_t_right = Vector3(0.24, 0.86, -0.24) + bob
			_t_right_rot = Vector3(-0.45, -0.55, 0.0)
			_t_body_rot.y = -0.22
		&"vorpal", &"rapier_flintlock":
			_t_right = Vector3(0.20, 0.98, -0.34) + bob
			_t_right_rot = Vector3(0.42, 0.18, 0.0)
			_t_left = Vector3(-0.30, 0.94, 0.04) + bob
			_t_body_rot.y = 0.30
			_t_head_rot.y -= 0.25
		&"pistols":
			_t_right = Vector3(0.26, 0.98, -0.26) + bob
			_t_right_rot = Vector3(0.95, -0.2, 0.0)
			_t_left = Vector3(-0.32, 0.80, -0.08) + bob
			_t_left_rot = Vector3(-0.75, 0.1, 0.0)
		&"rifle":
			_t_right = Vector3(0.24, 0.88, -0.14) + bob
			_t_right_rot = Vector3(0.12, 0.95, 0.0)
			_t_left = Vector3(-0.08, 0.96, -0.34) + bob
		&"bow":
			# Carried low at the hip, clear of the face.
			_t_left = Vector3(-0.36, 0.80, -0.10) + bob
			_t_left_rot = Vector3(0.95, 0.15, 0.35)
		&"mirror", &"cards", &"lantern", &"fan":
			_t_right = Vector3(0.34, 0.92, -0.26) + bob
			_t_right_rot = Vector3(0.85, -0.45, 0.0)
			_t_left = Vector3(-0.28, 0.96, -0.22) + bob
			_t_left_rot = Vector3(0.7, -0.2, 0.0)
		&"gauntlets", &"claws", &"beast_claws", &"piledrivers", &"wind_gauntlets":
			_t_right = Vector3(0.20, 1.04, -0.26) + bob
			_t_right_rot = Vector3(0.45, 0.2, 0.0)
			_t_left = Vector3(-0.17, 1.08, -0.36) + bob
			_t_left_rot = Vector3(0.45, -0.2, 0.0)
			_t_body.y -= 0.03


func _walk_cycle() -> void:
	if airborne:
		_t_foot_right = Vector3(0.12, 0.26, 0.10)
		_t_foot_left = Vector3(-0.12, 0.10, -0.12)
		_t_body_rot.x = -0.14
		_t_left += Vector3(-0.10, 0.18, 0)
	elif stride > 0.05:
		var s := sin(_walk) * stride
		var c := cos(_walk) * stride
		_t_foot_right = Vector3(0.09, maxf(0.0, c) * 0.24, -s * 0.40)
		_t_foot_left = Vector3(-0.09, maxf(0.0, -c) * 0.24, s * 0.40)
		_t_body = Vector3(0, absf(c) * 0.05 - 0.05 * stride, 0)
		_t_body_rot = Vector3(-0.30 * stride, s * 0.16, 0)
		_t_head_rot = Vector3(0.06 * stride, 0, 0)
		_t_right += Vector3(0, 0, s * 0.10)
		_t_left += Vector3(0, 0.02, -s * 0.22)
		_stiffness = 22.0


func _strike_time(p: float) -> float:
	return clampf((p - STRIKE_FROM) / (STRIKE_TO - STRIKE_FROM), 0.0, 1.0)


func _lunge(p: float, amount: float = 1.0) -> void:
	var t := _strike_time(p) * amount
	_t_foot_left = Vector3(-0.13, 0, -0.10 - 0.20 * t)
	_t_foot_right = Vector3(0.14, 0, 0.12 + 0.14 * t)
	_t_body.y = -0.03 - 0.05 * t


func _is_paired() -> bool:
	return _trails.size() > 1 and _model != &"rapier_flintlock"


func _sweep(p: float, from: float, to: float) -> void:
	var degrees: float
	if p < STRIKE_FROM:
		degrees = lerpf(30.0, from, ease(p / STRIKE_FROM, 0.4))
	elif p < STRIKE_TO:
		degrees = lerpf(from, to, ease(_strike_time(p), 0.45))
	else:
		degrees = lerpf(to, to * 0.45, (p - STRIKE_TO) / (1.0 - STRIKE_TO))
	var angle := deg_to_rad(degrees)
	_stiffness = 45.0
	_lunge(p)
	var height := lerpf(1.18, 0.92, _strike_time(p))
	_t_right = Vector3(sin(angle) * 0.46, height, -cos(angle) * 0.46)
	_t_right_rot = Vector3(-0.08, -angle * 1.05, 0)
	_t_body_rot = Vector3(-0.12, -angle * 0.36, 0)
	_t_head_rot = Vector3(0, 0, 0)
	_t_left = Vector3(-0.36, 0.92, 0.16)
	if _is_paired():
		_t_left = Vector3(sin(angle - 0.7) * 0.46, height - 0.10, -cos(angle - 0.7) * 0.46)
		_t_left_rot = Vector3(0, -angle + 0.7, 0)
	elif _model in TWO_HANDED:
		_t_left = _t_right + Vector3(sin(angle), 0, -cos(angle)) * 0.18


func _chop(p: float) -> void:
	_stiffness = 42.0
	var angle: float
	if p < STRIKE_FROM:
		angle = lerpf(0.6, 2.3, ease(p / STRIKE_FROM, 0.4))
	elif p < STRIKE_TO:
		angle = lerpf(2.3, -0.45, ease(_strike_time(p), 0.5))
	else:
		angle = lerpf(-0.45, 0.2, (p - STRIKE_TO) / (1.0 - STRIKE_TO))
	_lunge(p, 1.2)
	_t_right = Vector3(0.09, 1.26 + sin(angle) * 0.44, -cos(angle) * 0.44 - 0.04)
	_t_left = _t_right + Vector3(-0.10, -0.02, 0.05)
	_t_right_rot = Vector3(angle, 0, 0)
	_t_left_rot = Vector3(angle, 0, 0)
	_t_body_rot = Vector3(angle * 0.20 - 0.18, 0, 0)
	_t_body.y += maxf(0.0, sin(p * PI)) * 0.10


func _thrust(p: float, right: bool) -> void:
	_stiffness = 48.0
	_lunge(p, 1.5)
	var push := 0.0
	if p < STRIKE_FROM:
		push = lerpf(-0.10, 0.22, ease(p / STRIKE_FROM, 0.4))
	elif p < STRIKE_TO:
		push = lerpf(0.22, -0.62, ease(_strike_time(p), 0.35))
	else:
		push = lerpf(-0.62, -0.24, (p - STRIKE_TO) / (1.0 - STRIKE_TO))
	var side := 1.0 if right else -1.0
	var hand := Vector3(0.12 * side, 1.12, push)
	var guard := Vector3(-0.20 * side, 1.08, -0.16)
	if _model in TWO_HANDED:
		guard = hand + Vector3(-0.04, 0.0, -0.20)
	_t_right = hand if right else guard
	_t_left = guard if right else hand
	_t_right_rot = Vector3.ZERO
	_t_left_rot = Vector3.ZERO
	_t_body_rot = Vector3(-0.16, 0.60 * side * -push, 0)
	_t_head_rot = Vector3.ZERO


func _uppercut(p: float) -> void:
	_stiffness = 45.0
	var t := _strike_time(p)
	_t_right = Vector3(0.16, lerpf(0.80, 1.66, ease(t, 0.4)), lerpf(0.10, -0.34, t))
	_t_right_rot = Vector3(lerpf(-0.4, 1.35, t), 0, 0)
	_t_left = Vector3(-0.24, 0.98, -0.10)
	_t_body.y = sin(clampf(p * 1.2, 0.0, 1.0) * PI) * 0.26 - 0.08 * (1.0 - t)
	_t_body_rot = Vector3(0.22 * t - 0.2 * (1.0 - t), 0.55 * t, 0)
	_t_foot_left = Vector3(-0.12, _t_body.y * 0.6 + 0.12 * t, -0.16 * t)
	_t_foot_right = Vector3(0.12, maxf(0.0, _t_body.y) * 0.7, 0.10)


func _cross(p: float) -> void:
	_stiffness = 45.0
	_lunge(p, 1.3)
	var t := _strike_time(p)
	var angle := lerpf(2.1, -0.9, ease(t, 0.45))
	_t_right = Vector3(sin(angle) * 0.46, lerpf(1.35, 0.95, t), -cos(angle) * 0.46)
	_t_right_rot = Vector3(-0.2, -angle, 0)
	_t_left = Vector3(-sin(angle) * 0.46, lerpf(1.30, 0.88, t), -cos(angle) * 0.46)
	_t_left_rot = Vector3(-0.2, angle, 0)
	_t_body_rot.x = 0.12 - 0.38 * t


func _whirl(p: float) -> void:
	_stiffness = 40.0
	_t_right = Vector3(0.52, 1.10, -0.06)
	_t_right_rot = Vector3(0, -PI * 0.5, 0)
	_t_left = Vector3(-0.50, 1.10, 0)
	_t_left_rot = Vector3(0, PI * 0.5, 0)
	_t_foot_right = Vector3(0.15, 0, 0.12)
	_t_foot_left = Vector3(-0.08, 0.16, 0.02)
	var t := clampf((p - STRIKE_FROM * 0.6) / (STRIKE_TO + 0.1 - STRIKE_FROM * 0.6), 0.0, 1.0)
	_spinner.rotation.y = ease(t, 0.6) * TAU


## A roundhouse at chest height: the hips turn the leg through, the arms balance.
func _kick(p: float) -> void:
	_stiffness = 52.0
	var t := _strike_time(p)
	var lift := smoothstep(0.0, STRIKE_FROM, p) * (1.0 - smoothstep(STRIKE_TO + 0.08, 1.0, p))
	var angle := lerpf(2.0, -0.75, ease(t, 0.5))
	_t_foot_right = Vector3(0.12, 0, 0.12).lerp(Vector3(sin(angle) * 0.66, 0.92, -cos(angle) * 0.66), lift)
	_t_foot_left = Vector3(-0.05, 0, 0.02)
	_t_body_rot = Vector3(0.10 * lift, lerpf(-0.5, 0.65, t) * lift, 0.30 * lift)
	_t_head_rot = Vector3.ZERO
	_t_right = Vector3(0.38, 1.02, 0.10)
	_t_right_rot = Vector3(-0.4, -0.6, 0)
	_t_left = Vector3(-0.12, 1.22, -0.30)
	_t_left_rot = Vector3(0.8, -0.4, 0)
	_spinner.rotation = Vector3(0, lerpf(-0.35, 0.45, t) * lift, 0)
	_spinner.position = Vector3.ZERO


## Leaps, then drives both fists into the floor.
func _pound(p: float) -> void:
	_stiffness = 46.0
	var up := smoothstep(0.0, STRIKE_FROM * 0.9, p)
	var down := smoothstep(STRIKE_FROM, STRIKE_FROM + 0.14, p)
	var rise := smoothstep(0.78, 1.0, p)
	_t_body = Vector3(0, lerpf(0.42 * up, -0.34, down) * (1.0 - rise), 0)
	_t_body_rot = Vector3(lerpf(0.30 * up, -0.95, down) * (1.0 - rise), 0, 0)
	_t_head_rot = Vector3(-0.1, 0, 0)
	var high := Vector3(0.10, 1.98, 0.02)
	var low := Vector3(0.13, 0.22, -0.50)
	_t_right = high.lerp(low, down) if p < 0.78 else low.lerp(REST_RIGHT, rise)
	_t_left = _t_right * Vector3(-1, 1, 1)
	_t_right_rot = Vector3(lerpf(1.9, -1.2, down), 0, 0)
	_t_left_rot = _t_right_rot
	var tuck := up * (1.0 - down)
	_t_foot_right = Vector3(0.18, 0.40 * tuck, lerpf(0.05, 0.20, down))
	_t_foot_left = Vector3(-0.19, 0.46 * tuck, lerpf(-0.05, -0.16, down))


## The chain wheels round and round, over the head and past the feet.
func _flurry(p: float, way: float) -> void:
	_stiffness = 80.0
	var t := clampf((p - 0.10) / 0.82, 0.0, 1.0)
	var angle := way * (t * TAU * 3.0 + 0.6)
	var high := 1.42 + 0.16 * sin(t * TAU * 1.5)
	_t_right = Vector3(0.18 + sin(angle) * 0.16, high, -0.16 - cos(angle) * 0.16)
	_t_right_rot = Vector3(-0.10 + 0.22 * sin(t * TAU * 1.5), -angle, 0)
	_t_left = Vector3(-0.34, 1.12, -0.16)
	_t_left_rot = Vector3(0.6, 0.6, 0)
	_t_body_rot = Vector3(-0.08, sin(t * TAU * 3.0) * 0.30 * way, sin(t * TAU * 1.5) * 0.10)
	_t_head_rot = Vector3.ZERO
	_t_foot_left = Vector3(-0.16, 0, -0.16 - 0.08 * sin(t * PI))
	_t_foot_right = Vector3(0.17, 0, 0.14)
	_t_body.y = -0.05


func _whip(p: float) -> void:
	_stiffness = 60.0
	_lunge(p, 1.1)
	var t := _strike_time(p)
	var angle := lerpf(2.5, -1.9, ease(t, 0.5)) if p >= STRIKE_FROM else lerpf(0.8, 2.5, ease(p / STRIKE_FROM, 0.4))
	_t_right = Vector3(sin(angle) * 0.50, lerpf(1.30, 1.02, t), -cos(angle) * 0.50)
	_t_right_rot = Vector3(0.0, -angle, 0)
	_t_left = Vector3(-0.40, 1.16, 0.10)
	_t_left_rot = Vector3(0.4, 1.0, 0)
	_t_body_rot = Vector3(-0.10, -angle * 0.38, 0)
	_t_head_rot = Vector3.ZERO


## Spins on one heel with the chain flung out flat, twice round.
func _cyclone(p: float) -> void:
	_stiffness = 48.0
	var t := clampf((p - STRIKE_FROM * 0.5) / 0.76, 0.0, 1.0)
	_t_right = Vector3(0.50, 1.18 + sin(t * TAU) * 0.10, -0.08)
	_t_right_rot = Vector3(0.05, -PI * 0.5, 0)
	_t_left = Vector3(-0.44, 1.26, 0.02)
	_t_left_rot = Vector3(0, PI * 0.5, 0)
	_t_foot_right = Vector3(0.20, 0.10 + 0.12 * sin(t * PI), 0.16)
	_t_foot_left = Vector3(-0.06, 0.0, 0.0)
	_t_body = Vector3(0, 0.06 * sin(t * PI), 0)
	_t_body_rot = Vector3(-0.10, 0, -0.14 * sin(t * PI))
	_t_head_rot = Vector3.ZERO
	_spinner.rotation = Vector3(0, smoothstep(0.0, 1.0, t) * TAU * 2.0, 0)
	_spinner.position = Vector3.ZERO


## A two-handed thrust; the rear hand drives, the front one guides.
func _stab(p: float, height: float) -> void:
	_stiffness = 58.0
	_lunge(p, 1.7)
	var push := 0.0
	if p < STRIKE_FROM:
		push = lerpf(0.0, 0.30, ease(p / STRIKE_FROM, 0.4))
	elif p < STRIKE_TO:
		push = lerpf(0.30, -0.42, ease(_strike_time(p), 0.3))
	else:
		push = lerpf(-0.42, -0.05, (p - STRIKE_TO) / (1.0 - STRIKE_TO))
	_t_right = Vector3(0.14, height, push)
	_t_right_rot = Vector3((height - 1.05) * -0.25, 0.02, 0)
	_t_left = Vector3(0.05, height + 0.01, maxf(push - 0.40, -0.62))
	_t_left_rot = _t_right_rot
	_t_body_rot = Vector3(-0.18, 0.75 * -push, 0)
	_t_head_rot = Vector3.ZERO


## The shaft swings flat from one side right round to the other.
func _pole_sweep(p: float) -> void:
	_stiffness = 52.0
	_lunge(p, 0.9)
	var t := _strike_time(p)
	var angle := lerpf(-2.3, 2.1, ease(t, 0.5)) if p >= STRIKE_FROM else lerpf(-0.4, -2.3, ease(p / STRIKE_FROM, 0.4))
	_t_right = Vector3(sin(angle) * 0.42, 1.02, -cos(angle) * 0.42)
	_t_right_rot = Vector3(-0.08, -angle, 0)
	_t_left = _t_right + Vector3(sin(angle), 0.0, -cos(angle)) * 0.22
	_t_left_rot = _t_right_rot
	_t_body_rot = Vector3(-0.12, -angle * 0.42, 0)
	_t_head_rot = Vector3.ZERO


## Drops low, then flies forward behind the point of the spear.
func _lance_charge(p: float) -> void:
	_stiffness = 54.0
	var go := smoothstep(STRIKE_FROM * 0.8, STRIKE_FROM + 0.10, p)
	var end := smoothstep(0.80, 1.0, p)
	var amount := go * (1.0 - end)
	_t_right = Vector3(0.17, lerpf(0.86, 1.04, go), lerpf(0.34, -0.30, go))
	_t_right_rot = Vector3(0.03, 0.02, 0)
	_t_left = Vector3(0.06, lerpf(0.94, 1.05, go), lerpf(-0.10, -0.62, go))
	_t_left_rot = _t_right_rot
	_t_body = Vector3(0, lerpf(-0.20, -0.10, go) * (1.0 - end), 0)
	_t_body_rot = Vector3(-0.20 - 0.42 * amount, 0.35 * (1.0 - go), 0)
	_t_head_rot = Vector3(0.10, 0, 0)
	_t_foot_left = Vector3(-0.11, 0.10 * amount, lerpf(-0.22, -0.42, amount))
	_t_foot_right = Vector3(0.13, 0.16 * amount, lerpf(0.24, 0.50, amount))


func _shoot(p: float, right: bool, left: bool) -> void:
	_stiffness = 46.0
	var aim := smoothstep(0.0, STRIKE_FROM, p)
	var kick := maxf(0.0, 1.0 - absf(p - STRIKE_FROM - 0.06) / 0.14)
	_t_body_rot = Vector3(-0.04 + kick * 0.12, 0.0 if right and left else (0.45 if right else -0.45), 0)
	_t_head_rot = Vector3.ZERO
	_t_foot_left = Vector3(-0.15, 0, -0.18)
	_t_foot_right = Vector3(0.16, 0, 0.18)
	if right:
		_t_right = Vector3(0.12, lerpf(1.0, 1.24, aim) + kick * 0.06, lerpf(-0.2, -0.60, aim) + kick * 0.14)
		_t_right_rot = Vector3(kick * 0.65, 0, 0)
	if left:
		_t_left = Vector3(-0.12, lerpf(1.0, 1.24, aim) + kick * 0.06, lerpf(-0.2, -0.60, aim) + kick * 0.14)
		_t_left_rot = Vector3(kick * 0.65, 0, 0)


func _aim_rifle(p: float) -> void:
	_stiffness = 40.0
	var kick := maxf(0.0, 1.0 - absf(p - STRIKE_FROM - 0.06) / 0.16)
	_t_right = Vector3(0.13, 1.23, -0.22 + kick * 0.10)
	_t_right_rot = Vector3(kick * 0.22, 0, 0)
	_t_left = Vector3(0.05, 1.20, -0.50 + kick * 0.08)
	_t_body_rot = Vector3(-0.06 + kick * 0.10, -0.30, 0)
	_t_head_rot = Vector3(-0.05, 0.05, -0.12)
	_t_foot_left = Vector3(-0.14, 0, -0.22)
	_t_foot_right = Vector3(0.15, 0, 0.20)


func _draw_bow(p: float) -> void:
	_stiffness = 36.0
	var pull := smoothstep(0.0, STRIKE_FROM, p) * (1.0 - smoothstep(STRIKE_FROM, STRIKE_FROM + 0.05, p))
	_t_left = Vector3(-0.08, 1.24, -0.62)
	_t_left_rot = Vector3(0, 0, -0.18)
	_t_right = Vector3(0.10, 1.25, lerpf(-0.44, -0.04, pull))
	_t_right_rot = Vector3.ZERO
	_t_body_rot = Vector3(0, -0.75, 0)
	_t_head_rot = Vector3(0, 0.05, 0)
	_t_foot_left = Vector3(-0.12, 0, -0.22)
	_t_foot_right = Vector3(0.14, 0, 0.20)


func _toss(p: float, side: float) -> void:
	_stiffness = 46.0
	var t := _strike_time(p)
	var angle := lerpf(-1.5, 0.5, ease(t, 0.4)) * side
	var hand := Vector3(sin(angle) * 0.44, lerpf(1.10, 1.22, t), -cos(angle) * 0.44)
	_t_body_rot = Vector3(-0.08, -angle * 0.4, 0)
	_t_head_rot = Vector3.ZERO
	_lunge(p, 0.6)
	if side > 0.0:
		_t_right = hand
		_t_right_rot = Vector3(0.1, -angle, 0.4)
	else:
		_t_left = hand
		_t_left_rot = Vector3(0.1, -angle, -0.4)


func _conjure(p: float) -> void:
	_stiffness = 34.0
	var t := _strike_time(p)
	_t_right = Vector3(0.22, lerpf(1.30, 1.14, t), lerpf(-0.12, -0.52, ease(t, 0.4)))
	_t_right_rot = Vector3(lerpf(1.45, 0.55, t), 0, 0)
	_t_left = Vector3(-0.20, 1.24, lerpf(-0.20, -0.58, ease(t, 0.4)))
	_t_left_rot = Vector3(0.9, 0, 0)
	_t_body_rot = Vector3(lerpf(0.10, -0.14, t), 0.18, 0)
	_t_head_rot = Vector3.ZERO
	_lunge(p, 0.5)


func _raise(p: float) -> void:
	_stiffness = 30.0
	var t := smoothstep(0.0, STRIKE_FROM + 0.05, p)
	_t_right = Vector3(0.20, lerpf(1.0, 1.70, t), -0.16)
	_t_right_rot = Vector3(1.45, 0, 0)
	_t_left = Vector3(-0.42, 1.10, -0.10)
	_t_body = Vector3(0, 0.02 * t, 0)
	_t_body_rot.x = 0.14 * t


func _windup() -> void:
	_stiffness = 12.0
	var shake := sin(_time * 46.0) * 0.015
	_t_right = Vector3(0.40 + shake, 1.40, 0.16)
	_t_right_rot = Vector3(1.6, -0.7, 0)
	_t_left = Vector3(-0.24, 1.10, -0.30)
	_t_body_rot = Vector3(0.10, -0.60, 0)
	_t_head_rot = Vector3.ZERO
	_t_foot_right = Vector3(0.16, 0, 0.20)
	_t_foot_left = Vector3(-0.13, 0, -0.16)
	_t_body.y = -0.06


func _slam() -> void:
	_stiffness = 30.0
	_t_right = Vector3(0.10, 0.92, -0.48)
	_t_left = Vector3(-0.06, 0.94, -0.44)
	_t_right_rot = Vector3(-1.1, 0, 0)
	_t_left_rot = Vector3(-1.1, 0, 0)
	_t_body_rot = Vector3(-0.60, 0, 0)
	_t_foot_right = Vector3(0.14, 0.22, 0.24)
	_t_foot_left = Vector3(-0.14, 0.12, -0.10)


func _guard() -> void:
	_stiffness = 34.0
	_t_right = Vector3(0.12, 1.16, -0.40)
	_t_right_rot = Vector3(0.7, 1.15, 0.2)
	_t_left = Vector3(-0.18, 1.12, -0.40)
	_t_left_rot = Vector3(0.6, -1.0, 0)
	_t_body = Vector3(0, -0.10, 0)
	_t_body_rot = Vector3(-0.10, 0, 0)
	_t_head_rot.x = -0.08
	_t_foot_right = Vector3(0.17, 0, 0.14)
	_t_foot_left = Vector3(-0.16, 0, -0.16)


func _tumble(p: float) -> void:
	_stiffness = 30.0
	_t_right = Vector3(0.18, 0.92, -0.30)
	_t_left = Vector3(-0.18, 0.92, -0.30)
	_t_right_rot = Vector3(1.2, 0.5, 0)
	_t_foot_right = Vector3(0.10, 0.40, -0.20)
	_t_foot_left = Vector3(-0.10, 0.40, -0.16)
	_t_body_rot = Vector3(-0.55, 0, 0)
	# Roll around the middle of the body rather than the feet.
	var angle := -ease(p, 0.7) * TAU
	var middle := Vector3(0, 0.95 * data.scale, 0)
	_spinner.rotation = Vector3(angle, 0, 0)
	_spinner.position = middle - Basis(Vector3.RIGHT, angle) * middle
	_spinner.position.y -= sin(p * PI) * 0.42


func _flinch(p: float) -> void:
	_stiffness = 36.0
	var kick := 1.0 - p
	_t_body_rot = Vector3(0.42 * kick, 0.25 * kick, 0)
	_t_head_rot = Vector3(0.25 * kick, 0, 0.22 * kick)
	_t_right += Vector3(0.10, 0.10, 0.12) * kick
	_t_left += Vector3(-0.10, 0.14, 0.12) * kick
	_t_foot_right = Vector3(0.14, 0, 0.20 * kick + 0.05)
	_t_body.y = -0.05 * kick


func _dizzy() -> void:
	_t_head_rot = Vector3(sin(_time * 5.0) * 0.2 - 0.25, 0, cos(_time * 5.0) * 0.2)
	_t_body_rot = Vector3(-0.28, 0, cos(_time * 2.5) * 0.08)
	_t_right = Vector3(0.24, 0.78, -0.16)
	_t_left = Vector3(-0.24, 0.78, -0.16)
	_t_right_rot = Vector3(-1.1, 0, 0)
	_t_left_rot = Vector3(-1.1, 0, 0)
	_t_body.y = -0.10


func _cast() -> void:
	_stiffness = 20.0
	var lift := sin(_time * 9.0) * 0.03
	_t_right = Vector3(0.36, 1.66 + lift, -0.08)
	_t_left = Vector3(-0.36, 1.66 - lift, -0.08)
	_t_right_rot = Vector3(1.4, 0, 0)
	_t_left_rot = Vector3(1.4, 0, 0)
	_t_body = Vector3(0, 0.20, 0)
	_t_body_rot.x = 0.16
	_t_foot_right = Vector3(0.09, 0.14, 0.10)
	_t_foot_left = Vector3(-0.09, 0.20, 0.02)


func _channel() -> void:
	_stiffness = 24.0
	var shake := sin(_time * 40.0) * 0.012
	_t_right = Vector3(0.10 + shake, 1.18, -0.56)
	_t_left = Vector3(-0.10 + shake, 1.18, -0.56)
	_t_right_rot = Vector3.ZERO
	_t_left_rot = Vector3.ZERO
	_t_body_rot.x = 0.08
	_t_foot_right = Vector3(0.16, 0, 0.22)
	_t_foot_left = Vector3(-0.15, 0, -0.18)
	_t_body.y = -0.07


func _cheer() -> void:
	var hop := absf(sin(_time * 5.0))
	_t_body = Vector3(0, hop * 0.10, 0)
	_t_right = Vector3(0.30, 1.62 + hop * 0.05, -0.12)
	_t_right_rot = Vector3(1.35, 0, 0)
	if data.weapon_model in TWO_HANDED:
		_t_right = Vector3(0.38, 1.02 + hop * 0.05, -0.16)
		_t_right_rot = Vector3(1.45, 0, 0)
	_t_left = Vector3(-0.30, 1.02, 0.02)
	_t_left_rot = Vector3(-0.6, 0.4, 0)
	_t_head_rot = Vector3(0.06, 0.12, -0.08)
	_t_foot_right = Vector3(0.10, hop * 0.10, 0.04)
	_t_foot_left = Vector3(-0.10, hop * 0.10, -0.02)


func _collapse(p: float) -> void:
	_stiffness = 18.0
	_spinner.rotation = Vector3(ease(minf(1.0, p * 1.6), 0.5) * 1.45, 0, 0)
	_spinner.position = Vector3(0, sin(minf(1.0, p * 1.6) * PI) * 0.4 + 0.10, 0)
	_t_right = Vector3(0.50, 1.10, 0.10)
	_t_left = Vector3(-0.50, 1.20, 0.10)
	_t_foot_right = Vector3(0.18, 0.04, -0.10)
	_t_foot_left = Vector3(-0.12, 0.0, 0.05)
	if p > 0.7:
		_spinner.scale = Vector3.ONE * data.scale * maxf(0.01, 1.0 - (p - 0.7) / 0.3)
