"""
Cape & Crown — the walkable harbour district of Lisbon, c. 1502 (original design, loosely inspired by the
real riverside: the royal palace and its square on the Tagus, the royal shipyard, the cathedral uphill).

    blender --background --python tools/blender/build_lisbon.py -- --out godot/assets/towns/lisbon.glb

Life scale (1 unit = 1 m). Blender axes: +X east, +Y north (inland), Z up; the river is to the south.
Street level is Z = 1.2; water level Z = 0. Godot reads these objects by name:
    <Key>_Walls / _Floor / _Interior / _Level<n>   collide     <Key>_Roof*   hidden (shadow only) while you are inside
    <Key>_Level<n>*  an upper storey: hidden while you are on a storey below it
    <Key>_Stairs0 / _Level<n>Stairs   stair steps (visual)       <Key>_Ramp<n>   invisible walkable slope under the steps
    <Key>_Zone   empty, scale = half extents of the interior      <Key>_Sign   signboard position
    <Key>_Keeper  shopkeeper's post      <Key>_Light_<n>  indoor lamp      <Key>_Patron_<n>_<sit|stand|work>  a place to sit/stand/work
    Home<NN>_*   townhouses; Home<NN>_Bed_<n> (foot of a bed), Home<NN>_Spot_<n> (places to potter about downstairs)
    Shop_<n>, Dock_<n>, Tavern_Serve_<n>   places townsfolk visit;   Lamp_<n>  street lantern (lit at night)
    Moor_<n>_<shipType>   ships in port;   Edge_<n>_A/B   railings along quay and pier edges
    Ground, Quay, Pier, CityWall, Deco*  collide      Water, Backdrop*  visual only;   Spawn_Pier, Exit_Pier, Ship_Berth
"""
import bpy, json, math, os, sys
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
    a *= (0.72 + 0.28 * edge ** 0.5)[..., None]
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
        'Cobble': material('Cobble', img=cb, normal=cbn, normal_strength=0.45),
        'Slab': material('Slab', img=sl, normal=sln, normal_strength=0.6),
        'Floorboards': material('Floorboards', img=wd, normal=wdn, normal_strength=0.6),
        'Wood': material('Wood', img=dk, normal=dkn, normal_strength=0.6),
        'TileFloor': material('TileFloor', img=ct, normal=ctn, normal_strength=0.5),
        'Azulejo': material('Azulejo', img=azulejo_tex('town_azulejo')),
        'Carpet': material('Carpet', img=carpet_tex('town_carpet')),
        'Grass': material('Grass', img=gr),
        'Dark': c('Dark', (0.09, 0.08, 0.10)),
        'Leaves': c('Leaves', (0.30, 0.50, 0.22)),
        'ShutterGreen': c('ShutterGreen', (0.20, 0.42, 0.30)),
        'ShutterBlue': c('ShutterBlue', (0.20, 0.36, 0.55)),
        'Door': c('Door', (0.36, 0.22, 0.13)),
        'Iron': c('Iron', (0.18, 0.18, 0.20), rough=0.5, metal=0.6),
        'Gold': c('Gold', (0.85, 0.66, 0.25), rough=0.4, metal=0.8),
        'Canvas': c('Canvas', (0.92, 0.88, 0.76), rough=1),
        'AwningRed': c('AwningRed', (0.72, 0.20, 0.16), rough=1),
        'AwningBlue': c('AwningBlue', (0.22, 0.38, 0.62), rough=1),
        'Cloth': c('Cloth', (0.55, 0.10, 0.12)),
        'Window': material('Window', tuple(x ** 2.2 for x in (0.70, 0.80, 0.95)), emit=(0.50, 0.60, 0.78)),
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
SH = 3.4           # storey height (multi-storey buildings)
SINK = 0.25        # walls continue this far below the street so no face lies on the paving
LANE = 1.3         # stair flight width
RUN = 5.2          # stair flight length (rise SH over RUN ≈ 33°)
LAMPS = []         # exterior lanterns (lit at night in Godot)
SHIPS = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'data', 'ships.json')))

def V(x, y, z=0.0): return Vector((x, y, z))

def wall_run(o, p0, p1, h, mat, z0=Z, doors=(), thick=T, outward=None, windows=True, wmat='ShutterGreen', storey=SH,
             deco=0.0, lamp=False, door_h=DOOR_H, seed=0, courses=True):
    """A straight wall from p0 to p1 (outer face on the line, thickness inward). doors: list of (offset, width).
    deco 0..1 adds balconies and flower boxes to the windows; lamp hangs a lantern beside each door."""
    rng = np.random.default_rng(seed)
    p0, p1 = V(*p0[:2]), V(*p1[:2]); L = (p1 - p0).length; t = (p1 - p0).normalized()
    n = V(*outward[:2]) if outward is not None else V(t.y, -t.x)
    rot = math.atan2(t.y, t.x)
    gaps = sorted(doors)
    cuts = [0.0]
    for off, w in gaps: cuts += [off - w / 2, off + w / 2]
    cuts.append(L)
    for k in range(0, len(cuts), 2):
        a, b = cuts[k], cuts[k + 1]
        if b - a > 0.01:
            c = p0 + t * (a + b) / 2 - n * thick / 2
            o.mb.box((c.x, c.y, z0 + (h - SINK) / 2), (b - a, thick, h + SINK), o.m(mat), (0, 0, rot), uv_scale=3.0)
    for off, w in gaps:
        c = p0 + t * off - n * thick / 2
        o.mb.box((c.x, c.y, z0 + door_h + (h - door_h) / 2), (w, thick, h - door_h), o.m(mat), (0, 0, rot), uv_scale=3.0)
        f = p0 + t * off + n * 0.06
        for s in (-1, 1):
            j = f + t * s * (w / 2 + 0.18)
            o.mb.box((j.x, j.y, z0 + (door_h + 0.3 - SINK) / 2), (0.36, 0.16, door_h + 0.3 + SINK), o.m('Trim'), (0, 0, rot), uv_scale=1.5)
        o.mb.box((f.x, f.y, z0 + door_h + 0.3), (w + 0.72, 0.16, 0.5), o.m('Trim'), (0, 0, rot), uv_scale=1.5)
        # door leaves swung open against the inside of the wall
        leaves = (-1, 1) if w > 2.0 else (-1,)
        lw = w / len(leaves)
        for s in leaves:
            j = p0 + t * (off + s * (w / 2 + 0.06)) - n * (thick + lw / 2)
            o.mb.box((j.x, j.y, z0 + (door_h - 0.1) / 2 + 0.02), (0.08, lw, door_h - 0.1), o.m('Door'), (0, 0, rot))
            o.mb.box((j.x, j.y, z0 + door_h * 0.35), (0.12, lw * 0.9, 0.08), o.m('Iron'), (0, 0, rot))
            o.mb.box((j.x, j.y, z0 + door_h * 0.75), (0.12, lw * 0.9, 0.08), o.m('Iron'), (0, 0, rot))
        o.mb.box(((p0 + t * off).x - (n * thick / 2).x, (p0 + t * off).y - (n * thick / 2).y, z0 - 0.04), (w, thick + 0.1, 0.12), o.m('Trim'), (0, 0, rot))  # threshold
        if lamp:
            s = 1 if off + w / 2 + 1.2 < L else -1
            lp = p0 + t * (off + s * (w / 2 + 0.75))
            zz = z0 + min(door_h + 0.2, 2.9)
            b = lp + n * 0.2
            o.mb.box((b.x, b.y, zz + 0.32), (0.05, 0.4, 0.05), o.m('Iron'), (0, 0, rot))
            g = lp + n * 0.38
            o.mb.box((g.x, g.y, zz), (0.22, 0.22, 0.34), o.m('Glass'), (0, 0, rot))
            o.mb.box((g.x, g.y, zz + 0.2), (0.3, 0.3, 0.06), o.m('Iron'), (0, 0, rot))
            o.mb.box((g.x, g.y, zz - 0.19), (0.26, 0.26, 0.04), o.m('Iron'), (0, 0, rot))
            LAMPS.append((g.x + n.x * 0.3, g.y + n.y * 0.3, zz))
    # plinth between the doors, cornice proud of the wall top, string courses between storeys
    for k in range(0, len(cuts), 2):
        a, b = cuts[k], cuts[k + 1]
        if b - a > 0.05:
            c = p0 + t * (a + b) / 2 + n * 0.05
            o.mb.box((c.x, c.y, z0 + (0.6 - SINK) / 2), (b - a, 0.12, 0.6 + SINK), o.m('Trim'), (0, 0, rot), uv_scale=2.0)
    c = p0 + t * L / 2 + n * 0.09
    o.mb.box((c.x, c.y, z0 + h - 0.17), (L + 0.36, 0.2, 0.5), o.m('Trim'), (0, 0, rot), uv_scale=2.0)
    if courses:
        k = 1
        while z0 + k * storey < z0 + h - 0.8:
            c = p0 + t * L / 2 + n * 0.05
            o.mb.box((c.x, c.y, z0 + k * storey), (L, 0.12, 0.18), o.m('Trim'), (0, 0, rot), uv_scale=2.0)
            k += 1
    if not windows:
        return
    nwin = max(1, int(L // 4.0))
    for kx in range(nwin):
        off = (kx + 0.5) * L / nwin
        row = 0
        while True:
            zz = z0 + 1.9 + row * storey
            if zz + 0.95 > z0 + h - 0.25: break
            if row == 0 and any(abs(off - d) < w / 2 + 1.0 for d, w in gaps):
                row += 1; continue
            c = p0 + t * off
            out = c + n * 0.05
            o.mb.box((out.x, out.y, zz), (1.3, 0.08, 1.7), o.m('Trim'), (0, 0, rot))
            o.mb.box((out.x + n.x * 0.04, out.y + n.y * 0.04, zz), (1.0, 0.08, 1.4), o.m('Dark'), (0, 0, rot))
            sl = c + n * 0.11
            o.mb.box((sl.x, sl.y, zz - 0.88), (1.5, 0.22, 0.1), o.m('Trim'), (0, 0, rot))
            if wmat:
                for s in (-1, 1):
                    sh = out + t * s * 0.82 + n * 0.05
                    o.mb.box((sh.x, sh.y, zz), (0.55, 0.06, 1.4), o.m(wmat), (0, 0, rot))
            inn = c - n * (thick + 0.03)
            o.mb.box((inn.x, inn.y, zz), (1.1, 0.06, 1.5), o.m('Window'), (0, 0, rot))
            o.mb.box((inn.x - n.x * 0.1, inn.y - n.y * 0.1, zz - 0.8), (1.3, 0.25, 0.1), o.m('Trim'), (0, 0, rot))
            r = rng.random()
            if deco and row >= 1 and r < deco * 0.3:                 # wrought-iron balcony
                bc = c + n * 0.45
                o.mb.box((bc.x, bc.y, zz - 0.95), (1.9, 0.9, 0.12), o.m('Stone'), (0, 0, rot))
                rail = c + n * 0.86
                o.mb.box((rail.x, rail.y, zz - 0.02), (1.9, 0.05, 0.05), o.m('Iron'), (0, 0, rot))
                for q in range(7):
                    bp = c + n * 0.86 + t * (-0.9 + q * 0.3)
                    o.mb.box((bp.x, bp.y, zz - 0.48), (0.03, 0.03, 0.9), o.m('Iron'), (0, 0, rot))
                for s in (-1, 1):
                    sp = c + n * 0.45 + t * s * 0.93
                    o.mb.box((sp.x, sp.y, zz - 0.48), (0.03, 0.82, 0.03), o.m('Iron'), (0, 0, rot))
            elif deco and r < deco * 0.7:                              # flower box
                fb = c + n * 0.24
                o.mb.box((fb.x, fb.y, zz - 0.76), (1.1, 0.26, 0.2), o.m('Wood'), (0, 0, rot))
                o.mb.blob((fb.x, fb.y, zz - 0.62), (0.55, 0.16, 0.13), o.m('Leaves'), 1, int(rng.integers(999)), 0.35)
                for q in range(4):
                    fp = fb + t * (-0.4 + q * 0.27)
                    o.mb.blob((fp.x, fp.y, zz - 0.52), (0.07, 0.07, 0.06), o.m(['Produce3', 'Produce4', 'AwningRed', 'Produce3'][q]), 0, q, 0.2)
            row += 1


def roof_obj(o, x0, y0, x1, y1, z0, pitch_h, over=0.6, gable=False, axis=None, gable_mat='Plaster'):
    """Hip (or gable) roof over a rectangle with a ridge cap, built into object o."""
    w, d = x1 - x0, y1 - y0; cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    axis = axis or ('x' if w >= d else 'y')
    if axis == 'y': w, d = d, w
    a, b = w / 2 + over, d / 2 + over
    inset = 0.0 if gable else min(b, a * 0.9)
    E = [V(-a, -b, z0), V(a, -b, z0), V(a, b, z0), V(-a, b, z0)]
    R = [V(-a + inset, 0, z0 + pitch_h), V(a - inset, 0, z0 + pitch_h)]
    rot = Matrix.Rotation(math.pi / 2, 3, 'Z') if axis == 'y' else Matrix.Identity(3)
    C = V(cx, cy); mb = o.mb
    def quad(pts, uvs, mi):
        ids = [mb.add_v(C + rot @ p) for p in pts]; mb.face(ids, uvs, mi, False)
    sl = math.hypot(b, pitch_h); m = o.m('RoofTile')
    quad([E[0], E[1], R[1], R[0]], [(-a / 2, 0), (a / 2, 0), ((a - inset) / 2, sl / 2), ((-a + inset) / 2, sl / 2)], m)
    quad([E[2], E[3], R[0], R[1]], [(-a / 2, 0), (a / 2, 0), ((a - inset) / 2, sl / 2), ((-a + inset) / 2, sl / 2)], m)
    if not gable:
        quad([E[1], E[2], R[1]], [(-b / 2, 0), (b / 2, 0), (0, 1)], m); quad([E[3], E[0], R[0]], [(-b / 2, 0), (b / 2, 0), (0, 1)], m)
    else:
        for sx in (1, -1):
            g = [V(sx * (a - over), -sx * (b - over), z0), V(sx * (a - over), sx * (b - over), z0), V(sx * (a - over), 0, z0 + pitch_h * (b - over) / b)]
            quad(g, [(0, 0), (d / 3, 0), (d / 6, pitch_h / 3)], o.m(gable_mat))
            # bargeboards along the gable verges
    quad([E[0], E[3], E[2], E[1]], [(0, 0), (0, 1), (1, 1), (1, 0)], o.m('Wood'))
    if (R[1] - R[0]).length > 0.3:
        o.mb.cyl(C + rot @ (R[0] - V(0.15 if gable else 0, 0, 0)), C + rot @ (R[1] + V(0.15 if gable else 0, 0, 0)), 0.15, 0.15, o.m('RoofTile'), 8)

def chimney(o, x, y, zb, top):
    o.mb.box((x, y, (zb + top) / 2), (0.9, 0.9, top - zb), o.m('Plaster'), uv_scale=2)
    o.mb.box((x, y, top + 0.06), (1.1, 1.1, 0.14), o.m('Trim'))
    o.mb.box((x, y, top + 0.14), (0.6, 0.6, 0.04), o.m('Dark'))


# ---- furniture (world coordinates, zb = floor level)
def table(o, x, y, w=1.6, d=0.9, h=0.78, rot=0.0, zb=Z):
    o.mb.box((x, y, zb + h), (w, d, 0.08), o.m('Wood'), (0, 0, rot), uv_scale=1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            c = Matrix.Rotation(rot, 3, 'Z') @ V(sx * (w / 2 - 0.1), sy * (d / 2 - 0.1))
            o.mb.box((x + c.x, y + c.y, zb + h / 2), (0.08, 0.08, h), o.m('Wood'))

def bench(o, x, y, l=1.6, rot=0.0, zb=Z):
    o.mb.box((x, y, zb + 0.45), (l, 0.35, 0.07), o.m('Wood'), (0, 0, rot), uv_scale=1)
    for s in (-1, 1):
        c = Matrix.Rotation(rot, 3, 'Z') @ V(s * (l / 2 - 0.15), 0)
        o.mb.box((x + c.x, y + c.y, zb + 0.22), (0.07, 0.3, 0.44), o.m('Wood'), (0, 0, rot))

def barrel(o, x, y, zb=Z, s=1.0):
    prof = [(0.001, 0)] + [((0.3 + 0.06 * math.sin(i / 8 * math.pi)) * s, i / 8 * 0.85 * s) for i in range(9)] + [(0.001, 0.85 * s)]
    o.mb.lathe((x, y, zb), prof, o.m('Wood'), 12)
    for hz in (0.15, 0.7): o.mb.torus((x, y, zb + hz * s), 0.335 * s, 0.02, o.m('Iron'), 14, 4)

def crate(o, x, y, z=0.0, s=0.7, rot=0.0, zb=Z): o.mb.box((x, y, zb + z + s / 2), (s, s, s), o.m('Wood'), (0, 0, rot), uv_scale=s)

def sack(o, x, y, zb=Z, k=0): o.mb.blob((x, y, zb + 0.28), (0.3, 0.24, 0.3), o.m('Canvas'), 1, k, 0.15)

def counter(o, x0, y0, x1, y1, h=1.05, zb=Z):
    o.mb.box(((x0 + x1) / 2, (y0 + y1) / 2, zb + h / 2), (abs(x1 - x0), abs(y1 - y0), h), o.m('Wood'), uv_scale=1.2)
    o.mb.box(((x0 + x1) / 2, (y0 + y1) / 2, zb + h + 0.04), (abs(x1 - x0) + 0.1, abs(y1 - y0) + 0.1, 0.08), o.m('Wood'), uv_scale=1.2)

def shelf(o, x, y, w, rot=0.0, goods=True, zb=Z):
    R = Matrix.Rotation(rot, 3, 'Z')
    for zz in (0.5, 1.2, 1.9):
        o.mb.box((x, y, zb + zz), (w, 0.4, 0.05), o.m('Wood'), (0, 0, rot))
        if goods:
            for k in range(int(w / 0.3)):
                c = R @ V(-w / 2 + 0.2 + k * 0.3, 0)
                mat = ['Produce1', 'Produce2', 'Produce3', 'Produce4', 'Glass'][(k + int(zz * 3)) % 5]
                o.mb.cyl((x + c.x, y + c.y, zb + zz + 0.03), (x + c.x, y + c.y, zb + zz + 0.28), 0.07, 0.05, o.m(mat), 6)
    for s in (-1, 1):
        c = R @ V(s * w / 2, 0); o.mb.box((x + c.x, y + c.y, zb + 1.1), (0.06, 0.4, 2.2), o.m('Wood'), (0, 0, rot))

def chest(o, x, y, rot=0.0, zb=Z):
    o.mb.box((x, y, zb + 0.3), (1.0, 0.55, 0.6), o.m('Wood'), (0, 0, rot), uv_scale=1)
    o.mb.box((x, y, zb + 0.62), (1.04, 0.59, 0.06), o.m('Iron'), (0, 0, rot))

def bed(o, x, y, rot, zb=Z, blanket='AwningBlue'):
    """A bed centred at (x, y), its length along the local Y axis rotated by rot; pillow at local +Y."""
    R = Matrix.Rotation(rot, 3, 'Z')
    o.mb.box((x, y, zb + 0.22), (1.0, 2.1, 0.44), o.m('Wood'), (0, 0, rot), uv_scale=1)
    o.mb.box((x, y, zb + 0.5), (0.9, 2.0, 0.14), o.m('Canvas'), (0, 0, rot))
    p = R @ V(0, 0.75); o.mb.box((x + p.x, y + p.y, zb + 0.62), (0.7, 0.35, 0.12), o.m('Canvas'), (0, 0, rot))
    b = R @ V(0, -0.3); o.mb.box((x + b.x, y + b.y, zb + 0.6), (0.96, 1.3, 0.06), o.m(blanket), (0, 0, rot))
    hb = R @ V(0, 1.03); o.mb.box((x + hb.x, y + hb.y, zb + 0.6), (1.0, 0.08, 0.9), o.m('Wood'), (0, 0, rot))

def bed_marker(key, i, x, y, rot, zb):
    """Empty at the foot of a bed: Godot lays a sleeper here, head toward the pillow (local +Y)."""
    R = Matrix.Rotation(rot, 3, 'Z'); f = R @ V(0, -0.95)
    e = empty('%s_Bed_%d' % (key, i), (x + f.x, y + f.y, zb + 0.58)); e.rotation_euler = (0, 0, rot)

def hearth(o, x, y, rot, zb=Z, big=False):
    """Fireplace against a wall; (x, y) is the wall face, local +Y points into the room."""
    R = Matrix.Rotation(rot, 3, 'Z'); s = 1.5 if big else 1.0
    P = lambda dx, dy: (x + (R @ V(dx, dy)).x, y + (R @ V(dx, dy)).y)
    for dx in (-0.8 * s, 0.8 * s):
        px, py = P(dx, 0.3); o.mb.box((px, py, zb + 0.55), (0.3, 0.6, 1.1), o.m('Stone'), (0, 0, rot))
    px, py = P(0, 0.3); o.mb.box((px, py, zb + 1.2), (1.9 * s, 0.7, 0.25), o.m('Stone'), (0, 0, rot))
    px, py = P(0, 0.25); o.mb.box((px, py, zb + 2.0), (1.5 * s, 0.5, 1.4), o.m('Plaster'), (0, 0, rot))
    px, py = P(0, 0.15); o.mb.box((px, py, zb + 0.1), (1.4 * s, 0.4, 0.15), o.m('Dark'), (0, 0, rot))
    o.mb.blob((*P(0, 0.2), zb + 0.3), (0.35 * s, 0.15, 0.2), o.m('Fire'), 1, 3, 0.3)
    for k in range(3):
        px, py = P(-0.3 + k * 0.3, 0.25); o.mb.cyl((px - 0.2, py, zb + 0.2), (px + 0.2, py, zb + 0.24), 0.06, 0.06, o.m('Wood'), 6)

def chandelier(o, x, y, z):
    o.mb.cyl((x, y, z), (x, y, z + 1.6), 0.015, 0.015, o.m('Iron'), 4)
    o.mb.torus((x, y, z), 0.7, 0.035, o.m('Iron'), 20, 4)
    for k in range(6):
        a = k / 6 * math.tau; cx, cy = x + 0.7 * math.cos(a), y + 0.7 * math.sin(a)
        o.mb.cyl((cx, cy, z + 0.03), (cx, cy, z + 0.2), 0.03, 0.03, o.m('Canvas'), 5)
        o.mb.blob((cx, cy, z + 0.25), (0.03, 0.03, 0.05), o.m('Fire'), 0, k, 0.1)

def column(o, x, y, h, r=0.4, mat='Trim', zb=Z):
    o.mb.cyl((x, y, zb - 0.1), (x, y, zb + h), r, r * 0.9, o.m(mat), 12)
    o.mb.box((x, y, zb + 0.15), (r * 2.6, r * 2.6, 0.32), o.m(mat)); o.mb.box((x, y, zb + h - 0.15), (r * 2.6, r * 2.6, 0.3), o.m(mat))

def plant_pot(o, x, y, k=0, zb=Z):
    o.mb.lathe((x, y, zb), [(0.18, 0), (0.26, 0.45), (0.28, 0.5), (0.001, 0.5)], o.m('Produce1'), 10)
    o.mb.blob((x, y, zb + 0.8), (0.35, 0.35, 0.45), o.m('Leaves'), 1, abs(int(k)), 0.3)

def stall(o, x, y, rot, awning):
    R = Matrix.Rotation(rot, 3, 'Z'); P = lambda dx, dy: (x + (R @ V(dx, dy)).x, y + (R @ V(dx, dy)).y)
    for dx in (-1.4, 1.4):
        for dy in (-0.8, 0.8):
            px, py = P(dx, dy); o.mb.cyl((px, py, Z - 0.05), (px, py, Z + 2.4), 0.06, 0.06, o.m('Wood'), 6)
    px, py = P(0, -0.2); o.mb.box((px, py, Z + 0.85), (2.8, 1.0, 0.1), o.m('Wood'), (0, 0, rot))
    px, py = P(0, -0.2); o.mb.box((px, py, Z + 0.42), (2.6, 0.8, 0.8), o.m('Wood'), (0, 0, rot))
    for k in range(4):
        px, py = P(-1.0 + k * 0.66, -0.2)
        o.mb.blob((px, py, Z + 1.0), (0.28, 0.3, 0.14), o.m(['Produce1', 'Produce2', 'Produce3', 'Produce4'][k]), 1, k, 0.3)
    ids = [o.mb.add_v(V(*P(sx, sy), Z + zz)) for (sx, sy, zz) in ((-1.6, -1.2, 2.2), (1.6, -1.2, 2.2), (1.6, 1.0, 2.6), (-1.6, 1.0, 2.6))]
    o.mb.face(ids, [(0, 0), (1, 0), (1, 1), (0, 1)], o.m(awning), False); o.mb.face(list(reversed(ids)), [(0, 1), (1, 1), (1, 0), (0, 0)], o.m(awning), False)

def handcart(o, x, y, rot):
    R = Matrix.Rotation(rot, 3, 'Z'); P = lambda dx, dy: (x + (R @ V(dx, dy)).x, y + (R @ V(dx, dy)).y)
    o.mb.box((x, y, Z + 0.75), (1.2, 2.0, 0.1), o.m('Wood'), (0, 0, rot))
    for s in (-1, 1):
        px, py = P(s * 0.6, 0); o.mb.box((px, py, Z + 0.95), (0.06, 2.0, 0.35), o.m('Wood'), (0, 0, rot))
        px, py = P(s * 0.72, 0.2); o.mb.torus((px, py, Z + 0.5), 0.48, 0.05, o.m('Wood'), 14, 4, rot=(0, math.pi / 2, rot))
        px, py = P(s * 0.4, -1.6); o.mb.box((px, py, Z + 0.6), (0.06, 1.3, 0.06), o.m('Wood'), (0.35, 0, rot))
    crate(o, *P(0.2, 0.3), 0.8, 0.6, rot); sack(o, *P(-0.25, -0.4), Z + 0.8, 4)

def keeper(key, x, y, face_deg):
    e = empty(key + '_Keeper', (x, y, Z)); e.rotation_euler = (0, 0, math.radians(face_deg))

def patron(key, k, x, y, face_deg, pose='sit'):
    e = empty('%s_Patron_%d_%s' % (key, k, pose), (x, y, Z)); e.rotation_euler = (0, 0, math.radians(face_deg))

def spot(name, x, y, face_deg=0.0, z=Z):
    e = empty(name, (x, y, z)); e.rotation_euler = (0, 0, math.radians(face_deg))


# ---- floors above the ground: slabs with stairwells, stair flights (visual) and ramps (walkable)
def levels(M, N, key, P, th, W, D, floors, xs0):
    """For a W×D shell (local frame: x along the front, y inward from the front at -D/2) build floor slabs for
    levels 1..floors-1 with stairwell openings. Flights run along the back wall (switchback for a third floor).
    Objects: <key>_Stairs0 / <key>_Level<k>Stairs (visual, no collision), <key>_Ramp<k> (invisible, walkable),
    <key>_Level<k> (slab + rails; the caller adds furniture). Returns {k: Obj} for the level slabs."""
    ix0, ix1, iy0, iy1 = -W / 2 + T, W / 2 - T, -D / 2 + T, D / 2 - T
    lanes = [(iy1 - LANE, iy1), (iy1 - 2 * LANE, iy1 - LANE)]
    xa, xb = xs0, xs0 + RUN
    hyp = math.hypot(RUN, SH); slope = math.atan2(SH, RUN)
    out = {}
    def box(o, lx, ly, z, sx, sy, sz, mat, rx=0.0, ry=0.0):
        px, py = P(lx, ly); o.mb.box((px, py, z), (sx, sy, sz), o.m(mat), (rx, ry, th), uv_scale=1.5)
    for k in range(floors - 1):
        ly0, ly1 = lanes[k % 2]; lc = (ly0 + ly1) / 2
        going = 1 if k % 2 == 0 else -1
        st = Obj(M, N); n = 17; rise = SH / n; zb = Z + k * SH
        for i in range(n):
            xi = (xa + (i + 0.5) * RUN / n) if going > 0 else (xb - (i + 0.5) * RUN / n)
            top = zb + (i + 1) * rise
            box(st, xi, lc, top - (rise + 0.06) / 2, RUN / n + 0.01, LANE - 0.1, rise + 0.06, 'Floorboards')
        box(st, (xa + xb) / 2, ly0 + 0.05, zb + SH / 2 - 0.15, hyp, 0.08, 0.32, 'Wood', ry=-slope * going)
        st.build(key + ('_Stairs0' if k == 0 else '_Level%dStairs' % k))
        rp = Obj(M, N)
        box(rp, (xa + xb) / 2, lc, zb + SH / 2 - 0.07, hyp, LANE - 0.1, 0.12, 'Wood', ry=-slope * going)
        rp.build(key + '_Ramp%d' % k)
    for j in range(1, floors):
        o = Obj(M, N); zt = Z + j * SH
        oy0, oy1 = lanes[(j - 1) % 2]
        def slab(x0_, x1_, y0_, y1_):
            if x1_ - x0_ > 0.05 and y1_ - y0_ > 0.05:
                box(o, (x0_ + x1_) / 2, (y0_ + y1_) / 2, zt - 0.125, x1_ - x0_, y1_ - y0_, 0.25, 'Floorboards')
        slab(ix0, xa, iy0, iy1); slab(xb, ix1, iy0, iy1); slab(xa, xb, iy0, oy0); slab(xa, xb, oy1, iy1)
        def rail(x0_, y0_, x1_, y1_):
            L_ = math.hypot(x1_ - x0_, y1_ - y0_); cx_, cy_ = (x0_ + x1_) / 2, (y0_ + y1_) / 2
            along_x = abs(x1_ - x0_) > abs(y1_ - y0_)
            sx, sy = (L_, 0.06) if along_x else (0.06, L_)
            box(o, cx_, cy_, zt + 0.95, sx + (0.06 if along_x else 0), sy + (0 if along_x else 0.06), 0.07, 'Wood')
            box(o, cx_, cy_, zt + 0.12, sx, sy, 0.1, 'Wood')
            for q in range(int(L_ / 0.35) + 1):
                f = q / max(1, int(L_ / 0.35))
                box(o, x0_ + (x1_ - x0_) * f, y0_ + (y1_ - y0_) * f, zt + 0.5, 0.05, 0.05, 0.85, 'Wood')
        going = 1 if (j - 1) % 2 == 0 else -1
        rail(xa, oy0, xb, oy0)
        if oy1 < iy1 - 0.01: rail(xa, oy1, xb, oy1)
        if going > 0: rail(xa, oy0, xa, oy1)
        else: rail(xb, oy0, xb, oy1)
        out[j] = o
    return out


def building(M, names, key, x0, y0, x1, y1, h, doors, wall='Plaster', floor='Floorboards', roof_h=None, gable=False,
             shutters='ShutterGreen', axis=None, lights=(), deco=0.3, lamp=True, floors=1, door_h=DOOR_H, seed=0):
    """Enterable building. doors: list of (side 'S'|'E'|'N'|'W', offset along that side from its start, width).
    Returns (interior Obj, {level: Obj}) — the caller furnishes and builds them."""
    w = Obj(M, names)
    sides = {'S': ((x0, y0), (x1, y0), (0, -1)), 'E': ((x1, y0), (x1, y1), (1, 0)),
             'N': ((x1, y1), (x0, y1), (0, 1)), 'W': ((x0, y1), (x0, y0), (-1, 0))}
    for si, (sname, (a, b, n)) in enumerate(sides.items()):
        ds = [(off, wd) for (sd, off, wd) in doors if sd == sname]
        wall_run(w, a, b, h, wall, doors=ds, outward=n, wmat=shutters, deco=deco, lamp=lamp and bool(ds), door_h=door_h, seed=seed + si,
                 courses=floors > 1 or h < 10)
    for sx in (x0, x1):
        for sy in (y0, y1):
            w.mb.box((sx, sy, Z + (h + 0.12 - SINK) / 2), (0.7, 0.7, h + 0.12 + SINK), w.m('Trim'), uv_scale=2.0)
    w.build(key + '_Walls')
    f = Obj(M, names); f.mb.box(((x0 + x1) / 2, (y0 + y1) / 2, Z - 0.08), (x1 - x0 - 0.2, y1 - y0 - 0.2, 0.2), f.m(floor), uv_scale=3.0)
    f.build(key + '_Floor')
    r = Obj(M, names); roof_obj(r, x0, y0, x1, y1, Z + h, roof_h or 0.38 * min(x1 - x0, y1 - y0), gable=gable, axis=axis); r.build(key + '_Roof')
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    zone = empty(key + '_Zone', (cx, cy, Z + h / 2)); zone.scale = ((x1 - x0) / 2 - T, (y1 - y0) / 2 - T, h / 2)
    sd, off, wd = doors[0]
    a, b, n = sides[sd]; a, b, n = V(*a), V(*b), V(*n)
    door_pt = a + (b - a).normalized() * off
    empty(key + '_Sign', tuple(door_pt + n * 1.1 + V(0, 0, Z + min(door_h + 1.2, h - 1.0))))
    for k, (lx, ly) in enumerate(lights): empty('%s_Light_%d' % (key, k), (lx, ly, Z + min(h * 0.65, 3.0)))
    lv = {}
    if floors > 1:
        lv = levels(M, names, key, lambda lx, ly: (cx + lx, cy + ly), 0.0, x1 - x0, y1 - y0, floors, -(x1 - x0) / 2 + T + 1.3)
    return Obj(M, names), lv


# ---- townhouses: enterable, two or three storeys, a family's beds upstairs
HOMES = []

def home(M, N, idx, cx, cy, face, W, D, floors, wall, shut, seed):
    key = 'Home%02d' % idx
    rng = np.random.default_rng(seed)
    th = math.radians(face); Rm = Matrix.Rotation(th, 3, 'Z')
    def P(lx, ly): v = Rm @ V(lx, ly); return (cx + v.x, cy + v.y)
    def Dv(lx, ly): v = Rm @ V(lx, ly); return (v.x, v.y)
    h = floors * SH + 0.6
    ix0, ix1, iy0, iy1 = -W / 2 + T, W / 2 - T, -D / 2 + T, D / 2 - T
    corners = [P(-W / 2, -D / 2), P(W / 2, -D / 2), P(W / 2, D / 2), P(-W / 2, D / 2)]
    outs = [Dv(0, -1), Dv(1, 0), Dv(0, 1), Dv(-1, 0)]
    door_off = W * float(rng.uniform(0.62, 0.72))
    w = Obj(M, N)
    for si in range(4):
        ds = [(door_off, 1.6)] if si == 0 else []
        wall_run(w, corners[si], corners[(si + 1) % 4], h, wall, doors=ds, outward=outs[si], wmat=shut, deco=0.55 if si == 0 else 0.25,
                 lamp=(si == 0 and rng.random() < 0.6), door_h=2.6, seed=seed * 7 + si)
    for c in corners:
        w.mb.box((c[0], c[1], Z + (h + 0.12 - SINK) / 2), (0.62, 0.62, h + 0.12 + SINK), w.m('Trim'), (0, 0, th), uv_scale=2.0)
    # potted plants and a bench by the door
    for s in (-1, 1):
        if rng.random() < 0.6:
            px, py = P(-W / 2 + door_off + s * 1.5, -D / 2 - 0.45); plant_pot(w, px, py, seed + s)
    if rng.random() < 0.4:
        px, py = P(-W / 2 + door_off - 2.6 if door_off > 3.2 else -W / 2 + door_off + 2.8, -D / 2 - 0.4); bench(w, px, py, 1.4, th)
    w.build(key + '_Walls')
    f = Obj(M, N); px, py = P(0, 0); f.mb.box((px, py, Z - 0.08), (W - 0.2, D - 0.2, 0.2), f.m('Floorboards'), (0, 0, th), uv_scale=3.0); f.build(key + '_Floor')
    # roof (rotations are multiples of 90°, so the footprint stays axis-aligned)
    xs = [c[0] for c in corners]; ys = [c[1] for c in corners]
    r = Obj(M, N)
    axis = 'x' if face % 180 == 0 else 'y'
    pitch = 0.42 * D
    roof_obj(r, min(xs), min(ys), max(xs), max(ys), Z + h, pitch, 0.5, gable=rng.random() < 0.5, axis=axis, gable_mat=wall)
    chx, chy = P(-W / 2 + 1.3, 0.6 * D / 4)
    chimney(r, chx, chy, Z + h - 0.4, Z + h + pitch + 0.6)
    r.build(key + '_Roof')
    zone = empty(key + '_Zone', (cx, cy, Z + h / 2)); zone.rotation_euler = (0, 0, th); zone.scale = (W / 2 - T, D / 2 - T, h / 2)
    # ground floor: hearth on the left wall, table and benches, chest, shelf
    g = Obj(M, N)
    hx, hy = P(ix0, iy0 + 1.4); hearth(g, hx, hy, th - math.pi / 2)
    tx, ty = P(ix1 - 2.2, iy0 + 2.0); table(g, tx, ty, 1.6, 0.9, rot=th)
    for s in (-1, 1):
        bx, by = P(ix1 - 2.2, iy0 + 2.0 + s * 0.85); bench(g, bx, by, 1.5, th)
    cx2, cy2 = P(ix1 - 0.4, iy0 + 3.6); chest(g, cx2, cy2, th + math.pi / 2)
    sx, sy = P(ix1 - 0.22, iy0 + 1.0); shelf(g, sx, sy, 1.4, th + math.pi / 2)
    bx, by = P(ix0 + 0.45, iy0 + 3.1); barrel(g, bx, by, s=0.8)
    if rng.random() < 0.5:
        kx, ky = P(ix0 + 0.4, iy0 + 3.8); sack(g, kx, ky, k=seed)
    g.build(key + '_Interior')
    for i, (lx, ly, fd) in enumerate(((ix1 - 2.2, iy0 + 0.9, 0), (ix0 + 1.6, iy0 + 1.4, -90), (-W / 2 + door_off, iy0 + 1.2, 180))):
        sx, sy = P(lx, ly); spot('%s_Spot_%d' % (key, i), sx, sy, face + fd)
    lx, ly = P(0, iy0 + 2.0); empty(key + '_Light_0', (lx, ly, Z + 2.4))
    # upper floors: beds along the front wall, chests, a washstand; storage in the attic storey
    lv = levels(M, N, key, P, th, W, D, floors, ix0 + 1.2)
    nb = 0
    l1 = lv[1]; zb = Z + SH
    beds = 2 if (floors == 3 or rng.random() < 0.55) else 1
    for b in range(beds):
        bx, by = P(ix1 - 0.8 - b * 1.5, iy0 + 1.1)
        bed(l1, bx, by, th + math.pi, zb, ['AwningBlue', 'AwningRed', 'Cloth'][(seed + b) % 3])
        bed_marker(key, nb, bx, by, th + math.pi, zb); nb += 1
    cx3, cy3 = P(ix0 + 0.6, iy0 + 0.7); chest(l1, cx3, cy3, th, zb)
    tx, ty = P(ix0 + 0.5, iy0 + 2.2); table(l1, tx, ty, 0.6, 0.6, 0.8, th, zb)
    l1.build(key + '_Level1')
    if floors == 3:
        l2 = lv[2]; zb2 = Z + 2 * SH
        bx, by = P(ix1 - 0.8, iy0 + 1.1); bed(l2, bx, by, th + math.pi, zb2, 'Cloth')
        bed_marker(key, nb, bx, by, th + math.pi, zb2); nb += 1
        for q in range(4):
            qx, qy = P(ix0 + 0.6 + (q % 2) * 0.8, iy0 + 0.6 + (q // 2) * 0.8); crate(l2, qx, qy, 0, 0.7, th, zb2)
        sx2, sy2 = P(ix0 + 2.4, iy0 + 0.6); sack(l2, sx2, sy2, zb2, seed)
        l2.build(key + '_Level2')
    HOMES.append(key)
    return nb


# ---- ships
def moor(i, type_id, x, y, heading_deg):
    """Visual ship moored or at anchor; Godot loads the type's model (data/ships.json)."""
    e = empty('Moor_%d_%s' % (i, type_id), (x, y, 0.0)); e.rotation_euler = (0, 0, math.radians(heading_deg))

def berth_along(i, type_id, edge_x, side, start_y):
    """Lie alongside a pier: edge_x is the pier edge, side +1 east / -1 west, bow toward the river (south)."""
    s = SHIPS[type_id]; x = edge_x + side * (1.1 + s['beam'] / 2); y = start_y - s['length'] / 2
    moor(i, type_id, x, y, 180)


def hanging_sign(o, x, y, z, nx, ny, mat='Cloth'):
    """Iron bracket out from a wall (outward normal nx, ny) with a painted board hanging beneath."""
    rot = math.atan2(ny, nx)
    o.mb.box((x + nx * 0.6, y + ny * 0.6, z), (1.2, 0.05, 0.05), o.m('Iron'), (0, 0, rot))
    o.mb.box((x + nx * 0.3, y + ny * 0.3, z - 0.3), (0.6, 0.04, 0.04), o.m('Iron'), (0, math.radians(-45), rot))
    o.mb.box((x + nx * 0.8, y + ny * 0.8, z - 0.5), (0.9, 0.06, 0.7), o.m('Wood'), (0, 0, rot))
    o.mb.box((x + nx * 0.8, y + ny * 0.8, z - 0.5), (0.7, 0.08, 0.5), o.m(mat), (0, 0, rot))


# ============================================================================ the district
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    M, N = make_materials()

    # ---- ground, plaza, quay, mole, piers, water (no two surfaces share a plane)
    g = Obj(M, N)
    g.mb.box((0, 12.5, Z - 0.5), (240, 147, 1.0), g.m('Cobble'), uv_scale=4.0)                      # town paving (y -61..86)
    g.mb.box((-5, -32, Z + 0.015), (88, 48, 0.03), g.m('Slab'), uv_scale=5.0)                      # Palace Square
    g.mb.box((0, 169, Z - 0.6), (1000, 462, 1.0), g.m('Grass'), uv_scale=12.0)                      # outside the walls
    g.build('Ground')
    q = Obj(M, N)
    q.mb.box((0, -63, Z - 2.2), (240, 4, 4.4), q.m('Stone'), uv_scale=3.0)                          # stone quay (y -65..-61)
    q.mb.box((54, -103, Z - 2.2), (8, 76, 4.4), q.m('Stone'), uv_scale=3.0)                         # the mole for big ships
    for k in range(-11, 12):
        if not (-64 < k * 10 + 5 < -56 or 6 < k * 10 + 5 < 14 or 49 < k * 10 + 5 < 59):
            q.mb.cyl((k * 10 + 5, -64.3, Z - 0.05), (k * 10 + 5, -64.3, Z + 0.7), 0.25, 0.2, q.m('Iron'), 8)
    for k in range(9):
        for sx in (50.7, 57.3): q.mb.cyl((sx, -70 - k * 8.5, Z - 0.05), (sx, -70 - k * 8.5, Z + 0.7), 0.25, 0.2, q.m('Iron'), 8)
    # treadwheel crane on the mole
    q.mb.box((54, -80, Z + 0.3), (3.2, 3.2, 0.6), q.m('Stone'))
    q.mb.cyl((54, -80, Z + 0.6), (54, -80, Z + 9.0), 0.35, 0.3, q.m('Wood'), 8)
    q.mb.cyl((54, -80, Z + 8.0), (60.5, -80, Z + 10.5), 0.22, 0.18, q.m('Wood'), 8)
    q.mb.cyl((60.3, -80, Z + 10.4), (60.3, -80, Z + 4.0), 0.03, 0.03, q.m('Canvas'), 4)
    q.mb.torus((54, -78.4, Z + 2.6), 2.0, 0.12, q.m('Wood'), 24, 5, rot=(math.pi / 2, 0, 0))
    q.mb.torus((54, -81.6, Z + 2.6), 2.0, 0.12, q.m('Wood'), 24, 5, rot=(math.pi / 2, 0, 0))
    q.mb.box((54, -80, Z + 2.6), (0.4, 3.4, 0.4), q.m('Wood'))
    crate(q, 60.3, -80, 3.2, 0.9)
    q.build('Quay')
    p = Obj(M, N)
    def pier(xc, length):
        for k in range(int(length / 5)):
            y = -65 - k * 5 - 2.5
            for j in range(10): p.mb.box((xc - 2.7 + j * 0.6, y, Z - 0.05), (0.56, 5.0, 0.18), p.m('Floorboards'), uv_scale=2.0)
            for sx in (xc - 3.0, xc + 3.0): p.mb.cyl((sx, y + 2.4, -4.0), (sx, y + 2.4, Z + 0.45), 0.2, 0.18, p.m('Wood'), 8)
        for k in range(int(length / 10)):
            for sx in (xc - 2.6, xc + 2.6): p.mb.cyl((sx, -72 - k * 10, Z + 0.04), (sx, -72 - k * 10, Z + 0.6), 0.16, 0.13, p.m('Wood'), 8)
    pier(-60, 60); pier(10, 60)
    for (cx_, cy_) in ((-58.5, -72), (11.5, -76), (-61.5, -110)):
        for k in range(3): crate(p, cx_, cy_ - k * 0.8, 0, 0.7)
    barrel(p, 8.5, -80); barrel(p, 8.5, -80.8)
    p.build('Pier')
    wt = Obj(M, N); wt.mb.box((0, -400, -0.05), (2400, 670, 0.1), wt.m('Water')); wt.build('Water')
    empty('Ship_Berth', (13.0, -68.0, 0.0))                                   # player's ship: east side of the middle pier
    e = empty('Exit_Pier', (10.0, -97.0, Z)); e.scale = (3.2, 13.0, 2.0)
    spot('Spawn_Pier', 10.0, -88.0, 0)
    # other ships in port (Godot loads each type's own model)
    berth_along(0, 'caravelaRedonda', -57, 1, -68)
    berth_along(1, 'galley', -63, -1, -68)
    berth_along(2, 'fusta', 7, -1, -70)
    berth_along(3, 'nau', 50, -1, -69)
    berth_along(4, 'galleon', 58, 1, -68)
    berth_along(5, 'lightCaravel', 58, 1, -106)
    berth_along(9, 'barca', -57, 1, -92)
    berth_along(10, 'bergantim', 7, -1, -96)
    berth_along(11, 'barinel', 50, -1, -99)
    moor(6, 'galleon', -30, -190, 75); moor(7, 'nau', 115, -185, -60); moor(8, 'lightCaravel', -160, -160, 20)
    moor(12, 'barca', 70, -165, 140); moor(13, 'caravelaRedonda', -95, -150, -30)
    # invisible railings along every edge you could fall from
    edges = [((-116, -65), (-63, -65)), ((-57, -65), (7, -65)), ((13, -65), (50, -65)), ((58, -65), (116, -65)),
             ((-63, -65), (-63, -125)), ((-57, -65), (-57, -125)), ((-63, -125), (-57, -125)),
             ((7, -65), (7, -125)), ((13, -65), (13, -125)), ((7, -125), (13, -125)),
             ((50, -65), (50, -141)), ((58, -65), (58, -141)), ((50, -141), (58, -141)),
             ((-113.5, -66), (-113.5, -56)), ((113.5, -66), (113.5, -56))]
    for k, (a, b) in enumerate(edges):
        empty('Edge_%d_A' % k, (a[0], a[1], Z)); empty('Edge_%d_B' % k, (b[0], b[1], Z))

    # ---- city wall with towers and gates (north, west, east)
    cw = Obj(M, N)
    def wall_seg(a, b):
        a, b = V(*a), V(*b); t = (b - a).normalized(); L = (b - a).length; c = (a + b) / 2
        rot = math.atan2(t.y, t.x)
        cw.mb.box((c.x, c.y, Z + 3.9), (L, 3.0, 9.2), cw.m('Stone'), (0, 0, rot), uv_scale=3.0)
        for k in range(int(L / 2.4)):
            m = a + t * (1.2 + k * 2.4); cw.mb.box((m.x, m.y, Z + 9.0), (1.2, 3.0, 1.2), cw.m('Stone'), (0, 0, rot), uv_scale=2.0)
    for a, b in (((-114, 86), (-8, 86)), ((8, 86), (114, 86)), ((-114, -60), (-114, 86)), ((114, -60), (114, 86))):
        wall_seg(a, b)
    for (tx, ty) in ((-114, 86), (114, 86), (-114, -60), (114, -60), (-12, 88), (12, 88), (-114, 14), (114, 14)):
        cw.mb.lathe((tx, ty, Z - 2), [(4.2, 0), (4.0, 13.5), (4.4, 13.5), (4.4, 14.6), (0.01, 14.6)], cw.m('Stone'), 16, uv_v=4)
        cw.mb.lathe((tx, ty, Z + 12.6), [(4.6, 0), (0.01, 4.2)], cw.m('RoofTile'), 16)
    cw.mb.box((0, 87.5, Z + 1.7), (16, 1.0, 3.6), cw.m('Door'))
    for k in range(8): cw.mb.box((-7 + k * 2, 86.9, Z + 1.7), (0.12, 0.1, 3.4), cw.m('Iron'))
    cw.build('CityWall')

    # ---- Royal Palace on the riverfront (Paço da Ribeira), with a portico onto the square
    o, _ = building(M, N, 'Palace', -106, -58, -56, -22, 12.0, [('E', 18, 3.6), ('S', 25, 3.6)], wall='Plaster', floor='TileFloor',
                    shutters='ShutterBlue', lights=((-90, -40), (-72, -40)), deco=0.5, seed=10)
    o.mb.box((-81, -40, Z + 0.03), (4.0, 28, 0.04), o.m('Carpet'), uv_scale=0)
    o.mb.box((-81, -27, Z + 0.25), (6, 4, 0.5), o.m('Wood'), uv_scale=1.0)                            # dais
    o.mb.box((-81, -26.5, Z + 1.2), (1.4, 1.0, 1.4), o.m('Cloth')); o.mb.box((-81, -26.0, Z + 2.2), (1.4, 0.25, 2.2), o.m('Gold'))
    o.mb.box((-81, -25.6, Z + 4.5), (5.0, 0.1, 4.5), o.m('Cloth'))                                   # cloth of estate behind the throne
    o.mb.box((-81, -25.5, Z + 6.9), (5.4, 0.6, 0.3), o.m('Gold'))
    for k in range(5):
        for sx in (-88, -74): column(o, sx, -52 + k * 6, 11.6, 0.45)
    for sx in (-104.8, -57.2):
        for k in range(3):
            o.mb.box((sx, -48 + k * 9, Z + 6.5), (0.06, 1.6, 4.0), o.m('Cloth'))
            o.mb.box((sx, -48 + k * 9, Z + 8.55), (0.12, 1.8, 0.1), o.m('Gold'))
    o.mb.box((-81, -57.2, Z + 0.9), (46, 0.05, 1.8), o.m('Azulejo'))
    for k in range(3): chandelier(o, -81, -50 + k * 10, Z + 7.5)
    for k in range(4):
        bench(o, -102.5, -52 + k * 7, 2.0, math.pi / 2); bench(o, -59.5, -52 + k * 7, 2.0, math.pi / 2)
    for (px_, py_) in ((-85, -27), (-77, -27)): plant_pot(o, px_, py_, int(px_))
    keeper('Palace', -81, -29.5, 180)
    patron('Palace', 0, -86, -30.5, 180, 'stand'); patron('Palace', 1, -76, -30.5, 180, 'stand')
    patron('Palace', 2, -54.4, -42.4, -90, 'stand'); patron('Palace', 3, -54.4, -37.6, -90, 'stand')   # guards at the door
    o.build('Palace_Interior')
    pt = Obj(M, N)                                                                                     # portico columns (collide)
    for k in range(8): column(pt, -53.4, -54 + k * 4, 6.0, 0.38)
    pt.build('Deco_Portico')
    pr = Obj(M, N)
    pr.mb.box((-54.6, -40, Z + 6.2), (3.6, 30, 0.4), pr.m('Trim'), uv_scale=2)
    ids = [pr.mb.add_v(V(*pp)) for pp in ((-52.6, -55.2, Z + 6.4), (-52.6, -24.8, Z + 6.4), (-56.2, -24.8, Z + 7.9), (-56.2, -55.2, Z + 7.9))]
    pr.mb.face(ids, [(0, 0), (8, 0), (8, 1), (0, 1)], pr.m('RoofTile'), False)
    pr.build('Deco_PorticoRoof')
    tw = Obj(M, N); tw.mb.box((-100, -52, Z + 16), (11, 11, 8), tw.m('Plaster'), uv_scale=4.0)
    for f in (-5.55, 5.55):
        for k in range(2):
            tw.mb.box((-100 + f, -54 + k * 4, Z + 16), (0.1, 1.2, 2.0), tw.m('Dark'))
            tw.mb.box((-102 + k * 4, -52 + f, Z + 16), (1.2, 0.1, 2.0), tw.m('Dark'))
    roof_obj(tw, -105.5, -57.5, -94.5, -46.5, Z + 20, 6.5, 0.5)
    tw.mb.lathe((-100, -52, Z + 26.4), [(0.12, 0), (0.25, 0.4), (0.001, 1.4)], tw.m('Gold'), 8)
    tw.build('Palace_RoofTower')
    fl = Obj(M, N)
    for (fx, fy) in ((-55.4, -45), (-55.4, -35)):
        fl.mb.cyl((fx, fy, Z + 8.0), (fx + 1.6, fy, Z + 9.4), 0.05, 0.05, fl.m('Wood'), 6)
        fl.mb.box((fx + 1.6, fy, Z + 8.6), (0.05, 1.4, 1.6), fl.m('Cloth'))
    fl.build('Palace_RoofFlags')

    # ---- Royal Shipyard (Ribeira das Naus): open shed with a hull on the slipway
    yp = Obj(M, N)
    for x in (62, 72, 82, 92, 102):
        for y in (-58, -42, -26):
            if x == 82 and y == -42: continue
            yp.mb.box((x, y, Z + 5 - SINK / 2), (0.7, 0.7, 10 + SINK), yp.m('Wood'))
    yp.build('Shipyard_Walls')
    yd = Obj(M, N); roof_obj(yd, 60, -60, 104, -24, Z + 10, 6.0, 0.5); yd.build('Shipyard_Roof')
    yf = Obj(M, N); yf.mb.box((82, -42, Z - 0.08), (44, 36, 0.2), yf.m('Floorboards'), uv_scale=3); yf.build('Shipyard_Floor')
    yi = Obj(M, N)
    yi.mb.box((82, -44, Z + 0.4), (1.0, 26, 0.6), yi.m('Wood'))
    for k in range(12):
        y = -56 + k * 2.1
        pts = [(82 + (3.6 * math.sin(math.pi * (k + 0.5) / 12) ** 0.6 + 0.6) * math.sin(a), y, Z + 0.7 + 4.2 * (1 - math.cos(a))) for a in np.linspace(-1.35, 1.35, 9)]
        yi.mb.tube(pts, 0.14, yi.m('Wood'), 5)
    for s in (-1, 1):                                                                              # first strakes
        yi.mb.tube([(82 + s * (3.6 * math.sin(math.pi * (k + 0.5) / 12) ** 0.6 + 0.6) * math.sin(0.5), -56 + k * 2.1, Z + 0.7 + 4.2 * (1 - math.cos(0.5))) for k in range(12)], 0.1, yi.m('Wood'), 5)
    yi.mb.cyl((82, -58, Z + 0.8), (82, -59.5, Z + 4.5), 0.16, 0.16, yi.m('Wood'))
    yi.mb.tube([(82, -30.5, Z + 0.8), (82, -29.3, Z + 2.5), (82, -28.8, Z + 4.8)], 0.16, yi.m('Wood'))
    for k in range(6):                                                                             # props under the hull
        for s in (-1, 1): yi.mb.cyl((82 + s * 4.6, -55 + k * 4.5, Z), (82 + s * 3.4, -55 + k * 4.5, Z + 3.6), 0.09, 0.09, yi.m('Wood'), 5)
    for k in range(5): yi.mb.box((96, -54 + k * 0.5, Z + 0.25 + k * 0.45), (6, 0.45, 0.45), yi.m('Wood'))
    for k in range(4): yi.mb.box((66 + k * 0.5, -30, Z + 0.25 + k * 0.45), (0.45, 7, 0.45), yi.m('Wood'))
    table(yi, 97, -32, 3.0, 1.2, 0.9); crate(yi, 99, -28); barrel(yi, 67, -54); barrel(yi, 67.7, -55)
    yi.mb.box((97, -32, Z + 0.95), (1.8, 0.9, 0.02), yi.m('Canvas'))                                # plans on the table
    for k in range(4): sack(yi, 100, -50 + k * 0.7, k=k)
    yi.mb.box((102.5, -40, Z + 0.4), (1.2, 6, 0.8), yi.m('Wood'))                                    # saw pit
    yi.build('Shipyard_Interior')
    z_ = empty('Shipyard_Zone', (82, -42, Z + 4)); z_.scale = (21, 17, 4)
    empty('Shipyard_Sign', (82, -23, Z + 4.4)); empty('Shipyard_Light_0', (82, -42, Z + 7))
    keeper('Shipyard', 95, -34, 200)
    for k, (wx, wy, wf) in enumerate(((78, -47, 90), (85.5, -38, -90), (78.4, -36, 90), (96, -50, 0))): patron('Shipyard', k, wx, wy, wf, 'work')

    # ---- Trade house (Casa da Índia)
    o, _ = building(M, N, 'Guild', 18, 2, 46, 30, 10.0, [('S', 10, 3.2), ('W', 14, 2.8)], wall='PlasterOchre', floor='TileFloor', lights=((32, 16),), deco=0.4, seed=20)
    table(o, 32, 18, 7.0, 2.2, 0.8)
    for k in range(4): bench(o, 29.5 + k * 1.7, 16.3, 1.4); bench(o, 29.5 + k * 1.7, 19.7, 1.4)
    o.mb.box((32, 29.4, Z + 3.5), (6, 0.08, 3.4), o.m('Canvas'))
    for k in range(5): o.mb.box((30 + k * 1.0, 18, Z + 0.88 + 0.03), (0.35, 0.5, 0.06), o.m(['Cloth', 'Door', 'AwningBlue', 'Cloth', 'Door'][k]))   # ledgers
    o.mb.lathe((35.5, 18.5, Z + 0.84), [(0.15, 0), (0.05, 0.3)], o.m('Wood'), 8); o.mb.blob((35.5, 18.5, Z + 1.45), (0.3, 0.3, 0.3), o.m('Produce4'), 2, 1, 0.0)   # globe
    for (cx_, cy_) in ((43, 5), (43, 7), (21, 27), (44, 27)): crate(o, cx_, cy_)
    for k in range(3): chest(o, 22 + k * 1.3, 4, 0)
    shelf(o, 45.3, 15, 5.0, math.pi / 2)
    counter(o, 40, 22, 44, 23.2); keeper('Guild', 42, 24.4, 180)
    patron('Guild', 0, 29.5, 15.6, 0, 'sit'); patron('Guild', 1, 34.6, 20.4, 180, 'sit')
    chandelier(o, 32, 18, Z + 5.5)
    o.build('Guild_Interior')
    gx = Obj(M, N)
    for k in range(4): crate(gx, 13 + (k % 2) * 0.8, 6 + (k // 2) * 0.8, 0, 0.75)
    for k in range(3): barrel(gx, 12.6, 9.5 + k * 0.75)
    gx.mb.box((28, -0.2, Z + 7.0), (0.25, 3.0, 0.25), gx.m('Wood'))                                  # hoist beam
    gx.mb.cyl((28, -1.6, Z + 7.0), (28, -1.6, Z + 3.5), 0.02, 0.02, gx.m('Canvas'), 4)
    gx.mb.box((28, -1.6, Z + 3.3), (0.6, 0.6, 0.5), gx.m('Wood'))
    gx.build('Deco_Guild')

    # ---- Market hall (open arcade) with stalls, and stalls on the square
    mh = Obj(M, N)
    for x in range(-30, 11, 5):
        for y in (6, 27): column(mh, x, y, 7.0, 0.42)
    for y in (11, 16, 22): column(mh, -30, y, 7.0, 0.42); column(mh, 10, y, 7.0, 0.42)
    for (cx_, cy_, sx_, sy_) in ((-10, 6, 41.5, 1.0), (-10, 27, 41.5, 1.0), (-30, 16.5, 1.0, 22), (10, 16.5, 1.0, 22)):
        mh.mb.box((cx_, cy_, Z + 7.4), (sx_, sy_, 0.8), mh.m('Trim'), uv_scale=2)
    mh.build('Market_Walls')
    mf = Obj(M, N); mf.mb.box((-10, 16.5, Z - 0.08), (40, 21, 0.2), mf.m('Slab'), uv_scale=3); mf.build('Market_Floor')
    mr = Obj(M, N); roof_obj(mr, -30.5, 5.5, 10.5, 27.5, Z + 7.8, 6.5, 0.8); mr.build('Market_Roof')
    mi = Obj(M, N)
    for k, x in enumerate((-24, -16, -8, 0, 6)):
        stall(mi, x, 12, 0.0, 'AwningRed' if k % 2 else 'AwningBlue'); stall(mi, x, 21.5, math.pi, 'AwningBlue' if k % 2 else 'AwningRed')
        spot('Shop_%d' % (2 * k), x, 10.0, 0); spot('Shop_%d' % (2 * k + 1), x, 23.5, 180)
    for k in range(6): crate(mi, -28 + k * 0.8, 25.5, 0, 0.7, 0.2 * k); barrel(mi, 8.5, 8 + k * 0.8, s=0.9)
    for k in range(5): sack(mi, -27.5 + k * 0.7, 7.5, k=k)
    mi.build('Market_Interior')
    z_ = empty('Market_Zone', (-10, 16.5, Z + 3.5)); z_.scale = (19.5, 10.5, 3.5)
    empty('Market_Sign', (-10, 4.5, Z + 8.8)); empty('Market_Light_0', (-10, 16.5, Z + 5.5))
    keeper('Market', -16, 13.6, 180)
    for k, (vx, vy, vf) in enumerate(((-24, 13.6, 180), (-8, 19.9, 0), (6, 13.6, 180))): patron('Market', k, vx, vy, vf, 'stand')
    po = Obj(M, N)
    for k, (x, y, r) in enumerate(((-38, -14, 0.3), (-30, -12, 0.0), (22, -14, -0.2), (30, -12, 0.0))):
        stall(po, x, y, r, 'AwningRed' if k % 2 else 'AwningBlue')
        R = Matrix.Rotation(r, 3, 'Z'); vb = R @ V(0, 1.05); fr = R @ V(0, -2.0)
        patron('Square', k, x + vb.x, y + vb.y, 180 + math.degrees(r), 'stand')
        spot('Shop_%d' % (10 + k), x + fr.x, y + fr.y, math.degrees(r))
    po.mb.lathe((-5, -32, Z - 0.1), [(1.4, 0), (1.4, 0.4), (1.0, 0.4), (1.0, 0.7), (0.6, 0.7)], po.m('Trim'), 16)
    po.mb.cyl((-5, -32, Z + 0.6), (-5, -32, Z + 6.0), 0.32, 0.26, po.m('Trim'), 12)
    po.mb.lathe((-5, -32, Z + 6.0), [(0.5, 0), (0.6, 0.3), (0.001, 1.2)], po.m('Trim'), 12)
    po.mb.lathe((-5, -45, Z - 0.1), [(3.2, 0), (3.2, 0.8), (2.9, 0.8), (2.9, 0.25), (0.001, 0.25)], po.m('Stone'), 24)
    po.mb.cyl((-5, -45, Z + 0.55), (-5, -45, Z + 0.56), 2.85, 2.85, po.m('Water'), 24)
    po.mb.cyl((-5, -45, Z), (-5, -45, Z + 2.2), 0.3, 0.25, po.m('Trim'), 10); po.mb.lathe((-5, -45, Z + 2.2), [(0.9, 0), (0.8, 0.25), (0.001, 0.3)], po.m('Trim'), 16)
    for k in range(4):
        a = k * math.pi / 2; bench(po, -5 + 6 * math.cos(a), -45 + 6 * math.sin(a), 2.0, a + math.pi / 2)
    handcart(po, -40, -57, 0.4); handcart(po, 36, -56.5, -0.2)
    for k in range(4): crate(po, -20 + k * 0.8, -58.5, 0, 0.75); crate(po, -19.6 + k * 0.8, -58.5, 0.75, 0.7)
    for k in range(5): barrel(po, 20 + k * 0.75, -58.6)
    for k in range(4): sack(po, 44 + k * 0.7, -58.6, k=k)
    # a well in the east quarter
    po.mb.lathe((86, -10, Z - 0.1), [(1.3, 0), (1.3, 1.0), (1.05, 1.0), (1.05, 0.2), (0.001, 0.2)], po.m('Stone'), 18)
    for s in (-1, 1): po.mb.box((86 + s * 1.15, -10, Z + 1.8), (0.15, 0.15, 2.0), po.m('Wood'))
    po.mb.cyl((84.8, -10, Z + 2.5), (87.2, -10, Z + 2.5), 0.08, 0.08, po.m('Wood'), 6)
    po.mb.box((86, -10, Z + 3.0), (2.8, 1.8, 0.12), po.m('RoofTile'))
    handcart(po, 90, -16, 1.2)
    po.build('Deco_Square')
    for k, (dx, dy) in enumerate(((-40, -59.5), (-8, -59.5), (25, -59.5), (54, -74), (54, -110), (80, -59.5), (-60, -80), (10, -112))):
        spot('Dock_%d' % k, dx, dy, 180)

    # ---- Tavern
    o, _ = building(M, N, 'Tavern', -78, -2, -54, 20, 8.0, [('E', 8, 2.6)], wall='PlasterRose', floor='Floorboards', lights=((-70, 4), (-62, 14), (-74, 15)), deco=0.4, seed=30)
    counter(o, -76, 4, -68, 5.2); o.mb.box((-72, -1.47, Z + 0.8), (8, 0.06, 1.6), o.m('Azulejo'))
    shelf(o, -72, -1.2, 6.0)
    for (bx, by) in ((-77, 9), (-77, 10), (-76.2, 9.5)): barrel(o, bx, by)
    for k in range(3): barrel(o, -77.1, 11.2 + k * 0.75, Z + 0.75, 0.8)                             # kegs on a rack
    o.mb.box((-77.1, 12, Z + 0.4), (0.7, 2.4, 0.8), o.m('Wood'))
    seats = 0
    for t, (tx, ty) in enumerate(((-70, 11), (-63, 11), (-63, 4), (-70, 16.5), (-62, 16.5))):
        table(o, tx, ty, 1.8, 1.0); bench(o, tx, ty - 0.9, 1.6); bench(o, tx, ty + 0.9, 1.6)
        for q in range(3): o.mb.cyl((tx - 0.5 + q * 0.5, ty + 0.15 * (q - 1), Z + 0.82), (tx - 0.5 + q * 0.5, ty + 0.15 * (q - 1), Z + 0.97), 0.05, 0.045, o.m('Wood'), 6)
        patron('Tavern', seats, tx - 0.4, ty - 0.9, 0, 'sit'); patron('Tavern', seats + 1, tx + 0.4, ty + 0.9, 180, 'sit'); seats += 2
        spot('Tavern_Serve_%d' % t, tx + 1.3, ty, 90)
    hearth(o, -77.5, 18, -math.pi / 2, big=True)
    for (cx_, cy_) in ((-66, 8), (-66, 15)): chandelier(o, cx_, cy_, Z + 4.0)
    keeper('Tavern', -72, 2.8, 0)
    o.build('Tavern_Interior')
    tx_ = Obj(M, N)
    hanging_sign(tx_, -53.6, 3.2, Z + 4.0, 1, 0, 'Produce3')
    table(tx_, -51.5, 13, 1.6, 0.9); bench(tx_, -51.5, 12.1, 1.5); bench(tx_, -51.5, 13.9, 1.5)
    for k in range(3): barrel(tx_, -53.2, 15.5 + k * 0.75, s=0.9)
    tx_.build('Deco_Tavern')

    # ---- Inn: common room below, guest rooms above
    o, lv = building(M, N, 'Inn', -78, 30, -54, 52, 2 * SH + 0.6, [('E', 9, 2.6)], wall='Plaster', floor='Floorboards', shutters='ShutterBlue',
                     lights=((-66, 36),), deco=0.6, floors=2, door_h=2.8, seed=40)
    counter(o, -59, 34, -57.8, 38); keeper('Inn', -60.2, 36, 270)
    for k, (tx, ty) in enumerate(((-68, 36), (-68, 43))):
        table(o, tx, ty, 2.0, 1.0); bench(o, tx, ty - 0.9, 1.8); bench(o, tx, ty + 0.9, 1.8)
        patron('Inn', 2 * k, tx, ty - 0.9, 0, 'sit'); patron('Inn', 2 * k + 1, tx, ty + 0.9, 180, 'sit')
    hearth(o, -77.5, 38, -math.pi / 2)
    shelf(o, -56.8, 44, 3.0, math.pi / 2)
    o.build('Inn_Interior')
    l1 = lv[1]
    for k in range(5): bed(l1, -75.5 + k * 3.2, 31.6, math.pi, Z + SH, ['AwningBlue', 'Cloth', 'AwningRed'][k % 3]); chest(l1, -74.0 + k * 3.2, 31.2, math.pi / 2, Z + SH)
    for k in range(4): l1.mb.box((-73.9 + k * 3.2, 32.5, Z + SH + 1.2), (0.1, 3.0, 2.4), l1.m('Wood'))    # partitions
    l1.build('Inn_Level1')
    ix = Obj(M, N); hanging_sign(ix, -53.6, 41.5, Z + 3.9, 1, 0, 'AwningBlue'); ix.build('Deco_Inn')

    # ---- Cathedral (Sé): fortress-like west front with two towers, buttressed nave
    o, _ = building(M, N, 'Church', -22, 46, 18, 76, 14.0, [('S', 20, 4.0)], wall='Stone', floor='Slab', shutters=None, axis='y', gable=True,
                    lights=((-2, 70), (-2, 58)), deco=0.0, seed=50)
    for k in range(6):
        for sx in (-10, 6): column(o, sx, 52 + k * 4, 13.5, 0.55, 'Stone')
    for k in range(7):
        for sx in (-6.5, 2.5): bench(o, sx, 54 + k * 2.2, 5.0)
    o.mb.box((-2, 73.5, Z + 0.4), (8, 3, 0.8), o.m('Stone')); o.mb.box((-2, 74, Z + 1.5), (3.0, 1.0, 1.4), o.m('Cloth'))
    o.mb.box((-2, 74.4, Z + 3.6), (0.25, 0.1, 2.6), o.m('Gold')); o.mb.box((-2, 74.4, Z + 4.3), (1.4, 0.1, 0.25), o.m('Gold'))
    o.mb.box((-2, 75.4, Z + 6), (7, 0.1, 6.5), o.m('Gold'))                                          # retable
    for k in range(6): o.mb.cyl((-5 + k * 1.2, 72.6, Z + 1.2), (-5 + k * 1.2, 72.6, Z + 1.8), 0.05, 0.05, o.m('Canvas'), 6)
    for (cx_, cy_) in ((-13, 72), (9, 72), (-13, 60), (9, 60)):                                    # candle stands
        o.mb.cyl((cx_, cy_, Z), (cx_, cy_, Z + 1.3), 0.05, 0.05, o.m('Iron'), 6); o.mb.cyl((cx_, cy_, Z + 1.3), (cx_, cy_, Z + 1.36), 0.4, 0.4, o.m('Iron'), 10)
        for q in range(5): o.mb.cyl((cx_ - 0.3 + q * 0.15, cy_, Z + 1.36), (cx_ - 0.3 + q * 0.15, cy_, Z + 1.6), 0.03, 0.03, o.m('Canvas'), 5)
    o.mb.box((7, 66, Z + 1.0), (1.4, 1.4, 2.0), o.m('Wood')); o.mb.box((7, 66, Z + 2.1), (1.7, 1.7, 0.2), o.m('Wood'))   # pulpit
    for k in range(3): chandelier(o, -2, 54 + k * 7, Z + 8.0)
    o.mb.cyl((-2, 45.6, Z + 10), (-2, 45.3, Z + 10), 2.6, 2.6, o.m('Window'), 20)
    o.mb.torus((-2, 45.4, Z + 10), 2.7, 0.18, o.m('Stone'), 24, 6, rot=(math.pi / 2, 0, 0))
    keeper('Church', -2, 71.5, 180)
    for k in range(3): patron('Church', k, -6.5 + k * 3, 56 + k * 4.4, 0, 'sit')
    o.build('Church_Interior')
    tw = Obj(M, N)
    for tx in (-19, 15):
        tw.mb.box((tx, 43, Z + 12 - SINK / 2), (8, 8, 24 + SINK), tw.m('Stone'), uv_scale=3)
        for k in range(8):
            tw.mb.box((tx - 3.5 + k, 39, Z + 24.6), (0.6, 0.6, 1.2), tw.m('Stone')); tw.mb.box((tx - 3.5 + k, 47, Z + 24.6), (0.6, 0.6, 1.2), tw.m('Stone'))
            tw.mb.box((tx - 4, 39.5 + k, Z + 24.6), (0.6, 0.6, 1.2), tw.m('Stone')); tw.mb.box((tx + 4, 39.5 + k, Z + 24.6), (0.6, 0.6, 1.2), tw.m('Stone'))
        for f in ((0, -4.05), (0, 4.05)): tw.mb.box((tx, 43 + f[1], Z + 19), (1.8, 0.1, 3.6), tw.m('Dark'))
        for f in (-4.05, 4.05): tw.mb.box((tx + f, 43, Z + 19), (0.1, 1.8, 3.6), tw.m('Dark'))
        tw.mb.box((tx, 43, Z + 13), (8.3, 8.3, 0.3), tw.m('Trim'))
    for k in range(4):                                                                              # buttresses
        for sx in (-22.9, 18.9): tw.mb.box((sx, 52 + k * 7, Z + 5 - SINK / 2), (1.6, 1.4, 10 + SINK), tw.m('Stone'), uv_scale=2)
    tw.mb.box((-2, 46.2, Z + 21.8), (0.3, 0.3, 2.8), tw.m('Gold')); tw.mb.box((-2, 46.2, Z + 22.5), (1.5, 0.3, 0.3), tw.m('Gold'))
    tw.build('Deco_ChurchTowers')

    # ---- Outfitter (item shop) and Money changer
    o, _ = building(M, N, 'Outfitter', 24, 40, 46, 58, 8.0, [('W', 9, 2.6)], wall='PlasterOchre', floor='Floorboards', shutters='ShutterBlue', lights=((35, 49),), deco=0.5, seed=60)
    counter(o, 38, 44, 39.2, 54); shelf(o, 44.2, 49, 8.0, math.pi / 2); shelf(o, 35, 57.4, 8.0)
    for k in range(3): crate(o, 27 + k * 0.8, 56.5, 0, 0.7); barrel(o, 26, 43 + k * 0.8, s=0.9)
    for k in range(4): o.mb.cyl((38.6, 45 + k * 0.6, Z + 1.13), (38.6, 45 + k * 0.6 + 0.5, Z + 1.13), 0.06, 0.06, o.m('Canvas'), 6)   # rolled charts
    o.mb.torus((38.6, 51.5, Z + 1.22), 0.15, 0.025, o.m('Gold'), 14, 4, rot=(math.pi / 2, 0, 0))                                         # astrolabe
    for k in range(3): o.mb.box((30 + k * 3, 49, Z + 3.4), (0.25, 0.25, 0.4), o.m('Glass'))                                              # hanging lanterns
    keeper('Outfitter', 40.6, 49, 90)
    o.build('Outfitter_Interior')
    ox = Obj(M, N); hanging_sign(ox, 23.6, 46, Z + 3.9, -1, 0, 'AwningBlue')
    for k in range(3): barrel(ox, 22.3, 52 + k * 0.75, s=0.9)
    ox.build('Deco_Outfitter')
    o, _ = building(M, N, 'Bank', 56, 4, 78, 22, 8.5, [('W', 9, 2.6)], wall='Plaster', floor='TileFloor', lights=((67, 13),), deco=0.3, seed=70)
    counter(o, 68, 8, 69.2, 18)
    o.mb.box((74, 20, Z + 0.5), (2.0, 1.2, 1.0), o.m('Iron')); o.mb.box((74, 20, Z + 1.05), (2.1, 1.3, 0.1), o.m('Gold'))
    o.mb.cyl((68.6, 13, Z + 1.12), (68.6, 13, Z + 1.5), 0.03, 0.03, o.m('Gold'), 6); o.mb.box((68.6, 13, Z + 1.5), (0.7, 0.04, 0.04), o.m('Gold'))
    for k in range(5): o.mb.cyl((68.5, 9.5 + k * 0.3, Z + 1.12), (68.5, 9.5 + k * 0.3, Z + 1.12 + 0.04 * (k + 1)), 0.08, 0.08, o.m('Gold'), 8)   # coin stacks
    for k in range(3): chest(o, 74, 7 + k * 1.2, math.pi / 2)
    shelf(o, 77.3, 14, 4.0, math.pi / 2, goods=False)
    keeper('Bank', 70.4, 13, 90)
    o.build('Bank_Interior')
    bx_ = Obj(M, N)
    for s in (-1, 1): column(bx_, 55.2, 13 + s * 2.1, 4.2, 0.28)
    bx_.mb.box((55.2, 13, Z + 4.4), (0.8, 5.2, 0.4), bx_.m('Trim'))
    bx_.build('Deco_Bank')

    # ---- townhouses (enterable, two or three storeys); fronts face the streets
    rng = np.random.default_rng(1502)
    plan = []
    for y in (-12, 0, 12, 24, 36, 48, 60, 72): plan.append((-100, y, 90, 9.5, 8.0))
    for (x, y) in ((-71, 66), (-60, 66), (-71, 78), (-60, 78)): plan.append((x, y, 0, 9.0, 7.5))
    for y in (50, 62, 74): plan.append((-44, y, 90, 9.5, 8.0))
    for x in (29, 40): plan.append((x, 70, 0, 9.0, 8.0))
    for x in (56, 68, 80, 92):
        plan.append((x, 34, 0, 9.5, 8.0)); plan.append((x, 46, 180, 9.5, 8.0)); plan.append((x, 66, 0, 9.5, 8.0))
    for y in (4, 16, 28, 40, 52, 64, 76): plan.append((104, y, 270, 9.5, 8.0))
    walls_ = ['Plaster', 'PlasterOchre', 'PlasterRose', 'Plaster']
    beds = 0
    for i, (x, y, face, W, D) in enumerate(plan):
        floors = 3 if rng.random() < 0.4 else 2
        beds += home(M, N, i, x, y, face, W, D, floors, walls_[int(rng.integers(4))], ['ShutterGreen', 'ShutterBlue'][int(rng.integers(2))], 100 + i)
    print('homes', len(plan), 'beds', beds)

    # ---- street lanterns become lights at night
    for k, (lx, ly, lz) in enumerate(LAMPS): empty('Lamp_%d' % k, (lx, ly, lz))

    # ---- backdrop: hills, the castle on its hill (visual only)
    bd = Obj(M, N)
    for k, (x, y, r, h) in enumerate(((0, 240, 140, 55), (-170, 210, 120, 40), (170, 220, 130, 45), (-320, 120, 160, 50), (320, 140, 160, 45))):
        bd.mb.blob((x, y, Z - 6), (r, r * 0.7, h), bd.m('Grass'), 2, 40 + k, 0.05)
    for k in range(6):
        a = k / 6 * math.tau; bd.mb.box((40 * math.cos(a), 236 + 22 * math.sin(a), Z + 52), (18, 4, 14), bd.m('Stone'), (0, 0, a + math.pi / 2), uv_scale=4)
    for k, (x, y) in enumerate(((20, 230), (-25, 245), (55, 250))):
        bd.mb.box((x, y, Z + 60), (9, 9, 22), bd.m('Stone'), uv_scale=4)
    for k in range(40):                                                                                # roofs of the city beyond the walls
        x = float(rng.uniform(-240, 240)); y = float(rng.uniform(100, 190))
        if abs(x) < 125 and y < 100: continue
        hz = Z + 2 + (y - 90) * 0.35
        bd.mb.box((x, y, hz + 3), (8, 7, 6), bd.m(walls_[k % 4]), uv_scale=4)
        roof_obj(bd, x - 4, y - 3.5, x + 4, y + 3.5, hz + 6, 2.6, 0.4)
    bd.build('Backdrop_Hills')

    export_glb(OUT)

main()
