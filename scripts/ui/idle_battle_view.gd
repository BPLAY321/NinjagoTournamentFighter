extends Control
## The Idle Realm battle screen: a live 3D ring (IdleStage) with five fighters a side, health and
## Rage drawn over their heads, elemental shots crossing the floor, Ultimates that dim the world,
## and damage numbers thrown inside the view. The word-by-word account of the fight is there if you
## want it, folded away behind "Log", never in the way of the fight.
##
## IdleBattle runs the maths and hands out events; this screen plays them.

signal finished(won: bool)

const BAR_WIDTH := 58
const BAR_HEIGHT := 5
const RAGE_HEIGHT := 3
const MAX_TICKER := 3

var battle: IdleBattle
var title_text: String = ""
var _stage: IdleStage
var _bars: Control
var _ticker: Label
var _log: RichTextLabel
var _log_panel: PanelContainer
var _log_toggle: Button
var _banner: Label
var _continue: Button
var _speeds: Array[Button] = []
var _skip: Button
var _dim: ColorRect
var _lines: Array[String] = []
var _done: bool = false


func open(new_battle: IdleBattle, headline: String) -> void:
	battle = new_battle
	title_text = headline
	_done = false
	AudioManager.play_music(&"idle_battle")
	_build()
	_set_speed(Idle.speed)
	GamepadManager.open_scope(self, _first_focus, true)


func _first_focus() -> Control:
	return _continue if _done else _speeds[clampi(Idle.speed - 1, 0, 2)]


# --- The screen ----------------------------------------------------------------

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.03, 0.06, 0.94)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		safe.add_theme_constant_override("margin_" + side, 12)
	for side: String in ["top", "bottom"]:
		safe.add_theme_constant_override("margin_" + side, 10)
	add_child(safe)
	var page := VBoxContainer.new()
	page.name = "Page"
	page.add_theme_constant_override("separation", 8)
	safe.add_child(page)

	page.add_child(_top_bar())
	page.add_child(_ring())
	# The ring is built once it is in the tree: a camera that is not in a world cannot look at one.
	_stage.build(battle)
	_log_panel = _log_box()
	page.add_child(_log_panel)
	page.add_child(_bottom_bar())
	visibility_changed.connect(_on_visibility)


func _top_bar() -> Control:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var heading := Label.new()
	heading.theme_type_variation = &"PanelHeading"
	heading.text = title_text
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(heading)
	_banner = Label.new()
	_banner.theme_type_variation = &"Heading"
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_banner)
	for rate in 3:
		var button := Button.new()
		button.text = "%dx" % (rate + 1)
		button.theme_type_variation = &"QuietButton"
		button.custom_minimum_size = Vector2(58, 42)
		button.pressed.connect(_set_speed.bind(rate + 1))
		top.add_child(button)
		_speeds.append(button)
	_skip = Button.new()
	_skip.text = tr("Skip")
	_skip.theme_type_variation = &"QuietButton"
	_skip.custom_minimum_size = Vector2(88, 42)
	_skip.pressed.connect(_on_skip)
	top.add_child(_skip)
	return top


## The ring itself: a real 3D view stretched to most of the screen, with the bars drawn on top.
func _ring() -> Control:
	var holder := Control.new()
	holder.name = "RingHolder"
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_stretch_ratio = 3.4
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage = IdleStage.new()
	_stage.name = "Ring"
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_stage)
	_bars = Control.new()
	_bars.name = "Bars"
	_bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.draw.connect(_draw_bars)
	holder.add_child(_bars)
	return holder


func _log_box() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	panel.custom_minimum_size = Vector2(0, 86)
	panel.visible = false
	_log = RichTextLabel.new()
	_log.theme_type_variation = &"PanelSmall"
	_log.bbcode_enabled = false
	_log.scroll_following = true
	_log.fit_content = false
	panel.add_child(_log)
	return panel


func _bottom_bar() -> Control:
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	_ticker = Label.new()
	_ticker.theme_type_variation = &"PanelSmall"
	_ticker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ticker.clip_text = true
	_ticker.text = tr("The formations close.")
	bottom.add_child(_ticker)
	_log_toggle = Button.new()
	_log_toggle.text = tr("Log")
	_log_toggle.theme_type_variation = &"QuietButton"
	_log_toggle.custom_minimum_size = Vector2(84, 48)
	_log_toggle.toggle_mode = true
	_log_toggle.toggled.connect(_on_log_toggled)
	bottom.add_child(_log_toggle)
	_continue = Button.new()
	_continue.text = tr("Continue")
	_continue.custom_minimum_size = Vector2(180, 48)
	_continue.disabled = true
	_continue.pressed.connect(_on_continue)
	bottom.add_child(_continue)
	return bottom


# --- Running it ----------------------------------------------------------------

func _process(delta: float) -> void:
	if battle == null or _done or _stage == null:
		return
	battle.speed = float(Idle.speed)
	var events := battle.step(delta)
	for event: Dictionary in events:
		_play(event)
	if _bars != null:
		_bars.queue_redraw()
	if battle.over:
		_finish()


func _set_speed(rate: int) -> void:
	Idle.speed = clampi(rate, 1, 3)
	if battle != null:
		battle.speed = float(Idle.speed)
	for i in _speeds.size():
		_speeds[i].disabled = i + 1 == Idle.speed


func _unit_of(side: int, slot: int) -> Dictionary:
	for unit: Dictionary in (battle.allies if side == 0 else battle.foes):
		if int(unit["slot"]) == slot:
			return unit
	return {}


func _play(event: Dictionary) -> void:
	var side := int(event.get("side", 0))
	var slot := int(event.get("slot", 0))
	var unit := _unit_of(side, slot)
	var who := String(unit.get("name", "?"))
	match String(event.get("kind", "")):
		"hit":
			var from_side := int(event.get("from", 1 - side))
			var from_slot := int(event.get("from_slot", 0))
			var actor := _unit_of(from_side, from_slot)
			var role := IdleBattle.role_of(actor) if not actor.is_empty() else "dps"
			_stage.strike(from_side, from_slot, side, slot, int(event.get("amount", 0)), role == "mage" or role == "support")
			_say("%s → %s  %d" % [String(actor.get("name", "?")), who, int(event.get("amount", 0))])
		"block":
			_stage.blocked(side, slot, int(event.get("amount", 0)))
		"heal":
			_stage.heal_burst(side, slot, int(event.get("amount", 0)))
			_say("%s +%d" % [who, int(event.get("amount", 0))])
		"down":
			_stage.down(side, slot)
			_say(tr("%s falls") % who)
		"ult":
			_stage.ultimate(side, slot)
			_flash()
			var character := Roster.character(StringName(unit.get("id", "")))
			var title := tr(character.ultimate_title) if character != null else tr("an Ultimate")
			_say(tr("%s unleashes %s") % [who, title])
		"end":
			pass


func _say(line: String) -> void:
	_ticker.text = line
	_lines.append(line)
	while _lines.size() > 60:
		_lines.pop_front()
	if _log != null:
		_log.text = "\n".join(_lines)


func _flash() -> void:
	if _dim == null:
		return
	_dim.color = Color(0.9, 0.75, 1.0, 0.22)
	var tween := create_tween()
	tween.tween_property(_dim, "color", Color(0.02, 0.03, 0.06, 0.94), 0.45)


# --- Health and Rage over every head -------------------------------------------

func _draw_bars() -> void:
	if battle == null or _stage == null or _bars == null:
		return
	# The bars live on the overlay control, and its `draw` signal is what draws them: the calls have
	# to go through `_bars`, not through this screen, or the canvas refuses them.
	var canvas := _bars
	var font := canvas.get_theme_font(&"font", &"PanelSmall")
	var font_size := canvas.get_theme_font_size(&"font_size", &"PanelSmall")
	for info: Dictionary in _stage.units.values():
		var unit: Dictionary = info["unit"]
		if not bool(unit["alive"]):
			continue
		var at := _stage.screen_above(int(unit["side"]), int(unit["slot"]))
		if at.x < -50.0:
			continue
		var ally := int(unit["side"]) == 0
		var share := clampf(float(unit["hp"]) / maxf(1.0, float(unit["max_hp"])), 0.0, 1.0)
		var block := Vector2(at.x - BAR_WIDTH * 0.5, at.y)
		# The name, so a watcher knows who is who without a list.
		var label := String(unit["name"])
		if bool(unit.get("boss", false)):
			label = "★ " + label
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		canvas.draw_string(font, block + Vector2(BAR_WIDTH * 0.5 - width * 0.5, -4), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.86, 0.92, 1.0))
		# Health.
		canvas.draw_rect(Rect2(block, Vector2(BAR_WIDTH, BAR_HEIGHT)), Color(0.03, 0.04, 0.07, 0.85))
		var tint := Color(0.42, 0.92, 0.62) if ally else Color(0.96, 0.42, 0.44)
		canvas.draw_rect(Rect2(block + Vector2(1, 1), Vector2((BAR_WIDTH - 2) * share, BAR_HEIGHT - 2)), tint)
		# Rage, and a bright tip when it is full.
		var rage := clampf(float(unit["rage"]) / IdleBattle.RAGE_MAX, 0.0, 1.0)
		var under := block + Vector2(0, BAR_HEIGHT + 1)
		canvas.draw_rect(Rect2(under, Vector2(BAR_WIDTH, RAGE_HEIGHT)), Color(0.05, 0.05, 0.09, 0.85))
		canvas.draw_rect(Rect2(under + Vector2(1, 1), Vector2((BAR_WIDTH - 2) * rage, RAGE_HEIGHT - 2)),
			Color(1.0, 0.82, 0.32) if rage < 1.0 else Color(1.0, 0.96, 0.7))
		# A shield, if the fighter is carrying one.
		var shield := float(unit.get("shield", 0.0))
		if shield > 0.0:
			canvas.draw_rect(Rect2(block + Vector2(0, -2), Vector2(BAR_WIDTH * clampf(shield / 120.0, 0.0, 1.0), 2)),
				Color(0.72, 0.9, 1.0, 0.9))


# --- Ending --------------------------------------------------------------------

func _on_log_toggled(on: bool) -> void:
	_log_panel.visible = on


func _on_skip() -> void:
	if battle == null or _done:
		return
	battle.settle()
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	_sync_down()
	if battle.won:
		_stage.victory()
	_skip.disabled = true
	for button in _speeds:
		button.disabled = true
	_continue.disabled = false
	_banner.text = tr("Victory") if battle.won else tr("Defeat")
	_banner.add_theme_color_override("font_color", Color(0.62, 1.0, 0.7) if battle.won else Color(1.0, 0.55, 0.55))
	_ticker.text = tr("The stage is yours") if battle.won else tr("Your squad was beaten")
	if GamepadManager.wants_focus():
		_continue.grab_focus()


## When a fight is settled in one go, the ring still has to show who fell.
func _sync_down() -> void:
	for key: String in _stage.units.keys():
		var info: Dictionary = _stage.units[key]
		var unit: Dictionary = info["unit"]
		if not bool(unit["alive"]) and not bool(info["down"]):
			_stage.down(int(unit["side"]), int(unit["slot"]))
	if _bars != null:
		_bars.queue_redraw()


func _on_continue() -> void:
	var result := battle != null and battle.won
	AudioManager.play_music(&"idle_lobby")
	finished.emit(result)
	if is_instance_valid(self):
		GamepadManager.close_scope(self)
		queue_free()


## The ring stops drawing the moment this screen is put away, which is most of the phone's saving.
func _on_visibility() -> void:
	if not is_instance_valid(_stage):
		return
	if is_visible_in_tree():
		_stage.resume()
	else:
		_stage.pause()


func _exit_tree() -> void:
	if is_instance_valid(_stage):
		_stage.pause()
