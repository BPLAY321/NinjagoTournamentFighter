class_name WeaponTrail
extends MeshInstance3D
## A glowing ribbon left by the edge of a weapon. The rig feeds it two points every frame.

const LIFE := 0.16
const MOST := 18

var _ribbon := ImmediateMesh.new()
var _points: Array[Array] = []


func setup(color: Color) -> void:
	mesh = _ribbon
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 4.0
	var tone := ShaderMaterial.new()
	tone.shader = preload("res://shaders/weapon_trail.gdshader")
	tone.set_shader_parameter("tint", Color(color, 0.85))
	material_override = tone


func feed(base: Vector3, tip: Vector3) -> void:
	if not _points.is_empty():
		# Fill the gap between frames so fast swings stay round.
		var last: Array = _points[0]
		var from: Vector3 = last[1]
		if from.distance_to(tip) > 0.35:
			_points.push_front([(last[0] as Vector3).lerp(base, 0.5), from.lerp(tip, 0.5) + (from.lerp(tip, 0.5) - (last[0] as Vector3).lerp(base, 0.5)).normalized() * from.distance_to(tip) * 0.08, 0.0])
	_points.push_front([base, tip, 0.0])
	if _points.size() > MOST:
		_points.resize(MOST)


func advance(delta: float) -> void:
	for point in _points:
		point[2] += delta
	while not _points.is_empty() and _points.back()[2] > LIFE:
		_points.pop_back()
	_ribbon.clear_surfaces()
	visible = _points.size() > 1
	if not visible:
		return
	global_transform = Transform3D.IDENTITY
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for point in _points:
		var age: float = clampf(point[2] / LIFE, 0.0, 1.0)
		_ribbon.surface_set_uv(Vector2(age, 0.0))
		_ribbon.surface_add_vertex(point[0])
		_ribbon.surface_set_uv(Vector2(age, 1.0))
		_ribbon.surface_add_vertex(point[1])
	_ribbon.surface_end()
