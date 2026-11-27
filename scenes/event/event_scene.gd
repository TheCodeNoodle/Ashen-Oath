extends Control
## Random Event node: loads data-driven EventData resources for the current Act
## and executes choices via EffectSystem.

@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var choices_vbox: VBoxContainer = %ChoicesVBox
@onready var outcome_label: Label = %OutcomeLabel
@onready var continue_button: Button = %ContinueButton


func _ready() -> void:
	if not GameState.in_run:
		GameState.start_new_run()

	continue_button.pressed.connect(_on_continue_pressed)
	continue_button.visible = false
	_load_act_event()


func _load_act_event() -> void:
	var ev: EventData = RunContentHelper.get_random_event_for_act(GameState.current_act)
	if ev == null:
		title_label.text = "%s — Quiet Clearing" % GameState.get_act_title()
		description_label.text = "The mist parts briefly before closing in again."
		_resolve_event("You found 15 Gold along the path.")
		GameState.modify_gold(15)
		return

	title_label.text = "%s — %s" % [GameState.get_act_title(), ev.title]
	description_label.text = ev.description

	for choice in ev.choices:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 44)
		btn.text = str(choice.get("label", "Continue"))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.disabled = not _is_choice_available(choice.get("condition", {}))
		btn.pressed.connect(_on_choice_selected.bind(choice))
		choices_vbox.add_child(btn)
		if choices_vbox.get_child_count() == 1 and not btn.disabled:
			btn.grab_focus()


func _is_choice_available(cond: Variant) -> bool:
	if not (cond is Dictionary) or cond.is_empty():
		return true
	var c: Dictionary = cond
	if c.has("min_gold") and GameState.gold < int(c["min_gold"]):
		return false
	if c.has("min_hp") and GameState.current_hp < int(c["min_hp"]):
		return false
	if bool(c.get("requires_unowned_oath", false)) and RunContentHelper.get_random_unowned_oath(GameState) == null:
		return false
	if bool(c.get("requires_unowned_relic", false)) and RunContentHelper.get_random_unowned_relic(GameState) == null:
		return false
	if bool(c.get("requires_potion_slot", false)) and not GameState.can_add_potion():
		return false
	if bool(c.get("requires_upgradable_card", false)):
		var has_upg: bool = false
		for card in GameState.master_deck:
			if card != null and card.can_upgrade():
				has_upg = true
				break
		if not has_upg:
			return false
	return true


func _on_choice_selected(choice: Dictionary) -> void:
	AudioManager.play_sfx(&"ui_click")
	var effects: Array = choice.get("effects", [])
	EffectSystem.execute_effects(effects, {"game_state": GameState})
	_resolve_event(str(choice.get("outcome_text", "Done.")))


func _resolve_event(text: String) -> void:
	for child in choices_vbox.get_children():
		if child is Button:
			(child as Button).disabled = true
	outcome_label.text = text
	GameState.mark_current_node_resolved()
	SaveManager.save_run()
	continue_button.visible = true
	continue_button.grab_focus()


func _on_continue_pressed() -> void:
	SceneManager.change_scene(&"map")
