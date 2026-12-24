class_name BossBar
extends VBoxContainer
## One boss on the HUD: name, affix badges and a health bar with a slower ghost bar behind it.

var fighter: EnemyFighter

var _name := Label.new()
var _bar := ProgressBar.new()
var _ghost := ProgressBar.new()
var _tween: Tween


func setup(p_fighter: EnemyFighter, width: float) -> void:
	fighter = p_fighter
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)
	custom_minimum_size.x = width
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_name.theme_type_variation = &"HudText"
	_name.text = fighter.data.display_name
	row.add_child(_name)
	for kind in fighter.affixes:
		row.add_child(_badge(kind))
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(width, 20)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	for bar: ProgressBar in [_ghost, _bar]:
		bar.theme_type_variation = &"BossBar"
		bar.show_percentage = false
		bar.step = 0.01
		bar.max_value = fighter.max_health
		bar.value = fighter.health
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.add_child(bar)
	_ghost.modulate = Color(1.0, 0.9, 0.7, 0.55)
	_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	fighter.health_changed.connect(_on_health)


func _badge(kind: int) -> Control:
	var tone := BossAffix.color(kind)
	var badge := Label.new()
	badge.name = "Affix%d" % kind
	badge.theme_type_variation = &"HudText"
	badge.text = BossAffix.title(kind)
	badge.add_theme_font_size_override("font_size", 17)
	badge.add_theme_color_override("font_color", tone.lightened(0.35))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(tone.darkened(0.72), 0.86)
	box.border_color = Color(tone, 0.9)
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 1
	box.content_margin_bottom = 1
	badge.add_theme_stylebox_override("normal", box)
	return badge


func _on_health(current: float, _top: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_bar, "value", current, 0.10)
	_tween.tween_interval(0.25)
	_tween.tween_property(_ghost, "value", current, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
