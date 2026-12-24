class_name AnimeBody
extends RefCounted
## Sculpts one fighter as a single skinned mesh: anime proportions, layered hair and layered
## clothes. The rest pose stands with arms and legs straight down, facing -Z, 1.76 m to the crown.

enum Bone {
	HIPS, CHEST, HEAD,
	ARM_R, FOREARM_R, ARM_L, FOREARM_L,
	THIGH_R, SHIN_R, FOOT_R, THIGH_L, SHIN_L, FOOT_L,
	SKIRT_F, SKIRT_R, SKIRT_B, SKIRT_L,
	CAPE, CAPE_TIP, TAIL_R, TAIL_L,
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
}
## Head cross-sections around HEAD_AT: height, half width, half depth, z offset.
const SKULL: Array = [
	[-0.198, 0.016, 0.014, -0.098], [-0.182, 0.050, 0.042, -0.082], [-0.142, 0.100, 0.096, -0.044],
	[-0.085, 0.143, 0.142, -0.016], [-0.010, 0.166, 0.170, 0.0], [0.070, 0.171, 0.180, 0.006],
	[0.135, 0.150, 0.162, 0.008], [0.182, 0.100, 0.110, 0.008], [0.203, 0.036, 0.040, 0.008],
]

static var _bodies: Dictionary = {}
static var _faces: Dictionary = {}

var look: FighterLook
var glow: Color
var s := Sculpt.new(true)
var _w: float = 1.0


static func clear() -> void:
	_bodies.clear()
	_faces.clear()


static func body(key: String, p_look: FighterLook, p_glow: Color) -> ArrayMesh:
	if not _bodies.has(key):
		var maker := AnimeBody.new()
		maker.look = p_look
		maker.glow = p_glow
		maker._build()
		_bodies[key] = maker.s.bake()
	return _bodies[key]


## The painted face, relative to HEAD_AT.
static func face(key: String, p_look: FighterLook) -> ArrayMesh:
	if not _faces.has(key):
		var maker := AnimeBody.new()
		maker.look = p_look
		_faces[key] = maker._build_face()
	return _faces[key]


static func skeleton() -> Skeleton3D:
	var out := Skeleton3D.new()
	for bone: int in REST:
		out.add_bone(String(Bone.keys()[bone]).to_lower())
	for bone: int in REST:
		var parent: int = REST[bone][0]
		var at: Vector3 = REST[bone][1]
		if parent >= 0:
			out.set_bone_parent(bone, parent)
			at -= REST[parent][1]
		out.set_bone_rest(bone, Transform3D(Basis.IDENTITY, at))
	out.reset_bone_poses()
	return out


static func skin() -> Skin:
	var out := Skin.new()
	for bone: int in REST:
		out.add_bind(bone, Transform3D(Basis.IDENTITY, -(REST[bone][1] as Vector3)))
	return out


static func has_piece(prefix: String, piece: String) -> bool:
	for method in (AnimeBody as Script).get_script_method_list():
		if method["name"] == prefix + piece:
			return true
	return false


func _build() -> void:
	_w = look.build
	_head()
	_torso()
	for side: float in [1.0, -1.0]:
		_arm(side)
		_leg(side)
	for piece in look.outfit:
		s.home()
		call("wear_" + piece)
	for piece in look.hair:
		s.home()
		call("hair_" + piece)


# --- Naked puppet ------------------------------------------------------------

func _head() -> void:
	s.bind(Bone.HEAD).move(HEAD_AT).paint(look.skin, Sculpt.SKIN)
	s.loft(SKULL, 20)
	for side: float in [1.0, -1.0]:
		s.ball(Vector3(0.168 * side, -0.035, 0.012), Vector3(0.018, 0.042, 0.028), 6, 4)
	# A nose that only shows in profile. Everything else on the face is painted (see face()).
	s.outline = 0.0
	s.tube([Vector3(0, -0.055, _front(0, -0.055) + 0.012), Vector3(0, -0.088, _front(0, -0.088) - 0.012), Vector3(0, -0.098, _front(0, -0.098) + 0.006)], [0.003, 0.011, 0.003], 5)
	s.home().paint(look.skin.lerp(look.skin * Color(0.86, 0.72, 0.78), 0.35), Sculpt.SKIN).bend(Bone.CHEST, Bone.HEAD, 1.33, 1.41)
	s.loft([[1.27, 0.062, 0.058, 0.012], [1.34, 0.05, 0.05, 0.012], [1.43, 0.048, 0.05, 0.006]], 10)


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


## The patch of face the painted masks cover: x and y range around HEAD_AT.
## Keep in step with AREA in tools/bake_faces.py.
const FACE_AREA := Rect2(-0.150, -0.180, 0.300, 0.280)
const FACES: Dictionary = {
	&"calm": preload("res://assets/faces/calm.png"),
	&"fierce": preload("res://assets/faces/fierce.png"),
	&"sleepy": preload("res://assets/faces/sleepy.png"),
	&"smug": preload("res://assets/faces/smug.png"),
}


## A sheet moulded to the front of the skull that carries the painted face.
func _build_face() -> ArrayMesh:
	var columns := 25
	var rows := 21
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for r in rows:
		var v := float(r) / (rows - 1)
		var y := lerpf(FACE_AREA.end.y, FACE_AREA.position.y, v)
		for c in columns:
			var u := float(c) / (columns - 1)
			# Seen from the front the fighter's right is on the left of the picture.
			var x := lerpf(FACE_AREA.end.x, FACE_AREA.position.x, u)
			points.append(_on_face(x, y, 0.004))
			var across := _on_face(x + 0.004, y, 0.0) - _on_face(x - 0.004, y, 0.0)
			var along := _on_face(x, y + 0.004, 0.0) - _on_face(x, y - 0.004, 0.0)
			normals.append((along.cross(across)).normalized() * (-1.0 if along.cross(across).z > 0.0 else 1.0))
			uvs.append(Vector2(u, v))
	for r in rows - 1:
		for c in columns - 1:
			var a := r * columns + c
			indices.append_array([a, a + 1, a + columns, a + 1, a + columns + 1, a + columns])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/anime_face.gdshader")
	paint.set_shader_parameter("masks", FACES.get(look.mood, FACES[&"calm"]))
	paint.set_shader_parameter("eye_color", look.eyes)
	paint.set_shader_parameter("brow_color", look.hair_color)
	paint.set_shader_parameter("skin_color", look.skin)
	mesh.surface_set_material(0, paint)
	return mesh


func _torso() -> void:
	s.home().paint(look.second).bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08)
	s.loft([
		[0.78, 0.075 * _w, 0.07], [0.83, 0.135 * _w, 0.105, 0.008], [0.92, 0.132 * _w, 0.098, 0.004],
		[1.02, 0.104 * _w, 0.080], [1.14, 0.134 * _w, 0.102, -0.006], [1.23, 0.148 * _w, 0.092, 0.002],
		[1.275, 0.096 * _w, 0.066, 0.010], [1.295, 0.056, 0.052, 0.012],
	], 16, 2.3)


func _arm(side: float) -> void:
	var upper := Bone.ARM_R if side > 0.0 else Bone.ARM_L
	var fore := Bone.FOREARM_R if side > 0.0 else Bone.FOREARM_L
	var x := 0.175 * side
	var g := lerpf(1.0, _w, 0.8)
	s.paint(look.skin, Sculpt.SKIN).move(Vector3(x, 0, 0)).bend(upper, fore, 1.045, 0.955)
	s.loft([
		[0.765, 0.028 * g, 0.026 * g], [0.86, 0.036 * g, 0.036 * g], [0.955, 0.040 * g, 0.041 * g], [1.0, 0.037 * g, 0.038 * g],
		[1.09, 0.044 * g, 0.045 * g], [1.20, 0.052 * g, 0.054 * g], [1.265, 0.044 * g, 0.048 * g], [1.29, 0.016, 0.018],
	], 10)


func _leg(side: float) -> void:
	var thigh := Bone.THIGH_R if side > 0.0 else Bone.THIGH_L
	var shin := Bone.SHIN_R if side > 0.0 else Bone.SHIN_L
	var g := lerpf(1.0, _w, 0.7)
	var hidden := 0.74 if _wears_skirt() else 1.0
	s.paint(look.second).move(Vector3(0.09 * side, 0, 0)).bend(thigh, shin, 0.51, 0.39)
	if look.outfit.has("gown") or look.outfit.has("robe"):
		# Under floor-length cloth only the ankles ever show; a full leg would poke through it.
		s.loft([[0.07, 0.036 * g, 0.038 * g], [0.20, 0.042 * g, 0.046 * g], [0.30, 0.030 * g, 0.032 * g]], 12)
		s.bind(Bone.FOOT_R if side > 0.0 else Bone.FOOT_L)
		_foot(look.second)
		return
	s.loft([
		[0.07, 0.036 * g, 0.038 * g], [0.20, 0.044 * g, 0.050 * g, 0.006], [0.31, 0.054 * g, 0.062 * g, 0.010], [0.43, 0.050 * g, 0.054 * g],
		[0.52, 0.058 * g, 0.062 * g], [0.68, 0.080 * g * hidden, 0.086 * g * hidden], [0.80, 0.088 * g * hidden, 0.094 * g * hidden], [0.86, 0.070 * g * hidden, 0.080 * g * hidden],
	], 12)
	s.bind(Bone.FOOT_R if side > 0.0 else Bone.FOOT_L)
	_foot(look.second)


func _wears_skirt() -> bool:
	return look.outfit.has("skirt") or look.outfit.has("gown") or look.outfit.has("robe")


func _foot(tone: Color) -> void:
	s.paint(tone)
	s.ball(Vector3(0, 0.05, -0.05), Vector3(0.048, 0.044, 0.115), 10, 6)


# --- Hair --------------------------------------------------------------------

func _hair() -> void:
	s.bind(Bone.HEAD).move(HEAD_AT).blend(look.hair_color, look.hair_tip, Sculpt.HAIR)


## Point on a shell around the skull: turn 0 is the face, 180 the back; lift 90 is the crown.
func _scalp(turn: float, lift: float, out: float = 1.0) -> Vector3:
	var yaw := deg_to_rad(turn)
	var pitch := deg_to_rad(lift)
	return Vector3(sin(yaw) * cos(pitch) * 0.184, 0.010 + sin(pitch) * 0.208, 0.012 - cos(yaw) * cos(pitch) * 0.192) * out


func _lock(turn: float, lift: float, length: float, width: float, drop: float = 1.0, flare: float = 1.15, bone: int = Bone.HEAD) -> void:
	var root := _scalp(turn, lift, 0.97)
	var outward := Vector3(sin(deg_to_rad(turn)), 0, -cos(deg_to_rad(turn)))
	var edge := _scalp(turn, 8.0, flare)
	var tip := edge + Vector3(0, -length * drop, 0) + outward * length * (1.0 - drop) * 0.9
	if bone == Bone.HEAD:
		s.bind(Bone.HEAD)
	s.lock([root, _scalp(turn, lerpf(lift, 8.0, 0.55), 1.08), edge, edge.lerp(tip, 0.6) + outward * 0.012, tip], width, 0.42, outward)


## The skullcap every hairstyle grows from, open around the face.
func hair_cap() -> void:
	_hair()
	s.end_color = look.hair_color
	var grid: Array[PackedVector3Array] = []
	for r in 8:
		var row := PackedVector3Array()
		for c in 20:
			var turn := 360.0 * c / 20.0
			var front := pow(maxf(0.0, cos(deg_to_rad(turn))), 0.6)
			var bottom := lerpf(-42.0, 21.0, front)
			row.append(_scalp(turn, lerpf(bottom, 89.0, r / 7.0), 1.03))
		grid.append(row)
	s.surface(grid, true, false, true)


## Straight-cut fringe with a parting.
func hair_bangs() -> void:
	_hair()
	for turn: float in [-58.0, -37.0, -17.0, 4.0, 24.0, 43.0, 61.0]:
		var side := absf(turn) / 60.0
		_lock(turn, 72.0, 0.055 + side * 0.10, 0.046, 1.0, 1.10)


## Fringe swept to one side, longer over one eye.
func hair_sweep() -> void:
	_hair()
	for i in 6:
		var turn := -52.0 + i * 20.0
		var root := _scalp(turn * 0.35 + 24.0, 70.0, 1.0)
		var middle := _scalp(turn * 0.8 + 6.0, 38.0, 1.14)
		var tip := _scalp(turn - 12.0, -4.0 - 16.0 * absf(i - 2.4) * 0.35, 1.12)
		s.lock([root, middle, tip], 0.050, 0.42, Vector3(sin(deg_to_rad(turn)), 0.1, -cos(deg_to_rad(turn))))
	for turn: float in [-72.0, 72.0]:
		_lock(turn, 60.0, 0.20, 0.040, 1.0, 1.08)


## Long strands framing the face down to the collar.
func hair_sides() -> void:
	_hair()
	for turn: float in [-78.0, -62.0, 62.0, 78.0]:
		_lock(turn, 58.0, 0.27, 0.036, 1.0, 1.06)


## Choppy bob.
func hair_short() -> void:
	_hair()
	if not (look.hair.has("bangs") or look.hair.has("sweep")):
		# A cropped fringe, so that nobody looks as if they are losing their hair.
		for turn: float in [-50.0, -27.0, -5.0, 17.0, 40.0]:
			_lock(turn, 60.0, 0.012 + absf(turn) * 0.0008, 0.050, 0.9, 1.08)
	for i in 12:
		var turn := 82.0 + i * 196.0 / 11.0
		_lock(turn, 50.0, 0.12 + 0.03 * (i % 3), 0.062, 0.92, 1.10)


## Loose hair to the shoulder blades.
func hair_long() -> void:
	_hair()
	for i in 11:
		var turn := 92.0 + i * 176.0 / 10.0
		_lock(turn, 52.0, 0.42 + 0.06 * (i % 3), 0.066, 0.97, 1.08)


## Swept-up spikes in two rows.
func hair_spikes() -> void:
	_hair()
	for row in 3:
		var count := 9 - row * 2
		for i in count:
			var turn := 70.0 + i * 220.0 / (count - 1)
			var root := _scalp(turn, 12.0 + row * 24.0, 0.95)
			var outward := (root - Vector3(0, -0.06, 0)).normalized()
			var reach := 0.125 + 0.035 * ((i + row) % 2)
			s.lock([root, root + outward * reach * 0.6 + Vector3(0, 0.015, 0), root + outward * reach + Vector3(0, 0.07 + row * 0.02, 0.03)], 0.066, 0.62, Vector3.UP if row < 2 else Vector3.BACK)
	for i in 5:
		var turn := -48.0 + i * 24.0
		var root := _scalp(turn, 66.0, 0.96)
		var out := Vector3(sin(deg_to_rad(turn)), 0, -cos(deg_to_rad(turn)))
		s.lock([root, _scalp(turn, 44.0, 1.24), _scalp(turn + 8.0, 4.0 + 8.0 * (i % 2), 1.20)], 0.050, 0.5, out)


func hair_twin_tails() -> void:
	_hair()
	for side: float in [1.0, -1.0]:
		var bone := Bone.TAIL_R if side > 0.0 else Bone.TAIL_L
		s.bind(bone).blend(look.hair_color, look.hair_tip, Sculpt.HAIR)
		for i in 5:
			var spread := (i - 2) * 0.030
			s.lock([
				Vector3(0.150 * side, 0.095, 0.06), Vector3(0.255 * side, 0.10, 0.08 + spread * 0.6),
				Vector3((0.315 + absf(spread) * 0.3) * side, -0.10, 0.10 + spread * 1.5), Vector3(0.275 * side, -0.36, 0.09 + spread * 2.0),
				Vector3((0.32 + 0.02 * (i % 2)) * side, -0.56 - 0.05 * (i % 3), 0.11 + spread * 1.4),
			], 0.055, 0.6, Vector3(side, 0, 0))
		s.paint(look.accent)
		s.ball(Vector3(0.186 * side, 0.098, 0.065), Vector3(0.026, 0.044, 0.044), 8, 5)


func hair_braid() -> void:
	_hair()
	s.bend(Bone.HEAD, Bone.CAPE, 1.42, 1.18)
	for i in 8:
		var y := -0.10 - i * 0.075
		var z := 0.19 + 0.03 * sin(i * 0.5)
		var size := lerpf(0.058, 0.032, i / 7.0)
		s.ball(Vector3(0.018 if i % 2 == 0 else -0.018, y, z), Vector3(size, 0.050, size * 0.8), 8, 5)
	s.lock([Vector3(0, -0.68, 0.2), Vector3(0.01, -0.76, 0.21), Vector3(0, -0.86, 0.2)], 0.034, 0.7, Vector3.BACK)


func hair_ponytail() -> void:
	_hair()
	for i in 6:
		var spread := (i - 2.5) * 0.030
		s.lock([Vector3(0, 0.14, 0.15), Vector3(spread * 0.6, 0.17, 0.27), Vector3(spread * 1.8, -0.04, 0.36), Vector3(spread * 2.4, -0.30 - 0.05 * (i % 2), 0.31)], 0.052, 0.6, Vector3.BACK)
	s.paint(look.accent)
	s.ball(Vector3(0, 0.145, 0.175), Vector3(0.042, 0.042, 0.026), 8, 5)


# --- Clothes -----------------------------------------------------------------

func _sides() -> Array[float]:
	return [1.0, -1.0]


func _skirt_bones() -> PackedInt32Array:
	return PackedInt32Array([Bone.SKIRT_F, Bone.SKIRT_R, Bone.SKIRT_B, Bone.SKIRT_L])


func wear_tunic() -> void:
	s.paint(look.main).bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08)
	s.loft([[0.95, 0.128 * _w, 0.100], [1.03, 0.114 * _w, 0.090], [1.14, 0.148 * _w, 0.116, -0.006], [1.235, 0.168 * _w, 0.108, 0.002], [1.295, 0.108 * _w, 0.080, 0.010]], 18, 2.3)


## Corset with lacing and a white blouse above it.
func wear_corset() -> void:
	s.paint(look.accent).bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08)
	s.loft([[1.08, 0.130 * _w, 0.102], [1.15, 0.147 * _w, 0.116, -0.008], [1.235, 0.166 * _w, 0.106, 0.002], [1.300, 0.090 * _w, 0.072, 0.010]], 18, 2.3)
	s.paint(look.second)
	s.loft([[0.94, 0.132 * _w, 0.104], [1.02, 0.112 * _w, 0.090], [1.10, 0.140 * _w, 0.112, -0.005], [1.145, 0.150 * _w, 0.122, -0.010]], 18, 2.3)
	s.paint(look.main, Sculpt.CLOTH, 0.0, 0.3)
	for i in 4:
		var y := 0.975 + i * 0.042
		for side in _sides():
			s.tube([Vector3(-0.020 * side, y, -0.104 - i * 0.006), Vector3(0.020 * side, y + 0.034, -0.106 - i * 0.007)], [0.004, 0.004], 5)


func wear_skirt() -> void:
	s.drape(Bone.HIPS, _skirt_bones(), 0.90, 0.60)
	s.paint(look.accent)
	s.loft([[0.572, 0.262, 0.250], [0.66, 0.222, 0.208], [0.76, 0.150, 0.140]], 36, 2.0, 9, 0.10, false)
	s.paint(look.main)
	s.loft([[0.605, 0.284, 0.276], [0.76, 0.232, 0.224], [0.90, 0.160 * _w, 0.140], [0.975, 0.118 * _w, 0.096]], 36, 2.0, 9, 0.10, false)
	s.paint(look.second)
	s.loft([[0.603, 0.290, 0.282], [0.625, 0.285, 0.277]], 36, 2.0, 9, 0.10, false)


func wear_sleeves() -> void:
	for side in _sides():
		s.move(Vector3(0.175 * side, 0, 0)).paint(look.accent)
		s.bend(Bone.ARM_R if side > 0.0 else Bone.ARM_L, Bone.FOREARM_R if side > 0.0 else Bone.FOREARM_L, 1.045, 0.955)
		s.loft([[1.06, 0.050, 0.050], [1.10, 0.078, 0.078], [1.20, 0.090, 0.086], [1.275, 0.062, 0.062], [1.305, 0.02, 0.02]], 14, 2.0, 7, 0.05)


func wear_gloves() -> void:
	for side in _sides():
		s.move(Vector3(0.175 * side, 0, 0)).paint(look.second)
		s.bend(Bone.ARM_R if side > 0.0 else Bone.ARM_L, Bone.FOREARM_R if side > 0.0 else Bone.FOREARM_L, 1.045, 0.955)
		s.loft([[0.755, 0.034, 0.032], [0.86, 0.042, 0.042], [0.95, 0.052, 0.052]], 10)
		s.paint(look.metal, Sculpt.METAL)
		s.loft([[0.945, 0.055, 0.055], [0.965, 0.056, 0.056]], 10)


func wear_belt() -> void:
	s.bind(Bone.HIPS).paint(look.second.lerp(Color("5a3524"), 0.55))
	s.loft([[0.935, 0.146 * _w, 0.114], [0.985, 0.130 * _w, 0.104]], 18, 2.3)
	s.paint(look.metal, Sculpt.METAL)
	s.box(Vector3(0.062, 0.058, 0.020), Vector3(0, 0.960, -0.114))
	s.paint(look.second)
	s.box(Vector3(0.030, 0.026, 0.024), Vector3(0, 0.960, -0.116))


func wear_boots() -> void:
	for side in _sides():
		s.move(Vector3(0.09 * side, 0, 0)).paint(look.second)
		s.bind(Bone.SHIN_R if side > 0.0 else Bone.SHIN_L)
		s.loft([[0.06, 0.046, 0.050], [0.18, 0.052, 0.058, 0.006], [0.31, 0.064, 0.072, 0.010], [0.385, 0.066, 0.074, 0.006]], 12)
		s.paint(look.main)
		s.loft([[0.365, 0.072, 0.080, 0.006], [0.405, 0.076, 0.084, 0.006]], 12)
		s.paint(look.metal, Sculpt.METAL)
		for y: float in [0.14, 0.24]:
			s.box(Vector3(0.040, 0.026, 0.016), Vector3(0, y, -0.058 - y * 0.02))
		s.bind(Bone.FOOT_R if side > 0.0 else Bone.FOOT_L).paint(look.second)
		s.ball(Vector3(0, 0.056, -0.058), Vector3(0.056, 0.052, 0.128), 12, 7)
		s.paint(look.second.darkened(0.45))
		s.box(Vector3(0.094, 0.026, 0.225), Vector3(0, 0.013, -0.045))


## Cape hanging from the shoulders in deep folds, with a coloured lining.
func wear_cape() -> void:
	for layer in 2:
		s.paint(look.main if layer == 0 else look.main.darkened(0.45))
		var grid: Array[PackedVector3Array] = []
		for r in 9:
			var t := r / 8.0
			var row := PackedVector3Array()
			for c in 17:
				var u := c / 16.0 * 2.0 - 1.0
				var arc := u * lerpf(1.45, 1.05, t)
				var wide := lerpf(0.178 * _w, 0.43, pow(t, 0.75))
				var deep := lerpf(0.118, 0.40, pow(t, 0.62))
				var fold := cos(u * PI * 4.0) * 0.024 * t
				var hem := (0.045 * absf(sin(u * PI * 3.5))) * t
				row.append(Vector3(sin(arc) * wide, lerpf(1.295, 0.34, t) + hem, cos(arc) * (deep + fold) - layer * 0.014))
			if layer == 1:
				row.reverse()
			grid.append(row)
		s.bend(Bone.CAPE, Bone.CAPE_TIP, 1.05, 0.55)
		s.surface(grid, false, false, false)
	s.bind(Bone.CHEST).paint(look.main)
	s.loft([[1.225, 0.205 * _w, 0.135, 0.004], [1.285, 0.160 * _w, 0.112, 0.008], [1.335, 0.088, 0.080, 0.010]], 18, 2.2)
	s.paint(look.metal, Sculpt.METAL)
	s.ball(Vector3(0, 1.265, -0.118), Vector3(0.026, 0.026, 0.014), 10, 5)


## Raised hood with a peak, open around the face.
func wear_hood() -> void:
	for layer in 2:
		s.bind(Bone.HEAD).move(HEAD_AT).paint(look.main if layer == 0 else look.main.darkened(0.5))
		var out := 1.22 - layer * 0.035
		var grid: Array[PackedVector3Array] = []
		for r in 9:
			var t := r / 8.0
			var row := PackedVector3Array()
			for c in 17:
				var u := c / 16.0 * 2.0 - 1.0
				# Columns run from one cheek over the crown to the other; rows run front to back.
				var over := u * lerpf(2.18, PI, smoothstep(0.1, 0.75, t))
				var depth := lerpf(-0.128, 0.232, t)
				var size := sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, t - 0.32) / 0.68, 2.0)))
				var peak := (1.0 - absf(u)) * lerpf(0.030, 0.0, t)
				row.append(Vector3(sin(over) * 0.186 * size * out, cos(over) * 0.205 * size * out + 0.004 + peak, depth - absf(u) * 0.020 * (1.0 - t)))
			if layer == 1:
				row.reverse()
			grid.append(row)
		s.surface(grid, false, false, false)
	s.paint(look.metal, Sculpt.CLOTH, 0.0, 0.5)
	var trim: Array = []
	var thick: Array = []
	for c in 17:
		var u := c / 16.0 * 2.0 - 1.0
		var over := u * 2.18
		trim.append(Vector3(sin(over) * 0.227, cos(over) * 0.250 + 0.004 + (1.0 - absf(u)) * 0.030, -0.130 - absf(u) * 0.020))
		thick.append(0.009)
	s.tube(trim, thick, 6)
	# Folds gathered at the neck.
	s.home().bend(Bone.CHEST, Bone.HEAD, 1.32, 1.42).paint(look.main)
	s.loft([[1.265, 0.150, 0.125, 0.020], [1.325, 0.150, 0.135, 0.030], [1.385, 0.118, 0.118, 0.045]], 16)


# --- More hair ---------------------------------------------------------------

## Big loose curls down to the waist.
func hair_wavy() -> void:
	_hair()
	for i in 10:
		var turn := 88.0 + i * 184.0 / 9.0
		var out := Vector3(sin(deg_to_rad(turn)), 0, -cos(deg_to_rad(turn)))
		var across := Vector3(-out.z, 0, out.x)
		var root := _scalp(turn, 52.0, 0.97)
		var edge := _scalp(turn, 6.0, 1.14)
		var swing := 0.035 if i % 2 == 0 else -0.035
		s.lock([
			root, edge, edge + Vector3(0, -0.16, 0) + across * swing + out * 0.02,
			edge + Vector3(0, -0.32, 0) - across * swing, edge + Vector3(0, -0.48 - 0.05 * (i % 3), 0) + across * swing + out * 0.03,
		], 0.068, 0.5, out)


func hair_bun() -> void:
	_hair()
	s.ball(Vector3(0, 0.150, 0.165), Vector3(0.082, 0.078, 0.070), 12, 7)
	s.lock([Vector3(-0.05, 0.10, 0.20), Vector3(0.02, 0.17, 0.245), Vector3(0.09, 0.13, 0.18)], 0.030, 0.6, Vector3.BACK)
	s.paint(look.metal, Sculpt.METAL)
	s.tube([Vector3(-0.15, 0.20, 0.17), Vector3(0.15, 0.12, 0.17)], [0.008, 0.008], 6)


func hair_topknot() -> void:
	_hair()
	for i in 5:
		var spread := (i - 2) * 0.045
		s.lock([Vector3(0, 0.175, 0.07), Vector3(spread * 0.5, 0.30, 0.12), Vector3(spread * 1.6, 0.36, 0.24), Vector3(spread * 2.4, 0.26 - absf(spread), 0.38)], 0.046, 0.6, Vector3.UP)
	s.paint(look.accent)
	s.ball(Vector3(0, 0.205, 0.075), Vector3(0.040, 0.030, 0.040), 8, 5)


## Shaved sides and a swept crest.
func hair_crest() -> void:
	_hair()
	for i in 7:
		var lift := 40.0 + i * 20.0
		var turn := 0.0 if lift < 90.0 else 180.0
		var pitch := lift if lift < 90.0 else 180.0 - lift
		var root := _scalp(turn, pitch, 0.95)
		var out := root.normalized()
		s.lock([root, root + out * 0.10 + Vector3(0, 0.02, 0.02), root + out * 0.17 + Vector3(0.02, 0.02, 0.09)], 0.058, 0.8, Vector3.RIGHT)


func hair_beard() -> void:
	_hair()
	for turn: float in [-52.0, -30.0, -10.0, 10.0, 30.0, 52.0]:
		var out := Vector3(sin(deg_to_rad(turn)), 0, -cos(deg_to_rad(turn)))
		var x := sin(deg_to_rad(turn)) * 0.12
		s.lock([Vector3(x, -0.125, _front(x, -0.125) + 0.012), Vector3(x * 0.8, -0.20, -0.13) + out * 0.02, Vector3(x * 0.4, -0.31, -0.12)], 0.036, 0.6, out)


# --- More clothes ------------------------------------------------------------

func _arm_bones(side: float) -> void:
	s.bend(Bone.ARM_R if side > 0.0 else Bone.ARM_L, Bone.FOREARM_R if side > 0.0 else Bone.FOREARM_L, 1.045, 0.955)


func wear_trousers() -> void:
	for side in _sides():
		s.move(Vector3(0.09 * side, 0, 0)).paint(look.second.lightened(0.08))
		s.bend(Bone.THIGH_R if side > 0.0 else Bone.THIGH_L, Bone.SHIN_R if side > 0.0 else Bone.SHIN_L, 0.51, 0.39)
		s.loft([[0.30, 0.074, 0.080, 0.006], [0.42, 0.080, 0.084], [0.62, 0.092, 0.098], [0.80, 0.098, 0.104], [0.88, 0.080, 0.090]], 14)


## Wide pleated trousers.
func wear_hakama() -> void:
	for side in _sides():
		s.move(Vector3(0.09 * side, 0, 0)).paint(look.second.lightened(0.05))
		s.bend(Bone.THIGH_R if side > 0.0 else Bone.THIGH_L, Bone.SHIN_R if side > 0.0 else Bone.SHIN_L, 0.55, 0.36)
		s.loft([[0.15, 0.150, 0.155, 0.01], [0.40, 0.126, 0.132], [0.66, 0.108, 0.112], [0.86, 0.092, 0.098], [0.93, 0.060, 0.080]], 24, 2.0, 7, 0.09, false)


## Long coat, open at the front, with lapels and a flared tail.
func wear_coat() -> void:
	s.paint(look.main).bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08)
	_open_shell([[0.94, 0.150 * _w, 0.122, 0.62], [1.03, 0.132 * _w, 0.106, 0.50], [1.14, 0.162 * _w, 0.126, 0.42], [1.235, 0.186 * _w, 0.120, 0.40], [1.305, 0.118 * _w, 0.092, 0.55]])
	s.drape(Bone.HIPS, _skirt_bones(), 0.92, 0.45)
	_open_shell([[0.36, 0.330, 0.330, 0.85], [0.60, 0.246, 0.236, 0.72], [0.80, 0.182, 0.164, 0.64], [0.955, 0.150 * _w, 0.122, 0.62]])
	for side in _sides():
		s.move(Vector3(0.175 * side, 0, 0)).paint(look.main)
		_arm_bones(side)
		s.loft([[0.80, 0.066, 0.064], [0.95, 0.056, 0.056], [1.09, 0.060, 0.062], [1.21, 0.068, 0.070], [1.285, 0.050, 0.054], [1.31, 0.014, 0.016]], 12)
		s.paint(look.metal)
		s.loft([[0.790, 0.071, 0.069], [0.855, 0.070, 0.068]], 12)
		# Lapel.
		s.home().bind(Bone.CHEST).paint(look.accent)
		s.sheet(_quad(Vector3(0.045 * side, 1.31, -0.094), Vector3(0.112 * side, 1.29, -0.090), Vector3(0.100 * side, 1.16, -0.126), Vector3(0.052 * side, 1.08, -0.118)))
	s.home().bind(Bone.CHEST).paint(look.main)
	s.loft([[1.285, 0.112, 0.092, 0.014], [1.375, 0.100, 0.100, 0.030]], 16, 2.0, 0, 0.0, false)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> Array[PackedVector3Array]:
	return [PackedVector3Array([a, b]), PackedVector3Array([d, c])]


## Rings with a gap at the front: [y, half width, half depth, half gap in radians].
## `ragged` tears the lowest ring into strips that hang up to that much longer or shorter.
func _open_shell(rings: Array, ragged: float = 0.0) -> void:
	var tone := s.color
	for layer in 2:
		s.color = tone if layer == 0 else tone.darkened(0.45)
		s.end_color = s.color
		var grid: Array[PackedVector3Array] = []
		for ring: Array in rings:
			var row := PackedVector3Array()
			for c in 21:
				var angle := lerpf(ring[3], TAU - ring[3], c / 20.0)
				var y: float = ring[0]
				if ragged > 0.0 and ring == rings[0]:
					y += ragged * (sin(c * 2.6) * 0.6 + (0.6 if c % 2 == 0 else -0.6))
				row.append(Vector3(sin(angle) * (ring[1] - layer * 0.010), y, -cos(angle) * (ring[2] - layer * 0.010)))
			if layer == 1:
				row.reverse()
			grid.append(row)
		s.surface(grid, false, false, false)
	s.color = tone
	s.end_color = tone


func wear_vest() -> void:
	s.paint(look.accent).bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08)
	s.loft([[0.94, 0.136 * _w, 0.106], [1.03, 0.118 * _w, 0.094], [1.14, 0.150 * _w, 0.116, -0.004], [1.235, 0.168 * _w, 0.108, 0.002], [1.310, 0.080 * _w, 0.070, 0.012]], 18, 2.3)
	s.paint(look.main)
	_open_shell([[0.92, 0.148 * _w, 0.118, 0.34], [1.03, 0.130 * _w, 0.106, 0.32], [1.14, 0.160 * _w, 0.126, 0.42], [1.245, 0.168 * _w, 0.114, 0.62], [1.300, 0.110 * _w, 0.090, 0.9]])
	s.paint(look.metal, Sculpt.METAL)
	for i in 3:
		s.ball(Vector3(0.030, 0.96 + i * 0.055, -0.112 - i * 0.004), Vector3(0.009, 0.009, 0.006), 6, 4)


func wear_shirt_sleeves() -> void:
	for side in _sides():
		s.move(Vector3(0.175 * side, 0, 0)).paint(look.accent)
		_arm_bones(side)
		s.loft([[0.79, 0.044, 0.042], [0.83, 0.072, 0.070], [0.95, 0.066, 0.066], [1.09, 0.062, 0.064], [1.21, 0.070, 0.070], [1.285, 0.050, 0.054], [1.31, 0.014, 0.016]], 12)


## Fitted plate over the chest with a raised collar and tassets.
func wear_armor() -> void:
	s.paint(look.main, Sculpt.METAL).bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08)
	s.loft([[1.04, 0.124 * _w, 0.100], [1.12, 0.156 * _w, 0.132, -0.014], [1.20, 0.178 * _w, 0.138, -0.014], [1.265, 0.158 * _w, 0.110], [1.305, 0.090 * _w, 0.078, 0.010]], 16, 2.6)
	s.paint(look.metal, Sculpt.METAL)
	s.loft([[1.025, 0.130 * _w, 0.106], [1.050, 0.131 * _w, 0.107]], 16, 2.6)
	s.loft([[1.290, 0.112 * _w, 0.090, 0.010], [1.345, 0.100, 0.094, 0.016]], 16, 2.0, 0, 0.0, false)
	s.paint(glow, Sculpt.CLOTH, 0.9, 0.4)
	s.tube([Vector3(0, 1.165, -0.150), Vector3(0, 1.165, -0.168)], [0.028, 0.018], 6)
	s.bind(Bone.HIPS)
	for i in 6:
		var angle := deg_to_rad(-75.0 + i * 30.0) + (0.0 if i < 3 else 0.0)
		s.move(Vector3(sin(angle) * 0.146 * _w, 0.90, -cos(angle) * 0.122), Vector3(16, -rad_to_deg(angle), 0))
		s.paint(look.main if i % 2 == 0 else look.main.darkened(0.2), Sculpt.METAL)
		s.box(Vector3(0.078, 0.120, 0.018), Vector3.ZERO, Vector3.ZERO, 0.85)
	s.home()


func wear_pauldrons() -> void:
	for side in _sides():
		s.bind(Bone.ARM_R if side > 0.0 else Bone.ARM_L)
		for i in 3:
			s.move(Vector3((0.196 + i * 0.012) * side, 1.262 - i * 0.050, 0), Vector3(0, 0, -20.0 * side))
			s.paint(look.main if i % 2 == 0 else look.main.darkened(0.18), Sculpt.METAL)
			var size := 0.094 - i * 0.010
			s.loft([[-0.040, size, size * 0.95], [0.000, size * 0.94, size * 0.90], [0.040, size * 0.55, size * 0.55], [0.052, 0.010, 0.010]], 12, 2.5)
			s.paint(look.metal, Sculpt.METAL)
			s.loft([[-0.046, size * 1.04, size * 0.99], [-0.034, size * 1.04, size * 0.99]], 12, 2.5)
	s.home()


## Shattered glass shoulder: tall shards standing off the armour.
func wear_shards() -> void:
	for side in _sides():
		s.bind(Bone.ARM_R if side > 0.0 else Bone.ARM_L)
		for i in 4:
			var lean := 20.0 + i * 22.0
			s.move(Vector3(0.200 * side, 1.27 - i * 0.012, 0.045 - i * 0.030), Vector3(12.0 - i * 9.0, 0, -lean * side))
			s.paint(look.main.lerp(Color.WHITE, 0.45 - i * 0.06), Sculpt.METAL, 0.18)
			s.tube([Vector3.ZERO, Vector3(0, 0.05, 0), Vector3(0, 0.20 - i * 0.022, 0)], [0.018, 0.034, 0.002], 4, 0.6)
	s.home()


func wear_bracers() -> void:
	for side in _sides():
		s.move(Vector3(0.175 * side, 0, 0))
		s.bind(Bone.FOREARM_R if side > 0.0 else Bone.FOREARM_L).paint(look.main, Sculpt.METAL)
		s.loft([[0.775, 0.046, 0.044], [0.86, 0.056, 0.056], [0.955, 0.064, 0.064]], 8)
		s.paint(look.metal, Sculpt.METAL)
		for y: float in [0.782, 0.945]:
			s.loft([[y - 0.010, 0.052 + (y - 0.782) * 0.1, 0.051 + (y - 0.782) * 0.1], [y + 0.010, 0.053 + (y - 0.782) * 0.1, 0.052 + (y - 0.782) * 0.1]], 8)


func wear_greaves() -> void:
	for side in _sides():
		s.move(Vector3(0.09 * side, 0, 0))
		s.bind(Bone.SHIN_R if side > 0.0 else Bone.SHIN_L).paint(look.main, Sculpt.METAL)
		s.loft([[0.07, 0.052, 0.056], [0.20, 0.060, 0.068, 0.004], [0.34, 0.072, 0.080, 0.006], [0.44, 0.062, 0.070]], 10, 2.4)
		s.paint(look.metal, Sculpt.METAL)
		s.tube([Vector3(0, 0.39, -0.062), Vector3(0, 0.45, -0.092), Vector3(0, 0.53, -0.070)], [0.044, 0.050, 0.004], 6, 0.5)
		s.bind(Bone.FOOT_R if side > 0.0 else Bone.FOOT_L).paint(look.main.darkened(0.15), Sculpt.METAL)
		s.move(Vector3(0.09 * side, 0.052, 0))
		s.loft_z([[0.050, 0.044, 0.030], [0.0, 0.056, 0.050], [-0.10, 0.054, 0.042], [-0.190, 0.016, 0.018]], 8)
	s.home()


## Scarf wound at the neck with two tails that fly behind.
func wear_scarf() -> void:
	s.home().bend(Bone.CHEST, Bone.HEAD, 1.33, 1.45).paint(look.accent)
	s.loft([[1.270, 0.118, 0.106, 0.006], [1.315, 0.132, 0.120, 0.004], [1.365, 0.116, 0.110, 0.004], [1.395, 0.090, 0.088, 0.006]], 16, 2.0, 5, 0.05)
	s.bend(Bone.CAPE, Bone.CAPE_TIP, 1.05, 0.60)
	for side in _sides():
		var grid: Array[PackedVector3Array] = []
		for r in 8:
			var t := r / 7.0
			var x := (0.050 + t * 0.060) * side
			var wave := sin(t * 7.0 + side) * 0.022
			var wide := lerpf(0.040, 0.062, t)
			grid.append(PackedVector3Array([Vector3(x - wide, 1.33 - t * (0.66 + 0.08 * side), 0.13 + t * 0.15 + wave), Vector3(x + wide, 1.33 - t * (0.70 + 0.08 * side), 0.13 + t * 0.15 - wave)]))
		s.sheet(grid)


## Wolf-pelt collar.
func wear_fur() -> void:
	s.bind(Bone.CHEST).blend(Color("6d6a78"), Color("d9d4dc"))
	for ring in 2:
		for i in 16:
			var turn := TAU * (i + ring * 0.5) / 16.0
			var out := Vector3(sin(turn), 0, -cos(turn))
			var root := Vector3(out.x * 0.105, 1.325 - ring * 0.020, out.z * 0.088 + 0.012)
			s.lock([root, root + out * 0.075 + Vector3(0, 0.004, 0), root + out * (0.115 + ring * 0.020) + Vector3(0, -0.060 - ring * 0.020, 0)], 0.036, 0.6, Vector3.UP)


## Ankle-length gown with a split overskirt.
func wear_gown() -> void:
	s.drape(Bone.HIPS, _skirt_bones(), 0.90, 0.35)
	s.paint(look.accent)
	s.loft([[0.09, 0.340, 0.335], [0.40, 0.272, 0.266], [0.72, 0.202, 0.194], [0.95, 0.118 * _w, 0.096]], 40, 2.0, 10, 0.08, false)
	s.paint(look.main)
	_open_shell([[0.16, 0.385, 0.375, 0.62], [0.45, 0.300, 0.294, 0.46], [0.74, 0.224, 0.216, 0.34], [0.965, 0.132 * _w, 0.108, 0.24]])
	s.paint(look.metal, Sculpt.METAL)
	_open_shell([[0.150, 0.392, 0.382, 0.61], [0.185, 0.380, 0.371, 0.60]])


## Straight priestly robe down to the shins.
func wear_robe() -> void:
	s.paint(look.main).drape(Bone.HIPS, _skirt_bones(), 0.88, 0.35)
	s.loft([[0.16, 0.258, 0.250], [0.50, 0.206, 0.196], [0.80, 0.162 * _w, 0.140], [0.96, 0.138 * _w, 0.112]], 28, 2.0, 6, 0.06, false)
	s.paint(look.accent)
	s.box(Vector3(0.105, 0.60, 0.012), Vector3(0, 0.60, -0.186), Vector3(8, 0, 0), 0.9)
	wear_tunic()
	for side in _sides():
		s.move(Vector3(0.175 * side, 0, 0)).paint(look.main)
		_arm_bones(side)
		s.loft([[0.80, 0.118, 0.110], [0.95, 0.084, 0.082], [1.10, 0.066, 0.068], [1.22, 0.070, 0.072], [1.285, 0.050, 0.054], [1.31, 0.014, 0.016]], 14)
		s.paint(look.metal)
		s.loft([[0.788, 0.122, 0.114], [0.812, 0.121, 0.113]], 14)
	s.home()


func wear_sash() -> void:
	s.bind(Bone.HIPS).paint(look.accent)
	s.loft([[0.925, 0.150 * _w, 0.118], [0.965, 0.146 * _w, 0.118], [1.005, 0.130 * _w, 0.106]], 18, 2.3)
	s.drape(Bone.HIPS, _skirt_bones(), 0.90, 0.55)
	var out := 0.012
	if look.outfit.has("robe"):
		out = 0.050
	elif _wears_skirt():
		out = 0.105
	elif look.outfit.has("hakama"):
		out = 0.030
	for i in 2:
		var x := 0.080 + i * 0.045
		var lift := out + 0.014 * (1 - i)
		s.sheet([
			PackedVector3Array([Vector3(x - 0.030, 0.96, -0.122 - lift * 0.4), Vector3(x + 0.030, 0.96, -0.112 - lift * 0.4)]),
			PackedVector3Array([Vector3(x - 0.034, 0.78, -0.168 - lift), Vector3(x + 0.038, 0.78, -0.152 - lift)]),
			PackedVector3Array([Vector3(x - 0.042, 0.56 + i * 0.05, -0.196 - lift), Vector3(x + 0.046, 0.53 + i * 0.05, -0.178 - lift)]),
		])


func wear_apron() -> void:
	s.drape(Bone.HIPS, _skirt_bones(), 0.90, 0.60).paint(look.accent)
	var grid: Array[PackedVector3Array] = []
	for r in 5:
		var t := r / 4.0
		var row := PackedVector3Array()
		for c in 9:
			var angle := (c / 8.0 * 2.0 - 1.0) * lerpf(0.75, 0.62, t)
			var y := lerpf(0.965, 0.640, t) + (0.020 * absf(sin(c * PI * 0.5)) if r == 4 else 0.0)
			row.append(Vector3(sin(angle) * lerpf(0.130, 0.300, t), y, -cos(angle) * lerpf(0.108, 0.292, pow(t, 0.8)) - 0.018))
		grid.append(row)
	s.sheet(grid)
	s.bind(Bone.HIPS)
	for side in _sides():
		s.lock([Vector3(0.01 * side, 0.965, 0.118), Vector3(0.10 * side, 1.03, 0.150), Vector3(0.14 * side, 0.93, 0.145)], 0.042, 0.4, Vector3.BACK)


## Stripes of candy piping and gumdrop studs.
func wear_candy() -> void:
	s.bind(Bone.CHEST)
	for i in 5:
		s.paint(look.accent if i % 2 == 0 else look.main, Sculpt.METAL)
		var y := 1.05 + i * 0.044
		s.loft([[y, 0.160 * _w - absf(i - 3) * 0.006, 0.126 - absf(i - 3) * 0.005], [y + 0.040, 0.162 * _w - absf(i - 3) * 0.006, 0.128 - absf(i - 3) * 0.005]], 16, 2.4)
	var drops: Array[Color] = [Color("ff6f91"), Color("6fd08c"), Color("ffd257"), Color("7db8ff")]
	for i in 4:
		s.paint(drops[i], Sculpt.METAL)
		s.ball(Vector3(-0.075 + i * 0.05, 1.245 - absf(i - 1.5) * 0.006, -0.122), Vector3(0.020, 0.024, 0.014), 8, 5)


# --- Things worn on the head -------------------------------------------------

func _crown_at() -> void:
	s.bind(Bone.HEAD).move(HEAD_AT)


func wear_tricorn() -> void:
	_crown_at()
	s.paint(look.second)
	s.move(HEAD_AT + Vector3(0, 0.02, 0.0), Vector3(-8, 0, 0))
	s.loft([[0.120, 0.196, 0.206, 0.006], [0.190, 0.176, 0.184, 0.008], [0.250, 0.130, 0.136, 0.010], [0.268, 0.020, 0.020, 0.010]], 18)
	var grid: Array[PackedVector3Array] = []
	for r in 3:
		var row := PackedVector3Array()
		for c in 25:
			var angle := TAU * c / 24.0
			var point := 0.5 + 0.5 * cos(angle * 3.0)
			var wide := lerpf(0.196, lerpf(0.262, 0.400, point), r / 2.0)
			var lift := lerpf(0.128, lerpf(0.225, 0.140, point), r / 2.0)
			row.append(Vector3(sin(angle) * wide, lift, -cos(angle) * wide))
		grid.append(row)
	s.sheet(grid, 0.020)
	s.paint(look.metal, Sculpt.METAL)
	var rim: Array = []
	var thick: Array = []
	for point in grid[2]:
		rim.append(point)
		thick.append(0.009)
	s.tube(rim, thick, 5)
	s.blend(look.accent, look.main)
	for i in 3:
		s.lock([Vector3(-0.150, 0.190, 0.05), Vector3(-0.255, 0.330 - i * 0.03, 0.12 + i * 0.03), Vector3(-0.27 + i * 0.03, 0.36 - i * 0.05, 0.30), Vector3(-0.20, 0.22 - i * 0.04, 0.42 - i * 0.03)], 0.050, 0.35, Vector3.LEFT)


func wear_cat_ears() -> void:
	for side in _sides():
		_crown_at()
		s.paint(look.hair_color, Sculpt.HAIR)
		s.tube([Vector3(0.105 * side, 0.130, 0.0), Vector3(0.128 * side, 0.215, 0.0), Vector3(0.142 * side, 0.300, 0.01)], [0.070, 0.046, 0.003], 7, 0.5)
		s.paint(Color("f2a7a0"))
		s.tube([Vector3(0.108 * side, 0.150, -0.022), Vector3(0.128 * side, 0.205, -0.022), Vector3(0.139 * side, 0.265, -0.008)], [0.040, 0.028, 0.003], 6, 0.4)


func wear_cat_tail() -> void:
	s.home().bind(Bone.SKIRT_B).blend(look.hair_color, look.hair_tip, Sculpt.HAIR)
	var path := Sculpt.smooth_path([Vector3(0, 0.88, 0.10), Vector3(0.04, 0.74, 0.30), Vector3(0.10, 0.80, 0.52), Vector3(0.06, 1.02, 0.60), Vector3(-0.02, 1.12, 0.52)], 14)
	var radii: Array = []
	for i in path.size():
		radii.append(0.030 + 0.014 * sin(i / 14.0 * PI))
	s.tube(Array(path), radii, 8)


func wear_whiskers() -> void:
	_crown_at()
	s.paint(Color("fffaf0"), Sculpt.CLOTH, 0.3, 0.0)
	for side in _sides():
		for i in 3:
			s.tube([Vector3(0.070 * side, -0.105 - i * 0.012, _front(0.07, -0.105) - 0.004), Vector3(0.200 * side, -0.085 - i * 0.032, -0.145)], [0.0035, 0.001], 4)
	s.paint(Color("6a3a3a"), Sculpt.CLOTH, 0.0, 0.2)
	s.ball(Vector3(0, -0.088, _front(0, -0.088) - 0.006), Vector3(0.013, 0.009, 0.008), 6, 4)


## Spiked crown of ice or gold in the metal colour.
func wear_crown() -> void:
	_crown_at()
	s.move(HEAD_AT + Vector3(0, 0.085, 0.004), Vector3(-10, 0, 0))
	s.paint(look.metal, Sculpt.METAL)
	s.loft([[0.040, 0.188, 0.196], [0.078, 0.192, 0.200]], 20, 2.0, 0, 0.0, false)
	for i in 9:
		var turn := TAU * i / 9.0
		var tall := 0.115 + 0.075 * maxf(0.0, cos(turn))
		var out := Vector3(sin(turn) * 0.190, 0.066, -cos(turn) * 0.198)
		s.tube([out, out * Vector3(1.05, 1, 1.05) + Vector3(0, tall * 0.4, 0), out * Vector3(1.12, 1, 1.12) + Vector3(0, tall, 0)], [0.026, 0.019, 0.002], 4)
	s.paint(glow, Sculpt.METAL, 0.8)
	s.ball(Vector3(0, 0.070, -0.206), Vector3(0.022, 0.030, 0.012), 8, 5)


func wear_tiara() -> void:
	_crown_at()
	s.paint(look.metal, Sculpt.METAL)
	for i in 5:
		var turn := deg_to_rad((i - 2) * 24.0)
		var root := Vector3(sin(turn) * 0.180, 0.148, -cos(turn) * 0.188)
		s.tube([root, root * Vector3(1.05, 1, 1.05) + Vector3(0, 0.09 - absf(i - 2) * 0.026, 0)], [0.017, 0.002], 4)
	s.tube([Vector3(-0.185, 0.135, -0.04), Vector3(-0.12, 0.146, -0.15), Vector3(0, 0.150, -0.198), Vector3(0.12, 0.146, -0.15), Vector3(0.185, 0.135, -0.04)], [0.010, 0.010, 0.010, 0.010, 0.010], 6)
	s.paint(glow, Sculpt.METAL, 0.8)
	s.ball(Vector3(0, 0.166, -0.204), Vector3(0.016, 0.020, 0.010), 7, 5)


## Large bow on top of the head.
func wear_ribbon() -> void:
	_crown_at()
	s.paint(look.accent if look.main.get_luminance() < 0.05 else look.main)
	for side in _sides():
		s.lock([Vector3(0.0, 0.205, 0.03), Vector3(0.10 * side, 0.300, 0.03), Vector3(0.185 * side, 0.245, 0.04)], 0.058, 0.4, Vector3.FORWARD, 0.45)
		s.lock([Vector3(0.0, 0.205, 0.05), Vector3(0.12 * side, 0.175, 0.13), Vector3(0.15 * side, 0.02, 0.19)], 0.030, 0.3, Vector3.BACK)
	s.ball(Vector3(0, 0.212, 0.025), Vector3(0.026, 0.030, 0.026), 8, 5)


func wear_horns() -> void:
	_crown_at()
	for side in _sides():
		s.blend(look.metal.darkened(0.3), look.metal, Sculpt.METAL)
		s.tube([Vector3(0.095 * side, 0.140, -0.07), Vector3(0.150 * side, 0.235, -0.10), Vector3(0.185 * side, 0.300, -0.05), Vector3(0.165 * side, 0.385, 0.03)], [0.034, 0.028, 0.018, 0.002], 7)


## Fin-shaped ears.
func wear_fins() -> void:
	_crown_at()
	for side in _sides():
		s.blend(look.main, glow, Sculpt.METAL)
		for i in 4:
			s.lock([Vector3(0.165 * side, -0.03, 0.01), Vector3(0.235 * side, 0.045 - i * 0.038, 0.05), Vector3((0.305 - i * 0.022) * side, 0.120 - i * 0.070, 0.10)], 0.030, 0.3, Vector3.BACK)


## Lower-face mask.
func wear_mask() -> void:
	_crown_at()
	s.paint(look.second, Sculpt.METAL)
	var grid: Array[PackedVector3Array] = []
	for r in 5:
		var y := lerpf(-0.192, -0.078, r / 4.0)
		var row := PackedVector3Array()
		for c in 13:
			var wide := lerpf(0.030, 0.150, sqrt(r / 4.0))
			var x := lerpf(-wide, wide, c / 12.0)
			row.append(_on_face(x, y, 0.010 + (0.012 if c == 6 else 0.0)))
		grid.append(row)
	s.surface(grid, false, false, false)
	s.paint(glow, Sculpt.CLOTH, 0.9, 0.0)
	for side in _sides():
		s.tube([_on_face(0.045 * side, -0.112, 0.014), _on_face(0.085 * side, -0.122, 0.014)], [0.005, 0.003], 5)


## A thin glowing visor over the eyes.
func wear_visor() -> void:
	_crown_at()
	s.paint(glow, Sculpt.METAL, 1.0, 0.3)
	var grid: Array[PackedVector3Array] = []
	for r in 2:
		var row := PackedVector3Array()
		for c in 15:
			var x := lerpf(-0.160, 0.160, c / 14.0)
			row.append(_on_face(x, 0.045 + r * 0.030 + absf(x) * 0.10, 0.016))
		grid.append(row)
	s.surface(grid, false, false, false)
	s.paint(look.second, Sculpt.METAL)
	for side in _sides():
		s.ball(Vector3(0.176 * side, 0.03, 0.01), Vector3(0.020, 0.044, 0.044), 8, 5)


func wear_headband() -> void:
	_crown_at()
	s.paint(look.accent)
	s.loft([[0.058, 0.205, 0.214, 0.006], [0.078, 0.207, 0.216, 0.006], [0.100, 0.203, 0.212, 0.007]], 26, 2.0, 0, 0.0, false)
	for side in _sides():
		s.lock([Vector3(0.012 * side, 0.080, 0.198), Vector3(0.05 * side, 0.06, 0.30), Vector3(0.07 * side, -0.08, 0.40 + 0.03 * side)], 0.030, 0.3, Vector3.BACK, 0.4)


func wear_top_hat() -> void:
	s.bind(Bone.HEAD).move(HEAD_AT + Vector3(0.02, 0.05, 0.02), Vector3(-6, 0, -9)).paint(look.second)
	s.loft([[0.120, 0.275, 0.285], [0.138, 0.278, 0.288]], 22)
	s.loft([[0.130, 0.172, 0.180], [0.250, 0.160, 0.166], [0.390, 0.186, 0.192]], 18)
	s.paint(look.main)
	s.loft([[0.140, 0.177, 0.185], [0.190, 0.171, 0.179]], 18, 2.0, 0, 0.0, false)


func wear_straw_hat() -> void:
	s.bind(Bone.HEAD).move(HEAD_AT + Vector3(0, 0.04, 0), Vector3(-5, 0, 0)).paint(Color("d8b36a"))
	s.loft([[0.085, 0.420, 0.425], [0.150, 0.250, 0.255], [0.245, 0.100, 0.104], [0.285, 0.012, 0.012]], 20, 2.0, 0, 0.0, false)
	s.paint(Color("7a5a2c"))
	s.loft([[0.075, 0.405, 0.410], [0.145, 0.235, 0.240]], 20, 2.0, 0, 0.0, false)
	s.paint(look.main)
	s.loft([[0.150, 0.256, 0.261], [0.178, 0.210, 0.215]], 20, 2.0, 0, 0.0, false)


func wear_flower() -> void:
	s.bind(Bone.HEAD).move(HEAD_AT + Vector3(0.155, 0.110, -0.055), Vector3(0, -55, 10))
	for i in 6:
		var turn := TAU * i / 6.0
		s.paint(look.accent.lerp(glow, 0.25))
		s.ball(Vector3(sin(turn) * 0.036, cos(turn) * 0.036, 0), Vector3(0.024, 0.024, 0.010), 7, 4)
	s.paint(look.metal, Sculpt.METAL)
	s.ball(Vector3(0, 0, -0.008), Vector3(0.018, 0.018, 0.012), 7, 4)


## A ring of light with a small star, tilted behind the crown.
func wear_halo() -> void:
	s.bind(Bone.HEAD).move(HEAD_AT + Vector3(0, 0.20, 0.10), Vector3(-28, 0, 0)).paint(look.metal, Sculpt.CLOTH, 0.9, 0.5)
	var ring: Array = []
	var thick: Array = []
	for i in 25:
		var turn := TAU * i / 24.0
		ring.append(Vector3(sin(turn) * 0.235, 0, cos(turn) * 0.235))
		thick.append(0.013)
	s.tube(ring, thick, 6)
	for i in 4:
		var turn := TAU * i / 4.0
		s.ball(Vector3(sin(turn) * 0.235, 0, cos(turn) * 0.235), Vector3(0.026, 0.026, 0.026), 6, 4)


## Two fans of paper feathers that sway with the cape bones.
func wear_wings() -> void:
	for side in _sides():
		for i in 5:
			var lean := 0.35 + i * 0.30
			var reach := 0.72 - i * 0.085
			var root := Vector3(0.05 * side, 1.20 - i * 0.02, 0.125)
			var tip := root + Vector3(sin(lean) * side, cos(lean), 0.32) * reach
			s.bind(Bone.CAPE).blend(look.main, look.metal, Sculpt.METAL)
			s.lock([root, root.lerp(tip, 0.5) + Vector3(0.03 * side, 0.05, 0.02), tip], 0.082, 0.16, Vector3.BACK, 0.12)


# --- Pieces for the six from the old tales ---------------------------------------

## A nobleman's coat after a hundred winters: torn tails, tarnished frogging, turned-up cuffs.
func wear_tattered_coat() -> void:
	s.paint(look.main).bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08)
	_open_shell([[0.94, 0.152 * _w, 0.124, 0.70], [1.03, 0.136 * _w, 0.110, 0.62], [1.14, 0.166 * _w, 0.130, 0.58], [1.235, 0.190 * _w, 0.124, 0.56], [1.305, 0.122 * _w, 0.096, 0.60]])
	s.drape(Bone.HIPS, _skirt_bones(), 0.92, 0.45)
	_open_shell([[0.34, 0.350, 0.360, 1.00], [0.52, 0.290, 0.290, 0.92], [0.74, 0.212 * _w, 0.196, 0.80], [0.955, 0.152 * _w, 0.124, 0.70]], 0.075)
	s.paint(look.metal, Sculpt.METAL)
	_open_shell([[0.930, 0.157 * _w, 0.129, 0.69], [0.965, 0.156 * _w, 0.128, 0.68]])
	for side in _sides():
		s.move(Vector3(0.175 * side, 0, 0)).paint(look.main)
		_arm_bones(side)
		s.loft([[0.84, 0.064 * _w, 0.062 * _w], [0.95, 0.058 * _w, 0.058 * _w], [1.09, 0.064 * _w, 0.066 * _w], [1.21, 0.074 * _w, 0.076 * _w], [1.285, 0.054 * _w, 0.058 * _w], [1.31, 0.014, 0.016]], 14)
		s.paint(look.accent)
		s.loft([[0.825, 0.082 * _w, 0.080 * _w], [0.895, 0.074 * _w, 0.072 * _w]], 14, 2.0, 0, 0.0, false)
		s.home().bind(Bone.CHEST).paint(look.metal, Sculpt.METAL)
		for i in 3:
			var y := 1.10 + i * 0.055
			s.tube([Vector3(0.078 * side * _w, y, -0.118), Vector3(0.140 * side * _w, y + 0.012, -0.092)], [0.007, 0.004], 5)
	# A cravat, and a dried rose pinned beside it.
	s.home().bind(Bone.CHEST).paint(look.accent)
	for i in 3:
		s.lock([Vector3(0, 1.330 - i * 0.030, -0.080 - i * 0.012), Vector3(0.014 * (i - 1), 1.270 - i * 0.030, -0.128), Vector3(0.022 * (i - 1), 1.190 - i * 0.020, -0.134)], 0.052 - i * 0.006, 0.35, Vector3.FORWARD, 0.6)
	s.paint(glow, Sculpt.CLOTH, 0.7)
	for i in 6:
		var turn := TAU * i / 6.0
		s.ball(Vector3(-0.095 * _w + sin(turn) * 0.015, 1.225 + cos(turn) * 0.015, -0.128), Vector3(0.016, 0.016, 0.010), 7, 4)
	s.ball(Vector3(-0.095 * _w, 1.225, -0.136), Vector3(0.014, 0.014, 0.010), 7, 4)


## Long hair torn back from the brow, thick as a mane.
func hair_mane() -> void:
	_hair()
	for row in 3:
		for i in 9:
			var turn := 78.0 + i * 204.0 / 8.0 + row * 9.0
			var out := Vector3(sin(deg_to_rad(turn)), 0, -cos(deg_to_rad(turn)))
			var root := _scalp(turn, 70.0 - row * 26.0, 0.96)
			var length := 0.30 + row * 0.10 + 0.05 * ((i + row) % 3)
			s.lock([root, root + out * 0.085 + Vector3(0, 0.030, 0.01), root + out * 0.125 + Vector3(0, -length * 0.45, 0.02), root + out * (0.150 + 0.03 * (i % 2)) + Vector3(0, -length, 0.05)], 0.066, 0.55, out)
	for i in 7:
		var turn := -60.0 + i * 20.0
		var root := _scalp(turn, 58.0, 0.98)
		var out := Vector3(sin(deg_to_rad(turn)), 0, -cos(deg_to_rad(turn)))
		s.lock([root, _scalp(turn, 62.0, 1.26), _scalp(turn * 1.35, 40.0, 1.26), _scalp(turn * 1.7, 4.0 + 10.0 * (i % 2), 1.18)], 0.050, 0.5, out)


## Tall tufted wolf ears.
func wear_wolf_ears() -> void:
	for side in _sides():
		_crown_at()
		s.blend(look.hair_color, look.hair_tip, Sculpt.HAIR)
		s.tube([Vector3(0.100 * side, 0.120, 0.015), Vector3(0.140 * side, 0.235, 0.020), Vector3(0.158 * side, 0.360, 0.045)], [0.076, 0.052, 0.002], 8, 0.45)
		s.paint(look.hair_color.darkened(0.45))
		s.tube([Vector3(0.106 * side, 0.145, -0.012), Vector3(0.140 * side, 0.230, -0.006), Vector3(0.155 * side, 0.325, 0.028)], [0.044, 0.032, 0.002], 6, 0.4)
		s.blend(look.hair_color, look.hair_tip, Sculpt.HAIR)
		for i in 3:
			s.lock([Vector3((0.075 + i * 0.022) * side, 0.150, -0.020), Vector3((0.085 + i * 0.026) * side, 0.205, -0.045), Vector3((0.100 + i * 0.022) * side, 0.270, -0.030)], 0.020, 0.5, Vector3.FORWARD)


func wear_wolf_tail() -> void:
	s.home().bind(Bone.SKIRT_B)
	for i in 9:
		var turn := TAU * i / 9.0
		var out := Vector3(sin(turn), cos(turn), 0) * 0.070
		s.blend(look.hair_color, look.hair_tip, Sculpt.HAIR)
		s.lock([Vector3(0, 0.90, 0.10) + out * 0.3, Vector3(0.03, 0.78, 0.30) + out, Vector3(0.07, 0.62, 0.48) + out * 1.2, Vector3(0.10, 0.52 + 0.04 * (i % 3), 0.72)], 0.070, 0.7, out.normalized())


## A thick collar of the wearer's own fur.
func wear_mane() -> void:
	s.bind(Bone.CHEST)
	for ring in 3:
		s.blend(look.hair_color.darkened(0.12 * (2 - ring)), look.hair_tip, Sculpt.HAIR)
		for i in 18:
			var turn := TAU * (i + ring * 0.5) / 18.0
			var out := Vector3(sin(turn), 0, -cos(turn))
			var root := Vector3(out.x * 0.110 * _w, 1.345 - ring * 0.028, out.z * 0.092 + 0.012)
			var length := 0.055 + 0.018 * ((i * 7 + ring) % 3)
			s.lock([root, root + out * 0.070 + Vector3(0, 0.012, 0), root + out * (0.115 + ring * 0.022) + Vector3(0, -length - ring * 0.018, 0)], 0.036, 0.6, Vector3.UP)


func wear_fangs() -> void:
	_crown_at()
	s.paint(Color("fff8ea"), Sculpt.CLOTH, 0.25, 0.3)
	for side in _sides():
		s.tube([_on_face(0.024 * side, -0.137, 0.004), _on_face(0.025 * side, -0.153, 0.008)], [0.0055, 0.0008], 5)


## The gold band that tightens when he misbehaves: two curls meet over the brow.
func wear_circlet() -> void:
	_crown_at()
	s.paint(look.metal, Sculpt.METAL, 0.15)
	s.move(HEAD_AT + Vector3(0, 0.075, 0.004), Vector3(-7, 0, 0))
	s.loft([[0.000, 0.187, 0.197], [0.012, 0.193, 0.203], [0.026, 0.187, 0.196]], 24, 2.0, 0, 0.0, false)
	for side in _sides():
		var points: Array = []
		var radii: Array = []
		for i in 12:
			var turn := i / 11.0 * 4.4
			var size := lerpf(0.042, 0.010, i / 11.0)
			points.append(Vector3((0.004 + 0.040 - cos(turn) * size) * side, 0.018 + sin(turn) * size, -0.206))
			radii.append(lerpf(0.011, 0.006, i / 11.0))
		s.tube(points, radii, 6)


## A kilt of tiger skin, worn open over the thigh.
func wear_pelt() -> void:
	s.drape(Bone.HIPS, _skirt_bones(), 0.90, 0.55)
	s.paint(Color("d98a34"))
	_open_shell([[0.56, 0.262, 0.250, 0.55], [0.72, 0.206, 0.194, 0.45], [0.88, 0.160 * _w, 0.140, 0.36], [0.965, 0.136 * _w, 0.110, 0.32]], 0.030)
	s.paint(Color("33211c"))
	for i in 11:
		var turn := deg_to_rad(46.0 + i * 27.0)
		for row in 3:
			var y := 0.64 + row * 0.095 + 0.03 * (i % 2)
			var wide := lerpf(0.246, 0.166, clampf((y - 0.60) / 0.30, 0.0, 1.0))
			var points: Array = []
			for k in 4:
				var at := turn + (k - 1.5) * 0.085
				points.append(Vector3(sin(at) * wide, y + 0.012 * absf(k - 1.5), -cos(at) * wide * 0.95))
			s.lock(points, 0.017, 0.3, Vector3(sin(turn), 0, -cos(turn)), 0.5)


func wear_monkey_tail() -> void:
	s.home().bind(Bone.SKIRT_B).blend(look.hair_color, look.hair_tip, Sculpt.HAIR)
	var path := Sculpt.smooth_path([Vector3(0, 0.88, 0.10), Vector3(-0.06, 0.70, 0.30), Vector3(-0.16, 0.74, 0.54), Vector3(-0.20, 1.02, 0.64), Vector3(-0.12, 1.24, 0.56), Vector3(-0.03, 1.22, 0.44), Vector3(-0.06, 1.12, 0.42)], 22)
	var radii: Array = []
	for i in path.size():
		radii.append(lerpf(0.026, 0.021, i / 22.0))
	s.tube(Array(path), radii, 8)


## Soft fur along the jaw and a painted mask of gold round the eyes.
func wear_cheek_fur() -> void:
	_crown_at()
	s.blend(look.hair_color, look.hair_tip, Sculpt.HAIR)
	for side in _sides():
		for i in 4:
			var y := 0.000 - i * 0.034
			s.lock([Vector3(0.160 * side, y + 0.02, -0.030), Vector3((0.186 - i * 0.012) * side, y - 0.030, -0.050), Vector3((0.196 - i * 0.022) * side, y - 0.092, -0.035)], 0.030, 0.5, Vector3(side, 0, -0.5))


## Two plaited cords, thick as rope, that swing behind the wearer from golden clasps.
func wear_plaits() -> void:
	for side in _sides():
		s.home().bend(Bone.CAPE, Bone.CAPE_TIP, 1.05, 0.60)
		s.blend(look.metal.lightened(0.10), look.hair_tip, Sculpt.HAIR)
		for i in 11:
			var t := i / 10.0
			var size := lerpf(0.034, 0.018, t)
			var x := (0.085 + t * 0.085 + 0.012 * (1.0 if i % 2 == 0 else -1.0)) * side
			s.ball(Vector3(x, 1.22 - t * 0.78, 0.135 + t * 0.170), Vector3(size, 0.046, size), 8, 5)
		s.lock([Vector3(0.170 * side, 0.46, 0.300), Vector3(0.190 * side, 0.36, 0.320), Vector3(0.185 * side, 0.26, 0.310)], 0.034, 0.8, Vector3.BACK)
		s.paint(look.main)
		s.lock([Vector3(0.166 * side, 0.45, 0.30), Vector3(0.230 * side, 0.43, 0.31), Vector3(0.262 * side, 0.34, 0.33)], 0.026, 0.35, Vector3.BACK)
	s.home().bind(Bone.CHEST).paint(look.metal, Sculpt.METAL)
	for side in _sides():
		s.ball(Vector3(0.085 * side, 1.245, 0.112), Vector3(0.032, 0.032, 0.020), 10, 5)


## Ball joints, seams and rivets of a jointed automaton.
func wear_joints() -> void:
	for side in _sides():
		var g := lerpf(1.0, _w, 0.8)
		s.move(Vector3(0.175 * side, 0, 0)).bind(Bone.FOREARM_R if side > 0.0 else Bone.FOREARM_L)
		s.paint(look.metal, Sculpt.METAL)
		s.ball(Vector3(0, 1.0, 0), Vector3(0.050, 0.050, 0.050) * g, 12, 8)
		s.paint(look.second.darkened(0.3), Sculpt.METAL)
		s.tube([Vector3(-0.058, 1.0, 0), Vector3(0.058, 1.0, 0)], [0.018, 0.018], 8)
		s.loft([[0.935, 0.045 * g, 0.045 * g], [0.945, 0.047 * g, 0.047 * g], [0.955, 0.045 * g, 0.045 * g]], 12)
		s.loft([[0.800, 0.038 * g, 0.037 * g], [0.810, 0.040 * g, 0.039 * g], [0.820, 0.038 * g, 0.037 * g]], 12)
		# Wood grain, two fine strokes along the forearm.
		s.paint(look.skin.darkened(0.28))
		for i in 2:
			s.tube([Vector3((0.012 - i * 0.024), 0.935, -0.043 * g), Vector3((0.010 - i * 0.020), 0.880, -0.041 * g), Vector3((0.014 - i * 0.026), 0.835, -0.037 * g)], [0.0015, 0.003, 0.001], 4)
		s.move(Vector3(0.09 * side, 0, 0)).bind(Bone.SHIN_R if side > 0.0 else Bone.SHIN_L)
		s.paint(look.metal, Sculpt.METAL)
		s.ball(Vector3(0, 0.455, -0.006), Vector3(0.074, 0.066, 0.076), 12, 8)
		s.paint(look.second.darkened(0.3), Sculpt.METAL)
		s.tube([Vector3(-0.082, 0.455, 0), Vector3(0.082, 0.455, 0)], [0.022, 0.022], 8)
	_crown_at()
	s.paint(look.skin.darkened(0.42))
	for side in _sides():
		# The jaw is a separate piece: a fine seam from the corner of the mouth to the chin.
		s.tube([_on_face(0.056 * side, -0.118, 0.001), _on_face(0.052 * side, -0.150, 0.001), _on_face(0.036 * side, -0.180, 0.001)], [0.0018, 0.0026, 0.0014], 4)


## A big brass key between the shoulder blades.
func wear_key() -> void:
	s.home().bind(Bone.CHEST).paint(look.metal, Sculpt.METAL)
	s.tube([Vector3(0, 1.15, 0.09), Vector3(0, 1.15, 0.25)], [0.016, 0.016], 8)
	for side in _sides():
		var points: Array = []
		var radii: Array = []
		for i in 13:
			var turn := TAU * i / 12.0
			points.append(Vector3((0.072 - cos(turn) * 0.056) * side, 1.15 + sin(turn) * 0.052, 0.255))
			radii.append(0.014)
		s.tube(points, radii, 7)
	s.ball(Vector3(0, 1.15, 0.255), Vector3(0.026, 0.026, 0.020), 8, 5)


## A short turned peg. It has not grown for years.
func wear_peg_nose() -> void:
	_crown_at()
	s.paint(look.skin.darkened(0.08), Sculpt.SKIN)
	var from := _on_face(0, -0.082, -0.004)
	s.tube([from, from + Vector3(0, 0.006, -0.036), from + Vector3(0, 0.011, -0.058)], [0.017, 0.013, 0.008], 8)


## Cut marionette strings, still tied to the wrists and shoulders.
func wear_strings() -> void:
	s.home().bend(Bone.CAPE, Bone.CAPE_TIP, 1.05, 0.60).paint(glow, Sculpt.CLOTH, 0.9, 0.0)
	for i in 6:
		var x := (i - 2.5) * 0.062
		var end := Vector3(x * 2.2, 0.62 - 0.07 * (i % 3), 0.34 + 0.04 * (i % 2))
		s.tube([Vector3(x, 1.27, 0.10), Vector3(x * 1.5, 1.02, 0.25), Vector3(x * 1.6 + 0.02, 0.82, 0.27), end], [0.0045, 0.004, 0.004, 0.002], 4)
		s.ball(end, Vector3(0.012, 0.012, 0.012), 6, 4)


func wear_neck_bow() -> void:
	s.home().bind(Bone.CHEST).paint(look.accent.darkened(0.05) if look.accent.get_luminance() < 0.5 else look.main)
	for side in _sides():
		s.lock([Vector3(0, 1.300, -0.098), Vector3(0.050 * side, 1.325, -0.122), Vector3(0.105 * side, 1.302, -0.116)], 0.036, 0.4, Vector3.FORWARD, 0.6)
		s.lock([Vector3(0.004 * side, 1.292, -0.104), Vector3(0.026 * side, 1.240, -0.136), Vector3(0.042 * side, 1.170, -0.146)], 0.022, 0.3, Vector3.FORWARD, 0.5)
	s.ball(Vector3(0, 1.300, -0.114), Vector3(0.018, 0.018, 0.014), 8, 5)


## Rows of laced plates over the chest and hanging from the hips.
func wear_lamellar() -> void:
	s.paint(look.second.darkened(0.2)).bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08)
	s.loft([[0.95, 0.130 * _w, 0.102], [1.03, 0.116 * _w, 0.092], [1.14, 0.146 * _w, 0.112, -0.006], [1.235, 0.162 * _w, 0.104, 0.002], [1.300, 0.104 * _w, 0.080, 0.010]], 20, 2.3)
	for row in 5:
		var y := 0.995 + row * 0.050
		var wide := lerpf(0.140, 0.186, row / 4.0) * _w
		var deep := lerpf(0.116, 0.136, row / 4.0)
		for i in 14:
			var turn := TAU * (i + (row % 2) * 0.5) / 14.0
			s.move(Vector3(sin(turn) * wide, y, -cos(turn) * deep - 0.004), Vector3(-7, -rad_to_deg(turn), 0))
			s.paint(look.main if (i + row) % 2 == 0 else look.main.darkened(0.16), Sculpt.METAL)
			s.box(Vector3(0.062 * _w, 0.060, 0.012), Vector3.ZERO, Vector3.ZERO, 0.88)
	s.home().drape(Bone.HIPS, _skirt_bones(), 0.90, 0.55)
	for row in 4:
		var y := 0.870 - row * 0.066
		for i in 16:
			var turn := TAU * (i + 0.5) / 16.0
			if absf(wrapf(turn, -PI, PI)) < 0.30:
				continue
			var wide := 0.168 * _w + row * 0.022
			s.move(Vector3(sin(turn) * wide, y, -cos(turn) * (wide - 0.018)), Vector3(17, -rad_to_deg(turn), 0))
			s.paint(look.main if (i + row) % 2 == 0 else look.main.darkened(0.16), Sculpt.METAL)
			s.box(Vector3(0.072 + row * 0.007, 0.078, 0.012), Vector3.ZERO, Vector3.ZERO, 0.9)
			s.paint(look.metal, Sculpt.METAL)
			s.box(Vector3(0.012, 0.012, 0.008), Vector3(0, 0.018, -0.009))
	# A round mirror plate over the heart, edged in gold.
	s.home().bind(Bone.CHEST).paint(look.metal, Sculpt.METAL)
	s.move(Vector3(0, 1.165, -0.150), Vector3(90, 0, 0))
	s.tube([Vector3(0, -0.012, 0), Vector3(0, 0.014, 0)], [0.052, 0.046], 14)
	s.paint(glow, Sculpt.METAL, 0.7)
	s.tube([Vector3(0, -0.018, 0), Vector3(0, 0.0, 0)], [0.026, 0.036], 12)
	s.home()


## Baggy desert trousers, gathered at the ankle.
func wear_sirwal() -> void:
	for side in _sides():
		s.move(Vector3(0.09 * side, 0, 0)).paint(look.second.lightened(0.06))
		s.bend(Bone.THIGH_R if side > 0.0 else Bone.THIGH_L, Bone.SHIN_R if side > 0.0 else Bone.SHIN_L, 0.55, 0.36)
		s.loft([[0.115, 0.052, 0.056], [0.175, 0.112, 0.116, 0.01], [0.34, 0.136, 0.142, 0.008], [0.58, 0.122, 0.128], [0.82, 0.104, 0.110], [0.93, 0.070, 0.086]], 26, 2.0, 7, 0.06, false)
		s.paint(look.metal, Sculpt.METAL)
		s.loft([[0.095, 0.054, 0.058], [0.108, 0.060, 0.064], [0.122, 0.054, 0.058]], 14)


## Cropped jacket, open over the chest, with a stiff embroidered edge.
func wear_jacket() -> void:
	s.home().paint(look.main).bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08)
	_open_shell([[1.03, 0.140 * _w, 0.116, 0.62], [1.14, 0.168 * _w, 0.130, 0.56], [1.235, 0.188 * _w, 0.122, 0.60], [1.300, 0.122 * _w, 0.096, 0.86]])
	s.paint(look.metal, Sculpt.METAL)
	_open_shell([[1.020, 0.145 * _w, 0.121, 0.61], [1.048, 0.144 * _w, 0.120, 0.60]])
	for side in _sides():
		s.tube([Vector3(0.082 * side * _w, 1.03, -0.096), Vector3(0.090 * side * _w, 1.14, -0.112), Vector3(0.106 * side * _w, 1.235, -0.104), Vector3(0.092 * side * _w, 1.300, -0.066)], [0.009, 0.009, 0.009, 0.006], 6)
		s.bind(Bone.ARM_R if side > 0.0 else Bone.ARM_L).move(Vector3(0.182 * side, 0, 0)).paint(look.main)
		s.loft([[1.175, 0.086, 0.084], [1.235, 0.078, 0.080], [1.290, 0.054, 0.058], [1.315, 0.014, 0.016]], 14, 2.0, 0, 0.0, false)
		s.home().bend(Bone.HIPS, Bone.CHEST, 0.92, 1.08).paint(look.metal, Sculpt.METAL)


## A long cloth wound round the head; one end flies loose behind.
func wear_head_wrap() -> void:
	for i in 4:
		s.bind(Bone.HEAD).move(HEAD_AT + Vector3(0, 0.082 + i * 0.030, 0.012), Vector3(-10.0 + i * 5.0, 0, 9.0 if i % 2 == 0 else -9.0))
		s.paint(look.accent if i % 2 == 0 else look.accent.darkened(0.10))
		var wide := 0.226 - i * 0.014
		s.loft([[-0.026, wide * 0.94, wide * 0.99], [0.0, wide, wide * 1.05], [0.030, wide * 0.93, wide * 0.98]], 22, 2.0, 0, 0.0, false)
	s.bind(Bone.HEAD).move(HEAD_AT + Vector3(0, 0.150, 0.012))
	s.ball(Vector3.ZERO, Vector3(0.186, 0.092, 0.194), 20, 10)
	s.paint(look.metal, Sculpt.METAL)
	s.ball(Vector3(0, -0.030, -0.226), Vector3(0.032, 0.038, 0.018), 12, 7)
	s.paint(glow, Sculpt.METAL, 0.9)
	s.ball(Vector3(0, -0.030, -0.240), Vector3(0.018, 0.023, 0.010), 10, 6)
	s.home().bend(Bone.HEAD, Bone.CAPE_TIP, 1.45, 0.95).paint(look.accent)
	var grid: Array[PackedVector3Array] = []
	for r in 9:
		var t := r / 8.0
		var wave := sin(t * 8.0) * 0.026
		var wide := lerpf(0.030, 0.064, t)
		grid.append(PackedVector3Array([Vector3(-0.05 - wide, 1.66 - t * 0.82, 0.190 + t * 0.22 + wave), Vector3(-0.05 + wide, 1.66 - t * 0.86, 0.190 + t * 0.22 - wave)]))
	s.sheet(grid)


## A battered little oil lamp hung at the hip. Something in it is awake.
func wear_lamp() -> void:
	s.bind(Bone.HIPS).move(Vector3(-0.185 * _w, 0.875, -0.035), Vector3(0, 18, 0)).paint(look.metal, Sculpt.METAL)
	s.ball(Vector3.ZERO, Vector3(0.046, 0.032, 0.056), 12, 7)
	s.tube([Vector3(0, 0.0, -0.045), Vector3(0, 0.012, -0.085), Vector3(0, 0.038, -0.115)], [0.024, 0.014, 0.010], 8)
	s.tube([Vector3(0, 0.014, 0.046), Vector3(0, 0.040, 0.082), Vector3(0, 0.010, 0.098), Vector3(0, -0.018, 0.060)], [0.007, 0.007, 0.007, 0.006], 6)
	s.loft([[0.024, 0.026, 0.028], [0.040, 0.016, 0.017], [0.058, 0.006, 0.006]], 10)
	s.loft([[-0.048, 0.030, 0.032], [-0.028, 0.016, 0.017]], 10)
	s.paint(glow, Sculpt.CLOTH, 1.0, 0.0)
	s.lock([Vector3(0, 0.040, -0.116), Vector3(0.010, 0.072, -0.124), Vector3(-0.006, 0.112, -0.114)], 0.018, 0.8, Vector3.FORWARD)
	s.home()
