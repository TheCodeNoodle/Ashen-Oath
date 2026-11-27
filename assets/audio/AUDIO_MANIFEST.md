# ASHEN OATH — AUDIO ASSET MANIFEST

Drop final original or properly licensed audio files into the exact paths listed below.
When a file exists at a manifest path, `AudioManager` automatically loads and plays it instead of the procedural placeholder waveform—no code edits required.

---

## Audio Bus Architecture (`default_bus_layout.tres`)

| Bus Name | Parent | Controlled By | Purpose |
| --- | --- | --- | --- |
| `Master` | — | `SettingsManager.master_volume` | Overall output gain |
| `Music` | `Master` | `SettingsManager.music_volume` | Dynamic crossfading soundtrack |
| `SFX` | `Master` | Parent submix (`SettingsManager.sfx_volume`) | Shared SFX group bus |
| `CombatSFX` | `SFX` | `SettingsManager.combat_sfx_volume` | Cards, strikes, blocks, damage, relics, Oaths |
| `UISFX` | `SFX` | `SettingsManager.ui_sfx_volume` | Menus, map nodes, rewards, gold, buttons |
| `Ambience` | `Master` | `SettingsManager.ambience_volume` | Layered wind, rain, cathedral, hearth loops |

---

## Music Tracks (`res://assets/audio/music/`)

Expected format: **OGG Vorbis (`.ogg`)**, 44.1 / 48 kHz stereo. Set **Loop = ON** on looping tracks in Godot's Import dock (`loop = true`).

| Mood Key | Asset Path | Musical Style & Intended Use | Loop | Trigger Condition |
| --- | --- | --- | --- | --- |
| `main_menu` | `res://assets/audio/music/main_menu.ogg` | Low Gregorian-inspired male choir drone, muted cello ostinato, distant bronze bell | Yes | Title screen (`MainMenu`) |
| `act_1_explore` | `res://assets/audio/music/act1_forsaken.ogg` | Sparse bowed viola, hollow frame drum, mournful cello drone | Yes | Act I Map, Event, and Treasure (`The Forsaken Lands`) |
| `act_2_explore` | `res://assets/audio/music/act2_withered.ogg` | Muted harpsichord motif, low viola lament, slow ritual bell pulse | Yes | Act II Map, Event, and Treasure (`The Withered Kingdom`) |
| `act_3_explore` | `res://assets/audio/music/act3_hollow_throne.ogg` | Dark cathedral drone, ominous choral swells, iron chimes | Yes | Act III Map, Event, and Treasure (`The Hollow Throne`) |
| `combat_normal` | `res://assets/audio/music/combat_normal.ogg` | Driving medieval frame drum, staccato cello, tense dark strings | Yes | Normal combat encounters (`CombatScene`) |
| `combat_elite` | `res://assets/audio/music/combat_elite.ogg` | Heavy bronze bells, aggressive string ostinato, dark choral chants | Yes | Elite combat encounters (`CombatScene`) |
| `combat_boss` | `res://assets/audio/music/combat_boss.ogg` | Full dark orchestral drone, solemn choir swells, war drums, tolling bells | Yes | Act Boss & Hollow King encounters (`CombatScene`) |
| `shop` | `res://assets/audio/music/shop_sanctum.ogg` | Quiet plucked lute & muted harpsichord over a warm low drone | Yes | Merchant Shop (`ShopScene`) |
| `rest` | `res://assets/audio/music/rest_hearth.ogg` | Sparse warm cello sustains, gentle lute/harp cadence | Yes | Rest Site (`RestScene`) |
| `victory` | `res://assets/audio/music/victory_fanfare.ogg` | Solemn bell & low brass/choral resolution sting | No | Combat Victory / Run Victory |
| `defeat` | `res://assets/audio/music/defeat_dirge.ogg` | Fading solo cello lament & tolling death bell | No | Player death / Defeat overlay |

---

## Environmental Ambience Loops (`res://assets/audio/ambience/`)

Expected format: **OGG Vorbis (`.ogg`)**, stereo, seamless **Loop = ON**. Up to 2 layers crossfade simultaneously.

| Layer Key | Asset Path | Intended Use | Loop | Trigger Condition |
| --- | --- | --- | --- | --- |
| `wind_forsaken` | `res://assets/audio/ambience/wind_forsaken.ogg` | Cold hollow wind through ruined stone & dead woods | Yes | Main Menu, Act I & Act II exploration/combat |
| `rain_ash` | `res://assets/audio/ambience/rain_ash.ogg` | Fine steady cold drizzle over stone | Yes | Act I Map & Combat (`EnvironmentStage` rain enabled) |
| `cathedral_vault` | `res://assets/audio/ambience/cathedral_vault.ogg` | Deep stone chamber reverberation & distant creaks | Yes | Main Menu, Act II/III, Shop, Event, Treasure |
| `hearth_crackling` | `res://assets/audio/ambience/hearth_crackling.ogg` | Low crackling fire, coals, & warm soot crackle | Yes | Rest Site, Shop, Act III brazier chambers |
| `crowd_whisper_cursed` | `res://assets/audio/ambience/crowd_whisper_cursed.ogg` | Subtle distant spectral murmur & ritual hum | Yes | Boss encounters & Cursed Events |

---

## Sound Effects (`res://assets/audio/sfx/`)

Expected format: **WAV (`.wav`)** uncompressed PCM (16-bit, 44.1 / 48 kHz) or low-latency **OGG**, **Loop = OFF** (one-shot).

| Event Key | Asset Path | Bus | Positional | Trigger Condition |
| --- | --- | --- | --- | --- |
| `card_draw` | `res://assets/audio/sfx/cards/card_draw.wav` | `CombatSFX` | No | Drawing a card into hand (`CombatManager.draw_cards`) |
| `card_play` | `res://assets/audio/sfx/cards/card_play.wav` | `CombatSFX` | Optional | Playing any Skill/Power or card placement |
| `card_exhaust` | `res://assets/audio/sfx/cards/card_exhaust.wav` | `CombatSFX` | Optional | Card exhausted during play or turn end |
| `card_upgrade` | `res://assets/audio/sfx/cards/card_upgrade.wav` | `UISFX` | No | Upgrading a card at Rest Site or Deck modal |
| `sword_attack` | `res://assets/audio/sfx/combat/sword_attack.wav` | `CombatSFX` | Yes (Target) | Playing an Attack card or dealing attack damage |
| `enemy_attack` | `res://assets/audio/sfx/combat/enemy_attack.wav` | `CombatSFX` | Yes (Enemy) | Enemy executes Attack / Multi-Attack intent |
| `block_gain` | `res://assets/audio/sfx/combat/block_gain.wav` | `CombatSFX` | Yes (Owner) | Player or enemy gains Block |
| `take_damage` | `res://assets/audio/sfx/combat/take_damage.wav` | `CombatSFX` | Yes (Target) | Player or enemy takes unblocked HP damage |
| `entity_death` | `res://assets/audio/sfx/combat/entity_death.wav` | `CombatSFX` | Yes (Target) | Enemy slain or player drops to 0 HP |
| `relic_activate` | `res://assets/audio/sfx/combat/relic_activate.wav` | `CombatSFX` | No | Relic effect triggers in combat (`RelicData`) |
| `oath_activate` | `res://assets/audio/sfx/combat/oath_activate.wav` | `CombatSFX` | No | Gaining/spending Oath Charges or swearing an Oath |
| `reward_open` | `res://assets/audio/sfx/progression/reward_open.wav` | `UISFX` | No | Claiming Treasure chest or opening Victory rewards |
| `gold_collect` | `res://assets/audio/sfx/progression/gold_collect.wav` | `UISFX` | No | Gaining or spending Gold (combat, shop, treasure) |
| `ui_hover` | `res://assets/audio/sfx/ui/ui_hover.wav` | `UISFX` | No | Subtle parchment/iron hover on cards or menu buttons |
| `ui_click` | `res://assets/audio/sfx/ui/ui_click.wav` | `UISFX` | No | Standard button press / modal click |
| `map_node_select` | `res://assets/audio/sfx/ui/map_node_select.wav` | `UISFX` | No | Selecting a connected node on the Act Map |
