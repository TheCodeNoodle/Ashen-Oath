extends Node
## Automated content integrity, synergy, multi-phase boss, and balance playtest suite.
## Run with: Godot_v4.4.1.exe --headless --path <project> res://tests/test_content_and_balance.tscn

var _failures: Array[String] = []
var _tests_run: int = 0
var _cm: CombatManager


func _ready() -> void:
	_cm = CombatManager.new()
	add_child(_cm)

	_test_exact_content_counts_and_uniqueness()
	_test_all_75_cards_and_10_potions_execute_cleanly()
	_test_final_boss_multiphase_mechanics()
	_test_synergies_oaths_powers_relics_potions()
	_test_balance_playtest_simulations()

	if _failures.is_empty():
		print("\n[PASS] All %d content & balance assertions passed." % _tests_run)
		get_tree().quit(0)
	else:
		printerr("\n[FAIL] %d of %d assertions failed:" % [_failures.size(), _tests_run])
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


func _load_dir(path: String) -> Array[Resource]:
	var out: Array[Resource] = []
	var dir := DirAccess.open(path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if not dir.current_is_dir():
			var clean := fn.trim_suffix(".remap")
			if clean.ends_with(".tres"):
				var res := ResourceLoader.load(path.path_join(clean))
				if res != null:
					out.append(res)
		fn = dir.get_next()
	dir.list_dir_end()
	return out


func _test_exact_content_counts_and_uniqueness() -> void:
	print("Running: _test_exact_content_counts_and_uniqueness")
	var cards := _load_dir("res://data/cards/")
	var relics := _load_dir("res://data/relics/")
	var enemies := _load_dir("res://data/enemies/")
	var events := _load_dir("res://data/events/")
	var potions := _load_dir("res://data/potions/")

	_assert_eq(cards.size(), 75, "Exactly 75 unique card .tres files")
	_assert_eq(relics.size(), 25, "Exactly 25 unique relic .tres files")
	_assert_eq(events.size(), 10, "Exactly 10 unique event .tres files")
	_assert_eq(potions.size(), 10, "Exactly 10 unique potion .tres files")

	var non_boss_count := 0
	var boss_count := 0
	var enemy_acts := {1: 0, 2: 0, 3: 0}
	var enemy_ids := {}
	for res in enemies:
		var e := res as EnemyData
		_assert(e != null and e.id != &"", "Enemy has valid id")
		_assert(not enemy_ids.has(e.id), "Unique enemy id: %s" % e.id)
		enemy_ids[e.id] = true
		if e.is_boss:
			boss_count += 1
		else:
			non_boss_count += 1
			enemy_acts[e.act] = enemy_acts.get(e.act, 0) + 1
	_assert_eq(non_boss_count, 15, "Exactly 15 non-boss enemy types")
	_assert_eq(boss_count, 3, "Exactly 3 act bosses")
	_assert(enemy_acts[1] >= 4 and enemy_acts[2] >= 4 and enemy_acts[3] >= 4, "Enemies distributed across all 3 acts")

	var card_ids := {}
	var desc_set := {}
	for res in cards:
		var c := res as CardData
		_assert(c != null and c.id != &"", "Card has valid id")
		_assert(not card_ids.has(c.id), "Unique card id: %s" % c.id)
		_assert(not c.card_name.is_empty() and not c.description.is_empty(), "Card has name & description: %s" % c.id)
		_assert(c.can_upgrade(), "Base card is upgradable: %s" % c.id)
		var upg := c.create_upgraded_copy()
		_assert(upg.upgraded and upg.card_name != c.card_name, "Upgraded card differs: %s" % c.id)
		card_ids[c.id] = true
		desc_set[c.description] = true
	_assert_eq(desc_set.size(), 75, "All 75 cards have unique mechanics/descriptions")

	var relic_ids := {}
	for res in relics:
		var r := res as RelicData
		_assert(r != null and r.id != &"" and not relic_ids.has(r.id), "Unique relic id")
		_assert(not r.get_effects().is_empty(), "Relic has modular effects: %s" % r.id)
		relic_ids[r.id] = true

	var potion_ids := {}
	for res in potions:
		var p := res as PotionData
		_assert(p != null and p.id != &"" and not potion_ids.has(p.id), "Unique potion id")
		_assert(not p.get_effects().is_empty(), "Potion has modular effects: %s" % p.id)
		potion_ids[p.id] = true

	var event_ids := {}
	for res in events:
		var ev := res as EventData
		_assert(ev != null and ev.id != &"" and not event_ids.has(ev.id), "Unique event id")
		_assert(ev.choices.size() >= 2, "Event has >= 2 choices: %s" % ev.id)
		event_ids[ev.id] = true


func _test_all_75_cards_and_10_potions_execute_cleanly() -> void:
	print("Running: _test_all_75_cards_and_10_potions_execute_cleanly")
	var cards := _load_dir("res://data/cards/")
	for res in cards:
		var c := res as CardData
		for upgraded in [false, true]:
			var copy: CardData = c.create_upgraded_copy() if upgraded else (c.duplicate(true) as CardData)
			GameState.start_new_run(&"none", 111)
			GameState.master_deck.clear()
			var dummy := EnemyData.new()
			dummy.id = &"test_dummy"
			dummy.enemy_name = "Dummy"
			dummy.max_hp = 500
			_cm.start_combat([dummy])
			_cm.current_energy = 10
			GameState.modify_oath_charges(5)
			_cm.hand.clear()
			_cm.hand.append(copy)
			var played := _cm.play_card(0, 0)
			_assert(played, "Card executes cleanly: %s (upgraded=%s)" % [c.id, upgraded])

	var potions := _load_dir("res://data/potions/")
	for res in potions:
		var p := res as PotionData
		GameState.start_new_run(&"none", 222)
		var dummy := EnemyData.new()
		dummy.id = &"test_dummy"
		dummy.enemy_name = "Dummy"
		dummy.max_hp = 200
		_cm.start_combat([dummy])
		GameState.add_potion(p)
		_assert(_cm.use_potion(0, 0), "Potion executes cleanly: %s" % p.id)
		_assert_eq(GameState.potions.size(), 0, "Potion consumed after use: %s" % p.id)


func _test_final_boss_multiphase_mechanics() -> void:
	print("Running: _test_final_boss_multiphase_mechanics")
	GameState.start_new_run(&"none", 333)
	GameState.master_deck.clear()
	var king: EnemyData = load("res://data/enemies/hollow_king.tres")
	_cm.start_combat([king])

	_assert_eq(_cm.active_enemies[0]["max_hp"], 200, "Hollow King starts at 200 HP")
	_assert_eq(_cm.active_enemies[0]["phase"], 1, "Starts in Phase 1")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Defend 14", "Phase 1 opening intent is Defend 14")

	# Apply Weak 2 then deal 110 damage (200 -> 90, <= 50% threshold) -> Phase 2 triggers immediately!
	_cm.apply_status(GameEnums.StatusType.WEAK, 2, "enemy", 0)
	var heavy := CardData.new()
	heavy.id = &"test_nuke"
	heavy.cost = 0
	heavy.target_type = GameEnums.TargetType.SINGLE_ENEMY
	heavy.base_damage = 110
	_cm.hand.append(heavy)
	_assert(_cm.play_card(_cm.hand.size() - 1, 0), "Hit Hollow King below 50% HP")

	var boss_state: Dictionary = _cm.active_enemies[0]
	_assert_eq(boss_state["current_hp"], 90, "Boss HP reduced to 90")
	_assert_eq(boss_state["phase"], 2, "Boss transitioned immediately to Phase 2")
	_assert_eq(boss_state["phase_name"], "Unbound Hollow", "Phase 2 named Unbound Hollow")
	_assert_eq(int(boss_state["statuses"].get(GameEnums.StatusType.WEAK, 0)), 0, "Phase 2 cleansed Weak debuff")
	_assert_eq(int(boss_state["statuses"].get(GameEnums.StatusType.STRENGTH, 0)), 3, "Phase 2 granted +3 Strength")
	_assert_eq(boss_state["block"], 20, "Phase 2 granted 20 Block")
	_assert_eq(
		CombatManager.format_intent_text(boss_state["current_intent"], boss_state["statuses"], _cm.player_statuses),
		"Attack 17 / Block 10",
		"Phase 2 immediately synced intent to soul_shatter (14 + 3 Str = 17)"
	)


func _test_synergies_oaths_powers_relics_potions() -> void:
	print("Running: _test_synergies_oaths_powers_relics_potions")
	GameState.start_new_run(&"none", 444)
	GameState.master_deck.clear()
	GameState.add_oath(load("res://data/oaths/bloodbound.tres"))
	GameState.add_relic(load("res://data/relics/broken_crown.tres"))
	GameState.add_relic(load("res://data/relics/phoenix_ember.tres"))
	GameState.add_relic(load("res://data/relics/alchemists_satchel.tres"))

	var conduit: CardData = load("res://data/cards/oath_conduit.tres")
	var shatter: CardData = load("res://data/cards/vow_shatter.tres")
	var reliquary: CardData = load("res://data/cards/ash_reliquary.tres")
	var bridges: CardData = load("res://data/cards/burn_the_bridges.tres")
	var strike: CardData = load("res://data/cards/strike.tres")
	GameState.master_deck.append_array([conduit, reliquary, bridges, shatter, strike])

	var dummy := EnemyData.new()
	dummy.id = &"synergy_dummy"
	dummy.enemy_name = "Synergy Dummy"
	dummy.max_hp = 120
	_cm.start_combat([dummy])
	_cm.hand = [conduit, reliquary, bridges, shatter, strike]

	# Broken Crown gave +1 Oath Charge at combat start.
	_assert_eq(GameState.oath_charges, 1, "Broken Crown starts combat with 1 Oath Charge")

	# Play Ash Reliquary (Power: on exhaust -> +4 block, +1 Oath Charge) & Oath Conduit (Power: turn start -> +1 Oath Charge)
	_assert(_cm.play_card(0, -1), "Play Oath Conduit")
	_assert(_cm.play_card(0, -1), "Play Ash Reliquary")
	_assert_eq(_cm.active_powers.size(), 2, "Both Powers active")

	# Play Burn the Bridges (exhausts remaining 2 cards: shatter + strike)
	# -> 2 cards * 5 block = 10 block from card
	# -> Ash Reliquary fires twice on exhaust: +8 block, +2 Oath Charges (total 3)
	# -> Phoenix Ember fires twice on exhaust: 2 * 4 dmg (+3 Bloodbound = 7) = 14 dmg!
	_assert(_cm.play_card(0, -1), "Play Burn the Bridges")
	_assert_eq(_cm.exhaust_pile.size(), 2, "2 cards exhausted")
	_assert_eq(GameState.oath_charges, 3, "Ash Reliquary + Broken Crown built 3 Oath Charges")
	_assert_eq(_cm.player_block, 18, "Card block (10) + Ash Reliquary (8) = 18 block")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 106, "Phoenix Ember + Bloodbound dealt 14 dmg (120 -> 106)")

	# Use Potion with Alchemist's Satchel -> +1 Energy, +1 Draw!
	GameState.add_potion(load("res://data/potions/oath_elixir.tres"))
	var energy_before := _cm.current_energy
	_assert(_cm.use_potion(0, -1), "Use Oath Elixir")
	_assert_eq(GameState.oath_charges, 6, "Oath Elixir added 3 Oath Charges (3 -> 6)")
	_assert_eq(_cm.current_energy, energy_before + 1, "Alchemist's Satchel granted +1 Energy on potion use")


func _test_balance_playtest_simulations() -> void:
	print("Running: _test_balance_playtest_simulations")
	# Simulate greedy player fights in Act 1 (early & mid), Act 2, and Act 3 Boss to verify balance & non-softlock.
	var act1_early := _simulate_fight(1, GameEnums.MapNodeType.NORMAL_COMBAT, 1, 0, [])
	_assert(act1_early["victory"] and act1_early["turns"] <= 7, "Act 1 early floor starter deck wins cleanly (turns=%d)" % act1_early["turns"])

	var act1_pair := _simulate_fight(1, GameEnums.MapNodeType.NORMAL_COMBAT, 3, 1, [
		load("res://data/cards/cinder_strike.tres"),
		load("res://data/cards/shield_bash.tres"),
	])
	_assert(act1_pair["victory"] and act1_pair["turns"] <= 10, "Act 1 paired encounter winnable with early rewards (turns=%d)" % act1_pair["turns"])

	var act1_boss_win := _simulate_fight(1, GameEnums.MapNodeType.BOSS, 7, 2, [
		load("res://data/cards/cinder_strike.tres"),
		load("res://data/cards/iron_bastion.tres"),
		load("res://data/cards/oath_breaker.tres"),
		load("res://data/cards/sweeping_ash.tres"),
	])
	_assert(act1_boss_win["victory"] and act1_boss_win["turns"] >= 3, "Act 1 Boss is challenging yet beatable with Act 1 deck (turns=%d)" % act1_boss_win["turns"])

	var act3_boss_win := _simulate_fight(3, GameEnums.MapNodeType.BOSS, 7, 4, [
		load("res://data/cards/ashen_judgment.tres").create_upgraded_copy(),
		load("res://data/cards/hollow_absolution.tres").create_upgraded_copy(),
		load("res://data/cards/oathkeepers_bulwark.tres").create_upgraded_copy(),
		load("res://data/cards/crown_of_ashes.tres").create_upgraded_copy(),
		load("res://data/cards/cinder_strike.tres").create_upgraded_copy(),
		load("res://data/cards/oath_slash.tres").create_upgraded_copy(),
		load("res://data/cards/crimson_tithe.tres").create_upgraded_copy(),
	], [
		load("res://data/relics/broken_crown.tres"),
		load("res://data/relics/crimson_fang.tres"),
		load("res://data/relics/ember_idol.tres"),
	], [
		load("res://data/oaths/bloodbound.tres"),
	])
	_assert(act3_boss_win["victory"] and act3_boss_win["turns"] >= 3, "Act 3 Multi-Phase Final Boss is challenging & beatable with late-game build (turns=%d)" % act3_boss_win["turns"])


func _simulate_fight(
	act: int,
	node_type: int,
	floor_num: int,
	upgrade_count: int,
	extra_cards: Array = [],
	extra_relics: Array = [],
	extra_oaths: Array = []
) -> Dictionary:
	GameState.start_new_run(&"none", 777 + act * 10)
	for i in mini(upgrade_count, GameState.master_deck.size()):
		GameState.upgrade_card_in_deck(i)
	for c in extra_cards:
		GameState.add_card_to_deck(c)
	for r in extra_relics:
		GameState.add_relic(r)
	for o in extra_oaths:
		GameState.add_oath(o)

	var enemies: Array[EnemyData] = RunContentHelper.get_encounter_enemies(act, node_type, floor_num)
	_cm.start_combat(enemies)

	var guard_turns := 0
	while _cm.state == GameEnums.CombatState.PLAYER_TURN and guard_turns < 25:
		guard_turns += 1
		var played_any := true
		while played_any and _cm.state == GameEnums.CombatState.PLAYER_TURN:
			played_any = false
			for i in _cm.hand.size():
				var card: CardData = _cm.hand[i]
				if not _cm.can_afford_card(i):
					continue
				var target_idx := _first_living_enemy_idx()
				if card.target_type == GameEnums.TargetType.SINGLE_ENEMY and target_idx == -1:
					continue
				if _cm.play_card(i, target_idx):
					played_any = true
					break
		if _cm.state == GameEnums.CombatState.PLAYER_TURN:
			_cm.end_player_turn()

	return {
		"victory": _cm.state == GameEnums.CombatState.VICTORY,
		"turns": _cm.turn_number,
		"hp_left": GameState.current_hp,
	}


func _first_living_enemy_idx() -> int:
	for i in _cm.active_enemies.size():
		if int(_cm.active_enemies[i]["current_hp"]) > 0:
			return i
	return -1
