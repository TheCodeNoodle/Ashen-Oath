# Ashen Oath — Windows Export & Steam Preparation Guide

## 1. Application Metadata & Export Preset

- **Project Metadata (`project.godot`)**:
  - `application/config/name`: `Ashen Oath`
  - `application/config/version`: `1.0.0`
  - `audio/buses/default_bus_layout`: `res://default_bus_layout.tres` (`Master`, `Music`, `SFX`)
- **Windows Export Preset (`export_presets.cfg`)**:
  - Preset Name: `Windows Desktop` (`x86_64`)
  - Output Path: `build/windows/AshenOath.exe`
  - `binary_format/embed_pck=true` (single-executable distribution)
  - Excludes automated test scenes (`tests/*`) and documentation (`docs/*`) from the release package.
  - Product Metadata: `Ashen Oath`, version `1.0.0.0`.

---

## 2. Building the Windows Release Executable

### Prerequisites
Install the **Godot 4.4.1.stable** export templates in:
`%APPDATA%\Godot\export_templates\4.4.1.stable\`

*(Optional for custom `.exe` icon / PE version resource stamping: download `rcedit` and set its path in Godot **Editor -> Editor Settings -> Export -> Windows -> rcedit**.)*

### CLI Build Command
```powershell
& "C:\Users\Mohamed\Desktop\Godot_v4.4.1.exe" --headless --path "c:\Users\Mohamed\Documents\AshenOath" --export-release "Windows Desktop" "build/windows/AshenOath.exe"
```

### Editor GUI Build
1. Open `project.godot` in Godot 4.4.1.
2. Go to **Project -> Export...**
3. Select **Windows Desktop** and click **Export Project...** -> save to `build/windows/AshenOath.exe` (with **Export With Debug** unchecked).

---

## 3. Steamworks & Steam Cloud Preparation

### Optional Steamworks Integration (`autoloads/steam_manager.gd`)
- `SteamManager` checks `Engine.has_singleton("Steam")` at runtime.
- When running outside Steam (standalone/QA), `SteamManager.is_steam_active` is `false` and achievements persist locally in `user://meta_progress.json` with zero external dependencies.
- To enable live Steamworks in a Steam distribution:
  1. Add the **GodotSteam** GDExtension for Godot 4.4 to `res://addons/godotsteam/`.
  2. Set `SteamManager.STEAM_APP_ID` in `autoloads/steam_manager.gd` to your assigned Steam App ID (replace `480`).
  3. Define the matching achievement API names in Steamworks Partner Dashboard:
     - `ACH_FIRST_BLOOD`
     - `ACH_ACT_1_BOSS`
     - `ACH_ACT_2_BOSS`
     - `ACH_ACT_3_VICTORY`
     - `ACH_OATHBOUND`
     - `ACH_RELIC_HUNTER`
     - `ACH_CARD_MASTER`
  4. Include `steam_api64.dll` (and `steam_appid.txt` only for local dev testing, never in Steam depots) alongside `AshenOath.exe`.

### Steam Cloud Compatibility
All persistent user files are written exclusively to Godot's `user://` directory using portable JSON/INI formats and ID-based references:
- `user://save_run.json` (active run autosave)
- `user://save_run.json.bak` (automatic backup save for corruption recovery)
- `user://meta_progress.json` (discovered cards/relics/Oaths, lifetime stats, local achievements)
- `user://settings.cfg` (audio buses, fullscreen, resolution, VSync, combat speed)

In **Steamworks -> App Admin -> Cloud -> Auto-Cloud**, configure:
- **Root**: `WinAppDataRoaming`
- **Subdirectory**: `Godot/app_userdata/Ashen Oath`
- **Pattern**: `*.json`, `*.bak`, `*.cfg`

---

## 4. Pre-Release QA Verification

Run all three headless automated suites before tagging a release:
```powershell
& "C:\Users\Mohamed\Desktop\Godot_v4.4.1.exe" --headless --path "c:\Users\Mohamed\Documents\AshenOath" "res://tests/test_combat.tscn"
& "C:\Users\Mohamed\Desktop\Godot_v4.4.1.exe" --headless --path "c:\Users\Mohamed\Documents\AshenOath" "res://tests/test_content_and_balance.tscn"
& "C:\Users\Mohamed\Desktop\Godot_v4.4.1.exe" --headless --path "c:\Users\Mohamed\Documents\AshenOath" "res://tests/test_release_qa.tscn"
```
