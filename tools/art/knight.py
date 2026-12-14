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
