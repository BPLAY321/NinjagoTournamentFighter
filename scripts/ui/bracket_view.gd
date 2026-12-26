class_name BracketView
extends Control
## Draws one Night's bracket: you on the left, then the gang, the rival and the champion.

var _chapter: ChapterData


func show_chapter(chapter: ChapterData) -> void:
	_chapter = chapter
	queue_redraw()


func _draw() -> void:
	if _chapter == null:
		return
	var font := get_theme_font(&"font", &"PanelBold")
	var rival := Roster.character(_chapter.rival)
	var champion := Roster.character(_chapter.champion)
	var minion := Roster.character(StringName(_chapter.minions[0]))
	var second := Roster.character(StringName(_chapter.minions[1]))
	var player := Save.selected_character()
	var columns: Array[Array] = [
		["You", player.display_name, [player], 40.0],
		["Round 1", rival.faction, [minion, second], 30.0],
		["Round 2", rival.display_name, [rival], 38.0],
		["Final", champion.display_name, [champion], 48.0],
	]
	var step := size.x / columns.size()
	var middle := size.y * 0.47
	var line := Color("67d8ee", 0.55)
	for i in columns.size() - 1:
		var from := Vector2(step * (i + 0.5), middle)
		var to := Vector2(step * (i + 1.5), middle)
		draw_line(from, to, line, 5.0, true)
		var tip := from.lerp(to, 0.5)
		draw_colored_polygon([tip + Vector2(12, 0), tip + Vector2(-8, -11), tip + Vector2(-8, 11)], line)
	for i in columns.size():
		var center := Vector2(step * (i + 0.5), middle)
		var faces: Array = columns[i][2]
		var unit: float = columns[i][3]
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("0e131e", 0.9)
		plate.set_corner_radius_all(5)
		plate.set_border_width_all(2)
		plate.border_color = Color("f0b856") if i == 0 else ElementLibrary.color((faces[0] as CharacterData).element)
		var half := Vector2(minf(step * 0.41, unit * 2.2 + faces.size() * 10.0), unit * 2.1)
		draw_style_box(plate, Rect2(center - half, half * 2.0))
		for n in faces.size():
			var shift := (n - (faces.size() - 1) * 0.5) * unit * 2.0
			FighterPortrait.draw(self, center + Vector2(shift, unit * 0.05), unit * 1.05, faces[n], false)
		draw_string(font, Vector2(center.x - step * 0.5, center.y - half.y - 14), tr(columns[i][0]), HORIZONTAL_ALIGNMENT_CENTER, step, 24, Color("f5cc7d"))
		draw_multiline_string(font, Vector2(center.x - step * 0.46, center.y + half.y + 28), tr(columns[i][1]), HORIZONTAL_ALIGNMENT_CENTER, step * 0.92, 21, 2, Color("ecf1fa"), TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
