"""
Tidewake — the walkable harbour district of Lisbon, c. 1502 (original design, loosely inspired by the
real riverside: the royal palace and its square on the Tagus, the royal shipyard, the cathedral uphill).

    blender --background --python tools/blender/build_lisbon.py -- --out godot/assets/towns/lisbon.glb

Life scale (1 unit = 1 m). Blender axes: +X east, +Y north (inland), Z up; the river is to the south.
Street level is Z = 1.2; water level Z = 0. Godot reads these objects by name:
    <Key>_Walls / _Floor / _Interior    collide        <Key>_Roof    hidden (shadow only) while you are inside
    <Key>_Zone   empty, scale = half extents of the interior      <Key>_Sign   signboard position
    <Key>_Keeper empty, NPC position/facing    <Key>_Light*  lamp    <Key>_Patron*  seated townsfolk
    Ground, Quay, Pier, CityWall, Deco*  collide      Water, Backdrop*  visual only
    Spawn_Pier, Exit_Pier, Ship_Berth, Fill_<PropName>_*, Walk_<route>_<n>
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tw_common import *

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
OUT, PREVIEW = 'lisbon.glb', None
for i, a in enumerate(argv):
    if a == '--out': OUT = argv[i + 1]
    if a == '--preview': PREVIEW = argv[i + 1]
OUT = os.path.abspath(OUT)

Z = 1.2            # street level
T = 0.5            # wall thickness
DOOR_H = 3.2


# ============================================================================ textures & materials
def cobble_tex(name, n=512, base=(0.50, 0.47, 0.42), cells=15, seed=3):
    """Rounded cobblestones (cellular pattern) with joints, plus a normal map."""
    r = np.random.default_rng(seed)
    pts = r.random((cells * cells, 2)) * n
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    d1 = np.full((n, n), 1e9); d2 = np.full((n, n), 1e9); idx = np.zeros((n, n), int)
    for k, (px, py) in enumerate(pts):
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d = np.hypot(xx - px - ox, yy - py - oy)
                closer = d < d1
                d2 = np.where(closer, d1, np.minimum(d2, d)); idx = np.where(closer, k, idx); d1 = np.where(closer, d, d1)
    edge = np.clip((d2 - d1) / 6.0, 0, 1)
    tint = 0.85 + 0.3 * r.random(cells * cells)
    a = np.ones((n, n, 3)) * np.array(base) * tint[idx][..., None]
    a *= (0.55 + 0.45 * edge ** 0.6)[..., None]
    a *= (0.92 + 0.16 * periodic_noise(n, 12, seed + 1, 3))[..., None]
    return save_png(name, a), save_png(name + '_n', normal_from_height(edge ** 0.5, 2.5), colorspace='Non-Color')

def checker_tex(name, n=512, c1=(0.72, 0.40, 0.26), c2=(0.80, 0.52, 0.34), tiles=8, seed=5):
    yy, xx = np.mgrid[0:n, 0:n]; s = n // tiles
    chk = ((xx // s + yy // s) % 2).astype(float)[..., None]
    a = np.array(c1) * (1 - chk) + np.array(c2) * chk
    grout = (((xx % s) < 3) | ((yy % s) < 3)).astype(float)
    a *= (1 - 0.35 * grout)[..., None]
    a *= (0.92 + 0.14 * periodic_noise(n, 10, seed, 3))[..., None]
    return save_png(name, a), save_png(name + '_n', normal_from_height(1 - grout, 1.5), colorspace='Non-Color')

def azulejo_tex(name, n=512, seed=9):
    """Blue-and-white tin-glazed wall tiles."""
    yy, xx = (np.mgrid[0:n, 0:n] % (n // 4)) / (n // 4)
    a = np.ones((n, n, 3)) * np.array([0.93, 0.93, 0.90])
    cx, cy = np.abs(xx - 0.5), np.abs(yy - 0.5)
    motif = (np.abs(cx + cy - 0.32) < 0.05) | (np.hypot(cx, cy) < 0.08) | ((cx < 0.03) & (cy > 0.38)) | ((cy < 0.03) & (cx > 0.38))
    a[motif] = [0.15, 0.30, 0.65]
    a[(xx < 0.02) | (yy < 0.02)] *= 0.8
    return save_png(name, a)

def carpet_tex(name, n=256):
    yy, xx = np.mgrid[0:n, 0:n] / n
    a = np.ones((n, n, 3)) * np.array([0.55, 0.08, 0.10])
    border = (xx < 0.08) | (xx > 0.92)
    a[border] = [0.80, 0.62, 0.22]
    a[(np.abs(xx - 0.5) < 0.2) & ((yy * 6) % 1 < 0.1)] = [0.80, 0.62, 0.22]
    return save_png(name, a)

def make_materials():
    pl, pln = plaster_tex('town_plaster', base=(0.92, 0.90, 0.85))
    ok, okn = plaster_tex('town_ochre', base=(0.93, 0.80, 0.55), seed=7)
    pk, pkn = plaster_tex('town_rose', base=(0.95, 0.82, 0.76), seed=8)
    st, stn = stone_tex('town_stone', base=(0.74, 0.69, 0.60))
    tr, trn = stone_tex('town_trim', base=(0.86, 0.82, 0.74), rows=4, seed=12, mortar=0.8)
    rf, rfn = tiles_tex('town_roof')
    cb, cbn = cobble_tex('town_cobble')
    sl, sln = stone_tex('town_slab', base=(0.64, 0.60, 0.53), rows=6, seed=15, mortar=0.75)
    wd, wdn = planks_tex('town_floor', 512, 8, [0.60, 0.44, 0.28], seed=22)
    dk, dkn = planks_tex('town_dark', 512, 6, [0.38, 0.26, 0.16], seed=23)
    ct, ctn = checker_tex('town_tilefloor')
    gr = flat_noise_tex('town_grass', 256, (0.33, 0.48, 0.22), 0.35, 14, 31)
    def c(name, col, **kw): return material(name, tuple(x ** 2.2 for x in col), **kw)
    M = {
        'Plaster': material('Plaster', img=pl, normal=pln, normal_strength=0.4),
        'PlasterOchre': material('PlasterOchre', img=ok, normal=okn, normal_strength=0.4),
        'PlasterRose': material('PlasterRose', img=pk, normal=pkn, normal_strength=0.4),
        'Stone': material('Stone', img=st, normal=stn, normal_strength=0.8),
        'Trim': material('Trim', img=tr, normal=trn, normal_strength=0.5),
        'RoofTile': material('RoofTile', img=rf, normal=rfn, normal_strength=0.9),
        'Cobble': material('Cobble', img=cb, normal=cbn, normal_strength=1.0),
        'Slab': material('Slab', img=sl, normal=sln, normal_strength=0.6),
        'Floorboards': material('Floorboards', img=wd, normal=wdn, normal_strength=0.6),
        'Wood': material('Wood', img=dk, normal=dkn, normal_strength=0.6),
        'TileFloor': material('TileFloor', img=ct, normal=ctn, normal_strength=0.5),
        'Azulejo': material('Azulejo', img=azulejo_tex('town_azulejo')),
        'Carpet': material('Carpet', img=carpet_tex('town_carpet')),
        'Grass': material('Grass', img=gr),
        'Dark': c('Dark', (0.09, 0.08, 0.10)),
        'ShutterGreen': c('ShutterGreen', (0.20, 0.42, 0.30)),
        'ShutterBlue': c('ShutterBlue', (0.20, 0.36, 0.55)),
        'Door': c('Door', (0.36, 0.22, 0.13)),
        'Iron': c('Iron', (0.18, 0.18, 0.20), rough=0.5, metal=0.6),
        'Gold': c('Gold', (0.85, 0.66, 0.25), rough=0.4, metal=0.8),
        'Canvas': c('Canvas', (0.92, 0.88, 0.76), rough=1),
        'AwningRed': c('AwningRed', (0.72, 0.20, 0.16), rough=1),
        'AwningBlue': c('AwningBlue', (0.22, 0.38, 0.62), rough=1),
        'Cloth': c('Cloth', (0.55, 0.10, 0.12)),
        'Glass': material('Glass', tuple(x ** 2.2 for x in (0.75, 0.85, 1.0)), emit=(0.55, 0.65, 0.85)),
        'Fire': material('Fire', (1.0, 0.5, 0.1), emit=(1.0, 0.45, 0.1)),
        'Water': c('Water', (0.10, 0.45, 0.60)),
        'Produce1': c('Produce1', (0.85, 0.45, 0.12)), 'Produce2': c('Produce2', (0.45, 0.62, 0.20)),
        'Produce3': c('Produce3', (0.70, 0.15, 0.20)), 'Produce4': c('Produce4', (0.90, 0.80, 0.45)),
    }
    names = list(M.keys())
    return M, names


class Obj:
    """Thin wrapper: one Blender object built from an MB with the shared material list."""
    def __init__(s, M, names): s.mb = MB(); s.M = M; s.names = names; s.i = {n: k for k, n in enumerate(names)}
    def m(s, n): return s.i[n]
    def build(s, name, parent=None): return s.mb.build(name, [s.M[n] for n in s.names], parent)


# ============================================================================ building kit
def wall_run(o, p0, p1, h, mat, z0=Z, doors=(), thick=T, outward=None, windows=True, wmat='ShutterGreen', storey=3.4):
    """A straight wall from p0 to p1 (outer face on the line, thickness inward). doors: list of (offset, width)."""
    p0, p1 = Vector((*p0, 0)), Vector((*p1, 0)); L = (p1 - p0).length; t = (p1 - p0).normalized()
    n = Vector(outward) if outward else Vector((t.y, -t.x, 0))
    rot = math.atan2(t.y, t.x)
    gaps = sorted(doors)
    cuts = [0.0]
    for off, w in gaps: cuts += [off - w / 2, off + w / 2]
    cuts.append(L)
    for k in range(0, len(cuts), 2):
        a, b = cuts[k], cuts[k + 1]
        if b - a > 0.01:
            c = p0 + t * (a + b) / 2 - n * thick / 2
            o.mb.box((c.x, c.y, z0 + h / 2), (b - a, thick, h), o.m(mat), (0, 0, rot), uv_scale=3.0)
    for off, w in gaps:
        c = p0 + t * off - n * thick / 2
        o.mb.box((c.x, c.y, z0 + DOOR_H + (h - DOOR_H) / 2), (w, thick, h - DOOR_H), o.m(mat), (0, 0, rot), uv_scale=3.0)
        f = p0 + t * off + n * 0.06
        for s in (-1, 1):
            j = f + t * s * (w / 2 + 0.18)
            o.mb.box((j.x, j.y, z0 + (DOOR_H + 0.3) / 2), (0.36, 0.16, DOOR_H + 0.3), o.m('Trim'), (0, 0, rot), uv_scale=1.5)
        o.mb.box((f.x, f.y, z0 + DOOR_H + 0.3), (w + 0.72, 0.16, 0.5), o.m('Trim'), (0, 0, rot), uv_scale=1.5)
    # cornice and plinth
    for zz, hh, dd in ((z0 + h - 0.25, 0.5, 0.18), (z0 + 0.3, 0.6, 0.1)):
        segs = [(cuts[k], cuts[k + 1]) for k in range(0, len(cuts), 2)] if zz < z0 + 1 else [(0, L)]
        for a, b in segs:
            if b - a > 0.05:
                c = p0 + t * (a + b) / 2 + n * dd / 2
                o.mb.box((c.x, c.y, zz), (b - a, dd + 0.02, hh), o.m('Trim'), (0, 0, rot), uv_scale=2.0)
    # windows on both faces (outside: frame + shutters; inside: a softly lit pane)
    if windows:
        nwin = int(L // 4.2)
        for k in range(nwin):
            off = (k + 0.5) * L / nwin
            if any(abs(off - d) < w / 2 + 1.4 for d, w in gaps): continue
            for zz in np.arange(z0 + 2.2, z0 + h - 1.2, storey):
                if zz < z0 + 1.5: continue
                c = p0 + t * off
                out = c + n * 0.05
                o.mb.box((out.x, out.y, zz), (1.3, 0.08, 1.7), o.m('Trim'), (0, 0, rot))
                o.mb.box((out.x + n.x * 0.04, out.y + n.y * 0.04, zz), (1.0, 0.08, 1.4), o.m('Dark'), (0, 0, rot))
                for s in ((-1, 1) if wmat else ()):
                    sh = out + t * s * 0.82 + n * 0.05
                    o.mb.box((sh.x, sh.y, zz), (0.55, 0.06, 1.4), o.m(wmat), (0, 0, rot))
                inn = c - n * (thick + 0.03)
                o.mb.box((inn.x, inn.y, zz), (1.1, 0.06, 1.5), o.m('Glass'), (0, 0, rot))
                o.mb.box((inn.x, inn.y, zz - 0.8), (1.3, 0.25, 0.1), o.m('Trim'), (0, 0, rot))

def roof_obj(o, x0, y0, x1, y1, z0, pitch_h, over=0.6, gable=False, axis=None):
    """Hip (or gable) roof over a rectangle, built into object o."""
    w, d = x1 - x0, y1 - y0; cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    axis = axis or ('x' if w >= d else 'y')
    if axis == 'y': w, d = d, w
    a, b = w / 2 + over, d / 2 + over
    inset = 0.0 if gable else min(b, a * 0.9)
    E = [Vector((-a, -b, z0)), Vector((a, -b, z0)), Vector((a, b, z0)), Vector((-a, b, z0))]
    R = [Vector((-a + inset, 0, z0 + pitch_h)), Vector((a - inset, 0, z0 + pitch_h))]
    rot = Matrix.Rotation(math.pi / 2, 3, 'Z') if axis == 'y' else Matrix.Identity(3)
    C = Vector((cx, cy, 0)); mb = o.mb
    def quad(pts, uvs, mi):
        ids = [mb.add_v(C + rot @ p) for p in pts]; mb.face(ids, uvs, mi, False)
    sl = math.hypot(b, pitch_h); m = o.m('RoofTile')
    quad([E[0], E[1], R[1], R[0]], [(-a / 2, 0), (a / 2, 0), ((a - inset) / 2, sl / 2), ((-a + inset) / 2, sl / 2)], m)
    quad([E[2], E[3], R[0], R[1]], [(-a / 2, 0), (a / 2, 0), ((a - inset) / 2, sl / 2), ((-a + inset) / 2, sl / 2)], m)
    if not gable:
        quad([E[1], E[2], R[1]], [(-b / 2, 0), (b / 2, 0), (0, 1)], m); quad([E[3], E[0], R[0]], [(-b / 2, 0), (b / 2, 0), (0, 1)], m)
    else:
        for sx in (1, -1):
            g = [Vector((sx * (a - over), -sx * (b - over), z0)), Vector((sx * (a - over), sx * (b - over), z0)), Vector((sx * (a - over), 0, z0 + pitch_h * (b - over) / b))]
            quad(g, [(0, 0), (d / 3, 0), (d / 6, pitch_h / 3)], o.m('Plaster'))
    quad([E[0], E[3], E[2], E[1]], [(0, 0), (0, 1), (1, 1), (1, 0)], o.m('Wood'))

def building(M, names, key, x0, y0, x1, y1, h, doors, wall='Plaster', floor='Floorboards', roof_h=None, gable=False, shutters='ShutterGreen', axis=None, lights=(), label=None):
    """Enterable building. doors: list of (side 'S'|'E'|'N'|'W', offset along that side from its start, width)."""
    w = Obj(M, names)
    sides = {'S': ((x0, y0), (x1, y0), (0, -1, 0)), 'E': ((x1, y0), (x1, y1), (1, 0, 0)),
             'N': ((x1, y1), (x0, y1), (0, 1, 0)), 'W': ((x0, y1), (x0, y0), (-1, 0, 0))}
    for sname, (a, b, n) in sides.items():
        ds = [(off, wd) for (sd, off, wd) in doors if sd == sname]
        wall_run(w, a, b, h, wall, doors=ds, outward=n, wmat=shutters)
    for sx in (x0, x1):
        for sy in (y0, y1):
            w.mb.box((sx, sy, Z + h / 2), (0.7, 0.7, h), w.m('Trim'), uv_scale=2.0)
    w.build(key + '_Walls')
    f = Obj(M, names); f.mb.box(((x0 + x1) / 2, (y0 + y1) / 2, Z - 0.09), (x1 - x0 - 0.2, y1 - y0 - 0.2, 0.2), f.m(floor), uv_scale=3.0)
    f.build(key + '_Floor')
    r = Obj(M, names); roof_obj(r, x0, y0, x1, y1, Z + h, roof_h or 0.38 * min(x1 - x0, y1 - y0), gable=gable, axis=axis); r.build(key + '_Roof')
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    zone = empty(key + '_Zone', (cx, cy, Z + h / 2)); zone.scale = ((x1 - x0) / 2 - T, (y1 - y0) / 2 - T, h / 2)
    sd, off, wd = doors[0]
    a, b, n = sides[sd]; a, b, n = Vector((*a, 0)), Vector((*b, 0)), Vector(n)
    door_pt = a + (b - a).normalized() * off
    empty(key + '_Sign', tuple(door_pt + n * 1.1 + Vector((0, 0, Z + 4.4))))
    for k, (lx, ly) in enumerate(lights): empty('%s_Light_%d' % (key, k), (lx, ly, Z + h * 0.65))
    return Obj(M, names)        # caller fills furniture, then builds <key>_Interior

def keeper(key, x, y, face_deg):
    e = empty(key + '_Keeper', (x, y, Z)); e.rotation_euler = (0, 0, math.radians(face_deg))

def patron(key, k, x, y, face_deg, pose='sit'):
    e = empty('%s_Patron_%d_%s' % (key, k, pose), (x, y, Z)); e.rotation_euler = (0, 0, math.radians(face_deg))

# furniture helpers (all into an Obj)
def table(o, x, y, w=1.6, d=0.9, h=0.78, rot=0.0):
    o.mb.box((x, y, Z + h), (w, d, 0.08), o.m('Wood'), (0, 0, rot), uv_scale=1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            c = Matrix.Rotation(rot, 3, 'Z') @ Vector((sx * (w / 2 - 0.1), sy * (d / 2 - 0.1), 0))
            o.mb.box((x + c.x, y + c.y, Z + h / 2), (0.08, 0.08, h), o.m('Wood'))

def bench(o, x, y, l=1.6, rot=0.0):
    o.mb.box((x, y, Z + 0.45), (l, 0.35, 0.07), o.m('Wood'), (0, 0, rot), uv_scale=1)
    for s in (-1, 1):
        c = Matrix.Rotation(rot, 3, 'Z') @ Vector((s * (l / 2 - 0.15), 0, 0))
        o.mb.box((x + c.x, y + c.y, Z + 0.22), (0.07, 0.3, 0.44), o.m('Wood'), (0, 0, rot))

def barrel(o, x, y, zb=0.0, s=1.0):
    prof = [(0.001, 0)] + [((0.3 + 0.06 * math.sin(i / 8 * math.pi)) * s, i / 8 * 0.85 * s) for i in range(9)] + [(0.001, 0.85 * s)]
    o.mb.lathe((x, y, Z + zb), prof, o.m('Wood'), 12)
    for hz in (0.15, 0.7): o.mb.torus((x, y, Z + zb + hz * s), 0.335 * s, 0.02, o.m('Iron'), 14, 4)

def crate(o, x, y, z=0.0, s=0.7, rot=0.0): o.mb.box((x, y, Z + z + s / 2), (s, s, s), o.m('Wood'), (0, 0, rot), uv_scale=s)

def counter(o, x0, y0, x1, y1, h=1.05):
    o.mb.box(((x0 + x1) / 2, (y0 + y1) / 2, Z + h / 2), (abs(x1 - x0), abs(y1 - y0), h), o.m('Wood'), uv_scale=1.2)
    o.mb.box(((x0 + x1) / 2, (y0 + y1) / 2, Z + h + 0.04), (abs(x1 - x0) + 0.1, abs(y1 - y0) + 0.1, 0.08), o.m('Wood'), uv_scale=1.2)

def shelf(o, x, y, w, rot=0.0, goods=True):
    R = Matrix.Rotation(rot, 3, 'Z')
    for zz in (0.5, 1.2, 1.9):
        o.mb.box((x, y, Z + zz), (w, 0.4, 0.05), o.m('Wood'), (0, 0, rot))
        if goods:
            for k in range(int(w / 0.3)):
                c = R @ Vector((-w / 2 + 0.2 + k * 0.3, 0, 0))
                mat = ['Produce1', 'Produce2', 'Produce3', 'Produce4', 'Glass'][(k + int(zz * 3)) % 5]
                o.mb.cyl((x + c.x, y + c.y, Z + zz + 0.03), (x + c.x, y + c.y, Z + zz + 0.28), 0.07, 0.05, o.m(mat), 6)
    for s in (-1, 1):
        c = R @ Vector((s * w / 2, 0, 0)); o.mb.box((x + c.x, y + c.y, Z + 1.1), (0.06, 0.4, 2.2), o.m('Wood'), (0, 0, rot))

def column(o, x, y, h, r=0.4, mat='Trim'):
    o.mb.cyl((x, y, Z), (x, y, Z + h), r, r * 0.9, o.m(mat), 12)
    o.mb.box((x, y, Z + 0.15), (r * 2.6, r * 2.6, 0.3), o.m(mat)); o.mb.box((x, y, Z + h - 0.15), (r * 2.6, r * 2.6, 0.3), o.m(mat))

def stall(o, x, y, rot, awning):
    R = Matrix.Rotation(rot, 3, 'Z'); P = lambda dx, dy: (x + (R @ Vector((dx, dy, 0))).x, y + (R @ Vector((dx, dy, 0))).y)
    for dx in (-1.4, 1.4):
        for dy in (-0.8, 0.8):
            px, py = P(dx, dy); o.mb.cyl((px, py, Z), (px, py, Z + 2.4), 0.06, 0.06, o.m('Wood'), 6)
    px, py = P(0, -0.2); o.mb.box((px, py, Z + 0.85), (2.8, 1.0, 0.1), o.m('Wood'), (0, 0, rot))
    for k in range(4):
        px, py = P(-1.0 + k * 0.66, -0.2)
        o.mb.blob((px, py, Z + 1.0), (0.28, 0.3, 0.14), o.m(['Produce1', 'Produce2', 'Produce3', 'Produce4'][k]), 1, k, 0.3)
    a1, a2 = P(0, -1.2), P(0, 1.0)
    ids = [o.mb.add_v(Vector((*P(sx, sy), Z + zz))) for (sx, sy, zz) in ((-1.6, -1.2, 2.2), (1.6, -1.2, 2.2), (1.6, 1.0, 2.6), (-1.6, 1.0, 2.6))]
    o.mb.face(ids, [(0, 0), (1, 0), (1, 1), (0, 1)], o.m(awning), False); o.mb.face(list(reversed(ids)), [(0, 1), (1, 1), (1, 0), (0, 0)], o.m(awning), False)


# ============================================================================ the district
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    M, N = make_materials()

    # ---- ground, plaza, quay, pier, water
    g = Obj(M, N)
    g.mb.box((0, 10, Z - 0.5), (240, 150, 1.0), g.m('Cobble'), uv_scale=4.0)                        # town paving (y -65..85)
    g.mb.box((-5, -32, Z + 0.005), (88, 48, 0.02), g.m('Slab'), uv_scale=5.0)                       # Palace Square
    g.mb.box((0, 169, Z - 0.6), (1000, 462, 1.0), g.m('Grass'), uv_scale=12.0)                       # outside the walls
    g.build('Ground')
    q = Obj(M, N)
    q.mb.box((0, -63, Z - 2.21), (240, 4, 4.4), q.m('Stone'), uv_scale=3.0)                          # quay wall
    for k in range(-11, 12):
        q.mb.cyl((k * 10 + 5, -64.3, Z), (k * 10 + 5, -64.3, Z + 0.7), 0.25, 0.2, q.m('Iron'), 8)   # bollards
    q.build('Quay')
    p = Obj(M, N)                                                                                    # wooden pier into the Tagus
    for k in range(9):
        y = -65 - k * 5 - 2.5
        for j in range(10): p.mb.box((10 - 2.7 + j * 0.6, y, Z - 0.05), (0.56, 5.0, 0.18), p.m('Floorboards'), uv_scale=2.0)
        for sx in (7.0, 13.0): p.mb.cyl((sx, y + 2.4, -4.0), (sx, y + 2.4, Z + 0.4), 0.2, 0.18, p.m('Wood'), 8)
    p.build('Pier')
    wt = Obj(M, N); wt.mb.box((0, -400, -0.05), (2400, 670, 0.1), wt.m('Water')); wt.build('Water')
    empty('Ship_Berth', (19.0, -92.0, 0.0)).rotation_euler = (0, 0, 0)      # ship lies alongside, bow to the river
    e = empty('Exit_Pier', (10.0, -93.0, Z)); e.scale = (3.2, 8.0, 2.0)
    e = empty('Spawn_Pier', (10.0, -84.0, Z)); e.rotation_euler = (0, 0, 0)

    # ---- city wall with towers and gates (north, west, east)
    cw = Obj(M, N)
    def wall_seg(a, b):
        a, b = Vector((*a, 0)), Vector((*b, 0)); t = (b - a).normalized(); L = (b - a).length; c = (a + b) / 2
        rot = math.atan2(t.y, t.x)
        cw.mb.box((c.x, c.y, Z + 4.0), (L, 3.0, 9.0), cw.m('Stone'), (0, 0, rot), uv_scale=3.0)
        for k in range(int(L / 2.4)):
            m = a + t * (1.2 + k * 2.4); cw.mb.box((m.x, m.y, Z + 9.0), (1.2, 3.0, 1.2), cw.m('Stone'), (0, 0, rot), uv_scale=2.0)
    for a, b in (((-114, 86), (-8, 86)), ((8, 86), (114, 86)), ((-114, -60), (-114, 86)), ((114, -60), (114, 86))):
        wall_seg(a, b)
    for (tx, ty) in ((-114, 86), (114, 86), (-114, -60), (114, -60), (-12, 88), (12, 88), (-114, 14), (114, 14)):
        cw.mb.lathe((tx, ty, Z - 2), [(4.2, 0), (4.0, 13.5), (4.4, 13.5), (4.4, 14.6), (0.01, 14.6)], cw.m('Stone'), 16, uv_v=4)
    cw.mb.box((0, 87.5, Z + 1.7), (16, 1.0, 3.4), cw.m('Door'))     # closed north gate
    cw.build('CityWall')

    # ---- Royal Palace on the riverfront (Paço da Ribeira)
    o = building(M, N, 'Palace', -106, -58, -56, -22, 12.0, [('E', 18, 3.6), ('S', 25, 3.6)], wall='Plaster', floor='TileFloor', shutters='ShutterBlue', lights=((-90, -40), (-72, -40)))
    o.mb.box((-81, -40, Z + 0.02), (4.0, 28, 0.04), o.m('Carpet'), uv_scale=0)
    o.mb.box((-81, -27, Z + 0.25), (6, 4, 0.5), o.m('Wood'), uv_scale=1.0)                            # dais
    o.mb.box((-81, -26.5, Z + 1.2), (1.4, 1.0, 1.4), o.m('Cloth')); o.mb.box((-81, -26.0, Z + 2.2), (1.4, 0.25, 2.2), o.m('Gold'))   # throne
    for k in range(5):
        for sx in (-88, -74): column(o, sx, -52 + k * 6, 11.6, 0.45)
    for sx in (-104.8, -57.2):
        for k in range(3): o.mb.box((sx, -48 + k * 9, Z + 6.5), (0.06, 1.6, 4.0), o.m('Cloth'))           # banners
    o.mb.box((-81, -57.2, Z + 0.9), (46, 0.05, 1.8), o.m('Azulejo'))
    keeper('Palace', -81, -29.5, 180)
    for k in range(2): patron('Palace', k, -86 + k * 10, -34, 180 + (k * 2 - 1) * 20, 'stand')
    o.build('Palace_Interior')
    # palace corner tower on the river
    tw = Obj(M, N); tw.mb.box((-100, -52, Z + 16), (11, 11, 8), tw.m('Plaster'), uv_scale=4.0)       # tower rises from the roof
    roof_obj(tw, -105.5, -57.5, -94.5, -46.5, Z + 20, 6.5, 0.5); tw.build('Palace_RoofTower')

    # ---- Royal Shipyard (Ribeira das Naus): open shed with a hull on the slipway
    yp = Obj(M, N)
    for x in (62, 72, 82, 92, 102):
        for y in (-58, -42, -26):
            if x == 82 and y == -42: continue
            yp.mb.box((x, y, Z + 5), (0.7, 0.7, 10), yp.m('Wood'))
    yp.build('Shipyard_Walls')
    yd = Obj(M, N)
    roof_obj(yd, 60, -60, 104, -24, Z + 10, 6.0, 0.5, gable=False)
    yd.build('Shipyard_Roof')
    yf = Obj(M, N); yf.mb.box((82, -42, Z - 0.09), (44, 36, 0.2), yf.m('Floorboards'), uv_scale=3); yf.build('Shipyard_Floor')
    yi = Obj(M, N)
    yi.mb.box((82, -44, Z + 0.4), (1.0, 26, 0.6), yi.m('Wood'))                                         # keel on blocks
    for k in range(12):
        y = -56 + k * 2.1; hw = 3.6 * math.sin(math.pi * (k + 0.5) / 12) ** 0.6 + 0.6
        pts = [(82 + hw * math.sin(a) * (1 if a > 0 else 1), y, Z + 0.7 + 4.2 * (1 - math.cos(a))) for a in np.linspace(-1.35, 1.35, 9)]
        yi.mb.tube(pts, 0.14, yi.m('Wood'), 5)                                                         # ribs
    yi.mb.cyl((82, -58, Z + 0.8), (82, -59.5, Z + 4.5), 0.16, 0.16, yi.m('Wood'))                       # sternpost
    yi.mb.tube([(82, -30.5, Z + 0.8), (82, -29.3, Z + 2.5), (82, -28.8, Z + 4.8)], 0.16, yi.m('Wood'))   # stem
    for k in range(5): yi.mb.box((96, -54 + k * 0.5, Z + 0.25 + k * 0.45), (6, 0.45, 0.45), yi.m('Wood'))  # timber pile
    for k in range(4): yi.mb.box((66 + k * 0.5, -30, Z + 0.25 + k * 0.45), (0.45, 7, 0.45), yi.m('Wood'))
    table(yi, 97, -32, 3.0, 1.2, 0.9); crate(yi, 99, -28); barrel(yi, 67, -54); barrel(yi, 67.7, -55)
    yi.build('Shipyard_Interior')
    z_ = empty('Shipyard_Zone', (82, -42, Z + 4)); z_.scale = (21, 17, 4)
    empty('Shipyard_Sign', (82, -23, Z + 4.4)); empty('Shipyard_Light_0', (82, -42, Z + 7))
    keeper('Shipyard', 95, -34, 200)
    for k in range(2): patron('Shipyard', k, 78 + k * 7, -47 + k * 9, 90 + k * 180, 'work')

    # ---- Trade house (Casa da Índia — the crown's trading office)
    o = building(M, N, 'Guild', 18, 2, 46, 30, 10.0, [('S', 10, 3.2), ('W', 14, 2.8)], wall='PlasterOchre', floor='TileFloor', lights=((32, 16),))
    table(o, 32, 18, 7.0, 2.2, 0.8)
    for k in range(4): bench(o, 29.5 + k * 1.7, 16.3, 1.4); bench(o, 29.5 + k * 1.7, 19.7, 1.4)
    o.mb.box((32, 29.4, Z + 3.5), (6, 0.08, 3.4), o.m('Canvas'))                                       # great sea chart on the wall
    for (cx, cy) in ((43, 5), (43, 7), (21, 27)): crate(o, cx, cy)
    counter(o, 40, 22, 44, 23.2); keeper('Guild', 42, 24.4, 180)
    patron('Guild', 0, 29.5, 15.6, 0, 'sit'); patron('Guild', 1, 34.6, 20.4, 180, 'sit')
    o.build('Guild_Interior')

    # ---- Market hall (open arcade) with stalls in front
    mh = Obj(M, N)
    for x in range(-30, 11, 5):
        for y in (6, 27): column(mh, x, y, 7.0, 0.42)
    for y in (11, 16, 22): column(mh, -30, y, 7.0, 0.42); column(mh, 10, y, 7.0, 0.42)
    mh.mb.box((-10, 6, Z + 7.4), (41.5, 1.0, 0.8), mh.m('Trim'), uv_scale=2); mh.mb.box((-10, 27, Z + 7.4), (41.5, 1.0, 0.8), mh.m('Trim'), uv_scale=2)
    mh.mb.box((-30, 16.5, Z + 7.4), (1.0, 22, 0.8), mh.m('Trim'), uv_scale=2); mh.mb.box((10, 16.5, Z + 7.4), (1.0, 22, 0.8), mh.m('Trim'), uv_scale=2)
    mh.build('Market_Walls')
    mf = Obj(M, N); mf.mb.box((-10, 16.5, Z - 0.09), (40, 21, 0.2), mf.m('Slab'), uv_scale=3); mf.build('Market_Floor')
    mr = Obj(M, N); roof_obj(mr, -30.5, 5.5, 10.5, 27.5, Z + 7.8, 6.5, 0.8); mr.build('Market_Roof')
    mi = Obj(M, N)
    for k, x in enumerate((-24, -16, -8, 0, 6)):
        stall(mi, x, 12, 0.0, 'AwningRed' if k % 2 else 'AwningBlue'); stall(mi, x, 21.5, math.pi, 'AwningBlue' if k % 2 else 'AwningRed')
    for k in range(6): crate(mi, -28 + k * 0.8, 25.5, 0, 0.7, 0.2 * k); barrel(mi, 8.5, 8 + k * 0.8, 0, 0.9)
    mi.build('Market_Interior')
    z_ = empty('Market_Zone', (-10, 16.5, Z + 3.5)); z_.scale = (19.5, 10.5, 3.5)
    empty('Market_Sign', (-10, 4.5, Z + 8.8)); empty('Market_Light_0', (-10, 16.5, Z + 5.5))
    keeper('Market', -16, 13.6, 180)
    for k in range(3): patron('Market', k, -24 + k * 12, 10.0, 0, 'stand')
    po = Obj(M, N)                                                                                     # stalls on the square
    for k, (x, y, r) in enumerate(((-38, -14, 0.3), (-30, -12, 0.0), (22, -14, -0.2), (30, -12, 0.0))):
        stall(po, x, y, r, 'AwningRed' if k % 2 else 'AwningBlue')
    # pillory column (pelourinho) and a fountain in the square
    po.mb.lathe((-5, -32, Z), [(1.4, 0), (1.4, 0.3), (1.0, 0.3), (1.0, 0.6), (0.6, 0.6)], po.m('Trim'), 16)
    po.mb.cyl((-5, -32, Z + 0.6), (-5, -32, Z + 6.0), 0.32, 0.26, po.m('Trim'), 12)
    po.mb.lathe((-5, -32, Z + 6.0), [(0.5, 0), (0.6, 0.3), (0.001, 1.2)], po.m('Trim'), 12)
    po.mb.lathe((-5, -45, Z), [(3.2, 0), (3.2, 0.7), (2.9, 0.7), (2.9, 0.15), (0.001, 0.15)], po.m('Stone'), 24)
    po.mb.cyl((-5, -45, Z + 0.55), (-5, -45, Z + 0.56), 2.85, 2.85, po.m('Water'), 24)
    po.mb.cyl((-5, -45, Z), (-5, -45, Z + 2.2), 0.3, 0.25, po.m('Trim'), 10); po.mb.lathe((-5, -45, Z + 2.2), [(0.9, 0), (0.8, 0.25), (0.001, 0.3)], po.m('Trim'), 16)
    po.build('Deco_Square')

    # ---- Tavern
    o = building(M, N, 'Tavern', -78, -2, -54, 20, 8.0, [('E', 8, 2.6)], wall='PlasterRose', floor='Floorboards', lights=((-70, 4), (-62, 14), (-74, 15)))
    counter(o, -76, 4, -68, 5.2); o.mb.box((-72, 0.0, Z + 0.8), (8, 0.06, 1.6), o.m('Azulejo'))
    shelf(o, -72, -1.4, 6.0)
    for (bx, by) in ((-77, 9), (-77, 10), (-76.2, 9.5)): barrel(o, bx, by)
    for (tx, ty) in ((-70, 11), (-63, 11), (-63, 4), (-70, 16.5), (-62, 16.5)):
        table(o, tx, ty, 1.8, 1.0); bench(o, tx, ty - 0.9, 1.6); bench(o, tx, ty + 0.9, 1.6)
    o.mb.box((-77.5, 18, Z + 1.2), (0.6, 2.6, 2.4), o.m('Stone')); o.mb.box((-77.2, 18, Z + 0.4), (0.3, 1.6, 0.6), o.m('Fire'))   # hearth
    keeper('Tavern', -72, 2.8, 0)
    for k, (px, py, f) in enumerate(((-70, 10.1, 0), (-63, 11.9, 180), (-63, 3.1, 0), (-62, 17.4, 180))): patron('Tavern', k, px, py, f, 'sit')
    o.build('Tavern_Interior')

    # ---- Inn
    o = building(M, N, 'Inn', -78, 30, -54, 52, 9.0, [('E', 9, 2.6)], wall='Plaster', floor='Floorboards', shutters='ShutterBlue', lights=((-66, 41),))
    counter(o, -59, 34, -57.8, 38); keeper('Inn', -60.2, 36, 270)
    for k in range(4):
        bx = -75 + k * 4.5
        o.mb.box((bx, 49.6, Z + 0.35), (2.0, 3.0, 0.5), o.m('Wood')); o.mb.box((bx, 49.4, Z + 0.65), (1.8, 2.6, 0.15), o.m('Canvas'))
        o.mb.box((bx, 50.9, Z + 0.85), (1.8, 0.4, 0.25), o.m('Canvas')); crate(o, bx + 1.4, 47.6, 0, 0.6)
    table(o, -68, 38, 2.0, 1.2); bench(o, -68, 37, 1.8); bench(o, -68, 39, 1.8)
    patron('Inn', 0, -68, 37.1, 0, 'sit')
    o.build('Inn_Interior')

    # ---- Cathedral (Sé): nave with two west towers, uphill to the north
    o = building(M, N, 'Church', -22, 46, 18, 76, 14.0, [('S', 20, 4.0)], wall='Stone', floor='Slab', shutters=None, axis='y', gable=True, lights=((-2, 70), (-2, 58)))
    for k in range(6):
        for sx in (-10, 6): column(o, sx, 52 + k * 4, 13.5, 0.55, 'Stone')
    for k in range(7):
        for sx in (-6.5, 2.5): bench(o, sx, 54 + k * 2.2, 5.0)
    o.mb.box((-2, 73.5, Z + 0.4), (8, 3, 0.8), o.m('Stone')); o.mb.box((-2, 74, Z + 1.5), (3.0, 1.0, 1.4), o.m('Cloth'))   # altar
    o.mb.box((-2, 74.4, Z + 3.6), (0.25, 0.1, 2.6), o.m('Gold')); o.mb.box((-2, 74.4, Z + 4.3), (1.4, 0.1, 0.25), o.m('Gold'))
    for k in range(6): o.mb.cyl((-5 + k * 1.2, 72.6, Z + 1.2), (-5 + k * 1.2, 72.6, Z + 1.8), 0.05, 0.05, o.m('Canvas'), 6)
    o.mb.cyl((-2, 45.6, Z + 10), (-2, 45.3, Z + 10), 2.6, 2.6, o.m('Glass'), 20)                       # rose window
    keeper('Church', -2, 71.5, 180)
    for k in range(3): patron('Church', k, -6.5 + k * 3, 56 + k * 4.4, 0, 'sit')
    o.build('Church_Interior')
    tw = Obj(M, N)
    for tx in (-19, 15):
        tw.mb.box((tx, 43, Z + 12), (8, 8, 24), tw.m('Stone'), uv_scale=3)
        for k in range(8): tw.mb.box((tx - 3.5 + k, 39, Z + 24.6), (0.6, 0.6, 1.2), tw.m('Stone')); tw.mb.box((tx - 3.5 + k, 47, Z + 24.6), (0.6, 0.6, 1.2), tw.m('Stone'))
        for f in ((0, -4.05), (0, 4.05)): tw.mb.box((tx, 43 + f[1], Z + 19), (1.8, 0.1, 3.6), tw.m('Dark'))
    tw.build('Deco_ChurchTowers')

    # ---- Outfitter (item shop) and Money changer
    o = building(M, N, 'Outfitter', 24, 40, 46, 58, 8.0, [('W', 9, 2.6)], wall='PlasterOchre', floor='Floorboards', shutters='ShutterBlue', lights=((35, 49),))
    counter(o, 38, 44, 39.2, 54); shelf(o, 44.2, 49, 8.0, math.pi / 2); shelf(o, 35, 57.4, 8.0)
    for k in range(3): crate(o, 27 + k * 0.8, 56.5, 0, 0.7); barrel(o, 26, 43 + k * 0.8, 0, 0.9)
    keeper('Outfitter', 40.6, 49, 90)
    o.build('Outfitter_Interior')
    o = building(M, N, 'Bank', 56, 4, 78, 22, 8.5, [('W', 9, 2.6)], wall='Plaster', floor='TileFloor', lights=((67, 13),))
    counter(o, 68, 8, 69.2, 18)
    o.mb.box((74, 20, Z + 0.5), (2.0, 1.2, 1.0), o.m('Iron')); o.mb.box((74, 20, Z + 1.05), (2.1, 1.3, 0.1), o.m('Gold'))  # strongbox
    o.mb.cyl((68.6, 13, Z + 1.12), (68.6, 13, Z + 1.5), 0.03, 0.03, o.m('Gold'), 6); o.mb.box((68.6, 13, Z + 1.5), (0.7, 0.04, 0.04), o.m('Gold'))  # scales
    keeper('Bank', 70.4, 13, 90)
    o.build('Bank_Interior')

    # ---- filler houses (instanced in Godot from props.glb) — fronts face the streets
    fills = []      # (prop, x, y, facing°): 0 = front to the south (river), 90 = east, 180 = north, 270 = west
    for k, y in enumerate((-12, 0, 12, 24, 36, 48, 60, 72)): fills.append(('House_' + 'ACBDCABC'[k], -100, y, 90))     # west street
    for k, (x, y) in enumerate(((-71, 66), (-60, 66), (-71, 78), (-60, 78))): fills.append(('House_' + 'BCAC'[k], x, y, 0))
    for k, y in enumerate((50, 62, 74)): fills.append(('House_' + 'CAC'[k], -44, y, 90))                                  # lane by the cathedral
    for k, x in enumerate((29, 40)): fills.append(('House_' + 'AC'[k], x, 70, 0))
    for k, x in enumerate((57, 69, 81, 92)):
        fills.append(('House_' + 'ADBC'[k], x, 34, 0)); fills.append(('House_' + 'CBAD'[k], x, 46, 180)); fills.append(('House_' + 'BACA'[k], x, 66, 0))
    for k, y in enumerate((4, 16, 28, 40, 52, 64, 76)): fills.append(('House_' + 'CABCACB'[k], 104, y, 270))              # east street
    for k, (name, x, y, rot) in enumerate(fills):
        e = empty('Fill_%s_%d' % (name, k), (x, y, Z)); e.rotation_euler = (0, 0, math.radians(rot))

    # ---- walking routes for townsfolk (looped)
    routes = {
        'Q': [(-45, -58), (45, -58), (55, -45), (45, -58)],                       # along the quay
        'S': [(-40, -20), (35, -20), (35, -52), (-40, -52)],                      # around the square
        'N': [(-45, -4), (-45, 30), (-30, 36), (20, 36), (20, 33), (-45, 33)],    # up the west street to the cathedral
        'E': [(50, -15), (50, 28), (80, 28), (80, -15)],                          # east quarter
        'W': [(-50, -60), (-50, 60), (-85, 60), (-85, 24), (-50, 24)],
    }
    for rname, pts in routes.items():
        for k, (x, y) in enumerate(pts): empty('Walk_%s_%d' % (rname, k), (x, y, Z))

    # ---- backdrop: hills, the castle on its hill, more roofs beyond the walls (visual only)
    bd = Obj(M, N)
    for k, (x, y, r, h) in enumerate(((0, 240, 140, 55), (-170, 210, 120, 40), (170, 220, 130, 45), (-320, 120, 160, 50), (320, 140, 160, 45))):
        bd.mb.blob((x, y, Z - 6), (r, r * 0.7, h), bd.m('Grass'), 2, 40 + k, 0.05)
    for k in range(6):
        a = k / 6 * math.tau; bd.mb.box((40 * math.cos(a), 236 + 22 * math.sin(a), Z + 52), (18, 4, 14), bd.m('Stone'), (0, 0, a + math.pi / 2), uv_scale=4)
    for k, (x, y) in enumerate(((20, 230), (-25, 245), (55, 250))):
        bd.mb.box((x, y, Z + 60), (9, 9, 22), bd.m('Stone'), uv_scale=4)
    bd.build('Backdrop_Hills')

    export_glb(OUT)
    if PREVIEW:
        scn = bpy.context.scene
        cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); scn.collection.objects.link(cam); scn.camera = cam
        cam.location = (60, -190, 120); cam.rotation_euler = (math.radians(55), 0, math.radians(18)); cam.data.lens = 28
        sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3.5; sun.rotation_euler = (0.8, 0.2, 2.4); scn.collection.objects.link(sun)
        w = bpy.data.worlds.new('W'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.6, 0.72, 0.85, 1); scn.world = w
        scn.render.engine = 'CYCLES'; scn.cycles.samples = 12; scn.cycles.device = 'CPU'
        scn.render.resolution_x, scn.render.resolution_y = 1400, 850; scn.render.filepath = PREVIEW
        bpy.ops.render.render(write_still=True)

main()
