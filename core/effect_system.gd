class_name EffectSystem
extends RefCounted
## Modular, data-driven effect and modifier pipeline shared by Cards, Relics, Oaths, Powers, Potions, and Events.
## Allows adding new content purely via Resource data without rewriting CombatManager.

static var _custom_handlers: Dictionary = {}


static func register_handler(effect_type: String, handler: Callable) -> void:
	_custom_handlers[effect_type] = handler


static func clear_custom_handlers() -> void:
	_custom_handlers.clear()


static func collect_active_sources(game_state: Node, combat_manager: Node = null) -> Array:
	var sources: Array = []
	if game_state != null:
		if game_state.get("active_oaths") is Array:
			sources.append_array(game_state.active_oaths)
		if game_state.get("relics") is Array:
			sources.append_array(game_state.relics)
	if combat_manager != null and combat_manager.get("active_powers") is Array:
		sources.append_array(combat_manager.active_powers)
	return sources


static func execute_trigger(
	sources: Array,
	trigger: GameEnums.RelicTrigger,
	context: Dictionary
) -> void:
	for src in sources:
		for entry in _extract_entries(src):
			if not (entry is Dictionary):
				continue
			if entry.has("modifier"):
				continue
			if int(entry.get("trigger", -1)) != int(trigger):
				continue
			if not _matches_condition(entry.get("condition", {}), context):
				continue
			execute_effect(entry, context)
			if src is RelicData and context.get("combat_manager") != null:
				var cm: Node = context["combat_manager"]
				if cm.has_signal("relic_activated"):
					cm.emit_signal("relic_activated", src)


static func execute_effects(effects: Array, context: Dictionary) -> void:
	for entry in effects:
		if not (entry is Dictionary):
			continue
		if entry.has("modifier"):
			continue
		if not _matches_condition(entry.get("condition", {}), context):
			continue
		execute_effect(entry, context)


static func execute_effect(effect: Dictionary, context: Dictionary) -> void:
	var effect_type: String = str(effect.get("type", ""))
	if effect_type.is_empty():
		return

	if _custom_handlers.has(effect_type):
		var handler: Callable = _custom_handlers[effect_type]
		if handler.is_valid():
			handler.call(effect, context)
			return

	var cm: CombatManager = context.get("combat_manager", null) as CombatManager
	var gs: Node = context.get("game_state", null)
	var target_enemy_index: int = int(context.get("target_enemy_index", -1))
	var amount: int = int(effect.get("amount", 0))
	var target: String = str(effect.get("target", "enemy"))

	match effect_type:
		"gain_oath_charges":
			if gs != null:
				gs.modify_oath_charges(amount)
		"spend_oath_charges":
			if gs != null:
				gs.modify_oath_charges(-amount)
		"gain_block":
			if cm != null:
				cm.grant_player_block(amount, false)
		"gain_card_block":
			if cm != null:
				cm.grant_player_block(amount, true, context.get("card", null) as CardData)
		"gain_energy":
			if cm != null:
				cm.modify_energy(amount)
		"draw":
			if cm != null:
				cm.draw_cards(amount)
		"heal":
			if gs != null:
				gs.heal(amount)
		"heal_percent_max_hp":
			if gs != null:
				var pct: float = float(effect.get("percent", 0.25))
				gs.heal(maxi(1, int(floor(float(gs.max_hp) * pct))))
		"gain_max_hp":
			if gs != null:
				gs.modify_max_hp(amount)
		"lose_hp":
			if gs != null:
				gs.modify_hp(-amount)
		"gain_gold":
			if gs != null:
				gs.modify_gold(amount)
		"damage":
			if cm != null:
				cm.apply_direct_damage(amount, target, target_enemy_index)
		"apply_status":
			if cm != null:
				var status_type: int = int(effect.get("status", GameEnums.StatusType.VULNERABLE))
				cm.apply_status(status_type, amount, target, target_enemy_index)
		"damage_per_oath_charge":
			if cm != null and gs != null:
				var per_charge: int = int(effect.get("per_charge", amount))
				var total: int = per_charge * int(gs.oath_charges)
				if total > 0:
					cm.apply_direct_damage(total, target, target_enemy_index)
		"block_per_oath_charge":
			if cm != null and gs != null:
				var per_charge: int = int(effect.get("per_charge", amount))
				var total: int = per_charge * int(gs.oath_charges)
				if total > 0:
					cm.grant_player_block(total, true, context.get("card", null) as CardData)
		"spend_all_oath_charges_damage":
			if cm != null and gs != null:
				var spent: int = int(gs.oath_charges)
				if spent > 0:
					gs.reset_oath_charges()
					var per_charge: int = int(effect.get("per_charge", amount))
					cm.apply_direct_damage(per_charge * spent, target, target_enemy_index)
		"damage_per_active_oath":
			if cm != null and gs != null:
				var per_oath: int = int(effect.get("per_oath", amount))
				var total: int = per_oath * (gs.active_oaths as Array).size()
				if total > 0:
					cm.apply_direct_damage(total, target, target_enemy_index)
		"draw_per_active_oath":
			if cm != null and gs != null:
				var per_oath: int = int(effect.get("per_oath", 1))
				var total: int = per_oath * (gs.active_oaths as Array).size()
				if total > 0:
					cm.draw_cards(total)
		"damage_equal_to_block":
			if cm != null:
				var mult: float = float(effect.get("multiplier", 1.0))
				var total: int = maxi(0, int(floor(float(cm.player_block) * mult)))
				if total > 0:
					cm.apply_direct_damage(total, target, target_enemy_index)
		"damage_per_exhausted":
			if cm != null:
				var per_card: int = int(effect.get("per_card", amount))
				var total: int = per_card * cm.exhaust_pile.size()
				if total > 0:
					cm.apply_direct_damage(total, target, target_enemy_index)
		"detonate_burn":
			if cm != null:
				var mult: float = float(effect.get("multiplier", 1.0))
				cm.detonate_status_damage(GameEnums.StatusType.BURN, mult, target, target_enemy_index)
		"rupture_bleed":
			if cm != null:
				var mult: float = float(effect.get("multiplier", 1.0))
				cm.detonate_status_damage(GameEnums.StatusType.BLEED, mult, target, target_enemy_index)
		"conditional_bonus":
			if _matches_condition(effect.get("condition", {}), context):
				execute_effects(effect.get("then_effects", []), context)
		"exhaust_other_hand_cards_for_block":
			if cm != null:
				var per_card_blk: int = int(effect.get("block_per_card", amount))
				cm.exhaust_hand_for_block(per_card_blk)
		"exhaust_random_card_in_hand":
			if cm != null:
				cm.exhaust_random_cards_from_hand(maxi(1, amount))
		"discard_hand_and_draw":
			if cm != null:
				cm.discard_hand_and_redraw(int(effect.get("bonus_draw", 0)))
		"add_temp_card_to_hand":
			if cm != null:
				var card_id := StringName(str(effect.get("card_id", "strike")))
				var count: int = maxi(1, int(effect.get("count", 1)))
				var upg: bool = bool(effect.get("upgraded", false))
				cm.add_temp_cards_to_hand(card_id, count, upg)
		"upgrade_hand_this_combat":
			if cm != null:
				cm.upgrade_random_cards_in_hand(maxi(1, amount))
		"upgrade_random_card":
			if gs != null:
				_upgrade_random_in_deck(gs)
		"duplicate_random_card":
			if gs != null and not (gs.master_deck as Array).is_empty():
				gs.duplicate_card_in_deck(randi() % (gs.master_deck as Array).size())
		"remove_random_card":
			if gs != null and not (gs.master_deck as Array).is_empty():
				gs.remove_card_from_deck(randi() % (gs.master_deck as Array).size())
		"bind_random_oath":
			if gs != null:
				var oath: OathData = RunContentHelper.get_random_unowned_oath(gs)
				if oath != null:
					gs.add_oath(oath)
		"gain_random_relic":
			if gs != null:
				var relic: RelicData = RunContentHelper.get_random_unowned_relic(gs)
				if relic != null:
					gs.add_relic(relic)
		"gain_random_potion":
			if gs != null:
				var potion: PotionData = RunContentHelper.get_random_potion()
				if potion != null:
					gs.add_potion(potion)


static func get_attack_damage_bonus(sources: Array, context: Dictionary = {}) -> int:
	var bonus: int = 0
	for entry in _iter_modifiers(sources, "attack_damage", context):
		bonus += int(entry.get("bonus", 0))
	return bonus


static func get_healing_multiplier(sources: Array, context: Dictionary = {}) -> float:
	var mult: float = 1.0
	for entry in _iter_modifiers(sources, "healing_multiplier", context):
		mult *= float(entry.get("multiplier", 1.0))
	return maxf(0.0, mult)


static func is_card_block_allowed(sources: Array, context: Dictionary) -> bool:
	var turn_num: int = int(context.get("turn_number", 0))
	for entry in _iter_modifiers(sources, "block_cards_on_turn", context):
		if int(entry.get("turn", -1)) == turn_num:
			return false
	return true


static func get_turn_energy_delta(sources: Array, turn_number: int) -> int:
	var context := {"turn_number": turn_number}
	var delta: int = 0
	for entry in _iter_modifiers(sources, "turn_energy", context):
		delta += int(entry.get("bonus", 0))
	return delta


static func get_turn_draw_delta(sources: Array, turn_number: int) -> int:
	var context := {"turn_number": turn_number}
	var delta: int = 0
	for entry in _iter_modifiers(sources, "turn_draw", context):
		delta += int(entry.get("delta", 0))
	return delta


static func get_card_removal_cost_multiplier(sources: Array) -> float:
	var mult: float = 1.0
	for entry in _iter_modifiers(sources, "card_removal_cost_multiplier", {}):
		mult *= float(entry.get("multiplier", 1.0))
	return maxf(0.0, mult)


static func _extract_entries(src: Variant) -> Array:
	if src == null:
		return []
	if src is Dictionary:
		return src.get("effects", [])
	if src.has_method("get_effects"):
		return src.get_effects()
	return []


static func _iter_modifiers(sources: Array, modifier_name: String, context: Dictionary) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for src in sources:
		for entry in _extract_entries(src):
			if not (entry is Dictionary):
				continue
			if str(entry.get("modifier", "")) != modifier_name:
				continue
			if not _matches_condition(entry.get("condition", {}), context):
				continue
			matches.append(entry)
	return matches


static func _matches_condition(condition: Variant, context: Dictionary) -> bool:
	if not (condition is Dictionary) or condition.is_empty():
		return true
	var cond: Dictionary = condition
	var turn_num: int = int(context.get("turn_number", 0))
	var cm: CombatManager = context.get("combat_manager", null) as CombatManager
	var gs: Node = context.get("game_state", null)

	if cond.has("every_n_turns"):
		var n: int = maxi(1, int(cond["every_n_turns"]))
		if turn_num <= 0 or (turn_num % n) != 0:
			return false
	if cond.has("on_turn"):
		if turn_num != int(cond["on_turn"]):
			return false
	if cond.has("turn_number_lte"):
		if turn_num > int(cond["turn_number_lte"]):
			return false
	if cond.has("card_type"):
		var played_card: CardData = context.get("card", null) as CardData
		if played_card == null or int(played_card.card_type) != int(cond["card_type"]):
			return false
	if cond.has("oath_charges_gte") and gs != null:
		if int(gs.oath_charges) < int(cond["oath_charges_gte"]):
			return false
	if cond.has("hp_below_half") and bool(cond["hp_below_half"]) and gs != null:
		if int(gs.current_hp) > int(gs.max_hp / 2):
			return false
	if cond.has("no_block") and bool(cond["no_block"]) and cm != null:
		if cm.player_block > 0:
			return false
	if cond.has("target_has_status") and cm != null:
		var idx: int = int(context.get("target_enemy_index", -1))
		if idx < 0 or idx >= cm.active_enemies.size():
			return false
		var st_type: int = int(cond["target_has_status"])
		if int(cm.active_enemies[idx]["statuses"].get(st_type, 0)) <= 0:
			return false
	return true


static func _upgrade_random_in_deck(gs: Node) -> void:
	var candidates: Array[int] = []
	for i in (gs.master_deck as Array).size():
		var c: CardData = gs.master_deck[i] as CardData
		if c != null and c.can_upgrade():
			candidates.append(i)
	if not candidates.is_empty():
		gs.upgrade_card_in_deck(candidates[randi() % candidates.size()])
