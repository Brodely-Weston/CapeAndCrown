"""
Cape & Crown — town, harbour and nature props + terrain/ocean textures.

    blender --background --python tools/blender/build_props.py -- --out godot/assets/models/props.glb --textures godot/assets/textures

Every prop is a top-level object with its base at Z = 0 (Blender, Z up). Building fronts face -Y
(which becomes +Z in Godot). Godot instances them by object name (see godot/scripts/props.gd).
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tw_common import *

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
OUT, TEXOUT, PREVIEW, ONLY = 'props.glb', 'textures', None, None
for i, a in enumerate(argv):
    if a == '--out': OUT = argv[i + 1]
    if a == '--textures': TEXOUT = argv[i + 1]
    if a == '--preview': PREVIEW = argv[i + 1]
    if a == '--only': ONLY = argv[i + 1].split(',')     # preview just these props (name prefixes)
OUT, TEXOUT = os.path.abspath(OUT), os.path.abspath(TEXOUT)


# ======================================================================= terrain + ocean textures
def terrain_textures():
    n = 512
    def tex(base, accents, seed, cells=(6, 24, 64), amounts=(0.22, 0.14, 0.10)):
        a = np.ones((n, n, 3)) * np.array(base)
        for k, (c, am) in enumerate(zip(cells, amounts)):
            nz = periodic_noise(n, c, seed + k, 3)
            a *= (1 - am / 2 + am * nz)[..., None]
        for col, cells_, thresh in accents:   # blotches of accent colour
            m = periodic_noise(n, cells_, seed + 50 + cells_, 4)
            w = np.clip((m - thresh) / 0.08, 0, 1)[..., None]
            a = a * (1 - w * 0.6) + np.array(col) * w * 0.6
        return a
    T = {
        'terrain_grass': tex((0.27, 0.45, 0.18), [((0.36, 0.52, 0.20), 10, 0.62), ((0.19, 0.36, 0.14), 16, 0.64)], 1, amounts=(0.26, 0.18, 0.14)),
        'terrain_dry':   tex((0.56, 0.52, 0.31), [((0.44, 0.46, 0.25), 12, 0.6), ((0.63, 0.57, 0.36), 20, 0.66)], 2),
        'terrain_sand':  tex((0.83, 0.75, 0.56), [((0.77, 0.68, 0.49), 14, 0.62)], 3, cells=(8, 48, 128), amounts=(0.12, 0.08, 0.10)),
        'terrain_dirt':  tex((0.46, 0.35, 0.24), [((0.38, 0.29, 0.20), 12, 0.6)], 4),
        'terrain_snow':  tex((0.95, 0.96, 1.00), [], 5, amounts=(0.06, 0.04, 0.03)),
    }
    # rock: ridged strata + cracks
    yy, xx = np.mgrid[0:n, 0:n] / n
    strata = 0.5 + 0.5 * np.sin((yy * 9 + periodic_noise(n, 4, 7, 3) * 2.5) * math.tau)
    cracks = 1 - np.clip(np.abs(periodic_noise(n, 12, 8, 3) - 0.5) * 12, 0, 1)
    rock = np.ones((n, n, 3)) * np.array([0.50, 0.47, 0.42]) * (0.85 + 0.2 * strata)[..., None]
    rock *= (1 - 0.35 * cracks)[..., None]; rock *= (0.9 + 0.2 * periodic_noise(n, 30, 9, 3))[..., None]
    T['terrain_rock'] = rock
    for k, v in T.items(): save_png(k, v, TEXOUT)
    # ocean ripple normal map: sum of periodic directional waves
    h = np.zeros((n, n)); r = np.random.default_rng(42)
    for i in range(28):
        kx, ky = r.integers(-9, 10), r.integers(-9, 10)
        if kx == 0 and ky == 0: continue
        amp = 1.0 / math.hypot(kx, ky) ** 1.2
        h += amp * np.sin(math.tau * (kx * xx + ky * yy) + r.random() * math.tau)
    h = (h - h.min()) / (h.max() - h.min())
    save_png('ocean_normal', normal_from_height(h, 6.0), TEXOUT, 'Non-Color')
    foam = periodic_noise(n, 10, 77, 5)
    foam = np.clip((foam - 0.35) * 2.2, 0, 1) ** 1.3
    save_png('foam_noise', np.repeat(foam[..., None], 3, axis=2), TEXOUT, 'Non-Color')


# ======================================================================= materials
def make_materials():
    pl, pln = plaster_tex('plaster', base=(0.96, 0.94, 0.89))
    st, stn = stone_tex('stone', base=(0.74, 0.69, 0.60))
    tr, trn = stone_tex('trim', base=(0.84, 0.80, 0.72), rows=4, seed=12, mortar=0.8)
    rf, rfn = tiles_tex('rooftile')
    rg, rgn = tiles_tex('rooftile_green', base=(0.22, 0.52, 0.42), seed=9)
    wd, wdn = planks_tex('wood', 512, 8, [0.56, 0.40, 0.25], seed=21)
    pv, pvn = stone_tex('paving', base=(0.80, 0.76, 0.68), rows=10, seed=14, mortar=0.7)
    th = flat_noise_tex('thatch', 256, (0.45, 0.34, 0.22), 0.35, 12, 31)
    bark = flat_noise_tex('bark', 256, (0.42, 0.31, 0.22), 0.4, 20, 32)
    rock = flat_noise_tex('rock', 256, (0.62, 0.58, 0.52), 0.35, 10, 33)
    leaf = lambda nm, c, s: flat_noise_tex(nm, 256, c, 0.45, 16, s)
    # the North (Stage 1.23): slate, dark clay tiles, brick, grey stone, dark timber, painted boards, turf
    sl, sln = tiles_tex('slate', base=(0.36, 0.40, 0.46), rows=16, cols=14, seed=15)
    rd, rdn = tiles_tex('rooftile_dark', base=(0.52, 0.27, 0.18), rows=14, cols=12, seed=16)
    bk, bkn = stone_tex('brick', base=(0.62, 0.29, 0.20), rows=28, seed=17, mortar=0.78)
    gs, gsn = stone_tex('greystone', base=(0.66, 0.66, 0.63), rows=7, seed=18)
    br = planks_tex('board_red', 512, 10, [0.58, 0.17, 0.11], seed=23, nails=False)
    bo = planks_tex('board_ochre', 512, 10, [0.78, 0.58, 0.25], seed=24, nails=False)
    tf = flat_noise_tex('turf', 256, (0.30, 0.42, 0.18), 0.4, 14, 49)
    # East Asia (Stage 1.46): grey fired tiles laid in rolls, and red lacquer for posts and gates
    ry, ryn = tiles_tex('rooftile_grey', base=(0.33, 0.34, 0.36), rows=16, cols=18, seed=19)
    # Russia (Stage 1.47): walls of round logs, and the silver-grey aspen shingles of church domes
    lg, lgn = logs_tex('logs')
    sh, shn = tiles_tex('shingle_aspen', base=(0.62, 0.61, 0.57), rows=18, cols=14, seed=27)
    return {
        'Logs': material('Logs', img=lg, normal=lgn, normal_strength=1.0),
        'Shingle': material('Shingle', img=sh, normal=shn, normal_strength=0.9),
        'RoofGrey': material('RoofGrey', img=ry, normal=ryn, normal_strength=0.9),
        'Lacquer': material('Lacquer', (0.55, 0.11, 0.07), rough=0.45),
        'Plaster': material('Plaster', img=pl, normal=pln, normal_strength=0.4),
        'Stone': material('Stone', img=st, normal=stn, normal_strength=0.8),
        'Trim': material('Trim', img=tr, normal=trn, normal_strength=0.5),
        'RoofTile': material('RoofTile', img=rf, normal=rfn, normal_strength=0.9),
        'RoofTileGreen': material('RoofTileGreen', img=rg, normal=rgn, normal_strength=0.9),
        'Wood': material('Wood', img=wd, normal=wdn),
        'Paving': material('Paving', img=pv, normal=pvn),
        'Dark': material('Dark', (0.09, 0.08, 0.10)),
        'ShutterGreen': material('ShutterGreen', (0.20, 0.42, 0.30)),
        'ShutterBlue': material('ShutterBlue', (0.20, 0.36, 0.55)),
        'Door': material('Door', (0.36, 0.22, 0.13)),
        'Iron': material('Iron', (0.15, 0.15, 0.17), rough=0.5, metal=0.6),
        'Canvas': material('Canvas', (0.93, 0.90, 0.80), rough=1),
        'Thatch': material('Thatch', img=th),
        'Bark': material('Bark', img=bark),
        'Rock': material('Rock', img=rock),
        'FoliagePine': material('FoliagePine', img=leaf('leaf_pine', (0.24, 0.45, 0.24), 41)),
        'FoliageCypress': material('FoliageCypress', img=leaf('leaf_cypress', (0.17, 0.36, 0.22), 42)),
        'FoliageOlive': material('FoliageOlive', img=leaf('leaf_olive', (0.50, 0.60, 0.40), 43)),
        'FoliagePalm': material('FoliagePalm', img=leaf('leaf_palm', (0.33, 0.56, 0.24), 44)),
        'FoliageBush': material('FoliageBush', img=leaf('leaf_bush', (0.32, 0.52, 0.25), 45)),
        'FoliageOak': material('FoliageOak', img=leaf('leaf_oak', (0.27, 0.47, 0.20), 47)),
        'FoliageFir': material('FoliageFir', img=leaf('leaf_fir', (0.13, 0.31, 0.21), 48)),
        'Field': material('Field', img=flat_noise_tex('field', 256, (0.45, 0.62, 0.28), 0.3, 14, 46)),
        'Salt': material('Salt', (0.97, 0.97, 0.95), rough=0.4),
        'Brine': material('Brine', (0.62, 0.74, 0.78), rough=0.15),
        'Gilt': material('Gilt', (0.80, 0.58, 0.18), rough=0.4),
        'PaintRed': material('PaintRed', (0.62, 0.14, 0.10)),
        'Slate': material('Slate', img=sl, normal=sln, normal_strength=0.7),
        'RoofTileDark': material('RoofTileDark', img=rd, normal=rdn, normal_strength=0.8),
        'Brick': material('Brick', img=bk, normal=bkn, normal_strength=0.7),
        'GreyStone': material('GreyStone', img=gs, normal=gsn, normal_strength=0.8),
        'Timber': material('Timber', (0.16, 0.10, 0.07)),
        'BoardRed': material('BoardRed', img=br[0] if isinstance(br, tuple) else br),
        'BoardOchre': material('BoardOchre', img=bo[0] if isinstance(bo, tuple) else bo),
        'Turf': material('Turf', img=tf),
    }


# ======================================================================= building helpers
class Prop:
    def __init__(s, M, names):
        s.mb = MB(); s.M = M; s.names = names; s.idx = {n: i for i, n in enumerate(names)}; s.rules = []
    def m(s, name): return s.idx[name]
    def build(s, name):
        ob = s.mb.build(name, [s.M[n] for n in s.names])
        if s.rules: apply_fluffy_normals(ob, s.rules)
        return ob

def apply_fluffy_normals(ob, rules):
    """Bend normals of foliage vertices toward 'away from the canopy centre' for soft, cloud-like shading."""
    me = ob.data; normals = [Vector(v.normal) for v in me.vertices]
    for (a, b, c, k, axis_only) in rules:
        for i in range(a, b):
            d = me.vertices[i].co - Vector(c)
            if axis_only: d.z *= 0.35
            if d.length > 1e-5: normals[i] = normals[i].lerp(d.normalized(), k).normalized()
    try: me.normals_split_custom_set_from_vertices([tuple(n) for n in normals])
    except Exception as e: print('normals', e)

def roof(p, cx, cy, z0, w, d, h, over, mat, gable_mat=None, axis='x'):
    """Hip roof (or gable roof when gable_mat is given). Ridge along X ('x') or Y ('y')."""
    mb = p.mb
    if axis == 'y': w, d = d, w
    a, b = w / 2 + over, d / 2 + over
    inset = 0.0 if gable_mat is not None else min(b, a * 0.9)
    E = [Vector((-a, -b, z0)), Vector((a, -b, z0)), Vector((a, b, z0)), Vector((-a, b, z0))]
    R = [Vector((-a + inset, 0, z0 + h)), Vector((a - inset, 0, z0 + h))]
    rot = Matrix.Rotation(math.pi / 2, 3, 'Z') if axis == 'y' else Matrix.Identity(3)
    C = Vector((cx, cy, 0))
    def V(p_): return mb.add_v(C + rot @ p_)
    sl = math.hypot(b, h)
    def quad(pts, uvs, mi):
        ids = [V(q) for q in pts]; mb.face(ids, uvs, mi, False)
    quad([E[0], E[1], R[1], R[0]], [(-a / 2, 0), (a / 2, 0), ((a - inset) / 2, sl / 2), ((-a + inset) / 2, sl / 2)], mat)
    quad([E[2], E[3], R[0], R[1]], [(-a / 2, 0), (a / 2, 0), ((a - inset) / 2, sl / 2), ((-a + inset) / 2, sl / 2)], mat)
    if gable_mat is None:
        sl2 = math.hypot(inset, h)
        quad([E[1], E[2], R[1]], [(-b / 2, 0), (b / 2, 0), (0, sl2 / 2)], mat)
        quad([E[3], E[0], R[0]], [(-b / 2, 0), (b / 2, 0), (0, sl2 / 2)], mat)
    else:
        g = [Vector((a - over, -b + over, z0)), Vector((a - over, b - over, z0)), Vector((a - over, 0, z0 + h * (b - over) / b))]
        quad(g, [(0, 0), (d / 3, 0), (d / 6, h / 3)], gable_mat)
        g2 = [Vector((-a + over, b - over, z0)), Vector((-a + over, -b + over, z0)), Vector((-a + over, 0, z0 + h * (b - over) / b))]
        quad(g2, [(0, 0), (d / 3, 0), (d / 6, h / 3)], gable_mat)
    quad([E[0], E[3], E[2], E[1]], [(0, 0), (0, 1), (1, 1), (1, 0)], p.m('Wood'))   # soffit

def window(p, x, y, z, face, w=1.0, h=1.4, shutters='ShutterGreen', arched=False):
    """Window on a facade. face: (nx, ny) outward normal of the wall plane at (x, y)."""
    mb = p.mb; nx, ny = face
    t = Vector((-ny, nx, 0))  # tangent along the wall
    c = Vector((x, y, z)) + Vector((nx, ny, 0)) * 0.03
    rotz = math.atan2(ny, nx) - math.pi / 2
    mb.box(tuple(c + Vector((nx, ny, 0)) * 0.0), (w + 0.3, 0.06, h + 0.3), p.m('Trim'), (0, 0, rotz))
    mb.box(tuple(c + Vector((nx, ny, 0)) * 0.04), (w, 0.06, h), p.m('Dark'), (0, 0, rotz))
    mb.box(tuple(c + Vector((nx, ny, 0)) * 0.1 + Vector((0, 0, -h / 2 - 0.12))), (w + 0.4, 0.22, 0.1), p.m('Trim'), (0, 0, rotz))
    if shutters:
        for s in (-1, 1):
            mb.box(tuple(c + t * s * (w / 2 + 0.3) + Vector((nx, ny, 0)) * 0.06), (0.55, 0.05, h), p.m(shutters), (0, 0, rotz))

def door(p, x, y, face, w=1.3, h=2.3, mat='Door'):
    nx, ny = face; rotz = math.atan2(ny, nx) - math.pi / 2
    c = Vector((x, y, h / 2)) + Vector((nx, ny, 0)) * 0.03
    p.mb.box(tuple(c), (w + 0.4, 0.08, h + 0.25), p.m('Trim'), (0, 0, rotz))
    p.mb.box(tuple(c + Vector((nx, ny, 0)) * 0.05 + Vector((0, 0, -0.06))), (w, 0.08, h - 0.1), p.m(mat), (0, 0, rotz))

def facade_windows(p, w, d, floors, fh, shutters, skip_door=True, door_x=0.0):
    for (face, length, along) in (((0, -1), w, 'x'), ((0, 1), w, 'x'), ((1, 0), d, 'y'), ((-1, 0), d, 'y')):
        n = max(1, int(length / 3.3))
        for f in range(floors):
            z = 0.4 + f * fh + fh * 0.55
            for k in range(n):
                off = -length / 2 + length * (k + 0.5) / n
                if f == 0 and face == (0, -1) and skip_door and abs(off - door_x) < 1.6: continue
                if along == 'x': x, y = off, face[1] * d / 2
                else: x, y = face[0] * w / 2, off
                window(p, x, y, z, face, shutters=shutters)

def walls(p, w, d, height, mat='Plaster'):
    p.mb.box((0, 0, height / 2), (w, d, height), p.m(mat), uv_scale=4.0)
    p.mb.box((0, 0, -1.3), (w + 0.25, d + 0.25, 3.4), p.m('Stone'), uv_scale=3.0)       # plinth / foundation
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.mb.box((sx * w / 2, sy * d / 2, height / 2), (0.35, 0.35, height), p.m('Trim'), uv_scale=2.0)  # corner quoins

NAMES_BLD = ['Plaster', 'Stone', 'Trim', 'RoofTile', 'Wood', 'Dark', 'ShutterGreen', 'ShutterBlue', 'Door', 'Iron', 'RoofTileGreen', 'Paving', 'Canvas', 'Thatch']

def house(M, name, w, d, floors, roof_type='hip', shutters='ShutterGreen', balcony=False, chimney=True):
    p = Prop(M, NAMES_BLD); fh = 3.0; H = 0.4 + floors * fh
    walls(p, w, d, H)
    facade_windows(p, w, d, floors, fh, shutters)
    door(p, 0, -d / 2, (0, -1))
    if roof_type == 'flat':
        p.mb.box((0, 0, H + 0.05), (w, d, 0.1), p.m('Paving'), uv_scale=4)
        for (cx, cy, sx, sy) in ((0, -d / 2, w, 0.3), (0, d / 2, w, 0.3), (-w / 2, 0, 0.3, d), (w / 2, 0, 0.3, d)):
            p.mb.box((cx, cy, H + 0.4), (sx + 0.3, sy + 0.3, 0.8), p.m('Plaster'), uv_scale=4)
    else:
        axis = 'x' if w >= d else 'y'
        rh = 0.42 * min(w, d)
        roof(p, 0, 0, H, w, d, rh, 0.45, p.m('RoofTile'), p.m('Plaster') if roof_type == 'gable' else None, axis)
        if chimney: p.mb.box((w * 0.25, d * 0.15, H + rh * 0.7), (0.7, 0.7, rh * 1.1), p.m('Plaster'), uv_scale=3)
    if balcony and floors >= 2:
        z = 0.4 + fh
        p.mb.box((0, -d / 2 - 0.55, z), (2.6, 1.1, 0.15), p.m('Trim'))
        for k in range(9): p.mb.box((-1.25 + k * 0.31, -d / 2 - 1.05, z + 0.5), (0.04, 0.04, 0.9), p.m('Iron'))
        p.mb.box((0, -d / 2 - 1.05, z + 0.95), (2.6, 0.06, 0.06), p.m('Iron'))
    return p.build(name)

def church(M):
    p = Prop(M, NAMES_BLD); w, d, H = 12, 24, 11
    walls(p, w, d, H, 'Plaster')
    roof(p, 0, 0, H, w, d, 5.5, 0.5, p.m('RoofTile'), p.m('Plaster'), 'y')
    door(p, 0, -d / 2, (0, -1), 2.4, 4.2)
    p.mb.cyl((0, -d / 2 - 0.05, 8.2), (0, -d / 2 - 0.15, 8.2), 1.6, 1.6, p.m('Trim'), 16)
    p.mb.cyl((0, -d / 2 - 0.12, 8.2), (0, -d / 2 - 0.2, 8.2), 1.25, 1.25, p.m('Dark'), 16)
    for k in range(4):
        y = -d / 2 + 4 + k * 5
        for sx in (-1, 1): window(p, sx * w / 2, y, 6.0, (sx, 0), 1.0, 2.6, None)
    # bell tower
    tx, ty, tw_, th_ = w / 2 + 2.4, -d / 2 + 2.6, 5.0, 24.0
    p.mb.box((tx, ty, th_ / 2), (tw_, tw_, th_), p.m('Plaster'), uv_scale=4)
    p.mb.box((tx, ty, -1.3), (tw_ + 0.3, tw_ + 0.3, 3.4), p.m('Stone'), uv_scale=3)
    for sx in (-1, 1):
        for sy in (-1, 1): p.mb.box((tx + sx * tw_ / 2, ty + sy * tw_ / 2, th_ / 2), (0.45, 0.45, th_), p.m('Trim'), uv_scale=2)
    for f in ((0, -1), (0, 1), (1, 0), (-1, 0)):
        window(p, tx + f[0] * tw_ / 2, ty + f[1] * tw_ / 2, th_ - 3.0, f, 1.4, 2.6, None)
    p.mb.box((tx, ty, th_ + 0.2), (tw_ + 0.6, tw_ + 0.6, 0.4), p.m('Trim'))
    roof(p, tx, ty, th_ + 0.4, tw_, tw_, 4.5, 0.2, p.m('RoofTile'))
    p.mb.box((tx, ty, th_ + 5.6), (0.15, 0.15, 1.8), p.m('Iron')); p.mb.box((tx, ty, th_ + 6.0), (0.9, 0.15, 0.15), p.m('Iron'))
    # apse
    p.mb.cyl((0, d / 2, -2.5), (0, d / 2, H - 1.5), 4.5, 4.5, p.m('Plaster'), 16, uv_scale=4)
    p.mb.lathe((0, d / 2, H - 1.5), [(5.0, 0), (0.01, 3.0)], p.m('RoofTile'), 16)
    return p.build('Church')

def minaret(M):
    p = Prop(M, NAMES_BLD)
    walls(p, 14, 12, 7.5, 'Plaster')
    p.mb.box((0, 0, 7.55), (14, 12, 0.1), p.m('Paving'), uv_scale=4)
    for (cx, cy, sx, sy) in ((0, -6, 14, 0.3), (0, 6, 14, 0.3), (-7, 0, 0.3, 12), (7, 0, 0.3, 12)):
        p.mb.box((cx, cy, 7.9), (sx + 0.3, sy + 0.3, 0.8), p.m('Plaster'), uv_scale=4)
    door(p, 0, -6, (0, -1), 2.2, 3.4)
    tx, ty = 5.0, -3.5
    p.mb.box((tx, ty, 11), (4.2, 4.2, 22), p.m('Plaster'), uv_scale=4)
    p.mb.box((tx, ty, 19.5), (4.4, 4.4, 1.2), p.m('RoofTileGreen'), uv_scale=2)
    for f in ((0, -1), (0, 1), (1, 0), (-1, 0)):
        for z in (8, 14): window(p, tx + f[0] * 2.1, ty + f[1] * 2.1, z, f, 0.8, 1.6, None)
    for k in range(8):
        a = k / 8 * math.tau
        p.mb.box((tx + math.cos(a) * 1.95, ty + math.sin(a) * 1.95, 22.5), (0.7, 0.7, 1.0), p.m('Plaster'))
    p.mb.box((tx, ty, 24), (2.4, 2.4, 3.2), p.m('Plaster'), uv_scale=3)
    roof(p, tx, ty, 25.6, 2.4, 2.4, 2.2, 0.15, p.m('RoofTileGreen'))
    return p.build('Minaret')

def round_tower(M):
    p = Prop(M, NAMES_BLD)
    p.mb.lathe((0, 0, 0), [(5.2, -3.0), (5.0, 0), (4.6, 12.5), (4.6, 13.0)], p.m('Stone'), 20, uv_v=4)
    p.mb.lathe((0, 0, 0), [(4.9, 13.0), (4.9, 13.6), (0.01, 13.6)], p.m('Stone'), 20)
    for k in range(12):
        a = k / 12 * math.tau
        p.mb.box((math.cos(a) * 4.5, math.sin(a) * 4.5, 14.3), (1.3, 0.8, 1.4), p.m('Stone'), (0, 0, a + math.pi / 2), uv_scale=2)
    for lvl in (4.0, 8.5):
        for k in range(4):
            a = k / 4 * math.tau + lvl
            p.mb.box((math.cos(a) * 4.62, math.sin(a) * 4.62, lvl), (0.3, 0.15, 1.4), p.m('Dark'), (0, 0, a + math.pi / 2))
    return p.build('Tower')

def wall_segment(M):
    p = Prop(M, NAMES_BLD)
    p.mb.box((0, 0, 2.5), (12, 2.4, 11), p.m('Stone'), uv_scale=3.0)
    for k in range(6): p.mb.box((-5 + k * 2, -1.0, 8.6), (1.1, 0.5, 1.2), p.m('Stone'), uv_scale=2)
    return p.build('Wall')

def warehouse(M):
    p = Prop(M, NAMES_BLD); w, d, H = 16, 10, 6.5
    walls(p, w, d, H, 'Plaster')
    p.mb.box((0, 0, 1.2), (w + 0.05, d + 0.05, 2.4), p.m('Stone'), uv_scale=3)
    door(p, 0, -d / 2, (0, -1), 3.4, 4.0, 'Wood')
    for x in (-5.5, 5.5): window(p, x, -d / 2, 4.6, (0, -1), 1.2, 1.0, None)
    roof(p, 0, 0, H, w, d, 3.6, 0.5, p.m('RoofTile'), p.m('Plaster'), 'x')
    return p.build('Warehouse')

def windmill(M):
    p = Prop(M, NAMES_BLD)
    p.mb.lathe((0, 0, 0), [(2.9, -2.5), (2.8, 0), (2.4, 7.6), (2.45, 7.8)], p.m('Plaster'), 18, uv_v=2)
    p.mb.lathe((0, 0, 7.8), [(2.7, 0), (0.01, 2.6)], p.m('Thatch'), 18)
    door(p, 0, -2.78, (0, -1), 1.1, 2.0)
    window(p, 0, -2.5, 5.2, (0, -1), 0.6, 0.7, None)
    p.mb.cyl((0, -2.2, 8.2), (0, -3.3, 8.2), 0.25, 0.22, p.m('Wood'), 8)
    body = p.build('Windmill')
    s = Prop(M, NAMES_BLD)
    for k in range(4):
        a = k / 4 * math.tau
        tip = Vector((math.cos(a) * 6.5, 0, math.sin(a) * 6.5))
        s.mb.cyl((0, 0, 0), tuple(tip), 0.12, 0.07, s.m('Wood'), 6)
        side = Vector((math.cos(a + 0.5) * 4.5, 0, math.sin(a + 0.5) * 4.5))
        ids = [s.mb.add_v(Vector((0, -0.05, 0)) + tip * 0.15), s.mb.add_v(tip + Vector((0, -0.05, 0))), s.mb.add_v(side + Vector((0, -0.05, 0)))]
        s.mb.face(ids, [(0, 0), (1, 0), (0.5, 1)], s.m('Canvas'), False)
        s.mb.face(list(reversed(ids)), [(0.5, 1), (1, 0), (0, 0)], s.m('Canvas'), False)
    sails = s.build('Windmill_Sails')
    sails.location = (0, -3.3, 8.2)
    return body, sails

def quay(M):
    p = Prop(M, NAMES_BLD)
    p.mb.box((0, 0, -0.75), (10, 5, 4.5), p.m('Stone'), uv_scale=3)
    p.mb.box((0, 0, 1.55), (10, 5, 0.1), p.m('Paving'), uv_scale=3)
    p.mb.box((0, -2.35, 1.7), (10, 0.4, 0.25), p.m('Trim'), uv_scale=2)
    p.mb.cyl((3, -1.9, 1.6), (3, -1.9, 2.3), 0.22, 0.18, p.m('Iron'), 8)
    return p.build('Quay')

def pier(M):
    p = Prop(M, NAMES_BLD)
    for k in range(10): p.mb.box((-2.25 + k * 0.5, 0, 1.5), (0.46, 6.0, 0.18), p.m('Wood'), uv_scale=2)
    for y in (-2.4, 2.4): p.mb.box((0, y, 1.3), (5.2, 0.3, 0.3), p.m('Wood'), uv_scale=2)
    for x in (-2.4, 2.4):
        for y in (-2.4, 2.4): p.mb.cyl((x, y, -4.0), (x, y, 1.9), 0.18, 0.16, p.m('Wood'), 8)
    return p.build('Pier')

def cargo(M):
    p = Prop(M, NAMES_BLD)
    for (x, y, z, r) in ((0, 0, 0.4, 0), (0.85, 0.1, 0.4, 0.2), (0.4, 0.05, 1.2, -0.1)):
        p.mb.box((x, y, z), (0.8, 0.8, 0.8), p.m('Wood'), (0, 0, r), uv_scale=0.8)
    prof = [(0.001, 0)] + [(0.3 + 0.06 * math.sin(i / 8 * math.pi), i / 8 * 0.8) for i in range(9)] + [(0.001, 0.8)]
    for (x, y) in ((-1.0, 0.3), (-1.0, -0.4), (-1.6, 0)):
        p.mb.lathe((x, y, 0), prof, p.m('Wood'), 12)
        for hz in (0.15, 0.65): p.mb.torus((x, y, hz), 0.34, 0.02, p.m('Iron'), 14, 4)
    return p.build('Cargo')


# ======================================================================= nature
NAMES_NAT = ['Bark', 'FoliagePine', 'FoliageCypress', 'FoliageOlive', 'FoliagePalm', 'FoliageBush', 'Rock', 'FoliageOak', 'FoliageFir']

def stone_pine(M):
    p = Prop(M, NAMES_NAT)
    pts = [(0.03 * t * t * 8, 0.015 * t * 8, t * 7.2) for t in np.linspace(0, 1, 7)]
    p.mb.tube(pts, [0.42 - 0.22 * t for t in np.linspace(0, 1, 7)], p.m('Bark'), 8)
    top = Vector(pts[-1])
    for k, a in enumerate(np.linspace(0, math.tau, 4, endpoint=False)):
        p.mb.tube([tuple(top - Vector((0, 0, 0.8))), tuple(top + Vector((math.cos(a) * 1.8, math.sin(a) * 1.8, 0.5)))], 0.14, p.m('Bark'), 5)
    s = len(p.mb.v)
    c = top + Vector((0, 0, 1.1))
    p.mb.blob(tuple(c), (3.3, 3.3, 1.2), p.m('FoliagePine'), 2, 1, 0.08)
    for k, a in enumerate(np.linspace(0, math.tau, 6, endpoint=False)):
        p.mb.blob(tuple(c + Vector((math.cos(a) * 2.4, math.sin(a) * 2.4, -0.25 + 0.2 * math.sin(a * 3)))), (1.9, 1.9, 0.9), p.m('FoliagePine'), 1, 10 + k, 0.1)
    p.rules.append((s, len(p.mb.v), tuple(c - Vector((0, 0, 1.2))), 0.85, False))
    return p.build('Tree_StonePine')

def cypress(M):
    p = Prop(M, NAMES_NAT)
    p.mb.cyl((0, 0, 0), (0, 0, 1.4), 0.25, 0.2, p.m('Bark'), 6)
    s = len(p.mb.v)
    prof = [(max(0.02, 1.25 * math.sin(math.pi * t) ** 0.7 * (1 - 0.35 * t)), 0.8 + t * 9.5) for t in np.linspace(0, 1, 12)]
    p.mb.lathe((0, 0, 0), prof, p.m('FoliageCypress'), 10)
    for k in range(4):
        z = 3 + k * 1.6; a = k * 2.1
        p.mb.blob((math.cos(a) * 0.6, math.sin(a) * 0.6, z), (0.9, 0.9, 1.4), p.m('FoliageCypress'), 1, 20 + k, 0.12)
    p.rules.append((s, len(p.mb.v), (0, 0, 5.5), 0.6, True))
    return p.build('Tree_Cypress')

def olive(M):
    p = Prop(M, NAMES_NAT)
    for k, (dx, dy) in enumerate(((0.5, 0.2), (-0.4, 0.4), (0.1, -0.5))):
        p.mb.tube([(0, 0, 0), (dx * 0.6, dy * 0.6, 1.2), (dx * 1.3, dy * 1.3, 2.3)], [0.32, 0.22, 0.12], p.m('Bark'), 6)
    s = len(p.mb.v)
    for k, (x, y, z, r) in enumerate(((0, 0, 3.2, 1.9), (1.2, 0.5, 2.8, 1.3), (-1.1, 0.6, 2.9, 1.3), (0.2, -1.2, 2.8, 1.2), (0, 0, 4.0, 1.2))):
        p.mb.blob((x, y, z), (r, r, r * 0.75), p.m('FoliageOlive'), 1, 30 + k, 0.14)
    p.rules.append((s, len(p.mb.v), (0, 0, 2.7), 0.8, False))
    return p.build('Tree_Olive')

def palm(M):
    p = Prop(M, NAMES_NAT)
    pts = [(0.9 * t * t, 0.3 * t, 8.5 * t) for t in np.linspace(0, 1, 14)]
    p.mb.tube(pts, [0.32 + 0.05 * (k % 2) - 0.08 * k / 13 for k in range(14)], p.m('Bark'), 8)
    top = Vector(pts[-1])
    for k in range(10):
        a = k / 10 * math.tau + 0.2
        d = Vector((math.cos(a), math.sin(a), 0))
        n = 7; ids_l, ids_r = [], []
        for j in range(n + 1):
            t = j / n; L = 4.2 * t
            ctr = top + d * L + Vector((0, 0, 1.0 * math.sin(t * 2.4) - 1.6 * t * t))
            side = Vector((-d.y, d.x, 0)) * (0.55 * math.sin(math.pi * min(1, t * 1.2)) + 0.05)
            ids_l.append(p.mb.add_v(ctr - side)); ids_r.append(p.mb.add_v(ctr + side + Vector((0, 0, -0.15))))
        for j in range(n):
            p.mb.face([ids_l[j], ids_r[j], ids_r[j + 1], ids_l[j + 1]], [(0, j / n), (1, j / n), (1, (j + 1) / n), (0, (j + 1) / n)], p.m('FoliagePalm'))
    for k in range(4):
        p.mb.blob(tuple(top + Vector((math.cos(k * 1.6) * 0.35, math.sin(k * 1.6) * 0.35, -0.3))), (0.25, 0.25, 0.25), p.m('Bark'), 1, 60 + k, 0.05)
    return p.build('Tree_Palm')

def oak(M):
    """Northern broadleaf (oak, beech, ash): a stout trunk and a broad, round crown of clumped foliage."""
    p = Prop(M, NAMES_NAT)
    p.mb.tube([(0, 0, 0), (0.1, 0.05, 2.0), (0.2, 0.1, 3.6)], [0.48, 0.36, 0.24], p.m('Bark'), 8)
    for k, (dx, dy) in enumerate(((1.0, 0.3), (-0.8, 0.7), (0.2, -1.0))):
        p.mb.tube([(0.15, 0.08, 3.0), (dx * 1.4, dy * 1.4, 4.4)], [0.2, 0.1], p.m('Bark'), 5)
    s = len(p.mb.v)
    for k, (x, y, z, r) in enumerate(((0, 0, 5.6, 2.6), (1.7, 0.6, 4.9, 1.8), (-1.6, 1.0, 5.0, 1.8), (0.4, -1.8, 4.8, 1.8),
                                      (-0.9, -1.0, 5.9, 1.6), (0.6, 0.9, 6.8, 1.6))):
        p.mb.blob((x, y, z), (r, r, r * 0.8), p.m('FoliageOak'), 1, 90 + k, 0.13)
    p.rules.append((s, len(p.mb.v), (0, 0, 4.8), 0.85, False))
    return p.build('Tree_Oak')

def fir(M):
    """Northern conifer (spruce, fir, Scots pine of the North): tiers of drooping boughs on a tall spire."""
    p = Prop(M, NAMES_NAT)
    p.mb.cyl((0, 0, 0), (0, 0, 9.5), 0.3, 0.06, p.m('Bark'), 6)
    s = len(p.mb.v)
    for k in range(5):
        z0 = 1.2 + k * 1.75; rr = 2.5 - k * 0.45
        prof = [(0.05, z0 + 2.2 - k * 0.12), (rr * 0.55, z0 + 1.0), (rr, z0), (rr * 0.85, z0 - 0.15), (0.05, z0 + 0.2)]
        p.mb.lathe((0, 0, 0), prof, p.m('FoliageFir'), 9, outward=True)
    p.rules.append((s, len(p.mb.v), (0, 0, 5.0), 0.7, True))
    return p.build('Tree_Fir')

def bush(M):
    p = Prop(M, NAMES_NAT); s = len(p.mb.v)
    for k, (x, y, r) in enumerate(((0, 0, 1.0), (0.8, 0.3, 0.7), (-0.7, 0.4, 0.75), (0.1, -0.7, 0.7))):
        p.mb.blob((x, y, r * 0.6), (r, r, r * 0.7), p.m('FoliageBush'), 1, 70 + k, 0.15)
    p.rules.append((s, len(p.mb.v), (0, 0, 0.2), 0.8, False))
    return p.build('Bush')

def rock(M, name, seed):
    p = Prop(M, NAMES_NAT)
    p.mb.blob((0, 0, 0.6), (2.2, 1.7, 1.4), p.m('Rock'), 2, seed, 0.28)
    return p.build(name)


# ======================================================================= the North (Stage 1.23)
# English timber-framed houses and thatched cottages; French stone-and-slate and Norman half-timbered houses;
# Dutch and Hanseatic brick houses with crow-stepped gables to the street; Scottish harled stone with
# crow-stepped side gables; Danish-Norwegian painted board houses under turf; gothic stone and brick churches
# with spires; a brick warehouse.
NAMES_N = NAMES_BLD + ['Slate', 'RoofTileDark', 'Brick', 'GreyStone', 'Timber', 'BoardRed', 'BoardOchre', 'Turf']

def n_walls(p, w, d, H, mat, plinth='GreyStone', y0=0.0):
    p.mb.box((0, y0, H / 2), (w, d, H), p.m(mat), uv_scale=4.0 if mat != 'Brick' else 3.0)
    p.mb.box((0, y0, -1.3), (w + 0.25, d + 0.25, 3.4), p.m(plinth), uv_scale=3.0)

def n_windows(p, w, d, floors, fh, shutters=None, door_x=0.0, sides=False, y_front=None, w_win=0.9, h_win=1.3):
    """Windows on the front and back (and the sides if asked), none where the door is."""
    yf = -d / 2 if y_front is None else y_front
    for (face, y) in (((0, -1), yf), ((0, 1), d / 2)):
        n = max(1, int(w / 2.6))
        for f in range(floors):
            z = 0.4 + f * fh + fh * 0.55
            for k in range(n):
                x = -w / 2 + w * (k + 0.5) / n
                if f == 0 and face == (0, -1) and abs(x - door_x) < 1.3: continue
                window(p, x, y, z, face, w_win, h_win, shutters)
    if sides:
        for sx in (-1, 1):
            for f in range(floors):
                window(p, sx * w / 2, 0, 0.4 + f * fh + fh * 0.55, (sx, 0), w_win, h_win, None)

def timbers(p, w, d, z0, z1, close=False, y_front=None):
    """Dark timber framing over a storey's four walls: sill and head beams, studs, and braces on the gable ends."""
    mb = p.mb; T = p.m('Timber'); h = z1 - z0; zc = (z0 + z1) / 2
    yf = -d / 2 if y_front is None else y_front
    dd = d / 2 - yf if y_front is not None else d          # depth of this storey
    yc = (d / 2 + yf) / 2
    for (y, nrm) in ((yf - 0.05, -1), (d / 2 + 0.05, 1)):
        for z in (z0 + 0.1, z1 - 0.1):
            mb.box((0, y, z), (w + 0.1, 0.12, 0.22), T)
        step = 0.55 if close else 1.25
        n = max(2, int(w / step))
        for k in range(n + 1):
            x = -w / 2 + w * k / n
            mb.box((x, y, zc), (0.16, 0.12, h), T)
        if not close:
            mb.box((0, y, z0 + h * 0.45), (w, 0.1, 0.14), T)            # mid rail
    for sx in (-1, 1):
        x = sx * (w / 2 + 0.05)
        for z in (z0 + 0.1, z1 - 0.1):
            mb.box((x, yc, z), (0.12, dd + 0.1, 0.22), T)
        n = max(2, int(dd / (0.55 if close else 1.25)))
        for k in range(n + 1):
            mb.box((x, yf + dd * k / n, zc), (0.12, 0.16, h), T)
        if not close:
            for sy in (-1, 1):                                        # corner braces
                mb.box((x, yc + sy * (dd / 2 - 0.9), zc), (0.1, 0.15, h * 1.15), T, (sy * 0.55, 0, 0))

def crow_steps(p, span, H, rh, at, axis, mat, n=5, thick=0.5):
    """A crow-stepped gable: stepped parapet over the roof's end, on the plane y = at (axis 'y': ridge front-to-back)
    or x = at (axis 'x': ridge side-to-side)."""
    sh = rh / n
    for i in range(n):
        wi = span * (n - i) / n + 0.25
        z = H + i * sh + sh / 2 + 0.25
        if axis == 'y': p.mb.box((0, at, z), (wi, thick, sh + 0.02), p.m(mat), uv_scale=3)
        else: p.mb.box((at, 0, z), (thick, wi, sh + 0.02), p.m(mat), uv_scale=3)
    if axis == 'y': p.mb.box((0, at, H + rh + 0.6), (0.6, thick, 0.9), p.m(mat), uv_scale=3)
    else: p.mb.box((at, 0, H + rh + 0.6), (thick, 0.6, 0.9), p.m(mat), uv_scale=3)

def tudor(M, name, w, d, floors, jetty=0.0, roof_mat='RoofTileDark', close=False, chimney=True):
    """English (and, with close studding under slate, Norman) timber-framed house; upper floors jettied forward."""
    p = Prop(M, NAMES_N); fh = 3.0; H = 0.4 + floors * fh
    n_walls(p, w, d, 0.4 + fh, 'Plaster')
    door(p, 0, -d / 2, (0, -1), 1.2, 2.2, 'Door')
    timbers(p, w, d, 0.4, 0.4 + fh, close)
    n_windows(p, w, d, 1, fh, None, w_win=1.1, h_win=1.1)
    if floors > 1:
        yf = -d / 2 - jetty
        up = H - (0.4 + fh)
        p.mb.box((0, -jetty / 2, 0.4 + fh + up / 2), (w, d + jetty, up), p.m('Plaster'), uv_scale=4)
        p.mb.box((0, yf + 0.3, 0.4 + fh - 0.08), (w + 0.1, 0.6, 0.25), p.m('Timber'))          # jetty bressumer
        for f in range(1, floors):
            timbers(p, w, d, 0.4 + f * fh, 0.4 + (f + 1) * fh, close, y_front=yf)
            for k in range(max(1, int(w / 2.6))):
                x = -w / 2 + w * (k + 0.5) / max(1, int(w / 2.6))
                window(p, x, yf, 0.4 + f * fh + fh * 0.55, (0, -1), 1.3, 1.1, None)
                window(p, x, d / 2, 0.4 + f * fh + fh * 0.55, (0, 1), 1.3, 1.1, None)
    rh = 0.8 * w
    roof(p, 0, -jetty / 2, H, w, d + jetty, rh, 0.35, p.m(roof_mat), p.m('Plaster'), 'y' if d + jetty >= w else 'x')
    if chimney:
        p.mb.box((w * 0.3, d * 0.2, H + rh * 0.6), (0.9, 0.9, rh * 1.2), p.m('Brick'), uv_scale=3)
    return p.build(name)

def cottage_thatch(M, name='Cottage_Thatch'):
    """Whitewashed cottage under a deep thatch (England, Scotland, Ireland)."""
    p = Prop(M, NAMES_N); w, d, H = 9, 5.5, 3.0
    n_walls(p, w, d, H, 'Plaster')
    door(p, -1.5, -d / 2, (0, -1), 1.1, 2.0, 'Door')
    for x in (1.2, 3.0): window(p, x, -d / 2, 1.8, (0, -1), 0.8, 0.9, None)
    window(p, -2.5, d / 2, 1.8, (0, 1), 0.8, 0.9, None)
    roof(p, 0, 0, H, w, d, 3.6, 0.6, p.m('Thatch'), None, 'x')
    p.mb.box((w / 2 - 0.6, 0, H + 2.6), (0.9, 0.9, 2.4), p.m('Plaster'), uv_scale=3)
    return p.build(name)

def french_stone(M, name, w, d, floors):
    """Breton / Norman stone house under a steep slate hip roof with dormers."""
    p = Prop(M, NAMES_N); fh = 3.0; H = 0.4 + floors * fh
    n_walls(p, w, d, H, 'GreyStone')
    door(p, 0, -d / 2, (0, -1), 1.3, 2.4, 'Door')
    n_windows(p, w, d, floors, fh, 'ShutterBlue', w_win=1.0, h_win=1.5)
    for sx in (-1, 1):
        for sy in (-1, 1): p.mb.box((sx * w / 2, sy * d / 2, H / 2), (0.4, 0.4, H), p.m('Trim'), uv_scale=2)
    rh = 0.75 * min(w, d) + 1.0
    roof(p, 0, 0, H, w, d, rh, 0.3, p.m('Slate'), None, 'x' if w >= d else 'y')
    for x in ([-w / 4, w / 4] if w > 7 else [0]):                         # dormers on the front slope
        y = -d / 4; z = H + rh * 0.42
        p.mb.box((x, y - 0.2, z), (1.4, 1.6, 1.5), p.m('GreyStone'), uv_scale=2)
        window(p, x, y - 1.0, z, (0, -1), 0.7, 0.9, None)
        roof(p, x, y - 0.2, z + 0.75, 1.4, 1.6, 0.9, 0.12, p.m('Slate'), p.m('GreyStone'), 'y')
    p.mb.box((w * 0.35, 0, H + rh * 0.55), (0.9, 0.9, rh * 1.0), p.m('GreyStone'), uv_scale=3)
    return p.build(name)

def stepped(M, name, w, d, floors, wall='Brick', roof_mat='RoofTileDark', shutters='ShutterGreen', hoist=True):
    """Dutch / Hanseatic town house: narrow brick front, crow-stepped gable to the street."""
    p = Prop(M, NAMES_N); fh = 3.0; H = 0.4 + floors * fh
    n_walls(p, w, d, H, wall)
    door(p, -w * 0.2, -d / 2, (0, -1), 1.2, 2.4, 'Door')
    n_windows(p, w, d, floors, fh, None, door_x=-w * 0.2, w_win=1.1, h_win=1.6)
    for k in range(max(1, int(w / 2.6))):                                 # ground-floor shutters
        x = -w / 2 + w * (k + 0.5) / max(1, int(w / 2.6))
        if abs(x + w * 0.2) > 1.3:
            for sgn in (-1, 1): p.mb.box((x + sgn * 0.85, -d / 2 - 0.06, 0.4 + fh * 0.55), (0.55, 0.05, 1.6), p.m(shutters))
    for f in range(1, floors):                                            # white brick bands between storeys
        p.mb.box((0, -d / 2 - 0.04, 0.4 + f * fh), (w + 0.05, 0.1, 0.18), p.m('Trim'))
    rh = 1.05 * w
    roof(p, 0, 0, H, w, d, rh, 0.05, p.m(roof_mat), p.m(wall), 'y')
    crow_steps(p, w, H, rh, -d / 2 + 0.2, 'y', wall, 5)
    crow_steps(p, w, H, rh, d / 2 - 0.2, 'y', wall, 5)
    window(p, 0, -d / 2 - 0.25, H + rh * 0.35, (0, -1), 0.8, 1.0, None)   # loft window in the gable
    if hoist:
        p.mb.box((0, -d / 2 - 0.8, H + rh * 0.62), (0.2, 1.4, 0.2), p.m('Timber'))
    return p.build(name)

def scots(M, name, w, d, floors):
    """Scottish harled stone house: grey walls, slate roof, crow-stepped gables at the ends."""
    p = Prop(M, NAMES_N); fh = 3.0; H = 0.4 + floors * fh
    n_walls(p, w, d, H, 'GreyStone')
    door(p, 0, -d / 2, (0, -1), 1.2, 2.3, 'Door')
    n_windows(p, w, d, floors, fh, None, w_win=0.9, h_win=1.3)
    rh = 0.7 * d + 0.5
    roof(p, 0, 0, H, w, d, rh, 0.05, p.m('Slate'), p.m('GreyStone'), 'x')
    crow_steps(p, d, H, rh, -w / 2 + 0.2, 'x', 'GreyStone', 4)
    crow_steps(p, d, H, rh, w / 2 - 0.2, 'x', 'GreyStone', 4)
    for sx in (-1, 1): p.mb.box((sx * (w / 2 - 0.3), 0, H + rh + 1.0), (0.9, 1.4, 1.6), p.m('GreyStone'), uv_scale=3)  # gable chimneys
    return p.build(name)

def nordic(M, name, w, d, floors, board='BoardRed', roof_mat='Turf'):
    """Danish-Norwegian wooden house: painted boards, white trim, a turf or slate roof."""
    p = Prop(M, NAMES_N); fh = 2.9; H = 0.4 + floors * fh
    p.mb.box((0, 0, H / 2), (w, d, H), p.m(board), (0, 0, 0), uv_scale=3)
    p.mb.box((0, 0, -1.3), (w + 0.25, d + 0.25, 3.4), p.m('GreyStone'), uv_scale=3)
    for sx in (-1, 1):
        for sy in (-1, 1): p.mb.box((sx * w / 2, sy * d / 2, H / 2), (0.25, 0.25, H), p.m('Trim'))
    door(p, 0, -d / 2, (0, -1), 1.1, 2.1, 'Door')
    n_windows(p, w, d, floors, fh, None, w_win=0.9, h_win=1.1)
    rh = 0.45 * d + 0.4
    roof(p, 0, 0, H, w, d, rh, 0.45, p.m(roof_mat), p.m(board), 'x')
    p.mb.box((w * 0.25, 0, H + rh * 0.7), (0.8, 0.8, rh * 0.9), p.m('GreyStone'), uv_scale=3)
    return p.build(name)

def church_north(M, name, wall='GreyStone', roof_mat='Slate', spire_mat='Slate', brick=False):
    """Gothic parish church of the North: nave under a steep roof, west tower and a tall spire."""
    p = Prop(M, NAMES_N); w, d, H = 11, 24, 10
    n_walls(p, w, d, H, wall)
    roof(p, 0, 0, H, w, d, 7.5, 0.4, p.m(roof_mat), p.m(wall), 'y')
    for k in range(4):                                                    # tall lancet windows and buttresses
        y = -d / 2 + 4.5 + k * 5
        for sx in (-1, 1):
            window(p, sx * w / 2, y, 5.5, (sx, 0), 1.2, 4.2, None)
            p.mb.box((sx * (w / 2 + 0.4), y + 2.5, 3.5), (0.8, 0.9, 7.0), p.m(wall), uv_scale=3)
    window(p, 0, d / 2, 6.5, (0, 1), 3.0, 5.0, None)                       # east window
    tw_, th_ = 6.5, 20.0
    ty = -d / 2 - tw_ / 2 + 0.5
    p.mb.box((0, ty, th_ / 2), (tw_, tw_, th_), p.m(wall), uv_scale=3)
    p.mb.box((0, ty, -1.3), (tw_ + 0.3, tw_ + 0.3, 3.4), p.m('GreyStone'), uv_scale=3)
    door(p, 0, ty - tw_ / 2, (0, -1), 2.2, 3.8, 'Door')
    for f in ((0, -1), (0, 1), (1, 0), (-1, 0)):
        window(p, f[0] * tw_ / 2, ty + f[1] * tw_ / 2, th_ - 3.5, f, 1.2, 2.8, None)
    p.mb.box((0, ty, th_ + 0.3), (tw_ + 0.5, tw_ + 0.5, 0.6), p.m(wall), uv_scale=3)
    if brick:
        # Low Countries: an octagonal lantern on the tower, then a slender spire
        p.mb.cyl((0, ty, th_ + 0.6), (0, ty, th_ + 5.5), 2.4, 2.4, p.m(wall), 8, uv_scale=3)
        p.mb.lathe((0, ty, th_ + 5.5), [(2.8, 0), (0.05, 11.0)], p.m(spire_mat), 8)
    else:
        for sx in (-1, 1):
            for sy in (-1, 1):                                             # corner pinnacles
                p.mb.lathe((sx * (tw_ / 2 - 0.3), ty + sy * (tw_ / 2 - 0.3), th_ + 0.6), [(0.45, 0), (0.03, 2.6)], p.m(wall), 6)
        p.mb.lathe((0, ty, th_ + 0.6), [(3.0, 0), (0.05, 17.0)], p.m(spire_mat), 8)
    p.mb.box((0, ty, th_ + (17.6 if not brick else 16.5) + 0.8), (0.12, 0.12, 1.6), p.m('Iron'))
    return p.build(name)

def warehouse_north(M):
    p = Prop(M, NAMES_N); w, d, H = 14, 10, 7.0
    n_walls(p, w, d, H, 'Brick')
    door(p, 0, -d / 2, (0, -1), 3.2, 4.0, 'Wood')
    for x in (-4.5, 4.5): window(p, x, -d / 2, 5.0, (0, -1), 1.2, 1.2, None)
    rh = 6.0
    roof(p, 0, 0, H, w, d, rh, 0.3, p.m('RoofTileDark'), p.m('Brick'), 'y')
    crow_steps(p, w, H, rh, -d / 2 + 0.2, 'y', 'Brick', 6)
    p.mb.box((0, -d / 2 - 0.9, H + rh * 0.55), (0.25, 1.6, 0.25), p.m('Timber'))
    return p.build('Warehouse_North')

def north_buildings(M):
    tudor(M, 'House_Tudor_A', 7, 8, 2, jetty=0.6)
    tudor(M, 'House_Tudor_B', 6, 8, 3, jetty=0.5, chimney=False)
    cottage_thatch(M)
    french_stone(M, 'House_French_A', 9, 7, 2)
    tudor(M, 'House_French_B', 6, 8, 3, jetty=0.4, roof_mat='Slate', close=True, chimney=False)
    stepped(M, 'House_Dutch_A', 6, 11, 3)
    stepped(M, 'House_Dutch_B', 7, 10, 2, shutters='ShutterBlue')
    stepped(M, 'House_Hanse', 8, 12, 4, roof_mat='RoofTileDark', hoist=True)
    scots(M, 'House_Scots_A', 9, 6, 2)
    scots(M, 'House_Scots_B', 7, 6.5, 3)
    nordic(M, 'House_Nordic_A', 9, 6, 1, 'BoardRed', 'Turf')
    nordic(M, 'House_Nordic_B', 8, 6.5, 2, 'BoardOchre', 'Slate')
    church_north(M, 'Church_Gothic')
    church_north(M, 'Church_Brick', 'Brick', 'RoofTileDark', 'Slate', brick=True)
    warehouse_north(M)


# ======================================================================= main
# ======================================================================= smaller Portuguese towns and villages
NAMES_X = NAMES_BLD + ['Field', 'Salt', 'Brine', 'PaintRed']

# ======================================================================= Russia (Stage 1.47)
NAMES_RUS = NAMES_N + ['Logs', 'Shingle']

def logs_tex(name, n=512, rows=10, seed=29):
    """Walls of round pine logs laid one on another: each row shaded like a cylinder, dark caulked seams of moss."""
    rng = np.random.default_rng(seed); yy, xx = np.mgrid[0:n, 0:n] / n
    v = (yy * rows) % 1.0; row = np.floor(yy * rows).astype(int)
    a = np.ones((n, n, 3)) * np.array([0.52, 0.38, 0.24])
    tint = 0.9 + 0.2 * rng.random(rows); a *= tint[row][..., None]
    grain = periodic_noise(n, 48, seed + 1, 3); a *= (0.9 + 0.18 * grain)[..., None]
    a *= (0.62 + 0.5 * np.sin(np.pi * v) ** 0.6)[..., None]
    seam = (v < 0.05) | (v > 0.95); a[seam] = a[seam] * 0.3 + np.array([0.2, 0.22, 0.12]) * 0.4
    hgt = np.sin(np.pi * v) ** 0.5
    return save_png(name, a), save_png(name + '_n', normal_from_height(hgt * 0.9 + grain * 0.1, 2.5), colorspace='Non-Color')

def onion(p, x, y, z, r, mat):
    """An onion dome on its drum, shingled, with an Orthodox cross on top."""
    p.mb.cyl((x, y, z), (x, y, z + 1.4 * r), r * 0.62, r * 0.62, p.m('Logs'), 12, uv_scale=2)
    z2 = z + 1.4 * r
    p.mb.lathe((x, y, z2), [(r * 0.62, 0), (r * 0.95, 0.35 * r), (r * 1.05, 0.85 * r), (r * 0.82, 1.45 * r), (r * 0.42, 1.95 * r),
                            (r * 0.14, 2.35 * r), (0.03, 2.7 * r)], p.m(mat), 14)
    zt = z2 + 2.7 * r
    p.mb.box((x, y, zt + 0.9), (0.1, 0.1, 1.8), p.m('Iron'))
    p.mb.box((x, y, zt + 1.35), (0.7, 0.1, 0.1), p.m('Iron'))
    p.mb.box((x, y, zt + 1.6), (0.36, 0.1, 0.08), p.m('Iron'))
    p.mb.box((x, y, zt + 0.55), (0.5, 0.1, 0.08), p.m('Iron'), rot=(0, 0.35, 0))

def izba(M, name, w, d, floors, high=True):
    """A Russian log house (izba): round-log walls on a raised log basement (podklet), small windows in carved frames,
    and a steep gabled roof of boards with a carved ridge-log at the gable."""
    p = Prop(M, NAMES_RUS); base = 1.2 if high else 0.4; fh = 2.8; H = base + floors * fh
    p.mb.box((0, 0, H / 2 - 0.5), (w, d, H + 1.0), p.m('Logs'), uv_scale=3)
    for sx in (-1, 1):                                           # the log ends sticking out at the corners
        for sy in (-1, 1):
            for k in range(int(H / 0.6)):
                p.mb.cyl((sx * (w / 2 + 0.3), sy * (d / 2 - 0.15), 0.3 + k * 0.6), (sx * (w / 2 - 0.1), sy * (d / 2 - 0.15), 0.3 + k * 0.6), 0.16, 0.16, p.m('Logs'), 6)
    door(p, -w * 0.3, -d / 2, (0, -1), 1.0, 2.0, 'Door')
    p.mb.box((-w * 0.3, -d / 2 - 0.7, base / 2 - 0.4), (1.5, 1.4, base + 0.8), p.m('Wood'))          # the porch steps
    for f in range(floors):
        z = base + f * fh + 1.2
        for x in ((0.15 * w, 0.38 * w) if w > 7 else (0.25 * w,)):
            p.mb.box((x, -d / 2 - 0.06, z), (0.7, 0.12, 0.8), p.m('Dark'))
            p.mb.box((x, -d / 2 - 0.1, z + 0.58), (1.15, 0.12, 0.32), p.m('Trim'))                       # the carved frame
            p.mb.box((x, -d / 2 - 0.1, z - 0.5), (1.0, 0.14, 0.14), p.m('Trim'))
        for sx in (-1, 1): p.mb.box((sx * w / 2, 0, z), (0.12, 0.7, 0.8), p.m('Dark'))
    rh = 0.62 * w
    roof(p, 0, 0, H, w, d, rh, 0.6, p.m('Wood'), p.m('Logs'), 'y')
    p.mb.cyl((0, -d / 2 - 0.7, H + rh - 0.1), (0, d / 2 + 0.7, H + rh - 0.1), 0.2, 0.2, p.m('Logs'), 6)            # the ridge log
    p.mb.box((0, -d / 2 - 0.8, H + rh + 0.25), (0.15, 0.5, 0.9), p.m('Logs'))                                 # its carved end (the okhlupen)
    p.mb.box((w * 0.2, d * 0.15, H + rh * 0.6), (0.8, 0.8, rh * 1.0), p.m('GreyStone'), uv_scale=3)
    return p.build(name)

def church_wooden(M, name='Church_Wooden'):
    """A Russian log church of the north (the 'cage' type, klet'): a log nave under a steep roof crowned by a drum and a
    shingled onion dome with its cross, a smaller apse to the east, and a covered porch and gallery to the west."""
    p = Prop(M, NAMES_RUS); w, d, H = 8.0, 11.0, 6.5
    p.mb.box((0, 0, H / 2 - 0.6), (w, d, H + 1.2), p.m('Logs'), uv_scale=3)
    roof(p, 0, 0, H, w, d, 5.5, 0.5, p.m('Shingle'), p.m('Logs'), 'y')
    p.mb.box((0, d / 2 + 2.0, 2.4), (5.0, 4.0, 6.0), p.m('Logs'), uv_scale=3)                                 # the apse
    roof(p, 0, d / 2 + 2.0, 5.4, 5.0, 4.0, 2.8, 0.4, p.m('Shingle'), p.m('Logs'), 'y')
    onion(p, 0, d / 2 + 2.0, 7.6, 0.8, 'Shingle')
    p.mb.box((0, -d / 2 - 2.2, 1.6), (w + 1.0, 4.4, 4.4), p.m('Logs'), uv_scale=3)                            # the refectory porch
    roof(p, 0, -d / 2 - 2.2, 3.8, w + 1.0, 4.4, 2.2, 0.5, p.m('Wood'), p.m('Logs'), 'x')
    door(p, 0, -d / 2 - 4.4, (0, -1), 1.4, 2.4, 'Door')
    for y in (-d / 4, d / 4):
        for sx in (-1, 1): p.mb.box((sx * w / 2, y, 3.6), (0.14, 0.6, 0.9), p.m('Dark'))
    onion(p, 0, 0, H + 4.6, 1.3, 'Shingle')
    return p.build(name)

# ======================================================================= Oceania (Stage 1.50)
def fale(M, name='House_Fale', rx=4.6, ry=3.4):
    """The Samoan and Tongan fale: an oval house open all round, a domed thatch roof on a ring of posts and a tall centre
    post, raised on a platform of stones (paepae) with a step."""
    p = Prop(M, NAMES_N); H = 2.0; zb = 0.6
    p.mb.lathe((0, 0, -1.2), [(rx + 1.2, 0), (rx + 1.2, 1.8), (0.01, 1.8)], p.m('GreyStone'), 20, scale=(1, ry / rx, 1))
    p.mb.box((0, -ry - 1.6, 0.0), (2.0, 0.9, 0.6), p.m('GreyStone'))
    for k in range(14):
        a = 2 * math.pi * k / 14; x, y = rx * math.cos(a), ry * math.sin(a)
        p.mb.cyl((x, y, zb), (x, y, zb + H), 0.12, 0.1, p.m('Timber'), 6)
    p.mb.cyl((0, 0, zb), (0, 0, zb + H + 3.4), 0.18, 0.15, p.m('Timber'), 8)
    p.mb.lathe((0, 0, zb + H - 0.5), [(rx + 0.9, 0), (rx * 0.92, 0.9), (rx * 0.7, 2.1), (rx * 0.38, 3.2), (0.01, 3.9)], p.m('Thatch'), 22,
               scale=(1, ry / rx, 1))
    return p.build(name)

def hale(M, name='House_Hale', w=6.5, d=4.4):
    """The Hawaiian hale and the Maori whare: a low house of thatch under a steep gabled roof of pili grass or raupo,
    its ridge-pole projecting, on a low stone-edged platform, the door in the gable end."""
    p = Prop(M, NAMES_N); H = 1.5
    p.mb.box((0, 0, -0.6), (w + 1.6, d + 1.6, 1.6), p.m('GreyStone'), uv_scale=3)
    p.mb.box((0, 0, H / 2 + 0.2), (w, d, H), p.m('Thatch'), uv_scale=3)
    roof(p, 0, 0, H + 0.2, w, d, 0.85 * d + 1.2, 0.5, p.m('Thatch'), p.m('Thatch'), 'x')
    p.mb.cyl((-w / 2 - 1.0, 0, H + 0.2 + 0.85 * d + 1.2), (w / 2 + 1.0, 0, H + 0.2 + 0.85 * d + 1.2), 0.12, 0.12, p.m('Timber'), 6)
    p.mb.box((-w / 2 - 0.04, 0, 1.0), (0.1, 0.9, 1.3), p.m('Dark'))
    for sy in (-1, 1): p.mb.box((-w / 2 - 0.1, sy * 0.55, 1.0), (0.16, 0.16, 1.6), p.m('BoardRed'))     # carved door posts
    return p.build(name)

def marae(M, name='Marae'):
    """The marae: a paved court before a stepped platform of coral and basalt (ahu) with upright slabs -- Ra'iatea's
    Taputapuatea, Tonga's stone-faced langi and Hawai'i's heiau -- and a small god-house of thatch on posts beside it."""
    p = Prop(M, NAMES_N)
    p.mb.box((0, 0, -0.9), (24.0, 18.0, 2.0), p.m('Paving'), uv_scale=3)                         # the court
    for k, (wd, dp) in enumerate(((20.0, 5.5), (17.0, 4.3), (14.0, 3.1))):                      # the ahu, in three steps
        p.mb.box((0, 6.0, 0.1 + 0.8 * k + 0.4), (wd, dp, 0.8), p.m('GreyStone'), uv_scale=2)
    for k in range(9):                                                                         # its upright slabs
        x = -9.0 + k * 2.25; h = 1.6 if k % 2 else 2.4
        p.mb.box((x, 3.0, h / 2 + 0.1), (1.1, 0.35, h), p.m('Stone'))
    for x in (-7.0, 7.0):                                                                      # the god-house (fare atua)
        for sx in (-0.9, 0.9):
            for sy in (-0.7, 0.7): p.mb.cyl((x + sx, -4.0 + sy, 0.1), (x + sx, -4.0 + sy, 2.4), 0.1, 0.1, p.m('Timber'), 6)
        p.mb.box((x, -4.0, 2.5), (2.2, 1.8, 0.2), p.m('Timber'))
        roof(p, x, -4.0, 2.6, 2.2, 1.8, 1.8, 0.3, p.m('Thatch'), p.m('Thatch'), 'x')
    p.mb.cyl((0, 8.0, 2.5), (0, 8.0, 7.5), 0.22, 0.18, p.m('BoardRed'), 8)                   # a carved post (ti'i) on the top step
    return p.build(name)

# ======================================================================= the Americas' Pacific coast (Stage 1.52)
def plank_house(M, name='House_Plank', w=12.0, d=15.0):
    """A North-West Coast house of split cedar planks: a low gabled roof of planks on massive posts and beams, the
    gable end facing the beach painted with a crest, an oval door."""
    p = Prop(M, NAMES_N); H = 3.2
    p.mb.box((0, 0, H / 2), (w, d, H), p.m('Timber'), uv_scale=3)
    roof(p, 0, 0, H, w, d, 1.6, 0.6, p.m('Timber'), p.m('Timber'), 'y')
    for sx in (-1, 1): p.mb.cyl((sx * w * 0.32, -d / 2 - 0.7, H + 1.55), (sx * w * 0.32, d / 2 + 0.7, H + 1.55), 0.3, 0.3, p.m('Timber'), 8)
    p.mb.box((0, -d / 2 - 0.06, 2.0), (w * 0.7, 0.1, 2.0), p.m('BoardRed'))                      # the painted crest
    p.mb.box((0, -d / 2 - 0.1, 1.9), (2.2, 0.12, 1.2), p.m('Dark'))
    p.mb.box((0, -d / 2 - 0.12, 0.7), (0.9, 0.14, 1.4), p.m('Dark'))                             # the door
    return p.build(name)

def totem_pole(M, name='Totem_Pole'):
    """Two carved cedar poles before a chief's house, stacked figures painted red and black."""
    p = Prop(M, NAMES_N)
    for x in (-2.0, 2.0):
        p.mb.cyl((x, 0, 0), (x, 0, 11.0), 0.55, 0.42, p.m('Timber'), 12)
        for k in range(5):
            z = 1.2 + k * 2.0
            p.mb.box((x, -0.42, z), (0.9, 0.3, 0.7), p.m('BoardRed' if k % 2 else 'Dark'))
            p.mb.box((x, -0.5, z + 0.6), (1.3, 0.2, 0.2), p.m('Dark'))
        p.mb.box((x, 0, 9.0), (3.0, 0.3, 0.5), p.m('Timber'))                                    # spread wings
    return p.build(name)

def dome_house(M, name='House_Dome', r=3.4):
    """A round house domed with tule reeds or thatch, the Chumash ap and the Isthmus' bohio."""
    p = Prop(M, NAMES_N)
    p.mb.lathe((0, 0, -0.2), [(r, 0), (r * 0.98, 1.0), (r * 0.82, 2.4), (r * 0.5, 3.6), (0.01, 4.2)], p.m('Thatch'), 20)
    p.mb.box((0, -r + 0.1, 0.7), (0.9, 0.5, 1.4), p.m('Dark'))
    p.mb.cyl((0, 0, 3.9), (0, 0, 4.7), 0.08, 0.06, p.m('Timber'), 6)
    return p.build(name)

def step_pyramid(M, name='Pyramid_Step'):
    """A stepped platform of adobe with a stair and a shrine on top: the huacas of the Peruvian coast (Pachacamac,
    the temples of Chan Chan) and the temple platforms of Mesoamerica."""
    p = Prop(M, NAMES_N)
    for k, s in enumerate((22.0, 17.0, 12.0)):
        p.mb.box((0, 2.0, 1.4 + k * 2.8), (s, s, 2.8), p.m('Plaster'), uv_scale=3)
    p.mb.box((0, -8.5, 3.2), (4.0, 7.0, 0.4), p.m('Stone'), rot=(0.62, 0, 0), uv_scale=2)          # the stair
    p.mb.box((0, 2.0, 9.6), (6.0, 5.0, 2.8), p.m('Plaster'), uv_scale=2)                             # the shrine
    roof(p, 0, 2.0, 11.0, 6.0, 5.0, 2.4, 0.4, p.m('Thatch'), p.m('Thatch'), 'x')
    p.mb.box((0, -0.55, 9.3), (1.2, 0.2, 2.0), p.m('Dark'))
    return p.build(name)

def batey(M, name='Batey'):
    """The Taino batey: a cleared ball court and dance ground ringed by upright stone slabs, some carved, with the
    cacique's thatched caney at one end."""
    p = Prop(M, NAMES_N)
    p.mb.box((0, 0, -0.9), (26.0, 16.0, 2.0), p.m('Paving'), uv_scale=4)
    for k in range(22):
        t = k / 22.0
        x = -12.0 + 24.0 * t
        for y in (-7.6, 7.6):
            h = 1.1 if k % 3 else 1.6
            p.mb.box((x, y, h / 2), (0.7, 0.3, h), p.m('Stone'))
    hale_like = (0, 11.5)
    p.mb.box((0, 11.5, 1.2), (9.0, 5.0, 2.2), p.m('Thatch'), uv_scale=3)
    roof(p, 0, 11.5, 2.3, 9.0, 5.0, 3.6, 0.5, p.m('Thatch'), p.m('Thatch'), 'x')
    return p.build(name)

def longhouse(M, name='Longhouse', L=26.0, r=5.0, mat='Thatch'):
    """(Stage 1.57) The Tupi oca: a great longhouse of palm thatch over arched poles, the thatch running down nearly to
    the ground in a long barrel vault, a low door at each end and one or two along the sides; a village was four to
    eight of them round a plaza. (The Iroquoian longhouse of the north is of the same shape, in bark.)"""
    p = Prop(M, NAMES_N + ['Bark']); zc = -0.25 * r
    p.mb.cyl((-L / 2, 0, zc), (L / 2, 0, zc), r, r, p.m(mat), 18)
    for sx in (-1, 1):                                                         # the doors, low in the ends
        p.mb.box((sx * (L / 2 + 0.02), 0, 0.85), (0.12, 1.0, 1.7), p.m('Dark'))
    for x in (-L * 0.22, L * 0.22):                                            # and along the sides
        p.mb.box((x, -(r * 0.97) + 0.1, 0.75), (1.0, 0.12, 1.5), p.m('Dark'))
    p.mb.cyl((-L / 2 - 0.4, 0, zc + r + 0.05), (L / 2 + 0.4, 0, zc + r + 0.05), 0.12, 0.12, p.m('Timber'), 6)   # the ridge
    return p.build(name)

def cone_house(M, name='House_Cone', r=2.6, h=4.6):
    """(Stage 1.58) The conical lodge of the north-east: the Mi'kmaq's and Innu's wigwam and the Beothuk's mamateek,
    sheets of birch bark over a cone of poles, the poles' tops standing out at the smoke hole."""
    p = Prop(M, NAMES_N + ['Bark'])
    p.mb.lathe((0, 0, -0.1), [(r, 0), (r * 0.75, h * 0.3), (r * 0.42, h * 0.62), (0.18, h * 0.95), (0.01, h)], p.m('Bark'), 14)
    for k in range(6):
        a = k * math.pi / 3
        p.mb.cyl((math.cos(a) * 0.15, math.sin(a) * 0.15, h * 0.9), (math.cos(a) * 0.45, math.sin(a) * 0.45, h + 0.7), 0.05, 0.04, p.m('Timber'), 5)
    p.mb.box((0, -r * 0.88, 0.6), (0.8, 0.4, 1.2), p.m('Dark'))
    return p.build(name)

def americas_buildings(M):
    longhouse(M)
    longhouse(M, 'Longhouse_Bark', 24.0, 4.2, 'Bark')
    cone_house(M, 'House_Cone_A', 2.6, 4.6)
    cone_house(M, 'House_Cone_B', 2.0, 3.8)
    batey(M)
    plank_house(M, 'House_Plank_A', 12.0, 15.0)
    plank_house(M, 'House_Plank_B', 9.0, 11.0)
    totem_pole(M)
    dome_house(M, 'House_Dome_A', 3.4)
    dome_house(M, 'House_Dome_B', 2.6)
    step_pyramid(M)


def pacific_buildings(M):
    fale(M, 'House_Fale_A', 4.6, 3.4)
    fale(M, 'House_Fale_B', 3.6, 3.0)
    hale(M, 'House_Hale_A', 6.5, 4.4)
    hale(M, 'House_Hale_B', 8.0, 5.0)
    marae(M)


def russia_buildings(M):
    izba(M, 'House_Russia_A', 7, 8, 1, high=True)
    izba(M, 'House_Russia_B', 8, 9, 2, high=True)
    church_wooden(M)


# ======================================================================= East Asia (Stage 1.46)
NAMES_ASIA = NAMES_N + ['RoofGrey', 'Lacquer']

def asia_roof(p, cx, cy, z0, w, d, h, over, curl, mat, hip=True):
    """A hipped roof on the Chinese / Korean / Japanese pattern: the slopes concave (steep under the ridge, easing toward
    the eaves), the corners of the eaves swept up by `curl` metres, a raised ridge with upturned ends. Ridge along X."""
    mb = p.mb
    a, b = w / 2 + over, d / 2 + over
    ins = min(b, a * 0.9) if hip else 0.0
    E = [Vector((-a, -b)), Vector((a, -b)), Vector((a, b)), Vector((-a, b))]
    R = [Vector((-a + ins, 0)), Vector((a - ins, 0))]
    sides = [(E[0], E[1], R[0], R[1]), (E[2], E[3], R[1], R[0])]
    if hip:
        sides += [(E[1], E[2], R[1], R[1]), (E[3], E[0], R[0], R[0])]
    NU, NS = 10, 6
    for (Ea, Eb, Ra, Rb) in sides:
        ids = {}
        for i in range(NU + 1):
            u = i / NU; e = Ea + (Eb - Ea) * u; r = Ra + (Rb - Ra) * u
            corner = abs(2 * u - 1) ** 4
            for j in range(NS + 1):
                s_ = j / NS; q = e + (r - e) * s_
                z = z0 + h * (0.3 * s_ + 0.7 * s_ * s_) + curl * corner * (1 - s_) ** 2
                ids[(i, j)] = mb.add_v(Vector((cx + q.x, cy + q.y, z)))
        span = (Eb - Ea).length
        for i in range(NU):
            for j in range(NS):
                mb.face([ids[(i, j)], ids[(i + 1, j)], ids[(i + 1, j + 1)], ids[(i, j + 1)]],
                        [(i / NU * span / 2, j / NS * 1.5), ((i + 1) / NU * span / 2, j / NS * 1.5), ((i + 1) / NU * span / 2, (j + 1) / NS * 1.5), (i / NU * span / 2, (j + 1) / NS * 1.5)], mat, False)
    if not hip:                                   # gable ends: plastered triangles
        for sx in (-1, 1):
            ids = [mb.add_v(Vector((cx + sx * (a - over), cy + yy, z0 + zz))) for (yy, zz) in ((-b + over, 0), (b - over, 0), (0, h * 0.92))]
            mb.face(ids if sx > 0 else list(reversed(ids)), [(0, 0), (1, 0), (0.5, 1)], p.m('Plaster'), False)
    # soffit
    ids = [mb.add_v(Vector((cx + v.x, cy + v.y, z0 + 0.02))) for v in (E[0], E[3], E[2], E[1])]
    mb.face(ids, [(0, 0), (0, 1), (1, 1), (1, 0)], p.m('Timber'), False)
    # the ridge, its ends turned up
    rl = max(0.6, (a - ins) * 2)
    mb.box((cx, cy, z0 + h + 0.12), (rl, 0.38, 0.32), mat, uv_scale=2)
    for sx in (-1, 1):
        mb.box((cx + sx * rl / 2, cy, z0 + h + 0.38), (0.32, 0.34, 0.6), mat, rot=(0, sx * 0.5, 0))

def asia_frame(p, w, d, H, posts='Timber', wall='Plaster', plinth='GreyStone'):
    """Plastered (or boarded) walls between exposed posts and a rail, on a stone platform."""
    p.mb.box((0, 0, H / 2), (w, d, H), p.m(wall), uv_scale=4.0)
    p.mb.box((0, 0, -1.1), (w + 0.9, d + 0.9, 2.8), p.m(plinth), uv_scale=3.0)
    for k in range(int(w / 2.2) + 1):
        x = -w / 2 + k * w / int(w / 2.2)
        for sy in (-1, 1): p.mb.box((x, sy * (d / 2 + 0.06), H / 2), (0.24, 0.14, H), p.m(posts))
    for k in range(int(d / 2.2) + 1):
        y = -d / 2 + k * d / int(d / 2.2)
        for sx in (-1, 1): p.mb.box((sx * (w / 2 + 0.06), y, H / 2), (0.14, 0.24, H), p.m(posts))
    for sy in (-1, 1): p.mb.box((0, sy * (d / 2 + 0.07), H - 0.25), (w, 0.12, 0.22), p.m(posts))
    for sx in (-1, 1): p.mb.box((sx * (w / 2 + 0.07), 0, H - 0.25), (0.12, d, 0.22), p.m(posts))

def lattice_window(p, x, y, z, w=1.2, h=1.0, mat='Timber'):
    p.mb.box((x, y - 0.06, z), (w, 0.08, h), p.m('Dark'))
    for k in range(4): p.mb.box((x - w / 2 + w * (k + 0.5) / 4, y - 0.11, z), (0.05, 0.04, h), p.m(mat))
    for k in range(3): p.mb.box((x, y - 0.11, z - h / 2 + h * (k + 0.5) / 3), (w, 0.04, 0.05), p.m(mat))

def house_china(M, name, w, d, floors):
    """South Chinese town house: whitewashed walls on a stone base, red-lacquered door posts, a grey tiled roof with
    its eaves swept up at the corners (two-storey shop-houses with a skirt roof between the floors)."""
    p = Prop(M, NAMES_ASIA); fh = 3.0; H = floors * fh
    asia_frame(p, w, d, H, 'Lacquer' if floors == 1 else 'Timber')
    p.mb.box((0, -d / 2 - 0.1, 1.2), (1.6, 0.12, 2.4), p.m('Door'))
    for sx in (-1, 1): p.mb.box((sx * 0.95, -d / 2 - 0.15, 1.3), (0.22, 0.22, 2.6), p.m('Lacquer'))
    for f in range(floors):
        for x in (-w / 3, w / 3): lattice_window(p, x, -d / 2, f * fh + 1.6)
    if floors > 1:
        asia_roof(p, 0, 0, fh + 0.1, w, d, 0.5, 0.8, 0.25, p.m('RoofGrey'))
    asia_roof(p, 0, 0, H, w, d, 0.36 * min(w, d), 1.0, 0.7, p.m('RoofGrey'))
    return p.build(name)

def house_japan(M, name, w, d, thatch):
    """Japanese house: dark timber walls and plaster panels, deep eaves; a steep thatched hip (farm and fishing
    villages) or a low tiled roof (the town house of Sakai or Hakata)."""
    p = Prop(M, NAMES_ASIA); H = 3.0
    asia_frame(p, w, d, H, 'Timber', 'Plaster', 'Stone')
    for k in range(int(w / 1.8)):
        p.mb.box((-w / 2 + (k + 0.5) * w / int(w / 1.8), -d / 2 - 0.1, 1.0), (w / int(w / 1.8) - 0.1, 0.06, 2.0), p.m('Wood'))   # sliding board doors
    lattice_window(p, 0, -d / 2, 2.35, w * 0.6, 0.6)
    if thatch:
        asia_roof(p, 0, 0, H, w, d, 0.62 * min(w, d), 0.9, 0.1, p.m('Thatch'))
    else:
        asia_roof(p, 0, 0, H, w, d, 0.3 * min(w, d), 1.0, 0.18, p.m('RoofGrey'), hip=False)
    return p.build(name)

def house_korea(M, name, w, d, tile):
    """Korean house (hanok): white walls framed in dark timber on a raised stone platform, under a strongly curved
    grey tiled roof (giwajip), or a low rounded thatch (choga) in the villages."""
    p = Prop(M, NAMES_ASIA); H = 2.8
    asia_frame(p, w, d, H, 'Timber', 'Plaster', 'GreyStone')
    p.mb.box((0, -d / 2 - 0.1, 1.1), (1.3, 0.1, 2.2), p.m('Wood'))
    for x in (-w / 3, w / 3): lattice_window(p, x, -d / 2, 1.6, 1.0, 0.9, 'Wood')
    if tile:
        asia_roof(p, 0, 0, H, w, d, 0.42 * min(w, d), 1.1, 0.9, p.m('RoofGrey'))
    else:
        asia_roof(p, 0, 0, H, w, d, 0.36 * min(w, d), 0.7, 0.0, p.m('Thatch'))
    return p.build(name)

def pagoda(M, name='Pagoda'):
    """A five-storeyed pagoda (China, Korea, Japan): square storeys stepping in, each with its own swept roof, and the
    bronze finial (sorin) with its rings."""
    p = Prop(M, NAMES_ASIA); z = 0.0; w = 7.0
    p.mb.box((0, 0, -1.0), (w + 2.4, w + 2.4, 2.6), p.m('GreyStone'), uv_scale=3)
    for k in range(5):
        hh = 3.2 if k == 0 else 2.4
        p.mb.box((0, 0, z + hh / 2), (w, w, hh), p.m('Plaster'), uv_scale=3)
        for sx in (-1, 1):
            for sy in (-1, 1): p.mb.box((sx * w / 2, sy * w / 2, z + hh / 2), (0.32, 0.32, hh), p.m('Lacquer'))
        p.mb.box((0, -w / 2 - 0.05, z + hh * 0.45), (w * 0.35, 0.1, hh * 0.6), p.m('Lacquer'))
        asia_roof(p, 0, 0, z + hh, w, w, 0.9, 1.5 - k * 0.12, 0.55, p.m('RoofGrey'))
        z += hh + 0.75; w *= 0.84
    p.mb.cyl((0, 0, z - 0.4), (0, 0, z + 6.0), 0.16, 0.1, p.m('Iron'), 8)
    for k in range(9): p.mb.torus((0, 0, z + 0.6 + k * 0.45), 0.42 - k * 0.025, 0.07, p.m('Iron'), 12, 4)
    p.mb.lathe((0, 0, z + 5.0), [(0.001, 0), (0.35, 0.3), (0.001, 0.8)], p.m('Iron'), 10)
    return p.build(name)

def asia_buildings(M):
    house_china(M, 'House_China_A', 9, 6.5, 1)
    house_china(M, 'House_China_B', 7, 8, 2)
    house_japan(M, 'House_Japan_A', 9, 6.5, True)
    house_japan(M, 'House_Japan_B', 8, 6, False)
    house_korea(M, 'House_Korea_A', 10, 5.5, True)
    house_korea(M, 'House_Korea_B', 8, 5, False)
    pagoda(M)


def chapel(M):
    """Small whitewashed chapel (ermida) with a bell-gable over the door."""
    p = Prop(M, NAMES_X); w, d, H = 6, 9, 5.2
    walls(p, w, d, H)
    door(p, 0, -d / 2, (0, -1), 1.4, 2.6)
    for y in (-1.5, 1.8):
        for sx in (-1, 1): window(p, sx * w / 2, y, 3.2, (sx, 0), 0.5, 1.0, None, arched=True)
    roof(p, 0, 0, H, w, d, 2.4, 0.3, p.m('RoofTile'), p.m('Plaster'), 'y')
    # bell gable rising above the front
    p.mb.box((0, -d / 2 + 0.2, H + 2.2), (3.0, 0.6, 2.4), p.m('Plaster'), uv_scale=3)
    p.mb.box((0, -d / 2 + 0.2, H + 2.2), (1.0, 0.7, 1.2), p.m('Dark'))
    p.mb.lathe((0, -d / 2 + 0.2, H + 1.75), [(0.001, 0), (0.35, 0.05), (0.28, 0.5), (0.12, 0.7), (0.001, 0.75)], p.m('Iron'), 10)
    p.mb.box((0, -d / 2 + 0.2, H + 3.55), (0.12, 0.12, 0.7), p.m('Iron')); p.mb.box((0, -d / 2 + 0.2, H + 3.7), (0.5, 0.12, 0.12), p.m('Iron'))
    return p.build('Chapel')

def castle_keep(M):
    """Square stone keep (torre de menagem) with crenellations, arrow slits and corner turrets."""
    p = Prop(M, NAMES_X); w, H = 10, 15
    p.mb.box((0, 0, H / 2 - 1.5), (w, w, H + 3), p.m('Stone'), uv_scale=3)
    for k in range(5):
        for f in ((0, -1), (0, 1), (1, 0), (-1, 0)):
            c = (f[0] * w / 2 + f[1] * (-w / 2 + 1 + k * 2) * 0, 0, 0)
    for f in ((0, -1), (0, 1), (1, 0), (-1, 0)):
        for k in range(5):
            along = -w / 2 + 1 + k * 2
            x = f[0] * (w / 2 + 0.15) + (along if f[0] == 0 else 0); y = f[1] * (w / 2 + 0.15) + (along if f[1] == 0 else 0)
            p.mb.box((x, y, H + 0.6), (1.1 if f[0] == 0 else 0.6, 1.1 if f[1] == 0 else 0.6, 1.2), p.m('Stone'), uv_scale=2)
        for z in (5.5, 10.0): p.mb.box((f[0] * (w / 2 + 0.02), f[1] * (w / 2 + 0.02), z), (0.25 if f[0] else 0.5, 0.25 if f[1] else 0.5, 1.6), p.m('Dark'))
    p.mb.box((0, 0, H + 0.05), (w - 0.6, w - 0.6, 0.1), p.m('Paving'), uv_scale=3)
    door(p, 0, -w / 2, (0, -1), 1.6, 3.0, 'Wood')
    return p.build('Castle_Keep')

def square_tower(M):
    p = Prop(M, NAMES_X); w, H = 7, 11
    p.mb.box((0, 0, H / 2 - 1.5), (w, w, H + 3), p.m('Stone'), uv_scale=3)
    for f in ((0, -1), (0, 1), (1, 0), (-1, 0)):
        for k in range(3):
            along = -w / 2 + 1.2 + k * 2.3
            x = f[0] * (w / 2 + 0.1) + (along if f[0] == 0 else 0); y = f[1] * (w / 2 + 0.1) + (along if f[1] == 0 else 0)
            p.mb.box((x, y, H + 0.55), (1.0 if f[0] == 0 else 0.5, 1.0 if f[1] == 0 else 0.5, 1.1), p.m('Stone'), uv_scale=2)
    p.mb.box((0, 0, H + 0.05), (w - 0.5, w - 0.5, 0.1), p.m('Paving'), uv_scale=3)
    return p.build('Tower_Square')

def beach_boat(M):
    """A crescent-shaped fishing boat hauled up on the sand (xávega style), painted, oars across the thwarts."""
    p = Prop(M, NAMES_X); L, B = 7.5, 1.9
    rows = []
    for i in range(17):
        t = i / 16; y = -L / 2 + t * L; hb = B / 2 * math.sin(math.pi * t) ** 0.6
        sheer = 0.9 + 1.1 * (abs(t - 0.5) * 2) ** 2.5
        rows.append([(hb * math.sin(a), y, sheer * (1 - math.cos(a)) * 0.5 + 0.25) for a in (math.pi / 2 * k / 4 for k in range(-4, 5))])
    # outside of the hull (both sides in one grid, keel along the middle)
    p.mb.grid(rows, p.m('Wood'))
    for i in range(len(p.mb.f) - (16 * 8), len(p.mb.f)): pass
    rows_in = [[(x * 0.92, y, z + 0.06) for (x, y, z) in reversed(r)] for r in rows]
    p.mb.grid(rows_in, p.m('Wood'))
    for i in range(17):
        t = i / 16; y = -L / 2 + t * L; hb = B / 2 * math.sin(math.pi * t) ** 0.6; sheer = 0.9 + 1.1 * (abs(t - 0.5) * 2) ** 2.5
        if 0 < i < 16:
            for sx in (-1, 1): p.mb.box((sx * hb * 0.98, y, sheer * 0.5 + 0.2), (0.06, L / 16 + 0.02, 0.18), p.m('ShutterBlue'))
    p.mb.box((0, 0.6, 0.85), (B * 0.85, 0.25, 0.08), p.m('Wood')); p.mb.box((0, -1.2, 0.85), (B * 0.8, 0.25, 0.08), p.m('Wood'))
    for sx in (-0.3, 0.3): p.mb.cyl((sx, -2.8, 0.95), (sx, 2.6, 0.95), 0.05, 0.04, p.m('Wood'), 6)
    p.mb.cyl((0, L / 2 - 0.1, 0.2), (0, L / 2 + 0.25, 2.3), 0.09, 0.07, p.m('PaintRed'), 6)       # tall painted stem post
    p.mb.cyl((0, -L / 2 + 0.1, 0.2), (0, -L / 2 - 0.25, 2.3), 0.09, 0.07, p.m('PaintRed'), 6)
    return p.build('Boat_Beach')

def salt_pans(M):
    """A block of shallow salt pans: brine-filled cells between low clay walls, white heaps on the bund."""
    p = Prop(M, NAMES_X); w, d = 16, 10
    p.mb.box((0, 0, -0.4), (w + 1, d + 1, 0.9), p.m('Paving'), uv_scale=4)
    for i in range(4):
        for j in range(2):
            cx, cy = -w / 2 + 2 + i * 4, -d / 2 + 2.6 + j * 4.8
            p.mb.box((cx, cy, 0.06), (3.6, 4.4, 0.04), p.m('Brine' if (i + j) % 3 else 'Salt'))
    for i in range(5): p.mb.box((-w / 2 + i * 4, 0, 0.15), (0.35, d, 0.3), p.m('Stone'), uv_scale=2)
    for j in range(3): p.mb.box((0, -d / 2 + j * 4.8 + 0.2, 0.15), (w, 0.35, 0.3), p.m('Stone'), uv_scale=2)
    for k, x in enumerate((-5, 0, 5)): p.mb.lathe((x, d / 2 + 1.0, 0), [(1.1, 0), (0.6, 0.7), (0.001, 1.0 + 0.2 * k)], p.m('Salt'), 12)
    return p.build('SaltPan')

def terrace(M):
    """A terraced field on a hillside (Madeira's sugar cane): stone retaining wall and a green strip."""
    p = Prop(M, NAMES_X); w, d, H = 16, 5, 1.8
    p.mb.box((0, -d / 2, (H - 5.0) / 2), (w, 0.6, H + 5.0), p.m('Stone'), uv_scale=2)          # retaining wall, deep enough for steep ground
    p.mb.box((0, 0.3, (H - 4.0) / 2), (w - 0.2, d - 0.4, H + 4.0), p.m('Field'), uv_scale=4)
    for k in range(14):
        x = -w / 2 + 0.8 + k * 1.1
        for r in range(3): p.mb.box((x, -1.2 + r * 1.2, H + 0.35), (0.25, 0.25, 0.8), p.m('Field'))
    return p.build('Terrace')


def palace_ribeira(M):
    """The Paço da Ribeira of Lisbon (Stage 1.79): see palace.py."""
    import palace
    p = Prop(M, NAMES_BLD + ['PaintRed', 'Salt', 'Gilt']); palace.outside(p, p, p, p, roof)
    return p.build('Palace')

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    terrain_textures()
    M = make_materials()
    house(M, 'House_A', 8, 7, 2, 'hip')
    house(M, 'House_B', 10, 7, 1, 'hip', 'ShutterBlue')
    house(M, 'House_C', 6, 8, 3, 'gable', 'ShutterGreen', balcony=True)
    house(M, 'House_D', 11, 8, 2, 'gable', 'ShutterBlue', balcony=True)
    house(M, 'House_Flat_A', 8, 8, 1, 'flat', None, chimney=False)
    house(M, 'House_Flat_B', 9, 7, 2, 'flat', 'ShutterBlue', chimney=False)
    house(M, 'Cottage_A', 6, 5, 1, 'hip', 'ShutterBlue')
    house(M, 'Cottage_B', 5, 6, 1, 'gable', 'ShutterGreen')
    house(M, 'House_Tall', 5, 7, 4, 'gable', 'ShutterGreen', balcony=True, chimney=False)
    chapel(M); castle_keep(M); square_tower(M); beach_boat(M); salt_pans(M); terrace(M)
    church(M); minaret(M); round_tower(M); wall_segment(M); warehouse(M); windmill(M); quay(M); pier(M); cargo(M)
    palace_ribeira(M)
    north_buildings(M)
    asia_buildings(M)
    russia_buildings(M)
    pacific_buildings(M)
    americas_buildings(M)
    stone_pine(M); cypress(M); olive(M); palm(M); oak(M); fir(M); bush(M); rock(M, 'Rock_A', 81); rock(M, 'Rock_B', 82)
    export_glb(OUT)
    if PREVIEW:
        # lay everything out in a row and render a contact sheet
        x = 0
        for ob in [o for o in bpy.data.objects if o.parent is None and o.type == 'MESH' and o.name != 'Windmill_Sails']:
            if ONLY and not any(ob.name.startswith(k) for k in ONLY):
                ob.hide_render = True
                continue
            ob.location.x = x; x += 22 if not ob.name.startswith('Church') else 34
        bpy.data.objects['Windmill_Sails'].location.x = bpy.data.objects['Windmill'].location.x
        if ONLY: bpy.data.objects['Windmill_Sails'].hide_render = True
        scn = bpy.context.scene
        cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); scn.collection.objects.link(cam); scn.camera = cam
        cam.data.type = 'ORTHO'; cam.data.ortho_scale = x * 0.55
        cam.location = (x / 2 - 11, -x * 0.6, x * 0.35); cam.rotation_euler = (math.radians(66), 0, 0)
        if ONLY:
            cam.data.ortho_scale = x * 1.02; cam.location = (x / 2 - 11, -60, 30); cam.rotation_euler = (math.radians(72), 0, math.radians(-8))
            scn.render.resolution_y = int(2400 * 0.32)
        sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3.5; sun.rotation_euler = (0.8, 0.3, -0.6); scn.collection.objects.link(sun)
        w = bpy.data.worlds.new('W'); scn.world = w; w.color = (0.6, 0.72, 0.85)
        scn.render.engine = 'CYCLES'; scn.cycles.samples = 12; scn.cycles.device = 'CPU'; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.6, 0.72, 0.85, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.8
        scn.render.resolution_x, scn.render.resolution_y = 2400, 900; scn.render.filepath = PREVIEW
        bpy.ops.render.render(write_still=True)

main()
