# Enemy HP Display: DRAGON QUEST MONSTERS: The Withered World

Shows a native-style HP gauge (`HP current/max`) under the name of every enemy you can scout, so you know exactly when it's low enough to scout. The number turns orange/red along with the enemy's name. Unscoutable enemies (arena, story fights, some bosses) get no gauge. It also re-aligns the size and rank badges to above the name and health, which I feel looks better than vanilla (though a vanilla badge position of the mod exists as well).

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

## Source
`src/` contains the mod script and the `HPFinder` research tool used to build it. `src/README.md` explains how it works.
