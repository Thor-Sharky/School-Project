# Known Bugs & Limitations

Severity: **critical** (blocks play) · **major** · **minor** · **cosmetic**

| # | Severity | Status | Description |
|---|---|---|---|
| 1 | critical | **fixed** (Stage 6) | Engine crash (`Index p_index = 0 is out of bounds`, segfault in node sorting) when Main was loaded again after loot had dropped. **Cause:** `tools/build_dungeon.gd` let Godot auto-name duplicate siblings, so room scenes saved names like `@Node2D@14`. Godot generates the same `@Type@N` names for children added at runtime without a uniqueness check; a dropped coin could take a saved name, drop out of its parent's child map and linger in the process list after the room was freed. **Fix:** the builder now names every entity `<Name>_<x>_<y>` and refuses to save `@` names. Regression tests: `test_dungeon` (scene scan + 3 reload cycles with runtime spawns). |
| 2 | minor | **fixed** (Stage 6) | Loot could come to rest one pixel inside a pillar (landing check used the un-rounded position). Pickups now test the cell of the rounded resting spot and hop to a free cell if needed. |
| 3 | cosmetic | **fixed** (Stage 7) | Door messages and sign bubbles used Godot's default font and were darkened by the dungeon's CanvasModulate. They now go through the `Events` bus to the HUD (a CanvasLayer, unaffected by CanvasModulate) in the pixel font. |
| 4 | minor | **fixed** (Stage 7) | "ObjectDB instances leaked at exit" for sounds still playing when the game quit. `AudioManager.release_all()` stops and drops every stream before quitting (Quit buttons, window close, test runner). |
| 5 | minor (tooling) | **fixed** (Stage 7) | The test runner hung instead of failing when a suite had a parse error. It now reports the suite as a failure and exits with code 1 (verified by a deliberate parse error). |
| 6 | cosmetic | **fixed** (Stage 7) | 9-slice panel centres showed big blocks (a dither pattern stretched by the 9-slice); slider tracks were invisible (zero content height). Panel centre is now flat; slider styles have 3 px content margins. |

## Limitations (not bugs)
- Audio could not be heard in the build container (no sound device); it was verified numerically and via engine state only.
- Fullscreen and physical gamepads were not tested in this environment.
