class_name SwarmModel
extends RefCounted
## Bodies for the crowd of the Abyssal Swarm: things that crawled out of the Blighted Mirror.
## Each is one mesh of a few hundred triangles; how the limbs move is in crowd.gdshaderinc.

enum Kind { INKLING, TIN_RAT, BLIGHT_WOLF, HOLLOW_DOLL, MIRROR_WISP, BRIAR_KNIGHT }

const INK := Color("2a2140")
const INK_LIGHT := Color("4b3b74")
const BLIGHT := Color("c04dff")
const MIRROR := Color("8fe3ff")

static var _bodies: Dictionary = {}
static var _paints: Dictionary = {}

var _tool := SurfaceTool.new()
var _color := Color.WHITE
var _glow: float = 0.0
var _joint := Vector2.ZERO


static func clear() -> void:
	_bodies.clear()
	_paints.clear()


static func body(kind: Kind) -> Mesh:
	if not _bodies.has(kind):
		_bodies[kind] = SwarmModel.new()._build(kind)
	return _bodies[kind]


static func paint(kind: Kind) -> ShaderMaterial:
	if not _paints.has(kind):
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://shaders/swarm/crowd.gdshader")
		var line := ShaderMaterial.new()
		line.shader = preload("res://shaders/swarm/crowd_outline.gdshader")
		for part: ShaderMaterial in [skin, line]:
			part.set_shader_parameter(&"pace", [9.0, 17.0, 11.0, 6.5, 0.0, 5.5][kind])
			part.set_shader_parameter(&"hover", 1.0 if kind == Kind.MIRROR_WISP else 0.0)
		skin.next_pass = line
		_paints[kind] = skin
	return _paints[kind]


# --- Drawing -----------------------------------------------------------------

## `swing` and `hinge` make a limb: which way it swings, and the height it hangs from.
func _pen(color: Color, glow: float = 0.0, swing: float = 0.0, hinge: float = 0.0) -> void:
	_color = color
	_glow = glow
	_joint = Vector2(swing, hinge)


## A tube through `path`. A radius of 0 closes an end in a point; `wide` flattens it sideways.
func _tube(path: Array, radii: Array, sides: int = 7, wide: float = 1.0) -> void:
	var along := ((path[-1] as Vector3) - (path[0] as Vector3)).normalized()
	var side := along.cross(Vector3.BACK if absf(along.y) > 0.8 else Vector3.UP).normalized()
	var up := side.cross(along)
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for i in path.size():
		var before := maxi(0, i - 1)
		var after := mini(path.size() - 1, i + 1)
		var slope := (float(radii[before]) - float(radii[after])) / maxf(0.01, (path[after] as Vector3).distance_to(path[before]))
		var ring := PackedVector3Array()
		var normal := PackedVector3Array()
		for k in sides:
			var turn := TAU * k / sides
			var out := side * cos(turn) * wide + up * sin(turn)
			ring.append((path[i] as Vector3) + out * float(radii[i]))
			normal.append((side * cos(turn) / wide + up * sin(turn) + along * slope).normalized())
		rings.append(ring)
		normals.append(normal)
	for i in path.size() - 1:
		for k in sides:
			var n := (k + 1) % sides
			_face([rings[i][k], rings[i + 1][k], rings[i + 1][n]], [normals[i][k], normals[i + 1][k], normals[i + 1][n]])
			_face([rings[i][k], rings[i + 1][n], rings[i][n]], [normals[i][k], normals[i + 1][n], normals[i][n]])


## Turns itself to face outwards, whichever way round the corners come.
func _face(corners: Array, normals: Array) -> void:
	var a: Vector3 = corners[0]
	var b: Vector3 = corners[1]
	var c: Vector3 = corners[2]
	var flat := (c - a).cross(b - a)
	if flat.length_squared() < 1e-9:
		return
	var order := [0, 1, 2] if flat.dot(normals[0] + normals[1] + normals[2]) > 0.0 else [0, 2, 1]
	for i: int in order:
		_tool.set_color(_color)
		_tool.set_uv(Vector2(0.0, _glow))
		_tool.set_uv2(_joint)
		_tool.set_normal(normals[i])
		_tool.add_vertex(corners[i])


func _spike(from: Vector3, to: Vector3, thick: float, sides: int = 4) -> void:
	_tube([from, from.lerp(to, 0.4), to], [thick, thick * 0.7, 0.0], sides)


func _bead(at: Vector3, size: float, wide: float = 1.0) -> void:
	_tube([at + Vector3(0, -size, 0), at + Vector3(0, -size * 0.5, 0), at + Vector3(0, size * 0.5, 0), at + Vector3(0, size, 0)], [0.0, size * 0.9, size * 0.9, 0.0], 6, wide)


func _build(kind: Kind) -> ArrayMesh:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		Kind.INKLING: _inkling()
		Kind.TIN_RAT: _tin_rat()
		Kind.BLIGHT_WOLF: _blight_wolf()
		Kind.HOLLOW_DOLL: _hollow_doll()
		Kind.MIRROR_WISP: _mirror_wisp()
		Kind.BRIAR_KNIGHT: _briar_knight()
	_tool.index()
	return _tool.commit()


# --- The six of them; all look towards -Z --------------------------------------

## A blot of ink that learned to walk: hunched, long-armed, with a cracked paper mask.
func _inkling() -> void:
	_pen(INK)
	_tube([Vector3(0, 0.26, 0.04), Vector3(0, 0.42, 0.06), Vector3(0, 0.68, 0.02), Vector3(0, 0.86, -0.08), Vector3(0, 0.98, -0.10)], [0.10, 0.23, 0.27, 0.17, 0.05])
	_pen(INK_LIGHT)
	_tube([Vector3(0, 0.80, -0.14), Vector3(0, 0.92, -0.18), Vector3(0, 1.12, -0.17), Vector3(0, 1.24, -0.10)], [0.09, 0.19, 0.20, 0.05])
	_pen(Color("e9e2d2"))
	_tube([Vector3(0, 0.98, -0.30), Vector3(0, 1.01, -0.40)], [0.17, 0.10], 6, 0.9)
	_pen(BLIGHT, 1.0)
	for side: float in [-1.0, 1.0]:
		_tube([Vector3(0.03 * side, 1.02, -0.415), Vector3(0.12 * side, 1.08, -0.39)], [0.035, 0.012], 4)
	_pen(INK)
	for side: float in [-1.0, 1.0]:
		_spike(Vector3(0.12 * side, 1.16, -0.10), Vector3(0.26 * side, 1.46, 0.06), 0.06)
		_pen(INK, 0.0, side, 0.78)
		_tube([Vector3(0.22 * side, 0.78, -0.04), Vector3(0.36 * side, 0.52, -0.08), Vector3(0.34 * side, 0.26, -0.20)], [0.07, 0.055, 0.05], 5)
		_pen(MIRROR, 0.5, side, 0.78)
		for claw in 3:
			_spike(Vector3((0.30 + claw * 0.045) * side, 0.27, -0.22), Vector3((0.28 + claw * 0.06) * side, 0.08, -0.34), 0.022, 3)
		_pen(INK, 0.0, -side, 0.34)
		_tube([Vector3(0.11 * side, 0.36, 0.05), Vector3(0.13 * side, 0.18, 0.02), Vector3(0.13 * side, 0.02, -0.03)], [0.08, 0.055, 0.075], 5)


## Wound up and never let down again.
func _tin_rat() -> void:
	var tin := Color("7e8296")
	var brass := Color("b98a45")
	_pen(tin)
	_tube([Vector3(0, 0.26, 0.42), Vector3(0, 0.30, 0.28), Vector3(0, 0.32, 0.02), Vector3(0, 0.29, -0.22), Vector3(0, 0.25, -0.44), Vector3(0, 0.22, -0.56)], [0.04, 0.19, 0.22, 0.17, 0.09, 0.03])
	_pen(Color("4a4f66"))
	_tube([Vector3(0, 0.32, 0.06), Vector3(0, 0.32, 0.0)], [0.232, 0.232])
	_pen(brass)
	for side: float in [-1.0, 1.0]:
		_tube([Vector3(0.12 * side, 0.40, -0.20), Vector3(0.17 * side, 0.52, -0.16), Vector3(0.18 * side, 0.60, -0.14)], [0.04, 0.09, 0.0], 5)
	_tube([Vector3(0, 0.50, 0.12), Vector3(0, 0.66, 0.14)], [0.025, 0.025], 4)
	for side: float in [-1.0, 1.0]:
		_tube([Vector3(0.02 * side, 0.70, 0.14), Vector3(0.13 * side, 0.74, 0.14), Vector3(0.15 * side, 0.66, 0.14)], [0.03, 0.045, 0.02], 4)
	_pen(Color("ff5a7a"), 1.0)
	for side: float in [-1.0, 1.0]:
		_bead(Vector3(0.085 * side, 0.32, -0.38), 0.03)
	_pen(brass)
	_tube([Vector3(0, 0.26, 0.42), Vector3(0.05, 0.22, 0.62), Vector3(-0.04, 0.30, 0.84)], [0.03, 0.022, 0.0], 4)
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			_pen(Color("4a4f66"), 0.0, side * end, 0.24)
			_tube([Vector3(0.14 * side, 0.26, 0.20 * end), Vector3(0.18 * side, 0.12, 0.22 * end), Vector3(0.17 * side, 0.01, 0.18 * end - 0.05)], [0.055, 0.03, 0.04], 4)


## A beast of the Crimson Woods that looked into the wrong glass.
func _blight_wolf() -> void:
	var fur := Color("3a2838")
	_pen(fur)
	_tube([Vector3(0, 0.62, 0.56), Vector3(0, 0.66, 0.40), Vector3(0, 0.66, 0.08), Vector3(0, 0.72, -0.24), Vector3(0, 0.84, -0.46)], [0.06, 0.18, 0.20, 0.26, 0.15], 7, 0.86)
	_tube([Vector3(0, 0.84, -0.38), Vector3(0, 0.94, -0.54), Vector3(0, 0.88, -0.74), Vector3(0, 0.83, -0.94)], [0.14, 0.17, 0.10, 0.04], 6, 0.95)
	_pen(Color("5c3a4c"))
	for i in 5:
		var back := -0.42 + i * 0.17
		_spike(Vector3(0, 0.86 - i * 0.035, back), Vector3(0, 1.20 - i * 0.07, back + 0.20), 0.09)
	for side: float in [-1.0, 1.0]:
		_spike(Vector3(0.09 * side, 1.04, -0.50), Vector3(0.14 * side, 1.28, -0.42), 0.055)
		_spike(Vector3(0.18 * side, 0.80, -0.30), Vector3(0.34 * side, 0.96, -0.06), 0.08)
	_pen(BLIGHT, 1.0)
	for side: float in [-1.0, 1.0]:
		_tube([Vector3(0.06 * side, 0.95, -0.70), Vector3(0.13 * side, 0.99, -0.62)], [0.028, 0.012], 4)
		_tube([Vector3(0.195 * side, 0.74, -0.20), Vector3(0.205 * side, 0.62, 0.02), Vector3(0.17 * side, 0.72, 0.26)], [0.012, 0.022, 0.0], 3)
	_pen(Color("efe6da"))
	for side: float in [-1.0, 1.0]:
		_spike(Vector3(0.05 * side, 0.81, -0.86), Vector3(0.055 * side, 0.70, -0.88), 0.018, 3)
	_pen(fur)
	_tube([Vector3(0, 0.64, 0.52), Vector3(0, 0.74, 0.78), Vector3(0, 0.62, 1.06)], [0.06, 0.10, 0.0], 5)
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			_pen(fur, 0.0, side * end, 0.60)
			_tube([Vector3(0.15 * side, 0.64, 0.30 * end - 0.02), Vector3(0.18 * side, 0.34, 0.34 * end + 0.04), Vector3(0.17 * side, 0.14, 0.30 * end), Vector3(0.17 * side, 0.0, 0.30 * end - 0.08)], [0.10, 0.06, 0.042, 0.065], 5)


## Porcelain from the Syndicate's shelves. The key in its back turns by itself now.
func _hollow_doll() -> void:
	var dress := Color("6d2f4f")
	var lace := Color("d8c7d4")
	var china := Color("efe4e2")
	_pen(dress)
	_tube([Vector3(0, 0.10, 0), Vector3(0, 0.30, 0), Vector3(0, 0.62, 0), Vector3(0, 0.80, 0)], [0.44, 0.40, 0.22, 0.13], 9)
	_pen(lace)
	_tube([Vector3(0, 0.06, 0), Vector3(0, 0.14, 0)], [0.47, 0.44], 9)
	_tube([Vector3(0, 1.10, 0), Vector3(0, 1.16, 0)], [0.17, 0.10], 8)
	_pen(dress.lightened(0.12))
	_tube([Vector3(0, 0.78, 0), Vector3(0, 0.98, 0), Vector3(0, 1.12, 0)], [0.13, 0.18, 0.12], 7, 1.1)
	_pen(china)
	_tube([Vector3(0, 1.12, -0.01), Vector3(0, 1.22, -0.02), Vector3(0, 1.42, -0.02), Vector3(0, 1.56, 0)], [0.06, 0.19, 0.21, 0.08], 8)
	_pen(Color("2c1a2c"))
	_tube([Vector3(0, 1.16, 0.10), Vector3(0, 1.34, 0.08), Vector3(0, 1.56, 0.04), Vector3(0, 1.66, 0.02)], [0.20, 0.25, 0.22, 0.04], 8)
	_pen(Color("150b18"))
	_bead(Vector3(-0.075, 1.36, -0.205), 0.045)
	_pen(BLIGHT, 1.0)
	_bead(Vector3(0.075, 1.36, -0.205), 0.05)
	# The crack runs from the living eye to the chin.
	_tube([Vector3(0.09, 1.30, -0.205), Vector3(0.05, 1.24, -0.20), Vector3(0.08, 1.17, -0.15)], [0.014, 0.012, 0.0], 3)
	_pen(Color("b98a45"))
	_tube([Vector3(0, 0.98, 0.16), Vector3(0, 0.98, 0.34)], [0.025, 0.025], 4)
	for side: float in [-1.0, 1.0]:
		_tube([Vector3(0.03 * side, 0.98, 0.36), Vector3(0.14 * side, 1.04, 0.36), Vector3(0.15 * side, 0.93, 0.36)], [0.03, 0.045, 0.02], 4)
		_pen(china, 0.0, side * 0.7, 1.06)
		_tube([Vector3(0.18 * side, 1.06, 0), Vector3(0.28 * side, 0.86, -0.06), Vector3(0.25 * side, 0.66, -0.20)], [0.065, 0.05, 0.045], 5)
		_pen(Color("150b18"), 0.0, side, 0.24)
		_tube([Vector3(0.11 * side, 0.26, 0), Vector3(0.11 * side, 0.0, -0.04)], [0.05, 0.075], 5)
		_pen(Color("b98a45"))


## Splinters of the Mirror round an eye that never closes.
func _mirror_wisp() -> void:
	_pen(Color("8fd8f2"), 0.20)
	_bead(Vector3(0, 0.80, 0), 0.19)
	_pen(BLIGHT, 1.0)
	_tube([Vector3(0, 0.80, -0.16), Vector3(0, 0.80, -0.22)], [0.10, 0.05], 6)
	_pen(Color("120a1e"))
	_tube([Vector3(0, 0.80, -0.215), Vector3(0, 0.80, -0.235)], [0.05, 0.02], 4)
	for i in 6:
		var turn := TAU * i / 6.0 + 0.3
		var out := Vector3(sin(turn), 0, cos(turn))
		var tall := 0.42 if i % 2 == 0 else 0.28
		_pen(MIRROR if i % 2 == 0 else Color("6f7fd0"), 0.10)
		var at := Vector3(0, 0.80, 0) + out * 0.36
		_tube([at + Vector3(0, -tall, 0) + out * 0.02, at + Vector3(0, -0.04, 0) + out * 0.10, at + Vector3(0, tall * 0.8, 0)], [0.0, 0.10, 0.0], 4, 0.55)
	_pen(INK_LIGHT)
	for i in 3:
		var turn := TAU * i / 3.0
		_tube([Vector3(0, 0.62, 0), Vector3(sin(turn) * 0.10, 0.36, cos(turn) * 0.10 + 0.06), Vector3(sin(turn) * 0.05, 0.08, cos(turn) * 0.05 + 0.20)], [0.07, 0.045, 0.0], 4)


## A suit of armour with nothing in it but thorns.
func _briar_knight() -> void:
	var plate := Color("4d5568")
	var dark := Color("23263a")
	var thorn := Color("5d7a3c")
	_pen(dark)
	_tube([Vector3(0, 0.62, 0), Vector3(0, 0.80, 0)], [0.24, 0.26], 7, 1.2)
	_pen(plate)
	_tube([Vector3(0, 0.74, 0), Vector3(0, 0.96, -0.02), Vector3(0, 1.24, -0.03), Vector3(0, 1.44, 0)], [0.25, 0.33, 0.40, 0.18], 8, 1.15)
	_tube([Vector3(0, 1.42, -0.02), Vector3(0, 1.52, -0.03), Vector3(0, 1.76, -0.03), Vector3(0, 1.94, 0.0)], [0.13, 0.20, 0.20, 0.05], 7)
	_pen(BLIGHT, 1.0)
	_tube([Vector3(-0.13, 1.64, -0.19), Vector3(0, 1.62, -0.245), Vector3(0.13, 1.64, -0.19)], [0.012, 0.03, 0.012], 4)
	_tube([Vector3(0, 1.00, -0.36), Vector3(0, 1.20, -0.45)], [0.0, 0.06], 4)
	_pen(thorn)
	_tube([Vector3(-0.34, 0.84, -0.18), Vector3(-0.10, 1.02, -0.40), Vector3(0.20, 1.18, -0.42), Vector3(0.44, 1.36, -0.10)], [0.035, 0.04, 0.04, 0.03], 4)
	for i in 4:
		var t := i / 3.0
		var at := Vector3(-0.26, 0.90, -0.28).lerp(Vector3(0.36, 1.30, -0.26), t) + Vector3(0, 0, -0.10 * sin(t * PI))
		_spike(at, at + Vector3(0.04, 0.10, -0.16), 0.03, 3)
	for side: float in [-1.0, 1.0]:
		_pen(plate.lightened(0.08))
		_tube([Vector3(0.36 * side, 1.44, 0), Vector3(0.52 * side, 1.40, 0), Vector3(0.60 * side, 1.22, 0)], [0.12, 0.21, 0.13], 7)
		_pen(thorn)
		_spike(Vector3(0.50 * side, 1.52, 0), Vector3(0.62 * side, 1.86, 0.06), 0.06)
		_spike(Vector3(0.44 * side, 1.52, 0.10), Vector3(0.46 * side, 1.78, 0.26), 0.05)
		_pen(dark, 0.0, side * 0.6, 1.30)
		_tube([Vector3(0.54 * side, 1.26, 0), Vector3(0.62 * side, 0.94, -0.04)], [0.11, 0.09], 6)
		_pen(plate, 0.0, side * 0.6, 1.30)
		_tube([Vector3(0.62 * side, 0.98, -0.04), Vector3(0.64 * side, 0.72, -0.16), Vector3(0.63 * side, 0.60, -0.22)], [0.14, 0.12, 0.10], 6)
		_pen(dark, 0.0, -side * 0.7, 0.70)
		_tube([Vector3(0.19 * side, 0.70, 0), Vector3(0.21 * side, 0.40, -0.02)], [0.14, 0.11], 6)
		_pen(plate, 0.0, -side * 0.7, 0.70)
		_tube([Vector3(0.21 * side, 0.44, -0.02), Vector3(0.21 * side, 0.12, 0.0), Vector3(0.21 * side, 0.0, -0.08)], [0.13, 0.11, 0.15], 6)
	# The club: a root torn out of the ground.
	_pen(Color("4a3426"), 0.0, 0.6, 1.30)
	_tube([Vector3(0.63, 0.50, -0.02), Vector3(0.63, 0.62, -0.40), Vector3(0.63, 0.80, -0.86), Vector3(0.63, 0.90, -1.06)], [0.05, 0.08, 0.17, 0.06], 6)
	_pen(thorn, 0.0, 0.6, 1.30)
	for i in 4:
		var turn := TAU * i / 4.0 + 0.4
		_spike(Vector3(0.63, 0.78, -0.82) + Vector3(cos(turn), sin(turn), 0) * 0.12, Vector3(0.63, 0.80, -0.86) + Vector3(cos(turn), sin(turn), 0) * 0.32, 0.045, 3)
