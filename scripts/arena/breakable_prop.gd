class_name BreakableProp
extends StaticBody3D
## Arena furniture that shatters into Glims. The kind picks the shape; the chapter picks the mix.

const TOUGHNESS: Dictionary = {
	"jar": 1, "crate": 2, "lantern": 1, "barrel": 2, "drum": 2, "books": 2,
	"crystal": 3, "bell": 3, "shroom": 1, "statue": 4,
}

var kind: String = "jar"
var arena: Arena

var _hits_left: int = 1
var _color: Color = Color("a8643c")
var _model: Node3D
var _tween: Tween


func setup(p_arena: Arena, p_kind: String) -> void:
	arena = p_arena
	kind = p_kind


func _ready() -> void:
	_hits_left = TOUGHNESS.get(kind, 1)
	collision_layer = Fighter.LAYER_PROP
	collision_mask = 0
	_model = Node3D.new()
	add_child(_model)
	_color = _main_color()
	MeshKit.baked(_model, "prop:%s:%s" % [kind, arena.chapter.number], _build)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.5
	cylinder.height = 1.6
	shape.shape = cylinder
	shape.position.y = 0.8
	add_child(shape)


func receive_hit(info: HitInfo) -> bool:
	if _hits_left <= 0:
		return false
	_hits_left -= 2 if info.heavy else 1
	if _hits_left <= 0:
		_shatter()
		return true
	AudioManager.play(&"block")
	Vfx.shards(arena.world, global_position + Vector3.UP * 0.7, _color, 5, 0.1)
	if _tween != null:
		_tween.kill()
	_model.rotation = Vector3(info.knockback.normalized().z, 0, -info.knockback.normalized().x) * 0.22
	_tween = create_tween()
	_tween.tween_property(_model, "rotation", Vector3.ZERO, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	return true


func _shatter() -> void:
	AudioManager.play(&"break")
	Vfx.shards(arena.world, global_position + Vector3.UP * 0.7, _color, 16)
	if kind == "lantern" or kind == "crystal" or kind == "shroom":
		Vfx.burst(arena.world, global_position + Vector3.UP * 0.8, arena.chapter.hazard, 14)
	arena.drop_glims(global_position, randi_range(3, 5) + int(TOUGHNESS.get(kind, 1)))
	if randf() < 0.16:
		arena.drop_oil(global_position)
	arena.prop_broken(self)
	queue_free()


func _main_color() -> Color:
	match kind:
		"jar": return arena.chapter.inlay_color.lerp(Color("b5573a"), 0.5)
		"lantern": return arena.chapter.inlay_color.lightened(0.3)
		"books": return arena.chapter.inlay_color.darkened(0.2)
		"crystal": return ElementLibrary.color(arena.chapter.hazard)
		"bell": return Color("c9953c")
		"shroom": return arena.chapter.inlay_color
		"statue": return Color("b8b0a4")
		"drum": return Color("a8332e")
	return Color("8a5a34")


func _build(node: Node3D) -> void:
	var main := MeshKit.lacquer(_color)
	var dark := MeshKit.lacquer(_color.darkened(0.4))
	var brass := MeshKit.lacquer(Color("d9a441"), 0.6, 0.3)
	var lit := MeshKit.paper(_color.lightened(0.35), _color, 1.5)
	match kind:
		"jar":
			MeshKit.add(node, MeshKit.prism(0.46, 0.26, 0.55, 8), main, Vector3(0, 0.28, 0))
			MeshKit.add(node, MeshKit.prism(0.24, 0.46, 0.32, 8), main, Vector3(0, 0.71, 0))
			MeshKit.add(node, MeshKit.prism(0.3, 0.26, 0.12, 8), dark, Vector3(0, 0.92, 0))
			MeshKit.add(node, MeshKit.prism(0.47, 0.47, 0.08, 8), brass, Vector3(0, 0.55, 0))
		"crate":
			MeshKit.add(node, MeshKit.box(Vector3(0.86, 0.86, 0.86)), main, Vector3(0, 0.44, 0))
			for x: float in [-0.4, 0.4]:
				for z: float in [-0.4, 0.4]:
					MeshKit.add(node, MeshKit.box(Vector3(0.13, 0.94, 0.13)), dark, Vector3(x, 0.47, z))
			for y: float in [0.06, 0.86]:
				MeshKit.add(node, MeshKit.box(Vector3(0.96, 0.1, 0.96)), dark, Vector3(0, y, 0))
		"lantern":
			MeshKit.add(node, MeshKit.prism(0.09, 0.2, 0.7, 6), dark, Vector3(0, 0.35, 0))
			MeshKit.add(node, MeshKit.prism(0.4, 0.3, 0.62, 6), lit, Vector3(0, 1.0, 0))
			MeshKit.add(node, MeshKit.prism(0.1, 0.5, 0.2, 6), dark, Vector3(0, 1.4, 0))
		"barrel":
			MeshKit.add(node, MeshKit.prism(0.47, 0.38, 0.5, 8), main, Vector3(0, 0.25, 0))
			MeshKit.add(node, MeshKit.prism(0.38, 0.47, 0.5, 8), main, Vector3(0, 0.75, 0))
			for y: float in [0.2, 0.8]:
				MeshKit.add(node, MeshKit.prism(0.455, 0.455, 0.08, 8), brass, Vector3(0, y, 0))
		"drum":
			MeshKit.add(node, MeshKit.prism(0.5, 0.42, 0.8, 16), main, Vector3(0, 0.44, 0))
			MeshKit.add(node, MeshKit.prism(0.52, 0.52, 0.07, 16), MeshKit.lacquer(Color("f3e3c3"), 0.0, 0.7), Vector3(0, 0.86, 0))
			MeshKit.add(node, MeshKit.prism(0.53, 0.53, 0.06, 16), brass, Vector3(0, 0.76, 0))
		"books":
			for i in 5:
				var tint := _color.lerp([Color("8a3a2a"), Color("d8cba8"), Color("3a5a6a")][i % 3], 0.55)
				MeshKit.add(node, MeshKit.box(Vector3(0.86 - i * 0.05, 0.2, 0.64)), MeshKit.lacquer(tint, 0.0, 0.6), Vector3(0, 0.1 + i * 0.21, 0), Vector3(0, i * 23.0 - 30.0, 0))
		"crystal":
			for i in 5:
				var angle := TAU * i / 5.0
				MeshKit.add(node, MeshKit.prism(0.0, 0.17, 0.95 - i * 0.1, 6), lit, Vector3(sin(angle) * 0.24, 0.45 - i * 0.03, cos(angle) * 0.24), Vector3(cos(angle) * 18.0, 0, -sin(angle) * 18.0))
			MeshKit.add(node, MeshKit.prism(0.0, 0.22, 1.35, 6), lit, Vector3(0, 0.66, 0))
		"bell":
			for x: float in [-0.5, 0.5]:
				MeshKit.add(node, MeshKit.box(Vector3(0.12, 1.5, 0.12)), dark, Vector3(x, 0.75, 0))
			MeshKit.add(node, MeshKit.box(Vector3(1.3, 0.14, 0.18)), dark, Vector3(0, 1.5, 0))
			MeshKit.add(node, MeshKit.prism(0.2, 0.38, 0.66, 16), brass, Vector3(0, 1.02, 0))
			MeshKit.add(node, MeshKit.ball(0.09), dark, Vector3(0, 0.66, 0))
		"shroom":
			MeshKit.add(node, MeshKit.prism(0.13, 0.22, 0.75, 8), MeshKit.lacquer(Color("f0e4d0"), 0.0, 0.7), Vector3(0, 0.38, 0))
			MeshKit.add(node, MeshKit.ball(0.55, 0.62), lit, Vector3(0, 0.78, 0))
			MeshKit.add(node, MeshKit.ball(0.26, 0.62), lit, Vector3(0.42, 0.36, 0.2))
		"statue":
			MeshKit.add(node, MeshKit.box(Vector3(0.8, 0.24, 0.8)), dark, Vector3(0, 0.12, 0))
			MeshKit.add(node, MeshKit.prism(0.2, 0.36, 0.85, 8), main, Vector3(0, 0.66, 0))
			MeshKit.add(node, MeshKit.prism(0.3, 0.26, 0.42, 6), main, Vector3(0, 1.32, 0))
			MeshKit.add(node, MeshKit.prism(0.08, 0.36, 0.14, 6), dark, Vector3(0, 1.6, 0))
