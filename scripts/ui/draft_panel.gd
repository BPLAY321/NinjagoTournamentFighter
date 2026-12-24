class_name DraftPanel
extends Control
## The Level-Up Relic Draft: the fight stands still, three cards, one choice.

signal chosen(offer: Dictionary)

## Taps in the heat of the fight must not choose by accident.
const SETTLE := 0.35

var _title: Label
var _cards: HBoxContainer
var _open_for: float = 0.0
var _fighter: CharacterData


func _init() -> void:
	name = "Draft"
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.07, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 20)
	middle.add_child(rows)
	_title = Label.new()
	_title.theme_type_variation = &"PanelHeading"
	_title.add_theme_font_size_override(&"font_size", 42)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_title)
	_cards = HBoxContainer.new()
	_cards.name = "Cards"
	_cards.add_theme_constant_override(&"separation", 22)
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_child(_cards)
	var bar := PromptBar.make([[&"ui_accept", "Take it"]])
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_child(bar)


func _process(delta: float) -> void:
	if visible:
		_open_for += delta


func open(offers: Array[Dictionary], heading: String, fighter: CharacterData) -> void:
	_fighter = fighter
	_open_for = 0.0
	_title.text = heading
	for old in _cards.get_children():
		_cards.remove_child(old)
		old.queue_free()
	for offer in offers:
		var card := DraftCard.new()
		card.setup(offer, fighter)
		card.pressed.connect(_choose.bind(offer))
		_cards.add_child(card)
	get_tree().paused = true
	show()
	UiFocus.rows([_cards.get_children()])
	UiMotion.wire(_cards)
	GamepadManager.open_scope(self, func() -> Control: return _cards.get_child(mini(1, _cards.get_child_count() - 1)) as Control, true)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16)
	var index := 0
	for card: DraftCard in _cards.get_children():
		card.scale = Vector2(0.86, 0.86)
		card.pivot_offset = DraftCard.SIZE * 0.5
		card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.28).set_delay(0.05 * index).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		index += 1


func _choose(offer: Dictionary) -> void:
	if not visible or _open_for < SETTLE:
		return
	hide()
	GamepadManager.close_scope(self)
	get_tree().paused = false
	AudioManager.play(&"flare" if offer["kind"] == &"awaken" else &"buy")
	chosen.emit(offer)
