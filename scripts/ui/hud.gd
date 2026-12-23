class_name Hud
extends CanvasLayer
## In-fight overlay: bars, messages, touch controls, pause menu and results.

@onready var _name: Label = %FighterName
@onready var _health: ProgressBar = %Health
@onready var _glims: GlimCounter = %Glims
@onready var _round: Label = %Round
@onready var _foes: Label = %Foes
@onready var _boss_panel: VBoxContainer = %BossPanel
@onready var _boss_name: Label = %BossName
@onready var _boss_health: ProgressBar = %BossHealth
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
@onready var _pause_menu: Control = %PauseMenu
@onready var _results: ResultsPanel = %Results

var _arena: Arena
var _boss: Fighter
var _banner_tween: Tween
var _chain_tween: Tween
var _round_shown: int = 1
var _round_total: int = 0
var _foes_left: int = 0


func setup(arena: Arena) -> void:
	_arena = arena
	var player := arena.player
	_name.text = player.data.display_name
	_health.max_value = player.max_health
	_health.value = player.health
	_glims.show_value(0)
	_flare.charge = 0.0
	player.health_changed.connect(_on_health)
	player.flare_changed.connect(func(current: float, top: float) -> void: _flare.charge = current / top)
	player.combo_changed.connect(_on_chain)
	arena.glims_collected.connect(_glims.show_value)
	arena.announced.connect(_announce)
	arena.foes_changed.connect(_on_foes)
	arena.champion_arrived.connect(_watch_boss)
	arena.match_ended.connect(_on_match_ended)
	arena.director.round_changed.connect(_on_round)
	_stick.moved.connect(player.set_move)
	for pair: Array in [[_attack, &"attack"], [_jump, &"jump"], [_guard, &"guard"], [_flare, &"flare"]]:
		var button: TouchButton = pair[0]
		button.pressed.connect(player.press.bind(pair[1]))
		button.released.connect(player.release.bind(pair[1]))


func _ready() -> void:
	_boss_panel.hide()
	_banner.modulate.a = 0.0
	_chain.modulate.a = 0.0
	_pause_menu.hide()
	%Pause.pressed.connect(pause)
	%Resume.pressed.connect(resume)
	%Restart.pressed.connect(func() -> void: Game.go_to(Game.ARENA))
	%Leave.pressed.connect(_leave)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		toggle_pause()


func toggle_pause() -> void:
	if get_tree().paused:
		resume()
	else:
		pause()


func pause() -> void:
	if _arena == null or _arena.over or get_tree().paused:
		return
	_stick.reset()
	for button: TouchButton in [_attack, _jump, _guard, _flare]:
		button.reset()
	Sound.play(&"tap")
	_pause_menu.show()
	get_tree().paused = true


func resume() -> void:
	Sound.play(&"tap")
	_pause_menu.hide()
	get_tree().paused = false


## Leaving early still keeps whatever Glims were picked up.
func _leave() -> void:
	Save.add_glims(_arena.glims_earned)
	if Game.mode == Game.Mode.ENDLESS:
		Save.record_wave(_arena.director.wave - 1)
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
	_round.text = tr("Round %d of %d") % [number, total] if total > 0 else tr("Wave %d") % number
	_round.tooltip_text = title


func _watch_boss(fighter: Fighter) -> void:
	_boss = fighter
	_boss_name.text = fighter.data.display_name
	_boss_health.max_value = fighter.max_health
	_boss_health.value = fighter.max_health
	_boss_panel.show()
	fighter.health_changed.connect(_on_boss_health.bind(fighter))
	fighter.knocked_out.connect(_on_boss_out)


func _on_boss_health(current: float, _top: float, fighter: Fighter) -> void:
	if fighter == _boss:
		create_tween().tween_property(_boss_health, "value", current, 0.12)


func _on_boss_out(fighter: Fighter) -> void:
	if fighter == _boss:
		_boss = null
		_boss_panel.hide()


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
	%Pause.hide()
	_results.show_result(result)
