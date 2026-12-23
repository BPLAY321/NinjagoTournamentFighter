extends Node
func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_jpg("user://shots/%s.jpg" % name, 0.82)
	print("shot ", name, " ", img.get_size())
func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	Save.save_path = "user://shots.json"; Save.reset(); Save.add_glims(4200); Save.nights_cleared = 4
	Save.unlocked.append("grandmother_oil"); Save.suits_owned["tamsin_wick"] = ["wyrmlight", "brassplate"]
	for pair in [["menu", Game.MENU], ["select", Game.SELECT], ["shop", Game.SHOP], ["bracket", Game.BRACKET]]:
		var s: Node = load(pair[1]).instantiate(); add_child(s); await _wait(50); await _snap(pair[0])
		if pair[0] == "menu": s._settings.open(); await _wait(3); await _snap("settings")
		if pair[0] == "select": s._browser.current_tab = 5; s._view("vitra"); await _wait(60); await _snap("select5")
		if pair[0] == "shop": s._tabs.current_tab = 1; Save.wear_suit("tamsin_wick", "wyrmlight"); s._refresh(); await _wait(60); await _snap("shop_suits")
		s.queue_free(); await _wait(3)
	var plan := [[1, "tamsin_wick", 170], [5, "juno_kiln", 330], [8, "wren_halyard", 300], [10, "quill_vesper", 300], [12, "dot_trapeze", 260], [16, "nocturne", 300], [3, "odile_brine", 240]]
	for p in plan:
		Save.selected = p[1]; Game.chapter = p[0]; Game.mode = Game.Mode.TOURNAMENT
		var a: Arena = load(Game.ARENA).instantiate(); add_child(a)
		var bot = load("res://tests/smoke_test.gd").Bot.new(); bot.arena = a; add_child(bot)
		a.player.max_health = 9999; a.player.health = 7000
		await _wait(p[2]); await _snap("night%d_a" % p[0])
		a.player.gain_flare(999); a.player.press(&"flare"); await _wait(45); await _snap("night%d_flare" % p[0])
		a.director.stop()
		for e in a.enemies.duplicate(): e.queue_free()
		a.enemies.clear()
		await _wait(60)
		var b := a.spawn_enemy(a.chapter.champion, 1.0, 0.2, Vector3(0, 0.1, -3.5)); a.player.global_position = Vector3(-1, 0.1, 1)
		await _wait(20); b._start_pattern(); await _wait(34); await _snap("night%d_boss" % p[0])
		if p[0] == 1:
			a.hud.pause(); await _wait(3); await _snap("pause"); a.hud.resume(); a.finish(true); await _wait(140); await _snap("results")
		bot.queue_free(); a.queue_free(); await _wait(3)
	get_tree().quit()
