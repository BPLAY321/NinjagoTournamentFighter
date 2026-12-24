class_name SkillBar
extends HBoxContainer
## What the fighter can do, bottom right, for players without touch controls: one small picture
## per action with the button that triggers it, and how far a resting skill has recovered.

const SKILLS: Array[Array] = [
	[&"attack", TouchButton.Icon.ATTACK, Color("ed4554")],
	[&"heavy", TouchButton.Icon.HEAVY, Color("c773f5")],
	[&"jump", TouchButton.Icon.JUMP, Color("5cdbb8")],
	[&"guard", TouchButton.Icon.GUARD, Color("66c7f2")],
	[&"flare", TouchButton.Icon.FLARE, Color("f5ba54")],
]

## The Abyssal Swarm fights by itself: only the dash and the ultimate are left to press.
const SWARM_SKILLS: Array[Array] = [
	[&"guard", TouchButton.Icon.DASH, Color("66c7f2")],
	[&"flare", TouchButton.Icon.FLARE, Color("f5ba54")],
]

var _pictures: Dictionary = {}


func _init(skills: Array[Array] = SKILLS) -> void:
	name = "SkillBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 14)
	for skill in skills:
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override(&"separation", 4)
		column.alignment = BoxContainer.ALIGNMENT_END
		var picture := TouchButton.new()
		picture.passive = true
		picture.icon = skill[1]
		picture.tint = skill[2]
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.custom_minimum_size = Vector2.ONE * (82.0 if skill[0] == &"flare" else 64.0)
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(picture)
		var badge := PromptBadge.make(skill[0], 30.0)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(badge)
		add_child(column)
		_pictures[skill[0]] = picture


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func set_charge(action: StringName, amount: float) -> void:
	if _pictures.has(action):
		(_pictures[action] as TouchButton).charge = amount
