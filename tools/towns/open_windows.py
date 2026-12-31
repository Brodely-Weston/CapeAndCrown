#!/usr/bin/env python3
"""Stage 2.68: windows one can see through, in the buildings that come from Blender (walk_buildings.glb, kit_iberia.glb).

Their windows are a dark pane on the outside of a whole wall and a pale one on the inside of it. This cuts the wall between the two away -- the plaster on both faces of it, the trim behind the pane --
sets four sides in the hole, and one pane of glass (material Window: shaders/glass.gdshader) in the place of the two. Windows with no pane on the other side stay as they are. Run after
build_walkable.py or build_town_kit.py; a second run finds nothing more to do.      python3 tools/towns/open_windows.py [file.glb ...]
"""
import json, os, re, struct, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)); TOWNS = os.path.join(HERE, '../../godot/assets/towns')
CT = {5126: ('<f4', 4), 5123: ('<u2', 2), 5125: ('<u4', 4), 5121: ('u1', 1)}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}


class Glb:
    def __init__(s, path):
        b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]
        s.j = json.loads(b[20:20 + n]); s.bin = b[28 + n:]; s.path = path; s.new = {}

    def read(s, i):
        a = s.j['accessors'][i]; v = s.j['bufferViews'][a['bufferView']]; t, z = CT[a['componentType']]; k = NC[a['type']]
        assert 'byteStride' not in v or v['byteStride'] == z * k
        return np.frombuffer(s.bin, t, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)

    def save(s):
        """With only what is still used."""
        out = bytearray(); views = []; accs = []; done = {}
        def put(data, target=None):
            while len(out) % 4: out.append(0)
            v = {'buffer': 0, 'byteOffset': len(out), 'byteLength': len(data)}
            if target: v['target'] = target
            out.extend(data); views.append(v); return len(views) - 1
        def acc(i):
            if i in done: return done[i]
            if i in s.new: arr, typ, tgt = s.new[i]
            else: a = s.j['accessors'][i]; arr = s.read(i); typ = a['type']; tgt = s.j['bufferViews'][a['bufferView']].get('target')
            ct = {'f': 5126, 'u': {2: 5123, 4: 5125, 1: 5121}.get(arr.dtype.itemsize)}[arr.dtype.kind]
            a = {'bufferView': put(arr.tobytes(), tgt), 'componentType': ct, 'count': len(arr), 'type': typ}
            if i not in s.new:
                for q in ('min', 'max', 'normalized'):
                    if q in s.j['accessors'][i]: a[q] = s.j['accessors'][i][q]
            elif typ == 'VEC3': a['min'] = [float(x) for x in arr.min(0)]; a['max'] = [float(x) for x in arr.max(0)]
            accs.append(a); done[i] = len(accs) - 1; return done[i]
        for m in s.j['meshes']:
            for p in m['primitives']:
                p['attributes'] = {k: acc(v) for k, v in p['attributes'].items()}; p['indices'] = acc(p['indices'])
        for im in s.j.get('images', []):
            if 'bufferView' in im: v = s.j['bufferViews'][im['bufferView']]; o = v.get('byteOffset', 0); im['bufferView'] = put(s.bin[o:o + v['byteLength']])
        s.j['bufferViews'] = views; s.j['accessors'] = accs
        while len(out) % 4: out.append(0)
        s.j['buffers'] = [{'byteLength': len(out)}]; t = json.dumps(s.j, separators=(',', ':')).encode()
        t += b' ' * (-len(t) % 4)
        open(s.path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(t) + len(out)) + struct.pack('<II', len(t), 0x4E4F534A) + t + struct.pack('<II', len(out), 0x004E4942) + bytes(out))


def boxes(T):
    """The separate pieces of a mesh's triangles (T: n x 3 x 8): [indices, lo, hi], boxes only."""
    key = {}; root = list(range(len(T)))
    def f(i):
        while root[i] != i: root[i] = root[root[i]]; i = root[i]
        return i
    for i, t in enumerate(T):
        for p in np.round(t[:, :3] * 2000).astype(int):
            k = tuple(p)
            if k in key: root[f(i)] = f(key[k])
            else: key[k] = i
    g = {}
    for i in range(len(T)): g.setdefault(f(i), []).append(i)
    return [(ix, T[ix][:, :, :3].reshape(-1, 3).min(0), T[ix][:, :, :3].reshape(-1, 3).max(0)) for ix in g.values() if len(ix) == 12]


def split(poly, ax, at, keep_low):
    """The part of a polygon (k x 8) on one side of a plane."""
    o = []; n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]; da, db = a[ax] - at, b[ax] - at
        if keep_low: da, db = -da, -db
        if da >= 0: o.append(a)
        if (da > 1e-7 and db < -1e-7) or (da < -1e-7 and db > 1e-7): o.append(a + (b - a) * (da / (da - db)))
    return o


def cut(tri, u, v, lo, hi):
    """A triangle less the rectangle lo..hi in its plane's axes u, v."""
    rest = [list(tri)]; out = []
    for ax, k in ((u, 0), (v, 1)):
        for at, low in ((lo[k], True), (hi[k], False)):
            nxt = []
            for p in rest:
                a = split(p, ax, at, low); b = split(p, ax, at, not low)
                if len(a) >= 3: out.append(a)
                if len(b) >= 3: nxt.append(b)
            rest = nxt
    if not rest: return [tri]
    return [np.array([p[0], p[i], p[i + 1]]) for p in out for i in range(1, len(p) - 1)]


def quad(pts, nrm, uv):
    a = np.array([[*p, *nrm, *t] for p, t in zip(pts, uv)])
    if np.dot(np.cross(a[1, :3] - a[0, :3], a[2, :3] - a[0, :3]), nrm) < 0: a = a[::-1]
    return [a[[0, 1, 2]], a[[0, 2, 3]]]


def open_(g):
    names = [m['name'] for m in g.j['materials']]; n_open = 0; nxt = len(g.j['accessors'])
    for m in g.j['meshes']:
        if not re.search(r'_L\d$', m['name']): continue
        P = {names[p['material']]: p for p in m['primitives']}
        if 'Dark' not in P or 'Window' not in P: continue
        T = {}
        for k, p in P.items(): A = p['attributes']; T[k] = np.hstack([g.read(A['POSITION']), g.read(A['NORMAL']), g.read(A['TEXCOORD_0'])]).astype(float)[g.read(p['indices'])[:, 0]].reshape(-1, 3, 8)
        dark = boxes(T['Dark']); pale = boxes(T['Window']); gone = {'Dark': set(), 'Window': set()}; add = {k: [] for k in P}; here = 0
        for ix, lo, hi in dark:
            ax = int(np.argmin(hi - lo))
            if ax == 1 or hi[1] - lo[1] < 0.4: continue
            u = 2 - ax; c = (lo + hi) / 2
            for jx, l2, h2 in pale:
                c2 = (l2 + h2) / 2
                if int(np.argmin(h2 - l2)) != ax or abs(c[u] - c2[u]) > 0.08 or abs(c[1] - c2[1]) > 0.12 or not 0.08 < abs(c[ax] - c2[ax]) < 1.6: continue
                r0 = np.array([max(lo[u], l2[u]), max(lo[1], l2[1])]); r1 = np.array([min(hi[u], h2[u]), min(hi[1], h2[1])])
                if (r1 - r0).min() < 0.3: continue
                a, b = min(lo[ax], l2[ax]) - 0.012, max(hi[ax], h2[ax]) + 0.012; planes = []
                for k in T:
                    if k in ('Dark', 'Window', 'Wood', 'Iron') or k.startswith('Shutter'): continue
                    t = T[k]; flat = (np.abs(t[:, :, 3 + ax]).min(1) > 0.99) & (t[:, :, ax].min(1) > a) & (t[:, :, ax].max(1) < b)
                    hit = flat & (t[:, :, u].min(1) < r1[0] - 1e-4) & (t[:, :, u].max(1) > r0[0] + 1e-4) & (t[:, :, 1].min(1) < r1[1] - 1e-4) & (t[:, :, 1].max(1) > r0[1] + 1e-4)
                    if not hit.any(): continue
                    new = []
                    for tri in t[hit]:
                        q = cut(tri, u, 1, r0, r1)
                        if len(q) != 1 or q[0] is not tri: planes.append((tri[0, ax], k))
                        new += q
                    T[k] = np.concatenate([t[~hit], np.array(new)]) if new else t[~hit]
                if not planes: continue
                gone['Dark'].update(ix); gone['Window'].update(jx); here += 1
                inner = min(planes, key=lambda q: abs(q[0] - c2[ax])); outer = max(planes, key=lambda q: abs(q[0] - c2[ax])); wall = inner[1]
                p = lambda w, x, y: [x if i == u else y if i == 1 else w for i in range(3)]
                d = abs(inner[0] - outer[0]) / 4.0
                for x, nx in ((r0[0], 1), (r1[0], -1)): e = [0, 0, 0]; e[u] = nx; add.setdefault(wall, []).extend(quad([p(outer[0], x, r0[1]), p(inner[0], x, r0[1]), p(inner[0], x, r1[1]), p(outer[0], x, r1[1])], e, [(0, 0), (d, 0), (d, (r1[1] - r0[1]) / 4), (0, (r1[1] - r0[1]) / 4)]))
                for y, ny in ((r0[1], 1), (r1[1], -1)): add.setdefault(wall, []).extend(quad([p(outer[0], r0[0], y), p(inner[0], r0[0], y), p(inner[0], r1[0], y), p(outer[0], r1[0], y)], [0, ny, 0], [(0, 0), (d, 0), (d, (r1[0] - r0[0]) / 4), (0, (r1[0] - r0[0]) / 4)]))
                for s in (-1, 1): e = [0, 0, 0]; e[ax] = s; w = c[ax] + s * 0.004; add['Window'].extend(quad([p(w, r0[0], r0[1]), p(w, r1[0], r0[1]), p(w, r1[0], r1[1]), p(w, r0[0], r1[1])], e, [(0, 0), (1, 0), (1, 1), (0, 1)]))
                break
        if not here: continue
        n_open += here
        for k, p in list(P.items()):
            t = T[k]
            if k in gone: t = t[[i for i in range(len(t)) if i not in gone[k]]] if len(gone[k]) < len(t) else t[:0]
            if add.get(k): t = np.concatenate([t, np.array(add[k])])
            if len(t) == 0: m['primitives'].remove(p); continue
            flatv = np.round(t.reshape(-1, 8), 6).astype('<f4'); uq, inv = np.unique(flatv, axis=0, return_inverse=True)
            for key, arr, typ, tgt in (('POSITION', uq[:, :3], 'VEC3', 34962), ('NORMAL', uq[:, 3:6], 'VEC3', 34962), ('TEXCOORD_0', uq[:, 6:8], 'VEC2', 34962)): g.new[nxt] = (np.ascontiguousarray(arr), typ, tgt); p['attributes'][key] = nxt; nxt += 1
            g.new[nxt] = (inv.reshape(-1, 1).astype('<u2' if len(uq) < 65535 else '<u4'), 'SCALAR', 34963); p['indices'] = nxt; nxt += 1
    return n_open


if __name__ == '__main__':
    for f in sys.argv[1:] or [os.path.join(TOWNS, 'walk_buildings.glb'), os.path.join(TOWNS, 'kit_iberia.glb')]:
        g = Glb(f); n = open_(g)
        if n: g.save()
        print('%s: %d windows opened, %d KB' % (os.path.basename(f), n, os.path.getsize(f) // 1024))
