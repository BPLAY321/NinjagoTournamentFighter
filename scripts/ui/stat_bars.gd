class_name StatBars
extends RefCounted
## Fills a two-column grid with labelled bars for a fighter's stats, upgrades included.


static func fill(grid: GridContainer, data: CharacterData) -> void:
	for child in grid.get_children():
		child.queue_free()
	var id := String(data.id)
	_row(grid, "Wax", data.health * (1.0 + 0.08 * Save.level(id, "health")), 400.0)
	_row(grid, "Heat", data.power * (1.0 + 0.07 * Save.level(id, "power")), 31.0)
	_row(grid, "Draught", data.speed * (1.0 + 0.02 * Save.level(id, "speed")) - 4.0, 6.5)
	_row(grid, "Flare", data.flare * (1.0 + 0.06 * Save.level(id, "flare")), 2.2)


static func _row(grid: GridContainer, title: String, value: float, top: float) -> void:
	var label := Label.new()
	label.theme_type_variation = &"HudText"
	label.add_theme_font_size_override(&"font_size", 20)
	label.text = title
	label.custom_minimum_size.x = 84
	grid.add_child(label)
	var bar := ProgressBar.new()
	bar.theme_type_variation = &"StatBar"
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = top
	bar.step = 0.01
	bar.value = clampf(value, 0.0, top)
	grid.add_child(bar)
