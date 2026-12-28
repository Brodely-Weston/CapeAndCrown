"""Stage 2.33: a small thing as a mesh. As kits/mesh.py (metres, front toward -y, z up), but every face is laid on the region's one sheet of pictures (atlas.py).
A material is the name of a picture or a colour there; '!' before it: it shines (metal, glaze), '~': leaves, lit softly and without an outline; 'Fire', 'Water', 'Glow'."""
import os, sys, math, json, struct
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'kits')); sys.path.insert(0, HERE)
import mesh
import atlas
from mesh import Mesh, TAU, rotm
PI = math.pi; cos, sin = math.cos, math.sin
WOODY = {'oak', 'darkw', 'greyw', 'palew', 'redw', 'boards', 'bamboo', 'straw', 'thatch', 'mat'}


class _Mats(dict):
    region = 'europe'
    def __contains__(s, n): return True
    def __missing__(s, n):
        q = n.lstrip('!~')
        if q in ('Fire', 'Water', 'Glow'): d = {'m': 1.0, 'spot': None}
        else: sp = atlas.spot(s.region, q); d = {'m': (sp[3] or 1.0) if sp[0] == 't' else 1.0, 'spot': sp, 'grain': q in WOODY}
        s[n] = d; return d
MATS = _Mats(); mesh.MATS = MATS
def region(r): MATS.clear(); MATS.region = r

def grained(m): return '#' + m if m in atlas.COLOURS else m

# profiles of what is turned or thrown: (radius, height) in shares of its size
PROF = {'jar': [(.30, 0), (.48, .30), (.50, .55), (.34, .84), (.26, .90), (.32, 1)], 'pithos': [(.20, 0), (.42, .30), (.50, .62), (.40, .88), (.34, .94), (.40, 1)], 'amph': [(.10, 0), (.34, .30), (.42, .58), (.18, .80), (.15, .94), (.20, 1)], 'bottle': [(.30, 0), (.46, .20), (.46, .46), (.16, .70), (.13, .92), (.18, 1)], 'cook': [(.22, 0), (.46, .24), (.50, .52), (.40, .82), (.46, 1)], 'bowl': [(.20, 0), (.40, .40), (.50, 1), (.44, .94), (.32, .42), (0, .22)],
        'dish': [(.26, 0), (.50, 1), (.44, .9), (0, .45)], 'cup': [(.34, 0), (.40, .1), (.48, 1), (.40, .94), (.32, .2), (0, .2)], 'vase': [(.28, 0), (.24, .08), (.46, .40), (.40, .64), (.18, .82), (.28, 1)], 'round': [(.14, 0), (.40, .16), (.50, .46), (.40, .78), (.22, .90), (.28, 1)], 'gourd': [(.18, 0), (.46, .16), (.50, .34), (.26, .58), (.24, .76), (.10, .94), (.05, 1)], 'tub': [(.44, 0), (.50, 1), (.45, 1), (.40, .60), (0, .60)], 'aryb': [(0, 0), (.34, .20), (.50, .42), (.40, .66), (.14, .78), (.13, .92), (.24, 1)],
        'chalice': [(.36, 0), (.10, .12), (.10, .46), (.44, .66), (.46, 1), (.40, .98), (0, .62)], 'urn': [(.26, 0), (.44, .22), (.50, .60), (.42, .86), (.36, .92), (.44, 1)], 'tripod': [(.10, .18), (.40, .30), (.50, .56), (.40, .84), (.46, 1)], 'kettle': [(.40, 0), (.50, .20), (.46, .66), (.24, .84), (.10, .88), (0, 1)]}


class Th(Mesh):
    def __init__(s, seed=1):
        super().__init__(); s.boxes = []; s.seats = []; s.meta = {}; s.r = np.random.RandomState(seed)

    def _put(s, mat, P, N, U):
        d = MATS[mat]; g = 'Things'; q = mat
        if mat[0] == '!': g = 'Bright'
        elif mat[0] == '~': g = 'Foliage'
        elif d['spot'] is None: g = mat
        U = np.array(U, float); sp = d['spot']
        if sp is None: U = U * 0
        elif sp[0] == 'c': U = np.tile([sp[1], sp[2]], (len(P), 1))
        else:
            a, o = (atlas.Q - 2 * atlas.PAD) / atlas.S, atlas.PAD / atlas.S
            if len(sp) > 4: a *= sp[4]; o *= sp[4]
            if g == 'Foliage': e = .08 if len(sp) <= 4 else .27; o += a * e; a *= 1 - 2 * e          # (Stage 2.46: well within the picture: from far off the one beside it on the sheet had shone through the crowns, blue and orange)
            if sp[3]:                            # it repeats: the square holds one and a half of it
                for k in (0, 1):
                    lo, hi = U[:, k].min(), U[:, k].max(); e = hi - lo
                    if e > 1.44: U[:, k] = (U[:, k] - lo) * 1.44 / e; lo = 0; e = 1.44
                    U[:, k] -= math.floor(lo + 1e-6) if e <= .5 else lo
                    m = U[:, k].max()
                    if m > 1.5: U[:, k] -= m - 1.5
                U = np.clip(U / 1.5, 0, 1)
            else: U = np.clip(np.stack([U[:, 0], 1 + U[:, 1]], 1), 0, 1)
            U = np.stack([sp[1] + o + U[:, 0] * a, sp[2] + o + U[:, 1] * a], 1)
        e = s.t.setdefault(g, ([], [], [])); e[0].append((s.R @ np.asarray(P, float).T).T + s.o); e[1].append((s.R @ np.asarray(N, float).T).T); e[2].append(U)

    # ---- what stands in the way, what one sits on
    def solid(s, x0, y0, x1, y1, h): s.boxes.append([round(float(v), 2) for v in (x0, y0, x1, y1, h)])
    def seat(s, x, y, z, yaw=0): s.seats.append([round(float(v), 2) for v in (x, y, z)] + [yaw])

    # ---- shorthand
    def b(s, x, y, z, w, d, h, mat, rz=0, rx=0, ry=0, skip=''):
        """A box standing on z (its middle at x, y)."""
        s.box((x, y, z + h / 2), (w, d, h), mat, (rx, ry, rz) if rx or ry or rz else None, skip)
    def bb(s, x, y, z, w, d, h, mat, sides=None, skip='z'):
        """The same without its underside, its sides of something else."""
        if sides: s.box((x, y, z + h / 2), (w, d, h), sides, None, 'zZ'); s.box((x, y, z + h / 2), (w, d, h), mat, None, 'xXyYz')
        else: s.box((x, y, z + h / 2), (w, d, h), mat, None, skip)
    def pole(s, x, y, z0, z1, r, mat, seg=6, r1=None, dx=0, dy=0): s.cyl((x, y, z0), (x + dx, y + dy, z1), r, r1 if r1 is not None else r, mat, seg)
    def bar(s, p, q, r, mat, seg=5, r1=None): s.cyl(p, q, r, r1 if r1 is not None else r, mat, seg)
    def legs(s, x, y, w, d, h, t, mat, z=0, splay=0.0, round_=False):
        for i in (-1, 1):
            for j in (-1, 1): s.cyl((x + i * (w / 2 + splay), y + j * (d / 2 + splay), z), (x + i * w / 2, y + j * d / 2, z + h), t * .6, t * .7, mat, 6 if round_ else 4, False)
    def pot(s, x, y, z, w, h, mat, shape='jar', seg=9, fill=None, lid=None, ears=0, decor=None):
        P = PROF[shape]; s.lathe((x, y, z), [(r * w, v * h) for r, v in P], mat, seg)
        if decor: n = 1 if shape != 'pithos' else 2; s.lathe((x, y, z), [((r * 1.02 + .002) * w, v * h) for r, v in P[n:n + 2]], decor, seg)
        rim = P[-1][0] * w if P[-1][0] > .05 else .4 * w
        if fill: s.cyl((x, y, z + h * .86), (x, y, z + h * .90), rim * .84, rim * .84, fill, seg)
        elif shape in ('jar', 'pithos', 'cook', 'urn', 'round', 'tripod', 'aryb', 'vase', 'amph', 'bottle'): s.poly([(x + rim * .8 * cos(TAU * i / 6), y + rim * .8 * sin(TAU * i / 6), z + h * .955) for i in range(6)], 'black')
        if lid: s.lathe((x, y, z + h), [(rim * 1.1, 0), (rim * .7, h * .07), (rim * .16, h * .10), (rim * .20, h * .16), (0, h * .18)], lid, seg)
        for i in range(ears): a = TAU * i / ears; r = .46 * w; s.torus((x + r * cos(a) * .9, y + r * sin(a) * .9, z + h * .66), h * .10, h * .024, mat, 6, 4, up='x' if abs(cos(a)) < .5 else 'y')
        if shape == 'tripod': [s.cyl((x + .36 * w * cos(a), y + .36 * w * sin(a), z), (x + .24 * w * cos(a), y + .24 * w * sin(a), z + h * .4), w * .05, w * .09, mat, 5) for a in (.5, 2.6, 4.7)]
    def basket(s, x, y, z, w, h, mat, fill=None, seg=9, flare=.12, handle=False, lid=None, heap=.16):
        r0, r1 = w / 2 * (1 - flare), w / 2; s.lathe((x, y, z), [(r0, 0), (r1, h * .94), (r1 * 1.04, h), (r1 * .92, h)] + ([] if fill or lid else [(r0 * .9, h * .12), (0, h * .12)]), mat, seg)
        if fill: s.dome(x, y, z + h * .84, r1 * .93, r1 * .93, h * .16 + w * heap, fill, seg)
        if lid: s.lathe((x, y, z + h), [(r1 * 1.06, 0), (r1 * .9, w * .10), (0, w * .20)], lid, seg)
        if handle: s.torus((x, y, z + h * .9), r1 * .92, w * .025, mat, 8, 4, (0, PI), 'y')
    def dome(s, x, y, z, rx, ry, h, mat, seg=9, rings=2, rough=0.0):
        """A heap: half an egg, open below."""
        mat = grained(mat)
        s.lathe((x, y, z), [(1, 0)] + [(cos(PI / 2 * i / (rings + 1)), h * sin(PI / 2 * i / (rings + 1))) for i in range(1, rings + 1)] + [(0, h)], mat, seg, scale=(rx, ry), flute=(lambda a: 1 + rough * sin(a * 3 + 1) * .5 + rough * sin(a * 5)) if rough else None)
    def sack(s, x, y, z, w, h, mat='canvas', fill=None, tilt=0, seg=8):
        with s.at(x, y, z, tilt):
            if fill: s.lathe((0, 0, 0), [(.40 * w, 0), (.52 * w, .22 * h), (.50 * w, .66 * h), (.42 * w, .84 * h), (.50 * w, .92 * h), (.40 * w, .96 * h)], mat, seg, scale=(1, .86)); s.dome(0, 0, .84 * h, .42 * w, .36 * w, .16 * h, fill, seg, 1)
            else: s.lathe((0, 0, 0), [(.40 * w, 0), (.52 * w, .24 * h), (.48 * w, .62 * h), (.14 * w, .84 * h), (.09 * w, .88 * h), (.18 * w, h), (0, .97 * h)], mat, seg, scale=(1, .86)); s.cyl((0, 0, .845 * h), (0, 0, .895 * h), .12 * w, .12 * w, 'rope', 6, False)
    def bale(s, x, y, z, w, d, h, mat='canvas', cord='rope', rz=0):
        with s.at(x, y, z, rz): s.box((0, 0, h / 2), (w, d, h), mat, None, 'z'); [s.box((i * w * .26, 0, h / 2), (.03, d + .02, h + .02), cord, None, 'z') for i in (-1, 1)]; s.box((0, 0, h / 2), (w + .02, .03, h + .02), cord, None, 'z')
    def roll(s, p, q, r, mat, end=None, seg=8): s.cyl(p, q, r, r, mat, seg, end is None); end and [s.cyl(a, np.array(a) + (np.array(a) - np.array(c)) * 1e-4, r, r * .999, end, seg) for a, c in ((p, q), (q, p))]
    def coil(s, x, y, z, r, n=3, t=.045, mat='ropet'):
        for i in range(n): s.torus((x, y, z + t * (1 + 1.75 * i)), r * (1 - .05 * (i % 2)), t, mat, 10, 4, up='z')
    def barrel(s, x, y, z, w=.6, h=.86, mat='oak', hoop='iron', lying=None, seg=10, top=None):
        P = [(.40 * w, 0), (.48 * w, .25 * h), (.50 * w, .5 * h), (.48 * w, .75 * h), (.40 * w, h)]
        if lying is None:
            s.lathe((x, y, z), P, mat, seg); s.poly([(x + .39 * w * cos(TAU * i / seg), y + .39 * w * sin(TAU * i / seg), z + h * .96) for i in range(seg)], top or mat)
            for v, r in ((.10, .445), (.28, .49), (.72, .49), (.90, .445)): s.cyl((x, y, z + v * h - .02), (x, y, z + v * h + .02), r * w * 1.01, r * w * 1.01, hoop, seg, False)
        else:
            m = Th(); m.barrel(0, 0, 0, w, h, mat, hoop, None, seg, top); s.add(m, (x, y, z + .5 * w), (0, PI / 2, lying))
    def add(s, m, at=(0, 0, 0), rot=(0, 0, 0), k=1.0):
        """Another thing set into this one."""
        R = rotm(rot); o = np.array(at, float)
        for g, (Ps, Ns, Us) in m.t.items():
            e = s.t.setdefault(g, ([], [], []))
            for P, N, U in zip(Ps, Ns, Us): e[0].append((s.R @ ((R @ (P * k).T).T + o).T).T + s.o); e[1].append((s.R @ (R @ N.T)).T); e[2].append(U)
    def skin(s, tris, mat, uv, both=True):
        """Triangles sharing one picture without a break between them."""
        P = np.array([p for q in tris for p in q], float); m = MATS[mat]['m']; U = np.array([uv(p) for p in P], float) / m * (1, -1); N = np.cross(P[1::3] - P[::3], P[2::3] - P[::3]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); N = np.repeat(N, 3, 0)
        s._put(mat, P, N, U)
        if both: k = np.arange(len(P)).reshape(-1, 3)[:, ::-1].ravel(); s._put(mat, P[k], -N[k], U[k])
    def sheet(s, a, b, c, d, mat, both=True):
        """A picture shown once: corners anticlockwise from below left."""
        s.poly([a, b, c, d], mat, [(0, 0), (1, 0), (1, 1), (0, 1)], None, both)
    def hangcloth(s, x, y, z0, z1, w, mat, folds=3, dep=.05, n=None):
        """Cloth hanging, in folds, seen from both sides."""
        n = folds * 2; X = [(-w / 2 + w * i / n, dep * (1 if i % 2 else -1)) for i in range(n + 1)]
        for (a, p), (b, q) in zip(X, X[1:]): s.poly([(x + a, y + p, z0), (x + b, y + q, z0), (x + b, y + q * .5, z1), (x + a, y + p * .5, z1)], mat, None, None, True)
    def awning(s, w, y0, z0, y1, z1, mat, n=6, sag=.0, val=.22, x=0):
        """An awning from (y0, z0) at the back to (y1, z1) in front, with a scalloped edge."""
        A, B, C, D = (x - w / 2, y1, z1), (x + w / 2, y1, z1), (x + w / 2, y0, z0), (x - w / 2, y0, z0); L = math.hypot(y1 - y0, z1 - z0); m = MATS[mat]['m']
        for i in range(n):
            a, b = i / n, (i + 1) / n; xa, xb = x - w / 2 + w * a, x - w / 2 + w * b; u0, u1 = w * a / m, w * b / m; s.poly([(xa, y1, z1), (xb, y1, z1), (xb, y0, z0), (xa, y0, z0)], mat, [(u0, 0), (u1, 0), (u1, L / m), (u0, L / m)], None, True)
            if val: s.poly([(xa, y1, z1), (xa + .1 * (xb - xa), y1 - .01, z1 - val * .8), ((xa + xb) / 2, y1 - .01, z1 - val), (xa + .9 * (xb - xa), y1 - .01, z1 - val * .8), (xb, y1, z1)], mat, [(u0, 0), (u0, -.2), ((u0 + u1) / 2, -.25), (u1, -.2), (u1, 0)], None, True)
    def flame(s, x, y, z, h=.3, w=None): w = w or h * .5; s.lathe((x, y, z), [(w * .30, 0), (w * .50, h * .25), (w * .28, h * .6), (0, h)], 'Fire', 5)
    def logs(s, x, y, z, n=4, L=.7, r=.05, mat='bark', end='palew'):
        for i in range(n): a = PI * i / n + .2; s.cyl((x - cos(a) * L / 2, y - sin(a) * L / 2, z + r + .02 * i), (x + cos(a) * L / 2, y + sin(a) * L / 2, z + r * 1.6 + .02 * i), r, r * .9, mat, 5)
    def stones(s, x, y, z, r, n=8, k=.13, mat='stone', flat=.8):
        for i in range(n): a = TAU * i / n; s.blob((x + r * cos(a), y + r * sin(a), z + k * .5 * flat), (k * s.r.uniform(.8, 1.15), k * s.r.uniform(.7, 1.0), k * flat), mat, 6, .14, i + 1)
    def net(s, w, h, x=0, y=0, z=0, n=7, m=5, sag=.12, mat='rope', t=.012):
        """A net spread on a rack: its cords as flat strips."""
        f = lambda a, b: (x - w / 2 + w * a, y + .03 * sin(a * 9 + b * 5), z + h * (1 - b) - sag * sin(PI * a) * (1 - b * .3))
        for i in range(-m, n + 1):
            for d in (1, -1):
                P = [((i + q if d > 0 else i + m - q) / n, q / m) for q in range(m + 1)]; P = [p for p in P if -1e-6 <= p[0] <= 1 + 1e-6]
                for a, b in zip(P, P[1:]): p, q = f(*a), f(*b); s.poly([p, q, (q[0] + t * 1.6, q[1], q[2]), (p[0] + t * 1.6, p[1], p[2])], mat, None, None, True)

    # ---- beasts, figures, leaves
    def beast(s, x, y, L=.9, h=.6, mat='hide', rz=0, leg=.45, head=.16, neck=.25, ear=.05, horn=None, tail=.25, belly=.17, snout=None, up=.5, z=0, lie=False):
        """Something on four legs, looking toward -y. leg: share of its height that is leg; up: how high the neck is held."""
        with s.at(x, y, z, rz):
            hb = h * (leg if not lie else .02); b = belly; s.blob((0, 0, hb + b), (b * .92, L * .34, b), mat, 8, .03)
            if not lie: [s.cyl((i * b * .55, j * L * .22, 0), (i * b * .5, j * L * .20, hb + b * .6), b * .20, b * .34, mat, 5, False) for i in (-1, 1) for j in (-1, 1)]
            else: [s.blob((i * b * .8, j * L * .2, b * .25), (b * .28, L * .16, b * .25), mat, 6) for i in (-1, 1) for j in (-1, 1)]
            p0 = (0, -L * .26, hb + b * 1.25); p1 = (0, -L * .30 - neck * (1 - up), hb + b * 1.2 + neck * up); s.cyl(p0, p1, b * .62, head * .55, mat, 7, False); s.blob((0, p1[1] - head * .35, p1[2] + head * .1), (head * .42, head * .72, head * .44), mat, 7)
            s.cyl((0, p1[1] - head * .8, p1[2]), (0, p1[1] - head * 1.2, p1[2] - head * .06), head * .28, head * .24, snout or mat, 6); [s.poly([(i * head * .34, p1[1], p1[2] + head * .36), (i * head * .56, p1[1] + .01, p1[2] + head * .36), (i * head * .56, p1[1] + ear * .4, p1[2] + head * .36 + ear)], mat, None, None, True) for i in (-1, 1)]
            if horn: [s.tube([(i * head * .22, p1[1], p1[2] + head * .4), (i * head * .5, p1[1] + horn[0] * .4, p1[2] + head * .4 + horn[1] * .7), (i * head * .6, p1[1] + horn[0], p1[2] + head * .4 + horn[1])], [.02, .014, .004], 'dark', 4) for i in (-1, 1)]
            if tail: s.cyl((0, L * .32, hb + b * 1.4), (0, L * .36 + tail * .5, hb + b * 1.4 - tail * .6), .022, .010, mat, 4)
    def bird(s, x, y, k=.2, mat='brown', rz=0, comb='red', beak='orange', neck=.8, tail=1.0, leg='orange', wing=None):
        with s.at(x, y, 0, rz):
            z = k * .8; s.blob((0, 0, z + k * .55), (k * .46, k * .74, k * .54), mat, 7); s.cyl((0, -k * .50, z + k * .7), (0, -k * .72, z + k * (.7 + neck)), k * .26, k * .15, mat, 6, False); s.blob((0, -k * .76, z + k * (.78 + neck)), k * .19, mat, 6); s.cyl((0, -k * .90, z + k * (.76 + neck)), (0, -k * 1.14, z + k * (.70 + neck)), k * .07, .001, beak, 4)
            if comb: s.box((0, -k * .76, z + k * (.99 + neck)), (k * .05, k * .22, k * .14), comb)
            for a in (-.35, 0, .35): s.poly([(-k * .12 + a * k * .3, k * .56, z + k * .6), (k * .12 + a * k * .3, k * .56, z + k * .6), (k * .14 + a * k, k * (.8 + .5 * tail), z + k * (.7 + .7 * tail)), (-k * .14 + a * k, k * (.8 + .5 * tail), z + k * (.7 + .7 * tail))], wing or mat, None, None, True)
            [s.cyl((i * k * .18, 0, 0), (i * k * .18, 0, z + k * .2), k * .045, k * .05, leg, 4, False) for i in (-1, 1)]; [s.blob((i * k * .40, k * .08, z + k * .6), (k * .12, k * .52, k * .32), wing or mat, 6) for i in (-1, 1)]
    def frond(s, x, y, z, L, a, droop=.5, w=.22, mat='~leaf', n=4, rise=.35):
        """A palm's leaf: bent, folded along its rib."""
        P = [(L * i / n, L * (rise * (i / n) * 1.6 - (droop + rise) * (i / n) ** 2)) for i in range(n + 1)]; ca, sa = cos(a), sin(a)
        for i in range(n):
            (r0, z0), (r1, z1) = P[i], P[i + 1]; w0, w1 = [w * L * sin(PI * min(.97, .10 + .9 * j / n)) ** .7 for j in (i, i + 1)]; w1 = w1 if i < n - 1 else .01; m0, m1 = (x + ca * r0, y + sa * r0, z + z0), (x + ca * r1, y + sa * r1, z + z1)
            for q in (-1, 1): e0, e1 = (m0[0] - sa * w0 * q, m0[1] + ca * w0 * q, m0[2] - w0 * .45), (m1[0] - sa * w1 * q, m1[1] + ca * w1 * q, m1[2] - w1 * .45); F = [m0, m1, e1, e0] if q < 0 else [m0, e0, e1, m1]; s.poly(F, mat, [(r0 / .5, 0), (r1 / .5, 0), (r1 / .5 + .1, .45), (r0 / .5 + .1, .45)] if q < 0 else [(r0 / .5, 0), (r0 / .5 + .1, .45), (r1 / .5 + .1, .45), (r1 / .5, 0)])
    def blade(s, x, y, z, L, a, lean=.4, w=.06, mat='~leafg'):
        """A long upright leaf."""
        ca, sa = cos(a), sin(a); m = (x + ca * L * lean * .4, y + sa * L * lean * .4, z + L * .62); e = (x + ca * L * lean, y + sa * L * lean, z + L * (1 - lean * .35)); s.poly([(x - sa * w * .5, y + ca * w * .5, z), (x + sa * w * .5, y - ca * w * .5, z), (m[0] + sa * w, m[1] - ca * w, m[2]), (m[0] - sa * w, m[1] + ca * w, m[2])], mat, None, None, True); s.poly([(m[0] - sa * w, m[1] + ca * w, m[2]), (m[0] + sa * w, m[1] - ca * w, m[2]), e], mat, None, None, True)
    def bush(s, x, y, z, r, mat='~foli', n=5, squash=.8, rough=.14, seg=8):
        """A crown of leaves: a few eggs together."""
        s.blob((x, y, z), (r * .78, r * .78, r * .78 * squash), mat, seg, rough, 1)
        for i in range(n): a = TAU * i / n + .4; q = r * .52; s.blob((x + q * cos(a), y + q * sin(a), z + r * squash * (.10 if i % 2 else -.18)), (r * .52, r * .52, r * .46 * squash), mat, seg - 1, rough, i + 2)

    def on_leaves(s, n, k, mat, low=.75):
        """Stage 2.46: fruit where the leaves are: on the outside of the crown, half in it, more of it below than above. (It had been hung on a ball round the tree, wherever the leaves were.)"""
        P = np.concatenate([p.reshape(-1, 3, 3) for p in s.t['Foliage'][0]]); C = P.mean(1); N = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); mid = C.mean(0); lo, hi = C[:, 2].min(), C[:, 2].max(); q = np.random.RandomState(6); S = []
        O = C - mid; side = np.arctan2(O[:, 1], O[:, 0]); out = np.hypot(O[:, 0], O[:, 1])
        for i in range(n):
            a = TAU * (i * .618 % 1) - PI; z = lo + (hi - lo) * q.uniform(.08, low); near = (np.abs((side - a + PI) % TAU - PI) < .35) & (np.abs(C[:, 2] - z) < (hi - lo) * .2) & (N[:, 2] < .75)
            if near.any(): j = np.where(near)[0][out[near].argmax()]; p = C[j] + N[j] * k * .35; all(np.linalg.norm(p - e) > k * 1.6 for e in S) and S.append(p)
        s.R, was = np.eye(3), s.R; o, s.o = s.o, np.zeros(3); [s.blob(tuple(p), k, mat, 5) for p in S]; s.R, s.o = was, o

    # ---- done
    def ends(s): return s.bounds()


def write(path, groups, region_):
    """groups: {type: [(name, Th)]}. One file; its pictures lie beside it."""
    J = {'asset': {'version': '2.0', 'generator': 'Cape & Crown tools/towns/things'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'materials': [], 'accessors': [], 'bufferViews': [], 'buffers': [{}], 'extensionsUsed': ['KHR_mesh_quantization', 'EXT_texture_webp'],
         'images': [{'uri': region_ + '.webp', 'mimeType': 'image/webp'}, {'uri': region_ + '_n.webp', 'mimeType': 'image/webp'}], 'samplers': [{'magFilter': 9729, 'minFilter': 9987, 'wrapS': 33071, 'wrapT': 33071}], 'textures': [{'sampler': 0, 'extensions': {'EXT_texture_webp': {'source': i}}} for i in (0, 1)]}
    buf = bytearray(); mi = {}
    def acc(b, typ, ct, n, target, stride=None, **k):
        while len(buf) % 4: buf.append(0)
        v = {'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(b), 'target': target}
        if stride: v['byteStride'] = stride
        buf.extend(b); J['bufferViews'].append(v); J['accessors'].append(dict({'bufferView': len(J['bufferViews']) - 1, 'componentType': ct, 'count': n, 'type': typ}, **k)); return len(J['accessors']) - 1
    lin = lambda c: ((c + .055) / 1.055) ** 2.4
    def mat(n):
        if n not in mi:
            if n in ('Fire', 'Glow', 'Water'): c = {'Fire': (1, .56, .16), 'Glow': (1, .84, .52), 'Water': (.30, .54, .60)}[n]; m = {'name': n, 'pbrMetallicRoughness': {'baseColorFactor': [lin(v) for v in c] + [1], 'metallicFactor': 0, 'roughnessFactor': .4 if n == 'Water' else .9}}; n != 'Water' and m.update(emissiveFactor=[lin(v) for v in c])
            else: m = {'name': {'Things': 'Things', 'Bright': 'ThingsBright', 'Foliage': 'FoliageThings'}[n], 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicFactor': .4 if n == 'Bright' else 0, 'roughnessFactor': .4 if n == 'Bright' else .9}, 'normalTexture': {'index': 1, 'scale': .8}}
            if n == 'Foliage': m['doubleSided'] = True
            J['materials'].append(m); mi[n] = len(J['materials']) - 1
        return mi[n]
    A = lambda p: np.stack([p[:, 0], p[:, 2], -p[:, 1]], 1)
    for g, L in groups.items():
        J['scenes'][0]['nodes'].append(len(J['nodes'])); top = {'name': g.capitalize(), 'children': []}; J['nodes'].append(top)
        for name, me in L:
            prims = []
            for mn in ('Things', 'Bright', 'Foliage', 'Fire', 'Glow', 'Water'):
                if mn not in me.t: continue
                Ps, Ns, Us = me.t[mn]; P = np.round(A(np.concatenate(Ps)), 3).astype(np.float32); N = np.round(np.clip(A(np.concatenate(Ns)), -1, 1) * 127).astype(np.int8); U = np.round(np.concatenate(Us), 4).astype(np.float32)
                key = np.concatenate([np.round(P * 1000).astype(np.int64), N.astype(np.int64), np.round(U * 4096).astype(np.int64)], 1); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1); P, N, U = P[first], N[first], U[first]; n = len(P); N4 = np.zeros((n, 4), np.int8); N4[:, :3] = N
                tri = inv.reshape(-1, 3); tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
                if not len(tri): continue
                UQ = np.round(np.clip(U, 0, 1) * 65535).astype(np.uint16); pr = {'attributes': {'POSITION': acc(P.tobytes(), 'VEC3', 5126, n, 34962, min=[float(x) for x in P.min(0)], max=[float(x) for x in P.max(0)]), 'NORMAL': acc(N4.tobytes(), 'VEC3', 5120, n, 34962, 4, normalized=True), 'TEXCOORD_0': acc(UQ.tobytes(), 'VEC2', 5123, n, 34962, 4, normalized=True)}, 'material': mat(mn)}
                it = np.uint16 if n < 65535 else np.uint32; pr['indices'] = acc(tri.astype(it).tobytes(), 'SCALAR', 5123 if it is np.uint16 else 5125, tri.size, 34963); prims.append(pr)
            J['meshes'].append({'name': name, 'primitives': prims}); J['nodes'].append({'name': name, 'mesh': len(J['meshes']) - 1}); top['children'].append(len(J['nodes']) - 1)
    while len(buf) % 4: buf.append(0)
    J['buffers'][0]['byteLength'] = len(buf); j = json.dumps(J, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    with open(path, 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(buf))); f.write(struct.pack('<II', len(j), 0x4E4F534A)); f.write(j); f.write(struct.pack('<II', len(buf), 0x004E4942)); f.write(buf)
