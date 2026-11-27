extends Node
## Handles run autosaving (with backup recovery), unlocked content persistence,
## and user settings persistence (Autoload: SaveManager).
## All files live under user:// for Steam Cloud compatibility.

signal run_saved
signal run_loaded
signal save_deleted
signal meta_progress_updated

const RUN_SAVE_PATH: String = "user://save_run.json"
const RUN_BACKUP_PATH: String = "user://save_run.json.bak"
const META_SAVE_PATH: String = "user://meta_progress.json"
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

var _meta_progress: Dictionary = {}


func _ready() -> void:
	load_meta_progress()
	GameState.deck_updated.connect(_sync_unlocked_from_game_state)
	GameState.relic_added.connect(func(relic: RelicData) -> void:
		if relic != null and relic.id != &"":
			record_relic_unlock(String(relic.id))
	)
	GameState.oaths_updated.connect(_sync_unlocked_from_game_state)
	GameState.run_ended.connect(func(victory: bool) -> void:
		record_run_result(victory, GameState.current_act)
	)


func has_saved_run() -> bool:
	return FileAccess.file_exists(RUN_SAVE_PATH) or FileAccess.file_exists(RUN_BACKUP_PATH)


func save_run() -> Error:
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"saved_at_unix": Time.get_unix_time_from_system(),
		"game_state": GameState.to_save_dict(),
	}

	var json_text: String = JSON.stringify(payload, "\t")
	# Keep a backup of the previous valid save before overwriting primary.
	if FileAccess.file_exists(RUN_SAVE_PATH):
		var old_file := FileAccess.open(RUN_SAVE_PATH, FileAccess.READ)
		if old_file != null:
			var old_text := old_file.get_as_text()
			old_file.close()
			if _parse_run_payload(old_text) != null:
				var bak_file := FileAccess.open(RUN_BACKUP_PATH, FileAccess.WRITE)
				if bak_file != null:
					bak_file.store_string(old_text)
					bak_file.close()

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
	var primary_err: Error = _try_load_run_from_path(RUN_SAVE_PATH)
	if primary_err == OK:
		return OK

	# Primary save missing or corrupted: fall back safely to backup if available.
	if FileAccess.file_exists(RUN_BACKUP_PATH):
		push_warning("SaveManager: Primary save failed (Error %d); trying backup save." % primary_err)
		var backup_err: Error = _try_load_run_from_path(RUN_BACKUP_PATH)
		if backup_err == OK:
			return OK
		return backup_err

	return primary_err


func delete_saved_run() -> void:
	for p in [RUN_SAVE_PATH, RUN_BACKUP_PATH]:
		if FileAccess.file_exists(p):
			var err: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
			if err != OK:
				push_warning("SaveManager: Failed to remove '%s' (Error %d)." % [p, err])
	save_deleted.emit()


# --- Meta-Progression / Unlocked Content ---

func load_meta_progress() -> Dictionary:
	_meta_progress = _default_meta_progress()
	if not FileAccess.file_exists(META_SAVE_PATH):
		return _meta_progress.duplicate(true)

	var file := FileAccess.open(META_SAVE_PATH, FileAccess.READ)
	if file == null:
		return _meta_progress.duplicate(true)
	var raw := file.get_as_text()
	file.close()

	var json := JSON.new()
	if json.parse(raw) != OK or not (json.data is Dictionary):
		push_warning("SaveManager: Corrupted meta progress file; resetting safely.")
		return _meta_progress.duplicate(true)

	var d: Dictionary = json.data
	_meta_progress["discovered_cards"] = _sanitize_string_array(d.get("discovered_cards", []))
	_meta_progress["discovered_relics"] = _sanitize_string_array(d.get("discovered_relics", []))
	_meta_progress["discovered_oaths"] = _sanitize_string_array(d.get("discovered_oaths", []))
	_meta_progress["unlocked_achievements"] = _sanitize_string_array(d.get("unlocked_achievements", []))
	_meta_progress["runs_completed"] = maxi(0, int(d.get("runs_completed", 0)))
	_meta_progress["runs_won"] = maxi(0, int(d.get("runs_won", 0)))
	_meta_progress["best_act_reached"] = clampi(int(d.get("best_act_reached", 1)), 1, GameState.MAX_ACTS)
	return _meta_progress.duplicate(true)


func save_meta_progress() -> Error:
	var file := FileAccess.open(META_SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(_meta_progress, "\t"))
	file.close()
	meta_progress_updated.emit()
	return OK


func get_meta_progress() -> Dictionary:
	if _meta_progress.is_empty():
		load_meta_progress()
	return _meta_progress.duplicate(true)


func record_card_unlock(card_id: String) -> bool:
	return _append_meta_unique("discovered_cards", card_id)


func record_relic_unlock(relic_id: String) -> bool:
	return _append_meta_unique("discovered_relics", relic_id)


func record_oath_unlock(oath_id: String) -> bool:
	return _append_meta_unique("discovered_oaths", oath_id)


func record_achievement_unlock(achievement_id: String) -> bool:
	return _append_meta_unique("unlocked_achievements", achievement_id)


func record_run_result(victory: bool, act_reached: int) -> void:
	if _meta_progress.is_empty():
		load_meta_progress()
	_meta_progress["runs_completed"] = int(_meta_progress.get("runs_completed", 0)) + 1
	if victory:
		_meta_progress["runs_won"] = int(_meta_progress.get("runs_won", 0)) + 1
	_meta_progress["best_act_reached"] = maxi(int(_meta_progress.get("best_act_reached", 1)), act_reached)
	save_meta_progress()


# --- Settings Persistence ---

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


# --- Resource Lookups ---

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


func _try_load_run_from_path(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var raw_text: String = file.get_as_text()
	file.close()

	var state_dict: Variant = _parse_run_payload(raw_text)
	if state_dict == null:
		push_error("SaveManager: Corrupted or invalid save file at '%s'." % path)
		return ERR_PARSE_ERROR

	_ensure_resource_caches()
	var ok: bool = GameState.from_save_dict(
		state_dict,
		Callable(self, "get_card_by_id"),
		Callable(self, "get_relic_by_id"),
		Callable(self, "get_oath_by_id"),
		Callable(self, "get_potion_by_id")
	)
	if not ok:
		push_error("SaveManager: Invalid game state payload in '%s'." % path)
		return ERR_INVALID_DATA

	run_loaded.emit()
	return OK


func _parse_run_payload(raw_text: String) -> Variant:
	if raw_text.strip_edges().is_empty():
		return null
	var json := JSON.new()
	if json.parse(raw_text) != OK or not (json.data is Dictionary):
		return null
	var payload: Dictionary = json.data
	if not (payload.get("version", 0) is int or payload.get("version", 0) is float):
		return null
	var version: int = int(payload.get("version", 0))
	if version <= 0 or version > SAVE_VERSION:
		return null
	var state_dict: Variant = payload.get("game_state", null)
	if not (state_dict is Dictionary) or (state_dict as Dictionary).is_empty():
		return null
	return state_dict


func _default_meta_progress() -> Dictionary:
	return {
		"discovered_cards": [],
		"discovered_relics": [],
		"discovered_oaths": [],
		"unlocked_achievements": [],
		"runs_completed": 0,
		"runs_won": 0,
		"best_act_reached": 1,
	}


func _sanitize_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if not (raw is Array):
		return out
	for item in raw:
		var s := str(item)
		if not s.is_empty() and not out.has(s):
			out.append(s)
	return out


func _append_meta_unique(bucket_key: String, item_id: String) -> bool:
	if item_id.is_empty():
		return false
	if _meta_progress.is_empty():
		load_meta_progress()
	var arr: Array = _meta_progress.get(bucket_key, [])
	if arr.has(item_id):
		return false
	arr.append(item_id)
	_meta_progress[bucket_key] = arr
	save_meta_progress()
	return true


func _sync_unlocked_from_game_state() -> void:
	var changed: bool = false
	if _meta_progress.is_empty():
		load_meta_progress()
	for card in GameState.master_deck:
		if card != null and card.id != &"":
			var cid := String(card.id)
			if not (_meta_progress["discovered_cards"] as Array).has(cid):
				(_meta_progress["discovered_cards"] as Array).append(cid)
				changed = true
	for oath in GameState.active_oaths:
		if oath != null and oath.id != &"":
			var oid := String(oath.id)
			if not (_meta_progress["discovered_oaths"] as Array).has(oid):
				(_meta_progress["discovered_oaths"] as Array).append(oid)
				changed = true
	if changed:
		save_meta_progress()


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
