"""Stage 1.94: godot/assets/textures/sail_wear.png -- where a sail tears, and in what order (shaders/toon_sail.gdshader, wear_map).
Each point holds how badly torn the sail must be (0..1) before the cloth is gone there; white never goes. For every ship's sails.
    python tools/blender/build_sail_wear.py      (numpy, Pillow)"""
import os, sys
import numpy as np
from PIL import Image
S = 1024; yy, xx = (np.mgrid[0:S, 0:S] + .5) / S; r = np.random.default_rng(1502); out = np.ones((S, S))


def soft(c, seed):
    g = np.random.default_rng(seed).random((c + 1, c + 1)); x = np.arange(S) * c / S; i = x.astype(int); f = x - i; f = f * f * (3 - 2 * f); a = g[i][:, i] * (1 - f) + g[i][:, i + 1] * f; b = g[i + 1][:, i] * (1 - f) + g[i + 1][:, i + 1] * f; return a * (1 - f[:, None]) + b * f[:, None]


rag = .6 * soft(40, 1) + .4 * soft(110, 2) - .5; fray = soft(200, 3) - .5
# ball holes, the first at the first damage; each frays wider as the sail gets worse
for k in range(17):
    x, y, at, size = r.uniform(.08, .92), r.uniform(.08, .92), .04 + .86 * (k / 17) ** 1.1, r.uniform(.010, .021); d = np.hypot(xx - x, (yy - y) * r.uniform(.8, 1.2)) + rag * .016
    out = np.minimum(out, np.where(d < size, at, at + (d - size) * r.uniform(14, 26)))
# rents: down the cloth from a hole or up from the foot, along the seams more or less, gaping in the middle
for k in range(9):
    x, y0, at, ln = r.uniform(.10, .90), r.uniform(.10, .60), .16 + .70 * k / 9, r.uniform(.20, .42)
    if k in (3, 6): y0 = 1.02 - ln
    v = (yy - y0) / ln; bend = r.uniform(-.06, .06); mid = x + bend * v + .012 * np.sin(v * 7 + k) + rag * .022; gap = r.uniform(.016, .036) * np.clip(np.sin(np.pi * np.clip(v, 0, 1)) if k not in (3, 6) else np.clip(v, 0, 1) ** .7, 0, 1) + fray * .004
    d = np.abs(xx - mid) - gap; open_ = np.where((v > 0) & (v < 1), at + np.clip(np.abs(v - .5) * 2 - .3, 0, 1) * .14 + np.clip(d, 0, 1) * 22, 1); out = np.minimum(out, np.where(open_ < at + .4, np.maximum(open_, at), 1))
keep = np.minimum.reduce([xx, 1 - xx, yy]) < .022; out[keep] = 1                                 # (the bolt-ropes and the head hold)
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/textures/sail_wear.png'))
