"""Stage 2.12: the stuff a ship can be built of, as textures laid over the one her model came with (shaders/toon_ship.gdshader).

    /home/claude/bpyenv/bin/python tools/blender/build_materials.py        (any Python that has bpy and numpy)

planks_<wood>_<layout>.png  her sheet of planks (hd_mesh.Trim) painted again in another wood: strip for strip, seam for seam and nail for nail
                            the same as every ship's own, so the UVs and the normal map still fit. Transparent wherever her own sheet is to be
                            kept: paint, tar, iron. Layouts: 0 plain, 1 with a second colour, 2 with a third as well (Trim.__init__).
bottom_<kind>.png           the first two strips of the sheet only: what is under water.
cloth_<kind>.png            how a sailcloth changes the ship's own sails: grey .5 leaves the colour as it is. Tiles.
Prints the layout of every detailed ship, for data/materials.json."""
import os, sys, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hd_mesh as H
from tw_common import *
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'textures', 'shipbuilding')
real = H.save_png

# hull planks, deck, and how strongly the grain shows
WOODS = dict(cedar=((.565, .335, .225), (.61, .455, .345), 1.25), redpine=((.69, .525, .335), (.66, .555, .395), 1.5), elm=((.475, .39, .29), (.52, .445, .345), 1.0),
             teak=((.515, .33, .165), (.575, .425, .245), 1.2), oak=((.40, .295, .195), (.49, .40, .295), 1.35))
KEEP = ('paint', 'paint2', 'red', 'tar', 'bottom', 'iron', 'dark', 'char')

def sheet(pal):
    got = {}
    H.save_png = lambda n, a, **k: got.setdefault(n, a.copy()); nf = H.normal_from_height; H.normal_from_height = lambda h, k: np.zeros((1, 1, 3))
    try: t = H.Trim(pal, 's'); t.paint()
    finally: H.save_png, H.normal_from_height = real, nf
    return t, got['s']

mix = lambda a, b, k: tuple(x * (1 - k) + y * k for x, y in zip(a, b))
for w, (hull, deck, grain) in WOODS.items():
    for lay, extra in enumerate(({}, dict(paint2=(1, 1, 1)), dict(paint2=(1, 1, 1), red=(1, 0, 0)))):
        t, a = sheet(dict(extra, oak=hull, timber=mix(hull, (.16, .10, .06), .45), deck=deck, light=mix(hull, deck, .5), raw=mix(deck, (1, .9, .7), .25), end=mix(hull, (.2, .12, .07), .2)))
        al = np.ones((t.S, t.S, 1))
        for k in KEEP:
            for r in t.rows.get(k, []): al[r * t.RH:(r + 1) * t.RH] = 0; a[r * t.RH:(r + 1) * t.RH] = hull
        for nm in ('oak', 'timber', 'deck', 'light', 'raw'):                 # more or less figure in the grain than the ordinary timber
            for r in t.rows[nm]:
                y = slice(r * t.RH, (r + 1) * t.RH); m = a[y].mean(axis=(0, 1)); a[y] = np.clip(m + (a[y] - m) * grain, 0, 1)
        real('planks_%s_%d' % (w, lay), np.concatenate([a, al], 2), OUT); print('planks', w, lay)

S = 2048; h = 128
for k, base, tones in (('lead', (.36, .38, .405), .14), ('boards', (.44, .33, .22), .22)):
    a = np.ones((h, S, 3)) * np.array(base); c = H.noise2(h, S, 4, 16, 7, 3); f = H.noise2(h, S, 64, 24, 8, 2); a *= (1 + tones * (c - .5) * 2 + .10 * (f - .5))[..., None]; x = np.arange(S)[None, :]; y = (np.arange(h) % 64)[:, None]
    n = 8 if k == 'lead' else 3; d = np.abs(((x / S * n + (np.arange(h)[:, None] // 64) * .5) % 1) - .5) * S / n; e = np.minimum(y, 63 - y)      # sheets lapped and nailed; thin boards
    a *= (1 - .35 * (1 - H.ss(1, 4, S / n / 2 - d)))[..., None] * (1 - .35 * (1 - H.ss(0, 5, e)))[..., None]; nail = ((x % 32 - 16) ** 2 + (e - 7) ** 2) < 5; a *= (1 - .4 * nail)[..., None]; real('bottom_' + k, a, OUT)

N = 512; soft = H.noise2(N, N, 5, 5, 21, 3); wv = H.noise2(N, N, 256, 256, 22, 1); yy, xx = np.mgrid[0:N, 0:N] / N
for k, tint, weave, seams in (('flax', (1.045, 1.05, 1.07), .05, 0), ('cotton', (1.09, 1.13, 1.22), .03, 0), ('double', (.86, .815, .735), .20, 1)):
    a = np.ones((N, N, 3)) * np.array(tint) * (1 + .06 * (soft - .5) + weave * (wv - .5))[..., None]
    if seams:
        for q, m in ((xx, 2), (yy, 2)): a *= (1 - .16 * (1 - H.ss(.004, .010, np.abs((q * m) % 1 - .5) / m)))[..., None]          # quilted through, both ways
    real('cloth_' + k, a * .5, OUT, colorspace='Non-Color')

import build_ship_hd as B
from canoes_table import CANOES
print('LAYOUT', {k: 2 if 'red' in v.get('palette', {}) else 1 if 'paint2' in v.get('palette', {}) else 0 for k, v in B.HD.items()})
