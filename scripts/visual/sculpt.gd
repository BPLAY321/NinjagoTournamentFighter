class_name Sculpt
extends RefCounted
## Builds one smooth mesh out of lofts, hair blades, plates and badges. Colour, finish, outline
## width, weave and bone weights are stored per vertex, so a whole fighter is a single surface.
##   UV2      where the vertex sits on its weave: round the garment, and up from the hem
##   CUSTOM0  R weave number   G 1 when the weave must not repeat upwards

const CLOTH := 0.0
const SKIN := 0.25
const HAIR := 0.5
const METAL := 1.0

## Slices of assets/fabrics/weaves.png, in order. AUTO picks one that suits the finish.
enum Weave { AUTO = -1, PLAIN, WOVEN, HEM, BROCADE, LEATHER, PLATE, KNIT, PLEAT, LACE, SCALES, FUR, STRANDS, QUILT, CLOCKWORK, STRIPE, BOOT }
## Badges start here; the slice of assets/fabrics/emblems.png is the rest.
const EMBLEM := 32
## Weaves that belong to the hem: drawn once, then plain cloth to the top.
const ONCE: Array[int] = [Weave.HEM, Weave.BROCADE, Weave.PLEAT, Weave.LACE, Weave.STRIPE]
## Weaves stretched over the whole height of the piece.
const FITTED: Array[int] = [Weave.PLATE, Weave.LEATHER, Weave.STRANDS, Weave.BOOT]

static var _toon: ShaderMaterial
static var _outline: ShaderMaterial

## Applied to everything added until it is changed again.
var place := Transform3D.IDENTITY
var color := Color.WHITE
## Colour at the far end of a loft or lock. Same as `color` unless blend() is used.
var end_color := Color.WHITE
var finish := CLOTH
var glow := 0.0
var outline := 1.0
var weave: int = Weave.AUTO
## Metres one repeat of the weave covers.
var tile := 0.30
## Shifts and mirrors the weave round the garment: -1 turns it over for the left side.
var hand := 1.0
## Muscles, busts and shoulder blades: [degrees round from the front, height, radius, how far out].
## Every loft made at home() bulges over them, so clothes follow the body underneath.
var relief: Array = []

var _skinned: bool = false
var _bone_a: int = 0
var _bone_b: int = 0
var _blend_from: float = 0.0
var _blend_to: float = 1.0
var _skirt_bones: PackedInt32Array = PackedInt32Array()
var _chain: PackedInt32Array = PackedInt32Array()

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _tangents := PackedFloat32Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _weave_uvs := PackedVector2Array()
var _notes := PackedByteArray()
var _indices := PackedInt32Array()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()


func _init(skinned: bool = false) -> void:
	_skinned = skinned


static func clear() -> void:
	_toon = null
	_outline = null


static func toon() -> ShaderMaterial:
	if _toon == null:
		_toon = ShaderMaterial.new()
		_toon.shader = preload("res://shaders/anime_toon.gdshader")
		_toon.set_shader_parameter("weaves", load("res://assets/fabrics/weaves.png"))
		_toon.set_shader_parameter("emblems", load("res://assets/fabrics/emblems.png"))
		_outline = ShaderMaterial.new()
		_outline.shader = preload("res://shaders/anime_outline.gdshader")
		_outline.render_priority = -1
		_toon.next_pass = _outline
	return _toon


# --- Brush -------------------------------------------------------------------

func paint(p_color: Color, p_finish: float = CLOTH, p_glow: float = 0.0, p_outline: float = 1.0) -> Sculpt:
	color = p_color
	end_color = p_color
	finish = p_finish
	glow = p_glow
	outline = p_outline
	weave = Weave.AUTO
	tile = 0.30
	return self


## Lays a weave over whatever is added next. paint() and blend() reset it.
func cloth(p_weave: int, metres: float = 0.30) -> Sculpt:
	weave = p_weave
	tile = metres
	return self


func blend(from: Color, to: Color, p_finish: float = CLOTH) -> Sculpt:
	paint(from, p_finish)
	end_color = to
	return self


## Rigidly follow one bone.
func bind(bone: int) -> Sculpt:
	_bone_a = bone
	_bone_b = bone
	_skirt_bones = PackedInt32Array()
	_chain = PackedInt32Array()
	return self


## Bend between two bones: `a` at height `from`, `b` at height `to`.
func bend(a: int, b: int, from: float, to: float) -> Sculpt:
	_bone_a = a
	_bone_b = b
	_blend_from = from
	_blend_to = to
	_skirt_bones = PackedInt32Array()
	_chain = PackedInt32Array()
	return self


## Hang from bone `a` at height `from`, swinging with four bones (front, right, back, left) at `to`.
func drape(a: int, four: PackedInt32Array, from: float, to: float) -> Sculpt:
	_bone_a = a
	_blend_from = from
	_blend_to = to
	_skirt_bones = four
	_chain = PackedInt32Array()
	return self


## Hang along the length of the shape itself: its root follows the first bone, its tip the last.
## For hair, tails, ribbons and coat-tails.
func along(bones: Array) -> Sculpt:
	_chain = PackedInt32Array(bones)
	_skirt_bones = PackedInt32Array()
	return self


func move(at: Vector3, degrees: Vector3 = Vector3.ZERO, scaled: Vector3 = Vector3.ONE) -> Sculpt:
	var turn := Basis.from_euler(degrees * PI / 180.0)
	place = Transform3D(turn * Basis.from_scale(scaled), at)
	return self


func home() -> Sculpt:
	place = Transform3D.IDENTITY
	return self


# --- Shapes ------------------------------------------------------------------

## Rings stacked along Y. Each ring is [y, half width, half depth, z offset, depth behind], the
## last two optional: a calf is deeper behind than in front.
## `corner` above 2 squares the cross-section off; `pleats` adds folds that deepen downwards.
## The rings are only a guide: a smooth curve is drawn through them.
func loft(guide: Array, sides: int = 12, corner: float = 2.0, pleats: int = 0, depth: float = 0.0, capped: bool = true) -> void:
	var rings := _refine(guide)
	var widest := 0.0
	for ring: Array in rings:
		widest = maxf(widest, ring[1])
	sides = maxi(sides, clampi(int(widest * 150.0), 10, 32))
	if pleats > 0:
		sides = maxi(sides, pleats * 6)
	var low: float = rings[0][0]
	var tall: float = maxf(0.0001, absf(float(rings[-1][0]) - low))
	var grid: Array[PackedVector3Array] = []
	var bulging := not relief.is_empty() and place == Transform3D.IDENTITY
	for r in rings.size():
		var ring: Array = rings[r]
		var shift: float = ring[3] if ring.size() > 3 else 0.0
		var behind: float = ring[4] if ring.size() > 4 else ring[2]
		var row := PackedVector3Array()
		var fold := depth * (1.0 - absf(float(ring[0]) - low) / tall)
		for s in sides:
			var angle := TAU * s / sides
			var sx := sin(angle)
			var cz := cos(angle)
			if corner != 2.0:
				sx = signf(sx) * pow(absf(sx), 2.0 / corner)
				cz = signf(cz) * pow(absf(cz), 2.0 / corner)
			var swell := 1.0 + fold * cos(angle * pleats) if pleats > 0 else 1.0
			if bulging:
				swell += _bulge(rad_to_deg(angle), ring[0], ring[1])
			row.append(Vector3(sx * ring[1] * swell, ring[0], shift - cz * (ring[2] if cz > 0.0 else behind) * swell))
		grid.append(row)
	surface(grid, true, capped, capped)


func _bulge(degrees: float, y: float, wide: float) -> float:
	var out := 0.0
	for bump: Array in relief:
		var across := deg_to_rad(wrapf(degrees - float(bump[0]), -180.0, 180.0)) * wide
		var far := (across * across + pow(y - float(bump[1]), 2.0)) / pow(bump[2], 2.0)
		if far < 5.0:
			out += float(bump[3]) / maxf(wide, 0.05) * exp(-far * 1.4)
	return out


## Adds rings where the guide rings are far apart, on a curve that never overshoots them.
static func _refine(guide: Array) -> Array:
	var last := guide.size() - 1
	if last < 2:
		return guide
	var out: Array = []
	for i in last:
		var here: Array = guide[i]
		var next: Array = guide[i + 1]
		out.append(here)
		var gap := absf(float(next[0]) - float(here[0]))
		if gap < 0.030:
			continue
		var before: Array = guide[maxi(0, i - 1)]
		var after: Array = guide[mini(last, i + 2)]
		var steps := 2 if gap < 0.10 else 3
		for step in range(1, steps):
			var t := float(step) / steps
			var ring: Array = [lerpf(here[0], next[0], t)]
			for k in range(1, 5):
				var a := _measure(here, k)
				var b := _measure(next, k)
				var from := _measure(before, k)
				var to := _measure(after, k)
				ring.append(clampf(cubic_interpolate(a, b, from, to, t), minf(a, b), maxf(a, b)))
			out.append(ring)
	out.append(guide[last])
	return out


static func _measure(ring: Array, k: int) -> float:
	if ring.size() > k:
		return ring[k]
	return ring[2] if k == 4 else 0.0


## A loft along Z instead of Y. Rings are [z, half width, half height].
func loft_z(rings: Array, sides: int = 8) -> void:
	var grid: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var row := PackedVector3Array()
		for i in sides:
			var angle := TAU * (i + 0.5) / sides
			row.append(Vector3(sin(angle) * ring[1], cos(angle) * ring[2], ring[0]))
		grid.append(row)
	surface(grid, true, true, true)


## A tube along any path. Radii are given per point; `flat` squashes it along `up`.
func tube(points: Array, radii: Array, sides: int = 8, flat: float = 1.0, up: Vector3 = Vector3.BACK) -> void:
	var grid: Array[PackedVector3Array] = []
	for i in points.size():
		var here: Vector3 = points[i]
		var before: Vector3 = points[maxi(0, i - 1)]
		var after: Vector3 = points[mini(points.size() - 1, i + 1)]
		var along := (after - before).normalized()
		var side := along.cross(up)
		if side.length_squared() < 0.0001:
			side = along.cross(Vector3.RIGHT)
		side = side.normalized()
		var top := side.cross(along).normalized()
		var row := PackedVector3Array()
		for s in sides:
			var angle := TAU * s / sides
			row.append(here + side * sin(angle) * radii[i] + top * cos(angle) * radii[i] * flat)
		grid.append(row)
	surface(grid, true, true, true)


## One pointed blade of hair through `points`, lying flat against direction `out`. The outside has
## a raised ridge, so every blade catches its own line of light.
func lock(points: Array, width: float, thickness: float = 0.45, out: Vector3 = Vector3.FORWARD, blunt: float = 0.0, steps: int = 8) -> void:
	var path := smooth_path(points, steps)
	var grid: Array[PackedVector3Array] = []
	var last := path.size() - 1
	for i in path.size():
		var t := float(i) / last
		var along_path := (path[mini(last, i + 1)] - path[maxi(0, i - 1)]).normalized()
		var side := along_path.cross(out)
		if side.length_squared() < 0.001:
			side = along_path.cross(Vector3.RIGHT)
		side = side.normalized()
		var top := side.cross(along_path).normalized()
		if top.dot(out) < 0.0:
			top = -top
		# Swells below the root, stays full, then narrows quickly to a point.
		var swell := width * (0.58 + 0.42 * sin(minf(t * 2.0, 1.0) * PI * 0.5)) * pow(1.0 - pow(t, 1.35) * (1.0 - blunt), 0.80)
		var row := PackedVector3Array()
		for corner: Vector2 in _BLADE:
			row.append(path[i] + side * corner.x * swell + top * corner.y * swell * thickness)
		grid.append(row)
	surface(grid, true, true, blunt > 0.0)


const _BLADE: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.52, 0.72), Vector2(0.0, 1.10), Vector2(-0.52, 0.72), Vector2(-1.0, 0.0), Vector2(0.0, -0.45)]

## A rounded crescent: plump on top, hollow underneath, the way a lock of hair sits on a head.
const CRESCENT: Array[Vector2] = [
	Vector2(0.92, 0.10), Vector2(0.62, 0.72), Vector2(0.0, 1.0), Vector2(-0.62, 0.72), Vector2(-0.92, 0.10),
	Vector2(-0.58, -0.30), Vector2(0.0, -0.50), Vector2(0.58, -0.30),
]
## A soft diamond, for strands that should read as a rope seen from any side.
const DIAMOND: Array[Vector2] = [
	Vector2(1.0, 0.0), Vector2(0.52, 0.62), Vector2(0.0, 0.88), Vector2(-0.52, 0.62), Vector2(-1.0, 0.0),
	Vector2(-0.52, -0.62), Vector2(0.0, -0.88), Vector2(0.52, -0.62),
]
## A half round, for strands that lie flat against the head.
const DOME: Array[Vector2] = [
	Vector2(1.0, 0.0), Vector2(0.72, 0.62), Vector2(0.0, 0.86), Vector2(-0.72, 0.62), Vector2(-1.0, 0.0),
	Vector2(-0.62, -0.12), Vector2(0.62, -0.12),
]


## Sweeps `profile` along the smooth spline through `points`: one clean strand with rounded
## shoulders, swelling just below the root and narrowing to a soft point (`taper`) or a cut end
## (`blunt`). `width` is across the strand, `depth` is its thickness away from `out`.
func sweep(points: Array, profile: Array[Vector2], width: float, depth: float, out: Vector3, taper: float = 0.35, steps: int = 14, blunt: float = 0.0) -> void:
	var path := smooth_path(points, steps)
	if path.size() < 3:
		return
	var grid: Array[PackedVector3Array] = []
	var last := path.size() - 1
	for i in path.size():
		var t := float(i) / last
		var along_path := (path[mini(last, i + 1)] - path[maxi(0, i - 1)]).normalized()
		var side := along_path.cross(out)
		if side.length_squared() < 0.001:
			side = along_path.cross(Vector3.RIGHT)
		side = side.normalized()
		var top := side.cross(along_path).normalized()
		if top.dot(out) < 0.0:
			top = -top
		# Full at the root, a gentle swell below it, then a long even taper to the tip.
		var swell := (0.74 + 0.26 * sin(minf(t * 2.4, 1.0) * PI * 0.5)) * (1.0 - (1.0 - taper) * pow(t, 1.6) * (1.0 - blunt * 0.85))
		var row := PackedVector3Array()
		for corner: Vector2 in profile:
			row.append(path[i] + side * corner.x * width * swell + top * corner.y * depth * swell)
		grid.append(row)
	surface(grid, true, true, blunt > 0.05)


## Moves everything added so far, for splitting a figure into parts that sit under their own node.
func shift(by: Vector3) -> Sculpt:
	for i in _vertices.size():
		_vertices[i] += by
	return self



## Ellipsoid.
func ball(at: Vector3, radii: Vector3, sides: int = 10, rows: int = 6) -> void:
	var grid: Array[PackedVector3Array] = []
	for r in rows + 1:
		var pitch := PI * r / rows - PI * 0.5
		var row := PackedVector3Array()
		for s in sides:
			var angle := TAU * s / sides
			var ring := maxf(cos(pitch), 0.001)
			row.append(at + Vector3(sin(angle) * ring * radii.x, sin(pitch) * radii.y, -cos(angle) * ring * radii.z))
		grid.append(row)
	surface(grid, true, false, false)


## Two-sided sheet from a grid of points, for capes, ribbons and wings.
func sheet(grid: Array[PackedVector3Array], thickness: float = 0.012) -> void:
	surface(grid, false, false, false, thickness * 0.5)
	var back: Array[PackedVector3Array] = []
	for row in grid:
		var turned := row.duplicate()
		turned.reverse()
		back.append(turned)
	surface(back, false, false, false, thickness * 0.5)


## Any grid of points: rows along the shape, columns around it.
func surface(grid: Array[PackedVector3Array], wrap: bool, cap_start: bool, cap_end: bool, lift: float = 0.0) -> void:
	var rows := grid.size()
	var columns := grid[0].size()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var shades := PackedFloat32Array()
	var spots := PackedVector2Array()
	var pattern := _pattern()
	var climb := _climb(grid)
	var around := _around(grid, wrap)
	# A closed shape needs its first column twice: the weave starts and ends there.
	var stride := columns + 1 if wrap else columns
	for r in rows:
		var above := grid[mini(rows - 1, r + 1)]
		var below := grid[maxi(0, r - 1)]
		var row := grid[r]
		var middle := Vector3.ZERO
		if wrap:
			for point in row:
				middle += point
			middle /= columns
		for k in stride:
			var c := k % columns
			var right: Vector3 = row[(c + 1) % columns] if wrap else row[mini(columns - 1, c + 1)]
			var left: Vector3 = row[posmod(c - 1, columns)] if wrap else row[maxi(0, c - 1)]
			var normal := (above[c] - below[c]).cross(right - left)
			var width := row[0].distance_squared_to(row[columns / 2])
			if width < 0.000001:
				normal = (row[c] - below[c]) if r > rows / 2 else (row[c] - above[c])
			if normal.length_squared() < 0.0000000001:
				normal = (row[c] - middle) if wrap else Vector3.UP
				if normal.length_squared() < 0.0000000001:
					normal = row[c] - below[c] if r > 0 else row[c] - above[c]
			normal = normal.normalized()
			points.append(row[c] + normal * lift)
			normals.append(normal)
			shades.append(float(r) / maxi(1, rows - 1))
			spots.append(Vector2(around * k / maxf(1.0, stride - 1.0) * hand, climb[r]))
	# Closed shapes always face outwards, whichever way their path runs.
	var inside_out := false
	if wrap:
		var facing := 0.0
		for r in rows:
			var middle := Vector3.ZERO
			for point in grid[r]:
				middle += point
			middle /= columns
			for c in columns:
				facing += (grid[r][c] - middle).dot(normals[r * stride + c])
		inside_out = facing < 0.0
	if inside_out:
		for i in normals.size():
			normals[i] = -normals[i]
	var triangles := PackedInt32Array()
	var spans := columns if wrap else columns - 1
	for r in rows - 1:
		for c in spans:
			var a := r * stride + c
			var b := a + 1
			if inside_out:
				triangles.append_array([a, a + stride, b, b, a + stride, b + stride])
			else:
				triangles.append_array([a, b, a + stride, b, b + stride, a + stride])
	_add(points, normals, normals, triangles, shades, spots, pattern)
	if cap_start:
		_cap(grid[0], grid[mini(1, rows - 1)], not inside_out, 0.0)
	if cap_end:
		_cap(grid[rows - 1], grid[maxi(0, rows - 2)], inside_out, 1.0)


func _pattern() -> int:
	if weave != Weave.AUTO:
		return weave
	if finish == METAL:
		return Weave.PLAIN
	if finish == HAIR:
		return Weave.STRANDS
	return Weave.WOVEN if finish == CLOTH and glow <= 0.0 else Weave.PLAIN


## How far up the weave each row lies, measured from the lower end of the shape.
func _climb(grid: Array[PackedVector3Array]) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var far := 0.0
	var probe := grid[0].size() / 3
	for r in grid.size():
		if r > 0:
			far += (grid[r][0].distance_to(grid[r - 1][0]) + grid[r][probe].distance_to(grid[r - 1][probe])) * 0.5
		out.append(far)
	var scale := 1.0 / maxf(far, 0.0001) if _pattern() in FITTED else 1.0 / tile
	var hangs := (place * grid[0][0]).y > (place * grid[-1][0]).y
	for r in out.size():
		out[r] = (far - out[r] if hangs else out[r]) * scale
	return out


## Whole repeats round the widest row.
func _around(grid: Array[PackedVector3Array], wrap: bool) -> float:
	var pattern := _pattern()
	if pattern == Weave.PLAIN:
		return 0.0
	var longest := 0.0
	for r in range(0, grid.size(), maxi(1, grid.size() / 4)):
		var row := grid[r]
		var length := 0.0
		for c in range(1, row.size()):
			length += row[c].distance_to(row[c - 1])
		longest = maxf(longest, length)
	if pattern == Weave.STRANDS:
		return maxf(0.35, longest / 0.45)
	var repeats := longest / (tile if not pattern in FITTED else 0.28)
	return maxf(1.0, roundf(repeats)) if wrap else repeats


func _cap(ring: PackedVector3Array, inner: PackedVector3Array, clockwise: bool, shade: float) -> void:
	var center := Vector3.ZERO
	var behind := Vector3.ZERO
	for i in ring.size():
		center += ring[i]
		behind += inner[i]
	center /= ring.size()
	behind /= ring.size()
	if ring[0].distance_squared_to(center) < 0.000004:
		return
	var normal := (center - behind).normalized()
	var points := PackedVector3Array([center])
	var normals := PackedVector3Array([normal])
	var outward := PackedVector3Array([normal])
	var shades := PackedFloat32Array([shade])
	var triangles := PackedInt32Array()
	for i in ring.size():
		points.append(ring[i])
		normals.append(normal)
		outward.append((ring[i] - center).normalized() + normal * 0.4)
		shades.append(shade)
		var next := (i + 1) % ring.size() + 1
		if clockwise:
			triangles.append_array([0, next, i + 1])
		else:
			triangles.append_array([0, i + 1, next])
	_add(points, normals, outward, triangles, shades)


## Flat-shaded box, for buckles, blades of grass and machinery.
func box(size: Vector3, at: Vector3 = Vector3.ZERO, degrees: Vector3 = Vector3.ZERO, taper: float = 1.0) -> void:
	var turn := Basis.from_euler(degrees * PI / 180.0)
	var h := size * 0.5
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var outward := PackedVector3Array()
	var triangles := PackedInt32Array()
	for axis in 3:
		for direction: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = direction
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = 1.0
			var first := points.size()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := n + u * corner.x + v * corner.y
				var shrink := taper if p.y > 0.0 else 1.0
				points.append(at + turn * (p * h * Vector3(shrink, 1.0, shrink)))
				normals.append(turn * n)
				outward.append(turn * p.normalized())
			if direction > 0.0:
				triangles.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
			else:
				triangles.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	_add(points, normals, outward, triangles, PackedFloat32Array())


## Extruded outline in the YZ plane (x is thickness): blades, axe heads, plates.
## Points are (z, y). `sharp` thins the rim so edges catch the light.
func plate(outline_points: PackedVector2Array, thickness: float, sharp: float = 0.25) -> void:
	var fill := Geometry2D.triangulate_polygon(outline_points)
	if fill.is_empty():
		return
	var count := outline_points.size()
	var middle := Vector2.ZERO
	var area := 0.0
	for i in count:
		middle += outline_points[i]
		area += outline_points[i].cross(outline_points[(i + 1) % count])
	middle /= count
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var outward := PackedVector3Array()
	var triangles := PackedInt32Array()
	var rims: Array[Vector2] = []
	for i in count:
		var before := outline_points[posmod(i - 1, count)]
		var after := outline_points[(i + 1) % count]
		var edge := (after - before).normalized()
		rims.append(Vector2(edge.y, -edge.x) * signf(area))
	for side: float in [-1.0, 1.0]:
		var first := points.size()
		for i in count:
			var p := outline_points[i]
			points.append(Vector3(side * thickness * 0.5, p.y, p.x))
			normals.append(Vector3(side, rims[i].y * 0.55, rims[i].x * 0.55).normalized())
			outward.append(Vector3(side * 0.5, rims[i].y, rims[i].x).normalized())
		for t in range(0, fill.size(), 3):
			var a := first + fill[t]
			var b := first + fill[t + 1]
			var c := first + fill[t + 2]
			var up := (points[c] - points[a]).cross(points[b] - points[a])
			if up.x * side > 0.0:
				triangles.append_array([a, b, c])
			else:
				triangles.append_array([a, c, b])
	# The rim, pushed out a touch to read as a ground edge.
	for i in count:
		var j := (i + 1) % count
		var first := points.size()
		var p := outline_points[i]
		var q := outline_points[j]
		var rim_p := rims[i] * sharp * thickness
		var rim_q := rims[j] * sharp * thickness
		var n2 := (rims[i] + rims[j]).normalized()
		var n := Vector3(0.0, n2.y, n2.x)
		for item: Array in [[-0.5, p, rim_p * 0.0], [-0.5, q, rim_q * 0.0], [0.0, p, rim_p], [0.0, q, rim_q], [0.5, p, rim_p * 0.0], [0.5, q, rim_q * 0.0]]:
			var flat: Vector2 = item[1] + item[2]
			points.append(Vector3(item[0] * thickness, flat.y, flat.x))
			normals.append(n)
			outward.append((n + Vector3(item[0], 0, 0)).normalized())
		for strip in 2:
			var a := first + strip * 2
			var up := (points[a + 2] - points[a]).cross(points[a + 1] - points[a])
			if up.dot(n) > 0.0:
				triangles.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
			else:
				triangles.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	_add(points, normals, outward, triangles, PackedFloat32Array())


## A painted patch already laid on a surface: a fan around `center`.
func patch(center: Vector3, rim: PackedVector3Array, normal: Vector3, top: Color, bottom: Color) -> void:
	var points := PackedVector3Array([center])
	points.append_array(rim)
	var normals := PackedVector3Array()
	var low := INF
	var high := -INF
	for point in points:
		normals.append(normal)
		low = minf(low, point.y)
		high = maxf(high, point.y)
	var triangles := PackedInt32Array()
	for i in rim.size():
		var a := i + 1
		var b := (i + 1) % rim.size() + 1
		var up := (points[b] - center).cross(points[a] - center)
		if up.dot(normal) > 0.0:
			triangles.append_array([0, a, b])
		else:
			triangles.append_array([0, b, a])
	var keep_outline := outline
	outline = 0.0
	var first := _colors.size()
	_add(points, normals, normals, triangles, PackedFloat32Array())
	outline = keep_outline
	for i in points.size():
		var tone := bottom.lerp(top, (points[i].y - low) / maxf(0.0001, high - low))
		tone.a = 0.0
		_colors[first + i] = tone


# --- Assembly ----------------------------------------------------------------

func _add(points: PackedVector3Array, normals: PackedVector3Array, outward: PackedVector3Array, triangles: PackedInt32Array, shades: PackedFloat32Array, spots: PackedVector2Array = PackedVector2Array(), pattern: int = 0) -> void:
	var first := _vertices.size()
	var count := points.size()
	var placed := place * points if place != Transform3D.IDENTITY else points
	_vertices.append_array(placed)
	var a := color
	var b := end_color
	a.a = clampf(outline, 0.0, 1.0)
	b.a = a.a
	if place == Transform3D.IDENTITY:
		_normals.append_array(normals)
	else:
		var turn := place.basis.inverse().transposed()
		for normal in normals:
			_normals.append((turn * normal).normalized())
	var same := outward == normals
	var turned := place.basis.inverse().transposed()
	_tangents.resize((first + count) * 4)
	var at := first * 4
	for i in count:
		var o := _normals[first + i] if same else (turned * outward[i]).normalized()
		_tangents[at] = o.x
		_tangents[at + 1] = o.y
		_tangents[at + 2] = o.z
		_tangents[at + 3] = 1.0
		at += 4
	if shades.is_empty() or color == end_color:
		var tones := PackedColorArray()
		tones.resize(count)
		tones.fill(a)
		_colors.append_array(tones)
	else:
		for shade in shades:
			_colors.append(a.lerp(b, shade))
	var flat := PackedVector2Array()
	flat.resize(count)
	flat.fill(Vector2(finish, glow))
	_uvs.append_array(flat)
	var once := 255 if pattern in ONCE or pattern >= EMBLEM else 0
	var notes := PackedInt32Array()
	notes.resize(count)
	notes.fill(pattern | (once << 8))
	_notes.append_array(notes.to_byte_array())
	if spots.is_empty():
		spots.resize(placed.size())
	_weave_uvs.append_array(spots)
	for index in triangles:
		_indices.append(first + index)
	if _skinned:
		_weigh(placed, shades)


func _weigh(placed: PackedVector3Array, shades: PackedFloat32Array) -> void:
	if not _chain.is_empty():
		var links := _chain.size() - 1
		for i in placed.size():
			var at := smoothstep(0.08, 1.0, shades[i] if i < shades.size() else 0.0) * links
			var one := mini(int(at), links - 1)
			_bones.append_array([_chain[one], _chain[one + 1], 0, 0])
			_weights.append_array([1.0 - (at - one), at - one, 0.0, 0.0])
		return
	if not _skirt_bones.is_empty():
		for point in placed:
			var swing := clampf(inverse_lerp(_blend_from, _blend_to, point.y), 0.0, 1.0)
			var angle := fposmod(atan2(point.x, -point.z), TAU) / TAU * 4.0
			var one := int(angle) % 4
			var part := angle - floorf(angle)
			_bones.append_array([_bone_a, _skirt_bones[one], _skirt_bones[(one + 1) % 4], 0])
			_weights.append_array([1.0 - swing, swing * (1.0 - part), swing * part, 0.0])
		return
	if _bone_a == _bone_b:
		for i in placed.size():
			_bones.append_array([_bone_a, 0, 0, 0])
			_weights.append_array([1.0, 0.0, 0.0, 0.0])
		return
	for point in placed:
		var w := smoothstep(0.0, 1.0, clampf(inverse_lerp(_blend_from, _blend_to, point.y), 0.0, 1.0))
		_bones.append_array([_bone_a, _bone_b, 0, 0])
		_weights.append_array([1.0 - w, w, 0.0, 0.0])


func is_empty() -> bool:
	return _vertices.is_empty()


func vertex_count() -> int:
	return _vertices.size()


## Changes the proportions of everything added so far. Legs between the ankle and the hip grow by
## `legs`, and whatever hangs from `head_bones` shrinks towards `pivot` and moves up by `neck`.
func reshape(ankle: float, hip: float, legs: float, head_bones: PackedInt32Array, pivot: Vector3, head: float, neck: float) -> void:
	var lift := (hip - ankle) * (legs - 1.0)
	for i in _vertices.size():
		var p := _vertices[i]
		var body := Vector3(p.x, p.y + clampf(p.y - ankle, 0.0, hip - ankle) * (legs - 1.0), p.z)
		var share := 0.0
		for k in 3:
			if _weights[i * 4 + k] > 0.0 and head_bones.has(_bones[i * 4 + k]):
				share += _weights[i * 4 + k]
		if share > 0.0:
			body = body.lerp(pivot + (p - pivot) * head + Vector3(0, lift + neck, 0), share)
		_vertices[i] = body


func bake() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if _vertices.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TANGENT] = _tangents
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _weave_uvs
	arrays[Mesh.ARRAY_CUSTOM0] = _notes
	arrays[Mesh.ARRAY_INDEX] = _indices
	if _skinned:
		arrays[Mesh.ARRAY_BONES] = _bones
		arrays[Mesh.ARRAY_WEIGHTS] = _weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, toon())
	return mesh


# --- Curves ------------------------------------------------------------------

## Catmull-Rom through the given points.
static func smooth_path(points: Array, steps: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var last := points.size() - 1
	for i in steps + 1:
		var t := float(i) / steps * last
		var k := mini(int(t), last - 1)
		var a: Vector3 = points[k]
		var b: Vector3 = points[k + 1]
		var before: Vector3 = points[k - 1] if k > 0 else a * 2.0 - b
		var after: Vector3 = points[k + 2] if k + 2 <= last else b * 2.0 - a
		out.append(a.cubic_interpolate(b, before, after, t - k))
	return out


static func ellipse(center: Vector2, radius: Vector2, count: int = 12) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in count:
		out.append(center + Vector2(sin(TAU * i / count) * radius.x, cos(TAU * i / count) * radius.y))
	return out
