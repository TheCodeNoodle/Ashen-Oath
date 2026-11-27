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
signal act_changed(new_act: int)

const DEFAULT_MAX_HP: int = 70
const DEFAULT_BASE_ENERGY: int = 3
const DEFAULT_MAX_OATH_CHARGES: int = 5
const DEFAULT_STARTING_GOLD: int = 100
const MAX_ACTS: int = 3

var in_run: bool = false
var run_seed: int = 0
var current_act: int = 1
var current_floor: int = 0
var active_oath_id: StringName = &"none"

var max_hp: int = DEFAULT_MAX_HP
var current_hp: int = DEFAULT_MAX_HP
var gold: int = DEFAULT_STARTING_GOLD
var base_energy: int = DEFAULT_BASE_ENERGY
var oath_charges: int = 0
var max_oath_charges: int = DEFAULT_MAX_OATH_CHARGES

var master_deck: Array[CardData] = []
var relics: Array[RelicData] = []
## Placeholder dictionary for branching map progression state.
var map_state: Dictionary = {}


func start_new_run(oath_id: StringName = &"none", custom_seed: int = 0) -> void:
	run_seed = custom_seed if custom_seed != 0 else randi()
	seed(run_seed)

	in_run = true
	current_act = 1
	current_floor = 0
	active_oath_id = oath_id

	max_hp = DEFAULT_MAX_HP
	current_hp = max_hp
	gold = DEFAULT_STARTING_GOLD
	base_energy = DEFAULT_BASE_ENERGY
	oath_charges = 0
	max_oath_charges = DEFAULT_MAX_OATH_CHARGES

	master_deck.clear()
	relics.clear()
	map_state.clear()

	_populate_starter_loadout()

	hp_changed.emit(current_hp, max_hp)
	gold_changed.emit(gold)
	oath_charges_changed.emit(oath_charges, max_oath_charges)
	act_changed.emit(current_act)
	deck_updated.emit()
	run_started.emit()


func end_run(victory: bool) -> void:
	in_run = false
	run_ended.emit(victory)


func modify_hp(delta: int) -> void:
	current_hp = clampi(current_hp + delta, 0, max_hp)
	hp_changed.emit(current_hp, max_hp)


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


func add_card_to_deck(card: CardData) -> void:
	if card == null:
		return
	master_deck.append(card)
	deck_updated.emit()


func remove_card_from_deck(index: int) -> bool:
	if index < 0 or index >= master_deck.size():
		return false
	master_deck.remove_at(index)
	deck_updated.emit()
	return true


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


func advance_act() -> void:
	if current_act < MAX_ACTS:
		current_act += 1
		current_floor = 0
		map_state.clear()
		act_changed.emit(current_act)


func to_save_dict() -> Dictionary:
	var deck_ids: Array[String] = []
	for card in master_deck:
		if card != null and card.id != &"":
			deck_ids.append(String(card.id))

	var relic_ids: Array[String] = []
	for relic in relics:
		if relic != null and relic.id != &"":
			relic_ids.append(String(relic.id))

	return {
		"in_run": in_run,
		"run_seed": run_seed,
		"current_act": current_act,
		"current_floor": current_floor,
		"active_oath_id": String(active_oath_id),
		"max_hp": max_hp,
		"current_hp": current_hp,
		"gold": gold,
		"base_energy": base_energy,
		"oath_charges": oath_charges,
		"max_oath_charges": max_oath_charges,
		"deck_ids": deck_ids,
		"relic_ids": relic_ids,
		"map_state": map_state.duplicate(true),
	}


func from_save_dict(data: Dictionary, card_lookup: Callable, relic_lookup: Callable) -> bool:
	if data.is_empty():
		return false

	in_run = bool(data.get("in_run", false))
	run_seed = int(data.get("run_seed", 0))
	current_act = int(data.get("current_act", 1))
	current_floor = int(data.get("current_floor", 0))
	active_oath_id = StringName(str(data.get("active_oath_id", "none")))

	max_hp = maxi(1, int(data.get("max_hp", DEFAULT_MAX_HP)))
	current_hp = clampi(int(data.get("current_hp", max_hp)), 0, max_hp)
	gold = maxi(0, int(data.get("gold", DEFAULT_STARTING_GOLD)))
	base_energy = maxi(1, int(data.get("base_energy", DEFAULT_BASE_ENERGY)))
	max_oath_charges = maxi(1, int(data.get("max_oath_charges", DEFAULT_MAX_OATH_CHARGES)))
	oath_charges = clampi(int(data.get("oath_charges", 0)), 0, max_oath_charges)

	master_deck.clear()
	for raw_id in data.get("deck_ids", []):
		var card: CardData = card_lookup.call(StringName(str(raw_id)))
		if card != null:
			master_deck.append(card)
		else:
			push_warning("GameState: Unknown card ID in save data: %s" % str(raw_id))

	relics.clear()
	for raw_id in data.get("relic_ids", []):
		var relic: RelicData = relic_lookup.call(StringName(str(raw_id)))
		if relic != null:
			relics.append(relic)
		else:
			push_warning("GameState: Unknown relic ID in save data: %s" % str(raw_id))

	var saved_map: Variant = data.get("map_state", {})
	map_state = saved_map.duplicate(true) if saved_map is Dictionary else {}

	hp_changed.emit(current_hp, max_hp)
	gold_changed.emit(gold)
	oath_charges_changed.emit(oath_charges, max_oath_charges)
	act_changed.emit(current_act)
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
		master_deck.append(card)
