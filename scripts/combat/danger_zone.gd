class_name DangerZone
extends Node3D
## A marked circle that fills up, then bursts. Used by champions and arena hazards.
## Being in the air when it goes off counts as dodging it.

const JUMP_CLEARANCE := 1.1

var radius: float = 2.0
var delay: float = 0.8
var element: int = 0
var source: Fighter
var damage: float = 10.0

var _arena: Arena
var _time: float = 0.0
var _fill: MeshInstance3D
var _material: StandardMaterial3D


static func place(p_source: Fighter, at: Vector3, p_radius: float, p_delay: float, multiplier: float) -> DangerZone:
	var zone := place_neutral(p_source.arena, at, p_radius, p_delay, p_source.power * multiplier, p_source.data.element)
	if zone != null:
		zone.source = p_source
	return zone


static func place_neutral(arena: Arena, at: Vector3, p_radius: float, p_delay: float, p_damage: float, p_element: int) -> DangerZone:
	if Vector2(at.x, at.z).length() > arena.radius:
		return null
	var zone := DangerZone.new()
	zone._arena = arena
	zone.radius = p_radius
	zone.delay = p_delay
	zone.damage = p_damage
	zone.element = p_element
	arena.world.add_child(zone)
	zone.global_position = Vector3(at.x, 0.0, at.z)
	return zone


func _ready() -> void:
	var edge := MeshKit.light(Color(1.0, 0.24, 0.14, 0.9))
	_material = MeshKit.make_light(Color(1.0, 0.24, 0.14, 0.3))
	var outline := MeshKit.add(self, MeshKit.ring(1.0, 0.07, 28), edge, Vector3(0, 0.08, 0), Vector3.ZERO, Vector3(radius, 0.4, radius))
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fill = MeshKit.add(self, MeshKit.prism(1.0, 1.0, 0.02, 24), _material, Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(0.05, 1, 0.05))
	_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _physics_process(delta: float) -> void:
	_time += delta
	var t := clampf(_time / delay, 0.0, 1.0)
	_fill.scale = Vector3(radius * t, 1, radius * t)
	_material.albedo_color.a = 0.22 + 0.3 * t
	if t >= 1.0:
		_burst()


func _burst() -> void:
	set_physics_process(false)
	var color := ElementLibrary.color(element)
	Vfx.pillar(_arena.world, global_position, color, radius * 0.55, 0.35)
	Vfx.ring(_arena.world, global_position, color, radius, 0.3)
	Vfx.burst(_arena.world, global_position + Vector3.UP * 0.3, element, 14, 1.1)
	AudioManager.play(&"slam")
	var player := _arena.player
	if is_instance_valid(player) and player.global_position.y < JUMP_CLEARANCE and player.flat_distance_to(global_position) < radius + 0.25:
		var away := -player.direction_to_flat(global_position)
		var info := HitInfo.create(damage, away * 8.0, source if is_instance_valid(source) else null, element)
		info.origin = global_position
		info.heavy = true
		info.stun = 0.35
		player.receive_hit(info)
	queue_free()
