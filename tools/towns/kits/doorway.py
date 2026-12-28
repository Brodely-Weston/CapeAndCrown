"""Stage 2.48: a door one can go through. Many houses are one skin of thatch, hide or stone, on which a door had only been drawn: open_way() cuts it through, whatever is in the way (skins, hoops, dark panels), lines the hole
and hangs the leaf that was painted there where doors hang. room() says how high it is over one's head on the way in; build_kits.py builds a house whose eaves or lintel are too low again, a little higher, till one can get in stooping."""
import numpy as np
from mesh import Mesh
from materials import MATS

LEAST = 1.24                                                    # what is aimed at; a man bent as low as he can walk is 1.15 m (CharacterRig.LOW)
CUT = {'round', 'barrel', 'cone', 'ruka', 'aframe', 'tent', 'mamateek', 'boathouse', 'temazcal', 'plank', 'tower', 'mill', 'church', 'pagoda', 'kalan', 'candi', 'mosque', 'latte', 'platform'}
DEEP = {'church': 9.0, 'plank': 2.0, 'mosque': 2.2, 'kalan': 2.4, 'candi': 2.4, 'mamateek': 1.9, 'temazcal': 2.4, 'aframe': 2.0, 'boathouse': 1.7, 'ruka': 1.7, 'round': 1.5, 'tent': 1.2, 'platform': 2.6}
LINING = {'tower': None, 'mill': None, 'church': None, 'pagoda': None, 'kalan': None, 'candi': None, 'mosque': None, 'temazcal': None, 'platform': None}      # (else wood)
SOFT = {'Dark'}                                                  # what stood for an opening


def soup(b, door=False):
    """[(mesh, material, its triangles n x 3 x 3)] of all of it but its door."""
    return [(m, k, np.concatenate(e[0]).reshape(-1, 3, 3)) for m in b.L + [b.roof] + ([b.door] if door else []) for k, e in m.t.items()]


def hits(T, o, d, far):
    """How far along d from o each triangle is met (those that are)."""
    a = T[:, 0]; e, f = T[:, 1] - a, T[:, 2] - a; h = np.cross(d, f); q = (e * h).sum(1); ok = np.abs(q) > 1e-10; q = np.where(ok, q, 1); s = o - a; u = (s * h).sum(1) / q; r = np.cross(s, e); v = (r * d).sum(1) / q; t = (f * r).sum(1) / q
    return t[ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 0) & (t < far)]


def clip(m, k, box):
    """What of a mesh's material is within the box is taken out of it: returned as (positions, normals, uvs)."""
    e = m.t[k]; P, N, U = (np.concatenate(x) for x in e); T = P.reshape(-1, 3, 3); lo, hi = T.min(1), T.max(1); near = ((hi > box[0] + 1e-5) & (lo < box[1] - 1e-5)).all(1)
    if not near.any(): return None
    V = np.concatenate([P, N, U], 1).reshape(len(T), 3, -1); out = [V[~near]]; inn = []; new = []
    for tri in V[near]:
        poly = tri
        for ax in range(3):
            for side in (0, 1):
                if len(poly) < 3: break
                s = (poly[:, ax] - box[side][ax]) * (1 if side == 0 else -1); keep = []; cast = []                      # (s > 0: on the box's side)
                for i in range(len(poly)):
                    j = (i + 1) % len(poly); a, c = s[i], s[j]
                    (keep if a >= 0 else cast).append(poly[i]);
                    if a == 0: cast.append(poly[i])
                    if a * c < 0: x = poly[i] + (poly[j] - poly[i]) * (a / (a - c)); keep.append(x); cast.append(x)
                if len(cast) >= 3: new += [np.stack([cast[0], cast[i], cast[i + 1]]) for i in range(1, len(cast) - 1)]
                poly = np.array(keep) if len(keep) >= 3 else np.zeros((0, V.shape[2]))
        if len(poly) >= 3: inn += [np.stack([poly[0], poly[i], poly[i + 1]]) for i in range(1, len(poly) - 1)]
    big = lambda t: np.linalg.norm(np.cross(t[1, :3] - t[0, :3], t[2, :3] - t[0, :3])) > 2e-6
    new = [t for t in new if big(t)]; W = np.concatenate(out + ([np.stack(new)] if new else [])).reshape(-1, V.shape[2])
    if len(W): m.t[k] = ([W[:, :3]], [W[:, 3:6]], [W[:, 6:]])
    else: del m.t[k]
    inn = [t for t in inn if big(t)]
    return np.concatenate(inn) if inn else None


def open_way(b, kind):
    portal = kind == 'house' and b.k.get('arch') == 'portal'
    if kind not in CUT and not portal or not b.meta.get('door') or b.meta.get('solid') or b.meta.get('through'): return
    if kind == 'platform' and b.k.get('style') != 'tupa' or kind == 'plank' and not b.k.get('pole'): return
    x, w, h = b.meta['door']; fr = b.meta['front']; lv = b.meta.get('sill', (b.meta.get('levels') or [0])[0])
    if kind in ('round', 'cone') and (b.k.get('vase') or b.k.get('wall') == 'none'): return
    if kind == 'tent' and w > 3: return
    if kind == 'plank': w = .84; h = 1.4
    if portal: w = 1.6; h = 2.6
    if h < 1.34: h = 1.34
    if w < .8: w = .8
    S = [s for s in soup(b) if s[1] not in ('Earth', 'Pebbles', 'Ash')]; A = np.concatenate([s[2] for s in S]); far = 2.0 if portal else DEEP.get(kind, 1.4); d = np.array([0, 1., 0]); ts = []
    start = fr - 1.7
    for z in (.3, .7, 1.05, h - .12):
        for q in (-.42, 0, .42): ts += list(hits(A, np.array([x + q * w, start, lv + z]), d, 1.7 + far))
    if not ts: return
    a, c = start + min(ts), start + max(ts)
    if c - a > far: near = [t for t in ts if t - min(ts) <= far]; c = start + max(near)
    a -= .04; c += .04
    if kind == 'boathouse': c = max(c, fr + 1.02)
    if kind == 'platform': c += .3                              # (as far as the round room's wall at the door's sides)
    B = (np.array([x - w / 2, a - .3, lv + .015]), np.array([x + w / 2, c, lv + h])); leaf = []
    for m, k, _ in S:
        got = clip(m, k, B)
        if got is not None and k == 'Door': leaf.append(got)
    low = min(lv, .02) if kind not in ('kalan', 'candi', 'pagoda', 'round', 'ruka') else lv; mt = None if portal or kind in LINING else 'Wood'; mt = mt or b.k.get('wall') or {'temazcal': 'MudBrick', 'mill': 'Limewash', 'kalan': 'Brick', 'candi': 'Brick'}.get(kind, 'Slab')
    if mt not in MATS: mt = 'Wood'
    if kind == 'plank': mt = 'WoodGrey'
    t = .09; m = b.lv(0); L = c - a; y = (a + c) / 2
    for s in (-1, 1): m.box((x + s * (w / 2 + t / 2), y, lv + h / 2), (t, L, h), mt, None, 'z')
    m.box((x, y, lv + h + t / 2), (w + 2 * t, L, t), mt); m.box((x, y, lv - .03), (w + 2 * t, L, .09), 'Earth' if lv < .1 else mt, None, 'z')
    if leaf:                                                    # (the leaf hangs in the hole now, where doors are)
        V = np.concatenate(leaf); d_ = b.door.t.setdefault('Door', ([], [], []))
        for i, (p, q) in enumerate(((0, 3), (3, 6), (6, None))): d_[i].append(V[:, p:q].copy())
    dr = b.meta['door']; b.meta['door'] = [dr[0], round(w, 3), round(h, 3)]
    for e in b.meta['doors']:
        if abs(e['x'] + e['w'] / 2 - x) < .3: e.update(x=round(x - w / 2, 3), w=round(w, 3), h=round(h, 3))


def room(b):
    """The least height over one's head on the way in."""
    A = np.concatenate([s[2] for s in soup(b)]); x, w, h = b.meta['door']; fr = b.meta['front']; lv = b.meta.get('sill', (b.meta.get('levels') or [0])[0]); best = 99.
    if w > 2.2: x = x - w / 2 + .6
    up = np.array([0, 0, 1.])
    for side in (-1, 1):                                        # (from the sill outward, and inward: a step at a time)
        z = lv
        for i in range((14 if 'porch' in b.k.get('x', ()) else 32) if side < 0 else 12):
            y = fr + side * i * .08 + (0 if side > 0 else 0)
            t = hits(A, np.array([x + .011, y, z + .42]), -up, 9); z = z + .42 - t.min() if len(t) else 0.; z = max(z, 0.)
            for q in (-.2, .011, .2):
                t = hits(A, np.array([x + q, y, z + .22]), up, 9)
                if len(t): best = min(best, t.min() + .22)
    return best


CELL = .3; HIGH = 1.95; LETTERS = '0123456789abcdefghijk'

def headmap(b):
    """How high it is over one's head, wherever one can stand in and about a low house (its ground floor): {"x", "y": the corner, "c": a cell's width, "rows": from front to back a string each, a letter a cell:
    0-9 a-j tenths of a metre, '.' more than a man is tall}. None for a house in which nobody need stoop."""
    A = np.concatenate([s[2] for s in soup(b)]).astype(np.float32); lv = b.meta.get('sill', (b.meta.get('levels') or [0])[0]); lo = A.reshape(-1, 3).min(0)[:2] - .1; hi = A.reshape(-1, 3).max(0)[:2] + .1; A = A[A[:, :, 2].min(1) < lv + 2.3]
    nx, ny = (np.ceil((hi - lo) / CELL)).astype(int); X = lo[0] + (np.arange(nx) + .5) * CELL; Y = lo[1] + (np.arange(ny) + .5) * CELL; rows = []; low = 0; a, e, f = A[:, 0], A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]; q = e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]; ok = np.abs(q) > 1e-7; a, e, f, q = a[ok], e[ok], f[ok], q[ok]; y0 = A[ok][:, :, 1].min(1); y1 = A[ok][:, :, 1].max(1)
    dx_, dw_ = b.meta['door'][:2]; fr = b.meta['front'] - b.meta.get('porch', 0)
    def rise(x, y): return lv * min(1., max(0., (y - fr + 1.0) / .84)) if .1 < lv < .7 and abs(x - dx_) < min(dw_, 1.6) / 2 + .3 and y < fr + .1 else 0.          # (the slope one goes up to the doorstep on)
    def row(y, off):
        n = (y0 <= y) & (y1 >= y); aa, ee, ff, qq = a[n], e[n], f[n], q[n]; out = []
        dx = X[:, None] + off - aa[None, :, 0]; dy = y - aa[None, :, 1]; u = (dx * ff[:, 1] - dy * ff[:, 0]) / qq; v = (ee[:, 0] * dy - ee[:, 1] * dx) / qq; hit = (u >= 0) & (v >= 0) & (u + v <= 1); z = aa[:, 2] + u * ee[:, 2] + v * ff[:, 2]
        for i in range(nx):
            zz = np.sort(z[i][hit[i]]); zz = zz[zz > .02]; best = 99.
            for fl in [c for c in zz[::-1] if c <= lv + .12] + [rise(X[i] + off, y)]:              # (the highest floor on which there is room)
                over = zz[zz > fl + .1]; c = over[0] - fl if len(over) else 99.
                if c >= 1.0: best = c; break
            out.append(best)
        return out
    for y in Y:                                                 # (four points to a cell, and the lowest of them)
        c4 = np.min([row(y + q * CELL * .33, p * CELL * .33) for q in (-1, 1) for p in (-1, 1)], 0); low += int((c4 < HIGH).sum()); rows.append(''.join('.' if c >= HIGH else LETTERS[int(c * 10)] for c in c4))
    return {'x': round(float(lo[0]), 2), 'y': round(float(lo[1]), 2), 'c': CELL, 'rows': rows} if low else None
