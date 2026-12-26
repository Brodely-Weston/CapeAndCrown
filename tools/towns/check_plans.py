"""Stage 2.31: are the street plans sound?  python tools/towns/check_plans.py
Every port has one; its districts suit its size; nothing stands in anything else, in a street or in the water; one can walk from the market to every door.
--mend takes away towers that stand in a gate, and the granaries and racks no path leads to, and lets a dwelling of a village too cramped for one be its eating house (run it after build_layouts.py)."""
import sys, os, json, glob, math, collections
import numpy as np, cv2
from scipy import ndimage as nd
from shapely.geometry import Polygon, LineString, box
from shapely.strtree import STRtree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import build_layouts as bl
MEND = '--mend' in sys.argv; mends = collections.Counter(); P = {}; F = {}; cut = collections.defaultdict(list); bad = collections.defaultdict(list)
for f in glob.glob(os.path.join(bl.OUT, '*.json')): F[f] = json.load(open(f)); P.update(F[f])
for p in json.load(open(os.path.join(bl.ROOT, 'ports.json'))):
    if p['id'] not in P and p['id'] not in bl.DONE: bad['no plan'].append(p['id'])
for pid, p in P.items():
    by = {b.get('model', b['name']): b for b in bl.CUL[p['culture']]['B'].values()}; g = json.load(open(os.path.join(bl.GROUND, pid + '.json'))); h = np.array(g['h'], float).reshape(g['nu'], g['nt']) / 100; st = g['step']
    hh = lambda t, u: h[min(max(int(round((u - g['u0']) / st)), 0), g['nu'] - 1), min(max(int(round((t - g['t0']) / st)), 0), g['nt'] - 1)]
    R = [Polygon(bl.rect(b[1], b[2], by[b[0]]['w'], by[b[0]]['d'], b[3])) for b in p['buildings']]; T = STRtree(R)
    for i, r in enumerate(R):
        for j in T.query(r):
            if j > i and r.intersection(R[j]).area > 0.35 and not {p['buildings'][i][5], p['buildings'][j][5]} & {'Gate', 'Tower'}: bad['in one another'].append((pid, p['buildings'][i][0], p['buildings'][j][0]))
    S = [LineString(s[3]).buffer(s[2] / 2 - 0.3, cap_style=2) for s in p['streets']] + [box(*q[2:6]) for q in p['squares'] if True]
    for q in S:
        for j in T.query(q):
            if q.intersection(R[j]).area > 1.5 and p['buildings'][j][5] not in ('Gate', 'Tower', 'Ball_Court', 'Kraal') : bad['in a street'].append((pid, p['buildings'][j][0], round(q.intersection(R[j]).area, 1)))
    for b in p['buildings']:
        wet = by[b[0]]['kw'].get('water'); a = hh(b[1], b[2])
        if not wet and a < 0.7: bad['in the water'].append((pid, b[0]))
    # on foot: a metre's grid; houses, walls, fences and canals stop one, bridges and boardwalks do not
    xs = np.array([[b[1], b[2]] for b in p['buildings']] + [v for s in p['streets'] for v in s[3]] + p['outline']); a = xs.min(0) - 8; n = (xs.max(0) - a + 9).astype(int); k = 2; m = np.zeros((n[1] * k, n[0] * k), np.uint8)
    U, V = np.meshgrid(np.arange(n[1] * k) / k + a[1], np.arange(n[0] * k) / k + a[0], indexing='ij'); H = nd.map_coordinates(h, [(U - g['u0']) / st, (V - g['t0']) / st], order=1, mode='nearest'); m[H > 0.5] = 1; X = lambda q: np.round((np.array(q) - a) * k).astype(np.int32)
    if g['quay']: cv2.polylines(m, [X(g['quay'])], False, 1, int(g['quay_w'] * k * 1.6))
    for q in p['canals']: cv2.polylines(m, [X(q[2])], False, 0, int(q[1] * k))
    for s in p['streets']:
        if s[1] in ('bridge', 'boardwalk'): cv2.polylines(m, [X(s[3])], False, 1, int(s[2] * k))
    for r, b in zip(R, p['buildings']):
        if b[5] not in ('Gate', 'Ball_Court', 'Kraal', 'Dance_Ground'): cv2.fillPoly(m, [X(r.exterior.coords[:-1])], 0)
    for q in p['walls'] + p['fences']: cv2.polylines(m, [X(q[1])], False, 0, 1)
    lab, _ = nd.label(m); q = p['squares'][0]; c = lab[X([[(q[2] + q[4]) / 2, (q[3] + q[5]) / 2]])[0][1], X([[(q[2] + q[4]) / 2, (q[3] + q[5]) / 2]])[0][0]]
    for b in p['buildings'][:]:
        f = bl.unit(b[3]); d = by[b[0]]['d'] / 2; e = [X([[b[1] + f[0] * (d + o), b[2] + f[1] * (d + o)]])[0] for o in (0.8, 1.3, 1.8)]
        if b[5] not in ('Tower', 'Gate', 'Kraal') and not any(0 <= y < lab.shape[0] and 0 <= x < lab.shape[1] and lab[y, x] == c for x, y in e): cut[pid].append(b) if MEND and b[5] in ('Granary', 'Rack') else bad['cut off'].append((pid, b[0]))
    W = [(b, r) for b, r in zip(p['buildings'], R) if b[5] in ('Gate', 'Tower')]; gone = []
    for i, (b, r) in enumerate(W):          # a tower that stands in a gate, a gate in a gate
        for c_, q in W[:i]:
            if r.intersection(q).area > 1 and not any(x is b or x is c_ for x in gone): gone.append(b if b[5] == 'Tower' or c_[5] == 'Gate' else c_)
    if MEND: p['buildings'] = [b for b in p['buildings'] if not any(b is x for x in gone)]; mends['towers in gates'] += len(gone)
    elif gone: bad['towers in gates'].append((pid, len(gone)))
    for b in cut[pid]: p['buildings'].remove(b); print('mended', pid, b[0])
    if MEND and not any(b[5] == 'Tavern' for b in p['buildings']):
        t = next((k for k, v in by.items() if v['role'] == 'Tavern'), None)
        for i, b in enumerate(p['buildings']):
            q = t and Polygon(bl.rect(b[1], b[2], by[t]['w'], by[t]['d'], b[3]))
            if t and not b[5] and not any(j != i and q.intersects(R[j]) for j in T.query(q)) and not any(q.intersects(x) for x in S): b[0] = t; b[5] = 'Tavern'; p['sites'].append([t, 'Tavern', b[1], b[2], {180.0: 'n', 0.0: 's', 90.0: 'w', 270.0: 'e'}.get(b[3], b[3])]); print('mended', pid, t); break
    z = collections.Counter(q[0] for q in p['zones']); least = {'village': 2, 'port': 3, 'capital': 3}[p['size']]
    if len(p['zones']) < least or 'residential' not in z or not ('civic' in z): bad['districts'].append((pid, dict(z)))
    roles = {b[5] for b in p['buildings']}
    for need in (('Tavern',), ('Shipyard', 'Arsenal', 'Smith')): 
        if not roles & set(need) and (p['size'] != 'village' or need[0] == 'Tavern'): bad['lacks ' + need[0]].append(pid)
    if p['size'] != 'village' and not roles & {'Council', 'Governor'}: bad['lacks Council'].append(pid)
if MEND:
    for f, d in F.items(): bl.save(f, d)
    print('mended', dict(mends))
print(len(P), 'plans,', sum(len(p['buildings']) for p in P.values()), 'buildings,', sum(len(p['streets']) for p in P.values()), 'streets,', sum(len(p['zones']) for p in P.values()), 'districts')
for k, v in bad.items(): print(k, len(v), v[:10])
sys.exit(bool(bad))
