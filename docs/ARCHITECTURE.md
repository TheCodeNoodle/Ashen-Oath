# Ashen Oath — Architecture Documentation

## 1. Overview

**Ashen Oath** is structured around a strict separation between:
- **Data (`res://data/`)**: Godot `Resource` classes and `.tres` files that define cards, enemies, and relics.
- **Persistent State & Services (`res://autoloads/`)**: Singletons for run state, scene transitions, and save/load persistence.
- **Gameplay Logic (`res://core/`)**: Pure GDScript systems such as `CombatManager` and shared enums (`GameEnums`), independent of UI nodes.
- **Presentation (`res://scenes/`)**: UI and scene controllers that listen to signals and forward player input.

---

## 2. Folder Structure

```text
res://
├── project.godot                   # Godot 4.4 config, autoloads, display settings
├── autoloads/
│   ├── game_state.gd               # Autoload: GameState
│   ├── scene_manager.gd            # Autoload: SceneManager
│   └── save_manager.gd             # Autoload: SaveManager
├── core/
│   ├── enums.gd                    # GameEnums (CardType, Rarity, CombatState, etc.)
│   └── combat_manager.gd           # CombatManager state machine & pile controller
├── data/
│   ├── resources/
│   │   ├── card_data.gd            # CardData Resource script
│   │   ├── enemy_data.gd           # EnemyData Resource script
│   │   └── relic_data.gd           # RelicData Resource script
│   ├── cards/                      # .tres card assets (e.g. strike.tres, defend.tres)
│   ├── enemies/                    # .tres enemy assets (e.g. ash_cultist.tres)
│   └── relics/                     # .tres relic assets (e.g. cracked_sigil.tres)
├── scenes/
│   └── main_menu/
│       ├── main_menu.tscn          # Placeholder Main Menu (New Run, Continue, Quit)
│       └── main_menu.gd
└── docs/
    └── ARCHITECTURE.md
```

---

## 3. System Interactions

```text
┌────────────────────┐        start_new_run() / signals        ┌────────────────────┐
│     MainMenu       │ ──────────────────────────────────────▶ │     GameState      │
│ (scenes/main_menu) │ ◀────────────────────────────────────── │     (Autoload)     │
└─────────┬──────────┘                                         └─────────┬──────────┘
          │                                                              │
          │ change_scene()                                               │ to_save_dict()
          ▼                                                              │ from_save_dict()
┌────────────────────┐                                                   ▼
│   SceneManager     │                                         ┌────────────────────┐
│    (Autoload)      │                                         │    SaveManager     │
└─────────┬──────────┘                                         │     (Autoload)     │
          │ loads                                                └─────────┬──────────┘
          ▼                                                                │ indexes .tres by ID
┌────────────────────┐      reads deck/HP/energy/relics                    ▼
│   CombatScene      │ ◀── signals ──▶  CombatManager          ┌────────────────────┐
│ (future UI scene)  │                  (core/combat_manager)  │  Data Resources    │
└────────────────────┘                                         │  (res://data/)     │
                                                               └────────────────────┘
```

### Autoload Singletons (Order in `project.godot`)
1. **`GameState` (`autoloads/game_state.gd`)**
   - Single source of truth for the active run: `run_seed`, `current_act` (1–3), `current_floor`, `active_oath_id`, `current_hp`, `max_hp`, `gold`, `base_energy`, `oath_charges`, `max_oath_charges`, `master_deck`, `relics`, and `map_state`.
   - Emits signals (`hp_changed`, `gold_changed`, `oath_charges_changed`, `deck_updated`, `relic_added`, `act_changed`, `run_started`, `run_ended`) whenever run state mutates.
   - Serializes/deserializes cleanly via `to_save_dict()` and `from_save_dict()`.

2. **`SceneManager` (`autoloads/scene_manager.gd`)**
   - Centralizes scene paths in `SCENES` (`&"main_menu"`, `&"map"`, `&"combat"`).
   - Provides `has_scene(scene_key)` and `change_scene(scene_key, fade_duration)` with a built-in `CanvasLayer` fade overlay.
   - Emits `scene_changing` and `scene_changed`.

3. **`SaveManager` (`autoloads/save_manager.gd`)**
   - Saves active runs to `user://save_run.json` and settings to `user://settings.cfg`.
   - Stores **resource IDs** (`StringName`) instead of object references so save files remain resilient as `.tres` files evolve.
   - Automatically indexes `.tres` files in `res://data/cards/` and `res://data/relics/` by their `id` field when loading a run.

### Core Gameplay Architecture
- **`CombatManager` (`core/combat_manager.gd`)**
  - Implements an explicit turn-based state machine (`GameEnums.CombatState`: `INACTIVE`, `INITIALIZING`, `PLAYER_TURN`, `ENEMY_TURN`, `VICTORY`, `DEFEAT`).
  - Owns `draw_pile`, `hand`, `discard_pile`, `exhaust_pile`, `current_energy`, `player_block`, `player_statuses`, and `active_enemies`.
  - Handles reshuffling `discard_pile` into `draw_pile`, `ethereal`/`retain`/`exhausts` card flow, turn transitions, and enemy intent rolling.
  - Emits signals so future Combat UI never contains combat rules.

---

## 4. Data-Driven Workflow (For Designer & Artist)

All cards, enemies, and relics are Godot `Resource` assets:
- **To create a card**: In the Godot FileSystem dock, right-click `res://data/cards/` -> **Create New -> Resource -> `CardData`**, assign a unique `id` (e.g., `ash_cleave`), fill in stats/cost/keywords in the Inspector, and save as `.tres`.
- **To create an enemy**: Create an `EnemyData` `.tres` in `res://data/enemies/`, set `max_hp`, `act`, `is_elite`/`is_boss`, and define predictable `ai_states` + `initial_state` (or sequential `intent_pattern`).
- **To create a relic**: Create a `RelicData` `.tres` in `res://data/relics/`, set `trigger` (`GameEnums.RelicTrigger`) and `effect_params`.
- **To add final artwork**: Assign textures to `CardData.artwork`, `EnemyData.sprite`, or `RelicData.icon` in the Inspector. When `null`, gameplay and UI use placeholder shapes/labels.

---

## 5. Implemented vs. Remaining Milestones

### Implemented
- **Core Combat Loop (`core/combat_manager.gd`)**: Draw/hand/discard/exhaust piles, reshuffling, energy & Oath Charge consumption, targeting validation, block absorption, player HP persistence, enemy HP resets, and victory/defeat detection.
- **Status Effects & Keywords**: `Vulnerable` (+50% attack damage taken), `Weak` (-25% attack damage dealt), `Burn` (end-of-owner-turn damage), `Bleed` (damage when performing an attack), `Strength`, `Dexterity`, `Frail`, `Retain`, `Exhaust`, and `Ethereal`.
- **Predictable Enemy State Machines (`EnemyData`)**: `Hollow Soldier`, `Grave Archer`, `Oathbound Knight`, and `Ashen Priest`, with synchronized intentions and actions.
- **Relic Triggers**: `Broken Crown` (`ON_COMBAT_START` +1 Oath Charge).
- **Placeholder Combat UI (`scenes/combat/combat_scene.tscn`)** & **Automated Tests (`tests/test_combat.tscn`)**.

### Remaining (Next Milestones)
1. **Oath System (`OathData` Resource)** — Run-modifying Oaths and player Oath Charge spender cards/abilities.
2. **Branching Map & 3-Act Progression (`scenes/map/map_scene.tscn`)** — Map generation and node types (Combat, Elite, Event, Rest, Shop, Boss).
3. **Card Rewards, Shop, Events, Rest Site, & Meta-Progression** — Not yet implemented.
4. **Final Visuals & Audio** — Pending artist assets.
