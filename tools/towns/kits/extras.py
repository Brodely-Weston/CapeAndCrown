"""Stage 2.32: what houses have besides walls: roofs of every kind, shopfronts, arcades, balconies, bays, chimneys and the marks of each people."""
import math
from mesh import TAU
from materials import MATS
import build as B


# ============================================================================ shops
def shopfront(b, q, L, H, shop, x0, y0, z, trim, dk, dw, dh, ax):
    dh = min(dh, H - 0.35); m = b.lv(0); b.meta['shop'] = 1; T = q['T']
    if shop == 'arch':
        w = min(L - 1.2, 2.6); h = min(H - 0.4, w * 0.5 + 1.75); q['holes'].append((L / 2, 0.02, w, h, 'round')); q['set'].append((L / 2, 0.02, lambda mm: (B.ring(mm, w, h, 'round', 0.2, 0.06, trim), counter(mm, w * 0.55, -w * 0.18, 0.3)))); b.meta['doors'].append({'x': round(x0 + L / 2 - w / 2, 3), 'w': w, 'h': h, 'dir': 1}); b.meta['door'] = [round(x0 + L / 2 + w * 0.3, 3), 0.9, h - w / 2]; return
    if shop == 'open':
        w = L - 0.5; h = min(H - 0.35, 2.25); q['holes'].append((L / 2, 0.02, w, h, '')); dx = w * 0.30; b.meta['door'] = [round(x0 + L / 2 + dx, 3), 1.0, h]; b.meta['doors'].append({'x': round(x0 + L / 2 - w / 2, 3), 'w': w, 'h': h, 'dir': 1})
        def fit(mm):
            mm.box((0, -0.02, h + 0.06), (w + 0.3, 0.12, 0.14), trim); counter(mm, w * 0.62, -w * 0.16, 0.2)
            for i in (-1, 1): mm.box((i * w / 2, 0.06, h / 2), (0.12, 0.16, h), trim, None, 'zZ')
            mm.box((-w * 0.16, -0.55, h - 0.02), (w * 0.62, 1.0, 0.05), 'Boards', (0.16, 0, 0))                          # (the upper shutter, propped up for shade)
            for i in (-0.46, 0.14): mm.cyl((w * i, -1.0, h - 0.1), (w * i, -0.05, h - 0.75), 0.02, 0.02, 'Wood', 4, False)
        q['set'].append((L / 2, 0.02, fit)); return
    side = -1 if len(b.spec['name']) % 2 else 1; w = L - dw - 1.25; w = max(1.3, min(w, 3.2)); h = 1.25; dx = L / 2 + side * (L / 2 - 0.45 - dw / 2); sx = L / 2 - side * (L / 2 - 0.4 - w / 2)
    q['holes'].append((dx, 0.02, dw, dh, ax)); B.door(b, m, dk, x0 + dx, y0, z + 0.02, T, dw, dh, ax, trim, q['wall']); q['holes'].append((sx, 0.85, w, h, '' if not ax else 'seg'))
    def fit(mm):
        B.ring(mm, w, h, '' if not ax else 'seg', 0.13, 0.06, trim); mm.box((0, -0.35, -0.03), (w + 0.2, 0.75, 0.07), 'Boards'); mm.box((0, -0.42, h + 0.22), (w + 0.3, 0.95, 0.05), 'Boards', (0.35, 0, 0))
        for i in (-1, 1): mm.box((i * w * 0.4, -0.3, -0.3), (0.07, 0.07, 0.6), 'Wood', (0.7, 0, 0))
        goods(mm, w, b.r)
    q['set'].append((sx, 0.85, fit))


def goods(mm, w, r):
    for i in range(max(2, int(w / 0.5))):
        x = -w / 2 + 0.3 + i * 0.5; c = r.choice(['Red', 'Blue', 'Ochre', 'Green', 'Linen', 'Terracotta', 'Straw'])
        if r.random() < 0.5: mm.box((x, -0.35, 0.09), (0.34, 0.4, 0.16), c)
        else: mm.lathe((x, -0.35, 0.0), [(0.10, 0), (0.16, 0.12), (0.12, 0.24), (0.08, 0.3), (0.11, 0.33)], 'Terracotta', 7)


def counter(mm, w, x, y): mm.box((x, y + 0.15, 0.42), (w, 0.5, 0.84), 'Boards', None, 'z'); mm.box((x, y + 0.13, 0.86), (w + 0.1, 0.6, 0.06), 'Wood')


# ============================================================================ arcades, balconies, bays
def arcade(m, L, y, z, h, mat, trim, kind='round', bay=2.6, t=0.34, solid=False, door=None):
    """A row of arches along x from 0 to L, its face at y; columns between."""
    n = max(1, int(round(L / bay)))
    if door is not None: n = max((n, n + 1, max(1, n - 1), n + 2), key=lambda k: (min(min(abs(door - i * L / k) for i in range(k + 1)), 1.15), -abs(k - n)))      # (no pier before the door)
    p = L / n; w = p - t; r = B.RISE.get(kind, 0.5 if kind else 0.0) * w; top = min(h - 0.25, max(h * 0.62, 1.9) + r) if kind else h - 0.45      # (kind '': a flat lintel)
    if kind == 'wood':
        for i in range(n + 1): m.box((min(max(i * p, t / 2), L - t / 2), y + 0.1, z + h / 2), (0.2, 0.2, h), 'WoodDark', None, 'zZ')
        m.box((L / 2, y + 0.1, z + h - 0.12), (L, 0.24, 0.24), 'WoodDark')
        for i in range(n):
            for sg in (0, 1): m.box((i * p + (0.32 if not sg else p - 0.32), y + 0.1, z + h - 0.45), (0.1, 0.1, 0.8), 'WoodDark', (0, 0.75 if not sg else -0.75, 0))
        return
    with m.at(0, y, 0): B.wall(m, L, z, z + h, t, mat, mat, [((i + 0.5) * p, z, w, top, kind) for i in range(n)], ends=True)
    s = top - r
    for i in range(n + 1): c = min(max(i * p, t / 2), L - t / 2); m.box((c, y + t / 2, z + s - 0.08), (t + 0.12, t + 0.12, 0.16), trim); m.box((c, y + t / 2, z + 0.12), (t + 0.12, t + 0.12, 0.24), trim, None, 'z')


def loggia(b, x0, x1, y0, z, fl_, lg, trim, W, kind, door=None):
    """An open arcade before the ground floor, the upper storeys carried on it (or both storeys open)."""
    dp = 2.4 if b.w > 11 else 1.7; k = kind if kind in B.RISE else '' if b.k.get('lintel') else 'round'
    if lg == 'wood': k = 'wood'
    for i in range(1 if lg != 2 else 2):
        zz = z + sum(fl_[:i]); m = b.lv(i)
        with m.at(x0, 0, 0): arcade(m, x1 - x0, y0 - dp, zz, fl_[i], W, trim, 'ogee' if i else k, door=door - x0 if door is not None else None)
        m.box(((x0 + x1) / 2, y0 - dp / 2, zz + 0.02), (x1 - x0, dp, 0.16), 'Slab')
        for sg, x in ((-1, x0), (1, x1)): m.box((x - sg * 0.17, y0 - dp / 2, zz + fl_[i] - 0.3), (0.34, dp - 0.3, 0.6), W)
        if i: B.rail(m, (x0 + 0.3, y0 - dp + 0.2), (x1 - 0.3, y0 - dp + 0.2), zz, 0.8, 'TrimWhite')
    n = 1 if lg != 2 else 2; zz = z + sum(fl_[:n]); m = b.lv(min(n, len(fl_) - 1)) if n < len(fl_) else b.roof
    B.slope(m, (x0 - 0.1, y0 - dp - 0.35, zz + 0.0), (x1 + 0.1, y0 - dp - 0.35, zz + 0.0), (x1 + 0.1, y0 + 0.02, zz + 0.5), (x0 - 0.1, y0 + 0.02, zz + 0.5), b.k.get('roofm') if b.k.get('roofm') and b.k.get('roof') != 'flat' else 'Boards'); b.meta['loggia'] = dp


def balcony(b, x0, x1, y, z, h, kind, trim):
    m = b.lv(1); L = x1 - x0
    if kind == 'gallery':
        dp = 1.0; m.box(((x0 + x1) / 2, y - dp / 2, z - 0.04), (L, dp, 0.12), 'Floorboards'); n = max(2, int(L / 1.8)) + 1; px = [x0 + 0.08 + (L - 0.16) * i / (n - 1) for i in range(n)]; B.rail(m, (x0, y - dp + 0.06), (x1, y - dp + 0.06), z, 0.85, trim if trim in MATS else 'Wood'); B.posts(m, px, y - dp + 0.06, z, z + 0.98, trim, 0.12)
        for x in px: m.box((x, y - 0.35, z - 0.38), (0.09, 0.09, 0.95), 'WoodDark', (-0.95, 0, 0))
        return
    w = min(L - 0.8, 2.2); cx = (x0 + x1) / 2; m.box((cx, y - 0.4, z + 0.02), (w, 0.8, 0.12), 'TrimWhite')
    for sg in (-1, 1): m.box((cx + sg * w * 0.38, y - 0.22, z - 0.16), (0.14, 0.44, 0.26), 'TrimWhite')
    B.rail(m, (cx - w / 2, y - 0.75), (cx + w / 2, y - 0.75), z + 0.05, 0.85, 'Iron' if trim != 'Carved' else 'Carved', n=9)
    for sg in (-1, 1): B.rail(m, (cx + sg * w / 2, y - 0.75), (cx + sg * w / 2, y), z + 0.05, 0.85, 'Iron' if trim != 'Carved' else 'Carved', n=3)


def bay(b, cx, y, z, h, kind, trim, W, w):
    """A closed bay, standing out over the street."""
    m = b.lv(1); bw = min(2.4 if kind != 'jharokha' else 1.6, w * 0.45); dp = 0.75; mt = {'box': 'CarvedTeak', 'jharokha': 'Carved'}.get(kind, W); zb, zt = z - 0.05, z + min(2.45, h - 0.15)
    m.box((cx, y - dp / 2, zb + 0.06), (bw + 0.1, dp + 0.05, 0.14), 'WoodDark' if kind != 'jharokha' else 'Sandstone'); m.box((cx, y - dp / 2, zb + 0.5), (bw, dp, 0.8), mt, None, 'YzZ')
    for sg in (-1, 1): m.box((cx + sg * bw * 0.4, y - 0.3, zb - 0.28), (0.12, 0.12, 0.8), 'WoodDark' if kind != 'jharokha' else 'Sandstone', (-0.85, 0, 0))
    zz = zb + 0.9; hh = zt - zz - 0.1; m.box((cx, y - 0.02, zz + hh / 2), (bw - 0.1, 0.04, hh), 'Dark', None, 'YzZxX')
    with m.at(cx, y - dp, 0): B.bars(m, bw, hh, 0.03, 9, 7, 0.04, 'WoodDark' if kind != 'jharokha' else 'Sandstone', zz)
    for sg in (-1, 1):
        with m.at(cx + sg * bw / 2, y - dp / 2, 0, math.pi / 2 * sg): B.bars(m, dp, hh, 0.03, 4, 7, 0.04, 'WoodDark' if kind != 'jharokha' else 'Sandstone', zz)
        m.box((cx + sg * (bw / 2 - 0.04), y - dp + 0.04, zz + hh / 2), (0.1, 0.1, hh), 'WoodDark' if kind != 'jharokha' else 'Sandstone', None, 'zZ')
    if kind == 'jharokha': B.dome(m, cx, y - dp / 2, zt, 0.7, 'Sandstone', 0.6, finial='Gold', seg=8); m.box((cx, y - dp / 2, zt), (bw + 0.5, dp + 0.4, 0.1), 'Sandstone')
    else: B.slope(m, (cx - bw / 2 - 0.2, y - dp - 0.25, zt - 0.18), (cx + bw / 2 + 0.2, y - dp - 0.25, zt - 0.18), (cx + bw / 2 + 0.2, y, zt + 0.12), (cx - bw / 2 - 0.2, y, zt + 0.12), 'Boards', 0.06)


# ============================================================================ the roof
def roof(b, x0, y0, x1, y1, z, W, ybody, pd):
    g = b.k.get; kind = g('roof', 'gable'); rm = g('roofm', 'RoofTile'); pt = g('pitch', 0.5); ev = g('eave', 0.5); cv = g('curve', 0.0) or 0; m = b.roof; gs = g('gstyle', 'plain'); gm = W if W not in ('none',) else 'Reeds'; gm = {'BrickGrey': 'BrickGrey'}.get(gm, gm); w, d = x1 - x0, y1 - y0; T = B.thick(W); lean = g('lean', 0) or 0
    if g('gable') == 'wood': gm = 'CarvedTeak'
    if gm in ('LacquerWall',): gm = 'LacquerWall'
    if W in B.STONE | {'Mud', 'Limewash', 'Ochre', 'PinkWash'} and B.thick(W) > 0.3 and kind == 'gable' and w > d * 2: pass
    if g('roofax') == 'y' and kind == 'gable': kind = 'gablef'
    if kind == 'gable':
        horse = gs == 'horse'; zr = B.gable(m, x0, y0, x1, y1, z, pt, ev, rm, gm, 'x', cv, verge=0.05 if horse or gs in ('step', 'crow') else None, wallT=T, lean=lean)
        if gs in ('step', 'crow', 'pinn', 'horse'):
            for x, sg in ((x0, -1), (x1, 1)):
                with m.at(x + sg * 0.0, (y0 + y1) / 2, 0, math.pi / 2): stepped(m, d, z, zr, gs, W if gs != 'horse' else 'Limewash', 0.34, -0.17 if sg > 0 else -0.17)
        barge(b, m, x0, y0, x1, y1, z, zr, pt, ev, 'x')
    elif kind == 'gablef':
        front = y0; zr = B.gable(m, x0, y0 if not pd else y0, x1, y1, z, pt, min(ev, 0.18) if b.rows else ev, rm, gm if not pd else None, 'y', cv, verge=0.04 if gs in ('step', 'crow', 'pinn') else 0.3 if b.rows else None, wallT=T)
        if pd:                                                                     # (the gable stands back in the porch)
            ph = (x1 - x0) / 2 * pt
            for yy in (ybody, y1): m.poly([(x0, yy, z), (x1, yy, z), (0.5 * (x0 + x1), yy, z + ph)], gm, None, None, True)
        if gs in ('step', 'crow', 'pinn'):
            for y in (y0, y1):
                with m.at((x0 + x1) / 2, y, 0): stepped(m, w, z, zr, gs, W, 0.36, -0.1 if y == y0 else -0.26)
        if win_ok(b, W) and not pd and w > 4.2 and pt > 0.7:                          # (a light in the gable)
            with m.at((x0 + x1) / 2, y0 - (0.10 if gs in ('step', 'crow', 'pinn') else 0.0), z + 0.35): B.window(m, {'hatch': 'hatch', 'cross': 'small', 'leaded': 'small'}.get(g('win'), 'small'), 0.0 if False else 0.02, g('trim', 'Wood'), W) if g('win') not in ('lattice', 'mash', 'wood', 'prop', 'none', 'shoji') else None
        barge(b, m, x0, y0, x1, y1, z, zr, pt, ev, 'y')
    elif kind in ('hip', 'halfhip'):
        if kind == 'halfhip': zr = B.irimoya(m, x0, y0, x1, y1, z, pt, ev, rm, 'CarvedTeak' if g('gable') == 'wood' else gm if gm != 'none' else rm, cv, 0.0, 0.6, 'x' if w >= d else 'y')
        else: zr, _ = B.hip(m, x0, y0, x1, y1, z, pt, ev, rm, None, cv, 0.0)
    elif kind == 'irimoya': zr = B.irimoya(m, x0, y0, x1, y1, z, pt, ev, rm, 'Limewash' if rm != 'Thatch' else 'Boards', cv, min(0.45, cv * 1.1) if rm != 'Thatch' else 0.0, 0.42, 'x' if w >= d else 'y')
    elif kind == 'flat':
        zr = B.flat(m, x0, y0, x1, y1, z, T, W if W not in B.THIN else 'ReedMat', g('para', 'low'), {'Limewash': 'Limewash', 'Mud': 'Mud', 'MudBrick': 'Mud', 'Stucco': 'Stucco'}.get(W, 'Mud' if W in ('Daub',) else g('roofm', 'Limewash') if g('para') == 'none' else 'Limewash'), g('beams', W in ('Mud', 'MudBrick') and g('trim') != 'White'))
        if g('para') == 'none': m.box(((x0 + x1) / 2, (y0 + y1) / 2, z + 0.12), (w + 0.5, d + 0.5, 0.2), g('roofm', 'Mud'))
    elif kind == 'hipf': zr, _ = B.hip(m, x0, y0, x1, y1, z, pt if pt < 0.7 else 0.45, 0.35, rm)
    elif kind == 'vault': zr = B.barrel(m, x0, y0, x1, y1, z, W if W != 'Rubble' else 'Limewash', rise=w * 0.32, ends=W)
    elif kind == 'tent': zr, _ = B.hip(m, x0, y0, x1, y1, z, pt, ev, rm)
    elif kind == 'pent': B.slope(m, (x0 - .3, y0 - ev, z + 0.2), (x1 + .3, y0 - ev, z + 0.2), (x1 + .3, y1 + .2, z + 0.2 + d * pt), (x0 - .3, y1 + .2, z + 0.2 + d * pt), rm); zr = z + d * pt
    elif kind == 'bangla':                                                          # (the ridge and the eaves bowed like a boat)
        h = d / 2 * pt; zr = z + h + 0.26; e = ev
        for sg in (1, -1):
            a = [(x0 - 0.5, (y0 if sg > 0 else y1) - sg * e, z + 0.26 - e * pt), (x1 + 0.5, (y0 if sg > 0 else y1) - sg * e, z + 0.26 - e * pt), (x1 + 0.3, (y0 + y1) / 2, zr), (x0 - 0.3, (y0 + y1) / 2, zr)]
            if sg < 0: a = [a[1], a[0], a[3], a[2]]
            G = [[(p[0] + (q[0] - p[0]) * i / 8, p[1] + (q[1] - p[1]) * i / 8, p[2] + (q[2] - p[2]) * i / 8 - 0.42 * abs(2 * i / 8 - 1) ** 2 + 0.12) for i in range(9)] for p, q in [(tuple(a[0][c] + (a[3][c] - a[0][c]) * s for c in range(3)), tuple(a[1][c] + (a[2][c] - a[1][c]) * s for c in range(3))) for s in (0, 0.5, 1)]]; sc = MATS[rm]['m']; L = math.dist(a[0], a[3])
            m.grid(G, rm, lambda j, i: (i * (w + 1) / 8 / sc, j / 2 * L / sc)); m.grid([[(p[0], p[1], p[2] - 0.24) for p in r[::-1]] for r in G], rm, lambda j, i: (i * 0.4, j * 0.8))
            for i in range(8): p, q = G[0][i], G[0][i + 1]; m.quad((p[0], p[1], p[2] - 0.24), (q[0], q[1], q[2] - 0.24), q, p, rm)
            verge(m, G, 0.24, rm)
        for x, sg in ((x0, -1), (x1, 1)): f = [(x, y0, z), (x, y1, z), (x, (y0 + y1) / 2, zr - 0.35)]; m.poly(f if sg > 0 else f[::-1], gm, None, None, True)
        m.tube([(x0 - 0.3 + (w + 0.6) * i / 8, (y0 + y1) / 2, zr + 0.1 - 0.42 * abs(2 * i / 8 - 1) ** 2) for i in range(9)], 0.17, rm, 6)
    elif kind == 'kampung': zr = B.gable(m, x0, y0, x1, y1, z, pt * 1.15, ev, rm, gm, 'x', 0.08, wallT=0.1)
    elif kind in ('limas', 'joglo'):                                                 # (a steep crown on a broad skirt)
        s = 0.42 if kind == 'limas' else 0.62; zt, R = B.hip(m, x0, y0, x1, y1, z, 0.42 if kind == 'joglo' else pt * 0.62, ev, rm, None, 0.0, 0.0, s); zr, _ = B.hip(m, R[0], R[1], R[2], R[3], zt - B.tk(rm), 1.5 if kind == 'joglo' else pt * 1.35, 0.06, rm, 0.45 if kind == 'joglo' else None)
    elif kind == 'saddle':                                                          # (the ridge swept up at both ends, the gables leaning out)
        h = d / 2 * pt * 1.25; zr = z + h; lft = w * 0.10; n = 8; sc = MATS[rm]['m']
        for sg in (1, -1):
            G = []
            for j in (0, 0.5, 1.0):
                r = []
                for i in range(n + 1): e = 2 * i / n - 1; ex = (w / 2 + 0.2 + 1.3 * j) * e; r.append(((x0 + x1) / 2 + ex * sg, (y0 - ev) * (1 - j) + (y0 + y1) / 2 * j if sg > 0 else (y1 + ev) * (1 - j) + (y0 + y1) / 2 * j, z + 0.2 - ev * pt + (h + ev * pt) * j - 0.10 * h * 4 * j * (1 - j) + lft * j * abs(e) ** 2.2))
                G.append(r)
            m.grid(G, rm, lambda j, i: (i * w / n / sc, j / 2 * math.hypot(d / 2, h) / sc)); m.grid([[(p[0], p[1], p[2] - 0.22) for p in r[::-1]] for r in G], rm, lambda j, i: (i * 0.4, j * 0.8))
            for i in range(n): p, q = G[0][i], G[0][i + 1]; m.quad((p[0], p[1], p[2] - 0.22), (q[0], q[1], q[2] - 0.22), q, p, rm)
            verge(m, G, 0.22, rm)
        m.tube([((x0 + x1) / 2 + (w / 2 + 1.5) * (2 * i / n - 1), (y0 + y1) / 2, zr + 0.1 + lft * abs(2 * i / n - 1) ** 2.2) for i in range(n + 1)], 0.15, rm, 6)
        for sg in (-1, 1): X = (x0 + x1) / 2 + sg * w / 2; f = [(X, y0, z), (X, y1, z), (X + sg * 1.0, (y0 + y1) / 2, zr + lft * 0.6)]; m.poly(f if sg > 0 else f[::-1], 'CarvedTeak', None, None, True)
    else: raise KeyError('roof ' + kind)
    b.meta['ridge'] = round(zr, 2); b.zr = zr; b.rc = ((x0 + x1) / 2, (y0 + y1) / 2)


def verge(m, G, th, rm):
    """The two ends of a slope laid down as a grid (its rows from eave to ridge), th thick."""
    dn = lambda p: (p[0], p[1], p[2] - th)
    for a, c in zip(G, G[1:]): m.quad(dn(a[-1]), dn(c[-1]), c[-1], a[-1], rm); m.quad(dn(c[0]), dn(a[0]), a[0], c[0], rm)


def win_ok(b, W): return W not in B.THIN and b.k.get('win') != 'none'


def stepped(m, w, z, zr, style, mat, t, y):
    """A gable carried up above the roof in steps; in a frame with the wall's face at y, its middle at x = 0."""
    h = zr - z; n = {'step': max(4, int(h / 0.62)), 'crow': max(6, int(h / 0.42)), 'pinn': max(3, int(h / 0.95)), 'horse': 3}[style]; ov = 0.32 if style != 'crow' else 0.2; W2 = w / 2 + 0.02
    for i in range(n):
        a = W2 * (1 - i / n) if style != 'horse' else W2 * (1.02 - i * 0.30); zt = z + h * (i + 1) / n + ov * (1 - 0.3 * i / n); zb = z - 0.02 if i == 0 else z + h * i / n + ov * (1 - 0.3 * (i - 1) / n); m.box((0, y + t / 2, (zb + zt) / 2), (2 * a, t, zt - zb), mat, None, 'z' if i == n - 1 else 'Z' if i == 0 else 'zZ')
        a2 = W2 * (1 - (i + 1) / n) if style != 'horse' else W2 * (1.02 - (i + 1) * 0.30); a2 = max(a2, 0) if i < n - 1 else 0
        for sg in ((1, -1) if a2 > 0 else (0,)):
            c = sg * (a + a2) / 2; ww = (a - a2) if sg else 2 * a; m.box((c, y + t / 2, zt + 0.045), (ww + 0.08, t + 0.12, 0.09), 'Trim' if style != 'horse' else 'TileGrey')
            if style == 'horse': m.box((c, y + t / 2, zt + 0.16), (ww + 0.2, 0.12, 0.14), 'RidgeGrey')
            if style == 'pinn': m.box((c, y + t / 2, zt + 0.4), (0.26, 0.26, 0.7), mat, None, 'z'); m.cyl((c, y + t / 2, zt + 0.75), (c, y + t / 2, zt + 1.25), 0.17, 0.0, mat, 4)
    if style == 'pinn':                                                             # (tall blind panels)
        for i in range(-2, 3):
            hh = h * (1 - abs(i) / 3.2) * 0.72; m.box((i * w / 5.6, y - 0.01, z + 0.35 + hh / 2), (w / 10, 0.03, hh), 'Limewash', None, 'Y')


def barge(b, m, x0, y0, x1, y1, z, zr, pt, ev, axis):
    """What finishes the gable ends: crossed boards, serpents, carved boards."""
    k = b.k.get('barge') or ('carved' if b.x('bargeboards') else 'dragon' if b.x('dragons') else '')
    if not k: return
    ends = [((x0 - ev * 0.6, (y0 + y1) / 2), 'x', -1), ((x1 + ev * 0.6, (y0 + y1) / 2), 'x', 1)] if axis == 'x' else [(((x0 + x1) / 2, y0 - (ev if not b.rows else 0.3) * 0.6), 'y', -1), (((x0 + x1) / 2, y1 + ev * 0.6), 'y', 1)]; half = ((y1 - y0) if axis == 'x' else (x1 - x0)) / 2 + ev; L = math.hypot(half, half * pt)
    for (x, y), a, sg in ends:
        with m.at(x, y, 0, math.pi / 2 * sg if a == 'x' else (0 if sg < 0 else math.pi)):
            for s in (1, -1):
                mt = 'WoodRed' if k in ('carved', 'horn') else 'WoodDark'; an = math.atan(pt); m.box((s * half / 2, -0.05, zr - half * pt / 2 + 0.04), (L, 0.07, 0.24), mt, (0, s * an, 0), 'xX')
                if k == 'horn': m.cyl((s * half, -0.05, zr - half * pt), (s * (half + 0.12), -0.05, zr - half * pt + 0.55), 0.08, 0.02, mt, 5)
                elif k == 'cross': m.box((s * 0.24, -0.05, zr + 0.28), (0.7, 0.06, 0.12), mt, (0, s * -an, 0))
                elif k == 'carved': m.cyl((s * (half - 0.1), -0.08, zr - half * pt), (s * (half + 0.3), -0.08, zr - half * pt - 0.15), 0.12, 0.05, mt, 6)
                elif k == 'dragon': m.tube([(s * 0.1, -0.05, zr), (s * 0.35, -0.05, zr + 0.55), (s * 0.7, -0.05, zr + 0.75), (s * 0.95, -0.05, zr + 0.6)], [0.1, 0.09, 0.07, 0.03], 'WoodDark', 5)
            if k == 'horn': m.tube([(0, -0.05, zr), (0.05, -0.05, zr + 0.5), (-0.1, -0.05, zr + 1.0), (0.05, -0.05, zr + 1.35)], [0.1, 0.08, 0.05, 0.01], 'WoodRed', 5)


# ============================================================================ everything else that is asked for by name
def add(b, x0, y0, x1, y1, z, zt):
    g = b.k.get; zr = getattr(b, 'zr', zt); w, d = x1 - x0, y1 - y0; cx, cy = (x0 + x1) / 2, (y0 + y1) / 2; gx = not (g('roof') in ('gablef',) or g('roofax') == 'y'); R = b.roof; m0 = b.lv(0)
    c = g('chim')
    if c and b.k.get('court') and y1 - y0 > 9: y0 = y1 - 5.0; cy = (y0 + y1) / 2; d = y1 - y0      # (on the range at the back: over the court there is no roof)
    if c:
        mt, n = c if c[0] != 'funnel' else ('BrickPink', c[1])
        for i in range(n):
            if n == 1: px, py = (x1 - 0.55, cy + d * 0.12) if gx else (cx + w * 0.22, y1 - d * 0.3)
            else: px, py = (x0 + 0.5 + (w - 1.0) * i / (n - 1), cy + (d * 0.1 if gx else d * 0.2))
            top = zr + 0.9; R.box((px, py, (zt + top) / 2), (0.72, 0.6, top - zt), mt, None, 'z')
            if c[0] == 'funnel': R.lathe((px, py, top), [(0.3, 0), (0.3, 0.1), (0.62, 0.85), (0.66, 0.95), (0.5, 0.95), (0.2, 0.7), (0, 0.7)], 'Terracotta', 8)
            else: R.box((px, py, top + 0.06), (0.88, 0.76, 0.14), 'Trim'); R.cyl((px, py, top + 0.1), (px, py, top + 0.45), 0.14, 0.11, 'Terracotta', 7)
    if g('wings') and w > 9:                                                        # (cross wings with gables to the front)
        for sg in (-1, 1):
            a = cx + sg * (w / 2 - 1.7); B.gable(R, a - 1.7, getattr(b, 'ty0', y0) - 0.25, a + 1.7, cy, zt, g('pitch', 1.0) * 1.05, 0.25, g('roofm'), g('wall'), 'y', verge=0.3)
    for name in g('x', ()):
        f = globals().get('x_' + name)
        if f is None: raise KeyError('x ' + name)
        f(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m0)
    wind = g('wind')


# (each takes the body's rectangle, the ground floor, the top of the walls and of the roof)
def x_altana(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    zz = zr + 0.7
    for i in (-1, 1):
        for j in (-1, 1): R.box((cx + i * 1.5, cy + j * 1.2, (zr - 0.9 + zz) / 2), (0.12, 0.12, zz - zr + 0.9), 'Wood')
    R.box((cx, cy, zz), (3.3, 2.7, 0.1), 'Boards'); [B.rail(R, a, c, zz, 0.8, 'Wood', 6) for a, c in (((cx - 1.6, cy - 1.3), (cx + 1.6, cy - 1.3)), ((cx + 1.6, cy - 1.3), (cx + 1.6, cy + 1.3)), ((cx + 1.6, cy + 1.3), (cx - 1.6, cy + 1.3)), ((cx - 1.6, cy + 1.3), (cx - 1.6, cy - 1.3)))]
def x_pergola(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    y = y0 - 1.9; h = z + 2.45; side = x1 - w * 0.62
    for x in (side, (side + x1) / 2, x1 - 0.15): m.box((x, y, h / 2), (0.14, 0.14, h), 'Wood'); m.box((x, (y + y0) / 2, h), (0.10, y0 - y + 0.5, 0.12), 'Wood')
    for i in range(6): m.box(((side + x1) / 2, y - 0.1 + i * 0.38, h + 0.1), (x1 - side + 0.4, 0.06, 0.06), 'Wood')
    for i in range(7): m.blob((side + (x1 - side) * i / 6, y + 0.3 + (i * 7 % 5) * 0.3, h + 0.18), (0.5, 0.45, 0.2), 'Leaves', 6, 0.3, i)
def x_forge(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    px, py = x1 - 1.1, y1 - 1.0; m.box((px, py, z + 0.4), (1.3, 1.1, 0.8), 'Brick' if b.k.get('wall') in B.STONE | {'Limewash', 'Daub'} else 'Mud', None, 'z'); m.box((px, py - 0.1, z + 0.82), (0.8, 0.7, 0.06), 'Ember')
    if b.k.get('roofm') not in B.THATCH or b.k.get('wall') in B.STONE: hz = max(z + 2.35, zt - 0.5); m.box((px, py + 0.1, (z + 1.45 + hz) / 2), (1.1, 0.8, hz - z - 1.45), 'Brick'); [m.box((px + i * 0.48, py + 0.32, z + 1.12), (0.14, 0.3, 0.7), 'Brick', None, 'zZ') for i in (-1, 1)]; R.box((px, py + 0.2, (zt + zr + 1.0) / 2 - 0.3), (0.8, 0.7, zr + 1.6 - zt), 'Brick'); R.box((px, py + 0.2, zr + 1.02), (0.95, 0.85, 0.14), 'Trim')
    ax, ay = cx - w * 0.12, y0 + d * 0.32; m.cyl((ax, ay, z), (ax, ay, z + 0.55), 0.24, 0.2, 'WoodDark', 8); m.box((ax, ay, z + 0.66), (0.55, 0.18, 0.2), 'Iron')
def x_kiln(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    px, py = x1 - 1.6, y1 - 1.6; m.lathe((px, py, z), [(1.25, 0), (1.3, 0.9), (1.05, 1.7), (0.6, 2.2), (0.42, 2.4)], 'Brick', 12); m.box((px, py - 1.2, z + 0.4), (0.6, 0.3, 0.7), 'Dark'); R.cyl((px, py, zt - 0.6), (px, py, zr + 1.3), 0.55, 0.42, 'Brick', 10); R.torus((px, py, zr + 1.3), 0.42, 0.08, 'Trim', 10, 4, up='z')
def x_outstair(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    if b.w <= 7:
        return
    n = 14; H = z + (b.k.get('fh', 2.8)) ; X = x1 + 0.65; L = min(d * 0.8, 5.0); st = 'Rubble' if b.k.get('wall') != 'Fieldstone' else 'Fieldstone'
    for i in range(n): h = H * (i + 1) / n; m.box((X, y0 + 0.3 + L * (i + 0.5) / n, h / 2), (1.2, L / n + 0.01, h), st, None, 'zY' if i < n - 1 else 'z')
    m.box((X, y0 + 0.3 + L + 0.6, H / 2), (1.2, 1.2, H), st, None, 'z'); m.box((x1 + 0.02, y0 + 0.3 + L + 0.6, H + 1.05), (0.08, 0.95, 2.0), 'Door')
def x_oven(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): B.dome(m, x1 - 0.2, y0 + d * 0.72, 0.6, 0.75, 'Limewash', 0.7, finial='', seg=8); m.box((x1 - 0.2, y0 + d * 0.72, 0.3), (1.4, 1.5, 0.6), 'Rubble', None, 'z')
def x_dormer(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    y0 = b.ty0; cy = (y0 + y1) / 2
    n = max(1, int(w / 3.4)); pt = b.k.get('pitch', 1.0); gf = b.k.get('roof') == 'gablef'
    if gf: return
    for i in range(n):
        a = x0 + w * (i + 0.5) / n; yb = y0 + 0.35; zb = zt + 0.35 * pt; B.gable(R, a - 0.65, yb, a + 0.65, min(cy, yb + 1.35 / pt + 0.7), zb + 0.95, 1.1, 0.12, b.k.get('roofm'), b.k.get('wall'), 'y', verge=0.12); R.box((a, (yb + min(cy, yb + 1.35 / pt)) / 2, zb + 0.4), (1.3, min(cy, yb + 1.35 / pt) - yb, 1.15), b.k.get('wall'), None, 'zZ')
        with R.at(a, yb - 0.01, zb + 0.12): B.window(R, 'small', 0.02, b.k.get('trim', 'Wood'), b.k.get('wall'))
def x_turret(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    y0 = b.ty0
    X, Y = x0 + 0.4, y0 + 0.35; h = zr + 0.6 - (z + 2.4); W = b.k.get('wall'); R.lathe((X, Y, z + 2.2), [(0.15, 0), (0.95, 0.9), (0.95, h), (1.05, h), (1.05, h + 0.15)], W, 10); R.lathe((X, Y, z + 2.2 + h + 0.1), [(0.9, 0), (1.25, 0), (0.0, 2.4)], b.k.get('roofm'), 10); R.cyl((X, Y, z + h + 4.6), (X, Y, z + h + 5.3), 0.03, 0.02, 'Iron', 4)
    for a in (-0.6, -1.8): R.box((X + 0.93 * math.cos(a - 1), Y + 0.93 * math.sin(a - 1), z + 2.2 + h * 0.6), (0.3, 0.3, 0.6), 'Dark')
def x_belfry(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    s = 1.3 if w < 18 else 2.0; W = b.k.get('wall'); W = W if W in B.STONE else 'Boards'; cx, cy = getattr(b, 'rc', (cx, cy)); zb = min(zt + 0.3, zr - s * 0.8); R.box((cx, cy, (zb + zr + s * 1.6) / 2), (2 * s, 2 * s, zr + s * 1.6 - zb), W, None, 'z'); zz = zr + s * 1.6
    for i in (-1, 1):
        for j in (-1, 1): R.box((cx + i * s * 0.85, cy + j * s * 0.85, zz + s * 0.55), (0.22, 0.22, s * 1.1), 'Wood')
    R.lathe((cx, cy, zz + s * 0.34 - 0.08), [(0.5 * s, 0), (0.42 * s, 0.25 * s), (0.28 * s, 0.6 * s), (0.08, 0.8 * s)], 'Bronze', 8); R.box((cx, cy, zz + s * 1.12), (2.2 * s, 2.2 * s, 0.16), 'Wood'); B.hip(R, cx - s, cy - s, cx + s, cy + s, zz + s * 1.15, 2.4, 0.2, 'Slate' if b.k.get('roofm') in ('Slate', 'RoofTile', 'PanTile') else 'Shingle'); R.cyl((cx, cy, zz + s * 3.5), (cx, cy, zz + s * 4.4), 0.05, 0.02, 'Gold', 5)
def x_bigtower(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    s = min(2.3, w * 0.18); X = x0 + s + 0.6; Y = y0 + s + 0.4; W = b.k.get('wall'); top = zt + max(9, zt * 0.7); R.box((X, Y, (zt + top) / 2), (2 * s, 2 * s, top - zt), W, None, 'z'); crown(R, X, Y, top, s, W, 'mach' if b.k.get('para') == 'cren' else 'cap', b.k.get('roofm'))
    for f in range(4):
        with R.at(X, Y, 0, f * math.pi / 2): B.ring(R, 0.9, 1.6, 'round', 0.14, 0.05, 'Trim', top - 2.6) if False else None; R.box((0, -s - 0.01, top - 1.9), (0.9, 0.04, 1.6), 'Dark', None, 'Y'); R.cyl((0, -s - 0.03, top - 4.0), (0, -s + 0.05, top - 4.0), 0.7, 0.7, 'Limewash', 12)
def crown(R, X, Y, z, s, W, kind, rm=None):
    """The head of a tower: 'cren', 'mach' (on corbels), 'cap'/'cone' (roofed), 'low'."""
    if kind == 'mach':
        for f in range(4):
            with R.at(X, Y, 0, f * math.pi / 2):
                n = max(3, int(s * 2 / 0.6))
                for i in range(n): R.box((-s + s * 2 * (i + 0.5) / n, -s - 0.2, z - 0.25), (0.22, 0.4, 0.5), 'Trim', None, 'Y')
        s += 0.42
    R.box((X, Y, z + 0.12), (2 * s, 2 * s, 0.24), W)
    if kind in ('cren', 'mach', 'step2', 'low'):
        for f in range(4):
            with R.at(X, Y, 0, f * math.pi / 2):
                h_ = s - (0.32 if f % 2 else 0); R.box((0, -s + 0.16, z + 0.6), (2 * h_, 0.32, 0.8), W, None, 'z')      # (the corners belong to front and back)
                if kind == 'low': continue
                n = max(2, int(round(s * 2 / 1.25)))
                for i in range(n):
                    c = -h_ + h_ * 2 * (i + 0.5) / n; ww = h_ * 2 / n * 0.56; R.box((c, -s + 0.16, z + 1.3), (ww, 0.32, 0.6), W, None, 'z')
                    if kind == 'step2': R.box((c, -s + 0.16, z + 1.75), (ww * 0.5, 0.32, 0.34), W, None, 'z')
        return z + 1.6
    if kind == 'cap': return B.hip(R, X - s, Y - s, X + s, Y + s, z + 0.2, 1.3, 0.25, rm or 'Slate')[0]
def x_hoist(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): y0 = getattr(b, 'ty0', y0); R.box((cx, y0 - 0.65, zr - 0.75), (0.18, 1.7, 0.2), 'WoodDark'); yy = y0 - 1.3; R.cyl((cx, yy, zr - 0.85), (cx, yy, zr - 3.2), 0.025, 0.025, 'Rope', 4); R.torus((cx, yy, zr - 3.3), 0.1, 0.03, 'Iron', 8, 4)
def x_finial(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): cx, cy = getattr(b, 'rc', (cx, cy)); R.lathe((cx, y0 - 0.05 if b.k.get('roof') == 'gablef' else cy, zr + 0.2), [(0.14, 0), (0.08, 0.3), (0.2, 0.5), (0.05, 0.8), (0.0, 1.5)], 'Gold', 6)
def x_porch(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    """The Russian porch: a covered stair along the front up to the door."""
    dx = b.meta['door'][0]; yy = y0 - 0.75; s = 1 if dx <= cx else -1; L = max(1.6, z / 0.62); m.box((dx, yy, z - 0.08), (1.7, 1.5, 0.16), 'Boards'); n = max(3, int(z / 0.22)); e = dx + s * (0.85)
    with m.at(e, yy, 0, s * math.pi / 2): B.flight(m, 0, -L / n * 0.5, z, n, L / n, 1.3, side='WoodPale')
    for X in (dx - s * 0.75, dx + s * 0.75, e + s * L): m.box((X, y0 - 1.4, (0.0 if X != e + s * L else 0) + (z + 2.2) / 2 if X != e + s * L else 1.1), (0.15, 0.15, z + 2.2 if X != e + s * L else 2.2), 'WoodPale')
    B.gable(R if len(b.L) == 1 else b.lv(0), dx - 1.0, y0 - 1.55, dx + 1.0, y0, z + 2.2, 0.8, 0.2, b.k.get('roofm'), 'WoodPale', 'y'); B.rail(m, (dx - s * 0.75, y0 - 1.4), (dx + s * 0.75, y0 - 1.4), z, 0.8, 'WoodPale', 5)
def x_terem(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    a = x0 + w * 0.27; s = 2.1; zz = zt + 0.2; R.box((a, cy, (zz + zr + 1.6) / 2), (2 * s, 2 * s, zr + 1.6 - zz), 'LogWall', None, 'zZ'); B.hip(R, a - s, cy - s, a + s, cy + s, zr + 1.6, 1.9, 0.45, 'Shingle'); R.cyl((a, cy, zr + 5.5), (a, cy, zr + 6.6), 0.05, 0.02, 'Gold', 5)
    with R.at(a, cy - s, zr + 0.2): B.window(R, 'carved', 0.02, 'WoodPale', 'LogWall')
def x_smoke(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    along = b.k.get('roof') == 'gablef' or b.k.get('roofax') == 'y' or b.k.get('roof') in ('hip', 'tent') and d > w; cx, cy = getattr(b, 'rc', (cx, cy)); off = 0 if b.k.get('roof') == 'tent' or abs(w - d) < 1 else 1; w, d = w * off, d * off; X, Y = (cx, cy + d * 0.15) if along else (cx + w * 0.15, cy)      # (on the ridge, whichever way that runs)
    R.box((X, Y, zr - 0.1), (0.6, 0.6, 1.0), 'Boards'); R.box((X, Y, zr + 0.43), (0.8, 0.8, 0.08), 'WoodGrey')
def x_awning(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    n = 6; h = min(z + 2.6, z + b.k.get('fh', 2.8) - 0.1); c = b.r.choice([('Red', 'Linen'), ('Blue', 'Linen'), ('Ochre', 'Linen'), ('Green', 'Linen')])
    for i in range(n): a, e = x0 + w * i / n, x0 + w * (i + 1) / n; m.quad((a, y0 - 1.7, h - 0.5), (e, y0 - 1.7, h - 0.5), (e, y0 - 0.02, h), (a, y0 - 0.02, h), c[i % 2] if c[i % 2] in MATS else 'Yellow', None, True)
    for X in (x0 + 0.1, x1 - 0.1): m.cyl((X, y0 - 1.7, 0), (X, y0 - 1.7, h - 0.5), 0.04, 0.03, 'Wood', 5, False)
def x_malqaf(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): R.box((x1 - 2, y1 - 2, zr + 0.5), (1.8, 1.8, 1.6), b.k.get('wall')); R.poly([(x1 - 2.9, y1 - 2.9, zr + 1.3), (x1 - 1.1, y1 - 2.9, zr + 1.3), (x1 - 1.1, y1 - 1.1, zr + 2.6), (x1 - 2.9, y1 - 1.1, zr + 2.6)], 'Boards', None, None, True); R.box((x1 - 2, y1 - 1.15, zr + 1.9), (1.8, 0.1, 1.3), 'Boards'); [R.poly([(x1 - 2 + s * 0.88, y1 - 2.9, zr + 1.3), (x1 - 2 + s * 0.88, y1 - 1.1, zr + 1.3), (x1 - 2 + s * 0.88, y1 - 1.1, zr + 2.57)], b.k.get('wall'), None, None, True) for s in (-1, 1)]
def x_badgir(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    X, Y = x1 - 1.6, y1 - 1.6; W = b.k.get('wall'); R.box((X, Y, zt + 1.6), (2.0, 2.0, 3.2), W, None, 'z')
    for i in (-1, 1):
        for j in (-1, 1): R.box((X + i * 0.85, Y + j * 0.85, zt + 4.0), (0.3, 0.3, 1.8), W)
    for i in range(4):
        with R.at(X, Y, 0, i * math.pi / 2): B.bars(R, 1.4, 1.6, -0.85, 5, 1, 0.12, W, zt + 3.2)
    R.box((X, Y, zt + 5.0), (2.2, 2.2, 0.22), W)
def corner(b, rad, h, round_=True, cap='cren'):
    W = b.k.get('wall'); m = b.lv(0); R = b.roof
    for i in (-1, 1):
        for j in (-1, 1):
            X, Y = i * (b.w / 2 - rad * 0.8), j * (b.d / 2 - rad * 0.8)
            if round_: m.lathe((X, Y, 0), [(rad * 1.15, 0), (rad, h)], W, 12); R.lathe((X, Y, h), [(rad, 0), (rad * 1.06, 0.1), (rad * 1.06, 0.9), (rad * 0.8, 0.9), (rad * 0.8, 0.1), (0, 0.1)], W, 12); [R.box((X + rad * 0.93 * math.cos(a), Y + rad * 0.93 * math.sin(a), h + 1.15), (rad * 0.36, rad * 0.36, 0.55), W, (0, 0, a)) for a in [TAU * q / 8 for q in range(8)]]
            else: m.box((X, Y, h / 2), (2 * rad, 2 * rad, h), W, None, 'z'); crown(R, X, Y, h, rad, W, {'step': 'step2', 'cren': 'cren'}.get(b.k.get('para'), 'cap'), b.k.get('roofm'))
def x_corner_towers(b, *a): corner(b, 2.6, a[5] + 2.2, False)
def x_corner_drums(b, *a): corner(b, 2.6, a[5] + 1.8, True)
def x_keep(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): W = b.k.get('wall'); s = 4.2; Y = b.d / 2 - s - 0.5; m.box((0, Y, (zt + 5) / 2), (2 * s, 2 * s, zt + 5), W, None, 'z'); crown(R, 0, Y, zt + 5, s, W, 'cren'); [m.box((X, Y - s - 0.01, zt + 2.5), (0.35, 0.05, 1.4), 'Dark') for X in (-2, 0, 2)]
def x_jars(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    for i in range(5): r = 0.26 + 0.07 * (i % 3); m.lathe((x1 - 0.5 - (i % 3) * 0.65 if b.meta['door'][0] < cx + .6 or b.spec['kind'] != 'house' else x0 + .5 + (i % 3) * .65, y0 + (0.6 if b.k.get('kind') else 0.55) + (i // 3) * 0.6, z), [(r * 0.55, 0), (r, r * 1.1), (r * 0.9, r * 1.8), (r * 0.5, r * 2.3), (r * 0.62, r * 2.5)], 'Terracotta', 8)
def x_loom(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    X, Y = cx - w * 0.15, cy + d * 0.05
    for i in (-0.7, 0.7): m.box((X + i, Y, z + 0.8), (0.09, 0.09, 1.6), 'Wood'); m.box((X + i, Y - 0.6, z + 0.5), (0.08, 1.3, 0.08), 'Wood')
    m.box((X, Y, z + 1.55), (1.5, 0.1, 0.1), 'Wood'); m.quad((X - 0.6, Y - 1.1, z + 0.55), (X + 0.6, Y - 1.1, z + 0.55), (X + 0.6, Y, z + 1.5), (X - 0.6, Y, z + 1.5), b.r.choice(['Red', 'Indigo', 'Ochre' if 'Ochre' in MATS else 'Yellow', 'Linen']), None, True)
def x_chhatri(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    for i in (-1, 1): chhatri(R, i * (b.w / 2 - 1.6), -b.d / 2 + 2.0 + (b.d / 2 - (y1 - y0) / 2) * 0, zr - 0.3, 1.1, b.k.get('wall'))
def chhatri(R, X, Y, z, s, mt):
    R.box((X, Y, z + 0.12), (2 * s + 0.2, 2 * s + 0.2, 0.24), mt)
    for i in (-1, 1):
        for j in (-1, 1): R.box((X + i * s * 0.85, Y + j * s * 0.85, z + 0.95), (0.18, 0.18, 1.5), mt)
    R.box((X, Y, z + 1.75), (2 * s + 0.7, 2 * s + 0.7, 0.12), mt); B.dome(R, X, Y, z + 1.8, s * 0.9, mt, s * 0.8, seg=10)
def x_chekku(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): m.lathe((cx, cy, z), [(0.5, 0), (0.42, 0.7), (0.34, 0.75), (0.3, 0.4), (0, 0.4)], 'Granite', 10); m.cyl((cx, cy, z + 0.4), (cx + 0.5, cy, z + 2.1), 0.09, 0.06, 'Wood', 6); m.box((cx + 0.9, cy, z + 0.6), (1.9, 0.16, 0.12), 'Wood')
def x_kitchen(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): pass
def x_banner(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): X = x0 + 0.35; Y = y0 - 0.9; m.cyl((X, y0, z + 2.5), (X, y0 - 1.3, z + 2.75), 0.035, 0.03, 'WoodDark', 5); m.quad((X, y0 - 1.2, z + 1.3), (X, y0 - 0.55, z + 1.3), (X, y0 - 0.55, z + 2.6), (X, y0 - 1.2, z + 2.68), b.r.choice(['Red', 'Blue', 'Linen', 'Yellow']), None, True)
def x_lanterns(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): [(m.lathe((x0 + w * (i + 0.5) / 5, y0 - 0.7, z + 2.05), [(0.12, 0), (0.24, 0.12), (0.24, 0.3), (0.12, 0.42)], 'Red', 8), m.cyl((x0 + w * (i + 0.5) / 5, y0 - 0.7, z + 2.45), (x0 + w * (i + 0.5) / 5, y0 - 0.7, z + 2.66), 0.015, 0.015, 'Rope', 4), m.cyl((x0 + w * (i + 0.5) / 5, y0 + 0.03, z + 2.65), (x0 + w * (i + 0.5) / 5, y0 - 0.76, z + 2.65), 0.03, 0.025, 'WoodDark', 5)) for i in range(5)]
def x_noren(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    c = b.r.choice(['Indigo', 'Red', 'Linen', 'Teal']); n = max(3, int(w / 0.75)); [R.quad((x0 + 0.35 + (w - 0.7) * i / n + 0.02, y0 - 0.06, z + 1.65), (x0 + 0.35 + (w - 0.7) * (i + 1) / n - 0.02, y0 - 0.06, z + 1.65), (x0 + 0.35 + (w - 0.7) * (i + 1) / n, y0 - 0.06, z + 2.3), (x0 + 0.35 + (w - 0.7) * i / n, y0 - 0.06, z + 2.3), c, None, True) for i in range(n)]
def x_sugidama(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): m.blob((x0 + 0.8, y0 - 0.55, z + 2.35), 0.3, 'Leaves', 10, 0.06); m.cyl((x0 + 0.8, y0 - 0.55, z + 2.6), (x0 + 0.8, y0 - 0.1, z + 2.8), 0.02, 0.02, 'Rope', 4)
def x_stoneroof(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    pt = b.k.get('pitch', 0.42)
    for sg in (1, -1):
        for j in range(3):
            y = (y0 if sg > 0 else y1) + sg * d / 2 * (0.15 + j * 0.3); zz = zt + (d / 2 - abs(y - cy)) * pt + 0.18; R.box((cx, y, zz), (w + 0.5, 0.09, 0.05), 'WoodGrey')
            for i in range(int(w / 1.3)): R.blob((x0 + 0.6 + i * 1.3 + (j % 2) * 0.4, y - sg * 0.12, zz + 0.05), (0.16, 0.13, 0.09), 'Granite', 5, 0.2, i + j)
def x_dyepoles(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    for i in range(3): X = x0 + 0.8 + i * (w - 1.6) / 2; m.cyl((X, y1 + 0.0, 0), (X, y1, zr + 2.0), 0.06, 0.05, 'BambooPole', 5); 
    for i, c in enumerate(('Indigo', 'Red', 'Linen', 'Teal')): X = x0 + 1.0 + i * (w - 2.4) / 3; m.quad((X, y1, zt), (X + 0.6, y1, zt), (X + 0.6, y1, zr + 1.9), (X, y1, zr + 1.9), c, None, True)
def x_annex(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    a = min(1.7, w * 0.3); Y = -b.d / 2 + 0.1; W = b.k.get('wall'); dx = min(max(b.meta['door'][0], cx - a + .7), cx + a - .7)
    with m.at(cx - a, Y, 0): B.wall(m, 2 * a, z, z + 1.7, .1, W, W, [(dx - cx + a, z, 1.0, 1.5, '')], ends=True)
    for s in (-1, 1): m.box((cx + s * (a - .05), (Y + y0) / 2 + .05, z + .85), (.1, y0 - Y - .1, 1.7), W, None, 'zZ')
    b.door.quad((dx - .5, Y - .04, z + .1), (dx + .02, Y - .09, z + .06), (dx + .08, Y - .04, z + 1.5), (dx - .5, Y - .04, z + 1.5), 'ReedMat', None, True)
    B.gable(R, cx - a, Y, cx + a, y0 + 0.6, z + 1.7, 0.9, 0.25, b.k.get('roofm'), W, 'y')
def ridge_half(b, w, d): d = d + (b.k['ver'][0] if b.k.get('ver') else 0); return (abs(w - d) / 2 if b.k.get('roof') == 'hip' else max(w, d) / 2 * (.62 if b.k.get('roof') == 'halfhip' else 1)) + .8
def x_ridgepole(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): cy -= (b.k['ver'][0] / 2 if b.k.get('ver') else 0); L = ridge_half(b, w, d); R.cyl((cx - L, cy, zr + 0.1), (cx + L, cy, zr + 0.1), 0.14, 0.14, 'WoodDark', 7) if w >= d else R.cyl((cx, cy - L, zr + 0.1), (cx, cy + L, zr + 0.1), 0.14, 0.14, 'WoodDark', 7)
def x_shells(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    L = ridge_half(b, w, d)
    for sg in (1, -1):
        for i in range(4): p = (cx + sg * (L - 0.1 - i * 0.22), cy, zr + 0.1) if w >= d else (cx, cy + sg * (L - 0.1 - i * 0.22), zr + 0.1); R.blob(p, 0.17, 'Shell', 6)
def x_tekoteko(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): Y = y0 - 0.5 if not b.k.get('porch_') else -b.d / 2 - 0.1; R.blob((cx, Y, zr + 0.35), (0.2, 0.18, 0.28), 'WoodRed', 7); R.box((cx, Y, zr - 0.1), (0.3, 0.24, 0.5), 'WoodRed'); R.blob((cx, Y, zr - 0.5), (0.5, 0.12, 0.42), 'WoodRed', 8)
def x_paint(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): [m.box((x0 + w * (i + 0.5) / 7, y0 - 0.02, z + (zt - z) / 2), (w / 9, 0.03, (zt - z) * 0.8), ('Red', 'White', 'Black')[i % 3]) for i in range(7) if abs(x0 + w * (i + 0.5) / 7 - b.meta['door'][0]) > 0.6]
def x_figures(b, *a): m = a[-1]; [(m.cyl((X, 1.5, 0), (X, 1.5, 1.3), 0.16, 0.14, 'WoodGrey', 6), m.blob((X, 1.5, 1.5), 0.17, 'WoodGrey', 6)) for X in (-2.4, -1.2, 0, 1.2, 2.4)]
def x_merlons(b, *a): pass
def x_hives(b, *a): m = a[-1]; [m.box((-b.w / 2 + 2.8, y, q), (5.2, 0.08, 0.08), 'Wood') for y in (-0.5, 0.3) for q in (0.25, 0.8)]; [m.box((-b.w / 2 + 2.8 + s * 2.56, y, 0.6), (0.08, 0.08, 1.2), 'Wood', None, 'z') for y in (-0.5, 0.3) for s in (-1, 1)]; [m.cyl((-b.w / 2 + 0.6 + (i % 5) * 1.1, -0.7, 0.5 + 0.55 * (i // 5)), (-b.w / 2 + 0.6 + (i % 5) * 1.1, 0.5, 0.5 + 0.55 * (i // 5)), 0.22, 0.22, 'Wood', 8) for i in range(10)]
def x_zemi(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): cx = b.meta['door'][0]; m.poly([(cx - 1.85, y0 - 1.1, 0), (cx - .95, y0 - 1.1, 0), (cx - 1.25, y0 - 1.0, 1.0), (cx - 1.55, y0 - 1.0, 1.0)], 'Granite', None, None, True); m.blob((cx + 1.4, y0 - 0.8, 0.45), (0.3, 0.24, 0.45), 'Granite', 8, 0.05)
def x_posts(b, *a): pass
def x_hammock(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    lean = b.spec['kind'] == 'leanto'
    if lean: cy = -(b.d - .4) * .3                                                   # (one, between the posts in front)
    for j in (0,) if lean else (-1, 1): P = [(cx - w * 0.36 + w * 0.72 * i / 8, cy + j * d * 0.2, z + 0.75 + 0.75 * (2 * i / 8 - 1) ** 2) for i in range(9)]; [m.quad((p[0], p[1] - 0.35 * s1, p[2] + 0.06), (q[0], q[1] - 0.35 * s2, q[2] + 0.06), (q[0], q[1] + 0.35 * s2, q[2] + 0.06), (p[0], p[1] + 0.35 * s1, p[2] + 0.06), 'Linen', None, True) for p, q, s1, s2 in zip(P, P[1:], [math.sin(math.pi * i / 8) for i in range(8)], [math.sin(math.pi * (i + 1) / 8) for i in range(8)])]; [m.cyl((cx + s * w * 0.36, cy + j * d * 0.2, z + 1.56), (x1 if s > 0 else x0, cy + j * d * 0.2, zt - 0.1), 0.02, 0.02, 'Rope', 4) for s in (-1, 1)]
def x_hearth(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    X, Y = cx, y0 + 0.9; [m.blob((X + 0.45 * math.cos(a), Y + 0.45 * math.sin(a), z + 0.08), (0.15, 0.12, 0.12), 'Granite', 5, 0.2, i) for i, a in enumerate([TAU * q / 8 for q in range(8)])]; m.cyl((X, Y, z), (X, Y, z + 0.06), 0.4, 0.4, 'Ash', 8); [m.cyl((X - 0.3 * math.cos(a), Y - 0.3 * math.sin(a), z + 0.08), (X + 0.3 * math.cos(a), Y + 0.3 * math.sin(a), z + 0.2), 0.05, 0.04, 'WoodDark', 5) for a in (0.3, 1.4, 2.5)]
def x_oven_earth(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): m.lathe((cx, cy, z), [(1.0, 0), (0.85, 0.16), (0.6, 0.1), (0, 0.06)], 'Soil', 10); [m.blob((cx + 0.35 * math.cos(i * 1.3), cy + 0.35 * math.sin(i * 1.3), z + 0.14), (0.16, 0.14, 0.1), 'Basalt', 5, 0.2, i) for i in range(6)]
def x_tapa(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): m.quad((cx - 1.2, cy - 1.3, z + 0.03), (cx + 1.4, cy - 1.3, z + 0.03), (cx + 1.4, cy + 0.2, z + 0.03), (cx - 1.2, cy + 0.2, z + 0.03), 'Linen'); m.cyl((cx - 1.4, cy + 0.7, z + 0.14), (cx + 1.6, cy + 0.7, z + 0.14), 0.13, 0.13, 'Wood', 7); [m.quad((cx - 1.2 + i * 0.65, cy - 1.3, z + 0.035), (cx - 1.0 + i * 0.65, cy - 1.3, z + 0.035), (cx - 1.0 + i * 0.65, cy + 0.2, z + 0.035), (cx - 1.2 + i * 0.65, cy + 0.2, z + 0.035), 'Soil') for i in range(4)]
def x_frieze(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): n = int(b.w / 1.0); Y = y0 if b.k.get('court') or not b.k.get('loggia') else y0 - b.meta.get('loggia', 0); W2 = x1 - x0; [m.box((x0 + W2 * (i + 0.5) / n, Y - 0.03, zt - 0.55), (0.6, 0.1, 0.42), ('StuccoRed', 'TrimWhite')[i % 2]) for i in range(n)]
def x_seats(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m):
    if not b.k.get('ver'): z = 0.0
    for i in range(3): X = b.meta['door'][0] + (-3.0, -1.6, 1.6)[i]; Y = y0 - 0.9 if not b.k.get('ver') else y0 - 0.8; m.box((X, Y, z + 0.18), (0.5, 0.45, 0.36), 'Basalt'); m.box((X, Y, z + 0.44), (0.95, 0.5, 0.16), 'Basalt'); [m.box((X + s * 0.44, Y, z + 0.68), (0.13, 0.5, 0.42), 'Basalt') for s in (-1, 1)]
def x_turret_bird(b, *a):
    R = b.roof; zz = a[6] + 0.6; Y = -b.d / 2 + 1.6; R.box((0, Y, (a[5] - 0.1 + zz + 1.3) / 2), (2.4, 2.4, zz + 1.4 - a[5]), 'RedClay'); B.hip(R, -1.2, Y - 1.2, 1.2, Y + 1.2, zz + 1.3, 1.5, 0.5, 'Shingle'); R.blob((0, Y, zz + 3.6), (0.4, 0.22, 0.25), 'Bronze', 7); [R.poly([(0, Y, zz + 3.6), (s * 1.0, Y + 0.3, zz + 3.9), (s * 0.7, Y - 0.2, zz + 3.6)], 'Bronze', None, None, True) for s in (1, -1)]
def x_altar(b, x0, y0, x1, y1, z, zt, zr, cx, cy, w, d, R, m): m.box((cx, y1 - 0.8, z + 0.3), (2.4, 0.9, 0.6), 'RedClay'); [m.lathe((cx + i * 0.55, y1 - 0.8, z + 0.6), [(0.13, 0), (0.15, 0.3), (0.1, 0.42), (0.16, 0.5)], 'Bronze', 7) for i in (-1, 0, 1)]
def x_cross(b, *a): R = b.roof; zz = b.meta['ridge'] - 0.1; Y = -b.d / 2 + 0.2; R.box((0, Y, zz + 0.7), (0.12, 0.12, 1.4), 'Wood'); R.box((0, Y, zz + 0.95), (0.8, 0.12, 0.12), 'Wood')
def x_spire(b, *a):
    R = b.roof; zz = b.meta['ridge']; R.cyl((0, 0, zz - 0.3), (0, 0, zz + 1.5), 0.09, 0.03, 'Wood', 5); R.blob((0, 0, zz + 0.55), (0.2, 0.2, 0.26), 'Terracotta' if b.spec['name'].startswith('Tierra') else 'WoodDark', 6)
def x_smokehole(b, *a): R = b.roof; zz = b.meta['ridge']; R.cyl((0, 0, zz - 0.12), (0, 0, zz + 0.03), 0.32, 0.28, 'Dark', 8)
def x_smokeholes(b, *a): pass
def x_dragons(b, *a): pass                                                         # (barge() puts them up)
def x_bargeboards(b, *a): pass
