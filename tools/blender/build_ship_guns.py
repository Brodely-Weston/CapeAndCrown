"""Stage 1.94: every gun in data/guns.json as a model to stand on a ship -> godot/assets/models/guns.glb.

    python tools/blender/build_ship_guns.py [--out godot/assets/models/guns.glb]          (Blender's bpy, numpy)

Life size, 1 unit = 1 m. Each gun is one mesh, Gun_<id>, with an empty Muzzle_<id> at its mouth. It points along +Y here (-Z in Godot).
Its origin is what it is mounted by:
  * a gun on a carriage: the deck under the inside of the ship's bulwark. Nothing of the carriage comes nearer the bulwark than 5 cm;
    the barrel reaches out over the port's sill (bore 54-80 cm above the deck).
  * a swivel gun (it has an empty Swivel_<id>): the socket in the top of the rail.
Far_<id> is the same gun as it looks from a ship's length or three away: about 100 triangles in two materials, for scripts/ship_guns.gd to draw beyond NEAR.
The same guns as in the pictures of tools/items/build_guns.py; change one, change the other.
"""
import bpy, math, os, sys
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tw_common import empty, export_glb, material, save_png
from hd_mesh import HB, Trim, V, noise2
import numpy as np

BRONZE, OLD, IRON, OAK, BORE, STRAP, PAINT = range(7)


def mats():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    n = 256; l, f = noise2(n, n, 40, 3, 5, 3), noise2(n, n, 6, 6, 6, 3); a = np.ones((n, n, 3)) * np.array([.45, .30, .175]) * (1 + .30 * (l - .5) + .12 * (f - .5))[..., None]
    return [material('Bronze', (.30, .155, .040), rough=.4, metal=.8), material('BronzeOld', (.105, .078, .036), rough=.45, metal=.8), material('IronGun', (.052, .047, .046), rough=.55, metal=.6), material('Wood', img=save_png('gun_oak', a)), material('DarkBore', (.004, .004, .004)), material('Iron', (.034, .031, .029)), material('GunPaint', (.235, .060, .036), rough=.8)]


class Gun(HB):
    """x: outboard (0 = the mount), y: sideways, z: up. (Turned to +Y as it is built.)"""
    def __init__(s): super().__init__(); s.wheels = []; s.paint = False; s.m0 = None; s.M = Matrix.Rotation(math.pi / 2, 4, 'Z'); s.muzzle = V(0, 0, 0)

    def barrel(s, L, r, m, z, out, rings=4, knob=True, swell=1.18, bore=.5, cup=None, mz=1.0, lift=0.0):
        """L long, its mouth `out` beyond the mount. cup: from this share of its length it widens to a chambered mouth, mz times as thick."""
        x0 = out - L; ax = V(math.cos(lift), 0, math.sin(lift)); o = V(x0, 0, z); at = lambda t: r * (1 - .36 * t) if cup is None or t < cup else r * mz * (1 + .06 * (t - cup))
        p = [(0, 0), (r * .8, 0), (r * 1.08, .025), (r * 1.08, .075), (at(.07 / L), .09)]; marks = sorted([((i + .7) / rings * .86 * L, 1) for i in range(rings)] + ([(cup * L, 2)] if cup else []))
        for d, k in marks:
            q = at(d / L)
            if k == 1: p += [(q, d - .032), (q * 1.13, d - .020), (q * 1.13, d + .020), (q, d + .032)]
            else: p += [(at(cup - .001), d - .01), (at(cup + .001), d + .05)]
        e = at(1) * (swell if cup is None else 1.10); b = at(1) * bore; p += [(at(.95), L * .95), (e * .97, L - .045), (e, L - .03), (e, L - .006), (e * .93, L), (b * 1.08, L)]; p = [p[0]] + sorted(p[1:-1], key=lambda q: q[1]) + [p[-1]]
        s.lathe(p, o, ax, 18, m); s.lathe([(b * 1.08, 0), (b, -.02), (b, -.22), (0, -.22)], o + ax * L, ax, 14, BORE)
        if knob: s.lathe([(0, -r * .98), (r * .30, -r * .90), (r * .42, -r * .62), (r * .30, -r * .34), (r * .20, -r * .22), (r * .22, 0)], o, ax, 12, m, hard=1.3)
        s.muzzle = o + ax * L; s.L, s.r, s.x0, s.z = L, r, x0, z; return x0

    def trunnions(s, m, x, r, w): s.cyl((x, -w, s.z - .02), (x, w, s.z - .02), r, seg=10, m=m)
    def dolphins(s, m, xs, z, l=.22, h=.12, r=.022):
        for x in xs: s.tube([(x, 0, z), (x + l * .15, 0, z + h * .8), (x + l * .5, 0, z + h), (x + l * .85, 0, z + h * .8), (x + l, 0, z)], r, 6, m)

    def wheel(s, x, y, R, w=.085):
        s.lathe([(0, -w * .5), (R * .97, -w * .5), (R, -w * .4), (R, w * .4), (R * .97, w * .5), (0, w * .5)], (x, y, R), (0, 1, 0), 20, OAK); s.lathe([(R + .004, -w * .30), (R + .010, -w * .30), (R + .010, w * .30), (R + .004, w * .30)], (x, y, R), (0, 1, 0), 20, STRAP)
        s.cyl((x, y - w * .95, R), (x, y + w * .95, R), R * .20, seg=10, m=OAK)
        for q in (-1, 1): s.box((x, y + q * w * .55, R), (R * 1.55, .014, R * .13), rot=(0, .5, 0), m=STRAP, bev=0); s.box((x, y + q * w * .55, R), (R * .13, .014, R * 1.55), rot=(0, .5, 0), m=STRAP, bev=0); s.cyl((x, y + q * w * .7, R), (x, y + q * w * 1.08, R), .022, seg=8, m=STRAP)

    def carriage(s, R=.38, m=BRONZE):
        """Two cheeks stepped down to a tail on the deck, on one pair of wheels: a ship's gun of 1500."""
        z, r = s.z, s.r; w = r * 1.12 + .055; xb = s.x0; tail = xb - .28; tr = max(xb + .40 * s.L, -.62) if xb + .40 * s.L < -.18 else -.24; f = -.17 if r > .215 else -.06
        O = [(f, z - .34), (f, z - .06), (f - .05, z - .015), (tr - .22, z - .015), (tr - .26, z - .09), (tr - .50, z - .09), (tr - .55, z - .17), (tail + .22, .20), (tail, .15), (tail, .02), (tail + .20, .012), (tr - .55, z - .40)]
        for q in (-1, 1):
            s.plate(O, .072, (0, q * w, 0), (1, 0, 0), (0, 0, 1), m=OAK, seed=q + 1); s.tube([(tr + .10, q * w, z - .012), (tr + .07, q * w, z + r * .34), (tr, q * w, z + r * .52), (tr - .07, q * w, z + r * .34), (tr - .10, q * w, z - .012)], .017, 6, STRAP)
            s.box((tr, q * (w + .040), z - .16), (.05, .010, .28), m=STRAP, bev=0); s.box((tail + .13, q * (w + .038), .11), (.05, .010, .17), m=STRAP, bev=0)
        s.trunnions(m, tr, max(.030, r * .30), w + .045); s.box((tail + .12, 0, .10), (.12, w * 2 - .07, .12), m=OAK); s.box((tr - .42, 0, z - .30), (.10, w * 2 - .07, .13), m=OAK); s.box((f - .10, 0, z - .30), (.09, w * 2 - .07, .12), m=OAK)
        s.plate([(-.16, -.035), (.16, -.035), (-.16, .055)], .11, (xb + .20, 0, z - r - .02), (1, 0, 0), (0, 0, 1), m=OAK)                                  # the quoin
        ax = min(f - R - (.06 if r > .215 else .02), tr + .05); s.box((ax, 0, R), (.12, w * 2 + .10, .13), m=OAK); [s.wheel(ax, q * (w + .115), R) for q in (-1, 1)]; s.wheels = [(ax, q * (w + .115), R) for q in (-1, 1)]; [s.ring((tail + .10, q * (w + .055), .10), .035, .008, (0, 1, 0), 10, 5, STRAP) for q in (-1, 1)]

    def truck(s, m):
        """A low bed on four small wheels."""
        z, r = s.z, s.r; w = r * 1.10 + .05; f, b = -.06, s.x0 + .10; h = z - .02; R = .13
        for q in (-1, 1): s.plate([(f, .10), (f, h - .02), (f - .5, h), ((f + b) / 2, h - .04), (b, h * .62), (b, .10)], .075, (0, q * w, 0), (1, 0, 0), (0, 0, 1), m=OAK); [s.box((x, q * (w + .040), h * .5), (.045, .010, h * .7), m=STRAP, bev=0) for x in (f - .35, b + .30)]
        s.box(((f + b) / 2, 0, h - r - .055), (f - b - .06, w * 2 - .07, .06), m=OAK)
        for x in (f - .20, b + .22): s.box((x, 0, R), (.10, w * 2 + .10, .10), m=OAK); [s.lathe([(0, -.04), (R, -.04), (R, .04), (0, .04)], (x, q * (w + .095), R), (0, 1, 0), 14, OAK) for q in (-1, 1)]; [s.cyl((x, q * (w + .13), R), (x, q * (w + .165), R), .025, seg=8, m=STRAP) for q in (-1, 1)]

    def bed(s, x0, x1, w, h, straps):
        """A baulk hollowed to take the gun, on runners flat on the deck, the gun held down with iron."""
        z, r = s.z, s.r
        for q in (-1, 1): s.box(((x0 + x1) / 2, q * w * .36, .07), (x1 - x0, w * .20, .14), m=OAK); s.plate([(x0, .14), (x1, .14), (x1, h), (x0 + .15, h), (x0, h - .10)], w * .27, (0, q * w * .37, 0), (1, 0, 0), (0, 0, 1), m=OAK)
        s.box(((x0 + x1) / 2, 0, .20), (x1 - x0 - .02, w * .6, .12), m=OAK)
        for x in straps: a = r * 1.10; s.tube([(x, -w * .42, h - .02), (x, -a, z + r * .30), (x, -a * .72, z + a * .74), (x, 0, z + a), (x, a * .72, z + a * .74), (x, a, z + r * .30), (x, w * .42, h - .02)], .022, 6, STRAP); [s.box((x, q * (w * .505 + .004), h * .55), (.06, .010, h * .62), m=STRAP, bev=0) for q in (-1, 1)]

    def swivel(s, r):
        """The iron fork it turns in; its pin goes down into the socket in the rail."""
        z = s.z; s.cyl((0, 0, -.16), (0, 0, z - r * 1.35 - .06), .021, seg=8, m=STRAP); s.lathe([(.05, 0), (.05, .02), (.022, .035)], (0, 0, 0), seg=10, m=STRAP); y = r * 1.10 + .025; s.tube([(0, -y, z + .045), (0, -y, z - r * .5), (0, -y * .62, z - r * 1.25), (0, 0, z - r * 1.35 - .05), (0, y * .62, z - r * 1.25), (0, y, z - r * .5), (0, y, z + .045)], .021, 8, STRAP)
        for q in (-1, 1): s.lathe([(0, 0), (.036, 0), (.036, .02), (0, .028)], (0, q * (y + .012), z), (0, q, 0), 10, STRAP)
        s.cyl((0, -y, z), (0, y, z), .022, seg=8, m=STRAP); s.sw = True

    def chamber(s, m, c, r):
        """An open breech, with a mug of powder wedged in it."""
        x, z = s.x0, s.z
        for q in (-1, 1): s.box((x - .15, q * r * .92, z - r * .1), (.36, r * .30, r * 1.15), m=m, bev=.008)
        s.box((x - .355, 0, z - r * .1), (.07, r * 2.14, r * 1.15), m=m, bev=.008); s.box((x - .15, 0, z - r * .62), (.36, r * 1.7, r * .22), m=m, bev=0); s.lathe([(0, 0), (r * .58, 0), (r * .66, .02), (r * .66, .22), (r * .50, .25), (r * .46, .30), (0, .30)], (x - .305, 0, z + r * .06), (1, 0, 0), 12, c)
        s.tube([(x - .24, 0, z + r * .66), (x - .24, 0, z + r * 1.45), (x - .10, 0, z + r * 1.45), (x - .10, 0, z + r * .66)], .012, 6, c); s.box((x - .312, 0, z + r * .02), (.022, r * 1.3, r * .9), m=OAK, bev=0); return x - .39

    def tail(s, m, x, n=.62): s.tube([(x, 0, s.z), (x - n * .55, 0, s.z + .005), (x - n, 0, s.z + .05)], [.024, .019, .015], 8, m); s.lathe([(0, -.035), (.028, -.018), (.034, 0), (.028, .018), (0, .035)], (x - n, 0, s.z + .05), (1, 0, 0), 8, m, hard=1.5)


# ---- Stage 2.81: the guns of tools/data/guns_table.py, each made from its line there
def naval(g, L):
    """The sea carriage of 1620 to 1860: two cheeks cut down in steps, on four small trucks, painted red."""
    z, r = g.z, g.r; w = r * 1.02 + .055; th = .085 + r * .10; tr = g.x0 + .44 * L; f = min(-.07, tr + .42 + r); b = min(g.x0 + .02, tr - .55, f - .80); R0, R1 = .165 + r * .18, .145 + r * .14; h = z - .01; n = (tr - .16 - b) / 3; lo = R1 + .03
    O = [(f, lo), (f, h - .05), (f - .05, h), (tr - .16, h), (tr - .17, h - .085), (tr - .16 - n, h - .085), (tr - .17 - n, h - .17), (tr - .16 - 2 * n, h - .17), (tr - .17 - 2 * n, h - .255), (b, h - .255), (b, lo)]
    for q in (-1, 1):
        g.plate(O, th, (0, q * w, 0), (1, 0, 0), (0, 0, 1), m=PAINT); g.tube([(tr + .11, q * w, h), (tr + .08, q * w, h + r * .26), (tr, q * w, h + r * .38), (tr - .08, q * w, h + r * .26), (tr - .11, q * w, h)], .018, 5, STRAP)
        g.ring((b + .22, q * (w + th / 2 + .012), h - .33), .038, .009, (0, 1, 0), 9, 4, STRAP); g.ring((f - .14, q * (w + th / 2 + .012), h - .22), .034, .008, (0, 1, 0), 9, 4, STRAP)
    W = w + th / 2 + .055
    for x, R in ((f - .17, R0), (b + .17, R1)):
        g.box((x, 0, R), (.13, W * 2, .12), m=PAINT, bev=.012)
        for q in (-1, 1): g.lathe([(0, -.045), (R * .96, -.045), (R, -.03), (R, .03), (R * .96, .045), (0, .045)], (x, q * W, R), (0, 1, 0), 14, PAINT); g.cyl((x, q * (W + .04), R), (x, q * (W + .075), R), .030, seg=7, m=STRAP)
    g.box((f - .06, 0, h - .30), (.08, w * 2 - th + .01, .18), m=PAINT, bev=.01); g.box(((b + tr) / 2 - .05, 0, h - .38), (tr - b, r * 1.5, .05), m=PAINT, bev=.01)
    g.plate([(-.20, -.04), (.20, -.04), (-.20, .05)], r * .9, (g.x0 + .24, 0, max(h - .30, z - r - .03)), (1, 0, 0), (0, 0, 1), m=OAK); g.cyl((g.x0 - .12, 0, max(h - .30, z - r - .03)), (g.x0 + .05, 0, max(h - .30, z - r - .03)), .022, seg=6, m=OAK)
    g.trunnions(g.m0, tr, max(.032, r * .34), w + th / 2 + .03); g.wheels = [(x, q * W, R) for x, R in ((f - .17, R0), (b + .17, R1)) for q in (-1, 1)]; g.paint = True


def slide(g, L):
    """A carronade's: its bed slides back on a plank that turns on a bolt at the port, its after end on two rollers."""
    z, r = g.z, g.r; w = r * 1.5 + .10; f, b = -.15, g.x0 - .42; t = z - r - .17
    for q in (-1, 1): g.box(((f + b) / 2, q * w * .33, t - .11), (f - b, w * .26, .11), m=PAINT, bev=.01)
    for x in (f - .06, b + .08): g.box((x, 0, t - .11), (.12, w * .95, .10), m=PAINT, bev=.01)
    g.box((f - .10, 0, (t - .17) / 2), (.20, w * .8, t - .17), m=OAK, bev=.012); g.cyl((f - .10, 0, .02), (f - .10, 0, t - .03), .030, seg=8, m=STRAP)                                        # the block at the port it turns on
    for q in (-1, 1): g.box((b + .16, q * w * .36, (t - .16 + .11) / 2 + .04), (.10, .08, t - .25), m=PAINT, bev=.008); g.lathe([(0, -.04), (.095, -.04), (.095, .04), (0, .04)], (b + .16, q * w * .36, .095), (1, 0, 0), 12, OAK)
    x = g.x0 + L * .46 - max(0, r - .12) * 1.2; g.box(((g.x0 - .06 + min(-.20, x + L * .34)) / 2, 0, t - .01), (min(-.20, x + L * .34) - g.x0 + .06, w * .72, .09), m=PAINT, bev=.012)
    for q in (-1, 1): g.plate([(-.11, 0), (.11, 0), (.05, r * .62 + .06), (-.05, r * .62 + .06)], .035, (x, q * r * .42, t + .03), (1, 0, 0), (0, 0, 1), m=STRAP)
    g.cyl((x, -r * .55, t + r * .50 + .05), (x, r * .55, t + r * .50 + .05), .028, seg=8, m=STRAP); g.cyl((g.x0 - .03, 0, t + .02), (g.x0 - .03, 0, z - r * .5), .020, seg=7, m=STRAP); g.ring((g.x0 - .03, 0, t + .10), .055, .010, (0, 0, 1), 9, 4, STRAP); g.paint = True


def hooped(g, L, r, z, out, n, chamber=True, mouth=.72):
    """Staves and hoops of iron, a loose chamber behind."""
    o = V(out - L, 0, z); p = [(r, 0)]; k = min(.040, L / n * .36); g.m0 = IRON
    for i in range(n): d = .06 + i * (L - .12) / (n - 1); p += [(r, d - k), (r * 1.15, d - k * .75), (r * 1.15, d + k * .75), (r, d + k)]
    g.lathe([(0, 0)] + p + [(r * 1.15, L), (r * mouth, L)], o, (1, 0, 0), 16, IRON); g.lathe([(r * mouth, 0), (r * (mouth - .03), -.02), (r * (mouth - .03), -.25), (0, -.25)], o + V(L, 0, 0), (1, 0, 0), 12, BORE)
    if chamber: c = r * .66; q = .20 + r * .8; g.lathe([(0, 0), (c * .92, 0), (c, .03), (c, q - .04), (c * .85, q), (0, q)], o - V(q, 0, 0), (1, 0, 0), 12, IRON); g.ring(o + V(-q * .5, 0, c), .045, .011, (0, 1, 0), 9, 4, IRON)
    g.muzzle = o + V(L, 0, 0); g.x0, g.r, g.z, g.L = o.x, r, z, L; return .20 + r * .8 if chamber else 0.0


def table_gun(k, t):
    """The gun of one line of the table."""
    def make(g):
        metal, mount, L, r, x = t[5], t[6], t[7], t[8], t[13]; m = {'bronze': OLD if sum(map(ord, k)) % 3 == 0 else BRONZE, 'iron': IRON, 'castiron': IRON}[metal]; g.m0 = m; late = t[2] >= 1690; rings = x.get('rings', 3 if late else max(2, min(9, round(L * 2.2)))); cup = dict(cup=.42, mz=1.28, bore=.76)
        if mount.startswith(('swivel', 'hoop_swivel')):
            out = L * .60
            if mount == 'hoop_swivel': hooped(g, L, r, .36, out, 11, False, .55); tx = g.x0; g.swivel(r * 1.05); g.tail(IRON, tx, .5); return
            kw = cup if mount == 'swivel_cup' else dict(swell=1.55 if mount == 'swivel_flare' else 1.3 if late else 1.2); g.barrel(L, r, m, .36, out, knob=False, rings=min(rings, 4), **kw)
            tx = g.chamber(m, IRON if m != IRON else IRON, r) if t[13].get('load') == 'breech' else g.x0
            g.swivel(r * (1.1 if mount == 'swivel_cup' else .95)); g.tail(m, tx, min(.62, .30 + L * .18))
            if mount == 'swivel_flare': g.dolphins(m, (-.30, -.02), .36 + r * .85, .16, .07, .011)
            return
        if mount == 'hoop': q = hooped(g, L, r, max(.545, .36 + r * 1.15), min(.62, L * .38), max(7, round(L * 6))); g.bed(g.x0 - q - .18, -.07, r * 2.6 + .10, g.z - .07, (g.x0 + L * .22, g.x0 + L * .55) if L > 1.5 else (g.x0 + L * .35,)); g.box((g.x0 - q - .08, 0, g.z - .04), (.12, r * 2.4, r * 1.7), m=OAK); return
        if mount == 'hoop_wheels':
            q = hooped(g, L, r, .66, .72, 13); w = r * 2.5; b = g.x0 - q - .30; g.box(((b - .07) / 2, 0, .66 - r * .95), (-.07 - b, w, r * .95), m=OAK, bev=.02); g.box((b + .16, 0, .66), (.16, w * .9, r * 2.0), m=OAK); g.box((b + .30, 0, .17), (.14, w * .8, .34), m=OAK)
            for X in (g.x0 + L * .2, g.x0 + L * .5): a = r * 1.2; g.tube([(X, -w / 2 - .01, .66 - r * .6), (X, -a, .66 + r * .3), (X, -a * .7, .66 + a * .74), (X, 0, .66 + a), (X, a * .7, .66 + a * .74), (X, a, .66 + r * .3), (X, w / 2 + .01, .66 - r * .6)], .020, 5, STRAP)
            g.cyl((-.42, -w / 2 - .18, .30), (-.42, w / 2 + .18, .30), .05, seg=8, m=OAK); [g.wheel(-.42, s * (w / 2 + .10), .30) for s in (-1, 1)]; g.wheels = [(-.42, s * (w / 2 + .10), .30) for s in (-1, 1)]; return
        if mount == 'claws':
            g.barrel(L, r, m, .50, .22, rings=5, swell=1.35, knob=False); g.box((-.27, 0, .24), (.38, .30, .30), m=OAK, bev=.02)
            for q in (-1, 1): g.tube([(g.x0 + .16, 0, .50), (g.x0 + .16, q * .10, .47), (g.x0 + .14, q * .17, .40)], .014, 5, STRAP); g.tube([(.10, 0, .50), (.10, q * .10, .46), (.06, q * .16, .39)], .014, 5, STRAP)
            return
        z = .62 + min(.09, r * .28) if not late else .68; out = {'naval': min(1.02, .46 + L * .19) if L > 1.3 else L * .44, 'slide': L * .5 + .06, 'truck': L * .20 + .16, 'bed_cup': .56, 'bed_breech': .95}.get(mount, min(1.35, .30 + L * .29)); g.m0 = m
        if mount == 'naval': g.barrel(L, r, m, z, out, rings=rings, swell=1.34 if late else 1.24, bore=.56 if L > 1.3 else .78); (g.dolphins(m, (g.x0 + L * .40,), z + r * .78, .20, .09, .016) if m != IRON and L > 1.5 else None); naval(g, L); (g.ring((g.x0 - r * .55, 0, z + r * .30), r * .30, r * .09, (0, 1, 0), 10, 5, m) if late and metal == 'castiron' else None); return
        if mount == 'slide': g.barrel(L, r, m, z, out, rings=2, swell=1.16, bore=.80); slide(g, L); return
        if mount == 'truck': g.barrel(L, r, m, .58 + r * .12, out, rings=rings, swell=1.06, knob=False, bore=.62); g.dolphins(m, (g.x0 + L * .55,), g.z + r * .82, .24, .12, .022); g.truck(m); return
        if mount == 'bed_cup': g.barrel(L, r, m, .44 + r * 1.05, out, rings=2, **cup); g.bed(g.x0 - .12, -.07, r * 2.7, g.z - .05, (g.x0 + L * .30,)); return
        if mount == 'bed_breech': g.barrel(L, r, m, .58, out, rings=5, knob=False, swell=1.15); g.chamber(m, m, r); g.bed(g.x0 - .62, -.07, r * 2.8 + .08, g.z - .06, (g.x0 + L * .25,)); return
        kw = cup if mount == 'carriage_cup' else dict(swell=1.2); g.barrel(L, r, m, z, out, rings=rings, **kw); (g.dolphins(m, (g.x0 + L * .42,), z + r * .78, .22, .11, .020) if r > .13 else None); g.carriage(.27 if r < .1 else min(.43, .33 + r * .35), m)
    make.__name__ = k; return make


sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../data')); from guns_table import T as TABLE
ADDED = [table_gun(k, t) for k, t in TABLE.items()]


def swivelled(g, L, r, m, out, c=None, tail=.62, **k): g.barrel(L, r, m, .36, out, knob=False, **k); x = g.chamber(m, c, r) if c is not None else g.x0; g.swivel(r * .92); g.tail(m, x, tail)

def berco(g): swivelled(g, 1.45, .105, BRONZE, .92, IRON, rings=3)
def serpentine(g): swivelled(g, 2.1, .070, IRON, 1.35, IRON, .5, rings=9, swell=1.35)
def cetbang(g): swivelled(g, 1.40, .095, OLD, .90, OLD, .70, rings=5, swell=1.55); g.dolphins(OLD, (-.16,), .45, .20, .09, .013)
def lela(g): swivelled(g, 1.85, .095, BRONZE, 1.10, None, .62, rings=6, swell=1.6); [g.lathe([(0, -.05), (.026, -.03), (.034, 0), (.026, .03), (0, .05)], (-.42 + i * .16, 0, .455), (1, 0, 0), 8, BRONZE, hard=1.5) for i in range(4)]
def falconet(g): g.barrel(2.1, .110, BRONZE, .60, .78, rings=3); g.carriage(.34)
def falcon(g): g.barrel(1.75, .135, BRONZE, .62, .75, rings=4, knob=False); g.chamber(BRONZE, IRON, .135); g.x0 -= .36; g.carriage(.36); g.x0 += .36
def camelete(g): g.barrel(1.45, .165, OLD, .62, .56, rings=2, cup=.42, mz=1.25, bore=.74); g.carriage(.35, OLD)
def camelo(g): g.barrel(1.75, .215, BRONZE, .69, .62, rings=2, cup=.40, mz=1.30, bore=.76); g.carriage(.40)
def saker(g): g.barrel(2.6, .155, BRONZE, .66, .95, rings=5); g.dolphins(BRONZE, (-.72,), .77); g.carriage(.38)
def demiculverin(g): g.barrel(2.8, .185, OLD, .69, 1.02, rings=6); g.dolphins(OLD, (-.78,), .83); g.carriage(.40, OLD)
def culverin(g): g.barrel(3.3, .205, BRONZE, .73, 1.25, rings=8); g.dolphins(BRONZE, (-.80,), .89); g.carriage(.43)
def basilisk(g): g.barrel(4.2, .195, OLD, .72, 1.65, rings=11, swell=1.35); g.dolphins(OLD, (-.95,), .87); g.carriage(.42, OLD)
def zarbzan(g): g.barrel(2.0, .125, BRONZE, .62, .76, rings=2, swell=1.35); g.carriage(.40)
def courser(g): g.barrel(3.0, .315, BRONZE, .66, 1.05, rings=4, bore=.6); g.dolphins(BRONZE, (-.75,), .90, .30, .14, .03); g.bed(g.x0 + .05, -.07, .92, .56, (-.45, -1.40)); g.trunnions(BRONZE, -.80, .085, .50)
def bombard(g):
    L, r = 1.85, .215; o = V(.62 - L, 0, .605); p = [(r, 0)]
    for i in range(11): d = .06 + i * (L - .12) / 10; p += [(r, d - .040), (r * 1.17, d - .030), (r * 1.17, d + .030), (r, d + .040)]
    g.lathe([(0, 0)] + p + [(r * 1.17, L), (r * .74, L)], o, (1, 0, 0), 18, IRON); g.lathe([(r * .74, 0), (r * .70, -.02), (r * .70, -.25), (0, -.25)], o + V(L, 0, 0), (1, 0, 0), 14, BORE); g.lathe([(0, 0), (.13, 0), (.145, .03), (.145, .36), (.12, .40), (0, .40)], o - V(.41, 0, 0), (1, 0, 0), 14, IRON); g.muzzle = o + V(L, 0, 0); g.x0, g.r, g.z, g.L = o.x, r, .605, L
    [g.ring(o + V(-.20, 0, .145), .05, .012, (0, 1, 0), 10, 5, IRON)]; g.bed(o.x - .62, -.07, .66, .525, (-.32, -.95)); g.box((o.x - .50, 0, .535), (.14, .60, .41), m=OAK); g.plate([(-.07, -.14), (.07, -.14), (.03, .16), (-.03, .16)], .16, (o.x - .435, 0, .585), (1, 0, 0), (0, 0, 1), m=OAK)
def bowlmouth(g):
    a = .12; ax = V(math.cos(a), 0, math.sin(a)); o = V(-.70, 0, .518); g.lathe([(0, 0), (.19, 0), (.215, .05), (.175, .10), (.175, .42), (.24, .47), (.24, .55), (.175, .60), (.175, .86), (.26, 1.00), (.305, 1.22), (.318, 1.30), (.318, 1.33), (.28, 1.33)], o, ax, 18, OLD); g.lathe([(.28, 0), (.22, -.22), (.12, -.42), (.12, -.50), (0, -.50)], o + ax * 1.33, ax, 14, BORE); g.muzzle = o + ax * 1.33; g.x0, g.r, g.z, g.L = o.x, .185, .548, 1.33
    g.dolphins(OLD, (-.34,), .72, .20, .09, .018); g.bed(-.86, -.07, .62, .47, (-.40,)); g.trunnions(OLD, -.20, .06, .36)
def general(g): g.barrel(2.3, .19, IRON, .62, .78, rings=7, swell=1.1, bore=.55); g.truck(IRON)
def hwangja(g): g.barrel(1.65, .130, OLD, .60, .62, rings=6, swell=1.05, knob=False); g.dolphins(OLD, (-.62,), .70, .24, .11, .02); g.truck(OLD)
def jija(g): g.barrel(2.1, .195, BRONZE, .63, .72, rings=9, swell=1.04, knob=False, bore=.6); g.dolphins(BRONZE, (-1.0, -.35), .80, .28, .14, .026); g.truck(BRONZE)

def far(g):
    """The gun as a few plain shapes: a tapered barrel, and what it stands on."""
    f = Gun(); ax = (V(*g.muzzle) - V(g.x0, 0, g.z)); L = ax.length; o = V(g.x0, 0, g.z); xs = [(g.M.inverted() @ V(*p)) for p in g.p]; m = g.m[0]; m = m if m in (BRONZE, OLD, IRON) else BRONZE
    f.lathe([(0, 0), (g.r * 1.06, 0), (g.r * .72, L * .92), (g.r * .85, L), (0, L)], o, ax.normalized(), 7, m)
    if getattr(g, 'sw', False): f.box((0, 0, g.z / 2 - .06), (.05, g.r * 2.3, g.z), m=IRON, bev=0); f.box((g.x0 - .32, 0, g.z), (.66, .05, .05), m=IRON, bev=0); return f
    x0, x1 = min(p.x for p in xs) + .02, -.08; w = g.r * 1.12 + .055 if not g.wheels else g.r * 1.12 + .055
    f.box(((x0 + x1) / 2, 0, g.z * .42), (x1 - x0, w * 2 + .06, g.z * (.42 if g.wheels else .62)), m=PAINT if g.paint else OAK, bev=0)
    for (x, y, R) in g.wheels: f.lathe([(0, -.05), (R, -.05), (R, .05), (0, .05)], (x, y, R), (0, 1, 0), 9, PAINT if g.paint else OAK)
    return f

GUNS = [berco, serpentine, falconet, falcon, bombard, camelete, camelo, saker, demiculverin, culverin, basilisk, courser, zarbzan, cetbang, lela, bowlmouth, general, hwangja, jija] + ADDED
if __name__ == '__main__':
    av = sys.argv; out = os.path.abspath(av[av.index('--out') + 1] if '--out' in av else os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/models/guns.glb')); M = mats(); root = empty('guns', (0, 0, 0))
    for f in GUNS:
        g = Gun(); f(g); id = f.__name__; o = g.build('Gun_' + id, M, root); fg = far(g); fg.build('Far_' + id, M, root); empty('Muzzle_' + id, tuple(g.M @ g.muzzle), o)
        if getattr(g, 'sw', False): empty('Swivel_' + id, (0, 0, 0), o)
        xs = [p[1] for p in g.p]; ys = [p[0] for p in g.p]; print('%-13s %5d triangles (%d far off)   inboard %.2f  outboard %.2f  wide %.2f  high %.2f  lowest %.2f' % (id, g.tris(), fg.tris(), -min(xs), max(xs), max(ys) - min(ys), max(p[2] for p in g.p), min(p[2] for p in g.p)))
    export_glb(out)
