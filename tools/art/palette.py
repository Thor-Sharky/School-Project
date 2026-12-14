"""Dungeonbound master palette.

Every sprite, tile, effect and UI element in the game is drawn ONLY with the
colours below. Sprites are authored as ASCII grids where each character is one
palette entry ('.' = transparent).

Colours are grouped into ramps ordered dark -> light. Shadows lean cool/violet,
highlights lean warm, which keeps the dark-fantasy mood consistent.
"""

TRANSPARENT = "."
OUTLINE = "0"

# (char, name, hex)
RAMPS = {
    "outline": [("0", "Outline Abyss", "#0b0910")],
    "stone": [
        ("1", "Stone 1 Void", "#16121f"),
        ("2", "Stone 2 Deep", "#231e2e"),
        ("3", "Stone 3 Dark", "#342e40"),
        ("4", "Stone 4 Shade", "#4a4357"),
        ("5", "Stone 5 Mid", "#655d72"),
        ("6", "Stone 6 Light", "#857d91"),
        ("7", "Stone 7 Pale", "#aaa3b4"),
        ("8", "Stone 8 Mist", "#d6d0dc"),
        ("9", "Stone 9 White", "#f5f1f7"),
    ],
    "steel": [
        ("A", "Steel 1", "#1c2540"),
        ("B", "Steel 2", "#2e3d63"),
        ("C", "Steel 3", "#4b628c"),
        ("D", "Steel 4", "#7591b8"),
        ("E", "Steel 5", "#b3cbe3"),
    ],
    "crimson": [
        ("F", "Crimson 1", "#2e0d1c"),
        ("G", "Crimson 2", "#5c1529"),
        ("H", "Crimson 3", "#93243a"),
        ("I", "Crimson 4", "#cc3d45"),
        ("J", "Crimson 5", "#f07c6c"),
    ],
    "wood": [
        ("K", "Wood 1", "#24140f"),
        ("L", "Wood 2", "#3e2418"),
        ("M", "Wood 3", "#633a22"),
        ("N", "Wood 4", "#8f5a32"),
        ("P", "Wood 5", "#bf8a52"),
    ],
    "gold": [
        ("Q", "Ember 1", "#5e2a0f"),
        ("R", "Ember 2", "#a3521a"),
        ("S", "Ember 3", "#de8b2a"),
        ("T", "Ember 4", "#f5c451"),
        ("U", "Ember 5", "#fff2b3"),
    ],
    "slime": [
        ("V", "Moss 1", "#0f2a1f"),
        ("W", "Moss 2", "#1b4d2f"),
        ("X", "Moss 3", "#2f7d3c"),
        ("Y", "Moss 4", "#5bb84a"),
        ("Z", "Moss 5", "#b0ec7c"),
    ],
    "bone": [
        ("b", "Bone 1", "#4d4433"),
        ("c", "Bone 2", "#85785a"),
        ("d", "Bone 3", "#bdb08c"),
        ("e", "Bone 4", "#ebe2c2"),
    ],
    "skin": [
        ("f", "Skin 1", "#6b3b2c"),
        ("g", "Skin 2", "#b06f52"),
        ("h", "Skin 3", "#e3ab85"),
    ],
    "arcane": [
        ("i", "Arcane 1", "#241238"),
        ("j", "Arcane 2", "#43215e"),
        ("k", "Arcane 3", "#6e3f99"),
        ("l", "Arcane 4", "#a878d6"),
    ],
    "teal": [
        ("m", "Teal 1", "#0f2c36"),
        ("n", "Teal 2", "#1a5560"),
        ("o", "Teal 3", "#2f8f8a"),
        ("p", "Teal 4", "#7fdcc4"),
    ],
}

# Flattened lookup tables -------------------------------------------------
CHARS = [TRANSPARENT]
HEX = {TRANSPARENT: None}
NAMES = {}
RAMP_OF = {}
for ramp_name, entries in RAMPS.items():
    for ch, name, hx in entries:
        assert ch not in HEX, f"duplicate palette char {ch}"
        CHARS.append(ch)
        HEX[ch] = hx
        NAMES[ch] = name
        RAMP_OF[ch] = ramp_name

INDEX = {ch: i for i, ch in enumerate(CHARS)}


def rgba(ch):
    """Return an (r, g, b, a) tuple for a palette char."""
    hx = HEX[ch]
    if hx is None:
        return (0, 0, 0, 0)
    return (int(hx[1:3], 16), int(hx[3:5], 16), int(hx[5:7], 16), 255)


RGBA_TABLE = [rgba(ch) for ch in CHARS]


def shift(ch, steps):
    """Move a colour up (+) or down (-) its own ramp, clamped at the ends."""
    if ch in (TRANSPARENT, OUTLINE):
        return ch
    ramp = [c for c, _, _ in RAMPS[RAMP_OF[ch]]]
    i = ramp.index(ch) + steps
    i = max(0, min(len(ramp) - 1, i))
    return ramp[i]


def ramp(name):
    return [c for c, _, _ in RAMPS[name]]
