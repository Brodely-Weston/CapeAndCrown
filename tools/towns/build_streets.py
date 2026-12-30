"""Stage 2.37: the ground of a town on foot as real ground. Streets are laid like a brush drawn along a smooth curve -- a gently hollowed or domed roadway, a gutter down the
middle, edging stones that stand up -- and everything paved is one surface: where streets meet they are cut to fit each other, at a house they end in its wall, and the earth
beside them comes up to their edge. From what dump_streets.gd wrote; -> /tmp/ground_<port>.*, which pack_streets.gd turns into godot/data/town_ground/<port>.res.

    godot --headless --path godot -s ../tools/towns/dump_streets.gd -- <port>
    python3 tools/towns/build_streets.py <port>
    godot --headless --path godot -s ../tools/towns/pack_streets.gd -- <port>
"""
import json, math, sys, time
import numpy as np, shapely
from shapely.geometry import Polygon, LineString, Point, box, MultiPolygon
from shapely.ops import unary_union
from scipy.ndimage import maximum_filter, map_coordinates, gaussian_filter, distance_transform_edt
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree

COBBLE, SLAB, FLAG, EARTH, OPEN, KERB, COPING = range(7)
LAYER = {'cobble': COBBLE, 'slab': SLAB, 'flag': FLAG}
TILE = 32
KERB_W, KERB_H = .24, .055


def rounded(P, w):
    """The line with its corners drawn as curves."""
    P = [np.array(p, float) for p in P]; out = [P[0]]
    for a, b, c in zip(P, P[1:], P[2:]):
        la, lc = np.linalg.norm(b - a), np.linalg.norm(c - b); turn = abs(math.remainder(math.atan2(*(c - b)[::-1]) - math.atan2(*(b - a)[::-1]), 2 * math.pi))
        r = min(la * .45, lc * .45, .8 * w + 3.0 * turn)
        p, q = b + (a - b) / la * r, b + (c - b) / lc * r; n = max(2, int(turn / .10) + 2)
        out += [(1 - t) ** 2 * p + 2 * t * (1 - t) * b + t * t * q for t in np.linspace(0, 1, n)]
    return np.array(out + [P[-1]])


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


class Street:
    def __init__(s, d):
        s.d = d; s.w = d['w']; s.hw = s.w / 2; P = np.array(d['pts'], float); s.line = LineString(rounded(P, s.w)); L = s.line.length
        # its height, measured along the old line, as a smooth curve along the new one
        x, y, at = [], [], 0.
        for i, ys in enumerate(d['ys']):
            l = np.linalg.norm(P[i + 1] - P[i]); t = np.linspace(at, at + l, len(ys)); x += list(t if i == 0 else t[1:]); y += list(ys if i == 0 else ys[1:]); at += l
        x = np.array(x) * L / at; y = np.array(y); k = np.concatenate([[True], np.diff(x) > 1e-6]); x, y = x[k], y[k]
        s.at = np.arange(0, L + .125, .25); f = PchipInterpolator(x, y, extrapolate=True); s.y = f(np.clip(s.at, 0, L))
        if len(s.y) > 24: s.y = np.concatenate([s.y[:4], gaussian_filter(s.y, 5, mode='nearest')[4:-4], s.y[-4:]])
        q = shapely.line_interpolate_point(s.line, np.minimum(s.at, L)); s.q = np.c_[shapely.get_x(q), shapely.get_y(q)]; t = np.gradient(s.q, axis=0); s.t = t / np.linalg.norm(t, axis=1)[:, None]; s.tree = cKDTree(s.q)

    def near(s, Q, reach):
        """For each place within reach: its number, how far from the middle, how far to the side, how far along, how high the street is there."""
        dist, i = s.tree.query(Q, distance_upper_bound=reach); k = np.where(np.isfinite(dist))[0]; i = i[k]; v = Q[k] - s.q[i]
        along = (v * s.t[i]).sum(1); side = v[:, 1] * s.t[i][:, 0] - v[:, 0] * s.t[i][:, 1]; a = s.at[i] + np.clip(along, -.13, .13)
        over = np.where((i == 0) & (along < 0) | (i == len(s.q) - 1) & (along > 0), np.abs(along), 0)
        return k, np.hypot(side, over), side, np.where(over > 0, s.at[i] + along, a), np.interp(a, s.at, s.y), np.arctan2(s.t[i][:, 1], s.t[i][:, 0]), over


class Town:
    def __init__(s, port):
        s.d = d = json.load(open('/tmp/streets_%s.json' % port)); raw = open('/tmp/streets_%s.bin' % port, 'rb').read(); s.nx, s.nz, s.ox, s.oz = d['nx'], d['nz'], d['ox'], d['oz']; n = s.nx * s.nz
        s.h = np.frombuffer(raw, np.float32, n).reshape(s.nz, s.nx).astype(float); s.inside = np.frombuffer(raw, np.int32, n, n * 4).reshape(s.nz, s.nx); PX = d['PX']
        s.b = np.frombuffer(raw, np.uint8, n * PX * PX * 4, n * 8).reshape(s.nz * PX, s.nx * PX, 4).astype(float) / 255; s.PX = PX
        s.streets = [Street(e) for e in d['streets']]; s.houses(); s.regions(); s.heights()

    # ---- what stands where, seen from above
    def houses(s):
        def poly(c, ax, az, h): c, ax, az = map(np.array, (c, ax, az)); return Polygon([c - ax * h[0] - az * h[1], c + ax * h[0] - az * h[1], c + ax * h[0] + az * h[1], c - ax * h[0] + az * h[1]])
        s.H = []
        for b in s.d['houses']:
            c, ax, az = map(np.array, (b['c'], b['ax'], b['az']))
            if b['parts']: g = unary_union([Point(*(c + ax * m[0] + az * m[1])).buffer(r) if isinstance(r, float) else poly(c + ax * m[0] + az * m[1], ax, az, r) for m, r in b['parts']]).buffer(-.55 if b['kind'] == 'church' else -.16)          # (Stage 2.53: a church's wall stands back between its buttresses: the ground runs in under it)
            else: g = poly(c, ax, az, np.array(b['he']) - (.6 if 'Arsenale' in b['type'] else .19))         # (into the wall, but not through it)
            s.H.append(g)
        s.built = unary_union(s.H); s.bed = unary_union([g.buffer(.15, join_style=2) for g in s.H])

    def regions(s):
        d = s.d; s.R = []                                                    # [polygon, layer, frame]
        Q = np.array(d['quay']); s.quay = None; steps = [LineString([(t[0], t[1]), (t[2], t[3])]).buffer(t[4] - .02, cap_style=2) for t in d['treads']]
        s.steps = unary_union(steps).buffer(.03).buffer(-.03) if steps else Polygon(); taken = [s.steps]
        if len(Q):
            f, b = Q[:, :2] + Q[:, 2:4] * .1, Q[:, :2] - Q[:, 2:4] * d['quay_w']; s.quay = Polygon(np.r_[f, b[::-1]]).buffer(0); s.R.append([s.quay, FLAG, ('quay',)]); taken.append(s.quay)
        flat = []; s.soft = []
        for q in d['squares']:
            c, ax, az = map(np.array, (q['c'], q['ax'], q['az'])); h = q['h']; g = Polygon([c - ax * h[0] - az * h[1], c + ax * h[0] - az * h[1], c + ax * h[0] + az * h[1], c - ax * h[0] + az * h[1]]); q['poly'] = g; q['in'] = (c, ax, az, h)
            fr = ('flat', c, math.atan2(ax[1], ax[0]))
            if q['border'] in LAYER: flat.append([g.difference(g.buffer(-2.4, join_style=2)), LAYER[q['border']], fr])
            if q['paving'] in LAYER: flat.append([g, LAYER[q['paving']], fr])
            elif q['paving'] == 'earth' and not q['soft']: s.soft.append(g.buffer(-2.4, join_style=2) if q['border'] in LAYER else g)
        order = sorted(range(len(s.streets)), key=lambda i: (s.streets[i].d['order'], -s.streets[i].w)); ways = []
        for i in order:
            e = s.streets[i]; g = e.line.buffer(e.hw, cap_style=2 if not e.d['steps'] else 2, join_style=1)
            if e.d['paving'] in LAYER: ways.append([g, LAYER[e.d['paving']], ('street', i)])
            else: s.soft.append(g)
        # a street that stops a few steps short of the next paving goes on to it
        for w in [w for w in ways if w[2][0] == 'street']:
            e = s.streets[w[2][1]]; rest = unary_union([r[0] for r in flat] + [o[0] for o in ways if o is not w]); s.joined = getattr(s, 'joined', 0)
            for p, t in ((e.q[0], -e.t[0]), (e.q[-1], e.t[-1])):
                if rest.distance(Point(p)) < .3: continue
                n = np.array([-t[1], t[0]]) * e.hw
                far = next((x for x in np.arange(.2, 5.01, .2) if rest.contains(Point(p + t * x))), None)
                if far is None: continue
                r = Polygon([p - n - t * .1, p + n - t * .1, p + n + t * (far + .8), p - n + t * (far + .8)]).difference(s.bed)
                w[0] = w[0].union(r); s.joined += 1
        # Stage 2.59: a brush leaves a round end: where a street stops, with no other paving before it, it is rounded off
        rest = unary_union([r[0] for r in flat] + [o[0] for o in ways] + [s.steps] + ([s.quay] if s.quay is not None else [])); s.ends = 0
        for w in [w for w in ways if w[2][0] == 'street']:
            e = s.streets[w[2][1]]
            for p, t in ((e.q[0], -e.t[0]), (e.q[-1], e.t[-1])):
                if rest.contains(Point(p + t * .45)) or s.steps.distance(Point(p)) < .5: continue
                w[0] = w[0].union(Point(p).buffer(e.hw, 12).difference(s.bed)); s.ends += 1
        if len(Q):                                                            # the way along behind the quay
            back = LineString(Q[:, :2] - Q[:, 2:4] * (d['quay_w'] + 1.7)); ways.append([back.buffer(3.0, cap_style=2), COBBLE, ('back',)]); s.back = back
        # where a street opens into a square the paving goes on to it without a gap
        for g, l, fr in flat + ways:
            for t in taken: g = g.difference(t)
            taken.append(g); s.R.append([g, l, fr])
        whole = unary_union([r[0] for r in s.R]).buffer(.35, join_style=2).buffer(-.35, join_style=2)         # (no slivers of earth between two pavings)
        left = whole.difference(unary_union([r[0] for r in s.R] + [s.steps]))
        for g in getattr(left, 'geoms', [left]):
            if g.is_empty or len(s.R) <= (1 if s.quay else 0): continue
            k = max(range(1 if s.quay else 0, len(s.R)), key=lambda k: g.buffer(.02).intersection(s.R[k][0]).area); s.R[k][0] = s.R[k][0].union(g.buffer(.005))
        # Stage 2.59: and where two run into each other the corner between them is drawn round, as is any corner that stands out by itself (not one that ends at a house, on stairs or on the quay)
        firm = unary_union([s.bed, s.steps] + ([s.quay] if s.quay is not None else [])); whole = unary_union([r[0] for r in s.R]); ALL = whole.union(firm); shapely.prepare(whole)
        more = ALL.buffer(1.3, 6).buffer(-1.3, 6).difference(ALL.buffer(.004)); s.round = 0
        for g in getattr(more, 'geoms', [more]):
            if len(s.R) <= (1 if s.quay else 0) or g.is_empty or g.area < .02 or g.area > 9 or whole.distance(g) > .02: continue
            g = g.buffer(.006); k = max(range(1 if s.quay else 0, len(s.R)), key=lambda k: g.buffer(.02).intersection(s.R[k][0]).area)
            if g.buffer(.02).intersection(s.R[k][0]).area > 0: s.R[k][0] = s.R[k][0].union(g.difference(firm)); s.round += 1
        ALL = unary_union([r[0] for r in s.R]).union(firm.buffer(.01)); less = ALL.difference(ALL.buffer(-1.0, 6).buffer(1.004, 6))
        cut = [g for g in getattr(less, 'geoms', [less]) if .02 < g.area < 3]
        if cut:
            cut = unary_union(cut).difference(firm.buffer(.25)); shapely.prepare(cut)
            for r in s.R[1 if s.quay else 0:]:
                if cut.intersects(r[0]): r[0] = r[0].difference(cut)
        s.paved = unary_union([r[0] for r in s.R]); s.clear = s.paved.buffer(0)
        narrow = s.built.union(s.steps); s.R = [[shapely.set_precision(g.difference(narrow).buffer(0), .001), l, fr] for g, l, fr in s.R]; s.soft = unary_union(s.soft) if s.soft else Polygon()
        s.R = [r for r in s.R if not r[0].is_empty]; s.hard = unary_union([r[0] for r in s.R]).buffer(.002).buffer(-.002)
        s.earth = None

    # ---- how high it lies, every quarter of a metre
    def heights(s):
        K = 4; nx, nz = (s.nx - 1) * K + 1, (s.nz - 1) * K + 1; s.K, s.fx, s.fz = K, nx, nz
        gx, gz = np.meshgrid(s.ox + np.arange(nx) / K, s.oz + np.arange(nz) / K); Q = np.c_[gx.ravel(), gz.ravel()]
        # the open ground: as the plan has it, without the pits under the houses, and drawn smooth between its metres
        h = s.h.copy(); hole = s.inside != 0; i = distance_transform_edt(hole, return_distances=False, return_indices=True); h[hole] = h[tuple(i)][hole]
        for _ in range(40):
            m = (np.roll(h, 1, 0) + np.roll(h, -1, 0) + np.roll(h, 1, 1) + np.roll(h, -1, 1)) / 4; h[hole] = m[hole]
        base = map_coordinates(h, [(Q[:, 1] - s.oz), (Q[:, 0] - s.ox)], order=3, mode='nearest', prefilter=True).reshape(nz, nx); lin = map_coordinates(h, [(Q[:, 1] - s.oz), (Q[:, 0] - s.ox)], order=1, mode='nearest').reshape(nz, nx)
        base = gaussian_filter(np.clip(base, lin - .12, lin + .12), 2.2, mode='nearest')
        # the paved: every street along its own curve, squares as planes, the one drawn into the other where they meet
        up = np.zeros(len(Q)); wt = np.zeros(len(Q)); s.mid = np.full(len(Q), 9.); s.dish = np.zeros(len(Q)); had = np.zeros(len(Q))
        for e in sorted(s.streets, key=lambda e: (e.d['order'], -e.w)):
            k, dist, side, a, y, ang, over = e.near(Q, e.hw + 4.2); w = 1 - smooth(.2, 4.0, dist - e.hw); w = w ** 5 * (.35 if e.d['kind'] == 'path' else 1); up[k] += w * y; wt[k] += w
            if e.d['gutter']:
                g = np.where(over > 0, 0, 1) * smooth(0, 3.0, np.minimum(a, e.at[-1] - a)); s.dish[k] = np.maximum(s.dish[k], g * (1 - had[k]) * (.065 * (1 - smooth(0, e.hw * .96, dist)) + .035 * (1 - smooth(.13, .30, dist)))); c = k[(over == 0) & (had[k] < .9)]; s.mid[c] = np.minimum(s.mid[c], dist[(over == 0) & (had[k] < .9)])
            had[k] = np.maximum(had[k], (1 - smooth(-.6, 1.6, dist - e.hw)) * smooth(-1.5, 3.0, np.minimum(a, e.at[-1] - a)))            # (the gutter of a lesser street ends where it comes to a greater one)
        level = np.zeros(len(Q))
        for q in s.d['squares']:
            c, ax, az, hh = q['in']; v = Q - c; a, b = v @ ax, v @ az; out = np.hypot(np.maximum(0, abs(a) - hh[0]), np.maximum(0, abs(b) - hh[1])); w = 1 - smooth(0, 7.0, out); k = w > 0
            y = q['y'] + np.clip(a, -hh[0], hh[0]) * q['g'][0] + np.clip(b, -hh[1], hh[1]) * q['g'][1]; up[k] += (w[k] ** 3) * 9 * y[k]; wt[k] += w[k] ** 3 * 9; level[k] = np.maximum(level[k], 1 - smooth(0, 1.6, out[k]))
        s.dish *= 1 - level
        way = np.where(wt > 0, (up + base.ravel() * 1e-3) / (wt + 1e-3), base.ravel())                # (Stage 2.53: where a street's say is as good as nothing, the ground's own; dividing by next to nothing had left a ring of holes four metres off it, deep enough to be caught in)
        # how far a place is from the nearest edge of the paving: inside it > 0
        P = shapely.points(Q); r = np.zeros(len(Q)); inn = np.zeros(len(Q), bool); shapely.prepare(s.clear); cand = np.where(wt > 0)[0] if s.quay is None else np.arange(len(Q)); inn[cand] = shapely.contains(s.clear, P[cand])
        img = inn.reshape(nz, nx); deep = distance_transform_edt(img) / K; far = distance_transform_edt(~img) / K; s.deep, s.far = deep, far
        dome = .045 * smooth(0, 1.4, deep) * (1 - level.reshape(nz, nx)) * (s.mid.reshape(nz, nx) > 8)
        way = way.reshape(nz, nx) + dome - s.dish.reshape(nz, nx)
        top = np.where(img, way, base + (way - base) * (1 - smooth(0, 2.6, far)) * (wt.reshape(nz, nx) > 0))
        # each door as high as the house was built for
        fix = np.zeros((nz, nx)); fw = np.zeros((nz, nx)); f = lambda q, a: map_coordinates(a, [[(q[1] - s.oz) * K], [(q[0] - s.ox) * K]], order=1)[0]
        tr = cKDTree(np.array([[t[0] * .5 + t[2] * .5, t[1] * .5 + t[3] * .5] for t in s.d['treads']])) if s.d['treads'] else None; s.doors = []
        for b in s.d['houses']:
            q = np.array(b['sill']) + np.array(b['az']) * .7
            if tr is not None and tr.query(q)[0] < 3.2: continue
            i0, i1, j0, j1 = [int(np.clip(v, 0, m)) for v, m in (((q[0] - s.ox - 3) * K, nx), ((q[0] - s.ox + 3) * K + 1, nx), ((q[1] - s.oz - 3) * K, nz), ((q[1] - s.oz + 3) * K + 1, nz))]
            w = np.exp(-((gx[j0:j1, i0:i1] - q[0]) ** 2 + (gz[j0:j1, i0:i1] - q[1]) ** 2) / 1.7); e = b['y'] - .015 - f(q, top); s.doors.append((b['key'], e)); fix[j0:j1, i0:i1] += w * np.clip(e, -.35, .35); fw[j0:j1, i0:i1] += w
        top += fix / np.maximum(1, fw)
        hill = s.d.get('ramped', False)
        if hill: top = np.clip(top, lin - .12, lin + .04)                     # (Stage 2.49: on a hillside the plan has the last word: it has been walked, and knows of stairs, banks and terraces)
        if s.quay is not None:                                                # level with the quay's deck, and down or up to it
            D = s.d['deck'] + .012; pq = shapely.distance(s.quay, P).reshape(nz, nx); k = smooth(0, 2.4 if hill else 3.4, pq); top = np.where(pq < 6, D + (top - D) * k, top)
            q_ = np.array(s.d['quay']); a_ = q_[:, :2] + q_[:, 2:4] * .1; sea = Polygon(np.r_[a_, (a_ + q_[:, 2:4] * 7)[::-1]]).buffer(0); shapely.prepare(sea)          # (Stage 2.49: before the wall there is water, not a green bank)
            wet = (shapely.contains(sea, P).reshape(nz, nx) | (pq < 6) & (maximum_filter(base, int(3 * K) | 1) < .5)) & (pq > 0); top = np.where(wet, np.minimum(top, np.maximum(-1.2, D - 4.5 * np.maximum(0, pq - .1))), top)
        # (where the old ground goes on, at the edge of town, the two are one)
        s.zone(); edge = distance_transform_edt(s.onf) / K; own = smooth(0, 2.5, edge)
        if s.quay is not None: own = np.where(s.onf, np.maximum(own, 1 - smooth(0, .9, pq)), own)          # (Stage 2.51: but the quay's paving keeps its height to the last stone: Seville's sank under the planks where the town ended close behind it)
        s.top = lin + (top - lin) * own; s.gx, s.gz = gx, gz
        s.base = base
        for t in s.d['treads']:                                                # well under the steps, and never over them at their sides
            a, b = np.array(t[:2]), np.array(t[2:4]); l = np.linalg.norm(b - a); u = (b - a) / l; m = (a + b) / 2; r = l / 2 + t[4] + 1
            i0, i1, j0, j1 = [int(np.clip(v, 0, w)) for v, w in (((m[0] - s.ox - r) * K, nx), ((m[0] - s.ox + r) * K + 1, nx), ((m[1] - s.oz - r) * K, nz), ((m[1] - s.oz + r) * K + 1, nz))]
            x, z = gx[j0:j1, i0:i1] - a[0], gz[j0:j1, i0:i1] - a[1]; e = x * u[0] + z * u[1]; o = abs(x * -u[1] + z * u[0]) - t[4]; k = (e > -.3) & (e < l + .3) & (o < .75); T = s.top[j0:j1, i0:i1]
            T[k] = np.minimum(T[k], t[5] - .14 + .12 * smooth(.45, .75, o[k]))

    def zone(s):
        """The square metres that are town throughout: only these are built here."""
        a = s.b[::s.PX, ::s.PX, 3] > .995; on = a[:-1, :-1] & a[1:, :-1] & a[:-1, 1:] & a[1:, 1:]; on[:2] = on[-2:] = False; on[:, :2] = on[:, -2:] = False; s.on = on; f = np.zeros((s.fz, s.fx), bool); K = s.K
        for j in range(K + 1):
            for i in range(K + 1): f[j:j + on.shape[0] * K:K, i:i + on.shape[1] * K:K] |= on
        off = np.zeros_like(f)
        for j in range(K + 1):
            for i in range(K + 1): off[j:j + on.shape[0] * K:K, i:i + on.shape[1] * K:K] |= ~on
        s.onf = f & ~off

    def z(s, Q):
        return map_coordinates(s.top, [(Q[:, 1] - s.oz) * s.K, (Q[:, 0] - s.ox) * s.K], order=1, mode='nearest')

    # ---- cut into squares, small where it curves and large where it doesn't
    def leaves(s):
        K = s.K; t = s.top; bx = lambda a, f: f(np.stack([a[j:j + s.on.shape[0] * K:K, i:i + s.on.shape[1] * K:K] for j in range(K + 1) for i in range(K + 1)]), 0)
        # how much is lost if a metre is drawn as two triangles
        c = [t[j:j + s.on.shape[0] * K:K, i:i + s.on.shape[1] * K:K] for j, i in ((0, 0), (0, K), (K, 0), (K, K))]; lost = 0
        for j in range(K + 1):
            for i in range(K + 1): a, b = i / K, j / K; lost = np.maximum(lost, abs(t[j:j + s.on.shape[0] * K:K, i:i + s.on.shape[1] * K:K] - ((c[0] * (1 - a) + c[1] * a) * (1 - b) + (c[2] * (1 - a) + c[3] * a) * b)))
        size = np.where(lost > .016, 2, 4); size = np.where((bx(s.mid.reshape(s.fz, s.fx), np.min) < .42) & (bx(s.dish.reshape(s.fz, s.fx), np.max) > .02), 1, size)
        E = shapely.box(s.ox + np.arange(s.on.shape[1])[None], s.oz + np.arange(s.on.shape[0])[:, None], s.ox + 1 + np.arange(s.on.shape[1])[None], s.oz + 1 + np.arange(s.on.shape[0])[:, None])
        lines = unary_union([r[0].boundary for r in s.R]); shapely.prepare(lines); cut = shapely.intersects(lines, E); size = np.where(cut & (size > 2), 2, size); L = []
        for sz in (1, 2, 4):
            j, i = np.where(s.on & (size == sz)); m = K // sz
            for b in range(m):
                for a in range(m): L.append(np.c_[i * K + a * sz, j * K + b * sz, np.full(len(i), sz)])
        return np.concatenate(L)

    def build(s):
        t0 = time.time(); L = s.leaves(); K = s.K; mark = np.zeros((s.fz, s.fx), bool)
        for dx, dz in ((0, 0), (1, 0), (0, 1), (1, 1)): mark[L[:, 1] + dz * L[:, 2], L[:, 0] + dx * L[:, 2]] = True
        cells = []; XY = lambda i, j: (round(s.ox + i / K, 3), round(s.oz + j / K, 3))
        for x, y, z in L:
            r = []
            for (sx, sy), (dx, dy) in (((x, y), (1, 0)), ((x + z, y), (0, 1)), ((x + z, y + z), (-1, 0)), ((x, y + z), (0, -1))): r += [XY(sx + dx * e, sy + dy * e) for e in range(z) if mark[sy + dy * e, sx + dx * e]]
            cells.append(r)
        C = np.array([Polygon(r) for r in cells]); out = {}; tree = shapely.STRtree(C); left = np.ones(len(C), bool); parts = [[] for _ in range(len(s.R) + 1)]; touched = np.zeros(len(C), bool)
        def take(g, k):
            shapely.prepare(g); i = tree.query(g, 'intersects'); full = shapely.contains_properly(g, C[i]); parts[k] += list(C[i[full]]); left[i[full]] = False; e = i[~full]; touched[e] = True; q = shapely.intersection(C[e], g); parts[k] += [p for p in q if p.area > 1e-5]
        for k, (g, l, fr) in enumerate(s.R): take(g, k)
        shapely.prepare(s.built); i = tree.query(s.built, 'intersects'); left[i[shapely.contains_properly(s.built, C[i])]] = False; touched[i] = True
        shut = unary_union([r[0] for r in s.R] + [s.built]); e = left & touched; q = shapely.difference(C[e], shut); parts[-1] = list(C[left & ~touched]) + [p for p in q if p.area > 1e-5]
        s.tiles = {}; n = 0
        for k, ps in enumerate(parts):
            l, fr = (s.R[k][1], s.R[k][2]) if k < len(s.R) else (OPEN, None); T = []; ps = [g for p in ps for g in getattr(p, 'geoms', [p]) if g.geom_type == 'Polygon' and g.area > 1e-5]
            V = []; keep = []
            for g in ps:
                r = np.array(g.exterior.coords)[:-1]
                if not g.interiors and len(r) == 4 and abs(g.area - g.minimum_clearance ** 2) < 1e-6: r = r if g.exterior.is_ccw else r[::-1]; V.append(r[[0, 1, 2]]); V.append(r[[0, 2, 3]])
                else: keep.append(g)
            for g in shapely.constrained_delaunay_triangles(np.array(keep)) if keep else []:
                for t in g.geoms: r = np.array(t.exterior.coords)[:3]; V.append(r if t.exterior.is_ccw else r[::-1])
            if V: s.put(np.array(V), l, fr); n += len(V)
        s.kerbs(); print('   %s: %d triangles of ground, %.0f s' % (s.d['port'], n, time.time() - t0))

    def normal(s, Q):
        e = .2; return np.c_[s.z(Q - [e, 0]) - s.z(Q + [e, 0]), np.full(len(Q), 2 * e), s.z(Q - [0, e]) - s.z(Q + [0, e])]

    def look(s, Q):
        """What the painter wants to know of a place: green, trodden, near a wall, and how far from the edge of the paving."""
        P = shapely.points(Q); i = np.clip(((Q[:, 0] - s.ox) * s.PX).round().astype(int), 0, s.b.shape[1] - 1); j = np.clip(((Q[:, 1] - s.oz) * s.PX).round().astype(int), 0, s.b.shape[0] - 1)
        w = np.zeros(len(Q)); tr = getattr(s, '_ht', None)
        if tr is None: s._ht = tr = shapely.STRtree(s.H)
        q, d = tr.query_nearest(P, max_distance=1.4, return_distance=True, all_matches=False); w[q[0]] = np.clip(1 - (d - .15) / .95, 0, 1)
        g = .5 - shapely.distance(s.soft, P) * .5; k = shapely.contains(s.soft, P) if not s.soft.is_empty else np.zeros(len(Q), bool); g = np.where(k, .5 + shapely.distance(s.soft.boundary, P) * .5, g) if not s.soft.is_empty else np.zeros(len(Q))
        return np.c_[s.b[j, i, 0], np.clip(g, 0, 1), w, np.clip(map_coordinates(np.maximum(s.deep, s.far), [(Q[:, 1] - s.oz) * s.K, (Q[:, 0] - s.ox) * s.K], order=1) / 2, 0, 1)]

    def frame(s, Q, fr):
        """Across and along the paving, and which way "along" is."""
        if fr is None: return Q, np.zeros(len(Q))
        if fr[0] == 'flat': a = fr[2]; v = Q - fr[1]; u = np.array([math.cos(a), math.sin(a)]); return np.c_[v[:, 1] * u[0] - v[:, 0] * u[1], v @ u], np.full(len(Q), a)
        if fr[0] == 'street':
            e = s.streets[fr[1]]; k, dist, side, a, y, ang, over = e.near(Q, 60.); far = len(a) < len(Q); k, dist, side, a, y, ang, over = e.near(Q, 600.) if far else (k, dist, side, a, y, ang, over); o = np.unwrap(np.arctan2(e.t[:, 1], e.t[:, 0])); return np.c_[side, a], np.interp(a, e.at, o)
        L = s.back if fr[0] == 'back' else LineString(np.array(s.d['quay'])[:, :2]); at = shapely.line_locate_point(L, shapely.points(Q)); X = np.arange(0, L.length + .5, .5); p = shapely.line_interpolate_point(L, X); p = np.c_[shapely.get_x(p), shapely.get_y(p)]; t = np.gradient(p, axis=0); o = np.unwrap(np.arctan2(t[:, 1], t[:, 0])); o = gaussian_filter(o, 6, mode='nearest'); a = np.interp(at, X, o)
        v = Q - np.c_[np.interp(at, X, p[:, 0]), np.interp(at, X, p[:, 1])]; return np.c_[v[:, 1] * np.cos(a) - v[:, 0] * np.sin(a), at], a

    def put(s, V, layer, fr):
        Q = V.reshape(-1, 2); key = np.round(Q * 1000).astype(np.int64); u, first, inv = np.unique(key[:, 0] * 4000000 + key[:, 1], return_index=True, return_inverse=True); q = Q[first]; N = s.normal(q); N /= np.linalg.norm(N, axis=1)[:, None]; uv, a = s.frame(q, fr)
        L = s.look(q)
        if layer != OPEN: L[:, 0] = np.clip(map_coordinates(s.dish.reshape(s.fz, s.fx), [(q[:, 1] - s.oz) * s.K, (q[:, 0] - s.ox) * s.K], order=1) / .1, 0, 1)            # (of the paved: how deep in the gutter)
        data = np.c_[q[:, 0], s.z(q), q[:, 1], N, uv, np.full(len(q), float(layer)), a, L]; tri = inv.reshape(-1, 3); m = V.mean(1); tx = ((m[:, 0] - s.ox) // TILE).astype(int); tz = ((m[:, 1] - s.oz) // TILE).astype(int)
        for k in np.unique(tx * 1000 + tz): s.tiles.setdefault((int(k), 0), []).append((data, tri[tx * 1000 + tz == k]))

    # ---- the edging stones, and the coping of the quay
    def kerbs(s):
        shut = s.bed.buffer(.10).union(s.steps.buffer(.25))
        if s.quay is not None: shut = shut.union(s.quay.buffer(.05))
        for g in s.d['gates']: shut = shut.union(Point(g[0], g[1]).buffer(3.0))
        e = s.hard.boundary.difference(shut); e = shapely.line_merge(e); soft = s.soft; n = 0
        for l in getattr(e, 'geoms', [e]):
            if l.is_empty or l.length < .6: continue
            l = l.simplify(.012); n += s.sweep(l, KERB_W, KERB_H, KERB, .7)
        if s.quay is not None:
            Q = np.array(s.d['quay']); m = LineString(Q[:, :2] + Q[:, 2:4] * .55); s.sweep(m, .93, None, COPING, 1.6)
        s.kerb = n

    def sweep(s, l, w, h, layer, step):
        """A low stone edge along a line, its top a little rounded. (h None: the quay's coping, at its own height)"""
        x = np.unique(np.concatenate([np.linspace(0, l.length, max(2, int(l.length / step) + 1)), shapely.line_locate_point(l, shapely.points(np.array(l.coords)))]).round(3)); x = x[np.concatenate([[True], np.diff(x) > .05])]; p = shapely.line_interpolate_point(l, x); p = np.c_[shapely.get_x(p), shapely.get_y(p)]
        if len(p) < 2: return 0
        d = np.diff(p, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1), 1e-6)[:, None]; shut = np.linalg.norm(p[0] - p[-1]) < 1e-3 and len(p) > 3; a = np.r_[d[-1:] if shut else d[:1], d]; b = np.r_[d, d[:1] if shut else d[-1:]]; t = a + b; t /= np.maximum(np.linalg.norm(t, axis=1), .3)[:, None]; nn = np.c_[-t[:, 1], t[:, 0]]; nn *= np.minimum(1.6, 1 / np.maximum(.4, (nn * np.c_[-a[:, 1], a[:, 0]]).sum(1)))[:, None]
        if layer == COPING: D = s.d['deck']; prof = [(-.5, .0), (-.5, .165), (-.47, .195), (.47, .195), (.5, .165), (.5, -.12)]; y0 = np.full(len(p), D)
        else: prof = [(-.5, -.09), (-.5, h * .45), (-.36, h), (.36, h), (.5, h * .45), (.5, -.09)]; y0 = None
        P = []; U = []; at = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; v = 0
        for o, y in prof: q = p + nn * (o * w); P.append(np.c_[q[:, 0], (s.z(p + nn * (np.sign(o) * w * .5)) if y0 is None else y0) + y, q[:, 1]])
        for (a0, b0), (o0, y_0), (o1, y_1) in zip(zip(P, P[1:]), prof, prof[1:]):
            m = len(p); ln = math.hypot((o1 - o0) * w, y_1 - y_0); nr = np.cross(b0 - a0, np.c_[t[:, 0], np.zeros(m), t[:, 1]]); nr /= np.maximum(np.linalg.norm(nr, axis=1), 1e-9)[:, None]
            if (nr[:, 1].mean() < 0 if abs(y_1 - y_0) < abs(o1 - o0) * w else (nr[:, [0, 2]] * nn).sum(1).mean() * (o0 + o1) < 0): nr = -nr; flip = True
            else: flip = False
            X = np.r_[a0, b0]; dat = np.c_[X, np.r_[nr, nr], np.r_[np.full(m, v), np.full(m, v + ln)], np.r_[at, at], np.full(2 * m, float(layer)), np.tile(np.unwrap(np.arctan2(t[:, 1], t[:, 0])), 2), np.zeros((2 * m, 2)), np.zeros(2 * m), np.full(2 * m, .5)]; v += ln; i = np.arange(m - 1)
            F = np.r_[np.c_[i, i + 1, i + m], np.c_[i + 1, i + m + 1, i + m]]; A = X[F]; c = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); bad = (c * nr[np.minimum(F[:, 0] % m, m - 1)]).sum(1) > 0; F[bad] = F[bad][:, ::-1]             # (Godot's front is clockwise)
            mid = X[F].mean(1); k = ((mid[:, 0] - s.ox) // TILE).astype(int) * 1000 + ((mid[:, 2] - s.oz) // TILE).astype(int)
            for e in np.unique(k): s.tiles.setdefault((int(e), 1), []).append((dat, F[k == e]))
        return len(p)

    def save(s):
        f = open('/tmp/ground_%s.bin' % s.d['port'], 'wb'); info = {'port': s.d['port'], 'sign': s.d['sign'], 'nx': (s.nx - 1) * 2 + 1, 'nz': (s.nz - 1) * 2 + 1, 'ox': s.ox, 'oz': s.oz, 'tiles': []}; at = 0; tot = [0, 0]
        def w(a):
            nonlocal at
            b = a.tobytes(); f.write(b); at += len(b); return at - len(b)
        info['h'] = w(s.top[::2, ::2].astype('<f4')); info['on'] = w(s.on.astype(np.uint8))
        for (k, kind), ps in sorted(s.tiles.items()):
            D = []; F = []; n = 0
            for dat, tri in ps: u, inv = np.unique(tri, return_inverse=True); D.append(dat[u]); F.append(inv.reshape(-1, 3) + n); n += len(u)
            D = np.concatenate(D); F = np.concatenate(F)
            if kind == 0: A = D[F][:, :, :3]; c = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); bad = c[:, 1] > 0; F[bad] = F[bad][:, ::-1]
            tot[kind] += len(F); info['tiles'].append({'x': k // 1000, 'z': k % 1000, 'kind': kind, 'n': len(D), 'm': len(F) * 3, 'at': [w(D[:, a:b].astype('<f4')) for a, b in ((0, 3), (3, 6), (6, 8), (8, 10), (10, 14))], 'ix': w(F.astype('<i4'))})
        json.dump(info, open('/tmp/ground_%s.json' % s.d['port'], 'w')); e = np.array([x[1] for x in s.doors]); print('GROUND %s: %d ends joined, %d tiles, %d triangles and %d of edging; doors off by %.3f at most %.2f' % (s.d['port'], getattr(s, 'joined', 0), len(info['tiles']), *tot, abs(e).mean(), abs(e).max()))


if __name__ == '__main__':
    for port in sys.argv[1:]: t = Town(port); t.build(); t.save()
