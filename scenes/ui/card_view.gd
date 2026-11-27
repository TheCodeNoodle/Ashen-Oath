extends Control
class_name CardView
## Reusable visual Card component with rarity frames, keyword highlighting,
## hover/selection states, and click/drag mouse signals.

signal card_hovered(card_view: CardView)
signal card_unhovered(card_view: CardView)
signal card_clicked(card_view: CardView)
signal card_drag_started(card_view: CardView)
signal card_drag_ended(card_view: CardView)

@onready var frame_panel: PanelContainer = %FramePanel
@onready var header_panel: PanelContainer = %HeaderPanel
@onready var title_label: Label = %TitleLabel
@onready var art_frame: PanelContainer = %ArtFrame
@onready var artwork_rect: TextureRect = %ArtworkRect
@onready var placeholder_glyph: Label = %PlaceholderGlyph
@onready var type_label: Label = %TypeLabel
@onready var desc_panel: PanelContainer = %DescPanel
@onready var desc_label: RichTextLabel = %DescLabel
@onready var energy_seal: PanelContainer = %EnergySeal
@onready var energy_label: Label = %EnergyLabel
@onready var oath_cost_badge: PanelContainer = %OathCostBadge
@onready var oath_cost_label: Label = %OathCostLabel
@onready var dim_overlay: ColorRect = %DimOverlay

var card_data: CardData
var hand_index: int = -1
var _is_affordable: bool = true
var _is_selected: bool = false
var _is_pressing: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _is_dragging: bool = false


func _ready() -> void:
	pivot_offset = size * 0.5
	mouse_entered.connect(func() -> void: card_hovered.emit(self))
	mouse_exited.connect(func() -> void: card_unhovered.emit(self))
	if card_data != null:
		_refresh_visuals()


func setup(data: CardData, idx: int = -1) -> void:
	card_data = data
	hand_index = idx
	if is_node_ready():
		_refresh_visuals()


func set_affordable(affordable: bool) -> void:
	_is_affordable = affordable
	if not is_node_ready() or card_data == null:
		return
	dim_overlay.visible = not affordable
	energy_label.add_theme_color_override(
		"font_color",
		DesignTokens.TEXT_PARCHMENT if affordable else DesignTokens.ACCENT_CRIMSON_BRIGHT
	)


func set_selected(selected: bool) -> void:
	_is_selected = selected
	if is_node_ready() and card_data != null:
		_apply_frame_style()


func play_unaffordable_shake() -> void:
	VFXHelper.shake_control(frame_panel, 6.0, 0.16)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_is_pressing = true
			_is_dragging = false
			_press_pos = event.position
		else:
			if _is_dragging:
				_is_dragging = false
				_is_pressing = false
				card_drag_ended.emit(self)
			elif _is_pressing:
				_is_pressing = false
				card_clicked.emit(self)
	elif event is InputEventMouseMotion and _is_pressing and not _is_dragging:
		if event.position.distance_to(_press_pos) > 14.0:
			_is_dragging = true
			card_drag_started.emit(self)


func _refresh_visuals() -> void:
	if card_data == null:
		return

	title_label.text = card_data.card_name
	title_label.add_theme_color_override(
		"font_color",
		DesignTokens.TEXT_UPGRADED if card_data.upgraded else DesignTokens.TEXT_PARCHMENT
	)

	energy_label.text = str(card_data.cost) if card_data.cost >= 0 else "X"
	oath_cost_badge.visible = card_data.oath_charge_cost > 0
	if card_data.oath_charge_cost > 0:
		oath_cost_label.text = "%d O" % card_data.oath_charge_cost

	type_label.text = "✦ %s · %s ✦" % [_type_text(card_data.card_type).to_upper(), _rarity_text(card_data.rarity).to_upper()]
	desc_label.text = "[center]%s[/center]" % DesignTokens.highlight_keywords(card_data.description)
	tooltip_text = TooltipHelper.build_card_tooltip(card_data)

	if card_data.artwork != null:
		artwork_rect.texture = card_data.artwork
		artwork_rect.visible = true
		placeholder_glyph.visible = false
	else:
		artwork_rect.visible = false
		placeholder_glyph.visible = true
		placeholder_glyph.text = _type_glyph(card_data.card_type)
		placeholder_glyph.add_theme_color_override("font_color", DesignTokens.get_rarity_border_color(card_data.rarity, card_data.upgraded))

	_apply_frame_style()
	set_affordable(_is_affordable)


func _apply_frame_style() -> void:
	var border_col: Color = DesignTokens.BORDER_GOLD if _is_selected else DesignTokens.get_rarity_border_color(card_data.rarity, card_data.upgraded)
	var border_w: int = 3 if (_is_selected or card_data.rarity == GameEnums.Rarity.RARE) else 2
	var bg_col: Color = Color(0.086, 0.067, 0.071, 1.0) if card_data.card_type == GameEnums.CardType.ATTACK else (
		Color(0.071, 0.086, 0.075, 1.0) if card_data.card_type == GameEnums.CardType.SKILL else Color(0.102, 0.082, 0.067, 1.0)
	)
	frame_panel.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(bg_col, border_col, border_w, 1))

	var header_bg: Color = DesignTokens.ACCENT_BURGUNDY if card_data.card_type == GameEnums.CardType.ATTACK else (
		DesignTokens.BG_FOREST_MUTED if card_data.card_type == GameEnums.CardType.SKILL else DesignTokens.BG_BROWN_MUTED
	)
	header_panel.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(header_bg, border_col, 1, 1))
	art_frame.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(DesignTokens.BG_OBSIDIAN, border_col * Color(0.80, 0.78, 0.72, 1.0), 1, 0))
	desc_panel.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(DesignTokens.BG_PARCHMENT_DARK, Color(0.32, 0.25, 0.18, 1.0), 1, 1))

	energy_seal.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(DesignTokens.ACCENT_BURGUNDY, DesignTokens.BORDER_GOLD, 2, 2))
	oath_cost_badge.add_theme_stylebox_override("panel", DesignTokens.make_panel_style(Color(0.16, 0.11, 0.21, 1.0), DesignTokens.COLOR_OATH, 1, 1))


static func _type_text(t: int) -> String:
	match t:
		GameEnums.CardType.ATTACK: return "Attack"
		GameEnums.CardType.SKILL: return "Skill"
		GameEnums.CardType.POWER: return "Power"
		_: return "Card"


static func _rarity_text(r: int) -> String:
	match r:
		GameEnums.Rarity.STARTER: return "Starter"
		GameEnums.Rarity.COMMON: return "Common"
		GameEnums.Rarity.UNCOMMON: return "Uncommon"
		GameEnums.Rarity.RARE: return "Rare"
		_: return "Special"


static func _type_glyph(t: int) -> String:
	match t:
		GameEnums.CardType.ATTACK: return "⚔"
		GameEnums.CardType.SKILL: return "⛨"
		GameEnums.CardType.POWER: return "✦"
		_: return "◈"
