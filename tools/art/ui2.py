"""Version 2 interface art: boss health bar, damage direction marker, save
icon, blank key cap for rebound prompts and the map screen's symbols.

Same palette and outline rules as ui.py. Every map symbol has its own shape,
so none of them is told apart by colour alone (handbook ch. 40 / 53).
"""
from canvas import Canvas


def keycap():
    """Blank key cap, 16x16; 9-slice margins 5 (x) / 4 (top) / 5 (bottom)."""
    c = Canvas(16, 16)
    c.rect(3, 2, 10, 10, "7"); c.hline(3, 12, 2, "9"); c.hline(3, 12, 11, "5")
    c.vline(3, 2, 11, "8"); c.vline(12, 2, 11, "5")
    c.rect(3, 12, 10, 2, "4")
    return c.outlined()


def boss_bar_under():
    """Trough of the boss bar, 12x10; 9-slice margins 3."""
    c = Canvas(12, 10)
    c.rect(0, 0, 12, 10, "0")
    c.rect(1, 1, 10, 8, "2")
    c.hline(1, 10, 1, "1")
    c.hline(1, 10, 8, "4")
    return c


def boss_bar_fill():
    """Crimson fill, 12x10 (drawn inside the trough); 9-slice margins 3."""
    c = Canvas(12, 10)
    c.rect(1, 2, 10, 6, "H")
    c.hline(1, 10, 2, "J"); c.hline(1, 10, 3, "I"); c.hline(1, 10, 6, "G"); c.hline(1, 10, 7, "G")
    return c


def boss_bar_trail():
    """Pale trail that shows the chunk just lost, 12x10."""
    c = Canvas(12, 10)
    c.rect(1, 2, 10, 6, "c")
    c.hline(1, 10, 2, "e"); c.hline(1, 10, 7, "b")
    return c


def damage_markers():
    """Chevrons for the 8 directions a hit can come from, 11x11 each, in the
    order right, down-right, down, down-left, left, up-left, up, up-right
    (drawn, not rotated in game, so the pixels stay crisp)."""
    right = Canvas(11, 11)
    for i, (x, y) in enumerate([(4, 1), (5, 2), (6, 3), (7, 4), (8, 5), (7, 6), (6, 7), (5, 8), (4, 9)]):
        right.set(x, y, "J" if y == 5 else "I")
        right.set(x - 1, y, "I")
        right.set(x - 2, y, "H")
    right.set(8, 5, "9")
    diag = Canvas(11, 11)       # points down-right
    for x in range(2, 9):
        diag.set(x, 7, "I"); diag.set(x, 8, "H")
    for y in range(2, 9):
        diag.set(7, y, "I"); diag.set(8, y, "H")
    diag.set(8, 8, "J"); diag.set(7, 7, "J")
    right = right.outlined()
    diag = diag.outlined()
    return [right, diag, right.rotated90(3), diag.rotated90(3), right.rotated90(2),
            diag.rotated90(2), right.rotated90(1), diag.rotated90(1)]


def save_icon():
    """Shrine flame over a small altar, 13x13 (save confirmation)."""
    c = Canvas(13, 13)
    c.rect(3, 9, 7, 3, "5"); c.hline(3, 9, 9, "7"); c.hline(3, 9, 11, "3")
    c.rect(4, 8, 5, 1, "6")
    flame = [(6, 1), (5, 2), (6, 2), (7, 3), (5, 3), (6, 3), (4, 4), (5, 4), (6, 4), (7, 4),
             (4, 5), (5, 5), (6, 5), (7, 5), (8, 5), (5, 6), (6, 6), (7, 6), (5, 7), (6, 7), (7, 7)]
    for (x, y) in flame:
        c.set(x, y, "S")
    for (x, y) in ((6, 3), (6, 4), (5, 5), (6, 5), (6, 6), (6, 7)):
        c.set(x, y, "U")
    c.set(7, 6, "T"); c.set(5, 4, "T")
    return c.outlined()


# ------------------------------------------------------------------ map symbols
def _icon(rows):
    art = Canvas.from_ascii(rows)
    c = Canvas(art.w + 2, art.h + 2)
    c.blit(art, 1, 1)
    return c.outlined()


def map_icons():
    """Map symbols, 11x11 each (9x9 art plus outline), in this order (shapes differ, not only colour)."""
    icons = {}
    icons["player"] = _icon([
        "....U....",
        "...UUU...",
        "..UUTUU..",
        ".UUTTTUU.",
        "UUUTTTUUU",
        "...TTT...",
        "...TTT...",
        "...SSS...",
        ".........",
    ])
    icons["shrine"] = _icon([
        "....S....",
        "...STS...",
        "...TUT...",
        "..STUTS..",
        "...TTT...",
        "..77777..",
        "..65556..",
        ".7777777.",
        ".........",
    ])
    icons["door_iron"] = _icon([
        ".DDDDDDD.",
        ".DEEEEED.",
        ".DE000ED.",
        ".DE000ED.",
        ".DEE0EED.",
        ".DEE0EED.",
        ".DEEEEED.",
        ".DDDDDDD.",
        ".........",
    ])
    icons["door_gold"] = _icon([
        ".SSSSSSS.",
        ".STTTTTS.",
        ".ST000TS.",
        ".ST000TS.",
        ".STT0TTS.",
        ".STT0TTS.",
        ".STTTTTS.",
        ".SSSSSSS.",
        ".........",
    ])
    icons["door_open"] = _icon([
        ".55...55.",
        ".56...65.",
        ".56...65.",
        ".56...65.",
        ".56...65.",
        ".56...65.",
        ".56...65.",
        ".55...55.",
        ".........",
    ])
    icons["gate"] = _icon([
        "666666666",
        "6.6.6.6.6",
        "6.6.6.6.6",
        "6.6.6.6.6",
        "6.6.6.6.6",
        "6.6.6.6.6",
        "6.6.6.6.6",
        "6.6.6.6.6",
        ".........",
    ])
    icons["chest"] = _icon([
        ".........",
        ".NNNNNNN.",
        "NMMMMMMMN",
        "NMMMSMMMN",
        "SSSSUSSSS",
        "NMMMSMMMN",
        "NMMMMMMMN",
        "NNNNNNNNN",
        ".........",
    ])
    icons["exit"] = _icon([
        ".TTTTTTT.",
        ".T99999T.",
        ".T9UUU9T.",
        ".T6666.T.",
        ".T5555.T.",
        ".T4444.T.",
        ".T3333.T.",
        ".TTTTTTT.",
        ".........",
    ])
    icons["boss"] = _icon([
        "..ddddd..",
        ".ddddddd.",
        "dd00d00dd",
        "dd00d00dd",
        ".ddd0ddd.",
        "..d0d0d..",
        "..ddddd..",
        "...d.d...",
        ".........",
    ])
    icons["lever"] = _icon([
        "......E..",
        ".....ED..",
        "....ED...",
        "...ED....",
        "..ED.....",
        ".5555555.",
        ".6777776.",
        ".5555555.",
        ".........",
    ])
    icons["key"] = _icon([
        ".........",
        ".TTT.....",
        "TU.TTTTTT",
        "TT.T..T.T",
        ".TTT.....",
        ".........",
        ".........",
        ".........",
        ".........",
    ])
    icons["secret"] = _icon([
        ".........",
        "...lll...",
        "..l...l..",
        "......l..",
        ".....l...",
        "....l....",
        ".........",
        "....l....",
        ".........",
    ])
    return icons


MAP_ICON_ORDER = ["player", "shrine", "door_iron", "door_gold", "door_open", "gate", "chest",
                  "exit", "boss", "lever", "key", "secret"]
