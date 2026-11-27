extends Control
## Temporary functional Combat UI using placeholder shapes and labels.
## Connects to CombatManager signals and forwards mouse/keyboard actions.

const ENEMY_HOLLOW_SOLDIER_PATH := "res://data/enemies/hollow_soldier.tres"
const ENEMY_GRAVE_ARCHER_PATH := "res://data/enemies/grave_archer.tres"
const ENEMY_OATHBOUND_KNIGHT_PATH := "res://data/enemies/oathbound_knight.tres"
const ENEMY_ASHEN_PRIEST_PATH := "res://data/enemies/ashen_priest.tres"

const OATH_PATHS: Array[String] = [
	"res://data/oaths/bloodbound.tres",
	"res://data/oaths/the_silent.tres",
	"res://data/oaths/the_unbroken.tres",
	"res://data/oaths/the_collector.tres",
]

@onready var combat_manager: CombatManager = $CombatManager

@onready var hp_label: Label = %HPLabel
@onready var block_label: Label = %BlockLabel
@onready var energy_label: Label = %EnergyLabel
@onready var oath_label: Label = %OathLabel
@onready var gold_label: Label = %GoldLabel
@onready var relics_label: Label = %RelicsLabel
@onready var turn_label: Label = %TurnLabel
@onready var player_status_label: Label = %PlayerStatusLabel
@onready var deck_button: Button = %DeckButton
@onready var oaths_button: Button = %OathsButton
@onready var menu_button: Button = %MenuButton
@onready var potions_hbox: HBoxContainer = %PotionsHBox
@onready var speed_button: Button = %SpeedButton
@onready var powers_label: Label = %PowersLabel

@onready var player_hp_bar: ProgressBar = %PlayerHPBar
@onready var player_arena_label: Label = %PlayerArenaLabel
@onready var enemies_container: HBoxContainer = %EnemiesContainer

@onready var hint_label: Label = %HintLabel
@onready var draw_pile_label: Label = %DrawPileLabel
@onready var hand_container: HBoxContainer = %HandContainer
@onready var discard_pile_label: Label = %DiscardPileLabel
@onready var exhaust_pile_label: Label = %ExhaustPileLabel
@onready var end_turn_button: Button = %EndTurnButton

@onready var outcome_overlay: CenterContainer = %OutcomeOverlay
@onready var outcome_title_label: Label = %OutcomeTitleLabel
@onready var outcome_details_label: Label = %OutcomeDetailsLabel
@onready var reward_section: VBoxContainer = %RewardSection
@onready var reward_cards_hbox: HBoxContainer = %RewardCardsHBox
@onready var skip_reward_button: Button = %SkipRewardButton
@onready var next_encounter_button: Button = %NextEncounterButton
@onready var return_menu_button: Button = %ReturnMenuButton

@onready var deck_modal_overlay: CenterContainer = %DeckModalOverlay
@onready var deck_title_label: Label = %DeckTitleLabel
@onready var deck_list_vbox: VBoxContainer = %DeckListVBox
@onready var close_deck_button: Button = %CloseDeckButton

@onready var oaths_modal_overlay: CenterContainer = %OathsModalOverlay
@onready var oaths_title_label: Label = %OathsTitleLabel
@onready var oaths_list_vbox: VBoxContainer = %OathsListVBox
@onready var close_oaths_button: Button = %CloseOathsButton

var _selected_hand_index: int = -1
var _selected_potion_index: int = -1
var _enemy_widgets: Array[Dictionary] = []
var _encounter_number: int = 0
var _current_reward_choices: Array[CardData] = []


func _ready() -> void:
	_connect_signals()
	outcome_overlay.visible = false
	deck_modal_overlay.visible = false
	oaths_modal_overlay.visible = false

	if not GameState.in_run:
		GameState.start_new_run(&"default_oath")

	_start_next_encounter()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if deck_modal_overlay.visible:
			deck_modal_overlay.visible = false
			get_viewport().set_input_as_handled()
		elif oaths_modal_overlay.visible:
			oaths_modal_overlay.visible = false
			get_viewport().set_input_as_handled()
		elif _selected_hand_index != -1 or _selected_potion_index != -1:
			_clear_card_selection()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if _selected_hand_index != -1 or _selected_potion_index != -1:
			_clear_card_selection()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if deck_modal_overlay.visible or oaths_modal_overlay.visible or outcome_overlay.visible:
			return
		match event.keycode:
			KEY_E:
				if combat_manager.state == GameEnums.CombatState.PLAYER_TURN:
					_on_end_turn_pressed()
					get_viewport().set_input_as_handled()
			KEY_D:
				_open_deck_modal()
				get_viewport().set_input_as_handled()
			KEY_O:
				_open_oaths_modal()
				get_viewport().set_input_as_handled()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
				if combat_manager.state == GameEnums.CombatState.PLAYER_TURN:
					var idx: int = 9 if event.keycode == KEY_0 else (event.keycode - KEY_1)
					if idx < combat_manager.hand.size():
						_on_hand_card_pressed(idx)
						get_viewport().set_input_as_handled()


func _connect_signals() -> void:
	menu_button.pressed.connect(func() -> void: PauseManager.pause_game())
	speed_button.pressed.connect(_on_speed_button_pressed)
	SettingsManager.settings_changed.connect(_refresh_speed_button)
	deck_button.pressed.connect(_open_deck_modal)
	oaths_button.pressed.connect(_open_oaths_modal)
	close_deck_button.pressed.connect(func() -> void: deck_modal_overlay.visible = false)
	close_oaths_button.pressed.connect(func() -> void: oaths_modal_overlay.visible = false)
	skip_reward_button.pressed.connect(_on_skip_reward_pressed)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	next_encounter_button.pressed.connect(_on_continue_after_combat_pressed)
	return_menu_button.pressed.connect(_on_return_menu_pressed)

	GameState.hp_changed.connect(_on_player_hp_changed)
	GameState.gold_changed.connect(_on_gold_changed)
	GameState.oath_charges_changed.connect(_on_oath_charges_changed)
	GameState.deck_updated.connect(_on_deck_updated)
	GameState.oaths_updated.connect(_on_oaths_updated)
	GameState.potions_updated.connect(_refresh_potions_ui)

	combat_manager.state_changed.connect(_on_combat_state_changed)
	combat_manager.combat_started.connect(_on_combat_started)
	combat_manager.turn_started.connect(_on_turn_started)
	combat_manager.energy_changed.connect(_on_energy_changed)
	combat_manager.player_block_changed.connect(_on_player_block_changed)
	combat_manager.player_statuses_changed.connect(_on_player_statuses_changed)
	combat_manager.piles_updated.connect(_on_piles_updated)
	combat_manager.enemy_updated.connect(_on_enemy_updated)
	combat_manager.enemy_phase_changed.connect(_on_enemy_phase_changed)
	combat_manager.powers_changed.connect(_on_powers_changed)
	combat_manager.combat_ended.connect(_on_combat_ended)


func _start_next_encounter() -> void:
	_encounter_number += 1
	_selected_hand_index = -1
	outcome_overlay.visible = false

	var enemies: Array[EnemyData]
	if not GameState.map_state.is_empty():
		enemies = RunContentHelper.get_encounter_enemies(
			GameState.current_act,
			GameState.current_node_type,
			GameState.current_floor
		)
	else:
		enemies = _build_encounter_enemies(_encounter_number)

	combat_manager.start_combat(enemies)
	_refresh_top_hud()


func _build_encounter_enemies(encounter_idx: int) -> Array[EnemyData]:
	var result: Array[EnemyData] = []
	var soldier: EnemyData = load(ENEMY_HOLLOW_SOLDIER_PATH) as EnemyData
	var archer: EnemyData = load(ENEMY_GRAVE_ARCHER_PATH) as EnemyData
	var knight: EnemyData = load(ENEMY_OATHBOUND_KNIGHT_PATH) as EnemyData
	var priest: EnemyData = load(ENEMY_ASHEN_PRIEST_PATH) as EnemyData

	match posmod(encounter_idx - 1, 3):
		0:
			if soldier != null:
				result.append(soldier)
			if archer != null:
				result.append(archer)
		1:
			if knight != null:
				result.append(knight)
		2:
			if priest != null:
				result.append(priest)
			if soldier != null:
				result.append(soldier)
	return result


func _refresh_top_hud() -> void:
	_on_player_hp_changed(GameState.current_hp, GameState.max_hp)
	_on_gold_changed(GameState.gold)
	_on_oath_charges_changed(GameState.oath_charges, GameState.max_oath_charges)
	_on_player_block_changed(combat_manager.player_block)
	_on_energy_changed(combat_manager.current_energy, combat_manager.max_energy)
	_on_player_statuses_changed(combat_manager.player_statuses)
	_on_deck_updated()
	_on_oaths_updated()
	_refresh_relics_label()
	_refresh_potions_ui()
	_refresh_speed_button()
	_on_powers_changed(combat_manager.active_powers)


func _refresh_speed_button() -> void:
	speed_button.text = "Speed: %.1fx" % SettingsManager.combat_speed


func _on_speed_button_pressed() -> void:
	SettingsManager.cycle_combat_speed()
	_refresh_speed_button()


func _on_powers_changed(powers: Array[Dictionary]) -> void:
	if powers.is_empty():
		powers_label.text = "Active Powers: None"
		return
	var names: Array[String] = []
	for p in powers:
		names.append(str(p.get("name", "Power")))
	powers_label.text = "Active Powers: %s" % ", ".join(names)


func _on_enemy_phase_changed(_enemy_index: int, phase_num: int, phase_name: String) -> void:
	hint_label.text = "Boss entered Phase %d: %s!" % [phase_num, phase_name]


func _refresh_potions_ui() -> void:
	for child in potions_hbox.get_children():
		child.queue_free()

	if GameState.potions.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "(Empty)"
		potions_hbox.add_child(empty_lbl)
		return

	for i in GameState.potions.size():
		var p: PotionData = GameState.potions[i]
		var btn := Button.new()
		btn.text = "%s%s" % ["* " if i == _selected_potion_index else "", p.potion_name]
		btn.tooltip_text = p.description
		btn.disabled = combat_manager.state != GameEnums.CombatState.PLAYER_TURN
		btn.pressed.connect(_on_potion_pressed.bind(i))
		potions_hbox.add_child(btn)


func _on_potion_pressed(potion_index: int) -> void:
	if combat_manager.state != GameEnums.CombatState.PLAYER_TURN:
		return
	if potion_index < 0 or potion_index >= GameState.potions.size():
		return
	var p: PotionData = GameState.potions[potion_index]
	if p.target_type == GameEnums.TargetType.SINGLE_ENEMY:
		_selected_hand_index = -1
		_selected_potion_index = -1 if _selected_potion_index == potion_index else potion_index
		hint_label.text = (
			"Selected Potion: %s — Click a living enemy." % p.potion_name
			if _selected_potion_index != -1
			else "Potion cancelled."
		)
		_refresh_potions_ui()
		_rebuild_hand_ui()
	else:
		_selected_potion_index = -1
		if combat_manager.use_potion(potion_index, -1):
			hint_label.text = "Used %s!" % p.potion_name
			_refresh_potions_ui()


func _on_gold_changed(new_gold: int) -> void:
	gold_label.text = "Gold: %d" % new_gold
	if deck_modal_overlay.visible:
		_populate_deck_modal()


func _on_deck_updated() -> void:
	deck_button.text = "Deck (%d)" % GameState.master_deck.size()
	if deck_modal_overlay.visible:
		_populate_deck_modal()


func _on_oaths_updated() -> void:
	oaths_button.text = "Oaths (%d/%d)" % [GameState.active_oaths.size(), GameState.MAX_OATHS]
	if oaths_modal_overlay.visible:
		_populate_oaths_modal()


func _refresh_relics_label() -> void:
	relics_label.mouse_filter = Control.MOUSE_FILTER_PASS
	if GameState.relics.is_empty():
		relics_label.text = "Relics: None"
		relics_label.tooltip_text = "No Relics equipped."
		return
	var names: Array[String] = []
	var tips: Array[String] = []
	for relic in GameState.relics:
		if relic != null:
			names.append(relic.relic_name)
			tips.append(TooltipHelper.build_relic_tooltip(relic))
	relics_label.text = "Relics: %s" % ", ".join(names)
	relics_label.tooltip_text = "\n\n".join(tips)


func _on_player_hp_changed(current_hp: int, max_hp: int) -> void:
	hp_label.text = "HP: %d / %d" % [current_hp, max_hp]
	player_hp_bar.max_value = max_hp
	player_hp_bar.value = current_hp
	_update_player_arena_label()


func _on_player_block_changed(new_block: int) -> void:
	block_label.text = "Block: %d" % new_block
	_update_player_arena_label()


func _update_player_arena_label() -> void:
	player_arena_label.text = "Player\nHP: %d/%d | Block: %d" % [
		GameState.current_hp,
		GameState.max_hp,
		combat_manager.player_block,
	]


func _on_energy_changed(current_energy: int, max_energy: int) -> void:
	energy_label.text = "Energy: %d / %d" % [current_energy, max_energy]
	_rebuild_hand_ui()


func _on_oath_charges_changed(current_charges: int, max_charges: int) -> void:
	oath_label.text = "Oath Charges: %d / %d" % [current_charges, max_charges]
	_rebuild_hand_ui()


func _on_player_statuses_changed(statuses: Dictionary) -> void:
	var txt: String = CombatManager.format_statuses_text(statuses)
	player_status_label.text = "Statuses: None" if txt.is_empty() else "Statuses: %s" % txt
	_refresh_all_enemy_target_buttons()


func _on_combat_state_changed(new_state: GameEnums.CombatState) -> void:
	var is_player_turn: bool = (new_state == GameEnums.CombatState.PLAYER_TURN)
	end_turn_button.disabled = not is_player_turn
	_update_turn_label()


func _on_turn_started(_turn_number: int) -> void:
	_selected_hand_index = -1
	hint_label.text = "Encounter %d — Click a card to play it." % _encounter_number
	_update_turn_label()
	_rebuild_hand_ui()


func _update_turn_label() -> void:
	var state_text: String = "Player Turn"
	match combat_manager.state:
		GameEnums.CombatState.ENEMY_TURN:
			state_text = "Enemy Turn"
		GameEnums.CombatState.VICTORY:
			state_text = "Victory"
		GameEnums.CombatState.DEFEAT:
			state_text = "Defeat"
	turn_label.text = "Turn %d | %s" % [combat_manager.turn_number, state_text]


func _on_combat_started(enemies: Array[Dictionary]) -> void:
	_rebuild_enemies_ui(enemies)


func _on_piles_updated(draw_count: int, _hand: Array[CardData], discard_count: int, exhaust_count: int) -> void:
	draw_pile_label.text = "Draw\n%d" % draw_count
	discard_pile_label.text = "Discard\n%d" % discard_count
	exhaust_pile_label.text = "Exhaust\n%d" % exhaust_count
	_rebuild_hand_ui()


func _on_enemy_updated(enemy_index: int, enemy_state: Dictionary) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_widgets.size():
		return
	_update_enemy_widget(enemy_index, enemy_state)


func _on_combat_ended(victory: bool) -> void:
	_selected_hand_index = -1
	_rebuild_hand_ui()
	end_turn_button.disabled = true

	outcome_overlay.visible = true
	if victory:
		SteamManager.unlock_achievement("ACH_FIRST_BLOOD")
		var is_map_run: bool = not GameState.map_state.is_empty()
		var node_type: int = GameState.current_node_type if is_map_run else GameEnums.MapNodeType.NORMAL_COMBAT
		var gold_gain: int = RunContentHelper.get_combat_gold_reward(node_type)
		GameState.modify_gold(gold_gain)

		var bonus_relic: RelicData = null
		if node_type == GameEnums.MapNodeType.ELITE_COMBAT or (node_type == GameEnums.MapNodeType.BOSS and GameState.current_act < GameState.MAX_ACTS):
			bonus_relic = RunContentHelper.get_random_unowned_relic(GameState)
			if bonus_relic != null:
				GameState.add_relic(bonus_relic)

		var reward_summary := "Gained %d Gold." % gold_gain
		if bonus_relic != null:
			reward_summary += "\nRelic Reward: %s (%s)" % [bonus_relic.relic_name, bonus_relic.description]

		var potion_chance: float = 0.75 if node_type == GameEnums.MapNodeType.ELITE_COMBAT else 0.40
		if GameState.can_add_potion() and node_type != GameEnums.MapNodeType.BOSS and randf() < potion_chance:
			var drop_potion: PotionData = RunContentHelper.get_random_potion()
			if drop_potion != null and GameState.add_potion(drop_potion):
				reward_summary += "\nPotion Drop: %s (%s)" % [drop_potion.potion_name, drop_potion.description]

		if is_map_run and node_type == GameEnums.MapNodeType.BOSS and GameState.current_act >= GameState.MAX_ACTS:
			# Defeated Act III Final Boss!
			GameState.end_run(true)
			SaveManager.delete_saved_run()
			reward_section.visible = false
			outcome_title_label.text = "RUN VICTORY!"
			outcome_details_label.text = (
				"You conquered %s and defeated The Hollow King!\nFinal HP: %d / %d | Gold: %d | Deck: %d cards"
				% [GameState.get_act_title(3), GameState.current_hp, GameState.max_hp, GameState.gold, GameState.master_deck.size()]
			)
			next_encounter_button.visible = false
			return_menu_button.grab_focus()
			return

		if is_map_run:
			if node_type == GameEnums.MapNodeType.BOSS:
				GameState.advance_act()
				next_encounter_button.text = "Proceed to %s" % GameState.get_act_title()
			else:
				GameState.mark_current_node_resolved()
				next_encounter_button.text = "Return to Map"
		else:
			next_encounter_button.text = "Next Test Encounter"

		outcome_title_label.text = "VICTORY"
		outcome_details_label.text = (
			"Encounter cleared! Remaining HP: %d / %d | Total Gold: %d\n%s"
			% [GameState.current_hp, GameState.max_hp, GameState.gold, reward_summary]
		)
		_show_card_rewards(RunContentHelper.get_combat_reward_weights(node_type))
		SaveManager.save_run()
	else:
		SaveManager.delete_saved_run()
		reward_section.visible = false
		outcome_title_label.text = "DEFEAT"
		outcome_details_label.text = "You fell in combat."
		next_encounter_button.visible = false
		return_menu_button.grab_focus()


func _show_card_rewards(rarity_weights: Dictionary = CardRewardGenerator.DEFAULT_RARITY_WEIGHTS) -> void:
	for child in reward_cards_hbox.get_children():
		child.queue_free()

	_current_reward_choices = CardRewardGenerator.generate_card_choices(3, [], rarity_weights)
	reward_section.visible = true
	next_encounter_button.visible = false

	for i in _current_reward_choices.size():
		var card: CardData = _current_reward_choices[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(185, 170)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = "[%s]\n[%d E] %s\n\n%s" % [
			_rarity_name(card.rarity),
			card.cost,
			card.card_name,
			card.description,
		]
		btn.tooltip_text = TooltipHelper.build_card_tooltip(card)
		btn.pressed.connect(_on_reward_card_picked.bind(i))
		reward_cards_hbox.add_child(btn)


func _on_reward_card_picked(choice_index: int) -> void:
	if choice_index >= 0 and choice_index < _current_reward_choices.size():
		GameState.add_card_to_deck(_current_reward_choices[choice_index])
		SaveManager.save_run()
	_finish_reward_step()


func _on_skip_reward_pressed() -> void:
	_finish_reward_step()


func _finish_reward_step() -> void:
	reward_section.visible = false
	next_encounter_button.visible = true
	next_encounter_button.grab_focus()


func _on_continue_after_combat_pressed() -> void:
	if not GameState.map_state.is_empty() or GameState.current_act > 1:
		SceneManager.change_scene(&"map")
	else:
		_start_next_encounter()


func _open_deck_modal() -> void:
	oaths_modal_overlay.visible = false
	deck_modal_overlay.visible = true
	_populate_deck_modal()


func _populate_deck_modal() -> void:
	for child in deck_list_vbox.get_children():
		child.queue_free()

	var remove_cost: int = GameState.get_card_removal_cost()
	deck_title_label.text = "Master Deck (%d cards) — Removal Cost: %dg" % [GameState.master_deck.size(), remove_cost]

	for i in GameState.master_deck.size():
		var card: CardData = GameState.master_deck[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.text = "[%d E | %s] %s — %s" % [
			card.cost,
			_rarity_name(card.rarity),
			card.card_name,
			card.description,
		]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)

		var upgrade_btn := Button.new()
		upgrade_btn.text = "Upgrade" if card.can_upgrade() else "Upgraded"
		upgrade_btn.disabled = not card.can_upgrade()
		upgrade_btn.pressed.connect(func() -> void:
			GameState.upgrade_card_in_deck(i)
		)
		row.add_child(upgrade_btn)

		var dup_btn := Button.new()
		dup_btn.text = "Duplicate"
		dup_btn.pressed.connect(func() -> void:
			GameState.duplicate_card_in_deck(i)
		)
		row.add_child(dup_btn)

		var remove_btn := Button.new()
		remove_btn.text = "Remove (%dg)" % remove_cost
		remove_btn.disabled = GameState.gold < remove_cost
		remove_btn.pressed.connect(func() -> void:
			GameState.purchase_card_removal(i)
		)
		row.add_child(remove_btn)

		deck_list_vbox.add_child(row)


func _open_oaths_modal() -> void:
	deck_modal_overlay.visible = false
	oaths_modal_overlay.visible = true
	_populate_oaths_modal()


func _populate_oaths_modal() -> void:
	for child in oaths_list_vbox.get_children():
		child.queue_free()

	oaths_title_label.text = "Oaths (%d / %d Active)" % [GameState.active_oaths.size(), GameState.MAX_OATHS]
	for path in OATH_PATHS:
		if not ResourceLoader.exists(path):
			continue
		var oath: OathData = load(path) as OathData
		if oath == null:
			continue

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.text = "%s — %s" % [oath.oath_name, oath.description]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)

		var is_active: bool = GameState.has_oath(oath.id)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(120, 0)
		if is_active:
			btn.text = "Remove"
			btn.pressed.connect(func() -> void:
				GameState.remove_oath(oath.id)
			)
		else:
			btn.text = "Bind Oath"
			btn.disabled = not GameState.can_add_oath(oath)
			btn.pressed.connect(func() -> void:
				GameState.add_oath(oath)
			)
		row.add_child(btn)
		oaths_list_vbox.add_child(row)


static func _rarity_name(rarity: GameEnums.Rarity) -> String:
	match rarity:
		GameEnums.Rarity.STARTER:
			return "Starter"
		GameEnums.Rarity.COMMON:
			return "Common"
		GameEnums.Rarity.UNCOMMON:
			return "Uncommon"
		GameEnums.Rarity.RARE:
			return "Rare"
		_:
			return "Special"


func _rebuild_enemies_ui(enemies: Array[Dictionary]) -> void:
	for child in enemies_container.get_children():
		child.queue_free()
	_enemy_widgets.clear()

	for i in enemies.size():
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(220, 300)
		panel.gui_input.connect(_on_enemy_panel_gui_input.bind(i))

		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 12)
		margin.add_theme_constant_override("margin_top", 12)
		margin.add_theme_constant_override("margin_right", 12)
		margin.add_theme_constant_override("margin_bottom", 12)
		panel.add_child(margin)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 8)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		margin.add_child(vbox)

		var intent_lbl := Label.new()
		intent_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		intent_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.38, 1.0))
		intent_lbl.add_theme_font_size_override("font_size", 16)
		vbox.add_child(intent_lbl)

		var sprite_rect := ColorRect.new()
		sprite_rect.custom_minimum_size = Vector2(140, 120)
		sprite_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sprite_rect.color = Color(0.55, 0.2, 0.24, 1.0)
		sprite_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(sprite_rect)

		var name_lbl := Label.new()
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 18)
		vbox.add_child(name_lbl)

		var hp_bar := ProgressBar.new()
		hp_bar.custom_minimum_size = Vector2(0, 18)
		hp_bar.show_percentage = false
		vbox.add_child(hp_bar)

		var hp_lbl := Label.new()
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(hp_lbl)

		var status_lbl := Label.new()
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_lbl.add_theme_font_size_override("font_size", 13)
		status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(status_lbl)

		var target_btn := Button.new()
		target_btn.text = "Target Enemy"
		target_btn.pressed.connect(_on_enemy_targeted.bind(i))
		vbox.add_child(target_btn)

		enemies_container.add_child(panel)
		_enemy_widgets.append({
			"panel": panel,
			"intent": intent_lbl,
			"sprite": sprite_rect,
			"name": name_lbl,
			"hp_bar": hp_bar,
			"hp_label": hp_lbl,
			"status": status_lbl,
			"target_button": target_btn,
		})
		_update_enemy_widget(i, enemies[i])


func _update_enemy_widget(enemy_index: int, enemy_state: Dictionary) -> void:
	var w: Dictionary = _enemy_widgets[enemy_index]
	var data: EnemyData = enemy_state["data"] as EnemyData
	var cur_hp: int = int(enemy_state["current_hp"])
	var max_hp: int = int(enemy_state["max_hp"])
	var blk: int = int(enemy_state["block"])
	var is_alive: bool = cur_hp > 0

	var name_lbl: Label = w["name"]
	var phase_num: int = int(enemy_state.get("phase", 1))
	var phase_suffix: String = " [Phase %d]" % phase_num if phase_num > 1 else ""
	name_lbl.text = "%s%s" % [data.enemy_name, phase_suffix] if is_alive else "%s (Dead)" % data.enemy_name

	var hp_bar: ProgressBar = w["hp_bar"]
	hp_bar.max_value = max_hp
	hp_bar.value = cur_hp

	var hp_lbl: Label = w["hp_label"]
	hp_lbl.text = "HP: %d / %d%s" % [cur_hp, max_hp, " | Block: %d" % blk if blk > 0 else ""]

	var intent_lbl: Label = w["intent"]
	var formatted_intent: String = CombatManager.format_intent_text(
		enemy_state.get("current_intent", {}),
		enemy_state.get("statuses", {}),
		combat_manager.player_statuses
	)
	intent_lbl.text = "Intent: %s" % formatted_intent if is_alive else "Defeated"

	var status_lbl: Label = w["status"]
	var st_txt: String = CombatManager.format_statuses_text(enemy_state.get("statuses", {}))
	status_lbl.text = st_txt if not st_txt.is_empty() else " "

	var sprite_rect: ColorRect = w["sprite"]
	sprite_rect.color = Color(0.55, 0.2, 0.24, 1.0) if is_alive else Color(0.22, 0.22, 0.24, 0.6)

	var target_btn: Button = w["target_button"]
	target_btn.disabled = not is_alive
	var targeting_single: bool = _is_selecting_single_enemy_target()
	target_btn.visible = is_alive and targeting_single


func _refresh_all_enemy_target_buttons() -> void:
	for i in _enemy_widgets.size():
		if i < combat_manager.active_enemies.size():
			_update_enemy_widget(i, combat_manager.active_enemies[i])


func _rebuild_hand_ui() -> void:
	for child in hand_container.get_children():
		child.queue_free()

	for i in combat_manager.hand.size():
		var card: CardData = combat_manager.hand[i]
		var affordable: bool = combat_manager.can_afford_card(i)
		var selected: bool = (i == _selected_hand_index)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(150, 175)
		btn.clip_text = false

		var cost_text: String = "[%d E]" % card.cost if card.cost >= 0 else "[X]"
		if card.oath_charge_cost > 0:
			cost_text += " [%d Oath]" % card.oath_charge_cost
		var keywords: Array[String] = []
		if card.retain:
			keywords.append("Retain")
		if card.exhausts:
			keywords.append("Exhaust")
		if card.ethereal:
			keywords.append("Ethereal")
		var kw_line: String = "\n[%s]" % ", ".join(keywords) if not keywords.is_empty() else ""
		var selected_prefix: String = "> SELECTED <\n" if selected else ""

		btn.text = "%s%s\n%s\n\n%s%s" % [selected_prefix, cost_text, card.card_name, card.description, kw_line]
		btn.tooltip_text = TooltipHelper.build_card_tooltip(card)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		if selected:
			btn.modulate = Color(1.0, 0.92, 0.55, 1.0)
		elif affordable:
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			btn.modulate = Color(0.55, 0.55, 0.6, 0.85)

		btn.pressed.connect(_on_hand_card_pressed.bind(i))
		hand_container.add_child(btn)

	_refresh_all_enemy_target_buttons()


func _is_selecting_single_enemy_target() -> bool:
	if _selected_potion_index >= 0 and _selected_potion_index < GameState.potions.size():
		return GameState.potions[_selected_potion_index].target_type == GameEnums.TargetType.SINGLE_ENEMY
	if _selected_hand_index < 0 or _selected_hand_index >= combat_manager.hand.size():
		return false
	var card: CardData = combat_manager.hand[_selected_hand_index]
	return card.target_type == GameEnums.TargetType.SINGLE_ENEMY


func _on_hand_card_pressed(hand_index: int) -> void:
	if combat_manager.state != GameEnums.CombatState.PLAYER_TURN:
		return
	if hand_index < 0 or hand_index >= combat_manager.hand.size():
		return

	if not combat_manager.can_afford_card(hand_index):
		hint_label.text = "Insufficient Energy or Oath Charges to play that card."
		return

	var card: CardData = combat_manager.hand[hand_index]
	if card.target_type == GameEnums.TargetType.SINGLE_ENEMY:
		if _selected_hand_index == hand_index:
			_clear_card_selection()
			return
		_selected_hand_index = hand_index
		hint_label.text = "Selected %s — Click a living enemy to target (Right-click or Esc to cancel)." % card.card_name
		_rebuild_hand_ui()
	else:
		_selected_hand_index = -1
		if combat_manager.play_card(hand_index, -1):
			hint_label.text = "Played %s." % card.card_name
		else:
			hint_label.text = "Cannot play %s right now." % card.card_name


func _on_enemy_panel_gui_input(event: InputEvent, enemy_index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_enemy_targeted(enemy_index)


func _on_enemy_targeted(enemy_index: int) -> void:
	if _selected_potion_index >= 0 and _selected_potion_index < GameState.potions.size():
		var pot: PotionData = GameState.potions[_selected_potion_index]
		var pot_idx := _selected_potion_index
		_selected_potion_index = -1
		if combat_manager.use_potion(pot_idx, enemy_index):
			hint_label.text = "Used %s!" % pot.potion_name
		else:
			hint_label.text = "Invalid potion target!"
		_refresh_potions_ui()
		_refresh_all_enemy_target_buttons()
		return

	if _selected_hand_index < 0 or _selected_hand_index >= combat_manager.hand.size():
		return

	var card: CardData = combat_manager.hand[_selected_hand_index]
	if not combat_manager.can_play_card(_selected_hand_index, enemy_index):
		hint_label.text = "Invalid target! Choose a living enemy."
		return

	var played_index: int = _selected_hand_index
	_selected_hand_index = -1
	if combat_manager.play_card(played_index, enemy_index):
		hint_label.text = "Played %s." % card.card_name


func _clear_card_selection() -> void:
	if _selected_hand_index == -1 and _selected_potion_index == -1:
		return
	_selected_hand_index = -1
	_selected_potion_index = -1
	hint_label.text = "Selection cancelled. Click a card to play it."
	_refresh_potions_ui()
	_rebuild_hand_ui()


func _on_end_turn_pressed() -> void:
	_selected_hand_index = -1
	combat_manager.end_player_turn()


func _on_return_menu_pressed() -> void:
	SceneManager.change_scene(&"main_menu")
