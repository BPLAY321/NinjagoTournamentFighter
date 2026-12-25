class_name AnimeHair
extends AnimeFigure
## Hairstyles. Every hair_<name> method can be named in FighterLook.hair and they combine freely:
## "cap" is the scalp, then a fringe (bangs, sweep, parted, blunt), then the back.
## Hair is swept along smooth Catmull-Rom splines: curved blades (lock), round strands (tube)
## and flat ribbons (sheet), all with smooth normals and weave UVs from Sculpt.surface. Their
## roots follow the head and their tips follow bones of their own, so fringes, temple locks,
## tails and long hair all swing separately.

## Hats that leave no room for hair on the crown.
const HATS: Array[String] = ["hood", "tricorn", "top_hat", "straw_hat", "head_wrap", "headband"]


func _hair() -> void:
	_on_head().blend(look.hair_color.darkened(0.10), look.hair_tip, Sculpt.HAIR)


## Point on a shell around the skull: turn 0 is the face, 180 the back; lift 90 is the crown.
func _scalp(turn: float, lift: float, out: float = 1.0) -> Vector3:
	var yaw := deg_to_rad(turn)
	var pitch := deg_to_rad(lift)
	return Vector3(sin(yaw) * cos(pitch) * 0.180, 0.010 + sin(pitch) * 0.206, 0.012 - cos(yaw) * cos(pitch) * 0.191) * out


func _outward(turn: float) -> Vector3:
	return Vector3(sin(deg_to_rad(turn)), 0, -cos(deg_to_rad(turn)))


## The bones a lock at this side of the head hangs from.
func _swing(turn: float) -> Array:
	var side := wrapf(turn, -180.0, 180.0)
	if absf(side) < 48.0:
		return [Bone.HEAD, Bone.FRINGE]
	if absf(side) < 100.0:
		return [Bone.HEAD, Bone.LOCK_R if side > 0.0 else Bone.LOCK_L]
	return [Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP]


## A lock that follows the skull from `lift` and then falls to `drop` metres below the middle of
## the head. `flare` keeps the tip away from the neck; `twist` moves the tip round the head.
func _fall(turn: float, lift: float, drop: float, width: float, flare: float = 1.12, twist: float = 0.0, curl: float = 0.0) -> void:
	var out := _outward(turn + twist)
	var edge := _scalp(turn + twist * 0.5, 4.0, 1.12)
	var tip := _scalp(turn + twist, 0.0, flare)
	tip.y = -drop
	s.along(_swing(turn + twist * 0.5))
	var path: Array = [_scalp(turn, lift, 1.0), _scalp(turn + twist * 0.2, lerpf(lift, 4.0, 0.5), 1.10), edge]
	if drop > 0.16:
		var across := Vector3(-out.z, 0, out.x)
		path.append(edge.lerp(tip, 0.50) + out * 0.016 + across * curl)
	tip += out * curl * 0.5
	path.append(tip)
	s.lock(path, width, 0.42, out, 0.0, 14 if drop > 0.16 else 10)


## A lock of the fringe: over the brow from the parting, ending `below` the middle of the head.
func _over_brow(from: float, to: float, below: float, width: float, out: float = 1.12) -> void:
	s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
	var tip := _scalp(to, 0.0, out)
	tip.y = -below
	var way := Vector3(sin(deg_to_rad(to)), 0.12, -cos(deg_to_rad(to)))
	s.lock([_scalp(from, 80.0, 1.01), _scalp(lerpf(from, to, 0.35), 54.0, 1.12), _scalp(lerpf(from, to, 0.75), 24.0, 1.16), tip], width, 0.40, way, 0.0, 10)


## A round strand swept along a smooth spline through `points`, tapering from `radius` to
## `radius * taper`. For braids, tails and any lock that should read as a rope, not a blade.
func _strand(points: Array, radius: float, sides: int = 8, taper: float = 0.45, steps: int = 28) -> void:
	var path := Sculpt.smooth_path(points, steps)
	var radii: Array = []
	for i in path.size():
		var t := float(i) / maxi(1, path.size() - 1)
		radii.append(radius * lerpf(1.0, taper, t))
	s.tube(Array(path), radii, sides)


## A flat ribbon swept along a smooth spline through `points`, `width` wide at the root and
## narrowing to `taper` of that at the tip. Two-sided, like a strip of cloth or a hair ribbon.
func _ribbon(points: Array, width: float, out: Vector3, taper: float = 0.55, steps: int = 20) -> void:
	var path := Sculpt.smooth_path(points, steps)
	var grid: Array[PackedVector3Array] = []
	var last := path.size() - 1
	for i in path.size():
		var t := float(i) / maxi(1, last)
		var along_path := (path[mini(last, i + 1)] - path[maxi(0, i - 1)]).normalized()
		var side := along_path.cross(out)
		if side.length_squared() < 0.001:
			side = along_path.cross(Vector3.RIGHT)
		side = side.normalized()
		var half := width * 0.5 * lerpf(1.0, taper, t)
		grid.append(PackedVector3Array([path[i] - side * half, path[i], path[i] + side * half]))
	s.sheet(grid, 0.004)


## The skullcap every hairstyle grows from, open around the face, with a layer of broad blades
## combed down from the crown.
func hair_cap() -> void:
	_hair()
	s.end_color = s.color
	s.outline = 0.0
	var grid: Array[PackedVector3Array] = []
	for r in 12:
		var row := PackedVector3Array()
		for c in 28:
			var turn := 360.0 * c / 28.0
			var front := pow(maxf(0.0, cos(deg_to_rad(turn))), 0.6)
			row.append(_scalp(turn, lerpf(lerpf(-31.0, 27.0, front), 89.0, r / 11.0), 1.03))
		grid.append(row)
	s.surface(grid, true, false, true)
	if not ["short", "long", "wavy", "mane"].any(func(style: String) -> bool: return look.hair.has(style)):
		_nape()
	if _wears_any(HATS) or look.hair.has("crest"):
		return
	_hair()
	s.end_color = look.hair_color.lerp(look.hair_tip, 0.35)
	for i in 9:
		var turn := 62.0 + i * 236.0 / 8.0
		var out := _outward(turn)
		s.along([Bone.HEAD, Bone.HEAD])
		s.lock([_scalp(turn, 84.0, 1.02), _scalp(turn + 4.0, 56.0, 1.095), _scalp(turn + 8.0, 22.0, 1.10), _scalp(turn + 8.0, -16.0 - 7.0 * (i % 2), 1.06)], 0.060, 0.30, (out + Vector3(0, 0.5, 0)).normalized(), 0.0, 7)
	if not _wears_any(["crown", "tiara", "ribbon", "horns", "halo", "circlet", "cat_ears", "wolf_ears"]) and not look.hair.has("topknot") and not look.hair.has("spikes"):
		_stray()


## Two rows of short strands over the lower edge of the cap, for styles that leave the neck bare.
func _nape() -> void:
	_hair()
	for row in 2:
		s.end_color = look.hair_color.lerp(look.hair_tip, 0.25 + 0.2 * row)
		var many := 9 - row
		for i in many:
			var turn := lerpf(98.0 + row * 7.0, 262.0 - row * 7.0, i / (many - 1.0))
			var middle := 1.0 - absf(turn - 180.0) / 82.0
			s.along([Bone.HEAD, Bone.HEAD])
			s.lock([
				_scalp(turn, 18.0 - row * 16.0, 1.01), _scalp(turn + 2.0, -8.0 - row * 10.0, 1.09),
				_scalp(turn + 3.0, -30.0 - row * 5.0 - 6.0 * (i % 2), 1.05), _scalp(turn + 5.0, -42.0 - middle * 10.0 - 4.0 * (i % 2), 0.99),
			], 0.036, 0.34, _outward(turn), 0.0, 7)


## One stubborn lock that never lies down.
func _stray() -> void:
	s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
	s.end_color = look.hair_tip
	s.lock([_scalp(170.0, 80.0, 1.0), Vector3(0.022, 0.246, 0.014), Vector3(0.074, 0.284, -0.024), Vector3(0.128, 0.246, -0.062)], 0.015, 0.5, Vector3(-0.4, 1, 0.3), 0.0, 8)


## Locks in front of the ears, for every style that shows its sides.
func _temples(drop: float = 0.18) -> void:
	for side in _sides():
		_fall(70.0 * side, 62.0, drop, 0.030, 1.03, 5.0 * side)
		_fall(86.0 * side, 58.0, drop * 0.72, 0.034, 1.06, 4.0 * side)


## Straight fringe with a gap over the nose.
func hair_bangs() -> void:
	_hair()
	for lock: Array in [[-52.0, -56.0, 0.066], [-30.0, -37.0, 0.030], [-12.0, -19.0, 0.020], [4.0, 1.0, 0.052], [20.0, 20.0, 0.018], [38.0, 38.0, 0.032], [54.0, 57.0, 0.070]]:
		_over_brow(lock[0], lock[1], lock[2], 0.044)
	# Thin strands between the big ones.
	for lock: Array in [[-6.0, -8.0, 0.044], [30.0, 28.0, 0.044], [-40.0, -46.0, 0.052]]:
		_over_brow(lock[0], lock[1], lock[2], 0.016, 1.16)
	_temples(0.20)


## Fringe swept to one side, longer over one eye.
func hair_sweep() -> void:
	_hair()
	for lock: Array in [[44.0, 58.0, 0.075], [40.0, 38.0, 0.020], [36.0, 17.0, 0.006], [32.0, -4.0, 0.016], [28.0, -24.0, 0.044], [24.0, -42.0, 0.078], [16.0, -60.0, 0.100]]:
		_over_brow(lock[0], lock[1], lock[2], 0.046)
	for lock: Array in [[34.0, 8.0, 0.040], [28.0, -14.0, 0.058]]:
		_over_brow(lock[0], lock[1], lock[2], 0.015, 1.17)
	_temples(0.19)


## Parted in the middle and drawn back to both sides.
func hair_parted() -> void:
	_hair()
	for side in _sides():
		for lock: Array in [[4.0, 22.0, -0.030], [8.0, 38.0, 0.006], [14.0, 54.0, 0.052], [24.0, 68.0, 0.100]]:
			_over_brow(lock[0] * side, lock[1] * side, lock[2], 0.044)
		_over_brow(3.0 * side, 13.0 * side, 0.046, 0.014, 1.17)
	_temples(0.24)


## A fringe cut straight across, with long square locks at the sides.
func hair_blunt() -> void:
	_hair()
	for i in 8:
		var turn := -56.0 + i * 16.0
		s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
		var tip := _scalp(turn, 0.0, 1.10)
		tip.y = 0.012 - absf(turn) * 0.0004
		s.lock([_scalp(turn, 80.0, 1.01), _scalp(turn, 52.0, 1.12), _scalp(turn, 24.0, 1.15), tip], 0.036, 0.40, _outward(turn), 0.72, 6)
	for side in _sides():
		s.along(_swing(74.0 * side))
		s.lock([_scalp(72.0 * side, 60.0, 1.0), _scalp(74.0 * side, 26.0, 1.10), _scalp(76.0 * side, -20.0, 1.08), Vector3(0.166 * side, -0.24, -0.045)], 0.040, 0.36, Vector3(side, 0, -0.3), 0.78)


## Long strands framing the face down to the collar.
func hair_sides() -> void:
	_hair()
	for side in _sides():
		_fall(60.0 * side, 62.0, 0.30, 0.030, 0.98, 6.0 * side, 0.010 * side)
		_fall(76.0 * side, 58.0, 0.36, 0.036, 1.02, 4.0 * side, -0.012 * side)
		_fall(92.0 * side, 56.0, 0.28, 0.034, 1.06, 2.0 * side)


## Choppy bob that flicks out at the nape.
func hair_short() -> void:
	_hair()
	if not _has_fringe():
		# A cropped fringe, so that nobody looks as if they are losing their hair.
		for i in 7:
			var turn := -54.0 + i * 18.0
			_over_brow(turn * 0.8 + 8.0, turn, -0.040 + absf(turn) * 0.0010, 0.044, 1.10)
	for i in 11:
		var turn := 84.0 + i * 192.0 / 10.0
		_fall(turn, 52.0, 0.115 + 0.030 * (i % 3), 0.060, 1.16, 4.0 if turn < 180.0 else -4.0)
	for i in 7:
		var turn := 108.0 + i * 144.0 / 6.0
		_fall(turn, 20.0, 0.165 + 0.024 * (i % 2), 0.048, 1.02)


func _has_fringe() -> bool:
	for piece: String in ["bangs", "sweep", "parted", "blunt", "spikes", "crest", "mane"]:
		if look.hair.has(piece):
			return true
	return false


## The mass of hair behind the neck, so that long styles never show daylight between the locks.
func _curtain(drop: float) -> void:
	_hair()
	s.color = look.hair_color.darkened(0.28)
	s.end_color = look.hair_tip.darkened(0.22)
	s.outline = 0.0
	s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
	var grid: Array[PackedVector3Array] = []
	for r in 8:
		var t := r / 7.0
		var row := PackedVector3Array()
		for c in 13:
			var turn := lerpf(104.0 + 22.0 * t, 256.0 - 22.0 * t, c / 12.0)
			var at := _scalp(turn, lerpf(28.0, -10.0, minf(1.0, t * 2.5)), 1.03)
			at.y = lerpf(at.y, -drop + 0.05 * (c % 2), clampf((t - 0.25) / 0.75, 0.0, 1.0))
			row.append(at)
		row.reverse()
		grid.append(row)
	s.sheet(grid, 0.006)


## Loose hair to the small of the back, in two layers.
func hair_long() -> void:
	_curtain(0.46)
	_hair()
	for i in 10:
		var turn := 98.0 + i * 164.0 / 9.0
		_fall(turn, 54.0, 0.56 + 0.07 * (i % 3), 0.066, 1.10, 5.0 if i % 2 == 0 else -5.0, 0.020 if i % 2 == 0 else -0.020)
	for i in 7:
		var turn := 108.0 + i * 144.0 / 6.0
		_fall(turn, 30.0, 0.34 + 0.05 * (i % 2), 0.046, 1.24, 6.0, 0.012)


## Swept-up spikes in three rows.
func hair_spikes() -> void:
	_hair()
	for row in 3:
		var count := 9 - row * 2
		for i in count:
			var turn := 66.0 + i * 228.0 / (count - 1)
			var root := _scalp(turn, 8.0 + row * 25.0, 0.95)
			var out := (root - Vector3(0, -0.06, 0)).normalized()
			var reach := 0.135 + 0.040 * ((i + row) % 2)
			s.along([Bone.HEAD, Bone.HEAD, Bone.HAIR if row == 0 else Bone.FRINGE])
			s.lock([root, root + out * reach * 0.55 + Vector3(0, 0.004, 0), root + out * reach + Vector3(0, 0.060 + row * 0.022, 0.040)], 0.058, 0.58, Vector3.UP if row < 2 else Vector3.BACK)
	for i in 6:
		var turn := -52.0 + i * 21.0
		s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
		s.lock([_scalp(turn, 72.0, 0.96), _scalp(turn, 50.0, 1.27), _scalp(turn + 6.0, 22.0, 1.27), _scalp(turn + 12.0, 0.0 + 8.0 * (i % 2), 1.14)], 0.044, 0.5, _outward(turn))
	_temples(0.13)


func hair_twin_tails() -> void:
	_hair()
	for side in _sides():
		s.along([Bone.TAIL_R if side > 0.0 else Bone.TAIL_L, Bone.TAIL_R if side > 0.0 else Bone.TAIL_L, Bone.TAIL_TIP_R if side > 0.0 else Bone.TAIL_TIP_L])
		s.blend(look.hair_color, look.hair_tip, Sculpt.HAIR)
		for i in 7:
			var spread := (i - 3) * 0.024
			s.lock([
				Vector3(0.152 * side, 0.095, 0.06), Vector3(0.250 * side, 0.112, 0.08 + spread * 0.6),
				Vector3((0.312 + absf(spread) * 0.3) * side, -0.09, 0.10 + spread * 1.6), Vector3((0.285 - 0.02 * (i % 2)) * side, -0.36, 0.09 + spread * 2.2),
				Vector3((0.32 + 0.035 * (i % 2)) * side, -0.60 - 0.05 * (i % 3), 0.11 + spread * 1.5),
			], 0.046, 0.6, Vector3(side, 0, 0), 0.0, 10)
		s.bind(Bone.TAIL_R if side > 0.0 else Bone.TAIL_L).paint(look.accent)
		s.ball(Vector3(0.186 * side, 0.098, 0.065), Vector3(0.024, 0.042, 0.042), 10, 6)
		s.paint(look.metal, Sculpt.METAL)
		s.ball(Vector3(0.206 * side, 0.100, 0.050), Vector3(0.010, 0.016, 0.016), 8, 5)
	for i in 7:
		_fall(108.0 + i * 24.0, 48.0, 0.13 + 0.02 * (i % 2), 0.054, 1.02)


## One thick plait down the back: a core tube with three strands woven round a smooth spline.
## The spine is offset behind the back (z 0.21 to 0.28) so the plait never clips the torso,
## skirt or legs, and it hangs from the HAIR bones so it swings and waves with the body.
func hair_braid() -> void:
	_hair()
	for i in 7:
		_fall(108.0 + i * 24.0, 50.0, 0.12, 0.050, 0.98)
	# The spine of the plait: a gentle S-curve down the back, clear of everything behind her.
	var spine: Array = []
	for i in 9:
		var t := i / 8.0
		spine.append(Vector3(0.028 * sin(t * PI * 2.2), lerpf(0.06, -0.92, t), 0.21 + 0.06 * sin(t * PI * 0.9) + 0.05 * t))
	var path := Sculpt.smooth_path(spine, 40)
	s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
	# A core to fill the middle of the plait, so no daylight shows between the strands.
	var core_radii: Array = []
	for i in path.size():
		core_radii.append(lerpf(0.034, 0.020, float(i) / (path.size() - 1)))
	s.tube(Array(path), core_radii, 10)
	# Three strands woven round the spine, three and a half turns from crown to tip.
	for strand in 3:
		var phase := TAU * strand / 3.0
		var points: Array = []
		var radii: Array = []
		for i in path.size():
			var t := float(i) / (path.size() - 1)
			var turn := phase + t * PI * 7.0
			var off := Vector3(cos(turn) * 0.0345, 0, sin(turn) * 0.024)
			points.append(path[i] + off)
			radii.append(lerpf(0.027, 0.016, t))
		s.tube(points, radii, 8)
	# Clasp and tassel at the tip.
	var tip: Vector3 = path[path.size() - 1]
	s.paint(look.metal, Sculpt.METAL)
	s.ball(tip + Vector3(0, 0.012, 0), Vector3(0.030, 0.026, 0.030), 10, 6)
	_hair()
	s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
	for i in 3:
		var spread := (i - 1) * 0.020
		_strand([tip + Vector3(spread * 0.4, -0.01, 0), tip + Vector3(spread, -0.07, 0.012), tip + Vector3(spread * 1.5, -0.13, 0.004)], 0.011, 6, 0.25, 10)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_ribbon([tip + Vector3(0.004 * side, -0.02, 0.006), tip + Vector3(0.030 * side, -0.09, 0.020), tip + Vector3(0.042 * side, -0.15, 0.010)], 0.030, Vector3.BACK, 0.35, 10)


func hair_ponytail() -> void:
	_hair()
	for i in 7:
		_fall(108.0 + i * 24.0, 50.0, 0.075, 0.050, 0.98)
	for i in 8:
		var spread := (i - 3.5) * 0.024
		s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
		s.lock([Vector3(0, 0.140, 0.15), Vector3(spread * 0.7, 0.178, 0.27), Vector3(spread * 1.9, -0.03, 0.365), Vector3(spread * 1.6, -0.27, 0.330), Vector3(spread * 2.7, -0.46 - 0.05 * (i % 3), 0.360)], 0.044, 0.6, Vector3.BACK, 0.0, 10)
	s.bind(Bone.HEAD).paint(look.accent)
	s.ball(Vector3(0, 0.145, 0.176), Vector3(0.040, 0.040, 0.024), 10, 6)
	s.paint(look.metal, Sculpt.METAL)
	s.ball(Vector3(0, 0.150, 0.196), Vector3(0.018, 0.018, 0.010), 8, 5)


## Big loose waves down to the waist.
func hair_wavy() -> void:
	_curtain(0.42)
	_hair()
	for i in 10:
		var turn := 92.0 + i * 176.0 / 9.0
		var out := _outward(turn)
		var across := Vector3(-out.z, 0, out.x)
		var edge := _scalp(turn, 4.0, 1.14)
		var swing := 0.030 if turn < 180.0 else -0.030
		s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
		s.lock([
			_scalp(turn, 54.0, 0.99), _scalp(turn, 30.0, 1.12), edge, edge + Vector3(0, -0.17, 0) + across * swing + out * 0.024,
			edge + Vector3(0, -0.34, 0) - across * swing, edge + Vector3(0, -0.52 - 0.05 * (i % 3), 0) + across * swing + out * 0.040,
		], 0.058, 0.48, out, 0.0, 12)
	for side in _sides():
		s.along([Bone.HEAD, Bone.LOCK_R if side > 0.0 else Bone.LOCK_L])
		s.lock([_scalp(66.0 * side, 60.0, 1.0), _scalp(70.0 * side, 20.0, 1.12), Vector3(0.182 * side, -0.14, -0.085), Vector3(0.140 * side, -0.25, -0.090), Vector3(0.172 * side, -0.36, -0.070)], 0.034, 0.5, Vector3(side, 0, -0.4), 0.0, 10)


func hair_bun() -> void:
	_hair()
	for i in 7:
		_fall(108.0 + i * 24.0, 50.0, 0.065, 0.050, 0.96)
	s.bind(Bone.HEAD)
	s.ball(Vector3(0, 0.150, 0.165), Vector3(0.080, 0.076, 0.068), 14, 8)
	for i in 4:
		var turn := TAU * i / 4.0
		var a := Vector3(sin(turn) * 0.058, cos(turn) * 0.056, 0.030)
		var b := Vector3(sin(turn + 1.2) * 0.050, cos(turn + 1.2) * 0.048, 0.066)
		var c := Vector3(sin(turn + 2.4) * 0.054, cos(turn + 2.4) * 0.052, 0.034)
		s.lock([Vector3(0, 0.150, 0.170) + a, Vector3(0, 0.150, 0.170) + b, Vector3(0, 0.150, 0.170) + c], 0.030, 0.6, Vector3.BACK, 0.4)
	s.paint(look.metal, Sculpt.METAL)
	s.tube([Vector3(-0.15, 0.20, 0.17), Vector3(0.15, 0.12, 0.17)], [0.007, 0.007], 7)
	s.ball(Vector3(-0.158, 0.202, 0.17), Vector3(0.016, 0.016, 0.016), 8, 5)
	s.paint(glow, Sculpt.METAL, 0.5)
	s.tube([Vector3(-0.158, 0.186, 0.17), Vector3(-0.162, 0.130, 0.176)], [0.004, 0.008], 6)


func hair_topknot() -> void:
	_hair()
	for i in 7:
		_fall(108.0 + i * 24.0, 50.0, 0.065, 0.050, 0.96)
	for i in 7:
		var spread := (i - 3) * 0.034
		s.along([Bone.HEAD, Bone.HAIR, Bone.HAIR_TIP])
		s.lock([Vector3(0, 0.180, 0.07), Vector3(spread * 0.5, 0.305, 0.12), Vector3(spread * 1.6, 0.345, 0.25), Vector3(spread * 2.2, 0.18 - absf(spread), 0.37), Vector3(spread * 2.6, -0.06 - 0.04 * (i % 2), 0.40)], 0.040, 0.6, Vector3.UP, 0.0, 9)
	s.bind(Bone.HEAD).paint(look.accent)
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
		var root := _scalp(turn, pitch, 0.95)
		var out := root.normalized()
		for side in _sides():
			s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE if i < 5 else Bone.HAIR])
			s.lock([root + Vector3(0.020 * side, 0, 0), root + out * 0.095 + Vector3(0.026 * side, 0.02, 0.02), root + out * (0.165 + 0.02 * (i % 2)) + Vector3(0.014 * side, 0.02, 0.10)], 0.050, 0.6, Vector3(side, 0, 0))


func hair_beard() -> void:
	_hair()
	for turn: float in [-56.0, -38.0, -20.0, -6.0, 6.0, 20.0, 38.0, 56.0]:
		var out := _outward(turn)
		var x := sin(deg_to_rad(turn)) * 0.12
		s.along([Bone.HEAD, Bone.HEAD, Bone.CHEST])
		s.lock([Vector3(x, -0.118, _front(x, -0.118) + 0.012), Vector3(x * 0.85, -0.19, -0.130) + out * 0.02, Vector3(x * 0.45, -0.30 - 0.02 * cos(deg_to_rad(turn * 3.0)), -0.125)], 0.030, 0.6, out)
	# Moustache.
	s.bind(Bone.HEAD)
	for side in _sides():
		s.lock([_on_face(0.004 * side, -0.112, 0.004), _on_face(0.036 * side, -0.118, 0.014), _on_face(0.074 * side, -0.142, 0.012)], 0.014, 0.6, Vector3.FORWARD)


## Long hair torn back from the brow, thick as a mane.
func hair_mane() -> void:
	_curtain(0.36)
	_hair()
	for row in 3:
		for i in 9:
			var turn := 76.0 + i * 208.0 / 8.0 + row * 9.0
			var out := _outward(turn)
			var root := _scalp(turn, 72.0 - row * 26.0, 0.96)
			var length := 0.32 + row * 0.12 + 0.05 * ((i + row) % 3)
			s.along(_swing(turn))
			s.lock([root, root + out * 0.080 + Vector3(0, 0.022, 0.01), root + out * 0.120 + Vector3(0, -length * 0.45, 0.02), root + out * (0.150 + 0.03 * (i % 2)) + Vector3(0, -length, 0.05)], 0.056, 0.55, out, 0.0, 12)
	for i in 9:
		var turn := -64.0 + i * 16.0
		var side := signf(turn) if absf(turn) > 4.0 else 1.0
		s.along([Bone.HEAD, Bone.HEAD, Bone.FRINGE])
		s.lock([_scalp(turn * 0.7, 80.0, 1.0), _scalp(turn * 0.95, 52.0, 1.17), _scalp(turn * 1.10 + 3.0 * side, 26.0, 1.20), _scalp(turn * 1.25 + 6.0 * side, -2.0 - 6.0 * (i % 2), 1.12)], 0.042, 0.5, _outward(turn))
