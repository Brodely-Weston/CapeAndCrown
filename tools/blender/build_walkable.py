"""
Cape & Crown — buildings you can walk into, and what stands in them (Stage 1.78).

    blender --background --python tools/blender/build_walkable.py       -> godot/assets/towns/walk_buildings.glb, walk_furniture.glb
                                                                           godot/data/walkable.json (sizes, doors, stairs)

The open world's towns are laid out from the solid props of build_props.py. For a town on foot each of those has a hollow
twin here with the same outside -- same size, walls, windows, roof and materials (it is drawn by the same helpers) -- a
doorway, floors and stairs. scripts/town_walk.gd puts the twin where the open world has the prop, and furnishes it.

Frame, as the props': metres, front (the door) toward -Y, ground at z = 0. Objects, by building <T>:
    <T>_L0        the ground storey: walls, floor, stairs up      <T>_L<n>  storey n: its floor and walls (and stairs up)
    <T>_Roof      all above the top storey                          <T>_Ramp<n>  the walkable slope under the stairs from storey n
    <T>_Door      one door leaf, hinged at its origin (closed along +X)
Furniture: one object each. 'wall' pieces have their back at y = 0 and stand out toward -Y; 'free' pieces are centred.
"""
import json, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy
from mathutils import Vector, Matrix
from tw_common import *


def borrow(fn):
    """The functions of another generator, without running it."""
    src = open(os.path.join(HERE, fn), encoding='utf-8').read()
    src = src[:src.rindex('\nmain()')] if '\nmain()' in src else src
    if "\nif __name__" in src: src = src[:src.rindex("\nif __name__")]
    ns = {'__name__': 'borrowed', '__file__': os.path.join(HERE, fn)}
    keep, sys.argv = sys.argv, sys.argv[:1]
    exec(compile(src, fn, 'exec'), ns); sys.argv = keep
    return ns

ROOT = os.path.join(HERE, '..', '..', 'godot')
bpy.ops.wm.read_factory_settings(use_empty=True)
P = borrow('build_props.py'); L = borrow('build_lisbon.py')
PM = P['make_materials'](); PM = PM[0] if isinstance(PM, tuple) else PM
LM, _ = L['make_materials']()
M = dict(PM)
for k, v in LM.items():
    if k not in M: M[k] = v
extra = lambda n, c, **k: M.setdefault(n, material(n, tuple(x ** 2.2 for x in c), **k))
extra('Clay', (0.72, 0.42, 0.28)); extra('Linen', (0.88, 0.84, 0.74), rough=1); extra('Wool', (0.46, 0.40, 0.33), rough=1); extra('Straw', (0.80, 0.68, 0.38), rough=1)
extra('Bread', (0.72, 0.50, 0.26)); extra('Fish', (0.62, 0.68, 0.72)); extra('Ham', (0.50, 0.22, 0.17)); extra('Copper', (0.72, 0.42, 0.26), rough=0.4, metal=0.7)
extra('Net', (0.42, 0.38, 0.30), rough=1); extra('Blue', (0.24, 0.36, 0.56)); extra('Red', (0.62, 0.18, 0.15)); extra('Leather', (0.36, 0.22, 0.13)); extra('Paint', (0.86, 0.74, 0.44))
NAMES = list(M.keys())
Prop = P['Prop']
META = {'buildings': {}, 'furniture': {}}


def obj(): return Prop(M, NAMES)
def _build(s, name, plain=Prop.build): s.mb.part_faces(); return plain(s, name)
Prop.build = _build                      # (Stage 2.35: nothing flickers)


# ============================================================================ houses
T = 0.35                 # wall thickness
F0 = 0.12                # the ground floor stands this far over the ground
LANE = 0.95              # width of a flight of stairs


def pierced(o, mat, a, b, thick, z0, z1, holes, axis, face, uv=4.0):
    """A wall from a to b along x or y (outer face on `face`), thickness inward, with holes [(centre, width, top)] from z0 up."""
    sgn = 1 if face > 0 else -1
    c = face - sgn * thick / 2
    def bx(u0, u1, w0, w1):
        if u1 - u0 < 0.01 or w1 - w0 < 0.01: return
        ctr = ((u0 + u1) / 2, c) if axis == 'x' else (c, (u0 + u1) / 2)
        sz = (u1 - u0, thick) if axis == 'x' else (thick, u1 - u0)
        o.mb.box((ctr[0], ctr[1], (w0 + w1) / 2), (sz[0], sz[1], w1 - w0), o.m(mat), uv_scale=uv)
    u = a
    for (hc, hw, ht) in sorted(holes):
        bx(u, hc - hw / 2, z0, z1); bx(hc - hw / 2, hc + hw / 2, ht, z1); u = hc + hw / 2
    bx(u, b, z0, z1)


def shell(o, w, d, z0, z1, mat, holes=(), thick=T):
    """Four walls of a storey; holes in the front wall only."""
    pierced(o, mat, -w / 2, w / 2, thick, z0, z1, holes, 'x', -d / 2)
    pierced(o, mat, -w / 2, w / 2, thick, z0, z1, (), 'x', d / 2)
    pierced(o, mat, -d / 2 + thick, d / 2 - thick, thick, z0, z1, (), 'y', -w / 2)
    pierced(o, mat, -d / 2 + thick, d / 2 - thick, thick, z0, z1, (), 'y', w / 2)


def doorway(o, dw, dh, d, thick=T, trim='Trim'):
    """Jambs, lintel and threshold, as build_props.door() frames its painted door."""
    y = -d / 2 - 0.03
    for s in (-1, 1): o.mb.box((s * (dw / 2 + 0.1), y, (dh + 0.12) / 2), (0.2, 0.1, dh + 0.12), o.m(trim))
    o.mb.box((0, y, dh + 0.06), (dw + 0.4, 0.1, 0.13), o.m(trim))
    o.mb.box((0, -d / 2 + thick / 2 - 0.12, 0.0), (dw, thick + 0.34, F0 * 2), o.m('Stone'), uv_scale=2)


def leaf(name, w, h, mat='Door'):
    o = obj()
    n = max(3, int(round(w / 0.26)))
    for k in range(n): o.mb.box((w * (k + 0.5) / n, 0, h / 2), (w / n - 0.012, 0.055, h), o.m(mat))
    for z in (0.25, h - 0.3): o.mb.box((w / 2, 0.0, z), (w * 0.94, 0.085, 0.09), o.m('Iron'))
    for s in (-1, 1): o.mb.torus((w * 0.86, s * 0.06, h * 0.48), 0.06, 0.012, o.m('Iron'), 10, 4, rot=(math.pi / 2, 0, 0))
    o.build(name + '_Door')


def inner_window(o, x, y, z, face, w=1.0, h=1.4, thick=T):
    """The inside of a window: a pale pane that glows with the day, a deep sill."""
    nx, ny = face; rotz = math.atan2(ny, nx) - math.pi / 2
    c = Vector((x, y, z)) - Vector((nx, ny, 0)) * (thick + 0.015)
    o.mb.box(tuple(c), (w, 0.05, h), o.m('Window'), (0, 0, rotz))
    for s in (-1, 1): 
        t = Vector((-ny, nx, 0)) * s * (w / 2 + 0.05); o.mb.box(tuple(c + t), (0.1, 0.09, h + 0.1), o.m('Wood'), (0, 0, rotz))
    for dz in (-h / 2 - 0.04, h / 2 + 0.04, 0): o.mb.box(tuple(c + Vector((0, 0, dz)) - Vector((nx, ny, 0)) * (0.06 if dz < 0 else 0.0)), (w + 0.2, 0.2 if dz < 0 else 0.08, 0.08 if dz else 0.05), o.m('Wood'), (0, 0, rotz))


def stairs(o, name, k, x0, x1, going, y0, y1, zb, zt):
    n = max(8, int(round((zt - zb) / 0.2))); run = x1 - x0; rise = (zt - zb) / n; yc = (y0 + y1) / 2; wd = y1 - y0
    for i in range(n):
        xi = x0 + (i + 0.5) * run / n if going > 0 else x1 - (i + 0.5) * run / n
        o.mb.box((xi, yc, zb + (i + 1) * rise - 0.03), (run / n + 0.03, wd - 0.04, 0.06), o.m('Floorboards'), uv_scale=1.5)
        o.mb.box((xi - going * run / n / 2, yc, zb + (i + 0.5) * rise - 0.02), (0.03, wd - 0.06, rise), o.m('Wood'))
    hyp = math.hypot(run, zt - zb); sl = math.atan2(zt - zb, run)
    for y in (y0 + 0.03, y1 - 0.03): o.mb.box(((x0 + x1) / 2, y, (zb + zt) / 2 - 0.1), (hyp, 0.06, 0.26), o.m('Wood'), (0, -sl * going, 0))
    r = obj(); r.mb.box(((x0 + x1) / 2, yc, (zb + zt) / 2 - 0.05), (hyp + 0.1, wd, 0.1), r.m('Wood'), (0, -sl * going, 0)); r.build('%s_Ramp%d' % (name, k))


def house(name, w, d, floors, roof_type='hip', shutters='ShutterGreen', balcony=False, chimney=True):
    fh = 3.0; H = 0.4 + floors * fh; dw, dh = 1.3, 2.3
    ix, iy0, iy1 = w / 2 - T, -d / 2 + T, d / 2 - T
    tops = [0.4 + (k + 1) * fh for k in range(floors)]            # the underside of the storey above starts here
    level = [F0] + [0.4 + k * fh + 0.0 for k in range(1, floors)]
    meta = {'size': [w, d], 'inner': [-ix, iy0, ix, iy1], 'levels': level, 'height': H, 'doors': [{'x': -dw / 2, 'w': dw, 'h': dh, 'dir': 1}], 'door': [0.0, dw, dh], 'stairs': [], 'type': 'house'}
    for k in range(floors):
        o = obj()
        z0, z1 = (0.0 if k == 0 else tops[k - 1]), tops[k]
        shell(o, w, d, z0, z1, 'Plaster', [(0, dw, dh)] if k == 0 else [])
        if k == 0:
            # the footing under it all, and the plinth's course round the walls but for the doorway
            o.mb.box((0, 0, -1.52), (w + 0.25, d + 0.25, 2.96), o.m('Stone'), uv_scale=3.0)
            pierced(o, 'Stone', -w / 2 - 0.125, w / 2 + 0.125, 0.125, -0.04, 0.4, [(0, dw + 0.4, 0.4)], 'x', -d / 2 - 0.125, 3.0)
            pierced(o, 'Stone', -w / 2 - 0.125, w / 2 + 0.125, 0.125, -0.04, 0.4, (), 'x', d / 2 + 0.125, 3.0)
            for s in (-1, 1): pierced(o, 'Stone', -d / 2, d / 2, 0.125, -0.04, 0.4, (), 'y', s * (w / 2 + 0.125), 3.0)
            o.mb.box((0, 0, F0 - 0.06), (w - T, d - T, 0.12), o.m('TileFloor' if name in ('House_D', 'House_C') else 'Floorboards'), uv_scale=3.0)
            doorway(o, dw, dh, d)
        for sx in (-1, 1):
            for sy in (-1, 1): o.mb.box((sx * w / 2, sy * d / 2, (z0 + z1) / 2), (0.35, 0.35, z1 - z0), o.m('Trim'), uv_scale=2.0)
        # windows as build_props.facade_windows()
        for (face, length, along) in (((0, -1), w, 'x'), ((0, 1), w, 'x'), ((1, 0), d, 'y'), ((-1, 0), d, 'y')):
            n = max(1, int(length / 3.3)); z = 0.4 + k * fh + fh * 0.55
            for q in range(n):
                off = -length / 2 + length * (q + 0.5) / n
                if k == 0 and face == (0, -1) and abs(off) < 1.6: continue
                x, y = (off, face[1] * d / 2) if along == 'x' else (face[0] * w / 2, off)
                P['window'](o, x, y, z, face, shutters=shutters)
                inner_window(o, x, y, z, face)
        if k == 1 and balcony:
            z = 0.4 + fh
            o.mb.box((0, -d / 2 - 0.55, z), (2.6, 1.1, 0.15), o.m('Trim'))
            for q in range(9): o.mb.box((-1.25 + q * 0.31, -d / 2 - 1.05, z + 0.5), (0.04, 0.04, 0.9), o.m('Iron'))
            o.mb.box((0, -d / 2 - 1.05, z + 0.95), (2.6, 0.06, 0.06), o.m('Iron'))
        lanes = [(iy1 - LANE, iy1), (iy1 - 2 * LANE - 0.06, iy1 - LANE - 0.06)]
        land = (0.95 if ix > 3 else 1.1) if ix > 2.5 else 0.7                    # room to step on and off at either end
        run = min(4.1, 2 * ix - 2 * land)
        def flight(j):                                    # stairs from storey j up: [x0, x1, y0, y1, going]
            y0, y1 = lanes[j % 2]; g = 1 if j % 2 == 0 else -1
            return (-ix + land, -ix + land + run, y0, y1, g) if g > 0 else (ix - land - run, ix - land, y0, y1, g)
        if k > 0:
            x0, x1, y0, y1, g = flight(k - 1); zt = level[k]
            for (a, b, c, e) in ((-ix, ix, iy0, y0), (-ix, ix, y1, iy1), (-ix, x0, y0, y1), (x1, ix, y0, y1)):
                if b - a > 0.02 and e - c > 0.02: o.mb.box(((a + b) / 2, (c + e) / 2, zt - 0.1), (b - a, e - c, 0.2), o.m('Floorboards'), uv_scale=3.0)
            def rail(ax, ay, bx, by):
                ln = math.hypot(bx - ax, by - ay); al = abs(bx - ax) > abs(by - ay)
                o.mb.box(((ax + bx) / 2, (ay + by) / 2, zt + 0.92), (ln if al else 0.07, 0.07 if al else ln, 0.07), o.m('Wood'))
                for q in range(int(ln / 0.32) + 1):
                    f = q / max(1, int(ln / 0.32)); o.mb.box((ax + (bx - ax) * f, ay + (by - ay) * f, zt + 0.46), (0.045, 0.045, 0.9), o.m('Wood'))
            rail(x0, y0, x1, y0)
            if y1 < iy1 - 0.02: rail(x0, y1, x1, y1)
            rail(x0 if g > 0 else x1, y0, x0 if g > 0 else x1, y1)
        if k < floors - 1:
            x0, x1, y0, y1, g = flight(k); stairs(o, name, k, x0, x1, g, y0, y1, level[k], level[k + 1])
            meta['stairs'].append([x0, y0, x1, y1, g])
        o.build('%s_L%d' % (name, k))
    r = obj()
    if roof_type == 'flat':
        r.mb.box((0, 0, H + 0.05), (w, d, 0.1), r.m('Paving'), uv_scale=4)
        for (cx, cy, sx, sy) in ((0, -d / 2, w, 0.3), (0, d / 2, w, 0.3), (-w / 2, 0, 0.3, d), (w / 2, 0, 0.3, d)):
            r.mb.box((cx, cy, H + 0.4), (sx + 0.3, sy + 0.3, 0.8), r.m('Plaster'), uv_scale=4)
    else:
        axis = 'x' if w >= d else 'y'; rh = 0.42 * min(w, d)
        P['roof'](r, 0, 0, H, w, d, rh, 0.45, r.m('RoofTile'), r.m('Plaster') if roof_type == 'gable' else None, axis)
        if chimney: r.mb.box((w * 0.25, d * 0.15, H + rh * 0.7), (0.7, 0.7, rh * 1.1), r.m('Plaster'), uv_scale=3)
    r.build(name + '_Roof')
    leaf(name, dw, dh - F0)
    META['buildings'][name] = meta


def half_round(o, cx, cy, r0, r1, z0, z1, mat, seg=12, inward=False):
    """Half a round wall, toward +Y: radius r0 at z0 to r1 at z1."""
    mb = o.mb
    for i in range(seg):
        a, b = math.pi * i / seg, math.pi * (i + 1) / seg
        q = [(r0, a, z0), (r0, b, z0), (r1, b, z1), (r1, a, z1)]
        ids = [mb.add_v(Vector((cx + r * math.cos(t), cy + r * math.sin(t), z))) for (r, t, z) in q]
        uv = [(i * 0.3, z0 / 4), ((i + 1) * 0.3, z0 / 4), ((i + 1) * 0.3, z1 / 4), (i * 0.3, z1 / 4)]
        if inward: ids.reverse(); uv.reverse()
        mb.face(ids, uv, o.m(mat))


def church(name='Church'):
    w, d, H, th = 12, 24, 11, 0.6; dw, dh = 2.4, 4.2; ix = w / 2 - th
    o = obj()
    shell_front = [(0, dw, dh)]
    pierced(o, 'Plaster', -w / 2, w / 2, th, 0, H, shell_front, 'x', -d / 2)
    pierced(o, 'Plaster', -w / 2, w / 2, th, 0, H, [(0, 6.4, 7.6)], 'x', d / 2)
    for s in (-1, 1): pierced(o, 'Plaster', -d / 2 + th, d / 2 - th, th, 0, H, (), 'y', s * w / 2)
    o.mb.box((0, 0, -1.52), (w + 0.25, d + 0.25, 2.96), o.m('Stone'), uv_scale=3.0)
    pierced(o, 'Stone', -w / 2 - 0.125, w / 2 + 0.125, 0.125, -0.04, 0.4, [(0, dw + 0.4, 0.4)], 'x', -d / 2 - 0.125, 3.0)
    for s in (-1, 1): pierced(o, 'Stone', -d / 2, d / 2, 0.125, -0.04, 0.4, (), 'y', s * (w / 2 + 0.125), 3.0)
    for sx in (-1, 1):
        for sy in (-1, 1): o.mb.box((sx * w / 2, sy * d / 2, H / 2), (0.35, 0.35, H), o.m('Trim'), uv_scale=2.0)
    o.mb.box((0, 0, F0 - 0.06), (w - th, d - th, 0.12), o.m('Slab'), uv_scale=4.0)
    doorway(o, dw, dh, d, th)
    o.mb.cyl((0, -d / 2 - 0.05, 8.2), (0, -d / 2 - 0.15, 8.2), 1.6, 1.6, o.m('Trim'), 16)
    o.mb.cyl((0, -d / 2 - 0.12, 8.2), (0, -d / 2 - 0.2, 8.2), 1.25, 1.25, o.m('Dark'), 16)
    o.mb.cyl((0, -d / 2 + th + 0.02, 8.2), (0, -d / 2 + th + 0.08, 8.2), 1.25, 1.25, o.m('Window'), 16)
    for k in range(4):
        y = -d / 2 + 4 + k * 5
        for sx in (-1, 1): P['window'](o, sx * w / 2, y, 6.0, (sx, 0), 1.0, 2.6, None); inner_window(o, sx * w / 2, y, 6.0, (sx, 0), 1.0, 2.6, th)
    # pillars along the nave, the apse opened behind the altar
    for k in range(4):
        for sx in (-1, 1): L['column'](o, sx * 3.6, -8 + k * 5, H - 0.2, 0.34, 'Stone', 0.0)
    half_round(o, 0, d / 2, 4.5, 4.5, -2.5, H - 1.5, 'Plaster'); half_round(o, 0, d / 2, 4.1, 4.1, 0, H - 1.5, 'Plaster', inward=True)
    o.mb.cyl((0, d / 2, F0 - 0.1), (0, d / 2, F0 + 0.02), 4.2, 4.2, o.m('Slab'), 24)
    for sx in (-1, 1): o.mb.box((sx * 3.5, d / 2 - th / 2, 3.8), (0.4, th + 0.1, 7.6), o.m('Trim'), uv_scale=2)
    o.mb.box((0, d / 2 - th / 2, 7.75), (7.4, th + 0.1, 0.4), o.m('Trim'), uv_scale=2)
    # bell tower (solid: its door is inside the priest's keeping)
    tx, ty, tw_, th_ = w / 2 + 2.4, -d / 2 + 2.6, 5.0, 24.0
    o.mb.box((tx, ty, th_ / 2), (tw_, tw_, th_), o.m('Plaster'), uv_scale=4)
    o.mb.box((tx, ty, -1.3), (tw_ + 0.3, tw_ + 0.3, 3.4), o.m('Stone'), uv_scale=3)
    for sx in (-1, 1):
        for sy in (-1, 1): o.mb.box((tx + sx * tw_ / 2, ty + sy * tw_ / 2, th_ / 2), (0.45, 0.45, th_), o.m('Trim'), uv_scale=2)
    for f in ((0, -1), (0, 1), (1, 0), (-1, 0)): P['window'](o, tx + f[0] * tw_ / 2, ty + f[1] * tw_ / 2, th_ - 3.0, f, 1.4, 2.6, None)
    o.mb.box((tx, ty, th_ + 0.2), (tw_ + 0.6, tw_ + 0.6, 0.4), o.m('Trim'))
    P['roof'](o, tx, ty, th_ + 0.4, tw_, tw_, 4.5, 0.2, o.m('RoofTile'))
    o.mb.box((tx, ty, th_ + 5.6), (0.15, 0.15, 1.8), o.m('Iron')); o.mb.box((tx, ty, th_ + 6.0), (0.9, 0.15, 0.15), o.m('Iron'))
    o.build(name + '_L0')
    r = obj()
    P['roof'](r, 0, 0, H, w, d, 5.5, 0.5, r.m('RoofTile'), r.m('Plaster'), 'y')
    half_round(r, 0, d / 2, 5.0, 0.01, H - 1.5, H + 1.5, 'RoofTile')
    half_round(r, 0, d / 2, 4.1, 0.01, H - 1.55, H + 1.2, 'Plaster', inward=True)
    r.build(name + '_Roof')
    leaf(name, dw / 2, dh - F0, 'Wood')
    META['buildings'][name] = {'size': [w, d], 'inner': [-ix, -d / 2 + th, ix, d / 2 + 3.6], 'levels': [F0], 'height': H, 'door': [0.0, dw, dh], 'stairs': [], 'type': 'church', 'solid': [[tx - 2.65, ty - 2.65, tx + 2.65, ty + 2.65]],
                              'doors': [{'x': -dw / 2, 'w': dw / 2, 'h': dh, 'dir': 1}, {'x': dw / 2, 'w': dw / 2, 'h': dh, 'dir': -1}]}


def warehouse(name='Warehouse'):
    w, d, H, th = 16, 10, 6.5, 0.4; dw, dh = 3.4, 4.0
    o = obj(); shell(o, w, d, 0, H, 'Plaster', [(0, dw, dh)], th)
    o.mb.box((0, 0, -1.52), (w + 0.25, d + 0.25, 2.96), o.m('Stone'), uv_scale=3.0)
    pierced(o, 'Stone', -w / 2 - 0.03, w / 2 + 0.03, 0.06, -0.04, 2.4, [(0, dw + 0.4, 2.4)], 'x', -d / 2 - 0.03, 3.0)
    pierced(o, 'Stone', -w / 2 - 0.03, w / 2 + 0.03, 0.06, -0.04, 2.4, (), 'x', d / 2 + 0.03, 3.0)
    for s in (-1, 1): pierced(o, 'Stone', -d / 2, d / 2, 0.06, -0.04, 2.4, (), 'y', s * (w / 2 + 0.03), 3.0)
    for sx in (-1, 1):
        for sy in (-1, 1): o.mb.box((sx * w / 2, sy * d / 2, H / 2), (0.35, 0.35, H), o.m('Trim'), uv_scale=2.0)
    o.mb.box((0, 0, F0 - 0.06), (w - th, d - th, 0.12), o.m('Slab'), uv_scale=4.0)
    doorway(o, dw, dh, d, th)
    for x in (-5.5, 5.5): P['window'](o, x, -d / 2, 4.6, (0, -1), 1.2, 1.0, None); inner_window(o, x, -d / 2, 4.6, (0, -1), 1.2, 1.0, th)
    for x in (-4, 4): o.mb.box((x, 0, H / 2), (0.35, 0.35, H), o.m('Wood'), uv_scale=1.5)
    for x in (-4, 0, 4): o.mb.box((x, 0, H - 0.2), (0.3, d - 0.6, 0.35), o.m('Wood'), uv_scale=1.5)
    o.build(name + '_L0')
    r = obj(); P['roof'](r, 0, 0, H, w, d, 3.6, 0.5, r.m('RoofTile'), r.m('Plaster'), 'x'); r.build(name + '_Roof')
    leaf(name, dw / 2, dh - F0, 'Wood')
    META['buildings'][name] = {'size': [w, d], 'inner': [-w / 2 + th, -d / 2 + th, w / 2 - th, d / 2 - th], 'levels': [F0], 'height': H, 'door': [0.0, dw, dh], 'stairs': [], 'type': 'warehouse',
                              'solid': [[-4.2, -0.2, -3.8, 0.2], [3.8, -0.2, 4.2, 0.2]], 'doors': [{'x': -dw / 2, 'w': dw / 2, 'h': dh, 'dir': 1}, {'x': dw / 2, 'w': dw / 2, 'h': dh, 'dir': -1}]}


def square_tower(name='Tower_Square'):
    w, H, th, zc = 7, 11, 1.0, 3.7; dw, dh = 1.2, 2.2
    o = obj(); shell(o, w, w, 0, zc, 'Stone', [(0, dw, dh)], th)
    o.mb.box((0, 0, -1.55), (w, w, 2.9), o.m('Stone'), uv_scale=3)
    o.mb.box((0, 0, F0 - 0.06), (w - th, w - th, 0.12), o.m('Slab'), uv_scale=3.0); doorway(o, dw, dh, w, th, 'Stone')
    o.build(name + '_L0')
    r = obj(); r.mb.box((0, 0, (zc + H) / 2), (w, w, H - zc), r.m('Stone'), uv_scale=3)
    for f in ((0, -1), (0, 1), (1, 0), (-1, 0)):
        for k in range(3):
            along = -w / 2 + 1.2 + k * 2.3
            x = f[0] * (w / 2 + 0.1) + (along if f[0] == 0 else 0); y = f[1] * (w / 2 + 0.1) + (along if f[1] == 0 else 0)
            r.mb.box((x, y, H + 0.55), (1.0 if f[0] == 0 else 0.5, 1.0 if f[1] == 0 else 0.5, 1.1), r.m('Stone'), uv_scale=2)
    r.mb.box((0, 0, H + 0.05), (w - 0.5, w - 0.5, 0.1), r.m('Paving'), uv_scale=3); r.build(name + '_Roof')
    leaf(name, dw, dh - F0, 'Wood'); i = w / 2 - th
    META['buildings'][name] = {'size': [w, w], 'inner': [-i, -i, i, i], 'levels': [F0], 'height': zc, 'door': [0.0, dw, dh], 'stairs': [], 'type': 'tower', 'doors': [{'x': -dw / 2, 'w': dw, 'h': dh, 'dir': 1}]}


def round_tower(name='Tower'):
    seg, zc = 20, 3.8; dw, dh = 1.3, 2.3
    o = obj(); mb = o.mb
    R0 = lambda z: 5.0 - 0.4 * z / 12.5
    off = -math.pi / 2 - math.pi / seg                               # segment 0 faces the front
    def pt(r, i, z): a = off + math.tau * i / seg; return mb.add_v(Vector((r * math.cos(a), r * math.sin(a), z)))
    def seg_wall(i, z0, z1):
        ids = [pt(R0(z0), i, z0), pt(R0(z0), i + 1, z0), pt(R0(z1), i + 1, z1), pt(R0(z1), i, z1)]
        mb.face(ids, [(i * 0.5, z0 / 3), ((i + 1) * 0.5, z0 / 3), ((i + 1) * 0.5, z1 / 3), (i * 0.5, z1 / 3)], o.m('Stone'))
        ids = [pt(3.9, i + 1, z0), pt(3.9, i, z0), pt(3.9, i, z1), pt(3.9, i + 1, z1)]
        mb.face(ids, [(i * 0.4, z0 / 3), ((i + 1) * 0.4, z0 / 3), ((i + 1) * 0.4, z1 / 3), (i * 0.4, z1 / 3)], o.m('Stone'))
    for i in range(1, seg): seg_wall(i, 0.0, zc)
    seg_wall(0, dh, zc)
    mb.lathe((0, 0, 0), [(5.2, -3.0), (5.0, 0.0)], o.m('Stone'), seg, uv_v=1)
    y = -4.45
    for s in (-1, 1): mb.box((s * (dw / 2 + 0.1), y, dh / 2 + 0.06), (0.24, 1.15, dh + 0.12), o.m('Stone'), uv_scale=2)
    mb.box((0, y, dh + 0.1), (dw + 0.44, 1.15, 0.24), o.m('Stone'), uv_scale=2); mb.box((0, y, 0.0), (dw, 1.3, F0 * 2), o.m('Stone'), uv_scale=2)
    mb.cyl((0, 0, -0.1), (0, 0, F0), 4.0, 4.0, o.m('Slab'), seg)
    o.build(name + '_L0')
    r = obj()
    r.mb.lathe((0, 0, 0), [(R0(zc), zc), (4.6, 12.5), (4.6, 13.0)], r.m('Stone'), seg, uv_v=3); r.mb.lathe((0, 0, 0), [(4.9, 13.0), (4.9, 13.6), (0.01, 13.6)], r.m('Stone'), seg)
    r.mb.cyl((0, 0, zc), (0, 0, zc + 0.1), 4.7, 4.7, r.m('Wood'), seg)
    for k in range(12):
        a = k / 12 * math.tau; r.mb.box((math.cos(a) * 4.5, math.sin(a) * 4.5, 14.3), (1.3, 0.8, 1.4), r.m('Stone'), (0, 0, a + math.pi / 2), uv_scale=2)
    for lvl in (4.0, 8.5):
        for k in range(4):
            a = k / 4 * math.tau + lvl; r.mb.box((math.cos(a) * 4.62, math.sin(a) * 4.62, lvl), (0.3, 0.15, 1.4), r.m('Dark'), (0, 0, a + math.pi / 2))
    r.build(name + '_Roof'); leaf(name, dw, dh - F0, 'Wood')
    META['buildings'][name] = {'size': [9.9, 9.9], 'inner': [-2.7, -2.9, 2.7, 2.7], 'levels': [F0], 'height': zc, 'door': [0.0, dw, dh], 'stairs': [], 'type': 'tower', 'round': 3.9, 'doors': [{'x': -dw / 2, 'w': dw, 'h': dh, 'dir': 1}]}


def palace(name='Palace'):
    """The Paço da Ribeira (outside: palace.py): a loggia, the storehouses of Guinea and India behind it; above, a gallery, the great hall and
    the King's chamber; the map room at the top of the tower."""
    import palace as R
    o0, o1, o2, top = obj(), obj(), obj(), obj(); R.outside(o0, o1, o2, top, P['roof'])
    lo, hi, y1 = R.X0 + R.TH, R.X1 - R.TH, R.YB - R.TH; yw = R.YW + 0.4
    flights = [[5.6, y1 - 1.35, 12.1, y1, 1], [-13.5, y1 - 1.35, -7.3, y1, 1]]
    lev = [R.F0, R.Z1, R.Z2]
    def floor(o, k, x0, x1, ya, yb, mat):
        a, c, b, e, _ = flights[k - 1]; z = lev[k]
        for (p, q, r, s) in ((x0, x1, ya, c), (x0, x1, e, yb), (x0, a, c, e), (b, x1, c, e)):
            if q - p > 0.02 and s - r > 0.02: o.mb.box(((p + q) / 2, (r + s) / 2, z - 0.13), (q - p, s - r, 0.26), o.m(mat), uv_scale=3.0)
        ln = b - a; o.mb.box(((a + b) / 2, c, z + 0.95), (ln, 0.1, 0.09), o.m('Wood')); o.mb.box((a, (c + e) / 2, z + 0.95), (0.1, e - c, 0.09), o.m('Wood'))
        for q in range(int(ln / 0.3) + 1): o.mb.cyl((a + q * 0.3, c, z), (a + q * 0.3, c, z + 0.93), 0.035, 0.035, o.m('Wood'), 6)
        for q in range(int((e - c) / 0.3) + 1): o.mb.cyl((a, c + q * 0.3, z), (a, c + q * 0.3, z + 0.93), 0.035, 0.035, o.m('Wood'), 6)
    # ground storey
    R.wall(o0, 'Plaster', R.X0 + R.TH, R.XT, 0.4, 0, R.Z1, 'x', R.YW, 1); R.wall(o0, 'Plaster', yw, y1, 0.4, 0, R.Z1, 'y', R.XT, -1, [(1.5, 1.4, 0, 2.6)])
    for x in (-0.2, 4.4, 9.8): o1.mb.box((x, (yw + flights[0][1]) / 2, R.Z1 - 0.44), (0.3, flights[0][1] - yw, 0.36), o1.m('Wood'), uv_scale=1.5)      # (clear of the stairs)
    for x in (3.0, 9.6): L['column'](o0, x, 1.2, R.Z1 - 0.62, 0.26, 'Stone', 0.0)
    stairs(o0, name, 0, flights[0][0], flights[0][2], 1, flights[0][1], flights[0][3], lev[0], lev[1])
    for x in (-12.6 + k * 4.1 for k in range(7)): inner_window(o0, x, R.YB, 2.7, (0, 1), 1.2, 1.4, R.TH) if not (5.0 < x < 12.6 or -5.6 < x < -4.6) else None
    inner_window(o0, R.X1, 1.6, 2.5, (1, 0), 1.2, 1.4, R.TH)
    for x in (4.9, 8.5, 12.1, -3.2): inner_window(o0, x, R.YW, 2.3, (0, -1), 1.2, 1.4, 0.4)
    inner_window(o0, R.X0, 3.4, 2.8, (-1, 0), 1.0, 1.4, R.TH)
    # first storey: tiles in the hall and gallery, boards in the King's chamber
    floor(o1, 1, R.XT, R.X1 - 0.1, R.YF + 0.1, R.YB - 0.1, 'TileFloor')
    o1.mb.box(((R.X0 + R.XT) / 2, 0, lev[1] - 0.13), (R.XT - R.X0 - 0.1, R.YB - R.YF - 0.2, 0.26), o1.m('Floorboards'), uv_scale=3.0)
    R.wall(o1, 'Plaster', yw, y1, 0.4, R.Z1, R.Z2, 'y', R.XT, -1, [(-1.8, 1.2, R.Z1, R.Z1 + 2.5)])
    stairs(o1, name, 1, flights[1][0], flights[1][2], 1, flights[1][1], flights[1][3], lev[1], lev[2])
    for x in (-12.6 + k * 4.1 for k in range(7)): inner_window(o1, x, R.YB, R.Z1 + 2.4, (0, 1), 1.5, 2.1, R.TH) if not (-13.6 < x < -6.0 or -5.6 < x < -4.6) else None
    inner_window(o1, R.X1, 1.6, R.Z1 + 2.4, (1, 0), 1.5, 2.1, R.TH)
    for x in (-3.0, 5.9, 13.4): inner_window(o1, x, R.YW, R.Z1 + 2.2, (0, -1), 1.4, 2.0, 0.4)
    for y in (-3.7, 3.7): inner_window(o1, R.X0, y, R.Z1 + 2.4, (-1, 0), 1.5, 2.1, R.TH)
    inner_window(o1, -10.2, R.YF, R.Z1 + 2.4, (0, -1), 1.7, 2.3, R.TH)
    # the tower's top room
    floor(o2, 2, R.X0 + 0.1, R.XT - 0.1, R.YF + 0.1, R.YB - 0.1, 'Floorboards')
    for x in (-13.4, -7.0): inner_window(o2, x, R.YF, R.Z2 + 2.3, (0, -1), 1.3, 2.0, R.TH)
    for y in (-3.7, 0, 3.7): inner_window(o2, R.X0, y, R.Z2 + 2.3, (-1, 0), 1.4, 2.0, R.TH)
    inner_window(o2, -7.8, R.YB, R.Z2 + 2.3, (0, 1), 1.3, 2.0, R.TH)
    for k, o in ((1, o1), (2, o2)):                                   # (the floors lie a centimetre over the top of the walls below, not level with it: Stage 2.35)
        for i in {i for q, f in enumerate(o.mb.f) if o.names[o.mb.mat[q]] in ('Floorboards', 'TileFloor') for i in f}:
            if abs(o.mb.v[i].z - lev[k]) < 0.002: o.mb.v[i].z += 0.013
    for k, o in enumerate((o0, o1, o2)): o.build('%s_L%d' % (name, k))
    top.build(name + '_Roof')
    dx, dw, dh = R.DOOR; leaf(name, dw / 2, dh - R.F0, 'Wood')
    META['buildings'][name] = {'size': [R.X1 - R.X0, R.YB - R.YF], 'inner': [lo, yw, hi, y1], 'levels': lev, 'height': R.Z3, 'door': [dx, dw, dh], 'stairs': flights, 'type': 'palace', 'porch': R.YW - R.YF,
                              'inners': [[lo, yw, hi, y1], [lo, R.YF + 0.4, hi, y1], [lo, R.YF + R.TH, R.XT - R.TH, y1]], 'hall_x': R.XT,
                              'doors': [{'x': -dw / 2, 'w': dw / 2, 'h': dh, 'dir': 1}, {'x': dw / 2, 'w': dw / 2, 'h': dh, 'dir': -1}]}


# ============================================================================ furniture
def item(name, kind, w, d, h, draw, col=True):
    """kind: wall (back at y = 0) | free (centred) | rug | hang (on a wall, origin on the wall at floor level) | lamp"""
    o = obj(); draw(o); o.build(name)
    META['furniture'][name] = {'kind': kind, 'w': w, 'd': d, 'h': h, 'solid': bool(col)}

R_ = lambda a: Matrix.Rotation(a, 3, 'Z')
box = lambda o, c, s, m, r=(0, 0, 0), uv=None: o.mb.box(c, s, o.m(m), r, uv_scale=uv)
def cyl(o, a, b, r0, r1, m, n=10): o.mb.cyl(a, b, r0, r1, o.m(m), n)
def blob(o, c, r, m, seed=1, rough=0.15, sub=1): o.mb.blob(c, r, o.m(m), sub, seed, rough)
def lathe(o, c, prof, m, n=12): o.mb.lathe(c, prof, o.m(m), n)
JAR = [(0.001, 0), (0.16, 0.0), (0.27, 0.22), (0.30, 0.42), (0.24, 0.62), (0.13, 0.72), (0.16, 0.80), (0.12, 0.80)]
def jar(o, x, y, z=0.0, s=1.0, m='Clay'): lathe(o, (x, y, z), [(r * s, h * s) for r, h in JAR], m)
def bowl(o, x, y, z, r=0.12, m='Clay'): lathe(o, (x, y, z), [(0.04, 0), (r, 0.06), (r * 0.9, 0.06), (0.03, 0.02)], m, 10)
def loaf(o, x, y, z, k=0): blob(o, (x, y, z + 0.05), (0.13, 0.10, 0.06), 'Bread', k, 0.08)
def candle(o, x, y, z, lit=True):
    cyl(o, (x, y, z), (x, y, z + 0.03), 0.06, 0.05, 'Copper', 8); cyl(o, (x, y, z + 0.03), (x, y, z + 0.17), 0.018, 0.018, 'Linen', 6)
    if lit: blob(o, (x, y, z + 0.2), (0.014, 0.014, 0.03), 'Fire', 1, 0.0, 0)
def fish(o, x, y, z, a=0.0, k=0):
    blob(o, (x, y, z), (0.16, 0.045, 0.03), 'Fish', k, 0.05); v = R_(a) @ Vector((0.19, 0, 0)); box(o, (x + v.x, y + v.y, z), (0.07, 0.07, 0.012), 'Fish', (0, 0, a + 0.78))
def basket(o, x, y, z=0.0, r=0.24, h=0.26): lathe(o, (x, y, z), [(0.001, 0.01), (r * 0.8, 0.0), (r, h), (r * 0.92, h), (r * 0.72, 0.04)], 'Straw', 14)
def back(fn): return fn


def furniture():
    zb = 0.0
    def table_set(o, w=1.6, d=0.85):
        L['table'](o, 0, 0, w, d, 0.76, 0, zb)
        bowl(o, -0.4, 0.1, 0.80); bowl(o, 0.35, -0.12, 0.80); loaf(o, 0.0, 0.12, 0.80, 3); candle(o, 0.12, -0.08, 0.80); jar(o, 0.55, 0.2, 0.80, 0.3)
    item('table', 'free', 1.7, 0.9, 0.8, table_set)
    item('table_long', 'free', 2.7, 0.95, 0.8, lambda o: (L['table'](o, 0, 0, 2.6, 0.9, 0.76, 0, zb), [cyl(o, (-0.9 + k * 0.6, 0.18 * (-1) ** k, 0.8), (-0.9 + k * 0.6, 0.18 * (-1) ** k, 0.94), 0.05, 0.045, 'Wood', 8) for k in range(4)], candle(o, 0.1, 0.0, 0.80), jar(o, 1.0, 0.1, 0.80, 0.34)))
    item('table_side', 'wall', 1.0, 0.5, 0.8, lambda o: (L['table'](o, 0, -0.26, 1.0, 0.5, 0.76, 0, zb), jar(o, -0.3, -0.26, 0.8, 0.36), bowl(o, 0.15, -0.3, 0.8, 0.15), candle(o, 0.38, -0.2, 0.8, False)))
    item('bench', 'free', 1.5, 0.35, 0.47, lambda o: L['bench'](o, 0, 0, 1.5, 0, zb))
    item('bench_wall', 'wall', 1.6, 0.4, 0.9, lambda o: (L['bench'](o, 0, -0.2, 1.6, 0, zb), box(o, (0, -0.03, 0.78), (1.6, 0.05, 0.24), 'Wood'), [box(o, (s * 0.72, -0.03, 0.55), (0.06, 0.05, 0.7), 'Wood') for s in (-1, 1)]))
    item('stool', 'free', 0.36, 0.36, 0.45, lambda o: (cyl(o, (0, 0, 0.41), (0, 0, 0.45), 0.18, 0.18, 'Wood', 10), [cyl(o, (0.13 * math.cos(a), 0.13 * math.sin(a), 0), (0.08 * math.cos(a), 0.08 * math.sin(a), 0.42), 0.02, 0.02, 'Wood', 5) for a in (0.3, 2.4, 4.5)]))
    def chair(o):
        box(o, (0, -0.25, 0.44), (0.46, 0.44, 0.05), 'Leather'); box(o, (0, -0.03, 0.9), (0.46, 0.04, 0.3), 'Leather')
        for sx in (-1, 1):
            box(o, (sx * 0.22, -0.03, 0.55), (0.05, 0.05, 1.1), 'Wood'); box(o, (sx * 0.22, -0.46, 0.33), (0.05, 0.05, 0.66), 'Wood'); box(o, (sx * 0.22, -0.25, 0.67), (0.05, 0.48, 0.04), 'Wood')
    item('chair', 'wall', 0.52, 0.55, 1.1, chair)
    for nm, w, bl in (('bed', 1.0, 'AwningBlue'), ('bed_red', 1.0, 'Red'), ('bed_wool', 1.0, 'Wool')):
        item(nm, 'wall', w, 2.1, 0.9, lambda o, bl=bl: L['bed'](o, 0, -1.06, 0.0, zb, bl))
    def bed_double(o):
        box(o, (0, -1.06, 0.24), (1.55, 2.1, 0.48), 'Wood', uv=1.5); box(o, (0, -1.06, 0.54), (1.45, 2.0, 0.16), 'Linen'); box(o, (0, -1.4, 0.64), (1.5, 1.3, 0.06), 'Cloth')
        for s in (-1, 1): box(o, (s * 0.36, -0.32, 0.67), (0.6, 0.34, 0.13), 'Linen')
        for sx in (-1, 1):
            for y in (-0.05, -2.08): cyl(o, (sx * 0.74, y, 0), (sx * 0.74, y, 2.05), 0.045, 0.035, 'Wood', 8)
        box(o, (0, -1.06, 2.05), (1.56, 2.1, 0.05), 'Wood'); box(o, (0, -1.06, 1.93), (1.6, 2.14, 0.2), 'Cloth'); box(o, (0, -0.03, 1.25), (1.5, 0.03, 1.4), 'Cloth')
    item('bed_double', 'wall', 1.6, 2.15, 2.1, bed_double)
    def cradle(o):
        box(o, (0, 0, 0.22), (0.42, 0.8, 0.04), 'Wood')
        for s in (-1, 1): box(o, (s * 0.22, 0, 0.36), (0.03, 0.82, 0.3), 'Wood', (0, s * 0.18, 0)); box(o, (0, s * 0.4, 0.38), (0.46, 0.03, 0.36), 'Wood'); o.mb.torus((0, s * 0.34, 0.62), 0.6, 0.02, o.m('Wood'), 10, 4, arc=1.0, rot=(math.pi / 2, 1.07, 0)) if False else box(o, (0, s * 0.34, 0.06), (0.62, 0.05, 0.06), 'Wood')
        box(o, (0, 0.02, 0.32), (0.38, 0.7, 0.1), 'Linen'); box(o, (0, -0.1, 0.39), (0.39, 0.46, 0.05), 'Blue')
    item('cradle', 'free', 0.65, 0.85, 0.55, cradle)
    item('chest', 'wall', 1.05, 0.6, 0.66, lambda o: L['chest'](o, 0, -0.31, 0, zb))
    def cupboard(o):
        box(o, (0, -0.24, 0.95), (1.1, 0.46, 1.9), 'Wood', uv=1.2); box(o, (0, -0.24, 1.94), (1.22, 0.54, 0.09), 'Wood')
        for s in (-1, 1): box(o, (s * 0.27, -0.48, 0.98), (0.48, 0.03, 1.6), 'Door'); cyl(o, (s * 0.07, -0.5, 1.0), (s * 0.07, -0.54, 1.0), 0.025, 0.025, 'Iron', 6)
        jar(o, -0.3, -0.24, 1.98, 0.4); jar(o, 0.2, -0.24, 1.98, 0.32, 'Copper')
    item('cupboard', 'wall', 1.2, 0.55, 2.3, cupboard)
    def shelf(o, goods):
        for z in (0.45, 1.05, 1.6): box(o, (0, -0.17, z), (1.3, 0.32, 0.04), 'Wood')
        for s in (-1, 1): box(o, (s * 0.65, -0.17, 0.9), (0.05, 0.32, 1.8), 'Wood')
        for z in (0.47, 1.07, 1.62):
            for k in range(5):
                x = -0.5 + k * 0.25; q = int(z * 10 + k * 3) % 5
                if goods == 'pots': (jar(o, x, -0.17, z, 0.3 + 0.04 * (q % 3)) if q % 2 else bowl(o, x, -0.17, z, 0.11, 'Clay' if q else 'Copper'))
                elif goods == 'cloth': box(o, (x, -0.17, z + 0.09), (0.22, 0.26, 0.16), ['Red', 'Blue', 'Linen', 'Wool', 'Paint'][q])
                elif goods == 'books': [box(o, (x - 0.08 + j * 0.055, -0.17, z + 0.12), (0.045, 0.2, 0.22 + 0.03 * ((j + q) % 3)), ['Leather', 'Red', 'Leather', 'Blue'][(j + q) % 4]) for j in range(4)]
                elif goods == 'bread': loaf(o, x, -0.17, z, q)
                elif goods == 'chandler': (cyl(o, (x, -0.17, z), (x, -0.17, z + 0.2), 0.07, 0.07, ['Copper', 'Paint', 'Linen', 'Iron', 'Glass'][q], 8) if q % 2 else o.mb.torus((x, -0.17, z + 0.05), 0.09, 0.03, o.m('Net'), 12, 5))
    for g in ('pots', 'cloth', 'books', 'bread', 'chandler'): item('shelf_' + g, 'wall', 1.35, 0.36, 1.85, lambda o, g=g: shelf(o, g))
    def hearth(o):
        L['hearth'](o, 0, 0, math.pi, zb)                               # (its +Y looks into the room: turned to face -Y)
        cyl(o, (0, -0.35, 0.95), (0, -0.35, 0.6), 0.012, 0.012, 'Iron', 5); lathe(o, (0, -0.35, 0.36), [(0.001, 0), (0.16, 0.03), (0.2, 0.16), (0.16, 0.26), (0.14, 0.26)], 'Iron', 12)
        jar(o, 0.75, -0.42, 1.34, 0.32); candle(o, -0.7, -0.42, 1.33, False)
    item('hearth', 'wall', 1.95, 0.75, 2.7, hearth)
    item('barrel', 'free', 0.72, 0.72, 0.86, lambda o: L['barrel'](o, 0, 0, zb))
    item('barrels', 'wall', 1.5, 0.75, 1.5, lambda o: [L['barrel'](o, x, -0.38, z, 0.98) for x, z in ((-0.38, 0), (0.38, 0))] + [L['barrel'](o, 0, -0.38, 0.84, 0.7)])
    def casks(o):
        box(o, (0, -0.42, 0.18), (2.1, 0.7, 0.36), 'Wood')
        for x in (-0.68, 0, 0.68):
            o.mb.lathe((x, 0.0, 0.68), [(0.001, 0)] + [((0.27 + 0.05 * math.sin(i / 8 * math.pi)), i / 8 * 0.8) for i in range(9)] + [(0.001, 0.8)], o.m('Wood'), 12, rot=(math.pi / 2, 0, 0))
            for y in (-0.12, -0.68): o.mb.torus((x, y, 0.68), 0.30, 0.016, o.m('Iron'), 14, 4, rot=(math.pi / 2, 0, 0))
            cyl(o, (x, -0.8, 0.55), (x, -0.9, 0.52), 0.02, 0.015, 'Copper', 6)
    item('casks', 'wall', 2.1, 0.95, 1.05, casks)
    item('crate', 'free', 0.72, 0.72, 0.7, lambda o: (L['crate'](o, 0, 0, 0, 0.7, 0, zb), [box(o, (0, s * 0.352, 0.35), (0.7, 0.02, 0.08), 'Door') for s in (-1, 1)]))
    item('crates', 'wall', 1.6, 0.8, 1.4, lambda o: (L['crate'](o, -0.4, -0.4, 0, 0.72, 0.05, zb), L['crate'](o, 0.4, -0.4, 0, 0.72, -0.06, zb), L['crate'](o, -0.05, -0.38, 0.72, 0.62, 0.2, zb)))
    item('sacks', 'wall', 1.3, 0.8, 0.8, lambda o: (L['sack'](o, -0.38, -0.36, zb, 1), L['sack'](o, 0.2, -0.32, zb, 2), L['sack'](o, -0.08, -0.4, 0.34, 3), L['sack'](o, 0.48, -0.5, zb, 5)))
    item('jars', 'wall', 1.3, 0.7, 1.0, lambda o: (jar(o, -0.36, -0.34, 0, 1.15), jar(o, 0.25, -0.32, 0, 1.0), jar(o, 0.0, -0.55, 0, 0.55), bowl(o, 0.5, -0.5, 0, 0.16)))
    item('talha', 'wall', 0.95, 0.95, 1.6, lambda o: (lathe(o, (0, -0.48, 0), [(0.001, 0), (0.2, 0), (0.42, 0.45), (0.45, 0.85), (0.3, 1.3), (0.2, 1.42), (0.24, 1.52), (0.18, 1.52)], 'Clay', 16), cyl(o, (0, -0.48, 1.52), (0, -0.48, 1.56), 0.25, 0.25, 'Wood', 12)))
    item('basket_bread', 'free', 0.55, 0.55, 0.4, lambda o: (basket(o, 0, 0), [loaf(o, 0.1 * math.cos(a), 0.1 * math.sin(a), 0.2, k) for k, a in enumerate((0, 2.1, 4.2))]))
    item('basket_fish', 'free', 0.55, 0.55, 0.35, lambda o: (basket(o, 0, 0), [fish(o, 0.0, -0.1 + k * 0.07, 0.26, 0.0, k) for k in range(4)]))
    item('basket_fruit', 'free', 0.55, 0.55, 0.4, lambda o: (basket(o, 0, 0), [blob(o, (0.13 * math.cos(a * 1.9), 0.13 * math.sin(a * 1.9), 0.25 + 0.03 * (a % 2)), (0.06, 0.06, 0.06), ['Produce1', 'Produce4', 'Produce1'][a % 3], a, 0.05, 1) for a in range(8)]))
    item('basket_wool', 'free', 0.6, 0.6, 0.45, lambda o: (basket(o, 0, 0, 0, 0.28), [blob(o, (0.12 * math.cos(a * 2), 0.12 * math.sin(a * 2), 0.27), (0.13, 0.13, 0.1), ['Linen', 'Wool', 'Red'][a % 3], a, 0.2) for a in range(4)]))
    item('washstand', 'wall', 0.7, 0.5, 1.0, lambda o: (L['table'](o, 0, -0.26, 0.66, 0.46, 0.76, 0, zb), lathe(o, (0, -0.26, 0.8), [(0.06, 0), (0.2, 0.1), (0.21, 0.12), (0.17, 0.1), (0.04, 0.02)], 'Copper', 14), jar(o, 0.24, -0.12, 0.8, 0.34), box(o, (-0.36, -0.26, 0.6), (0.02, 0.26, 0.34), 'Linen')))
    def loom(o):
        for sx in (-1, 1):
            for y in (-0.15, -1.25): box(o, (sx * 0.7, y, 0.9), (0.1, 0.1, 1.8), 'Wood')
            box(o, (sx * 0.7, -0.7, 0.55), (0.08, 1.2, 0.1), 'Wood'); box(o, (sx * 0.7, -0.7, 1.75), (0.08, 1.2, 0.1), 'Wood')
        for y, z in ((-0.15, 1.0), (-1.25, 0.9), (-0.7, 1.78)): cyl(o, (-0.7, y, z), (0.7, y, z), 0.07, 0.07, 'Wood', 8)
        box(o, (0, -0.42, 0.99), (1.15, 0.55, 0.01), 'Linen', (0.1, 0, 0)); box(o, (0, -1.0, 0.95), (1.15, 0.5, 0.015), 'Red', (0.1, 0, 0)); box(o, (0, -0.72, 1.12), (1.25, 0.05, 0.3), 'Wood'); box(o, (0, -1.62, 0.45), (1.1, 0.26, 0.05), 'Wood')
        for s in (-1, 1): box(o, (s * 0.5, -1.62, 0.22), (0.06, 0.24, 0.44), 'Wood')
    item('loom', 'wall', 1.55, 1.8, 1.85, loom)
    def wheel(o):
        o.mb.torus((0.0, 0, 0.75), 0.42, 0.025, o.m('Wood'), 22, 5, rot=(math.pi / 2, 0, 0))
        for k in range(6): a = k * math.pi / 6; box(o, (0, 0, 0.75), (0.82, 0.015, 0.02), 'Wood', (0, a, 0))
        box(o, (0.2, 0, 0.32), (1.1, 0.12, 0.05), 'Wood', (0, 0.12, 0))
        for x, y in ((-0.25, 0.14), (-0.25, -0.14), (0.68, 0.0)): cyl(o, (x, y, 0), (x * 0.95, y * 0.6, 0.34), 0.022, 0.022, 'Wood', 5)
        box(o, (0, 0.07, 0.55), (0.05, 0.03, 0.5), 'Wood'); cyl(o, (0.66, 0, 0.3), (0.66, 0, 1.0), 0.02, 0.02, 'Wood', 5); blob(o, (0.66, 0, 1.05), (0.09, 0.09, 0.16), 'Linen', 3, 0.2)
    item('spinner', 'free', 1.3, 0.5, 1.25, wheel)
    def cooper(o):
        L['barrel'](o, -0.75, -0.45, zb, 0.95)
        for k in range(9): a = k / 9 * math.tau; box(o, (0.35 + 0.3 * math.cos(a), -0.5 + 0.3 * math.sin(a), 0.42), (0.13, 0.03, 0.84), 'Wood', (0, 0, a + math.pi / 2))
        o.mb.torus((0.35, -0.5, 0.2), 0.33, 0.018, o.m('Iron'), 16, 4)
        for k in range(5): box(o, (0.95, -0.12 - k * 0.05, 0.5), (0.12, 0.03, 1.0), 'Wood', (0.12, 0, 0))
        for k in range(3): o.mb.torus((-0.2, -0.04, 1.25 + k * 0.03), 0.3, 0.014, o.m('Iron'), 16, 4, rot=(math.pi / 2, 0, 0))
    item('cooper', 'wall', 2.2, 1.0, 1.6, cooper)
    def cobbler(o):
        L['table'](o, 0, -0.36, 1.4, 0.7, 0.7, 0, zb)
        for k in range(5): x = -0.5 + k * 0.25; box(o, (x, -0.4, 0.78), (0.09, 0.24, 0.07), 'Leather'); box(o, (x, -0.31, 0.84), (0.08, 0.08, 0.12), 'Leather')
        box(o, (0.1, -0.06, 1.4), (1.3, 0.03, 0.06), 'Wood'); [box(o, (-0.4 + k * 0.26, -0.08, 1.2), (0.2, 0.02, 0.36), ['Leather', 'Wool', 'Leather', 'Red'][k]) for k in range(4)]
    item('cobbler', 'wall', 1.5, 0.75, 1.5, cobbler)
    def smith(o):
        box(o, (-0.6, -0.5, 0.42), (1.2, 0.95, 0.84), 'Stone', uv=1.5); blob(o, (-0.6, -0.5, 0.86), (0.36, 0.28, 0.1), 'Dark', 4, 0.3); blob(o, (-0.6, -0.5, 0.92), (0.2, 0.16, 0.08), 'Fire', 5, 0.3)
        box(o, (-0.6, -0.25, 2.1), (1.2, 0.5, 0.9), 'Plaster', uv=2); cyl(o, (0.65, -0.75, 0), (0.65, -0.75, 0.5), 0.24, 0.22, 'Wood', 10)
        box(o, (0.65, -0.75, 0.6), (0.42, 0.16, 0.16), 'Iron'); cyl(o, (0.86, -0.75, 0.64), (1.06, -0.75, 0.66), 0.07, 0.01, 'Iron', 8); box(o, (0.65, -0.75, 0.52), (0.26, 0.2, 0.06), 'Iron')
        for k in range(4): box(o, (0.3 + k * 0.2, -0.04, 1.4), (0.03, 0.03, 0.5), 'Iron'); 
        box(o, (0.6, -0.03, 1.68), (0.9, 0.04, 0.06), 'Wood')
    item('forge', 'wall', 2.2, 1.1, 2.6, smith)
    def oven(o):
        o.mb.lathe((0, -0.75, 0.0), [(0.82, 0), (0.82, 0.8), (0.76, 1.15), (0.5, 1.5), (0.01, 1.62)], o.m('Plaster'), 18, uv_v=1.5)
        box(o, (0, -1.5, 0.95), (0.5, 0.16, 0.4), 'Dark'); box(o, (0, -1.52, 0.72), (0.8, 0.28, 0.07), 'Stone'); blob(o, (0, -1.45, 0.84), (0.16, 0.06, 0.07), 'Fire', 2, 0.3)
        box(o, (0.72, -1.4, 1.0), (0.05, 0.05, 2.0), 'Wood', (0.12, 0.0, 0)); box(o, (0.72, -1.52, 0.1), (0.3, 0.04, 0.4), 'Wood', (0.12, 0, 0))
    item('oven', 'wall', 1.7, 1.75, 1.65, oven)
    def counter(o, top):
        L['counter'](o, -0.95, -0.55, 0.95, 0.0, 1.0, zb)
        if top == 'tavern': [cyl(o, (-0.7 + k * 0.22, -0.3, 1.08), (-0.7 + k * 0.22, -0.3, 1.22), 0.05, 0.045, 'Wood', 8) for k in range(5)]; jar(o, 0.6, -0.25, 1.08, 0.42)
        if top == 'scales':
            cyl(o, (0, -0.28, 1.08), (0, -0.28, 1.5), 0.02, 0.02, 'Gold', 6); box(o, (0, -0.28, 1.5), (0.56, 0.02, 0.03), 'Gold')
            for s in (-1, 1): cyl(o, (s * 0.26, -0.28, 1.5), (s * 0.26, -0.28, 1.24), 0.004, 0.004, 'Gold', 4); bowl(o, s * 0.26, -0.28, 1.19, 0.09, 'Gold')
            [cyl(o, (0.5 + (k % 3) * 0.1, -0.2 - (k // 3) * 0.1, 1.08), (0.5 + (k % 3) * 0.1, -0.2 - (k // 3) * 0.1, 1.1 + 0.02 * k), 0.035, 0.035, 'Gold', 8) for k in range(6)]; box(o, (-0.6, -0.28, 1.1), (0.34, 0.26, 0.05), 'Leather')
        if top == 'charts':
            [cyl(o, (-0.7 + k * 0.12, -0.45, 1.12), (-0.7 + k * 0.12, -0.05, 1.12), 0.04, 0.04, 'Linen', 8) for k in range(4)]; o.mb.torus((0.2, -0.28, 1.25), 0.13, 0.02, o.m('Gold'), 16, 5, rot=(math.pi / 2 - 0.4, 0, 0)); box(o, (0.62, -0.28, 1.13), (0.22, 0.22, 0.1), 'Wood')
        if top == 'goods': [box(o, (-0.6 + k * 0.4, -0.28, 1.13), (0.3, 0.3, 0.1), ['Red', 'Blue', 'Linen', 'Paint'][k]) for k in range(4)]
    for g in ('tavern', 'scales', 'charts', 'goods'): item('counter_' + g, 'free', 2.0, 0.65, 1.3, lambda o, g=g: [counter(o, g)] and None)
    def desk(o):
        L['table'](o, 0, -0.4, 1.5, 0.75, 0.76, 0, zb); box(o, (-0.3, -0.42, 0.83), (0.4, 0.3, 0.06), 'Leather'); box(o, (0.1, -0.42, 0.82), (0.34, 0.26, 0.02), 'Linen'); box(o, (0.5, -0.3, 0.86), (0.16, 0.24, 0.12), 'Red')
        cyl(o, (0.32, -0.2, 0.8), (0.32, -0.2, 0.86), 0.03, 0.03, 'Dark', 8); candle(o, 0.62, -0.6, 0.8)
    item('desk', 'wall', 1.6, 0.85, 1.0, desk)
    item('globe', 'free', 0.7, 0.7, 1.2, lambda o: (cyl(o, (0, 0, 0), (0, 0, 0.6), 0.2, 0.05, 'Wood', 10), blob(o, (0, 0, 0.88), (0.28, 0.28, 0.28), 'Paint', 1, 0.0, 2), o.mb.torus((0, 0, 0.88), 0.32, 0.015, o.m('Gold'), 20, 4, rot=(0.4, 0, 0))))
    def arms(o):
        box(o, (0, -0.06, 1.1), (1.5, 0.08, 0.08), 'Wood'); box(o, (0, -0.06, 0.25), (1.5, 0.16, 0.08), 'Wood')
        for k in range(5): x = -0.6 + k * 0.3; cyl(o, (x, -0.14, 0.02), (x, -0.08, 2.2), 0.018, 0.018, 'Wood', 5); (o.mb.cyl((x, -0.08, 2.2), (x, -0.08, 2.45), 0.035, 0.001, o.m('Iron'), 6))
        for s in (-1, 1): cyl(o, (s * 0.35, -0.12, 1.55), (s * 0.35, -0.18, 1.55), 0.26, 0.2, 'Red' if s > 0 else 'Blue', 16)
    item('arms', 'wall', 1.6, 0.3, 2.5, arms)
    item('gun', 'free', 0.9, 1.9, 0.9, lambda o: (o.mb.lathe((0, 0.85, 0.62), [(0.001, 0), (0.17, 0.02), (0.15, 0.6), (0.11, 1.5), (0.13, 1.6), (0.06, 1.6)], o.m('Copper'), 14, rot=(math.pi / 2, 0, 0)), box(o, (0, 0.2, 0.36), (0.36, 1.3, 0.24), 'Wood'), [o.mb.cyl((s * 0.22, y, 0.2), (s * 0.3, y, 0.2), 0.2, 0.2, o.m('Wood'), 14) for s in (-1, 1) for y in (-0.25, 0.65)]))
    item('rug', 'rug', 1.8, 1.2, 0.03, lambda o: (box(o, (0, 0, 0.015), (1.8, 1.2, 0.02), 'Red'), box(o, (0, 0, 0.027), (1.5, 0.9, 0.006), 'Paint'), box(o, (0, 0, 0.032), (1.3, 0.7, 0.006), 'Blue')), False)
    item('mat', 'rug', 1.5, 1.0, 0.03, lambda o: box(o, (0, 0, 0.012), (1.5, 1.0, 0.02), 'Straw'), False)
    # on the walls
    item('crucifix', 'hang', 0.4, 0.06, 2.2, lambda o: (box(o, (0, -0.03, 1.8), (0.05, 0.03, 0.6), 'Wood'), box(o, (0, -0.03, 1.92), (0.34, 0.03, 0.05), 'Wood'), blob(o, (0, -0.06, 1.82), (0.035, 0.02, 0.16), 'Paint', 1, 0.05)), False)
    def saint(o):
        box(o, (0, -0.02, 1.75), (0.5, 0.03, 0.66), 'Gold'); box(o, (0, -0.04, 1.75), (0.42, 0.02, 0.58), 'Blue'); blob(o, (0, -0.055, 1.86), (0.07, 0.01, 0.08), 'Bread', 1, 0.0); o.mb.torus((0, -0.052, 1.86), 0.1, 0.008, o.m('Gold'), 14, 4, rot=(math.pi / 2, 0, 0)); blob(o, (0, -0.052, 1.62), (0.13, 0.01, 0.17), 'Red', 2, 0.0)
        box(o, (0, -0.08, 1.38), (0.4, 0.14, 0.03), 'Wood'); candle(o, 0, -0.09, 1.4)
    item('saint', 'hang', 0.5, 0.15, 2.1, saint, False)
    item('herbs', 'hang', 1.2, 0.15, 2.4, lambda o: (box(o, (0, -0.05, 2.2), (1.2, 0.04, 0.04), 'Wood'), [blob(o, (-0.5 + k * 0.2, -0.08, 2.0 - 0.03 * (k % 2)), (0.05, 0.05, 0.16), ['Leaves', 'Straw', 'Leaves', 'Produce1', 'Leaves', 'Produce3'][k], k, 0.3) for k in range(6)]), False)
    item('hams', 'hang', 1.0, 0.2, 2.4, lambda o: (box(o, (0, -0.08, 2.25), (1.0, 0.05, 0.05), 'Wood'), [(cyl(o, (-0.35 + k * 0.35, -0.1, 2.25), (-0.35 + k * 0.35, -0.1, 2.1), 0.008, 0.008, 'Net', 4), blob(o, (-0.35 + k * 0.35, -0.1, 1.95), (0.09, 0.07, 0.18), 'Ham', k, 0.1)) for k in range(3)]), False)
    def net(o):
        for k in range(9): box(o, (-0.6 + k * 0.15, -0.03, 1.55), (0.012, 0.012, 1.3), 'Net', (0, 0.12 * (-1) ** k, 0))
        for k in range(8): box(o, (0, -0.035, 1.0 + k * 0.16), (1.3 - 0.05 * k, 0.012, 0.012), 'Net', (0, 0.03 * (-1) ** k, 0))
        for k in range(5): blob(o, (-0.5 + k * 0.25, -0.06, 0.95), (0.05, 0.04, 0.05), 'Straw', k, 0.05)
    item('net', 'hang', 1.4, 0.12, 2.3, net, False)
    item('oars', 'wall', 0.7, 0.3, 2.6, lambda o: [(cyl(o, (x, -0.24, 0.0), (x * 0.7, -0.05, 2.3), 0.025, 0.02, 'Wood', 6), box(o, (x, -0.22, 0.3), (0.14, 0.02, 0.6), 'Wood', (0.08, 0, 0))) for x in (-0.2, 0.05, 0.28)])
    item('hanging', 'hang', 1.6, 0.05, 2.5, lambda o: (box(o, (0, -0.03, 2.35), (1.7, 0.05, 0.05), 'Wood'), box(o, (0, -0.025, 1.55), (1.6, 0.02, 1.55), 'Cloth'), box(o, (0, -0.037, 1.55), (1.3, 0.01, 1.25), 'Paint'), box(o, (0, -0.043, 1.55), (1.1, 0.01, 1.05), 'Red')), False)
    item('arms_royal', 'hang', 1.4, 0.1, 3.0, lambda o: (box(o, (0, -0.03, 2.0), (1.4, 0.03, 1.7), 'Linen'), box(o, (0, -0.05, 2.0), (0.9, 0.02, 1.1), 'Red'), box(o, (0, -0.065, 2.0), (0.56, 0.02, 0.74), 'Linen'), [box(o, (dx * 0.16, -0.08, 2.0 + dz * 0.2), (0.12, 0.015, 0.15), 'Blue') for dx, dz in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))]), False)
    # Stage 1.86: the tavern's request board -- planks in a frame under a little roof, with papers nailed to it at all angles
    def board(o):
        for q in range(5): box(o, (-0.6 + q * 0.3, -0.03, 1.45), (0.29, 0.035, 1.05), 'Wood')
        for x in (-0.79, 0.79): box(o, (x, -0.05, 1.45), (0.09, 0.08, 1.2), 'Wood')
        for z in (0.9, 2.0): box(o, (0, -0.05, z), (1.66, 0.08, 0.09), 'Wood')
        box(o, (0, -0.10, 2.10), (1.86, 0.22, 0.05), 'Wood')
        for q, (x, z, w, h, t) in enumerate(((-0.55, 1.68, .26, .34, .04), (-0.18, 1.72, .30, .24, -.05), (0.24, 1.64, .24, .36, .03), (0.58, 1.70, .22, .28, -.06), (-0.48, 1.22, .30, .28, -.03), (-0.06, 1.24, .24, .34, .05), (0.36, 1.18, .32, .30, -.04))):
            box(o, (x + t * .2, -0.053 - .002 * (q % 3), z), (w, 0.006, h), 'Linen'); box(o, (x, -0.060, z + h * .42), (0.022, 0.02, 0.022), 'Iron')
            for l in range(int(h / .055) - 2): box(o, (x - w * .04 * (l % 2), -0.058, z + h * .28 - l * .05), (w * (.72 - .16 * (l % 3 == 2)), 0.003, 0.010), 'Wood')
            if q in (1, 4, 6): blob(o, (x + w * .3, -0.062, z - h * .36), (0.022, 0.008, 0.022), 'Red', q, 0.05)
    item('request_board', 'hang', 1.9, 0.22, 2.15, board, False)
    item('lantern', 'hang', 0.25, 0.3, 2.3, lambda o: (box(o, (0, -0.12, 2.2), (0.03, 0.26, 0.03), 'Iron'), box(o, (0, -0.24, 2.0), (0.14, 0.14, 0.22), 'Glass'), box(o, (0, -0.24, 2.13), (0.18, 0.18, 0.04), 'Iron')), False)
    # church
    def altar(o):
        box(o, (0, -0.2, 0.09), (4.4, 2.6, 0.18), 'Stone', uv=2); box(o, (0, 0.2, 0.68), (2.6, 0.9, 1.0), 'Stone', uv=2); box(o, (0, 0.2, 1.2), (2.7, 1.0, 0.05), 'Linen'); box(o, (0, -0.28, 0.8), (1.5, 0.02, 0.8), 'Cloth')
        for s in (-1, 1): [candle(o, s * (0.6 + 0.3 * k), 0.3, 1.23) for k in range(2)]
        box(o, (0, 0.4, 1.75), (0.07, 0.05, 1.05), 'Gold'); box(o, (0, 0.4, 1.95), (0.55, 0.05, 0.07), 'Gold')
        box(o, (0, 1.2, 2.9), (3.2, 0.15, 3.6), 'Wood'); [box(o, (dx * 1.0, 1.1, 2.0 + dz * 1.65), (0.86, 0.05, 1.45), m) for (dx, dz, m) in ((-1, 0, 'Blue'), (0, 0, 'Red'), (1, 0, 'Blue'), (-1, 1, 'Red'), (0, 1, 'Paint'), (1, 1, 'Red'))]
        [box(o, (x, 1.08, 2.85), (0.1, 0.08, 3.5), 'Gold') for x in (-1.5, -0.5, 0.5, 1.5)]; [box(o, (0, 1.08, z), (3.1, 0.08, 0.1), 'Gold') for z in (1.2, 2.85, 4.55)]
    item('altar', 'free', 4.4, 2.8, 4.7, altar)
    item('pew', 'free', 2.6, 0.55, 0.95, lambda o: (box(o, (0, -0.05, 0.45), (2.6, 0.4, 0.05), 'Wood', uv=1.5), box(o, (0, -0.25, 0.72), (2.6, 0.05, 0.5), 'Wood', uv=1.5), [box(o, (s * 1.27, -0.05, 0.45), (0.06, 0.48, 0.9), 'Wood') for s in (-1, 1)]))
    item('font', 'free', 0.9, 0.9, 1.1, lambda o: (lathe(o, (0, 0, 0), [(0.35, 0), (0.3, 0.12), (0.13, 0.2), (0.12, 0.65), (0.4, 0.85), (0.44, 1.05), (0.36, 1.05), (0.3, 0.95), (0.01, 0.9)], 'Stone', 16), cyl(o, (0, 0, 0.97), (0, 0, 0.98), 0.33, 0.33, 'Water', 16)))
    item('pulpit', 'free', 1.4, 1.4, 2.6, lambda o: (cyl(o, (0, 0, 0), (0, 0, 1.2), 0.25, 0.2, 'Stone', 10), lathe(o, (0, 0, 1.2), [(0.2, 0), (0.62, 0.25), (0.65, 1.2), (0.58, 1.2), (0.55, 0.3), (0.01, 0.28)], 'Wood', 8)))
    item('candle_stand', 'free', 0.6, 0.6, 1.6, lambda o: (cyl(o, (0, 0, 0), (0, 0, 0.05), 0.22, 0.2, 'Iron', 10), cyl(o, (0, 0, 0.05), (0, 0, 1.3), 0.025, 0.025, 'Iron', 6), cyl(o, (0, 0, 1.3), (0, 0, 1.33), 0.28, 0.28, 'Iron', 12), [candle(o, 0.18 * math.cos(a), 0.18 * math.sin(a), 1.33) for a in (0, 1.57, 3.14, 4.71)]))
    item('chandelier', 'lamp', 1.5, 1.5, 0.3, lambda o: L['chandelier'](o, 0, 0, 0), False)
    # the palace (Stage 1.79)
    def throne(o):
        box(o, (0, -1.1, 0.08), (3.2, 2.2, 0.16), 'Stone', uv=2); box(o, (0, -0.9, 0.24), (2.5, 1.7, 0.16), 'Red'); z = 0.32
        box(o, (0, -0.75, z + 0.46), (0.8, 0.66, 0.1), 'Red'); box(o, (0, -0.42, z + 1.05), (0.8, 0.08, 1.2), 'Red'); box(o, (0, -0.37, z + 1.1), (0.96, 0.08, 1.5), 'Gold')
        for s in (-1, 1):
            box(o, (s * 0.46, -0.75, z + 0.35), (0.1, 0.72, 0.7), 'Gold'); box(o, (s * 0.46, -0.75, z + 0.74), (0.13, 0.8, 0.08), 'Gold'); blob(o, (s * 0.46, -1.13, z + 0.83), (0.08, 0.08, 0.08), 'Gold', 1, 0, 1); lathe(o, (s * 0.44, -0.38, z + 1.85), [(0.06, 0), (0.09, 0.08), (0.001, 0.34)], 'Gold', 8)
        box(o, (0, -0.02, 2.2), (2.6, 0.04, 3.9), 'Red'); box(o, (0, -0.05, 2.75), (1.2, 0.02, 1.4), 'Linen'); box(o, (0, -0.065, 2.75), (0.96, 0.02, 1.12), 'Red'); box(o, (0, -0.08, 2.75), (0.64, 0.02, 0.78), 'Linen')
        [box(o, (dx * 0.19, -0.095, 2.75 + dz * 0.24), (0.14, 0.02, 0.17), 'Blue') for dx, dz in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))]
        box(o, (0, -0.75, 4.1), (2.7, 1.5, 0.08), 'Red'); box(o, (0, -1.5, 3.95), (2.7, 0.04, 0.34), 'Gold'); [box(o, (s * 1.35, -0.75, 3.95), (0.04, 1.5, 0.34), 'Gold') for s in (-1, 1)]
    item('throne', 'wall', 3.2, 2.2, 4.2, throne)
    item('carpet_long', 'rug', 9.0, 1.7, 0.03, lambda o: (box(o, (0, 0, 0.015), (9.0, 1.7, 0.02), 'Red'), [box(o, (0, s * 0.76, 0.028), (9.0, 0.08, 0.006), 'Gold') for s in (-1, 1)]), False)
    item('tapestry', 'hang', 2.2, 0.06, 3.9, lambda o: (box(o, (0, -0.03, 3.75), (2.35, 0.06, 0.06), 'Wood'), box(o, (0, -0.025, 2.3), (2.2, 0.02, 2.85), 'Blue'), box(o, (0, -0.037, 2.3), (1.95, 0.01, 2.55), 'Paint'), box(o, (0, -0.043, 1.55), (1.86, 0.01, 0.9), 'Leaves'), box(o, (0, -0.043, 2.75), (1.86, 0.01, 1.5), 'Linen'),
        box(o, (0.1, -0.05, 1.95), (1.1, 0.01, 0.22), 'Leather'), [box(o, (x, -0.05, 2.45), (0.05, 0.01, 0.9), 'Leather') for x in (-0.25, 0.3)], box(o, (0.3, -0.055, 2.55), (0.55, 0.01, 0.5), 'Red'), box(o, (-0.25, -0.055, 2.5), (0.42, 0.01, 0.4), 'Red')), False)
    def map_table(o):
        L['table'](o, 0, 0, 2.6, 1.4, 0.8, 0, zb); box(o, (0, 0, 0.845), (2.3, 1.15, 0.01), 'Linen'); 
        for (x, y, a, b_) in ((-0.62, 0.1, 0.3, 0.42), (-0.5, -0.28, 0.2, 0.3), (0.2, 0.2, 0.34, 0.3), (0.28, -0.2, 0.26, 0.4), (0.8, 0.18, 0.3, 0.26)): blob(o, (x, y, 0.85), (a * 0.6, b_ * 0.6, 0.006), 'Paint', int(x * 10) + 9, 0.35, 1)
        [box(o, (k * 0.45 - 0.9, 0, 0.853), (0.008, 1.1, 0.003), 'Red') for k in range(5)]; o.mb.torus((0.95, -0.38, 0.95), 0.1, 0.015, o.m('Gold'), 14, 4, rot=(1.2, 0, 0)); cyl(o, (-1.0, 0.42, 0.85), (-1.0, 0.42, 0.98), 0.03, 0.03, 'Dark', 8); candle(o, 1.05, 0.45, 0.85); candle(o, -1.1, -0.45, 0.85)
    item('map_table', 'free', 2.7, 1.5, 0.95, map_table)
    def spice(o):
        for k, (x, y, z, m) in enumerate(((-0.72, -0.42, 0, 'Dark'), (0, -0.42, 0, 'Red'), (0.72, -0.42, 0, 'Paint'), (-0.36, -0.38, 0.62, 'Bread'), (0.4, -0.38, 0.62, 'Dark'))):
            box(o, (x, y, z + 0.29), (0.66, 0.6, 0.56), 'Wood', uv=1); blob(o, (x, y, z + 0.58), (0.27, 0.24, 0.1), m, k, 0.15); [box(o, (x + s * 0.32, y, z + 0.29), (0.03, 0.62, 0.58), 'Door') for s in (-1, 1)]
    item('spice_chests', 'wall', 2.1, 0.8, 1.3, spice)
    # the shipyard's sheds and the storehouses
    def ribs(o):
        box(o, (0, 0, 0.3), (0.35, 8.4, 0.3), 'Wood', uv=1.5)
        for k in range(8):
            y = -3.6 + k * 1.03; hw = 1.5 * math.sin(math.pi * (k + 0.7) / 8.6) ** 0.55
            o.mb.tube([(hw * math.sin(a), y, 0.42 + 1.9 * (1 - math.cos(a))) for a in [(-1.25 + 0.3125 * j) for j in range(9)]], 0.075, o.m('Wood'), 5)
        for s in (-1, 1): o.mb.tube([(s * 1.5 * math.sin(math.pi * (k + 0.7) / 8.6) ** 0.55 * math.sin(0.6), -3.6 + k * 1.03, 0.42 + 1.9 * (1 - math.cos(0.6))) for k in range(8)], 0.06, o.m('Wood'), 5)
        o.mb.tube([(0, 4.0, 0.3), (0, 4.5, 1.2), (0, 4.6, 2.4)], 0.11, o.m('Wood'), 6); o.mb.tube([(0, -4.0, 0.3), (0, -4.3, 2.3)], 0.11, o.m('Wood'), 6)
        for k in range(3):
            for s in (-1, 1): cyl(o, (s * 2.0, -2.4 + k * 2.4, 0), (s * 1.25, -2.4 + k * 2.4, 1.5), 0.05, 0.05, 'Wood', 5)
    item('hull_frame', 'free', 4.2, 9.2, 2.6, ribs)
    item('timber', 'wall', 4.2, 1.0, 1.0, lambda o: [cyl(o, (-2.05, -0.2 - 0.27 * k + 0.13 * r, 0.14 + 0.23 * r), (2.05, -0.2 - 0.27 * k + 0.13 * r, 0.14 + 0.23 * r), 0.13, 0.12, 'Wood', 8) for r in range(3) for k in range(3 - r)])
    item('planks', 'wall', 3.4, 0.7, 0.7, lambda o: [box(o, (0.06 * (-1) ** r, -0.35, 0.05 + r * 0.075), (3.3, 0.62 - 0.04 * (r % 3), 0.065), 'Floorboards', uv=1.5) for r in range(8)])
    item('sawhorse', 'free', 2.2, 0.8, 0.95, lambda o: ([(box(o, (x, s * 0.22, 0.4), (0.07, 0.07, 0.9), 'Wood', (s * 0.4, 0, 0))) for x in (-0.7, 0.7) for s in (-1, 1)], [box(o, (x, 0, 0.78), (0.08, 0.6, 0.08), 'Wood') for x in (-0.7, 0.7)], box(o, (0, 0, 0.86), (2.2, 0.28, 0.07), 'Floorboards', uv=1.5), box(o, (0.3, 0.05, 0.93), (0.7, 0.015, 0.1), 'Iron')))
    item('rope_coils', 'wall', 1.4, 0.8, 0.7, lambda o: ([o.mb.torus((-0.34, -0.4, 0.07 + k * 0.12), 0.28, 0.06, o.m('Net'), 18, 6) for k in range(4)], [o.mb.torus((0.36, -0.42, 0.07 + k * 0.12), 0.24, 0.06, o.m('Net'), 18, 6) for k in range(3)]))
    item('sailcloth', 'wall', 2.4, 0.8, 0.8, lambda o: [cyl(o, (-1.1, -0.25 - 0.3 * (k % 2) , 0.17 + 0.28 * (k // 2)), (1.1, -0.25 - 0.3 * (k % 2), 0.17 + 0.28 * (k // 2)), 0.15, 0.15, 'Linen', 10) for k in range(4)])
    item('anchor', 'wall', 1.3, 0.4, 2.0, lambda o: (box(o, (0, -0.2, 1.0), (0.1, 0.08, 1.8), 'Iron', (-0.12, 0, 0)), o.mb.tube([(-0.6, -0.28, 0.5), (-0.35, -0.29, 0.18), (0, -0.3, 0.08), (0.35, -0.29, 0.18), (0.6, -0.28, 0.5)], 0.055, o.m('Iron'), 6), box(o, (0, -0.12, 1.7), (1.1, 0.12, 0.12), 'Wood'), o.mb.torus((0, -0.08, 1.98), 0.12, 0.02, o.m('Iron'), 12, 5, rot=(math.pi / 2, 0, 0))))
    item('pitch', 'free', 0.9, 0.9, 1.0, lambda o: ([cyl(o, (0.35 * math.cos(a), 0.35 * math.sin(a), 0), (0.12 * math.cos(a), 0.12 * math.sin(a), 0.98), 0.025, 0.025, 'Iron', 5) for a in (0.5, 2.6, 4.7)], lathe(o, (0, 0, 0.3), [(0.001, 0), (0.24, 0.05), (0.32, 0.3), (0.28, 0.42), (0.25, 0.42), (0.01, 0.36)], 'Iron', 14), blob(o, (0, 0, 0.1), (0.24, 0.24, 0.1), 'Fire', 6, 0.35)))
    item('bales', 'wall', 1.9, 1.0, 1.3, lambda o: ([(box(o, (x, -0.5, z + 0.3), (0.9, 0.7, 0.6), m, uv=1), [box(o, (x + dx, -0.5, z + 0.3), (0.04, 0.73, 0.63), 'Net') for dx in (-0.25, 0.25)]) for (x, z, m) in ((-0.48, 0, 'Linen'), (0.48, 0, 'Wool'), (0.0, 0.62, 'Linen'))]))
    item('ledger_stand', 'free', 0.6, 0.6, 1.25, lambda o: (cyl(o, (0, 0, 0), (0, 0, 1.0), 0.06, 0.05, 'Wood', 8), box(o, (0, 0, 0.03), (0.5, 0.5, 0.06), 'Wood'), box(o, (0, 0, 1.08), (0.55, 0.42, 0.04), 'Wood', (0.45, 0, 0)), box(o, (0, -0.01, 1.12), (0.42, 0.3, 0.04), 'Linen', (0.45, 0, 0))))
    # by the doors
    item('plant', 'free', 0.6, 0.6, 1.2, lambda o: L['plant_pot'](o, 0, 0, 3, zb))
    item('sign_board', 'hang', 0.2, 1.3, 3.2, lambda o: (box(o, (0, -0.6, 3.0), (0.05, 1.2, 0.05), 'Iron'), box(o, (0, -0.75, 2.6), (0.06, 0.9, 0.62), 'Wood'), [cyl(o, (0, y, 2.9), (0, y, 3.0), 0.01, 0.01, 'Iron', 4) for y in (-0.4, -1.1)]), False)


# ============================================================================ run
for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
house('House_A', 8, 7, 2, 'hip'); house('House_B', 10, 7, 1, 'hip', 'ShutterBlue'); house('House_C', 6, 8, 3, 'gable', 'ShutterGreen', True); house('House_D', 11, 8, 2, 'gable', 'ShutterBlue', True)
house('House_Flat_A', 8, 8, 1, 'flat', None, chimney=False); house('House_Flat_B', 9, 7, 2, 'flat', 'ShutterBlue', chimney=False)
house('Cottage_A', 6, 5, 1, 'hip', 'ShutterBlue'); house('Cottage_B', 5, 6, 1, 'gable', 'ShutterGreen'); house('House_Tall', 5, 7, 4, 'gable', 'ShutterGreen', True, False)
church(); warehouse(); square_tower(); round_tower(); palace()
os.makedirs(os.path.join(ROOT, 'assets', 'towns'), exist_ok=True)
export_glb(os.path.join(ROOT, 'assets', 'towns', 'walk_buildings.glb'))
for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
furniture()
export_glb(os.path.join(ROOT, 'assets', 'towns', 'walk_furniture.glb'))
META['_doc'] = 'Written by tools/blender/build_walkable.py: the buildings of a town on foot and their furniture. Blender axes (x, y; the front toward -y): Godot z = -y.'
json.dump(META, open(os.path.join(ROOT, 'data', 'walkable.json'), 'w'), indent=1)
print('WALKABLE buildings %d, furniture %d' % (len(META['buildings']), len(META['furniture'])))
