"""Stage 2.39: the animals of the sea and the birds over it -> godot/assets/wildlife/<kind>.glb (scripts/wildlife.gd, shaders/wildlife.gdshader; where each is found: data/wildlife.json).
    python3 tools/wildlife/build_wildlife.py [kind ...]
Every one is a lofted body with lens-shaped fins or wings, painted in vertex colours: a few hundred triangles, one surface, no textures. They swim and fly in the vertex shader, which is told
through the UVs where a point belongs: u = how far along the body (0 nose, 1 tail), v = how far out along a wing, flipper or fluke-side from its root (metres / 10; 0 on the body).
Metres; x right, y up, -z ahead, as in the game; the origin is amidships at the water line of a surfaced animal, or a bird's breast."""
import bpy, math, os, sys
import numpy as np
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/wildlife')
C = lambda h: np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


class Mesh:
    def __init__(s): s.v = []; s.f = []; s.c = []; s.uv = []

    def body(s, st, col, L, seg=12, rings=18, y0=0.0, u=(0, 1), z0=0.0):
        """st: stations (t 0..1 from the nose, half width, top, bottom) -- top and bottom are heights over the axis; col(t, a, side): a 0 at the back .. 1 at the belly."""
        st = np.array(st, float); base = len(s.v)
        T = np.linspace(0, 1, rings) ** 1.0
        def q(k, t):                                             # (a smooth way through the stations)
            i = int(np.clip(np.searchsorted(st[:, 0], t) - 1, 0, len(st) - 2)); a, b = st[i, 0], st[i + 1, 0]; x = (t - a) / max(1e-6, b - a)
            p = lambda j: st[int(np.clip(j, 0, len(st) - 1)), k]
            m0 = (p(i + 1) - p(i - 1)) / 2; m1 = (p(i + 2) - p(i)) / 2
            return (2*x**3 - 3*x*x + 1) * p(i) + (x**3 - 2*x*x + x) * m0 + (3*x*x - 2*x**3) * p(i + 1) + (x**3 - x*x) * m1
        for t in T:
            w, up, dn = max(0.004 * L, q(1, t)), q(2, t), q(3, t); mid, h = (up + dn) / 2, max(0.004 * L, (up - dn) / 2)
            for k in range(seg):
                a = 2 * math.pi * k / seg
                s.v.append((w * math.sin(a), y0 + mid + h * math.cos(a), z0 + (t - 0.5) * L)); s.uv.append((u[0] + (u[1] - u[0]) * t, 0.0))
                s.c.append(col(t, (1 - math.cos(a)) / 2, math.sin(a)))
        n = len(T)
        for r in range(n - 1):
            for k in range(seg):
                a, b = base + r * seg + k, base + r * seg + (k + 1) % seg
                s.f.append((a, a + seg, b + seg, b))
        for r, flip in ((0, False), (n - 1, True)):
            i = len(s.v); ring = [base + r * seg + k for k in range(seg)]
            s.v.append(tuple(np.mean([s.v[j] for j in ring], 0))); s.uv.append((u[0] if r == 0 else u[1], 0.0)); s.c.append(s.c[ring[0]])
            for k in range(seg): s.f.append((i, ring[(k + 1) % seg], ring[k])[::-1 if flip else 1])

    def fin(s, secs, col, u=None, L=1.0, span=False, mirror=False, under=None):
        """secs: sections from root to tip: (middle x, y, z, chord, thickness, which way the thickness goes: 'y' for a wing, 'x' for a fin on the back). span: it flaps (v is set)."""
        for sg in ((1, -1) if mirror else (1,)):
            base = len(s.v); d = 0.0; prev = None
            for i, (x, y, z, c, th, ax) in enumerate(secs):
                if prev is not None: d += math.dist(prev, (x, y, z)) if not span else abs(x - prev[0])
                prev = (x, y, z)
                for k, (dz, t) in enumerate(((-0.5, 0), (-0.12, 0.5), (0.5, 0), (-0.12, -0.5))):
                    off = np.array([0, t * th, 0] if ax == 'y' else [t * th, 0, 0])
                    s.v.append((sg * (x + off[0]), y + off[1], z + dz * c)); s.uv.append((float(np.clip((z + dz * c) / L + 0.5, 0, 1)) if u is None else u, d / 10 if span else 0.0))
                    cc = col(i / (len(secs) - 1)); s.c.append(under(i / (len(secs) - 1)) if under and k == 3 else cc)
            for i in range(len(secs) - 1):
                for k in range(4):
                    a, b = base + i * 4 + k, base + i * 4 + (k + 1) % 4; q = (a, b, b + 4, a + 4)
                    up = secs[0][5] == 'y'
                    s.f.append(q if (sg == 1) == up else q[::-1])
            e = base + (len(secs) - 1) * 4; q = (e, e + 1, e + 2, e + 3)
            s.f.append(q if (sg == 1) == (secs[0][5] == 'y') else q[::-1])

    def ball(s, at, r, col, u, seg=6):
        base = len(s.v)
        for i in range(1, 4):
            for k in range(seg):
                a, b = math.pi * i / 4, 2 * math.pi * k / seg
                s.v.append((at[0] + r * math.sin(a) * math.cos(b), at[1] + r * math.cos(a), at[2] + r * math.sin(a) * math.sin(b))); s.uv.append((u, 0)); s.c.append(col)
        t = len(s.v); s.v += [(at[0], at[1] + r, at[2]), (at[0], at[1] - r, at[2])]; s.uv += [(u, 0)] * 2; s.c += [col] * 2
        for k in range(seg):
            n = (k + 1) % seg
            s.f += [(t, base + n, base + k), (t + 1, base + 2 * seg + k, base + 2 * seg + n)]
            for i in range(2): s.f.append((base + i * seg + k, base + i * seg + n, base + (i + 1) * seg + n, base + (i + 1) * seg + k))

    def eyes(s, x, y, z, r, u): [s.ball((sg * x, y, z), r, C('0b0b0d'), u) for sg in (1, -1)]

    def save(s, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        me = bpy.data.meshes.new(name); me.from_pydata([(x, -z, y) for x, y, z in s.v], [], s.f); me.validate(clean_customdata=False)
        bmu = me.uv_layers.new(name='UVMap'); ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
        for l in me.loops: bmu.data[l.index].uv = (s.uv[l.vertex_index][0], 1 - s.uv[l.vertex_index][1])
        for i, c in enumerate(s.c): ca.data[i].color = (*c, 1)
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        for p in me.polygons: p.use_smooth = True
        o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
        m = bpy.data.materials.new('Wildlife'); m.use_nodes = True; nt = m.node_tree
        at = nt.nodes.new('ShaderNodeVertexColor'); at.layer_name = 'Col'; nt.links.new(at.outputs[0], nt.nodes['Principled BSDF'].inputs['Base Color']); me.materials.append(m)
        os.makedirs(OUT, exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + '.glb'), export_format='GLB', export_yup=True, export_vertex_color='MATERIAL', export_animations=False)
        print('WILD %-14s %5d triangles' % (name, sum(len(f) - 2 for f in s.f)))


mix = lambda a, b, x: a + (b - a) * float(np.clip(x, 0, 1))
step = lambda x, a, b: float(np.clip((x - a) / (b - a), 0, 1))
def shade(back, belly, at=0.55, soft=0.1): return lambda t, a, sd: mix(C(back), C(belly), step(a, at - soft, at + soft))
flat = lambda h: (lambda i: C(h))

def spots(f, h, n=60, r=0.05, seed=1, only=lambda t, a: True):
    g = np.random.default_rng(seed); P = np.stack([g.random(n), g.random(n), np.where(g.random(n) < .5, -1, 1)], 1)
    def q(t, a, sd):
        if only(t, a) and (np.hypot(P[:, 0] - t, (P[:, 1] - a) * .4) < r).any(): return C(h)
        return f(t, a, sd)
    return q


# ------------------------------------------------------------------ whales and dolphins
def cetacean(L, w, h, col, head='beak', dorsal=None, flip=(0.13, 0.3), fluke=0.26, eye=0.17, st=None, fincol='30343a', fluke_under=None, sink=0.0, seg=12, rings=18, long_flipper=False):
    """w, h: half width and height at the thickest; dorsal: (t, height, chord) of L; flip: (span of L, where)."""
    m = Mesh()
    if st is None:
        nose = {'beak': [(0, .10, -.05, -.18), (.055, .16, .02, -.22), (.085, .42, .46, -.42), (.16, .74, .78, -.68)], 'blunt': [(0, .3, .1, -.35), (.04, .55, .5, -.6), (.12, .82, .82, -.86)]}[head]
        st = nose + [(.36, 1, 1, -1), (.55, .84, .86, -.84), (.75, .42, .52, -.42), (.9, .13, .24, -.17), (1, .035, .06, -.05)]
    m.body([(t, a * w, b * h - sink, c * h - sink) for t, a, b, c in st], col, L, seg, rings)
    f = flat(fincol)
    if dorsal:
        t, hh, ch = dorsal; z = (t - .5) * L; y = 0.82 * h - sink
        m.fin([(0, y - .06 * L * .3, z, ch * L * 1.15, .02 * L, 'x'), (0, y + hh * L * .55, z + ch * L * .28, ch * L * .62, .012 * L, 'x'), (0, y + hh * L, z + ch * L * .62, ch * L * .2, .004 * L, 'x')], f, L=L)
    sp, at = flip; z = (at - .5) * L; x = .8 * w; y = -.5 * h - sink
    k = 1 if not long_flipper else 1.9
    m.fin([(x, y, z, .075 * L * k ** .3, .02 * L, 'y'), (x + sp * L * .5 * k, y - .03 * L, z + .03 * L * k, .06 * L * k ** .3, .013 * L, 'y'), (x + sp * L * k, y - .07 * L, z + .075 * L * k, .022 * L, .005 * L, 'y')], f, L=L, u=at, span=True, mirror=True, under=flat('e4e6e2') if long_flipper else None)
    z = .5 * L - .015 * L; y = -sink
    m.fin([(0, y, z, .09 * L, .018 * L, 'y'), (fluke * L * .5, y, z + .02 * L, .075 * L, .012 * L, 'y'), (fluke * L, y, z + .055 * L, .02 * L, .004 * L, 'y')], f, L=L, u=1.0, mirror=True, under=fluke_under)
    if eye: m.eyes(.78 * w if head != 'beak' else .6 * w, -.18 * h - sink, (eye - .5) * L, max(.02, .006 * L), eye)
    return m

def dolphin_col(back, side, belly, stripe=None):
    def f(t, a, sd):
        c = mix(C(back), C(side), step(a, .28 + .10 * math.sin(t * 9), .4 + .10 * math.sin(t * 9))); c = mix(c, C(belly), step(a, .62, .74))
        if stripe and .16 < t < .5 and .32 < a < .6: c = C(stripe)
        return c
    return f

def orca_col(t, a, sd):
    if .11 < t < .19 and .2 < a < .42: return C('f3f3ef')                     # the patch behind the eye
    if a > .8 and t < .72: return C('f3f3ef')
    if .52 < t < .72 and a > .8 - (t - .52) * 1.7: return C('f3f3ef')
    if .42 < t < .5 and a < .12: return C('7d8288')
    return C('15171b')

def right_col(t, a, sd): return C('d9d6c8') if (a < .25 and (.02 < t < .06 or .1 < t < .14)) or (.05 < t < .1 and .55 < a < .7) else C('2a2c30')
def bowhead_col(t, a, sd): return C('ece9df') if t < .12 and a > .6 else C('23252a')
def hump_col(t, a, sd): return mix(C('2b3036'), C('cfd2d0'), step(a, .74, .86)) if t < .62 else C('2b3036')
def fin_col(t, a, sd): return mix(C('4a545c'), C('e2e4e0'), step(a, .6, .8))
gray_col = spots(lambda t, a, sd: C('6f7678'), 'c3c1b4', 90, .035, 4, lambda t, a: a < .7)
narwhal_col = spots(shade('b9bcb6', 'e9e8e2'), '4c4f50', 130, .028, 7, lambda t, a: a < .6)

big = lambda *a: list(a)
SPERM = big((0, .55, .72, -.25), (.03, .82, .98, -.5), (.16, .95, 1.08, -.72), (.3, .98, 1.02, -.9), (.42, 1, .98, -.98), (.6, .8, .86, -.82), (.78, .38, .52, -.4), (.92, .11, .2, -.13), (1, .03, .05, -.04))
RIGHT = big((0, .28, .15, -.2), (.05, .6, .55, -.75), (.14, .9, .8, -1), (.3, 1.05, .98, -1.05), (.5, .98, .98, -1), (.7, .5, .6, -.52), (.88, .14, .22, -.16), (1, .035, .06, -.05))
RORQ = big((0, .22, .02, -.12), (.05, .5, .16, -.42), (.15, .82, .5, -.95), (.28, 1, .86, -1.12), (.45, .98, 1, -.95), (.65, .62, .74, -.6), (.85, .18, .32, -.2), (1, .035, .06, -.05))
BELUGA = big((0, .2, .1, -.3), (.03, .42, .45, -.45), (.07, .62, .85, -.55), (.13, .66, .8, -.7), (.3, .98, .96, -1), (.5, .95, .95, -.95), (.72, .5, .56, -.5), (.9, .13, .2, -.15), (1, .035, .06, -.05))

def narwhal():
    m = cetacean(4.4, .5, .5, narwhal_col, st=BELUGA, dorsal=None, fincol='8e918d', fluke=.2, flip=(.09, .24), eye=.1)
    base = len(m.v); L = 4.4; n = 14                                                         # the tusk: a long left-handed screw
    for i in range(n):
        t = i / (n - 1); z = -.5 * L - 2.2 * t; r = .035 * (1 - .85 * t)
        for k in range(5):
            a = 2 * math.pi * k / 5 - t * 14; m.v.append((-.06 + r * math.cos(a), .0 + r * math.sin(a) + .1 * t, z + .12)); m.uv.append((0, 0)); m.c.append(C('efe6cf') if k % 2 else C('cbbd97'))
    for i in range(n - 1):
        for k in range(5): a, b = base + i * 5 + k, base + i * 5 + (k + 1) % 5; m.f.append((a, b, b + 5, a + 5))
    return m


# ------------------------------------------------------------------ fish and the like
def shark(L, back, belly, hammer=False, spot=False):
    m = Mesh(); w, h = .085 * L, .095 * L; col = shade(back, belly, .6, .07)
    if spot: col = spots(col, 'cfd6cf', 150, .016, 3, lambda t, a: a < .6)
    m.body([(0, .1 * w, .1 * h, -.1 * h), (.06, .6 * w, .5 * h, -.45 * h), (.18, .95 * w, .9 * h, -.8 * h), (.35, w, h, -.95 * h), (.6, .7 * w, .7 * h, -.6 * h), (.82, .26 * w, .3 * h, -.25 * h), (.94, .09 * w, .16 * h, -.1 * h), (1, .04 * w, .1 * h, -.04 * h)], col, L, 10, 16)
    f = flat(back); z = lambda t: (t - .5) * L
    m.fin([(0, .8 * h, z(.42), .13 * L, .014 * L, 'x'), (0, .8 * h + .06 * L, z(.46), .075 * L, .009 * L, 'x'), (0, .8 * h + .115 * L, z(.495), .02 * L, .003 * L, 'x')], f, L=L)
    m.fin([(0, .35 * h, z(.77), .04 * L, .006 * L, 'x'), (0, .35 * h + .03 * L, z(.79), .012 * L, .002 * L, 'x')], f, L=L)
    m.fin([(.7 * w, -.45 * h, z(.3), .11 * L, .014 * L, 'y'), (.7 * w + .1 * L, -.6 * h, z(.36), .06 * L, .008 * L, 'y'), (.7 * w + .19 * L, -.8 * h, z(.42), .018 * L, .003 * L, 'y')], f, L=L, mirror=True, under=flat(belly))
    m.fin([(0, 0, z(.965), .08 * L, .012 * L, 'x'), (0, .09 * L, z(1.01), .055 * L, .007 * L, 'x'), (0, .19 * L, z(1.07), .02 * L, .003 * L, 'x')], f, L=L, u=1.0)
    m.fin([(0, 0, z(.965), .07 * L, .01 * L, 'x'), (0, -.09 * L, z(1.0), .02 * L, .003 * L, 'x')], f, L=L, u=1.0)
    if hammer:
        m.fin([(0, .08 * h, z(.03), .075 * L, .03 * L, 'y'), (.075 * L, .08 * h, z(.035), .06 * L, .025 * L, 'y'), (.14 * L, .08 * h, z(.05), .045 * L, .02 * L, 'y')], f, L=L, u=.03, mirror=True, under=flat(belly)); m.eyes(.14 * L, .08 * h, z(.045), .009 * L, .04)
    else: m.eyes(.55 * w, .12 * h, z(.075), .008 * L, .07)
    return m

def fish(L, back, belly, h=.13, w=.07, tail=.13, high=0.0, seg=8, rings=9, band=None, fins=None, eyes=True):
    m = Mesh(); W, H = w * L, h * L
    def col(t, a, sd): return C(band) if band and .38 < a < .5 else mix(C(back), C(belly), step(a, .42, .56))
    m.body([(0, .1 * W, .1 * H, -.12 * H), (.12, .65 * W, .62 * H, -.6 * H), (.35, W, H, -H), (.6, .75 * W, .75 * H, -.75 * H), (.85, .18 * W, .22 * H, -.22 * H), (.93, .08 * W, .16 * H, -.16 * H)], col, L, seg, rings)
    f = flat(fins or back)
    for s in (1, -1): m.fin([(0, 0, .43 * L, .06 * L, .008 * L, 'x'), (0, s * tail * L, .5 * L, .03 * L, .003 * L, 'x')], f, L=L, u=1.0)
    m.fin([(0, .85 * H, -.1 * L, .16 * L, .008 * L, 'x'), (0, .85 * H + .07 * L, -.03 * L, .04 * L, .003 * L, 'x')], f, L=L)
    m.fin([(.6 * W, -.2 * H, -.2 * L, .08 * L, .008 * L, 'y'), (.6 * W + .1 * L, -.35 * H, -.13 * L, .02 * L, .003 * L, 'y')], f, L=L, mirror=True)
    if eyes: m.eyes(.5 * W, .15 * H, -.41 * L, .018 * L, .08)
    return m

def flying_fish():
    L = .42; m = fish(L, '1f4f8f', 'e8eef0', .1, .09, .11, fins='9fb8c8')
    m.fin([(.03, .01, -.09, .07, .006, 'y'), (.15, .02, -.03, .08, .004, 'y'), (.27, .02, .05, .03, .002, 'y')], flat('a8c6d8'), L=L, u=.35, span=True, mirror=True)
    m.fin([(.02, -.01, .07, .04, .004, 'y'), (.1, -.01, .11, .015, .002, 'y')], flat('a8c6d8'), L=L, u=.7, mirror=True); return m

def shoal(n, L, back, belly, R, D, seed, h=.13):
    """A piece of a shoal in one mesh: they all swim round its middle."""
    one = fish(L, back, belly, h, .06, .12, seg=5, rings=6, eyes=False); g = np.random.default_rng(seed); m = Mesh(); V = np.array(one.v)
    for i in range(n):
        r = R * math.sqrt(g.uniform(.12, 1)); a = g.uniform(0, 2 * math.pi); y = g.uniform(-D, 0); k = g.uniform(.8, 1.2); q = a + math.pi / 2 + g.normal(0, .12)
        c, s = math.cos(-q), math.sin(-q); P = V * k; X = P[:, 0] * c - P[:, 2] * s; Z = P[:, 0] * s + P[:, 2] * c
        # (swimming the way the piece turns: Godot's turn to the left, seen from above)
        b = len(m.v); m.v += [(x + r * math.cos(a), yy + y, z + r * math.sin(a)) for x, yy, z in zip(X, P[:, 1], Z)]; m.f += [tuple(b + j for j in f) for f in one.f]
        tone = g.uniform(.85, 1.15); m.c += [np.clip(cc * tone, 0, 1) for cc in one.c]; m.uv += one.uv
    return m

def manta():
    m = Mesh(); L = 2.6
    back = lambda t, a, sd: C('262a2f') if a < .55 else C('d8dcd9')
    m.body([(0, .3, .06, -.08), (.12, .5, .14, -.14), (.4, .62, .2, -.18), (.75, .3, .12, -.1), (1, .03, .03, -.03)], back, L, 10, 10)
    m.fin([(.42, 0, -.12, 1.75, .16, 'y'), (1.2, .02, -.05, 1.15, .1, 'y'), (2.0, .03, .2, .6, .05, 'y'), (2.7, .03, .55, .12, .01, 'y')], lambda i: mix(C('262a2f'), C('3a4046'), i), L=L, u=.4, span=True, mirror=True, under=flat('d8dcd9'))
    m.fin([(.33, -.02, -1.3, .3, .05, 'y'), (.38, -.05, -1.62, .1, .02, 'y')], flat('262a2f'), L=L, u=0, mirror=True)
    m.fin([(0, .02, 1.3, .1, .03, 'x'), (0, .02, 2.0, .06, .02, 'x'), (0, .02, 2.9, .03, .01, 'x')], flat('262a2f'), L=L, u=1.0); return m

def turtle():
    m = Mesh(); L = 1.1
    sh = spots(lambda t, a, sd: C('5a4a2a') if a < .52 else C('d8c98f'), '8a7440', 40, .05, 2, lambda t, a: a < .5)
    m.body([(0, .1, .06, -.04), (.12, .3, .17, -.09), (.45, .43, .27, -.12), (.8, .25, .15, -.09), (1, .04, .03, -.03)], sh, L, 12, 10)
    m.body([(0, .04, .03, -.04), (.4, .085, .075, -.07), (1, .06, .05, -.05)], lambda t, a, sd: C('7a6d3c') if a < .6 else C('d8c98f'), .34, 8, 6, .02, (0, .1), -.66); m.eyes(.075, .06, -.74, .015, .03)
    m.fin([(.26, 0, -.38, .2, .05, 'y'), (.55, -.01, -.3, .17, .035, 'y'), (.88, -.02, -.1, .06, .01, 'y')], flat('6b5e34'), L=L, u=.2, span=True, mirror=True)
    m.fin([(.2, 0, .42, .13, .04, 'y'), (.42, -.01, .56, .06, .015, 'y')], flat('6b5e34'), L=L, u=.8, mirror=True); return m

def sunfish():
    m = Mesh(); L = 1.9
    m.body([(0, .06, .05, -.1), (.1, .14, .36, -.36), (.4, .2, .72, -.72), (.75, .13, .68, -.68), (.95, .04, .55, -.55), (1, .02, .4, -.4)], lambda t, a, sd: mix(C('77848a'), C('c9cfcd'), step(a, .3, .9)), L, 12, 12)
    for s in (1, -1): m.fin([(0, s * .62, .42, .42, .05, 'x'), (0, s * 1.1, .55, .28, .03, 'x'), (0, s * 1.5, .68, .08, .01, 'x')], flat('66737a'), L=L, u=.95)
    m.fin([(.18, 0, -.2, .2, .03, 'y'), (.34, 0, -.1, .08, .01, 'y')], flat('66737a'), L=L, u=.4, mirror=True); m.eyes(.12, .12, -.76, .035, .1); return m


# ------------------------------------------------------------------ beasts that come up for air near the land
def seal(L, back, belly, w=.16, spot=None, tusks=False, snout=.0, flip='30302e', neck=0.0):
    """Upright in the water, as they hang there and look: only the head and shoulders are over it."""
    m = Mesh(); col = shade(back, belly, .62, .12)
    if spot: col = spots(col, spot, 90, .03, 5)
    W = w * L
    m.body([(0, .16 * W, .12 * W, -.16 * W), (.045, .36 * W, .34 * W, -.32 * W), (.1, .5 * W, .52 * W, -.42 * W), (.18, .55 * W, .6 * W, -.5 * W), (.36, .95 * W, .95 * W, -.95 * W), (.55, W, W, -W), (.8, .5 * W, .5 * W, -.5 * W), (1, .12 * W, .1 * W, -.1 * W)], col, L, 12, 16)
    z = lambda t: (t - .5) * L
    m.eyes(.36 * W, .3 * W, z(.075), .055 * W, .08); m.ball((0, .1 * W, z(-.002)), .1 * W, C('17130f'), 0)
    m.fin([(.7 * W, -.4 * W, z(.4), .13 * L, .03 * L, 'y'), (.7 * W + .1 * L, -.7 * W, z(.46), .09 * L, .02 * L, 'y'), (.7 * W + .19 * L, -W, z(.53), .03 * L, .006 * L, 'y')], flat(flip), L=L, u=.4, span=True, mirror=True)
    m.fin([(.05 * L, 0, z(.98), .1 * L, .015 * L, 'y'), (.11 * L, 0, z(1.05), .04 * L, .006 * L, 'y')], flat(flip), L=L, u=1.0, mirror=True)
    if tusks:
        for s in (1, -1): m.fin([(s * .16 * W, -.2 * W, z(.02), .09 * W, .07 * W, 'x'), (s * .2 * W, -.75 * W, z(.035), .06 * W, .05 * W, 'x'), (s * .19 * W, -1.25 * W, z(.07), .02 * W, .02 * W, 'x')], flat('efe7cf'), L=L, u=0)
    return m

def manatee(L=3.2, col='7b7a72', forked=False):
    m = Mesh(); W = .19 * L
    m.body([(0, .3 * W, .1 * W, -.45 * W), (.05, .45 * W, .35 * W, -.5 * W), (.15, .62 * W, .62 * W, -.6 * W), (.4, W, .95 * W, -.95 * W), (.65, .8 * W, .8 * W, -.75 * W), (.85, .36 * W, .3 * W, -.3 * W), (1, .2 * W, .06 * W, -.06 * W)], spots(shade(col, col), '8f9a86', 50, .05, 8, lambda t, a: a < .4), L, 12, 14)
    f = flat(col); z = .5 * L
    if forked: m.fin([(0, 0, z, .1 * L, .02 * L, 'y'), (.17 * L, 0, z + .06 * L, .03 * L, .006 * L, 'y')], f, L=L, u=1.0, mirror=True)
    else: m.fin([(0, 0, z + .03 * L, .2 * L, .025 * L, 'y'), (.07 * L, 0, z + .03 * L, .17 * L, .02 * L, 'y'), (.12 * L, 0, z + .02 * L, .07 * L, .008 * L, 'y')], f, L=L, u=1.0, mirror=True)
    m.fin([(.75 * W, -.5 * W, -.24 * L, .1 * L, .03 * L, 'y'), (.75 * W + .13 * L, -.7 * W, -.18 * L, .05 * L, .012 * L, 'y')], f, L=L, u=.25, span=True, mirror=True); m.eyes(.5 * W, .15 * W, -.4 * L, .008 * L, .1); return m

def otter():
    """On its back, as it floats."""
    m = Mesh(); L = 1.2; m.body([(0, .04, .06, -.03), (.08, .085, .1, -.07), (.17, .08, .09, -.08), (.4, .13, .1, -.13), (.65, .13, .1, -.12), (.8, .05, .05, -.05), (1, .02, .02, -.02)], lambda t, a, sd: C('c9b490') if t < .2 else mix(C('6e4e33'), C('3f2c1e'), step(a, .3, .6)), L, 10, 14)
    m.eyes(.05, .1, -.53, .012, .05); m.ball((0, .085, -.6), .022, C('15100c'), 0)
    m.fin([(.07, .1, -.22, .06, .03, 'y'), (.02, .15, -.27, .04, .02, 'y')], flat('5a3f2a'), L=L, u=.3, mirror=True); m.fin([(.08, .06, .22, .1, .03, 'y'), (.15, .1, .32, .05, .01, 'y')], flat('3a2a1e'), L=L, u=.7, mirror=True); return m


# ------------------------------------------------------------------ birds
def bird(L, span, back, belly, wing, tip, beak, head=None, chord=.3, beak_len=.12, beak_h=.03, tail=.18, fork=0.0, neck=.0, under=None, tipfrom=.8, body_w=.15, sweep=.25, wings=True, pouch=None, crown=None, feet=None, band=None, droop=0.0, fat=1.0):
    """L: from the bill to the end of the tail; span: over both wings; chord: of L."""
    m = Mesh(); B = L * (1 - beak_len); W = body_w * L * fat; S = span / 2
    def col(t, a, sd):
        c = mix(C(back), C(belly), step(a, .42, .56))
        if head is not None and t < .27: c = C(head)
        if crown is not None and t < .2 and a < .42: c = C(crown)
        if band is not None and .24 < t < .32: c = C(band)
        return c
    n = neck
    m.body([(0, .16 * W, .2 * W, -.1 * W), (.06, .42 * W, .52 * W, -.34 * W), (.14, .48 * W, .6 * W, -.42 * W), (.24, .5 * W * (1 - .45 * n), .52 * W * (1 - .4 * n), -.5 * W * (1 - .3 * n)), (.42, W, .85 * W, -W), (.6, .85 * W, .75 * W, -.82 * W), (.8, .3 * W, .42 * W, -.2 * W), (.9, .16 * W, .3 * W, -.0 * W)], col, B, 9, 14, z0=beak_len * L / 2)
    z0 = -L / 2
    m.fin([(0, .06 * W, z0 + beak_len * L * 1.05, .001, beak_h * L * 1.2, 'y'), (0, .06 * W, z0 + beak_len * L * .9, .001, beak_h * L, 'y')], flat(beak), L=L, u=0)
    base = len(m.v)                                                                                    # the bill
    for i, (t, r) in enumerate(((1.1, 1), (.55, .72), (.12, .42 if droop else .3), (0, .1))):
        for k in range(6):
            a = 2 * math.pi * k / 6; m.v.append((beak_h * L * .55 * r * math.sin(a), .05 * W + beak_h * L * r * math.cos(a) - droop * L * (1 - t) ** 2, z0 + beak_len * L * t)); m.uv.append((0, 0)); m.c.append(C(pouch) if pouch and math.cos(a) < 0 and t > .1 else C(beak))
    for i in range(3):
        for k in range(6): a, b = base + i * 6 + k, base + i * 6 + (k + 1) % 6; m.f.append((a, b, b + 6, a + 6))
    m.eyes(.4 * W, .22 * W, z0 + (beak_len + .075) * L, .016 * L, .08)
    zt = L / 2                                                                                        # the tail
    if fork: m.fin([(.01 * L, .25 * W, zt - tail * L, .12 * L, .012 * L, 'y'), (.05 * L, .25 * W, zt - tail * L * .4, .09 * L, .008 * L, 'y'), ((.05 + fork) * L, .25 * W, zt + fork * L, .025 * L, .003 * L, 'y')], flat(back if head is None else belly if belly != back else back), L=L, u=1.0, mirror=True)
    else: m.fin([(0, .2 * W, zt - tail * L * .5, tail * L, .014 * L, 'y'), (.05 * L, .2 * W, zt - tail * L * .45, tail * L * .85, .008 * L, 'y'), (.085 * L, .2 * W, zt - tail * L * .4, tail * L * .5, .003 * L, 'y')], flat(belly if head else back), L=L, u=1.0, mirror=True)
    if feet: m.fin([(.25 * W, -.6 * W, zt - .22 * L, .09 * L, .01 * L, 'y'), (.5 * W, -.62 * W, zt - .2 * L, .07 * L, .006 * L, 'y')], flat(feet), L=L, u=.9, mirror=True)
    if wings:
        c = chord * L; zr = -.06 * L; w = lambda i: C(tip) if i >= tipfrom else C(wing)
        secs = [(.55 * W, .3 * W, zr, c, .05 * c + .02 * L, 'y'), (S * .22, .36 * W, zr - .10 * c, c * .97, .07 * c, 'y'), (S * .45, .38 * W, zr - .16 * c, c * .82, .05 * c, 'y'), (S * .64, .36 * W, zr - .05 * c + sweep * c * .2, c * .66, .04 * c, 'y'), (S * .82, .33 * W, zr + sweep * c * .75, c * .46, .03 * c, 'y'), (S, .3 * W, zr + sweep * c * 1.7, c * .12, .008 * c, 'y')]
        m.fin(secs, w, L=L, u=.45, span=True, mirror=True, under=(lambda i: C(tip) if i >= tipfrom else C(under or belly)))
    else:                                                                                                                       # folded along the sides
        m.fin([(.75 * W, .3 * W, .02 * L, .34 * L, .06 * L, 'x'), (.92 * W, .0 * W, .08 * L, .42 * L, .05 * L, 'x'), (.7 * W, -.35 * W, .1 * L, .25 * L, .02 * L, 'x')], flat(wing), L=L, u=.45, mirror=True)
    return m

def penguin(L, back='22262c', belly='f1f0ea', face='22262c', beak='2a2320', mark=None, h=1.0):
    m = bird(L, L * .8, back, belly, back, back, beak, head=face, chord=.16, beak_len=.1, beak_h=.022, tail=.08, body_w=.17, sweep=.9, crown=mark, wings=True, tipfrom=2, under=belly, feet='c9803a' if beak != '2a2320' else '2a2320'); return m


K = {
    'dolphin': lambda: cetacean(2.2, .23, .25, dolphin_col('2c3440', '8d969b', 'eceae2', 'd8c48e'), dorsal=(.44, .1, .13), fincol='2c3440', sink=.05),
    'bottlenose': lambda: cetacean(2.9, .32, .34, dolphin_col('5a646c', '7f8990', 'd2d3ce'), dorsal=(.44, .095, .13), fincol='545e66', sink=.05),
    'spinner': lambda: cetacean(2.0, .19, .21, dolphin_col('39424c', '8a9196', 'f0eeea'), dorsal=(.45, .12, .11), fincol='39424c', sink=.05),
    'porpoise': lambda: cetacean(1.6, .21, .22, dolphin_col('33373c', '6e7376', 'dcdad2'), head='blunt', dorsal=(.52, .065, .15), fincol='33373c', sink=.05, flip=(.1, .28)),
    'orca': lambda: cetacean(6.8, .85, .9, orca_col, head='blunt', dorsal=(.4, .2, .13), fincol='15171b', sink=.2, flip=(.16, .27), fluke_under=flat('f3f3ef')),
    'pilot_whale': lambda: cetacean(5.2, .55, .62, dolphin_col('1e2023', '1e2023', '55585a'), head='blunt', dorsal=(.33, .075, .22), fincol='1e2023', sink=.15, flip=(.18, .25)),
    'sperm_whale': lambda: cetacean(14.5, 1.35, 1.5, spots(shade('4a4c50', '6d6f70', .8), '6d6f70', 40, .03, 9), st=SPERM, dorsal=(.66, .025, .1), fincol='434549', sink=.7, flip=(.075, .36), fluke=.17, eye=.24, seg=14, rings=22),
    'humpback': lambda: cetacean(13.5, 1.45, 1.35, hump_col, st=RORQ, dorsal=(.62, .035, .1), fincol='2b3036', sink=.6, flip=(.15, .28), fluke=.18, eye=.17, long_flipper=True, seg=14, rings=22, fluke_under=flat('dfe1de')),
    'fin_whale': lambda: cetacean(20, 1.45, 1.55, fin_col, st=RORQ, dorsal=(.72, .032, .06), fincol='46505a', sink=.8, flip=(.07, .27), fluke=.13, eye=.15, seg=14, rings=24),
    'blue_whale': lambda: cetacean(25, 1.85, 1.95, spots(shade('6a8296', '93a5b0', .7), '8499a8', 140, .02, 6), st=RORQ, dorsal=(.78, .012, .04), fincol='5d7487', sink=1.0, flip=(.075, .27), fluke=.13, eye=.15, seg=14, rings=24),
    'right_whale': lambda: cetacean(14.5, 1.75, 1.75, right_col, st=RIGHT, fincol='26282c', sink=.8, flip=(.1, .3), fluke=.2, eye=.16, seg=14, rings=22),
    'bowhead': lambda: cetacean(15.5, 1.9, 1.9, bowhead_col, st=RIGHT, fincol='23252a', sink=.9, flip=(.1, .33), fluke=.2, eye=.2, seg=14, rings=22),
    'gray_whale': lambda: cetacean(12.5, 1.3, 1.3, gray_col, st=RIGHT, dorsal=(.7, .012, .05), fincol='656c6e', sink=.6, flip=(.1, .28), fluke=.17, eye=.17, seg=14, rings=22),
    'beluga': lambda: cetacean(4.3, .5, .5, shade('efefea', 'fbfaf6'), st=BELUGA, fincol='e6e6e0', sink=.15, flip=(.08, .24), fluke=.17, eye=.09),
    'narwhal': narwhal,
    'blue_shark': lambda: shark(3.0, '2f557c', 'e6eaea'), 'white_shark': lambda: shark(4.4, '6a7076', 'eceae6'), 'hammerhead': lambda: shark(3.6, '7c7a6c', 'e6e3d8', True), 'whale_shark': lambda: shark(9.0, '4a5a63', 'dfe3df', spot=True), 'basking_shark': lambda: shark(7.5, '5c5a54', '8c8a80'),
    'tuna': lambda: fish(2.1, '1d3a5c', 'cdd6da', .13, .1, .17, band='e2c44c', fins='d0a93c'), 'dorado': lambda: fish(1.2, '2f8f8a', 'e3cf4a', .15, .06, .16, fins='2b6fa8'), 'salmon': lambda: fish(.8, '4d6a74', 'd9dedd', .13, .07, .12), 'flying_fish': flying_fish,
    'shoal_silver': lambda: shoal(60, .52, '4c7885', 'e2ecee', 5.0, .8, 11), 'shoal_dark': lambda: shoal(46, .66, '25403c', 'c4d0be', 5.5, 1.0, 12, .16), 'shoal_reef': lambda: shoal(40, .38, 'd9a62e', 'f2e2a0', 4.5, 1.0, 13, .22),
    'manta': manta, 'turtle': turtle, 'sunfish': sunfish,
    'harbour_seal': lambda: seal(1.6, '8a8578', 'c9c4b4', spot='4c4840'), 'monk_seal': lambda: seal(2.3, '5a4a3e', 'b0a08a'), 'harp_seal': lambda: seal(1.7, 'c9c9c2', 'dcdcd6', spot='3a3a3a'), 'sea_lion': lambda: seal(2.2, '5e4230', '7a5a42', w=.13), 'fur_seal': lambda: seal(1.8, '4a3f38', '6d6052', w=.13), 'walrus': lambda: seal(3.1, '9a6f56', 'b58a70', w=.21, tusks=True, flip='7a5442'),
    'manatee': manatee, 'dugong': lambda: manatee(2.8, '8a7f70', True), 'sea_cow': lambda: manatee(7.5, '4a3a2c', True), 'otter': otter,
    'gull': lambda: bird(.62, 1.45, 'a9b2b8', 'f7f7f4', 'a4adb4', '1d1f22', 'e0b23a', head='f7f7f4', under='f0f0ec'), 'tern': lambda: bird(.42, .95, 'c3cbd0', 'f7f7f4', 'c6cdd2', '6a7076', 'd8432c', head='f7f7f4', crown='17181b', chord=.26, fork=.09, sweep=.5, body_w=.12, tipfrom=.95),
    'gannet': lambda: bird(.98, 1.85, 'f8f7f2', 'f8f7f2', 'f8f7f2', '191a1d', '9fb2bd', head='ecd9a0', chord=.21, beak_len=.13, beak_h=.028, sweep=.4, body_w=.12, tipfrom=.75), 'booby': lambda: bird(.76, 1.55, '5a4636', 'f5f3ec', '54402f', '3c2d22', 'c9c08a', head='5a4636', chord=.22, beak_len=.14, body_w=.12, under='e9e4d6', sweep=.4),
    'albatross': lambda: bird(1.15, 3.2, 'f5f4ef', 'f8f7f3', '3a3d41', '1b1c1f', 'e6b7a4', head='f8f7f3', chord=.17, beak_len=.14, beak_h=.03, under='f2f1ec', body_w=.13, tail=.12, tipfrom=.95), 'petrel': lambda: bird(.28, .62, '26262a', '2e2e32', '2a2a2e', '1f1f22', '15151a', chord=.3, body_w=.15), 'shearwater': lambda: bird(.48, 1.15, '4a4038', 'f0eee8', '4a4038', '2f2822', 'a89a5a', chord=.22, body_w=.13, sweep=.35),
    'frigatebird': lambda: bird(.98, 2.25, '1a1a1f', '1c1c21', '1b1b20', '141418', '8a8f92', chord=.24, beak_len=.13, droop=.03, fork=.17, sweep=.7, body_w=.095, pouch='c23a2c'), 'tropicbird': lambda: bird(.5, 1.0, 'f8f8f6', 'fbfbf9', 'f6f6f4', '1c1c1f', 'd8512f', chord=.27, fork=.4, body_w=.13),
    'pelican': lambda: bird(1.35, 2.3, '8a7f72', '6b6058', '7d7268', '2f2a26', 'b99a62', head='efe6c8', chord=.27, beak_len=.25, beak_h=.028, pouch='6e5a48', body_w=.13, neck=.3), 'cormorant': lambda: bird(.88, 1.4, '20242a', '23272d', '242a30', '191c20', 'c9a23c', chord=.23, beak_len=.09, neck=.9, body_w=.1, tail=.2), 'fish_eagle': lambda: bird(.85, 2.1, '4a3324', '4a3324', '3f2b1e', '231812', 'e2b83c', head='f4f1e8', chord=.36, sweep=.05, body_w=.15, beak_len=.07, beak_h=.035, droop=.03),
    'puffin': lambda: bird(.32, .6, '1b1d21', 'f6f5f0', '1f2126', '17181b', 'e2652a', head='e9e6de', crown='1b1d21', chord=.26, beak_len=.13, beak_h=.075, tail=.08, body_w=.21, feet='e2652a'), 'puffin_sit': lambda: bird(.32, .6, '1b1d21', 'f6f5f0', '1f2126', '17181b', 'e2652a', head='e9e6de', crown='1b1d21', beak_len=.13, beak_h=.075, tail=.08, body_w=.23, wings=False),
    'gull_sit': lambda: bird(.62, 1.4, 'a9b2b8', 'f7f7f4', 'a4adb4', '1d1f22', 'e0b23a', head='f7f7f4', wings=False, body_w=.17), 'great_auk': lambda: bird(.8, .5, '17181b', 'f5f4ee', '17181b', '17181b', '1c1c1f', head='17181b', beak_len=.13, beak_h=.045, tail=.06, body_w=.2, wings=False), 'eider': lambda: bird(.6, 1.0, 'f4f2ea', '1a1b1e', '1a1b1e', '1a1b1e', 'b9b08a', head='f4f2ea', crown='17181b', wings=False, body_w=.2, beak_h=.03),
    'penguin': lambda: penguin(.7), 'king_penguin': lambda: penguin(.92, '4a5560', 'f3f1e8', '1c1e22', 'd88a3a', mark='1c1e22'),
}
want = sys.argv[1:] or K.keys()
for k in want: K[k]().save(k)
