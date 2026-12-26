class_name SwarmPanel
extends VBoxContainer
## What a run of the Abyssal Swarm shows under the health bar: level and experience, the clock,
## and everything that has been gathered so far.

const BAR := Vector2(320, 16)

var _arena: SwarmArena
var _level: Label
var _bar: ProgressBar
var _clock: Label
var _skills: HBoxContainer
var _relics: HBoxContainer
var _shown_second: int = -1
var _shown_kills: int = -1


func setup(arena: SwarmArena) -> void:
	_arena = arena
	arena.arsenal.learned.connect(_on_learned)
	arena.arsenal.changed.connect(_refresh)
	_on_learned(0, SwarmArsenal.needed_for(1), 1)
	_refresh()


func _init() -> void:
	name = "SwarmPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 6)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 10)
	add_child(row)
	_level = _label(row, 20)
	_level.custom_minimum_size = Vector2(50, 0)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = BAR
	_bar.step = 0.001
	_bar.max_value = 1.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("63d8ff")
	fill.set_corner_radius_all(3)
	var back := StyleBoxFlat.new()
	back.bg_color = Color("0c1120")
	back.border_color = Color("33507a")
	back.set_border_width_all(1)
	back.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override(&"fill", fill)
	_bar.add_theme_stylebox_override(&"background", back)
	row.add_child(_bar)
	_clock = _label(self, 20)
	_skills = HBoxContainer.new()
	_relics = HBoxContainer.new()
	for list: HBoxContainer in [_skills, _relics]:
		list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		list.add_theme_constant_override(&"separation", 6)
		add_child(list)


func _label(parent: Node, points: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"HudText"
	label.add_theme_font_size_override(&"font_size", points)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	parent.add_child(label)
	return label


static func clock_text(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]


func _process(_delta: float) -> void:
	if _arena == null:
		return
	var second := int(_arena.director_of_swarm().time)
	if second != _shown_second or _arena.knockouts != _shown_kills:
		_shown_second = second
		_shown_kills = _arena.knockouts
		_write_clock()


func _write_clock() -> void:
	_clock.text = "%s     %s" % [clock_text(_shown_second), tr("%d defeated") % _shown_kills]


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _arena != null:
		_write_clock()
		_on_learned(_arena.arsenal.experience, SwarmArsenal.needed_for(_arena.arsenal.level), _arena.arsenal.level)


func _on_learned(experience: int, needed: int, level: int) -> void:
	_level.text = tr("Lv %d") % level
	_bar.value = float(experience) / needed


func _refresh() -> void:
	for pair: Array in [[_skills, _arena.arsenal.skills, 46.0], [_relics, _arena.arsenal.relics, 36.0]]:
		var list: HBoxContainer = pair[0]
		var owned: Dictionary = pair[1]
		for id: StringName in owned:
			var glyph := list.get_node_or_null(String(id)) as RelicGlyph
			if glyph == null:
				glyph = RelicGlyph.make(id, pair[2])
				glyph.name = String(id)
				list.add_child(glyph)
			glyph.level = owned[id]
			glyph.awakened = _arena.arsenal.awakened.has(id)
