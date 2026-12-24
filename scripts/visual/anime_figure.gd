class_name AnimeFigure
extends RefCounted
## The body under the clothes: skeleton, proportions, head, limbs and hands.
##
## Everything is modelled standing straight, facing -Z, in the measurements of REST. When the mesh
## is finished `proportion()` lengthens the legs and makes the head smaller, bones included, so
## garments and hats can go on using the simple numbers.

enum Bone {
	HIPS, CHEST, HEAD,
	ARM_R, FOREARM_R, ARM_L, FOREARM_L,
	THIGH_R, SHIN_R, FOOT_R, THIGH_L, SHIN_L, FOOT_L,
	SKIRT_F, SKIRT_R, SKIRT_B, SKIRT_L,
	CAPE, CAPE_TIP, TAIL_R, TAIL_L,
	TAIL_TIP_R, TAIL_TIP_L, FRINGE, LOCK_R, LOCK_L, HAIR, HAIR_TIP,
	COAT_R, COAT_L, COAT_TIP_R, COAT_TIP_L,
}

const HEAD_AT := Vector3(0, 1.555, 0)
const REST: Dictionary = {
	Bone.HIPS: [-1, Vector3(0, 0.86, 0)],
	Bone.CHEST: [Bone.HIPS, Vector3(0, 1.0, 0)],
	Bone.HEAD: [Bone.CHEST, Vector3(0, 1.35, 0)],
	Bone.ARM_R: [Bone.CHEST, Vector3(0.175, 1.255, 0)],
	Bone.FOREARM_R: [Bone.ARM_R, Vector3(0.175, 1.0, 0)],
	Bone.ARM_L: [Bone.CHEST, Vector3(-0.175, 1.255, 0)],
	Bone.FOREARM_L: [Bone.ARM_L, Vector3(-0.175, 1.0, 0)],
	Bone.THIGH_R: [Bone.HIPS, Vector3(0.09, 0.84, 0)],
	Bone.SHIN_R: [Bone.THIGH_R, Vector3(0.09, 0.45, 0)],
	Bone.FOOT_R: [Bone.SHIN_R, Vector3(0.09, 0.08, 0)],
	Bone.THIGH_L: [Bone.HIPS, Vector3(-0.09, 0.84, 0)],
	Bone.SHIN_L: [Bone.THIGH_L, Vector3(-0.09, 0.45, 0)],
	Bone.FOOT_L: [Bone.SHIN_L, Vector3(-0.09, 0.08, 0)],
	Bone.SKIRT_F: [Bone.HIPS, Vector3(0, 0.92, -0.1)],
	Bone.SKIRT_R: [Bone.HIPS, Vector3(0.12, 0.92, 0)],
	Bone.SKIRT_B: [Bone.HIPS, Vector3(0, 0.92, 0.1)],
	Bone.SKIRT_L: [Bone.HIPS, Vector3(-0.12, 0.92, 0)],
	Bone.CAPE: [Bone.CHEST, Vector3(0, 1.28, 0.12)],
	Bone.CAPE_TIP: [Bone.CAPE, Vector3(0, 0.85, 0.2)],
	Bone.TAIL_R: [Bone.HEAD, Vector3(0.17, 1.64, 0.05)],
	Bone.TAIL_L: [Bone.HEAD, Vector3(-0.17, 1.64, 0.05)],
	Bone.TAIL_TIP_R: [Bone.TAIL_R, Vector3(0.29, 1.32, 0.10)],
	Bone.TAIL_TIP_L: [Bone.TAIL_L, Vector3(-0.29, 1.32, 0.10)],
	Bone.FRINGE: [Bone.HEAD, Vector3(0, 1.72, -0.10)],
	Bone.LOCK_R: [Bone.HEAD, Vector3(0.15, 1.62, -0.06)],
	Bone.LOCK_L: [Bone.HEAD, Vector3(-0.15, 1.62, -0.06)],
	Bone.HAIR: [Bone.HEAD, Vector3(0, 1.56, 0.16)],
	Bone.HAIR_TIP: [Bone.HAIR, Vector3(0, 1.26, 0.20)],
	Bone.COAT_R: [Bone.HIPS, Vector3(0.09, 0.93, 0.08)],
	Bone.COAT_L: [Bone.HIPS, Vector3(-0.09, 0.93, 0.08)],
	Bone.COAT_TIP_R: [Bone.COAT_R, Vector3(0.12, 0.64, 0.17)],
	Bone.COAT_TIP_L: [Bone.COAT_L, Vector3(-0.12, 0.64, 0.17)],
}
## Bones that carry the head and hair.
const HEAD_BONES: Array[int] = [
	Bone.HEAD, Bone.TAIL_R, Bone.TAIL_L, Bone.TAIL_TIP_R, Bone.TAIL_TIP_L, Bone.FRINGE,
	Bone.LOCK_R, Bone.LOCK_L, Bone.HAIR, Bone.HAIR_TIP,
]

# Proportions, applied to the finished mesh.
const ANKLE := 0.08
const HIP := 0.86
const LEGS := 1.10
const HEAD_SIZE := 0.83
const NECK := 0.030
## How much higher the finished fighter's chest and arms sit than in the measurements above.
const LIFT := (HIP - ANKLE) * (LEGS - 1.0)
const HEAD_ROOT := Vector3(0, 1.35, 0)

## Head cross-sections around HEAD_AT: height, half width, half depth, z offset.
const SKULL: Array = [
	[-0.200, 0.013, 0.013, -0.100], [-0.184, 0.044, 0.038, -0.086], [-0.146, 0.091, 0.090, -0.048],
	[-0.088, 0.134, 0.139, -0.018], [-0.010, 0.160, 0.170, 0.0], [0.070, 0.168, 0.180, 0.006],
	[0.135, 0.150, 0.163, 0.008], [0.182, 0.100, 0.110, 0.008], [0.203, 0.036, 0.040, 0.008],
]

var look: FighterLook
var glow: Color
var crest: int = 0
var s := Sculpt.new(true)
var _w: float = 1.0
## 0 flat-chested to 1 curvy.
var _curve: float = 0.0


## Where a bone rests in the finished figure.
static func rest(bone: int) -> Vector3:
	var at: Vector3 = REST[bone][1]
	if bone in HEAD_BONES:
		return HEAD_ROOT + (at - HEAD_ROOT) * HEAD_SIZE + Vector3(0, LIFT + NECK, 0)
	return Vector3(at.x, at.y + clampf(at.y - ANKLE, 0.0, HIP - ANKLE) * (LEGS - 1.0), at.z)


## The middle of the head in the finished figure.
static func head_center() -> Vector3:
	return HEAD_ROOT + (HEAD_AT - HEAD_ROOT) * HEAD_SIZE + Vector3(0, LIFT + NECK, 0)


static func skeleton() -> Skeleton3D:
	var out := Skeleton3D.new()
	for bone: int in REST:
		out.add_bone(String(Bone.keys()[bone]).to_lower())
	for bone: int in REST:
		var parent: int = REST[bone][0]
		var at := rest(bone)
		if parent >= 0:
			out.set_bone_parent(bone, parent)
			at -= rest(parent)
		out.set_bone_rest(bone, Transform3D(Basis.IDENTITY, at))
	out.reset_bone_poses()
	return out


static func skin() -> Skin:
	var out := Skin.new()
	for bone: int in REST:
		out.add_bind(bone, Transform3D(Basis.IDENTITY, -rest(bone)))
	return out


func proportion() -> void:
	s.reshape(ANKLE, HIP, LEGS, PackedInt32Array(HEAD_BONES), HEAD_ROOT, HEAD_SIZE, NECK)


# --- Helpers -----------------------------------------------------------------

func _sides() -> Array[float]:
	return [1.0, -1.0]


func _arm_bone(side: float) -> int:
	return Bone.ARM_R if side > 0.0 else Bone.ARM_L


func _forearm_bone(side: float) -> int:
	return Bone.FOREARM_R if side > 0.0 else Bone.FOREARM_L


func _shin_bone(side: float) -> int:
	return Bone.SHIN_R if side > 0.0 else Bone.SHIN_L


func _thigh_bone(side: float) -> int:
	return Bone.THIGH_R if side > 0.0 else Bone.THIGH_L


func _foot_bone(side: float) -> int:
	return Bone.FOOT_R if side > 0.0 else Bone.FOOT_L


## Bend with the elbow, measured in the middle of the arm.
func _on_arm(side: float) -> Sculpt:
	s.hand = side
	return s.move(Vector3(0.175 * side, 0, 0)).bend(_arm_bone(side), _forearm_bone(side), 1.045, 0.955)


## Bend with the knee, measured in the middle of the leg.
func _on_leg(side: float) -> Sculpt:
	s.hand = side
	return s.move(Vector3(0.09 * side, 0, 0)).bend(_thigh_bone(side), _shin_bone(side), 0.51, 0.39)


func _on_trunk() -> Sculpt:
	s.hand = 1.0
	return s.home().bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08)


func _on_head() -> Sculpt:
	s.hand = 1.0
	return s.bind(Bone.HEAD).move(HEAD_AT)


func _wears(piece: String) -> bool:
	return look.outfit.has(piece)


func _wears_any(pieces: Array[String]) -> bool:
	for piece in pieces:
		if look.outfit.has(piece):
			return true
	return false


func _wears_skirt() -> bool:
	return _wears_any(["skirt", "gown", "robe"])


# --- Head --------------------------------------------------------------------

func _head() -> void:
	_on_head().paint(look.skin, Sculpt.SKIN)
	s.loft(SKULL, 24)
	for side in _sides():
		_ear(side)
	# A nose that only shows in profile. Everything else on the face is painted (see AnimeBody.face()).
	_on_head().paint(look.skin, Sculpt.SKIN, 0.0, 0.0)
	s.tube([Vector3(0, -0.045, _front(0, -0.045) + 0.012), Vector3(0, -0.074, _front(0, -0.074) + 0.001), Vector3(0, -0.090, _front(0, -0.090) - 0.013), Vector3(0, -0.100, _front(0, -0.100) + 0.006)], [0.003, 0.007, 0.011, 0.003], 7)
	# The neck: two cords run from behind the ears to the collarbones.
	s.home().paint(look.skin.lerp(look.skin * Color(0.86, 0.72, 0.78), 0.35), Sculpt.SKIN).bend(Bone.CHEST, Bone.HEAD, 1.30, 1.42)
	var thick := lerpf(1.0, _w, 0.7)
	s.loft([[1.25, 0.080 * thick, 0.056, 0.010], [1.29, 0.054 * thick, 0.050, 0.012], [1.35, 0.043 * thick, 0.046 * thick, 0.012], [1.44, 0.043 * thick, 0.048 * thick, 0.004]], 14)
	s.paint(look.skin.lerp(look.skin * Color(0.86, 0.72, 0.78), 0.2), Sculpt.SKIN, 0.0, 0.0)
	for side in _sides():
		s.tube([Vector3(0.050 * side, 1.425, 0.030), Vector3(0.034 * side, 1.345, -0.022), Vector3(0.013 * side, 1.285, -0.042)], [0.009, 0.009, 0.005], 6)


## Rim, lobe and the shadowed hollow inside.
func _ear(side: float) -> void:
	var at := Vector3(0.158 * side, -0.030, 0.014)
	s.bind(Bone.HEAD).move(HEAD_AT + at, Vector3(-10, -24.0 * side, -6.0 * side)).paint(look.skin, Sculpt.SKIN, 0.0, 0.8)
	s.ball(Vector3(0.006 * side, 0, 0), Vector3(0.010, 0.037, 0.022), 10, 6)
	var rim: Array = []
	var thick: Array = []
	for i in 9:
		var turn := lerpf(-2.5, 1.9, i / 8.0)
		rim.append(Vector3((0.013 + 0.004 * cos(turn)) * side, 0.004 + cos(turn) * 0.038, sin(turn) * -0.024 * (-1.0) + 0.002))
		thick.append(lerpf(0.0055, 0.0075, sin(i / 8.0 * PI)))
	s.paint(look.skin.lightened(0.04), Sculpt.SKIN, 0.0, 0.3)
	s.tube(rim, thick, 6, 1.0, Vector3(side, 0, 0))
	s.ball(Vector3(0.012 * side, -0.036, 0.0), Vector3(0.007, 0.010, 0.010), 7, 4)
	s.paint(look.skin.lerp(Color(0.62, 0.30, 0.32), 0.42), Sculpt.SKIN, 0.0, 0.0)
	s.ball(Vector3(0.012 * side, 0.002, -0.001), Vector3(0.006, 0.021, 0.011), 8, 5)
	s.home()


## Depth of the face surface at a point relative to HEAD_AT.
func _front(x: float, y: float) -> float:
	for i in SKULL.size() - 1:
		var low: Array = SKULL[i]
		var high: Array = SKULL[i + 1]
		if y <= high[0]:
			var t := clampf(inverse_lerp(low[0], high[0], y), 0.0, 1.0)
			var wide := lerpf(low[1], high[1], t)
			var deep := lerpf(low[2], high[2], t)
			return lerpf(low[3], high[3], t) - deep * sqrt(maxf(0.0, 1.0 - pow(x / wide, 2.0)))
	return -0.05


func _on_face(x: float, y: float, lift: float) -> Vector3:
	return Vector3(x, y, _front(x, y) - lift)


# --- Body --------------------------------------------------------------------

## Bulges shared by the bare torso and everything worn over it.
func _shape_torso() -> void:
	var soft := _curve
	var hard := (1.0 - _curve) * clampf(_w, 0.8, 1.3)
	s.relief = [
		# Bust or chest muscle.
		[31.0, 1.172, 0.058, 0.030 * soft + 0.010 * hard], [-31.0, 1.172, 0.058, 0.030 * soft + 0.010 * hard],
		# Shoulder blades, and the hollow of the spine between them.
		[146.0, 1.190, 0.050, 0.008], [-146.0, 1.190, 0.050, 0.008], [180.0, 1.12, 0.060, -0.008],
		# Seat and hip bones.
		[152.0, 0.865, 0.062, 0.012 + 0.012 * soft], [-152.0, 0.865, 0.062, 0.012 + 0.012 * soft],
		[90.0, 0.880, 0.070, 0.012 * soft], [-90.0, 0.880, 0.070, 0.012 * soft],
		# The waist draws in at the sides.
		[90.0, 1.030, 0.055, -0.010 * soft], [-90.0, 1.030, 0.055, -0.010 * soft],
	]


func _torso() -> void:
	_on_trunk().paint(look.second).cloth(Sculpt.Weave.WOVEN, 0.24)
	s.loft([
		[0.775, 0.070 * _w, 0.066], [0.82, 0.126 * _w, 0.098, 0.006], [0.875, 0.136 * _w, 0.098, 0.006, 0.104], [0.93, 0.127 * _w, 0.094, 0.004],
		[1.02, 0.101 * _w, 0.079], [1.08, 0.110 * _w, 0.086, -0.002], [1.14, 0.130 * _w, 0.098, -0.004], [1.20, 0.145 * _w, 0.098, 0.0],
		[1.243, 0.146 * _w, 0.086, 0.002], [1.275, 0.104 * _w, 0.066, 0.010], [1.300, 0.058, 0.052, 0.012],
	], 20, 2.3)


func _arm(side: float) -> void:
	var g := lerpf(1.0, _w, 0.8) * lerpf(1.0, 0.93, _curve)
	var lean := 0.004 * side
	_on_arm(side).paint(look.skin, Sculpt.SKIN)
	s.loft([
		[0.790, 0.024 * g, 0.021 * g], [0.83, 0.027 * g, 0.026 * g], [0.90, 0.039 * g, 0.038 * g, 0.0, 0.037 * g], [0.950, 0.040 * g, 0.041 * g],
		[1.000, 0.036 * g, 0.037 * g, 0.002, 0.040 * g], [1.060, 0.038 * g, 0.041 * g], [1.130, 0.044 * g, 0.050 * g, -0.001, 0.047 * g],
		[1.200, 0.050 * g, 0.053 * g], [1.245, 0.053 * g, 0.056 * g], [1.282, 0.040 * g, 0.044 * g], [1.298, 0.014, 0.016],
	], 14)
	# The point of the elbow, and the round of the shoulder.
	s.paint(look.skin, Sculpt.SKIN, 0.0, 0.0)
	s.ball(Vector3(lean, 1.000, 0.020 * g), Vector3(0.022, 0.026, 0.024) * g, 8, 6)
	s.bind(_arm_bone(side)).ball(Vector3(0.006 * side, 1.225, 0.0), Vector3(0.052, 0.056, 0.055) * g, 12, 7)


func _leg(side: float) -> void:
	var g := lerpf(1.0, _w, 0.7)
	var hidden := 0.74 if _wears_skirt() else 1.0
	_on_leg(side).paint(look.second)
	if _wears_any(["gown", "robe"]):
		# Under floor-length cloth only the ankles ever show; a full leg would poke through it.
		s.loft([[0.07, 0.034 * g, 0.036 * g], [0.20, 0.040 * g, 0.044 * g], [0.30, 0.030 * g, 0.032 * g]], 12)
		_shoe(side, look.second, look.metal, 0.0)
		return
	s.cloth(Sculpt.Weave.WOVEN, 0.22)
	s.loft([
		[0.070, 0.033 * g, 0.035 * g], [0.15, 0.035 * g, 0.036 * g, 0.002, 0.041 * g], [0.24, 0.045 * g, 0.045 * g, 0.004, 0.058 * g],
		[0.32, 0.052 * g, 0.050 * g, 0.004, 0.068 * g], [0.40, 0.048 * g, 0.050 * g, 0.0, 0.056 * g], [0.45, 0.048 * g, 0.054 * g, 0.0, 0.050 * g],
		[0.52, 0.055 * g, 0.060 * g], [0.62, 0.070 * g * hidden, 0.078 * g * hidden], [0.74, 0.083 * g * hidden, 0.090 * g * hidden], [0.82, 0.086 * g * hidden, 0.093 * g * hidden], [0.87, 0.066 * g * hidden, 0.076 * g * hidden],
	], 14)
	s.paint(look.second.lightened(0.04), Sculpt.CLOTH, 0.0, 0.0)
	s.ball(Vector3(0, 0.462, -0.034 * g), Vector3(0.031, 0.038, 0.026) * g, 10, 6)
	if not _wears_any(["boots", "greaves", "cuffed_boots"]):
		_shoe(side, look.second, look.metal, 0.0)


## A shoe with an arch, a heel and a sole. `armour` adds a steel toecap.
func _shoe(side: float, tone: Color, trim: Color, armour: float, size: float = 1.0) -> void:
	s.hand = side
	s.move(Vector3(0.09 * side, 0, 0), Vector3.ZERO, Vector3(size, 1.0, size)).bind(_foot_bone(side)).paint(tone).cloth(Sculpt.Weave.PLAIN)
	_last([
		[0.066, 0.016, 0.030, 0.070], [0.056, 0.030, 0.020, 0.096], [0.024, 0.040, 0.016, 0.118], [-0.014, 0.041, 0.014, 0.112],
		[-0.052, 0.041, 0.013, 0.088], [-0.095, 0.046, 0.012, 0.068], [-0.135, 0.046, 0.012, 0.056], [-0.168, 0.034, 0.013, 0.044], [-0.188, 0.012, 0.018, 0.032],
	])
	# Welt and heel.
	s.paint(tone.darkened(0.5)).cloth(Sculpt.Weave.PLAIN)
	_last([[0.070, 0.022, 0.0, 0.034], [0.052, 0.037, 0.0, 0.034], [0.012, 0.039, 0.0, 0.032], [0.008, 0.036, 0.012, 0.026]])
	_last([[0.012, 0.036, 0.012, 0.024], [-0.050, 0.043, 0.002, 0.020], [-0.100, 0.050, 0.0, 0.019], [-0.142, 0.049, 0.0, 0.019], [-0.176, 0.035, 0.002, 0.020], [-0.196, 0.012, 0.006, 0.020]])
	if armour > 0.0:
		s.paint(trim, Sculpt.METAL)
		_last([[-0.112, 0.050, 0.014, 0.068], [-0.140, 0.050, 0.013, 0.061], [-0.172, 0.037, 0.013, 0.049], [-0.196, 0.012, 0.018, 0.034]])


## A solid laid along the foot. Rings are [z, half width, bottom, top].
func _last(rings: Array) -> void:
	var grid: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var row := PackedVector3Array()
		var middle: float = (ring[2] + ring[3]) * 0.5
		var tall: float = (ring[3] - ring[2]) * 0.5
		for i in 12:
			var turn := TAU * i / 12.0
			var x := signf(sin(turn)) * pow(absf(sin(turn)), 0.78)
			var y := signf(cos(turn)) * pow(absf(cos(turn)), 0.78 if cos(turn) > 0.0 else 0.45)
			# Narrower on top, so the instep reads as a ridge.
			row.append(Vector3(x * ring[1] * (1.0 - 0.22 * maxf(0.0, y)), middle + y * tall, ring[0]))
		grid.append(row)
	s.surface(grid, true, true, true)


# --- Hands -------------------------------------------------------------------

## A hand of its own, not part of the skinned body. In a grip the weapon runs along Z through the
## origin and the wrist leaves along +Y; an open hand hangs down from the wrist at the origin.
## `kind` is bare, glove or steel.
static func hand_mesh(kind: StringName, grip: bool, side: float, skin_tone: Color, cloth_tone: Color, metal: Color) -> ArrayMesh:
	var s := Sculpt.new()
	s.hand = side
	var tone := skin_tone if kind == &"bare" else cloth_tone
	var finish := Sculpt.SKIN if kind == &"bare" else Sculpt.CLOTH
	s.paint(tone, finish).cloth(Sculpt.Weave.PLAIN)
	var palm: Array = []
	if grip:
		palm = [[0.082, 0.024, 0.019, 0.000], [0.066, 0.028, 0.019, 0.008], [0.046, 0.036, 0.018, 0.018], [0.022, 0.041, 0.017, 0.025], [0.000, 0.041, 0.015, 0.028], [-0.012, 0.036, 0.009, 0.027]]
	else:
		palm = [[0.006, 0.023, 0.018, 0.0], [-0.012, 0.027, 0.018, 0.001], [-0.034, 0.036, 0.018, 0.002], [-0.060, 0.041, 0.017, 0.002], [-0.084, 0.041, 0.014, 0.001], [-0.094, 0.034, 0.008, 0.0]]
	var grid: Array[PackedVector3Array] = []
	for ring: Array in palm:
		var row := PackedVector3Array()
		for i in 12:
			var turn := TAU * i / 12.0
			var x := signf(cos(turn)) * pow(absf(cos(turn)), 0.8)
			row.append(Vector3((float(ring[3]) + x * ring[2]) * side, ring[0], sin(turn) * ring[1]))
		grid.append(row)
	s.surface(grid, true, true, true)
	for i in 4:
		var across := -0.030 + i * 0.0200
		var long: float = [0.94, 1.04, 1.0, 0.82][i]
		var thick: float = [0.0100, 0.0106, 0.0102, 0.0090][i]
		var path: Array
		if grip:
			path = [Vector3(0.028, -0.002, across), Vector3(0.027, -0.022, across), Vector3(0.008, -0.035 * long, across), Vector3(-0.015, -0.029 * long, across), Vector3(-0.023, -0.008, across), Vector3(-0.017, 0.009, across)]
		else:
			var fan := (i - 1.5) * 0.004
			var curl := 0.010 + i * 0.004
			path = [Vector3(0.002, -0.080, across), Vector3(0.001, -0.110 * lerpf(1.0, long, 0.3), across + fan * 0.5), Vector3(-curl, -0.080 - 0.058 * long, across + fan), Vector3(-curl * 2.4, -0.080 - 0.080 * long, across + fan * 1.2)]
		for p in path.size():
			path[p] = (path[p] as Vector3) * Vector3(side, 1, 1)
		var smooth := Sculpt.smooth_path(path, 7)
		var radii: Array = []
		for p in smooth.size():
			# A little thicker at each joint.
			radii.append(thick * (1.0 + 0.10 * cos(p / 7.0 * TAU * 2.0)) * lerpf(1.06, 0.84, p / 7.0))
		s.paint(tone, finish, 0.0, 0.7)
		s.tube(Array(smooth), radii, 7)
		if kind == &"steel":
			# Lapped plates over the back of each finger.
			s.paint(metal if i % 2 == 0 else metal.darkened(0.12), Sculpt.METAL, 0.0, 0.5)
			for p: int in [0, 2]:
				var here := smooth[p]
				var next := smooth[p + 1]
				s.tube([here, here.lerp(next, 0.55), next], [thick * 1.32, thick * 1.40, thick * 1.18], 6)
	# Thumb.
	var thumb: Array = [Vector3(0.012, 0.056, -0.022), Vector3(-0.010, 0.038, -0.034), Vector3(-0.026, 0.016, -0.028), Vector3(-0.022, -0.006, -0.020)] if grip else [Vector3(0.000, -0.024, -0.022), Vector3(-0.008, -0.046, -0.044), Vector3(-0.014, -0.070, -0.050), Vector3(-0.018, -0.090, -0.046)]
	for p in thumb.size():
		thumb[p] = (thumb[p] as Vector3) * Vector3(side, 1, 1)
	s.paint(tone, finish, 0.0, 0.7)
	s.tube(thumb, [0.0135, 0.0130, 0.0118, 0.0085], 8)
	if kind == &"bare":
		s.paint(skin_tone.lightened(0.10), Sculpt.SKIN, 0.0, 0.0)
		return s.bake()
	var wrist := 0.076 if grip else 0.002
	# Knuckle plate and a turned-back cuff.
	s.paint(metal, Sculpt.METAL, 0.0, 0.7)
	if kind == &"steel":
		var back: Array[PackedVector3Array] = []
		for r in 4:
			var row := PackedVector3Array()
			var y := (0.052 - r * 0.018) if grip else (-0.028 - r * 0.018)
			var x := 0.034 + 0.018 * sin((r + 1.0) / 4.0 * PI * 0.62) if grip else 0.024
			for c in 7:
				var turn := lerpf(-1.05, 1.05, c / 6.0)
				row.append(Vector3((x - 0.012 + cos(turn) * 0.012) * side, y, sin(turn) * (0.036 + 0.003 * r)))
			if side < 0.0:
				row.reverse()
			back.append(row)
		s.sheet(back, 0.006)
	else:
		for i in 4:
			var knuckle := Vector3(0.041 if grip else 0.018, -0.002 if grip else -0.082, -0.030 + i * 0.020)
			s.ball(knuckle * Vector3(side, 1, 1), Vector3(0.006, 0.008, 0.007), 7, 4)
	s.move(Vector3(0, wrist, 0)).paint(cloth_tone.darkened(0.15)).cloth(Sculpt.Weave.LEATHER)
	s.loft([[-0.018, 0.029, 0.032], [0.000, 0.033, 0.036], [0.018, 0.038, 0.041]], 14, 2.0, 0, 0.0, false)
	s.paint(metal, Sculpt.METAL, 0.0, 0.6)
	s.loft([[-0.022, 0.031, 0.034], [-0.014, 0.033, 0.036], [-0.008, 0.032, 0.035]], 14)
	return s.bake()
