"""Stage 2.32: houses of reed, bark, hide, earth and driftwood, and the platforms, mounds and pyramids that stand among them."""
import math
from mesh import TAU
from materials import MATS
import build as B, extras as X
from build import wall, ring, pane, bars, slope, gable, hip, dome, posts, rail, thick
from west import box4, doors
from asia import platform_steps


def fin(b, h, zz, inner, z=0.0, **k): b.zr = zz; b.meta.update(dict(height=round(h, 2), inner=[round(v, 2) for v in inner], levels=[round(z + .04, 2)], ridge=round(zz, 2)), **k); z > .3 and b.meta.update(raised=z)


def shell_door(b, m, x, y, z, w, h, mt='ReedMat', dark=True): 
    if dark: m.box((x, y + .06, z + h / 2), (w, .1, h), 'Dark', None, 'Yz')
    b.door.quad((x - w / 2, y - .045, z + h * .06), (x + w * .1, y - .1, z + h * .04), (x + w * .16, y - .045, z + h), (x - w / 2, y - .045, z + h), mt, None, True)


# ============================================================================ round
def round_(b):
    """A round house: a ring of wall and a cone, a dome or a beehive of thatch."""
    g = b.k.get; r = min(b.w, b.d) / 2; ev = g('eave', .5) if g('shape') != 'dome' else .05; W = g('wall', 'Mud'); rm = g('roofm', 'Thatch'); h = g('h', 1.8); rs = g('rise', 2.5); sh = g('shape', 'cone'); bs = g('base', 0) or 0; st = g('stilts', 0) or 0; m = b.lv(0); R = b.roof; sg = 14 if r > 3 else 11; R0 = r - ev * .7; z = bs or st; T = .12 if W in B.THIN else .28; dw, dh = (1.0, min(1.75, h - .1)) if h > 1.2 else (.75, 1.15); da = math.asin(min(.9, dw / 2 / R0))
    if bs: m.lathe((0, 0, 0), [(r, -.3), (r * .98, bs), (0, bs)], 'Fieldstone' if g('ringbase') or bs > .5 else 'Earth' if W in ('Mud', 'Daub') else 'Fieldstone', sg + 4, sharp=2); q = .4 if bs > .4 and not (W == 'none' or g('vase')) else 0; platform_steps(m, 1.4, -r * .97 - q, bs, 'Fieldstone'); q and m.box((0, -r * .97 - q / 2, bs / 2), (1.4, q + .1, bs), 'Fieldstone', None, 'zY')      # (a landing before the door)
    if st: n = 6; [m.cyl((R0 * .8 * math.cos(TAU * i / n), R0 * .8 * math.sin(TAU * i / n), 0), (R0 * .8 * math.cos(TAU * i / n), R0 * .8 * math.sin(TAU * i / n), st), .07, .07, 'Wood', 5) for i in range(n)]; m.cyl((0, 0, st - .08), (0, 0, st), R0 * 1.05, R0 * 1.05, 'Boards', sg)
    arc = (-math.pi / 2 + da, -math.pi / 2 - da + TAU)
    if g('vase'): m.lathe((0, 0, z), [(R0 * .55, 0), (R0 * .95, h * .45), (R0, h * .7), (R0 * .8, h)], W, sg); m.cyl((0, -R0 * .9, h * .75), (0, -R0 * .9 - .1, h * .75), .24, .24, 'Dark', 8)
    elif W != 'none' and h > .7:
        if st: m.lathe((0, 0, z), [(R0, 0), (R0, h)], W, sg)
        else:
            m.lathe((0, 0, z), [(R0, 0), (R0, h)], W, sg, arc=arc); m.lathe((0, 0, z), [(R0 - T, h), (R0 - T, 0)], B.inside(W), sg, arc=arc); x = R0 * math.sin(da); y = -R0 * math.cos(da); y2 = -(R0 - T) * math.cos(da); [m.quad(*((s * x, y, z), (s * x, y2, z), (s * x, y2, z + h), (s * x, y, z + h))[::(-1 if s > 0 else 1)], W) for s in (-1, 1)]; m.box((0, y + T / 2, z + (dh + h) / 2), (2 * x, T + .06, h - dh), W) if h - dh > .05 else None; [m.box((s * (x + .05), y, z + dh / 2), (.1, .12, dh), 'Wood', None, 'z') for s in (-1, 1)]; shell_door(b, m, 0, y - .02, z, dw, dh, 'ReedMat', False)
        if g('paint'): m.lathe((0, 0, z), [(R0 + .015, .25), (R0 + .015, .85)], g('paint'), sg, arc=arc); [m.poly([((R0 + .03) * math.cos(a - .12), (R0 + .03) * math.sin(a - .12), z + 1.0), ((R0 + .03) * math.cos(a + .12), (R0 + .03) * math.sin(a + .12), z + 1.0), ((R0 + .03) * math.cos(a), (R0 + .03) * math.sin(a), z + 1.55)], 'White' if g('paint') != 'White' else 'RedClay') for a in [arc[0] + (arc[1] - arc[0]) * (i + .5) / 9 for i in range(9)]]
    elif W == 'none': n = 9 if r < 5 else 14; lo_ = h - ev * rs / R0 * .8; h1 = min(h, lo_ + ev * (h + rs * .46 - lo_) / (R0 + ev - R0 * .52) - .17) if sh == 'cone' else h; [m.cyl((R0 * math.cos(a), R0 * math.sin(a), z), (R0 * math.cos(a), R0 * math.sin(a), z + h1), .11, .10, 'Wood', 6, False) for a in [TAU * (i + .5) / n - math.pi / 2 for i in range(n)]]; m.torus((0, 0, z + h1 - .05), R0 - .05, .08, 'Wood', sg, 4, up='z')
    if g('blinds'): n = 14; [m.quad((R0 * math.cos(a), R0 * math.sin(a), z + h * .45), (R0 * math.cos(c), R0 * math.sin(c), z + h * .45), (R0 * math.cos(c), R0 * math.sin(c), z + h), (R0 * math.cos(a), R0 * math.sin(a), z + h), 'PalmWall', None, True) for i in range(n) if i % 3 == 1 for a, c in [(TAU * i / n + .8, TAU * (i + 1) / n + .8)]]
    if g('ver'): n = 12; [m.cyl(((R0 + ev * .75) * math.cos(a), (R0 + ev * .75) * math.sin(a), 0), ((R0 + ev * .75) * math.cos(a), (R0 + ev * .75) * math.sin(a), z + h - ev * .75 * rs / R0 * .8 - .16), .07, .06, 'Wood', 5, False) for a in [TAU * (i + .5) / n for i in range(n)]]
    th = .22; ro = R0 + ev; f = ev / max(.1, R0)
    if sh == 'cone': P = [(ro, h - ev * rs / R0 * .8), (R0 * .52, h + rs * .46), (R0 * .12, h + rs * .9), (0, h + rs)]
    elif sh == 'bee': P = [(ro, h - ev * .5), (R0 * .96, h + rs * .16), (R0 * .82, h + rs * .42), (R0 * .58, h + rs * .70), (R0 * .30, h + rs * .90), (0, h + rs)]
    else: H = rs + h; P = [(R0 * 1.0, 0 if h < .7 else h - .05)] + [(R0 * math.cos(math.pi / 2 * i / 6) ** .8, (0 if h < .7 else h) + (rs if h >= .7 else H) * math.sin(math.pi / 2 * i / 6)) for i in range(1, 6)] + [(0, (h if h >= .7 else 0) + (rs if h >= .7 else H))]
    if sh == 'dome' and h < .7:                                                       # (one skin from the ground up: its door cut in it)
        z0 = z; hd = dh; q = 1 - (hd / (rs + h)) ** 2; R.lathe((0, 0, z0), P, rm, sg + 2, sharp=.3); R.lathe((0, 0, z0), [(a * .97, c - .02) for a, c in P[::-1]], rm, sg + 2, sharp=.3); y = -R0 * .985; m.box((0, y + .22, z + hd / 2), (dw + .16, .5, hd + .1), 'Wood', None, 'z'); m.box((0, y - .04, z + hd / 2), (dw, .04, hd), 'Dark', None, 'Yz'); b.door.quad((-dw / 2, y - .065, z + .1), (dw * .1, y - .14, z + .06), (dw * .14, y - .065, z + hd), (-dw / 2, y - .065, z + hd), 'ReedMat' if rm != 'Hide' else 'Hide', None, True); n = 8
        for i in range(n): a = TAU * i / n + .2; R.tube([(P[k][0] * 1.012 * math.cos(a), P[k][0] * 1.012 * math.sin(a), z0 + P[k][1] + .01) for k in range(0, 7, 2)], .035, 'Rope' if rm in ('ReedMat', 'Hide', 'Reeds') else 'Wood', 4)
        for k in (2, 4): R.torus((0, 0, z0 + P[k][1]), P[k][0] * 1.005, .035, 'Rope' if rm in ('ReedMat', 'Hide', 'Reeds') else 'Wood', sg, 4, up='z')
    else:
        R.lathe((0, 0, z), P, rm, sg + 2, sharp=.75); R.lathe((0, 0, z - th), [(max(0, a - .06), c) for a, c in P[::-1]], rm, sg + 2, sharp=.75); a = P[0]; R.lathe((0, 0, z), [(a[0] - .06, a[1] - th), (a[0], a[1])], rm, sg + 2)
        if sh != 'dome': R.lathe((0, 0, z + h + rs - .28), [(.24, 0), (.2, .2), (.1, .42), (0, .5)], rm, 7)
    zz = z + h + rs; m.cyl((0, 0, z), (0, 0, z + .04), R0 - .02, R0 - .02, 'Earth' if bs < .5 or W in ('Mud', 'Daub') else 'Pebbles', sg)
    if r > 5: n = 6; [m.cyl((R0 * .5 * math.cos(a), R0 * .5 * math.sin(a), z), (R0 * .5 * math.cos(a), R0 * .5 * math.sin(a), z + h + rs * .42), .16, .14, 'Wood', 6, False) for a in [TAU * i / n for i in range(n)]]
    fin(b, z + h, zz, (-R0 * .68, -R0 * .68, R0 * .68, R0 * .68), z, round=round(R0, 2)); doors(b, 0, dw, dh, -R0); b.k = dict(b.k, kind='round'); X.add(b, -R0 * .7, -R0 * .7, R0 * .7, R0 * .7, z, z + h)


def oval(b):
    """A long house with rounded ends."""
    g = b.k.get; w, d = b.w, b.d; W = g('wall', 'Reeds'); rm = g('roofm', 'PalmThatch'); h = g('h', 1.8); rs = g('rise', 3); bs = g('base', .2); ev = .55; m = b.lv(0); R = b.roof; r = d / 2 - ev * .7; L = w - d; z = bs; n = 6; T = .1 if W in B.THIN else .24; op = g('open', 0); dw, dh = 1.05, min(1.75, h - .06)
    def outl(q, k=1.0): return [(L / 2 + q * math.cos(-math.pi / 2 + math.pi * i / n), q * math.sin(-math.pi / 2 + math.pi * i / n)) for i in range(n + 1)] + [(-L / 2 - q * math.cos(-math.pi / 2 + math.pi * i / n), -q * math.sin(-math.pi / 2 + math.pi * i / n)) for i in range(n + 1)]
    if bs > .06: O = outl(r + ev * .8); bm = 'Fieldstone' if bs > .3 or g('stonebase') else 'Earth'; m.poly([(x, y, bs) for x, y in O], 'CoralGravel' if bs > .3 else 'Earth'); [m.quad((a[0], a[1], -.3), (c[0], c[1], -.3), (c[0], c[1], bs), (a[0], a[1], bs), bm) for a, c in zip(O, O[1:] + O[:1])]; bs > .35 and platform_steps(m, 1.6, -(r + ev * .8), bs, bm)
    O = outl(r); pts = []
    if W == 'none' or op: [m.cyl((x, y, z), (x, y, z + h), .1, .09, 'Wood', 6, False) for i, (x, y) in enumerate(O) if i % 2 == 0]; k = max(1, int(L / 1.8)) | 1; [m.cyl((-L / 2 + L * i / k, s * r, z), (-L / 2 + L * i / k, s * r, z + h), .1, .09, 'Wood', 6, False) for i in range(k) for s in (-1, 1)]
    if W != 'none':
        for i, (a, c) in enumerate(zip(O, O[1:] + O[:1])):
            front = i == 2 * n + 1; back = i == n; LL = math.dist(a, c)
            if front: a, c = (-L / 2, -r), (L / 2, -r)
            if LL < .01: continue
            if op and not (front or back): pass
            elif op and front: continue
            with m.at(a[0], a[1], 0, math.atan2(c[1] - a[1], c[0] - a[0])): wall(m, LL, z, z + h, T, W, B.inside(W), [(LL / 2, z, dw, dh, '')] if front or back and g('door2') else [])
        if not op: m.box((0, -r, z + dh + .05), (dw + .3, .14, .1), 'Wood'); shell_door(b, m, 0, -r - .02, z, dw, dh, 'ReedMat', False)
    if g('blinds') and L > 3.6: [m.quad((x0, -r, z + h * .5), (x0 + 1.1, -r, z + h * .5), (x0 + 1.1, -r, z + h), (x0, -r, z + h), 'PalmWall', None, True) for x0 in (-L / 2, L / 2 - 1.1)]; m.quad((L / 2, r, z), (-L / 2, r, z), (-L / 2, r, z + h), (L / 2, r, z + h), 'PalmWall', None, True)
    ro = r + ev; q = L / 2; lo = z + h - ev * rs / r * .75; S = [(ro, lo), (r * .55, z + h + rs * .5), (0, z + h + rs)]; sc = MATS[rm]['m']
    for (a, za), (c, zc) in zip(S, S[1:]):
        for y in (-1, 1): p = [(-q * y * -1, y * a, za), (q * y * -1, y * a, za), (q * y * -1, y * c, zc), (-q * y * -1, y * c, zc)]; R.poly(p, rm, None, None); R.poly([(v[0], v[1] * .97, v[2] - .2) for v in p[::-1]], rm)
        for s in (-1, 1): R.lathe((s * q, 0, 0), [(a, za), (c, zc)], rm, 10, arc=(-math.pi / 2, math.pi / 2) if s > 0 else (math.pi / 2, 3 * math.pi / 2)); R.lathe((s * q, 0, -.2), [(c * .97, zc), (a * .97, za)], rm, 10, arc=(-math.pi / 2, math.pi / 2) if s > 0 else (math.pi / 2, 3 * math.pi / 2))
    for s in (-1, 1): R.lathe((s * q, 0, 0), [(ro * .97, lo - .2), (ro, lo)], rm, 10, arc=(-math.pi / 2, math.pi / 2) if s > 0 else (math.pi / 2, 3 * math.pi / 2)); R.quad(*[(-q * s, -s * ro * .97 * -1 * -1 if False else -s * ro * .97, lo - .2), (q * s, -s * ro * .97, lo - .2), (q * s, -s * ro, lo), (-q * s, -s * ro, lo)], rm)
    R.cyl((-q - .3, 0, z + h + rs), (q + .3, 0, z + h + rs), .16, .16, rm, 7); m.poly([(x * .99, y * .99, z + .04) for x, y in O], 'Earth' if bs < .35 else 'CoralGravel')
    [m.cyl((x, 0, z), (x, 0, z + h + rs - .2), .15, .13, 'Wood', 6, False) for x in ((-q * .8, q * .8) if L > 5 else (0,) if L < 1 else (-q, q))]; fin(b, z + h, z + h + rs, (-q - r * .5, -r + T, q + r * .5, r - T), z, open=int(W == 'none' or bool(op))); doors(b, 0, dw if W != 'none' and not op else L, dh, -r); X.add(b, -q, -r, q, r, z, z + h)


def barrel_(b):
    """A longhouse of bent poles: bark, mats or thatch in one vault from the ground up. Its door in the end, or in the long side."""
    g = b.k.get; w, d = b.w, b.d; end = g('end'); rm = g('mat', 'ElmBark'); H = g('h', 4); m = b.lv(0); R = b.roof; W, L = (w - .5, d - .5) if end else (d - .5, w - .5); n = 10; M = (m, R, b.door)
    if not end: [q.at(0, 0, 0, math.pi / 2) for q in M]                                # (it lies along the front)
    e = .55; P = [(-W / 2 * abs(math.cos(math.pi * i / n)) ** e * (1 if i < n / 2 else -1), H * math.sin(math.pi * i / n) ** .8) for i in range(n + 1)]; P[n // 2] = (0, H); sc = MATS[rm]['m']; ln = [0]
    for a, c in zip(P, P[1:]): ln.append(ln[-1] + math.dist(a, c))
    if not g('open') or True: R.grid([[(x, -L / 2, z) for x, z in P], [(x, L / 2, z) for x, z in P]], rm, lambda j, i: ((j * L / sc), ln[i] / sc) if rm in B.THATCH and i <= n / 2 else ((j * L / sc), (ln[-1] - ln[i]) / sc) if rm in B.THATCH else (ln[i] / sc, j * L / sc)); R.grid([[(x * .97, L / 2, z - .05) for x, z in P], [(x * .97, -L / 2, z - .05) for x, z in P]], rm, lambda j, i: (j * L / sc, ln[i] / sc))
    dw, dh = 1.2, min(1.9, H * .6)
    for s in (-1, 1):
        y = s * L / 2
        if g('open'): continue
        for x0, x1 in ((-W / 2, -dw / 2), (dw / 2, W / 2)):
            Q = [(x, z) for x, z in P if x0 + .01 < x < x1 - .01]; ez = lambda x: H * max(0, 1 - (abs(x) / (W / 2)) ** (2 / e)) ** .4; Q = [(x0, 0), (x1, 0), (x1, ez(x1))] + sorted(Q, reverse=True) + [(x0, ez(x0))]; m.poly([(x, y, z) for x, z in Q], rm, None, None, True)
        m.poly([(-dw / 2, y, dh), (dw / 2, y, dh), (dw / 2, y, H * .97), (0, y, H * .995), (-dw / 2, y, H * .97)], rm, None, None, True); [m.cyl((i * dw / 2, y, 0), (i * dw / 2, y, dh), .07, .07, 'Wood', 5) for i in (-1, 1)]; m.cyl((-dw / 2, y, dh), (dw / 2, y, dh), .07, .07, 'Wood', 5)
    k = max(3, int(L / 2.4))
    for i in range(k + 1): y = -L / 2 + L * i / k; R.tube([(x * 1.012, y, z + .02) for x, z in P[::1]], .055, 'Wood', 4) if rm not in B.THATCH or i in (0, k) else None
    for z_, x_ in ((P[2][1], P[2][0]), (P[3][1], P[3][0])) if rm not in B.THATCH else (): [R.cyl((s * x_ * 1.02, -L / 2, z_), (s * x_ * 1.02, L / 2, z_), .045, .045, 'Wood', 4) for s in (-1, 1)]
    if g('x') and 'smokeholes' in g('x'): [R.box((0, y, H + .02), (.7, 1.0, .1), 'Dark') or R.box((.55, y, H + .1), (.9, 1.1, .05), rm, (0, .35, 0)) for y in [-L / 2 + L * (i + .5) / max(1, int(L / 7)) for i in range(max(1, int(L / 7)))]]
    if rm in B.THATCH: R.cyl((0, -L / 2 - .1, H + .05), (0, L / 2 + .1, H + .05), .16, .16, rm, 6)
    m.box((0, 0, .02), (W - .3, L - .1, .04), 'Earth', None, 'z')
    if L > 9:
        nd_ = g('doors', 1); X_ = [-L / 2 + .8] + ([q for i in range(nd_) for q in (-L / 2 + L * (i + .5) / nd_ - 1.1, -L / 2 + L * (i + .5) / nd_ + 1.1)] if not end else []) + [L / 2 - .8]; swap = lambda q: q      # (the sleeping benches, not before the doors)
        for s in (-1, 1): [m.box((s * (W / 2 - .85), -(a + c) / 2, .25), (1.0, c - a, .5), 'Boards', None, 'z') for a, c in (zip(X_[::2], X_[1::2]) if s < 0 else [(X_[0], X_[-1])]) if c - a > .6]
        [m.cyl((0, y, 0), (0, y, .05), .5, .5, 'Ash', 8) for y in [-L / 2 + L * (i + .5) / max(1, int(L / 7)) for i in range(max(1, int(L / 7)))]]
    if end or g('open'): b.door.quad((-dw / 2, -L / 2 - .05, .1), (dw * .1, -L / 2 - .1, .1), (dw * .14, -L / 2 - .05, dh), (-dw / 2, -L / 2 - .05, dh), 'Hide', None, True) if not g('open') else None
    if not end: [q.__exit__() for q in M]
    nd = g('doors', 1)
    if not end and not g('open'):                                                     # (doors along the front)
        for i in range(nd): x = -L / 2 + L * (i + .5) / nd; y = -W / 2 + .02; m.box((x, y + .3, dh / 2 + .05), (dw + .3, .9, dh + .1), rm, None, 'zY'); m.box((x, y - .16, dh / 2), (dw, .06, dh), 'Dark', None, 'Yz'); b.door.quad((x - dw / 2, y - .22, .1), (x + dw * .1, y - .26, .1), (x + dw * .14, y - .22, dh), (x - dw / 2, y - .22, dh), 'ReedMat', None, True); m.box((x, y - .1, dh + .12), (dw + .5, .7, .08), rm, (.25, 0, 0))
        doors(b, -L / 2 + L * (nd // 2 + .5) / nd, dw, dh, -W / 2)
    else: doors(b, 0, dw, dh, -L / 2)
    if b.x('posts'): [(m.cyl((s * (L / 2 + .2), y, 0), (s * (L / 2 + .2), y, 1.5), .14, .12, 'Wood', 6), m.blob((s * (L / 2 + .2), y, 1.65), .17, 'Wood', 6)) for s in (-1, 1) for y in (-1.5, 0, 1.5)]
    I = (-W * .4, -L / 2 + .1, W * .4, L / 2 - .1); fin(b, H * .6, H, I if end else (I[1], I[0], I[3], I[2]))


def cone(b):
    g = b.k.get; r = min(b.w, b.d) / 2 - .3; H = g('h', 4); mt = g('mat', 'Birchbark'); m = b.lv(0); R = b.roof
    if g('logs'):
        n = 22 if r < 3 else 34
        for i in range(n): a = -math.pi / 2 + .32 + (TAU - .64) * i / (n - 1); q = b.r.uniform(.96, 1.06); m.cyl((r * q * math.cos(a), r * q * math.sin(a), 0), (.22 * math.cos(a), .22 * math.sin(a), H * b.r.uniform(.92, 1.06)), .13, .07, 'WoodGrey' if i % 3 else 'Wood', 5)
        [m.blob((r * .93 * math.cos(a), r * .93 * math.sin(a), .1), (.5, .5, .35), 'Turf', 6, .2, i) for i, a in enumerate([-math.pi / 2 + .6 + (TAU - 1.2) * i / 8 for i in range(9)])]
    else:
        n = 14; da = .30; P = [(r, 0), (r * .05, H * .95)]; R.lathe((0, 0, 0), P, mt, n, arc=(-math.pi / 2 + da, -math.pi / 2 - da + TAU), flat=True); R.lathe((0, 0, 0), [(r * .05, H * .94), (r * .97, 0)], mt, n, arc=(-math.pi / 2 + da, -math.pi / 2 - da + TAU), flat=True); h = 1.6; t = h / (H * .95); q = lambda s, z: (r * (1 - z / H) * math.sin(s * da), -r * (1 - z / H) * math.cos(da), z); R.poly([q(-1, h), q(1, h), (0.01, -r * .05, H * .95)], mt, None, None, True); [m.cyl((r * 1.03 * math.cos(a), r * 1.03 * math.sin(a), 0), (-.35 * math.cos(a), -.35 * math.sin(a), H * 1.10), .05, .03, 'Wood', 5) for a in [TAU * i / 9 + .1 for i in range(9)]]; b.door.poly([q(-1, .1), q(.1, .06), q(.15, h), q(-1, h)], 'Hide', None, None, True)
        for z in (H * .28, H * .55): R.torus((0, 0, z), r * (1 - z / H) * 1.02, .025, 'Rope', n, 4, up='z')
    m.cyl((0, 0, 0), (0, 0, .03), r * .95, r * .95, 'Earth', 12); m.cyl((0, 0, .03), (0, 0, .06), .4, .4, 'Ash', 8); fin(b, 1.6, H * 1.05, (-r * .6, -r * .6, r * .6, r * .6)); doors(b, 0, .9, 1.6, -r)


def leanto(b):
    g = b.k.get; w, d = b.w - .4, b.d - .4; h = g('h', 2.0); mt = g('mat', 'Reeds'); m = b.lv(0); R = b.roof
    if g('curved'): n = 7; r = w / 2; A = [math.pi * .1 + math.pi * .8 * i / n for i in range(n + 1)]; [R.quad((r * math.cos(a), r * math.sin(a) - d * .3, 0), (r * math.cos(c), r * math.sin(c) - d * .3, 0), (r * .82 * math.cos(c), r * .75 * math.sin(c) - d * .3, h), (r * .82 * math.cos(a), r * .75 * math.sin(a) - d * .3, h), mt, None, True) for a, c in zip(A, A[1:])]; [m.cyl((r * math.cos(a), r * math.sin(a) - d * .3, 0), (r * .80 * math.cos(a), r * .73 * math.sin(a) - d * .3, h * 1.12), .045, .035, 'Wood', 5) for a in A]
    else:
        for x in (-w / 2, 0, w / 2): m.cyl((x, -d * .3, 0), (x, -d * .3, h * .98), .07, .06, 'Wood', 5); m.cyl((x, -d * .3 - .35, h * 1.06), (x, d / 2, .05), .055, .05, 'Wood', 5)
        m.cyl((-w / 2 - .1, -d * .3, h), (w / 2 + .1, -d * .3, h), .06, .06, 'Wood', 5); slope(R, (w / 2 + .1, d / 2 + .05, .1), (-w / 2 - .1, d / 2 + .05, .1), (-w / 2 - .1, -d * .3 - .3, h * 1.06 + .05), (w / 2 + .1, -d * .3 - .3, h * 1.06 + .05), mt if mt != 'Leafy' else 'PalmThatch', .1 if mt not in B.THATCH else .18)
        for s in (-1, 1): R.poly([(s * w / 2, d / 2, 0), (s * w / 2, -d * .1, 0), (s * w / 2, -d * .1, h * .72)], mt, None, None, True)
    fin(b, h, h * 1.1, (-w / 2, -d / 2, w / 2, d * .2), open=1); doors(b, 0, w * .9, h * .9, -d * .3); b.k = dict(b.k); X.add(b, -w / 2, -d / 2 - .3, w / 2, d / 2, 0, h)


def tent(b):
    g = b.k.get; w, d = b.w - .4, b.d - .4; mt = g('mat', 'Hide'); st = g('style', ''); m = b.lv(0); R = b.roof
    if st == 'arch':                                                                 # (whale ribs or canes bent over, skins across)
        H = min(2.1, d * .5); n = 8; P = [(-math.cos(math.pi * i / n) * d / 2, H * math.sin(math.pi * i / n) ** .85) for i in range(n + 1)]; sc = 2.0; [M.at(0, 0, 0, math.pi / 2) for M in (m, R)]; R.grid([[(x, w / 2, z) for x, z in P], [(x, -w / 2, z) for x, z in P]], mt, lambda j, i: (i * .3, j * w / sc), both=True); R.poly([(x, w / 2, z) for x, z in P], mt, None, None, True); [m.tube([(x * 1.02, y, z + .02) for x, z in P], .06, 'Bone' if g('ribs') else 'Wood', 5) for y in (-w / 2, -w / 6, w / 6, w / 2)]; [M.__exit__() for M in (m, R)]; m.box((0, 0, .02), (w * .9, d * .8, .04), 'Earth', None, 'z'); [m.blob((-w / 2 + w * i / 5, s * d * .52, .1), (.2, .16, .14), 'Granite', 5, .2, i) for i in range(6) for s in (-1, 1)]; fin(b, H * .7, H, (-w / 2, -d * .4, w / 2, d * .4), open=1); [m.quad((-.5, a - .03, za + .02), (.5, a - .03, za + .02), (.5, c - .03, zc + .03), (-.5, c - .03, zc + .03), 'Dark', None, True) for (a, za), (c, zc) in zip(P[:3], P[1:4])]; [m.tube([(s * .54, a - .04, za + .03) for a, za in P[:4]], .05, 'Bone' if g('ribs') else 'Wood', 5) for s in (-1, 1)]; doors(b, 0, 1.0, H * .6, -d / 2); return
    hf, hb = (2.3, .9) if st == 'toldo' else (2.0, 1.6); k = 4; rows = ((-d / 2 + .1, hf), (0, hf * .86), (d / 2 - .1, hb))
    for i in range(k): [m.cyl((-w / 2 + .2 + (w - .4) * i / (k - 1), y, 0), (-w / 2 + .2 + (w - .4) * i / (k - 1), y, h + .12), .055, .05, 'Wood', 5) for y, h in rows]
    n = 6; sag = lambda i: .16 * abs(math.sin(math.pi * i / n * (k - 1)))
    G = [[(-w / 2 + w * i / n, y, h - sag(i)) for i in range(n + 1)] for y, h in rows] + [[(-w / 2 + w * i / n, d / 2 + .3, 0) for i in range(n + 1)]]; R.grid(G, mt, lambda j, i: (i * w / n / 2.4, j * .5), both=True)
    for s in (-1, 1): R.poly([(s * w / 2, rows[0][0], 0), (s * w / 2, d / 2 + .3, 0), (s * w / 2, rows[2][0], hb), (s * w / 2, 0, hf * .86), (s * w / 2, rows[0][0], hf)], mt, None, None, True)
    [R.box((-w / 2 + w * i / 3, 0, hf * .87), (.05, d * 1.0, .02), 'Red') for i in ()]; [R.quad(*[tuple(sum(k_ * G[1 + jj][i + ii][c_] for k_, ii, jj in (((1 - u) * (1 - v), 0, 0), (u * (1 - v), 1, 0), ((1 - u) * v, 0, 1), (u * v, 1, 1))) + (.03 if c_ == 2 else 0) for c_ in range(3)) for u, v in ((.2, .12), (.8, .12), (.8, .88), (.2, .88))], ('Red', 'Soil')[i % 2], None, True) for i in range(6)] if st == 'toldo' else None; m.box((0, 0, .02), (w * .95, d * .9, .04), 'Earth', None, 'z'); fin(b, hf, hf, (-w / 2, -d / 2, w / 2, d / 2 - .4), open=1); doors(b, 0, w * .9, hf * .9, -d / 2)


def aframe(b):
    """A house that is all roof."""
    g = b.k.get; w, d = b.w - .6, b.d - .4; h = g('h', 4); mt = g('mat', 'PalmThatch'); m = b.lv(0); R = b.roof; n = 6
    for s in (-1, 1): G = [[(x, -s * (d / 2) * (1 - t ** .82) , h * t) for x in ((-w / 2, w / 2) if s > 0 else (w / 2, -w / 2))] for t in [i / n for i in range(n + 1)]]; R.grid(G, mt, lambda j, i: (i * w / 2.2, j * .5), both=True)
    R.cyl((-w / 2 - .3, 0, h + .05), (w / 2 + .3, 0, h + .05), .2, .2, mt, 7)
    for s in (-1, 1): Q = [(s * w / 2 * .985, -(d / 2) * (1 - t ** .82), h * t) for t in [i / n for i in range(n + 1)]] + [(s * w / 2 * .985, (d / 2) * (1 - t ** .82), h * t) for t in [i / n for i in range(n - 1, -1, -1)]]; [m.quad((X_, -a, za), (X_, a, za), (X_, c, zc), (X_, -c, zc), 'Reeds', None, True) for X_ in (s * w / 2 * .985,) for (_, a, za), (_, c, zc) in [((0, -Q[i][1], Q[i][2]), (0, -Q[i + 1][1], Q[i + 1][2])) for i in range(n)]]      # (in strips: the slopes are hollow, and one flat face over them folds)
    k = max(1, int(w / 9)); dh = min(1.7, h * .42)
    for i in range(k): x = -w / 2 + w * (i + .5) / k; m.box((x, -d / 2 + .5, dh / 2), (1.3, 1.1, dh), 'Wood'); m.box((x, -d / 2 - .06, dh / 2), (1.0, .04, dh * .94), 'Dark', None, 'Yz'); m.box((x, -d / 2 + .2, dh + .08), (1.6, 1.2, .12), mt, (.2, 0, 0)); b.door.quad((x - .5, -d / 2 - .12, .1), (x + .05, -d / 2 - .16, .1), (x + .1, -d / 2 - .12, dh), (x - .5, -d / 2 - .12, dh), 'ReedMat', None, True)
    fin(b, h * .5, h, (-w / 2 + .2, -d * .34, w / 2 - .2, d * .34)); doors(b, -w / 2 + w * (k // 2 + .5) / k, 1.0, dh, -d / 2)


def ruka(b):
    """A Mapuche house: thatch almost to the ground, open at the ridge's ends for the smoke."""
    g = b.k.get; st = g('stilts', 0) or 0; w, d = b.w - .7, b.d - .7; h = g('h', 4.6) - st; m = b.lv(0); R = b.roof; r = d / 2; L = w - d * .8; z = st; low = .5; mt = 'GrassThatch'
    if st: [m.cyl((i * w * .36, j * d * .3, 0), (i * w * .36, j * d * .3, st), .09, .09, 'Wood', 6) for i in (-1, 1) for j in (-1, 1)]; m.box((0, 0, st), (w * .9, d * .8, .1), 'Boards'); B.flight(m, 0, -r - .3, st, 5, .22, 1.1)
    P = [(r, 0), (r * .92, h * .28), (r * .66, h * .62), (r * .16, h * .95)]; a = L / 2
    for (p, zp), (q, zq) in zip(P, P[1:]):
        for s in (-1, 1): k = [(-a * -s * -1 if False else a * s * -1 * -1 * -1, s * p, zp + z), (a * s * -1 * -1, s * p, zp + z), (a * s, s * q, zq + z), (-a * s, s * q, zq + z)]; k = [(a * s, s * p, zp + z), (-a * s, s * p, zp + z), (-a * s, s * q, zq + z), (a * s, s * q, zq + z)] if s > 0 else [(-a, -p, zp + z), (a, -p, zp + z), (a, -q, zq + z), (-a, -q, zq + z)]; R.poly(k, mt, None, None, True)
        for s in (-1, 1): R.lathe((s * a, 0, z), [(p, zp), (q, zq)], mt, 10, (1.0, 1.0), arc=(-math.pi / 2, math.pi / 2) if s > 0 else (math.pi / 2, 1.5 * math.pi)); R.lathe((s * a, 0, z), [(q * .98, zq), (p * .98, zp)], mt, 10, arc=(-math.pi / 2, math.pi / 2) if s > 0 else (math.pi / 2, 1.5 * math.pi))
    for s in (-1, 1): R.cyl((-a - .5, s * .22, z + h * .97), (a + .5, s * .22, z + h * .97), .13, .13, mt, 6); [m.cyl((s * a + i * .5 - .25 * s, 0, z + h * .8), (s * a + i * .5 - .25 * s, 0, z + h * 1.08), .05, .04, 'Wood', 5) for i in (0,)]
    R.box((0, 0, z + h * .99), (2 * a, .3, .06), 'Dark'); dh = min(1.75, h * .5); nd = g('doors', 1)
    for i in range(nd): x = 0 if nd == 1 else (-a * .7 + 1.4 * a * i / (nd - 1)); m.box((x, -r + .45, z + dh / 2), (1.4, 1.1, dh), 'Wood'); m.box((x, -r - .11, z + dh / 2), (1.05, .04, dh * .95), 'Dark', None, 'Yz'); R.box((x, -r + .2, z + dh + .1), (1.8, 1.3, .16), mt, (.3, 0, 0)); b.door.quad((x - .5, -r - .16, z + .1), (x + .05, -r - .2, z + .1), (x + .1, -r - .16, z + dh), (x - .5, -r - .16, z + dh), 'Hide', None, True)
    st or m.poly([(x, y, .03) for x, y in ((-a, -r * .95), (a, -r * .95), (a + r * .8, 0), (a, r * .95), (-a, r * .95), (-a - r * .8, 0))], 'Earth'); fin(b, z + h * .4, z + h, (-a, -r * .7, a, r * .7), z); doors(b, 0, 1.05, dh, -r)


# ============================================================================ the north-west coast
def totem_pole(m, x, y, h, r=.42, seed=0, mt='WoodGrey'):
    """A pole of carved beasts, one upon another: beaks, ears, folded paws. Of nobody's in particular."""
    import random; q = random.Random(seed); z = 0; m.cyl((x, y, 0), (x, y, h), r * .82, r * .7, mt, 8); cs = ['Black', 'Red', 'Teal']
    while z < h - .9:
        s = min(h - z, q.uniform(1.5, 2.2)); k = q.randrange(3); m.blob((x, y - r * .25, z + s * .68), (r * 1.08, r * 1.0, s * .27), mt, 8); m.blob((x, y - r * .2, z + s * .28), (r * 1.12, r * .95, s * .28), mt, 8); [m.blob((x + i * r * .42, y - r * 1.12, z + s * .76), (r * .26, r * .12, s * .06), 'White', 6) for i in (-1, 1)]; [m.blob((x + i * r * .42, y - r * 1.21, z + s * .76), (r * .13, r * .08, s * .035), 'Black', 5) for i in (-1, 1)]
        if k == 0: m.cyl((x, y - r * 1.05, z + s * .64), (x, y - r * 2.2, z + s * .54), r * .28, .02, cs[q.randrange(3)], 6)
        elif k == 1: m.box((x, y - r * 1.15, z + s * .56), (r * 1.1, .12, s * .10), 'Red'); [m.box((x + i * r * .16, y - r * 1.2, z + s * .56), (r * .12, .1, s * .05), 'White') for i in (-2, -1, 0, 1, 2)]
        else: m.blob((x, y - r * 1.2, z + s * .6), (r * .5, r * .35, s * .09), cs[q.randrange(3)], 7)
        [m.cyl((x + i * r * .6, y - r * .3, z + s * .9), (x + i * r * .8, y - r * .35, z + s * 1.04), r * .2, .03, mt, 5) for i in (-1, 1)]; [m.box((x + i * r * .55, y - r * 1.0, z + s * .30), (r * .42, r * .3, s * .24), cs[(q.randrange(3) + (i > 0)) % 3] if k == 2 else mt) for i in (-1, 1)]; z += s


def totem(b): m = b.lv(0); totem_pole(m, 0, .2, 7.5, .5, hash(b.spec['name']) % 97 if False else 11); m.box((0, .1, 7.9), (2.2, .5, 1.3), 'WoodGrey'); m.box((0, -.2, 7.9), (1.9, .08, 1.0), 'Black'); m.blob((0, -.24, 7.9), (.5, .1, .4), 'Red', 8); fin(b, 7.5, 8.6, (0, 0, 0, 0), solid=1); doors(b, 0, 1, 1, -.4)


def plank(b):
    """A great plank house of the cedar coast."""
    g = b.k.get; w, d = b.w - .4, b.d - 1.6; st = g('style', 'six'); H = g('h', 3.2); m = b.lv(0); R = b.roof; W = 'WoodGreyWall'; T = .16; y0, y1 = -b.d / 2 + 1.4, b.d / 2 - .2; dw, dh = 1.0, 1.7
    if st == 'shed':
        hb = H; hf = H * .80
        with m.at(-w / 2, y0, 0): wall(m, w, 0, hf, T, 'WoodGrey', 'Boards', [(w * .3, .02, dw, dh, '')])
        with m.at(w / 2, y1, 0, math.pi): wall(m, w, 0, hb, T, 'WoodGrey', 'Boards')
        for s in (-1, 1): m.poly([(s * w / 2, y0, 0), (s * w / 2, y1, 0), (s * w / 2, y1, hb), (s * w / 2, y0, hf)][::(1 if s > 0 else -1)], 'WoodGrey', None, None, True)
        slope(R, (-w / 2 - .2, y0 - .4, hf + .1), (w / 2 + .2, y0 - .4, hf + .1), (w / 2 + .2, y1 + .3, hb + .15), (-w / 2 - .2, y1 + .3, hb + .15), 'Boards', .12); n = int(d / 2.4); [m.cyl((s * (w / 2 + .12), y0 + (y1 - y0) * i / n, 0), (s * (w / 2 + .12), y0 + (y1 - y0) * i / n, hf + .5), .1, .09, 'Wood', 5) for i in range(n + 1) for s in (-1, 1)]; [R.blob((-w * .4 + w * .8 * ((i * 7) % 11) / 10, y0 + (y1 - y0) * (i + .5) / 9, hf + (hb - hf) * (i + .5) / 9 + .3), (.3, .25, .16), 'Granite', 6, .2, i) for i in range(9)]; zz = hb + .3; X_ = -w / 2 + w * .3
    else:
        pt = .42; zz = gable(R, -w / 2, y0, w / 2, y1, H, pt, .35, 'Boards', None, 'y', verge=.5); box4(m, -w / 2, y0, w / 2, y1, 0, H, 'BoardsV' if False else W, T, {'f': [(w / 2, .02, dw, dh, 'round')]}, 'Boards'); ph = w / 2 * pt; [m.poly([(-w / 2, y, H), (w / 2, y, H), (0, y, H + ph)], W, None, None, True) for y in (y0, y1)]; k = (0, w * .26, -w * .26) if st == 'six' else (w * .24, -w * .24); [R.cyl((x, y0 - .9, H + (w / 2 - abs(x)) * pt - .1), (x, y1 + .6, H + (w / 2 - abs(x)) * pt - .1), .28, .28, 'WoodGrey', 8) for x in k]; [m.box((s * w / 2, y0 - .06, (H + .3) / 2), (.55, .3, H + .3), 'WoodGrey', None, 'z') for s in (-1, 1)]; X_ = 0; R.box((0, (y0 + y1) / 2, zz + .15), (1.6, 1.6, .1), 'Boards'); R.box((0, (y0 + y1) / 2 - .1, zz + .02), (1.2, 1.2, .1), 'Dark')
        if g('painted'): [m.blob((s * w * .24, y0 - .03, H * .55), (w * .15, .05, H * .3), 'Black', 10) or m.blob((s * w * .24, y0 - .07, H * .55), (w * .10, .05, H * .2), 'Red', 10) or m.blob((s * w * .24, y0 - .1, H * .55), (w * .05, .05, H * .1), 'White', 8) for s in (-1, 1)]; m.box((0, y0 - .04, H * .97), (w * .8, .06, .3), 'Black')
        if g('pole'): totem_pole(m, 0, y0 - .55, H + ph + (4.0 if g('pole') == 1 else 5.5), .55, 5 if g('pole') == 1 else 23); m.box((0, y0 - .98, .75), (.8, .3, 1.4), 'Dark')
        if g('pole') == 2: [totem_pole(m, s * w * .42, y0 - .4, H + 1.2, .34, 31 + s) for s in (-1, 1)]
    if g('smoke'): [m.cyl((-w * .4 + w * .8 * i / 4, y0 - .3, H * .9), (-w * .4 + w * .8 * i / 4, y0 + .3, H * .9), .04, .04, 'Wood', 4) for i in range(5)]
    m.box((0, (y0 + y1) / 2, .02), (w - .3, d - .3, .05), 'Earth', None, 'z')
    if w > 11: [m.box((s * (w / 2 - 1.1), (y0 + y1) / 2, .3), (1.8, d - 1, .6), 'Boards', None, 'z') for s in (-1, 1)]; m.cyl((0, (y0 + y1) / 2, .02), (0, (y0 + y1) / 2, .06), 1.1, 1.1, 'Ash', 10)
    b.door.box((X_ if st != 'shed' else X_, y0 + .06, dh / 2), (dw, .06, dh), 'Door'); fin(b, H, zz, (-w / 2 + T, y0 + T, w / 2 - T, y1 - T)); doors(b, X_, dw, dh, y0)


# ============================================================================ platforms, mounds, pyramids
def step(m, x, y, a, c, z, h, bat, mt, top=None):
    """One stage: a by c at its foot, its sides leaning in by bat."""
    p = [(x - a / 2, y - c / 2, z), (x + a / 2, y - c / 2, z), (x + a / 2, y + c / 2, z), (x - a / 2, y + c / 2, z)]; q = [(x - a / 2 + bat, y - c / 2 + bat, z + h), (x + a / 2 - bat, y - c / 2 + bat, z + h), (x + a / 2 - bat, y + c / 2 - bat, z + h), (x - a / 2 + bat, y + c / 2 - bat, z + h)]; [m.quad(p[i], p[(i + 1) % 4], q[(i + 1) % 4], q[i], mt) for i in range(4)]; m.quad(*q, top or mt); return a - 2 * bat, c - 2 * bat


def moai(m, x, y, z, h, hat=True, turn=0):
    with m.at(x, y, z, turn): m.box((0, .05, h * .24), (h * .34, h * .20, h * .48), 'Statue', None, 'z'); m.box((0, 0, h * .66), (h * .25, h * .22, h * .40), 'Statue'); m.box((0, -h * .10, h * .80), (h * .27, h * .12, h * .06), 'Statue'); m.poly([(-h * .035, -h * .115, h * .78), (h * .035, -h * .115, h * .78), (0, -h * .115, h * .78)], 'Statue') if False else m.box((0, -h * .14, h * .69), (h * .055, h * .09, h * .17), 'Statue'); m.box((0, -h * .12, h * .555), (h * .13, h * .05, h * .025), 'Dark'); [m.box((s * h * .14, 0, h * .70), (h * .03, h * .09, h * .24), 'Statue') for s in (-1, 1)]; [m.box((s * h * .075, -h * .112, h * .755), (h * .07, h * .02, h * .035), 'Dark') for s in (-1, 1)]; hat and m.cyl((0, 0, h * .86), (0, 0, h * 1.02), h * .16, h * .15, 'RedClay', 10)


def platform(b):
    g = b.k.get; w, d = b.w, b.d; st = g('style'); W = g('wall', 'Basalt'); h = g('h', 1.5); m = b.lv(0); R = b.roof; r = b.r; zz = h; I = [-w / 2 + 1, -d / 2 + 1, w / 2 - 1, d / 2 - 1]
    if st == 'langi': a, c, z = w - .4, d - .4, 0; n = g('steps', 3); [(m.box((0, 0, z + h / n * (i + .5)), (a - i * 2.4, c - i * 2.4, h / n), W, None, 'z')) for i in range(n)]; [m.box((0, 0, i * h / n), (0, 0, 0), W) for i in ()]; m.box((0, 0, h + .02), (a - n * 2.4 + 2, c - n * 2.4 + 2, .06), 'CoralGravel'); m.box((0, 0, h + .3), (2.2, 1.3, .6), W)
    elif st == 'marae':
        cl = d - 3.5; m.box((0, -d / 2 + .2 + cl / 2, .18), (w - .4, cl, .36), 'CoralGravel' if W == 'CoralRag' else 'Pebbles', None, 'z'); [m.box((s * (w / 2 - .4), -d / 2 + .2 + cl / 2, .35), (.5, cl, .7), W, None, 'z') for s in (-1, 1)]; y = d / 2 - 2.0; L = w - 1.6; m.box((0, y, h / 2), (L, 2.6, h), W, None, 'z'); n = int(L / 1.1); [m.box((-L / 2 + L * (i + .5) / n, y - 1.35, h * .55 + .25 * (i % 2)), (L / n - .12, .25, h * 1.1), W, None, 'z') for i in range(n)]; [m.box((-L * .42 + L * .84 * i / 4, y - 3.2, .9), (.6, .22, 1.3), 'Granite', (-.06, 0, 0)) for i in range(5)]; [m.box((-L * .34 + L * .68 * i / 3, y, h + .9), (.32, .08, 1.8), 'WoodRed') for i in range(4)]; [m.blob((-L * .34 + L * .68 * i / 3, y, h + 1.95), (.2, .14, .26), 'WoodRed', 6) for i in range(4)]; zz = h + 2
        fx = -w * .28; [m.cyl((fx + i * .7, -d * .2 + j * .9, .3), (fx + i * .7, -d * .2 + j * .9, 2.2), .07, .06, 'Wood', 5) for i in (-1, 1) for j in (-1, 1)]; m.box((fx, -d * .2, 2.2), (1.8, 2.2, .1), 'Bamboo')
    elif st in ('meae', 'tohua'):
        if st == 'meae':
            a, c, z = w - .4, d - .4, 0; [(m.box((0, i * 1.6, z + h / 3 * (i + .5)), (a - i * 2.6, c - i * 3.2, h / 3), W, None, 'z')) for i in range(3)]; tik(m, -w * .22, d * .02, h * .67, 1.7); tik(m, w * .22, d * .02, h * .67, 1.5); y = d * .24; [m.cyl((i * 1.7, y + j * 1.3, h), (i * 1.7, y + j * 1.3, h + 1.6), .1, .09, 'Wood', 6) for i in (-1, 1) for j in (-1, 1)]; zz = gable(R, -2, y - 1.5, 2, y + 1.5, h + 1.6, 2.4, .25, 'PalmThatch', 'Bamboo', 'x')
        else:
            m.box((0, 0, .1), (w - 6, d - 6, .2), 'Earth', None, 'z'); [m.box((x, y, q[2] / 2), q, W, None, 'z') for x, y, q in ((0, d / 2 - 1.6, (w - .4, 3.0, h)), (-w / 2 + 1.7, -1.4, (3.0, d - 3.4, h * .8)), (w / 2 - 1.7, -1.4, (3.0, d - 3.4, h * .8)))]; [slope(R, (x - 2.3, d / 2 - 3.2, h + 1.7), (x + 2.3, d / 2 - 3.2, h + 1.7), (x + 2.3, d / 2 - .2, h + 3.6), (x - 2.3, d / 2 - .2, h + 3.6), 'PalmThatch', .2) or posts(m, (x - 1.9, x + 1.9), d / 2 - 3.0, h, h + 1.7, 'Wood', .14) for x in (-w * .3, 0, w * .3)]; [m.box((x, d / 2 - .4, h + 1.7), (4.4, .1, 3.4), 'Bamboo') for x in (-w * .3, 0, w * .3)]; tik(m, -w / 2 + 1.7, -d * .3, h * .8, 1.5); tik(m, w / 2 - 1.7, -d * .3, h * .8, 1.5); [m.cyl((-3 + i * 1.6, d / 2 - 4.4, .2), (-3 + i * 1.6, d / 2 - 4.4, 1.2 + .2 * i), .28, .26, 'Wood', 8) for i in range(4)]; zz = h + 3.6
    elif st == 'ahu':
        L = w - 9; m.box((0, d * .16, h / 2), (L, 4.2, h), W, None, 'z'); [m.box((s * (L / 2 + 2.2), d * .16, h * .28), (4.4, 3.6, h * .56), W, None, 'z') for s in (-1, 1)]; m.poly([(-w / 2 + .5, -d / 2 + 1, .02), (w / 2 - .5, -d / 2 + 1, .02), (L / 2, d * .16 - 2.1, h * .7), (-L / 2, d * .16 - 2.1, h * .7)], 'Pebbles'); [m.poly([(s * (w / 2 - .5), -d / 2 + 1, .02), (s * L / 2, d * .16 - 2.1, 0), (s * L / 2, d * .16 - 2.1, h * .7)][::s], 'Pebbles') for s in (-1, 1)]; n = g('moai', 7); [moai(m, -L / 2 + L * (i + .5) / n, d * .16, h, r.uniform(3.6, 5.0), i % 3 != 1) for i in range(n)]; zz = h + 5
    elif st == 'haremoa': step(m, 0, 0, w - .4, d - .4, 0, h, .4, W); m.box((0, -d / 2 + .3, .3), (.45, .5, .5), 'Dark')
    elif st == 'tupa': r_ = min(w, d) / 2 - .4; __import__('west').hollow(m, r_ * .62, .05, h * .78, W, 12, floor='Earth', inn=W); m.lathe((0, 0, 0), [(r_, 0), (r_ * .82, h * .7), (r_ * .5, h * .95), (0, h)], W, 12)
    elif st == 'manavai': r_ = min(w, d) / 2 - .3; m.lathe((0, 0, 0), [(r_, 0), (r_ * .92, h), (r_ * .78, h), (r_ * .74, .1), (0, .1)], W, 12, sharp=2); [m.blob((.6 * math.cos(i * 2.1), .6 * math.sin(i * 2.1), .9), (.8, .8, .6), 'Leaves', 7, .3, i) for i in range(3)]
    elif st == 'heiau':
        step(m, 0, 0, w - .4, d - .4, 0, h * .55, .5, W, 'Pebbles'); step(m, w * .06, d * .06, w * .8, d * .78, h * .55, h * .45, .4, W, 'Pebbles'); platform_steps(m, 2.4, -d / 2 + .5, h * .55, W); platform_steps(m, 2.4, d * .06 - d * .39 + .1, h, W); hz = h; [m.cyl((w * .22 + i * 1.0, d * .20 + j * 1.0, hz), (w * .22 + i * .35, d * .20 + j * .35, hz + 6.2), .09, .06, 'Wood', 5) for i in (-1, 1) for j in (-1, 1)]; [m.box((w * .22, d * .20, hz + q), (2 - q * .2, 2 - q * .2, .1), 'Wood') for q in (1.4, 3.0, 4.6)]; m.box((w * .22, d * .2 - .85, hz + 4.0), (1.4, .05, 3.0), 'Linen'); [tik(m, -w * .2 + i * 1.9, d * .27 - abs(i) * .5, hz, 2.6 if i == 0 else 2.0, 'WoodDark') for i in (-2, -1, 0, 1, 2)]; zz = gable(R, -w * .24 - 2.6, -d * .1 - 1.8, -w * .24 + 2.6, -d * .1 + 1.8, hz + 1.2, 1.3, .25, 'GrassThatch', 'GrassWall', 'x'); box4(m, -w * .24 - 2.5, -d * .1 - 1.7, -w * .24 + 2.5, -d * .1 + 1.7, hz, hz + 1.2, 'GrassWall', .2, {'f': [(2.5, .02, .9, 1.1, '')]}); zz = hz + 6.2
    elif st == 'koa': step(m, 0, 0, w - .4, d - .4, 0, h * .7, .2, W, 'CoralGravel'); m.box((0, .4, h * .7 + .5), (.35, .28, 1.0), 'Basalt')
    elif st == 'tuahu': m.box((0, 0, h * .3), (w - .8, d - .8, h * .6), W, None, 'z'); [m.box((i * .9, .4, h * .6 + .6), (.4, .2, 1.2 + .3 * (i == 0)), 'Fieldstone', (0, .05 * i, 0)) for i in (-1, 0, 1)]
    elif st == 'skulls': step(m, 0, 0, w - .3, d - .3, 0, h, .15, W, 'CoralGravel'); m.box((0, .2, h + .45), (1.5, 1.1, .9), 'CoralRag'); zz = gable(R, -.8, -.4, .8, .8, h + .9, 1.1, .2, 'PalmThatch', 'CoralRag', 'y'); [m.blob((-.5 + i * .33, -.55, h + .12), (.12, .14, .13), 'Bone', 6) for i in range(4)]; [m.torus((s * .9, -.7, h + .3), .22, .05, 'Shell', 9, 4) for s in (-1, 1)]
    elif st == 'nanmadol':
        n = 6; m.box((0, 0, .5), (w - .4, d - .4, 1.0), 'CoralRag', None, 'z'); basalt_wall(m, w - .8, d - .8, 1.0, h - 1.0, 1.3, 2.6); m.box((0, 0, 1.02), (w - 3, d - 3, .05), 'CoralGravel'); [(m.box((x, y, 1.35), (a, c, .7), 'Basalt', None, 'z'), hip(R, x - a / 2 + .3, y - c / 2 + .3, x + a / 2 - .3, y + c / 2 - .3, 3.3, 1.3, .5, 'PalmThatch'), box4(m, x - a / 2 + .4, y - c / 2 + .4, x + a / 2 - .4, y + c / 2 - .4, 1.7, 3.3, 'Reeds', .1, {'f': [(a / 2 - .4, .02, 1.0, 1.4, '')]})) for x, y, a, c in ((0, d * .22, 9.5, 6.5), (-w * .26, -d * .1, 6, 5), (w * .26, -d * .1, 6, 5))]; platform_steps(m, 2.6, -d / 2 + .2, 1.0, 'Basalt'); zz = 7; fin(b, h, zz, (-3.4, -d / 2 + 2.0, 3.4, d * .22 - 3.6), 1.0, open=1); doors(b, 0, 2.6, 2.4, -d / 2); return          # (Stage 2.79: one goes in at the gate and stands in the court between the houses)
    elif st == 'nandauwas':
        m.box((0, 0, .6), (w - .4, d - .4, 1.2), 'CoralRag', None, 'z'); basalt_wall(m, w - 1.0, d - 1.0, 1.2, h - 1.2, 2.2, 4.0, up=True); basalt_wall(m, w * .52, d * .52, 1.2, h * .42, 1.2, 2.6); m.box((0, 0, 2.0), (4.4, 3.4, 1.6), 'Basalt', None, 'z'); m.box((0, -1.72, 1.8), (1.0, .1, 1.1), 'Dark'); [m.cyl((-2.6 + i * .5, -2.0, 2.95), (-2.6 + i * .5, 2.0, 2.95), .24, .24, 'Basalt', 6) for i in range(11)]; platform_steps(m, 4.0, -d / 2 + .2, 1.2, 'Basalt')
    elif st == 'batey': m.box((0, 0, .03), (w - 1, d - 1, .06), 'Earth', None, 'z'); n = int(w / 1.1); [m.box((-w / 2 + .6 + (w - 1.2) * i / (n - 1), s * (d / 2 - .4), h * r.uniform(.35, .6)), (.75, .28, h * r.uniform(.7, 1.2)), W, (0, r.uniform(-.06, .06), r.uniform(-.1, .1))) for i in range(n) for s in (-1, 1)]; [petro(m, -w / 2 + .6 + (w - 1.2) * i / (n - 1), d / 2 - .56, h * .55) for i in range(1, n, 4)]
    elif st == 'altar': step(m, 0, 0, w - .4, d - .4, 0, h, .35, W); m.box((0, 0, h + .1), (w - 1.6, d - 1.6, .2), 'StuccoRed'); platform_steps(m, 2.0, -d / 2 + .3, h, W); [m.cyl((-w * .32 + w * .64 * i / 6, -.4 + .8 * (j), h + .2), (-w * .32 + w * .64 * i / 6, -.4 + .8 * j, h + 2.0), .06, .06, 'Wood', 4) for i in range(7) for j in (0, 1)]; [m.cyl((-w * .34, -.4 + .8 * j, h + q), (w * .34, -.4 + .8 * j, h + q), .04, .04, 'Wood', 4) for q in (.7, 1.2, 1.7) for j in (0, 1)]; [m.blob((-w * .30 + w * .6 * i / 9, -.42, h + q), (.11, .13, .13), 'Bone', 5) for i in range(10) for q in (.8, 1.3)]; zz = h + 2
    fin(b, h, zz, I, solid=0, open=1); doors(b, 0, 2, 2, -d / 2)


def petro(m, x, y, z): m.torus((x, y, z), .16, .025, 'White', 9, 3); [m.box((x + s * .06, y, z + .04), (.03, .02, .05), 'White') for s in (-1, 1)]
def tik(m, x, y, z, h, mt='Statue'): m.box((x, y, z + h * .2), (h * .34, h * .28, h * .4), mt, None, 'z'); m.blob((x, y - h * .02, z + h * .45), (h * .21, h * .18, h * .16), mt, 7); m.blob((x, y - h * .02, z + h * .76), (h * .25, h * .20, h * .24), mt, 8); [m.torus((x + s * h * .1, y - h * .2, z + h * .82), h * .07, h * .018, mt, 8, 4) for s in (-1, 1)]; m.box((x, y - h * .2, z + h * .66), (h * .3, h * .06, h * .07), mt)
def basalt_wall(m, w, d, z, h, t, gate, up=False):
    """Walls of basalt logs laid crosswise, their corners rising."""
    for ax, ay, L, rz in ((-w / 2, -d / 2, w, 0), (w / 2, -d / 2, d, math.pi / 2), (w / 2, d / 2, w, math.pi), (-w / 2, d / 2, d, -math.pi / 2)):
        with m.at(ax, ay, z, rz):
            for a, c in (((0, w / 2 - gate / 2), (w / 2 + gate / 2, w)) if rz == 0 else ((t, L - t),) if rz != math.pi else ((0, L),)): m.box(((a + c) / 2, t / 2, h / 2), (c - a, t, h), 'Basalt', None, 'z')
            if up: [m.box((e, t / 2, h + .3 * k + .1), (4.5 - k * 1.2, t + .5, .3), 'Basalt', (0, (.12 + .05 * k) * (1 if e > L / 2 else -1) * -1, 0)) for k in range(3) for e in (1.6, L - 1.6)]


def pyramid(b):
    g = b.k.get; w, d = b.w, b.d; n = g('steps', 4); H = g('h', 10); W = g('wall', 'Stucco'); m = b.lv(0); R = b.roof; t = g('temple', 'flat'); sw = w * .30; fr = d * .10; a, c = w - .4, d - .4 - fr; y = fr / 2; z = 0; h = H / n; bat = min(w, c) * (.36 if n > 2 else .16) / n; ra = 'StuccoRed' if W == 'Stucco' else W
    round_p = g('round')
    for i in range(n):
        if round_p: m.lathe((0, y, z), [(a / 2, 0), (a / 2 - bat * .6, h * .86), (a / 2 - bat * .2, h * .86), (a / 2 - bat * .2, h), (0, h)], W, 20, sharp=2); a, c = a - 2 * bat - .2, c - 2 * bat - .2
        elif W in ('Stucco',):                                                       # (a sloping face with an upright panel over it)
            step(m, 0, y, a, c, z, h * .68, h * .20, W); q = a - h * .4 + .2, c - h * .4 + .2; m.box((0, y, z + h * .84), (q[0] + .1, q[1] + .1, h * .32), W, None, 'z'); m.box((0, y, z + h * .84), (q[0] + .16, q[1] + .16, h * .12), ra, None, 'zZ'); a, c = a - 2 * bat - .3, c - 2 * bat - .3
        else: step(m, 0, y, a, c, z, h, h * .16, W, 'Mud' if W in ('Mud', 'RedWash', 'OchreWash') else 'Earth' if W == 'IncaStone' else W); a, c = a - 2 * bat - .2, c - 2 * bat - .2
        z += h
    y0 = y - c / 2; yf = -d / 2 + .1
    def stair(M, ybot, ytop, sw):
        k = max(6, int(H / .34))
        for i in range(k): yy = ybot + (ytop - ybot) * i / k; M.box((0, (yy + ytop) / 2, H * (i + .5) / k), (sw, ytop - yy, H / k), W, None, 'zY')
        for s in (-1, 1): M.poly([(s * (sw / 2 + .5), ybot, 0), (s * (sw / 2 + .5), ytop, 0), (s * (sw / 2 + .5), ytop, H + .3), (s * (sw / 2 + .5), ytop - .9, H + .3)][::(1 if s > 0 else -1)], W); M.poly([(s * sw / 2, ybot, 0), (s * sw / 2, ytop, 0), (s * sw / 2, ytop, H + .3), (s * sw / 2, ytop - .9, H + .3)][::(-1 if s > 0 else 1)], W); p = [(-sw / 2 - .5 if s < 0 else sw / 2, ybot, .02), (-sw / 2 if s < 0 else sw / 2 + .5, ybot, .02), (-sw / 2 if s < 0 else sw / 2 + .5, ytop - .9, H + .3), (-sw / 2 - .5 if s < 0 else sw / 2, ytop - .9, H + .3)]; M.poly(p, ra); xa, xb = (-sw / 2 - .5, -sw / 2) if s < 0 else (sw / 2, sw / 2 + .5); M.quad((xa, ytop - .9, H + .3), (xb, ytop - .9, H + .3), (xb, ytop, H + .3), (xa, ytop, H + .3), ra); M.quad((xb, ytop, 0), (xa, ytop, 0), (xa, ytop, H + .3), (xb, ytop, H + .3), W)
    if g('ramp'): m.poly([(-sw / 2, yf, 0), (sw / 2, yf, 0), (sw / 2, y0 + .1, H), (-sw / 2, y0 + .1, H)], W); [m.poly([(s * sw / 2, yf, 0), (s * sw / 2, y0 + .1, 0), (s * sw / 2, y0 + .1, H)][::(1 if s > 0 else -1)], W) for s in (-1, 1)]; [m.box((s * (sw / 2 + .15), (yf + y0) / 2, H / 2 + .3), (.35, math.hypot(y0 - yf, H), .7), W, (math.atan2(H, y0 - yf), 0, 0)) for s in (-1, 1)]
    elif t == 'twin': s2 = min(w * .22, a / 2 - 1.3); [stair(m.at(s * (a / 2 - s2 / 2 - .55), 0, 0), yf, y0 + .2, s2) or m.__exit__() for s in (-1, 1)]
    else: stair(m, yf, y0 + .2, sw)
    if g('stairs4'): [stair(m.at(0, y, 0, f), -(w if f != math.pi else d) / 2 + .4, -(a if f != math.pi else c) / 2 + .2, sw) or m.__exit__() for f in (math.pi / 2, -math.pi / 2)]
    zz = H; tw, td = a * .74, c * .52
    if t in ('flat', 'twin', 'row'):
        for k, x in enumerate((0,) if t == 'flat' else (-a * .27, a * .27) if t == 'twin' else (-a * .32, 0, a * .32)):
            q = tw if t == 'flat' else a * .34 if t == 'twin' else a * .26; yy = y + c * .16; box4(R, x - q / 2, yy - td / 2, x + q / 2, yy + td / 2, H, H + 2.7, W, .35, {'f': [(q / 2, .02, 1.3, 2.0, '')]}, None, {}, W); hh = 3.2 if t == 'twin' else 1.3; R.box((x, yy, H + 2.75), (q + .4, td + .4, .25), ra)
            if W in ('Stucco',): step(R, x, yy, q + .1, td + .1, H + 2.85, hh, .5 if t != 'twin' else .9, W); R.box((x, yy - td / 2 - .05 + .2, H + 2.9 + hh * .4), (q * .8, .3, .3), 'Teal' if k == 0 and t == 'twin' else 'StuccoRed'); tq = min(q * .42, q / 2 - (.5 if t != 'twin' else .9) - .12); [R.box((x - tq + 2 * tq * i / 5, yy - .1, H + 2.85 + hh + .25), (.35, .5, .5), 'Shell', None, 'z') for i in range(6)] if g('merlons') else None; zz = H + 3.4 + hh
            else: R.box((x, yy, H + 2.95), (q + .6, td + .6, .2), 'ReedMat'); zz = H + 3.2
        m.box((0, y0 + 1.5, H + .3), (.7, .5, .6), 'Granite') if W == 'Stucco' else None
    elif t == 'round': r_ = a * .36; R.lathe((0, y + c * .05, H), [(r_, 0), (r_, 2.33 + (r_ + .2) * .7 / (r_ * .5 + .7))], W, 14); R.lathe((0, y + c * .05, H + 2.4), [(0, r_ * 1.85), (r_ * .5, r_ * .95), (r_ + .66, -.22)], 'GrassThatch', 14); R.lathe((0, y + c * .05, H + 2.55), [(r_ + .7, -.2), (r_ * .5, r_ * 1.0), (0, r_ * 1.9)], 'GrassThatch', 14); R.box((0, y + c * .05 - r_ + .3, H + 1.05), (2.3, .7, 2.1), W); R.box((0, y + c * .05 - r_ - .05, H + 1.0), (1.3, .1, 2.0), 'Dark'); R.torus((0, y + c * .05 - r_ - .05, H + 1.1), 1.05, .22, 'StuccoRed', 12, 4); zz = H + 2.55 + r_ * 1.9
    elif t == 'maya':
        yy = y + c * .06; q, e = a * .66, c * .56; box4(R, -q / 2, yy - e / 2, q / 2, yy + e / 2, H, H + 2.6, W, .5, {'f': [(q / 2, .02, q * .5, 2.0, '')]}, None, {}, W); [R.cyl((s * q * .1, yy - e / 2 + .25, H), (s * q * .1, yy - e / 2 + .25, H + 2.0), .24, .24, 'StuccoRed', 8) for s in (-1, 1)]; R.box((0, yy, H + 2.7), (q + .4, e + .4, .22), ra); R.box((0, yy, H + 3.25), (q + .1, e + .1, .9), W); R.box((0, yy, H + 3.8), (q + .5, e + .5, .22), ra); [R.blob((x, yy - e / 2 - .1, H + 3.25), (.3, .2, .32), 'StuccoRed', 6) for x in (-q * .35, 0, q * .35)]; zz = H + 4
    fin(b, H, zz, (-tw / 2 + .4, y - td / 2, tw / 2 - .4, y + td / 2), H, type='pyramid'); doors(b, 0, sw, 2, yf)
    # Stage 2.74: its stair is walked up as a slope along the edges of its steps [as `treads` in walk_kit.py: the foot (x, up, z to the front), the head, half its width]; those of the other sides beside it
    k = max(6, int(H / .34)); fl = lambda x, a_, e_, hw: [round(float(v), 3) for v in (x, 0.0 if g('ramp') else .02, -a_ + (0 if g('ramp') else (e_ - a_) / k), x, H + .02, -e_ + (0 if g('ramp') else (e_ - a_) / k), hw)]
    b.meta['treads'] = fl(0, yf, y0 + (.1 if g('ramp') else .2), sw / 2 - .06) if t != 'twin' else fl(-(a / 2 - s2 / 2 - .55), yf, y0 + .2, s2 / 2 - .06); b.meta['sill'] = .06
    if t == 'twin': b.meta['slopes'] = [fl(a / 2 - s2 / 2 - .55, yf, y0 + .2, s2 / 2 - .06)]


def ballcourt(b):
    w, d = b.w, b.d; W = 'Stucco'; m = b.lv(0); al = w * .32; L = d * .62; m.box((0, 0, .03), (al, d - .6, .06), 'Stucco', None, 'z'); [m.box((0, s * (d / 2 - (d - L) / 4), .03), (w - 1.6, (d - L) / 2 - .6, .06), 'Stucco', None, 'z') for s in (-1, 1)]
    for s in (-1, 1):
        x0, x1, x2 = s * al / 2, s * (al / 2 + 2.2), s * (w / 2 - .3); H = 3.4; p = [(x0, 0), (x0, .7), (x1, 1.6), (x1, H), (x2, H), (x2, 0)]
        for (a, za), (c, zc) in zip(p, p[1:]): q = [(a, -L / 2, za), (a, L / 2, za), (c, L / 2, zc), (c, -L / 2, zc)]; m.poly(q[::(1 if s < 0 else -1)], W) 
        for y, e in ((-L / 2, 1), (L / 2, -1)): [m.poly([(a, y, z) for a, z in q][::(1 if (s > 0) == (e > 0) else -1)], W) for q in ([(x0, 0), (x1, 0), (x1, 1.6), (x0, .7)], [(x1, 0), (x2, 0), (x2, H), (x1, H)])]
        m.box((x1 - s * .02, 0, H - .25), (.1, L, .3), 'StuccoRed'); m.torus((x1 - s * .45, 0, H - .55), .42, .14, 'Granite', 12, 5, up='y'); m.box((x1 - s * .05, 0, H - .55), (.5, .3, .3), 'Granite'); platform_steps(m, 1.6, 0, 0.01, W, 1) if False else None; [m.box((x2 + s * -.2 - s * .3 * i, 0, H * (i + .5) / 9), (.6, 2.2, H / 9), W) for i in ()]; [m.box((s * (w / 2 - .35), y, .45), (.6, (d - L) / 2 - .2, .9), W, None, 'z') for y in (-(d + L) / 4, (d + L) / 4)]
    [m.box((0, s * (d / 2 - .3), .45), (w - .4, .5, .9), W, None, 'z') for s in (-1, 1)]; fin(b, 3.4, 3.5, (-al / 2, -d / 2 + .6, al / 2, d / 2 - .6), open=1); doors(b, 0, al, 2, -d / 2)


def temazcal(b):
    m = b.lv(0); w, d = b.w - .4, b.d - .4; a, c0, c1 = w / 2 - .35, .5 - (d - 1.4) / 2 + .35, .5 + (d - 1.4) / 2 - .35; P = [(-a, c0), (a, c0), (a, c1), (-a, c1)]; [m.quad((*p, .05), (*p, 1.75), (*q, 1.75), (*q, .05), 'Mud') for p, q in zip(P, P[1:] + P[:1])]; m.poly([(x, y, .05) for x, y in P], 'Slab'); m.poly([(x, y, 1.75) for x, y in P[::-1]], 'Mud'); m.box((0, .5, .9), (w, d - 1.4, 1.8), 'MudBrick', None, 'z'); m.lathe((0, .5, 1.75), [(w * .55, 0), (w * .46, .5), (w * .25, .85), (0, .95)], 'Mud', 12, (1, (d - 1.4) / w)); m.box((0, -d / 2 + .6, .5), (1.3, 1.2, 1.0), 'MudBrick', None, 'z'); m.box((0, -d / 2 - .01, .38), (.7, .04, .72), 'Dark'); m.lathe((w * .38, d / 2 - .5, 0), [(.7, 0), (.6, .9), (.2, 1.4), (0, 1.5)], 'Mud', 8); fin(b, 1.8, 2.7, (-w * .35, -.5, w * .35, d * .35)); doors(b, 0, .7, .75, -d / 2)


def mayatemple(b):
    g = b.k.get; w, d = b.w, b.d; H = g('h', 6); W = 'Stucco'; m = b.lv(0); R = b.roof; bs = .5 if g('small') else 1.0; h = (H - bs) * (.72 if g('small') else .5); m.box((0, 0, bs / 2 - .1), (w, d, bs + .2), 'CoralRag', None, 'z'); platform_steps(m, 1.6, -d / 2, bs, 'CoralRag'); s, e = w / 2 - .5, d / 2 - .5; n = 1 if g('small') else 3; hl = [(s * 2 * (i + .5) / n, .02, 1.2, min(2.0, h - .7), 'corbel' if False else '') for i in range(n)]; box4(m, -s, -e, s, e, bs, bs + h, W, .5, {'f': hl}, None, {}, 'Stucco'); [m.box((0, 0, bs + h * q), (2 * s + .3, 2 * e + .3, .16), 'StuccoRed') for q in (.74, 1.0)]; zz = bs + h + .1
    if not g('small'): m.box((0, -e - .05, bs + h * .87), (1.0, .3, .5), 'StuccoRed'); [m.blob((x, -e - .1, bs + h * .87), (.35, .2, .26), 'StuccoRed', 6) for x in (-s * .8, s * .8)]; box4(R, -s * .45, -e * .45, s * .45, e * .5, zz, zz + 1.9, W, .3, {'f': [(s * .45, .02, .8, 1.3, '')]}); R.box((0, 0, zz + 2.0), (s + .2, e + .2, .2), 'StuccoRed'); zz += 2.1; [m.box((s * i * .3, -e - .02, bs + h * .4), (.5, .04, .9), 'Teal', None, 'Y') for i in (-1, 1)]
    else: R.box((0, 0, zz + .2), (2 * s - .3, 2 * e - .3, .4), W); zz += .4
    b.door.quad((-.6, -e + .3, bs + .1), (.1, -e + .24, bs + .1), (.15, -e + .3, bs + min(2.0, h - .7)), (-.6, -e + .3, bs + min(2.0, h - .7)), 'ReedMat', None, True); fin(b, bs + h, zz, (-s + .5, -e + .5, s - .5, e - .5), bs); doors(b, 0, 1.2, min(2.0, h - .7), -e)


def mound(b):
    g = b.k.get; w, d = b.w, b.d; h = g('h', 3); st = g('style'); m = b.lv(0); R = b.roof; zz = h; I = (-w * .2, -d * .2, w * .2, d * .2); z = h
    if st == 'lodge': r = min(w, d) / 2 - .4; m.lathe((0, 0, 0), [(r, 0), (r * .9, h * .5), (r * .6, h * .85), (0, h)], 'Turf', 14); m.box((0, -r * .96, .5), (1.0, .7, 1.0), 'Wood', None, 'z'); m.box((0, -r * .96 - .37, .45), (.75, .04, .85), 'Dark'); m.box((0, 0, h), (.6, .6, .08), 'Dark'); fin(b, 1, h, (-r * .5, -r * .5, r * .5, r * .5)); doors(b, 0, .75, .9, -r); return
    if st == 'shell' or st == 'ring': n = 5 if st == 'shell' else 12; r = min(w, d) / 2 - .9; [m.blob((r * .5 * math.cos(i * 2.4) if st == 'shell' else r * math.cos(TAU * i / n), r * .5 * math.sin(i * 2.4) if st == 'shell' else r * math.sin(TAU * i / n), 0), (1.4, 1.3, h) if st == 'shell' else (1.1, .9, h * .8), 'CoralGravel', 8, .15, i) for i in range(n)]; fin(b, h, h, (0, 0, 0, 0), solid=1, open=1); doors(b, 0, 1, 1, -d / 2); return
    mt = 'CoralGravel' if b.spec['name'].startswith('Florida') and st == 'chief' else 'Turf'; bat = min(w, d) * .22; a, c = step(m, 0, d * .06, w - .4, d * .86, 0, h, bat, mt, 'Earth'); y0 = d * .06 - c / 2; k = 14; [m.box((0, -d / 2 + .3 + (y0 + d / 2) * (i + .5) / k, h * (i + .5) / k), (3.0, (y0 + d / 2) / k + .03, .16), 'Log') for i in range(k)]; m.poly([(-1.8, -d / 2 + .2, 0), (1.8, -d / 2 + .2, 0), (1.8, y0 + .2, h - .05), (-1.8, y0 + .2, h - .05)], 'Earth'); [m.poly([(s * 1.8, -d / 2 + .2, 0), (s * 1.8, y0 + .3, 0), (s * 1.8, y0 + .3, h)][::(1 if s > 0 else -1)], mt) for s in (-1, 1)]; b.meta['treads'] = [round(float(v), 3) for v in (0, 0.0, d / 2 - .2, 0, h + .03, -y0 - .2, 1.4)]; b.meta['sill'] = .06; from courts import cluster          # (Stage 2.74: up its path)
    th = 'PalmThatch'; base = dict(fl=1, fh=2.3, wall='PalmWall' if b.spec['name'].startswith('Florida') else 'Reeds', roof='hip', roofm=th, pitch=1.1, eave=.7, win='none', door='curtain', base=('Earth', .2), trim='Wood'); y = d * .06
    if st == 'chief': cluster(b, [('house', 0, y + c * .1, h, 0, min(a * .84, 15), c * .52, dict(base, ver=(1.8, 1)))])
    elif st == 'temple': cluster(b, [('house', 0, y + c * .08, h, 0, a * .66, c * .56, dict(base, x=('ridgepole',)))]); [R.blob((s * ((a * .66 - c * .56) / 2 + .7), y + c * .08, b.zr + .25), (.3, .14, .22), 'Wood', 6) for s in (-1, 1)]; m.cyl((a * .36, y0 + 1.0, h), (a * .36, y0 + 1.0, h + .06), .7, .7, 'Ash', 9)
    else: cluster(b, [('oval', -a * .02, y, h, 0, min(a * .8, 13), min(c * .6, 6.5), dict(h=1.8, wall='PalmWall', roofm=th, rise=3.0, base=.1))])
    b.meta['type'] = 'house'; b.meta['raised'] = h; b.meta['front'] = -d / 2


def mamateek(b): r = min(b.w, b.d) / 2 - .4; m = b.lv(0); R = b.roof; m.lathe((0, 0, 0), [(r * .1, 4.1), (r * .84, 1.3), (r * .80, .03)], 'Log', 6, flat=True, sharp=2); m.cyl((0, 0, 0), (0, 0, .04), r * .85, r * .85, 'Earth', 6); m.lathe((0, 0, 0), [(r, 0), (r * .9, .9), (r * .84, .9)], 'Turf', 6, flat=True, sharp=2); m.lathe((0, 0, 0), [(r * .92, .9), (r * .88, 1.3)], 'Log', 6, flat=True); R.lathe((0, 0, 1.25), [(r * .95, 0), (r * .1, 2.9)], 'Birchbark', 6, flat=True); [m.cyl((r * .95 * math.cos(a), r * .95 * math.sin(a), 1.2), (-.3 * math.cos(a), -.3 * math.sin(a), 4.6), .06, .04, 'Wood', 5) for a in [TAU * i / 6 for i in range(6)]]; m.box((0, -r * .86, .7), (1.1, .8, 1.4), 'Wood', None, 'z'); m.box((0, -r * .86 - .42, .65), (.85, .05, 1.3), 'Dark'); b.door.quad((-.42, -r * .86 - .5, .1), (0, -r * .86 - .54, .1), (.05, -r * .86 - .5, 1.3), (-.42, -r * .86 - .5, 1.3), 'Hide', None, True); fin(b, 1.3, 4.6, (-r * .5, -r * .5, r * .5, r * .5)); doors(b, 0, .85, 1.3, -r)
def dancering(b): r = min(b.w, b.d) / 2 - .6; m = b.lv(0); n = 9; m.cyl((0, 0, 0), (0, 0, .03), r + .3, r + .3, 'Earth', 16); [(m.cyl((r * math.cos(a), r * math.sin(a), 0), (r * math.cos(a), r * math.sin(a), 1.7), .17, .15, 'Wood', 7), m.blob((r * math.cos(a), r * math.sin(a), 1.85), (.19, .19, .25), 'Wood', 7), m.box((r * .92 * math.cos(a), r * .92 * math.sin(a), 1.85), (.05, .16, .05), 'Red', (0, 0, a))) for a in [TAU * i / n for i in range(n)]]; fin(b, 1.7, 2.1, (-r, -r, r, r), open=1); doors(b, 0, 1.5, 2, -r)
def rewe(b): m = b.lv(0); n = 6; h = 2.7; [m.box((0, .1 * i, h * (i + .5) / n), (.6, .55 - .04 * i, h / n), 'Wood', None, 'z') for i in range(n)]; m.blob((0, .62, h + .25), (.3, .26, .32), 'Wood', 8); m.box((0, .34, h + .28), (.08, .1, .16), 'WoodDark'); [m.cyl((s * .8, .3, 0), (s * .9, .3, 2.2), .05, .03, 'Bark', 5) or m.blob((s * .9, .3, 2.3), (.5, .5, .6), 'Leaves', 7, .3, s + 2) for s in (-1, 1)]; [m.poly([(s * .9, .1, 1.4), (s * .9 + .7, .1, 1.5), (s * .9 + .7, .1, 1.9), (s * .9, .1, 1.95)], c, None, None, True) for s, c in ((-1, 'White'), (1, 'Blue'))]; fin(b, h, h + .6, (0, 0, 0, 0), solid=1); doors(b, 0, 1, 1, -.6)


def kraal(b):
    g = b.k.get; r = min(b.w, b.d) / 2 - .5; h = g('h', 1.4); m = b.lv(0); mt = g('mat'); da = .16; q = b.r
    if mt: n = 22; A = [-math.pi / 2 + da + (TAU - 2 * da) * i / n for i in range(n + 1)]; [m.quad((r * math.cos(a), r * math.sin(a), 0), (r * math.cos(c), r * math.sin(c), 0), (r * math.cos(c), r * math.sin(c), h), (r * math.cos(a), r * math.sin(a), h), mt, None, True) for a, c in zip(A, A[1:])]; [m.cyl((r * math.cos(a), r * math.sin(a), 0), (r * math.cos(a), r * math.sin(a), h + .2), .06, .05, 'Wood', 5) for a in A[::2]]
    else:                                                                             # (Stage 2.67: cut thorn heaped in a ring: boughs laid through one another, twigs and a few dry leaves; it had looked like boulders)
        n = 250
        for i in range(n + 1):
            a = -math.pi / 2 + da + (TAU - 2 * da) * i / n; k = q.uniform(.35, .75) * (1 if i % 2 else -1); r0 = r * q.uniform(.94, 1.05); r1 = r * q.uniform(.93, 1.06); t = k * 1.5 / r; z1 = h * q.uniform(.62, 1.05); p = (r0 * math.cos(a), r0 * math.sin(a), 0.0); e = (r1 * math.cos(a + t), r1 * math.sin(a + t), z1); m.cyl(p, e, .035, .015, 'WoodGrey' if i % 3 else 'Bark', 3, False)
            for f in (.45, .7): o = [p[j] + (e[j] - p[j]) * f for j in range(3)]; m.cyl(o, (o[0] + q.uniform(-.35, .35), o[1] + q.uniform(-.35, .35), o[2] + q.uniform(.05, .4)), .014, .006, 'WoodGrey', 3, False)
        [m.blob((r * math.cos(a), r * math.sin(a), h * q.uniform(.3, .7)), (.2, .16, .12), 'Leaves', 4, .4, i) for i, a in enumerate([-math.pi / 2 + da + (TAU - 2 * da) * (i + .5) / 26 for i in range(26)])]
    m.cyl((0, 0, 0), (0, 0, .03), r, r, 'Earth', 20)
    if g('poles'): [(m.cyl((x, y, 0), (x, y, 4 + .5 * i), .08, .05, 'Red', 5), m.poly([(x, y, 3.9 + .5 * i), (x + .5, y, 3.6 + .5 * i), (x, y, 3.2 + .5 * i)], 'White', None, None, True)) for i, (x, y) in enumerate(((0, 0), (-1.2, .8), (1.3, .6)))]
    fin(b, h, h, (-r * .7, -r * .7, r * .7, r * .7), open=1); doors(b, 0, r * .3, 1.8, -r)


# ============================================================================ the Pacific
def boathouse(b):
    """The upturned-boat house of Rapa Nui: a kerb of stone, thatch over bent canes, one low door."""
    w, d = b.w - .4, b.d - .8; m = b.lv(0); R = b.roof; H = min(2.4, .9 + d * .42); n = 14; G = []; 
    for i in range(n + 1): t = 2 * i / n - 1; q = max(.04, (1 - abs(t) ** 2.2)); hh = H * (1 - abs(t) ** 2.6 * .75); G.append([(t * w / 2, -d / 2 * q * math.cos(math.pi * k / 8), .15 + (hh - .15) * math.sin(math.pi * k / 8) ** .8) for k in range(9)])
    R.grid([r[::-1] for r in G], 'GrassThatch', lambda j, k: (j * w / n / 2.2, (4 - abs(k - 4)) * .3), both=True)
    for i in range(n + 1): t = 2 * i / n - 1; q = max(.04, (1 - abs(t) ** 2.2)); [m.box((t * w / 2, s * (d / 2 * q + .08), .16), (w / n * .92, .26, .36), 'Basalt', None, 'z') for s in (-1, 1)]
    m.poly([(w * .47 * math.cos(TAU * i / 20), d * .44 * math.sin(TAU * i / 20), .035) for i in range(20)], 'Earth')          # (Stage 2.78: trodden earth to stand on)
    y = -d / 2; m.box((0, y - .15, .45), (.9, .9, .9), 'GrassThatch', None, 'zY'); m.box((0, y - .61, .36), (.6, .04, .66), 'Dark'); m.poly([(-w * .3, y - .1, .03), (w * .3, y - .1, .03), (w * .24, y - 1.3 if b.d > 4 else y - .7, .03), (-w * .24, y - 1.3 if b.d > 4 else y - .7, .03)][::-1], 'Pebbles', None, None, True); fin(b, 1, H, (-w * .35, -d * .3, w * .35, d * .3)); doors(b, 0, .6, .7, y - .6)


def paepae(b):
    """A Marquesan house on its platform of great stones, the front part a paved terrace."""
    w, d = b.w, b.d; bs = b.k.get('base', 1.3); m = b.lv(0); R = b.roof; step(m, 0, 0, w - .2, d - .2, 0, bs, .15, 'Basalt', 'Pebbles'); y0, y1 = d * .06, d / 2 - .6; L = w - 1.4; m.box((0, (y0 + y1) / 2, bs + .2), (L, y1 - y0, .4), 'RedClay', None, 'z'); z = bs + .4; posts(m, [-L * .46, -L * .16, L * .16, L * .46], y0 + .1, z, z + 1.7, 'Carved', .2); [m.box((s * L * .47, (y0 + y1) / 2, z + 1.0), (.1, y1 - y0, 2.0), 'Bamboo', None, 'z') for s in (-1, 1)]; m.box((0, y0 + .7, z + .85), (L * .9, .08, 1.7), 'Bamboo', None, 'z') if False else None; [m.box((s * L * .3, y0 + .5, z + .85), (L * .36, .08, 1.7), 'Bamboo', None, 'z') for s in (-1, 1)]; zt = z + 4.4; slope(R, (-L / 2 - .3, y0 - .5, z + 1.35), (L / 2 + .3, y0 - .5, z + 1.35), (L / 2 + .3, y1 - .2, zt), (-L / 2 - .3, y1 - .2, zt), 'PalmThatch', .22); R.quad((L / 2 + .2, y1 + .1, z), (-L / 2 - .2, y1 + .1, z), (-L / 2 - .2, y1 - .1, zt), (L / 2 + .2, y1 - .1, zt), 'PalmThatch', None, True); [R.poly([(s * L * .48, y0, z + 1.6), (s * L * .48, y1, z + .4), (s * L * .48, y1 - .15, zt - .2)], 'PalmWall', None, None, True) for s in (-1, 1)]; platform_steps(m, 1.6, -d / 2 + .15, bs, 'Basalt'); m.box((0, y0 - .18, bs + .1), (1.6, .36, .2), 'Basalt', None, 'z'); tik(m, w * .38, -d * .34, bs, 1.1); fin(b, z + 1.7, zt, (-L * .45, y0 + .6, L * .45, y1 - .2), z); doors(b, 0, L * .22, 1.6, y0 + .5)


def yamhouse(b):
    """A Trobriand yam house: a crib of logs on stones, bowed roof, painted gable."""
    g = b.k.get; w, d = b.w - .6, b.d - .8; H = g('h', 5); m = b.lv(0); R = b.roof; z0 = .7; hc = H * .46; [m.blob((i * w * .4, j * d * .36, .3), (.35, .35, .4), 'CoralRag', 6, .15, i + j) for i in (-1, 1) for j in (-1, 0, 1)]; n = int(hc / .26)
    for i in range(n): z = z0 + i * .26; [m.cyl((-w / 2 - .25, s * d * .44, z), (w / 2 + .25, s * d * .44, z), .145, .145, 'Wood', 6) for s in (-1, 1)] if i % 2 == 0 else [m.cyl((s * w * .44, -d / 2 - .2, z), (s * w * .44, d / 2 + .2, z), .145, .145, 'Wood', 6) for s in (-1, 1)]
    m.box((0, 0, z0 + hc * .5), (w * .8, d * .8, hc + .02), 'Terracotta'); m.box((0, 0, z0 + hc - .03), (w, d, .08), 'Boards'); zr = gable(R, -w / 2, -d / 2, w / 2, d / 2, z0 + hc, (H - z0 - hc) / (w / 2), .25, 'PalmThatch', 'Carved' if not g('painted') else 'White', 'y', -.22, verge=.6)
    if g('painted'): [R.box((x, -d / 2 - .03, z0 + hc + (H - z0 - hc) * q), (ww, .05, .4), c) for x, q, ww, c in ((0, .12, w * .66, 'Red'), (0, .28, w * .5, 'Black'), (0, .44, w * .36, 'Red'), (0, .6, w * .2, 'Black'))]; [R.blob((s * .3, -d / 2 - .65, zr + .1), .15, 'Shell', 6) for s in (-1, 0, 1)]; R.box((0, -d / 2 - .62, zr - (H - z0 - hc) * .5), (.12, .05, (H - z0 - hc) * .9), 'White')
    fin(b, z0 + hc, zr, (-w * .3, -d * .3, w * .3, d * .3), z0); doors(b, 0, .8, .9, -d / 2)


def lumb(*a): pass
def drums(b): m = b.lv(0); r = b.r; [(m.cyl((x, y, 0), (x, y, h), .32, .3, 'WoodGrey', 9), m.box((x, y - .3, h * .42), (.12, .1, h * .6), 'Dark'), m.blob((x, y - .1, h + .1), (.34, .3, .42), 'WoodGrey', 8), [m.torus((x + s * .13, y - .4, h + .18), .1, .03, 'White', 8, 4) for s in (-1, 1)], m.box((x, y - .42, h - .08), (.3, .06, .07), 'Red')) for x, y, h in ((-1.4, .2, 2.6), (-.5, .7, 3.4), (.4, .3, 2.9), (1.3, .8, 2.3), (0, -.8, 1.6))]; m.cyl((0, .2, 0), (0, .2, .04), 2.3, 2.3, 'CoralGravel', 14); fin(b, 3.4, 3.8, (0, 0, 0, 0), solid=1); doors(b, 0, 1, 1, -2)
def eravo(b):
    """The men's house of the Papuan Gulf: its gaping front high in the air, falling away behind."""
    w, d = b.w - 1.4, b.d - 1; H = b.k.get('h', 14); m = b.lv(0); R = b.roof; n = 8; st = 1.6; fw = lambda i: w * (.40 - .19 * i / 7); L = (d - 2.4) / 8; [m.box((0, -d / 2 + 2.0 + L * (i + .5), st), (2 * fw(i), L, .14), 'Boards') for i in range(8)]; [m.cyl((s * fw(i) * .86, -d / 2 + 2.2 + L * i, 0), (s * fw(i) * .86, -d / 2 + 2.2 + L * i, st), .12, .12, 'Wood', 6) for s in (-1, 1) for i in range(8)]; hz = lambda t: H * (1 - t) ** 1.35 * .72 + H * .28; wz = lambda t: w / 2 * (1 - .28 * t); nn = 6
    for s in (-1, 1): G = [[(s * wz(t) * (1 - (k / nn) ** 1.7), -d / 2 + d * t - (1.6 * (k / nn) if i == 0 else 0), (.9 if k == 0 else 0) + hz(t) * (k / nn) ** .92 + (0 if k else 0)) for i, t in enumerate([q / n for q in range(n + 1)])] for k in range(nn + 1)]; R.grid(G if s > 0 else [r[::-1] for r in G], 'PalmThatch', lambda j, i: (i * d / n / 2.2, j * .8), both=True)
    pf = lambda k: (wz(0) * (1 - (k / nn) ** 1.7), hz(0) * (k / nn) ** .92); y = -d / 2 + 2.4; P = [(pf(k)[0] * .92, pf(k)[1] * .92) for k in range(nn + 1)]; q0 = 3.6; Q = [(pf(k / 4)[0] * .92, pf(k / 4)[1] * .92) for k in range(4 * nn + 1)]; Q = [(xa + (xb - xa) * (q0 - za) / (zb - za), q0) if za < q0 < zb else (xa, za) for (xa, za), (xb, zb) in zip(Q, Q[1:]) if zb > q0] + [Q[-1]]; [m.quad((-xa, y, za), (xa, y, za), (xb, y, zb), (-xb, y, zb), 'Weave', None, True) for (xa, za), (xb, zb) in zip(Q, Q[1:])]; [m.box((0, -d / 2 + 2.2 + L * i, st - .12), (2 * wz(t_) * (1 - (st / hz(t_)) ** 1.85) + .1, .16, .14), 'Wood') for i in range(8) for t_ in ((2.2 + L * i) / d,)]; [m.cyl((x, y - .4, 0), (x, y - .4, hz(0) * .52), .22, .18, 'Wood', 7) for x in (-w * .22, w * .22)]; [m.blob((x, y - .06, z), (.5, .1, .95), 'WoodDark' if i % 2 else 'White', 8) or m.blob((x, y - .14, z + .1), (.28, .08, .5), 'Red' if i % 2 else 'Black', 7) for i, (x, z) in enumerate(((-w * .24, 4.6), (0, 4.9), (w * .24, 4.6), (-w * .12, 7.0), (w * .12, 7.0)))]; B.flight(m, 0, y - .55, st + .07, 7, .24, 1.8); fin(b, 5, H, (-w * .25, y + .4, w * .25, d / 2 - 2), st); doors(b, 0, 2.2, 1.9, y)
def dubu(b): m = b.lv(0); s = min(b.w, b.d) / 2 - 1.0; [(m.cyl((i * s, j * s, 0), (i * s, j * s, 4.6), .26, .2, 'Carved', 8), m.cyl((i * s, j * s, 4.6), (i * s * 1.12, j * s, 5.5), .13, .03, 'Wood', 5), m.cyl((i * s, j * s, 4.6), (i * s * .84, j * s, 5.5), .13, .03, 'Wood', 5)) for i in (-1, 1) for j in (-1, 1)]; [m.box((0, 0, z), (2 * s + .8, 2 * s + .8, .14), 'Boards') for z in (1.0, 3.2)]; [m.box((0, j * s, z), (2 * s + 1.4, .26, .26), 'Carved') for j in (-1, 1) for z in (.9, 3.1, 4.3)]; [m.poly([(-s + 2 * s * k / 9, -s - .16, 3.0), (-s + 2 * s * k / 9 + .25, -s - .16, 3.0), (-s + 2 * s * k / 9 + .12, -s - .16, 2.7)], ('Straw', 'Red')[k % 2], None, None, True) for k in range(9)]; B.flight(m, 0, -s - .55, 1.05, 4, .24, 1.3); fin(b, 1.5, 5.5, (-s, -s, s, s), 1.03, open=1); doors(b, 0, 1.4, 1.6, -s)
def latte(b):
    """A house on latte stones: a pillar and a cup of coral, two rows of them."""
    g = b.k.get; w, d = b.w, b.d; h = g('h', 2); m = b.lv(0); n = 4 if d < 14 else 5; s = w * .30; [(step(m, i * s, -d * .38 + d * .76 * j / (n - 1), h * .32, h * .24, 0, h * .68, h * .04, 'CoralRag'), m.lathe((i * s, -d * .38 + d * .76 * j / (n - 1), h * .68), [(h * .08, 0), (h * .22, h * .12), (h * .26, h * .26), (h * .24, h * .32), (0, h * .32)], 'CoralRag', 10)) for i in (-1, 1) for j in range(n)]
    if g('bare'): fin(b, h, h, (0, 0, 0, 0), solid=1, open=1); doors(b, 0, 1, 1, -d / 2); return
    m.box((0, 0, h + .12), (w - .6, d - .8, .24), 'Boards'); from courts import cluster; cluster(b, [('house', 0, 0, h + .2, 0, w - .6, d - .8, dict(fl=1, fh=1.7, wall='PalmWall', roof='gablef', roofm='PalmThatch', pitch=1.9, eave=.6, win='none', door='curtain', base=('Boards', .05), trim='Wood', mid=1))]); ys = -d / 2 + .4; k = max(4, round((h + .2) / .25)); B.flight(m, 0, ys - .1, h + .2, k, .24, 1.0); b.meta['raised'] = h + .2; b.meta['type'] = 'house'; b.meta['front'] = -d / 2 + .4
def nahs(b):
    """The feast house of Pohnpei: a U of platforms about an earthen floor, under one great roof."""
    w, d = b.w, b.d; m = b.lv(0); R = b.roof; a, c = w / 2 - .7, d / 2 - .7; m.box((0, c - 2.2, .6), (2 * a, 4.4, 1.2), 'Basalt', None, 'z'); [m.box((s * (a - 1.2), -1.8, .5), (2.4, 2 * c - 4.6, 1.0), 'Basalt', None, 'z') for s in (-1, 1)]; m.box((0, -1.8, .03), (2 * a - 4.8, 2 * c - 4.6, .06), 'Earth', None, 'z'); [m.cyl((x, y, z), (x, y, 3.4), .13, .12, 'Wood', 7) for x in (-a + .2, a - .2) for y, z in ((-c + .3, 1.0), (-c * .33, 1.0), (c * .33, 1.2), (c - .3, 1.2))]; [m.cyl((x, y, z), (x, y, 6.6), .16, .14, 'Wood', 7) for x in (-a * .4, a * .4) for y, z in ((-1.6, 0), (c * .4, 1.2))]; zz = gable(R, -a, -c, a, c, 3.4, 1.05, .7, 'PalmThatch', 'Reeds', 'y'); m.box((0, c, 2.4), (2 * a, .1, 2.4), 'Reeds'); fin(b, 3.4, zz, (-a, -c, a, c), 0, open=1); doors(b, 0, 2 * a - 5, 2.6, -c); b.zr = zz
def trilithon(b): m = b.lv(0); W = 'CoralRag'; [m.box((s * 2.0, 0, 2.5), (1.4, 1.5, 5.0), W, None, 'z') for s in (-1, 1)]; m.box((0, 0, 5.25), (5.4, 1.2, .9), W); fin(b, 5, 5.7, (-1.3, -.7, 1.3, .7), open=1, through=1); doors(b, 0, 2.4, 4, -.7)
def bentang(b):
    """The talking platform under the great tree."""
    m = b.lv(0); s = min(b.w, b.d) / 2 - .9; [m.cyl((i * s * .85, j * s * .85, 0), (i * s * .85, j * s * .85, .85), .14, .13, 'Wood', 7) for i in (-1, 0, 1) for j in (-1, 0, 1)]; [m.cyl((i * s * .85, -s, .77), (i * s * .85, s, .77), .08, .08, 'Wood', 6) for i in (-1, 0, 1)]; n = 12; [m.cyl((-s, -s + 2 * s * i / n, .92), (s, -s + 2 * s * i / n, .92), .1, .1, 'Bamboo' if False else 'Wood', 6) for i in range(n + 1)]; m.box((0, 0, .95), (2 * s, 2 * s, .06), 'Boards'); B.flight(m, 0, -s - .25, 1.0, 5, .24, 1.3); m.cyl((s * .55, s * .55, 0), (s * .4, s * .5, 4.2), .55, .38, 'Bark', 9); [b.roof.cyl((s * .4, s * .5, 3.8), (s * .4 + 2.2 * math.cos(a), s * .5 + 2.2 * math.sin(a), 5.6), .2, .08, 'Bark', 6) for a in (0.3, 1.8, 3.3, 4.8)]; [b.roof.blob((s * .4 + q * math.cos(a), s * .5 + q * math.sin(a), 6.0 + (.9 if q < 1 else 0)), (2.0, 2.0, 1.1), 'Leaves', 9, .25, i) for i, (a, q) in enumerate(((0, .2), (.3, 2.3), (1.6, 2.2), (2.8, 2.3), (4.1, 2.2), (5.3, 2.3)))]; fin(b, 1, 7, (-s, -s, s, s), 1.0, open=1); doors(b, 0, 2 * s, 2, -s)
def inaw(b):
    """The Ainu altar: a fence of shaved willow wands, bear skulls on forked poles."""
    m = b.lv(0); w = b.w - .6; r = b.r; n = 15; [(m.cyl((-w / 2 + w * i / n, 0, 0), (-w / 2 + w * i / n, 0, 1.5 + .3 * r.random()), .04, .035, 'WoodPale', 5), m.lathe((-w / 2 + w * i / n, 0, 1.25), [(.03, -.5), (.15, -.15), (.12, .15), (.04, .35)], 'Linen', 6)) for i in range(n + 1)]; [m.cyl((-w / 2, 0, z), (w / 2, 0, z), .035, .035, 'Wood', 4) for z in (.5, 1.0)]; [(m.cyl((x, .3, 0), (x, .3, 2.1), .06, .05, 'Wood', 5), m.blob((x, .22, 2.25), (.15, .24, .15), 'Bone', 7), m.lathe((x, .3, 1.7), [(.03, -.5), (.14, 0), (.05, .3)], 'Linen', 6)) for x in (-w * .3, 0, w * .3)]; fin(b, 2, 2.4, (0, 0, 0, 0), solid=1); doors(b, 0, 1, 1, -.7)
def bearcage(b):
    m = b.lv(0); s = min(b.w, b.d) / 2 - .4; [m.cyl((i * s, j * s, 0), (i * s, j * s, .9), .09, .09, 'Wood', 6) for i in (-1, 1) for j in (-1, 1)]; n = 7
    for i in range(n): z = .95 + i * .22; [m.cyl((-s - .2, j * s, z), (s + .2, j * s, z), .125, .125, 'Wood', 6) for j in (-1, 1)] if i % 2 == 0 else [m.cyl((j * s, -s - .2, z), (j * s, s + .2, z), .125, .125, 'Wood', 5) for j in (-1, 1)]
    m.box((0, 0, .95), (2 * s, 2 * s, .08), 'Boards'); [m.cyl((-s + 2 * s * i / 5, -s - .2, 2.47), (-s + 2 * s * i / 5, s + .2, 2.47), .08, .08, 'Wood', 5) for i in range(6)]; fin(b, 2.2, 2.4, (0, 0, 0, 0), solid=1); doors(b, 0, 1, 1, -s)
