#!/usr/bin/env python3
"""Grayscale value audit (handbook ch. 25: "A practical visual hierarchy audit").

For each room screenshot taken with tests/shots/value_audit.gd this script:
  1. converts the frame to CIE L* (perceptual lightness, 0 = black, 100 = white);
  2. for every gameplay actor (pixel mask exported by the engine) compares the
     actor's lightness with the ground right around its silhouette (a 3 px ring);
  3. repeats the comparison on a blurred copy (the "squint test");
  4. writes a grayscale image and a blurred image next to the output table.

Thresholds were fixed before measuring and are deliberately simple:
  * separated: at least 30 % of the actor's pixels differ from the mean
    lightness of the surrounding ground by 20 L* or more;
  * squint: after a Gaussian blur (sigma 2 px at native 640x360), the blob
    still differs from its ring by at least 5 L*.
These are diagnostics, not laws (handbook "How to interpret the evidence").

Usage: python3 tools/value_audit.py <shot.png> <audit.json> <out_prefix>
Prints a Markdown table row per actor and writes <out_prefix>_gray.png and
<out_prefix>_squint.png.
"""
import json
import sys

import numpy as np
from PIL import Image, ImageFilter

DISTINCT_L = 20.0
DISTINCT_SHARE = 0.30
SQUINT_L = 5.0
RING = 3


def lightness(rgb: np.ndarray) -> np.ndarray:
    """sRGB (0..255) -> CIE L* (0..100)."""
    c = rgb.astype(np.float64) / 255.0
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    y = lin[..., 0] * 0.2126 + lin[..., 1] * 0.7152 + lin[..., 2] * 0.0722
    return np.where(y > 216 / 24389, 116 * np.cbrt(y) - 16, y * 24389 / 27)


def dilate(mask: np.ndarray, r: int) -> np.ndarray:
    out = mask.copy()
    h, w = mask.shape
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy > r * r:
                continue
            ys = slice(max(dy, 0), h + min(dy, 0))
            yd = slice(max(-dy, 0), h + min(-dy, 0))
            xs = slice(max(dx, 0), w + min(dx, 0))
            xd = slice(max(-dx, 0), w + min(-dx, 0))
            out[yd, xd] |= mask[ys, xs]
    return out


def audit(shot: str, data: dict, prefix: str):
    img = Image.open(shot).convert("RGB")
    rgb = np.asarray(img)
    L = lightness(rgb)
    gray = Image.fromarray(np.clip(L * 2.55, 0, 255).astype(np.uint8))
    gray.save(prefix + "_gray.png")
    squint = gray.filter(ImageFilter.GaussianBlur(2))
    squint.save(prefix + "_squint.png")
    Ls = np.asarray(squint).astype(np.float64) / 2.55

    h, w = L.shape
    masks = []
    for a in data["actors"]:
        m = np.zeros((h, w), bool)
        for x, y in a["points"]:
            m[y, x] = True
        masks.append(m)
    every = np.zeros((h, w), bool)
    for m in masks:
        every |= m

    rows = []
    for a, m in zip(data["actors"], masks):
        ring = dilate(m, RING) & ~every
        if ring.sum() < 8:
            continue
        actor_l = L[m]
        ground_l = L[ring].mean()
        distinct = float((np.abs(actor_l - ground_l) >= DISTINCT_L).mean())
        squint_d = abs(Ls[m].mean() - Ls[ring].mean())
        ok = distinct >= DISTINCT_SHARE and squint_d >= SQUINT_L
        rows.append({
            "name": a["name"], "kind": a["kind"], "class": a["class"],
            "actor": float(actor_l.mean()), "actor_max": float(np.percentile(actor_l, 90)),
            "ground": float(ground_l), "distinct": distinct, "squint": float(squint_d),
            "ok": bool(ok),
        })
    return rows


def main():
    shot, js, prefix = sys.argv[1:4]
    with open(js) as f:
        data = json.load(f)
    rows = audit(shot, data, prefix)
    print(json.dumps({"room": data["room"], "rows": rows}))


if __name__ == "__main__":
    main()
