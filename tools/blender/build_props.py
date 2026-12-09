"""
Tidewake — town, harbour and nature props + terrain/ocean textures.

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
OUT, TEXOUT, PREVIEW = 'props.glb', 'textures', None
for i, a in enumerate(argv):
    if a == '--out': OUT = argv[i + 1]
    if a == '--textures': TEXOUT = argv[i + 1]
    if a == '--preview': PREVIEW = argv[i + 1]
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
    return {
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
        'Field': material('Field', img=flat_noise_tex('field', 256, (0.45, 0.62, 0.28), 0.3, 14, 46)),
        'Salt': material('Salt', (0.97, 0.97, 0.95), rough=0.4),
        'Brine': material('Brine', (0.62, 0.74, 0.78), rough=0.15),
        'PaintRed': material('PaintRed', (0.62, 0.14, 0.10)),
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
NAMES_NAT = ['Bark', 'FoliagePine', 'FoliageCypress', 'FoliageOlive', 'FoliagePalm', 'FoliageBush', 'Rock']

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


# ======================================================================= main
# ======================================================================= smaller Portuguese towns and villages
NAMES_X = NAMES_BLD + ['Field', 'Salt', 'Brine', 'PaintRed']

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
    stone_pine(M); cypress(M); olive(M); palm(M); bush(M); rock(M, 'Rock_A', 81); rock(M, 'Rock_B', 82)
    export_glb(OUT)
    if PREVIEW:
        # lay everything out in a row and render a contact sheet
        x = 0
        for ob in [o for o in bpy.data.objects if o.parent is None and o.type == 'MESH' and o.name != 'Windmill_Sails']:
            ob.location.x = x; x += 22
        bpy.data.objects['Windmill_Sails'].location.x = bpy.data.objects['Windmill'].location.x
        scn = bpy.context.scene
        cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); scn.collection.objects.link(cam); scn.camera = cam
        cam.data.type = 'ORTHO'; cam.data.ortho_scale = x * 0.55
        cam.location = (x / 2 - 11, -x * 0.6, x * 0.35); cam.rotation_euler = (math.radians(66), 0, 0)
        sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3.5; sun.rotation_euler = (0.8, 0.3, -0.6); scn.collection.objects.link(sun)
        w = bpy.data.worlds.new('W'); scn.world = w; w.color = (0.6, 0.72, 0.85)
        scn.render.engine = 'CYCLES'; scn.cycles.samples = 12; scn.cycles.device = 'CPU'; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.6, 0.72, 0.85, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.8
        scn.render.resolution_x, scn.render.resolution_y = 2400, 900; scn.render.filepath = PREVIEW
        bpy.ops.render.render(write_still=True)

main()
