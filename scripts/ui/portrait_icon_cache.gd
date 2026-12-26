class_name PortraitIconCache
extends RefCounted
## One stylised anime bust for every fighter in the roster, painted from that fighter's own look:
## hair colour and style, eye colour, skin, the colours of their clothes, their mood, their element
## and what they carry. Nothing is hand-mapped, so a fighter added tomorrow has a picture the first
## time any screen asks for one.
##
## Every icon is painted once, kept in memory, and written to `user://portrait_icons/` so the next
## launch reads it from disk instead of painting it again. Painting is CPU work on an Image: no
## viewport, no renderer, no GPU time, so a phone stays cool and the headless tests can check every
## single fighter.

## The cell the old baked atlas used, so every layout keeps its proportions.
const SIZE := Vector2i(176, 192)
## Drawn at twice this and shrunk, which is where the smooth edges come from.
const FINE := 2
const FOLDER := "user://portrait_icons"
const VERSION := 3

static var _textures: Dictionary = {}
static var _failed: Dictionary = {}


# --- The outside world ---------------------------------------------------------

## The bust of a fighter, painted on first ask. `variant` tints the frame for the Idle Realm's
## Dawn, Dusk and Astral copies of the same fighter.
static func texture(data: CharacterData, variant: int = 0) -> Texture2D:
	if data == null:
		return null
	var key := "%s:%d" % [data.id, variant]
	if _textures.has(key):
		return _textures[key]
	var path := _path(key)
	var image: Image = null
	if FileAccess.file_exists(path):
		image = Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			image = null
	if image == null:
		image = paint(data, variant)
		if image != null:
			_save(image, path)
	if image == null:
		_failed[key] = true
		return null
	var made := ImageTexture.create_from_image(image)
	_textures[key] = made
	return made


## Draws a fighter centred on `center`, where `unit` is roughly half the width of the head. Locked
## fighters are drawn cold and dark, but never blank.
static func draw(canvas: CanvasItem, center: Vector2, unit: float, data: CharacterData, locked: bool,
		variant: int = 0) -> void:
	if data == null:
		return
	var art := texture(data, variant)
	var area := Vector2(SIZE.x / float(SIZE.y), 1.0) * unit * 3.6
	var target := Rect2(center - area * 0.5, area)
	var tint := Color(0.52, 0.48, 0.66) if locked else Color.WHITE
	if art != null:
		canvas.draw_texture_rect(art, target, false, tint)
		return
	_crest(canvas, center, unit, data, locked)


static func has_icon(data: CharacterData, variant: int = 0) -> bool:
	return texture(data, variant) != null


## Every icon already painted this run, for the tests and for the memory report.
static func count() -> int:
	return _textures.size()


static func failures() -> int:
	return _failed.size()


static func clear(disk: bool = false) -> void:
	_textures.clear()
	_failed.clear()
	if disk and DirAccess.dir_exists_absolute(FOLDER):
		for version in DirAccess.get_directories_at(FOLDER):
			var folder := "%s/%s" % [FOLDER, version]
			for file in DirAccess.get_files_at(folder):
				DirAccess.remove_absolute("%s/%s" % [folder, file])


static func _path(key: String) -> String:
	return "%s/v%d/%s.png" % [FOLDER, VERSION, key.replace(":", "_")]


static func _save(image: Image, path: String) -> void:
	var folder := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_recursive_absolute(folder)
	image.save_png(path)


static func _crest(canvas: CanvasItem, center: Vector2, unit: float, data: CharacterData, locked: bool) -> void:
	var tone := ElementLibrary.color(data.element)
	if locked:
		tone = tone.darkened(0.6)
	canvas.draw_circle(center, unit * 1.15, tone.darkened(0.35))
	canvas.draw_circle(center, unit * 0.95, tone)
	canvas.draw_colored_polygon([center + Vector2(0, -0.7) * unit, center + Vector2(0.5, 0) * unit,
		center + Vector2(0, 0.7) * unit, center + Vector2(-0.5, 0) * unit], Color(1.0, 0.95, 0.84))


# --- The painting --------------------------------------------------------------

## The bust itself, at full size. Public so a tool or a test can look at it.
static func paint(data: CharacterData, variant: int = 0) -> Image:
	var canvas := Image.create_empty(SIZE.x * FINE, SIZE.y * FINE, false, Image.FORMAT_RGBA8)
	if canvas == null:
		return null
	var look: FighterLook = data.look
	var palette := _palette(data, look, variant)
	_background(canvas, palette)
	_aura(canvas, palette)
	_hair_back(canvas, palette)
	_bust(canvas, palette)
	_head(canvas, palette)
	_face(canvas, palette)
	_hair_front(canvas, palette)
	_headwear(canvas, palette)
	_rim_light(canvas, palette)
	_badges(canvas, palette)
	canvas.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	return canvas


## Everything the painter needs to know, read once from the look and the fighter.
static func _palette(data: CharacterData, look: FighterLook, variant: int) -> Dictionary:
	var skin: Color = Color(0.94, 0.82, 0.74) if look == null else look.skin
	var eyes: Color = Color(0.45, 0.62, 0.86) if look == null else look.eyes
	var hair: Color = Color(0.29, 0.22, 0.17) if look == null else look.hair_color
	var tip: Color = Color(0.42, 0.31, 0.24) if look == null else look.hair_tip
	var main: Color = Color(0.42, 0.19, 0.24) if look == null else look.main
	var second: Color = Color(0.16, 0.14, 0.20) if look == null else look.second
	var accent: Color = Color(0.93, 0.90, 0.85) if look == null else look.accent
	var metal: Color = Color(0.85, 0.64, 0.26) if look == null else look.metal
	var pieces: PackedStringArray = PackedStringArray(["cap", "bangs", "short"]) if look == null else look.hair
	var worn: PackedStringArray = PackedStringArray(["tunic"]) if look == null else look.outfit
	var element := ElementLibrary.color(data.element)
	var mood: StringName = &"calm" if look == null else look.mood
	var has := func(piece: String) -> bool: return pieces.has(piece)
	var wears := func(piece: String) -> bool: return worn.has(piece)
	var spiky: bool = has.call("spikes") or has.call("flame") or has.call("clusters") or has.call("crest") or has.call("mane")
	var long: bool = has.call("long") or has.call("wavy") or has.call("braid") or has.call("ponytail") \
		or has.call("high_tail") or has.call("twin_tails") or has.call("mane")
	var ragged: bool = has.call("slick") or has.call("short") or has.call("bob")
	return {
		"skin": skin.darkened(0.02),
		"shade": skin.darkened(0.22),
		"light": skin.lightened(0.16),
		"eye": eyes,
		"eye_dark": eyes.darkened(0.42),
		"hair": hair,
		"hair_dark": hair.darkened(0.32),
		"hair_light": tip.lightened(0.18),
		"tip": tip,
		"main": main,
		"second": second,
		"accent": accent,
		"metal": metal,
		"element": element,
		"mood": mood,
		"spiky": spiky,
		"long": long,
		"ragged": ragged,
		"beard": has.call("beard"),
		"blunt": has.call("blunt"),
		"parted": has.call("parted") or has.call("sweep"),
		"bob": has.call("bob") or has.call("short"),
		"bun": has.call("bun") or has.call("topknot"),
		"tail": has.call("ponytail") or has.call("high_tail") or has.call("monkey_tail") or wears.call("cat_tail") or wears.call("wolf_tail"),
		"twins": has.call("twin_tails"),
		"braid": has.call("braid") or has.call("plaits"),
		"hood": wears.call("hood"),
		"hat": wears.call("top_hat") or wears.call("straw_hat") or wears.call("tricorn"),
		"crown": wears.call("crown") or wears.call("tiara") or wears.call("circlet"),
		"headband": wears.call("headband") or wears.call("headband_bow") or wears.call("head_wrap"),
		"horns": wears.call("horns") or wears.call("cat_ears") or wears.call("wolf_ears"),
		"mask": wears.call("mask") or wears.call("visor") or mood == &"masked",
		"halo": wears.call("halo"),
		"scarf": wears.call("scarf") or wears.call("neck_bow") or wears.call("ribbon"),
		"pauldrons": wears.call("pauldrons") or wears.call("armor") or wears.call("lamellar") or wears.call("epaulettes"),
		"cape": wears.call("cape") or wears.call("shoulder_cape") or wears.call("coat_tails"),
		"metal_bits": wears.call("bracers") or wears.call("gloves") or wears.call("joints"),
		"build": clampf(0.8 if look == null else look.build, 0.8, 1.5),
		"variant": variant,
		"weapon": int(data.weapon_type()),
		"rarity": _rarity(data),
	}


static func _rarity(data: CharacterData) -> int:
	if data.price >= 2800:
		return 3
	if data.price >= 2200:
		return 2
	if data.price >= 1700:
		return 1
	return 0


const RARITY_TINT: Array[Color] = [
	Color(0.42, 0.62, 0.95, 1.0), Color(0.64, 0.45, 0.95, 1.0), Color(0.98, 0.78, 0.32, 1.0), Color(1.0, 0.42, 0.42, 1.0),
]


# --- Pieces -------------------------------------------------------------------

## A dark night-market backdrop in the fighter's element colour, with a glow behind the head.
static func _background(canvas: Image, p: Dictionary) -> void:
	var w := SIZE.x * FINE
	var h := SIZE.y * FINE
	var element: Color = p["element"]
	var rows := _rows(p)
	for y in h:
		_carpet(canvas, y, w, rows[y])
	# A soft glow behind the head, built out of rings so there is no banding. Each ring is mixed
	# with the gradient row underneath it, so nothing has to be read back and blended pixel by pixel.
	var cx := 88.0 * FINE
	var cy := 74.0 * FINE
	for i in range(14, 0, -1):
		var radius := (10.0 + i * 3.4) * FINE
		_ellipse_grad(canvas, cx, cy, radius, radius * 1.05, element, 0.012 * (15 - i), rows)
	# Three leaning bands of lamplight across the lower half, as if from a market stall.
	for i in 3:
		var band := int((128 + i * 16) * FINE)
		for y in range(maxi(band - 18 * FINE, 0), mini(band + 10 * FINE, h)):
			var tone: Color = rows[y].lerp(element.lightened(0.35), 0.05)
			_carpet(canvas, y, w, tone)


## The halo ring of the fighter's price tier, and the Idle Realm's variant tint.
static func _aura(canvas: Image, p: Dictionary) -> void:
	var tint: Color = RARITY_TINT[p["rarity"]]
	var variant := int(p["variant"])
	if variant > 0:
		tint = [Color(0, 0, 0, 0), Color(1.0, 0.82, 0.55), Color(0.62, 0.55, 1.0), Color(0.55, 0.95, 1.0)][clampi(variant, 0, 3)]
	var rows := _rows(p)
	var cx := 88.0 * FINE
	var cy := 70.0 * FINE
	for i in 6:
		var radius := (58.0 + i * 2.2) * FINE
		_ellipse_grad(canvas, cx, cy, radius, radius, tint, 0.06, rows)


## The same vertical gradient the backdrop was painted with, for shapes that have to sit on it.
static func _rows(p: Dictionary) -> Array[Color]:
	var h := SIZE.y * FINE
	var element: Color = p["element"]
	var top := Color(0.05, 0.06, 0.11).lerp(element, 0.28).darkened(0.15)
	var bottom := Color(0.03, 0.03, 0.06).lerp(element, 0.10)
	var rows: Array[Color] = []
	for y in h:
		rows.append(top.lerp(bottom, float(y) / float(h)))
	return rows


## The mass of hair behind the head, shaped by the style.
static func _hair_back(canvas: Image, p: Dictionary) -> void:
	var hair: Color = p["hair"]
	var dark: Color = p["hair_dark"]
	var cx := 88.0 * FINE
	var cy := 70.0 * FINE
	# Every style has a skull-shaped mass.
	_ellipse(canvas, cx, cy - 4 * FINE, 40 * FINE, 42 * FINE, dark)
	_ellipse(canvas, cx, cy - 6 * FINE, 37 * FINE, 39 * FINE, hair)
	if bool(p["long"]):
		# Hair falling round the shoulders in two heavy curtains.
		_poly(canvas, _curve_points(Vector2(50, 60), Vector2(34, 120), Vector2(46, 178), 20), dark)
		_poly(canvas, _curve_points(Vector2(126, 60), Vector2(142, 120), Vector2(130, 178), 20), dark)
		_poly(canvas, _curve_points(Vector2(52, 62), Vector2(38, 118), Vector2(48, 168), 16), hair)
		_poly(canvas, _curve_points(Vector2(124, 62), Vector2(138, 118), Vector2(128, 168), 16), hair)
		# The tip colour only on the last hand's width, as if the light caught the ends.
		_poly(canvas, _curve_points(Vector2(40, 150), Vector2(44, 168), Vector2(52, 172), 8), p["tip"])
		_poly(canvas, _curve_points(Vector2(136, 150), Vector2(132, 168), Vector2(126, 172), 8), p["tip"])
	if bool(p["twins"]):
		for side: float in [-1.0, 1.0]:
			var base := Vector2(88.0 + 40.0 * side, 58.0)
			_poly(canvas, PackedVector2Array([base + Vector2(0, -10), base + Vector2(18 * side, 22),
				base + Vector2(12 * side, 76), base + Vector2(-2 * side, 84), base + Vector2(2 * side, 24)]), dark)
			_poly(canvas, PackedVector2Array([base + Vector2(0, -8), base + Vector2(13 * side, 22),
				base + Vector2(8 * side, 70), base + Vector2(-1 * side, 76), base + Vector2(0, 22)]), hair)
			_ellipse(canvas, base.x + 6 * side * FINE, (58 + 74) * FINE, 5 * FINE, 6 * FINE, p["tip"])
	if bool(p["tail"]):
		var base := Vector2(120, 52)
		_poly(canvas, PackedVector2Array([base + Vector2(2, -8), base + Vector2(26, 10),
			base + Vector2(30, 44), base + Vector2(16, 62), base + Vector2(6, 30)]), dark)
		_poly(canvas, PackedVector2Array([base + Vector2(4, -6), base + Vector2(21, 10),
			base + Vector2(24, 40), base + Vector2(14, 54), base + Vector2(8, 28)]), hair)
		_poly(canvas, PackedVector2Array([base + Vector2(14, 44), base + Vector2(20, 40),
			base + Vector2(18, 56), base + Vector2(12, 52)]), p["tip"])
	if bool(p["braid"]):
		# A plait over one shoulder: overlapping knots that get smaller as they fall.
		for i in 7:
			var t := float(i) / 6.0
			var at := Vector2(122 + sin(t * 4.0) * 6.0, 96 + t * 66.0) * FINE
			var radius := (7.5 - t * 2.6) * FINE
			_ellipse(canvas, at.x, at.y, radius, radius * 1.15, dark)
			_ellipse(canvas, at.x - radius * 0.15, at.y - radius * 0.1, radius * 0.82, radius * 0.95, hair)
			if i >= 5:
				_ellipse(canvas, at.x, at.y, radius * 0.6, radius * 0.7, p["tip"])
	if bool(p["bun"]):
		_ellipse(canvas, cx, 22 * FINE, 15 * FINE, 13 * FINE, dark)
		_ellipse(canvas, cx, 21 * FINE, 12.5 * FINE, 10.5 * FINE, hair)
		_ellipse(canvas, cx - 3 * FINE, 19 * FINE, 5 * FINE, 4 * FINE, p["hair_light"])
	if bool(p["spiky"]):
		# A crown of points, alternating long and short.
		for i in 9:
			var angle := deg_to_rad(-172.0 + i * 21.0)
			var root := Vector2(88 + cos(angle) * 30.0, 66 + sin(angle) * 32.0)
			var reach := 20.0 if i % 2 == 0 else 13.0
			var tip_point := root + Vector2(cos(angle) * reach, sin(angle) * reach * 0.9)
			var side := Vector2(cos(angle + 1.4), sin(angle + 1.4)) * 9.0
			_poly(canvas, PackedVector2Array([root - side, tip_point, root + side]), hair)
			if i % 3 == 0:
				_poly(canvas, PackedVector2Array([root - side * 0.4, tip_point, root + side * 0.4]), p["tip"])


## Shoulders, collar, scarf, pauldrons and the rest of the clothes.
static func _bust(canvas: Image, p: Dictionary) -> void:
	var wide := 44.0 + 18.0 * (float(p["build"]) - 0.8) * 2.0
	var top := 118.0
	var main: Color = p["main"]
	var second: Color = p["second"]
	var accent: Color = p["accent"]
	var metal: Color = p["metal"]
	# Cape or coat tails behind the shoulders first.
	if bool(p["cape"]):
		_poly(canvas, PackedVector2Array([Vector2(88 - wide - 12, top - 6), Vector2(88 + wide + 12, top - 6),
			Vector2(88 + wide + 24, 192), Vector2(88 - wide - 24, 192)]), second.darkened(0.25))
	# Torso: a trapezoid from the neck out to the bottom edge.
	_poly(canvas, PackedVector2Array([Vector2(88 - wide * 0.62, top), Vector2(88 + wide * 0.62, top),
		Vector2(88 + wide, 192), Vector2(88 - wide, 192)]), main)
	# A darker side, so the bust reads as a solid with light from the left.
	_poly(canvas, PackedVector2Array([Vector2(88 + wide * 0.20, top), Vector2(88 + wide * 0.62, top),
		Vector2(88 + wide, 192), Vector2(88 + wide * 0.52, 192)]), main.darkened(0.22))
	# Collar: two triangles opening at the throat.
	_poly(canvas, PackedVector2Array([Vector2(88 - wide * 0.62, top), Vector2(88 - 6, top + 2),
		Vector2(88, top + 26), Vector2(88 - wide * 0.30, top + 12)]), second)
	_poly(canvas, PackedVector2Array([Vector2(88 + wide * 0.62, top), Vector2(88 + 6, top + 2),
		Vector2(88, top + 26), Vector2(88 + wide * 0.30, top + 12)]), second)
	if bool(p["scarf"]):
		_ellipse(canvas, 88 * FINE, (118 + 4) * FINE, 19 * FINE, 8 * FINE, accent)
		_poly(canvas, PackedVector2Array([Vector2(96, 124), Vector2(112, 128), Vector2(104, 158), Vector2(92, 148)]), accent.darkened(0.12))
		_ellipse(canvas, 88 * FINE, (118 + 3) * FINE, 12 * FINE, 4 * FINE, accent.lightened(0.15))
	if bool(p["pauldrons"]):
		for side: float in [-1.0, 1.0]:
			_ellipse(canvas, (88 + wide * 0.86 * side) * FINE, (top + 10) * FINE, 13 * FINE, 9 * FINE, metal.darkened(0.15))
			_ellipse(canvas, (88 + wide * 0.86 * side) * FINE, (top + 8) * FINE, 11 * FINE, 7 * FINE, metal)
	# A belt line and a clasp, to break up the flat colour.
	_poly(canvas, PackedVector2Array([Vector2(88 - wide * 0.78, 168), Vector2(88 + wide * 0.78, 168),
		Vector2(88 + wide * 0.84, 176), Vector2(88 - wide * 0.84, 176)]), second.darkened(0.1))
	_ellipse(canvas, 88 * FINE, 172 * FINE, 5.5 * FINE, 5.5 * FINE, metal)
	_ellipse(canvas, 86 * FINE, 170 * FINE, 2.4 * FINE, 2.4 * FINE, metal.lightened(0.45))


## Neck, head, ears and the shading that gives the face its shape.
static func _head(canvas: Image, p: Dictionary) -> void:
	var skin: Color = p["skin"]
	var shade: Color = p["shade"]
	# Neck, in shadow under the jaw.
	_poly(canvas, PackedVector2Array([Vector2(80, 96), Vector2(96, 96), Vector2(99, 122), Vector2(77, 122)]), shade)
	_ellipse(canvas, 88 * FINE, 112 * FINE, 12 * FINE, 6 * FINE, skin.darkened(0.08))
	# Ears.
	for side: float in [-1.0, 1.0]:
		_ellipse(canvas, (88 + 29 * side) * FINE, 78 * FINE, 6 * FINE, 9 * FINE, shade)
		_ellipse(canvas, (88 + 29 * side) * FINE, 78 * FINE, 4 * FINE, 6.5 * FINE, skin)
	# The head: a rounded oval, a touch narrower at the chin.
	_ellipse(canvas, 88 * FINE, 74 * FINE, 30 * FINE, 33 * FINE, skin)
	_poly(canvas, _curve_points(Vector2(62, 84), Vector2(70, 112), Vector2(88, 118), 12), skin)
	_poly(canvas, _curve_points(Vector2(114, 84), Vector2(106, 112), Vector2(88, 118), 12), skin)
	# Shadow down the right of the face and under the fringe.
	_ellipse(canvas, 104 * FINE, 78 * FINE, 12 * FINE, 26 * FINE, shade, 0.30)
	_ellipse(canvas, 88 * FINE, 52 * FINE, 30 * FINE, 10 * FINE, shade, 0.35)
	# Cheeks, and the blush that the smug and sleepy moods wear.
	if p["mood"] == &"smug" or p["mood"] == &"sleepy" or p["mood"] == &"calm":
		for side: float in [-1.0, 1.0]:
			_ellipse(canvas, (88 + 17 * side) * FINE, 92 * FINE, 7 * FINE, 4 * FINE, Color(0.95, 0.45, 0.45), 0.28)
	# Chin highlight.
	_ellipse(canvas, 84 * FINE, 104 * FINE, 7 * FINE, 3 * FINE, p["light"], 0.5)


## Eyes, brows, nose and mouth. The mood decides the shape of all of it.
static func _face(canvas: Image, p: Dictionary) -> void:
	var mood: StringName = p["mood"]
	var ink := Color(0.09, 0.07, 0.12)
	var eye: Color = p["eye"]
	var narrow := 1.0 if mood == &"fierce" else (0.62 if mood == &"sleepy" else 1.0)
	var lift := 0.0 if mood != &"fierce" else 2.0
	for side: float in [-1.0, 1.0]:
		var cx := 88.0 + 15.0 * side
		var cy := 82.0 - lift
		# The white of the eye.
		_ellipse(canvas, cx * FINE, cy * FINE, 8.6 * FINE, 9.4 * narrow * FINE, Color(0.99, 0.98, 0.98))
		# Iris and pupil.
		_ellipse(canvas, (cx + 0.8 * side) * FINE, (cy + 0.6) * FINE, 6.2 * FINE, 7.0 * narrow * FINE, eye)
		_ellipse(canvas, (cx + 0.8 * side) * FINE, (cy - 1.6) * FINE, 4.0 * FINE, 4.4 * narrow * FINE, eye.darkened(0.28))
		_ellipse(canvas, (cx + 0.8 * side) * FINE, (cy + 1.0) * FINE, 3.0 * FINE, 3.4 * narrow * FINE, ink)
		# Two highlights: one big and high, one small and low.
		_ellipse(canvas, (cx - 1.6) * FINE, (cy - 3.4) * FINE, 2.5 * FINE, 2.7 * FINE, Color(1, 1, 1))
		_ellipse(canvas, (cx + 2.6) * FINE, (cy + 2.6) * FINE, 1.2 * FINE, 1.2 * FINE, Color(1, 1, 1), 0.8)
		# Upper lash: thick at the outer corner, as anime eyes are.
		var outer := Vector2(cx + 9.0 * side, cy - 6.0 * narrow)
		var inner := Vector2(cx - 8.4 * side, cy - 3.0 * narrow)
		_poly(canvas, PackedVector2Array([inner, outer, outer + Vector2(1.4 * side, 3.2), inner + Vector2(0, 2.6)]), ink)
		_poly(canvas, PackedVector2Array([outer, outer + Vector2(3.4 * side, -1.6), outer + Vector2(1.6 * side, 2.6)]), ink)
		# Lower lid, soft.
		_poly(canvas, PackedVector2Array([Vector2(cx - 8.0 * side, cy + 7.4 * narrow), Vector2(cx + 7.0 * side, cy + 8.4 * narrow),
			Vector2(cx + 7.0 * side, cy + 9.6 * narrow), Vector2(cx - 8.0 * side, cy + 8.8 * narrow)]), p["shade"], 0.55)
		# Brow: level for calm, angled for fierce, high for smug.
		var brow_y := cy - 13.0
		var tilt := 0.0
		match mood:
			&"fierce":
				tilt = -2.4 * side
			&"smug":
				tilt = 1.6 * side
			&"sleepy":
				tilt = 0.8
		_poly(canvas, PackedVector2Array([
			Vector2(cx - 8.0 * side, brow_y + tilt),
			Vector2(cx + 8.0 * side, brow_y - tilt * 0.6),
			Vector2(cx + 8.0 * side, brow_y - tilt * 0.6 - 2.2),
			Vector2(cx - 8.0 * side, brow_y + tilt - 2.2)]), p["hair_dark"])
	# Nose: a single soft tick.
	_ellipse(canvas, 88 * FINE, 94 * FINE, 1.8 * FINE, 1.2 * FINE, p["shade"], 0.7)
	# Mouth, by mood.
	var mouth := Color(0.62, 0.24, 0.28)
	match mood:
		&"smug":
			_poly(canvas, _arc_points(Vector2(88, 100), 6.0, 0.4, 2.3, 8), mouth)
			_poly(canvas, PackedVector2Array([Vector2(93, 99), Vector2(96, 97), Vector2(95, 100)]), mouth)
		&"fierce":
			_poly(canvas, PackedVector2Array([Vector2(83, 102), Vector2(93, 102), Vector2(91, 105), Vector2(84, 104)]), mouth)
			_poly(canvas, PackedVector2Array([Vector2(85, 103), Vector2(92, 103), Vector2(90, 104.4), Vector2(85, 104.2)]), Color(0.95, 0.9, 0.9))
		&"sleepy":
			_ellipse(canvas, 88 * FINE, 101 * FINE, 3.2 * FINE, 2.2 * FINE, mouth, 0.85)
		_:
			_poly(canvas, _arc_points(Vector2(88, 99), 5.0, 0.2, 2.9, 8), mouth)
	if p["mood"] == &"smug":
		# A fang, because it suits her.
		_poly(canvas, PackedVector2Array([Vector2(90, 100), Vector2(92, 100), Vector2(91, 103)]), Color(1, 0.98, 0.96))
	# Beard, for the old masters.
	if bool(p["beard"]):
		_ellipse(canvas, 88 * FINE, 108 * FINE, 20 * FINE, 16 * FINE, p["hair"])
		_ellipse(canvas, 88 * FINE, 104 * FINE, 12 * FINE, 6 * FINE, p["hair_light"], 0.5)
		_poly(canvas, PackedVector2Array([Vector2(76, 112), Vector2(100, 112), Vector2(96, 132), Vector2(80, 132)]), p["hair"])


## The fringe, the side locks and the shape that says which hairstyle this is.
static func _hair_front(canvas: Image, p: Dictionary) -> void:
	var hair: Color = p["hair"]
	var dark: Color = p["hair_dark"]
	var tip: Color = p["tip"]
	# The scalp: a cap that comes down over the brow, whatever the style.
	_ellipse(canvas, 88 * FINE, 48 * FINE, 31 * FINE, 17 * FINE, hair)
	_ellipse(canvas, 88 * FINE, 46 * FINE, 29 * FINE, 14 * FINE, hair.lightened(0.06))
	# Side locks framing the cheeks, longer for the long styles.
	var lock := 46.0 if bool(p["long"]) else 30.0
	for side: float in [-1.0, 1.0]:
		_poly(canvas, PackedVector2Array([Vector2(88 + 30 * side, 44), Vector2(88 + 34 * side, 74),
			Vector2(88 + 30 * side, 74 + lock), Vector2(88 + 22 * side, 66)]), dark)
		_poly(canvas, PackedVector2Array([Vector2(88 + 28 * side, 46), Vector2(88 + 31 * side, 74),
			Vector2(88 + 28 * side, 70 + lock), Vector2(88 + 23 * side, 64)]), hair)
	if bool(p["parted"]):
		# Two sweeps from a parting on the left.
		_poly(canvas, PackedVector2Array([Vector2(76, 34), Vector2(58, 62), Vector2(66, 70), Vector2(84, 44)]), hair)
		_poly(canvas, PackedVector2Array([Vector2(78, 34), Vector2(96, 40), Vector2(118, 62), Vector2(110, 70), Vector2(92, 48)]), hair)
		_poly(canvas, PackedVector2Array([Vector2(104, 56), Vector2(118, 62), Vector2(110, 70), Vector2(100, 66)]), tip)
	elif bool(p["blunt"]):
		# A straight hem of pointed locks across the brow.
		for i in 5:
			var x := 64.0 + i * 12.0
			_poly(canvas, PackedVector2Array([Vector2(x, 40), Vector2(x + 12, 40), Vector2(x + 10, 67), Vector2(x + 5, 62), Vector2(x + 1, 67)]), hair)
		_poly(canvas, PackedVector2Array([Vector2(64, 42), Vector2(114, 42), Vector2(112, 50), Vector2(66, 50)]), hair.lightened(0.10))
	elif bool(p["spiky"]):
		for i in 6:
			var x := 60.0 + i * 11.0
			var low := 65.0 + (6.0 if i % 2 == 0 else 0.0)
			_poly(canvas, PackedVector2Array([Vector2(x, 40), Vector2(x + 11, 40), Vector2(x + 7, low), Vector2(x + 3, low - 6)]), hair)
			if i % 2 == 0:
				_poly(canvas, PackedVector2Array([Vector2(x + 3, 40), Vector2(x + 8, 40), Vector2(x + 7, low - 4), Vector2(x + 5, low - 8)]), tip)
	else:
		# The everyday round fringe: a soft sweep to the right.
		_poly(canvas, _curve_points(Vector2(60, 50), Vector2(74, 28), Vector2(116, 52), 16), hair)
		_poly(canvas, _curve_points(Vector2(92, 42), Vector2(104, 50), Vector2(112, 64), 8), hair)
		_poly(canvas, _curve_points(Vector2(100, 50), Vector2(108, 54), Vector2(112, 62), 5), tip)
	# A single strand of the tip colour catching the light.
	_poly(canvas, PackedVector2Array([Vector2(70, 36), Vector2(66, 56), Vector2(71, 60), Vector2(74, 40)]), tip, 0.6)
	# Short styles get a jaw-length hem so they read differently from the long ones.
	if bool(p["bob"]):
		for side: float in [-1.0, 1.0]:
			_poly(canvas, PackedVector2Array([Vector2(88 + 28 * side, 66), Vector2(88 + 33 * side, 96),
				Vector2(88 + 24 * side, 100), Vector2(88 + 22 * side, 70)]), hair)
			_poly(canvas, PackedVector2Array([Vector2(88 + 30 * side, 92), Vector2(88 + 33 * side, 96),
				Vector2(88 + 24 * side, 100), Vector2(88 + 23 * side, 95)]), tip)


## Hats, hoods, crowns, horns, masks and headbands, from the outfit list.
static func _headwear(canvas: Image, p: Dictionary) -> void:
	var accent: Color = p["accent"]
	var metal: Color = p["metal"]
	var second: Color = p["second"]
	if bool(p["hood"]):
		_poly(canvas, PackedVector2Array([Vector2(52, 96), Vector2(58, 40), Vector2(88, 26), Vector2(118, 40),
			Vector2(124, 96), Vector2(110, 74), Vector2(88, 66), Vector2(66, 74)]), second)
		_poly(canvas, PackedVector2Array([Vector2(60, 88), Vector2(64, 46), Vector2(88, 34), Vector2(112, 46),
			Vector2(116, 88), Vector2(106, 70), Vector2(88, 62), Vector2(70, 70)]), second.lightened(0.08))
	if bool(p["hat"]):
		_ellipse(canvas, 88 * FINE, 42 * FINE, 52 * FINE, 10 * FINE, second.darkened(0.2))
		_poly(canvas, PackedVector2Array([Vector2(66, 40), Vector2(70, 6), Vector2(106, 6), Vector2(110, 40)]), second)
		_poly(canvas, PackedVector2Array([Vector2(66, 34), Vector2(110, 34), Vector2(110, 42), Vector2(66, 42)]), accent)
	if bool(p["crown"]):
		for i in 5:
			var x := 68.0 + i * 10.0
			_poly(canvas, PackedVector2Array([Vector2(x, 34), Vector2(x + 5, 16), Vector2(x + 10, 34)]), metal)
		_poly(canvas, PackedVector2Array([Vector2(66, 32), Vector2(110, 32), Vector2(110, 38), Vector2(66, 38)]), metal.darkened(0.12))
		_ellipse(canvas, 88 * FINE, 35 * FINE, 3.4 * FINE, 3.4 * FINE, Color(0.55, 0.85, 1.0))
	if bool(p["headband"]):
		_poly(canvas, PackedVector2Array([Vector2(60, 44), Vector2(116, 44), Vector2(116, 52), Vector2(60, 52)]), accent)
		_poly(canvas, PackedVector2Array([Vector2(110, 48), Vector2(126, 56), Vector2(122, 66), Vector2(108, 54)]), accent.darkened(0.1))
	if bool(p["horns"]):
		for side: float in [-1.0, 1.0]:
			_poly(canvas, PackedVector2Array([Vector2(88 + 22 * side, 34), Vector2(88 + 34 * side, 6),
				Vector2(88 + 30 * side, 36)]), metal.darkened(0.2))
			_poly(canvas, PackedVector2Array([Vector2(88 + 24 * side, 32), Vector2(88 + 31 * side, 12),
				Vector2(88 + 28 * side, 34)]), metal)
	if bool(p["halo"]):
		_ellipse(canvas, 88 * FINE, 10 * FINE, 22 * FINE, 5 * FINE, Color(1.0, 0.92, 0.6), 0.55)
		_ellipse(canvas, 88 * FINE, 10 * FINE, 22 * FINE, 5 * FINE, Color(1, 1, 0.9), 0.0)
	if bool(p["mask"]):
		_poly(canvas, PackedVector2Array([Vector2(62, 84), Vector2(114, 84), Vector2(112, 112),
			Vector2(88, 120), Vector2(64, 112)]), second.darkened(0.1))
		_poly(canvas, PackedVector2Array([Vector2(66, 72), Vector2(110, 72), Vector2(108, 84), Vector2(68, 84)]), second)
		_ellipse(canvas, 88 * FINE, 100 * FINE, 12 * FINE, 4 * FINE, p["element"], 0.35)


## Light from the left edge, so the bust sits in the scene instead of on it.
static func _rim_light(canvas: Image, p: Dictionary) -> void:
	var light: Color = p["hair_light"]
	for i in 5:
		var t := float(i) / 4.0
		_ellipse(canvas, (60 - t * 2.0) * FINE, 60 * FINE, (3.0 - t) * FINE, 26 * FINE, light, 0.10)
	_ellipse(canvas, 64 * FINE, 78 * FINE, 3.0 * FINE, 20 * FINE, Color(1, 1, 1), 0.10)
	# A cold edge on the right, from the far side of the scene.
	_ellipse(canvas, 118 * FINE, 66 * FINE, 2.4 * FINE, 24 * FINE, p["element"].lightened(0.55), 0.16)


## The element gem in one corner and the weapon of the fighter in the other.
static func _badges(canvas: Image, p: Dictionary) -> void:
	var element: Color = p["element"]
	var metal: Color = p["metal"]
	# Element gem: a diamond in the top right, with a bright face.
	var gem := Vector2(158, 22)
	_poly(canvas, PackedVector2Array([gem + Vector2(0, -9), gem + Vector2(7, 0), gem + Vector2(0, 9), gem + Vector2(-7, 0)]), element.darkened(0.2))
	_poly(canvas, PackedVector2Array([gem + Vector2(0, -9), gem + Vector2(7, 0), gem + Vector2(0, 9)]), element)
	_poly(canvas, PackedVector2Array([gem + Vector2(0, -9), gem + Vector2(3, -1), gem + Vector2(0, 4), gem + Vector2(-3, -1)]), element.lightened(0.55))
	# Weapon badge: a small bronze disc in the bottom left with the weapon's silhouette.
	var at := Vector2(22, 170)
	_ellipse(canvas, at.x * FINE, at.y * FINE, 16 * FINE, 16 * FINE, Color(0.06, 0.07, 0.11), 0.85)
	_ellipse(canvas, at.x * FINE, at.y * FINE, 14.5 * FINE, 14.5 * FINE, metal.darkened(0.45))
	_ellipse(canvas, at.x * FINE, at.y * FINE, 13.0 * FINE, 13.0 * FINE, Color(0.10, 0.11, 0.16))
	_weapon_icon(canvas, at, metal.lightened(0.35), int(p.get("weapon", 0)))


static func _weapon_icon(canvas: Image, at: Vector2, tone: Color, kind: int) -> void:
	match kind:
		0:  # Blades
			_poly(canvas, PackedVector2Array([at + Vector2(-1, -8), at + Vector2(2, -6), at + Vector2(2, 3), at + Vector2(-1, 3)]), tone)
			_poly(canvas, PackedVector2Array([at + Vector2(-4, 3), at + Vector2(5, 3), at + Vector2(5, 5), at + Vector2(-4, 5)]), tone.darkened(0.25))
			_poly(canvas, PackedVector2Array([at + Vector2(-1, 5), at + Vector2(2, 5), at + Vector2(2, 9), at + Vector2(-1, 9)]), tone.darkened(0.35))
		1:  # Great weapons
			_poly(canvas, PackedVector2Array([at + Vector2(-3, -9), at + Vector2(4, -7), at + Vector2(4, 3), at + Vector2(-3, 3)]), tone)
			_poly(canvas, PackedVector2Array([at + Vector2(-5, 3), at + Vector2(6, 3), at + Vector2(6, 6), at + Vector2(-5, 6)]), tone.darkened(0.25))
			_poly(canvas, PackedVector2Array([at + Vector2(-1, 6), at + Vector2(2, 6), at + Vector2(2, 10), at + Vector2(-1, 10)]), tone.darkened(0.35))
		2:  # Dual weapons
			for side: float in [-1.0, 1.0]:
				_poly(canvas, PackedVector2Array([at + Vector2(4 * side, -8), at + Vector2(7 * side, -6),
					at + Vector2(6 * side, 6), at + Vector2(2 * side, 6)]), tone)
		3:  # Ranged
			_poly(canvas, PackedVector2Array([at + Vector2(-7, -6), at + Vector2(6, -6), at + Vector2(7, -2), at + Vector2(-7, -2)]), tone)
			_poly(canvas, PackedVector2Array([at + Vector2(-6, -2), at + Vector2(-1, -2), at + Vector2(-2, 7), at + Vector2(-6, 7)]), tone.darkened(0.3))
		4:  # Arcane
			for i in 4:
				var angle := i * PI * 0.5 + PI * 0.25
				_poly(canvas, PackedVector2Array([at + Vector2(cos(angle), sin(angle)) * 9.0,
					at + Vector2(cos(angle + 0.6), sin(angle + 0.6)) * 3.0,
					at + Vector2(cos(angle - 0.6), sin(angle - 0.6)) * 3.0]), tone)
			_ellipse(canvas, at.x * FINE, at.y * FINE, 3 * FINE, 3 * FINE, Color(1, 1, 0.95))
		5:  # Fists
			_ellipse(canvas, at.x * FINE, (at.y + 1) * FINE, 6.5 * FINE, 6 * FINE, tone)
			_poly(canvas, PackedVector2Array([at + Vector2(-6, 0), at + Vector2(6, 0), at + Vector2(5, -3), at + Vector2(-5, -3)]), tone.darkened(0.3))
		6:  # Chains
			for i in 3:
				_ellipse(canvas, (at.x - 6 + i * 6) * FINE, (at.y + (2 if i % 2 == 0 else -2)) * FINE, 4 * FINE, 4 * FINE, tone)
				_ellipse(canvas, (at.x - 6 + i * 6) * FINE, (at.y + (2 if i % 2 == 0 else -2)) * FINE, 2 * FINE, 2 * FINE, Color(0.10, 0.11, 0.16))
		_:  # Spears
			_poly(canvas, PackedVector2Array([at + Vector2(0, -10), at + Vector2(3, -3), at + Vector2(-3, -3)]), tone)
			_poly(canvas, PackedVector2Array([at + Vector2(-1, -3), at + Vector2(1, -3), at + Vector2(1, 10), at + Vector2(-1, 10)]), tone.darkened(0.3))


# --- Raster helpers ------------------------------------------------------------

## One row of solid colour, in device pixels.
static func _carpet(canvas: Image, y: int, width: int, colour: Color) -> void:
	canvas.fill_rect(Rect2i(0, y, width, 1), colour)


## A filled ellipse; alpha below one blends with what is already there.
static func _ellipse(canvas: Image, cx: float, cy: float, rx: float, ry: float, colour: Color, alpha: float = 1.0) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	var top := int(floor(cy - ry))
	var bottom := int(ceil(cy + ry))
	for y in range(maxi(top, 0), mini(bottom, canvas.get_height())):
		var dy := (float(y) + 0.5 - cy) / ry
		if absf(dy) > 1.0:
			continue
		var half := rx * sqrt(maxf(0.0, 1.0 - dy * dy))
		_span(canvas, y, cx - half, cx + half, colour, alpha)


## A filled ellipse whose colour is mixed per row with the gradient it sits on, so it needs no
## read-back blending.
static func _ellipse_grad(canvas: Image, cx: float, cy: float, rx: float, ry: float, colour: Color,
		weight: float, rows: Array[Color]) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	var top := int(floor(cy - ry))
	var bottom := int(ceil(cy + ry))
	for y in range(maxi(top, 0), mini(bottom, canvas.get_height())):
		var dy := (float(y) + 0.5 - cy) / ry
		if absf(dy) > 1.0:
			continue
		var half := rx * sqrt(maxf(0.0, 1.0 - dy * dy))
		_span(canvas, y, cx - half, cx + half, rows[y].lerp(colour, clampf(weight, 0.0, 1.0)), 1.0)


## A filled polygon, even-odd, by scanlines.
static func _poly(canvas: Image, points: PackedVector2Array, colour: Color, alpha: float = 1.0) -> void:
	if points.size() < 3:
		return
	var top := INF
	var bottom := -INF
	for point in points:
		top = minf(top, point.y)
		bottom = maxf(bottom, point.y)
	for y in range(maxi(int(floor(top)), 0), mini(int(ceil(bottom)), canvas.get_height())):
		var line := float(y) + 0.5
		var crossings: Array[float] = []
		for i in points.size():
			var a := points[i]
			var b := points[(i + 1) % points.size()]
			if (a.y <= line and b.y > line) or (b.y <= line and a.y > line):
				crossings.append(a.x + (line - a.y) / (b.y - a.y) * (b.x - a.x))
		if crossings.size() < 2:
			continue
		crossings.sort()
		var i := 0
		while i + 1 < crossings.size():
			_span(canvas, y, crossings[i], crossings[i + 1], colour, alpha)
			i += 2


static func _span(canvas: Image, y: int, from: float, to: float, colour: Color, alpha: float) -> void:
	var x0 := maxi(int(round(from)), 0)
	var x1 := mini(int(round(to)), canvas.get_width())
	if x1 <= x0:
		return
	if alpha >= 1.0:
		canvas.fill_rect(Rect2i(x0, y, x1 - x0, 1), colour)
		return
	var mixed := Color(colour.r, colour.g, colour.b, alpha)
	for x in range(x0, x1):
		var under := canvas.get_pixel(x, y)
		canvas.set_pixel(x, y, under.blend(mixed))


## Points along a quadratic curve, as a ribbon `width` wide, for hair that has to bend.
static func _curve_points(from: Vector2, control: Vector2, to: Vector2, width: float, steps: int = 10) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / float(steps)
		var point := from.lerp(control, t).lerp(control.lerp(to, t), t)
		var ahead := from.lerp(control, minf(t + 0.1, 1.0)).lerp(control.lerp(to, minf(t + 0.1, 1.0)), minf(t + 0.1, 1.0))
		var across := (ahead - point).normalized().orthogonal() * (width * 0.5)
		left.append(point + across)
		right.append(point - across)
	var out := left
	for i in range(right.size() - 1, -1, -1):
		out.append(right[i])
	return out


## Points along an arc, as a thin ribbon, for mouths and smiles.
static func _arc_points(centre: Vector2, radius: float, from: float, to: float, steps: int = 8, width: float = 1.4) -> PackedVector2Array:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in steps + 1:
		var t := lerpf(from, to, float(i) / float(steps))
		var point := centre + Vector2(cos(t) * radius, sin(t) * radius * 0.8)
		var tangent := Vector2(-sin(t), cos(t) * 0.8).normalized()
		top.append(point + tangent.orthogonal() * width * 0.5)
		bottom.append(point - tangent.orthogonal() * width * 0.5)
	var out := top
	for i in range(bottom.size() - 1, -1, -1):
		out.append(bottom[i])
	return out
