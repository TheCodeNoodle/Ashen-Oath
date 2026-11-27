class_name DesignTokens
extends RefCounted
## Centralized Gothic Dark-Fantasy design tokens and Theme builder for Ashen Oath.
## Palette: Obsidian black, charcoal, dark stone grey, dried blood red, antique gold,
## aged parchment, muted brown, and desaturated forest green.

# --- Core Obsidian / Stone / Parchment / Blood Palette ---
const BG_OBSIDIAN := Color(0.031, 0.027, 0.035, 1.0)     # #080709 Deep void black
const BG_VOID := Color(0.047, 0.043, 0.051, 1.0)         # #0C0B0D Charcoal void
const BG_PANEL := Color(0.082, 0.075, 0.086, 0.97)       # #151316 Dark stone panel
const BG_ELEVATED := Color(0.122, 0.110, 0.125, 1.0)     # #1F1C20 Carved stone grey
const BG_INSET := Color(0.055, 0.047, 0.055, 1.0)        # #0E0C0E Recessed iron well
const BG_PARCHMENT_DARK := Color(0.118, 0.094, 0.075, 1.0) # #1E1813 Aged dark vellum
const BG_BROWN_MUTED := Color(0.200, 0.149, 0.110, 1.0)  # #33261C Weathered oak brown
const BG_FOREST_MUTED := Color(0.118, 0.165, 0.133, 1.0) # #1E2A22 Desaturated forest green

const BORDER_IRON := Color(0.239, 0.220, 0.235, 1.0)     # #3D383C Wrought iron
const BORDER_BRONZE := Color(0.451, 0.357, 0.227, 1.0)   # #735B3A Tarnished bronze
const BORDER_GOLD := Color(0.722, 0.576, 0.290, 1.0)     # #B8934A Antique gold

const ACCENT_BURGUNDY := Color(0.275, 0.071, 0.090, 1.0) # #461217 Dried blood
const ACCENT_CRIMSON := Color(0.451, 0.106, 0.133, 1.0)  # #731B22 Consecrated crimson
const ACCENT_CRIMSON_BRIGHT := Color(0.659, 0.165, 0.196, 1.0) # #A82A32 Wound red
const ACCENT_GOLD := Color(0.780, 0.627, 0.333, 1.0)     # #C7A055 Illuminated gold
const ACCENT_FOREST := Color(0.255, 0.369, 0.286, 1.0)   # #415E49 Moss steel

const TEXT_PARCHMENT := Color(0.867, 0.812, 0.702, 1.0)  # #DDCFB3 Aged parchment
const TEXT_SECONDARY := Color(0.667, 0.612, 0.514, 1.0)  # #AA9C83 Weathered bone
const TEXT_MUTED := Color(0.439, 0.396, 0.341, 1.0)      # #706557 Ash soot
const TEXT_UPGRADED := Color(0.569, 0.745, 0.522, 1.0)   # #91BE85 Muted emerald ink

# --- Semantic & Status Colors ---
const COLOR_HP_FILL := Color(0.490, 0.110, 0.137, 1.0)
const COLOR_HP_TRAIL := Color(0.750, 0.560, 0.280, 0.85)
const COLOR_BLOCK := Color(0.357, 0.459, 0.541, 1.0)     # #5B758A Cold steel
const COLOR_BURN := Color(0.710, 0.412, 0.192, 1.0)      # #B56931 Ember rust
const COLOR_BLEED := Color(0.600, 0.145, 0.157, 1.0)     # #992528 Clotted crimson
const COLOR_OATH := Color(0.514, 0.388, 0.616, 1.0)      # #83639D Ash-violet relic
const COLOR_HEAL := Color(0.353, 0.565, 0.396, 1.0)      # #5A9065 Apothecary herb

# --- Rarity Card Frame Colors ---
const RARITY_STARTER_BORDER := Color(0.290, 0.271, 0.286, 1.0)
const RARITY_COMMON_BORDER := Color(0.467, 0.369, 0.239, 1.0)
const RARITY_UNCOMMON_BORDER := Color(0.498, 0.565, 0.588, 1.0)
const RARITY_RARE_BORDER := Color(0.784, 0.624, 0.298, 1.0)


static func make_panel_style(
	bg_color: Color = BG_PANEL,
	border_color: Color = BORDER_BRONZE,
	border_width: int = 2,
	corner_radius: int = 1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(corner_radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.68)
	sb.shadow_size = 5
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
	sb.set_corner_radius_all(1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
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
		["Oath Charges", "#A888C7"],
		["Oath Charge", "#A888C7"],
		["Vulnerable", "#C9754D"],
		["Weak", "#8FA1B3"],
		["Frail", "#8FA1B3"],
		["Burn", "#CC7C3B"],
		["Bleed", "#B84047"],
		["Strength", "#C45B4D"],
		["Dexterity", "#6C999E"],
		["Block", "#7496B3"],
		["Retain", "#C7A055"],
		["Exhaust", "#948472"],
		["Ethereal", "#9A8BBF"],
		["Energy", "#CFA653"],
		["Heal", "#6B9E72"],
	]
	for pair in rules:
		var kw: String = pair[0]
		var col: String = pair[1]
		out = out.replace(kw, "[color=%s][b]%s[/b][/color]" % [col, kw])
	return out


static func build_theme() -> Theme:
	var theme := Theme.new()

	# Labels (engraved crisp shadow on aged parchment)
	theme.set_color("font_color", "Label", TEXT_PARCHMENT)
	theme.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.85))
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 2)

	theme.set_color("default_color", "RichTextLabel", TEXT_PARCHMENT)

	# Carved stone / iron panels
	theme.set_stylebox("panel", "PanelContainer", make_panel_style(BG_PANEL, BORDER_BRONZE, 2, 1))
	theme.set_stylebox("panel", "Panel", make_panel_style(BG_PANEL, BORDER_IRON, 2, 1))

	# Buttons (obsidian charcoal / dried blood with tarnished bronze & gold rim)
	theme.set_color("font_color", "Button", TEXT_PARCHMENT)
	theme.set_color("font_hover_color", "Button", Color(0.95, 0.89, 0.76, 1.0))
	theme.set_color("font_pressed_color", "Button", ACCENT_GOLD)
	theme.set_color("font_focus_color", "Button", Color(0.95, 0.89, 0.76, 1.0))
	theme.set_color("font_disabled_color", "Button", TEXT_MUTED)
	theme.set_stylebox("normal", "Button", make_button_style(Color(0.118, 0.098, 0.106, 1.0), BORDER_BRONZE, 2))
	theme.set_stylebox("hover", "Button", make_button_style(ACCENT_BURGUNDY, BORDER_GOLD, 2))
	theme.set_stylebox("pressed", "Button", make_button_style(Color(0.180, 0.047, 0.063, 1.0), ACCENT_GOLD, 2))
	theme.set_stylebox("focus", "Button", make_button_style(Color(0.200, 0.075, 0.094, 1.0), BORDER_GOLD, 2))
	theme.set_stylebox("disabled", "Button", make_button_style(Color(0.075, 0.067, 0.078, 0.85), BORDER_IRON, 1))

	# ProgressBars (sunken iron trough)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = BG_OBSIDIAN
	bar_bg.border_color = BORDER_IRON
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(0)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = COLOR_HP_FILL
	bar_fill.set_corner_radius_all(0)
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)

	# HSlider (iron rail + dried blood fill + antique gold grabber)
	var slider_bg := StyleBoxFlat.new()
	slider_bg.bg_color = BG_OBSIDIAN
	slider_bg.border_color = BORDER_IRON
	slider_bg.set_border_width_all(1)
	slider_bg.content_margin_top = 4
	slider_bg.content_margin_bottom = 4
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = ACCENT_CRIMSON
	slider_fill.content_margin_top = 4
	slider_fill.content_margin_bottom = 4
	theme.set_stylebox("slider", "HSlider", slider_bg)
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)

	# ScrollBar
	var scroll_bg := StyleBoxFlat.new()
	scroll_bg.bg_color = BG_OBSIDIAN
	var scroll_grab := StyleBoxFlat.new()
	scroll_grab.bg_color = BORDER_BRONZE
	theme.set_stylebox("scroll", "VScrollBar", scroll_bg)
	theme.set_stylebox("grabber", "VScrollBar", scroll_grab)
	theme.set_stylebox("scroll", "HScrollBar", scroll_bg)
	theme.set_stylebox("grabber", "HScrollBar", scroll_grab)

	# CheckBox & OptionButton
	theme.set_color("font_color", "CheckBox", TEXT_PARCHMENT)
	theme.set_color("font_color", "OptionButton", TEXT_PARCHMENT)

	# Tooltips (ancient iron-bound dark parchment placard)
	theme.set_color("font_color", "TooltipLabel", TEXT_PARCHMENT)
	theme.set_stylebox("panel", "TooltipPanel", make_panel_style(Color(0.063, 0.055, 0.063, 0.98), BORDER_GOLD, 2, 1))

	return theme
