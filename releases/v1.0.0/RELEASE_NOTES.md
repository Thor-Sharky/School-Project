# Dungeonbound 1.0.0

Source commit: `07a0812e9cf966e838b6fcf98224513b66c77af2` (git tag `v1.0.0`)

The original Dungeonbound: a complete top-down dark-fantasy dungeon crawler made with Godot 4.5.1 (GDScript, no plugins). All art, music and sound are generated from source by the scripts in `tools/`.

**Gameplay**
- 8-way movement and a directional sword swing with hit-stop, knockback and invulnerability frames
- Enemies: green and crimson slimes (hopping chasers) and skeletons (chase and telegraphed strike)
- Coins, hearts, iron and gold keys, chests, locked doors, a gate that opens when its hall is cleared, and an exit stairway
- One connected fortress of five rooms: The Forgotten Cells, Flooded Cistern, Hall of Bones, Treasure Vault and Gate of Dawn

**Presentation**
- 640x360 pixel art on a 16x16 grid with one shared palette, flickering torchlight and animated water
- Main menu, options, controls, pause menu, HUD, Game Over and Victory screens
- 24 sound effects and 4 music tracks

**Quality**
- 698 automated checks across 7 headless test suites, all passing

To run it, open the folder in Godot 4.5.1 and press F5. Controls and documentation are in the README.

The archive `Dungeonbound-1.0.0-source.zip` holds the complete Godot project of this version. Unzip it and open `Dungeonbound-1.0.0/project.godot` in Godot 4.5.1.
