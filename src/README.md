# Enemy HP Display: source

UE4SS Lua mod for DRAGON QUEST MONSTERS: The Withered World (UE5, PC/Steam).

- `EnemyHPDisplay/`: the mod as shipped (`Scripts/main.lua`, `enabled.txt`).
- `tools/HPFinder/`: the reverse-engineering helper used to build it (hotkey scans and
  table dumps). Not needed to play; drop it in `ue4ss/Mods/` with an `enabled.txt` to use it.

## How it works
- Each enemy's floating name tag is a `W_Battle_EnemyStatus_C` widget. It contains a hidden
  `_hp_gauge` whose material parameter `Gauge_Value` is the enemy's current HP fraction.
- Max HP and `scout_factor` come from `/Game/DataTable/Parameter/Battle/Enemy/DT_BattleEnemy`
  (row struct `BattleEnemyParameterRawData`). `scout_factor = 0` means the enemy can't be scouted.
- The displayed (localized) name maps to the table's `monster_id` through
  `/Game/DataTable/Localization/PartOfSpeech/DT_MonsterKindName` (all languages), joined by
  row with `/Game/DataTable/Parameter/Monster/MonsterKind/DT_MonsterKind`.
- A monster can have several enemy rows (areas/levels). The row is picked by checking which
  max HP makes `Gauge_Value * maxHP` a whole number once the enemy is hit, preferring the
  area prefix of the last confirmed row.
- The visible gauge is a real `W_Battle_StatusGauge_C` (the party HP gauge) created with
  `WidgetBlueprintLibrary::Create` and added to the name tag's canvas. Updates run on
  `LoopInGameThreadWithDelay`, which UE4SS cancels on reload (`LoopAsync` crashed on hot reload).
