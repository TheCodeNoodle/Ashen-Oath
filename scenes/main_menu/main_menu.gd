extends Control
## Main Menu with atmospheric dark fantasy presentation, Continue, New Run
## (with overwrite confirmation), Unlocks/Stats, Settings, and safe corrupted-save handling.

@onready var new_run_button: Button = %NewRunButton
@onready var continue_button: Button = %ContinueButton
@onready var unlocks_button: Button = %UnlocksButton
@onready var settings_button: Button = %SettingsButton
@onready var quit_button: Button = %QuitButton
@onready var status_label: Label = %StatusLabel
@onready var crest_diamond: PanelContainer = %CrestDiamond
@onready var title_label: Label = %TitleLabel
@onready var environment_stage: EnvironmentStage = %EnvironmentStage

@onready var overwrite_confirm_overlay: Control = %OverwriteConfirmOverlay
@onready var confirm_panel: PanelContainer = %ConfirmPanel
@onready var confirm_overwrite_button: Button = %ConfirmOverwriteButton
@onready var cancel_overwrite_button: Button = %CancelOverwriteButton

@onready var unlocks_overlay: Control = %UnlocksOverlay
@onready var unlocks_panel: PanelContainer = %UnlocksPanel
@onready var unlocks_body_label: RichTextLabel = %UnlocksBodyLabel
@onready var close_unlocks_button: Button = %CloseUnlocksButton

@onready var settings_modal: Control = %SettingsModal

var _base_button_texts: Dictionary = {}


func _ready() -> void:
	_apply_visual_styling()
	_wire_button_animations()

	new_run_button.pressed.connect(_on_new_run_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	unlocks_button.pressed.connect(_on_unlocks_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

	confirm_overwrite_button.pressed.connect(_start_fresh_run)
	cancel_overwrite_button.pressed.connect(func() -> void:
		overwrite_confirm_overlay.visible = false
		new_run_button.grab_focus()
	)
	close_unlocks_button.pressed.connect(func() -> void:
		unlocks_overlay.visible = false
		unlocks_button.grab_focus()
	)
	settings_modal.connect("closed", func() -> void:
		settings_button.grab_focus()
	)

	_refresh_menu_state()
	if not continue_button.disabled:
		continue_button.grab_focus()
	else:
		new_run_button.grab_focus()

	_play_intro_entrance()


func _apply_visual_styling() -> void:
	crest_diamond.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.ACCENT_BURGUNDY, DesignTokens.BORDER_GOLD, 2, 2)
	)
	confirm_panel.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.BG_ELEVATED, DesignTokens.BORDER_GOLD, 2, 3)
	)
	unlocks_panel.add_theme_stylebox_override(
		"panel",
		DesignTokens.make_panel_style(DesignTokens.BG_ELEVATED, DesignTokens.BORDER_BRONZE, 2, 3)
	)
	confirm_overwrite_button.add_theme_stylebox_override(
		"normal",
		DesignTokens.make_button_style(DesignTokens.ACCENT_BURGUNDY, DesignTokens.BORDER_GOLD, 2)
	)
	confirm_overwrite_button.add_theme_stylebox_override(
		"hover",
		DesignTokens.make_button_style(DesignTokens.ACCENT_CRIMSON, DesignTokens.ACCENT_GOLD, 2)
	)


func _wire_button_animations() -> void:
	var nav_buttons: Array[Button] = [
		continue_button,
		new_run_button,
		unlocks_button,
		settings_button,
		quit_button,
	]
	for btn in nav_buttons:
		_base_button_texts[btn] = btn.text
		btn.text = "   " + btn.text
		btn.mouse_entered.connect(_on_nav_button_active.bind(btn, true))
		btn.mouse_exited.connect(_on_nav_button_active.bind(btn, false))
		btn.focus_entered.connect(_on_nav_button_active.bind(btn, true))
		btn.focus_exited.connect(_on_nav_button_active.bind(btn, false))


func _on_nav_button_active(btn: Button, active: bool) -> void:
	if btn.disabled:
		return
	if active:
		AudioManager.play_sfx(&"ui_hover")
	var base_label: String = str(_base_button_texts.get(btn, btn.text.strip_edges()))
	btn.text = (" ◆  " + base_label) if active else ("   " + base_label)
	var target_color: Color = DesignTokens.ACCENT_GOLD if active else DesignTokens.TEXT_PARCHMENT
	btn.add_theme_color_override("font_color", target_color)


func _play_intro_entrance() -> void:
	title_label.modulate = Color(1, 1, 1, 0.72)
	var tw: Tween = create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(title_label, "modulate:a", 1.0, 0.22)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if overwrite_confirm_overlay.visible:
			overwrite_confirm_overlay.visible = false
			new_run_button.grab_focus()
		elif unlocks_overlay.visible:
			unlocks_overlay.visible = false
			unlocks_button.grab_focus()
		elif settings_modal.visible:
			settings_modal.visible = false
			settings_button.grab_focus()


func _refresh_menu_state() -> void:
	var has_save: bool = SaveManager.has_saved_run()
	continue_button.disabled = not has_save

	# Highlight the primary call to action with burgundy + antique gold trim
	var primary_btn: Button = continue_button if has_save else new_run_button
	var secondary_btn: Button = new_run_button if has_save else continue_button
	primary_btn.add_theme_stylebox_override(
		"normal",
		DesignTokens.make_button_style(DesignTokens.ACCENT_BURGUNDY, DesignTokens.BORDER_GOLD, 2)
	)
	primary_btn.add_theme_stylebox_override(
		"hover",
		DesignTokens.make_button_style(DesignTokens.ACCENT_CRIMSON, DesignTokens.ACCENT_GOLD, 2)
	)
	secondary_btn.remove_theme_stylebox_override("normal")
	secondary_btn.remove_theme_stylebox_override("hover")

	if continue_button.disabled:
		continue_button.text = "   " + str(_base_button_texts.get(continue_button, "Continue"))
		continue_button.remove_theme_color_override("font_color")

	var steam_note: String = "Steamworks Connected" if SteamManager.is_steam_active else "Standalone Mode"
	if has_save:
		status_label.text = "Saved expedition detected  ·  %s" % steam_note
	else:
		status_label.text = "v%s  ·  %s" % [str(ProjectSettings.get_setting("application/config/version", "1.0.0")), steam_note]


func _on_new_run_pressed() -> void:
	AudioManager.play_sfx(&"ui_click")
	if SaveManager.has_saved_run():
		overwrite_confirm_overlay.visible = true
		confirm_overwrite_button.grab_focus()
	else:
		_start_fresh_run()


func _start_fresh_run() -> void:
	AudioManager.play_sfx(&"ui_click")
	overwrite_confirm_overlay.visible = false
	SaveManager.delete_saved_run()
	GameState.start_new_run(&"default_oath")
	GameState.map_state = MapGenerator.generate_act_map(GameState.current_act, GameState.run_seed)
	SaveManager.save_run()
	_refresh_menu_state()
	SceneManager.change_scene(&"map")


func _on_continue_pressed() -> void:
	AudioManager.play_sfx(&"ui_click")
	var err: Error = SaveManager.load_run()
	if err != OK:
		status_label.text = "Saved run file is corrupted or invalid (Error %d). Please start a New Run." % err
		continue_button.disabled = true
		new_run_button.grab_focus()
		return

	var target_scene: StringName = GameState.get_resume_scene_key()
	if SceneManager.has_scene(target_scene):
		SceneManager.change_scene(target_scene)
	else:
		status_label.text = "Loaded run, but target scene '%s' is missing." % target_scene


func _on_unlocks_pressed() -> void:
	var meta: Dictionary = SaveManager.get_meta_progress()
	var lines: Array[String] = [
		"[color=#C8A45D]EXPEDITION RECORDS[/color]",
		"Runs Completed: [b]%d[/b]   |   Victories: [b]%d[/b]   |   Best Act Reached: [b]%d[/b]" % [
			int(meta.get("runs_completed", 0)),
			int(meta.get("runs_won", 0)),
			int(meta.get("best_act_reached", 1)),
		],
		"Discovered Cards: [b]%d / 75[/b]   |   Relics: [b]%d / 25[/b]   |   Oaths: [b]%d / 4[/b]" % [
			(meta.get("discovered_cards", []) as Array).size(),
			(meta.get("discovered_relics", []) as Array).size(),
			(meta.get("discovered_oaths", []) as Array).size(),
		],
		"",
		"[color=#C8A45D]ACHIEVEMENTS[/color]",
	]
	var unlocked_ach: Array = meta.get("unlocked_achievements", [])
	for ach_id in SteamManager.ACHIEVEMENTS.keys():
		var info: Dictionary = SteamManager.ACHIEVEMENTS[ach_id]
		var unlocked: bool = unlocked_ach.has(ach_id)
		var badge: String = "[color=#C8A45D][UNLOCKED][/color]" if unlocked else "[color=#6E655E][Locked][/color]"
		var line_color: String = "#E6D9BE" if unlocked else "#8E847A"
		lines.append("%s [color=%s][b]%s[/b] — %s[/color]" % [
			badge,
			line_color,
			str(info.get("name", ach_id)),
			str(info.get("description", "")),
		])

	unlocks_body_label.text = "\n".join(lines)
	unlocks_overlay.visible = true
	close_unlocks_button.grab_focus()


func _on_settings_pressed() -> void:
	AudioManager.play_sfx(&"ui_click")
	settings_modal.call("open_settings")


func _on_quit_pressed() -> void:
	AudioManager.play_sfx(&"ui_click")
	SceneManager.quit_game()
