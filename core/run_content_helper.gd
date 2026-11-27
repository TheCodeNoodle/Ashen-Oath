class_name RunContentHelper
extends RefCounted
## Centralizes encounter selection, reward scaling, shop pricing, and relic/Oath pools across Acts I-III.

const RELICS_DIR := "res://data/relics/"
const OATHS_DIR := "res://data/oaths/"
const POTIONS_DIR := "res://data/potions/"
const EVENTS_DIR := "res://data/events/"

const ELITE_REWARD_WEIGHTS: Dictionary = {
	GameEnums.Rarity.COMMON: 30.0,
	GameEnums.Rarity.UNCOMMON: 50.0,
	GameEnums.Rarity.RARE: 20.0,
}

const BOSS_REWARD_WEIGHTS: Dictionary = {
	GameEnums.Rarity.COMMON: 15.0,
	GameEnums.Rarity.UNCOMMON: 45.0,
	GameEnums.Rarity.RARE: 40.0,
}


static func get_encounter_enemies(act: int, node_type: int, floor_num: int = 0) -> Array[EnemyData]:
	var result: Array[EnemyData] = []
	if node_type == GameEnums.MapNodeType.BOSS:
		match act:
			1:
				_append_enemy(result, "res://data/enemies/warden_of_ash.tres")
			2:
				_append_enemy(result, "res://data/enemies/blighted_sovereign.tres")
			_:
				_append_enemy(result, "res://data/enemies/hollow_king.tres")
		return result

	if node_type == GameEnums.MapNodeType.ELITE_COMBAT:
		match act:
			1:
				_append_enemy(result, "res://data/enemies/oathbound_knight.tres")
			2:
				_append_enemy(result, "res://data/enemies/ashforged_warden.tres")
			_:
				_append_enemy(result, "res://data/enemies/abyssal_executioner.tres")
		return result

	# Normal Combat encounters scaled by Act and floor across all 12 non-elite normal enemies.
	match act:
		1:
			# Early Act I floors (0-2) use single-enemy easy pool; later floors spawn pairs.
			match floor_num:
				0:
					_append_enemy(result, "res://data/enemies/hollow_soldier.tres")
				1:
					_append_enemy(result, "res://data/enemies/ash_cultist.tres")
				2:
					_append_enemy(result, "res://data/enemies/mire_slime.tres")
				_:
					match posmod(floor_num, 3):
						0:
							_append_enemy(result, "res://data/enemies/hollow_soldier.tres")
							_append_enemy(result, "res://data/enemies/grave_archer.tres")
						1:
							_append_enemy(result, "res://data/enemies/mire_slime.tres")
							_append_enemy(result, "res://data/enemies/cinder_hound.tres")
						_:
							_append_enemy(result, "res://data/enemies/ash_cultist.tres")
							_append_enemy(result, "res://data/enemies/grave_archer.tres")
		2:
			match posmod(floor_num, 3):
				0:
					_append_enemy(result, "res://data/enemies/withered_stalker.tres")
					_append_enemy(result, "res://data/enemies/blight_weaver.tres")
				1:
					_append_enemy(result, "res://data/enemies/iron_zealot.tres")
					_append_enemy(result, "res://data/enemies/ashen_priest.tres")
				_:
					_append_enemy(result, "res://data/enemies/withered_stalker.tres")
					_append_enemy(result, "res://data/enemies/ashen_priest.tres")
		_:
			match posmod(floor_num, 3):
				0:
					_append_enemy(result, "res://data/enemies/throne_sentinel.tres")
					_append_enemy(result, "res://data/enemies/void_acolyte.tres")
				1:
					_append_enemy(result, "res://data/enemies/blood_herald.tres")
					_append_enemy(result, "res://data/enemies/void_acolyte.tres")
				_:
					_append_enemy(result, "res://data/enemies/throne_sentinel.tres")
					_append_enemy(result, "res://data/enemies/blood_herald.tres")
	return result


static func get_combat_gold_reward(node_type: int) -> int:
	match node_type:
		GameEnums.MapNodeType.ELITE_COMBAT:
			return randi_range(32, 42)
		GameEnums.MapNodeType.BOSS:
			return randi_range(55, 70)
		_:
			return randi_range(15, 22)


static func get_combat_reward_weights(node_type: int) -> Dictionary:
	match node_type:
		GameEnums.MapNodeType.ELITE_COMBAT:
			return ELITE_REWARD_WEIGHTS
		GameEnums.MapNodeType.BOSS:
			return BOSS_REWARD_WEIGHTS
		_:
			return CardRewardGenerator.DEFAULT_RARITY_WEIGHTS


static func load_all_relics() -> Array[RelicData]:
	var list: Array[RelicData] = []
	var dir: DirAccess = DirAccess.open(RELICS_DIR)
	if dir == null:
		return list
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			var clean := file_name.trim_suffix(".remap")
			if clean.ends_with(".tres"):
				var res := ResourceLoader.load(RELICS_DIR.path_join(clean))
				if res is RelicData:
					list.append(res as RelicData)
		file_name = dir.get_next()
	dir.list_dir_end()
	return list


static func get_random_unowned_relic(game_state: Node, exclude_ids: Array[StringName] = []) -> RelicData:
	var candidates: Array[RelicData] = []
	for relic in load_all_relics():
		if game_state != null and game_state.has_relic(relic.id):
			continue
		if exclude_ids.has(relic.id):
			continue
		candidates.append(relic)
	if candidates.is_empty():
		return null
	return candidates[randi() % candidates.size()]


static func load_all_oaths() -> Array[OathData]:
	var list: Array[OathData] = []
	var dir: DirAccess = DirAccess.open(OATHS_DIR)
	if dir == null:
		return list
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			var clean := file_name.trim_suffix(".remap")
			if clean.ends_with(".tres"):
				var res := ResourceLoader.load(OATHS_DIR.path_join(clean))
				if res is OathData:
					list.append(res as OathData)
		file_name = dir.get_next()
	dir.list_dir_end()
	return list


static func get_random_unowned_oath(game_state: Node) -> OathData:
	if game_state != null and game_state.active_oaths.size() >= game_state.MAX_OATHS:
		return null
	var candidates: Array[OathData] = []
	for oath in load_all_oaths():
		if game_state != null and game_state.has_oath(oath.id):
			continue
		candidates.append(oath)
	if candidates.is_empty():
		return null
	return candidates[randi() % candidates.size()]


static func get_card_shop_price(card: CardData) -> int:
	if card == null:
		return 50
	match card.rarity:
		GameEnums.Rarity.COMMON:
			return 50
		GameEnums.Rarity.UNCOMMON:
			return 75
		GameEnums.Rarity.RARE:
			return 125
		_:
			return 60


static func get_relic_shop_price(relic: RelicData) -> int:
	if relic == null:
		return 120
	match relic.rarity:
		GameEnums.Rarity.RARE:
			return 180
		GameEnums.Rarity.UNCOMMON:
			return 145
		_:
			return 115


static func load_all_potions() -> Array[PotionData]:
	var list: Array[PotionData] = []
	var dir: DirAccess = DirAccess.open(POTIONS_DIR)
	if dir == null:
		return list
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			var clean := file_name.trim_suffix(".remap")
			if clean.ends_with(".tres"):
				var res := ResourceLoader.load(POTIONS_DIR.path_join(clean))
				if res is PotionData:
					list.append(res as PotionData)
		file_name = dir.get_next()
	dir.list_dir_end()
	return list


static func get_random_potion(exclude_ids: Array[StringName] = []) -> PotionData:
	var candidates: Array[PotionData] = []
	for potion in load_all_potions():
		if exclude_ids.has(potion.id):
			continue
		candidates.append(potion)
	if candidates.is_empty():
		return null
	return candidates[randi() % candidates.size()]


static func get_potion_shop_price(potion: PotionData) -> int:
	if potion == null:
		return 45
	match potion.rarity:
		GameEnums.Rarity.RARE:
			return 85
		GameEnums.Rarity.UNCOMMON:
			return 65
		_:
			return 45


static func load_all_events() -> Array[EventData]:
	var list: Array[EventData] = []
	var dir: DirAccess = DirAccess.open(EVENTS_DIR)
	if dir == null:
		return list
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			var clean := file_name.trim_suffix(".remap")
			if clean.ends_with(".tres"):
				var res := ResourceLoader.load(EVENTS_DIR.path_join(clean))
				if res is EventData:
					list.append(res as EventData)
		file_name = dir.get_next()
	dir.list_dir_end()
	return list


static func get_random_event_for_act(act: int) -> EventData:
	var candidates: Array[EventData] = []
	for ev in load_all_events():
		if ev.is_valid_for_act(act):
			candidates.append(ev)
	if candidates.is_empty():
		return null
	return candidates[randi() % candidates.size()]


static func _append_enemy(out: Array[EnemyData], path: String) -> void:
	if ResourceLoader.exists(path):
		var e := ResourceLoader.load(path) as EnemyData
		if e != null:
			out.append(e)
