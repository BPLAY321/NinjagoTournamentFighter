class_name ResultsPanel
extends Control
## End-of-match summary.

@onready var _title: Label = %ResultTitle
@onready var _story: Label = %ResultStory
@onready var _rows: GridContainer = %ResultRows
@onready var _next: Button = %ResultNext


func _ready() -> void:
	hide()
	%ResultAgain.pressed.connect(Game.restart)
	%ResultMenu.pressed.connect(func() -> void: Game.go_to(Game.MENU))
	%ResultMenu.get_parent().add_sibling(PromptBar.make([[&"ui_accept", "Select"]]))


func show_result(result: Dictionary) -> void:
	var won: bool = result["won"]
	var number: int = result["chapter"]
	_next.hide()
	if Game.mode == Game.Mode.SWARM:
		_title.text = "The Mirror is broken" if won else "The swarm closes over you"
		_story.text = "A new record. The Grimoire writes it down." if result["new_best"] else tr("Your longest night lasted %s.") % SwarmPanel.clock_text(Save.swarm_time)
	elif Game.mode == Game.Mode.ENDLESS:
		_title.text = tr("Wave %d") % result["wave"]
		_story.text = "A new best. The dojo remembers." if result["new_best"] else tr("The dojo closes for tonight. Your best is wave %d.") % Save.best_wave
	elif won:
		_title.text = tr("Night %d won") % number
		var chapter := Roster.chapter(number)
		_story.text = tr("%s bows to you.") % tr(Roster.character(chapter.champion).display_name)
		if number < Roster.chapters.size():
			_next.show()
			_next.text = tr("Night %d") % (number + 1)
			_next.pressed.connect(func() -> void: Game.start_tournament(number + 1))
		else:
			_story.text = "The sun comes up over the city."
	else:
		_title.text = "Your light went out"
		_story.text = "Someone kind relights you. Train in the Workshop and come back."
	for child in _rows.get_children():
		child.queue_free()
	_row("Glims picked up", Screen.grouped(result["glims"]))
	_row({Game.Mode.ENDLESS: "Dojo bonus", Game.Mode.SWARM: "Swarm bonus"}.get(Game.mode, "Purse"), Screen.grouped(result["bonus"]))
	_row("Knockouts", Screen.grouped(result["knockouts"]))
	if Game.mode == Game.Mode.SWARM:
		_row("Time survived", SwarmPanel.clock_text(result["time"]))
		_row("Level reached", str(result["level"]))
	else:
		_row("Longest chain", tr("%d hits") % result["best_chain"])
	show()
	UiMotion.wire(self)
	var choices := UiFocus.all_in(_next.get_parent())
	UiFocus.rows([choices])
	GamepadManager.open_scope(self, func() -> Control: return _next if _next.visible else %ResultAgain, true)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func _row(title: String, value: String) -> void:
	for pair: Array in [[title, &"PanelText", HORIZONTAL_ALIGNMENT_LEFT], [value, &"PanelBold", HORIZONTAL_ALIGNMENT_RIGHT]]:
		var label := Label.new()
		label.text = pair[0]
		label.theme_type_variation = pair[1]
		label.horizontal_alignment = pair[2]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rows.add_child(label)
