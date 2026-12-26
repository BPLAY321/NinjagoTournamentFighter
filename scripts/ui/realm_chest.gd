class_name RealmChest
extends Control
## The AFK chest, drawn rather than spelled out: a banded strongbox that breathes a warm glow while
## it is filling, spills light through its seams when it is full, and throws coins and sparks when
## it is tapped. Nothing here is an image file, so it costs one control and no memory.

signal tapped

const SPARKS := 26

var full: bool = false
## Rhythm of the glow, so the chest is never completely still.
var _time: float = 0.0
var _glow: float = 0.0
var _sparks: Array[Dictionary] = []
var _pressed: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(0, 128)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	tooltip_text = tr("AFK Chest")


func set_full(on: bool) -> void:
	if full == on:
		return
	full = on
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_glow = (0.45 + 0.55 * sin(_time * 2.1)) if full else (0.12 + 0.06 * sin(_time * 1.3))
	for spark: Dictionary in _sparks:
		spark["life"] = float(spark["life"]) - delta
		spark["at"] = Vector2(spark["at"]) + Vector2(spark["vel"]) * delta + Vector2(0, 260.0) * delta * delta
		spark["vel"] = Vector2(spark["vel"]) * (1.0 - 1.6 * delta)
	var living: Array[Dictionary] = []
	for spark: Dictionary in _sparks:
		if float(spark["life"]) > 0.0:
			living.append(spark)
	_sparks = living
	queue_redraw()


## Coins out of the lid: called when a claim lands.
func burst() -> void:
	_sparks.clear()
	for i in SPARKS:
		var angle := -PI * 0.5 + randf_range(-1.15, 1.15)
		var speed := randf_range(140.0, 330.0)
		_sparks.append({
			"at": Vector2(size.x * 0.5 + randf_range(-18.0, 18.0), size.y * 0.46),
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"life": randf_range(0.5, 1.1),
			"gold": randf() < 0.72,
			"size": randf_range(1.6, 3.4),
		})
	AudioManager.play(&"buy")


func _gui_input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventMouseButton:
		pressed = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	if pressed:
		accept_event()
		tapped.emit()


func _draw() -> void:
	var box := size
	var body := Rect2(box.x * 0.14, box.y * 0.44, box.x * 0.72, box.y * 0.50)
	var wood := Color(0.32, 0.20, 0.13)
	var wood_dark := Color(0.20, 0.12, 0.08)
	var gold := Color(0.86, 0.66, 0.28)
	var gold_light := Color(1.0, 0.86, 0.48)
	# The glow under and around it: bigger and warmer when the chest is full.
	var centre := body.get_center()
	for i in 7:
		draw_circle(centre + Vector2(0, 6), body.size.x * (0.34 + i * 0.075),
			Color(1.0, 0.72, 0.30, 0.035 * (7 - i) * (0.4 + _glow)))
	# Lid: a half-round roof over the box.
	var roof := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		roof.append(Vector2(body.position.x + body.size.x * t, body.position.y - sin(t * PI) * box.y * 0.20))
	var lid := PackedVector2Array(roof)
	for i in range(roof.size() - 1, -1, -1):
		lid.append(Vector2(roof[i].x, body.position.y + 2))
	draw_colored_polygon(lid, wood)
	draw_rect(body, wood)
	# Shade the lower half, so the box reads as three-dimensional.
	draw_rect(Rect2(body.position.x, body.position.y + body.size.y * 0.55, body.size.x, body.size.y * 0.45), wood_dark)
	# Bands and corner plates.
	for t: float in [0.16, 0.5, 0.84]:
		var x := body.position.x + body.size.x * t
		draw_rect(Rect2(x - 3, body.position.y, 6, body.size.y), gold.darkened(0.1))
		draw_rect(Rect2(x - 1.2, body.position.y, 2.4, body.size.y), gold_light)
	draw_rect(Rect2(body.position.x, body.position.y - 2, body.size.x, 6), gold)
	draw_rect(Rect2(body.position.x, body.position.y - 1, body.size.x, 2), gold_light)
	# The lid's rim follows the roof.
	for i in 12:
		draw_line(roof[i], roof[i + 1], gold, 2.4)
	# Lock plate.
	var lock := Rect2(centre.x - 9, body.position.y + body.size.y * 0.18, 18, 20)
	draw_rect(lock, gold.darkened(0.15))
	draw_rect(lock.grow(-2), gold)
	draw_circle(lock.get_center() + Vector2(0, 1), 3.4, wood_dark)
	draw_circle(lock.get_center() + Vector2(0, 1), 1.6, gold_light)
	# The seam of light, when there is something inside.
	if full:
		draw_rect(Rect2(body.position.x + 2, body.position.y - 1, body.size.x - 4, 4),
			Color(1.0, 0.92, 0.62, 0.35 + 0.45 * _glow))
		for i in 4:
			var angle := _time * 1.6 + TAU * i / 4.0
			var tip := centre + Vector2(cos(angle), sin(angle) * 0.4) * body.size.x * 0.42
			draw_circle(tip, 1.6 + 1.2 * absf(sin(_time * 2.4 + i)), Color(1, 0.95, 0.7, 0.5 + 0.4 * _glow))
	for spark: Dictionary in _sparks:
		var life := clampf(float(spark["life"]), 0.0, 1.0)
		var tone := Color(1.0, 0.84, 0.38, life) if bool(spark["gold"]) else Color(1.0, 0.95, 0.8, life)
		draw_circle(Vector2(spark["at"]), float(spark["size"]), tone)
