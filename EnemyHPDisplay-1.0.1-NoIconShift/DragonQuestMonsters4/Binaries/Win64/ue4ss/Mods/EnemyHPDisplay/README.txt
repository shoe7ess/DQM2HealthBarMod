ENEMY HP DISPLAY  v1.0.1
for DRAGON QUEST MONSTERS: The Withered World (PC / Steam)

Shows a native-style HP gauge ("HP  current/max") under the floating name of every enemy
you can scout, so you can see exactly when it is low enough to scout - no more guessing from
the name colour. The gauge is a copy of the game's own party HP gauge, and its number turns
orange/red together with the enemy's name.

Enemies that cannot be scouted (arena fights, story/event battles, unscoutable bosses) get
no gauge. Works in every language the game supports.

REQUIREMENTS
- UE4SS experimental build v4.0.0-29 (Dec 3, 2026) or newer
  https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/experimental-latest
  (the stable v3/v4.0.0 releases are too old for this game)

INSTALLATION
1. Install UE4SS: extract its zip into
   <Steam>\steamapps\common\DRAGON QUEST MONSTERS 4\DragonQuestMonsters4\Binaries\Win64\
   (dwmapi.dll and the ue4ss folder should sit next to DragonQuestMonsters4-Win64-Shipping.exe)
2. Extract this mod's zip into the game folder
   <Steam>\steamapps\common\DRAGON QUEST MONSTERS 4\
   so you end up with ...\Binaries\Win64\ue4ss\Mods\EnemyHPDisplay\Scripts\main.lua
   The mod is enabled by its enabled.txt; no need to edit mods.txt.
3. Start the game.

IN-GAME KEYS
  F6                         toggle the HP gauges on/off
  Page Up / Page Down        move gauge up / down
  Home / End                 move gauge left / right
  Shift+Page Up / Page Down  gauge taller / shorter
  Shift+Home / End           gauge narrower / wider
Your position/size is saved to ...\Win64\ue4ss\EnemyHPDisplay_gauge.txt
(delete that file to return to the defaults).

More options (icon alignment, also showing cur/max in the name, debug logging) are at the
top of ue4ss\Mods\EnemyHPDisplay\Scripts\main.lua.

UNINSTALL
Delete ...\Win64\ue4ss\Mods\EnemyHPDisplay (and EnemyHPDisplay_gauge.txt if present).

NOTES
- Single-player only. Leave it off for online play.
- HP shown is exact: current HP comes from the game's own hidden enemy HP gauge and max HP
  from the game's enemy data table.
- If UE4SS's EnableAutoReloadingLuaMods is on, avoid editing files in the Mods folder while
  playing; UE4SS hot reloads can crash this game.
- Enemy MP is not shown: the game never exposes an enemy's current MP.
