class_name CardData
extends Resource
## Data-driven definition for a playable or status/curse card.
## Create .tres instances in res://data/cards/ via the Godot Inspector.

@export_group("Identity")
## Unique identifier used for saving, loading, and deck lookups.
@export var id: StringName = &""
@export var card_name: String = "Unnamed Card"
@export_multiline var description: String = ""
## Optional illustration slot; gameplay works without final artwork.
@export var artwork: Texture2D

@export_group("Classification")
@export var card_type: GameEnums.CardType = GameEnums.CardType.ATTACK
@export var rarity: GameEnums.Rarity = GameEnums.Rarity.COMMON
@export var target_type: GameEnums.TargetType = GameEnums.TargetType.SINGLE_ENEMY

@export_group("Cost & Keywords")
## Energy cost to play. Set to -1 for unplayable cards (e.g. Status/Curse).
@export_range(-1, 10) var cost: int = 1
## Oath Charges required and consumed when playing this card.
@export_range(0, 10) var oath_charge_cost: int = 0
@export var exhausts: bool = false
@export var ethereal: bool = false
@export var innate: bool = false
@export var retain: bool = false
## Oath Charges gained when this card is played.
@export_range(0, 5) var oath_charge_gain: int = 0

@export_group("Base Effects")
@export var base_damage: int = 0
@export_range(1, 10) var hit_count: int = 1
@export var base_block: int = 0
@export var base_heal: int = 0
## Direct HP lost by the player when playing this card (bypasses block).
@export var hp_loss: int = 0
@export var draw_count: int = 0
@export var energy_gain: int = 0
## Extensible effect entries, e.g. {"type": "apply_status", "status": GameEnums.StatusType.VULNERABLE, "amount": 2}.
@export var custom_effects: Array[Dictionary] = []

@export_group("Upgrade")
@export var upgraded: bool = false
@export var upgraded_name: String = ""
@export_multiline var upgraded_description: String = ""
## Set to -2 to keep base cost; >= -1 overrides cost on upgrade.
@export_range(-2, 10) var upgrade_cost: int = -2
@export var upgrade_damage_bonus: int = 0
@export var upgrade_block_bonus: int = 0
@export var upgrade_heal_bonus: int = 0
@export var upgrade_draw_bonus: int = 0
@export var upgrade_energy_bonus: int = 0
@export var upgrade_oath_gain_bonus: int = 0
@export var upgrade_oath_cost_delta: int = 0
@export var upgrade_hp_loss_delta: int = 0
## Optional per-index amount delta added to custom_effects[i]["amount"] on upgrade.
@export var upgrade_custom_effect_bonuses: Array[int] = []


func is_playable() -> bool:
	return cost >= 0


func can_upgrade() -> bool:
	return not upgraded


func create_upgraded_copy() -> CardData:
	var copy: CardData = duplicate(true) as CardData
	if copy.upgraded:
		return copy

	copy.upgraded = true
	copy.card_name = upgraded_name if not upgraded_name.is_empty() else "%s+" % card_name
	if not upgraded_description.is_empty():
		copy.description = upgraded_description

	if upgrade_cost >= -1:
		copy.cost = upgrade_cost
	copy.base_damage = maxi(0, base_damage + upgrade_damage_bonus)
	copy.base_block = maxi(0, base_block + upgrade_block_bonus)
	copy.base_heal = maxi(0, base_heal + upgrade_heal_bonus)
	copy.draw_count = maxi(0, draw_count + upgrade_draw_bonus)
	copy.energy_gain = maxi(0, energy_gain + upgrade_energy_bonus)
	copy.oath_charge_gain = maxi(0, oath_charge_gain + upgrade_oath_gain_bonus)
	copy.oath_charge_cost = maxi(0, oath_charge_cost + upgrade_oath_cost_delta)
	copy.hp_loss = maxi(0, hp_loss + upgrade_hp_loss_delta)

	var next_custom: Array[Dictionary] = []
	for i in custom_effects.size():
		var eff: Dictionary = custom_effects[i].duplicate(true)
		if i < upgrade_custom_effect_bonuses.size() and eff.has("amount"):
			eff["amount"] = int(eff["amount"]) + upgrade_custom_effect_bonuses[i]
		next_custom.append(eff)
	copy.custom_effects = next_custom
	return copy
