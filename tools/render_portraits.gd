extends Node
## Bakes assets/portraits/atlas.png from the real fighter models. Run this scene after adding or
## restyling a fighter, then set `portrait` in their .tres to the cell number it prints.
## Needs a real renderer (not --headless).

const COLUMNS := 10
const CELL := Vector2i(176, 192)


func _ready() -> void:
	var view := SubViewport.new()
	view.size = CELL * 2
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, 208, 0)
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 21.5
	view.add_child(camera)
	var rig := FighterRig.new()
	view.add_child(rig)
	var fighters := Roster.characters
	var atlas := Image.create(CELL.x * COLUMNS, CELL.y * ceili(fighters.size() / float(COLUMNS)), false, Image.FORMAT_RGBA8)
	for i in fighters.size():
		var data := fighters[i]
		rig.build(data)
		rig.play(&"portrait")
		rig.set_process(false)
		rig.rotation.y = 0.32
		for k in 40:
			rig._process(1.0 / 60.0)
		rig._blink = 2.0
		rig._process(0.0)
		var size := data.scale
		camera.position = Vector3(0, 1.56, -2.05) * size
		camera.look_at(Vector3(0, 1.55, 0) * size)
		for k in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture := view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		picture.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(picture, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % COLUMNS, i / COLUMNS) * CELL)
		print("CELL %d %s" % [i, data.id])
	atlas.save_png("res://assets/portraits/atlas.png")
	get_tree().quit()
