extends Control
## Basic Main Menu using placeholder Control visuals.
## Supports keyboard navigation and mouse input.

@onready var new_run_button: Button = %NewRunButton
@onready var continue_button: Button = %ContinueButton
@onready var quit_button: Button = %QuitButton
@onready var status_label: Label = %StatusLabel


func _ready() -> void:
	new_run_button.pressed.connect(_on_new_run_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

	_refresh_menu_state()
	new_run_button.grab_focus()


func _refresh_menu_state() -> void:
	var has_save: bool = SaveManager.has_saved_run()
	continue_button.disabled = not has_save

	if has_save:
		status_label.text = "Saved run detected. Select Continue or start a New Run."
	else:
		status_label.text = "Architecture prototype ready. No saved run found."


func _on_new_run_pressed() -> void:
	GameState.start_new_run(&"default_oath")
	SaveManager.save_run()
	_refresh_menu_state()

	if SceneManager.has_scene(&"combat"):
		SceneManager.change_scene(&"combat")
	else:
		status_label.text = "New run started, but Combat scene is missing."


func _on_continue_pressed() -> void:
	var err: Error = SaveManager.load_run()
	if err != OK:
		status_label.text = "Failed to load saved run (Error %d)." % err
		_refresh_menu_state()
		return

	if SceneManager.has_scene(&"combat"):
		SceneManager.change_scene(&"combat")
	else:
		status_label.text = "Loaded run, but Combat scene is missing."


func _on_quit_pressed() -> void:
	SceneManager.quit_game()
