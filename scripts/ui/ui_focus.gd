class_name UiFocus
extends RefCounted
## Spells out where the stick goes next, for the places where "the nearest button" is not obvious.


## Links a menu given as rows of controls: left and right run along a row and wrap, up and down go
## to the control at the same place in the next row that has any.
static func rows(lines: Array) -> void:
	var usable: Array[Array] = []
	for line: Array in lines:
		var kept := line.filter(func(control: Control) -> bool: return control != null and control.visible and control.focus_mode != Control.FOCUS_NONE)
		if not kept.is_empty():
			usable.append(kept)
	for r in usable.size():
		var line := usable[r]
		for c in line.size():
			var from: Control = line[c]
			# A slider needs left and right for itself.
			if not from is Range:
				link(from, SIDE_LEFT, line[posmod(c - 1, line.size())])
				link(from, SIDE_RIGHT, line[posmod(c + 1, line.size())])
			for step: Array in [[SIDE_TOP, -1], [SIDE_BOTTOM, 1]]:
				var other: Array = usable[posmod(r + int(step[1]), usable.size())]
				link(from, step[0], other[_across(c, line.size(), other.size())])


static func _across(at: int, from_size: int, to_size: int) -> int:
	return 0 if from_size <= 1 else roundi(float(at) / (from_size - 1) * (to_size - 1))


## Links cards in a grid. Leaving it to the left or upwards leads to `left` and `above`.
static func grid(cards: Array, columns: int, left: Control = null, above: Control = null) -> void:
	for i in cards.size():
		var card: Control = cards[i]
		var column := i % columns
		if column > 0:
			link(card, SIDE_LEFT, cards[i - 1])
		elif left != null:
			link(card, SIDE_LEFT, left)
		link(card, SIDE_RIGHT, cards[i + 1] if column < columns - 1 and i + 1 < cards.size() else card)
		if i >= columns:
			link(card, SIDE_TOP, cards[i - columns])
		elif above != null:
			link(card, SIDE_TOP, above)
		link(card, SIDE_BOTTOM, cards[mini(i + columns, cards.size() - 1)])


static func link(from: Control, side: Side, to: Control) -> void:
	from.set_focus_neighbor(side, from.get_path_to(to))


## The first control in `root` that can be selected and is on screen.
static func first_in(root: Node) -> Control:
	var found := all_in(root)
	for control in found:
		if not (control is BaseButton and (control as BaseButton).disabled):
			return control
	return null if found.is_empty() else found[0]


static func all_in(root: Node) -> Array[Control]:
	var found: Array[Control] = []
	for node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if control.focus_mode == Control.FOCUS_ALL and control.is_visible_in_tree():
			found.append(control)
	return found
