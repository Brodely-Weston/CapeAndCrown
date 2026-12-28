"""Stage 2.46: puts right in a .glb what check_shapes.py finds, where that is a matter of a hand's breadth: what touches nothing is moved to what is nearest to it and a little into it (a fruit to its leaves, a branch to its trunk), and of two faces
that lie in one another the smaller piece's is brought forward by the thickness of a nail. What is further off than `far` is a mistake in the drawing, and is left for whoever drew it.
    python3 mend_shapes.py <files.glb ...> [--far=.07]        (build_things.py does it to all it makes)"""
import os, sys, json, struct, numpy as np
import check_shapes as K
from check_shapes import C, F, I
import ctypes
C.nearest.argtypes = [F, ctypes.c_int, F, ctypes.c_int, F]; C.nearest.restype = ctypes.c_float
LEAF = ('Foliage', 'foliage', 'leaf', 'Leaf')


class Shape:
    """One mesh of the file; its corners can be moved."""
    def __init__(s, prims):
        """prims: [(material, positions (n,3) float, indices)]"""
        s.names = [p[0] for p in prims]; off = np.cumsum([0] + [len(p[1]) for p in prims]); s.off = off; s.P = np.concatenate([p[1] for p in prims]).astype(np.float32); ix = np.concatenate([p[2].reshape(-1, 3) + o for p, o in zip(prims, off)]); mat = np.concatenate([[i] * (len(p[2]) // 3) for i, p in enumerate(prims)])
        T = s.P[ix]; ok = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) > 1e-7; ix = ix[ok]; mat = mat[ok]; w = K.parts(s.P[ix]); o = np.argsort(w, kind='stable'); s.ix = ix[o]; s.mat = mat[o]; w = w[o]; s.c = int(w[-1]) + 1; s.at = np.searchsorted(w, np.arange(s.c + 1)).astype(np.int32); s.w = w
        s.own = [np.unique(s.ix[s.at[i]:s.at[i + 1]]) for i in range(s.c)]; s.said = []
    def T(s): return np.ascontiguousarray(s.P[s.ix])
    def gather(s, wall, hang, far, gap=.012):
        """What touches nothing on the way to the ground is brought to what does."""
        moved = 0
        for turn in range(12):
            T = s.T(); D = np.zeros((s.c, s.c), np.float32); C.apart(T.ctypes.data_as(F), s.at.ctypes.data_as(I), s.c, max(far * 2, .3), D.ctypes.data_as(F)); lo = np.array([s.P[o].min(0) for o in s.own]); hi = np.array([s.P[o].max(0) for o in s.own]); on = lo[:, 1] < .02
            if wall: on |= lo[:, 2] < lo[:, 2].min() + .03
            if hang or not on.any(): on |= hi[:, 1] > hi[:, 1].max() - .02
            while True:
                new = on | (D[:, on] < gap).any(1)
                if (new == on).all(): break
                on = new
            off = set(np.where(~on)[0].tolist())
            if not off: break
            G = []; left = set(off)
            while left:
                i = left.pop(); g = {i}; st = [i]
                while st:
                    j = st.pop()
                    for k in [k for k in left if D[j, k] < gap]: g.add(k); left.discard(k); st.append(k)
                G.append(sorted(g))
            on_ = np.where(on)[0]; did = False
            for g in G:
                f = float(min(lo[i][1] for i in g))
                if not wall and not hang and f < min(far, .25) and f < float(D[np.ix_(g, on_)].min()): q = np.unique(np.concatenate([s.own[i] for i in g])); s.P[q, 1] -= f; moved += 1; did = True; continue          # (nearer to the ground than to anything: down on it)
                d = D[np.ix_(g, on_)]; m = float(d.min())
                if m > far: continue
                j = on_[int(d.min(0).argmin())]; A = np.ascontiguousarray(np.concatenate([T[s.at[i]:s.at[i + 1]] for i in g])); B = np.ascontiguousarray(T[s.at[j]:s.at[j + 1]]); o = np.zeros(6, np.float32); C.nearest(A.ctypes.data_as(F), len(A), B.ctypes.data_as(F), len(B), o.ctypes.data_as(F)); v = o[3:] - o[:3]; l = np.linalg.norm(v)
                size = float((np.max([hi[i] for i in g], 0) - np.min([lo[i] for i in g], 0)).min()); v = v * (1 + min(.03 if any(k in s.names[s.mat[s.at[j]]] for k in LEAF) else .006, max(.003, size * .3)) / max(l, 1e-6)); q = np.unique(np.concatenate([s.own[i] for i in g])); s.P[q] += v.astype(np.float32); moved += 1; did = True
            if not did: break
        s.said.append(moved); return moved
    def part(s, near=.0035, by=.0045):
        """Of faces that lie in one another, the smaller piece's forward."""
        moved = 0; area = lambda i: float(np.linalg.norm(np.cross(*(lambda t: (t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]))(s.P[s.ix[s.at[i]:s.at[i + 1]]])), axis=1).sum()); size = [area(i) for i in range(s.c)]
        for turn in range(8):
            T = s.T(); buf = np.zeros(3 * 1200, np.float32); n = C.doubled(T.ctypes.data_as(F), len(T), near, .0004, buf.ctypes.data_as(F), 1200)
            if not n: break
            done = set(); did = False
            for k in range(n):
                a, b = int(buf[3 * k]), int(buf[3 * k + 1]); A, B = s.w[a], s.w[b]
                if A == B:                                            # two faces of one piece: the smaller of the two is brought forward by itself
                    N = np.cross(T[a][1] - T[a][0], T[a][2] - T[a][0]); N /= np.linalg.norm(N); r = np.arange(s.at[A], s.at[A + 1]); t = T[r]; nn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); nn /= np.linalg.norm(nn, axis=1)[:, None]; r = r[(nn @ N > .9995) & (abs(t @ N - T[a][0] @ N).max(1) < near)]
                    def patch(q):
                        v = set(s.ix[q].tolist()); g = {q}
                        while True:
                            more = [x for x in r if x not in g and v & set(s.ix[x].tolist())]
                            if not more: return g, v
                            g |= set(more); v |= set(s.ix[more].ravel().tolist())
                    (ga, va), (gb, vb) = patch(a), patch(b)
                    if b in ga: continue
                    g, v = (ga, va) if len(ga) < len(gb) or len(ga) == len(gb) and a > b else (gb, vb)
                    if ('i', min(g)) in done: continue
                    done.add(('i', min(g))); s.P[sorted(v)] += (N * by).astype(np.float32); moved += 1; did = True; continue
                if (size[A], A) > (size[B], B): a, b, A, B = b, a, B, A
                t = T[a]; N = np.cross(t[1] - t[0], t[2] - t[0]); N /= np.linalg.norm(N); d = float(t[0] @ N); key = (A, tuple(np.round(N, 1)), round(d, 2))
                if key in done: continue
                done.add(key); q = s.own[A]; h = s.P[q] @ N - d; q = q[abs(h) < near]; s.P[q] += (N * by).astype(np.float32); moved += 1; did = True
            if not did: break
        s.said.append(moved); return moved


def mend(path, far=.07, leaf=.13, kind=lambda n: 'free', skip=()):
    b = bytearray(open(path, 'rb').read()); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); base = 28 + n; tot = [0, 0, 0]; M = {}
    for nd in J['nodes']:
        if 'mesh' in nd: M.setdefault(nd['mesh'], nd['name'])
    def raw(i):
        a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; d = np.dtype(K.DT[a['componentType']]); k = K.NC[a['type']]; return a, base + v.get('byteOffset', 0) + a.get('byteOffset', 0), v.get('byteStride', 0) or d.itemsize * k, d, k
    for m, name in M.items():
        if name in skip: continue
        L = []; W = []; used = set()
        for p in J['meshes'][m]['primitives']:
            a, o, st, d, k = raw(p['attributes']['POSITION']); assert d == np.float32, (path, name, 'packed'); P = np.lib.stride_tricks.as_strided(np.frombuffer(b, np.uint8, (a['count'] - 1) * st + 12, o), (a['count'], 12), (st, 1)).copy().view(np.float32).reshape(-1, 3)
            if 'indices' in p: a2, o2, s2, d2, _ = raw(p['indices']); ix = np.frombuffer(b, d2, a2['count'], o2).astype(int)
            else: ix = np.arange(a['count'])
            L.append((J['materials'][p['material']].get('name', '?') if 'material' in p else '?', P, ix)); W.append((p, a, o, st)); used.add(p['attributes']['POSITION'])
        k = kind(name); s = Shape(L); was = s.P.copy(); g = s.gather(k in ('wall', 'hang'), k in ('lamp', 'hang'), leaf if any(q in x for x in s.names for q in LEAF) else far); f = s.part(); tot[0] += 1; tot[1] += g > 0; tot[2] += f > 0
        if not g and not f: continue
        for i, (p, a, o, st) in enumerate(W):
            Q = s.P[s.off[i]:s.off[i + 1]]; u = Q.astype('<f4').view(np.uint8).reshape(-1, 12)
            for c in range(12): np.frombuffer(b, np.uint8)[o + c:o + c + st * (len(Q) - 1) + 1:st] = u[:, c]
            a['min'] = [float(x) for x in Q.min(0)]; a['max'] = [float(x) for x in Q.max(0)]
    j = json.dumps(J, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4); body = b[base:]
    with open(path, 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(body))); f.write(struct.pack('<II', len(j), 0x4E4F534A)); f.write(j); f.write(struct.pack('<II', len(body), 0x004E4942)); f.write(body)
    return tot


if __name__ == '__main__':
    A = dict(a[2:].split('=') if '=' in a else (a[2:], '1') for a in sys.argv[1:] if a[:2] == '--')
    for f in [a for a in sys.argv[1:] if a[:2] != '--']: print(os.path.basename(f), '%d things, %d gathered, %d parted' % tuple(mend(f, float(A.get('far', .07)))), flush=True)
