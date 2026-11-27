class_name EventData
extends Resource
## Data-driven definition for a random map event.
## Create .tres instances in res://data/events/ via the Godot Inspector.

@export_group("Identity")
@export var id: StringName = &""
@export var title: String = "Unnamed Event"
@export_multiline var description: String = ""

@export_group("Availability & Choices")
## Acts where this event can appear (e.g. [1, 2, 3]).
@export var acts: Array[int] = [1, 2, 3]
## Each choice dictionary:
## {"label": String, "outcome_text": String, "condition": Dictionary, "effects": Array[Dictionary]}
@export var choices: Array[Dictionary] = []


func is_valid_for_act(act: int) -> bool:
	return acts.is_empty() or acts.has(act)
