class_name SwarmFoe
extends Fighter
## One of the crowd. A Fighter to everybody who wants to hit it, so weapon swings and ultimates
## work on it unchanged, but without a body of its own: SwarmCrowd moves and draws them all.
## They are made once, before the fight, and used again and again.

var crowd: SwarmCrowd
var kind: SwarmModel.Kind = SwarmModel.Kind.INKLING
var active: bool = false
var elite: bool = false
var age: float = 0.0
var size: float = 1.0
var mass: float = 1.0
var worth: int = 1
var phase: float = 0.0
var heading: float = 0.0
var steer: Vector3 = Vector3.ZERO
var push: Vector3 = Vector3.ZERO
var glint: float = 0.0
var stun_left: float = 0.0
var touch_left: float = 0.0
## What wolves and wisps are doing: seconds until, and seconds left of, their special move.
var trick_rest: float = 0.0
var trick_left: float = 0.0
var trick_aim: Vector3 = Vector3.ZERO
## When each skill that touches constantly may hurt this one again.
var blade_ready: float = 0.0
var burn_left: float = 0.0
var burn_hurt: float = 0.0


func _ready() -> void:
	set_physics_process(false)
	# No shape, no space: the physics engine never hears of it.
	PhysicsServer3D.body_set_space(get_rid(), RID())
	collision_layer = 0
	collision_mask = 0
	state = State.OUT


func body_radius() -> float:
	return SwarmCrowd.KINDS[kind]["girth"] * size


func is_out() -> bool:
	return not active


func receive_hit(info: HitInfo) -> bool:
	if not active or age < SwarmCrowd.RISE * 0.6:
		return false
	if info.apply_status:
		match ElementLibrary.status(info.element):
			ElementLibrary.Status.BURN:
				burn_left = 2.0
				burn_hurt = info.damage * 0.12
			ElementLibrary.Status.SLOW:
				slow_left = maxf(slow_left, 2.0)
			ElementLibrary.Status.STAGGER:
				info.stun += 0.35
	stun_left = maxf(stun_left, info.stun * 0.6 / mass)
	crowd.hurt(self, info.damage, info.knockback, info.heavy)
	return true


func stagger(seconds: float) -> void:
	stun_left = maxf(stun_left, seconds)


func heal(_amount: float) -> void:
	pass
