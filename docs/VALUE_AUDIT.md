# Value (grayscale) audit — v2.0.0

This audit follows the handbook's "practical visual hierarchy audit" (ch. 25):
capture at the real output size, convert to grayscale, check that the player,
enemies and interactables stay distinct, blur ("squint"), compare with the
intended priority, make a few targeted changes and re-test. Results are logged
with the handbook's evidence-log fields (ch. 33).

![Final audit: colour, grayscale and squint for all five rooms](screenshots/value_audit.png)

*Rows: Forgotten Cells, Flooded Cistern, Hall of Bones, Treasure Vault, Gate of
Dawn. Columns: colour, grayscale (CIE L\*), squint (Gaussian blur, sigma 2 px).*

## Method

| Step | How |
|---|---|
| Capture | `tests/shots/value_audit.gd` puts the knight in a room (enemies awake), hides the HUD, freezes the game and grabs the 640x360 frame. |
| Actor masks | The same script exports the exact on-screen pixels of every gameplay actor (knight, enemies, pickups, chests, doors, shrines, levers, exit) from each sprite's current frame. |
| Measure | `tools/value_audit.py` converts the frame to CIE L\* (0 black, 100 white) and compares each actor with the ground in a 3 px ring around its silhouette. |
| Separated | Share of the actor's pixels that differ from the ring's mean by **20 L\* or more**. Pass at **30 %**. |
| Squint | After the blur, the difference between the actor's mean and its ring's mean. Pass at **5 L\***. |

The thresholds were fixed **before** the first measurement and were not changed
afterwards. They are diagnostics, not laws (handbook, "How to interpret the
evidence"). Readings move by a few L\* with the animation frame (a coin seen
edge-on, a bat's wing beat), so a single borderline reading is not a regression
by itself.

To repeat the audit:

```bash
ROOM=Room02_SlimeCavern TX=25 TY=15 ACTIVE=1 tools/screenshot.sh scene=res://Main.tscn \
    out=tests/output/va.png setup=res://tests/shots/value_audit.gd frames=2
python3 tools/value_audit.py tests/output/va.png tests/output/audit_Room02_SlimeCavern.json tests/output/va
```

Positions used (tile coordinates in the room): Cells 33,21 · Cistern 25,15 ·
Hall 18,19 · Vault 21,15 · Gate 36,21.

## Summary

| Actor type | Pass before | Pass after |
|---|---|---|
| Knight | 2 / 5 | **5 / 5** |
| Enemies | 8 / 15 | 9 / 15 |
| Interactables (chests, shrines) | 1 / 6 | 2 / 6 |
| Pickups (coins, hearts) | 12 / 16 | 12 / 16 |
| **All** | **23 / 42** | **28 / 42** |

![Before and after: knight on the cistern bridge, the gold-key chest, a bat beside the knight](screenshots/value_before_after.png)

*Each row: before (colour, gray), then after (colour, gray). Row 3 compares the
bat's v1 values with the final values, both beside the knight.*

## Evidence log

### 1. The knight merges with the stone floor

| Field | Record |
|---|---|
| Asset / version | Knight, v2 pre-audit |
| Test context | 640x360, gameplay camera, rooms 2–4, enemies awake |
| Observed problem | Away from torches the steel armour has the same value as the floor. |
| Evidence | Separated 19 % (cistern), 19 % (hall), 22 % (vault); squint 6.3–7.8. |
| Hypothesis | The knight is lit only by the room. The ambient darkens armour and floor alike. |
| Change tested | A soft warm light carried by the knight (`Lantern`, light_large, energy 0.55, no flicker) in `Scenes/Player/Player.tscn`. |
| Result | **Improved**: 68–73 % separated in all five rooms. Enemies that come close are lit as well (Skeleton_22_21 14 % → 35 %, Slime_14_17 32 % → 45 %). |
| Next action | Keep. The light also makes the knight the first shape seen in the squint frames of four of the five rooms. |

### 2. The vault's prize disappears on the dais

| Field | Record |
|---|---|
| Asset / version | Gold-key ornate chest (Chest_21_9), vault dais |
| Test context | 640x360, knight at the foot of the dais steps |
| Observed problem | The chest is the vault's goal but reads as a dark smudge. |
| Evidence | Separated 3 %, squint 0.3. |
| Hypothesis | (a) The two dais candelabras stood 4 tiles from the chest, so it sat in the gap between their pools of light. (b) The "ornate" chest used *darker* wood than the plain chest, and its gold trim was only 1 px. |
| Change tested | First (a) alone: candelabras moved to flank the chest (tiles 19,8 and 23,8). Then (b): gold straps, bands and lock on the ornate chest (`tools/art/items.py`). |
| Result | (a) alone: 11 %, squint 1.6 (still weak). (a)+(b): **30 %, squint 7.4, pass**. The chest now also looks like the treasure it is. |
| Next action | Keep. |

### 3. Bats vanish over the cistern water

| Field | Record |
|---|---|
| Asset / version | Bat (all animations) |
| Test context | Flooded Cistern, bats hovering over the channel |
| Observed problem | Purple bats over teal water differ in hue only. In grayscale only the outline remains. |
| Evidence | Both bats 0 % separated, squint 0.9. |
| Hypothesis | Hue without value contrast (handbook: "separate ... using more than hue alone"). |
| Change tested | Four value schemes, measured 2 tiles from the knight (inside its light) and 5 tiles away (outside it). The table follows. |
| Result | Only the lighter scheme D separates from lit water. Chosen. No scheme passes in darkness. |
| Next action | Sprite done. The darkness itself is item 5. |

| Scheme (membrane, edge, rib, body) | Near: separated / squint | Far: separated / squint |
|---|---|---|
| A — v1 values (j, k, i, ijkl) | 50 % / 1.4 | 0 % / 1.1 |
| B — dark membranes, pale edge (i, l, k, ijkl) | 60 % / 1.7 | 0 % / 1.4 |
| C — darker overall (i, k, j, ijkl) | 50 % / 1.1 | 0 % / 0.9 |
| **D — lighter (k, l, j, jkll)** | **67 % / 5.6** | 0 % / 3.3 |

## Squint test: the first three shapes

This is my own reading of the blurred frames, not a measurement.

| Room | First three shapes | Matches intent? |
|---|---|---|
| Forgotten Cells | knight's pool of light, shrine with its two braziers, the corridor band to the east | yes: player, save point, way out |
| Flooded Cistern | knight's pool, north wall band, the bridge | mostly. The slimes and bats in the dark come later. |
| Hall of Bones | knight's pool, the torch-lit niche band, the row of columns | mostly. The nearby skeleton reads, the far archer does not. |
| Treasure Vault | **the lit checkerboard floor**, the knight, the dais | **no**: decorative floor contrast competes with the actors |
| Gate of Dawn | knight's pool, the two braziers at the south door, the great stair | yes |

## Remaining weak results and next actions

These were **not** fixed in v2.0.0. They are listed so the next pass starts with
them (handbook ch. 24: "fix the biggest problem first").

| Finding | Evidence | Why it was left | Next change to test |
|---|---|---|---|
| Enemies far from any light (2 slimes in the cistern, a slime and an archer in the hall, both bats when away from the knight) | 2–7 % separated | In those spots the ambient light caps even the palest palette colours below the threshold, so no sprite change can pass. Raising the ambient enough would change the whole game's mood. When they attack they enter the knight's light, and they announce themselves with the "!" alert and sounds. | The archer is the real risk: it shoots from range. Test a dim light where archers stand, or keep archers out of unlit posts. |
| Floor hearts | 2–6 %, squint 2–4 | Crimson is dark in this light. Hearts are a reward, not a threat. | Test a pale highlight pixel (J/9) on every frame. |
| Side chests in the vault alcoves | 16 %, squint 8 (the blob reads, the detail does not) | They are lesser rewards beside the prize chest. | Plain chest wood one step lighter. |
| Unlit shrines (vault, gate) | 7–14 % | Stone statue on stone floor. The shrine brightens after its first prayer. | Test a brighter unlit flame so "a glowing shrine invites interaction" (handbook 41.2). |
| Vault checkerboard floor | strongest shape in the squint frame | It is the room's showpiece, but it competes with actors. | Lower the marble checker's contrast by one ramp step and re-test. |
