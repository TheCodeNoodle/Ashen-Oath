extends Node
## Optional Steamworks achievement & Steam Cloud bridge (Autoload: SteamManager).
## Works standalone with zero third-party dependencies when Steamworks singleton is absent,
## and automatically forwards achievements when a GodotSteam singleton is present.

signal achievement_unlocked(achievement_id: String, display_name: String)

const STEAM_APP_ID: int = 480

const ACHIEVEMENTS: Dictionary = {
	"ACH_FIRST_BLOOD": {
		"name": "First Blood",
		"description": "Win your first combat encounter.",
	},
	"ACH_ACT_1_BOSS": {
		"name": "Ashen Victor",
		"description": "Defeat the Warden of Ash in Act I.",
	},
	"ACH_ACT_2_BOSS": {
		"name": "Blight Breaker",
		"description": "Defeat the Blighted Sovereign in Act II.",
	},
	"ACH_ACT_3_VICTORY": {
		"name": "Shattered Crown",
		"description": "Conquer The Hollow Throne and defeat The Hollow King.",
	},
	"ACH_OATHBOUND": {
		"name": "Triply Sworn",
		"description": "Bind 3 Oaths simultaneously in a single run.",
	},
	"ACH_RELIC_HUNTER": {
		"name": "Relic Hunter",
		"description": "Hold 5 or more Relics in a single run.",
	},
	"ACH_CARD_MASTER": {
		"name": "Forged in Ash",
		"description": "Upgrade a card in your deck.",
	},
}

var is_steam_active: bool = false
var _steam: Object = null


func _ready() -> void:
	_init_steam_if_available()
	_connect_game_state_hooks()


func _process(_delta: float) -> void:
	if is_steam_active and _steam != null and _steam.has_method("run_callbacks"):
		_steam.call("run_callbacks")


func unlock_achievement(achievement_id: String) -> bool:
	if not ACHIEVEMENTS.has(achievement_id):
		return false

	var newly_unlocked: bool = SaveManager.record_achievement_unlock(achievement_id)
	if is_steam_active and _steam != null:
		if _steam.has_method("setAchievement"):
			_steam.call("setAchievement", achievement_id)
		if _steam.has_method("storeStats"):
			_steam.call("storeStats")

	if newly_unlocked:
		var info: Dictionary = ACHIEVEMENTS[achievement_id]
		achievement_unlocked.emit(achievement_id, str(info.get("name", achievement_id)))
	return newly_unlocked


func get_steam_cloud_directory() -> String:
	return ProjectSettings.globalize_path("user://")


func _init_steam_if_available() -> void:
	if not Engine.has_singleton("Steam"):
		is_steam_active = false
		return

	_steam = Engine.get_singleton("Steam")
	if _steam != null and _steam.has_method("steamInitEx"):
		var init_result: Variant = _steam.call("steamInitEx", false, STEAM_APP_ID)
		if init_result is Dictionary and int(init_result.get("status", -1)) == 0:
			is_steam_active = true
	elif _steam != null and _steam.has_method("steamInit"):
		var ok: Variant = _steam.call("steamInit", false)
		is_steam_active = bool(ok)


func _connect_game_state_hooks() -> void:
	GameState.oaths_updated.connect(func() -> void:
		if GameState.active_oaths.size() >= GameState.MAX_OATHS:
			unlock_achievement("ACH_OATHBOUND")
	)
	GameState.relic_added.connect(func(_relic: RelicData) -> void:
		if GameState.relics.size() >= 5:
			unlock_achievement("ACH_RELIC_HUNTER")
	)
	GameState.deck_updated.connect(func() -> void:
		for card in GameState.master_deck:
			if card != null and card.upgraded:
				unlock_achievement("ACH_CARD_MASTER")
				break
	)
	GameState.act_changed.connect(func(new_act: int) -> void:
		if new_act == 2:
			unlock_achievement("ACH_ACT_1_BOSS")
		elif new_act == 3:
			unlock_achievement("ACH_ACT_2_BOSS")
	)
	GameState.run_ended.connect(func(victory: bool) -> void:
		if victory:
			unlock_achievement("ACH_ACT_3_VICTORY")
	)
