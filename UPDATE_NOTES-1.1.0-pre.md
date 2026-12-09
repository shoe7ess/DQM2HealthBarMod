# Enemy HP Display v1.1.0 (pre-release)

## Fixed / changed
- **HP gauges now show in arena fights and marathon fights**, not just on enemies you can scout.
  Every enemy gets a gauge except bosses.
- **Bosses are still skipped.**
- **Enemies the game's enemy table doesn't cover** (e.g. marathon opponents) show `HP xx%` until
  they've taken 3 hits, then switch to `current/max`. Max HP is worked out from the gauge
  readings; it can briefly show a value that is too low (e.g. 48 instead of 96) and corrects itself
  as more hits come in.
- **New option `SCOUTABLE_ONLY`** (top of `Scripts/main.lua`): set it to `true` to get the v1.0
  behaviour back (gauges on scoutable enemies only).

## Known issues
- A monster that exists both in the field and in the arena can show the wrong max HP **before
  it's been hit** in an arena fight. It corrects on the first hit.
- Marathon support is new and lightly tested. Please report anything that looks off, with the
  monster's name.

## Requirements
- [UE4SS experimental v4.0.0-29 or newer](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/experimental-latest)

## Install / update
Extract `EnemyHPDisplay-1.1.0-pre.zip` into the game folder (`DRAGON QUEST MONSTERS ４\`) and
overwrite when asked. Your saved gauge position/size is kept.
