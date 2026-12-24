extends Node
## Headless end-to-end check. Run with:
##   godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
## It checks the data, builds every fighter, opens every screen, and lets a bot fight real
## matches through the same input calls the touch controls use. Exits with 1 on any failure.

const TEST_SAVE := "user://smoke_test_save.json"
const SCREENS: Array[String] = [Game.MENU, Game.SELECT, Game.SHOP, Game.BRACKET]

var _failures: int = 0
var _checks: int = 0
var _result: Dictionary = {}


func _ready() -> void:
	seed(20261223)
	Save.save_path = TEST_SAVE
	Save.reset()
	await _run()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(TEST_SAVE + suffix):
			DirAccess.remove_absolute(TEST_SAVE + suffix)
	print("\n%d checks, %d failures" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _run() -> void:
	_test_data()
	_test_audio()
	_test_dojo_plans()
	_test_save()
	await _test_languages()
	await _test_rigs()
	await _test_screens()
	await _test_layouts()
	await _test_touch_controls()
	await _test_combat_rules()
	await _test_combos()
	await _test_affixes()
	await _test_ultimates()
	await _test_boss_patterns()
	await _test_tournaments()
	await _test_endless()


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


# --- Data and saving ---------------------------------------------------------

func _test_data() -> void:
	print("Data")
	_check(Roster.chapters.size() == 16, "there are 16 Nights")
	_check(Roster.playable().size() >= 50, "there are at least 50 playable fighters")
	var names := {}
	for character in Roster.characters:
		_check(not names.has(character.display_name), "duplicate name %s" % character.display_name)
		names[character.display_name] = true
		_check(CharacterData.MODELS.has(character.weapon_model) and WeaponForge.MODELS.has(character.weapon_model) and FighterRig.COMBOS.has(character.weapon_model), "%s has a known weapon" % character.id)
		_check(character.look != null and character.portrait >= 0, "%s has a look and a portrait" % character.id)
		if character.look != null:
			for piece in character.look.hair:
				_check(AnimeBody.has_piece("hair_", piece), "%s: hair piece %s exists" % [character.id, piece])
			for piece in character.look.outfit:
				_check(AnimeBody.has_piece("wear_", piece), "%s: outfit piece %s exists" % [character.id, piece])
		_check(character.health > 0 and character.power > 0 and character.speed > 0, "%s has valid stats" % character.id)
		if character.role == CharacterData.Role.BOSS:
			_check(not character.patterns.is_empty(), "%s has patterns" % character.id)
		if character.is_playable() and not Save.STARTERS.has(String(character.id)):
			_check(character.price > 0, "%s has a price" % character.id)
	for type: int in CharacterData.WeaponType.values():
		_check(Roster.playable_with(type).size() >= 6, "%s has several fighters" % CharacterData.TYPE_NAMES[type])
	for suit in Roster.suits:
		for piece in suit.extra:
			_check(AnimeBody.has_piece("wear_", piece), "%s: piece %s exists" % [suit.id, piece])
		_check(suit.hat == "" or AnimeBody.has_piece("wear_", suit.hat), "%s: hat %s exists" % [suit.id, suit.hat])
	for chapter in Roster.chapters:
		_check(chapter.minions.size() == 2, "Night %d has two minions" % chapter.number)
		for id in chapter.minions:
			_check(Roster.has_character(StringName(id)), "minion %s exists" % id)
		_check(Roster.has_character(chapter.rival) and Roster.has_character(chapter.champion), "Night %d has a rival and champion" % chapter.number)
		for kind in chapter.props:
			_check(BreakableProp.TOUGHNESS.has(kind), "prop kind %s exists" % kind)
		_check(Roster.has_character(chapter.champion), "Night %d has a champion" % chapter.number)


func _test_audio() -> void:
	print("Audio")
	for bus: StringName in [&"Master", &"BGM", &"SFX", &"UI"]:
		_check(AudioServer.get_bus_index(bus) >= 0, "the %s bus exists" % bus)
	for song: StringName in AudioManager.SONGS:
		var music := load(AudioManager.SONGS[song]) as AudioStreamOggVorbis
		_check(music != null and music.loop, "%s music loads and loops" % song)
	for sound: StringName in AudioManager.SFX:
		for take in AudioManager.SFX[sound]:
			var path: String = AudioManager.SFX_PATH % [sound, take + 1]
			_check(ResourceLoader.exists(path) and load(path) is AudioStream, "%s exists" % path)
	for character in Roster.characters:
		for sound: StringName in [MoveSet.sound(character, false), MoveSet.sound(character, true), MoveSet.hit_sound(character)]:
			_check(AudioManager.SFX.has(sound), "%s has the sound %s" % [character.id, sound])
	# Every sound a script asks for by name has to be one of the recordings.
	var asked := RegEx.create_from_string("AudioManager\\.play\\(&\"([a-z_]+)\"")
	for folder: String in ["arena", "autoload", "combat", "ui", "visual"]:
		for file in DirAccess.get_files_at("res://scripts/" + folder):
			if file.ends_with(".gd"):
				for found in asked.search_all(FileAccess.get_file_as_string("res://scripts/%s/%s" % [folder, file])):
					_check(AudioManager.SFX.has(StringName(found.get_string(1))), "%s plays %s, which exists" % [file, found.get_string(1)])


## Draws up many Endless Dojo runs without fighting them.
func _test_dojo_plans() -> void:
	print("Endless Dojo plans")
	var bosses := {}
	var affixes := {}
	var duos := 0
	for run in 20:
		var plan := EndlessWaves.new()
		var last_boss := 0
		for wave in range(1, 31):
			var made := plan.write(wave)
			var foes: Array = made["foes"]
			_check(not foes.is_empty(), "wave %d has enemies" % wave)
			var here := 0
			for foe: Dictionary in foes:
				_check(Roster.has_character(StringName(foe["id"])), "%s exists" % foe["id"])
				if foe["rank"] == CharacterData.Role.BOSS:
					here += 1
					bosses[foe["id"]] = true
					for kind: int in foe["affixes"]:
						affixes[kind] = true
			if here > 0:
				_check(wave - last_boss >= 3 and wave - last_boss <= 5, "bosses come every 3 to 5 waves (wave %d)" % wave)
				_check(here == 1 or wave >= 10, "no boss pairs before wave 10 (wave %d)" % wave)
				last_boss = wave
				duos += int(here == 2)
	_check(bosses.size() > 40, "bosses come from the whole roster (%d seen)" % bosses.size())
	_check(affixes.size() == BossAffix.ALL.size(), "every affix turns up")
	_check(duos > 0, "boss pairs turn up")


func _test_save() -> void:
	print("Saving")
	Save.reset()
	_check(not Save.unlock("pip_halfpenny"), "cannot unlock without Glims")
	Save.add_glims(100000)
	_check(Save.unlock("pip_halfpenny"), "can unlock with Glims")
	_check(Save.glims == 100000 - Roster.character(&"pip_halfpenny").price, "unlocking costs the listed price")
	_check(not Save.unlock("drip"), "minions cannot be unlocked")
	Save.select("pip_halfpenny")
	for i in Save.MAX_LEVEL:
		_check(Save.upgrade("pip_halfpenny", "power"), "power upgrade %d" % i)
	_check(not Save.upgrade("pip_halfpenny", "power"), "upgrades stop at the maximum")
	_check(Save.buy_suit("pip_halfpenny", "comet"), "can buy a suit")
	Save.clear_night(3)
	Save.record_wave(7)
	var balance := Save.glims
	Save.save_game()
	Save.reset()
	Save.load_game()
	_check(Save.glims == balance, "Glims survive a reload")
	_check(Save.selected == "pip_halfpenny", "the chosen fighter survives a reload")
	_check(Save.level("pip_halfpenny", "power") == Save.MAX_LEVEL, "upgrades survive a reload")
	_check(Save.worn_suit("pip_halfpenny").id == &"comet", "suits survive a reload")
	_check(Save.nights_cleared == 3 and Save.best_wave == 7, "progress survives a reload")

	Save.save_game()
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string("{ this is not json")
	file.close()
	Save.load_game()
	_check(Save.glims == balance, "a damaged save falls back to the backup")

	file = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string('{"glims": "lots", "unlocked": [5, "nobody", "drip"], "upgrades": {"bodkin_rudd": {"power": 999}}, "selected": "drip", "settings": {"music": 40}}')
	file.close()
	Save.load_game()
	_check(Save.glims == 0 and Save.unlocked.size() == 2, "nonsense values are ignored")
	_check(Save.level("bodkin_rudd", "power") == Save.MAX_LEVEL, "levels are clamped")
	_check(Save.selected == Save.STARTERS[0], "an invalid selection falls back")
	_check(Save.settings["music"] <= 1.0, "volume is clamped")
	Save.reset()


# --- Languages ---------------------------------------------------------------

func _test_languages() -> void:
	print("Languages")
	var picked := LocalizationManager.language
	for pair: Array in [["ru_RU", "ru"], ["zh_Hans_CN", "zh_CN"], ["zh-TW", "zh_CN"], ["ja_JP", "ja"], ["ko", "ko"], ["en_GB", "en"], ["fr_FR", "en"], ["", "en"]]:
		_check(LocalizationManager.match_locale(pair[0]) == pair[1], "phone language '%s' picks %s" % pair)
	var texts: Array[String] = ["Tournament", "Settings", "Resume", "Nights won: %d of %d", "PARRY", "Endless Dojo", "Dojo bonus", "Boss wave", "Two bosses at once", "A challenger cuts in"]
	for kind in BossAffix.ALL:
		texts.append_array([BossAffix.title(kind), BossAffix.detail(kind)])
	for squad: int in EndlessWaves.TITLES:
		texts.append(EndlessWaves.TITLES[squad])
	for character in Roster.characters:
		for text: String in [character.display_name, character.title, character.bio, character.faction, character.weapon_name(), character.ultimate_name()]:
			if text != "" and not texts.has(text):
				texts.append(text)
	for chapter in Roster.chapters:
		texts.append_array([chapter.title, chapter.blurb, chapter.saga_name()])
	for suit in Roster.suits:
		texts.append_array([suit.display_name, suit.perk])
	for type: int in CharacterData.WeaponType.values():
		texts.append_array([CharacterData.TYPE_NAMES[type], CharacterData.TYPE_TEXT[type], FighterBrowser.SHORT_NAMES[type + 1]])
	for element: int in ElementLibrary.Element.values():
		texts.append_array([ElementLibrary.title(element), ElementLibrary.status_text(element)])
	var theme := ThemeDB.get_project_theme()
	var placeholder := RegEx.create_from_string("%[ds]")
	for code: String in LocalizationManager.LANGUAGES:
		LocalizationManager.choose(code)
		_check(TranslationServer.get_locale() == code, "%s becomes the locale" % code)
		_check(TranslationServer.get_loaded_locales().has(code), "%s is registered" % code)
		var messages := LocalizationManager.load_messages(code) if code != "en" else {}
		if code != "en":
			for text in texts:
				_check(messages.has(text), "%s translates '%s'" % [code, text])
				_check(tr(text) == str(messages.get(text, "")), "%s shows its translation of '%s'" % [code, text])
		else:
			_check(tr("Tournament") == "Tournament", "English stays English")
		# No empty boxes: some font in the chain must have every character that is shown.
		var shown: String = LocalizationManager.LANGUAGES[code]
		for key: String in messages:
			shown += messages[key]
			_check(placeholder.search_all(key).map(func(m: RegExMatch) -> String: return m.get_string()) == placeholder.search_all(messages[key]).map(func(m: RegExMatch) -> String: return m.get_string()), "%s keeps the placeholders of '%s'" % [code, key])
		for type: StringName in [&"Label", &"PanelBold", &"Button"]:
			var font := theme.get_font(&"font", type)
			var missing := ""
			for i in shown.length():
				var character := shown.unicode_at(i)
				if character > 32 and not font.has_char(character) and not missing.contains(shown[i]):
					missing += shown[i]
			_check(missing == "", "%s: the %s font can draw '%s'" % [code, type, missing])
		var label := Label.new()
		label.text = "Tournament"
		add_child(label)
		await get_tree().process_frame
		_check(label.atr(label.text) == tr("Tournament"), "labels follow the language")
		label.queue_free()
	LocalizationManager.choose("ko")
	Save.load_game()
	_check(Save.settings["language"] == "ko", "the language survives a reload")
	Save.settings["language"] = "klingon"
	LocalizationManager.apply_saved()
	_check(LocalizationManager.language == LocalizationManager.match_locale(OS.get_locale()), "an unknown language falls back to the phone's")
	LocalizationManager.choose(picked)


# --- Visuals and menus -------------------------------------------------------

func _test_rigs() -> void:
	print("Rigs")
	var rig := FighterRig.new()
	add_child(rig)
	for character in Roster.characters:
		rig.build(character)
		for step in MoveSet.of(character).size():
			rig.play_attack(step, 0.1)
			await get_tree().process_frame
		_check(rig.find_child("Bones", true, false) is Skeleton3D, "%s builds a rig" % character.id)
	for suit in Roster.suits:
		rig.build(Roster.character(&"tamsin_wick"), suit)
		await get_tree().process_frame
	for anim: StringName in [&"windup", &"slam", &"block", &"dodge", &"hurt", &"stunned", &"cast", &"channel", &"cheer", &"ko"]:
		rig.play(anim, 0.1)
		await _frames(4)
	rig.queue_free()


func _test_screens() -> void:
	print("Screens")
	Save.add_glims(5000)
	for path in SCREENS:
		var screen := (load(path) as PackedScene).instantiate()
		add_child(screen)
		await _frames(6)
		_check(screen.is_inside_tree(), "%s opens" % path)
		var browser := screen.find_child("Browser", true, false) as FighterBrowser
		if browser != null:
			_check(browser.get_tab_count() == CharacterData.WeaponType.size() + 1, "one tab for all fighters and one per weapon type")
			for tab in browser.get_tab_count():
				browser.current_tab = tab
				await get_tree().process_frame
			browser.picked.emit("grandmother_oil")
			(screen.find_child("Action", true, false) as Button).pressed.emit()
			_check(Save.selected == "grandmother_oil", "the select screen unlocks and chooses a fighter")
		var tabs := screen.find_child("Tabs", true, false) as TabContainer
		if tabs != null:
			_check(screen.find_child("TrainingList", true, false).get_child_count() >= 4, "training lists every stat")
			screen.call(&"_train", "health")
			_check(Save.level("grandmother_oil", "health") == 1, "the Workshop trains stats")
			await _frames(3)
		screen.queue_free()
		await _frames(2)
	Save.reset()


## Every menu has to fit a 16:9 phone in every language, with the longest names on show.
func _test_layouts() -> void:
	print("Layouts")
	var root := get_tree().root
	var scaling := root.content_scale_mode
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var phone := SubViewport.new()
	phone.size = Vector2i(1280, 720)
	add_child(phone)
	var picked := LocalizationManager.language
	Save.unlocked.append_array(["the_beast", "rapunzel"])
	for code: String in LocalizationManager.LANGUAGES:
		LocalizationManager.choose(code)
		for id: String in ["the_beast", "rapunzel"]:
			Save.selected = id
			for path in SCREENS:
				var screen := (load(path) as PackedScene).instantiate()
				phone.add_child(screen)
				await get_tree().create_timer(0.7).timeout
				var safe := screen.get_node("Safe") as Control
				_check(Rect2(-1, -1, 1282, 722).encloses(safe.get_global_rect()), "%s fits the screen in %s as %s (%s)" % [path.get_file(), code, id, safe.get_global_rect()])
				screen.queue_free()
				await get_tree().process_frame
	LocalizationManager.choose(picked)
	phone.queue_free()
	root.content_scale_mode = scaling
	Save.reset()


# --- Fighting ----------------------------------------------------------------

func _open_arena(mode: Game.Mode, chapter: int) -> Arena:
	Game.mode = mode
	Game.chapter = chapter
	_result = {}
	var arena := (load(Game.ARENA) as PackedScene).instantiate() as Arena
	add_child(arena)
	arena.match_ended.connect(func(result: Dictionary) -> void: _result = result)
	await _frames(3)
	return arena


func _close_arena(arena: Arena) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	arena.queue_free()
	await _frames(3)


## An arena with no waves, for testing one thing at a time.
func _open_sandbox(fighter: String) -> Arena:
	if not Save.unlocked.has(fighter):
		Save.unlocked.append(fighter)
	Save.selected = fighter
	var arena := await _open_arena(Game.Mode.TOURNAMENT, 1)
	arena.director.stop()
	return arena


func _touch(at: Vector2, finger: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.index = finger
	event.pressed = down
	get_viewport().push_input(event, true)


func _drag(at: Vector2, finger: int) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at
	event.index = finger
	get_viewport().push_input(event, true)


func _test_touch_controls() -> void:
	print("Touch controls")
	var arena := await _open_sandbox("tamsin_wick")
	var player := arena.player
	var attack := arena.hud.find_child("Attack", true, false) as TouchButton
	var guard := arena.hud.find_child("Guard", true, false) as TouchButton
	var stick := arena.hud.find_child("Stick", true, false) as TouchStick
	var thumb := stick.get_global_rect().get_center()
	var start := player.global_position
	_touch(thumb, 0, true)
	_drag(thumb + Vector2(90, 0), 0)
	await _frames(20)
	_check(player.global_position.x > start.x + 1.0, "dragging the stick right walks right")
	_touch(attack.get_global_rect().get_center(), 1, true)
	await _frames(3)
	_check(player.state == Fighter.State.ATTACK, "a second finger can attack while the first one steers")
	_touch(attack.get_global_rect().get_center(), 1, false)
	_touch(thumb, 0, false)
	await _frames(50)
	_check(player.wish_direction.is_zero_approx(), "letting go of the stick stops")
	_touch(guard.get_global_rect().get_center(), 2, true)
	await _frames(4)
	_check(player.state == Fighter.State.BLOCK, "guard while standing still blocks")
	_touch(guard.get_global_rect().get_center(), 2, false)
	await _frames(4)
	_check(player.state == Fighter.State.IDLE, "letting go of guard stops blocking")
	player.set_move(Vector2.RIGHT)
	player.press(&"guard")
	await _frames(3)
	_check(player.state == Fighter.State.DODGE, "guard while moving dodges")
	arena.hud.pause()
	_check(get_tree().paused, "the pause button pauses")
	arena.hud.resume()
	_check(not get_tree().paused, "resume resumes")
	for expected: bool in [true, false]:
		var escape := InputEventAction.new()
		escape.action = &"ui_cancel"
		escape.pressed = true
		Input.parse_input_event(escape)
		await _frames(2)
		_check(get_tree().paused == expected, "Escape %s" % ("pauses" if expected else "resumes"))
	get_tree().paused = false
	await _close_arena(arena)


func _test_combat_rules() -> void:
	print("Combat rules")
	var arena := await _open_sandbox("tamsin_wick")
	var player := arena.player
	player.global_position = Vector3(0, 0.1, 0)
	var dummy := arena.spawn_enemy(&"market_tough", 50.0, 1.0, Vector3(0, 0.1, -1.5))
	dummy.set_physics_process(false)
	await _frames(5)
	var steps := {}
	for i in 120:
		player.press(&"attack")
		await _frames(1)
		if player.state == Fighter.State.ATTACK:
			steps[player.combo_step] = true
	_check(steps.size() == 3, "holding attack runs the full three-hit combo")
	_check(dummy.health < dummy.max_health, "attacks damage enemies")
	_check(player.flare > 0.0, "hits fill the Flare")

	await _frames(40)
	var before := dummy.health
	player.global_position = Vector3(1.5, 0.1, -1.5)
	player.press(&"jump")
	await _frames(12)
	_check(player.state == Fighter.State.AIR, "jump leaves the ground")
	player.press(&"attack")
	await _frames(40)
	_check(dummy.health < before, "attacking in the air slams the ground")
	_check(player.is_on_floor(), "the slam lands")

	await _frames(40)
	var hit := func() -> HitInfo:
		var info := HitInfo.create(20.0, Vector3.ZERO, dummy, 0)
		info.origin = player.global_position + player.facing * 2.0
		return info
	player.invulnerable = 0.0
	player.heal(9999)
	player.press(&"guard")
	await _frames(30)
	player.receive_hit(hit.call())
	var blocked := player.max_health - player.health
	_check(blocked > 0.0 and blocked < 5.0, "blocking reduces damage (took %.1f)" % blocked)
	player.release(&"guard")
	await _frames(5)
	player.heal(9999)
	player.press(&"guard")
	await _frames(2)
	player.receive_hit(hit.call())
	_check(is_equal_approx(player.health, player.max_health), "a well-timed block takes no damage")
	_check(dummy.state == Fighter.State.HURT, "a parry staggers the attacker")
	player.release(&"guard")
	await _frames(40)
	player.set_move(Vector2.LEFT)
	player.press(&"guard")
	await _frames(3)
	_check(not player.receive_hit(hit.call()), "dodging avoids hits")
	player.set_move(Vector2.ZERO)
	await _frames(40)
	Engine.time_scale = 1.0

	var prop := BreakableProp.new()
	prop.setup(arena, "crate")
	prop.position = Vector3(0, 0, 6)
	arena.world.add_child(prop)
	arena._props.append(prop)
	var earned := arena.glims_earned
	player.global_position = Vector3(0, 0.1, 7.4)
	player.face(Vector3.FORWARD)
	for i in 90:
		player.press(&"attack")
		await _frames(1)
	_check(not is_instance_valid(prop), "props break")
	await _frames(240)
	_check(arena.glims_earned > earned, "broken props drop Glims that fly to the player")
	await _close_arena(arena)


## One fighter of every weapon type plays its whole combo, and every blow of it can land.
func _test_combos() -> void:
	print("Combos")
	for type: int in CharacterData.WeaponType.values():
		var data := Roster.playable_with(type)[0]
		var arena := await _open_sandbox(String(data.id))
		var player := arena.player
		player.global_position = Vector3(0, 0.1, 0)
		player.face(Vector3.FORWARD)
		var foe := arena.spawn_enemy(&"market_tough", 200.0, 0.0, Vector3(0, 0.1, -1.6))
		foe.set_physics_process(false)
		await _frames(5)
		var steps := {}
		var landed := {}
		var health := foe.health
		for i in 260:
			player.press(&"attack")
			await _frames(1)
			if player.state == Fighter.State.ATTACK:
				steps[player.combo_step] = true
			if foe.health < health:
				landed[player.combo_step] = true
				health = foe.health
		var blows := MoveSet.of(data).size()
		_check(steps.size() == blows, "%s runs its %d-hit combo (saw %s)" % [CharacterData.TYPE_NAMES[type], blows, steps.keys()])
		_check(landed.size() >= blows - 1, "%s lands its blows (%s)" % [CharacterData.TYPE_NAMES[type], landed.keys()])
		await _close_arena(arena)


## Bosses with affixes: the HUD names them, and the affixes do what they say.
func _test_affixes() -> void:
	print("Affixes")
	var arena := await _open_sandbox("bodkin_rudd")
	arena.player.max_health *= 50.0
	arena.player.heal(INF)
	var plain := arena.spawn_enemy(&"grandmother_oil", 1.0, 0.1, Vector3(-3, 0.1, -5), CharacterData.Role.BOSS, [])
	var tough := arena.spawn_enemy(&"grandmother_oil", 1.0, 0.1, Vector3(3, 0.1, -5), CharacterData.Role.BOSS, [BossAffix.Kind.IRONCLAD, BossAffix.Kind.STORM_CHARGED])
	await _frames(5)
	_check(tough.max_health > plain.max_health * 1.2, "Ironclad adds health")
	for type: int in CharacterData.WeaponType.values():
		var borrowed := EnemyFighter.new()
		borrowed.data = Roster.playable_with(type)[0]
		borrowed.cast_as(CharacterData.Role.BOSS, [])
		var held: Variant = borrowed.patterns
		_check(typeof(held) == TYPE_PACKED_STRING_ARRAY and borrowed.patterns.size() >= 3, "%s bosses have patterns" % CharacterData.TYPE_NAMES[type])
		borrowed.free()
	var panel := arena.hud.find_child("BossPanel", true, false) as Control
	_check(panel.visible and panel.get_child_count() == 2, "the HUD shows a bar for each boss")
	var struck := false
	for i in 900:
		await _frames(1)
		for node in arena.world.get_children():
			struck = struck or node is DangerZone
		if struck:
			break
	_check(struck, "Storm-Charged calls down lightning")
	await _close_arena(arena)


func _test_ultimates() -> void:
	print("Flares")
	var tried := {}
	for character in Roster.playable():
		if tried.has(character.ultimate):
			continue
		tried[character.ultimate] = true
		var arena := await _open_sandbox(String(character.id))
		var foes: Array[EnemyFighter] = []
		for i in 3:
			var foe := arena.spawn_enemy(&"market_tough", 40.0, 0.0, Vector3(-2 + i * 2, 0.1, -3))
			foes.append(foe)
		arena.player.global_position = Vector3(0, 0.1, 0)
		arena.player.face(Vector3.FORWARD)
		await _frames(5)
		arena.player.gain_flare(1000)
		arena.player.press(&"flare")
		await _frames(3)
		_check(arena.player.state == Fighter.State.FLARE, "%s starts" % character.ultimate_name())
		await _frames(260)
		var damage := 0.0
		for foe in foes:
			damage += foe.max_health - foe.health
		print("  %-17s %4d damage" % [character.ultimate_name(), damage])
		_check(damage > 40.0, "%s does damage" % character.ultimate_name())
		_check(arena.player.state != Fighter.State.FLARE, "%s ends" % character.ultimate_name())
		await _close_arena(arena)
	_check(tried.size() == 8, "all eight Flares are used by somebody")


func _test_boss_patterns() -> void:
	print("Champion patterns")
	var seen := {}
	for chapter in Roster.chapters:
		var data := Roster.character(chapter.champion)
		var arena: Arena = null
		for i in data.patterns.size():
			var pattern := data.patterns[i]
			if seen.has(pattern):
				continue
			seen[pattern] = true
			if arena == null:
				arena = await _open_sandbox("bodkin_rudd")
			var boss := arena.spawn_enemy(chapter.champion, 1.0, 0.1, Vector3(0, 0.1, -5))
			await _frames(5)
			boss._pattern_index = i
			boss._start_pattern()
			await _frames(30)
			_check(boss.state == Fighter.State.FLARE, "pattern %s starts" % pattern)
			await _frames(420)
			_check(boss.plan != EnemyFighter.Plan.PATTERN or boss._pattern_index > i + 1, "pattern %s ends" % pattern)
			boss.queue_free()
			arena.enemies.clear()
		if arena != null:
			await _close_arena(arena)
	_check(seen.size() == 7, "all seven patterns are used by somebody (%s)" % [seen.keys()])


## Plays a match to the end. Returns seconds of game time.
func _play(arena: Arena, limit: float) -> float:
	var bot := Bot.new()
	bot.arena = arena
	add_child(bot)
	var ticks := 0
	while _result.is_empty() and ticks < limit * 60.0:
		await get_tree().physics_frame
		ticks += 1
	bot.queue_free()
	return ticks / 60.0


func _train_everything(id: String, level: int) -> void:
	Save.upgrades[id] = {"health": level, "power": level, "speed": level, "flare": level}


func _test_tournaments() -> void:
	print("Tournament Nights")
	# Night, fighter, training level, and whether to fight on with a much larger health bar.
	# Later Nights are meant to beat an average bot sometimes, so there it gets a cushion:
	# the point is to play the whole Night through, not to grade the bot.
	var plans: Array[Array] = [
		[1, "tamsin_wick", 0, false], [2, "bodkin_rudd", 1, false], [5, "juno_kiln", 4, true],
		[8, "wren_halyard", 5, true], [12, "dot_trapeze", 7, true], [16, "dawn_sparrow", 10, true],
	]
	for plan in plans:
		var number: int = plan[0]
		var id: String = plan[1]
		_train_everything(id, plan[2])
		Save.nights_cleared = number - 1
		if not Save.unlocked.has(id):
			Save.unlocked.append(id)
		var won := false
		for attempt in 3:
			Save.selected = id
			var before := Save.glims
			var arena := await _open_arena(Game.Mode.TOURNAMENT, number)
			if plan[3]:
				arena.player.max_health *= 6.0
				arena.player.heal(INF)
			var seconds := await _play(arena, 600.0)
			_check(not _result.is_empty(), "Night %d reaches a result" % number)
			won = _result.get("won", false)
			print("  Night %2d as %-13s level %2d: %s in %3ds, %d Glims" % [
				number, id, plan[2], "won " if won else "lost", seconds, Save.glims - before,
			])
			_check(Save.glims > before, "Night %d pays Glims" % number)
			await _close_arena(arena)
			if won:
				break
		_check(won, "Night %d can be won" % number)
		_check(Save.nights_cleared == number, "winning Night %d is recorded" % number)


func _test_endless() -> void:
	print("Endless Dojo")
	Save.reset()
	Save.nights_cleared = 2
	Save.selected = "tamsin_wick"
	_train_everything("tamsin_wick", 5)
	var arena := await _open_arena(Game.Mode.ENDLESS, 3)
	var seconds := await _play(arena, 900.0)
	print("  reached wave %d in %ds with %d Glims" % [_result.get("wave", arena.director.wave), seconds, Save.glims])
	_check(arena.director.wave >= 5, "the bot gets past the first few waves")
	if not _result.is_empty():
		_check(Save.best_wave == _result["wave"], "the best wave is recorded")
	await _close_arena(arena)


## Plays like a fairly average person: walks at the nearest enemy, mashes attack,
## sometimes dodges telegraphed blows and danger zones, and uses the Flare when it is ready.
class Bot extends Node:
	var arena: Arena
	var _react: float = 0.0
	var _dodge_to: Vector2 = Vector2.ZERO

	func _physics_process(delta: float) -> void:
		var player := arena.player
		if not is_instance_valid(player) or player.is_out():
			return
		_react -= delta
		var foe: Fighter = null
		var nearest := INF
		for enemy in arena.fighters_against(player):
			var distance := player.flat_distance_to(enemy.global_position)
			if distance < nearest:
				nearest = distance
				foe = enemy
		if foe == null:
			player.set_move(Vector2.ZERO)
			return
		var threat := Vector3.INF
		for zone in arena.world.get_children():
			if zone is DangerZone and player.flat_distance_to(zone.global_position) < (zone as DangerZone).radius + 0.6:
				threat = zone.global_position
		if threat == Vector3.INF and foe.state == Fighter.State.ATTACK and foe.state_time > foe._attack_windup * 0.6 and foe.state_time < foe._attack_windup + 0.1 and nearest < foe.attack_reach() + 1.0:
			threat = foe.global_position
		if threat != Vector3.INF and _react <= 0.0:
			_react = 0.7
			if randf() < 0.6:
				var away := -player.direction_to_flat(threat)
				_dodge_to = Vector2(away.x, away.z).rotated(randf_range(-0.8, 0.8))
				player.set_move(_dodge_to)
				player.press(&"guard")
				player.release(&"guard")
				return
		if player.flare >= PlayerFighter.FLARE_MAX and nearest < 7.0:
			player.press(&"flare")
		var toward := player.direction_to_flat(foe.global_position)
		if nearest > player.attack_reach() * 0.9:
			player.set_move(Vector2(toward.x, toward.z))
		else:
			player.set_move(Vector2(toward.x, toward.z) * 0.1)
			player.press(&"attack")
