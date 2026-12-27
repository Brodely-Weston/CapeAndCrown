"""Stage 2.36: what of a thing is really in one's way: its outline as seen from above, between the ankle and the chest, to a couple of centimetres, in place of
a box round it. From what dump_solids.gd wrote; -> godot/data/town_solids.json: {name: [[height, [x, z, x, z, ...]], ...]} (scripts/town_solids.gd).

    godot --headless --path godot -s ../tools/towns/dump_solids.gd -- iberia ;  python3 tools/towns/build_solids.py
"""
import json, os
import numpy as np
from shapely.geometry import Polygon, box, LineString, MultiPolygon
from shapely.ops import unary_union
from shapely.validation import make_valid
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', '..', 'godot', 'data', 'town_solids.json')
info = json.load(open('/tmp/solids.json')); raw = open('/tmp/solids.bin', 'rb').read()


def cut(P, y, up):
    out = []
    for i in range(len(P)):
        a, b = P[i], P[(i + 1) % len(P)]; ia, ib = (a[1] >= y) == up, (b[1] >= y) == up
        if ia: out.append(a)
        if ia != ib and a[1] != b[1]: t = (y - a[1]) / (b[1] - a[1]); out.append(a + t * (b - a))
    return out


def outline(T, lo, hi):
    S = []
    for P in T:
        if P[:, 1].max() < lo or P[:, 1].min() > hi: continue
        q = cut(list(P), lo, True); q = cut(q, hi, False) if q else q
        if len(q) < 2: continue
        p = [(a[0], a[2]) for a in q]; g = Polygon(p) if len(p) > 2 else None
        S.append(g.buffer(0.008, 1) if g is not None and g.is_valid and g.area > 1e-6 else LineString(p).buffer(0.008, 1))
    return unary_union(S) if S else Polygon()


R = {}; was = now = 0.0
for n, d in info.items():
    T = np.frombuffer(raw, np.float32, d['n'] * 3, d['at']).reshape(-1, 3, 3).astype(float); out = []; have = Polygon()
    for b in sorted(d['boxes'], key=lambda b: -b[4]):
        x0, z0, x1, z1, h = b; hi = min(max(h, .3), 1.6); lo = min(0.12, hi * .3); g = outline(T, lo, hi)
        g = g.intersection(box(x0 - .10, z0 - .10, x1 + .10, z1 + .10))
        g = g.buffer(.15, 2).buffer(-.15, 2)                                          # (slits and notches one would only catch in are no way through)
        g = unary_union([Polygon(p.exterior) for p in (g.geoms if hasattr(g, 'geoms') else [g]) if p.geom_type == 'Polygon' and p.area > .004]) if not g.is_empty else g
        g = g.difference(have) if not have.is_empty else g; g = g.simplify(.025)
        if g.is_empty: 
            if have.is_empty: g = box(x0, z0, x1, z1)
            else: continue
        have = have.union(g); was += (x1 - x0) * (z1 - z0)
        for p in (g.geoms if hasattr(g, 'geoms') else [g]):
            if p.geom_type != 'Polygon' or p.area < .004: continue
            now += p.area; out.append([round(h, 2), [round(c, 3) for q in list(p.exterior.coords)[:-1] for c in q]])
    R[n] = out
with open(OUT, 'w') as o: o.write('{\n' + ',\n'.join('%s:%s' % (json.dumps(k), json.dumps(R[k], separators=(',', ':'))) for k in sorted(R)) + '\n}\n')
pts = [len(p[1]) // 2 for v in R.values() for p in v]
print('%d things, %d outlines of %.1f points (at most %d); %.0f m2 of boxes are %.0f m2 now; %d KB' % (len(R), len(pts), sum(pts) / len(pts), max(pts), was, now, os.path.getsize(OUT) // 1024))
for k in ('kit_iberia:barrels_group', 'kit_iberia:barrels_pyramid', 'kit_iberia:crates_group', 'kit_iberia:stall_fruit'): print(k, R.get(k))
