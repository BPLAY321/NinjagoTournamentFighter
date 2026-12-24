class_name Ruins
extends RefCounted
## The building kit of the old arena: sky, light, flagstones, black glass pillars, floating
## monoliths, embers and wind. Used by the arena and by the stage behind the menus.

static var _cache: Dictionary = {}


static func clear() -> void:
	_cache.clear()


# --- Light -------------------------------------------------------------------

## Night sky, filmic (ACES) tone, a soft glow and fog that swallows the distance.
static func environment(top: Color, horizon: Color, glow: Color, fog_from: float = 26.0, fog_to: float = 90.0) -> Environment:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res://shaders/ruin_sky.gdshader")
	sky_material.set_shader_parameter("top", top)
	sky_material.set_shader_parameter("horizon", horizon)
	sky_material.set_shader_parameter("glow_color", glow.lerp(Color("ffe6c8"), 0.4))
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var settings := Environment.new()
	settings.background_mode = Environment.BG_SKY
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = horizon.lerp(Color("9aa4d8"), 0.45)
	settings.ambient_light_energy = 0.55
	settings.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	settings.tonemap_mode = Environment.TONE_MAPPER_ACES
	settings.tonemap_exposure = 1.12
	settings.tonemap_white = 6.0
	settings.fog_enabled = true
	settings.fog_mode = Environment.FOG_MODE_DEPTH
	settings.fog_light_color = horizon.lerp(glow, 0.10)
	settings.fog_density = 0.92
	settings.fog_depth_begin = fog_from
	settings.fog_depth_end = fog_to
	settings.fog_depth_curve = 0.85
	settings.fog_sky_affect = 0.0
	settings.glow_enabled = Game.is_high_quality()
	settings.glow_intensity = 0.55
	settings.glow_bloom = 0.03
	settings.glow_hdr_threshold = 1.0
	settings.glow_hdr_scale = 1.6
	settings.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	settings.set_glow_level(1, 0.6)
	settings.set_glow_level(2, 0.8)
	settings.set_glow_level(4, 0.6)
	return settings


# --- Stone -------------------------------------------------------------------

static func floor_material(stone: Color, light: Color, radius: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/ruin_floor.gdshader")
	paint.set_shader_parameter("stone", stone)
	paint.set_shader_parameter("light_color", light)
	paint.set_shader_parameter("radius", radius)
	# Pale inlays would burn out under the glow, so they shine less.
	paint.set_shader_parameter("energy", lerpf(1.0, 0.55, clampf((light.get_luminance() - 0.45) / 0.4, 0.0, 1.0)))
	paint.set_shader_parameter("shine", 1.0 if Game.is_high_quality() else 0.5)
	return paint


## Flat disc, facing up.
static func disc(radius: float, sides: int) -> ArrayMesh:
	var key := "disc:%.2f:%d" % [radius, sides]
	if not _cache.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_normal(Vector3.UP)
		for i in sides:
			var a := TAU * i / sides
			var b := TAU * (i + 1) / sides
			for point: Vector3 in [Vector3.ZERO, Vector3(sin(b), 0, cos(b)) * radius, Vector3(sin(a), 0, cos(a)) * radius]:
				tool.set_normal(Vector3.UP)
				tool.add_vertex(point)
		_cache[key] = tool.commit()
	return _cache[key]


static func stone_material(vein: Color, rim: Color, floating: bool = false) -> ShaderMaterial:
	var key := "stone:%s:%s:%s" % [vein.to_html(), rim.to_html(), floating]
	if not _cache.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/ruin_stone.gdshader")
		paint.set_shader_parameter("vein_color", vein)
		paint.set_shader_parameter("rim_color", rim)
		paint.set_shader_parameter("drift", 1.0 if floating else 0.0)
		paint.set_shader_parameter("runes", 1.0 if floating else 0.0)
		paint.set_shader_parameter("vein_energy", 1.9 if floating else 1.5)
		_cache[key] = paint
	return _cache[key]


## A broken column of black glass: flat facets, a snapped top and chips out of the edges.
static func pillar(seed_number: int, height: float, wide: float, sides: int = 7) -> ArrayMesh:
	var key := "pillar:%d:%.1f:%.2f" % [seed_number, height, wide]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number * 104729
	var levels := 6
	var rings: Array[PackedVector3Array] = []
	for level in levels + 1:
		var t := float(level) / levels
		var ring := PackedVector3Array()
		var lean := Vector3(sin(t * 2.0 + seed_number), 0, cos(t * 1.6 + seed_number)) * 0.10 * wide
		for side in sides:
			var angle := TAU * side / sides + 0.2 * sin(seed_number + side)
			var reach := wide * lerpf(1.12, 0.80, t) * rng.randf_range(0.86, 1.10)
			var y := t * height
			if level == levels:
				# Snapped off at a slant.
				y += sin(angle + seed_number) * wide * 0.8 + rng.randf_range(-0.25, 0.25) * wide
				reach *= 0.85
			elif level > 0:
				y += rng.randf_range(-0.12, 0.12) * height / levels
			ring.append(lean + Vector3(sin(angle) * reach, y, cos(angle) * reach))
		rings.append(ring)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for level in levels:
		for side in sides:
			var next := (side + 1) % sides
			_facet(tool, rings[level][side], rings[level + 1][side], rings[level][next])
			_facet(tool, rings[level][next], rings[level + 1][side], rings[level + 1][next])
	var top := Vector3.ZERO
	for point in rings[levels]:
		top += point / sides
	top.y -= wide * 0.25
	for side in sides:
		_facet(tool, rings[levels][side], top, rings[levels][(side + 1) % sides])
	_cache[key] = tool.commit()
	return _cache[key]


## A tall slab pointed at both ends, carved with runes.
static func monolith(seed_number: int, height: float, wide: float) -> ArrayMesh:
	var key := "monolith:%d:%.1f:%.2f" % [seed_number, height, wide]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number * 7907
	var outline: Array[Array] = [[-0.62, 0.0, 0.0], [-0.42, 0.62, 0.30], [-0.10, 1.0, 0.42], [0.30, 0.94, 0.40], [0.46, 0.60, 0.26], [0.56, 0.0, 0.0]]
	var rings: Array[PackedVector3Array] = []
	for level: Array in outline:
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(0, -1.35), Vector2(1, -1), Vector2(1, 1), Vector2(0, 1.35), Vector2(-1, 1)]:
			ring.append(Vector3(corner.x * level[1] * wide * rng.randf_range(0.92, 1.06), level[0] * height + rng.randf_range(-0.03, 0.03) * height, corner.y * level[2] * wide))
		rings.append(ring)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for level in rings.size() - 1:
		for side in 6:
			var next := (side + 1) % 6
			_facet(tool, rings[level][side], rings[level][next], rings[level + 1][side])
			_facet(tool, rings[level][next], rings[level + 1][next], rings[level + 1][side])
	_cache[key] = tool.commit()
	return _cache[key]


## One flat triangle; its normal is turned to point away from the axis of the piece.
static func _facet(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.0000001:
		return
	normal = normal.normalized()
	var middle := (a + b + c) / 3.0
	var out := Vector3(middle.x, 0.0, middle.z)
	var flip := normal.dot(out) < 0.0 if absf(normal.y) < 0.92 else normal.y < 0.0 and middle.y > 0.0
	var points := [a, c, b] if flip else [a, b, c]
	for point: Vector3 in points:
		tool.set_normal(-normal if flip else normal)
		tool.add_vertex(point)


static func place(parent: Node3D, mesh: Mesh, material: Material, at: Vector3, degrees: Vector3 = Vector3.ZERO, shadow: bool = false) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.position = at
	piece.rotation_degrees = degrees
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


# --- Air ---------------------------------------------------------------------

## Embers that rise and wander over an area.
static func embers(parent: Node3D, color: Color, size: Vector3, amount: int, at: Vector3 = Vector3.ZERO) -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = size * 0.5
	process.direction = Vector3(0.35, 1, 0)
	process.spread = 30.0
	process.initial_velocity_min = 0.25
	process.initial_velocity_max = 0.9
	process.gravity = Vector3(0.10, 0.12, 0)
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.7
	process.turbulence_noise_scale = 3.0
	process.turbulence_influence_min = 0.04
	process.turbulence_influence_max = 0.12
	process.scale_min = 0.35
	process.scale_max = 1.2
	process.scale_curve = _swell()
	var dot := QuadMesh.new()
	dot.size = Vector2(0.075, 0.075)
	dot.material = _glow_dot(color)
	return _air(parent, process, dot, amount, 6.0, at)


## Long pale streaks carried by the wind.
static func wind(parent: Node3D, color: Color, size: Vector3, amount: int, at: Vector3 = Vector3.ZERO) -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = size * 0.5
	process.direction = Vector3(1, 0.06, 0.12)
	process.spread = 4.0
	process.initial_velocity_min = 3.5
	process.initial_velocity_max = 6.5
	process.gravity = Vector3.ZERO
	process.particle_flag_align_y = true
	process.scale_min = 0.4
	process.scale_max = 1.0
	process.scale_curve = _swell()
	var streak := BoxMesh.new()
	streak.size = Vector3(0.010, 1.5, 0.010)
	streak.material = MeshKit.make_light(Color(color, 0.16))
	return _air(parent, process, streak, amount, 1.7, at)


static func _air(parent: Node3D, process: ParticleProcessMaterial, mesh: Mesh, amount: int, life: float, at: Vector3) -> GPUParticles3D:
	var out := GPUParticles3D.new()
	out.amount = amount if Game.is_high_quality() else maxi(4, amount / 3)
	out.lifetime = life
	out.preprocess = life
	out.process_material = process
	out.draw_pass_1 = mesh
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.position = at
	var reach := process.emission_box_extents + Vector3.ONE * 8.0
	out.visibility_aabb = AABB(-reach, reach * 2.0)
	parent.add_child(out)
	return out


static func _swell() -> CurveTexture:
	if not _cache.has("swell"):
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 0.0))
		curve.add_point(Vector2(0.2, 1.0))
		curve.add_point(Vector2(0.7, 0.85))
		curve.add_point(Vector2(1.0, 0.0))
		var texture := CurveTexture.new()
		texture.curve = curve
		_cache["swell"] = texture
	return _cache["swell"]


static func _glow_dot(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.albedo_texture = MeshKit.soft_dot()
	paint.albedo_color = Color(color.r * 2.2, color.g * 2.2, color.b * 2.2, 1.0)
	return paint
