"""Stage 2.32: how the buildings of the culture kits are put together. A building is a table of parts, the same as the walkable town wants them
(tools/blender/build_town_kit.py): its storeys L0, L1..., Roof, Door, and where its floors, rooms, door and stairs are (meta).
    house    nearly everything people live and work in: storeys of walls with their windows, on a footing or on posts, under a roof
    others.py   round huts, longhouses, churches, mosques, temples, pyramids, gates, sheds...
Local measure: metres, x to the right of someone facing the building, front toward -y, z up; the plot is w by d about the middle."""
import math, random, zlib
from mesh import Mesh, TAU
from materials import MATS

THIN = {'Weave', 'WeaveDark', 'ReedMat', 'Reeds', 'PalmWall', 'Bamboo', 'Wattle', 'Hide', 'Birchbark', 'ElmBark', 'GrassWall', 'Bark'}
WOODEN = {'Boards', 'Wood', 'WoodDark', 'WoodRed', 'WoodPale', 'WoodGrey', 'Tarred', 'BoardsV', 'BoardsRed', 'WoodRedWall', 'OchreBoards', 'WoodTar', 'WoodGreyWall', 'CarvedWall', 'LacquerWall', 'Carved', 'CarvedTeak'}
THATCH = {'Thatch', 'ThatchDark', 'ThatchGold', 'PalmThatch', 'GrassThatch', 'Turf', 'ReedMat', 'Reeds', 'Leafy'}
STONE = {'Ashlar', 'Sandstone', 'Ablaq', 'AblaqRed', 'WhiteStone', 'Granite', 'CoralRag', 'Rubble', 'Fieldstone', 'IncaStone', 'Brick', 'BrickDark', 'BrickPink', 'BrickYellow', 'BrickGrey', 'Laterite', 'Ablaqtr', 'Basalt'}
RIDGE = {'RoofTile': 'Terracotta', 'RoofTileOld': 'Terracotta', 'PanTile': 'Terracotta', 'FlatTile': 'Terracotta', 'TileGrey': 'RidgeGrey', 'TileGreen': 'LacquerGreen', 'TileYellow': 'Yellow', 'Slate': 'RidgeGrey', 'StoneSlate': 'RidgeGrey', 'Lead': 'RidgeGrey', 'Shingle': 'WoodGrey', 'Boards': 'WoodGrey', 'CypressBark': 'WoodDark'}


def thick(mat): return 0.10 if mat in THIN else 0.18 if mat in WOODEN else 0.24 if mat == 'LogWall' else 0.42 if mat in ('Mud', 'MudBrick', 'RedClay', 'CoralRag', 'Turf', 'Rubble', 'Fieldstone', 'IncaStone') else 0.34
def inside(mat): return mat if mat in THIN or mat in ('LogWall', 'IncaStone') else 'Boards' if mat in WOODEN else 'Mud' if mat in ('Mud', 'MudBrick', 'RedClay', 'Daub') else 'Limewash'


class Building:
    def __init__(s, spec, rows=False):
        global ROOF
        s.spec = spec; s.w, s.d = spec['w'], spec['d']; s.k = spec['kw']; s.L = [Mesh()]; s.roof = ROOF = Mesh(); s.door = Mesh(); s.rows = rows; s.r = random.Random(zlib.crc32(spec['name'].encode())); s.tail = 0.0
        s.meta = {'size': [s.w, s.d], 'inner': None, 'levels': [0.12], 'height': 3.0, 'doors': [], 'door': None, 'stairs': [], 'type': 'house', 'group': spec['group']}
    def lv(s, k):
        while len(s.L) <= k: s.L.append(Mesh())
        return s.L[k]
    def x(s, name): return name in s.k.get('x', ())
    def objects(s):
        n = s.spec['name']; return [('%s_L%d' % (n, i), m) for i, m in enumerate(s.L)] + [(n + '_Roof', s.roof), (n + '_Door', s.door)]


# ============================================================================ walls
def arch(kind, e):
    """How high the head of an opening stands at e (-1..1 across it), 0..1 of its rise."""
    a = abs(e)
    if kind == 'round' or kind == 'horseshoe': return math.sqrt(max(0, 1 - a * a))
    if kind == 'pointed': return (math.sqrt(max(0, 1 - ((a + 0.5) / 1.5) ** 2))) / math.sqrt(1 - (0.5 / 1.5) ** 2)
    if kind == 'ogee': return max(0.0, (1 - a) ** 0.62 * 0.72 + 0.28 * (1 - a) ** 4)
    if kind == 'seg': return math.sqrt(max(0, 1 - a * a * 0.99))
    if kind == 'corbel': return 1 - a
    return 1.0


RISE = {'round': 0.5, 'horseshoe': 0.58, 'pointed': 0.82, 'ogee': 0.9, 'seg': 0.18, 'corbel': 0.7}


def wall(m, L, z0, z1, T, outer, inner, holes=(), reveal=None, back=True, ends=False):
    """A wall in its own frame: along x from 0 to L, its face at y = 0 looking toward -y, T thick. holes: [middle, sill, width, height, head]."""
    H = [(h[0] - h[2] / 2, h[0] + h[2] / 2, h[1], h[1] + h[3], h[4] if len(h) > 4 else '') for h in holes]; xs = sorted({0.0, L} | {round(v, 4) for h in H for v in h[:2] if 0 < v < L}); rev = reveal or outer; cols = []
    for a, b in zip(xs, xs[1:]):
        c = (a + b) / 2; cut = sorted((h[2], h[3]) for h in H if h[0] < c < h[1]); z = z0; sp = []
        for p, q in cut:
            if p > z + 1e-4: sp.append((z, p))
            z = max(z, q)
        if z < z1 - 1e-4: sp.append((z, z1))
        if cols and cols[-1][2] == sp: cols[-1][1] = b
        else: cols.append([a, b, sp])
    for a, b, sp in cols:
        for p, q in sp:
            if ends and a == 0.0: m.quad((0, T, p), (0, 0, p), (0, 0, q), (0, T, q), outer)
            if ends and b == L: m.quad((L, 0, p), (L, T, p), (L, T, q), (L, 0, q), outer)
            m.quad((a, 0, p), (b, 0, p), (b, 0, q), (a, 0, q), outer)
            if back: m.quad((b, T, p), (a, T, p), (a, T, q), (b, T, q), inner)
    for a, b, p, q, k in H:
        w = b - a; r = min(RISE.get(k, 0) * w, q - p); s = q - r; c = (a + b) / 2; t = 0.0
        if k == 'trap':                                                            # (leaning jambs)
            t = 0.12 * w
            for x, y0, sg in ((a, 0, 1), (b, 0, -1)):
                for y, mt, f in ((0, outer, 1), (T, inner, -1)):
                    tri = [(x, y, p), (x + sg * t, y, q), (x, y, q)]; m.poly(tri if sg * f > 0 else tri[::-1], mt) if y == 0 or back else None
        for x, xt, sg in ((a, a + t, 1), (b, b - t, -1)):
            f = [(x, 0, p), (x, T, p), (xt, T, s), (xt, 0, s)]; m.poly(f if sg > 0 else f[::-1], rev)
        m.quad((a, 0, p), (b, 0, p), (b, T, p), (a, T, p), rev)
        if not r: m.quad((a + t, T, q), (b - t, T, q), (b - t, 0, q), (a + t, 0, q), rev); continue
        n = 6 if w < 1.4 else 10; P = [(c + w / 2 * (-1 + 2 * i / n), s + r * arch(k, -1 + 2 * i / n)) for i in range(n + 1)]
        for (xa, za), (xb, zb) in zip(P, P[1:]):
            if q - min(za, zb) > 1e-3:
                m.poly([v for v in ((xa, 0, za), (xb, 0, zb), (xb, 0, q), (xa, 0, q))], outer)
                if back: m.poly([(xb, T, zb), (xa, T, za), (xa, T, q), (xb, T, q)], inner)
            m.quad((xa, T, za), (xb, T, zb), (xb, 0, zb), (xa, 0, za), rev)


def ring(m, w, h, k, t, out, mat, z=0.0, foot=False):
    """A moulding round an opening w by h, its head of kind k; t wide, standing `out` before the wall. Middle of the opening at x = 0."""
    r = RISE.get(k, 0) * w; s = h - r
    for sg in (1, -1): m.box((sg * (w / 2 + t / 2), -out / 2 + 0.02, z + s / 2), (t, out + 0.04, s), mat, None, 'Yz')
    if not r: m.box((0, -out / 2 + 0.02, z + h + t / 2), (w + 2 * t, out + 0.04, t), mat, None, 'Y')
    else:
        n = 8; P = [(w / 2 * (-1 + 2 * i / n), s + r * arch(k, -1 + 2 * i / n)) for i in range(n + 1)]; Q = [((w / 2 + t) * (-1 + 2 * i / n), s + (r + t) * arch(k, -1 + 2 * i / n)) for i in range(n + 1)]
        for i in range(n):
            a, b, c, d = P[i], P[i + 1], Q[i + 1], Q[i]; m.poly([(a[0], -out, z + a[1]), (b[0], -out, z + b[1]), (c[0], -out, z + c[1]), (d[0], -out, z + d[1])], mat); m.poly([(d[0], -out, z + d[1]), (c[0], -out, z + c[1]), (c[0], 0, z + c[1]), (d[0], 0, z + d[1])], mat); m.poly([(b[0], -out, z + b[1]), (a[0], -out, z + a[1]), (a[0], 0.05, z + a[1]), (b[0], 0.05, z + b[1])], mat)
    if foot: m.box((0, -out / 2 - 0.02, z - t / 2), (w + 2.4 * t, out + 0.08, t), mat, None, 'Y')


def pane(m, w, h, k, y, mat, z=0.0, both=True):
    """What fills an opening."""
    r = RISE.get(k, 0) * w; s = h - r; P = [(-w / 2, y, z), (w / 2, y, z)]
    if r: n = 6; P += [(w / 2 * (1 - 2 * i / n), y, z + s + r * arch(k, 1 - 2 * i / n)) for i in range(n + 1)]
    else: P += [(w / 2, y, z + h), (-w / 2, y, z + h)]
    m.poly(P, mat, None, None, both)


def bars(m, w, h, y, nx, nz, t, mat, z=0.0):
    for i in range(1, nx): m.box((-w / 2 + w * i / nx, y, z + h / 2), (t, t, h), mat, None, 'zZ')
    for i in range(1, nz): m.box((0, y, z + h * i / nz), (w, t, t), mat, None, 'xX')


# ============================================================================ windows: [width, height, sill, head], and what is set in them
WIN = {'none': None, 'small': (0.62, 0.74, 1.15, ''), 'shutter': (0.86, 1.25, 0.95, ''), 'cross': (1.05, 1.55, 0.80, ''), 'leaded': (1.55, 1.00, 0.98, ''), 'gothic': (0.86, 1.70, 0.70, 'ogee'), 'bifora': (1.45, 1.95, 0.80, 'round'), 'lancet': (0.90, 2.6, 1.2, 'pointed'), 'arch': (0.90, 1.55, 0.85, 'round'),
       'lattice': (0.95, 1.25, 0.90, ''), 'mash': (0.90, 1.20, 1.00, ''), 'slit': (0.26, 0.90, 1.65, ''), 'slit2': (0.34, 0.62, 1.55, ''), 'smallhigh': (0.52, 0.56, 1.75, ''), 'wood': (0.90, 1.00, 0.90, ''), 'prop': (1.00, 0.80, 0.80, ''), 'shoji': (1.50, 1.30, 0.55, ''), 'paper': (1.05, 1.25, 0.60, ''), 'carved': (0.72, 0.88, 0.95, ''), 'hatch': (1.05, 1.50, 0.35, ''), 'trap': (0.62, 0.80, 1.05, 'trap'), 'perp': (1.6, 2.6, 1.1, 'seg')}


GLAZED = True; ROOF = None          # (build_kits.py: whether these people have panes in their small windows; and the roof of what is being built)


def window(m, kind, T, trim, wallm):
    """In the frame of the middle of an opening's sill, on the face of the wall."""
    w, h, _, k = WIN[kind]; y = T * 0.55
    attic = m is ROOF                                                               # (nobody has a room up there: it stays dark)
    if kind == 'small': (pane(m, w, h, k, y, 'Dark') if attic else (pane(m, w, h, k, y, 'Window'), bars(m, w, h, y - .02, 2, 2, .04, 'Wood')) if GLAZED else bars(m, w, h, y - .02, 4, 4, .035, 'WoodDark')); ring(m, w, h, k, 0.09, 0.03, trim); m.box((-w / 2 - 0.02, -0.17, h / 2), (0.05, 0.34, h), 'WoodDark')
    elif kind == 'shutter':
        pane(m, w, h, k, y, 'Window'); bars(m, w, h, y - 0.02, 2, 3, 0.05, 'Wood'); ring(m, w, h, k, 0.10, 0.03, trim, foot=True)
        for sg in (1, -1): m.box((sg * (w / 2 + 0.10 + w * 0.25), -0.05, h / 2), (w * 0.48, 0.05, h), 'LacquerGreen' if wallm in ('PinkWash', 'Ochre', 'Limewash') else 'Wood', None, 'Y')
    elif kind == 'cross': pane(m, w, h, k, y, 'Glaze'); m.box((0, y - 0.05, h / 2), (0.12, 0.12, h), trim, None, 'zZ'); m.box((0, y - 0.05, h * 0.62), (w, 0.12, 0.12), trim, None, 'xX'); ring(m, w, h, k, 0.12, 0.05, trim, foot=True)
    elif kind == 'leaded':
        pane(m, w, h, k, y, 'Glaze'); bars(m, w, h, y - 0.05, 4, 1, 0.08, trim); ring(m, w, h, k, 0.09, 0.05, trim, foot=True)
    elif kind in ('gothic', 'arch'): pane(m, w, h, k, y, 'Glaze'); bars(m, w, h * 0.68, y - 0.03, 2, 2, 0.05, 'Wood'); ring(m, w, h, k, 0.13, 0.05, trim, foot=True)
    elif kind == 'bifora':
        pane(m, w, h, k, y, 'Glaze'); ring(m, w, h, k, 0.14, 0.05, trim, foot=True); s = h - w * 0.5
        m.cyl((0, y - 0.1, 0), (0, y - 0.1, s), 0.06, 0.06, 'TrimWhite', 6, False); m.box((0, y - 0.1, s + 0.05), (0.2, 0.16, 0.1), 'TrimWhite')
        for sg in (1, -1):
            with m.at(sg * w / 4, y - 0.09, 0): ring(m, w / 2 - 0.1, s + 0.22, 'round', 0.07, 0.04, trim)
    elif kind in ('lancet', 'perp'):
        pane(m, w, h, k, y, 'Glaze'); n = 2 if kind == 'lancet' else 3; s = h - RISE[k] * w
        for i in range(1, n): m.box((-w / 2 + w * i / n, y - 0.06, s / 2 + (0.3 if kind == 'lancet' else 0.1)), (0.10, 0.10, s + (0.6 if kind == 'lancet' else 0.2)), trim, None, 'zZ')
        if kind == 'perp': m.box((0, y - 0.06, s * 0.55), (w, 0.10, 0.10), trim, None, 'xX')
        ring(m, w, h, k, 0.14, 0.05, trim, foot=True)
    elif kind == 'lattice': bars(m, w, h, y - 0.03, 5, 6, 0.045, 'WoodDark'); ring(m, w, h, k, 0.09, 0.05, trim, foot=True)
    elif kind == 'mash': bars(m, w, h, y - 0.05, 5, 6, 0.045, 'WoodDark'); ring(m, w, h, k, 0.10, 0.06, 'Carved', foot=True)
    elif kind in ('slit', 'slit2'): (pane(m, w, h, k, y, 'Dark') if attic else None); ring(m, w, h, k, 0.07, 0.02, trim if kind == 'slit2' else wallm)
    elif kind == 'smallhigh': bars(m, w, h, y - 0.05, 4, 3, 0.04, 'Iron'); (pane(m, w, h, k, y + 0.05, 'Dark') if attic else None); ring(m, w, h, k, 0.08, 0.03, 'White')
    elif kind == 'wood': bars(m, w, h, y - 0.02, 6, 2, 0.05, trim); ring(m, w, h, k, 0.10, 0.05, trim, foot=True)
    elif kind == 'prop':                                                           # (a flap hung from its head and propped out)
        a = 0.95; l = h + 0.08; c = (0, -0.02 - math.sin(a) * l / 2, h + 0.04 - math.cos(a) * l / 2); m.box(c, (w + 0.12, 0.05, l), 'WeaveDark' if wallm in THIN else 'Boards', (-a, 0, 0)); m.cyl((w * 0.3, -0.05, -0.02), (w * 0.3, -math.sin(a) * l * 0.9 - 0.02, h + 0.05 - math.cos(a) * l * 0.9), 0.02, 0.02, 'BambooPole', 4); m.box((0, -0.02, -0.03), (w + 0.1, 0.12, 0.07), trim)
    elif kind in ('shoji', 'paper'):
        pane(m, w, h, k, y, 'Paper'); n = 6 if kind == 'shoji' else 5; bars(m, w, h, y - 0.03, n, 4 if kind == 'shoji' else 6, 0.03, 'WoodDark'); m.box((0, y - 0.03, h / 2), (0.07, 0.06, h), 'WoodDark', None, 'zZ'); ring(m, w, h, k, 0.10, 0.04, 'WoodDark', foot=True)
    elif kind == 'carved':
        pane(m, w, h, k, y, 'Window'); bars(m, w, h, y - 0.02, 2, 2, 0.05, 'WoodPale'); ring(m, w, h, k, 0.13, 0.05, 'WoodPale', foot=True); m.poly([(-w / 2 - 0.2, -0.06, h + 0.13), (w / 2 + 0.2, -0.06, h + 0.13), (0, -0.06, h + 0.42)], 'WoodPale')
    elif kind == 'hatch':
        pane(m, w, h, k, y - 0.03, 'Door')
        for z in (0.25, 0.75): m.box((0, y - 0.06, h * z), (w * 0.94, 0.04, 0.09), 'Iron', None, 'xX')
        ring(m, w, h, k, 0.10, 0.03, trim)
    elif kind == 'trap': (pane(m, w, h, '', T * 0.8, 'Dark') if attic else None); m.box((0, -0.0, h + 0.09), (w + 0.24, 0.05, 0.18), trim)


# ============================================================================ doors
def door(b, m, kind, x, y, z, T, w, h, k, trim, wallm):
    """The frame in the building, the leaf in its own part. (x, y, z): the middle of the sill on the face of the wall."""
    b.meta['doors'].append({'x': round(x - w / 2, 3), 'w': w, 'h': h, 'dir': 1}); b.meta['door'] = b.meta['door'] or [round(x, 3), w, h]
    with m.at(x, y, z):
        if kind == 'gothic': ring(m, w, h, k, 0.20, 0.10, trim); ring(m, w + 0.4, h + 0.2, k, 0.10, 0.05, trim)
        elif kind == 'carved': ring(m, w, h, k, 0.24, 0.07, 'Carved'); m.box((0, -0.06, h + 0.36), (w + 0.7, 0.16, 0.14), 'Carved')
        elif kind == 'studded': ring(m, w, h, k, 0.16, 0.05, trim)
        elif kind == 'curtain': m.box((0, -0.02, h + 0.05), (w + 0.2, 0.08, 0.10), 'Wood')
        elif kind == 'trap': m.box((0, -0.01, h + 0.13), (w + 0.34, 0.06, 0.26), trim)
        else: ring(m, w, h, k, 0.12, 0.05, trim)
    D = b.door
    if kind == 'none': return
    with D.at(x, y, z):
        yy = T * 0.45
        if kind == 'curtain':
            D.quad((-w / 2, yy, h * 0.16), (w * 0.18, yy - 0.05, h * 0.10), (w * 0.26, yy, h), (-w / 2, yy, h), 'ReedMat', None, True); return
        if kind == 'paper': pane(D, w, h, k, yy, 'Paper'); bars(D, w, h, yy - 0.03, 6, 6, 0.03, 'WoodDark'); D.box((0, yy - 0.03, h * 0.14), (w, 0.05, h * 0.28), 'Boards'); return
        if kind == 'panel':
            for i in range(4): D.box((-w / 2 + w * (i + 0.5) / 4, yy, h / 2), (w / 4 - 0.03, 0.06, h), 'WoodDark'); D.box((-w / 2 + w * (i + 0.5) / 4, yy - 0.04, h * 0.7), (w / 4 - 0.12, 0.03, h * 0.45), 'Paper', None, 'Y')
            return
        r = RISE.get(k, 0) * w
        for y_, s in ((yy, 1),): pane(D, w, h, k, y_, 'Door', 0.0, True)
        D.box((0, yy, (h - r) / 2), (w, 0.07, h - r), 'Door', None, 'zZ')
        for q in (0.22, 0.72): D.box((0, yy - 0.05, (h - r) * q), (w * 0.92, 0.03, 0.09), 'Iron' if kind != 'carved' else 'Bronze', None, 'xXY')
        if kind in ('studded', 'carved'):
            for i in range(3):
                for j in range(4): D.box((-w / 2 + w * (i + 0.5) / 3, yy - 0.05, (h - r) * (j + 0.5) / 4), (0.07, 0.05, 0.07), 'Bronze', None, 'Y')
        D.torus((w * 0.3, yy - 0.047, h * 0.45), 0.08, 0.015, 'Iron', 8, 4)


# ============================================================================ roofs
def slope(m, E0, E1, R1, R0, mat, th=0.12, curve=0.0, lift=0.0, under=None, nx=1, ns=1, edges='evn'):
    """One slope of a roof, from its eave E0-E1 to its ridge R0-R1. curve: how it sags; lift: how its eave turns up at the corners."""
    if curve and ns == 1: ns = 5
    if lift and nx == 1: nx = 8
    lerp = lambda a, b, t: tuple(a[i] + (b[i] - a[i]) * t for i in range(3)); rise = (R0[2] + R1[2] - E0[2] - E1[2]) / 2
    def pt(i, j, dz=0.0):
        e, s = i / nx, j / ns; p = lerp(lerp(E0, E1, e), lerp(R0, R1, e), s); q = abs(2 * e - 1); return (p[0], p[1], p[2] - curve * rise * 1.6 * s * (1 - s) + lift * q ** 3 * (1 - s) ** 2 + dz)
    LX = math.dist(E0, E1); LS = math.dist(lerp(E0, E1, 0.5), lerp(R0, R1, 0.5)); sc = MATS[mat]['m']; LR = math.dist(R0, R1); sh = lambda e, s: ((e - 0.5) * (LX + (LR - LX) * s) + LX / 2) / sc
    G = [[pt(i, j) for i in range(nx + 1)] for j in range(ns + 1)]; m.grid(G, mat, lambda j, i: (sh(i / nx, j / ns), j / ns * LS / sc))
    u = under or ('Boards' if mat not in THATCH else mat); B = [[pt(i, j, -th) for i in range(nx, -1, -1)] for j in range(ns + 1)]; su = MATS[u].get('m', 2.0); m.grid(B, u, lambda j, i: ((1 - i / nx) * LX / su, j / ns * LS / su))
    for i in range(nx): a, b_ = pt(i, 0, -th), pt(i + 1, 0, -th); m.quad(a, b_, pt(i + 1, 0), pt(i, 0), mat if mat in THATCH else 'WoodDark')
    if 'n' in edges:                                                               # (its upper edge: seen where nothing joins it there)
        for i in range(nx): m.quad(pt(i + 1, ns, -th), pt(i, ns, -th), pt(i, ns), pt(i + 1, ns), mat if mat in THATCH else 'WoodDark')
    if 'v' in edges:
        for j in range(ns): m.quad(pt(nx, j, -th), pt(nx, j + 1, -th), pt(nx, j + 1), pt(nx, j), mat if mat in THATCH else 'WoodDark'); m.quad(pt(0, j + 1, -th), pt(0, j, -th), pt(0, j), pt(0, j + 1), mat if mat in THATCH else 'WoodDark')
    return pt


def tk(mat): return 0.26 if mat in THATCH else 0.12


def ridge(m, a, b, mat, r=0.11, lift=0.0):
    k = RIDGE.get(mat)
    if mat in THATCH: m.cyl(a, b, 0.17, 0.17, mat, 6); return
    if not lift: m.cyl(a, b, r, r, k or 'Mortar', 6); return
    P = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t + lift * abs(2 * t - 1) ** 2.5) for t in [i / 6 for i in range(7)]]
    for p, q in zip(P, P[1:]): d = math.atan2(q[2] - p[2], math.dist(p[:2], q[:2])); m.box(((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, (p[2] + q[2]) / 2 + r * 0.6), (math.dist(p, q) + 0.02, r * 1.6, r * 2.6) if abs(a[0] - b[0]) > abs(a[1] - b[1]) else (r * 1.6, math.dist(p, q) + 0.02, r * 2.6), k or 'Mortar', (0, -d, 0) if abs(a[0] - b[0]) > abs(a[1] - b[1]) else (d, 0, 0))


def gable(m, x0, y0, x1, y1, z, pitch, eave, mat, gmat, axis='x', curve=0.0, verge=None, lift=0.0, sway=0.0, wallT=0.2, ends=True, lean=0.0):
    """A roof of two slopes; axis: which way its ridge runs. Returns the height of the ridge."""
    if axis == 'y':
        with m.at((x0 + x1) / 2, (y0 + y1) / 2, 0, math.pi / 2): return gable(m, -(y1 - y0) / 2, -(x1 - x0) / 2, (y1 - y0) / 2, (x1 - x0) / 2, z, pitch, eave, mat, gmat, 'x', curve, verge, lift, sway, wallT, ends, lean)
    v = eave * 0.6 if verge is None else verge; h = (y1 - y0) / 2; rise = h * pitch; yc = (y0 + y1) / 2; th = tk(mat); zr = z + rise + th; ze = z + th - eave * pitch * (1 - 1.4 * curve); X0, X1 = x0 - v, x1 + v; q = lean * (x1 - x0)
    slope(m, (X0, y0 - eave, ze), (X1, y0 - eave, ze), (X1 + q, yc, zr), (X0 - q, yc, zr), mat, th, curve, lift, nx=8 if sway or lift else 1); slope(m, (X1, y1 + eave, ze), (X0, y1 + eave, ze), (X0 - q, yc, zr), (X1 + q, yc, zr), mat, th, curve, lift, nx=8 if lift else 1); ridge(m, (X0 - q, yc, zr + 0.02), (X1 + q, yc, zr + 0.02), mat, lift=lift * 0.6)
    if ends and gmat:
        n = 5 if curve else 1; full = rise + eave * pitch * (1 - 1.4 * curve)
        def top(s): t = (eave + h * s) / (eave + h); return ze - th + (zr - ze) * t - curve * (zr - ze) * 1.6 * t * (1 - t)
        P = [(y0 + h * i / n, top(i / n)) for i in range(n + 1)]; P += [(y1 - (a - y0), c) for a, c in P[-2::-1]]
        for x, sg in ((x0, -1), (x1, 1)):
            for xx, s2 in ((x, sg), (x - sg * wallT, -sg)):
                f = [(xx, a, c) for a, c in P]; f = ([(xx, y0, z)] if P[0][1] > z + 0.01 else []) + f + ([(xx, y1, z)] if P[0][1] > z + 0.01 else [])
                if not curve: m.poly(f[::-1] if s2 > 0 else f, gmat); continue
                c_ = (xx, yc, f[0][2])                                              # (a sagging roof: its gable is hollow at the sides, so it is laid out from the middle of its foot)
                for p_, q_ in zip(f, f[1:]): m.poly([c_, q_, p_] if s2 > 0 else [c_, p_, q_], gmat)
            zb = z if P[0][1] > z + 0.01 else P[0][1]; xi = x - sg * wallT; f = [(x, y0, zb), (x, y1, zb), (xi, y1, zb), (xi, y0, zb)]; m.poly(f if sg < 0 else f[::-1], gmat)      # (closed below: over an open hall one looks up into it)
    return zr


def hip(m, x0, y0, x1, y1, z, pitch, eave, mat, frac=None, curve=0.0, lift=0.0, s1=1.0, cap=True, th=None):
    """A roof falling to all four sides. s1 < 1: cut off below its ridge (the next roof stands on it). Returns [the top, the rectangle there]."""
    w, d = x1 - x0, y1 - y0; th = tk(mat) if th is None else th; h = min(w, d) / 2; rise = h * pitch; X0, X1, Y0, Y1 = x0 - eave, x1 + eave, y0 - eave, y1 + eave; ze = z + th - eave * pitch * (1 - 1.4 * curve); H = h + eave; zt = ze + (z + th + rise - ze) * s1; k = H * s1
    if frac is not None and s1 == 1.0: a, b = (w * frac / 2, 0) if w >= d else (0, d * frac / 2); cx, cy = (x0 + x1) / 2, (y0 + y1) / 2; R = (cx - a, cy - b, cx + a, cy + b)
    else: R = (X0 + k, Y0 + k, X1 - k, Y1 - k)
    if R[2] < R[0]: c = (R[0] + R[2]) / 2; R = (c, R[1], c, R[3])
    if R[3] < R[1]: c = (R[1] + R[3]) / 2; R = (R[0], c, R[2], c)
    C = [((X0, Y0), (X1, Y0), (R[2], R[1]), (R[0], R[1])), ((X1, Y0), (X1, Y1), (R[2], R[3]), (R[2], R[1])), ((X1, Y1), (X0, Y1), (R[0], R[3]), (R[2], R[3])), ((X0, Y1), (X0, Y0), (R[0], R[1]), (R[0], R[3]))]
    for a, b, c, e in C: slope(m, (*a, ze), (*b, ze), (*c, zt), (*e, zt), mat, th, curve, lift, edges='')
    if s1 < 1.0: m.poly([(R[0], R[1], zt - 0.01), (R[2], R[1], zt - 0.01), (R[2], R[3], zt - 0.01), (R[0], R[3], zt - 0.01)], mat if mat == 'Lead' else 'Boards', None, None, True)      # (closed where it is cut off: one saw into it round the foot of the next storey)
    if cap:
        n = 4 if curve or lift else 1; rise_ = zt - ze
        for a, _, _, e in C:                                                       # (the hips)
            P = [(a[0] + (e[0] - a[0]) * s, a[1] + (e[1] - a[1]) * s, ze + rise_ * s - curve * rise_ * 1.6 * s * (1 - s) + lift * (1 - s) ** 2 + 0.03) for s in [i / n for i in range(n + 1)]]
            if mat not in THATCH: m.tube(P, 0.09, RIDGE.get(mat, 'Mortar'), 5)
        if s1 == 1.0 and (R[2] - R[0] > 0.3 or R[3] - R[1] > 0.3): ridge(m, (R[0], R[1], zt + 0.02), (R[2], R[3], zt + 0.02), mat, lift=lift * 0.5)
    return zt, R


def irimoya(m, x0, y0, x1, y1, z, pitch, eave, mat, gmat='Limewash', curve=0.3, lift=0.3, s1=0.45, axis='x'):
    """The hipped roof with a gable standing on it, of China, Korea and Japan."""
    if axis == 'y':
        with m.at((x0 + x1) / 2, (y0 + y1) / 2, 0, math.pi / 2): return irimoya(m, -(y1 - y0) / 2, -(x1 - x0) / 2, (y1 - y0) / 2, (x1 - x0) / 2, z, pitch, eave, mat, gmat, curve, lift, s1)
    zt, R = hip(m, x0, y0, x1, y1, z, pitch * 0.82, eave, mat, None, curve * 0.7, lift, s1); return gable(m, R[0] - 0.02, R[1], R[2] + 0.02, R[3], zt - tk(mat), pitch * 1.18, 0.02, mat, gmat, 'x', curve * 0.45, 0.45, 0.0, wallT=0.1)


def flat(m, x0, y0, x1, y1, z, T, mat, para, floor='Limewash', beams=False):
    floor = floor if floor != 'Limewash' else 'Slab' if mat in STONE and mat not in ('CoralRag', 'Limewash') else 'Mud' if mat in ('Mud', 'MudBrick', 'RedClay') else 'Stucco' if mat == 'Stucco' else 'Daub' if mat in ('Ochre', 'RedWash', 'PinkWash') else floor
    """A terrace, its parapet: 'low', 'cren', 'step', 'pal' (palmettes), 'none'."""
    m.box(((x0 + x1) / 2, (y0 + y1) / 2, z + 0.09), (x1 - x0, y1 - y0, 0.18), floor, None, 'xXyY' if para != 'none' else ''); h = {'low': 0.55, 'cren': 0.75, 'step': 0.65, 'pal': 0.35, 'none': 0.0}.get(para, 0.55)
    if beams:
        for i in range(max(3, int((x1 - x0) / 0.9))): m.cyl((x0 + 0.5 + i * 0.9, y0 - 0.25, z - 0.05), (x0 + 0.5 + i * 0.9, y0 + 0.2, z - 0.05), 0.06, 0.06, 'Wood', 5)
    if not h: return z + 0.18
    t = min(T, 0.3)
    for (ax, ay, L, rz) in ((x0, y0, x1 - x0, 0), (x1, y0, y1 - y0, math.pi / 2), (x1, y1, x1 - x0, math.pi), (x0, y1, y1 - y0, -math.pi / 2)):
        if abs(abs(rz) - math.pi / 2) < 0.1: ay += t if rz > 0 else -t; L -= 2 * t       # (the corners belong to front and back)
        with m.at(ax, ay, 0, rz):
            m.box((L / 2, t / 2, z + h / 2), (L, t, h), mat, None, 'z')
            if para in ('cren', 'step', 'pal'):
                p = {'cren': 1.25, 'step': 1.0, 'pal': 0.75}[para]; n = max(2, int(L / p))
                for i in range(n):
                    c = (i + 0.5) * L / n
                    if para == 'cren': m.box((c, t / 2, z + h + 0.3), (L / n * 0.55, t, 0.6), mat, None, 'z')
                    elif para == 'step': m.box((c, t / 2, z + h + 0.14), (L / n * 0.7, t, 0.28), mat, None, 'z'); m.box((c, t / 2, z + h + 0.40), (L / n * 0.34, t, 0.26), mat, None, 'z')
                    else: m.poly([(c - 0.22, 0.02, z + h), (c + 0.22, 0.02, z + h), (c, 0.02, z + h + 0.75)], mat, None, None, True)
    return z + h


def barrel(m, x0, y0, x1, y1, z, mat, under='Limewash', rise=None, ends=None):
    """A vault running front to back."""
    r = (x1 - x0) / 2; h = rise or r; n = 10; cx = (x0 + x1) / 2; P = [(cx - math.cos(math.pi * i / n) * r, z + math.sin(math.pi * i / n) * h) for i in range(n + 1)]; sc = MATS[mat].get('m', 2)
    m.grid([[(a, y0, c) for a, c in P], [(a, y1, c) for a, c in P]], mat, lambda j, i: (i * r * 0.32 / sc, j * (y1 - y0) / sc)); m.grid([[(a * 0.985 + cx * 0.015, y1, c - 0.06) for a, c in P], [(a * 0.985 + cx * 0.015, y0, c - 0.06) for a, c in P]], under, lambda j, i: (i * 0.3, j * 2))
    if ends:
        m.poly([(a, y0, c) for a, c in P[::-1]], ends); m.poly([(a, y1, c) for a, c in P], ends)
    return z + h


def dome(m, x, y, z, r, mat, h=None, ribs=0, finial='Gold', drum=0.0, dmat=None, seg=14, bulb=0.0):
    """bulb: how far it swells (onion)."""
    if drum: m.lathe((x, y, z), [(r, 0), (r, drum), (r * 1.05, drum), (r * 1.05, drum + 0.12), (r * 0.94, drum + 0.12)], dmat or mat, seg); z += drum + 0.1
    h = h or r; n = 7
    if not bulb: P = [(r * math.cos(math.pi / 2 * i / n), h * math.sin(math.pi / 2 * i / n)) for i in range(n + 1)]
    else: P = [(r * v, h * t) for v, t in ((0.72, 0), (1 + bulb * .3, 0.13), (1 + bulb, 0.30), (0.98 + bulb * .7, 0.45), (0.70, 0.62), (0.34, 0.78), (0.10, 0.92), (0.0, 1.0))]
    P = [(P[0][0] * 0.8, 0)] + P                                                   # (its rim turned in: from below one saw into it)
    m.lathe((x, y, z), P, mat, seg, flute=(lambda a: 1 + 0.05 * abs(math.sin(a * ribs / 2))) if ribs else None)
    if finial: m.lathe((x, y, z + h - 0.05), [(0.05, 0), (0.05, 0.25), (0.13, 0.35), (0.04, 0.5), (0.08, 0.62), (0.0, 0.95)], finial, 6)
    return z + h


# ============================================================================ a body: storeys of four walls
def frame_on(m, L, z0, z1, style, mat, holes, out=0.05):
    """The timbers of a framed wall, on its face, clear of its openings."""
    h = z1 - z0; t = 0.16
    for z in (z0 + t / 2, z1 - t / 2) + (((z0 + z1) / 2,) if style in ('square', 'cross') else ()):
        cut = sorted((o[0] - o[2] / 2 - 0.1, o[0] + o[2] / 2 + 0.1) for o in holes if o[1] - 0.1 < z < o[1] + o[3] + 0.1); x = 0.0
        for a, b in cut + [(L, L)]:
            if a - x > 0.15: m.box(((x + a) / 2, -out / 2, z), (a - x, out, t), mat, None, 'Y')
            x = max(x, b)
    step = {'close': 0.52, 'upright': 0.95, 'square': 1.05, 'cross': 1.25}[style]; n = max(2, int(round(L / step))); wd = 0.15 if style != 'close' else 0.17
    for i in range(n + 1):
        x = min(max(i * L / n, wd / 2), L - wd / 2); zs = [(z0 + t, z1 - t)]
        for o in holes:
            if abs(o[0] - x) < o[2] / 2 + 0.13: zs = [q for a, b in zs for q in ((a, min(b, o[1] - 0.12)), (max(a, o[1] + o[3] + 0.12), b)) if q[1] - q[0] > 0.12]
        for a, b in zs: m.box((x, -out / 2, (a + b) / 2), (wd, out, b - a), mat, None, 'YzZ')
        if style == 'cross' and i < n and not any(abs(o[0] - x - L / n / 2) < o[2] / 2 + L / n / 2 for o in holes):
            sg = 1 if i % 2 else -1; w = L / n; a = math.atan2(h - 2 * t, w - wd); m.box((x + w / 2, -out / 2 - 0.004, (z0 + z1) / 2), (math.hypot(h - 2 * t, w - wd), out, 0.13), mat, (0, -a * sg, 0), 'YxX')


def body(b, x0, y0, x1, y1, z0, fl, fh, spec, lv0=0, stairs=True, first=True):
    """Storeys on the rectangle; spec(k, side, length) -> dict(wall, inner, T, holes, set) for each storey k and side f, r, b, l."""
    top = z0; inner = None
    for k in range(fl):
        m = b.lv(lv0 + k); hh = fh[k] if isinstance(fh, (list, tuple)) else fh; z1 = top + hh; j = spec(k, '', 0) or {}; fy = y0 - j.get('out', 0.0)
        S = {'f': (x0, fy, x1 - x0, 0.0), 'r': (x1, fy, y1 - fy, math.pi / 2), 'b': (x1, y1, x1 - x0, math.pi), 'l': (x0, y1, y1 - fy, -math.pi / 2)}; T = 0.3
        for sd, (ax, ay, L, rz) in S.items():
            q = spec(k, sd, L)
            if q is None: continue
            T = q['T']
            with m.at(ax, ay, 0, rz):
                H = [(h[0], top + h[1], h[2], h[3], h[4]) for h in q['holes']]; wall(m, L, top, z1, T, q['wall'], q['inner'], H)
                for h in q.get('set', ()):
                    with m.at(h[0], 0, top + h[1]): h[2](m)
                if q.get('frame'): frame_on(m, L, top, z1, q.get('fstyle', 'upright'), q['frame'], H)
        fm = j.get('floor', 'Floorboards'); ix0, iy0, ix1, iy1 = x0 + T, fy + T, x1 - T, y1 - T
        if k == 0: inner = (ix0, iy0, ix1, iy1)
        st = b.meta['stairs'][k - 1] if k and stairs and len(b.meta['stairs']) >= k else None; zf = top + 0.02
        if st:
            c0, c1, yy = st[0], st[2], st[1]                                        # (the floor, with the stair's well left out along the back)
            for r in ((ix0, iy0, ix1, yy), (ix0, yy, c0, iy1), (c1, yy, ix1, iy1)):
                if r[2] - r[0] > 0.05 and r[3] - r[1] > 0.05: m.box(((r[0] + r[2]) / 2, (r[1] + r[3]) / 2, zf - 0.08), (r[2] - r[0], r[3] - r[1], 0.16), fm)
        else: m.box(((ix0 + ix1) / 2, (iy0 + iy1) / 2, zf - 0.08), (ix1 - ix0, iy1 - iy0, 0.16), fm, None, 'xXyYz' if k == 0 else 'xXyY')
        if first and lv0 == 0: b.meta['levels'][k:k + 1] = [round(zf, 3)]
        if stairs and k < fl - 1:
            iw = ix1 - ix0; run = min(max(2.6, hh * 1.02), iw - 0.9); n = max(9, int(round(hh / 0.21))); xs = ix0 + 0.75 if iw - run > 1.5 else ix0 + 0.45; ys = iy1 - 0.95
            if b.x('corner_towers') or b.x('corner_drums'): xs = max(xs, min(-b.w / 2 + 2.6 * 1.8 + 0.85, ix1 - run - 0.9))          # (Stage 2.58: clear of the tower that fills the corner)
            for i in range(n - 1): m.box((xs + run * (i + 0.5) / n, iy1 - 0.475, zf + hh * (i + 1) / n - 0.06), (run / n + 0.05, 0.95, 0.12), 'Boards', None, 'Y')
            for e in (0.03, 0.92): m.box((xs + run / 2, iy1 - e, zf + hh / 2 - 0.12), (math.hypot(run, hh) - 0.3, 0.06, 0.26), 'Wood', (0, -math.atan2(hh, run), 0), 'xX')
            b.meta['stairs'].append([round(v, 3) for v in (xs, ys, xs + run, iy1)] + [1])
        top = z1
    if first: b.meta['inner'] = [round(v, 3) for v in inner]
    return top


def spread(L, n, w, lo=0.0): return [L * (i + 0.5) / n for i in range(n)]


def posts(m, xs, y, z0, z1, mat, t=0.16, br=True, round_=False):
    for x in xs:
        if round_: m.cyl((x, y, z0), (x, y, z1), t / 2, t / 2, mat, 7, False)
        else: m.box((x, y, (z0 + z1) / 2), (t, t, z1 - z0), mat, None, 'zZ')


FLIGHTS = []
RAMPS = []                                                                          # (Stage 2.65: the stone steps of a platform: walked up as a slope)
def flight(m, x, y, z, n, run, w, mt='Boards', side='Wood', foot=0.0):
    """A ladder stair up to z: n treads, the top one at y, each `run` before the next, between two boards (Stage 2.47: the treads had hung in the air)."""
    if z > .6: FLIGHTS.append([x, round(y + run / 2, 2), round(z, 2), round(y - run * (n - 1) - run / 2, 2), foot])
    for i in range(n): m.box((x, y - run * (n - 1 - i), foot + (z - foot) * (i + 0.6) / n), (w, run + 0.09, 0.05), mt)
    s = (z - foot) / n; k0, k1 = -0.55, n - 0.7; a = math.atan2(s, run); c = (k0 + k1) / 2
    for sg in (1, -1): m.box((x + sg * (w / 2 + 0.02), y - run * (n - 1 - c), foot + s * (c + 0.6)), (0.07, (k1 - k0) * math.hypot(run, s), 0.15), side, (a, 0, 0))


def rail(m, a, b, z, h, mat, n=None, lattice=False):
    if abs(b[1] - a[1]) > abs(b[0] - a[0]): z -= 0.012                              # (where two meet at a corner their tops are not one plane)
    L = math.dist(a, b); r = math.atan2(b[1] - a[1], b[0] - a[0])
    with m.at(a[0], a[1], z, r):
        m.box((L / 2, 0, h), (L, 0.09, 0.08), mat); m.box((L / 2, 0, 0.12), (L, 0.06, 0.06), mat); k = n or max(2, int(L / 0.32))
        if lattice: m.quad((0, 0, 0.15), (L, 0, 0.15), (L, 0, h - 0.04), (0, 0, h - 0.04), 'Carved', None, True)
        else:
            for i in range(k + 1): m.box((L * i / k, 0, h / 2 + 0.04), (0.05, 0.05, h - 0.06), mat, None, 'zZ')


# ============================================================================ the house
import extras                                                                        # noqa: E402  (what is added to houses: chimneys, dormers, porches...)


def house(b):
    k = b.k; g = k.get
    if g('court'): from courts import court; return court(b)
    w, d = b.w, b.d; X0, X1, Y0, Y1 = -w / 2, w / 2, -d / 2, d / 2; fl = g('fl', 1); fh = g('fh', 2.8); st = g('stilts', 0) or 0; bm, bh = g('base', ('Rubble', 0.3)) if not st else ('', 0); W = g('wall', 'Limewash'); W0 = g('wall0', W) if fl > 1 or g('wall0') else W; trim = g('trim', 'Wood'); jt = g('jetty', 0) or 0; jt = jt if fl > 1 else 0; m = b.lv(0)
    ver = g('ver'); vd = ver[0] if ver else 0.0; pd = g('porch_', 0) or 0; wb = g('wbase', 0); lg = g('loggia')
    if vd: vd = min(vd, d * 0.38)
    x0, x1, y0, y1 = X0, X1, Y0 + vd + pd + jt * (fl - 1), Y1
    if g('x') and 'porch' in g('x'): y0 += 1.5
    if lg: y0 += 2.4 if w > 11 else 1.7
    if g('x') and 'outstair' in g('x') and w > 7: x1 -= 1.3
    if g('x') and 'annex' in g('x'): y0 += 2.2
    if g('wings'): pass
    z = st or bh; dz = 0.0
    if wb: m.box(((x0 + x1) / 2, (y0 + y1) / 2, wb / 2), (x1 - x0, y1 - y0, wb), W, None, 'zZ'); z = wb
    # ---- what it stands on
    if st:
        pm = g('posts', 'WoodDark' if W not in THIN else 'Wood'); nx = max(2, int(round((x1 - x0) / 2.4)) + 1); ny = max(2, int(round((y1 - y0) / 2.4)) + 1)
        for i in range(nx):
            for j in range(ny): m.cyl((x0 + 0.2 + (x1 - x0 - 0.4) * i / (nx - 1), y0 + 0.2 + (y1 - y0 - 0.4) * j / (ny - 1), -0.6 if not g('water') else -3.0), (x0 + 0.2 + (x1 - x0 - 0.4) * i / (nx - 1), y0 + 0.2 + (y1 - y0 - 0.4) * j / (ny - 1), st - 0.1), 0.11, 0.10, pm, 6, False)
        m.box((0, (Y0 + pd * 0 + Y1) / 2 if vd or pd else (y0 + y1) / 2, st - 0.1), (w, (Y1 - Y0) if vd or pd else (y1 - y0), 0.2), 'Floorboards'); b.meta['raised'] = round(st, 2)
    elif bh:
        deep = g('deep', 0.6); ey = Y0 if vd or pd else y0 - (2.4 if w > 11 else 1.7) - 0.03 if lg else y0; e = 0.0 if b.rows else min(0.15, 0.1 + bh * 0.05)
        m.box((0 if not (g('x') and 'outstair' in g('x') and w > 7) else (x0 + x1) / 2, (ey + Y1) / 2, (bh - deep) / 2), (x1 - x0 + 2 * e * 0, Y1 - ey, bh + deep), bm, None, 'z' if deep > .3 else '')
    entry = Y0 if vd or pd else y0 - (2.4 if w > 11 else 1.7) if lg else y0
    rise = z
    # ---- its openings
    T = thick(W); win = g('win', 'small'); win = None if win == 'none' or g('posts_') else win; dk = g('door', 'plain'); shop = g('shop'); fs = g('fstyle', 'upright'); fr = g('frame'); civ = b.spec['group'] in ('civic', 'worship') or w >= 12; ax = 'round' if dk in ('arch',) or g('arch') in ('horseshoe',) else 'ogee' if dk == 'gothic' else ''
    dw, dh = (1.15, 2.15) if min(fh if not isinstance(fh, (list, tuple)) else fh[0], 9) > 2.5 else (1.0, max(1.35, (fh if not isinstance(fh, (list, tuple)) else fh[0]) - 0.35))
    if fh > 3.6 if not isinstance(fh, (list, tuple)) else False: dw, dh = 1.6, 2.7
    if dk in ('panel', 'paper'): dw = min(1.9, w * 0.3)
    if dk == 'curtain': dw, dh = 0.95, min(1.75, dh)
    fl_ = [fh] * fl if not isinstance(fh, (list, tuple)) else list(fh); gate = g('arch') if g('arch') not in (None, 1) else None
    mirror = b.r.choice((1, -1))
    def places(k_, sd, L):
        """[(middle, what)] along one side of a storey."""
        H = fl_[k_]; front = sd == 'f'; out = []
        ww = WIN[win][0] if win else 0.8
        if front and k_ == 0:
            if shop: return [('shop', L / 2)]
            if g('x') and 'annex' in g('x'): return [('door', L / 2)]
            nd = g('doors', 1)
            if nd > 1: return [('door', L * (i + 0.5) / nd) for i in range(nd)]
            n = max(1, int((L - 0.7) / (max(ww, dw) + 0.75))); n = n if n % 2 or not (civ or b.k.get('mid')) else n - 1
            if n == 1: return [('door', L / 2)]
            i0 = n // 2 if civ or b.k.get('mid') or b.k.get('ver') and n % 2 else (0 if mirror > 0 else n - 1); return [('door' if i == i0 else 'win', x) for i, x in enumerate(spread(L, n, ww))]
        if not win: return []
        if b.rows and sd in 'lr' and not civ: return []
        n = max(0 if L < 2.2 else 1, int((L - 0.9) / (ww + (0.95 if front else 1.6)))); n = min(n, 9)
        if sd == 'b' and k_ == 0 and fl > 1: n = min(n, 1) if not civ else n
        if sd == 'b': n = min(n, 3)
        if stair_side(k_, sd): return []
        if sd == 'r' and g('x') and 'outstair' in g('x') and w > 7: a_ = 0.9 + min((y1 - y0) * 0.8, 5.0); return [('win', x) for x in spread(L, n, ww) if (x > a_ + 1.3 if k_ == 0 else k_ > 1 or abs(x - a_) > 1.2)]      # (the stair up the side, and its door)
        return [('win', x) for x in spread(L, n, ww)]
    def stair_side(k_, sd): return sd == 'b' and fl > 1                                # (the stairs go up along the back wall)
    def spec(k_, sd, L):
        up = k_ > 0; mt = W if up else W0; q = {'wall': mt, 'inner': inside(mt), 'T': thick(mt), 'holes': [], 'set': [], 'out': jt * k_, 'floor': 'Floorboards' if up or st else {'IncaStone': 'Earth', 'Mud': 'Earth', 'MudBrick': 'Earth', 'Daub': 'Earth', 'Weave': 'Earth', 'Reeds': 'Earth', 'PalmWall': 'Earth', 'Wattle': 'Earth', 'GrassWall': 'Earth', 'Bamboo': 'Earth', 'ReedMat': 'Earth', 'Bark': 'Earth', 'RedClay': 'Earth'}.get(mt, 'TileFloor' if g('roofm') in ('RoofTile', 'RoofTileOld') else 'Slab' if mt in STONE or mt in MATS and MATS[mt].get('tex', '').endswith('wash') or mt == 'Plaster' else 'Floorboards')}
        if not sd: return q
        if fr and (up or W0 == W) and not (b.rows and sd in 'lr'): q['frame'], q['fstyle'] = fr, fs
        if g('posts_'): q['wall'] = q['inner'] = W if W != 'none' else 'Reeds'
        if g('up') == 'open' and up and sd in 'fb':                                    # (a drying loft: louvred)
            n = max(2, int(L / 1.6))
            for x in spread(L, n, 1): q['holes'].append((x, 0.75, L / n - 0.3, 1.5, '')); q['set'].append((x, 0.75, lambda mm, ww=L / n - 0.3: bars(mm, ww, 1.5, 0.1, 1, 7, 0.07, 'Wood')))
            return q
        H = fl_[k_]
        for what, x in places(k_, sd, L):
            if what == 'win' and not win: continue
            if what == 'door':
                h_ = min(dh, H - 0.3); q['holes'].append((x, 0.02, dw, h_, ax)); door(b, m, dk, X_(sd, x, L), y0 - 0.0, z + 0.02, q['T'], dw, h_, ax, trim, mt)
            elif what == 'shop': extras.shopfront(b, q, L, H, shop, X_(sd, 0, L), y0, z, trim, dk, dw, dh, ax)
            else:
                wd, hd, sl, kk = WIN[win]; sl = min(sl, max(0.3, H - hd - 0.35)); hd2 = min(hd, H - sl - 0.2)
                if hd2 < hd - 0.01: continue
                if lg and k_ == 0 and sd == 'f': continue
                q['holes'].append((x, sl, wd, hd, kk)); q['set'].append((x, sl, lambda mm, T_=q['T'], mt_=mt: window(mm, win, T_, trim, mt_)))
        return q
    X_ = lambda sd, x, L: x0 + x
    if W == 'none' and g('posts_') or W == 'none': zt = z + fl_[0]; b.meta['inner'] = [x0 + .2, y0 + .2, x1 - .2, y1 - .2]; posts(m, [x0 + 0.15 + (x1 - x0 - 0.3) * i / 4 for i in range(5)], y0 + 0.15, z, zt, 'Wood', 0.2, round_=True); posts(m, [x0 + 0.15 + (x1 - x0 - 0.3) * i / 4 for i in range(5)], y1 - 0.15, z, zt, 'Wood', 0.2, round_=True); [m.box(((x0 + x1) / 2, y, z + 0.35), (x1 - x0, 0.1, 0.7), 'Reeds') for y in (y1 - 0.1,)]
    else: zt = body(b, x0, y0, x1, y1, z, fl, fl_, spec)
    if not b.meta['door']: xd = x0 + (x1 - x0) * (.375 if W == 'none' else .5); b.meta['door'] = [round(xd, 3), 1.2, 2.0]; b.meta['doors'].append({'x': round(xd - 0.6, 3), 'w': 1.2, 'h': 2.0, 'dir': 1})
    if lg: extras.loggia(b, x0, x1, y0, z, fl_, lg, trim, W0, g('arch'), b.meta['door'][0])
    b.meta['front'] = round(y0, 3); b.meta['jetty'] = jt; ty0 = y0 - jt * (fl - 1)
    if g('band'):
        for kz in range(1, fl + 1): m.box(((x0 + x1) / 2, (ty0 if kz > 1 else y0) - 0.03, z + sum(fl_[:kz]) - 0.12), (x1 - x0, 0.06, 0.24), g('band'), None, 'Y')
    if jt:
        for k_ in range(1, fl):
            yy = y0 - jt * k_; zz = z + sum(fl_[:k_]); n = max(3, int((x1 - x0) / 0.8)); b.lv(k_).box(((x0 + x1) / 2, yy + jt / 2 + 0.1, zz - 0.05), (x1 - x0, jt + 0.2, 0.12), 'WoodDark')
            for i in range(n): b.lv(k_).box((x0 + 0.15 + (x1 - x0 - 0.3) * i / (n - 1), yy + jt / 2 + 0.05, zz - 0.18), (0.12, jt + 0.1, 0.16), 'WoodDark', None, 'Z')
    # ---- steps up to it, veranda, balcony, bay
    if rise > 0.35:
        n = max(2, int(round(rise / 0.2))); dx = b.meta['door'][0]; sw = 1.5 if not civ else 2.4; ys = entry
        if st:                                                                         # (a ladder stair)
            flight(b.lv(0), dx, ys - 0.12, rise, n, 0.17, 1.0)
        else:
            rise > .9 and RAMPS.append([round(float(v), 3) for v in (dx, sw / 2, ys - .28 * n, .02, ys + .06, rise)])          # (Stage 2.74)
            for i in range(n - 1): h_ = rise * (i + 1) / n; b.lv(0).box((dx, ys - 0.28 * (n - 1 - i) + 0.14, h_ / 2 - 0.2), (sw, 0.3, h_ + 0.4), bm if bm in STONE or bm in ('Mud', 'Earth', 'Basalt', 'Stucco') else 'Slab', None, 'Yz')
    if ver or pd:
        dp = vd + pd; ph = fl_[0] if ver and ver[1] == 1 or pd else sum(fl_[:2]); n = max(2, int(round((X1 - X0) / 2.4)) + 1); px = [X0 + 0.14 + (X1 - X0 - 0.28) * i / (n - 1) for i in range(n)]; pm = g('posts') if g('posts') in MATS else ('LacquerDark' if W == 'LacquerWall' else 'WoodDark' if W not in THIN else 'BambooPole'); pl = (g('roof', 'gable') in ('gable', 'bangla', 'kampung') and not pd or g('roof') in ('hip', 'halfhip', 'limas', 'irimoya', 'joglo')) and fl == 1
        b.meta['porch'] = round(dp, 2); dx, dw_ = b.meta['door'][:2]; free = dw_ / 2 + .3; px = [p if abs(p - dx) >= free else dx + (free if p >= dx else -free) for p in px]      # (no post before the door)
        if not pl and not pd:                                                         # (a roof of its own)
            zz = z + ph; rm = g('roofm', 'Boards' if g('roof') == 'flat' else 'PalmThatch'); rm = 'Boards' if g('roof') == 'flat' and rm not in THATCH else rm; slope(b.roof if fl == 1 else b.lv(1), (X0 - 0.2, Y0 - 0.4, zz - 0.55), (X1 + 0.2, Y0 - 0.4, zz - 0.55), (X1 + 0.2, y0 + 0.02, zz - 0.02), (X0 - 0.2, y0 + 0.02, zz - 0.02), rm, 0.12); top_ = zz - 0.6
        else: top_ = z + ph - (0.0 if pl else 0.0)
        posts(m, px, Y0 + 0.14, z, top_, pm, 0.18, round_=pm in ('BambooPole',) or W == 'LacquerWall'); m.box((0, Y0 + 0.14, top_ - 0.08), (X1 - X0, 0.16, 0.18), pm)
        if st:
            dx = b.meta['door'][0]
            for a, c in ((X0 + 0.1, dx - 0.65), (dx + 0.65, X1 - 0.1)):
                if c - a > 0.4: rail(m, (a, Y0 + 0.1), (c, Y0 + 0.1), z, 0.8, pm)
        if ver and ver[1] == 2: m.box((0, (Y0 + y0) / 2, z + fl_[0] - 0.05), (X1 - X0, y0 - Y0, 0.12), 'Floorboards'); rail(m, (X0 + .1, Y0 + .1), (X1 - .1, Y0 + .1), z + fl_[0], 0.85, pm)
    if g('bal') and fl > 1: extras.balcony(b, x0, x1, ty0, z + fl_[0], fl_[1], g('bal'), trim)
    if g('bay') and fl > 1: extras.bay(b, (x0 + x1) / 2, ty0, z + fl_[0], fl_[1], g('bay'), trim, W, w)
    if g('bench'): 
        for a, c in ((x0 + 0.1, b.meta['door'][0] - 0.95), (b.meta['door'][0] + 0.95, x1 - 0.1)):
            if c - a > 0.5: m.box(((a + c) / 2, y0 - 0.22, z * 0.5 + 0.2), (c - a, 0.44, z + 0.4), 'CoralRag', None, 'z')
    if g('flute'):
        for i in range(int((x1 - x0) / 0.5)): xx = x0 + 0.25 + i * 0.5; (abs(xx - b.meta['door'][0]) > 0.8) and m.cyl((xx, y0, z), (xx, y0, zt - 0.1), 0.06, 0.06, W, 5, False)
    if g('pattern') == 'diamond':
        for i in range(int((x1 - x0) / 1.1)): xx = x0 + 0.55 + i * 1.1; (abs(xx - b.meta['door'][0]) > 1.1) and m.poly([(xx, y0 - 0.02, z + 0.3), (xx + 0.4, y0 - 0.02, z + 1.2), (xx, y0 - 0.02, z + 2.1), (xx - 0.4, y0 - 0.02, z + 1.2)], 'Black')
    # ---- the roof
    b.meta['height'] = round(zt, 3); b.ty0 = ty0; extras.roof(b, x0, Y0 if pd else ty0 if not (ver and (fl == 1)) or not roof_over(b) else Y0, x1, y1, zt, W, y0 if not pd else Y0 + pd, pd)
    extras.add(b, x0, y0, x1, y1, z, zt)


def roof_over(b): return b.k.get('roof', 'gable') in ('gable', 'bangla', 'kampung', 'hip', 'halfhip', 'limas', 'irimoya', 'joglo')
