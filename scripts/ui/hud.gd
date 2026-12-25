class_name Hud
extends CanvasLayer
## In-fight overlay: bars, messages, touch controls, pause menu and results.

@onready var _name: Label = %FighterName
@onready var _health: ProgressBar = %Health
@onready var _glims: GlimCounter = %Glims
@onready var _round: Label = %Round
@onready var _foes: Label = %Foes
@onready var _boss_panel: VBoxContainer = %BossPanel
@onready var _chain: Label = %Chain
@onready var _banner: VBoxContainer = %Banner
@onready var _banner_title: Label = %BannerTitle
@onready var _banner_detail: Label = %BannerDetail
@onready var _controls: Control = %Controls
@onready var _stick: TouchStick = %Stick
@onready var _attack: TouchButton = %Attack
@onready var _jump: TouchButton = %Jump
@onready var _guard: TouchButton = %Guard
@onready var _flare: TouchButton = %Flare
@onready var _heavy: TouchButton = %Heavy
@onready var _pause_menu: Control = %PauseMenu
@onready var _results: ResultsPanel = %Results

var _arena: Arena
var _banner_tween: Tween
var _chain_tween: Tween
var _round_shown: int = 1
var _round_total: int = 0
var _foes_left: int = 0
var _skills: SkillBar
var _draft: DraftPanel
var _panel: SwarmPanel
var _fade: Tween


func setup(arena: Arena) -> void:
	_arena = arena
	var player := arena.player
	_name.text = player.data.display_name
	_health.max_value = player.max_health
	_health.value = player.health
	_glims.show_value(0)
	_flare.charge = 0.0
	if arena is SwarmArena:
		_set_up_swarm(arena as SwarmArena)
	_skills.set_charge(&"flare", 0.0)
	player.health_changed.connect(_on_health)
	player.flare_changed.connect(func(current: float, top: float) -> void:
		_flare.charge = current / top
		_skills.set_charge(&"flare", current / top))
	player.heavy_changed.connect(func(ready: float) -> void:
		_heavy.charge = ready
		_skills.set_charge(&"heavy", ready))
	player.combo_changed.connect(_on_chain)
	arena.glims_collected.connect(_glims.show_value)
	arena.announced.connect(_announce)
	arena.foes_changed.connect(_on_foes)
	arena.champion_arrived.connect(_watch_boss)
	arena.match_ended.connect(_on_match_ended)
	arena.director.round_changed.connect(_on_round)
	_stick.moved.connect(player.set_move)
	for pair: Array in [[_attack, &"guard" if arena is SwarmArena else &"attack"], [_heavy, &"heavy"], [_jump, &"jump"], [_guard, &"guard"], [_flare, &"flare"]]:
		var button: TouchButton = pair[0]
		button.pressed.connect(player.press.bind(pair[1]))
		button.released.connect(player.release.bind(pair[1]))


## In the Abyssal Swarm the weapon strikes by itself: the big button dashes, the rest rests.
func _set_up_swarm(arena: SwarmArena) -> void:
	_attack.icon = TouchButton.Icon.DASH
	_attack.tint = Color("66c7f2")
	for button: TouchButton in [_jump, _guard, _heavy]:
		button.hide()
	_flare.position.x -= 14.0
	_skills.queue_free()
	_skills = SkillBar.new(SkillBar.SWARM_SKILLS)
	$Safe/Frame.add_child(_skills)
	_on_device(GamepadManager.device)
	%Moves.text = "Your weapon and your skills strike by themselves.\nGather shards to choose new skills and relics.\nA full skill awakens once you carry its relic."
	for bar in %Resume.get_parent().find_children("Moves*", "HBoxContainer", false, false):
		bar.queue_free()
	var bar := PromptBar.make([[&"move", "Move"], [&"guard", "Dash"], [&"flare", "Ultimate"]])
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	%Resume.get_parent().add_child(bar)
	%Resume.get_parent().move_child(bar, %Resume.get_index())
	$Safe/Frame/Status.offset_top = 82.0
	_foes.hide()
	_panel = SwarmPanel.new()
	$Safe/Frame/Status.add_child(_panel)
	$Safe/Frame/Status.move_child(_panel, 0)
	_panel.setup(arena)
	_draft = DraftPanel.new()
	add_child(_draft)
	move_child(_draft, _pause_menu.get_index())
	arena.draft_wanted.connect(func(offers: Array[Dictionary], from_chest: bool) -> void:
		_release_touch()
		_draft.open(offers, _draft_heading(arena, from_chest), arena.player.data))
	_draft.chosen.connect(arena.arsenal.take)
	# The cards reach over the status column on narrow screens.
	_draft.visibility_changed.connect(func() -> void: $Safe/Frame/Status.visible = not _draft.visible)


func _draft_heading(arena: SwarmArena, from_chest: bool) -> String:
	if from_chest:
		return tr("Relic chest")
	return tr("Choose your first skill") if arena.arsenal.level == 1 else tr("Level %d") % arena.arsenal.level


func _ready() -> void:
	_boss_panel.hide()
	_banner.modulate.a = 0.0
	_chain.modulate.a = 0.0
	_pause_menu.hide()
	_skills = SkillBar.new()
	$Safe/Frame.add_child(_skills)
	var rows := %Resume.get_parent()
	for entries: Array in [
		[[&"move", "Move"], [&"attack", "Attack"], [&"heavy", "Heavy"]],
		[[&"jump", "Jump"], [&"guard", "Dodge / Block"], [&"flare", "Ultimate"]],
	]:
		var bar := PromptBar.make(entries)
		bar.name = "Moves%s" % entries[0][0]
		bar.alignment = BoxContainer.ALIGNMENT_CENTER
		rows.add_child(bar)
		rows.move_child(bar, %Resume.get_index())
	rows.add_child(PromptBar.make([[&"ui_accept", "Select"], [&"ui_cancel", "Resume"]]))
	GamepadManager.device_changed.connect(_on_device)
	GamepadManager.pad_lost.connect(pause)
	_on_device(GamepadManager.device)
	UiMotion.wire(self)
	%Pause.pressed.connect(pause)
	%Resume.pressed.connect(resume)
	%Restart.pressed.connect(Game.restart)
	%Leave.pressed.connect(_leave)


func _unhandled_input(event: InputEvent) -> void:
	# B dodges during the fight and only means "back" while the menu is open.
	if event.is_action_pressed(&"pause") or (_pause_menu.visible and event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		toggle_pause()


## Touch controls fade away while a pad or keyboard is in use, and are back with the first touch.
func _on_device(_device: int) -> void:
	var touch := not GamepadManager.wants_focus()
	if _fade != null:
		_fade.kill()
	if touch:
		_controls.modulate.a = 1.0
	else:
		_release_touch()
		_fade = create_tween()
		_fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_fade.tween_property(_controls, "modulate:a", 0.0, 0.25)
	_skills.visible = not touch and _controls.visible


func _release_touch() -> void:
	_stick.reset()
	for button: TouchButton in [_attack, _heavy, _jump, _guard, _flare]:
		button.reset()


func toggle_pause() -> void:
	# The fight already stands still while cards are on the table.
	if _draft != null and _draft.visible:
		return
	if get_tree().paused:
		resume()
	else:
		pause()


func pause() -> void:
	if _arena == null or _arena.over or get_tree().paused:
		return
	_release_touch()
	AudioManager.play(&"tap")
	_pause_menu.show()
	UiFocus.rows([[%Resume], [%Restart], [%Leave], _pause_menu.find_child("Languages").get_children()])
	GamepadManager.open_scope(_pause_menu, func() -> Control: return %Resume, true)
	get_tree().paused = true


func resume() -> void:
	AudioManager.play(&"tap")
	_pause_menu.hide()
	GamepadManager.close_scope(_pause_menu)
	# Whoever let go of guard while the menu was open is not blocking any more.
	_arena.player.release(&"guard")
	get_tree().paused = false


## Leaving early still keeps whatever Glims were picked up.
func _leave() -> void:
	Save.add_glims(_arena.glims_earned)
	if Game.mode == Game.Mode.ENDLESS:
		Save.record_wave(_arena.director.wave - 1)
	elif _arena is SwarmArena:
		Save.record_swarm(int((_arena as SwarmArena).director_of_swarm().time), false)
	Save.save_game()
	Game.go_to(Game.MENU)


func _on_health(current: float, top: float) -> void:
	_health.max_value = top
	create_tween().tween_property(_health, "value", current, 0.15)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _arena != null:
		_on_round(_round_shown, _round_total, "")
		_on_foes(_foes_left)


func _on_foes(left: int) -> void:
	_foes_left = left
	_foes.text = tr("%d left") % left if left > 0 else ""


func _on_round(number: int, total: int, title: String) -> void:
	_round_shown = number
	_round_total = total
	if _arena is SwarmArena:
		# An endless run has no total to show, so the number stands on its own.
		_round.text = tr("Wave %d of %d") % [number, total] if total > 0 else tr("Wave %d") % number
		return
	_round.text = tr("Round %d of %d") % [number, total] if total > 0 else tr("Wave %d") % number
	_round.tooltip_text = title


func _watch_boss(fighter: Fighter) -> void:
	var bar := BossBar.new()
	bar.setup(fighter as EnemyFighter, 400.0)
	_boss_panel.add_child(bar)
	_boss_panel.show()
	fighter.knocked_out.connect(_on_boss_out)


func _on_boss_out(fighter: Fighter) -> void:
	var left := 0
	for child in _boss_panel.get_children():
		var bar := child as BossBar
		if bar.fighter == fighter:
			bar.queue_free()
		elif not bar.is_queued_for_deletion():
			left += 1
	_boss_panel.visible = left > 0


func _announce(text: String, detail: String) -> void:
	_banner_title.text = text
	_banner_detail.text = detail
	_banner_detail.visible = detail != ""
	if _banner_tween != null:
		_banner_tween.kill()
	_banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.15)
	_banner_tween.tween_interval(1.1)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.35)


func _on_chain(count: int) -> void:
	if count < 3:
		if count == 0:
			_chain.modulate.a = 0.0
		return
	_chain.text = tr("%d hits") % count
	_chain.modulate.a = 1.0
	# Grow towards the left, so the pop never leaves the screen.
	_chain.pivot_offset = _chain.size * Vector2(1.0, 0.5)
	if _chain_tween != null:
		_chain_tween.kill()
	_chain.scale = Vector2.ONE * 1.3
	_chain_tween = create_tween()
	_chain_tween.tween_property(_chain, "scale", Vector2.ONE, 0.15)


func _on_match_ended(result: Dictionary) -> void:
	_stick.reset()
	_controls.hide()
	_skills.hide()
	%Pause.hide()
	_results.show_result(result)
