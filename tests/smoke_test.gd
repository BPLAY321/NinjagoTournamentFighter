extends Node
## Headless end-to-end check. Run with:
##   godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
## It checks the data, builds every fighter, opens every screen, and lets a bot fight real
## matches through the same input calls the touch controls use. Exits with 1 on any failure.

const TEST_SAVE := "user://smoke_test_save.json"
const SCREENS: Array[String] = [Game.MENU, Game.SELECT, Game.SHOP, Game.BRACKET, Game.IDLE, Game.SWARM_SELECT]

var _failures: int = 0
var _checks: int = 0
var _result: Dictionary = {}
## Which part of the run the tests are in, repeated by the heartbeat so a hang names itself.
var _section: String = "starting"
## A suite that has not finished in this many seconds is stuck, not slow: say where and give up.
const STALL_AFTER := 420.0


func _ready() -> void:
	seed(20261223)
	# A fight that never ends would otherwise look like a very slow test. The heartbeat prints the
	# section it is in, so the last line of the log says where the run stopped.
	var beat := Timer.new()
	beat.wait_time = 15.0
	beat.process_mode = Node.PROCESS_MODE_ALWAYS
	beat.timeout.connect(func() -> void: print("  · %s  (%.0fs)" % [_section, Time.get_ticks_msec() / 1000.0]))
	add_child(beat)
	beat.start()
	var guard := Timer.new()
	guard.wait_time = 1.0
	guard.process_mode = Node.PROCESS_MODE_ALWAYS
	guard.timeout.connect(func() -> void:
		if Time.get_ticks_msec() / 1000.0 > STALL_AFTER:
			print("STALLED in %s after %.0fs" % [_section, Time.get_ticks_msec() / 1000.0])
			get_tree().quit(2))
	add_child(guard)
	guard.start()
	Save.save_path = TEST_SAVE
	Save.reset()
	await _run()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(TEST_SAVE + suffix):
			DirAccess.remove_absolute(TEST_SAVE + suffix)
	print("\n%d checks, %d failures" % [_checks, _failures])
	# Nothing the tests built should outlive them: a clean shutdown is part of the check.
	PortraitIconCache.clear()
	AnimeBody.clear()
	Vfx.clear()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(1 if _failures > 0 else 0)


func _begin(what: String) -> void:
	_section = what
	print("== %s  (%.1fs)" % [what, Time.get_ticks_msec() / 1000.0])


func _run() -> void:
	_begin("data")
	_test_data()
	_begin("audio")
	_test_audio()
	_begin("dojo_plans")
	_test_dojo_plans()
	_begin("save")
	_test_save()
	_begin("realm")
	_test_idle()
	_test_factions()
	_begin("brackets")
	_test_brackets()
	_begin("languages")
	await _test_languages()
	_begin("rigs")
	await _test_rigs()
	_begin("portraits")
	await _test_portraits()
	_begin("ring")
	await _test_ring()
	_begin("app_icon")
	await _test_app_icon()
	_begin("screens")
	await _test_screens()
	_begin("layouts")
	await _test_layouts()
	_begin("touch_controls")
	await _test_touch_controls()
	_begin("pads")
	await _test_pads()
	_begin("pad_menus")
	await _test_pad_menus()
	_begin("heavy")
	await _test_heavy()
	_begin("combat_rules")
	await _test_combat_rules()
	_begin("combos")
	await _test_combos()
	_begin("affixes")
	await _test_affixes()
	_begin("ultimates")
	await _test_ultimates()
	_begin("boss_patterns")
	await _test_boss_patterns()
	_begin("tournaments")
	await _test_tournaments()
	_begin("endless")
	await _test_endless()
	_begin("swarm_parts")
	await _test_swarm_parts()
	_begin("swarm")
	await _test_swarm()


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
	_check(Roster.chapters.size() >= 32, "there are 32 Nights")
	_check(Roster.playable().size() >= 50, "there are at least 50 playable fighters")
	var names := {}
	var portraits := 0
	for character in Roster.characters:
		_check(not names.has(character.display_name), "duplicate name %s" % character.display_name)
		names[character.display_name] = true
		_check(CharacterData.MODELS.has(character.weapon_model) and WeaponForge.MODELS.has(character.weapon_model) and FighterRig.COMBOS.has(character.weapon_model), "%s has a known weapon" % character.id)
		# -1 means "draw the faction crest instead": a legitimate answer for a fighter whose
		# portrait has not been rendered yet, and the only one the game itself needs.
		_check(character.look != null and character.portrait >= -1, "%s has a look and a portrait or a crest" % character.id)
		if character.portrait >= 0:
			portraits += 1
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
	_check(portraits >= 100, "most fighters have a rendered portrait (%d)" % portraits)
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
	Save.add_glims(1000000)
	_check(Save.unlock("pip_halfpenny"), "can unlock with Glims")
	_check(Save.glims == 1000000 - Roster.character(&"pip_halfpenny").price, "unlocking costs the listed price")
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


## The Idle Realm: the chest fills while the game is shut, heroes really do get stronger, and
## Astral Gems only ever come from achievements and the arena.
func _test_idle() -> void:
	print("Idle Realm")
	var kept := Idle.save_path
	Idle.save_path = "user://smoke_idle.json"
	Idle.reset()
	Idle.load_idle()
	_check(Idle.heroes.size() >= 3, "a new realm starts with a squad")
	_check(Idle.squad_ids().size() >= 3, "the squad is filled in")
	_check(Idle.squad_power() > 0, "the squad has power")
	var starter := Idle.squad_ids()[0]
	var before := Idle.power_of(starter)
	Idle.add_gold(500000)
	Idle.add_exp(500000)
	Idle.add_mats(5000)
	# Two more fighters, so the squad is a full five and the arena is a fair fight.
	for id: String in ["sol_emberfist", "turnabout_dove"]:
		Idle.offer(id, 0)
	Idle.auto_squad()
	_check(Idle.squad_ids().size() == IdleData.SLOTS, "the squad can be filled to five")
	# Level and stars: ten levels for every star, and both make the fighter stronger.
	for i in 9:
		Idle.level_up(starter)
	_check(Idle.level_of(starter) == 10, "a one-star hero stops at level ten")
	_check(not Idle.can_level(starter), "the level cap holds")
	# Awakening eats duplicate shards, so spare copies have to be pulled first.
	Idle.offer(starter, 0)
	Idle.offer(starter, 0)
	_check(Idle.shards_of(starter) >= 2, "duplicates become shards")
	_check(Idle.star_up(starter), "a hero can be awakened")
	_check(Idle.stars_of(starter) == 2, "awakening raises the stars")
	_check(Idle.can_level(starter), "a new star raises the level cap")
	Idle.level_up(starter)
	_check(Idle.power_of(starter) > before, "level and stars raise the power")
	_check(Idle.gear_up(starter, 0), "gear can be forged")
	_check(Idle.gear_of(starter)[0] == 1, "gear holds its level")
	# The chest: an hour away is paid, a week away stops at the day cap, and it never holds gems.
	Idle.save_idle()
	var away := func(hours: float) -> void:
		var file := FileAccess.open(Idle.save_path, FileAccess.READ)
		_check(file != null, "the realm file can be read")
		if file == null:
			return
		var data: Dictionary = JSON.parse_string(file.get_as_text())
		file.close()
		data["afk_at"] = Time.get_unix_time_from_system() - hours * 3600.0
		data["banked"] = {"gold": 0.0, "exp": 0.0, "mats": 0.0}
		var writer := FileAccess.open(Idle.save_path, FileAccess.WRITE)
		writer.store_string(JSON.stringify(data))
		writer.close()
		Idle.load_idle()
	away.call(1.0)
	var hour := Idle.chest()
	_check(int(hour["gold"]) > 0, "an hour away fills the chest")
	_check(int(hour["exp"]) > 0, "an hour away brings EXP")
	_check(not hour.has("gems"), "the chest never holds gems")
	_check(Idle.afk_seconds() > 3590.0, "the whole hour counts")
	away.call(24.0 * 7.0)
	var week := Idle.chest()
	_check(is_equal_approx(Idle.afk_seconds(), IdleData.AFK_CAP), "a week away stops at the day cap")
	_check(int(week["gold"]) >= int(hour["gold"]), "a week away pays no less than an hour")
	var wallet := Idle.gold
	var gems_before := Idle.gems
	var got := Idle.claim_chest()
	_check(int(got["gold"]) > 0, "the chest can be claimed")
	_check(Idle.gold > wallet, "claiming adds gold")
	_check(Idle.gems == gems_before, "claiming adds no gems")
	_check(Idle.chest_empty(), "the chest is empty after a claim")
	# Progression, stage rewards and the day cap.
	Idle.stage = 1
	Idle.best_stage = 1
	var reward := Idle.clear_stage()
	_check(Idle.best_stage == 1, "clearing stage one records it")
	_check(Idle.stage == 2, "auto-advance moves to the next stage")
	_check(int(reward["gold"]) > 0, "a stage pays gold")
	Idle.auto_stage = false
	_clear_idle_stage()
	_check(Idle.stage == 2, "with auto-advance off the stage stays")
	Idle.auto_stage = true
	_check(IdleData.stage_label(1) == "1-1" and IdleData.stage_label(11) == "2-1", "stages are labelled chapter-wave")
	_check(IdleData.is_boss_stage(10) and not IdleData.is_boss_stage(9), "every tenth stage is a boss")
	var foes := IdleData.stage_enemies(10)
	_check(foes.size() == IdleData.SLOTS, "a stage fields five")
	_check(bool(foes[0]["boss"]), "a boss stage has a boss")
	var again := IdleData.stage_enemies(10)
	_check(String(foes[1]["id"]) == String(again[1]["id"]), "a stage is the same every time")
	# The gate: a pull always costs gems, and a duplicate becomes shards.
	Idle.gems = 2000
	var pulls := Idle.summon(10)
	_check(pulls.size() == 10, "ten pulls come back")
	_check(Idle.summons == 10, "pulls are counted")
	_check(Idle.gems == 2000 - IdleData.SUMMON_TEN_COST, "ten pulls cost the ten price")
	_check(Idle.pity < IdleData.PITY_SSR, "pity resets when it pays")
	var shard_hero := Idle.squad_ids()[0]
	Idle.offer(shard_hero, 0)
	_check(Idle.shards_of(shard_hero) > 0, "a duplicate becomes shards")
	# Arena: a squad fights bot squads, the ladder moves, and gems only come from wins.
	Idle.gems = 0
	var offers := Idle.arena_offers()
	_check(offers.size() == 3, "the arena offers three squads")
	_check(Idle.squad_power() > 0, "the squad has power to be matched")
	var gems_won := 0
	var wins := 0
	for i in 6:
		var result := Idle.arena_fight(offers[i % offers.size()])
		gems_won += int(result["gems"])
		if bool(result["won"]):
			wins += 1
	_check(int(Idle.arena["wins"]) + int(Idle.arena["losses"]) == 6, "every arena fight is counted")
	_check(int(Idle.arena["wins"]) == wins, "the ladder records the wins it paid for")
	_check(int(Idle.arena["points"]) >= 0, "points never go below zero")
	_check(wins == 0 or gems_won > 0, "a win pays gems")
	_check(gems_won <= IdleData.ARENA_DAILY_GEM_WINS * (IdleData.ARENA_GEMS_WIN + 5 * (IdleData.DIVISIONS.size() - 1)), "arena gems are capped per day")
	_check(Idle.arena_gem_wins() <= IdleData.ARENA_DAILY_GEM_WINS, "only a few gem wins a day")
	_check(IdleData.DIVISIONS.has(Idle.division_name()), "the ladder has a name for its place")
	# Achievements: claimable once, and they are the other source of gems.
	var claimed := 0
	for entry: Dictionary in IdleData.ACHIEVEMENTS:
		var id := String(entry["id"])
		if Idle.achievement_done(id) and not Idle.achievement_claimed(id):
			Idle.claim_achievement(id)
			claimed += 1
	_check(claimed > 0, "some achievements are already done")
	var twice := Idle.claim_achievement("first_clear")
	_check(twice == 0, "an achievement pays only once")
	_check(Idle.achievement_claimed("first_clear"), "a claimed achievement stays claimed")
	# A battle plays out, ends, and one side is left standing.
	var battle := Idle.make_stage_battle(3)
	_check(battle.allies.size() == Idle.squad_ids().size(), "the battle fields the squad")
	_check(battle.foes.size() == IdleData.SLOTS, "the battle fields five enemies")
	var won := battle.settle(1200.0)
	_check(battle.over, "a battle ends")
	_check(won == (battle.allies.any(func(unit: Dictionary) -> bool: return bool(unit["alive"]))), "the winner is the side still standing")
	_check(battle.time > 0.0, "the battle took time")
	_check(won, "a levelled squad clears an early stage")
	# A stage ten levels further on is another matter, but it still ends in a result.
	var later := Idle.make_stage_battle(30)
	later.settle(1200.0)
	_check(later.over, "a later stage finishes too")
	# The save: everything above survives a reload.
	Idle.save_idle()
	var gold_kept := Idle.gold
	var stage_kept := Idle.stage
	var level_kept := Idle.level_of(starter)
	var squad_kept := Idle.squad_ids()
	Idle.reset()
	Idle.load_idle()
	_check(is_equal_approx(Idle.gold, gold_kept), "gold survives a reload")
	_check(Idle.stage == stage_kept, "the stage survives a reload")
	_check(Idle.level_of(starter) == level_kept, "levels survive a reload")
	_check(Idle.squad_ids() == squad_kept, "the squad survives a reload")
	# A damaged file must not take the realm down with it.
	var broken := FileAccess.open(Idle.save_path, FileAccess.WRITE)
	broken.store_string("{not json")
	broken.close()
	Idle.load_idle()
	_check(Idle.squad_ids().size() >= 3, "a damaged file starts over")
	Idle.reset()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(kept + suffix):
			DirAccess.remove_absolute(kept + suffix)
	Idle.save_path = kept


func _clear_idle_stage() -> void:
	Idle.clear_stage()


## The five factions, the advantage triangle and the team auras.
func _test_factions() -> void:
	print("Factions")
	for faction in IdleData.FACTION_NAMES.size():
		_check(IdleData.BEATS[faction] != faction, "every faction beats another")
		# Five factions cannot form a triangle: the advantage runs round all five and closes.
		var walk := faction
		for step in IdleData.FACTION_NAMES.size():
			walk = IdleData.BEATS[walk]
		_check(walk == faction, "the advantage runs all the way round from %s" % IdleData.FACTION_NAMES[faction])
	var seen := {}
	for character in Roster.playable():
		var faction := IdleData.faction_of(character)
		_check(faction >= 0 and faction < IdleData.FACTION_NAMES.size(), "%s belongs to a faction" % character.display_name)
		seen[faction] = int(seen.get(faction, 0)) + 1
	_check(seen.size() == IdleData.FACTION_NAMES.size(), "all five factions have fighters")
	var strong := IdleData.aura_of({0: 5})
	_check(is_equal_approx(float(strong["bonus"]), 0.18), "five of a kind is the best aura")
	_check(float(IdleData.aura_of({0: 2})["bonus"]) < float(IdleData.aura_of({0: 3})["bonus"]), "three is better than two")
	_check(float(IdleData.aura_of({})["bonus"]) == 0.0, "an empty squad has no aura")
	_check(IdleData.faction_of_element(ElementLibrary.Element.FLAME) == IdleData.Faction.CRIMSON, "flame is Crimson")
	_check(IdleData.faction_of_element(ElementLibrary.Element.GALE) == IdleData.Faction.VERDANT, "gale is Verdant")
	_check(IdleBattle.element_multiplier(ElementLibrary.Element.FLAME, ElementLibrary.Element.GALE) > 1.0, "fire burns wind")
	_check(IdleBattle.element_multiplier(ElementLibrary.Element.GALE, ElementLibrary.Element.FLAME) < 1.0, "wind does not burn fire")
	var front := 0
	var back := 0
	for character in Roster.playable():
		if IdleData.prefers_front(character):
			front += 1
		else:
			back += 1
	_check(front > 0 and back > 0, "the front line is decided by the weapon (%d front, %d back)" % [front, back])
	_check(IdleData.faction_of_element(ElementLibrary.Element.VOID) == IdleData.Faction.ABYSS, "the void belongs to the Abyss")
	# Rarity comes from price, and the ladder from points.
	var rarities := {}
	for character in Roster.playable():
		rarities[IdleData.rarity_of(character)] = true
	_check(rarities.size() >= 3, "the roster spans several rarities")
	_check(IdleData.DIVISIONS.size() == 6, "there are six divisions")
	_check(IdleData.DIVISION_AT.size() == IdleData.DIVISIONS.size(), "every division has a threshold")


## Milestone Nights put two champions in the last round, and every Night is a real bracket.
func _test_brackets() -> void:
	print("Nights")
	var twins := 0
	for chapter in Roster.chapters:
		var bracket := WaveDirector.bracket_for(chapter)
		_check(bracket.size() == 4, "Night %d has four rounds" % chapter.number)
		var final: Array = bracket[3]["foes"]
		_check(final.size() == (2 if chapter.has_twin() else 1), "Night %d has the right number of champions" % chapter.number)
		for id: Variant in final:
			_check(Roster.has_character(StringName(id)), "Night %d's champion %s exists" % [chapter.number, id])
		if chapter.has_twin():
			twins += 1
	_check(twins >= 4, "some Nights end with two champions (%d)" % twins)
	_check(SwarmMaps.count() == 5, "there are five swarm maps")


# --- Languages ---------------------------------------------------------------

func _test_languages() -> void:
	print("Languages")
	var picked := LocalizationManager.language
	for pair: Array in [["ru_RU", "ru"], ["zh_Hans_CN", "zh_CN"], ["zh-TW", "zh_CN"], ["ja_JP", "ja"], ["ko", "ko"], ["en_GB", "en"], ["fr_FR", "en"], ["", "en"]]:
		_check(LocalizationManager.match_locale(pair[0]) == pair[1], "phone language '%s' picks %s" % pair)
	var texts: Array[String] = ["Tournament", "Settings", "Resume", "Nights won: %d of %d", "PARRY", "Endless Dojo", "Dojo bonus", "Boss wave", "Two bosses at once", "A challenger cuts in"]
	texts.append_array(["Abyssal Swarm", "Swarm bonus", "Time survived", "Level reached", "Choose your first skill", "Relic chest", "New skill", "New relic", "Awakening", "Gift", "Take it", "Lv %d", "Wave %d of %d", "%d defeated", "Swarm: %s"])
	texts.append_array(["Select", "Back", "Resume", "Move", "Attack", "Heavy", "Jump", "Dash", "Dodge / Block", "Ultimate", "Look", "Choose", "Start", "Weapon type", "Page", "Swap confirm and cancel"])
	for table: Dictionary in [SwarmRelics.SKILLS, SwarmRelics.RELICS, SwarmRelics.GIFTS]:
		for id: StringName in table:
			for key: String in ["name", "text", "awakened", "awakened_text"]:
				if table[id].has(key):
					texts.append(table[id][key])
	for key: String in SwarmRelics.STEP_TEXT:
		texts.append(SwarmRelics.STEP_TEXT[key])
	for kind in BossAffix.ALL:
		texts.append_array([BossAffix.title(kind), BossAffix.detail(kind)])
	for squad: int in EndlessWaves.TITLES:
		texts.append(EndlessWaves.TITLES[squad])
	for character in Roster.characters:
		for text: String in [character.display_name, character.title, character.bio, character.faction, character.weapon_name(), character.art, character.ultimate_name()]:
			if text != "" and not texts.has(text):
				texts.append(text)
	for chapter in Roster.chapters:
		texts.append_array([chapter.title, chapter.blurb, chapter.saga_name()])
	for i in SwarmMaps.count():
		texts.append_array([SwarmMaps.map_name(i), SwarmMaps.map_note(i)])
	texts.append_array(_idle_texts())
	texts.append_array(["Wave %d", "%s and %s", "Idle Realm", "Ten waves, a champion every second one, and a draft every level. Pick a place.",
		"Endless run: the waves never stop", "Enter the Swarm",
		"Frame rate", "Smooth (60)", "Battery saver (30)", "Unlimited", "Picture sharpness",
		"Sharp", "Balanced", "Fast", "Fastest", "High picture quality (turn off for older phones)",
		"Tap again to erase everything", "Thirty-two Nights, and a champion on every one.",
		"Ten waves, five arenas, no way out but through.", "A chest that fills with gold, EXP and materials while you are away.",
		"Wickborn", "The sun is out. You are not."])
	for tip: String in Curtain.HINTS:
		texts.append(tip)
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


## Every word the rebuilt Idle Realm shows: its screens, and the tables behind them.
func _idle_texts() -> Array[String]:
	var texts: Array[String] = [
		"Hub", "Battle", "Heroes", "Formation", "Summon", "Arena", "Achievements",
		"Gold", "EXP", "Mats", "Gems", "AFK Chest", "Claim", "Upgrade Gold", "Hero EXP", "Awakening Materials",
		"Campaign stage %s", "Gathering for %d h %d min", "The chest is full: claim it", "Squad power %d",
		"Your squad", "The enemy", "Nobody here", "No hero yet", "Summon one from the Astral Gate",
		"%s, level %d of %d", "Fight the stage", "Auto-advance stage", "Earlier stage", "Later stage",
		"Stage %s", "Boss stage: five enemies, one of them a champion", "Five enemies, two in front and three behind",
		"%d heroes, showing %d", "Pick a hero", "Level %d of %d", "Health %d   Attack %d   Defence %d", "Power %d",
		"Level up  %d gold, %d EXP", "Star up  %d materials, %d shards", "Shards: %d of the %d needed",
		"Show in the hub", "Two in front, three behind", "Fill the empty slots", "Filling %s", "Empty",
		"Astral Gate", "R: 56%   SR: 28%   SSR: 13%   UR: 3%",
		"Gems come from achievements and the arena, never from idling.",
		"Summon once  %d", "Summon ten  %d", "Pity: %d of %d pulls towards a UR", "new", "shards",
		"Ranked Arena", "Division: %s   Points: %d   Wins: %d", "Gems won today: %d of %d",
		"Set a squad before you fight", "Fight a squad of %d power", "You won: +%d points, +%d Gems",
		"You lost: %d points", "%d achievements are ready to claim", "Claimed", "Claim %d Gems", "Locked",
		"Chest claimed: %d gold, %d EXP, %d materials", "Stage cleared: +%d gold, +%d EXP, +%d materials",
		"The stage holds. Make the squad stronger.", "Skip", "Continue", "Victory", "Defeat",
		"The formations close.", "The stage is yours", "Your squad was beaten", "%s falls",
		"%s unleashes %s", "%s unleashes an Ultimate", "Down",
	]
	for name: String in IdleData.FACTION_NAMES:
		texts.append(name)
	for name: String in IdleData.SLOT_NAMES:
		texts.append(name)
	for name: String in IdleData.GEAR_SLOTS:
		texts.append(name)
	for name: String in IdleData.DIVISIONS:
		texts.append(name)
	for name: String in IdleData.VARIANTS:
		if name != "":
			texts.append(name)
	for entry: Dictionary in IdleData.ACHIEVEMENTS:
		texts.append(String(entry["title"]))
	for id: String in ["Five of one faction: +18% health and attack", "Four of one faction: +12% health and attack",
			"Three of one faction: +7% health and attack", "Two of one faction: +3% health and attack",
			"Mixed squad: no faction aura"]:
		texts.append(id)
	texts.append(String(IdleData.aura_of({0: 3})["text"]))
	texts.append(String(IdleData.aura_of({0: 5})["text"]))
	texts.append(String(IdleData.aura_of({0: 1})["text"]))
	texts.append(String(IdleData.aura_of({})["text"]))
	return texts


# --- Portraits, the ring and the app icon -------------------------------------

func _test_portraits() -> void:
	print("Portraits")
	PortraitIconCache.clear()
	var characters: Array[CharacterData] = Roster.characters
	var painted := 0
	var unique := {}
	var faint := 0
	var started := Time.get_ticks_msec()
	for data: CharacterData in characters:
		var image := PortraitIconCache.paint(data)
		if image == null:
			_check(false, "%s paints a portrait" % data.id)
			continue
		painted += 1
		unique[hash(image.get_data())] = true
		# A portrait that is one flat colour is not a portrait: count the shades in a stride.
		var shades := {}
		for y in range(0, image.get_height(), 7):
			for x in range(0, image.get_width(), 7):
				shades[image.get_pixel(x, y).to_rgba32()] = true
		if shades.size() < 40:
			faint += 1
	_check(painted == characters.size(), "every one of the %d fighters paints a portrait (%d)" % [characters.size(), painted])
	_check(faint == 0, "no portrait is a flat blank (%d flat)" % faint)
	var pip := Roster.character(&"pip_halfpenny")
	_check(pip != null, "Pip Halfpenny is in the roster")
	if pip != null:
		var once := hash(PortraitIconCache.paint(pip).get_data())
		_check(once == hash(PortraitIconCache.paint(pip).get_data()), "painting a fighter twice gives the same face")
		_check(PortraitIconCache.texture(pip) != null, "the icon cache hands back a texture")
		await _frames(1)
		_check(PortraitIconCache.has_icon(pip), "the icon is cached once it is made")
		# The three Idle variants are different pictures of the same fighter.
		var plain := hash(PortraitIconCache.paint(pip, 0).get_data())
		var dawn := hash(PortraitIconCache.paint(pip, 1).get_data())
		var dusk := hash(PortraitIconCache.paint(pip, 2).get_data())
		_check(plain != dawn and dawn != dusk, "each Idle variant is its own picture")
	_check(unique.size() >= int(characters.size() * 0.9), "the portraits are distinct (%d of %d)" % [unique.size(), characters.size()])
	# The chip the shop puts beside a recruit is the same picture.
	if pip != null:
		var chip := PortraitChip.new()
		chip.show_fighter(pip, false, 0)
		add_child(chip)
		await _frames(2)
		_check(chip.data == pip and chip.size.y > 0.0, "a shop row can show a fighter's face")
		chip.queue_free()
	_check(DirAccess.dir_exists_absolute(PortraitIconCache.FOLDER), "the portrait cache has a folder to live in")
	print("PORTRAIT %d painted, %d distinct, %d ms cached" % [painted, unique.size(), Time.get_ticks_msec() - started])


func _test_ring() -> void:
	print("Idle ring")
	var ids: Array[String] = ["pip_halfpenny", "sol_emberfist", "turnabout_dove", "tamsin_wick", "bodkin_rudd"]
	var squad: Array[Dictionary] = []
	var enemy: Array[Dictionary] = []
	for slot in IdleData.SLOTS:
		var stats := {"hp": 900.0, "atk": 96.0, "defence": 70.0, "speed": 100.0}
		var ally := Roster.character(StringName(ids[slot % ids.size()]))
		var foe := Roster.character(StringName(ids[(slot + 2) % ids.size()]))
		if ally == null or foe == null:
			_check(false, "the ring test has fighters to stand in it")
			return
		squad.append(IdleBattle.make_unit(ally, 12, stats, 0, slot, slot < IdleData.FRONT_SLOTS))
		enemy.append(IdleBattle.make_unit(foe, 11, stats, 1, slot, slot < IdleData.FRONT_SLOTS))
	var battle := IdleBattle.new()
	battle.setup(squad, enemy, 11)
	var view: Control = preload("res://scripts/ui/idle_battle_view.gd").new()
	add_child(view)
	view.open(battle, "Stage 1-1")
	await _frames(6)
	var stage: IdleStage = view.find_child("Ring", true, false) as IdleStage
	_check(stage != null, "the battle screen builds the 3D ring")
	if stage == null:
		view.queue_free()
		return
	_check(stage.view != null and stage.view.size.x > 0, "the ring has a viewport")
	_check(stage.units.size() == 10, "five fighters a side stand in the ring (%d)" % stage.units.size())
	var standing := 0
	for info: Dictionary in stage.units.values():
		var rig: FighterRig = info["rig"]
		if rig != null and rig.find_child("Bones", true, false) is Skeleton3D:
			standing += 1
	_check(standing == 10, "every fighter in the ring is a real rig (%d)" % standing)
	var above := stage.screen_above(0, 0)
	_check(above.y > 0.0 and above.x > 0.0, "the health bars are placed over the fighters")
	# Every kind of action the battle can report has to play without complaint.
	stage.strike(0, 0, 1, 0, 240, false)
	stage.strike(0, 1, 1, 1, 180, true)
	stage.blocked(1, 0, 60)
	stage.heal_burst(0, 2, 120)
	stage.ultimate(0, 0)
	await _frames(4)
	stage.down(1, 1)
	await _frames(2)
	_check(bool(stage.units["1:1"]["down"]), "a fallen fighter is marked down")
	var before := battle.time
	await _frames(10)
	_check(battle.time >= before, "the battle clock runs while the ring is up")
	battle.settle()
	await _frames(8)
	_check(bool(view.get("_done")), "settling the fight finishes the screen")
	stage.pause()
	_check(stage.view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "the ring stops drawing when it is put away")
	view.queue_free()
	await _frames(2)


func _test_app_icon() -> void:
	print("App icon")
	_check(FileAccess.file_exists("res://icon.svg"), "the project icon is a vector file")
	var svg := FileAccess.get_file_as_string("res://icon.svg")
	_check(svg.length() > 2000, "the vector icon has a picture in it (%d bytes)" % svg.length())
	_check(svg.contains("<svg") and svg.contains("</svg>"), "the vector icon is well formed")
	for size: int in [512, 192, 144, 96, 72, 48]:
		var path := "res://assets/icons/icon_%d.png" % size
		_check(FileAccess.file_exists(path), "there is a %d px launcher icon" % size)
		if not FileAccess.file_exists(path):
			continue
		var image := Image.new()
		_check(image.load(path) == OK, "the %d px icon is a readable PNG" % size)
		_check(image.get_width() == size and image.get_height() == size, "the %d px icon is square" % size)
		_check(image.get_pixel(size / 2, size / 4).a > 0.5, "the %d px icon is not see-through at the top" % size)
	for layer: String in ["adaptive_foreground_432.png", "adaptive_background_432.png"]:
		_check(FileAccess.file_exists("res://assets/icons/" + layer), "the adaptive icon has a %s" % layer)
	# The exporter has to be told about them, or the phone shows the old icon.
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(presets.contains("launcher_icons/main_192x192=\"res://assets/icons/icon_192.png\""), "the exporter uses the new launcher icon")
	_check(presets.contains("launcher_icons/adaptive_foreground_432x432=\"res://assets/icons/adaptive_foreground_432.png\""), "the exporter uses the adaptive foreground")
	_check(presets.contains("launcher_icons/adaptive_background_432x432=\"res://assets/icons/adaptive_background_432.png\""), "the exporter uses the adaptive background")
	var project := FileAccess.get_file_as_string("res://project.godot")
	_check(project.contains("config/icon=\"res://icon.svg\""), "the project icon points at the vector file")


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
			# With a pad there is a footer to fit in as well.
			GamepadManager.use(GamepadManager.Device.TOUCH if id == "the_beast" else GamepadManager.Device.NINTENDO)
			for path in SCREENS:
				var screen := (load(path) as PackedScene).instantiate()
				phone.add_child(screen)
				await get_tree().create_timer(0.7).timeout
				var safe := screen.get_node("Safe") as Control
				_check(Rect2(-1, -1, 1282, 722).encloses(safe.get_global_rect()), "%s fits the screen in %s as %s (%s)" % [path.get_file(), code, id, safe.get_global_rect()])
				screen.queue_free()
				await get_tree().process_frame
		await _test_draft_layout(phone, code)
	GamepadManager.use(GamepadManager.Device.TOUCH)
	LocalizationManager.choose(picked)
	phone.queue_free()
	root.content_scale_mode = scaling
	Save.reset()


## Every card of the draft, in groups of three: no text may leave its card or the picture.
func _test_draft_layout(phone: SubViewport, code: String) -> void:
	var draft := DraftPanel.new()
	phone.add_child(draft)
	var offers: Array[Dictionary] = []
	for id: StringName in SwarmRelics.SKILLS:
		for level in range(1, SwarmRelics.SKILL_LEVELS + 1):
			offers.append({"kind": &"skill", "id": id, "level": level})
		offers.append({"kind": &"awaken", "id": id, "level": 0})
	for id: StringName in SwarmRelics.RELICS:
		offers.append({"kind": &"relic", "id": id, "level": 5})
	for id: StringName in SwarmRelics.GIFTS:
		offers.append({"kind": &"gift", "id": id, "level": 0})
	for from in range(0, offers.size() - 2, 3):
		var hand: Array[Dictionary] = []
		hand.assign(offers.slice(from, from + 3))
		draft.open(hand, tr("Choose your first skill"), Roster.character(&"the_beast"))
		await get_tree().process_frame
		await get_tree().process_frame
		for card: DraftCard in draft._cards.get_children():
			var rows := card.get_child(0) as Control
			_check(rows.get_combined_minimum_size().y <= DraftCard.SIZE.y - 30.0, "the card '%s' has room for its text in %s (%d)" % [card.offer["id"], code, rows.get_combined_minimum_size().y])
		_check(Rect2(0, 0, 1280, 720).encloses((draft._cards.get_parent() as Control).get_global_rect()), "the draft fits the screen in %s" % code)
		get_tree().paused = false
	GamepadManager.close_scope(draft)
	draft.queue_free()


# --- Fighting ----------------------------------------------------------------

func _open_arena(mode: Game.Mode, chapter: int) -> Arena:
	Game.mode = mode
	Game.chapter = chapter
	_result = {}
	var arena := (load(Game.SWARM if mode == Game.Mode.SWARM else Game.ARENA) as PackedScene).instantiate() as Arena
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
		escape.action = &"pause"
		escape.pressed = true
		Input.parse_input_event(escape)
		await _frames(2)
		_check(get_tree().paused == expected, "Escape %s" % ("pauses" if expected else "resumes"))
	get_tree().paused = false
	await _close_arena(arena)


# --- Pads --------------------------------------------------------------------

func _pad_button(button: JoyButton, pad: int = 0) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = pad
		event.button_index = button
		event.pressed = down
		event.pressure = 1.0 if down else 0.0
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame


func _pad_stick(axis: JoyAxis, amount: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = amount
	Input.parse_input_event(event)


func _test_pads() -> void:
	print("Gamepads")
	var kinds := {
		"Xbox Series X Controller": GamepadManager.Device.XBOX, "XInput Gamepad (STANDARD GAMEPAD)": GamepadManager.Device.XBOX,
		"DualSense Wireless Controller": GamepadManager.Device.PLAYSTATION, "Sony Interactive Entertainment Wireless Controller": GamepadManager.Device.PLAYSTATION,
		"PS4 Controller": GamepadManager.Device.PLAYSTATION, "Wireless Controller": GamepadManager.Device.PLAYSTATION,
		"Nintendo Switch Pro Controller": GamepadManager.Device.NINTENDO, "Joy-Con (L)": GamepadManager.Device.NINTENDO,
		"Pro Controller": GamepadManager.Device.NINTENDO, "Generic USB Joystick": GamepadManager.Device.XBOX,
	}
	for pad_name: String in kinds:
		_check(GamepadManager.classify(pad_name) == kinds[pad_name], "'%s' is recognised" % pad_name)
	for action in GamepadManager.GAME_ACTIONS:
		_check(InputMap.has_action(action), "the action '%s' exists" % action)
		_check(is_equal_approx(InputMap.action_get_deadzone(action), 0.2), "'%s' has a deadzone of 0.2" % action)
		var on_pad := InputMap.action_get_events(action).any(func(event: InputEvent) -> bool: return event is InputEventJoypadButton or event is InputEventJoypadMotion)
		_check(on_pad, "'%s' can be done with a pad" % action)
	var labels := {
		GamepadManager.Device.XBOX: ["A", "B", "X", "RT", "A", "B"],
		GamepadManager.Device.PLAYSTATION: ["✕", "○", "□", "R2", "✕", "○"],
		GamepadManager.Device.NINTENDO: ["B", "A", "Y", "ZR", "A", "B"],
	}
	for kind: int in labels:
		GamepadManager.use(kind, 0)
		var shown: Array = [&"jump", &"guard", &"attack", &"flare", &"ui_accept", &"ui_cancel"].map(func(action: StringName) -> String: return GamepadManager.prompt(action))
		_check(shown == labels[kind], "buttons are called what is printed on them (%s)" % [shown])
	Save.settings["swap_confirm"] = true
	GamepadManager.apply_confirm()
	_check(GamepadManager.prompt(&"ui_accept") == "B", "the setting swaps confirm and cancel")
	Save.settings["swap_confirm"] = false
	GamepadManager.use(GamepadManager.Device.TOUCH)

	var arena := await _open_sandbox("tamsin_wick")
	var player := arena.player
	var controls := arena.hud.find_child("Controls", true, false) as Control
	var skills := arena.hud.find_child("SkillBar", true, false) as Control
	_check(controls.modulate.a == 1.0 and not skills.visible, "touch players see touch controls")
	var start := player.global_position
	_pad_stick(JOY_AXIS_LEFT_X, 0.12)
	await _frames(10)
	_check(player.global_position.distance_to(start) < 0.1, "a stick at rest does not drift")
	_check(GamepadManager.device == GamepadManager.Device.TOUCH, "a resting pad does not take over")
	_pad_stick(JOY_AXIS_LEFT_X, 1.0)
	await _frames(25)
	_check(player.global_position.x > start.x + 1.0, "the left stick walks")
	_check(GamepadManager.is_pad(), "moving a stick switches to the pad")
	_check(controls.modulate.a < 0.05 and skills.visible, "touch controls fade out for a pad")
	_pad_stick(JOY_AXIS_LEFT_X, 0.0)
	await _frames(30)
	await _pad_button(JOY_BUTTON_X)
	_check(player.state == Fighter.State.ATTACK, "X attacks")
	await _frames(60)
	await _pad_button(JOY_BUTTON_A)
	await _frames(2)
	_check(player.state == Fighter.State.AIR, "A jumps")
	await _frames(70)
	_pad_stick(JOY_AXIS_LEFT_X, -1.0)
	await _frames(3)
	await _pad_button(JOY_BUTTON_B)
	_check(player.state == Fighter.State.DODGE, "B dodges on the move")
	_pad_stick(JOY_AXIS_LEFT_X, 0.0)
	await _frames(40)
	player.gain_flare(1000.0)
	_pad_stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(4)
	_check(player.state == Fighter.State.FLARE, "the right trigger lets the ultimate loose")
	_pad_stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _frames(200)
	await _pad_button(JOY_BUTTON_START)
	_check(get_tree().paused, "Start pauses")
	await _frames(2)
	var focus := get_viewport().gui_get_focus_owner()
	_check(focus != null and focus.name == "Resume", "the pause menu starts on Resume")
	await _pad_button(JOY_BUTTON_DPAD_DOWN)
	focus = get_viewport().gui_get_focus_owner()
	_check(focus != null and focus.name == "Restart", "the D-pad walks through the pause menu")
	await _pad_button(JOY_BUTTON_B)
	_check(not get_tree().paused, "B closes the pause menu")
	await _frames(3)
	_check(player.state != Fighter.State.DODGE, "and does not dodge as well")
	_touch(Vector2(640, 200), 0, true)
	await _frames(1)
	_check(GamepadManager.device == GamepadManager.Device.TOUCH and controls.modulate.a == 1.0, "touch controls are back with the first touch")
	_touch(Vector2(640, 200), 0, false)
	await _close_arena(arena)


## Walks every menu with the D-pad alone: from its first control all others must be reachable.
func _test_pad_menus() -> void:
	print("Menus with a pad")
	GamepadManager.use(GamepadManager.Device.XBOX, 0)
	Save.unlocked.append("the_beast")
	for path in SCREENS:
		var screen := (load(path) as PackedScene).instantiate() as Screen
		add_child(screen)
		await get_tree().create_timer(0.7).timeout
		var tabs := screen._tab_box()
		for tab in tabs.get_tab_count() if tabs != null else 1:
			if tab > 0:
				await _pad_button(JOY_BUTTON_RIGHT_SHOULDER)
				_check(tabs.current_tab == tab, "%s: RB turns to page %d" % [path.get_file(), tab + 1])
			await _frames(3)
			_check_reach(screen, "%s, page %d" % [path.get_file(), tab + 1])
			await _frames(20)
			var focus := get_viewport().gui_get_focus_owner()
			var list := focus.get_parent()
			while list != screen and not list is ScrollContainer:
				list = list.get_parent()
			if list is ScrollContainer:
				_check((list as Control).get_global_rect().grow(8.0).encloses(focus.get_global_rect()), "%s, page %d: the list scrolls to the focus" % [path.get_file(), tab + 1])
		if path == Game.MENU:
			(screen.find_child("SettingsButton", true, false) as Button).pressed.emit()
			await _frames(4)
			_check_reach(screen._settings, "settings")
			await _pad_button(JOY_BUTTON_B)
			_check(not screen._settings.visible, "B closes the settings")
		screen.queue_free()
		await _frames(2)
	GamepadManager.use(GamepadManager.Device.TOUCH)
	Save.reset()


func _check_reach(root: Control, what: String) -> void:
	var from := get_viewport().gui_get_focus_owner()
	_check(from != null and root.is_ancestor_of(from), "%s: something has the focus" % what)
	if from == null:
		return
	var seen: Array[Control] = [from]
	var open: Array[Control] = [from]
	while not open.is_empty():
		var here: Control = open.pop_back()
		for side in 4:
			var next := here.find_valid_focus_neighbor(side)
			if next != null and not next in seen:
				seen.append(next)
				open.append(next)
	for control: Control in root.find_children("*", "Control", true, false):
		if control.is_visible_in_tree() and control.focus_mode == Control.FOCUS_ALL and (control is BaseButton or control is Slider) and not (control is BaseButton and (control as BaseButton).disabled):
			_check(control in seen, "%s: the D-pad reaches %s" % [what, control.name])
	for control in seen:
		_check(root.is_ancestor_of(control), "%s: the focus stays in the menu (%s)" % [what, control.name])


func _test_heavy() -> void:
	print("Heavy attack")
	for id: String in ["tamsin_wick", "red_riding_hood"]:
		var arena := await _open_sandbox(id)
		var player := arena.player
		var foe := arena.spawn_enemy(&"drip", 30.0, 0.0, player.global_position + player.facing * 1.6)
		foe.set_physics_process(false)
		await _frames(30)
		var before := foe.health
		player.face(foe.global_position - player.global_position)
		player.press(&"heavy")
		await _frames(80)
		_check(foe.health < before, "%s's heavy attack hurts" % id)
		player.press(&"heavy")
		await _frames(3)
		_check(player.state != Fighter.State.ATTACK, "and needs a rest afterwards")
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
		# A milestone Night: the last round puts two champions in the ring at once.
		[20, "dawn_sparrow", 13, true],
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
			if Roster.chapter(number).has_twin():
				var waves: Array[Dictionary] = arena.director._waves
				_check(waves[waves.size() - 1]["foes"].size() >= 2, "Night %d ends with two champions" % number)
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


# --- Abyssal Swarm -----------------------------------------------------------

func _test_swarm_parts() -> void:
	print("Abyssal Swarm")
	for id: StringName in SwarmRelics.SKILLS:
		var skill: Dictionary = SwarmRelics.SKILLS[id]
		_check(SwarmRelics.RELICS.has(skill["pair"]), "the relic of '%s' exists" % id)
		_check((skill["steps"] as Array).size() == SwarmRelics.SKILL_LEVELS, "'%s' has a step for every level" % id)
	Save.reset()
	var arena := await _open_arena(Game.Mode.SWARM, 1) as SwarmArena
	var arsenal := arena.arsenal
	var pool := arena.crowd.foes.size() + arena.crowd._spare.size()
	_check(pool == SwarmCrowd.MAX, "every foe comes from the pool")
	arena.director.stop()
	arena._first_draft = false
	arena.player.invulnerable = 1e6

	# Offers: always different, never beyond the last level, and an awakening comes first.
	for id: StringName in [&"blades", &"totem", &"frost", &"cards", &"meteor", &"bullets"]:
		for round in 40:
			var offers := arsenal.draw_offers(3)
			_check(offers.size() == 3, "a draft has three cards")
			var ids := offers.map(func(offer: Dictionary) -> StringName: return offer["id"])
			_check(ids[0] != ids[1] and ids[1] != ids[2] and ids[0] != ids[2], "three different ones")
		if arsenal.skills.size() <= SwarmRelics.MAX_SKILLS:
			arsenal.take({"kind": &"skill", "id": id, "level": 1})
		while int(arsenal.skills.get(id, 9)) < SwarmRelics.SKILL_LEVELS:
			arsenal.take({"kind": &"skill", "id": id, "level": arsenal.skills[id] + 1})
	_check(not arsenal.can_awaken(&"blades"), "a skill does not awaken without its relic")
	arsenal.take({"kind": &"relic", "id": &"lens", "level": 1})
	_check(arsenal.can_awaken(&"blades"), "a full skill with its relic can awaken")
	_check(arsenal.draw_offers(3)[0] == {"kind": &"awaken", "id": &"blades", "level": 0}, "and is offered first")
	for id: StringName in arsenal.skills.keys():
		arsenal.take({"kind": &"awaken", "id": id, "level": 0})
	var health := arena.player.max_health
	arsenal.take({"kind": &"relic", "id": &"rose", "level": 1})
	_check(arena.player.max_health > health, "the rose gives health")
	for id: StringName in SwarmRelics.RELICS:
		for level in SwarmRelics.RELIC_LEVELS:
			if arsenal.relics.has(id) and arsenal.relics[id] < SwarmRelics.RELIC_LEVELS:
				arsenal.take({"kind": &"relic", "id": id, "level": arsenal.relics[id] + 1})

	# A full field with everything awakened: the pools must hold, and every part must do its work.
	for i in SwarmCrowd.MAX + 20:
		arena.crowd.spawn(i % SwarmModel.Kind.size() as SwarmModel.Kind, Vector3(sin(i * 0.7), 0, cos(i * 0.7)) * (4.0 + i * 0.12), i % 40 == 0)
	_check(arena.crowd.foes.size() <= SwarmCrowd.MAX, "the crowd never outgrows its pool")
	arena.shots.fire_at_player(Vector3(5, 0.8, 0), Vector3.LEFT, 5.0, null)
	arena.player.gain_flare(1000.0)
	arena.player.press(&"flare")
	var began := Time.get_ticks_usec()
	for i in 900:
		await get_tree().physics_frame
		arena.player.set_move(Vector2.from_angle(i * 0.02))
		if get_tree().paused:
			_choose_card(arena)
	print("  a full field costs %.1f ms per frame here" % ((Time.get_ticks_usec() - began) / 900000.0))
	_check(arena.knockouts > 60, "the skills clear a full field (%d)" % arena.knockouts)
	_check(arena.arsenal.level > 1 or arsenal.experience > 0, "shards are gathered")
	_check(arena.crowd.foes.size() + arena.crowd._spare.size() == pool, "every foe goes back to the pool")
	_check(arena.shots.flying.size() + arena.shots._spare.size() == SwarmShots.MAX, "and every shot")
	await _close_arena(arena)

	# The last of the five maps is a different place, and an endless run never ends by itself.
	Game.swarm_map = SwarmMaps.count() - 1
	var far := await _open_arena(Game.Mode.SWARM, 1) as SwarmArena
	_check(far.stage.get_child_count() > 4, "the last swarm map builds its ruins")
	far.director.stop()
	far.director.fighting = true
	far.director.restless = true
	far.director.time = SwarmDirector.WAVES * SwarmDirector.WAVE_TIME + 5.0
	await _frames(4)
	_check(not far.director.last_stand, "an endless run never reaches the last stand")
	far.director.stop()
	await _close_arena(far)
	Game.swarm_map = 0


func _choose_card(arena: SwarmArena) -> void:
	var draft := arena.hud.find_child("Draft", true, false) as DraftPanel
	if draft == null or not draft.visible:
		return
	draft._open_for = 1.0
	(draft._cards.get_child(randi() % draft._cards.get_child_count()) as Button).pressed.emit()


## Walks like somebody who wants to win: to the last champion, to chests and shards, to the foes.
func _steer_in_swarm(arena: SwarmArena) -> void:
	var here := arena.player.global_position
	var goal := Vector3.INF
	for enemy in arena.enemies:
		if is_instance_valid(enemy) and not enemy.is_out() and arena.director_of_swarm().last_stand:
			goal = enemy.global_position
	if goal == Vector3.INF:
		for thing in arena.world.get_children():
			if thing is SwarmChest and not thing.is_queued_for_deletion():
				goal = (thing as SwarmChest).global_position
	if goal == Vector3.INF:
		var best := 12.0
		for i in SwarmGems.MAX:
			if arena.gems._pull[i] == 0.0 and here.distance_to(arena.gems._at[i]) < best:
				best = here.distance_to(arena.gems._at[i])
				goal = arena.gems._at[i]
	if goal == Vector3.INF:
		var foe := arena.closest_foe(here, 25.0)
		goal = foe.global_position if foe != null else Vector3.ZERO
	var way := Vector2(goal.x - here.x, goal.z - here.z)
	arena.player.set_move(way.normalized() if way.length() > 0.8 else Vector2.ZERO)


## A whole run with a sturdy bot: ten waves, champions, chests, drafts, the last stand, the prize.
func _test_swarm() -> void:
	Save.reset()
	Save.selected = "tamsin_wick"
	_train_everything("tamsin_wick", 6)
	var arena := await _open_arena(Game.Mode.SWARM, 1) as SwarmArena
	arena.player.max_health *= 12.0
	arena.player.heal(INF)
	var before := Save.glims
	var drafts := 0
	var most := 0
	var by_pad := false
	var director := arena.director_of_swarm()
	while _result.is_empty() and director.time < 900.0:
		await get_tree().physics_frame
		if get_tree().paused:
			drafts += 1
			# The first draft is chosen with a pad alone.
			if not by_pad:
				by_pad = true
				await get_tree().create_timer(0.6).timeout
				GamepadManager.use(GamepadManager.Device.XBOX, 0)
				await _frames(2)
				await _pad_button(JOY_BUTTON_DPAD_RIGHT)
				await _pad_button(JOY_BUTTON_A)
				_check(not get_tree().paused and arena.arsenal.skills.size() == 2, "a pad alone can choose a card")
				GamepadManager.use(GamepadManager.Device.TOUCH)
			else:
				_choose_card(arena)
			continue
		most = maxi(most, arena.crowd.foes.size())
		_steer_in_swarm(arena)
		if arena.player.flare >= PlayerFighter.FLARE_MAX:
			arena.player.press(&"flare")
	print("  %s after %ds: %d defeated, level %d, %d drafts, up to %d foes at once" % ["won" if _result.get("won", false) else "lost", director.time, arena.knockouts, arena.arsenal.level, drafts, most])
	_check(_result.get("won", false), "the swarm can be beaten")
	_check(director.wave == SwarmDirector.WAVES, "all ten waves came")
	_check(most >= 60, "at least 60 foes were on the field at once (%d)" % most)
	_check(drafts > 15, "level-ups open drafts")
	_check(Save.glims > before, "the run pays Glims")
	_check(Save.swarm_wins == 1 and Save.swarm_time == int(_result.get("time", -1)), "the run is recorded")
	Save.load_game()
	_check(Save.swarm_wins == 1 and Save.swarm_time > 0, "and is still there after a reload")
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
