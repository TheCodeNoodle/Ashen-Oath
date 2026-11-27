class_name CardRewardGenerator
extends RefCounted
## Generates rarity-weighted card reward choices from reward-eligible CardData resources.

const CARDS_DIR: String = "res://data/cards/"
const DEFAULT_RARITY_WEIGHTS: Dictionary = {
	GameEnums.Rarity.COMMON: 60.0,
	GameEnums.Rarity.UNCOMMON: 30.0,
	GameEnums.Rarity.RARE: 10.0,
}


static func load_reward_pool() -> Array[CardData]:
	var pool: Array[CardData] = []
	var dir: DirAccess = DirAccess.open(CARDS_DIR)
	if dir == null:
		return pool

	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			var clean_name: String = file_name.trim_suffix(".remap")
			if clean_name.ends_with(".tres"):
				var res: Resource = ResourceLoader.load(CARDS_DIR.path_join(clean_name))
				if res is CardData:
					var card: CardData = res as CardData
					if is_reward_eligible(card):
						pool.append(card)
		file_name = dir.get_next()
	dir.list_dir_end()
	return pool


static func is_reward_eligible(card: CardData) -> bool:
	if card == null:
		return false
	if card.card_type == GameEnums.CardType.STATUS or card.card_type == GameEnums.CardType.CURSE:
		return false
	return (
		card.rarity == GameEnums.Rarity.COMMON
		or card.rarity == GameEnums.Rarity.UNCOMMON
		or card.rarity == GameEnums.Rarity.RARE
	)


static func generate_card_choices(
	count: int = 3,
	custom_pool: Array[CardData] = [],
	rarity_weights: Dictionary = DEFAULT_RARITY_WEIGHTS
) -> Array[CardData]:
	var source_pool: Array[CardData] = custom_pool if not custom_pool.is_empty() else load_reward_pool()
	var buckets: Dictionary = {
		GameEnums.Rarity.COMMON: [],
		GameEnums.Rarity.UNCOMMON: [],
		GameEnums.Rarity.RARE: [],
	}

	for card in source_pool:
		if is_reward_eligible(card):
			(buckets[card.rarity] as Array).append(card)

	var choices: Array[CardData] = []
	var used_ids: Dictionary = {}

	for _i in count:
		var chosen_rarity: int = _roll_available_rarity(buckets, used_ids, rarity_weights)
		if chosen_rarity == -1:
			break
		var candidates: Array = _get_unused_in_bucket(buckets[chosen_rarity], used_ids)
		if candidates.is_empty():
			break
		var picked: CardData = candidates[randi() % candidates.size()] as CardData
		used_ids[picked.id] = true
		choices.append(picked.duplicate(true) as CardData)

	return choices


static func _roll_available_rarity(
	buckets: Dictionary,
	used_ids: Dictionary,
	rarity_weights: Dictionary
) -> int:
	var available_rarities: Array[int] = []
	var total_weight: float = 0.0

	for rarity_key in [GameEnums.Rarity.COMMON, GameEnums.Rarity.UNCOMMON, GameEnums.Rarity.RARE]:
		if not _get_unused_in_bucket(buckets[rarity_key], used_ids).is_empty():
			var w: float = maxf(0.0, float(rarity_weights.get(rarity_key, 0.0)))
			if w > 0.0:
				available_rarities.append(rarity_key)
				total_weight += w

	if available_rarities.is_empty():
		return -1

	var roll: float = randf() * total_weight
	var cumulative: float = 0.0
	for rarity_key in available_rarities:
		cumulative += float(rarity_weights.get(rarity_key, 0.0))
		if roll <= cumulative:
			return rarity_key

	return available_rarities[available_rarities.size() - 1]


static func _get_unused_in_bucket(bucket: Array, used_ids: Dictionary) -> Array:
	var out: Array = []
	for card in bucket:
		if card is CardData and not used_ids.has(card.id):
			out.append(card)
	return out
