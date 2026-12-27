"""Cape & Crown -- the detailed canoes, double canoes and the balsa raft (Stages 2.10 and 2.11), and the rowboat.

    python tools/blender/build_canoes.py --outdir godot/assets/models/ships [--only tomol]      (Blender's bpy, numpy)

They share the parts of build_ship_hd.py (rig, gear, shot damage, markers) but not her planked side: a hull here is a trunk hollowed out, a sheet of bark, or
a few planks sewn together, and there may be two or four of them under a platform. Markers besides the usual ones:
    Oar_<L|R>_<n>  with a child  Paddle_<L|R>_<n>  (the blade's tip):  a paddle, not an oar. Its own +Z runs up the shaft from the lower hand (the node) to the
                   grip (OarGrip_). The game seats whoever uses it facing forward (scripts/crew.gd, _paddle)
Blender axes: +X starboard, +Y bow, +Z up, waterline at Z = 0; 1 unit = 1 m.
"""
import bpy, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_ships as BS
import build_ship_hd as HD_
from build_ship_hd import Ship, Lines, V, HB, Trim, KIND
from mathutils import Matrix
from tw_common import empty, export_glb, material
from hd_mesh import junk_tex, skin_tex, spar_tex
from ship_rig import Rig
from canoes_table import CANOES

T = 'timber'


class CLines(Lines):
    """zg: height of her gunwale amidships; floor: of what people stand on inside. rise, kend: (stern, bow) how far gunwale and bottom climb to the ends. ends: how wide she is there (0 = sharp)."""
    def __init__(s, sp):
        sp = dict(dict(aft=[(.03, .02)], fore=[], box=.45, sharp=2.0, stern_w=0, bow_p=2.0, FB=sp['zg'], bulwark=sp['zg'] - sp['floor'], bow_rise=0, stern_rise=0, tmax=.5, ends=(0, 0), full=(2.0, 2.0), rake=.04, rake2=.04, flat=(.30, .70), curl=2.6, tiller=1), **sp); s.plat_ = sp.get('platform'); super().__init__(sp)
    def u(s, t): m = s.sp['tmax']; return ((m - t) / m, 0) if t < m else ((t - m) / (1 - m), 1)
    def half_beam(s, t): u, e = s.u(t); w = s.sp['ends'][e]; return s.B / 2 * (w + (1 - w) * max(0.0, 1 - u ** s.sp['full'][e]) ** .75)
    def keel_z(s, t):
        a, b = s.sp['flat']; D = s.sp['D']; k = s.sp['kend']
        if t < a: return -D + (k[0] + D) * ((a - t) / a) ** s.sp.get('kpow', 2.2)
        return -D + (k[1] + D) * ((t - b) / (1 - b)) ** s.sp.get('kpow', 2.2) if t > b else -D
    def sheer(s, t): u, e = s.u(min(1, max(0, t))); return s.sp['zg'] + s.sp['rise'][e] * u ** s.sp['curl']
    def main_deck(s, t): return max(s.sp['floor'], s.keel_z(min(1, max(0, t))) + .05)
    def W(s, t): return max(-.05, s.keel_z(t) + .03)
    def raw(s, t, z):
        t = min(1.0, max(0.0, t)); hb, zs, zk = s.half_beam(t), s.S(t), s.keel_z(t); v = min(1.0, max(0.0, (z - zk) / max(.01, zs - zk))); a = math.acos(1 - v); p = s.sp['box'] + .5 * abs(t - .5); x = hb * max(0.0, math.sin(a)) ** p * (1 + s.sp.get('flare', 0) * (v - 1)); y = s.y(t)
        if t > .8: y += (t - .8) / .2 * s.sp['rake'] * s.L * v ** 1.4
        elif t < .2: y -= (.2 - t) / .2 * s.sp['rake2'] * s.L * v ** 1.4
        return V(max(0.0, x), y, z)
    def deck_y_(s, y):
        if s.plat_ and s.plat_['y0'] <= y <= s.plat_['y1']: return s.plat_['z']
        return s.main_deck(s.t_of(y))
    def deck(s, t): return s.deck_y_(s.y(t))


class Canoe(Ship):
    def __init__(s, key):
        hd = CANOES[key]; HD_.TH = hd.get('th', .055); s.key = key; s.hd = dict(dict(mounts=[], port=.33, upper='', wounds=[], deckwounds=[], barrels=[], coils=[], belay={}, nocat=True, nolights=True, nopins=True, thwarts=True, bitts=None, sweep=True, crew=[]), **hd); s.what = []; s.lidded = []; s.lids = []; s.lap = hd.get('lap', 0.0); s.sp = dict(hd['spec'])
        s.H = CLines(s.sp); s.L, s.B = s.H.L, s.H.B; s.bow_ = None; s.off = hd.get('hulls', (0.0,)); s.NS = len(hd['strakes']); s.sill = s.NS
        bpy.ops.wm.read_factory_settings(use_empty=True); s.trim = Trim(hd.get('palette')); ti, tn = s.trim.paint(); sa, sn = spar_tex()
        s.M = [material('Hull', img=ti, normal=tn, normal_strength=.55), material('Rope', (.20, .145, .080), rough=1), material('Iron', (.040, .037, .035)), material('Spar', img=sa, normal=sn, normal_strength=.35), material('DarkWood', (.105, .055, .027)),
               material('Glass', (.10, .11, .10), emit=(.26, .15, .05)), material('Canvas', (.36, .28, .175), rough=1), material('Gold', (.72, .47, .12), rough=.4, metal=.8), material('ShieldWhite', (.80, .765, .67), rough=1)]
        s.ROPE, s.IRON, s.SPAR, s.DARK, s.GLASS, s.CANVAS, s.GOLD, s.WHITE = range(1, 9); s.skins = {}
        for c, (kind, col) in hd.get('skins', {}).items(): a, n = skin_tex('skin_%s_%s' % (key, c), kind, col); s.skins[c] = len(s.M); s.M += [material('Skin_' + c, img=a, normal=n, normal_strength=.6)]
        s.root = empty(key, (0, 0, 0)); s.hull, s.props = HB(s.trim), HB(s.trim); s.whole = {1: HB(s.trim), 2: HB(s.trim)}; s.broken = {1: HB(s.trim), 2: HB(s.trim)}; import random; s.rng = random.Random(1502); s.T = None; del s.T

    # ------------------------------------------------------------------ one hull: skin, planks, inside, floor, gunwale, ends
    def zline(s, j):
        H, n = s.H, s.NS
        if j > n: return lambda t: H.S(t)
        cut = s.hd.get('cuts'); f = (cut + (1.0,))[j] if cut else j / n; return lambda t: H.W(t) + (H.S(t) - H.W(t)) * f

    def cloth(s, mb, sd, a, b, zl, zh, m, inside=False, sub=3, v0=0.0):
        """A stretch of her smooth side in a tiling skin. inside: the face turned to the people in her."""
        H = s.H; ts = s.stations(a, b); P, N, U = [], [], []
        for t in ts:
            lo, hi = zl(t), zh(t); r = [H.at(t, lo + (hi - lo) * k / sub, -HD_.TH if inside else 0, sd) for k in range(sub + 1)]; P.append([p for p, _ in r]); N.append([(-n if inside else n) for _, n in r]); U.append([((p.y + H.L / 2) / 2.6, v0 + p.z / 1.3 * (1 if sd > 0 else .9)) for p, _ in r])
        mb.grid(P, N, U, m)

    def shell(s, xo):
        H = s.H; hb = s.hull; lay = s.hd['strakes']; n = s.NS; sets = [hb, s.props] + list(s.whole.values()) + list(s.broken.values())
        for q in sets: q.M = Matrix.Translation((xo, 0, 0))
        t0, t1 = 0.0, 1.0; inn = s.hd.get('inner', lay[0] if lay[0] in s.skins else 'o'); under = s.hd.get('under', lay[0])
        for sd in (1, -1):
            for k in range(4):
                zl = lambda t, k=k: H.keel_z(t) + (H.W(t) - H.keel_z(t)) * (k / 4) ** 1.3; zh = lambda t, k=k: H.keel_z(t) + (H.W(t) - H.keel_z(t)) * ((k + 1) / 4) ** 1.3
                if under in s.skins: s.cloth(hb, sd, t0, t1, zl, zh, s.skins[under], sub=1)
                else: s.strake(hb, sd, 40 + k, t0, t1, zl, zh, 'bottom')
            for j, c in enumerate(lay):
                for a, b, mb in s.runs(sd, j, t0, t1):
                    if c in s.skins: s.cloth(mb, sd, a, b, s.zline(j), s.zline(j + 1), s.skins[c])
                    else: s.strake(mb, sd, j, a, b, s.zline(j), s.zline(j + 1), KIND[c])
            fl = lambda t: min(H.main_deck(t), H.S(t) - .05) - .02
            for j in range(3):
                zl, zh = (lambda t, j=j: fl(t) + (H.S(t) - fl(t)) * j / 3), (lambda t, j=j: fl(t) + (H.S(t) - fl(t)) * (j + 1) / 3)
                if inn in s.skins: s.cloth(hb, sd, .004, .996, zl, zh, s.skins[inn], True, 1)
                else: s.strake(hb, sd, j * 3 + 1, .004, .996, zl, zh, KIND[inn], inside=True)
            s.gunwale(sd)
        ts = s.stations(.004, .996); half = max(2, int(H.B / 2 / .16) + 1)                       # what they stand on
        for i, (ta, tb) in enumerate(zip(ts, ts[1:])):
            for k in range(-half, half):
                q = []
                for t, x in ((ta, k), (ta, k + 1), (tb, k + 1), (tb, k)): z = H.main_deck(t); w = max(0.0, H.inner(t, z) + .012); q.append(V(min(w, max(-w, x * .16)), H.raw(t, z).y, z))
                if inn in s.skins and not s.hd.get('boards'): hb.face(q, (0, 0, 1), [(p.y / 2.6, p.x / 1.3) for p in q], s.skins[inn])
                else: hb.face(q, (0, 0, 1), [s.trim.uv('deck', k + 9, p.y / 5 + k * .3, u) for p, u in zip(q, (0, 1, 1, 0))])
        for e in (0, 1):
            if s.sp.get('ends', (0, 0))[e] > 0: s.cap(e)
        for f in s.hd.get('feats', ()): getattr(s, 'f_' + f[0])(*f[1:])
        if s.hd.get('sew'): s.stitches()
        if s.hd.get('ribs'): s.ribs(s.hd['ribs'])
        for q in sets: q.M = None

    def gunwale(s, sd):
        H, hb = s.H, s.hull; k = s.hd.get('rim', 'log'); ts = s.stations(.0, 1.0); TH = HD_.TH; at = lambda t, o=0.0, z=0.0: H.at(t, H.S(t), o, sd)[0] + V(0, 0, z); side = [V(H.at(t, H.S(t), 0, sd)[1].x, H.at(t, H.S(t), 0, sd)[1].y, 0) for t in ts]
        if k == 'lash':                                                                       # two peeled poles, inside and out, bound to the bark with root
            for o in (.018, -TH - .018): hb.tube([at(t, o, -.012) for t in ts], .020, 6, m=s.SPAR)
            hb.tube([at(t, -TH / 2, .014) for t in ts], .017, 5, m=s.SPAR); n = int(H.L * 3.4)
            for i in range(n):
                t = .03 + .94 * i / n
                for q in range(3): p, na = H.at(t + q * .022 / H.L, H.S(t), 0, sd); hb.beam(p + na * .036 + V(0, 0, .004), p - na * (TH + .036) + V(0, 0, .004), .016, .062, m=s.ROPE, up=(0, 0, 1), bev=0)
            return
        prof = {'log': [(-TH - .012, -.03), (.010, -.03), (.022, .0), (.008, .020), (-TH - .008, .020), (-TH - .022, .0)], 'rail': [(-TH - .03, -.05), (.035, -.05), (.048, -.01), (.035, .025), (-TH - .03, .025)]}[k]; kind = s.hd.get('rimkind', 'oak')
        if kind in s.skins: hb.sweep([at(t) for t in ts], [(x * sd, z) for x, z in prof], side=side, m=s.skins[kind])
        else: hb.sweep([at(t) for t in ts], [(x * sd, z) for x, z in prof], kind, side=side, seed=1)

    def cap(s, e):
        """A blunt end, cut across."""
        H, hb = s.H, s.hull; t = float(e); zk, zs = H.keel_z(t), H.S(t); f = 1 if e else -1; c = s.hd.get('under', s.hd['strakes'][0]); lay = s.hd.get('capskin', c); n = 6
        for o, sg in ((0.0, 1), (-HD_.TH, -1)):
            for i in range(n):
                a, b = zk + (zs - zk) * i / n, zk + (zs - zk) * (i + 1) / n; A, B = H.raw(t, a), H.raw(t, b); q = [V(-A.x, A.y + f * o, a), V(A.x, A.y + f * o, a), V(B.x, B.y + f * o, b), V(-B.x, B.y + f * o, b)]
                if lay in s.skins: hb.face(q, (0, f * sg, -.2 * sg), [(p.x / 1.3, p.z / 1.3) for p in q], s.skins[lay])
                else: hb.face(q, (0, f * sg, -.2 * sg), [s.trim.uv(KIND[lay], i, p.x / 5, u) for p, u in zip(q, (0, 0, 1, 1))])
        p = H.raw(t, zs); hb.box((0, p.y - f * HD_.TH / 2, zs - .005), (2 * p.x + .03, HD_.TH + .04, .05), s.hd.get('rimkind', 'oak') if s.hd.get('rimkind', 'oak') not in s.skins else T, bev=.015)

    def ribs(s, d):
        H, hb = s.H, s.hull; n = int(H.L * .86 / d)
        for i in range(n + 1):
            t = .07 + .86 * i / n; f = H.main_deck(t); zs = H.S(t) - .02; pts = [H.at(t, zs + (f + .015 - zs) * k / 5, -HD_.TH - .010, 1)[0] for k in range(6)]; hb.sweep(pts + [V(-p.x, p.y, p.z) for p in pts[::-1]], [(-.030, -.008), (.030, -.008), (.030, .008), (-.030, .008)], 'light', side=(0, 1, 0), seed=i)

    # ------------------------------------------------------------------ what makes one people's canoe unlike another's
    def tip(s, e, dz=0.0): t = float(e); return s.H.raw(t, s.H.S(t)) + V(0, 0, dz)

    def spiral(s, c, r, along, up, m, turns=2.2, w=.014, sg=1):
        a, u = V(*along), V(*up); n = int(12 * turns); return s.hull.tube([c + (a * math.cos(i / n * turns * math.tau * sg) + u * math.sin(i / n * turns * math.tau * sg)) * r * (1 - .92 * i / n) for i in range(n + 1)], w, 5, m=m)

    def f_deck(s, a, b, kind='light', rise=.0):
        """Her end covered in with boards (or left solid) level with the gunwale."""
        H, hb = s.H, s.hull; ts = s.stations(max(.002, a), min(.998, b)); k = max(1, round(max(H.raw(t, H.S(t)).x for t in ts) * 2 / .18)); z = lambda t: H.S(t) + .012 + rise
        for ta, tb in zip(ts, ts[1:]):
            for i in range(k):
                f, g = -1 + 2 * i / k, -1 + 2 * (i + 1) / k; A, B = H.raw(ta, H.S(ta)), H.raw(tb, H.S(tb)); q = [V(f * A.x, A.y, z(ta)), V(g * A.x, A.y, z(ta)), V(g * B.x, B.y, z(tb)), V(f * B.x, B.y, z(tb))]
                hb.face(q, (0, 0, 1), [(p.y / 2.6, p.x / 1.3) for p in q], s.skins[kind]) if kind in s.skins else hb.face(q, (0, 0, 1), [s.trim.uv(kind, i, p.y / 5, u) for p, u in zip(q, (0, 1, 1, 0))])
        for t in (a, b):
            if .02 < t < .98: p = H.raw(t, H.S(t)); hb.box((0, p.y, z(t) - .06), (2 * p.x, .05, .15), T, bev=.012)

    def f_stem(s, e, up=.12, w=.045, kind=T, wide=.10):
        """A cutwater or a sternpost along her sharp end, standing `up` over the gunwale."""
        H = s.H; f = 1 if e else -1; t = float(e); zk = H.keel_z(t); zs = H.S(t); path = [H.raw(t, zk + (zs - zk) * i / 12) for i in range(13)]; d = (path[-1] - path[-2]).normalized(); path += [path[-1] + d * up * k / 3 for k in (1, 2, 3)] if up > 0 else []
        ta = [H.raw(q, H.keel_z(q)) for q in ([.86, .92, .97] if e else [.14, .08, .03])]; path = [V(0, p.y, p.z - .01) for p in ta] + [V(0, p.y, p.z) for p in path]
        s.hull.sweep(path, [(-w, -.03), (w, -.03), (w, wide * .5), (w * .4, wide), (-w * .4, wide), (-w, wide * .5)], kind, side=(1, 0, 0), seed=e)

    def f_horn(s, e, l, turn, kind=T, w=.055, end=None, shells=0):
        """An end that sweeps on upward out of the gunwale."""
        t = float(e); H = s.H; z = H.S(t); path = [H.raw(t, H.keel_z(t) + (z - H.keel_z(t)) * i / 8) for i in range(9)]; path = [V(0, p.y, p.z) for p in path]; n = 14; d = (path[-1] - path[-3]).normalized(); a = math.atan2(d.z, abs(d.y)); f = 1 if e else -1; p = path[-1]; pts = []
        for i in range(n): a += turn / n; p = p + V(0, f * math.cos(a), math.sin(a)) * l / n; pts.append(p)
        sc = [1.0] * len(path) + [1 - .55 * (i + 1) / n for i in range(n)]; s.hull.sweep(path + pts, [(-w, -.07), (w, -.07), (w, .05), (w * .4, .10), (-w * .4, .10), (-w, .05)], kind, side=(1, 0, 0), seed=e, sc=sc)
        for i in range(shells):                                                               # shell set into the wood
            f_ = (i + .6) / shells; k = min(n - 1, int(f_ * n)); q = pts[k]; r = .030 * (1 - .4 * f_)
            for sd in (1, -1): s.hull.lathe([(r, 0), (r * .8, .008), (0, .012)], q + V(sd * w * (1 - .55 * f_), 0, 0), (sd, 0, 0), 7, m=s.WHITE)
        if end == 'ball': s.hull.lathe([(0, -.08), (.055, -.055), (.08, 0), (.055, .055), (0, .08)], pts[-1], (1, 0, 0), 10, kind=kind, hard=2)
        if end == 'tuft': [s.hull.tube([pts[-1], pts[-1] + V((i - 2) * .03, -f * .10, .02), pts[-1] + V((i - 2) * .06, -f * (.20 + .03 * i), -.22 - .05 * (i % 2))], [.016, .012, .004], 5, m=s.WHITE) for i in range(5)]

    def f_band(s, j, period=.6, a=.06, b=.94, kind='zig', m=None, r=.013):
        """A painted pattern along her side, drawn on strake j."""
        H = s.H; m = s.WHITE if m is None else m; n = round(H.L * (b - a) / period)
        for sd in (1, -1):
            for i in range(n):
                t0, t1 = a + (b - a) * i / n, a + (b - a) * (i + 1) / n; z = lambda t, v: s.zline(j)(t) * (1 - v) + s.zline(j + 1)(t) * v; at = lambda t, v: H.at(t, z(t, v), .004, sd)[0]; tm = (t0 + t1) / 2
                if kind == 'zig': s.hull.tube([at(t0, .15), at(tm, .85), at(t1, .15)], r, 4, m=m)
                elif kind == 'dot': p, na = H.at(tm, z(tm, .5), .0, sd); s.hull.lathe([(r * 3, 0), (r * 2.4, .008), (0, .012)], p, na, 8, m=m)
                elif kind == 'dia': q = [at(t0 + (t1 - t0) * .15, .5), at(tm, .9), at(t0 + (t1 - t0) * .85, .5), at(tm, .1)]; s.hull.tube(q + [q[0]], r, 4, m=m)
                elif kind == 'step': s.hull.tube([at(t0, .2), at(t0 * .67 + t1 * .33, .2), at(t0 * .67 + t1 * .33, .55), at(t0 * .33 + t1 * .67, .55), at(t0 * .33 + t1 * .67, .85), at(t1, .85)], r, 4, m=m)
                elif kind == 'tuft': p, na = H.at(tm, z(tm, .5), .01, sd); [s.hull.tube([p + V(0, q * .02, .02), p + na * .05 + V(0, q * .05, -.03), p + na * .045 + V(0, q * .07, -.10)], [.012, .010, .003], 4, m=m) for q in (-1, 0, 1)]
                elif kind == 'wave': s.spiral(at(tm, .5), abs(z(tm, 1) - z(tm, 0)) * .40, tuple((at(t1, .5) - at(t0, .5)).normalized()), (0, 0, 1), m, 1.3, r)

    def f_tauihu(s):
        """The prow of a waka taua: a carved figure thrusting forward, the pierced slab of double spirals behind it, a transverse board."""
        H, hb = s.H, s.hull; p = s.tip(1); k = 'red' if 'red' in s.trim.rows else 'paint'
        hb.plate([(-1.55, -.02), (.10, -.02), (.62, .10), (.74, .26), (.58, .34), (.40, .30), (.22, .46), (-.10, .58), (-.75, .60), (-1.25, .52), (-1.55, .34)], .05, p, (0, 1, 0), (0, 0, 1), k, seed=1)
        for sd in (1, -1):
            for y, z, r in ((-.28, .29, .21), (-.86, .30, .21)): s.spiral(p + V(sd * .030, y, z), r, (0, 1, 0), (0, 0, 1), s.DARK, 2.6, .017); s.spiral(p + V(sd * .032, y, z), r, (0, -1, 0), (0, 0, -1), s.DARK, 2.6, .013)
            hb.lathe([(.040, 0), (.030, .012), (0, .016)], p + V(sd * .026, .52, .22), (sd, 0, 0), 9, m=s.WHITE); hb.tube([p + V(sd * .03, .72, .20), p + V(sd * .05, .55, .13), p + V(sd * .03, .34, .12)], .012, 5, m=s.WHITE)
            hb.tube([p + V(sd * .04, .30, .30), p + V(sd * .26, -.10, .16), p + V(sd * .20, -.55, .06)], [.035, .030, .022], 6, kind_m(s, k))
            for i in range(4): hb.tube([p + V(sd * .02, .66, .30), p + V(sd * (.10 + .05 * i), 1.0 + .10 * i, .62 + .06 * (3 - i))], [.010, .005], 4, m=s.DARK)                                     # its feelers, with a tuft on each
            for i in range(4): hb.lathe([(0, 0), (.03, .02), (0, .06)], p + V(sd * (.10 + .05 * i), 1.0 + .10 * i, .62 + .06 * (3 - i)), (0, 1, 1), 6, m=s.WHITE)
        w = H.raw(.93, H.S(.93)).x; q = H.raw(.93, H.S(.93)); hb.plate([(-w - .10, -.05), (w + .10, -.05), (w + .16, .16), (w * .4, .30), (0, .42), (-w * .4, .30), (-w - .16, .16)], .045, V(0, q.y, q.z), (1, 0, 0), (0, 0, 1), k, seed=2); [s.spiral(V(sd * w * .55, q.y + f * .026, q.z + .10), .10, (sd, 0, 0), (0, 0, 1), s.DARK, 2, .011) for sd in (1, -1) for f in (1, -1)]

    def f_taurapa(s, h=2.3):
        """Her tall sternpost, two ribs and a net of spirals between them, feathers streaming from it to the water."""
        hb = s.hull; p = s.tip(0); k = 'red' if 'red' in s.trim.rows else 'paint'; W = lambda f: .46 * (1 - f) ** .6 + .10; C = lambda f: V(0, -.10 - .34 * f - .16 * f * f, h * f)
        F = [i / 12 for i in range(13)]; hb.plate([((C(f).y + W(f) * .5), C(f).z) for f in F] + [((C(f).y - W(f) * .5), C(f).z) for f in F[::-1]], .045, p + V(0, .30, -.02), (0, 1, 0), (0, 0, 1), k, seed=3)
        for sd in (1, -1):
            for o in (-.46, .46): hb.tube([p + V(sd * .026, .30, -.02) + C(f) + V(0, W(f) * o, 0) for f in F], .022, 5, m=s.DARK)
            for i in range(9): f = .06 + .098 * i; r = W(f) * .36; s.spiral(p + V(sd * .026, .30, -.02) + C(f), r, (0, 1 if i % 2 else -1, 0), (0, 0, 1), s.DARK, 2.0, .012)
            for i in range(7): f = .12 + .12 * i; c = p + V(0, .30, 0) + C(f) + V(sd * .02, -W(f) * .5, 0); hb.tube([c, c + V(sd * .03, -.12, .01), c + V(sd * .05, -.20, -.08)], [.016, .013, .004], 5, m=s.WHITE)
        for q in (-1, 1): hb.tube([p + V(q * .05, .0, h * .42), p + V(q * .10, -.55, h * .28), p + V(q * .14, -1.15, .10), p + V(q * .14, -1.5, -.45)], [.022, .030, .026, .008], 6, m=s.WHITE)

    def f_tabuya(s, e):
        """The boards of a kula canoe's end: one standing along her stem, one set across her, white, red and black, worked all over in curling lines."""
        H, hb = s.H, s.hull; f = 1 if e else -1; t = .955 if e else .045; p = s.tip(e)
        hb.plate([(-.55, -.12), (.05, -.12), (.40, .02), (.62, .26), (.56, .46), (.36, .50), (.20, .36), (.02, .32), (-.20, .40), (-.45, .26)], .035, p, (0, f, 0), (0, 0, 1), 'paint2', seed=1)
        q = H.raw(t, H.S(t)); w = q.x; b = V(0, q.y - f * .15, q.z - .04); hb.plate([(-w * .8, -.12), (w * .8, -.12), (w + .12, .10), (w + .22, .34), (w + .10, .56), (w * .5, .62), (.10, .50), (0, .60), (-.10, .50), (-w * .5, .62), (-w - .10, .56), (-w - .22, .34), (-w - .12, .10)], .04, b, (1, 0, 0), (0, -f * .16, 1), 'paint2', seed=2)
        for g in (1, -1):
            o = V(0, g * .026, 0); [s.spiral(b + o + V(sd * (w * .55 + .02), 0, .36), .15, (sd, 0, 0), (0, -f * .16, 1), s.DARK, 2.3, .013) for sd in (1, -1)]; [s.spiral(b + o + V(sd * (w * .45), 0, .10), .085, (-sd, 0, 0), (0, -f * .16, 1), m, 1.8, .012) for sd, m in ((1, s.mat('Ochre', (.40, .055, .03))), (-1, s.mat('Ochre', (.40, .055, .03))))]; s.spiral(p + V(g * .022, f * .34, .26), .14, (0, f, 0), (0, 0, 1), s.DARK, 2.2, .012); s.spiral(p + V(g * .022, -f * .15, .10), .12, (0, -f, 0), (0, 0, 1), s.mat('Ochre', (.40, .055, .03)), 2.0, .012)
        for i in range(9): x = -w + 2 * w * i / 8; hb.lathe([(0, -.03), (.022, -.01), (.022, .01), (0, .03)], b + V(x * 1.15, f * .03, .60 - .10 * abs(math.sin(i * 1.57))), (1, 0, 0), 6, m=s.WHITE)      # cowries

    def f_nguzu(s):
        """The little head lashed to a tomoko's stem at the waterline, chin on its hands, to watch for reefs."""
        hb = s.hull; H = s.H; z = H.keel_z(1) + .16; c = H.raw(1, z) + V(0, .15, 0); hb.lathe([(0, -.15), (.09, -.12), (.125, -.02), (.12, .08), (.07, .15), (0, .17)], c, (0, .25, 1), 12, m=s.DARK, hard=2); hb.lathe([(.055, 0), (.045, .06), (0, .10)], c + V(0, .08, -.05), (0, 1, -.1), 10, m=s.DARK)
        for sd in (1, -1): hb.lathe([(.032, 0), (.026, .012), (0, .016)], c + V(sd * .055, .095, .045), (sd * .4, 1, 0), 9, m=s.WHITE); hb.tube([c + V(sd * .115, .0, -.10), c + V(sd * .10, .10, -.15), c + V(sd * .03, .17, -.13)], .024, 6, m=s.DARK); hb.tube([c + V(sd * .118, .02 + .02 * i, .05 - .05 * i) for i in range(4)], .009, 4, m=s.WHITE); hb.lathe([(.035, -.012), (.035, .012), (0, .014)], c + V(sd * .125, -.02, 0), (sd, 0, 0), 8, m=s.WHITE)

    def f_tluu(s):
        """The Haida prow: a tall deep cutwater with a notch at its throat; and painted on either bow a creature in black and red, all ovals and tapering lines."""
        H, hb = s.H, s.hull; p = s.tip(1); hb.plate([(-1.5, -.06), (-.55, -.06), (-.22, -.42), (-.06, -.34), (.10, -.06), (.55, .20), (1.20, .60), (1.26, .74), (.98, .77), (.42, .46), (-.4, .16), (-1.5, .03)], .09, p, (0, 1, 0), (0, 0, 1), 'paint', seed=1); q = s.tip(0); hb.plate([(1.2, -.05), (.45, -.06), (.16, -.34), (.02, -.24), (-.30, .10), (-.72, .42), (-.66, .54), (-.40, .50), (.2, .16), (1.2, .04)], .08, q, (0, 1, 0), (0, 0, 1), 'paint', seed=2)
        W, R_ = s.WHITE, s.mat('Ochre', (.40, .045, .03))
        for sd in (1, -1):
            def ov(t, v, a, b, m, r=.016):
                z = H.W(t) + (H.S(t) - H.W(t)) * v; n = 16; return hb.tube([(lambda tt, zz: H.at(tt, zz, .008, sd)[0])(t + a * math.copysign(abs(math.cos(k / n * math.tau)) ** .7, math.cos(k / n * math.tau)) / H.L, z + b * math.copysign(abs(math.sin(k / n * math.tau)) ** .7, math.sin(k / n * math.tau))) for k in range(n)], r, 4, m=m, closed=True)
            for t, v, a, b in ((.88, .60, .30, .15), (.79, .62, .26, .14), (.14, .60, .26, .13)): ov(t, v, a, b, W); ov(t, v, a * .62, b * .58, R_, .014); z = H.W(t) + (H.S(t) - H.W(t)) * v; c, na = H.at(t, z, .004, sd); hb.lathe([(b * .30, 0), (b * .26, .010), (0, .014)], c, na, 12, m=W)
            for k in range(4): t = .735 - .045 * k; z = lambda v: H.W(t) + (H.S(t) - H.W(t)) * v; hb.tube([H.at(t + .02, z(.85), .008, sd)[0], H.at(t, z(.62), .008, sd)[0], H.at(t + .004, z(.34), .008, sd)[0], H.at(t + .025, z(.22), .008, sd)[0]], [.010, .018, .018, .006], 5, m=R_ if k % 2 else W)

    def f_ears(s):
        """The wings at a tomol's ends, where the topmost planks run on past the stem and leave a notch for the harpoon line; shell inlaid in them."""
        H, hb = s.H, s.hull
        for e in (0, 1):
            f = 1 if e else -1; t = .97 if e else .03; q = H.raw(t, H.S(t))
            for sd in (1, -1):
                a = V(sd * (q.x + .02), q.y - f * .15, q.z - .02); d = V(sd * .10, f * .42, .24); hb.plate([(0, -.02), (.52, .06), (.55, .14), (.46, .17), (0, .11)], .032, a, tuple(d.normalized()), (0, -f * .4, 1), 'paint', seed=1)
                for i in range(5): hb.lathe([(.014, 0), (.011, .006), (0, .008)], a + d.normalized() * (.08 + .085 * i) + V(sd * .020, 0, .055 + .012 * i), (sd, 0, 0), 6, m=s.WHITE)

    def f_maboya(s):
        """The face carved at a piragua's stern, to frighten whoever she comes for."""
        hb = s.hull; p = s.tip(0) + V(0, -.04, .06); hb.plate([(-.17, -.14), (.17, -.14), (.23, .06), (.20, .32), (.09, .44), (-.09, .44), (-.20, .32), (-.23, .06)], .07, p, (1, 0, 0), (0, -.15, 1), 'paint', seed=1)
        for sd in (1, -1): hb.lathe([(.060, 0), (.050, .015), (0, .020)], p + V(sd * .085, -.065, .21), (0, -1, 0), 12, m=s.WHITE); hb.lathe([(.025, .014), (.02, .026), (0, .03)], p + V(sd * .085, -.065, .21), (0, -1, 0), 8, m=s.DARK); s.spiral(p + V(sd * .12, -.050, .36), .055, (sd, 0, 0), (0, 0, 1), s.WHITE, 1.6, .010)
        hb.tube([p + V(-.12, -.05, .03), p + V(-.05, -.07, -.02), p + V(.05, -.07, -.02), p + V(.12, -.05, .03)], .020, 5, m=s.WHITE)

    def f_tuck(s, e):
        """Bark folded up at the end and bound."""
        H, hb = s.H, s.hull; f = 1 if e else -1; t = .985 if e else .015; q = H.raw(t, H.S(t)); c = V(0, q.y + f * .06, q.z)
        for k in range(5): hb.tube([c + V(-.07, -f * .05 * k, -.03 - .06 * k), c + V(0, f * (.05 - .05 * k), -.02 - .06 * k), c + V(.07, -f * .05 * k, -.03 - .06 * k)], .014, 5, m=s.ROPE)
        for sd in (1, -1): hb.beam(c + V(sd * .035, -f * .30, -.10), c + V(sd * .012, f * .10, .10), .03, .035, 'light', bev=.008, seed=1)

    def f_seams(s, at, m=None, r=.022):
        """Where one sheet of bark is sewn to the next, and payed with gum."""
        H = s.H; m = s.DARK if m is None else m
        for t in at:
            for sd in (1, -1):
                pts = [H.at(t, H.keel_z(t) + .02 + (H.S(t) - H.keel_z(t) - .05) * k / 9, .003, sd) for k in range(10)]; s.hull.tube([p for p, _ in pts], r, 4, m=m)
                for (p, na) in pts[2:]: s.hull.beam(p + V(0, -.05, 0) + na * .012, p + V(0, .05, 0) + na * .012, .012, .010, m=s.ROPE, up=na, bev=0)

    # ------------------------------------------------------------------ several hulls, a platform; or one hull and a float
    def platform(s):
        H, hb = s.H, s.hull; o = s.hd['platform']; y0, y1, z, w = o['y0'], o['y1'], o['z'], o['w']; n = round(2 * w / .20); xm = max(abs(x) for x in s.off)
        zb = z - .11; arch = o.get('arch', 0)
        for y in o['beams']:
            for q in (-.055, .055): hb.tube([(x, y + q, zb + arch * (1 - (x / (xm + .001)) ** 2) - (.0 if abs(x) < xm else (abs(x) - xm) * .15)) for x in [-xm - .45 + (2 * xm + .9) * i / 16 for i in range(17)]], .060, 7, m=s.SPAR)
            t = H.t_of(y); zs = H.S(t)
            for xo in s.off:
                for sd in (1, -1):
                    x = xo + sd * (H.inner(t, zs) + .02); d = zb - .04 - zs
                    if d > .03: hb.box((x, y, zs + d / 2), (.07, .18, d + .04), T, bev=.01, seed=2)
                    for k in (-1, 0, 1): hb.tube([(x - .05, y + k * .05, zs - .10), (x - .05, y + k * .05, zb + .07), (x + .05, y + k * .05, zb + .07), (x + .05, y + k * .05, zs - .10)], .012, 5, m=s.ROPE)
        for i in range(n): x = -w + 2 * w * (i + .5) / n; hb.box((x, (y0 + y1) / 2, z - .02), (2 * w / n - .012, y1 - y0 - .06 * (i % 2), .04), o.get('kind', 'deck'), bev=.006, seed=i)
        hb.box((0, (y0 + y1) / 2, z - .045), (2 * w - .05, y1 - y0 - .1, .012), T, bev=0)
        for y in (y0 + .1, y1 - .1): hb.cyl((-w - .1, y, z + .035), (w + .1, y, z + .035), .035, seg=7, m=s.SPAR)
        if o.get('rail'):
            r = o['rail']
            for sd in (1, -1):
                k = round((y1 - y0) / .8); [hb.cyl((sd * (w - .05), y0 + .1 + (y1 - y0 - .2) * i / k, z - .02), (sd * (w - .05), y0 + .1 + (y1 - y0 - .2) * i / k, z + r), .022, seg=6, m=s.SPAR) for i in range(k + 1)]
                for q in (1, .55): hb.cyl((sd * (w - .05), y0 + .05, z + r * q), (sd * (w - .05), y1 - .05, z + r * q), .024, seg=6, m=s.SPAR)

    def ama(s):
        """An outrigger: a shaped log to one side, booms to it, pegs from the booms into it, and a small platform on them."""
        H, hb = s.H, s.hull; o = s.hd['ama']; x = o['x']; l = o['len']; sg = 1 if x > 0 else -1; zb = H.S(.5) + .06; n = 14; prof = lambda f: .17 * max(.0, 1 - abs(2 * f - 1) ** 3.5) ** .6 + .02
        P = [(x, -l / 2 + l * i / n, .02 + .16 * abs(2 * i / n - 1) ** 4) for i in range(n + 1)]
        for a, b, i in zip(P, P[1:], range(n)): hb.cyl(a, b, prof(i / n), prof((i + 1) / n), kind=o.get('kind', 'light'), seg=9, caps=i in (0, n - 1), seed=1)
        for y in o['booms']:
            for q in ((-.05, .05) if o.get('double') else (0,)): hb.tube([(xx, y + q, zb + .10 * math.sin(math.pi * (xx * sg + .7) / (abs(x) + 1.1)) - (.0 if abs(xx) < abs(x) * .8 else (abs(xx) - abs(x) * .8) * .25)) for xx in [sg * (-.70 + (abs(x) + 1.0) * i / 12) for i in range(13)]], .042, 7, m=s.SPAR)
            for a, b in ((-.16, -.22), (.16, .22), (-.05, .12)): hb.cyl((x + a * .4, y + a, .12), (x - sg * .02, y - b * .2, zb), .017, seg=5, m=s.SPAR)
            [hb.ring((x, y, .5 * zb + .10 + k * .035), .085, .010, (0, 0, 1), 9, 4, m=s.ROPE) for k in range(3)]
            for sd in (1, -1): p = H.at(H.t_of(y), H.S(H.t_of(y)), -.03, sd)[0]; [hb.ring((p.x, y + k * .03, zb - .02), .075, .011, (0, 1, 0), 9, 4, m=s.ROPE) for k in (-1, 0, 1)]
        if o.get('deck'):
            a, b, w0, w1 = o['deck']; k = round(abs(w1 - w0) / .14)
            for i in range(k): xx = sg * (w0 + (w1 - w0) * (i + .5) / k); hb.box((xx, (a + b) / 2, zb + .14), (.12, b - a, .03), 'light', bev=.006, seed=i)

    def raft(s):
        """Great logs of balsa, the longest in the middle, lashed to cross-timbers; a floor of split cane on them, boards that slide down between the logs to steer her by."""
        H, hb = s.H, s.hull; o = s.hd['raft']; n = o['n']; w = 2 * H.B / 2 / n; z = o['z']
        for i in range(n):
            x = -H.B / 2 + w * (i + .5); u = abs(x) / (H.B / 2); y1 = H.L / 2 * (1.0 - .24 * u ** 1.3); y0 = -H.L / 2 * (1.0 - .10 * u); r = w * .50; k = 8; hurt = o.get('hurt', {}).get(i)
            for j in range(k):
                a, b = y0 + (y1 - y0) * j / k, y0 + (y1 - y0) * (j + 1) / k; up = lambda y: .16 * max(0, (y - y1 + 2.2) / 2.2) ** 2; mb = s.whole[hurt] if hurt and j == k - 1 else hb; ra, rb = r * (1.0 - .03 * ((i * 3 + j) % 3)), r * (1.0 - .03 * ((i * 3 + j + 1) % 3)); mb.cyl((x, a, up(a)), (x, b, up(b)), ra * (.96 if j == 0 else 1), rb * (.93 if j == k - 1 else 1), seg=12, m=s.skins['a'], caps=j in (0, k - 1) or mb is not hb or (hurt and j == k - 2), tile=1.4, turns=1)
                if hurt and j == k - 1:
                    q = s.broken[hurt]
                    for e in range(9): t = e / 9 * math.tau; c = V(x + r * .6 * math.cos(t), a - .03, up(a) + r * .6 * math.sin(t)); q.plate([(0, -.05), (.0, .05), (.25 + .22 * ((e * 5) % 4) / 3, .0)], .03, c, (.0, 1, .05 * math.sin(t)), (math.cos(t), 0, math.sin(t)), 'raw', seed=e)
                    q.lathe([(0, .03), (r * .9, .0), (r, -.05)], (x, a + .02, up(a)), (0, 1, 0), 12, kind='raw')
        for y in o['beams']:
            hb.cyl((-H.B / 2 - .15, y, w * .5 + .09), (H.B / 2 + .15, y, w * .5 + .09), .105, seg=9, kind='light', seed=int(y * 3))
            for i in range(n): x = -H.B / 2 + w * (i + .5); [hb.ring((x + .02, y + q, .06), w * .53, .015, (0, 1, 0), 14, 4, m=s.ROPE) for q in (-.035, .035)]
        a, b, wd = o['deck']; k = round((b - a) / .11)
        for i in range(k): hb.box((0, a + (b - a) * (i + .5) / k, z - .025), (2 * wd, (b - a) / k - .006, .035), 'light', bev=0, seed=i)
        hb.box((0, (a + b) / 2, z - .05), (2 * wd - .06, b - a - .06, .014), T, bev=0); [hb.box((q * (wd - .3), (a + b) / 2, z - .10), (.12, b - a, .10), T, bev=.01) for q in (-1, 0, 1)]
        for x, y, h in o['guaras']: hb.box((x, y, z - .30 + h), (.05, .52, 2.1), 'oak', bev=.012, seed=int(y)); hb.box((x, y, z + .75 + h), (.08, .36, .08), T, bev=.02); [hb.beam((x + q * .05, y - .34, z + .02), (x + q * .05, y + .34, z + .02), .05, .05, T) for q in (-1, 1)]

    # ------------------------------------------------------------------ people: seats, paddles; the steersman's sweep
    def paddles(s):
        H, pr = s.H, s.props; hd = s.hd; o = hd['paddles']; blade = o.get('blade', 'leaf'); xs = s.off; cnt = {1: 0, -1: 0}
        O = {'leaf': [(.018, .0), (.075, -.16), (.085, -.30), (.050, -.48), (0, -.60)], 'round': [(.018, 0), (.085, -.10), (.105, -.24), (.095, -.38), (.05, -.46), (0, -.48)], 'point': [(.018, 0), (.10, -.12), (.105, -.22), (.05, -.50), (0, -.66)], 'long': [(.018, 0), (.062, -.10), (.066, -.60), (.045, -.74), (0, -.78)], 'square': [(.018, 0), (.085, -.06), (.090, -.44), (.080, -.48), (0, -.48)]}[blade]; O = O + [(-x, z) for x, z in O[-2::-1]]
        for y9, sides in [(y, (1, -1)) for y in o.get('y', ())] + [(y, (sd,)) for y, sd in o.get('one', ())]:
            for sd in sides:
                y = y9; t = H.t_of(y); xi = H.inner(t, H.main_deck(t) + .35)
                if len(sides) > 1 and len(xs) == 1 and 2 * min(xi * .52, xi - .26) < .46: y += sd * .17          # (Stage 2.14: where two do not fit abreast, one sits a little ahead of the other)
                xo = 0.0
                if len(xs) > 1: xo = max(xs) if sd > 0 else min(xs)
                t = H.t_of(y); f = H.main_deck(t); zs = H.S(H.t_of(y + .3)); xi = H.inner(t, f + .35); xr = xo + (sd * min(xi * .52, xi - .26) if len(sides) > 1 and len(xs) == 1 else sd * (.10 if len(sides) == 1 else 0.0)); xg = H.raw(H.t_of(y + .3), zs).x; k = cnt[sd]; cnt[sd] += 1; tag = ('R' if sd > 0 else 'L') + '_%d' % k; low = zs + .10 + .52; topz = .58; pm = HB(s.trim); bl = O[len(O) // 2][1]
                pm.cyl((0, 0, topz), (0, 0, -low - bl), .019, .021, seg=7, m=s.SPAR); pm.plate([(x, z) for x, z in O], .022, (0, 0, -low - bl), (1, 0, 0), (0, 0, 1), o.get('kind', 'light'), seed=k); pm.cyl((-.055, 0, topz), (.055, 0, topz), .020, seg=6, m=s.SPAR)
                if o.get('double'): pm.plate([(x * .9, -z * .9) for x, z in O], .022, (0, 0, topz + .02), (1, 0, 0), (0, 0, 1), o.get('kind', 'light'), seed=k)
                if o.get('mark'): pm.plate([(-.03, .03), (.03, .03), (.03, -.10), (-.03, -.10)], .030, (0, 0, -low - bl * .45), (1, 0, 0), (0, 0, 1), o['mark'], seed=1)
                e = empty('Oar_' + tag, (xo + sd * (xg + .06), y + .33, zs + .10), s.root); e.rotation_euler = (0, -sd * .22, 0); pm.build('OarMesh_' + tag, s.M, e); empty('OarGrip_' + tag, (0, 0, topz), e); empty('Paddle_' + tag, (0, 0, -low), e); empty('Rower_' + tag, (xr, y, f), s.root)
            y = y9
            if o.get('seat', True):
                for xo in (xs if len(xs) == 1 else ([max(xs)] if 1 in sides else []) + ([min(xs)] if -1 in sides else [])):
                    t = H.t_of(y); f = H.main_deck(t); w = H.inner(t, f + .42) + .01; pr.box((xo, y, f + .425), (2 * w, .22, .04), 'light', bev=.012, seed=int(y * 7)); (pr.box((xo, y, f + .20), (.07, .07, .42), T, seed=1) if w > .45 else None)

    def sweep_oar(s):
        """The steersman's long paddle, over her quarter or the end of the platform; he stands and leans on it."""
        H = s.H; sd, y, *c = s.hd.get('steer', (1, -s.L / 2 + 1.0)); t = H.t_of(y); plat = s.sp.get('platform'); z0 = H.deck_y(y + 1.0)
        if c: x, zp = c
        else: zp = H.S(t) + .07; x = sd * (H.raw(t, H.S(t)).x + .05)
        xi = s.hd.get('helmx', 0.0) if c else -sd * .12; g = V((xi + sd * .26) - x, .75, z0 + 1.02 - zp); d = g.normalized(); low = (zp + .55) / max(.15, d.z); low = min(low, 3.6); rud = HB(s.trim); rud.cyl(d * -(low - .9), g, .034, .028, seg=8, m=s.SPAR); u = V(0, 0, 1); u = (u - d * u.dot(d)).normalized()
        rud.plate([(0, -.03), (.30, -.10), (.95, -.13), (1.10, -.06), (1.10, .06), (.95, .13), (.30, .10), (0, .03)], .035, d * -(low - 1.0), tuple(-d), tuple(u), 'light', seed=1); [rud.ring(d * (k * .03), .045, .012, tuple(d), 8, 4, m=s.ROPE) for k in (-1, 0, 1)]
        ro = rud.build('Rudder', s.M, s.root); ro.location = (x, y, zp); til = HB(s.trim); til.cyl(d * -.14, d * .05, .034, .030, seg=8, kind='light'); to = til.build('Tiller', s.M, ro); to.location = tuple(g); empty('TillerGrip', (0, 0, 0), to); hx = x + g.x - sd * .26; hy = y + g.y - .25; empty('HelmStand', (hx, hy, H.deck_y(hy)), s.root)
        if not c: empty('HelmRoom', (max(0.0, H.inner(H.t_of(hy), H.deck_y(hy) + .3) - .26), hy, 0), s.root)
        s.props.box((x - sd * .02, y, zp - .05), (.10, .16, .08), T, bev=.02)

    def small_rudder(s):
        H = s.H; zk, zs = H.keel_z(0), H.S(0); y = H.raw(0, 0).y - .05; rud = HB(s.trim); rud.plate([(.03, zk - .04), (-.30, zk - .02), (-.32, zk + .16), (-.22, .30), (-.13, zs + .10), (.03, zs + .10)], .040, (0, 0, 0), (0, 1, 0), (0, 0, 1), 'oak', seed=1); [rud.box((q * .024, -.06, z), (.008, .20, .035), m=s.IRON, bev=.002) for q in (-1, 1) for z in (.02, zs - .12)]
        ro = rud.build('Rudder', s.M, s.root); ro.location = (0, y, 0); til = HB(s.trim); til.lathe([(.024, 0), (.024, .5), (.017, .80), (.020, .84), (0, .86)], (0, 0, 0), (0, 1, -.06), 8, kind='light'); to = til.build('Tiller', s.M, ro); to.location = (0, .0, zs + .07); empty('TillerGrip', (0, .80, -.05), to); empty('HelmStand', (0, H.y(.12), H.main_deck(.12)), s.root); empty('HelmRoom', (.25, H.y(.12), 0), s.root)

    # ------------------------------------------------------------------ sails
    def hold(s, y, sd):
        if s.sp.get('platform'): o = s.hd['platform']; return V(sd * (o['w'] - .05), min(o['y1'] - .1, max(o['y0'] + .1, y)), o['z'] + .05)
        if s.hd.get('raft'): return V(sd * (s.hd['raft']['deck'][2] - .1), y, s.hd['raft']['z'] + .04)
        if s.hd.get('ama') and sd * s.hd['ama']['x'] > 0: b = min(s.hd['ama']['booms'], key=lambda q: abs(q - y)); return V(s.hd['ama']['x'] * .80, b, s.H.S(.5) + .16)          # (to the float's side her stays go out on the booms)
        return super().hold(y, sd)

    def rig(s):
        rg = Rig(s.root, [s.M[s.ROPE], s.M[s.SPAR], s.M[s.DARK], s.M[s.IRON]], 0, 1, 2, 3); fw = HB(s.trim); fly = []
        for i, md in enumerate(s.sp.get('masts', ())): fly.append(s.crab(md, rg, fw) if md['kind'] == 'crab' else s.mast(md, rg, fw, i))
        s.fly, s.fw = fly, fw

    def flags(s, fly, fw):
        if fly: return super().flags(fly, fw)
        f = material('Flag', img=BS.flag_tex(), rough=1); H = s.H; t = .06; zt = H.S(t); p = H.raw(t, zt); x, y, z = s.hd.get('staff', (max(.02, H.inner(t, zt) - .03), p.y, zt)); h = 1.25 + .04 * H.L; w, hh = .55 + .026 * H.L, .36 + .017 * H.L; h += s.lift(x, y - .09, z + h - hh * 1.1, w); fw.cyl((x, y, z - .28), (x, y - .10, z + h), .020, .013, seg=7, m=s.SPAR); mb = HB()
        for i in range(10): a, b = i / 10, (i + 1) / 10; mb.face([(w * a, 0, -hh / 2), (w * b, 0, -hh / 2), (w * b, 0, hh / 2), (w * a, 0, hh / 2)], (0, -1, 0), [(a, 0), (b, 0), (b, 1), (a, 1)])
        mb.build('Ensign', [f], empty('EnsignPole', (x, y - .09, z + h - hh * .6), s.root))

    def crab(s, md, rg, fw):
        H, hb = s.H, s.hull; y, yt = md['y'], md['tack']; foot = H.deck_y(y); zt = md.get('ztack', (H.deck_y(yt) if s.sp.get('platform') and H.plat_['y0'] <= yt <= H.plat_['y1'] else H.S(H.t_of(yt))) + .22); ang = md['ang']; r0 = md['r0']; rake = md.get('rake', .10); x = md.get('x', 0.0)
        h = (zt + math.tan(ang) * (yt - y) - foot + .45) / (1 + math.tan(ang) * math.tan(rake)); top = V(x, y + h * math.tan(rake), foot + h); n = 6; at = lambda f: V(x, y, foot) + (top - V(x, y, foot)) * f
        for i in range(n): hb.cyl(at(i / n), at((i + 1) / n), r0 * (1 - .35 * i / n), r0 * (1 - .35 * (i + 1) / n), seg=12, m=s.SPAR, caps=i in (0, n - 1), tile=2.0, turns=2)
        hb.lathe([(r0 * 1.9, 0), (r0 * 1.9, .07), (r0 * 1.2, .14), (r0, .16)], (x, y, foot), seg=12, kind='timber'); d = (top - V(x, y, foot)).normalized()
        for q in (-1, 1): hb.tube([top - d * .25 + V(q * r0 * .5, 0, 0), top + V(q * (r0 * .5 + .05), 0, .02), top + d * .16 + V(q * (r0 * .5 + .09), 0, 0)], [.045, .04, .025], 6, kind_m(s, 'timber'))          # a crutch at its head for the halyard
        for k in (.3, .55, .8): [hb.ring(at(k) + d * q * .035, r0 * (1 - .35 * k) + .010, .013, tuple(d), 10, 4, m=s.ROPE) for q in (-1, 0, 1)]
        rg.line((x, y, foot), top, r0 + .05, 'mast')
        for sd in (1, -1):
            for ys in md['stays']: e = s.hold(ys, sd); a = top - d * .22; a += V(e.x - a.x, e.y - a.y, 0).normalized() * (r0 * .8 + .02); fw.tube([a, e], .020, 5, m=s.ROPE); fw.ring(e, .055, .014, (0, 1, .3), 9, 4, m=s.ROPE); rg.line(a, e, .045, 'stay')
        if md.get('fore'): e = V(x, md['fore'], H.deck_y(md['fore']) + .1); fw.tube([top - d * .2, e], .020, 5, m=s.ROPE)
        if not hasattr(s, '_crab'): s._crab = junk_tex('sail_' + s.key, 0, 'pandanus', base=md.get('col'))
        ys = md.get('sheet', y - 1.5); yv = md.get('vang', ys - 1.0)
        tk = V(x, yt, zt); rg.crab(md['name'], tk, top, ang, md['yard'], md['bang'], md['boom'], y, [s.hold(ys, q) for q in (1, -1)], [s.hold(yv, q) for q in (1, -1)], s._crab, md.get('bite', .34), md.get('bow', .06), md.get('swing', .5), r0 + .10)
        fw.cyl(tk + V(0, 0, -.35), tk + V(0, 0, .05), .05, .04, seg=8, kind='timber'); fw.ring(tk, .10, .018, (0, 0, 1), 10, 5, m=s.ROPE); fw.cyl(top, top + V(0, 0, 1.3), .020, seg=6, m=s.SPAR); return top + V(0, 0, .3), s.root, top + V(0, 0, .95)

    # ------------------------------------------------------------------ and the rest
    def build(s):
        if s.hd.get('raft'): s.raft()
        else:
            for xo in s.off: s.shell(xo)
        if s.hd.get('platform'): s.platform()
        if s.hd.get('ama'): s.ama()
        if s.hd['wounds'] or s.hd.get('raft'):
            if s.hd['wounds']:
                for q in s.broken.values(): q.M = Matrix.Translation((max(s.off), 0, 0))
                lay = s.hd['strakes']; s.hd['strakes'] = ''.join(c if c in KIND else 'o' for c in lay); s.wounds(); s.hd['strakes'] = lay
            else: [(s.whole[k].build('Whole_%d' % k, s.M, s.root), s.broken[k].build('Broken_%d' % k, s.M, s.root)) for k in (1, 2)]
        s.rig(); s.gear(); s.extras(); (s.paddles() if s.hd.get('paddles') else None); (s.rowlocks() if s.hd.get('row') else None); s.colours(); s.clear(); [clean(q) for q in (s.hull, s.props)]; s.hull.build('Hull', s.M, s.root); s.props.build('Props', s.M, s.root); s.markers()
        s.dry(); print(s.key, 'triangles: hull', s.hull.tris(), 'props', s.props.tris())

    def dry(s):
        """Where the sea is not to be drawn: an oval inside each of her hulls at the waterline, as long as it can be without showing outside her."""
        H = s.H
        if s.hd.get('raft'): d = s.hd['raft']['deck']; return empty('Dry_0_%d_%d' % (100 * (d[1] - d[0]) * .5, 100 * d[2]), (0, 0, s.hd['raft']['z']), s.root)
        wet = s.hd.get('wet', .0)                                                  # (the rowboat flares: water that comes up her side is wider than her waterline)
        W = [(H.raw(t, wet).y, H.raw(t, wet).x if H.keel_z(t) < 0 else 0.0) for t in [i / 100 for i in range(101)]]; oval = lambda y, c, l, b: b * max(0.0, 1 - (abs(y - c) / l) ** 2.2) ** (1 / 2.2) if abs(y - c) < l else 0.0
        done = [0.0] * len(W); got = []; most = max(x for _, x in W)                                     # (one oval cannot fill a square end: up to three, each where it covers most that is still wet)
        for n in range({1: 3, 2: 2}.get(len(s.off), 1)):
            best = (0, None)
            for c in ([0.0] if n == 0 else [H.L * q / 40 for q in range(-19, 20)]):
                for b in [most * q / 10 for q in ((9.6,) if n == 0 else (4, 5, 6, 7, 8, 9))]:
                    l = min(H.L * .5, H.L * .52 - abs(c))
                    while l > .25 and any(oval(y, c, l, b) > x + .035 for y, x in W): l -= .05
                    if l <= .25: continue
                    g = sum(max(0.0, min(x, oval(y, c, l, b)) - d) for (y, x), d in zip(W, done))
                    if g > best[0]: best = (g, (c, l, b))
            if not best[1] or (n and best[0] < .35): break
            c, l, b = best[1]; got.append(best[1]); done = [max(d, min(x, oval(y, c, l, b))) for (y, x), d in zip(W, done)]
        k = 0
        for xo in s.off:
            for c, l, b in got: empty('Dry_%d_%d_%d' % (k, 100 * l, 100 * b), (xo, c, H.S(.5)), s.root); k += 1

    def rowlocks(s):
        """The rowboat's one pair of oars, their pins a little aft of him: the captain sits in the middle, facing aft, and pulls both."""
        H, pr = s.H, s.props; y, ys = s.hd['row']; t = H.t_of(y); zt = H.S(t) + .14; f = H.main_deck(t)
        for sd, tag in ((1, 'R'), (-1, 'L')):
            xt = H.raw(t, H.S(t)).x - .02; pr.box((sd * xt, y, H.S(t) + .035), (.08, .32, .05), T, bev=.012, seed=1); [pr.cyl((sd * xt, y + q * .065, H.S(t) + .04), (sd * xt, y + q * .065, H.S(t) + .22), .014, .011, m=s.IRON, seg=6) for q in (-1, 1)]
            reach, drop = 2.0, zt - .05; ang = math.atan2(drop, reach); outl = math.hypot(reach, drop); inl = xt - .08; d = V(math.cos(ang), 0, -math.sin(ang)); om = HB(s.trim); om.cyl(d * -(inl - .16), d * (outl - .55), .027, .023, seg=8, m=s.SPAR, tile=2.0); om.cyl(d * -(inl + .02), d * -(inl - .16), .018, .021, seg=8, m=s.SPAR); om.cyl(d * -.14, d * .12, .034, m=s.ROPE, seg=8)
            om.plate([(-.62, -.024), (-.42, -.050), (-.04, -.070), (0, -.055), (0, .055), (-.04, .070), (-.42, .050), (-.62, .024)], .026, d * outl, d, (math.sin(ang), 0, math.cos(ang)), 'light', seed=1); e = empty('Oar_%s_0' % tag, (sd * xt, y, zt), s.root); e.rotation_euler = (0, 0, 0 if sd > 0 else math.pi); om.build('OarMesh_%s_0' % tag, s.M, e); empty('OarGrip_%s_0' % tag, tuple(d * -(inl - .06)), e)
            r = empty('Rower_%s_0' % tag, (sd * .02, ys, f), s.root); r.rotation_euler = (0, 0, math.pi)

    def extras(s):
        """What they carry: gourds, baskets of fish and cacao, nets, harpoons, a fire on clay, bales of cotton, spare paddles, a cloth on hoops."""
        H, pr = s.H, s.props; dz = H.deck_y; hd = s.hd; clay = s.jar
        for (x, y, r) in hd.get('gourds', []):
            c = V(x, y, dz(y) + r * .9); pr.lathe([(0, -r * .9), (r * .7, -r * .7), (r, 0), (r * .72, r * .66), (r * .30, r * .95), (r * .26, r * 1.5), (r * .34, r * 1.55), (0, r * 1.5)], c, seg=12, m=s.mat('Gourd', (.46, .29, .10), .7), hard=1.2); pr.ring(c + V(0, 0, r * 1.1), r * .30, .008, (0, 0, 1), 9, 4, m=s.ROPE)
        for (x, y, r, m) in hd.get('hampers', []):
            z = dz(y); st = s.mat('Straw', (.50, .37, .16)); pr.lathe([(r * .72, 0), (r * .92, r * .5), (r, r * 1.1), (r * 1.05, r * 1.12), (r * .96, r * 1.12), (r * .90, r * .95), (0, r * .90)], (x, y, z), seg=14, m=st, hard=1.1); [pr.ring((x, y, z + r * q), r * (.76 + .22 * q), .010, (0, 0, 1), 14, 4, m=s.ROPE) for q in (.15, .5, .85)]
            col = {'cacao': (.17, .075, .035), 'maize': (.62, .40, .08), 'shell': (.70, .60, .48), 'fish': (.33, .37, .39), 'berry': (.25, .03, .05), 'fruit': (.55, .20, .04)}[m]; mm = s.mat('Heap_' + m, col, .8); import random; rr = random.Random(int(y * 100) + 7)
            for i in range(16): a, q = rr.uniform(0, math.tau), r * .78 * rr.random() ** .5; w = r * (.20 if m != 'fish' else .15); c = (x + q * math.cos(a), y + q * math.sin(a), z + r * (1.0 + .12 * (1 - q / r))); pr.lathe([(0, -w * (2.0 if m == 'fish' else 1)), (w * .7, -w * .6), (w * .85, 0), (w * .6, w * .7), (0, w * (1.9 if m == 'fish' else 1))], c, (math.cos(a * 3), math.sin(a * 3), .25), 6, m=mm, hard=2)
        for (x, y) in hd.get('fire', []):
            z = dz(y); pr.lathe([(0, 0), (.24, 0), (.27, .05), (.21, .09), (0, .06)], (x, y, z), seg=14, m=clay()); [pr.cyl((x + .15 * math.cos(a), y + .15 * math.sin(a), z + .09), (x - .10 * math.cos(a), y - .10 * math.sin(a), z + .13), .022, kind='char', seg=6) for a in (0, 1.1, 2.2, 3.4)]; pr.lathe([(.07, 0), (.04, .05), (0, .09)], (x, y, z + .08), seg=7, m=s.GLASS, hard=.4)
        for (x, y, l, k) in hd.get('spears', []):
            z = max(dz(y + q * l) for q in (0, .5, 1)) + hd.get('spearz', .50)
            for i in range(k): a = V(x + i * .035, y - .1 * i, z + .02 * (i % 2)); b = a + V(.02, l, .05); pr.cyl(a, b, .014, .012, seg=6, m=s.SPAR); pr.plate([(0, -.02), (.05, -.035), (.24, 0), (.05, .035), (0, .02)], .012, b, tuple((b - a).normalized()), (1, 0, 0), 'end', seed=i); pr.ring(b, .017, .007, tuple((b - a).normalized()), 7, 3, m=s.ROPE)
        for (x, y, w, l, h) in hd.get('packs', []):                                            # bales of cotton cloth or skins, corded
            z = dz(y); c = s.mat('Cloth', hd.get('packcol', (.60, .54, .42))); pr.box((x, y, z + h / 2), (w, l, h), m=c, bev=.022); [pr.beam((x - w / 2 - .006, y + q * l, z + h + .004), (x + w / 2 + .006, y + q * l, z + h + .004), .022, .014, m=s.ROPE, up=(0, 0, 1), bev=0) for q in (-.28, .28)]; [pr.beam((x + e * (w / 2 + .004), y + q * l, z), (x + e * (w / 2 + .004), y + q * l, z + h), .022, .014, m=s.ROPE, up=(e, 0, 0), bev=0) for q in (-.28, .28) for e in (-1, 1)]
        for (x, y) in hd.get('nets', []): z = dz(y); [pr.ring((x + .03 * math.cos(i * 2.1), y + .03 * math.sin(i * 1.7), z + .03 + .028 * i), .25 - .018 * i, .024, (.12 * math.cos(i), .12 * math.sin(i), 1), 14, 4, m=s.ROPE) for i in range(7)]; [pr.lathe([(0, -.04), (.035, 0), (0, .04)], (x + .27 * math.cos(a), y + .27 * math.sin(a), z + .05), seg=6, kind='light', hard=2) for a in (0, 1.3, 2.4, 3.9, 5.1)]
        for (x, y, a) in hd.get('bailers', []): z = dz(y); d = V(math.sin(a), math.cos(a), 0); pr.lathe([(0, 0), (.09, .01), (.12, .07), (.11, .075), (.08, .03), (0, .02)], (x, y, z), seg=10, kind='light'); pr.cyl(V(x, y, z + .06) + d * .10, V(x, y, z + .10) + d * .30, .014, seg=6, m=s.SPAR)
        for o in hd.get('awnings', []):                                                        # a cloth on hoops over the goods
            y0, y1, h = o['y0'], o['y1'], o['h']; n = 6; c = s.mat('Cotton', o.get('col', (.66, .60, .49))); rows = []
            for i in range(n):
                y = y0 + (y1 - y0) * i / (n - 1); t = H.t_of(y); w = o.get('w') or H.raw(t, H.S(t)).x - .05; z = o.get('z', H.S(t)); r = [V(o.get('x', 0) + w * math.copysign(abs(math.cos(a)) ** .75, math.cos(a)), y, z + h * math.sin(a) ** .8) for a in [math.pi * q / 12 for q in range(13)]]; rows.append(r); pr.tube([p - V(p.x - o.get('x', 0), 0, max(.12, p.z - z)).normalized() * .042 for p in r], .018, 5, m=s.SPAR)
            for i in range(n - 1):
                for q in range(o.get('open', 1), 12 - o.get('open', 1)):
                    P = [rows[i][q], rows[i + 1][q], rows[i + 1][q + 1], rows[i][q + 1]]; nn = V((P[0].x + P[3].x) / 2 - o.get('x', 0), 0, max(.05, (P[0].z + P[3].z) / 2 - rows[i][0].z)).normalized()
                    for sg in (1, -1): pr.face([p + nn * .012 * sg for p in P], nn * sg, [(0, 0), (1, 0), (1, 1), (0, 1)], c)
        for (x, y, l) in hd.get('spares', []): z = dz(y) + .06; pr.cyl((x, y - l / 2, z), (x + .04, y + l / 2 - .5, z), .018, seg=6, m=s.SPAR); pr.plate([(0, -.02), (.15, -.075), (.35, -.08), (.55, 0), (.35, .08), (.15, .075), (0, .02)], .02, (x + .04, y + l / 2 - .5, z), (0, 1, 0), (1, 0, 0), 'light', seed=2)
        for y in hd.get('benches', []): t = H.t_of(y); f = H.main_deck(t); w = H.inner(t, f + .40) + .01; pr.box((0, y, f + .415), (2 * w, .24, .035), 'light', bev=.012, seed=int(y * 7) + 3); pr.box((0, y, f + .20), (.05, .05, .40), T); [pr.plate([(-.12, .40), (.12, .40), (.10, .34), (0, .14)], .035, (q * (w - .02), y, f), (0, 1, 0), (0, 0, 1), T, seed=1) for q in (-1, 1)]
        if hd.get('cask'): x, y = hd['cask']; z = dz(y) + .17; pr.lathe([(0, -.22), (.125, -.22), (.155, -.10), (.160, 0), (.155, .10), (.125, .22), (0, .22)], (x, y - .35, z), (1, 0, 0), 14, kind='light', hard=.9); [pr.ring((x + q, y - .35, z), .152, .010, (1, 0, 0), 14, 4, m=s.IRON) for q in (-.13, .13)]
        if hd.get('grapnel'): x, y = hd['grapnel']; z = dz(y) + .05; pr.cyl((x, y - .30, z + .02), (x, y + .10, z + .10), .016, m=s.IRON, seg=6); [pr.tube([(x, y + .10, z + .10), (x + .10 * math.cos(a), y + .13, z + .10 + .10 * math.sin(a)), (x + .15 * math.cos(a), y + .04, z + .10 + .15 * math.sin(a))], [.016, .013, .006], 5, m=s.IRON) for a in (.8, 2.4, 3.9, 5.5)]; pr.ring((x, y - .33, z + .02), .035, .008, (1, 0, 0), 9, 4, m=s.IRON)
        if hd.get('tiller_small'): s.small_rudder()
        if hd.get('tube'): mb = HB(); mb.lathe([(.18, 0), (.18, .02), (.165, 1.68), (.16, 1.70), (0, 1.70)], seg=24, m=0, hard=.6); o = mb.build('Tube', [material('TubeRed', (.9, .2, .1), rough=.6)], s.root); o.location = (0, hd['row'][1] - .02, H.main_deck(.5))


def clean(hb):
    """Drop a face drawn twice in the same place (where her sides meet at the ends)."""
    seen, keep = set(), []
    for i, f in enumerate(hb.f):
        k = tuple(sorted(f))
        if k not in seen: seen.add(k); keep.append(i)
    hb.f, hb.n, hb.uv, hb.m = [[q[i] for i in keep] for q in (hb.f, hb.n, hb.uv, hb.m)]


def kind_m(s, kind):
    """A plain material in the colour of one of the strips, for round things that take no strip."""
    c = s.trim.pal.get(kind, (.4, .3, .2)); return s.mat('Tint_' + kind, tuple(x ** 2.2 for x in c))


if __name__ == '__main__':
    av = sys.argv; out = av[av.index('--outdir') + 1] if '--outdir' in av else os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/models/ships'); only = av[av.index('--only') + 1].split(',') if '--only' in av else list(CANOES)
    for key in only: Canoe(key).build(); export_glb(os.path.normpath(os.path.join(os.path.abspath(out), key + '.glb')))
