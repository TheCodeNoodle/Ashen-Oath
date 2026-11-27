extends Control
## Main Menu with Continue, New Run (with overwrite confirmation), Unlocks/Stats,
## Settings, and safe corrupted-save handling.

@onready var new_run_button: Button = %NewRunButton
@onready var continue_button: Button = %ContinueButton
@onready var unlocks_button: Button = %UnlocksButton
@onready var settings_button: Button = %SettingsButton
@onready var quit_button: Button = %QuitButton
@onready var status_label: Label = %StatusLabel

@onready var overwrite_confirm_overlay: CenterContainer = %OverwriteConfirmOverlay
@onready var confirm_overwrite_button: Button = %ConfirmOverwriteButton
@onready var cancel_overwrite_button: Button = %CancelOverwriteButton

@onready var unlocks_overlay: CenterContainer = %UnlocksOverlay
@onready var unlocks_body_label: Label = %UnlocksBodyLabel
@onready var close_unlocks_button: Button = %CloseUnlocksButton

@onready var settings_modal: Control = %SettingsModal


func _ready() -> void:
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

	var steam_note: String = "Steamworks Connected" if SteamManager.is_steam_active else "Offline / Standalone Mode"
	if has_save:
		status_label.text = "Saved run detected. Select Continue or start a New Run. (%s)" % steam_note
	else:
		status_label.text = "v%s — Ready. (%s)" % [str(ProjectSettings.get_setting("application/config/version", "1.0.0")), steam_note]


func _on_new_run_pressed() -> void:
	if SaveManager.has_saved_run():
		overwrite_confirm_overlay.visible = true
		confirm_overwrite_button.grab_focus()
	else:
		_start_fresh_run()


func _start_fresh_run() -> void:
	overwrite_confirm_overlay.visible = false
	SaveManager.delete_saved_run()
	GameState.start_new_run(&"default_oath")
	GameState.map_state = MapGenerator.generate_act_map(GameState.current_act, GameState.run_seed)
	SaveManager.save_run()
	_refresh_menu_state()
	SceneManager.change_scene(&"map")


func _on_continue_pressed() -> void:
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
		"Runs Completed: %d   |   Victories: %d   |   Best Act Reached: %d" % [
			int(meta.get("runs_completed", 0)),
			int(meta.get("runs_won", 0)),
			int(meta.get("best_act_reached", 1)),
		],
		"Discovered Cards: %d / 75" % (meta.get("discovered_cards", []) as Array).size(),
		"Discovered Relics: %d / 25" % (meta.get("discovered_relics", []) as Array).size(),
		"Discovered Oaths: %d / 4" % (meta.get("discovered_oaths", []) as Array).size(),
		"",
		"Achievements:",
	]
	var unlocked_ach: Array = meta.get("unlocked_achievements", [])
	for ach_id in SteamManager.ACHIEVEMENTS.keys():
		var info: Dictionary = SteamManager.ACHIEVEMENTS[ach_id]
		var mark: String = "[UNLOCKED]" if unlocked_ach.has(ach_id) else "[Locked]"
		lines.append("%s %s — %s" % [mark, str(info.get("name", ach_id)), str(info.get("description", ""))])

	unlocks_body_label.text = "\n".join(lines)
	unlocks_overlay.visible = true
	close_unlocks_button.grab_focus()


func _on_settings_pressed() -> void:
	settings_modal.call("open_settings")


func _on_quit_pressed() -> void:
	SceneManager.quit_game()
