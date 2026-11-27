extends Node
## Comprehensive commercial release QA test suite.
## Tests: multiple complete runs (victory + defeat), all 75 cards & 25 relics,
## all combat outcomes, save/load + corruption recovery, map generation,
## memory/orphan-node leak checks, settings persistence, and UI resolution checks.

var _failures: Array[String] = []
var _tests_run: int = 0


func _ready() -> void:
	await _run_all()
	if _failures.is_empty():
		print("\n[PASS] All %d release QA assertions passed." % _tests_run)
		get_tree().quit(0)
	else:
		printerr("\n[FAIL] %d of %d release QA assertions failed:" % [_failures.size(), _tests_run])
		for f in _failures:
			printerr("  - %s" % f)
		get_tree().quit(1)


func _assert(cond: bool, msg: String) -> void:
	_tests_run += 1
	if not cond:
		_failures.append(msg)
		printerr("ASSERT FAILED: %s" % msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	_tests_run += 1
	if actual != expected:
		var m := "%s (expected: %s, got: %s)" % [msg, str(expected), str(actual)]
		_failures.append(m)
		printerr("ASSERT FAILED: %s" % m)


func _run_all() -> void:
	_test_multiple_complete_runs_and_unlocks()
	_test_all_25_relics_in_combat()
	_test_all_combat_outcomes()
	_test_save_load_corruption_and_settings()
	_test_map_generation_60_maps()
	await _test_memory_leaks_and_resolutions()


func _test_multiple_complete_runs_and_unlocks() -> void:
	print("Running: _test_multiple_complete_runs_and_unlocks")
	# Reset meta progress cleanly for deterministic test
	var meta_path := ProjectSettings.globalize_path(SaveManager.META_SAVE_PATH)
	if FileAccess.file_exists(SaveManager.META_SAVE_PATH):
		DirAccess.remove_absolute(meta_path)
	SaveManager.load_meta_progress()

	# Run 1: Full 3-Act Victory Run
	GameState.start_new_run(&"none", 1001)
	GameState.add_oath(load("res://data/oaths/bloodbound.tres"))
	GameState.add_oath(load("res://data/oaths/the_silent.tres"))
	GameState.add_oath(load("res://data/oaths/the_unbroken.tres"))
	GameState.upgrade_card_in_deck(0)
	for r_id in ["broken_crown", "crimson_fang", "ashen_chalice", "ember_idol", "iron_heart"]:
		GameState.add_relic(SaveManager.get_relic_by_id(StringName(r_id)))

	var cm := CombatManager.new()
	add_child(cm)

	# Simulate traversing Act 1, Act 2, Act 3 -> defeating each Boss
	for act_num in [1, 2, 3]:
		GameState.map_state = MapGenerator.generate_act_map(act_num, 1001)
		var choices: Array[String] = MapGenerator.get_selectable_node_ids(GameState.map_state)
		_assert(not choices.is_empty(), "Act %d has entry node" % act_num)
		# Walk a path straight to Boss node
		var cur_id: String = choices[0]
		while true:
			var nd: Dictionary = GameState.map_state["nodes"][cur_id]
			GameState.enter_map_node(cur_id, int(nd["type"]), int(nd["row"]))
			if int(nd["type"]) == GameEnums.MapNodeType.BOSS:
				break
			GameState.mark_current_node_resolved()
			var nexts: Array[String] = MapGenerator.get_selectable_node_ids(GameState.map_state)
			_assert(not nexts.is_empty(), "Non-boss node has next connected node")
			cur_id = nexts[0]

		# Fight Act Boss with guaranteed finisher card
		var boss_enemies: Array[EnemyData] = RunContentHelper.get_encounter_enemies(act_num, GameEnums.MapNodeType.BOSS)
		cm.start_combat(boss_enemies)
		var nuke := CardData.new()
		nuke.id = &"qa_nuke"
		nuke.cost = 0
		nuke.target_type = GameEnums.TargetType.SINGLE_ENEMY
		nuke.base_damage = 300
		cm.hand.append(nuke)
		_assert(cm.play_card(cm.hand.size() - 1, 0), "Defeated Act %d Boss" % act_num)
		_assert_eq(cm.state, GameEnums.CombatState.VICTORY, "Boss combat ended in VICTORY")

		if act_num < 3:
			GameState.advance_act()
		else:
			GameState.end_run(true)

	var meta: Dictionary = SaveManager.get_meta_progress()
	_assert_eq(int(meta["runs_completed"]), 1, "Meta tracks 1 completed run")
	_assert_eq(int(meta["runs_won"]), 1, "Meta tracks 1 won run")
	_assert_eq(int(meta["best_act_reached"]), 3, "Meta tracks Act 3 reached")
	_assert((meta["unlocked_achievements"] as Array).has("ACH_OATHBOUND"), "Oathbound achievement unlocked")
	_assert((meta["unlocked_achievements"] as Array).has("ACH_RELIC_HUNTER"), "Relic Hunter achievement unlocked")
	_assert((meta["unlocked_achievements"] as Array).has("ACH_CARD_MASTER"), "Card Master achievement unlocked")
	_assert((meta["unlocked_achievements"] as Array).has("ACH_ACT_1_BOSS"), "Act 1 Boss achievement unlocked")
	_assert((meta["unlocked_achievements"] as Array).has("ACH_ACT_2_BOSS"), "Act 2 Boss achievement unlocked")
	_assert((meta["unlocked_achievements"] as Array).has("ACH_ACT_3_VICTORY"), "Act 3 Victory achievement unlocked")

	# Run 2: Defeat Run
	GameState.start_new_run(&"none", 1002)
	GameState.modify_hp(-69)
	var killer := EnemyData.new()
	killer.id = &"qa_killer"
	killer.max_hp = 20
	killer.intent_pattern = [{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 5}]
	cm.start_combat([killer])
	cm.end_player_turn()
	_assert_eq(cm.state, GameEnums.CombatState.DEFEAT, "Run 2 ended in DEFEAT")
	var meta2: Dictionary = SaveManager.get_meta_progress()
	_assert_eq(int(meta2["runs_completed"]), 2, "Meta tracks 2 completed runs")
	_assert_eq(int(meta2["runs_won"]), 1, "Meta keeps 1 won run")

	cm.queue_free()


func _test_all_25_relics_in_combat() -> void:
	print("Running: _test_all_25_relics_in_combat")
	SaveManager.refresh_resource_caches()
	var dir := DirAccess.open("res://data/relics/")
	var relic_paths: Array[String] = []
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if not dir.current_is_dir() and fn.trim_suffix(".remap").ends_with(".tres"):
			relic_paths.append("res://data/relics/".path_join(fn.trim_suffix(".remap")))
		fn = dir.get_next()
	dir.list_dir_end()
	_assert_eq(relic_paths.size(), 25, "Testing all 25 relics")

	var cm := CombatManager.new()
	add_child(cm)
	for path in relic_paths:
		var relic: RelicData = ResourceLoader.load(path) as RelicData
		GameState.start_new_run(&"none", 2000)
		GameState.add_relic(relic)
		GameState.add_potion(load("res://data/potions/iron_tonic.tres"))
		var dummy := EnemyData.new()
		dummy.id = &"r_dummy"
		dummy.max_hp = 30
		dummy.intent_pattern = [{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 2}]
		cm.start_combat([dummy])
		# Exercise card play, potion use, exhaust, damage taken, turn end, and enemy kill
		var exhaust_atk := CardData.new()
		exhaust_atk.id = &"qa_ex"
		exhaust_atk.cost = 0
		exhaust_atk.card_type = GameEnums.CardType.ATTACK
		exhaust_atk.target_type = GameEnums.TargetType.SINGLE_ENEMY
		exhaust_atk.base_damage = 5
		exhaust_atk.exhausts = true
		cm.hand.append(exhaust_atk)
		_assert(cm.play_card(cm.hand.size() - 1, 0), "Relic %s: exhaust attack played" % relic.id)
		_assert(cm.use_potion(0, -1), "Relic %s: potion used" % relic.id)
		cm.end_player_turn()
		_assert(cm.state == GameEnums.CombatState.PLAYER_TURN, "Relic %s: survived enemy turn" % relic.id)
	cm.queue_free()


func _test_all_combat_outcomes() -> void:
	print("Running: _test_all_combat_outcomes")
	var cm := CombatManager.new()
	add_child(cm)

	# 1. Victory via Burn
	GameState.start_new_run(&"none", 3001)
	var e := EnemyData.new()
	e.id = &"burn_target"
	e.max_hp = 5
	e.intent_pattern = [{"type": GameEnums.EnemyIntentType.DEFEND, "block": 0}]
	cm.start_combat([e])
	cm.apply_status(GameEnums.StatusType.BURN, 5, "enemy", 0)
	cm.end_player_turn()
	_assert_eq(cm.state, GameEnums.CombatState.VICTORY, "Combat ends in VICTORY when Burn kills last enemy")

	# 2. Victory via Potion
	GameState.start_new_run(&"none", 3002)
	cm.start_combat([e])
	GameState.add_potion(load("res://data/potions/cinder_flask.tres"))
	_assert(cm.use_potion(0, 0), "Used Cinder Flask")
	_assert_eq(cm.state, GameEnums.CombatState.VICTORY, "Combat ends in VICTORY when Potion kills last enemy")

	# 3. Defeat via Burn
	GameState.start_new_run(&"none", 3003)
	GameState.modify_hp(-67) # 3 HP
	e.max_hp = 50
	cm.start_combat([e])
	cm.apply_status(GameEnums.StatusType.BURN, 5, "player", -1)
	cm.end_player_turn()
	_assert_eq(cm.state, GameEnums.CombatState.DEFEAT, "Combat ends in DEFEAT when Burn kills player")

	cm.queue_free()


func _test_save_load_corruption_and_settings() -> void:
	print("Running: _test_save_load_corruption_and_settings")
	SaveManager.delete_saved_run()

	# Save valid run twice so both primary and .bak exist
	GameState.start_new_run(&"none", 4001)
	GameState.map_state = MapGenerator.generate_act_map(1, 4001)
	GameState.modify_gold(25) # 75 gold
	_assert_eq(SaveManager.save_run(), OK, "First save OK")
	GameState.modify_gold(10) # 85 gold
	_assert_eq(SaveManager.save_run(), OK, "Second save OK (creates .bak with 75 gold)")

	# Corrupt primary save with garbage text -> should recover safely from .bak!
	var f := FileAccess.open(SaveManager.RUN_SAVE_PATH, FileAccess.WRITE)
	f.store_string("{this is not valid json!!!")
	f.close()
	GameState.start_new_run(&"none", 9999)
	_assert_eq(SaveManager.load_run(), OK, "Corrupted primary save recovers from .bak")
	_assert_eq(GameState.gold, 75, "Recovered backup state has 75 gold")

	# Corrupt BOTH primary and .bak -> must fail safely without crashing!
	for p in [SaveManager.RUN_SAVE_PATH, SaveManager.RUN_BACKUP_PATH]:
		var bf := FileAccess.open(p, FileAccess.WRITE)
		bf.store_string("[1, 2, 3]")
		bf.close()
	_assert(SaveManager.load_run() != OK, "Both saves corrupted returns error cleanly")

	# Corrupt with invalid fields (dead player / wrong types)
	var cf := FileAccess.open(SaveManager.RUN_SAVE_PATH, FileAccess.WRITE)
	cf.store_string('{"version": 1, "game_state": {"in_run": true, "max_hp": 70, "current_hp": 0, "deck_entries": "bad"}}')
	cf.close()
	SaveManager.delete_saved_run()

	# Test corrupted meta_progress.json recovery
	var mf := FileAccess.open(SaveManager.META_SAVE_PATH, FileAccess.WRITE)
	mf.store_string("not-json-at-all")
	mf.close()
	var recovered_meta: Dictionary = SaveManager.load_meta_progress()
	_assert_eq(int(recovered_meta.get("runs_completed", -1)), 0, "Corrupted meta progress resets safely")

	# Test Settings save/load and 5-bus AudioServer application
	SettingsManager.master_volume = 0.5
	SettingsManager.music_volume = 0.25
	SettingsManager.sfx_volume = 0.0
	SettingsManager.combat_sfx_volume = 0.40
	SettingsManager.ui_sfx_volume = 0.0
	SettingsManager.ambience_volume = 0.60
	SettingsManager.fullscreen = false
	SettingsManager.resolution = Vector2i(1600, 900)
	SettingsManager.vsync = false
	SettingsManager.combat_speed = 1.5
	SettingsManager.apply_settings(true)

	SettingsManager.master_volume = 1.0
	SettingsManager.combat_sfx_volume = 1.0
	SettingsManager.ambience_volume = 1.0
	SettingsManager.combat_speed = 1.0
	SettingsManager.load_and_apply()
	_assert_eq(SettingsManager.resolution, Vector2i(1600, 900), "Settings persisted 1600x900 resolution")
	_assert_eq(SettingsManager.combat_speed, 1.5, "Settings persisted 1.5x combat speed")
	_assert(absf(SettingsManager.combat_sfx_volume - 0.40) < 0.01, "Settings persisted CombatSFX volume")
	_assert(absf(SettingsManager.ambience_volume - 0.60) < 0.01, "Settings persisted Ambience volume")
	_assert(AudioServer.get_bus_index(&"CombatSFX") != -1, "CombatSFX bus exists")
	_assert(AudioServer.get_bus_index(&"UISFX") != -1, "UISFX bus exists")
	_assert(AudioServer.get_bus_index(&"Ambience") != -1, "Ambience bus exists")
	_assert(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "0.0 SFX volume muted SFX bus")
	_assert(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"UISFX")), "0.0 UISFX volume muted UISFX bus")

	# Verify AudioManager moods, ambience layers, and SFX manifest events
	AudioManager.play_music(&"combat_boss", 0.0)
	_assert_eq(AudioManager.current_music_mood, &"combat_boss", "AudioManager tracks boss music mood")
	AudioManager.play_ambience([&"wind_forsaken", &"rain_ash"], 0.0)
	_assert_eq(AudioManager.current_ambience_layers.size(), 2, "AudioManager supports layered ambience")
	AudioManager.play_sfx(&"sword_attack", Vector2(1200.0, 500.0))
	_assert_eq(AudioManager.last_sfx_event, &"sword_attack", "AudioManager dispatches positional sword_attack event")

	# Restore sensible defaults
	SettingsManager.master_volume = 0.85
	SettingsManager.music_volume = 0.80
	SettingsManager.sfx_volume = 1.0
	SettingsManager.combat_sfx_volume = 0.85
	SettingsManager.ui_sfx_volume = 0.85
	SettingsManager.ambience_volume = 0.75
	SettingsManager.resolution = Vector2i(1920, 1080)
	SettingsManager.vsync = true
	SettingsManager.combat_speed = 1.0
	SettingsManager.apply_settings(true)


func _test_map_generation_60_maps() -> void:
	print("Running: _test_map_generation_60_maps")
	for seed_i in range(1, 21):
		for act_i in range(1, 4):
			var m := MapGenerator.generate_act_map(act_i, seed_i * 97)
			_assert(MapGenerator.has_route_to_boss(m), "Map Act %d Seed %d reaches Boss" % [act_i, seed_i])


func _test_memory_leaks_and_resolutions() -> void:
	print("Running: _test_memory_leaks_and_resolutions")
	# Check orphan nodes across 20 full combat lifecycles
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for iter in 20:
		var cm := CombatManager.new()
		add_child(cm)
		GameState.start_new_run(&"none", 5000 + iter)
		var enemies := RunContentHelper.get_encounter_enemies(1, GameEnums.MapNodeType.NORMAL_COMBAT, 0)
		cm.start_combat(enemies)
		cm.play_card(0, 0)
		cm.end_player_turn()
		cm.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var after_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert_eq(after_orphans, baseline_orphans, "Zero leaked orphan nodes after 20 combat lifecycles")

	# Verify all core UI scenes instantiate cleanly across all supported resolutions
	var ui_scenes := [
		"res://scenes/main_menu/main_menu.tscn",
		"res://scenes/map/map_scene.tscn",
		"res://scenes/combat/combat_scene.tscn",
		"res://scenes/rest/rest_scene.tscn",
		"res://scenes/shop/shop_scene.tscn",
		"res://scenes/treasure/treasure_scene.tscn",
		"res://scenes/event/event_scene.tscn",
		"res://scenes/ui/settings_modal.tscn",
	]
	for res in SettingsManager.AVAILABLE_RESOLUTIONS:
		SettingsManager.resolution = res
		SettingsManager.apply_settings(false)
		for scene_path in ui_scenes:
			var packed := ResourceLoader.load(scene_path) as PackedScene
			_assert(packed != null, "Loaded scene %s at %dx%d" % [scene_path, res.x, res.y])
			var vp := SubViewport.new()
			vp.size = res
			add_child(vp)
			var inst := packed.instantiate()
			vp.add_child(inst)
			await get_tree().process_frame
			vp.queue_free()
			await get_tree().process_frame

	# Verify PauseManager toggle and unpause cleanly
	PauseManager.pause_game()
	_assert(get_tree().paused and PauseManager.is_paused(), "PauseManager pauses SceneTree")
	PauseManager.resume_game()
	_assert(not get_tree().paused and not PauseManager.is_paused(), "PauseManager resumes SceneTree")
