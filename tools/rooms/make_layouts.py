#!/usr/bin/env python3
"""Generates tools/rooms/layouts.json: the Dungeonbound fortress as ONE map.

The dungeon is authored as a single interconnected map (104 x 96 tiles), carved
out of solid rock with small helpers (chambers, octagons, corridors, bands of
wall, piers...). Five rectangles split it into the gameplay rooms (camera
bounds, enemy activation, "room cleared"); their borders sit inside doorways
and corridors, so walls run on continuously from one room into the next.
`tools/build_dungeon.gd` turns the JSON into the TileSet, room scenes and
Dungeon.tscn. Run this, then the builder:

    python3 tools/rooms/make_layouts.py
    godot --headless --path . -s res://tools/build_dungeon.gd

The story of the place (see docs/WORLD.md):
  * Gate of Dawn (top right): the oldest part, the original entrance of a
    sun temple. Weathered ashlar, roots and daylight; a grand staircase.
  * Treasure Vault (top left): the temple's reliquary, an octagon around a
    raised dais. Marble floor, sun inlays, the most careful work.
  * Hall of Bones (middle): the temple's processional nave, later turned into
    an ossuary. Colonnades, skull niches, a high altar, a collapsed east end.
  * Flooded Cistern (bottom right): the waterworks under the temple. Brick
    piers, a channel with bridges, a storeroom off a service corridor.
  * Forgotten Cells (bottom left): the newest level, a prison the later
    occupiers dug out of the rock. Rough masonry, cells, a guard room.

Grids (one character per cell)
  rows       #  rock / wall      .  floor        =  water (solid)
             !  dais riser (solid, the front edge of a raised platform)
             |  stone balustrade (solid)
  materials  floor finish of open cells:
             .  flagstones    c  cobbles       t  temple slabs   v  marble
             w  worn stone    g  earth & grass ~  moss           %  cracked
             ^  stairs        -  bridge deck   _  dais top
             r  crimson rug   i  stone inlay (mosaic border, 9-slice)
  styles     wall masonry: b brick  r rough-hewn  a ashlar  o ancient ashlar
Everything else is listed by cell: entities (scenes), decor (floor tiles),
details (wall-face carvings, 2 tiles tall, given by their lower cell) and
overhead (arches drawn above the player).
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ERRORS = []
W, H = 104, 96

ROOM_RECTS = {
    "Room04_Vault":       (0, 0, 44, 30),
    "Room05_Exit":        (44, 0, 60, 30),
    "Room03_BoneHall":    (0, 30, 104, 32),
    "Room01_Start":       (0, 62, 48, 34),
    "Room02_SlimeCavern": (48, 62, 56, 34),
}

# entity type -> number of cells it covers horizontally (2-wide props are
# anchored on the line between their two cells)
WIDE = {"rubble_heap", "fallen_column", "weapon_rack", "table", "shelves",
        "altar", "sarcophagus", "bench", "pier_broken", "light_shaft", "warden",
        "shrine_wide"}


class Map:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.g = [["#"] * w for _ in range(h)]
        self.m = [["."] * w for _ in range(h)]
        self.style = [["b"] * w for _ in range(h)]
        self.base = [["."] * w for _ in range(h)]   # default floor per zone
        self.entities, self.decor, self.details, self.overhead = [], [], [], []
        self.ox = self.oy = 0

    # -- coordinates are local to the current origin (set with at())
    def at(self, ox, oy):
        self.ox, self.oy = ox, oy
        return self

    def _ok(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h

    def zone(self, x, y, w, h, style, floor):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                gx, gy = xx + self.ox, yy + self.oy
                if self._ok(gx, gy):
                    self.style[gy][gx] = style
                    self.base[gy][gx] = floor

    def cell(self, x, y, ch=".", mat=None):
        gx, gy = x + self.ox, y + self.oy
        assert self._ok(gx, gy), (x, y, self.ox, self.oy)
        self.g[gy][gx] = ch
        if ch == ".":
            self.m[gy][gx] = mat or self.base[gy][gx]

    def carve(self, x, y, w, h, mat=None):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.cell(xx, yy, ".", mat)

    def fill(self, x, y, w, h, ch="#"):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.cell(xx, yy, ch)

    def paint(self, x, y, w, h, mat, only_floor=True):
        """Change the floor finish (keeps walls/water untouched)."""
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                gx, gy = xx + self.ox, yy + self.oy
                if not only_floor or self.g[gy][gx] == ".":
                    self.m[gy][gx] = mat

    def octagon(self, x, y, w, h, cut, mat=None):
        for yy in range(h):
            for xx in range(w):
                dx = min(xx, w - 1 - xx)
                dy = min(yy, h - 1 - yy)
                if dx + dy >= cut:
                    self.cell(x + xx, y + yy, ".", mat)

    def pier(self, x, y, w=2, h=3):
        self.fill(x, y, w, h, "#")

    def is_floor(self, x, y):
        gx, gy = x + self.ox, y + self.oy
        return self._ok(gx, gy) and self.g[gy][gx] != "#"

    # -- things placed by cell
    def ent(self, kind, x, y, **kw):
        e = {"type": kind, "cell": [x + self.ox, y + self.oy]}
        e.update(kw)
        self.entities.append(e)
        return e

    def ents(self, kind, points, **kw):
        for x, y in points:
            self.ent(kind, x, y, **kw)

    def dec(self, name, points):
        for x, y in points:
            self.decor.append({"name": name, "cell": [x + self.ox, y + self.oy]})

    def face(self, kind, name, xs, y):
        """Wall-mounted things on the lower face row `y` (the wall cell right
        above the floor): torches/banners (entities) or carved details."""
        for x in xs:
            gx, gy = x + self.ox, y + self.oy
            if not (self.g[gy][gx] == "#" and self.g[gy + 1][gx] != "#"):
                ERRORS.append(f"{name} at local {(x, y)} / global {(gx, gy)} is not on a lower wall face")
            if kind == "ent":
                self.entities.append({"type": name, "cell": [gx, gy]})
            else:
                self.details.append({"name": name, "cell": [gx, gy]})

    def arch(self, x, y):
        """An arch over a 2-wide passage through a north wall. (x, y) is the
        left cell of the passage on the wall's upper face row."""
        self.overhead.append({"name": "arch", "cell": [x + self.ox, y + self.oy]})

    def door(self, kind, x, y):
        """Door in a 2-wide gap of a north wall; (x, y) = left cell, lower face row."""
        self.ent("door", x, y, door_type=kind)


# ============================================================ Gate of Dawn
def gate_of_dawn(M):
    """Oldest part: the temple's original entrance. Gold door (from the Hall
    of Bones) in the south, a ruined antechamber, then a grand staircase
    between two raised terraces up to the daylight exit in the north."""
    M.at(44, 0)
    M.zone(0, 0, 60, 30, "o", "w")
    # ruined antechamber, entered from the gold door at (38, 28..29)
    M.carve(21, 18, 36, 10)
    M.carve(17, 21, 4, 6)                # west recess, half buried
    M.carve(38, 28, 2, 2)                # passage down to the gold door
    for c in ((21, 18), (21, 19), (56, 18), (56, 19), (55, 18), (52, 27), (56, 26), (56, 27)):
        M.cell(*c, "#")                  # broken, uneven wall line
    # grand stair hall: terraces either side of a balustraded staircase
    M.carve(28, 3, 22, 12)
    M.carve(33, 15, 12, 3)               # the staircase runs down into the antechamber
    M.carve(38, 1, 2, 2)                 # exit gap in the north wall
    for y in (4, 9):                     # buttresses along both side walls
        M.pier(28, y, 1, 3)
        M.pier(49, y, 1, 3)
    M.paint(28, 3, 22, 12, "t")
    M.paint(33, 9, 12, 8, "^")           # monumental staircase
    M.fill(32, 9, 1, 6, "|")
    M.fill(45, 9, 1, 6, "|")
    M.paint(37, 3, 4, 6, "i")            # inlaid path to the light
    for c in ((29, 3), (30, 3), (29, 4), (31, 3), (47, 3), (48, 3), (48, 4), (46, 3),
              (33, 3), (33, 4), (44, 3), (44, 4), (44, 5), (34, 3), (43, 3)):
        M.paint(c[0], c[1], 1, 1, "g")      # earth where roots broke the floor
    M.paint(29, 12, 3, 3, "~"); M.paint(46, 12, 3, 3, "~")
    M.paint(33, 17, 12, 1, "w")
    # east shrine: an older side chapel, reached through an arch
    M.carve(51, 6, 8, 7)
    M.carve(54, 13, 2, 5)
    M.paint(51, 6, 8, 7, "~")
    M.paint(52, 7, 6, 4, "w")
    M.arch(54, 16)

    M.ent("exit", 38, 2, requires="boss_defeated")
    M.ent("light_shaft", 38, 4); M.ent("light_shaft", 40, 6)
    M.face("ent", "torch", (31, 46), 2)
    M.face("ent", "torch", (24, 50), 17)
    M.face("detail", "relief_sun", (36, 41), 2)
    M.face("detail", "roots", (29, 48, 34, 43), 2)
    M.face("detail", "crack_big", (27, 47), 17)
    M.face("detail", "roots", (22, 52), 17)
    M.face("detail", "pilaster", (32, 45), 17)
    M.face("detail", "roots", (51, 58), 5)
    M.face("detail", "relief_sun", (53, 56), 5)
    M.ents("obelisk", ((31, 4), (46, 4)))
    M.ents("statue_priest", ((30, 12), (47, 12)))
    M.ents("urn", ((29, 9), (48, 9), (51, 12), (58, 12)))
    M.ents("column", ((26, 21), (31, 21), (46, 21), (51, 21)))
    M.ents("column_broken", ((26, 25), (51, 25)))
    M.ent("column", 31, 25); M.ent("column", 46, 25)
    M.ent("fallen_column", 22, 25)
    M.ent("rubble_heap", 53, 22)
    M.ent("rubble_heap", 18, 21)
    M.ents("brazier", ((36, 27), (42, 27)))
    # Shrine 3: the old side chapel, the last safe place before the Warden
    M.ent("shrine_wide", 54, 8)
    M.ents("candelabra", ((52, 7), (57, 7)))
    M.ent("tablet", 57, 11, text="The last keeper of the dawn gate swore to hold the stair "
          "until the sun returned. The sun returned. He did not leave.")
    M.dec("rubble", ((24, 22), (55, 25), (20, 24), (49, 19), (28, 26), (54, 21)))
    M.dec("debris", ((25, 19), (33, 26), (44, 19), (50, 24), (53, 12), (35, 18), (30, 14)))
    M.dec("grass", ((33, 4), (44, 5), (30, 3), (47, 3), (38, 8), (40, 7), (52, 11), (57, 8),
                    (22, 26), (30, 13), (47, 14)))
    M.dec("leaves", ((36, 5), (41, 4), (39, 9), (35, 13), (42, 15), (29, 6), (48, 7)))
    M.dec("skull", ((29, 27), (48, 19)))
    M.dec("bones", ((23, 27), (54, 27), (20, 22)))
    M.dec("cobweb_l", ((22, 18), (51, 6)))
    M.dec("cobweb_r", ((58, 6), (55, 19)))
    # antechamber: a remix of everything learned (skeleton + archer + crimson)
    M.ent("skeleton", 30, 23)
    M.ent("archer", 49, 19)
    M.ent("slime_crimson", 41, 22)
    # the stair hall is the boss arena: a ward rises across the bottom of the
    # staircase when the knight climbs in, and the Bone Warden awakens
    M.ent("arena_seal", 33, 16, width=12)
    M.ent("warden", 38, 6)


# ============================================================ Treasure Vault
def vault(M):
    """The reliquary: a long vestibule from the gate, an octagon with a raised
    dais for the ornate chest and two side alcoves for the lesser chests."""
    M.at(0, 0)
    M.zone(0, 0, 44, 30, "a", "v")
    M.zone(17, 22, 10, 8, "a", "t")
    M.octagon(7, 4, 30, 19, 6)
    M.carve(18, 22, 8, 6)                # vestibule
    M.carve(20, 28, 2, 2)                # passage to the gate below
    M.carve(2, 10, 5, 5)                 # west alcove
    M.carve(37, 10, 5, 5)                # east alcove
    M.paint(2, 10, 5, 5, "t"); M.paint(37, 10, 5, 5, "t")
    # raised dais with a riser, balustrades and a flight of steps
    M.paint(16, 7, 11, 6, "_")
    M.fill(15, 8, 1, 5, "|")
    M.fill(27, 8, 1, 5, "|")
    M.fill(15, 13, 5, 1, "!")
    M.fill(23, 13, 5, 1, "!")
    M.paint(20, 13, 3, 1, "^")
    M.paint(13, 15, 17, 1, "i")          # inlay ring round the dais
    M.paint(13, 5, 1, 11, "i"); M.paint(29, 5, 1, 11, "i")
    M.paint(14, 5, 15, 1, "i")
    M.paint(20, 16, 3, 6, "r")           # carpet from the vestibule to the steps
    M.paint(20, 22, 3, 6, "r")

    M.ent("chest_ornate", 21, 9, item="key", key_id="gold")
    M.ent("chest", 3, 12, item="coins", coins=15)
    M.ent("chest", 40, 12, item="heart", coins=8)
    M.ents("candelabra", ((19, 8), (23, 8)))   # flank the gold-key chest: its pool of light
    M.ents("brazier", ((11, 8), (32, 8), (11, 18), (32, 18)))
    M.ents("statue_priest", ((9, 12), (34, 12)))
    M.ents("statue", ((18, 23), (25, 23)))
    M.ents("urn", ((2, 10), (6, 10), (37, 10), (41, 10), (18, 27), (25, 27)))
    M.ents("candelabra", ((19, 26), (24, 26)))
    M.face("ent", "banner", (21,), 3)
    M.face("ent", "torch", (16, 27), 3)
    M.face("detail", "relief_sun", (19, 23), 3)
    M.face("detail", "pilaster", (14, 29), 3)
    M.face("detail", "niche_urn", (3, 5, 38, 40), 9)
    M.face("ent", "torch", (4, 39), 9)
    M.face("detail", "niche_candle", (8, 35), 8)
    M.face("detail", "relief_sun", (11, 32), 5)
    M.dec("gold_scatter", ((19, 9), (23, 10), (18, 11), (24, 11), (3, 13), (5, 13),
                           (38, 13), (41, 14), (20, 7), (22, 8)))
    M.dec("candles", ((16, 7), (26, 7), (2, 14), (41, 14)))
    M.ents("coin", ((12, 17), (31, 17), (10, 13), (33, 13), (16, 20), (27, 20), (4, 11), (39, 11)))
    M.ents("heart", ((6, 14), (37, 14)))
    M.ent("shrine", 21, 20)
    M.dec("cobweb_l", ((2, 10), (13, 4)))
    M.dec("cobweb_r", ((41, 10), (30, 4)))


# ============================================================ Hall of Bones
def bone_hall(M):
    """The temple nave turned ossuary: colonnades, skull niches, a high altar
    on a raised apse, a transept to each of the two upper doors, a stair
    landing down to the cistern and a collapsed east end."""
    M.at(0, 30)
    M.zone(0, 0, 104, 32, "a", "t")
    # nave with aisles
    M.carve(4, 13, 96, 14)
    M.carve(2, 16, 2, 8)                 # west apse: the ossuary wall
    # the forgotten stair behind the ossuary, down to the cells (shortcut)
    M.carve(1, 22, 2, 10)
    M.paint(1, 26, 2, 6, "^")
    # a walled-up alcove behind the north aisle: a hinted secret
    M.carve(33, 5, 6, 4)
    M.carve(35, 9, 2, 4)
    M.paint(33, 5, 6, 4, "%")
    # transepts and passages to the gate (vault) and the gold door (exit)
    M.carve(13, 2, 16, 11)
    M.carve(20, 0, 2, 2)
    M.carve(75, 2, 16, 11)
    M.carve(82, 0, 2, 2)
    # high altar in a raised apse (octagonal back)
    M.octagon(43, 2, 18, 13, 4)
    M.paint(46, 4, 12, 6, "_")
    M.fill(45, 5, 1, 5, "|"); M.fill(58, 5, 1, 5, "|")
    M.fill(45, 10, 5, 1, "!"); M.fill(54, 10, 5, 1, "!")
    M.paint(50, 10, 4, 1, "^")
    M.paint(48, 11, 8, 2, "i")
    # stair landing down to the cistern's iron door (the passage at 74..75)
    M.carve(70, 27, 10, 4)
    M.carve(74, 31, 2, 1)
    M.paint(72, 28, 6, 2, "^")
    # side chapels along the south aisle
    for x in (10, 28, 52):
        M.carve(x, 27, 5, 2)
    # collapsed east end: the vault came down here
    M.fill(96, 13, 4, 5)
    M.fill(98, 18, 2, 3)
    M.fill(93, 13, 3, 2)
    M.cell(99, 21, "#")
    M.paint(88, 18, 8, 8, "%")
    M.paint(4, 14, 3, 12, "%")
    # the carpet of the procession
    M.paint(8, 19, 84, 2, "r")
    M.paint(50, 13, 4, 6, "r")
    M.paint(20, 9, 2, 10, "r")
    M.paint(82, 9, 2, 10, "r")
    # transept stairs: the doors sit a few steps higher than the nave
    M.paint(14, 9, 6, 2, "^"); M.paint(22, 9, 6, 2, "^")
    M.paint(76, 9, 6, 2, "^"); M.paint(84, 9, 6, 2, "^")

    M.door("gate", 20, 1)
    M.door("gold", 82, 1)
    # colonnades
    for x in range(9, 92, 6):
        if x in (21, 51, 81):
            continue
        M.ent("column", x, 15)
        if x != 87:
            M.ent("column", x, 24)
    M.ents("column_broken", ((93, 15), (87, 24)))
    M.ents("fallen_column", ((90, 21),))
    M.ents("rubble_heap", ((93, 17), (96, 21)))
    # transept furnishings
    M.ents("statue", ((16, 3), (25, 3), (78, 3), (87, 3)))
    M.ents("brazier", ((14, 6), (27, 6), (76, 6), (89, 6)))
    M.ent("altar", 51, 6)
    M.ents("candelabra", ((48, 5), (55, 5), (47, 8), (56, 8)))
    M.ents("sarcophagus", ((11, 27), (29, 27), (53, 27)))
    M.ents("urn", ((10, 28), (14, 28), (28, 28), (32, 28), (56, 28), (2, 16), (3, 16)))
    M.ents("brazier", ((71, 27), (78, 27)))
    # walls: skull niches all along the north aisle, sun reliefs in the apse
    niche_xs = [x for x in range(5, 100, 3)
                if not (12 <= x <= 29 or 42 <= x <= 61 or 74 <= x <= 91) and x < 92
                and x not in (35, 36)]
    M.face("detail", "niche_skulls", niche_xs, 12)
    M.face("detail", "niche_skulls", (14, 17, 24, 27, 76, 79, 86, 89), 1)
    M.face("detail", "relief_sun", (51, 52), 1)
    M.face("detail", "pilaster", (47, 56), 1)
    M.face("detail", "niche_candle", (49, 54), 1)
    M.face("detail", "jamb_l", (19, 81), 1)
    M.face("detail", "jamb_r", (22, 84), 1)
    M.face("ent", "banner", (18, 23, 80, 85), 1)
    M.face("ent", "torch", (15, 26, 77, 88), 1)
    M.face("ent", "torch", (7, 34, 40, 64, 70), 12)
    M.face("detail", "crack_big", (92,), 12)
    M.face("detail", "crack_big", (97,), 17)
    M.face("detail", "niche_skulls", (2, 3), 15)
    # bones everywhere
    M.dec("skull_pile", ((3, 18), (3, 21), (4, 24)))
    M.dec("bones", ((6, 15), (12, 23), (33, 25), (44, 14), (60, 22), (68, 16), (85, 14), (94, 24),
                    (38, 26), (17, 26)))
    M.dec("skull", ((26, 16), (58, 25), (73, 14), (90, 16), (8, 25)))
    M.dec("rubble", ((92, 19), (95, 25), (89, 15), (97, 23), (86, 22)))
    M.dec("debris", ((91, 23), (94, 18), (88, 26), (84, 17), (99, 22)))
    M.dec("cobweb_l", ((4, 13), (13, 2), (75, 2)))
    M.dec("cobweb_r", ((28, 2), (90, 2)))
    M.dec("candles", ((44, 9), (59, 9), (12, 28), (30, 28), (54, 28)))
    M.ents("coin", ((44, 20), (12, 14), (65, 25)))
    M.ent("heart", 3, 19)
    # the secret: three sword blows open the cracked wall
    M.ent("cracked_wall", 35, 12)
    M.dec("debris", ((35, 13), (37, 13)))
    M.ent("chest", 34, 6, item="heart", coins=12)
    M.ent("tablet", 37, 6, text="Here the builders walled up their tools and their names. "
          "The temple was for the sun; the bones came later.")
    M.dec("bones", ((33, 8), (38, 8)))
    M.dec("cobweb_l", ((33, 5),))
    # the hall's dead, in teaching order from the landing (east) to the west:
    # a lone skeleton (bruiser), archers on the apse dais (zoners, the
    # colonnade is cover), then a mixed group guarding the vault gate
    M.ent("skeleton", 66, 20)
    M.ents("archer", ((49, 7), (54, 7)))
    M.ent("skeleton", 22, 21)
    M.ent("slime", 14, 17)
    M.ent("slime_crimson", 12, 23)
    M.ent("archer", 5, 19)
    # the lever at the foot of the forgotten stair opens the shortcut gate


# ============================================================ Forgotten Cells
def prison(M):
    """The newest level: a cell block dug out of the rock, a guard room with
    its racks and training dummy, and a defended corridor east to the cistern.
    The old stair up (west end) has caved in."""
    M.at(0, 62)
    M.zone(0, 0, 48, 34, "r", "c")
    # cell block: five cells off a corridor
    M.carve(2, 11, 35, 3)
    for k in range(5):
        M.carve(4 + 6 * k, 6, 5, 5)
    M.paint(3, 11, 33, 3, "c")
    # the old stair up to the Hall of Bones, barred by a portcullis that only
    # a lever on the far side raises (the shortcut)
    M.carve(1, 0, 2, 11)
    M.paint(1, 0, 2, 6, "^")
    M.paint(1, 9, 2, 2, "^")
    M.carve(3, 4, 1, 1)                  # lever niche
    # guard room south of the corridor, reached through an arch
    M.carve(7, 17, 24, 10)
    M.paint(7, 17, 24, 10, ".")
    M.carve(18, 14, 2, 3)
    M.paint(18, 14, 2, 3, ".")
    # armoury closet off the guard room
    M.carve(1, 19, 5, 6)
    M.carve(6, 21, 1, 2)
    M.paint(1, 19, 6, 6, ".")
    # defended corridor east, with a guard post, to the cistern
    M.carve(31, 20, 17, 3)
    M.carve(36, 17, 4, 3)               # guard post alcove (north side)
    M.paint(31, 20, 17, 3, "c")

    # bars in front of every cell; the player's own cell is broken open
    for k in range(5):
        x0 = 4 + 6 * k
        for x in range(x0, x0 + 5):
            if k == 0 and x in (6, 7):
                continue
            M.ent("bars", x, 10)
    M.ent("bars_broken", 6, 10)
    M.ent("player_start", 5, 8)
    M.dec("straw", ((4, 6), (5, 6), (10, 7), (11, 7), (17, 6), (28, 6), (29, 7)))
    M.dec("chains", ((8, 7), (14, 8), (26, 6)))
    M.dec("bucket", ((8, 9), (20, 9)))
    M.dec("bones", ((12, 9), (23, 8), (30, 9)))
    M.dec("skull", ((13, 6), (31, 8)))
    M.dec("debris", ((4, 9), (7, 8)))
    M.face("detail", "window_bars", (6, 18, 30), 5)
    M.face("detail", "chains_wall", (4, 12, 22, 26, 32), 5)
    M.face("ent", "torch", (9, 21, 33), 10)
    M.face("detail", "chains_wall", (3,), 10)
    M.ent("door", 1, 8, door_type="lever", flag="shortcut_open")
    M.ent("lever", 3, 4, flag="shortcut_open")
    M.dec("rubble", ((3, 13), (2, 13)))
    M.ent("sign", 7, 12, text="WASD or Arrow Keys to move. Shift, K or Right Click: "
          "dodge roll. Nothing can hurt you in the middle of a roll.")
    M.ent("tablet", 8, 7, text="Scratches count the days. Below them: 'The dawn gate is sealed "
          "and the Warden holds the stair. Pray at the sun shrines: their light raises "
          "the fallen.'")
    # guard room: racks on the walls, a table, the dummy for practice
    M.ents("weapon_rack", ((9, 17), (24, 17)))
    M.ents("armor_stand", ((13, 17), (28, 17)))
    M.ent("table", 12, 22)
    M.dec("stool", ((11, 21), (14, 21), (11, 23), (14, 23)))
    M.dec("pottery", ((12, 22),))
    M.ent("dummy", 24, 22)
    M.ent("sign", 21, 20, text="Left Click, J or Space swings your sword. Swing again "
          "quickly for a second, heavier blow. Practice on the dummy!")
    M.ents("barrel", ((7, 25), (8, 25), (30, 26)))
    M.ents("crate", ((7, 24), (29, 26)))
    # Shrine 1: the first checkpoint, under the arch from the cells
    M.ent("shrine_wide", 18, 24)
    M.ents("brazier", ((15, 25), (22, 25)))
    M.face("ent", "torch", (16, 21), 16)
    M.face("ent", "banner", (11, 26), 16)
    M.arch(18, 15)
    M.ents("coin", ((16, 19), (20, 23), (24, 25)))
    M.dec("stain", ((22, 24),))
    # armoury closet
    M.ent("shelves", 2, 19)
    M.ents("crate", ((1, 23), (1, 24), (5, 24)))
    M.ent("barrel", 4, 24)
    M.ent("urn", 5, 19)
    # defended corridor and guard post
    M.face("detail", "slit", (32, 42, 45), 19)
    M.face("ent", "torch", (34, 41), 19)
    M.ent("armor_stand", 37, 17)
    M.dec("stool", ((38, 18),))
    M.ent("barrel", 39, 17)
    M.ent("slime", 37, 19)                # the guard post: the first real fight
    M.ent("sign", 43, 21, text="Monsters show what they are about to do: a flash, a crouch, "
          "a raised blade. Strike first or roll away. E opens chests and reads tablets.")
    M.dec("cobweb_l", ((7, 17), (1, 19)))
    M.dec("cobweb_r", ((30, 17),))


# ============================================================ Flooded Cistern
def cistern(M):
    """Waterworks under the temple: piers holding up the vault, a channel
    with bridges, a collapsed corner, and a storeroom along a service
    corridor. The iron door at the top of the stairs leads up to the hall."""
    M.at(48, 62)
    M.zone(0, 0, 56, 34, "b", ".")
    # landing in front of the iron door, raised above the cistern floor
    M.carve(26, 0, 2, 2)
    M.carve(21, 2, 12, 4)
    M.fill(21, 6, 3, 1, "!"); M.fill(30, 6, 3, 1, "!")
    M.carve(24, 6, 6, 1)
    M.paint(24, 6, 6, 1, "^")
    M.paint(21, 2, 12, 4, "t")
    # main cistern hall
    M.carve(4, 7, 46, 17)
    M.carve(0, 20, 4, 3)                 # corridor in from the cells
    # piers carrying the vault
    for x in (9, 17, 34, 42):
        M.pier(x, 9)
        M.pier(x, 20)
    # the channel and its bridges
    M.fill(4, 15, 46, 3, "=")
    for x0, w in ((12, 3), (25, 4), (39, 3)):
        for xx in range(x0, x0 + w):
            for yy in range(15, 18):
                M.cell(xx, yy, ".", "-")
    # collapsed corner (north-east): the vault came down, water pooled
    M.fill(46, 7, 4, 3)
    M.fill(48, 10, 2, 2)
    M.cell(45, 7, "#")
    M.fill(44, 18, 6, 2, "=")
    M.fill(46, 20, 4, 1, "=")
    M.paint(36, 7, 10, 8, "~")
    M.paint(40, 18, 10, 6, "~")
    M.paint(4, 7, 4, 3, "~")
    # service corridor down to the storeroom
    M.carve(20, 24, 2, 6)
    M.carve(15, 29, 7, 2)
    M.carve(4, 27, 11, 6)
    M.paint(4, 27, 11, 6, "c")
    M.paint(15, 29, 7, 2, "c")

    M.door("iron", 26, 1)
    M.ent("key_spawn", 26, 10)
    M.face("ent", "torch", (23, 30), 1)
    M.face("detail", "relief_sun", (24, 29), 1)
    M.face("ent", "torch", (6, 14, 38), 6)
    M.face("detail", "spout", (11, 20, 40), 6)
    M.face("detail", "crack_big", (44,), 6)

    M.ents("brazier", ((22, 3), (31, 3)))
    M.ents("urn", ((5, 8), (48, 13), (32, 8)))
    M.dec("puddle", ((8, 12), (30, 13), (14, 21), (36, 22), (46, 22), (22, 20)))
    M.dec("grate", ((26, 23), (6, 19)))
    M.dec("rubble", ((44, 10), (47, 12), (42, 8), (45, 14)))
    M.dec("debris", ((41, 11), (38, 9), (43, 13)))
    M.ents("rubble_heap", ((44, 8),))
    M.ent("pier_broken", 47, 22)
    M.dec("bones", ((35, 13), (14, 23)))
    M.dec("skull", ((4, 23),))
    M.dec("cobweb_l", ((4, 7),))
    # storeroom: the brazier puzzle. Three sun-marked braziers; light them so
    # all three burn at once and the storekeeper's heart container appears.
    M.ents("shelves", ((5, 27), (9, 27)))
    M.ents("crate", ((13, 27), (14, 27), (4, 32), (5, 32)))
    M.ents("barrel", ((12, 32), (13, 32)))
    M.ent("sacks", 11, 27)
    M.ent("urn", 14, 32)
    M.ents("puzzle_brazier", ((4, 29), (14, 30), (9, 32)), puzzle="storeroom")
    M.ent("heart_container", 9, 30, reveal="puzzle_storeroom")
    M.dec("candles", ((8, 30), (10, 30)))
    M.ent("tablet", 12, 29, text="Three suns for the keeper of stores. Let all three burn "
          "together, and the keeper's gift is yours.")
    M.face("ent", "torch", (8, 12), 26)
    M.dec("cobweb_r", ((14, 29),))
    M.ent("coin", 6, 22)
    # slimes thrive in the damp (west), crimson slimes in the flooded
    # corners (east), bats hunt over the channel
    M.ents("slime", ((9, 12), (28, 10), (14, 21)))
    M.ents("slime_crimson", ((40, 11), (44, 21)))
    M.ents("bat", ((20, 16), (33, 16)))


def build():
    M = Map(W, H)
    for fn in (gate_of_dawn, vault, bone_hall, prison, cistern):
        fn(M)
    M.at(0, 0)
    return M


ROOM_INFO = [
    ("Room01_Start", "The Forgotten Cells"),
    ("Room02_SlimeCavern", "Flooded Cistern"),
    ("Room03_BoneHall", "Hall of Bones"),
    ("Room04_Vault", "Treasure Vault"),
    ("Room05_Exit", "Gate of Dawn"),
]


def room_of(cell):
    x, y = cell
    for rid, (rx, ry, rw, rh) in ROOM_RECTS.items():
        if rx <= x < rx + rw and ry <= y < ry + rh:
            return rid
    raise AssertionError(f"cell {cell} is outside every room")


def validate(M):
    err = ERRORS.append
    taken = {}
    for e in M.entities:
        x, y = e["cell"]
        if e["type"] in ("torch", "banner", "door", "exit", "key_spawn", "light_shaft",
                         "arena_seal", "cracked_wall"):
            continue
        cells = [(x, y), (x + 1, y)] if e["type"] in WIDE else [(x, y)]
        if e["type"] == "shrine":                 # 32 px wide, centred on its cell
            cells = [(x - 1, y), (x, y), (x + 1, y)]
        for c in cells:
            if e["type"] == "bat" and M.g[c[1]][c[0]] in ".=":
                continue                          # bats fly over water
            if M.g[c[1]][c[0]] != ".":
                err(f"{e['type']} at {(x, y)} is not on floor ({M.g[c[1]][c[0]]})")
            if c in taken:
                err(f"{e['type']} at {(x, y)} overlaps {taken[c]}")
            taken[c] = e["type"]
    for d in M.decor:
        x, y = d["cell"]
        if M.g[y][x] != ".":
            err(f"decor {d['name']} at {(x, y)} not on floor")
    ids = [room_of(e["cell"]) for e in M.entities if e["type"] == "player_start"]
    if ids != ["Room01_Start"]:
        err(f"player start: {ids}")
    for rid, (rx, ry, rw, rh) in ROOM_RECTS.items():
        if rw < 40 or rh < 23:
            err(f"{rid} smaller than the screen")


def preview(M):
    marks = {"slime": "s", "slime_crimson": "S", "skeleton": "k", "chest": "C",
             "chest_ornate": "G", "door": "D", "exit": "E", "player_start": "P",
             "key_spawn": "K", "coin": "$", "heart": "h", "column": "O",
             "column_broken": "o", "bars": "|", "bars_broken": "/", "sign": "?",
             "archer": "a", "bat": "b", "warden": "W", "shrine": "+", "shrine_wide": "+",
             "lever": "L", "puzzle_brazier": "f", "tablet": "T", "cracked_wall": "X",
             "heart_container": "H", "arena_seal": "="}
    out = []
    for y in range(M.h):
        row = []
        for x in range(M.w):
            ch = M.g[y][x]
            row.append(ch if ch != "." else M.m[y][x])
        out.append(row)
    for e in M.entities:
        x, y = e["cell"]
        if e["type"] in marks:
            out[y][x] = marks[e["type"]]
        elif e["type"] not in ("torch", "banner"):
            out[y][x] = "*"
    return ["".join(r) for r in out]


def main():
    M = build()
    validate(M)
    with open(os.path.join(HERE, "preview.txt"), "w") as f:
        f.write("\n".join(preview(M)) + "\n")
    if ERRORS:
        print("\n".join(ERRORS))
        raise SystemExit(1)
    rooms = []
    for rid, title in ROOM_INFO:
        entry = {"id": rid, "title": title, "rect": list(ROOM_RECTS[rid])}
        ks = [e for e in M.entities if e["type"] == "key_spawn" and room_of(e["cell"]) == rid]
        if ks:
            entry["key_spawn"] = "iron"
        rooms.append(entry)
    data = {
        "tile_size": 16,
        "map": {
            "size": [M.w, M.h],
            "rows": ["".join(r) for r in M.g],
            "materials": ["".join(r) for r in M.m],
            "styles": ["".join(r) for r in M.style],
        },
        "rooms": rooms,
        "entities": M.entities,
        "decor": M.decor,
        "details": M.details,
        "overhead": M.overhead,
    }
    with open(os.path.join(HERE, "layouts.json"), "w") as f:
        json.dump(data, f, indent=1)
    with open(os.path.join(HERE, "preview.txt"), "w") as f:
        f.write("\n".join(preview(M)) + "\n")
    counts = {}
    for e in M.entities:
        counts[e["type"]] = counts.get(e["type"], 0) + 1
    print("entities:", counts)
    print(f"decor {len(M.decor)}, details {len(M.details)}, overhead {len(M.overhead)}")


if __name__ == "__main__":
    main()
