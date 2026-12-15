"""v2 world objects: shrine, lever, puzzle braziers, heart container, lore
tablet, cracked (breakable) wall and the arcane ward that seals the boss
arena and the exit.

Readability rules (docs/DESIGN.md, handbook ch. 46/47):
  * Shrines are the only objects that use the warm gold sun disc at chest
    height; a dormant shrine shows a dim ember, a lit one a bright flame.
  * Everything magical that BLOCKS the way (wards) uses the arcane ramp, the
    same colour as the hooded archers' cloth and the boss's eyes: "danger".
  * Secrets are hinted: the cracked wall is visibly split, with a draught of
    dust at its foot.
"""
import math

from canvas import Canvas, rng


# ---------------------------------------------------------------- shrine
def _shrine_body(c, lit):
    # two-step plinth
    c.rect(3, 41, 26, 5, "3"); c.hline(3, 28, 41, "5"); c.hline(3, 28, 45, "2")
    c.rect(6, 37, 20, 4, "4"); c.hline(6, 25, 37, "6"); c.hline(6, 25, 40, "3")
    # pillar
    c.rect(10, 19, 12, 18, "4")
    c.vline(10, 19, 36, "5"); c.vline(11, 19, 36, "5")
    c.vline(20, 19, 36, "3"); c.vline(21, 19, 36, "2")
    for y in (24, 31):                                 # carved bands
        c.hline(10, 21, y, "3"); c.hline(10, 21, y + 1, "5")
    # votive bowl
    c.rect(11, 28, 10, 2, "3"); c.hline(12, 19, 30, "2"); c.hline(11, 20, 28, "6")
    # sun disc on top, stone rim
    c.shaded_ellipse(15.5, 12.5, 9, 9, ["2", "3", "4", "5", "6"], light=(-0.6, -0.7))
    inner = ["Q", "R", "S", "T"] if lit else ["2", "3", "3", "4"]
    c.shaded_ellipse(15.5, 12.5, 6, 6, inner, light=(-0.4, -0.6))
    # sun-ray notches on the rim
    for k in range(8):
        a = k * math.pi / 4
        x = int(round(15.5 + math.cos(a) * 8.2 - 0.5))
        y = int(round(12.5 + math.sin(a) * 8.2 - 0.5))
        c.set(x, y, "S" if lit else "2")


def _flame(c, cx, base, heights, bright):
    for k, h in enumerate(heights):
        x = cx - len(heights) // 2 + k
        for y in range(h):
            yy = base - y
            if bright:
                ch = "U" if y < h * 0.4 and 0 < k < len(heights) - 1 else ("T" if y < h * 0.7 else "S")
            else:
                ch = "R" if y < h * 0.5 else "Q"
            c.set(x, yy, ch)


def shrine_frames(state):
    """32x48, anchor (16, 45). state: dormant | lit | pray (4 frames each)."""
    frames = []
    for i in range(4):
        c = Canvas(32, 48)
        _shrine_body(c, state != "dormant")
        if state == "dormant":
            # a single ember glowing in the cold bowl
            c.set(15 + (i // 2), 27, "R" if i % 2 else "Q")
            c.set(16, 12, "Q" if i in (1, 2) else "3")
        else:
            hs = [[2, 4, 6, 5, 3, 2], [3, 5, 5, 6, 4, 2], [2, 4, 7, 5, 4, 3], [3, 6, 6, 5, 3, 2]][i]
            if state == "pray":
                hs = [h + 3 for h in hs]
            _flame(c, 16, 27, hs, True)
            # glint travelling round the disc
            a = i * math.pi / 2 - math.pi / 4
            c.set(int(15.5 + math.cos(a) * 4.5), int(12.5 + math.sin(a) * 4.5), "U")
            c.set(15, 11, "U"); c.set(16, 12, "U"); c.set(16, 11, "T")
        out = c.outlined()
        if state == "pray":
            # rays bursting from the disc, longer each frame
            for k in range(8):
                a = k * math.pi / 4 + math.pi / 8
                for r in range(10, 12 + i * 2):
                    x = int(round(15.5 + math.cos(a) * r))
                    y = int(round(12.5 + math.sin(a) * r))
                    if out.get(x, y) == ".":
                        out.set(x, y, "U" if r % 2 else "T")
        frames.append(out)
    return frames


# ----------------------------------------------------------------- lever
def lever_frames():
    """16x32, anchor (8, 29). 0 = up/left (closed), 1 = middle, 2 = right (open)."""
    frames = []
    for angle in (-32, 0, 32):
        c = Canvas(16, 32)
        # handle (drawn first: the base covers its pivot)
        a = math.radians(angle - 90)
        px, py = 8, 23
        tx, ty = px + math.cos(a) * 11, py + math.sin(a) * 11
        c.line(px, py, int(round(tx)), int(round(ty)), "M")
        c.line(px + 1, py, int(round(tx)) + 1, int(round(ty)), "L")
        c.shaded_ellipse(round(tx) + 0.5, round(ty) + 0.5, 2.2, 2.2, ["F", "G", "H", "I"])
        # stone base with an iron slot
        c.rect(3, 22, 10, 8, "4")
        c.hline(3, 12, 22, "6"); c.hline(3, 12, 23, "5")
        c.vline(3, 22, 29, "5"); c.vline(12, 22, 29, "3"); c.hline(3, 12, 29, "2")
        c.hline(5, 10, 25, "A"); c.hline(5, 10, 26, "B")
        c.set(4, 27, "C"); c.set(11, 27, "C")           # rivets
        frames.append(c.outlined())
    return frames


# --------------------------------------------------------- puzzle brazier
def _brazier_bowl(c):
    c.line(4, 28, 6, 22, "B"); c.line(11, 28, 9, 22, "A")
    c.line(5, 28, 7, 22, "C")
    c.rect(3, 18, 10, 4, "B"); c.hline(3, 12, 18, "D"); c.hline(4, 11, 21, "A")
    c.hline(2, 13, 17, "C")
    # a sun mark on the bowl: these braziers belong together
    c.hline(6, 9, 19, "T"); c.hline(6, 9, 20, "S"); c.set(5, 19, "R"); c.set(10, 19, "R")


def puzzle_brazier_frames(state):
    """16x32, anchor (8, 29). cold: 1 frame; burning: 4; low: 4 (about to go out)."""
    if state == "cold":
        c = Canvas(16, 32)
        _brazier_bowl(c)
        for x in range(4, 12):                       # banked embers, waiting
            c.set(x, 17, "Q" if x % 3 == 0 else ("R" if x % 3 == 1 else "1"))
        c.set(6, 16, "Q"); c.set(9, 16, "R")
        return [c.outlined()]
    frames = []
    for i in range(4):
        c = Canvas(16, 32)
        _brazier_bowl(c)
        for x in range(4, 12):
            c.set(x, 17, "R" if (x + i) % 3 else "S")
        if state == "burning":
            hs = [[3, 6, 8, 7, 5, 3], [4, 7, 7, 8, 4, 2], [2, 5, 9, 6, 6, 3], [3, 7, 8, 8, 5, 2]][i]
            _flame(c, 8, 16, hs, True)
        else:
            hs = [[1, 2, 3, 2, 1, 0], [0, 2, 2, 3, 1, 1], [1, 1, 3, 2, 2, 0], [0, 2, 3, 2, 1, 1]][i]
            _flame(c, 8, 16, hs, False)
        frames.append(c.outlined())
    return frames


# --------------------------------------------------------- heart container
def heart_container_frames():
    """16x16, anchor (8, 14) like the other pickups. 4 frames: a shine sweeps across."""
    shape = [
        "..##....##..",
        ".####..####.",
        "############",
        "############",
        "############",
        ".##########.",
        "..########..",
        "...######...",
        "....####....",
        ".....##.....",
    ]
    frames = []
    for i in range(4):
        c = Canvas(16, 16)
        for y, row in enumerate(shape):
            for x, ch in enumerate(row):
                if ch == "#":
                    # gold frame on the silhouette's border, crimson inside
                    edge = any(
                        not (0 <= y + dy < len(shape) and 0 <= x + dx < len(row))
                        or shape[y + dy][x + dx] != "#"
                        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                    if edge:
                        c.set(x + 2, y + 3, "T" if y < 4 else ("S" if y < 7 else "R"))
                    else:
                        c.set(x + 2, y + 3, "H" if x + y < 8 else ("G" if x + y < 12 else "F"))
        c.set(5, 5, "J"); c.set(4, 6, "J"); c.set(5, 6, "I")       # highlight
        sx = 3 + i * 3                                              # shine sweep
        for k in range(3):
            x, y = sx + k, 9 - k
            if c.get(x, y) in ("F", "G", "H"):
                c.set(x, y, "I")
        frames.append(c.outlined())
    return frames


# ----------------------------------------------------------------- tablet
def tablet():
    """16x32 lore stele, anchor (8, 30)."""
    c = Canvas(16, 32)
    c.rect(2, 26, 12, 5, "3"); c.hline(2, 13, 26, "5"); c.hline(2, 13, 30, "2")
    c.rect(3, 9, 10, 17, "4")
    c.ellipse(8, 9.5, 5, 3.5, "4")                       # rounded top
    c.vline(3, 9, 25, "5"); c.vline(12, 9, 25, "3")
    c.hline(5, 10, 6, "5")
    for y in range(12, 24, 2):                            # engraved lines
        r = rng(y)
        x0, x1 = 5, 10 - r.randint(0, 2)
        for x in range(x0, x1 + 1):
            if r.random() < 0.8:
                c.set(x, y, "2")
    c.set(7, 9, "k"); c.set(8, 9, "k"); c.set(7, 10, "j"); c.set(8, 10, "l")   # glyph
    return c.outlined()


# ------------------------------------------------------------ cracked wall
def cracked_wall_frames():
    """32x32: the two face rows of a 2-wide ashlar wall opening. Frames 0-2 are
    ever more damaged (hits), 3 is the broken opening (only rubble left)."""
    import architecture as arch
    base = Canvas(32, 32)
    for row in range(2):
        for col in range(2):
            t = arch.face_tile_style("a", row, 0, 0, 500 + row * 2 + col)
            base.blit(t, col * 16, row * 16)
    r = rng(31)
    main = []
    x = 15
    for y in range(4, 30):
        main.append((x, y))
        x = max(6, min(25, x + r.choice([-1, 0, 0, 1])))
    frames = []
    for stage in range(3):
        c = base.copy()
        for (x, y) in main:
            c.set(x, y, "0"); c.set(x - 1, y, "1")
        branches = [((15, 12), (1, 1)), ((14, 20), (-1, 1)), ((16, 8), (1, -1)),
                    ((13, 24), (-1, -1)), ((17, 17), (1, 0))][:2 + stage * 2]
        for (bx, by), (dx, dy) in branches:
            px, py = bx, by
            for k in range(5 + stage * 2):
                px += dx if k % 2 == 0 else 0
                py += dy if k % 3 == 0 else 0
                c.set(px, py, "1")
        if stage >= 1:                                   # chunks knocked out
            c.rect(12, 14, 5, 4, "1"); c.rect(13, 15, 3, 2, "0")
        if stage >= 2:
            c.rect(17, 20, 4, 3, "1"); c.rect(18, 21, 2, 1, "0")
            c.rect(9, 6, 3, 3, "1")
        for k in range(3 + stage * 2):                   # dust at the foot
            c.set(8 + k * 3 + (k % 2), 31 - (k % 2), "6")
        frames.append(c)
    # broken: rubble left on both sides of the opening
    c = Canvas(32, 32)
    for (x0, w, h) in ((0, 6, 5), (26, 6, 6), (10, 4, 2), (19, 5, 3)):
        for y in range(32 - h, 32):
            for x in range(x0, x0 + w):
                c.set(x, y, r.choice(["3", "4", "4", "5"]))
    c.set(1, 26, "5"); c.set(28, 25, "5")
    frames.append(c.outlined())
    return frames


# ------------------------------------------------------------------ ward
def ward_frames(state):
    """16x32 segment of an arcane barrier (tile side by side), anchor (8, 30).
    loop: 4 frames, streams of light rising; rise: 4 frames growing from the floor."""
    frames = []
    for i in range(4):
        c = Canvas(16, 32)
        top = 3 if state == "loop" else 30 - (i + 1) * 7
        top = max(top, 3)
        for x in range(1, 16, 3):
            phase = (x * 5) % 8
            for y in range(top, 30):
                v = (y + i * 2 + phase) % 8
                if v < 4:
                    c.set(x, y, "l" if v == 0 else ("k" if v < 3 else "j"))
        for x in (0, 15):                                # the segment's posts
            for y in range(top, 31):
                if (y + i) % 3:
                    c.set(x, y, "k")
        if state == "loop" or i == 3:
            for x in range(16):                          # glyph band
                c.set(x, 13, "l" if (x + i) % 4 == 0 else "k")
                c.set(x, 14, "j" if x % 2 else "i")
            for x in range(16):
                c.set(x, 30, "i"); c.set(x, 29, "j" if (x + i) % 2 else "k")
        frames.append(c)
    return frames
