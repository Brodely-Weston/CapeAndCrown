"""Stage 2.63: figureheads and special equipment, carved out of distance fields and made into meshes.     python3 tools/build_gear_models.py [name ...]  ->  godot/assets/models/gear/<id>.glb
(numpy, scikit-image, trimesh, fast-simplification)
Each piece is a sum of soft shapes (balls, limbs, cones, boxes, rings), every one with its colour; where they meet they run together by `k` metres. The colour of a place is that of the shape nearest
to it. Space: x to starboard, y up, z aft (-z is forward), metres. A figurehead stands with its back against the stem at the origin and leans out over the water; the rest stand on the deck, at y = 0."""
import os, sys, numpy as np, trimesh, fast_simplification
from skimage import measure
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'assets', 'models', 'gear'); os.makedirs(OUT, exist_ok=True)
V = lambda *a: np.array(a, float)
GOLD, GOLD2, RED, BLUE, SKIN, WHITE, WOOD, WOOD2, IRON, BRONZE = (.76, .52, .14), (.50, .30, .08), (.58, .10, .09), (.13, .25, .50), (.90, .68, .52), (.93, .91, .85), (.50, .33, .18), (.34, .21, .11), (.22, .23, .26), (.66, .44, .17)
BRICK, ROPE, GREEN, HAIR, BLACK = (.62, .28, .19), (.72, .60, .40), (.15, .42, .35), (.55, .33, .13), (.05, .05, .06)


# ---- shapes: each a function of points (n, 3) -> distances
def ball(c, r, squash=(1, 1, 1), turn=None):
    c = V(*c); s = V(*squash)
    def f(p):
        q = p - c
        if turn is not None: q = q @ turn
        q = q / s; return (np.linalg.norm(q, axis=1) - r) * s.min()
    return f
def limb(a, b, r0, r1=None):
    a, b = V(*a), V(*b); r1 = r0 if r1 is None else r1; d = b - a; L = max(d @ d, 1e-9)
    def f(p): t = np.clip((p - a) @ d / L, 0, 1); return np.linalg.norm(p - a - t[:, None] * d, axis=1) - (r0 + (r1 - r0) * t)
    return f
def path(P, R):
    F = [limb(P[i], P[i + 1], R[i], R[i + 1]) for i in range(len(P) - 1)]; return lambda p: np.min([f(p) for f in F], axis=0)
def box(c, half, turn=None, r=.012):
    c = V(*c); h = V(*half) - r
    def f(p):
        q = p - c
        if turn is not None: q = q @ turn
        q = np.abs(q) - h; return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r
    return f
def rod(a, b, r, end=.004):                      # a flat-ended cylinder
    a, b = V(*a), V(*b); L = np.linalg.norm(b - a); d = (b - a) / L
    def f(p): t = (p - a) @ d; h = np.linalg.norm(p - a - t[:, None] * d, axis=1) - r + end; v = np.abs(t - L / 2) - L / 2 + end; return np.minimum(np.maximum(h, v), 0) + np.hypot(np.maximum(h, 0), np.maximum(v, 0)) - end
    return f
def cone(a, b, r0, r1):
    a, b = V(*a), V(*b); L = np.linalg.norm(b - a); d = (b - a) / L
    def f(p): t = (p - a) @ d; rr = np.linalg.norm(p - a - t[:, None] * d, axis=1); h = (rr - (r0 + (r1 - r0) * np.clip(t / L, 0, 1))) * L / np.hypot(L, r1 - r0); v = np.abs(t - L / 2) - L / 2; return np.maximum(h, v)
    return f
def ring(c, R, r, axis=1):
    c = V(*c)
    def f(p): q = p - c; h = np.delete(q, axis, 1); return np.hypot(np.linalg.norm(h, axis=1) - R, q[:, axis]) - r
    return f
def cut(f, g): return lambda p: np.maximum(f(p), -g(p))
def both(f, g): return lambda p: np.maximum(f(p), g(p))
def rx(a): c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(a): c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(a): c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def pair(make): return [make(-1), make(1)]
def flat(l):
    o = []
    for e in l: o += flat(e) if isinstance(e, list) else [e]
    return o


def carve(name, parts, lo, hi, step=.0095, k=.03, faces=12000, wear=.10):
    """parts: [(shape, colour[, k])]"""
    parts = flat(parts); lo, hi = V(*lo), V(*hi); n = np.ceil((hi - lo) / step).astype(int) + 1; ax = [lo[i] + np.arange(n[i]) * step for i in range(3)]; G = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3); D = np.full(len(G), 9.0)
    for i in range(0, len(G), 400000):
        g = G[i:i + 400000]; d = np.full(len(g), 9.0)
        for q in parts:
            e = q[0](g); kk = q[2] if len(q) > 2 else k
            if kk <= 0: d = np.minimum(d, e)
            else: h = np.clip(.5 + .5 * (d - e) / kk, 0, 1); d = d * (1 - h) + e * h - kk * h * (1 - h)
        D[i:i + 400000] = d
    v, f, _, _ = measure.marching_cubes(D.reshape(n), 0.0, spacing=(step,) * 3); v = v + lo; f = f[:, ::-1]
    m = trimesh.Trimesh(v, f, process=True); w = m.split(only_watertight=False)
    m = trimesh.util.concatenate([c for c in w if len(c.faces) > 40]) if len(w) > 1 else m
    if m.volume < 0: m.invert()
    trimesh.smoothing.filter_taubin(m, iterations=6)
    if len(m.faces) > faces: a, b = fast_simplification.simplify(m.vertices.astype(np.float32), m.faces.astype(np.uint32), target_count=faces); m = trimesh.Trimesh(a, b, process=True)
    E = np.stack([q[0](m.vertices) for q in parts]); near = E.argmin(0); C = np.array([q[1] for q in parts])[near]
    # paint: a shade in the hollows, and rubbed on what stands out
    A = m.edges_unique; S = np.zeros_like(m.vertices); q = np.zeros(len(S)); np.add.at(S, A[:, 0], m.vertices[A[:, 1]]); np.add.at(S, A[:, 1], m.vertices[A[:, 0]]); np.add.at(q, A[:, 0], 1); np.add.at(q, A[:, 1], 1); c = ((m.vertices - S / np.maximum(q, 1)[:, None]) * m.vertex_normals).sum(1); s = np.std(c) + 1e-9; C = C * (1 + np.clip(c / s, -1.6, 1.4) * wear)[:, None]
    # (hard borders between the colours: a corner of its own for each face's)
    fc = C[m.faces].mean(1); lab = near[m.faces]; maj = np.where(lab[:, 1] == lab[:, 2], lab[:, 1], lab[:, 0]); own = np.array([q[1] for q in parts])[maj]; same = np.all(lab == maj[:, None], axis=1)
    vn = m.vertex_normals; P = m.vertices[m.faces].reshape(-1, 3); N = vn[m.faces].reshape(-1, 3); K = C[m.faces].copy()
    for j in range(3): bad = lab[:, j] != maj; K[bad, j] = own[bad]
    K = np.clip(K.reshape(-1, 3), 0, 1); key = np.round(np.hstack([P * 4000, K * 90]), 0); _, i, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel()
    t = trimesh.Trimesh(P[i], inv.reshape(-1, 3), vertex_normals=N[i], process=False); t.visual = trimesh.visual.ColorVisuals(t, vertex_colors=(np.hstack([K[i], np.ones((len(i), 1))]) * 255).astype(np.uint8))
    open(os.path.join(OUT, name + '.glb'), 'wb').write(trimesh.exchange.gltf.export_glb(trimesh.Scene(t), include_normals=True)); print(name, len(t.faces), len(t.vertices), np.round(t.bounds, 2).tolist())


# ------------------------------------------------------------------ figureheads (about 1.2 m from the scroll to the crown)
def scroll(col, col2):                          # what they all grow out of: a volute against the stem
    return [(limb((0, -.42, .06), (0, .05, .02), .10, .085), col2), (ball((0, -.44, .0), .105, (.75, 1, 1)), col), (ring((0, -.44, .0), .085, .026, 0), col2, .0), [(limb((e * .075, -.30, .03), (e * .10, .02, -.02), .035, .02), col) for e in (-1, 1)]]
def lion():
    P = [scroll(RED, GOLD2)]
    P += [(limb((0, .02, -.10), (0, .40, -.24), .155, .165), GOLD), (ball((0, .02, -.10), .17, (.95, 1, .95)), GOLD), (ball((0, .42, -.27), .175, (1, 1, .95)), GOLD)]
    P += [[(limb((e * .11, .02, -.12), (e * .15, -.16, -.28), .085, .06), GOLD), (limb((e * .15, -.16, -.28), (e * .13, -.28, -.20), .055, .045), GOLD), (ball((e * .13, -.29, -.25), .058, (1, .7, 1.4)), GOLD)] for e in (-1, 1)]
    P += [[(limb((e * .13, .42, -.32), (e * .19, .33, -.50), .062, .05), GOLD), (limb((e * .19, .33, -.50), (e * .16, .45, -.63), .048, .042), GOLD), (ball((e * .16, .47, -.65), .06, (1, .8, 1.1)), GOLD), [(limb((e * .16 + i * .035, .48, -.69), (e * .16 + i * .042, .47, -.735), .014, .006), WHITE, .006) for i in (-1, 0, 1)]] for e in (-1, 1)]
    for i in range(15): a = i * 2.4; r = .175; y = .40 + .024 * i; P += [(limb((np.cos(a) * r * .7, y + .05, -.25 + np.sin(a) * r * .55), (np.cos(a) * r * 1.22, y - .07, -.27 + np.sin(a) * r * 1.05), .062, .022), GOLD2, .02)]
    P += [(ball((0, .68, -.31), .205, (1, 1, .85)), GOLD2), (ball((0, .70, -.40), .135, (1, 1, 1.05)), GOLD), (ball((0, .655, -.52), .075, (1.05, .8, 1.1)), GOLD), (ball((0, .685, -.60), .03, (1.3, .8, .8)), BLACK, .008), (ball((0, .605, -.51), .05, (1, .7, 1.1)), RED, .01), (ball((0, .575, -.50), .05, (1, .55, 1.1)), GOLD, .01)]
    P += [[(ball((e * .058, .745, -.515), .022), WHITE, .004), (ball((e * .060, .745, -.532), .013), BLACK, .0), (limb((e * .03, .775, -.525), (e * .095, .785, -.50), .016), GOLD2, .01), (ball((e * .125, .84, -.33), .05, (1, 1.1, .6)), GOLD)] for e in (-1, 1)]
    P += [(path([(0, -.02, .02), (.12, -.06, .06), (.22, .08, .06), (.20, .26, .05), (.27, .36, .03)], [.035, .03, .026, .024, .02]), GOLD), (ball((.275, .39, .03), .05, (.8, 1.2, .8)), GOLD2)]
    P += [(path([(-.09, .99, -.30), (0, 1.0, -.36), (.09, .99, -.30)], [.02, .02, .02]), GOLD, .0)] * 0
    carve('fig_lion', P, (-.45, -.62, -.85), (.45, 1.02, .22))
def barbara():
    P = [scroll(BLUE, GOLD)]
    P += [(cone((0, -.36, -.04), (0, .30, -.16), .20, .115), RED, .05)]
    for i in range(9): a = np.pi * (i / 8 - .5) * 1.5 - np.pi / 2; P += [(limb((np.cos(a) * .20, -.35, -.05 + np.sin(a) * .20), (np.cos(a) * .12, .22, -.155 + np.sin(a) * .11), .028, .012), RED if i % 2 else (.52, .07, .07), .02)]
    P += [(limb((0, .28, -.16), (0, .52, -.23), .115, .135), RED), [(ball((e * .062, .50, -.325), .062), RED) for e in (-1, 1)], (path([(-.12, .30, -.20), (0, .27, -.285), (.12, .30, -.20)], [.022] * 3), GOLD, .006)]
    P += [[(limb((e * .15, .60, -.22), (e * .20, .20, -.06), .075, .10), BLUE, .03), (limb((e * .20, .20, -.06), (e * .20, -.30, .02), .10, .07), BLUE, .04)] for e in (-1, 1)] + [(limb((0, .58, -.13), (0, -.25, .04), .15, .13), BLUE, .04)]
    P += [(limb((0, .60, -.25), (0, .70, -.27), .052, .048), SKIN), (ball((0, .80, -.30), .100, (.88, 1.12, .95)), SKIN, .02), (ball((0, .795, -.395), .017, (.8, 1.1, 1.2)), SKIN, .012), (limb((-.022, .752, -.388), (.022, .752, -.388), .009), RED, .0)]
    P += [[(ball((e * .036, .815, -.385), .015, (1.3, .8, .6)), WHITE, .0), (ball((e * .036, .815, -.394), .009), BLACK, .0), (limb((e * .018, .842, -.390), (e * .055, .842, -.378), .007), HAIR, .0)] for e in (-1, 1)]
    P += [(ball((0, .84, -.265), .118, (1, 1.05, .95)), HAIR, .015), [(path([(e * .085, .84, -.33), (e * .115, .68, -.29), (e * .13, .50, -.27), (e * .12, .40, -.29)], [.05, .05, .042, .02]), HAIR, .02) for e in (-1, 1)], (limb((0, .84, -.18), (0, .45, -.09), .095, .07), HAIR, .03)]
    P += [(ring((0, .915, -.28), .095, .020, 1), GOLD, .004), [(limb((np.cos(a) * .095, .92, -.28 + np.sin(a) * .095), (np.cos(a) * .112, .985, -.28 + np.sin(a) * .112), .018, .010), GOLD, .008) for a in np.arange(8) * np.pi / 4]]
    # the tower on her right hand, the palm of martyrdom in her left
    P += [(limb((.15, .54, -.24), (.255, .34, -.32), .058, .05), RED), (limb((.255, .34, -.32), (.24, .34, -.49), .046, .036), RED), (ball((.235, .35, -.53), .042, (1.3, .6, 1.2)), SKIN)]
    T = V(.24, .375, -.54); P += [(rod(T, T + V(0, .27, 0), .072), GOLD, .0), (rod(T + V(0, .25, 0), T + V(0, .30, 0), .092), GOLD, .0), (cone(T + V(0, .30, 0), T + V(0, .43, 0), .070, .006), RED, .0), [(box(T + V(np.cos(a) * .082, .315, np.sin(a) * .082), (.018, .022, .018), ry(-a)), GOLD, .0) for a in np.arange(6) * np.pi / 3], [(box(T + V(np.cos(a) * .072, .15, np.sin(a) * .072), (.012, .034, .014), ry(-a), .004), BLACK, .0) for a in (-np.pi / 2, -np.pi / 2 + .9, -np.pi / 2 - .9)], (rod(T + V(0, .02, 0), T + V(0, .045, 0), .080), GOLD2, .0)]
    P += [(limb((-.15, .54, -.24), (-.24, .34, -.30), .058, .05), RED), (limb((-.24, .34, -.30), (-.10, .33, -.42), .046, .036), RED), (ball((-.075, .335, -.44), .038), SKIN), (path([(-.06, .22, -.45), (-.08, .45, -.455), (-.14, .68, -.44)], [.012, .012, .008]), GREEN, .0), [(limb((-.085 - i * .011, .44 + i * .045, -.455), (-.085 - i * .011 + e * .075, .50 + i * .045, -.45), .014, .005), GREEN, .006) for i in range(5) for e in (-1, 1)]]
    carve('fig_barbara', P, (-.42, -.62, -.78), (.42, 1.03, .22))
def swan():
    P = [scroll(BLUE, GOLD), (ball((0, .02, -.14), .20, (.92, .95, 1.35), rx(-.55)), WHITE), (ball((0, .16, -.30), .165, (.95, 1, 1.05)), WHITE)]
    N = [(0, .20, -.36), (0, .38, -.50), (0, .60, -.54), (0, .80, -.49), (0, .95, -.50), (0, 1.0, -.60), (0, .965, -.68)]; P += [(path(N, [.125, .085, .064, .056, .056, .062, .058]), WHITE)]
    P += [(ball((0, .985, -.635), .072, (.85, .9, 1.15)), WHITE), (limb((0, .965, -.70), (0, .905, -.83), .040, .022), (.90, .45, .08), .008), (ball((0, .99, -.695), .030, (1, 1, .9)), BLACK, .004), [(limb((e * .032, .985, -.70), (e * .052, 1.0, -.65), .013, .012), BLACK, .003) for e in (-1, 1)], [(ball((e * .058, 1.005, -.645), .012), BLACK, .0) for e in (-1, 1)]]
    P += [(ring((0, .40, -.505), .092, .024, 1), GOLD, .004), [(limb((np.cos(a) * .09, .42, -.505 + np.sin(a) * .09), (np.cos(a) * .105, .475, -.51 + np.sin(a) * .105), .016, .008), GOLD, .006) for a in np.arange(8) * np.pi / 4]]
    for e in (-1, 1):
        for row, (n, col) in enumerate(((7, WHITE), (6, (.80, .82, .84)), (5, WHITE))):
            for i in range(n): u = i / (n - 1); a = V(e * (.15 + .02 * row), .20 - u * .10 + row * .035, -.28 + u * .16); b = V(e * (.24 + .05 * u - row * .015), .56 - u * .42 + row * .02 - row * .10, .10 + u * .10 - row * .10); P += [(limb(a, b, .040, .020), col, .010)]
        P += [(limb((e * .13, .12, -.36), (e * .19, .30, -.14), .075, .06), WHITE)]
    P += [[(limb((i * .035, .02, .02), (i * .075, .20, .15), .035, .018), WHITE, .012) for i in (-2, -1, 0, 1, 2)]]
    carve('fig_swan', P, (-.42, -.62, -.90), (.42, 1.12, .24))
def triton():
    SC = (.10, .34, .29); P = [(ball((0, -.44, .0), .10, (.75, 1, 1)), GOLD), (ring((0, -.44, .0), .085, .026, 0), GOLD2, .0)]
    tail = [(0, .16, -.17), (0, -.02, -.20), (.05, -.20, -.16), (.02, -.36, -.06), (-.10, -.44, -.06), (-.19, -.36, -.14), (-.20, -.20, -.20)]; P += [(path(tail, [.135, .14, .12, .095, .072, .05, .035]), GREEN)]
    for i in range(1, 5):
        a, b = V(*tail[i - 1]), V(*tail[i])
        for j in range(3): c = a + (b - a) * j / 3; P += [(ball(c + V(0, .0, -.055 + .012 * i), .115 - .014 * i, (1.05, .30, 1.0)), SC, .008)]
    P += [[(path([(-.20, -.20, -.20), (-.20 + e * .10, -.10, -.22), (-.20 + e * .16, .02, -.20)], [.034, .032, .008]), GOLD, .015) for e in (-1, 0, 1)]]
    P += [(limb((0, .16, -.17), (0, .44, -.25), .125, .155), SKIN), (ball((0, .47, -.27), .16, (1.15, .85, .85)), SKIN), [(ball((e * .072, .49, -.365), .068, (1.1, .8, .6)), SKIN, .02) for e in (-1, 1)], [(limb((e * .02, .20 + .07 * i, -.275 - .02 * i), (e * .06, .20 + .07 * i, -.27 - .02 * i), .030), SKIN, .015) for e in (-1, 1) for i in range(3)]]
    P += [(path([(-.13, .13, -.20), (0, .10, -.305), (.13, .13, -.20)], [.034] * 3), GOLD, .01), [(limb((i * .045, .12, -.29 + abs(i) * .012), (i * .055, -.03, -.31 + abs(i) * .02), .024, .010), GREEN, .006) for i in (-2, -1, 0, 1, 2)]]
    P += [(limb((0, .58, -.27), (0, .66, -.29), .068, .06), SKIN), (ball((0, .77, -.32), .105, (.9, 1.1, .97)), SKIN, .02), (ball((0, .80, -.28), .122, (1, 1, .95)), (.62, .66, .60), .012)]
    P += [[(path([(np.cos(a) * .09, .86, -.27 + np.sin(a) * .07), (np.cos(a) * .15, .74, -.25 + np.sin(a) * .09), (np.cos(a + .3) * .17, .60, -.22 + np.sin(a) * .09)], [.05, .042, .015]), (.62, .66, .60), .02) for a in (0, .5, 1.0, 1.57, 2.1, 2.6, 3.14)]]
    P += [[(path([(x, .73 - abs(x) * .3, -.405), (x * 1.3, .62, -.44), (x * 1.1, .52 + abs(x) * .8, -.45)], [.034, .032, .010]), (.70, .73, .67), .02) for x in (-.07, -.035, 0, .035, .07)]]
    P += [[(ball((e * .040, .80, -.408), .016, (1.2, .8, .7)), WHITE, .0), (ball((e * .040, .80, -.419), .009), BLACK, .0), (limb((e * .018, .832, -.412), (e * .066, .838, -.395), .011), (.62, .66, .60), .0)] for e in (-1, 1)] + [(ball((0, .772, -.425), .020, (.8, 1.2, 1)), SKIN, .01)]
    # the conch, in both hands
    P += [(limb((0, .735, -.44), (.03, .80, -.60), .022, .045), (.95, .80, .66), .004), (ball((.045, .835, -.67), .085, (1, 1, 1.1)), (.95, .80, .66), .01), (ball((.06, .87, -.735), .062, (1.2, 1.2, .5)), (.86, .45, .40), .0), [(limb((.045 + np.cos(a) * .06, .835 + np.sin(a) * .06, -.655), (.045 + np.cos(a) * .12, .835 + np.sin(a) * .12, -.64), .018, .006), (.95, .80, .66), .008) for a in np.arange(7) * .9]]
    P += [(limb((.18, .52, -.26), (.29, .52, -.42), .062, .052), SKIN), (limb((.29, .52, -.42), (.13, .75, -.60), .048, .036), SKIN), (ball((.115, .775, -.625), .042), SKIN), (limb((-.18, .52, -.26), (-.27, .50, -.42), .062, .052), SKIN), (limb((-.27, .50, -.42), (-.05, .74, -.565), .048, .036), SKIN), (ball((-.025, .76, -.58), .042), SKIN)]
    carve('fig_triton', P, (-.45, -.60, -.86), (.45, 1.02, .22))
def falcon():
    D = (.24, .27, .34); L = (.86, .82, .72); P = [scroll(RED, GOLD), (ball((0, -.06, -.16), .11, (1.3, .7, 1)), GOLD), (ball((0, .20, -.20), .175, (.92, 1.35, .95), rx(-.30)), L), (ball((0, .30, -.12), .17, (1.0, 1.25, .8), rx(-.30)), D)]
    P += [[(limb((x, .06 + .10 * i, -.335 - .012 * i + abs(x) * .3), (x, .03 + .10 * i, -.338 - .012 * i + abs(x) * .3), .020, .008), D, .003) for i in range(4) for x in ((-.07, 0, .07) if i % 2 else (-.035, .035))]]
    P += [(ball((0, .57, -.31), .118, (.95, 1, 1.05)), D), (ball((0, .53, -.355), .092, (.95, .85, .9)), L, .01), [(limb((e * .062, .555, -.385), (e * .072, .47, -.36), .026, .012), D, .006) for e in (-1, 1)]]
    P += [(path([(0, .565, -.41), (0, .565, -.475), (0, .525, -.505), (0, .485, -.495)], [.040, .032, .020, .006]), (.88, .66, .14), .006), (ball((0, .575, -.43), .030, (1.2, .6, .8)), (.95, .75, .2), .0), [[(ball((e * .067, .605, -.395), .026), (.95, .75, .2), .0), (ball((e * .076, .605, -.408), .016), BLACK, .0), (limb((e * .040, .645, -.42), (e * .095, .635, -.35), .016), D, .006)] for e in (-1, 1)]]
    for e in (-1, 1):                               # wings half open, thrown up and back
        S = V(e * .13, .40, -.18); W = V(e * .30, .74, -.02); P += [(limb(S, W, .070, .045), D), (limb(W, (e * .33, .93, .06), .045, .020), D)]
        for i in range(11): u = i / 10; a = S + (W - S) * min(1, u * 1.15 + .05) if u < .8 else W + V(e * .03, .19, .08) * (u - .8) / .2; b = a + V(e * (.03 + .05 * u), -.34 + .30 * u * u, .16 + .05 * u) * (1.0 + .15 * np.sin(u * 3)); n_ = V(e * .9, .1, -.35); mid = (a + b) / 2; d_ = b - a; L_ = np.linalg.norm(d_); y_ = d_ / L_; x_ = np.cross(y_, n_); x_ /= np.linalg.norm(x_); z_ = np.cross(x_, y_); P += [(ball(mid + n_ * .004 * i, L_ * .56, (.052 / (L_ * .56), 1, .017 / (L_ * .56)), np.stack([x_, y_, z_], 1)), D if i % 2 else (.33, .37, .45), .004)]
        for i in range(5): u = i / 4; a = S + (W - S) * u + V(0, .02, -.035); P += [(limb(a, a + V(e * .02, -.14, .05), .034, .014), (.46, .50, .56), .008)]
    P += [[(limb((x, .02, -.02), (x * 1.6, -.26, .10), .038, .022), D if i % 2 else (.33, .37, .45), .01) for i, x in enumerate((-.08, -.04, 0, .04, .08))]]
    P += [[(limb((e * .075, .06, -.24), (e * .080, -.03, -.27), .052, .030), L), [(path([(e * .080 + j * .028, -.03, -.28), (e * .080 + j * .042, -.05, -.345), (e * .080 + j * .044, -.10, -.355)], [.020, .017, .006]), (.90, .68, .16), .006) for j in (-1, 0, 1)]] for e in (-1, 1)]
    carve('fig_falcon', P, (-.55, -.62, -.62), (.55, 1.05, .30))


# ------------------------------------------------------------------ special equipment
def rope_ring(c, R, r, n=5, h=.05): return [(ring(V(*c) + V(0, i * h, 0), R - .01 * (i % 2), r), ROPE if i % 2 else (.62, .50, .32), .004) for i in range(n)]
def ram():                                       # at the waterline: the back open to the stem, three fins to the front
    P = [(cut(box((0, 0, -.10), (.17, .34, .45), None, .06), box((0, 0, .32), (.125, .29, .40), None, .02)), BRONZE, .02)]
    P += [(box((0, y, -.80), (.20 - abs(y) * .10, .030, .34), None, .012), BRONZE, .05) for y in (-.17, 0, .17)] + [(box((0, 0, -.76), (.040, .27, .36), None, .014), BRONZE, .04), (box((0, 0, -1.12), (.21, .045, .035), None, .014), (.80, .60, .28), .02), (box((0, 0, -1.12), (.042, .29, .035), None, .014), (.80, .60, .28), .02)]
    P += [[(box((e * .165, y, .10), (.022, .045, .42), None, .012), (.80, .60, .28), .01) for y in (-.24, .24)] for e in (-1, 1)] + [[(ball((e * .185, y, z), .022, (.6, 1, 1)), (.42, .26, .09), .0) for y in (-.24, .24) for z in (-.18, .05, .28, .44)] for e in (-1, 1)]
    P += [[(limb((e * .168, .0, -.16), (e * .176, .10, -.05), .030, .012), (.80, .60, .28), .008), (limb((e * .168, .0, -.16), (e * .176, -.10, -.05), .030, .012), (.80, .60, .28), .008), (limb((e * .168, .0, -.20), (e * .176, .0, .02), .034, .012), (.80, .60, .28), .008)] for e in (-1, 1)]
    carve('eq_ram', P, (-.28, -.44, -1.22), (.28, .44, .60), .011, .02, 8000)
def salvage():                                   # sheerlegs over the side, their windlass, and what goes down on the cables. x = outboard
    P = [[(limb((-.10, .04, e * .62), (.62, 2.35, e * .06), .062, .048), WOOD, .004) for e in (-1, 1)], (limb((.02, .42, -.52), (.02, .42, .52), .035), WOOD2, .0), (rod((.60, 2.26, -.17), (.60, 2.26, .17), .030), IRON, .0)]
    P += [[(ring((.615, 2.22 + i * .04, 0), .085, .018), ROPE, .0) for i in range(4)], [(box((.62, y, 0), (.06, .10, .045), None, .02), WOOD2, .0) for y in (2.0, 1.12)], [(ring((.62, y, 0), .055, .016, 2), IRON, .0) for y in (2.0, 1.12)]]
    P += [[(limb((.62 + e * .035, 1.95, 0), (.62 + e * .035, 1.17, 0), .011), ROPE, .0) for e in (-1, 1)], (limb((.60, 2.02, 0), (-.62, .47, 0), .013), ROPE, .0), (limb((.62, 1.05, 0), (.62, .86, 0), .016), IRON, .0)]
    P += [[(path([(.62, .88, 0), (.62 + np.cos(a) * .10, .70, np.sin(a) * .10), (.62 + np.cos(a) * .19, .76, np.sin(a) * .19), (.62 + np.cos(a) * .18, .85, np.sin(a) * .18)], [.024, .022, .018, .006]), IRON, .008) for a in np.arange(4) * np.pi / 2 + .4]]
    P += [[(box((-.62, .27, e * .44), (.09, .27, .045)), WOOD, .0), (box((-.62, .035, e * .44), (.26, .035, .055)), WOOD2, .0)] for e in (-1, 1)] + [(rod((-.62, .42, -.60), (-.62, .42, .60), .075), WOOD, .0), [(ring((-.62, .42, z), .088, .017, 2), ROPE, .0) for z in np.arange(-.22, .23, .034)], [(limb((-.62 + np.cos(a) * -.26, .42 + np.sin(a) * -.26, z), (-.62 + np.cos(a) * .26, .42 + np.sin(a) * .26, z), .018), WOOD2, .0) for a, z in ((.6, -.54), (2.17, -.54), (1.1, .54), (2.67, .54))]]
    P += [rope_ring((-.12, .035, .95), .20, .030, 5, .045), [(path([(-.10, .10, -.98), (-.10 + np.cos(a) * .13, .05, -.98 + np.sin(a) * .13), (-.10 + np.cos(a) * .22, .13, -.98 + np.sin(a) * .22)], [.022, .020, .007]), IRON, .008) for a in np.arange(4) * np.pi / 2 + .5], (limb((-.10, .08, -.98), (-.10, .34, -.98), .020), IRON, .006), (ring((-.10, .38, -.98), .042, .012, 2), IRON, .0)]
    carve('eq_salvage', P, (-.98, -.02, -1.28), (.90, 2.45, 1.24), .0165, .01, 9000, .06)
def iron_shot():
    r = .078; P = [(box((0, .035, 0), (.36, .035, .30)), WOOD2, .0), [(box((0, .11, e * .285), (.36, .06, .022)), WOOD, .0) for e in (-1, 1)], [(box((e * .345, .11, 0), (.022, .06, .30)), WOOD, .0) for e in (-1, 1)], [(box((e * .345, .11, f * .285), (.030, .066, .030)), IRON, .0) for e in (-1, 1) for f in (-1, 1)]]
    for l in range(4): n, m = 4 - l, 3 - l; P += [[(ball(((i - (n - 1) / 2) * r * 2.02, .07 + r + l * r * 1.45, (j - (m - 1) / 2) * r * 2.02), r), IRON if (i + j + l) % 3 else (.30, .24, .22), .0) for i in range(n) for j in range(max(m, 1))]]
    P += [(rod((.52, .0, .05), (.52, .30, .05), .13), WOOD, .0), (rod((.52, .06, .05), (.52, .09, .05), .137), IRON, .0), (rod((.52, .21, .05), (.52, .24, .05), .137), IRON, .0), [(ball((.52 + x, .30, .05 + z), .062), IRON, .0) for x, z in ((-.05, -.04), (.055, -.03), (0, .06))]]
    carve('eq_iron_shot', P, (-.42, -.02, -.36), (.72, .60, .36), .0115, 0, 6500)
def grapnels():
    P = [[(box((e * .46, .42, 0), (.035, .42, .035)), WOOD, .0), (box((e * .46, .03, 0), (.045, .03, .20)), WOOD2, .0)] for e in (-1, 1)] + [(box((0, .78, 0), (.50, .035, .045)), WOOD, .0), (box((0, .30, 0), (.48, .025, .03)), WOOD2, .0)]
    for x in (-.28, 0, .28):
        P += [(limb((x, .74, -.07), (x, .42, -.09), .017), IRON, .006), (ring((x, .755, -.055), .032, .010, 0), IRON, .0), [(path([(x, .43, -.09), (x + np.cos(a) * .085, .36, -.09 + np.sin(a) * .085), (x + np.cos(a) * .125, .46, -.09 + np.sin(a) * .125)], [.018, .016, .005]), IRON, .006) for a in np.arange(4) * np.pi / 2 + .78]]
        for i in range(7): P += [(ring((x + (.018 if i % 2 else 0), .72 - i * .052, .055 + .012 * i), .026, .0085, 2 if i % 2 else 0), IRON, .0)]
    P += [rope_ring((-.20, .03, .30), .17, .028, 4, .045), rope_ring((.22, .03, .30), .17, .028, 3, .045)]
    carve('eq_grapnels', P, (-.56, -.02, -.30), (.56, .86, .52), .0125, 0, 8000, .06)
def surgeon():
    IN = (.72, .62, .46); P = [(cut(box((0, .17, 0), (.38, .17, .22)), box((0, .26, 0), (.345, .20, .185), None, .004)), WOOD, .0), (box((0, .055, 0), (.34, .012, .18), None, .004), IN, .0), (box((0, .50, .275), (.38, .20, .035), rx(.25)), WOOD, .0), (box((0, .50, .245), (.335, .155, .012), rx(.25), .004), IN, .0), [(box((e * .36, .17, 0), (.030, .178, .228)), IRON, .0) for e in (-1, 1)], [(box((e * .36, .50, .275), (.030, .205, .042), rx(.25)), IRON, .0) for e in (-1, 1)]]
    P += [(box((-.10, .52, .205), (.17, .045, .008), rx(.25) @ rz(.10), .003), (.75, .77, .80), .0), (box((.12, .54, .20), (.055, .035, .018), rx(.25) @ rz(.10)), WOOD2, .0), (limb((-.24, .40, .20), (.05, .40, .215), .010, .016), (.75, .77, .80), .0), (limb((.10, .40, .215), (.26, .41, .215), .016, .020), WOOD2, .0), (box((.0, .175, -.06), (.004, .165, .15), None, .003), WOOD2, .0)]
    for i, (x, z, c) in enumerate(((-.26, -.10, (.20, .42, .28)), (-.16, -.10, (.55, .20, .12)), (-.06, -.11, (.72, .58, .25)), (-.26, .02, (.72, .58, .25)), (-.15, .03, (.25, .32, .50)))): P += [(rod((x, .07, z), (x, .235, z), .038), c, .0), (limb((x, .24, z), (x, .285, z), .018), c, .012), (rod((x, .29, z), (x, .315, z), .016), WOOD, .0)]
    P += [(rod((.14, .14, -.12), (.14, .22, .10), .055), WHITE, .0), (rod((.25, .14, -.10), (.25, .20, .12), .050), WHITE, .0), (box((0, .10, -.235), (.035, .045, .012)), (.75, .60, .2), .0), [(limb((x, .13, .13), (x, .33, .06), .010), IRON, .0) for x in (.08, .11, .30)], [(ball((x, .33, .06), .020, (1, .5, 1)), IRON, .0) for x in (.08, .11, .30)]]
    P += [(cut(rod((.56, 0, .0), (.56, .13, .0), .16), rod((.56, .05, .0), (.56, .30, .0), .135)), (.62, .42, .20), .0), (rod((.56, .06, 0), (.56, .075, 0), .134), (.72, .78, .80), .0)]
    carve('eq_surgeon', P, (-.44, -.02, -.30), (.76, .76, .42), .0112, 0, 7000, .06)
def hearth():
    P = [(box((0, .05, 0), (.56, .05, .42)), WOOD2, .0)]; rng = np.random.RandomState(4)
    for row in range(8):
        y = .135 + row * .068; o = (row % 2) * .085
        for x in np.arange(-.51 + o, .53, .17):
            for z in ((.36, -.36) if row < 2 else (.36,)): P += [(box((np.clip(x, -.47, .47), y, z), (.080, .030, .045), None, .008), tuple(V(*BRICK) * rng.uniform(.80, 1.15)), .0)]
        for z in np.arange(-.30 + o, .32, .17):
            for e in (-1, 1): P += [(box((e * .49, y, z), (.045, .030, .080), None, .008), tuple(V(*BRICK) * rng.uniform(.80, 1.15)), .0)]
    P += [(box((0, .36, .37), (.50, .30, .025)), (.45, .40, .34), .0), [(box((e * .50, .36, 0), (.025, .30, .38)), (.45, .40, .34), .0) for e in (-1, 1)], (box((0, .15, 0), (.46, .04, .34)), (.22, .20, .19), .0), [(limb((-.30 + i * .12, .21, -.16 + (i % 2) * .22), (-.12 + i * .12, .235, .10 - (i % 3) * .12), .034, .030), (.20, .12, .08), .0) for i in range(5)], [(limb((x, .22, z), (x + .02, .22 + h, z), .052, .006), (1.0, .55, .10) if i % 2 else (1.0, .78, .22), .015) for i, (x, z, h) in enumerate(((-.16, 0, .20), (0, .04, .26), (.13, -.02, .22), (.04, -.10, .16), (-.08, -.10, .18), (.22, .06, .14)))]]
    P += [[(limb((e * .49, .66, 0), (e * .49, .98, 0), .020), IRON, .0) for e in (-1, 1)], (limb((-.54, .96, 0), (.54, .96, 0), .018), IRON, .0), (cut(ball((0, .60, 0), .185, (1, .85, 1)), box((0, .80, 0), (.3, .10, .3))), IRON, .0), (ring((0, .70, 0), .160, .018), IRON, .0), (rod((0, .66, 0), (0, .685, 0), .150), (.62, .46, .22), .0), (path([(-.17, .70, 0), (-.10, .87, 0), (0, .93, 0), (.10, .87, 0), (.17, .70, 0)], [.009] * 5), IRON, .0)]
    P += [(limb((.36, .55, -.40), (.36, .30, -.46), .012), WOOD, .0)] * 0
    carve('eq_hearth', P, (-.62, -.02, -.48), (.62, 1.02, .48), .0128, 0, 9000, .05)
def nets_roll():                                 # (for its picture: ShipGear strings it along the rail of the ship herself)
    pass


ALL = dict(fig_lion=lion, fig_barbara=barbara, fig_swan=swan, fig_triton=triton, fig_falcon=falcon, eq_ram=ram, eq_salvage=salvage, eq_iron_shot=iron_shot, eq_grapnels=grapnels, eq_surgeon=surgeon, eq_hearth=hearth)
for n in (sys.argv[1:] or ALL): ALL[n]()
