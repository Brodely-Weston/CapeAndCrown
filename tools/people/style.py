"""Cape & Crown: how people are drawn (Stage 1.91). Bodies long in the leg, narrow in the shoulder and slim in the limb; round heads with wide-set drawn eyes,
a small nose and mouth, a chin with a throat beneath it; hair in broad clumps; clothes cut closer. The look owes something to the cel-shaded games of the
day, the faces, hair and clothes are our own.

build_people.py makes the meshes; install() here gives it these bodies (Body2, on shapes.Body), features (eye, brow, mouth: on faces.py), hair and beards,
and adapts the wardrobe (wear.py) to them. A body is made of PARTS (shoulders, chest, belly, hips, arms, legs, neck), each a blend shape of the skin and of
every garment; the game mixes them (scripts/clothing.gd: body()).
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wear, shapes, faces
from shapes import *
from faces import band, part, ring_, NS

PARTS = ['shoulders', 'chest', 'belly', 'hips', 'arms', 'legs', 'neck']
class Body2(Body):
    """`parts`: how much of each part of the body there is, 0 the usual, 1 about as much as there ever is, below 0 less (PARTS).
    Each is a blend shape of the skin and of every garment, so that the game can mix them as it likes; `fat` is for the head alone."""
    def __init__(s, kind='man', fat=0., fit=.3, jaw=0., nose=0., long=0., **parts):
        s.sl = {k: parts.get(k, 0.) for k in PARTS}
        super().__init__(kind, fat, fit, jaw, nose, long)
        s.__dict__.update({'man': dict(H=1.709, head=.240, sh=1.432, shx=.140, chest=1.300, waist=1.128, hip=.950, hipx=.071, knee=.510, g=.95),
             'woman': dict(H=1.586, head=.234, sh=1.322, shx=.113, chest=1.206, waist=1.058, hip=.895, hipx=.068, knee=.480, g=.86),
             'child': dict(H=1.255, head=.226, sh=1.004, shx=.090, chest=.918, waist=.795, hip=.668, hipx=.052, knee=.362, g=.70)}[kind])
        q = s.sl; s.fp = max(fat, q['belly'], 0); m_ = .7 if kind == 'child' else 1; s.shx += m_ * (.015 * q['shoulders'] + .005 * q['arms']); s.hipx += m_ * (.007 * q['hips'] + .005 * q['legs'])
        g = s.g; s.chin = s.H - s.head; s.hc = A([0, {'man': -.009, 'woman': -.007, 'child': -.003}[kind], s.chin + s.head * .515])      # (Stage 2.44: over the shoulders; it had stood two centimetres before them)
        s.hs = s.head / .238
        a = np.radians(44); s.arm_dir = A([np.sin(a), 0, -np.cos(a)]); q = s.sh / 1.405; s.up, s.lo = .278 * q, .246 * q
        s.S = A([s.shx, -.010, s.sh - .080 * g]); s.E = s.S + s.arm_dir * s.up; s.W = s.E + unit(s.arm_dir + A([0, .10, 0])) * s.lo; s.L = np.linalg.norm(s.W - s.S)
        s.Hp = A([s.hipx, 0, s.hip]); s.Kn = A([s.hipx * .98, .012, s.knee]); s.An = A([s.hipx * .98, -.016, .075 * g + .008]); s.neck_r = {'man': .0445, 'woman': .0345, 'child': .0285}[kind] * (1 + .10 * (s.sl['neck'] + fat))
        s.eye = {'man': dict(x=.0350, z=-.0215, w=.0182, up=.0108, lo=.0080, tilt=.05, lash=.0030, wing=.0030, brow=.0030, gap=.0100, deep=.0040),
                 'woman': dict(x=.0372, z=-.0245, w=.0204, up=.0152, lo=.0116, tilt=.05, lash=.0038, wing=.0052, brow=.0020, gap=.0118, deep=.0044),
                 'child': dict(x=.0378, z=-.0285, w=.0208, up=.0156, lo=.0124, tilt=.03, lash=.0030, wing=.0028, brow=.0018, gap=.0122, deep=.0044)}[kind]
        s.T = s._torso(); s.Lb = s._limbs()
    def _torso(s):
        g = s.g; z = lambda a, b, t: a + (b - a) * t; S_, C, B, H = (s.sl[k] for k in PARTS[:4])
        hw, ww, cw, dep = {'man': (.117, .110, .126, .090), 'woman': (.123, .085, .098, .076), 'child': (.088, .076, .080, .062)}[s.kind]
        if s.kind == 'child': S_, C, B, H = (.72 * q for q in (S_, C, B, H))
        return [(s.hip - .10 * g, hw * .78 + .018 * H, dep * .96 + .014 * H, -.010), (s.hip + .01, hw + .025 * H, dep * 1.10 + .024 * H, -.014),
                (z(s.hip, s.waist, .5), hw * .52 + ww * .48 + .024 * B + .012 * H, dep + .042 * B + .008 * H, .012 * B - .002), (s.waist, ww + .044 * B, dep * .88 + .056 * B, .004 + .022 * B),
                (z(s.waist, s.chest, .55), (ww + cw) / 2 + .026 * B + .012 * C, dep * .96 + .030 * B + .012 * C, .003 + .012 * B), (s.chest, cw + .021 * C + .004 * S_, dep * 1.05 + .020 * C, -.002),
                (z(s.chest, s.sh, .66), cw * .86 + .014 * C + .006 * S_, dep * .88 + .012 * C, -.008), (s.sh - .024 * g, cw * .70 + .009 * S_, dep * .70 + .004 * S_, -.012), (s.sh + .012 * g, cw * .38 + .006 * S_, dep * .54 + .003 * S_, -.014),
                (s.sh + .05 * g, s.neck_r - .006, s.neck_r - .006, -.015)]
    def _limbs(s):
        """The arms as build_people's but slimmer; the legs with a thigh fuller at its middle than at the hip, so that hip and thigh are one line."""
        A_, L, H = s.sl['arms'], s.sl['legs'], s.sl['hips']; q = (1 + .24 * A_) * {'man': .80, 'woman': .72, 'child': .80}[s.kind]; r = {'man': (.0650, .0640, .0550, .0440, .0500, .0300), 'woman': (.0640, .0630, .0530, .0405, .0455, .0265), 'child': (.0480, .0470, .0405, .0325, .0355, .0225)}[s.kind]; k_ = 1 + .20 * L
        out = [(nm, sd, a, b, ra * q, rb * q) for nm, sd, a, b, ra, rb in super()._limbs() if nm == 'arm']; hip, th, lo, kn, ca, an_ = (x * k_ for x in r); hip += .008 * H * (.7 if s.kind == 'child' else 1); g = s.g; ft = (1 + .05 * L) * {'man': .90, 'woman': .94, 'child': .96}[s.kind]; s.r = (hip, kn, ca)
        zc = s.knee + (s.An[2] - s.knee) * .34; s.legr = [(s.An[2], an_), (zc, ca), (s.knee, kn), (s.hip + (s.knee - s.hip) * .62, lo), (s.hip + (s.knee - s.hip) * .28, th), (s.hip, hip)]
        s.legy = PchipInterpolator([s.An[2], zc, s.knee, s.hip + (s.knee - s.hip) * .45, s.hip], [s.An[1], -.010 * g, s.Kn[1], .008, 0.])
        for sd in SIDES: an = mir(s.An, sd); out.append(('leg', sd, an + A([0, -.012, -.035 * g]), an + A([sd * .012 * g, .112 * g, -.052 * g]), .034 * g * ft, .026 * g * ft))      # (the foot; the leg itself: leg())
        return out
    def leg(s, P, radii=None):
        """Both legs, each one unbroken curve from hip to ankle: `radii` [(height, radius), ...] from below up, the leg's own if not given. (Of separate cones
        blended together, as it was at first, every join stood out by five millimetres: a wavy leg.)"""
        r = A(radii or s.legr); z = np.clip(P[:, 2], r[0, 0], r[-1, 0]); R = PchipInterpolator(r[:, 0], r[:, 1])(z); zz = np.clip(z, s.An[2], s.hip)
        cx = s.An[0] + (s.Hp[0] - s.An[0]) * (zz - s.An[2]) / (s.hip - s.An[2]); return np.sqrt((np.abs(P[:, 0]) - cx) ** 2 + (P[:, 1] - s.legy(zz)) ** 2 + (P[:, 2] - z) ** 2) - R
    def head_sdf(s, P):
        q = (P - s.hc) / s.hs; man = s.kind == 'man'; q = q / A([1, 1, 1 + .055 * s.long]); w = 1 + .06 * s.fp - .03 * s.ft; j = (1.05 if s.kind == 'child' else 1.0) * (1 + .09 * s.jaw)
        d = ell(q, (0, -.012, .028), (.0830, .1040, .0905))                                                                            # the skull, round
        # the face from the chin up: (height, half as wide, where it begins at the back, where it ends in front). The jaw climbs from the
        # chin to the ear at some thirty degrees, so that beneath it there is a throat, and the brow runs on into the skull.
        cut = [(-.1125, .0250 if man else .0200, .0420, .0800), (-.1060, (.0375 if man else .0325) * j * w, .0290, .0856), (-.0960, (.0470 if man else .0420) * j * w, .0130, .0858), (-.0790, (.0605 if man else .0570) * j * w, -.0100, .0893),
               (-.0540, (.0708 if man else .0703) * (1 + .5 * (j - 1)) * w, -.0360, .0910), (-.0220, .0765 * w, -.0600, .0930), (.0100, .0795, -.0800, .0945), (.0380, .0785, -.0850, .0885), (.0550, .0750, -.0850, .0830), (.0720, .0620, -.0700, .0620), (.0850, .0400, -.0400, .0330)]
        face = [(h_, x_, (f_ - k_) / 2, (f_ + k_) / 2) for h_, x_, k_, f_ in cut]
        d = smin(d, loft(q, face, 2.20), .022)
        for sd in SIDES:
            E = s.eye; d = smax(d, -ell(q, (sd * (E['x'] + .001), .1230 if man else .1245, E['z'] + .004), (.030, .0305, .024)), .030)                                      # a shallow hollow for each eye
            ear = ell(q, (sd * .0815, -.016, -.022), (.0075, .0175, .0265)); ear = smax(ear, -ell(q, (sd * .0905, -.009, -.0190), (.0070, .0100, .0170)), .003); d = smin(d, ear, .006)
        n = (.94 if man else .72 if s.kind == 'woman' else .46) * (1 + .40 * s.nose); y = .0925 + .0135 * n                                                               # nose: a small wedge, pointed a little upward
        d = smin(d, rcone(q, (0, .0850, .006), (0, y - .0030, -.0370), .0035, .0030), .017 if man else .013); d = smin(d, ell(q, (0, y - .0040, -.0385), (.0046 * (1.15 if man else 1), .0056, .0040)), .0110); d = smin(d, rcone(q, (0, y - .0085, -.0445), (0, .0850, -.0640), .0030, .0040), .012)
        d = smin(d, ell(q, (0, .0350, -.0915), (.0250, .0260, .0225)), .024)                                                          # beneath the jaw,
        d = smin(d, ell(q, (0, .0785, -.0840), (.0190, .0125, .0150)), .020)                                                           # the mouth stands forward a little,
        return smin(d, ell(q, (0, .0742, -.1050), (.0185 if man else .0150, .0142, .0142)), .016) * s.hs                                               # and the chin
    def arm(s, P):
        x = np.abs(P[:, 0]); Q = np.stack([x, P[:, 1], P[:, 2]], 1); return (Q - s.S) @ s.arm_dir, x - (s.S[0] - .034 * s.g + np.maximum(0, s.S[2] - P[:, 2]) * .46)      # (Stage 2.43: the arms well out, 44 degrees, where they had hung at 17: a sleeve and the side of a coat are two pieces of cloth, and were one)
    def neck(s, P): return smin(loft(P, s.T), s.neck0(P), .022)
    def neck0(s, P): return rcone(P, (0, -.021, s.sh + .02), (0, s.hc[1] - .002, s.chin + .054), s.neck_r * 1.06, s.neck_r * .98)
    def headneck(s, P): return smin(s.head_sdf(P), np.maximum(s.neck(P) - .0007, s.sh + .028 * s.g - P[:, 2]), .034)
    def sdf(s, P, k=.035, arms=True):
        d = loft(P, s.T); g = s.g
        if s.kind == 'woman':
            for sd in SIDES: d = smin(d, ell(P, (sd * .050, .046 + .008 * s.sl['chest'], s.chest + .004), A([.050, .048, .050]) * (1 + .12 * s.sl['chest'])), .045)
        for sd in SIDES: d = smin(d, ell(P, (sd * .062 * g, -.036 * g, s.hip - .012), A([.070, .066, .086]) * g * (1 + .15 * s.sl['hips'])), .05)
        d = smin(d, s.neck0(P), .022); limb = {}
        for nm, sd, a, b, ra, rb in s.Lb: x = rcone(P, a, b, ra, rb); key = (nm, sd); limb[key] = smin(limb[key], x, .022) if key in limb else x
        shank = s.leg(P)
        for sd in SIDES: limb[('leg', sd)] = smin(np.where(P[:, 0] * sd >= 0, shank, 1.), limb[('leg', sd)], .012)
        web = 1 - .85 * step(.035, .085, s.S[2] - P[:, 2])                                                                    # (arm and side part at the armpit: no web below it)
        for (nm, sd), x in limb.items():
            if arms or nm != 'arm': d = smin(d, x, k * (web if nm == 'arm' else .9))
        return d

# ------------------------------------------------------------------ features
MOUTH = {'man': dict(w=.0165, z=-.0830, up=.0014, lo=.0020), 'woman': dict(w=.0125, z=-.0835, up=.0014, lo=.0021), 'child': dict(w=.0112, z=-.0850, up=.0013, lo=.0019)}
def surface(b, x, z):
    lo, hi = np.full(len(x), .030), np.full(len(x), .135); f = lambda y: b.head_sdf(b.hc + np.stack([x, y, z], 1) * b.hs)
    for _ in range(20): m = (lo + hi) / 2; i = f(m) < 0; lo = np.where(i, m, lo); hi = np.where(i, hi, m)
    return (lo + hi) / 2
OUTX, OUTU, OUTL = .0125, .0150, .0150
def eye(b, sd, e):
    E = b.eye; ln = 1 + .055 * b.long; tall = 1 + .12 * e.get('tall', 0); w = E['w'] * (1 + .06 * e.get('wide', 0)); hu, hl = E['up'] * tall, E['lo'] * tall; bl, hp = e.get('blink', 0), e.get('happy', 0); T = .10 * e.get('tilt', 0) + E['tilt']
    def edge(s, up):
        """The opening: a full arch above, highest a little inward, its outer end coming down steeply; flat below."""
        a = np.clip(np.abs(s + .10 * (1 - s * s)), 0, 1); hi = hu * np.maximum(0, 1 - a ** 2.5) ** .60; a = np.clip(np.abs(s - .12 * (1 - s * s)), 0, 1); lo = -hl * np.maximum(0, 1 - a ** 3.0) ** .72
        shut = lo * .96 + .0002; arc = hu * .34 * (1 - s * s); h2 = hi + (shut - hi) * bl; l2 = lo - .0002 * bl; h2 = h2 + (arc + .0003 - h2) * hp; l2 = l2 + (arc - .0003 - l2) * hp
        return np.where(up > 0, h2, l2) + T * s * E['up'] * (1 - .5 * bl)
    place = lambda x, z: (sd * (E['x'] + x), (E['z'] + z) * ln)
    def on(x, z, dy): x, z = place(x, z); return np.stack([x, surface(b, x, z) + dy, z], 1)
    s, up = ring_(); n = len(s); lens = np.sqrt(np.maximum(0, 1 - s * s)); z0, x0 = edge(s, up), s * w; xo = s * (E['w'] * 1.04 + OUTX); zo = np.where(up > 0, (E['up'] + OUTU) * lens, -(E['lo'] + OUTL) * lens) + E['tilt'] * s * E['up']
    K = [0, .08, .20, .35, .52, .70, .86, 1.]; rows = [on(x0 + (xo - x0) * k, z0 + (zo - z0) * k, .0002 * (k > .7)) for k in K]; P = [part(np.concatenate(rows), band(len(K), n, True), 0.)]
    # the edge of the lids, turned in, and the eye itself: a gently hollowed plate behind them
    d = E['deep']; r0 = rows[0]; back = lambda k: r0 * [1, 1, 1] + A([0, -d * k, 0]); P.append(part(np.concatenate([r0, back(.6), back(1.5)]), band(3, n, True), 6., shade=np.repeat([.85, .6, .4], n)))
    m, R = 28, 7; r = np.linspace(0, 1.12, R)[:, None]; ph = np.arange(m) * 2 * np.pi / m; X = (r * np.cos(ph) * E['w']).ravel(); Z = (r * np.sin(ph) * (E['up'] + E['lo']) / 2 + (E['up'] - E['lo']) / 2 + E['tilt'] * r * np.cos(ph) * E['up']).ravel(); B = on(X, Z, 0); B[:, 1] -= d
    P.append(part(B, band(R, m, True), 1. if sd > 0 else 2., uv=np.stack([X * 10 + .5, Z * 10 + .5], 1)))
    # upper lashes: one bold drawn stroke, thin at the nose, thick over the outer half and running out in a point
    L = 1 + .40 * e.get('lash', 0); t = np.linspace(-1, 1, NS); one = np.ones(NS); dn = np.clip(bl + .4 * hp, 0, 1); zt = edge(t, one); tk = E['lash'] * L * (.28 + .72 * step(-1, .30, t)) * (1 - .35 * step(.7, 1, t)); wg = E['wing'] * L * step(.62, 1, t)
    lo_ = on(t * w * 1.0 + wg * .55, zt - .0004 + wg * .10 * (1 - 1.6 * dn), .0004); mid = on(t * w * 1.01 + wg * .80, zt + tk * .5 + wg * .20 * (1 - 1.8 * dn), .0016); hi = on(t * w * 1.02 + wg, zt + tk + wg * .34 * (1 - 1.8 * dn) - tk * step(.8, 1, t) * .75, .0005)
    under = on(t * w * .99, zt + .0002, -d * .55); P.append(part(np.concatenate([hi, mid, lo_, under]), band(4, NS, False), 3.))
    # a line for the fold above, and one under the outer half of the eye
    def stroke(tt, z, wd, zone, dy=.0005): f = np.sin(np.linspace(0, np.pi, len(tt))) ** .7 * wd; return part(np.concatenate([on(tt * w, z + f, dy), on(tt * w, z - f, dy)]), band(2, len(tt), False), zone)
    t2 = np.linspace(-.62, .90, 13); P.append(stroke(t2, edge(t2, np.ones(13)) + E['lash'] + .0030 - .0012 * bl, .00042, 4.)); t3 = np.linspace(.10, .97, 11); P.append(stroke(t3, edge(t3, -np.ones(11)) - .0002, .00055 if b.kind == 'woman' else .00045, 4.)); return P
def brow(b, sd, e):
    E = b.eye; ln = 1 + .055 * b.long; hw = E['brow'] * (1 + .30 * e.get('thick', 0)); t = np.linspace(-1, 1, 13); man = b.kind == 'man'
    x = E['x'] + .0005 + t * .0195; z = E['z'] + E['up'] + E['gap'] + (.0030 if not man else .0020) * (1 - (t - .25) ** 2) + (.0016 if man else -.0008) * t + .0050 * e.get('brow_up', 0) + .0042 * e.get('brow_in', 0) * (t - .1)
    f = hw * np.interp(t, [-1, -.8, -.2, .5, 1], [.45, .85, 1., .62, .04]); r = [np.stack([sd * x, surface(b, sd * x, (z + f * k) * ln) + dy, (z + f * k) * ln], 1) for k, dy in ((1, .0003), (0, .0013), (-1, .0003))]; return [part(np.concatenate(r), band(3, 13, False), 5.)]
def mouth(b, e):
    keep = faces.MOUTH, faces.surface; faces.MOUTH, faces.surface = MOUTH, surface
    try: P = faces.mouth(b, e)
    finally: faces.MOUTH, faces.surface = keep
    M = MOUTH[b.kind]; op, sm = e.get('open', 0), e.get('smile', 0); s = np.linspace(-1, 1, 17); q = 1 - s * s; z = .0011 * s * s - .0005 * np.exp(-(s / .2) ** 2) + op * .0016 * np.maximum(q, 0) ** .7 + sm * (.0050 * s * s - .0012); x = s * M['w'] * (1.02 - .10 * op + .11 * sm)
    f = .00050 * (.45 + .55 * s ** 2) * np.where(np.abs(s) > .99, .1, 1); ln = 1 + .055 * b.long; r = [np.stack([x, surface(b, x, (M['z'] + z + k * f) * ln) + .0014 * np.maximum(q, 0) ** .3 + .0006, (M['z'] + z + k * f) * ln], 1) for k in (1, -1)]
    return P + [part(np.concatenate(r), band(2, 17, False), 4.)]
def features(b, **e):
    out = []
    for sd in SIDES: out += eye(b, sd, e) + brow(b, sd, e)
    out += mouth(b, e)
    for p in out: p['V'] = b.hc + p['V'] * b.hs
    return out
from shapes import project
def finer(b, V, F, N, times=4):
    """The head's faces cut small about the mouth, before the opening is cut out of it: what is left standing at its edge is then hidden behind the lips (it stood in the open mouth as fangs)."""
    M = MOUTH[b.kind]; ln = 1 + .055 * b.long
    for _ in range(times):
        E = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); E, back = np.unique(E, axis=0, return_inverse=True); back = back.reshape(3, -1).T; mid = (V[E[:, 0]] + V[E[:, 1]]) / 2; q = (mid - b.hc) / b.hs; h = q[:, 2] / ln - M['z']
        r = np.sqrt((q[:, 0] / (M['w'] + .0095)) ** 2 + (h / np.where(h > 0, .0125, M['lo'] + .0135)) ** 2); cut = (r < 1.05) & (q[:, 1] > .03) & (np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1) > .0011 * b.hs)
        if not cut.any(): break
        new = np.full(len(E), -1); new[cut] = len(V) + np.arange(cut.sum()); n = N[E[cut, 0]] + N[E[cut, 1]]; V = np.concatenate([V, project(b.headneck, mid[cut], 4, .003)]); N = np.concatenate([N, n / np.linalg.norm(n, axis=1, keepdims=True)]); out = []
        for f, e in zip(F, new[back]):
            k = [i for i in range(3) if e[i] >= 0]
            if not k: out.append(f)
            elif len(k) == 3: out += [(f[0], e[0], e[2]), (e[0], f[1], e[1]), (e[2], e[1], f[2]), (e[0], e[1], e[2])]
            elif len(k) == 1: i = k[0]; j, l = (i + 1) % 3, (i + 2) % 3; out += [(f[i], e[i], f[l]), (e[i], f[j], f[l])]
            else: i = ({0, 1, 2} - set(k)).pop(); j, l = (i + 1) % 3, (i + 2) % 3; out += [(e[j], f[l], e[l]), (f[i], f[j], e[j]), (f[i], e[j], e[l])]
        F = A(out)
    return V, F, N
def inside(b, V, k=.96):
    q = (V - b.hc) / b.hs; ln = 1 + .055 * b.long; z = q[:, 2] / ln; E, M = b.eye, MOUTH[b.kind]; x = np.abs(q[:, 0]) - E['x']; h = z - E['z'] - E['tilt'] * x / E['w'] * E['up']; i = (x / (E['w'] * 1.04 + OUTX)) ** 2 + (h / np.where(h > 0, E['up'] + OUTU, E['lo'] + OUTL)) ** 2 < k * k
    h = z - M['z']; return (i | ((q[:, 0] / (M['w'] + .0095)) ** 2 + (h / np.where(h > 0, .0125, M['lo'] + .0135)) ** 2 < .86 ** 2)) & (q[:, 1] > .03)
def hollow(b, V, N):
    """1 in the light, 0 in the shadow that the jaw throws on the neck: drawn, with a clean edge (the shader cuts it at a half)."""
    q = (V - b.hc) / b.hs; h = b.head_sdf(V); jaw = np.minimum(-.1155 + .62 * np.maximum(.066 - q[:, 1], 0), -.060); return np.clip(.5 + 20 * np.maximum(q[:, 2] - jaw, h - .021), .02, 1)      # (a slope, not a step: its edge is then a clean line)
def soften(b, V, N):
    """The face is lit as one smooth egg: no shadow of its own but the clean one across cheek and jaw; the shader draws the rest."""
    q = (V - b.hc) / b.hs; O = unit_rows((q - [0, -.012, .000]) / A([.082, .100, .130]) ** 2); o = b.neck0(V) < b.head_sdf(V) - .004; N = N.copy(); N[o] = grad(b.neck0, V[o]); N[o, 2] = 0; N = unit_rows(N); u = step(-.045, .015, q[:, 1]) * step(-.124, -.112, q[:, 2]) * .92; return unit_rows(N * (1 - u)[:, None] + O * u[:, None])

# ------------------------------------------------------------------ hair, in broad clumps
def leaf(pts, w, t, c, ring=10, n=15, keep=None, bend=4.2, prof=(.70, 1, .86, .42, 0)):
    """shapes.blade with its width drawn as one smooth curve, running out in a true point."""
    pts = A(pts, float); U = 1 - (1 - np.linspace(0, 1, n)) ** 1.35; C = CubicSpline(np.linspace(0, 1, len(pts)), pts)(U); W = np.maximum(PchipInterpolator([0, .25, .6, .85, 1], prof)(U), .0005); C = C if keep is None else keep(C, U, W * t); T = unit_rows(np.gradient(C, axis=0)); a = np.arange(ring) * 2 * np.pi / ring; V = []
    for i, p in enumerate(C): o = p - A(c, float); o = unit(o - T[i] * (o @ T[i])); s = np.cross(T[i], o); x = np.cos(a) * w * W[i]; V.append(p + s * x[:, None] + o * (np.sin(a) * np.where(np.sin(a) > 0, 1, .4) * t * W[i] ** .8 - bend * x * x)[:, None])      # (bent to the round of the head)
    V = np.concatenate(V); F = band(n, ring, True); N = normals(V, F)
    if (np.sum(N * (V - np.repeat(C, ring, 0)), 1) > 0).mean() < .5: F = F[:, ::-1]; N = -N
    return V, F, N
STYLES = {'man': ['crop', 'short', 'swept', 'page', 'shoulder', 'tied', 'topknot', 'curls', 'locs', 'shaved_tail'], 'woman': ['long', 'bun', 'tied', 'braids', 'crown', 'curls', 'locs', 'high_bun', 'side'], 'child': ['boy', 'short', 'braids', 'long', 'curls', 'page']}
def hair(b, style, hat=False):
    """`hat`: as it lies under a hat, pressed flat above the brim. Head coordinates: x to his right, y forward, z up, in heads; on(lon, lat, out) lies on the skull,
    longitude 90 in front, latitude up, `out` beyond it. A lock is a broad leaf along a path of such points, or of (x, y, z, 0)."""
    r = np.random.default_rng(sum(map(ord, style)) + 11); U = r.uniform; L = []; C0 = A([0, -.012, .028]); c = b.hc + C0 * b.hs; man, ch = b.kind == 'man', b.kind == 'child'
    def on(lon, lat, out): lo, la = np.radians(lon), np.radians(lat); n = A([np.cos(la) * np.cos(lo), np.cos(la) * np.sin(lo), np.sin(la)]); return C0 + n * A([.083, .104, .0905]) + n * out
    def keep(C, U, th):
        """Hold a lock off the face, so that its point is seen and does not sink into the brow."""
        for _ in range(3): d = b.head_sdf(C); C = C + (grad(b.head_sdf, C) * np.maximum(0, .0030 * b.hs + th * .45 - d)[:, None] * step(.15, .4, U)[:, None])
        return C
    def lock(path, w, t=.012, n=15, prof=(.70, 1, .86, .42, 0), ring=10): L.append(leaf([b.hc + (on(*p) if len(p) == 3 else A(p[:3])) * b.hs for p in path], w * b.hs, t * b.hs, c, ring, n, keep, prof=prof, bend=4.2 if w > .012 else 0))
    P4 = lambda p: tuple(p) + (0,)
    combed = style in ('bun', 'high_bun', 'topknot', 'tied', 'shaved_tail', 'braids', 'crown'); tight = style in ('curls', 'locs', 'crop')
    vol = .009 if combed else .004 if tight else .010 if man or style in ('boy', 'short') else .015
    def cap(P):
        q = (P - b.hc) / b.hs; d = ell(q, (0, -.014, .032), A([.0850, .1060, .0925]) + vol * .92); x, y, z = q.T; low = .056 - 1.8 * np.maximum(0, np.abs(x) - .052) - (1.25 if man else 1.1) * np.maximum(0, .030 - y)
        if style == 'shaved_tail': low = np.maximum(low, .010 + .55 * (y + .115) + .10 * step(.060, .030, np.abs(x)) * step(-.10, -.02, y))
        return smax(d, np.maximum(low, -.060) - z, .010) * b.hs
    L.append(mesh(cap, b.hc - .16 * b.hs, b.hc + .17 * b.hs, .0060, 1300))
    # ---------------------------------------------------------- pieces
    def arc(p, q, t, out):
        """A point of the way over the head from p to q (lon, lat)."""
        v = [A([np.cos(np.radians(la)) * np.cos(np.radians(lo)), np.cos(np.radians(la)) * np.sin(np.radians(lo)), np.sin(np.radians(la))]) for lo, la in (p, q)]; n = unit(v[0] * (1 - t) + v[1] * t); return P4(C0 + n * A([.083, .104, .0905]) + n * out)
    def way(K): n = (A(K) - C0) / A([.083, .104, .0905]); n = unit(n); return np.degrees(np.arctan2(n[1], n[0])) % 360, np.degrees(np.arcsin(n[2]))
    def comb(K, n=13, spread=100, w=.0235, up=.010, sides=None):
        """Combed straight back from the hairline to K, where it is gathered."""
        k = way(K)
        for i in range(n):
            u = i / (n - 1) * 2 - 1
            if sides is not None and abs(u) < sides: continue
            p = (90 - u * spread, 21 - 40 * u * u); h = U(-.001, .003); 
            if k[1] > 0: ps = [arc(p, k, .22, vol + up * .5 + h), arc(p, k, .52, vol + up * .7 + h), arc(p, k, .82, vol + up * .7 + h)]
            else:                                              # low at the nape: over the crown or round by the ear, not across the face
                m_ = unit(A([-np.sin(np.radians(p[0] - 90)) * .62, -.42, .10 + .82 * (1 - u * u)])); o_ = (np.degrees(np.arctan2(m_[1], m_[0])) % 360, np.degrees(np.arcsin(m_[2]))); ps = [arc(p, o_, .35, vol + up * .5 + h), arc(p, o_, .75, vol + up * .7 + h), arc(o_, k, .20, vol + up * .7 + h), arc(o_, k, .65, vol + up * .6)]
            lock([on_(p, .002)] + ps + [P4(A(K) + A([u * .010, 0, 0]))], w * 1.1, .0105, 17, (.62, 1, 1, .72, .30))
        if k[1] > 5:                                           # and up from the nape
            for i in range(7): u = i / 6 * 2 - 1; p = (270 + u * 66, -44 + 10 * abs(u)); lock([on_(p, .001), arc(p, k, .3, vol + up * .8), arc(p, k, .65, vol + up), P4(A(K) + A([u * .010, 0, 0]))], w, .0100, 13, (.60, 1, 1, .72, .30))
    on_ = lambda p, out: (p[0], p[1], out)
    def part_to(K, sd, n=12):
        """From a parting along the middle of the head down to one side."""
        k = way(K)
        for i in range(n):
            t = i / (n - 1); p = (90, 22 + 62 * t) if t < .55 else (270, 90 - (t - .55) / .45 * 78); p = (p[0] - sd * (4 if p[0] == 90 else -4), p[1]); q0 = (90 - sd * 52, 6) if t < .3 else None; h = U(-.001, .003)
            mids = [arc(p, k, .20, vol + .006 + h)] + ([(q0[0], q0[1] + 26 * t / .3, vol + .008)] if q0 else []) + [arc(p, k, .55 if not q0 else .62, vol + .008 + h), arc(p, k, .84, vol + .006)]; lock([on_(p, .001)] + mids + [P4(A(K) + A([0, .006 * (1 - 2 * t), 0]))], .0250, .0110, 15, (.55, 1, 1, .75, .32))
    def plait(path, m, w, tail=True, taper=.34):
        path = CubicSpline(np.linspace(0, 1, len(path)), A(path))
        for i in range(m):
            t = i / m; p0, p1, p2 = path(t), path(min(1, t + 1.15 / m)), path(min(1, t + 2.2 / m)); T = unit(p2 - p0 + 1e-6); o = unit(np.cross(T, A([0, 1., 0]) if abs(T[1]) < .75 else A([1., 0, 0]))); s = 1 if i % 2 else -1; w_ = w * (1 - taper * t); o2 = np.cross(T, o)
            lock([P4(p0 + o * s * w_ * .95), P4(p1 + o * s * w_ * .62 + o2 * w_ * .35), P4(p2 - o * s * w_ * .30)], w_ * .98, w_ * .80, 7, (.35, .95, 1, .8, .25), 8)
        if tail:
            e = path(1.); band_(e, w * .66)
            for k in (-1, 0, 1): lock([P4(e + A([0, 0, .006])), P4(e + A([k * .012, .004, -.026])), P4(e + A([k * .008 + .004, .006, -.066 + .012 * abs(k)]))], .0130, .0105, 7, ring=8)
    def band_(e, r_, tilt=(1, 1, 0)): L.append(tube([b.hc + (A(e) + A([np.cos(a) * r_, np.sin(a) * r_ * tilt[1], np.sin(a) * r_ * tilt[2]])) * b.hs for a in np.linspace(0, 2 * np.pi, 11)[:-1]], .0040 * b.hs, 5, True))
    def knot(k, R, turns=6):
        k, R = A(k), A(R); L.append(mesh(lambda P: ell((P - b.hc) / b.hs, k, R) * b.hs, b.hc + (k - .06) * b.hs, b.hc + (k + .06) * b.hs, .0060, 260)); ax = unit(k - C0); u_ = unit(np.cross(ax, [0, .2, 1.])) if abs(ax[2]) < .9 else A([1., 0, 0]); v_ = np.cross(ax, u_)
        for i in range(turns): lock([P4(k + ax * (R.max() * .85 * np.sin(t * 1.5 - .4)) + (u_ * np.cos(i * 6.283 / turns + t) + v_ * np.sin(i * 6.283 / turns + t)) * R.min() * (1.06 - .42 * t / 2.2)) for t in (0, .7, 1.4, 2.1)], R.min() * .40, .0070, 9, (.5, 1, 1, .8, .2), 8)
    def tail(pts, n, w, spread=.020, var=.014):
        for i in range(n): a = i / n * 6.283; o = A([np.cos(a), np.sin(a) * .7, 0]); g = [A(p) + o * spread * s for p, s in zip(pts, (.15, .8, 1.1, .9, .5))]; g[-1] = g[-1] + A([0, 0, U(-var, var)]); lock([P4(p) for p in g], w, w * .62, 15, (.55, 1, .95, .60, 0))
    def fringe(spec, up=.015): [lock([(a, 80, vol - .008), ((a * 1.3 + l1 * .7) / 2, 54, vol + up * .8), (l1, 26, vol + up), ((l1 + l2) / 2, 3, vol + up * .73), (l2, e, vol - .003)], w, .0125) for a, l1, l2, e, w in spec]
    def wisps(sp): [lock([(90 - sd * a0, 36, vol - .006), (90 - sd * a1, 14, vol + .018), (90 - sd * a2, -12, vol + .016), (sd * x, y, z, 0)], w, .0060, 13) for sd in SIDES for a0, a1, a2, x, y, z, w in sp]
    def beside(low, sh=1.):
        """The locks that hang by the cheeks."""
        for sd, m in ((1, 0), (-1, 1)):
            f = lambda d: 90 - sd * d
            lock([(f(20), 80, vol - .008), (f(50), 44, vol + .017), (f(61), 8, vol + .015), (sd * .0850, .036, -.052, 0), (sd * .0770, .048, -.052 + low * .55, 0), (sd * .0640, .062, -.052 + low + .022 * m, 0)], .0195, .0120, 17)
            lock([(f(26), 80, vol - .008), (f(68), 40, vol + .015), (f(80), 2, vol + .014), (sd * .0940, .012, -.062, 0), (sd * .0900, .024, -.062 + low * .60, 0), (sd * .1010, .034, -.062 + low * 1.22 + .026 * m, 0)], .0190, .0115, 17)
            lock([(f(60), 40, vol + .020), (f(72), 6, vol + .021), (sd * .0900, .032, -.050, 0), (sd * .0905, .042, -.090, 0), (sd * .0800, .056, -.122, 0)], .0075, .0060)
    def hanging(z, rows=2, flare_=1.0, flip=.0, arcs=116):
        """Loose hair all round the back, down to z."""
        for row in range(rows):
            nn = 11 - row
            for i in range(nn):
                u = (i + .5 * (row % 2)) / (nn - 1) * 2 - 1
                if abs(u) > 1: continue
                lon = 270 + u * arcs; h = U(-.003, .004) - .006 * row; a = np.radians(lon); x, y = .083 * np.cos(a), .104 * np.sin(a) - .012; e = z * (1 - .10 * abs(u)) + U(-.014, .014) + .03 * row; fw = flare_ + flip; y2 = y * .92 if y < 0 else min(y, .034)
                lock([(lon, 84, vol - .006), (lon, 46, vol + .016 + h), (lon, 4, vol + .014 + h), (x * 1.17, y * 1.14, -.045, 0), (x * 1.15 * flare_, y2 * 1.10, -.045 + (e + .045) * .55, 0), (x * 1.06 * fw + U(-.006, .006), y2 * 1.02 * fw, e, 0)], .0275, .0130, 19, (.60, 1, 1, .72, .02))
    def layered(spec, spread=92, flick=.007, turn_=9):
        """Short hair at the back, in layers: (top, lift, how many, how low, how wide)."""
        for row, (top, lift, nn, low, wd) in enumerate(spec):
            for i in range(nn): u = (i + .5 * (row % 2)) / (nn - .5) * 2 - 1; lon = 270 + u * spread; k = U(-10, 14); lock([(lon - 8, top + 4, vol - .006), (lon + k * .3, top - 24, vol + lift + .006), (lon + k * .7, (top - 24 + low) / 2, vol + lift + .001), (lon + k + turn_, low + U(-7, 7), vol + flick + U(0, .010))], wd * U(.9, 1.1), .0115)
    def ears(low=0):
        for sd in SIDES:
            f = lambda d: 90 - sd * d
            lock([(f(52), 48, vol + .008), (f(66), 26, vol + .014), (f(71), 0, vol + .009), (f(70), -30 + low, .009)], .0160, .0095); lock([(f(62), 52, vol + .010), (f(82), 28, vol + .017), (f(88), 0, vol + .012), (f(80), -24 + low, vol + .011)], .0190, .0105); lock([(f(78), 54, vol + .010), (f(100), 26, vol + .018), (f(106), -6, vol + .012), (f(98), -34 + low, vol + .012)], .0200, .0105)
    BACK = ((74, .020, 7, 2, .0250), (56, .012, 8, -24, .0240), (34, .006, 8, -46, .0220), (10, .000, 7, -66, .0190))
    def thrown(tall):
        for a0, l0, l1, l2, e, up, w in ((62, 46, 88, 124, -4, .030, .0230), (60, 38, 74, 104, -20, .026, .0215), (66, 54, 104, 140, -14, .034, .0230), (58, 34, 62, 84, 2, .021, .0185), (70, 60, 122, 151, 0, .034, .0225)): lock([(a0, l0 + 26, vol - .006), ((a0 + l1) / 2, l0 + 12, vol + up * tall), (l1, 32, vol + up * .92 * tall), ((l1 + l2) / 2, 12, vol + up * .55), (l2, e + 14 * (1 - tall) / .3, vol + .002)], w, .0130)
        for a0, l2, e, w in ((58, 40, 2, .0170), (50, 26, 8, .0170)): lock([(a0 + 6, 70, vol - .006), (a0, 46, vol + .020 * tall), ((a0 + l2) / 2, 22, vol + .016), (l2, e, vol + .008)], w, .0110)
    def tufts(k=1.):
        for a, d, la, up in ((72, 60, 50, .040), (100, 74, 42, .036), (130, 70, 30, .034), (40, -66, 40, .034), (14, -58, 26, .030), (160, 60, 28, .030)): lock([(a, 60, vol - .004), (a + d * .35, 80, vol + .021 * k), (a + d + 90 * np.sign(d), la + 26, vol + .021 * k), (a + d * 1.2 + 100 * np.sign(d), la, vol + up * .62 * k)], .0225, .0125)
    PARTED = ((99, 132, 149, -42, .0255), (95, 119, 131, -24, .0245), (90, 106, 111, -38, .0225), (85, 93, 97, -12, .0170), (72, 47, 33, -40, .0265), (74, 58, 49, -20, .0225))
    CURTAIN = ((93, 122, 146, -44, .0250), (92, 112, 134, -30, .0205), (87, 58, 34, -44, .0250), (88, 68, 46, -30, .0205))
    # ---------------------------------------------------------- the styles
    if style == 'swept':                                      # thrown to one side by the wind, short about the ears, a stub of a tail at the nape
        thrown(1.); lock([(66, 58, vol + .020), (78, 44, vol + .032), (90, 18, vol + .026), (92, -8, vol + .010)], .0070, .0055); tufts(); ears(); layered(BACK)
        for i in range(4): u = i / 3 * 2 - 1; lock([(270 + u * 26, -34, vol), (270 + u * 26, -56, .012), (u * .012, -.076, -.098, 0), (u * .022 + .004, -.092 - .010 * abs(u), -.140 - .014 * (i % 2), 0)], .0150, .0100)
        band_((0, -.074, -.094), .0150)
    elif style == 'short': thrown(.72); tufts(.7); ears(8); layered(((74, .014, 7, 6, .0245), (54, .008, 8, -18, .0230), (32, .003, 8, -40, .0210)), flick=.003)
    elif style == 'boy':                                      # a mop, falling into his eyes
        fringe(((98, 128, 142, -22, .0220), (95, 112, 122, -30, .0215), (91, 97, 102, -20, .0200), (86, 80, 78, -32, .0205), (80, 63, 56, -22, .0215), (76, 50, 38, -26, .0210)), .017); tufts(1.15); ears(-4); layered(((74, .020, 7, 0, .0260), (54, .012, 8, -26, .0245), (32, .005, 8, -50, .0225)), flick=.012, turn_=14)
    elif style == 'crop':
        for row, (lat, n, e) in enumerate(((46, 9, 14), (62, 7, 32))):
            for i in range(n): u = i / (n - 1) * 2 - 1; lock([(90 - u * 60 + 10, lat + 20, .000), (90 - u * 60 + 4, lat, vol + .010), (90 - u * 62 - 4, e - 18 * u * u + U(-4, 4), vol + .004)], .0170, .0085, 9, ring=8)
        for row, (top, n, low) in enumerate(((78, 9, 34), (52, 11, 6), (24, 11, -20), (0, 9, -44))):
            for i in range(n): u = (i + .5 * (row % 2)) / (n - .5) * 2 - 1; lon = 270 + u * 112; k = U(-6, 10); lock([(lon - 4, top + 6, -.002), (lon + k * .4, (top + low) / 2 + 6, vol + .010), (lon + k + 5, low + U(-5, 5) + 16 * max(0, abs(u) - .75) * 4 * (row == 3), vol + .005)], .0195, .0085, 9, ring=8)
    elif style == 'page':                                     # cut round, level with the jaw
        fringe(((101, 131, 141, -16, .0225), (98, 118, 125, -13, .0215), (94, 105, 109, -15, .0205), (90, 91, 92, -12, .0205), (86, 77, 75, -15, .0205), (82, 64, 58, -13, .0215), (79, 51, 41, -17, .0225)), .015); beside(-.050 if not ch else -.044); hanging(-.112, 2, 1.0, .02)
    elif style == 'shoulder': fringe(CURTAIN if man else PARTED, .016); beside(-.100); hanging(-.180, 2, 1.02, .10)
    elif style == 'long': fringe(PARTED if not ch else PARTED[:3] + ((86, 90, 90, -24, .0190),) + PARTED[4:]); lock([(84, 74, vol + .004), (80, 50, vol + .018), (75, 22, vol + .018), (75, -4, vol + .013), (82, -25, vol + .006)], .0085, .0060); beside(-.120 if not ch else -.090); hanging(-.345 if not ch else -.250, 2, .98, .02)
    elif style == 'side':                                     # parted, a broad fringe, locks to the jaw, the rest over one shoulder in a loose plait
        fringe(PARTED); lock([(84, 74, vol + .004), (80, 50, vol + .018), (75, 22, vol + .018), (75, -4, vol + .013), (82, -25, vol + .006)], .0085, .0060); lock([(72, 74, vol + .012), (58, 48, vol + .024), (52, 16, vol + .022), (56, -12, vol + .012)], .0080, .0060); beside(-.090)
        for row, (top, lift, nn, wd) in enumerate(((80, .012, 9, .0290), (62, .006, 8, .0290))):
            for i in range(nn): u = (i + .5 * row) / (nn - .5) * 2 - 1; lon = 270 + u * 116; h = U(-.004, .007); lock([(lon + u * 6, top + 6 * (row == 0), vol - .006), (lon, top - 34, vol + lift + .006 + h), (lon - u * 14, -4 - row * 6, vol + lift + .004 + h), (270 + u * 46 + 14, -38 - row * 4, vol + .006), (.022 + u * .012, -.082, -.100, 0)], wd, .0135, 19, (.6, 1, 1, .8, .35))
        plait([(.018, -.084, -.094), (.056, -.072, -.128), (.092, -.022, -.160), (.092, .052, -.206), (.084, .108, -.286), (.076, .122, -.376)], 13, .0215)
    elif style == 'tied' and man: K = (0, -.094, -.050); comb(K); band_((0, -.100, -.056), .0170, (1, .5, .9)); tail([(0, -.098, -.052), (0, -.122, -.080), (0, -.124, -.125), (0, -.112, -.170), (.006, -.100, -.205)], 6, .0150, .013); lock([(74, 30, vol + .004), (66, 26, vol + .022), (58, 4, vol + .018), (62, -18, vol + .008)], .0075, .0055); lock([(98, 28, vol + .004), (112, 24, vol + .022), (124, 4, vol + .018), (120, -12, vol + .008)], .0065, .0050)
    elif style == 'tied': K = (0, -.112, .030); comb(K); band_((0, -.122, .032), .0190, (1, .3, 1)); tail([(0, -.114, .030), (0, -.160, .034), (0, -.176, -.045), (0, -.158, -.140), (.010, -.132, -.235)], 8, .0190, .020); wisps(((16, 34, 46, .067, .062, -.085, .0125), (22, 44, 58, .080, .040, -.120, .0110))); fringe(((97, 118, 133, -26, .0170), (86, 66, 50, -26, .0170)), .018)
    elif style == 'topknot': K = (0, -.040, .120); comb(K); band_((0, -.041, .124), .0165); knot((0, -.043, .146), (.0235, .0235, .0260), 5)
    elif style == 'shaved_tail': K = (0, -.084, .066); comb(K, sides=.62, up=.008); band_((0, -.082, .074), .0125); tail([(0, -.086, .070), (0, -.094, .108), (0, -.052, .136), (0, -.012, .132), (0, .018, .127)], 5, .0105, .008, .004)
    elif style == 'bun':
        for sd in SIDES: part_to((sd * .012, -.108, -.018), sd)
        knot((0, -.128, -.014), (.040, .033, .037), 6); wisps(((14, 36, 48, .069, .058, -.078, .0130), (20, 46, 60, .081, .040, -.108, .0100)))
    elif style == 'high_bun': comb((0, -.052, .118)); knot((0, -.058, .146), (.038, .036, .032), 6); wisps(((22, 42, 54, .072, .054, -.088, .0095),))
    elif style == 'braids':
        for sd in SIDES: part_to((sd * .074, -.052, -.058), sd); plait([(sd * x, y, z) for x, y, z in ((.074, -.054, -.060), (.090, -.030, -.108), (.094, .026, -.160), (.086, .082, -.235), (.080, .098, -.330 if not ch else -.270))], 12 if not ch else 10, .0185 if not ch else .0165)
        wisps(((16, 36, 48, .069, .058, -.072, .0105),))
    elif style == 'crown':
        for sd in SIDES: part_to((sd * .070, -.060, -.030), sd)
        t = np.linspace(0, 2 * np.pi, 25); ring = [(.101 * np.sin(a), .1215 * np.cos(a) - .012, .066 - .020 * np.cos(a) * -1 - .026 * (1 - np.cos(a)) / 2) for a in t]; plait(ring, 26, .0195, False, 0)
    elif style == 'curls':
        big = {'man': .010, 'woman': .022, 'child': .014}[b.kind]; n = 120
        for i in range(n):
            z = 1 - 1.62 * (i + .5) / n; a = i * 2.39996; q = A([np.sqrt(1 - z * z) * np.cos(a), np.sqrt(1 - z * z) * np.sin(a), z]); p = C0 + q * A([.083, .104, .0905]); x, y, z_ = p; low = .052 - 1.8 * max(0, abs(x) - .052) - 1.2 * max(0, .030 - y)
            if z_ < max(low, -.066): continue
            r_ = U(.0165, .0225) * (1 + big * 9); L.append(orb(b.hc + (p + q * (big + U(-.003, .004))) * b.hs, r_ * b.hs))
    elif style == 'locs':
        z1 = {'man': -.110, 'woman': -.215, 'child': -.10}[b.kind]
        for row in range(3):
            for i in range(19):
                u = (i + .5 * (row % 2)) / 18 * 2 - 1
                if abs(u) > 1: continue
                lon = 270 + u * 128; a = np.radians(lon); x, y = .083 * 1.16 * np.cos(a), .104 * 1.12 * np.sin(a) - .012; e = z1 * U(.80, 1.08); lock([(lon, 82 - row * 20, .000), (lon, 46 - row * 14, .014), (x, y, -.010, 0), (x * 1.03, min(y, .040), -.02 + e * .5, 0), (x * 1.0, min(y, .036), -.02 + e, 0)], .0085, .0085, 11, (.8, 1, 1, .95, .6), 6)
        for u in (-1, -.72, -.45, .45, .72, 1): lock([(90 - u * 30, 74, .0), (90 - u * 40, 44, .016), (90 - u * 52, 22, .016), (90 - u * 62, -30 - 6 * abs(u), .010)], .0085, .0085, 9, (.8, 1, 1, .95, .6), 6)
    V, F, N = join(L); q = (V - b.hc) / b.hs; O = unit_rows((q - C0) / A([.083, .104, .0905]) ** 2); u = .42 * step(-.10, -.03, q[:, 2]); N = unit_rows(N * (1 - u)[:, None] + O * u[:, None])
    if hat:
        f = lambda P: ell(P - b.hc, A([0, -.013, .030]) * b.hs, A([.0865, .1070, .0945]) * b.hs); m = (q[:, 2] > .046 - .12 * np.maximum(0, -q[:, 1])) & (f(V) > 0); V = V.copy(); V[m] = project(f, V[m], 5); F = F[~((V[F] - b.hc)[:, :, 2].min(1) > .066 * b.hs)]; V, F, N = compact(V, F, N)
    return V, F, N
def beard(b, style):
    """Close to the face and cut to shape; a longer one ends in a few broad points."""
    c = b.hc; hs = b.hs; q_ = lambda P: (P - c) / hs; L = []; mz = MOUTH['man']['z']; r = np.random.default_rng(4)
    if style != 'moustache':
        gr = {'goatee': .0050, 'short_beard': .0036, 'full_beard': .0085, 'long_beard': .0100}[style]
        def f(P):
            q = q_(P); d = b.head_sdf(P) / hs - gr * np.clip(1.25 - np.abs(q[:, 0]) / .07, .35, 1); x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
            if style == 'goatee': d = smax(smax(smax(d, z + .0915 + .35 * x, .003), .030 - y, .004), x - .0200 + .10 * (z + .10), .004)
            else: d = smax(smax(d, z - (mz - .0085 + .95 * np.maximum(0, x - .021) + 1.3 * np.maximum(0, x - .052)), .003), -.012 - y, .004); d = smax(d, -.1185 - .55 * np.maximum(0, .066 - y) * -1 - z - .012, .004)
            d = smax(d, -ell(q, (0, .092, mz - .001), (.0185, .02, .0075)), .003)
            if style in ('full_beard', 'long_beard'): d = smin(d, ell(q, (0, .064, -.116), (.032, .026, .020)), .016)
            return d * hs
        L.append(mesh(f, c + A([-.09, -.03, -.17]) * hs, c + A([.09, .13, .0]) * hs, .0036, 1100)); n, w, ln, wd = {'goatee': (3, .009, .030, .0105), 'short_beard': (0, 0, 0, 0), 'full_beard': (7, .040, .040, .0165), 'long_beard': (7, .036, .115, .0175)}[style]
        for i in range(n):
            u = i / (n - 1) * 2 - 1; p = A([u * w, .080 - .030 * u * u * (n > 3), -.104 + .020 * u * u * (n > 3)]); L.append(leaf([c + p * hs, c + (p + A([-u * .003, .009, -ln * .5])) * hs, c + (p + A([-u * w * .40, .002, -ln * (1 - .35 * abs(u)) * r.uniform(.88, 1.08)])) * hs], wd * hs, wd * .6 * hs, c + A([0, 0, -.10]) * hs, 8, 9))
    for sd in SIDES: y = lambda x, z: float(surface(b, A([x]), A([z]))[0]); L.append(leaf([c + A([sd * x, y(sd * x, z) + .0022, z]) * hs for x, z in ((.0015, mz + .0135), (.0125, mz + .0110), (.0220, mz + .0030), (.0265 if style != 'moustache' else .0300, mz - .0095 if style != 'moustache' else mz - .0010))], .0050 * hs, .0036 * hs, c + A([0, .03, mz]) * hs, 8, 9, prof=(.7, 1, .9, .5, 0)))
    return join(L)

# ------------------------------------------------------------------ the same machinery with these
def even(V, F, N, on):
    """Takes the raggedness out of cut edges without shrinking the rest (Taubin)."""
    if not on: return V, F, N
    from scipy.sparse import coo_matrix, diags
    i = np.concatenate([F[:, a] for a in (0, 1, 2, 1, 2, 0)]); j = np.concatenate([F[:, a] for a in (1, 2, 0, 0, 1, 2)]); M = coo_matrix((np.ones(len(i)), (i, j)), (len(V),) * 2).tocsr(); M.data[:] = 1; M = diags(1 / np.maximum(M.sum(1).A1 if hasattr(M.sum(1), 'A1') else np.asarray(M.sum(1)).ravel(), 1)) @ M
    for k in range(12): V = V + (.50 if k % 2 == 0 else -.52) * (M @ V - V)
    return V, F, normals(V, F)
hairy = [False]; armless = [False]; TOPS, SKIRTS = [], []
def flowing(V, F, ms, n=30):
    """How far a slider moves each point, without the odd ones out: cloth and skin give way smoothly, whatever part of the body grows. (Seven are added together, so
    that a slip of a millimetre or two in each would show.)"""
    from scipy.sparse import coo_matrix, diags
    from scipy.spatial import cKDTree
    i = np.concatenate([F[:, a] for a in (0, 1, 2, 1, 2, 0)]); j = np.concatenate([F[:, a] for a in (1, 2, 0, 0, 1, 2)]); M = coo_matrix((np.ones(len(i)), (i, j)), (len(V),) * 2).tocsr(); M.data[:] = 1; M = diags(1 / np.maximum(np.asarray(M.sum(1)).ravel(), 1)) @ M
    N = cKDTree(V).query(V, 9)[1]; out = []
    for m in ms:
        d = m - V; md = np.median(d[N], 1); off = np.linalg.norm(d - md, axis=1); d = np.where((off > .004)[:, None], md, d)
        for _ in range(n): d = .5 * d + .5 * (M @ d)
        l = np.linalg.norm(d, axis=1); out.append(V + d * step(.0004, .0014, l)[:, None])
    return out
def install(BP):
    BP.Body, BP.features, BP.hair, BP.inside, BP.soften, BP.hollow, BP.surface = Body2, features, hair, inside, soften, hollow, surface; BP.beard = beard; BP.STYLES = STYLES
    m0, t0 = shapes.mesh, wear.top; BP.mesh = lambda f, lo, hi, h, tris: m0(f, lo, hi, h * .72, int(tris * 1.8))
    m1 = BP.mesh; j0 = BP.make; B0 = BP.BUILDS
    def make(kind, name):      # clothes on a finer grid, for clean hems
        BP.mesh = (lambda f, lo, hi, h, tris: even(*m0(f, lo, hi, h * .55, int(tris * 1.9)), tris >= 800 and name in ('shirt', 'chemise', 'bodice', 'waistcoat', 'doublet', 'jerkin'))) if name in wear.ITEMS and name not in ('skirt', 'gown') else m1 if name != 'skirt' else (lambda f, lo, hi, h, tris: even(*m0(f, lo, hi, h * (.72 if tris > 1000 else .45), int(tris * 2.4)), tris < 1000))
        TOPS.clear(); SKIRTS.clear(); BP.BUILDS = B0 if ':' in name or name == 'head' else [{k: 1.} for k in PARTS]; hairy[0] = name.startswith('hair'); armless[0] = name in wear.ITEMS and wear.ITEMS[name]['slot'] in ('legs', 'waist', 'feet') or name in ('bodice', 'waistcoat', 'jerkin', 'sleeveless_jacket', 'brigandine', 'breastplate', 'quilted_coat'); r = j0(kind, name)
        if ':' not in name and name != 'head':
            P = r[1]; big = lambda p: len(p) <= 6 and len(p[1]) >= 90; first = P[0]
            if big(first): P[0] = first[:5] + (flowing(first[1], first[2], first[5]),)
            if name in wear.ITEMS and wear.ITEMS[name]['slot'] in ('legs', 'body', 'shirt', 'over', 'feet'):      # bands, cuffs, laces and buttons go where the cloth beneath them goes
                from scipy.spatial import cKDTree; V0, ms = P[0][1], P[0][5]; T = cKDTree(V0)
                for i in range(1, len(P)):
                    V = P[i][1]; d, q_ = T.query(V, 6); w = 1 / (d + .002); w = (w / w.sum(1, keepdims=True))[..., None]; D = [((m - V0)[q_] * w).sum(1) for m in ms]
                    P[i] = P[i][:5] + ([V + (e.mean(0) if len(V) < 40 else e) for e in D],)
            else: P[1:] = [p[:5] + (flowing(p[1], p[2], p[5]),) if big(p) else p for p in P[1:]]
        return r
    BP.make = make; co = BP.coords; sw = BP.swell
    def swell(b, o, V):
        """As build_people's, and the arms go along with the shoulder of the other build."""
        U = V.copy(); U[:, 2] = np.maximum(U[:, 2], b.hip + .012); W = V + sw(b, o, U) - U      # (a skirt goes out by as much as the hips)
        w = step(-.012 * b.g, .012 * b.g, b.arm(V)[1]) * (not armless[0]); W[:, 0] = W[:, 0] * (1 - w) + w * (V[:, 0] + np.sign(V[:, 0]) * (o.S[0] - b.S[0])); return W
    BP.swell = swell
    w0 = BP.weights
    def with_arm(b, V, fn, tight):
        """What hangs from the waist does not move with the arms; and below the armpit the arm ends sharply at the arm."""
        a, on = b.arm(V); g = b.g
        if armless[0]: on = np.full(len(V), -1.)
        elif tight: 
            dr = np.maximum(b.S[2] - V[:, 2], 0); t = step(.05, .16, dr); rx = secs_at(b.T, V[:, 2])[2][0] + .012 + (.016 if b.kind == 'man' else 0) * step(b.waist, b.hip, V[:, 2]); arm_ = b.S[0] + np.tan(np.arcsin(b.arm_dir[0])) * dr - .040 * g / .86      # (half way between the side of the trunk and the sleeve)
            mid = (arm_ + rx) / 2 - (np.abs(V[:, 0]) - on); hw = np.maximum((arm_ - rx) * .40, .006); lo, hi = -.050 * g * (1 - t) + (mid - hw) * t, .035 * g * (1 - t) + (mid + hw) * t; on = (-.050 + .085 * (on - lo) / (hi - lo)) * g
            tp = [q for q in TOPS if q[0] is b]; sk = [q[1] for q in SKIRTS if q[0] is b]
            if tp and any(q[3] for q in tp):
                e = (tp[0][2] * .6 + .004) * g; x_ = b.sdf(V, .03, False) - (.016 * step(.075 * g, .055 * g, np.abs(V[:, 2] - b.waist)) if max(q[3] for q in tp) < .1 else 0)      # (but a girdle is not)
                t = t * (np.abs(V[:, 0]) > .75 * rx) * step(-.045 * g, .010 * g, b.arm(V)[1]) * (V[:, 2] > b.hip - .35 * g); on = on * (1 - t) + t * (-.050 + .085 * (x_ - e) / .006) * g      # a wide sleeve is whatever hangs clear of the trunk
            if tp and sk:                                      # beside a skirt: what is nearer the sleeve moves with the arm, what is nearer the skirt does not
                low = V[:, 2] < b.waist - .02; Vl = V[low]
                if len(Vl): near = np.min([q[1](Vl) for q in tp], 0) < np.min([q(Vl) for q in sk], 0); on = on.copy(); on[low] = np.where(near & (V[low, 2] > b.hip - .35 * g) & (b.arm(Vl)[1] > -.01 * g), .05 * g, -.06 * g)
        b.arm = lambda _: (a, on)
        try: return fn()
        finally: del b.arm
    def weights(b, V, how):
        if how in ('head', 'hat', 'hand'): return w0(b, V, how)
        W = with_arm(b, V, lambda: w0(b, V, how), True)
        if how == 'close':                                    # below the crotch each leg is moved by its own bones alone, up to its innermost edge
            u = step(b.hip - .07 * b.g, b.hip - .14 * b.g, V[:, 2]); R = V[:, 0] > 0
            for l, r in ((7, 8), (9, 10), (11, 12), (33, 34), (35, 36)): W[R, r] += (W[:, l] * u)[R]; W[R, l] *= (1 - u)[R]; W[~R, l] += (W[:, r] * u)[~R]; W[~R, r] *= (1 - u)[~R]
        return W
    BP.weights = weights
    def coords(b, V): return with_arm(b, V, lambda: co(b, V), False) if not hairy[0] else np.stack([(V[:, 2] - b.hc[2]) / b.hs + .5, np.arctan2(V[:, 0], V[:, 1] - b.hc[1] + .02) / (2 * np.pi) + .5], 1)      # (hair: where on the head it lies, however the head is turned)
    BP.coords = coords
    def top(b, d, zlo, sleeve, neck=.010, dip=.03, folds=0., puff=0., k=.045, v=0., drop=0., wide=.05):
        """As wear.top, but a sleeve that leaves the shoulder close and fills out toward the wrist."""
        if sleeve is None:                                     # an armhole, and below it a whole side, however broad he is
            class Side:
                def __getattr__(_, n): return getattr(b, n)
                def arm(_, P): a, on = b.arm(P); return a, on - .20 * step(.030, .150, b.S[2] - P[:, 2])
                def sdf(_, P, k=.035): return b.sdf(P, k, False)
            b_ = Side()
        else: b_ = b
        f00 = t0(b_, d * (.60 if sleeve is not None else .95), zlo, sleeve, neck, dip, folds * .4, 0., k * .75, v, drop * .8, wide * .92)
        f0 = lambda P: smax(f00(P), P[:, 2] - b.sh - (.014 + .05 * np.clip(-P[:, 1] / b.g, -.05, .08)) * b.g, .004)      # (cut square across the neck)
        if not puff or sleeve is None: return f0
        Ls = sleeve * b.L; g = b.g; pf = puff * .62; at = lambda t: b.S + b.arm_dir * Ls * t + A([0, .012 * t * t, 0])
        def f(P):
            a, on = b.arm(P); Q = np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1); D = f0(P)
            x = np.minimum(rcone(Q, at(.22), at(.74), (.034 + pf * .5) * g, (.036 + pf * 1.15) * g), rcone(Q, at(.74), at(.97), (.036 + pf * 1.15) * g, .031 * g)); x = x + .0011 * np.sin(a * 150 + 6 * P[:, 1] / .05) * step(.35, .8, a / Ls)
            return np.where(on > .012 * g, smax(smin(D, x, .02), a - Ls, .005), D)
        return f
    wear.top = lambda b, d, *a, **o: (lambda f: (TOPS.append((b, f, d, o.get('drop', 0.))), f)[1])(top(b, d, *a, **o)); l0 = wear.legs
    fl0 = wear.flare; wear.flare = lambda b, *a, **o: (lambda f: (SKIRTS.append((b, f)), f)[1])(fl0(b, *a, **o))
    def tunic(b, d, sleeve, z, w, pleats=9, amp=.045, gap=None, **k):
        """As wear.tunic_, but the sleeves lie beside the skirt and do not grow into it."""
        f = wear.top(b, d, b.waist - .012, sleeve, **k); s = wear.flare(b, wear.hang(b, d, z, w), pleats, amp, gap); whole = s if gap is None else fl0(b, wear.hang(b, d, z, w), pleats, amp)
        def h(P): F, S_ = f(P), s(P); low = (P[:, 2] < b.waist - .02) & (b.arm(P)[1] > (-.16 if k.get('drop') else -.05) * b.g); return np.where(low, np.minimum(smax(F, .018 - whole(P), .003), S_), smin(F, S_, .012))
        return h, f, s
    wear.tunic_ = tunic
    def legs(b, d, z0, z1=None, loose=0., folds=0., gather=0., cuffr=.052):
        """As wear.legs, but as wide as the leg in it (b.r: at hip, knee and calf) and what is loose about it."""
        g = b.g; z1 = z1 or b.waist - .008; ex = .006 + loose * .34; rh, rk, rc = (r_ + ex * f_ for r_, f_ in zip(b.r, (.10, 1, 1))); cr = cuffr * .94 * g + .008 * b.sl['legs']
        zb = z0 + (.05 * g if gather else 0)
        def f(P):
            D = b.sdf(P, .03) - d * .7 * g
            if loose:
                kz = b.knee; top_ = (b.hip, rh)
                if zb > kz + .02: rs = [(zb, rk + (rh - rk) * (zb - kz) / (b.hip - kz)), top_]
                elif zb > kz - .06 * g: rs = [(zb, rk), (kz + .10 * g, rk + (rh - rk) * .30), top_]
                else: rs = [(zb, rc), (kz, rk), top_]
                if gather: rs = [(z0, cr), (z0 + .022 * g, rs[0][1] * .97)] + [q for q in rs if q[0] > z0 + .04 * g]
                D = smin(D, b.leg(P, rs), .010)
            D = D + wear.wrinkle(b, P, folds * .2); D = np.maximum(smax(smax(D, z0 - P[:, 2], .006), P[:, 2] - z1, .006), b.arm(P)[1])
            return smax(D, .0012 + .02 * np.clip(b.hip - .135 * g - P[:, 2], 0, .12) - np.abs(P[:, 0]) - 9 * (P[:, 2] > b.hip - .135 * g), .005)      # (two legs, not one)
        return f
    wear.legs = legs
    c0 = wear.collar; wear.collar = lambda b, z0, z1, r0, r1, t, y=-.012, lean=.2, gap=None: c0(b, z0 - .020, z1 - .010, r0 - .001, r1 - .004, t * .8, -.0145, .10, gap)
    def shank(b, z, d=.012):
        """Boots with a waist to them: slim at the ankle, a low heel, the toe a little pointed."""
        def f(P):
            D = 9.; g = b.g
            for sd in SIDES:
                k, an = mir(b.Kn, sd), mir(b.An, sd); m = an + (k - an) * .62 + A([0, -.014, 0]); foot = smin(rcone(P, an + A([0, -.020, -.040]) * g, an + A([sd * .010, .070, -.043]) * g, (.040 + .009 * b.sl['legs']) * g, (.040 + .009 * b.sl['legs']) * g), rcone(P, an + A([sd * .010, .070, -.043]) * g, an + A([sd * .008, .138, -.050]) * g, (.040 + .009 * b.sl['legs']) * g, (.025 + .010 * b.sl['legs']) * g), .02)
                foot = smax(foot, -ell(P, an + A([0, .022, -.094 * g]), A([.05, .028, .018]) * g), .004)
                D = np.minimum(D, foot)
            l = b.legr; rs = [(.030 * g, .036 * g), (l[0][0] + .012 * g, l[0][1] + .0085), (l[1][0], l[1][1] + .0105), (l[2][0], max(l[2][1] + .0125, l[1][1] + .0080)), (l[3][0], l[3][1] + .0125)]
            D = smin(D, b.leg(P, rs), .022)
            return smax(smax(D, .002 - P[:, 2], .003), P[:, 2] - z, .004)
        return f
    dc = wear.ITEMS['doublet']['covers']; wear.ITEMS['doublet']['covers'] = lambda b: {**dc(b), 'lo': b.hip - .012 * b.g}
    bt = wear.ITEMS['boots']['fn']; wear.ITEMS['boots']['fn'] = lambda b: [p[:2] + ((lambda f: lambda P: smax(f(P), .0035 - np.abs(P[:, 0]), .002))(p[2]),) + p[3:] for p in bt(b)]      # (a pair, not one)
    wear.boots_ = shank; sh0 = wear.ITEMS['shirt']['fn']; wear.ITEMS['shirt']['fn'] = lambda b: sh0(b)[:2]      # (worn open at the neck)
