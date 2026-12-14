#!/usr/bin/env python3
"""Generates tools/rooms/layouts.json: the five handcrafted Dungeonbound rooms.

Rooms are authored with small helper calls (walls, pillars, entities) and
written out as plain ASCII maps, which `tools/build_rooms.gd` turns into
Godot scenes with TileMapLayers. You can also edit layouts.json by hand: `rows` holds walls + entities and
`materials` holds the floor finish under them (. r ~ %).

Legend
  #  wall               .  floor              ~  mossy floor     %  cracked floor
  t  wall + torch       f  wall + banner      r  rug             P  player start
  s  slime              S  crimson slime      k  skeleton        D  training dummy
  n  sign               b  barrel             c  crate           u  breakable urn
  B  brazier            T  statue             o  bones           x  skull
  q  puddle             g  grate              z  rubble          w  cobweb
  y  gold scatter       $  coin               h  heart           C  chest
  G  ornate chest       K  key spawn (appears when the room is cleared)
  1  iron door          2  gold door          3  gate (opens when room cleared)
  E  exit stairway (victory)
Doors/exit mark the left cell of a 2-wide opening on the lower wall-face row.
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))


MATERIALS = "r~%"


class Room:
    """Two grids: `g` holds walls/entities, `m` holds the floor material
    ('.', 'r' rug, '~' moss, '%' cracked) so entities can stand on rugs."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.g = [["#"] * w for _ in range(h)]
        self.m = [["."] * w for _ in range(h)]
        for y in range(3, h - 1):          # top wall = 3 rows, others = 1
            for x in range(1, w - 1):
                self.g[y][x] = "."

    def put(self, x, y, ch):
        assert 0 <= x < self.w and 0 <= y < self.h, (x, y)
        if ch in MATERIALS:
            self.m[y][x] = ch
        else:
            self.g[y][x] = ch

    def rect(self, x, y, w, h, ch):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.put(xx, yy, ch)

    def many(self, ch, points):
        for x, y in points:
            self.put(x, y, ch)

    def gap_top(self, x, marker=None, rows=(0, 1, 2)):
        for r in rows:
            self.put(x, r, ".")
            self.put(x + 1, r, ".")
        if marker:
            self.put(x, 2, marker)

    def gap_bottom(self, x):
        self.put(x, self.h - 1, ".")
        self.put(x + 1, self.h - 1, ".")

    def gap_left(self, y):
        self.put(0, y, ".")
        self.put(0, y + 1, ".")

    def gap_right(self, y):
        self.put(self.w - 1, y, ".")
        self.put(self.w - 1, y + 1, ".")

    def pillar(self, x, y, w=2, h=3):
        self.rect(x, y, w, h, "#")

    def wall_row(self, ch, xs):
        for x in xs:
            assert self.g[2][x] == "#", f"{ch} must sit on a wall face (x={x})"
            self.put(x, 2, ch)

    def rows(self):
        return ["".join(r) for r in self.g]

    def material_rows(self):
        return ["".join(r) for r in self.m]

    def preview_rows(self):
        return ["".join(self.m[y][x] if self.g[y][x] == "." else self.g[y][x]
                        for x in range(self.w)) for y in range(self.h)]


def start_room():
    r = Room(40, 24)
    r.gap_right(11)
    for p in ((7, 5), (30, 5), (7, 15), (30, 15)):
        r.pillar(*p)
    r.rect(12, 8, 8, 6, "r")
    r.wall_row("t", (3, 20, 36))
    r.wall_row("f", (11, 28))
    r.many("w", ((1, 3), (38, 3)))
    r.many("u", ((1, 21), (38, 21), (2, 21)))
    r.put(5, 10, "P")
    r.many("n", ((15, 6), (24, 8), (35, 9)))
    r.put(27, 11, "D")
    r.many("b", ((3, 13), (3, 14)))
    r.many("c", ((4, 14), (37, 21)))
    r.many("$", ((16, 16), (20, 16), (24, 16)))
    r.many("%", ((12, 18), (13, 18), (13, 19)))
    r.put(2, 19, "o")
    r.put(4, 22, "x")
    r.put(20, 20, "B")
    r.many("T", ((2, 7), (37, 7)))
    return r


def slime_room():
    r = Room(40, 30)
    r.gap_top(19, "1")
    r.gap_left(11)
    r.rect(1, 3, 3, 2, "~")
    r.rect(36, 3, 3, 3, "~")
    r.rect(3, 18, 6, 4, "~")
    r.rect(28, 22, 8, 4, "~")
    r.rect(14, 10, 5, 3, "~")
    for p in ((7, 6), (31, 6), (7, 20), (31, 20)):
        r.pillar(*p)
    r.many("T", ((17, 3), (22, 3)))
    r.wall_row("t", (4, 14, 25, 35))
    r.many("s", ((9, 5), (30, 10), (12, 15), (26, 16), (20, 24)))
    r.put(33, 25, "S")
    r.put(19, 15, "K")
    r.many("B", ((3, 15), (36, 15)))
    r.many("q", ((24, 8), (10, 25), (5, 13)))
    r.many("o", ((35, 13), (14, 26)))
    r.put(4, 26, "x")
    r.many("z", ((16, 27), (37, 18)))
    r.many("b", ((37, 27), (38, 27)))
    r.many("c", ((1, 27), (1, 28)))
    r.put(19, 20, "g")
    r.many("u", ((2, 8), (37, 8)))
    r.many("$", ((6, 22), (33, 12)))
    return r


def skeleton_hall():
    r = Room(80, 26)
    r.gap_top(19, "3")
    r.gap_top(59, "2")
    r.gap_bottom(59)
    for x in (10, 24, 36, 44, 54, 68):
        r.pillar(x, 6)
        r.pillar(x, 17)
    r.rect(4, 12, 72, 3, "r")
    r.many("B", ((4, 5), (75, 5), (4, 23), (75, 23), (40, 5), (40, 22)))
    r.many("T", ((17, 3), (22, 3), (57, 3), (62, 3)))
    r.wall_row("t", (5, 13, 27, 35, 45, 53, 67, 75))
    r.wall_row("f", (31, 40, 49))
    r.many("k", ((30, 11), (48, 15), (64, 10), (14, 20)))
    r.many("s", ((8, 10), (70, 19)))
    r.put(40, 16, "S")
    r.many("o", ((12, 4), (33, 21), (60, 22), (72, 4)))
    r.many("x", ((28, 4), (50, 23)))
    r.many("z", ((2, 16), (77, 9)))
    r.many("b", ((1, 3), (2, 3)))
    r.many("c", ((77, 23), (78, 23), (78, 22)))
    r.many("u", ((38, 3), (42, 3), (1, 10), (78, 15)))
    r.many("$", ((44, 20), (12, 4), (65, 23)))
    r.put(2, 23, "h")
    r.many("w", ((1, 4), (78, 4)))
    return r


def treasure_room():
    r = Room(40, 24)
    r.gap_bottom(19)
    r.rect(13, 8, 14, 8, "r")
    r.put(19, 6, "G")
    r.many("C", ((7, 9), (32, 9)))
    r.wall_row("t", (5, 14, 25, 34))
    r.wall_row("f", (10, 19, 29))
    r.many("B", ((12, 5), (27, 5)))
    r.many("T", ((3, 5), (36, 5)))
    r.put(19, 13, "k")
    r.many("y", ((6, 10), (8, 11), (31, 10), (33, 11), (17, 7), (22, 7), (18, 8), (21, 8)))
    r.many("$", ((10, 18), (13, 19), (16, 18), (23, 18), (26, 19), (29, 18), (6, 15), (33, 15)))
    r.many("h", ((4, 19), (35, 19)))
    r.many("u", ((1, 3), (38, 3), (1, 21), (38, 21)))
    r.many("w", ((2, 3), (37, 3)))
    r.many("o", ((9, 21), (30, 21)))
    return r


def exit_room():
    r = Room(40, 24)
    r.gap_bottom(19)
    r.gap_top(19, "E", rows=(1, 2))
    r.rect(18, 4, 4, 19, "r")
    r.many("B", ((16, 4), (23, 4)))
    r.wall_row("t", (4, 11, 28, 35))
    r.wall_row("f", (15, 24))
    for p in ((6, 6), (32, 6), (6, 15), (32, 15)):
        r.pillar(*p)
    r.many("k", ((12, 10), (27, 10)))
    r.many("S", ((9, 18), (30, 18)))
    r.put(19, 13, "s")
    r.many("T", ((2, 4), (37, 4)))
    r.many("x", ((3, 12), (36, 12)))
    r.many("o", ((14, 20), (25, 8)))
    r.many("u", ((1, 21), (38, 21)))
    r.put(38, 3, "w")
    return r


ROOMS = [
    {
        "id": "Room01_Start", "title": "Forgotten Cell", "offset": [0, 50],
        "build": start_room,
        "signs": [
            "WASD or Arrow Keys to move.",
            "Left Click, J or Space swings your sword. Practice on the dummy!",
            "Monsters lurk to the east. Press E to open chests, find keys for locked doors and ESCAPE!",
        ],
        "chests": [],
    },
    {
        "id": "Room02_SlimeCavern", "title": "Slime Cavern", "offset": [40, 50],
        "build": slime_room, "signs": [], "chests": [],
        "key_spawn": "iron",
    },
    {
        "id": "Room03_BoneHall", "title": "Hall of Bones", "offset": [0, 24],
        "build": skeleton_hall, "signs": [], "chests": [],
    },
    {
        "id": "Room04_Vault", "title": "Treasure Vault", "offset": [0, 0],
        "build": treasure_room, "signs": [],
        # contents in reading order (row by row, left to right) for C/G markers
        "chests": [
            {"item": "key", "key_id": "gold", "coins": 0},
            {"item": "coins", "coins": 15},
            {"item": "heart", "coins": 8},
        ],
    },
    {
        "id": "Room05_Exit", "title": "Gate of Dawn", "offset": [40, 0],
        "build": exit_room, "signs": [], "chests": [],
    },
]


def main():
    out = []
    for spec in ROOMS:
        room = spec["build"]()
        rows = room.rows()
        assert all(len(row) == room.w for row in rows)
        n_chests = sum(row.count("C") + row.count("G") for row in rows)
        assert n_chests == len(spec["chests"]), (spec["id"], n_chests)
        n_signs = sum(row.count("n") for row in rows)
        assert n_signs == len(spec["signs"]), (spec["id"], n_signs)
        entry = {k: v for k, v in spec.items() if k != "build"}
        entry["size"] = [room.w, room.h]
        entry["rows"] = rows
        entry["materials"] = room.material_rows()
        out.append(entry)
        print(f"== {spec['id']} ({room.w}x{room.h}) offset {spec['offset']}")
        for row in room.preview_rows():
            print("  " + row)
    with open(os.path.join(HERE, "layouts.json"), "w") as f:
        json.dump({"tile_size": 16, "rooms": out}, f, indent=1)


if __name__ == "__main__":
    main()
