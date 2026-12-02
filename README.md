# Level Soundtrack Selector

A mod for **Crypt of the NecroDancer (Synchrony DLC)** that lets you pick a custom soundtrack artist for every individual level — including separate **Cold** and **Hot** layers in Zone 3 — as well as every boss and the lobby, complete with live in-menu track previews and a curated default playlist.

**mod.io page:** https://mod.io/g/crypt/m/levelsoundtrack

---

## Features

- **Per-level artist selection** for the Lobby, Zones 1–5 (`1-1` through `5-3`), all Main Bosses, and all Story Bosses.
- **Independent Zone 3 Cold & Hot tracks** — assign different artists to the Cold and Hot layers of `3-1`, `3-2`, and `3-3` with automatic volume normalization and alternate-rhythm beatmap support.
- **Live in-menu audio preview** — hover any level or scroll through the artist dropdown in the Lobby or Main Menu to preview tracks in real time (unmuffled in the Lobby, with isolated Zone 3 Cold/Hot layers and active Coral Riff / Fortissimole extra layers).
- **Flexible fallback & randomization**:
  - **By Character** — delegates a level back to Player 1's configured character soundtrack.
  - **Random** — picks a deterministic random available artist per seed/floor (with separate rolls for Zone 3 Cold and Hot).
- **Curated default playlist** — ships with a hand-picked mix of artists out of the box, plus one-click actions to reset to the mod preset or switch all levels to **By Character**.
- **Native UI integration** — accessible directly from the vanilla **Change soundtrack** menu (`Options → Audio options → Change soundtrack → Level soundtracks...`) and from **Mod options** (`Options → Mod options → Level Soundtrack Selector`), with search support and English / Russian localization.

---

## Installation

### Option 1: Install via mod.io (Recommended)

1. Open the mod page on mod.io: **https://mod.io/g/crypt/m/levelsoundtrack** and subscribe, **or** search for **Level Soundtrack Selector** directly in-game via **Customize → Mods → Browse**.
2. In **Crypt of the NecroDancer (Synchrony)**, go to **Customize → Mods**.
3. Enable **Level Soundtrack Selector**.

### Option 2: Manual Installation (GitHub)

1. Clone this repository (or download and extract the ZIP) into your Synchrony local mods directory:
   - **Windows:** `%LOCALAPPDATA%\NecroDancer\mods\LevelSoundtrack`
   - **macOS:** `~/Library/Application Support/NecroDancer/mods/LevelSoundtrack`
   - **Linux:** `~/.local/share/NecroDancer/mods/LevelSoundtrack`

   For example, on Windows (PowerShell):
   ```powershell
   git clone https://github.com/robprane/necrodancer-level-soundtrack-selector-mod.git "$env:LOCALAPPDATA\NecroDancer\mods\LevelSoundtrack"
   ```
2. Launch the game with the **Synchrony** DLC enabled.
3. Open **Customize → Mods** and enable **Level Soundtrack Selector**.

> **Tip for development:** When installed as an unpacked local mod, Synchrony supports hot-reloading script edits without restarting the game.

---

## Usage

Open the selector menu in either of two ways:
- **Options → Audio options → Change soundtrack → Level soundtracks...**
- **Options → Mod options → Level Soundtrack Selector → Change level soundtrack**

From the menu you can:
- Select an artist (or **By Character** / **Random**) for the Lobby, any floor `1-1`–`5-3`, Zone 3 Cold/Hot variants, Main Bosses, and Story Bosses.
- Preview tracks live as you browse levels and dropdown options (available in the Lobby and Main Menu).
- Use **Reset to default playlist** to restore the mod's curated defaults, or **Set all levels to: By Character** to revert every level to standard character-based music.

---

## Default Playlist

| Level | Default Artist | Track |
| :--- | :--- | :--- |
| **Lobby** | `RANDOM` | Random artist |
| **1-1** | `RANDOM` | Random artist |
| **1-2** | `OC_REMIX` | Crypteque (1-2 Remix) |
| **1-3** | `A_RIVAL` | Mausoleum Mash (1-3 Remix) |
| **2-1** | `FAMILYJULES7X` | Blaze Hazard (2-1) |
| **2-2** | `A_RIVAL` | Grave Throbbing (2-2 Remix) |
| **2-3** | `GIRLFRIEND_RECORDS` | Portabellohead (2-3 Remix) |
| **3-1 Cold / Hot** | `A_RIVAL` | Igneous Rock (3-1 Remix) |
| **3-2 Cold / Hot** | `FAMILYJULES7X` | Heart of the Flame (3-2) |
| **3-3 Cold / Hot** | `DANNY_B` | A Hot Mess (3-3) |
| **4-1** | `A_RIVAL` | Styx and Stones (4-1 Remix) |
| **4-2** | `GIRLFRIEND_RECORDS` | Heart of the Crypt (4-2 Remix) |
| **4-3** | `DANNY_B` | The Wight to Remain (4-3) |
| **5-1** | `RANDOM` | Random artist |
| **5-2** | `A_RIVAL` | Power Cords (5-2 Remix) |
| **5-3** | `DANNY_B` | Six Feet Thunder (5-3) |
| **All Bosses** | `RANDOM` | Random artist |

---

## How It Works

All mod logic lives in [`scripts/LevelSoundtrack.lua`](scripts/LevelSoundtrack.lua) and integrates with Synchrony's event and settings pipeline:

1. **Settings Persistence (`Settings.user.table`)**
   - Registers a hidden user setting (`mod.LevelSoundtrack.levels`) persisted automatically in `SynchronyOptions.lua`.
   - Uses a diff-based serializer that only writes entries differing from the mod's defaults (storing artist enum names or `"CHARACTER"`), keeping the saved config compact and resilient across game updates.

2. **Track Resolution (`event.musicTrack`)**
   - **`applyLevelSoundtrack`** (`order = "alternateRhythm", sequence = -10`): Runs before Synchrony resolves zone/boss/variant layers. It maps the current track (`ZONE`, `BOSS`, or `LOBBY`) to a level key (`1-1`..`5-3`, `3-X_c`/`3-X_h`, `boss_<id>`, `lobby`) and resolves the configured artist:
     - **Specific artist**: used directly if installed/available, otherwise falls back safely.
     - **`By Character`**: looks up Player 1's character soundtrack setting (falling back to the character's default artist or global default).
     - **`RANDOM`**: hashes the level key and uses `Random.noise2(seed, floor + salt, #availableArtists)` for deterministic per-run selection among available, non-excluded artists.
   - **`applyZone3ColdLayer`** (`order = "zone", sequence = 1`): When Zone 3 Cold and Hot resolve to different artists, runs right after Synchrony builds `ev.layers` and replaces the `COLD + MAIN` audio layer file with the Cold artist's track, adjusts its volume by the `coldVolume / hotVolume` ratio, checks alternate-rhythm permissions, and swaps the beatmap when an alternate-rhythm artist is involved.

3. **In-Menu Live Preview (`event.tick`, `event.musicPlay`, `event.musicTrack`)**
   - Tracks the currently focused level entry and artist dropdown selection every menu tick while in the Lobby or Main Menu, crossfading (`0.35s`) into the previewed track.
   - Resets playback time to `0` (`resetPreviewMusicTime`) when switching to a different floor/boss, while keeping playback synchronized in place when comparing artists for the same track (including between `3-X Cold` and `3-X Hot`).
   - Isolates the previewed Cold or Hot layer at full volume (`previewIsolateZone3Layer`) and promotes Coral Riff tentacle layers and Fortissimole's vocal layer to `MAIN` (`previewActivateBossExtraLayers`) so boss previews sound complete.
   - Overrides the Lobby pause/menu low-pass audio filter while the selector menu or its dropdown popup is open, and restores standard Lobby/Menu music when closed.

4. **Menu Integration (`event.menu`)**
   - Registers the searchable `levelSoundtrack` menu and injects a **Level soundtracks...** shortcut into Synchrony's native `changeSoundtrack` menu.

---

## Project Structure

- [`mod.json`](mod.json) — Synchrony mod manifest (metadata, version, script path, icons, and mod.io linkage).
- [`scripts/LevelSoundtrack.lua`](scripts/LevelSoundtrack.lua) — Core mod implementation (settings, music track hooks, Zone 3 layer mixing, live preview engine, and menu UI).
- [`LevelSoundtrackIcon.png`](LevelSoundtrackIcon.png) / [`LevelSoundtrackBanner.png`](LevelSoundtrackBanner.png) — Mod browser icon and banner assets.

---

## Requirements

- **Crypt of the NecroDancer** with the **Synchrony DLC** (`synchronyVersion` 3.0.4+).
