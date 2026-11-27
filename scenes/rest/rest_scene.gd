extends Control
## Rest Site node: restore 30% max HP or upgrade 1 card in the master deck.

@onready var act_label: Label = %ActLabel
@onready var hp_label: Label = %HPLabel
@onready var rest_button: Button = %RestButton
@onready var upgrade_button: Button = %UpgradeButton
@onready var upgrade_scroll: ScrollContainer = %UpgradeScroll
@onready var upgrade_list_vbox: VBoxContainer = %UpgradeListVBox
@onready var result_label: Label = %ResultLabel
@onready var continue_button: Button = %ContinueButton


func _ready() -> void:
	if not GameState.in_run:
		GameState.start_new_run()

	act_label.text = "%s — Rest Site" % GameState.get_act_title()
	_refresh_hp()

	var heal_amount: int = maxi(1, int(floor(float(GameState.max_hp) * 0.30)))
	rest_button.text = "Rest (Restore 30%% Max HP: +%d HP)" % heal_amount
	rest_button.pressed.connect(_on_rest_pressed.bind(heal_amount))
	upgrade_button.pressed.connect(_on_upgrade_pressed)
	continue_button.pressed.connect(_on_continue_pressed)

	upgrade_scroll.visible = false
	continue_button.visible = false

	var has_upgradable: bool = false
	for card in GameState.master_deck:
		if card != null and card.can_upgrade():
			has_upgradable = true
			break
	upgrade_button.disabled = not has_upgradable
	rest_button.grab_focus()


func _refresh_hp() -> void:
	hp_label.text = "HP: %d / %d" % [GameState.current_hp, GameState.max_hp]


func _on_rest_pressed(base_heal: int) -> void:
	AudioManager.play_sfx(&"oath_activate")
	var healed: int = GameState.heal(base_heal)
	_refresh_hp()
	result_label.text = "You rest by the dying embers and recover %d HP." % healed
	_finish_rest_action()


func _on_upgrade_pressed() -> void:
	upgrade_scroll.visible = true
	for child in upgrade_list_vbox.get_children():
		child.queue_free()

	for i in GameState.master_deck.size():
		var card: CardData = GameState.master_deck[i]
		if card == null or not card.can_upgrade():
			continue
		var btn := Button.new()
		btn.text = "%s (%s) -> Upgrade" % [card.card_name, card.description]
		btn.pressed.connect(_on_card_upgraded.bind(i))
		upgrade_list_vbox.add_child(btn)


func _on_card_upgraded(deck_index: int) -> void:
	if GameState.upgrade_card_in_deck(deck_index):
		AudioManager.play_sfx(&"card_upgrade")
		var upgraded_card: CardData = GameState.master_deck[deck_index]
		result_label.text = "Forged %s!" % upgraded_card.card_name
		upgrade_scroll.visible = false
		_finish_rest_action()


func _finish_rest_action() -> void:
	rest_button.disabled = true
	upgrade_button.disabled = true
	GameState.mark_current_node_resolved()
	SaveManager.save_run()
	continue_button.visible = true
	continue_button.grab_focus()


func _on_continue_pressed() -> void:
	SceneManager.change_scene(&"map")
