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
## Direct HP lost by the player when playing this card (bypasses block).
@export var hp_loss: int = 0
@export var draw_count: int = 0
@export var energy_gain: int = 0
## Extensible effect entries, e.g. {"type": "apply_status", "status": GameEnums.StatusType.VULNERABLE, "amount": 2}.
@export var custom_effects: Array[Dictionary] = []


func is_playable() -> bool:
	return cost >= 0
