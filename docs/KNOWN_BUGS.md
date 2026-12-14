# Known Bugs & Limitations

Severity: **critical** (blocks play) · **major** · **minor** · **cosmetic**

| # | Severity | Status | Description |
|---|---|---|---|
| 1 | critical | **fixed** (Stage 6) | Engine crash (`Index p_index = 0 is out of bounds`, segfault in node sorting) when Main was loaded again after loot had dropped. **Cause:** `tools/build_dungeon.gd` let Godot auto-name duplicate siblings, so room scenes saved names like `@Node2D@14`. Godot generates the same `@Type@N` names for children added at runtime without a uniqueness check; a dropped coin could take a saved name, drop out of its parent's child map and linger in the process list after the room was freed. **Fix:** the builder now names every entity `<Name>_<x>_<y>` and refuses to save `@` names. Regression tests: `test_dungeon` (scene scan + 3 reload cycles with runtime spawns). |
| 2 | minor | **fixed** (Stage 6) | Loot could come to rest one pixel inside a pillar (landing check used the un-rounded position). Pickups now test the cell of the rounded resting spot and hop to a free cell if needed. |
| 3 | cosmetic | open → Stage 7 | Door messages and sign bubbles use Godot's default font and are darkened by the dungeon's CanvasModulate. |
