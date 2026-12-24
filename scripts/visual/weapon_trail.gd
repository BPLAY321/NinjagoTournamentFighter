class_name WeaponTrail
extends MeshInstance3D
## A glowing ribbon left by the edge of a weapon. The rig feeds it two points every frame and
## a curve through them keeps even a full turn in five frames round.

const LIFE := 0.20
const MOST := 16
const STEPS := 4

var _ribbon := ImmediateMesh.new()
## Newest first: [grip side, tip side, age].
var _points: Array[Array] = []


func setup(color: Color) -> void:
	mesh = _ribbon
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 4.0
	var tone := ShaderMaterial.new()
	tone.shader = preload("res://shaders/weapon_trail.gdshader")
	tone.set_shader_parameter("tint", Color(color.lightened(0.1), 0.95))
	var deep := color.darkened(0.35)
	deep.h = fposmod(deep.h - 0.05, 1.0)
	deep.s = minf(1.0, deep.s * 1.25)
	tone.set_shader_parameter("deep", deep)
	material_override = tone


func feed(base: Vector3, tip: Vector3) -> void:
	_points.push_front([base, tip, 0.0])
	if _points.size() > MOST:
		_points.resize(MOST)


func advance(delta: float) -> void:
	for point in _points:
		point[2] += delta
	while not _points.is_empty() and _points.back()[2] > LIFE:
		_points.pop_back()
	_ribbon.clear_surfaces()
	var last := _points.size() - 1
	visible = last > 0
	if not visible:
		return
	global_transform = Transform3D.IDENTITY
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in last:
		var here := _points[i]
		var next := _points[i + 1]
		var before := _points[maxi(0, i - 1)]
		var after := _points[mini(last, i + 2)]
		for step in STEPS + (1 if i == last - 1 else 0):
			var t := float(step) / STEPS
			var age := clampf(lerpf(here[2], next[2], t) / LIFE, 0.0, 1.0)
			_ribbon.surface_set_uv(Vector2(age, 0.0))
			_ribbon.surface_add_vertex((here[0] as Vector3).cubic_interpolate(next[0], before[0], after[0], t))
			_ribbon.surface_set_uv(Vector2(age, 1.0))
			_ribbon.surface_add_vertex((here[1] as Vector3).cubic_interpolate(next[1], before[1], after[1], t))
	_ribbon.surface_end()
