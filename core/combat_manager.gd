class_name CombatManager
extends Node
## Turn-based combat state machine and rules controller.
## Pure gameplay logic (no UI dependencies); Combat UI connects to these signals
## and invokes play_card() / end_player_turn().

signal state_changed(new_state: GameEnums.CombatState)
signal combat_started(enemies: Array[Dictionary])
signal turn_started(turn_number: int)
signal turn_ended(turn_number: int)
signal energy_changed(current_energy: int, max_energy: int)
signal player_block_changed(new_block: int)
signal player_statuses_changed(statuses: Dictionary)
signal piles_updated(draw_count: int, hand: Array[CardData], discard_count: int, exhaust_count: int)
signal cards_drawn(count: int)
signal card_played(card: CardData, target_enemy_index: int)
signal card_exhausted(card: CardData)
signal relic_activated(relic: RelicData)
signal enemy_updated(enemy_index: int, enemy_state: Dictionary)
signal enemy_phase_changed(enemy_index: int, phase_number: int, phase_name: String)
signal enemy_acted(enemy_index: int, intent: Dictionary)
signal damage_dealt(target_is_player: bool, enemy_index: int, hp_damage: int, blocked_damage: int)
signal powers_changed(active_powers: Array[Dictionary])
signal combat_ended(victory: bool)

const DEFAULT_HAND_DRAW: int = 5
const MAX_HAND_SIZE: int = 10

var state: GameEnums.CombatState = GameEnums.CombatState.INACTIVE
var turn_number: int = 0
var current_energy: int = 0
var max_energy: int = 3
var player_block: int = 0
var player_statuses: Dictionary = {}

var draw_pile: Array[CardData] = []
var hand: Array[CardData] = []
var discard_pile: Array[CardData] = []
var exhaust_pile: Array[CardData] = []
var active_powers: Array[Dictionary] = []

## Runtime enemy dictionaries:
## {"data": EnemyData, "current_hp": int, "max_hp": int, "block": int, "statuses": Dictionary, "phase": int, "phase_name": String, "ai_state": StringName, "current_intent": Dictionary}
var active_enemies: Array[Dictionary] = []


func start_combat(encounter_enemies: Array[EnemyData]) -> void:
	_set_state(GameEnums.CombatState.INITIALIZING)
	turn_number = 0
	max_energy = GameState.base_energy
	current_energy = max_energy
	player_block = 0
	player_statuses.clear()
	active_powers.clear()
	GameState.reset_oath_charges()

	_setup_piles_from_deck()
	_setup_enemies(encounter_enemies)
	_trigger_relics(GameEnums.RelicTrigger.ON_COMBAT_START)

	player_block_changed.emit(player_block)
	player_statuses_changed.emit(player_statuses.duplicate())
	powers_changed.emit(active_powers)
	combat_started.emit(active_enemies)

	if _check_combat_outcome():
		return

	_begin_player_turn()


func can_afford_card(hand_index: int) -> bool:
	if state != GameEnums.CombatState.PLAYER_TURN:
		return false
	if hand_index < 0 or hand_index >= hand.size():
		return false
	var card: CardData = hand[hand_index]
	if card == null or not card.is_playable():
		return false
	if current_energy < card.cost:
		return false
	if GameState.oath_charges < card.oath_charge_cost:
		return false
	return true


func is_valid_target(card: CardData, target_enemy_index: int) -> bool:
	if card == null:
		return false
	if card.target_type != GameEnums.TargetType.SINGLE_ENEMY:
		return true
	if target_enemy_index < 0 or target_enemy_index >= active_enemies.size():
		return false
	return int(active_enemies[target_enemy_index]["current_hp"]) > 0


func can_play_card(hand_index: int, target_enemy_index: int = -1) -> bool:
	if not can_afford_card(hand_index):
		return false
	var card: CardData = hand[hand_index]
	return is_valid_target(card, target_enemy_index)


func play_card(hand_index: int, target_enemy_index: int = -1) -> bool:
	if not can_play_card(hand_index, target_enemy_index):
		return false

	var card: CardData = hand[hand_index]

	# Consume resources only after validation succeeds.
	current_energy -= card.cost
	if card.oath_charge_cost > 0:
		GameState.modify_oath_charges(-card.oath_charge_cost)
	energy_changed.emit(current_energy, max_energy)

	hand.remove_at(hand_index)

	if card.exhausts:
		exhaust_pile.append(card)
		card_exhausted.emit(card)
		_trigger_relics(GameEnums.RelicTrigger.ON_EXHAUST, {"card": card})
	elif card.card_type != GameEnums.CardType.POWER:
		discard_pile.append(card)

	_resolve_card_effects(card, target_enemy_index)
	_trigger_relics(GameEnums.RelicTrigger.ON_CARD_PLAYED, {"card": card, "target_enemy_index": target_enemy_index})

	card_played.emit(card, target_enemy_index)
	_emit_piles_updated()
	_check_combat_outcome()
	return true


func use_potion(potion_index: int, target_enemy_index: int = -1) -> bool:
	if state != GameEnums.CombatState.PLAYER_TURN:
		return false
	if potion_index < 0 or potion_index >= GameState.potions.size():
		return false
	var potion: PotionData = GameState.potions[potion_index]
	if potion == null:
		return false
	if potion.target_type == GameEnums.TargetType.SINGLE_ENEMY:
		if target_enemy_index < 0 or target_enemy_index >= active_enemies.size():
			return false
		if int(active_enemies[target_enemy_index]["current_hp"]) <= 0:
			return false

	GameState.remove_potion(potion_index)
	var ctx: Dictionary = _build_effect_context({"potion": potion, "target_enemy_index": target_enemy_index})
	EffectSystem.execute_effects(potion.get_effects(), ctx)
	_trigger_relics(GameEnums.RelicTrigger.ON_POTION_USED, {"potion": potion})
	_emit_piles_updated()
	_check_combat_outcome()
	return true


func end_player_turn() -> void:
	if state != GameEnums.CombatState.PLAYER_TURN:
		return

	_trigger_relics(GameEnums.RelicTrigger.ON_TURN_END)
	_discard_end_of_turn_hand()

	if int(player_statuses.get(GameEnums.StatusType.BURN, 0)) > 0:
		var burn_dmg: int = int(player_statuses[GameEnums.StatusType.BURN])
		_damage_player(burn_dmg)

	_tick_end_of_turn_statuses(player_statuses)
	player_statuses_changed.emit(player_statuses.duplicate())
	turn_ended.emit(turn_number)

	if _check_combat_outcome():
		return

	_set_state(GameEnums.CombatState.ENEMY_TURN)
	_execute_enemy_turns()


func draw_cards(count: int) -> void:
	var drawn: int = 0
	for _i in count:
		if hand.size() >= MAX_HAND_SIZE:
			break
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			_reshuffle_discard_into_draw()
		var next_card: CardData = draw_pile.pop_back()
		hand.append(next_card)
		drawn += 1

	if drawn > 0:
		cards_drawn.emit(drawn)
	_emit_piles_updated()


func get_living_enemy_count() -> int:
	var count: int = 0
	for enemy in active_enemies:
		if int(enemy["current_hp"]) > 0:
			count += 1
	return count


static func format_intent_text(
	intent: Dictionary,
	attacker_statuses: Dictionary = {},
	defender_statuses: Dictionary = {}
) -> String:
	if intent.is_empty():
		return "Unknown"
	var intent_type: int = int(intent.get("type", GameEnums.EnemyIntentType.UNKNOWN))
	match intent_type:
		GameEnums.EnemyIntentType.ATTACK:
			var dmg: int = _compute_attack_damage(int(intent.get("damage", 0)), attacker_statuses, defender_statuses)
			return "Attack %d" % dmg
		GameEnums.EnemyIntentType.MULTI_ATTACK:
			var dmg: int = _compute_attack_damage(int(intent.get("damage", 0)), attacker_statuses, defender_statuses)
			return "Attack %d x%d" % [dmg, int(intent.get("hits", 1))]
		GameEnums.EnemyIntentType.DEFEND:
			return "Defend %d" % int(intent.get("block", 0))
		GameEnums.EnemyIntentType.ATTACK_DEFEND:
			var dmg: int = _compute_attack_damage(int(intent.get("damage", 0)), attacker_statuses, defender_statuses)
			return "Attack %d / Block %d" % [dmg, int(intent.get("block", 0))]
		GameEnums.EnemyIntentType.BUFF:
			if intent.has("label"):
				return str(intent["label"])
			return "Buff: %s +%d" % [_status_name(int(intent.get("status", 0))), int(intent.get("amount", 0))]
		GameEnums.EnemyIntentType.DEBUFF:
			return "Debuff: %s %d" % [_status_name(int(intent.get("status", 0))), int(intent.get("amount", 0))]
		GameEnums.EnemyIntentType.HEAL:
			return "Heal %d" % int(intent.get("heal", intent.get("amount", 0)))
		_:
			return "Unknown"


static func format_statuses_text(statuses: Dictionary) -> String:
	if statuses.is_empty():
		return ""
	var parts: Array[String] = []
	for status_key in statuses.keys():
		var amount: int = int(statuses[status_key])
		if amount != 0:
			parts.append("%s %d" % [_status_name(int(status_key)), amount])
	return ", ".join(parts)


static func _status_name(status_type: int) -> String:
	match status_type:
		GameEnums.StatusType.STRENGTH:
			return "Strength"
		GameEnums.StatusType.DEXTERITY:
			return "Dexterity"
		GameEnums.StatusType.VULNERABLE:
			return "Vulnerable"
		GameEnums.StatusType.WEAK:
			return "Weak"
		GameEnums.StatusType.FRAIL:
			return "Frail"
		GameEnums.StatusType.POISON:
			return "Poison"
		GameEnums.StatusType.BURN:
			return "Burn"
		GameEnums.StatusType.BLEED:
			return "Bleed"
		_:
			return "Status"


func _begin_player_turn() -> void:
	if state == GameEnums.CombatState.VICTORY or state == GameEnums.CombatState.DEFEAT:
		return

	if turn_number > 0:
		player_block = 0
		player_block_changed.emit(player_block)

	turn_number += 1

	var sources: Array = EffectSystem.collect_active_sources(GameState, self)
	var energy_bonus: int = EffectSystem.get_turn_energy_delta(sources, turn_number)
	current_energy = maxi(0, max_energy + energy_bonus)
	energy_changed.emit(current_energy, max_energy)

	_set_state(GameEnums.CombatState.PLAYER_TURN)
	_trigger_relics(GameEnums.RelicTrigger.ON_TURN_START)
	var cards_to_draw: int = maxi(0, DEFAULT_HAND_DRAW + EffectSystem.get_turn_draw_delta(sources, turn_number))
	draw_cards(cards_to_draw)
	_roll_enemy_intents()
	turn_started.emit(turn_number)


func _execute_enemy_turns() -> void:
	for i in active_enemies.size():
		var enemy: Dictionary = active_enemies[i]
		if int(enemy["current_hp"]) <= 0:
			continue
		enemy["block"] = 0
		_execute_single_enemy_intent(i, enemy)

		if int(enemy["current_hp"]) > 0 and int(enemy["statuses"].get(GameEnums.StatusType.BURN, 0)) > 0:
			var burn_dmg: int = int(enemy["statuses"][GameEnums.StatusType.BURN])
			_damage_enemy(i, burn_dmg)

		if int(enemy["current_hp"]) > 0:
			_tick_end_of_turn_statuses(enemy["statuses"])
			var enemy_data: EnemyData = enemy["data"] as EnemyData
			if enemy_data.uses_state_machine():
				enemy["ai_state"] = enemy_data.get_next_ai_state(enemy["ai_state"], enemy)

		enemy_updated.emit(i, enemy)
		if GameState.current_hp <= 0:
			break

	if _check_combat_outcome():
		return

	_begin_player_turn()


func _setup_piles_from_deck() -> void:
	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	exhaust_pile.clear()

	for card in GameState.master_deck:
		if card != null:
			draw_pile.append(card)
	draw_pile.shuffle()
	_emit_piles_updated()


func _setup_enemies(encounter_enemies: Array[EnemyData]) -> void:
	active_enemies.clear()
	for enemy_data in encounter_enemies:
		if enemy_data == null:
			continue
		active_enemies.append({
			"data": enemy_data,
			"current_hp": enemy_data.max_hp,
			"max_hp": enemy_data.max_hp,
			"block": 0,
			"statuses": {},
			"phase": 1,
			"phase_name": "",
			"ai_state": enemy_data.get_initial_ai_state(),
			"current_intent": {},
		})


func _roll_enemy_intents() -> void:
	for i in active_enemies.size():
		var enemy: Dictionary = active_enemies[i]
		if int(enemy["current_hp"]) <= 0:
			continue
		var enemy_data: EnemyData = enemy["data"] as EnemyData
		if enemy_data.uses_state_machine():
			enemy["current_intent"] = enemy_data.get_state_intent(enemy["ai_state"])
		else:
			enemy["current_intent"] = enemy_data.get_intent_for_turn(turn_number - 1)
		enemy_updated.emit(i, enemy)


func _discard_end_of_turn_hand() -> void:
	var retained: Array[CardData] = []
	for card in hand:
		if card.ethereal:
			exhaust_pile.append(card)
			card_exhausted.emit(card)
			_trigger_relics(GameEnums.RelicTrigger.ON_EXHAUST, {"card": card})
		elif card.retain:
			retained.append(card)
		else:
			discard_pile.append(card)
	hand = retained
	_emit_piles_updated()


func _reshuffle_discard_into_draw() -> void:
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	draw_pile.shuffle()


func _resolve_card_effects(card: CardData, target_enemy_index: int) -> void:
	if card.hp_loss > 0:
		GameState.modify_hp(-card.hp_loss)
		if GameState.current_hp <= 0:
			return

	if card.oath_charge_gain > 0:
		GameState.modify_oath_charges(card.oath_charge_gain)

	if card.energy_gain > 0:
		modify_energy(card.energy_gain)

	if card.base_heal > 0:
		GameState.heal(card.base_heal)

	if card.base_block > 0:
		grant_player_block(card.base_block, true, card)

	if card.card_type == GameEnums.CardType.ATTACK or card.base_damage > 0:
		var bleed_dmg: int = int(player_statuses.get(GameEnums.StatusType.BLEED, 0))
		if bleed_dmg > 0:
			_damage_player(bleed_dmg)
			if GameState.current_hp <= 0:
				return

	if card.base_damage > 0:
		_apply_card_damage(card, target_enemy_index)

	if not card.custom_effects.is_empty():
		if card.card_type == GameEnums.CardType.POWER:
			var immediate_effects: Array = []
			var persistent_effects: Array = []
			for eff in card.custom_effects:
				if eff is Dictionary and (eff.has("trigger") or eff.has("modifier")):
					persistent_effects.append(eff)
				else:
					immediate_effects.append(eff)
			if not immediate_effects.is_empty():
				var ctx_imm: Dictionary = _build_effect_context({"card": card, "target_enemy_index": target_enemy_index})
				EffectSystem.execute_effects(immediate_effects, ctx_imm)
			if not persistent_effects.is_empty():
				active_powers.append({
					"id": card.id,
					"name": card.card_name,
					"effects": persistent_effects,
				})
				powers_changed.emit(active_powers)
		else:
			var ctx: Dictionary = _build_effect_context({"card": card, "target_enemy_index": target_enemy_index})
			EffectSystem.execute_effects(card.custom_effects, ctx)

	if card.draw_count > 0:
		draw_cards(card.draw_count)


func _apply_card_damage(card: CardData, target_enemy_index: int) -> void:
	var hits: int = maxi(1, card.hit_count)
	var sources: Array = EffectSystem.collect_active_sources(GameState, self)
	var damage_bonus: int = EffectSystem.get_attack_damage_bonus(sources, {"card": card, "turn_number": turn_number})
	match card.target_type:
		GameEnums.TargetType.SINGLE_ENEMY:
			for _h in hits:
				if target_enemy_index < 0 or target_enemy_index >= active_enemies.size():
					break
				var enemy: Dictionary = active_enemies[target_enemy_index]
				if int(enemy["current_hp"]) <= 0:
					break
				var dmg: int = _compute_attack_damage(card.base_damage, player_statuses, enemy["statuses"], damage_bonus)
				_damage_enemy(target_enemy_index, dmg)
		GameEnums.TargetType.ALL_ENEMIES:
			for _h in hits:
				for i in active_enemies.size():
					var enemy: Dictionary = active_enemies[i]
					if int(enemy["current_hp"]) <= 0:
						continue
					var dmg: int = _compute_attack_damage(card.base_damage, player_statuses, enemy["statuses"], damage_bonus)
					_damage_enemy(i, dmg)


func grant_player_block(base_amount: int, from_card: bool = true, card: CardData = null) -> void:
	if base_amount <= 0:
		return
	if from_card:
		var sources: Array = EffectSystem.collect_active_sources(GameState, self)
		if not EffectSystem.is_card_block_allowed(sources, {"turn_number": turn_number, "card": card}):
			return
		var gained: int = _calculate_block(base_amount, player_statuses)
		player_block += gained
	else:
		player_block += base_amount
	player_block_changed.emit(player_block)


func modify_energy(delta: int) -> void:
	current_energy = maxi(0, current_energy + delta)
	energy_changed.emit(current_energy, max_energy)


func apply_direct_damage(base_amount: int, target: String, target_enemy_index: int) -> void:
	if base_amount <= 0:
		return
	var sources: Array = EffectSystem.collect_active_sources(GameState, self)
	var bonus: int = EffectSystem.get_attack_damage_bonus(sources, {"turn_number": turn_number})
	if target == "all_enemies":
		for i in active_enemies.size():
			if int(active_enemies[i]["current_hp"]) > 0:
				var dmg: int = _compute_attack_damage(base_amount, player_statuses, active_enemies[i]["statuses"], bonus)
				_damage_enemy(i, dmg)
	elif target_enemy_index >= 0 and target_enemy_index < active_enemies.size():
		if int(active_enemies[target_enemy_index]["current_hp"]) > 0:
			var dmg: int = _compute_attack_damage(base_amount, player_statuses, active_enemies[target_enemy_index]["statuses"], bonus)
			_damage_enemy(target_enemy_index, dmg)


func detonate_status_damage(status_type: int, multiplier: float, target: String, target_enemy_index: int) -> void:
	if target == "all_enemies":
		for i in active_enemies.size():
			if int(active_enemies[i]["current_hp"]) > 0:
				var stacks: int = int(active_enemies[i]["statuses"].get(status_type, 0))
				var dmg: int = int(floor(float(stacks) * multiplier))
				if dmg > 0:
					_damage_enemy(i, dmg)
	elif target_enemy_index >= 0 and target_enemy_index < active_enemies.size():
		if int(active_enemies[target_enemy_index]["current_hp"]) > 0:
			var stacks: int = int(active_enemies[target_enemy_index]["statuses"].get(status_type, 0))
			var dmg: int = int(floor(float(stacks) * multiplier))
			if dmg > 0:
				_damage_enemy(target_enemy_index, dmg)


func exhaust_hand_for_block(block_per_card: int) -> void:
	var count: int = hand.size()
	if count == 0:
		return
	for card in hand:
		exhaust_pile.append(card)
		card_exhausted.emit(card)
		_trigger_relics(GameEnums.RelicTrigger.ON_EXHAUST, {"card": card})
	hand.clear()
	if block_per_card > 0:
		grant_player_block(block_per_card * count, true)
	_emit_piles_updated()


func exhaust_random_cards_from_hand(count: int) -> void:
	for _i in count:
		if hand.is_empty():
			break
		var idx: int = randi() % hand.size()
		var card: CardData = hand[idx]
		hand.remove_at(idx)
		exhaust_pile.append(card)
		card_exhausted.emit(card)
		_trigger_relics(GameEnums.RelicTrigger.ON_EXHAUST, {"card": card})
	_emit_piles_updated()


func discard_hand_and_redraw(bonus_draw: int = 0) -> void:
	var count: int = hand.size()
	discard_pile.append_array(hand)
	hand.clear()
	draw_cards(count + bonus_draw)


func add_temp_cards_to_hand(card_id: StringName, count: int, upgraded: bool = false) -> void:
	var base: CardData = SaveManager.get_card_by_id(card_id)
	if base == null:
		return
	for _i in count:
		if hand.size() >= MAX_HAND_SIZE:
			break
		var copy: CardData = base.create_upgraded_copy() if upgraded else (base.duplicate(true) as CardData)
		hand.append(copy)
	_emit_piles_updated()


func upgrade_random_cards_in_hand(count: int) -> void:
	var upgradable_indices: Array[int] = []
	for i in hand.size():
		if hand[i].can_upgrade():
			upgradable_indices.append(i)
	upgradable_indices.shuffle()
	for i in mini(count, upgradable_indices.size()):
		var idx: int = upgradable_indices[i]
		hand[idx] = hand[idx].create_upgraded_copy()
	_emit_piles_updated()


func apply_status(status_type: int, amount: int, target: String, target_enemy_index: int) -> void:
	if target == "player":
		_add_status(player_statuses, status_type, amount)
		player_statuses_changed.emit(player_statuses.duplicate())
	elif target == "all_enemies":
		for i in active_enemies.size():
			if int(active_enemies[i]["current_hp"]) > 0:
				_add_status(active_enemies[i]["statuses"], status_type, amount)
				enemy_updated.emit(i, active_enemies[i])
	elif target_enemy_index >= 0 and target_enemy_index < active_enemies.size():
		if int(active_enemies[target_enemy_index]["current_hp"]) > 0:
			_add_status(active_enemies[target_enemy_index]["statuses"], status_type, amount)
			enemy_updated.emit(target_enemy_index, active_enemies[target_enemy_index])


func _apply_custom_effect(effect: Dictionary, target_enemy_index: int) -> void:
	var ctx: Dictionary = _build_effect_context({"target_enemy_index": target_enemy_index})
	EffectSystem.execute_effect(effect, ctx)


func _execute_single_enemy_intent(enemy_index: int, enemy: Dictionary) -> void:
	var intent: Dictionary = enemy.get("current_intent", {})
	if intent.is_empty():
		return

	var intent_type: int = int(intent.get("type", GameEnums.EnemyIntentType.UNKNOWN))
	var is_attack_intent: bool = (
		intent_type == GameEnums.EnemyIntentType.ATTACK
		or intent_type == GameEnums.EnemyIntentType.MULTI_ATTACK
		or intent_type == GameEnums.EnemyIntentType.ATTACK_DEFEND
	)
	if is_attack_intent:
		var bleed_dmg: int = int(enemy["statuses"].get(GameEnums.StatusType.BLEED, 0))
		if bleed_dmg > 0:
			_damage_enemy(enemy_index, bleed_dmg)
			if int(enemy["current_hp"]) <= 0:
				return

	match intent_type:
		GameEnums.EnemyIntentType.ATTACK:
			var dmg: int = _calculate_attack_damage(int(intent.get("damage", 0)), enemy["statuses"], player_statuses)
			_damage_player(dmg)
		GameEnums.EnemyIntentType.MULTI_ATTACK:
			var hits: int = maxi(1, int(intent.get("hits", 1)))
			var per_hit: int = int(intent.get("damage", 0))
			for _h in hits:
				if GameState.current_hp <= 0:
					break
				var dmg: int = _calculate_attack_damage(per_hit, enemy["statuses"], player_statuses)
				_damage_player(dmg)
		GameEnums.EnemyIntentType.DEFEND:
			var block_gain: int = _calculate_block(int(intent.get("block", 0)), enemy["statuses"])
			enemy["block"] = int(enemy["block"]) + block_gain
		GameEnums.EnemyIntentType.ATTACK_DEFEND:
			var block_gain: int = _calculate_block(int(intent.get("block", 0)), enemy["statuses"])
			enemy["block"] = int(enemy["block"]) + block_gain
			var dmg: int = _calculate_attack_damage(int(intent.get("damage", 0)), enemy["statuses"], player_statuses)
			_damage_player(dmg)
		GameEnums.EnemyIntentType.BUFF:
			var status_type: int = int(intent.get("status", GameEnums.StatusType.STRENGTH))
			var amount: int = int(intent.get("amount", 0))
			_add_status(enemy["statuses"], status_type, amount)
		GameEnums.EnemyIntentType.DEBUFF:
			var status_type: int = int(intent.get("status", GameEnums.StatusType.WEAK))
			var amount: int = int(intent.get("amount", 0))
			var target: String = str(intent.get("target", "player"))
			if target == "self":
				_add_status(enemy["statuses"], status_type, amount)
			else:
				_add_status(player_statuses, status_type, amount)
				player_statuses_changed.emit(player_statuses.duplicate())
		GameEnums.EnemyIntentType.HEAL:
			var heal_amount: int = maxi(0, int(intent.get("heal", intent.get("amount", 0))))
			enemy["current_hp"] = mini(int(enemy["max_hp"]), int(enemy["current_hp"]) + heal_amount)

	enemy_acted.emit(enemy_index, intent)
	enemy_updated.emit(enemy_index, enemy)


func _damage_enemy(enemy_index: int, incoming_damage: int) -> void:
	if incoming_damage <= 0:
		return
	var enemy: Dictionary = active_enemies[enemy_index]
	var was_alive: bool = int(enemy["current_hp"]) > 0
	var cur_block: int = int(enemy["block"])
	var blocked: int = mini(cur_block, incoming_damage)
	enemy["block"] = cur_block - blocked
	var remaining: int = incoming_damage - blocked
	enemy["current_hp"] = maxi(0, int(enemy["current_hp"]) - remaining)
	damage_dealt.emit(false, enemy_index, remaining, blocked)

	if was_alive and int(enemy["current_hp"]) == 0:
		_trigger_relics(GameEnums.RelicTrigger.ON_ENEMY_DEFEATED, {"enemy_index": enemy_index})
	elif int(enemy["current_hp"]) > 0:
		_check_enemy_phase_transition(enemy_index)

	enemy_updated.emit(enemy_index, enemy)


func _check_enemy_phase_transition(enemy_index: int) -> void:
	var enemy: Dictionary = active_enemies[enemy_index]
	var enemy_data: EnemyData = enemy["data"] as EnemyData
	if enemy_data == null:
		return
	var next_phase: Dictionary = enemy_data.get_triggered_phase(
		int(enemy["current_hp"]),
		int(enemy["max_hp"]),
		int(enemy.get("phase", 1))
	)
	if next_phase.is_empty():
		return

	var phase_num: int = int(next_phase.get("phase_number", 2))
	var phase_name: String = str(next_phase.get("phase_name", "Phase %d" % phase_num))
	enemy["phase"] = phase_num
	enemy["phase_name"] = phase_name

	if bool(next_phase.get("cleanse_debuffs", false)):
		for debuff in [
			GameEnums.StatusType.VULNERABLE,
			GameEnums.StatusType.WEAK,
			GameEnums.StatusType.FRAIL,
			GameEnums.StatusType.BURN,
			GameEnums.StatusType.BLEED,
			GameEnums.StatusType.POISON,
		]:
			(enemy["statuses"] as Dictionary).erase(debuff)

	if next_phase.has("gain_block"):
		enemy["block"] = int(enemy["block"]) + int(next_phase["gain_block"])
	if next_phase.has("gain_strength"):
		_add_status(enemy["statuses"], GameEnums.StatusType.STRENGTH, int(next_phase["gain_strength"]))

	if next_phase.has("entry_state"):
		var entry_state := StringName(str(next_phase["entry_state"]))
		enemy["ai_state"] = entry_state
		if enemy_data.uses_state_machine():
			enemy["current_intent"] = enemy_data.get_state_intent(entry_state)

	enemy_phase_changed.emit(enemy_index, phase_num, phase_name)


func _damage_player(incoming_damage: int) -> void:
	if incoming_damage <= 0:
		return
	var blocked: int = mini(player_block, incoming_damage)
	player_block -= blocked
	player_block_changed.emit(player_block)
	var remaining: int = incoming_damage - blocked
	damage_dealt.emit(true, -1, remaining, blocked)
	if remaining > 0:
		GameState.modify_hp(-remaining)
		_trigger_relics(GameEnums.RelicTrigger.ON_DAMAGE_TAKEN, {"amount": remaining})


func _calculate_attack_damage(base: int, attacker_statuses: Dictionary, defender_statuses: Dictionary) -> int:
	return _compute_attack_damage(base, attacker_statuses, defender_statuses)


static func _compute_attack_damage(
	base: int,
	attacker_statuses: Dictionary,
	defender_statuses: Dictionary,
	flat_bonus: int = 0
) -> int:
	var dmg: float = float(base + flat_bonus + int(attacker_statuses.get(GameEnums.StatusType.STRENGTH, 0)))
	if int(attacker_statuses.get(GameEnums.StatusType.WEAK, 0)) > 0:
		dmg *= 0.75
	if int(defender_statuses.get(GameEnums.StatusType.VULNERABLE, 0)) > 0:
		dmg *= 1.5
	return maxi(0, int(floor(dmg)))


func _calculate_block(base: int, entity_statuses: Dictionary) -> int:
	var blk: float = float(base + int(entity_statuses.get(GameEnums.StatusType.DEXTERITY, 0)))
	if int(entity_statuses.get(GameEnums.StatusType.FRAIL, 0)) > 0:
		blk *= 0.75
	return maxi(0, int(floor(blk)))


func _add_status(statuses: Dictionary, status_type: int, amount: int) -> void:
	if amount == 0:
		return
	var updated: int = int(statuses.get(status_type, 0)) + amount
	if updated == 0:
		statuses.erase(status_type)
	else:
		statuses[status_type] = updated


func _tick_end_of_turn_statuses(statuses: Dictionary) -> void:
	var timed_statuses := [
		GameEnums.StatusType.VULNERABLE,
		GameEnums.StatusType.WEAK,
		GameEnums.StatusType.FRAIL,
		GameEnums.StatusType.BURN,
		GameEnums.StatusType.BLEED,
	]
	for timed_status in timed_statuses:
		if statuses.has(timed_status):
			var next_val: int = int(statuses[timed_status]) - 1
			if next_val <= 0:
				statuses.erase(timed_status)
			else:
				statuses[timed_status] = next_val


func _check_combat_outcome() -> bool:
	if GameState.current_hp <= 0:
		_set_state(GameEnums.CombatState.DEFEAT)
		GameState.reset_oath_charges()
		GameState.end_run(false)
		combat_ended.emit(false)
		return true

	if get_living_enemy_count() == 0 and not active_enemies.is_empty():
		_set_state(GameEnums.CombatState.VICTORY)
		_trigger_relics(GameEnums.RelicTrigger.ON_COMBAT_END)
		GameState.reset_oath_charges()
		combat_ended.emit(true)
		return true

	return false


func _set_state(new_state: GameEnums.CombatState) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)


func _emit_piles_updated() -> void:
	piles_updated.emit(draw_pile.size(), hand, discard_pile.size(), exhaust_pile.size())


func _build_effect_context(extra: Dictionary = {}) -> Dictionary:
	var ctx: Dictionary = {
		"combat_manager": self,
		"game_state": GameState,
		"turn_number": turn_number,
	}
	for k in extra.keys():
		ctx[k] = extra[k]
	return ctx


func _trigger_relics(trigger: GameEnums.RelicTrigger, context: Dictionary = {}) -> void:
	var sources: Array = EffectSystem.collect_active_sources(GameState, self)
	var full_ctx: Dictionary = _build_effect_context(context)
	EffectSystem.execute_trigger(sources, trigger, full_ctx)
