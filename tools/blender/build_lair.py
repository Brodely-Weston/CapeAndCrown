"""Stage 2.39: what stands in a pirates' lair, and what floats where a ship has gone down -> godot/assets/models/lair.glb (scripts/lair_view.gd, scripts/loot_view.gd take the pieces by name).
    python3 tools/blender/build_lair.py
Huts knocked together out of wreckage and old sails, a lookout on poles, a palisade, a jetty, stolen goods in heaps, a boat turned over, the ribs of a prize that was broken up for the rest.
(No skull and crossbones: that came two hundred years later. Theirs is a plain dark flag.) Z up, front to -Y."""
import bpy, math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tw_common import *
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/models/lair.glb')
bpy.ops.wm.read_factory_settings(use_empty=True)
wd, wdn = planks_tex('lair_wood', 256, 8, (0.42, 0.32, 0.22), var=0.45, seed=31)
N = ['Wood', 'Pole', 'Canvas', 'Rope', 'Iron', 'Stone', 'Sack', 'FlagDark', 'Dark', 'Ember', 'Red', 'Gold', 'Cloth']
M = [material('LairWood', img=wd, normal=wdn), material('LairPole', (0.33, 0.24, 0.16)), material('Canvas_Old', (0.62, 0.55, 0.42)), material('Rope', (0.55, 0.45, 0.30)), material('Iron', (0.13, 0.12, 0.12), metal=0.4),
     material('LairStone', (0.42, 0.40, 0.37)), material('LairSack', (0.66, 0.56, 0.38)), material('Flag_Dark', (0.10, 0.035, 0.04)), material('Dark', (0.05, 0.045, 0.04)), material('Glass_Ember', (0.9, 0.3, 0.06), emit=(1.0, 0.32, 0.05)), material('LairRed', (0.45, 0.10, 0.08)), material('LairGold', (0.85, 0.62, 0.2)), material('LairCloth', (0.028, 0.008, 0.010))]
m = lambda n: N.index(n)
R = np.random.default_rng(1502)
BARREL = [(0.001, 0)] + [(0.27 + 0.06 * math.sin(i / 8 * math.pi), i / 8 * 0.82) for i in range(9)] + [(0.001, 0.82)]

def cask(b, x, y, z=0, rot=(0, 0, 0)):
    b.lathe((x, y, z), BARREL, m('Wood'), 10, rot=rot)
    Q = rot_matrix(rot)
    for h in (0.16, 0.66): b.torus(tuple(Vector((x, y, z)) + Q @ Vector((0, 0, h))), 0.315, 0.018, m('Iron'), 12, 4, rot=rot)

def post(b, x, y, h, r=0.09, lean=0.0, z=-0.6): b.cyl((x, y, z), (x + lean, y + R.uniform(-.05, .05), h), r, r * .8, m('Pole'), 6)

def hut(name, w, d, h, seed):
    b = MB(); g = np.random.default_rng(seed)
    for x in (-w/2, 0, w/2):
        for y in (-d/2, d/2): post(b, x, y, h + (0.0 if y < 0 else 0.0))
    for y, door in ((-d/2, True), (d/2, False)):                                   # walls of ships' planking, no two boards alike
        z = 0.1
        while z < h - .1:
            t = g.uniform(.24, .36)
            for x0, x1 in (((-w/2 - .1, -.55), (.55, w/2 + .1)) if door and z < 1.85 else ((-w/2 - g.uniform(0, .3), w/2 + g.uniform(0, .3)),)):
                b.box(((x0 + x1) / 2, y + g.uniform(-.03, .03), z + t/2), (x1 - x0, .06, t * .93), m('Wood'), (g.uniform(-.02, .02), g.uniform(-.015, .015), 0), 1.6)
            z += t
    for x in (-w/2, w/2):
        z = 0.1
        while z < h - .1:
            t = g.uniform(.24, .36); b.box((x, g.uniform(-.05, .05), z + t/2), (.06, d + g.uniform(0, .3), t * .93), m('Wood'), (g.uniform(-.015, .015), 0, 0), 1.6); z += t
    b.box((0, d/2 - .3, .9), (1.05, .05, 1.75), m('Dark'))
    top = h + w * .30                                                               # the roof: an old sail over a ridge pole, sagging
    b.cyl((0, -d/2 - .5, top), (0, d/2 + .5, top), .08, .08, m('Pole'), 6)
    for y in (-d/2, d/2): b.cyl((0, y, h - .2), (0, y, top), .07, .06, m('Pole'), 5)
    for sg in (1, -1):
        rows = []
        for i in range(5):
            f = i / 4; rows.append([(sg * f * (w/2 + .55), y, top + .06 + (h - .15 - top) * f - .22 * math.sin(f * math.pi) * (1 + .4 * math.sin(y * 2.1 + seed))) for y in np.linspace(-d/2 - .6, d/2 + .6, 7)])
        b.grid(rows if sg < 0 else [list(reversed(r)) for r in rows], m('Canvas'))
        for y in (-d/2 - .3, 0, d/2 + .3): b.cyl((sg * (w/2 + .5), y, h - .1), (sg * (w/2 + 1.3), y, -.3), .02, .02, m('Rope'), 4, False)
    return b.build(name, M)

hut('Lair_Hut_A', 5.2, 6.4, 2.3, 3); hut('Lair_Hut_B', 4.0, 4.6, 2.1, 8)

b = MB(); H = 8.5                                                                   # the lookout
for x in (-1, 1):
    for y in (-1, 1): b.cyl((x * 1.6, y * 1.6, -1), (x * .95, y * .95, H), .14, .1, m('Pole'), 6)
for z in (2.4, 5.2):
    k = 1.6 - .65 * (z + 1) / (H + 1)
    for a, c in (((-k, -k), (k, -k)), ((k, -k), (k, k)), ((k, k), (-k, k)), ((-k, k), (-k, -k))): b.cyl((*a, z), (*c, z + 1.5), .05, .05, m('Pole'), 5); b.cyl((*c, z), (*a, z + 1.5), .05, .05, m('Pole'), 5)
b.box((0, 0, H - 1.0), (2.7, 2.7, .1), m('Wood'), uv_scale=1.4)
for x, y, sx, sy in ((0, -1.3, 2.7, .05), (0, 1.3, 2.7, .05), (-1.3, 0, .05, 2.7), (1.3, 0, .05, 2.7)): b.box((x, y, H - .55), (sx, sy, .75), m('Wood'), uv_scale=1.2)
for x in (-1.2, 1.2):
    for y in (-1.2, 1.2): b.cyl((x, y, H - 1), (x, y, H + 1.1), .06, .05, m('Pole'), 5)
b.lathe((0, 0, H + 1.0), [(2.1, 0), (0.001, 1.2)], m('Canvas'), 8)
b.cyl((0, 0, H + 2.1), (0, 0, H + 6.0), .06, .035, m('Pole'), 5)
for i in range(16): b.box((0, -1.62 + .036 * i, .1 + i * .46), (.5, .05, .05), m('Pole'))
for x in (-.25, .25): b.cyl((x, -1.68, -.4), (x, -1.02, H - .9), .035, .035, m('Pole'), 5)
b.build('Lair_Tower', M)

b = MB()                                                                            # its flag (and a corsair's, floating: a trophy): x from the staff
b.grid([[(x, 0, .55 * (1 - x / 2.8) * s - .1 * x * .3) for s in (1, -1)] for x in np.linspace(0, 2.6, 9)], m('FlagDark')); b.build('Lair_Flag', M)

b = MB()                                                                            # 4 m of palisade
for i in range(12):
    x = -2 + (i + .5) * 4 / 12; h = R.uniform(1.9, 2.5); b.cyl((x, R.uniform(-.05, .05), -.9), (x + R.uniform(-.06, .06), R.uniform(-.06, .06), h), .15, .13, m('Pole'), 6, False); b.cyl((x, 0, h), (x, 0, h + .32), .13, .01, m('Pole'), 6, False)
b.box((0, .16, 1.3), (4, .08, .16), m('Wood')); b.build('Lair_Palisade', M)

b = MB()                                                                            # the jetty: 16 m out from the origin along -Y, its deck at 0
for k in range(9):
    y = -k * 2
    for x in (-1.0, 1.0): b.cyl((x, y, -7), (x + R.uniform(-.06, .06), y, .35 if k % 2 else .8), .13, .11, m('Pole'), 6)
    b.box((0, y, -.16), (2.3, .14, .14), m('Wood'))
y = .4
while y > -16.3:
    w = R.uniform(.24, .34)
    if R.random() > .06: b.box((R.uniform(-.06, .06), y - w/2, R.uniform(-.02, .02)), (2.2 + R.uniform(-.15, .2), w * .92, .06), m('Wood'), (0, 0, R.uniform(-.03, .03)), 1.5)
    y -= w
b.build('Lair_Jetty', M)

b = MB()                                                                            # the fire
for i in range(11): a = i / 11 * math.tau; b.blob((math.cos(a) * .85, math.sin(a) * .85, .08), (.2, .18, .17), m('Stone'), 0, i)
for i in range(6): a = i / 6 * math.tau + .3; b.cyl((math.cos(a) * .7, math.sin(a) * .7, .06), (math.cos(a + 2.6) * .15, math.sin(a + 2.6) * .15, .42), .07, .06, m('Dark'), 5)
b.lathe((0, 0, .02), [(.55, 0), (.4, .12), (0.001, .16)], m('Ember'), 8)
for a in (0, math.pi): b.cyl((math.cos(a) * 1.1, math.sin(a) * 1.1, -.2), (0, 0, 1.7), .045, .04, m('Pole'), 5)
b.lathe((0, 0, .62), [(0.001, 0), (.24, .06), (.29, .26), (.22, .4)], m('Iron'), 10); b.cyl((0, 0, 1.0), (0, 0, 1.68), .012, .012, m('Iron'), 4)
for s, L in ((0, 1.9), (2.1, 1.7), (4.2, 1.8)): b.cyl((math.cos(s) * 2.2 - math.sin(s) * L/2, math.sin(s) * 2.2 + math.cos(s) * L/2, .2), (math.cos(s) * 2.2 + math.sin(s) * L/2, math.sin(s) * 2.2 - math.cos(s) * L/2, .2), .2, .19, m('Pole'), 7)
b.build('Lair_Fire', M)

b = MB()                                                                            # goods that belong to somebody else
for x, y, z, r in ((0, 0, .4, .1), (.95, .15, .4, -.2), (.4, .1, 1.18, .3), (-.2, 1.0, .35, .5)): b.box((x, y, z), (.8, .8, .78), m('Wood'), (0, 0, r), 0.9)
for x, y in ((-1.1, .1), (-1.0, -.6), (-1.75, -.2), (1.9, -.3)): cask(b, x, y)
cask(b, 1.5, -1.1, .32, (math.pi / 2, 0, .6)); cask(b, -.4, -1.2, .32, (math.pi / 2, 0, -.4))
for i, (x, y, z) in enumerate(((2.3, .6, .2), (2.6, 1.0, .2), (2.35, .9, .5), (-1.9, .8, .2))): b.blob((x, y, z), (.42, .3, .22), m('Sack'), 1, 40 + i, .06)
b.box((.2, -1.0, .22), (.85, .5, .4), m('Red')); b.lathe((.2 - .42, -1.0, .42), [(.25, 0), (.25, .85)], m('Red'), 10, rot=(0, math.pi / 2, 0))
for x in (-.1, .5): b.box((x, -1.0, .42), (.07, .54, .5), m('Gold'))
b.build('Lair_Loot', M)

def hull(b, L, B, D, up, mat):                                                      # a small boat; up: +1 on her keel, -1 turned over
    P = []
    for i in range(11):
        t = i / 10; w = B/2 * math.sin(math.pi * min(1, (t * .92 + .04))) ** .6; sh = D * (1 + .35 * (2 * t - 1) ** 2); row = []
        for j in range(9): a = (j / 8 - .5) * math.pi; row.append((w * math.sin(a), (t - .5) * L, up * (sh - sh * math.cos(a) ** .8)))
        P.append(row)
    b.grid(P if up > 0 else [list(reversed(r)) for r in P], mat, lambda i, j: [(i * .4, j * .12), (i * .4 + .4, j * .12), (i * .4 + .4, j * .12 + .12), (i * .4, j * .12 + .12)])
b = MB(); hull(b, 5.6, 1.7, .72, -1, m('Wood')); 
for i in range(len(b.v)): b.v[i].z += .98
b.cyl((0, -2.75, .82), (0, 2.75, .82), .05, .05, m('Pole'), 5); b.build('Lair_Boat', M)

b = MB(); L = 15                                                                    # what is left of a prize: keel, stem and ribs
b.box((0, 0, .1), (.35, L, .4), m('Wood'), (0, .06, 0), 1.5)
for i in range(13):
    if i in (4, 9): continue
    t = i / 12; w = 2.3 * math.sin(math.pi * (t * .86 + .07)) ** .6; h = 2.6 + 1.1 * (2 * t - 1) ** 2
    for sg in (1, -1):
        cut = R.uniform(.45, 1.0) if sg > 0 else R.uniform(.7, 1.0); n = 6
        b.tube([(sg * w * math.sin(min(1.0, k / n * 1.25) * math.pi / 2), (t - .5) * L, .15 + h * (k / n) ** 1.7 * 1.0) for k in range(max(3, int(n * cut)) + 1)], .11, m('Pole'), 5)
for z, w in ((.75, 1.9), (1.05, 2.05)): b.box((-w, .3, z), (.06, L * .55, .26), m('Wood'), (0, -.3, 0), 1.5)
b.tube([(0, -L/2, .1), (0, -L/2 - .9, 1.0), (0, -L/2 - 1.3, 2.6), (0, -L/2 - 1.35, 3.6)], .16, m('Wood'), 6); b.build('Lair_Ribs', M)

b = MB(); cask(b, -.41, 0, 0, (0, math.pi / 2, 0)); b.build('Float_Cask', M)
b = MB(); b.box((0, 0, 0), (.95, .75, .7), m('Wood'), uv_scale=.9)
for x in (-.36, .36): b.box((x, 0, 0), (.09, .79, .74), m('Pole'))
b.build('Float_Crate', M)
b = MB(); b.box((0, 0, 0), (3.2, .3, .07), m('Wood'), (0, 0, .05), 1.4); b.box((.5, .35, -.02), (2.1, .26, .07), m('Wood'), (0, 0, -.12), 1.4); b.cyl((-1.3, .1, .06), (1.0, .55, .06), .02, .02, m('Rope'), 4); b.build('Float_Plank', M)
b = MB(); b.cyl((-2.4, 0, 0), (2.2, 0, 0), .11, .06, m('Pole'), 7); b.tube([(1.0, 0, .05), (1.6, .4, .05), (2.4, .3, .02)], .02, m('Rope'), 4)
b.grid([[(x, y * .9 + .12, .16 + .05 * math.sin(x * 4 + y * 3)) for y in (0, .5, 1, 1.5)] for x in np.linspace(-1.9, .5, 8)], m('Cloth')); b.build('Float_Flag', M)
export_glb(OUT)
