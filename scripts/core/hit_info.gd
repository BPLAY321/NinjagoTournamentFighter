class_name HitInfo
extends RefCounted
## One blow, passed from whoever dealt it to whoever receives it.

var damage: float = 0.0
var knockback: Vector3 = Vector3.ZERO
var stun: float = 0.25
var element: int = ElementLibrary.Element.FLAME
var heavy: bool = false
var apply_status: bool = false
var unblockable: bool = false
## Upward speed, for uppercuts. Heavyweights keep their feet on the ground.
var lift: float = 0.0
var sound: StringName = &"hit_blunt"
var source: Fighter = null
var origin: Vector3 = Vector3.ZERO


static func create(p_damage: float, p_knockback: Vector3, p_source: Fighter, p_element: int) -> HitInfo:
	var info := HitInfo.new()
	info.damage = p_damage
	info.knockback = p_knockback
	info.source = p_source
	info.element = p_element
	if is_instance_valid(p_source):
		info.origin = p_source.global_position
		info.sound = MoveSet.hit_sound(p_source.data)
	return info
