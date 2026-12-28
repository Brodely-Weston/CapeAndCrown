"""Stage 2.48: can one get in? For every building of a culture: how high it is over one's head, everywhere about its doors, under its eaves and within, and what stands in the way of the door.
    python3 headroom.py [cultures...] [--write]        (--write: into data/town_kits/<culture>.json, as "head"; build_kits.py does it by itself)
"head": {"x", "y": its corner, "c": how wide a cell is, "rows": a string for each row from front to back, a letter a cell: 0-9 a-j: how high it is there in tenths of a metre; ".": higher than a man}"""
import os, sys, json, numpy as np
import check_kits as Q
from check_kits import L, F, I, B8, p
CELL = .3; HIGH = 1.95; LETTERS = '0123456789abcdefghij'


def rays(T, O, D):
    O = np.ascontiguousarray(O, np.float32); D = np.ascontiguousarray(np.broadcast_to(np.array(D, np.float32), O.shape)); m = len(O); h = np.zeros(m, np.int32); d = np.zeros(m, np.float32); b = np.zeros(m, np.uint8); L.rays(p(T, F), len(T), p(O, F), p(D, F), m, p(h, I), p(d, F), p(b, B8)); return h, np.where(h < 0, 99., d)


def floor_and_roof(T, x, y, lv, inside):
    """Over the points (x, y): where one's feet are, and how high it is from there."""
    x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float)); s = x.shape; x, y = x.ravel(), y.ravel(); O = np.stack([x, np.full(len(x), lv + .55), -y], 1); h, d = rays(T, O, (0, -1, 0)); f = lv + .55 - d; f = np.where(h < 0, 0., np.maximum(f, 0.))
    O[:, 1] = f + .25; h, d = rays(T, O, (0, 1, 0)); return f.reshape(s), np.where(h < 0, 99., d + .25).reshape(s)


def within(m, T, pa):
    """How much of what one sees standing in the room is not there: the back of a face, or nothing at all (0 .. 1). The door does not count."""
    i = m.get('inner'); lv = m.get('sill', (m.get('levels') or [0])[0])
    if not i or i[2] - i[0] < .6: return 0.
    S = T[pa != 'Door']; x, y = (i[0] + i[2]) / 2 + .03, (i[1] + i[3]) / 2 + .03; a = np.linspace(0, 2 * np.pi, 48, endpoint=False) + .02; O = []; D = []
    for e in (-.1, .1): O += [(x, lv + .9, -y)] * 48; D += [(np.cos(t) * np.cos(e), np.sin(e), np.sin(t) * np.cos(e)) for t in a]
    O = np.ascontiguousarray(O, np.float32); D = np.ascontiguousarray(D, np.float32); n = len(O); h = np.zeros(n, np.int32); d = np.zeros(n, np.float32); b = np.zeros(n, np.uint8); L.rays(p(S, F), len(S), p(O, F), p(D, F), n, p(h, I), p(d, F), p(b, B8)); 
    h2 = np.zeros(n, np.int32); d2 = np.zeros(n, np.float32); b2 = np.zeros(n, np.uint8); L.rays(p(S, F), len(S), p(np.ascontiguousarray(O + D * (d[:, None] - .012)), F), p(D, F), n, p(h2, I), p(d2, F), p(b2, B8))
    R = np.ascontiguousarray(S[:, ::-1]); h3 = np.zeros(n, np.int32); d3 = np.zeros(n, np.float32); b3 = np.zeros(n, np.uint8); N = np.cross(S[:, 1] - S[:, 0], S[:, 2] - S[:, 0]); front = np.zeros(n, bool)
    for i in range(n):
        if h[i] < 0: continue
        q = O[i] + D[i] * d[i]; v0 = S[:, 1] - S[:, 0]; v1 = S[:, 2] - S[:, 0]; near = np.abs(((q - S[:, 0]) * N).sum(1)) < .012 * np.maximum(np.linalg.norm(N, axis=1), 1e-9); near &= (N @ D[i]) < 0; near &= ((q >= S.min(1) - .02) & (q <= S.max(1) + .02)).all(1); front[i] = near.any()
    return float(1 - front.mean())


THINGS = {'rack', 'crane', 'fountain', 'pillar_tomb', 'stupa', 'torii', 'paifang', 'bentar', 'totem', 'ballcourt', 'mound', 'dancering', 'rewe', 'kraal', 'drums', 'trilithon', 'ancestors', 'dragonkiln', 'pyramid', 'vats', 'watch', 'gate', 'pale_gate', 'shikhara', 'mast', 'marae', 'tohua', 'windbreak', 'stepwell', 'lumbung', 'yamhouse', 'dubu', 'nahs_'}      # (nothing to go into)
STORES = {'Gola', 'Granary', 'Maize_Crib', 'Rua_Kumara', 'Takakura', 'Cuexcomatl', 'Barbacoa_Crib', 'Hale_Papaa', 'Pataka', 'Skull_Shrine', 'Inaw_Chipa', 'Zedi', 'Great_Zedi', 'Molen'}
LEAST = 1.18                                                    # as low as a man can walk (CharacterRig.LOW), and a little


def way_in(m, T, pa, names, ma, reach=2.6):
    """-> (the least height on the way in at the main door, how far behind the front, what stands in it at the shin, the hip and the chest)"""
    dr = m['door']; fr = m['front']; lv = m.get('sill', (m.get('levels') or [0])[0]); keep = pa != 'Door'; S = T[keep]; mk = ma[keep]; pk = pa[keep]; w = min(.2, max(.12, dr[1] / 2 - .1)); best = None; inn = .5 if m.get('open') else 1.0
    for c in ([0.] if dr[1] < 2.2 else np.linspace(-dr[1] / 2 + .5, dr[1] / 2 - .5, 7)):
        x = dr[0] + c; low = (99., 0.); bad = {}; prev = None
        for side in (-1, 1):
            z = lv
            for i in range(int((reach if side < 0 else inn) / .08) + 1):
                y = fr + side * i * .08; h, d = rays(S, [(x + .011, z + .42, -y)], (0, -1, 0)); was = z; z = max(0., z + .42 - float(d[0])) if h[0] >= 0 else 0.
                h, d = rays(S, [(x + q, z + .22, -y) for q in (-w, .011, w)], (0, 1, 0)); r = float(d.min()) + .22
                if r < low[0]: low = (r, y - fr)
                if i:                                           # (and from the last place to this one, at the shin, the hip and the chest)
                    for hh in (.42, .7, .95):
                        zz = max(z, was) + hh; O = [(x + q, zz, -(y - side * .08)) for q in (-w, 0, w)]; h, d = rays(S, O, (0, 0, -side)); j = int(np.argmin(d))
                        if d[j] <= .081 and hh not in bad: bad[hh] = (hh, round(y - fr, 2), '%s/%s' % (pk[h[j]], names[mk[h[j]]]))
        st = [bad[k] for k in sorted(bad)]; q = (-len(st), low[0], round(low[1], 2), st)
        if best is None or q[:2] > best[:2]: best = q
    return round(best[1], 2), best[2], best[3]


def enterable(m, kind, spec=None):
    kw = (spec or {}).get('kw', {}); role = (spec or {}).get('role', '')
    if role == 'Granary' or kw.get('vase') or kind == 'platform' and kw.get('style') != 'tupa' or 'hives' in kw.get('x', ()) or (spec or {}).get('name', '').split('_', 1)[-1] in STORES: return False      # (filled from above, by an arm through the hatch)
    return kind not in THINGS and not m.get('solid') and not m.get('through') and bool(m.get('door')) and 'front' in m


if __name__ == '__main__':
    sys.path.insert(0, os.path.join(Q.HERE, '..')); import cultures; CU = cultures.load()
    keys = [a for a in sys.argv[1:] if a[:2] != '--'] or sorted(f[:-5] for f in os.listdir(os.path.join(Q.G, 'data', 'town_kits')))
    n = 0; bad = 0; low = 0
    for k in keys:
        for b, (m, names, T, ma, pa) in Q.whole(k).items():
            sp = CU[k]['B'][b]
            if not enterable(m, sp['kind'], sp): continue
            sees = within(m, T, np.array([str(q) for q in pa])) if not m.get('open') else 0; r, at, st = way_in(m, T, np.array([str(q) for q in pa]), names, ma, 1.1 if 'porch' in sp['kw'].get('x', ()) else 2.6); n += 1; low += r < 1.8
            if sees > .12: print('%-28s %-9s    from within: %.0f %% is not there' % (b, sp['kind'], sees * 100))
            if r < LEAST or st: bad += 1; print('%-28s %-9s %-9s door %.2f x %.2f floor %.2f  least %.2f at %+.2f  %s' % (b, sp['kind'], sp['kw'].get('style', ''), m['door'][1], m['door'][2], m['levels'][0] if m.get('levels') else 0, r, at, ' '.join('%s@%+.2f %s' % (z, d, w) for z, d, w in st)))
    print('%d buildings to go into: %d where one must stoop, %d where one cannot get in' % (n, low, bad))
