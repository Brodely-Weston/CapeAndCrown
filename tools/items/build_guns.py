"""Stage 1.93: the pictures of guns and shot (godot/assets/items/gun_<id>.png, shot_<id>.png), modelled and lit as the other things (build_icons.py).
    python tools/items/build_guns.py [gun_saker ...]        (needs bpy, numpy, Pillow)
Stage 2.18: and guns_<id>.png, a sheet of the same gun in every metal (rows, the poorest first) and every state (columns) of data/guns.json, under the textures of build_gun_metal.py; gun_<id>.png
is the ordinary one of these.
"""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_icons as B
from build_icons import ball, box, lathe, mat, tube
BRONZE, OLD, IRON, OAK, DARK = ('b07a35', '8f5f28'), ('8a6a3c', '5f7a5a'), ('4a4744', '6a4a38'), ('8a6034', '6d4826'), '1c1816'
Y = (0, math.pi / 2, 0)                    # a barrel turned on z lies along x, its muzzle to the right


DATA = json.load(open(os.path.join(B.ROOT, 'godot/data/guns.json'), encoding='utf-8')); LOOK = ['bronze', 'iron', 'pristine']          # what bronze, and iron, is being drawn as, and how kept


def skin(m, dark=1.0):
    """A material under one of the game's sheets of metal."""
    import bpy
    s = LOOK[2]; i = list(DATA['states']).index(s); k = '%s_%s' % (m, s); M = bpy.data.materials.new(k); M.use_nodes = True; nt = M.node_tree; b = nt.nodes['Principled BSDF']; D = os.path.join(B.ROOT, 'godot/assets/textures/guns')
    co = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1.4, 1.4, 1.4); mp.inputs['Rotation'].default_value = (0, 0, 0); nt.links.new(co.outputs['UV'], mp.inputs['Vector'])
    def tex(data):
        from PIL import Image; w = Image.open(os.path.join(D, m + '.png')); q = w.height // 2; one = '/tmp/_metal_%s_%d.png' % (k, data); w.crop((i * q, data * q, i * q + q, data * q + q)).save(one)          # (her square of the sheet)
        n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(one); n.image.colorspace_settings.name = 'Non-Color' if data else 'sRGB'; nt.links.new(co.outputs['UV'], n.inputs['Vector']); return n
    c = tex(False); x = nt.nodes.new('ShaderNodeHueSaturation'); x.inputs['Value'].default_value = dark; nt.links.new(c.outputs[0], x.inputs['Color']); nt.links.new(x.outputs[0], b.inputs['Base Color'])
    n = tex(True); u = nt.nodes.new('ShaderNodeNormalMap'); u.inputs['Strength'].default_value = .5; nt.links.new(n.outputs[0], u.inputs['Color']); nt.links.new(u.outputs[0], b.inputs['Normal'])
    b.inputs['Metallic'].default_value = (.70, .55, .25, .1)[i]; b.inputs['Roughness'].default_value = (.32, .5, .75, .9)[i]; return M


def metal(c): return skin(LOOK[0], 1.0 if c is BRONZE else .8)
def iron(): return skin(LOOK[1])
def oak(): return mat(OAK[0], .75, .35, 4, OAK[1])


def barrel(L, r, m, z=.0, x=-.5, muzzle=1.0, rings=4, knob=True, swell=1.18, bore=.52, cup=None):
    """A gun of length L, r thick at the breech, thinner toward a swelled lip. cup: a wide chambered mouth from this share of its length."""
    p = [(0, -.02), (r * .8, -.02), (r * 1.06, .02), (r * 1.06, .07)]; n = 26
    def at(t): k = r * (1.0 - .36 * t); return k if cup is None or t < cup else r * (cup and 1.0) * muzzle * (1.0 + .06 * (t - cup))
    for i in range(1, n): t = i / n; p.append((at(t), .07 + (L - .07) * t))
    e = at(1) * (swell if cup is None else 1.1); p += [(at(.98), L * .955), (e, L * .985), (e, L), (e * .92, L + .012), (at(1) * bore * 1.06, L + .012), (at(1) * bore, L - .02), (at(1) * bore, L - .30)]
    X = x * L; lathe(p[:-2], m, (X, 0, z), Y); lathe([(0, 0), (at(1) * bore, 0), (at(1) * bore, .004)], mat(DARK, .9), (X + L + .0135, 0, z), Y)
    for i in range(rings): t = (i + .6) / rings * .9; k = at(t); lathe([(k, -.028), (k * 1.12, -.018), (k * 1.12, .018), (k, .028)], m, (X + .07 + (L - .07) * t, 0, z), Y)
    if knob: ball(r * .42, m, (X - r * .55, 0, z)); lathe([(r * .2, 0), (r * .2, r * .6)], m, (X - r * .5, 0, z), Y)
    return X


def trunnions(m, r, z, x, w): lathe([(r, -w), (r, w)], m, (x, 0, z), (math.pi / 2, 0, 0))
def wheel(x, y, z, R, w=.10, spokes=8):
    o, i = oak(), iron(); lathe([(R * .82, -w / 2), (R, -w / 2), (R, w / 2), (R * .82, w / 2), (R * .82, -w / 2)], o, (x, y, z), (math.pi / 2, 0, 0)); lathe([(R * .22, -w), (R * .22, w)], o, (x, y, z), (math.pi / 2, 0, 0))
    for q in (-1, 1): box(R * 1.5, .02, R * .16, i, (x, y + q * w * .55, z), (0, .5, 0), .005); box(R * 1.5, .02, R * .16, i, (x, y + q * w * .55, z), (0, .5 + math.pi / 2, 0), .005)      # (solid, as on shipboard, with iron straps)


def carriage(L, r, z, x=-.12, R=.42):
    """Two cheeks, a trail to the deck and a pair of wheels: a ship's gun of 1500."""
    o = oak(); w = r * 1.35
    for s in (-1, 1):
        tube([(x + .55, s * w, z - r * .3), (x, s * w, z - r * .35), (x - .55, s * w, z - .34), (x - L * .62, s * w * .8, .10)], .085, o, 4)
    box(.10, w * 2, .10, o, (x - L * .5, 0, .2)); lathe([(.05, -w * 1.9), (.05, w * 1.9)], iron(), (x + .12, 0, R), (math.pi / 2, 0, 0))
    for s in (-1, 1): wheel(x + .12, s * w * 1.8, R, R)
def truck(L, r, z, x=-.1):
    """A low bed on four small wheels."""
    o = oak(); w = r * 1.3
    for s in (-1, 1): box(L * .62, .10, z * .62, o, (x, s * w, z * .62)); [lathe([(0, -.05), (z * .26, -.05), (z * .26, .05), (0, .05)], o, (x + q * L * .22, s * (w + .11), z * .26), (math.pi / 2, 0, 0)) for q in (-1, 1)]
    box(L * .55, w * 1.9, .07, o, (x, 0, z * .42))
def swivel(m, z, x, r):
    """The fork it turns in, on a stump of rail, and the pole it is aimed by."""
    i = iron(); tube([(x, -r * 1.35, z + .03), (x, -r * 1.35, z - .20), (x, 0, z - .34), (x, r * 1.35, z - .20), (x, r * 1.35, z + .03)], .035, i, 10); lathe([(.045, 0), (.045, .30)], i, (x, 0, z - .62)); box(1.5, .26, .22, oak(), (x, 0, z - .68)); trunnions(m, .045, z, x, r * 1.5)
def chamber(m, X, r, z, c):
    """An open breech with a mug of powder wedged in it, a handle on the mug."""
    for s in (-1, 1): box(.42, r * .32, r * 1.1, m, (X - .16, s * r * .95, z), bev=.02)
    box(.09, r * 2.2, r * 1.2, m, (X - .40, 0, z), bev=.02); lathe([(0, 0), (r * .72, 0), (r * .76, .05), (r * .66, .30), (0, .30)], c, (X - .32, 0, z + r * .1), Y); tube([(X - .22, 0, z + r * .7), (X - .22, 0, z + r * 1.6), (X - .06, 0, z + r * 1.6), (X - .06, 0, z + r * .7)], .022, c, 8)
def tail(m, X, z, n=.75): tube([(X, 0, z), (X - n * .6, 0, z + .01), (X - n, 0, z + .06)], .032, m, 10, lambda t: 1.1 - .4 * t); ball(.05, m, (X - n, 0, z + .06))


def gun_berco(): m = metal(BRONZE); X = barrel(1.5, .13, m, .95, -.3, rings=3, knob=False); chamber(m, X, .13, .95, iron()); swivel(m, .95, X + .62, .13); tail(m, X - .42, .95)
def gun_serpentine(): m = iron(); X = barrel(2.5, .085, m, .95, -.45, rings=9, knob=False); chamber(m, X, .10, .95, m); swivel(m, .95, X + 1.0, .10); tail(m, X - .42, .95, .6)
def gun_falconet(): m = metal(BRONZE); barrel(2.1, .125, m, .62, -.5, rings=3); trunnions(m, .05, .62, .0, .22); carriage(2.1, .14, .62, 0, .40)
def gun_falcon(): m = metal(BRONZE); X = barrel(1.9, .16, m, .66, -.4, rings=4, knob=False); chamber(m, X, .16, .66, iron()); carriage(2.1, .17, .66, -.1, .42)
def gun_bombard():
    m = iron(); L = 1.9; X = -.85; lathe([(.27, 0), (.27, L), (.19, L), (.19, L - .3)][:3], m, (X, 0, .62), Y); lathe([(0, 0), (.185, 0), (.185, .004)], mat(DARK, .9), (X + L + .002, 0, .62), Y)
    for i in range(12): lathe([(.27, -.045), (.315, -.035), (.315, .035), (.27, .045)], m, (X + .07 + i * (L - .12) / 11, 0, .62), Y)
    lathe([(0, 0), (.17, 0), (.18, .45), (0, .45)], m, (X - .46, 0, .62), Y); o = oak(); box(3.1, .62, .34, o, (-.05, 0, .28)); box(.16, .62, .5, o, (X - .56, 0, .55))
    for x in (-.5, .45): tube([(x, -.33, .3), (x, -.30, .75), (x, 0, .95), (x, .30, .75), (x, .33, .3)], .03, m, 8)
def gun_camelete(): m = metal(OLD); barrel(1.45, .20, m, .62, -.45, muzzle=1.28, rings=3, cup=.38, bore=.74); trunnions(m, .06, .62, .05, .30); carriage(1.8, .24, .62, 0, .38)
def gun_camelo(): m = metal(BRONZE); barrel(1.7, .27, m, .72, -.45, muzzle=1.36, rings=4, cup=.36, bore=.76); trunnions(m, .08, .72, .05, .42); carriage(2.0, .34, .72, 0, .44)
def gun_saker(): m = metal(BRONZE); barrel(2.6, .185, m, .70, -.48, rings=5); trunnions(m, .06, .70, .0, .30); carriage(2.5, .20, .70, 0, .46)
def gun_demiculverin(): m = metal(OLD); barrel(2.8, .22, m, .74, -.48, rings=6); trunnions(m, .07, .74, .0, .34); carriage(2.7, .24, .74, 0, .48)
def gun_culverin(): m = metal(BRONZE); barrel(3.3, .24, m, .78, -.48, rings=8); trunnions(m, .08, .78, -.05, .38); carriage(3.1, .26, .78, 0, .52)
def gun_basilisk(): m = metal(OLD); barrel(4.2, .235, m, .74, -.5, rings=11, swell=1.4); trunnions(m, .08, .74, -.2, .36); carriage(3.8, .26, .74, -.2, .50)
def gun_courser(): m = metal(BRONZE); barrel(3.0, .36, m, .66, -.5, rings=4, bore=.6); o = oak(); [box(4.0, .22, .34, o, (-.35, s * .46, .30)) for s in (-1, 1)]; [box(.24, 1.14, .16, o, (x, 0, .12)) for x in (-1.9, -.6, .7)]; trunnions(m, .10, .60, .0, .56)
def gun_zarbzan(): m = metal(BRONZE); barrel(2.0, .15, m, .66, -.46, rings=2, swell=1.35); trunnions(m, .05, .66, .0, .26); carriage(2.1, .17, .66, 0, .50)
def gun_cetbang():
    m = metal(OLD); X = barrel(1.45, .12, m, .95, -.3, rings=5, knob=False, swell=1.55); chamber(m, X, .13, .95, m); swivel(m, .95, X + .60, .13); tail(m, X - .42, .95, .85); tube([(X + .2, 0, 1.06), (X + .3, 0, 1.22), (X + .45, 0, 1.22), (X + .5, 0, 1.06)], .03, m, 8)
def gun_lela(): m = metal(BRONZE); X = barrel(2.0, .12, m, .95, -.4, rings=6, knob=False, swell=1.6); swivel(m, .95, X + .85, .12); tail(m, X, .95, .7); [ball(.045, m, (X + .55 + i * .16, 0, 1.08), (1.6, .6, 1)) for i in range(4)]
def gun_bowlmouth():
    m = metal(OLD); lathe([(0, 0), (.24, 0), (.27, .06), (.22, .12), (.22, .5), (.30, .56), (.30, .64), (.22, .70), (.22, 1.0), (.36, 1.15), (.44, 1.42), (.46, 1.5), (.40, 1.5), (.30, 1.2)][:-1], m, (-.8, 0, .56), (0, math.pi / 2 - .12, 0)); lathe([(0, 0), (.38, 0), (.38, .004)], mat(DARK, .9), (.69, 0, .741), (0, math.pi / 2 - .12, 0)); ball(.30, mat('b5ab98', .95, .5, 8, '948a78'), (.72, 0, .75)); o = oak(); box(2.0, .72, .2, o, (-.1, 0, .12)); box(.34, .7, .36, o, (.25, 0, .3)); box(.3, .7, .26, o, (-.55, 0, .3))
def gun_general():
    m = iron(); barrel(2.4, .22, m, .60, -.5, rings=1, swell=1.1, bore=.55); [lathe([(.18, -.06), (.27, -.05), (.27, .05), (.18, .06)], m, (-.95 + i * .36, 0, .60), Y) for i in range(6)]; truck(2.4, .22, .60)
def gun_hwangja(): m = metal(OLD); barrel(1.7, .15, m, .56, -.5, rings=6, swell=1.05, knob=False); [tube([(x, 0, .70), (x + .06, 0, .84), (x + .20, 0, .84), (x + .26, 0, .70)], .026, m, 8) for x in (-.3,)]; truck(1.9, .16, .56)
def gun_jija(): m = metal(BRONZE); barrel(2.2, .23, m, .62, -.5, rings=9, swell=1.04, knob=False, bore=.6); [tube([(x, 0, .82), (x + .06, 0, 1.0), (x + .24, 0, 1.0), (x + .30, 0, .82)], .032, m, 8) for x in (-.7, .1)]; truck(2.3, .24, .62)


# ---- Stage 2.81: the guns of tools/data/guns_table.py: the very models that stand on the ships (tools/blender/build_ship_guns.py), under the same metals as the others
sys.path.insert(0, os.path.join(B.ROOT, 'tools/blender')); import build_ship_guns as SG; from mathutils import Matrix


def modelled(k, t):
    def gun():
        g = SG.Gun(); g.M = Matrix.Identity(4); SG.table_gun(k, t)(g); g.build('gun', [metal(BRONZE), metal(OLD), iron(), oak(), mat(DARK, .9), skin('iron'), mat('7a2f22', .8, .3, 5, '5e2219')], None)
    gun.__name__ = 'gun_' + k; return gun


for k_, t_ in SG.TABLE.items(): globals()['gun_' + k_] = modelled(k_, t_)
def pile(m, r, rough=0.0):
    for i, (x, y, z) in enumerate([(-1, -.58, 1), (1, -.58, 1), (0, 1.15, 1), (0, 0, 2.63)]): ball(r, m, (x * r, y * r, z * r), rough=rough, seed=i * 3, rot=(i, i * 2, 0))
def shot_stone(): pile(mat('b9ae9a', .95, .6, 9, '978c78'), .6, .035)
def shot_iron(): pile(mat('3a3a3c', .45, .25, 12, '5a4238', .75), .56, .008)
def shot_lead(): pile(mat('868a92', .5, .3, 10, '6a6e76', .8), .42, .02); box(.34, .34, .34, mat('6a4030', .8, .4, 9, '3a2a26', .5), (1.15, -.75, .17), (0, 0, .5), .02)
def shot_bar():
    m = mat('3a3a3c', .45, .25, 12, '5a4238', .75)
    for y, a in ((-.55, .25), (.6, -.3)): c, s = math.cos(a), math.sin(a); tube([(-.7 * c, y - .7 * s, .42), (.7 * c, y + .7 * s, .42)], .11, m, 12); [ball(.42, m, (q * .95 * c, y + q * .95 * s, .42)) for q in (-1, 1)]
def shot_hail():
    ball(.8, mat('b79f72', .95, .5, 16, 'a08a5e'), (-.35, .2, .62), (1, 1, .85), .10, 4); tube([(-.35, .2, 1.2), (-.33, .2, 1.5), (-.2, .15, 1.62)], .20, mat('b79f72', .95, .5, 16, 'a08a5e'), 14, lambda t: 1 - .1 * t if t > .5 else 1.1 - t * .8); lathe([(.2, -.05), (.25, 0), (.2, .05)], mat('5a3a22', .9), (-.34, .2, 1.33))
    f = mat('4a4a4c', .5, .3, 9, '6a5a50', .4); g = mat('9a8f7e', .9, .4, 8)
    for i in range(16): a = i * 2.4; q = .16 + .14 * math.sqrt(i) ; (ball if i % 3 else lambda r, m, at, **k: box(.17, .17, .17, m, at, (a, .3, a), .02))(.10, f if i % 2 else g, (.62 + q * math.cos(a), -.62 + q * math.sin(a) * .8, .10))
def shot_fire():
    t = mat('4a3320', .95, .9, 7, '2a1c12'); ball(.72, t, (0, 0, .74), rough=.05, seed=2); r = mat('b99a62', .95, .4, 20)
    for k in range(3): tube([(.74 * math.cos(q) * math.cos(k * 1.05), .74 * math.cos(q) * math.sin(k * 1.05), .74 + .74 * math.sin(q)) for q in [i * math.tau / 40 for i in range(41)]], .04, r, 8)
    import bpy; f = bpy.data.materials.new('f'); f.use_nodes = True; n = f.node_tree.nodes['Principled BSDF']; n.inputs['Base Color'].default_value = (1, .35, .04, 1); n.inputs['Emission Color'].default_value = (1, .30, .03, 1); n.inputs['Emission Strength'].default_value = 1.1
    y = f.copy(); y.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value = (1, .75, .2, 1); y.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value = 1.6
    for x, h, w, m in ((-.22, .75, .20, f), (.05, 1.15, .27, f), (.3, .7, .19, f), (.04, .62, .15, y)): lathe([(w * math.sin(math.pi * u ** .62) ** .9 * (1 - .25 * u), h * u) for u in [k / 16 for k in range(17)]], m, (x, -.12 if m is y else .05, 1.28))


THINGS = [f for n, f in list(globals().items()) if n.startswith(('gun_', 'shot_')) and callable(f)]
CELL = 128


def sheet(f):
    """Every metal by every state."""
    from PIL import Image
    id = f.__name__[4:]; fam = DATA['guns'][id]['metal']; ms = sorted((m for m in DATA['metals'] if DATA['metals'][m]['family'] == fam), key=lambda m: DATA['metals'][m]['rank']); ss = list(DATA['states']); o = Image.new('RGBA', (CELL * len(ss), CELL * len(ms))); one = os.path.join(B.OUT, 'gun_%s.png' % id); plain = None
    for y, m in enumerate(ms):
        for x, s in enumerate(ss):
            LOOK[:] = [m if fam == 'bronze' else 'bronze', m if fam != 'bronze' else 'iron', s]; B.picture(f); im = Image.open(one).convert('RGBA'); o.paste(im.resize((CELL, CELL), Image.LANCZOS), (x * CELL, y * CELL))
            if m == fam and s == 'pristine': plain = im.copy()
    plain.save(one); o.quantize(256, method=Image.Quantize.FASTOCTREE).save(os.path.join(B.OUT, 'guns_%s.png' % id)); LOOK[:] = ['bronze', 'iron', 'pristine']


if __name__ == '__main__':
    want = sys.argv[1:]
    for f in THINGS:
        if not want or f.__name__ in want: (sheet if f.__name__.startswith('gun_') else B.picture)(f); print(f.__name__, flush=True)
