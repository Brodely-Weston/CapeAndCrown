"""Stage 2.33: builds the small things of every culture.
    python tools/towns/things/atlas.py                    the sheets of pictures
    python tools/towns/things/build_things.py [regions...]
-> godot/assets/towns/things/<region>.glb       what several cultures of a region share
   godot/assets/towns/things/<culture>.glb      what is one culture's own
   godot/data/town_things/<culture>.json        all a culture has: its file, size, what it is for, what stands in one's way"""
import os, sys, json, time, traceback, zlib
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
import shape, sacred, catalog, mend_shapes
from shape import Th
ROOT = os.path.join(HERE, '..', '..', '..', 'godot'); OUT = os.path.join(ROOT, 'assets', 'towns', 'things'); DATA = os.path.join(ROOT, 'data', 'town_things')
INSIDE = 'sit table bed store shelf hearth cook water food light wall rug drink altar worship honour arms music play craft'.split()


def one(fn, name, kind, p):
    t = Th(zlib.crc32(name.encode()) % 9999); getattr(sacred, fn)(t, **p); lo, hi = t.bounds()
    if kind in ('wall', 'hang') and not fn.startswith('sign'):          # its back to the wall, which is y = 0
        d = -hi[1]
        for e in t.t.values(): e[0][:] = [P + (0, d, 0) for P in e[0]]
        t.seats = [[s[0], round(s[1] + d, 2)] + s[2:] for s in t.seats]; t.boxes = [[b[0], round(b[1] + d, 2), b[2], round(b[3] + d, 2), b[4]] for b in t.boxes]
        if 'lie' in t.meta: t.meta['lie'][0:0] = []; t.meta['lie_y'] = round(float(d), 2)
        lo, hi = t.bounds()
    return t, lo, hi


def region(r):
    t0 = time.time(); shape.region(r); mine = {c: {} for c in catalog.REG[r]}; files = {}; bad = []; tris = 0; n = 0; worst = []
    names = {}; how = {}
    for rr, C, name, fn, uses, kind, p in catalog.load():
        if rr != r: continue
        try: t, lo, hi = one(fn, name, kind, p)
        except Exception: bad.append((name, C[0], traceback.format_exc()[-420:].replace('\n', ' | '))); continue
        f = r if len(C) > 1 else C[0]; node = name; k = 2
        while (f, node) in names: node = '%s_%d' % (name, k); k += 1
        names[(f, node)] = 1; how[(f, node)] = kind; g = uses[0].split(':')[0]; g = 'inside' if g in INSIDE else 'outside'; files.setdefault(f, {}).setdefault(g, []).append((node, t)); tr = t.tris(); tris += tr; n += 1; worst.append((tr, f, node))
        flat = kind in ('rug', 'hang', 'lamp') or t.meta.pop('soft', False) or hi[2] < .22; m = {'file': f, 'node': node, 'kind': kind, 'for': uses, 'w': round(float(hi[0] - lo[0]), 2), 'd': round(float(hi[1] - lo[1]), 2), 'h': round(float(hi[2]), 2), 'min': [round(float(v), 2) for v in lo], 'solid': not flat, 'tris': tr}
        if not flat: m['boxes'] = t.boxes or [[round(float(v), 2) for v in (lo[0], lo[1], hi[0], hi[1], min(hi[2], 2.4))]]
        if t.seats and (uses[0] in ('bench', 'honour', 'worship', 'table', 'drink', 'cook') or 'sit' in uses) or t.seats and any(u.startswith('craft') for u in uses): m['seats'] = t.seats
        for q in ('lie', 'lie_y', 'trader'):
            if q in t.meta: m[q] = t.meta[q]
        for c in C:
            key = name; k = 2
            while key in mine[c]: key = '%s_%d' % (name, k); k += 1
            mine[c][key] = m
    os.makedirs(OUT, exist_ok=True); os.makedirs(DATA, exist_ok=True); size = 0
    for f, gs in files.items(): path = os.path.join(OUT, f + '.glb') if f != r else os.path.join(OUT, r + '.glb'); shape.write(path, {g: gs[g] for g in ('inside', 'outside') if g in gs}, r); mend_shapes.mend(path, kind=lambda n: how.get((f, n), 'free')); size += os.path.getsize(path)          # (Stage 2.46: nothing in the air, nothing in one plane with another)
    size_of = {}                                              # (as they are now that they have been put right)
    for f in files:
        for node, S in mend_shapes.K.glb(os.path.join(OUT, f + '.glb')): P = np.concatenate([q for _, q in S]).reshape(-1, 3); size_of[(f, node)] = (P.min(0), P.max(0))
    for t in {id(t): t for m in mine.values() for t in m.values()}.values():
        lo, hi = size_of[(t['file'], t['node'])]; t['w'], t['d'], t['h'] = (round(float(v), 2) for v in (hi[0] - lo[0], hi[2] - lo[2], hi[1])); t['min'] = [round(float(v), 2) for v in (lo[0], -hi[2], lo[1])]
    for c, m in mine.items():
        D = {'culture': c, 'region': r, 'files': {f: 'res://assets/towns/things/%s.glb' % f for f in sorted({x['file'] for x in m.values()})}, 'things': m}
        with open(os.path.join(DATA, c + '.json'), 'w') as o: o.write(json.dumps(D, ensure_ascii=False, separators=(',', ':')).replace('},"', '},\n"') + '\n')
    return r, n, tris, size, {c: len(m) for c, m in mine.items()}, bad, sorted(worst)[-4:], time.time() - t0


if __name__ == '__main__':
    from multiprocessing import Pool
    T = [0, 0, 0]
    with Pool(2) as p:
        for r, n, tr, s, c, bad, worst, dt in p.imap_unordered(region, sys.argv[1:] or list(catalog.REG)):
            print('%-8s %4d things, %d triangles each, %d kB, %.0f s; %s; heaviest %s' % (r, n, tr // max(1, n), s // 1024, dt, c, worst), flush=True); T = [T[0] + n, T[1] + tr, T[2] + s]; [print('   FAILED', *b) for b in bad]
    print('all: %d things, %d triangles, %.1f MB' % (T[0], T[1], T[2] / 1e6))
