# Dungeonbound 2.0.0

Source commit: `49f2a0135ad4b277fdac0e682816a7d5f3af1a6b` · Released 2026-12-15

A complete rework of Dungeonbound, guided by the *2D Pixel Art, Animation and
Top-Down Game Design Handbook*. The original game is still available as
[1.0.0](../v1.0.0/RELEASE_NOTES.md). Like 1.0.0, it is made with Godot 4.5.1
(GDScript, no plugins), and all art, music and sound are generated from source
by the scripts in `tools/`.

**Combat**
- Two-hit sword combo (slash, back-slash) with anticipation, contact and recovery frames that drive the hitbox
- Dodge roll with invulnerability frames, a cooldown, input buffering and cancel windows
- Five enemy roles, each with a readable tell (pose, glint and sound): slime (chaser), crimson slime (controller, acid), skeleton (bruiser), skeleton archer (zoner), bat (flanker)
- A boss: the Bone Warden, with a sweep, a slam shockwave and summoned skeletons, fought in a sealed arena

**World**
- Three sun shrines: pray to heal and save; rise at the last shrine after a defeat; Continue from the main menu
- A lever shortcut, a brazier puzzle with a heart container, a secret behind a cracked wall, lore tablets
- Encounters ordered to teach, test, combine and remix; the vault is a safe reward room
- The world remembers opened chests and doors, defeated enemies, taken pickups and solved puzzles

**Readability, interface and comfort**
- Map screen with explored rooms, symbols, your position and the current objective
- Objectives, boss health bar, damage direction marker, save confirmation, "[E] verb" prompts
- Tall props, lintels and arches fade when something is behind them
- Key remapping (keyboard and gamepad), screen shake and reduced-flashing options
- F3 debug view: collision shapes, hitboxes, AI states and paths
- Value audit in grayscale: the knight carries a soft light, and the vault's goal and the bats were re-valued

**Audio**
- Room ambience, boss music, footsteps by floor material, new sounds for every telegraph and interaction

**Quality**
- 1,317 automated checks across 10 headless test suites, all passing, also when run from this archive
- Every sprite pixel is checked against the 50-colour palette
- Style guide, value audit and quality rubric in `docs/`

**Known limitations** (see `docs/KNOWN_BUGS.md`): enemies standing far from any
light read weakly in grayscale; no playtest with new players yet; sound,
fullscreen and physical gamepads could not be tried in the build environment.

To run it, unzip `Dungeonbound-2.0.0-source.zip`, open
`Dungeonbound-2.0.0/project.godot` in Godot 4.5.1 and press F5. Controls and
documentation are in the README inside the archive.
