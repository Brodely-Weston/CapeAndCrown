"""Stage 1.94: what the detailed ships and guns are made with (build_ship_hd.py, build_ship_guns.py).

HB      a mesh builder in which every corner of every face has its own normal and texture position, so edges are crisp
        where they should be and round where they should be; faces turn themselves to face along their normals.
Trim    the "trim sheet": ONE texture for all of a ship's timber. It is 32 long strips, each a run of planking 5 m long and one
        plank high; every plank that is modelled takes a strip to itself. So a seam in the picture always lies on a seam in
        the model, nothing is stretched or cut across, and a whole hull is drawn with a single material.
"""
import bpy, math
import numpy as np
from mathutils import Vector, Matrix
from tw_common import normal_from_height, save_png


def V(*a): return Vector(a)


class HB:
    def __init__(s, trim=None): s.p, s.f, s.n, s.uv, s.m, s.key, s.trim, s.M = [], [], [], [], [], {}, trim, None

    def vert(s, p):
        k = (round(p[0], 4), round(p[1], 4), round(p[2], 4)); i = s.key.get(k)
        if i is None: i = s.key[k] = len(s.p); s.p.append(k)
        return i

    def face(s, pts, ns, uvs, m=0):
        pts = [Vector(p) for p in pts]; ns = [Vector(ns)] * len(pts) if isinstance(ns[0], (int, float)) else [Vector(n) for n in ns]
        if s.M is not None: R = s.M.to_3x3(); pts = [s.M @ p for p in pts]; ns = [R @ n for n in ns]
        ids = [s.vert(p) for p in pts]; keep = [i for i in range(len(ids)) if ids[i] != ids[i - 1]]
        if len(keep) < 3 or len(set(ids[i] for i in keep)) < 3: return
        ids = [ids[i] for i in keep]; pts = [pts[i] for i in keep]; ns = [ns[i] for i in keep]; uvs = [uvs[i] for i in keep]
        c = Vector((0, 0, 0))
        for i in range(1, len(pts) - 1): c += (pts[i] - pts[0]).cross(pts[i + 1] - pts[0])
        if c.length < 1e-9: return
        if c.dot(sum(ns, Vector((0, 0, 0)))) < 0: ids.reverse(); ns.reverse(); uvs.reverse()
        s.f.append(ids); s.n.append([n.normalized() if n.length > 1e-6 else Vector((0, 0, 1)) for n in ns]); s.uv.append(uvs); s.m.append(m)

    def grid(s, P, N, U, m=0):
        for i in range(len(P) - 1):
            for j in range(len(P[0]) - 1):
                q = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)); s.face([P[a][b] for a, b in q], [N[a][b] for a, b in q], [U[a][b] for a, b in q], m)

    # ---- timber: everything takes a strip of the trim sheet, its length along the strip
    def box(s, c, size, kind='timber', rot=(0, 0, 0), bev=.012, seed=0, m=0, R=None):
        """A baulk of wood with its edges taken off. The grain runs along its longest side."""
        R = R or (Matrix.Rotation(rot[2], 3, 'Z') @ Matrix.Rotation(rot[1], 3, 'Y') @ Matrix.Rotation(rot[0], 3, 'X')); c = Vector(c); h = [x / 2 for x in size]
        b = min(bev, min(h) * .45); long = max(range(3), key=lambda i: size[i]); u0 = (seed * .37 + c.x * .13 + c.y * .21) % 1
        def uv(p, ax):
            if s.trim is None or m: return (p[(ax + 1) % 3] * .5, p[(ax + 2) % 3] * .5)
            o = [i for i in range(3) if i != ax]; a = long if long in o else o[0]; w = o[0] if o[1] == a else o[1]
            return s.trim.uv(kind, seed + ax, u0 + p[a] / s.trim.U, .5 + .86 * p[w] / max(size[w], .155))
        for ax in range(3):
            a, e = (ax + 1) % 3, (ax + 2) % 3
            for sg in (-1, 1):
                n = [0, 0, 0]; n[ax] = sg; q = []
                for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)): p = [0, 0, 0]; p[ax] = sg * h[ax]; p[a] = x * (h[a] - b); p[e] = y * (h[e] - b); q.append(p)
                s.face([c + R @ Vector(p) for p in q], R @ Vector(n), [uv(p, ax) for p in q], m)
        if b < .004: return
        for ax in range(3):                         # the twelve taken-off edges (the corners are left: nobody sees them)
            a, e = (ax + 1) % 3, (ax + 2) % 3
            for sa in (-1, 1):
                for se in (-1, 1):
                    q = []
                    for l, k in ((-1, 0), (1, 0), (1, 1), (-1, 1)): p = [0, 0, 0]; p[ax] = l * (h[ax] - b); p[a] = sa * (h[a] - (b if k else 0)); p[e] = se * (h[e] - (0 if k else b)); q.append(p)
                    n = [0, 0, 0]; n[a] = sa; n[e] = se; s.face([c + R @ Vector(p) for p in q], R @ Vector(n), [uv(p, e) for p in q], m)

    def beam(s, a, b, w, h, kind='timber', up=(0, 0, 1), bev=.012, seed=0, m=0):
        """A baulk from a to b, w wide and h deep."""
        a, b = Vector(a), Vector(b); y = (b - a).normalized(); x = y.cross(Vector(up)); x = x.normalized() if x.length > 1e-4 else Vector((1, 0, 0)); z = x.cross(y)
        s.box((a + b) / 2, (w, (b - a).length, h), kind, bev=bev, seed=seed, m=m, R=Matrix((x, y, z)).transposed())

    def sweep(s, path, prof, kind='timber', side=None, seed=0, m=0, caps=True, u0=0.0, sc=None):
        """A moulding: the outline prof [(across, up)] drawn along a path. side: the way "across" points (a vector, or one for each point)."""
        path = [Vector(p) for p in path]; n = len(path); k = len(prof); dist = 0.0; rings, fr, us = [], [], []
        for i, p in enumerate(path):
            t = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized(); sd = Vector(side[i] if isinstance(side, list) else (side or (1, 0, 0))); sd = (sd - t * sd.dot(t)).normalized(); up = sd.cross(t)
            if (fr[-1][1].dot(up) < 0 if sc and fr else up.z < 0 or (abs(up.z) < 1e-3 and up.y < 0)): up = -up          # (sc: its size at every point; and then it may bend back over itself)
            if i: dist += (p - path[i - 1]).length
            us.append(dist); fr.append((sd, up)); rings.append([p + (sd * a + up * b) * (sc[i] if sc else 1) for a, b in prof])
        area = sum(prof[j][0] * prof[(j + 1) % k][1] - prof[(j + 1) % k][0] * prof[j][1] for j in range(k)); sg = 1 if area > 0 else -1
        per = [math.dist(prof[j], prof[(j + 1) % k]) for j in range(k)]
        for j in range(k):
            j2 = (j + 1) % k; dx, dy = prof[j2][0] - prof[j][0], prof[j2][1] - prof[j][1]; nx, ny = dy * sg, -dx * sg; w = min(.43, per[j] / .155 * .43)
            for i in range(n - 1):
                na, nb = fr[i][0] * nx + fr[i][1] * ny, fr[i + 1][0] * nx + fr[i + 1][1] * ny
                if s.trim is None or m: uv = [(0, us[i]), (0, us[i + 1]), (1, us[i + 1]), (1, us[i])]
                else: uv = [s.trim.uv(kind, seed + j, u0 + us[q] / s.trim.U, .5 + e * w) for q, e in ((i, -1), (i + 1, -1), (i + 1, 1), (i, 1))]
                s.face([rings[i][j], rings[i + 1][j], rings[i + 1][j2], rings[i][j2]], [na, nb, nb, na], uv, m)
        if caps:
            for i, d in ((0, path[0] - path[1]), (n - 1, path[-1] - path[-2])):
                s.face(rings[i], d.normalized(), [s.trim.uv('end', 0, .1 + a, .5 + b * 2) if s.trim and not m else (a, b) for a, b in prof], m)

    def cyl(s, a, b, r0, r1=None, kind=None, seg=10, m=0, caps=True, seed=0, tile=1.0, turns=1):
        """Round timber (kind) or a plain rod (m)."""
        a, b = Vector(a), Vector(b); r1 = r0 if r1 is None else r1; d = b - a; L = d.length; d.normalize(); x = d.cross(Vector((0, 0, 1)) if abs(d.z) < .95 else Vector((1, 0, 0))).normalized(); y = d.cross(x)
        ring = [x * math.cos(i * math.tau / seg) + y * math.sin(i * math.tau / seg) for i in range(seg)]
        for i in range(seg):
            p, q = ring[i], ring[(i + 1) % seg]; f = [(i / seg * turns, 0), ((i + 1) / seg * turns, 0), ((i + 1) / seg * turns, L / tile), (i / seg * turns, L / tile)]
            if kind: k = i % 4 / 4; f = [s.trim.uv(kind, seed + i // 4, seed * .31, .1 + .8 * k), s.trim.uv(kind, seed + i // 4, seed * .31, .1 + .8 * (k + .25)), s.trim.uv(kind, seed + i // 4, seed * .31 + L / s.trim.U, .1 + .8 * (k + .25)), s.trim.uv(kind, seed + i // 4, seed * .31 + L / s.trim.U, .1 + .8 * k)]
            s.face([a + p * r0, a + q * r0, b + q * r1, b + p * r1], [p, q, q, p], f, m)
        if caps:
            for c, r, n in ((a, r0, -d), (b, r1, d)):
                if r > .004: s.face([c + p * r for p in ring], n, [s.trim.uv('end', 0, .1 + .1 * math.cos(i * math.tau / seg), .5 + .4 * math.sin(i * math.tau / seg)) if kind else (0, 0) for i in range(seg)], m)

    def lathe(s, prof, c=(0, 0, 0), axis=(0, 0, 1), seg=16, m=0, kind=None, seed=0, hard=.6, sc=1.0):
        """prof [(radius, along)] turned round an axis; corners sharper than `hard` radians stay sharp."""
        c, d = Vector(c), Vector(axis).normalized(); x = d.cross(Vector((0, 0, 1)) if abs(d.z) < .95 else Vector((1, 0, 0))).normalized(); y = d.cross(x); n = len(prof); segn = []
        for k in range(n - 1): dr, dz = prof[k + 1][0] - prof[k][0], prof[k + 1][1] - prof[k][1]; l = math.hypot(dr, dz) or 1; segn.append((dz / l, -dr / l))
        def nrm(k, v):                              # the normal at point v as seen from segment k
            o = k - 1 if v == k else k + 1
            if o < 0 or o >= n - 1: return segn[k]
            a, b = segn[k], segn[o]; dot = max(-1, min(1, a[0] * b[0] + a[1] * b[1]))
            return a if math.acos(dot) > hard else ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        dirs = [x * math.cos(i * math.tau / seg) + y * math.sin(i * math.tau / seg) for i in range(seg)]
        for k in range(n - 1):
            na, nb = nrm(k, k), nrm(k, k + 1)
            for i in range(seg):
                p, q = dirs[i], dirs[(i + 1) % seg]; r0, z0 = prof[k]; r1, z1 = prof[k + 1]
                uv = [(i / seg, z0), ((i + 1) / seg, z0), ((i + 1) / seg, z1), (i / seg, z1)]
                if kind: uv = [s.trim.uv(kind, seed + i, seed * .3 + z / s.trim.U, v) for z, v in ((z0, .04), (z0, .96), (z1, .96), (z1, .04))]          # (a stave to every side)
                s.face([c + (p * r0 + d * z0) * sc, c + (q * r0 + d * z0) * sc, c + (q * r1 + d * z1) * sc, c + (p * r1 + d * z1) * sc], [p * na[0] + d * na[1], q * na[0] + d * na[1], q * nb[0] + d * nb[1], p * nb[0] + d * nb[1]], uv, m)

    def tube(s, path, r, seg=8, m=0, caps=True, closed=False, tile=1.0):
        path = [Vector(p) for p in path]; n = len(path); R = []; L = 0.0; ls = []
        for i, p in enumerate(path):
            t = (path[(i + 1) % n if closed else min(i + 1, n - 1)] - path[i - 1 if closed else max(i - 1, 0)]).normalized(); x = t.cross(Vector((0, 0, 1)) if abs(t.z) < .9 else Vector((1, 0, 0))).normalized(); y = t.cross(x); rr = r[i] if isinstance(r, (list, tuple)) else r
            if i: L += (p - path[i - 1]).length
            ls.append(L); R.append([(p + (x * math.cos(j * math.tau / seg) + y * math.sin(j * math.tau / seg)) * rr, x * math.cos(j * math.tau / seg) + y * math.sin(j * math.tau / seg)) for j in range(seg)])
        for i in range(n if closed else n - 1):
            i2 = (i + 1) % n
            for j in range(seg): j2 = (j + 1) % seg; q = [R[i][j], R[i2][j], R[i2][j2], R[i][j2]]; s.face([a for a, _ in q], [b for _, b in q], [(j / seg, ls[i] / tile), (j / seg, ls[i2] / tile), ((j + 1) / seg, ls[i2] / tile), ((j + 1) / seg, ls[i] / tile)], m)
        if caps and not closed:
            for i, d in ((0, path[0] - path[1]), (n - 1, path[-1] - path[-2])): s.face([a for a, _ in R[i]], d.normalized(), [(0, 0)] * seg, m)

    def ring(s, c, R_, r, axis=(0, 0, 1), seg=12, rs=6, m=0, arc=math.tau, x0=None):
        d = Vector(axis).normalized(); x = Vector(x0).normalized() if x0 else d.cross(Vector((0, 0, 1)) if abs(d.z) < .95 else Vector((1, 0, 0))).normalized(); y = d.cross(x); full = arc >= math.tau - 1e-6
        s.tube([Vector(c) + (x * math.cos(i / seg * arc) + y * math.sin(i / seg * arc)) * R_ for i in range(seg if full else seg + 1)], r, rs, m, closed=full)

    def plate(s, outline, w, c=(0, 0, 0), along=(1, 0, 0), up=(0, 0, 1), kind='timber', seed=0, m=0):
        """A board sawn to an outline [(along, up)] (any shape without holes), w thick."""
        c, a, u = Vector(c), Vector(along).normalized(), Vector(up).normalized(); n = a.cross(u); k = len(outline); from mathutils.geometry import tessellate_polygon as tess
        ar = sum(outline[j][0] * outline[(j + 1) % k][1] - outline[(j + 1) % k][0] * outline[j][1] for j in range(k)); sg = 1 if ar > 0 else -1; P = [a * p[0] + u * p[1] for p in outline]; lo = min(p[1] for p in outline); hi = max(p[1] for p in outline)
        def uv(p): return s.trim.uv(kind, seed, p[0] / s.trim.U + seed * .27, .06 + .88 * (p[1] - lo) / (hi - lo)) if s.trim and not m else (p[0] * .5, p[1] * .5)
        for tri in tess([[Vector((p[0], p[1], 0)) for p in outline]]):
            for q in (-1, 1): s.face([c + P[i] + n * q * w / 2 for i in tri], n * q, [uv(outline[i]) for i in tri], m)
        for j in range(k):
            j2 = (j + 1) % k; d = P[j2] - P[j]; nn = d.cross(n) * sg; l = d.length
            s.face([c + P[j] - n * w / 2, c + P[j2] - n * w / 2, c + P[j2] + n * w / 2, c + P[j] + n * w / 2], nn, [s.trim.uv(kind, seed + 1, x / s.trim.U, y) for x, y in ((0, .2), (l, .2), (l, .8), (0, .8))] if s.trim and not m else [(0, 0), (l, 0), (l, w), (0, w)], m)

    def build(s, name, mats, parent=None, loc=None):
        me = bpy.data.meshes.new(name); me.from_pydata(s.p, [], s.f); uvl = me.uv_layers.new(name='UVMap'); used = sorted(set(s.m)); ix = {m: i for i, m in enumerate(used)}
        for m in used: me.materials.append(mats[m])
        me.polygons.foreach_set('material_index', [ix[m] for m in s.m]); me.polygons.foreach_set('use_smooth', [True] * len(s.f)); uvl.data.foreach_set('uv', [x for f in s.uv for u in f for x in u])
        me.update(); me.normals_split_custom_set([tuple(n) for f in s.n for n in f]); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        if parent: ob.parent = parent
        if loc is not None: ob.location = tuple(loc)
        return ob

    def tris(s): return sum(len(f) - 2 for f in s.f)


# ============================================================================ textures
def noise2(h, w, cy, cx, seed, octaves=3, keep=.5):
    """Soft noise that tiles both ways, with its own grain across (cy cells) and along (cx cells)."""
    r = np.random.default_rng(seed); out = np.zeros((h, w)); amp, tot = 1.0, 0.0
    def ax(n, c): x = np.arange(n) * c / n; i = np.floor(x).astype(int); f = x - i; return i % c, (i + 1) % c, f * f * (3 - 2 * f)
    for o in range(octaves):
        a, b = min(h, cy * 2 ** o), min(w, cx * 2 ** o); g = r.random((a, b)); y0, y1, fy = ax(h, a); x0, x1, fx = ax(w, b); fy = fy[:, None]
        out += amp * ((g[y0][:, x0] * (1 - fx) + g[y0][:, x1] * fx) * (1 - fy) + (g[y1][:, x0] * (1 - fx) + g[y1][:, x1] * fx) * fy); tot += amp; amp *= keep
    return out / tot


def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


class Trim:
    """The sheet. palette: {strip name: (r, g, b) as seen}. LAYOUT: what the 32 strips are."""
    S, RH, U = 2048, 64, 5.0
    LAYOUT = [('bottom', 2), ('tar', 4), ('timber', 4), ('oak', 6), ('paint', 3), ('deck', 6), ('light', 2), ('raw', 1), ('char', 1), ('end', 1), ('iron', 1), ('dark', 1)]
    PALETTE = dict(bottom=(.52, .47, .38), tar=(.27, .20, .15), timber=(.36, .245, .155), oak=(.60, .42, .255), paint=(.15, .27, .43), deck=(.60, .47, .32), light=(.58, .425, .265), raw=(.70, .53, .32), char=(.13, .10, .085), end=(.52, .37, .23), iron=(.20, .20, .22), dark=(.05, .04, .035))

    def __init__(s, palette=None, name='ship_timber', seed=5):
        s.pal = dict(s.PALETTE, **(palette or {})); s.rows = {}; k = 0; lay = dict(s.LAYOUT)
        if 'paint2' in s.pal: lay.update(tar=3, paint=2); lay = dict([q for q in lay.items() if q[0] != 'deck'][:5] + [('paint2', 2), ('deck', 6)] + [q for q in lay.items() if q[0] in ('light', 'raw', 'char', 'end', 'iron', 'dark')])          # (a second colour, for whitewashed upperworks)
        if 'red' in s.pal: lay.update(oak=5, red=1)          # (one strip of a third colour)
        for nm, n in lay.items(): s.rows[nm] = list(range(k, k + n)); k += n
        s.name, s.seed = name, seed

    def uv(s, kind, pick, u, v):
        """u: along the plank in sheets of 5 m; v: 0..1 across it. pick: which of the strips of this kind."""
        r = s.rows[kind]; k = r[int(pick) % len(r)]; e = 1.5 / s.RH; return (u, 1 - (k + e + (1 - 2 * e) * (1 - min(1, max(0, v)))) * s.RH / s.S)

    def paint(s):
        S, RH = s.S, s.RH; a = np.zeros((S, S, 3)); h = np.ones((S, S)) * .5; rng = np.random.default_rng(s.seed); x = np.arange(S)[None, :]; y = ((np.arange(RH) + .5) / RH)[:, None]
        fine = noise2(S, S, 1024, 20, 1, 2); long = noise2(S, S, 256, 7, 2, 3); cloud = noise2(S, S, 64, 10, 3, 3); warp = noise2(S, S, 96, 6, 4, 2)
        for nm, rows in s.rows.items():
            base = np.array(s.pal[nm])
            for q, k in enumerate(rows):
                yy = slice(k * RH, (k + 1) * RH); f, l, c, w = fine[yy], long[yy], cloud[yy], warp[yy]; col = np.ones((RH, S, 3)) * base; ht = np.ones((RH, S)) * .5
                if nm in ('iron', 'dark'):
                    col *= (1 + (.25 if nm == 'iron' else .05) * (c - .5))[..., None]; a[yy] = col; h[yy] = ht + c * .1; continue
                if nm == 'end':
                    u = (x % 128) / 128 - .5; d = np.hypot(u * 2, (y - .5) * 2 + .35); col *= (1 + .10 * np.sin(d * 34 + w * 3) + .12 * (c - .5))[..., None]; a[yy] = col; h[yy] = ht; continue
                k1 = {'paint': .35, 'paint2': .35, 'red': .35, 'tar': .7, 'bottom': .5, 'char': 1.6, 'raw': 1.5}.get(nm, 1.0)
                # the figure of the wood: long soft streaks, and a few darker lines that wander along the plank
                g = 1 + k1 * (.20 * (l - .5) + .13 * (f - .5) + .10 * (c - .5)); lines = np.abs(((y * (3.2 + q % 3) + w * 1.6 + q * .37) % 1) - .5) * 2; g -= k1 * .075 * ss(.80, 1, lines); ht = ht + (f - .5) * .10 * k1 - .05 * k1 * ss(.80, 1, lines)
                butts = [] if nm in ('timber', 'raw', 'char', 'light') else ([int(rng.uniform(.1, .9) * S)] if nm != 'deck' else [int(S * (b + rng.uniform(-.05, .05))) for b in (.18, .68)])
                tone = np.ones((1, S))
                for i, b in enumerate(butts): tone = np.where((x >= b) & (x < (butts[i + 1] if i + 1 < len(butts) else S + 1)), 1 + rng.uniform(-.05, .05), tone)
                tone = tone * (1 + rng.uniform(-.045, .045)); col = col * (g * tone)[..., None]
                if nm == 'deck': col *= np.array([1, 1 + .015 * (q - 2.5) / 3, 1 + .05 * (q - 2.5) / 3])
                if nm in ('raw', 'char'):
                    a[yy] = col; h[yy] = ht + (f - .5) * .4; continue
                if nm in ('paint', 'paint2', 'red'): col = col * (1 - .10 * ss(.62, .75, c)[..., None]) + .05 * ss(.70, .80, l)[..., None] * np.array([.6, .5, .4])          # (brushed on, rubbed in places)
                # the plank's edges: a soft shadow into the seam, a little light along the top
                e = np.minimum(y, 1 - y); wd = .085 if nm != 'timber' else .05; dk = {'deck': .40, 'timber': .22, 'light': .35}.get(nm, .42); col *= (1 - dk * (1 - ss(0, wd, e)))[..., None]; col *= (1 + .07 * ss(.055, .10, y) * (1 - ss(.10, .22, y)))[..., None]; ht = ht - .5 * (1 - ss(0, wd * .9, e))
                for b in butts:
                    d = np.abs(((x - b + S / 2) % S) - S / 2); col *= (1 - .45 * (1 - ss(.6, 2.6, d)))[..., None]; ht = ht - .4 * (1 - ss(.6, 2.6, d))
                    for sg in (-1, 1): s._peg(col, ht, x, (b + sg * 13) % S, (.27, .73), nm)
                if nm in ('oak', 'tar', 'deck', 'bottom', 'paint', 'paint2', 'red'):
                    step = S / 8                                        # trenails where the frames or beams lie behind
                    for i in range(8): s._peg(col, ht, x, int((i + .5) * step + (q % 2) * 3), ((.30,) if (i + q) % 2 else (.70,)), nm)
                a[yy] = col; h[yy] = ht
        return save_png(s.name, a), save_png(s.name + '_n', normal_from_height(h, 2.2), colorspace='Non-Color')

    def _peg(s, col, ht, x, at, vs, nm):
        RH, S = s.RH, s.S; dx = ((x - at + S / 2) % S) - S / 2; yy = np.arange(RH)[:, None]
        for v in vs:
            d = np.hypot(dx, yy - v * RH); m = 1 - ss(2.6, 3.8, d); rim = ss(2.2, 3.2, d) * (1 - ss(3.6, 5.0, d)); k = .13 if nm in ('tar', 'paint') else .20
            col *= (1 - k * m - .16 * rim)[..., None]; ht -= .18 * rim


def spar_tex(name='spar_pine', base=(.60, .45, .28), n=512):
    """Round pine for masts and yards: runs up the picture, tiles both ways."""
    f = noise2(n, n, 6, 128, 31, 3).copy(); l = noise2(n, n, 3, 24, 32, 3); a = np.ones((n, n, 3)) * np.array(base) * (1 + .16 * (f - .5) + .18 * (l - .5))[..., None]; x = np.arange(n)[None, :] / n; w = noise2(n, n, 4, 4, 33, 2)
    ln = np.abs(((x * 9 + w * .9) % 1) - .5) * 2; a *= (1 - .10 * ss(.86, 1, ln))[..., None]; return save_png(name, a), save_png(name + '_n', normal_from_height(f * .25 - .15 * ss(.86, 1, ln), 1.6), colorspace='Non-Color')


def _george(a, x, Y, A, soft, weave, xx, cloths, red):
    """The plain red cross of St George, sewn on in long strips."""
    X = x - .5; w = A * .13; d = np.maximum(np.minimum(w - np.abs(X), A - np.abs(Y)), np.minimum(w - np.abs(Y), A - np.abs(X))); m = ss(-.0006, .0006, d)[..., None]; edge = (1 - ss(.0006, .0014, np.abs(d - .004))) * .14
    return a * (1 - m) + np.array(red) * (1 + .05 * (soft - .5) + .05 * (weave - .5) - .10 * (1 - ss(.0016, .0032, np.abs(((xx * cloths + .5) % 1 - .5) / cloths))) - edge)[..., None] * m


def sail_tex(name, cross='christ', n=1024, cloths=11, base=(.90, .855, .755), red=(.60, .07, .08)):
    """A linen square sail: cloths sewn edge to edge, tablings, two rows of reef points, a bonnet laced on at the foot, the cross of the Order of Christ. Drawn at twice the size and brought down, so every line is smooth."""
    S = n * 2; yy, xx = np.mgrid[0:S, 0:S].astype(np.float32); yy = (yy + .5) / S; xx = (xx + .5) / S; a = np.ones((S, S, 3), np.float32) * np.array(base, np.float32); h = np.zeros((S, S), np.float32)
    soft = noise2(S, S, 5, 5, 41, 4).astype(np.float32); weave = noise2(S, S, 256, 256, 42, 2).astype(np.float32); a *= (1 + .07 * (soft - .5) + .05 * (weave - .5))[..., None]; c = np.floor(xx * cloths); a *= (1 + .022 * np.sin(c * 2.4 + 1))[..., None]
    def line(d, w, k):
        nonlocal a, h; m = 1 - ss(w * .5, w, np.abs(d)); a *= (1 - k * m)[..., None]; h += m * .3
    line(((xx * cloths + .5) % 1 - .5) / cloths, .0032, .15)
    for e in (yy, 1 - yy, xx, 1 - xx): a *= (1 - .10 * (1 - ss(.016, .019, e)))[..., None]; line(e - .0175, .0016, .16)
    for r in (.15, .25):
        a *= (1 - .06 * (1 - ss(.010, .012, np.abs(yy - r))))[..., None]; t = (xx * cloths * 2) % 1 - .5; m = (1 - ss(.0022, .0036, np.abs(t / cloths / 2))) * (yy > r - .004) * (yy < r + .034); a = a * (1 - .5 * m[..., None]) + np.array([.42, .33, .20]) * .5 * m[..., None]
    line(yy - .80, .0030, .22); a = _george(a, xx, (yy - .50) * .78, .33, soft, weave, xx, cloths, red) if cross == 'george' else a; t = (xx * cloths * 5) % 1 - .5; m = (1 - ss(.0016, .0026, np.abs(t / cloths / 5))) * (np.abs(yy - .80) < .010); a = a * (1 - .5 * m[..., None]) + np.array([.42, .33, .20]) * .5 * m[..., None]
    if cross == 'stripes':                                                                    # broad cloths dyed red, turn and turn about
        k = np.floor(xx * cloths).astype(int) % 2; a = a * (1 - k[..., None] * .92) + np.array(red) * (1 + .10 * (soft - .5) + .08 * (weave - .5))[..., None] * k[..., None] * .92
    if cross == 'christ':
        X, Y, A = (xx - .5), (yy - .505), .235; X = X * 1.0; Y = Y * .75
        def arm(u, v): half = A * (.095 + .185 * np.clip(u / A, 0, 1) ** 1.7); end = A * (1 - .045 * (1 - np.clip(np.abs(v) / (A * .28), 0, 1) ** 2)); return np.minimum(np.minimum(u + .01, end - u), half - np.abs(v))
        d = np.maximum.reduce([arm(Y, X), arm(-Y, X), arm(X, Y), arm(-X, Y)]); m = ss(-.0006, .0006, d)[..., None]; tint = (1 + .05 * (soft - .5) + .05 * (weave - .5) - .10 * (1 - ss(.0016, .0032, np.abs(((xx * cloths + .5) % 1 - .5) / cloths))))[..., None]; a = a * (1 - m) + np.array(red) * tint * m
        i = np.maximum(np.minimum(A * .034 - np.abs(X), A * .80 - np.abs(Y)), np.minimum(A * .034 - np.abs(Y), A * .80 - np.abs(X))); m = ss(-.0006, .0006, i)[..., None]; a = a * (1 - m) + np.array(base) * m
    a = a.reshape(n, 2, n, 2, 3).mean((1, 3)); h = h.reshape(n, 2, n, 2).mean((1, 3)); w = weave.reshape(n, 2, n, 2).mean((1, 3)); return save_png(name, a), save_png(name + '_n', normal_from_height(h * .5 + w * .10, 1.6), colorspace='Non-Color')


def junk_tex(name, battens, cloth='bamboo', n=1024, base=None):
    """A battened sail: mats of split bamboo (or rushes) sewn side by side in every panel between the battens, or cotton in upright cloths."""
    base = np.array(base or {'bamboo': (.62, .46, .28), 'rush': (.74, .65, .45), 'cotton': (.85, .79, .67), 'pandanus': (.72, .60, .39)}[cloth]); y, x = np.mgrid[0:n, 0:n] / n; rng = np.random.default_rng(12); f = noise2(n, n, 256, 256, 41, 3); c = noise2(n, n, 7, 7, 42, 3); a = np.ones((n, n, 3)) * base; h = np.ones((n, n)) * .5
    P = battens + 1; row = np.minimum((y * P).astype(int), P - 1); v = y * P - row; w = {'bamboo': 7, 'rush': 6, 'cotton': 13, 'pandanus': 9}[cloth]; col = np.minimum((x * w).astype(int), w - 1); u = x * w - col
    if cloth == 'cotton': tone = 1 + rng.uniform(-.035, .035, (1, w))[0 * row, col]; tw = ((x * 200) % 1 < .5) * .02
    else:
        tone = 1 + rng.uniform(-.10, .09, (P, w))[row, col]; q = 46 if cloth == 'bamboo' else 34; i, j = np.floor(x * q * 2.2), np.floor(y * q * 2.2); tw = np.where((i + j) % 4 < 2, .06, -.05) + np.where((i + j) % 4 < 2, np.abs(((y * q * 2.2 * 4) % 1) - .5), np.abs(((x * q * 2.2 * 4) % 1) - .5)) * .10          # (the twill of the plaiting)
    a *= (tone * (1 + tw) * (.93 + .12 * f) * (.90 + .17 * c))[..., None]; h += tw * 1.6
    e = np.minimum(u, 1 - u) / w; s_ = 1 - ss(.0008, .0030, e); a *= (1 - .30 * s_)[..., None]; h -= .3 * s_                       # the seams
    d = np.minimum(v, 1 - v) / P; s_ = 1 - ss(.002, .009, d); a *= (1 - .34 * s_)[..., None]                                       # the shadow and grime along each batten
    for k in range(5 if cloth != 'cotton' else 3):                                                                                 # patches
        px, py = rng.uniform(.08, .85), rng.uniform(.08, .85); m = (x > px) & (x < px + rng.uniform(.04, .07)) & (y > py) & (y < py + rng.uniform(.03, .05)); a[m] *= rng.choice([.84, .90, 1.10])
    e = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)); a *= (1 - .30 * (1 - ss(.006, .013, e)))[..., None]
    return save_png(name, a), save_png(name + '_n', normal_from_height(h * .5, 2.0), colorspace='Non-Color')


def skin_tex(name, kind, base, n=1024):
    """What a boat hollowed from a trunk or folded from bark is made of; tiles both ways. x runs along her.  adze: wood worked with adze and fire;  bark: rough bark;  birch: the inner side of birch bark, turned outward;  char: wood burnt hollow."""
    long = noise2(n, n, 6, 90, 51, 4); fine = noise2(n, n, 24, 380, 52, 2); cloud = noise2(n, n, 5, 5, 53, 3); w = noise2(n, n, 4, 8, 54, 3); y, x = np.mgrid[0:n, 0:n] / n; a = np.ones((n, n, 3)) * np.array(base); h = np.ones((n, n)) * .5
    if kind in ('adze', 'char'):
        g = 1 + .22 * (long - .5) + .10 * (fine - .5) + .14 * (cloud - .5); r = np.abs(((y * 7 + w * 1.3) % 1) - .5) * 2; g -= .12 * ss(.86, 1, r); cx = noise2(n, n, 22, 40, 55, 1); cut = ss(.42, .62, cx); g *= .95 + .08 * cut; h += .5 * cut - .4 * ss(.86, 1, r)          # (the scallops of the adze)
        if kind == 'char': g *= .75 + .5 * ss(.35, .75, noise2(n, n, 9, 9, 56, 3))
        a *= g[..., None]
    elif kind == 'birch':
        a *= (1 + .10 * (cloud - .5) + .08 * (fine - .5))[..., None]; a = a * (1 - .30 * ss(.62, .80, noise2(n, n, 6, 6, 57, 3))[..., None] * np.array([.35, .62, .9])); rng = np.random.default_rng(58)
        for i in range(420):
            cy, cx, l = rng.integers(n), rng.integers(n), rng.integers(12, 60); yy = np.arange(cy - l // 2, cy + l // 2) % n
            for q in (0, 1): a[yy, (cx + q) % n] *= .55
        h += .15 * fine
    else:
        f = np.abs(((x * 0 + y * 16 + w * 3.2) % 1) - .5) * 2; f2 = np.abs(((y * 37 + long * 3) % 1) - .5) * 2; g = 1 + .30 * (long - .5) + .20 * (cloud - .5) - .34 * ss(.70, 1, f) * ss(.3, .6, noise2(n, n, 14, 14, 59, 2)) - .12 * ss(.8, 1, f2); a *= g[..., None]; h -= .6 * ss(.70, 1, f); h += .3 * long
    return save_png(name, a), save_png(name + '_n', normal_from_height(h * .6, 2.0), colorspace='Non-Color')


def lateen_tex(name, corners, cross='christ', n=1024, cloths=17, base=(.90, .855, .755), red=(.60, .07, .08)):
    """A linen lateen sail, in the same hand as sail_tex: narrow cloths, patches where the tack, peak and clew are made fast, the cross in its middle. corners: the tack, peak and clew in the picture (u, v)."""
    S = n * 2; yy, xx = np.mgrid[0:S, 0:S].astype(np.float32); yy = (yy + .5) / S; xx = (xx + .5) / S; a = np.ones((S, S, 3), np.float32) * np.array(base, np.float32); h = np.zeros((S, S), np.float32); soft = noise2(S, S, 5, 5, 43, 4).astype(np.float32); weave = noise2(S, S, 256, 256, 42, 2).astype(np.float32)
    a *= (1 + .07 * (soft - .5) + .05 * (weave - .5))[..., None]; a *= (1 + .020 * np.sin(np.floor(xx * cloths) * 2.4 + 1))[..., None]; seam = 1 - ss(.0014, .0028, np.abs(((xx * cloths + .5) % 1 - .5) / cloths)); a *= (1 - .15 * seam)[..., None]; h += seam * .3; P = [(u, 1 - v) for u, v in corners]
    for i in range(3):                                          # the tablings along its three edges, and the corner patches
        (x0, y0), (x1, y1) = P[i], P[(i + 1) % 3]; l = math.hypot(x1 - x0, y1 - y0); d = np.abs((xx - x0) * (y1 - y0) - (yy - y0) * (x1 - x0)) / l; a *= (1 - .10 * (1 - ss(.013, .015, d)))[..., None]; a *= (1 - .16 * (1 - ss(.0008, .0016, np.abs(d - .014))))[..., None]; r = np.hypot(xx - x0, yy - y0); a *= (1 - .07 * (1 - ss(.075, .077, r)))[..., None]; a *= (1 - .16 * (1 - ss(.0008, .0016, np.abs(r - .076))))[..., None]
    if cross == 'george': a = _george(a, xx - sum(p[0] for p in P) / 3 + .5, yy - sum(p[1] for p in P) / 3, .20, soft, weave, xx, cloths, red)
    if cross == 'christ':
        X, Y, A = xx - sum(p[0] for p in P) / 3, yy - sum(p[1] for p in P) / 3, .165
        def arm(u, v): half = A * (.095 + .185 * np.clip(u / A, 0, 1) ** 1.7); end = A * (1 - .045 * (1 - np.clip(np.abs(v) / (A * .28), 0, 1) ** 2)); return np.minimum(np.minimum(u + .01, end - u), half - np.abs(v))
        d = np.maximum.reduce([arm(Y, X), arm(-Y, X), arm(X, Y), arm(-X, Y)]); m = ss(-.0006, .0006, d)[..., None]; a = a * (1 - m) + np.array(red) * (1 + .05 * (soft - .5) + .05 * (weave - .5) - .10 * seam)[..., None] * m; i = np.maximum(np.minimum(A * .034 - np.abs(X), A * .80 - np.abs(Y)), np.minimum(A * .034 - np.abs(Y), A * .80 - np.abs(X))); m = ss(-.0006, .0006, i)[..., None]; a = a * (1 - m) + np.array(base) * m
    a = a.reshape(n, 2, n, 2, 3).mean((1, 3)); h = h.reshape(n, 2, n, 2).mean((1, 3)); w = weave.reshape(n, 2, n, 2).mean((1, 3)); return save_png(name, a), save_png(name + '_n', normal_from_height(h * .5 + w * .10, 1.6), colorspace='Non-Color')
