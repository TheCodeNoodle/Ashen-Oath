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
## Optional modular effect/modifier array (preferred for multi-effect relics).
@export var effects: Array[Dictionary] = []


func get_effects() -> Array[Dictionary]:
	if not effects.is_empty():
		return effects
	var normalized: Array[Dictionary] = []
	for key in effect_params.keys():
		var val: Variant = effect_params[key]
		match str(key):
			"oath_charges":
				normalized.append({"trigger": trigger, "type": "gain_oath_charges", "amount": int(val)})
			"block":
				normalized.append({"trigger": trigger, "type": "gain_block", "amount": int(val)})
			"energy":
				normalized.append({"trigger": trigger, "type": "gain_energy", "amount": int(val)})
			"draw":
				normalized.append({"trigger": trigger, "type": "draw", "amount": int(val)})
			"heal":
				normalized.append({"trigger": trigger, "type": "heal", "amount": int(val)})
			"gold":
				normalized.append({"trigger": trigger, "type": "gain_gold", "amount": int(val)})
	return normalized
