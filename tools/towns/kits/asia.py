"""Stage 2.32: halls, temples and towers of India and the East."""
import math
from mesh import TAU
from materials import MATS
import build as B, extras as X
from build import wall, ring, pane, bars, window, slope, gable, hip, irimoya, flat, dome, posts, rail, thick
from west import box4, doors
from courts import yard_wall, cluster


def platform_steps(m, w, y, z, mat, n=None, q=.3):
    n = n or max(2, int(round(z / .2))); c = m.R @ __import__('numpy').array([0, 0, 0.]) + m.o; z > .3 and abs(m.R[0][0] - 1) < .01 and __import__('build').RAMPS.append([round(float(v), 3) for v in (c[0], w / 2, c[1] + y - q * n + q - .25, c[2] + .02, c[1] + y + q + .1, c[2] + z)])          # x, half its width; its foot (y, z), its top
    [m.box((0, y - q * (n - 1 - i) - q / 2 + q, z * (i + 1) / n / 2), (w, q + .01, z * (i + 1) / n), mat, None, 'zY') for i in range(n)]


def lattice_front(m, L, z0, h, n, T=.12, wallm='LacquerWall'):
    """Panels of latticework between posts, along x from 0 to L."""
    p = L / n
    for i in range(n): x = p * (i + .5); m.box((x, T / 2, z0 + h * .16), (p - .12, T, h * .32), 'Boards' if wallm != 'LacquerWall' else 'Lacquer', None, 'zZ'); m.quad((x - p / 2 + .06, T * .6, z0 + h * .32), (x + p / 2 - .06, T * .6, z0 + h * .32), (x + p / 2 - .06, T * .6, z0 + h), (x - p / 2 + .06, T * .6, z0 + h), 'Paper', None, True); (bars(m.at(x, T * .5, 0), p - .14, h * .66, 0, 6, 6, .03, 'Lacquer' if wallm == 'LacquerWall' else 'WoodDark', z0 + h * .33), m.__exit__())


def cnhall(b):
    """A hall of posts and beams under a great curved roof, on its platform."""
    g = b.k.get; w, d = b.w, b.d; bs = g('base', .6); st = g('stilts', 0) or 0; rm = g('roofm'); W = g('wall', 'LacquerWall'); H = g('h', 3); cv = g('curve', .35); n = g('tiers', 1); m = b.lv(0); R = b.roof; pt = g('pitch', .62); pm = 'Lacquer' if W in ('LacquerWall', 'RedWash') or g('dancheong') else 'WoodDark'; ev = min(1.5, w * .1 + .35); hw, hd = w / 2 - ev * .5, d / 2 - ev * .5; small = w < 6
    if st: [m.cyl((-hw + 2 * hw * i / 5, -hd + 2 * hd * j / 3, 0), (-hw + 2 * hw * i / 5, -hd + 2 * hd * j / 3, st), .12, .12, 'WoodDark', 6) for i in range(6) for j in range(4)]; m.box((0, 0, st - .08), (2 * hw + .4, 2 * hd + .4, .16), 'Floorboards'); z = st
    else: m.box((0, 0, bs / 2 - .2), (w, d, bs + .4), 'Granite', None, 'z'); m.box((0, 0, bs - .05), (w + .1, d + .1, .1), 'Trim'); z = bs
    platform_steps(m, 2.6 if not small else 1.1, -d / 2 - .02 if not st else -hd - .2, z, 'Slab'); vd = min(1.9, d * .2) if not small else .5; nx = max(1 if small else 3, int(round(2 * hw / 2.9))) | 1; ny = max(1, int(round(2 * hd / 2.9))); X_ = [-hw + .2 + (2 * hw - .4) * i / nx for i in range(nx + 1)]
    for i, x in enumerate(X_): [m.cyl((x, y, z), (x, y, z + H), .17 if not small else .08, .15 if not small else .07, pm, 8, False) for y in ((-hd + .2, -hd + vd, hd - .2) if not small else (-hd + .1, hd - .1))]
    [m.cyl((x, -hd + vd + (2 * hd - vd - .2) * j / ny, z), (x, -hd + vd + (2 * hd - vd - .2) * j / ny, z + H), .15, .15, pm, 7, False) for x in (X_[0], X_[-1]) for j in range(1, ny)] if not small else None
    y0, y1, x0, x1 = -hd + vd, hd - .2, X_[0], X_[-1]; T = .22
    k = nx // 2; a, c = X_[k], X_[k + 1] if nx > 1 else x1; way = g('through')          # (Stage 2.73: a gate hall, through which one comes into the court)
    for ax, ay, L, rz in ((x1, y0, y1 - y0, math.pi / 2), (x1, y1, x1 - c if way else x1 - x0, math.pi), (x0, y1, y1 - y0, -math.pi / 2)) + (((a, y1, a - x0, math.pi),) if way else ()):
        with m.at(ax, ay, 0, rz): wall(m, L, z, z + H, T, W, 'Limewash' if W != 'Boards' else 'Boards')
    if way:
        with m.at(0, 0, 0, math.pi): platform_steps(m, 2.6, -d / 2 - .02, z, 'Slab')
    with m.at(x0, y0, 0): [lattice_front(m.at(X_[i] - x0 + .1, 0, 0), X_[i + 1] - X_[i] - .2, z, H - .35, 2 if not small else 1, .12, W) or m.__exit__() for i in range(nx) if i != k or small and False]; m.box(((x1 - x0) / 2, .1, z + H - .18), (x1 - x0, .2, .36), pm)
    dn = 4; D = b.door
    with D.at((a + c) / 2, y0, z): None if way or g('ajar') else [(D.box((-(c - a) / 2 + (c - a) * (i + .5) / dn, .06, (H - .4) / 2), ((c - a) / dn - .06, .06, H - .4), 'Lacquer' if W == 'LacquerWall' else 'WoodDark'), D.box((-(c - a) / 2 + (c - a) * (i + .5) / dn, .01, (H - .4) * .68), ((c - a) / dn - .18, .04, (H - .4) * .5), 'Paper', None, 'Y')) for i in range(dn)]
    m.box((0, (y0 + y1) / 2, z + .02), (x1 - x0, y1 - y0, .06), 'Slab' if not st else 'Floorboards', None, 'z'); zt = z + H
    if not small:                                                                    # (beams and brackets, painted)
        dc = g('dancheong'); m.box((0, -hd + .2, zt - .2), (2 * hw, .22, .34), 'LacquerGreen' if dc or W == 'LacquerWall' else 'WoodDark'); [R.box((0, y, zt + .12), (2 * hw + .3, .3, .22), 'LacquerGreen' if dc or W == 'LacquerWall' else 'WoodDark') for y in (-hd + .2, hd - .2)]; [R.box((x, 0, zt + .12), (.3, 2 * hd + .2, .22), 'LacquerGreen' if dc or W == 'LacquerWall' else 'WoodDark') for x in (x0, x1)]; nb = int(2 * hw / 1.45); [(R.box((-hw + .2 + (2 * hw - .4) * i / nb, y - s * .22, zt + .34), (.2, .8, .16), 'LacquerGreen' if dc or W == 'LacquerWall' else 'Wood'), R.box((-hw + .2 + (2 * hw - .4) * i / nb, y - s * .45, zt + .48), (.5, .2, .14), 'Lacquer' if dc or W == 'LacquerWall' else 'Wood')) for i in range(nb + 1) for y, s in ((-hd + .2, 1), (hd - .2, -1))]; zt += .5
    if n == 1: zz = irimoya(R, -hw, -hd, hw, hd, zt, pt, ev, rm, 'Limewash' if W != 'Boards' else 'Boards', cv, cv * 1.1, .42) if not small else gable(R, -hw, -hd, hw, hd, zt, .8, .35, rm, W if W in MATS else 'Boards', 'x', cv * .7, None, .12)
    else:
        zz, q = hip(R, -hw, -hd, hw, hd, zt, pt * .85, ev, rm, None, cv * .7, cv, .36); hh = 1.7; R.box((0, 0, zz + hh / 2 - .2), (q[2] - q[0] - .3, q[3] - q[1] - .3, hh + .4), W, None, 'zZ'); [R.box((q[0] + (q[2] - q[0]) * (i + .5) / 7, y, zz + hh * .5), ((q[2] - q[0]) / 9, .06, hh * .6), 'Paper') for i in range(7) for y in (q[1] + .12, q[3] - .12)]; zz = irimoya(R, q[0] + .1, q[1] + .1, q[2] - .1, q[3] - .1, zz + hh, pt, ev * .95, rm, 'Limewash', cv, cv * 1.1, .42)
    if rm in ('TileGreen', 'TileYellow', 'TileGrey') and not small: [R.tube([(s * (w * .2), 0, zz + .1), (s * (w * .2 + .25), 0, zz + .5), (s * (w * .2 + .05), 0, zz + .85)], [.16, .12, .02], B.RIDGE[rm], 5) for s in (-1, 1)] if g('swallow') or n > 1 else None
    if g('wings'): pass
    b.zr = zz; b.meta.update(height=round(zt, 2), inner=[round(v, 2) for v in (x0 + T, y0 + T, x1 - T, y1 - T)], levels=[round(z + .05, 2)], ridge=round(zz, 2), porch=round(vd, 2)); doors(b, (a + c) / 2, c - a, H - .4, y0)
    if z > .3: b.meta['raised'] = z


def cncourt(b):
    """A gate, a court with halls down its sides, and the great hall at the head of it, all on one line."""
    g = b.k.get; w, d = b.w, b.d; rm = g('roofm'); W = g('wall'); m = b.lv(0); dc = g('dancheong'); hall = dict(roofm=rm, wall=W if W != 'Daub' else 'Daub', h=3.0, base=.8, curve=.36, dancheong=dc, tiers=g('tiers', 1), ajar=1); yard_wall(m, w - .3, d - .3, 2.6, 'RedWash' if W in ('RedWash', 'LacquerWall') else 'Limewash', w * .42, 'TileGrey' if rm == 'TileGrey' else rm); m.box((0, 0, .02), (w - 1, d - 1, .05), 'Slab', None, 'z'); gd = min(6.5, d * .2); hd = min(13.0, d * .34); hw = min(w * .72, 20); side = dict(fl=1, fh=2.7, wall='RedWash' if W == 'LacquerWall' else W, roof='gable', roofm=rm if rm != 'TileYellow' else 'TileGreen', pitch=.5, eave=.5, curve=.12, win='lattice' if not dc else 'paper', door='panel', base=('Granite', .35), trim='WoodDark')
    P = [('cnhall', 0, d / 2 - hd / 2 - 1.2, 0, 0, hw, hd, hall), ('cnhall', 0, -d / 2 + gd / 2 + .3, 0, 0, w * .44, gd, dict(roofm=rm, wall=W, h=2.6, base=.4, curve=.34, dancheong=dc, through=1))]
    sl = d - hd - gd - 5.0
    if w > 17 and sl > 5: P += [('house', s * (w / 2 - 2.8), -d / 2 + gd + 2.2 + sl / 2, 0, -s * math.pi / 2, sl, 4.6, side) for s in (-1, 1)]
    cluster(b, P); y = -d / 2 + gd + 3; m.lathe((0, y + sl * .3, .02), [(.5, 0), (.3, .3), (.55, .5), (.62, .9), (.5, .95), (0, .8)], 'Bronze', 8)
    if g('swallow'): [b.roof.tube([(s * hw * .16, d / 2 - hd / 2 - 1.2, b.zr - .2), (s * hw * .28, d / 2 - hd / 2 - 1.2, b.zr + .35), (s * hw * .36, d / 2 - hd / 2 - 1.2, b.zr + 1.1)], [.18, .14, .03], 'Yellow', 5) for s in (-1, 1)]
    b.meta['doors'] = [{'x': -1.2, 'w': 2.4, 'h': 2.4, 'dir': 1}]; b.meta['sill'] = .06


def drumtower(b): w, d = b.w, b.d; m = b.lv(0); h = 4.6; box = lambda s, *_: None; m.box((-w * .30, 0, h / 2), (w * .4, d, h), 'BrickGrey', None, 'z'); m.box((w * .30, 0, h / 2), (w * .4, d, h), 'BrickGrey', None, 'z'); [wall(m.at(-w * .1, -d / 2, 0) if s < 0 else m.at(w * .1, d / 2, 0, math.pi), w * .2, 0, h, .5, 'BrickGrey', 'BrickGrey', [(w * .1, 0, w * .17, h * .72, 'round')], back=False) or m.__exit__() for s in (-1, 1)]; m.box((0, 0, h - .3), (w * .2, d - .1, .6), 'BrickGrey'); [rail(m, a, c, h, .8, 'Lacquer') for a, c in (((-w / 2 + .1, -d / 2 + .1), (w / 2 - .1, -d / 2 + .1)), ((-w / 2 + .1, d / 2 - .1), (w / 2 - .1, d / 2 - .1)), ((-w / 2 + .1, -d / 2 + .1), (-w / 2 + .1, d / 2 - .1)), ((w / 2 - .1, -d / 2 + .1), (w / 2 - .1, d / 2 - .1)))]; cluster(b, [('cnhall', 0, 0, h, 0, w * .84, d * .84, dict(roofm=b.k.get('roofm'), wall='LacquerWall', h=2.9, base=.2, curve=.36, tiers=2))]); b.meta.update(type='gate', through=1); b.meta['doors'] = [{'x': -w * .085, 'w': w * .17, 'h': h * .7, 'dir': 1}]


def paifang(b):
    w = b.w; m = b.lv(0); R = b.roof; rm = b.k.get('roofm')
    for x in (-w * .44, -w * .19, w * .19, w * .44): h = 5.2 if abs(x) < w * .3 else 3.9; m.box((x, 0, h / 2), (.42, .42, h), 'Lacquer' if rm != 'TileGrey' else 'Granite', None, 'z'); m.box((x, 0, .45), (.7, 1.5, .9), 'Granite', None, 'z')
    for a, c, z in ((-w * .19, w * .19, 4.6), (-w * .44, -w * .19, 3.3), (w * .19, w * .44, 3.3)): m.box(((a + c) / 2, 0, z), (c - a, .3, .4), 'LacquerGreen'); m.box(((a + c) / 2, 0, z + .55), (c - a, .2, .6), 'Blue'); irimoya(R, a - .1, -.35, c + .1, .35, z + .95, .7, .55, rm, 'Lacquer', .3, .35, .5)
    b.zr = 6.6; b.meta.update(height=5.2, open=1, solid=0, inner=[-w * .19, -.5, w * .19, .5], through=1, ridge=6.6); doors(b, 0, w * .36, 4)


def tier(b):
    """Roof upon roof over one square hall: the old mosques of Java and Malabar, monasteries, castles."""
    g = b.k.get; w, d = b.w, b.d; W = g('wall', 'Boards'); n = g('tiers', 3); H = g('h', 3.2); rm = g('roofm'); pt = g('pitch', .7); ev = g('eave', 1.0); st = g('stilts', 0) or 0; bs = g('base', .5); m = b.lv(0); R = b.roof; T = thick(W); gl = 'Gold' if g('gilt') else None; vd = 1.6 if g('ver') or st else (.0 if g('stonebase') else .9); hw, hd = w / 2 - ev * .35, d / 2 - ev * .35; look = g('stonebase')
    if st: nx, ny = max(3, int(w / 3) + 1), max(3, int(d / 3) + 1); [m.cyl((-hw + 2 * hw * i / (nx - 1), -hd + 2 * hd * j / (ny - 1), -.5), (-hw + 2 * hw * i / (nx - 1), -hd + 2 * hd * j / (ny - 1), st), .15, .14, 'WoodDark', 6, False) for i in range(nx) for j in range(ny)]; m.box((0, 0, st - .1), (2 * hw + .3, 2 * hd + .3, .2), 'Floorboards'); z = st; B.flight(m, 0, -hd - .3, st, 7, .24, 2.0, side='WoodDark'); [rail(m, a, c, st, .8, 'WoodDark') for a, c in (((-hw, -hd), (-1.2, -hd)), ((1.2, -hd), (hw, -hd)), ((-hw, -hd), (-hw, hd)), ((hw, -hd), (hw, hd)))]
    elif look:                                                                       # (a castle's battered stone base)
        q = bs * .28; [m.quad(*p, 'Fieldstone') for p in (((-hw - q, -hd - q, 0), (hw + q, -hd - q, 0), (hw, -hd, bs), (-hw, -hd, bs)), ((hw + q, -hd - q, 0), (hw + q, hd + q, 0), (hw, hd, bs), (hw, -hd, bs)), ((hw + q, hd + q, 0), (-hw - q, hd + q, 0), (-hw, hd, bs), (hw, hd, bs)), ((-hw - q, hd + q, 0), (-hw - q, -hd - q, 0), (-hw, -hd, bs), (-hw, hd, bs)))]; m.quad((-hw, -hd, bs), (hw, -hd, bs), (hw, hd, bs), (-hw, hd, bs), 'Slab'); z = bs; platform_steps(m, 1.6, -hd, bs, 'Fieldstone', None, .26); hw -= .15; hd -= .15
    else: m.box((0, 0, bs / 2 - .2), (w, d, bs + .4), 'Brick' if W != 'Limewash' else 'Laterite' if rm == 'RoofTile' else 'CoralRag', None, 'z'); z = bs; platform_steps(m, 2.2, -d / 2, bs, 'Slab')
    x0, x1, y0, y1 = -hw + vd, hw - vd, -hd + vd, hd - vd; win = 'lattice' if W in B.WOODEN else 'slit' if look else 'wood'; ww, hh, sl, kk = B.WIN[win]; dw, dh = 1.5, 2.3
    def side(L, dr): n_ = max(1, int((L - 1) / 2.4)) | 1; xs = [L * (i + .5) / n_ for i in range(n_)]; mid = n_ // 2; h_ = [(x, .02, dw, min(dh, H - .4), '') if dr and i == mid else (x, sl, ww, min(hh, H - sl - .25), '') for i, x in enumerate(xs)]; f = [(x, .02, lambda q: ring(q, dw, min(dh, H - .4), '', .2, .08, 'Carved')) if dr and i == mid else (x, sl, lambda q: window(q, win, T, 'WoodDark', W) if hh <= H - sl - .25 else None) for i, x in enumerate(xs)]; return h_, f
    (hf, ff), (hs, fs_) = side(x1 - x0, 1), side(y1 - y0, 0); hb, fb = side(x1 - x0, 0); box4(m, x0, y0, x1, y1, z, z + H, W, T, {'f': hf, 'r': hs, 'l': hs, 'b': hb}, None, {'f': ff, 'r': fs_, 'l': fs_, 'b': fb}, 'Floorboards')
    if vd > .5: nn = max(3, int(round(2 * hw / 2.6))) | 1; my = max(2, int(round(2 * hd / 2.6))); pm = 'Lacquer' if W in ('LacquerWall', 'CarvedTeak') else 'WoodDark' if W != 'Limewash' else 'Wood'; [m.cyl((-hw + .15 + (2 * hw - .3) * i / nn, y, z), (-hw + .15 + (2 * hw - .3) * i / nn, y, z + H * .93), .13, .12, pm, 7, False) for i in range(nn + 1) for y in (-hd + .15, hd - .15)]; [m.cyl((x, -hd + .15 + (2 * hd - .3) * i / my, z), (x, -hd + .15 + (2 * hd - .3) * i / my, z + H * .93), .13, .12, pm, 7, False) for i in range(1, my) for x in (-hw + .15, hw - .15)]
    zz = z + H; a, c = hw, hd; stp = {2: .52, 3: .40, 4: .32}.get(n, .4)
    for t in range(n):
        last = t == n - 1; p = pt * (1 + .22 * t)
        if last:
            if g('limas') or g('gable') == 'wood': zz = irimoya(R, -a, -c, a, c, zz, p * 1.05, ev, rm, 'CarvedTeak', .05, 0, .5, 'x' if a >= c else 'y')
            elif look: zz = irimoya(R, -a, -c, a, c, zz, .7, ev, rm, 'Limewash', .22, .25, .45, 'x' if a >= c else 'y')
            else: zz, q = hip(R, -a, -c, a, c, zz, p, ev, rm, None, .06 if g('square') else .12, 0.0)
            break
        zz, q = hip(R, -a, -c, a, c, zz, p * (.8 if not look else .7), ev, rm, None, .05 if not look else .2, 0 if not look else .25, stp); a2, c2 = q[2] + .05, q[3] + .05; gap = (.55 if g('square') else 1.0) if not look else H * .72; e_ = .15 * pt * (1 + .22 * (t + 1)) + .06; R.box((0, 0, zz + (gap + e_ - .5) / 2), (2 * a2 - .3, 2 * c2 - .3, gap + e_ + .5), W if W != 'Limewash' or look else 'CarvedTeak', None, 'zZ')
        if look: [R.box((-a2 + 2 * a2 * (i + .5) / 5, y, zz + gap * .5), (.5, .06, gap * .5), 'Dark') for i in range(5) for y in (-c2 + .13, c2 - .13)]
        a, c, zz = a2, c2, zz + gap
        if gl: [R.box((0, s * (c2 + .02) - s * .15, zz - gap * .45), (2 * a2 - .3, .1, .3), 'Gold') for s in (-1, 1)]
    if g('pyatthat') or gl: R.lathe((0, 0, zz - .1), [(.3, 0), (.14, .7), (.24, 1.0), (.06, 1.6), (0, 3.2)], 'Gold', 7); zz += 3
    elif g('square') and not look: R.lathe((0, 0, zz), [(.32, 0), (.38, .25), (.2, .5), (.28, .75), (0, 1.5)], 'Terracotta', 7); zz += 1.4
    b.zr = zz; b.meta.update(height=round(z + H, 2), inner=[round(v, 2) for v in (x0 + T, y0 + T, x1 - T, y1 - T)], levels=[round(z + .05, 2)], ridge=round(zz, 2), porch=vd); doors(b, 0, dw, min(dh, H - .4), y0); b.meta['raised'] = z
    with b.door.at(0, y0, z + .02): pane(b.door, dw, min(dh, H - .4), '', T * .5, 'Carved' if not look else 'Door')


def wat(b):
    """An ordination hall of Siam, or its palace: walls battened inward, roofs in three telescoped tiers, gilded gables."""
    g = b.k.get; w, d = b.w, b.d; H = g('h', 5); rm = g('roofm'); m = b.lv(0); R = b.roof; bs = 1.3; m.box((0, 0, bs * .3), (w, d, bs * .6), 'Limewash', None, 'z'); m.box((0, 0, bs * .8), (w - 1, d - 1, bs * .4), 'Limewash'); platform_steps(m, max(2.6, b.w / 2 - .8), -d / 2, bs, 'Slab'); hw, hd = w / 2 - .9, d / 2 - .9; vd = 2.4; T = .5; x0, x1, y0, y1 = -hw + 1.5, hw - 1.5, -hd + vd, hd - vd; n = 4; sl = [((y1 - y0) * (i + .5) / n, H * .22, .9, H * .5, '') for i in range(n)]; fr = [(q[0], q[1], lambda e: (ring(e, .9, H * .5, '', .18, .08, 'Gold'), e.poly([(-.65, -.1, H * .5 + .15), (.65, -.1, H * .5 + .15), (0, -.1, H * .5 + 1.2)], 'Gold'), pane(e, .9, H * .5, '', .25, 'Lacquer'))) for q in sl]; L = x1 - x0; dr = [(L * .25, .02, 1.1, 2.7, ''), (L * .75, .02, 1.1, 2.7, '')]
    under = lambda x: bs + H - .9 - .14 + 1.6 * (hw + .5 - x) / (hw * .48 + .5); zw = under(x1); P = [(x0, zw - .02), (x1, zw - .02), (hw * .57, under(hw * .57)), (hw * .57, bs + H + .82), (-hw * .57, bs + H + .82), (-hw * .57, under(hw * .57))]      # (the walls end under the roof, not above it; their middle goes up to the gable)
    for Y in (y0, y0 + T, y1 - T, y1): [m.poly([(a, Y, za), (c, Y, zc), (c, Y, zd), (a, Y, zb)], 'Limewash', None, None, True) for a, za, zb, c, zc, zd in ((-hw * .57, zw - .02, bs + H + .82, hw * .57, zw - .02, bs + H + .82), (x0, zw - .02, zw, -hw * .57, zw - .02, under(hw * .57)), (hw * .57, zw - .02, under(hw * .57), x1, zw - .02, zw))]
    box4(m, x0, y0, x1, y1, bs, zw, 'Limewash', T, {'f': dr, 'b': dr, 'l': sl, 'r': sl}, None, {'f': [(q[0], .02, lambda e: (ring(e, 1.1, 2.7, '', .22, .1, 'Gold'), e.poly([(-.8, -.12, 2.9), (.8, -.12, 2.9), (0, -.12, 4.3)], 'Gold'))) for q in dr], 'l': fr, 'r': fr}, 'TileFloor'); [m.box((i * (hw - .25), -hd + .3 + (2 * hd - .6) * j / 6, bs + (H - 1.0) / 2), (.42, .42, H - 1.0), 'Limewash') for i in (-1, 1) for j in range(7)]; [m.box((x, y, bs + H * .5 - .15), (.45, .45, H - .3), 'Limewash') for x in ((hw - 1.5) * .5 - 1.0, 1.0 - (hw - 1.5) * .5) for y in (-hd + .3, hd - .3)]; zt = bs + H
    zz = 0
    for t, (sx, sy, dz) in enumerate(((1.0, 1.0, 0.0), (.98, .80, .75), (.96, .58, 1.5))):                      # (each higher and shorter)
        for sg in (-1, 1): slope(R, *(((sg * (hw + .5), -hd * sy * 1.04 * sg * -1 * -1 if False else -hd * sy * 1.04, zt - .9 + dz), (sg * (hw + .5), hd * sy * 1.04, zt - .9 + dz), (sg * (hw * .52), hd * sy * 1.04, zt + .7 + dz), (sg * (hw * .52), -hd * sy * 1.04, zt + .7 + dz)) if sg > 0 else ((-(hw + .5), hd * sy * 1.04, zt - .9 + dz), (-(hw + .5), -hd * sy * 1.04, zt - .9 + dz), (-(hw * .52), -hd * sy * 1.04, zt + .7 + dz), (-(hw * .52), hd * sy * 1.04, zt + .7 + dz))), rm, .12, .1)
        zz = gable(R, -hw * .58, -hd * sy * 1.04, hw * .58, hd * sy * 1.04, zt + .75 + dz, 1.45, .1, rm, 'Lacquer', 'y', .16, verge=.1)
        for sg in (-1, 1):
            y = sg * (hd * sy * 1.04 + .06); R.poly([(-hw * .40, y, zt + .95 + dz), (hw * .40, y, zt + .95 + dz), (0, y, zz - .55)][::(1 if sg < 0 else -1)], 'Gold'); R.tube([(0, y, zz), (0, y + sg * .3, zz + .5), (0, y + sg * .15, zz + 1.0), (0, y + sg * .35, zz + 1.5)], [.12, .09, .05, .01], 'Gold', 5); [R.cyl((s * hw * .6, y, zt + .6 + dz), (s * (hw * .6 + .35), y, zt + 1.3 + dz), .1, .02, 'Gold', 5) for s in (-1, 1)]
    if g('spire'): R.box((0, 0, zz + .3), (3.4, 3.4, 2.4), 'Gold'); R.lathe((0, 0, zz + 1.5), [(1.5, 0), (1.1, .8), (1.2, .9), (.8, 1.7), (.9, 1.8), (.5, 2.8), (.55, 2.9), (.2, 4.6), (0, 8.0)], 'Gold', 10); zz += 9
    b.zr = zz + 1.5; b.meta.update(height=zt, inner=[x0 + T, y0 + T, x1 - T, y1 - T], levels=[bs + .05], ridge=round(b.zr, 2), raised=bs); doors(b, L * .25 + x0, 1.1, 2.7, y0)
    for q in dr:
        with b.door.at(x0 + q[0], y0, bs + .02): pane(b.door, 1.1, 2.7, '', .2, 'Carved')


def stupa(b):
    g = b.k.get; st = g('style'); w = min(b.w, b.d); H = g('h', 15); m = b.lv(0); R = b.roof; s = w / 2; mt = 'Gold' if g('gold') else 'Limewash'; b.k = dict(b.k)
    if st == 'dagoba':
        W, D = b.w, b.d; y = D / 2 - s * .72; m.box((0, 0, .3), (W, D, .9), 'Brick', None, 'z'); platform_steps(m, 2.4, -D / 2, .75, 'Slab'); r = s * .66; m.lathe((0, y, .75), [(r * 1.05, 0), (r * 1.05, .35), (r, .35), (r, .7), (r * .95, .7), (r * .95, 1.0)], 'Limewash', 20, sharp=2); zz = dome(R, 0, y, 1.7, r * .92, 'Limewash', r * .86, finial='', seg=20); R.box((0, y, zz + .7), (r * .5, r * .5, 1.5), 'Limewash'); R.lathe((0, y, zz + 1.4), [(r * .22, 0), (r * .16, 1.6), (0, H - zz - 1.6)], 'Limewash', 10); R.lathe((0, y, H), [(.12, -.2), (.16, .2), (0, .8)], 'Gold', 6); cluster(b, [('house', 0, -D / 2 + 4.6, .75, 0, 7.5, 5.6, dict(fl=1, fh=2.6, wall='Limewash', roof='hip', roofm='RoofTile', pitch=.8, eave=.8, win='wood', door='curtain', base=('Limewash', .15), trim='WoodDark'))]); b.zr = H + 1; b.meta.update(ridge=H + 1); return
    if st in ('zedi', 'chedi'):
        n = 3 if st == 'zedi' else 4; q = s * .98; z = 0
        for i in range(n): h = H * (.045 if st == 'zedi' else .05); m.box((0, 0, z + h / 2), (2 * q, 2 * q, h), 'Limewash' if i < 2 or mt != 'Gold' else 'Gold', None, 'z'); [m.box((i_ * q * .5, 0, z + h * .5 + 0), (q * .2, 2 * q + .3, h), 'Limewash', None, 'z') for i_ in (-1, 1)] if st == 'chedi' else None; z += h; q *= .82
        if st == 'zedi': [m.lathe((i_ * s * .82, j * s * .82, H * .045), [(s * .1, 0), (s * .1, .4), (s * .05, 1.0), (0, 2.2)], mt, 6) for i_ in (-1, 0, 1) for j in (-1, 0, 1) if i_ or j]
        r = q * 1.02; m.lathe((0, 0, z), [(r, 0), (r, H * .03), (r * .88, H * .04), (r * .88, H * .06), (r * .8, H * .07)], mt, 8, flat=True); z += H * .07; R.lathe((0, 0, z), [(r * .7, 0), (r * .84, 0), (r * .78, H * .03), (r * .62, H * .12), (r * .52, H * .19), (r * .36, H * .23), (r * .30, H * .24)], mt, 18); z += H * .24
        if st == 'chedi': R.box((0, 0, z + H * .02), (r * .55, r * .55, H * .04), mt); z += H * .04
        P = [(r * .30, 0)]; nr = 7
        for i in range(nr): a = 1 - i / nr; P += [(r * .30 * a, H * .028 * i + .02), (r * .33 * a, H * .028 * (i + .5)), (r * .27 * a, H * .028 * (i + 1))]
        P += [(r * .08, H * .24), (r * .10, H * .28), (0, H - z)]; R.lathe((0, 0, z), P, mt, 10); R.lathe((0, 0, H * .93), [(0, 0), (r * .13, 0), (r * .04, H * .02), (0, H * .09)], 'Gold', 7) if st == 'zedi' else None; b.zr = H; b.meta.update(height=H * .3, solid=1, inner=[0] * 4, ridge=H); doors(b, 0, 1, 1); return
    if st == 'prang':
        m.box((0, 0, .5), (2 * s, 2 * s, 1.0), 'Limewash', None, 'z'); m.box((0, 0, 1.6), (1.6 * s, 1.6 * s, 1.4), 'Limewash'); 
        for f in range(4):
            with m.at(0, 0, 0, f * math.pi / 2): m.box((0, -s * .62, 2.3 + H * .10), (s * .5, s * .5, H * .2), 'Limewash'); R.at(0, 0, 0, f * math.pi / 2); gable(R, -s * .28, -s * .92, s * .28, -s * .3, 2.3 + H * .2, 1.6, .1, 'Limewash', 'Limewash', 'y'); R.__exit__(); m.box((0, -s * .88, 2.3 + H * .08), (s * .22, .06, H * .13), 'Dark' if f == 0 else 'Gold', None, 'Y'); platform_steps(m, s * .42, -s * .8, 2.3, 'Slab', 9, .16)
        r = s * .52; h = H - 2.3; P = [(r, 0), (r, h * .22), (r * 1.08, h * .24)]
        for i in range(8): t = i / 8; q = r * (1 - t ** 1.9) * 1.04; P += [(q, h * (.26 + .07 * i)), (q * 1.04, h * (.26 + .07 * i) + h * .055)]
        P += [(r * .1, h * .84), (0, h * .86)]; R.lathe((0, 0, 2.3), P, 'Limewash', 16, flute=lambda a: 1 + .07 * math.cos(a * 8)); R.lathe((0, 0, 2.3 + h * .85), [(.1, 0), (.12, .5), (.03, .6), (0, h * .15)], 'Gold', 6); [R.lathe((i * s * .84, j * s * .84, 1.0), [(s * .11, 0), (s * .12, H * .1), (s * .07, H * .17), (0, H * .24)], 'Limewash', 8) for i in (-1, 1) for j in (-1, 1)]; b.zr = H; b.meta.update(height=6, inner=[-s * .2, -s * .85, s * .2, -s * .4], ridge=H, raised=2.3); doors(b, 0, s * .2, H * .12, -s * .9); return
    # the stone temples of Mrauk U: a fortress of a base, the great bell on it, small ones at the corners
    m.box((0, 0, H * .13), (2 * s, 2 * s, H * .26), 'Sandstone', None, 'z'); m.box((0, 0, H * .32), (1.5 * s, 1.5 * s, H * .14), 'Sandstone'); (ring(m.at(0, -s, 0), 2, 3, 'pointed', .4, .2, 'Trim'), m.box((0, -.02, 1.4), (2, .05, 2.8), 'Dark', None, 'Y'), m.__exit__()); [R.lathe((x, y, z), [(r, 0), (r * .95, r * .3), (r * .75, r * .9), (r * .4, r * 1.35), (r * .28, r * 1.4), (r * .1, r * 2.2), (0, r * 2.9)], 'Sandstone', 14) for x, y, z, r in [(0, 0, H * .39, s * .62)] + [(i * s * .8, j * s * .8, H * .26, s * .17) for i in (-1, 1) for j in (-1, 1)] + [(i * s * .58, j * s * .58, H * .39, s * .13) for i in (-1, 1) for j in (-1, 1)]]; b.zr = H; b.meta.update(height=H * .26, inner=[-1, -s + 1, 1, 1], ridge=H); doors(b, 0, 2, 3, -s)


def pagoda(b):
    g = b.k.get; W = g('wall'); n = g('tiers', 7); H = g('h', 30); sd = g('sides', 8); ev = g('eaves', 0); w = min(b.w, b.d) / 2; m = b.lv(0); R = b.roof; h = (H - 4) / n; r0 = w * (.72 if ev else .8); z = .8; rot = (math.pi / 4 if sd == 4 else math.pi / 8); rb = max(w, r0 / math.cos(math.pi / sd) + .55); m.at(0, 0, 0, rot); m.lathe((0, 0, 0), [(rb, 0), (rb, .8), (0, .8)], 'Granite', sd, flat=True, sharp=2); m.__exit__(); rm = g('roofm', 'TileGrey' if not g('glazed') else 'TileGreen'); k = 1 / math.cos(math.pi / sd)
    for t in range(n):
        r = r0 * (1 - .42 * t / n) * k; q = r0 * (1 - .42 * (t + 1) / n) * k; M = m if t == 0 else R; hh = h * (.62 if ev else .80); q = .06 if t == n - 1 else q
        with M.at(0, 0, 0, rot):
            M.lathe((0, 0, z), [(r, 0), (r * .985, hh)], W, sd, flat=True); t == 0 and __import__('west').hollow(M, r - .4, z + .03, z + hh - .1, W, sd, flat=True); e = r * (1.62 if ev == 2 else 1.38 if ev else 1.14)
            if ev == 2: M.lathe((0, 0, z + hh), [(r, 0), (e, -.1), (e, .05), (r * 1.1, h * .22), (q * .98, h * .38)], rm, sd, flat=True, sharp=2)
            elif ev: M.lathe((0, 0, z + hh), [(r, 0), (e, -.05), (e * 1.02, .12), (r * 1.12, h * .18), (q, h * .38)], rm, sd, flat=True, sharp=2); 
            else: M.lathe((0, 0, z + hh), [(r, 0), (e, min(.15, h * .07)), (e, min(.3, h * .13)), (q, h * .2)], W, sd, flat=True, sharp=2)
        for i in range(sd if ev != 2 else 4):
            a = TAU * i / sd; ap = r / k
            with M.at(0, 0, 0, a):
                M.box((0, -ap - .01, z + hh * .45), (ap * (.32 if sd == 8 else .5), .05, hh * .62), 'Dark' if (i + t) % 2 == 0 else ('Lacquer' if ev else 'Trim'), None, 'Y')
                if ev == 1 and t: M.box((0, -ap - .16, z + .04), (ap * .86, .36, .08), 'Lacquer'); M.box((0, -ap - .3, z + .5), (ap * .86, .06, .06), 'Lacquer'); [M.box((i_ * ap * .4, -ap - .3, z + .28), (.06, .06, .42), 'Lacquer', None, 'zZ') for i_ in (-1, 0, 1)]
        z += h
    R.lathe((0, 0, z), [(.5, 0), (.6, .3), (.2, .5), (.35, .9), (.15, 1.2), (.32, 1.6), (.12, 1.9), (.25, 2.3), (0, 4.0)], 'Gold' if ev else W, 8); b.zr = z + 4; b.meta.update(height=h, inner=[-r0 * .5, -r0 * .5, r0 * .5, r0 * .5], levels=[.8], ridge=round(z + 4, 2), raised=.8); doors(b, 0, 1.1, 2.0, -r0)
    platform_steps(m, 1.6, -rb * math.cos(math.pi / sd), .8, 'Granite')


# ============================================================================ India
def curvi(R, x, y, z, s, h, mt, seg=4, n=9, bulge=.14):
    """A tower of the northern kind: square, ribbed, curving in to its disc."""
    P = []
    for i in range(n): t = i / n; q = s * (1 - t ** 2.1 * .78) * math.sqrt(2); P += [(q, h * t), (q * 1.0, h * (t + .7 / n)), (q * .93, h * (t + .78 / n))]
    P.append((s * .3, h * .985)); (R.lathe((x, y, z) if False else (0, 0, z), P, mt, 16, flute=lambda a: (1 / max(abs(math.cos(a)), abs(math.sin(a)))) / math.sqrt(2) * (1 + .05 * (abs(math.sin(2 * a)) < .35)) if True else 1), R.__exit__()) if R.at(x, y, 0) else None
    R.lathe((x, y, z + h * .97), [(s * .26, 0), (s * .44, .10 * s), (s * .47, .22 * s), (s * .24, .34 * s), (s * .13, .4 * s), (s * .20, .56 * s), (0, .9 * s)], mt, 12, flute=lambda a: 1 + .04 * math.cos(a * 12))
    return z + h + s


def shikhara(b):
    g = b.k.get; W = g('wall'); H = g('h', 10); w, d = b.w, b.d; m = b.lv(0); R = b.roof; bs = 1.0; m.box((0, 0, bs / 2 - .1), (w, d, bs + .2), W, None, 'z'); [m.box((0, 0, bs * q), (w + .2, d + .2, .14), W) for q in (.3, .75)]; s = w * .33; y = d / 2 - s - .4; h0 = H * .22; box4(m, -s, y - s, s, y + s, bs, bs + h0 + .4, W, .5, {'f': [(s, .02, .9, 1.9, '')]}, None, {'f': [(s, .02, lambda q: ring(q, .9, 1.9, '', .2, .1, 'Trim'))]}, 'Slab'); [m.box((i * s, y, bs + h0 * .5), (.3, s * 1.2, h0), W) for i in (-1, 1)]; zz = curvi(R, 0, y, bs + h0 + .3, s * 1.06, H - h0 - bs, W); [curvi(R, i * s * .75, y - s * .75 * 0, bs + h0 + .3, s * .42, (H - h0 - bs) * .5, W, n=5) for i in (-1, 1)] if w > 10 else None; mh = h0 * .95 + .3; y0 = -d / 2 + .6; y1 = y - s; pw = w * .36; nx, ny = (4, max(2, int((y1 - y0) / 2.2))) if w > 9 else (2, 2)
    [m.box((-pw + 2 * pw * i / (nx - 1), y0 + (y1 - y0 - .3) * j / ny, bs + mh / 2), (.34, .34, mh), W) for i in range(nx) for j in range(ny + 1)]; m.box((0, (y0 + y1) / 2, bs + mh + .12), (2 * pw + .8, y1 - y0 + .6, .28), W)
    if g('porch') == 'dome': dome(R, 0, (y0 + y1) / 2, bs + mh + .2, pw * .72, W, pw * .55, seg=14, finial='')
    else: hip(R, -pw - .2, y0 - .2, pw + .2, y1, bs + mh + .2, .55, .1, W)
    platform_steps(m, 1.8, -d / 2, bs, W); q = s * .22; R.cyl((q, y + q, zz - s * 1.02), (q, y + q, zz + 1.2), .04, .03, 'Wood', 4); R.poly([(q, y + q, zz + 1.1), (q, y + q, zz + .5), (q + 1.1, y + q, zz + .8)], 'Red', None, None, True); b.zr = zz; b.meta.update(height=bs + h0, inner=[-s + .5, y - s + .5, s - .5, y + s - .5], levels=[bs + .05], ridge=round(zz, 2), raised=bs); doors(b, 0, .9, 1.9, y - s)


def gopuram(R, m, x, y, w, d, H, base='Granite', gate=True, rz=0):
    """The towered gateway of the south: a stone gate, storey over storey of plaster above, a barrel roof with its row of finials."""
    h0 = H * .28; cols = ['Ochre', 'Limewash', 'PinkWash', 'Limewash', 'BlueWash', 'Limewash']
    for M in (m, R): M.at(x, y, 0, rz)
    if gate: [m.box((i * (w * .29 + .3), 0, h0 / 2), (w * .42 - .6, d, h0), base, None, 'z') for i in (-1, 1)]; m.box((0, 0, h0 * .87), (w * .3, d, h0 * .26), base); [m.box((i * (w * .08 + .22), -d * .5 + .75 + w * .045, h0 * .37), (.12, w * .09, h0 * .74), 'Door') for i in (-1, 1)]          # (Stage 2.65: its leaves stand open)
    else: m.box((0, 0, h0 / 2), (w, d, h0), base, None, 'z')
    n = max(3, int((H - h0) / 2.3)); z = h0; hh = (H * .86 - h0) / n
    for t in range(n):
        q = 1 - .52 * (t / n); W_, D_ = w * q * .94, d * q * .92; R.box((0, 0, z + hh * .42), (W_, D_, hh * .84), 'Limewash' if t % 2 else 'Ochre', None, 'zZ'); R.box((0, 0, z + hh * .9), (W_ + .5, D_ + .5, hh * .2), cols[(t + 1) % 6]); k = max(3, int(W_ / 1.3))
        for s in (-1, 1): [R.lathe((-W_ / 2 + W_ * (i + .5) / k, s * D_ / 2, z + hh * .1), [(.26, 0), (.3, hh * .3), (.18, hh * .55), (0, hh * .75)], cols[(i + t) % 6], 6) for i in range(k) if i != k // 2 or t == n]; R.box((0, s * D_ / 2, z + hh * .4), (W_ * .16, .16, hh * .6), 'Dark')
        z += hh
    W_, D_ = w * .46, d * .46; r = D_ * .62; R.cyl((-W_ / 2, 0, z), (W_ / 2, 0, z), r, r, 'Ochre', 14); [R.torus((s * W_ / 2, 0, z), r * .9, .12, 'Gold', 12, 4, up='x') for s in (-1, 1)]; [R.lathe((-W_ * .4 + W_ * .8 * i / 4, 0, z + r - .05), [(.1, 0), (.17, .2), (.05, .4), (0, .8)], 'Gold', 6) for i in range(5)]
    for M in (m, R): M.__exit__()
    return z + r + .8


def gopura(b):
    """A temple of the Tamil country: its gate tower, its pillared halls and its shrine within the wall."""
    g = b.k.get; w, d = b.w, b.d; H = g('h', 15); m = b.lv(0); R = b.roof
    if not g('court') or g('small'):
        s = w * .36; y = d / 2 - s - .4; m.box((0, 0, .4), (w, d, .8), 'Granite', None, 'z'); platform_steps(m, 1.6, -d / 2, .8, 'Granite'); h0 = 2.7; box4(m, -s, y - s, s, y + s, .8, .8 + h0, 'Granite', .45, {'f': [(s, .02, .9, 1.9, '')]}, None, {'f': [(s, .02, lambda q: ring(q, .9, 1.9, '', .2, .1, 'Trim'))]}, 'Slab'); z = .8 + h0; n = 2 if H < 8 else 3
        for t in range(n): q = s * (1 - .24 * t); hh = (H - z - s * .9) / (n - t) if t == n - 1 else (H - 3.5 - s) / n; R.box((0, y, z + .12), (2 * q + .5, 2 * q + .5, .24), 'Limewash'); R.box((0, y, z + hh / 2), (1.8 * q, 1.8 * q, hh), 'Ochre' if t % 2 == 0 else 'Limewash', None, 'z'); [R.lathe((i * q * .8, y + j * q * .8, z + .2), [(.26, 0), (.3, .4), (.15, .75), (0, 1.0)], 'PinkWash', 6) for i in (-1, 0, 1) for j in (-1, 0, 1) if i or j]; z += hh
        zz = dome(R, 0, y, z, s * .5, 'Limewash', s * .95, seg=8, bulb=.1); ph = 2.5; y0 = -d / 2 + .5; [m.box((i * w * .36, yy, .8 + ph / 2), (.32, .32, ph), 'Granite') for i in (-1, 1) for yy in (y0, (y0 + y - s) / 2)]; m.box((0, (y0 + y - s) / 2, .8 + ph + .12), (w * .92, y - s - y0 + .8, .26), 'Granite'); b.zr = zz; b.meta.update(height=.8 + h0, inner=[-s + .45, y - s + .45, s - .45, y + s - .45], levels=[.85], ridge=round(zz, 2), raised=.8); doors(b, 0, .9, 1.9, y - s); return
    yard_wall(m, w - .4, d - 3.4, 3.6, 'Granite', w * .34, None, .6)
    for i in range(int(d / 2.6)): [m.box((s * (w / 2 - .5), -d / 2 + 3 + i * 2.6, 3.7), (.7, 1.3, .3), 'RedWash' if i % 2 else 'Limewash') for s in (-1, 1)]
    m.box((0, 0, .03), (w - 1.6, d - 4.6, .06), 'Slab', None, 'z'); m.box((0, -d / 2 + 3.3, .02), (w * .30, 6.5, .06), 'Slab', None, 'z'); zz = gopuram(R, m, 0, -d / 2 + 3.2, w * .40, 6.0, H); gopuram(R, m, 0, d / 2 - 2.6, w * .3, 4.4, H * .62, gate=False)
    # pillared hall, then the shrine with its tower
    hy0, hy1, hw = -d / 2 + 10.0, d * .06, w * .27; m.box((0, (hy0 + hy1) / 2, .45), (2 * hw + 1, hy1 - hy0 + 1, .9), 'Granite', None, 'z'); nx, ny = 6, max(3, int((hy1 - hy0) / 2.6)); [m.box((-hw + 2 * hw * i / (nx - 1), hy0 + (hy1 - hy0) * j / ny, .9 + 1.7), (.4, .4, 3.4), 'Granite') for i in range(nx) for j in range(ny + 1)]; m.box((0, (hy0 + hy1) / 2, 4.42), (2 * hw + 1.4, hy1 - hy0 + 1.4, .3), 'Granite'); [R.box((0, y, 4.8), (2 * hw + 1.4, .3, .6), 'Limewash') for y in (hy0 - .5, hy1 + .5)]; platform_steps(m, 2.4, hy0 - .5, .9, 'Granite'); R.lathe((0, hy0 - 2.2, 0), [(.35, 0), (.35, .6), (.12, .6), (.1, 7.5), (.3, 7.6), (0, 8.2)], 'Gold', 8)
    s = 3.4; y = hy1 + s + .6; box4(m, -s, y - s, s, y + s, 0, 4.4, 'Granite', .6, {'f': [(s, .9, 1.2, 2.2, '')]}); z = 4.4
    for t in range(3): q = s * (1 - .22 * t); R.box((0, y, z + .15), (2 * q + .6, 2 * q + .6, .3), 'Limewash'); R.box((0, y, z + .95), (1.8 * q, 1.8 * q, 1.6), ('Ochre', 'Limewash', 'PinkWash')[t], None, 'z'); [R.lathe((i * q * .82, y + j * q * .82, z + .3), [(.4, 0), (.46, .6), (.22, 1.1), (0, 1.5)], 'Ochre' if t % 2 else 'BlueWash', 6) for i in (-1, 0, 1) for j in (-1, 0, 1) if i or j]; z += 1.75
    dome(R, 0, y, z, s * .5, 'Gold', s * .6, seg=8, bulb=.1); m.box((w * .3, d * .3, .02), (w * .2, d * .16, .06), 'Teal') if False else None; b.zr = zz; b.meta.update(height=4.4, inner=[-hw, hy0, hw, hy1], levels=[.92], type='court', ridge=round(zz, 2), open=1); b.meta['doors'] = [{'x': -w * .06, 'w': w * .12, 'h': H * .2, 'dir': 1}]; b.meta['door'] = [0, w * .12, H * .2]; b.meta['front'] = -d / 2; b.meta['sill'] = .06


def deul(b):
    """A temple of Orissa: the tall curving tower, and the stepped pyramid of the hall before it."""
    g = b.k.get; w, d = b.w, b.d; H = g('h', 20); m = b.lv(0); R = b.roof; ct = g('court'); W = 'Sandstone'; s = (w * .20) if ct else w * .36; y = d / 2 - s - (5 if ct else .4); z0 = .0
    if ct: yard_wall(m, w - .4, d - .4, 3.2, 'Laterite', 5, None, .7); m.box((0, 0, .03), (w - 2, d - 2, .06), 'Slab', None, 'z'); [m.box((i * 3.6, -d / 2 + 1, 2.6), (2.2, 3.4, 5.2), W, None, 'z') for i in (-1, 1)]; m.box((0, -d / 2 + 1, 5.4), (9.4, 3.8, .5), W); [R.box((0, -d / 2 + 1, 5.9 + i * .5), (8.4 - i * 1.5, 3.4 - i * .7, .54), W) for i in range(4)]; z0 = .5; m.box((0, y - s * 1.6, .25), (2 * s + 4, s * 6.2, .5), W, None, 'z'); platform_steps(m, 3.0, y - s * 4.7, .5, W, 3)
    h0 = max(2.7, H * .16); box4(m, -s, y - s, s, y + s, z0, z0 + h0, W, .6, {'f': [(s, .02, 1.0, min(2.1, h0 - .4), '')]}, None, {}, 'Slab'); [m.box((i * s * .98, y, z0 + h0 / 2), (.5, s * .7, h0), W) for i in (-1, 1)]; zz = curvi(R, 0, y, z0 + h0, s * 1.02, H - h0 - s, W, n=12); a = s * 1.12; yj = y - s - a; hj = h0 * .9; box4(m, -a, yj - a, a, yj + a, z0, z0 + hj, W, .5, {'f': [(a, .02, 1.3, min(2.2, hj - .3), '')], 'l': [(a, hj * .3, 1.0, hj * .4, '')], 'r': [(a, hj * .3, 1.0, hj * .4, '')], 'b': [(a, .02, 1.0, min(2.1, hj - .4), '')]}, None, {}, 'Slab'); z = z0 + hj; nn = 9
    for i in range(nn): q = a * (1.08 - i / nn * .82); sh = H * .30 / nn; R.box((0, yj, z + sh * .3), (2 * q, 2 * q, sh * .6), W); R.box((0, yj, z + sh * .8), (2 * (q - a * .82 / nn) - .4, 2 * (q - a * .82 / nn) - .4, sh * .44), W, None, 'zZ'); z += sh
    R.lathe((0, yj, z), [(a * .3, 0), (a * .36, .3), (a * .3, .7), (a * .1, .8), (0, 1.8)], W, 12)
    if ct: hl = (yj - a) - (-d / 2 + 7); yy = yj - a - hl / 2; [m.box((i * a * .8, yy - hl / 2 + .6 + (hl - 1) * j / 3, z0 + 1.7), (.5, .5, 3.4), W) for i in (-1, -.33, .33, 1) for j in range(4)]; m.box((0, yy, z0 + 3.55), (2 * a + .4, hl, .35), W); [R.box((0, yy, z0 + 3.9 + i * .4), (2 * a - i * 1.2, hl - i * 1.2, .44), W) for i in range(4)]
    b.zr = zz; b.meta.update(height=z0 + h0, inner=[-a + .5, yj - a + .5, a - .5, yj + a - .5], levels=[z0 + .05], ridge=round(zz, 2), type='court' if ct else 'house'); doors(b, 0, 1.3, 2.1, yj - a if not ct else -d / 2)
    if ct: b.meta['sill'] = .06


def kerala(b):
    """A temple of Malabar: the round shrine under its cone, the low galleries round it."""
    g = b.k.get; w, d = b.w, b.d; m = b.lv(0); R = b.roof; rm = 'RoofTile'
    if g('small'): s = min(w, d) / 2 - .8; m.box((0, 0, .4), (2 * s + .8, 2 * s + .8, .8), 'Laterite', None, 'z'); box4(m, -s, -s, s, s, .8, 3.0, 'Limewash', .3, {'f': [(s, .02, .9, 1.7, '')]}, None, {'f': [(s, .02, lambda q: ring(q, .9, 1.7, '', .15, .06, 'Carved'))]}, 'Slab'); zz = hip(R, -s, -s, s, s, 3.0, 1.0, .7, 'Shingle')[0]; R.lathe((0, 0, zz), [(.12, 0), (.18, .2), (.05, .4), (0, .8)], 'Gold', 6); platform_steps(m, 1.0, -s - .4, .8, 'Laterite'); b.zr = zz; b.meta.update(height=3, inner=[-s + .3] * 2 + [s - .3] * 2, levels=[.85], ridge=zz, raised=.8); doors(b, 0, .9, 1.7, -s); return
    r = 3.4; hw, hd = w / 2 - .4, d / 2 - 4.0; cy = 3.2
    for q in ((-hw, -hd + cy - 1, hw, -hd + cy + r - 1), (-hw, hd + cy - r - .4, hw, hd + cy - .4), (-hw, -hd + cy + r - 1, -hw + r, hd + cy - r - .4), (hw - r, -hd + cy + r - 1, hw, hd + cy - r - .4)): m.box(((q[0] + q[2]) / 2, (q[1] + q[3]) / 2, .3), (q[2] - q[0], q[3] - q[1], .6), 'Laterite', None, 'z')
    yy0 = -hd + cy - 1
    for ax, ay, L, rz in ((-hw, yy0, 2 * hw, 0), (hw, yy0, 2 * hd + .6, math.pi / 2), (hw, yy0 + 2 * hd + .6, 2 * hw, math.pi), (-hw, yy0 + 2 * hd + .6, 2 * hd + .6, -math.pi / 2)):
        with m.at(ax, ay, 0, rz): wall(m, L, .6, 3.0, .35, 'Limewash', 'Limewash', [(L / 2, .6, 1.6, 2.0, '')] if rz == 0 else []); m.quad((.2, -.02, 1.0), (L - .2, -.02, 1.0), (L - .2, -.02, 2.7), (.2, -.02, 2.7), 'CarvedTeak') if rz else [m.quad((a, -.02, 1.0), (c, -.02, 1.0), (c, -.02, 2.7), (a, -.02, 2.7), 'CarvedTeak') for a, c in ((.2, L / 2 - 1), (L / 2 + 1, L - .2))]
    y1 = yy0 + 2 * hd + .6; [gable(R, *q, 3.0, .8, .5, rm, 'CarvedTeak', a) for q, a in (((-hw, yy0, hw, yy0 + r), 'x'), ((-hw, y1 - r, hw, y1), 'x'), ((-hw, yy0 + r, -hw + r, y1 - r), 'y'), ((hw - r, yy0 + r, hw, y1 - r), 'y'))]; [posts(m, [x + i * 1.0 for i in range(int(L / 1.0))], y, .6, 2.9, 'Wood', .12) for x, y, L in ((-hw + r, yy0 + r - .1, 2 * hw - 2 * r), (-hw + r, y1 - r + .1, 2 * hw - 2 * r))]
    m.box((0, (yy0 + y1) / 2, .025), (2 * (hw - r) + .1, y1 - yy0 - 2 * r + .1, .05), 'Slab', None, 'z'); __import__('build').RAMPS.append([0, .85, round(yy0 + r - .1, 3), .6, round(yy0 + r + 1.3, 3), .06])          # (its yard, paved; and down into it)
    platform_steps(m, 1.8, yy0, .6, 'Laterite'); [m.box((0, yy0 + r + .15 + i * .3, h_ / 2), (1.8, .31, h_), 'Laterite', None, 'z') for i, h_ in enumerate((.45, .3, .15))]; b.meta['sill'] = .62
    yc = (yy0 + y1) / 2 + .6; rr = min(4.0, hw - r - 1.6); m.lathe((0, yc, 0), [(rr + .5, 0), (rr + .5, .8), (rr, .8), (rr, 2.69 + (rr * 1.5 + .5) / (rr + 1.0))], 'Laterite', 18, sharp=2); m.lathe((0, yc, .9), [(rr + .02, 0), (rr + .02, 2.2)], 'CarvedTeak', 18); zz = 3.3 + rr * 1.5; R.lathe((0, yc, 3.2), [(rr + 1.0, -.5), (0, rr * 1.5)], 'Shingle', 18); R.lathe((0, yc, zz - .1), [(.15, 0), (.24, .25), (.06, .5), (0, 1.0)], 'Gold', 6); m.box((0, yc - rr - .02, 1.75), (1.0, .2, 1.9), 'Door'); m.box((0, yc - rr - .5, .4), (1.2, 1.0, .8), 'Laterite'); gable(R, -2.6, -d / 2 + .6, 2.6, yy0 + .2, 3.4, 1.0, .5, rm, 'CarvedTeak', 'y'); posts(m, [-2.4, -.9, .9, 2.4], -d / 2 + .8, 0, 3.4, 'Wood', .22); R.lathe((0, yc - rr - 3.0 if yc - rr - 3 > yy0 + r else yy0 - 1.2, 0), [(.3, 0), (.3, .5), (.09, .5), (.08, 8), (.22, 8.1), (0, 8.7)], 'Gold', 7) if False else None; b.zr = zz; b.meta.update(height=3, inner=[-hw + r, yy0 + r, hw - r, y1 - r], levels=[.05], type='court', open=1, ridge=zz); doors(b, 0, 1.6, 2.0, yy0)


def mandapa(b):
    g = b.k.get; w, d = b.w, b.d; h = g('h', 3.6); m = b.lv(0); W = 'Granite'; m.box((0, 0, .35), (w, d, .7), W, None, 'z'); platform_steps(m, 2.2, -d / 2, .7, W); nx, ny = max(3, int(w / 2.7)) | 1, max(2, int(d / 2.7)); x0, y0 = -w / 2 + .5, -d / 2 + .5; [(m.box((x0 + (w - 1) * i / nx, y0 + (d - 1) * j / ny, .7 + h / 2), (.36, .36, h), W), m.box((x0 + (w - 1) * i / nx, y0 + (d - 1) * j / ny, .7 + h - .2), (.8, .8, .2), W)) for i in range(nx + 1) for j in range(ny + 1) if not (g('rooms') and j == ny)]; b.roof.box((0, 0, .7 + h + .14), (w + .6, d + .6, .28), W); [b.roof.box((0, y, .7 + h + .55), (w, .3, .6), 'Limewash') for y in (-d / 2 + .1, d / 2 - .1)]; [b.roof.box((x, 0, .7 + h + .55), (.3, d, .6), 'Limewash') for x in (-w / 2 + .1, w / 2 - .1)]
    with m.at(w / 2 - .3, d / 2 - .2, 0, math.pi): wall(m, w - .6, .7, .7 + h, .3, 'Limewash', 'Limewash', ends=True)
    if g('rooms'): n = 3; yy = d / 2 - 3.4; (wall(m.at(-w / 2 + .3, yy, 0), w - .6, .7, .7 + h, .25, 'Limewash', 'Limewash', [((w - .6) * (i + .5) / n, .7, 1.0, 2.0, '') for i in range(n)], ends=True), m.__exit__()); [m.box((-w / 2 + .3 + (w - .6) * i / n, yy + 1.6, .7 + h / 2), (.25, 3.0, h), 'Limewash') for i in range(n + 1)]
    b.zr = 1.6 + h; b.meta.update(height=.7 + h, inner=[x0, y0, -x0, -y0], levels=[.72], open=1, ridge=b.zr, raised=.7); doors(b, 0, w / nx, h, y0)


def stepwell(b):
    w, d = b.w, b.d; m = b.lv(0); W = 'Sandstone'
    for i in range(4): e = i * .5; m.box((0, 0, .15 - i * .0), (w - .2, d - .2, .3), W, None, 'z') if i == 0 else None
    n = 12; dp = 3.4; [m.box((s * (w / 2 - .5), 0, .5), (1.0, d, 1.0), W, None, 'z') for s in (-1, 1)]; m.box((0, d / 2 - .5, .5), (w - 2, 1, 1), W, None, 'z'); m.box((0, 0, .31), (w - 2, d - 1.2, .02), 'Dark'); [m.box((0, -d / 2 + .5 + i * .42, .32 - 0 + .28 * (1 - i / 6)), (w - 2, .42, .1), W) for i in range(6)]; m.box((0, d * .12, .33), (w - 2.4, d * .5, .02), 'Teal')
    for y in (-d * .12, d * .2): [m.box((i * (w / 2 - 1.2), y, 1.6), (.35, .35, 2.6), W) for i in (-1, -.35, .35, 1)]; m.box((0, y, 2.95), (w - 1.6, 1.6, .26), W); X.chhatri(b.roof, 0, y, 3.0, 1.0, W)
    b.zr = 6; b.meta.update(height=3, inner=[-w / 2 + 1, -d / 2, w / 2 - 1, d / 2 - 1], open=1, ridge=6); doors(b, 0, w - 2, 2)


# ============================================================================ the south-east, and Japan's shrines
def brick_tower(b, W, H, style):
    w, d = b.w, b.d; m = b.lv(0); R = b.roof; s = w * .34; y = d / 2 - s - 1.0; bs = 1.2; m.box((0, 0, bs / 2 - .1), (w, d, bs + .2), W, None, 'z'); platform_steps(m, 1.6, -d / 2, bs, W, None, .22); h0 = H * .34; box4(m, -s, y - s, s, y + s, bs, bs + h0, W, .7, {'f': [(s, .02, .9, 2.0, 'corbel')]}, W, {}, 'Slab'); [m.box((i * s * .72, y, bs + h0 / 2), (.3, 2 * s + .3, h0), W) for i in (-1, 1)]; [m.box((0, y + j * s * .72, bs + h0 / 2), (2 * s + .3, .3, h0), W) for j in (-1, 1)]; [m.box((0, y, bs + h0 * q), (2 * s + e, 2 * s + e, .22), W) for q, e in ((.06, .5), (.92, .4), (1.0, .7))]; z = bs + h0; n = 3 if style == 'kalan' else 4; H2 = H - z
    for t in range(n):
        q = s * (1 - .27 * t) * (.92 if style == 'kalan' else 1.0); hh = H2 * (.27 if style == 'kalan' else .19); R.box((0, y, z + hh * .4), (1.8 * q, 1.8 * q, hh * .8), W, None, 'z'); [R.box((0, y, z + hh * (.85 + .1 * i)), (1.8 * q + .2 + .2 * i, 1.8 * q + .2 + .2 * i, hh * .1), W) for i in (0, 1)]; [R.box((i * q * .92 * (j == 0), y + j * q * .92 * (i == 0) if i == 0 else y, z + hh * .36), (q * .5 if i == 0 else .14, .14 if i == 0 else q * .5, hh * .5), 'Dark') for i, j in ((0, -1), (0, 1), (1, 0), (-1, 0))]; [R.lathe((i * q * .85, y + j * q * .85, z + hh), [(.24, 0), (.18, .3), (0, .9)], W, 4) for i in (-1, 1) for j in (-1, 1)]; z += hh
    R.lathe((0, y, z), [(s * .15, 0), (s * .42, 0), (s * .3, .5), (s * .2, 1.0), (0, max(1.0, H - z))], W, 4 if style == 'kalan' else 8, flat=True); (m.box((0, y - s - .5, bs + 1.3), (1.8, 1.0, 2.6), W, None, 'z'), m.box((0, y - s - 1.01, bs + 1.0), (.9, .05, 2.0), 'Dark', None, 'Y'), gable(R, -.9, y - s - 1.0, .9, y - s + .1, bs + 2.6, 1.3, .1, W, W, 'y')); b.zr = H; b.meta.update(height=bs + h0, inner=[-s + .7, y - s + .7, s - .7, y + s - .7], levels=[bs + .05], ridge=H, raised=bs); doors(b, 0, .9, 2.0, y - s - 1)
def kalan(b): brick_tower(b, 'Brick', b.k.get('h', 16), 'kalan')
def candi(b): brick_tower(b, 'Brick', b.k.get('h', 13), 'candi')


def bentar(b):
    """The split gate: one tower cut down the middle."""
    w = b.w; H = b.k.get('h', 6); m = b.lv(0); n = 7
    for s in (-1, 1):
        for i in range(n): t = i / n; a = (w / 2 - .9) * (1 - t * .86); m.box((s * (.9 + a / 2), 0, H * (t + .5 / n)), (a, b.d * .5 * (1 - t * .6), H / n), 'Brick', None, 'z'); m.box((s * (.9 + a / 2 + .05), 0, H * (t + .96 / n)), (a + .1, b.d * .5 * (1 - t * .6) + .2, H / n * .16), 'Trim')
    b.zr = H; b.meta.update(height=H, open=1, through=1, inner=[-.9, -b.d / 2, .9, b.d / 2], type='gate', ridge=H); doors(b, 0, 1.8, H * .7)


def meru(b, x, y, s, n, z=0): 
    m = b.lv(0); R = b.roof; m.box((x, y, z + .6), (2 * s + .8, 2 * s + .8, 1.2), 'Brick', None, 'z'); m.box((x, y, z + 2.0), (1.5 * s, 1.5 * s, 1.7), 'CarvedTeak'); zz = z + 2.8; q = s
    for t in range(n): zz2, R_ = hip(R, x - q, y - q, x + q, y + q, zz, 1.15, .42, 'GrassThatch', None, 0, 0, .5 if t < n - 1 else 1.0); zz = zz2 + (.12 if t < n - 1 else 0); R.box((x, y, zz + .1 + .3 * q), (q * .9, q * .9, .7 + .6 * q), 'Wood', None, 'zZ') if t < n - 1 else None; zz += .1; q *= .86
    return zz


def pura(b):
    """A Balinese temple: split gate, outer and inner courts, tiered merus."""
    w, d = b.w, b.d; m = b.lv(0); R = b.roof; yard_wall(m, w - .4, d - 1.2, 2.2, 'Brick', 3.6, 'Trim'); m.box((0, 0, .02), (w - 1, d - 2, .04), 'Grass', None, 'z'); y = -d * .06; [m.box((s * (w / 4 + .6), y, 1.1), (w / 2 - 2.2, .4, 2.2), 'Brick', None, 'z') for s in (-1, 1)]
    for yy, H in ((-d / 2 + .7, 6.5),):
        for s in (-1, 1): [m.box((s * (.95 + (1.9 * (1 - i / 7 * .86)) / 2), yy, H * (i + .5) / 7), (1.9 * (1 - i / 7 * .86), 1.5 * (1 - i / 7 * .6), H / 7), 'Brick', None, 'z') for i in range(7)]
    m.box((-1.4, y, 2.2), (1.4, 1.8, 4.4), 'Brick', None, 'z'); m.box((1.4, y, 2.2), (1.4, 1.8, 4.4), 'Brick', None, 'z'); [m.box((0, y, 3.4 + i * .8), (4.2 - i * .75, 1.8 - i * .22, .8), 'Brick') for i in range(5)]; [m.blob((s * 1.6, y - 1.6, .7), (.4, .4, .7), 'Trim', 7, .1) for s in (-1, 1)]; zz = max(meru(b, -w * .24, d * .26, 1.8, 7), meru(b, w * .05, d * .30, 1.6, 5), meru(b, w * .30, d * .27, 1.4, 3))
    for x, yy, a, c in ((w * .3, -d * .28, 5.5, 4.0), (-w * .3, -d * .3, 4.4, 4.4), (-w * .02, d * .1, 3.4, 3.4)): m.box((x, yy, .35), (a, c, .7), 'Brick', None, 'z'); [m.cyl((x + i * (a / 2 - .3), yy + j * (c / 2 - .3), .7), (x + i * (a / 2 - .3), yy + j * (c / 2 - .3), 2.7), .08, .07, 'Wood', 5, False) for i in (-1, 0, 1) for j in (-1, 1)]; hip(R, x - a / 2, yy - c / 2, x + a / 2, yy + c / 2, 2.7, 1.1, .5, 'GrassThatch')
    b.zr = zz; b.meta.update(height=4.4, inner=[-w / 2 + 1, y + 1, w / 2 - 1, d / 2 - 1], type='court', open=1, ridge=round(zz, 2)); doors(b, 0, 1.8, 4); b.meta['sill'] = .06


def pendopo(b):
    """A regent's house: the great open pavilion before, the closed house behind, within one wall."""
    w, d = b.w, b.d; rm = b.k.get('roofm'); m = b.lv(0); R = b.roof; yard_wall(m, w - .3, d - .3, 2.2, 'Brick', 4.0, 'Trim'); m.box((0, 0, .02), (w - 1, d - 1, .04), 'CoralGravel', None, 'z'); a, c = w * .36, d * .22; y = -d * .17; m.box((0, y, .35), (2 * a, 2 * c, .7), 'Brick', None, 'z'); m.box((0, y, .71), (2 * a - .3, 2 * c - .3, .03), 'TileFloor'); [m.box((-a + .3 + (2 * a - .6) * i / 5, y - c + .3 + (2 * c - .6) * j / 4, 2.1), (.2, .2, 2.8), 'WoodDark') for i in range(6) for j in range(5) if i in (0, 5) or j in (0, 4)]; [m.box((i * a * .28, y + j * c * .3, 3.2), (.34, .34, 5.0), 'Carved') for i in (-1, 1) for j in (-1, 1)]; zt, q = hip(R, -a, y - c, a, y + c, 3.5, .40, .9, rm, None, 0, 0, .6); zz, _ = hip(R, q[0], q[1], q[2], q[3], zt - .1, 1.5, .05, rm, .45); platform_steps(m, 3, y - c, .7, 'Brick'); k = dict(fl=1, fh=3.0, wall='CarvedWall', roof='limas', roofm=rm, pitch=.9, eave=.8, win='wood', door='panel', base=('Brick', .7), trim='WoodDark'); platform_steps(m, 3, d / 2 - 9.2, .7, 'Brick'); cluster(b, [('house', 0, d / 2 - 5.2, 0, 0, w * .66, 8.0, k)]); b.zr = zz; b.meta['doors'] = [{'x': -2, 'w': 4, 'h': 2.5, 'dir': 1}]; b.meta['ridge'] = round(zz, 2); b.meta['sill'] = .06


def lumbung(b):
    m = b.lv(0); R = b.roof; w, d = b.w - .9, b.d - .9; [m.cyl((i * w * .36, j * d * .36, 0), (i * w * .36, j * d * .36, 2.0), .1, .09, 'Wood', 6) for i in (-1, 1) for j in (-1, 1)]; [m.lathe((i * w * .36, j * d * .36, 1.75), [(.3, 0), (.3, .06), (0, .06)], 'Wood', 8) for i in (-1, 1) for j in (-1, 1)]; m.box((0, 0, .85), (w * .85, d * .85, .1), 'Boards'); m.box((0, 0, 2.05), (w, d, .16), 'Boards'); P = [(1.0, 0), (1.12, .7), (.92, 1.5), (.5, 2.2), (0, 2.6)]
    for s in (-1, 1): R.grid([[(s * w / 2 * a, y, 2.1 + z) for y in ((-d / 2 - .3, d / 2 + .3) if s > 0 else (d / 2 + .3, -d / 2 - .3))] for a, z in P], 'GrassThatch', lambda j, i: (i * d / 2.2, j * .4), both=True)
    [R.poly([(s * w / 2 * a * .96, y, 2.1 + z * .97) for s, L in ((-1, P), (1, P[::-1])) for a, z in L], 'Weave', None, None, True) for y in (-d / 2 + .1, d / 2 - .1)]; R.box((0, -d / 2 + .06, 3.0), (.7, .08, .8), 'Carved'); b.zr = 4.8; b.meta.update(height=2, inner=[-w * .3, -d * .3, w * .3, d * .3], open=1, ridge=4.8); doors(b, 0, 1, 1.7)


def shrine_jp(b):
    m = b.lv(0); R = b.roof; w, d = b.w, b.d; m.box((0, 0, .2), (w, d, .4), 'Fieldstone', None, 'z'); platform_steps(m, 2.4, -d / 2, .4, 'Fieldstone'); s = w * .27; z = 1.3; y = d * .1; [m.cyl((i * s, y + j * s * .8, .4), (i * s, y + j * s * .8, z + 2.4), .13, .13, 'WoodPale', 7) for i in (-1, 0, 1) for j in (-1, 1) if i or j > 0]; m.box((0, y, z), (2 * s + 1.4, 1.6 * s + 1.4, .12), 'Boards'); box4(m, -s, y - s * .8, s, y + s * .8, z, z + 2.3, 'WoodPale', .12, {'f': [(s, .02, 1.3, 1.9, '')]}, None, {}, 'Floorboards'); [rail(m, a, c, z, .6, 'Lacquer') for a, c in (((-s - .6, y - s * .8 - .6), (-.8, y - s * .8 - .6)), ((.8, y - s * .8 - .6), (s + .6, y - s * .8 - .6)), ((-s - .6, y - s * .8 - .6), (-s - .6, y + s * .8 + .6)), ((s + .6, y - s * .8 - .6), (s + .6, y + s * .8 + .6)))]; B.flight(m, 0, y - s * .8 - .8, z, 5, .26, 1.4, side='WoodPale', foot=.4)
    zr = z + 2.3 + s * .95 * .9; slope(R, (-s - .6, y - s * .8 - 1.9, z + 1.9), (s + .6, y - s * .8 - 1.9, z + 1.9), (s + .6, y, zr), (-s - .6, y, zr), 'CypressBark', .2, .32); slope(R, (s + .6, y + s * .8 + .7, z + 2.1), (-s - .6, y + s * .8 + .7, z + 2.1), (-s - .6, y, zr), (s + .6, y, zr), 'CypressBark', .2, .15); [R.poly([(x, y - s * .8, z + 2.3), (x, y + s * .8, z + 2.3), (x, y, zr - .2)], 'WoodPale', None, None, True) for x in (-s, s)]; R.box((0, y, zr + .1), (2 * s + 1.4, .3, .3), 'WoodDark'); [R.cyl((x, y - .5, zr + .32), (x, y + .5, zr + .32), .13, .1, 'WoodDark', 6) for x in (-s * .7, 0, s * .7)]
    for sg in (-1, 1): [R.box((sg * (s + .5), y + q * .34, zr + .405), (.12, .12, 2.2), 'WoodDark', (q * .6, 0, 0)) for q in (-1, 1)]; m.lathe((sg * w * .4, -d * .4, 0), [(.28, 0), (.12, .2), (.12, .9), (.3, 1.0), (.3, 1.3), (.42, 1.35), (0, 1.75)], 'Granite', 6, flat=True)
    [m.cyl((x, y - s * .8 - 1.7, .4), (x, y - s * .8 - 1.7, z + 1.95), .1, .1, 'WoodPale', 6) for x in (-s, s)]; m.cyl((-s * .7, y - s * .8 - .1, z + 1.75), (s * .7, y - s * .8 - .1, z + 1.75), .09, .09, 'Straw', 6); b.zr = zr + 1; b.meta.update(height=z + 2.3, inner=[-s + .1, y - s * .7, s - .1, y + s * .7], levels=[z + .06], ridge=round(zr + 1, 2), raised=z); doors(b, 0, 1.3, 1.9, y - s * .8)


def torii(b): m = b.lv(0); w = b.w / 2 - .7; h = 4.2; mt = 'Lacquer'; [m.cyl((s * w * 1.05, 0, 0), (s * w * .97, 0, h), .19, .17, mt, 9) for s in (-1, 1)]; [m.cyl((s * w * 1.05, 0, 0), (s * w * 1.05, 0, .35), .26, .25, 'Granite', 9) for s in (-1, 1)]; m.box((0, 0, h * .78), (2 * w + 1.0, .16, .28), mt); m.box((0, 0, h * .89), (.3, .12, .5), mt); n = 6; [m.box((-(w + .95) + (2 * w + 1.9) * (i + .5) / n, 0, h + .12 + .16 * abs((i + .5) / n * 2 - 1) ** 2), ((2 * w + 1.9) / n + .04, .34, .26), mt) for i in range(n)]; [m.box((-(w + 1.0) + (2 * w + 2.0) * (i + .5) / n, 0, h + .32 + .18 * abs((i + .5) / n * 2 - 1) ** 2), ((2 * w + 2.0) / n + .04, .44, .14), 'Black') for i in range(n)]; b.zr = 4.8; b.meta.update(height=h, open=1, through=1, inner=[-w, -.5, w, .5], ridge=4.8); doors(b, 0, 2 * w - .5, h * .7)


def dragonkiln(b):
    """A climbing kiln, chamber above chamber up the slope, under its shed."""
    w, d = b.w, b.d; m = b.lv(0); R = b.roof; n = max(3, int(d / 3)); L = (d - 2.4) / n
    for i in range(n): y = -d / 2 + 1.6 + L * (i + .5); z = i * .42; m.box((0, y, z / 2), (2.8, L, z), 'Soil', None, 'z') if z else None; nn = 8; P = [(-math.cos(math.pi * k / nn) * 1.3, z + math.sin(math.pi * k / nn) * 1.45) for k in range(nn + 1)]; m.grid([[(a, y - L * .48, c) for a, c in P], [(a, y + L * .48, c) for a, c in P]], 'Brick', lambda j, k_: (k_ * .3, j)); m.poly([(a, y - L * .48, c) for a, c in P[::-1]], 'Brick'); m.poly([(a, y + L * .48, c) for a, c in P], 'Brick'); m.box((1.15, y, z + .5), (.5, .6, .8), 'Dark'); R.cyl((0, y, z + 1.4), (0, y, z + 1.6), .14, .12, 'Dark', 6)
    m.box((0, -d / 2 + 1.5, .5), (.8, .3, .8), 'Dark'); y1 = d / 2 - .8; R.box((0, y1, (n * .63 + 2.4) / 2), (1.4, 1.0, n * .63 + 2.4), 'Brick', None, 'z'); zt = n * .42 + 2.6; [m.cyl((s * w * .43, -d / 2 + .5 + (d - 1.6) * i / 3, 0), (s * w * .43, -d / 2 + .5 + (d - 1.6) * i / 3, 2.3 + n * .42 * i / 3), .09, .08, 'Wood', 5, False) for s in (-1, 1) for i in range(4)]
    for s in (-1, 1): p = ((s * w * .5, -d / 2 + .2, 2.1), (s * w * .5, d / 2 - 1.0, 2.1 + n * .42), (0, d / 2 - 1.0, 3.6 + n * .42), (0, -d / 2 + .2, 3.6)); slope(R, *(p if s > 0 else (p[1], p[0], p[3], p[2])), 'Thatch')
    [m.lathe((-w * .32, -d / 2 + .7 + i * .7, 0), [(.16, 0), (.28, .3), (.24, .55), (.14, .66), (.18, .72)], 'Terracotta', 7) for i in range(5)]; b.zr = zt + 2; b.meta.update(height=2.4, inner=[-w * .4, -d / 2, w * .4, d / 2], open=1, ridge=round(zt + 1.6, 2)); doors(b, 0, w * .8, 2)
