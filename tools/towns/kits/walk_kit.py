"""Stage 2.52: makes a culture's buildings (assets/towns/cultures/<culture>.glb, build_kits.py) ready to be walked in and to be seen from the sea.
    python tools/towns/kits/walk_kit.py italy venetia aegean
-> godot/data/kits/<culture>.json           which kit it is, its street kinds, signs and the small pieces it borrows of Iberia's
   godot/data/kits/<culture>_models.json    its buildings as the walking code wants them (town_plan.gd, town_rooms.gd, town_signs.gd); found out from the models themselves:
       porch   how far the wall with the door stands back from the front of its measure     feet    what of its measure it really stands on, as rectangles
       wins    its windows, storey by storey: [wall, along it]                              sign    where a board and a bracket have a flat bit of wall
   godot/assets/towns/cultures/<culture>_walk.glb   what they need besides: foundations (<building>_Foot), windows for a side without a neighbour (_SideL, _SideR, _SideB: the back)
   godot/assets/towns/sea_<culture>.glb     every building without what cannot be seen from outside, for the open world (as tools/blender/build_sea_kit.py makes Iberia's)
Run it again after build_kits.py."""
import os, sys, json, struct, math, ctypes
import numpy as np
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import check_kits as CK
from mesh import write_glb, Mesh
G = os.path.join(HERE, '..', '..', '..', 'godot'); J = lambda *q: json.load(open(os.path.join(G, 'data', *q), encoding='utf8'))
PANES = ('Window', 'Glaze', 'Lattice', 'Paper', 'Louver')
GLASS = ('Window', 'Glaze', 'Shutter', 'Lattice', 'LacquerGreen', 'Paper', 'Dark', 'Louver')
CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}


def glb(path):
    """{object: [(material, points[n,3,3], normals, uvs)]}, y up."""
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; g = json.loads(b[20:20 + n]); B = b[28 + n:]; out = {}
    def acc(i):
        a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]; t = np.dtype(CT[a['componentType']]); c = NC[a['type']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride', t.itemsize * c)
        raw = np.frombuffer(B, np.uint8, st * (a['count'] - 1) + t.itemsize * c, o); x = np.lib.stride_tricks.as_strided(raw, (a['count'], t.itemsize * c), (st, 1)).copy().view(t); return x.astype(float) / (127 if a.get('normalized') else 1)
    for nd_ in g['nodes']:
        if 'mesh' not in nd_: continue
        l = out.setdefault(nd_['name'], [])
        for p in g['meshes'][nd_['mesh']]['primitives']:
            i = acc(p['indices']).astype(int).ravel(); a = p['attributes']; l.append((g['materials'][p['material']]['name'], acc(a['POSITION'])[i].reshape(-1, 3, 3), acc(a['NORMAL'])[i][:, :3].reshape(-1, 3, 3), acc(a['TEXCOORD_0'])[i].reshape(-1, 3, 2)))
    return out


def boxes(m):
    """A picture of yes and no as few rectangles (greedy)."""
    m = m.copy(); out = []
    while m.any():
        best = None
        for j0 in np.unique(np.nonzero(m)[0]):
            row = np.ones(m.shape[1], bool)
            for j1 in range(j0, m.shape[0]):
                row &= m[j1]
                if not row.any(): break
                e = np.flatnonzero(np.diff(np.r_[0, row.astype(int), 0])); k = np.argmax(e[1::2] - e[::2]); a = (e[1::2] - e[::2])[k] * (j1 - j0 + 1)
                if best is None or a > best[0]: best = (a, j0, j1 + 1, e[2 * k], e[2 * k + 1])
        a, j0, j1, i0, i1 = best
        if a < 6: break
        out.append((j0, j1, i0, i1)); m[j0:j1, i0:i1] = False
        if len(out) > 9: break
    return out


def feet(m, T):
    """What of its measure a building stands on. (T: its lowest storey's triangles.)"""
    w, d = m['size']; c = .25; nx, nz = int(round(w / c)), int(round(d / c)); on = np.zeros((nz, nx), bool)
    lo = T[(T[:, :, 1].min(1) < .9)]; X = (lo[:, :, 0] + w / 2) / c; Z = (-lo[:, :, 2] + d / 2) / c                         # (rows along y of the plan: from its front backward)
    import cv2
    im = np.zeros((nz, nx), np.uint8)
    for a, b in zip(X, Z):
        cv2.fillPoly(im, [np.round(np.stack([a, b], 1) - .5).astype(np.int32)], 1)
        cv2.polylines(im, [np.round(np.stack([a, b], 1) - .5).astype(np.int32)], True, 1)
    im = nd.binary_fill_holes(nd.binary_closing(np.pad(im, 3), iterations=2)[3:-3, 3:-3])
    if im.mean() > .93: return None
    return [[round(i0 * c - w / 2, 2), round(j0 * c - d / 2, 2), round(i1 * c - w / 2, 2), round(j1 * c - d / 2, 2)] for j0, j1, i0, i1 in boxes(im)]


def windows(m, parts):
    """[[wall, along] ...] for each storey, along the walls of its rooms (0 the front, 1 +x, 2 the back, 3 -x; along: x, or -y as the rooms have it)."""
    x0, y0, x1, y1 = m['inner']; out = []
    for k, lv in enumerate(m['levels']):
        l = []; P = [t for mt, t, _, _ in parts[k] if any(g in mt for g in PANES)]
        if P:
            T = np.concatenate(P); c = T.mean(1); hi = T[:, :, 1].max(1); ok = (hi > lv + .9) & (c[:, 1] < lv + 3.0) & (np.ptp(T[:, :, 1], 1) > .3); c = c[ok]
            for w, near, al in ((0, np.abs(-c[:, 2] - y0), c[:, 0]), (2, np.abs(-c[:, 2] - y1), c[:, 0]), (1, np.abs(c[:, 0] - x1), c[:, 2]), (3, np.abs(c[:, 0] - x0), c[:, 2])):
                a = np.sort(al[near < .7])
                while len(a): g = a[a < a[0] + 1.4]; l.append([w, round(float((g[0] + g[-1]) / 2), 2)]); a = a[a >= a[0] + 1.4]
        out.append(l)
    return out


def front_depth(m, tris):
    """How far each spot of the front stands out (metres of -y from the middle of the building; -inf: nothing), and whether it is a window: every 10 cm, from below."""
    w = m['size'][0] + 1.0; h = min(m.get('ridge', 9), 9.0); c = .1; nx, nz = int(w / c), int(h / c); D = np.full((nz, nx), -99.); W = np.zeros((nz, nx), bool)
    for mt, T in tris:
        gl = any(g in mt for g in GLASS)
        for t in T:
            x = (t[:, 0] + w / 2) / c - .5; z = t[:, 1] / c - .5; y = t[:, 2]
            i0, i1, j0, j1 = max(0, math.ceil(x.min())), min(nx - 1, math.floor(x.max())), max(0, math.ceil(z.min())), min(nz - 1, math.floor(z.max()))
            if i1 < i0 or j1 < j0: continue
            ar = (x[1] - x[0]) * (z[2] - z[0]) - (x[2] - x[0]) * (z[1] - z[0])
            if abs(ar) < 1e-9: continue
            I, K = np.meshgrid(np.arange(i0, i1 + 1), np.arange(j0, j1 + 1)); e1 = ((x[2] - x[1]) * (K - z[1]) - (z[2] - z[1]) * (I - x[1])) / ar; e2 = ((x[0] - x[2]) * (K - z[2]) - (z[0] - z[2]) * (I - x[2])) / ar; e3 = 1 - e1 - e2; ok = (e1 > -1e-6) & (e2 > -1e-6) & (e3 > -1e-6)
            Y = e1 * y[0] + e2 * y[1] + e3 * y[2]; s = D[j0:j1 + 1, i0:i1 + 1]; q = ok & (Y > s); s[q] = Y[q]; W[j0:j1 + 1, i0:i1 + 1][q] = gl
    return D, W, w, c


def sign(m, tris):
    """Where a board 0.44 high has a flat bit of wall over the door, or as near as may be; and a bracket. -> {'board': {width: [x, height, out]}, 'bracket': [x, height, out]}"""
    D, W, w, c = front_depth(m, tris); dx, dw, dh = m['door'][:3]; lv = m['levels'][0]; out = {'board': {}}; face = m['size'][1] / 2
    for size, wide in (('S', 1.8), ('M', 2.6), ('L', 3.8), ('XL', 5.2)):
        n = int(wide / c / 2); best = None
        if 2 * n * c > m['size'][0]: n = int(m['size'][0] / c / 2) - 1
        for k in range(int((lv + min(dh, 3.2) + .3) / c), min(D.shape[0] - 3, int((lv + 6.2) / c))):
            for x in np.arange(-2.4, 2.41, .3) if m['size'][0] > 5 else (0.,):
                i = int((dx + x + w / 2) / c)
                if i - n < 5 or i + n > D.shape[1] - 5: continue
                s = D[k - 2:k + 3, i - n:i + n]; most = s.max()
                if s.min() < -50 or most < face - 3.2: continue
                gap = most - np.median(s); cost = 3 * gap + 1.5 * (most - s.min() > .5) + W[k - 3:k + 4, i - n:i + n].mean() * 4 + abs(x) * .35 + (k * c - lv - min(dh, 3.2)) * .4
                if best is None or cost < best[0]: best = (cost, round(dx + float(x), 2), round(k * c, 2), round(float(most) + .03, 2))
        if best and best[0] < 3.2: out['board'][size] = list(best[1:])
    can = []
    for k in range(int((lv + 2.9) / c), min(D.shape[0] - 3, int((lv + 5.0) / c))):
        for i in range(8, D.shape[1] - 8):
            x = i * c - w / 2
            if abs(x) > m['size'][0] / 2 - .3: continue
            s = D[k - 6:k + 2, i - 1:i + 2]
            if s.min() < face - 3.2 or np.ptp(s) > .12 or W[k - 6:k + 2, i - 2:i + 3].any(): continue
            over = D[max(0, k - 9):k + 3, i - 3:i + 4].max() - s.max()
            cost = abs(abs(x - dx) - dw / 2 - .9) * .5 + (k * c - lv - 3.2) * .3 + max(0, over) * 3
            can.append((cost, round(x, 2), round(k * c, 2), round(float(s.max()), 2)))
    can.sort()
    if can: out['bracket'] = list(can[0][1:]); out['brackets'] = {}                     # (and one clear of the board, for each width of that)
    for size, wide in (('S', 1.8), ('M', 2.6), ('L', 3.8), ('XL', 5.2)):
        b = out['board'].get(size)
        q = next((e for e in can if not b or abs(e[1] - b[0]) > wide / 2 + .35 or e[2] - 1.2 > b[1] + .3 or e[2] + .2 < b[1] - .3), None)
        if can and q: out['brackets'][size] = list(q[1:])
    return out


def seen(T):
    """Which triangles show from outside: from the ship (low) and from a height."""
    T = np.ascontiguousarray(T.astype(np.float32)); n = len(T); most = 5000000; who = np.zeros(most, np.int32); back = np.zeros(most, np.uint8); Z = np.zeros(most, np.float32); s = np.zeros(n); p = CK.p; span = float((T.max((0, 1)) - T.min((0, 1))).max()); px = max(.03, span / 900)
    for az, el in [(a * 22.5, e) for e in (2, 22, 48) for a in range(16)] + [(5, 88)]:
        a, e = math.radians(az), math.radians(el); d = np.array([math.sin(a) * math.cos(e), -math.sin(e), math.cos(a) * math.cos(e)], np.float32); W = ctypes.c_int(); H = ctypes.c_int(); og = np.zeros(2, np.float32); k = CK.L.view(p(T, CK.F), n, p(d, CK.F), px, .0, most, ctypes.byref(W), ctypes.byref(H), p(who, CK.I), p(back, CK.B8), p(Z, CK.F), p(og, CK.F))
        if k: q = who[:k]; s = np.maximum(s, np.bincount(q[q >= 0], minlength=n) * px * px)
    return s


def light(parts):
    """A building's Mesh for the sea: only what shows, without the small mouldings."""
    mt = []; P = []; N = []; U = []
    for l in parts:
        for m, t, n, u in l: mt += [m] * len(t); P.append(t); N.append(n); U.append(u)
    P, N, U = map(np.concatenate, (P, N, U)); mt = np.array(mt); s = seen(P); part = CK.K.parts(P.astype(np.float32)); ext = {}
    for k in np.unique(part): q = P[part == k].reshape(-1, 3); ext[k] = np.sort(np.ptp(q, 0))
    small = np.array([ext[k][2] < .5 or ext[k][1] < .11 for k in part]); keep = (s > .012) & ~small & ~((N[:, :, 1].mean(1) < -.7))
    m = Mesh(); up = lambda a: np.stack([a[..., 0], -a[..., 2], a[..., 1]], -1).reshape(-1, 3)
    for k in np.unique(mt[keep]): q = keep & (mt == k); m.t[str(k)] = ([up(P[q])], [up(N[q])], [U[q].reshape(-1, 2)])
    return m, len(P), int(keep.sum())


STONE = ('Rubble', 'Fieldstone', 'Ashlar', 'Sandstone', 'Ablaq', 'WhiteStone', 'Granite', 'Brick', 'BrickPink', 'Limewash', 'Trim', 'Slab')


def quadbox(m, x0, y0, x1, y1, z0, z1, mat, top=False):
    k = 3.0
    for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
        L = math.dist(a, b); m.poly([(a[0], a[1], z0), (b[0], b[1], z0), (b[0], b[1], z1), (a[0], a[1], z1)], mat, [(0, z0 / k), (L / k, z0 / k), (L / k, z1 / k), (0, z1 / k)])
    if top: m.poly([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], mat, [(x0 / k, y0 / k), (x1 / k, y0 / k), (x1 / k, y1 / k), (x0 / k, y1 / k)])


def foot(m, parts):
    """Its foundations, three metres down: on a slope the ground beside it lies lower than its floor."""
    area = {}
    for mt, t, _, _ in parts[0]:
        q = t[(t[:, :, 1].min(1) < .35) & (np.ptp(t[:, :, 1], 1) > .2)]
        if len(q) and mt in STONE: area[mt] = area.get(mt, 0) + float(np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1).sum())
    mat = max(area, key=area.get) if area else 'Earth' if m.get('role') is not None and WILD else 'Rubble';          # (Stage 2.74: a house of palm leaves stands on trodden earth)
    me = Mesh(); w, d = m['size']; lo = min(float(t[:, :, 1].min()) for _, t, _, _ in parts[0])
    for x0, y0, x1, y1 in m.get('feet') or [[-w / 2, -d / 2, w / 2, d / 2]]:
        i = .13 if 'feet' in m else .02
        if x1 - x0 > .9 and y1 - y0 > .9: quadbox(me, x0 + i, y0 + i, x1 - i, y1 - i, -3.0, max(.02, min(.12, m['levels'][0] - .03)) if 'feet' in m else .0, mat, True)
    if m.get('aside') or m.get('ladder'): treads(m, parts, me)
    return me


def treads(m, parts, me):
    """Stage 2.58: a stair up to a porch goes on below the ground: where that falls away beside the house there is a step more, or two."""
    up = lambda a: np.stack([a[..., 0], -a[..., 2], a[..., 1]], -1).reshape(-1, 3); f = -m['front'] - .1; at = []; own = lambda t: (np.abs(t.mean(1)[:, 0] - m['door'][0]) > .8) | (not m.get('aside'))                 # (not the old steps before the door, under the porch)
    for lo, hi in ((.08, .21), (.33, .47)):
        c = [t.mean(1) for _, t, _, _ in parts[0]]; q = [a[(t[:, :, 1].min(1) > lo) & (t[:, :, 1].max(1) < hi) & (t[:, :, 2].min(1) > f) & (np.ptp(t[:, :, 1], 1) < .01) & (np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) > .15) & own(t)] for a, (_, t, _, _) in zip(c, parts[0])]; q = [a for a in q if len(a)]
        if not q: return
        q = np.concatenate(q); at.append((q.min(0) + q.max(0)) / 2)
    d = at[0] - at[1]
    if abs(d[1] + .25) > .06 or np.hypot(d[0], d[2]) > .7: return
    for mt, t, n, u in parts[0]:
        ok = (t[:, :, 1].min(1) > .08) & (t[:, :, 1].max(1) < .21) & (t[:, :, 2].min(1) > f) & own(t)
        for k in range(1, 5):
            if ok.any(): a = me.t.setdefault(mt, ([], [], [])); a[0].append(up(t[ok] + d * k)); a[1].append(up(n[ok])); a[2].append(u[ok].reshape(-1, 2))
    # what one walks on: a slope through the middles of the treads, from the lowest of these to the porch [its middle line's two ends (x, y up, z to the front), half its width]
    n = (m['levels'][0] - .17) / .25; w = .62; a = at[0] + d * 4.5; b = at[0] - d * n; a[1] = .17 - .25 * 4.5; b[1] = m['levels'][0]; m['treads'] = [round(float(v), 3) for v in (*a, *b, w)]


def sides(m, parts):
    """Windows for the bare side walls of a house that has no neighbour there: its own front windows, storey by storey, a little flatter."""
    out = {}
    if not m['party'] or m['type'] != 'house': return out
    w, d = m['size']; got = []                                        # [(sill's storey, [(material, tris, normals, uvs)] about the window's middle)]
    for k, lv in enumerate(m['levels']):
        xs = [q[1] for q in m['wins'][k] if q[0] == 0]
        if not xs or k >= len(parts): continue
        x = min(xs, key=abs); l = []
        for mt, t, n, u in parts[k]:
            c = t.mean(1); big = np.ptp(t, 1).max(1); f = -m['front']                          # (y up; the front is at +z)
            ok = (np.abs(t[:, :, 0] - x).max(1) < 1.25) & (t[:, :, 1].min(1) > lv + .55) & (t[:, :, 1].max(1) < lv + 2.75) & (c[:, 2] > f - .26) & (c[:, 2] < f + .5) & (np.abs(n[:, :, 0].mean(1)) < 2) & (big < 2.3) & ~np.isin(mt, STONE[:9] + ('Limewash', 'Ochre', 'PinkWash', 'BlueWash', 'RedWash', 'Floorboards', 'TileFloor'))
            if ok.any(): q = t[ok].copy(); q[:, :, 0] -= x; q[:, :, 2] = (q[:, :, 2] - (f - .16)) * .45 + .012; l.append((mt, q, n[ok], u[ok]))
        gl = [q[:, :, 2] for mt, q, _, _ in l if mt in ('Window', 'Glaze')]                     # (Stage 2.76: the glass a finger's breadth before the wall, and the rest where it stands to that. It had lain in the very plane of the wall, or behind it; town_windows.gd cuts the wall open behind it in the town itself)
        if gl: by = .02 - float(np.concatenate(gl).min()); [np.add(q[:, :, 2], by, out=q[:, :, 2]) for _, q, _, _ in l]
        if l: got.append((k, l))
    if not got: return out
    for e, sg in (('L', -1), ('R', 1), ('B', 0)):                                   # (B: the back)
        me = Mesh(); up = lambda a: np.stack([a[..., 0], -a[..., 2], a[..., 1]], -1).reshape(-1, 3)
        for k, l in got:
            if not sg:
                n_ = max(1, int((w - .6) / 2.6))
                for i in range(n_ if k else 0):
                    X = -w / 2 + w * (i + .5) / n_
                    for mt, t, n, u in l: T = np.stack([X - t[:, :, 0], t[:, :, 1], -(d / 2 + t[:, :, 2])], 2); N = np.stack([-n[:, :, 0], n[:, :, 1], -n[:, :, 2]], 2); a = me.t.setdefault(mt, ([], [], [])); a[0].append(up(T)); a[1].append(up(N)); a[2].append(u.reshape(-1, 2))
                continue
            for z in ((-d / 4, d / 4) if k else (0.,)):                       # (none where the stairs go up at the back)
                if z < 0 and len(m['stairs']) and z - .7 < -m['stairs'][0][1] and k < len(m['levels']) - 1: z = -m['stairs'][0][1] + 1.0
                for mt, t, n, u in l:
                    T = np.stack([sg * (w / 2 + t[:, :, 2]), t[:, :, 1], -sg * t[:, :, 0] + z], 2); N = np.stack([sg * n[:, :, 2], n[:, :, 1], -sg * n[:, :, 0]], 2); a = me.t.setdefault(mt, ([], [], [])); a[0].append(up(T)); a[1].append(up(N)); a[2].append(u.reshape(-1, 2))
        if not me.empty(): out[e] = me
    return out


def tree_bed(rim, cap, high=.34, sides=8, fill='Soil', R=.9):
    """Stage 2.64: a people's own ring round a tree by the street (Iberia's, square and of cut stone, is in its kit): a rim of `rim` under a coping of `cap`, `sides` corners, `high` metres over the ground (and going down into it)."""
    m = Mesh(); r0 = R - .2; k = 1 / math.cos(math.pi / sides) if sides == 4 else 1.0; at = lambda r, i: (r * k * math.cos((i + .5) * 2 * math.pi / sides), r * k * math.sin((i + .5) * 2 * math.pi / sides)); c = .09
    for i in range(sides):
        a, b, A, B_ = at(R - .03, i), at(R - .03, i + 1), at(R, i), at(R, i + 1); e, f = at(r0, i), at(r0, i + 1); L = math.dist(a, b); u = i * L
        m.poly([(*a, -.4), (*b, -.4), (*b, high - c), (*a, high - c)], rim, [((u) / 1.2, -.4 / 1.2), ((u + L) / 1.2, -.4 / 1.2), ((u + L) / 1.2, (high - c) / 1.2), (u / 1.2, (high - c) / 1.2)])
        m.poly([(*A, high - c), (*B_, high - c), (*B_, high), (*A, high)], cap, [(u / 2, 0), ((u + L) / 2, 0), ((u + L) / 2, c / 2), (u / 2, c / 2)])
        m.poly([(*A, high), (*B_, high), (*f, high), (*e, high)], cap, [(A[0] / 2, A[1] / 2), (B_[0] / 2, B_[1] / 2), (f[0] / 2, f[1] / 2), (e[0] / 2, e[1] / 2)])
        m.poly([(*f, high - .16), (*e, high - .16), (*e, high), (*f, high)], cap, [(0, 0), (L / 2, 0), (L / 2, .08), (0, .08)])
        m.poly([(*B_, high - c), (*A, high - c), (*a, high - c), (*b, high - c)], cap, [(0, 0), (L / 2, 0), (L / 2, .02), (0, .02)])
    m.poly([(*at(r0, i), high - .14) for i in range(sides)], fill, [(at(r0, i)[0] / 3, at(r0, i)[1] / 3) for i in range(sides)])
    return m, [[-R, -R, R, R, high]]


# Stage 2.64: what else there is to say of a people. beds: their ring round a tree; roles: what a building of the plan is to the game, over town_layout.gd ROLES; floor: they sit on carpets and cushions, and not at tables;
# faith: whose houses of prayer; paving: over Iberia's; no_icon: of what no mark hangs out
MUSLIM = {'floor': True, 'faith': 'islam', 'roles': {'Mosque': 'Church', 'Mosque_Small': 'Chapel', 'Church': 'Chapel', 'Basilica': 'Church'}}
OWN = {
    'maghreb': dict(MUSLIM, uses={'fountain': ['fountain_small']}, bed=dict(rim='BlueTile', cap='Limewash', sides=8), paving={'main': 'slab', 'street': 'cobble', 'lane': 'cobble'}),
    'ottoman': dict(MUSLIM, uses={'fountain': ['fountain_small']}, bed=dict(rim='Rubble', cap='WhiteStone', sides=12, high=.4), paving={'main': 'slab', 'street': 'cobble', 'lane': 'cobble'}),
    'mashriq': dict(MUSLIM, uses={'fountain': ['fountain_small']}, bed=dict(rim='AblaqRed', cap='Sandstone', sides=4, high=.36), paving={'main': 'slab', 'street': 'flag', 'lane': 'earth'}),
    'arabia': dict(MUSLIM, uses={'fountain': ['fountain_small']}, bed=dict(rim='MudBrick', cap='Mud', sides=12, high=.28), paving={'main': 'flag', 'street': 'earth', 'lane': 'earth'}),
}
# Stage 2.65: India and Ceylon. faith_by: where a crown has another; share: how many of the people hold with the greatest house of prayer (the rest go to the others)
TEMPLES = {'floor': True, 'faith': 'hindu', 'roles': {'Temple': 'Church', 'Great_Temple': 'Church', 'Shrine': 'Chapel', 'Mosque': 'Chapel', 'Mosque_Small': 'Chapel', 'Well': 'Stepwell'}}
SHARED = {'floor': True, 'faith': 'islam', 'share': .45, 'roles': {'Mosque': 'Church', 'Mosque_Small': 'Chapel', 'Temple': 'Chapel', 'Great_Temple': 'Church', 'Shrine': 'Chapel', 'Well': 'Stepwell'}}
OWN |= {
    'gujarat': dict(SHARED, uses={}, bed=dict(rim='BrickPink', cap='Sandstone', sides=8, high=.42), paving={'main': 'flag', 'street': 'flag', 'lane': 'earth'}),
    'malabar': dict(TEMPLES, uses={}, faith_by={'Kotte': 'buddha'}, bed=dict(rim='Laterite', cap='Laterite', sides=4, high=.36), paving={'main': 'earth', 'street': 'earth', 'lane': 'earth'}),
    'coromandel': dict(TEMPLES, uses={}, bed=dict(rim='Granite', cap='Granite', sides=4, high=.44), paving={'main': 'flag', 'street': 'earth', 'lane': 'earth'}),
    'bengal': dict(SHARED, uses={}, share=.6, faith_by={'Arakan': 'buddha'}, roles_by={'Arakan': {'Temple': 'Church', 'Mosque': 'Chapel', 'Mosque_Small': 'Chapel', 'Shrine': 'Chapel'}}, bed=dict(rim='Brick', cap='Brick', sides=8, high=.32), paving={'main': 'flag', 'street': 'earth', 'lane': 'earth'}),
    'maldives': dict(MUSLIM, uses={}, bed=dict(rim='CoralRag', cap='CoralRag', sides=12, high=.3), paving={'main': 'earth', 'street': 'earth', 'lane': 'earth'}),
}
# Stage 2.67: Africa south of the Sahara. 'elders': neither of the great faiths, but the spirits of the place and those who went before
EARTH = {'main': 'earth', 'street': 'earth', 'lane': 'earth'}
ELDERS = {'floor': True, 'faith': 'elders', 'roles': {'Shrine': 'Church'}}
OWN |= {
    'swahili': dict(MUSLIM, uses={}, bed=dict(rim='CoralRag', cap='Limewash', sides=12, high=.34), paving=EARTH),
    'guinea': dict(MUSLIM, roles={'Mosque': 'Church', 'Mosque_Small': 'Chapel', 'Shrine': 'Church', 'Church': 'Chapel'}, faith_by={'Sapes': 'elders', 'Kru': 'elders'}, uses={}, bed=dict(rim='Mud', cap='Mud', sides=12, high=.26), paving=EARTH),
    'benin': dict(ELDERS, uses={}, bed=dict(rim='RedClay', cap='RedClay', sides=4, high=.3), paving=EARTH),
    'kongo': dict(floor=True, faith='', roles={}, uses={}, bed=dict(rim='Earth', cap='Earth', sides=12, high=.2), paving=EARTH),
    'khoikhoi': dict(ELDERS, uses={}, bed=dict(rim='Fieldstone', cap='Fieldstone', sides=12, high=.2), paving=EARTH),
}
# Stage 2.71: Southeast Asia. The Buddha's image halls stand beside the stupas one goes round; on the coasts of Java, the islands and the Straits Islam is young, and Shiva, Vishnu and the spirits still have their own
BUDDHA = {'floor': True, 'faith': 'buddha', 'roles': {'Temple': 'Church', 'Great_Temple': 'Stupa', 'Pagoda': 'Stupa', 'Monastery': 'Chapel', 'Shrine': 'Chapel', 'Mosque': 'Chapel', 'Mosque_Small': 'Chapel', 'Palace': 'Council', 'Governor': 'Council', 'Strongroom': 'Store'}}
STRAITS = dict(MUSLIM, roles=dict(MUSLIM['roles'], Governor='Council', Strongroom='Store', Temple='Chapel', Shrine='Chapel'))
OLD_WAYS = {'Temple': 'Church', 'Mosque': 'Chapel', 'Mosque_Small': 'Chapel', 'Shrine': 'Church'}
OWN |= {
    'burma': dict(BUDDHA, uses={}, bed=dict(rim='Brick', cap='Brick', sides=8, high=.34), paving={'main': 'flag', 'street': 'earth', 'lane': 'earth'}),
    'siam': dict(BUDDHA, uses={}, bed=dict(rim='Brick', cap='Limewash', sides=8, high=.36), paving={'main': 'flag', 'street': 'earth', 'lane': 'earth'}),
    'vietnam': dict(BUDDHA, uses={}, faith_by={'Champa': 'hindu'}, bed=dict(rim='Brick', cap='Brick', sides=4, high=.32), paving={'main': 'flag', 'street': 'flag', 'lane': 'earth'}),
    'malay': dict(STRAITS, uses={}, bed=dict(rim='Laterite', cap='Laterite', sides=8, high=.28), paving=EARTH),
    'java': dict(STRAITS, uses={}, share=.75, faith_by={'Sunda': 'hindu', 'Majapahit': 'hindu', 'Bali': 'hindu'}, roles_by={k: OLD_WAYS for k in ('Sunda', 'Majapahit', 'Bali')}, bed=dict(rim='Brick', cap='Brick', sides=4, high=.4), paving={'main': 'flag', 'street': 'earth', 'lane': 'earth'}),
    'eastisles': dict(STRAITS, uses={}, faith_by={'Cebu': 'elders', 'Butuan': 'elders'}, roles_by={k: OLD_WAYS for k in ('Cebu', 'Butuan')}, bed=dict(rim='CoralRag', cap='CoralRag', sides=12, high=.26), paving=EARTH),
}
# Stage 2.73: East Asia. The Ming sit on chairs at tables; the others on mats. 'tao': the gods of the land and the sea, kept by Taoists; 'sages': Confucius and his like, in a school; 'kami': the shrines of Japan, beside the temples.
# What one goes round or under, and not into (town_layout.gd GO_ROUND): pagodas, arches, drum towers, a bear's cage, the smallest shrines
ROUND = ('Stupa', 'Arch', 'Torii', 'Drum_Tower', 'Bear_Cage', 'Wayside', 'Ball_Court', 'Altar', 'Wind_Temple', 'Rewe')
FAR = {'Temple': 'Church', 'Pagoda': 'Stupa', 'Great_Pagoda': 'Stupa', 'Shrine': 'Wayside', 'Mosque': 'Chapel', 'Palace': 'Council', 'Customs': 'Guild', 'School': 'Meeting', 'Guest_Hall': 'Meeting', 'Pavilion': 'Meeting'}
OWN |= {
    'ming': dict(floor=False, faith='tao', roles=FAR, uses={}, bed=dict(rim='BrickGrey', cap='Granite', sides=4, high=.36), paving={'main': 'slab', 'street': 'flag', 'lane': 'flag'}),
    'joseon': dict(floor=True, faith='sages', roles=FAR, uses={}, bed=dict(rim='Fieldstone', cap='Granite', sides=8, high=.3), paving=EARTH),
    'japan': dict(floor=True, faith='buddha', faith_of={'Shrine': 'kami'}, roles=dict(FAR, Shrine='Chapel'), uses={}, bed=dict(rim='Fieldstone', cap='Fieldstone', sides=12, high=.26), paving=EARTH),
    'ryukyu': dict(floor=True, faith='tao', roles=FAR, uses={}, bed=dict(rim='CoralRag', cap='CoralRag', sides=8, high=.32), paving={'main': 'flag', 'street': 'earth', 'lane': 'earth'}),
    'ainu': dict(floor=True, faith='elders', roles=FAR, uses={}, bed=dict(rim='Fieldstone', cap='Fieldstone', sides=12, high=.18), paving=EARTH),
}
# Stage 2.74: the Americas. 'sun': the gods of Mexico, of the Maya and of the Incas, with priests of their own, high up on their pyramids (one climbs to them: huts.py pyramid); 'elders': the cemis, the maraca, the spirits of a place
GODS = {'Temple': 'Church', 'Great_Temple': 'Church', 'Lesser_Temple': 'Chapel', 'Shrine': 'Chapel', 'School': 'Meeting', 'Council_House': 'Meeting', 'Palace': 'Meeting', 'Usnu': 'Altar', 'Tower': 'Meeting'}
CAMP = dict(GODS, Mound='')
LIVED = ('Hare_Paenga', 'Hare_Small', 'Fale_A', 'Fale_B', 'Chickee', 'Hae_Paepae', 'Kawi', 'Toldo', 'Elder_Toldo', 'Estera', 'Windbreak', 'Tujupar')
OWN |= {
    'mexico': dict(floor=True, faith='sun', roles=GODS, uses={}, bed=dict(rim='Rubble', cap='Stucco', sides=4, high=.34), paving=dict(EARTH, main='flag')),
    'maya': dict(floor=True, faith='sun', roles=GODS, uses={}, bed=dict(rim='CoralRag', cap='CoralRag', sides=12, high=.3), paving=dict(EARTH, main='flag')),
    'andes': dict(floor=True, faith='sun', roles=GODS, uses={}, bed=dict(rim='Fieldstone', cap='Fieldstone', sides=4, high=.32), paving=dict(EARTH, main='flag')),
    'manteno': dict(floor=True, faith='sun', roles=GODS, uses={}, bed=dict(rim='Fieldstone', cap='Fieldstone', sides=8, high=.26), paving=EARTH),
    'taino': dict(floor=True, faith='elders', roles=CAMP, uses={}, bed=dict(rim='Earth', cap='Earth', sides=12, high=.05), paving=EARTH),
    'tierrafirme': dict(floor=True, faith='elders', roles=CAMP, uses={}, bed=dict(rim='Earth', cap='Earth', sides=12, high=.05), paving=EARTH),
    'brazil': dict(floor=True, faith='elders', roles=CAMP, uses={}, bed=dict(rim='Earth', cap='Earth', sides=12, high=.05), paving=EARTH),
    'chango': dict(floor=True, faith='elders', roles=CAMP, uses={}, bed=dict(rim='Earth', cap='Earth', sides=12, high=.05), paving=EARTH),
    'mapuche': dict(floor=True, faith='elders', roles=dict(CAMP, Temple='Rewe'), uses={}, bed=dict(rim='Earth', cap='Earth', sides=12, high=.05), paving=EARTH),
    'patagonia': dict(floor=True, faith='elders', roles=CAMP, uses={}, bed=dict(rim='Earth', cap='Earth', sides=12, high=.05), paving=EARTH),
}
# Stages 2.77 to 2.79: North America and the Pacific. A marae, an ahu, a heiau, a row of latte lie under the open sky: one goes up to them and round them (Altar), and the ground where the drums are beaten likewise (Ball_Court)
_BED = dict(rim='Earth', cap='Earth', sides=12, high=.05)
def _new(bed=_BED, **r): return dict(floor=True, faith='elders', roles=dict(CAMP, Dance_Circle='Ball_Court', Dance_Ground='Ball_Court', Tomb='Altar', Great_Yam_House='Granary', Field_Watch='Rack', **r), uses={}, bed=bed, paving=EARTH)
_CORAL = dict(rim='CoralRag', cap='CoralRag', sides=12, high=.16); _BLACK = dict(rim='Basalt', cap='Basalt', sides=12, high=.18)
_SKY = dict(Temple='Altar', Great_Temple='Altar', Shrine='Altar')
OWN |= {
    'algonquian': _new(), 'florida': _new(), 'chumash': dict(_new(), roles=dict(_new()['roles'], Bath='Altar')), 'nwcoast': dict(_new(), roles_by={'Haida': dict(_new()['roles'], Temple='Rewe')}),
    'iroquois': dict(_new(), roles=dict(_new()['roles'], Temple='Bath')),
    'tonga': _new(_CORAL), 'fiji': _new(), 'polynesia': dict(_new(_CORAL), roles=dict(_new()['roles'], **_SKY)), 'hawaii': dict(_new(_BLACK), roles=dict(_new()['roles'], **_SKY)),
    'rapanui': dict(_new(_BLACK), roles=dict(_new()['roles'], **_SKY)), 'maori': dict(_new(), roles=dict(_new()['roles'], **_SKY)),
    'micronesia': dict(_new(_BLACK), roles=dict(_new()['roles'], **_SKY)), 'melanesia': dict(_new(), roles=dict(_new()['roles'], **_SKY)),
}
STREETS = {'bridge': {'paving': 'slab', 'gutter': False, 'order': 0, 'lamps': 0.0, 'front': False}}
TRADES = {'residential': 'residential'}


WILD = False


def do(key):
    global WILD; WILD = OWN.get(key, {}).get('roles', {}).get('Mound') == ''
    D = J('town_kits', key + '.json'); src = glb(os.path.join(G, 'assets', 'towns', 'cultures', key + '.glb')); ib = J('kits', 'iberia.json'); im = J('kits', 'iberia_models.json')['pieces']; B = {}; sea = {}; more = []; tot = [0, 0]
    for n, m in D['buildings'].items():
        if m['type'] == 'gate' and m['group'] == 'defence' or m['type'] == 'tower' and m['group'] == 'defence': continue                                                                  # (the town's wall has its own: town_walls.gd)
        m = {k: v for k, v in m.items() if k not in ('tris', 'box', 'enter', 'zones')}; parts = [src.get('%s_L%d' % (n, k), []) for k in range(len(m['levels']))]; roof = src.get(n + '_Roof', []); door = src.get(n + '_Door', [])
        while '%s_L%d' % (n, len(parts)) in src: parts.append(src['%s_L%d' % (n, len(parts))])
        back = m['size'][1] / 2 + m['front']
        if m['role'] == 'Stupa' or OWN.get(key, {}).get('roles', {}).get(m['role'], m['role']) in ROUND[1:] or OWN.get(key, {}).get('roles') is FAR and m['role'] in ('Pagoda', 'Great_Pagoda') or key == 'japan' and m['role'] == 'Pagoda' or n.endswith(('_Hare_Moa', '_Manavai', '_Tupa', '_Rua_Kumara')): m.pop('solid', None); m['inner'] = [-.8, m['front'] - 1.4, .8, m['front'] - .3]; m['door'] = [0, 1, 2]; m['levels'] = [.02]          # (Stage 2.65: one goes round it, not into it)
        if not isinstance(m.get('solid', []), list): m.pop('solid')
        if m['role'] == 'Fountain': m.pop('solid', None); m['inner'] = [-.5, m['front'] - .9, .5, m['front'] - .3]; m['door'] = m['door'] or [0, 1, 2]; m['levels'] = [.02]          # (Stage 2.64: one stands before it)
        if back > .02: m['porch'] = round(back, 3)
        low = np.concatenate([t for _, t, _, _ in parts[0]]); f = feet(m, low)
        if not f and m.get('round'): f = [[-round(m['round'], 2), -round(m['round'], 2), round(m['round'], 2), round(m['round'], 2)]]          # (Stage 2.77: a bin on posts: the ground had been cut away under it as wide as under a great round house)
        if f: m['feet'] = f if m['role'] != 'Kraal' else [[-4.5, -4.5, 4.5, 4.5]]          # (Stage 2.67: a ring of thorn has no foundations; the ground is cut away only under its floor)
        m['wins'] = windows(m, parts); m['sign'] = sign(m, [(mt, t) for l in parts + [roof] for mt, t, _, _ in l]); m['party'] = m['size'][0] < 9.6 and m['group'] in ('residential', 'commercial', 'fishery', 'industrial') and not m.get('open')
        if not door:
            m['doorless'] = True
            if D['buildings'][n].get('enter') and (m['group'] in ('commercial', 'industrial') or n.endswith('_Tent') or n.split('_', 1)[1].startswith(LIVED)): m['open_front'] = True          # (Stage 2.64: a shop of the bazaar, a smithy: open to the street, and somebody's all the same)
        if m.get('open_front') and n.split('_', 1)[1].startswith(LIVED): m['lived'] = True          # (Stage 2.74: a roof of hides, a lean-to: open before, and a family's home)
        if len(parts) > len(m['levels']): m['over'] = len(parts) - len(m['levels'])                                    # (storeys one cannot go up to)
        if n.endswith(('_Wigwam_Cone', '_Mamateek')): m['round'] = 1.95
        if n.endswith('_Kawi'): m['round'] = 1.8          # (a cone of trunks: one bed, across from the way in)
        if (m.get('round', 0) > 6 or m.get('round') and .2 < m['levels'][0] < .7 and key in ('melanesia', 'tonga')) and 'ramps' not in m: m['ramps'] = [[0, .3, m['front'] - .3, .02, m['front'] + .75, m['levels'][0] + .01]]          # (Stage 2.74: in at the low door of a great round house)
        B[n] = m; me, a, b = light(parts + [roof, door]); ft = foot(m, parts) if m['role'] != 'Kraal' else Mesh(); more.append((n + '_Foot', ft)); sea['Sea_' + n] = me
        for q, v in ft.t.items(): x = me.t.setdefault(q, ([], [], [])); [x[i].extend(v[i]) for i in range(3)]
        for e, v in sides(m, parts).items():
            more.append(('%s_Side%s' % (n, e), v)); sm = Mesh(); keep = {k_: q for k_, q in v.t.items() if any(g in k_ for g in GLASS) or k_ in ('Wood', 'Trim', 'TrimWhite')}; sm.t = {k_: tuple(list(x) for x in q) for k_, q in keep.items()}; sea['Sea_%s_Side%s' % (n, e)] = sm
        tot[0] += a; tot[1] += b
    K = {'_doc': 'Stage 2.52: written by tools/towns/kits/walk_kit.py. The culture\'s own houses; the small pieces of the street (signs, infill, crane) are Iberia\'s, and what stands about comes from data/town_things.',
         'nations': D['nations'], 'models': D['model'], 'meta': 'res://data/kits/%s_models.json' % key, 'piece_models': ib['models'], 'more': 'res://assets/towns/cultures/%s_walk.glb' % key, 'font': ib['font'], 'uses': {'crane': ['quay_crane'], 'nets': ['net_rack'], 'baskets': ['fish_baskets'], 'jars': ['jars_group']},
         'streets': {**ib['streets'], **STREETS}, 'zones': {z: {'colour': ib['zones'][z]['colour'], 'over': ib['zones'][z].get('over', '')} for z in ib['zones']}, 'signs': {**ib['signs'], 'Cathedral': ib['signs']['Church'], 'Basilica': ib['signs']['Church'], 'Arsenal': ib['signs']['Shipyard'], 'Store': None, 'Foundry': ib['signs'].get('smith')}}
    own = OWN.get(key, {})
    if own:
        bed, box_ = tree_bed(**own['bed']); more.append(('tree_bed', bed)); im = dict(im, tree_bed=dict(im['tree_bed'], boxes=box_)); K['own_pieces'] = ['tree_bed']; K.update({k: own[k] for k in ('floor', 'faith', 'roles', 'faith_by', 'roles_by', 'share', 'faith_of') if k in own}); K['uses'] = dict(K['uses'], **own.get('uses', {}))
        K['streets'] = {k: dict(v, paving=own['paving'].get(k, v['paving']), **({'gutter': False} if own['paving'].get(k) in ('earth', 'sand') else {})) for k, v in K['streets'].items()}
        if own.get('faith') in ('islam', 'hindu'): K['signs'].update(Church=None, Chapel=None, Cathedral=None, Basilica=None, Tavern=['L', 'red', 'jug'], Hospital=['XL', 'blue', 'mortar'])
    K['signs'] = {k: v for k, v in K['signs'].items() if v}
    json.dump(K, open(os.path.join(G, 'data', 'kits', key + '.json'), 'w', encoding='utf8'), ensure_ascii=False, indent=1)
    with open(os.path.join(G, 'data', 'kits', key + '_models.json'), 'w', encoding='utf8') as f: f.write('{"_doc":"walk_kit.py",\n"buildings":{\n' + ',\n'.join('%s:%s' % (json.dumps(k), json.dumps(v, separators=(',', ':'), ensure_ascii=False)) for k, v in B.items()) + '\n},\n"pieces":' + json.dumps(im, separators=(',', ':')) + '}\n')
    write_glb(os.path.join(G, 'assets', 'towns', 'cultures', key + '_walk.glb'), {'more': more})
    write_glb(os.path.join(G, 'assets', 'towns', 'sea_%s.glb' % key), {'sea': list(sea.items())}, 'cultures/textures/')
    print('%-10s %d buildings; for the sea %d of %d triangles, %d kB' % (key, len(B), tot[1], tot[0], os.path.getsize(os.path.join(G, 'assets', 'towns', 'sea_%s.glb' % key)) // 1024))
    for n, m in B.items(): print('   %-26s porch %.2f %s wins %s sign %s' % (n, m.get('porch', 0), 'feet %d' % len(m['feet']) if 'feet' in m else '', [len(w) for w in m['wins']], m['sign']))


if __name__ == '__main__':
    for k in sys.argv[1:]: do(k)
