class_name SwarmField
extends RefCounted
## The place an Abyssal Swarm run happens in: a wide court of broken flagstones on the far side
## of the Mirror, open enough for a crowd, with ruins only round its rim.

const RADIUS := 34.0


static func build(arena: SwarmArena) -> void:
	var chapter := arena.chapter
	var stage := arena.stage
	var abyss := Color("120c26")
	arena.environment.environment = Ruins.environment(abyss, chapter.sky_horizon.lerp(Color("3a2470"), 0.65), Color("a06bff"), 24.0, 62.0)
	arena.sun.light_color = chapter.key_light.lerp(Color("cfd0ff"), 0.45)
	arena.sun.light_energy = 1.25
	# The crowd stands on painted shadows; only the player and the champions cast real ones.
	arena.sun.shadow_enabled = Game.is_high_quality()
	_ground(stage)
	var reach := RADIUS + 1.6
	var glow := chapter.inlay_color.lerp(Color("a06bff"), 0.6)
	var floor_piece := Ruins.place(stage, Ruins.disc(reach, 72), Ruins.floor_material(Color("322e48"), glow, reach), Vector3.ZERO)
	floor_piece.name = "Flagstones"
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210 + chapter.number
	var rim := chapter.sky_horizon.lerp(Color("a8a0ff"), 0.7)
	var glass := Ruins.stone_material(glow, rim)
	var hovering := Ruins.stone_material(Color("c04dff"), rim, true)
	for i in 30:
		var turn := TAU * i / 30.0 + rng.randf_range(-0.06, 0.06)
		var spot := Vector3(sin(turn), 0, cos(turn)) * (RADIUS + rng.randf_range(1.6, 4.0))
		var near := spot.z > RADIUS * 0.55
		# Eight shapes serve all thirty places.
		Ruins.place(stage, Ruins.pillar(700 + i % 8, 3.4 + (i % 8) * 0.8, 0.8 + (i % 3) * 0.2), glass, spot + Vector3(0, -3.2 if near else -0.9, 0), Vector3(rng.randf_range(-9, 9), rng.randf_range(0, 360), rng.randf_range(-9, 9)))
	for i in 9:
		var turn := deg_to_rad(lerpf(100.0, 260.0, i / 8.0))
		var spot := Vector3(sin(turn), 0, cos(turn)) * (RADIUS + rng.randf_range(6.0, 11.0))
		spot.y = rng.randf_range(4.0, 11.0)
		Ruins.place(stage, Ruins.monolith(720 + i % 4, 5.0 + (i % 4), 1.1), hovering, spot, Vector3(rng.randf_range(-9, 9), rng.randf_range(0, 360), rng.randf_range(-12, 12)))
	# Splinters of stone lie about flat, so nobody seems to walk through anything.
	for i in 26:
		var turn := rng.randf() * TAU
		var spot := Vector3(sin(turn), 0, cos(turn)) * sqrt(rng.randf_range(0.03, 0.95)) * RADIUS
		Ruins.place(stage, Ruins.pillar(740 + i % 5, 1.0, 0.34, 5), glass, spot + Vector3(0, -0.13, 0), Vector3(90, rng.randf_range(0, 360), 0))
	Ruins.embers(stage, Color("b98aff"), Vector3(56, 6, 56), 110, Vector3(0, 3, 0))


static func _ground(stage: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = Fighter.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(RADIUS * 2.0 + 20.0, 2, RADIUS * 2.0 + 20.0)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	stage.add_child(body)
