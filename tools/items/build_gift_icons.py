"""Stage 2.55: the pictures of things one gives to people (godot/assets/items/<id>.png): jewels, cloth, books, playthings, spices, wine. As tools/items/build_icons.py makes the rest.
    python tools/items/build_gift_icons.py [id ...]
"""
import math, random, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_icons import *
import build_icons as B
from mathutils import Matrix
T = math.tau
GOLD = lambda: mat('e0b040', .22, .05, 6, None, .95)
SILVER = lambda: mat('cfd2d4', .2, .05, 6, None, .95)
ring = lambda r, z, k, m, c=(0, 0), n=48: tube([(c[0] + r * math.cos(a), c[1] + r * math.sin(a), z) for a in [i * T / n for i in range(n + 1)]], k, m)


def band_ring(m, stone=None):
    for y in (-.07, 0, .07): tube([(.86 * math.cos(a), y, .95 + .86 * math.sin(a)) for a in [i * T / 64 for i in range(65)]], .085, m)
    if stone:
        lathe([(0, 0), (.2, 0), (.3, .16), (.24, .22), (0, .22)], m, (0, 0, 1.8)); ball(.2, stone, (0, 0, 2.05), (1.1, .9, .8))
    for o in bpy.context.collection.objects:
        if o.type == 'MESH': o.matrix_world = Matrix.Rotation(.55, 4, 'Z') @ o.matrix_world
def silver_ring(): band_ring(SILVER())
def gold_ring(): band_ring(GOLD(), mat('a01828', .06, 0, 1, None, 0, .3))
def string(m, r, n, size, at=(0, 0), sc=(1, .72), wob=.05, other=None, every=0):
    for i in range(n):
        a = i * T / n; k = 1 + wob * math.sin(a * 3); ball(r, other if other and i % every == 0 else m, (at[0] + size * sc[0] * k * math.cos(a), at[1] + size * sc[1] * k * math.sin(a), r), (1, 1, 1))
def coral_beads(): string(mat('c8321e', .25, .05, 6, 'dc4a30'), .15, 22, 1.0); string(mat('c8321e', .25, .05, 6, 'dc4a30'), .13, 14, .6)
def pearl_earrings():
    g = GOLD(); p = mat('f2ece0', .12, 0, 1, None, .15)
    for x, y in ((-.5, .15), (.45, -.15)): ring(.26, .08, .035, g, (x, y + .5)); lathe([(0, 0), (.1, .03), (.09, .1), (0, .14)], g, (x, y + .18, .1), (math.pi / 2, 0, 0)); ball(.3, p, (x, y - .22, .3), (1, 1.25, 1))
def amber_beads():
    m = mat('d07a10', .1, .05, 4, 'f0a428', 0, .25); string(m, .16, 24, 1.05, other=mat('8a4a08', .15), every=6)
    s = SILVER(); box(.09, .5, .07, s, (0, -1.15, .1), bev=.02); box(.3, .09, .07, s, (0, -1.07, .1), bev=.02)
def silver_crucifix():
    s = SILVER(); box(.24, 2.1, .12, s, (0, 0, .1), (0, 0, .3), .05); box(1.3, .24, .12, s, (-.1, .36, .1), (0, 0, .3), .05); ball(.17, mat('1f4a8a', .08), (-.1, .36, .2), (1, 1, .6)); ring(.2, .1, .04, s, (-.36, 1.2))
    for x, y in ((.3, -1.03), (.53, .56), (-.74, .17)): ball(.17, s, (x, y, .12), (1, 1, .7))
def garnet_brooch():
    g = GOLD(); [ring(r, .07, k, g) for r, k in ((.66, .08), (.8, .09), (.95, .08))]
    for i in range(8): a = i * T / 8; ball(.15, mat('7a0c1c' if i % 2 else 'f2ece0', .08), (.8 * math.cos(a), .8 * math.sin(a), .18), (1, 1, .8))
    tube([(-1.0, .1, .2), (1.0, -.1, .2)], .04, g)
def cloth(cols, fold=5, rad=1.0, rough=.45, edge=None):
    """A folded cloth: leaves of it, one on the other."""
    for i in range(fold): box(1.8 - .03 * i, 1.25 - .02 * i, .16, mat(cols[i % len(cols)], rough, .25, 14), (0, 0, .1 + .15 * i), (0, 0, .25 + .02 * math.sin(i * 2)), .07)
    if edge: box(1.82, .1, .16, mat(edge, .3, .2, 20, None, .7), (.14, -.55, .1 + .15 * (fold - 1)), (0, 0, .25), .03)
def silk_kerchief(): cloth(['b02848', 'c23a58'], 3, 1, .25, 'e0b040')
def holland_linen(): cloth(['efe8d6', 'e2d9c2'], 6, 1, .85)
def velvet_purse():
    m = mat('4a1450', .75, .2, 18, '6a2470'); lathe([(0, 0), (.6, .02), (.9, .4), (.86, .85), (.5, 1.2), (.3, 1.35), (.42, 1.55), (.36, 1.6), (0, 1.5)], m); g = GOLD(); ring(.33, 1.34, .05, g)
    tube([(.33, 0, 1.34), (.6, -.2, 1.0), (.55, -.35, .6)], .035, g); ball(.09, g, (.55, -.36, .55)); tube([(-.33, 0, 1.34), (-.5, -.3, 1.0), (-.6, -.5, .7)], .035, g); ball(.09, g, (-.6, -.52, .64))
def kid_gloves():
    for k, (x, r) in enumerate(((-.35, .25), (.4, -.2))):
        m = mat('d8b888', .7, .25, 14, 'c8a472'); c, s = math.cos(r), math.sin(r); P = lambda u, v, z=.14 + .12 * k: (x + u * c - v * s, u * s + v * c, z)
        box(.62, .8, .2, m, P(0, 0), (0, 0, r), .09); box(.72, .4, .2, mat('8a2a2a', .5, .2, 12), P(0, -.58), (0, 0, r), .05)
        for i in range(4): tube([P(-.23 + .155 * i, .35), P(-.25 + .165 * i, .9 + (.12 if i in (1, 2) else 0))], .085, m)
        tube([P(-.28, .0), P(-.5, .32)], .09, m)
def silk_ribbons():
    for c, x, y, r in (('b8283a', -.45, .2, .42), ('2a5a9a', .45, .25, .38), ('d8a828', 0, -.45, .4)):
        m = mat(c, .3, .1, 8); lathe([(.1, 0), (r, 0), (r, .22), (.1, .22), (.1, 0)], m, (x, y, .02)); tube([(x + r, y, .1), (x + r + .15, y - .35, .06), (x + r - .1, y - .7, .05)], .055, m)
def ivory_comb():
    m = mat('efe4c8', .4, .1, 6, 'e4d4b0'); box(1.7, .36, .12, m, (0, 0, .1), (0, 0, .2), .04)
    for i in range(23):
        for sg, w in ((1, .02), (-1, .03)):
            if sg < 0 and i % 2: continue
            u = -.76 + i * .069; c, s = math.cos(.2), math.sin(.2); tube([(u * c - .15 * sg * s, u * s + .15 * sg * c, .1), (u * c - .68 * sg * s, u * s + .68 * sg * c, .1)], w, m, 6)
    for i in range(5): ring(.09, .17, .014, mat('6a4a28'), (-.55 * math.cos(.2) + i * .27, -.11 + i * .055), 16)
def venetian_mirror():
    lathe([(0, 0), (1.0, 0), (1.08, .06), (1.0, .16), (.84, .14), (0, .12)], GOLD(), (0, .3, 0)); lathe([(0, 0), (.83, 0), (.83, .02), (0, .03)], mat('dfe9ee', .02, 0, 1, None, 1), (0, .3, .13)); tube([(0, -.7, .08), (0, -1.0, .08), (0, -1.6, .08)], .11, GOLD(), 16, lambda t: 1.1 - .5 * math.sin(t * math.pi))
def book(col, clasp, w=1.3, h=1.75, t=.42, sign=None):
    r = .3; box(w, h, .06, mat(col, .55, .3, 10), (0, 0, t), (0, 0, r), .02); box(w, h, .06, mat(col, .55, .3, 10), (0, 0, .03), (0, 0, r), .02); box(w - .08, h - .12, t - .04, mat('ece0c0', .9, .5, 2, 'd8c8a0'), (.02, 0, t / 2 + .02), (0, 0, r), .01)
    c, s = math.cos(r), math.sin(r); P = lambda u, v, z: (u * c - v * s, u * s + v * c, z); box(.1, h, t + .02, mat(col, .5, .3, 10), P(-w / 2, 0, t / 2 + .02), (0, 0, r), .04)
    if clasp:
        for v in (-.45, .45): box(.3, .12, .04, clasp, P(w / 2 - .12, v, t + .04), (0, 0, r), .01); box(.05, .12, t, clasp, P(w / 2 + .02, v, t / 2), (0, 0, r), .01)
    if sign: sign(P, t + .05, r)
def book_of_hours(): g = GOLD(); book('6a1020', g, 1.1, 1.45, .4, lambda P, z, r: (box(.1, .7, .03, g, P(0, 0, z), (0, 0, r), .01), box(.42, .1, .03, g, P(0, .12, z), (0, 0, r), .01)))
def almanac(): g = mat('d8c090', .5); book('3a4a2a', None, 1.25, 1.7, .3, lambda P, z, r: [ring(.34, z, .025, g, P(0, 0, 0)[:2])] + [tube([P(.2 * math.cos(a), .2 * math.sin(a), z), P(.52 * math.cos(a), .52 * math.sin(a), z)], .02, g, 6) for a in [i * T / 8 for i in range(8)]])
def vita_christi(): book('5a3a1e', mat('b89040', .3, 0, 1, None, .9), 1.4, 1.9, .62, lambda P, z, r: [ball(.09, mat('b89040', .3, 0, 1, None, .9), P(u, v, z), (1, 1, .6)) for u in (-.5, .5) for v in (-.75, .75)] + [ball(.13, mat('b89040', .3, 0, 1, None, .9), P(0, 0, z), (1, 1, .6))])
def playing_cards():
    p = mat('f0e6cc', .7); cols = ('b02020', 'c89820', '2a5a30', 'b02020')
    for i in range(4):
        r = -.45 + .3 * i; x = -.6 + .4 * i; box(.72, 1.25, .02, p, (x, .06 * (2 - abs(i - 1.5)), .05 + .035 * i), (0, 0, -r), 0); m = mat(cols[i], .6)
        for v in (-.3, 0, .3): ball(.1, m, (x + v * math.sin(r), .06 * (2 - abs(i - 1.5)) + v * math.cos(r), .065 + .035 * i), (1, 1, .08))
def chess_set():
    a = mat('e8d8b0', .5, .1, 5); b = mat('4a2c18', .5, .1, 5)
    for i in range(6):
        for j in range(6): box(.36, .36, .12, a if (i + j) % 2 else b, (-.9 + .36 * i, -.9 + .36 * j, .06), bev=.004)
    k = lambda m, x, y, h: (lathe([(0, 0), (.15, 0), (.15, .06), (.07, .14), (.06, h * .6), (.11, h * .72), (.05, h * .8), (0, h * .8)], m, (x, y, .12)), ball(.085, m, (x, y, .12 + h * .86)))
    k(a, -.36, .0, .9); k(b, .36, .36, .9); k(a, .0, -.54, .6); k(b, -.72, .54, .6); k(b, .72, -.18, .6)
def recorder():
    m = mat('8a5a2c', .4, .15, 5, '7a4a20'); d = mat('20120a', 1); o = [(-1.1, -.5, .16), (1.1, .5, .16)]; tube(o, .15, m, 20, lambda t: 1.0 - .25 * t)
    for i in range(6): t = .42 + .085 * i; ball(.05, d, (-1.1 + 2.2 * t, -.5 + 1.0 * t, .29), (1, 1, .3))
    box(.2, .12, .05, d, (-.75, -.34, .3), (0, 0, .42), .01); tube([(-1.12, -.51, .16), (-1.02, -.464, .16)], .18, mat('efe4c8', .4)); tube([(.9, .409, .16), (1.0, .455, .16)], .155, mat('efe4c8', .4))
def adufe():
    box(1.9, 1.9, .3, mat('a87840', .6, .2, 6), (0, 0, .15), (0, 0, .3), .04); box(1.75, 1.75, .04, mat('e6d4aa', .8, .15, 3, 'd8c090'), (0, 0, .31), (0, 0, .3), .02)
    for i in range(4): a = .3 + math.pi / 4 + i * T / 4; ball(.13, mat(('b02838', '2a5a9a')[i % 2], .9, .5, 20), (1.34 * math.cos(a), 1.34 * math.sin(a), .2))
def rag_doll():
    s = mat('ecd4b0', .9, .3, 20); d = mat('a83a3a', .9, .3, 16); ball(.36, s, (0, .85, .3)); lathe([(0, 0), (.62, 0), (.5, .5), (.2, 1.1), (0, 1.1)], d, (0, -.55, .28), (-math.pi / 2, 0, 0)).scale = (1, 1, .55) if False else (1, .6, 1)
    for x in (-1, 1): tube([(.15 * x, .42, .3), (.7 * x, .1, .22)], .1, s); tube([(.2 * x, -.5, .2), (.25 * x, -1.0, .15)], .11, s); ball(.04, mat('201010'), (.13 * x, .9, .65))
    ball(.38, mat('6a4020', .95, .6, 16), (0, .98, .24), (1.05, .9, .9)); tube([(-.1, .72, .63), (0, .69, .645), (.1, .72, .63)], .015, mat('a02020'))
def wooden_top():
    lathe([(0, 0), (.05, .05), (.12, .2), (.75, .8), (.82, 1.0), (.7, 1.15), (.15, 1.2), (.12, 1.7), (.16, 1.75), (0, 1.8)], mat('b07838', .5, .2, 5, '9a6028'), (0, 0, .1), (.35, .25, 0)); 
    for z, c in ((.9, 'b02828'), (1.05, '2a5a8a')): o = ring(.80 if z < 1 else .77, z, .035, mat(c, .5)); o.location = (0, 0, .1); o.rotation_euler = (.35, .25, 0)
def wooden_horse():
    m = mat('b88a50', .6, .2, 5, 'a07238'); box(1.2, .42, .5, m, (0, 0, .85), bev=.14); box(.32, .32, .8, m, (.6, 0, 1.3), (0, .5, 0), .1); box(.55, .28, .28, m, (.95, 0, 1.6), (0, .35, 0), .09); d = mat('5a2a18', .8)
    for x in (-.45, .45):
        for y in (-.14, .14): tube([(x, y, .7), (x * 1.1, y, .22)], .08, m)
    box(1.5, .7, .1, mat('9a3030', .6), (0, 0, .2), bev=.02); tube([(-.6, 0, 1.0), (-.85, 0, .7), (-.85, 0, .5)], .07, d); box(.12, .1, .7, d, (.45, 0, 1.45), (0, .5, 0), .03)
    for x in (-.5, .5):
        for y in (-.4, .4): lathe([(0, -.05), (.2, -.05), (.2, .05), (0, .05)], d, (x, y, .2), (math.pi / 2, 0, 0))
def toledo_dagger():
    s = mat('d8dcde', .12, 0, 1, None, .98); g = GOLD(); w = mat('2a1410', .5, .4, 20); r = .5; c, q = math.cos(r), math.sin(r); P = lambda u, z=.15: (u * c, u * q, z)
    o = tube([P(-.15), P(1.3)], .15, s, 4, lambda t: 1 - .92 * t ** 2); tube([P(-.75), P(-.2)], .1, w); box(.12, .85, .14, g, P(-.17), (0, 0, r), .04); ball(.16, g, P(-.85))
    m = mat('3a1c14', .6, .3, 10); tube([(-.7, -.75, .13), (.75, .05, .13)], .17, m, 12, lambda t: 1 - .5 * t); ball(.1, g, (.78, .07, .13))
def table_knife():
    s = mat('c8ccd0', .2, 0, 1, None, .95); w = mat('7a4a24', .5, .3, 8, 'c8a060'); r = .35; c, q = math.cos(r), math.sin(r)
    box(1.35, .2, .05, s, (.55 * c, .55 * q, .12), (0, 0, r), .02); tube([(-1.0 * c, -1.0 * q, .12), (-.15 * c, -.15 * q, .12)], .13, w, 16, lambda t: .8 + .25 * math.sin(t * 3)); box(.08, .26, .16, s, (-.13 * c, -.13 * q, .12), (0, 0, r), .02)
def scissors():
    s = mat('9aa0a4', .3, .1, 8, None, .95)
    for k in (1, -1): tube([(-.12 * k, -.25, .1 + .04 * k), (0, .1, .1 + .04 * k), (.16 * k, 1.2, .1 + .04 * k)], .09, s, 6, lambda t: 1 - .7 * t); ring(.3, .1 + .04 * k, .065, s, (-.33 * k, -.58))
    ball(.08, s, (0, .1, .18))
def beeswax_candles():
    m = mat('e8c060', .5, .1, 5, 'f0d080'); 
    for i, (x, z) in enumerate(((-.45, .15), (-.15, .15), (.15, .15), (.45, .15), (-.3, .41), (0, .41), (.3, .41))): tube([(x, -1.0, z), (x, 1.0, z)], .15, m); tube([(x, -1.0, z), (x + .02, -1.18, z + .04)], .02, mat('e8e0d0'))
    tube([(.72 * math.cos(a), 0, .28 + .36 * math.sin(a)) for a in [i * T / 30 for i in range(31)]], .045, mat('a83030', .7))
def fine_soap():
    m = mat('e6e0cc', .4, .1, 5, 'd8d2b4')
    for x, y, z, r in ((-.4, .15, .22, .2), (.45, 0, .22, -.15), (0, .05, .62, .5)): box(.8, .55, .38, m, (x, y, z), (0, 0, r), .08); ball(.1, mat('8a9a6a', .6), (x, y, z + .19), (1.6, 1, .1), rot=(0, 0, r))
def majolica_dish():
    lathe([(0, .1), (.55, .1), (.8, .22), (1.2, .36), (1.22, .42), (.8, .30), (.55, .18), (0, .18)], mat('f0ead8', .15, .02, 4), (0, 0, 0), (.3, 0, 0)); b = mat('28508c', .2); y = mat('d89a28', .2)
    for r, z, m in ((1.14, .415, b), (.86, .335, y), (.5, .2, b)): o = ring(r, z, .03, m)  ; o.rotation_euler = (.3, 0, 0)
    for i in range(10): a = i * T / 10; o = ball(.09, b if i % 2 else y, (0, 0, 0), (1, 1, .25)); p = Vector((1.0 * math.cos(a), 1.0 * math.sin(a), .38)); p.rotate(o.matrix_basis.to_euler().__class__((.3, 0, 0))); o.location = p
    for i in range(6): a = i * T / 6; p = Vector((.26 * math.cos(a), .26 * math.sin(a), .19)); o = ball(.12, b, (0, 0, 0), (1.3, .6, .2), rot=(.3, 0, a)); from mathutils import Euler; p.rotate(Euler((.3, 0, 0))); o.location = p
def parrot_feathers():
    for i, (c, r) in enumerate((('c02818', .5), ('1f7a3a', .1), ('2060b0', -.3), ('e0b020', .85))):
        m = mat(c, .6, .3, 20); s = mat('e8e0d0', .5); D = Vector((math.sin(r), math.cos(r), 0)); tube([D * (-1.0) + Vector((0, 0, .1 + .05 * i)), D * 1.2 + Vector((0, 0, .1 + .05 * i))], .022, s, 6); ball(.7, m, tuple(D * .3 + Vector((0, 0, .1 + .05 * i))), (.24, 1.15, .035), rot=(0, 0, -r))
def packet(col, inside, n=26, r=.07, sc=(1, 1, 1)):
    lathe([(0, 0), (.8, 0), (1.0, .35), (.92, .7), (1.02, .85), (.95, .86), (.84, .7), (0, .6)], mat(col, .9, .5, 10, None)); random.seed(7); m = mat(*inside)
    for i in range(n * 3): a = random.random() * T; q = .78 * math.sqrt(random.random()); ball(r, m, (q * math.cos(a), q * math.sin(a), .66 + .22 * (1 - q) + random.random() * .05), sc, 0, 0, (random.random() * 3, random.random() * 3, a))
def pepper_packet(): packet('d8c49a', ('2a201a', .8, .6, 20, '4a3a2a'), 40, .085)
def cloves(): packet('c8b488', ('5a2c14', .7), 26, .07, (.6, .6, 2.0))
def saffron(): packet('e6dcc0', ('c83a10', .6), 40, .03, (.7, .7, 5))
def cinnamon_sticks():
    m = mat('8a4a22', .8, .6, 8, 'a86434')
    for i in range(7): x = -.42 + .28 * (i % 4) + (.14 if i > 3 else 0); z = .15 + (.24 if i > 3 else 0); tube([(x, -1.0 + .06 * (i % 3), z), (x + .02, 1.0 - .05 * (i % 2), z)], .14, m, 10); ball(.075, mat('3a1c0c', 1), (x, -1.0 + .06 * (i % 3) - .01, z), (1, .15, 1))
    for y in (-.4, .45): tube([(.68 * math.cos(a), y, .26 + .34 * math.sin(a)) for a in [i * T / 30 for i in range(31)]], .035, mat('d9c79a', .9))
def sugar_loaf(): lathe([(0, 0), (.62, 0), (.6, .2), (.42, 1.2), (.2, 1.85), (.08, 1.98), (0, 2.0)], mat('f4efe2', .7, .25, 24)); lathe([(.64, 0), (.72, .02), (.66, .6), (.6, .75), (.58, .7), (.62, .1)], mat('4a5a8a', .85, .3, 8)); ball(.16, mat('f4efe2', .7, .3, 16), (.8, -.4, .12), (1, .8, .7), .3, 2)
def marzipan():
    m = mat('e8cf98', .6, .15, 9, 'd8a860'); lathe([(0, 0), (1.1, 0), (1.2, .1), (1.12, .1), (0, .06)], mat('b0633a', .5, .1, 5))
    for i in range(6): a = i * T / 6; ball(.27, m, (.7 * math.cos(a), .7 * math.sin(a), .25), (1.1, .8, .6), .05, i, (0, 0, a)); ball(.08, mat('a02020', .4), (.7 * math.cos(a), .7 * math.sin(a), .42), (1, 1, .6))
    ball(.32, m, (0, 0, .3), (1, 1, .7))
def honey(): 
    lathe([(0, 0), (.6, 0), (.85, .4), (.8, .95), (.55, 1.2), (.62, 1.32), (.5, 1.32), (.45, 1.15), (0, 1.12)], mat('b0683a', .35, .1, 5, '8a4a24')); lathe([(0, 1.14), (.46, 1.14), (.46, 1.19), (0, 1.2)], mat('d8921a', .05)); tube([(.1, 0, 1.1), (.4, .3, 1.75)], .05, mat('a87840', .7)); tube([(.5, -.2, 1.3), (.68, -.32, 1.0), (.78, -.38, .7)], .06, mat('d8921a', .05), 12, lambda t: 1 - .4 * t)
def rhenish_wine(): B.bottle('2a4a20', False); ring(.19, 1.62, .05, mat('d8b040', .4)); box(.6, .03, .4, mat('ece0c0', .9, .1, 5), (-.33, -.6, .55), (0, 0, -.5), 0)
def moscatel():
    lathe([(0, 0), (.55, 0), (.75, .3), (.7, .8), (.35, 1.15), (.2, 1.3), (.24, 1.45), (0, 1.45)], mat('b87a30', .3, .1, 5, '9a5a20')); lathe([(.15, 0), (.17, .18), (0, .2)], mat('b98d5a', .9), (0, 0, 1.42)); tube([(.22, 0, 1.3), (.55, 0, 1.35), (.72, 0, 1.05), (.66, 0, .82)], .07, mat('9a5a20', .3)); g = mat('7a9a30', .25, 0, 1, None, 0, .2)
    for x, y, z in ((-.75, -.5, .14), (-.55, -.65, .14), (-.9, -.68, .14), (-.7, -.8, .14), (-.72, -.62, .36), (-.5, -.85, .14)): ball(.15, g, (x, y, z))
def good_sack(): packet('c8b080', ('a87a40', .9, .3, 14), 30, .09)
def good_bale(): box(1.7, 1.2, 1.0, mat('c8a878', .9, .4, 14, 'b08c58'), (0, 0, .5), (0, 0, .3), .14); s = mat('5a3a20', .9); [tube([(x * math.cos(.3) - v[0] * math.sin(.3), x * math.sin(.3) + v[0] * math.cos(.3), v[1]) for v in ((-.62, .05), (-.62, 1.0), (0, 1.03), (.62, 1.0), (.62, .05))], .05, s) for x in (-.4, .4)]
def good_cask():
    lathe([(0, 0), (.6, 0), (.78, .6), (.8, .85), (.78, 1.1), (.6, 1.7), (.54, 1.7), (.54, 1.62), (0, 1.62)], mat('9a6a38', .7, .4, 5, '7a4e26')); i = mat('5a5a5a', .5, .2, 8, None, .8)
    for z, r in ((.12, .645), (.42, .745), (1.28, .745), (1.58, .645)): ring(r, z, .045, i)
def good_box(): box(1.6, 1.0, .75, mat('8a5a2c', .6, .3, 5, '74481f'), (0, 0, .38), (0, 0, .3), .05); box(1.64, 1.04, .14, mat('7a4c22', .6, .3, 5), (0, 0, .82), (0, 0, .3), .05); box(.24, .06, .26, GOLD(), (.155, -.5, .72), (0, 0, .3), .02)


THINGS = [v for k, v in list(globals().items()) if callable(v) and getattr(v, '__code__', None) and v.__code__.co_filename == __file__ and v.__code__.co_argcount == 0 and k not in ('GOLD', 'SILVER')]

if __name__ == '__main__':
    want = sys.argv[1:]
    for f in THINGS:
        if not want or f.__name__ in want: B.picture(f); print(f.__name__, flush=True)
