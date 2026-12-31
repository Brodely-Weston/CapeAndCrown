#!/usr/bin/env python3
"""Stage 2.68: what hair and beards have to keep clear of -> godot/data/people/fit.bin  (read by scripts/people.gd, `fitted`).

For every hat that hair shows under: how far out from the middle of the head its inner side lies, by longitude and latitude (`caps`, 48 x 26, in half millimetres, 0: it is not there). For every garment that
comes up to the neck: how far each point of a small grid about the shoulders is from its cloth, within it less than nothing (`cloth`, in millimetres). The game presses the hair in under the one and lifts it
off the other when somebody first wears the two together. Run after build_people.py when a hat, a garment or a body has changed.      python3 tools/people/build_fit.py
"""
import json, os, sys, warnings, zlib
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_people as B, style, numpy as np
style.install(B); warnings.filterwarnings('ignore')
from build_people import Body, ITEMS, OUT
NLON, NLAT, LAT0, DLAT = 48, 26, -35.0, 5.0
STEP = .025


def grid(b): lo = np.array([-.30, -.30, b.sh - .42 * b.g]); hi = np.array([.30, .27, b.chin + .05]); n = np.ceil((hi - lo) / STEP).astype(int) + 1; return lo, n


def job(a):
    kind, name = a; b = Body(kind, shoulders=.25, chest=.15); it = ITEMS[name]
    fs = [p[2] for p in it['fn'](Body(kind) if it['slot'] == 'head' else b) if p[0] == 's']
    if not fs: return kind, name, None
    f = lambda P: np.min([g(P) for g in fs], axis=0)
    if it['slot'] == 'head':
        lon = np.radians(np.arange(NLON) * 360 / NLON); lat = np.radians(LAT0 + np.arange(NLAT) * DLAT); LA, LO = np.meshgrid(lat, lon, indexing='ij'); D = np.stack([np.cos(LA) * np.cos(LO), np.cos(LA) * np.sin(LO), np.sin(LA)], -1).reshape(-1, 3)
        ts = np.arange(.055, .30, .001) * b.hs; d = np.array([f(b.hc + D * t) for t in ts]); inn = d < 0; first = ts[inn.argmax(0)]; last = ts[len(ts) - 1 - inn[::-1].argmax(0)]
        sk = np.array([b.headneck(b.hc + D * t) for t in ts]) > 0; skull = np.where(sk.any(0), ts[sk.argmax(0)], .1)                     # (a hat may be solid, down to the head: what counts is whether it is there outside of the skull)
        first = np.where(inn.any(0) & (last > skull + .004), np.maximum(first, skull + .003), 0.0)
        c = first.reshape(NLAT, NLON); g = c.copy()                                   # (one step beyond the rim as well, a little wider: no lock comes up through the edge of it)
        for i in range(NLAT):
            for j in range(NLON):
                if c[i, j] == 0: v = [c[p, q % NLON] for p in range(max(i - 1, 0), min(i + 2, NLAT)) for q in (j - 1, j, j + 1) if c[p, q % NLON] > 0]; g[i, j] = min(v) + .010 if v else 0
        return kind, name, np.clip(np.round(g * 2000), 0, 65535).astype('<u2').tobytes()
    lo, n = grid(Body(kind)); X = np.stack(np.meshgrid(*[lo[k] + np.arange(n[k]) * STEP for k in range(3)], indexing='ij'), -1).reshape(-1, 3); d = f(X)
    if (d < .02).sum() < 4: return kind, name, None
    return kind, name, np.clip(np.round(d * 1000), -120, 120).astype('i1').tobytes()


if __name__ == '__main__':
    jobs = [(k, n) for k, w in (('man', 'm'), ('woman', 'w'), ('child', 'c')) for n, i in ITEMS.items() if w in i['who'] and (i['slot'] == 'head' and i['hat'] == 'brim' or i['slot'] in ('shirt', 'body', 'over', 'neck'))]
    h = {}; blob = b''
    for k in ('man', 'woman', 'child'): b = Body(k); lo, n = grid(b); h[k] = dict(hc=[float(x) for x in b.hc], chin=float(b.chin), lo=[float(x) for x in lo], n=[int(x) for x in n], caps={}, cloth={})
    with ProcessPoolExecutor(2) as ex:
        for k, n, r in ex.map(job, jobs):
            if r is None: continue
            z = zlib.compress(r, 9); h[k]['caps' if ITEMS[n]['slot'] == 'head' else 'cloth'][n] = [len(blob), len(z), len(r)]; blob += z
    j = json.dumps(dict(nlon=NLON, nlat=NLAT, lat0=LAT0, dlat=DLAT, step=STEP, kinds=h), separators=(',', ':')).encode()
    open(os.path.join(OUT, 'fit.bin'), 'wb').write(len(j).to_bytes(4, 'little') + j + blob); print('fit.bin %d KB, %d entries' % ((len(j) + len(blob)) // 1024, len(jobs)))
