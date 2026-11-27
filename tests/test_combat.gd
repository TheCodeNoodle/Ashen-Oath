extends Node
## Headless automated test suite for the Ashen Oath combat system.
## Run with: Godot_v4.4.1.exe --headless --path <project> res://tests/test_combat.tscn

var _failures: Array[String] = []
var _tests_run: int = 0
var _game_state: Node
var _cm: CombatManager


func _ready() -> void:
	_game_state = GameState
	_cm = CombatManager.new()
	add_child(_cm)

	_run_all_tests()

	if _failures.is_empty():
		print("\n[PASS] All %d combat assertions passed." % _tests_run)
		get_tree().quit(0)
	else:
		printerr("\n[FAIL] %d of %d assertions failed:" % [_failures.size(), _tests_run])
		for f in _failures:
			printerr("  - %s" % f)
		get_tree().quit(1)


func _assert(condition: bool, message: String) -> void:
	_tests_run += 1
	if not condition:
		_failures.append(message)
		printerr("ASSERT FAILED: %s" % message)


func _assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	_tests_run += 1
	if actual != expected:
		var msg := "%s (expected: %s, got: %s)" % [message, str(expected), str(actual)]
		_failures.append(msg)
		printerr("ASSERT FAILED: %s" % msg)


func _make_card(
	id_str: String,
	cost_val: int,
	target_type: GameEnums.TargetType,
	damage: int = 0,
	block: int = 0,
	draw: int = 0,
	energy: int = 0,
	hp_loss_val: int = 0,
	oath_gain: int = 0,
	oath_cost: int = 0,
	exhausts_flag: bool = false
) -> CardData:
	var c := CardData.new()
	c.id = StringName(id_str)
	c.card_name = id_str
	c.cost = cost_val
	c.target_type = target_type
	c.base_damage = damage
	c.base_block = block
	c.draw_count = draw
	c.energy_gain = energy
	c.hp_loss = hp_loss_val
	c.oath_charge_gain = oath_gain
	c.oath_charge_cost = oath_cost
	c.exhausts = exhausts_flag
	return c


func _make_enemy(id_str: String, max_hp_val: int, pattern: Array[Dictionary]) -> EnemyData:
	var e := EnemyData.new()
	e.id = StringName(id_str)
	e.enemy_name = id_str
	e.max_hp = max_hp_val
	e.intent_pattern = pattern
	return e


func _run_all_tests() -> void:
	_test_initial_values_and_starter_deck()
	_test_drawing_shuffling_and_empty_draw_pile()
	_test_starter_cards_and_exhaust()
	_test_oath_charge_consumption_and_invalid_plays()
	_test_block_and_damage_calculations()
	_test_enemy_intentions_and_dead_enemy_rules()
	_test_multi_enemy_victory_persistence_and_reset()
	_test_defeat_by_enemy_and_broken_vow()
	_test_status_effects_vulnerable_weak_burn_bleed()
	_test_card_keywords_retain_exhaust_ethereal()
	_test_enemy_state_machines_and_intent_sync()
	_test_broken_crown_relic()
	_test_card_rewards_and_rarity_weighting()
	_test_deck_upgrades_duplication_removal_and_save()
	_test_oath_capacity_and_four_initial_oaths()
	_test_oath_charges_persist_in_combat_and_reset_after()
	_test_modular_effect_system_extensibility()
	_test_run_start_values_and_act_titles()
	_test_procedural_map_generation_and_traversal()
	_test_act_progression_elites_bosses_and_save_resume()


func _test_initial_values_and_starter_deck() -> void:
	print("Running: _test_initial_values_and_starter_deck")
	_game_state.start_new_run(&"default_oath", 12345)

	_assert_eq(_game_state.max_hp, 70, "Player max HP should be 70")
	_assert_eq(_game_state.current_hp, 70, "Player starting HP should be 70")
	_assert_eq(_game_state.base_energy, 3, "Base energy per turn should be 3")
	_assert_eq(_game_state.oath_charges, 0, "Starting Oath Charges should be 0")
	_assert_eq(_game_state.master_deck.size(), 10, "Starting deck should have 10 cards")

	var counts := {"strike": 0, "defend": 0, "oath_slash": 0, "broken_vow": 0}
	for card in _game_state.master_deck:
		counts[String(card.id)] = counts.get(String(card.id), 0) + 1
	_assert_eq(counts["strike"], 4, "Starter deck has 4x Strike")
	_assert_eq(counts["defend"], 4, "Starter deck has 4x Defend")
	_assert_eq(counts["oath_slash"], 1, "Starter deck has 1x Oath Slash")
	_assert_eq(counts["broken_vow"], 1, "Starter deck has 1x Broken Vow")

	var enemy := _make_enemy("dummy", 30, [{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 5}])
	_cm.start_combat([enemy])

	_assert_eq(_cm.state, GameEnums.CombatState.PLAYER_TURN, "Combat starts in PLAYER_TURN")
	_assert_eq(_cm.turn_number, 1, "Turn starts at 1")
	_assert_eq(_cm.current_energy, 3, "Starting turn energy is 3")
	_assert_eq(_cm.player_block, 0, "Starting player block is 0")
	_assert_eq(_cm.hand.size(), 5, "Starting hand size is 5")
	_assert_eq(_cm.draw_pile.size(), 5, "Remaining draw pile is 5")
	_assert_eq(_cm.discard_pile.size(), 0, "Discard pile starts empty")
	_assert_eq(_cm.exhaust_pile.size(), 0, "Exhaust pile starts empty")
	_assert(not _cm.active_enemies[0]["current_intent"].is_empty(), "Enemy intention is rolled before turn end")


func _test_drawing_shuffling_and_empty_draw_pile() -> void:
	print("Running: _test_drawing_shuffling_and_empty_draw_pile")
	_game_state.start_new_run(&"default_oath", 100)
	_game_state.master_deck.clear()
	for i in 7:
		_game_state.master_deck.append(_make_card("c%d" % i, 1, GameEnums.TargetType.SELF, 0, 1))

	var enemy := _make_enemy("dummy", 50, [{"type": GameEnums.EnemyIntentType.DEFEND, "block": 1}])
	_cm.start_combat([enemy])

	# Turn 1: 5 in hand, 2 in draw pile.
	_assert_eq(_cm.hand.size(), 5, "Hand has 5 cards on turn 1")
	_assert_eq(_cm.draw_pile.size(), 2, "Draw pile has 2 cards remaining")

	# End turn -> 5 discarded, then draws 5 (2 from draw, reshuffles 5 from discard, draws 3 more -> 2 left in draw).
	_cm.end_player_turn()
	_assert_eq(_cm.hand.size(), 5, "Hand has 5 cards on turn 2 after reshuffle")
	_assert_eq(_cm.discard_pile.size(), 0, "Discard pile emptied during reshuffle")
	_assert_eq(_cm.draw_pile.size(), 2, "Draw pile has 2 cards after reshuffling 5 and drawing 3")

	# Draw 8 more: only 2 remain in draw + discard, should end at 7 cards without crashing.
	_cm.draw_cards(8)
	_assert_eq(_cm.hand.size(), 7, "Drawing with empty draw+discard stops cleanly at total available cards")
	_assert_eq(_cm.draw_pile.size(), 0, "Draw pile is 0")

	# Max hand size 10 enforcement.
	_game_state.master_deck.clear()
	for i in 15:
		_game_state.master_deck.append(_make_card("m%d" % i, 1, GameEnums.TargetType.SELF, 0, 1))
	_cm.start_combat([enemy])
	_cm.draw_cards(10)
	_assert_eq(_cm.hand.size(), 10, "Hand size is capped at MAX_HAND_SIZE (10)")
	_assert_eq(_cm.draw_pile.size(), 5, "Excess cards remain in draw pile when hand is full")


func _test_starter_cards_and_exhaust() -> void:
	print("Running: _test_starter_cards_and_exhaust")
	_game_state.start_new_run(&"default_oath", 42)
	_game_state.master_deck.clear()

	var strike: CardData = load("res://data/cards/strike.tres")
	var defend: CardData = load("res://data/cards/defend.tres")
	var oath_slash: CardData = load("res://data/cards/oath_slash.tres")
	var broken_vow: CardData = load("res://data/cards/broken_vow.tres")
	var exhaust_card := _make_card("ash_burst", 1, GameEnums.TargetType.SINGLE_ENEMY, 4, 0, 0, 0, 0, 0, 0, true)

	_game_state.master_deck.append_array([strike, defend, oath_slash, broken_vow, exhaust_card])
	var enemy := _make_enemy("target", 50, [{"type": GameEnums.EnemyIntentType.DEFEND, "block": 0}])
	_cm.start_combat([enemy])

	# Find each card dynamically (since deck is shuffled) and play them in order.
	var bv_idx := _find_hand_index("broken_vow")
	_assert(_cm.play_card(bv_idx, -1), "Broken Vow plays for 0 energy")
	_assert_eq(_cm.current_energy, 5, "Broken Vow grants +2 energy (3 -> 5)")
	_assert_eq(_game_state.current_hp, 67, "Broken Vow causes 3 HP loss (70 -> 67)")

	var os_idx := _find_hand_index("oath_slash")
	_assert(_cm.play_card(os_idx, 0), "Oath Slash plays on enemy 0")
	_assert_eq(_cm.current_energy, 4, "Oath Slash costs 1 energy")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 42, "Oath Slash deals 8 damage (50 -> 42)")
	_assert_eq(_game_state.oath_charges, 1, "Oath Slash grants 1 Oath Charge")

	var st_idx := _find_hand_index("strike")
	_assert(_cm.play_card(st_idx, 0), "Strike plays on enemy 0")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 36, "Strike deals 6 damage (42 -> 36)")

	var df_idx := _find_hand_index("defend")
	_assert(_cm.play_card(df_idx, -1), "Defend plays")
	_assert_eq(_cm.player_block, 5, "Defend grants 5 block")

	var ex_idx := _find_hand_index("ash_burst")
	_assert(_cm.play_card(ex_idx, 0), "Exhaust card plays")
	_assert_eq(_cm.exhaust_pile.size(), 1, "Exhaust card moved to exhaust pile")
	_assert_eq(_cm.discard_pile.size(), 4, "Other 4 played cards moved to discard pile")


func _test_oath_charge_consumption_and_invalid_plays() -> void:
	print("Running: _test_oath_charge_consumption_and_invalid_plays")
	_game_state.start_new_run(&"default_oath", 7)
	_game_state.master_deck.clear()

	var expensive_energy := _make_card("heavy", 4, GameEnums.TargetType.SINGLE_ENEMY, 20)
	var oath_spender := _make_card("oath_finisher", 1, GameEnums.TargetType.SINGLE_ENEMY, 15, 0, 0, 0, 0, 0, 2)
	var oath_builder := _make_card("oath_gen", 0, GameEnums.TargetType.SELF, 0, 0, 0, 0, 0, 2, 0)
	var unplayable := _make_card("wound", -1, GameEnums.TargetType.NONE)
	_game_state.master_deck.append_array([expensive_energy, oath_spender, oath_builder, unplayable])

	var enemy := _make_enemy("e0", 40, [{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 2}])
	_cm.start_combat([enemy])

	# 1. Insufficient energy
	var heavy_idx := _find_hand_index("heavy")
	_assert(not _cm.play_card(heavy_idx, 0), "Cannot play 4-cost card with 3 energy")
	_assert_eq(_cm.current_energy, 3, "Energy unchanged on failed play")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 40, "Enemy HP unchanged on failed play")

	# 2. Insufficient Oath Charges
	var spender_idx := _find_hand_index("oath_finisher")
	_assert(not _cm.play_card(spender_idx, 0), "Cannot play Oath card with 0 Oath Charges")
	_assert_eq(_cm.current_energy, 3, "Energy not consumed when Oath Charges insufficient")
	_assert_eq(_game_state.oath_charges, 0, "Oath Charges remain 0")

	# 3. Unplayable card & invalid indices
	var wound_idx := _find_hand_index("wound")
	_assert(not _cm.play_card(wound_idx, 0), "Cannot play unplayable card")
	_assert(not _cm.play_card(-1, 0), "Cannot play negative hand index")
	_assert(not _cm.play_card(99, 0), "Cannot play out-of-range hand index")
	_assert(not _cm.play_card(spender_idx, 5), "Cannot target out-of-range enemy")

	# 4. Gain Oath Charges then consume them
	var gen_idx := _find_hand_index("oath_gen")
	_assert(_cm.play_card(gen_idx, -1), "Oath generator plays")
	_assert_eq(_game_state.oath_charges, 2, "Oath Charges increased to 2")

	spender_idx = _find_hand_index("oath_finisher")
	_assert(_cm.play_card(spender_idx, 0), "Oath spender plays with 2 Oath Charges")
	_assert_eq(_cm.current_energy, 2, "Energy reduced by 1")
	_assert_eq(_game_state.oath_charges, 0, "Oath Charges consumed (2 -> 0)")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 25, "Enemy took 15 damage")


func _test_block_and_damage_calculations() -> void:
	print("Running: _test_block_and_damage_calculations")
	_game_state.start_new_run(&"default_oath", 11)
	_game_state.master_deck.clear()
	var defend: CardData = load("res://data/cards/defend.tres")
	var broken_vow: CardData = load("res://data/cards/broken_vow.tres")
	var strike: CardData = load("res://data/cards/strike.tres")
	_game_state.master_deck.append_array([defend, defend, broken_vow, strike])

	# Enemy defends for 4 on turn 1, then attacks for 12 on turn 2.
	var enemy := _make_enemy("tank", 30, [
		{"type": GameEnums.EnemyIntentType.DEFEND, "block": 4},
		{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 12},
	])
	_cm.start_combat([enemy])

	# Gain 10 block; Broken Vow loses 3 HP bypassing block!
	_assert(_cm.play_card(_find_hand_index("defend"), -1), "Play Defend 1")
	_assert(_cm.play_card(_find_hand_index("defend"), -1), "Play Defend 2")
	_assert_eq(_cm.player_block, 10, "Player block is 10")
	_assert(_cm.play_card(_find_hand_index("broken_vow"), -1), "Play Broken Vow")
	_assert_eq(_game_state.current_hp, 67, "Broken Vow HP loss bypasses block (70 -> 67)")
	_assert_eq(_cm.player_block, 10, "Block stays 10 after HP loss")

	# End turn 1: enemy gains 4 block; player block resets to 0 on turn 2.
	_cm.end_player_turn()
	_assert_eq(_cm.active_enemies[0]["block"], 4, "Enemy gained 4 block")
	_assert_eq(_cm.player_block, 0, "Player block reset to 0 on new turn")

	# Strike (6 damage) vs enemy with 4 block -> 0 block, 2 HP damage (30 -> 28).
	_assert(_cm.play_card(_find_hand_index("strike"), 0), "Strike hits enemy with block")
	_assert_eq(_cm.active_enemies[0]["block"], 0, "Enemy block absorbed 4 damage")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 28, "Remaining 2 damage reduced enemy HP")

	# Gain 5 block vs enemy's turn-2 Attack 12 -> 7 HP damage (67 -> 60).
	_assert(_cm.play_card(_find_hand_index("defend"), -1), "Play Defend")
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 60, "5 block absorbed 5 of 12 damage; 7 HP lost (67 -> 60)")
	_assert_eq(_cm.player_block, 0, "Player block reset on turn 3")


func _test_enemy_intentions_and_dead_enemy_rules() -> void:
	print("Running: _test_enemy_intentions_and_dead_enemy_rules")
	_game_state.start_new_run(&"default_oath", 19)
	_game_state.master_deck.clear()
	var strike: CardData = load("res://data/cards/strike.tres")
	var defend: CardData = load("res://data/cards/defend.tres")
	_game_state.master_deck.append_array([strike, strike, defend, strike, strike])

	# Enemy 0: Multi-attack 3 x 2, then Debuff Weak 2
	var multi_enemy := _make_enemy("hound", 30, [
		{"type": GameEnums.EnemyIntentType.MULTI_ATTACK, "damage": 3, "hits": 2},
		{"type": GameEnums.EnemyIntentType.DEBUFF, "status": GameEnums.StatusType.WEAK, "amount": 2, "target": "player"},
	])
	# Enemy 1: Buff Strength +2, then Attack 10 (will be killed turn 1 so it must NOT act)
	var dead_enemy := _make_enemy("fragile", 5, [
		{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 25},
	])

	_cm.start_combat([multi_enemy, dead_enemy])

	# Kill enemy 1 on turn 1 with 1 Strike (6 dmg >= 5 HP).
	_assert(_cm.play_card(_find_hand_index("strike"), 1), "Kill enemy 1")
	_assert_eq(_cm.active_enemies[1]["current_hp"], 0, "Enemy 1 HP is 0")

	# Cannot target dead enemy 1!
	var next_strike := _find_hand_index("strike")
	var energy_before := _cm.current_energy
	_assert(not _cm.play_card(next_strike, 1), "Cannot play card on dead enemy")
	_assert_eq(_cm.current_energy, energy_before, "Failed play on dead target consumes 0 energy")

	# Play Defend (5 block) and end turn.
	# Enemy 0 multi-attacks 3 x 2: hit 1 blocked (5->2 block), hit 2 blocked 2 + 1 HP dmg (70 -> 69).
	# Enemy 1 is dead and has 25-damage intent, must NOT act!
	_assert(_cm.play_card(_find_hand_index("defend"), -1), "Play Defend")
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 69, "Multi-attack dealt 1 net dmg after 5 block; dead enemy did not act")

	# Turn 2: Enemy 0 intends Weak 2. End turn -> player receives Weak 2.
	_cm.end_player_turn()
	_assert_eq(int(_cm.player_statuses.get(GameEnums.StatusType.WEAK, 0)), 2, "Player received Weak 2 from debuff intent")

	# Turn 3: Weak reduces Strike (6) to int(floor(6 * 0.75)) = 4.
	_assert(_cm.play_card(_find_hand_index("strike"), 0), "Play Weakened Strike")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 26, "Weakened Strike dealt 4 damage (30 -> 26)")


func _test_multi_enemy_victory_persistence_and_reset() -> void:
	print("Running: _test_multi_enemy_victory_persistence_and_reset")
	_game_state.start_new_run(&"default_oath", 33)
	_game_state.master_deck.clear()
	var cleave := _make_card("cleave", 1, GameEnums.TargetType.ALL_ENEMIES, 10)
	_game_state.master_deck.append_array([cleave, cleave])

	var e1 := _make_enemy("e1", 10, [{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 8}])
	var e2 := _make_enemy("e2", 15, [{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 8}])
	_cm.start_combat([e1, e2])

	# Cleave 1 kills e1 (0 HP) and leaves e2 at 5 HP.
	_assert(_cm.play_card(0, -1), "Play Cleave 1")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 0, "Enemy 1 dead")
	_assert_eq(_cm.active_enemies[1]["current_hp"], 5, "Enemy 2 at 5 HP")
	_assert_eq(_cm.state, GameEnums.CombatState.PLAYER_TURN, "Combat continues while 1 enemy lives")

	# End turn -> only e2 attacks for 8 damage (70 -> 62 HP).
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 62, "Only living enemy attacked (70 -> 62)")

	# Cleave 2 kills e2 -> immediate Victory!
	_assert(_cm.play_card(0, -1), "Play Cleave 2")
	_assert_eq(_cm.state, GameEnums.CombatState.VICTORY, "Combat ends immediately in VICTORY when all enemies die")
	_assert(not _cm.play_card(0, -1), "Cannot play cards after VICTORY")

	# Start second encounter with same EnemyData e1/e2 -> Player HP persists (62), Enemy HP resets (10, 15).
	_cm.start_combat([e1, e2])
	_assert_eq(_game_state.current_hp, 62, "Player HP persists between encounters")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 10, "Enemy 1 HP reset for new encounter")
	_assert_eq(_cm.active_enemies[1]["current_hp"], 15, "Enemy 2 HP reset for new encounter")


func _test_defeat_by_enemy_and_broken_vow() -> void:
	print("Running: _test_defeat_by_enemy_and_broken_vow")
	# 1. Defeat by enemy attack
	_game_state.start_new_run(&"default_oath", 55)
	_game_state.modify_hp(-65) # HP = 5
	var killer := _make_enemy("executioner", 20, [{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 10}])
	_cm.start_combat([killer])
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 0, "Player HP reduced to 0")
	_assert_eq(_cm.state, GameEnums.CombatState.DEFEAT, "Combat enters DEFEAT when player dies to enemy")
	_assert(not _game_state.in_run, "Run ends on defeat")

	# 2. Defeat by Broken Vow self HP loss
	_game_state.start_new_run(&"default_oath", 56)
	_game_state.master_deck.clear()
	_game_state.master_deck.append(load("res://data/cards/broken_vow.tres"))
	_game_state.modify_hp(-68) # HP = 2
	_cm.start_combat([killer])
	_assert(_cm.play_card(0, -1), "Broken Vow plays at 2 HP")
	_assert_eq(_game_state.current_hp, 0, "Player HP clamped to 0 after Broken Vow")
	_assert_eq(_cm.state, GameEnums.CombatState.DEFEAT, "Combat enters DEFEAT immediately when Broken Vow kills player")


func _test_status_effects_vulnerable_weak_burn_bleed() -> void:
	print("Running: _test_status_effects_vulnerable_weak_burn_bleed")
	_game_state.start_new_run(&"default_oath", 77)
	_game_state.master_deck.clear()

	var strike: CardData = load("res://data/cards/strike.tres")
	var defend: CardData = load("res://data/cards/defend.tres")
	var vuln_card := _make_card("expose", 0, GameEnums.TargetType.SINGLE_ENEMY)
	vuln_card.custom_effects = [{"type": "apply_status", "status": GameEnums.StatusType.VULNERABLE, "amount": 2, "target": "enemy"}]
	var burn_card := _make_card("ignite", 0, GameEnums.TargetType.SINGLE_ENEMY)
	burn_card.custom_effects = [{"type": "apply_status", "status": GameEnums.StatusType.BURN, "amount": 4, "target": "enemy"}]
	var bleed_card := _make_card("lacerate", 0, GameEnums.TargetType.SINGLE_ENEMY)
	bleed_card.custom_effects = [{"type": "apply_status", "status": GameEnums.StatusType.BLEED, "amount": 5, "target": "enemy"}]

	_game_state.master_deck.append_array([strike, defend, vuln_card, burn_card, bleed_card])

	# Enemy attacks for 8 each turn.
	var enemy := _make_enemy("tester", 40, [
		{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 8},
	])
	_cm.start_combat([enemy])

	# 1. Vulnerable on enemy: Strike 6 -> 9 damage (40 -> 31).
	_assert(_cm.play_card(_find_hand_index("expose"), 0), "Apply Vulnerable 2 to enemy")
	_assert(_cm.play_card(_find_hand_index("strike"), 0), "Strike Vulnerable enemy")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 31, "Vulnerable enemy takes +50% attack damage (6 -> 9)")

	# 2. Burn + Bleed on enemy:
	# Enemy has 5 Bleed and 4 Burn. On enemy turn, enemy tries to Attack (8):
	# - Bleed triggers on attack -> enemy takes 5 damage (31 -> 26).
	# - Enemy completes Attack 8 -> player HP 70 -> 62.
	# - Burn triggers at end of enemy turn -> enemy takes 4 damage (26 -> 22), Burn ticks 4 -> 3, Bleed ticks 5 -> 4.
	_assert(_cm.play_card(_find_hand_index("ignite"), 0), "Apply Burn 4 to enemy")
	_assert(_cm.play_card(_find_hand_index("lacerate"), 0), "Apply Bleed 5 to enemy")
	_cm.end_player_turn()
	_assert_eq(_cm.active_enemies[0]["current_hp"], 22, "Enemy took 5 Bleed on attack + 4 Burn at end of turn (31 -> 22)")
	_assert_eq(int(_cm.active_enemies[0]["statuses"].get(GameEnums.StatusType.BURN, 0)), 3, "Enemy Burn decayed 4 -> 3")
	_assert_eq(int(_cm.active_enemies[0]["statuses"].get(GameEnums.StatusType.BLEED, 0)), 4, "Enemy Bleed decayed 5 -> 4")
	_assert_eq(_game_state.current_hp, 62, "Surviving enemy still completed attack")

	# 3. Player Weak, Vulnerable, Burn, and Bleed:
	# Give player Bleed 3, Burn 2, Weak 2, Vulnerable 1.
	_cm.player_statuses[GameEnums.StatusType.BLEED] = 3
	_cm.player_statuses[GameEnums.StatusType.BURN] = 2
	_cm.player_statuses[GameEnums.StatusType.WEAK] = 2
	_cm.player_statuses[GameEnums.StatusType.VULNERABLE] = 1

	# Playing Skill (Defend) should NOT trigger player Bleed!
	_assert(_cm.play_card(_find_hand_index("defend"), -1), "Play Defend while Bleeding")
	_assert_eq(_game_state.current_hp, 62, "Skill card does not trigger Bleed")

	# Playing Attack (Strike) triggers Bleed (3 damage absorbed by 5 block -> block 2).
	# Player is Weak (0.75) and enemy still has Vulnerable 1 (1.5): int(floor(6 * 0.75 * 1.5)) = 6 damage (22 -> 16).
	_assert(_cm.play_card(_find_hand_index("strike"), 0), "Play Strike while Weak and Bleeding")
	_assert_eq(_cm.player_block, 2, "Player Bleed dealt 3 damage on Attack (block 5 -> 2)")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 16, "Weak player vs Vulnerable enemy dealt 6 damage (22 -> 16)")

	# End turn: player takes Burn 2 (absorbed by remaining 2 block -> block 0, HP 62; Burn ticks 2 -> 1), Vulnerable ticks 1->0,
	# enemy takes Bleed 4 on attack (16 -> 12), deals 8 to player (no longer Vulnerable -> 62 -> 54), Burn 3 (12 -> 9).
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 54, "Player Burn consumed 2 block; enemy dealt 8 after Vulnerable expired (62 -> 54)")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 9, "Enemy took Bleed 4 + Burn 3 (16 -> 9)")

	# 4. Lethal Bleed kills enemy before its attack lands (player takes remaining Burn 1 at turn end: 54 -> 53):
	_cm.active_enemies[0]["current_hp"] = 3
	_cm.active_enemies[0]["statuses"][GameEnums.StatusType.BLEED] = 5
	_cm.end_player_turn()
	_assert_eq(_cm.state, GameEnums.CombatState.VICTORY, "Lethal Bleed kills attacking enemy and triggers VICTORY")
	_assert_eq(_game_state.current_hp, 53, "Enemy killed by Bleed does not deal attack damage; only player Burn 1 applies (54 -> 53)")


func _test_card_keywords_retain_exhaust_ethereal() -> void:
	print("Running: _test_card_keywords_retain_exhaust_ethereal")
	_game_state.start_new_run(&"default_oath", 88)
	_game_state.master_deck.clear()

	var retain_card := _make_card("hold_guard", 1, GameEnums.TargetType.SELF, 0, 5)
	retain_card.retain = true
	var exhaust_card := _make_card("ash_spark", 0, GameEnums.TargetType.SINGLE_ENEMY, 4, 0, 0, 0, 0, 0, 0, true)
	var ethereal_card := _make_card("phantom_vow", 1, GameEnums.TargetType.SELF, 0, 4)
	ethereal_card.ethereal = true
	var normal_card := _make_card("normal_strike", 1, GameEnums.TargetType.SINGLE_ENEMY, 6)

	_game_state.master_deck.append_array([retain_card, exhaust_card, ethereal_card, normal_card])
	var enemy := _make_enemy("dummy", 40, [{"type": GameEnums.EnemyIntentType.DEFEND, "block": 0}])
	_cm.start_combat([enemy])

	# Play only the exhaust card; leave retain, ethereal, and normal unplayed.
	_assert(_cm.play_card(_find_hand_index("ash_spark"), 0), "Play exhaust card")
	_assert_eq(_cm.exhaust_pile.size(), 1, "Played Exhaust card enters exhaust pile")

	# End turn:
	# - hold_guard (Retain) stays in hand!
	# - phantom_vow (Ethereal) goes to exhaust_pile (exhaust_pile -> 2)!
	# - normal_strike goes to discard_pile (1)!
	# - Next turn draws remaining from draw(0)->reshuffles discard(1) -> hand has hold_guard + normal_strike = 2!
	_cm.end_player_turn()
	_assert_eq(_cm.exhaust_pile.size(), 2, "Unplayed Ethereal card exhausted at end of turn")
	_assert(_find_hand_index("hold_guard") != -1, "Retain card stayed in hand across turn boundary")
	_assert(_find_hand_index("phantom_vow") == -1, "Ethereal card is gone from hand/deck")
	_assert(_find_hand_index("ash_spark") == -1, "Exhausted card is gone from hand/deck")


func _test_enemy_state_machines_and_intent_sync() -> void:
	print("Running: _test_enemy_state_machines_and_intent_sync")

	# 1. Hollow Soldier: 35 HP, alternates Attack 7 <-> Defend 6.
	_game_state.start_new_run(&"default_oath", 101)
	_game_state.master_deck.clear()
	var soldier: EnemyData = load("res://data/enemies/hollow_soldier.tres")
	_cm.start_combat([soldier])
	_assert_eq(_cm.active_enemies[0]["max_hp"], 35, "Hollow Soldier has 35 HP")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Attack 7", "Hollow Soldier T1 intent is Attack 7")
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 63, "Hollow Soldier T1 executed Attack 7 (70 -> 63)")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Defend 6", "Hollow Soldier T2 intent is Defend 6")
	_cm.end_player_turn()
	_assert_eq(_cm.active_enemies[0]["block"], 6, "Hollow Soldier T2 executed Defend 6")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Attack 7", "Hollow Soldier T3 cycles back to Attack 7")

	# 2. Grave Archer: 28 HP, 5x2, 5x2, Weak 2, wraps to 5x2.
	_game_state.start_new_run(&"default_oath", 102)
	_game_state.master_deck.clear()
	var archer: EnemyData = load("res://data/enemies/grave_archer.tres")
	_cm.start_combat([archer])
	_assert_eq(_cm.active_enemies[0]["max_hp"], 28, "Grave Archer has 28 HP")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Attack 5 x2", "Grave Archer T1 intent is Attack 5 x2")
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 60, "Grave Archer T1 dealt 10 damage (5 x 2)")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Attack 5 x2", "Grave Archer T2 intent is Attack 5 x2")
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 50, "Grave Archer T2 dealt 10 damage (5 x 2)")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Debuff: Weak 2", "Grave Archer T3 intent is Debuff: Weak 2")
	_cm.end_player_turn()
	_assert_eq(int(_cm.player_statuses.get(GameEnums.StatusType.WEAK, 0)), 2, "Grave Archer T3 applied Weak 2")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Attack 5 x2", "Grave Archer T4 wraps to Attack 5 x2")

	# 3. Oathbound Knight: 85 HP, Defend 10 -> Attack 11 -> Charge (+3 Str) -> Attack 21 (18 + 3) -> Defend 10.
	_game_state.start_new_run(&"default_oath", 103)
	_game_state.master_deck.clear()
	var knight: EnemyData = load("res://data/enemies/oathbound_knight.tres")
	_cm.start_combat([knight])
	_assert_eq(_cm.active_enemies[0]["max_hp"], 85, "Oathbound Knight has 85 HP")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Defend 10", "Knight T1 intent: Defend 10")
	_cm.end_player_turn()
	_assert_eq(_cm.active_enemies[0]["block"], 10, "Knight T1 gained 10 block")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Attack 11", "Knight T2 intent: Attack 11")
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 59, "Knight T2 dealt 11 damage (70 -> 59)")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Charging (+3 Strength)", "Knight T3 intent: Charging (+3 Strength)")
	_cm.end_player_turn()
	_assert_eq(int(_cm.active_enemies[0]["statuses"].get(GameEnums.StatusType.STRENGTH, 0)), 3, "Knight T3 gained 3 Strength")
	var t4_intent_text := CombatManager.format_intent_text(
		_cm.active_enemies[0]["current_intent"],
		_cm.active_enemies[0]["statuses"],
		_cm.player_statuses
	)
	_assert_eq(t4_intent_text, "Attack 21", "Knight T4 synchronized intent reflects +3 Strength (18 + 3 = 21)")
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 38, "Knight T4 dealt 21 damage (59 -> 38)")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Defend 10", "Knight T5 wraps to Defend 10")

	# 4. Ashen Priest: 55 HP, Burn 3 -> Vulnerable 2 -> Heal 8 -> Burn 3.
	_game_state.start_new_run(&"default_oath", 104)
	_game_state.master_deck.clear()
	var priest: EnemyData = load("res://data/enemies/ashen_priest.tres")
	_cm.start_combat([priest])
	_assert_eq(_cm.active_enemies[0]["max_hp"], 55, "Ashen Priest has 55 HP")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Debuff: Burn 3", "Priest T1 intent: Burn 3")
	_cm.end_player_turn()
	_assert_eq(int(_cm.player_statuses.get(GameEnums.StatusType.BURN, 0)), 3, "Priest T1 applied Burn 3 to player")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Debuff: Vulnerable 2", "Priest T2 intent: Vulnerable 2")
	_cm.end_player_turn()
	_assert_eq(_game_state.current_hp, 67, "Player took 3 Burn damage at end of T2 (70 -> 67)")
	_assert_eq(int(_cm.player_statuses.get(GameEnums.StatusType.VULNERABLE, 0)), 2, "Priest T2 applied Vulnerable 2")
	_cm.active_enemies[0]["current_hp"] = 40
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Heal 8", "Priest T3 intent: Heal 8")
	_cm.end_player_turn()
	_assert_eq(_cm.active_enemies[0]["current_hp"], 48, "Priest T3 healed itself 40 -> 48")
	_assert_eq(CombatManager.format_intent_text(_cm.active_enemies[0]["current_intent"]), "Debuff: Burn 3", "Priest T4 wraps to Burn 3")


func _test_broken_crown_relic() -> void:
	print("Running: _test_broken_crown_relic")
	_game_state.start_new_run(&"default_oath", 200)
	var broken_crown: RelicData = load("res://data/relics/broken_crown.tres")
	_assert(broken_crown != null, "Broken Crown resource loads")
	_game_state.add_relic(broken_crown)

	var enemy := _make_enemy("dummy", 20, [{"type": GameEnums.EnemyIntentType.DEFEND, "block": 1}])
	_cm.start_combat([enemy])
	_assert_eq(_game_state.oath_charges, 1, "Broken Crown grants +1 Oath Charge at start of combat 1")

	# Gain extra charge during combat, then start combat 2 -> resets first, then Broken Crown grants +1 again.
	_game_state.modify_oath_charges(2)
	_assert_eq(_game_state.oath_charges, 3, "Oath Charges accumulate within combat")
	_cm.start_combat([enemy])
	_assert_eq(_game_state.oath_charges, 1, "Oath Charges reset between combats and Broken Crown grants +1 on combat 2 start")


func _test_card_rewards_and_rarity_weighting() -> void:
	print("Running: _test_card_rewards_and_rarity_weighting")
	seed(4242)
	var pool: Array[CardData] = CardRewardGenerator.load_reward_pool()
	_assert(pool.size() >= 9, "Reward pool contains Common/Uncommon/Rare cards")
	for c in pool:
		_assert(c.rarity != GameEnums.Rarity.STARTER, "Starter cards excluded from reward pool")

	var choices: Array[CardData] = CardRewardGenerator.generate_card_choices(3)
	_assert_eq(choices.size(), 3, "Generates 3 card reward choices")
	var unique_ids := {}
	for ch in choices:
		unique_ids[ch.id] = true
	_assert_eq(unique_ids.size(), 3, "3 card reward choices are distinct")

	# Verify rarity weighting over 300 single-card rolls: Common > Uncommon > Rare.
	var rarity_counts := {
		GameEnums.Rarity.COMMON: 0,
		GameEnums.Rarity.UNCOMMON: 0,
		GameEnums.Rarity.RARE: 0,
	}
	for _i in 300:
		var pick: Array[CardData] = CardRewardGenerator.generate_card_choices(1, pool)
		rarity_counts[pick[0].rarity] += 1
	_assert(rarity_counts[GameEnums.Rarity.COMMON] > rarity_counts[GameEnums.Rarity.UNCOMMON], "Common rewards appear more often than Uncommon")
	_assert(rarity_counts[GameEnums.Rarity.UNCOMMON] > rarity_counts[GameEnums.Rarity.RARE], "Uncommon rewards appear more often than Rare")


func _test_deck_upgrades_duplication_removal_and_save() -> void:
	print("Running: _test_deck_upgrades_duplication_removal_and_save")
	_game_state.start_new_run(&"default_oath", 300)
	_assert_eq(_game_state.master_deck.size(), 10, "Starter deck starts at 10 cards")

	# 1. Upgrade card at index 0 (Strike -> Strike+, 6 -> 9 damage) without mutating index 1!
	_assert(_game_state.upgrade_card_in_deck(0), "Upgraded Strike at index 0")
	_assert(_game_state.master_deck[0].upgraded, "Card 0 is marked upgraded")
	_assert_eq(_game_state.master_deck[0].card_name, "Strike+", "Card 0 renamed to Strike+")
	_assert_eq(_game_state.master_deck[0].base_damage, 9, "Strike+ deals 9 damage")
	_assert(not _game_state.master_deck[1].upgraded, "Other Strike copies remain un-upgraded")
	_assert(not _game_state.upgrade_card_in_deck(0), "Already upgraded card cannot be upgraded twice")

	# 2. Card acquisition & duplication
	var cinder: CardData = load("res://data/cards/cinder_strike.tres")
	_game_state.add_card_to_deck(cinder)
	_assert_eq(_game_state.master_deck.size(), 11, "Card acquisition added Cinder Strike")
	_assert(_game_state.duplicate_card_in_deck(0), "Duplicated Strike+ at index 0")
	_assert_eq(_game_state.master_deck.size(), 12, "Duplication increased deck size to 12")
	_assert(_game_state.master_deck[11].upgraded, "Duplicated copy preserved upgraded state")
	_assert_eq(_game_state.master_deck[11].base_damage, 9, "Duplicated Strike+ retains 9 damage")

	# 3. Card removal with Gold (75g base cost)
	_assert_eq(_game_state.gold, 50, "Run starts with 50 gold")
	_game_state.modify_gold(50) # 50 -> 100 gold for removal test
	_assert_eq(_game_state.get_card_removal_cost(), 75, "Base card removal cost is 75 gold")
	_assert(_game_state.purchase_card_removal(11), "Purchased card removal with 100 gold")
	_assert_eq(_game_state.gold, 25, "Gold reduced by 75 (100 -> 25)")
	_assert_eq(_game_state.master_deck.size(), 11, "Deck reduced to 11 after removal")
	_assert(not _game_state.purchase_card_removal(0), "Cannot remove card with only 25 gold")
	_assert_eq(_game_state.master_deck.size(), 11, "Deck unchanged on failed removal")

	# 4. Save & Load persistence of upgraded deck and Oaths
	var bloodbound: OathData = load("res://data/oaths/bloodbound.tres")
	_game_state.add_oath(bloodbound)
	var save_mgr: Node = get_node("/root/SaveManager")
	_assert_eq(save_mgr.save_run(), OK, "Save run succeeds")
	_game_state.start_new_run(&"none", 999)
	_assert_eq(save_mgr.load_run(), OK, "Load run succeeds")
	_assert_eq(_game_state.master_deck.size(), 11, "Loaded deck has 11 cards")
	_assert(_game_state.master_deck[0].upgraded, "Loaded Strike+ remains upgraded")
	_assert_eq(_game_state.master_deck[0].base_damage, 9, "Loaded Strike+ retains 9 damage")
	_assert(_game_state.has_oath(&"bloodbound"), "Loaded run restores Bloodbound Oath")
	save_mgr.delete_saved_run()


func _test_oath_capacity_and_four_initial_oaths() -> void:
	print("Running: _test_oath_capacity_and_four_initial_oaths")
	var bloodbound: OathData = load("res://data/oaths/bloodbound.tres")
	var silent: OathData = load("res://data/oaths/the_silent.tres")
	var unbroken: OathData = load("res://data/oaths/the_unbroken.tres")
	var collector: OathData = load("res://data/oaths/the_collector.tres")

	# 1. Max 3 Oaths cap & duplicate prevention
	_game_state.start_new_run(&"default_oath", 401)
	_assert(_game_state.add_oath(bloodbound), "Bind Oath 1 (Bloodbound)")
	_assert(not _game_state.add_oath(bloodbound), "Cannot bind duplicate Oath")
	_assert(_game_state.add_oath(silent), "Bind Oath 2 (The Silent)")
	_assert(_game_state.add_oath(unbroken), "Bind Oath 3 (The Unbroken)")
	_assert_eq(_game_state.active_oaths.size(), 3, "Holds 3 Oaths")
	_assert(not _game_state.add_oath(collector), "Cannot exceed 3 Oaths per run")
	_assert_eq(_game_state.active_oaths.size(), 3, "Remains capped at 3 Oaths")

	# 2. Bloodbound: +3 attack damage, 50% less healing
	_game_state.start_new_run(&"default_oath", 402)
	_game_state.add_oath(bloodbound)
	_game_state.master_deck.clear()
	var strike: CardData = load("res://data/cards/strike.tres")
	var ward: CardData = load("res://data/cards/crimson_ward.tres")
	_game_state.master_deck.append_array([strike, ward])
	_game_state.modify_hp(-20) # HP = 50
	var dummy := _make_enemy("dummy", 40, [{"type": GameEnums.EnemyIntentType.DEFEND, "block": 0}])
	_cm.start_combat([dummy])
	_assert(_cm.play_card(_find_hand_index("strike"), 0), "Play Strike with Bloodbound")
	_assert_eq(_cm.active_enemies[0]["current_hp"], 31, "Bloodbound adds +3 damage to Strike (6+3 = 9, 40 -> 31)")
	_assert(_cm.play_card(_find_hand_index("crimson_ward"), -1), "Play Crimson Ward (heal 4)")
	_assert_eq(_game_state.current_hp, 52, "Bloodbound reduces healing by 50% (4 -> 2, 50 -> 52)")

	# 3. The Silent: every 3rd turn +1 energy, -1 draw
	_game_state.start_new_run(&"default_oath", 403)
	_game_state.add_oath(silent)
	_game_state.master_deck.clear()
	for i in 8:
		_game_state.master_deck.append(_make_card("s%d" % i, 1, GameEnums.TargetType.SELF, 0, 1))
	_cm.start_combat([dummy])
	_assert_eq(_cm.current_energy, 3, "The Silent Turn 1: 3 energy")
	_assert_eq(_cm.hand.size(), 5, "The Silent Turn 1: 5 cards drawn")
	_cm.end_player_turn()
	_assert_eq(_cm.current_energy, 3, "The Silent Turn 2: 3 energy")
	_assert_eq(_cm.hand.size(), 5, "The Silent Turn 2: 5 cards drawn")
	_cm.end_player_turn()
	_assert_eq(_cm.turn_number, 3, "Reached Turn 3")
	_assert_eq(_cm.current_energy, 4, "The Silent Turn 3: +1 energy (4)")
	_assert_eq(_cm.hand.size(), 4, "The Silent Turn 3: -1 draw (4 cards)")
	_cm.end_player_turn()
	_assert_eq(_cm.current_energy, 3, "The Silent Turn 4: back to 3 energy")
	_assert_eq(_cm.hand.size(), 5, "The Silent Turn 4: back to 5 cards")

	# 4. The Unbroken: start combat with 12 block; cannot gain block from cards on Turn 1
	_game_state.start_new_run(&"default_oath", 404)
	_game_state.add_oath(unbroken)
	_game_state.master_deck.clear()
	var defend: CardData = load("res://data/cards/defend.tres")
	_game_state.master_deck.append_array([defend, defend, defend, defend, defend])
	_cm.start_combat([dummy])
	_assert_eq(_cm.player_block, 12, "The Unbroken starts combat with 12 block")
	_assert(_cm.play_card(0, -1), "Play Defend on Turn 1")
	_assert_eq(_cm.player_block, 12, "Turn 1 Defend grants 0 block under The Unbroken")
	_cm.end_player_turn()
	_assert_eq(_cm.player_block, 0, "Turn 2 resets starting block to 0")
	_assert(_cm.play_card(0, -1), "Play Defend on Turn 2")
	_assert_eq(_cm.player_block, 5, "Turn 2 Defend grants full 5 block")

	# 5. The Collector: +2 gold after every combat, removal costs twice as much (150g)
	_game_state.start_new_run(&"default_oath", 405)
	_game_state.add_oath(collector)
	_assert_eq(_game_state.get_card_removal_cost(), 150, "The Collector doubles card removal cost (75 -> 150)")
	_assert(not _game_state.purchase_card_removal(0), "Cannot afford 150g removal with 50g")
	_game_state.master_deck.clear()
	_game_state.master_deck.append(strike)
	var weak_enemy := _make_enemy("fragile", 5, [{"type": GameEnums.EnemyIntentType.ATTACK, "damage": 1}])
	_cm.start_combat([weak_enemy])
	_assert(_cm.play_card(0, 0), "Kill enemy to win combat")
	_assert_eq(_cm.state, GameEnums.CombatState.VICTORY, "Combat won")
	_assert_eq(_game_state.gold, 52, "The Collector grants +2 gold after combat victory (50 -> 52)")


func _test_oath_charges_persist_in_combat_and_reset_after() -> void:
	print("Running: _test_oath_charges_persist_in_combat_and_reset_after")
	_game_state.start_new_run(&"default_oath", 500)
	_game_state.master_deck.clear()

	var oath_slash: CardData = load("res://data/cards/oath_slash.tres")
	var oath_breaker: CardData = load("res://data/cards/oath_breaker.tres")
	_game_state.master_deck.append_array([oath_slash, oath_slash, oath_breaker])
	var enemy := _make_enemy("boss", 50, [{"type": GameEnums.EnemyIntentType.DEFEND, "block": 0}])
	_cm.start_combat([enemy])

	# Generate 2 Oath Charges on Turn 1, end turn, verify they persist on Turn 2 and can power Oath Breaker.
	_assert(_cm.play_card(_find_hand_index("oath_slash"), 0), "Play Oath Slash 1")
	_assert(_cm.play_card(_find_hand_index("oath_slash"), 0), "Play Oath Slash 2")
	_assert_eq(_game_state.oath_charges, 2, "Oath Charges at 2 during Turn 1")
	_cm.end_player_turn()
	_assert_eq(_game_state.oath_charges, 2, "Oath Charges persist across turns within combat")
	_assert(_cm.play_card(_find_hand_index("oath_breaker"), 0), "Spend 2 Oath Charges on Turn 2 for Oath Breaker")
	_assert_eq(_game_state.oath_charges, 0, "Oath Breaker consumed 2 Oath Charges")

	# Generate 1 Oath Charge, then kill enemy -> Oath Charges reset to 0 after combat!
	_game_state.modify_oath_charges(2)
	var lethal_strike := _make_card("finisher", 1, GameEnums.TargetType.SINGLE_ENEMY, 50)
	_cm.hand.append(lethal_strike)
	_assert(_cm.play_card(_find_hand_index("finisher"), 0), "Win combat")
	_assert_eq(_cm.state, GameEnums.CombatState.VICTORY, "Combat won")
	_assert_eq(_game_state.oath_charges, 0, "Oath Charges reset to 0 after combat ends")


func _test_modular_effect_system_extensibility() -> void:
	print("Running: _test_modular_effect_system_extensibility")
	_game_state.start_new_run(&"default_oath", 600)
	_game_state.master_deck.clear()

	var custom_calls: Array[int] = [0]
	EffectSystem.register_handler("test_custom_pulse", func(eff: Dictionary, ctx: Dictionary) -> void:
		custom_calls[0] += int(eff.get("amount", 0))
		ctx["game_state"].modify_gold(int(eff.get("amount", 0)))
	)

	var custom_oath := OathData.new()
	custom_oath.id = &"custom_oath"
	custom_oath.effects = [{"trigger": GameEnums.RelicTrigger.ON_COMBAT_START, "type": "test_custom_pulse", "amount": 5}]
	_game_state.add_oath(custom_oath)

	var enemy := _make_enemy("dummy", 10, [{"type": GameEnums.EnemyIntentType.DEFEND, "block": 0}])
	_cm.start_combat([enemy])
	_assert_eq(custom_calls[0], 5, "Modular EffectSystem executed custom handler from OathData")
	_assert_eq(_game_state.gold, 55, "Custom Oath handler modified gold via context without touching CombatManager")
	EffectSystem.clear_custom_handlers()


func _test_run_start_values_and_act_titles() -> void:
	print("Running: _test_run_start_values_and_act_titles")
	_game_state.start_new_run(&"none", 701)
	_assert_eq(_game_state.current_hp, 70, "Run starts at 70 HP")
	_assert_eq(_game_state.max_hp, 70, "Run starts at 70 max HP")
	_assert_eq(_game_state.gold, 50, "Run starts with 50 gold")
	_assert_eq(_game_state.master_deck.size(), 10, "Run starts with 10-card starting deck")
	_assert_eq(_game_state.relics.size(), 0, "Run starts with no relics")
	_assert_eq(_game_state.active_oaths.size(), 0, "Run starts with no Oaths")
	_assert_eq(_game_state.get_act_title(1), "Act I: The Forsaken Lands", "Act I title matches")
	_assert_eq(_game_state.get_act_title(2), "Act II: The Withered Kingdom", "Act II title matches")
	_assert_eq(_game_state.get_act_title(3), "Act III: The Hollow Throne", "Act III title matches")


func _test_procedural_map_generation_and_traversal() -> void:
	print("Running: _test_procedural_map_generation_and_traversal")
	# Validate 30 generated maps across all 3 Acts for route integrity and required node mixture.
	for seed_i in range(1, 11):
		for act_i in range(1, 4):
			var m: Dictionary = MapGenerator.generate_act_map(act_i, seed_i * 37)
			_assert(MapGenerator.has_route_to_boss(m), "Act %d seed %d has valid route to Boss from all nodes" % [act_i, seed_i])
			var nodes: Dictionary = m["nodes"]
			var type_counts := {}
			for nid in nodes.keys():
				var t: int = int(nodes[nid]["type"])
				type_counts[t] = type_counts.get(t, 0) + 1
			_assert(int(type_counts.get(GameEnums.MapNodeType.BOSS, 0)) == 1, "Act %d has exactly 1 Boss" % act_i)
			_assert(int(type_counts.get(GameEnums.MapNodeType.ELITE_COMBAT, 0)) >= 1, "Act %d has at least 1 Elite" % act_i)
			_assert(int(type_counts.get(GameEnums.MapNodeType.REST_SITE, 0)) >= 1, "Act %d has at least 1 Rest site" % act_i)
			_assert(int(type_counts.get(GameEnums.MapNodeType.SHOP, 0)) >= 1, "Act %d has at least 1 Shop" % act_i)
			_assert(int(type_counts.get(GameEnums.MapNodeType.EVENT, 0)) >= 1, "Act %d has at least 1 Event" % act_i)
			_assert(int(type_counts.get(GameEnums.MapNodeType.TREASURE, 0)) >= 1, "Act %d has at least 1 Treasure" % act_i)

	# Verify traversal rules: only connected nodes selectable, visited nodes cannot be revisited.
	_game_state.start_new_run(&"none", 808)
	_game_state.map_state = MapGenerator.generate_act_map(1, 808)
	var row0_choices: Array[String] = MapGenerator.get_selectable_node_ids(_game_state.map_state)
	_assert(row0_choices.size() >= 1, "Row 0 offers selectable entry nodes")

	var first_id: String = row0_choices[0]
	var first_node: Dictionary = _game_state.map_state["nodes"][first_id]
	_game_state.enter_map_node(first_id, int(first_node["type"]), int(first_node["row"]))

	var next_choices: Array[String] = MapGenerator.get_selectable_node_ids(_game_state.map_state)
	_assert(not next_choices.has(first_id), "Visited node cannot be revisited")
	_assert_eq(next_choices.size(), (first_node["next_ids"] as Array).size(), "Next selectable nodes match connected edges")


func _test_act_progression_elites_bosses_and_save_resume() -> void:
	print("Running: _test_act_progression_elites_bosses_and_save_resume")
	_game_state.start_new_run(&"none", 909)
	_game_state.map_state = MapGenerator.generate_act_map(1, 909)

	# 1. Verify Act I/II/III Boss encounters and Elite encounter scaling
	var act1_boss: Array[EnemyData] = RunContentHelper.get_encounter_enemies(1, GameEnums.MapNodeType.BOSS)
	var act2_boss: Array[EnemyData] = RunContentHelper.get_encounter_enemies(2, GameEnums.MapNodeType.BOSS)
	var act3_boss: Array[EnemyData] = RunContentHelper.get_encounter_enemies(3, GameEnums.MapNodeType.BOSS)
	_assert_eq(act1_boss[0].id, &"warden_of_ash", "Act I boss is Warden of Ash")
	_assert_eq(act2_boss[0].id, &"blighted_sovereign", "Act II boss is Blighted Sovereign")
	_assert_eq(act3_boss[0].id, &"hollow_king", "Act III boss is The Hollow King")

	var elite1: Array[EnemyData] = RunContentHelper.get_encounter_enemies(1, GameEnums.MapNodeType.ELITE_COMBAT)
	_assert(elite1[0].is_elite, "Elite node spawns Elite enemy")
	_assert(RunContentHelper.get_random_unowned_relic(_game_state) != null, "Guaranteed unowned relic available for Elite/Treasure")

	# 2. Verify Rest Site 30% max HP heal
	_game_state.modify_hp(-40) # 70 -> 30
	var rest_heal: int = _game_state.heal(int(floor(float(_game_state.max_hp) * 0.30)))
	_assert_eq(rest_heal, 21, "Rest Site restores 30% of 70 max HP (21 HP)")
	_assert_eq(_game_state.current_hp, 51, "Player HP updated to 51")

	# 3. Verify Save & Resume mid-node vs resolved-map
	var first_id: String = MapGenerator.get_selectable_node_ids(_game_state.map_state)[0]
	_game_state.enter_map_node(first_id, GameEnums.MapNodeType.SHOP, 1)
	_assert_eq(_game_state.get_resume_scene_key(), &"shop", "Unresolved Shop node resumes directly to Shop")
	var save_mgr: Node = get_node("/root/SaveManager")
	_assert_eq(save_mgr.save_run(), OK, "Saved mid-run at Shop")

	_game_state.start_new_run(&"none", 111)
	_assert_eq(save_mgr.load_run(), OK, "Reloaded saved run")
	_assert_eq(_game_state.get_resume_scene_key(), &"shop", "Reloaded run preserves unresolved Shop resume target")
	_assert_eq(_game_state.current_hp, 51, "Reloaded run preserves HP")
	_assert((_game_state.map_state["visited_node_ids"] as Array).has(first_id), "Reloaded map preserves visited node")

	_game_state.mark_current_node_resolved()
	_assert_eq(_game_state.get_resume_scene_key(), &"map", "Resolved node resumes to Map")

	# 4. Verify Act transition clears old map for next Act
	_game_state.advance_act()
	_assert_eq(_game_state.current_act, 2, "Advanced to Act II")
	_assert(_game_state.map_state.is_empty(), "Map state cleared for new Act generation")
	save_mgr.delete_saved_run()


func _find_hand_index(card_id_str: String) -> int:
	var target := StringName(card_id_str)
	for i in _cm.hand.size():
		if _cm.hand[i].id == target:
			return i
	return -1
