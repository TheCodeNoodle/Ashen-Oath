class_name EffectSystem
extends RefCounted
## Modular, data-driven effect and modifier pipeline shared by Cards, Relics, and Oaths.
## Allows adding new cards, relics, and Oaths purely via Resource data without rewriting CombatManager.

static var _custom_handlers: Dictionary = {}


static func register_handler(effect_type: String, handler: Callable) -> void:
	_custom_handlers[effect_type] = handler


static func clear_custom_handlers() -> void:
	_custom_handlers.clear()


static func collect_active_sources(game_state: Node) -> Array:
	var sources: Array = []
	if game_state == null:
		return sources
	if game_state.get("active_oaths") is Array:
		sources.append_array(game_state.active_oaths)
	if game_state.get("relics") is Array:
		sources.append_array(game_state.relics)
	return sources


static func execute_trigger(
	sources: Array,
	trigger: GameEnums.RelicTrigger,
	context: Dictionary
) -> void:
	for src in sources:
		if src == null or not src.has_method("get_effects"):
			continue
		var entries: Array = src.get_effects()
		for entry in entries:
			if not (entry is Dictionary):
				continue
			if entry.has("modifier"):
				continue
			if int(entry.get("trigger", -1)) != int(trigger):
				continue
			if not _matches_condition(entry.get("condition", {}), context):
				continue
			execute_effect(entry, context)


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
		"gain_energy":
			if cm != null:
				cm.modify_energy(amount)
		"draw":
			if cm != null:
				cm.draw_cards(amount)
		"heal":
			if gs != null:
				gs.heal(amount)
		"lose_hp":
			if gs != null:
				gs.modify_hp(-amount)
		"gain_gold":
			if gs != null:
				gs.modify_gold(amount)
		"damage":
			if cm != null:
				cm.apply_direct_damage(amount, str(effect.get("target", "enemy")), target_enemy_index)
		"apply_status":
			if cm != null:
				var status_type: int = int(effect.get("status", GameEnums.StatusType.VULNERABLE))
				var target: String = str(effect.get("target", "enemy"))
				cm.apply_status(status_type, amount, target, target_enemy_index)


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


static func _iter_modifiers(sources: Array, modifier_name: String, context: Dictionary) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for src in sources:
		if src == null or not src.has_method("get_effects"):
			continue
		for entry in src.get_effects():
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
	if cond.has("every_n_turns"):
		var n: int = maxi(1, int(cond["every_n_turns"]))
		if turn_num <= 0 or (turn_num % n) != 0:
			return false
	if cond.has("on_turn"):
		if turn_num != int(cond["on_turn"]):
			return false
	return true
