"""Stage 2.32: churches, mosques, towers, gates, sheds, market halls and what else is not a dwelling."""
import math
from mesh import TAU
from materials import MATS
import build as B, extras as X
from build import wall, ring, pane, bars, window, slope, gable, hip, irimoya, flat, barrel, dome, posts, rail, thick


def doors(b, x, w, h, y=None): b.meta['doors'].append({'x': round(x - w / 2, 3), 'w': w, 'h': h, 'dir': 1}); b.meta['door'] = b.meta['door'] or [round(x, 3), w, h]; b.meta['front'] = round(-b.d / 2 if y is None else y, 3)


def box4(m, x0, y0, x1, y1, z0, z1, W, T, holes=None, inner=None, frames=None, floor=None, skip='', top=False):
    """Four walls. holes: {'f': [...], 'r', 'b', 'l'}; frames: {'f': [(x, z, drawer)]}."""
    holes = holes or {}; frames = frames or {}
    if top: [m.poly([(a, b, z1), (c, b, z1), (c, e, z1), (a, e, z1)], W) for a, b, c, e in ((x0, y0, x1, y0 + T), (x0, y1 - T, x1, y1), (x0, y0 + T, x0 + T, y1 - T), (x1 - T, y0 + T, x1, y1 - T))]
    for sd, (ax, ay, L, rz) in {'f': (x0, y0, x1 - x0, 0.0), 'r': (x1, y0, y1 - y0, math.pi / 2), 'b': (x1, y1, x1 - x0, math.pi), 'l': (x0, y1, y1 - y0, -math.pi / 2)}.items():
        if sd in skip: continue
        with m.at(ax, ay, 0, rz):
            wall(m, L, z0, z1, T, W, inner or B.inside(W), [(h[0], z0 + h[1]) + tuple(h[2:]) for h in holes.get(sd, ())])
            for f in frames.get(sd, ()):
                with m.at(f[0], 0, z0 + f[1]): f[2](m)
    if floor: m.box(((x0 + x1) / 2, (y0 + y1) / 2, z0 + 0.0), (x1 - x0 - 2 * T, y1 - y0 - 2 * T, 0.1), floor, None, 'xXyYz')


def lights(L, kind, step, T, trim, W, lo=0.0, margin=1.2, n=None):
    """Windows along a wall: [holes, frames]."""
    w, h, s, k = B.WIN[kind]; n = n if n is not None else max(1, int((L - 2 * margin) / step)); xs = [margin + (L - 2 * margin) * (i + 0.5) / n for i in range(n)]; return [(x, s + lo, w, h, k) for x in xs], [(x, s + lo, lambda m: window(m, kind, T, trim, W)) for x in xs]


# ============================================================================ open halls, sheds, workshops
def platform_steps(*a):
    from asia import platform_steps as p; p(*a)


def hall(b):
    """A roof on posts, open all round: markets, workshops, shelters."""
    g = b.k.get; w, d, h = b.w, b.d, g('h', 2.4); bs = g('base', 0) or 0; rm = g('roofm', 'PalmThatch'); pt = g('pitch', 0.75); m = b.lv(0); kind = g('post', 'wood'); rm = rm if g('roofm') or kind not in ('stone', 'column') else 'Slab' if kind == 'stone' else 'Stucco'; mt = {'wood': 'Wood', 'bamboo': 'BambooPole', 'red': 'Lacquer', 'stone': g('mat', 'Ashlar'), 'column': g('mat', 'Stucco')}[kind]; x0, x1, y0, y1 = -w / 2 + 0.35, w / 2 - 0.35, -d / 2 + 0.35, d / 2 - 0.35; stilt = g('stilt') or (bs > 0.9 and kind in ('wood', 'bamboo'))
    if bs:
        if stilt:
            m.box((0, 0, bs - 0.06), (w - 0.3, d - 0.3, 0.12), 'Floorboards'); n = max(3, int(round(bs / 0.24))); B.flight(m, 0, y0 - 0.25, bs, n, 0.22, 1.0)
        else: m.box((0, 0, bs / 2 - 0.2), (w, d, bs + 0.4), {'stone': 'Slab', 'column': 'Stucco', 'red': 'Brick'}.get(kind, 'Slab' if rm not in B.THATCH else 'Earth'), None, 'z'); platform_steps(m, min(3.0, w * 0.4), -d / 2, bs, 'Slab')
    else: m.box((0, 0, 0.03), (w - 0.6, d - 0.6, 0.06), 'Earth' if rm in B.THATCH else 'Slab', None, 'z')
    ev_ = g('eave', 0.7); up = lambda y: 0.08 + (y - (y0 - ev_)) * ((y1 - y0) * pt) / ((y1 - y0) + ev_ + .2) if g('roof') == 'pent' else 0.0        # (under a roof of one slope the posts at the back are the taller)
    zt = bs + h; nx = max(2, int(round((x1 - x0) / (2.6 if kind != 'stone' else 3.4))) + 1); ny = max(2, int(round((y1 - y0) / (2.6 if kind != 'stone' else 3.4))) + 1); nx += nx % 2 if bs else 0; xs = [x0 + (x1 - x0) * i / (nx - 1) for i in range(nx)]; ys = [y0 + (y1 - y0) * i / (ny - 1) for i in range(ny)]
    if kind == 'stone' and g('arch'):
        for (ax, ay, L, rz) in ((x0 - .35, y0 - .35, x1 - x0 + .7, 0), (x1 + .35, y0 + .15, y1 - y0 - .2, math.pi / 2), (x0 - .35, y1 - .05, y1 - y0 - .2, -math.pi / 2)):
            with m.at(ax, ay, 0, rz): X.arcade(m, L, 0.0, bs, h, mt, 'Trim', 'round', 3.2, 0.5)
        with m.at(x1 + .35, y1 + .35, 0, math.pi): wall(m, x1 - x0 + .7, bs, zt, 0.4, mt, 'Limewash', [], ends=True)
        x0, x1, y0, y1 = x0 - .35, x1 + .35, y0 - .35, y1 + .35                      # (the roof covers the arcade)
    else:
        for i, x in enumerate(xs):
            for j, y in enumerate(ys):
                if 0 < i < nx - 1 and 0 < j < ny - 1 and (kind != 'wood' or w < 14): continue
                r = {'wood': 0.10, 'bamboo': 0.06, 'red': 0.13, 'stone': 0.28, 'column': 0.32}[kind]; m.cyl((x, y, bs - (0.9 if stilt else 0)), (x, y, zt + up(y)), r, r, mt, 7 if r < 0.2 else 10, False)
                if kind == 'column': m.box((x, y, zt - 0.12), (0.8, 0.8, 0.24), mt)
        for y in ys[:1] + ys[-1:]: m.box((0, y, zt - 0.08 + up(y)), (x1 - x0 + 0.3, 0.14, 0.16), mt)
        for x in xs[:1] + xs[-1:]: rs = up(y1) - up(y0); m.box((x, (y0 + y1) / 2, zt - 0.08 + (up(y0) + up(y1)) / 2), (0.14, math.hypot(y1 - y0, rs) + 0.3, 0.16), mt, (math.atan2(rs, y1 - y0), 0, 0) if rs else None)
        if g('roof') == 'pent': W_ = 'WoodGrey'; [m.box((0, y1 - 0.12, bs + (zt + up(y1) - bs) / 2), (x1 - x0 + 0.1, 0.08, zt + up(y1) - bs - 0.1), 'Boards', None, 'z')]
        if stilt: [rail(m, a, c, bs, 0.6, mt) for a, c in (((x0, y1), (x1, y1)), ((x0, y0), (x0, y1)), ((x1, y0), (x1, y1)))]
    b.k = dict(b.k); b.k['roof'] = g('roof', 'gable'); b.k.setdefault('eave', 0.7); b.k['wall'] = 'none' if rm in B.THATCH else 'Boards'
    if b.k['roof'] == 'tier2': gable(b.roof, x0, y0, x1, y1, zt, 0.55, 0.8, rm, None, 'x', 0.15); zr = gable(b.roof, x0 + w * 0.16, y0 + d * 0.2, x1 - w * 0.16, y1 - d * 0.2, zt + d * 0.16, pt, 0.3, rm, 'CarvedTeak', 'x', 0.15); b.zr = zr; X.barge(b, b.roof, x0 + w * 0.16, y0 + d * 0.2, x1 - w * 0.16, y1 - d * 0.2, zt, zr, pt, 0.3, 'x') if b.k.get('barge') else None
    elif b.k['roof'] == 'flat' and rm in B.THATCH | {'ReedMat', 'Leafy', 'Reeds'}: b.roof.box((0, 0, zt + 0.1), (w + 0.3, d + 0.3, 0.2), rm); b.zr = zt + 0.2; [b.roof.cyl((x0 - 0.3, y0 + (y1 - y0) * i / 4, zt - 0.02), (x1 + 0.3, y0 + (y1 - y0) * i / 4, zt - 0.02), 0.05, 0.05, 'Wood', 5) for i in range(5)]
    else: X.roof(b, x0, y0, x1, y1, zt, b.k['wall'] if b.k['roof'] != 'flat' else mt, y0, 0)
    if g('barge') and b.k['roof'] == 'gable': pass
    b.meta.update(height=zt, inner=[x0, y0, x1, y1], levels=[bs + 0.06], open=1); doors(b, 0, w - 1.0, h, y0); X.add(b, x0, y0, x1, y1, bs, zt)


def shed(b):
    """A long shed open to the water, its ridge from front to back: ship sheds, arsenals, canoe houses, rope walks."""
    g = b.k.get; w, d, h = b.w, b.d, g('h', 4.0); W = g('wall', 'none'); W = {'BoardsV': 'BoardsV', 'Log': 'LogWall'}.get(W, W); rm = g('roofm', 'RoofTile'); pt = g('pitch', 0.5 if rm not in ('Slate', 'FlatTile') else 0.9); m = b.lv(0); x0, x1, y0, y1 = -w / 2 + 0.3, w / 2 - 0.3, -d / 2 + 0.3, d / 2 - 0.3; T = thick(W) if W != 'none' else 0.1; m.box((0, 0, 0.02), (w - 0.6, d - 0.6, 0.06), 'Earth', None, 'z')
    if W != 'none':
        aw = w - 2.2; k = 'round' if g('arch') else ''; ah = min(h - 0.3, h * 0.88) if not g('arch') else min(h + w * 0.12, h - 0.35)
        n = max(1, int(d / 5)); hl = [((y1 - y0) * (i + 0.5) / n, h * 0.55, 0.9, h * 0.25, '') for i in range(n)]
        for sd, (ax, ay, L, rz) in {'r': (x1, y0, y1 - y0, math.pi / 2), 'l': (x0, y1, y1 - y0, -math.pi / 2)}.items():
            with m.at(ax, ay, 0, rz):
                wall(m, L, 0, h, T, W, B.inside(W), hl)
                if g('arch'): [m.box((L * (i + 0.5) / (n + 1), -0.2, h * 0.42), (0.8, 0.4, h * 0.84), W, None, 'zY') for i in range(n + 1)]
        with m.at(x1, y1, 0, math.pi): wall(m, x1 - x0, 0, h, T, W, B.inside(W), [])
        with m.at(x0, y0, 0):
            wall(m, x1 - x0, 0, h, T, W, B.inside(W), [((x1 - x0) / 2, 0, aw, ah, k)])
            with m.at((x1 - x0) / 2, 0, 0): ring(m, aw, ah, k, 0.3 if g('arch') else 0.16, 0.08, 'Trim' if W in B.STONE else 'Wood')
    else:
        n = max(3, int(round(d / 3.2)) + 1)
        for x in (x0 + 0.1, x1 - 0.1):
            for i in range(n): m.cyl((x, y0 + 0.1 + (y1 - y0 - 0.2) * i / (n - 1), 0), (x, y0 + 0.1 + (y1 - y0 - 0.2) * i / (n - 1), h), 0.12 if w > 7 else 0.09, 0.10 if w > 7 else 0.08, 'Wood', 7, False)
            m.box((x, 0, h - 0.08), (0.16, y1 - y0, 0.16), 'Wood')
        if rm not in B.THATCH or w > 9: [m.box((0, y0 + 0.1 + (y1 - y0 - 0.2) * i / (n - 1), h - 0.05), (x1 - x0, 0.14, 0.18), 'Wood') for i in range(n)]
    R = b.roof
    if g('vault'): zr = barrel(R, x0, y0, x1, y1, h, W, rise=w * 0.28, ends=None); [wall_lunette(R, x0, x1, y, h, w * 0.28, W) for y in (y0, y1)]
    elif g('roof') == 'flat': R.box((0, 0, h + 0.15), (w, d, 0.3), rm); zr = h + 0.3
    else: zr = gable(R, x0, y0, x1, y1, h, pt, 0.45 if rm not in B.THATCH else 0.6, rm, (W if W != 'none' else None), 'y', 0.0, verge=0.4)
    if W == 'none' and g('roof') != 'flat': X.barge(b, R, x0, y0, x1, y1, h, zr, pt, 0.5, 'y') if g('barge') else None
    b.zr = zr; b.meta.update(height=h, inner=[x0 + T, y0 + T, x1 - T, y1 - T], levels=[0.05], open=1, ridge=round(zr, 2)); doors(b, 0, w - 2.2, h * 0.85, y0); X.add(b, x0, y0, x1, y1, 0.05, h)


def wall_lunette(m, x0, x1, y, z, h, W): m.poly([(x0, y, z), (x1, y, z)] + [((x0 + x1) / 2 + math.cos(math.pi * i / 10) * (x1 - x0) / 2, y, z + math.sin(math.pi * i / 10) * h) for i in range(1, 10)], W, None, None, True)


def rack(b):
    """Poles for drying fish, nets, meat; or for canoes to lie on."""
    g = b.k.get; w, d, h = b.w - 0.5, b.d - 0.5, g('h', 2.0); m = b.lv(0); n = max(2, int(round(w / 2.4)) + 1); r = b.r
    for i in range(n):
        x = -w / 2 + w * i / (n - 1)
        for y in (-d / 2, d / 2): m.cyl((x, y, 0), (x, y, h), 0.06, 0.05, 'Wood', 5)
    if g('boats'):
        for i in range(n): x = -w / 2 + w * i / (n - 1); m.cyl((x, -d / 2, h * 0.7), (x, d / 2, h * 0.7), 0.05, 0.05, 'Wood', 5)
        L = w * 0.94; mt = 'Reeds' if b.spec['name'].startswith('Andes') else 'Hide' if b.spec['name'].startswith('Chango') else 'Birchbark' if b.spec['name'].startswith(('Algon', 'Iroq')) else 'Wood'
        for y, k in ((-d * 0.2, 0), (d * 0.24, 1))[: 2 if d > 2.4 else 1]: canoe(m, 0, y, h * 0.7 + 0.05, L, 0.7, mt)
        b.zr = h; b.meta.update(height=h, open=1, inner=[-w / 2, -d / 2, w / 2, d / 2]); doors(b, 0, w, h); return
    for x in (-w / 2, w / 2) if n < 4 else [-w / 2 + w * i / (n - 1) for i in range(n)]: [m.cyl((x, -d / 2 - 0.05, z - 0.065), (x, d / 2 + 0.05, z - 0.065), 0.035, 0.035, 'Wood', 4) for z in ((h,) if h < 1.6 else (h, h * 0.62))]
    for y in [(-d / 2 + d * j / 3) for j in range(4)]:
        for z in ((h,) if h < 1.6 else (h, h * 0.62)): m.cyl((-w / 2 - 0.2, y, z), (w / 2 + 0.2, y, z), 0.035, 0.035, 'Wood', 4)
        for i in range(int(w / 0.36)):
            x = -w / 2 + 0.2 + i * 0.36
            if r.random() < 0.75: m.poly([(x - 0.08, y, h - 0.04), (x + 0.08, y, h - 0.04), (x, y, h - (0.55 if h > 1.6 else 0.3))], r.choice(['Shell', 'Linen', 'Straw', 'Terracotta']), None, None, True)
    if g('smoke'): [m.cyl((-w * 0.3 + i * w * 0.3, -0.25, 0.06), (-w * 0.3 + i * w * 0.3 + 0.1, 0.25, 0.12), 0.07, 0.06, 'WoodDark', 5) for i in range(3)]; m.cyl((0, 0, 0), (0, 0, 0.05), min(w, d) * 0.4, min(w, d) * 0.4, 'Ash', 9)
    b.zr = h; b.meta.update(height=h, open=1, inner=[-w / 2, -d / 2, w / 2, d / 2]); doors(b, 0, w, h)


def canoe(m, x, y, z, L, wd, mt):
    n = 8; G = []
    for i in range(n + 1): t = 2 * i / n - 1; q = max(0.02, (1 - abs(t) ** 2.4)); s = 0.28 * abs(t) ** 3; G.append([(x + t * L / 2, y - wd / 2 * q, z + 0.42 + s), (x + t * L / 2, y - wd * 0.36 * q, z + 0.12 + s), (x + t * L / 2, y, z + s * 0.7), (x + t * L / 2, y + wd * 0.36 * q, z + 0.12 + s), (x + t * L / 2, y + wd / 2 * q, z + 0.42 + s)])
    m.grid([r[::-1] for r in G], mt, lambda j, i: (j * L / n / 1.6, i * 0.2), both=True)


def vats(b):
    """A yard of dyers' or tanners' pits."""
    w, d = b.w, b.d; W = b.k.get('wall', 'Mud'); m = b.lv(0); h = 2.0; box4(m, -w / 2, -d / 2, w / 2, d / 2, 0, h, W, 0.4, {'f': [(w / 2, 0, 1.5, 1.9, '')]}, top=True); m.box((0, 0, 0.03), (w - 0.8, d - 0.8, 0.06), 'Slab', None, 'z'); cs = ['Indigo', 'Red', 'Yellow', 'Linen', 'Teal', 'Soil', 'Purple', 'Ash']; k = 0
    nx, ny = int((w - 2.2) / 2.0), int((d - 5.2) / 2.0)
    for i in range(nx):
        for j in range(ny): x, y = -w / 2 + 1.9 + i * (w - 3.8) / max(1, nx - 1), -d / 2 + 1.9 + j * 1.95; m.lathe((x, y, 0.05), [(0.85, 0), (0.85, 0.45), (0.66, 0.45), (0.66, 0.3), (0, 0.3)], 'Limewash', 10, sharp=2); m.cyl((x, y, 0.36), (x, y, 0.37), 0.66, 0.66, cs[k % 8], 10); k += 1
    y = d / 2 - 1.5; posts(m, [-w / 2 + 1 + (w - 2) * i / 4 for i in range(5)], d / 2 - 2.9, 0, 2.5, 'Wood', 0.14); slope(b.roof, (-w / 2 + 0.3, d / 2 - 3.2, 2.45), (w / 2 - 0.3, d / 2 - 3.2, 2.45), (w / 2 - 0.3, d / 2 - 0.2, 3.0), (-w / 2 + 0.3, d / 2 - 0.2, 3.0), 'Boards'); [m.quad((-w / 2 + 1.3 + i * 1.3, d / 2 - 2.9, 0.7), (-w / 2 + 2.1 + i * 1.3, d / 2 - 2.9, 0.7), (-w / 2 + 2.1 + i * 1.3, d / 2 - 2.9, 2.4), (-w / 2 + 1.3 + i * 1.3, d / 2 - 2.9, 2.4), cs[i % 8], None, True) for i in range(int((w - 2.5) / 1.3))]
    b.meta.update(height=h, inner=[-w / 2 + .4, -d / 2 + .4, w / 2 - .4, d / 2 - .4], open=1, ridge=3.0); doors(b, 0, 1.5, 1.9)


def crane(b):
    """A great treadwheel crane: Bruges', Danzig's."""
    w, d = b.w, b.d; m = b.lv(0); R = b.roof; gt = b.k.get('gate'); h = 8.0
    if gt:
        for sg in (-1, 1): m.lathe((sg * (w / 2 - 1.7), 0, 0), [(1.75, 0), (1.7, h)], 'BrickDark', 12); R.lathe((sg * (w / 2 - 1.7), 0, h), [(1.6, 0), (2.0, 0), (0, 2.8)], 'RoofTile', 12)
        m.box((0, 0.6, h * 0.62), (w - 3.4, d - 3, h * 0.76), 'BrickDark')
    else: m.lathe((0, 0, 0), [(2.6, 0), (2.4, 2.6), (0, 2.6)], 'Brick', 12)
    m.box((0, -0.2, (h if not gt else h + 0.5) * 0.65 + (1.5 if gt else 0.0)), (w * 0.52, d * 0.62, h * 0.72 if not gt else h * 0.9), 'Tarred'); zt = h * 1.01 if not gt else h * 1.18 + 0.6; y1 = -d * 0.5 - 2.2
    gable(R, -w * 0.28, -d * 0.36, w * 0.28, d * 0.3, zt, 1.2, 0.2, 'Shingle', 'Tarred', 'y'); R.box((0, -d * 0.42, zt + 0.2), (0.5, d * 0.62, 0.5), 'Tarred', (-0.35, 0, 0)); R.box((0, y1 + 0.8, zt + 1.6), (0.36, 3.6, 0.36), 'WoodDark', (-0.5, 0, 0)); R.cyl((0, y1 - 0.5, zt + 2.2), (0, y1 - 0.5, 2.2), 0.03, 0.03, 'Rope', 4); R.torus((0, y1 - 0.5, 2.1), 0.14, 0.04, 'Iron', 8, 4)
    for sg in (-1, 1): m.torus((sg * w * 0.29, 0.1, h * 0.5 + (1.5 if gt else 0)), 1.7, 0.10, 'Wood', 16, 4, up='x'); [m.cyl((sg * w * 0.29, 0.1, h * 0.5 + (1.5 if gt else 0)), (sg * w * 0.29, 0.1 + 1.7 * math.cos(a), h * 0.5 + (1.5 if gt else 0) + 1.7 * math.sin(a)), 0.05, 0.05, 'Wood', 4) for a in [TAU * i / 8 for i in range(8)]]
    b.meta.update(height=zt, inner=[-w / 4, -d / 4, w / 4, d / 4], ridge=round(zt + 3, 2)); doors(b, 0, 1.2, 2.1)


def hollow(m, r, z0, z1, W, seg=12, x=0, y=0, flat=False, floor='Slab', inn=None):
    """The room within a round thing: its wall seen from inside, its floor and what is over it."""
    m.lathe((x, y, 0), [(r, z1), (r, z0)], inn or B.inside(W), seg, flat=flat); a = [(x + r * math.cos(TAU * i / seg), y + r * math.sin(TAU * i / seg)) for i in range(seg)]; m.poly([(p, q, z0) for p, q in a], floor); m.poly([(p, q, z1) for p, q in a[::-1]], 'Boards')


def mill(b):
    g = b.k.get; m = b.lv(0); R = b.roof; h = g('h', 8.0); W = g('wall', 'Limewash')
    if g('post'):
        for a in (0.78, 2.36, 3.93, 5.5): m.cyl((2.3 * math.cos(a), 2.3 * math.sin(a), 0), (0, 0, 2.4), 0.16, 0.14, 'WoodDark', 6)
        m.box((0, 0, 5.2), (3.3, 4.2, 5.4), W); gable(R, -1.65, -2.1, 1.65, 2.1, 7.9, 1.1, 0.2, 'Shingle', W, 'y'); hub, n, L = (0, -2.5, 7.3), 4, 5.4; m.box((0, 2.4, 2.0), (0.9, 0.12, 3.4), 'Boards', (0.6, 0, 0))
    else:
        m.lathe((0, 0, 0), [(3.0, 0), (2.7, h * 0.72)], W, 14); hollow(m, 2.3, .1, h * .72 - .1, W, 14); R.lathe((0, 0, h * 0.72), [(2.6, 0), (3.15, 0), (0, 2.6)], 'Thatch', 14); hub, n, L = (0, -3.1, h * 0.82), 8, 4.2; m.box((0, -2.98, 1.05), (1.0, 0.12, 2.1), 'Door'); m.box((0.0, -2.8, h * 0.42), (0.5, 0.2, 0.6), 'Dark')
    R.cyl((hub[0], hub[1] + 1.6, hub[2]), (hub[0], hub[1] - 0.4, hub[2]), 0.2, 0.16, 'WoodDark', 7)
    for i in range(n):
        a = TAU * i / n + 0.35; c, s = math.cos(a), math.sin(a); y = hub[1] - 0.25; R.cyl((0, y, hub[2]), (c * L, y, hub[2] + s * L), 0.08, 0.04, 'Wood', 5); q = 0.95; p = [(c * 0.9, y - 0.03, hub[2] + s * 0.9), (c * L, y - 0.03, hub[2] + s * L), (c * L - s * q, y + 0.12, hub[2] + s * L + c * q), (c * 0.9 - s * q, y + 0.12, hub[2] + s * 0.9 + c * q)]
        if n == 8: p = [p[0], p[1], (c * L * 0.94 - s * 1.6, y + 0.1, hub[2] + s * L * 0.94 + c * 1.6)]
        R.poly(p, 'Linen', None, None, True)
    b.meta.update(height=h, inner=[-2, -2, 2, 2], ridge=h + 2); doors(b, 0, 1.0, 2.1, -3.0)


def fountain(b):
    g = b.k.get; m = b.lv(0); w, d = b.w, b.d; W = g('wall'); h = 3.6 if g('style') == 'turk' else 4.4
    if g('style') == 'turk':
        m.box((0, 0.3, h / 2), (w - 0.6, d - 1.4, h), W, None, 'z'); B.dome(b.roof, 0, 0.3, h + 0.1, 1.2, 'Lead', 0.8, seg=10); hip(b.roof, -w / 2 + .3, -d / 2 + 1.0, w / 2 - .3, d / 2 - .4, h, 0.4, 0.9, 'Lead', None, 0, 0, 0.6)
        with m.at(0, -d / 2 + 1.0, 0): ring(m, 1.6, 2.7, 'pointed', 0.2, 0.06, 'Trim', 0.2); m.box((0, -0.02, 1.5), (1.5, 0.04, 1.6), 'BlueTile', None, 'Y'); m.box((0, -0.4, 0.3), (1.9, 0.8, 0.6), 'WhiteStone'); m.box((0, -0.4, 0.61), (1.6, 0.55, 0.02), 'Teal'); m.cyl((0, -0.02, 1.2), (0, -0.25, 1.1), 0.04, 0.04, 'Bronze', 5)
    else:
        m.box((0, 0, h / 2), (w - 0.8, d - 0.8, h), W, None, 'z')
        for f in (0, math.pi / 2, -math.pi / 2):
            e = (d if not f else w) / 2 - 0.4
            with m.at(0, 0, 0, f): m.box((0, -e - 0.01, 1.7), (1.9, 0.05, 1.7), 'Dark', None, 'Y'); bars(m, 1.9, 1.7, -e - 0.06, 9, 6, 0.04, 'Bronze', 0.85); ring(m, 1.9, 1.7, '', 0.16, 0.08, 'Trim', 0.85) if False else None; m.box((0, -e - 0.25, 0.8), (2.2, 0.5, 0.12), 'Marble')
        m.box((0, 0, h + 0.1), (w - 0.3, d - 0.3, 0.24), 'Trim'); zz = h + 0.2; [m.box((i * (w / 2 - 0.9), j * (d / 2 - 0.9), zz + (2.2 + 0.6 * (d / 2 + j * (d / 2 - 0.9)) / d) / 2), (0.28, 0.28, 2.2 + 0.6 * (d / 2 + j * (d / 2 - 0.9)) / d), 'Marble') for i in (-1, 1) for j in (-1, 1)]; slope(b.roof, (-w / 2, -d / 2, zz + 2.3), (w / 2, -d / 2, zz + 2.3), (w / 2, d / 2, zz + 2.9), (-w / 2, d / 2, zz + 2.9), 'Boards'); h = zz + 2.9
    b.meta.update(height=h, solid=1, inner=[0, 0, 0, 0], ridge=h); doors(b, 0, 1, 2)


# ============================================================================ towers, gates, walls
def tower(b):
    g = b.k.get; s = min(b.w, b.d) / 2 - 0.4; h = g('h', 10); W = g('wall', 'Ashlar'); top = g('top', 'cren'); m = b.lv(0); R = b.roof; rm = g('roofm', 'Slate'); tr = 'Trim' if W in B.STONE else 'White' if W == 'Limewash' else W
    if g('round'):
        sg = 14; m.lathe((0, 0, 0), [(s * 1.08, 0), (s * 1.04, h * 0.25), (s, h)], W, sg); hollow(m, s - .6, .1, h - .15, W, sg); m.box((0, -s * 1.03, 1.1), (1.1, 0.25, 2.2), 'Door'); [m.box((s * 0.99 * math.cos(a), s * 0.99 * math.sin(a), h * z), (0.22, 0.22, 0.8), 'Dark', (0, 0, a)) for a, z in ((-1.57, 0.55), (0, 0.45), (1.57, 0.6), (3.14, 0.5), (-1.57, 0.8))]
        if top == 'cone': R.lathe((0, 0, h), [(s * 0.96, 0), (s * 1.12, 0), (s * 1.15, 0.12), (0, s * 2.3)], rm, sg); zz = h + s * 2.3
        elif top == 'dome': R.lathe((0, 0, h), [(s * 0.96, 0), (s * 1.1, 0), (s * 1.1, 0.25), (s * 0.7, 0.25), (s * 0.7, 1.6)], W, sg); zz = dome(R, 0, 0, h + 1.6, s * 0.75, W, seg=12)
        else:
            q = s * (1.14 if top == 'mach' else 1.05); R.lathe((0, 0, h), [(s, 0), (q, 0.35), (q, 1.25), (q - 0.4, 1.25), (q - 0.4, 0.35), (0, 0.35)], W, sg); zz = h + 1.8
            if top != 'low': [R.box(((q - 0.2) * math.cos(a), (q - 0.2) * math.sin(a), h + 1.5), (0.4, q * 0.42, 0.55), W, (0, 0, a)) for a in [TAU * (i + 0.5) / 8 for i in range(8)]]
    else:
        T = 0.8 if W in B.STONE | {'Mud'} else 0.3; box4(m, -s, -s, s, s, 0, h, W, T, {'f': [(s, 0.0, 1.1, 2.1, 'round' if W in B.STONE else '')]}, floor='Slab')
        for f in range(4):
            with m.at(0, 0, 0, f * math.pi / 2):
                for z in (0.53, 0.84): m.box((0, -s - 0.01, h * z), (0.26, 0.04, 0.95), 'Dark', None, 'Y')
        for z in (0.36, 0.7): m.box((0, 0, h * z), (2 * s + 0.16, 2 * s + 0.16, 0.16), tr if W != 'LogWall' else 'Log')
        if g('open'):                                                               # (a belfry)
            zz = h; R.box((0, 0, zz - 0.04), (2 * s, 2 * s, 0.1), 'Boards'); [R.box((i * s * 0.9, j * s * 0.9, zz + 1.1), (0.3, 0.3, 2.2), 'Wood') for i in (-1, 1) for j in (-1, 1)]; [R.lathe((x, 0, zz + 1.27), [(0.5, 0), (0.4, 0.25), (0.25, 0.7), (0.06, 0.85)], 'Bronze', 8) for x in (-0.7, 0.75)]; rail(R, (-s, -s), (s, -s), zz, 0.8, 'Wood'); R.box((0, 0, zz + 2.1), (2 * s - 0.1, 2 * s - 0.1, 0.2), 'Wood'); zz = hip(R, -s, -s, s, s, zz + 2.2, 2.2, 0.6, rm)[0]; R.cyl((0, 0, zz), (0, 0, zz + 1.3), 0.05, 0.03, 'Gold', 5); R.box((0, 0, zz + 0.9), (0.6, 0.05, 0.07), 'Gold')
        elif top in ('tent',):
            [R.box((0, sg * (s + 0.25), h - 0.5), (2 * s + 0.9, 0.5, 1.3), W) for sg in (-1, 1)]; [R.box((sg * (s + 0.25), 0, h - 0.5), (0.5, 2 * s + 0.9, 1.3), W) for sg in (-1, 1)]; zz = hip(R, -s - .4, -s - .4, s + .4, s + .4, h + 0.15, 1.5, 0.4, rm)[0]
        elif top == 'cap': zz = gable(R, -s, -s, s, s, h, 1.05, 0.2, rm, W, 'x')
        elif top == 'cone': zz = hip(R, -s, -s, s, s, h, 1.9, 0.2, rm)[0]
        elif top == 'dome': R.box((0, 0, h + 0.15), (2 * s + 0.5, 2 * s + 0.5, 0.3), W); R.box((0, 0, h + 1.1), (s * 1.3, s * 1.3, 1.8), W); zz = dome(R, 0, 0, h + 2.0, s * 0.75, W, seg=12)
        else: zz = X.crown(R, 0, 0, h, s, W, top) or h + 1.5
    b.zr = zz; b.meta.update(height=h, inner=[-s + .8, -s + .8, s - .8, s - .8], ridge=round(zz, 2), type='tower'); doors(b, 0, 1.1, 2.1, -s)


def gate(b):
    """A gate in a wall: its passage runs from front (the country) to back (the town)."""
    g = b.k.get; w, d, h = b.w, b.d, g('h', 8); W = g('wall', 'Ashlar'); top = g('top', 'cren'); rm = g('roofm', 'Slate'); m = b.lv(0); R = b.roof; dr = g('drums'); kind = 'horseshoe' if g('horseshoe') else 'trap' if g('trap') else 'corbel' if g('corbel') else 'pointed' if g('wall') in ('Fieldstone', 'BrickDark', 'Granite') else 'round'; tr = 'Trim' if W in B.STONE and W != 'Laterite' else 'White' if W in ('Mud', 'Limewash') else 'Wood' if W == 'LogWall' else W; pw = min(3.6, w * 0.34) if w > 8 else min(2.4, w * 0.4); ph = min(h * 0.62, pw * 1.35 + 0.6)
    if W == 'Wood' or top == 'jp':                                                   # (a roofed gate on posts)
        [m.box((i * w * 0.36, j * d * 0.18, h / 2), (0.32, 0.32, h), 'WoodDark') for i in (-1, 1) for j in (-1, 1)]; m.box((0, -d * 0.18, h - 0.3), (w * 0.9, 0.3, 0.36), 'WoodDark'); [m.box((i * w * 0.17, -d * 0.18, (h - 0.6) / 2), (w * 0.32, 0.1, h - 0.6), 'Door') for i in (-1, 1)]; [m.box((i * w * 0.44, 0, h * 0.4), (w * 0.14, 0.3, h * 0.8), 'Limewash') for i in (-1, 1)]; zr = gable(R, -w * 0.42, -d * 0.32, w * 0.42, d * 0.32, h, 0.55, 0.7, rm, 'WoodDark', 'x', 0.15); b.meta.update(height=h, inner=[-w * .36, -d / 2, w * .36, d / 2], ridge=zr, through=1); doors(b, 0, w * 0.64, h - 0.6); return
    bl = g('blind'); hw = w / 2 - (w * 0.17 if dr else 0.2); y0, y1 = -d / 2 + (d * 0.18 if dr else 0.2), d / 2 - 0.2; bat = 0.0
    with m.at(-hw, y0, 0): wall(m, 2 * hw, 0, h, 0.6, W, W, [] if bl else [(hw, 0, pw, ph, kind)])
    with m.at(hw, y1, 0, math.pi): wall(m, 2 * hw, 0, h, 0.6, W, W, [] if bl else [(hw, 0, pw, ph, kind)])
    lean = .12 * pw if kind == 'trap' else 0
    for sg in (-1, 1):
        m.quad(*[(sg * hw, (y0 if sg > 0 else y1), 0), (sg * hw, (y1 if sg > 0 else y0), 0), (sg * hw, (y1 if sg > 0 else y0), h), (sg * hw, (y0 if sg > 0 else y1), h)], W)
        if not bl: m.quad(*[(sg * pw / 2, (y1 - .59 if sg > 0 else y0 + .59), 0), (sg * pw / 2, (y0 + .59 if sg > 0 else y1 - .59), 0), (sg * (pw / 2 - lean), (y0 + .59 if sg > 0 else y1 - .59), ph), (sg * (pw / 2 - lean), (y1 - .59 if sg > 0 else y0 + .59), ph)], W)
    m.quad((-hw, y0, h), (hw, y0, h), (hw, y1, h), (-hw, y1, h), 'Slab')
    if not bl:
        m.quad((-pw / 2, y1 - .59, ph), (pw / 2, y1 - .59, ph), (pw / 2, y0 + .59, ph), (-pw / 2, y0 + .59, ph), W); m.box((0, 0, 0.03), (pw, y1 - y0, 0.06), 'Slab', None, 'z')
        with m.at(0, y0, 0): ring(m, pw, ph, kind if kind != 'trap' else '', 0.35, 0.1, tr) if kind != 'trap' else m.box((0, -0.05, ph + 0.25), (pw + 1.2, 0.2, 0.5), tr)
        for sg in (-1, 1): m.box((sg * (pw / 2 - 0.06), y0 + 1.4 + pw * 0.24, ph * 0.42), (0.1, pw * 0.48, ph * 0.84), 'Door')
    if dr:
        for sg in (-1, 1):
            r = w * 0.20; m.lathe((sg * (w / 2 - r), y0 + r * 0.35, 0), [(r * 1.08, 0), (r, h * 1.02)], W, 12); [m.box((sg * (w / 2 - r) + r * 0.98 * math.cos(a), y0 + r * 0.35 + r * 0.98 * math.sin(a), h * z), (0.2, 0.2, 0.8), 'Dark', (0, 0, a)) for a, z in ((-1.57, 0.45), (-1.57 + sg * 0.9, 0.7))]
            if top in ('step', 'cone') or b.spec['name'].startswith('France'): R.lathe((sg * (w / 2 - r), y0 + r * 0.35, h * 1.02), [(r * 0.95, 0), (r * 1.12, 0), (0, r * 2.4)], rm, 12)
            else: R.lathe((sg * (w / 2 - r), y0 + r * 0.35, h * 1.02), [(r, 0), (r * 1.08, 0.3), (r * 1.08, 1.0), (r * 0.8, 1.0), (r * 0.8, 0.3), (0, 0.3)], W, 12); [R.box((sg * (w / 2 - r) + r * 0.94 * math.cos(a), y0 + r * 0.35 + r * 0.94 * math.sin(a), h * 1.02 + 1.25), (0.36, r * 0.36, 0.5), W, (0, 0, a)) for a in [TAU * i / 8 for i in range(8)]]
    zz = h
    if top in ('cren', 'mach', 'step2', 'low'):
        for y, f in ((y0, 0), (y1, math.pi)):
            with R.at(0, y, 0, f):
                R.box((0, 0.2, h + 0.4), (2 * hw, 0.4, 0.8), W, None, 'z')
                if top == 'mach': [R.box((-hw + 0.3 + i * (2 * hw - 0.6) / int(hw * 2 / 0.7), -0.15, h - 0.2), (0.22, 0.4, 0.5), 'Trim', None, 'Y') for i in range(int(hw * 2 / 0.7) + 1)]
                if top != 'low': n = max(2, int(2 * hw / 1.3)); [(R.box((-hw + 2 * hw * (i + 0.5) / n, 0.2, h + 1.1), (hw / n * 1.1, 0.4, 0.6), W, None, 'z'), top == 'step2' and R.box((-hw + 2 * hw * (i + 0.5) / n, 0.2, h + 1.55), (hw / n * 0.5, 0.4, 0.34), W, None, 'z')) for i in range(n)]
        zz = h + 1.5
    elif top == 'step': zz = gable(R, -hw + .1, y0, hw - .1, y1, h, 1.1, 0.05, rm, W, 'x'); [X.stepped(R.at(sg * (hw - 0.0), (y0 + y1) / 2, 0, math.pi / 2), y1 - y0, h, zz, 'step', W, 0.35, -0.17) or R.__exit__() for sg in (-1, 1)]
    elif top == 'tent': [R.box((0, s * (d / 2 - .2), h - .5), (2 * hw + .8, .6, 1.3), W) for s in (-1, 1)]; zz = hip(R, -hw - .3, y0 - .3, hw + .3, y1 + .3, h + .15, 1.4, .4, rm)[0]
    elif top in ('cn', 'cn2', 'pyatthat', 'roof', 'thatch', 'prang'):
        n = {'cn2': 2, 'pyatthat': 3}.get(top, 1); a, c = hw - 0.9, (y1 - y0) / 2 - 0.9
        if top in ('roof', 'thatch'): zz = gable(R, -hw, y0, hw, y1, h, 0.7, 0.6, rm, W, 'x', 0.1)
        elif top == 'prang':
            R.box((0, (y0 + y1) / 2, h + 0.4), (hw * 1.4, d * 0.7, 0.8), W); R.lathe((0, (y0 + y1) / 2, h + 0.8), [(1.5, 0), (1.55, 0.8), (1.25, 1.8), (0.85, 3.0), (0.4, 4.0), (0.1, 4.4), (0, 5.4)], 'Limewash', 12, flute=lambda q: 1 + 0.06 * math.cos(q * 8)); zz = h + 6
        else:
            for y in (y0, y1): R.box((0, y + (0.15 if y < 0 else -0.15), h + 0.45), (2 * hw, 0.3, 0.9), W)
            for t in range(n):
                t and R.box((0, 0, zz + .22), (2 * a + .5, 2 * c + .5, .16), 'WoodDark'); hh = 2.7 if t == 0 else 1.6; Wm = 'LacquerWall' if g('dancheong') or top == 'pyatthat' or W == 'BrickGrey' else 'Boards'; R.box((0, 0, zz + hh / 2), (2 * a - 0.5, 2 * c - 0.5, hh), Wm, None, 'zZ'); nn = max(3, int(a)); [R.cyl((-a + 2 * a * i / nn, y, zz), (-a + 2 * a * i / nn, y, zz + hh), 0.14, 0.14, 'Lacquer', 7, False) for i in range(nn + 1) for y in (-c, c)]
                if t == n - 1 and top != 'pyatthat': zz = irimoya(R, -a, -c, a, c, zz + hh, 0.7, 1.3, rm, 'Limewash', 0.3, 0.5)
                elif top == 'pyatthat': zz, _ = hip(R, -a, -c, a, c, zz + hh, 0.6, 0.7, rm, None, 0.15, 0.25, 0.5 if t < n - 1 else 1.0); zz -= 0.2; a *= 0.62; c *= 0.62
                else: zz, q = hip(R, -a, -c, a, c, zz + hh, 0.5, 1.4, rm, None, 0.25, 0.5, 0.42); a, c, zz = q[2] - 0.2, q[3] - 0.2, zz - 0.3
            if top == 'pyatthat': R.lathe((0, 0, zz), [(0.25, 0), (0.12, 0.6), (0.2, 0.9), (0, 2.2)], 'Gold', 6)
    b.meta.update(height=h, inner=[-pw / 2, y0, pw / 2, y1], ridge=round(zz, 2), type='gate', through=1); doors(b, 0, pw, ph, y0)


def pale_gate(b):
    """A gate in a palisade."""
    g = b.k.get; w, d, h = b.w, b.d, g('h', 3.6); m = b.lv(0); mt = {'Bamboo': 'BambooPole'}.get(g('wall'), g('wall', 'Wood')); mt = mt if mt in MATS else 'Wood'; r = b.r; gp = 1.7
    for sg in (-1, 1):
        n = max(3, int((w / 2 - gp / 2) / 0.24))
        for i in range(n): x = sg * (gp / 2 + 0.12 + i * 0.24); y = 0.0 if not g('spiral') else (sg * 0.25 * d * (1 - i / n)); hh = h * r.uniform(0.86, 1.02) * (0.82 if i else 1.12); m.cyl((x, y, 0), (x, y, hh - 0.25), 0.115, 0.11, mt, 6, False); m.cyl((x, y, hh - 0.25), (x, y, hh), 0.11, 0.01, mt, 6, False)
        for z in (0.3, 0.68):
            if g('spiral'): yy = lambda i: sg * 0.25 * d * (1 - i / n) + 0.15; m.cyl((sg * (gp / 2 + 0.05), yy(0), h * z), (sg * (gp / 2 + 0.12 + n * 0.24 - 0.2), yy(n - 1), h * z), 0.055, 0.055, 'Wood', 5)
            else: m.box((sg * (w / 4 + gp / 4), 0.14, h * z), (w / 2 - gp / 2, 0.1, 0.1), 'Wood')
    None if g('spiral') else m.box((0, 0, h * 0.94), (gp + 0.9, 0.26, 0.26), mt); m.box((-gp * 0.5 - 0.02, 0.08 + gp * 0.425 + (-0.25 * d if g('spiral') else 0), h * 0.4), (0.09, gp * 0.85, h * 0.74), 'Boards' if mt != 'BambooPole' else 'Bamboo')
    if g('carved'):
        for sg in (-1, 1): m.blob((sg * (gp / 2 + 0.1), -0.05, h * 0.98 + 0.25), (0.3, 0.26, 0.42), 'WoodRed', 8); m.blob((sg * (gp / 2 + 0.1), -0.1, h * 0.72), (0.24, 0.24, 0.5), 'WoodRed', 7)
        m.box((0, -0.05, h * 0.94), (gp + 1.0, 0.34, 0.4), 'Carved')
    if g('gallery'): m.box((0, d * 0.28, h * 0.62), (w, 1.4, 0.12), 'Boards'); rail(m, (-w / 2, d * 0.28 - 0.65), (w / 2, d * 0.28 - 0.65), h * 0.62, 0.9, 'Wood'); [m.cyl((x, d * 0.28 + 0.6, 0), (x, d * 0.28 + 0.6, h * 0.62), 0.09, 0.09, 'Wood', 5) for x in (-w / 2 + 0.2, w / 2 - 0.2)]
    b.zr = h; b.meta.update(height=h, inner=[-gp / 2, -d / 2, gp / 2, d / 2], through=1, open=1, ridge=h); doors(b, 0, gp, h * 0.8)


def watch(b):
    g = b.k.get; m = b.lv(0); s = min(b.w, b.d) / 2 - 0.4; h = g('h', 6); z = h * 0.62; rm = g('roofm', 'PalmThatch')
    for i in (-1, 1):
        for j in (-1, 1): m.cyl((i * s * 1.15, j * s * 1.15, 0), (i * s * 0.9, j * s * 0.9, h + s * 0.1 if rm != 'none' else z + 0.9), 0.10, 0.08, 'Wood', 6, False)
    m.box((0, 0, z), (2 * s, 2 * s, 0.12), 'Boards'); [rail(m, a, c, z, 0.8, 'Wood', 4) for a, c in (((-s, -s), (s, -s)), ((s, -s), (s, s)), ((s, s), (-s, s)), ((-s, s), (-s, -s)))]; [m.box((0, -s * (1.35 - 0.4 * (0.3 + i * 0.36) / (z + 0.6)), 0.3 + i * 0.36), (0.66, 0.06, 0.06), 'Wood') for i in range(int(z / 0.36))]; [m.cyl((x, -s * 1.35, 0), (x, -s * 0.95, z + 0.6), 0.05, 0.04, 'Wood', 5) for x in (-0.32, 0.32)]
    zr = hip(b.roof, -s, -s, s, s, h, 1.0, 0.5, rm)[0] if rm != 'none' else z + 1; b.meta.update(height=h, open=1, inner=[-s, -s, s, s], ridge=round(zr, 2)); doors(b, 0, 0.7, 2)


# ============================================================================ churches of the Latin west
def church(b):
    """Front to the west: a nave, aisles if asked, a choir behind, a tower where that country puts it."""
    g = b.k.get; w, d = b.w, b.d; W = g('wall', 'Ashlar'); T = max(0.5, thick(W)) if W not in B.THIN and W not in ('Boards', 'Daub', 'LogWall') else 0.25; rm = g('roofm', 'RoofTile'); H = g('h', 7.0); pt = g('pitch', 0.5); tw = g('tower', 'none'); m = b.lv(0); R = b.roof; tr = 'BrickDark' if W == 'BrickDark' else 'Trim' if W in B.STONE | {'Limewash'} else 'Wood'; al = g('aisle'); win = g('win', 'arch'); win = {'arch': 'lancet', 'none': 'none'}.get(win, win); win = 'perp' if win == 'perp' else win; gs = g('gstyle', 'plain'); front = tw in ('front', 'twin'); td = min(8.0, w * 0.42) if tw == 'front' else (w * 0.33 if tw == 'twin' else 0)
    cam = w * 0.30 if tw in ('campanile', 'side') else 0; nx1 = w / 2 - cam; nx0 = -w / 2; cx = (nx0 + nx1) / 2; W2 = (nx1 - nx0); y0 = -d / 2 + (td * 0.8 if front else 0.3); ap = min(W2 * 0.28, 5.0); ch = d * 0.24 if d > 20 else d * 0.0; y1 = d / 2 - ap * 0.7 - ch; nv = W2 * (0.52 if al else 1.0) - (0.6 if not al else 0); a0, a1 = cx - nv / 2, cx + nv / 2; vault = g('roof') == 'vault'
    if win != 'none' and H < 5.0: win = 'arch' if H > 4.4 else 'small'
    fz = 0.0 if rm == 'PalmThatch' else 0.15; ah = H * 0.52
    m.box((cx, (y0 + y1) / 2, 0.04), (W2 - 0.6, y1 - y0 - 0.3, 0.1), 'Slab' if rm != 'PalmThatch' else 'Earth', None, 'z')
    dw, dh = (1.9, 3.1) if w > 13 else (1.3, 2.4); dh = min(dh, H - 0.8); dk = 'pointed' if win in ('lancet', 'perp') and W != 'WhiteStone' else 'round'
    fh = [(cx - a0, 0.05, dw, dh, dk)]; ff = [(cx - a0, 0.05, lambda q: (ring(q, dw, dh, dk, 0.28, 0.14, tr), ring(q, dw + 0.56, dh + 0.28, dk, 0.16, 0.08, tr)))]
    if g('rose') and not front: r = min(1.5, nv * 0.17); fz2 = H * 0.86; ff.append((cx - a0, fz2 - r, lambda q: (q.cyl((0, -0.03, r), (0, 0.1, r), r, r, 'Glaze', 16), q.torus((0, -0.06, r), r, 0.16, tr, 18, 5), [q.cyl((0, -0.05, r), (r * math.cos(a), -0.05, r + r * math.sin(a)), 0.05, 0.05, tr, 4, False) for a in [TAU * i / 8 for i in range(8)]])))
    n = max(2, int((y1 - y0) / 4.6)); zc = ah + 0.9 if al else 0
    def lit(L, lo, hh, sm=False):
        if win == 'none': return [], []
        k = win if hh > B.WIN[win][1] + B.WIN[win][2] + 0.2 else ('arch' if hh > 2.6 else 'small'); q = lights(L, k, 4.0, T, tr, W, lo, 1.2, n); return q
    # nave
    hs, fs = lit(y1 - y0, zc - (B.WIN[win][2] if al and win != 'none' else 0) + (0.2 if al else H * 0.12), H - zc if al else H)
    if al: k_ = 'arch' if H - zc > 2.2 else 'small'; ww, hh, _, kk = B.WIN[k_]; xs = [(y1 - y0) * (i + 0.5) / n for i in range(n)]; hs = [(x, zc + 0.35, ww, min(hh, H - zc - 0.7), kk if hh <= H - zc - 0.7 else '') for x in xs]; fs = [(x, zc + 0.35, (lambda q: window(q, k_, T, tr, W)) if hh <= H - zc - 0.7 else (lambda q: None)) for x in xs]
    if tw == 'cross': s_ = nv * 0.42; far = lambda l, mir: [q for q in l if not abs((q[0] if not mir else (y1 - y0) - q[0]) - ((y1 - s_) - y0)) < s_ + 0.7]; hsr, fsr, hsl, fsl = far(hs, 0), far(fs, 0), far(hs, 1), far(fs, 1)      # (none where the transept stands)
    else: hsr = hsl = hs; fsr = fsl = fs
    box4(m, a0, y0, a1, y1, 0, H, W, T, {'f': fh, 'r': hsr + ([((y1 - y0) * (i + 0.5) / n, 0.05, (y1 - y0) / n - 1.1, ah * 0.86, dk) for i in range(n)] if al else []), 'l': hsl + ([((y1 - y0) * (i + 0.5) / n, 0.05, (y1 - y0) / n - 1.1, ah * 0.86, dk) for i in range(n)] if al else []), 'b': [(nv / 2, 0.05, nv * 0.6, H * 0.8, dk)] if ch or rm != 'PalmThatch' else []}, None, {'f': ff, 'r': fsr, 'l': fsl})
    if al:
        for sg, X0, X1 in ((-1, nx0 + 0.2, a0), (1, a1, nx1 - 0.2)):
            L = y1 - y0; hs2, fs2 = lights(L, win if ah > B.WIN[win][1] + B.WIN[win][2] * 0.7 else 'arch', 4, T, tr, W, -B.WIN[win if ah > B.WIN[win][1] + B.WIN[win][2] * 0.7 else 'arch'][2] + (ah - B.WIN[win if ah > B.WIN[win][1] + B.WIN[win][2] * 0.7 else 'arch'][1]) * 0.55, 1.2, n)
            if tw == 'cross': hs2, fs2 = far(hs2, sg < 0), far(fs2, sg < 0)
            with m.at(X1 if sg > 0 else X0, y0 if sg > 0 else y1, 0, sg * math.pi / 2):
                wall(m, L, 0, ah, T, W, 'Limewash', hs2); [(m.__enter__(), f[2](m.at(f[0], 0, f[1])), m.__exit__()) for f in fs2]
                if g('butt'): [(m.box((L * i / n + (0.4 if i == 0 else -0.4 if i == n else 0), -0.45, ah * 0.45), (0.6, 0.9, ah * 0.9), W, None, 'zY'), m.cyl((L * i / n + (0.4 if i == 0 else -0.4 if i == n else 0), -0.5, ah * 0.9), (L * i / n + (0.4 if i == 0 else -0.4 if i == n else 0), -0.5, ah * 0.9 + 1.4), 0.26, 0.0, W, 4)) for i in range(n + 1)]
            for y, f in ((y0, 0), (y1, math.pi)):
                with m.at(X0 if not f else X1, y, 0, f): wall(m, X1 - X0, 0, ah, T, W, 'Limewash', []); m.poly([(0, 0, ah), (X1 - X0, 0, ah), (X1 - X0, 0, ah + 0.9), (0, 0, ah + 0.15)] if (sg < 0) != bool(f) else [(0, 0, ah), (X1 - X0, 0, ah), (X1 - X0, 0, ah + 0.15), (0, 0, ah + 0.9)], W)
            e = X0 - 0.35 if sg < 0 else X1 + 0.35; i_ = X1 if sg < 0 else X0; P = ((e, y1 + .1, ah - 0.02), (e, y0 - .1, ah - 0.02), (i_, y0 - .1, ah + 0.95), (i_, y1 + .1, ah + 0.95)); slope(R, *(P if sg < 0 else (P[1], P[0], P[3], P[2])), rm)
    elif g('butt'): [(m.box((sg * nv / 2 + cx + sg * 0.4, y0 + (y1 - y0) * i / n, H * 0.4), (0.8, 0.6, H * 0.8), W, None, 'z')) for sg in (-1, 1) for i in range(n + 1)]
    if vault: zr = barrel(R, a0, y0, a1, y1, H, W if W != 'Rubble' else 'Limewash', rise=nv * 0.34, ends=W)
    else:
        zr = gable(R, a0, y0, a1, y1, H, pt, 0.35 if gs == 'plain' else 0.05, rm, W, 'y', 0.0, verge=0.1 if W in B.STONE | {'Limewash'} else 0.4, wallT=T)
        if gs == 'step' or g('front') == 'gable' and not front: 
            with R.at(cx, y0, 0): (X.stepped(R, nv, H, zr, 'step', W, 0.4, -0.12) if gs == 'step' else R.poly([(-nv / 2 - 0.2, -0.14, H - 0.4), (nv / 2 + 0.2, -0.14, H - 0.4), (nv / 2 + 0.2, -0.14, H + 0.2), (0, -0.14, zr + 0.7), (-nv / 2 - 0.2, -0.14, H + 0.2)], W, None, None, True), [slab(R, sg * nv / 2 + sg * 0.2, H + 0.2, 0, zr + 0.7, -0.16, 0.5, tr) for sg in (-1, 1)] if gs != 'step' else None)
        if g('front') == 'trefoil':                                                   # (the round gables of Venice)
            with R.at(cx, y0 - 0.12, 0): R.poly([(-nv / 2, 0, H - .1), (nv / 2, 0, H - .1)] + [(nv / 2 * math.cos(math.pi * i / 12), 0, H + (nv * pt / 2 + 1.0) * math.sin(math.pi * i / 12)) for i in range(1, 12)], W, None, None, True); R.torus((0, 0.0, H - .1), nv / 2, 0.16, 'TrimWhite', 16, 4, (0, math.pi))
        if not front and tw not in ('bellwall',) and rm != 'PalmThatch': R.box((cx, y0 - 0.02, zr + 0.75), (0.1, 0.1, 1.2), 'Gold' if w > 12 else 'Iron'); R.box((cx, y0 - 0.02, zr + 0.95), (0.6, 0.1, 0.1), 'Gold' if w > 12 else 'Iron')
    # choir and apse
    cw = nv * 0.78; cH = H * 0.86; ay = y1
    if ch:
        hq, fq = lit(ch, H * 0.1, cH)[0][:0], []; k2 = win if win != 'none' and cH > B.WIN[win][1] + B.WIN[win][2] + 0.3 else 'arch'; hq, fq = lights(ch, k2, 3.4, T, tr, W, 0.4, 0.6, max(1, int(ch / 4))); box4(m, cx - cw / 2, y1 - 0.1, cx + cw / 2, y1 + ch, 0, cH, W, T, {'f': [(cw / 2, 0.05, nv * 0.6, H * 0.8 - 0.1, dk)], 'r': hq, 'l': hq}, None, {'r': fq, 'l': fq}, 'Slab'); gable(R, cx - cw / 2, y1 - 0.1, cx + cw / 2, y1 + ch, cH, pt, 0.3, rm, W, 'y', verge=0.05) if not vault else barrel(R, cx - cw / 2, y1, cx + cw / 2, y1 + ch, cH, W, rise=cw * 0.3); ay = y1 + ch
        if g('butt'): [m.box((cx + sg * (cw / 2 + 0.4), y1 + ch * i / 2 + 0.3, cH * 0.4), (0.8, 0.6, cH * 0.8), W, None, 'z') for sg in (-1, 1) for i in (1, 2)]
    if rm != 'PalmThatch':
        r = cw * 0.40; sg_ = 6; m.lathe((cx, ay - 0.05, 0), [(r, 0), (r, cH * 0.8), (r + 0.15, cH * 0.8), (r + 0.15, cH * 0.8 + 0.2)], W, sg_, arc=(0, math.pi), flat=True, sharp=2); R.lathe((cx, ay - 0.05, cH * 0.8 + 0.2), [(r * 0.95, 0), (r + 0.3, 0), (0, r * pt * 1.6 + 0.6)], rm, sg_, arc=(0, math.pi), flat=True)
        if win != 'none' and w > 9: [m.box((cx + (r * math.cos(math.pi / 12) - 0.02) * math.cos(a), ay - 0.05 + (r * math.cos(math.pi / 12) - 0.02) * math.sin(a), cH * 0.45), (0.12, 0.7, cH * 0.42), 'Glaze', (0, 0, a)) for a in [math.pi * (i + 0.5) / sg_ for i in range(1, sg_ - 1)]]
    # towers
    top = g('top', ''); sp = g('spire', 0); tm = 'Slate' if rm in ('Lead',) and sp else rm
    def tow(x, y, s, h, cap, spire=0, mt=W, bell=True):
        m.box((x, y, h / 2), (2 * s, 2 * s, h), mt, None, 'z'); [m.box((x, y, h * z), (2 * s + 0.24, 2 * s + 0.24, 0.2), tr) for z in (0.4, 0.72, 0.985)]
        for f in range(4):
            with m.at(x, y, 0, f * math.pi / 2):
                if bell: [(m.box((o, -s - 0.01, h * 0.84), (s * 0.5, 0.05, h * 0.14), 'Dark', None, 'Y'), m.cyl((o, -s - 0.028, h * 0.91), (o, -s + 0.05, h * 0.91), s * 0.25, s * 0.25, 'Dark', 10)) for o in (-s * 0.42, s * 0.42)]
                m.box((0, -s - 0.01, h * 0.56), (0.35, 0.05, 1.2), 'Dark', None, 'Y')
                if g('butt') or cap == 'pinn': [m.box((o * (s - 0.25), -s - 0.35, h * 0.36), (0.55, 0.7, h * 0.72), mt, None, 'zY') for o in (-1, 1)]
        if spire: R.lathe((x, y, h + 0.1), [(s * 0.9, 0), (s * 1.28, 0), (s * 0.92, spire * 0.12), (0, spire)], tm, 8, flat=True); [R.cyl((x + i * s * 0.88, y + j * s * 0.88, h), (x + i * s * 0.88, y + j * s * 0.88, h + s * 1.2), s * 0.2, 0, tm, 4) for i in (-1, 1) for j in (-1, 1)]; zz = h + spire
        elif cap == 'pinn': zz = X.crown(R, x, y, h, s, mt, 'cren'); [R.cyl((x + i * s * 0.92, y + j * s * 0.92, h), (x + i * s * 0.92, y + j * s * 0.92, h + 3.0), 0.3, 0, mt, 4) for i in (-1, 1) for j in (-1, 1)]
        elif cap == 'crown':                                                          # (the crown steeple of Saint Giles and King's College)
            R.box((x, y, h + 0.3), (2 * s, 2 * s, 0.6), mt); zz = h + s * 1.7 + 3.0; [R.tube([(x + i * s * 0.95, y + j * s * 0.95, h + 0.4), (x + i * s * 0.7, y + j * s * 0.7, h + s * 1.1), (x + i * s * 0.3, y + j * s * 0.3, h + s * 1.65), (x, y, h + s * 1.8)], 0.2, mt, 5) for i in (-1, 1) for j in (-1, 1)]; R.lathe((x, y, h + s * 1.7), [(0.5, 0), (0.55, 0.9), (0.65, 0.95), (0, 3.0)], mt, 8, flat=True); [R.cyl((x + i * s * 0.95, y + j * s * 0.95, h + 0.4), (x + i * s * 0.95, y + j * s * 0.95, h + 2.6), 0.24, 0, mt, 4) for i in (-1, 1) for j in (-1, 1)]
        elif cap == 'step': zz = gable(R, x - s, y - s, x + s, y + s, h, 1.4, 0.02, rm, mt, 'x'); [(X.stepped(R.at(x, y + q * s, 0), 2 * s, h, zz, 'step', mt, 0.35, -0.2), R.__exit__()) for q in (-1, 1)]
        elif cap == 'pyr': zz = hip(R, x - s, y - s, x + s, y + s, h, 1.0, 0.3, rm)[0]
        else: zz = X.crown(R, x, y, h, s, mt, 'low')
        R.cyl((x, y, h + 0.1 if not spire and cap in ('pinn', '') else zz - 0.2), (x, y, zz + 1.4), 0.06, 0.03, 'Iron', 5); R.box((x, y, zz + 1.0), (0.7, 0.07, 0.07), 'Iron'); b.top = max(getattr(b, 'top', 0), zz)
    if tw == 'front':
        s = td / 2; h = H * (2.0 if sp or top else 1.75); tow(cx, -d / 2 + s, s, h, top or ('step' if gs == 'step' else 'pyr'), sp)
        with m.at(cx, -d / 2, 0): ring(m, 1.7, 2.9, dk, 0.3, 0.14, tr); pane(m, 1.7, 2.9, dk, -0.02, 'Door', both=False); (window(m.at(0, 0, H * 0.72), 'perp' if win == 'perp' else 'lancet', 0.0, tr, W), m.__exit__())
        b.meta['doors'] = []; doors(b, cx, 1.7, 2.9)
    elif tw == 'twin':
        s = td / 2; [tow(cx + sg * (W2 / 2 - s), -d / 2 + s, s, H * 1.75, '', sp) for sg in (-1, 1)]; ww = W2 - 4 * s
        with m.at(cx - ww / 2, -d / 2 + 0.6, 0): wall(m, ww, 0, H * 1.02, 0.6, W, W, [(ww / 2, 0.05, dw, dh, dk)]); (ring(m.at(ww / 2, 0, 0.05), dw, dh, dk, 0.35, 0.2, tr), m.__exit__()); (window(m.at(ww / 2, 0, H * 0.45), 'perp', 0.0, tr, W), m.__exit__())
        gable(R, cx - ww / 2, -d / 2 + 0.6, cx + ww / 2, y0 + 1, H * 1.02, 1.2, 0.0, rm, W, 'y')
    elif tw == 'cross':
        s = nv * 0.42; yc = y1 - s + .1; [box4(m, cx + sg * nv / 2 if sg > 0 else cx - w / 2 + 0.04, yc - s, cx + w / 2 - 0.04 if sg > 0 else cx - nv / 2, yc + s, 0, H * 0.92, W, T, {('r' if sg > 0 else 'l'): [(s, H * 0.2, 1.6, H * 0.5, dk)]}, None, {('r' if sg > 0 else 'l'): [(s, H * 0.2, lambda q: pane(q, 1.6, H * 0.5, dk, 0.2, 'Glaze'))]}, None, 'l' if sg > 0 else 'r') for sg in (-1, 1)]; [gable(R, cx + sg * nv / 2 - (0 if sg > 0 else (w - nv) / 2 - 0.04), yc - s, cx + sg * nv / 2 + ((w - nv) / 2 - 0.04 if sg > 0 else 0), yc + s, H * 0.92, pt, 0.3, rm, W, 'x') for sg in (-1, 1)]; m2 = s * 0.95; R.box((cx, yc, (H + H * 1.8) / 2), (2 * m2, 2 * m2, H * 0.8 + 0.2), W, None, 'z'); hh = H * 1.8
        for f in range(4):
            with R.at(cx, yc, 0, f * math.pi / 2): [R.box((o, -m2 - 0.01, hh - 1.8), (m2 * 0.45, 0.05, 2.0), 'Dark', None, 'Y') for o in (-m2 * 0.42, m2 * 0.42)]
        save = m; tow2(b, R, cx, yc, m2, hh, W, tr, top, sp, tm)
    elif tw == 'campanile': s = cam * 0.40; tow(w / 2 - s - 0.2, y0 + d * 0.18, s, H * 2.7, 'pyr', 0) if W != 'BrickPink' else tow(w / 2 - s - 0.2, y0 + d * 0.18, s, H * 2.8, '', 7.0, 'BrickPink')
    elif tw == 'side': s = cam * 0.42; tow(w / 2 - s - 0.2, y0 + s + 0.6, s, H * 1.75, 'pyr', 0)
    elif tw == 'fleche': yy = (y0 + y1) / 2 + d * 0.08; R.box((cx, yy, zr + 0.5), (1.5, 1.5, 2.4), 'Boards'); R.lathe((cx, yy, zr + 1.6), [(0.7, 0), (1.15, 0), (0.7, sp * 0.12), (0, sp)], tm, 8, flat=True); b.top = zr + 1.6 + sp
    elif tw in ('bellwall', 'bellcote'):
        s = min(1.6, nv * 0.24); zz = zr - 0.6; T2 = 0.5
        with R.at(cx - s, y0 - 0.02, 0): za = zz - s * pt * 1.15 - .2; wall(R, 2 * s, za, zz + 2.6, T2, W, W, [(s, zz + 0.9, s * 0.95, 1.4, 'round')]); [R.quad(*p, W) for p in (((2 * s, 0, za), (2 * s, T2, za), (2 * s, T2, zz + 2.6), (2 * s, 0, zz + 2.6)), ((0, T2, za), (0, 0, za), (0, 0, zz + 2.6), (0, T2, zz + 2.6)))]; R.lathe((s, T2 / 2, zz + 1.22), [(0.34, 0), (0.28, 0.2), (0.17, 0.5), (0.05, 0.6)], 'Bronze', 8); R.box((s, T2 / 2, zz + 1.86), (s * 0.95 + 0.06, 0.12, 0.12), 'Wood'); gable(R, -0.1, -0.1, 2 * s + 0.1, T2 + 0.1, zz + 2.6, 1.0, 0.1, rm if rm != 'Lead' else 'Slate', W, 'y') if tw == 'bellcote' else (R.poly([(0, 0, zz + 2.6), (2 * s, 0, zz + 2.6), (s, 0, zz + 3.5)], W), R.poly([(2 * s, T2, zz + 2.6), (0, T2, zz + 2.6), (s, T2, zz + 3.5)], W), R.quad((2 * s, 0, zz + 2.6), (2 * s, T2, zz + 2.6), (s, T2, zz + 3.5), (s, 0, zz + 3.5), W), R.quad((0, T2, zz + 2.6), (0, 0, zz + 2.6), (s, 0, zz + 3.5), (s, T2, zz + 3.5), W))
        R.box((cx, y0 + 0.2, zz + 3.9), (0.08, 0.08, 1.0), 'Iron'); R.box((cx, y0 + 0.2, zz + 4.1), (0.5, 0.08, 0.08), 'Iron')
    if g('dome'): s = nv * 0.44; yy = y1 - s * 0.6; R.lathe((cx, yy, H * 0.95), [(s, 0), (s, H * 0.42), (s * 1.06, H * 0.42), (s * 1.06, H * 0.42 + 0.3), (s * 0.9, H * 0.42 + 0.3)], W, 8, flat=True); dome(R, cx, yy, H * 1.37 + 0.3, s, rm, s * 1.05, ribs=0, seg=8); 
    b.zr = max(zr, getattr(b, 'top', 0)); b.meta.update(height=H, inner=[round(a0 + T, 2), round(y0 + T, 2), round(a1 - T, 2), round(y1 - T, 2)], levels=[0.09], type='church', ridge=round(b.zr, 2)); doors(b, cx, dw, dh, y0) if not b.meta['doors'] else None; B.door(b, m, 'plain', cx, y0, 0.05, T, dw, dh, dk, tr, W) if False else None
    with b.door.at(cx, y0, 0.05): pane(b.door, dw, dh, dk, T * 0.5, 'Door'); [b.door.box((0, T * 0.5 - 0.03, dh * z), (dw * 0.9, 0.04, 0.1), 'Iron', None, 'xXY') for z in (0.2, 0.55)]
    X.x_cross(b) if b.x('cross') else None


def slab(R, xa, za, xb, zb, y, t, mt): a = math.atan2(zb - za, xb - xa); R.box(((xa + xb) / 2, y + t / 2, (za + zb) / 2), (math.dist((xa, za), (xb, zb)), t, 0.22), mt, (0, -a, 0))


def tow2(b, R, x, y, s, h, W, tr, cap, sp, tm):
    R.box((x, y, h - 0.15), (2 * s + 0.24, 2 * s + 0.24, 0.22), tr)
    if cap == 'crown': R.box((x, y, h + 0.3), (2 * s, 2 * s, 0.6), W); [R.tube([(x + i * s * 0.95, y + j * s * 0.95, h + 0.4), (x + i * s * 0.7, y + j * s * 0.7, h + s * 1.1), (x + i * s * 0.3, y + j * s * 0.3, h + s * 1.65), (x, y, h + s * 1.8)], 0.2, W, 5) for i in (-1, 1) for j in (-1, 1)]; R.lathe((x, y, h + s * 1.7), [(0.5, 0), (0.55, 0.9), (0.65, 0.95), (0, 3.0)], W, 8, flat=True); [R.cyl((x + i * s * 0.95, y + j * s * 0.95, h + 0.4), (x + i * s * 0.95, y + j * s * 0.95, h + 2.8), 0.24, 0, W, 4) for i in (-1, 1) for j in (-1, 1)]; zz = h + s * 1.7 + 3
    elif sp: R.lathe((x, y, h), [(s * 0.9, 0), (s * 1.28, 0), (s * 0.9, sp * 0.12), (0, sp)], tm, 8, flat=True); zz = h + sp
    else: zz = X.crown(R, x, y, h, s, W, 'cren')
    b.top = zz; R.cyl((x, y, zz - 0.2 if cap == 'crown' or sp else h + 0.1), (x, y, zz + 1.4), 0.06, 0.03, 'Iron', 5); R.box((x, y, zz + 1.0), (0.7, 0.07, 0.07), 'Iron')


# ============================================================================ churches of the east
def greek(b):
    """A cross in a square under its dome (or five)."""
    g = b.k.get; w, d = b.w, b.d; W = g('wall', 'Limewash'); rm = g('roofm', 'RoofTileOld'); n = g('domes', 1); m = b.lv(0); R = b.roof; T = 0.5; H = w * 0.36 if n < 3 else w * 0.34; nh = 0.0; x0, x1, y0, y1 = -w / 2 + .2, w / 2 - .2, -d / 2 + .2, d / 2 - w * 0.12; tr = 'Trim' if W != 'Limewash' else 'TrimWhite'; dw, dh = (1.3, 2.4) if n < 3 else (2.0, 3.4)
    lh, lf = lights(y1 - y0, 'arch', 3.5, T, tr, W, 0.6 if H > 4 else 0.2, 1.0); fh = [((x1 - x0) / 2, 0.05, dw, dh, 'round')]; ff = [((x1 - x0) / 2, 0.05, lambda q: ring(q, dw, dh, 'round', 0.25, 0.1, tr))]
    if n > 1:                                                                        # (Saint Mark's: five great doors in a row under round gables)
        fh += [((x1 - x0) * k, 0.05, 1.7, 3.0, 'round') for k in (0.12, 0.30, 0.70, 0.88)]; ff += [((x1 - x0) * k, 0.05, lambda q: ring(q, 1.7, 3.0, 'round', 0.3, 0.16, 'Marble')) for k in (0.12, 0.30, 0.70, 0.88)]
    box4(m, x0, y0, x1, y1, 0, H, W, T, {'f': fh, 'l': lh, 'r': lh}, None, {'f': ff, 'l': lf, 'r': lf}, 'Slab'); flat(R, x0, y0, x1, y1, H, 0.3, W, 'none', rm if rm != 'RoofTileOld' else 'Limewash'); a = w * (0.17 if n < 3 else 0.14); yc = (y0 + y1) / 2 + (w * 0.02); hh = H + a * 1.0
    if n > 1:
        R.box((0, y0 + 0.3, H + 0.3), (x1 - x0, 0.6, 0.6), W)
        for k, r in ((-0.38, 2.6), (-0.2, 2.6), (0, 3.4), (0.2, 2.6), (0.38, 2.6)): R.cyl((k * (x1 - x0), y0 - (0.045 if k == 0 else 0.03 if abs(k) < .3 else 0.015), H + 0.6), (k * (x1 - x0), y0 + (0.63 if k == 0 else 0.615 if abs(k) < .3 else .6), H + 0.6), r, r, W, 18); R.torus((k * (x1 - x0), y0 - 0.05, H + 0.6), r, 0.18, 'Gold' if k == 0 else 'TrimWhite', 18, 4, (0, math.pi)); R.cyl((k * (x1 - x0), y0 - 0.06, H + 0.6), (k * (x1 - x0), y0 - 0.01, H + 0.6), r * 0.8, r * 0.8, 'BlueTile' if k else 'Gold', 16)
    L = [(x0 + .1, yc - a, x1 - .1, yc + a, 'x'), (-a, y0 + .1, a, y1 - .1, 'y')]
    for p in L: R.box(((p[0] + p[2]) / 2, (p[1] + p[3]) / 2, (H + hh) / 2), (p[2] - p[0], p[3] - p[1], hh - H), W, None, 'zZ'); gable(R, p[0], p[1], p[2], p[3], hh, 0.45, 0.2, rm if rm != 'Limewash' else 'RoofTileOld', W, p[4])
    def dm(x, y, r, z, h): 
        z, h = z - a * .45, h + a * .45
        R.lathe((x, y, z), [(r, 0), (r, h), (r * 1.08, h), (r * 1.08, h + .18), (r * .9, h + .18)], W if W != 'WhiteStone' else 'Limewash', 12, sharp=2); [R.box((x + r * 0.99 * math.cos(q), y + r * 0.99 * math.sin(q), z + h * 0.55), (0.1, r * 0.22, h * 0.6), 'Dark', (0, 0, q)) for q in [TAU * i / 8 for i in range(8)]]; zz = dome(R, x, y, z + h + .15, r * 1.02, rm, r * (0.75 if n < 3 else 1.15), finial='', seg=14, bulb=0.0 if n < 3 else 0.12); R.box((x, y, zz + 0.5), (0.09, 0.09, 1.1), 'Gold'); R.box((x, y, zz + 0.65), (0.55, 0.09, 0.09), 'Gold'); return zz
    zz = dm(0, yc, a * 1.02, hh + a * 0.3, a * 0.9)
    if n > 1: [dm(i * w * 0.30, yc + j * d * 0.28, a * 0.8, hh + a * 0.1, a * 0.6) for i, j in ((-1, 0), (1, 0), (0, -1), (0, 1))]
    for k, r in ((0, a * 0.95), (-w * 0.29, a * 0.6), (w * 0.29, a * 0.6)): m.lathe((k, y1 - .1, 0), [(r, 0), (r, H * 0.8), (r + .12, H * 0.8), (r + .12, H * .8 + .15), (0, H * .8 + r * .7)], W, 8, arc=(0, math.pi))
    if n < 3 and w > 9: R.box((0, y0 + 0.2, hh + a * 0.6), (1.6, 0.5, 2.4), W); R.box((0, y0 + 0.2, hh + a * 0.75), (0.8, 0.54, 1.2), 'Dark'); R.lathe((0, y0 + 0.2, hh + a * 0.55), [(0.3, 0), (0.22, 0.3), (0, 0.5)], 'Bronze', 7)
    b.zr = zz; b.meta.update(height=H, inner=[x0 + T, y0 + T, x1 - T, y1 - T], levels=[0.05], type='church', ridge=round(zz, 2)); doors(b, 0, dw, dh, y0)
    with b.door.at(0, y0, 0.05): pane(b.door, dw, dh, 'round', T * .5, 'Door')


def onion(R, x, y, z, r, h, mat='Shingle', cross=True):
    R.lathe((x, y, z), [(r * 0.62, 0), (r * 0.62, h), (r * 0.75, h)], 'WoodPale' if mat == 'Shingle' else 'Limewash', 9); zz = dome(R, x, y, z + h, r, mat, r * 2.3, finial='', bulb=0.22, seg=12)
    if cross: R.box((x, y, zz + 0.45), (0.06, 0.06, 1.2), 'Gold'); R.box((x, y, zz + 0.7), (0.5, 0.06, 0.06), 'Gold'); R.box((x, y, zz + 0.42), (0.3, 0.06, 0.05), 'Gold', (0, 0.4, 0))
    return zz + 1


def rus_church(b):
    g = b.k.get; w, d = b.w, b.d; W = g('wall', 'LogWall'); st = g('style', 'tent'); H = g('h', 6); rm = g('roofm', 'Shingle'); m = b.lv(0); R = b.roof; T = 0.35 if W == 'LogWall' else 0.8; zb = 1.0; tr = 'WoodPale' if W == 'LogWall' else 'TrimWhite'; dw, dh = 1.2, 2.1
    if st == 'domes':
        x0, x1, y0, y1 = -w / 2 + .3, w / 2 - .3, -d / 2 + .3, d / 2 - 2.6; n = 3; ls = [((x1 - x0) * (i + .5) / n, H * 0.45, 0.7, 2.6, 'round') for i in range(n)]; fr = [(p[0], p[1], lambda q: (ring(q, .7, 2.6, 'round', .14, .06, tr), pane(q, .7, 2.6, 'round', .4, 'Glaze'))) for p in ls]; box4(m, x0, y0, x1, y1, 0, H, W, T, {'f': ls + [((x1 - x0) / 2, .05, 1.6, 2.8, 'round')], 'l': ls, 'r': ls}, None, {'f': fr + [((x1 - x0) / 2, .05, lambda q: ring(q, 1.6, 2.8, 'round', .3, .16, tr))], 'l': fr, 'r': fr}, 'Slab')
        for f, L, o in ((0, x1 - x0, y0), (math.pi / 2, y1 - y0, x1), (math.pi, x1 - x0, y1), (-math.pi / 2, y1 - y0, -x0)):
            for i in range(n):
                with R.at(0 if f in (0, math.pi) else (x1 if f > 0 else x0), (y0 if f == 0 else y1) if f in (0, math.pi) else (y0 + y1) / 2, 0, f), m.at(0 if f in (0, math.pi) else (x1 if f > 0 else x0), (y0 if f == 0 else y1) if f in (0, math.pi) else (y0 + y1) / 2, 0, f): c = -L / 2 + L * (i + .5) / n; r = L / n / 2; R.cyl((c, 0, H), (c, 1.2, H), r, r, W, 14); [pil.box((-L / 2 + L * k / n, -0.12, H / 2), (0.7, 0.3, H), W, None, 'z') for pil in (m,) for k in ((range(n + 1) if f in (0, math.pi) else range(1, n)) if i == 0 else ())]
        hip(R, x0 + .4, y0 + .4, x1 - .4, y1 - .4, H + 1.0, 0.55, 0.1, rm); [m.lathe((k * w * .29, y1 - .1, 0), [(w * .13, 0), (w * .13, H * .7), (0, H * .7 + w * .1)], W, 8, arc=(0, math.pi)) for k in (-1, 0, 1)]; yc = (y0 + y1) / 2; zz = onion(R, 0, yc, H + 2.4, w * .13, 3.6, 'Lead'); [onion(R, i * w * .27, yc + j * (y1 - y0) * .27, H + 1.2, w * .085, 2.8, 'Lead') for i in (-1, 1) for j in (-1, 1)]; doors(b, 0, 1.6, 2.8, y0); b.meta['inner'] = [x0 + T, y0 + T, x1 - T, y1 - T]
        with b.door.at(0, y0, .05): pane(b.door, 1.6, 2.8, 'round', T * .5, 'Door')
        b.zr = zz; b.meta.update(height=H, type='church', ridge=round(zz, 2)); return
    s = w / 2 - (1.6 if st == 'tent' else 0.7); y0, y1 = -d / 2 + (3.4 if st == 'tent' else 1.8), d / 2 - (2.4 if st == 'tent' else 2.0); m.box((0, (y0 + y1) / 2, zb / 2), (2 * s, y1 - y0, zb), 'LogWall', None, 'zZ'); q = [((y1 - y0) / 2, 1.2, .72, .88, '')]; fq = [((y1 - y0) / 2, 1.2, lambda k: window(k, 'carved', T, tr, W))]; box4(m, -s, y0, s, y1, zb, zb + H, W, T, {'f': [(s, .02, dw, dh, '')], 'l': q, 'r': q}, 'LogWall', {'l': fq, 'r': fq}, 'Floorboards'); zt = zb + H
    # the porch (trapeznaya) before, the altar behind
    py = -d / 2 + .3; m.box((0, (py + y0) / 2, zb - .08), (w * .72, y0 - py, .16), 'Boards'); posts(m, [-w * .34, -w * .12, w * .12, w * .34], py + .12, 0, zb + 2.4, 'WoodPale', .18); rail(m, (-w * .34, py + .1), (-w * .12, py + .1), zb, .8, 'WoodPale'); rail(m, (w * .12, py + .1), (w * .34, py + .1), zb, .8, 'WoodPale'); gable(R, -w * .36, py, w * .36, y0, zb + 2.4, .7, .3, 'Boards', 'WoodPale', 'y'); B.flight(m, 0, py - .15, zb, 4, .26, 1.8, side='WoodPale')
    a = s * .62; m.box((0, y1 + .9, (zb + H * .55) / 2), (2 * a, 1.9, zb + H * .55), W, None, 'zZ'); gable(R, -a, y1 - .1, a, y1 + 1.85, zb + H * .55, .95, .25, 'Boards', W, 'y'); onion(R, 0, y1 + .9, zb + H * .55 + a * .9, .42, .7)
    if st == 'tent':
        r = s * .98; yc = (y0 + y1) / 2; [R.box((0, sg * ((y1 - y0) / 2 + .2) + yc, zt - .3), (2 * s + .6, .4, 1.0), W) for sg in (-1, 1)]; [R.box((sg * (s + .2), yc, zt - .3), (.4, y1 - y0 + .6, 1.0), W) for sg in (-1, 1)]; hip(R, -s, y0, s, y1, zt + .2, .5, .55, 'Boards', None, 0, 0, .35); R.lathe((0, yc, zt + .5), [(r * .9, 0), (r * .9, 1.6), (r * 1.12, 1.9), (r * 1.12, 2.2)], 'LogWall', 8, flat=True, sharp=2); hh = r * 2.9; R.lathe((0, yc, zt + 2.2), [(r * .9, 0), (r * 1.2, 0), (r * .85, hh * .16), (.42, hh)], rm, 8, flat=True); zz = onion(R, 0, yc, zt + 2.1 + hh, .72, 1.0)
    else: zr = gable(R, -s, y0, s, y1, zt, 1.5, .45, 'Boards', W, 'y'); zz = onion(R, 0, (y0 + y1) / 2, zr - .4, .62, 1.2)
    b.zr = zz; b.meta.update(height=zt, inner=[-s + T, y0 + T, s - T, y1 - T], levels=[zb + .05], type='church', ridge=round(zz, 2), raised=zb); B.door(b, m, 'plain', 0, y0, zb + .02, T, dw, dh, '', tr, W); b.meta['front'] = y0


def stave(b):
    """A stave church: roof above roof, dragons on the ridges."""
    w, d = b.w, b.d; m = b.lv(0); R = b.roof; W = 'WoodTar'; rm = 'Shingle'; T = .2; s = w / 2 - .5; y0, y1 = -d / 2 + .5, d / 2 - 4.6; m.box((0, 0, .2), (w - .4, d - .6, .4), 'Fieldstone', None, 'z')
    box4(m, -s, y0, s, y1, .4, 2.6, W, .15, {'f': [(s, 0, 1.4, 1.9, 'round')]}, None, {'f': [(s, 0, lambda q: ring(q, 1.4, 1.9, 'round', .3, .1, 'Carved'))]}, 'Floorboards'); hip(R, -s, y0, s, y1, 2.6, .9, .35, rm, None, 0, 0, .42); a = s - 1.7; box4(m, -a, y0 + 1.7, a, y1 - 1.7, .4, 6.2, W, T, {'f': [(a, 0, 1.2, 2.1, 'round')]}, None, {}, 'Floorboards'); zr = gable(R, -a, y0 + 1.7, a, y1 - 1.7, 6.2, 1.5, .35, rm, W, 'y'); c = a * .75
    box4(m, -c, y1 - 1.7, c, y1 + 2.6, .4, 4.6, W, T); gable(R, -c, y1 - 1.7, c, y1 + 2.6, 4.6, 1.5, .3, rm, W, 'y'); m.lathe((0, y1 + 2.6, .4), [(c * .8, 0), (c * .8, 2.85), (0, 2.85)], W, 8, arc=(0, math.pi)); R.lathe((0, y1 + 2.6, 3.2), [(c * .7, 0), (c, 0), (0, 2.6)], rm, 8, arc=(0, math.pi)); yc = (y0 + y1) / 2; zz = zr - 2.0
    for q, h in ((1.0, 3.2), (.72, 1.3), (.46, 1.1)): R.box((0, yc, zz + h / 2), (2 * q, 2 * q, h), W, None, 'z'); zz = hip(R, -q, yc - q, q, yc + q, zz + h, 1.3 if q > .5 else 3.2, .3, rm, None, 0, 0, .5 if q > .5 else 1.0)[0]
    for y, sg in ((y0 + 1.5, -1), (y1 - 1.5, 1)): R.tube([(0, y, zr), (0, y + sg * .5, zr + .7), (0, y + sg * 1.0, zr + 1.0), (0, y + sg * 1.35, zr + .8)], [.12, .1, .08, .03], 'WoodDark', 5)
    R.box((0, yc, zz + .4), (.06, .06, 1.0), 'Iron'); b.zr = zz; b.meta.update(height=6.2, inner=[-a + .2, y0 + 1.9, a - .2, y1 - 1.9], levels=[.45], type='church', ridge=round(zz, 2)); doors(b, 0, 1.4, 1.9, y0)
    with b.door.at(0, y0, .42): pane(b.door, 1.4, 1.9, 'round', .08, 'Carved')


# ============================================================================ mosques, baths, tombs
def minaret(b, m, x, y, kind, h, W):
    if kind == 'pencil':
        r = .95; m.box((x, y, h * .14), (2.6, 2.6, h * .28), W, None, 'z'); m.lathe((x, y, h * .28), [(1.3, 0), (r, h * .05), (r, h * .42), (r * 1.6, h * .46), (r * 1.6, h * .46 + .8), (r * 1.45, h * .46 + .8), (r * 1.45, h * .46 + .1), (r * .86, h * .46 + .1), (r * .82, h * .66), (r * 1.0, h * .67)], W, 12, sharp=1.2); m.lathe((x, y, h * .95), [(r * .9, 0), (r * 1.05, 0), (0, h * .28)], 'Lead', 12); m.cyl((x, y, h * 1.22), (x, y, h * 1.22 + 1.2), .05, .02, 'Gold', 5); return h * 1.25
    if kind in ('square', 'sudan'):
        s = 1.9 if h > 10 else 1.3; Wm = W if kind == 'sudan' else 'Ochre' if W == 'Limewash' and h > 12 else W; m.box((x, y, h / 2), (2 * s, 2 * s, h), Wm, None, 'z')
        for f in range(4):
            with m.at(x, y, 0, f * math.pi / 2): m.box((0, -s - .02, h * .62), (s * 1.2, .06, h * .42), 'Carved' if kind == 'square' else Wm, None, 'Y'); [m.box((0, -s - .05, h * q), (.5, .06, .9), 'Dark', None, 'Y') for q in (.3, .62)]; m.box((0, -s - .03, h - .5), (2 * s, .08, .55), 'BlueTile', None, 'Y') if kind == 'square' else None
        X.crown(m, x, y, h, s, Wm, 'step2'); q = s * .5; m.box((x, y, h + 1.6), (2 * q, 2 * q, 2.8), Wm, None, 'z'); return dome(m, x, y, h + 3, q * 1.02, Wm, finial='Gold', seg=10)
    if kind == 'mamluk':
        s = 1.5; m.box((x, y, h * .22), (2 * s, 2 * s, h * .44), W, None, 'z')
        for z0, z1, r, n in ((h * .44, h * .71, 1.15, 8), (h * .71, h * .90, .8, 12)): m.lathe((x, y, z0), [(r, 0), (r, z1 - z0 - .4), (r * 1.6, z1 - z0), (r * 1.6, z1 - z0 + .75), (r * 1.4, z1 - z0 + .75), (r * 1.4, z1 - z0), (0, z1 - z0)], W, n, flat=n == 8, sharp=1.2)
        [m.cyl((x + .55 * math.cos(a), y + .55 * math.sin(a), h * .9), (x + .55 * math.cos(a), y + .55 * math.sin(a), h * .9 + 1.7), .09, .09, 'Marble', 5) for a in [TAU * i / 6 for i in range(6)]]; m.lathe((x, y, h * .9 + 1.7), [(0, 0), (.8, 0), (.85, .15), (.5, .3), (.62, .9), (.3, 1.5), (.08, 1.8), (0, 2.6)], W, 10); return h * .9 + 4.3
    if kind == 'octagon': m.box((x, y, h * .2), (2.6, 2.6, h * .4), W, None, 'z'); m.lathe((x, y, h * .4), [(1.15, 0), (1.0, h * .42), (1.5, h * .46), (1.5, h * .46 + .7), (1.3, h * .46 + .7), (1.3, h * .46), (.7, h * .46), (.65, h * .6)], W, 8, flat=True, sharp=1.2); m.lathe((x, y, h - .12), [(.6, 0), (.8, 0), (.8, .12), (.6, .12)], W, 8, flat=True, sharp=2); return dome(m, x, y, h, .75, W, seg=8)
    if kind == 'stub': m.box((x, y, h * .3), (1.6, 1.6, h * .6), W, None, 'z'); m.lathe((x, y, h * .6), [(.8, 0), (.7, h * .2), (.85, h * .22), (.5, h * .3), (0, h * .42)], W, 10); return h
    if kind == 'twin': r = .75 if h > 6 else .5; m.lathe((x, y, 0), [(r * 1.4, 0), (r * 1.3, h * .3), (r * 1.45, h * .32), (r * 1.1, h * .36), (r, h * .66), (r * 1.4, h * .7), (r * .9, h * .74), (r * .85, h * .95), (r * 1.2, h), (r * .7, h + .4), (0, h + 1.3)], W, 10); return h + 1.6
    if kind == 'corner': r = .75; m.lathe((x, y, 0), [(r * 1.2, 0), (r * 1.1, .5), (r, .6), (r, h * .5), (r * 1.12, h * .52), (r, h * .56), (r, h), (r * 1.15, h), (0, h + .9)], W, 8, flat=True); return h + 1


def mosque(b):
    """Its door in front, its niche at the back: toward Mecca."""
    g = b.k.get; w, d = b.w, b.d; W = g('wall', 'Limewash'); rm = g('roofm', 'Lead'); st = g('style', 'hypo'); H = g('h', 5); mn = g('minaret', 'none'); m = b.lv(0); R = b.roof; T = .5; big = w > 15; tr = 'Trim' if W in B.STONE else 'White'; zz = H; ct = g('court'); x0, x1, y1 = -w / 2 + .2, w / 2 - .2, d / 2 - .6; m.box((0, d / 2 - .45, H * .3), (1.8, .8, H * .6), W, None, 'zy'); k = {'hypo': 'horseshoe' if rm == 'TileGreen' else 'pointed', 'dome': 'pointed', 'sofia': 'round'}.get(st, 'pointed')
    if ct:                                                                           # (a court with arcades before the hall)
        yh = -d / 2 + (d * .46); r = 3.0 if big else 2; hh = H * .8; yc0 = -d / 2 + .3
        for ax, ay, L, rz in ((x0, yc0, x1 - x0, 0), (x1, yc0, yh - yc0, math.pi / 2), (x0, yh, yh - yc0, -math.pi / 2)):
            with m.at(ax, ay, 0, rz): wall(m, L, 0, hh, T, W, B.inside(W), [(L / 2, 0, 2.2 if big else 1.4, min(3.6, hh - .8), k)] if rz == 0 else []); (ring(m.at(L / 2, 0, 0), 2.2 if big else 1.4, min(3.6, hh - .8), k, .35, .12, tr if st != 'hypo' or rm != 'TileGreen' else 'BlueTile'), m.__exit__()) if rz == 0 else None
        for (ax, ay, L, rz) in ((x1 - r, yc0 + r, x1 - x0 - 2 * r, math.pi), (x1 - r, yh, yh - yc0 - r, -math.pi / 2), (x0 + r, yc0 + r, yh - yc0 - r, math.pi / 2)):
            with m.at(ax, ay, 0, rz): X.arcade(m, L, 0, 0, hh, W, tr, k, 3.0, .4)
        for q in ((x0, yc0, x1, yc0 + r), (x0, yc0 + r, x0 + r, yh), (x1 - r, yc0 + r, x1, yh)):
            if rm == 'TileGreen': gable(R, *q, hh, .5, .3, rm, W, 'x' if q[3] - q[1] == r else 'y')
            else: R.box(((q[0] + q[2]) / 2, (q[1] + q[3]) / 2, hh + .1), (q[2] - q[0], q[3] - q[1], .2), 'Limewash' if W == 'Limewash' else 'Slab')
        m.box((0, (yc0 + yh) / 2, .03), (w - 1, yh - yc0, .06), 'Slab', None, 'z'); m.lathe((0, (yc0 + r + yh) / 2, .05), [(1.3, 0), (1.3, .6), (1.05, .6), (1.05, .4), (0, .4)], 'Marble', 8, flat=True, sharp=2); 
        if not rm == 'TileGreen' and big and st != 'gujarat': [m.cyl((1.3 * math.cos(a), (yc0 + r + yh) / 2 + 1.3 * math.sin(a), .6), (1.3 * math.cos(a), (yc0 + r + yh) / 2 + 1.3 * math.sin(a), 2.6), .08, .08, 'Marble', 5) for a in [TAU * i / 6 for i in range(6)]]; dome(R, 0, (yc0 + r + yh) / 2, 2.6, 1.6, 'Lead' if st == 'dome' else 'Limewash', 1.0, seg=8)
        y0 = yh; doors(b, 0, 2.2 if big else 1.4, min(3.6, hh - .8), yc0)
        if g('portal'): m.box((0, yc0 + .2, H * .75), (5.4, 1.2, H * 1.5), W, None, 'z'); (ring(m.at(0, yc0 - .4, 0), 2.6, H * 1.15, 'pointed', .4, .15, 'Trim'), m.box((0, .02, H * .5), (2.6, .1, H), 'Dark', None, 'Y'), m.box((0, -.05, 1.4), (1.5, .1, 2.8), 'Door'), m.__exit__()); X.crown(m, 0, yc0 + .2, H * 1.5, 2.7, W, 'low') if False else m.box((0, yc0 + .2, H * 1.5 + .2), (5.7, 1.5, .4), 'Trim')
    else: y0 = -d / 2 + (min(3.2, d * .24) if g('porch') or st in ('dome', 'tombdome') else .4)
    n = max(3, int((x1 - x0) / 3.6)) | 1; L = x1 - x0; front = [(L * (i + .5) / n, .02, min(2.2, L / n - .9), min(H - .7, 3.6), k) for i in range(n)] if ct or st in ('gujarat', 'bengal', 'barrels', 'hypo') and w > 9 else [(L / 2, .02, 1.4, min(2.6, H - .6), k)]; sl = [((y1 - y0) * (i + .5) / 3, H * .3, .7, min(1.6, H * .4), k) for i in range(3)] if big else [((y1 - y0) / 2, H * .3, .6, 1.1, k)]
    sf = [(q[0], q[1], lambda e, q=q: (ring(e, q[2], q[3], q[4], .12, .05, tr), bars(e, q[2], q[3] * .7, .2, 4, 5, .04, 'WoodDark'))) for q in sl]; box4(m, x0, y0, x1, y1, 0, H, W, T, {'f': front, 'l': sl, 'r': sl}, None, {'f': [(q[0], q[1], lambda e, q=q: ring(e, q[2], q[3], q[4], .16, .06, tr)) for q in front], 'l': sf, 'r': sf}, 'TileFloor' if st != 'sudan' else 'Earth')
    if not ct: doors(b, 0, front[len(front) // 2][2], front[len(front) // 2][3], y0)
    b.meta['inner'] = [x0 + T, y0 + T, x1 - T, y1 - T]; cy = (y0 + y1) / 2
    if H > 8.5:                                                                      # (high walls: rows of arched windows)
        for (ax, ay, LL, rz) in ((x0, y0, x1 - x0, 0), (x1, y0, y1 - y0, math.pi / 2), (x1, y1, x1 - x0, math.pi), (x0, y1, y1 - y0, -math.pi / 2)):
            with m.at(ax, ay, 0, rz):
                nn = max(3, int(LL / 4.4))
                for zf, hh, ww in (((.40, 2.6, 1.3), (.70, 2.6, 1.3)) if st == 'sofia' else ((.66, 2.0, 1.0),)):
                    if rz == 0 and zf < .5: pass
                    [(m.at(LL * (i + .5) / nn, 0, H * zf), ring(m, ww, hh, 'round', .16, .08, tr), pane(m, ww, hh, 'round', -.03, 'Glaze', both=False), bars(m, ww, hh * .75, -.06, 3, 4, .05, tr), m.__exit__()) for i in range(nn)]
                if st == 'sofia': [m.box((LL * i / 5, -.5, H * .36), (1.6, 1.2, H * .72), W, None, 'zY') for i in range(1, 5)]
    if big: [m.cyl((x0 + L * i / 4, y0 + (y1 - y0) * j / 3, 0), (x0 + L * i / 4, y0 + (y1 - y0) * j / 3, H), .22, .2, 'Marble' if W != 'Mud' else 'Mud', 7, False) for i in (1, 2, 3) for j in (1, 2)] if st not in ('dome', 'sofia') else None
    if st in ('dome', 'tombdome', 'sofia'):
        flat(R, x0, y0, x1, y1, H, .3, W, 'none', rm if rm == 'Lead' else 'Limewash'); r = min(L, y1 - y0) * (.40 if st != 'sofia' else .30); q = r * 1.08; h2 = r * .42 if st != 'sofia' else r * .9; R.box((0, cy, H + h2 / 2), (2 * q, 2 * q, h2), W, None, 'z'); zz = dome(R, 0, cy, H + h2, r, rm, r * (.86 if rm == 'Lead' else 1.15), ribs=16 if st == 'tombdome' else 0, drum=r * .28, dmat=W, seg=20)
        if r > 6: nd = 20 if st == 'dome' else 40; rw = r * math.cos(math.pi / 20) / (1 if nd == 20 else math.cos(math.pi / 40)); [R.box((rw * math.cos(a), cy + rw * math.sin(a), H + h2 + r * .15), (.12, .7 if st == 'dome' else .9, r * .17), 'Glaze', (0, 0, a)) for a in [TAU * (i + .5) / nd for i in range(nd)]]
        if big and st == 'dome': [dome(R, i * (L / 2 - r * .42), cy + j * ((y1 - y0) / 2 - r * .42), H, r * .36, rm, r * .3, drum=r * .1, dmat=W, seg=10) for i in (-1, 1) for j in (-1, 1)]; R.lathe((0, y0 + .2 + 0, H + .0), [(0, 0)] * 2, rm, 4) if False else None
        if st == 'sofia': [R.lathe((0, cy + j * q * .98, H), [(a_ * s_, h2 * c_) for a_ in (min(r * .92, (y1 - y0) / 2 - q * .98 - .2),) for s_, c_ in ((1, 0), (1, .32), (.87, .6), (.54, .87), (0, .97))], rm, 12, arc=(0, math.pi) if j > 0 else (math.pi, TAU)) for j in (-1, 1)]; [m.box((i * (w / 2 - 1.2), cy + j * r * .8, H * .55), (3.6, 2.6, H * 1.1), W, None, 'z') for i in (-1, 1) for j in (-1, 1)]
        if g('porch') or st == 'dome':
            yp = -d / 2 + .3; np_ = 5 if big else 3; ph = H * .62; [m.cyl((x0 + .4 + (L - .8) * i / np_, yp + .25, 0), (x0 + .4 + (L - .8) * i / np_, yp + .25, ph - .3), .2, .18, 'Marble', 8) for i in range(np_ + 1)]
            with m.at(x0, yp, 0): wall(m, L, ph * .55, ph, .4, W, W, [(L * (i + .5) / np_, ph * .55, L / np_ - .5, ph * .32, 'pointed') for i in range(np_)], ends=True); [m.box((min(max(L * i / np_, .2), L - .2), .2, ph * .55 - .06), (.56 if 0 < i < np_ else .44, .46, .16), tr) for i in range(np_ + 1)]
            R.box((0, (yp + y0) / 2, ph + .08), (L, y0 - yp, .16), rm if rm == 'Lead' else 'Limewash'); [dome(R, x0 + L * (i + .5) / np_, (yp + y0) / 2, ph + .1, min(L / np_, y0 - yp) * .42, rm, min(L / np_, y0 - yp) * .3, finial='', seg=8) for i in range(np_)]; m.box((0, (yp + y0) / 2, .1), (L, y0 - yp, .2), 'Slab', None, 'z')
    elif st == 'hypo' and rm == 'TileGreen': nb = max(2, int(round((x1 - x0) / 5))); [gable(R, x0 + L * i / nb, y0, x0 + L * (i + 1) / nb, y1, H, .55, .06, rm, W, 'y', verge=.2) for i in range(nb)]; zz = H + L / nb * .3
    elif st == 'hypo': zz = flat(R, x0, y0, x1, y1, H, T, W, 'step' if W == 'AblaqRed' else 'low'); (dome(R, 0, y1 - 3.4, H + .2, 2.3, 'Limewash' if W != 'AblaqRed' else 'Sandstone', 2.6, drum=1.0, dmat=W, seg=14)) if big else None
    elif st == 'sudan':
        zz = flat(R, x0, y0, x1, y1, H, T, W, 'low'); [(m.lathe((i * (L / 2 - .3), j, 0), [(.65, 0), (.5, H), (.42, H + 1.0), (0, H + 1.9)], W, 8)) for i in (-1, -.5, .5, 1) for j in (y0, y1)]; m.box((0, y1 + .1, (H + 3) / 2), (2.4, 1.8, H + 3), W, None, 'z'); m.lathe((0, y1 + .1, H + 3), [(.5, 0), (1.3, 0), (.5, 1.6), (0, 2.2)], W, 8); [m.cyl((x, y1 + .1 - .9 - .35, z), (x, y1 + .1 - .7, z), .05, .05, 'Wood', 4) for x in (-.7, 0, .7) for z in (H + .8, H + 1.8, H + 2.7)]; [m.cyl((x0 + L * i / 9, y0 - .4, H * .75), (x0 + L * i / 9, y0 + .1, H * .75), .05, .05, 'Wood', 4) for i in range(1, 9)]
    elif st == 'barrels': nb = 5; [(barrel(R, x0 + L * i / nb, y0, x0 + L * (i + 1) / nb, y1, H, W, rise=L / nb * .42, ends=W) if i % 2 == 0 else (R.box((x0 + L * (i + .5) / nb, cy, H + .08), (L / nb, y1 - y0, .16), 'Limewash'), dome(R, x0 + L * (i + .5) / nb, cy, H, L / nb * .46, W, L / nb * .5, finial='', seg=10, ribs=10))) for i in range(nb)]; zz = H + 1.6; [dome(R, x0 + L * (i + .5) / nb, cy + j, H, L / nb * .4, W, L / nb * .4, finial='', seg=10) for i in (1, 3) for j in (-(y1 - y0) * .33, (y1 - y0) * .33)]
    elif st == 'gujarat':
        flat(R, x0, y0, x1, y1, H, T, W, 'low'); nb = 3 if big else 1; [dome(R, x0 + L * (i + .5) / nb, cy, H + .15, min(L / nb, y1 - y0) * .34, rm if rm != 'Limewash' else 'Limewash', None, drum=.8, dmat=W, seg=14) for i in range(nb)]; zz = H + 5; m.box((0, y0 - .05, H * .62), (4.4 if big else 2.4, .5, H * 1.24), W, None, 'z'); (ring(m.at(0, y0 - .3, 0), 2.6 if big else 1.3, H * .9, 'pointed', .3, .14, 'Carved'), m.box((0, -.01, H * .42), (2.6 if big else 1.3, .04, H * .8), 'Dark', None, 'Y'), m.__exit__()); [minaret(b, m, sg * (3.0 if big else 1.8), y0 - .1, 'twin', H * 1.75, W) for sg in (-1, 1)]; mn = 'none'
    elif st in ('bengal', 'bengal1'):
        nb = 3 if st == 'bengal' else 1; nn = 10
        with R.at(0, 0, 0):                                                          # (the bowed cornice)
            for y, s in ((y0, 1), (y1, -1)): [R.box((x0 + L * (i + .5) / nn, y, H + .35 - .5 * abs((i + .5) / nn * 2 - 1) ** 2), (L / nn + .02, T, .9), W, None, 'z') for i in range(nn)]
        R.box((0, cy, H + .05), (L - .1, y1 - y0 - .1, .3), 'Limewash'); [dome(R, x0 + L * (i + .5) / nb, cy + j, H + .1, min(L / nb, (y1 - y0) / (2 if nb > 1 else 1)) * .42, 'BrickPink', min(L / nb, y1 - y0) * .32, finial='', seg=12) for i in range(nb) for j in ((-(y1 - y0) * .25, (y1 - y0) * .25) if nb > 1 else (0,))]; zz = H + 2.6; [minaret(b, m, i * (L / 2), y0 if j < 0 else y1, 'corner', H + .6, W) for i in (-1, 1) for j in (-1, 1)]; mn = 'none'
    if mn in ('pencil', 'square', 'mamluk', 'octagon', 'stub'):
        h = {'pencil': 26, 'square': 17, 'mamluk': 26, 'octagon': 15, 'stub': 6}[mn] * (1.0 if big else .55 if mn != 'stub' else 1.0) * (1.6 if st == 'sofia' else 1); P = [(w / 2 - (1.6 if mn != 'square' else 2.0 if big else 1.4), (y0 if not ct else -d / 2 + 2.4) if mn != 'square' or not big else -d / 2 + 2.3)]
        if st == 'sofia': P = [(i * (w / 2 - 1.7), j * (d / 2 - 1.7)) for i in (-1, 1) for j in (-1, 1)][:3]
        for x, y in P: zz = max(zz, minaret(b, m, x, y, mn, h, W))
    b.zr = zz; b.meta.update(height=H, levels=[.05], type='mosque', ridge=round(zz, 2))
    if big and st not in ('dome', 'sofia'): b.meta['pillars'] = [[round(x0 + L * i / 4, 2), round(y0 + (y1 - y0) * j / 3, 2)] for i in (1, 2, 3) for j in (1, 2)]               # (Stage 2.64)
    if not ct:
        q = front[len(front) // 2]
        with b.door.at(0, y0, .02): pane(b.door, q[2], q[3], q[4], T * .5, 'Door')


def court_(R, x, y, z, a, c, W, rm):
    """The light court amid the domes: a lantern over it, open all round between short piers."""
    R.box((x, y, z + .02), (a, c, .06), 'Dark'); q = .3
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            if i or j: R.box((x + i * (a - q) / 2, y + j * (c - q) / 2, z + .6), (q, q, 1.2), W)
    R.box((x, y, z + 1.3), (a + .1, c + .1, .24), W); hip(R, x - a / 2, y - c / 2, x + a / 2, y + c / 2, z + 1.4, .45, .25, rm)


def domed(b):
    """A block of domed rooms: baths, bedestens, hospices."""
    g = b.k.get; w, d = b.w, b.d; W = g('wall'); H = g('h', 5); nx, ny = g('grid', (2, 2)); m = b.lv(0); R = b.roof; T = .6; x0, x1, y0, y1 = -w / 2 + .3, w / 2 - .3, -d / 2 + .3, d / 2 - .3; L = x1 - x0; dw, dh = (1.8, 3.0) if w > 14 else (1.2, 2.3); sl = [((y1 - y0) * (i + .5) / ny, H * .55, .5, .8, 'pointed') for i in range(ny)]; box4(m, x0, y0, x1, y1, 0, H, W, T, {'f': [(L / 2, .02, dw, dh, 'pointed')], 'l': sl, 'r': sl}, None, {'f': [(L / 2, .02, lambda q: (ring(q, dw, dh, 'pointed', .3, .14, 'Trim')))]}, 'Slab'); m.box((0, y0 - .1, (H + .9) / 2 + .3), (dw + 2.0, .5, .01), W) if False else None; flat(R, x0, y0, x1, y1, H, T, W, 'none', g('roofm') if g('roofm') == 'Lead' else 'Limewash')
    for i in range(nx):
        for j in range(ny):
            if g('court') and i == nx // 2 and j == 1: court_(R, 0, (y0 + y1) / 2, H + .18, L / nx * .8, (y1 - y0) / ny * .8, W, g('roofm')); continue
            r = min(L / nx, (y1 - y0) / ny) * .43; r *= 1.0 if not g('small') or (j == 0) else .85; X_, Y_ = x0 + L * (i + .5) / nx, y0 + (y1 - y0) * (j + .5) / ny; zz = dome(R, X_, Y_, H + .1, r, g('roofm'), r * .75, drum=.4, dmat=W, finial='' if g('small') else 'Gold', seg=12)
            if g('small'): [R.blob((X_ + r * .55 * math.cos(a), Y_ + r * .55 * math.sin(a), H + .5 + r * .62), .13, 'Glaze', 5) for a in [TAU * q / 6 for q in range(6)]]
    if g('small'): R.box((x1 - 1, y1 - 1, H + 1.2), (.9, .9, 2.4), W); R.cyl((x1 - 1, y1 - 1, H + 2.4), (x1 - 1, y1 - 1, H + 3), .3, .2, W, 6)
    b.zr = H + 3; b.meta.update(height=H, inner=[x0 + T, y0 + T, x1 - T, y1 - T], levels=[.05], ridge=H + 3); doors(b, 0, dw, dh, y0)
    with b.door.at(0, y0, .02): pane(b.door, dw, dh, 'pointed', T * .5, 'Door')


def tomb(b):
    g = b.k.get; W = g('wall'); H = g('h', 4); s = min(b.w, b.d) / 2 - .3; m = b.lv(0); R = b.roof; rm = g('roofm'); box4(m, -s, -s, s, s, 0, H, W, .45, {'f': [(s, .02, 1.1, 2.1, 'pointed')], 'l': [(s, H * .4, .6, 1.0, 'pointed')], 'r': [(s, H * .4, .6, 1.0, 'pointed')]}, None, {'f': [(s, .02, lambda q: ring(q, 1.1, 2.1, 'pointed', .22, .08, 'Trim' if W != 'Limewash' else 'White'))]}, 'Slab'); R.box((0, 0, H + .1), (2 * s + .2, 2 * s + .2, .2), W); [R.cyl((i * s * .85, j * s * .85, H + .2), (i * s * .85, j * s * .85, H + .9), .2, .02, W, 4) for i in (-1, 1) for j in (-1, 1)]; zz = dome(R, 0, 0, H + .1, s * .84, rm, s * (1.25 if g('ribs') else .95), ribs=18 if g('ribs') else 0, drum=s * .35, dmat=W, seg=18 if g('ribs') else 12); b.zr = zz; b.meta.update(height=H, inner=[-s + .45] * 2 + [s - .45] * 2, levels=[.05], ridge=round(zz, 2)); doors(b, 0, 1.1, 2.1, -s)
    with b.door.at(0, -s, .02): pane(b.door, 1.1, 2.1, 'pointed', .2, 'Door')


def pillar_tomb(b): W = 'CoralRag'; m = b.lv(0); h = b.k.get('h', 6); m.box((0, 0, .8), (4.2, 3.6, 1.6), W, None, 'z'); [m.box((0, -1.82, .85), (.9 * q, .06, .9), 'White', None, 'Y') for q in (1,)]; [m.box((i * 1.4, -1.82, .85), (.8, .06, .8), 'White', None, 'Y') for i in (-1, 1)]; [m.cyl((i * 1.95, j * 1.65, 1.6), (i * 1.95, j * 1.65, 2.5), .2, .02, W, 4) for i in (-1, 1) for j in (-1, 1)]; m.lathe((0, 1.0, 1.6), [(.5, 0), (.42, h - 2), (.55, h - 1.9), (.4, h - 1.6), (0, h - 1.3)], W, 10, flute=lambda a: 1 + .05 * math.cos(a * 8)); [m.cyl((.0, 1.0 - .46, 2.6 + i * .8), (0, 1.0 - .5, 2.6 + i * .8), .16, .16, 'Glaze', 8) for i in range(3)]; b.zr = h; b.meta.update(height=1.6, solid=1, inner=[0] * 4, ridge=h); doors(b, 0, 1, 1)
