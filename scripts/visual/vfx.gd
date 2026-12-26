class_name Vfx
extends RefCounted
## One-shot elemental effects. GPUParticles3D for sparks and shards, tweened meshes for shockwaves.

static var _processes: Dictionary = {}
static var _sparks: Dictionary = {}


static func clear() -> void:
	_processes.clear()
	_sparks.clear()


## Sparks in the element's colours. Each element drifts, falls or scatters its own way.
static func burst(parent: Node3D, at: Vector3, element: int, amount: int = 18, power: float = 1.0) -> void:
	_emit(parent, at, _process_for(element, power), _spark_mesh(element), amount, 0.7)


## Solid chunks of a broken prop or a fallen lantern.
static func shards(parent: Node3D, at: Vector3, color: Color, amount: int = 14, size: float = 0.16) -> void:
	var key := "shards"
	if not _processes.has(key):
		var process := ParticleProcessMaterial.new()
		process.direction = Vector3.UP
		process.spread = 70.0
		process.initial_velocity_min = 3.0
		process.initial_velocity_max = 7.5
		process.gravity = Vector3(0, -18, 0)
		process.angle_min = -180.0
		process.angle_max = 180.0
		process.angular_velocity_min = -420.0
		process.angular_velocity_max = 420.0
		process.scale_min = 0.5
		process.scale_max = 1.3
		process.scale_curve = _fade_curve()
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		process.emission_sphere_radius = 0.35
		_processes[key] = process
	var mesh_key := "shard%s%.2f" % [color.to_html(), size]
	if not _sparks.has(mesh_key):
		var mesh := BoxMesh.new()
		mesh.size = Vector3(size, size * 0.6, size * 0.8)
		mesh.material = MeshKit.lacquer(color)
		_sparks[mesh_key] = mesh
	_emit(parent, at, _processes[key], _sparks[mesh_key], amount, 0.85)


## A looping trickle of sparks that follows `host`. The caller frees it.
static func aura(host: Node3D, element: int, amount: int = 24) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = _scaled(amount)
	particles.lifetime = 0.8
	particles.process_material = _process_for(element, 0.55)
	particles.draw_pass_1 = _spark_mesh(element)
	particles.position = Vector3.UP * 0.7
	host.add_child(particles)
	return particles


## Sparks shed by the striking end of a weapon. The rig switches `emitting` during a swing.
static func weapon_sparks(host: Node3D, element: int, at: Vector3) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = _scaled(16)
	particles.lifetime = 0.42
	particles.process_material = _process_for(element, 0.28)
	particles.draw_pass_1 = _spark_mesh(element)
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.emitting = false
	particles.position = at
	host.add_child(particles)
	return particles


## Where a blow connects: a star of light, sparks thrown along the blow and, for finishers,
## a second heavier spray. `along` is the direction the blow travels.
static func impact(parent: Node3D, at: Vector3, element: int, along: Vector3, heavy: bool) -> void:
	var color := ElementLibrary.color(element)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/impact.gdshader")
	material.set_shader_parameter("tint", Color(color.lightened(0.15), 1.0))
	material.set_shader_parameter("tilt", randf_range(-0.6, 0.6))
	var star := MeshInstance3D.new()
	star.mesh = _quad()
	star.material_override = material
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star.extra_cull_margin = 3.0
	parent.add_child(star)
	star.global_position = at
	star.scale = Vector3.ONE * ((3.4 if heavy else 1.9) * randf_range(0.9, 1.1))
	var tween := star.create_tween()
	tween.tween_method(func(t: float) -> void: material.set_shader_parameter("progress", t), 0.0, 1.0, 0.26 if heavy else 0.17)
	tween.tween_callback(star.queue_free)
	_spray(parent, at, element, along, 26 if heavy else 12, 1.5 if heavy else 1.0)
	if heavy:
		burst(parent, at, element, 12, 1.1)


## Thin streaks of light flying out in a cone.
static func _spray(parent: Node3D, at: Vector3, element: int, along: Vector3, amount: int, power: float) -> void:
	var key := "spray%d" % element
	if not _processes.has(key):
		var process := ParticleProcessMaterial.new()
		process.direction = Vector3(0, 0.25, -1)
		process.spread = 38.0
		process.initial_velocity_min = 5.0
		process.initial_velocity_max = 13.0
		process.gravity = Vector3(0, -12, 0)
		process.damping_min = 6.0
		process.damping_max = 12.0
		process.particle_flag_align_y = true
		process.scale_min = 0.5
		process.scale_max = 1.25
		process.scale_curve = _fade_curve()
		_processes[key] = process
		var streak := BoxMesh.new()
		streak.size = Vector3(0.028, 0.42, 0.028)
		streak.material = MeshKit.make_light(Color(ElementLibrary.accent(element).lightened(0.25), 1.0))
		_sparks[key] = streak
	var particles := _emit(parent, at, _processes[key], _sparks[key], amount, 0.38)
	particles.speed_scale = power
	var flat := Vector3(along.x, 0.0, along.z)
	if flat.length_squared() > 0.001:
		particles.global_basis = Basis.looking_at(flat.normalized(), Vector3.UP)


## Unit cylinder that the thrust shader pinches into a spindle.
static func spindle() -> Mesh:
	if not _sparks.has("spindle"):
		var tube := CylinderMesh.new()
		tube.top_radius = 1.0
		tube.bottom_radius = 1.0
		tube.height = 1.0
		tube.radial_segments = 16
		tube.rings = 8
		tube.cap_top = false
		tube.cap_bottom = false
		_sparks["spindle"] = tube
	return _sparks["spindle"]


static func _quad() -> Mesh:
	if not _sparks.has("quad"):
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		_sparks["quad"] = quad
	return _sparks["quad"]


## A radial blast across the floor, for slams and finishers.
static func shockwave(parent: Node3D, at: Vector3, color: Color, radius: float, seconds: float = 0.55) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/shockwave.gdshader")
	material.set_shader_parameter("tint", Color(color.lightened(0.1), 1.0))
	material.set_shader_parameter("seed", randf() * 10.0)
	var wave := MeshInstance3D.new()
	wave.mesh = _quad()
	wave.material_override = material
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(wave)
	wave.global_transform = Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)).scaled(Vector3.ONE * radius * 2.15), at + Vector3.UP * 0.09)
	var tween := wave.create_tween()
	tween.tween_method(func(t: float) -> void: material.set_shader_parameter("progress", t), 0.0, 1.0, seconds).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_callback(wave.queue_free)
	ring(parent, at, color, radius, seconds * 0.8)


## Expanding ring on the floor.
static func ring(parent: Node3D, at: Vector3, color: Color, radius: float, seconds: float = 0.4) -> void:
	var material := MeshKit.make_light(Color(color, 0.7))
	var instance := MeshKit.add(parent, MeshKit.ring(1.0, 0.16, 32), material, Vector3.ZERO, Vector3.ZERO, Vector3(0.1, 0.5, 0.1))
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.global_position = at + Vector3.UP * 0.12
	var tween := instance.create_tween().set_parallel()
	tween.tween_property(instance, "scale", Vector3(radius, 1.4, radius), seconds).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(instance.queue_free)


## Pillar of light, for spawns, landings and strikes from above.
static func pillar(parent: Node3D, at: Vector3, color: Color, radius: float = 0.6, seconds: float = 0.45) -> void:
	var material := MeshKit.make_light(Color(color, 0.5))
	# Thin out close to the camera, or a spawn at the near edge would cover the screen.
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = 6.0
	material.distance_fade_max_distance = 13.0
	var instance := MeshKit.add(parent, MeshKit.prism(radius * 0.7, radius, 5.0, 12), material)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.global_position = at + Vector3.UP * 2.4
	var tween := instance.create_tween().set_parallel()
	tween.tween_property(instance, "scale", Vector3(0.05, 1.0, 0.05), seconds).set_ease(Tween.EASE_IN)
	tween.tween_property(material, "albedo_color:a", 0.0, seconds)
	tween.chain().tween_callback(instance.queue_free)


## Jagged line of light between two points.
static func arc(parent: Node3D, from: Vector3, to: Vector3, color: Color) -> void:
	var material := MeshKit.make_light(Color(color, 1.0))
	var root := Node3D.new()
	parent.add_child(root)
	var steps := 5
	var previous := from
	for i in range(1, steps + 1):
		var next := from.lerp(to, float(i) / steps)
		if i < steps:
			next += Vector3(randf_range(-0.35, 0.35), randf_range(-0.3, 0.3), randf_range(-0.35, 0.35))
		var length := previous.distance_to(next)
		if length > 0.02:
			var piece := MeshKit.add(root, MeshKit.box(Vector3(0.07, 0.07, 1.0)), material)
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var up := Vector3.RIGHT if absf((next - previous).normalized().y) > 0.95 else Vector3.UP
			piece.look_at_from_position((previous + next) * 0.5, next, up)
			piece.scale = Vector3(1, 1, length)
		previous = next
	var tween := root.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.22)
	tween.tween_callback(root.queue_free)


static func number(parent: Node3D, at: Vector3, text: String, color: Color, big: bool = false) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = ThemeDB.get_project_theme().get_font(&"font", &"Button")
	label.font_size = 88 if big else 60
	label.outline_size = 18
	label.pixel_size = 0.007
	label.modulate = color
	label.outline_modulate = Color("1b1020")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	parent.add_child(label)
	label.global_position = at + Vector3(randf_range(-0.3, 0.3), 0.2, 0)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y + 1.1, 0.6).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.25).set_delay(0.35)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.25).set_delay(0.35)
	tween.chain().tween_callback(label.queue_free)


## Draws every effect once behind the intro card, so phones compile the
## shaders before the fight instead of stuttering on the first hit.
static func prewarm(parent: Node3D, at: Vector3, elements: Array[int]) -> void:
	for element in elements:
		burst(parent, at, element, 4, 0.3)
		ring(parent, at, ElementLibrary.color(element), 0.5)
		impact(parent, at, element, Vector3.FORWARD, false)
		shockwave(parent, at, ElementLibrary.color(element), 0.4)
	pillar(parent, at, Color(1, 1, 1, 0.2), 0.1)
	shards(parent, at, Color("6b4226"), 3)
	number(parent, at, "0", Color(1, 1, 1, 0.05))


static func _emit(parent: Node3D, at: Vector3, process: ParticleProcessMaterial, mesh: Mesh, amount: int, life: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = _scaled(amount)
	particles.lifetime = life
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(particles)
	particles.global_position = at
	particles.emitting = true
	var tween := particles.create_tween()
	tween.tween_interval(life + 0.2)
	tween.tween_callback(particles.queue_free)
	return particles


static func _scaled(amount: int) -> int:
	return maxi(3, amount if Game.is_high_quality() else amount / 2)


static func _process_for(element: int, power: float) -> ParticleProcessMaterial:
	var key := "%d,%.2f" % [element, power]
	if _processes.has(key):
		return _processes[key]
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.3
	process.direction = Vector3.UP
	process.spread = 180.0
	var slow := 2.5
	var fast := 7.0
	process.gravity = Vector3(0, -4, 0)
	process.damping_min = 2.0
	process.damping_max = 5.0
	match element:
		ElementLibrary.Element.FLAME, ElementLibrary.Element.LUMEN:
			process.gravity = Vector3(0, 7, 0)
		ElementLibrary.Element.STORM:
			slow = 7.0
			fast = 13.0
			process.damping_min = 14.0
			process.damping_max = 20.0
		ElementLibrary.Element.STONE, ElementLibrary.Element.BRASS, ElementLibrary.Element.GLASS:
			process.gravity = Vector3(0, -20, 0)
			process.spread = 75.0
		ElementLibrary.Element.FROST:
			process.gravity = Vector3(0, -1.5, 0)
		ElementLibrary.Element.TIDE, ElementLibrary.Element.INK:
			process.gravity = Vector3(0, -14, 0)
			process.spread = 85.0
			fast = 8.0
		ElementLibrary.Element.GALE, ElementLibrary.Element.ECHO:
			process.gravity = Vector3(0, 1.5, 0)
			process.tangential_accel_min = 18.0
			process.tangential_accel_max = 26.0
		ElementLibrary.Element.VOID:
			process.gravity = Vector3(0, 2, 0)
			process.radial_accel_min = -16.0
			process.radial_accel_max = -10.0
		_:
			process.gravity = Vector3(0, -2.5, 0)
	process.initial_velocity_min = slow * power
	process.initial_velocity_max = fast * power
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.angular_velocity_min = -200.0
	process.angular_velocity_max = 200.0
	process.scale_min = 0.5
	process.scale_max = 1.25
	process.scale_curve = _fade_curve()
	var gradient := Gradient.new()
	gradient.set_color(0, ElementLibrary.accent(element))
	gradient.set_color(1, Color(ElementLibrary.color(element), 0.0))
	gradient.add_point(0.4, ElementLibrary.color(element))
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	process.color_ramp = ramp
	_processes[key] = process
	return process


## Every element throws its own shape: embers, bolts, rubble, snowflakes, drops, leaves, cogs...
static func _spark_mesh(element: int) -> Mesh:
	var key := "spark%d" % element
	if not _sparks.has(key):
		var outline := _spark_outline(element)
		var mesh: Mesh
		if outline.is_empty():
			var quad := QuadMesh.new()
			quad.size = Vector2.ONE * 0.42
			var material := MeshKit.make_light(Color.WHITE)
			material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			material.billboard_keep_scale = true
			material.albedo_texture = MeshKit.soft_dot()
			quad.material = material
			mesh = quad
		else:
			mesh = _flat_shape(outline)
		_sparks[key] = mesh
	return _sparks[key]


## The rim of a spark as (angle in turns, radius) pairs. Empty means a soft round glow.
static func _spark_outline(element: int) -> PackedVector2Array:
	match element:
		ElementLibrary.Element.STORM:
			return _polar([0.0, 0.24, 0.17, 0.05, 0.25, 0.09, 0.5, 0.24, 0.67, 0.05, 0.75, 0.09])
		ElementLibrary.Element.STONE:
			return _polar([0.02, 0.13, 0.2, 0.10, 0.42, 0.14, 0.6, 0.11, 0.83, 0.13])
		ElementLibrary.Element.FROST:
			return _star(6, 0.18, 0.05)
		ElementLibrary.Element.TIDE, ElementLibrary.Element.INK:
			return _polar([0.0, 0.21, 0.14, 0.08, 0.3, 0.09, 0.5, 0.10, 0.7, 0.09, 0.86, 0.08])
		ElementLibrary.Element.THORN:
			return _polar([0.0, 0.21, 0.12, 0.10, 0.25, 0.08, 0.38, 0.09, 0.5, 0.17, 0.62, 0.09, 0.75, 0.08, 0.88, 0.10])
		ElementLibrary.Element.GLASS:
			return _polar([0.0, 0.22, 0.3, 0.07, 0.55, 0.13])
		ElementLibrary.Element.BRASS:
			return _star(8, 0.13, 0.085)
		ElementLibrary.Element.LUMEN:
			return _star(4, 0.24, 0.045)
	return PackedVector2Array()


static func _polar(pairs: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, pairs.size(), 2):
		points.append(Vector2.UP.rotated(float(pairs[i]) * TAU) * float(pairs[i + 1]))
	return points


static func _star(rays: int, outer: float, inner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in rays * 2:
		points.append(Vector2.UP.rotated(TAU * i / (rays * 2.0)) * (outer if i % 2 == 0 else inner))
	return points


static func _flat_shape(outline: PackedVector2Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		for point: Vector2 in [Vector2.ZERO, a, b]:
			tool.set_normal(Vector3.BACK)
			tool.set_uv(Vector2(0.5, 0.5))
			tool.add_vertex(Vector3(point.x, point.y, 0.0))
	var material := MeshKit.make_light(Color.WHITE)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	tool.set_material(material)
	return tool.commit()


static func _fade_curve() -> CurveTexture:
	if not _processes.has("curve"):
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 1.0))
		curve.add_point(Vector2(0.55, 0.8))
		curve.add_point(Vector2(1.0, 0.0))
		var texture := CurveTexture.new()
		texture.curve = curve
		_processes["curve"] = texture
	return _processes["curve"]
