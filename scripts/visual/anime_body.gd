class_name AnimeBody
extends AnimeHair
## Sculpts one fighter: anatomy and clothes in one skinned mesh, and the hair in a second one.
## AnimeFigure holds the body, AnimeHair the hairstyles; this script holds the painted face and the
## wardrobe. Every wear_<name> method can be named in FighterLook.outfit or SuitData.extra.
##
## Hair is baked on its own so the rig can hang every strand under one HeadHairAnchor. Nothing
## that grows out of a head is ever welded to the torso.

const W := Sculpt.Weave

static var _bodies: Dictionary = {}
static var _faces: Dictionary = {}
static var _hairs: Dictionary = {}


static func clear() -> void:
	_bodies.clear()
	_faces.clear()
	_hairs.clear()


static func _maker(p_look: FighterLook, p_glow: Color, p_crest: int) -> AnimeBody:
	var maker := AnimeBody.new()
	maker.look = p_look
	maker.glow = p_glow
	maker.crest = p_crest
	return maker


static func body(key: String, p_look: FighterLook, p_glow: Color, p_crest: int = 0) -> ArrayMesh:
	if not _bodies.has(key):
		var maker := _maker(p_look, p_glow, p_crest)
		maker._build()
		_bodies[key] = maker.s.bake()
	return _bodies[key]


## The hair on its own, in the same space as the body: one mesh for every strand, lock and plait.
static func hair_mesh(key: String, p_look: FighterLook, p_glow: Color, p_crest: int = 0) -> ArrayMesh:
	if not _hairs.has(key):
		var maker := _maker(p_look, p_glow, p_crest)
		maker._build_hair()
		_hairs[key] = maker.s.bake()
	return _hairs[key]


## The painted face, relative to the middle of the head.
static func face(key: String, p_look: FighterLook) -> ArrayMesh:
	if not _faces.has(key):
		var maker := AnimeBody.new()
		maker.look = p_look
		_faces[key] = maker._build_face()
	return _faces[key]


static func has_piece(prefix: String, piece: String) -> bool:
	var script: Script = AnimeBody
	while script != null:
		for method in script.get_script_method_list():
			if method["name"] == prefix + piece:
				return true
		script = script.get_base_script()
	return false


func _build() -> void:
	_w = look.build
	_curve = look.figure()
	_shape_torso()
	_head()
	_torso()
	for side in _sides():
		_arm(side)
		_leg(side)
	for piece in look.outfit:
		s.home()
		s.hand = 1.0
		call("wear_" + piece)
	proportion()


## The same three hair layers, baked as their own mesh.
func _build_hair() -> void:
	_w = look.build
	_curve = look.figure()
	for piece in look.hair:
		s.home()
		s.hand = 1.0
		call("hair_" + piece)
	proportion()


# --- Face --------------------------------------------------------------------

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


# --- Tailoring ---------------------------------------------------------------

func _skirt_bones() -> PackedInt32Array:
	return PackedInt32Array([Bone.SKIRT_F, Bone.SKIRT_R, Bone.SKIRT_B, Bone.SKIRT_L])


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> Array[PackedVector3Array]:
	return [PackedVector3Array([a, b]), PackedVector3Array([d, c])]


## Rings with a gap at the front: [y, half width, half depth, half gap in radians]. The outside
## wears the current weave, the inside a plain darker lining.
## `ragged` tears the lowest ring into strips that hang up to that much longer or shorter.
func _open_shell(rings: Array, ragged: float = 0.0, columns: int = 25) -> void:
	var tone := s.color
	var woven := s.weave
	var bulging := s.place == Transform3D.IDENTITY
	for layer in 2:
		s.color = tone if layer == 0 else tone.darkened(0.45)
		s.end_color = s.color
		s.weave = woven if layer == 0 else W.PLAIN
		var grid: Array[PackedVector3Array] = []
		for ring: Array in Sculpt._refine(rings):
			var row := PackedVector3Array()
			for c in columns:
				var angle := lerpf(ring[3], TAU - ring[3], c / (columns - 1.0))
				var y: float = ring[0]
				if ragged > 0.0 and is_equal_approx(y, rings[0][0]):
					y += ragged * (sin(c * 2.6) * 0.6 + (0.6 if c % 2 == 0 else -0.6))
				var swell := 1.0 + (s._bulge(rad_to_deg(angle), y, ring[1]) if bulging else 0.0)
				row.append(Vector3(sin(angle) * (ring[1] * swell - layer * 0.010), y, -cos(angle) * (ring[2] * swell - layer * 0.010)))
			if layer == 1:
				row.reverse()
			grid.append(row)
		s.surface(grid, false, false, false)
	s.color = tone
	s.end_color = tone
	s.weave = woven


## A cord or metal piping along the front edges and the hem of a shell made with the same rings.
func _piping(rings: Array, thick: float, hem: bool = true) -> void:
	for side in _sides():
		var points: Array = []
		var radii: Array = []
		for ring: Array in Sculpt._refine(rings):
			var swell := 1.0 + s._bulge(rad_to_deg(ring[3]), ring[0], ring[1])
			points.append(Vector3(sin(ring[3]) * ring[1] * swell * side, ring[0], -cos(ring[3]) * ring[2] * swell))
			radii.append(thick)
		s.tube(points, radii, 6)
	if hem:
		var ring: Array = rings[0]
		var points: Array = []
		var radii: Array = []
		for c in 25:
			var angle := lerpf(ring[3], TAU - ring[3], c / 24.0)
			points.append(Vector3(sin(angle) * ring[1], ring[0], -cos(angle) * ring[2]))
			radii.append(thick)
		s.tube(points, radii, 6, 1.0, Vector3.UP)


## The badge of the wearer's order: a round patch in a metal ring. `across` and `up` are its two
## radii and `bend` curves its sides back round the body.
func _badge(center: Vector3, across: Vector3, up: Vector3, tone: Color, bend: float = 0.0) -> void:
	var out := up.cross(across).normalized()
	var points := PackedVector3Array([center])
	var normals := PackedVector3Array([out])
	var spots := PackedVector2Array([Vector2(0.5, 0.5)])
	var triangles := PackedInt32Array()
	var rim: Array = []
	var thick: Array = []
	var sectors := 20
	for ring in 2:
		for i in sectors + 1:
			var turn := TAU * i / sectors
			var at := Vector2(sin(turn), cos(turn)) * (0.55 + 0.45 * ring)
			var p := center + across * at.x + up * at.y - out * bend * at.x * at.x
			points.append(p)
			normals.append(out)
			# Seen from in front the picture runs the other way from `across`.
			spots.append(Vector2(0.5 - at.x * 0.5, 0.5 + at.y * 0.5))
			if ring == 1:
				rim.append(p)
				thick.append(across.length() * 0.075)
	for i in sectors:
		triangles.append_array([0, i + 1, i + 2])
		var a := 1 + i
		var b := a + sectors + 1
		triangles.append_array([a, b, a + 1, a + 1, b, b + 1])
	s.paint(tone.darkened(0.30), Sculpt.CLOTH, 0.0, 0.0)
	s._add(points, normals, normals, triangles, PackedFloat32Array(), spots, Sculpt.EMBLEM + crest)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	s.tube(rim, thick, 6, 1.0, out)


## A buckle: frame, bar and tongue.
func _buckle(at: Vector3, size: float, degrees: Vector3 = Vector3.ZERO) -> void:
	var turn := Basis.from_euler(degrees * PI / 180.0)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.7)
	var corners: Array = []
	for corner: Vector2 in [Vector2(-1, -0.8), Vector2(1, -0.8), Vector2(1, 0.8), Vector2(-1, 0.8), Vector2(-1, -0.8)]:
		corners.append(at + turn * Vector3(corner.x * size, corner.y * size, 0))
	s.tube(corners, [size * 0.2, size * 0.2, size * 0.2, size * 0.2, size * 0.2], 5)
	s.tube([at + turn * Vector3(-size, 0, -size * 0.1), at + turn * Vector3(size * 1.1, 0, -size * 0.25)], [size * 0.14, size * 0.10], 5)


## A little bag with a flap and a stud.
func _pouch(at: Vector3, turn: float, size: Vector3) -> void:
	var tone := _hide()
	var place := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(turn), 0)), at)
	s.place = place
	s.paint(tone).cloth(W.LEATHER)
	s.loft([[-size.y, size.x * 0.78, size.z * 0.8], [-size.y * 0.8, size.x, size.z], [size.y * 0.7, size.x * 0.95, size.z * 0.9], [size.y, size.x * 0.8, size.z * 0.6]], 14, 3.4)
	s.paint(tone.darkened(0.18)).cloth(W.LEATHER)
	s.loft([[size.y * 0.10, size.x * 1.04, size.z * 1.12], [size.y * 0.8, size.x * 1.04, size.z * 1.08], [size.y * 1.10, size.x * 0.84, size.z * 0.7]], 14, 3.4)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	s.ball(Vector3(0, size.y * 0.16, -size.z * 1.14), Vector3(0.008, 0.008, 0.005), 7, 4)
	s.home()


## Belts and straps are leather in a shade that suits the clothes.
func _hide() -> Color:
	return look.second.lerp(Color("5a3524"), 0.62)


# --- Bodices, shirts and coats -----------------------------------------------

const TRUNK: Array = [
	[0.95, 0.133, 0.104, 0.002], [1.03, 0.110, 0.088, 0.0], [1.09, 0.120, 0.096, -0.002], [1.15, 0.143, 0.110, -0.004],
	[1.21, 0.160, 0.110, 0.0], [1.255, 0.158, 0.098, 0.004], [1.285, 0.112, 0.080, 0.010], [1.302, 0.078, 0.066, 0.012],
]


## The upper body, `out` metres away from the skin, between two heights.
func _bodice(low: float, high: float, out: float) -> Array:
	var rings: Array = []
	for ring: Array in TRUNK:
		if ring[0] >= low - 0.001 and ring[0] <= high + 0.001:
			rings.append([ring[0], ring[1] * _w + out, ring[2] + out, ring[3]])
	return rings


func wear_tunic() -> void:
	_on_trunk().paint(look.main).cloth(W.WOVEN)
	s.loft(_bodice(0.95, 1.31, 0.004), 22, 2.3)
	# A placket with toggles and a bound neckline.
	s.paint(look.accent).cloth(W.PLAIN)
	s.outline = 0.4
	s.sheet([
		PackedVector3Array([Vector3(-0.016, 1.262, -0.108), Vector3(0.030, 1.262, -0.106)]), PackedVector3Array([Vector3(-0.012, 1.19, -0.124 - 0.006 * _curve), Vector3(0.028, 1.19, -0.123 - 0.006 * _curve)]),
		PackedVector3Array([Vector3(-0.010, 1.10, -0.110), Vector3(0.024, 1.10, -0.109)]), PackedVector3Array([Vector3(-0.010, 1.00, -0.104), Vector3(0.022, 1.00, -0.103)]),
	], 0.008)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	for i in 3:
		s.tube([Vector3(-0.022, 1.055 + i * 0.062, -0.112 - 0.009 * i), Vector3(0.034, 1.055 + i * 0.062, -0.110 - 0.009 * i)], [0.0055, 0.0045], 6)
	s.paint(look.accent).cloth(W.KNIT, 0.16)
	s.loft([[1.280, 0.094, 0.082, 0.010], [1.312, 0.074, 0.070, 0.012]], 16, 2.0, 0, 0.0, false)


## Boned corset with lacing, over a blouse.
func wear_corset() -> void:
	_on_trunk().paint(look.accent).cloth(W.LACE, 0.24)
	s.loft(_bodice(1.09, 1.31, 0.004), 22, 2.3)
	s.paint(look.accent.darkened(0.06)).cloth(W.KNIT, 0.14)
	s.loft([[1.284, 0.088, 0.078, 0.010], [1.318, 0.062, 0.062, 0.012]], 16, 2.0, 0, 0.0, false)
	s.paint(look.second).cloth(W.BROCADE, 0.17)
	var rings := _bodice(0.95, 1.16, 0.010)
	rings.push_front([0.915, 0.148 * _w, 0.116, 0.002])
	s.loft(rings, 24, 2.3)
	# Bones run from hip to bust; the top edge dips to a point.
	s.paint(look.second.lightened(0.10), Sculpt.CLOTH, 0.0, 0.4)
	for degrees: float in [-78.0, -46.0, 46.0, 78.0, 130.0, -130.0]:
		var turn := deg_to_rad(degrees)
		var bone: Array = []
		for ring: Array in rings:
			var swell := 1.0 + s._bulge(degrees, ring[0], ring[1])
			bone.append(Vector3(sin(turn) * (ring[1] * swell + 0.003), ring[0], float(ring[3]) - cos(turn) * (ring[2] * swell + 0.003)))
		s.tube(bone, [0.0045, 0.0045, 0.0045, 0.0045, 0.0035], 5)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	for i in 5:
		var y := 0.965 + i * 0.040
		for side in _sides():
			s.ball(Vector3(0.022 * side, y, -0.110 - i * 0.0055), Vector3(0.0055, 0.0055, 0.004), 6, 4)
	s.paint(look.main.lightened(0.1), Sculpt.CLOTH, 0.0, 0.2)
	for i in 4:
		var y := 0.965 + i * 0.040
		for side in _sides():
			s.tube([Vector3(-0.022 * side, y, -0.114 - i * 0.0055), Vector3(0.022 * side, y + 0.040, -0.116 - i * 0.0055)], [0.0032, 0.0032], 5)


## A fitted dress bodice with a white collar and a row of buttons down the front.
func wear_dress_bodice() -> void:
	_on_trunk().paint(look.main).cloth(W.WOVEN, 0.20)
	s.loft(_bodice(0.925, 1.305, 0.005), 24, 2.3)
	# A frilled white collar round the neckline.
	s.paint(look.accent).cloth(W.LACE, 0.12)
	s.loft([[1.268, 0.098, 0.086, 0.010], [1.296, 0.104, 0.092, 0.012], [1.318, 0.096, 0.084, 0.012]], 20, 2.0, 10, 0.05, false)
	# Buttons down the front, and a waist seam.
	s.paint(look.accent, Sculpt.CLOTH, 0.0, 0.4)
	for i in 5:
		s.ball(Vector3(0, 1.285 - i * 0.058, -0.108 - i * 0.004), Vector3(0.008, 0.008, 0.006), 7, 4)
	s.paint(look.main.darkened(0.18)).cloth(W.HEM, 0.10)
	s.loft([[0.928, 0.150 * _w, 0.120], [0.945, 0.148 * _w, 0.119]], 22, 2.3, 0, 0.0, false)


func wear_vest() -> void:
	_on_trunk().paint(look.accent).cloth(W.WOVEN, 0.22)
	s.loft(_bodice(0.95, 1.31, 0.002), 22, 2.3)
	var rings := [[0.905, 0.152 * _w, 0.120, 0.30], [0.95, 0.143 * _w, 0.114, 0.26], [1.03, 0.121 * _w, 0.100, 0.24], [1.15, 0.156 * _w, 0.124, 0.34], [1.225, 0.170 * _w, 0.118, 0.58], [1.290, 0.112 * _w, 0.088, 0.95]]
	s.paint(look.main).cloth(W.BROCADE, 0.20)
	_open_shell(rings)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	_piping(rings, 0.0052)
	for i in 4:
		s.ball(Vector3(0.036, 0.94 + i * 0.044, -0.112 - i * 0.004), Vector3(0.008, 0.008, 0.006), 8, 5)
	# A watch chain across to the pocket.
	s.tube([Vector3(0.036, 0.985, -0.118), Vector3(0.066, 0.958, -0.120), Vector3(0.100 * _w, 0.978, -0.106)], [0.0032, 0.0032, 0.0032], 5)
	s.paint(look.accent).cloth(W.PLAIN)
	for side in _sides():
		s.lock([Vector3(0.006 * side, 1.300, -0.070), Vector3(0.050 * side, 1.292, -0.094), Vector3(0.052 * side, 1.246, -0.112)], 0.026, 0.3, Vector3.FORWARD, 0.4, 5)


## Shirt sleeves with a proper cuff and link.
func wear_shirt_sleeves() -> void:
	for side in _sides():
		_on_arm(side).paint(look.accent).cloth(W.WOVEN, 0.20)
		s.loft([[0.815, 0.040, 0.038], [0.835, 0.062, 0.060], [0.88, 0.066, 0.064], [0.96, 0.056, 0.057], [1.06, 0.054, 0.056], [1.15, 0.062, 0.064], [1.225, 0.068, 0.068], [1.285, 0.050, 0.054], [1.308, 0.014, 0.016]], 16)
		s.paint(look.accent.darkened(0.05)).cloth(W.LACE, 0.12)
		s.loft([[0.782, 0.046, 0.044], [0.800, 0.043, 0.041], [0.832, 0.044, 0.042]], 14, 2.0, 0, 0.0, false)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
		s.ball(Vector3(0.044 * side, 0.812, 0.0), Vector3(0.006, 0.008, 0.008), 7, 4)


## Puffed sleeves, gathered in bands.
func wear_sleeves() -> void:
	for side in _sides():
		_on_arm(side).paint(look.accent).cloth(W.WOVEN, 0.18)
		s.loft([[1.085, 0.050, 0.050], [1.110, 0.070, 0.070], [1.165, 0.092, 0.088], [1.235, 0.086, 0.082], [1.285, 0.058, 0.058], [1.310, 0.018, 0.018]], 20, 2.0, 8, 0.05)
		s.paint(look.main).cloth(W.HEM, 0.12)
		s.loft([[1.066, 0.052, 0.052], [1.092, 0.056, 0.056]], 16, 2.0, 0, 0.0, false)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
		s.loft([[1.060, 0.051, 0.051], [1.066, 0.055, 0.055], [1.072, 0.052, 0.052]], 16)


## Long coat, open at the front: stand collar, lapels, turned-back cuffs and split tails.
func wear_coat() -> void:
	_on_trunk().paint(look.main).cloth(W.WOVEN)
	var rings := [[0.935, 0.154 * _w, 0.124, 0.56], [1.03, 0.127 * _w, 0.106, 0.44], [1.10, 0.140 * _w, 0.114, 0.40], [1.17, 0.166 * _w, 0.127, 0.42], [1.235, 0.180 * _w, 0.118, 0.44], [1.300, 0.114 * _w, 0.090, 0.60]]
	_open_shell(rings)
	_coat_sleeves()
	_lapels(look.accent)
	_stand_collar(look.main, 0.070)
	_coat_tails(0.36, 0.0)
	s.home().bind(Bone.HIPS).paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	for side in _sides():
		for i in 3:
			s.ball(Vector3(0.082 * side * _w, 0.965 + i * 0.050, -0.112 - i * 0.004), Vector3(0.009, 0.009, 0.006), 8, 5)
	# Half-belt at the back.
	s.tube([Vector3(-0.070, 1.005, 0.114), Vector3(0, 1.000, 0.122), Vector3(0.070, 1.005, 0.114)], [0.006, 0.006, 0.006], 6)


func _coat_sleeves() -> void:
	for side in _sides():
		_on_arm(side).paint(look.main).cloth(W.WOVEN, 0.22)
		s.loft([[0.825, 0.054, 0.052], [0.90, 0.053, 0.053], [0.955, 0.052, 0.054], [1.05, 0.052, 0.055], [1.14, 0.059, 0.063], [1.22, 0.067, 0.070], [1.282, 0.052, 0.056], [1.310, 0.014, 0.016]], 16)
		# The cuff turns back over the forearm and flares.
		s.paint(look.accent.lerp(look.main, 0.25)).cloth(W.HEM, 0.13)
		s.loft([[0.806, 0.060, 0.058], [0.850, 0.066, 0.064], [0.905, 0.074, 0.071]], 18, 2.0, 0, 0.0, false)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
		for i in 3:
			s.ball(Vector3(0.069 * side, 0.835 + i * 0.022, 0.016), Vector3(0.006, 0.007, 0.007), 7, 4)


## Lapels fold out from the collar and lie over the chest.
func _lapels(tone: Color) -> void:
	for side in _sides():
		s.home().bind(Bone.CHEST).paint(tone).cloth(W.PLAIN)
		var out := 0.010 + 0.020 * _curve
		var fold: Array[PackedVector3Array] = [
			PackedVector3Array([Vector3(0.046 * side, 1.312, -0.082), Vector3(0.094 * side * _w, 1.306, -0.066)]),
			PackedVector3Array([Vector3(0.044 * side, 1.262, -0.114), Vector3(0.132 * side * _w, 1.248, -0.096)]),
			PackedVector3Array([Vector3(0.048 * side, 1.205, -0.122 - out), Vector3(0.112 * side * _w, 1.215, -0.114 - out * 0.7)]),
			PackedVector3Array([Vector3(0.046 * side, 1.130, -0.118 - out * 0.6), Vector3(0.074 * side * _w, 1.140, -0.116 - out * 0.6)]),
			PackedVector3Array([Vector3(0.050 * side, 1.060, -0.112), Vector3(0.056 * side * _w, 1.062, -0.111)]),
		]
		s.sheet(fold, 0.010)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.4)
		s.tube([Vector3(0.096 * side * _w, 1.306, -0.068), Vector3(0.134 * side * _w, 1.248, -0.099), Vector3(0.114 * side * _w, 1.214, -0.118 - out * 0.7), Vector3(0.075 * side * _w, 1.139, -0.121 - out * 0.6), Vector3(0.056 * side * _w, 1.061, -0.116)], [0.0036, 0.0042, 0.0042, 0.0042, 0.003], 5)


## A collar that stands up behind the jaw, open at the throat.
func _stand_collar(tone: Color, tall: float) -> void:
	s.home().bind(Bone.CHEST).paint(tone).cloth(W.HEM, 0.12)
	var rings := [[1.275, 0.104, 0.088, 0.62], [1.275 + tall * 0.55, 0.092, 0.088, 0.70], [1.275 + tall, 0.108, 0.106, 0.86]]
	s.move(Vector3(0, 0, 0.018))
	_open_shell(rings, 0.0, 19)
	s.home()


func wear_high_collar() -> void:
	_stand_collar(look.main, 0.115)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	for side in _sides():
		s.ball(Vector3(0.062 * side, 1.300, -0.066), Vector3(0.012, 0.012, 0.007), 9, 5)
	s.tube([Vector3(-0.062, 1.298, -0.070), Vector3(0, 1.282, -0.088), Vector3(0.062, 1.298, -0.070)], [0.0035, 0.0035, 0.0035], 5)


## Two tails split at the back that fly behind a runner.
func _coat_tails(low: float, ragged: float) -> void:
	for side in _sides():
		s.home().along([Bone.HIPS, Bone.COAT_R if side > 0.0 else Bone.COAT_L, Bone.COAT_TIP_R if side > 0.0 else Bone.COAT_TIP_L])
		for layer in 2:
			s.paint(look.main if layer == 0 else look.accent.lerp(look.main, 0.35).darkened(0.22)).cloth(W.HEM if layer == 0 else W.PLAIN, 0.26)
			s.hand = 1.0
			var grid: Array[PackedVector3Array] = []
			for r in 9:
				var t := r / 8.0
				var row := PackedVector3Array()
				for c in 10:
					var u := c / 9.0
					# From the split at the back round to the front of the hip.
					var angle := lerpf(PI - 0.02 - 0.05 * t, lerpf(0.58, 1.02, t), u) * side
					var wide := lerpf(0.150 * _w, 0.300, pow(t, 0.85))
					var deep := lerpf(0.122, 0.315, pow(t, 0.80))
					var fold := 1.0 + 0.055 * t * cos(u * PI * 5.0)
					var y := lerpf(0.960, low, t) + 0.10 * t * u * u
					if ragged > 0.0 and r == 8:
						y += ragged * (sin(c * 2.6) * 0.6 + (0.6 if c % 2 == 0 else -0.6))
					row.append(Vector3(sin(angle) * (wide * fold - layer * 0.010), y, -cos(angle) * (deep * fold - layer * 0.010)))
				if (layer == 1) != (side < 0.0):
					row.reverse()
				grid.append(row)
			s.surface(grid, false, false, false)


## Only the tails, for those who wear them under armour or with a jacket.
func wear_coat_tails() -> void:
	_coat_tails(0.42, 0.0)


## A nobleman's coat after a hundred winters: torn tails, tarnished frogging, turned-up cuffs.
func wear_tattered_coat() -> void:
	_on_trunk().paint(look.main).cloth(W.WOVEN)
	var rings := [[0.94, 0.154 * _w, 0.126, 0.66], [1.03, 0.134 * _w, 0.110, 0.56], [1.14, 0.162 * _w, 0.128, 0.50], [1.235, 0.186 * _w, 0.122, 0.52], [1.300, 0.120 * _w, 0.094, 0.62]]
	_open_shell(rings)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	_piping(rings, 0.006, false)
	_coat_tails(0.33, 0.070)
	_stand_collar(look.main.darkened(0.15), 0.085)
	for side in _sides():
		_on_arm(side).paint(look.main).cloth(W.WOVEN, 0.22)
		s.loft([[0.84, 0.060 * _w, 0.058 * _w], [0.95, 0.055 * _w, 0.056 * _w], [1.09, 0.060 * _w, 0.063 * _w], [1.21, 0.071 * _w, 0.073 * _w], [1.282, 0.053 * _w, 0.057 * _w], [1.31, 0.014, 0.016]], 16)
		s.paint(look.accent).cloth(W.HEM, 0.12)
		s.loft([[0.822, 0.076 * _w, 0.074 * _w], [0.895, 0.070 * _w, 0.068 * _w]], 16, 2.0, 0, 0.0, false)
		s.home().bind(Bone.CHEST).paint(look.metal, Sculpt.METAL, 0.0, 0.6)
		for i in 4:
			var y := 1.080 + i * 0.044
			s.tube([Vector3(0.074 * side * _w, y, -0.121 - 0.002 * i), Vector3(0.106 * side * _w, y + 0.013, -0.113), Vector3(0.142 * side * _w, y + 0.006, -0.088)], [0.0062, 0.0050, 0.0030], 6)
			s.ball(Vector3(0.074 * side * _w, y, -0.126 - 0.002 * i), Vector3(0.008, 0.008, 0.006), 7, 4)
	# A cravat, and a dried rose pinned beside it.
	s.home().bind(Bone.CHEST).paint(look.accent).cloth(W.LACE, 0.10)
	for i in 3:
		s.lock([Vector3(0, 1.330 - i * 0.030, -0.080 - i * 0.012), Vector3(0.014 * (i - 1), 1.270 - i * 0.030, -0.128), Vector3(0.022 * (i - 1), 1.190 - i * 0.020, -0.136)], 0.050 - i * 0.006, 0.35, Vector3.FORWARD, 0.6)
	s.paint(glow, Sculpt.CLOTH, 0.5)
	for ring in 2:
		for i in 6:
			var turn := TAU * (i + ring * 0.5) / 6.0
			var wide := 0.017 - ring * 0.008
			s.ball(Vector3(-0.098 * _w + sin(turn) * wide, 1.222 + cos(turn) * wide, -0.128 - ring * 0.006), Vector3(0.015, 0.015, 0.009) * (1.0 - ring * 0.3), 7, 4)


## Cropped jacket, open over the chest, with a stiff embroidered edge.
func wear_jacket() -> void:
	_on_trunk().paint(look.main).cloth(W.BROCADE, 0.18)
	var rings := [[1.03, 0.138 * _w, 0.114, 0.58], [1.10, 0.150 * _w, 0.121, 0.54], [1.17, 0.170 * _w, 0.130, 0.54], [1.235, 0.184 * _w, 0.121, 0.58], [1.300, 0.118 * _w, 0.092, 0.84]]
	_open_shell(rings)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.6)
	_piping(rings, 0.0085)
	for side in _sides():
		_on_arm(side).bind(_arm_bone(side)).paint(look.main).cloth(W.HEM, 0.14)
		s.loft([[1.150, 0.088, 0.086], [1.225, 0.079, 0.080], [1.285, 0.055, 0.058], [1.313, 0.014, 0.016]], 18, 2.0, 0, 0.0, false)


## Straight priestly robe down to the shins, with an open over-robe and bell sleeves.
func wear_robe() -> void:
	s.home().paint(look.main).cloth(W.HEM, 0.30).drape(Bone.HIPS, _skirt_bones(), 0.88, 0.35)
	s.loft([[0.13, 0.262, 0.254], [0.32, 0.232, 0.224], [0.54, 0.200, 0.190], [0.78, 0.168 * _w, 0.146], [0.96, 0.140 * _w, 0.114]], 34, 2.0, 7, 0.07, false)
	# Stole with the badge of the order.
	s.paint(look.accent).cloth(W.HEM, 0.16)
	s.sheet([
		PackedVector3Array([Vector3(-0.050, 0.965, -0.128), Vector3(0.050, 0.965, -0.128)]), PackedVector3Array([Vector3(-0.054, 0.80, -0.164), Vector3(0.054, 0.80, -0.164)]),
		PackedVector3Array([Vector3(-0.058, 0.56, -0.212), Vector3(0.058, 0.56, -0.212)]), PackedVector3Array([Vector3(-0.062, 0.30, -0.254), Vector3(0.062, 0.30, -0.254)]),
	], 0.010)
	_badge(Vector3(0, 0.485, -0.236), Vector3(-0.042, 0, 0), Vector3(0, 0.041, 0.008), look.accent)
	wear_tunic()
	for side in _sides():
		_on_arm(side).paint(look.main).cloth(W.HEM, 0.20)
		s.loft([[0.785, 0.112, 0.104], [0.86, 0.098, 0.093], [0.95, 0.076, 0.075], [1.08, 0.060, 0.062], [1.20, 0.067, 0.069], [1.282, 0.050, 0.054], [1.31, 0.014, 0.016]], 20, 2.0, 0, 0.0, false)
		s.paint(look.accent.darkened(0.25)).cloth(W.PLAIN)
		s.loft([[0.800, 0.100, 0.093], [0.86, 0.090, 0.085], [0.93, 0.060, 0.060]], 16, 2.0, 0, 0.0, false)


# --- Skirts ------------------------------------------------------------------

## Pleated skirt: petticoat with lace, box pleats, and a waistband.
func wear_skirt() -> void:
	s.home().drape(Bone.HIPS, _skirt_bones(), 0.90, 0.60)
	s.paint(look.accent).cloth(W.LACE, 0.16)
	s.loft([[0.560, 0.258, 0.246], [0.64, 0.226, 0.212], [0.74, 0.160, 0.150]], 40, 2.0, 11, 0.09, false)
	s.paint(look.main).cloth(W.PLEAT, 0.26)
	s.loft([[0.598, 0.290, 0.280], [0.68, 0.260, 0.250], [0.78, 0.222, 0.212], [0.88, 0.170 * _w, 0.150], [0.965, 0.128 * _w, 0.104]], 44, 2.0, 12, 0.085, false)
	s.paint(look.main.darkened(0.45)).cloth(W.PLAIN)
	s.loft([[0.604, 0.278, 0.268], [0.72, 0.232, 0.222], [0.86, 0.160 * _w, 0.140]], 44, 2.0, 12, 0.085, false)
	s.bind(Bone.HIPS).paint(look.second).cloth(W.HEM, 0.12)
	s.loft([[0.935, 0.146 * _w, 0.118], [0.985, 0.129 * _w, 0.105]], 22, 2.3, 0, 0.0, false)


## Ankle-length gown with a split overskirt.
func wear_gown() -> void:
	s.home().drape(Bone.HIPS, _skirt_bones(), 0.90, 0.35)
	s.paint(look.accent).cloth(W.LACE, 0.26)
	s.loft([[0.075, 0.342, 0.337], [0.24, 0.302, 0.297], [0.46, 0.256, 0.248], [0.74, 0.190, 0.180], [0.95, 0.124 * _w, 0.102]], 44, 2.0, 11, 0.075, false)
	var rings := [[0.140, 0.392, 0.384, 0.62], [0.32, 0.340, 0.334, 0.52], [0.52, 0.282, 0.276, 0.44], [0.76, 0.216, 0.206, 0.34], [0.90, 0.162 * _w, 0.142, 0.28], [0.972, 0.132 * _w, 0.110, 0.24]]
	s.paint(look.main).cloth(W.HEM, 0.30)
	_open_shell(rings, 0.0, 33)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	_piping(rings, 0.0062)
	# Swags of ribbon hold the overskirt up at the sides.
	for side in _sides():
		s.paint(look.accent.lerp(look.main, 0.3)).cloth(W.PLAIN)
		s.lock([Vector3(0.150 * side * _w, 0.93, -0.080), Vector3(0.215 * side, 0.80, -0.140), Vector3(0.200 * side, 0.72, -0.150)], 0.040, 0.3, Vector3(side * 0.7, 0, -0.7), 0.3)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
		s.ball(Vector3(0.206 * side, 0.735, -0.158), Vector3(0.018, 0.018, 0.012), 9, 5)
	s.bind(Bone.HIPS).paint(look.second).cloth(W.HEM, 0.12)
	s.loft([[0.930, 0.150 * _w, 0.124], [0.985, 0.130 * _w, 0.108]], 22, 2.3, 0, 0.0, false)


func wear_apron() -> void:
	s.home().drape(Bone.HIPS, _skirt_bones(), 0.90, 0.60).paint(look.accent).cloth(W.LACE, 0.18)
	var grid: Array[PackedVector3Array] = []
	for r in 6:
		var t := r / 5.0
		var row := PackedVector3Array()
		for c in 11:
			var angle := (c / 10.0 * 2.0 - 1.0) * lerpf(0.72, 0.60, t)
			var y := lerpf(0.965, 0.625, t) + (0.016 * absf(sin(c * PI * 0.5)) if r == 5 else 0.0)
			row.append(Vector3(sin(angle) * lerpf(0.132, 0.302, t), y, -cos(angle) * lerpf(0.112, 0.302, pow(t, 0.8)) - 0.018 - 0.006 * cos(c * PI * 0.8) * t))
		grid.append(row)
	s.sheet(grid)
	# Bib, straps and a big bow behind.
	_on_trunk().paint(look.accent).cloth(W.LACE, 0.12)
	s.sheet([
		PackedVector3Array([Vector3(-0.062, 1.205, -0.136 - 0.018 * _curve), Vector3(0.062, 1.205, -0.136 - 0.018 * _curve)]), PackedVector3Array([Vector3(-0.056, 1.10, -0.122), Vector3(0.056, 1.10, -0.122)]),
		PackedVector3Array([Vector3(-0.066, 0.97, -0.120), Vector3(0.066, 0.97, -0.120)]),
	], 0.010)
	s.bind(Bone.HIPS)
	for side in _sides():
		s.paint(look.accent).cloth(W.PLAIN)
		s.lock([Vector3(0.01 * side, 0.975, 0.122), Vector3(0.090 * side, 1.055, 0.158), Vector3(0.150 * side, 0.955, 0.150)], 0.046, 0.4, Vector3.BACK, 0.35)
	s.ball(Vector3(0, 0.975, 0.134), Vector3(0.024, 0.026, 0.020), 9, 5)
	for side in _sides():
		s.along([Bone.HIPS, Bone.COAT_R if side > 0.0 else Bone.COAT_L, Bone.COAT_TIP_R if side > 0.0 else Bone.COAT_TIP_L])
		s.lock([Vector3(0.010 * side, 0.965, 0.136), Vector3(0.050 * side, 0.83, 0.225), Vector3(0.074 * side, 0.66, 0.295), Vector3(0.100 * side, 0.52, 0.300)], 0.034, 0.25, Vector3.BACK, 0.7)


## A kilt of tiger skin, worn open over the thigh.
func wear_pelt() -> void:
	s.home().drape(Bone.HIPS, _skirt_bones(), 0.90, 0.55)
	s.paint(Color("d98a34")).cloth(W.FUR, 0.20)
	_open_shell([[0.56, 0.262, 0.250, 0.55], [0.72, 0.206, 0.194, 0.45], [0.88, 0.160 * _w, 0.140, 0.36], [0.965, 0.136 * _w, 0.110, 0.32]], 0.030)
	s.paint(Color("33211c"), Sculpt.CLOTH, 0.0, 0.0).cloth(W.FUR, 0.20)
	for i in 11:
		var turn := deg_to_rad(46.0 + i * 27.0)
		for row in 3:
			var y := 0.64 + row * 0.095 + 0.03 * (i % 2)
			var wide := lerpf(0.246, 0.166, clampf((y - 0.60) / 0.30, 0.0, 1.0))
			var points: Array = []
			for k in 4:
				var at := turn + (k - 1.5) * 0.085
				points.append(Vector3(sin(at) * wide, y + 0.012 * absf(k - 1.5), -cos(at) * wide * 0.95))
			s.lock(points, 0.017, 0.3, Vector3(sin(turn), 0, -cos(turn)), 0.5, 4)


## A long front panel with the badge of the order, and a matching one behind.
func wear_tabard() -> void:
	var out := 0.075 if _wears_skirt() else (0.030 if _wears_any(["hakama", "sirwal"]) else 0.0)
	for front in 2:
		var z := -1.0 if front == 0 else 1.0
		s.home().along([Bone.HIPS, Bone.SKIRT_F if front == 0 else Bone.SKIRT_B]).paint(look.main).cloth(W.HEM, 0.17)
		var grid: Array[PackedVector3Array] = []
		for r in 6:
			var t := r / 5.0
			var row := PackedVector3Array()
			for c in 5:
				var u := (c / 4.0 * 2.0 - 1.0) * -z
				var dip := 0.055 * (1.0 - absf(u)) if r == 5 else 0.0
				row.append(Vector3(u * lerpf(0.070, 0.098, t), lerpf(0.955, 0.500, t) - dip, z * (lerpf(0.128, 0.205, t) + out * minf(1.0, t * 2.0) - 0.012 * u * u)))
			grid.append(row)
		s.sheet(grid, 0.010)
	s.along([Bone.HIPS, Bone.SKIRT_F]).bind(Bone.SKIRT_F)
	_badge(Vector3(0, 0.680, -0.190 - out), Vector3(-0.054, 0, 0), Vector3(0, 0.054, 0.010), look.main)


# --- Legs --------------------------------------------------------------------

func wear_trousers() -> void:
	var g := lerpf(1.0, _w, 0.5)
	for side in _sides():
		_on_leg(side).paint(look.second.lightened(0.07)).cloth(W.STRIPE, 0.36)
		s.loft([[0.30, 0.066 * g, 0.066 * g, 0.006, 0.078 * g], [0.36, 0.070 * g, 0.070 * g, 0.004, 0.080 * g], [0.45, 0.064 * g, 0.070 * g], [0.55, 0.070 * g, 0.076 * g], [0.68, 0.085 * g, 0.092 * g], [0.80, 0.095 * g, 0.101 * g], [0.88, 0.080 * g, 0.090 * g]], 18)
		# Knee darts.
		s.paint(look.second.lightened(0.12), Sculpt.CLOTH, 0.0, 0.3).cloth(W.QUILT, 0.10)
		s.ball(Vector3(0, 0.460, -0.040 * g), Vector3(0.044, 0.056, 0.036) * g, 12, 7)


## Wide pleated trousers.
func wear_hakama() -> void:
	for side in _sides():
		_on_leg(side).bend(_thigh_bone(side), _shin_bone(side), 0.55, 0.36).paint(look.second.lightened(0.05)).cloth(W.PLEAT, 0.30)
		s.loft([[0.135, 0.156, 0.160, 0.01], [0.30, 0.140, 0.146, 0.006], [0.50, 0.120, 0.126], [0.70, 0.106, 0.110], [0.86, 0.092, 0.098], [0.93, 0.060, 0.080]], 30, 2.0, 8, 0.09, false)
	s.home().bind(Bone.HIPS).paint(look.main).cloth(W.HEM, 0.12)
	s.loft([[0.920, 0.150 * _w, 0.120], [0.985, 0.131 * _w, 0.107]], 20, 2.3, 0, 0.0, false)


## Baggy desert trousers, gathered at the ankle.
func wear_sirwal() -> void:
	for side in _sides():
		_on_leg(side).bend(_thigh_bone(side), _shin_bone(side), 0.55, 0.36).paint(look.second.lightened(0.06)).cloth(W.WOVEN, 0.22)
		s.loft([[0.115, 0.052, 0.056], [0.175, 0.108, 0.112, 0.01], [0.32, 0.134, 0.140, 0.008], [0.52, 0.126, 0.132], [0.72, 0.112, 0.118], [0.84, 0.102, 0.108], [0.93, 0.070, 0.086]], 28, 2.0, 8, 0.06, false)
		s.paint(look.metal, Sculpt.METAL)
		s.loft([[0.095, 0.054, 0.058], [0.108, 0.060, 0.064], [0.122, 0.054, 0.058]], 16)


## Knee boots with a folded top, straps and a proper heel.
func wear_boots() -> void:
	for side in _sides():
		_boot(side, 0.385, 2)


## Tall boots with broad folded cuffs and a row of buckles.
func wear_cuffed_boots() -> void:
	for side in _sides():
		_boot(side, 0.415, 3)
		_on_leg(side).bind(_shin_bone(side)).paint(look.accent.lerp(look.main, 0.4)).cloth(W.HEM, 0.13)
		s.loft([[0.330, 0.090, 0.098, 0.006], [0.385, 0.082, 0.089, 0.006], [0.430, 0.070, 0.077, 0.005]], 20, 2.0, 0, 0.0, false)


func _boot(side: float, tall: float, straps: int) -> void:
	var g := lerpf(1.0, _w, 0.5)
	_on_leg(side).bind(_shin_bone(side)).paint(look.second.lerp(_hide(), 0.35)).cloth(W.BOOT)
	s.loft([[0.055, 0.042 * g, 0.046 * g], [0.10, 0.043 * g, 0.047 * g, 0.0, 0.048 * g], [0.17, 0.046 * g, 0.048 * g, 0.004, 0.054 * g], [0.25, 0.054 * g, 0.054 * g, 0.004, 0.067 * g], [0.32, 0.061 * g, 0.061 * g, 0.004, 0.076 * g], [tall, 0.062 * g, 0.066 * g, 0.004, 0.072 * g]], 18)
	s.paint(look.main).cloth(W.HEM, 0.11)
	s.loft([[tall - 0.034, 0.066 * g, 0.070 * g, 0.004, 0.080 * g], [tall + 0.012, 0.072 * g, 0.077 * g, 0.004, 0.082 * g]], 18, 2.0, 0, 0.0, false)
	for i in straps:
		var y := 0.125 + i * 0.082
		var wide := (0.050 + 0.0085 * i) * g
		s.paint(_hide().darkened(0.2)).cloth(W.LEATHER)
		s.loft([[y - 0.011, wide, wide * 1.02, 0.004, wide * 1.12], [y + 0.011, wide * 1.02, wide * 1.04, 0.004, wide * 1.15]], 16)
		_buckle_on_leg(side, y, wide)
	_shoe(side, look.second.lerp(_hide(), 0.35), look.metal, 1.0 if _wears_any(["armor", "pauldrons", "bracers", "crest_pauldron"]) else 0.0, 1.04 * g)


func _buckle_on_leg(side: float, y: float, wide: float) -> void:
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	s.box(Vector3(0.012, 0.030, 0.026), Vector3(wide * 1.02 * side, y, 0.0))
	s.paint(_hide().darkened(0.5), Sculpt.CLOTH, 0.0, 0.0).cloth(W.PLAIN)
	s.box(Vector3(0.014, 0.014, 0.012), Vector3(wide * 1.04 * side, y, 0.0))


func wear_greaves() -> void:
	var g := lerpf(1.0, _w, 0.5)
	for side in _sides():
		_on_leg(side).bind(_shin_bone(side)).paint(look.main, Sculpt.METAL).cloth(W.PLATE)
		s.loft([[0.07, 0.047 * g, 0.052 * g], [0.14, 0.050 * g, 0.054 * g, 0.002, 0.056 * g], [0.24, 0.058 * g, 0.060 * g, 0.004, 0.070 * g], [0.33, 0.065 * g, 0.066 * g, 0.004, 0.079 * g], [0.41, 0.060 * g, 0.068 * g]], 16, 2.3)
		# A ridge down the shin, and a winged knee.
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.6)
		s.tube([Vector3(0, 0.10, -0.056 * g), Vector3(0, 0.24, -0.066 * g), Vector3(0, 0.38, -0.074 * g)], [0.006, 0.009, 0.007], 6)
		s.tube([Vector3(0, 0.392, -0.056 * g), Vector3(0, 0.452, -0.086 * g), Vector3(0, 0.535, -0.074 * g)], [0.040, 0.048, 0.004], 8, 0.5)
		s.paint(look.main.darkened(0.12), Sculpt.METAL, 0.0, 0.7)
		s.lock([Vector3(0.030 * side, 0.452, -0.070 * g), Vector3(0.072 * side * g, 0.470, -0.030), Vector3(0.100 * side * g, 0.525, 0.018)], 0.028, 0.4, Vector3(side, 0, -0.3))
		_shoe(side, look.main.darkened(0.18), look.metal, 1.0, 1.08 * g)
		s.move(Vector3(0.09 * side, 0, 0)).bind(_foot_bone(side)).paint(look.main.darkened(0.05), Sculpt.METAL, 0.0, 0.7)
		for i in 3:
			_last([[-0.040 - i * 0.030, 0.049 - i * 0.001, 0.050, 0.104 - i * 0.018], [-0.072 - i * 0.030, 0.050 - i * 0.001, 0.036, 0.090 - i * 0.018]])
	s.home()


## Stockings held by a strap and a small sheath on the right thigh.
func wear_thigh_straps() -> void:
	var g := lerpf(1.0, _w, 0.7) * (0.80 if _wears_skirt() else 1.10)
	for side in _sides():
		_on_leg(side).bind(_thigh_bone(side)).paint(_hide()).cloth(W.LEATHER)
		s.loft([[0.600, 0.069 * g, 0.076 * g], [0.624, 0.072 * g, 0.079 * g]], 18, 2.0, 0, 0.0, false)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
		s.box(Vector3(0.012, 0.030, 0.024), Vector3(0.074 * g * side, 0.612, -0.010))
		if side > 0.0:
			s.paint(_hide()).cloth(W.LEATHER)
			s.loft([[0.535, 0.066 * g, 0.073 * g], [0.553, 0.068 * g, 0.075 * g]], 18, 2.0, 0, 0.0, false)
			s.move(Vector3(0.09 * side + 0.080 * g, 0.575, 0.0), Vector3(0, 90, 0)).paint(look.second.darkened(0.2)).cloth(W.LEATHER)
			s.loft([[-0.095, 0.008, 0.006], [-0.075, 0.016, 0.009], [0.045, 0.020, 0.011]], 10, 3.0)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.6)
		s.tube([Vector3(0, 0.045, 0), Vector3(0, 0.100, 0)], [0.007, 0.008], 6)
		s.tube([Vector3(-0.022, 0.050, 0), Vector3(0.022, 0.050, 0)], [0.005, 0.005], 6)
	s.home()


## Striped stockings from under the skirt to the ankle, with a band and a small bow on top.
func wear_stockings() -> void:
	for side in _sides():
		_on_leg(side).paint(look.accent).cloth(W.STRIPE, 0.055)
		s.loft([[0.115, 0.046, 0.050], [0.18, 0.050, 0.054], [0.28, 0.058, 0.062], [0.36, 0.064, 0.068], [0.45, 0.060, 0.066], [0.52, 0.066, 0.072], [0.575, 0.070, 0.076]], 18)
		s.paint(look.main).cloth(W.HEM, 0.10)
		s.loft([[0.540, 0.068, 0.074], [0.575, 0.072, 0.078]], 18, 2.0, 0, 0.0, false)
		s.paint(look.main.darkened(0.10)).cloth(W.HEM, 0.08)
		for bow in 2:
			var dir := 1.0 if bow == 0 else -1.0
			s.lock([Vector3(0, 0.556, -0.074), Vector3(0.030 * dir, 0.566, -0.084), Vector3(0.052 * dir, 0.552, -0.080)], 0.016, 0.3, Vector3.FORWARD, 0.5, 5)
		s.ball(Vector3(0, 0.556, -0.076), Vector3(0.010, 0.010, 0.008), 8, 5)
	s.home()


## Black Mary Jane shoes: a low shoe with a strap and button across the instep.
func wear_mary_janes() -> void:
	for side in _sides():
		_shoe(side, look.second, look.metal, 0.0, 1.0)
		s.move(Vector3(0.09 * side, 0, 0)).bind(_foot_bone(side)).paint(look.second).cloth(W.LEATHER)
		s.loft([[0.082, 0.052, 0.056], [0.104, 0.054, 0.058], [0.126, 0.052, 0.056]], 16, 2.0, 0, 0.0, false)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
		s.ball(Vector3(0.052 * side, 0.104, -0.012), Vector3(0.008, 0.008, 0.006), 7, 4)
	s.home()


# --- Belts and things that hang from them --------------------------------------

func wear_belt() -> void:
	s.home().bind(Bone.HIPS).paint(_hide()).cloth(W.LEATHER)
	s.loft([[0.925, 0.153 * _w, 0.124], [0.945, 0.151 * _w, 0.123], [0.972, 0.140 * _w, 0.116]], 22, 2.3, 0, 0.0, false)
	_buckle(Vector3(0, 0.948, -0.128), 0.028)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.4)
	for i in 6:
		var turn := deg_to_rad(40.0 + i * 56.0)
		s.ball(Vector3(sin(turn) * 0.153 * _w, 0.948, -cos(turn) * 0.125), Vector3(0.007, 0.007, 0.006), 6, 4)


## Two crossed belts, pouches, a flask and a coil of cord.
func wear_utility_belt() -> void:
	wear_belt()
	s.home().bind(Bone.HIPS).move(Vector3(0, 0.900, 0), Vector3(0, 0, 9)).paint(_hide().darkened(0.12)).cloth(W.LEATHER)
	s.loft([[-0.014, 0.166 * _w, 0.134], [0.014, 0.162 * _w, 0.131]], 22, 2.3, 0, 0.0, false)
	s.home()
	_pouch(Vector3(-0.160 * _w, 0.895, -0.040), 78.0, Vector3(0.032, 0.036, 0.018))
	_pouch(Vector3(0.115 * _w, 0.880, 0.108), 215.0, Vector3(0.036, 0.034, 0.018))
	_pouch(Vector3(-0.090 * _w, 0.900, 0.120), 150.0, Vector3(0.026, 0.030, 0.016))
	s.bind(Bone.HIPS).move(Vector3(0.165 * _w, 0.890, -0.045), Vector3(0, 0, 8)).paint(glow, Sculpt.METAL, 0.45)
	s.loft([[-0.040, 0.012, 0.012], [-0.034, 0.017, 0.017], [0.018, 0.017, 0.017], [0.026, 0.008, 0.008]], 10)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
	s.loft([[0.024, 0.010, 0.010], [0.040, 0.011, 0.011]], 10)
	s.loft([[-0.010, 0.0185, 0.0185], [0.000, 0.0185, 0.0185]], 10)
	s.home()


## Open holsters low on both hips.
func wear_holsters() -> void:
	for side in _sides():
		s.home().bind(Bone.HIPS).paint(_hide()).cloth(W.LEATHER)
		s.tube([Vector3(0.060 * side, 0.930, -0.124), Vector3(0.140 * side * _w, 0.890, -0.080), Vector3(0.172 * side * _w, 0.855, 0.0)], [0.012, 0.012, 0.012], 6, 0.5)
		s.bind(_thigh_bone(side)).move(Vector3((0.150 * _w + 0.030) * side, 0.775, 0.0), Vector3(-6, 0, 7.0 * side)).paint(_hide()).cloth(W.LEATHER)
		s.loft([[-0.105, 0.012, 0.016], [-0.085, 0.017, 0.024], [0.030, 0.022, 0.036], [0.070, 0.023, 0.044]], 14, 2.6, 0, 0.0, false)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
		s.loft([[-0.110, 0.013, 0.017], [-0.090, 0.018, 0.025]], 12, 2.6)
		s.loft([[0.062, 0.0245, 0.0455], [0.076, 0.0245, 0.0455]], 14, 2.6, 0, 0.0, false)
	s.home()


## A scabbard at the left hip, tip lifted behind.
func wear_scabbard() -> void:
	s.home().bind(Bone.HIPS).paint(_hide()).cloth(W.LEATHER)
	s.tube([Vector3(-0.060, 0.930, -0.124), Vector3(-0.146 * _w, 0.905, -0.062)], [0.011, 0.011], 6, 0.5)
	s.move(Vector3(-0.182 * _w, 0.900, 0.02), Vector3(-26, -10, 0)).paint(look.second.darkened(0.15), Sculpt.METAL).cloth(W.PLATE)
	s.loft_z([[-0.105, 0.015, 0.030], [0.20, 0.014, 0.027], [0.52, 0.010, 0.019], [0.60, 0.004, 0.008]], 10)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.6)
	s.loft_z([[-0.122, 0.018, 0.034], [-0.085, 0.018, 0.034]], 10)
	s.loft_z([[0.140, 0.0165, 0.0310], [0.165, 0.0165, 0.0305]], 10)
	s.loft_z([[0.50, 0.013, 0.0235], [0.61, 0.005, 0.010]], 10)
	s.home()


func wear_sash() -> void:
	s.home().bind(Bone.HIPS).paint(look.accent).cloth(W.WOVEN, 0.16)
	s.loft([[0.915, 0.155 * _w, 0.127], [0.945, 0.155 * _w, 0.128], [0.975, 0.149 * _w, 0.124], [1.005, 0.133 * _w, 0.110]], 22, 2.3, 0, 0.0, false)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.4)
	s.loft([[0.955, 0.156 * _w, 0.129], [0.962, 0.158 * _w, 0.131], [0.969, 0.155 * _w, 0.128]], 22, 2.3)
	var out := 0.012
	if _wears("robe"):
		out = 0.055
	elif _wears_skirt():
		out = 0.105
	elif _wears("hakama"):
		out = 0.034
	for i in 2:
		s.home().along([Bone.HIPS, Bone.SKIRT_F, Bone.SKIRT_F]).paint(look.accent).cloth(W.HEM, 0.13)
		var x := 0.080 + i * 0.045
		var lift := out + 0.014 * (1 - i)
		s.sheet([
			PackedVector3Array([Vector3(x - 0.028, 0.95, -0.126 - lift * 0.4), Vector3(x + 0.028, 0.95, -0.116 - lift * 0.4)]),
			PackedVector3Array([Vector3(x - 0.032, 0.85, -0.156 - lift), Vector3(x + 0.034, 0.85, -0.142 - lift)]),
			PackedVector3Array([Vector3(x - 0.036, 0.72, -0.178 - lift), Vector3(x + 0.040, 0.72, -0.162 - lift)]),
			PackedVector3Array([Vector3(x - 0.042, 0.56 + i * 0.05, -0.196 - lift), Vector3(x + 0.046, 0.53 + i * 0.05, -0.178 - lift)]),
		])
	s.bind(Bone.HIPS).paint(look.accent.darkened(0.08)).cloth(W.PLAIN)
	s.ball(Vector3(0.098, 0.952, -0.130 - out * 0.3), Vector3(0.030, 0.026, 0.020), 10, 6)


## A battered little oil lamp hung at the hip. Something in it is awake.
func wear_lamp() -> void:
	s.bind(Bone.HIPS).move(Vector3(-0.185 * _w, 0.875, -0.035), Vector3(0, 18, 0)).paint(look.metal, Sculpt.METAL)
	s.ball(Vector3.ZERO, Vector3(0.046, 0.032, 0.056), 14, 8)
	s.tube([Vector3(0, 0.0, -0.045), Vector3(0, 0.012, -0.085), Vector3(0, 0.038, -0.115)], [0.024, 0.014, 0.010], 9)
	s.tube([Vector3(0, 0.014, 0.046), Vector3(0, 0.040, 0.082), Vector3(0, 0.010, 0.098), Vector3(0, -0.018, 0.060)], [0.007, 0.007, 0.007, 0.006], 6)
	s.loft([[0.024, 0.026, 0.028], [0.040, 0.016, 0.017], [0.058, 0.006, 0.006]], 12)
	s.loft([[-0.048, 0.030, 0.032], [-0.028, 0.016, 0.017]], 12)
	s.paint(glow, Sculpt.CLOTH, 1.0, 0.0)
	s.lock([Vector3(0, 0.040, -0.116), Vector3(0.010, 0.072, -0.124), Vector3(-0.006, 0.112, -0.114)], 0.018, 0.8, Vector3.FORWARD)
	s.home()


# --- Gloves and armour ---------------------------------------------------------

func wear_gloves() -> void:
	for side in _sides():
		_on_arm(side).paint(look.second).cloth(W.LEATHER)
		s.loft([[0.788, 0.031, 0.029], [0.84, 0.036, 0.035], [0.90, 0.045, 0.044], [0.950, 0.048, 0.049]], 14)
		s.paint(look.main).cloth(W.HEM, 0.10)
		s.loft([[0.905, 0.048, 0.047], [0.955, 0.058, 0.057]], 16, 2.0, 0, 0.0, false)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
		for i in 3:
			s.tube([Vector3(0.034 * side, 0.825 + i * 0.024, -0.020), Vector3((0.040 + i * 0.002) * side, 0.829 + i * 0.024, 0.0), Vector3(0.034 * side, 0.825 + i * 0.024, 0.020)], [0.003, 0.004, 0.003], 5)


func wear_bracers() -> void:
	for side in _sides():
		_on_arm(side).bind(_forearm_bone(side)).paint(look.main, Sculpt.METAL).cloth(W.PLATE)
		s.loft([[0.785, 0.038, 0.036], [0.83, 0.043, 0.042], [0.90, 0.053, 0.052], [0.965, 0.058, 0.058]], 14, 2.4)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.6)
		s.lock([Vector3(0.030 * side, 0.80, 0.030), Vector3(0.060 * side, 0.89, 0.034), Vector3(0.066 * side, 1.005, 0.050)], 0.026, 0.5, Vector3(side, 0, 0.6))
		s.paint(glow, Sculpt.METAL, 0.6)
		s.ball(Vector3(0.049 * side, 0.875, 0.0), Vector3(0.008, 0.016, 0.012), 8, 5)


## Fitted plate over the chest with a raised collar, a gem and lapped tassets.
func wear_armor() -> void:
	_on_trunk().paint(look.main, Sculpt.METAL).cloth(W.PLATE)
	s.loft([[1.035, 0.122 * _w, 0.100], [1.09, 0.138 * _w, 0.113, -0.006], [1.15, 0.160 * _w, 0.128, -0.010], [1.21, 0.174 * _w, 0.130, -0.010], [1.262, 0.158 * _w, 0.108], [1.300, 0.090 * _w, 0.078, 0.010]], 22, 2.4)
	# Breast ridge, and a second plate lapping the first.
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.6)
	s.tube([Vector3(0, 1.045, -0.106), Vector3(0, 1.12, -0.130), Vector3(0, 1.20, -0.146 - 0.012 * _curve), Vector3(0, 1.268, -0.118)], [0.005, 0.009, 0.008, 0.004], 6)
	for side in _sides():
		s.tube([Vector3(0, 1.105, -0.126), Vector3(0.072 * side * _w, 1.135, -0.124), Vector3(0.140 * side * _w, 1.190, -0.076)], [0.004, 0.006, 0.004], 6)
	s.paint(look.main.darkened(0.16), Sculpt.METAL).cloth(W.PLATE)
	for i in 3:
		var y := 1.030 - i * 0.034
		s.loft([[y - 0.030, (0.126 + i * 0.006) * _w, 0.103 + i * 0.005], [y + 0.008, (0.121 + i * 0.005) * _w, 0.099 + i * 0.004]], 20, 2.4, 0, 0.0, false)
	s.paint(look.metal, Sculpt.METAL)
	s.loft([[1.285, 0.108 * _w, 0.090, 0.010], [1.335, 0.092, 0.090, 0.018], [1.345, 0.096, 0.094, 0.018]], 20, 2.0, 0, 0.0, false)
	s.paint(glow, Sculpt.CLOTH, 0.9, 0.4)
	s.tube([Vector3(0, 1.168, -0.140 - 0.012 * _curve), Vector3(0, 1.168, -0.162 - 0.012 * _curve)], [0.026, 0.016], 6)
	s.bind(Bone.HIPS)
	for i in 8:
		var degrees := -105.0 + i * 30.0
		if absf(degrees) < 10.0:
			continue
		var angle := deg_to_rad(degrees)
		for k in 2:
			s.move(Vector3(sin(angle) * (0.152 * _w + k * 0.010), 0.895 - k * 0.075, -cos(angle) * (0.128 + k * 0.012)), Vector3(14 + k * 5, -degrees, 0))
			s.paint(look.main if (i + k) % 2 == 0 else look.main.darkened(0.14), Sculpt.METAL).cloth(W.PLATE)
			s.loft([[-0.048, 0.030, 0.007], [-0.040, 0.037, 0.010], [0.044, 0.038, 0.010]], 10, 3.2)
	s.home()


func _pauldron(side: float, layers: int, size: float, spike: bool) -> void:
	s.hand = side
	s.bind(_arm_bone(side))
	for i in layers:
		s.move(Vector3((0.192 + i * 0.013) * side, 1.262 - i * 0.046, 0), Vector3(0, 0, (-18.0 - i * 4.0) * side))
		s.paint(look.main if i % 2 == 0 else look.main.darkened(0.16), Sculpt.METAL).cloth(W.PLATE)
		var wide := size - i * 0.009
		s.loft([[-0.040, wide, wide * 0.98], [-0.010, wide * 0.99, wide * 0.96], [0.022, wide * 0.80, wide * 0.78], [0.044, wide * 0.42, wide * 0.42], [0.052, 0.010, 0.010]], 18, 2.4)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.7)
		s.loft([[-0.047, wide * 1.03, wide * 1.01], [-0.040, wide * 1.06, wide * 1.04], [-0.033, wide * 1.03, wide * 1.01]], 18, 2.4)
	s.move(Vector3(0.200 * side, 1.265, 0), Vector3(0, 0, -18.0 * side)).paint(look.metal, Sculpt.METAL, 0.0, 0.6)
	if spike:
		for i in 3:
			var z := (i - 1) * 0.046
			s.tube([Vector3(0.030 * side, 0.028, z), Vector3(0.058 * side, 0.070, z * 1.2), Vector3(0.066 * side, 0.135 - absf(i - 1) * 0.030, z * 1.5)], [0.018, 0.012, 0.001], 6)
	else:
		s.tube([Vector3(0, 0.050, -size * 0.55), Vector3(0.012 * side, 0.060, 0), Vector3(0, 0.050, size * 0.55)], [0.004, 0.009, 0.004], 6)
	s.home()


func wear_pauldrons() -> void:
	for side in _sides():
		_pauldron(side, 3, 0.092, false)


## One great layered pauldron with the badge of the order on the left, a small cap on the right.
func wear_crest_pauldron() -> void:
	_pauldron(-1.0, 4, 0.108, true)
	_pauldron(1.0, 1, 0.080, false)
	s.bind(Bone.ARM_L)
	s.home()
	_badge(Vector3(-0.306, 1.232, 0.0), Vector3(0.0, 0.0, -0.036), Vector3(0.012, 0.034, 0.0), look.main.darkened(0.12), 0.012)
	if _wears_any(["armor", "lamellar"]):
		return
	# Strap across the chest that holds the weight.
	s.bind(Bone.CHEST).paint(_hide()).cloth(W.LEATHER)
	s.tube([Vector3(-0.130 * _w, 1.262, -0.088), Vector3(-0.040, 1.190, -0.136 - 0.016 * _curve), Vector3(0.070 * _w, 1.095, -0.124), Vector3(0.132 * _w, 1.035, -0.060)], [0.014, 0.014, 0.014, 0.014], 6, 0.45)
	_buckle(Vector3(-0.002, 1.162, -0.146 - 0.012 * _curve), 0.020, Vector3(0, 0, 40))
	s.home()


## Fringed boards on the shoulders of an officer.
func wear_epaulettes() -> void:
	for side in _sides():
		s.hand = side
		s.bind(_arm_bone(side)).move(Vector3(0.180 * side, 1.302, 0), Vector3(0, 0, -14.0 * side)).paint(look.main).cloth(W.HEM, 0.10)
		s.loft([[-0.010, 0.058, 0.050], [0.004, 0.060, 0.052], [0.012, 0.050, 0.042]], 18, 2.6)
		s.paint(look.metal, Sculpt.METAL, 0.0, 0.5)
		for i in 11:
			var turn := deg_to_rad(-20.0 + i * 20.0)
			var root := Vector3(cos(turn) * 0.0 + sin(turn + PI * 0.05) * 0.060 * side, -0.004, -cos(turn + PI * 0.05) * 0.050)
			s.tube([root, root + Vector3(0.012 * side, -0.026, 0), root + Vector3(0.012 * side, -0.062, 0)], [0.007, 0.0075, 0.004], 5)
	s.home()


## Shattered glass shoulder: tall shards standing off the armour.
func wear_shards() -> void:
	for side in _sides():
		s.bind(_arm_bone(side))
		for i in 6:
			var lean := 8.0 + i * 12.0
			s.move(Vector3(0.200 * side, 1.275 - i * 0.010, 0.052 - i * 0.022), Vector3(14.0 - i * 8.0, 20.0 * i, -lean * side))
			s.paint(look.main.lerp(Color.WHITE, 0.50 - i * 0.05), Sculpt.METAL, 0.16)
			s.tube([Vector3.ZERO, Vector3(0, 0.05, 0), Vector3(0, 0.21 - i * 0.020 - 0.03 * (i % 2), 0)], [0.014, 0.028, 0.001], 5, 0.5)
	s.home()


## Rows of laced plates over the chest and hanging from the hips.
func wear_lamellar() -> void:
	_on_trunk().paint(look.main, Sculpt.METAL).cloth(W.SCALES, 0.17)
	s.loft(_bodice(0.95, 1.29, 0.012), 24, 2.3)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.6)
	for y: float in [0.958, 1.115, 1.255]:
		var wide := 0.149 if y < 1.0 else (0.147 if y < 1.2 else 0.174)
		var deep := 0.120 if y < 1.0 else (0.119 if y < 1.2 else 0.114)
		s.loft([[y - 0.007, wide * _w, deep], [y, (wide + 0.004) * _w, deep + 0.004], [y + 0.007, wide * _w, deep]], 24, 2.3)
	s.home().drape(Bone.HIPS, _skirt_bones(), 0.90, 0.55)
	for row in 4:
		var y := 0.872 - row * 0.066
		for i in 12:
			var turn := TAU * (i + 0.5) / 12.0
			if absf(wrapf(turn, -PI, PI)) < 0.40:
				continue
			var wide := 0.172 * _w + row * 0.022
			s.move(Vector3(sin(turn) * wide, y, -cos(turn) * (wide - 0.016)), Vector3(17, -rad_to_deg(turn), 0))
			s.paint(look.main if (i + row) % 2 == 0 else look.main.darkened(0.14), Sculpt.METAL).cloth(W.SCALES, 0.10)
			var half := 0.043 + row * 0.005
			s.loft([[-0.040, half * 0.86, 0.006], [-0.032, half, 0.009], [0.036, half * 0.94, 0.009]], 10, 3.6)
			s.paint(look.metal, Sculpt.METAL, 0.0, 0.3)
			s.box(Vector3(half * 1.8, 0.006, 0.006), Vector3(0, -0.026, -0.009))
	# A round mirror plate over the heart, edged in gold.
	s.home().bind(Bone.CHEST).move(Vector3(0, 1.168, -0.138 - 0.014 * _curve), Vector3(90, 0, 0)).paint(look.metal, Sculpt.METAL)
	s.tube([Vector3(0, -0.012, 0), Vector3(0, 0.014, 0)], [0.052, 0.046], 18)
	s.paint(glow, Sculpt.METAL, 0.7)
	s.tube([Vector3(0, -0.018, 0), Vector3(0, 0.0, 0)], [0.026, 0.036], 16)
	s.home()


## Stripes of candy piping and gumdrop studs.
func wear_candy() -> void:
	_on_trunk()
	for i in 5:
		s.paint(look.accent if i % 2 == 0 else look.main, Sculpt.METAL)
		var y := 1.05 + i * 0.044
		s.loft([[y, 0.160 * _w - absf(i - 3) * 0.008, 0.126 - absf(i - 3) * 0.006], [y + 0.040, 0.162 * _w - absf(i - 3) * 0.008, 0.128 - absf(i - 3) * 0.006]], 20, 2.4)
	var drops: Array[Color] = [Color("ff6f91"), Color("6fd08c"), Color("ffd257"), Color("7db8ff")]
	for i in 4:
		s.paint(drops[i], Sculpt.METAL)
		s.ball(Vector3(-0.075 + i * 0.05, 1.245 - absf(i - 1.5) * 0.006, -0.124), Vector3(0.019, 0.023, 0.014), 10, 6)


# --- Capes, scarves and fur -----------------------------------------------------

## Point on a cape: u from -1 to 1 across, t from 0 at the shoulders to 1 at the hem.
func _cape_at(u: float, t: float, low: float, tuck: float = 0.0) -> Vector3:
	var arc := u * lerpf(1.45, 1.02, t)
	var wide := lerpf(0.178 * _w, 0.42, pow(t, 0.75))
	var deep := lerpf(0.118, 0.39, pow(t, 0.62))
	var fold := cos(u * PI * 4.0) * 0.028 * t
	var hem := (0.034 * absf(sin(u * PI * 3.5))) * t
	return Vector3(sin(arc) * wide, lerpf(1.295, low, t) + hem, cos(arc) * (deep + fold) - tuck)


## Cape hanging from the shoulders in deep folds: woven border, coloured lining and the badge of
## the order between the shoulders.
func wear_cape() -> void:
	for layer in 2:
		s.home().bend(Bone.CAPE, Bone.CAPE_TIP, 1.05, 0.55)
		s.paint(look.main if layer == 0 else look.main.darkened(0.45).lerp(look.accent.darkened(0.3), 0.15)).cloth(W.HEM if layer == 0 else W.QUILT, 0.36 if layer == 0 else 0.24)
		var grid: Array[PackedVector3Array] = []
		for r in 11:
			var row := PackedVector3Array()
			for c in 21:
				row.append(_cape_at(c / 20.0 * 2.0 - 1.0, r / 10.0, 0.32, layer * 0.014))
			if layer == 1:
				row.reverse()
			grid.append(row)
		s.surface(grid, false, false, false)
	s.bind(Bone.CAPE)
	var middle := _cape_at(0.0, 0.30, 0.32) + Vector3(0, 0, 0.010)
	_badge(middle, Vector3(0.092, 0, 0), (_cape_at(0.0, 0.205, 0.32) - _cape_at(0.0, 0.395, 0.32)) * 0.5, look.main, 0.040)
	# A yoke over the shoulders, a chain and two clasps.
	s.bind(Bone.CHEST).paint(look.main).cloth(W.HEM, 0.16)
	s.loft([[1.222, 0.200 * _w, 0.132, 0.004], [1.262, 0.182 * _w, 0.121, 0.006], [1.292, 0.142 * _w, 0.102, 0.008], [1.330, 0.084, 0.078, 0.010]], 24, 2.2, 0, 0.0, false)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.7)
	for side in _sides():
		s.ball(Vector3(0.074 * side, 1.262, -0.114), Vector3(0.021, 0.021, 0.012), 12, 6)
	for k in 2:
		s.tube([Vector3(-0.074, 1.258, -0.120), Vector3(-0.036, 1.236 - k * 0.018, -0.138), Vector3(0, 1.228 - k * 0.022, -0.142 - 0.012 * _curve), Vector3(0.036, 1.236 - k * 0.018, -0.138), Vector3(0.074, 1.258, -0.120)], [0.0036, 0.0036, 0.0036, 0.0036, 0.0036], 5)
	s.paint(glow, Sculpt.METAL, 0.6)
	for side in _sides():
		s.ball(Vector3(0.074 * side, 1.262, -0.123), Vector3(0.010, 0.010, 0.006), 8, 5)


## A half-cape over the left shoulder only.
func wear_shoulder_cape() -> void:
	for layer in 2:
		s.home().along([Bone.CHEST, Bone.CAPE, Bone.CAPE_TIP]).paint(look.accent if layer == 0 else look.accent.darkened(0.45)).cloth(W.HEM if layer == 0 else W.PLAIN, 0.24)
		var grid: Array[PackedVector3Array] = []
		for r in 8:
			var t := r / 7.0
			var row := PackedVector3Array()
			for c in 13:
				var u := c / 12.0
				var angle := lerpf(deg_to_rad(-38.0), deg_to_rad(-188.0), u)
				var wide := lerpf(0.150 * _w, 0.300, pow(t, 0.55)) - layer * 0.010
				var deep := lerpf(0.100, 0.215, pow(t, 0.6)) - layer * 0.010
				var fold := 1.0 + 0.05 * t * cos(u * PI * 6.0)
				row.append(Vector3(sin(angle) * wide * fold, lerpf(1.300, 0.80 - 0.10 * sin(u * PI), t), -cos(angle) * deep * fold + 0.006))
			if layer == 1:
				row.reverse()
			grid.append(row)
		s.surface(grid, false, false, false)
	s.bind(Bone.CHEST).paint(look.metal, Sculpt.METAL, 0.0, 0.6)
	s.ball(Vector3(-0.088 * _w, 1.272, -0.096), Vector3(0.022, 0.022, 0.013), 12, 6)
	s.tube([Vector3(-0.088 * _w, 1.270, -0.100), Vector3(0.020, 1.222, -0.136), Vector3(0.122 * _w, 1.268, -0.092)], [0.004, 0.004, 0.004], 5)


## Raised hood with a peak, open around the face.
func wear_hood() -> void:
	for layer in 2:
		_on_head().paint(look.main if layer == 0 else look.main.darkened(0.5)).cloth(W.PLAIN)
		var out := 1.21 - layer * 0.035
		var grid: Array[PackedVector3Array] = []
		for r in 11:
			var t := r / 10.0
			var row := PackedVector3Array()
			for c in 21:
				var u := c / 20.0 * 2.0 - 1.0
				# Columns run from one cheek over the crown to the other; rows run front to back.
				var over := u * lerpf(2.18, PI, smoothstep(0.1, 0.75, t))
				var depth := lerpf(-0.128, 0.250, t)
				var size := sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, t - 0.32) / 0.68, 2.0)))
				var peak := (1.0 - absf(u)) * lerpf(0.040, 0.0, t)
				var crease := 1.0 + 0.022 * cos(u * PI * 5.0) * smoothstep(0.25, 0.8, t)
				row.append(Vector3(sin(over) * 0.186 * size * out * crease, cos(over) * 0.205 * size * out * crease + 0.004 + peak, depth - absf(u) * 0.020 * (1.0 - t)))
			if layer == 1:
				row.reverse()
			grid.append(row)
		s.surface(grid, false, false, false)
	for k in 2:
		s.paint(look.metal if k == 0 else look.accent, Sculpt.METAL if k == 0 else Sculpt.CLOTH, 0.0, 0.5)
		var trim: Array = []
		var thick: Array = []
		for c in 21:
			var u := c / 20.0 * 2.0 - 1.0
			var over := u * 2.18
			trim.append(Vector3(sin(over) * (0.226 - k * 0.010), cos(over) * (0.249 - k * 0.010) + 0.004 + (1.0 - absf(u)) * 0.040, -0.130 - absf(u) * 0.020 + k * 0.004))
			thick.append(0.0072 - k * 0.002)
		s.tube(trim, thick, 6)
	# Folds gathered at the neck.
	s.home().bend(Bone.CHEST, Bone.HEAD, 1.32, 1.42).paint(look.main).cloth(W.WOVEN, 0.18)
	s.loft([[1.262, 0.150, 0.122, 0.018], [1.295, 0.156, 0.130, 0.022], [1.330, 0.142, 0.126, 0.030], [1.385, 0.116, 0.112, 0.045]], 22, 2.0, 6, 0.05, false)


## Scarf wound at the neck with two tails that fly behind.
func wear_scarf() -> void:
	s.home().bend(Bone.CHEST, Bone.HEAD, 1.33, 1.45).paint(look.accent).cloth(W.KNIT, 0.14)
	s.loft([[1.262, 0.106, 0.098, 0.006], [1.298, 0.126, 0.116, 0.004], [1.328, 0.112, 0.106, 0.004]], 20, 2.0, 5, 0.05, false)
	s.loft([[1.312, 0.098, 0.094, 0.006], [1.345, 0.118, 0.112, 0.004], [1.380, 0.094, 0.092, 0.006]], 20, 2.0, 4, 0.05, false)
	for side in _sides():
		s.along([Bone.CHEST, Bone.CAPE, Bone.CAPE_TIP]).paint(look.accent).cloth(W.HEM, 0.14)
		var grid: Array[PackedVector3Array] = []
		for r in 10:
			var t := r / 9.0
			var x := (0.050 + t * 0.060) * side
			var wave := sin(t * 7.0 + side) * 0.022
			var wide := lerpf(0.036, 0.058, t)
			var fall := 0.68 + 0.08 * side
			grid.append(PackedVector3Array([Vector3(x - wide, 1.33 - t * fall, 0.115 + t * 0.17 + wave), Vector3(x, 1.33 - t * fall, 0.124 + t * 0.17), Vector3(x + wide, 1.33 - t * (fall + 0.03), 0.115 + t * 0.17 - wave)]))
		s.sheet(grid)


## Wolf-pelt collar.
func wear_fur() -> void:
	_ruff(Color("6d6a78"), Color("d9d4dc"), 2, 15, 0.0)


## A thick collar of the wearer's own fur.
func wear_mane() -> void:
	_ruff(look.hair_color, look.hair_tip, 3, 17, 0.018)


func _ruff(dark: Color, light: Color, rings: int, count: int, extra: float) -> void:
	s.home().bind(Bone.CHEST)
	# A soft roll underneath, so no gaps show between the tufts.
	s.paint(dark).cloth(W.FUR, 0.14)
	s.loft([[1.262, 0.120 * _w, 0.100, 0.010], [1.290, 0.138 * _w, 0.116, 0.010], [1.330, 0.108, 0.100, 0.012]], 20, 2.0, 0, 0.0, false)
	for ring in rings:
		s.blend(dark.darkened(0.10 * (rings - 1 - ring)), light, Sculpt.HAIR)
		for i in count:
			var turn := TAU * (i + ring * 0.5) / count
			var out := Vector3(sin(turn), 0, -cos(turn))
			var root := Vector3(out.x * 0.100 * _w, 1.342 - ring * 0.022, out.z * 0.084 + 0.012)
			var length := 0.040 + extra + 0.018 * ((i * 7 + ring) % 3)
			s.lock([root, root + out * 0.062 + Vector3(0, 0.008, 0), root + out * (0.098 + ring * 0.018) + Vector3(0, -length - ring * 0.018, 0)], 0.032, 0.6, Vector3.UP, 0.0, 5)


## Two fans of paper feathers that sway with the cape bones.
func wear_wings() -> void:
	for side in _sides():
		for i in 6:
			var lean := 0.32 + i * 0.27
			var reach := 0.74 - i * 0.075
			var root := Vector3(0.05 * side, 1.20 - i * 0.02, 0.125)
			var tip := root + Vector3(sin(lean) * side, cos(lean), 0.32) * reach
			s.along([Bone.CHEST, Bone.CAPE]).blend(look.main, look.metal, Sculpt.METAL)
			s.lock([root, root.lerp(tip, 0.5) + Vector3(0.03 * side, 0.05, 0.02), tip], 0.074, 0.16, Vector3.BACK, 0.12)


## Two plaited cords, thick as rope, that swing behind the wearer from golden clasps.
func wear_plaits() -> void:
	for side in _sides():
		s.home().bend(Bone.CAPE, Bone.CAPE_TIP, 1.05, 0.60)
		s.blend(look.metal.lightened(0.10), look.hair_tip, Sculpt.HAIR)
		for i in 12:
			var t := i / 11.0
			var size := lerpf(0.036, 0.020, t)
			var over := 1.0 if i % 2 == 0 else -1.0
			var at := Vector3((0.085 + t * 0.085) * side, 1.225 - t * 0.78, 0.140 + t * 0.170)
			s.lock([at + Vector3(0.022 * over, 0.040, 0), at + Vector3(0.016 * over, 0.004, size * 0.6), at + Vector3(-0.012 * over, -0.042, 0)], size, 0.8, Vector3.BACK, 0.45, 5)
		s.lock([Vector3(0.170 * side, 0.46, 0.300), Vector3(0.190 * side, 0.36, 0.320), Vector3(0.185 * side, 0.26, 0.310)], 0.032, 0.8, Vector3.BACK)
		s.paint(look.main)
		s.lock([Vector3(0.166 * side, 0.45, 0.30), Vector3(0.230 * side, 0.43, 0.31), Vector3(0.262 * side, 0.34, 0.33)], 0.026, 0.35, Vector3.BACK)
	s.home().bind(Bone.CHEST).paint(look.metal, Sculpt.METAL)
	for side in _sides():
		s.ball(Vector3(0.085 * side, 1.245, 0.112), Vector3(0.032, 0.032, 0.020), 12, 6)


## Cut marionette strings, still tied to the wrists and shoulders.
func wear_strings() -> void:
	for i in 6:
		var x := (i - 2.5) * 0.062
		var end := Vector3(x * 2.2, 0.62 - 0.07 * (i % 3), 0.34 + 0.04 * (i % 2))
		s.home().along([Bone.CHEST, Bone.CAPE, Bone.CAPE_TIP]).paint(glow, Sculpt.CLOTH, 0.9, 0.0)
		s.tube([Vector3(x, 1.27, 0.10), Vector3(x * 1.5, 1.02, 0.25), Vector3(x * 1.6 + 0.02, 0.82, 0.27), end], [0.0045, 0.004, 0.004, 0.002], 4)
		s.bind(Bone.CAPE_TIP).ball(end, Vector3(0.012, 0.012, 0.012), 6, 4)


func wear_neck_bow() -> void:
	s.home().bind(Bone.CHEST).paint(look.accent.darkened(0.05) if look.accent.get_luminance() < 0.5 else look.main).cloth(W.PLAIN)
	var out := 0.016 * _curve
	for side in _sides():
		s.lock([Vector3(0, 1.296, -0.096), Vector3(0.050 * side, 1.322, -0.124), Vector3(0.108 * side, 1.298, -0.118)], 0.034, 0.4, Vector3.FORWARD, 0.6)
		s.lock([Vector3(0.004 * side, 1.288, -0.104), Vector3(0.026 * side, 1.236, -0.136 - out), Vector3(0.044 * side, 1.160, -0.146 - out)], 0.021, 0.3, Vector3.FORWARD, 0.5)
	s.paint(look.metal, Sculpt.METAL, 0.0, 0.6)
	s.ball(Vector3(0, 1.296, -0.116), Vector3(0.017, 0.017, 0.012), 10, 6)
	s.paint(glow, Sculpt.METAL, 0.6)
	s.ball(Vector3(0, 1.296, -0.126), Vector3(0.009, 0.009, 0.006), 8, 5)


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


## Large bow on top of the head: two folded loops, a knot and two tails.
func wear_ribbon() -> void:
	var tone := look.accent if look.main.get_luminance() < 0.05 else look.main
	for side in _sides():
		s.hand = side
		_crown_at()
		s.bind(Bone.FRINGE)
		for face in 2:
			# The front of the loop, and the deeper fold behind it.
			s.paint(tone if face == 0 else tone.darkened(0.35)).cloth(W.HEM if face == 0 else W.PLAIN, 0.20)
			var grid: Array[PackedVector3Array] = []
			for r in 7:
				var t := r / 6.0
				var tall := 0.018 + 0.056 * sin(t * PI * 0.62)
				var at := Vector3((0.014 + 0.150 * t) * side, 0.214 + 0.050 * sin(t * PI * 0.75), 0.030 + 0.030 * t * t)
				var row := PackedVector3Array()
				for c in 5:
					var u := c / 4.0 * 2.0 - 1.0
					var belly := (1.0 - u * u) * 0.020 * sin(t * PI)
					row.append(at + Vector3(0.010 * u * t * side, u * tall, (-belly if face == 0 else 0.016 + belly)))
				grid.append(row)
			s.sheet(grid, 0.006)
		s.along([Bone.HEAD, Bone.HAIR]).paint(tone.darkened(0.08)).cloth(W.HEM, 0.16)
		var tail: Array[PackedVector3Array] = []
		for r in 6:
			var t := r / 5.0
			var at := Vector3((0.012 + 0.075 * t) * side, 0.206 - 0.30 * t * t, 0.070 + 0.170 * sin(t * PI * 0.55))
			var wide := lerpf(0.014, 0.034, t)
			tail.append(PackedVector3Array([at + Vector3(-wide, 0, 0), at + Vector3(0, -0.020 * t, 0.004), at + Vector3(wide, 0, 0)]))
		s.sheet(tail, 0.006)
	s.hand = 1.0
	_crown_at()
	s.paint(tone.lightened(0.06))
	s.ball(Vector3(0, 0.214, 0.028), Vector3(0.024, 0.030, 0.026), 10, 6)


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


## A ribbon headband with a bow on top: the band round the head, two loops, a knot and tails.
## Painted in the dark colour, so it reads as a black ribbon over any hair.
func wear_headband_bow() -> void:
	var tone := look.second
	_crown_at()
	s.paint(tone).cloth(W.HEM, 0.12)
	s.loft([[0.058, 0.205, 0.214, 0.006], [0.078, 0.207, 0.216, 0.006], [0.100, 0.203, 0.212, 0.007]], 26, 2.0, 0, 0.0, false)
	for side in _sides():
		s.hand = side
		_crown_at()
		s.bind(Bone.FRINGE)
		for face in 2:
			# The front of the loop, and the deeper fold behind it.
			s.paint(tone if face == 0 else tone.darkened(0.35)).cloth(W.HEM if face == 0 else W.PLAIN, 0.20)
			var grid: Array[PackedVector3Array] = []
			for r in 7:
				var t := r / 6.0
				var tall := 0.018 + 0.056 * sin(t * PI * 0.62)
				var at := Vector3((0.014 + 0.150 * t) * side, 0.214 + 0.050 * sin(t * PI * 0.75), 0.030 + 0.030 * t * t)
				var row := PackedVector3Array()
				for c in 5:
					var u := c / 4.0 * 2.0 - 1.0
					var belly := (1.0 - u * u) * 0.020 * sin(t * PI)
					row.append(at + Vector3(0.010 * u * t * side, u * tall, (-belly if face == 0 else 0.016 + belly)))
				grid.append(row)
			s.sheet(grid, 0.006)
		s.along([Bone.HEAD, Bone.HAIR]).paint(tone.darkened(0.08)).cloth(W.HEM, 0.16)
		var tail: Array[PackedVector3Array] = []
		for r in 6:
			var t := r / 5.0
			var at := Vector3((0.012 + 0.075 * t) * side, 0.206 - 0.30 * t * t, 0.070 + 0.170 * sin(t * PI * 0.55))
			var wide := lerpf(0.014, 0.034, t)
			tail.append(PackedVector3Array([at + Vector3(-wide, 0, 0), at + Vector3(0, -0.020 * t, 0.004), at + Vector3(wide, 0, 0)]))
		s.sheet(tail, 0.006)
	s.hand = 1.0
	_crown_at()
	s.paint(tone.lightened(0.06))
	s.ball(Vector3(0, 0.214, 0.028), Vector3(0.024, 0.030, 0.026), 10, 6)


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


# --- Beasts, puppets and wanderers ----------------------------------------------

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
