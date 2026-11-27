extends Control
class_name EnvironmentStage
## Configurable Dark-Fantasy Environment Backdrop supporting pixel-art parallax layers,
## flickering candlelight, fog, rain, smoke, and embers.

@export var preset_id: StringName = &"act_1"
@export var far_texture: Texture2D
@export var mid_texture: Texture2D
@export var near_texture: Texture2D
@export var parallax_strength: float = 10.0

@export var enable_candlelight: bool = true
@export var enable_fog: bool = true
@export var enable_rain: bool = false
@export var enable_smoke: bool = true
@export var enable_embers: bool = true

@onready var sky_void: ColorRect = %SkyVoid
@onready var far_layer: Control = %FarLayer
@onready var far_art_rect: TextureRect = %FarArtRect
@onready var gothic_arches: Control = %GothicArches
@onready var mid_layer: Control = %MidLayer
@onready var mid_art_rect: TextureRect = %MidArtRect
@onready var stone_horizon: ColorRect = %StoneHorizon
@onready var blood_banner_left: ColorRect = %BloodBannerLeft
@onready var blood_banner_right: ColorRect = %BloodBannerRight
@onready var near_layer: Control = %NearLayer
@onready var near_art_rect: TextureRect = %NearArtRect

@onready var candle_glow_left: TextureRect = %CandleGlowLeft
@onready var candle_glow_right: TextureRect = %CandleGlowRight
@onready var fog_particles: CPUParticles2D = %FogParticles
@onready var rain_particles: CPUParticles2D = %RainParticles
@onready var smoke_particles: CPUParticles2D = %SmokeParticles
@onready var ember_particles: CPUParticles2D = %EmberParticles
@onready var vignette_rect: TextureRect = %VignetteRect

var _flicker_time: float = 0.0
var _target_parallax: Vector2 = Vector2.ZERO
var _current_parallax: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_preset(preset_id)
	_sync_custom_textures()


func _process(delta: float) -> void:
	if not is_inside_tree():
		return

	# Subtle mouse parallax on background layers when viewport size > 0
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x > 0.0 and vp_size.y > 0.0 and parallax_strength > 0.0:
		var m_pos: Vector2 = get_viewport().get_mouse_position()
		var norm: Vector2 = ((m_pos / vp_size) - Vector2(0.5, 0.5)) * 2.0
		norm = norm.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
		_target_parallax = -norm * parallax_strength
		_current_parallax = _current_parallax.lerp(_target_parallax, clampf(delta * 4.5, 0.0, 1.0))
		far_layer.position = _current_parallax * 0.35
		mid_layer.position = _current_parallax * 0.65
		near_layer.position = _current_parallax * 1.0

	# Organic medieval candlelight flicker
	if enable_candlelight:
		_flicker_time += delta * 4.2
		var f1: float = 0.84 + 0.10 * sin(_flicker_time * 1.7) + 0.06 * sin(_flicker_time * 4.3)
		var f2: float = 0.84 + 0.11 * cos(_flicker_time * 1.5) + 0.05 * sin(_flicker_time * 3.9)
		candle_glow_left.modulate.a = clampf(f1, 0.55, 1.0)
		candle_glow_right.modulate.a = clampf(f2, 0.55, 1.0)


func apply_preset(new_preset: StringName, act_number: int = 1) -> void:
	preset_id = new_preset
	var resolved: StringName = new_preset
	if new_preset == &"act_auto":
		match clampi(act_number, 1, 3):
			1: resolved = &"act_1"
			2: resolved = &"act_2"
			3: resolved = &"act_3"

	match resolved:
		&"main_menu":
			sky_void.color = Color(0.031, 0.027, 0.035, 1.0)
			stone_horizon.color = Color(0.055, 0.047, 0.055, 1.0)
			blood_banner_left.visible = true
			blood_banner_right.visible = true
			enable_candlelight = true
			enable_fog = true
			enable_rain = false
			enable_smoke = true
			enable_embers = true
		&"act_1":
			# Haunted forest & desolate ruined marches
			sky_void.color = Color(0.035, 0.043, 0.039, 1.0)
			stone_horizon.color = Color(0.059, 0.067, 0.059, 1.0)
			blood_banner_left.visible = false
			blood_banner_right.visible = false
			enable_candlelight = true
			enable_fog = true
			enable_rain = true
			enable_smoke = false
			enable_embers = true
		&"act_2":
			# Withered stone kingdom & fallen cathedral banners
			sky_void.color = Color(0.047, 0.039, 0.043, 1.0)
			stone_horizon.color = Color(0.075, 0.063, 0.063, 1.0)
			blood_banner_left.visible = true
			blood_banner_right.visible = true
			enable_candlelight = true
			enable_fog = true
			enable_rain = false
			enable_smoke = true
			enable_embers = true
		&"act_3":
			# Hollow Obsidian Throne & burning ash vault
			sky_void.color = Color(0.031, 0.024, 0.031, 1.0)
			stone_horizon.color = Color(0.063, 0.043, 0.047, 1.0)
			blood_banner_left.visible = true
			blood_banner_right.visible = true
			enable_candlelight = true
			enable_fog = true
			enable_rain = false
			enable_smoke = true
			enable_embers = true
		&"rest":
			sky_void.color = Color(0.043, 0.035, 0.031, 1.0)
			stone_horizon.color = Color(0.078, 0.059, 0.047, 1.0)
			blood_banner_left.visible = false
			blood_banner_right.visible = false
			enable_candlelight = true
			enable_fog = false
			enable_rain = false
			enable_smoke = true
			enable_embers = true
		_:
			sky_void.color = DesignTokens.BG_OBSIDIAN
			stone_horizon.color = DesignTokens.BG_INSET
			blood_banner_left.visible = true
			blood_banner_right.visible = false
			enable_candlelight = true
			enable_fog = true
			enable_rain = false
			enable_smoke = true
			enable_embers = false

	if is_node_ready():
		_apply_particle_flags()


func set_custom_textures(far: Texture2D = null, mid: Texture2D = null, near: Texture2D = null) -> void:
	far_texture = far
	mid_texture = mid
	near_texture = near
	if is_node_ready():
		_sync_custom_textures()


func _sync_custom_textures() -> void:
	far_art_rect.texture = far_texture
	far_art_rect.visible = far_texture != null
	mid_art_rect.texture = mid_texture
	mid_art_rect.visible = mid_texture != null
	near_art_rect.texture = near_texture
	near_art_rect.visible = near_texture != null
	gothic_arches.visible = far_texture == null and mid_texture == null
	_apply_particle_flags()


func _apply_particle_flags() -> void:
	var fx_allowed: bool = true
	if Engine.is_editor_hint():
		fx_allowed = true
	candle_glow_left.visible = enable_candlelight and fx_allowed
	candle_glow_right.visible = enable_candlelight and fx_allowed
	fog_particles.emitting = enable_fog and fx_allowed
	fog_particles.visible = enable_fog and fx_allowed
	rain_particles.emitting = enable_rain and fx_allowed
	rain_particles.visible = enable_rain and fx_allowed
	smoke_particles.emitting = enable_smoke and fx_allowed
	smoke_particles.visible = enable_smoke and fx_allowed
	ember_particles.emitting = enable_embers and fx_allowed
	ember_particles.visible = enable_embers and fx_allowed
