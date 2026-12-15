# Quality rubric — v2.0.0

Scores use the handbook's two rubrics:

- the game-level rubric (ch. 58.3): movement, readability, room design, combat
  fairness, navigation, progression;
- the 1–5 asset rubric (ch. 33): 1 broken, 2 weak, 3 functional, 4 strong,
  5 excellent. A 1 or 2 in a critical category blocks release.

**Who scored this and how.** These are the developer's own scores. The
evidence is automated tests (1,317 checks), measured frames (the value audit)
and screenshots at native size. **No playtest with players who had not seen
the game** has been run, which is the handbook's main evidence (ch. 58). Where
a score depends on that, it is capped at 4, and the "next" column says what a
playtest should look for.

## Game rubric (handbook 58.3)

| Area | Score | Evidence | Next |
|---|---|---|---|
| Movement | **4** strong | `test_player_movement`: cardinal and diagonal speed (diagonals normalised), stopping exactly at walls and pillars, footstep cadence, dodge distance, dodge stopped by walls, camera follow. `test_sword_combat`: input buffer, dodge cancel. | Watch new players for overshooting at doorways and for accidental rolls into water. |
| Readability | **3** functional | Value audit (`docs/VALUE_AUDIT.md`): the knight passes in 5/5 rooms (2/5 before), and the vault's goal now passes. But only 9/15 enemies pass, and all six failures stand in darkness. Every attack also has a sound and a glint. | Archers in unlit posts are the risk to check first. |
| Room design | **4** strong | Every room has a role, a landmark and a story (`docs/WORLD.md`, `docs/DESIGN.md` §5). `test_dungeon`: every room, enemy, pickup, chest and door is reachable; no prop blocks a passage; architecture layers are consistent. | Check whether players read the cistern storeroom as optional. |
| Combat fairness | **4** strong | `test_enemies_v2`: 0.6 s wake-up grace, separation, slime tell 0.35 s, skeleton wind-up before its hitbox goes live, archers only fire on screen and with line of sight, arrows stop at walls, bat tell, shockwave ring, Warden phases. `test_sword_combat`: frame data, hits only in the facing direction. | Measure how often players are hit by an attack they never saw. |
| Navigation | **4** strong | Map screen with explored rooms, symbols and position; objectives worked out from the world state (`test_ui_v2`: objective chain, map symbols, secrets hidden until found). Landmarks per room. | Count wrong turns in the Hall of Bones, the largest room. |
| Progression | **4** strong | `test_progression`: iron door and key, cleared-room gate, vault chests, gold door, victory. `test_world_v2`: shrine save and restore, lever shortcut, brazier puzzle, cracked wall, boss arena seal. The shortcut drops back to the first shrine, which is a spatial payoff. | Ask players whether the gold door felt earned. |

No area scores 1 or 2.

## Asset rubric (handbook ch. 33)

Columns: **Sil** silhouette and readability · **Val** value structure ·
**Pal** palette · **Px** pixel craft · **Form** form and material ·
**Time** animation timing · **Wt** motion and weight · **Tr** transitions ·
**Fit** gameplay integration.

| Asset group | Sil | Val | Pal | Px | Form | Time | Wt | Tr | Fit | Evidence and notes |
|---|---|---|---|---|---|---|---|---|---|---|
| Knight | 4 | 4 | 4 | 4 | 3 | 4 | 4 | 4 | 4 | Value audit 5/5 after the light. The slash, back-slash and roll timings drive the hitboxes and i-frames (`test_sword_combat` frame data). Armour reads as steel, but the tabard and leather are flat (Form 3). |
| Slimes | 4 | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | Squash and stretch hop, moving only on frames 1–4. Crimson slimes fade into dark corners (Val 3). |
| Skeleton, archer | 4 | 3 | 4 | 4 | 3 | 4 | 4 | 4 | 4 | Clear 0.4 s and 0.6 s tells with glints. Bone on dark floors fails the audit away from light (Val 3). The shared humanoid rig gives them the knight's build, with less of their own form (Form 3). |
| Bat | 3 | 3 | 4 | 3 | 3 | 4 | 3 | 4 | 4 | Four value schemes were measured; the chosen one passes near the knight and fails in darkness. Only three wing poses (up, mid, down) in a 4-frame loop (Px, Form, Wt 3). |
| Bone Warden | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 0.6 s and 0.7 s wind-ups; the long "stuck" frame of the slam is the punish window (`test_enemies_v2` Warden phases). |
| Environment tiles | 4 | 3 | 4 | 4 | 4 | — | — | — | 4 | One kit for five regions, with masonry that ages. The vault's checkerboard out-shouts the actors in the squint test (Val 3). |
| Props and interactables | 4 | 3 | 4 | 4 | 4 | 3 | — | 4 | 4 | The ornate chest now reads as treasure. Floor hearts, the side chests and unlit shrines fail the audit (Val 3). Flame loops are short (Time 3). |
| UI and HUD | 4 | 4 | 4 | 4 | — | 4 | — | 4 | 4 | Pixel font, 9-slice panels, boss bar with damage trail, 8-direction damage marker. Checked in screenshots at 1x and 2x (`test_ui`, `test_ui_v2`). |

Nothing scores 1 or 2, so there is no blocker. The 3s are the next work, in
this order (handbook ch. 24, biggest problem first):

1. Values in darkness (enemies, hearts, shrines): `docs/VALUE_AUDIT.md`,
   "Remaining weak results".
2. The vault floor's contrast.
3. Bat motion: more wing poses.
4. Form and material: the knight's cloth and leather, and the skeletons' own
   build.

## Critique notes (handbook ch. 23 format)

Each note: what is not working, the evidence, one change to test.

- **Bats in the dark.** The bat disappears over the water when it is away from
  the knight. The audit shows 0 % separated and squint 3.3 with the best
  scheme. Test a dim light over the middle of the channel, where bats roost,
  rather than another sprite change.
- **Vault floor.** The marble checkerboard is the first shape seen when
  squinting, ahead of the knight and the chest. Test the checker one ramp step
  closer in value.
