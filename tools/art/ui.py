"""UI art: 9-slice panel and buttons, HUD icons, slider parts, cursor, logo, vignette.

Same palette and 1px dark outline rule as the game sprites, so menus look like
they belong to the dungeon (carved stone with gold fittings).
"""
import numpy as np
from PIL import Image

from canvas import Canvas, BAYER4
import font
from palette import RGBA_TABLE, INDEX


def panel():
    """24x24 9-slice stone frame (margins 7) with gold corner studs."""
    c = Canvas(24, 24)
    c.rect(0, 0, 24, 24, "0")
    c.rect(1, 1, 22, 22, "4")
    c.hline(1, 22, 1, "6"); c.vline(1, 1, 22, "5")
    c.hline(1, 22, 22, "2"); c.vline(22, 1, 22, "3")
    c.hline(2, 21, 2, "5"); c.vline(2, 2, 21, "5")
    c.rect(4, 4, 16, 16, "0")
    # Flat fill: the centre (pixels 7..16) is stretched by the 9-slice, so any
    # pattern there would turn into big blocks. Inner shadow stays in the margins.
    c.rect(5, 5, 14, 14, "2")
    c.hline(5, 18, 5, "1"); c.vline(5, 5, 18, "1")
    c.hline(6, 18, 6, "1")
    for (x, y) in ((2, 2), (20, 2), (2, 20), (20, 20)):
        c.set(x, y, "S"); c.set(x + 1, y, "R"); c.set(x, y + 1, "R"); c.set(x + 1, y + 1, "Q")
    return c


def button(state):
    """32x14 9-slice button (margins 5 x / 4 y). state: normal, hover, pressed, disabled."""
    c = Canvas(32, 14)
    face, hi, lo, edge = {
        "normal": ("3", "5", "2", "4"),
        "hover": ("4", "6", "2", "5"),
        "pressed": ("2", "1", "3", "2"),
        "disabled": ("2", "3", "1", "2"),
    }[state]
    c.rect(0, 0, 32, 14, "0")
    c.rect(1, 1, 30, 12, face)
    if state == "pressed":
        c.hline(1, 30, 1, hi); c.vline(1, 1, 12, hi)          # inset shadow
        c.hline(2, 30, 12, lo)
    else:
        c.hline(1, 30, 1, hi); c.vline(1, 1, 11, edge)
        c.hline(1, 30, 12, lo); c.vline(30, 2, 12, lo)
        c.hline(2, 29, 11, edge if state != "disabled" else face)
    if state == "hover":
        # gold rim + ember studs: the focused / hovered button glows
        c.hline(0, 31, 0, "R"); c.hline(0, 31, 13, "Q"); c.vline(0, 0, 13, "R"); c.vline(31, 0, 13, "Q")
        c.set(0, 0, "0"); c.set(31, 0, "0"); c.set(0, 13, "0"); c.set(31, 13, "0")
        c.set(3, 6, "S"); c.set(3, 7, "R"); c.set(28, 6, "S"); c.set(28, 7, "R")
    return c


HEART = [
    ".##.##.",
    "#######",
    "#######",
    ".#####.",
    "..###..",
    "...#...",
]


def heart_icon(full):
    c = Canvas(9, 8)
    for y, row in enumerate(HEART):
        for x, ch in enumerate(row):
            if ch == "#":
                c.set(x + 1, y + 1, "I" if full else "1")
    if full:
        c.set(2, 2, "J"); c.set(3, 2, "J"); c.set(2, 3, "J")
        for x in range(3, 6):
            c.set(x + 1, 5, "H")
        c.set(4, 6, "H")
    else:
        for y, row in enumerate(HEART):
            for x, ch in enumerate(row):
                if ch == "#" and (y == 0 or x in (0, 6) or y == 5 or row[max(0, x - 1)] == "." or
                                  (x + 1 < 7 and row[x + 1] == ".")):
                    c.set(x + 1, y + 1, "3")
    return c.outlined()


def coin_icon():
    c = Canvas(8, 8)
    c.ellipse(3.5, 3.5, 2.6, 2.6, "S")
    c.set(2, 2, "U"); c.set(3, 2, "T"); c.set(2, 3, "T")
    c.vline(4, 2, 5, "R"); c.set(5, 5, "R"); c.set(5, 4, "R")
    return c.outlined()


def key_icon(kind):
    light, mid, dark = ("E", "D", "C") if kind == "iron" else ("U", "S", "R")
    c = Canvas(11, 7)
    for (x, y) in ((1, 1), (2, 1), (1, 3), (2, 3), (1, 2)):
        c.set(x, y, mid)
    c.set(3, 2, mid); c.set(0, 2, mid); c.set(3, 1, dark); c.set(3, 3, dark)
    c.set(1, 1, light)
    c.hline(4, 9, 2, mid); c.set(8, 3, dark); c.set(9, 3, dark); c.set(6, 3, dark)
    c.hline(4, 9, 2, mid); c.set(5, 2, light)
    return c.translated(0, 1).outlined()


def slider_track():
    c = Canvas(8, 6)
    c.rect(0, 0, 8, 6, "0")
    c.rect(1, 1, 6, 4, "1")
    c.hline(1, 6, 1, "0")
    return c


def slider_fill():
    c = Canvas(8, 6)
    c.rect(0, 0, 8, 6, "0")
    c.rect(1, 1, 6, 4, "R")
    c.hline(1, 6, 1, "S"); c.hline(1, 6, 4, "Q")
    return c


def slider_grabber(highlight):
    c = Canvas(7, 10)
    c.rect(1, 1, 5, 8, "S" if highlight else "D")
    c.vline(1, 1, 8, "T" if highlight else "E")
    c.vline(5, 1, 8, "R" if highlight else "C")
    c.hline(2, 4, 4, "R" if highlight else "C")
    c.hline(2, 4, 5, "T" if highlight else "E")
    return c.outlined()


def checkbox(checked):
    c = Canvas(9, 9)
    c.rect(0, 0, 9, 9, "0")
    c.rect(1, 1, 7, 7, "1")
    c.hline(1, 7, 1, "0"); c.hline(1, 7, 7, "3"); c.vline(7, 1, 7, "3")
    if checked:
        for (x, y) in ((2, 4), (3, 5), (4, 6), (5, 4), (6, 3), (6, 2), (5, 5)):
            c.set(x, y, "S")
        c.set(3, 4, "T"); c.set(4, 5, "R")
    return c


def cursor():
    rows = [
        "0.........",
        "00........",
        "0E0.......",
        "0ED0......",
        "0EDD0.....",
        "0EDDD0....",
        "0EDDDD0...",
        "0EDDDDD0..",
        "0EDD0000..",
        "0ED0SR0...",
        "000.0RQ0..",
        ".....00...",
    ]
    return Canvas.from_ascii([r.replace(".", " ") for r in rows])


LOGO_GLYPHS = {
    "D": ["#######...", ".##...##..", ".##....##.", ".##....##.", ".##....##.", ".##....##.",
          ".##....##.", ".##....##.", ".##....##.", ".##....##.", ".##...##..", "#######..."],
    "U": ["###....###", ".##....##.", ".##....##.", ".##....##.", ".##....##.", ".##....##.",
          ".##....##.", ".##....##.", ".##....##.", ".##....##.", "..##..##..", "...####..."],
    "N": ["###....###", ".####..##.", ".##.##.##.", ".##.##.##.", ".##..####.", ".##..####.",
          ".##...###.", ".##...###.", ".##....##.", ".##....##.", ".##....##.", "###....###"],
    "G": ["..######..", ".##....##.", "##......##", "##........", "##........", "##...#####",
          "##.....##.", "##.....##.", "##.....##.", "##.....##.", ".##....##.", "..#######."],
    "E": ["#########", ".##....##", ".##.....#", ".##......", ".##...#..", ".######..",
          ".##...#..", ".##......", ".##......", ".##.....#", ".##....##", "#########"],
    "O": ["..######..", ".##....##.", "##......##", "##......##", "##......##", "##......##",
          "##......##", "##......##", "##......##", "##......##", ".##....##.", "..######.."],
    "B": ["########..", ".##....##.", ".##.....##", ".##.....##", ".##....##.", ".#######..",
          ".##....##.", ".##.....##", ".##.....##", ".##.....##", ".##....##.", "########.."],
}


def logo(word="DUNGEONBOUND", s=2):
    """Title logo: hand-drawn 2px-stroke serif capitals at 2x, chiselled stone
    shading, an ember glow and a sword underneath."""
    rows = [""] * 12
    for i, ch in enumerate(word):
        g = LOGO_GLYPHS[ch]
        rows = [r + (".." if i else "") + g[k] for k, r in enumerate(rows)]
    tw, th = len(rows[0]) * s, 12 * s
    W, H = tw + 16, th + 22
    ox, oy = 8, 4
    ink = np.zeros((H, W), dtype=bool)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "#":
                ink[oy + y * s:oy + (y + 1) * s, ox + x * s:ox + (x + 1) * s] = True
    c = Canvas(W, H)
    glow = np.zeros_like(ink)
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            if dx * dx + dy * dy <= 10:
                glow |= np.roll(np.roll(ink, dy, 0), dx, 1)
    for y in range(H):
        for x in range(W):
            if glow[y, x] and not ink[y, x] and BAYER4[y % 4][x % 4] < 6:
                c.set(x, y, "G")
    for y in range(H - 2):
        for x in range(W):
            if ink[y, x] and not ink[y + 2, x]:
                c.set(x, y + 2, "0")
    ramp = ["8", "8", "7", "7", "6", "6", "5", "5", "4"]
    for y in range(H):
        for x in range(W):
            if not ink[y, x]:
                continue
            col = ramp[min(len(ramp) - 1, (y - oy) * len(ramp) // th)]
            if not ink[y - 1, x]:
                col = "9"
            elif not ink[y + 1, x]:
                col = "3"
            elif not ink[y, x + 1]:
                col = "4" if col < "7" else "5"
            elif not ink[y, x - 1]:
                col = "8" if col >= "6" else "6"
            c.set(x, y, col)
    rnd = np.random.RandomState(11)
    for _ in range(28):
        x, y = rnd.randint(ox, ox + tw), rnd.randint(oy + 3, oy + th - 3)
        if ink[y, x] and ink[y + 1, x + 1] and ink[y - 1, x]:
            c.set(x, y, "4"); c.set(x + 1, y + 1, "4")
    c = c.outlined()
    sy = oy + th + 9
    x0, x1 = 34, W - 22
    c.hline(x0, x1, sy - 1, "E"); c.hline(x0, x1, sy, "D"); c.hline(x0, x1, sy + 1, "C")
    for t in range(6):
        x = x1 + 1 + t
        if t < 3:
            c.set(x, sy - 1, "E" if t < 2 else "D"); c.set(x, sy, "D"); c.set(x, sy + 1, "C")
        else:
            c.set(x, sy, "E")
    c.vline(30, sy - 5, sy + 5, "T"); c.vline(31, sy - 6, sy + 6, "S"); c.vline(32, sy - 5, sy + 5, "R")
    c.hline(16, 29, sy - 1, "N"); c.hline(16, 29, sy, "M"); c.hline(16, 29, sy + 1, "L")
    for x in range(17, 29, 3):
        c.set(x, sy - 1, "L"); c.set(x + 1, sy, "L")
    c.rect(11, sy - 2, 5, 5, "S"); c.hline(11, 15, sy - 2, "T"); c.hline(11, 15, sy + 2, "R")
    c.set(13, sy, "I"); c.set(12, sy - 1, "U")
    return c.outlined()


def vignette(w=160, h=90, rgb=None, inner=0.62, strength=0.8):
    """Dithered vignette overlay (alpha only). Defaults to the outline colour;
    pass rgb=(255, 255, 255) for a tintable mask (used for the low-health pulse)."""
    if rgb is None:
        rgb = RGBA_TABLE[INDEX["0"]][:3]
    r, g, b = rgb
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            dx = (x + 0.5) / w * 2 - 1
            dy = (y + 0.5) / h * 2 - 1
            d = (dx * dx * 0.85 + dy * dy) ** 0.5
            a = max(0.0, min(1.0, (d - inner) / 0.55)) ** 1.4 * strength
            level = int(a * 8 + BAYER4[y % 4][x % 4] / 16.0)
            px[x, y] = (r, g, b, min(255, int(level / 8 * 255)))
    return img
