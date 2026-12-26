class_name MeshKit
extends RefCounted
## Shared procedural meshes and materials. Everything is cached, so forty lanterns
## with the same shape and colour cost one mesh and one material.

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}
## CPU copies of the faceted meshes, so merging never has to read back from the GPU.
static var _arrays: Dictionary = {}


static func clear() -> void:
	_meshes.clear()
	_materials.clear()
	_arrays.clear()


# --- Meshes ------------------------------------------------------------------

static func box(size: Vector3) -> Mesh:
	var key := "b%.3f,%.3f,%.3f" % [size.x, size.y, size.z]
	if not _meshes.has(key):
		var mesh := BoxMesh.new()
		mesh.size = size
		_meshes[key] = mesh
	return _meshes[key]


static func ball(radius: float, squash: float = 1.0) -> Mesh:
	var key := "s%.3f,%.3f" % [radius, squash]
	if not _meshes.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0 * squash
		mesh.radial_segments = 12
		mesh.rings = 6
		_meshes[key] = mesh
	return _meshes[key]


static func ring(radius: float, thickness: float, sides: int = 24) -> Mesh:
	var key := "t%.3f,%.3f,%d" % [radius, thickness, sides]
	if not _meshes.has(key):
		var mesh := TorusMesh.new()
		mesh.outer_radius = radius
		mesh.inner_radius = maxf(0.001, radius - thickness)
		mesh.rings = sides
		mesh.ring_segments = 6
		_meshes[key] = mesh
	return _meshes[key]


## A tapered column. Up to eight sides it gets hard, faceted edges; above that it is smooth.
static func prism(top: float, bottom: float, height: float, sides: int) -> Mesh:
	var key := "p%.3f,%.3f,%.3f,%d" % [top, bottom, height, sides]
	if not _meshes.has(key):
		_meshes[key] = _smooth_prism(top, bottom, height, sides) if sides > 8 else _faceted_prism(top, bottom, height, sides)
	return _meshes[key]


static func _smooth_prism(top: float, bottom: float, height: float, sides: int) -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh


static func _faceted_prism(top: float, bottom: float, height: float, sides: int) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := height * 0.5
	# Turned by half a side so that a flat face, not an edge, points forward.
	for i in sides:
		var a := TAU * (i + 0.5) / sides
		var b := TAU * (i + 1.5) / sides
		var da := Vector3(sin(a), 0.0, cos(a))
		var db := Vector3(sin(b), 0.0, cos(b))
		var up := Vector3.UP * half
		_quad(tool, da * bottom - up, db * bottom - up, db * top + up, da * top + up)
		if top > 0.001:
			_triangle(tool, up, da * top + up, db * top + up)
		if bottom > 0.001:
			_triangle(tool, -up, db * bottom - up, da * bottom - up)
	var arrays := tool.commit_to_arrays()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_arrays[mesh] = arrays
	return mesh


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangle(tool, a, b, c)
	_triangle(tool, a, c, d)


## Corners are given counter-clockwise seen from outside; Godot wants them clockwise.
static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 0.0000001:
		return
	normal = normal.normalized()
	for point: Vector3 in [a, c, b]:
		tool.set_normal(normal)
		tool.add_vertex(point)


## A flat crescent lying on the ground plane, used for weapon swooshes.
static func crescent(inner: float, outer: float, degrees: float) -> Mesh:
	var key := "c%.3f,%.3f,%.1f" % [inner, outer, degrees]
	if not _meshes.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps := 18
		var arc := deg_to_rad(degrees)
		for i in steps:
			var t0 := float(i) / steps
			var t1 := float(i + 1) / steps
			var points: Array[Vector3] = []
			var alphas: Array[float] = []
			for t: float in [t0, t1]:
				var angle := (t - 0.5) * arc
				var direction := Vector3(sin(angle), 0.0, -cos(angle))
				var bite := inner + (outer - inner) * (1.0 - sin(t * PI)) * 0.8
				points.append(direction * bite)
				points.append(direction * outer)
				alphas.append(0.0)
				alphas.append(t * t)
			for index: int in [0, 1, 3, 0, 3, 2]:
				tool.set_color(Color(1, 1, 1, alphas[index]))
				tool.set_normal(Vector3.UP)
				tool.add_vertex(points[index])
		_meshes[key] = tool.commit()
	return _meshes[key]


# --- Materials ---------------------------------------------------------------

## Glossy lacquer: the default finish for robes, wood and props.
static func lacquer(color: Color, metallic: float = 0.0, roughness: float = 0.32) -> StandardMaterial3D:
	var key := "l%s,%.2f,%.2f" % [color.to_html(), metallic, roughness]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.metallic = metallic
		material.metallic_specular = 0.6
		material.roughness = roughness
		material.rim_enabled = true
		material.rim = 0.35
		material.rim_tint = 0.6
		_materials[key] = material
	return _materials[key]


## Lit paper: soft body colour with light coming through it.
static func paper(color: Color, glow: Color, energy: float = 1.1) -> StandardMaterial3D:
	var key := "g%s,%s,%.2f" % [color.to_html(), glow.to_html(), energy]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.8
		material.emission_enabled = true
		material.emission = glow
		material.emission_energy_multiplier = energy
		_materials[key] = material
	return _materials[key]


## Pure light: unshaded and additive, for flames, beams and swooshes.
static func light(color: Color, two_sided: bool = true) -> StandardMaterial3D:
	var key := "a%s,%s" % [color.to_html(), two_sided]
	if not _materials.has(key):
		_materials[key] = make_light(color, two_sided)
	return _materials[key]


## Same as light() but never shared, for effects that fade themselves out.
static func make_light(color: Color, two_sided: bool = true) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	material.disable_receive_shadows = true
	if two_sided:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Soft round halo that always faces the camera. Fakes bloom on low quality.
static func halo(parent: Node3D, color: Color, size: float, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_key := "h%.2f" % size
	if not _meshes.has(mesh_key):
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * size
		_meshes[mesh_key] = quad
	var key := "h%s" % color.to_html()
	if not _materials.has(key):
		var material := make_light(color)
		material.albedo_texture = soft_dot()
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.no_depth_test = false
		_materials[key] = material
	var instance := add(parent, _meshes[mesh_key], _materials[key], at)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func soft_dot() -> Texture2D:
	if not _materials.has("dot"):
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.35, Color(1, 1, 1, 0.42))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(0.5, 0.0)
		texture.width = 64
		texture.height = 64
		_materials["dot"] = texture
	return _materials["dot"]


# --- Assembly ----------------------------------------------------------------

static func add(
	parent: Node3D, mesh: Mesh, material: Material,
	at: Vector3 = Vector3.ZERO, degrees: Vector3 = Vector3.ZERO, scaled: Vector3 = Vector3.ONE
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation_degrees = degrees
	instance.scale = scaled
	parent.add_child(instance)
	return instance


static func pivot(parent: Node3D, node_name: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	parent.add_child(node)
	return node


## Runs `builder` on a scratch node, merges everything it made into one mesh (one surface
## per material), caches that under `key`, and adds an instance of it to `parent`.
static func baked(parent: Node3D, key: String, builder: Callable) -> MeshInstance3D:
	if not _meshes.has(key):
		var scratch := Node3D.new()
		builder.call(scratch)
		_meshes[key] = _merge(scratch)
		scratch.free()
	var instance := MeshInstance3D.new()
	instance.mesh = _meshes[key]
	parent.add_child(instance)
	return instance


static func _merge(root: Node3D) -> ArrayMesh:
	var groups: Dictionary = {}
	_collect(root, Transform3D.IDENTITY, groups)
	var merged := ArrayMesh.new()
	for material: Material in groups:
		var group: Dictionary = groups[material]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = group["vertices"]
		arrays[Mesh.ARRAY_NORMAL] = group["normals"]
		arrays[Mesh.ARRAY_INDEX] = group["indices"]
		merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		merged.surface_set_material(merged.get_surface_count() - 1, material)
	return merged


static func _collect(node: Node, transform: Transform3D, groups: Dictionary) -> void:
	for child in node.get_children():
		var spatial := child as Node3D
		if spatial == null:
			continue
		var local := transform * spatial.transform
		var instance := spatial as MeshInstance3D
		if instance != null:
			_append(instance, local, groups)
		_collect(child, local, groups)


static func _append(instance: MeshInstance3D, transform: Transform3D, groups: Dictionary) -> void:
	var arrays: Array
	if instance.mesh is PrimitiveMesh:
		arrays = (instance.mesh as PrimitiveMesh).get_mesh_arrays()
	else:
		arrays = _arrays[instance.mesh]
	var material := instance.material_override
	if not groups.has(material):
		groups[material] = {
			"vertices": PackedVector3Array(), "normals": PackedVector3Array(), "indices": PackedInt32Array(),
		}
	var group: Dictionary = groups[material]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var offset: int = group["vertices"].size()
	group["vertices"].append_array(transform * vertices)
	group["normals"].append_array(Transform3D(transform.basis.inverse().transposed(), Vector3.ZERO) * normals)
	var indices := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] == null or (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		indices.resize(vertices.size())
		for i in vertices.size():
			indices[i] = i + offset
	else:
		indices = arrays[Mesh.ARRAY_INDEX]
		for i in indices.size():
			indices[i] += offset
	group["indices"].append_array(indices)
