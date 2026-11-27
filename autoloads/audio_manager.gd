extends Node
## Centralized Dark-Fantasy Audio Manager (Autoload: AudioManager).
## Handles crossfaded looping music moods, layered environmental ambience,
## positional & UI SFX pools, manifest lookup for user-supplied assets,
## and procedural placeholder AudioStreamWAV synthesis when final assets are absent.

signal music_changed(mood: StringName)
signal ambience_changed(layers: Array[StringName])
signal sfx_triggered(event_id: StringName, bus_name: StringName, positional: bool)

const MUSIC_MANIFEST: Dictionary = {
	&"main_menu": {"path": "res://assets/audio/music/main_menu.ogg", "loop": true, "root_hz": 73.42, "fifth_hz": 110.0, "bell_hz": 293.66},
	&"act_1_explore": {"path": "res://assets/audio/music/act1_forsaken.ogg", "loop": true, "root_hz": 65.41, "fifth_hz": 98.00, "bell_hz": 261.63},
	&"act_2_explore": {"path": "res://assets/audio/music/act2_withered.ogg", "loop": true, "root_hz": 61.74, "fifth_hz": 92.50, "bell_hz": 246.94},
	&"act_3_explore": {"path": "res://assets/audio/music/act3_hollow_throne.ogg", "loop": true, "root_hz": 55.00, "fifth_hz": 82.41, "bell_hz": 220.00},
	&"combat_normal": {"path": "res://assets/audio/music/combat_normal.ogg", "loop": true, "root_hz": 73.42, "fifth_hz": 110.0, "pulse_hz": 2.0},
	&"combat_elite": {"path": "res://assets/audio/music/combat_elite.ogg", "loop": true, "root_hz": 65.41, "fifth_hz": 98.00, "pulse_hz": 2.6},
	&"combat_boss": {"path": "res://assets/audio/music/combat_boss.ogg", "loop": true, "root_hz": 55.00, "fifth_hz": 82.41, "pulse_hz": 3.0},
	&"shop": {"path": "res://assets/audio/music/shop_sanctum.ogg", "loop": true, "root_hz": 82.41, "fifth_hz": 123.47, "bell_hz": 329.63},
	&"rest": {"path": "res://assets/audio/music/rest_hearth.ogg", "loop": true, "root_hz": 69.30, "fifth_hz": 103.83, "bell_hz": 277.18},
	&"victory": {"path": "res://assets/audio/music/victory_fanfare.ogg", "loop": false, "root_hz": 146.83, "fifth_hz": 220.0, "bell_hz": 440.0},
	&"defeat": {"path": "res://assets/audio/music/defeat_dirge.ogg", "loop": false, "root_hz": 55.00, "fifth_hz": 65.41, "bell_hz": 164.81},
}

const AMBIENCE_MANIFEST: Dictionary = {
	&"wind_forsaken": {"path": "res://assets/audio/ambience/wind_forsaken.ogg", "tone": "wind"},
	&"rain_ash": {"path": "res://assets/audio/ambience/rain_ash.ogg", "tone": "rain"},
	&"cathedral_vault": {"path": "res://assets/audio/ambience/cathedral_vault.ogg", "tone": "vault"},
	&"hearth_crackling": {"path": "res://assets/audio/ambience/hearth_crackling.ogg", "tone": "hearth"},
	&"crowd_whisper_cursed": {"path": "res://assets/audio/ambience/crowd_whisper_cursed.ogg", "tone": "whisper"},
}

const SFX_MANIFEST: Dictionary = {
	&"card_draw": {"path": "res://assets/audio/sfx/cards/card_draw.wav", "bus": &"CombatSFX", "kind": "paper_draw"},
	&"card_play": {"path": "res://assets/audio/sfx/cards/card_play.wav", "bus": &"CombatSFX", "kind": "paper_snap"},
	&"card_exhaust": {"path": "res://assets/audio/sfx/cards/card_exhaust.wav", "bus": &"CombatSFX", "kind": "ash_burn"},
	&"card_upgrade": {"path": "res://assets/audio/sfx/cards/card_upgrade.wav", "bus": &"UISFX", "kind": "anvil_chime"},
	&"sword_attack": {"path": "res://assets/audio/sfx/combat/sword_attack.wav", "bus": &"CombatSFX", "kind": "blade_slash"},
	&"enemy_attack": {"path": "res://assets/audio/sfx/combat/enemy_attack.wav", "bus": &"CombatSFX", "kind": "heavy_strike"},
	&"block_gain": {"path": "res://assets/audio/sfx/combat/block_gain.wav", "bus": &"CombatSFX", "kind": "shield_clang"},
	&"take_damage": {"path": "res://assets/audio/sfx/combat/take_damage.wav", "bus": &"CombatSFX", "kind": "impact_thud"},
	&"entity_death": {"path": "res://assets/audio/sfx/combat/entity_death.wav", "bus": &"CombatSFX", "kind": "death_bell"},
	&"relic_activate": {"path": "res://assets/audio/sfx/combat/relic_activate.wav", "bus": &"CombatSFX", "kind": "relic_bell"},
	&"oath_activate": {"path": "res://assets/audio/sfx/combat/oath_activate.wav", "bus": &"CombatSFX", "kind": "oath_chord"},
	&"reward_open": {"path": "res://assets/audio/sfx/progression/reward_open.wav", "bus": &"UISFX", "kind": "reward_chime"},
	&"gold_collect": {"path": "res://assets/audio/sfx/progression/gold_collect.wav", "bus": &"UISFX", "kind": "coin_clink"},
	&"ui_hover": {"path": "res://assets/audio/sfx/ui/ui_hover.wav", "bus": &"UISFX", "kind": "soft_tick"},
	&"ui_click": {"path": "res://assets/audio/sfx/ui/ui_click.wav", "bus": &"UISFX", "kind": "stone_click"},
	&"map_node_select": {"path": "res://assets/audio/sfx/ui/map_node_select.wav", "bus": &"UISFX", "kind": "seal_stamp"},
}

const SAMPLE_RATE: int = 22050
const SFX_POOL_SIZE: int = 8

var current_music_mood: StringName = &""
var current_ambience_layers: Array[StringName] = []
var last_sfx_event: StringName = &""

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music_is_a: bool = true
var _music_fade_tween: Tween

var _ambience_players: Dictionary = {} # layer_id -> AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_idx: int = 0
var _sfx_2d_pool: Array[AudioStreamPlayer2D] = []
var _sfx_2d_pool_idx: int = 0
var _listener_2d: AudioListener2D

var _stream_cache: Dictionary = {}
var _hover_cooldown_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_players()
	if SceneManager != null:
		SceneManager.scene_changed.connect(_on_scene_changed)
	call_deferred("_sync_initial_scene")


func _setup_players() -> void:
	_music_a = AudioStreamPlayer.new()
	_music_a.bus = &"Music"
	_music_a.volume_db = -48.0
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.bus = &"Music"
	_music_b.volume_db = -48.0
	add_child(_music_b)

	_listener_2d = AudioListener2D.new()
	_listener_2d.position = Vector2(960.0, 540.0)
	add_child(_listener_2d)
	_listener_2d.make_current()

	for _i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"UISFX"
		add_child(p)
		_sfx_pool.append(p)

		var p2d := AudioStreamPlayer2D.new()
		p2d.bus = &"CombatSFX"
		p2d.max_distance = 2400.0
		p2d.attenuation = 0.65
		p2d.panning_strength = 1.25
		add_child(p2d)
		_sfx_2d_pool.append(p2d)


func _sync_initial_scene() -> void:
	if not is_inside_tree():
		return
	var current_scene: Node = get_tree().current_scene
	if current_scene != null and current_scene.name == "MainMenu":
		sync_scene_audio(&"main_menu")


func _on_scene_changed(scene_key: StringName) -> void:
	sync_scene_audio(scene_key)


func sync_scene_audio(scene_key: StringName) -> void:
	var act: int = clampi(GameState.current_act if GameState != null else 1, 1, 3)
	match scene_key:
		&"main_menu":
			play_music(&"main_menu")
			play_ambience([&"wind_forsaken", &"cathedral_vault"])
		&"map", &"event", &"treasure":
			var explore_mood := StringName("act_%d_explore" % act)
			play_music(explore_mood)
			if scene_key == &"map":
				play_ambience(_ambience_for_act(act))
			else:
				play_ambience([&"cathedral_vault", &"crowd_whisper_cursed"])
		&"shop":
			play_music(&"shop")
			play_ambience([&"cathedral_vault", &"hearth_crackling"])
		&"rest":
			play_music(&"rest")
			play_ambience([&"hearth_crackling", &"wind_forsaken"])
		&"combat":
			var node_type: int = GameState.current_node_type if GameState != null else GameEnums.MapNodeType.NORMAL_COMBAT
			sync_combat_audio(node_type, act)


func sync_combat_audio(node_type: int, act: int = 1) -> void:
	match node_type:
		GameEnums.MapNodeType.BOSS:
			play_music(&"combat_boss")
			play_ambience([&"cathedral_vault", &"crowd_whisper_cursed"])
		GameEnums.MapNodeType.ELITE_COMBAT:
			play_music(&"combat_elite")
			play_ambience(_ambience_for_act(act))
		_:
			play_music(&"combat_normal")
			play_ambience(_ambience_for_act(act))


static func _ambience_for_act(act: int) -> Array[StringName]:
	match clampi(act, 1, 3):
		1:
			return [&"wind_forsaken", &"rain_ash"]
		2:
			return [&"wind_forsaken", &"cathedral_vault"]
		_:
			return [&"cathedral_vault", &"hearth_crackling"]


func play_music(mood: StringName, fade_seconds: float = 1.1) -> void:
	if not MUSIC_MANIFEST.has(mood):
		return
	if current_music_mood == mood:
		return

	current_music_mood = mood
	music_changed.emit(mood)

	if DisplayServer.get_name() == "headless":
		return

	var stream: AudioStream = _resolve_music_stream(mood)
	if stream == null:
		return

	var incoming: AudioStreamPlayer = _music_b if _active_music_is_a else _music_a
	var outgoing: AudioStreamPlayer = _music_a if _active_music_is_a else _music_b
	_active_music_is_a = not _active_music_is_a

	incoming.stream = stream
	incoming.volume_db = -44.0
	incoming.play()

	if _music_fade_tween != null:
		_music_fade_tween.kill()

	var target_db: float = -10.0
	if fade_seconds <= 0.05:
		incoming.volume_db = target_db
		outgoing.stop()
		return

	_music_fade_tween = create_tween().set_parallel(true)
	_music_fade_tween.tween_property(incoming, "volume_db", target_db, fade_seconds)
	if outgoing.playing:
		_music_fade_tween.tween_property(outgoing, "volume_db", -48.0, fade_seconds)
		_music_fade_tween.chain().tween_callback(outgoing.stop)


func stop_music(fade_seconds: float = 0.6) -> void:
	current_music_mood = &""
	if DisplayServer.get_name() == "headless":
		return
	if _music_fade_tween != null:
		_music_fade_tween.kill()
	_music_fade_tween = create_tween().set_parallel(true)
	for p in [_music_a, _music_b]:
		if p.playing:
			_music_fade_tween.tween_property(p, "volume_db", -48.0, fade_seconds)
			_music_fade_tween.chain().tween_callback(p.stop)


func play_ambience(layers: Array[StringName], fade_seconds: float = 1.2) -> void:
	current_ambience_layers = layers.duplicate()
	ambience_changed.emit(current_ambience_layers)

	if DisplayServer.get_name() == "headless":
		return

	# Fade out inactive layers
	for existing_id in _ambience_players.keys():
		if not layers.has(existing_id):
			var old_p: AudioStreamPlayer = _ambience_players[existing_id]
			if is_instance_valid(old_p) and old_p.playing:
				var tw: Tween = create_tween()
				tw.tween_property(old_p, "volume_db", -48.0, fade_seconds)
				tw.tween_callback(old_p.stop)

	# Fade in requested layers
	for layer_id in layers:
		if not AMBIENCE_MANIFEST.has(layer_id):
			continue
		var p: AudioStreamPlayer
		if _ambience_players.has(layer_id):
			p = _ambience_players[layer_id]
		else:
			p = AudioStreamPlayer.new()
			p.bus = &"Ambience"
			p.volume_db = -48.0
			add_child(p)
			_ambience_players[layer_id] = p

		var stream: AudioStream = _resolve_ambience_stream(layer_id)
		if stream == null:
			continue
		if p.stream != stream or not p.playing:
			p.stream = stream
			p.volume_db = -44.0
			p.play()
		var tw_in: Tween = create_tween()
		tw_in.tween_property(p, "volume_db", -16.0, fade_seconds)


func play_sfx(event_id: StringName, screen_pos: Vector2 = Vector2(-1.0, -1.0)) -> void:
	if not SFX_MANIFEST.has(event_id):
		return
	if event_id == &"ui_hover":
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _hover_cooldown_ms < 55:
			return
		_hover_cooldown_ms = now_ms

	var spec: Dictionary = SFX_MANIFEST[event_id]
	var bus_name: StringName = spec.get("bus", &"CombatSFX")
	var positional: bool = (screen_pos.x >= 0.0 and screen_pos.y >= 0.0)
	last_sfx_event = event_id
	sfx_triggered.emit(event_id, bus_name, positional)

	if DisplayServer.get_name() == "headless":
		return

	var stream: AudioStream = _resolve_sfx_stream(event_id)
	if stream == null:
		return

	if positional:
		var vp_rect: Rect2 = get_viewport().get_visible_rect()
		_listener_2d.position = vp_rect.size * 0.5
		var p2d: AudioStreamPlayer2D = _sfx_2d_pool[_sfx_2d_pool_idx]
		_sfx_2d_pool_idx = (_sfx_2d_pool_idx + 1) % SFX_POOL_SIZE
		p2d.bus = bus_name
		p2d.stream = stream
		p2d.global_position = screen_pos
		p2d.pitch_scale = randf_range(0.96, 1.04)
		p2d.volume_db = -6.0
		p2d.play()
	else:
		var p: AudioStreamPlayer = _sfx_pool[_sfx_pool_idx]
		_sfx_pool_idx = (_sfx_pool_idx + 1) % SFX_POOL_SIZE
		p.bus = bus_name
		p.stream = stream
		p.pitch_scale = randf_range(0.97, 1.03) if event_id != &"ui_click" else 1.0
		p.volume_db = -12.0 if event_id == &"ui_hover" else -6.0
		p.play()


func _resolve_music_stream(mood: StringName) -> AudioStream:
	var cache_key := StringName("music:" + String(mood))
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key]

	var spec: Dictionary = MUSIC_MANIFEST[mood]
	var path: String = str(spec["path"])
	if ResourceLoader.exists(path):
		var loaded: AudioStream = load(path) as AudioStream
		if loaded != null:
			_stream_cache[cache_key] = loaded
			return loaded

	var synth: AudioStreamWAV = _build_placeholder_music_wav(spec)
	_stream_cache[cache_key] = synth
	return synth


func _resolve_ambience_stream(layer_id: StringName) -> AudioStream:
	var cache_key := StringName("amb:" + String(layer_id))
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key]

	var spec: Dictionary = AMBIENCE_MANIFEST[layer_id]
	var path: String = str(spec["path"])
	if ResourceLoader.exists(path):
		var loaded: AudioStream = load(path) as AudioStream
		if loaded != null:
			_stream_cache[cache_key] = loaded
			return loaded

	var synth: AudioStreamWAV = _build_placeholder_ambience_wav(str(spec.get("tone", "wind")))
	_stream_cache[cache_key] = synth
	return synth


func _resolve_sfx_stream(event_id: StringName) -> AudioStream:
	var cache_key := StringName("sfx:" + String(event_id))
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key]

	var spec: Dictionary = SFX_MANIFEST[event_id]
	var path: String = str(spec["path"])
	if ResourceLoader.exists(path):
		var loaded: AudioStream = load(path) as AudioStream
		if loaded != null:
			_stream_cache[cache_key] = loaded
			return loaded

	var synth: AudioStreamWAV = _build_placeholder_sfx_wav(str(spec.get("kind", "stone_click")))
	_stream_cache[cache_key] = synth
	return synth


func _build_placeholder_music_wav(spec: Dictionary) -> AudioStreamWAV:
	var duration: float = 4.0
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)

	var root_hz: float = float(spec.get("root_hz", 65.41))
	var fifth_hz: float = float(spec.get("fifth_hz", 98.0))
	var bell_hz: float = float(spec.get("bell_hz", 0.0))
	var pulse_hz: float = float(spec.get("pulse_hz", 0.0))
	var should_loop: bool = bool(spec.get("loop", true))

	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		# Integer-aligned cycle frequencies inside 4.0s ensure zero seam click on loop
		var f_root: float = round(root_hz * duration) / duration
		var f_fifth: float = round(fifth_hz * duration) / duration
		var pad: float = sin(TAU * f_root * t) * 0.48 + sin(TAU * f_root * 2.0 * t) * 0.14 + sin(TAU * f_fifth * t) * 0.24
		if bell_hz > 0.0:
			var f_bell: float = round(bell_hz * duration) / duration
			var bell_env: float = exp(-fmod(t, 4.0) * 1.6) * 0.16
			pad += sin(TAU * f_bell * t) * bell_env
		if pulse_hz > 0.0:
			var beat_phase: float = fmod(t * pulse_hz, 1.0)
			var drum_env: float = exp(-beat_phase * 14.0) * 0.28
			pad += sin(TAU * 52.0 * t) * drum_env
		var env: float = 1.0 if should_loop else clampf(sin(PI * t / duration), 0.0, 1.0)
		var sample_i: int = clampi(int(pad * env * 0.28 * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample_i)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if should_loop else AudioStreamWAV.LOOP_DISABLED
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav


func _build_placeholder_ambience_wav(tone: String) -> AudioStreamWAV:
	var duration: float = 3.0
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)

	var lp: float = 0.0
	var hp: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tone)

	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.035 if tone == "wind" or tone == "vault" else 0.12)
		hp = white - lp
		var sig: float = 0.0
		match tone:
			"rain":
				sig = hp * 0.22 + lp * 0.14
			"hearth":
				var crackle: float = white * 0.28 if rng.randf() < 0.002 else 0.0
				sig = lp * 0.24 + crackle
			"vault", "whisper":
				sig = lp * 0.22 + sin(TAU * 54.0 * t) * 0.08
			_:
				var gust: float = 0.55 + 0.45 * sin(TAU * (1.0 / duration) * t)
				sig = lp * 0.30 * gust
		# Crossfade ends for smooth seamless loop
		var fade_samples: int = 800
		var edge: float = 1.0
		if i < fade_samples:
			edge = float(i) / float(fade_samples)
		elif i > count - fade_samples:
			edge = float(count - i) / float(fade_samples)
		var sample_i: int = clampi(int(sig * edge * 0.35 * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample_i)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav


func _build_placeholder_sfx_wav(kind: String) -> AudioStreamWAV:
	var duration: float = 0.18
	match kind:
		"soft_tick": duration = 0.04
		"stone_click", "paper_draw": duration = 0.09
		"ash_burn", "relic_bell": duration = 0.32
		"anvil_chime", "reward_chime", "oath_chord": duration = 0.38
		"death_bell": duration = 0.55

	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var lp: float = 0.0

	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = float(i) / float(maxi(1, count))
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.18)
		var sig: float = 0.0

		match kind:
			"soft_tick":
				sig = sin(TAU * 620.0 * t) * exp(-u * 12.0) * 0.35
			"stone_click":
				sig = (sin(TAU * 210.0 * t) * 0.5 + lp * 0.5) * exp(-u * 10.0)
			"seal_stamp":
				sig = (sin(TAU * 135.0 * t) * 0.65 + lp * 0.35) * exp(-u * 8.0)
			"paper_draw":
				sig = (noise - lp) * sin(PI * u) * 0.38
			"paper_snap":
				sig = ((noise - lp) * 0.6 + sin(TAU * 165.0 * t) * 0.4) * exp(-u * 9.0)
			"ash_burn":
				sig = ((noise - lp) * 0.55 + sin(TAU * lerpf(240.0, 90.0, u) * t) * 0.35) * exp(-u * 4.5)
			"blade_slash":
				var freq: float = lerpf(920.0, 220.0, u)
				sig = (sin(TAU * freq * t) * 0.55 + (noise - lp) * 0.45) * exp(-u * 7.5)
			"heavy_strike":
				var freq_h: float = lerpf(320.0, 75.0, u)
				sig = (sin(TAU * freq_h * t) * 0.70 + noise * 0.30) * exp(-u * 6.5)
			"shield_clang":
				sig = (sin(TAU * 380.0 * t) * 0.5 + sin(TAU * 575.0 * t) * 0.35) * exp(-u * 7.0)
			"impact_thud":
				sig = (sin(TAU * lerpf(150.0, 52.0, u) * t) * 0.8 + lp * 0.2) * exp(-u * 8.0)
			"death_bell":
				sig = (sin(TAU * 110.0 * t) * 0.6 + sin(TAU * 164.8 * t) * 0.35 + sin(TAU * 220.0 * t) * 0.2) * exp(-u * 4.2)
			"relic_bell":
				sig = (sin(TAU * 587.3 * t) * 0.55 + sin(TAU * 880.0 * t) * 0.35) * exp(-u * 5.5)
			"oath_chord":
				sig = (sin(TAU * 146.8 * t) * 0.5 + sin(TAU * 220.0 * t) * 0.4 + sin(TAU * 293.6 * t) * 0.25) * exp(-u * 4.0)
			"anvil_chime", "reward_chime":
				sig = (sin(TAU * 440.0 * t) * 0.45 + sin(TAU * 659.2 * t) * 0.4 + sin(TAU * 880.0 * t) * 0.25) * exp(-u * 5.0)
			"coin_clink":
				var second: float = 0.0 if u < 0.35 else exp(-(u - 0.35) * 14.0) * sin(TAU * 1480.0 * t)
				sig = (sin(TAU * 1240.0 * t) * exp(-u * 12.0) + second) * 0.45
			_:
				sig = sin(TAU * 260.0 * t) * exp(-u * 8.0)

		var sample_i: int = clampi(int(sig * 0.55 * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample_i)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav
