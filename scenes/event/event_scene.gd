extends Control
## Random Event node: presents a dark fantasy narrative choice and resolves its outcome.

@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var choices_vbox: VBoxContainer = %ChoicesVBox
@onready var outcome_label: Label = %OutcomeLabel
@onready var continue_button: Button = %ContinueButton

var _event_id: int = 0
var _offered_oath: OathData
var _offered_relic: RelicData


func _ready() -> void:
	if not GameState.in_run:
		GameState.start_new_run()

	continue_button.pressed.connect(_on_continue_pressed)
	continue_button.visible = false
	_setup_random_event()


func _setup_random_event() -> void:
	_offered_oath = RunContentHelper.get_random_unowned_oath(GameState)
	_offered_relic = RunContentHelper.get_random_unowned_relic(GameState)

	var available_events: Array[int] = [1, 2, 4]
	if _offered_oath != null:
		available_events.append(0)
	if _offered_relic != null and GameState.current_hp > 10:
		available_events.append(3)

	_event_id = available_events[randi() % available_events.size()]
	match _event_id:
		0:
			title_label.text = "%s — Shrine of Oaths" % GameState.get_act_title()
			description_label.text = (
				"A cracked obsidian altar hums with forgotten vows. An inscription offers the Oath of %s."
				% _offered_oath.oath_name
			)
			_add_choice(
				"Swear %s (-6 HP): %s" % [_offered_oath.oath_name, _offered_oath.description],
				func() -> void:
					GameState.modify_hp(-mini(6, GameState.current_hp - 1))
					GameState.add_oath(_offered_oath)
					_resolve_event("You swore the Oath: %s." % _offered_oath.oath_name)
			)
			_add_choice(
				"Shatter the offering (+20 Gold)",
				func() -> void:
					GameState.modify_gold(20)
					_resolve_event("You pried 20 Gold from the shrine.")
			)
		1:
			title_label.text = "%s — Ashen Anvil" % GameState.get_act_title()
			description_label.text = "An abandoned smithy still glows with cold white embers."
			_add_choice(
				"Temper a random card in your deck",
				func() -> void:
					var idx := _find_random_upgradable_index()
					if idx != -1 and GameState.upgrade_card_in_deck(idx):
						_resolve_event("Tempered %s!" % GameState.master_deck[idx].card_name)
					else:
						GameState.modify_gold(15)
						_resolve_event("All cards were already tempered; you salvaged 15 Gold.")
			)
			_add_choice(
				"Salvage iron ingots (+18 Gold)",
				func() -> void:
					GameState.modify_gold(18)
					_resolve_event("Salvaged 18 Gold worth of iron.")
			)
		2:
			title_label.text = "%s — Crimson Basin" % GameState.get_act_title()
			description_label.text = "Dark, warm water fills a stone font amidst the ruins."
			_add_choice(
				"Drink deeply (Heal 16 HP)",
				func() -> void:
					var healed := GameState.heal(16)
					_resolve_event("Restored %d HP." % healed)
			)
			_add_choice(
				"Collect offerings from the basin (+25 Gold)",
				func() -> void:
					GameState.modify_gold(25)
					_resolve_event("Collected 25 Gold.")
			)
		3:
			title_label.text = "%s — Cursed Reliquary" % GameState.get_act_title()
			description_label.text = "Thorns guard a velvet case holding %s." % _offered_relic.relic_name
			_add_choice(
				"Reach through the thorns (-8 HP, gain %s)" % _offered_relic.relic_name,
				func() -> void:
					GameState.modify_hp(-mini(8, GameState.current_hp - 1))
					GameState.add_relic(_offered_relic)
					_resolve_event("Claimed %s!" % _offered_relic.relic_name)
			)
			_add_choice(
				"Walk away unharmed",
				func() -> void:
					_resolve_event("You left the reliquary untouched.")
			)
		_:
			title_label.text = "%s — Echoing Mirror" % GameState.get_act_title()
			description_label.text = "A tarnished mirror reflects your deck in shimmering ash."
			var can_pay: bool = GameState.gold >= 30 and not GameState.master_deck.is_empty()
			var dup_btn := _add_choice(
				"Offer 30 Gold (Duplicate a random card)",
				func() -> void:
					GameState.modify_gold(-30)
					var idx := randi() % GameState.master_deck.size()
					var card_name := GameState.master_deck[idx].card_name
					GameState.duplicate_card_in_deck(idx)
					_resolve_event("Duplicated %s!" % card_name)
			)
			dup_btn.disabled = not can_pay
			_add_choice(
				"Step past the mirror",
				func() -> void:
					_resolve_event("You moved on into the mist.")
			)


func _add_choice(label_text: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 44)
	btn.text = label_text
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.pressed.connect(callback)
	choices_vbox.add_child(btn)
	if choices_vbox.get_child_count() == 1:
		btn.grab_focus()
	return btn


func _find_random_upgradable_index() -> int:
	var candidates: Array[int] = []
	for i in GameState.master_deck.size():
		if GameState.master_deck[i].can_upgrade():
			candidates.append(i)
	if candidates.is_empty():
		return -1
	return candidates[randi() % candidates.size()]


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
