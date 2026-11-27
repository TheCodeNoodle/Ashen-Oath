extends Control
class_name EnemyView
## Reusable Enemy battlefield widget with intention banner, sprite slot,
## animated HP bar + damage trail, block badge, statuses, and attack/hit animations.

signal targeted(enemy_index: int)

@onready var frame_panel: PanelContainer = %FramePanel
@onready var intent_panel: PanelContainer = %IntentPanel
@onready var intent_label: Label = %IntentLabel
@onready var phase_badge: Label = %PhaseBadge
@onready var sprite_container: Control = %SpriteContainer
@onready var sprite_rect: TextureRect = %SpriteRect
@onready var placeholder_banner: PanelContainer = %PlaceholderBanner
@onready var placeholder_sigil: Label = %PlaceholderSigil
@onready var name_label: Label = %NameLabel
@onready var trail_bar: ProgressBar = %TrailBar
@onready var hp_bar: ProgressBar = %HPBar
@onready var hp_label: Label = %HPLabel
@onready var block_badge: PanelContainer = %BlockBadge
@onready var block_label: Label = %BlockLabel
@onready var status_label: Label = %StatusLabel
@onready var target_ring: Panel = %TargetRing

var enemy_index: int = 0
var _is_alive: bool = true
var _is_highlighted: bool = false
var _last_hp: int = -1
var _idle_tween: Tween


func _ready() -> void:
	frame_panel.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(DesignTokens.BG_PANEL, DesignTokens.BORDER_IRON, 2, 1))
	block_badge.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(Color(0.11, 0.15, 0.20, 1.0), DesignTokens.COLOR_BLOCK, 1, 1))
	target_ring.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(Color(0, 0, 0, 0), DesignTokens.ACCENT_GOLD, 3, 2))
	target_ring.visible = false
	trail_bar.add_theme_stylebox_override("background", DesignTokens.make_panel_style(DesignTokens.BG_INSET, DesignTokens.BORDER_IRON, 1, 2))
	trail_bar.add_theme_stylebox_override("fill", DesignTokens.make_panel_style(DesignTokens.COLOR_HP_TRAIL, Color(0, 0, 0, 0), 0, 1))
	hp_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	hp_bar.add_theme_stylebox_override("fill", DesignTokens.make_panel_style(DesignTokens.COLOR_HP_FILL, Color(0, 0, 0, 0), 0, 1))
	_start_idle_bob()


func _exit_tree() -> void:
	if _idle_tween != null:
		_idle_tween.kill()
		_idle_tween = null


func is_alive() -> bool:
	return _is_alive


func update_state(idx: int, enemy_state: Dictionary, player_statuses: Dictionary) -> void:
	enemy_index = idx
	var data: EnemyData = enemy_state["data"] as EnemyData
	var cur_hp: int = int(enemy_state["current_hp"])
	var max_hp: int = int(enemy_state["max_hp"])
	var blk: int = int(enemy_state["block"])
	var phase_num: int = int(enemy_state.get("phase", 1))
	var phase_name: String = str(enemy_state.get("phase_name", ""))
	_is_alive = cur_hp > 0

	name_label.text = data.enemy_name if _is_alive else "%s (Slain)" % data.enemy_name
	phase_badge.visible = phase_num > 1 and _is_alive
	if phase_badge.visible:
		phase_badge.text = "PHASE %d: %s" % [phase_num, phase_name.to_upper()]

	if data.sprite != null:
		sprite_rect.texture = data.sprite
		sprite_rect.visible = true
		placeholder_banner.visible = false
	else:
		sprite_rect.visible = false
		placeholder_banner.visible = true
		placeholder_sigil.text = "♛" if data.is_boss else ("❖" if data.is_elite else "☠")
		var sigil_bg: Color = Color(0.20, 0.055, 0.07, 1.0) if data.is_boss else (Color(0.16, 0.10, 0.075, 1.0) if data.is_elite else Color(0.085, 0.078, 0.085, 1.0))
		var sigil_border: Color = DesignTokens.BORDER_GOLD if data.is_boss else (DesignTokens.ACCENT_CRIMSON_BRIGHT if data.is_elite else DesignTokens.BORDER_BRONZE)
		placeholder_banner.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(sigil_bg, sigil_border, 2, 1))

	# Smooth HP & trailing damage bar
	hp_bar.max_value = max_hp
	trail_bar.max_value = max_hp
	if _last_hp == -1:
		hp_bar.value = cur_hp
		trail_bar.value = cur_hp
	else:
		var spd: float = maxf(1.0, SettingsManager.combat_speed)
		var tw: Tween = create_tween()
		tw.tween_property(hp_bar, "value", float(cur_hp), 0.18 / spd).set_trans(Tween.TRANS_CUBIC)
		if cur_hp < _last_hp:
			var tw_trail: Tween = create_tween()
			tw_trail.tween_property(trail_bar, "value", float(cur_hp), 0.45 / spd).set_delay(0.12 / spd)
		else:
			trail_bar.value = cur_hp
	_last_hp = cur_hp

	hp_label.text = "%d / %d" % [cur_hp, max_hp]
	block_badge.visible = blk > 0 and _is_alive
	block_label.text = "⛨ %d" % blk

	var intent: Dictionary = enemy_state.get("current_intent", {})
	var intent_text: String = CombatManager.format_intent_text(intent, enemy_state.get("statuses", {}), player_statuses)
	if _is_alive:
		intent_label.text = "%s %s" % [_intent_icon(int(intent.get("type", 6))), intent_text]
		_style_intent_panel(int(intent.get("type", 6)))
	else:
		intent_label.text = "✕ Defeated"
		intent_panel.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(DesignTokens.BG_INSET, DesignTokens.BORDER_IRON, 1, 2))

	var st_txt: String = CombatManager.format_statuses_text(enemy_state.get("statuses", {}))
	status_label.text = st_txt if not st_txt.is_empty() else " "

	modulate = Color(1, 1, 1, 1) if _is_alive else Color(0.45, 0.42, 0.48, 0.72)
	if not _is_alive:
		target_ring.visible = false
		if _idle_tween != null:
			_idle_tween.kill()


func set_target_highlight(highlighted: bool) -> void:
	_is_highlighted = highlighted and _is_alive
	target_ring.visible = _is_highlighted


func play_hit_flash() -> void:
	if not is_inside_tree():
		return
	var spd: float = maxf(1.0, SettingsManager.combat_speed)
	var tw: Tween = create_tween()
	tw.tween_property(sprite_container, "modulate", Color(2.2, 1.3, 1.3, 1.0), 0.06 / spd)
	tw.tween_property(sprite_container, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.14 / spd)
	VFXHelper.shake_control(sprite_container, 7.0, 0.14 / spd)


func play_attack_lunge() -> void:
	if not is_inside_tree():
		return
	var spd: float = maxf(1.0, SettingsManager.combat_speed)
	var origin: Vector2 = sprite_container.position
	var tw: Tween = create_tween()
	tw.tween_property(sprite_container, "position", origin + Vector2(-28.0, 4.0), 0.10 / spd).set_trans(Tween.TRANS_BACK)
	tw.tween_property(sprite_container, "position", origin, 0.16 / spd).set_trans(Tween.TRANS_CUBIC)


func get_hit_center_global() -> Vector2:
	return sprite_container.global_position + sprite_container.size * 0.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _is_alive:
			targeted.emit(enemy_index)


func _start_idle_bob() -> void:
	_idle_tween = create_tween().set_loops()
	_idle_tween.tween_property(sprite_container, "position:y", -3.0, 1.2).set_trans(Tween.TRANS_SINE)
	_idle_tween.tween_property(sprite_container, "position:y", 0.0, 1.2).set_trans(Tween.TRANS_SINE)


func _style_intent_panel(intent_type: int) -> void:
	var bg: Color = DesignTokens.BG_ELEVATED
	var border: Color = DesignTokens.BORDER_BRONZE
	match intent_type:
		GameEnums.EnemyIntentType.ATTACK, GameEnums.EnemyIntentType.MULTI_ATTACK, GameEnums.EnemyIntentType.ATTACK_DEFEND:
			bg = Color(0.22, 0.055, 0.068, 0.96)
			border = DesignTokens.ACCENT_CRIMSON_BRIGHT
		GameEnums.EnemyIntentType.DEFEND:
			bg = Color(0.10, 0.14, 0.19, 0.96)
			border = DesignTokens.COLOR_BLOCK
		GameEnums.EnemyIntentType.DEBUFF:
			bg = Color(0.20, 0.12, 0.07, 0.96)
			border = DesignTokens.COLOR_BURN
		GameEnums.EnemyIntentType.BUFF, GameEnums.EnemyIntentType.HEAL:
			bg = Color(0.12, 0.16, 0.13, 0.96)
			border = DesignTokens.COLOR_HEAL
	intent_panel.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(bg, border, 2, 1))


static func _intent_icon(intent_type: int) -> String:
	match intent_type:
		GameEnums.EnemyIntentType.ATTACK, GameEnums.EnemyIntentType.MULTI_ATTACK: return "⚔"
		GameEnums.EnemyIntentType.DEFEND: return "⛨"
		GameEnums.EnemyIntentType.ATTACK_DEFEND: return "⚔⛨"
		GameEnums.EnemyIntentType.BUFF: return "✦"
		GameEnums.EnemyIntentType.DEBUFF: return "▼"
		GameEnums.EnemyIntentType.HEAL: return "✚"
		_: return "?"
