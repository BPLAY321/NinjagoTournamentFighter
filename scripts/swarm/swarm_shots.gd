class_name SwarmShots
extends Node3D
## Everything that flies in the Abyssal Swarm, from a fixed pool: cards, silver bullets, the
## shots of the fighter's own weapon, and the splinters that wisps spit back.

enum Look { CARD, NEEDLE, ORB }

const MAX := 170
const MOST_HOSTILE := 26


class Shot:
	extends RefCounted
	var look: int = Look.CARD
	var at: Vector3
	var velocity: Vector3
	var life: float
	var damage: float
	var knock: float
	var radius: float
	var pierce: int
	var bounces: int
	var homing: float
	var hostile: bool
	var heavy: bool
	## Bursts in a circle of this size when it lands.
	var burst: float
	var color: Color
	var size: float
	var target: Fighter
	var touched: Array[Fighter] = []


var arena: SwarmArena
var flying: Array[Shot] = []

var _spare: Array[Shot] = []
var _pictures: Array[MultiMeshInstance3D] = []
var _hostile: int = 0


func setup(p_arena: SwarmArena) -> void:
	arena = p_arena
	for i in MAX:
		_spare.append(Shot.new())
	for mesh: Mesh in [_card(), _needle(), MeshKit.ball(0.22)]:
		var copies := MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.use_colors = true
		copies.mesh = mesh
		copies.instance_count = MAX
		copies.visible_instance_count = 0
		var picture := MultiMeshInstance3D.new()
		picture.multimesh = copies
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/swarm/gleam.gdshader")
		picture.material_override = paint
		picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		picture.custom_aabb = AABB(Vector3(-60, -4, -60), Vector3(120, 12, 120))
		add_child(picture)
		_pictures.append(picture)


static func _card() -> Mesh:
	var box := BoxMesh.new()
	box.size = Vector3(0.34, 0.03, 0.5)
	return box


## A splinter of light, pointed at both ends, along Z.
static func _needle() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := Vector3(sin(TAU * i / 5.0) * 0.07, cos(TAU * i / 5.0) * 0.07, -0.08)
		var b := Vector3(sin(TAU * (i + 1) / 5.0) * 0.07, cos(TAU * (i + 1) / 5.0) * 0.07, -0.08)
		for corner: Vector3 in [Vector3(0, 0, -0.32), a, b, Vector3(0, 0, 0.42), b, a]:
			tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()


## Takes a shot from the pool, or null when everything is in the air already.
func launch(look: Look, from: Vector3, direction: Vector3, speed: float, damage: float, color: Color) -> Shot:
	if _spare.is_empty():
		return null
	var shot: Shot = _spare.pop_back()
	shot.look = look
	shot.at = from
	shot.velocity = direction.normalized() * speed
	shot.damage = damage
	shot.color = color
	shot.life = 1.6
	shot.knock = 2.0
	shot.radius = 0.35
	shot.size = 1.0
	shot.pierce = 0
	shot.bounces = 0
	shot.homing = 0.0
	shot.burst = 0.0
	shot.hostile = false
	shot.heavy = false
	shot.target = null
	shot.touched.clear()
	flying.append(shot)
	return shot


func fire_at_player(from: Vector3, direction: Vector3, damage: float, _by: SwarmFoe) -> void:
	if _hostile >= MOST_HOSTILE:
		return
	var shot := launch(Look.NEEDLE, from, direction, 6.0, damage, Color("ff6ad5"))
	if shot != null:
		shot.hostile = true
		shot.life = 3.2
		shot.size = 1.7
		_hostile += 1


func tick(delta: float) -> void:
	var i := flying.size() - 1
	while i >= 0:
		var shot := flying[i]
		shot.life -= delta
		var done := shot.life <= 0.0
		if not done:
			if shot.homing > 0.0:
				_home(shot, delta)
			shot.at += shot.velocity * delta
			done = _meets_player(shot) if shot.hostile else _meets_foes(shot)
			done = done or Vector2(shot.at.x, shot.at.z).length() > arena.radius + 2.0
		if done:
			if shot.hostile:
				_hostile -= 1
			shot.target = null
			shot.touched.clear()
			_spare.append(shot)
			flying[i] = flying[-1]
			flying.pop_back()
		i -= 1


func _home(shot: Shot, delta: float) -> void:
	if shot.target == null or not is_instance_valid(shot.target) or shot.target.is_out():
		shot.target = arena.closest_foe(shot.at, 9.0, shot.touched)
		if shot.target == null:
			return
	var speed := shot.velocity.length()
	var wish := shot.target.global_position - shot.at
	wish.y = 0.0
	if wish.length_squared() > 0.01:
		shot.velocity = shot.velocity.lerp(wish.normalized() * speed, minf(1.0, shot.homing * delta)).normalized() * speed


func _meets_player(shot: Shot) -> bool:
	var player := arena.player
	if player.is_out() or player.flat_distance_to(shot.at) > shot.radius + 0.45 or player.global_position.y > 1.2:
		return false
	if player.invulnerable > 0.0:
		return false
	var info := HitInfo.create(shot.damage, shot.velocity.normalized() * 2.0, null, ElementLibrary.Element.FROST)
	info.origin = shot.at
	info.unblockable = true
	player.receive_hit(info)
	return true


func _meets_foes(shot: Shot) -> bool:
	for foe in arena.foes_near(shot.at, shot.radius):
		if foe in shot.touched:
			continue
		shot.touched.append(foe)
		if shot.burst > 0.0:
			arena.fx.circle(SwarmFx.Circle.WAVE, shot.at, shot.burst * 1.2, shot.color, 0.3)
			arena.strike_circle(shot.at, shot.burst, shot.damage, shot.knock)
		else:
			arena.strike(foe, shot.damage, shot.velocity.normalized() * shot.knock, shot.heavy)
		arena.fx.shatter(shot.at, shot.color, 2, 0.7)
		if shot.bounces > 0:
			var next := arena.closest_foe(shot.at, 8.0, shot.touched)
			if next != null:
				shot.bounces -= 1
				var way := next.global_position - shot.at
				way.y = 0.0
				shot.velocity = way.normalized() * shot.velocity.length()
				shot.life = maxf(shot.life, 0.6)
				return false
		if shot.pierce <= 0:
			return true
		shot.pierce -= 1
	return false


func draw() -> void:
	var counts := [0, 0, 0]
	for shot in flying:
		var copies := _pictures[shot.look].multimesh
		var way := shot.velocity.normalized()
		var frame := Basis.looking_at(way, Vector3.UP)
		match shot.look:
			Look.CARD:
				# Cards spin flat, like something thrown from the wrist.
				frame = Basis(Vector3.UP, shot.life * 18.0).rotated(way, 0.35)
		copies.set_instance_transform(counts[shot.look], Transform3D(frame.scaled(Vector3.ONE * shot.size), shot.at))
		copies.set_instance_color(counts[shot.look], shot.color)
		counts[shot.look] += 1
	for look in 3:
		_pictures[look].multimesh.visible_instance_count = counts[look]
