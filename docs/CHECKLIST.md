# Dungeonbound — Development Checklist

Legend: [x] done and verified by a test or screenshot · [ ] not done

## Stage 1 — Project setup & asset pipeline
- [x] Godot 4.5.1 project (`project.godot`), GL Compatibility renderer, 640x360 viewport, integer scaling
- [x] Folder structure (Assets / Scenes / Scripts / Resources)
- [x] Input map: WASD/arrows, LMB/J/Space attack, E interact, Esc/P pause, gamepad
- [x] Collision layer names (world, player, enemy, player_attack, enemy_hurtbox, player_hurtbox, enemy_attack, pickup, interactable)
- [x] Shared 50-colour palette + style guide (`docs/ART_STYLE.md`, `docs/PALETTE.md`)
- [x] Python pixel-art pipeline (`tools/art/`) generating sheets + SpriteFrames + manifest
- [x] Knight sheets: idle, walk, attack (4 dirs), hurt (4 dirs), death
- [x] Headless test runner (`tests/test_runner.gd`) — asset suite passes

## Stage 2 — Player movement & animations
- [ ] Player scene (CharacterBody2D), 8-way normalised movement, collisions
- [ ] 4-direction animations driven by movement
- [ ] Camera follows player

## Stage 3 — Sword combat
- [ ] Directional attack, cooldown, temporary hitbox
- [ ] Slash + hit effects, screen shake

## Stage 4 — Enemies & damage
- [ ] Slime, skeleton (art + AI)
- [ ] Health, i-frames, knockback, drops, death, game over trigger

## Stage 5 — Dungeon & rooms
- [ ] Tileset + 5 rooms with TileMapLayer
- [ ] Room transitions, camera bounds, torches + lighting

## Stage 6 — Collectibles & progression
- [ ] Coins, hearts, keys, chests, locked doors, gates, exit/victory

## Stage 7 — UI, menus, audio, polish
- [ ] HUD, main menu, pause, game over, victory
- [ ] SFX + music
