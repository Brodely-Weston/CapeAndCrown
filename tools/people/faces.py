"""Cape & Crown: the features of a face as shapes, not as a drawing (Stage 1.85). Eyeballs behind lids that have an edge, a fold
and lashes; brows of overlapping strands; lips that part over a mouth with teeth in it. The skull, nose, ears and the swell of the
eyes are part of the head (shapes.py: head_sdf); what is made here lies on it, exactly, whatever the build of the head.

Everything is a function of the head b and an expression e ({'blink': 1, 'open': .5, ...}: see EXPR), always the same points in the
same order, so that every expression is a blend shape. Lengths are in heads (b.hs), x to the side, y forward, z up.
ZONES (the shader's, in UV2.y): below 1 skin, by how much it is lip; 1 and 2 the eyeballs; 3 lashes; 4 soft lashes; 5 brows; 6 the edge
of a lid; 7 inside the mouth; 8 teeth.
"""
from shapes import *
EXPR = ['wide', 'tall', 'tilt', 'lash', 'brow_up', 'brow_in', 'thick', 'blink', 'happy', 'open', 'smile']
MOUTH = {'man': dict(w=.0205, z=-.0710, up=.0031, lo=.0042), 'woman': dict(w=.0185, z=-.0715, up=.0038, lo=.0052), 'child': dict(w=.0165, z=-.0725, up=.0032, lo=.0043)}

def surface(b, x, z):
    """How far forward the head is at (x, z)."""
    lo, hi = np.full(len(x), .030), np.full(len(x), .125); f = lambda y: b.head_sdf(b.hc + np.stack([x, y, z], 1) * b.hs)
    for _ in range(20): m = (lo + hi) / 2; i = f(m) < 0; lo = np.where(i, m, lo); hi = np.where(i, hi, m)
    return (lo + hi) / 2
def band(R, n, closed):
    """Faces of a band of R rows of n points."""
    i = np.arange((R - 1)); j = np.arange(n if closed else n - 1); I, J = [q.ravel() for q in np.meshgrid(i, j, indexing='ij')]; K = (J + 1) % n
    a, c, d, g = I * n + J, I * n + K, (I + 1) * n + J, (I + 1) * n + K; return np.concatenate([np.stack([a, c, d], 1), np.stack([c, g, d], 1)])
def part(V, F, zone, want=None, uv=None, shade=None, style=0.):
    """want: a direction in which it is to face."""
    N = normals(V, F); w = A([0, 1, 0]) if want is None else want
    if (np.sum(N * w, 1)).mean() < 0: F = F[:, ::-1]; N = -N
    return dict(V=V, F=F, N=N, zone=np.broadcast_to(A(zone, float), len(V)).copy(), uv=uv, shade=np.ones(len(V)) if shade is None else shade, style=style)

NS = 21
def ring_(n=NS):
    """Once round an eye or a mouth: how far along (-1 .. 1), and whether above."""
    c = np.cos(np.linspace(0, np.pi, n)); return np.concatenate([c, c[-2:0:-1]]), np.concatenate([np.ones(n), -np.ones(n - 2)])
def eye(b, sd, e):
    E = b.eye; tall = 1 + .14 * e.get('tall', 0); w = E['w'] * (1 + .07 * e.get('wide', 0)); hu, hl = E['up'] * tall, E['lo'] * tall; bl, hp = e.get('blink', 0), e.get('happy', 0); C = E['C']; T = .10 * e.get('tilt', 0) + E['tilt']; ln = 1 + .055 * b.long
    def edge(s, up):
        a = np.clip(np.abs(s - .10 * (1 - s * s)), 0, 1); hi = hu * np.maximum(0, 1 - a ** 2.3) ** .62; a = np.clip(np.abs(s + .08 * (1 - s * s)), 0, 1); lo = -hl * np.maximum(0, 1 - a ** 2.8) ** .75
        shut = lo * .82 + .0003; arc = hu * (.10 + .42 * (1 - s * s)) - hu * .10; hi2 = hi + (shut - hi) * bl; lo2 = lo + (-.0002) * bl; hi2 = hi2 + (arc + .0004 - hi2) * hp; lo2 = lo2 + (arc - .0004 - lo2) * hp
        return np.where(up > 0, hi2, lo2) + T * s * E['up'] * (1 - .5 * bl)
    def place(x, z): return sd * (E['x'] + x), (E['z'] + z) * ln
    s, up = ring_(); n = len(s); lens = np.sqrt(np.maximum(0, 1 - s * s)); z0 = edge(s, up); x0 = s * w; xo = s * (E['w'] * 1.04 + .0065); zo = np.where(up > 0, (E['up'] + .0125) * lens, -(E['lo'] + .0100) * lens) + E['tilt'] * s * E['up']
    K = A([0, .05, .12, .20, .27, .32, .36, .41, .48, .60, .78, 1.0]); rows, sh = [], []; win = np.clip(1.15 - .9 * s ** 4, 0, 1) * (up > 0) * lens ** .4
    for k in K:
        x, z = place(x0 + (xo - x0) * k, z0 + (zo - z0) * k); y = surface(b, x, z); g = np.exp(-((k - .34) / .045) ** 2) * win; deep = E['fold'] * (1 - .55 * bl)
        y = y - deep * g + .45 * deep * np.exp(-((k - .47) / .10) ** 2) * win + .0004 * (k > .7); rows.append(np.stack([x, y, z], 1)); sh.append(1 - .42 * g - .10 * (1 - k) * (up > 0) - .16 * np.exp(-((k - .22) / .12) ** 2) * (up < 0) * lens)
    P = [part(np.concatenate(rows), band(len(K), n, True), 0., shade=np.concatenate(sh))]
    r0 = rows[0]; c = C * [sd, 1, ln]; inn = lambda p, r: c + (p - c) / np.linalg.norm(p - c, axis=1, keepdims=True) * r
    P.append(part(np.concatenate([r0, inn(r0, E['R'] + .0003), inn(r0, E['R'] - .0030)]), band(3, n, True), 6., shade=np.repeat([1., .80, .55], n) * (1 - .60 * np.tile(np.abs(s), 3) ** 7)))
    # the eyeball: its front, with the place on it for the iris
    m, R = 28, 9; th = np.linspace(0, 1.20, R)[:, None]; ph = np.arange(m) * 2 * np.pi / m; ax = unit(A([sd * E['x'] * 1., 0, E['z'] * ln]) + A([0, 1, 0]) * (C[1] + E['R']) - c); u = unit(np.cross(A([0, 0, 1.]), ax)); v = np.cross(ax, u)
    B = (c + E['R'] * (np.cos(th)[..., None] * ax + np.sin(th)[..., None] * (np.cos(ph)[:, None] * u + np.sin(ph)[:, None] * v))).reshape(-1, 3)
    P.append(part(B, band(R, m, True), 1. if sd > 0 else 2., uv=np.stack([(B[:, 0] * sd - E['x']) * 10 + .5, (B[:, 2] / ln - E['z']) * 10 + .5], 1), want=(B - c)))
    # upper lashes: one dark wedge along the edge of the lid, thicker outward, and points standing out of it
    L = 1 + .45 * e.get('lash', 0); t = np.linspace(-.97, 1, NS); tk = E['lash'] * L * (.30 + .70 * step(-.95, .35, t)) * np.where(t > .97, .45, 1); one = np.ones(NS); zt = edge(t, one); down = np.clip(bl + .5 * hp, 0, 1)
    def on(dx, dz, dy): x, z = place(t * w + dx, zt + dz); return np.stack([x, surface(b, x, z) + dy, z], 1)
    a, tip, u_ = on(.0012 * t, tk, .0004), on(.0022 * t, .0006 + tk * (.35 - 1.0 * down), .0010 + 1.15 * tk), on(0 * t, -.0003 * (1 - down), -.0006)
    P.append(part(np.concatenate([a, tip, u_]), band(3, NS, False), 3., want=A([0, 1, .1])))
    pts, fs_ = [], []
    for i, q in enumerate(np.linspace(*E['points'][1:], E['points'][0])):
        l = (.0036 + .0036 * step(-.2, .9, q)) * L * E['reach']; q1 = A([q]); zq = edge(q1, A([1])); root = lambda dx, dz, dy: (lambda x, z: np.stack([x, surface(b, x, z) + dy, z], 1)[0])(*place(q1 * w + dx, zq + dz)); d = A([sd * (.18 + .75 * q), .72, (.62 - .15 * q) * (1 - 1.7 * down)]); r = root(0, .0004, .0010)
        o = len(pts); pts += [root(-.0011, .0001, .0004), root(.0011, .0001, .0004), root(0, tk[NS // 2] * .8, .0006), r + unit(d) * l]; fs_ += [[o, o + 1, o + 3], [o + 1, o + 2, o + 3], [o + 2, o, o + 3]]
    if pts: V = A(pts); f_ = A(fs_); f_ = f_ if sd < 0 else f_[:, ::-1]; P.append(dict(V=V, F=f_, N=np.repeat([[0., .8, .6]], len(V), 0), zone=np.full(len(V), 3.), uv=None, shade=np.ones(len(V)), style=0.))
    t2 = np.linspace(-.35, .97, 12); z2 = edge(t2, -np.ones(12)); wl = .0009 * (.4 + .6 * step(-.4, .5, t2)) * (.7 + .5 * (E['lash'] > .0015)); q = []
    for dz, dy in ((.0001, .0002), (-wl, .0004)): x, z = place(t2 * w, z2 + dz); q.append(np.stack([x, surface(b, x, z) + dy, z], 1))
    P.append(part(np.concatenate(q), band(2, 12, False), 4.)); return P
def brow(b, sd, e):
    E = b.eye; ln = 1 + .055 * b.long; hw = E['brow'] * (1 + .30 * e.get('thick', 0)); L = []
    def at(t, off): x = E['x'] + .0010 + t * .0195; z = E['z'] + E['up'] + E['gap'] + .0034 * (1 - (t - .15) ** 2) - .0014 * t + .0050 * e.get('brow_up', 0) + .0042 * e.get('brow_in', 0) * (t - .1) + off; return A([sd * x, z * ln])
    def lay(ps, w, t, up, n): q = A(ps); y = surface(b, q[:, 0], q[:, 1]) + up; return blade(np.stack([q[:, 0], y, q[:, 1]], 1), w, t, A([0, 0, -.01]), 4, n, (.55, 1, .85, .5, .05))
    L.append(lay([at(t, 0) for t in np.linspace(-1, 1, 6)], hw * .92, .0007, .0003, 9)); N = 12
    for i in range(N):
        t = -1.02 + 1.55 * i / (N - 1); side = (-1) ** i; k = np.interp(t, [-1, -.2, 1], [1, .9, .25]); L.append(lay([at(t, -side * hw * .45 * k - .0006 * (t < -.5)), at(t + .20, side * hw * .10 * k + .0004), at(t + .44, hw * .22 * k * (1 if side > 0 else -.6))], hw * .40 * (.5 + .5 * k), .0007, .0008, 5))
    V, F, N_ = join(L); return [dict(V=V, F=F, N=N_, zone=np.full(len(V), 5.), uv=None, shade=np.ones(len(V)), style=0.)]
def mouth(b, e):
    M = MOUTH[b.kind]; ln = 1 + .055 * b.long; op, sm = e.get('open', 0), e.get('smile', 0); s, up = ring_(); n = len(s); hu, hl = M['up'], M['lo']; q = 1 - s * s; lens = np.sqrt(np.maximum(q, 0)); line = .0010 * s * s - .0007 * np.exp(-(s / .22) ** 2)
    top = line + hu * q ** .80 * (1.12 - .24 * np.exp(-(s / .15) ** 2)); bot = line - hl * q ** .72; rim = np.where(up > 0, top, bot); xo, zo = s * (M['w'] + .0095), np.where(up > 0, .0125 * lens, -(hl + .0135) * lens); amp = np.where(up > 0, .0024, .0034) * (M['lo'] / .0050) ** .5
    def move(x, z, k):
        """Parting the lips, smiling (or the reverse): most at the lips, nothing at the edge."""
        t = np.clip(x / M['w'], -1.2, 1.2); b_ = np.maximum(0, 1 - np.minimum(t * t, 1)); z = z + op * np.where(up > 0, .0016, -.0125) * b_ ** .7 * k; x = x * (1 - .10 * op * k + .11 * sm * k); return x, z + sm * (.0052 * np.minimum(t * t, 1.2) - .0012) * k
    rows, zone, sh = [], [], []
    for r, m in [(0, 0), (.16, 0), (.34, 0), (.55, 0), (.78, 0), (1, 0), (1, .10), (1, .28), (1, .60), (1, 1)]:
        x, z = s * M['w'] * (1 + 0 * r), line + (rim - line) * r; x, z = x + (xo - x) * m, z + (zo - z) * m; x, z = move(x, z, 1 - m); z = z + M['z']; y = surface(b, x, z * ln)
        f = np.interp(r, [0, .16, .34, .55, .78, 1], [-.35, .55, .95, 1., .72, .22]) * (1 if m == 0 else max(0, 1 - m * 4)); y = y + amp * f * np.maximum(q, 0) ** .35 - .0011 * np.exp(-((np.abs(s) - 1) / .10) ** 2) * (1 - m) + .0004 * (m > .5) - .0010 * op * (up < 0) * (1 - m) * lens
        rows.append(np.stack([x, y, z * ln], 1)); zone.append(np.full(n, {0: .95, .10: .35, .28: 0., .60: 0., 1: 0.}[m] if r == 1 else .95) * np.where(np.abs(s) > .985, .5, 1)); sh.append(np.interp(r, [0, .16, .34, 1], [.45, .84, 1., 1.]) * (1 - .10 * (up > 0) * (m == 0)) - .20 * (m == .28) * (up < 0) * lens ** 2 * 1.)
    lift = [(-.0035, .0004), (-.0080, .0010)]; ins = [rows[0]] + [rows[0] + np.stack([0 * s, 0 * s + dy, np.where(up > 0, dz, -dz) * lens], 1) for dy, dz in lift]
    P = [part(np.concatenate(rows), band(len(rows), n, True), np.concatenate(zone), shade=np.concatenate(sh))]; P.append(part(np.concatenate(ins), band(3, n, True), 7., shade=np.repeat([.9, .5, .3], n)))
    y0 = surface(b, A([0.]), A([M['z'] * ln]))[0]; m, R = 16, 5; th = np.linspace(0, np.pi / 2, R)[:, None]; ph = np.arange(m) * 2 * np.pi / m; c = A([0, y0 - .0085, (M['z'] - .003) * ln]); B = (c + np.stack([M['w'] * 1.06 * np.sin(th) * np.cos(ph), -.020 * np.cos(th) + 0 * ph, .0145 * np.sin(th) * np.sin(ph)], -1)).reshape(-1, 3); P.append(part(B, band(R, m, True), 7., want=c - B, shade=np.repeat(np.linspace(.15, .5, R), m)))
    t = np.linspace(-.72, .72, 11); T = [np.stack([t * M['w'], y0 - .0062 - .0065 * t * t, 0 * t + (M['z'] + dz) * ln], 1) for dz in (.0030, .0004, -.0030 )]; P.append(part(np.concatenate(T), band(3, 11, False), 8., shade=np.repeat([.6, .9, 1.], 11))); return P

def features(b, **e):
    out = []
    for sd in SIDES: out += eye(b, sd, e) + brow(b, sd, e)
    out += mouth(b, e)
    for p in out: p['V'] = b.hc + p['V'] * b.hs
    return out
def inside(b, V, k=.88):
    """Which points of the head lie under the lids or the lips: there it is cut away."""
    q = (V - b.hc) / b.hs; ln = 1 + .055 * b.long; z = q[:, 2] / ln; E, M = b.eye, MOUTH[b.kind]; x = np.abs(q[:, 0]) - E['x']; h = z - E['z']; i = (x / (E['w'] * 1.04 + .0065)) ** 2 + (h / np.where(h > 0, E['up'] + .0125, E['lo'] + .0100)) ** 2 < k * k
    h = z - M['z']; return (i | ((q[:, 0] / (M['w'] + .0095)) ** 2 + (h / np.where(h > 0, .0125, M['lo'] + .0135)) ** 2 < k * k)) & (q[:, 1] > .03)
def hollow(b, V, N):
    """How open to the light the head is, but for its features' own folds."""
    N = grad(b.head_sdf, V); return 1 - .50 * np.clip(1 - b.head_sdf(V + N * .009) / .009, 0, 1) * step(.035, .005, (V[:, 2] - b.hc[2]) / b.hs)
def soften(b, V, N):
    """Light falls on a face more as on a smooth oval than on every bump of it -- but less so about its features."""
    q = (V - b.hc) / b.hs; E = b.eye; O = unit_rows((q - [0, .0, -.018]) / A([.080, .098, .118]) ** 2); u = step(-.02, .03, q[:, 1]) * step(-.128, -.108, q[:, 2]) * (.30 if b.kind == 'man' else .46)
    g = lambda c, r: np.exp(-np.sum(((np.stack([np.abs(q[:, 0]), q[:, 2]], 1) - c) / r) ** 2, 1)); near = np.maximum(np.maximum(g(A([E['x'], E['z'] + .002]), A([.021, .016])), g(A([0, -.026]), A([.018, .026]))), g(A([0, MOUTH[b.kind]['z']]), A([.024, .013]))); u = u * (1 - .95 * near); return unit_rows(N * (1 - u)[:, None] + O * u[:, None])
