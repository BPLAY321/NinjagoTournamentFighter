class_name WeaponForge
extends RefCounted
## Sculpts every weapon model. Weapons lie along -Z with the grip at the origin and "up" at +Y.
## A model is a method called make_<name>(s, side); side is 1 for the right hand, -1 for the left.

const STEEL := Color("b4bfd0")
const DARK := Color("2a2432")
const WOOD := Color("6b4226")

## hands: which hands hold a mesh. base/tip: the stretch of the weapon that leaves a trail.
const MODELS: Dictionary = {
	&"katana": {"hands": "r", "base": 0.30, "tip": 1.15},
	&"vorpal": {"hands": "r", "base": 0.30, "tip": 1.20},
	&"sabre": {"hands": "r", "base": 0.25, "tip": 1.05},
	&"scythe": {"hands": "r", "base": 0.80, "tip": 1.55},
	&"greatsword": {"hands": "r", "base": 0.40, "tip": 1.60},
	&"trident": {"hands": "r", "base": 0.90, "tip": 1.70},
	&"halberd": {"hands": "r", "base": 0.85, "tip": 1.65},
	&"hammer": {"hands": "r", "base": 0.70, "tip": 1.25},
	&"twin_blades": {"hands": "rl", "base": 0.15, "tip": 0.80},
	&"claws": {"hands": "rl", "base": 0.10, "tip": 0.55},
	&"gauntlets": {"hands": "rl", "base": 0.05, "tip": 0.32},
	&"rapier_flintlock": {"hands": "rl", "base": 0.20, "tip": 1.10},
	&"pistols": {"hands": "rl", "base": 0.10, "tip": 0.60, "size": 1.35},
	&"rifle": {"hands": "r", "base": 0.40, "tip": 1.05, "size": 1.1},
	&"bow": {"hands": "l", "base": 0.10, "tip": 0.60},
	&"cards": {"hands": "rl", "base": 0.10, "tip": 0.60, "size": 1.7},
	&"staff": {"hands": "r", "base": 0.90, "tip": 1.45},
	&"mirror": {"hands": "r", "base": 0.20, "tip": 0.70},
	&"lantern": {"hands": "r", "base": 0.20, "tip": 0.80},
	&"fan": {"hands": "rl", "base": 0.15, "tip": 0.70},
	&"beast_claws": {"hands": "rl", "base": 0.10, "tip": 0.62},
	&"piledrivers": {"hands": "rl", "base": 0.05, "tip": 0.42},
	&"wind_gauntlets": {"hands": "rl", "base": 0.08, "tip": 0.50},
	&"nunchaku": {"hands": "r", "base": 0.10, "tip": 0.40, "grip": 0.27},
	&"chain_flail": {"hands": "r", "base": 0.10, "tip": 0.40, "grip": 0.24},
	&"braid_flail": {"hands": "r", "base": 0.10, "tip": 0.40, "grip": 0.24},
	&"anchor_chain": {"hands": "r", "base": 0.10, "tip": 0.40, "grip": 0.08},
	&"lance": {"hands": "r", "base": 1.05, "tip": 1.80},
	&"spear": {"hands": "r", "base": 1.00, "tip": 1.70},
}

static var _meshes: Dictionary = {}


static func clear() -> void:
	_meshes.clear()


static func info(model: StringName) -> Dictionary:
	return MODELS.get(model, MODELS[&"katana"])


## The loose pieces hanging from a chain weapon, as [mesh, length], or nothing.
static func chain(model: StringName, main: Color, metal: Color, glow: Color) -> Array:
	if not info(model).has("grip"):
		return []
	var out: Array = []
	match model:
		&"nunchaku":
			# Two handles only: the one in the hand, and this free one at the end of the chain.
			for i in 2:
				out.append([_piece(&"link", i, main, metal, glow), 0.09])
			out.append([_piece(&"rod", 0, main, metal, glow), 0.44])
		&"chain_flail":
			for i in 9:
				out.append([_piece(&"link", i % 2, main, metal, glow), 0.09])
				out.append([_piece(&"link", (i + 1) % 2, main, metal, glow), 0.045])
			out.append([_piece(&"star", 0, main, metal, glow), 0.24])
		&"braid_flail":
			for i in 11:
				out.append([_piece(&"plait", i % 2, main, metal, glow), 0.115])
			out.append([_piece(&"spire", 0, main, metal, glow), 0.30])
		_:
			for i in 9:
				out.append([_piece(&"heavy_link", i % 2, main, metal, glow), 0.13])
			out.append([_piece(&"anchor", 0, main, metal, glow), 0.40])
	return out


static func _piece(kind: StringName, turn: int, main: Color, metal: Color, glow: Color) -> ArrayMesh:
	var key := "%s:%d:%s:%s:%s" % [kind, turn, main.to_html(), metal.to_html(), glow.to_html()]
	if not _meshes.has(key):
		var forge := WeaponForge.new()
		forge.main = main
		forge.metal = metal
		forge.glow = glow
		forge.call("piece_" + String(kind), turn)
		_meshes[key] = forge.s.bake()
	return _meshes[key]


static func in_hand(model: StringName, side: float) -> bool:
	return (info(model)["hands"] as String).contains("r" if side > 0.0 else "l")


static func mesh(model: StringName, side: float, main: Color, metal: Color, glow: Color) -> ArrayMesh:
	var key := "%s:%d:%s:%s:%s" % [model, int(side), main.to_html(), metal.to_html(), glow.to_html()]
	if not _meshes.has(key):
		var forge := WeaponForge.new()
		forge.main = main
		forge.metal = metal
		forge.glow = glow
		forge.call("make_" + String(model if MODELS.has(model) else &"katana"), side)
		_meshes[key] = forge.s.bake()
	return _meshes[key]


var s := Sculpt.new()
var main: Color
var metal: Color
var glow: Color


func _steel(tone: Color = STEEL) -> void:
	s.paint(tone, Sculpt.METAL)


func _gold() -> void:
	s.paint(metal, Sculpt.METAL)


func _lit(power: float = 0.75) -> void:
	s.paint(glow.lightened(0.12), Sculpt.CLOTH, power, 0.5)


## A round bar along Z.
func _bar(from: float, to: float, radius: float, sides: int = 8) -> void:
	s.tube([Vector3(0, 0, -from), Vector3(0, 0, -to)], [radius, radius], sides, 1.0, Vector3.UP)


func _plate(points: Array, thickness: float, sharp: float = 0.25) -> void:
	var flat := PackedVector2Array()
	for point: Array in points:
		flat.append(Vector2(-point[0], point[1]))
	s.plate(flat, thickness, sharp)


## Outline that follows a curve: `half` gives the width at each step, `bow` lifts the middle line.
func _blade(from: float, to: float, wide: float, bow: float, thickness: float, tip_cut: float = 0.10) -> void:
	var top: Array = []
	var under: Array = []
	for i in 9:
		var t := i / 8.0
		var z := lerpf(from, to - tip_cut, t)
		var lift := bow * t * t
		top.append([z, lift + wide * 0.5])
		under.append([z, lift - wide * 0.5])
	top.append([to, bow * 1.12 + wide * 0.45])
	under.reverse()
	_plate(top + under, thickness)


func _wrap_grip(from: float, to: float, radius: float) -> void:
	s.paint(main.darkened(0.25))
	_bar(from, to, radius)
	_gold()
	var count := maxi(2, int(absf(to - from) / 0.06))
	for i in count:
		var z := lerpf(from, to, (i + 0.5) / count)
		s.box(Vector3(radius * 2.15, radius * 0.9, 0.014), Vector3(0, 0, -z), Vector3(0, 0, 45 if i % 2 == 0 else -45))


# --- Blades ------------------------------------------------------------------

func make_katana(_side: float) -> void:
	_wrap_grip(-0.17, 0.13, 0.020)
	_gold()
	s.ball(Vector3(0, 0, 0.18), Vector3(0.026, 0.026, 0.018), 8, 4)
	s.tube([Vector3(0, 0, -0.14), Vector3(0, 0, -0.165)], [0.068, 0.068], 10, 1.0, Vector3.UP)
	_steel()
	_blade(0.165, 1.12, 0.052, 0.085, 0.018)
	_lit()
	_blade(0.20, 1.04, 0.014, 0.075, 0.022, 0.02)
	# A tassel off the pommel.
	s.paint(main)
	s.lock([Vector3(0, 0, 0.19), Vector3(0, -0.07, 0.23), Vector3(0, -0.20, 0.22)], 0.018, 0.8, Vector3.RIGHT)


## A crooked storybook sword with a heart-shaped guard.
func make_vorpal(_side: float) -> void:
	_wrap_grip(-0.16, 0.12, 0.020)
	_gold()
	for up: float in [1.0, -1.0]:
		s.tube([Vector3(0, 0, -0.12), Vector3(0, 0.075 * up, -0.09), Vector3(0, 0.115 * up, -0.15), Vector3(0, 0.060 * up, -0.21)], [0.020, 0.017, 0.013, 0.005], 7)
	_lit()
	s.ball(Vector3(0, 0, -0.145), Vector3(0.026, 0.032, 0.032), 8, 5)
	_steel()
	_plate([[0.16, 0.034], [0.42, 0.040], [0.50, 0.066], [0.56, 0.036], [0.82, 0.044], [0.90, 0.072], [0.96, 0.036], [1.20, 0.0], [0.94, -0.036], [0.62, -0.040], [0.54, -0.064], [0.48, -0.036], [0.16, -0.034]], 0.020)
	s.paint(main, Sculpt.METAL, 0.25)
	_plate([[0.18, 0.011], [1.00, 0.010], [1.08, 0.0], [1.00, -0.010], [0.18, -0.011]], 0.026)


func make_sabre(_side: float) -> void:
	_wrap_grip(-0.10, 0.11, 0.019)
	_gold()
	s.tube([Vector3(0, -0.01, -0.13), Vector3(0, -0.085, -0.09), Vector3(0, -0.085, 0.04), Vector3(0, 0, 0.11)], [0.016, 0.014, 0.012, 0.014], 7)
	s.box(Vector3(0.034, 0.15, 0.022), Vector3(0, 0.0, -0.13))
	_steel()
	_blade(0.14, 1.04, 0.058, 0.15, 0.018, 0.14)
	_lit(0.6)
	_blade(0.20, 0.86, 0.012, 0.10, 0.022, 0.02)


# --- Great weapons -----------------------------------------------------------

## Folding scythe: a hinge drum, a second counter-blade and pistons along the shaft.
func make_scythe(_side: float) -> void:
	s.paint(DARK, Sculpt.METAL)
	_bar(-0.62, 1.36, 0.022)
	_wrap_grip(-0.14, 0.14, 0.027)
	s.paint(main, Sculpt.METAL)
	s.box(Vector3(0.058, 0.076, 0.30), Vector3(0, 0, -0.98))
	_gold()
	s.tube([Vector3(-0.050, 0, -1.34), Vector3(0.050, 0, -1.34)], [0.082, 0.082], 12, 1.0, Vector3.UP)
	for z: float in [0.50, 0.78]:
		s.tube([Vector3(0, 0, -z), Vector3(0, 0, -z - 0.03)], [0.034, 0.034], 8, 1.0, Vector3.UP)
	s.box(Vector3(0.02, 0.022, 0.26), Vector3(0.032, 0.030, -1.12))
	_lit(0.9)
	s.tube([Vector3(-0.056, 0, -1.34), Vector3(0.056, 0, -1.34)], [0.036, 0.036], 8, 1.0, Vector3.UP)
	# The blade hangs below the shaft, so an overhand swing leads with the point.
	_steel()
	_plate([[1.26, -0.05], [1.44, -0.03], [1.52, -0.22], [1.50, -0.46], [1.38, -0.70], [1.16, -0.88], [1.28, -0.66], [1.34, -0.44], [1.33, -0.22]], 0.026)
	s.paint(main, Sculpt.METAL, 0.12)
	_plate([[1.30, -0.04], [1.38, -0.03], [1.42, -0.24], [1.38, -0.46], [1.35, -0.24]], 0.036)
	_steel()
	_plate([[1.30, 0.06], [1.42, 0.05], [1.40, 0.20], [1.30, 0.30], [1.33, 0.18]], 0.024)
	_gold()
	s.tube([Vector3(0, 0, 0.62), Vector3(0, 0, 0.74)], [0.028, 0.004], 6, 1.0, Vector3.UP)


## Broad blade of glass with a fractured edge and a lit core.
func make_greatsword(_side: float) -> void:
	_wrap_grip(-0.22, 0.16, 0.024)
	_gold()
	s.ball(Vector3(0, 0, 0.25), Vector3(0.036, 0.036, 0.036), 8, 5)
	for up: float in [1.0, -1.0]:
		s.tube([Vector3(0, 0, -0.18), Vector3(0, 0.12 * up, -0.20), Vector3(0, 0.215 * up, -0.29)], [0.032, 0.026, 0.005], 7)
	s.paint(glow.lerp(Color.WHITE, 0.55), Sculpt.METAL, 0.16)
	_plate([[0.20, 0.085], [0.34, 0.120], [0.62, 0.100], [0.70, 0.135], [1.02, 0.110], [1.10, 0.140], [1.36, 0.096], [1.62, 0.0], [1.40, -0.090], [1.16, -0.125], [1.08, -0.096], [0.78, -0.125], [0.70, -0.094], [0.36, -0.115], [0.20, -0.085]], 0.044, 0.6)
	_lit(0.85)
	_plate([[0.22, 0.026], [1.20, 0.022], [1.40, 0.0], [1.20, -0.022], [0.22, -0.026]], 0.056)
	s.paint(Color.WHITE, Sculpt.METAL, 0.3, 0.4)
	for i in 3:
		s.box(Vector3(0.05, 0.075, 0.012), Vector3(0, 0.055 - i * 0.05, -0.46 - i * 0.30), Vector3(38 - i * 30, 0, 0))


func make_trident(_side: float) -> void:
	s.paint(main.darkened(0.2), Sculpt.METAL)
	_bar(-0.60, 1.20, 0.021)
	_wrap_grip(-0.14, 0.14, 0.026)
	_gold()
	s.tube([Vector3(0, 0, -1.14), Vector3(0, 0, -1.24)], [0.034, 0.052], 8, 1.0, Vector3.UP)
	# Fins like a leaping fish.
	_lit(0.55)
	for up: float in [1.0, -1.0]:
		_plate([[1.10, 0.02 * up], [1.02, 0.13 * up], [1.14, 0.09 * up], [1.12, 0.17 * up], [1.24, 0.05 * up]], 0.016)
	_steel()
	_plate([[1.22, 0.022], [1.52, 0.020], [1.50, 0.046], [1.74, 0.0], [1.50, -0.046], [1.52, -0.020], [1.22, -0.022]], 0.026)
	for up: float in [1.0, -1.0]:
		_plate([[1.22, 0.0], [1.26, 0.13 * up], [1.42, 0.15 * up], [1.40, 0.18 * up], [1.60, 0.135 * up], [1.42, 0.105 * up], [1.33, 0.095 * up], [1.28, 0.0]], 0.024)
	_lit(1.0)
	s.ball(Vector3(0, 0, -1.25), Vector3(0.034, 0.034, 0.034), 8, 5)


func make_halberd(_side: float) -> void:
	s.paint(WOOD)
	_bar(-0.62, 1.30, 0.022)
	_wrap_grip(-0.14, 0.14, 0.027)
	_gold()
	s.tube([Vector3(0, 0, -1.06), Vector3(0, 0, -1.34)], [0.034, 0.030], 8, 1.0, Vector3.UP)
	_steel()
	_plate([[1.08, -0.03], [1.04, -0.18], [0.98, -0.27], [1.20, -0.31], [1.42, -0.25], [1.34, -0.16], [1.30, -0.03]], 0.030, 0.6)
	_plate([[1.14, 0.03], [1.16, 0.12], [1.10, 0.22], [1.24, 0.13], [1.26, 0.03]], 0.026)
	_plate([[1.30, 0.034], [1.42, 0.042], [1.70, 0.0], [1.42, -0.042], [1.30, -0.034]], 0.026)
	_lit()
	_plate([[1.13, -0.05], [1.10, -0.19], [1.32, -0.18], [1.26, -0.05]], 0.036)
	s.paint(main)
	s.lock([Vector3(0, -0.02, -1.02), Vector3(0, -0.13, -0.96), Vector3(0, -0.27, -0.99)], 0.034, 0.6, Vector3.RIGHT)


func make_hammer(_side: float) -> void:
	s.paint(WOOD)
	_bar(-0.52, 1.02, 0.026)
	_wrap_grip(-0.14, 0.14, 0.031)
	s.paint(main, Sculpt.METAL)
	s.box(Vector3(0.23, 0.36, 0.25), Vector3(0, 0, -1.02))
	_gold()
	for up: float in [1.0, -1.0]:
		s.tube([Vector3(0, 0.17 * up, -1.02), Vector3(0, 0.21 * up, -1.02), Vector3(0, 0.29 * up, -1.02)], [0.158, 0.172, 0.142], 8, 1.0, Vector3.BACK)
	s.tube([Vector3(0, 0, -1.13), Vector3(0, 0, -1.28)], [0.052, 0.006], 6, 1.0, Vector3.UP)
	_lit(0.9)
	for x: float in [1.0, -1.0]:
		s.box(Vector3(0.018, 0.20, 0.060), Vector3(0.118 * x, 0, -1.02))
	for up: float in [1.0, -1.0]:
		s.tube([Vector3(0, 0.288 * up, -1.02), Vector3(0, 0.302 * up, -1.02)], [0.090, 0.080], 8, 1.0, Vector3.BACK)


# --- Pairs -------------------------------------------------------------------

func make_twin_blades(side: float) -> void:
	_wrap_grip(-0.09, 0.08, 0.018)
	_gold()
	s.box(Vector3(0.034, 0.115, 0.024), Vector3(0, 0, -0.095), Vector3(14 * side, 0, 0))
	s.tube([Vector3(0, 0, 0.09), Vector3(0, 0, 0.13)], [0.024, 0.010], 8, 1.0, Vector3.UP)
	_steel()
	_plate([[0.10, 0.030], [0.36, 0.024], [0.58, 0.052], [0.80, 0.110], [0.68, -0.012], [0.40, -0.046], [0.10, -0.030]], 0.020)
	_lit()
	_plate([[0.13, 0.008], [0.40, -0.004], [0.62, 0.026], [0.40, -0.020], [0.13, -0.008]], 0.026)


func make_claws(_side: float) -> void:
	s.paint(main, Sculpt.METAL)
	s.box(Vector3(0.115, 0.050, 0.15), Vector3(0, 0.050, 0.0), Vector3.ZERO, 0.8)
	_gold()
	s.box(Vector3(0.125, 0.024, 0.038), Vector3(0, 0.066, -0.055))
	for i in 3:
		var x := (i - 1) * 0.042
		s.move(Vector3(x, 0.050, 0), Vector3(0, (1 - i) * 5.0, 0))
		_steel()
		_plate([[0.05, 0.020], [0.26, 0.034], [0.44, 0.012], [0.56, -0.070], [0.40, -0.026], [0.24, -0.006], [0.05, -0.018]], 0.014)
		_lit(0.7)
		_plate([[0.07, 0.006], [0.30, 0.012], [0.40, -0.004], [0.28, 0.002], [0.07, -0.004]], 0.019)
	s.home()


func make_gauntlets(side: float) -> void:
	s.paint(main, Sculpt.METAL)
	s.cloth(Sculpt.Weave.PLATE)
	s.loft_z([[-0.128, 0.066, 0.050], [-0.115, 0.082, 0.066], [-0.05, 0.074, 0.068], [0.02, 0.088, 0.082], [0.14, 0.094, 0.086]], 18)
	_gold()
	s.loft_z([[-0.118, 0.086, 0.068], [-0.102, 0.092, 0.076], [-0.086, 0.082, 0.070]], 18)
	s.loft_z([[0.10, 0.094, 0.087], [0.12, 0.101, 0.093], [0.14, 0.095, 0.087]], 18)
	# Armoured fingers curled into a fist, a stud on every knuckle and the thumb across the front.
	s.paint(DARK, Sculpt.METAL)
	for i in 4:
		s.ball(Vector3((i - 1.5) * 0.041, 0.022, -0.158), Vector3(0.023, 0.036, 0.040), 10, 7)
		s.ball(Vector3((i - 1.5) * 0.040, -0.026, -0.166), Vector3(0.022, 0.034, 0.030), 10, 7)
	s.tube([Vector3(-0.082 * side, -0.020, -0.120), Vector3(-0.066 * side, -0.046, -0.176), Vector3(0.006 * side, -0.052, -0.194)], [0.020, 0.022, 0.016], 8)
	_gold()
	for i in 4:
		s.ball(Vector3((i - 1.5) * 0.041, 0.040, -0.184), Vector3(0.017, 0.017, 0.017), 8, 5)
	_lit(1.0)
	s.box(Vector3(0.090, 0.018, 0.075), Vector3(0, 0.084, -0.035))
	_steel()
	_plate([[-0.20, 0.070], [0.0, 0.092], [-0.26, 0.180], [-0.17, 0.10]], 0.022)


## Fur-cuffed vambraces with three hooked talons that burn along their edges.
func make_beast_claws(side: float) -> void:
	s.paint(main.darkened(0.15), Sculpt.METAL).cloth(Sculpt.Weave.PLATE)
	s.loft_z([[-0.140, 0.062, 0.046], [-0.125, 0.076, 0.062], [-0.08, 0.070, 0.066], [0.00, 0.086, 0.080], [0.13, 0.102, 0.094]], 18)
	_gold()
	s.loft_z([[-0.10, 0.076, 0.072], [-0.085, 0.082, 0.078], [-0.07, 0.076, 0.072]], 12)
	s.loft_z([[0.02, 0.092, 0.086], [0.035, 0.098, 0.092], [0.05, 0.093, 0.087]], 12)
	# A ruff of coarse fur round the cuff.
	s.paint(DARK.lightened(0.10), Sculpt.HAIR)
	for i in 14:
		var angle := TAU * i / 14.0
		var out := Vector3(sin(angle), cos(angle), 0)
		s.lock([out * 0.080 + Vector3(0, 0, 0.09), out * 0.118 + Vector3(0, 0, 0.15), out * (0.122 + 0.02 * (i % 3)) + Vector3(0, -0.01, 0.25 + 0.03 * (i % 2))], 0.030, 0.5, out)
	for i in 3:
		var x := (i - 1) * 0.052
		_steel(STEEL.darkened(0.15))
		s.lock([Vector3(x, 0.050, -0.12), Vector3(x * 1.35, 0.105, -0.27), Vector3(x * 1.6, 0.070, -0.46), Vector3(x * 1.7, -0.045, -0.62)], 0.030, 0.55, Vector3.RIGHT)
		_lit(1.0)
		s.lock([Vector3(x * 1.05, 0.066, -0.17), Vector3(x * 1.35, 0.128, -0.28), Vector3(x * 1.6, 0.090, -0.45), Vector3(x * 1.7, -0.030, -0.61)], 0.012, 0.6, Vector3.RIGHT)
	s.ball(Vector3(0, 0.082, -0.03), Vector3(0.024, 0.016, 0.030), 8, 5)
	s.paint(DARK, Sculpt.METAL)
	for i in 4:
		s.ball(Vector3((i - 1.5) * 0.037, 0.016, -0.166), Vector3(0.021, 0.034, 0.036), 10, 7)
		s.ball(Vector3((i - 1.5) * 0.036, -0.028, -0.172), Vector3(0.020, 0.032, 0.028), 10, 7)
	s.tube([Vector3(-0.076 * side, -0.020, -0.125), Vector3(-0.060 * side, -0.046, -0.180), Vector3(0.004 * side, -0.050, -0.196)], [0.018, 0.020, 0.015], 8)


## Brass cylinders with a ram that stands ready to fire, gears turning at the wrist.
func make_piledrivers(side: float) -> void:
	s.paint(main, Sculpt.METAL).cloth(Sculpt.Weave.CLOCKWORK, 0.24)
	s.loft_z([[-0.12, 0.112, 0.112], [-0.10, 0.122, 0.122], [0.08, 0.122, 0.122], [0.13, 0.100, 0.100], [0.21, 0.084, 0.084]], 16)
	_gold()
	for z: float in [-0.10, 0.07]:
		s.loft_z([[z - 0.016, 0.128, 0.128], [z, 0.134, 0.134], [z + 0.016, 0.128, 0.128]], 16)
	# The ram: a bright rod and a stepped hammer head.
	_steel()
	_bar(0.12, 0.30, 0.050, 12)
	s.paint(DARK.lightened(0.12), Sculpt.METAL)
	s.loft_z([[-0.42, 0.088, 0.088], [-0.40, 0.100, 0.100], [-0.30, 0.100, 0.100], [-0.28, 0.080, 0.080]], 12)
	_lit(1.0)
	s.loft_z([[-0.355, 0.103, 0.103], [-0.34, 0.105, 0.105], [-0.325, 0.103, 0.103]], 12)
	# Pistons along the top, a gauge on the side, and a gear.
	for x: float in [-0.052, 0.052]:
		_steel()
		s.tube([Vector3(x, 0.118, 0.13), Vector3(x, 0.132, -0.06), Vector3(x, 0.104, -0.27)], [0.014, 0.014, 0.012], 8)
		_gold()
		s.tube([Vector3(x, 0.122, 0.12), Vector3(x, 0.134, 0.0)], [0.022, 0.022], 8)
	_gold()
	s.move(Vector3(0.128 * side, 0, 0.0), Vector3(0, 0, 90))
	s.tube([Vector3(0, -0.012, 0), Vector3(0, 0.020, 0)], [0.058, 0.058], 12)
	for i in 8:
		var angle := TAU * i / 8.0
		s.box(Vector3(0.022, 0.026, 0.026), Vector3(sin(angle) * 0.066, 0.004, cos(angle) * 0.066), Vector3(0, rad_to_deg(angle), 0))
	_lit(0.9)
	s.ball(Vector3(0, -0.020 if side > 0.0 else 0.024, 0), Vector3(0.026, 0.010, 0.026), 10, 4)
	s.home()


## Swept shells of enamel with a turning ring of air round each fist.
func make_wind_gauntlets(side: float) -> void:
	s.paint(main)
	s.loft_z([[-0.06, 0.060, 0.056], [0.05, 0.066, 0.062], [0.22, 0.076, 0.070]], 12)
	_gold()
	s.loft_z([[-0.21, 0.060, 0.050], [-0.14, 0.078, 0.066], [-0.04, 0.080, 0.070], [0.03, 0.074, 0.068]], 12)
	s.paint(main.lightened(0.18), Sculpt.METAL)
	for i in 3:
		var lift := 0.074 + i * 0.012
		_plate([[-0.16 - i * 0.03, lift - 0.02], [-0.02, lift + 0.010], [0.12 + i * 0.05, lift + 0.055 + i * 0.030], [0.04, lift - 0.005]], 0.050 - i * 0.012, 0.5)
	_lit(1.0)
	for k in 3:
		var points: Array = []
		var radii: Array = []
		for i in 13:
			var angle := TAU * k / 3.0 + i / 12.0 * 2.4
			var wide := 0.150 + 0.030 * i / 12.0
			points.append(Vector3(sin(angle) * wide * side, cos(angle) * wide, -0.10 - 0.09 * i / 12.0))
			radii.append(0.013 * sin(PI * (i + 0.6) / 13.2))
		s.tube(points, radii, 6)
	s.ball(Vector3(0, 0.074, -0.10), Vector3(0.022, 0.016, 0.022), 8, 5)


## The held handle of a nunchaku: one lacquered rod, gripped near its foot. The chain carries
## the second handle at its far end, so the weapon is two handles and a cord, never three.
func make_nunchaku(_side: float) -> void:
	_rod(-0.16, 0.27)


func _rod(from: float, to: float) -> void:
	s.paint(main, Sculpt.METAL)
	_bar(from, to, 0.027, 10)
	_gold()
	for z: float in [from + 0.025, to - 0.025]:
		s.loft_z([[-z - 0.030, 0.030, 0.030], [-z - 0.022, 0.036, 0.036], [-z + 0.022, 0.036, 0.036], [-z + 0.030, 0.030, 0.030]], 10)
	# A dragon wound round the lacquer.
	var points: Array = []
	var radii: Array = []
	for i in 17:
		var t := i / 16.0
		var angle := t * TAU * 1.6
		points.append(Vector3(sin(angle) * 0.031, cos(angle) * 0.031, -lerpf(from + 0.06, to - 0.06, t)))
		radii.append(0.010 * sin(PI * (0.12 + 0.86 * t)) + 0.002)
	s.tube(points, radii, 6)
	_lit(1.0)
	s.loft_z([[-to - 0.004, 0.024, 0.024], [-to + 0.004, 0.031, 0.031]], 10)


func piece_rod(_turn: int) -> void:
	_rod(0.0, 0.44)


func _loop(length: float, wide: float, wire: float, turn: int) -> void:
	s.place = Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5 * turn)), Vector3.ZERO)
	var points: Array = []
	var radii: Array = []
	for i in 13:
		var angle := TAU * i / 12.0
		points.append(Vector3(sin(angle) * wide, 0, -length * 0.5 + cos(angle) * length * 0.62))
		radii.append(wire)
	s.tube(points, radii, 6, 1.0, Vector3.UP)
	s.home()


func piece_link(turn: int) -> void:
	_gold()
	_loop(0.09, 0.018, 0.007, turn)
	_loop(0.05, 0.016, 0.006, turn + 1)


func piece_heavy_link(turn: int) -> void:
	_steel(STEEL.darkened(0.30))
	_loop(0.13, 0.038, 0.014, turn)


## A leather-bound haft with an iron collar.
func make_chain_flail(_side: float) -> void:
	_wrap_grip(-0.18, 0.12, 0.023)
	_steel(STEEL.darkened(0.25))
	s.loft_z([[-0.25, 0.018, 0.018], [-0.22, 0.034, 0.034], [-0.14, 0.036, 0.036], [-0.11, 0.028, 0.028]], 10)
	_gold()
	for z: float in [-0.215, -0.145]:
		s.loft_z([[z - 0.010, 0.036, 0.036], [z, 0.042, 0.042], [z + 0.010, 0.036, 0.036]], 10)
	s.ball(Vector3(0, 0, 0.20), Vector3(0.030, 0.030, 0.026), 10, 6)


## A spiked weight with embers in its seams.
func piece_star(_turn: int) -> void:
	_steel(STEEL.darkened(0.30))
	s.ball(Vector3(0, 0, -0.13), Vector3(0.082, 0.082, 0.082), 14, 9)
	_gold()
	s.loft_z([[-0.142, 0.083, 0.083], [-0.13, 0.090, 0.090], [-0.118, 0.083, 0.083]], 14)
	_lit(1.0)
	for i in 10:
		var pitch := asin(1.0 - 2.0 * (i + 0.5) / 10.0)
		var out := Vector3(sin(i * 2.4) * cos(pitch), cos(i * 2.4) * cos(pitch), sin(pitch))
		s.ball(Vector3(0, 0, -0.13) + out * 0.076, Vector3(0.022, 0.022, 0.022), 8, 5)
	_steel()
	for i in 10:
		var pitch := asin(1.0 - 2.0 * (i + 0.5) / 10.0)
		var out := Vector3(sin(i * 2.4) * cos(pitch), cos(i * 2.4) * cos(pitch), sin(pitch))
		s.tube([Vector3(0, 0, -0.13) + out * 0.070, Vector3(0, 0, -0.13) + out * 0.155], [0.022, 0.001], 6)


## A short baton with a hook and a ribbon, from which the severed plait hangs.
func make_braid_flail(_side: float) -> void:
	_wrap_grip(-0.16, 0.16, 0.021)
	_gold()
	s.ball(Vector3(0, 0, 0.18), Vector3(0.030, 0.030, 0.026), 10, 6)
	s.loft_z([[-0.25, 0.014, 0.014], [-0.22, 0.030, 0.030], [-0.18, 0.038, 0.038], [-0.15, 0.026, 0.026]], 10)
	_lit(0.9)
	s.ball(Vector3(0, 0, -0.20), Vector3(0.026, 0.026, 0.018), 8, 5)
	s.paint(main)
	for x: float in [-1.0, 1.0]:
		s.lock([Vector3(0, 0, 0.19), Vector3(0.05 * x, -0.09, 0.24), Vector3(0.03 * x, -0.24, 0.22), Vector3(0.09 * x, -0.38, 0.26)], 0.024, 0.25, Vector3.RIGHT)


## One turn of a braid spun from gold wire, with a bright clasp on every other one.
func piece_plait(turn: int) -> void:
	s.blend(metal.lightened(0.12), metal.darkened(0.12), Sculpt.HAIR)
	for x: float in [-1.0, 1.0]:
		s.lock([Vector3(0.016 * x, 0, 0.02), Vector3(0.036 * x, 0.004, -0.045), Vector3(-0.004 * x, 0, -0.135)], 0.030, 0.7, Vector3.UP, 0.35)
	if turn == 1:
		_lit(0.8)
		s.loft_z([[-0.070, 0.030, 0.026], [-0.058, 0.034, 0.030], [-0.046, 0.030, 0.026]], 8)


## The weight: a little iron tower, burning in its windows.
func piece_spire(_turn: int) -> void:
	_steel(STEEL.darkened(0.42))
	s.loft_z([[-0.30, 0.004, 0.004], [-0.20, 0.062, 0.062], [-0.195, 0.080, 0.080], [-0.18, 0.080, 0.080], [-0.175, 0.066, 0.066], [-0.04, 0.082, 0.082], [0.0, 0.040, 0.040]], 8)
	_gold()
	s.loft_z([[-0.195, 0.084, 0.084], [-0.185, 0.090, 0.090], [-0.175, 0.084, 0.084]], 8)
	for i in 4:
		var angle := TAU * i / 4.0
		var out := Vector3(sin(angle), cos(angle), 0)
		s.lock([out * 0.072 + Vector3(0, 0, -0.17), out * 0.135 + Vector3(0, 0, -0.20), out * 0.165 + Vector3(0, 0, -0.27)], 0.022, 0.8, out)
	_lit(1.0)
	for i in 4:
		var angle := TAU * (i + 0.5) / 4.0
		s.box(Vector3(0.030, 0.012, 0.070), Vector3(sin(angle) * 0.068, cos(angle) * 0.068, -0.10), Vector3(0, 0, -rad_to_deg(angle)))


func make_anchor_chain(_side: float) -> void:
	s.paint(main)
	s.loft_z([[-0.07, 0.050, 0.046], [0.04, 0.056, 0.050], [0.10, 0.050, 0.046]], 10)
	_steel(STEEL.darkened(0.30))
	for i in 3:
		s.loft_z([[-0.05 + i * 0.05, 0.062, 0.058], [-0.035 + i * 0.05, 0.068, 0.064], [-0.02 + i * 0.05, 0.062, 0.058]], 10)


func piece_anchor(_turn: int) -> void:
	_steel(STEEL.darkened(0.22))
	s.tube([Vector3(0, 0, 0), Vector3(0, 0, -0.34)], [0.030, 0.034], 8, 1.0, Vector3.UP)
	s.box(Vector3(0.24, 0.036, 0.036), Vector3(0, 0, -0.07))
	for x: float in [-1.0, 1.0]:
		s.tube([Vector3(0, 0, -0.38), Vector3(0.09 * x, 0, -0.37), Vector3(0.18 * x, 0, -0.30), Vector3(0.215 * x, 0, -0.20)], [0.040, 0.036, 0.028, 0.020], 8, 1.0, Vector3.UP)
		s.lock([Vector3(0.155 * x, 0, -0.26), Vector3(0.205 * x, 0, -0.18), Vector3(0.235 * x, 0, -0.09)], 0.050, 0.5, Vector3.UP)
	_gold()
	s.ball(Vector3(0, 0, -0.40), Vector3(0.050, 0.044, 0.036), 10, 6)
	_lit(1.0)
	s.box(Vector3(0.040, 0.072, 0.13), Vector3(0, 0, -0.21), Vector3.ZERO, 0.7)


## A dragon's jaws hold the blade; its mane streams back along the shaft.
func make_lance(_side: float) -> void:
	s.paint(main.darkened(0.25), Sculpt.METAL)
	_bar(-0.78, 1.18, 0.021, 10)
	_wrap_grip(-0.16, 0.16, 0.026)
	_gold()
	for z: float in [-0.76, -0.42, 0.42, 0.78]:
		s.loft_z([[-z - 0.022, 0.024, 0.024], [-z, 0.032, 0.032], [-z + 0.022, 0.024, 0.024]], 10)
	s.loft_z([[0.88, 0.004, 0.004], [0.80, 0.026, 0.026], [0.76, 0.024, 0.024]], 8)
	# The head: brow, snout and lower jaw opening round the blade.
	s.loft_z([[-1.10, 0.030, 0.030], [-1.18, 0.052, 0.056], [-1.26, 0.046, 0.052], [-1.30, 0.036, 0.036]], 10)
	s.lock([Vector3(0, 0.030, -1.18), Vector3(0, 0.070, -1.28), Vector3(0, 0.046, -1.42)], 0.040, 0.6, Vector3.UP)
	s.lock([Vector3(0, -0.030, -1.18), Vector3(0, -0.074, -1.27), Vector3(0, -0.060, -1.38)], 0.034, 0.6, Vector3.UP)
	for x: float in [-1.0, 1.0]:
		s.lock([Vector3(0.030 * x, 0.045, -1.17), Vector3(0.066 * x, 0.110, -1.08), Vector3(0.060 * x, 0.170, -0.94)], 0.018, 0.8, Vector3.RIGHT)
	_lit(1.0)
	for x: float in [-1.0, 1.0]:
		s.ball(Vector3(0.038 * x, 0.038, -1.24), Vector3(0.010, 0.010, 0.014), 6, 4)
	_steel(Color("cfe6dc"))
	_plate([[1.28, 0.026], [1.40, 0.070], [1.58, 0.058], [1.84, 0.0], [1.58, -0.058], [1.40, -0.070], [1.28, -0.026]], 0.026)
	_lit(0.9)
	_plate([[1.34, 0.012], [1.46, 0.030], [1.74, 0.0], [1.46, -0.030], [1.34, -0.012]], 0.032)
	s.blend(main, glow, Sculpt.HAIR)
	for i in 5:
		var angle := TAU * i / 5.0
		var out := Vector3(sin(angle), cos(angle), 0)
		s.lock([out * 0.034 + Vector3(0, 0, -1.12), out * 0.088 + Vector3(0, -0.02, -1.02), out * 0.070 + Vector3(0, -0.10, -0.86)], 0.032, 0.45, out)


## A broad leaf blade between two folded wings.
func make_spear(_side: float) -> void:
	s.paint(WOOD.darkened(0.1))
	_bar(-0.70, 1.12, 0.021, 10)
	_wrap_grip(-0.15, 0.15, 0.026)
	_gold()
	s.loft_z([[0.78, 0.004, 0.004], [0.70, 0.026, 0.026]], 8)
	s.loft_z([[-1.06, 0.026, 0.026], [-1.12, 0.044, 0.040], [-1.20, 0.030, 0.034]], 10)
	for up: float in [1.0, -1.0]:
		_plate([[1.10, 0.02 * up], [1.06, 0.12 * up], [1.16, 0.10 * up], [1.12, 0.19 * up], [1.30, 0.13 * up], [1.22, 0.02 * up]], 0.022)
	_steel()
	_plate([[1.18, 0.024], [1.32, 0.062], [1.48, 0.052], [1.72, 0.0], [1.48, -0.052], [1.32, -0.062], [1.18, -0.024]], 0.028)
	_lit()
	_plate([[1.24, 0.008], [1.38, 0.020], [1.62, 0.0], [1.38, -0.020], [1.24, -0.008]], 0.034)
	s.paint(main)
	for x: float in [-1.0, 1.0]:
		s.lock([Vector3(0, -0.02, -1.04), Vector3(0.05 * x, -0.13, -0.98), Vector3(0.02 * x, -0.30, -1.00)], 0.030, 0.4, Vector3.RIGHT)


## Right hand: cup-hilted rapier. Left hand: flintlock pistol.
func make_rapier_flintlock(side: float) -> void:
	if side < 0.0:
		_flintlock()
		return
	_wrap_grip(-0.09, 0.08, 0.017)
	_gold()
	s.tube([Vector3(0, 0, -0.06), Vector3(0, 0, -0.10), Vector3(0, 0, -0.125)], [0.078, 0.062, 0.020], 12, 1.0, Vector3.UP)
	s.tube([Vector3(0, -0.055, -0.07), Vector3(0, -0.080, 0.02), Vector3(0, 0, 0.10)], [0.008, 0.008, 0.008], 6)
	s.box(Vector3(0.018, 0.20, 0.018), Vector3(0, 0, -0.105))
	s.ball(Vector3(0, 0, 0.115), Vector3(0.024, 0.024, 0.024), 8, 5)
	_steel()
	s.tube([Vector3(0, 0, -0.12), Vector3(0, 0, -0.80), Vector3(0, 0, -1.12)], [0.013, 0.010, 0.002], 6, 1.0, Vector3.UP)
	_lit(0.8)
	s.tube([Vector3(0.022, 0, -0.14), Vector3(-0.022, 0, -0.22), Vector3(0.018, 0, -0.30), Vector3(0, 0, -0.38)], [0.007, 0.007, 0.006, 0.003], 5)


func _flintlock() -> void:
	s.paint(WOOD.lightened(0.05))
	_plate([[-0.06, -0.115], [0.0, -0.13], [0.045, -0.020], [0.30, -0.012], [0.32, 0.018], [0.02, 0.030], [-0.030, -0.010]], 0.036)
	_steel(Color("9aa4b5"))
	s.tube([Vector3(0, 0.032, 0.0), Vector3(0, 0.032, -0.34), Vector3(0, 0.032, -0.39)], [0.019, 0.017, 0.026], 8, 1.0, Vector3.UP)
	_gold()
	s.ball(Vector3(0, -0.128, 0.032), Vector3(0.026, 0.020, 0.040), 8, 4)
	s.tube([Vector3(0, -0.018, -0.055), Vector3(0, -0.062, -0.085), Vector3(0, -0.018, -0.125)], [0.006, 0.006, 0.006], 5)
	_plate([[-0.020, 0.040], [-0.045, 0.095], [-0.010, 0.080], [0.020, 0.045]], 0.018)
	_lit(1.0)
	s.box(Vector3(0.046, 0.016, 0.050), Vector3(0, 0.020, -0.045))


# --- Guns, bows and cards ----------------------------------------------------

func make_pistols(side: float) -> void:
	var tone := main if side > 0.0 else metal
	s.paint(DARK, Sculpt.METAL)
	_plate([[-0.055, -0.125], [0.010, -0.135], [0.050, -0.020], [0.13, -0.020], [0.13, 0.030], [-0.040, 0.030]], 0.036)
	_steel(Color("c4ccda") if side > 0.0 else Color("565064"))
	s.box(Vector3(0.044, 0.056, 0.36), Vector3(0, 0.046, -0.185))
	s.paint(tone, Sculpt.METAL)
	s.box(Vector3(0.050, 0.020, 0.20), Vector3(0, 0.010, -0.20))
	_plate([[0.30, 0.070], [0.40, 0.076], [0.42, 0.020], [0.32, -0.020], [0.26, 0.010]], 0.030)
	_gold()
	s.tube([Vector3(0, -0.015, -0.060), Vector3(0, -0.060, -0.090), Vector3(0, -0.015, -0.125)], [0.006, 0.006, 0.006], 5)
	_lit(1.0)
	s.box(Vector3(0.050, 0.012, 0.17), Vector3(0, 0.046, -0.21))


## A long rifle bored like a flute: finger holes, keys and a bell muzzle.
func make_rifle(_side: float) -> void:
	s.paint(WOOD)
	_plate([[-0.42, -0.105], [-0.40, 0.030], [-0.10, 0.034], [0.22, 0.026], [0.24, -0.020], [0.04, -0.026], [0.0, -0.105], [-0.05, -0.100], [-0.06, -0.030], [-0.22, -0.055]], 0.044)
	_steel(Color("bcc6d6"))
	s.tube([Vector3(0, 0.042, 0.06), Vector3(0, 0.042, -0.92)], [0.026, 0.022], 10, 1.0, Vector3.UP)
	_gold()
	s.tube([Vector3(0, 0.042, -0.90), Vector3(0, 0.042, -0.98), Vector3(0, 0.042, -1.05)], [0.026, 0.034, 0.062], 12, 1.0, Vector3.UP)
	for z: float in [0.10, 0.30, 0.56, 0.80]:
		s.tube([Vector3(0, 0.042, -z), Vector3(0, 0.042, -z - 0.022)], [0.032, 0.032], 10, 1.0, Vector3.UP)
	s.tube([Vector3(0, -0.018, -0.06), Vector3(0, -0.062, -0.09), Vector3(0, -0.018, -0.13)], [0.006, 0.006, 0.006], 5)
	for i in 5:
		s.box(Vector3(0.018, 0.010, 0.040), Vector3(0.022, 0.070, -0.36 - i * 0.085))
	_lit(1.0)
	for i in 5:
		s.ball(Vector3(0, 0.068, -0.38 - i * 0.085), Vector3(0.011, 0.008, 0.014), 6, 4)
	s.paint(main)
	s.lock([Vector3(0, -0.02, -0.28), Vector3(0.01, -0.13, -0.22), Vector3(0, -0.24, -0.28)], 0.028, 0.5, Vector3.RIGHT)


func make_bow(_side: float) -> void:
	_wrap_grip(0.0, 0.001, 0.02)
	s.paint(main, Sculpt.METAL)
	for up: float in [1.0, -1.0]:
		s.tube([Vector3(0, 0, -0.03), Vector3(0, 0.20 * up, -0.07), Vector3(0, 0.44 * up, 0.0), Vector3(0, 0.60 * up, 0.16), Vector3(0, 0.66 * up, 0.12)], [0.026, 0.024, 0.018, 0.012, 0.004], 8)
		_gold()
		_plate([[0.02, 0.08 * up], [0.12, 0.20 * up], [0.07, 0.24 * up], [0.04, 0.34 * up], [0.0, 0.18 * up]], 0.026)
		s.paint(main, Sculpt.METAL)
	_lit(1.0)
	s.tube([Vector3(0, 0.60, 0.16), Vector3(0, 0, 0.16), Vector3(0, -0.60, 0.16)], [0.004, 0.004, 0.004], 4)
	s.ball(Vector3(0, 0, -0.055), Vector3(0.022, 0.034, 0.022), 8, 5)


## A fan of oversized playing cards, edges sharpened.
func make_cards(side: float) -> void:
	for i in 5:
		var angle := (i - 2) * 17.0
		s.move(Vector3(0, 0.0, 0), Vector3(0, angle, 0))
		s.paint(Color("fbf6ec"), Sculpt.CLOTH, 0.12)
		s.box(Vector3(0.105, 0.010, 0.165), Vector3(0, 0.009 * i, -0.21))
		s.paint(main if (i + int(side > 0.0)) % 2 == 0 else DARK, Sculpt.CLOTH, 0.1, 0.0)
		s.box(Vector3(0.044, 0.013, 0.044), Vector3(0, 0.009 * i, -0.21), Vector3(0, 45, 0))
		s.box(Vector3(0.018, 0.013, 0.018), Vector3(-0.034, 0.009 * i, -0.272), Vector3(0, 45, 0))
	s.home()


# --- Catalysts ---------------------------------------------------------------

## Sceptre with a floating crystal inside a broken crown.
func make_staff(_side: float) -> void:
	s.paint(main.lerp(STEEL, 0.35), Sculpt.METAL)
	_bar(-0.66, 1.04, 0.019)
	_wrap_grip(-0.13, 0.13, 0.024)
	_gold()
	s.tube([Vector3(0, 0, -1.00), Vector3(0, 0, -1.06), Vector3(0, 0, -1.11)], [0.024, 0.052, 0.030], 8, 1.0, Vector3.UP)
	for i in 4:
		s.move(Vector3.ZERO, Vector3(0, 0, i * 90.0 + 45.0))
		_gold()
		s.tube([Vector3(0, 0.02, -1.08), Vector3(0, 0.125, -1.16), Vector3(0, 0.140, -1.30), Vector3(0, 0.070, -1.46)], [0.017, 0.016, 0.013, 0.003], 6)
	s.home()
	s.paint(glow.lerp(Color.WHITE, 0.35), Sculpt.METAL, 0.8)
	s.tube([Vector3(0, 0, -1.13), Vector3(0, 0, -1.25), Vector3(0, 0, -1.45)], [0.004, 0.062, 0.003], 6, 1.0, Vector3.UP)
	_lit(0.5)
	s.tube([Vector3(0, 0, 0.66), Vector3(0, 0, 0.72), Vector3(0, 0, 0.80)], [0.010, 0.026, 0.002], 6, 1.0, Vector3.UP)


## An ornate hand mirror; the glass faces sideways so it flashes during casts.
func make_mirror(_side: float) -> void:
	_wrap_grip(-0.15, 0.12, 0.020)
	_gold()
	s.tube([Vector3(0, 0, -0.12), Vector3(0, 0, -0.17), Vector3(0, 0, -0.20)], [0.018, 0.034, 0.016], 8, 1.0, Vector3.UP)
	var rim: Array = []
	var glass: Array = []
	for i in 20:
		var a := TAU * i / 20.0
		var swell := 1.0 + 0.055 * cos(a * 5.0)
		rim.append([0.42 - cos(a) * 0.225 * swell, sin(a) * 0.180 * swell])
		glass.append([0.42 - cos(a) * 0.180, sin(a) * 0.138])
	_plate(rim, 0.036)
	s.paint(glow.lerp(Color("e9f3ff"), 0.35), Sculpt.METAL, 0.45)
	_plate(glass, 0.046)
	_gold()
	for up: float in [1.0, -1.0]:
		_plate([[0.30, 0.17 * up], [0.20, 0.27 * up], [0.36, 0.215 * up], [0.40, 0.295 * up], [0.48, 0.185 * up]], 0.026)
	_plate([[0.62, 0.05], [0.76, 0.0], [0.62, -0.05]], 0.030)
	s.paint(main, Sculpt.METAL, 0.5)
	s.ball(Vector3(0, 0, -0.655), Vector3(0.028, 0.026, 0.026), 8, 5)


## Crook with a caged lantern swinging from it.
func make_lantern(_side: float) -> void:
	_wrap_grip(-0.14, 0.12, 0.020)
	s.paint(main.lerp(STEEL, 0.25), Sculpt.METAL)
	s.tube([Vector3(0, 0, -0.10), Vector3(0, 0.01, -0.46), Vector3(0, -0.03, -0.62), Vector3(0, -0.13, -0.64), Vector3(0, -0.16, -0.58)], [0.018, 0.017, 0.016, 0.013, 0.006], 8)
	s.move(Vector3(0, -0.29, -0.60))
	_gold()
	s.loft([[0.095, 0.100, 0.100], [0.125, 0.060, 0.060], [0.150, 0.014, 0.014]], 6)
	s.loft([[-0.125, 0.050, 0.050], [-0.100, 0.092, 0.092], [-0.085, 0.092, 0.092]], 6)
	for i in 6:
		var a := TAU * i / 6.0
		s.tube([Vector3(sin(a) * 0.088, -0.09, cos(a) * 0.088), Vector3(sin(a) * 0.096, 0.10, cos(a) * 0.096)], [0.008, 0.008], 4)
	s.paint(glow.lerp(Color.WHITE, 0.35), Sculpt.CLOTH, 1.0, 0.0)
	s.loft([[-0.085, 0.050, 0.050], [0.0, 0.074, 0.074], [0.090, 0.046, 0.046]], 8)
	s.home()


func make_fan(_side: float) -> void:
	for i in 7:
		s.move(Vector3.ZERO, Vector3(0, -51.0 + i * 17.0, 0))
		s.paint(main if i % 2 == 0 else main.lightened(0.35))
		s.box(Vector3(0.150, 0.010, 0.36), Vector3(0, 0.006 * i, -0.44), Vector3.ZERO)
		_gold()
		s.box(Vector3(0.018, 0.018, 0.60), Vector3(0, 0.006 * i, -0.34))
		_lit(0.7)
		s.box(Vector3(0.150, 0.014, 0.030), Vector3(0, 0.006 * i, -0.63))
	s.home()


# --- Floating props ----------------------------------------------------------

func float_cards() -> void:
	s.paint(Color("fbf6ec"), Sculpt.CLOTH, 0.2)
	s.box(Vector3(0.150, 0.220, 0.010))
	s.paint(main, Sculpt.CLOTH, 0.2, 0.0)
	s.box(Vector3(0.060, 0.060, 0.014), Vector3.ZERO, Vector3(0, 0, 45))


func float_ice() -> void:
	s.paint(glow.lerp(Color.WHITE, 0.5), Sculpt.METAL, 0.45)
	s.tube([Vector3(0, -0.20, 0), Vector3(0, 0.02, 0), Vector3(0, 0.26, 0)], [0.002, 0.042, 0.002], 5)


func float_glass() -> void:
	s.paint(glow.lerp(Color.WHITE, 0.4), Sculpt.METAL, 0.35)
	s.box(Vector3(0.080, 0.150, 0.014), Vector3.ZERO, Vector3(0, 0, 22), 0.25)


func float_notes() -> void:
	_lit(1.0)
	s.ball(Vector3(0, -0.06, 0), Vector3(0.042, 0.030, 0.018), 8, 5)
	s.box(Vector3(0.012, 0.150, 0.012), Vector3(0.036, 0.020, 0))
	s.box(Vector3(0.060, 0.030, 0.012), Vector3(0.060, 0.080, 0), Vector3(0, 0, -28))


func float_embers() -> void:
	_lit(1.2)
	s.tube([Vector3(0, -0.06, 0), Vector3(0, 0.0, 0), Vector3(0.012, 0.11, 0)], [0.004, 0.038, 0.002], 6)


func float_petals() -> void:
	s.paint(glow.lerp(Color.WHITE, 0.25), Sculpt.CLOTH, 0.4)
	s.ball(Vector3.ZERO, Vector3(0.030, 0.058, 0.010), 7, 4)


static func floater(kind: StringName, tone: Color, light: Color) -> ArrayMesh:
	var key := "float:%s:%s:%s" % [kind, tone.to_html(), light.to_html()]
	if not _meshes.has(key):
		var forge := WeaponForge.new()
		forge.main = tone
		forge.metal = Color("d9b25a")
		forge.glow = light
		forge.call("float_" + String(kind))
		_meshes[key] = forge.s.bake()
	return _meshes[key]
