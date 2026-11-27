extends Control
## Atmospheric Dark Fantasy Combat Interface using CardView, EnemyView,
## fanned card hand, Bezier targeting arc, and combat juice feedback.

const CARD_VIEW_SCENE: PackedScene = preload("res://scenes/ui/card_view.tscn")
const ENEMY_VIEW_SCENE: PackedScene = preload("res://scenes/combat/components/enemy_view.tscn")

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
@onready var environment_stage: EnvironmentStage = %EnvironmentStage

@onready var top_banner_panel: PanelContainer = %TopBannerPanel
@onready var turn_badge: PanelContainer = %TurnBadge
@onready var sub_header_strip: PanelContainer = %SubHeaderStrip
@onready var bottom_dock_panel: PanelContainer = %BottomDockPanel

@onready var hp_label: Label = %HPLabel
@onready var gold_label: Label = %GoldLabel
@onready var relics_hbox: HBoxContainer = %RelicsHBox
@onready var potions_hbox: HBoxContainer = %PotionsHBox
@onready var speed_button: Button = %SpeedButton
@onready var deck_button: Button = %DeckButton
@onready var oaths_button: Button = %OathsButton
@onready var menu_button: Button = %MenuButton
@onready var turn_label: Label = %TurnLabel
@onready var powers_label: Label = %PowersLabel
@onready var hint_label: Label = %HintLabel

@onready var player_stage_card: PanelContainer = %PlayerStageCard
@onready var player_portrait_frame: PanelContainer = %PlayerPortraitFrame
@onready var player_trail_bar: ProgressBar = %PlayerTrailBar
@onready var player_hp_bar: ProgressBar = %PlayerHPBar
@onready var player_arena_hp_label: Label = %PlayerArenaHPLabel
@onready var player_block_badge: PanelContainer = %PlayerBlockBadge
@onready var block_label: Label = %BlockLabel
@onready var player_status_label: Label = %PlayerStatusLabel
@onready var enemies_container: HBoxContainer = %EnemiesContainer

@onready var energy_orb_panel: PanelContainer = %EnergyOrbPanel
@onready var energy_label: Label = %EnergyLabel
@onready var oath_pips_hbox: GridContainer = %OathPipsHBox
@onready var oath_label: Label = %OathLabel
@onready var draw_pile_badge: PanelContainer = %DrawPileBadge
@onready var draw_pile_label: Label = %DrawPileLabel
@onready var hand_area: Control = %HandArea
@onready var end_turn_button: Button = %EndTurnButton
@onready var discard_pile_badge: PanelContainer = %DiscardPileBadge
@onready var discard_pile_label: Label = %DiscardPileLabel
@onready var exhaust_pile_badge: PanelContainer = %ExhaustPileBadge
@onready var exhaust_pile_label: Label = %ExhaustPileLabel

@onready var fx_layer: Control = %FXLayer
@onready var targeting_line: Line2D = %TargetingLine
@onready var targeting_arrow: Polygon2D = %TargetingArrow

@onready var outcome_overlay: ColorRect = %OutcomeOverlay
@onready var outcome_panel: PanelContainer = %OutcomePanel
@onready var outcome_title_label: Label = %OutcomeTitleLabel
@onready var outcome_details_label: Label = %OutcomeDetailsLabel
@onready var reward_section: VBoxContainer = %RewardSection
@onready var reward_cards_hbox: HBoxContainer = %RewardCardsHBox
@onready var skip_reward_button: Button = %SkipRewardButton
@onready var next_encounter_button: Button = %NextEncounterButton
@onready var return_menu_button: Button = %ReturnMenuButton

@onready var deck_modal_overlay: ColorRect = %DeckModalOverlay
@onready var deck_panel: PanelContainer = %DeckPanel
@onready var deck_title_label: Label = %DeckTitleLabel
@onready var deck_list_vbox: VBoxContainer = %DeckListVBox
@onready var close_deck_button: Button = %CloseDeckButton

@onready var oaths_modal_overlay: ColorRect = %OathsModalOverlay
@onready var oaths_panel: PanelContainer = %OathsPanel
@onready var oaths_title_label: Label = %OathsTitleLabel
@onready var oaths_list_vbox: VBoxContainer = %OathsListVBox
@onready var close_oaths_button: Button = %CloseOathsButton

var _selected_hand_index: int = -1
var _selected_potion_index: int = -1
var _hovered_hand_index: int = -1
var _dragging_hand_index: int = -1

var _hand_views: Array[CardView] = []
var _enemy_views: Array[EnemyView] = []
var _encounter_number: int = 0
var _current_reward_choices: Array[CardData] = []
var _last_player_hp: int = -1
var _last_player_block: int = 0
var _last_oath_charges: int = 0


func _ready() -> void:
	_apply_visual_styling()
	_connect_signals()

	outcome_overlay.visible = false
	deck_modal_overlay.visible = false
	oaths_modal_overlay.visible = false
	targeting_line.visible = false
	targeting_arrow.visible = false

	if not GameState.in_run:
		GameState.start_new_run(&"default_oath")

	_start_next_encounter()


func _process(_delta: float) -> void:
	if not is_inside_tree():
		return
	_update_targeting_arc()
	_update_dragged_card_position()


func _apply_visual_styling() -> void:
	top_banner_panel.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.BG_PANEL, DesignTokens.BORDER_BRONZE, 2, 0)
	)
	turn_badge.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.ACCENT_BURGUNDY, DesignTokens.BORDER_GOLD, 1, 2)
	)
	sub_header_strip.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(Color(0.06, 0.05, 0.08, 0.92), DesignTokens.BORDER_IRON, 1, 0)
	)
	bottom_dock_panel.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.BG_PANEL, DesignTokens.BORDER_BRONZE, 2, 0)
	)

	player_stage_card.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.BG_PANEL, DesignTokens.BORDER_IRON, 2, 3)
	)
	player_portrait_frame.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.BG_INSET, DesignTokens.BORDER_BRONZE, 2, 2)
	)
	player_trail_bar.add_theme_stylebox_override(
		"background",
		DesignTokens.make_panel_style(DesignTokens.BG_INSET, DesignTokens.BORDER_IRON, 1, 2)
	)
	player_trail_bar.add_theme_stylebox_override(
		"fill",
		DesignTokens.make_panel_style(DesignTokens.COLOR_HP_TRAIL, Color(0, 0, 0, 0), 0, 1)
	)
	player_hp_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	player_hp_bar.add_theme_stylebox_override(
		"fill",
		DesignTokens.make_panel_style(DesignTokens.COLOR_HP_FILL, Color(0, 0, 0, 0), 0, 1)
	)
	player_block_badge.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(Color(0.14, 0.22, 0.32, 1.0), DesignTokens.COLOR_BLOCK, 1, 2)
	)

	for badge in [draw_pile_badge, discard_pile_badge, exhaust_pile_badge]:
		badge.add_theme_stylebox_override(
			"panel",
			DesignTokens.make_panel_style(DesignTokens.BG_INSET, DesignTokens.BORDER_IRON, 2, 2)
		)

	end_turn_button.add_theme_stylebox_override(
		"normal",
		DesignTokens.make_button_style(DesignTokens.ACCENT_BURGUNDY, DesignTokens.BORDER_GOLD, 2)
	)
	end_turn_button.add_theme_stylebox_override(
		"hover",
		DesignTokens.make_button_style(DesignTokens.ACCENT_CRIMSON, DesignTokens.ACCENT_GOLD, 2)
	)

	outcome_panel.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.BG_ELEVATED, DesignTokens.BORDER_GOLD, 2, 3)
	)
	deck_panel.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.BG_ELEVATED, DesignTokens.BORDER_BRONZE, 2, 3)
	)
	oaths_panel.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.BG_ELEVATED, DesignTokens.BORDER_GOLD, 2, 3)
	)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if deck_modal_overlay.visible:
			deck_modal_overlay.visible = false
			get_viewport().set_input_as_handled()
		elif oaths_modal_overlay.visible:
			oaths_modal_overlay.visible = false
			get_viewport().set_input_as_handled()
		elif _selected_hand_index != -1 or _selected_potion_index != -1 or _dragging_hand_index != -1:
			_clear_card_selection()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if _selected_hand_index != -1 or _selected_potion_index != -1 or _dragging_hand_index != -1:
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
	hand_area.resized.connect(_layout_hand_cards.bind(false))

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
	combat_manager.cards_drawn.connect(func(_cnt: int) -> void: AudioManager.play_sfx(&"card_draw"))
	combat_manager.card_played.connect(_on_card_played_audio)
	combat_manager.card_exhausted.connect(func(_c: CardData) -> void: AudioManager.play_sfx(&"card_exhaust"))
	combat_manager.relic_activated.connect(func(_r: RelicData) -> void: AudioManager.play_sfx(&"relic_activate"))
	combat_manager.enemy_updated.connect(_on_enemy_updated)
	combat_manager.enemy_phase_changed.connect(_on_enemy_phase_changed)
	combat_manager.enemy_acted.connect(_on_enemy_acted)
	combat_manager.damage_dealt.connect(_on_damage_dealt)
	combat_manager.powers_changed.connect(_on_powers_changed)
	combat_manager.combat_ended.connect(_on_combat_ended)


func _start_next_encounter() -> void:
	_encounter_number += 1
	_selected_hand_index = -1
	_selected_potion_index = -1
	_hovered_hand_index = -1
	_dragging_hand_index = -1
	_last_player_hp = -1
	_last_player_block = 0
	_last_oath_charges = 0
	outcome_overlay.visible = false
	environment_stage.apply_preset(&"act_auto", GameState.current_act)
	var node_type_audio: int = GameState.current_node_type if not GameState.map_state.is_empty() else GameEnums.MapNodeType.NORMAL_COMBAT
	AudioManager.sync_combat_audio(node_type_audio, GameState.current_act)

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
	_refresh_relics_bar()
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
	powers_label.text = "Active Powers: %s" % " · ".join(names)


func _on_enemy_phase_changed(enemy_index: int, phase_num: int, phase_name: String) -> void:
	hint_label.text = "Boss entered Phase %d: %s!" % [phase_num, phase_name]
	if enemy_index >= 0 and enemy_index < _enemy_views.size():
		var ev: EnemyView = _enemy_views[enemy_index]
		var center_fx: Vector2 = fx_layer.get_global_transform().affine_inverse() * ev.get_hit_center_global()
		VFXHelper.spawn_pixel_burst(fx_layer, center_fx, DesignTokens.ACCENT_GOLD, 22)
		FloatingText.spawn(fx_layer, center_fx - Vector2(0, 44), "PHASE %d!" % phase_num, DesignTokens.ACCENT_GOLD, _speed_scale(), 24)
		VFXHelper.shake_control(self, 9.0, 0.22 / _speed_scale())


func _on_enemy_acted(enemy_index: int, intent: Dictionary) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_views.size():
		return
	var ev: EnemyView = _enemy_views[enemy_index]
	var intent_type: int = int(intent.get("type", GameEnums.EnemyIntentType.UNKNOWN))
	match intent_type:
		GameEnums.EnemyIntentType.ATTACK, GameEnums.EnemyIntentType.MULTI_ATTACK, GameEnums.EnemyIntentType.ATTACK_DEFEND:
			ev.play_attack_lunge()
			AudioManager.play_sfx(&"enemy_attack", ev.get_hit_center_global())
		GameEnums.EnemyIntentType.DEFEND:
			AudioManager.play_sfx(&"block_gain", ev.get_hit_center_global())
		GameEnums.EnemyIntentType.HEAL:
			var center_fx: Vector2 = fx_layer.get_global_transform().affine_inverse() * ev.get_hit_center_global()
			VFXHelper.spawn_pixel_burst(fx_layer, center_fx, DesignTokens.COLOR_HEAL, 12)
		GameEnums.EnemyIntentType.BUFF:
			var center_fx: Vector2 = fx_layer.get_global_transform().affine_inverse() * ev.get_hit_center_global()
			VFXHelper.spawn_pixel_burst(fx_layer, center_fx, DesignTokens.COLOR_OATH, 12)


func _on_card_played_audio(card: CardData, target_enemy_index: int) -> void:
	if card != null and (card.card_type == GameEnums.CardType.ATTACK or card.base_damage > 0):
		var pos := Vector2(-1.0, -1.0)
		if target_enemy_index >= 0 and target_enemy_index < _enemy_views.size():
			pos = _enemy_views[target_enemy_index].get_hit_center_global()
		AudioManager.play_sfx(&"sword_attack", pos)
	else:
		AudioManager.play_sfx(&"card_play")


func _on_damage_dealt(target_is_player: bool, enemy_index: int, hp_damage: int, blocked_damage: int) -> void:
	var spd: float = _speed_scale()
	if target_is_player:
		var p_global: Vector2 = player_portrait_frame.global_position + player_portrait_frame.size * 0.5
		var p_center: Vector2 = fx_layer.get_global_transform().affine_inverse() * p_global
		if hp_damage > 0:
			AudioManager.play_sfx(&"take_damage", p_global)
			FloatingText.spawn(fx_layer, p_center + Vector2(-10, -20), "-%d" % hp_damage, DesignTokens.ACCENT_CRIMSON_BRIGHT, spd, 26)
			VFXHelper.shake_control(player_stage_card, 8.0 if hp_damage >= 10 else 5.0, 0.16 / spd)
			VFXHelper.spawn_pixel_burst(fx_layer, p_center, DesignTokens.ACCENT_CRIMSON_BRIGHT, 14)
			if hp_damage >= 10:
				VFXHelper.shake_control(self, 7.0, 0.16 / spd)
		elif blocked_damage > 0:
			AudioManager.play_sfx(&"block_gain", p_global)
			FloatingText.spawn(fx_layer, p_center + Vector2(-12, -16), "BLOCKED (%d)" % blocked_damage, DesignTokens.COLOR_BLOCK, spd, 20)
			VFXHelper.spawn_pixel_burst(fx_layer, p_center, DesignTokens.COLOR_BLOCK, 10)
	elif enemy_index >= 0 and enemy_index < _enemy_views.size():
		var ev: EnemyView = _enemy_views[enemy_index]
		var e_global: Vector2 = ev.get_hit_center_global()
		var e_center: Vector2 = fx_layer.get_global_transform().affine_inverse() * e_global
		if hp_damage > 0:
			AudioManager.play_sfx(&"take_damage", e_global)
			ev.play_hit_flash()
			FloatingText.spawn(fx_layer, e_center + Vector2(-8, -24), "-%d" % hp_damage, DesignTokens.ACCENT_CRIMSON_BRIGHT, spd, 26)
			VFXHelper.spawn_pixel_burst(fx_layer, e_center, DesignTokens.ACCENT_GOLD if hp_damage >= 10 else DesignTokens.ACCENT_CRIMSON_BRIGHT, 14)
			if hp_damage >= 10:
				VFXHelper.shake_control(self, 6.0, 0.15 / spd)
		elif blocked_damage > 0:
			AudioManager.play_sfx(&"block_gain", e_global)
			FloatingText.spawn(fx_layer, e_center + Vector2(-12, -18), "BLOCKED", DesignTokens.COLOR_BLOCK, spd, 20)
			VFXHelper.spawn_pixel_burst(fx_layer, e_center, DesignTokens.COLOR_BLOCK, 10)


func _refresh_potions_ui() -> void:
	for child in potions_hbox.get_children():
		child.queue_free()

	for slot in GameState.MAX_POTIONS:
		if slot < GameState.potions.size():
			var p: PotionData = GameState.potions[slot]
			var btn := Button.new()
			var is_selected: bool = (slot == _selected_potion_index)
			btn.custom_minimum_size = Vector2(98, 34)
			btn.clip_text = true
			btn.text = ("✦ " if is_selected else "⚗ ") + p.potion_name
			btn.tooltip_text = "%s\n%s" % [p.potion_name, p.description]
			btn.disabled = combat_manager.state != GameEnums.CombatState.PLAYER_TURN
			btn.add_theme_font_size_override("font_size", 12)
			if is_selected:
				btn.add_theme_stylebox_override("normal", DesignTokens.make_button_style(DesignTokens.ACCENT_BURGUNDY, DesignTokens.ACCENT_GOLD, 2))
			else:
				btn.add_theme_stylebox_override("normal", DesignTokens.make_button_style(DesignTokens.BG_ELEVATED, DesignTokens.BORDER_BRONZE, 1))
			btn.pressed.connect(_on_potion_pressed.bind(slot))
			potions_hbox.add_child(btn)
		else:
			var empty_slot := PanelContainer.new()
			empty_slot.custom_minimum_size = Vector2(58, 34)
			empty_slot.tooltip_text = "Empty Potion Slot"
			empty_slot.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(DesignTokens.BG_INSET, DesignTokens.BORDER_IRON, 1, 2))
			var empty_lbl := Label.new()
			empty_lbl.text = "Empty"
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty_lbl.add_theme_font_size_override("font_size", 11)
			empty_lbl.add_theme_color_override("font_color", DesignTokens.TEXT_MUTED)
			empty_slot.add_child(empty_lbl)
			potions_hbox.add_child(empty_slot)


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
		_refresh_all_enemy_target_buttons()
	else:
		_selected_potion_index = -1
		if combat_manager.use_potion(potion_index, -1):
			hint_label.text = "Used %s!" % p.potion_name
			_refresh_potions_ui()


func _on_gold_changed(new_gold: int) -> void:
	gold_label.text = "◈ %dg" % new_gold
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


func _refresh_relics_bar() -> void:
	for child in relics_hbox.get_children():
		child.queue_free()

	if GameState.relics.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No Relics"
		empty_lbl.add_theme_color_override("font_color", DesignTokens.TEXT_MUTED)
		empty_lbl.add_theme_font_size_override("font_size", 13)
		relics_hbox.add_child(empty_lbl)
		return

	for relic in GameState.relics:
		if relic == null:
			continue
		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(0, 30)
		badge.tooltip_text = TooltipHelper.build_relic_tooltip(relic)
		badge.mouse_filter = Control.MOUSE_FILTER_STOP
		badge.add_theme_stylebox_override(
			"panel",
			DesignTokens.make_panel_style(DesignTokens.BG_ELEVATED, DesignTokens.BORDER_GOLD, 1, 2)
		)
		var m := MarginContainer.new()
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_theme_constant_override("margin_left", 8)
		m.add_theme_constant_override("margin_right", 8)
		badge.add_child(m)

		var lbl := Label.new()
		lbl.text = "❖ %s" % relic.relic_name
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", DesignTokens.TEXT_PARCHMENT)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		m.add_child(lbl)
		relics_hbox.add_child(badge)


func _on_player_hp_changed(current_hp: int, max_hp: int) -> void:
	hp_label.text = "♥ %d / %d" % [current_hp, max_hp]
	player_arena_hp_label.text = "%d / %d" % [current_hp, max_hp]
	player_hp_bar.max_value = max_hp
	player_trail_bar.max_value = max_hp

	if _last_player_hp == -1:
		player_hp_bar.value = current_hp
		player_trail_bar.value = current_hp
	else:
		var spd: float = _speed_scale()
		var tw: Tween = create_tween()
		tw.tween_property(player_hp_bar, "value", float(current_hp), 0.18 / spd).set_trans(Tween.TRANS_CUBIC)
		if current_hp < _last_player_hp:
			var tw_trail: Tween = create_tween()
			tw_trail.tween_property(player_trail_bar, "value", float(current_hp), 0.45 / spd).set_delay(0.12 / spd)
		else:
			player_trail_bar.value = current_hp
			if current_hp > _last_player_hp:
				var p_center: Vector2 = fx_layer.get_global_transform().affine_inverse() * (player_portrait_frame.global_position + player_portrait_frame.size * 0.5)
				FloatingText.spawn(fx_layer, p_center + Vector2(-8, -18), "+%d" % (current_hp - _last_player_hp), DesignTokens.COLOR_HEAL, spd, 22)
	_last_player_hp = current_hp


func _on_player_block_changed(new_block: int) -> void:
	if new_block > _last_player_block:
		AudioManager.play_sfx(&"block_gain", player_portrait_frame.global_position + player_portrait_frame.size * 0.5)
	_last_player_block = new_block
	player_block_badge.visible = new_block > 0
	block_label.text = "⛨ %d" % new_block
	var frame_border: Color = DesignTokens.COLOR_BLOCK if new_block > 0 else DesignTokens.BORDER_BRONZE
	player_portrait_frame.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.BG_INSET, frame_border, 2, 2)
	)


func _on_energy_changed(current_energy: int, max_energy: int) -> void:
	energy_label.text = "%d / %d" % [current_energy, max_energy]
	energy_label.add_theme_color_override(
		"font_color",
		DesignTokens.TEXT_PARCHMENT if current_energy > 0 else DesignTokens.ACCENT_CRIMSON_BRIGHT
	)
	_refresh_hand_affordability()


func _on_oath_charges_changed(current_charges: int, max_charges: int) -> void:
	oath_label.text = "%d / %d" % [current_charges, max_charges]
	for child in oath_pips_hbox.get_children():
		child.queue_free()

	for p in max_charges:
		var pip := Label.new()
		var lit: bool = p < current_charges
		pip.text = "◆" if lit else "◇"
		pip.add_theme_font_size_override("font_size", 14)
		pip.add_theme_color_override("font_color", DesignTokens.COLOR_OATH if lit else DesignTokens.TEXT_MUTED)
		oath_pips_hbox.add_child(pip)

	if current_charges > _last_oath_charges and oath_pips_hbox.is_visible_in_tree() and oath_pips_hbox.global_position.length() > 10.0:
		AudioManager.play_sfx(&"oath_activate")
		var gauge_pos: Vector2 = fx_layer.get_global_transform().affine_inverse() * (oath_pips_hbox.global_position + oath_pips_hbox.size * 0.5)
		VFXHelper.spawn_pixel_burst(fx_layer, gauge_pos, DesignTokens.COLOR_OATH, 10)
	_last_oath_charges = current_charges
	_refresh_hand_affordability()


func _on_player_statuses_changed(statuses: Dictionary) -> void:
	var txt: String = CombatManager.format_statuses_text(statuses)
	player_status_label.text = " " if txt.is_empty() else txt
	_refresh_all_enemy_target_buttons()


func _on_combat_state_changed(new_state: GameEnums.CombatState) -> void:
	var is_player_turn: bool = (new_state == GameEnums.CombatState.PLAYER_TURN)
	end_turn_button.disabled = not is_player_turn
	_refresh_potions_ui()
	_update_turn_label()


func _on_turn_started(_turn_number: int) -> void:
	_selected_hand_index = -1
	_dragging_hand_index = -1
	hint_label.text = "Encounter %d — Click or drag a card to act." % _encounter_number
	_update_turn_label()
	_rebuild_hand_ui()


func _update_turn_label() -> void:
	var state_text: String = "PLAYER TURN"
	match combat_manager.state:
		GameEnums.CombatState.ENEMY_TURN:
			state_text = "ENEMY TURN"
		GameEnums.CombatState.VICTORY:
			state_text = "VICTORY"
		GameEnums.CombatState.DEFEAT:
			state_text = "DEFEAT"
	turn_label.text = "TURN %d · %s" % [combat_manager.turn_number, state_text]


func _on_combat_started(enemies: Array[Dictionary]) -> void:
	_rebuild_enemies_ui(enemies)


func _on_piles_updated(draw_count: int, _hand: Array[CardData], discard_count: int, exhaust_count: int) -> void:
	draw_pile_label.text = "Draw\n%d" % draw_count
	discard_pile_label.text = "Discard\n%d" % discard_count
	exhaust_pile_label.text = "Exhaust\n%d" % exhaust_count
	_rebuild_hand_ui()


func _on_enemy_updated(enemy_index: int, enemy_state: Dictionary) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_views.size():
		return
	var was_alive: bool = _enemy_views[enemy_index].is_alive()
	var now_alive: bool = int(enemy_state.get("current_hp", 0)) > 0
	if was_alive and not now_alive:
		AudioManager.play_sfx(&"entity_death", _enemy_views[enemy_index].get_hit_center_global())
	_enemy_views[enemy_index].update_state(enemy_index, enemy_state, combat_manager.player_statuses)


func _on_combat_ended(victory: bool) -> void:
	_selected_hand_index = -1
	_selected_potion_index = -1
	_dragging_hand_index = -1
	_rebuild_hand_ui()
	end_turn_button.disabled = true

	AudioManager.play_music(&"victory" if victory else &"defeat", 0.45)
	if victory:
		AudioManager.play_sfx(&"reward_open")
		AudioManager.play_sfx(&"gold_collect")
	else:
		AudioManager.play_sfx(&"entity_death")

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
			GameState.end_run(true)
			SaveManager.delete_saved_run()
			reward_section.visible = false
			outcome_title_label.text = "RUN VICTORY!"
			outcome_title_label.add_theme_color_override("font_color", DesignTokens.ACCENT_GOLD)
			outcome_details_label.text = (
				"You conquered %s and defeated The Hollow King!\nFinal HP: %d / %d  |  Gold: %d  |  Deck: %d cards"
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
		outcome_title_label.add_theme_color_override("font_color", DesignTokens.ACCENT_GOLD)
		outcome_details_label.text = (
			"Encounter cleared!  HP: %d / %d  |  Total Gold: %d\n%s"
			% [GameState.current_hp, GameState.max_hp, GameState.gold, reward_summary]
		)
		_show_card_rewards(RunContentHelper.get_combat_reward_weights(node_type))
		SaveManager.save_run()
	else:
		SaveManager.delete_saved_run()
		reward_section.visible = false
		outcome_title_label.text = "DEFEAT"
		outcome_title_label.add_theme_color_override("font_color", DesignTokens.ACCENT_CRIMSON_BRIGHT)
		outcome_details_label.text = "Your flame has been extinguished."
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
		var card_view: CardView = CARD_VIEW_SCENE.instantiate() as CardView
		card_view.setup(card, i)
		card_view.card_clicked.connect(func(_cv: CardView) -> void: _on_reward_card_picked(i))
		card_view.card_hovered.connect(func(cv: CardView) -> void:
			var tw: Tween = create_tween()
			tw.tween_property(cv, "scale", Vector2(1.07, 1.07), 0.12).set_trans(Tween.TRANS_QUAD)
		)
		card_view.card_unhovered.connect(func(cv: CardView) -> void:
			var tw: Tween = create_tween()
			tw.tween_property(cv, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD)
		)
		reward_cards_hbox.add_child(card_view)

		# Crisp settle scale without hiding cards at alpha 0
		card_view.pivot_offset = Vector2(88.0, 123.0)
		card_view.scale = Vector2(0.93, 0.93)
		var pop_tw: Tween = create_tween()
		pop_tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		pop_tw.tween_property(card_view, "scale", Vector2.ONE, 0.16)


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
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override(
			"panel",
			DesignTokens.make_panel_style(DesignTokens.BG_PANEL, DesignTokens.get_rarity_border_color(card.rarity, card.upgraded), 1, 2)
		)
		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 12)
		margin.add_theme_constant_override("margin_top", 8)
		margin.add_theme_constant_override("margin_right", 12)
		margin.add_theme_constant_override("margin_bottom", 8)
		row_panel.add_child(margin)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		margin.add_child(row)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.text = "[%d E | %s] %s — %s" % [
			card.cost,
			_rarity_name(card.rarity),
			card.card_name,
			card.description,
		]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if card.upgraded:
			info.add_theme_color_override("font_color", DesignTokens.TEXT_UPGRADED)
		row.add_child(info)

		var upgrade_btn := Button.new()
		upgrade_btn.text = "Upgrade" if card.can_upgrade() else "Upgraded"
		upgrade_btn.disabled = not card.can_upgrade()
		upgrade_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx(&"card_upgrade")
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

		deck_list_vbox.add_child(row_panel)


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

		var is_active: bool = GameState.has_oath(oath.id)
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override(
			"panel",
			DesignTokens.make_panel_style(
				Color(0.16, 0.10, 0.14, 1.0) if is_active else DesignTokens.BG_PANEL,
				DesignTokens.BORDER_GOLD if is_active else DesignTokens.BORDER_IRON,
				2 if is_active else 1,
				2
			)
		)
		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 14)
		margin.add_theme_constant_override("margin_top", 10)
		margin.add_theme_constant_override("margin_right", 14)
		margin.add_theme_constant_override("margin_bottom", 10)
		row_panel.add_child(margin)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		margin.add_child(row)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.text = "%s — %s" % [oath.oath_name, oath.description]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if is_active:
			info.add_theme_color_override("font_color", DesignTokens.ACCENT_GOLD)
		row.add_child(info)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(126, 36)
		if is_active:
			btn.text = "Unbind"
			btn.pressed.connect(func() -> void:
				AudioManager.play_sfx(&"ui_click")
				GameState.remove_oath(oath.id)
			)
		else:
			btn.text = "Swear Oath"
			btn.disabled = not GameState.can_add_oath(oath)
			btn.pressed.connect(func() -> void:
				AudioManager.play_sfx(&"oath_activate")
				GameState.add_oath(oath)
			)
		row.add_child(btn)
		oaths_list_vbox.add_child(row_panel)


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
	_enemy_views.clear()

	for i in enemies.size():
		var ev: EnemyView = ENEMY_VIEW_SCENE.instantiate() as EnemyView
		ev.targeted.connect(_on_enemy_targeted)
		enemies_container.add_child(ev)
		ev.update_state(i, enemies[i], combat_manager.player_statuses)
		_enemy_views.append(ev)


func _refresh_all_enemy_target_buttons() -> void:
	var targeting_single: bool = _is_selecting_single_enemy_target()
	for i in _enemy_views.size():
		_enemy_views[i].set_target_highlight(targeting_single and _enemy_views[i].is_alive())
		if i < combat_manager.active_enemies.size():
			_enemy_views[i].update_state(i, combat_manager.active_enemies[i], combat_manager.player_statuses)


func _rebuild_hand_ui() -> void:
	for child in hand_area.get_children():
		child.queue_free()
	_hand_views.clear()
	_hovered_hand_index = -1

	for i in combat_manager.hand.size():
		var card: CardData = combat_manager.hand[i]
		var cv: CardView = CARD_VIEW_SCENE.instantiate() as CardView
		cv.setup(card, i)
		cv.set_affordable(combat_manager.can_afford_card(i))
		cv.set_selected(i == _selected_hand_index)

		cv.card_hovered.connect(_on_card_view_hovered)
		cv.card_unhovered.connect(_on_card_view_unhovered)
		cv.card_clicked.connect(func(clicked: CardView) -> void: _on_hand_card_pressed(clicked.hand_index))
		cv.card_drag_started.connect(_on_card_view_drag_started)
		cv.card_drag_ended.connect(_on_card_view_drag_ended)

		hand_area.add_child(cv)
		_hand_views.append(cv)

	_refresh_all_enemy_target_buttons()
	call_deferred("_layout_hand_cards", false)


func _refresh_hand_affordability() -> void:
	for i in _hand_views.size():
		if i < combat_manager.hand.size():
			_hand_views[i].set_affordable(combat_manager.can_afford_card(i))
			_hand_views[i].set_selected(i == _selected_hand_index)


func _layout_hand_cards(animate: bool = true) -> void:
	var count: int = _hand_views.size()
	if count == 0 or not is_inside_tree():
		return

	var area_size: Vector2 = hand_area.size
	if area_size.x < 100.0:
		area_size = Vector2(maxf(520.0, size.x - 460.0), 236.0)

	var card_w: float = 176.0
	var card_h: float = 246.0
	var center_x: float = area_size.x * 0.5
	var base_y: float = maxf(0.0, area_size.y - card_h - 6.0)

	var max_spread: float = minf(float(maxi(0, count - 1)) * 134.0, maxf(200.0, area_size.x - card_w - 20.0))
	var step: float = max_spread / maxf(1.0, float(count - 1))
	var start_x: float = center_x - max_spread * 0.5 - card_w * 0.5

	for i in count:
		if i == _dragging_hand_index:
			continue
		var cv: CardView = _hand_views[i]
		if not is_instance_valid(cv):
			continue

		var norm: float = 0.0 if count == 1 else (float(i) / float(count - 1)) * 2.0 - 1.0
		var is_focus: bool = (i == _hovered_hand_index or i == _selected_hand_index)

		var target_x: float = center_x - card_w * 0.5 if count == 1 else start_x + float(i) * step
		if _hovered_hand_index >= 0 and _hovered_hand_index < count and i != _hovered_hand_index:
			target_x += -14.0 if i < _hovered_hand_index else 14.0

		var arc_y: float = (norm * norm) * 20.0
		var target_y: float = base_y + arc_y - (34.0 if is_focus else 0.0)
		var target_rot: float = 0.0 if is_focus else deg_to_rad(norm * minf(11.0, float(count) * 1.6))
		var target_scale: Vector2 = Vector2(1.15, 1.15) if is_focus else Vector2.ONE
		cv.z_index = 50 if is_focus else i
		cv.pivot_offset = Vector2(card_w * 0.5, card_h * 0.5)

		if animate:
			var tw: Tween = cv.create_tween().set_parallel(true)
			tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(cv, "position", Vector2(target_x, target_y), 0.14)
			tw.tween_property(cv, "rotation", target_rot, 0.14)
			tw.tween_property(cv, "scale", target_scale, 0.14)
		else:
			cv.position = Vector2(target_x, target_y)
			cv.rotation = target_rot
			cv.scale = target_scale


func _on_card_view_hovered(cv: CardView) -> void:
	if _dragging_hand_index != -1:
		return
	_hovered_hand_index = cv.hand_index
	AudioManager.play_sfx(&"ui_hover")
	_layout_hand_cards(true)


func _on_card_view_unhovered(cv: CardView) -> void:
	if _hovered_hand_index == cv.hand_index:
		_hovered_hand_index = -1
		_layout_hand_cards(true)


func _on_card_view_drag_started(cv: CardView) -> void:
	if combat_manager.state != GameEnums.CombatState.PLAYER_TURN:
		return
	var idx: int = cv.hand_index
	if idx < 0 or idx >= combat_manager.hand.size():
		return
	if not combat_manager.can_afford_card(idx):
		cv.play_unaffordable_shake()
		hint_label.text = "Insufficient Energy or Oath Charges."
		return

	_selected_potion_index = -1
	_dragging_hand_index = idx
	var card: CardData = combat_manager.hand[idx]
	if card.target_type == GameEnums.TargetType.SINGLE_ENEMY:
		_selected_hand_index = idx
		hint_label.text = "Release over an enemy to cast %s." % card.card_name
		_refresh_hand_affordability()
		_refresh_all_enemy_target_buttons()
	else:
		hint_label.text = "Release onto the battlefield to play %s." % card.card_name


func _on_card_view_drag_ended(cv: CardView) -> void:
	var idx: int = _dragging_hand_index
	_dragging_hand_index = -1
	if idx < 0 or idx >= combat_manager.hand.size():
		_layout_hand_cards(true)
		return

	var card: CardData = combat_manager.hand[idx]
	var mouse_pos: Vector2 = get_global_mouse_position()
	if card.target_type == GameEnums.TargetType.SINGLE_ENEMY:
		var enemy_idx: int = _find_enemy_under_point(mouse_pos)
		if enemy_idx != -1:
			_selected_hand_index = -1
			if combat_manager.play_card(idx, enemy_idx):
				hint_label.text = "Played %s." % card.card_name
			return
		# Keep selected if released near hand, or cancel cleanly
		_selected_hand_index = -1
		_refresh_hand_affordability()
		_refresh_all_enemy_target_buttons()
		_layout_hand_cards(true)
	else:
		if mouse_pos.y < hand_area.global_position.y - 12.0:
			_selected_hand_index = -1
			if combat_manager.play_card(idx, -1):
				hint_label.text = "Played %s." % card.card_name
			return
		_layout_hand_cards(true)


func _update_dragged_card_position() -> void:
	if _dragging_hand_index < 0 or _dragging_hand_index >= _hand_views.size():
		return
	if _dragging_hand_index >= combat_manager.hand.size():
		_dragging_hand_index = -1
		return
	var card: CardData = combat_manager.hand[_dragging_hand_index]
	if card.target_type == GameEnums.TargetType.SINGLE_ENEMY:
		return
	var cv: CardView = _hand_views[_dragging_hand_index]
	if not is_instance_valid(cv):
		return
	var local_mouse: Vector2 = hand_area.get_global_transform().affine_inverse() * get_global_mouse_position()
	cv.z_index = 70
	cv.rotation = 0.0
	cv.scale = Vector2(1.08, 1.08)
	cv.position = local_mouse - cv.size * 0.5


func _update_targeting_arc() -> void:
	var show_arc: bool = _is_selecting_single_enemy_target() and combat_manager.state == GameEnums.CombatState.PLAYER_TURN
	targeting_line.visible = show_arc
	targeting_arrow.visible = show_arc
	if not show_arc:
		return

	var origin_global: Vector2 = hand_area.global_position + hand_area.size * 0.5
	if _selected_hand_index >= 0 and _selected_hand_index < _hand_views.size():
		var cv: CardView = _hand_views[_selected_hand_index]
		if is_instance_valid(cv):
			origin_global = cv.global_position + Vector2(cv.size.x * 0.5, 16.0)
	elif _selected_potion_index >= 0 and _selected_potion_index < potions_hbox.get_child_count():
		var p_node: Control = potions_hbox.get_child(_selected_potion_index) as Control
		if p_node != null:
			origin_global = p_node.global_position + p_node.size * 0.5

	var inv_xform: Transform2D = fx_layer.get_global_transform().affine_inverse()
	var p0: Vector2 = inv_xform * origin_global
	var p2: Vector2 = inv_xform * get_global_mouse_position()
	var p1: Vector2 = Vector2((p0.x + p2.x) * 0.5, minf(p0.y, p2.y) - 90.0)

	var pts: PackedVector2Array = PackedVector2Array()
	var segments: int = 18
	for s in segments + 1:
		var t: float = float(s) / float(segments)
		var omt: float = 1.0 - t
		pts.append(omt * omt * p0 + 2.0 * omt * t * p1 + t * t * p2)

	targeting_line.points = pts
	targeting_arrow.position = p2
	targeting_arrow.rotation = (p2 - pts[segments - 1]).angle()


func _find_enemy_under_point(global_pt: Vector2) -> int:
	for i in _enemy_views.size():
		var ev: EnemyView = _enemy_views[i]
		if ev.is_alive() and ev.get_global_rect().has_point(global_pt):
			return i
	return -1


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
		if hand_index < _hand_views.size():
			_hand_views[hand_index].play_unaffordable_shake()
		hint_label.text = "Insufficient Energy or Oath Charges to play that card."
		return

	var card: CardData = combat_manager.hand[hand_index]
	if card.target_type == GameEnums.TargetType.SINGLE_ENEMY:
		if _selected_hand_index == hand_index:
			_clear_card_selection()
			return
		_selected_potion_index = -1
		_selected_hand_index = hand_index
		hint_label.text = "Selected %s — Click a living enemy to target (Right-click or Esc to cancel)." % card.card_name
		_refresh_potions_ui()
		_refresh_hand_affordability()
		_refresh_all_enemy_target_buttons()
		_layout_hand_cards(true)
	else:
		_selected_hand_index = -1
		if combat_manager.play_card(hand_index, -1):
			hint_label.text = "Played %s." % card.card_name
		else:
			hint_label.text = "Cannot play %s right now." % card.card_name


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
	if _selected_hand_index == -1 and _selected_potion_index == -1 and _dragging_hand_index == -1:
		return
	_selected_hand_index = -1
	_selected_potion_index = -1
	_dragging_hand_index = -1
	hint_label.text = "Selection cancelled. Click or drag a card to act."
	_refresh_potions_ui()
	_refresh_hand_affordability()
	_refresh_all_enemy_target_buttons()
	_layout_hand_cards(true)


func _on_end_turn_pressed() -> void:
	AudioManager.play_sfx(&"ui_click")
	_selected_hand_index = -1
	_selected_potion_index = -1
	_dragging_hand_index = -1
	combat_manager.end_player_turn()


func _on_return_menu_pressed() -> void:
	SceneManager.change_scene(&"main_menu")


func _speed_scale() -> float:
	return maxf(1.0, SettingsManager.combat_speed)
