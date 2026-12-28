"""Stage 2.33: what stands in streets, markets, yards and gardens."""
from work import *


# ---- the market
def ware(t, x, y, z, w, d, k, c, c2=None):
    """A share of a stall's board (w x d) covered with one kind of goods."""
    if k == 'heap': t.dome(x, y, z, w * .44, d * .40, .13, c, 8, 1)
    elif k == 'basket': t.basket(x, y, z, min(w, d) * .92, .15, c2 or 'weave', c, 8, heap=.14)
    elif k == 'flat': t.b(x, y, z, w * .92, d * .86, .05, c)
    elif k == 'tray': t.b(x, y, z, w * .94, d * .9, .05, c2 or 'oak'); t.b(x, y, z + .045, w * .84, d * .78, .025, c)
    elif k == 'pots': [t.pot(x + dx * w * .22, y + dy * d * .22, z, .19, .20 + .05 * ((i + 1) % 2), (c, c2 or c)[i % 2], ('jar', 'round', 'vase', 'bottle')[i], 6) for i, (dx, dy) in enumerate(((-1, 1), (1, 1), (-1, -1), (1, -1)))]
    elif k == 'bowls': [t.pot(x + dx * w * .22, y + dy * d * .22, z + .05 * v, .19, .08, (c, c2 or c)[(i + v) % 2], 'bowl', 7) for i, (dx, dy) in enumerate(((-1, 1), (1, 1), (0, -1))) for v in range(2)]
    elif k == 'plates': [t.cyl((x + dx * w * .22, y + dy * d * .22, z + .03 * v), (x + dx * w * .22, y + dy * d * .22, z + .03 * v + .025), .10, .13, (c, c2 or c)[(i + v) % 2], 8) for i, (dx, dy) in enumerate(((-1, 1), (1, 1), (0, -1))) for v in range(3)]
    elif k == 'cloth': [t.b(x, y + (i - .5) * d * .42, z + .075 * v, w * .8, d * .38, .07, (c, c2 or c)[(i + v) % 2]) for i in range(2) for v in range(2 + i)]
    elif k == 'rolls': [t.roll((x - w * .38 + w * .25 * i, y - d * .42, z + .065), (x - w * .38 + w * .25 * i, y + d * .42, z + .065), .062, (c, c2 or c)[i % 2], None, 7) for i in range(4)]
    elif k == 'loaves': [t.dome(x + dx * w * .23, y + dy * d * .25, z, .12, .10, .09, c, 7, 1) for dx in (-1, 1) for dy in (-1, 0, 1)]
    elif k == 'fish': [t.blob((x + (i - 1.5) * w * .22, y, z + .03), (.045, d * .38, .035), c, 6) for i in range(4)]
    elif k == 'jars': [t.pot(x + (i - .5) * w * .46, y, z, .27, .32, (c, c2 or c)[i], 'jar', 8, lid='cream') for i in range(2)]
    elif k == 'meat': [t.blob((x + (i - .5) * w * .44, y, z + .07), (.12, .16, .08), c, 7) for i in range(2)]
    elif k == 'cages': [(t.b(x, y, z + .28 * i, w * .7, d * .7, .02, 'bamboo'), [t.b(x + a * w * .33, y + b * d * .33, z + .28 * i, .02, .02, .26, 'bamboo') for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b], t.b(x, y, z + .28 * i + .25, w * .7, d * .7, .02, 'bamboo')) for i in range(1)]; t.blob((x, y, z + .12), (.09, .14, .10), c, 6)
    elif k == 'metal': t.pot(x - w * .2, y, z, .2, .2, c, 'kettle', 8); t.pot(x + w * .22, y + .08, z, .22, .06, c, 'dish', 8); t.lathe((x + w * .2, y - .14, z), [(.06, 0), (.02, .03), (.02, .20), (.05, .22)], c, 7)
    elif k == 'beads': t.b(x, y, z, w * .9, d * .86, .03, c2 or 'indigo'); [t.torus((x + dx * w * .22, y + dy * d * .2, z + .04), .085, .014, c if (i % 2) else ('spond' if MATS.region in ('latin', 'north') else 'gold'), 8, 3, up='z') for i, (dx, dy) in enumerate(((-1, 1), (1, 1), (-1, -1), (1, -1)))]
    elif k == 'box': [t.b(x + (i - .5) * w * .46, y, z, w * .40, d * .6, .16, (c, c2 or c)[i]) for i in range(2)]
    elif k == 'knives': t.b(x, y, z, w * .9, d * .86, .02, c2 or 'redcl' if MATS.region in ('europe', 'islam', 'africa', 'east') else 'mat'); [(t.b(x + (i - 1.5) * w * .2, y - .04, z + .02, .035, d * .4, .012, c), t.b(x + (i - 1.5) * w * .2, y + d * .22, z + .02, .03, .12, .025, 'darkw')) for i in range(4)]
    elif k == 'books': [t.b(x, y + .02 * v, z + .05 * v, w * .5, d * .6, .045, (c, c2 or 'paper')[v % 2]) for v in range(4)]
def stall(t, W=2.7, roof='strr', wares=(('basket', 'fruit'),), kind='awning', mat='oak', cloth=None, D=.86, h=.84, back=2.35, front=2.05, hang=()):
    """A trader's stand, its goods toward -y, and room for the trader behind."""
    if kind != 'mat': t.bb(0, -.45, h - .05, W, D, .05, mat, skip=''); [t.b(i * (W / 2 - .10), -.45 + j * (D / 2 - .08), 0, .07, .07, h - .05, mat) for i in (-1, 1) for j in (-1, 1)]; t.poly([(-W / 2, -.45 - D / 2 - .004, .22), (W / 2, -.45 - D / 2 - .004, .22), (W / 2, -.45 - D / 2 - .004, h), (-W / 2, -.45 - D / 2 - .004, h)], cloth, None, None, True) if cloth else [t.b(0, -.45 - D / 2 + .05, h - .16, W - .2, .03, .11, mat)]; z = h
    else: t.bb(0, -.45, 0, W, D + .3, .02, mat); z = .02
    n = len(wares); [ware(t, -W / 2 + W * (i + .5) / n, -.45, z, W / n * .96, D * .94, *q) for i, q in enumerate(wares)]
    X = W / 2 - .02; pm = mat if mat in WOODY and mat != 'mat' else 'bamboo'
    if kind in ('awning', 'mat') and roof: [t.cyl((i * X, .66, 0), (i * X, .66, back), .032, .028, pm, 5) for i in (-1, 1)]; [t.cyl((i * X, -1.0, 0), (i * X, -1.0, front), .032, .028, pm, 5) for i in (-1, 1)]; t.awning(W + .3, .74, back + .02, -1.16, front - .03, roof, 6 if not roof in ('mat', 'thatch') else 3, val=.2 if roof not in ('mat', 'thatch', 'leaf') else 0); t.bar((-X, .66, back), (X, .66, back), .022, pm); t.bar((-X, -1.0, front), (X, -1.0, front), .022, pm)
    elif kind == 'gable':
        [t.cyl((i * X, y, 0), (i * X, y, 2.0), .035, .032, pm, 5) for i in (-1, 1) for y in (-.98, .66)]; e = .25; m = MATS[roof]['m']
        for s, y in ((-1, -1.2), (1, .88)): t.poly([(-X - e, y, 1.95), (X + e, y, 1.95), (X + e, -.16, 2.62), (-X - e, -.16, 2.62)][::1 if s < 0 else -1], roof, None, None, True)
        t.bar((-X - e, -.16, 2.63), (X + e, -.16, 2.63), .05, 'palew' if roof != 'leaf' else 'bamboo')
    elif kind == 'umbrella': t.cyl((W * .30, .30, 0), (W * .22, .16, 2.35), .03, .03, 'bamboo', 6); t.lathe((W * .22, .16, 2.02), [(1.35, 0), (.7, .26), (0, .42)], roof, 10); t.lathe((W * .22, .16, 2.0), [(0, .40), (.7, .24), (1.35, -.01)], roof, 10)
    top = {'gable': 1.98, 'umbrella': 2.2}.get(kind, front); cord = lambda x, z: t.bar((x, -1.0, z), (x, -1.0, top), .005, 'dark', 3)          # (Stage 2.46: what hangs, hangs from the pole over the front: it had been in the air)
    if hang and kind == 'gable': t.bar((-X, -.98, 1.98), (X, -.98, 1.98), .022, pm)
    for i, (k, c) in enumerate(hang):
        x = -X + 2 * X * (i + .5) / len(hang); zz = front - .10
        if k == 'cloth': t.hangcloth(x, .60, 1.0, back - .06, 2 * X / len(hang) * .84, c, 2, .025)
        elif k == 'string': ([t.blob((x + .02 * (-1) ** j, -1.0, zz - .07 * j - .05), .042, c, 5) for j in range(5)], cord(x, zz - .03))
        elif k == 'ham': (t.lathe((x, -1.0, zz - .42), [(0, 0), (.085, .10), (.07, .24), (.02, .40)], c, 7), cord(x, zz - .04))
        elif k == 'fish': (t.blob((x, -1.0, zz - .22), (.04, .02, .18), c, 6), cord(x, zz - .06))
        elif k == 'lamp': t.lathe((x, -1.0, zz - .26), [(0, 0), (.09, .08), (.05, .22)], c, 7); cord(x, zz - .06)
        elif k == 'hand': (t.lathe((x, -1.0, zz - .40), [(.02, 0), (.13, .12), (.10, .26), (.02, .38)], c, 7), cord(x, zz - .04))
        elif k == 'sign': t.b(x, -1.05, zz - .55, .26, .03, .55, c)
    t.solid(-W / 2, -.45 - D / 2, W / 2, -.45 + D / 2, h + .1 if kind != 'mat' else .25)
    if roof and kind != 'umbrella': [t.solid(i * X - .06, .60, i * X + .06, .72, 2.0) for i in (-1, 1)]
    t.meta['trader'] = [0, .35]
def matgoods(t, W=1.9, D=1.3, mat='mat', wares=(('heap', 'fruit'),) * 3, edge=None):
    """A trader's goods laid out on a mat on the ground."""
    t.bb(0, 0, 0, W, D, .02, mat); n = len(wares); r = 2 if n > 3 else 1; c = math.ceil(n / r)
    for i, q in enumerate(wares): ware(t, -W / 2 + W * (i % c + .5) / c, (D * .24 * (1 if i // c else -1) if r > 1 else -.08), .02, W / c * .92, D / r * .84, *q)
    t.meta['trader'] = [0, D / 2 + .35]; t.solid(-W / 2, -D / 2, W / 2, D / 2, .22)
def counter(t, W=2.0, h=.95, mat='oak', top=None, things=(), front=None, D=.6, kind='board'):
    if kind == 'board': t.bb(0, 0, 0, W, D, h - .05, mat, skip='zZ'); t.b(0, 0, h - .05, W + .08, D + .08, .05, top or mat); front and t.b(0, -D / 2 - .008, .10, W * .9, .016, h - .26, front)
    elif kind == 'brick': t.bb(0, 0, 0, W, D + .1, h - .06, mat, skip='zZ'); t.b(0, 0, h - .06, W + .06, D + .16, .06, top or 'stone')
    elif kind == 'poles': [t.b(i * (W / 2 - .06), j * (D / 2 - .05), 0, .06, .06, h - .04, mat) for i in (-1, 1) for j in (-1, 1)]; t.bb(0, 0, h - .04, W, D, .04, top or mat); t.b(0, -D / 2 + .02, .12, W - .1, .02, h - .3, front or 'weave')
    dress(t, W, D, h, things)
def meat_stall(t): pass

# ---- water
def well(t, kind='round', stone='stone', mat='oak', roof=None, r=.75):
    if kind == 'round': t.lathe((0, 0, 0), [(r, 0), (r, .82), (r * 1.06, .84), (r * 1.06, .94), (r * .72, .94), (r * .72, .4)], stone, 12); t.cyl((0, 0, .38), (0, 0, .40), r * .73, r * .73, 'dark', 12)
    elif kind == 'square': [t.b(i * r, 0, 0, .16, r * 2 + .16, .74, stone) for i in (-1, 1)]; [t.b(0, i * r, 0, r * 2 - .16, .16, .74, stone) for i in (-1, 1)]; t.b(0, 0, .1, r * 2 - .1, r * 2 - .1, .02, 'dark')
    elif kind == 'log': [(t.bar((-r - .15, s * r, .09 + .18 * k), (r + .15, s * r, .09 + .18 * k), .09, mat, 6), t.bar((s * r, -r - .15, .18 + .18 * k), (s * r, r + .15, .18 + .18 * k), .09, mat, 6)) for k in range(4) for s in (-1, 1)]; t.b(0, 0, .1, r * 2 - .1, r * 2 - .1, .02, 'dark')
    elif kind == 'vera': t.b(0, 0, 0, r * 2.5, r * 2.5, .14, stone); t.lathe((0, 0, .14), [(r * .72, 0), (r * .80, .30), (r * .74, .56), (r * .96, .80), (r * .98, .92), (r * .66, .92), (r * .62, .5)], stone, 12); t.cyl((0, 0, .60), (0, 0, .62), r * .64, r * .64, 'dark', 10); [t.b(r * .82 * cos(a), r * .82 * sin(a), .40, .16, .16, .26, 'lime') for a in (0, PI / 2, PI, 3 * PI / 2)]
    elif kind == 'step': [t.b(0, -r - .3 * k, 0, r * 2 + .3, .3, .5 - .16 * k, stone) for k in range(3)]; t.lathe((0, 0, 0), [(r, 0), (r, .76), (r * .74, .76), (r * .74, .3)], stone, 8); t.cyl((0, 0, .30), (0, 0, .32), r * .75, r * .75, 'Water', 8)
    elif kind == 'pit': t.stones(0, 0, 0, r * .84, 11, .24, stone); t.cyl((0, 0, .02), (0, 0, .03), r * .74, r * .74, 'Water', 11)
    elif kind == 'cenote': t.lathe((0, 0, 0), [(r * 1.15, 0), (r * 1.05, .34), (r * .7, .34), (r * .7, .1)], stone, 9); t.cyl((0, 0, .10), (0, 0, .12), r * .72, r * .72, 'dark', 9)
    if mat == 'none': return
    if roof == 'sweep': t.cyl((r + .7, 0, 0), (r + .7, 0, 2.5), .09, .07, 'bark', 6); t.bar((r + 2.3, 0, 1.5), (0, 0, 3.6), .06, 'bark', 6, .03); t.bar((0, 0, 3.6), (0, 0, 1.1), .009, 'rope', 3); bucket(t, 0, 0, .86); t.blob((r + 2.25, 0, 1.45), (.2, .16, .18), 'stone', 6)
    elif roof == 'windlass': [t.b(i * r * .98, 0, .5, .12, .12, 1.5, mat) for i in (-1, 1)]; t.cyl((-r, 0, 1.75), (r, 0, 1.75), .08, .08, mat, 7); t.bar((r + .05, 0, 1.75), (r + .22, 0, 1.75), .016, 'iron'); t.bar((r + .22, 0, 1.75), (r + .22, 0, 1.45), .016, 'iron'); t.bar((0, -.08, 1.7), (0, -.08, 1.15), .009, 'rope', 3); bucket(t, 0, -.08, .88)
    elif roof == 'pulley': [t.b(i * r * .98, 0, .5, .10, .10, 1.7, mat) for i in (-1, 1)]; t.b(0, 0, 2.14, r * 2.3, .10, .10, mat); t.cyl((0, -.03, 2.02), (0, .03, 2.02), .11, .11, 'oak', 9); t.bar((.10, 0, 2.0), (.10, 0, 1.2), .009, 'rope', 3); bucket(t, .1, 0, .94)
    elif roof: [t.b(i * r * 1.0, 0, .5, .10, .10, 1.7, mat) for i in (-1, 1)]; t.cyl((-r, 0, 1.6), (r, 0, 1.6), .06, .06, mat, 6); t.bar((0, 0, 1.6), (0, 0, 1.15), .009, 'rope', 3); bucket(t, 0, 0, .88); [t.poly([(-r * 1.3, s * r * .95, 2.1), (r * 1.3, s * r * .95, 2.1), (r * 1.3, 0, 2.6), (-r * 1.3, 0, 2.6)][::1 if s < 0 else -1], roof, None, None, True) for s in (-1, 1)]
    else: bucket(t, r * .3, -r - .28, 0); t.coil(-r * .3, -r - .26, 0, .13, 2, .02)
def bucket(t, x, y, z, mat='oak', w=.30): t.lathe((x, y, z), [(w * .40, 0), (w * .5, w * .86), (w * .44, w * .86), (w * .36, w * .5), (0, w * .5)], mat, 8); t.torus((x, y, z + w * .84), w * .47, .008, 'iron', 6, 3, (0, PI), 'y')
def fountain(t, kind='basin', stone='stone', tile=None, r=1.3, metal='!bronze'):
    if kind == 'basin': t.lathe((0, 0, 0), [(r * 1.18, 0), (r * 1.18, .16), (r, .16), (r * 1.0, .66), (r * 1.06, .70), (r * 1.06, .78), (r * .88, .78), (r * .86, .30)], stone, 8 if not tile else 8, flat=True); tile and t.lathe((0, 0, .18), [(r * 1.004, 0), (r * 1.004, .46)], tile, 8, flat=True); t.cyl((0, 0, .58), (0, 0, .60), r * .87, r * .87, 'Water', 8); t.lathe((0, 0, .3), [(.16, 0), (.11, .5), (.12, .8), (.44, .98), (.50, 1.08), (.40, 1.06), (0, .98)], stone, 10); t.cyl((0, 0, 1.33), (0, 0, 1.34), .40, .40, 'Water', 9); t.lathe((0, 0, 1.3), [(.06, 0), (.05, .3), (.12, .42), (0, .55)], metal, 7); [t.bar((.42 * cos(a), .42 * sin(a), 1.32), (.66 * cos(a), .66 * sin(a), .62), .014, 'Water', 4) for a in (0, 1.57, 3.14, 4.71)]
    elif kind == 'wall': W = 2.4; t.b(0, .25, 0, W, .40, 2.3, stone); tile and t.b(0, .04, .85, W - .4, .03, 1.1, tile); t.b(0, .25, 2.3, W + .2, .56, .14, stone); t.b(0, -.25, 0, W * .8, .66, .55, stone, skip='Z'); t.b(0, -.25, .42, W * .8 - .16, .5, .02, 'Water'); [t.b(0, y, .5, W * .8, .10, .06, stone) for y in (-.54, .04)]; [t.b(i * W * .38, -.25, .5, .10, .66, .06, stone) for i in (-1, 1)]; [(t.bar((x, .02, 1.05), (x, -.12, 1.02), .025, metal), t.bar((x, -.12, 1.0), (x, -.16, .44), .014, 'Water', 4)) for x in (-.4, .4)]; t.poly([(-W * .32, .03, 1.2), (W * .32, .03, 1.2), (W * .32, .03, 1.7), (W * .2, .03, 2.0), (0, .03, 2.2), (-W * .2, .03, 2.0), (-W * .32, .03, 1.7)], tile or stone) if tile else None
    elif kind == 'low': t.lathe((0, 0, 0), [(r, 0), (r, .36), (r * .84, .36), (r * .82, .1)], stone, 8, flat=True); t.cyl((0, 0, .26), (0, 0, .28), r * .83, r * .83, 'Water', 8); tile and t.lathe((0, 0, .04), [(r * 1.005, 0), (r * 1.005, .28)], tile, 8, flat=True); t.lathe((0, 0, .1), [(.09, 0), (.08, .42), (.20, .5), (.16, .5), (0, .46)], stone, 8)
    elif kind == 'tank': W, D = r * 2.2, r * 1.8; [t.b(i * W / 2, 0, 0, .26, D + .26, .34, stone) for i in (-1, 1)]; [t.b(0, j * D / 2, 0, W - .26, .26, .34, stone) for j in (-1, 1)]; [t.b(0, -D / 2 - .13 - .26 * k, 0, W * .5, .26, .24 - .11 * k, stone) for k in (0, 1)]; t.b(0, 0, .08, W - .2, D - .2, .10, 'Water'); [t.pot(x, y, .16, .22, .05, 'leafg', 'dish', 7) for x, y in ((-.5, .3), (.3, -.2), (.6, .4))]; t.lathe((.3, -.2, .20), [(.04, 0), (.09, .08), (0, .16)], 'lotus', 6)
    elif kind == 'spout': t.b(0, .3, 0, 1.6, .3, 1.5, stone); t.lathe((0, -.3, 0), [(.42, 0), (.46, .5), (.38, .5), (.36, .2)], stone, 10); t.cyl((0, -.3, .40), (0, -.3, .42), .37, .37, 'Water', 9); t.bar((0, .15, 1.0), (0, -.24, .92), .05, 'bamboo', 7); t.bar((0, -.24, .92), (0, -.28, .42), .016, 'Water', 4)
    elif kind == 'laver': t.b(0, 0, 0, 1.3, .8, .60, stone); t.b(0, 0, .55, 1.06, .56, .06, 'Water'); [t.b(i * .75, j * .5, 0, .10, .10, 2.05, 'oak') for i in (-1, 1) for j in (-1, 1)]; [t.poly([(-1.05, s * .85, 1.85), (1.05, s * .85, 1.85), (1.05, 0, 2.35), (-1.05, 0, 2.35)][::1 if s < 0 else -1], 'thatch', None, None, True) for s in (-1, 1)]; [t.bar((-.3 + .3 * i, -.36, .64), (-.3 + .3 * i, .1, .64), .012, 'bamboo') for i in range(3)]
def trough(t, w=1.8, mat='stone', fill='Water'): t.b(0, 0, 0, w, .6, .5, mat, skip='Z'); [t.b(0, i * .25, .49, w, .10, .02, mat) for i in (-1, 1)]; [t.b(i * (w / 2 - .06), 0, .49, .12, .6, .02, mat) for i in (-1, 1)]; t.b(0, 0, .38, w - .16, .44, .03, fill)

# ---- carts and carrying
def wheel(t, x, y, r, mat='oak', spokes=8, solid=False, w=.07, tyre='iron'):
    if solid: t.cyl((x - w, y, r), (x + w, y, r), r, r, mat, 12); t.cyl((x - w * 1.4, y, r), (x + w * 1.4, y, r), r * .16, r * .16, 'dark', 7)
    else: t.torus((x, y, r), r * .92, r * .09, mat, 14, 4, up='x'); t.cyl((x - w, y, r), (x + w, y, r), r * .16, r * .16, mat, 7); [t.bar((x, y, r), (x, y + r * .9 * cos(TAU * i / spokes), r + r * .9 * sin(TAU * i / spokes)), .022, mat, 4) for i in range(spokes)]
def cart(t, kind='hand', mat='oak', load=(), wheels='spoke', cover=None):
    if kind == 'hand': [wheel(t, i * .56, .1, .40, mat, 8, wheels == 'solid') for i in (-1, 1)]; t.bar((-.56, .1, .40), (.56, .1, .40), .035, mat); t.b(0, .05, .52, .90, 1.5, .05, mat); [t.b(i * .44, .05, .56, .03, 1.5, .22, mat) for i in (-1, 1)]; [t.bar((i * .38, -.6, .54), (i * .34, -1.7, .62), .025, mat) for i in (-1, 1)]; t.bar((-.36, -1.66, .62), (.36, -1.66, .62), .022, mat); t.b(0, -.62, 0, .06, .06, .52, mat); z = .57
    elif kind == 'barrow': wheel(t, 0, -.72, .22, mat, 6, True, .04); t.b(0, .05, .36, .56, .80, .05, mat); [t.bar((i * .24, -.72, .22), (i * .30, 1.05, .56), .026, mat) for i in (-1, 1)]; [t.b(i * .26, .36, 0, .05, .05, .40, mat) for i in (-1, 1)]; [t.box((i * .32, .05, .50), (.03, .80, .24), mat, (0, i * .3, 0)) for i in (-1, 1)]; z = .41
    elif kind == 'china': wheel(t, 0, 0, .44, mat, 10, False, .04); [t.b(i * .34, .05, .56, .46, 1.3, .04, mat) for i in (-1, 1)]; t.b(0, .05, .60, .10, 1.2, .38, mat); [t.bar((i * .20, -.4, .56), (i * .38, 1.35, .72), .025, mat) for i in (-1, 1)]; [t.b(i * .36, .62, 0, .05, .05, .58, mat) for i in (-1, 1)]; z = .60
    elif kind == 'ox': [wheel(t, i * .72, .2, .62 if wheels != 'solid' else .52, mat, 10, wheels == 'solid') for i in (-1, 1)]; r = .62 if wheels != 'solid' else .52; t.bar((-.72, .2, r), (.72, .2, r), .05, mat); t.b(0, .2, r + .10, 1.16, 2.2, .07, mat); [t.b(i * .56, .2, r + .16, .05, 2.2, .08, mat) for i in (-1, 1)]; [t.b(i * .56, y, r + .16, .05, .05, .60, mat) for i in (-1, 1) for y in (-.8, -.1, .6, 1.2)]; [t.bar((i * .56, -.85, r + .72), (i * .56, 1.25, r + .72), .02, mat) for i in (-1, 1)]; t.bar((0, -.85, r + .12), (0, -3.0, r + .02), .05, mat); t.bar((-.7, -2.9, r + .1), (.7, -2.9, r + .1), .045, mat); z = r + .17; t.b(0, -2.3, 0, .07, .07, r + .04, mat)
    elif kind == 'sled': [t.tube([(i * .36, 1.1, .06), (i * .36, -.7, .06), (i * .36, -1.05, .20), (i * .36, -1.2, .46)], .035, mat, 5) for i in (-1, 1)]; [t.b(i * .36, y, .06, .04, .04, .22, mat) for i in (-1, 1) for y in (-.6, .1, .8)]; t.b(0, .1, .27, .78, 1.7, .04, mat); t.bar((-.36, -1.2, .46), (.36, -1.2, .46), .022, mat); z = .31
    elif kind == 'toboggan': t.grid([[(x, 1.0 - 2.1 * i / 7, .03 if i < 6 else .14 if i == 6 else .30) for x in (-.22, .22)] for i in range(8)][::-1], mat, lambda i, j: (i * .3, j * .4), True); z = .04
    elif kind == 'travois': [t.bar((i * .5, 1.4, .02), (i * .1, -1.3, .8), .03, mat) for i in (-1, 1)]; t.b(0, .5, .28, .66, .5, .03, 'hide'); z = .3
    elif kind == 'litter': [t.bar((i * .36, -1.7, .62), (i * .36, 1.7, .62), .035, mat) for i in (-1, 1)]; t.b(0, 0, .42, .8, 1.0, .06, mat); [t.b(i * .38, j * .46, .44, .05, .05, 1.0, mat) for i in (-1, 1) for j in (-1, 1)]; t.legs(0, 0, .7, .9, .42, .05, mat); cover and [t.poly([(-.55, s * .68, 1.40), (.55, s * .68, 1.40), (.55, 0, 1.72), (-.55, 0, 1.72)][::1 if s < 0 else -1], cover, None, None, True) for s in (-1, 1)]; t.b(0, .1, .48, .66, .7, .10, load[0][1] if load else 'linen'); z = .5; load = ()
    for i, q in enumerate(load):
        k, c = q[0], q[1]; y = -.35 + .55 * i; f = q[2] if len(q) > 2 else None
        for x in ((-.34, .34) if kind == 'china' else (0,)):
            if k == 'sack': t.sack(x, y, z, .5, .5, c, f, i)
            elif k == 'hay': t.dome(x, .2, z, .62, 1.05, .8, c, 9, 2, .08)
            elif k == 'barrel': t.barrel(x, y, z, .52, .72, c)
            elif k == 'basket': t.basket(x, y, z, .5, .34, c, f, 8)
            elif k == 'bale': t.bale(x, y, z, .62, .46, .4, c)
            elif k == 'jar': t.pot(x, y, z, .44, .56, c, 'jar', 8, lid=f)
            elif k == 'logs': [t.cyl((x + dx, -.7, z + dz), (x + dx, .9, z + dz), .10, .10, c, 7) for dx, dz in ((-.2, .1), (.02, .1), (.22, .1), (-.09, .28), (.12, .28))]
            elif k == 'crate': crate(t, x, y, z, .48, c, f)
    if cover and kind == 'ox': r = z; G = [[(.6 * cos(PI * i / 6), y, r + .5 + .75 * sin(PI * i / 6)) for y in (-.95, 1.35)] for i in range(7)]; t.grid(G, cover, lambda i, j: (i * .35, j * 2.4), True)
def yoke(t, kind='baskets', mat='bamboo', what='veg', w=.44):
    """A carrying pole set down, with its two loads."""
    [t.basket(i * .62, 0, 0, w, .26, 'weave', what, 9) if kind == 'baskets' else (t.lathe((i * .62, 0, 0), [(.16, 0), (.19, .32), (.165, .32), (.15, .2), (0, .2)], 'oak', 8), t.cyl((i * .62, 0, .26), (i * .62, 0, .27), .165, .165, what, 8)) for i in (-1, 1)]; [[t.bar((i * .62 + .18 * cos(a), .18 * sin(a), .26), (i * .62, 0, .72), .005, 'rope', 3) for a in (.5, 2.6, 4.7)] for i in (-1, 1)]; t.tube([(-.78, 0, .70), (-.3, 0, .76), (.3, 0, .76), (.78, 0, .70)], .02, mat, 5)

# ---- posts, signs, order
def lamppost(t, kind='iron', h=2.7, mat='oak', stone='stone'):
    if kind == 'iron': t.b(0, 0, 0, .3, .3, .16, stone); t.b(0, 0, .1, .11, .11, h, mat); t.bar((0, 0, h), (.5, 0, h), .018, 'iron', 4); t.bar((0, 0, h - .35), (.36, 0, h), .014, 'iron', 4); [t.b(.5, 0, h - .42, .17, .17, .26, 'Glow', skip='zZ'), t.b(.5, 0, h - .44, .2, .2, .02, 'iron'), t.lathe((.5, 0, h - .16), [(.15, 0), (.02, .10), (.015, .17)], 'iron', 4)]
    elif kind == 'cresset': t.cyl((0, 0, 0), (0, 0, h - .4), .055, .045, mat, 6); t.lathe((0, 0, h - .42), [(.05, 0), (.17, .26), (.15, .26), (.04, .04)], 'iron', 7); t.flame(0, 0, h - .26, .5, .34)
    elif kind == 'stonelantern': t.lathe((0, 0, 0), [(.34, 0), (.34, .10), (.24, .18), (.12, .24), (.11, .86), (.16, .92), (.32, 1.0), (.32, 1.08), (0, 1.08)], stone, 6, flat=True); t.b(0, 0, 1.08, .30, .30, .28, 'Glow', skip='zZ'); [t.b(i * .14, j * .14, 1.08, .06, .06, .28, stone) for i in (-1, 1) for j in (-1, 1)]; t.lathe((0, 0, 1.36), [(0, 0), (.42, 0), (.44, .06), (.20, .22), (.07, .28), (.10, .40), (0, .52)], stone, 6, flat=True)
    elif kind == 'paper': t.cyl((0, 0, 0), (0, 0, h), .045, .04, mat, 6); t.bar((-.0, 0, h - .1), (.46, 0, h - .1), .02, mat, 4); t.lathe((.42, 0, h - .56), [(.09, 0), (.17, .10), (.17, .30), (.09, .40)], 'Glow', 8); [t.cyl((.42, 0, h + z), (.42, 0, h + z + .03), .095, .095, 'dark', 8) for z in (-.58, -.16)]
    elif kind == 'pillar': t.lathe((0, 0, 0), [(.42, 0), (.42, .16), (.30, .24), (.17, .34), (.14, h * .9), (.26, h * .94), (.26, h), (0, h)], stone, 8); [(t.lathe((0, 0, h * v), [(.15, 0), (.32, .05), (.32, .08), (.15, .06)], stone, 8), [t.flame(.27 * cos(a), .27 * sin(a), h * v + .07, .07) for a in (.4, 1.97, 3.54, 5.1)]) for v in (.42, .62, .80)]; t.flame(0, 0, h, .14)
    elif kind == 'torch': t.cyl((0, 0, 0), (0, 0, h - .5), .04, .035, mat, 6); t.lathe((0, 0, h - .62), [(.03, 0), (.08, .12), (.07, .34), (0, .36)], 'straw', 7); t.flame(0, 0, h - .32, .36, .22)
    elif kind == 'brazier': [t.bar((.26 * cos(a), .26 * sin(a), 0), (.10 * cos(a), .10 * sin(a), .9), .022, mat) for a in (.5, 2.6, 4.7)]; t.lathe((0, 0, .82), [(.08, 0), (.28, .16), (.26, .16), (0, .06)], stone, 9); t.flame(0, 0, .92, .42, .36)
def sign(t, kind='board', mat='oak', face=None, text=None, z=2.6, col='gold'):
    """A trader's sign, hung out from the wall: its face is bare or carries an emblem."""
    y = -.55
    if kind == 'board': t.bar((0, 0, z + .42), (0, -.98, z + .42), .016, 'iron', 4); t.bar((0, 0, z + .08), (0, -.5, z + .42), .012, 'iron', 4); t.b(0, y, z - .22, .045, .80, .52, mat); t.b(0, y, z - .17, .055, .70, .42, face or 'cream'); [t.bar((0, y + i * .3, z + .30), (0, y + i * .3, z + .42), .006, 'iron', 3) for i in (-1, 1)]; text and [emblem(t, text, s * .034, y, z + .04, s, col) for s in (-1, 1)]
    elif kind == 'vertical': t.bar((0, 0, z + .42), (0, -.62, z + .42), .016, mat, 4); t.b(0, -.36, z - .82, .045, .36, 1.16, mat); t.b(0, -.36, z - .77, .055, .28, 1.06, face or 'laccb'); [t.bar((0, -.36 + i * .12, z + .34), (0, -.36 + i * .12, z + .42), .006, 'iron', 3) for i in (-1, 1)]; text and [emblem(t, text, s * .034, -.36, z - .24, s, col, .8) for s in (-1, 1)]
    elif kind == 'flag': t.bar((0, 0, z - .1), (0, -.9, z + .75), .018, mat, 4); [t.poly([(0, -.22, z - .92), (0, -.78, z - .70 - .22), (0, -.78, z + .56), (0, -.22, z + .08)][::s], face or 'redcl') for s in (-1, 1)]; text and [emblem(t, text, s * .008, -.50, z - .22, s, col) for s in (-1, 1)]
    elif kind == 'curtain': W = 1.7; t.bar((-W / 2 - .08, -.10, z), (W / 2 + .08, -.10, z), .018, mat); [(t.poly([(-W / 2 + W * i / 4 + .01, -.11, z - .62), (-W / 2 + W * (i + 1) / 4 - .01, -.13, z - .62), (-W / 2 + W * (i + 1) / 4 - .01, -.10, z), (-W / 2 + W * i / 4 + .01, -.10, z)], face or 'indcl', None, None, True)) for i in range(4)]; t.cyl((0, -.135, z - .30), (0, -.14, z - .30), .16, .16, col, 10); t.cyl((0, -.14, z - .30), (0, -.145, z - .30), .10, .10, face or 'indcl', 10)
    elif kind == 'plaque': t.b(0, -.04, z - .28, 1.7, .06, .56, mat); t.b(0, -.05, z - .22, 1.56, .06, .44, face or 'laccb'); [emblem_flat(t, x, -.085, z, col) for x in (-.45, 0, .45)] if text else None
    elif kind == 'bush': t.bar((0, 0, z), (0, -1.0, z + .45), .022, mat, 5); t.blob((0, -1.0, z + .42), (.22, .26, .26), '~foli', 7, .12)
    elif kind == 'lattice': t.b(0, -.03, z - .3, .9, .05, .6, mat); t.b(0, -.06, z - .24, .78, .02, .48, face or 'cream')
def emblem(t, k, x, y, z, s, c, m=1.0):
    P = {'jug': [(-.10, -.16), (.10, -.16), (.14, 0), (.07, .12), (.09, .18), (-.09, .18), (-.07, .12), (-.14, 0)], 'fish': [(-.24, 0), (-.08, -.09), (.10, -.03), (.22, -.10), (.22, .10), (.10, .03), (-.08, .09)], 'shoe': [(-.18, -.10), (.18, -.10), (.18, -.04), (0, .02), (-.04, .16), (-.18, .16)], 'loaf': [(-.20, -.08), (.20, -.08), (.22, .02), (.12, .10), (-.12, .10), (-.22, .02)], 'star': [(math.sin(TAU * i / 10) * (.20 if i % 2 == 0 else .09), math.cos(TAU * i / 10) * (.20 if i % 2 == 0 else .09)) for i in range(10)], 'key': [(-.22, -.03), (.06, -.03), (.06, -.10), (.20, -.10), (.24, 0), (.20, .10), (.06, .10), (.06, .03), (-.22, .03)], 'ship': [(-.20, -.02), (-.14, -.12), (.14, -.12), (.20, -.02), (.02, -.02), (.02, .18), (-.02, .18), (-.02, -.02)], 'shears': [(-.16, -.14), (0, .02), (.16, -.14), (.05, .05), (.10, .18), (0, .08), (-.10, .18), (-.05, .05)],
         'cup': [(-.12, .12), (-.06, -.04), (-.02, -.06), (-.02, -.12), (-.09, -.16), (.09, -.16), (.02, -.12), (.02, -.06), (.06, -.04), (.12, .12)], 'gourd': [(-.11, -.16), (.11, -.16), (.13, -.06), (.05, .03), (.08, .10), (.02, .18), (-.02, .18), (-.08, .10), (-.05, .03), (-.13, -.06)], 'leaf': [(0, -.18), (.12, -.02), (.08, .12), (0, .20), (-.08, .12), (-.12, -.02)], 'pretzel': [(-.18, .02), (-.10, .14), (0, .04), (.10, .14), (.18, .02), (.08, -.14), (-.08, -.14)], 'coin': [(math.sin(TAU * i / 10) * .16, math.cos(TAU * i / 10) * .16) for i in range(10)]}[k]
    c0 = (x, y, z); Q = [(x, y + a * m * -s, z + b * m) for a, b in P]; [t.poly([c0, Q[i], Q[(i + 1) % len(Q)]], c, None, None, True) for i in range(len(Q))]
def emblem_flat(t, x, y, z, c): t.b(x, y, z - .13, .22, .015, .03, c); t.b(x, y, z - .01, .26, .015, .03, c); t.b(x, y, z - .15, .03, .015, .28, c); t.b(x, y, z + .10, .18, .015, .025, c)
def banner(t, h=4.2, w=.7, L=1.8, mat='palew', cloth='redcl', kind='side', base='stone', top='!gold'):
    t.b(0, 0, 0, .34, .34, .28, base); t.cyl((0, 0, 0), (0, 0, h), .045, .032, mat, 6); t.blob((0, 0, h + .05), .07, top, 6)
    if kind == 'side': n = 4; [t.poly([(.03 + w * i / n, .05 * (-1) ** i, h - .1 - L + .06 * i), (.03 + w * (i + 1) / n, .05 * (-1) ** (i + 1), h - .1 - L + .06 * (i + 1)), (.03 + w * (i + 1) / n, .03 * (-1) ** (i + 1), h - .1), (.03 + w * i / n, .03 * (-1) ** i, h - .1)], cloth, None, None, True) for i in range(n)]; t.bar((0, 0, h - .1), (w + .06, 0, h - .1), .014, mat, 4)
    elif kind == 'curve': t.tube([(0, 0, h), (.10, 0, h + .55), (.45, 0, h + .75), (.80, 0, h + .45)], [.03, .022, .014, .006], mat, 5); t.poly([(.72, 0, h + .49), (.86, 0, h + .46), (.86, 0, h - .5), (.72, 0, h - .5)], cloth, None, None, True)
    elif kind == 'streamer': [t.poly([(.03 + L * i / 6, .06 * sin(i * 1.3), h - .14 - w * .5 + w * .06 * i), (.03 + L * (i + 1) / 6, .06 * sin((i + 1) * 1.3), h - .14 - w * .5 + w * .06 * (i + 1)), (.03 + L * (i + 1) / 6, .06 * sin((i + 1) * 1.3), h - .14 - w * .04 * (i + 1)), (.03 + L * i / 6, .06 * sin(i * 1.3), h - .14 - w * .04 * i)], cloth, None, None, True) for i in range(6)]
def pillory(t, kind='pillory', mat='oak', stone='stone'):
    if kind == 'pillory': t.b(0, 0, 0, 1.7, 1.7, .5, mat); t.b(0, -.98, 0, .7, .28, .25, mat); t.b(0, 0, .5, .16, .16, 1.9, mat); t.b(0, -.02, 1.66, 1.2, .10, .34, mat); [t.cyl((x, -.09, 1.83), (x, .05, 1.83), r, r, 'dark', 8) for x, r in ((0, .09), (-.34, .05), (.34, .05))]
    elif kind == 'stocks': [t.b(i * .72, 0, 0, .12, .16, .62, mat) for i in (-1, 1)]; t.b(0, 0, .22, 1.36, .10, .34, mat); [t.cyl((x, -.07, .39), (x, .07, .39), .055, .055, 'dark', 8) for x in (-.42, -.18, .18, .42)]; t.bb(0, .62, .32, 1.5, .28, .06, mat); [t.b(i * .6, .62, 0, .08, .24, .32, mat) for i in (-1, 1)]
    elif kind == 'column': t.lathe((0, 0, 0), [(1.0, 0), (1.0, .2), (.72, .2), (.72, .4), (.44, .4), (.44, .6), (.17, .66), (.15, 2.7), (.26, 2.8), (.26, 2.96), (0, 3.2)], stone, 8, flat=True); t.torus((.15, 0, 1.7), .10, .014, 'iron', 7, 3, up='y')
def fence(t, kind='wattle', w=2.0, h=1.0, mat='bark'): [t.cyl((-w / 2 + w * i / 6, 0, 0), (-w / 2 + w * i / 6, 0, h + .06), .028, .024, mat, 5) for i in range(7)]; [t.b(0, .02 * (-1) ** k, .06 + (h - .1) * k / 5, w, .03, (h - .1) / 5 - .02, 'weaved') for k in range(5)] if kind == 'wattle' else [t.b(0, .03, z, w, .03, .06, mat) for z in (.3, h * .8)]

# ---- beasts and birds
def fowl(t, L=(('brown', .20), ('cream', .18), ('dark', .22)), kind='hen', chicks=0):
    q = np.random.RandomState(5); P = [(-.35, .1), (.3, .28), (.12, -.35), (-.5, -.4), (.62, -.2)]
    for i, (c, k) in enumerate(L):
        a = q.uniform(0, 6)
        if kind == 'hen': t.bird(*P[i], k, c, a)
        elif kind == 'duck': t.bird(*P[i], k, c, a, None, 'orange', .7, .3)
        elif kind == 'turkey': t.bird(*P[i], k * 1.5, c, a, None, 'tan', 1.0, 1.5); 
        elif kind == 'goose': t.bird(*P[i], k * 1.4, c, a, None, 'orange', 1.3, .2)
    [t.bird(P[i % 3][0] + .28 * cos(i * 2.1), P[i % 3][1] - .22 * sin(i), .07, 'yellow', i, None, leg='orange') for i in range(chicks)]
    t.meta['soft'] = True
def beasts(t, kind='pig', n=2, mats=('flesh', 'dark')):
    for i in range(n):
        x, y, a = ((-.5, .1, .4), (.55, -.2, -1.0), (.1, .75, 2.2))[i]; m = mats[i % len(mats)]
        if kind == 'pig': t.beast(x, y, 1.1, .55, m, a, .34, .22, .10, .08, None, .12, .22, 'flesh', .2)
        elif kind == 'goat': t.beast(x, y, .95, .70, m, a, .48, .16, .26, .07, (.16, .18), .12, .16, None, .8)
        elif kind == 'sheep': t.beast(x, y, 1.0, .70, m, a, .36, .16, .16, .05, None, .10, .24, 'dark', .6)
        elif kind == 'dog': t.beast(x, y, .80, .55, m, a, .46, .15, .20, .06, None, .30, .13, None, .8, 0, i == 1)
        elif kind == 'llama': t.beast(x, y, 1.2, 1.0, m, a, .48, .17, .66, .12, None, .16, .24, None, .95, 0, i == 1)
        elif kind == 'cavy': t.blob((x * .6, y * .6, .08), (.08, .14, .09), m, 6); t.blob((x * .6 + .02, y * .6 - .13, .08), (.055, .07, .06), m, 5)
        elif kind == 'donkey': t.beast(x, y, 1.35, 1.1, m, a, .52, .24, .42, .20, None, .34, .24, 'cream', .75)
        elif kind == 'camel': t.beast(x, y, 2.0, 1.3, m, a, .52, .26, .95, .08, None, .3, .38, None, .7, 0, True); t.blob((x, y + .05, .92), (.26, .42, .34), m, 8)
        elif kind == 'buffalo': t.beast(x, y, 1.9, 1.3, m, a, .40, .34, .30, .12, (.42, .10), .5, .38, None, .3, 0, True)
        elif kind == 'cow': t.beast(x, y, 1.8, 1.3, m, a, .44, .30, .34, .12, (-.12, .26), .5, .34, 'flesh', .5)
    t.meta['soft'] = True
def coop(t, mat='weave', bird='brown', kind='dome'):
    if kind == 'dome': [t.torus((0, 0, z), r, .012, 'bamboo', 12, 3, up='z') for z, r in ((.02, .42), (.22, .41), (.42, .30), (.54, .14))]; [t.tube([(.42 * cos(a), .42 * sin(a), 0), (.40 * cos(a), .40 * sin(a), .26), (.14 * cos(a), .14 * sin(a), .54)], .010, 'bamboo', 3) for a in [TAU * i / 9 for i in range(9)]]; t.bird(0, 0, .19, bird, .6)
    else: t.legs(0, 0, 1.0, .7, .5, .06, 'bark'); t.b(0, 0, .5, 1.1, .8, .06, mat); t.b(0, .05, .56, 1.0, .6, .5, mat); t.b(0, -.26, .60, .26, .02, .28, 'dark'); [t.poly([(-.62, s * .52, 1.0), (.62, s * .52, 1.0), (.62, 0, 1.36), (-.62, 0, 1.36)][::1 if s < 0 else -1], 'thatch', None, None, True) for s in (-1, 1)]; t.b(.0, -.62, .0, .2, .02, .02, mat); t.box((0, -.60, .28), (.2, .74, .025), mat, (.72, 0, 0))
def hives(t, kind='skep', n=3, mat='straw'):
    if kind == 'skep': t.b(0, 0, .38, n * .55 + .2, .5, .05, 'oak'); [t.b(i * (n * .24), 0, 0, .08, .4, .38, 'oak') for i in (-1, 1)]; [(t.lathe((-(n - 1) * .275 + .55 * i, 0, .43), [(.21, 0), (.22, .14), (.16, .34), (0, .44)], mat, 10), t.b(-(n - 1) * .275 + .55 * i, -.21, .43, .09, .03, .06, 'dark')) for i in range(n)]
    elif kind == 'log': [(t.cyl((-.55, y, z), (.55, y, z), .15, .14, 'bark', 8), t.cyl((.5505, y, z), (.5506, y, z), .10, .10, 'stone', 7), t.cyl((0, y - .148 , z), (0, y - .155, z), .02, .02, 'dark', 5)) for y, z in ((-.17, .40), (.17, .40), (0, .68))]; [t.b(x, 0, 0, .08, .8, .26, 'bark') for x in (-.36, .36)]
    elif kind == 'clay': [t.cyl((x, -.35, z), (x, .35, z), .15, .15, 'clay', 9) for x, z in ((-.32, .17), (0, .17), (.32, .17), (-.16, .45), (.16, .45))]; [t.cyl((x, -.351, z), (x, -.353, z), .13, .13, 'earth', 9) for x, z in ((-.32, .17), (0, .17), (.32, .17), (-.16, .45), (.16, .45))]
def haystack(t, r=1.2, h=2.2, mat='straw', pole='bark', kind='round'):
    if kind == 'round': t.lathe((0, 0, 0), [(r * .86, 0), (r, h * .28), (r * .86, h * .56), (r * .3, h * .92), (.07, h)], mat, 11); t.cyl((0, 0, h * .9), (0, 0, h * 1.12), .035, .03, pole, 5)
    elif kind == 'rack': [t.bar((x, -.4, 0), (x, 0, h), .045, pole) for x in (-1.4, 0, 1.4)]; [t.bar((x, .4, 0), (x, 0, h), .045, pole) for x in (-1.4, 1.4)]; [t.bar((x, 0, 0), (x, 0, h), .04, pole) for x in (-1.4, 1.4)]; [t.bar((-1.7, 0, z), (1.7, 0, z), .032, pole) for z in (.6, 1.2, 1.8)]; [t.b(0, 0, z, 3.0, .24, .5, mat) for z in (.26, .86, 1.44)]
    elif kind == 'shock': [t.lathe((x, y, 0), [(.16, 0), (.09, .55), (.17, 1.0), (0, .95)], mat, 7) for x, y in ((-.2, -.15), (.2, -.15), (0, .2), (-.42, .15), (.42, .15))]

# ---- what grows
def leafm(c): return '~' + {'leafg': 'foli', 'sage': 'folis', 'green': 'folid', 'dgreen': 'folid', 'olive': 'foliy', 'moss': 'folil'}.get(c, c)
def tree(t, kind='round', h=3.6, r=1.3, mat='~foli', trunk='bark', fruit=None, bed=None, n=9, lean=0):
    if bed: t.b(0, 0, 0, 1.7, 1.7, .32, bed, skip='Zz'); t.b(0, 0, .22, 1.5, 1.5, .06, 'soil'); [t.b(i * .80, 0, .3, .10, 1.7, .03, bed) for i in (-1, 1)]; [t.b(0, i * .80, .3, 1.5, .10, .03, bed) for i in (-1, 1)]
    k = h - r * .9
    if kind == 'round': t.tube([(0, 0, 0), (.05 + lean, .02, k * .5), (lean * 1.4, 0, k)], [.13, .10, .07], trunk, 7); [t.bar((lean, 0, k * .7), (lean + r * .5 * cos(a), r * .5 * sin(a), h - r * .5), .045, trunk, 5, .02) for a in (.4, 2.5, 4.6)]; t.bush(lean * 1.4, 0, h - r * .55, r, mat, 5, .85)
    elif kind == 'tall': t.cyl((0, 0, 0), (0, 0, h * .4), .12, .08, trunk, 7); t.lathe((0, 0, h * .10), [(.05, 0), (r * .42, h * .14), (r * .5, h * .36), (r * .32, h * .66), (0, h * .92)], mat, 9, flute=lambda a: 1 + .10 * sin(a * 4))
    elif kind == 'umbrella':                                          # Stage 2.36: the stone pine of the Portuguese coast: a tall bare trunk, and all its green in one flat crown on top
        t.tube([(0, 0, -.15), (.14, .04, h * .28), (.05, .08, h * .56), (.02, 0, h * .74)], [.27, .21, .17, .13], trunk, 8)
        for i in range(7): a = i * 2 * 3.14159 / 7 + .3; f = .50 if i % 2 else .66; t.bar((.03, 0, h * (.60 + .02 * (i % 3))), (r * f * cos(a), r * f * sin(a), h * .87), .07, trunk, 5, .03); t.blob((r * f * cos(a), r * f * sin(a), h * .91 + .07 * (i % 3)), (r * .40, r * .40, r * .19), mat, 9, .12, i)
        t.blob((0, 0, h * .97), (r * .56, r * .56, r * .20), mat, 9, .12, 9); t.blob((r * .2, -r * .25, h * .985), (r * .36, r * .36, r * .15), mat, 8, .12, 10)
    elif kind == 'spread':                                            # and a broad old one, whose shade one sits in: cork oak, carob
        t.tube([(0, 0, -.15), (.10, .06, h * .16), (.02, -.04, h * .36)], [.38, .29, .25], trunk, 8)
        for i in range(5): a = i * 2 * 3.14159 / 5 + .5; t.tube([(0, 0, h * .30), (r * .28 * cos(a), r * .28 * sin(a), h * .50), (r * .58 * cos(a + .2), r * .58 * sin(a + .2), h * .68)], [.16, .11, .06], trunk, 6)
        for i in range(n): a = i * 2.4; f = .74 * ((i + .5) / n) ** .5; t.blob((r * f * cos(a), r * f * sin(a), h * (.86 - .26 * f * f / .55) + .10 * (i % 3)), (r * .42, r * .42, r * .30), mat, 8, .16, i)
    elif kind == 'spruce': t.cyl((0, 0, 0), (0, 0, h * .9), .11, .03, trunk, 6); [t.lathe((0, 0, h * z), [(.05, h * .05), (r * w, 0), (r * w * .45, h * .16), (0, h * .32)], mat, 9, flute=lambda a: 1 + .12 * sin(a * 5)) for z, w in ((.14, .78), (.34, .60), (.54, .42), (.70, .24))]
    elif kind == 'bare' : pass
    elif kind == 'palm': # a feather palm: coconut, date
        P = [(0, 0, 0), (.10 * lean * 2, 0, h * .35), (.35 * lean * 2, 0, h * .7), (.7 * lean * 2, 0, h)]; t.tube(P, [.17, .13, .12, .12], trunk, 7); x = P[-1][0]; [t.frond(x, 0, h, r * (1.0 if i % 2 else .86), TAU * i / n + .2, (.62 if i % 2 else .25) * min(1.0, h / 2.2), .16, '~leaf', 4, .30 if i % 2 else .75) for i in range(n)]
        if fruit: [t.blob((x + .17 * cos(a), .17 * sin(a), h - .16), (.12, .12, .14) if fruit in ('coconuts', 'cocog') else (.09, .09, .24), fruit, 6) for a in (.3, 1.7, 3.0, 4.5)]
    elif kind == 'fan': t.cyl((0, 0, 0), (0, 0, h), .15, .12, trunk, 7); [(t.bar((0, 0, h), (r * .42 * cos(a) * c, r * .42 * sin(a) * c, h + s_ * r * .42), .016, 'leafg', 3), [t.poly([(r * .4 * cos(a) * c, r * .4 * sin(a) * c, h + s_ * r * .4), (r * .4 * cos(a) * c + r * .62 * cos(q) * (-sin(a)) + r * .62 * sin(q) * cos(a) * c, r * .4 * sin(a) * c + r * .62 * cos(q) * cos(a) + r * .62 * sin(q) * sin(a) * c, h + s_ * r * .4 + r * .62 * sin(q) * s_ - .1 * abs(cos(q)) * r), (r * .4 * cos(a) * c + r * .62 * cos(q + .52) * (-sin(a)) + r * .62 * sin(q + .52) * cos(a) * c, r * .4 * sin(a) * c + r * .62 * cos(q + .52) * cos(a) + r * .62 * sin(q + .52) * sin(a) * c, h + s_ * r * .4 + r * .62 * sin(q + .52) * s_ - .1 * abs(cos(q + .52)) * r)], '~leaf', None, None, True) for q in np.linspace(-.3, PI - .22, 6)]) for i in range(n) for a in [TAU * i / n] for s_, c in [((.55, .84), (.05, 1.0), (.85, .5))[i % 3]]]
    elif kind == 'banana':
        for i, (x, y, s) in enumerate(((0, 0, 1), (.55, .3, .72), (-.5, .25, .6))): t.cyl((x, y, 0), (x, y, h * .46 * s), .13 * s, .09 * s, 'cocog', 7); [t.frond(x, y, h * .46 * s, r * s * 1.2, a + i, .55, .20, '~leaf', 4, .75) for a in [TAU * j / 6 for j in range(6 if i == 0 else 4)]]
        if fruit: t.tube([(0, 0, h * .46), (.25, -.15, h * .52), (.36, -.22, h * .38)], .02, 'cocog', 4); t.lathe((.36, -.22, h * .16), [(.02, 0), (.12, .10), (.10, h * .16), (.02, h * .22)], fruit, 7)
    elif kind == 'flat': t.tube([(0, 0, 0), (.08, .03, h * .45), (.02, 0, h * .94)], [.14, .10, .06], trunk, 7); [t.bar((.04, 0, h * .55), (r * .8 * cos(a), r * .8 * sin(a), h * .88), .05, trunk, 5, .02) for a in (.4, 2.5, 4.6)]; [t.blob((r * .55 * cos(a), r * .55 * sin(a), h * .92 + .06 * i), (r * .62, r * .62, r * .20), mat, 8, .10, i) for i, a in enumerate((.4, 2.5, 4.6))]; t.blob((0, 0, h * .98), (r * .6, r * .6, r * .2), mat, 8, .10, 5)
    elif kind == 'pine': t.tube([(0, 0, 0), (.14, .05, h * .3), (-.08, .02, h * .62), (.10, 0, h * .9)], [.13, .11, .08, .05], trunk, 7); [(t.bar((x0, 0, z * .92), (x, y, z), .04, trunk, 4, .02), t.blob((x, y, z + .06), (w, w * .86, w * .34), mat, 8, .10, i)) for i, (x0, x, y, z, w) in enumerate(((.0, -r * .62, .15, h * .60, r * .46), (.0, r * .66, -.1, h * .72, r * .44), (.05, -.1, -r * .4, h * .84, r * .40), (.08, .12, .05, h * .98, r * .46)))]
    elif kind == 'willow': t.tube([(0, 0, 0), (.10, 0, h * .4), (0, 0, h * .68)], [.18, .13, .09], trunk, 7); t.blob((0, 0, h * .84), (r * .72, r * .72, h * .15), mat, 9, .08); [t.poly([(r * .62 * cos(a) - .16 * sin(a), r * .62 * sin(a) + .16 * cos(a), h * .86), (r * .62 * cos(a) + .16 * sin(a), r * .62 * sin(a) - .16 * cos(a), h * .86), (r * .92 * cos(a) + .13 * sin(a), r * .92 * sin(a) - .13 * cos(a), h * .55), (r * .96 * cos(a), r * .96 * sin(a), h * (.26 + .05 * (i % 3))), (r * .92 * cos(a) - .13 * sin(a), r * .92 * sin(a) + .13 * cos(a), h * .55)], mat, None, None, True) for i, a in enumerate([TAU * j / 15 for j in range(15)])]
    elif kind == 'baobab': t.lathe((0, 0, 0), [(.95, 0), (.80, h * .2), (.72, h * .46), (.42, h * .64), (0, h * .68)], trunk, 10, flute=lambda a: 1 + .07 * sin(a * 5)); [(t.bar((.3 * cos(a), .3 * sin(a), h * .56), (r * .8 * cos(a), r * .8 * sin(a), h * .86), .16, trunk, 5, .05), t.blob((r * .86 * cos(a), r * .86 * sin(a), h * .90), (r * .36, r * .36, r * .20), mat, 7, .12, i)) for i, a in enumerate([TAU * j / 6 for j in range(6)])]
    elif kind == 'dracaena': t.cyl((0, 0, 0), (0, 0, h * .5), .09, .07, trunk, 6); [(t.bar((0, 0, h * .48), (.30 * cos(a) * s, .30 * sin(a) * s, h * .72), .05, trunk, 5), [t.blade(.30 * cos(a) * s, .30 * sin(a) * s, h * .72, r * .8, a + q, .7, .06, '~leaf') for q in np.linspace(0, TAU, 8)[:-1]]) for a, s in ((.3, 1), (2.4, 1), (4.5, 1))]
    elif kind == 'cactus': t.lathe((0, 0, 0), [(.13, 0), (.17, h * .4), (.15, h * .92), (0, h)], 'cocog', 8, flute=lambda a: 1 + .12 * cos(a * 8)); [(t.tube([(0, 0, h * v), (s * .42, 0, h * v + .02), (s * .48, 0, h * v + .2), (s * .48, 0, h * (v + .32))], [.09, .10, .11, .08], 'cocog', 7)) for s, v in ((-1, .38), (1, .5))]
    elif kind == 'nopal':                                             # Stage 2.46: pad upon pad, each from the edge of the one below it (they had stood beside one another in the air)
        def pad(x, z, a, s, n):
            m = Th(); m.blob((0, 0, .30 * s), (.25 * s, .07 * s, .32 * s), 'cocog', 8); t.add(m, (x, .03 * ((n * 7) % 3 - 1), z), (0, a, 0)); ex, ez = x + sin(a) * .60 * s, z + cos(a) * .60 * s; L = []
            for q in {0: (-.75, .70), 1: (-.55, .40), 2: ()}[min(n, 2)]: b = a + q; L.append((x + sin(a) * .30 * s + sin(b) * .27 * s, z + cos(a) * .30 * s + cos(b) * .27 * s, b, s * .84))
            [pad(*l, n + 1) for l in L]
            if n == 2: [t.blob((x + sin(a) * .30 * s + sin(a + q) * .27 * s, 0, z + cos(a) * .30 * s + cos(a + q) * .32 * s), (.04, .04, .06), fruit or 'brick', 5) for q in (-.5, 0, .5)]
        pad(0, -.03, .05, 1.0, 0)
    elif kind == 'maguey': [t.blade(.1 * cos(a), .1 * sin(a), 0, r * (.9 if i % 2 else 1.0), a, .75 if i % 2 else .35, .13, '~folis') for i, a in enumerate([TAU * j / 13 for j in range(13)])]
    elif kind == 'bamboo': q = np.random.RandomState(4); [(t.bar((x, y, 0), (x * 1.5, y * 1.5, h * s), .035, 'bamboo', 5, .02), [t.blob((x * (1 + .5 * v) + .1, y * (1 + .5 * v), h * s * v), (.42 - .10 * abs(v - .72) * 4, .38 - .10 * abs(v - .72) * 4, .24), '~foli', 7, .2, i + int(v * 9)) for v in (.50, .64, .79, .95)]) for i in range(7) for x, y, s in [(q.uniform(-.4, .4), q.uniform(-.4, .4), q.uniform(.75, 1.05))]]
    elif kind == 'dead': t.tube([(0, 0, 0), (.06, 0, h * .5), (-.05, 0, h)], [.12, .09, .03], 'greyw', 6)
    if fruit and kind in ('round', 'flat'): t.on_leaves(9 if kind == 'flat' else 12, .075 if fruit not in ('melon', 'breadf', 'banana') else .13, fruit)
    rr = {'baobab': .9, 'banana': .3, 'nopal': .5, 'maguey': .5, 'bamboo': .6}.get(kind, .22 if not bed else .85); t.solid(-rr, -rr, rr, rr, 2.2 if not bed else .34); bed and t.solid(-.16, -.16, .16, .16, 2.2)
def pots(t, n=3, pot='clay', plants=('foli', 'flower'), shape='cook', kind='bush'):
    for i in range(n):
        x, y = ((-.42, .02), (.02, .10), (.40, -.04), (.10, -.34))[i]; s = 1 - .12 * i; k = plants[i % len(plants)]; t.pot(x, y, 0, .34 * s, .28 * s, pot, shape, 8); t.cyl((x, y, .24 * s), (x, y, .25 * s), .13 * s, .13 * s, 'soil', 7); z = .26 * s
        if k == 'foli': t.bush(x, y, z + .20, .24 * s, '~foli', 3, 1.0, .14, 6)
        elif k == 'herb': [t.blade(x, y, z, .34 * s, a, .5, .025, '~folis' if i % 2 else '~leafg') for a in [TAU * j / 9 for j in range(9)]]
        elif k == 'pine': t.tube([(x, y, z), (x + .07, y, z + .16), (x - .03, y, z + .32)], [.03, .025, .015], 'bark', 5); [t.blob((x + a, y, z + b), (.13, .11, .05), '~folid', 6) for a, b in ((-.10, .22), (.12, .30), (-.02, .42))]
        elif k == 'bamboo': [t.bar((x + .04 * j, y, z), (x + .07 * j, y, z + .55), .008, 'bamboo', 3) for j in (-1, 0, 1)]; [t.blob((x + .07 * j, y, z + .46), (.09, .07, .09), '~leafg', 5, .2) for j in (-1, 0, 1)]
        elif k == 'aloe': [t.blade(x, y, z, .36 * s, a, .6, .035, '~folis') for a in [TAU * j / 9 for j in range(9)]]
        else: t.blob((x, y, z + .14), (.17 * s, .17 * s, .16 * s), '~foli', 6, .14); [t.blob((x + .13 * cos(a), y + .13 * sin(a), z + .22 + .05 * (j % 2)), .045, k, 5) for j, a in enumerate((0, 1.3, 2.6, 3.9, 5.2))]
def garden(t, W=3.6, D=2.6, rows=(('leafy', 'leafg'),) * 4, edge=None, soil='earth', stakes=None, mound=False):
    """Beds of what they grow here."""
    if edge: [t.b(0, i * D / 2, 0, W + .1, .08, .16 if edge not in ('stone', 'cobble', 'corals', 'basaltt', 'coralr') else .26, edge) for i in (-1, 1)]; [t.b(i * W / 2, 0, 0, .08, D, .16 if edge not in ('stone', 'cobble', 'corals', 'basaltt', 'coralr') else .26, edge) for i in (-1, 1)]
    n = len(rows)
    for i, q in enumerate(rows):
        k, c = q[0], q[1]; y = -D / 2 + D * (i + .5) / n; m = int(W / (.5 if k not in ('maize', 'staked', 'manioc', 'cane') else .55))
        if mound: [t.dome(-W / 2 + W * (j + .5) / m, y, 0, .25, .25, .16, soil, 7, 1) for j in range(m)]; z = .13
        else: t.poly([(-W / 2 + .05, y - D / n * .42, .02), (W / 2 - .05, y - D / n * .42, .02), (W / 2 - .05, y, .11), (-W / 2 + .05, y, .11)], soil); t.poly([(-W / 2 + .05, y, .11), (W / 2 - .05, y, .11), (W / 2 - .05, y + D / n * .42, .02), (-W / 2 + .05, y + D / n * .42, .02)], soil); z = .10
        for j in range(m):
            x = -W / 2 + W * (j + .5) / m
            if k == 'leafy': t.lathe((x, y, z - .02), [(.04, 0), (.15, .08), (.08, .17), (0, .15)], leafm(c), 6)
            elif k == 'cabbage': t.blob((x, y, z + .09), (.14, .14, .11), leafm(c), 6, .08); 
            elif k == 'low': t.blob((x, y, z + .05), (.17, .14, .08), leafm(c), 6, .15, j); len(q) > 2 and t.blob((x + .08, y - .08, z + .09), .04, q[2], 5)
            elif k == 'maize': t.bar((x, y, z), (x, y, z + 1.45), .018, 'leafg', 4, .008); [t.blade(x, y, z + .25 + .28 * v, .5, v * 2.3 + j, .85, .04, leafm(c)) for v in range(4)]; t.blob((x + .04, y - .02, z + .82), (.035, .035, .11), 'maize', 5); t.poly([(x - .06, y, z + 1.4), (x + .06, y, z + 1.4), (x, y, z + 1.68)], 'straw', None, None, True)
            elif k == 'grass': [t.blade(x + .08 * cos(a), y + .06 * sin(a), z, .55, a, .4, .02, leafm(c)) for a in (0, 1.6, 3.1, 4.7)]
            elif k == 'taro': [(t.bar((x, y, z), (x + .16 * cos(a), y + .16 * sin(a), z + .38), .008, 'leafg', 3), t.poly([(x + .16 * cos(a) - .12 * sin(a), y + .16 * sin(a) + .12 * cos(a), z + .37), (x + .06 * cos(a), y + .06 * sin(a), z + .42), (x + .16 * cos(a) + .12 * sin(a), y + .16 * sin(a) - .12 * cos(a), z + .37), (x + .40 * cos(a), y + .40 * sin(a), z + .26)], leafm(c), None, None, True)) for a in (.3 + j, 2.4 + j, 4.5 + j)]
            elif k == 'manioc': t.bar((x, y, z), (x, y, z + .8), .018, 'brown', 4); [t.blade(x, y, z + .7, .45, a, .9, .05, leafm(c)) for a in (0, 1.2, 2.5, 3.7, 5)]
            elif k == 'staked': t.bar((x, y, 0), (x, y, 1.7), .016, 'bark', 4); [t.blob((x + .03, y, z + .3 + .42 * v), (.14, .12, .22), leafm(c), 6, .16, v + j) for v in range(3)]
            elif k == 'cane': [t.bar((x + .05 * a, y + .04 * a, z), (x + .09 * a, y + .05 * a, z + 1.5), .016, 'melon', 4) for a in (-1, 0, 1)]; [t.blade(x, y, z + 1.2, .6, a, .8, .035, leafm(c)) for a in (0, 1.6, 3.1, 4.7)]
            elif k == 'gourd': t.blob((x, y, z + .05), (.24, .18, .08), leafm(c), 6, .2, j); j % 2 and t.blob((x + .1, y - .1, z + .08), (.12, .12, .10), q[2] if len(q) > 2 else 'squash', 6)
            elif k == 'flower': t.blob((x, y, z + .10), (.13, .13, .13), '~leafg', 6, .1, j); t.blob((x, y - .02, z + .22), .06, c, 5)
    t.meta['soft'] = True; t.boxes = []
def pergola(t, W=3.0, D=2.0, mat='bark', leaf='~foli', fruit='purple'): [t.cyl((i * W / 2, j * D / 2, 0), (i * W / 2, j * D / 2, 2.3), .05, .045, mat, 6) for i in (-1, 1) for j in (-1, 1)]; [t.bar((-W / 2 - .2, j * D / 2, 2.3), (W / 2 + .2, j * D / 2, 2.3), .035, mat) for j in (-1, 1)]; [t.bar((-W / 2 + W * i / 4, -D / 2 - .2, 2.36), (-W / 2 + W * i / 4, D / 2 + .2, 2.36), .025, mat) for i in range(5)]; [t.blob((-W / 2 + W * (i % 4 + .3) / 4, (-.5 + (i // 4)) * D * .7, 2.46), (.50, .42, .13), leaf, 7, .14, i) for i in range(8)]; fruit and [t.lathe((-W / 2 + W * i / 4, (-1) ** i * D * .24, 2.11), [(0, 0), (.07, .12), (.02, .24)], fruit, 6) for i in range(5)]; [t.solid(i * W / 2 - .08, j * D / 2 - .08, i * W / 2 + .08, j * D / 2 + .08, 2.3) for i in (-1, 1) for j in (-1, 1)]
def laundry(t, w=3.6, h=2.1, cloths=('linen', 'bluecl', 'linen', 'redcl'), mat='palew', poles=True): poles and [t.cyl((i * w / 2, 0, 0), (i * w / 2, 0, h + .1), .035, .03, mat, 5) for i in (-1, 1)]; t.tube([(-w / 2, 0, h), (0, 0, h - .14), (w / 2, 0, h)], .008, 'rope', 3); n = len(cloths); [t.hangcloth(-w / 2 + w * (i + .5) / n, 0, h - .95 - .1 * (i % 2), h - .12, w / n * .74, c, 2, .03) for i, c in enumerate(cloths)]
