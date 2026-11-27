class_name OathData
extends Resource
## Data-driven definition for a run-modifying Oath.
## Create .tres instances in res://data/oaths/ via the Godot Inspector.

@export_group("Identity")
## Unique identifier used for saving, loading, and Oath lookups.
@export var id: StringName = &""
@export var oath_name: String = "Unnamed Oath"
@export_multiline var description: String = ""
## Optional icon slot; placeholder visuals are used when null.
@export var icon: Texture2D

@export_group("Modular Effects & Modifiers")
## List of effect/modifier dictionaries consumed by EffectSystem.
## Triggered effects use {"trigger": GameEnums.RelicTrigger.*, "type": "...", ...}.
## Rule modifiers use {"modifier": "...", ...}.
@export var effects: Array[Dictionary] = []


func get_effects() -> Array[Dictionary]:
	return effects
