extends Node
## Manages Audio, Display, VSync, and Combat Speed settings (Autoload: SettingsManager).
## Persists via SaveManager to user://settings.cfg and applies cleanly on startup.

signal settings_changed

const AVAILABLE_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]

const COMBAT_SPEED_OPTIONS: Array[float] = [1.0, 1.5, 2.0]

var master_volume: float = 0.85
var music_volume: float = 0.80
var sfx_volume: float = 1.0
var combat_sfx_volume: float = 0.85
var ui_sfx_volume: float = 0.85
var ambience_volume: float = 0.75
var fullscreen: bool = false
var resolution: Vector2i = Vector2i(1920, 1080)
var vsync: bool = true
var combat_speed: float = 1.0


func _ready() -> void:
	load_and_apply()


func load_and_apply() -> void:
	var data: Dictionary = SaveManager.load_settings()
	var audio: Dictionary = data.get("audio", {})
	var display: Dictionary = data.get("display", {})
	var gameplay: Dictionary = data.get("gameplay", {})

	master_volume = clampf(float(audio.get("master_volume", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(audio.get("music_volume", 0.80)), 0.0, 1.0)
	sfx_volume = clampf(float(audio.get("sfx_volume", 1.0)), 0.0, 1.0)
	combat_sfx_volume = clampf(float(audio.get("combat_sfx_volume", 0.85)), 0.0, 1.0)
	ui_sfx_volume = clampf(float(audio.get("ui_sfx_volume", 0.85)), 0.0, 1.0)
	ambience_volume = clampf(float(audio.get("ambience_volume", 0.75)), 0.0, 1.0)

	fullscreen = bool(display.get("fullscreen", false))
	var res_w: int = clampi(int(display.get("width", 1920)), 800, 7680)
	var res_h: int = clampi(int(display.get("height", 1080)), 600, 4320)
	resolution = Vector2i(res_w, res_h)
	vsync = bool(display.get("vsync", true))

	var loaded_speed: float = float(gameplay.get("combat_speed", 1.0))
	combat_speed = loaded_speed if COMBAT_SPEED_OPTIONS.has(loaded_speed) else 1.0

	apply_settings(false)


func apply_settings(save_to_disk: bool = true) -> void:
	_apply_audio_bus(&"Master", master_volume)
	_apply_audio_bus(&"Music", music_volume)
	_apply_audio_bus(&"SFX", sfx_volume)
	_apply_audio_bus(&"CombatSFX", combat_sfx_volume)
	_apply_audio_bus(&"UISFX", ui_sfx_volume)
	_apply_audio_bus(&"Ambience", ambience_volume)
	_apply_display_settings()

	if save_to_disk:
		SaveManager.save_settings(to_dict())

	settings_changed.emit()


func cycle_combat_speed() -> float:
	var idx: int = COMBAT_SPEED_OPTIONS.find(combat_speed)
	var next_idx: int = (idx + 1) % COMBAT_SPEED_OPTIONS.size()
	combat_speed = COMBAT_SPEED_OPTIONS[next_idx]
	apply_settings(true)
	return combat_speed


func get_transition_duration(base_duration: float = 0.2) -> float:
	return base_duration / maxf(1.0, combat_speed)


func to_dict() -> Dictionary:
	return {
		"audio": {
			"master_volume": master_volume,
			"music_volume": music_volume,
			"sfx_volume": sfx_volume,
			"combat_sfx_volume": combat_sfx_volume,
			"ui_sfx_volume": ui_sfx_volume,
			"ambience_volume": ambience_volume,
		},
		"display": {
			"fullscreen": fullscreen,
			"width": resolution.x,
			"height": resolution.y,
			"vsync": vsync,
		},
		"gameplay": {
			"combat_speed": combat_speed,
		},
	}


func _apply_audio_bus(bus_name: StringName, linear_vol: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped: float = clampf(linear_vol, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	if clamped > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))


func _apply_display_settings() -> void:
	# Skip OS window manipulation in headless mode (e.g., automated tests / CI).
	if DisplayServer.get_name() == "headless":
		return

	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)

	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(resolution)
		var screen_id: int = DisplayServer.window_get_current_screen()
		var usable_rect: Rect2i = DisplayServer.screen_get_usable_rect(screen_id)
		var target_pos: Vector2i = usable_rect.position + (usable_rect.size - resolution) / 2
		DisplayServer.window_set_position(Vector2i(maxi(0, target_pos.x), maxi(0, target_pos.y)))
