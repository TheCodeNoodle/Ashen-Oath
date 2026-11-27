class_name DesignTokens
extends RefCounted
## Centralized visual design tokens and Theme builder for Ashen Oath.
## Dark medieval fantasy palette: charcoal obsidian, deep burgundy, antique gold, aged parchment.

# --- Core Palette ---
const BG_VOID := Color(0.051, 0.043, 0.063, 1.0)         # #0D0B10
const BG_PANEL := Color(0.086, 0.075, 0.106, 0.96)       # #16131B
const BG_ELEVATED := Color(0.129, 0.110, 0.157, 1.0)     # #211C28
const BG_INSET := Color(0.063, 0.055, 0.078, 1.0)        # #100E14
const BG_PARCHMENT_DARK := Color(0.149, 0.125, 0.114, 1.0)

const BORDER_IRON := Color(0.239, 0.204, 0.278, 1.0)     # #3D3447
const BORDER_BRONZE := Color(0.478, 0.388, 0.251, 1.0)   # #7A6340
const BORDER_GOLD := Color(0.784, 0.643, 0.365, 1.0)     # #C8A45D

const ACCENT_BURGUNDY := Color(0.290, 0.078, 0.118, 1.0) # #4A141E
const ACCENT_CRIMSON := Color(0.549, 0.114, 0.169, 1.0)  # #8C1D2B
const ACCENT_CRIMSON_BRIGHT := Color(0.722, 0.196, 0.247, 1.0) # #B8323F
const ACCENT_GOLD := Color(0.784, 0.643, 0.365, 1.0)     # #C8A45D

const TEXT_PARCHMENT := Color(0.902, 0.851, 0.745, 1.0)  # #E6D9BE
const TEXT_SECONDARY := Color(0.722, 0.667, 0.561, 1.0)  # #B8AA8F
const TEXT_MUTED := Color(0.490, 0.443, 0.365, 1.0)      # #7D715D
const TEXT_UPGRADED := Color(0.620, 0.863, 0.549, 1.0)   # #9EDC8C

# --- Semantic & Status Colors ---
const COLOR_HP_FILL := Color(0.580, 0.137, 0.184, 1.0)
const COLOR_HP_TRAIL := Color(0.840, 0.640, 0.340, 0.85)
const COLOR_BLOCK := Color(0.369, 0.514, 0.659, 1.0)     # #5E83A8
const COLOR_BURN := Color(0.780, 0.478, 0.220, 1.0)      # #C77A38
const COLOR_BLEED := Color(0.690, 0.210, 0.220, 1.0)
const COLOR_OATH := Color(0.565, 0.420, 0.722, 1.0)      # #906BB8
const COLOR_HEAL := Color(0.390, 0.680, 0.430, 1.0)

# --- Rarity Card Frame Colors ---
const RARITY_STARTER_BORDER := Color(0.310, 0.286, 0.349, 1.0)
const RARITY_COMMON_BORDER := Color(0.478, 0.388, 0.251, 1.0)
const RARITY_UNCOMMON_BORDER := Color(0.545, 0.635, 0.710, 1.0)
const RARITY_RARE_BORDER := Color(0.835, 0.675, 0.345, 1.0)


static func make_panel_style(
	bg_color: Color = BG_PANEL,
	border_color: Color = BORDER_BRONZE,
	border_width: int = 2,
	corner_radius: int = 2
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(corner_radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func make_button_style(
	bg_color: Color,
	border_color: Color,
	border_width: int = 2
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func get_rarity_border_color(rarity: int, upgraded: bool = false) -> Color:
	if upgraded and rarity == GameEnums.Rarity.STARTER:
		return BORDER_BRONZE
	match rarity:
		GameEnums.Rarity.STARTER:
			return RARITY_STARTER_BORDER
		GameEnums.Rarity.COMMON:
			return RARITY_COMMON_BORDER
		GameEnums.Rarity.UNCOMMON:
			return RARITY_UNCOMMON_BORDER
		GameEnums.Rarity.RARE:
			return RARITY_RARE_BORDER
		_:
			return BORDER_GOLD


static func highlight_keywords(raw_text: String) -> String:
	var out: String = raw_text
	var rules: Array[Array] = [
		["Oath Charges", "#B38CE0"],
		["Oath Charge", "#B38CE0"],
		["Vulnerable", "#D97A54"],
		["Weak", "#9BB0C9"],
		["Frail", "#9BB0C9"],
		["Burn", "#E08B44"],
		["Bleed", "#D14E55"],
		["Strength", "#D96459"],
		["Dexterity", "#6DA6C9"],
		["Block", "#729EC9"],
		["Retain", "#C8A45D"],
		["Exhaust", "#9E8D7B"],
		["Ethereal", "#9E8DD4"],
		["Energy", "#E0B95B"],
		["Heal", "#75B87B"],
	]
	for pair in rules:
		var kw: String = pair[0]
		var col: String = pair[1]
		out = out.replace(kw, "[color=%s][b]%s[/b][/color]" % [col, kw])
	return out


static func build_theme() -> Theme:
	var theme := Theme.new()

	# Labels
	theme.set_color("font_color", "Label", TEXT_PARCHMENT)
	theme.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.75))
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 1)

	# Panels
	theme.set_stylebox("panel", "PanelContainer", make_panel_style(BG_PANEL, BORDER_BRONZE, 2, 2))
	theme.set_stylebox("panel", "Panel", make_panel_style(BG_PANEL, BORDER_IRON, 2, 2))

	# Buttons (deep burgundy/charcoal with antique gold hover)
	theme.set_color("font_color", "Button", TEXT_PARCHMENT)
	theme.set_color("font_hover_color", "Button", Color(0.98, 0.94, 0.84, 1.0))
	theme.set_color("font_pressed_color", "Button", ACCENT_GOLD)
	theme.set_color("font_focus_color", "Button", Color(0.98, 0.94, 0.84, 1.0))
	theme.set_color("font_disabled_color", "Button", TEXT_MUTED)
	theme.set_stylebox("normal", "Button", make_button_style(Color(0.165, 0.114, 0.149, 1.0), BORDER_BRONZE, 2))
	theme.set_stylebox("hover", "Button", make_button_style(ACCENT_BURGUNDY, BORDER_GOLD, 2))
	theme.set_stylebox("pressed", "Button", make_button_style(Color(0.20, 0.055, 0.085, 1.0), ACCENT_GOLD, 2))
	theme.set_stylebox("focus", "Button", make_button_style(Color(0.22, 0.09, 0.125, 1.0), BORDER_GOLD, 2))
	theme.set_stylebox("disabled", "Button", make_button_style(Color(0.095, 0.085, 0.11, 0.8), BORDER_IRON, 1))

	# ProgressBars
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.055, 0.045, 0.065, 1.0)
	bar_bg.border_color = BORDER_IRON
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(1)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = COLOR_HP_FILL
	bar_fill.set_corner_radius_all(1)
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)

	# CheckBox & OptionButton
	theme.set_color("font_color", "CheckBox", TEXT_PARCHMENT)
	theme.set_color("font_color", "OptionButton", TEXT_PARCHMENT)

	# Tooltips (aged parchment dark inset with gold rim)
	theme.set_color("font_color", "TooltipLabel", TEXT_PARCHMENT)
	theme.set_stylebox("panel", "TooltipPanel", make_panel_style(Color(0.075, 0.065, 0.092, 0.98), BORDER_GOLD, 2, 2))

	return theme
