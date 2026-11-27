extends Node
## Central persistent run state across all scenes (Autoload: GameState).
## Owns player stats, deck, relics, active Oath, Act/Floor progression, and run signals.

signal run_started
signal run_ended(victory: bool)
signal hp_changed(current_hp: int, max_hp: int)
signal gold_changed(new_gold: int)
signal oath_charges_changed(current_charges: int, max_charges: int)
signal deck_updated
signal relic_added(relic: RelicData)
signal oaths_updated
signal potions_updated
signal act_changed(new_act: int)

const DEFAULT_MAX_HP: int = 70
const DEFAULT_BASE_ENERGY: int = 3
const DEFAULT_MAX_OATH_CHARGES: int = 10
const DEFAULT_STARTING_GOLD: int = 50
const BASE_CARD_REMOVAL_COST: int = 75
const MAX_OATHS: int = 3
const MAX_POTIONS: int = 3
const MAX_ACTS: int = 3

const ACT_TITLES: Dictionary = {
	1: "Act I: The Forsaken Lands",
	2: "Act II: The Withered Kingdom",
	3: "Act III: The Hollow Throne",
}

var in_run: bool = false
var run_victory: bool = false
var run_seed: int = 0
var current_act: int = 1
var current_floor: int = 0
var active_oath_id: StringName = &"none"
var current_node_type: int = GameEnums.MapNodeType.NORMAL_COMBAT
var node_resolved: bool = true

var max_hp: int = DEFAULT_MAX_HP
var current_hp: int = DEFAULT_MAX_HP
var gold: int = DEFAULT_STARTING_GOLD
var base_energy: int = DEFAULT_BASE_ENERGY
var oath_charges: int = 0
var max_oath_charges: int = DEFAULT_MAX_OATH_CHARGES

var master_deck: Array[CardData] = []
var relics: Array[RelicData] = []
var active_oaths: Array[OathData] = []
var potions: Array[PotionData] = []
## Serialized branching map progression state for the current Act.
var map_state: Dictionary = {}


func start_new_run(oath_id: StringName = &"none", custom_seed: int = 0) -> void:
	run_seed = custom_seed if custom_seed != 0 else randi()
	seed(run_seed)

	in_run = true
	run_victory = false
	current_act = 1
	current_floor = 0
	active_oath_id = oath_id
	current_node_type = GameEnums.MapNodeType.NORMAL_COMBAT
	node_resolved = true

	max_hp = DEFAULT_MAX_HP
	current_hp = max_hp
	gold = DEFAULT_STARTING_GOLD
	base_energy = DEFAULT_BASE_ENERGY
	oath_charges = 0
	max_oath_charges = DEFAULT_MAX_OATH_CHARGES

	master_deck.clear()
	relics.clear()
	active_oaths.clear()
	potions.clear()
	map_state.clear()

	_populate_starter_loadout()

	hp_changed.emit(current_hp, max_hp)
	gold_changed.emit(gold)
	oath_charges_changed.emit(oath_charges, max_oath_charges)
	act_changed.emit(current_act)
	oaths_updated.emit()
	potions_updated.emit()
	deck_updated.emit()
	run_started.emit()


func end_run(victory: bool) -> void:
	in_run = false
	run_victory = victory
	run_ended.emit(victory)


func get_act_title(act_num: int = current_act) -> String:
	return str(ACT_TITLES.get(act_num, "Act %d" % act_num))


func enter_map_node(node_id: String, node_type: int, floor_num: int) -> void:
	current_node_type = node_type
	current_floor = floor_num
	node_resolved = false
	if not map_state.is_empty():
		map_state["current_node_id"] = node_id
		var visited: Array = map_state.get("visited_node_ids", [])
		if not visited.has(node_id):
			visited.append(node_id)
		map_state["visited_node_ids"] = visited


func mark_current_node_resolved() -> void:
	node_resolved = true


func get_resume_scene_key() -> StringName:
	if node_resolved or map_state.get("current_node_id", "") == "":
		return &"map"
	match current_node_type:
		GameEnums.MapNodeType.NORMAL_COMBAT, GameEnums.MapNodeType.ELITE_COMBAT, GameEnums.MapNodeType.BOSS:
			return &"combat"
		GameEnums.MapNodeType.REST_SITE:
			return &"rest"
		GameEnums.MapNodeType.SHOP:
			return &"shop"
		GameEnums.MapNodeType.EVENT:
			return &"event"
		GameEnums.MapNodeType.TREASURE:
			return &"treasure"
		_:
			return &"map"


func modify_hp(delta: int) -> void:
	if delta > 0:
		heal(delta)
		return
	current_hp = clampi(current_hp + delta, 0, max_hp)
	hp_changed.emit(current_hp, max_hp)


func heal(amount: int) -> int:
	if amount <= 0:
		return 0
	var sources: Array = EffectSystem.collect_active_sources(self)
	var mult: float = EffectSystem.get_healing_multiplier(sources)
	var effective_heal: int = maxi(0, int(floor(float(amount) * mult)))
	var previous_hp: int = current_hp
	current_hp = clampi(current_hp + effective_heal, 0, max_hp)
	var actual_healed: int = current_hp - previous_hp
	hp_changed.emit(current_hp, max_hp)
	return actual_healed


func modify_max_hp(delta: int) -> void:
	max_hp = maxi(1, max_hp + delta)
	current_hp = clampi(current_hp, 0, max_hp)
	hp_changed.emit(current_hp, max_hp)


func modify_gold(delta: int) -> void:
	gold = maxi(0, gold + delta)
	gold_changed.emit(gold)


func modify_oath_charges(delta: int) -> void:
	oath_charges = clampi(oath_charges + delta, 0, max_oath_charges)
	oath_charges_changed.emit(oath_charges, max_oath_charges)


func reset_oath_charges() -> void:
	oath_charges = 0
	oath_charges_changed.emit(oath_charges, max_oath_charges)


func add_card_to_deck(card: CardData) -> void:
	if card == null:
		return
	master_deck.append(card.duplicate(true) as CardData)
	deck_updated.emit()


func remove_card_from_deck(index: int) -> bool:
	if index < 0 or index >= master_deck.size():
		return false
	master_deck.remove_at(index)
	deck_updated.emit()
	return true


func upgrade_card_in_deck(index: int) -> bool:
	if index < 0 or index >= master_deck.size():
		return false
	var card: CardData = master_deck[index]
	if card == null or not card.can_upgrade():
		return false
	master_deck[index] = card.create_upgraded_copy()
	deck_updated.emit()
	return true


func duplicate_card_in_deck(index: int) -> bool:
	if index < 0 or index >= master_deck.size():
		return false
	var card: CardData = master_deck[index]
	if card == null:
		return false
	master_deck.append(card.duplicate(true) as CardData)
	deck_updated.emit()
	return true


func get_card_removal_cost() -> int:
	var sources: Array = EffectSystem.collect_active_sources(self)
	var mult: float = EffectSystem.get_card_removal_cost_multiplier(sources)
	return maxi(0, int(round(float(BASE_CARD_REMOVAL_COST) * mult)))


func purchase_card_removal(index: int) -> bool:
	if index < 0 or index >= master_deck.size():
		return false
	var cost: int = get_card_removal_cost()
	if gold < cost:
		return false
	modify_gold(-cost)
	return remove_card_from_deck(index)


func add_relic(relic: RelicData) -> void:
	if relic == null:
		return
	relics.append(relic)
	relic_added.emit(relic)


func has_relic(relic_id: StringName) -> bool:
	for relic in relics:
		if relic.id == relic_id:
			return true
	return false


func can_add_oath(oath: OathData) -> bool:
	if oath == null:
		return false
	if active_oaths.size() >= MAX_OATHS:
		return false
	return not has_oath(oath.id)


func add_oath(oath: OathData) -> bool:
	if not can_add_oath(oath):
		return false
	active_oaths.append(oath)
	if active_oath_id == &"none":
		active_oath_id = oath.id
	oaths_updated.emit()
	return true


func remove_oath(oath_id: StringName) -> bool:
	for i in active_oaths.size():
		if active_oaths[i].id == oath_id:
			active_oaths.remove_at(i)
			oaths_updated.emit()
			return true
	return false


func has_oath(oath_id: StringName) -> bool:
	for oath in active_oaths:
		if oath != null and oath.id == oath_id:
			return true
	return false


func can_add_potion() -> bool:
	return potions.size() < MAX_POTIONS


func add_potion(potion: PotionData) -> bool:
	if potion == null or not can_add_potion():
		return false
	potions.append(potion)
	potions_updated.emit()
	return true


func remove_potion(index: int) -> bool:
	if index < 0 or index >= potions.size():
		return false
	potions.remove_at(index)
	potions_updated.emit()
	return true


func advance_act() -> void:
	if current_act < MAX_ACTS:
		current_act += 1
		current_floor = 0
		current_node_type = GameEnums.MapNodeType.NORMAL_COMBAT
		node_resolved = true
		map_state.clear()
		act_changed.emit(current_act)


func to_save_dict() -> Dictionary:
	var deck_entries: Array[Dictionary] = []
	for card in master_deck:
		if card != null and card.id != &"":
			deck_entries.append({
				"id": String(card.id),
				"upgraded": card.upgraded,
			})

	var relic_ids: Array[String] = []
	for relic in relics:
		if relic != null and relic.id != &"":
			relic_ids.append(String(relic.id))

	var oath_ids: Array[String] = []
	for oath in active_oaths:
		if oath != null and oath.id != &"":
			oath_ids.append(String(oath.id))

	var potion_ids: Array[String] = []
	for potion in potions:
		if potion != null and potion.id != &"":
			potion_ids.append(String(potion.id))

	return {
		"in_run": in_run,
		"run_victory": run_victory,
		"run_seed": run_seed,
		"current_act": current_act,
		"current_floor": current_floor,
		"active_oath_id": String(active_oath_id),
		"current_node_type": current_node_type,
		"node_resolved": node_resolved,
		"max_hp": max_hp,
		"current_hp": current_hp,
		"gold": gold,
		"base_energy": base_energy,
		"oath_charges": oath_charges,
		"max_oath_charges": max_oath_charges,
		"deck_entries": deck_entries,
		"relic_ids": relic_ids,
		"oath_ids": oath_ids,
		"potion_ids": potion_ids,
		"map_state": map_state.duplicate(true),
	}


func from_save_dict(
	data: Dictionary,
	card_lookup: Callable,
	relic_lookup: Callable,
	oath_lookup: Callable = Callable(),
	potion_lookup: Callable = Callable()
) -> bool:
	if data.is_empty():
		return false

	if not data.has("max_hp") or not data.has("current_hp"):
		return false

	in_run = bool(data.get("in_run", false))
	run_victory = bool(data.get("run_victory", false))
	run_seed = int(data.get("run_seed", 0))
	current_act = clampi(int(data.get("current_act", 1)), 1, MAX_ACTS)
	current_floor = maxi(0, int(data.get("current_floor", 0)))
	active_oath_id = StringName(str(data.get("active_oath_id", "none")))
	current_node_type = int(data.get("current_node_type", GameEnums.MapNodeType.NORMAL_COMBAT))
	node_resolved = bool(data.get("node_resolved", true))

	max_hp = maxi(1, int(data.get("max_hp", DEFAULT_MAX_HP)))
	current_hp = clampi(int(data.get("current_hp", max_hp)), 0, max_hp)
	if not in_run or current_hp <= 0:
		return false

	gold = maxi(0, int(data.get("gold", DEFAULT_STARTING_GOLD)))
	base_energy = maxi(1, int(data.get("base_energy", DEFAULT_BASE_ENERGY)))
	max_oath_charges = maxi(1, int(data.get("max_oath_charges", DEFAULT_MAX_OATH_CHARGES)))
	oath_charges = clampi(int(data.get("oath_charges", 0)), 0, max_oath_charges)

	master_deck.clear()
	var raw_deck_entries: Variant = data.get("deck_entries", null)
	if raw_deck_entries is Array:
		for raw_entry in raw_deck_entries:
			if raw_entry is Dictionary:
				var card_id := StringName(str(raw_entry.get("id", "")))
				var base_card: CardData = card_lookup.call(card_id)
				if base_card != null:
					var copy: CardData = base_card.create_upgraded_copy() if bool(raw_entry.get("upgraded", false)) else (base_card.duplicate(true) as CardData)
					master_deck.append(copy)
	elif data.get("deck_ids", null) is Array:
		for raw_id in data.get("deck_ids", []):
			var card: CardData = card_lookup.call(StringName(str(raw_id)))
			if card != null:
				master_deck.append(card.duplicate(true) as CardData)
			else:
				push_warning("GameState: Unknown card ID in save data: %s" % str(raw_id))

	relics.clear()
	var raw_relic_ids: Variant = data.get("relic_ids", [])
	if raw_relic_ids is Array:
		for raw_id in raw_relic_ids:
			var relic: RelicData = relic_lookup.call(StringName(str(raw_id)))
			if relic != null:
				relics.append(relic)
			else:
				push_warning("GameState: Unknown relic ID in save data: %s" % str(raw_id))

	active_oaths.clear()
	var raw_oath_ids: Variant = data.get("oath_ids", [])
	if oath_lookup.is_valid() and raw_oath_ids is Array:
		for raw_id in raw_oath_ids:
			var oath: OathData = oath_lookup.call(StringName(str(raw_id)))
			if oath != null and active_oaths.size() < MAX_OATHS:
				active_oaths.append(oath)

	potions.clear()
	var raw_potion_ids: Variant = data.get("potion_ids", [])
	if potion_lookup.is_valid() and raw_potion_ids is Array:
		for raw_id in raw_potion_ids:
			var potion: PotionData = potion_lookup.call(StringName(str(raw_id)))
			if potion != null and potions.size() < MAX_POTIONS:
				potions.append(potion)

	var saved_map: Variant = data.get("map_state", {})
	if saved_map is Dictionary and (saved_map.is_empty() or saved_map.get("nodes", null) is Dictionary):
		map_state = saved_map.duplicate(true)
	else:
		map_state = {}

	hp_changed.emit(current_hp, max_hp)
	gold_changed.emit(gold)
	oath_charges_changed.emit(oath_charges, max_oath_charges)
	act_changed.emit(current_act)
	oaths_updated.emit()
	potions_updated.emit()
	deck_updated.emit()
	return true


func _populate_starter_loadout() -> void:
	const STRIKE_PATH := "res://data/cards/strike.tres"
	const DEFEND_PATH := "res://data/cards/defend.tres"
	const OATH_SLASH_PATH := "res://data/cards/oath_slash.tres"
	const BROKEN_VOW_PATH := "res://data/cards/broken_vow.tres"

	_append_card_copies(STRIKE_PATH, 4)
	_append_card_copies(DEFEND_PATH, 4)
	_append_card_copies(OATH_SLASH_PATH, 1)
	_append_card_copies(BROKEN_VOW_PATH, 1)


func _append_card_copies(card_path: String, count: int) -> void:
	if not ResourceLoader.exists(card_path):
		push_warning("GameState: Missing starter card at '%s'." % card_path)
		return
	var card: CardData = load(card_path) as CardData
	if card == null:
		return
	for _i in count:
		master_deck.append(card.duplicate(true) as CardData)
