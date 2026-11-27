extends Control
## Reusable Settings panel for 5-bus Audio, Display, VSync, and Combat Speed.

signal closed

@onready var master_slider: HSlider = %MasterSlider
@onready var master_value_label: Label = %MasterValueLabel
@onready var music_slider: HSlider = %MusicSlider
@onready var music_value_label: Label = %MusicValueLabel
@onready var combat_sfx_slider: HSlider = %CombatSFXSlider
@onready var combat_sfx_value_label: Label = %CombatSFXValueLabel
@onready var ui_sfx_slider: HSlider = %UISFXSlider
@onready var ui_sfx_value_label: Label = %UISFXValueLabel
@onready var ambience_slider: HSlider = %AmbienceSlider
@onready var ambience_value_label: Label = %AmbienceValueLabel

@onready var fullscreen_check: CheckBox = %FullscreenCheck
@onready var resolution_option: OptionButton = %ResolutionOption
@onready var vsync_check: CheckBox = %VSyncCheck
@onready var speed_option: OptionButton = %SpeedOption

@onready var apply_button: Button = %ApplyButton
@onready var close_button: Button = %CloseButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_populate_options()
	_sync_from_settings_manager()

	master_slider.value_changed.connect(func(v: float) -> void:
		master_value_label.text = "%d%%" % int(round(v * 100.0))
	)
	music_slider.value_changed.connect(func(v: float) -> void:
		music_value_label.text = "%d%%" % int(round(v * 100.0))
	)
	combat_sfx_slider.value_changed.connect(func(v: float) -> void:
		combat_sfx_value_label.text = "%d%%" % int(round(v * 100.0))
	)
	ui_sfx_slider.value_changed.connect(func(v: float) -> void:
		ui_sfx_value_label.text = "%d%%" % int(round(v * 100.0))
	)
	ambience_slider.value_changed.connect(func(v: float) -> void:
		ambience_value_label.text = "%d%%" % int(round(v * 100.0))
	)
	fullscreen_check.toggled.connect(func(is_full: bool) -> void:
		resolution_option.disabled = is_full
	)

	apply_button.pressed.connect(_on_apply_pressed)
	close_button.pressed.connect(_on_close_pressed)


func open_settings() -> void:
	_sync_from_settings_manager()
	visible = true
	apply_button.grab_focus()


func _populate_options() -> void:
	resolution_option.clear()
	for res in SettingsManager.AVAILABLE_RESOLUTIONS:
		resolution_option.add_item("%dx%d" % [res.x, res.y])

	speed_option.clear()
	for spd in SettingsManager.COMBAT_SPEED_OPTIONS:
		speed_option.add_item("%.1fx" % spd)


func _sync_from_settings_manager() -> void:
	master_slider.value = SettingsManager.master_volume
	master_value_label.text = "%d%%" % int(round(SettingsManager.master_volume * 100.0))
	music_slider.value = SettingsManager.music_volume
	music_value_label.text = "%d%%" % int(round(SettingsManager.music_volume * 100.0))
	combat_sfx_slider.value = SettingsManager.combat_sfx_volume
	combat_sfx_value_label.text = "%d%%" % int(round(SettingsManager.combat_sfx_volume * 100.0))
	ui_sfx_slider.value = SettingsManager.ui_sfx_volume
	ui_sfx_value_label.text = "%d%%" % int(round(SettingsManager.ui_sfx_volume * 100.0))
	ambience_slider.value = SettingsManager.ambience_volume
	ambience_value_label.text = "%d%%" % int(round(SettingsManager.ambience_volume * 100.0))

	fullscreen_check.button_pressed = SettingsManager.fullscreen
	vsync_check.button_pressed = SettingsManager.vsync

	var res_idx: int = SettingsManager.AVAILABLE_RESOLUTIONS.find(SettingsManager.resolution)
	resolution_option.select(res_idx if res_idx != -1 else 2)
	resolution_option.disabled = SettingsManager.fullscreen

	var spd_idx: int = SettingsManager.COMBAT_SPEED_OPTIONS.find(SettingsManager.combat_speed)
	speed_option.select(spd_idx if spd_idx != -1 else 0)


func _on_apply_pressed() -> void:
	SettingsManager.master_volume = float(master_slider.value)
	SettingsManager.music_volume = float(music_slider.value)
	SettingsManager.combat_sfx_volume = float(combat_sfx_slider.value)
	SettingsManager.ui_sfx_volume = float(ui_sfx_slider.value)
	SettingsManager.ambience_volume = float(ambience_slider.value)
	SettingsManager.fullscreen = fullscreen_check.button_pressed
	SettingsManager.vsync = vsync_check.button_pressed

	var res_idx: int = clampi(resolution_option.selected, 0, SettingsManager.AVAILABLE_RESOLUTIONS.size() - 1)
	SettingsManager.resolution = SettingsManager.AVAILABLE_RESOLUTIONS[res_idx]

	var spd_idx: int = clampi(speed_option.selected, 0, SettingsManager.COMBAT_SPEED_OPTIONS.size() - 1)
	SettingsManager.combat_speed = SettingsManager.COMBAT_SPEED_OPTIONS[spd_idx]

	SettingsManager.apply_settings(true)
	AudioManager.play_sfx(&"ui_click")


func _on_close_pressed() -> void:
	AudioManager.play_sfx(&"ui_click")
	visible = false
	closed.emit()
