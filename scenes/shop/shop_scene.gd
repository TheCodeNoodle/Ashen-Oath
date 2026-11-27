extends Control
## Merchant Shop node: buy cards, buy relics, and pay gold to remove cards from the deck.

@onready var header_label: Label = %HeaderLabel
@onready var gold_label: Label = %GoldLabel
@onready var cards_hbox: HBoxContainer = %CardsHBox
@onready var relics_hbox: HBoxContainer = %RelicsHBox
@onready var potions_hbox: HBoxContainer = %PotionsHBox
@onready var remove_button: Button = %RemoveButton
@onready var remove_scroll: ScrollContainer = %RemoveScroll
@onready var remove_list_vbox: VBoxContainer = %RemoveListVBox
@onready var feedback_label: Label = %FeedbackLabel
@onready var leave_button: Button = %LeaveButton

var _card_stock: Array[Dictionary] = []
var _relic_stock: Array[Dictionary] = []
var _potion_stock: Array[Dictionary] = []
var _removal_used: bool = false


func _ready() -> void:
	if not GameState.in_run:
		GameState.start_new_run()

	header_label.text = "%s — Merchant" % GameState.get_act_title()
	remove_button.pressed.connect(_on_open_removal_pressed)
	leave_button.pressed.connect(_on_leave_pressed)
	remove_scroll.visible = false

	_generate_inventory()
	_refresh_shop_ui()
	leave_button.grab_focus()


func _generate_inventory() -> void:
	var card_choices: Array[CardData] = CardRewardGenerator.generate_card_choices(4)
	_card_stock.clear()
	for card in card_choices:
		_card_stock.append({
			"card": card,
			"price": RunContentHelper.get_card_shop_price(card),
			"sold": false,
		})

	_relic_stock.clear()
	var picked_ids: Array[StringName] = []
	for _i in 2:
		var relic: RelicData = RunContentHelper.get_random_unowned_relic(GameState, picked_ids)
		if relic != null:
			picked_ids.append(relic.id)
			_relic_stock.append({
				"relic": relic,
				"price": RunContentHelper.get_relic_shop_price(relic),
				"sold": false,
			})

	_potion_stock.clear()
	var picked_potions: Array[StringName] = []
	for _i in 2:
		var potion: PotionData = RunContentHelper.get_random_potion(picked_potions)
		if potion != null:
			picked_potions.append(potion.id)
			_potion_stock.append({
				"potion": potion,
				"price": RunContentHelper.get_potion_shop_price(potion),
				"sold": false,
			})


func _refresh_shop_ui() -> void:
	gold_label.text = "Available Gold: %d" % GameState.gold

	for child in cards_hbox.get_children():
		child.queue_free()
	for i in _card_stock.size():
		var item: Dictionary = _card_stock[i]
		var card: CardData = item["card"] as CardData
		var price: int = int(item["price"])
		var sold: bool = bool(item["sold"])

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(175, 165)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = (
			"SOLD" if sold
			else "[%d E] %s\n%s\n\nPrice: %dg" % [card.cost, card.card_name, card.description, price]
		)
		btn.tooltip_text = "" if sold else TooltipHelper.build_card_tooltip(card)
		btn.disabled = sold or GameState.gold < price
		btn.pressed.connect(_buy_card.bind(i))
		cards_hbox.add_child(btn)

	for child in relics_hbox.get_children():
		child.queue_free()
	for i in _relic_stock.size():
		var item: Dictionary = _relic_stock[i]
		var relic: RelicData = item["relic"] as RelicData
		var price: int = int(item["price"])
		var sold: bool = bool(item["sold"])

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(240, 115)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = (
			"SOLD" if sold
			else "%s\n%s\nPrice: %dg" % [relic.relic_name, relic.description, price]
		)
		btn.tooltip_text = "" if sold else TooltipHelper.build_relic_tooltip(relic)
		btn.disabled = sold or GameState.gold < price
		btn.pressed.connect(_buy_relic.bind(i))
		relics_hbox.add_child(btn)

	for child in potions_hbox.get_children():
		child.queue_free()
	for i in _potion_stock.size():
		var item: Dictionary = _potion_stock[i]
		var potion: PotionData = item["potion"] as PotionData
		var price: int = int(item["price"])
		var sold: bool = bool(item["sold"])

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 96)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = (
			"SOLD" if sold
			else "%s\n%s\nPrice: %dg" % [potion.potion_name, potion.description, price]
		)
		btn.disabled = sold or GameState.gold < price or not GameState.can_add_potion()
		btn.pressed.connect(_buy_potion.bind(i))
		potions_hbox.add_child(btn)

	var removal_cost: int = GameState.get_card_removal_cost()
	if _removal_used:
		remove_button.text = "Card Removal (Used)"
		remove_button.disabled = true
	else:
		remove_button.text = "Remove a Card (%dg)" % removal_cost
		remove_button.disabled = GameState.gold < removal_cost or GameState.master_deck.is_empty()


func _buy_card(index: int) -> void:
	var item: Dictionary = _card_stock[index]
	var price: int = int(item["price"])
	if bool(item["sold"]) or GameState.gold < price:
		return
	var card: CardData = item["card"] as CardData
	GameState.modify_gold(-price)
	GameState.add_card_to_deck(card)
	AudioManager.play_sfx(&"gold_collect")
	item["sold"] = true
	feedback_label.text = "Purchased %s for %dg." % [card.card_name, price]
	_refresh_shop_ui()


func _buy_relic(index: int) -> void:
	var item: Dictionary = _relic_stock[index]
	var price: int = int(item["price"])
	if bool(item["sold"]) or GameState.gold < price:
		return
	var relic: RelicData = item["relic"] as RelicData
	GameState.modify_gold(-price)
	GameState.add_relic(relic)
	AudioManager.play_sfx(&"gold_collect")
	AudioManager.play_sfx(&"relic_activate")
	item["sold"] = true
	feedback_label.text = "Purchased %s for %dg." % [relic.relic_name, price]
	_refresh_shop_ui()


func _buy_potion(index: int) -> void:
	var item: Dictionary = _potion_stock[index]
	var price: int = int(item["price"])
	if bool(item["sold"]) or GameState.gold < price or not GameState.can_add_potion():
		return
	var potion: PotionData = item["potion"] as PotionData
	GameState.modify_gold(-price)
	GameState.add_potion(potion)
	AudioManager.play_sfx(&"gold_collect")
	item["sold"] = true
	feedback_label.text = "Purchased %s for %dg." % [potion.potion_name, price]
	_refresh_shop_ui()


func _on_open_removal_pressed() -> void:
	remove_scroll.visible = not remove_scroll.visible
	if not remove_scroll.visible:
		return
	for child in remove_list_vbox.get_children():
		child.queue_free()

	var removal_cost: int = GameState.get_card_removal_cost()
	for i in GameState.master_deck.size():
		var card: CardData = GameState.master_deck[i]
		var btn := Button.new()
		btn.text = "Remove %s (%dg)" % [card.card_name, removal_cost]
		btn.pressed.connect(_remove_card_at.bind(i))
		remove_list_vbox.add_child(btn)


func _remove_card_at(deck_index: int) -> void:
	var card_name: String = GameState.master_deck[deck_index].card_name
	if GameState.purchase_card_removal(deck_index):
		_removal_used = true
		remove_scroll.visible = false
		feedback_label.text = "Removed %s from your deck." % card_name
		_refresh_shop_ui()


func _on_leave_pressed() -> void:
	GameState.mark_current_node_resolved()
	SaveManager.save_run()
	SceneManager.change_scene(&"map")
