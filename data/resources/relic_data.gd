class_name RelicData
extends Resource
## Data-driven definition for a passive or triggered relic.
## Create .tres instances in res://data/relics/ via the Godot Inspector.

@export_group("Identity")
## Unique identifier used for saving, loading, and relic lookups.
@export var id: StringName = &""
@export var relic_name: String = "Unnamed Relic"
@export_multiline var description: String = ""
## Optional icon slot; placeholder visuals are used when null.
@export var icon: Texture2D

@export_group("Behavior")
@export var rarity: GameEnums.Rarity = GameEnums.Rarity.COMMON
@export var trigger: GameEnums.RelicTrigger = GameEnums.RelicTrigger.PASSIVE
## Key-value parameters interpreted by the trigger handler, e.g. {"block": 4} or {"oath_charges": 1}.
@export var effect_params: Dictionary = {}
