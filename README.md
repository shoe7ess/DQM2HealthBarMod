# Enemy HP Display: DRAGON QUEST MONSTERS: The Withered World

Shows a native-style HP gauge (HP current/max) under the name of every enemy: field battles, arena fights, marathon fights, and bosses that don't already have the game's own big HP bar. HP is read live from the game, so it's exact from the first turn, no hit needed. The number turns orange/red along with the enemy's name. It also re-aligns the size and rank badges to the right end of the HP bar, which I feel looks better than vanilla (set `ALIGN_ICONS_RIGHT = false` in `Scripts/main.lua` for the vanilla badge position).

## Screenshots
![Healthbar](https://i.imgur.com/pqZnlrz.png)
##
![The Bar Changes Colors With Health](https://i.imgur.com/Jgj8M0V.png)

## Requirements
- [UE4SS experimental v4.0.0-29 or newer](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/experimental-latest)

## Installation
1. Extract UE4SS into `DRAGON QUEST MONSTERS ４\DragonQuestMonsters4\Binaries\Win64\`
2. Extract the mod zip from [Releases](../../releases) into the game folder `DRAGON QUEST MONSTERS ４\`
3. Launch the game

## Keybindings
| Key | Action |
|---|---|
| F6 | Toggle HP gauges |
| Page Up / Page Down | Move gauge up / down |
| Home / End | Move gauge left / right |
| Shift + Page Up / Page Down | Gauge taller / shorter |
| Shift + Home / End | Gauge narrower / wider |

Position and size are saved to `ue4ss\EnemyHPDisplay_gauge.txt`.

## Options
At the top of `ue4ss\Mods\EnemyHPDisplay\Scripts\main.lua`:

| Option | Default | What it does |
|---|---|---|
| `USE_NATIVE` | `true` | Read live HP from the game. `false` = work HP out from the game's enemy table only. |
| `SHOW_BOSSES` | `true` | Gauges on bosses that don't have the game's own big HP bar. |
| `SCOUTABLE_ONLY` | `false` | Only show gauges on enemies you can scout. |
| `ALIGN_ICONS_RIGHT` | `true` | Line the rank/size badges up with the right end of the bar. |
| `NUMBERS_IN_NAME` | `false` | Also add `cur/max` after the enemy's name. |

## Notes
- The mod includes a small helper DLL (`native\EnemyHPDisplayNative.dll`) that **only reads** the game's memory to get each enemy's live HP. It never changes anything. Some antivirus tools flag unknown DLLs that read a game's memory.
- If the helper can't find the HP data (for example after a game update), the mod falls back to the game's enemy table automatically.
- Single-player only.
