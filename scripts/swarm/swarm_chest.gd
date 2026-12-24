class_name SwarmChest
extends Node3D
## A relic chest that an elite was carrying. Walking over it opens it.

const GRAB := 1.3

var arena: SwarmArena

var _age: float = 0.0
var _lid: Node3D


func _ready() -> void:
	var wood := MeshKit.lacquer(Color("4a2a4e"), 0.1, 0.5)
	var gold := MeshKit.lacquer(Color("e0b050"), 0.8, 0.25)
	var lit := MeshKit.paper(Color("fff0c0"), Color("ffcf5a"), 2.4)
	MeshKit.add(self, MeshKit.box(Vector3(0.95, 0.42, 0.62)), wood, Vector3(0, 0.24, 0))
	MeshKit.add(self, MeshKit.box(Vector3(0.90, 0.05, 0.56)), lit, Vector3(0, 0.47, 0))
	_lid = MeshKit.pivot(self, "Lid", Vector3(0, 0.52, 0.28))
	MeshKit.add(_lid, MeshKit.prism(0.33, 0.33, 0.95, 8), wood, Vector3(0, 0, -0.28), Vector3(0, 0, 90))
	for x: float in [-0.36, 0.0, 0.36]:
		MeshKit.add(self, MeshKit.box(Vector3(0.10, 0.46, 0.66)), gold, Vector3(x, 0.24, 0))
		MeshKit.add(_lid, MeshKit.prism(0.35, 0.35, 0.10, 8), gold, Vector3(x, 0, -0.28), Vector3(0, 0, 90))
	MeshKit.add(self, MeshKit.box(Vector3(0.18, 0.20, 0.06)), gold, Vector3(0, 0.44, -0.34))
	MeshKit.halo(self, Color(1.0, 0.8, 0.35, 0.6), 3.0, Vector3(0, 0.6, 0))
	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE * 1.15, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	_age += delta
	_lid.rotation.x = 0.10 + 0.07 * sin(_age * 5.0)
	if _age > 0.5 and arena.player.flat_distance_to(global_position) < GRAB and not arena.player.is_out():
		set_physics_process(false)
		arena.open_chest(self)
