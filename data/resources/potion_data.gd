class_name PotionData
extends Resource
## Data-driven definition for a consumable combat or utility potion.
## Create .tres instances in res://data/potions/ via the Godot Inspector.

@export_group("Identity")
@export var id: StringName = &""
@export var potion_name: String = "Unnamed Potion"
@export_multiline var description: String = ""
@export var icon: Texture2D

@export_group("Behavior")
@export var rarity: GameEnums.Rarity = GameEnums.Rarity.COMMON
@export var target_type: GameEnums.TargetType = GameEnums.TargetType.SELF
@export var usable_outside_combat: bool = false
@export var effects: Array[Dictionary] = []


func get_effects() -> Array[Dictionary]:
	return effects
