class_name Sculpt
extends RefCounted
## Builds one smooth mesh out of lofts, hair locks, plates and painted decals. Colour, finish,
## outline width and bone weights are stored per vertex, so a whole fighter is a single surface.

const CLOTH := 0.0
const SKIN := 0.25
const HAIR := 0.5
const METAL := 1.0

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

var _skinned: bool = false
var _bone_a: int = 0
var _bone_b: int = 0
var _blend_from: float = 0.0
var _blend_to: float = 1.0
var _skirt_bones: PackedInt32Array = PackedInt32Array()

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _tangents := PackedFloat32Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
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
	return self


## Bend between two bones: `a` at height `from`, `b` at height `to`.
func bend(a: int, b: int, from: float, to: float) -> Sculpt:
	_bone_a = a
	_bone_b = b
	_blend_from = from
	_blend_to = to
	_skirt_bones = PackedInt32Array()
	return self


## Hang from bone `a` at height `from`, swinging with four bones (front, right, back, left) at `to`.
func drape(a: int, four: PackedInt32Array, from: float, to: float) -> Sculpt:
	_bone_a = a
	_blend_from = from
	_blend_to = to
	_skirt_bones = four
	return self


func move(at: Vector3, degrees: Vector3 = Vector3.ZERO, scaled: Vector3 = Vector3.ONE) -> Sculpt:
	var turn := Basis.from_euler(degrees * PI / 180.0)
	place = Transform3D(turn * Basis.from_scale(scaled), at)
	return self


func home() -> Sculpt:
	place = Transform3D.IDENTITY
	return self


# --- Shapes ------------------------------------------------------------------

## Rings stacked along Y. Each ring is [y, half width, half depth, z offset (optional)].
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
	for r in rings.size():
		var ring: Array = rings[r]
		var shift: float = ring[3] if ring.size() > 3 else 0.0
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
			row.append(Vector3(sx * ring[1] * swell, ring[0], shift - cz * ring[2] * swell))
		grid.append(row)
	surface(grid, true, capped, capped)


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
			for k in range(1, 4):
				var a: float = here[k] if here.size() > k else 0.0
				var b: float = next[k] if next.size() > k else 0.0
				var from: float = before[k] if before.size() > k else 0.0
				var to: float = after[k] if after.size() > k else 0.0
				ring.append(clampf(cubic_interpolate(a, b, from, to, t), minf(a, b), maxf(a, b)))
			out.append(ring)
	out.append(guide[last])
	return out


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


## One pointed lock of hair through `points`, lying flat against direction `out`.
func lock(points: Array, width: float, thickness: float = 0.45, out: Vector3 = Vector3.FORWARD, blunt: float = 0.0) -> void:
	var path := smooth_path(points, 7)
	var grid: Array[PackedVector3Array] = []
	var last := path.size() - 1
	for i in path.size():
		var t := float(i) / last
		var along := (path[mini(last, i + 1)] - path[maxi(0, i - 1)]).normalized()
		var side := along.cross(out)
		if side.length_squared() < 0.001:
			side = along.cross(Vector3.RIGHT)
		side = side.normalized()
		var top := side.cross(along).normalized()
		# Swells a little below the root, then tapers to a point.
		var swell := width * (0.62 + 0.38 * sin(minf(t * 2.2, 1.0) * PI * 0.5)) * pow(1.0 - t * (1.0 - blunt), 0.72)
		var row := PackedVector3Array()
		for s in 6:
			var angle := TAU * s / 6.0
			row.append(path[i] + side * sin(angle) * swell + top * cos(angle) * swell * thickness)
		grid.append(row)
	surface(grid, true, true, blunt > 0.0)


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
	for r in rows:
		var above := grid[mini(rows - 1, r + 1)]
		var below := grid[maxi(0, r - 1)]
		var row := grid[r]
		var middle := Vector3.ZERO
		if wrap:
			for point in row:
				middle += point
			middle /= columns
		for c in columns:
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
				facing += (grid[r][c] - middle).dot(normals[r * columns + c])
		inside_out = facing < 0.0
	if inside_out:
		for i in normals.size():
			normals[i] = -normals[i]
	var triangles := PackedInt32Array()
	var spans := columns if wrap else columns - 1
	for r in rows - 1:
		for c in spans:
			var a := r * columns + c
			var b := r * columns + (c + 1) % columns
			if inside_out:
				triangles.append_array([a, a + columns, b, b, a + columns, b + columns])
			else:
				triangles.append_array([a, b, a + columns, b, b + columns, a + columns])
	_add(points, normals, normals, triangles, shades)
	if cap_start:
		_cap(grid[0], grid[mini(1, rows - 1)], not inside_out, 0.0)
	if cap_end:
		_cap(grid[rows - 1], grid[maxi(0, rows - 2)], inside_out, 1.0)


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

func _add(points: PackedVector3Array, normals: PackedVector3Array, outward: PackedVector3Array, triangles: PackedInt32Array, shades: PackedFloat32Array) -> void:
	var first := _vertices.size()
	var placed := place * points
	var turn := place.basis.inverse().transposed()
	_vertices.append_array(placed)
	var a := color
	var b := end_color
	a.a = clampf(outline, 0.0, 1.0)
	b.a = a.a
	var plain := shades.is_empty() or color == end_color
	var uv := Vector2(finish, glow)
	for i in placed.size():
		_normals.append((turn * normals[i]).normalized())
		var o := (turn * outward[i]).normalized()
		_tangents.append(o.x)
		_tangents.append(o.y)
		_tangents.append(o.z)
		_tangents.append(1.0)
		_colors.append(a if plain else a.lerp(b, shades[i]))
		_uvs.append(uv)
	for index in triangles:
		_indices.append(first + index)
	if _skinned:
		_weigh(placed)


func _weigh(placed: PackedVector3Array) -> void:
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
	arrays[Mesh.ARRAY_INDEX] = _indices
	if _skinned:
		arrays[Mesh.ARRAY_BONES] = _bones
		arrays[Mesh.ARRAY_WEIGHTS] = _weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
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
