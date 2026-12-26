class_name SwarmFx
extends Node3D
## Every effect of the Abyssal Swarm: circles on the ground, splinters, pillars, lightning and
## numbers. All of them come from fixed pools.

enum Circle { WAVE, WARNING, FROST, EMBERS }

const NUMBERS := 22

var now: float = 0.0

var _circles: FxPool
var _shards: FxPool
var _pillars: FxPool
var _bolts: FxPool
var _numbers: Array[Label3D] = []
var _number_age: PackedFloat32Array = PackedFloat32Array()
var _next_number: int = 0


func _ready() -> void:
	var flat := PlaneMesh.new()
	flat.size = Vector2(2, 2)
	_circles = FxPool.make(self, flat, preload("res://shaders/swarm/ring.gdshader"), 56)
	_shards = FxPool.make(self, _splinter(), preload("res://shaders/swarm/shard.gdshader"), 420 if Game.is_high_quality() else 200)
	var column := CylinderMesh.new()
	column.top_radius = 0.7
	column.bottom_radius = 1.0
	column.height = 1.0
	column.radial_segments = 12
	column.rings = 3
	column.cap_top = false
	column.cap_bottom = false
	_pillars = FxPool.make(self, column, preload("res://shaders/swarm/pillar.gdshader"), 24)
	_bolts = FxPool.make(self, _strip(), preload("res://shaders/swarm/bolt.gdshader"), 40)
	var font := ThemeDB.get_project_theme().get_font(&"font", &"Button")
	for i in NUMBERS:
		var label := Label3D.new()
		label.font = font
		label.font_size = 60
		label.outline_size = 18
		label.pixel_size = 0.0085
		label.outline_modulate = Color("1b1020")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.visible = false
		add_child(label)
		_numbers.append(label)
		_number_age.append(1.0)


func tick(delta: float) -> void:
	now += delta
	for pool: FxPool in [_circles, _shards, _pillars, _bolts]:
		pool.set_clock(now)
	for i in NUMBERS:
		if not _numbers[i].visible:
			continue
		_number_age[i] += delta / 0.55
		var t := _number_age[i]
		if t >= 1.0:
			_numbers[i].visible = false
			continue
		_numbers[i].position.y += delta * 2.0 * (1.0 - t)
		_numbers[i].modulate.a = 1.0 - smoothstep(0.6, 1.0, t)
		_numbers[i].outline_modulate.a = _numbers[i].modulate.a


func circle(kind: Circle, at: Vector3, radius: float, color: Color, seconds: float) -> void:
	# A hair of height each, so overlapping circles do not flicker.
	var place := Vector3(at.x, 0.06 + randf() * 0.03, at.z)
	_circles.emit(Transform3D(Basis.from_scale(Vector3(radius, 1.0, radius)), place), color, now, seconds, float(kind))


func pillar(at: Vector3, radius: float, height: float, color: Color, seconds: float) -> void:
	_pillars.emit(Transform3D(Basis.from_scale(Vector3(radius, height, radius)), Vector3(at.x, at.y + height * 0.5, at.z)), color, now, seconds)


func bolt(from: Vector3, to: Vector3, color: Color, width: float = 0.34, seconds: float = 0.20) -> void:
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var along := (to - from) / length
	var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	_bolts.emit(Transform3D(Basis(side * width, side.cross(along).normalized() * width, along * length), from), color, now, seconds)


## Splinters fly off in every direction, a little more along `push`.
func shatter(at: Vector3, color: Color, count: int, reach: float = 1.4, push: Vector3 = Vector3.ZERO) -> void:
	for i in count:
		var out := (Vector3(randf_range(-1, 1), randf_range(0.2, 1.3), randf_range(-1, 1)).normalized() + push).normalized()
		var size := randf_range(0.6, 1.35)
		var frame := Basis.looking_at(out, Vector3.UP if absf(out.y) < 0.98 else Vector3.RIGHT).scaled(Vector3.ONE * size)
		_shards.emit(Transform3D(frame, at), color.lightened(randf() * 0.4), now, randf_range(0.35, 0.60), reach * randf_range(0.6, 1.3) / size)


func number(at: Vector3, text: String, color: Color, big: bool = false) -> void:
	var label := _numbers[_next_number]
	label.text = text
	label.font_size = 84 if big else 60
	label.modulate = color
	label.outline_modulate.a = 1.0
	label.position = at + Vector3(randf_range(-0.3, 0.3), 0.3, 0)
	label.visible = true
	_number_age[_next_number] = 0.0
	_next_number = (_next_number + 1) % NUMBERS


static func _splinter() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector3 in [Vector3(0, 0.15, 0), Vector3(0.055, -0.06, 0.02), Vector3(-0.05, -0.09, -0.02), Vector3(0, 0.15, 0), Vector3(-0.05, -0.09, -0.02), Vector3(0.01, -0.03, 0.07)]:
		tool.add_vertex(corner)
	return tool.commit()


## A strip along Z, a metre long, in eight joints that the shader can shake.
static func _strip() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two blades at right angles, so it has a width from every side.
	for upright in 2:
		var across := Vector3(0, 0.5, 0) if upright == 1 else Vector3(0.5, 0, 0)
		for i in 8:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var along := (i + corner.y) / 8.0
				tool.set_uv(Vector2(corner.x, along))
				tool.add_vertex(across * (corner.x * 2.0 - 1.0) + Vector3(0, 0, along))
	return tool.commit()
