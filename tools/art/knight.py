"""The player character: a crimson-plumed knight in blue steel.

Base poses are hand-authored 16x24 pixel grids (no outline; the rig adds it).
Palette letters: A-E steel, F-J crimson, K-P leather/wood, Q-U gold, 1-9 stone.
"""
import math

from canvas import Canvas
from humanoid import Rig

DOWN = Canvas.from_ascii([
    "................",
    ".......IH.......",
    "......IJHG......",
    ".....DDIHCC.....",
    "....DEEDDCCB....",
    "...DEEDDDCCCB...",
    "...DEDDDDCCCB...",
    "...D11111111B...",
    "...C1C1CC1C1B...",
    "...CCCCCCCCBB...",
    "....BCCCCBBA....",
    "..DEDAHIIHACCB..",
    ".DEEDCHIJIHCCBB.",
    ".DDCBHIIIHHBCBA.",
    ".CC.CHIHHHGB.BA.",
    ".CB.RSTSSSRQ.BA.",
    ".NM.HIHHHGGG.ML.",
    "....GHIHHGGF....",
    "....CDB..CBA....",
    "....CDB..CBA....",
    "....CCB..BBA....",
    "...LNMK..LMLK...",
    "...KLLK..KLLK...",
    "................",
])

UP = Canvas.from_ascii([
    "................",
    ".......IH.......",
    "......HIHG......",
    ".....DDIHCC.....",
    "....DEEHGCCB....",
    "...DEEDHGCCCB...",
    "...DEDDHGCCCB...",
    "...DDDDGFCCCB...",
    "...CDDCCCCCBB...",
    "...CCCCCCCCBB...",
    "....BCCCCBBA....",
    "..DEDGHHHHGCCB..",
    ".DEEDHIHHHGCCBB.",
    ".DDCGHIHHHGGCBA.",
    ".CC.GHHHHGGG.BA.",
    ".CB.GHHHHGGF.BA.",
    ".NM.GHHHGGGF.ML.",
    "....FGHGGGFF....",
    "....CDB..CBA....",
    "....CDB..CBA....",
    "....CCB..BBA....",
    "...LNMK..LMLK...",
    "...KLLK..KLLK...",
    "................",
])

# Facing right. The plume streams backwards (left).
SIDE = Canvas.from_ascii([
    "................",
    "......IJ........",
    ".....HIIH.......",
    "....GHHDDDC.....",
    "...GHDEEDDCC....",
    "...G.DEDDDCCB...",
    "...F.DDDDCCCB...",
    ".....CDDD1111...",
    ".....CCDC1C1B...",
    ".....BCCCCCBB...",
    "......BBCCBA....",
    ".....HDEDHIB....",
    "....GHDEDIJHB...",
    "....GHCDCIIHB...",
    "....GHBCBHHGB...",
    "....FRSNMSRQ....",
    ".....GHNMHGF....",
    ".....GHHHGGF....",
    "......CDDB......",
    "......CDDB......",
    "......CCBB......",
    "......LNMLK.....",
    "......KLLLK.....",
    "................",
])

# Side walk legs (rows 17-22 only). Near leg = lighter steel.
_SIDE_LEGS_A = [  # near leg forward
    "......BBBA......",
    ".....BA..CDB....",
    "....BA....CD....",
    "....BA....CDB...",
    "...KLK....LNMK..",
    "...KK.....KLLK..",
]
_SIDE_LEGS_PASS = [
    "......CDBA......",
    "......CDBA......",
    "......CDBA......",
    "......CCBA......",
    "......LNMLK.....",
    "......KLLLK.....",
]
_SIDE_LEGS_B = [  # far leg forward
    "......CDDB......",
    ".....CD..BA.....",
    "....CD....BA....",
    "...CDB....BA....",
    "...LNMK...KLK...",
    "...KLLK...KK....",
]


def _legs(rows):
    full = ["................"] * 17 + rows + ["................"]
    return Canvas.from_ascii(full)


SIDE_WALK_LEGS = [_legs(_SIDE_LEGS_A), _legs(_SIDE_LEGS_PASS), _legs(_SIDE_LEGS_B),
                  _legs(_SIDE_LEGS_PASS)]


def knight_sword(hx, hy, ang, length=11):
    """Longsword drawn from the hand outward along `ang` (radians)."""
    c = Canvas(32, 32)
    dx, dy = math.cos(ang), math.sin(ang)
    px, py = -dy, dx
    # blade: bright core with a darker back edge
    for t in range(2, length + 1):
        x, y = hx + dx * t, hy + dy * t
        c.set(round(x + px * 0.6), round(y + py * 0.6), "D")
    for t in range(2, length + 1):
        x, y = hx + dx * t, hy + dy * t
        c.set(round(x), round(y), "9" if t < length else "8")
    # crossguard
    for s in (-2, -1, 0, 1, 2):
        c.set(round(hx + dx * 1.5 + px * s), round(hy + dy * 1.5 + py * s), "T" if s <= 0 else "S")
    # gauntlet / grip
    c.set(round(hx), round(hy), "N")
    c.set(round(hx - dx), round(hy - dy), "M")
    c.set(round(hx - dx * 2), round(hy - dy * 2), "S")
    return c


RIG = Rig(DOWN, UP, SIDE, SIDE_WALK_LEGS)

# ------------------------------------------------------------------ v2 combo
# (angle offset from facing, lunge, smear_from) per frame.
# Slash (forehand): anticipation, smear, contact, follow-through, recover.
SLASH_KEYS = [(-125, -1, None), (-40, 1, -125), (20, 1, None), (70, 0, None), (40, 0, None)]
# Back-slash: chambers from the follow-through and cuts the other way round.
BACKSLASH_KEYS = [(85, -1, None), (25, 1, 85), (-40, 1, None), (-100, 0, None), (-60, 0, None)]
# Per-frame durations in milliseconds (the animation is the timing source:
# player.gd derives its startup / active / recovery windows from these).
SLASH_MS = [70, 40, 40, 70, 80]          # startup 70, active 70-150, total 300
BACKSLASH_MS = [90, 40, 50, 100, 120]    # startup 90, active 90-180, total 400
ROLL_MS = [40, 70, 70, 70, 70]           # i-frames on frames 1-3 (40-250 ms), total 320

_ROLL_HELM = {  # helm offset from the ball centre, per tumble frame
    "right": [(2, -3), (3, 2), (-2, 3)],
    "left": [(-2, -3), (-3, 2), (2, 3)],
    "down": [(0, -4), (0, 0), (0, 4)],
    "up": [(0, 4), (0, 0), (0, -4)],
}


def roll_ball(d, i):
    """Tucked knight: a shaded steel ball with cape and helm tumbling round."""
    c = Canvas(32, 32)
    cx, cy, r = 16.0, 21.5, 6.5
    c.shaded_ellipse(cx, cy, r, r - 0.5, "ABCCD")
    hx, hy = _ROLL_HELM[d][i]
    ang = math.atan2(hy, hx) if (hx or hy) else -math.pi / 2
    # cape: a crimson band on the side away from the helm
    for y in range(32):
        for x in range(32):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            rr = math.hypot(dx, dy)
            if rr > r - 0.2 or rr < r - 3.2:
                continue
            a = math.atan2(dy, dx) - (ang + math.pi)
            a = (a + math.pi) % (2 * math.pi) - math.pi
            if abs(a) < 0.95:
                c.set(x, y, "H" if dy < 0 else "G")
    # helm with plume
    px, py = int(cx + hx), int(cy + hy)
    c.rect(px - 2, py - 2, 5, 4, "B")
    c.rect(px - 1, py - 2, 3, 3, "D")
    c.set(px - 1, py - 2, "E")
    if d != "up" or i == 2:
        c.hline(px - 1, px + 1, py, "1")
    for k, ch in enumerate("JIH"):   # plume trails against the tumble
        c.set(px - 1 + k, py - 3, ch)
    return c
