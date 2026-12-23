"""Cape & Crown: people as one description of shape (Stage 1.83). Bodies, heads, hair and beards as signed distances and
tapered locks; everything a person wears (wear.py) is cut from the body's own shape grown outward, so it fits every build.

Metres, z up, facing +y. Body(kind, fat, fit) is a man, a woman or a child (boys and girls alike); fat -1 thin .. 1 stout,
fit 0 soft .. 1 strong. Head(b, jaw, nose, long) the features of the face. build_people.py makes the game's data of it.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator, CubicSpline
from skimage.measure import marching_cubes
import fast_simplification as fs
A = np.array
unit = lambda v: v / (np.linalg.norm(v) + 1e-12)
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

# ------------------------------------------------------------------ distances
def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25
def smax(a, b, k): return -smin(-a, -b, k)
def rcone(P, a, b, ra, rb):
    a = A(a, float); d = A(b, float) - a; t = np.clip(((P - a) @ d) / (d @ d + 1e-12), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * d, axis=1) - (ra + (rb - ra) * t)
def ell(P, c, r):
    r = A(r, float); q = (P - A(c, float)) / r; n = np.linalg.norm(q, axis=1)
    return (n - 1) * n / (np.linalg.norm(q / r, axis=1) + 1e-9)
_pc = {}
def secs_at(secs, z):
    key = tuple(map(tuple, sorted(secs)))
    if key not in _pc:
        s = A(key); _pc[key] = (s[0, 0], s[-1, 0], [PchipInterpolator(s[:, 0], s[:, i]) for i in range(1, s.shape[1])])
    lo, hi, c = _pc[key]; z = np.clip(z, lo, hi); return lo, hi, [f(z) for f in c]
def loft(P, secs, n=2.3):
    """An upright form given by sections (z, half width, half depth, how far forward)."""
    lo, hi, (rx, ry, cy) = secs_at(secs, P[:, 2])
    q = (np.abs(P[:, 0] / rx) ** n + np.abs((P[:, 1] - cy) / ry) ** n) ** (1 / n)
    return np.maximum((q - 1) * np.minimum(rx, ry), np.maximum(lo - P[:, 2], P[:, 2] - hi))
def turn(P, c, rx=0., ry=0.):
    Q = P - A(c); a, d = np.cos(rx), np.sin(rx); Q = np.stack([Q[:, 0], a * Q[:, 1] + d * Q[:, 2], -d * Q[:, 1] + a * Q[:, 2]], 1)
    a, d = np.cos(ry), np.sin(ry); return np.stack([a * Q[:, 0] - d * Q[:, 2], Q[:, 1], d * Q[:, 0] + a * Q[:, 2]], 1)
SIDES = (1, -1)
def mir(v, sd): return A([v[0] * sd, v[1], v[2]])

# ------------------------------------------------------------------ bodies
class Body:
    def __init__(s, kind='man', fat=0., fit=.3, jaw=0., nose=0., long=0.):
        s.kind, s.fat, s.fit, s.jaw, s.nose, s.long = kind, fat, fit, jaw, nose, long
        s.__dict__.update({'man': dict(H=1.70, head=.232, sh=1.395, shx=.166, chest=1.26, waist=1.080, hip=.905, hipx=.088, knee=.485, g=1.0),
             'woman': dict(H=1.58, head=.222, sh=1.290, shx=.140, chest=1.175, waist=1.015, hip=.855, hipx=.086, knee=.457, g=.9),
             'child': dict(H=1.26, head=.214, sh=.972, shx=.112, chest=.885, waist=.765, hip=.635, hipx=.064, knee=.345, g=.70)}[kind])
        s.chin = s.H - s.head; s.hc = A([0, .006, s.chin + s.head * .515]); s.hs = s.head / .238
        a = np.radians(24); s.arm_dir = A([np.sin(a), 0, -np.cos(a)]); q = s.sh / 1.405
        s.up, s.lo = (.205, .18) if kind == 'child' else (.288 * q, .250 * q)
        s.S = A([s.shx, -.008, s.sh - .050 * s.g]); s.E = s.S + s.arm_dir * s.up; s.W = s.E + unit(s.arm_dir + A([0, .10, 0])) * s.lo; s.L = np.linalg.norm(s.W - s.S)
        s.Hp = A([s.hipx, 0, s.hip]); s.Kn = A([s.hipx * 1.02, .008, s.knee]); s.An = A([s.hipx * 1.05, -.012, .075 * s.g + .005])
        s.fp, s.ft = max(fat, 0), max(-fat, 0); s.neck_r = .050 * s.g * {'man': 1.04, 'woman': .90, 'child': .92}[kind]
        # the eyes, in heads: where, half as wide, how high above and below, the ball's radius, tilt, fold of the lid, lash and brow
        s.eye = {'man': dict(x=.0325, z=-.0155, w=.0168, up=.0094, lo=.0060, R=.0225, front=.0815, tilt=.02, fold=.0017, lash=.0012, points=(0, 0, 1), reach=.8, brow=.0031, gap=.0072),
                 'woman': dict(x=.0362, z=-.0200, w=.0187, up=.0146, lo=.0088, R=.0246, front=.0835, tilt=.05, fold=.0015, lash=.0026, points=(8, -.15, .98), reach=1.05, brow=.0023, gap=.0088),
                 'child': dict(x=.0355, z=-.0215, w=.0185, up=.0132, lo=.0086, R=.0245, front=.0845, tilt=.03, fold=.0012, lash=.0018, points=(4, .45, .98), reach=.8, brow=.0022, gap=.0098)}[kind]
        E = s.eye; E['C'] = A([E['x'] - .0050, E['front'] - E['R'], E['z'] + .0010])
        s.T = s._torso(); s.Lb = s._limbs()
    def _torso(s):
        g, m, fp, ft = s.g, s.fit, s.fp, s.ft; z = lambda a, b, t: a + (b - a) * t
        hw, ww, cw, dep = {'man': (.149, .134, .160, .100), 'woman': (.158, .108, .130, .088), 'child': (.104, .092, .104, .074)}[s.kind]
        return [(s.hip - .07 * g, hw * .90 + .02 * fp - .010 * ft, dep * 1.05 + .02 * fp, -.012), (s.hip + .01, hw + .030 * fp - .014 * ft, dep * 1.10 + .030 * fp - .008 * ft, -.012),
                (z(s.hip, s.waist, .5), (hw + ww) / 2 + .042 * fp - .014 * ft, dep + .050 * fp - .01 * ft, .012 * fp), (s.waist, ww + .056 * fp - .014 * ft + .004 * m, dep * .90 + .062 * fp - .010 * ft, .004 + .022 * fp),
                (z(s.waist, s.chest, .55), (ww + cw) / 2 + .044 * fp - .012 * ft + .006 * m, dep * .97 + .046 * fp - .01 * ft, .004 + .012 * fp), (s.chest, cw + .026 * fp - .012 * ft + .014 * m, dep * 1.06 + .024 * fp - .012 * ft + .010 * m, 0),
                (z(s.chest, s.sh, .72), cw * .95 + .012 * fp - .006 * ft + .012 * m, dep * .88 + .012 * fp, -.008), (s.sh - .014 * g, cw * .74 + .008 * m, dep * .74, -.012), (s.sh + .022 * g, cw * .44 + .010 * m, dep * .60, -.014),
                (s.sh + .05 * g, .052 * g + .006 * fp + .006 * m, .05 * g, -.012)]
    def _limbs(s):
        g, m, fp, ft = s.g, s.fit, s.fp, s.ft; q = 1 + .24 * fp - .13 * ft; w = .92 if s.kind == 'woman' else 1; arm = 1 + .20 * m; leg = 1 + .10 * m; out = []
        for sd in SIDES:
            sh, e, wr, hp, k, an = (mir(v, sd) for v in (s.S, s.E, s.W, s.Hp, s.Kn, s.An)); cf = k + (an - k) * .32 + A([0, -.012 * g, 0])
            out += [('arm', sd, sh, sh + (e - sh) * .15, (.049 + .008 * m) * g * w * (1 + .10 * fp), .049 * g * w * arm * q), ('arm', sd, sh, e, .049 * g * w * arm * q, .038 * g * w * q),
                    ('arm', sd, sh + (e - sh) * .35, sh + (e - sh) * .6, .046 * g * w * arm * q, .044 * g * w * arm * q), ('arm', sd, e, e + (wr - e) * .3, .039 * g * w * q, .042 * g * w * arm * q),
                    ('arm', sd, e + (wr - e) * .3, wr, .040 * g * w * arm * q, .0255 * g * w * (1 + .1 * fp)), ('leg', sd, hp + A([sd * .004, 0, -.01]), k, .086 * g * leg * q * (1.03 if s.kind == 'woman' else 1), .051 * g * q),
                    ('leg', sd, k, cf, .050 * g * q, .054 * g * leg * q), ('leg', sd, cf, an, .052 * g * leg * q, .034 * g), ('leg', sd, an + A([0, -.012, -.035 * g]), an + A([sd * .012 * g, .112 * g, -.052 * g]), .034 * g, .026 * g)]
        return out
    def sdf(s, P, k=.035):
        d = loft(P, s.T); g = s.g
        if s.kind == 'woman':
            for sd in SIDES: d = smin(d, ell(P, (sd * .056, .056 + .01 * s.fp, s.chest + .008), A([.055, .050, .055]) * (1 + .12 * s.fat)), .055)
        for sd in SIDES: d = smin(d, ell(P, (sd * .066 * g, -.040 * g, s.hip - .015), A([.078, .070, .088]) * g * (1 + .14 * s.fat)), .05)
        d = smin(d, rcone(P, (0, -.014, s.sh + .02), (0, 0, s.chin + .045), s.neck_r * (1.06 + .14 * s.fit * (s.kind == 'man') + .12 * s.fp), s.neck_r), .04)
        limb = {}
        for nm, sd, a, b, ra, rb in s.Lb:
            x = rcone(P, a, b, ra, rb); key = (nm, sd); limb[key] = smin(limb[key], x, .022) if key in limb else x
        for (nm, sd), x in limb.items(): d = smin(d, x, k * (1.15 if nm == 'arm' else 1.0))
        return d
    def arm(s, P):
        """How far down either arm a point lies (m from the shoulder), and how much it belongs to an arm (> 0)."""
        x = np.abs(P[:, 0]); Q = np.stack([x, P[:, 1], P[:, 2]], 1); return (Q - s.S) @ s.arm_dir, x - (s.S[0] - .035 * s.g + np.maximum(0, s.S[2] - P[:, 2]) * .20)
    # -------------------------------------------------------------- the head
    def head_sdf(s, P):
        q = (P - s.hc) / s.hs; man, ch = s.kind == 'man', s.kind == 'child'
        q = q / A([1, 1, 1 + .055 * s.long]); w = (1 + .075 * s.fp - .035 * s.ft) ; j = {'man': 1.04, 'woman': .94, 'child': .98}[s.kind] * (1 + .10 * s.jaw); c = {'man': 1.14, 'woman': .94, 'child': .98}[s.kind] * (1 + .16 * s.jaw)
        d = ell(q, (0, -.013, .030), (.081, .101, .093))
        face = [(-.122, .019 * c, .017, .066), (-.112, (.034 if man else .0375) * c * w, .034, .054), (-.092, (.0510 if man else .0540) * j * w, .056, .036), (-.058, .0655 * j * w, .076, .014), (-.012, .0755 * (1 + .03 * s.fat), .087, .001), (.03, .0785, .092, -.004)]
        d = smin(d, loft(q, face, 2.25 if man else 2.12), .020)
        for sd in SIDES:
            E = s.eye; d = smax(d, -ell(q, (sd * E['x'], .1165 if man else .1180, E['z'] + .002), (.028, .022, .021)), .022)             # eye sockets
            d = smin(d, ell(q, (sd * .040, .052, -.046), (.026, .030, .024 if man else .028)), .036)                    # cheeks, full rather than hollow
            if man: d = smin(d, ell(q, (sd * .043, .022, -.088), (.013, .026, .016)), .036)                              # the angle of the jaw
            ear = ell(q, (sd * .0805, -.012, -.018), (.0090, .0200, .0300)); ear = smax(ear, -ell(q, (sd * .0905, -.004, -.0150), (.0080, .0115, .0190)), .003)
            ear = smin(ear, ell(q, (sd * .0850, .0010, -.0190), (.0030, .0045, .0055)), .004); d = smin(d, ear, .006)                    # ears: rim, hollow, and the little flap before it
            if man: d = smin(d, rcone(q, (sd * .010, .0885, .010), (sd * .046, .0745, .012), .0045, .0035), .020)         # brow
        for sd in SIDES: d = smin(d, np.linalg.norm(q - E['C'] * [sd, 1, 1], axis=1) - E['R'] - .0021, .007)              # the eyes under their lids
        n = {'man': 1.12, 'woman': .84, 'child': .52}[s.kind] * (1 + .45 * s.nose); wide = .72 + .28 * n; tip = .0880 + .0110 * n
        d = smin(d, rcone(q, (0, .0815, .006), (0, tip - .0035, -.0270), .0042, .0050 + .0008 * n), .014)                               # nose: bridge,
        d = smin(d, ell(q, (0, tip - .0005, -.0335), A([.0068, .0066, .0058]) * (.80 + .20 * n)), .007)                                    # tip,
        for sd in SIDES: d = smin(d, ell(q, (sd * .0088 * wide, tip - .0085, -.0365), A([.0044, .0080, .0056]) * (.78 + .22 * n)), .0045)            # wings,
        d = smin(d, rcone(q, (0, tip - .0030, -.0390), (0, tip - .0120, -.0425), .0024, .0030), .004)                                    # what parts them,
        for sd in SIDES: d = smax(d, -ell(q, (sd * .0050 * wide, tip - .0065, -.0425), (.0024 * wide, .0042, .0034)), .0016)                          # and nostrils
        d = smin(d, ell(q, (0, .0735, -.0715), (.0235, .0165, .0190)), .022); d = smax(d, -rcone(q, (0, .0945 + .0000 * n, -.0480), (0, .0948, -.0590), .0016, .0022), .006)
        d = smin(d, ell(q, (0, .075, -.110), (.015 * c, .014, .012)), .016)
        return d * s.hs
    def headneck(s, P):
        lo = s.sh + .045 * s.g; return smin(s.head_sdf(P), np.maximum(rcone(P, (0, -.014, s.sh + .02), (0, 0, s.chin + .045), s.neck_r * 1.0, s.neck_r), lo - P[:, 2]), .020)

# ------------------------------------------------------------------ meshes
def grad(f, V, e=1.5e-3):
    G = np.stack([f(V + A(o) * e) - f(V - A(o) * e) for o in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1)
    return G / (np.linalg.norm(G, axis=1, keepdims=True) + 1e-12)
def project(f, V, n=5, lim=.03):
    for _ in range(n): V = V - np.clip(f(V), -lim, lim)[:, None] * grad(f, V)
    return V
def sample(f, lo, hi, h):
    """Distances on a grid; only the blocks the surface can run through are worked out finely."""
    n = np.ceil((hi - lo) / h / 4).astype(int); H = 4 * h; c = [lo[i] + (np.arange(n[i]) + .5) * H for i in range(3)]
    C = np.stack(np.meshgrid(*c, indexing='ij'), -1).reshape(-1, 3); d = np.concatenate([f(C[i:i + 300000]) for i in range(0, len(C), 300000)]); near = np.abs(d) < H * 1.75
    D = np.repeat(np.repeat(np.repeat(np.where(d > 0, H, -H).reshape(n), 4, 0), 4, 1), 4, 2).astype(float)
    o = (np.stack(np.meshgrid(*[np.arange(4)] * 3, indexing='ij'), -1).reshape(-1, 3) + .0) * h; K = np.stack(np.unravel_index(np.where(near)[0], n), 1)
    if len(K):
        P = (lo + K[:, None] * H + o[None]).reshape(-1, 3); v = np.concatenate([f(P[i:i + 300000]) for i in range(0, len(P), 300000)]); I = (K[:, None] * 4 + np.round(o / h).astype(int)[None]).reshape(-1, 3); D[I[:, 0], I[:, 1], I[:, 2]] = v
    return D
def simplify(V, F, tris):
    if len(F) <= tris: return V, F
    for agg in (3, 5, 7, 10):                                  # (some shapes hold out against the gentler ones)
        V, F = fs.simplify(V.astype(np.float32), F.astype(np.int32), 1 - tris / len(F), agg=agg)
        if len(F) <= tris * 1.25: break
    return V.astype(float), F
def face_out(V, F, N):
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); return F if (np.einsum('ij,ij->i', fn, N[F[:, 0]]) > 0).mean() > .5 else F[:, ::-1]
def mesh(f, lo, hi, h, tris):
    lo, hi = A(lo, float) - h, A(hi, float) + h; D = sample(f, lo, hi, h)
    if D.min() > 0 or D.max() < 0: raise ValueError('nothing there')
    D[[0, -1]] = np.maximum(D[[0, -1]], h); D[:, [0, -1]] = np.maximum(D[:, [0, -1]], h); D[:, :, [0, -1]] = np.maximum(D[:, :, [0, -1]], h)
    V, F, _, _ = marching_cubes(D, 0.0, spacing=(h,) * 3); V, F = simplify(V + lo, F, tris); V = project(f, V, 2, h); N = grad(f, V); return V, face_out(V, F, N), N
def normals(V, F):
    N = np.zeros_like(V); fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    for j in range(3): np.add.at(N, F[:, j], fn)
    return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9)
def join(parts):
    V, F, N, o = [], [], [], 0
    for v, f, n in parts: V.append(v); F.append(f + o); N.append(n); o += len(v)
    return np.concatenate(V), np.concatenate(F), np.concatenate(N)
def blade(pts, w, t, c, ring=6, n=8, prof=(.75, 1, .9, .5, .02)):
    """A leaf-shaped lock (or ribbon, or feather) along `pts`, w wide and t thick, its flat side toward `c`."""
    pts = A(pts, float); U = np.linspace(0, 1, n); C = CubicSpline(np.linspace(0, 1, len(pts)), pts)(U); T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-9; V, F = [], []
    for i, p in enumerate(C):
        o = p - A(c, float); o = unit(o - T[i] * (o @ T[i])); s = np.cross(T[i], o); k = np.interp(U[i], [0, .25, .6, .85, 1], prof)
        for q in range(ring): a = 2 * np.pi * q / ring; V.append(p + s * np.cos(a) * w * k + o * np.sin(a) * t * k * (1 if np.sin(a) > 0 else .4))
    for i in range(n - 1):
        for q in range(ring): a, b = i * ring + q, i * ring + (q + 1) % ring; F += [[a, b, a + ring], [b, b + ring, a + ring]]
    V, F = A(V), A(F); N = normals(V, F); ctr = np.repeat(C, ring, 0)
    if (np.einsum('ij,ij->i', N, V - ctr) > 0).mean() < .5: F = F[:, ::-1]; N = -N
    return V, F, N
_ico = None
def ball(c, r):
    """A little round thing (a button, a bead): r a radius or three."""
    global _ico
    if _ico is None:
        t = (1 + 5 ** .5) / 2; v = A([(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)], float)
        _ico = v / np.linalg.norm(v[0]), A([(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)])
    v, f = _ico; V = A(c, float) + v * A(r, float); return V, face_out(V, f, v), v.copy()
def orb(c, r):
    """A rounder ball, for what is big enough to be seen so."""
    V, F, _ = ball((0, 0, 0), 1.); m = {}; V = list(V)
    def mid(i, j):
        k = (min(i, j), max(i, j))
        if k not in m: m[k] = len(V); V.append(unit(V[i] + V[j]))
        return m[k]
    F = [t for a, b, d in F for ab, bd, da in [(mid(a, b), mid(b, d), mid(d, a))] for t in ((a, ab, da), (ab, b, bd), (da, bd, d), (ab, bd, da))]; V = A(V); return A(c, float) + V * A(r, float), A(F), unit_rows(V / A(r, float))
def tube(pts, r, ring=6, closed=False):
    pts = A(pts, float); n = len(pts); V, F = [], []
    for i in range(n):
        t = unit(pts[(i + 1) % n] - pts[i - 1]) if closed else unit(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]); u = unit(np.cross(t, [0, 0, 1.] if abs(t[2]) < .9 else [0, 1., 0])); v = np.cross(t, u)
        for q in range(ring): a = 2 * np.pi * q / ring; V.append(pts[i] + (u * np.cos(a) + v * np.sin(a)) * r)
    for i in range(n if closed else n - 1):
        for q in range(ring): a, b, c, d = i * ring + q, i * ring + (q + 1) % ring, ((i + 1) % n) * ring + q, ((i + 1) % n) * ring + (q + 1) % ring; F += [[a, b, c], [b, d, c]]
    V, F = A(V), A(F); N = unit_rows(V - np.repeat(pts, ring, 0)); return V, face_out(V, F, N), N
def unit_rows(V): return V / (np.linalg.norm(V, axis=1, keepdims=True) + 1e-9)

# ------------------------------------------------------------------ hands
def hands(b):
    out = []
    for sd in SIDES:
        w, d = mir(b.W, sd), mir(unit(b.W - b.E), sd); f = A([0, 1., 0]); f = unit(f - d * (f @ d)); n = np.cross(d, f); g = b.g * (.93 if b.kind == 'woman' else 1.03); X = lambda a, c, e=0.: w + (d * a + f * c + n * e) * g
        def h(P):
            x = rcone(P, X(-.03, 0), X(.012, 0), .0245 * g, .024 * g)
            for a, c, r, a2, c2, r2 in ((.03, .014, .0155, .074, .018, .0125), (.03, -.014, .0155, .070, -.018, .0125), (.05, 0, .014, .078, 0, .013)): x = smin(x, rcone(P, X(a, c), X(a2, c2), r * g, r2 * g), .02)
            for c, l in ((.026, .066), (.009, .076), (-.009, .070), (-.026, .054)): x = smin(x, smin(rcone(P, X(.078, c * .92), X(.078 + l * .5, c, -.004 * sd), .0088 * g, .0082 * g), rcone(P, X(.078 + l * .5, c, -.004 * sd), X(.078 + l, c * .94, -.016 * sd), .0082 * g, .0066 * g), .004), .007)
            return smin(x, smin(rcone(P, X(.022, .022), X(.058, .046, -.008 * sd), .013 * g, .0098 * g), rcone(P, X(.058, .046, -.008 * sd), X(.088, .050, -.018 * sd), .0095 * g, .0075 * g), .005), .014)
        c = X(.06, .005); out.append(mesh(h, c - .125 * g, c + .125 * g, .0042 * g + .0004, 520))
    return join(out)

# ------------------------------------------------------------------ hair
STYLES = {'man': ['crop', 'short', 'swept', 'page', 'shoulder', 'tied', 'topknot', 'curls', 'locs', 'shaved_tail'], 'woman': ['long', 'bun', 'tied', 'braids', 'crown', 'curls', 'locs', 'high_bun', 'side'], 'child': ['boy', 'short', 'braids', 'long', 'curls', 'page']}
def hair(b, style, hat=False):
    """`hat`: as it lies under a hat, pressed flat above the brim."""
    r = np.random.default_rng(abs(hash_(style)) % 9999); U = r.uniform; L = []; c = b.hc + A([0, -.013, .03]) * b.hs
    def on(lon, lat, out): lo, la = np.radians(lon), np.radians(lat); n = A([np.cos(la) * np.cos(lo), np.cos(la) * np.sin(lo), np.sin(la)]); return b.hc + (n * A([.083, .101, .093]) + A([0, -.013, .030]) + n * out) * b.hs
    def lock(path, w, t=.0075, ring=5, n=7): L.append(blade([on(*p) if len(p) == 3 else b.hc + A(p[:3]) * b.hs for p in path], w * b.hs, t * b.hs, c, ring, n))
    q_ = lambda P: (P - b.hc) / b.hs
    tight = style in ('curls', 'locs', 'crown'); back = style in ('bun', 'braids', 'high_bun', 'topknot', 'tied', 'shaved_tail', 'crown')
    def cap(P):
        q = q_(P); d = ell(q, (0, -.015, .033), A([.0885, .1070, .1000]) + (.012 if style == 'curls' else 0) + A([0, 0, .0085 if not (tight or back) and not hat else 0])); x, y, z = q.T; brow = .060 - 1.5 * np.maximum(0, np.abs(x) - .046) - .75 * np.maximum(0, .025 - y)
        if style == 'shaved_tail': brow = .060 + .9 * np.maximum(0, y + .02)
        d = smax(d, np.maximum(brow, -.070 if not back else -.058) - z, .008)
        if style == 'curls': d = d + .0042 * np.sin(x * 260) * np.sin(y * 250 + 1) * np.sin(z * 255)
        return d * b.hs
    L.append(mesh(cap, b.hc - .16 * b.hs, b.hc + .17 * b.hs, .0065 if style == 'curls' else .0085, 1500 if style == 'curls' else 700))
    # ---- in front
    if style in ('bun', 'braids', 'high_bun', 'side'):                 # combed back from a parting
        p0 = 0 if style != 'side' else 14
        for sd in SIDES:
            for i in range(9):
                u = i / 8; s0 = 90 - sd * (2 + u * 5) + p0; lock([(s0, 40 + u * 42, .006), (90 - sd * (24 + u * 16) + p0 * .5, 30 + u * 44, .013 + .004 * r.random()), (90 - sd * (72 + u * 26), 4 + u * 48, .014), (90 - sd * (128 + u * 24), -12 + u * 44, .012), (90 - sd * 176, -4 + u * (34 if style != 'high_bun' else 70), .013)], .0165, .0075, 5, 8)
            lock([(90 - sd * 26, 38, .010), (90 - sd * 44, 14, .017), (90 - sd * 53, -14, .017), (90 - sd * 50, -40, .012), (90 - sd * 56, -58, .010)], .0070, .0045, 4)
            lock([(90 - sd * 32, 38, .009), (90 - sd * 52, 10, .015), (90 - sd * 60, -20, .016), (90 - sd * 58, -46, .009)], .0055, .0040, 4)
    elif style in ('topknot', 'tied', 'crown', 'shaved_tail'):              # combed straight back
        if b.kind != 'man' and style == 'tied':                            # with a few strands left loose at the temples
            for sd in SIDES:
                for lo_, w_, e_ in ((20, .0085, -34), (31, .0080, -50), (42, .0065, -22)): lock([(90 - sd * lo_ * .7, 46, .008), (90 - sd * (lo_ + 10), 26, .016), (90 - sd * (lo_ + 25), -4, .016), (90 - sd * (lo_ + 22), e_, .010)], w_, .0045, 4)
        for i in range(15):
            u = i / 14 * 2 - 1; lon = 90 - u * 78; lock([(lon, 34 - 26 * u * u, .005), (lon, 56 - 24 * u * u, .014), (lon - u * 30, 74 - 40 * abs(u), .015), (270 + u * 60, 48 - 30 * abs(u), .014), (270 + u * 22, 22 - 24 * abs(u), .014)] if style != 'shaved_tail' else [(lon - u * 60, 60 - 46 * abs(u), .004), (270 + u * 70, 46 - 34 * abs(u), .012), (270 + u * 40, 24 - 26 * abs(u), .013), (270 + u * 14, 8 - 12 * abs(u), .013)], .0150, .0070)
    elif not tight:
        n = {'crop': 9, 'page': 11}.get(style, 9); side = {'short': 22, 'swept': 40, 'page': 0, 'shoulder': 30, 'long': 26, 'boy': -20, 'crop': 14}[style]; end0 = {'short': 22, 'crop': 32, 'swept': 12, 'page': 18, 'shoulder': 14, 'long': 14, 'boy': 12}[style]
        for lay in range(3):
            for i in range(n - lay):
                u = (i + .5 * lay) / (n - 1) * 2 - 1; lon = 90 - u * 58; k = side + U(-7, 7); lift = .007 + .009 * lay + U(0, .003)
                end = end0 - 24 * u * u + U(-8, 6) + 8 * lay
                lock([(90 - (u * 26 + k * .8), 82, .015 + lift * .5), (lon - k * .45, 62, .0135 + lift * .75), (lon - k * .05, 42, .0125 + lift * .75), (lon + k * .45, 26 - 10 * u * u, .011 + lift * .7), (lon + k * .95, end, .005 + lift * .5)], U(.0135, .0205) * (1 - .12 * lay), .0070)
    # ---- the sides and back of loose hair
    if style in ('short', 'crop', 'swept', 'boy', 'page', 'shoulder', 'long'):
        low = {'short': -20, 'crop': -10, 'swept': -30, 'boy': -26, 'page': -50, 'shoulder': 0, 'long': 0}[style]; hang = style in ('shoulder', 'long'); Lz = {'shoulder': -.165, 'long': -.33}.get(style, 0)
        for row in range(4):
            m = 17 - row
            for i in range(m):
                u = (i + .5 * (row % 2)) / (m - 1) * 2 - 1; lon = 270 + u * 128; top = 80 - row * 13; lift = .0175 - .0028 * row + U(-.002, .003); fr = max(0, abs(u) - .68) * 3
                if fr > .5 and row == 3: continue
                if not hang:
                    bot = (-62 + row * 12 if style != 'crop' else -46 + row * 14) * (1 - fr) + low * fr + U(-6, 6); flip = {'swept': .012, 'boy': .012, 'short': .004, 'page': -.004, 'crop': .002}[style]
                    lock([(lon, top, lift * .95), (lon + U(-4, 4), top - 28, lift), (lon + U(-4, 4), (top + bot) / 2 - 8, lift * .92), (lon + U(-8, 8), bot, .006 + flip + U(-.002, .004))], U(.0145, .0205), .0072)
                else:
                    a = np.radians(lon); R = 1.05 - .06 * row; x, y = .083 * R * np.cos(a), .101 * R * np.sin(a) - .013; z = Lz * (1 - .12 * abs(u)) + U(-.018, .018) + .02 * row; x2, y2 = x * (.92 if style == 'long' else 1.08) + U(-.006, .006), (min(y, .030) if y > 0 else y * .86) + U(-.004, .004)
                    lock([(lon, top, lift * .95), (lon, top - 34, lift * .92), (x * 1.13, y * 1.10, -.030, 0), (x * 1.10, y * 1.04, -.030 + z * .42, 0), (x2, y2, -.02 + z, 0)], U(.0150, .0205), .0085, 5, 9)
        if style in ('crop', 'boy', 'swept', 'short'):
            for i in range(7): a = 90 + i * 51; lock([(a, 84, .006), (a + 14, 72, .020), (a + 24 + U(-9, 9), 56, .030)], .0120, .0060, 5, 5)
    # ---- gathered hair
    knot = {'bun': (0, -.124, .012), 'high_bun': (0, -.072, .128), 'topknot': (0, -.040, .148), 'side': (.052, -.112, -.028)}.get(style)
    if knot is not None:
        k = A(knot); R = A([.036, .031, .034]) if style != 'topknot' else A([.022, .022, .027]); L.append(mesh(lambda P: ell(q_(P), k, R) * b.hs, b.hc + (k - .05) * b.hs, b.hc + (k + .05) * b.hs, .0065, 220))
        ax = unit(k - A([0, -.013, .03])); u_ = unit(np.cross(ax, [0, .2, 1.])); v_ = np.cross(ax, u_)
        for i in range(7): lock([tuple(k + ax * (.026 * np.sin(t * 1.5) * R[1] / .031) + (u_ * np.cos(i * .9 + t) + v_ * np.sin(i * .9 + t)) * R[0] * (1.04 - .55 * t / 2.2)) + (0,) for t in (0, .7, 1.4, 2.1)], .0110, .0070, 5, 6)
    if style in ('tied', 'shaved_tail'):
        n0, z1 = (9, -.215) if b.kind == 'woman' else ((6, -.150) if style == 'tied' else (4, -.120))
        for i in range(n0): u = (i / (n0 - 1) * 2 - 1); lock([(0, -.104, .000, 0), (u * .016, -.132, -.030, 0), (u * .026, -.128, z1 * .55, 0), (u * .020 + U(-.006, .006), -.108, z1 * (1 - .2 * abs(u)) + U(-.012, .012), 0)], .0135, .0095, 5, 8)
        L.append(tube([b.hc + A([np.cos(t) * .017, -.114 + np.sin(t) * .007, -.006 + np.sin(t) * .014]) * b.hs for t in np.linspace(0, 2 * np.pi, 9)[:-1]], .0055 * b.hs, 5, True))
    if style == 'braids':
        for sd in SIDES:
            m = 11 if b.kind == 'woman' else 9
            for i in range(m):
                t = i / (m - 1); k = A([sd * (.064 + .010 * np.sin(t * 3)) + (i % 2 - .5) * .008, -.076 + .072 * min(1, t * 1.7), -.050 - (.245 if b.kind == 'woman' else .175) * t]); w = .0165 * (1 - .32 * t)
                L.append(orb(b.hc + k * b.hs, A([w, w * .92, .0150]) * b.hs))
            lock([(sd * .062, -.004, -.050 - (.250 if b.kind == 'woman' else .180), 0), (sd * .063, -.002, -.085 - (.250 if b.kind == 'woman' else .180), 0), (sd * .060, 0, -.115 - (.250 if b.kind == 'woman' else .180), 0)], .0115, .0095)
    if style == 'crown':                                               # a plait wound round the head
        for i in range(26): t = i / 26 * 2 * np.pi; k = A([np.cos(t) * .088, np.sin(t) * .106 - .015, .058 + .020 * np.sin(t) + (i % 2 - .5) * .009]); L.append(ball(b.hc + k * b.hs, A([.0165, .0165, .0135]) * b.hs))
    if style == 'locs':
        for i in range(46):
            lon = 270 + (i % 23 / 22 * 2 - 1) * 118; row = i // 23; z = (-.10 if b.kind == 'man' else -.20) * U(.75, 1.1); a = np.radians(lon); x, y = .083 * 1.12 * np.cos(a), .101 * 1.09 * np.sin(a) - .013
            lock([(lon, 74 - row * 22, .010), (lon, 40 - row * 12, .019), (x, y, -.012, 0), (x * 1.04, y * 1.0, -.02 + z * .5, 0), (x * 1.0, y * .95, -.02 + z, 0)], .0075, .0075, 4, 7) if True else None
    V, F, N = join(L)
    if hat:
        q = (V - b.hc) / b.hs; f = lambda P: ell(P - b.hc, A([0, -.013, .030]) * b.hs, A([.0845, .1030, .0950]) * b.hs); m = (q[:, 2] > .046 - .12 * np.maximum(0, -q[:, 1])) ; m &= f(V) > 0; V = V.copy(); V[m] = project(f, V[m], 5)
        keep = ~((V[F] - b.hc)[:, :, 2].min(1) > .066 * b.hs); F = F[keep]; V, F, N = compact(V, F, N)
    return V, F, N
def hash_(s): return sum((i + 7) * ord(ch) * 131 for i, ch in enumerate(s))
def compact(V, F, *more):
    u, inv = np.unique(F, return_inverse=True); return (V[u], inv.reshape(F.shape)) + tuple(m[u] for m in more)

BEARDS = ['moustache', 'goatee', 'short_beard', 'full_beard', 'long_beard']
def beard(b, style):
    c = b.hc; hs = b.hs; q_ = lambda P: (P - c) / hs; L = []
    if style in ('short_beard', 'full_beard', 'long_beard', 'goatee'):
        gr = {'goatee': .0055, 'short_beard': .0045, 'full_beard': .0100, 'long_beard': .0120}[style]
        def f(P):
            q = q_(P); d = b.head_sdf(P) / hs - gr * np.clip(1.2 - np.abs(q[:, 0]) / .07, .35, 1); x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
            up = -.080 + .62 * np.maximum(0, x - .026) + 1.2 * np.maximum(0, x - .055) if style != 'goatee' else -.082 - .0 * x
            d = smax(d, z - up, .003); d = smax(d, .000 - y, .004) if style == 'goatee' else smax(d, -.012 - y, .004)
            if style == 'goatee': d = smax(d, x - .022, .004)
            d = smax(d, -ell(q, (0, .092, -.0705), (.020, .02, .0085)), .003)
            if style in ('full_beard', 'long_beard'): d = smin(d, ell(q, (0, .062, -.122), (.036, .030, .026)), .02)
            return d * hs
        L.append(mesh(f, c + A([-.09, -.03, -.17]) * hs, c + A([.09, .13, .0]) * hs, .0045, 900))
        n = {'goatee': 5, 'short_beard': 0, 'full_beard': 13, 'long_beard': 15}[style]; ln = {'goatee': .030, 'full_beard': .036, 'long_beard': .105}.get(style, 0); r = np.random.default_rng(4)
        for i in range(n):
            u = i / (n - 1) * 2 - 1; w = {'goatee': .016, 'full_beard': .050, 'long_beard': .046}[style]; p = A([u * w, .078 - .045 * u * u * (style != 'goatee'), -.108 + .030 * u * u * (style != 'goatee')])
            L.append(blade([c + p * hs, c + (p + A([-u * .004, .010, -ln * .5])) * hs, c + (p + A([-u * w * .45, -.002, -ln * (1 - .35 * abs(u)) * r.uniform(.85, 1.1)])) * hs], .0125 * hs, .008 * hs, c + A([0, 0, -.10]) * hs, 5, 6))
    if style != 'goatee' or True:
        for sd in SIDES:
            for k in range(2): L.append(blade([c + A(p) * hs for p in ((sd * .001, .1010 - .001 * k, -.0535 - .002 * k), (sd * .013, .0985, -.0565 - .003 * k), (sd * .025, .0880, -.0650 - .004 * k), (sd * (.031 + .004 * k), .0780, -.0740 - .004 * k))], (.0052 - .001 * k) * hs, .0042 * hs, c + A([0, .04, -.05]) * hs, 5, 6, (.6, 1, .9, .5, .02)))
    return join(L)
