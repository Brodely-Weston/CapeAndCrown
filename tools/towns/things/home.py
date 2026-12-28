"""Stage 2.33: what stands in a house. Each function draws one thing into t (shape.Th); things that stand against a wall are pushed back to it afterwards."""
from shape import *


# ---- to sit on
def stool(t, h=.44, w=.36, mat='oak', top=None, shape='round', legs=3, cush=None):
    top = top or mat
    if shape == 'round':
        t.cyl((0, 0, h - .05), (0, 0, h), w / 2, w / 2, top, 9); [t.cyl((w * .42 * cos(a), w * .42 * sin(a), 0), (w * .26 * cos(a), w * .26 * sin(a), h - .04), .020, .024, mat, 5, False) for a in [TAU * i / legs + .4 for i in range(legs)]]
    elif shape == 'square': t.bb(0, 0, h - .05, w, w, .05, top, skip=''); t.legs(0, 0, w - .08, w - .08, h - .05, .035, mat); [t.b(0, i * (w / 2 - .05), h * .3, w - .08, .025, .03, mat) for i in (-1, 1)]
    elif shape == 'drum': t.lathe((0, 0, 0), [(.40 * w, 0), (.50 * w, .3 * h), (.50 * w, .7 * h), (.42 * w, h), (0, h)], mat, 10); t.cyl((0, 0, h - .012), (0, 0, h + .005), .38 * w, .38 * w, top, 10)
    elif shape == 'block': t.lathe((0, 0, 0), [(.42 * w, 0), (.34 * w, .5 * h), (.50 * w, .86 * h), (.50 * w, h), (0, h * .94)], mat, 9)
    elif shape == 'x': [(t.box((0, i * w * .42, h / 2), (.045, .03, h * 1.28), mat, (0, a, 0))) for i in (-1, 1) for a in (.72, -.72)]; t.poly([(-w * .5, -w * .46, h), (w * .5, -w * .46, h), (w * .5, w * .46, h), (-w * .5, w * .46, h)], top, None, None, True)
    elif shape == 'carved':        # one block: a curved seat on a pierced foot
        t.b(0, 0, 0, w * .9, w * .56, .05, mat); [t.b(i * w * .28, 0, .05, .07, w * .46, h - .12, mat) for i in (-1, 1)]; t.b(0, 0, .05, .10, w * .4, h - .12, top); G = [[(w * .62 * (j / 4 - .5) * 2 * .8, y, h - .02 + .10 * ((j / 4 - .5) * 2) ** 2 - (.07 if k else 0)) for j in range(5)] for k, y in ((0, -w * .30), (0, w * .30))]; t.grid(G, top, lambda i, j: (j * .2, i * .3), True); t.grid([[(p[0], p[1], p[2] - .07) for p in r] for r in G][::-1], mat, lambda i, j: (j * .2, i * .3)); [t.poly([G[i][j], G[i][j + 1], (G[i][j + 1][0], G[i][j + 1][1], G[i][j + 1][2] - .07), (G[i][j][0], G[i][j][1], G[i][j][2] - .07)][::1 if i else -1], mat, None, None, True) for i in (0, 1) for j in range(4)]
    if cush: t.b(0, 0, h, w * .92, w * .92, .05, cush)
    t.seat(0, 0, h + (.05 if cush else 0))
def chair(t, h=.46, w=.50, back=1.06, mat='oak', seat=None, backm=None, arms=False, curved=False, slats=2, cush=None):
    d = w * .94; t.bb(0, 0, h - .04, w, d, .04, seat or mat, skip=''); t.legs(0, 0, w - .07, d - .07, h - .04, .036, mat); z = back - h
    [t.box((i * (w / 2 - .03), d / 2 - .03 + .03, h + z / 2), (.045, .045, z), mat, (-.08, 0, 0)) for i in (-1, 1)]
    if backm: t.box((0, d / 2 + .0, h + z * .52), (w - .10, .025, z * .74), backm, (-.08, 0, 0))
    else: [t.box((0, d / 2 - .02 + .05 * q, h + z * (.32 + .60 * q)), (w - .08, .025, .10), mat, (-.08, 0, 0)) for q in [i / max(1, slats - 1) for i in range(slats)]]
    if arms: [(t.b(i * (w / 2 - .02), -.02, h + .20, .045, d - .02, .035, mat), t.b(i * (w / 2 - .02), -d / 2 + .05, h, .04, .04, .20, mat)) for i in (-1, 1)]
    if curved: t.torus((0, .02, h + .26), w * .52, .018, mat, 8, 4, (-.2, PI + .2), 'z')
    if cush: t.b(0, -.01, h, w - .08, d - .08, .05, cush)
    t.seat(0, -.02, h + (.05 if cush else 0))
def bench(t, w=1.5, d=.34, h=.45, mat='oak', back=None, legs='board', stone=False, top=None):
    top = top or mat; t.bb(0, 0, h - .06, w, d, .06, top, skip='')
    if legs == 'board' or stone: [t.b(i * (w / 2 - .22), 0, 0, .06 if not stone else .22, d * .86, h - .06, mat) for i in (-1, 1)]
    else: t.legs(0, 0, w - .24, d - .10, h - .06, .045, mat, 0, .03)
    if back: [t.b(i * (w / 2 - .10), d / 2 - .03, h, .05, .05, back, mat) for i in (-1, 1)]; [t.b(0, d / 2 - .03, h + back * v, w, .03, .11, top) for v in (.30, .72)]
    [t.seat(x, -.02, h) for x in ([-w / 4, w / 4] if w < 2 else [-w / 3, 0, w / 3])]
def cushion(t, w=.6, d=.6, h=.12, mat='linen', n=1, trim=None):
    for i in range(n): z = i * h * .92; s = 1 - .06 * i; t.lathe((0, 0, z), [(.44, 0), (.52, h * .5), (.44, h), (0, h * 1.04)], mat, 4 if d == w else 4, scale=(w * 1.36 * s, d * 1.36 * s), arc=(PI / 4, PI / 4 + TAU), flat=False)
    if trim: [t.blob((i * w * .46, j * d * .46, h * .5), .03, trim, 4) for i in (-1, 1) for j in (-1, 1)]
    t.seat(0, 0, h * n)
def divan(t, w=2.2, d=.75, h=.36, mat='oak', cloth='rug', bol='redcl', n=3):
    t.bb(0, 0, 0, w, d, h * .62, mat); t.bb(0, 0, h * .62, w, d, h * .38, cloth); t.sheet((-w / 2, -d / 2 - .012, h * .30), (w / 2, -d / 2 - .012, h * .30), (w / 2, -d / 2 - .012, h), (-w / 2, -d / 2 - .012, h), cloth, False) if atlas.R.get(MATS.region, {}).get(cloth, (0, 1))[1] == 0 else None
    for i in range(n): x = -w / 2 + w * (i + .5) / n; t.box((x, d / 2 - .10, h + .20), (w / n - .04, .16, .40), bol, (-.16, 0, 0)); t.seat(x, -.06, h)

# ---- tables, trays, mats and beds
def table(t, w=1.5, d=.8, h=.76, mat='oak', top=None, legs='post', cloth=None, th=.05, things=(), round_=False, low=False):
    top = top or mat
    if round_: t.cyl((0, 0, h - th), (0, 0, h), w / 2, w / 2, top, 14)
    else: t.bb(0, 0, h - th, w, d, th, top, skip='')
    if legs == 'post': t.legs(0, 0, (w if not round_ else w * .62) - .12, (d if not round_ else w * .62) - .12, h - th, .05, mat); round_ or [t.b(0, i * (d / 2 - .07), h - th - .09, w - .2, .025, .09, mat) for i in (-1, 1)]
    elif legs == 'trestle': [(t.box((i * w * .34, j * d * .20, (h - th) / 2), (.06, .05, (h - th) * 1.08), mat, (j * .36, 0, 0))) for i in (-1, 1) for j in (-1, 1)]; [t.b(i * w * .34, 0, h - th - .06, .07, d * .8, .06, mat) for i in (-1, 1)]; [t.b(i * w * .34, 0, h * .30, .05, d * .44, .05, mat) for i in (-1, 1)]; t.b(0, 0, h * .32, w * .68, .04, .06, mat)
    elif legs == 'board': [t.b(i * (w / 2 - .10), 0, 0, .04, d * .8, h - th, mat) for i in (-1, 1)]; t.b(0, 0, h * .2, w - .2, .03, .07, mat)
    elif legs == 'scroll': [(t.b(i * (w / 2 - .05), j * (d / 2 - .05), 0, .05, .05, h - th, mat), t.b(i * (w / 2 - .14), j * (d / 2 - .05), h - th - .10, .16, .03, .10, mat)) for i in (-1, 1) for j in (-1, 1)]; [t.b(0, j * (d / 2 - .05), h - th - .05, w - .1, .03, .05, mat) for j in (-1, 1)]; t.b(-w / 2 + .02, 0, h, .04, d, .05, top) if not low else None; t.b(w / 2 - .02, 0, h, .04, d, .05, top) if not low else None
    elif legs == 'tripod': t.cyl((0, 0, .1), (0, 0, h - th), .035, .035, mat, 6); [t.bar((0, 0, .18), (.26 * cos(a), .26 * sin(a), 0), .02, mat) for a in (.5, 2.6, 4.7)]
    elif legs == 'drum': t.lathe((0, 0, 0), [(w * .34, 0), (w * .28, (h - th) * .5), (w * .36, h - th)], mat, 8)
    if cloth: t.b(0, 0, h, w * .5, d + .02, .008, cloth); [t.poly([(-w * .25, j * (d / 2 + .012), h - .22), (w * .25, j * (d / 2 + .012), h - .22), (w * .25, j * (d / 2 + .012), h + .008), (-w * .25, j * (d / 2 + .012), h + .008)][::-j], cloth, None, None, True) for j in (-1, 1)]
    dress(t, w, d, h + (.01 if cloth else 0), things)
def dress(t, w, d, z, things):
    """Small ware on a table: a list of (what, colour[, x, y]); places come by themselves."""
    n = len(things)
    for i, q in enumerate(things):
        k, c = q[0], q[1]; x, y = (q[2], q[3]) if len(q) > 3 else (-w * .38 + w * .76 * (i + .5) / n, d * .16 * (-1) ** i)
        if k in ('bowl', 'dish', 'cup', 'bottle', 'jar', 'vase', 'chalice', 'cook', 'kettle', 'round', 'tripod', 'gourd'): s = {'bowl': (.20, .09), 'dish': (.30, .045), 'cup': (.09, .11), 'bottle': (.15, .30), 'jar': (.20, .24), 'vase': (.18, .32), 'chalice': (.14, .20), 'cook': (.26, .20), 'kettle': (.20, .20), 'round': (.24, .22), 'tripod': (.18, .14), 'gourd': (.16, .28)}[k]; t.pot(x, y, z, *s, c, k, 8)
        elif k == 'food': t.pot(x, y, z, .30, .06, c, 'dish', 9); t.dome(x, y, z + .03, .12, .12, .07, q[4] if len(q) > 4 else 'riceh' if MATS.region in ('india', 'east') else 'bread', 7, 1)
        elif k == 'heap': t.dome(x, y, z, .14, .12, .09, c, 7, 1)
        elif k == 'loaf': t.dome(x, y, z, .15, .10, .09, c, 7, 1)
        elif k == 'candle': t.lathe((x, y, z), [(.06, 0), (.02, .03), (.02, .12), (.045, .13)], '!brass', 7); t.cyl((x, y, z + .13), (x, y, z + .26), .014, .013, 'candle', 5); t.flame(x, y, z + .26, .06)
        elif k == 'lamp': t.pot(x, y, z, .13, .06, c, 'bowl', 7); t.flame(x + .05, y, z + .05, .06)
        elif k == 'book': t.box((x, y, z + .02), (.26, .19, .04), c, (0, 0, .3)); t.box((x, y, z + .045), (.24, .17, .012), 'paper', (0, 0, .3))
        elif k == 'page': t.sheet((x - .14, y - .10, z + .006), (x + .14, y - .10, z + .006), (x + .14, y + .10, z + .006), (x - .14, y + .10, z + .006), c, False)
        elif k == 'box': t.b(x, y, z, .24, .16, .12, c)
        elif k == 'basket': t.basket(x, y, z, .28, .14, c, q[4] if len(q) > 4 else None, 8)
        elif k == 'scales': scales(t, x, y, z)
        elif k == 'coins': [t.cyl((x + .05 * i, y + .03 * (i % 2), z), (x + .05 * i, y + .03 * (i % 2), z + .015 * (1 + i % 3)), .016, .016, c, 6) for i in range(4)]
        elif k == 'roll': [t.cyl((x - .14, y + .05 * j, z + .025), (x + .14, y + .05 * j, z + .025), .025, .025, c, 6) for j in (-1, 0, 1)]
        elif k == 'fish': t.b(x, y, z, .36, .18, .015, 'palew'); [t.blob((x, y + j * .05, z + .03), (.14, .022, .02), c, 6) for j in (-1, 0, 1)]
        elif k == 'joint': t.pot(x, y, z, .30, .04, 'tin', 'dish', 8); t.blob((x, y, z + .07), (.12, .08, .06), 'meat', 7)
        elif k == 'sticks': [t.cyl((x + .02 * j, y - .1, z + .01), (x + .02 * j, y + .1, z + .01), .005, .004, c, 4) for j in (-1, 1)]
        elif k == 'game': t.b(x, y, z, .36, .36, .04, c); [t.cyl((x - .14 + .07 * (j % 5), y - .12 + .08 * (j // 5), z + .04), (x - .14 + .07 * (j % 5), y - .12 + .08 * (j // 5), z + .055), .018, .018, ('black', 'white')[(j * 7 // 3) % 2], 5) for j in range(14)]
def scales(t, x, y, z, h=.42, mat='!brass'):
    t.lathe((x, y, z), [(.09, 0), (.02, .03), (.015, h)], mat, 7); t.bar((x - .20, y, z + h - .02), (x + .20, y, z + h - .02), .009, mat, 4)
    for i in (-1, 1): t.pot(x + i * .19, y, z + h * .30, .15, .03, mat, 'dish', 7); [t.bar((x + i * .19 + .06 * cos(a), y + .06 * sin(a), z + h * .36), (x + i * .19, y, z + h - .02), .003, 'rope', 3) for a in (0, 2.1, 4.2)]
def tray(t, w=.6, h=.24, mat='oak', top=None, things=(), legs=True, round_=True):
    if round_: t.lathe((0, 0, h - .03), [(w / 2 * .92, 0), (w / 2, .05), (w / 2 * .95, .05), (w / 2 * .90, .015), (0, .015)], top or mat, 12)
    else: t.bb(0, 0, h - .03, w, w * .74, .03, top or mat, skip=''); [t.b(i * w / 2, 0, h, .015, w * .74, .02, mat) for i in (-1, 1)]; [t.b(0, i * w * .37, h, w, .015, .02, mat) for i in (-1, 1)]
    if legs: t.legs(0, 0, w * .56, w * .5, h - .03, .035, mat, 0, .03)
    dress(t, w * .8, w * .6, h - .01, things)
def spread(t, w=1.8, d=1.2, mat='mat', th=.02, fringe=None, once=False, roll=False):
    if once: t.b(0, 0, 0, w, d, th * .8, 'dbrown', skip='zZ'); t.sheet((-w / 2, -d / 2, th), (w / 2, -d / 2, th), (w / 2, d / 2, th), (-w / 2, d / 2, th), mat, False)
    else: t.bb(0, 0, 0, w, d, th, mat)
    if fringe: [t.poly([(-w / 2 + w * i / 10, j * d / 2, th * .6), (-w / 2 + w * (i + .6) / 10, j * d / 2, th * .6), (-w / 2 + w * (i + .3) / 10, j * (d / 2 + .06), .004)], fringe, None, None, True) for i in range(10) for j in (-1, 1)] if d < w else [t.poly([(j * w / 2, -d / 2 + d * i / 10, th * .6), (j * w / 2, -d / 2 + d * (i + .6) / 10, th * .6), (j * (w / 2 + .06), -d / 2 + d * (i + .3) / 10, .004)], fringe, None, None, True) for i in range(10) for j in (-1, 1)]
    if roll: t.roll((-w / 2, d / 2 - .06, .09), (w / 2, d / 2 - .06, .09), .08, mat)
def bed(t, w=1.0, d=2.05, h=.42, mat='oak', cover='wool', sheet_='linen', head=.95, foot=.62, kind='frame', post=0, cloth=None, pillow='linen', slat='rope'):
    """Its head at the wall."""
    y1 = d / 2
    if kind == 'frame':
        t.b(0, 0, h - .16, w, d, .14, mat); t.legs(0, 0, w - .08, d - .08, h - .1, .06, mat); head and t.b(0, y1 - .03, h - .16, w, .05, head - h + .16, mat); foot and t.b(0, -y1 + .03, h - .16, w, .05, foot - h + .16, mat)
        t.bb(0, 0, h - .02, w - .10, d - .10, .12, sheet_); t.bb(0, -d * .11, h + .02, w - .04, d * .70, .11, cover); t.box((0, y1 - .26, h + .15), (w * .74, .32, .11), pillow, (.18, 0, 0)); z = h + .12
    elif kind == 'strung':         # a frame strung with cord, on turned legs
        [t.b(i * (w / 2 - .03), 0, h - .06, .05, d, .06, mat) for i in (-1, 1)]; [t.b(0, j * (d / 2 - .03), h - .06, w, .05, .06, mat) for j in (-1, 1)]; [t.lathe((i * (w / 2 - .03), j * (d / 2 - .03), 0), [(.03, 0), (.05, h * .3), (.03, h * .5), (.05, h * .8), (.035, h + .06), (0, h + .08)], mat, 6) for i in (-1, 1) for j in (-1, 1)]; t.b(0, 0, h - .035, w - .1, d - .1, .012, slat); cover and t.bb(0, -d * .12, h - .02, w - .12, d * .6, .03, cover); t.roll((-w * .3, y1 - .22, h + .05), (w * .3, y1 - .22, h + .05), .075, pillow); z = h
    elif kind == 'platform':       # boards or poles on forked posts, a mat or hides on top
        [t.b(0, -d / 2 + d * (i + .5) / 9, h - .06, w, d / 9 - .02, .05, mat) if slat != 'pole' else t.bar((-w / 2, -d / 2 + d * (i + .5) / 9, h - .05), (w / 2, -d / 2 + d * (i + .5) / 9, h - .05), .035, mat) for i in range(9)]; [t.bar((i * (w / 2 - .1), -d / 2, h - .11), (i * (w / 2 - .1), d / 2, h - .11), .035, mat) for i in (-1, 1)]; [t.cyl((i * (w / 2 - .1), j * (d / 2 - .15), 0), (i * (w / 2 - .1), j * (d / 2 - .15), h - .08), .045, .04, mat, 5, False) for i in (-1, 1) for j in (-1, 1)]; t.bb(0, 0, h - .012, w - .06, d - .1, .035, cover); pillow and t.roll((-w * .3, y1 - .2, h + .08), (w * .3, y1 - .2, h + .08), .06, pillow); z = h + .02
    elif kind == 'floor':          # a pallet or quilts on the floor
        t.bb(0, 0, 0, w, d, .10 * h / .42, sheet_); t.bb(0, -d * .10, .06 * h / .42, w + .04, d * .72, .10 * h / .42, cover); pillow and (t.roll((-w * .24, y1 - .2, .16), (w * .24, y1 - .2, .16), .07, pillow) if slat != 'wood' else t.b(0, y1 - .2, .08, .28, .11, .14, pillow)); z = .14
    elif kind == 'box':            # a cupboard bed, shut in with boards
        H = 1.9; t.b(0, y1 - .02, 0, w, .04, H, mat); [t.b(i * (w / 2 - .02), 0, 0, .04, d, H, mat) for i in (-1, 1)]; t.b(0, 0, H, w + .06, d + .06, .06, mat); t.b(0, -y1 + .02, 0, w, .04, h + .12, mat); t.b(0, -y1 + .02, H - .24, w, .04, .24, mat); t.bb(0, 0, h - .1, w - .1, d - .1, .12, sheet_); t.bb(0, -d * .1, h - .04, w - .1, d * .7, .11, cover); t.box((0, y1 - .24, h + .1), (w * .7, .3, .11), pillow, (.18, 0, 0)); cloth and t.hangcloth(-w * .32, -y1 - .02, h + .1, H - .1, w * .32, cloth, 2, .03); z = h + .06
    elif kind == 'canopy':         # a Chinese bed: a railing and a tester on posts
        t.b(0, 0, h - .14, w, d, .14, mat); t.legs(0, 0, w - .1, d - .1, h - .1, .08, mat); H = 2.05; [t.b(i * (w / 2 - .03), j * (d / 2 - .03), h, .05, .05, H - h, mat) for i in (-1, 1) for j in (-1, 1)]; t.b(0, 0, H, w + .04, d + .04, .06, mat); [t.b(i * (w / 2 - .03), 0, h + .04, .02, d - .1, .30, slat) for i in (-1, 1)]; t.b(0, d / 2 - .03, h + .04, w - .1, .02, .36, slat); t.bb(0, 0, h, w - .08, d - .08, .05, sheet_); t.bb(-.0, -d * .1, h + .04, w - .1, d * .66, .07, cover); t.b(0, y1 - .24, h + .05, .36, .13, .12, pillow); z = h + .06
        if cloth: [t.box((i * (w / 2 - .03), -d / 2 + .16, (H + h) / 2 + .1), (.03, .26, H - h - .3), cloth) for i in (-1, 1)]; t.b(0, -d / 2 + .02, H - .22, w, .02, .22, cloth)
    t.meta['lie'] = [0, round(z, 2), 0]
def hammock(t, L=2.2, h=.95, w=.9, mat='cotton', cord='rope', posts='bark'):
    n = 8; G = []
    for i in range(n + 1): a = i / n; x = -L * .36 + L * .72 * a; s = sin(PI * a); ww = w * (.16 + .84 * s ** .6) / 2; z = h - .10 - .42 * s; G.append([(x, -ww, z + .24 * s), (x, -ww * .5, z + .05), (x, 0, z), (x, ww * .5, z + .05), (x, ww, z + .24 * s)])
    t.grid(G, mat, lambda i, j: (i * .3, j * .25), True)
    for s in (-1, 1): e = G[0] if s < 0 else G[-1]; p = (s * L * .5, 0, h + .22); [t.bar(e[j], p, .008, cord, 3) for j in (0, 2, 4)]; posts and t.cyl((s * L * .53, 0, 0), (s * L * .5, 0, h + .5), .055, .045, posts, 6)
    t.meta['lie'] = [0, round(h - .46, 2), 90]
def cradle(t, mat='oak', cover='bluecl', kind='rock'):
    if kind == 'rock': w, d = .46, .82; t.b(0, 0, .14, w * .8, d * .9, .02, mat); [t.box((i * w * .46, 0, .28), (.025, d, .32), mat, (0, i * .22, 0)) for i in (-1, 1)]; [t.box((0, j * d / 2, .30), (w * .95, .025, .36 + (.14 if j > 0 else 0)), mat) for j in (-1, 1)]; [t.torus((0, j * d * .36, .52), .52, .018, mat, 5, 4, (PI * 1.36, PI * 1.64), 'y') for j in (-1, 1)]; t.bb(0, -.06, .20, w * .84, d * .74, .16, cover); t.b(0, d * .32, .24, w * .6, .18, .12, 'linen')
    elif kind == 'hang': t.legs(0, 0, .9, .1, 1.3, .05, mat); t.bar((-.5, 0, 1.3), (.5, 0, 1.3), .03, mat); G = [[(-.32 + .64 * i / 5, y, .55 + .10 * abs(y) / .2 - .12 * sin(PI * i / 5)) for y in (-.2, 0, .2)] for i in range(6)]; t.grid(G, cover, lambda i, j: (i * .2, j * .2), True); [t.bar((i * .32, 0, .58), (i * .2, 0, 1.3), .01, 'rope', 3) for i in (-1, 1)]
    elif kind == 'board': t.box((0, 0, .435), (.30, .03, .86), mat, (-.12, 0, 0)); t.box((0, -.05, .42), (.16, .10, .10), cover, (-.12, 0, 0)); t.blob((0, -.09, .42), (.12, .09, .28), cover, 7); t.blob((0, -.10, .72), .075, 'skin', 7); [t.box((0, -.10, z), (.26, .16, .03), 'leather', (-.12, 0, 0)) for z in (.28, .52)]; t.torus((0, .012, .74), .15, .012, mat, 6, 3, (0, PI), 'y'); [t.bar((i * .15, .02, .74), (i * .12, -.12, .70), .010, mat, 4) for i in (-1, 1)]

# ---- to keep things in
def chest(t, w=1.0, d=.52, h=.56, mat='oak', band='iron', lid='flat', legs=0, front=None, lock=True):
    z = legs; t.bb(0, 0, z, w, d, h * .72, mat, skip='zZ'); front and t.b(0, -d / 2 - .006, z + .05, w * .8, .012, h * .56, front)
    if lid == 'flat': t.bb(0, 0, z + h * .72, w + .04, d + .04, .06, mat)
    else: G = [[(x, -d / 2 * 1.03 * cos(PI * i / 6), z + h * .72 + d * .42 * sin(PI * i / 6)) for x in (-w / 2 - .01, w / 2 + .01)] for i in range(7)]; t.grid(G, mat, lambda i, j: (j * w / .8, i * .12)); [t.poly([(s * (w / 2 + .01), -d / 2 * 1.03 * cos(PI * i / 6), z + h * .72 + d * .42 * sin(PI * i / 6)) for i in range(7)][::-s], mat) for s in (-1, 1)]
    if band: [(t.b(x, 0, z, .045, d + .016, h * .72, band), t.b(x, 0, z + h * .72, .045, d + .056, .066, band) if lid == 'flat' else t.grid([[(x + e, -d / 2 * 1.06 * cos(PI * i / 6), z + h * .72 + d * .44 * sin(PI * i / 6)) for e in (-.022, .022)] for i in range(7)], band, lambda i, j: (0, 0))) for x in (-w * .32, w * .32)]
    if lock: t.b(0, -d / 2 - .012, z + h * .54, .10, .02, .13, '!brass' if band != 'iron' else 'iron')
    if legs: t.legs(0, 0, w - .06, d - .06, z, .05, mat)
def hamper(t, w=.62, d=.44, h=.42, mat='weave', trim='weaved', lid=True): t.bb(0, 0, 0, w, d, h * .72, mat, skip='zZ'); [t.b(i * w / 2, j * d / 2, 0, .03, .03, h * .72, trim) for i in (-1, 1) for j in (-1, 1)]; lid and (t.bb(0, 0, h * .72, w + .03, d + .03, h * .24, mat), t.b(0, 0, h * .70, w + .045, d + .045, .03, trim)); t.b(0, 0, h * .30, w + .012, d + .012, .02, trim)
def shelf(t, w=1.3, d=.32, h=1.8, mat='oak', rows=3, fill=None, back=True, seed=3):
    """fill: one of the kinds below for each board, from the bottom."""
    q = np.random.RandomState(seed); [t.b(i * (w / 2 - .02), 0, 0, .04, d, h, mat) for i in (-1, 1)]; back and t.b(0, d / 2 - .01, 0, w - .06, .02, h, mat); L = [.10 + (h - .16) * i / rows for i in range(rows)] + [h - .05]; [t.b(0, 0, z, w - .06, d - .01, .035, mat) for z in L]
    for i, z in enumerate(L[:-1]):
        f = (fill or ['pots'])[i % len(fill or [1])]; z += .035; sp = (h - .16) / rows - .10; W = w - .16
        k, c = (f, 'clay') if isinstance(f, str) else (f[0], f[1]); c2 = f[2] if not isinstance(f, str) and len(f) > 2 else c
        if k == 'pots': n = 4; [t.pot(-W / 2 + W * (j + .5) / n, 0, z, .22, min(sp, .24 + .07 * (j % 2)), (c, c2)[j % 2], ('jar', 'round', 'bottle', 'vase')[(j + i) % 4], 6) for j in range(n)]
        elif k == 'plates': n = 4; [t.cyl((-W / 2 + W * (j + .5) / n, .10, z + .13), (-W / 2 + W * (j + .5) / n, .07, z + .125), .12, .125, (c, c2)[j % 2], 9) for j in range(n)]
        elif k == 'bowls': n = 5; [t.pot(-W / 2 + W * (j + .5) / n, 0, z + .07 * v, .20, .09, (c, c2)[(j + v) % 2], 'bowl', 7) for j in range(n) for v in range(1 + j % 2)]
        elif k == 'cloth': n = 4; [t.b(-W / 2 + W * (j + .5) / n, 0, z + .085 * v, W / n - .04, d * .72, .075, f[1 + (j + v) % (len(f) - 1)]) for j in range(n) for v in range(q.randint(2, 4))]
        elif k == 'rolls': n = 6; [t.cyl((-W / 2 + W * (j + .5) / n, -d * .4, z + .07 + .13 * v), (-W / 2 + W * (j + .5) / n, d * .4, z + .07 + .13 * v), .065, .065, f[1 + (j + v) % (len(f) - 1)], 7) for j in range(n) for v in range(2)]
        elif k == 'baskets': n = 3; [t.basket(-W / 2 + W * (j + .5) / n, 0, z, .32, .20, 'weave', f[1 + j % (len(f) - 1)], 8) for j in range(n)]
        elif k == 'boxes': n = 4; [t.b(-W / 2 + W * (j + .5) / n, 0, z, W / n - .05, d * .7, .16 + .06 * (j % 2), (c, c2)[j % 2]) for j in range(n)]
        elif k == 'books': t.sheet((-W / 2, -d * .2, z), (W / 2, -d * .2, z), (W / 2, -d * .2, z + .30), (-W / 2, -d * .2, z + .30), 'books', False) if MATS.region in ('europe', 'islam') else [t.b(-W / 2 + W * (j + .5) / 4, 0, z, .20, .24, .14 + .05 * (j % 3), 'books') for j in range(4)]; t.b(0, d * .06, z, W, d * .5, .24, 'paper', skip='z')
        elif k == 'loaves': n = 5; [t.dome(-W / 2 + W * (j + .5) / n, 0, z, .11, .13, .10, c, 7, 1) for j in range(n)]
        elif k == 'coils': n = 4; [t.torus((-W / 2 + W * (j + .5) / n, 0, z + .13), .10, .035, 'ropet', 9, 4, up='y') for j in range(n)]
        elif k == 'drawers': n = 5; [(t.b(-W / 2 + W * (j + .5) / n, -d * .42, z + (sp / 2) * v, W / n - .02, .03, sp / 2 - .02, mat), t.blob((-W / 2 + W * (j + .5) / n, -d * .48, z + (sp / 2) * (v + .5)), .018, '!brass', 4)) for j in range(n) for v in range(2)]
        elif k == 'jars': n = 3; [t.pot(-W / 2 + W * (j + .5) / n, 0, z, .27, min(sp, .34), (c, c2)[j % 2], 'jar', 8, lid='cream') for j in range(n)]
def cupboard(t, w=1.2, d=.5, h=2.0, mat='oak', panel=None, top=(), kind='press', metal='iron'):
    if kind == 'press': t.bb(0, 0, .08, w, d, h - .08, mat); t.b(0, 0, h, w + .08, d + .06, .06, mat); t.b(0, 0, 0, w + .02, d + .02, .08, mat); [(t.b(i * w * .245, -d / 2 - .012, z, w * .43, .02, hh, panel or mat), t.b(i * w * .06, -d / 2 - .03, z + hh * .45, .03, .02, .10, metal)) for i in (-1, 1) for z, hh in ((.16, h * .40), (.24 + h * .42, h * .40))]; t.b(0, -d / 2 - .012, .18 + h * .41, w - .06, .015, .05, mat)
    elif kind == 'dresser': t.bb(0, 0, 0, w, d, .85, mat); [(t.b(i * w * .245, -d / 2 - .012, .12, w * .43, .02, .60, panel or mat), t.b(i * w * .06, -d / 2 - .03, .40, .03, .02, .08, metal)) for i in (-1, 1)]; t.b(0, d / 2 - .02, .85, w, .03, h - .85, mat); [t.b(i * (w / 2 - .02), d / 4, .85, .035, d / 2, h - .85, mat) for i in (-1, 1)]; [(t.b(0, d / 4 + .02, z, w - .06, d / 2 - .06, .03, mat), [t.cyl((-w * .36 + w * .24 * j, d / 2 - .08, z + .15), (-w * .36 + w * .24 * j, d / 2 - .11, z + .145), .10, .105, top[(j + int(z * 10)) % len(top)] if top else 'tin', 9) for j in range(4)]) for z in (1.10, 1.50)]
    elif kind == 'low': t.bb(0, 0, .08, w, d, h - .08, mat); t.b(0, 0, h, w + .05, d + .04, .03, mat); t.legs(0, 0, w - .06, d - .06, .1, .07, mat); [(t.b(i * w * .245, -d / 2 - .01, .14, w * .44, .02, h - .22, panel or mat), t.cyl((i * w * .05, -d / 2 - .035, h * .55), (i * w * .05, -d / 2 - .02, h * .55), .035, .035, '!brass', 7)) for i in (-1, 1)]; dress(t, w, d, h + .03, top)
def rack(t, w=1.0, h=1.4, mat='bamboo', things=(), n=3, pole=.025, d=.4):
    """Poles on uprights, cloths or skins or fish hung over them. things: colours."""
    [(t.bar((i * w / 2, -d / 2, 0), (i * w / 2, 0, h), pole, mat), t.bar((i * w / 2, d / 2, 0), (i * w / 2, 0, h), pole, mat)) for i in (-1, 1)]; t.bar((-w / 2 - .06, 0, h), (w / 2 + .06, 0, h), pole, mat)
    m = len(things)
    for i, c in enumerate(things): x = -w / 2 + w * (i + .5) / m; ww = w / m * .86; [t.poly([(x - ww / 2, s * .035 + s * .05, h - .75 + .12 * (i % 2)), (x + ww / 2, s * .035 + s * .05, h - .75 + .12 * (i % 2)), (x + ww / 2, s * .01, h + .03), (x - ww / 2, s * .01, h + .03)], c, None, None, True) for s in (-1, 1)]

# ---- fire, cooking, water
def hearth(t, kind='wall', w=1.8, mat='plast', stone='stone', pot='iron', h=2.6, extra=None):
    if kind == 'wall':             # a chimney hood on a stone hearth
        t.b(0, -.10, 0, w, .95, .16, stone); [t.b(i * (w / 2 - .10), .04, .16, .20, .62, .95, stone) for i in (-1, 1)]; t.b(0, -.30, 1.08, w + .10, .16, .14, 'oak'); t.b(0, .32, .16, w - .4, .06, .95, 'charcoal'); G = [[(-w / 2, -.36, 1.22), (w / 2, -.36, 1.22), (w / 2, .35, 1.22)], [(-w * .28, .0, h), (w * .28, .0, h), (w * .28, .35, h)]]; t.poly([G[0][0], G[0][1], G[1][1], G[1][0]], mat); [t.poly([(s * w / 2, .35, 1.22), (s * w / 2, -.36, 1.22), (s * w * .28, 0, h), (s * w * .28, .35, h)][::s], mat) for s in (-1, 1)]
        t.logs(0, .06, .16, 3, .6, .05); t.flame(0, .06, .24, .36, .3); t.bar((0, .06, 1.05), (0, .06, .72), .012, 'iron', 4); t.pot(0, .06, .46, .40, .28, pot, 'cook', 9); t.pot(-w * .34, -.34, .16, .2, .2, 'clay', 'round', 7); None
        if extra: [t.pot(-w * .3 + w * .3 * i, -.34, 1.22, .16, .18 + .05 * (i % 2), c, ('jar', 'round', 'bottle')[i % 3], 7) for i, c in enumerate(extra)]
    elif kind == 'stones': t.cyl((0, 0, 0), (0, 0, .03), .46, .46, 'ash', 10); t.stones(0, 0, 0, .46, 9, .13, stone); t.logs(0, 0, .02, 4, .74, .045); t.flame(0, 0, .10, .34, .3); t.flame(.12, .05, .08, .2, .18)
    elif kind == 'three': t.cyl((0, 0, 0), (0, 0, .03), .40, .40, 'ash', 9); t.stones(0, 0, 0, .22, 3, .15, stone, 1.2); t.logs(0, 0, .02, 3, .9, .035); t.flame(0, 0, .05, .22, .24); t.pot(0, 0, .22, .46, .34, pot, 'cook', 10, fill=extra)
    elif kind == 'tripod': t.cyl((0, 0, 0), (0, 0, .03), .42, .42, 'ash', 9); t.stones(0, 0, 0, .44, 8, .12, stone); t.logs(0, 0, .02, 3, .7, .045); t.flame(0, 0, .08, .28, .28); [t.bar((.62 * cos(a), .62 * sin(a), 0), (0, 0, 1.35), .025, 'bark') for a in (.5, 2.6, 4.7)]; t.bar((0, 0, 1.3), (0, 0, .68), .008, 'dark', 3); t.pot(0, 0, .42, .38, .28, pot, 'cook', 9, fill=extra)
    elif kind == 'irori':          # a sunken hearth in a wooden frame, a kettle on its hook
        [t.b(i * .50, 0, 0, .12, 1.12, .09, mat) for i in (-1, 1)]; [t.b(0, i * .50, 0, .88, .12, .09, mat) for i in (-1, 1)]; t.b(0, 0, 0, .9, .9, .05, 'ash'); t.logs(0, 0, .05, 3, .4, .025); t.flame(0, 0, .08, .16, .2); t.bar((0, 0, .50), (0, 0, 2.0), .016, 'bamboo', 5); t.box((0, 0, 1.0), (.26, .05, .07), mat); t.pot(0, 0, .22, .30, .22, pot, 'cook', 9, lid=mat); [t.bar((.22 * cos(a), .22 * sin(a), .05), (.17 * cos(a), .17 * sin(a), .22), .006, 'dark', 3) for a in (.6, 1.1, 2.4)]; [t.blob((.17 * cos(a), .17 * sin(a), .22), (.03, .03, .05), 'fishc', 5) for a in (.6, 1.1, 2.4)] if extra else None
    elif kind == 'stove':          # a clay range with holes for two or three pots
        n = max(1, int(w / .6)); t.bb(0, 0, 0, w, .7, .62, mat); [t.b(-w / 2 + w * (i + .5) / n, -.352, .08, .24, .02, .24, 'charcoal') for i in range(n)]; [t.flame(-w / 2 + w * (i + .5) / n, -.36, .09, .16, .18) for i in range(n)]; [t.pot(-w / 2 + w * (i + .5) / n, 0, .56, .46, .28, (pot, 'clayb')[i % 2], 'cook', 9, lid=(extra, None)[i % 2]) for i in range(n)]
    elif kind == 'portable': t.lathe((0, 0, 0), [(.15, 0), (.19, .20), (.22, .30), (.18, .30), (.14, .16)], mat, 9); t.b(0, -.17, .04, .11, .04, .10, 'charcoal'); t.dome(0, 0, .16, .14, .14, .05, 'Fire', 6, 1); t.pot(0, 0, .29, .34, .22, pot, 'cook', 9, fill=extra)
    elif kind == 'brazier': t.lathe((0, 0, .22), [(.10, 0), (.30, .10), (.36, .14), (.30, .13), (0, .07)], mat, 12); t.dome(0, 0, .31, .26, .26, .07, 'charcoal', 9, 1); [t.blob((.12 * cos(a), .12 * sin(a), .37), .045, 'Fire', 5) for a in (0, 2.1, 4.2)]; [t.bar((.30 * cos(a), .30 * sin(a), 0), (.22 * cos(a), .22 * sin(a), .30), .018, mat) for a in (.5, 2.6, 4.7)]
    elif kind == 'tile':           # a tiled stove
        t.bb(0, 0, 0, w * .62, .62, .90, stone); t.b(0, 0, .90, w * .66, .68, .06, stone); t.bb(0, .02, .96, w * .46, .50, h - 1.16, stone); t.b(0, .02, h - .20, w * .52, .56, .10, stone); t.b(0, .02, h - .10, w * .40, .44, .08, stone); t.b(0, -.315, .14, .30, .02, .26, 'charcoal'); t.flame(0, -.33, .15, .18, .2); t.b(0, 0, 0, w * .8, .84, .10, 'brickt')
    elif kind == 'russian': t.bb(0, 0, 0, w, 1.5, 1.05, mat); t.bb(0, .1, 1.05, w - .1, 1.3, .55, mat); t.b(w * .28, .45, 1.6, .42, .42, h - 1.6, mat); t.b(-.1, -.752, .60, .62, .02, .42, 'charcoal'); t.lathe((-.1, -.76, 1.0), [(.0, 0), (.001, 0)], 'charcoal', 3); t.b(-.1, -.80, .54, .84, .14, .06, stone); t.flame(-.1, -.74, .62, .22, .3); t.b(-.2, -.752, .10, .46, .02, .30, 'charcoal'); t.pot(-.36, -.80, .60, .2, .2, 'clayb', 'cook', 7); t.bb(0, .1, 1.6, w - .14, 1.24, .04, 'wool')
    elif kind == 'dome': t.dome(0, 0, 0, w / 2, w / 2, w * .56, mat, 12, 3); t.box((0, -w * .46, .24), (.40, .10, .42), mat); t.b(0, -w * .52, .06, .28, .02, .28, 'charcoal'); t.flame(0, -w * .52, .07, .18, .2)
    elif kind == 'tannur': t.lathe((0, 0, 0), [(w * .5, 0), (w * .46, w * .5), (w * .30, w * .9), (w * .25, w * .9), (w * .30, w * .6)], mat, 11); t.cyl((0, 0, w * .4), (0, 0, w * .42), w * .36, w * .36, 'Fire', 8); [t.cyl((w * .6 + .02 * i, -.1, .02 + .03 * i), (w * .6 + .02 * i, -.1, .035 + .03 * i), .15, .15, 'bread', 8) for i in range(4)]
def oven(t, w=1.6, mat='plast', stone='stone'): t.bb(0, 0, 0, w, 1.4, .80, stone); t.dome(0, .06, .80, w * .48, .62, .74, mat, 12, 3); t.box((0, -.58, 1.02), (.56, .12, .46), mat); t.b(0, -.645, .84, .38, .02, .32, 'charcoal'); t.flame(0, -.65, .85, .18, .24); t.b(0, -.72, .76, .70, .2, .05, stone); t.bar((w * .56, -.6, 0), (w * .54, -.5, 1.7), .018, 'palew'); t.b(w * .56, -.6, 0, .24, .02, .32, 'palew')
def rice_set(t, mat='bamboo'): pass
def quern(t, mat='stone', wood='oak', flour='rice', kind='rotary', w=.5):
    if kind == 'rotary': t.lathe((0, 0, 0), [(w * .6, 0), (w * .62, .10), (w * .56, .13), (w * .50, .10), (0, .10)], mat, 12); t.lathe((0, 0, .10), [(w * .46, 0), (w * .46, .13), (w * .10, .15), (w * .08, .10)], mat, 12); t.bar((w * .32, 0, .22), (w * .32, 0, .42), .018, wood); t.dome(0, -w * .54, .10, .10, .06, .03, flour, 6, 1)
    elif kind == 'metate': G = [[(x, -.28 + .56 * i / 4, .20 + .10 * (i / 4) - .05 * sin(PI * i / 4)) for x in (-.17, .17)] for i in range(5)]; t.grid(G, mat, lambda i, j: (j * .34, i * .14), True); t.box((0, 0, .20), (.34, .56, .05), mat, (.17, 0, 0)); [t.cyl((x, y, 0), (x * .9, y * .9, .2 + y * .17), .035, .045, mat, 5, False) for x, y in ((-.13, -.22), (.13, -.22), (0, .22))]; t.cyl((-.24, -.06, .235), (.24, -.06, .235), .038, .038, mat, 7); t.dome(0, -.22, .17, .12, .06, .05, flour, 6, 1)
    elif kind == 'slab': t.blob((0, 0, .06), (.32, .24, .09), mat, 9, .08); t.dome(0, 0, .13, .12, .1, .03, flour, 7, 1); t.blob((.06, -.04, .19), (.11, .05, .045), mat, 7)
def mortar(t, w=.42, h=.62, mat='darkw', pest='palew', n=1, shape='tall', fill='grain'):
    if shape == 'tall': t.lathe((0, 0, 0), [(.42 * w, 0), (.44 * w, .10 * h), (.26 * w, .24 * h), (.34 * w, .42 * h), (.50 * w, .70 * h), (.50 * w, h), (.42 * w, h), (.30 * w, .72 * h), (0, .66 * h)], mat, 10)
    elif shape == 'log': t.lathe((0, 0, 0), [(.48 * w, 0), (.50 * w, h), (.40 * w, h), (.26 * w, .66 * h), (0, .60 * h)], mat, 10)
    elif shape == 'trough': L = w * 3.4; t.b(0, 0, 0, L, w * .8, h, mat, skip='Z'); [t.b(0, i * w * .33, h - .01, L, w * .14, .02, mat) for i in (-1, 1)]; t.b(0, 0, h - .14, L - .3, w * .5, .03, fill); [t.b(i * L * .44, 0, h - .01, L * .12, w * .8, .02, mat) for i in (-1, 1)]; [t.b(i * L * .46, 0, h * .4, .14, w * .5, .2, mat) for i in (-1, 1)]
    elif shape == 'stone': t.lathe((0, 0, 0), [(.42 * w, 0), (.50 * w, .6 * h), (.50 * w, h), (.40 * w, h), (.22 * w, .5 * h), (0, .44 * h)], mat, 9)
    shape != 'trough' and t.dome(0, 0, h * .68, .30 * w, .30 * w, .06, fill, 7, 1)
    for i in range(n): a = 1.2 + 2.2 * i; x = (0 if shape != 'trough' else (i - (n - 1) / 2) * w * 1.1); t.tube([(x, 0, h * .7), (x + .05 * cos(a), .05 * sin(a), h * .7 + .5), (x + .12 * cos(a), .12 * sin(a), h * .7 + 1.0 if h > .3 else h + .22)] if h > .3 else [(0, 0, h * .6), (.05, .03, h + .12)], [.045, .024, .042] if h > .3 else [.03, .022], pest, 6)
def griddle(t, r=.38, mat='clayb', bread='dough', stone='stone'): t.stones(0, 0, 0, r * .7, 4, .15, stone, 1.1); t.logs(0, 0, .0, 3, .8, .03); t.flame(0, 0, .03, .14, .24); t.cyl((0, 0, .16), (0, 0, .19), r, r, mat, 12); bread and t.cyl((0, 0, .19), (0, 0, .205), r * .74, r * .72, bread, 11)
def waterjar(t, n=1, h=.8, mat='clay', stand='oak', shape='jar', dip='gourd', cover=None):
    for i in range(n):
        x = (i - (n - 1) / 2) * h * .86; stand and (t.lathe((x, 0, 0), [(h * .30, 0), (h * .22, .12)], stand, 8) if n == 1 else t.b(x, 0, 0, h * .6, h * .6, .10, stand)); z = .10 if stand else 0; t.pot(x, 0, z, h * .80, h, mat, shape, 11, fill='Water' if not cover and i == 0 else None, lid=cover if i or n == 1 else None)
        if dip and i == 0 and not cover: t.bar((x + .05, 0, z + h * .9), (x + h * .34, -.1, z + h * 1.14), .012, 'tan', 4); t.pot(x + .03, 0, z + h * .86, .13, .07, 'tan', 'bowl', 6)
def jars(t, n=3, h=.6, mats=('clay',), shapes=('jar', 'round', 'cook'), seed=2, lids=None, seg=9):
    q = np.random.RandomState(seed); P = [(-.32, .12), (.26, .16), (.02, -.26), (-.56, -.18), (.56, -.2), (.86, .1)]
    for i in range(n): s = h * (1 - .18 * (i % 3)); x, y = P[i][0] * h * 1.5, P[i][1] * h * 1.5; t.pot(x, y, 0, s * (.78 if shapes[i % len(shapes)] != 'cook' else 1.0), s * (1 if shapes[i % len(shapes)] != 'cook' else .72), mats[i % len(mats)], shapes[i % len(shapes)], seg, lid=lids if lids and i % 2 == 0 else None)
def baskets(t, n=3, w=.5, mat='weave', fills=(None,), seg=9, lid=None, shape=0):
    P = [(-.30, .10), (.30, .14), (.02, -.36), (.62, -.24), (-.62, -.3)]
    for i in range(n): s = w * (1 - .12 * (i % 2)); t.basket(P[i][0] * w * 1.9, P[i][1] * w * 1.9, 0, s, s * (.56 if not shape else shape), mat, fills[i % len(fills)], seg, .12 if not shape else -.05, lid=lid if i % 2 == 0 else None)
def sacks(t, n=3, w=.5, h=.62, mats=('canvas',), fills=(None,), rows=1):
    P = [(-.55, .1), (.02, .18), (.58, .08), (-.26, -.42), (.36, -.40)]
    for i in range(n): t.sack(P[i][0] * w * 1.04, P[i][1] * w * 1.04, 0, w, h * (1 - .07 * (i % 3)), mats[i % len(mats)], fills[i % len(fills)], i * .7)

# ---- light
def lamp(t, kind='oil', mat='clay', h=.9, shade='paper', chain=None):
    if kind == 'oil': t.lathe((0, 0, 0), [(.12, 0), (.03, .04), (.022, h * .5), (.05, h * .52), (.022, h * .56), (.022, h - .06), (.09, h - .03), (.10, h), (0, h - .02)], mat, 9); t.flame(.06, 0, h - .01, .08)
    elif kind == 'tiers': t.lathe((0, 0, 0), [(.20, 0), (.16, .04), (.04, .07), (.03, h * .30), (.06, h * .32), (.03, h * .36), (.03, h * .62), (.06, h * .64), (.03, h * .68), (.03, h * .92)], mat, 10); [t.lathe((0, 0, h * z), [(.03, -.03), (r, 0), (r, .025), (0, .01)], mat, 12) for z, r in ((.40, .20), (.70, .15), (.94, .11))]; [t.flame(r * cos(a), r * sin(a), h * z + .02, .06) for z, r in ((.40, .18), (.70, .13), (.94, .09)) for a in (0, 1.6, 3.1, 4.7)]
    elif kind == 'paper': t.b(0, 0, 0, .30, .30, .03, mat); [t.b(i * .12, j * .12, 0, .02, .02, h, mat) for i in (-1, 1) for j in (-1, 1)]; t.b(0, 0, h * .36, .24, .24, h * .60, 'Glow', skip='zZ'); [t.b(0, 0, z, .26, .26, .02, mat) for z in (h * .34, h * .96)]
    elif kind == 'stand': [t.bar((.18 * cos(a), .18 * sin(a), 0), (0, 0, .12), .012, mat, 4) for a in (.5, 2.6, 4.7)]; t.cyl((0, 0, .08), (0, 0, h), .014, .012, mat, 5); [(t.bar((0, 0, h * .9), (.2 * cos(a), .2 * sin(a), h * .97), .009, mat, 4), t.cyl((.2 * cos(a), .2 * sin(a), h * .97), (.2 * cos(a), .2 * sin(a), h * .97 + .12), .014, .013, 'candle', 5), t.flame(.2 * cos(a), .2 * sin(a), h * .97 + .12, .06)) for a in (0, 2.1, 4.2)]; t.cyl((0, 0, h), (0, 0, h + .13), .015, .013, 'candle', 5); t.flame(0, 0, h + .13, .06)
    elif kind == 'torch': t.lathe((0, 0, 0), [(.16, 0), (.12, .10), (0, .12)], 'stone', 7); t.cyl((0, 0, .05), (0, 0, h), .022, .026, mat, 6); t.lathe((0, 0, h - .06), [(.03, 0), (.06, .06), (.055, .20), (0, .22)], shade if shade != 'paper' else 'straw', 7); t.flame(0, 0, h + .10, .26, .16)
    elif kind == 'hang': t.bar((0, 0, h), (0, 0, h + .5), .006, mat, 3); t.lathe((0, 0, h - .26), [(0, 0), (.05, .03), (.12, .12), (.10, .24), (.12, .26)], mat, 9); t.cyl((0, 0, h - .04), (0, 0, h - .02), .09, .09, 'Glow', 8); [t.bar((.11 * cos(a), .11 * sin(a), h), (0, 0, h + .24), .004, mat, 3) for a in (0, 2.1, 4.2)]
    elif kind == 'stone': t.blob((0, 0, .06), (.16, .11, .07), 'stoned' if mat == 'clay' else mat, 8, .06); t.cyl((0, 0, .11), (0, 0, .125), .07, .07, 'dark', 7); t.flame(.04, 0, .11, .10)
    elif kind == 'shell': t.lathe((0, 0, 0), [(.05, 0), (.14, .06), (.12, .055), (0, .02)], mat, 8, scale=(1.3, .8)); t.flame(.10, 0, .04, .09)
def chandelier(t, r=.6, mat='iron', n=8, kind='ring'):
    if kind == 'ring': t.torus((0, 0, 0), r, .02, mat, 16, 4, up='z'); [t.bar((r * cos(a), r * sin(a), 0), (0, 0, .8), .008, mat, 3) for a in (0, TAU / 3, 2 * TAU / 3)]; [(t.cyl((r * cos(TAU * i / n), r * sin(TAU * i / n), .02), (r * cos(TAU * i / n), r * sin(TAU * i / n), .14), .016, .015, 'candle', 5), t.flame(r * cos(TAU * i / n), r * sin(TAU * i / n), .14, .07)) for i in range(n)]
    elif kind == 'glass': t.torus((0, 0, 0), r, .018, mat, 16, 4, up='z'); [t.bar((r * cos(a), r * sin(a), 0), (0, 0, .9), .006, mat, 3) for a in (0, TAU / 3, 2 * TAU / 3)]; [t.lathe((r * cos(TAU * i / n), r * sin(TAU * i / n), -.12), [(0, 0), (.04, .04), (.055, .15)], 'Glow', 7) for i in range(n)]
    elif kind == 'big': t.bar((0, 0, .2), (0, 0, .9), .008, mat, 3); t.lathe((0, 0, -.30), [(0, 0), (.07, .04), (.20, .20), (.12, .36), (.10, .42), (.18, .52)], mat, 11, scale=(r / .6, r / .6)); t.cyl((0, 0, .0), (0, 0, .02), .12, .12, 'Glow', 8)
def lantern(t, kind='paper', mat='red', h=2.2):
    """Hung from a bracket on the wall."""
    t.bar((0, .02, h + .16), (0, -.32, h + .16), .014, 'iron', 4)
    if kind == 'paper': t.lathe((0, -.30, h - .30), [(.07, 0), (.17, .10), (.18, .20), (.07, .32)], 'Glow' if mat == 'glow' else mat, 10); [t.cyl((0, -.30, h + z), (0, -.30, h + z + .03), .075, .075, 'dark', 8) for z in (-.32, .01)]; t.bar((0, -.30, h + .03), (0, -.30, h + .16), .005, 'dark', 3)
    elif kind == 'iron': t.b(0, -.30, h - .22, .15, .15, .22, 'Glow', skip='zZ'); [t.b(i * .075, -.30 + j * .075, h - .23, .016, .016, .25, 'iron') for i in (-1, 1) for j in (-1, 1)]; t.b(0, -.30, h - .24, .18, .18, .02, 'iron'); t.lathe((0, -.30, h), [(.13, 0), (.02, .10), (.02, .16)], 'iron', 4)
    elif kind == 'brass': t.lathe((0, -.30, h - .28), [(0, 0), (.05, .03), (.11, .10)], mat, 8); t.lathe((0, -.30, h - .18), [(.11, 0), (.11, .14)], 'Glow', 8); t.lathe((0, -.30, h - .04), [(.12, 0), (.06, .10), (.01, .20)], mat, 8)
    elif kind == 'basket': t.bar((0, -.30, h + .16), (0, -.30, h + .02), .006, 'iron', 3); t.lathe((0, -.30, h - .22), [(.05, 0), (.13, .20)], 'iron', 7); t.flame(0, -.30, h - .12, .34, .24)

# ---- on the walls
def hanging(t, w=1.4, h=1.2, z=1.2, mat='redcl', rod='oak', once=False, fringe=None):
    t.bar((-w / 2 - .06, -.03, z + h), (w / 2 + .06, -.03, z + h), .018, rod)
    if once: t.sheet((-w / 2, -.03, z), (w / 2, -.03, z), (w / 2, -.03, z + h), (-w / 2, -.03, z + h), mat)
    else: t.hangcloth(0, -.05, z, z + h, w, mat, 4, .02)
    if fringe: [t.poly([(-w / 2 + w * i / 9, -.03, z), (-w / 2 + w * (i + 1) / 9, -.03, z), (-w / 2 + w * (i + .5) / 9, -.03, z - .10)], fringe, None, None, True) for i in range(9)]
def picture(t, w=.5, h=.6, z=1.5, mat='icon', frame='darkw', shelf_=False): t.b(0, -.02, z - .03, w + .06, .035, h + .06, frame); t.sheet((-w / 2, -.041, z), (w / 2, -.041, z), (w / 2, -.041, z + h), (-w / 2, -.041, z + h), mat, False); shelf_ and (t.b(0, -.10, z - .06, w + .14, .18, .03, frame), t.pot(w * .3, -.13, z - .03, .07, .08, 'red', 'cup', 6), t.flame(w * .3, -.13, z + .02, .05))
def pegs(t, w=1.2, z=1.75, things=(('bunch', 'leafg'),), mat='oak'):
    """A board or pole with things hung from it."""
    t.b(0, -.015, z, w, .03, .09, mat); n = len(things)
    for i, q in enumerate(things):
        k, c = q[0], q[1]; x = -w / 2 + w * (i + .5) / n; y = -.07; t.bar((x, -.03, z + .03), (x, -.09, z + .05), .008, mat, 4)
        if k == 'bunch': t.lathe((x, y, z - .34), [(.075, 0), (.06, .16), (.012, .32), (.012, .36)], c, 6)
        elif k == 'ham': t.lathe((x, y, z - .42), [(0, 0), (.085, .10), (.07, .24), (.02, .38), (.015, .44)], c, 7)
        elif k == 'fish': t.blob((x, y, z - .20), (.045, .025, .19), c, 6); t.poly([(x - .05, y, z - .42), (x + .05, y, z - .42), (x, y, z - .34)], c, None, None, True)
        elif k == 'hat': t.lathe((x, y - .03, z - .12), [(.20, 0), (.10, .05), (.08, .15), (0, .17)], c, 9) if len(q) < 3 else t.lathe((x, y - .03, z - .14), [(.24, 0), (0, .16)], c, 10)
        elif k == 'string': [t.blob((x + .02 * (-1) ** j, y, z - .06 - .055 * j), .036, c, 5) for j in range(7)]
        elif k == 'pan': t.cyl((x, -.04, z - .26), (x, -.06, z - .26), .11, .13, c, 9); t.bar((x, -.05, z - .14), (x, -.05, z + .03), .01, c, 4)
        elif k == 'bag': t.lathe((x, y, z - .34), [(0, 0), (.10, .08), (.085, .20), (.03, .28)], c, 7); t.bar((x, y, z - .08), (x, y, z + .04), .008, 'rope', 3)
        elif k == 'coil': t.torus((x, -.05, z - .13), .12, .026, c, 9, 4, up='y')
        elif k == 'gourd': t.pot(x, y, z - .30, .17, .28, c, 'gourd', 7)
        elif k == 'cloth': t.hangcloth(x, -.05, z - .62, z + .02, w / n * .8, c, 2, .02)
        elif k == 'bow': t.torus((x + .42, -.04, z - .34), .56, .011, c, 7, 4, (PI * .72, PI * 1.28), 'y')
        elif k == 'spear': t.bar((x, -.05, .04), (x, -.03, z + .5), .014, 'palew', 5); t.lathe((x, -.03, z + .5), [(.018, 0), (.04, .05), (0, .26)], c, 4, scale=(1, .4))
        elif k == 'mask': mask(t, x, -.02, z - .42, .24, .36, c, q[2] if len(q) > 2 else 'white')
        elif k == 'shield': t.cyl((x, -.03, z - .26), (x, -.07, z - .26), .25, .22, c, 11); t.blob((x, -.08, z - .26), (.06, .03, .06), q[2] if len(q) > 2 else 'iron', 6)
        elif k == 'sword': t.box((x, -.04, z - .36), (.05, .012, .66), c, (0, .06, 0)); t.b(x, -.04, z - .04, .16, .03, .03, '!brass'); t.b(x, -.04, z - .01, .03, .03, .13, 'leather')
        elif k == 'paddle': t.bar((x, -.04, z + .3), (x, -.04, z - .5), .014, c, 5); t.lathe((x, -.04, z - 1.05), [(0, 0), (.09, .16), (.08, .42), (.014, .58)], c, 4, scale=(1, .25))
        elif k == 'horn': t.tube([(x - .12, y, z - .08), (x - .02, y, z - .22), (x + .14, y, z - .14)], [.045, .03, .012], c, 6)
        elif k == 'corn': [t.blob((x + .035 * (-1) ** j, y, z - .05 - .07 * j), (.028, .028, .075), (c, 'maize', 'cream')[j % 3], 5) for j in range(6)]
        elif k == 'necklace': t.torus((x, -.04, z - .13), .11, .016, c, 10, 4, up='y')
        elif k == 'tool': t.bar((x, -.05, z - .5), (x, -.05, z + .02), .014, 'palew', 4); t.b(x, -.06, z - .5, .16, .025, .07, c)
def mask(t, x, y, z, w, h, mat, eye='white', mouth='red'): t.blob((x, y, z + h / 2), (w / 2, .09, h / 2), mat, 8); [t.blob((x + i * w * .19, y - .075, z + h * .60), (w * .11, .02, h * .05), eye, 5) for i in (-1, 1)]; t.b(x, y - .09, z + h * .38, w * .12, .05, h * .20, mat); t.b(x, y - .075, z + h * .20, w * .34, .03, h * .07, mouth)
def screen(t, w=1.8, h=1.6, n=4, mat='ink', frame='laccb', once=True, back='paper'):
    a = .42; dx = w / n * cos(a)
    for i in range(n):
        x0, x1 = -dx * n / 2 + dx * i, -dx * n / 2 + dx * (i + 1); y0, y1 = (0, w / n * sin(a)) if i % 2 else (w / n * sin(a), 0); u0, u1 = i / n, (i + 1) / n
        t.poly([(x0, y0, .06), (x1, y1, .06), (x1, y1, h), (x0, y0, h)], mat, [(u0, 0), (u1, 0), (u1, 1), (u0, 1)] if once else None); t.poly([(x1, y1 + .02, .06), (x0, y0 + .02, .06), (x0, y0 + .02, h), (x1, y1 + .02, h)], back); [t.bar((x0, y0 + .01, z), (x1, y1 + .01, z), .016, frame, 4) for z in (.06, h)]; t.bar((x0, y0 + .01, 0), (x0, y0 + .01, h), .016, frame, 4)
    t.bar((x1, y1 + .01, 0), (x1, y1 + .01, h), .016, frame, 4)
def rackarms(t, things=(('spear', 'iron'),) * 4, w=1.4, mat='oak', shields=()):
    t.b(0, -.04, .30, w, .08, .06, mat); t.b(0, -.04, 1.35, w, .08, .06, mat); [t.b(i * w / 2, -.04, 0, .07, .10, 1.45, mat) for i in (-1, 1)]; n = len(things)
    for i, (k, c) in enumerate(things):
        x = -w / 2 + w * (i + .5) / n; y = -.11
        if k == 'spear': t.bar((x, y, .02), (x, y + .02, 2.05), .016, 'palew', 5); t.lathe((x, y + .02, 2.05), [(.02, 0), (.045, .07), (0, .30)], c, 4, scale=(1, .4))
        elif k == 'halberd': t.bar((x, y, .02), (x, y + .02, 2.1), .018, 'palew', 5); t.poly([(x, y, 1.78), (x + .2, y, 1.74), (x + .2, y, 2.02), (x, y, 1.96)], c, None, None, True); t.lathe((x, y + .02, 2.08), [(.02, 0), (0, .28)], c, 4)
        elif k == 'bow': t.torus((x + .70, y, 1.0), .86, .013, c, 9, 4, (PI * .72, PI * 1.28), 'y'); t.bar((x + .15, y, .34), (x + .15, y, 1.66), .003, 'white', 3)
        elif k == 'crossbow': t.b(x, y, .5, .05, .05, .75, c); t.torus((x, y - .02, .85), .36, .014, 'iron', 6, 4, (.5, PI - .5), 'y')
        elif k == 'club': t.lathe((x, y, .1), [(.016, 0), (.02, .7), (.055, .95), (.05, 1.12), (0, 1.2)], c, 6)
        elif k == 'glaive': t.bar((x, y, .02), (x, y + .02, 1.7), .016, 'darkw', 5); t.poly([(x - .02, y, 1.7), (x + .05, y, 1.75), (x + .08, y, 2.1), (x + .02, y, 2.22), (x - .02, y, 2.0)], c, None, None, True)
        elif k == 'gun': t.b(x, y, .06, .05, .07, .5, 'oak'); t.cyl((x, y, .5), (x, y + .02, 1.35), .022, .02, c, 6)
        elif k == 'blowpipe': t.bar((x, y, .02), (x, y + .02, 2.1), .016, c, 5)
        elif k == 'trident': t.bar((x, y, .02), (x, y + .02, 1.8), .016, 'palew', 5); [t.bar((x + j * .05, y, 1.8), (x + j * .06, y, 2.08), .008, c, 4, .002) for j in (-1, 0, 1)]; t.bar((x - .05, y, 1.8), (x + .05, y, 1.8), .009, c, 4)
    for i, (c, e, r) in enumerate(shields): x = -w / 2 + w * (i + .5) / len(shields); (t.cyl((x, -.18, .86), (x, -.23, .86), r, r * .9, c, 12), t.blob((x, -.235, .86), (r * .24, .04, r * .24), e, 6)) if r < 1 else t.b(x, -.2, .4, .42, .04, .95, c)
def pelt(t, mat='hide', w=1.5, d=1.05, z=.015, head=None, rag=.05):
    """A skin spread out: its back, the four legs, the neck."""
    P = [(-.50, .30), (-.46, .50), (-.34, .46), (-.28, .34), (0, .38), (.26, .34), (.36, .47), (.48, .46), (.44, .26), (.40, .10), (.52, .07), (.52, -.07), (.40, -.10), (.44, -.26), (.48, -.46), (.36, -.47), (.26, -.34), (0, -.38), (-.28, -.34), (-.34, -.46), (-.46, -.50), (-.50, -.30), (-.42, -.16), (-.56, -.03), (-.56, .03), (-.42, .16)]
    Q = [((x + rag * .4 * sin(i * 5.1)) * w, (y + rag * .4 * cos(i * 3.7)) * d, z) for i, (x, y) in enumerate(P)]; c = (0, 0, z + .012)
    t.skin([[c, b, a] for a, b in zip(Q, Q[1:] + Q[:1])], mat, lambda p: (p[0], p[1]), False)
    for a, b in zip(Q, Q[1:] + Q[:1]): t.poly([(b[0], b[1], 0), b, a, (a[0], a[1], 0)], mat)
    if head: t.blob((.54 * w, 0, .06), (.13, .10, .07), head, 7); [t.blob((.50 * w, s * .08, .12), (.03, .03, .03), head, 5) for s in (-1, 1)]
