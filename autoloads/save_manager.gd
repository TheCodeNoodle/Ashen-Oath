extends Node
## Handles run autosaving, loading, and user settings persistence (Autoload: SaveManager).
## Uses resource IDs in JSON rather than object references for version-safe saves.

signal run_saved
signal run_loaded
signal save_deleted

const RUN_SAVE_PATH: String = "user://save_run.json"
const SETTINGS_PATH: String = "user://settings.cfg"
const SAVE_VERSION: int = 1

const CARDS_DIR: String = "res://data/cards/"
const RELICS_DIR: String = "res://data/relics/"
const OATHS_DIR: String = "res://data/oaths/"
const POTIONS_DIR: String = "res://data/potions/"

var _card_cache: Dictionary = {}
var _relic_cache: Dictionary = {}
var _oath_cache: Dictionary = {}
var _potion_cache: Dictionary = {}


func has_saved_run() -> bool:
	return FileAccess.file_exists(RUN_SAVE_PATH)


func save_run() -> Error:
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"saved_at_unix": Time.get_unix_time_from_system(),
		"game_state": GameState.to_save_dict(),
	}

	var json_text: String = JSON.stringify(payload, "\t")
	var file: FileAccess = FileAccess.open(RUN_SAVE_PATH, FileAccess.WRITE)
	if file == null:
		var err: Error = FileAccess.get_open_error()
		push_error("SaveManager: Failed to open '%s' for writing (Error %d)." % [RUN_SAVE_PATH, err])
		return err

	file.store_string(json_text)
	file.close()
	run_saved.emit()
	return OK


func load_run() -> Error:
	if not has_saved_run():
		return ERR_FILE_NOT_FOUND

	var file: FileAccess = FileAccess.open(RUN_SAVE_PATH, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("SaveManager: Corrupted save file at '%s'." % RUN_SAVE_PATH)
		return ERR_PARSE_ERROR

	var payload: Dictionary = parsed
	var version: int = int(payload.get("version", 0))
	if version != SAVE_VERSION:
		push_warning("SaveManager: Save version mismatch (got %d, expected %d)." % [version, SAVE_VERSION])

	var state_dict: Variant = payload.get("game_state", {})
	if not (state_dict is Dictionary):
		return ERR_INVALID_DATA

	_ensure_resource_caches()
	var ok: bool = GameState.from_save_dict(
		state_dict,
		Callable(self, "get_card_by_id"),
		Callable(self, "get_relic_by_id"),
		Callable(self, "get_oath_by_id"),
		Callable(self, "get_potion_by_id")
	)
	if not ok:
		return ERR_INVALID_DATA

	run_loaded.emit()
	return OK


func delete_saved_run() -> void:
	if not has_saved_run():
		return
	var err: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(RUN_SAVE_PATH))
	if err == OK:
		save_deleted.emit()
	else:
		push_warning("SaveManager: Failed to delete save file (Error %d)." % err)


func save_settings(settings: Dictionary) -> Error:
	var config := ConfigFile.new()
	for section in settings.keys():
		var section_dict: Variant = settings[section]
		if section_dict is Dictionary:
			for key in section_dict.keys():
				config.set_value(str(section), str(key), section_dict[key])
	return config.save(SETTINGS_PATH)


func load_settings() -> Dictionary:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return {}

	var result: Dictionary = {}
	for section in config.get_sections():
		var section_data: Dictionary = {}
		for key in config.get_section_keys(section):
			section_data[key] = config.get_value(section, key)
		result[section] = section_data
	return result


func get_card_by_id(card_id: StringName) -> CardData:
	_ensure_resource_caches()
	return _card_cache.get(card_id, null) as CardData


func get_relic_by_id(relic_id: StringName) -> RelicData:
	_ensure_resource_caches()
	return _relic_cache.get(relic_id, null) as RelicData


func get_oath_by_id(oath_id: StringName) -> OathData:
	_ensure_resource_caches()
	return _oath_cache.get(oath_id, null) as OathData


func get_potion_by_id(potion_id: StringName) -> PotionData:
	_ensure_resource_caches()
	return _potion_cache.get(potion_id, null) as PotionData


func refresh_resource_caches() -> void:
	_card_cache.clear()
	_relic_cache.clear()
	_oath_cache.clear()
	_potion_cache.clear()
	_index_resources(CARDS_DIR, CardData, _card_cache)
	_index_resources(RELICS_DIR, RelicData, _relic_cache)
	_index_resources(OATHS_DIR, OathData, _oath_cache)
	_index_resources(POTIONS_DIR, PotionData, _potion_cache)


func _ensure_resource_caches() -> void:
	if _card_cache.is_empty() and _relic_cache.is_empty() and _oath_cache.is_empty() and _potion_cache.is_empty():
		refresh_resource_caches()


func _index_resources(dir_path: String, expected_type: Variant, target_cache: Dictionary) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return

	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			var clean_name: String = file_name.trim_suffix(".remap")
			if clean_name.ends_with(".tres"):
				var res: Resource = ResourceLoader.load(dir_path.path_join(clean_name))
				if is_instance_valid(res) and is_instance_of(res, expected_type):
					var res_id: StringName = res.get("id")
					if res_id != &"":
						target_cache[res_id] = res
		file_name = dir.get_next()
	dir.list_dir_end()
