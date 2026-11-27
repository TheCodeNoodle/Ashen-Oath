extends Control
## Branching Act Map scene.
## Renders the procedurally generated node graph, enforces connected/non-revisit traversal,
## and routes the player to Combat, Elite, Boss, Rest, Shop, Event, or Treasure scenes.

@onready var act_title_label: Label = %ActTitleLabel
@onready var hp_label: Label = %HPLabel
@onready var gold_label: Label = %GoldLabel
@onready var relics_label: Label = %RelicsLabel
@onready var oaths_label: Label = %OathsLabel
@onready var deck_button: Button = %DeckButton
@onready var menu_button: Button = %MenuButton
@onready var status_hint_label: Label = %StatusHintLabel

@onready var graph_area: Control = %GraphArea
@onready var lines_layer: Control = %LinesLayer
@onready var nodes_layer: Control = %NodesLayer

@onready var deck_modal: CenterContainer = %DeckModal
@onready var deck_title_label: Label = %DeckTitleLabel
@onready var deck_list_vbox: VBoxContainer = %DeckListVBox
@onready var close_deck_button: Button = %CloseDeckButton


func _ready() -> void:
	menu_button.pressed.connect(_on_save_and_menu_pressed)
	deck_button.pressed.connect(_open_deck_modal)
	close_deck_button.pressed.connect(func() -> void: deck_modal.visible = false)
	deck_modal.visible = false

	if not GameState.in_run:
		GameState.start_new_run()

	if GameState.map_state.is_empty():
		GameState.map_state = MapGenerator.generate_act_map(GameState.current_act, GameState.run_seed)
		SaveManager.save_run()

	_refresh_hud()
	# Defer layout so GraphArea has resolved its rect size.
	await get_tree().process_frame
	_render_map()


func _refresh_hud() -> void:
	act_title_label.text = GameState.get_act_title()
	hp_label.text = "HP: %d / %d" % [GameState.current_hp, GameState.max_hp]
	gold_label.text = "Gold: %d" % GameState.gold

	var relic_names: Array[String] = []
	var relic_tips: Array[String] = []
	for r in GameState.relics:
		if r != null:
			relic_names.append(r.relic_name)
			relic_tips.append(TooltipHelper.build_relic_tooltip(r))
	relics_label.mouse_filter = Control.MOUSE_FILTER_PASS
	relics_label.text = "Relics: None" if relic_names.is_empty() else "Relics: %s" % ", ".join(relic_names)
	relics_label.tooltip_text = "No Relics equipped." if relic_tips.is_empty() else "\n\n".join(relic_tips)

	var oath_names: Array[String] = []
	var oath_tips: Array[String] = []
	for o in GameState.active_oaths:
		if o != null:
			oath_names.append(o.oath_name)
			oath_tips.append(TooltipHelper.build_oath_tooltip(o))
	oaths_label.mouse_filter = Control.MOUSE_FILTER_PASS
	oaths_label.text = (
		"Oaths (%d/%d): None" % [0, GameState.MAX_OATHS]
		if oath_names.is_empty()
		else "Oaths (%d/%d): %s" % [oath_names.size(), GameState.MAX_OATHS, ", ".join(oath_names)]
	)
	oaths_label.tooltip_text = "No active Oaths." if oath_tips.is_empty() else "\n\n".join(oath_tips)
	deck_button.text = "Deck (%d)" % GameState.master_deck.size()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and deck_modal.visible:
		deck_modal.visible = false
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_D:
		if deck_modal.visible:
			deck_modal.visible = false
		else:
			_open_deck_modal()
		get_viewport().set_input_as_handled()


func _render_map() -> void:
	for child in lines_layer.get_children():
		child.queue_free()
	for child in nodes_layer.get_children():
		child.queue_free()

	var map_state: Dictionary = GameState.map_state
	var nodes: Dictionary = map_state.get("nodes", {})
	var rows: int = int(map_state.get("rows", MapGenerator.ROWS_PER_ACT))
	var cols: int = int(map_state.get("columns", MapGenerator.COLUMNS))
	var visited: Array = map_state.get("visited_node_ids", [])
	var current_id: String = str(map_state.get("current_node_id", ""))
	var selectable: Array[String] = MapGenerator.get_selectable_node_ids(map_state)

	var area_size: Vector2 = graph_area.size
	if area_size.x < 100.0 or area_size.y < 100.0:
		area_size = Vector2(1400, 760)

	var btn_size := Vector2(140, 58)
	var pad_x: float = 140.0
	var pad_y: float = 54.0
	var usable_w: float = maxf(200.0, area_size.x - pad_x * 2.0)
	var usable_h: float = maxf(200.0, area_size.y - pad_y * 2.0)

	var centers: Dictionary = {}
	for nid in nodes.keys():
		var nd: Dictionary = nodes[nid]
		var r: int = int(nd["row"])
		var c: int = int(nd["col"])
		var t_x: float = 0.5 if int(nd["type"]) == GameEnums.MapNodeType.BOSS else (float(c) / float(maxi(1, cols - 1)))
		# Bottom-to-top: Row 0 at bottom, Boss row at top.
		var t_y: float = 1.0 - (float(r) / float(maxi(1, rows - 1)))
		var pos := Vector2(pad_x + t_x * usable_w, pad_y + t_y * usable_h)
		centers[nid] = pos

	# Draw edges first
	for nid in nodes.keys():
		var nd: Dictionary = nodes[nid]
		var from_pos: Vector2 = centers[nid]
		for next_id in nd.get("next_ids", []):
			if not centers.has(next_id):
				continue
			var to_pos: Vector2 = centers[next_id]
			var line := Line2D.new()
			line.width = 3.0
			var is_active_edge: bool = (str(nid) == current_id and selectable.has(str(next_id)))
			line.default_color = Color(0.95, 0.78, 0.38, 0.95) if is_active_edge else Color(0.45, 0.42, 0.52, 0.65)
			line.add_point(from_pos)
			line.add_point(to_pos)
			lines_layer.add_child(line)

	# Draw node buttons
	var first_selectable_btn: Button = null
	var ordered_ids: Array = nodes.keys()
	ordered_ids.sort()
	for nid in ordered_ids:
		var nd: Dictionary = nodes[nid]
		var node_type: int = int(nd["type"])
		var is_visited: bool = visited.has(nid)
		var is_current: bool = (str(nid) == current_id)
		var is_selectable: bool = selectable.has(str(nid))

		var btn := Button.new()
		btn.size = btn_size
		btn.position = centers[nid] - btn_size * 0.5
		var type_label: String = MapGenerator.get_node_type_name(node_type)

		if is_current:
			btn.text = "%s\n[CURRENT]" % type_label
		elif is_visited:
			btn.text = "%s\n[Visited]" % type_label
		elif is_selectable:
			btn.text = "%s\n[Enter]" % type_label
		else:
			btn.text = type_label

		btn.disabled = not is_selectable
		btn.modulate = _node_color(node_type, is_selectable, is_visited, is_current)
		if is_selectable:
			btn.pressed.connect(_on_node_selected.bind(str(nid), node_type, int(nd["row"])))
			if first_selectable_btn == null:
				first_selectable_btn = btn

		nodes_layer.add_child(btn)

	if first_selectable_btn != null:
		first_selectable_btn.grab_focus()
		status_hint_label.text = "Select a highlighted connected node to advance (Floor %d)." % (GameState.current_floor + 1)
	else:
		status_hint_label.text = "No available nodes on this map."


func _node_color(node_type: int, is_selectable: bool, is_visited: bool, is_current: bool) -> Color:
	if is_current:
		return Color(0.95, 0.85, 0.45, 1.0)
	if is_visited:
		return Color(0.38, 0.38, 0.42, 0.65)

	var base := Color(0.82, 0.82, 0.88, 1.0)
	match node_type:
		GameEnums.MapNodeType.NORMAL_COMBAT:
			base = Color(0.88, 0.52, 0.52, 1.0)
		GameEnums.MapNodeType.ELITE_COMBAT:
			base = Color(0.96, 0.38, 0.28, 1.0)
		GameEnums.MapNodeType.BOSS:
			base = Color(0.95, 0.25, 0.55, 1.0)
		GameEnums.MapNodeType.REST_SITE:
			base = Color(0.45, 0.85, 0.58, 1.0)
		GameEnums.MapNodeType.SHOP:
			base = Color(0.95, 0.84, 0.35, 1.0)
		GameEnums.MapNodeType.EVENT:
			base = Color(0.55, 0.72, 0.96, 1.0)
		GameEnums.MapNodeType.TREASURE:
			base = Color(0.98, 0.68, 0.28, 1.0)

	return base if is_selectable else base * Color(0.6, 0.6, 0.65, 0.8)


func _on_node_selected(node_id: String, node_type: int, row: int) -> void:
	AudioManager.play_sfx(&"map_node_select")
	GameState.enter_map_node(node_id, node_type, row)
	SaveManager.save_run()

	match node_type:
		GameEnums.MapNodeType.NORMAL_COMBAT, GameEnums.MapNodeType.ELITE_COMBAT, GameEnums.MapNodeType.BOSS:
			SceneManager.change_scene(&"combat")
		GameEnums.MapNodeType.REST_SITE:
			SceneManager.change_scene(&"rest")
		GameEnums.MapNodeType.SHOP:
			SceneManager.change_scene(&"shop")
		GameEnums.MapNodeType.EVENT:
			SceneManager.change_scene(&"event")
		GameEnums.MapNodeType.TREASURE:
			SceneManager.change_scene(&"treasure")


func _open_deck_modal() -> void:
	for child in deck_list_vbox.get_children():
		child.queue_free()

	deck_title_label.text = "Master Deck (%d cards)" % GameState.master_deck.size()
	for card in GameState.master_deck:
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		lbl.text = "[%d E] %s — %s" % [card.cost, card.card_name, card.description]
		lbl.tooltip_text = TooltipHelper.build_card_tooltip(card)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		deck_list_vbox.add_child(lbl)

	deck_modal.visible = true


func _on_save_and_menu_pressed() -> void:
	SaveManager.save_run()
	SceneManager.change_scene(&"main_menu")
