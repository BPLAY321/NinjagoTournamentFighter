class_name AnimeHair
extends AnimeFigure
## Hairstyles, built in three layers so every fighter reads the same way from any angle:
##
##   1. a smooth, form-fitting scalp dome that wraps the skull with no bald gaps,
##   2. a fringe and cheek locks that sweep across the brow and frame the face,
##   3. a back layer: a clean mass of hair, or one of the named silhouettes (tail, twin tails,
##      plait, bob, spikes, mane...).
##
## Every strand is swept along a Catmull-Rom spline with a rounded cross-section (Sculpt.CRESCENT,
## DIAMOND or DOME) and smooth vertex normals, so nothing is a faceted box and nothing ends in a
## square edge. Everything here is generated in head space and weighted to head bones only, so no
## hair is ever attached to the torso: the rig puts the lot under its HeadHairAnchor.
##
## A style is named in FighterLook.hair ("cap" is the dome, then a fringe, then a back layer).

## Hats that leave no room for hair on the crown.
const HATS: Array[String] = ["hood", "tricorn", "top_hat", "straw_hat", "head_wrap", "headband"]
## Fringes, in the order they are checked.
const FRINGES: Array[String] = ["bangs", "sweep", "parted", "blunt", "mane", "flame", "clusters", "slick"]
## Back layers.
const BACKS: Array[String] = [
	"long", "wavy", "braid", "ponytail", "high_tail", "twin_tails", "bun", "topknot", "bob", "short", "spikes", "mane", "flame", "clusters",
]


# --- Shared building blocks ---------------------------------------------------

## Hair colour for whatever comes next.
func _hair() -> void:
	_on_head().blend(look.hair_color.darkened(0.10), look.hair_tip, Sculpt.HAIR)


## A darker pass, for the hair that sits under other hair.
func _under() -> void:
	_on_head().blend(look.hair_color.darkened(0.30), look.hair_tip.darkened(0.18), Sculpt.HAIR)


## Point on a shell around the skull: turn 0 is the face, 180 the back; lift 90 is the crown.
func _scalp(turn: float, lift: float, out: float = 1.0) -> Vector3:
	var yaw := deg_to_rad(turn)
	var pitch := deg_to_rad(lift)
	return Vector3(sin(yaw) * cos(pitch) * 0.180, 0.010 + sin(pitch) * 0.206, 0.012 - cos(yaw) * cos(pitch) * 0.191) * out


func _outward(turn: float) -> Vector3:
	return Vector3(sin(deg_to_rad(turn)), 0, -cos(deg_to_rad(turn)))


## The bones a lock at this side of the head hangs from: fringe, temple or the long hair chain.
func _swing(turn: float) -> Array:
	var side := wrapf(turn, -180.0, 180.0)
	if absf(side) < 46.0:
		return [Bone.HEAD, Bone.FRINGE]
	if absf(side) < 98.0:
		return [Bone.HEAD, Bone.LOCK_R if side > 0.0 else Bone.LOCK_L]
	return [Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP]


func _turn_of(point: Vector3) -> float:
	return rad_to_deg(atan2(point.x, -point.z))


# --- Layer 1: the dome --------------------------------------------------------

## The scalp: a smooth cap that follows the skull from the crown down to the hairline, folded
## under at the rim so its edge has thickness instead of being a painted line.
func _dome(inset: float = 1.0) -> void:
	_hair()
	s.outline = 0.6
	var rows := 11
	var columns := 30
	var grid: Array[PackedVector3Array] = []
	for r in rows:
		var t := float(r) / (rows - 1)
		var row := PackedVector3Array()
		for c in columns:
			var turn := 360.0 * c / columns
			# Lower at the back and sides than at the hairline, so ears and nape stay free.
			var front := pow(maxf(0.0, cos(deg_to_rad(turn))), 0.75)
			var rim := lerpf(-54.0, -30.0, front)
			var lift := lerpf(88.0, rim, pow(t, 0.82))
			var swell := lerpf(1.008, 1.062, pow(t, 1.4))
			row.append(_scalp(turn, lift, swell * inset))
		grid.append(row)
	# Two rows that fold back under the rim: the edge of the hair has a thickness.
	for k in 2:
		var row := PackedVector3Array()
		for c in columns:
			var turn := 360.0 * c / columns
			var front := pow(maxf(0.0, cos(deg_to_rad(turn))), 0.75)
			var rim := lerpf(-54.0, -30.0, front)
			row.append(_scalp(turn, rim + 3.0 + k * 7.0, lerpf(1.062, 0.995, (k + 1) / 2.0) * inset))
		grid.append(row)
	s.surface(grid, true, false, false)


## Short strands hanging from the rim of the dome, so the nape never shows skin through the hair.
func _nape(drop: float = 0.10) -> void:
	_under()
	s.outline = 0.4
	for i in 9:
		var turn := lerpf(104.0, 256.0, i / 8.0)
		var middle := 1.0 - absf(turn - 180.0) / 80.0
		s.along([Bone.HEAD, Bone.HAIR])
		s.sweep([
			_scalp(turn, -6.0, 1.04),
			_scalp(turn, -22.0, 1.06),
			Vector3(_scalp(turn, -34.0, 0.99).x, -drop * (0.7 + 0.3 * middle), _scalp(turn, -34.0, 1.02).z),
		], Sculpt.DOME, 0.036, 0.020, _outward(turn), 0.45, 8)


# --- Layer 2: fringe and cheek locks -----------------------------------------

## One lock of the fringe: from the parting over the brow, hugging the skull, to `below` the
## middle of the head. `across` lets the tip drift sideways, which is what gives a sweep its flow.
func _brow_lock(from: float, to: float, below: float, width: float, out: float = 1.06, across: float = 0.0) -> void:
	var path: Array = []
	var steps := 4
	for i in steps:
		var t := float(i) / (steps - 1)
		var turn := lerpf(from, to, t)
		var lift := lerpf(78.0, 16.0, pow(t, 0.85))
		var swell := lerpf(1.01, out, pow(t, 0.7))
		var at: Vector3 = _scalp(turn, lift, swell)
		at.x += across * t * t
		path.append(at)
	var tip := _scalp(to, 0.0, out)
	tip.y = -below
	tip.x += across
	path.append(tip)
	s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
	s.sweep(path, Sculpt.CRESCENT, width, width * 0.62, _outward(to), 0.22)


## Straight fringe with a soft gap over the nose: seven locks of different widths, each curved
## rather than poking out.
func _fringe_bangs() -> void:
	_hair()
	var locks: Array = [
		[-58.0, -60.0, 0.062, 0.052, 0.010], [-34.0, -40.0, 0.030, 0.038, 0.004],
		[-14.0, -20.0, 0.018, 0.030, 0.002], [3.0, 1.0, 0.050, 0.048, 0.000],
		[19.0, 21.0, 0.016, 0.030, -0.002], [37.0, 40.0, 0.030, 0.038, -0.004],
		[57.0, 62.0, 0.058, 0.050, -0.010],
	]
	for lock: Array in locks:
		_brow_lock(lock[0], lock[1], lock[2], lock[3], 1.07, lock[4])
	_under()
	for lock: Array in [[-8.0, -10.0, 0.042, 0.020], [29.0, 30.0, 0.042, 0.020], [-43.0, -47.0, 0.050, 0.022]]:
		_brow_lock(lock[0], lock[1], lock[2], lock[3], 1.10, 0.0)
	_cheeks(0.20)


## Fringe swept to one side, longer over one eye.
func _fringe_sweep() -> void:
	_hair()
	var locks: Array = [
		[46.0, 60.0, 0.072, 0.054, -0.004], [42.0, 40.0, 0.018, 0.040, -0.002],
		[38.0, 18.0, 0.004, 0.044, 0.0], [34.0, -3.0, 0.014, 0.046, 0.0],
		[30.0, -24.0, 0.042, 0.048, 0.002], [26.0, -44.0, 0.076, 0.050, 0.004],
		[18.0, -62.0, 0.098, 0.046, 0.006],
	]
	for lock: Array in locks:
		_brow_lock(lock[0], lock[1], lock[2], lock[3], 1.08, lock[4])
	_under()
	for lock: Array in [[36.0, 8.0, 0.038, 0.022], [30.0, -14.0, 0.056, 0.022]]:
		_brow_lock(lock[0], lock[1], lock[2], lock[3], 1.11, 0.0)
	_cheeks(0.19)


## Parted in the middle and drawn back to both sides.
func _fringe_parted() -> void:
	_hair()
	for side in _sides():
		var locks: Array = [
			[4.0, 22.0, -0.028, 0.044], [8.0, 38.0, 0.008, 0.046],
			[14.0, 54.0, 0.054, 0.048], [24.0, 68.0, 0.100, 0.044],
		]
		for lock: Array in locks:
			_brow_lock(lock[0] * side, lock[1] * side, lock[2], lock[3], 1.08, 0.0)
		_under()
		_brow_lock(3.0 * side, 13.0 * side, 0.046, 0.016, 1.11, 0.0)
	_cheeks(0.24)


## A fringe cut straight across, squared off at the brow.
func _fringe_blunt() -> void:
	_hair()
	for i in 8:
		var turn := -56.0 + i * 16.0
		var below := 0.012 - absf(turn) * 0.0004
		var path: Array = []
		for k in 4:
			var t := k / 3.0
			path.append(_scalp(turn, lerpf(80.0, 18.0, t), lerpf(1.005, 1.085, t)))
		var tip := _scalp(turn, 0.0, 1.085)
		tip.y = -below
		path.append(tip)
		s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
		s.sweep(path, Sculpt.CRESCENT, 0.040, 0.026, _outward(turn), 0.14, 12, 0.55)
	_under()
	_cheeks(0.26)


## A short, choppy fringe for styles that would otherwise leave the brow bare.
func _fringe_cropped() -> void:
	_hair()
	for i in 7:
		var turn := -54.0 + i * 18.0
		_brow_lock(turn * 0.8 + 8.0, turn, -0.038 + absf(turn) * 0.0010, 0.042, 1.07, 0.0)


## Ends swept up and back: the hair in front of the brow is combed away from the face.
func _fringe_slick() -> void:
	_hair()
	for i in 9:
		var turn := -64.0 + i * 16.0
		var side := signf(turn) if absf(turn) > 2.0 else 1.0
		var path: Array = []
		for k in 4:
			var t := k / 3.0
			path.append(_scalp(turn * lerpf(1.0, 1.25, t), lerpf(70.0, 34.0, t), lerpf(1.01, 1.10, t)))
		path.append(_scalp(turn * 1.3 + 12.0 * side, 6.0, 1.06))
		s.along([Bone.HEAD, Bone.HEAD])
		s.sweep(path, Sculpt.CRESCENT, 0.044, 0.026, _outward(turn), 0.30)
	_under()
	_cheeks(0.14)


## Locks in front of the ears, framing the cheeks.
func _cheeks(drop: float) -> void:
	_hair()
	for side in _sides():
		s.along([Bone.HEAD, Bone.LOCK_R if side > 0.0 else Bone.LOCK_L])
		for i in 2:
			var turn := (66.0 + i * 16.0) * side
			var path: Array = [
				_scalp(turn, 58.0, 1.01),
				_scalp(turn, 26.0, 1.06),
				_scalp(turn, -6.0, 1.04),
			]
			var tip := _scalp(turn, -8.0, 1.00)
			tip.y = -drop * (1.0 - i * 0.28)
			tip.x *= 0.96
			path.append(tip)
			s.sweep(path, Sculpt.CRESCENT, 0.032 + i * 0.004, 0.020, _outward(turn), 0.30)


# --- Layer 3: back hair -------------------------------------------------------

## The mass of hair behind the head, in one smooth sheet that closes the silhouette from the
## crown down to `drop` below the middle of the head.
func _back_mass(drop: float, flare: float = 1.06, spread: float = 22.0) -> void:
	_under()
	s.outline = 0.5
	s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
	var rows := 8
	var columns := 15
	var grid: Array[PackedVector3Array] = []
	for r in rows:
		var t := float(r) / (rows - 1)
		var row := PackedVector3Array()
		for c in columns:
			var k := float(c) / (columns - 1)
			var turn := lerpf(180.0 - 82.0 - spread * t, 180.0 + 82.0 + spread * t, k)
			var lift := lerpf(74.0, -18.0, minf(1.0, t * 2.4))
			var at := _scalp(turn, lift, lerpf(1.02, flare, t))
			# Below the skull the sheet falls: it hangs instead of following the neck inwards.
			var fall := clampf((t - 0.42) / 0.58, 0.0, 1.0)
			at.y = lerpf(at.y, -drop + 0.035 * absf(1.0 - 2.0 * k), fall)
			at.z = lerpf(at.z, at.z + 0.012, fall)
			row.append(at)
		grid.append(row)
	s.sheet(grid, 0.007)


## A single thick strand of the back layer, from the crown down and out.
func _back_lock(turn: float, drop: float, width: float, drift: float, lift: float = 62.0) -> void:
	var out := _outward(turn)
	var path: Array = [
		_scalp(turn, lift, 1.02),
		_scalp(turn, lift * 0.55, 1.08),
		_scalp(turn, 6.0, 1.10),
	]
	var middle := _scalp(turn, -10.0, 1.06)
	middle.y = -drop * 0.42
	middle += out * 0.014 + out.cross(Vector3.UP) * drift
	path.append(middle)
	var tip := _scalp(turn, -14.0, 1.02)
	tip.y = -drop
	tip += out * 0.026 + out.cross(Vector3.UP) * drift * 1.6
	path.append(tip)
	s.along(_swing(turn))
	s.sweep(path, Sculpt.CRESCENT, width, width * 0.55, out, 0.28, 14)


## Tail gathered behind the crown, held with a tie, falling in two sweeps.
func _tail(high: bool, length: float) -> void:
	var root := Vector3(0.0, 0.16 if high else 0.10, 0.145)
	var knot := Vector3(0.0, 0.175 if high else 0.120, 0.205)
	_hair()
	for i in 9:
		var spread := (i - 4) / 4.0
		var path: Array = [
			root + Vector3(spread * 0.028, 0.0, 0.0),
			knot + Vector3(spread * 0.030, 0.012, 0.018),
			knot + Vector3(spread * 0.080, -0.10, 0.115),
			knot + Vector3(spread * 0.105, -0.30, 0.140),
			knot + Vector3(spread * 0.120, -length * 0.62, 0.120),
			knot + Vector3(spread * 0.150, -length, 0.100 + 0.02 * (i % 2)),
		]
		s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
		s.sweep(path, Sculpt.DIAMOND, 0.030, 0.026, Vector3.BACK, 0.28, 18)
	# The tie.
	s.bind(Bone.HEAD).paint(look.accent, Sculpt.CLOTH)
	s.ball(knot + Vector3(0, 0, 0.005), Vector3(0.040, 0.030, 0.026), 12, 6)
	s.paint(look.metal, Sculpt.METAL)
	s.ball(knot + Vector3(0, 0.002, 0.026), Vector3(0.016, 0.014, 0.008), 8, 5)
	_hair()


## Two tails, one each side, tied above the ears.
func _twin_tails(length: float) -> void:
	for side in _sides():
		var knot := Vector3(0.168 * side, 0.086, 0.060)
		_hair()
		for i in 7:
			var spread := (i - 3) / 3.0
			var path: Array = [
				Vector3(0.120 * side, 0.130, 0.040),
				knot + Vector3(0.020 * side, 0.010, 0.010),
				knot + Vector3(0.090 * side, -0.10, 0.060 + spread * 0.030),
				knot + Vector3(0.130 * side, -0.28, 0.080 + spread * 0.045),
				knot + Vector3(0.140 * side, -length * 0.66, 0.070 + spread * 0.050),
				knot + Vector3(0.120 * side + 0.03 * side * (i % 2), -length, 0.060 + spread * 0.040),
			]
			s.along([Bone.TAIL_R if side > 0.0 else Bone.TAIL_L, Bone.TAIL_R if side > 0.0 else Bone.TAIL_L, Bone.TAIL_TIP_R if side > 0.0 else Bone.TAIL_TIP_L])
			s.sweep(path, Sculpt.DIAMOND, 0.032, 0.028, Vector3(side, 0, 0), 0.25, 16)
		s.bind(Bone.HEAD).paint(look.accent, Sculpt.CLOTH)
		s.ball(knot, Vector3(0.030, 0.036, 0.030), 12, 6)
		s.paint(look.metal, Sculpt.METAL)
		s.ball(knot + Vector3(0.014 * side, 0.0, 0.020), Vector3(0.012, 0.014, 0.010), 8, 5)


## One thick golden plait. It starts at the crown -- never at the neck or the chest -- runs behind
## the back with a clear gap to the torso, and hangs from the hair bones, so it sways as she moves.
func _plait(length: float) -> void:
	_hair()
	# From the crown, back over the skull, then straight down behind the shoulder blades.
	var spine: Array = [
		Vector3(0.0, 0.185, 0.055),
		Vector3(0.0, 0.150, 0.150),
		Vector3(0.012, 0.020, 0.215),
		Vector3(0.030, -0.180, 0.238),
		Vector3(0.022, -0.420, 0.246),
		Vector3(-0.010, -0.640, 0.236),
		Vector3(-0.026, -length * 0.82, 0.214),
		Vector3(-0.010, -length, 0.196),
	]
	var path := Sculpt.smooth_path(spine, 44)
	var last := path.size() - 1
	s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
	# A core, so no daylight shows between the woven strands.
	var core_radii: Array = []
	for i in path.size():
		core_radii.append(lerpf(0.040, 0.020, float(i) / last))
	s.tube(Array(path), core_radii, 10)
	# Three strands woven round the core, three turns from crown to tip.
	for strand in 3:
		var phase := TAU * strand / 3.0
		var points: Array = []
		var radii: Array = []
		for i in path.size():
			var t := float(i) / last
			var turn := phase + t * PI * 6.0
			var swell := lerpf(1.0, 0.55, t)
			var off := Vector3(cos(turn) * 0.037 * swell, 0.0, sin(turn) * 0.028 * swell)
			points.append(path[i] + off)
			radii.append(lerpf(0.026, 0.013, t))
		s.tube(points, radii, 8)
	# Clasp at the tip, then the tassel.
	var tip: Vector3 = path[last]
	s.paint(look.metal, Sculpt.METAL)
	s.ball(tip + Vector3(0, 0.014, 0), Vector3(0.030, 0.024, 0.030), 10, 6)
	_hair()
	s.along([Bone.HAIR, Bone.HAIR_TIP])
	for i in 3:
		var spread := (i - 1) * 0.018
		s.sweep([
			tip + Vector3(spread * 0.4, -0.012, 0.0),
			tip + Vector3(spread, -0.070, 0.010),
			tip + Vector3(spread * 1.5, -0.130, 0.002),
		], Sculpt.DIAMOND, 0.014, 0.012, Vector3.BACK, 0.18, 10)
	for side in _sides():
		s.paint(look.accent, Sculpt.CLOTH)
		s.sweep([
			tip + Vector3(0.004 * side, -0.020, 0.006),
			tip + Vector3(0.028 * side, -0.080, 0.018),
			tip + Vector3(0.040 * side, -0.140, 0.008),
		], Sculpt.DOME, 0.024, 0.008, Vector3.BACK, 0.30, 10)


## Flame-shaped locks that rise from the crown and sweep back: the fighting-spirit silhouette.
func _flame(lifts: Array, reach: float) -> void:
	_hair()
	for lift: float in lifts:
		for i in 7:
			var turn := 360.0 * i / 7.0 + lift * 0.4
			var root := _scalp(turn, lift, 1.01)
			var out := (root - Vector3(0, 0.02, 0)).normalized()
			var height := reach * (0.72 + 0.28 * absf(sin(deg_to_rad(lift * 3.0 + i * 40.0))))
			var path: Array = [
				root,
				root + out * height * 0.34 + Vector3(0, height * 0.30, 0),
				root + out * height * 0.55 + Vector3(0, height * 0.78, -0.02),
				root + out * height * 0.42 + Vector3(0, height * 1.05, -0.07),
			]
			s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
			s.sweep(path, Sculpt.CRESCENT, 0.052, 0.030, out, 0.12, 12)


## Spiky clusters: several spikes breaking from one root, the way a proud head of hair grows.
func _clusters(count: int, reach: float, spread: float) -> void:
	_hair()
	for c in count:
		var turn := 360.0 * c / count
		var lift := 44.0 + 34.0 * (c % 3) / 2.0
		var root := _scalp(turn, lift, 1.02)
		var out := (root - Vector3(0, 0.01, 0)).normalized()
		for k in 4:
			var around := deg_to_rad(turn + (k - 1.5) * spread)
			var lean := Vector3(sin(around), 0.0, -cos(around))
			var height := reach * (0.75 + 0.25 * ((k + c) % 3) / 2.0)
			var path: Array = [
				root,
				root + lean * height * 0.30 + Vector3(0, height * 0.40, 0),
				root + lean * height * 0.52 + Vector3(0, height * 0.82, -0.01),
				root + lean * height * 0.62 + Vector3(0, height * 1.02, -0.05),
			]
			s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
			s.sweep(path, Sculpt.CRESCENT, 0.048, 0.028, out, 0.10, 10)


# --- Styles -------------------------------------------------------------------

func _has_fringe() -> bool:
	for piece: String in FRINGES:
		if look.hair.has(piece):
			return true
	return false


func _has_back() -> bool:
	for piece: String in BACKS:
		if look.hair.has(piece):
			return true
	return false


## The scalp every hairstyle grows from. Any style that names "cap" gets the dome plus the
## layer of broad locks combed down from the crown.
func hair_cap() -> void:
	_dome()
	if not _has_back():
		_nape()
	if _wears_any(HATS) or look.hair.has("crest"):
		return
	# Broad locks lying over the dome: they break up the silhouette without gaps.
	_hair()
	s.end_color = look.hair_color.lerp(look.hair_tip, 0.35)
	for i in 11:
		var turn := 58.0 + i * 244.0 / 10.0
		var out := _outward(turn)
		s.along([Bone.HEAD, Bone.HEAD])
		var path: Array = [
			_scalp(turn, 84.0, 1.02),
			_scalp(turn + 3.0, 58.0, 1.09),
			_scalp(turn + 6.0, 26.0, 1.10),
		]
		var tip := _scalp(turn + 8.0, -14.0 - 6.0 * (i % 2), 1.05)
		path.append(tip)
		s.sweep(path, Sculpt.CRESCENT, 0.056, 0.030, (out + Vector3(0, 0.35, 0)).normalized(), 0.30, 12)
	if not _wears_any(["crown", "tiara", "ribbon", "horns", "halo", "circlet", "cat_ears", "wolf_ears"]) and not look.hair.has("topknot") and not look.hair.has("spikes"):
		_stray()


## One stubborn lock that never lies down.
func _stray() -> void:
	_hair()
	s.end_color = look.hair_tip
	s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
	s.sweep([
		_scalp(168.0, 82.0, 1.0),
		Vector3(0.018, 0.238, 0.020),
		Vector3(0.064, 0.276, -0.020),
		Vector3(0.116, 0.238, -0.058),
	], Sculpt.CRESCENT, 0.020, 0.012, Vector3(-0.35, 0.6, 0.4), 0.10, 10)


func hair_bangs() -> void:
	_fringe_bangs()


func hair_sweep() -> void:
	_fringe_sweep()


func hair_parted() -> void:
	_fringe_parted()


func hair_blunt() -> void:
	_fringe_blunt()


## Long hair framing the face and falling down the back, in two layers.
func hair_sides() -> void:
	_cheeks(0.30)
	_back_mass(0.34, 1.05)
	for side in _sides():
		_back_lock(64.0 * side, 0.34, 0.034, 0.008)
		_back_lock(84.0 * side, 0.30, 0.036, -0.006)


## A choppy bob that flicks out at the jaw.
func hair_bob() -> void:
	_fringe_cropped()
	_back_mass(0.135, 1.08, 28.0)
	_hair()
	for i in 11:
		var turn := 92.0 + i * 176.0 / 10.0
		var out := _outward(turn)
		var path: Array = [
			_scalp(turn, 56.0, 1.02),
			_scalp(turn, 20.0, 1.09),
			_scalp(turn, -12.0, 1.10),
		]
		var tip := _scalp(turn, -20.0, 1.04)
		tip.y = -0.155 - 0.020 * (i % 3)
		tip += out * 0.020
		path.append(tip)
		s.along([Bone.HEAD, Bone.LOCK_R if turn < 180.0 else Bone.LOCK_L])
		s.sweep(path, Sculpt.CRESCENT, 0.048, 0.028, out, 0.34, 12, 0.5)


## Choppy short hair, cut close at the nape.
func hair_short() -> void:
	if not _has_fringe():
		_fringe_cropped()
	_hair()
	for i in 13:
		var turn := 78.0 + i * 204.0 / 12.0
		var out := _outward(turn)
		var path: Array = [
			_scalp(turn, 52.0, 1.02),
			_scalp(turn, 18.0, 1.09),
			_scalp(turn + 3.0, -16.0, 1.06),
		]
		var tip := _scalp(turn + 5.0, -26.0, 1.00)
		tip.y = -0.112 - 0.028 * (i % 3)
		path.append(tip)
		s.along(_swing(turn))
		s.sweep(path, Sculpt.CRESCENT, 0.052, 0.028, out, 0.30, 10)
	_nape(0.07)


## Loose hair to the small of the back, in two layers.
func hair_long() -> void:
	_back_mass(0.46, 1.07)
	_hair()
	for i in 11:
		var turn := 96.0 + i * 168.0 / 10.0
		_back_lock(turn, 0.56 + 0.06 * (i % 3), 0.062, 0.020 if i % 2 == 0 else -0.020)
	for i in 7:
		var turn := 110.0 + i * 140.0 / 6.0
		_back_lock(turn, 0.34 + 0.04 * (i % 2), 0.044, 0.012, 44.0)


## Big loose waves down to the waist.
func hair_wavy() -> void:
	_back_mass(0.42, 1.09)
	_hair()
	for i in 11:
		var turn := 92.0 + i * 176.0 / 10.0
		var out := _outward(turn)
		var across := out.cross(Vector3.UP)
		var swing := 0.030 if turn < 180.0 else -0.030
		var path: Array = [
			_scalp(turn, 54.0, 1.01),
			_scalp(turn, 26.0, 1.09),
			_scalp(turn, 0.0, 1.12) + across * swing,
			_scalp(turn, -14.0, 1.12) + Vector3(0, -0.17, 0) - across * swing,
			_scalp(turn, -20.0, 1.08) + Vector3(0, -0.34, 0) + across * swing * 1.5,
			_scalp(turn, -24.0, 1.02) + Vector3(0, -0.52 - 0.05 * (i % 3), 0) - across * swing,
		]
		s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
		s.sweep(path, Sculpt.CRESCENT, 0.058, 0.032, out, 0.24, 18, 0.35)
	_cheeks(0.30)


## Swept-up spikes in three rows.
func hair_spikes() -> void:
	_clusters(6, 0.150, 34.0)
	_hair()
	for row in 2:
		for i in 6:
			var turn := -54.0 + i * 21.0 + row * 6.0
			var lift := lerpf(72.0, 22.0, row / 1.0)
			var root := _scalp(turn, lift, 1.02)
			var out := _outward(turn)
			s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
			s.sweep([
				root,
				root + out * 0.045 + Vector3(0, 0.030, 0),
				root + out * 0.070 + Vector3(0, 0.062, 0.010),
			], Sculpt.CRESCENT, 0.040, 0.024, out, 0.16, 8)
	_cheeks(0.13)


## Hair that catches the light and stands up in flame-shaped locks: the martial artist's crown.
func hair_flame() -> void:
	_hair()
	_flame([88.0, 68.0, 48.0, 28.0], 0.155)
	for side in _sides():
		_brow_lock(28.0 * side, 10.0 * side, 0.052, 0.030, 1.07, 0.0)
	_cheeks(0.11)


## A proud crown of spikes breaking into clusters.
func hair_clusters() -> void:
	_hair()
	_clusters(7, 0.135, 40.0)
	_fringe_cropped()
	_cheeks(0.12)


func hair_twin_tails() -> void:
	_hair()
	_twin_tails(0.56)
	for i in 7:
		_back_lock(108.0 + i * 24.0, 0.13 + 0.02 * (i % 2), 0.050, 0.0, 48.0)


## One thick plait down the back, from the crown: Rapunzel's own style.
func hair_braid() -> void:
	_hair()
	for i in 8:
		_back_lock(104.0 + i * 76.0 / 7.0, 0.12, 0.046, 0.0, 50.0)
	_plait(0.98)


func hair_ponytail() -> void:
	_hair()
	_tail(false, 0.52)
	for i in 7:
		_back_lock(110.0 + i * 140.0 / 6.0, 0.075, 0.046, 0.0, 48.0)


## A tail tied high on the crown.
func hair_high_tail() -> void:
	_hair()
	_tail(true, 0.60)
	for i in 7:
		_back_lock(112.0 + i * 136.0 / 6.0, 0.065, 0.044, 0.0, 54.0)


## Combed back and kept there: smooth, close to the skull, with a clean line to the nape.
func hair_slick() -> void:
	_hair()
	_fringe_slick()
	_back_mass(0.22, 1.03, 12.0)
	for side in _sides():
		_back_lock(74.0 * side, 0.20, 0.036, 0.004, 58.0)


func hair_bun() -> void:
	_hair()
	for i in 7:
		_back_lock(108.0 + i * 24.0, 0.065, 0.048, 0.0, 50.0)
	s.bind(Bone.HEAD)
	s.ball(Vector3(0, 0.150, 0.165), Vector3(0.080, 0.076, 0.068), 14, 8)
	for i in 4:
		var turn := TAU * i / 4.0
		var a := Vector3(sin(turn) * 0.058, cos(turn) * 0.056, 0.030)
		var b := Vector3(sin(turn + 1.2) * 0.050, cos(turn + 1.2) * 0.048, 0.066)
		var c := Vector3(sin(turn + 2.4) * 0.054, cos(turn + 2.4) * 0.052, 0.034)
		s.sweep([Vector3(0, 0.150, 0.170) + a, Vector3(0, 0.150, 0.170) + b, Vector3(0, 0.150, 0.170) + c], Sculpt.CRESCENT, 0.030, 0.018, Vector3.BACK, 0.5, 8)
	s.paint(look.metal, Sculpt.METAL)
	s.tube([Vector3(-0.15, 0.20, 0.17), Vector3(0.15, 0.12, 0.17)], [0.007, 0.007], 7)
	s.ball(Vector3(-0.158, 0.202, 0.17), Vector3(0.016, 0.016, 0.016), 8, 5)
	s.paint(glow, Sculpt.METAL, 0.5)
	s.tube([Vector3(-0.158, 0.186, 0.17), Vector3(-0.162, 0.130, 0.176)], [0.004, 0.008], 6)


func hair_topknot() -> void:
	_hair()
	for i in 7:
		_back_lock(108.0 + i * 24.0, 0.065, 0.048, 0.0, 50.0)
	for i in 7:
		var spread := (i - 3) * 0.034
		s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
		s.sweep([
			Vector3(0, 0.180, 0.07),
			Vector3(spread * 0.5, 0.305, 0.12),
			Vector3(spread * 1.6, 0.345, 0.25),
			Vector3(spread * 2.2, 0.18 - absf(spread), 0.37),
			Vector3(spread * 2.6, -0.06 - 0.04 * (i % 2), 0.40),
		], Sculpt.CRESCENT, 0.044, 0.026, Vector3.UP, 0.24, 14)
	s.bind(Bone.HEAD).paint(look.accent, Sculpt.CLOTH)
	s.loft([[0.180, 0.034, 0.034, 0.070], [0.205, 0.040, 0.040, 0.075], [0.232, 0.032, 0.032, 0.082]], 12)
	s.paint(look.metal, Sculpt.METAL)
	s.tube([Vector3(-0.075, 0.208, 0.076), Vector3(0.075, 0.208, 0.076)], [0.006, 0.006], 6)


## Shaved sides and a swept crest.
func hair_crest() -> void:
	_hair()
	for i in 9:
		var lift := 34.0 + i * 16.0
		var turn := 0.0 if lift < 90.0 else 180.0
		var pitch := lift if lift < 90.0 else 180.0 - lift
		var root := _scalp(turn, pitch, 0.98)
		var out := root.normalized()
		for side in _sides():
			s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE if i < 5 else Bone.HAIR])
			var lean := Vector3(0.020 * side, 0.0, 0.0)
			s.sweep([
				root + lean,
				root + out * 0.085 + lean * 1.4 + Vector3(0, 0.02, 0.02),
				root + out * 0.150 + lean * 1.6 + Vector3(0, 0.02, 0.09),
			], Sculpt.CRESCENT, 0.052, 0.030, Vector3(side, 0, 0), 0.18, 10)


func hair_beard() -> void:
	_hair()
	for turn: float in [-56.0, -38.0, -20.0, -6.0, 6.0, 20.0, 38.0, 56.0]:
		var out := _outward(turn)
		var x := sin(deg_to_rad(turn)) * 0.12
		s.along([Bone.HEAD, Bone.HEAD, Bone.CHEST])
		s.sweep([
			Vector3(x, -0.118, _front(x, -0.118) + 0.012),
			Vector3(x * 0.85, -0.19, -0.130) + out * 0.02,
			Vector3(x * 0.45, -0.30 - 0.02 * cos(deg_to_rad(turn * 3.0)), -0.125),
		], Sculpt.CRESCENT, 0.030, 0.020, out, 0.30)
	# Moustache.
	s.bind(Bone.HEAD)
	for side in _sides():
		s.sweep([
			_on_face(0.004 * side, -0.112, 0.004),
			_on_face(0.036 * side, -0.118, 0.014),
			_on_face(0.074 * side, -0.142, 0.012),
		], Sculpt.CRESCENT, 0.016, 0.010, Vector3.FORWARD, 0.35, 8)


## Long hair torn back from the brow, thick as a mane.
func hair_mane() -> void:
	_back_mass(0.36, 1.06)
	_hair()
	for row in 3:
		for i in 9:
			var turn := 76.0 + i * 208.0 / 8.0 + row * 9.0
			var out := _outward(turn)
			var root := _scalp(turn, 72.0 - row * 26.0, 1.02)
			var length := 0.32 + row * 0.12 + 0.05 * ((i + row) % 3)
			s.along(_swing(turn))
			s.sweep([
				root,
				root + out * 0.075 + Vector3(0, 0.020, 0.010),
				root + out * 0.115 + Vector3(0, -length * 0.45, 0.020),
				root + out * (0.145 + 0.03 * (i % 2)) + Vector3(0, -length, 0.045),
			], Sculpt.CRESCENT, 0.056, 0.032, out, 0.26, 14)
	for i in 9:
		var turn := -64.0 + i * 16.0
		var side := signf(turn) if absf(turn) > 4.0 else 1.0
		_brow_lock(turn * 0.7, turn * 1.2 + 5.0 * side, -0.002 - 6.0 * (i % 2) * 0.006, 0.042, 1.10, 0.0)
