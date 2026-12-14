"""Shared rig for 16x24 humanoid sprites (knight, skeleton).

Each direction is authored once as a 16x24 ASCII base pose WITHOUT outlines.
The rig slices it into head / torso / legs parts and recomposes them with
small pixel offsets to build idle, walk, attack, hurt and death frames.
Outlines are applied last so every frame gets an identical 1px outline.

Frame cell: 32x32. The 16x24 body is placed at (8, 5) so the feet rest on
pixel row 28 -> anchor (16, 28) in cell space.
"""
import math

from canvas import Canvas
from palette import OUTLINE, TRANSPARENT, RAMPS, RAMP_OF, shift

CELL = 32
BODY_X = 8
BODY_Y = 5
ANCHOR = (16, 28)

DIRS = ["down", "up", "left", "right"]
DIR_VEC = {"down": (0, 1), "up": (0, -1), "left": (-1, 0), "right": (1, 0)}
DIR_ANGLE = {"right": 0.0, "down": 90.0, "left": 180.0, "up": 270.0}

HEAD_ROWS = (0, 10)     # inclusive
TORSO_ROWS = (11, 17)
LEG_ROWS = (18, 22)


def crop_rows(c, r0, r1):
    out = Canvas(c.w, c.h)
    for y in range(r0, r1 + 1):
        out.a[y, :] = c.a[y, :]
    return out


def crop_cols(c, x0, x1):
    out = Canvas(c.w, c.h)
    out.a[:, x0:x1 + 1] = c.a[:, x0:x1 + 1]
    return out


class Rig:
    def __init__(self, base_down, base_up, base_side, side_walk_legs):
        self.base = {
            "down": base_down,
            "up": base_up,
            "right": base_side,
            "left": base_side.flipped_h(),
        }
        # four 16x24 canvases holding only leg pixels: stride A, pass, stride B, pass
        self.side_walk_legs = side_walk_legs

    def parts(self, d):
        b = self.base[d]
        head = crop_rows(b, *HEAD_ROWS)
        torso = crop_rows(b, *TORSO_ROWS)
        legs = crop_rows(b, *LEG_ROWS)
        # duplicate the top leg row upward so a bobbing torso never leaves a gap
        legs.a[LEG_ROWS[0] - 1, :] = legs.a[LEG_ROWS[0], :]
        return head, torso, legs

    def compose(self, d, head_dy=0, torso_dy=0, leg_l_dy=0, leg_r_dy=0, dx=0,
                legs_override=None, legs_dy=0):
        head, torso, legs = self.parts(d)
        body = Canvas(16, 24)
        if legs_override is not None:
            body.blit(legs_override, 0, legs_dy)
        elif d in ("down", "up"):
            body.blit(crop_cols(legs, 0, 7), 0, leg_l_dy)
            body.blit(crop_cols(legs, 8, 15), 0, leg_r_dy)
        else:
            body.blit(legs, 0, leg_l_dy)
        body.blit(torso, 0, torso_dy)
        body.blit(head, 0, head_dy)
        cell = Canvas(CELL, CELL)
        cell.blit(body, BODY_X + dx, BODY_Y)
        return cell

    # ---------------------------------------------------------------- frames
    def idle_frames(self, d):
        frames = []
        for i in range(4):
            bob = 1 if i in (2, 3) else 0
            hb = 1 if i == 2 or i == 3 else 0
            frames.append(self.compose(d, head_dy=hb, torso_dy=bob if i == 3 else 0))
        return [f.outlined() for f in frames]

    def walk_frames(self, d):
        frames = []
        if d in ("down", "up"):
            # contact, left-leg lift, contact, right-leg lift
            seq = [(0, 0, 0), (-1, -2, 0), (0, 0, 0), (-1, 0, -2)]
            for bob, ll, lr in seq:
                frames.append(self.compose(d, head_dy=bob, torso_dy=bob, leg_l_dy=ll,
                                           leg_r_dy=lr))
        else:
            flip = d == "left"
            legs_seq = [l.flipped_h() if flip else l for l in self.side_walk_legs]
            for legs, bob in zip(legs_seq, (0, -1, 0, -1)):
                frames.append(self.compose(d, head_dy=bob, torso_dy=bob,
                                           legs_override=legs, legs_dy=0))
        return [f.outlined() for f in frames]

    def attack_frames(self, d, weapon, sweep=(-105, -45, 15, 55)):
        """Four frames: wind-up, swing, strike (lunge), recover."""
        frames = []
        base_angle = DIR_ANGLE[d]
        # left mirrors right, so its sweep runs the other way round
        sgn = -1 if d in ("left", "up") else 1
        for i, off in enumerate(sweep):
            ang = math.radians(base_angle + sgn * off)
            lunge = 1 if i == 2 else 0
            vx, vy = DIR_VEC[d]
            body = self.compose(d, dx=vx * lunge, head_dy=vy * lunge, torso_dy=vy * lunge)
            cell = Canvas(CELL, CELL)
            cx, cy = 16 + vx * lunge, 18 + vy * lunge
            hx = cx + round(math.cos(ang) * 6)
            hy = cy + round(math.sin(ang) * 4)
            sword = weapon(hx, hy, ang)
            behind = math.sin(ang) < -0.35 or (d == "up" and math.sin(ang) < 0.2)
            if behind:
                cell.blit(sword, 0, 0)
                cell.blit(body, 0, 0)
            else:
                cell.blit(body, 0, 0)
                cell.blit(sword, 0, 0)
            frames.append(cell.outlined())
        return frames

    def hurt_frames(self, d):
        vx, vy = DIR_VEC[d]
        flash = self.compose(d).silhouette("9").outlined()
        knocked = self.compose(d, dx=-vx, head_dy=-vy if vy else 0).mapped(_hurt_tint)
        return [flash, knocked.outlined()]

    def death_frames(self):
        d = "down"
        f0 = self.compose(d).silhouette("9").outlined()
        f1 = self.compose(d, head_dy=2, torso_dy=2, leg_l_dy=1, leg_r_dy=1).outlined()
        kneel = self.compose(d, head_dy=4, torso_dy=4, leg_l_dy=2, leg_r_dy=2)
        f2 = kneel.outlined()
        lying = Canvas(16, 24)
        h, t, l = self.parts(d)
        lying.blit(l, 0, 0)
        lying.blit(t, 0, 0)
        lying.blit(h, 0, 0)
        rot = lying.rotated90(-1)  # 24 wide x 16 tall, head to the right
        lie = Canvas(CELL, CELL)
        lie.blit(rot, 4, 28 - 15)
        f3 = lie.outlined()
        f4 = lie.shaded(-1).outlined()
        f5 = lie.shaded(-2).outlined()
        return [f0, f1, f2, f3, f4, f5]


def _hurt_tint(ch):
    if ch == OUTLINE:
        return ch
    ramp = RAMP_OF.get(ch)
    if ramp is None:
        return ch
    lum = [c for c, _, _ in RAMPS[ramp]].index(ch) / max(1, len(RAMPS[ramp]) - 1)
    crim = [c for c, _, _ in RAMPS["crimson"]]
    return crim[min(len(crim) - 1, int(round(lum * (len(crim) - 1))) + 1)]
