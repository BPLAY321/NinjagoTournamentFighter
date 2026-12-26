class_name FxPool
extends MultiMeshInstance3D
## A fixed number of copies of one effect, drawn in a single call. Starting an effect overwrites
## the oldest copy, and its shader plays it from the birth time, so nothing is ever created,
## moved or freed while the fight is running.

var _next: int = 0
var _count: int = 0
var _paint: ShaderMaterial


static func make(parent: Node3D, mesh: Mesh, shader: Shader, count: int) -> FxPool:
	var pool := FxPool.new()
	pool._count = count
	pool._paint = ShaderMaterial.new()
	pool._paint.shader = shader
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.use_custom_data = true
	copies.mesh = mesh
	copies.instance_count = count
	for i in count:
		copies.set_instance_transform(i, Transform3D.IDENTITY)
		copies.set_instance_custom_data(i, Color(-1000.0, 0.1, 0.0, 0.0))
	pool.multimesh = copies
	pool.material_override = pool._paint
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.custom_aabb = AABB(Vector3(-60, -4, -60), Vector3(120, 30, 120))
	parent.add_child(pool)
	return pool


## The shaders follow this clock, not the engine's: it stands still while a menu is open.
func set_clock(now: float) -> void:
	_paint.set_shader_parameter(&"now", now)


func emit(where: Transform3D, color: Color, birth: float, seconds: float, extra: float = 0.0) -> void:
	multimesh.set_instance_transform(_next, where)
	multimesh.set_instance_color(_next, color)
	multimesh.set_instance_custom_data(_next, Color(birth, seconds, randf(), extra))
	_next = (_next + 1) % _count
