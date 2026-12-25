"""Stage 2.19: pictures for the encyclopedia: every trade good (good_<id>.webp), side arms (arm_<id>), what ships are built of (mat_<id>) and a few subjects (topic_<id>)
-> godot/assets/encyclopedia/. Modelled and lit as the captain's belongings are (build_icons.py).
    python tools/items/build_goods.py [good_pepper ...]        (needs bpy, numpy, Pillow)
"""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_icons as B
from build_icons import ball, mat, tube
from PIL import Image
OUT = os.path.join(B.ROOT, 'tools/encyclopedia/new'); B.PX = 240; P = math.pi
R = random.Random(1502)
HEMP, OAK, IRON, CLAY = ('b79f72', 'a08a5e'), ('8a6034', '6d4826'), ('4a4744', '6a4a38'), ('b0633a', '8e4c2c')
def lathe(pts, *a, **k):
    if len(pts) == 2 and pts[0][1] == pts[1][1]: pts = pts + [(pts[1][0], pts[1][1] + .006), (0, pts[1][1] + .008)]          # (a flat round, as of water in a pail, needs a little thickness)
    return B.lathe(pts, *a, **k)
def box(sx, sy, sz, m, at=(0, 0, 0), rot=(0, 0, 0), bev=.04): return B.box(sx, sy, sz, m, at, rot, min(bev, min(sx, sy, sz) * .42))
def M(c, r=.8, b=.3, s=8, metal=0.0, **k): return mat(c, r, b, s, None, metal, **k) if isinstance(c, str) else mat(c[0], r, b, s, c[1], metal)


# ------------------------------------------------------------------ what things come in
def heap(n, r, m, R0=.7, z=.8, sc=(1, 1, 1), rough=.05, top=.45):
    """A mound of n small things of size r on a round of R0."""
    for i in range(n):
        q = math.sqrt((i + .5) / n); a = i * 2.39996; ball(r, m[i % len(m)] if isinstance(m, list) else m, (R0 * q * math.cos(a), R0 * q * math.sin(a), z + top * (1 - q * q) + R.uniform(-.03, .03)), sc, rough, i, (R.random() * 3, R.random() * 3, R.random() * 6))
def sack(fill, grain=0, r=.07, sc=(1, 1, 1), bag=HEMP):
    """An open sack: filled with powder (grain 0) or so many grains."""
    b = M(bag, .95, .5, 18); lathe([(0, 0), (.75, 0), (.95, .15), (1.0, .55), (.92, .95), (.84, 1.12)], b)
    tube([(.90 * math.cos(i * math.tau / 40), .90 * math.sin(i * math.tau / 40), 1.10 + .03 * math.sin(i * 1.7)) for i in range(41)], .10, b, 10)
    m = M(fill, .9, .5, 14) if not isinstance(fill, list) else [M(f, .7, .2, 14) for f in fill]
    ball(.82, m[0] if isinstance(m, list) else m, (0, 0, 1.02), (1, 1, .42), .05, 3)
    if grain: heap(grain, r, m, .78, 1.06, sc, .06, .32)
def cask(at=(0, 0, 0), k=1.0, rot=(0, 0, 0), open_=False, wood=OAK):
    p = [(0, 0), (.62, 0), (.74, .35), (.78, .7), (.74, 1.05), (.62, 1.4)] + ([(.55, 1.4), (.55, 1.2), (0, 1.2)] if open_ else [(.58, 1.4), (.58, 1.34), (0, 1.34)])
    o = lathe([(r * k, z * k) for r, z in p], M(wood, .75, .35, 4), at, rot)
    for z, r in ((.14, .675), (.42, .76), (.98, .76), (1.26, .675)): lathe([(r * k, (z - .05) * k), ((r + .025) * k, (z - .05) * k), ((r + .025) * k, (z + .05) * k), (r * k, (z + .05) * k)], M(IRON, .6, .3, 8, .5), at, rot)
    return o
def tub(m, n=0, r=.07, sc=(1, 1, 1), mound=True):
    cask(open_=True)
    if mound: ball(.56, m if not isinstance(m, list) else m[0], (0, 0, 1.24), (1, 1, .42), .07, 5)
    if n: heap(n, r, m, .5, 1.34, sc, .05, .16)
def bale(c, w=1.5, d=1.0, h=.9, rope=HEMP, rough=.04, at=(0, 0, 0)):
    box(w, d, h, M(c, .95, .7, 9), (at[0], at[1], at[2] + h / 2), bev=.16)
    for x in (-.3, .3): X = at[0] + x * w; tube([(X, at[1] + y * (d / 2 + .02), at[2] + z) for y, z in ((-1, .06), (-1, h - .06), (-.8, h + .02), (.8, h + .02), (1, h - .06), (1, .06))], .035, M(rope, .9), 8)
def roll(c, at, L=1.7, r=.24, end='e8dcc0'):
    m = M(c, .85, .25, 24); lathe([(0, 0), (r, 0), (r, L), (0, L)], m, (at[0] - L / 2, at[1], at[2] + r), (0, P / 2, 0)); x = at[0] + L / 2 + .004
    tube([(x, at[1] + r * t * math.cos(t * 16), at[2] + r + r * t * math.sin(t * 16)) for t in [i / 50 * .95 for i in range(4, 51)]], .008, M('3a2a20', 1), 5)
def rolls(cs): roll(cs[0], (0, -.30, 0)); roll(cs[1 % len(cs)], (0.05, .30, 0)); roll(cs[2 % len(cs)], (-.02, 0, .42))
def folded(cs):
    for i, c in enumerate(cs): box(1.5 - .04 * i, 1.0, .17, M(c, .9, .3, 26), (.02 * (i % 2), 0, .09 + i * .175), (0, 0, .05 * (-1) ** i), .07)
def ingots(c, metal=.8, n=6, rough=.4, s=(1.1, .36, .24)):
    m = M(c, rough, .15, 10, metal)
    for i, (x, y, z) in enumerate([(0, -.42, 0), (0, 0, 0), (0, .42, 0), (.04, -.2, .25), (-.03, .22, .25), (0, 0, .5)][:n]): box(*s, m, (x, y, z + s[2] / 2), (0, 0, R.uniform(-.06, .06)), .05)
def sticks(cs, n, r, L, spread=.55, tie=True, rough=.4):
    ms = [M(c, .9, rough, 7) for c in cs]
    for i in range(n):
        q = math.sqrt((i + .5) / n) * spread; a = i * 2.4; x = q * math.cos(a); z = spread + q * math.sin(a); l = L * R.uniform(.9, 1.06); tube([(-l / 2, x, z), (0, x + R.uniform(-.02, .02), z + R.uniform(-.02, .02)), (l / 2, x, z)], r * R.uniform(.85, 1.1), ms[i % len(ms)], 10)
    if tie:
        for X in (-.28 * L, .28 * L): tube([(X, (spread + r * 1.2) * math.cos(t), spread + (spread + r * 1.2) * math.sin(t)) for t in [i * math.tau / 30 for i in range(31)]], .035, M(HEMP, .9), 8)
def lumps(cs, n, r, rough=.35, glassy=0, R0=.75, metal=0, rgh=.7):
    ms = [mat(c, rgh, .3, 7, None, metal, glassy) for c in cs]
    heap(n, r, ms, R0, r * .8, (1, .9, .8), rough, .5)
def basket(c='b08a4c', r=1.0, h=.45):
    m = M((c, '8a6a34'), .9, .6, 22); lathe([(0, 0), (r * .8, 0), (r, h), (r * .93, h), (r * .75, .08), (0, .08)], m)
    for i in range(4): z = .06 + i * h / 4; q = r * (.8 + .2 * z / h) + .01; tube([(q * math.cos(t), q * math.sin(t), z + .015 * math.sin(t * 24)) for t in [j * math.tau / 96 for j in range(97)]], .045, m, 6)
def jar(c, k=1.0, at=(0, 0, 0), stopper='6a4a30', prof=None):
    p = prof or [(0, 0), (.42, 0), (.72, .35), (.80, .75), (.66, 1.15), (.34, 1.38), (.32, 1.52), (.40, 1.60), (.34, 1.60), (.27, 1.5), (0, 1.5)]
    lathe([(r * k, z * k) for r, z in p], M(c, .5, .12, 5), at)
    if stopper: ball(.31 * k, M(stopper, .95, .4), (at[0], at[1], at[2] + 1.56 * k), (1, 1, .5))
def coil(c, r=.09, turns=5, R0=.75, layers=3):
    m = M(c, .9, .6, 30); pts = []
    for l in range(layers):
        for i in range(turns * 0 + 48): a = i * math.tau / 48; pts.append(((R0 - .02 * l) * math.cos(a), (R0 - .02 * l) * math.sin(a), r + (l + i / 48) * r * 1.9))
    tube(pts, r, m, 10)
    for q in range(1, 4): tube([((R0 - q * r * 1.9) * math.cos(a), (R0 - q * r * 1.9) * math.sin(a), r + .01) for a in [i * math.tau / 40 for i in range(41)]], r, m, 10)
    tube([(R0, 0, r + layers * r * 1.9), (R0 + .25, -.45, .3), (R0 + .05, -.95, r)], r, m, 10)
def leaf(at, L, W, m, rot=(0, 0, 0), bend=.2, n=14):
    import bmesh
    bm = bmesh.new(); A = []
    for i in range(n + 1):
        t = i / n; w = W * math.sin(P * min(1, t * .96 + .02)) ** .7; z = bend * math.sin(P * t); A.append([bm.verts.new((L * (t - .5), s * w, z + abs(s) * W * .25)) for s in (-1, 0, 1)])
    for p, q in zip(A, A[1:]): [bm.faces.new((p[j], q[j], q[j + 1], p[j + 1])) for j in (0, 1)]
    o = B.obj(bm, m, at, rot); s = o.modifiers.new('s', 'SOLIDIFY'); s.thickness = .025; return o
def feather(at, L, c, tip, rot):
    leaf(at, L, L * .11, M((c, tip), .6, .3, 3), rot, .06); o = tube([(-L * .72, 0, 0), (0, 0, .07), (L * .45, 0, .03)], .02, M('e8e0cc', .5), 6); o.location = at; o.rotation_euler = rot
def cloth_heap(c): [box(1.3, .9, .14, M(c, .95, .5, 20), (0, 0, .07 + i * .15), (0, 0, R.uniform(-.1, .1)), .06) for i in range(4)]
def necklace(ms, r, bead, z=.1, at=(0, 0), n=26, sc=(1, 1, 1)): [ball(bead, ms[i % len(ms)], (at[0] + r * math.cos(i * math.tau / n), at[1] + r * .8 * math.sin(i * math.tau / n), z), sc, 0, 0, (0, 0, i * math.tau / n)) for i in range(n)]


# ------------------------------------------------------------------ the goods
def food(): cask((-.55, .25, 0), .9); lathe([(0, 0), (.36, 0), (.36, .1), (0, .1)], M(('c9a060', 'dfbf84'), .9), (.55, -.45, 0)); lathe([(0, 0), (.36, 0), (.36, .1), (0, .1)], M(('c9a060', 'dfbf84'), .9), (.62, -.38, .11)); ball(.42, M(('8e2f22', 'c98a70'), .5), (.6, .45, .3), (1.3, .8, .75), .1); tube([(1.0, .45, .32), (1.35, .45, .38)], .08, M('efe6d2', .5)); ball(.1, M('efe6d2', .5), (1.37, .45, .4))
def water(): cask((-.35, .1, 0), 1.0); lathe([(0, 0), (.3, 0), (.38, .55), (.33, .55), (.27, .1), (0, .1)], M(OAK, .7), (.75, -.35, 0)); lathe([(0, 0), (.33, 0)], mat('4a7f9a', .05, 0, 8, None, .1), (.75, -.35, .47)); tube([(.42, -.35, .5), (.75, -.35, .98), (1.08, -.35, .5)], .03, M(HEMP), 8)
def wheat(): sack(('d9b45c', 'c49a40'), 170, .055, (1, 1, 1.8)); [ball(.055, M(('dcb65a', 'b98f35'), .8), (R.uniform(-.2, 1.1), -1.05 - R.random() * .3, .05), (1.8, 1, 1), 0, 0, (0, 0, R.random() * 6)) for _ in range(16)]
def salt(): basket(h=.4); ball(.86, M(('f4f3ee', 'dcdcda'), .8, .9, 24), (0, 0, .36), (1, 1, .8), .10, 4); lumps_ = [box(.12, .12, .1, M('ffffff', .3), (R.uniform(-1.1, 1.1), -1.05 - R.random() * .3, .05), (0, 0, R.random() * 3), .02) for _ in range(9)]
def fish():
    cask((0, 0, 0), 1.05, open_=True); ball(.58, M('e8e4da', .9, .8, 20), (0, 0, 1.22), (1, 1, .3), .1)
    for i in range(6): B.fish((-.62 + .05 * (i % 2), -.42 + .17 * i, 1.42 + .05 * (i % 3)), (0, P / 2, .12 * (i - 2.5)), .62, '44607a', 'c4d0d4')
def wine(): cask((-.75, .1, .78), 1.0, (0, P / 2, .0)); lathe([(0, 0), (.22, 0), (.04, .06), (.035, .32), (.2, .42), (.24, .7), (.2, .72), (0, .60)], M('b8b4a8', .3, 0, 8, .8), (1.05, -.65, 0)); lathe([(0, 0), (.21, 0)], M('5a0f1c', .1), (1.05, -.65, .69)); [box(.2, 1.3, .16, M(OAK), (x, .1, .08)) for x in (-.4, .35)]
def oil(): jar(('b4683e', '9a5632')); [ball(.12, M(c, .25), p, (1.25, 1, 1)) for c, p in (('5c6a2a', (.95, -.5, .12)), ('3a2a34', (1.2, -.3, .12)), ('6f7a30', (1.02, -.2, .12)))]; leaf((1.2, -.65, .1), .7, .08, M('5f7040'), (0, 0, .5))
def beer(): cask((-.4, .2, 0), 1.0); lathe([(0, 0), (.3, 0), (.32, .7), (.27, .7), (.27, .1), (0, .1)], M(('9a8f80', '7a6f62'), .35), (.7, -.4, 0)); tube([(1.0, -.4, .15), (1.22, -.4, .3), (1.2, -.4, .52), (1.0, -.4, .6)], .05, M('9a8f80', .35)); ball(.29, M('f6efdc', .9, .5, 20), (.7, -.4, .68), (1, 1, .4), .1)
def timber():
    for i, (y, z) in enumerate([(-.55, .25), (0, .25), (.55, .25), (-.28, .72), (.28, .72), (0, 1.18)]): lathe([(0, 0), (.26, 0), (.26, 2.4), (0, 2.4)], M(('6a4a2c', '4e3520'), .95, .9, 5), (-1.2, y, z), (0, P / 2, 0)); [tube([(1.212, y + q * math.cos(a), z + q * math.sin(a)) for a in [j * math.tau / 24 for j in range(25)]], .008, M('a47a44'), 5) for q in (.06, .13, .2)]; lathe([(0, 0), (.25, 0)], M(('d8b274', 'c49a58'), .8), (1.2, y, z), (0, P / 2, 0))
def tar(): cask((0, 0, 0), 1.0, open_=True); lathe([(0, 0), (.54, 0)], M('0c0a09', .08), (0, 0, 1.28)); tube([(.55, -.2, 1.42), (.66, -.3, 1.2), (.80, -.32, .8), (.79, -.3, .4)], .07, M('0c0a09', .08), 10, lambda t: 1.1 - .7 * t); tube([(-.1, .1, 1.28), (-.45, .35, 2.3)], .045, M(OAK), 8)
def wool(): [ball(.62, M(('efe8d6', 'd6ccb4'), 1, 1.0, 16), p, (1.1, 1, .8), .28, i) for i, p in enumerate([(-.6, .1, .45), (.55, .15, .45), (0, -.5, .42), (0, .05, 1.0)])]
def leather(): [box(1.6, 1.15, .07, M((c, d), .7, .5, 5), (0, 0, .05 + i * .08), (0, 0, R.uniform(-.14, .14)), .03) for i, (c, d) in enumerate([('7a4a28', '5c3418'), ('a5774a', '86592f'), ('8a5530', '6d3f1e'), ('b98a5a', '9a6c3e'), ('6d3f22', '4f2c14')])]; lathe([(0, 0), (.2, 0), (.2, 1.3), (0, 1.3)], M(('946038', '744522'), .7), (-.65, -.1, .62), (0, P / 2, .1))
def iron(): ingots('3c3a3a', .5, 6, .6, (1.7, .2, .12)); [tube([(-.5 + .28 * i, -.95, .05), (-.35 + .28 * i, -1.35, .05)], .035, M('4a4744', .6, .2, 8, .6), 8, lambda t: 1.1 - t) for i in range(4)]; [ball(.07, M('4a4744', .6, .2, 8, .6), (-.5 + .28 * i, -.95, .06), (1, 1, .5)) for i in range(4)]
def pepper(): sack(['2c231d', '3a2c22', '1f1814'], 260, .062)
def sugar():
    for x, y, k in ((-.5, .15, 1.0), (.5, .2, .9), (.05, -.5, .72)): lathe([(0, 0), (.48 * k, 0), (.46 * k, .12 * k), (.12 * k, 1.35 * k), (.05 * k, 1.42 * k), (0, 1.43 * k)], M(('f7f1e2', 'e8dcc2'), .8, .5, 24), (x, y, 0))
def silk(): rolls(['a8242c', '2f5a86', 'c9962e'])
def coral():
    m = mat('c22a1e', .3, .2, 14, 'e0523c')
    def br(p, d, L, r, k):
        q = [p[i] + d[i] * L for i in range(3)]; tube([p, [(p[i] + q[i]) / 2 + R.uniform(-.05, .05) for i in range(3)], q], r, m, 8, lambda t: 1 - .3 * t); ball(r * .72, m, q)
        if k: [br(q, [d[0] + R.uniform(-.75, .75), d[1] * .4 + R.uniform(-.3, .3), abs(d[2]) * .8 + R.uniform(.05, .4)], L * .74, r * .7, k - 1) for _ in range(3 if k > 2 else 2)]
    [br((x, 0, 0), (x * 1.2, 0, 1), .5, .1, 4) for x in (-.25, .05, .3)]
def orchil(): basket(); [ball(.2, M(('8f8c9a', '6a5a80'), 1, 1, 9), (.7 * math.cos(i * 2.4) * math.sqrt(i / 22), .7 * math.sin(i * 2.4) * math.sqrt(i / 22), .5 + .2 * (1 - i / 22)), (1, 1, .6), .7, i) for i in range(22)]; ball(.4, M(('5e2468', '7a3a86'), .9, .4), (1.25, -.8, .16), (1, 1, .5), .1)
def kermes(): lathe([(0, 0), (.8, 0), (1.1, .35), (1.05, .38), (.75, .08), (0, .08)], M(CLAY, .6)); heap(150, .085, [M(c, .5) for c in ('8a1a1e', '6e1418', 'a42a28')], .85, .24, top=.42)
def woad(): basket(); heap(16, .24, [M(c, .95, .5) for c in ('4a5a5a', '3c4c58', '566460')], .68, .45, top=.45)
def alum(): basket(); [ball(.24, mat(c, .15, .1, 8, None, 0, .5), (.66 * math.cos(i * 2.4) * math.sqrt(i / 18), .66 * math.sin(i * 2.4) * math.sqrt(i / 18), .45 + .4 * (1 - i / 18)), (1, .8, .9), .8, i) for i, c in enumerate(['f4f2ee', 'e8e4de'] * 9)]
def cloth(): folded(['7a2f2a', '8f8672', '33507a', '4d6a44', 'a08a5a', '5a2f48'])
def linen(): rolls(['efe8d8', 'e2d8c0', 'f4efe4'])
def tin(): ingots('c4c8cc', .9, 6, .3)
def lead(): ingots('6c727a', .7, 6, .55, (1.4, .36, .22))
def copper(): ingots('b8683c', .9, 5, .35); [tube([(.95 + .3 * math.cos(a), -.55 + .3 * math.sin(a), .07 + .1 * k) for a in [.5 + i * 5.3 / 24 for i in range(25)]], .065, M('b8683c', .35, .1, 8, .9), 10) for k in range(2)]
def coal(): lumps(['17161a', '232228', '0e0d10'], 26, .3, .7, 0, .95, .1, .35)
def furs():
    for i, (c, d, y) in enumerate([('5a3a22', '3a2414', -.5), ('8f8a84', '5e5a56', 0), ('a5672e', '7a4418', .5)]): ball(.5, M((c, d), 1, 1.0, 30), (0, y, .14 + .1 * (i == 1)), (2.0, .55, .28), .18, i); tube([(.95, y, .16), (1.3, y + .08, .16), (1.62, y + .02, .14)], .13, M((c, d), 1, 1, 30), 12, lambda t: .7 + .5 * math.sin(P * t)); ball(.13, M((c, d), 1, .6, 30), (-1.05, y, .16), (1.4, 1, .8))
def stockfish():
    for i in range(5): B.fish((-1.05, -.6 + .3 * i, .14 + .05 * (i % 2)), (0, P / 2, .04 * (i - 2)), 1.0, 'b89a66', 'd8c294')
    tube([(-.1, -.85, .2), (-.1, 0, .42), (-.1, .85, .2)], .035, M(HEMP), 8)
def wax(): [lathe([(0, 0), (.6, 0), (.66, .12), (.58, .3), (0, .3)], M(('d9a63c', 'c08a28'), .45), p) for p in ((-.4, .1, 0), (.5, .2, 0), (.05, .1, .31))]; [tube([(-.9 + .16 * i, -.85, .06), (.3 + .16 * i, -.95, .06)], .06, M('f0dfb0', .5), 12) for i in range(4)]
def soap(): [box(.7, .46, .3, M(('f0eee0', 'dfe0c8'), .5, .1), p, (0, 0, r), .06) for p, r in (((-.4, .1, .15), .1), ((.4, .15, .15), -.1), ((0, .1, .46), .3), ((.2, -.55, .15), .5))]
def cork(): [tube([(-.9, y + .5 * math.cos(a), z + .3 * math.sin(a)) for a in [i * P / 14 for i in range(15)]], .001, M('b98a5c')) for y, z in ()]; [box(1.7, .7, .13, M(('b98a5c', '8a6240'), 1, 1, 14), (0, -.1 + .05 * i, .07 + i * .15), (R.uniform(-.03, .03), 0, R.uniform(-.1, .1)), .05) for i in range(5)]; [lathe([(0, 0), (.11, 0), (.14, .3), (0, .3)], M(('c99e6e', 'a87c50'), .9), (-.4 + .4 * i, -.85, 0)) for i in range(3)]
def fruit(): basket(); heap(24, .2, [M(c, .8, .5) for c in ('6a4660', '5a3a4a', '7a5a48')], .72, .45, (1, 1, .8), .15); heap(26, .09, [M(c, .7, .6) for c in ('8a4a28', '5e2c1c')], .5, .82, (1.4, 1, .8), .2, .2)
def dates(): basket(); heap(60, .15, [M(c, .3, .3) for c in ('5a2c14', '74401c', '421e0e')], .74, .45, (1.7, .85, .85))
def saffron():
    lathe([(0, 0), (.7, 0), (.95, .2), (.9, .24), (.65, .08), (0, .08)], M('e8e2d2', .3)); m = [mat(c, .6) for c in ('b8240e', 'd8481a', '96180a')]
    for i in range(130): a, q = R.random() * 6.28, .62 * math.sqrt(R.random()); x, y = q * math.cos(a), q * math.sin(a); b = R.random() * 6.28; z = .12 + .4 * (1 - q / .62) * R.random() + .05; tube([(x, y, z), (x + .14 * math.cos(b), y + .14 * math.sin(b), z + .05), (x + .26 * math.cos(b + .4), y + .26 * math.sin(b + .4), z)], .014, m[i % 3], 5)
    [leaf((1.15, -.75, .3), .75, .16, M(('8a5aa8', 'b890cc'), .6), (0, -.5, k * math.tau / 6), .2) for k in range(6)]; ball(.07, m[1], (1.15, -.75, .35))
def spices():
    lathe([(0, 0), (.9, 0), (1.15, .3), (1.1, .33), (.85, .08), (0, .08)], M(OAK, .6)); c = M(('4a2a18', '2f1a10'), .8); n = M(('8a6444', '6a4830'), .7, .5, 9)
    for i in range(26): x, y = -.45 + R.uniform(-.38, .38), R.uniform(-.55, .55); a = R.random() * 6.28; z = .2 + R.random() * .18; tube([(x, y, z), (x + .22 * math.cos(a), y + .22 * math.sin(a), z + .04)], .032, c, 6); ball(.06, c, (x + .24 * math.cos(a), y + .24 * math.sin(a), z + .04))
    [ball(.2, n, p, (1.25, 1, 1), .04, i) for i, p in enumerate([(.4, -.35, .28), (.65, .1, .28), (.3, .3, .28), (.5, 0, .55)])]; [tube([(.75, .5, .3), (.9 + .1 * k, .4, .42), (1.0, .2 + .1 * k, .3)], .03, M('c8421e'), 6) for k in range(4)]
def cotton():
    basket(); [ball(.27, M('faf7ef', 1, .9, 14), (.62 * math.cos(i * 2.4) * math.sqrt(i / 13), .62 * math.sin(i * 2.4) * math.sqrt(i / 13), .52 + .32 * (1 - i / 13)), (1, 1, .85), .3, i) for i in range(13)]
    [leaf((1.2, -.8, .1), .55, .1, M('6a4a2a'), (0, -.3, k * math.tau / 5), .1) for k in range(5)]; [ball(.19, M('faf7ef', 1, .9, 14), (1.2 + .13 * math.cos(k * 1.57), -.8 + .13 * math.sin(k * 1.57), .27), (1, 1, 1), .3, k) for k in range(4)]
def mastic(): lathe([(0, 0), (.7, 0), (.98, .22), (.92, .26), (.65, .08), (0, .08)], M('5a7a8a', .3)); heap(80, .1, [mat(c, .1, 0, 8, None, 0, .75) for c in ('f2e6a8', 'e8d890', 'f8f0c8')], .72, .2, (1, 1, 1.2), .3, .3)
def glass():
    g = mat('bcd8dc', .03, 0, 8, None, 0, .92); b = mat('2a5a9a', .05, 0, 8, None, 0, .8); y = M('d8b050', .3, 0, 8, .9)
    lathe([(0, 0), (.36, 0), (.36, .03), (.06, .08), (.05, .3), (.12, .36), (.05, .42), (.05, .6), (.3, .8), (.4, 1.15), (.42, 1.5), (.40, 1.5), (.37, 1.15), (.27, .84), (0, .68)], g, (-.4, 0, 0)); lathe([(.425, 1.38), (.43, 1.38), (.43, 1.46), (.425, 1.46)], y, (-.4, 0, 0)); lathe([(0, 0), (.34, 0), (.48, .3), (.4, .62), (.12, .82), (.1, 1.15), (.19, 1.25), (.16, 1.25), (.07, 1.15), (.08, .82), (.36, .6), (.43, .3), (.3, .05), (0, .05)], b, (.6, .1, 0))
    [ball(.08, mat(c, .1, 0, 8, None, 0, .5), (.1 + .2 * i, -.7 + .06 * (i % 2), .08)) for i, c in enumerate(['b8241e', '2a5a9a', 'e8c23a', '2f8a5a', 'f0ece0'])]
def carpets():
    lathe([(0, 0), (.3, 0), (.3, 2.0), (0, 2.0)], M(('8e2a22', '6e1c1a'), .95, .4, 30), (-1, .5, .3), (0, P / 2, 0)); box(2.0, 1.4, .05, M(('96302a', '7a2220'), .95, .4, 30), (0, -.35, .03), bev=.02)
    [box(1.8 - .3 * i, 1.2 - .3 * i, .012, M(c, .95, .3, 30), (0, -.35, .062 + .012 * i), bev=0) for i, c in enumerate(['1f3a66', '96302a', 'd8b468', '8e2a22'])]; [box(.24, .24, .014, M(c, .95), (x, -.35, .115), (0, 0, P / 4), 0) for x, c in ((-.3, '1f3a66'), (0, 'f0e4c4'), (.3, '1f3a66'))]
    [tube([(s * 1.0, -1.0 + .1 * i, .03), (s * 1.12, -1.0 + .1 * i, .02)], .015, M('efe4c8'), 5) for i in range(14) for s in (-1, 1)]
def incense(): lathe([(0, 0), (.45, 0), (.3, .12), (.18, .3), (.55, .5), (.7, .8), (.64, .82), (.45, .55), (0, .5)], M('b8944a', .35, .1, 8, .9), (-.5, .2, 0)); heap(22, .11, [mat(c, .3, .3, 8, None, 0, .35) for c in ('f0dca0', 'e4c070')], .4, .72, rough=.35, top=.25) if False else [ball(.11, mat(c, .3, .3, 8, None, 0, .35), (-.5 + .4 * math.sqrt(i / 20) * math.cos(i * 2.4), .2 + .4 * math.sqrt(i / 20) * math.sin(i * 2.4), .72 + .25 * (1 - i / 20)), (1, 1, 1), .35, i) for i, c in enumerate(['f0dca0', 'e4c070', 'c88a40'] * 7)]; [ball(.14, M(('7a3a1c', 'a8582c'), .4), (.5 + .22 * math.cos(i * 2.1), -.3 + .3 * math.sin(i * 2.1), .12 + .16 * (i % 3 == 0)), (1, .8, .9), .5, i) for i in range(12)]; sticks(['7a4c28'], 0, .1, 1) 
def silver(): ingots('d8dade', .95, 6, .25); [lathe([(0, 0), (.13, 0), (.13, .03), (0, .03)], M('d8dade', .25, .2, 20, .95), (.2 + .22 * i, -.85 + .05 * (i % 2), .03 * (i % 2))) for i in range(5)]
def gold(): lathe([(0, 0), (.7, 0), (1.0, .25), (.95, .29), (.66, .08), (0, .08)], M(OAK, .7)); ball(.68, mat('e2a92a', .35, 1.0, 40, 'c98a18', .9), (0, 0, .17), (1, 1, .52), .1, 2); heap(30, .07, M('f0be40', .25, .3, 9, .95), .6, .3, rough=.5, top=.25); lathe([(0, 0), (.1, 0), (.1, .16), (0, .16)], M('b8683c', .4, 0, 8, .8), (1.15, -.5, 0))
def ivory():
    for i, (y, z, k) in enumerate([(-.3, .12, 1), (.25, .12, .92), (0, .36, .8)]): tube([(-1.1 * k + 2.2 * k * t, y + .5 * k * math.sin(P * t) - .1, z + .02 * i) for t in [j / 24 for j in range(25)]], .17 * k, mat('f2e8cc', .35, .1, 5, 'e0cfa4'), 18, lambda t: 1.05 - .95 * t ** 1.6)
def malagueta(): sack(['8a4a24', '6e3618', 'a45e30'], 280, .05)
def gum(): lathe([(0, 0), (.75, 0), (1.0, .3), (.95, .33), (.7, .08), (0, .08)], M(CLAY, .6)); heap(40, .17, [mat(c, .12, .1, 8, None, 0, .7) for c in ('d88a28', 'e8a840', 'b8661c')], .74, .28, rough=.3)
def ambergris(): lumps(['8a8478', 'a8a294', '6a655c'], 7, .52, .5, 0, .8)
def calico():
    folded(['e8dcc0', '8e2a22', '27406e', 'e8dcc0', 'a83a2a', '27406e'])
    [ball(.045, M('8e2a22' if (i + j) % 2 else '27406e'), (-.62 + .18 * i, -.36 + .18 * j, 1.09), (1, 1, .2)) for i in range(8) for j in range(5)]
def cinnamon(): sticks(['a05a28', 'b8703a', '8a4a20'], 30, .11, 1.8, .52)
def ginger(): [ball(r, M(('d8b888', 'b8925c'), .9, .6, 10), p, s, .22, i) for i, (r, p, s) in enumerate([(.34, (-.5, 0, .3), (1.6, .9, .8)), (.3, (.2, .1, .3), (1.5, .9, .85)), (.24, (.75, -.1, .28), (1.4, .9, .9)), (.2, (.1, .5, .3), (.9, 1.6, .9)), (.2, (-.6, -.45, .25), (.9, 1.5, .9)), (.18, (.45, -.42, .24), (.9, 1.5, .9)), (.17, (.95, .3, .3), (1, 1.4, .9)), (.18, (-.2, .1, .62), (.9, .9, 1.3))])]
def indigo(): [box(.6, .6, .3, M(('1f2a5e', '141c44'), .6, .4, 12), p, (0, 0, r), .05) for p, r in (((-.45, .1, .15), .1), ((.35, .2, .15), -.2), ((-.05, .1, .46), .4), ((0, -.6, .15), .7))]; ball(.4, M('24327a', .95, .4), (.95, -.6, .05), (1, 1, .35), .15)
def pearls(): ball(.9, M(('6a6a60', '4a4a44'), .8, .8, 6), (0, .35, .1), (1.15, .95, .16), .1, 2); ball(.85, mat('f2ece4', .12, .05, 4, 'd8dce8', .2), (0, .33, .16), (1.12, .92, .14)); heap(18, .13, mat('f6f0ea', .12, 0, 8, None, .15), .5, .36, rough=0, top=.12)
def horses():
    m = M(IRON, .45, .2, 8, .75); h = M('100e0d')
    for x, y, a0, z in ((-.55, .1, .3, .08), (.45, -.15, -.5, .1)):
        q = [(x + .55 * math.cos(a + a0) * (1 + .12 * math.cos(a) ** 2), y + .68 * math.sin(a + a0), z) for a in [-P / 2 + .55 + i * (math.tau - 1.1) / 30 for i in range(31)]]; o = tube(q, .14, m, 10); o.scale = (1, 1, .5); [ball(.035, h, (q[i][0], q[i][1], z * .5 + .07), (1, 1, .4)) for i in (3, 7, 11, 19, 23, 27)]
    tube([(-1.3 + .10 * i, .95 + .16 * math.sin(i * .9), .1 + .03 * (i % 2)) for i in range(27)], .06, M(('8a5a30', '6a4020'), .7), 10); tube([(1.3 + .17 * math.cos(a), .95 + .17 * math.sin(a), .1) for a in [i * math.tau / 20 for i in range(21)]], .035, M('d0a040', .3, 0, 8, .9), 8)
def rice(): sack(['f6f2e6', 'ece6d4'], 260, .045, (1, 1, 2.0))
def cowries():
    basket(h=.35)
    for i in range(46): q = .74 * math.sqrt(i / 46); a = i * 2.4; ball(.15, mat('f4ecd8', .15, 0, 8, 'e4d2a0'), (q * math.cos(a), q * math.sin(a), .4 + .35 * (1 - q)), (1.35, .95, .7), 0, 0, (R.uniform(-.4, .4), R.uniform(-.4, .4), a))
def gems(): box(1.7, 1.2, .1, M(('3a2030', '2a1624'), .95, .3, 30), (0, 0, .05), bev=.04); [lathe([(0, 0), (.02, 0), (.2 * k, .2 * k), (.2 * k, .24 * k), (.12 * k, .3 * k), (0, .3 * k)], mat(c, .02, 0, 8, None, .1, .6), (x, y, .1), (R.uniform(-.3, .3), R.uniform(-.3, .3), 0), 8) for x, y, c, k in ((-.55, -.2, 'b80e2a', 1.2), (-.1, .2, '1a3ab8', 1.4), (.4, -.25, 'd81a3a', 1.0), (.55, .25, '3a6ad8', 1.1), (-.5, .3, 'c8b040', .9), (0, -.35, '1a3ab8', .8), (.15, -.05, 'e8e8f0', .7))]
def porcelain():
    w = mat('f6f7f8', .1, 0, 8); b = mat('24449a', .12)
    lathe([(0, 0), (.3, 0), (.34, .1), (.62, .6), (.6, .95), (.3, 1.25), (.2, 1.45), (.28, 1.62), (.24, 1.62), (.14, 1.45), (0, 1.4)], w, (-.45, .1, 0)); [lathe([(r, z), (r + .008, z), (r + .008 + d, z + .035), (r + d, z + .035)], b, (-.45, .1, 0)) for r, z, d in ((.41, .22, .015), (.60, .9, -.01), (.33, 1.21, -.02), (.21, 1.42, .0))]
    for i in range(9): a = i * math.tau / 9; [ball(.09, b, (-.45 + .612 * math.cos(a), .1 + .612 * math.sin(a), .66), (.25 if abs(math.cos(a)) > .7 else 1, 1 if abs(math.cos(a)) > .7 else .25, 1.1))]
    lathe([(0, 0), (.24, 0), (.24, .08), (.5, .34), (.6, .5), (.56, .5), (.44, .32), (0, .12)], w, (.7, -.35, 0)); lathe([(.60, .465), (.608, .465), (.612, .5), (.60, .5)], b, (.7, -.35, 0)); lathe([(.44, .28), (.45, .28), (.475, .31), (.465, .31)], b, (.7, -.35, 0))
def camphor(): lathe([(0, 0), (.6, 0), (.8, .3), (.75, .3), (.55, .06), (0, .06)], M('4a6a5a', .3)); heap(40, .15, [mat(c, .1, .1, 8, None, 0, .6) for c in ('f8fafa', 'e8eef0')], .55, .26, (1, .8, .7), .6, .4); lathe([(0, 0), (.32, 0), (.32, .5), (0, .5)], M(('8a5a34', '6a4224'), .9, .7), (1.1, -.35, .32), (P / 2, 0, .5))
def lac():
    for i in range(7): y = -.6 + .2 * i; tube([(-1, y, .12), (0, y + .05, .15), (1, y - .03, .12)], .035, M('6a4a30'), 6); [ball(.13, mat(c, .25, .4, 14, '5a1418', 0, .2), (-.8 + .2 * j + R.uniform(-.05, .05), y, .15), (1.3, 1, 1), .45, i * 9 + j) for j, c in enumerate(['8e2420', '7a1c1c'] * 4)]
def swords():
    s = mat('d8dce0', .15, 0, 8, None, .9); w = M(('241c1c', '14100f'), .6); g = M('b8944a', .3, 0, 8, .9)
    for y, c in ((-.3, 0), (.35, 1)):
        P_ = [(-1.5 + 2.5 * t, y + .22 * math.sin(P * t * .5) ** 2 * 1.2, .1 + .02 * c) for t in [i / 24 for i in range(25)]]
        o = tube(P_, .07 if not c else .09, s if not c else mat('6a1418', .15), 10, lambda t: (1.0 if t < .93 else (1 - t) / .07 + .02) if not c else 1); o.scale = (1, 1, .45 if not c else .8)
        tube([(-1.52, y, .08), (-2.2, y - .06, .08)], .085, w, 10); lathe([(0, 0), (.19, 0), (.19, .04), (0, .04)], g, (-1.54, y, .1), (0, P / 2, 0)); [box(.06, .13, .03, M('e8e0d0'), (-1.65 - .13 * i, y - .012 * i, .155), (0, 0, P / 4), 0) for i in range(4)]
def sulfur(): lumps(['e8d020', 'f0dc48', 'd0b414'], 18, .32, .7, 0, .85, 0, .8)
def ginseng():
    m = M(('e0c08a', 'c09a60'), .9, .5, 12)
    for y, k in ((-.35, 1), (.4, .8)): ball(.24 * k, m, (-.35, y, .2), (2.1, 1, .9), .12, 3); [tube([(.05, y, .2), (.5 * k, y + s * .18, .16), (1.05 * k, y + s * .3 + .05, .1)], .12 * k, m, 10, lambda t: 1 - .85 * t) for s in (-1, 1)]; [tube([(-.2 + .25 * i, y, .2), (-.1 + .3 * i, y + s * .42, .1)], .045 * k, m, 6, lambda t: 1 - .8 * t) for i in range(2) for s in (-1, 1)]; tube([(-.8, y, .2), (-1.05, y + .05, .26)], .06, M('a07c48'), 8)
def lacquerware():
    b = mat('100c0c', .06); r = mat('8e1414', .08); g = M('d8a83c', .25, 0, 8, .9); box(1.5, 1.0, .5, b, (-.1, .1, .25), bev=.05); box(1.54, 1.04, .22, b, (-.1, .1, .61), bev=.05); [box(1.55, 1.05, .015, g, (-.1, .1, z), bev=0) for z in (.51,)]
    [leaf((-.45 + .3 * i, -.02 + .12 * (i % 2), .735), .45, .07, g, (0, 0, .5 - .3 * i), .01) for i in range(4)]; ball(.13, g, (.35, .35, .72), (1, 1, .1)); lathe([(0, 0), (.22, 0), (.22, .06), (.42, .26), (.44, .34), (.40, .34), (.3, .2), (0, .12)], r, (.95, -.6, 0))
def aloeswood(): [ball(.4, M(('4a3220', '1e120c'), .7, 1, 5), p, s, .5, i, (0, 0, i)) for i, (p, s) in enumerate([((-.4, .1, .3), (1.9, .7, .7)), ((.5, .3, .28), (1.7, .6, .6)), ((.1, -.4, .25), (1.8, .55, .6)), ((.1, .1, .65), (1.6, .6, .5))])]
def sappanwood(): sticks(['b0482a', '8e3420', 'c4603a'], 14, .17, 2.0, .5)
def coir(): coil(('8a5a30', '6a4020'))
def amber():
    [ball(r, mat(c, .06, .05, 8, None, 0, .7), p, (1, .85, .8), .35, i) for i, (r, c, p) in enumerate([(.42, 'e08a18', (-.45, .15, .32)), (.34, 'f0ac38', (.35, .3, .26)), (.28, 'c8660c', (.1, -.4, .22)), (.22, 'f4c25a', (.75, -.2, .18)), (.2, 'd87a14', (-.7, -.45, .16))])]; necklace([mat(c, .08, 0, 8, None, 0, .5) for c in ('e08a18', 'c8660c')], .3, .07, .07, (.95, -.85), 14)
def hemp(): [tube([(-1.1, -.5 + .5 * i, .22), (-.2, -.5 + .5 * i, .3), (1.1, -.5 + .5 * i, .18)], .23, M(('c8b482', 'a8925c'), 1, 1, 40), 14, lambda t: .55 + .9 * abs(t - .4)) for i in range(3)]; [tube([(-.24, -.5 + .5 * i + .15 * math.cos(a), .3 + .15 * math.sin(a)) for a in [j * math.tau / 16 for j in range(17)]], .03, M('8a7444'), 6) for i in range(3)]
def walrus(): [tube([(-1.0 + 2.0 * t, y + .22 * math.sin(P * t), .14 + .03 * i) for t in [j / 20 for j in range(21)]], .16, mat('f4eee0', .3, .1, 5, 'ddd0b4'), 16, lambda t: 1 - .75 * t ** 2) for i, y in enumerate((-.35, .1, .5))]
def caviar(): tub(M('14161a', .2), 230, .055); [None for _ in ()]
def butter(): tub(M(('f2d878', 'e8c85a'), .5, .1)); box(.55, .4, .3, M(('f2d878', 'e8c85a'), .5, .1), (1.15, -.5, .15), (0, 0, .3), .05)
def tapa():
    folded(['e8d8b4', 'd8c296', 'e8d8b4']); d = M(('4a2a18', '6a3a20'), .9)
    [box(.24, .24, .01, d, (-.56 + .28 * i, -.28 + .28 * j, .535), (0, 0, P / 4), 0) for i in range(5) for j in range(3) if (i + j) % 2]; roll('d8c296', (0, .72, 0), 1.5, .2)
def feathers(): [feather((R.uniform(-.1, .1), -.5 + .14 * i, .05 + .05 * i), 1.9, c, d, (0, -.05, -.5 + .13 * i)) for i, (c, d) in enumerate([('c4181c', 'e23a2a')] * 3 + [('e8b81e', 'f0cc48')] + [('c4181c', 'a01014')] * 4)]
def pounamu(): g = mat('1e6a4a', .12, .1, 3, '3a8a62', 0, .25); box(1.4, .55, .2, g, (-.2, .3, .1), (0, 0, .2), .08); ball(.3, g, (.4, -.45, .1), (1, 1.5, .35), .02); tube([(.4, -.95, .1), (.2, -1.1, .05), (-.2, -.9, .04), (-.5, -1.0, .04)], .025, M(HEMP), 6)
def sago():
    for x, y, z in ((-.45, .1, 0), (.45, .15, 0), (0, .1, .55)): ball(.45, M(('8a8a4a', '6a6a34'), .9, .7, 5), (x, y, z + .32), (.95, 1.3, .75), .08); [tube([(x - .42 * math.cos(a), y + dy, z + .32 + .36 * math.sin(a)) for a in [i * P / 10 for i in range(11)]], .025, M('5a4a28'), 6) for dy in (-.25, .25)]
    ball(.35, M('f2e6e0', .95, .5), (.6, -.85, .1), (1.2, 1, .5), .1)
def pots(): [lathe([(0, 0), (.3 * k, .04 * k), (.6 * k, .35 * k), (.58 * k, .7 * k), (.36 * k, .95 * k), (.5 * k, 1.12 * k), (.44 * k, 1.12 * k), (.3 * k, .95 * k), (0, .8 * k)], M(CLAY, .85, .4, 6), (x, y, 0)) for x, y, k in ((-.5, .2, 1), (.6, .3, .85), (.15, -.6, .7))]
def kava(): lathe([(0, .2), (.5, .2), (.95, .5), (1.0, .62), (.94, .62), (.85, .5), (0, .35)], M(('5a3418', '3e220e'), .4)); [lathe([(0, 0), (.09, 0), (.07, .3), (0, .3)], M('5a3418', .4), (.6 * math.cos(a), .6 * math.sin(a), 0)) for a in (0, 1.57, 3.14, 4.71)]; lathe([(0, 0), (.9, 0)], M('b8a078', .15), (0, 0, .55)); [tube([(.9, -.9, .1), (1.1 + .1 * i, -.7 + .15 * i, .08), (1.3, -.5 + .2 * i, .06)], .06, M(('9a7a50', '7a5a34'), .9), 8, lambda t: 1 - .7 * t) for i in range(4)]
def shellmoney(): necklace([M('c8482e', .4), M('d86a48', .4)], .62, .085, .09, (-.35, .1), 30, (.6, 1, 1)); tube([(.75 + .42 * math.cos(a), -.15 + .42 * math.sin(a), .13 + .04 * math.cos(a)) for a in [j * math.tau / 40 for j in range(41)]], .13, M(('f4f0e6', 'e2dac8'), .25), 14); [ball(.09, M('f4f0e6', .3), (-.35 + .12 * i, -.62, .09)) for i in range(4)]
def cassava(): [lathe([(0, 0), (.85, 0), (.88, .04), (.85, .08), (0, .08)], M(('ead9b0', 'c8a468'), .95, .7, 14), (.03 * (i % 2), 0, .085 * i)) for i in range(5)]; ball(.24, M(('7a5236', '5a3a24'), .95, .5), (.9, -.75, .2), (2.2, .9, .85), .1, 2, (0, 0, .4))
def tobacco(): [leaf((-.1 + .06 * i, -.45 + .15 * i, .06 + .05 * i), 2.0, .26, M(('7a4c1e', '5c3614'), .8, .6, 6), (0, 0, -.35 + .12 * i), .12) for i in range(7)]; tube([(.2, -1.0, .1), (1.3, -.85, .1)], .1, M(('5c3614', '7a4c1e'), .8, .6, 6), 10, lambda t: .7 + .4 * math.sin(P * t))
def cacao():
    ball(.42, M(('b8622a', '8e4218'), .6, .3, 4), (.6, .35, .4), (1.7, .95, .95), .04); [tube([(.6 - .7 + 1.4 * t, .35 + .41 * math.sin(P * t) * math.cos(a), .4 + .41 * math.sin(P * t) * math.sin(a)) for t in [i / 16 for i in range(17)]], .03, M('9a4c1e', .6), 6) for a in [j * math.tau / 10 for j in range(10)]]
    lathe([(0, 0), (.5, 0), (.75, .24), (.7, .27), (.46, .07), (0, .07)], M(CLAY, .6), (-.55, -.3, 0)); [ball(.11, M(('5a2c18', '42200f'), .6), (-.55 + .5 * math.sqrt(i / 44) * math.cos(i * 2.4), -.3 + .5 * math.sqrt(i / 44) * math.sin(i * 2.4), .24 + .22 * (1 - i / 44)), (1.5, .95, .65), .05, i, (0, 0, i)) for i in range(44)]
def cochineal(): lathe([(0, 0), (.7, 0), (.95, .25), (.9, .28), (.65, .08), (0, .08)], M(('d8c8a0', 'b8a478'), .7)); heap(190, .055, [M(c, .8) for c in ('6a2430', '8a8488', '4a141e')], .72, .22, (1.3, 1, .8), .1, .28); ball(.32, mat('c00e32', .6), (1.1, -.6, .06), (1, 1, .4), .1)
def vanilla(): sticks(['2a1810', '3a2216'], 22, .05, 2.0, .2, rough=.3); [leaf((.75, -.65, .25), .55, .11, M(('e8ecb8', 'd0d890'), .6), (0, -.45, k * math.tau / 5), .1) for k in range(5)]; lathe([(0, 0), (.06, .05), (.13, .3), (.1, .3)], M('f0e48a', .6), (.75, -.65, .2))
def brazilwood():
    for i, (y, z) in enumerate([(-.4, .22), (.08, .22), (.54, .22), (-.16, .62), (.3, .62)]): lathe([(0, 0), (.23, 0), (.23, 2.2), (0, 2.2)], M(('6a3a2a', '4a2418'), .95, .9, 5), (-1.1, y, z), (0, P / 2, 0)); lathe([(0, 0), (.2, 0)], M(('c8361e', 'a82414'), .8), (1.102, y, z), (0, P / 2, 0))
def rubber(): ball(.62, M(('3a2c24', '241a14'), .6, .4, 7), (-.35, .1, .62), rough=.03); ball(.4, M(('4a382c', '2e2018'), .6, .4, 7), (.7, -.2, .4), rough=.03); lathe([(0, 0), (.3, 0), (.42, .25), (.38, .25), (0, .1)], M(CLAY, .7), (.15, -.95, 0)); lathe([(0, 0), (.36, 0)], M('f4f0e6', .15), (.15, -.95, .2))
def kelp(): [box(1.9, .3, .05, M(('2e3a1c', '1c2610'), .5, .5, 6), (0, -.45 + .16 * i, .05 + .05 * (i % 3)), (0, 0, R.uniform(-.05, .05)), .02) for i in range(7)]; [tube([(x, -.65, .05), (x, -.6, .25), (x, .6, .25), (x, .66, .05)], .03, M('d8c088'), 6) for x in (-.5, .5)]
def hawks(): [feather((0, -.55 + .2 * i, .05 + .04 * i), 2.0, 'efe6d6', '2a1e16' if i % 2 else '6a4a30', (0, -.04, -.45 + .16 * i)) for i in range(6)]
def tortoiseshell():
    s = mat('6a3410', .12, .15, 5, 'd89a3a', 0, .15); ball(.95, s, (0, 0, .05), (1.2, 1, .5), .02, 2); d = M('3a1c0a', .3)
    for x in (-.6, 0, .6): tube([(x, -.95 * math.sqrt(1 - (x / 1.14) ** 2) * math.cos(a), .05 + .485 * math.sqrt(1 - (x / 1.14) ** 2) * math.sin(a)) for a in [i * P / 20 for i in range(21)]], .016, d, 6)
    tube([(-1.12 * math.cos(a), -.3, .05 + .455 * math.sin(a)) for a in [i * P / 24 for i in range(25)]], .016, d, 6); tube([(-1.12 * math.cos(a), .3, .05 + .455 * math.sin(a)) for a in [i * P / 24 for i in range(25)]], .016, d, 6)
GOODS = [k for k in __import__('json').load(open(os.path.join(B.ROOT, 'godot/data/goods.json'), encoding='utf-8')) if k != '_doc']


# ------------------------------------------------------------------ side arms, building stuffs, subjects
def arm_sword():
    s = mat('cfd4d8', .18, 0, 8, None, .9); i = M(IRON, .4, .1, 8, .8); o = tube([(-.6, 0, .1), (1.7, 0, .1)], .13, s, 4, lambda t: 1 if t < .85 else (1 - t) / .15 + .02); o.scale = (1, 1, .35)
    tube([(-.62, -.42, .06), (-.62, 0, .07), (-.62, .42, .06)], .055, i, 10); tube([(-.66, 0, .07), (-1.2, 0, .07)], .07, M(('4a2a18', '2e180c'), .6, .8, 30), 10); ball(.13, i, (-1.27, 0, .08)); tube([(-.62, -.3, .06), (-.95, -.36, .1), (-1.24, -.1, .08)], .03, i, 8)
def arm_pike(): [(tube([(-2.0, y, .06), (1.5, y + .25, .06)], .05, M(('b08a54', '8e6a38'), .7), 10), lathe([(0, 0), (.05, 0), (.075, .12), (.02, .55), (0, .62)], mat('b8bcc0', .25, 0, 8, None, .9), (1.48, y + .25, .06), (0, P / 2, .07), 8)) for y in (-.35, .1, .5)]
def arm_axe():
    import bmesh
    tube([(-1.3, 0, .08), (0, .05, .1), (.95, 0, .08)], .065, M(('9a7040', '7a5228'), .7), 10); bm = bmesh.new(); v = [bm.verts.new((x, y, 0)) for x, y in ((.62, .1), (.9, .1), (.95, -.35), (1.12, -.62), (.8, -.74), (.42, -.62), (.6, -.35))]; bm.faces.new(v); o = B.obj(bm, mat('a8acb0', .3, .1, 8, None, .85), (0, 0, .1), (0, 0, 0), False); m = o.modifiers.new('s', 'SOLIDIFY'); m.thickness = .12; m.offset = 0; box(.3, .22, .18, M(IRON, .4, .1, 8, .8), (.76, .1, .09), bev=.03)
def arm_crossbow():
    w = M(('8a5a30', '66401e'), .5); s = M('6a6c70', .3, 0, 8, .9); box(2.0, .16, .16, w, (0, 0, .2), bev=.05); tube([(.72 + .32 * (1 - (y / .95) ** 2) - .32, y, .24) for y in [-.95 + i * .095 for i in range(21)]], .06, s, 10, lambda t: .5 + .6 * math.sin(P * t)); [tube([(.4, y, .24), (.05, 0, .3)], .014, M('e8dcc0'), 6) for y in (-.95, .95)]; ball(.09, M('e8e0cc', .4), (.02, 0, .29), (.6, 1, 1)); tube([(-.1, 0, .12), (-.5, 0, .02), (-.85, 0, .04)], .03, s, 8); tube([(1.02, -.17, .2), (1.3, -.14, .2), (1.3, .14, .2), (1.02, .17, .2)], .035, s, 8); [tube([(-.6, -.6 - .13 * i, .04), (.4, -.6 - .13 * i, .04)], .025, M('c8a468'), 6) or lathe([(0, 0), (.045, 0), (0, .16)], s, (.4, -.6 - .13 * i, .04), (0, P / 2, 0), 6) for i in range(3)]
def planks(c, d): [box(2.0, .42, .1, M((c, d), .7, .4, 3.5), ((i % 2) * .06, -.46 + .46 * (i % 3), .05 + .11 * (i // 3)), (0, 0, R.uniform(-.015, .015)), .015) for i in range(9)]
def mat_beech(): planks('d8a878', 'c08e5e')
def mat_cedar(): planks('b8704a', '9a5434')
def mat_redpine(): planks('dca25c', 'bf7e3e')
def mat_elm(): planks('a4835c', '7e6040')
def mat_teak(): planks('9a6a34', '744a20')
def mat_oak(): planks('8e7048', '6a5030')
def mat_hemp(): rolls(['c8b488', 'b8a274', 'd2c098'])
def mat_flax(): rolls(['ece2c8', 'e0d4b4', 'f2ead4'])
def mat_cotton(): rolls(['faf8f2', 'f0ece2', 'ffffff'])
def mat_double(): folded(['c8b488', 'bca878', 'c8b488', 'bca878']); [tube([(-.7, -.4 + .2 * i, .715), (.7, -.4 + .2 * i, .715)], .008, M('6a5a38'), 5) for i in range(5)]
def mat_riga(): coil(('b89a5c', '96783e'))
def mat_coir(): coil(('8a5a30', '6a4020'))
def mat_pitch(): tar()
def mat_boards(): planks('c89c62', 'a87c46'); ball(.3, M(('5a4030', '3a2820'), 1, 1, 40), (1.2, -.8, .1), (1.3, 1, .4), .4)
def mat_lead(): roll('7a8088', (0, .1, 0), 1.6, .32); box(1.6, 1.1, .05, M(('7a8088', '666c74'), .5, .2, 8, .6), (0, -.55, .03), bev=.02); [ball(.035, M(IRON, .5, .1, 8, .6), (-.7 + .2 * i, -1.0, .06), (1, 1, .4)) for i in range(8)]
def topic_astrolabe():
    b = mat('c89a48', .3, .1, 9, 'a87c34', .9); o = (P / 2 - .3, 0, 0); lathe([(.72, -.05), (.95, -.05), (.95, .05), (.72, .05), (.72, -.05)], b, (0, 0, 1), o); [box(1.5, .16, .08, b, (0, 0, 1), (.0 - .3, a, 0), .01) for a in (0, P / 2)]; ball(.12, b, (0, -.03, 1)); box(1.6, .1, .05, M('e0b860', .25, 0, 8, .9), (0, -.08, 1), (-.3, .6, 0), .01); tube([(.12 * math.cos(a), .28, 2.02 + .12 * math.sin(a)) for a in [i * math.tau / 20 for i in range(21)]], .03, b, 8)
    [box(.02, .06, .1, M('4a3414'), (.85 * math.cos(a), -.05 + .25 * math.sin(a), 1 + .8 * math.sin(a)), (-.3, -a + P / 2, 0), 0) for a in [i * math.tau / 24 for i in range(24)]]
def topic_ducat():
    g = mat('f0be3c', .25, .3, 26, 'd8a024', .95)
    for x, y, n in ((-.5, .2, 7), (.25, .3, 4), (.75, -.2, 2)): [lathe([(0, 0), (.32, 0), (.34, .02), (.34, .06), (.32, .08), (0, .08)], g, (x + R.uniform(-.03, .03), y + R.uniform(-.03, .03), i * .085)) for i in range(n)]
    [lathe([(0, 0), (.32, 0), (.34, .02), (.34, .06), (.32, .08), (0, .08)], g, p, r) for p, r in (((-.1, -.55, .02), (.1, 0, 0)), ((.45, -.7, .05), (0, .15, 0)))]; ball(.45, M(('6a3a22', '4c2614'), .8, .4), (-1.15, -.4, .3), (1, .9, .75), .1); tube([(-1.0, -.45, .55), (-.85, -.5, .75)], .14, M('6a3a22'), 10)
def topic_book():
    l = M(('6a2a1c', '4c1a10'), .5, .3); w = M('f0e8d0', .9); box(1.9, 1.35, .05, l, (0, 0, .03), bev=.02)
    for s in (-1, 1): box(.88, 1.24, .16, w, (s * .46, 0, .13), (0, s * .06, 0), .05); [box(.62 - .12 * (i % 4 == 3), .022, .006, M('241a14'), (s * .46, .45 - .085 * i, .225 - .0 * i), (0, s * .06, 0), 0) for i in range(11)]
    box(.16, .16, .008, M('b0241c'), (-.72, .43, .22), (0, -.06, 0), 0)
def topic_lute():
    w = M(('c8883c', 'a4682a'), .35, .2, 5); d = M('2a1a10', .5); ball(.75, w, (.45, 0, .3), (1.15, .85, .45)); lathe([(0, 0), (.8, 0), (.8, .02), (0, .02)], M(('e8c88a', 'd4ac68'), .5), (.45, 0, .5)).scale = (1.05, .82, 1); lathe([(0, 0), (.18, 0)], d, (.3, 0, .525)); box(1.3, .18, .07, d, (-.95, 0, .52), bev=.02); box(.5, .22, .06, d, (-1.72, 0, .38), (0, -.75, 0), .02); [tube([(1.0, -.12 + .06 * i, .55), (-1.55, -.06 + .03 * i, .57)], .007, M('f4ecd8'), 5) for i in range(5)]; box(.08, .5, .04, d, (1.0, 0, .54), bev=.01); [tube([(-1.62 - .08 * i, -.2, .32 - .08 * i), (-1.62 - .08 * i, .2, .32 - .08 * i)], .02, w, 6) for i in range(4)]


def take(name):
    f = globals()[name[5:] if name.startswith('good_') else name]; R.seed(name); g = lambda: f(); g.__name__ = '_t'; B.OUT = '/tmp'; B.picture(g); Image.open('/tmp/_t.png').save(os.path.join(OUT, name + '.webp'), quality=88, method=6)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); want = sys.argv[1:]; all_ = ['good_' + g for g in GOODS] + [n for n in list(globals()) if n.startswith(('arm_', 'mat_', 'topic_'))]
    for n in all_:
        if want and n not in want: continue
        try: take(n); print(n, flush=True)
        except Exception as e: print('FAILED', n, repr(e), flush=True)
