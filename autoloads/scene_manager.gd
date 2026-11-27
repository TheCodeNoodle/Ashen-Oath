extends Node
## Centralized scene transition and registry manager (Autoload: SceneManager).
## Keeps scene paths in one place and provides fade transitions.

signal scene_changing(scene_key: StringName)
signal scene_changed(scene_key: StringName)

const SCENES: Dictionary = {
	&"main_menu": "res://scenes/main_menu/main_menu.tscn",
	&"map": "res://scenes/map/map_scene.tscn",
	&"combat": "res://scenes/combat/combat_scene.tscn",
	&"rest": "res://scenes/rest/rest_scene.tscn",
	&"shop": "res://scenes/shop/shop_scene.tscn",
	&"event": "res://scenes/event/event_scene.tscn",
	&"treasure": "res://scenes/treasure/treasure_scene.tscn",
}

var current_scene_key: StringName = &"main_menu"
var _is_transitioning: bool = false
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect


func _ready() -> void:
	_setup_fade_overlay()


func has_scene(scene_key: StringName) -> bool:
	if not SCENES.has(scene_key):
		return false
	var path: String = SCENES[scene_key]
	return ResourceLoader.exists(path)


func change_scene(scene_key: StringName, fade_duration: float = -1.0) -> bool:
	if _is_transitioning:
		push_warning("SceneManager: Transition already in progress; ignoring request for '%s'." % scene_key)
		return false

	if not SCENES.has(scene_key):
		push_error("SceneManager: Unknown scene key '%s'." % scene_key)
		return false

	var path: String = SCENES[scene_key]
	if not ResourceLoader.exists(path):
		push_error("SceneManager: Scene file does not exist at '%s'." % path)
		return false

	var effective_fade: float = fade_duration
	if effective_fade < 0.0:
		effective_fade = SettingsManager.get_transition_duration(0.2) if Engine.get_main_loop() != null else 0.2

	_transition_to_scene(scene_key, path, effective_fade)
	return true


func quit_game() -> void:
	get_tree().quit()


func _setup_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.05, 0.04, 0.06, 0.0)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)


func _transition_to_scene(scene_key: StringName, path: String, fade_duration: float) -> void:
	_is_transitioning = true
	scene_changing.emit(scene_key)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP

	if fade_duration > 0.0:
		var fade_out: Tween = create_tween()
		fade_out.tween_property(_fade_rect, "color:a", 1.0, fade_duration)
		await fade_out.finished

	var err: Error = get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("SceneManager: Failed to load scene '%s' (Error %d)." % [path, err])
		_fade_rect.color.a = 0.0
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_is_transitioning = false
		return

	await get_tree().process_frame
	current_scene_key = scene_key

	if fade_duration > 0.0:
		var fade_in: Tween = create_tween()
		fade_in.tween_property(_fade_rect, "color:a", 0.0, fade_duration)
		await fade_in.finished

	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false
	scene_changed.emit(scene_key)
