"""Collectibles and progression objects: coins, hearts, keys, chests, doors,
gate, exit stairway and the interact prompt."""
from canvas import Canvas

HEART = [
    ".HH.HH.",
    "HIJHIIH",
    "HJIIIIH",
    "HIIIIIH",
    ".GIIIG.",
    "..GIG..",
    "...G...",
]


def coin_frames():
    """16x16, 6 frames: a gold coin spinning. Coin sits low in the cell."""
    widths = [4, 3, 2, 0, 2, 3]
    frames = []
    for i, hw in enumerate(widths):
        c = Canvas(16, 16)
        cx, cy = 8, 10
        if hw == 0:
            c.vline(cx, cy - 3, cy + 3, "S")
            c.vline(cx - 1, cy - 3, cy + 3, "T")
        else:
            c.shaded_ellipse(cx, cy + 0.5, hw + 0.5, 4.0, ["R", "S", "T", "U"], light=(-0.8, -0.6))
            if hw >= 3:
                c.vline(cx, cy - 1, cy + 2, "R")       # embossed mark
                c.set(cx - 1, cy - 2, "U")
        frames.append(c.outlined())
    return frames


def heart_frames():
    frames = []
    base = Canvas.from_ascii(HEART)
    for i in range(4):
        c = Canvas(16, 16)
        c.blit(base, 4, 5 if i != 2 else 4)
        if i == 1:
            c.set(6, 6, "9")
        if i == 2:
            c.set(5, 5, "9"); c.set(6, 5, "J")
        frames.append(c.outlined())
    return frames


def key_frames(kind):
    ramp = {"iron": ["A", "B", "C", "D", "E"], "gold": ["Q", "R", "S", "T", "U"]}[kind]
    frames = []
    for i in range(4):
        c = Canvas(16, 16)
        # bow (ring)
        c.ellipse(4.5, 8.5, 3, 3, ramp[2])
        c.ellipse(4.5, 8.5, 1.4, 1.4, ".")
        c.set(3, 6, ramp[4]); c.set(2, 7, ramp[3])
        c.set(6, 10, ramp[1]); c.set(5, 11, ramp[1])
        # shaft + teeth
        c.hline(7, 13, 8, ramp[3]); c.hline(7, 13, 9, ramp[1])
        c.rect(11, 10, 1, 2, ramp[2]); c.rect(13, 10, 1, 3, ramp[2])
        if kind == "gold":
            c.set(4, 8, "I")    # ruby set in the bow
        glint_x = [None, 3, 8, 12][i]
        if glint_x is not None:
            c.set(glint_x, 7 if glint_x < 7 else 8, "9")
        frames.append(c.outlined())
    return frames


def chest_frames(ornate):
    """16x16, 4 frames: closed, lid lifting, open (glow), open empty."""
    wood = ["K", "L", "M", "N"] if ornate else ["L", "M", "N", "P"]
    trim = ["R", "S", "T"] if ornate else ["A", "B", "C"]
    frames = []
    for i in range(4):
        c = Canvas(16, 16)
        # box body
        c.rect(2, 8, 12, 6, wood[2])
        c.hline(2, 13, 13, wood[0]); c.hline(2, 13, 8, wood[3])
        c.vline(2, 8, 13, trim[1]); c.vline(13, 8, 13, trim[0])
        c.hline(2, 13, 11, wood[1])
        if i == 0:
            # closed lid
            c.rect(2, 4, 12, 4, wood[2]); c.hline(3, 12, 3, wood[3]); c.hline(2, 13, 4, wood[3])
            c.hline(2, 13, 7, wood[0])
            c.vline(2, 4, 7, trim[1]); c.vline(13, 4, 7, trim[0])
            c.rect(7, 6, 2, 3, trim[2]); c.set(7, 8, "0")              # lock
        else:
            lift = [0, 2, 4, 4][i]
            # inside of the chest
            c.rect(3, 6, 10, 2, "1")
            if i == 2:
                c.rect(4, 6, 8, 2, "T"); c.hline(5, 10, 5, "U")        # treasure glow
            # lid swung back
            top = 6 - lift - 2
            c.rect(2, top, 12, 2, wood[1]); c.hline(2, 13, top, wood[3])
            c.vline(2, top, top + 1, trim[1]); c.vline(13, top, top + 1, trim[0])
        if ornate:
            # v2 value pass (docs/VALUE_AUDIT.md): gold straps and bands on dark
            # wood, so the vault's prize reads as light-on-dark in grayscale
            for x in (4, 11):
                c.vline(x, 9, 12, "S")
            c.hline(3, 12, 11, "T")
            if i == 0:
                for x in (4, 11):
                    c.vline(x, 4, 6, "S")
                c.hline(2, 13, 4, "T"); c.hline(3, 12, 3, "S")
                c.rect(7, 6, 2, 3, "U"); c.set(7, 8, "0")              # gold lock
            else:
                c.hline(3, 12, 6 - [0, 2, 4, 4][i] - 2, "T")           # lid band
            c.set(4, 10, "I"); c.set(11, 10, "I")                       # gems
        frames.append(c.outlined())
    return frames


def _door_closed(kind):
    c = Canvas(32, 32)
    if kind == "gate":
        c.rect(1, 0, 30, 32, ".")
        for x in range(3, 30, 4):
            c.vline(x, 0, 30, "C"); c.vline(x + 1, 0, 30, "A")
            c.set(x, 31, "D"); c.set(x + 1, 31, "B")                    # spikes
        for y in (6, 16, 25):
            c.hline(1, 30, y, "B"); c.hline(1, 30, y + 1, "A")
            for x in range(3, 30, 4):
                c.set(x, y, "D")
        return c
    planks = ["L", "M", "N"] if kind == "iron" else ["K", "L", "M"]
    band = ["A", "B", "C", "D"] if kind == "iron" else ["Q", "R", "S", "T"]
    c.rect(1, 1, 30, 31, planks[1])
    for x in range(1, 31, 5):
        c.vline(x, 1, 31, planks[0])
        c.vline(x + 1, 1, 31, planks[2])
    # arched top frame
    c.hline(1, 30, 0, band[0]); c.hline(1, 30, 1, band[2])
    for y in (7, 24):
        c.hline(1, 30, y, band[1]); c.hline(1, 30, y + 1, band[0])
        for x in range(3, 30, 6):
            c.set(x, y, band[3])                                         # rivets
    # lock plate
    c.rect(13, 13, 6, 8, band[2]); c.hline(13, 18, 13, band[3]); c.vline(18, 13, 20, band[1])
    c.rect(15, 15, 2, 2, "0"); c.vline(15, 17, 18, "0")
    if kind == "gold":
        c.set(14, 12, "T"); c.set(16, 11, "U"); c.set(17, 12, "T")       # crown crest
        c.set(16, 12, "I")
    return c


def door_frames(kind):
    """32x32, 4 frames: closed, then sliding up into the wall."""
    closed = _door_closed(kind)
    frames = []
    for i, shift in enumerate([0, 10, 20, 32]):
        c = Canvas(32, 32)
        # dark doorway behind the door
        c.rect(1, 0, 30, 32, "1")
        c.rect(1, 0, 30, 3, "0")
        c.blit(closed, 0, -shift)
        # stone jambs either side
        c.vline(0, 0, 31, "5"); c.vline(31, 0, 31, "2")
        if i == 3 and kind != "gate":
            # open: show threshold light on the floor of the corridor
            c.rect(1, 3, 30, 29, ".")
            c.vline(0, 0, 31, "5"); c.vline(31, 0, 31, "2")
            c.hline(1, 30, 0, "3"); c.hline(1, 30, 1, "2")
        if i == 3 and kind == "gate":
            c.rect(1, 3, 30, 29, ".")
            c.vline(0, 0, 31, "5"); c.vline(31, 0, 31, "2")
            for x in range(3, 30, 4):
                c.set(x, 0, "C"); c.set(x, 1, "D")                      # spikes peek out
        frames.append(c)
    return frames


def exit_frames():
    """32x32, 4 frames: stone stairs climbing north into daylight; light shafts drift."""
    from palette import shift
    frames = []
    treads = ["8", "7", "6", "5", "4", "3"]      # top step (nearest daylight) -> bottom
    risers = ["6", "5", "4", "3", "2", "2"]
    for i in range(4):
        c = Canvas(32, 32)
        c.rect(3, 0, 26, 32, "2")
        c.rect(3, 0, 26, 4, "U"); c.hline(3, 28, 3, "T"); c.hline(3, 28, 0, "9")
        for k in range(6):
            y = 4 + k * 4
            c.rect(3, y, 26, 2, treads[k]); c.hline(3, 28, y, shift(treads[k], 1))
            c.rect(3, y + 2, 26, 2, risers[k])
        c.rect(3, 28, 26, 4, "1")
        # side shadows so the stairwell reads as recessed
        for y in range(4, 32):
            c.set(3, y, shift(c.get(3, y), -1)); c.set(28, y, shift(c.get(28, y), -1))
        # drifting light shafts (diagonal, brighten by one ramp step)
        for x0 in (6 + i * 2, 18 + i * 2):
            for y in range(4, 28):
                x = x0 + (y - 4) // 4
                for dx in (0, 1, 2):
                    xx = x + dx
                    if 4 <= xx <= 27 and (dx != 2 or (y + i) % 2 == 0):
                        c.set(xx, y, shift(c.get(xx, y), 1))
        # stone jambs
        for x0 in (0, 29):
            c.rect(x0, 0, 3, 32, "4"); c.vline(x0, 0, 31, "5" if x0 == 0 else "3")
            c.vline(x0 + 2, 0, 31, "3" if x0 == 0 else "5")
            for y in (7, 15, 23):
                c.hline(x0, x0 + 2, y, "3")
        frames.append(c)
    return frames


def prompt_e():
    """Keycap 'E' interaction prompt, 16x16."""
    c = Canvas(16, 16)
    c.rect(3, 2, 10, 10, "7"); c.hline(3, 12, 2, "9"); c.hline(3, 12, 11, "5")
    c.vline(3, 2, 11, "8"); c.vline(12, 2, 11, "5")
    c.rect(3, 12, 10, 2, "4")
    for y in range(4, 10):
        c.set(6, y, "1")
    for x in range(6, 10):
        c.set(x, 4, "1"); c.set(x, 9, "1")
    c.set(7, 6, "1"); c.set(8, 6, "1")
    return c.outlined()
