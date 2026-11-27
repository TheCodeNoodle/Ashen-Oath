class_name EnemyData
extends Resource
## Data-driven definition for an enemy, elite, or boss encounter.
## Create .tres instances in res://data/enemies/ via the Godot Inspector.

@export_group("Identity")
## Unique identifier used for encounters and save data.
@export var id: StringName = &""
@export var enemy_name: String = "Unnamed Enemy"
## Optional sprite slot; placeholder shapes are used when null.
@export var sprite: Texture2D

@export_group("Stats & Encounter")
@export_range(1, 999) var max_hp: int = 30
@export_range(1, 3) var act: int = 1
@export var is_elite: bool = false
@export var is_boss: bool = false

@export_group("AI & Intentions")
## Initial state key for predictable state-machine AI.
@export var initial_state: StringName = &""
## State machine table:
## { &"state_name": { "intent": {...}, "next_state": &"next_state_name" } }
@export var ai_states: Dictionary = {}
## Fallback sequential intent list when `ai_states` is empty.
@export var intent_pattern: Array[Dictionary] = []
## Legacy option; state-machine enemies ignore this and follow deterministic transitions.
@export var randomize_pattern: bool = false
## Optional multi-phase boss definitions:
## [{"phase_number": 2, "phase_name": "Unbound", "hp_threshold_ratio": 0.5, "entry_state": &"...", "cleanse_debuffs": true, "gain_block": 20, "gain_strength": 3}]
@export var phases: Array[Dictionary] = []


func get_triggered_phase(current_hp: int, max_hp_val: int, current_phase: int) -> Dictionary:
	if phases.is_empty() or current_hp <= 0:
		return {}
	var hp_ratio: float = float(current_hp) / maxf(1.0, float(max_hp_val))
	var best_phase: Dictionary = {}
	var best_num: int = current_phase
	for phase in phases:
		var p_num: int = int(phase.get("phase_number", 1))
		var threshold: float = float(phase.get("hp_threshold_ratio", 0.5))
		if p_num > best_num and hp_ratio <= threshold:
			best_num = p_num
			best_phase = phase
	return best_phase


func uses_state_machine() -> bool:
	return not ai_states.is_empty()


func get_initial_ai_state() -> StringName:
	if ai_states.is_empty():
		return &""
	if initial_state != &"" and ai_states.has(initial_state):
		return initial_state
	if initial_state != &"" and ai_states.has(String(initial_state)):
		return StringName(String(initial_state))
	var first_key: Variant = ai_states.keys()[0]
	return StringName(str(first_key))


func get_state_intent(state_name: StringName) -> Dictionary:
	var entry: Dictionary = _get_state_entry(state_name)
	if entry.is_empty():
		return {
			"type": GameEnums.EnemyIntentType.ATTACK,
			"damage": 5,
			"block": 0,
		}
	var intent: Variant = entry.get("intent", {})
	return intent.duplicate(true) if intent is Dictionary else {}


func get_next_ai_state(state_name: StringName, enemy_state: Dictionary = {}) -> StringName:
	var entry: Dictionary = _get_state_entry(state_name)
	if entry.is_empty():
		return state_name
	# Optional conditional transition support (e.g. heal below HP threshold)
	if entry.has("low_hp_next_state") and not enemy_state.is_empty():
		var threshold: float = float(entry.get("low_hp_ratio", 0.5))
		var cur_hp: float = float(enemy_state.get("current_hp", 1))
		var max_hp_val: float = maxf(1.0, float(enemy_state.get("max_hp", 1)))
		if (cur_hp / max_hp_val) <= threshold:
			return StringName(str(entry["low_hp_next_state"]))
	return StringName(str(entry.get("next_state", state_name)))


func get_intent_for_turn(turn_index: int) -> Dictionary:
	if intent_pattern.is_empty():
		return {
			"type": GameEnums.EnemyIntentType.ATTACK,
			"damage": 5,
			"block": 0,
		}
	if randomize_pattern:
		return intent_pattern[randi() % intent_pattern.size()].duplicate()
	var idx: int = posmod(turn_index, intent_pattern.size())
	return intent_pattern[idx].duplicate()


func _get_state_entry(state_name: StringName) -> Dictionary:
	if ai_states.has(state_name):
		return ai_states[state_name]
	var str_key := String(state_name)
	if ai_states.has(str_key):
		return ai_states[str_key]
	return {}
