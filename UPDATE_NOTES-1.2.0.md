# Enemy HP Display v1.2.0

## New
- **Exact HP from the first turn.** Each enemy's current and max HP is now read live from the game, so the gauge shows the right `current/max` before you've hit anything, in field, arena and marathon fights. No more `HP xx%` or a wrong max until the first hit.
- **Boss HP gauges.** Bosses that don't have the game's own big HP bar (e.g. Jock Barrow and his crew) now get a gauge. Bosses with the big bar are left alone. `SHOW_BOSSES = false` turns this off.

## Fixed
- **Rank and size badges line up with the bar again.** They had stopped moving to the bar's right end.

## Changed
- The mod now includes a small helper DLL that only reads game memory. If it can't find the HP data, the mod falls back to the enemy table.
- The separate NoIconShift download is gone: set `ALIGN_ICONS_RIGHT = false` at the top of `Scripts/main.lua` instead.

## Known issues
- In a marathon fight with several *different* opponents that haven't been hit yet, the mod can't tell which full-HP record belongs to which, so those show `HP 100%` until hit.

## Requirements
- [UE4SS experimental v4.0.0-29 or newer](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/experimental-latest)

## Install / update
Extract `EnemyHPDisplay-1.2.0.zip` into the game folder (`DRAGON QUEST MONSTERS ４\`) and overwrite when asked. Your saved gauge position/size is kept.
