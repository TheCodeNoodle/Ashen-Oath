extends Node
## Global Pause Menu & Abandon Run Confirmation controller (Autoload: PauseManager).
## Listens for Esc (ui_cancel) during gameplay scenes, pauses the SceneTree cleanly,
## and provides Resume, Settings, Abandon Run (with confirmation), Save & Menu, and Quit.

const SETTINGS_MODAL_SCENE: PackedScene = preload("res://scenes/ui/settings_modal.tscn")

var _canvas: CanvasLayer
var _pause_panel: Control
var _confirm_panel: Control
var _settings_modal: Control
var _resume_btn: Button
var _confirm_abandon_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_pause_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	var current_scene: Node = get_tree().current_scene
	if current_scene == null or current_scene.name == "MainMenu":
		return
	if _settings_modal != null and _settings_modal.visible:
		_settings_modal.visible = false
		_resume_btn.grab_focus()
		get_viewport().set_input_as_handled()
		return
	if _confirm_panel.visible:
		_confirm_panel.visible = false
		_resume_btn.grab_focus()
		get_viewport().set_input_as_handled()
		return

	toggle_pause()
	get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	if is_paused():
		resume_game()
	else:
		pause_game()


func is_paused() -> bool:
	return _canvas.visible


func pause_game() -> void:
	_canvas.visible = true
	_pause_panel.visible = true
	_confirm_panel.visible = false
	_settings_modal.visible = false
	get_tree().paused = true
	_resume_btn.grab_focus()


func resume_game() -> void:
	_canvas.visible = false
	_confirm_panel.visible = false
	_settings_modal.visible = false
	get_tree().paused = false


func _build_pause_ui() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 90
	_canvas.visible = false
	_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_canvas)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.0, 0.0, 0.0, 0.65)
	_canvas.add_child(dimmer)

	# Main Pause Center
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 380)
	center.add_child(panel)
	_pause_panel = panel

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	vbox.add_child(title)

	_resume_btn = _make_btn("Resume", resume_game, vbox)
	_make_btn("Settings", func() -> void:
		_pause_panel.visible = false
		_settings_modal.call("open_settings")
	, vbox)
	_make_btn("Abandon Run", func() -> void:
		_confirm_panel.visible = true
		_confirm_abandon_btn.grab_focus()
	, vbox)
	_make_btn("Save & Main Menu", func() -> void:
		if GameState.in_run:
			SaveManager.save_run()
		resume_game()
		SceneManager.change_scene(&"main_menu")
	, vbox)
	_make_btn("Quit to Desktop", func() -> void:
		if GameState.in_run:
			SaveManager.save_run()
		SceneManager.quit_game()
	, vbox)

	# Abandon Confirmation Overlay
	var confirm_center := CenterContainer.new()
	confirm_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_center.visible = false
	_canvas.add_child(confirm_center)
	_confirm_panel = confirm_center

	var c_panel := PanelContainer.new()
	c_panel.custom_minimum_size = Vector2(460, 220)
	confirm_center.add_child(c_panel)

	var c_margin := MarginContainer.new()
	c_margin.add_theme_constant_override("margin_left", 24)
	c_margin.add_theme_constant_override("margin_top", 24)
	c_margin.add_theme_constant_override("margin_right", 24)
	c_margin.add_theme_constant_override("margin_bottom", 24)
	c_panel.add_child(c_margin)

	var c_vbox := VBoxContainer.new()
	c_vbox.add_theme_constant_override("separation", 16)
	c_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	c_margin.add_child(c_vbox)

	var c_lbl := Label.new()
	c_lbl.text = "Abandon Current Run?\nAll progress in this run will be permanently lost."
	c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c_vbox.add_child(c_lbl)

	var c_row := HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 16)
	c_row.alignment = BoxContainer.ALIGNMENT_CENTER
	c_vbox.add_child(c_row)

	_confirm_abandon_btn = _make_btn("Confirm Abandon", func() -> void:
		GameState.end_run(false)
		SaveManager.delete_saved_run()
		resume_game()
		SceneManager.change_scene(&"main_menu")
	, c_row)
	_make_btn("Cancel", func() -> void:
		_confirm_panel.visible = false
		_resume_btn.grab_focus()
	, c_row)

	# Settings Modal
	_settings_modal = SETTINGS_MODAL_SCENE.instantiate()
	_settings_modal.visible = false
	_settings_modal.connect("closed", func() -> void:
		_pause_panel.visible = true
		_resume_btn.grab_focus()
	)
	_canvas.add_child(_settings_modal)


func _make_btn(text: String, cb: Callable, parent: Node) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(180, 42)
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
