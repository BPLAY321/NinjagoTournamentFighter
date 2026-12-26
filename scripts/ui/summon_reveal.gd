class_name SummonReveal
extends Control
## The Astral Gate opening: a turning portal of light in the rarity of the best pull, beams falling
## on every card, cards that turn over one after another, and the best fighter standing in the 3D
## lobby behind the veil. Tap anywhere when you have looked your fill.

signal closed

const CARD_BIG := Vector2(280, 360)
const CARD_SMALL := Vector2(164, 214)
const SPARKLES := 26

var offers: Array[Dictionary] = []
var best: int = 0
var _spin: float = 0.0
var _glow: float = 0.0
var _cards: Array[RevealCard] = []
var _grid: GridContainer
var _title: Label
var _hint: Label
var _tone: Color = Color(0.44, 0.75, 0.96)
var _done: bool = false
var _sparkles: Array[Vector3] = []


func open(results: Array[Dictionary]) -> void:
	offers = results
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	best = 0
	for offer: Dictionary in offers:
		best = maxi(best, int(offer["rarity"]))
	_tone = IdleData.rarity_color(best)
	for i in SPARKLES:
		_sparkles.append(Vector3(randf(), randf(), randf_range(0.4, 1.6)))
	_build()
	_showcase()
	AudioManager.play(&"open")
	var tween := create_tween()
	tween.tween_method(_set_glow, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_turn_cards)
	GamepadManager.open_scope(self, _focus_target, true)


func _focus_target() -> Control:
	return self


func _set_glow(value: float) -> void:
	_glow = value
	queue_redraw()


func _build() -> void:
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		safe.add_theme_constant_override("margin_" + side, 16)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(page)

	_title = Label.new()
	_title.theme_type_variation = &"PanelHeading"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.text = tr("%s answers the call") % IdleData.rarity_name(best)
	_title.add_theme_color_override("font_color", _tone)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_title)

	var field := Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(field)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_child(centre)
	_grid = GridContainer.new()
	_grid.columns = 1 if offers.size() <= 1 else 5
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.set_anchors_preset(Control.PRESET_CENTER)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(_grid)
	for offer: Dictionary in offers:
		var character := Roster.character(StringName(offer.get("id", "")))
		var card := RevealCard.new()
		card.custom_minimum_size = CARD_BIG if offers.size() <= 1 else CARD_SMALL
		card.setup(character, int(offer.get("variant", 0)), int(offer.get("rarity", 0)),
			String(offer.get("kind", "new")), int(offer.get("shards", 0)))
		_grid.add_child(card)
		_cards.append(card)

	_hint = Label.new()
	_hint.theme_type_variation = &"PanelSmall"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.text = tr("Tap to close")
	page.add_child(_hint)


## The best pull stands in the lobby behind the veil, so the reveal has real depth.
func _showcase() -> void:
	var best_offer := offers[0] if not offers.is_empty() else {}
	for offer: Dictionary in offers:
		if int(offer["rarity"]) > int(best_offer.get("rarity", 0)):
			best_offer = offer
	if best_offer.is_empty():
		return
	var character := Roster.character(StringName(best_offer.get("id", "")))
	if character == null:
		return
	Backstage.enter(&"menu")
	Backstage.show_fighter(character, Save.worn_suit(String(character.id)))


# --- Animation -----------------------------------------------------------------

func _turn_cards() -> void:
	for i in _cards.size():
		_cards[i].reveal(0.06 * i, int(offers[i]["rarity"]) >= IdleData.Rarity.SSR)
	# Each card that is worth shouting about rings a bell of its own.
	for i in _cards.size():
		if int(offers[i]["rarity"]) >= IdleData.Rarity.SSR:
			var timer := get_tree().create_timer(0.06 * i + 0.3)
			timer.timeout.connect(func() -> void: AudioManager.play(&"glim"))
	_done = true
	get_tree().create_timer(0.5).timeout.connect(func() -> void: AudioManager.play(&"win"))


func _process(delta: float) -> void:
	if not _done:
		return
	# The portal turns while the cards are out, then settles so the phone can rest.
	_spin += delta * 0.35
	if _glow > 0.0:
		_glow = maxf(0.55, _glow - delta * 0.1)
	queue_redraw()


func _draw() -> void:
	# The veil is painted here rather than as a ColorRect, so the portal can be drawn between it
	# and the cards: the 3D lobby stays faintly visible behind everything.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.07, 0.74))
	if _glow <= 0.0:
		return
	var centre := size * 0.5
	var reach := size.length() * 0.75
	# The portal: wedges of the rarity colour turning slowly behind everything.
	for i in 16:
		var angle := _spin + TAU * float(i) / 16.0
		var spread := TAU / 32.0
		var bright := 0.10 + 0.05 * sin(float(i) * 2.1 + _spin * 2.0)
		var alpha := bright * _glow
		draw_colored_polygon(PackedVector2Array([centre,
			centre + Vector2(cos(angle - spread), sin(angle - spread)) * reach,
			centre + Vector2(cos(angle + spread), sin(angle + spread)) * reach]), Color(_tone, alpha))
	# The core of the gate.
	draw_circle(centre, reach * 0.16 * _glow, Color(_tone, 0.10))
	draw_circle(centre, reach * 0.08 * _glow, Color(_tone.lightened(0.5), 0.12))
	# Falling sparks.
	for spark: Vector3 in _sparkles:
		var fall := fmod(spark.z + _spin * 0.6, 1.4)
		var at := Vector2(spark.x, 1.4 - fall) / 1.4 * size
		draw_circle(at, 1.6 + spark.z * 1.2, Color(_tone.lightened(0.6), 0.5 * _glow))


# --- Closing -------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not _done:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_close()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_close()


func _unhandled_input(event: InputEvent) -> void:
	if not _done:
		return
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if not is_inside_tree():
		return
	GamepadManager.close_scope(self)
	closed.emit()
	queue_free()
