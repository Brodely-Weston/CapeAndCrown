"""Stage 2.32: buildings round a court: palaces, inns, kanchas, walled yards."""
import math
from mesh import TAU
from materials import MATS
import build as B, extras as X
from build import wall, ring, pane, bars, window, slope, gable, hip, irimoya, flat, posts, rail, thick, inside, WIN, door


def yard_wall(m, w, d, h, W, gate=2.4, cap=None, T=0.35, gx=0.0, back=True):
    for ax, ay, L, rz in ((-w / 2, -d / 2, w, 0), (w / 2, -d / 2, d, math.pi / 2), (w / 2, d / 2, w, math.pi), (-w / 2, d / 2, d, -math.pi / 2)):
        if rz == math.pi and not back: continue
        side = abs(abs(rz) - math.pi / 2) < .1                                        # (the corners belong to front and back)
        with m.at(ax, ay, 0, rz):
            for a, c in (((0, w / 2 + gx - gate / 2), (w / 2 + gx + gate / 2, w)) if rz == 0 and gate else ((T, L - (T if back else 0)),) if side else ((0, L),)):
                m.box(((a + c) / 2, T / 2, h / 2), (c - a, T, h), W, None, 'z')
                if cap: gable(m, a - 0.05, -0.05, c + 0.05, T + 0.05, h, 0.5, 0.18, cap, W, 'x', verge=0.05) if cap in B.RIDGE else m.box(((a + c) / 2, T / 2, h + 0.06), (c - a - (.16 if side else 0), T + 0.16, 0.12), cap)


def range_(b, x0, y0, x1, y1, z, fl, fh, W, face, first=False, gate=None, W0=None, out=True, roof=True, axis=None, win=None, mid=0.0, bare='', way=False):
    """One wing of a court. face: the side ('f', 'r', 'b', 'l') that looks into the court."""
    g = b.k.get; T = thick(W); win = win or g('win', 'small'); win = None if win == 'none' else win; trim = g('trim', 'Wood'); dk = g('door', 'plain'); ax = 'round' if dk in ('arch', 'studded') else 'ogee' if dk == 'gothic' else ''; fr = g('frame')
    dw, dh = (1.1, min(2.15, fh - 0.4)); fs = g('fstyle', 'upright')
    def spec(k, sd, L):
        q = {'wall': W if k or not W0 else W0, 'inner': inside(W), 'T': T, 'holes': [], 'set': [], 'floor': 'Slab' if k == 0 and W in B.STONE | {'Limewash', 'Ochre', 'PinkWash', 'RedWash'} else 'Earth' if k == 0 and W in ('Mud', 'MudBrick', 'IncaStone', 'RedClay', 'Daub') else 'TileFloor' if k == 0 else 'Floorboards'}
        if not sd: return q
        if fr: q['frame'], q['fstyle'] = fr, fs
        if gate and k == 0 and sd in gate[0]:
            gw, gh, gk = gate[1:]; q['holes'].append((L / 2, 0.0, gw, gh, gk)); q['set'].append((L / 2, 0.0, lambda mm: ring(mm, gw, gh, gk, 0.3, 0.12, 'BlueTile' if gk == 'horseshoe' else 'Trim' if W in B.STONE else trim if trim in MATS else 'Wood')))
        if sd in bare: return q                                                    # (the next wing stands against it)
        court = sd == face; lo = mid if court else 0.0; Lc = L - 2 * lo; n = max(1, int((Lc - 0.8) / (2.6 if court else 3.0))); xs = [lo + Lc * (i + 0.5) / n for i in range(n)]
        for i, x in enumerate(xs):
            if gate and k == 0 and sd in gate[0] and abs(x - L / 2) < gate[1] / 2 + 0.9: continue
            if court and k == 0 and (first or way) and i == min(range(0, n, 2), key=lambda e: abs(xs[e] - L / 2)): q['holes'].append((x, 0.02, dw, dh, ax)); q['set'].append((x, 0.02, lambda mm, a=ax: ring(mm, dw, dh, a, 0.1, 0.04, trim if trim in MATS else 'Wood'))); continue                # (one door of the range with the stairs stands open)
            if court and k == 0 and i % 2 == 0: q['holes'].append((x, 0.02, dw, dh, ax)); q['set'].append((x, 0.02, lambda mm, a=ax: (ring(mm, dw, dh, a, 0.1, 0.04, trim if trim in MATS else 'Wood'), pane(mm, dw, dh, a, T * 0.5, 'Door' if dk not in ('paper', 'panel') else 'Paper'), bars(mm, dw, dh, T * 0.5 - 0.03, 4, 5, 0.03, 'WoodDark') if dk in ('paper', 'panel') else None)))
            elif win and (court or out and sd in 'frbl'):
                if not court and (b.x('corner_towers') or b.x('corner_drums')) and (min(x, L - x) < 5.2 if sd == ('b' if face == 'f' else 'f') else face in 'fb' and (x if (sd == 'r') == (face == 'b') else L - x) < 5.2): continue        # (a corner tower stands there)
                ww, hh, sl, kk = WIN[win]; sl = min(sl, fh - hh - 0.35)
                if sl < 0.2 or ww > Lc / n - 0.3: continue
                if not court and k == 0 and win in ('gothic', 'bifora', 'cross') and False: continue
                q['holes'].append((x, sl, ww, hh, kk)); q['set'].append((x, sl, lambda mm: window(mm, win, T, trim, W)))
        return q
    zt = B.body(b, x0, y0, x1, y1, z, fl, fh, spec, 0, stairs=first and fl > 1, first=first)
    if roof:
        rk = g('roof', 'flat'); rm = g('roofm', 'RoofTile'); pt = g('pitch', 0.5); ev = min(g('eave', 0.4), 0.7); axis = axis or ('x' if x1 - x0 > y1 - y0 else 'y'); R = b.roof
        if rk == 'flat': b.zr = max(getattr(b, 'zr', 0), flat(R, x0, y0, x1, y1, zt, T, W, g('para', 'low'), 'Mud' if W in ('Mud', 'MudBrick', 'IncaStone') else 'Limewash'))
        elif rk in ('irimoya',) and first: b.zr = irimoya(R, x0, y0, x1, y1, zt, pt, ev, rm, 'Limewash', g('curve', 0.2), 0.25, 0.42, axis)
        elif rk in ('hip', 'hipf', 'halfhip', 'irimoya'): b.zr = max(getattr(b, 'zr', 0), hip(R, x0, y0, x1, y1, zt, pt if rk != 'hipf' else 0.5, ev, rm, None, g('curve', 0) or 0)[0])
        else: b.zr = max(getattr(b, 'zr', 0), gable(R, x0, y0, x1, y1, zt, pt, ev, rm, W, axis, g('curve', 0) or 0, verge=0.25, wallT=T))
        if g('gstyle') == 'step' and rk == 'gable' and axis == 'x' and not b.x('corner_towers'):
            for x in (x0, x1): X.stepped(R.at(x, (y0 + y1) / 2, 0, math.pi / 2), y1 - y0, zt, b.zr, 'step', W, 0.35, -0.17); R.__exit__()
        if g('gstyle') == 'horse' and axis == 'x':
            for x in (x0, x1): X.stepped(R.at(x, (y0 + y1) / 2, 0, math.pi / 2), y1 - y0, zt, b.zr, 'horse', 'Limewash', 0.3, -0.15); R.__exit__()
    return zt


def court(b):
    g = b.k.get; w, d = b.w, b.d; c = g('court'); fl = g('fl', 1); fh = g('fh', 2.9); W = g('wall', 'Limewash'); bm, bh = g('base', ('Rubble', 0.3)); m = b.lv(0); x0, x1, y0, y1 = -w / 2 + .1, w / 2 - .1, -d / 2 + .1, d / 2 - .1; lg = g('loggia')
    ver = g('ver')
    if c == 'yard': return walled_yard(b)
    if c == 'deck': return deck(b)
    if g('stilts'): bh = 0.0
    if ver: y0 += ver[0]
    r = max(2.9, min(6.2, min(w, d) * (0.27 if c == 1 or c is True else c))); r = min(r, (min(w, y1 - y0) - 3.0) / 2) if min(w, d) > 9.5 else max(2.6, min(w, d) * 0.33); m.box((0, 0, bh / 2 - .25), (w, d, bh + .5), bm, None, 'z'); gk = g('arch') if g('arch') in B.RISE else 'round' if g('win') not in ('lattice', 'paper', 'shoji', 'none', 'slit', 'wood') or g('door') in ('arch', 'studded') else ''; gk = 'pointed' if g('arch') == 'portal' else 'horseshoe' if g('arch') == 'horseshoe' else gk
    gw = min(3.2, w * 0.2) if w > 16 else 1.5; gh = min(fh - 0.35, gw * 1.35 if gk else 2.4); gh = max(gh, min(2.2, fh - .35)); outw = g('win') if fl > 1 or g('group') else g('win')
    four = w > 2 * r + 2.6 and y1 - y0 > 2 * r + 2.2; md = r if four else 0.0; range_(b, x0, y1 - r, x1, y1, bh, fl, fh, W, 'f', True, mid=md); range_(b, x0, y0, x1, y0 + r, bh, fl, fh, W, 'b', gate=('fb', gw, gh, gk), mid=md)
    if four: [range_(b, *(q), bh, fl, fh, W, f, bare='fb', way=bool(g('ways_in'))) for q, f in (((x0, y0 + r - .02, x0 + r, y1 - r + .02), 'r'), ((x1 - r, y0 + r - .02, x1, y1 - r + .02), 'l'))]
    if g('ways_in'):                                                                   # (Stage 2.64: its other wings are gone into as well: [what one has inside, where along it one comes in, from which side])
        T = thick(W); rooms = [[x0 + T, y0 + T, x1 - T, y0 + r - T, 'gate', 0.0]]
        if four:
            L = y1 - y0 - 2 * r + .04; n = max(1, int((L - .8) / 2.6)); i = min(range(0, n, 2), key=lambda e: abs(L * (e + .5) / n - L / 2)); c = L * (i + .5) / n; ym = (y0 + y1) / 2
            rooms += [[x0 + T, y0 + r + .02, x0 + r - T, y1 - r - .02, 'r', ym + abs(c - L / 2)], [x1 - r + T, y0 + r + .02, x1 - T, y1 - r - .02, 'l', ym + abs(c - L / 2)]]
        L = x1 - x0; Lc = L - 2 * md; n = max(1, int((Lc - .8) / 2.6)); xs = [md + Lc * (i + .5) / n for i in range(n)]; b.meta['way'] = round(x0 + min((xs[i] for i in range(0, n, 2)), key=lambda e: abs(e - L / 2)), 3)            # (and where one comes into the main one)
        b.meta['rooms'] = [[round(v, 3) if not isinstance(v, str) else v for v in q] for q in rooms]
    m.box((0, (y0 + y1) / 2, bh + .01), (w - 2 * r, y1 - y0 - 2 * r, .05), 'Slab' if W in B.STONE | {'Limewash', 'Ochre', 'PinkWash'} else 'Earth', None, 'z'); ix0, ix1, iy0, iy1 = x0 + r, x1 - r, y0 + r, y1 - r
    if lg and ix1 - ix0 > 4:
        a = min(1.8, (ix1 - ix0) * .2); k = gk if gk else '' if g('lintel') else 'round'; mt = W if W not in ('BrickGrey', 'Boards', 'Daub') else 'wood'
        for lv in range(min(fl, 2)):
            zz = bh + lv * fh; mm = b.lv(lv)
            for ax, ay, L, rz in ((ix0, iy1 - a, ix1 - ix0, 0), (ix1, iy0 + a, ix1 - ix0, math.pi), (ix0 + a, iy0 + a, iy1 - iy0 - 2 * a, math.pi / 2), (ix1 - a, iy1 - a, iy1 - iy0 - 2 * a, -math.pi / 2)):
                with mm.at(ax, ay, 0, rz):
                    if L > 1.5: X.arcade(mm, L, 0, zz, fh, W, 'Trim', k if mt != 'wood' else 'wood', 2.8, .32)
            for q in ((ix0, iy0, ix1, iy0 + a), (ix0, iy1 - a, ix1, iy1), (ix0, iy0 + a, ix0 + a, iy1 - a), (ix1 - a, iy0 + a, ix1, iy1 - a)): mm.box(((q[0] + q[2]) / 2, (q[1] + q[3]) / 2, zz + fh - .06), (q[2] - q[0], q[3] - q[1], .14), 'Floorboards')
    if min(ix1 - ix0, iy1 - iy0) > 5.5: X_ = m.lathe((0, (iy0 + iy1) / 2, bh), [(.8, 0), (.8, .55), (.62, .55), (.62, .3), (0, .3)], 'Trim' if W in B.STONE | {'Limewash', 'Ochre', 'PinkWash'} else 'Fieldstone', 8, flat=True, sharp=2)
    with b.door.at(0, y0, bh):
        for sg in (-1, 1): b.door.box((sg * gw * .47, .35 + gw * .24, (gh - (B.RISE.get(gk, 0) * gw)) / 2), (.08, gw * .46, gh - B.RISE.get(gk, 0) * gw), 'Door')
    b.meta['doors'].append({'x': round(-gw / 2, 3), 'w': gw, 'h': gh, 'dir': 1}); b.meta.update(door=[0, gw, gh], type='court', height=round(bh + fl * fh, 2), court=[round(v, 2) for v in (ix0, iy0, ix1, iy1)], front=y0)
    if ver:
        if bh > .28:
            from asia import platform_steps; platform_steps(m, 2.4, -d / 2, bh, bm if bm in B.STONE else 'Slab')
        n = max(3, int(w / 2.4)) | 1; pm = 'WoodDark'; posts(m, [x0 + .15 + (x1 - x0 - .3) * i / n for i in range(n + 1)], -d / 2 + .2, bh, bh + 2.3, pm, .2); slope(b.roof if fl == 1 else b.lv(1), (x0 - .2, -d / 2 - .3, bh + 2.2), (x1 + .2, -d / 2 - .3, bh + 2.2), (x1 + .2, y0 + .05, bh + 2.85), (x0 - .2, y0 + .05, bh + 2.85), g('roofm') if g('roofm') and g('roof') != 'flat' else 'Boards')
    if g('arch') == 'portal': H = bh + fl * fh + 1.6; m.box((0, y0 - .1, H / 2), (5.0, .9, H), W, None, 'z'); (ring(m.at(0, y0 - .55, 0), 2.7, H * .8, 'pointed', .4, .16, 'Trim'), m.box((0, -.01, H * .36), (2.7, .04, H * .68), 'Dark', None, 'Y'), m.box((0, -.06, 1.3), (1.6, .1, 2.6), 'Door'), m.__exit__())
    if g('bay') and fl > 1: [X.bay(b, sx * w * .27, y0, bh + fh, fh, g('bay'), g('trim'), W, w * .6) for sx in (-1, 1)]
    if bh > .9 and not ver: B.RAMPS.append([round(float(v), 3) for v in (0, (gw + .8) / 2, y0 - .3 * max(3, int(round(bh / .2))) - .1, .02, y0 + .06, bh)])          # (Stage 2.74)
    if rise(bh): n_ = max(3, int(round(bh / .2))); [m.box((0, y0 - .3 * (k + 1) + .15, bh * (1 - (k + .5) / n_)), (gw + .8, .32, .14), 'Slab') for k in range(n_)] and [m.box((0, y0 - .3 * (k + 1) + .15, bh * (1 - (k + .5) / n_) / 2), (gw + .78, .3, bh * (1 - (k + .5) / n_)), 'Slab', None, 'zZ') for k in range(n_)]
    if g('gstyle') == 'step' and g('roof') == 'hip': pass
    zt = bh + fl * fh; b.meta['ridge'] = round(b.zr, 2); b.k = dict(b.k); b.k['wall'] = W
    c_ = g('chim')
    X.add(b, x0, y0, x1, y1, bh, zt)


def rise(z): return z > .5


def walled_yard(b):
    """A house in a walled yard behind a gate: the warriors' houses of Japan, the great houses of Ryukyu."""
    g = b.k.get; w, d = b.w, b.d; m = b.lv(0); W = g('ywall', 'Limewash'); rm = g('roofm'); yard_wall(m, w - .3, d - .3, 1.9, W, 2.2, 'TileGrey' if W == 'Limewash' else None); m.box((0, 0, .02), (w - 1, d - 1, .04), 'CoralGravel' if W != 'Limewash' else 'Pebbles', None, 'z'); zg = 2.5; y = -d / 2 + .3; [m.box((s * 1.2, y, zg / 2), (.22, .22, zg), 'WoodDark') for s in (-1, 1)]; m.box((0, y, zg - .1), (3.3, .2, .24), 'WoodDark'); [m.box((s * 1.2, y, zg + .02), (.18, 1.7, .18), 'WoodDark') for s in (-1, 1)]; [m.box((s * 1.2, y, zg + .3), (.16, .16, .5), 'WoodDark') for s in (-1, 1)]; gable(b.roof, -1.7, y - .7, 1.7, y + .7, zg, .5, .35, rm if rm != 'CypressBark' else 'Shingle', 'WoodDark', 'x', .1)
    hw, hd = w * .72, d * .42; k = dict(b.k); k.pop('court'); k.setdefault('ver', (1.4, 1)); sp = dict(b.spec); sp.update(w=hw, d=hd, kw=k); q = B.Building(sp); q.L, q.roof, q.door = b.L, b.roof, b.door; [M.at(-w * .06, d / 2 - hd / 2 - 1.0, 0) for M in (b.lv(0), b.roof, b.door)]; B.house(q); [M.__exit__() for M in (b.lv(0), b.roof, b.door)]; oy = d / 2 - hd / 2 - 1.0; ox = -w * .06; lv = q.meta['levels'][0]; m.at(ox + q.meta['door'][0], oy, 0); __import__('asia').platform_steps(m, 1.8, -hd / 2 - .02, lv - .02, 'Fieldstone'); m.__exit__();          # (Stage 2.73: a step up to its porch)
    sh = lambda v: [round(v[0] + ox, 2), round(v[1] + oy, 2), round(v[2] + ox, 2), round(v[3] + oy, 2)]
    k2 = dict(k); k2.pop('ver', None); k2['roof'] = 'gable'; k2['fl'] = 1; k2.update(x=()); sp2 = dict(b.spec); sp2.update(w=min(5.4, w * .3), d=4.4, kw=k2, name=b.spec['name'] + 's'); q2 = B.Building(sp2); q2.L, q2.roof, q2.door = b.L, b.roof, b.door; [M.at(w / 2 - 2.6, -d * .16, 0, -math.pi / 2) for M in (b.lv(0), b.roof, b.door)]; B.house(q2); [M.__exit__() for M in (b.lv(0), b.roof, b.door)]
    for i, (tx, ty) in enumerate(((-w * .34, -d * .25), (-w * .2, -d * .36))): m.blob((tx, ty, .35), (.7, .5, .4), 'Granite', 7, .25, i); m.cyl((tx + 1.4, ty + .3, 0), (tx + 1.5, ty + .3, 1.4), .1, .07, 'Bark', 6); m.blob((tx + 1.5, ty + .3, 1.7), (.9, .8, .5), 'Leaves', 8, .25, i)
    b.meta.update(q.meta); b.meta['size'] = [w, d]; b.meta['inner'] = sh(q.meta['inner']); b.meta['doors'] = [{'x': -1.0, 'w': 2.0, 'h': 2.4, 'dir': 1}]; b.meta['door'] = [0, 2.0, 2.4]; b.meta['front'] = -d / 2; b.meta['type'] = 'court'; b.meta['stairs'] = []; b.meta['offset'] = [round(ox, 2), round(oy, 2)]; b.zr = q.zr; b.meta['sill'] = .06


def deck(b):
    """Houses of one family round a common deck, as on the Chao Phraya."""
    g = b.k.get; w, d = b.w, b.d; m = b.lv(0); st = g('stilts', 1.9); n = int(w / 3) + 1; [m.cyl((-w / 2 + .3 + (w - .6) * i / (n - 1), -d / 2 + .3 + (d - .6) * j / (n - 1), -.6), (-w / 2 + .3 + (w - .6) * i / (n - 1), -d / 2 + .3 + (d - .6) * j / (n - 1), st), .12, .11, 'WoodDark', 6, False) for i in range(n) for j in range(n)]; m.box((0, 0, st - .1), (w, d, .2), 'Floorboards'); k = dict(b.k); k.pop('court'); k['stilts'] = 0; k['base'] = ('Boards', .3); k['deep'] = .05; zr = 0; meta = None
    for nm, x, y, r, ww, dd in (('a', 0, d / 2 - 3.2, 0, w * .56, 6.0), ('b', -w / 2 + 2.9, -d * .06, math.pi / 2, w * .42, 5.4), ('c', w / 2 - 2.9, -d * .06, -math.pi / 2, w * .42, 5.4)):
        sp = dict(b.spec); sp.update(w=ww, d=dd, kw=k, name=b.spec['name'] + nm); q = B.Building(sp); q.L, q.roof, q.door = b.L, b.roof, b.door; [M.at(x, y, st, r) for M in (b.lv(0), b.roof, b.door)]; B.house(q); [M.__exit__() for M in (b.lv(0), b.roof, b.door)]; zr = max(zr, q.zr + st); meta = meta or q.meta
    rail(m, (-w / 2 + .1, -d / 2 + .1), (-1.0, -d / 2 + .1), st, .85, 'WoodRed'); rail(m, (1.0, -d / 2 + .1), (w / 2 - .1, -d / 2 + .1), st, .85, 'WoodRed'); B.flight(m, 0, -d / 2 - .15, st, 8, .2, 1.6, side='WoodRed'); m.cyl((0, 0, st), (0, 0, st + 2.4), .14, .1, 'Bark', 6); m.blob((0, 0, st + 3.1), (1.6, 1.6, 1.1), 'Leaves', 9, .25, 3)
    b.zr = zr; b.meta.update(height=st + 2.5, inner=[round(meta['inner'][0], 2), round(meta['inner'][1] + d / 2 - 3.2, 2), round(meta['inner'][2], 2), round(meta['inner'][3] + d / 2 - 3.2, 2)], levels=[round(st + .3, 2)], type='court', ridge=round(zr, 2), raised=st); b.meta['doors'].append({'x': -.8, 'w': 1.6, 'h': 2, 'dir': 1}); b.meta['door'] = [0, 1.6, 2]; b.meta['front'] = -d / 2


def cluster(b, parts, name='c'):
    """Other buildings of this kit's making, set about the plot: [(kind, x, y, z, turn, w, d, kw)]."""
    import kinds
    for i, (kind, x, y, z, r, w, d, kw) in enumerate(parts):
        if z > .2: kw = dict(kw, deep=.05)                                         # (its footing does not hang through the deck it stands on)
        q = B.Building({'name': b.spec['name'] + name + str(i), 'group': b.spec['group'], 'w': w, 'd': d, 'kind': kind, 'kw': kw}); q.L, q.roof, q.door = b.L, b.roof, b.door; [M.at(x, y, z, r) for M in (b.lv(0), b.roof, b.door)]; kinds.KINDS[kind](q); [M.__exit__() for M in (b.lv(0), b.roof, b.door)]; b.zr = max(getattr(b, 'zr', 0), getattr(q, 'zr', 3) + z)
        if i == 0: I = q.meta['inner'] or [0] * 4; c, s = math.cos(r), math.sin(r); P = [(x + c * a - s * e, y + s * a + c * e) for a, e in ((I[0], I[1]), (I[2], I[3]))]; b.meta.update(inner=[round(min(P[0][0], P[1][0]), 2), round(min(P[0][1], P[1][1]), 2), round(max(P[0][0], P[1][0]), 2), round(max(P[0][1], P[1][1]), 2)], levels=[round(v + z, 2) for v in q.meta['levels']], height=round(q.meta['height'] + z, 2))
    b.meta.update(type='court', ridge=round(b.zr, 2)); b.meta['doors'] = b.meta['doors'] or [{'x': -1.0, 'w': 2.0, 'h': 2.2, 'dir': 1}]; b.meta['door'] = [0, 2.0, 2.2]; b.meta['front'] = -b.d / 2


def patio(b):
    w, d = b.w, b.d; g = b.k.get; m = b.lv(0); m.box((0, 0, .15), (w - .4, d - .4, .9), 'Rubble' if not g('apse') else 'CoralRag', None, 'z'); m.box((0, 0, .61), (w - .8, d - .8, .04), 'Stucco', None, 'z'); from asia import platform_steps; platform_steps(m, 2.4, -d / 2 + .2, .6, 'Rubble'); W = g('wall'); rm = g('roofm'); hw = w * .5
    h = ('oval', dict(h=2.1, wall='Daub', roofm=rm, rise=3.2, base=.25)) if g('apse') else ('house', dict(fl=1, fh=2.3, wall=W, roof='hip', roofm=rm, pitch=1.2, eave=.5, win='none', door='curtain', base=('Rubble', .2), trim='StuccoRed', band='StuccoRed'))
    cluster(b, [(h[0], 0, d / 2 - 2.7, .6, 0, hw * 1.1, 4.6, h[1]), (h[0], -w / 2 + 2.6, -.8, .6, math.pi / 2, hw * .9, 4.4, h[1]), (h[0], w / 2 - 2.6, -.8, .6, -math.pi / 2, hw * .9, 4.4, h[1])]); m.box((0, 0, .75), (1.1, 1.1, .3), 'Stucco')


def kancha(b):
    """A walled block of one-roomed houses round a yard."""
    w, d = b.w, b.d; g = b.k.get; W = g('wall'); m = b.lv(0); rm = g('roofm'); yard_wall(m, w - .2, d - .2, 2.7, W, 1.5, None, .6); m.box((0, -d / 2 + .4, 2.35), (2.1, .7, .4), W); m.box((0, 0, .02), (w - 1, d - 1, .05), 'Earth', None, 'z'); k = dict(fl=1, fh=2.5, wall=W, roof='flat' if g('flat') else 'gable', para='none', roofm=rm, pitch=1.25, eave=.5, win='none' if g('flat') else 'trap', door='trap', base=('Fieldstone', .15), trim='Granite' if W == 'IncaStone' else 'Ochre'); a = w * .5; cluster(b, [('house', 0, d / 2 - 3.6, 0, 0, a, 5.2, k), ('house', -w / 2 + 3.6, 0, 0, math.pi / 2, d * .42, 5.0, k), ('house', w / 2 - 3.6, 0, 0, -math.pi / 2, d * .42, 5.0, k), ('house', -w * .27, -d / 2 + 3.2, 0, math.pi, w * .27, 4.2, k)])
    b.meta['doors'] = [{'x': -.75, 'w': 1.5, 'h': 2.1, 'dir': 1}]; b.meta['door'] = [0, 1.5, 2.1]


def ciudadela(b):
    """A walled palace of Chan Chan: friezes, a ramp and a niche court, storerooms in rows."""
    w, d = b.w, b.d; H = b.k.get('h', 8); m = b.lv(0); W = 'Mud'
    for ax, ay, L, rz in ((-w / 2, -d / 2, w, 0), (w / 2, -d / 2, d, math.pi / 2), (w / 2, d / 2, w, math.pi), (-w / 2, d / 2, d, -math.pi / 2)):
        with m.at(ax, ay, 0, rz):
            for a, c in (((0, w / 2 - 1.4), (w / 2 + 1.4, w)) if rz == 0 else ((0, L),)): m.quad((a, 0, 0), (c, 0, 0), (c, 1.0, H), (a, 1.0, H), W); m.quad((c, 2.6, 0), (a, 2.6, 0), (a, 1.6, H), (c, 1.6, H), W); m.quad((a, 1.0, H), (c, 1.0, H), (c, 1.6, H), (a, 1.6, H), W); [m.poly([(e, 0, 0), (e, 2.6, 0), (e, 1.6, H), (e, 1.0, H)][::(1 if s > 0 else -1)], W) for e, s in ((c, 1), (a, -1))]
    m.box((0, -d / 2 + 1.5, .02), (2.9, 3.1, .06), 'Mud', None, 'z')          # (Stage 2.74: under its gate, too)
    m.box((0, 0, .02), (w - 5, d - 5, .06), 'Mud', None, 'z'); y = d * .04; m.box((0, y, 1.6), (w - 5.2, 1.0, 3.2), W, None, 'z') if False else [m.box((s * (w / 4 + .3), y, 1.6), (w / 2 - 3.4, 1.0, 3.2), W, None, 'z') for s in (-1, 1)]
    for i in range(int((w - 6) / 1.3)): X_ = -w / 2 + 3.4 + i * 1.3; (abs(X_) > 1.6) and m.box((X_, y - .52, 1.3), (.75, .1, 1.3), 'Ochre', None, 'Y'); (abs(X_) > 1.9) and m.box((X_, -d / 2 + 2.56, .6), (.8, .1, .5), 'Ochre', (0, .78, 0))
    m.box((0, d * .2, .5), (w * .4, d * .16, 1.0), W, None, 'z'); m.poly([(-1.4, d * .2 - d * .08 - 3.2, 0), (1.4, d * .2 - d * .08 - 3.2, 0), (1.4, d * .2 - d * .08, 1.0), (-1.4, d * .2 - d * .08, 1.0)], W)
    for i in range(5):
        for s in (-1, 1): X_ = s * (w * .30); Y_ = d * .12 + i * d * .065; m.box((X_, Y_, 1.1), (w * .26, .3, 2.2), W, None, 'z'); [m.box((X_ - w * .13 + w * .26 * j / 5, Y_ + d * .032, 1.1), (.25, d * .065, 2.2), W, None, 'z') for j in range(6)]
    slope(b.roof, (-w * .205, d * .105, 3.7), (w * .205, d * .105, 3.7), (w * .205, d * .295, 4.3), (-w * .205, d * .295, 4.3), 'ReedMat'); posts(m, [-w * .19, -w * .07, w * .07, w * .19], d * .13, 1.0, 3.75, 'Wood', .2); posts(m, [-w * .19, -w * .07, w * .07, w * .19], d * .272, 1.0, 4.2, 'Wood', .2)          # (Stage 2.74: a roof over the audience platform; one goes up its ramp)
    b.zr = H; b.meta.update(height=H, inner=[round(v, 2) for v in (-w * .185, d * .135, w * .185, d * .268)], type='court', open=1, ridge=H, levels=[1.02], sill=.12, treads=[0, .0, round(-(d * .12 - 3.2), 3), 0, 1.02, round(-(d * .12), 3), 1.35]); b.meta['doors'] = [{'x': -1.3, 'w': 2.6, 'h': 3, 'dir': 1}]; b.meta['door'] = [0, 2.6, 3]; b.meta['front'] = -d / 2


def bali_yard(b):
    """A Balinese family's walled yard: its pavilions, its granary, and the ancestors' shrines in the holy corner."""
    w, d = b.w, b.d; m = b.lv(0); R = b.roof; yard_wall(m, w - .2, d - .2, 1.8, 'Brick', 1.8, 'Trim'); m.box((0, 0, .02), (w - 1, d - 1, .05), 'Earth', None, 'z')
    for s in (-1, 1): m.box((s * 1.25, -d / 2 + .3, 1.3), (.7, .8, 2.6), 'Brick', None, 'z')
    gable(R, -1.7, -d / 2 - .2, 1.7, -d / 2 + .9, 2.6, .9, .2, 'GrassThatch', 'Brick', 'x')
    pav = lambda x, y, a, c, wl: (m.box((x, y, .35), (a, c, .7), 'Brick', None, 'z'), [m.cyl((x + i * (a / 2 - .25), y + j * (c / 2 - .25), .7), (x + i * (a / 2 - .25), y + j * (c / 2 - .25), 2.7), .07, .06, 'Wood', 5, False) for i in (-1, 1) for j in (-1, 1)], [m.box((x + q[0], y + q[1], 1.7), q[2], 'Limewash' if wl else 'Weave') for q in ((0, c / 2 - .15, (a - .3, .12, 2.0)), (-a / 2 + .15, 0, (.12, c - .3, 2.0)))], m.box((x + .1, y + .1, .9), (a * .7, c * .6, .4), 'Boards', None, 'z'), hip(R, x - a / 2, y - c / 2, x + a / 2, y + c / 2, 2.7, 1.1, .6, 'GrassThatch'))
    pav(-.5, d * .29, 6.2, 4.2, 1); pav(-w * .3, -.4, 4.0, 5.0, 0); pav(w * .30, -.8, 4.0, 4.6, 0); lx, ly = w * .28, -d * .32; [m.cyl((lx + i * .8, ly + j * .8, 0), (lx + i * .8, ly + j * .8, 1.6), .08, .08, 'Wood', 5) for i in (-1, 1) for j in (-1, 1)]; m.box((lx, ly, 1.7), (2.2, 2.2, .2), 'Boards'); gable(R, lx - 1.1, ly - 1.0, lx + 1.1, ly + 1.0, 1.8, 2.0, .3, 'GrassThatch', 'Weave', 'x', -.12)
    for i, (x, y, h) in enumerate(((w * .40, d * .40, 2.2), (w * .27, d * .42, 1.7), (w * .41, d * .27, 1.6))): m.box((x, y, h / 2), (.8, .8, h), 'Brick', None, 'z'); m.box((x, y, h + .3), (.6, .6, .6), 'Wood'); hip(R, x - .45, y - .45, x + .45, y + .45, h + .6, 1.3, .2, 'GrassThatch')
    b.zr = 5; b.meta.update(height=2.7, inner=[-3.4, d * .29 - 2, 2.4, d * .29 + 2], levels=[.7], type='court', open=1, ridge=5, sill=.06); __import__('asia').platform_steps(m, 2.4, d * .29 - 2.1, .7, 'Brick'); b.meta['doors'] = [{'x': -.9, 'w': 1.8, 'h': 2.4, 'dir': 1}]; b.meta['door'] = [0, 1.8, 2.4]; b.meta['front'] = -d / 2
