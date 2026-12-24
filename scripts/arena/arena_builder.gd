class_name ArenaBuilder
extends RefCounted
## Turns a ChapterData into a place: ring, rim, lantern strings, sky and a themed backdrop.

const RIM := 16.2


static func build(arena: Arena) -> void:
	var chapter := arena.chapter
	_light(arena, chapter)
	_floor_collision(arena)
	var stage := arena.stage
	var reach := RIM + 0.55
	var ground := Ruins.place(stage, Ruins.disc(reach, 72), Ruins.floor_material(_floor_tone(chapter), chapter.inlay_color, reach), Vector3.ZERO)
	ground.name = "Flagstones"
	MeshKit.baked(stage, "floor:%d" % chapter.number, _build_floor.bind(chapter))
	MeshKit.baked(stage, "rim:%d" % chapter.number, _build_rim.bind(chapter))
	var scenery := MeshKit.baked(stage, "backdrop:%d" % chapter.number, _build_backdrop.bind(chapter))
	scenery.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_ruins(stage, chapter)
	for i in 8:
		var angle := TAU * (i + 0.5) / 8.0
		if cos(angle) * RIM < 9.0:
			MeshKit.halo(stage, Color(chapter.inlay_color.lightened(0.2), 0.42), 4.2, Vector3(sin(angle) * RIM, 3.35, cos(angle) * RIM))
	Ruins.embers(stage, chapter.inlay_color.lerp(ElementLibrary.color(chapter.hazard), 0.35), Vector3(30, 5, 30), 90, Vector3(0, 2.5, -2))
	Ruins.wind(stage, chapter.sky_horizon.lerp(Color.WHITE, 0.7), Vector3(34, 5, 26), 14, Vector3(-3, 3, -2))


## The ground stays dark enough for lanterns, trails and circles of light to stand out.
static func _floor_tone(chapter: ChapterData) -> Color:
	var tone := chapter.floor_color
	tone.v = minf(tone.v, 0.44)
	return tone.lerp(Color("39364a"), 0.30)


## Cracked pillars of black glass round the rim, and monoliths hanging in the air behind them.
static func _build_ruins(stage: Node3D, chapter: ChapterData) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = chapter.number * 31337
	var rim := chapter.sky_horizon.lerp(Color("a8c0ff"), 0.6)
	var glass := Ruins.stone_material(chapter.inlay_color, rim)
	var hovering := Ruins.stone_material(ElementLibrary.color(chapter.hazard).lerp(chapter.inlay_color, 0.4), rim, true)
	for i in 13:
		var angle := TAU * i / 13.0 + rng.randf_range(-0.08, 0.08)
		var spot := Vector3(sin(angle), 0, cos(angle)) * rng.randf_range(18.2, 19.8)
		var near := spot.z > 8.0
		var height := rng.randf_range(1.0, 1.7) if near else rng.randf_range(4.0, 9.5)
		Ruins.place(stage, Ruins.pillar(chapter.number * 20 + i, height, rng.randf_range(0.7, 1.15)), glass, spot + Vector3(0, -1.0, 0), Vector3(rng.randf_range(-7, 7), rng.randf_range(0, 360), rng.randf_range(-7, 7)))
		if not near:
			# Rubble at the foot.
			for k in 2:
				var chip := spot + Vector3(rng.randf_range(-1.8, 1.8), -0.7, rng.randf_range(-1.6, 1.6))
				Ruins.place(stage, Ruins.pillar(chapter.number * 50 + i * 2 + k, rng.randf_range(0.9, 1.5), rng.randf_range(0.35, 0.6), 5), glass, chip, Vector3(rng.randf_range(30, 80), rng.randf_range(0, 360), rng.randf_range(-20, 20)))
	for i in 7:
		var angle := deg_to_rad(lerpf(105.0, 255.0, i / 6.0) + rng.randf_range(-6, 6))
		var spot := Vector3(sin(angle), 0, cos(angle)) * rng.randf_range(21.0, 25.0)
		spot.y = rng.randf_range(4.5, 9.0)
		Ruins.place(stage, Ruins.monolith(chapter.number * 9 + i, rng.randf_range(3.6, 6.0), rng.randf_range(0.8, 1.1)), hovering, spot, Vector3(rng.randf_range(-8, 8), rad_to_deg(angle) + rng.randf_range(-20, 20), rng.randf_range(-10, 10)))


static func _light(arena: Arena, chapter: ChapterData) -> void:
	arena.environment.environment = Ruins.environment(chapter.sky_top, chapter.sky_horizon, chapter.inlay_color)
	arena.sun.light_color = chapter.key_light
	arena.sun.light_energy = 1.25
	arena.sun.shadow_enabled = Game.is_high_quality()


static func _floor_collision(arena: Arena) -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = Fighter.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 2, 60)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	arena.stage.add_child(body)


## What the flagstones rest on, and the kerb round them.
static func _build_floor(node: Node3D, chapter: ChapterData) -> void:
	var tone := _floor_tone(chapter)
	var dark := MeshKit.lacquer(tone.darkened(0.45), 0.0, 0.7)
	var kerb := MeshKit.lacquer(tone.darkened(0.12), 0.0, 0.6)
	var inlay := MeshKit.lacquer(chapter.inlay_color.darkened(0.15), 0.55, 0.35)
	var reach := RIM + 0.55
	MeshKit.add(node, MeshKit.prism(reach + 0.9, reach + 0.1, 1.6, 36), dark, Vector3(0, -0.85, 0))
	for i in 36:
		var angle := TAU * (i + 0.5) / 36.0
		var spot := Vector3(sin(angle), 0, cos(angle)) * (reach + 0.25)
		# A few kerb stones are missing.
		if (i * 7 + chapter.number) % 9 == 0:
			continue
		var lift := 0.05 * ((i * 5) % 3)
		MeshKit.add(node, MeshKit.box(Vector3(2.7, 0.40, 0.75)), kerb, spot + Vector3(0, -0.02 + lift, 0), Vector3(0, rad_to_deg(angle), 0))
		if i % 3 == 0:
			MeshKit.add(node, MeshKit.box(Vector3(0.9, 0.06, 0.30)), inlay, spot + Vector3(0, 0.20 + lift, 0), Vector3(0, rad_to_deg(angle), 0))


static func _build_rim(node: Node3D, chapter: ChapterData) -> void:
	var wood := MeshKit.lacquer(chapter.floor_color.darkened(0.45).lerp(Color("4a2c1a"), 0.5))
	var brass := MeshKit.lacquer(chapter.inlay_color, 0.5, 0.3)
	var lit := MeshKit.paper(chapter.inlay_color.lightened(0.45), chapter.inlay_color, 1.7)
	for i in 8:
		var angle := TAU * (i + 0.5) / 8.0
		var spot := Vector3(sin(angle), 0, cos(angle)) * RIM
		# Posts nearest the camera stay short so they never hide the fight.
		var height := 3.9 if spot.z < 9.0 else 1.1
		MeshKit.add(node, MeshKit.prism(0.16, 0.24, height, 6), wood, spot + Vector3(0, height * 0.5, 0))
		MeshKit.add(node, MeshKit.prism(0.32, 0.38, 0.3, 6), brass, spot + Vector3(0, 0.15, 0))
		if height > 2.0:
			MeshKit.add(node, MeshKit.prism(0.44, 0.34, 0.7, 6), lit, spot + Vector3(0, height - 0.55, 0))
			MeshKit.add(node, MeshKit.prism(0.12, 0.6, 0.26, 6), brass, spot + Vector3(0, height - 0.08, 0))
	# Strings of small lamps sag between the far posts.
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var b := TAU * (i + 1.5) / 8.0
		var from := Vector3(sin(a), 0, cos(a)) * RIM
		var to := Vector3(sin(b), 0, cos(b)) * RIM
		if from.z > 9.0 or to.z > 9.0:
			continue
		for step in range(1, 8):
			var t := step / 8.0
			var at := from.lerp(to, t) + Vector3(0, 3.6 - sin(t * PI) * 1.0, 0)
			MeshKit.add(node, MeshKit.prism(0.13, 0.1, 0.24, 6), lit, at)
			MeshKit.add(node, MeshKit.box(Vector3(0.03, 0.12, 0.03)), wood, at + Vector3(0, 0.18, 0))


# --- Backdrops -----------------------------------------------------------------
# Each builder gets called for a ring of slots around the far side of the arena.

static func _build_backdrop(node: Node3D, chapter: ChapterData) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = chapter.number * 7919
	var main := MeshKit.lacquer(chapter.floor_color.darkened(0.25).lerp(chapter.sky_horizon, 0.3), 0.0, 0.6)
	var dark := MeshKit.lacquer(chapter.sky_horizon.darkened(0.45), 0.0, 0.7)
	var accent := MeshKit.lacquer(chapter.inlay_color, 0.2, 0.45)
	var lit := MeshKit.paper(chapter.inlay_color.lightened(0.4), chapter.inlay_color, 1.3)
	var glow := MeshKit.paper(ElementLibrary.accent(chapter.hazard), ElementLibrary.color(chapter.hazard), 1.5)
	var materials: Array[Material] = [main, dark, accent, lit, glow]
	for row in 2:
		var count := 9 + row * 4
		for i in count:
			var spread := lerpf(-125.0, 125.0, (i + 0.5) / count) + rng.randf_range(-4.0, 4.0)
			var angle := deg_to_rad(spread + 180.0)
			var distance := 21.5 + row * 9.0 + rng.randf_range(-1.0, 1.5)
			var slot := MeshKit.pivot(node, "Slot")
			slot.position = Vector3(sin(angle) * distance, -1.2, cos(angle) * distance)
			slot.rotation.y = angle + PI
			slot.scale = Vector3.ONE * (1.0 + row * 0.55)
			_backdrop_piece(slot, chapter.backdrop, i + row * 100, rng, materials)
	_landmark(node, chapter, materials)


static func _backdrop_piece(slot: Node3D, kind: int, index: int, rng: RandomNumberGenerator, materials: Array[Material]) -> void:
	var main := materials[0]
	var dark := materials[1]
	var accent := materials[2]
	var lit := materials[3]
	var glow := materials[4]
	var tall := rng.randf_range(0.8, 1.3)
	match kind:
		ChapterData.Backdrop.STALLS:
			MeshKit.add(slot, MeshKit.box(Vector3(4.2, 1.2, 2.0)), main, Vector3(0, 0.6, 0))
			for x: float in [-1.9, 1.9]:
				MeshKit.add(slot, MeshKit.box(Vector3(0.18, 3.6, 0.18)), dark, Vector3(x, 1.8, 0.8))
			for i in 6:
				MeshKit.add(slot, MeshKit.box(Vector3(0.75, 0.1, 2.6)), accent if i % 2 == 0 else main, Vector3(-1.9 + i * 0.76, 3.6, 0.4), Vector3(18, 0, 0))
			for i in 3:
				MeshKit.add(slot, MeshKit.prism(0.26, 0.2, 0.5, 6), lit, Vector3(-1.3 + i * 1.3, 2.7, 1.4))
		ChapterData.Backdrop.ORCHARD:
			MeshKit.add(slot, MeshKit.prism(0.25, 0.5, 3.6 * tall, 6), dark, Vector3(0, 1.8 * tall, 0), Vector3(0, 0, rng.randf_range(-8, 8)))
			for i in 5:
				var lean := rng.randf_range(-60, 60)
				MeshKit.add(slot, MeshKit.prism(0.05, 0.16, 2.4, 6), dark, Vector3(sin(deg_to_rad(-lean)) * 1.1, 3.6 * tall + 0.8, rng.randf_range(-0.8, 0.8)), Vector3(rng.randf_range(-20, 20), 0, lean))
				MeshKit.add(slot, MeshKit.ball(rng.randf_range(0.22, 0.36)), accent if i % 2 == 0 else glow, Vector3(rng.randf_range(-1.8, 1.8), 3.2 * tall + rng.randf_range(0, 1.8), 0.7))
		ChapterData.Backdrop.CURTAINS:
			for i in 6:
				MeshKit.add(slot, MeshKit.prism(0.36, 0.44, 7.0, 8), accent if (index + i) % 4 == 0 else main, Vector3(-2.0 + i * 0.8, 3.5, 0.15 * (i % 2)))
			MeshKit.add(slot, MeshKit.box(Vector3(5.2, 0.8, 0.7)), dark, Vector3(0, 7.1, 0.2))
			MeshKit.add(slot, MeshKit.prism(0.3, 0.3, 0.2, 12), glow, Vector3(0, 0.6, 1.2), Vector3(60, 0, 0))
		ChapterData.Backdrop.PAPER_PEAKS:
			MeshKit.add(slot, MeshKit.prism(0.0, 3.2, 6.5 * tall, 4), main, Vector3(0, 3.0 * tall, 0), Vector3(0, rng.randf_range(0, 60), 0))
			MeshKit.add(slot, MeshKit.prism(0.0, 1.15, 2.3 * tall, 4), lit, Vector3(0, 5.35 * tall, 0), Vector3(0, rng.randf_range(0, 60), 0))
		ChapterData.Backdrop.SPIRES:
			for i in 4:
				MeshKit.add(slot, MeshKit.prism(0.0, 0.6, rng.randf_range(2.5, 7.0) * tall, 6), glow if i == 0 else accent, Vector3(rng.randf_range(-1.6, 1.6), 1.8, rng.randf_range(-1, 1)), Vector3(rng.randf_range(-14, 14), 0, rng.randf_range(-14, 14)))
		ChapterData.Backdrop.MOTH_LAMPS:
			MeshKit.add(slot, MeshKit.prism(0.12, 0.3, 6.0 * tall, 8), dark, Vector3(0, 3.0 * tall, 0))
			MeshKit.add(slot, MeshKit.ball(0.7), lit, Vector3(0, 6.2 * tall, 0))
			for side: float in [-1.0, 1.0]:
				MeshKit.add(slot, MeshKit.box(Vector3(1.5, 0.06, 1.0)), main, Vector3(0.9 * side, 6.5 * tall, 0.4), Vector3(0, 0, 32 * side))
				MeshKit.add(slot, MeshKit.box(Vector3(1.0, 0.06, 0.7)), accent, Vector3(0.7 * side, 6.0 * tall, 0.5), Vector3(0, 0, -20 * side))
		ChapterData.Backdrop.REEDS:
			for i in 9:
				var height := rng.randf_range(2.0, 5.5)
				var at := Vector3(rng.randf_range(-2.4, 2.4), height * 0.5, rng.randf_range(-1.2, 1.2))
				MeshKit.add(slot, MeshKit.prism(0.04, 0.08, height, 6), main, at, Vector3(0, 0, rng.randf_range(-10, 10)))
				if i % 2 == 0:
					MeshKit.add(slot, MeshKit.prism(0.14, 0.14, 0.8, 8), accent, at + Vector3(0, height * 0.42, 0))
			if index % 3 == 0:
				MeshKit.add(slot, MeshKit.ball(0.3), glow, Vector3(0, rng.randf_range(2, 4), 1))
		ChapterData.Backdrop.KITES:
			var high := rng.randf_range(3.5, 8.5)
			MeshKit.add(slot, MeshKit.box(Vector3(1.9, 1.9, 0.06)), accent if index % 2 == 0 else lit, Vector3(0, high, 0), Vector3(-20, 0, 45 + rng.randf_range(-12, 12)))
			MeshKit.add(slot, MeshKit.box(Vector3(0.05, high, 0.05)), dark, Vector3(0.4, high * 0.5, 0), Vector3(0, 0, 6))
			for i in 4:
				MeshKit.add(slot, MeshKit.box(Vector3(0.34, 0.2, 0.04)), main, Vector3(sin(i * 1.3) * 0.35, high - 1.8 - i * 0.55, 0), Vector3(0, 0, i * 40))
			MeshKit.add(slot, MeshKit.prism(0.6, 1.4, 1.6, 4), main, Vector3(0, 0.5, 0))
		ChapterData.Backdrop.FURNACES:
			MeshKit.add(slot, MeshKit.prism(0.9, 1.6, 5.0 * tall, 6), dark, Vector3(0, 2.5 * tall, 0))
			MeshKit.add(slot, MeshKit.box(Vector3(1.3, 1.5, 0.3)), glow, Vector3(0, 1.3, 1.35))
			MeshKit.add(slot, MeshKit.prism(1.05, 0.95, 0.4, 6), main, Vector3(0, 5.1 * tall, 0))
			MeshKit.add(slot, MeshKit.prism(0.7, 0.7, 0.1, 6), glow, Vector3(0, 5.35 * tall, 0))
		ChapterData.Backdrop.SHELVES:
			MeshKit.add(slot, MeshKit.box(Vector3(4.4, 7.0, 0.8)), dark, Vector3(0, 3.5, -0.3))
			for shelf in 5:
				MeshKit.add(slot, MeshKit.box(Vector3(4.6, 0.12, 1.2)), main, Vector3(0, 0.6 + shelf * 1.35, 0))
				for i in 7:
					if rng.randf() < 0.85:
						var height := rng.randf_range(0.6, 1.05)
						MeshKit.add(slot, MeshKit.box(Vector3(rng.randf_range(0.26, 0.48), height, 0.7)), [accent, main, lit][rng.randi() % 3], Vector3(-1.8 + i * 0.6, 0.68 + shelf * 1.35 + height * 0.5, 0.15), Vector3(0, 0, rng.randf_range(-7, 7)))
		ChapterData.Backdrop.MUSHROOMS:
			var height := rng.randf_range(2.4, 6.0)
			MeshKit.add(slot, MeshKit.prism(0.3, 0.6, height, 8), MeshKit.lacquer(Color("e8dcc8"), 0.0, 0.7), Vector3(0, height * 0.5, 0))
			MeshKit.add(slot, MeshKit.ball(1.9, 0.55), accent if index % 2 == 0 else main, Vector3(0, height + 0.1, 0))
			for i in 5:
				MeshKit.add(slot, MeshKit.ball(0.22, 0.6), glow, Vector3(rng.randf_range(-1.2, 1.2), height + 0.75, rng.randf_range(0.2, 1.1)))
		ChapterData.Backdrop.BIG_TOP:
			for i in 5:
				MeshKit.add(slot, MeshKit.box(Vector3(1.0, 7.5, 0.2)), accent if (i + index) % 2 == 0 else MeshKit.lacquer(Color("f3e3c3"), 0.0, 0.7), Vector3(-2.0 + i * 1.0, 3.75, 0), Vector3(-6, 0, 0))
			MeshKit.add(slot, MeshKit.prism(0.0, 0.5, 1.2, 3), lit, Vector3(0, 7.9, 0.3), Vector3(180, 0, 0))
		ChapterData.Backdrop.MIRRORS:
			var high := 5.0 * tall
			MeshKit.add(slot, MeshKit.box(Vector3(2.4, high, 0.3)), accent, Vector3(0, high * 0.5, 0), Vector3(-5, rng.randf_range(-14, 14), 0))
			MeshKit.add(slot, MeshKit.box(Vector3(2.0, high - 0.5, 0.12)), MeshKit.lacquer(Color("c8d6e6"), 0.95, 0.06), Vector3(0, high * 0.5 + 0.05, 0.16), Vector3(-5, 0, 0))
			MeshKit.add(slot, MeshKit.ball(0.22), glow, Vector3(0, high + 0.3, 0))
		ChapterData.Backdrop.MASTS:
			MeshKit.add(slot, MeshKit.box(Vector3(2.4, 1.6, 4.6)), dark, Vector3(0, 0.4, 0))
			MeshKit.add(slot, MeshKit.prism(0.1, 0.2, 8.5 * tall, 8), main, Vector3(0, 4.2 * tall, 0))
			for i in 2:
				MeshKit.add(slot, MeshKit.box(Vector3(3.4 - i, 0.12, 0.12)), main, Vector3(0, (6.8 - i * 2.8) * tall, 0.1))
				MeshKit.add(slot, MeshKit.box(Vector3(3.0 - i, 2.2 * tall, 0.05)), accent if index % 2 == 0 else main, Vector3(0, (5.6 - i * 2.8) * tall, 0.2), Vector3(6, 0, 0))
			MeshKit.add(slot, MeshKit.ball(0.25), lit, Vector3(0, 8.6 * tall, 0))
		ChapterData.Backdrop.CANDLES:
			for i in 3:
				var height := rng.randf_range(2.0, 7.0)
				var at := Vector3(-1.4 + i * 1.4, 0, rng.randf_range(-0.6, 0.6))
				MeshKit.add(slot, MeshKit.prism(0.5, 0.6, height, 12), MeshKit.lacquer(Color("efe2cc"), 0.0, 0.4), at + Vector3(0, height * 0.5, 0))
				MeshKit.add(slot, MeshKit.prism(0.62, 0.5, 0.25, 12), accent, at + Vector3(0, height, 0))
				MeshKit.add(slot, MeshKit.ball(0.24, 1.8), glow, at + Vector3(0, height + 0.6, 0))
		_:
			var height := rng.randf_range(4.0, 9.0)
			MeshKit.add(slot, MeshKit.prism(0.1, 0.9, height, 4), dark, Vector3(0, height * 0.5, 0), Vector3(rng.randf_range(4, 18), rng.randf_range(0, 60), 0))
			MeshKit.add(slot, MeshKit.prism(0.3, 0.22, 0.5, 6), main, Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(2, 6), 1.0), Vector3(0, 0, rng.randf_range(-25, 25)))


## One big thing on the horizon so every Night reads differently at a glance.
static func _landmark(node: Node3D, chapter: ChapterData, materials: Array[Material]) -> void:
	var accent := materials[2]
	var lit := materials[3]
	var glow := materials[4]
	var dark := materials[1]
	match chapter.backdrop:
		ChapterData.Backdrop.ECLIPSE:
			MeshKit.add(node, MeshKit.ring(11.0, 1.1, 48), glow, Vector3(0, 9, -48), Vector3(90, 0, 0))
			MeshKit.add(node, MeshKit.prism(9.9, 9.9, 0.4, 32), MeshKit.lacquer(Color("050308"), 0.0, 1.0), Vector3(0, 9, -48.4), Vector3(90, 0, 0))
		ChapterData.Backdrop.BIG_TOP, ChapterData.Backdrop.CURTAINS:
			MeshKit.add(node, MeshKit.prism(0.6, 14.0, 7.0, 16), accent, Vector3(0, 13, -42))
			MeshKit.add(node, MeshKit.ball(1.2), lit, Vector3(0, 17, -42))
		ChapterData.Backdrop.MASTS, ChapterData.Backdrop.KITES:
			MeshKit.add(node, MeshKit.ball(3.2), lit, Vector3(-14, 11, -46))
			for i in 7:
				MeshKit.add(node, MeshKit.ball(1.6 - i * 0.2), lit, Vector3(-11 + i * 2.2, 11.6 + i * 0.7, -46.5))
		ChapterData.Backdrop.FURNACES, ChapterData.Backdrop.CANDLES:
			MeshKit.add(node, MeshKit.prism(3.4, 15.0, 13.0, 8), dark, Vector3(0, 3, -48))
			MeshKit.add(node, MeshKit.prism(3.2, 3.2, 0.6, 8), glow, Vector3(0, 9.6, -48))
		_:
			MeshKit.add(node, MeshKit.prism(3.4, 2.7, 5.0, 6), lit, Vector3(0, 8.5, -46))
			MeshKit.add(node, MeshKit.prism(0.8, 5.0, 2.0, 6), dark, Vector3(0, 12.0, -46))
			MeshKit.add(node, MeshKit.prism(2.9, 2.2, 0.8, 6), dark, Vector3(0, 5.6, -46))
			MeshKit.add(node, MeshKit.prism(1.4, 2.2, 6.0, 6), dark, Vector3(0, 2.4, -46))
