"""Dungeonbound pixel font: an original proportional 5x7 bitmap font.

Each glyph is 7 rows (cap height 7, baseline under the last row) or 9 rows
(two extra descender rows). '#' = ink. Exported as a BMFont (.fnt + .png),
which Godot 4 imports natively as a FontFile.
"""
from PIL import Image

LINE_HEIGHT = 11     # 1px top padding + 7 cap rows + 2 descender rows + 1px gap
BASE = 8             # top of line -> baseline
SIZE = 11            # BMFont "size": request this font size for 1:1 pixels

_G = r"""
A
.###.
#...#
#...#
#####
#...#
#...#
#...#
B
####.
#...#
#...#
####.
#...#
#...#
####.
C
.###.
#...#
#....
#....
#....
#...#
.###.
D
####.
#...#
#...#
#...#
#...#
#...#
####.
E
#####
#....
#....
####.
#....
#....
#####
F
#####
#....
#....
####.
#....
#....
#....
G
.###.
#...#
#....
#.###
#...#
#...#
.####
H
#...#
#...#
#...#
#####
#...#
#...#
#...#
I
###
.#.
.#.
.#.
.#.
.#.
###
J
...#
...#
...#
...#
#..#
#..#
.##.
K
#...#
#..#.
#.#..
##...
#.#..
#..#.
#...#
L
#...
#...
#...
#...
#...
#...
####
M
#...#
##.##
#.#.#
#.#.#
#...#
#...#
#...#
N
#...#
##..#
#.#.#
#..##
#...#
#...#
#...#
O
.###.
#...#
#...#
#...#
#...#
#...#
.###.
P
####.
#...#
#...#
####.
#....
#....
#....
Q
.###.
#...#
#...#
#...#
#.#.#
#..#.
.##.#
R
####.
#...#
#...#
####.
#.#..
#..#.
#...#
S
.###.
#...#
#....
.###.
....#
#...#
.###.
T
#####
..#..
..#..
..#..
..#..
..#..
..#..
U
#...#
#...#
#...#
#...#
#...#
#...#
.###.
V
#...#
#...#
#...#
#...#
.#.#.
.#.#.
..#..
W
#...#
#...#
#...#
#.#.#
#.#.#
##.##
#...#
X
#...#
#...#
.#.#.
..#..
.#.#.
#...#
#...#
Y
#...#
#...#
.#.#.
..#..
..#..
..#..
..#..
Z
#####
....#
...#.
..#..
.#...
#....
#####
a
....
....
.##.
...#
.###
#..#
.###
b
#...
#...
###.
#..#
#..#
#..#
###.
c
....
....
.###
#...
#...
#...
.###
d
...#
...#
.###
#..#
#..#
#..#
.###
e
....
....
.##.
#..#
####
#...
.###
f
..##
.#..
####
.#..
.#..
.#..
.#..
g
....
....
.###
#..#
#..#
#..#
.###
...#
.##.
h
#...
#...
###.
#..#
#..#
#..#
#..#
i
#
.
#
#
#
#
#
j
..#
...
..#
..#
..#
..#
..#
#.#
.#.
k
#...
#...
#..#
#.#.
##..
#.#.
#..#
l
#.
#.
#.
#.
#.
#.
.#
m
.....
.....
##.#.
#.#.#
#.#.#
#.#.#
#...#
n
....
....
###.
#..#
#..#
#..#
#..#
o
....
....
.##.
#..#
#..#
#..#
.##.
p
....
....
###.
#..#
#..#
#..#
###.
#...
#...
q
....
....
.###
#..#
#..#
#..#
.###
...#
...#
r
...
...
#.#
##.
#..
#..
#..
s
....
....
.###
#...
.##.
...#
###.
t
.#..
.#..
####
.#..
.#..
.#..
..##
u
....
....
#..#
#..#
#..#
#..#
.###
v
.....
.....
#...#
#...#
#...#
.#.#.
..#..
w
.....
.....
#...#
#...#
#.#.#
#.#.#
.#.#.
x
.....
.....
#...#
.#.#.
..#..
.#.#.
#...#
y
....
....
#..#
#..#
#..#
#..#
.###
...#
.##.
z
....
....
####
...#
.##.
#...
####
0
.###.
#...#
#..##
#.#.#
##..#
#...#
.###.
1
.#.
##.
.#.
.#.
.#.
.#.
###
2
.###.
#...#
....#
...#.
..#..
.#...
#####
3
.###.
#...#
....#
..##.
....#
#...#
.###.
4
...#.
..##.
.#.#.
#..#.
#####
...#.
...#.
5
#####
#....
####.
....#
....#
#...#
.###.
6
.###.
#....
#....
####.
#...#
#...#
.###.
7
#####
....#
...#.
..#..
..#..
..#..
..#..
8
.###.
#...#
#...#
.###.
#...#
#...#
.###.
9
.###.
#...#
#...#
.####
....#
....#
.###.
!
#
#
#
#
#
.
#
"
#.#
#.#
...
...
...
...
...
#
.#.#.
.#.#.
#####
.#.#.
#####
.#.#.
.#.#.
$
..#..
.####
#.#..
.###.
..#.#
####.
..#..
%
##..#
##.#.
...#.
..#..
.#...
.#.##
#..##
&
.##..
#..#.
#.#..
.#...
#.#.#
#..#.
.##.#
'
#
#
.
.
.
.
.
(
.#
#.
#.
#.
#.
#.
.#
)
#.
.#
.#
.#
.#
.#
#.
*
.....
..#..
#.#.#
.###.
#.#.#
..#..
.....
+
.....
..#..
..#..
#####
..#..
..#..
.....
,
..
..
..
..
..
.#
.#
#.
..
-
....
....
....
####
....
....
....
.
.
.
.
.
.
.
#
/
....#
...#.
...#.
..#..
.#...
.#...
#....
:
.
.
#
.
.
.
#
;
..
..
.#
..
..
.#
.#
#.
..
<
...#
..#.
.#..
#...
.#..
..#.
...#
=
.....
.....
#####
.....
#####
.....
.....
>
#...
.#..
..#.
...#
..#.
.#..
#...
?
.###.
#...#
....#
...#.
..#..
.....
..#..
@
.###.
#...#
#.###
#.#.#
#.###
#....
.###.
[
###
#..
#..
#..
#..
#..
###
\
#....
.#...
.#...
..#..
...#.
...#.
....#
]
###
..#
..#
..#
..#
..#
###
^
..#..
.#.#.
#...#
.....
.....
.....
.....
_
.....
.....
.....
.....
.....
.....
#####
`
#.
.#
..
..
..
..
..
{
..#
.#.
.#.
#..
.#.
.#.
..#
|
#
#
#
#
#
#
#
}
#..
.#.
.#.
..#
.#.
.#.
#..
~
.....
.....
.#..#
#.##.
.....
.....
.....
"""


DESCENDERS = set("gjpqy,;")


def glyphs():
    """Parse by known row counts: 9 rows for descender glyphs, 7 otherwise."""
    lines = _G.strip("\n").split("\n")
    out = {}
    i = 0
    while i < len(lines):
        ch = lines[i]
        assert len(ch) == 1, f"bad glyph header {ch!r} at line {i}"
        n = 9 if ch in DESCENDERS else 7
        rows = lines[i + 1:i + 1 + n]
        assert len(rows) == n and all(set(r) <= {"#", "."} for r in rows), f"glyph {ch!r} malformed"
        assert len({len(r) for r in rows}) == 1, f"glyph {ch!r} rows differ in width"
        out[ch] = rows + ["." * len(rows[0])] * (9 - n)
        i += 1 + n
    return out


CELL_W, CELL_H, COLS = 8, 10, 16


def build(png_path, fnt_path, png_name):
    gl = glyphs()
    chars = [" "] + [chr(c) for c in range(33, 127)]
    missing = [c for c in chars[1:] if c not in gl]
    assert not missing, f"missing glyphs: {missing}"
    rows_n = (len(chars) + COLS - 1) // COLS
    img = Image.new("RGBA", (COLS * CELL_W, rows_n * CELL_H), (0, 0, 0, 0))
    px = img.load()
    entries = []
    for idx, ch in enumerate(chars):
        cx, cy = (idx % COLS) * CELL_W, (idx // COLS) * CELL_H
        if ch == " ":
            entries.append((32, cx, cy, 0, 0, 0, 0, 3))
            continue
        rows = gl[ch]
        w = len(rows[0])
        for y, r in enumerate(rows):
            for x, c in enumerate(r):
                if c == "#":
                    px[cx + x, cy + y] = (255, 255, 255, 255)
        entries.append((ord(ch), cx, cy, w, 9, 0, 1, w + 1))
    img.save(png_path)
    with open(fnt_path, "w") as f:
        f.write(f'info face="Dungeonbound" size={SIZE} bold=0 italic=0 charset="" unicode=1 '
                f'stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0 outline=0\n')
        f.write(f"common lineHeight={LINE_HEIGHT} base={BASE} scaleW={img.width} scaleH={img.height} "
                f"pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4\n")
        f.write(f'page id=0 file="{png_name}"\n')
        f.write(f"chars count={len(entries)}\n")
        for cid, x, y, w, h, xo, yo, adv in entries:
            f.write(f"char id={cid} x={x} y={y} width={w} height={h} xoffset={xo} yoffset={yo} "
                    f"xadvance={adv} page=0 chnl=15\n")
    return gl


def text_width(text, scale=1):
    gl = glyphs()
    w = 0
    for ch in text:
        w += 4 if ch == " " else len(gl[ch][0]) + 1
    return (w - 1) * scale


def render(text, ink="#"):
    """Text as a list of row strings ('#' ink), for building logos from the font."""
    gl = glyphs()
    rows = [""] * 9
    for i, ch in enumerate(text):
        if i:
            rows = [r + "." for r in rows]
        g = ["..."] * 9 if ch == " " else gl[ch]
        rows = [r + g[k] for k, r in enumerate(rows)]
    return rows
