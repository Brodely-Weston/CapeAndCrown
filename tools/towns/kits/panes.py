"""Stage 2.76: no glass on a blind wall. A pane that was only laid on a wall (a mosque's rows of lights, some in the churches' chancels) gets the wall cut open behind it, or before it, and the hole
lined with what the wall is of (open_()); one that lies in the very plane of something else, where the two would fight for every pixel, is set a finger's breadth off (apart()). build_kits.py."""
import numpy as np
from doorway import soup, clip, hits

GLASS = ('Glaze', 'Window'); FRAME = ('Wood', 'WoodDark', 'WoodPale', 'WoodRed', 'Iron', 'Trim', 'TrimWhite', 'BrickDark', 'White', 'Lead')


def pieces(T):
    """The separate pieces of some triangles."""
    key = {}; root = list(range(len(T)))
    def f(i):
        while root[i] != i: root[i] = root[root[i]]; i = root[i]
        return i
    for i, t in enumerate(T):
        for p in np.round(t * 1000).astype(int):
            k = tuple(p)
            if k in key: root[f(i)] = f(key[k])
            else: key[k] = i
    g = {}
    for i in range(len(T)): g.setdefault(f(i), []).append(i)
    return list(g.values())


def open_(b, deep=1.5):
    S = soup(b); n = 0; done = []
    for m0, g, T0 in S:
        if g not in GLASS: continue
        for ix in pieces(T0):
            t = T0[ix]; q = t.reshape(-1, 3); lo, hi = q.min(0), q.max(0); s = hi - lo; ax = int(np.argmin(s[:2])); u = 1 - ax
            if s[ax] > .16 or s[u] < .25 or s[2] < .3: continue                      # (a pane that stands across the house, or along it)
            c = (lo + hi) / 2; d = np.zeros(3); d[ax] = 1.0; P = []
            for e in (-.27, .27):
                for z in (-.27, .1): p = c.copy(); p[u] += e * s[u]; p[2] += z * s[2]; P.append(p)
            H = []
            for m, k, T in soup(b):
                if k in GLASS or k == 'Dark': continue
                near = ((T.max(1) > lo - deep) & (T.min(1) < hi + deep)).all(1)
                if not near.any(): continue
                L = [np.concatenate([hits(T[near], p, d, deep), -hits(T[near], p, -d, deep)]) for p in P]
                if sum(len(l) > 0 for l in L) >= 3: H += [(float(x), k) for l in L for x in l]
            H = sorted(H, key=lambda h: abs(h[0]))
            if not H: continue
            a = b_ = 0.0                                                             # from the pane both ways, as far as one face follows another within the thickness of a wall
            for x, k in H:
                if x < 0 and a - x < .95: a = min(a, x)
                elif x >= 0 and x - b_ < .95: b_ = max(b_, x)
            if b_ - a < 1e-6 and not any(abs(x) < .02 for x, _ in H): continue
            of = [k for x, k in H if a - .001 <= x <= b_ + .001]; wall = next((k for k in of if k not in FRAME), None)
            if wall is None: continue
            B = (lo.copy(), hi.copy()); B[0][ax] = c[ax] + a - .02; B[1][ax] = c[ax] + b_ + .02; got = False
            for m, k, _ in soup(b):
                if k in GLASS or k in FRAME and k not in of: continue
                got = clip(m, k, B) is not None or got
            if not got: continue
            n += 1; x0, x1 = B[0][ax] + .02, B[1][ax] - .02
            if x1 - x0 > .04:
                pt = lambda x, y, z: tuple(x if i == ax else y if i == u else z for i in range(3))
                for A, C, nn in (((lo[u], lo[2]), (lo[u], hi[2]), (1, 0)), ((hi[u], lo[2]), (hi[u], hi[2]), (-1, 0)), ((lo[u], lo[2]), (hi[u], lo[2]), (0, 1)), ((lo[u], hi[2]), (hi[u], hi[2]), (0, -1))):
                    Q = [pt(x0, *A), pt(x1, *A), pt(x1, *C), pt(x0, *C)]; w = np.zeros(3); w[u] = nn[0]; w[2] = nn[1]
                    v = np.cross(np.subtract(Q[1], Q[0]), np.subtract(Q[2], Q[0])); m0.poly(Q if v @ w > 0 else Q[::-1], wall)
            mid = c[ax] + (a + b_) / 2 if abs(a) < .03 or abs(b_) < .03 else c[ax]                   # (from the face of the wall into the depth of it; and to be seen from both sides)
            done.append((m0, g, lo, hi, ax, mid - c[ax]))
    for m, g, lo, hi, ax, by in done:
        P, N, U = (np.concatenate(x) for x in m.t[g]); T = P.reshape(-1, 3, 3); c = T.mean(1); at = ((c > lo - .002) & (c < hi + .002)).all(1); q = T[at].copy(); q[:, :, ax] += by; T[at] = q
        nn = N.reshape(-1, 3, 3)[at]; both = (nn[:, 0, ax] > .5).any() and (nn[:, 0, ax] < -.5).any()
        P2, N2, U2 = [T.reshape(-1, 3)], [N], [U]
        if not both: P2.append(q[:, ::-1].reshape(-1, 3)); N2.append(-nn[:, ::-1].reshape(-1, 3)); U2.append(U.reshape(-1, 3, U.shape[1])[at][:, ::-1].reshape(-1, U.shape[1]))
        m.t[g] = (P2, N2, U2)
    return n


def apart(b, by=.022):
    """What is thin and lies in one plane with something else, out of it by a little, the way it faces."""
    n = 0; S = soup(b, True); names = GLASS + ('Paper', 'Dark')
    for m, g, T0 in S:
        if g not in names: continue
        P, N, U = (np.concatenate(x) for x in m.t[g]); T = P.reshape(-1, 3, 3); F = N.reshape(-1, 3, 3)[:, 0]; moved = False; e1 = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); ar = np.linalg.norm(e1, axis=1) / 2
        O = [t for m2, k, t in S if k not in names]
        if not O: continue
        O = np.concatenate(O); lo, hi = O.min(1), O.max(1)
        for i in np.nonzero(ar > .1)[0]:
            t = T[i]; c = t.mean(0); near = ((hi > t.min(0) - .02) & (lo < t.max(0) + .02)).all(1)
            if not near.any(): continue
            d = F[i] / max(1e-9, np.linalg.norm(F[i])); k = 0
            for p in (c, c * .5 + t[0] * .5, c * .5 + t[1] * .5, c * .5 + t[2] * .5): h = hits(O[near], p - d * .012, d, .024); k += len(h) > 0
            if k >= 3: T[i] = t + d * by; moved = True; n += 1
        if moved: m.t[g] = ([T.reshape(-1, 3)], [N], [U])
    return n
