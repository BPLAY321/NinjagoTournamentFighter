class_name SwarmGems
extends Node3D
## Shards of the Grimoire that the fallen leave behind: experience. They lie where they fell
## until the player comes near enough, then fly to them. A fixed pool; when it runs dry the
## newest shard takes the value on top of its own.

const MAX := 240
const GRAB := 0.7
const COLORS: Array[Color] = [Color("63d8ff"), Color("7dff9a"), Color("ffcf5a"), Color("ff7ad9")]

var arena: SwarmArena
## Everything still lying about.
var lying: int = 0

var _at: PackedVector3Array = PackedVector3Array()
var _value: PackedInt32Array = PackedInt32Array()
## Below 0: free. 0: lying. Above: how fast it flies to the player.
var _pull: PackedFloat32Array = PackedFloat32Array()
var _free: PackedInt32Array = PackedInt32Array()
var _picture: MultiMeshInstance3D
var _last: int = 0
var _all: bool = false


func setup(p_arena: SwarmArena) -> void:
	arena = p_arena
	_at.resize(MAX)
	_value.resize(MAX)
	_pull.resize(MAX)
	_pull.fill(-1.0)
	for i in MAX:
		_free.append(MAX - 1 - i)
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.mesh = _crystal()
	copies.instance_count = MAX
	copies.visible_instance_count = 0
	_picture = MultiMeshInstance3D.new()
	_picture.multimesh = copies
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/swarm/gleam.gdshader")
	paint.set_shader_parameter(&"spin", 2.4)
	paint.set_shader_parameter(&"bob", 0.07)
	_picture.material_override = paint
	_picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_picture.custom_aabb = AABB(Vector3(-60, -4, -60), Vector3(120, 12, 120))
	add_child(_picture)


static func _crystal() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := Vector3(sin(TAU * i / 5.0) * 0.15, 0.02, cos(TAU * i / 5.0) * 0.15)
		var b := Vector3(sin(TAU * (i + 1) / 5.0) * 0.15, 0.02, cos(TAU * (i + 1) / 5.0) * 0.15)
		for corner: Vector3 in [Vector3(0, 0.34, 0), b, a, Vector3(0, -0.22, 0), a, b]:
			tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()


func drop(at: Vector3, value: int) -> void:
	if _free.is_empty():
		_value[_last] += value
		return
	var i := _free[-1]
	_free.resize(_free.size() - 1)
	_at[i] = Vector3(at.x + randf_range(-0.3, 0.3), 0.42, at.z + randf_range(-0.3, 0.3))
	_value[i] = value
	_pull[i] = 0.0
	_last = i
	lying += 1


## Every shard on the field sets off at once.
func call_all() -> void:
	_all = true


func tick(delta: float) -> void:
	var goal := arena.player.global_position + Vector3.UP * 0.7
	var magnet := arena.arsenal.magnet()
	var near := magnet * magnet
	var gained := 0
	for i in MAX:
		var pull := _pull[i]
		if pull < 0.0:
			continue
		var offset := goal - _at[i]
		if pull == 0.0:
			if _all or offset.x * offset.x + offset.z * offset.z < near:
				_pull[i] = 4.0
			continue
		var gap := offset.length()
		if gap < GRAB:
			gained += _value[i]
			_pull[i] = -1.0
			_free.append(i)
			lying -= 1
			continue
		pull = minf(26.0, pull + 34.0 * delta)
		_pull[i] = pull
		_at[i] += offset / gap * minf(pull * delta, gap)
	_all = false
	if gained > 0:
		arena.arsenal.learn(gained)


func draw() -> void:
	var copies := _picture.multimesh
	var shown := 0
	for i in MAX:
		if _pull[i] < 0.0:
			continue
		var value := _value[i]
		var grade := 0 if value < 3 else (1 if value < 8 else (2 if value < 30 else 3))
		copies.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * (0.85 + grade * 0.28)), _at[i]))
		copies.set_instance_color(shown, COLORS[grade])
		shown += 1
	copies.visible_instance_count = shown
