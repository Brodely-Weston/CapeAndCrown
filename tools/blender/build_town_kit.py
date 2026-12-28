"""
Cape & Crown — a culture's town kit for walking in (Stage 2.26): the buildings that stand wall to wall along a street, the public
halls, the workshops, and all that stands about in streets, squares, yards and gardens. Portugal and Castile about 1500 ("iberia").

    python tools/blender/build_town_kit.py        -> godot/assets/towns/kit_iberia.glb, godot/data/kits/iberia_models.json

Any town of the culture can use it (godot/data/kits/iberia.json says which nations are of it, and which pieces belong to which
zone). Frame as in build_walkable.py, whose helpers it borrows: metres, the front toward -Y, ground at z = 0.
Buildings, <T>:  _L0.. the storeys, _Roof, _Door (one leaf), and _SideL/_SideR: windows for a side that has no neighbour.
Pieces: one object each, centred; `boxes` in the json are what is solid of it [x0, y0, x1, y1, z1].
"""
import json, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)

SRC = open(os.path.join(HERE, 'build_walkable.py'), encoding='utf-8').read()
exec(compile(SRC[:SRC.index('# ============================================================================ run')].replace("'__file__'", "'__file__'"), 'build_walkable.py', 'exec'))
for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
META = {'buildings': {}, 'pieces': {}}
extra('Limewash', (0.90, 0.88, 0.82), rough=1); extra('Ochre', (0.80, 0.60, 0.30), rough=1); extra('BlueBand', (0.30, 0.42, 0.62), rough=1); extra('Terracotta', (0.74, 0.40, 0.26))
extra('FountainWater', (0.36, 0.62, 0.70), rough=0.2); extra('Marble', (0.86, 0.84, 0.79), rough=0.5); extra('Soil', (0.34, 0.24, 0.16), rough=1); extra('Orange', (0.95, 0.50, 0.10))
extra('FlowerRed', (0.82, 0.16, 0.20)); extra('FlowerWhite', (0.95, 0.93, 0.88)); extra('FlowerBlue', (0.42, 0.40, 0.78)); extra('Moss', (0.36, 0.44, 0.26), rough=1)
extra('SignWood', (0.30, 0.17, 0.09)); extra('SignGreen', (0.10, 0.24, 0.17)); extra('SignBlue', (0.12, 0.20, 0.36)); extra('SignRed', (0.40, 0.09, 0.08)); extra('OldRope', (0.62, 0.52, 0.36), rough=1)
extra('Pewter', (0.62, 0.63, 0.66), rough=0.4, metal=0.6); extra('Tar', (0.10, 0.09, 0.08), rough=0.6); extra('Hay', (0.80, 0.68, 0.36), rough=1)
NAMES[:] = list(M.keys())
import random
V = lambda x, y, z=0.0: Vector((x, y, z))


def tri(o, a, b, c, mat, uv=3.0):
    ids = [o.mb.add_v(Vector(p)) for p in (a, b, c)]; o.mb.face(ids, [((p[0] + p[1]) / uv, p[2] / uv) for p in (a, b, c)], o.m(mat), False)

def quad(o, pts, mat, uvs=None):
    ids = [o.mb.add_v(Vector(p)) for p in pts]; o.mb.face(ids, uvs or [(0, 0), (1, 0), (1, 1), (0, 1)], o.m(mat), False)


# ============================================================================ houses in a row
def frame_window(o, x, y, z, w=1.0, h=1.4, kind='shutter', col='ShutterGreen', stone='Trim', nx=0, ny=-1):
    """A window let into the wall: stone jambs, lintel and sill, a dark pane with glazing bars, shutters folded back flat."""
    r = math.atan2(ny, nx) + math.pi / 2; R = Matrix.Rotation(r, 3, 'Z'); C = V(x, y, z)
    b = lambda dx, out, dz, sx, sy, sz, m, uv=None: o.mb.box(tuple(C + R @ V(dx, -out, dz)), (sx, sy, sz), o.m(m), (0, 0, r), uv)
    b(0, 0.012, 0, w, 0.03, h, 'Dark')
    for s in (-1, 1): b(s * (w / 2 + 0.08), 0.045, 0.0, 0.16, 0.09, h, stone, 1.5)
    b(0, 0.05, h / 2 + 0.09, w + 0.40, 0.10, 0.18, stone, 1.5); b(0, 0.09, -h / 2 - 0.06, w + 0.44, 0.20, 0.12, stone, 1.5)
    if kind in ('shutter', 'plain'):
        b(0, 0.036, 0, 0.05, 0.03, h, 'Wood'); b(0, 0.036, h * 0.16, w, 0.03, 0.05, 'Wood'); b(0, 0.036, -h * 0.2, w, 0.03, 0.05, 'Wood')
    if kind == 'shutter':
        for s in (-1, 1):
            cx = s * (w / 2 + 0.17 + w * 0.24); b(cx, 0.035, 0, w * 0.46, 0.05, h - 0.02, col)
            for q in (-0.3, 0.3): b(cx, 0.066, q * h, w * 0.40, 0.014, 0.09, 'Iron')
    if kind == 'rotula':                                             # the latticed wooden box one looks out of unseen
        dp = 0.42; ww = w + 0.30; hh = h + 0.12
        b(0, dp / 2 + 0.09, -hh / 2 + 0.04, ww, dp, 0.08, 'Wood', 1); b(0, dp / 2 + 0.10, hh / 2 + 0.06, ww + 0.1, dp + 0.08, 0.08, 'Wood', 1)
        for s in (-1, 1): b(s * (ww / 2 - 0.035), dp + 0.05, 0, 0.07, 0.07, hh, 'Wood'); b(s * (ww / 2 - 0.02), dp / 2 + 0.09, 0, 0.03, dp - 0.08, hh - 0.06, col)
        b(0, dp + 0.035, -hh * 0.30, ww - 0.1, 0.03, hh * 0.38, col)
        n = 6
        for k in range(n): b(-ww / 2 + 0.12 + (ww - 0.24) * k / (n - 1), dp + 0.05, hh * 0.18, 0.03, 0.025, hh * 0.58, col)
        for k in range(5): b(0, dp + 0.062, -hh * 0.09 + hh * 0.135 * k, ww - 0.12, 0.02, 0.03, col)
        for s in (-1, 1): b(s * ww * 0.36, dp * 0.4 + 0.06, -hh / 2 - 0.12, 0.08, dp * 0.7, 0.24, 'Wood')


def shop_opening(o, x, y, w, goods, seed):
    """A shop's window: a deep dark opening, the lower shutter let down for a counter, the upper one propped up for a roof."""
    rr = random.Random(seed); z0, z1 = 0.95, 2.25; h = z1 - z0; cz = (z0 + z1) / 2
    o.mb.box((x, y - 0.012, cz), (w, 0.03, h), o.m('Dark'))
    for s in (-1, 1): o.mb.box((x + s * (w / 2 + 0.09), y - 0.05, cz), (0.18, 0.10, h + 0.02), o.m('Trim'), uv_scale=1.5)
    o.mb.box((x, y - 0.055, z1 + 0.10), (w + 0.42, 0.11, 0.20), o.m('Trim'), uv_scale=1.5)
    o.mb.box((x, y - 0.33, z0 - 0.03), (w + 0.06, 0.62, 0.06), o.m('Wood'), uv_scale=1.2)
    for s in (-1, 1): o.mb.box((x + s * w * 0.36, y - 0.26, z0 - 0.20), (0.07, 0.5, 0.07), o.m('Wood'), (0.62, 0, 0))
    a = 0.42; L_ = 0.80; o.mb.box((x, y - 0.13 - math.cos(a) * L_ / 2, z1 - 0.05 + math.sin(-a) * L_ / 2 + 0.33), (w + 0.04, L_, 0.045), o.m('Wood'), (a, 0, 0), 1.2)
    for s in (-1, 1): o.mb.cyl((x + s * (w / 2 - 0.08), y - 0.55, z0 - 0.02), (x + s * (w / 2 - 0.08), y - 0.50, z1 + 0.11), 0.018, 0.018, o.m('Iron'), 5)          # (Stage 2.46: from the counter up to it: they had stood in the air)
    for k in range(int(w / 0.42)):                                    # what is sold there
        gx = x - w / 2 + 0.24 + k * 0.42; g = goods[k % len(goods)]
        if g == 'cloth': o.mb.cyl((gx, y - 0.10, z0 + 0.08), (gx, y - 0.55, z0 + 0.08), 0.075, 0.075, o.m(['Red', 'Blue', 'Linen', 'Cloth'][k % 4]), 10)
        elif g == 'bread': loaf(o, gx, y - 0.24, z0, k); loaf(o, gx + 0.05, y - 0.46, z0, k + 1)
        elif g == 'pot': jar(o, gx, y - 0.34, z0, 0.36 + 0.06 * (k % 2), 'Terracotta')
        elif g == 'fish': fish(o, gx, y - 0.22, z0 + 0.03, 0.2, k); fish(o, gx, y - 0.36, z0 + 0.03, -0.1, k + 1); fish(o, gx, y - 0.50, z0 + 0.03, 0.1, k + 2)
        elif g == 'fruit': basket(o, gx, y - 0.33, z0, 0.17, 0.14); [blob(o, (gx + 0.07 * math.cos(q * 2.1), y - 0.33 + 0.07 * math.sin(q * 2.1), z0 + 0.15), (0.06, 0.06, 0.06), ['Orange', 'Produce3', 'Produce2'][(k + q) % 3], q, 0.05) for q in range(5)]
        elif g == 'iron': o.mb.box((gx, y - 0.32, z0 + 0.03), (0.07, 0.34, 0.05), o.m('Iron')); o.mb.box((gx, y - 0.18, z0 + 0.06), (0.22, 0.09, 0.09), o.m('Iron'))
        elif g == 'shoe': [(blob(o, (gx + s * 0.07, y - 0.36, z0 + 0.045), (0.045, 0.12, 0.045), 'Leather', k, 0.02), o.mb.cyl((gx + s * 0.07, y - 0.28, z0 + 0.03), (gx + s * 0.07, y - 0.28, z0 + 0.16), 0.045, 0.05, o.m('Leather'), 8)) for s in (-1, 1)]
        elif g == 'book': o.mb.box((gx, y - 0.32, z0 + 0.04), (0.24, 0.32, 0.08), o.m(['Leather', 'Red', 'Blue'][k % 3]), (0, 0, 0.1 * (-1) ** k))


GOODS = {'cloth': ['cloth'], 'food': ['bread', 'fruit'], 'pots': ['pot'], 'fish': ['fish'], 'iron': ['iron'], 'mix': ['shoe', 'book', 'pot']}


def party_roof(r, w, d, H, rh, over=0.5, ends=0.0):
    """A tiled roof whose ridge runs along the street, ending flush at the party walls."""
    m = r.m('RoofTile'); b = d / 2 + over; hw = w / 2 + ends; k = rh / (d / 2); zb = H - over * k; zt = H + rh; sl = math.hypot(b, zt - zb)
    for s in (-1, 1):
        P_ = [(-hw, s * b, zb), (hw, s * b, zb), (hw, 0, zt), (-hw, 0, zt)]
        if s > 0: P_ = [P_[1], P_[0], P_[3], P_[2]]
        quad(r, P_, 'RoofTile', [(-w / 4, 0), (w / 4, 0), (w / 4, sl / 2), (-w / 4, sl / 2)])
        Q = [(p[0], p[1], p[2] - 0.12) for p in P_]; quad(r, [Q[3], Q[2], Q[1], Q[0]], 'Wood', [(0, 0), (w / 2, 0), (w / 2, sl / 2), (0, sl / 2)])
        a, c = P_[0], P_[1]; quad(r, [(a[0], a[1], a[2] - 0.12), (c[0], c[1], c[2] - 0.12), c, a], 'Terracotta')
        n = int(w / 0.34)                                             # the eaves' course of round tiles
        for i in range(n): x = -w / 2 + (i + 0.5) * w / n; r.mb.cyl((x, s * (b + 0.015), zb + 0.035), (x, s * (b - 0.25), zb + 0.035 + 0.25 * k), 0.075, 0.075, r.m('Terracotta'), 6)
    for s in (-1, 1):
        x = s * (w / 2); pts = [(x, -d / 2, H - 0.02), (x, d / 2, H - 0.02), (x, 0, H + rh - 0.02)]
        if s < 0: pts = [pts[1], pts[0], pts[2]]
        tri(r, *[(p[0] - s * 0.015, p[1], p[2]) for p in pts], 'Plaster')          # (behind the tiles along its edge, not in one plane with them: Stage 2.35)
        for q in (-1, 1): e0, e1 = V(s * hw, q * b, zb - 0.06), V(s * hw, 0, zt - 0.06); r.mb.box(tuple((e0 + e1) / 2 - V(s * 0.018, 0, 0)), (0.06, (e1 - e0).length, 0.13), r.m('Terracotta'), (-q * math.atan2(zt - zb, b), 0, 0))
    r.mb.cyl((-hw, 0, zt), (hw, 0, zt), 0.11, 0.11, r.m('Terracotta'), 8)


def row(name, w, floors, d=8.0, ground='house', goods='mix', upper='shutter', col='ShutterGreen', band=None, jetty=0.0, balcony=False, seed=1, chimney=0.25, dw=1.2, dh=2.3, wall='Plaster'):
    fh = 3.0; H = 0.4 + floors * fh; ix, iy0, iy1 = w / 2 - T, -d / 2 + T, d / 2 - T
    tops = [0.4 + (k + 1) * fh for k in range(floors)]; level = [F0] + [0.4 + k * fh for k in range(1, floors)]
    meta = {'size': [w, d], 'inner': [-ix, iy0, ix, iy1], 'levels': level, 'height': H, 'doors': [{'x': -dw / 2, 'w': dw, 'h': dh, 'dir': 1}], 'door': [0.0, dw, dh], 'stairs': [], 'type': 'house', 'party': True, 'jetty': jetty, 'sides': True}
    n = max(1, int(w / 3.3)); offs = [-w / 2 + w * (q + 0.5) / n for q in range(n)]
    rr = random.Random(seed)
    for k in range(floors):
        o = obj(); z0, z1 = (0.0 if k == 0 else tops[k - 1]), tops[k]; j = jetty if k else 0.0; yf = -d / 2 - j
        ze = z1 - (0.06 if k == floors - 1 else 0.0)                              # (the walls end within the thickness of the roof, not where the tiles lie: Stage 2.35)
        zf = z1 - 0.60 * j - 0.03 if j and k == floors - 1 else ze                # (under the eaves, where the roof comes down over what stands out)
        pierced(o, wall, -w / 2, w / 2, T + j, z0, zf, [(0, dw, dh)] if k == 0 else [], 'x', yf)
        if zf < ze: pierced(o, wall, -w / 2, w / 2, T, zf, ze, [], 'x', -d / 2)
        pierced(o, wall, -w / 2, w / 2, T, z0, ze, (), 'x', d / 2)
        for s in (-1, 1): pierced(o, wall, -d / 2 + T, d / 2 - T, T, z0, z1, (), 'y', s * w / 2)
        if k == 0:
            o.mb.box((0, 0.0, -1.52), (w - 0.01, d + 0.16, 2.96), o.m('Stone'), uv_scale=3.0)
            pierced(o, 'Stone', -w / 2, w / 2, 0.08, -0.04, 0.42, [(0, dw + 0.4, 0.42)], 'x', -d / 2 - 0.08, 3.0); pierced(o, 'Stone', -w / 2, w / 2, 0.08, -0.04, 0.42, (), 'x', d / 2 + 0.08, 3.0)
            o.mb.box((0, 0, F0 - 0.06), (w - T, d - T, 0.12), o.m('TileFloor' if ground == 'shop' else 'Floorboards'), uv_scale=3.0)
            doorway(o, dw, dh, d)
            if seed % 2: o.mb.torus((0, -d / 2 - 0.04, dh + 0.12), dw / 2 + 0.02, 0.09, o.m('Trim'), 12, 5, arc=math.pi, rot=(math.pi / 2, 0, 0)); o.mb.lathe((0, -d / 2 - 0.02, dh + 0.12), [(0.001, 0.0), (dw / 2, 0.0)], o.m('Dark'), 12, rot=(math.pi / 2, 0, 0)) if False else None
            if ground == 'shop':
                side = (w / 2 - dw / 2 - 0.35); ow = min(1.75, side - 0.50); cx = dw / 2 + 0.22 + side / 2 - 0.02
                for s in (-1, 1): shop_opening(o, s * cx, -d / 2, ow, GOODS[goods], seed + s)
            else:
                for x in offs:
                    if abs(x) > 1.5: frame_window(o, x, -d / 2, 0.4 + fh * 0.55, 0.85, 1.15, 'plain' if ground == 'house' else upper, col); inner_window(o, x, -d / 2, 0.4 + fh * 0.55, (0, -1), 0.85, 1.15)
        else:
            if jetty and k == 1:                                      # what carries the storeys that stand out over the street
                m_ = max(3, int(w / 1.4))
                for q in range(m_): x = -w / 2 + 0.25 + (w - 0.5) * q / (m_ - 1); o.mb.box((x, -d / 2 - j / 2 + 0.02, z0 - 0.09), (0.16, j + 0.08, 0.18), o.m('Wood'), uv_scale=1); o.mb.box((x, -d / 2 - j * 0.42, z0 - 0.33), (0.12, j * 1.05, 0.12), o.m('Wood'), (0.75, 0, 0))
            for q, x in enumerate(offs):
                kd = upper if not (upper == 'rotula' and (q + k) % 2) else 'shutter'
                bal = balcony and k == 1
                hh = 2.0 if bal else 1.35; zz = level[k] + (1.02 if bal else 1.65)
                frame_window(o, x, yf, zz, 1.0, hh, 'shutter' if bal else kd, col); inner_window(o, x, yf, zz, (0, -1), 1.0, hh, T + j)
                if bal:
                    z = level[k] - 0.05; bw = 1.7
                    o.mb.box((x, yf - 0.36, z), (bw, 0.72, 0.12), o.m('Trim'), uv_scale=1.5)
                    for s in (-1, 1): o.mb.box((x + s * bw * 0.36, yf - 0.25, z - 0.17), (0.14, 0.44, 0.22), o.m('Trim'), uv_scale=1); o.mb.box((x + s * (bw / 2 - 0.03), yf - 0.35, z + 0.96), (0.04, 0.70, 0.04), o.m('Iron')); [o.mb.box((x + s * (bw / 2 - 0.03), yf - 0.12 - 0.2 * e, z + 0.5), (0.025, 0.025, 0.9), o.m('Iron')) for e in range(3)]
                    o.mb.box((x, yf - 0.69, z + 0.96), (bw, 0.05, 0.05), o.m('Iron')); [o.mb.box((x - bw / 2 + 0.03 + (bw - 0.06) * e / 9, yf - 0.69, z + 0.5), (0.025, 0.025, 0.9), o.m('Iron')) for e in range(10)]
            o.mb.box((0, yf - 0.03, z0 + 0.02), (w - 0.02, 0.07, 0.13), o.m('Trim'), uv_scale=1.5) if not jetty else None
        for x in offs:
            if k == 0 and abs(x) < 9: frame_window(o, x, d / 2, 0.4 + fh * 0.60, 0.7, 0.8, 'none', col, ny=1); inner_window(o, x, d / 2, 0.4 + fh * 0.60, (0, 1), 0.7, 0.8)
            elif k: frame_window(o, x, d / 2, level[k] + 1.65, 0.9, 1.2, 'plain', col, ny=1); inner_window(o, x, d / 2, level[k] + 1.65, (0, 1), 0.9, 1.2)
        if band:                                                      # a painted band round the foot, and up the corners
            if k == 0: pierced(o, band, -w / 2 + 0.01, w / 2 - 0.01, 0.02, 0.42, 0.95, [(0, dw + 0.4, 0.95)] , 'x', -d / 2 - 0.034)      # (Stage 2.36: a hair prouder than the corner posts, which stand out 2 cm: in one plane with them it flickered)
        # stairs and floors as in build_walkable.house()
        lanes = [(iy1 - LANE, iy1), (iy1 - 2 * LANE - 0.06, iy1 - LANE - 0.06)]
        land = (0.95 if ix > 3 else 1.1) if ix > 2.5 else 0.7; run = min(4.1, 2 * ix - 2 * land)
        def flight(e):
            y0, y1 = lanes[e % 2]; g = 1 if e % 2 == 0 else -1
            return (-ix + land, -ix + land + run, y0, y1, g) if g > 0 else (ix - land - run, ix - land, y0, y1, g)
        if k > 0:
            x0, x1, y0, y1, g = flight(k - 1); zt = level[k]
            for (a, b, c, e) in ((-ix, ix, iy0, y0), (-ix, ix, y1, iy1), (-ix, x0, y0, y1), (x1, ix, y0, y1)):
                if b - a > 0.02 and e - c > 0.02: o.mb.box(((a + b) / 2, (c + e) / 2, zt - 0.1), (b - a, e - c, 0.2), o.m('Floorboards'), uv_scale=3.0)
            def rail(ax, ay, bx, by):
                ln = math.hypot(bx - ax, by - ay); al = abs(bx - ax) > abs(by - ay)
                o.mb.box(((ax + bx) / 2, (ay + by) / 2, zt + 0.92), (ln if al else 0.07, 0.07 if al else ln, 0.07), o.m('Wood'))
                for q in range(int(ln / 0.32) + 1): f = q / max(1, int(ln / 0.32)); o.mb.box((ax + (bx - ax) * f, ay + (by - ay) * f, zt + 0.46), (0.045, 0.045, 0.9), o.m('Wood'))
            rail(x0, y0, x1, y0)
            if y1 < iy1 - 0.02: rail(x0, y1, x1, y1)
            rail(x0 if g > 0 else x1, y0, x0 if g > 0 else x1, y1)
        if k < floors - 1:
            x0, x1, y0, y1, g = flight(k); stairs(o, name, k, x0, x1, g, y0, y1, level[k], level[k + 1]); meta['stairs'].append([x0, y0, x1, y1, g])
        o.build('%s_L%d' % (name, k))
    r = obj(); rh = 0.30 * d
    party_roof(r, w, d, H, rh, 0.5 + jetty)
    if jetty: r.mb.box((0, -d / 2 - jetty / 2, H - 0.28 * jetty), (w - 0.02, jetty, 0.02), r.m('Wood'))
    if chimney: cx, cy = w * chimney, d * 0.22; r.mb.box((cx, cy, H + rh * 0.905), (0.62, 0.55, rh * 0.63), r.m('Plaster'), uv_scale=3); r.mb.box((cx, cy, H + rh * 1.22), (0.76, 0.69, 0.09), r.m('Trim')); [r.mb.box((cx + s * 0.27, cy, H + rh * 1.22 + 0.14), (0.08, 0.5, 0.2), r.m('Trim')) for s in (-1, 1)]; r.mb.box((cx, cy, H + rh * 1.22 + 0.27), (0.76, 0.69, 0.07), r.m('Terracotta'))
    r.build(name + '_Roof')
    leaf(name, dw, dh - F0)
    for s, tag in ((-1, 'L'), (1, 'R')):                              # (seen only where the row ends)
        e = obj(); x = s * w / 2
        for sy in (-1, 1): e.mb.box((x - s * 0.02, sy * (d / 2 - 0.13), H / 2 + 0.2), (0.10, 0.30, H - 0.42), e.m('Trim'), uv_scale=1.5)
        e.mb.box((x + s * 0.03, 0, 0.19), (0.08, d + 0.14, 0.46), e.m('Stone'), uv_scale=3.0)
        for k in range(floors):
            for y in ((-1.3,) if k == 0 else (-2.0, 0.6)): frame_window(e, x, y, (0.4 + fh * 0.6 if k == 0 else level[k] + 1.65), 0.8, 0.8 if k == 0 else 1.15, 'plain', col, nx=s, ny=0)
        e.build('%s_Side%s' % (name, tag))
    META['buildings'][name] = meta


# ============================================================================ halls, chapel, workshop
def twisted(o, x, y, z0, z1, r, mat='Marble'):
    n = 14
    for q in range(2): o.mb.tube([(x + r * 0.45 * math.cos(q * math.pi + k * 0.7), y + r * 0.45 * math.sin(q * math.pi + k * 0.7), z0 + (z1 - z0) * k / n) for k in range(n + 1)], r * 0.62, o.m(mat), 7)
    for z in (z0, z1): o.mb.box((x, y, z), (r * 3.0, r * 3.0, 0.16), o.m(mat))

def armillary(o, x, y, z, r, mat='Gold', stand=0.0):
    if stand: o.mb.cyl((x, y, z - r - stand), (x, y, z - r + 0.02), 0.05, 0.03, o.m(mat), 8)
    for rot in ((0, 0, 0), (math.pi / 2, 0, 0), (math.pi / 2, 0, math.pi / 2), (0.41, 0.2, 0)): o.mb.torus((x, y, z), r, r * 0.055, o.m(mat), 20, 5, rot=rot)
    o.mb.cyl((x, y, z - r * 1.12), (x, y, z + r * 1.12), r * 0.035, r * 0.035, o.m(mat), 6); blob(o, (x, y, z), (r * 0.22,) * 3, mat, 1, 0.0, 1)

def cross_of_christ(o, x, y, z, s, m1='Red', m2='FlowerWhite'):
    for (sx, sz) in ((s, s * 0.26), (s * 0.26, s)): o.mb.box((x, y, z), (sx, 0.05, sz), o.m(m1))
    for q in (-1, 1): o.mb.box((x + q * s * 0.46, y, z), (s * 0.12, 0.05, s * 0.44), o.m(m1)); o.mb.box((x, y, z + q * s * 0.46), (s * 0.44, 0.05, s * 0.12), o.m(m1))
    for (sx, sz) in ((s * 0.8, s * 0.08), (s * 0.08, s * 0.8)): o.mb.box((x, y - 0.015, z), (sx, 0.05, sz), o.m(m2))

def shield(o, x, y, z, s, m1='FlowerWhite'):
    """The King's arms: five blue shields on white, castles on a red border."""
    pts = [(-0.5, 0.55), (0.5, 0.55), (0.5, -0.1), (0.34, -0.42), (0, -0.65), (-0.34, -0.42), (-0.5, -0.1)]
    def plate(k, yy, mat):
        f = [o.mb.add_v(V(x + p[0] * s * k, yy, z + p[1] * s * k)) for p in pts]; o.mb.face(list(reversed(f)), [(0, 0)] * 7, o.m(mat), False)
        b = [o.mb.add_v(V(x + p[0] * s * k, yy + 0.05, z + p[1] * s * k)) for p in pts]
        for i in range(7): j = (i + 1) % 7; o.mb.face([f[i], f[j], b[j], b[i]], [(0, 0)] * 4, o.m(mat), False)
    plate(1.0, y - 0.05, 'Red'); plate(0.72, y - 0.075, m1)
    for (dx, dz) in ((0, 0.18), (0, -0.05), (0, -0.28), (-0.2, -0.05), (0.2, -0.05)): o.mb.box((x + dx * s, y - 0.09, z + dz * s), (0.13 * s, 0.03, 0.16 * s), o.m('Blue'))
    for (dx, dz) in ((-0.43, 0.45), (0, 0.46), (0.43, 0.45), (-0.43, 0.05), (0.43, 0.05), (-0.26, -0.42), (0.26, -0.42)): o.mb.box((x + dx * s, y - 0.06, z + dz * s), (0.09 * s, 0.03, 0.1 * s), o.m('Gold'))


def hall(name, w, d, floors, fh=3.5, crown='merlon', turret=False, cross=False, arcade=False):
    """A public building of the King's works: Manueline portal, tall paired windows, a parapet of merlons."""
    H = 0.4 + floors * fh; dw, dh = 2.0, 3.0; th = 0.5; ix, iy0, iy1 = w / 2 - th, -d / 2 + th, d / 2 - th
    level = [F0] + [0.4 + k * fh for k in range(1, floors)]
    meta = {'size': [w, d], 'inner': [-ix, iy0, ix, iy1], 'levels': level, 'height': H, 'door': [0.0, dw, dh], 'stairs': [], 'type': 'house', 'hall': True,
            'doors': [{'x': -dw / 2, 'w': dw / 2, 'h': dh, 'dir': 1}, {'x': dw / 2, 'w': dw / 2, 'h': dh, 'dir': -1}], 'wins': []}
    n = int(w / 3.3); offs = [-w / 2 + w * (q + 0.5) / n for q in range(n)]; ns = max(1, int(d / 3.3)); soffs = [-d / 2 + d * (q + 0.5) / ns for q in range(ns)]
    for k in range(floors):
        o = obj(); z0, z1 = (0.0 if k == 0 else 0.4 + k * fh), 0.4 + (k + 1) * fh
        shell(o, w, d, z0, z1, 'Limewash' if not cross else 'Plaster', [(0, dw, dh)] if k == 0 else [], th)
        for sx in (-1, 1):
            for sy in (-1, 1): o.mb.box((sx * (w / 2 - 0.16), sy * (d / 2 - 0.16), (z0 + z1) / 2), (0.44, 0.44, z1 - z0), o.m('Trim'), uv_scale=2.0)
        o.mb.box((0, -d / 2 - 0.05, z1 - 0.09), (w + 0.12, 0.12, 0.18), o.m('Trim'), uv_scale=2)
        for s in (-1, 1): o.mb.box((s * (w / 2 + 0.05), 0, z1 - 0.09), (0.12, d + 0.2, 0.18), o.m('Trim'), uv_scale=2)
        o.mb.box((0, d / 2 + 0.05, z1 - 0.09), (w + 0.12, 0.12, 0.18), o.m('Trim'), uv_scale=2)
        if k == 0:
            o.mb.box((0, 0, -1.52), (w + 0.2, d + 0.2, 2.96), o.m('Stone'), uv_scale=3.0)
            pierced(o, 'Stone', -w / 2 - 0.1, w / 2 + 0.1, 0.1, -0.04, 0.6, [(0, dw + 0.9, 0.6)], 'x', -d / 2 - 0.1, 3.0); pierced(o, 'Stone', -w / 2 - 0.1, w / 2 + 0.1, 0.1, -0.04, 0.6, (), 'x', d / 2 + 0.1, 3.0)
            for s in (-1, 1): pierced(o, 'Stone', -d / 2, d / 2, 0.1, -0.04, 0.6, (), 'y', s * (w / 2 + 0.1), 3.0)
            o.mb.box((0, 0, F0 - 0.06), (w - th, d - th, 0.12), o.m('Slab'), uv_scale=4.0); doorway(o, dw, dh, d, th, 'Marble')
            y = -d / 2 - 0.20                                           # the portal
            for s in (-1, 1): twisted(o, s * (dw / 2 + 0.38), y, 0.1, dh + 0.1, 0.16)
            for rr_, t_ in ((dw / 2 + 0.38, 0.13), (dw / 2 + 0.12, 0.09)): o.mb.torus((0, y, dh + 0.16), rr_, t_, o.m('Marble'), 16, 6, arc=math.pi, rot=(math.pi / 2, 0, 0))
            tm = [(0, dh + 0.14)] + [((dw / 2 + 0.08) * math.cos(a), dh + 0.14 + (dw / 2 + 0.08) * math.sin(a)) for a in [math.pi * i / 12 for i in range(13)]]
            for i in range(1, 13): ids = [o.mb.add_v(V(tm[j][0], -d / 2 - 0.05, tm[j][1])) for j in (0, i, i + 1)]; o.mb.face(ids, [(0, 0), (1, 0), (1, 1)], o.m('Marble'), False)
            shield(o, 0, -d / 2 - 0.08, dh + 0.62, 0.62) if not cross else cross_of_christ(o, 0, -d / 2 - 0.09, dh + 0.55, 0.7)
        for x in offs:
            if k == 0 and abs(x) < 2.6: continue
            if k == 1 and abs(x) < 1.4 and floors > 1: pass
            z = level[k] + 1.95; frame_window(o, x, -d / 2, z, 1.2, 1.7, 'plain', stone='Marble'); inner_window(o, x, -d / 2, z, (0, -1), 1.2, 1.7, th)
            o.mb.cyl((x, -d / 2 - 0.09, z - 0.85), (x, -d / 2 - 0.09, z + 0.4), 0.05, 0.05, o.m('Marble'), 8)
            for s in (-1, 1): o.mb.torus((x + s * 0.3, -d / 2 - 0.08, z + 0.42), 0.29, 0.05, o.m('Marble'), 10, 5, arc=math.pi, rot=(math.pi / 2, 0, 0))
        for x in offs: frame_window(o, x, d / 2, level[k] + 1.95, 1.0, 1.4, 'plain', ny=1); inner_window(o, x, d / 2, level[k] + 1.95, (0, 1), 1.0, 1.4, th)
        for y in soffs:
            for s in (-1, 1): frame_window(o, s * w / 2, y, level[k] + 1.95, 1.0, 1.4, 'plain', nx=s, ny=0); inner_window(o, s * w / 2, y, level[k] + 1.95, (s, 0), 1.0, 1.4, th)
        LN = 1.15; run = 5.6; x0 = -ix + 1.3
        def flight(e): y1 = iy1 - (e % 2) * (LN + 0.06); return (x0, x0 + run, y1 - LN, y1, 1 if e % 2 == 0 else -1)
        if k > 0:
            a0, a1, y0, y1, g = flight(k - 1); zt = level[k]
            for (a, b, c, e) in ((-ix, ix, iy0, y0), (-ix, ix, y1, iy1), (-ix, a0, y0, y1), (a1, ix, y0, y1)):
                if b - a > 0.02 and e - c > 0.02: o.mb.box(((a + b) / 2, (c + e) / 2, zt - 0.12), (b - a, e - c, 0.24), o.m('TileFloor'), uv_scale=3.0)
            def rail(ax, ay, bx, by):
                ln = math.hypot(bx - ax, by - ay); al = abs(bx - ax) > abs(by - ay); o.mb.box(((ax + bx) / 2, (ay + by) / 2, zt + 0.95), (ln if al else 0.09, 0.09 if al else ln, 0.09), o.m('Wood'))
                for q in range(int(ln / 0.3) + 1): f = q / max(1, int(ln / 0.3)); o.mb.cyl((ax + (bx - ax) * f, ay + (by - ay) * f, zt), (ax + (bx - ax) * f, ay + (by - ay) * f, zt + 0.93), 0.032, 0.032, o.m('Wood'), 6)
            rail(a0, y0, a1, y0); rail(a0 if g > 0 else a1, y0, a0 if g > 0 else a1, y1)
            if y1 < iy1 - 0.02: rail(a0, y1, a1, y1)
        if k < floors - 1: a0, a1, y0, y1, g = flight(k); stairs(o, name, k, a0, a1, g, y0, y1, level[k], level[k + 1]); meta['stairs'].append([a0, y0, a1, y1, g])
        o.build('%s_L%d' % (name, k))
    r = obj(); rh = 0.24 * d
    P['roof'](r, 0, 0, H + 0.02, w - 1.0, d - 1.0, rh, 0.18, r.m('RoofTile'), None, 'x')
    r.mb.box((0, 0, H - 0.02), (w - 0.1, d - 0.1, 0.08), r.m('Wood'))
    for (cx, cy, sx, sy) in ((0, -d / 2 + 0.15, w, 0.3), (0, d / 2 - 0.15, w, 0.3), (-w / 2 + 0.15, 0, 0.3, d - 0.6), (w / 2 - 0.15, 0, 0.3, d - 0.6)): r.mb.box((cx, cy, H + 0.22), (sx, sy, 0.46), r.m('Trim'), uv_scale=2)
    def merlon(x, y): r.mb.box((x, y, H + 0.70), (0.5 if abs(y) > d / 2 - 0.3 else 0.28, 0.28 if abs(y) > d / 2 - 0.3 else 0.5, 0.5), r.m('Trim'), uv_scale=2); r.mb.cyl((x, y, H + 0.95), (x, y, H + 1.2), 0.17, 0.02, r.m('Trim'), 4)
    m_ = int(w / 1.25)
    for i in range(m_ + 1):
        for s in (-1, 1): merlon(-w / 2 + 0.25 + (w - 0.5) * i / m_, s * (d / 2 - 0.15))
    m_ = int(d / 1.25)
    for i in range(1, m_):
        for s in (-1, 1): merlon(s * (w / 2 - 0.15), -d / 2 + 0.25 + (d - 0.5) * i / m_)
    if turret:
        tz = H + 0.4; r.mb.box((0, -d / 2 + 1.35, tz + 1.5), (2.4, 2.1, 3.4), r.m('Limewash'), uv_scale=3); r.mb.box((0, -d / 2 + 1.35, tz + 3.25), (2.7, 2.4, 0.2), r.m('Trim'))
        for sx in (-1, 1):
            for sy in (-1, 1): r.mb.box((sx * 0.95, -d / 2 + 1.35 + sy * 0.8, tz + 4.0), (0.35, 0.35, 1.4), r.m('Trim'), uv_scale=1.5)
        r.mb.lathe((0, -d / 2 + 1.35, tz + 3.72), [(0.42, 0.0), (0.36, 0.12), (0.26, 0.38), (0.10, 0.52)], r.m('Copper'), 12); r.mb.box((0, -d / 2 + 1.35, tz + 4.32), (2.2, 0.12, 0.14), r.m('Wood'))
        r.mb.box((0, -d / 2 + 1.35, tz + 4.75), (2.7, 2.4, 0.18), r.m('Trim')); r.mb.cyl((0, -d / 2 + 1.35, tz + 4.84), (0, -d / 2 + 1.35, tz + 6.1), 1.5, 0.05, r.m('RoofTile'), 4)
        r.mb.cyl((0, -d / 2 + 0.29, tz + 2.1), (0, -d / 2 + 0.20, tz + 2.1), 0.72, 0.72, r.m('Marble'), 20); r.mb.cyl((0, -d / 2 + 0.21, tz + 2.1), (0, -d / 2 + 0.16, tz + 2.1), 0.60, 0.60, r.m('FlowerWhite'), 20)
        for i in range(12): a = i * math.pi / 6; r.mb.box((0.5 * math.sin(a), -d / 2 + 0.15, tz + 2.1 + 0.5 * math.cos(a)), (0.05, 0.03, 0.12), r.m('Dark'), (0, a, 0))
        r.mb.box((0.13, -d / 2 + 0.14, tz + 2.18), (0.06, 0.03, 0.38), r.m('Dark'), (0, 1.0, 0))
        armillary(r, 0, -d / 2 + 1.35, tz + 6.5, 0.3, 'Gold', 0.12)
    elif cross: r.mb.box((0, -d / 2 + 0.15, H + 1.9), (0.14, 0.14, 1.5), r.m('Trim')); r.mb.box((0, -d / 2 + 0.15, H + 2.2), (0.8, 0.14, 0.14), r.m('Trim')); r.mb.box((0, -d / 2 + 0.15, H + 0.85), (0.9, 0.34, 0.8), r.m('Trim'), uv_scale=2)
    else: [armillary(r, s * (w / 2 - 0.3), -d / 2 + 0.3, H + 1.75, 0.42, 'Gold', 0.35) for s in (-1, 1)]
    r.build(name + '_Roof'); leaf(name, dw / 2, dh - F0, 'Wood'); META['buildings'][name] = meta


def chapel(name='Chapel_Small'):
    w, d, H, th = 8.0, 13.0, 6.0, 0.5; dw, dh = 1.6, 2.9; ix = w / 2 - th
    o = obj(); shell(o, w, d, 0, H, 'Plaster', [(0, dw, dh)], th)
    o.mb.box((0, 0, -1.52), (w + 0.2, d + 0.2, 2.96), o.m('Stone'), uv_scale=3.0)
    pierced(o, 'Stone', -w / 2 - 0.1, w / 2 + 0.1, 0.1, -0.04, 0.5, [(0, dw + 0.7, 0.5)], 'x', -d / 2 - 0.1, 3.0); pierced(o, 'Stone', -w / 2 - 0.1, w / 2 + 0.1, 0.1, -0.04, 0.5, (), 'x', d / 2 + 0.1, 3.0)
    for s in (-1, 1): pierced(o, 'Stone', -d / 2, d / 2, 0.1, -0.04, 0.5, (), 'y', s * (w / 2 + 0.1), 3.0)
    for sx in (-1, 1):
        for sy in (-1, 1): o.mb.box((sx * (w / 2 - 0.12), sy * (d / 2 - 0.12), H / 2), (0.4, 0.4, H), o.m('Trim'), uv_scale=2.0)
    o.mb.box((0, 0, F0 - 0.06), (w - th, d - th, 0.12), o.m('Slab'), uv_scale=4.0); doorway(o, dw, dh, d, th, 'Marble')
    y = -d / 2 - 0.13
    for s in (-1, 1): twisted(o, s * (dw / 2 + 0.33), y, 0.1, dh, 0.12)
    o.mb.torus((0, y, dh + 0.06), dw / 2 + 0.33, 0.10, o.m('Marble'), 14, 6, arc=math.pi, rot=(math.pi / 2, 0, 0)); cross_of_christ(o, 0, -d / 2 - 0.03, dh + 0.55, 0.55)
    o.mb.torus((0, -d / 2 - 0.02, 5.0), 0.62, 0.12, o.m('Marble'), 18, 6, rot=(math.pi / 2, 0, 0)); o.mb.cyl((0, -d / 2 + 0.02, 5.0), (0, -d / 2 - 0.03, 5.0), 0.58, 0.58, o.m('Dark'), 18)
    for y in (-3.2, 0.4, 4.0):
        for s in (-1, 1): frame_window(o, s * w / 2, y, 4.0, 0.7, 1.6, 'plain', stone='Trim', nx=s, ny=0); inner_window(o, s * w / 2, y, 4.0, (s, 0), 0.7, 1.6, th)
    for s in (-1, 1):
        for y in (-5.0, -1.4, 2.2, 5.6): o.mb.box((s * (w / 2 + 0.22), y, 1.6), (0.5, 0.55, 3.2), o.m('Trim'), uv_scale=2) if abs(y) < 5.9 else None
    o.build(name + '_L0')
    r = obj(); P['roof'](r, 0, 0, H, w, d, 2.9, 0.4, r.m('RoofTile'), r.m('Plaster'), 'y')
    b0 = H + 2.0; r.mb.box((0, -d / 2 + 0.2, b0 + 0.6), (2.0, 0.55, 1.5), r.m('Plaster'), uv_scale=3)      # the bellcote over the front
    for s in (-1, 1): r.mb.box((s * 0.72, -d / 2 + 0.2, b0 + 2.0), (0.5, 0.55, 1.4), r.m('Trim'), uv_scale=1.5)
    r.mb.box((0, -d / 2 + 0.2, b0 + 2.8), (2.2, 0.7, 0.22), r.m('Trim')); r.mb.cyl((0, -d / 2 + 0.2, b0 + 2.9), (0, -d / 2 + 0.2, b0 + 3.6), 0.85, 0.05, r.m('Trim'), 4)
    r.mb.lathe((0, -d / 2 + 0.2, b0 + 1.75), [(0.34, 0.0), (0.29, 0.1), (0.2, 0.34), (0.08, 0.46)], r.m('Copper'), 12); r.mb.box((0, -d / 2 + 0.2, b0 + 2.3), (1.0, 0.1, 0.12), r.m('Wood'))
    r.mb.box((0, -d / 2 + 0.2, b0 + 3.95), (0.09, 0.09, 0.8), r.m('Iron')); r.mb.box((0, -d / 2 + 0.2, b0 + 4.08), (0.46, 0.09, 0.09), r.m('Iron'))
    r.build(name + '_Roof'); leaf(name, dw / 2, dh - F0, 'Wood')
    META['buildings'][name] = {'size': [w, d], 'inner': [-ix, -d / 2 + th, ix, d / 2 - th], 'levels': [F0], 'height': H, 'door': [0.0, dw, dh], 'stairs': [], 'type': 'chapel', 'doors': [{'x': -dw / 2, 'w': dw / 2, 'h': dh, 'dir': 1}, {'x': dw / 2, 'w': dw / 2, 'h': dh, 'dir': -1}]}


def works(name, w=10.0, d=8.0, wall='Stone', lift=False):
    """A workshop or store of one tall room, with doors a cart goes in at."""
    H, th = 4.4, 0.4; dw, dh = 2.6, 3.1; ix = w / 2 - th
    o = obj(); shell(o, w, d, 0, H, wall, [(0, dw, dh)], th)
    o.mb.box((0, 0, -1.52), (w + 0.1, d + 0.1, 2.96), o.m('Stone'), uv_scale=3.0)
    for sx in (-1, 1):
        for sy in (-1, 1): o.mb.box((sx * (w / 2 - 0.13), sy * (d / 2 - 0.13), H / 2), (0.36, 0.36, H), o.m('Trim'), uv_scale=2.0)
    o.mb.box((0, 0, F0 - 0.06), (w - th, d - th, 0.12), o.m('Slab'), uv_scale=4.0); doorway(o, dw, dh, d, th, 'Wood')
    o.mb.box((0, -d / 2 - 0.09, dh + 0.24), (dw + 1.0, 0.18, 0.26), o.m('Wood'), uv_scale=1.5)
    n = int(w / 3.3)
    for q in range(n):
        x = -w / 2 + w * (q + 0.5) / n
        if abs(x) > 2.0: frame_window(o, x, -d / 2, 2.6, 0.9, 0.8, 'plain', stone='Wood'); inner_window(o, x, -d / 2, 2.6, (0, -1), 0.9, 0.8, th)
        frame_window(o, x, d / 2, 2.8, 0.9, 0.7, 'plain', stone='Wood', ny=1); inner_window(o, x, d / 2, 2.8, (0, 1), 0.9, 0.7, th)
    for x in (-w / 4, w / 4): o.mb.box((x, 0, H - 0.2), (0.24, d - 0.5, 0.28), o.m('Wood'), uv_scale=1.5)
    o.build(name + '_L0')
    r = obj(); P['roof'](r, 0, 0, H, w, d, 2.5, 0.45, r.m('RoofTile'), r.m('Plaster'), 'x')
    if lift: r.mb.box((0, -d / 2 - 0.55, H + 0.55), (0.18, 1.5, 0.18), r.m('Wood')); r.mb.cyl((0, -d / 2 - 1.1, H + 0.42), (0, -d / 2 - 1.1, H - 0.9), 0.02, 0.02, r.m('OldRope'), 5); r.mb.torus((0, -d / 2 - 1.1, H + 0.36), 0.12, 0.035, r.m('Iron'), 10, 5, rot=(0, math.pi / 2, 0))
    r.mb.box((w * 0.3, d * 0.18, H + 2.2), (0.8, 0.8, 2.4), r.m('Stone'), uv_scale=2); r.mb.box((w * 0.3, d * 0.18, H + 3.42), (0.98, 0.98, 0.12), r.m('Trim'))
    r.build(name + '_Roof'); leaf(name, dw / 2, dh - F0, 'Wood')
    META['buildings'][name] = {'size': [w, d], 'inner': [-ix, -d / 2 + th, ix, d / 2 - th], 'levels': [F0], 'height': H, 'door': [0.0, dw, dh], 'stairs': [], 'type': 'house', 'works': True, 'doors': [{'x': -dw / 2, 'w': dw / 2, 'h': dh, 'dir': 1}, {'x': dw / 2, 'w': dw / 2, 'h': dh, 'dir': -1}]}


# ============================================================================ pieces
def piece(name, draw, boxes=(), h=1.0, fluffy=None):
    o = obj(); draw(o)
    if fluffy: o.rules = [(0, len(o.mb.v), fluffy, 0.75, False)]
    ob = o.build(name); vs = [v.co for v in ob.data.vertices]
    META['pieces'][name] = {'size': [round(max(v[i] for v in vs) - min(v[i] for v in vs), 2) for i in range(3)], 'min': [round(min(v[i] for v in vs), 2) for i in range(3)], 'boxes': [list(b) for b in boxes]}

def octagon(o, r0, r1, z0, z1, mat, seg=8, inner=None):
    """A stone basin's wall: outside radius r0 below, r1 above; hollow to `inner`."""
    off = math.pi / seg
    def ring(r, z): return [V(r * math.cos(off + math.tau * i / seg), r * math.sin(off + math.tau * i / seg), z) for i in range(seg)]
    rings = [ring(r0, z0), ring(r1, z1)] + ([ring(inner, z1), ring(inner, z0 + 0.1)] if inner else [])
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg; ids = [o.mb.add_v(p) for p in (a[i], a[j], b[j], b[i])]; L_ = (a[i] - a[j]).length / 1.5; o.mb.face(ids, [(0, 0), (L_, 0), (L_, (a[i] - b[i]).length / 1.5), (0, (a[i] - b[i]).length / 1.5)], o.m(mat), False)

def disc(o, r, z, mat, seg=16):
    c = o.mb.add_v(V(0, 0, z)); rim = [o.mb.add_v(V(r * math.cos(math.tau * i / seg), r * math.sin(math.tau * i / seg), z)) for i in range(seg)]
    for i in range(seg): o.mb.face([c, rim[i], rim[(i + 1) % seg]], [(0.5, 0.5), (0, 0), (1, 0)], o.m(mat), False)

def jet(o, a, out, drop, r=0.022):
    """Water from a spout: an arc that thins as it falls."""
    a = Vector(a); d = Vector((out[0], out[1], 0)); o.mb.tube([a + d * t + V(0, 0, -drop * t * t) for t in [k / 7 for k in range(8)]], [r * (1 - 0.25 * k / 7) for k in range(8)], o.m('FountainWater'), 6)

def steps_round(o, rs, h, mat='Stone', seg=8):
    for i, r in enumerate(rs): o.mb.cyl((0, 0, i * h - (0.35 if i == 0 else 0)), (0, 0, (i + 1) * h), r, r, o.m(mat), seg, uv_scale=2.0)

def leaves(o, c, r, mat='Leaves', n=7, seed=1, flat=0.8):
    q = random.Random(seed)
    for k in range(n): a = k * 2.4; f = 0.62 * math.sqrt((k + 0.5) / n); blob(o, (c[0] + r * f * math.cos(a), c[1] + r * f * math.sin(a), c[2] + r * 0.42 * (q.random() - 0.4)), (r * 0.62, r * 0.62, r * 0.55 * flat / 0.8), mat, seed + k, 0.16)

def wheel(o, c, r, ax=0):
    o.mb.torus(c, r, 0.045, o.m('Wood'), 16, 5, rot=(0, math.pi / 2, 0)); o.mb.cyl((c[0] - 0.09, c[1], c[2]), (c[0] + 0.09, c[1], c[2]), 0.075, 0.075, o.m('Wood'), 8)
    for k in range(5): a = k * math.pi / 5; o.mb.box(c, (0.035, 0.05, 2 * r - 0.04), o.m('Wood'), (a, 0, 0))

def barrel_(o, x, y, z=0.0, s=1.0, lying=0.0, mat='Wood'):
    pr = [(0.001, 0.0), (0.26, 0.0), (0.335, 0.28), (0.345, 0.45), (0.335, 0.62), (0.26, 0.90), (0.24, 0.90), (0.24, 0.87), (0.001, 0.87)]
    rot = (math.pi / 2, 0, lying) if lying else (0, 0, 0)
    if lying: z += 0.345 * s
    c = (x, y, z) if not lying else tuple(V(x, y, z) - Matrix.Rotation(lying, 3, 'Z') @ V(0, -0.45 * s, 0))
    o.mb.lathe(c, [(a * s, b * s) for a, b in pr], o.m(mat), 14, rot=rot)
    for b, r in ((0.10, 0.293), (0.27, 0.338), (0.63, 0.338), (0.80, 0.293)):
        cc = V(0, 0, b * s); cc = Vector(c) + (rot_matrix(rot).to_3x3() @ cc); o.mb.torus(tuple(cc), r * s, 0.014, o.m('Iron'), 14, 4, rot=rot)

def crate_(o, x, y, z, s, rot=0.0, h=None):
    h = h or s; o.mb.box((x, y, z + h / 2), (s, s, h), o.m('Wood'), (0, 0, rot), 1.0); R = Matrix.Rotation(rot, 3, 'Z')
    for sx in (-1, 1):
        for sy in (-1, 1): q = R @ V(sx * s / 2, sy * s / 2, 0); o.mb.box((x + q.x, y + q.y, z + h / 2), (0.07, 0.07, h + 0.02), o.m('Door'), (0, 0, rot))

def awning_stall(o, col, goods):
    W_, D_ = 2.9, 1.5
    for sx in (-1, 1):
        o.mb.cyl((sx * 1.35, -0.75, 0), (sx * 1.35, -0.75, 2.19), 0.05, 0.045, o.m('Wood'), 7); o.mb.cyl((sx * 1.35, 0.65, 0), (sx * 1.35, 0.65, 2.50), 0.05, 0.045, o.m('Wood'), 7)
        o.mb.box((sx * 1.35, -0.05, 2.29), (0.05, 1.5, 0.05), o.m('Wood'), (0.212, 0, 0))
    for y, z in ((-0.75, 2.17), (0.65, 2.48)): o.mb.box((0, y, z), (2.8, 0.05, 0.05), o.m('Wood'))
    n = 7                                                            # a striped cloth, sagging a little, with a scalloped edge
    def P_(i, j): u = i / n; v = j / 4; return V(-1.55 + 3.1 * u, -1.05 + 1.95 * v, 2.22 + 0.42 * v - 0.10 * math.sin(math.pi * u * 3.5) ** 2 * 0.35 - 0.05 * math.sin(math.pi * v))
    for i in range(n):
        for j in range(4):
            a = [P_(i, j), P_(i + 1, j), P_(i + 1, j + 1), P_(i, j + 1)]; m_ = col if i % 2 == 0 else 'Linen'
            quad(o, [p + V(0, 0, 0.012) for p in a], m_); quad(o, [p - V(0, 0, 0.012) for p in reversed(a)], m_)
        a = P_(i, 0); b = P_(i + 1, 0); m_ = col if i % 2 == 0 else 'Linen'; f = [a, b, b - V(0, 0, 0.16), (a + b) / 2 - V(0, 0, 0.26), a - V(0, 0, 0.16)]
        for q in (f, list(reversed(f))): ids = [o.mb.add_v(p + V(0, -0.015 if q is f else 0.0, 0)) for p in (reversed(q) if q is f else q)]; o.mb.face(ids[::-1] if q is f else ids[::-1], [(0, 0)] * 5, o.m(m_), False)
    o.mb.box((0, -0.45, 0.82), (2.7, 0.95, 0.07), o.m('Wood'), (0.10, 0, 0), 1.5)
    for sx in (-1.2, 0, 1.2): o.mb.box((sx, -0.75, 0.38), (0.07, 0.07, 0.76), o.m('Wood')); o.mb.box((sx, -0.12, 0.42), (0.07, 0.07, 0.84), o.m('Wood'))
    q = random.Random(len(col) + len(goods))
    Z_ = lambda y: 0.86 + (y + 0.45) * 0.10
    if goods == 'fruit':
        for k in range(6):
            x = -1.12 + k * 0.45; m_ = ['Orange', 'Produce2', 'Produce3', 'Produce4', 'Orange', 'Produce2'][k]
            for y in (-0.66, -0.26): basket(o, x, y, Z_(y), 0.19, 0.14); [blob(o, (x + 0.09 * math.cos(e * 1.26), y + 0.09 * math.sin(e * 1.26), Z_(y) + 0.15), (0.065,) * 3, m_, e, 0.05) for e in range(5)]; blob(o, (x, y, Z_(y) + 0.2), (0.065,) * 3, m_, 9, 0.05)
    elif goods == 'fish':
        for k in range(9):
            for y in (-0.72, -0.46, -0.20): fish(o, -1.18 + k * 0.295, y, Z_(y) + 0.045, 1.3 + 0.2 * (q.random() - 0.5), k)
        for x in (-0.7, 0.7): basket(o, x, 0.45, 0, 0.28, 0.3); [fish(o, x + 0.05 * (e - 1), 0.45, 0.28 + 0.03 * e, e * 1.1, e) for e in range(3)]
    elif goods == 'cloth':
        for k in range(8): x = -1.15 + k * 0.33; o.mb.cyl((x, -0.78, Z_(-0.45) + 0.09), (x, -0.12, Z_(-0.45) + 0.12), 0.085, 0.085, o.m(['Red', 'Blue', 'Linen', 'Cloth', 'Ochre', 'ShutterGreen', 'Wool', 'BlueBand'][k]), 10)
        for k in range(3): x = -0.8 + k * 0.8; o.mb.box((x, 0.62, 1.95), (0.62, 0.03, 1.15), o.m(['Red', 'Ochre', 'Blue'][k]))
    elif goods == 'pots':
        for k in range(6): x = -1.1 + k * 0.44; jar(o, x, -0.58, Z_(-0.58), 0.40 + 0.08 * (k % 2), 'Terracotta'); bowl(o, x + 0.04, -0.18, Z_(-0.18) + 0.01, 0.15, ['Clay', 'FlowerWhite', 'Terracotta'][k % 3])
        jar(o, -1.0, 0.45, 0, 1.0, 'Terracotta'); jar(o, 0.95, 0.42, 0, 1.1, 'Clay')
    elif goods == 'bread':
        for k in range(7): x = -1.1 + k * 0.37; [loaf(o, x, y, Z_(y), k + e) for e, y in enumerate((-0.7, -0.45, -0.2))]
        for x in (-0.9, 0.9): blob(o, (x, 0.45, 0.28), (0.28, 0.24, 0.3), 'Linen', 3, 0.12)


def pieces():
    # ---- water
    def fountain_big(o):
        steps_round(o, (3.35, 2.95), 0.16); octagon(o, 2.55, 2.62, 0.30, 1.02, 'Marble', 8, 2.28); octagon(o, 2.70, 2.70, 0.94, 1.06, 'Trim', 8, 2.24); disc(o, 2.3, 0.84, 'FountainWater', 8)
        for i in range(8): a = math.pi / 8 + math.tau * i / 8; o.mb.box((2.56 * math.cos(a), 2.56 * math.sin(a), 0.68), (0.34, 0.34, 0.76), o.m('Trim'), (0, 0, a), 1)
        o.mb.lathe((0, 0, 0.3), [(0.62, 0), (0.62, 0.35), (0.42, 0.5), (0.34, 0.9), (0.36, 1.35), (0.5, 1.5)], o.m('Marble'), 12); o.mb.lathe((0, 0, 1.75), [(0.30, 0.0), (0.7, 0.10), (1.12, 0.26), (1.20, 0.38), (1.12, 0.38), (0.95, 0.27), (0.001, 0.22)], o.m('Marble'), 20)
        disc_z = 2.05; c = o.mb.add_v(V(0, 0, disc_z)); rim = [o.mb.add_v(V(1.06 * math.cos(math.tau * i / 20), 1.06 * math.sin(math.tau * i / 20), disc_z)) for i in range(20)]; [o.mb.face([c, rim[i], rim[(i + 1) % 20]], [(0, 0)] * 3, o.m('FountainWater'), False) for i in range(20)]
        twisted(o, 0, 0, 2.1, 3.1, 0.17); armillary(o, 0, 0, 3.75, 0.42, 'Gold', 0.15)
        for i in range(4):
            a = math.pi / 4 + i * math.pi / 2; blob(o, (0.42 * math.cos(a), 0.42 * math.sin(a), 1.62), (0.13, 0.13, 0.14), 'Marble', i, 0.05); jet(o, (0.52 * math.cos(a), 0.52 * math.sin(a), 1.62), (0.75 * math.cos(a), 0.75 * math.sin(a)), 0.78, 0.028)
            for e in (-0.35, 0.35): b = a + e; jet(o, (1.17 * math.cos(b), 1.17 * math.sin(b), 2.11), (0.45 * math.cos(b), 0.45 * math.sin(b)), 1.26, 0.018)
    piece('fountain_big', fountain_big, [(-3.1, -1.35, 3.1, 1.35, 1.0), (-1.35, -3.1, 1.35, 3.1, 1.0), (-2.4, -2.4, 2.4, 2.4, 1.0)])
    def fountain_wall(o):                                             # a chafariz: the town's water, from spouts in a wall
        o.mb.box((0, 0.55, 1.45), (6.4, 0.7, 3.5), o.m('Trim'), uv_scale=2.4); o.mb.box((0, 0.55, 3.26), (6.8, 0.95, 0.2), o.m('Marble'), uv_scale=2); o.mb.box((0, 0.55, 0.05), (6.8, 1.0, 0.5), o.m('Stone'), uv_scale=2)
        for x in (-3.0, -1.0, 1.0, 3.0): o.mb.box((x, 0.17, 1.7), (0.36, 0.16, 2.9), o.m('Marble'), uv_scale=1.5)
        for x in (-3.0, 3.0): o.mb.box((x, 0.55, 3.62), (0.4, 0.4, 0.52), o.m('Marble')); o.mb.cyl((x, 0.55, 3.88), (x, 0.55, 4.4), 0.25, 0.03, o.m('Marble'), 4)
        o.mb.cyl((0, 0.86, 3.3), (0, 0.24, 3.3), 1.05, 1.05, o.m('Trim'), 24); shield(o, 0, 0.23, 3.62, 0.95)
        o.mb.box((0, -0.55, 0.36), (5.9, 0.16, 0.86), o.m('Marble'), uv_scale=2)
        for s in (-1, 1): o.mb.box((s * 2.87, -0.18, 0.36), (0.16, 0.9, 0.86), o.m('Marble'), uv_scale=2)
        o.mb.box((0, -0.55, 0.80), (6.1, 0.26, 0.08), o.m('Trim')); quad(o, [(-2.8, -0.48, 0.66), (2.8, -0.48, 0.66), (2.8, 0.2, 0.66), (-2.8, 0.2, 0.66)], 'FountainWater')
        for x in (-2.0, 0.0, 2.0): o.mb.torus((x, 0.18, 1.55), 0.26, 0.05, o.m('Marble'), 14, 5, rot=(math.pi / 2, 0, 0)); blob(o, (x, 0.16, 1.55), (0.17, 0.11, 0.19), 'Marble', 3, 0.05); o.mb.cyl((x, 0.10, 1.5), (x, -0.06, 1.48), 0.035, 0.03, o.m('Copper'), 8); jet(o, (x, -0.06, 1.48), (0, -0.22), 0.8, 0.026)
        o.mb.box((0, -1.1, -0.06), (6.6, 1.1, 0.2), o.m('Stone'), uv_scale=2)
    piece('fountain_wall', fountain_wall, [(-3.3, -0.7, 3.3, 1.0, 3.3)])
    def fountain_small(o):
        steps_round(o, (1.85,), 0.14); octagon(o, 1.25, 1.35, 0.1, 0.78, 'Trim', 8, 1.12); disc(o, 1.13, 0.62, 'FountainWater', 8)
        o.mb.lathe((0, 0, 0.1), [(0.34, 0), (0.26, 0.4), (0.20, 1.2), (0.28, 1.35), (0.28, 1.5), (0.001, 1.75)], o.m('Marble'), 10)
        for a in (0.0, math.pi / 2, math.pi, 1.5 * math.pi): o.mb.cyl((0.2 * math.cos(a), 0.2 * math.sin(a), 1.3), (0.4 * math.cos(a), 0.4 * math.sin(a), 1.28), 0.03, 0.025, o.m('Copper'), 7); jet(o, (0.4 * math.cos(a), 0.4 * math.sin(a), 1.28), (0.4 * math.cos(a), 0.4 * math.sin(a)), 0.64)
    piece('fountain_small', fountain_small, [(-1.35, -0.75, 1.35, 0.75, 0.78), (-0.75, -1.35, 0.75, 1.35, 0.78), (-1.1, -1.1, 1.1, 1.1, 0.78)])
    def wellhead(o):
        o.mb.cyl((0, 0, -0.2), (0, 0, 0.12), 1.5, 1.5, o.m('Stone'), 12, uv_scale=2); octagon(o, 0.92, 0.88, 0.1, 0.92, 'Stone', 12, 0.66); o.mb.torus((0, 0, 0.94), 0.79, 0.12, o.m('Trim'), 16, 6); disc(o, 0.67, 0.34, 'Dark', 12)
        for s in (-1, 1): o.mb.box((s * 0.98, 0, 1.15), (0.16, 0.16, 2.3), o.m('Wood'), uv_scale=1)
        o.mb.box((0, 0, 2.32), (2.3, 0.18, 0.18), o.m('Wood'), uv_scale=1); o.mb.cyl((-0.92, 0, 1.75), (0.92, 0, 1.75), 0.08, 0.08, o.m('Wood'), 8); o.mb.cyl((0, 0, 1.68), (0, 0, 1.05), 0.018, 0.018, o.m('OldRope'), 5); o.mb.cyl((0, 0, 0.76), (0, 0, 1.03), 0.13, 0.16, o.m('Wood'), 10); o.mb.box((1.14, 0, 1.6), (0.04, 0.06, 0.36), o.m('Iron'))
    piece('wellhead', wellhead, [(-1.05, -0.95, 1.05, 0.95, 1.0)])
    def lavadouro(o):                                                 # where the washing is done
        for (x, y, sx, sy) in ((0, -1.05, 5.0, 0.3), (0, 1.05, 5.0, 0.3), (-2.35, 0, 0.3, 1.8), (2.35, 0, 0.3, 1.8), (0, 0, 0.24, 1.8)): o.mb.box((x, y, 0.32), (sx, sy, 0.9), o.m('Trim'), uv_scale=1.5)
        for s in (-1, 1): quad(o, [(s * 1.18 - 1.06, -0.9, 0.6), (s * 1.18 + 1.06, -0.9, 0.6), (s * 1.18 + 1.06, 0.9, 0.6), (s * 1.18 - 1.06, 0.9, 0.6)], 'FountainWater'); [o.mb.box((s * 1.18 + e * 0.62, -1.12, 0.80), (0.8, 0.5, 0.07), o.m('Trim'), (0.25, 0, 0)) for e in (-1, 1)]
        for x in (-2.35, 2.35):
            for y in (-1.5, 1.5): o.mb.box((x, y, 1.25), (0.16, 0.16, 2.6), o.m('Wood'), uv_scale=1)
        for y in (-1.5, 1.5): o.mb.box((0, y, 2.55), (5.1, 0.16, 0.16), o.m('Wood'), uv_scale=1)
        P['roof'](o, 0, 0, 2.62, 5.0, 3.0, 0.95, 0.35, o.m('RoofTile'), None, 'x'); blob(o, (-1.5, -1.0, 0.92), (0.2, 0.14, 0.09), 'Linen', 3, 0.2); blob(o, (0.7, -1.02, 0.92), (0.2, 0.14, 0.09), 'Blue', 5, 0.2); basket(o, 2.0, -1.9, 0, 0.26, 0.24); blob(o, (2.0, -1.9, 0.26), (0.2, 0.2, 0.1), 'Linen', 7, 0.15)
    piece('lavadouro', lavadouro, [(-2.55, -1.25, 2.55, 1.25, 0.8), (-2.45, -1.6, -2.25, -1.4, 2.5), (2.25, -1.6, 2.45, -1.4, 2.5), (-2.45, 1.4, -2.25, 1.6, 2.5), (2.25, 1.4, 2.45, 1.6, 2.5)])
    piece('trough', lambda o: ([o.mb.box((x, y, 0.3), (sx, sy, 0.62), o.m('Trim'), uv_scale=1.5) for (x, y, sx, sy) in ((0, -0.31, 2.4, 0.13), (0, 0.31, 2.4, 0.13), (-1.14, 0, 0.13, 0.5), (1.14, 0, 0.13, 0.5))], quad(o, [(-1.1, -0.27, 0.5), (1.1, -0.27, 0.5), (1.1, 0.27, 0.5), (-1.1, 0.27, 0.5)], 'FountainWater')), [(-1.2, -0.38, 1.2, 0.38, 0.62)])
    # ---- what closes the gap between two houses that do not quite meet (Stage 2.37): a metre wide, drawn out or in to fit; and the same with a door to the yard in it
    def infill(o, gate=False):
        z = 1.75
        o.mb.box((0, 0, (z - 1.2) / 2), (1.0, 0.26, z + 1.2), o.m('Limewash'), uv_scale=1.5); o.mb.box((0, 0, -0.4), (1.0, 0.32, 1.5), o.m('Trim'), uv_scale=1.5)
        for s_ in (-1, 1): quad(o, [(-0.5, s_ * 0.24, z - 0.02), (0.5, s_ * 0.24, z - 0.02), (0.5, 0, z + 0.14), (-0.5, 0, z + 0.14)] if s_ < 0 else [(0.5, 0.24, z - 0.02), (-0.5, 0.24, z - 0.02), (-0.5, 0, z + 0.14), (0.5, 0, z + 0.14)], 'RoofTile')
        o.mb.box((0, 0, z - 0.03), (1.0, 0.46, 0.05), o.m('RoofTile'))
        if gate:
            o.mb.box((0, -0.14, 0.85), (0.78, 0.05, 1.5), o.m('Wood'), uv_scale=1)
            for h_ in (0.4, 1.3): o.mb.box((0, -0.17, h_), (0.74, 0.03, 0.09), o.m('Wood'))
    piece('infill', lambda o: infill(o), [(-0.5, -0.15, 0.5, 0.15, 1.9)]); piece('infill_gate', lambda o: infill(o, True), [(-0.5, -0.17, 0.5, 0.15, 1.9)])
    # ---- stone and rest
    piece('bench_stone', lambda o: (o.mb.box((0, 0, 0.44), (1.9, 0.48, 0.12), o.m('Marble'), uv_scale=1.5), [o.mb.box((s * 0.68, 0, 0.18), (0.24, 0.40, 0.42), o.m('Trim'), uv_scale=1) for s in (-1, 1)]), [(-0.95, -0.24, 0.95, 0.24, 0.5)])
    piece('bench_wood', lambda o: ([o.mb.box((0, y, 0.45), (1.8, 0.17, 0.05), o.m('Wood'), uv_scale=1) for y in (-0.10, 0.09)], [(o.mb.box((s * 0.72, 0, 0.21), (0.07, 0.36, 0.42), o.m('Wood')), o.mb.box((s * 0.72, 0.22, 0.60), (0.06, 0.05, 0.66), o.m('Wood'), (-0.14, 0, 0))) for s in (-1, 1)], o.mb.box((0, 0.245, 0.80), (1.8, 0.04, 0.22), o.m('Wood'), (-0.14, 0, 0), 1)), [(-0.9, -0.2, 0.9, 0.3, 0.5)])
    def cruzeiro(o):
        for i, s in enumerate((2.7, 2.0, 1.3)): o.mb.box((0, 0, 0.11 + i * 0.22 - (0.2 if i == 0 else 0)), (s, s, 0.22 + (0.4 if i == 0 else 0)), o.m('Stone'), uv_scale=2)
        o.mb.box((0, 0, 0.92), (0.6, 0.6, 0.55), o.m('Marble'), uv_scale=1); o.mb.cyl((0, 0, 1.2), (0, 0, 3.4), 0.15, 0.12, o.m('Marble'), 8); o.mb.box((0, 0, 3.45), (0.4, 0.4, 0.14), o.m('Marble')); o.mb.box((0, 0, 4.1), (0.16, 0.14, 1.2), o.m('Marble')); o.mb.box((0, 0, 4.25), (0.86, 0.14, 0.16), o.m('Marble'))
        for (x, z) in ((-0.46, 4.25), (0.46, 4.25), (0, 4.73)): blob(o, (x, 0, z), (0.12, 0.09, 0.12), 'Marble', 1, 0.0)
    piece('cruzeiro', cruzeiro, [(-1.35, -1.35, 1.35, 1.35, 0.25), (-1.0, -1.0, 1.0, 1.0, 0.45), (-0.65, -0.65, 0.65, 0.65, 3.0)])
    def pelourinho(o):                                                # the pillory of a town that has its charter
        steps_round(o, (2.0, 1.55, 1.1), 0.2); o.mb.lathe((0, 0, 0.6), [(0.42, 0), (0.42, 0.18), (0.24, 0.32)], o.m('Marble'), 8); twisted(o, 0, 0, 0.9, 3.7, 0.18); o.mb.lathe((0, 0, 3.75), [(0.2, 0), (0.4, 0.16), (0.4, 0.42), (0.2, 0.52), (0.001, 0.54)], o.m('Marble'), 8)
        for a in (0, math.pi / 2): o.mb.box((0, 0, 4.0), (1.5, 0.05, 0.05), o.m('Iron'), (0, 0, a))
        armillary(o, 0, 0, 4.85, 0.36, 'Gold', 0.2)
    piece('pelourinho_stone', pelourinho, [(-1.9, -0.8, 1.9, 0.8, 0.2), (-0.8, -1.9, 0.8, 1.9, 0.2), (-1.5, -1.0, 1.5, 1.0, 0.4), (-1.05, -1.05, 1.05, 1.05, 0.6), (-0.4, -0.4, 0.4, 0.4, 4.0)])
    piece('bollard', lambda o: o.mb.lathe((0, 0, -0.1), [(0.2, 0), (0.19, 0.6), (0.23, 0.66), (0.21, 0.78), (0.001, 0.88)], o.m('Trim'), 10), [(-0.2, -0.2, 0.2, 0.2, 0.8)])
    piece('mounting_block', lambda o: [o.mb.box((-0.24 * i, 0, 0.12 + 0.24 * i), (0.95 - 0.48 * i, 0.6, 0.24), o.m('Stone'), uv_scale=1.5) for i in range(2)], [(-0.5, -0.3, 0.5, 0.3, 0.45)])
    # ---- green
    def orange_tree(o):
        o.mb.cyl((0, 0, 0), (0.03, 0.02, 1.5), 0.10, 0.07, o.m('Bark'), 8)
        for a in (0.3, 2.4, 4.4): o.mb.cyl((0.03, 0.02, 1.35), (0.5 * math.cos(a), 0.5 * math.sin(a), 2.0), 0.05, 0.03, o.m('Bark'), 6)
        leaves(o, (0, 0, 2.45), 1.25, 'FoliageOak', 9, 5, 1.0)
        for k in range(16): a = k * 2.4; z = 1.95 + 0.075 * k; r = 1.12 * math.sqrt(max(0.05, 1 - ((z - 2.45) / 0.95) ** 2)); blob(o, (r * math.cos(a), r * math.sin(a), z), (0.075,) * 3, 'Orange', k, 0.0)
    piece('orange_tree', orange_tree, [(-0.2, -0.2, 0.2, 0.2, 2.0)])
    piece('tree_bed', lambda o: ([o.mb.box((x, y, 0.12), (sx, sy, 0.44), o.m('Trim'), uv_scale=1.5) for (x, y, sx, sy) in ((0, -0.8, 1.8, 0.2), (0, 0.8, 1.8, 0.2), (-0.8, 0, 0.2, 1.4), (0.8, 0, 0.2, 1.4))], o.mb.box((0, 0, 0.05), (1.44, 1.44, 0.4), o.m('Soil'))), [(-0.9, -0.9, 0.9, 0.9, 0.34)])
    def hedge(o, L_=3.0, h=0.75, w=0.55):
        n = int(L_ / 0.42)
        for k in range(n): blob(o, (-L_ / 2 + (k + 0.5) * L_ / n, 0.03 * (-1) ** k, h * 0.5), (0.36, w / 2 + 0.03, h * 0.54), 'FoliageBush', k, 0.07)
    piece('hedge', hedge, [(-1.5, -0.3, 1.5, 0.3, 0.75)])
    def flowerbed(o):
        for (x, y, sx, sy) in ((0, -0.62, 3.0, 0.12), (0, 0.62, 3.0, 0.12), (-1.44, 0, 0.12, 1.12), (1.44, 0, 0.12, 1.12)): o.mb.box((x, y, 0.08), (sx, sy, 0.3), o.m('Trim'), uv_scale=1)
        o.mb.box((0, 0, 0.04), (2.8, 1.16, 0.22), o.m('Soil')); q = random.Random(4)
        for k in range(26): x = -1.3 + 2.6 * q.random(); y = -0.46 + 0.92 * q.random(); h = 0.16 + 0.18 * q.random(); blob(o, (x, y, 0.15 + h * 0.4), (0.11, 0.11, h * 0.55), 'Leaves', k, 0.2, 0); [blob(o, (x + 0.06 * math.cos(e * 2.1), y + 0.06 * math.sin(e * 2.1), 0.17 + h), (0.042,) * 3, ['FlowerRed', 'FlowerWhite', 'FlowerBlue', 'Orange'][k % 4], e, 0.0, 0) for e in range(3)]
    piece('flowerbed', flowerbed, [(-1.5, -0.7, 1.5, 0.7, 0.25)])
    def pergola(o):
        for x in (-2.4, 0, 2.4):
            for y in (-1.2, 1.2): o.mb.cyl((x, y, 0), (x, y, 2.4), 0.16, 0.13, o.m('Limewash'), 10); o.mb.box((x, y, 0.1), (0.42, 0.42, 0.3), o.m('Trim')); o.mb.box((x, y, 2.42), (0.38, 0.38, 0.1), o.m('Trim'))
        for y in (-1.2, 1.2): o.mb.box((0, y, 2.55), (5.6, 0.13, 0.15), o.m('Wood'), uv_scale=1)
        for k in range(9): o.mb.box((-2.6 + k * 0.65, 0, 2.67), (0.09, 3.1, 0.09), o.m('Wood'))
        for k in range(24): blob(o, (-2.45 + (k % 8) * 0.70 + 0.12 * math.sin(k * 2.9), (k // 8 - 1) * 1.02 + 0.14 * math.sin(k * 1.7), 2.79 + 0.03 * (k % 3)), (0.56, 0.60, 0.17), 'FoliageBush', k, 0.22)
        for k in range(12): x = -2.6 + (k * 5 % 9) * 0.65; y = 0.95 * math.sin(k * 2.3); [blob(o, (x + 0.03 * (e % 2), y, 2.60 - 0.085 * e), (0.075 - 0.012 * e,) * 3, 'FlowerBlue', e, 0.0, 0) for e in range(4)]
        for y in (-1.2, 1.2): o.mb.tube([(-2.4 + 0.1, y, 0.2), (-2.25, y + 0.1, 1.0), (-2.5, y, 1.8), (-2.3, y, 2.7)], [0.06, 0.05, 0.04, 0.03], o.m('Bark'), 6)
    piece('pergola', pergola, [(x - 0.2, y - 0.2, x + 0.2, y + 0.2, 2.4) for x in (-2.4, 0, 2.4) for y in (-1.2, 1.2)])
    def pots(o):
        for k, (x, y, s) in enumerate(((-0.42, 0, 1.0), (0.05, -0.08, 0.75), (0.42, 0.05, 0.9))):
            o.mb.lathe((x, y, 0), [(0.001, 0), (0.12 * s, 0), (0.19 * s, 0.30 * s), (0.22 * s, 0.32 * s), (0.22 * s, 0.36 * s), (0.17 * s, 0.35 * s), (0.001, 0.31 * s)], o.m('Terracotta'), 12); [blob(o, (x + 0.09 * s * math.cos(e * 1.3), y + 0.09 * s * math.sin(e * 1.3), (0.45 + 0.05 * (e % 3)) * s), (0.11 * s, 0.11 * s, 0.13 * s), 'Leaves', e + k, 0.2, 0) for e in range(5)]; [blob(o, (x + 0.12 * s * math.cos(e * 1.05 + k), y + 0.12 * s * math.sin(e * 1.05 + k), (0.56 + 0.03 * (e % 2)) * s), (0.045 * s,) * 3, ['FlowerRed', 'FlowerWhite', 'FlowerRed'][k], e, 0.0, 0) for e in range(6)]
    piece('flower_pots', pots, [(-0.65, -0.2, 0.65, 0.25, 0.4)])
    def beds(o):                                                      # a kitchen garden's rows
        o.mb.box((0, 0, 0.0), (4.2, 3.2, 0.12), o.m('Soil')); q = random.Random(2)
        for r_ in range(4): y = -1.2 + r_ * 0.8; o.mb.box((0, y, 0.09), (4.0, 0.42, 0.12), o.m('Soil')); [blob(o, (-1.8 + k * 0.4, y, 0.22 + 0.04 * (r_ % 2)), (0.17, 0.17, 0.13 + 0.10 * (r_ % 2)), ['Produce2', 'Leaves', 'FoliageBush', 'Moss'][r_], k, 0.2, 0) for k in range(10)]
    piece('kitchen_garden', beds, [])
    def beehives(o):
        o.mb.box((0, 0, 0.36), (2.2, 0.55, 0.07), o.m('Wood'), uv_scale=1); [o.mb.box((s * 0.9, 0, 0.17), (0.1, 0.4, 0.34), o.m('Stone')) for s in (-1, 1)]; [o.mb.cyl((x, 0, 0.4), (x, 0, 0.92), 0.21, 0.20, o.m('Bark'), 12) for x in (-0.7, 0, 0.7)]; [o.mb.cyl((x, 0, 0.92), (x, 0, 0.98), 0.25, 0.25, o.m('Wood'), 12) for x in (-0.7, 0, 0.7)]
    piece('beehives', beehives, [(-1.1, -0.3, 1.1, 0.3, 1.0)])
    piece('haystack_small', lambda o: (o.mb.lathe((0, 0, -0.05), [(1.15, 0), (1.3, 0.5), (1.05, 1.2), (0.5, 1.85), (0.001, 2.1)], o.m('Hay'), 14), o.mb.cyl((0, 0, 1.9), (0, 0, 2.5), 0.05, 0.03, o.m('Wood'), 6)), [(-1.1, -1.1, 1.1, 1.1, 1.8)])
    # ---- trade
    for nm, col, g in (('stall_fruit', 'AwningRed', 'fruit'), ('stall_fish', 'AwningBlue', 'fish'), ('stall_cloth', 'Ochre', 'cloth'), ('stall_pots', 'ShutterGreen', 'pots'), ('stall_bread', 'Cloth', 'bread')): piece(nm, lambda o, col=col, g=g: awning_stall(o, col, g), [(-1.42, -0.95, 1.42, 0.05, 0.95), (-1.42, 0.6, -1.28, 0.72, 2.4), (1.28, 0.6, 1.42, 0.72, 2.4)])
    piece('barrels_group', lambda o: (barrel_(o, -0.42, 0.1), barrel_(o, 0.34, 0.16), barrel_(o, -0.02, -0.5, 0, 0.9), barrel_(o, 0.95, -0.35, 0, 0.95, 0.5)), [(-0.8, -0.85, 1.3, 0.5, 0.9)])
    piece('barrel_one', lambda o: barrel_(o, 0, 0), [(-0.34, -0.34, 0.34, 0.34, 0.9)])
    piece('barrels_pyramid', lambda o: ([barrel_(o, -0.72 + k * 0.72, 0, 0, 1.0, math.pi) for k in range(3)], [barrel_(o, -0.36 + k * 0.72, 0, 0.60, 1.0, math.pi) for k in range(2)], barrel_(o, 0, 0, 1.20, 1.0, math.pi), [o.mb.box((s * 1.15, 0, 0.08), (0.14, 0.8, 0.16), o.m('Wood'), (0, s * 0.4, 0)) for s in (-1, 1)]), [(-1.1, -0.5, 1.1, 0.5, 1.9)])
    piece('crates_group', lambda o: (crate_(o, -0.45, 0.1, 0, 0.8, 0.05), crate_(o, 0.42, 0.18, 0, 0.7, -0.12), crate_(o, -0.38, 0.12, 0.8, 0.6, 0.25), crate_(o, 0.1, -0.62, 0, 0.55, 0.5)), [(-0.9, -0.95, 0.85, 0.55, 1.1)])
    def sack_(o, x, y, z, m_, k, lying=0.0):
        rot = (math.pi / 2 - 0.12, 0, lying) if lying else (0.05 * (-1) ** k, 0.06 * (k % 3 - 1), 0); lathe_ = [(0.001, 0), (0.22, 0.01), (0.29, 0.14), (0.28, 0.38), (0.20, 0.54), (0.075, 0.62), (0.07, 0.65), (0.15, 0.76), (0.12, 0.78), (0.001, 0.70)]
        o.mb.lathe((x, y, z + (0.27 if lying else 0)), lathe_, o.m(m_), 12, scale=(1.0, 0.82, 1.0), rot=rot); q = rot_matrix(rot).to_3x3() @ V(0, 0, 0.635); o.mb.torus((x + q.x, y + q.y, z + (0.27 if lying else 0) + q.z), 0.078, 0.016, o.m('OldRope'), 10, 4, rot=rot)
    piece('sacks_group', lambda o: (sack_(o, -0.50, 0.12, 0, 'Linen', 0), sack_(o, 0.10, 0.16, 0, 'Wool', 1), sack_(o, -0.18, -0.36, 0, 'Linen', 2), sack_(o, 0.66, -0.06, 0, 'Linen', 3, 0.5)), [(-0.8, -0.65, 0.9, 0.42, 0.75)])
    piece('jars_group', lambda o: (jar(o, -0.45, 0.05, 0, 1.15, 'Terracotta'), jar(o, 0.2, 0.18, 0, 1.0, 'Clay'), jar(o, 0.0, -0.42, 0, 0.8, 'Terracotta'), o.mb.lathe((0.72, -0.2, 0.26), [(r * 0.85, h * 0.85) for r, h in JAR], o.m('Terracotta'), 12, rot=(math.pi / 2, 0, 0.7))), [(-0.85, -0.7, 1.0, 0.5, 0.9)])
    def baskets(o):
        for k, (x, y, r) in enumerate(((-0.4, 0, 0.3), (0.25, 0.12, 0.27), (0.02, -0.45, 0.25))): basket(o, x, y, 0, r, 0.32); [fish(o, x + 0.05 * math.cos(e), y + 0.05 * math.sin(e), 0.30 + 0.025 * e, e * 1.2 + k, e) for e in range(4)]
    piece('fish_baskets', baskets, [(-0.7, -0.7, 0.55, 0.4, 0.4)])
    piece('bales_group', lambda o: [(box(o, (x, y, z + 0.3), (0.95, 0.7, 0.6), m_, uv=1), [box(o, (x + dx, y, z + 0.3), (0.045, 0.73, 0.63), 'OldRope') for dx in (-0.28, 0.28)]) for (x, y, z, m_) in ((-0.52, 0, 0, 'Linen'), (0.5, 0.05, 0, 'Wool'), (0.0, 0.0, 0.6, 'Linen'))], [(-1.0, -0.4, 1.0, 0.45, 1.2)])
    def handcart(o):
        o.mb.box((0, 0.1, 0.62), (1.0, 1.9, 0.07), o.m('Wood'), uv_scale=1)
        for s in (-1, 1): o.mb.box((s * 0.49, 0.1, 0.80), (0.05, 1.9, 0.30), o.m('Wood'), uv_scale=1); wheel(o, (s * 0.62, 0.25, 0.46), 0.42); o.mb.box((s * 0.40, -1.35, 0.56), (0.06, 1.2, 0.06), o.m('Wood'), (0.12, 0, 0)); o.mb.box((s * 0.40, -0.72, 0.28), (0.06, 0.06, 0.6), o.m('Wood'))
        o.mb.cyl((-0.62, 0.25, 0.46), (0.62, 0.25, 0.46), 0.04, 0.04, o.m('Wood'), 6); blob(o, (-0.2, 0.4, 0.86), (0.32, 0.28, 0.25), 'Linen', 2, 0.1); blob(o, (0.22, -0.15, 0.86), (0.3, 0.27, 0.24), 'Wool', 3, 0.1); crate_(o, 0.18, 0.72, 0.66, 0.45, 0.2)
    piece('handcart', handcart, [(-0.75, -0.9, 0.75, 1.1, 1.1)])
    def oxcart(o):                                                    # the solid-wheeled cart of the country
        o.mb.box((0, 0.2, 0.92), (1.35, 2.9, 0.09), o.m('Wood'), uv_scale=1.2)
        for s in (-1, 1):
            o.mb.cyl((s * 0.80, 0.4, 0.66), (s * 0.90, 0.4, 0.66), 0.66, 0.66, o.m('Wood'), 18, uv_scale=1); o.mb.torus((s * 0.85, 0.4, 0.66), 0.65, 0.03, o.m('Iron'), 18, 4, rot=(0, math.pi / 2, 0))
            for k in range(5): o.mb.box((s * 0.64, -0.95 + k * 0.6, 1.35), (0.05, 0.05, 0.82), o.m('Wood'))
            o.mb.box((s * 0.64, 0.22, 1.70), (0.05, 2.6, 0.05), o.m('Wood'))
        o.mb.cyl((-0.82, 0.4, 0.66), (0.82, 0.4, 0.66), 0.07, 0.07, o.m('Wood'), 8); o.mb.box((0, -2.2, 0.68), (0.12, 2.3, 0.12), o.m('Wood'), (0.21, 0, 0)); o.mb.box((0, -3.1, 0.55), (1.3, 0.14, 0.12), o.m('Wood')); o.mb.box((0, -1.2, 0.42), (0.1, 0.1, 0.9), o.m('Wood'))
        for k in range(5): blob(o, (0.24 * (-1) ** k, -0.7 + k * 0.45, 1.25), (0.48, 0.42, 0.34), 'Hay', k, 0.16)
    piece('oxcart', oxcart, [(-0.95, -1.35, 0.95, 1.75, 1.6)])
    def crane(o):                                                     # a quayside crane, worked by men walking in its wheel
        o.mb.box((0, 0.3, 0.1), (3.6, 3.6, 0.4), o.m('Wood'), uv_scale=1.5); o.mb.box((0, 0, 2.6), (0.34, 0.34, 5.0), o.m('Wood'), uv_scale=1.2)
        for s in (-1, 1): o.mb.box((s * 1.45, 0.9, 1.35), (0.2, 0.2, 2.5), o.m('Wood'), uv_scale=1); o.mb.box((s * 0.72, 0, 1.2), (0.14, 0.14, 2.5), o.m('Wood'), (0, -s * 0.6, 0)); o.mb.torus((s * 0.42, 1.1, 1.75), 1.35, 0.07, o.m('Wood'), 24, 5, rot=(0, math.pi / 2, 0)) 
        for k in range(24): a = math.tau * k / 24; o.mb.box((0, 1.1 + 1.33 * math.sin(a), 1.75 + 1.33 * math.cos(a)), (0.86, 0.26, 0.03), o.m('Wood'), (-a, 0, 0))
        for k in range(3): a = k * math.pi / 3; [o.mb.box((s * 0.42, 1.1, 1.75), (0.07, 0.08, 2.6), o.m('Wood'), (a, 0, 0)) for s in (-1, 1)]
        o.mb.cyl((-1.45, 1.1, 1.75), (1.45, 1.1, 1.75), 0.10, 0.10, o.m('Wood'), 8); o.mb.box((0, -1.45, 5.25), (0.26, 4.6, 0.28), o.m('Wood'), (-0.28, 0, 0), 1.2); o.mb.box((0, -0.95, 4.35), (0.18, 2.3, 0.18), o.m('Wood'), (-0.95, 0, 0))
        o.mb.cyl((-0.16, -3.55, 5.72), (0.16, -3.55, 5.72), 0.18, 0.18, o.m('Iron'), 12); o.mb.cyl((0, -3.72, 5.7), (0, -3.72, 2.3), 0.022, 0.022, o.m('OldRope'), 5); o.mb.tube([(0, -3.4, 5.86), (0, 0, 4.9), (0.25, 1.1, 1.9)], 0.02, o.m('OldRope'), 5)
        for s in (-1, 1): o.mb.cyl((0, -3.72, 2.3), (s * 0.3, -3.72, 1.85), 0.014, 0.014, o.m('OldRope'), 4)
        crate_(o, 0, -3.72, 1.15, 0.75, 0.2)
    piece('quay_crane', crane, [(-1.8, -1.5, 1.8, 2.5, 3.2)])
    # ---- industry
    piece('timber_stack', lambda o: ([o.mb.cyl((-3.0 + 0.1 * (-1) ** (k + r), -0.92 + 0.46 * k + 0.23 * r, 0.24 + 0.4 * r), (3.0 + 0.12 * (-1) ** k, -0.92 + 0.46 * k + 0.23 * r, 0.24 + 0.4 * r), 0.235, 0.215, o.m('Bark'), 10) for r in range(3) for k in range(5 - r)], [o.mb.cyl((s * (2.80 + 0.02 * k), -0.92 + 0.46 * k + 0.23 * r, 0.24 + 0.4 * r), (s * (3.14 + 0.02 * k), -0.92 + 0.46 * k + 0.23 * r, 0.24 + 0.4 * r), 0.19, 0.19, o.m('Paint'), 10) for s in (-1, 1) for r in range(3) for k in range(5 - r)], [o.mb.box((s * 1.8, sy * 1.25, 0.55), (0.12, 0.12, 1.3), o.m('Wood')) for s in (-1, 1) for sy in (-1, 1)]), [(-3.1, -1.3, 3.1, 1.3, 1.3)])
    piece('plank_stack', lambda o: ([o.mb.box((0.05 * (-1) ** (r + k), -0.52 + 0.35 * k, 0.17 + 0.105 * r), (3.9, 0.32, 0.075), o.m('Floorboards'), (0, 0, 0.004 * (-1) ** r), 1.5) for r in range(9) for k in range(4)], [o.mb.box((x, 0, 0.065), (0.1, 1.45, 0.13), o.m('Wood')) for x in (-1.4, 0, 1.4)], [o.mb.box((x, 0, 0.1175 + 0.105 * e), (0.06, 1.42, 0.034), o.m('Wood')) for x in (-1.5, 0, 1.5) for e in range(1, 9)]), [(-2.0, -0.75, 2.0, 0.75, 1.1)])
    def sawpit(o):                                                    # a log on high trestles, two men to a saw
        for x in (-1.6, 1.6):
            for s in (-1, 1): o.mb.box((x, s * 0.55, 0.92), (0.14, 0.14, 2.0), o.m('Wood'), (s * 0.3, 0, 0), 1)
            o.mb.box((x, 0, 1.72), (0.16, 1.1, 0.14), o.m('Wood'))
        o.mb.box((0, 0, 1.95), (5.0, 0.36, 0.34), o.m('Paint'), uv_scale=1); o.mb.box((0.4, 0.0, 1.35), (0.03, 0.05, 2.2), o.m('Pewter'), (0, 0.1, 0)); o.mb.box((0.29, 0, 2.5), (0.4, 0.04, 0.04), o.m('Wood')); o.mb.box((0.5, 0, 0.22), (0.4, 0.04, 0.04), o.m('Wood'))
        blob(o, (0.4, 0, 0.03), (0.9, 0.7, 0.12), 'Hay', 2, 0.2)
    piece('sawpit', sawpit, [(-2.5, -0.8, 2.5, 0.8, 2.1)])
    def slip_ship(o):
        """A nau on the stocks at the Ribeira das Naus: ribs up to the rail, planked to the turn of the bilge, shored on both sides. Stem toward -Y."""
        L_, B, D_ = 19.0, 6.2, 4.4; z0 = 1.15; n = 24
        def sec(t):                                                    # (t: 0 stem .. 1 stern) half breadth, height of the keel, of the sheer
            f = (1 - abs(1 - 2 * min(1, t * 1.12)) ** 2.4) if t < 0.5 else 1 - ((t - 0.5) / 0.5) ** 3.2 * 0.42
            return max(0.05, B / 2 * max(0.0, f) ** 0.72), z0 + (1.5 * max(0, 0.12 - t) / 0.12) ** 1.3 * 0.9, z0 + D_ + 1.1 * (abs(t - 0.45) * 2) ** 2.2
        def pt(t, u):                                                  # (u: 0 keel .. 1 rail)
            hb, zk, zs = sec(t); a = u ** 0.8 * math.pi / 2; return V(hb * math.sin(a) ** (0.62 + 0.5 * (t > 0.75) * (t - 0.75) * 4), -L_ / 2 + L_ * t, zk + (zs - zk) * (1 - math.cos(a) * (1 - 0.0)) ** 0.85 if u else zk)
        o.mb.box((0, 0.3, z0 - 0.18), (0.36, L_ - 0.6, 0.44), o.m('Wood'), uv_scale=1.5)
        o.mb.tube([(0, -L_ / 2 + 0.7, z0), (0, -L_ / 2 - 0.35, z0 + 1.1), (0, -L_ / 2 - 0.95, z0 + 2.9), (0, -L_ / 2 - 1.15, z0 + 5.6)], 0.2, o.m('Wood'), 8); o.mb.tube([(0, L_ / 2 - 0.5, z0), (0, L_ / 2 + 0.1, z0 + 2.4), (0, L_ / 2 + 0.35, z0 + 5.9)], 0.19, o.m('Wood'), 8)
        for k in range(1, n):
            t = k / n
            for s in (-1, 1): o.mb.tube([V(s * p.x, p.y, p.z) for p in [pt(t, u / 9) for u in range(10)]], 0.105, o.m('Paint' if k % 3 else 'Wood'), 5)
        for j in range(5):                                              # her planking so far
            for s in (-1, 1):
                rows = [[V(s * (p.x + 0.10), p.y, p.z - 0.05) for p in (pt(t, 0.10 + j * 0.105), pt(t, 0.10 + (j + 1) * 0.105 - 0.008))] for t in [0.045 + 0.9 * i / 26 for i in range(27)]]
                rows = rows if s < 0 else [r_[::-1] for r_ in rows]; o.mb.grid(rows, o.m('Floorboards'), lambda i, jj, j=j: [(i * 0.34, j * 0.125), ((i + 1) * 0.34, j * 0.125), ((i + 1) * 0.34, (j + 1) * 0.125), (i * 0.34, (j + 1) * 0.125)])
                rows = [r_[::-1] for r_ in rows]; o.mb.grid([[p - V(s * 0.05, 0, 0) for p in r_] for r_ in rows], o.m('Floorboards'), lambda i, jj, j=j: [(i * 0.34, j * 0.125), ((i + 1) * 0.34, j * 0.125), ((i + 1) * 0.34, (j + 1) * 0.125), (i * 0.34, (j + 1) * 0.125)])
        for u in (0.74, 0.97):
            for s in (-1, 1): o.mb.tube([V(s * (pt(t, u).x + 0.12), pt(t, u).y, pt(t, u).z) for t in [0.04 + 0.92 * i / 20 for i in range(21)]], 0.09, o.m('Wood'), 6)
        for k in range(8): t = 0.14 + 0.1 * k; p = pt(t, 0.72); o.mb.box((0, p.y, p.z), (2 * p.x, 0.2, 0.2), o.m('Wood'), uv_scale=1)
        for k in range(9): o.mb.box((0, -L_ / 2 + 1.2 + k * 2.1, 0.42), (1.3, 0.42, 1.0), o.m('Wood'), uv_scale=1)
        for k in range(7):
            t = 0.12 + 0.125 * k; p = pt(t, 0.70)
            for s in (-1, 1): o.mb.cyl((s * (p.x + 1.9), p.y, -0.1), (s * (p.x + 0.12), p.y, p.z), 0.10, 0.08, o.m('Wood'), 7)
        for s in (-1, 1):                                               # staging along her side
            X = s * (B / 2 + 1.15)
            for k in range(5): y = -6.4 + k * 3.2; [o.mb.box((X + e * 0.5, y, 1.5), (0.11, 0.11, 3.1), o.m('Wood')) for e in (-1, 1)]; o.mb.box((X, y, 2.62), (1.2, 0.1, 0.1), o.m('Wood'))
            o.mb.box((X, 0, 2.71), (0.95, 13.4, 0.07), o.m('Floorboards'), uv_scale=1.5)
    piece('ship_on_stocks', slip_ship, [(-4.9, -8.8, 4.9, 8.8, 5.0), (-1.2, -10.6, 1.2, 9.9, 5.0)])
    piece('pitch_fire', lambda o: ([o.mb.box((0.46 * math.cos(a), 0.46 * math.sin(a), 0.12), (0.26, 0.2, 0.26), o.m('Stone'), (0, 0, a)) for a in [k * math.tau / 9 for k in range(9)]], [o.mb.cyl((0.3 * math.cos(a), 0.3 * math.sin(a), 0.1), (-0.25 * math.cos(a), -0.25 * math.sin(a), 0.22), 0.05, 0.05, o.m('Bark'), 6) for a in (0.2, 1.3, 2.4)], blob(o, (0, 0, 0.24), (0.2, 0.2, 0.16), 'Fire', 1, 0.2), [o.mb.cyl((0.78 * math.cos(a), 0.78 * math.sin(a), 0), (0.06 * math.cos(a), 0.06 * math.sin(a), 1.75), 0.04, 0.03, o.m('Iron'), 6) for a in (0.5, 2.6, 4.7)], o.mb.cyl((0, 0, 1.7), (0, 0, 1.05), 0.015, 0.015, o.m('Iron'), 5), o.mb.lathe((0, 0, 0.52), [(0.001, 0), (0.26, 0.08), (0.36, 0.3), (0.33, 0.52), (0.29, 0.5), (0.001, 0.44)], o.m('Tar'), 14)), [(-0.7, -0.7, 0.7, 0.7, 1.2)])
    piece('anchor_pile', lambda o: [(o.mb.box((x, y, z), (0.13, 2.3, 0.11), o.m('Iron'), (0, 0, r)), [o.mb.tube([tuple(V(x, y, z) + Matrix.Rotation(r, 3, 'Z') @ V(0.72 * math.sin(a), -1.05 - 0.28 * math.cos(a) + 0.3, 0)) for a in [-1.2 + 0.3 * j for j in range(9)]], 0.075, o.m('Iron'), 6)], o.mb.box(tuple(V(x, y, z) + Matrix.Rotation(r, 3, 'Z') @ V(0, 1.02, 0)), (1.5, 0.17, 0.17), o.m('Wood'), (0, 0, r)), o.mb.torus(tuple(V(x, y, z) + Matrix.Rotation(r, 3, 'Z') @ V(0, 1.26, 0)), 0.13, 0.03, o.m('Iron'), 12, 5)) for (x, y, z, r) in ((-0.5, 0, 0.12, 0.15), (0.55, 0.1, 0.13, -0.3), (0.05, 0.05, 0.34, 0.9))], [(-1.2, -1.2, 1.3, 1.2, 0.45)])
    def ropewalk(o):                                                  # five metres of it: put as many end to end as wanted
        for y in (-1.6, 1.6):
            for x in (-2.35, 2.35) if False else (0.0,): o.mb.box((x, y, 1.4), (0.2, 0.2, 2.8), o.m('Wood'), uv_scale=1); [o.mb.box((x + s * 0.42, y, 2.42), (0.1, 0.1, 1.0), o.m('Wood'), (0, s * 0.8, 0)) for s in (-1, 1)]
            o.mb.box((0, y, 2.86), (5.0, 0.18, 0.18), o.m('Wood'), uv_scale=1)
        o.mb.box((0, 0, 2.9), (0.16, 3.4, 0.16), o.m('Wood'), uv_scale=1); quad(o, [(-2.5, -2.0, 2.78), (2.5, -2.0, 2.78), (2.5, 0, 3.95), (-2.5, 0, 3.95)], 'RoofTile', [(0, 0), (2.5, 0), (2.5, 1.15), (0, 1.15)]); quad(o, [(2.5, 2.0, 2.78), (-2.5, 2.0, 2.78), (-2.5, 0, 3.95), (2.5, 0, 3.95)], 'RoofTile', [(0, 0), (2.5, 0), (2.5, 1.15), (0, 1.15)])
        quad(o, [(-2.5, 0, 3.90), (2.5, 0, 3.90), (2.5, -2.0, 2.73), (-2.5, -2.0, 2.73)], 'Wood'); quad(o, [(2.5, 0, 3.90), (-2.5, 0, 3.90), (-2.5, 2.0, 2.73), (2.5, 2.0, 2.73)], 'Wood')
        for y in (-0.5, 0.0, 0.5): o.mb.cyl((-2.5, y, 0.92), (2.5, y, 0.92), 0.028, 0.028, o.m('OldRope'), 6)
        [(o.mb.box((x, 0, 0.86), (0.10, 1.5, 0.08), o.m('Wood')), o.mb.box((x, 0, 0.35), (0.08, 1.4, 0.08), o.m('Wood')), [o.mb.box((x, y, 0.45), (0.1, 0.1, 0.9), o.m('Wood')) for y in (-0.7, 0.7)]) for x in (-1.9, 0, 1.9)]
    piece('ropewalk', ropewalk, [(-0.15, -1.75, 0.15, -1.45, 2.8), (-0.15, 1.45, 0.15, 1.75, 2.8), (-2.5, -0.75, 2.5, 0.75, 1.0)])
    piece('net_rack', lambda o: ([o.mb.box((x, 0, 0.95), (0.11, 0.11, 2.0), o.m('Wood')) for x in (-2.0, 0, 2.0)], o.mb.cyl((-2.2, 0, 1.85), (2.2, 0, 1.85), 0.045, 0.045, o.m('Wood'), 6), [o.mb.cyl((-1.95 + 0.3 * k, -0.04 + 0.05 * math.sin(k), 1.85), (-1.90 + 0.3 * k + 0.12 * math.sin(k * 1.7), -0.12 * (k % 2), 0.35 + 0.18 * math.sin(k * 0.9) ** 2), 0.012, 0.012, o.m('Net'), 4) for k in range(14)], [o.mb.tube([(-1.95 + 0.3 * k, -0.05 * (k % 2), 1.75 - r * 0.28 - 0.06 * math.sin(k * 1.3 + r)) for k in range(14)], 0.011, o.m('Net'), 4) for r in range(5)], [blob(o, (-1.8 + 0.6 * k, 0, 1.88), (0.07, 0.05, 0.05), 'Terracotta', k, 0.0, 0) for k in range(7)]), [(-2.1, -0.15, 2.1, 0.15, 1.9)])
    piece('fish_rack', lambda o: ([o.mb.box((x, y, 0.75), (0.08, 0.08, 1.5), o.m('Wood')) for x in (-1.3, 1.3) for y in (-0.5, 0.5)], [o.mb.cyl((-1.45, y, z), (1.45, y, z), 0.028, 0.028, o.m('Wood'), 5) for y in (-0.5, 0, 0.5) for z in (1.45,)], [o.mb.box((s * 1.3, 0, 1.42), (0.06, 1.1, 0.06), o.m('Wood')) for s in (-1, 1)], [(o.mb.box((-1.15 + 0.23 * k, y, 1.22), (0.12, 0.035, 0.36), o.m('Fish')), o.mb.box((-1.15 + 0.23 * k, y, 1.02), (0.07, 0.02, 0.09), o.m('Fish'), (0, 0.78, 0))) for k in range(11) for y in (-0.5, 0, 0.5)]), [(-1.4, -0.6, 1.4, 0.6, 1.5)])
    def boat_up(o):                                                   # a boat keel upward on trestles, being tarred
        n = 12
        def P_(i, u): t = i / n; hb = 0.85 * max(0.03, 1 - abs(2 * t - 1) ** 2.6); a = (u - 0.5) * math.pi; return V(hb * math.sin(a), -2.6 + 5.2 * t, 0.72 + 0.62 * math.cos(a) * (0.75 + 0.25 * (1 - abs(2 * t - 1))) - 0.18 * (abs(2 * t - 1)) ** 3)
        o.mb.grid([[P_(i, 1 - u / 8) for u in range(9)] for i in range(n + 1)], o.m('Tar'), lambda i, j: [(i * 0.3, j * 0.12), (i * 0.3 + 0.3, j * 0.12), (i * 0.3 + 0.3, j * 0.12 + 0.12), (i * 0.3, j * 0.12 + 0.12)]); o.mb.grid([[P_(i, u / 8) * 0.985 for u in range(9)] for i in range(n + 1)], o.m('Wood'))
        o.mb.tube([P_(i, 0.5) + V(0, 0, 0.03) for i in range(n + 1)], 0.045, o.m('Wood'), 5); [o.mb.tube([P_(i, u) for i in range(n + 1)], 0.04, o.m('Wood'), 5) for u in (0, 1)]
        for y in (-1.4, 1.4): o.mb.box((0, y, 0.62), (1.8, 0.1, 0.12), o.m('Wood')); [o.mb.box((s * 0.75, y, 0.30), (0.09, 0.09, 0.66), o.m('Wood'), (0, s * 0.2, 0)) for s in (-1, 1)]
    piece('boat_upturned', boat_up, [(-0.95, -2.6, 0.95, 2.6, 1.3)])
    def kiln(o):
        o.mb.lathe((0, 0, -0.2), [(1.75, 0), (1.72, 0.9), (1.5, 1.7), (1.0, 2.35), (0.42, 2.7), (0.36, 3.2), (0.28, 3.2), (0.28, 2.9)], o.m('Brick'), 18, uv_v=3); o.mb.box((0, -1.62, 0.55), (1.0, 0.5, 1.3), o.m('Brick'), uv_scale=1.5); o.mb.box((0, -1.88, 0.45), (0.62, 0.04, 0.8), o.m('Dark')); blob(o, (0, -1.86, 0.22), (0.22, 0.06, 0.16), 'Fire', 3, 0.2)
        for k in range(8): jar(o, 2.3 + 0.0 * k, -1.2 + 0.36 * k, 0, 0.55 + 0.1 * (k % 3), ['Terracotta', 'Clay'][k % 2])
    piece('kiln', kiln, [(-1.7, -1.9, 1.7, 1.7, 2.4), (2.0, -1.45, 2.6, 1.6, 0.5)])
    def forge_out(o):
        o.mb.cyl((0, 0, -0.1), (0, 0, 0.52), 0.26, 0.24, o.m('Bark'), 10); o.mb.box((0, 0, 0.60), (0.3, 0.17, 0.16), o.m('Iron')); o.mb.box((0, 0, 0.72), (0.52, 0.16, 0.11), o.m('Iron')); o.mb.cyl((0.24, 0, 0.73), (0.48, 0, 0.74), 0.07, 0.01, o.m('Iron'), 8)
        o.mb.cyl((1.2, -0.09, 0.62), (1.2, 0.09, 0.62), 0.38, 0.38, o.m('Trim'), 18); [o.mb.cyl((1.2 + e * 0.36, s * 0.2, 0), (1.2, s * 0.2, 0.65), 0.042, 0.038, o.m('Wood'), 6) for s in (-1, 1) for e in (-1, 1)]; o.mb.cyl((1.2, -0.3, 0.62), (1.2, 0.3, 0.62), 0.03, 0.03, o.m('Iron'), 6); o.mb.box((1.2, -0.31, 0.52), (0.04, 0.04, 0.24), o.m('Iron'))
        barrel_(o, -1.0, 0.1, 0, 0.72); [o.mb.cyl((-0.45 + 0.09 * k, 0.6, 0.0), (-0.42 + 0.09 * k, 0.72, 1.3), 0.018, 0.018, o.m('Iron'), 5) for k in range(5)]
    piece('forge_yard', forge_out, [(-0.35, -0.3, 0.5, 0.3, 0.8), (0.8, -0.35, 1.6, 0.35, 1.0), (-1.25, -0.2, -0.75, 0.35, 0.7)])
    piece('staves', lambda o: ([o.mb.box((0.55 * math.cos(math.tau * k / 5 + r * math.tau / 10), 0.55 * math.sin(math.tau * k / 5 + r * math.tau / 10), 0.025 + r * 0.046), (0.94, 0.11, 0.050), o.m('Floorboards'), (0, 0, math.tau * k / 5 + r * math.tau / 10 + math.pi / 2), 1) for r in range(22) for k in range(5)], [o.mb.torus((1.3, 0.1 * k, 0.05 + 0.045 * k), 0.42, 0.014, o.m('Iron'), 16, 4) for k in range(4)]), [(-0.95, -0.95, 0.95, 0.95, 1.2)])
    # ---- the street itself
    def laundry(o, span=5.4):                                         # from one house to the one across, over people's heads
        L_ = span / 2; z = lambda x: 4.55 - 0.22 * (1 - (x / L_) ** 2)
        o.mb.tube([(x, 0, z(x)) for x in [-L_ + span * k / 10 for k in range(11)]], 0.012, o.m('OldRope'), 4); q = random.Random(7)
        for k, (x, w_, h_, m_) in enumerate(((-1.95, 0.55, 0.75, 'Linen'), (-1.25, 0.6, 0.95, 'FlowerWhite'), (-0.5, 0.5, 0.6, 'BlueBand'), (0.22, 0.7, 0.9, 'Linen'), (1.02, 0.5, 0.7, 'Red'), (1.75, 0.62, 0.95, 'FlowerWhite'))):
            zz = z(x); rows = [[V(x - w_ / 2 + w_ * i / 4, 0.045 * math.sin(i * 1.9 + k) * j / 3, zz - h_ * j / 3) for i in range(5)] for j in range(4)]; o.mb.grid(rows, o.m(m_)); o.mb.grid([[p + V(0, 0.012, 0) for p in r_[::-1]] for r_ in rows], o.m(m_))
    piece('laundry', laundry, [])
    piece('door_awning', lambda o: ([quad(o, a, m_) for i in range(6) for m_ in (['Cloth', 'Linen'][i % 2],) for a in ([(-1.2 + 0.4 * i, 0, 2.95), (-0.8 + 0.4 * i, 0, 2.95), (-0.8 + 0.4 * i, -1.0, 2.55), (-1.2 + 0.4 * i, -1.0, 2.55)][::-1], [(-1.2 + 0.4 * i, 0, 2.93), (-0.8 + 0.4 * i, 0, 2.93), (-0.8 + 0.4 * i, -1.0, 2.53), (-1.2 + 0.4 * i, -1.0, 2.53)])], [o.mb.cyl((s * 1.18, 0.0, 2.3), (s * 1.18, -0.98, 2.54), 0.018, 0.018, o.m('Iron'), 5) for s in (-1, 1)]), [])
    def arch(o, w=5.4):                                               # over a street, from wall to wall
        n = 14; zs = 2.6; R_a = w / 2 - 0.35
        for s in (-1, 1): o.mb.box((s * (w / 2 - 0.18), 0, 1.2), (0.40, 1.1, 2.9), o.m('Trim'), uv_scale=1.5)
        for k in range(n): a = math.pi * (k + 0.5) / n; o.mb.box(((R_a + 0.18) * math.cos(a), 0, zs + (R_a * 0.62 + 0.18) * math.sin(a)), (0.36, 1.12, math.pi * R_a / n * 0.95), o.m('Marble'), (0, math.pi / 2 - a + math.pi / 2, 0), 1)
        o.mb.box((0, 0, zs + R_a * 0.62 + 0.75), (w, 1.0, 0.85), o.m('Plaster'), uv_scale=3); o.mb.box((0, 0, zs + R_a * 0.62 + 1.22), (w + 0.1, 1.2, 0.14), o.m('Trim'))
        for k in range(n):                                             # the wall between arch and beam
            x0, x1 = -w / 2 + w * k / n, -w / 2 + w * (k + 1) / n; xm = min(R_a, abs((x0 + x1) / 2)); zb = zs + (R_a * 0.62 + 0.16) * math.sqrt(max(0, 1 - (xm / (R_a + 0.3)) ** 2)); zt = zs + R_a * 0.62 + 0.36
            if zt > zb: o.mb.box(((x0 + x1) / 2, 0, (zb + zt) / 2), (x1 - x0, 0.96, zt - zb), o.m('Plaster'), uv_scale=3)
        [o.mb.box((s * 1.4, 0, zs + R_a * 0.62 + 1.5), (0.5, 0.5, 0.5), o.m('Trim')) for s in (-1, 0, 1)]
    piece('street_arch', arch, [(-2.7, -0.55, -2.3, 0.55, 3.0), (2.3, -0.55, 2.7, 0.55, 3.0)])
    piece('chickens', lambda o: [(blob(o, (x, y, 0.2), (0.11, 0.17, 0.12), m_, k, 0.05), blob(o, (x, y - 0.15, 0.34), (0.05, 0.06, 0.07), m_, k, 0.0, 0), o.mb.box((x, y - 0.21, 0.34), (0.02, 0.06, 0.02), o.m('Orange')), o.mb.box((x, y - 0.15, 0.42), (0.015, 0.07, 0.05), o.m('Red')), blob(o, (x, y + 0.18, 0.30), (0.04, 0.09, 0.10), m_, k, 0.1, 0), [o.mb.cyl((x + s * 0.04, y, 0), (x + s * 0.04, y, 0.12), 0.01, 0.01, o.m('Orange'), 4) for s in (-1, 1)]) for k, (x, y, m_) in enumerate(((-0.5, 0.1, 'Bread'), (0.1, -0.35, 'FlowerWhite'), (0.45, 0.4, 'Leather')))], [])
    piece('grass_tuft', lambda o: [tri(o, (0.10 * math.cos(a) - 0.02 * math.sin(a), 0.10 * math.sin(a) + 0.02 * math.cos(a), -0.03), (0.10 * math.cos(a) + 0.02 * math.sin(a), 0.10 * math.sin(a) - 0.02 * math.cos(a), -0.03), (0.24 * math.cos(a), 0.24 * math.sin(a), 0.20 + 0.10 * ((k * 7) % 5) / 5), 'Leaves') for k, a in enumerate([k * 2.4 for k in range(11)])], [])


# ============================================================================ signs
def signs():
    """Boards the letters go on (scripts/town_signs.gd puts them there, raised, in gold), and what hangs under a bracket."""
    def board(o, w, h, face):
        o.mb.box((0, -0.03, 0), (w, 0.05, h), o.m(face)); t = 0.07
        for s in (-1, 1): o.mb.box((0, -0.055, s * (h / 2)), (w + t, 0.09, t), o.m('Gilt'), uv_scale=1); o.mb.box((s * (w / 2), -0.055, 0), (t, 0.09, h - t * 0.5), o.m('Gilt'), uv_scale=1); [o.mb.lathe((s * (w / 2), -0.10, e * h / 2), [(0.001, -0.035), (0.05, -0.015), (0.055, 0.015), (0.001, 0.04)], o.m('Gilt'), 8, rot=(math.pi / 2, 0, 0)) for e in (-1, 1)]
    for nm, w, h in (('S', 1.8, 0.42), ('M', 2.6, 0.5), ('L', 3.8, 0.62), ('XL', 5.2, 0.72)):
        for col in ('Wood', 'Green', 'Blue', 'Red'): piece('sign_%s_%s' % (nm, col.lower()), lambda o, w=w, h=h, col=col: board(o, w, h, 'Sign' + col), []); META['pieces']['sign_%s_%s' % (nm, col.lower())]['board'] = [w, h]
    def bracket(o):                                                   # out from the wall toward -Y; the board hangs in the plane x = 0
        o.mb.box((0, -0.72, 0), (0.045, 1.44, 0.045), o.m('Iron')); o.mb.box((0, -0.02, -0.16), (0.10, 0.04, 0.56), o.m('Iron')); o.mb.tube([(0, -0.04, -0.40), (0, -0.30, -0.34), (0, -0.52, -0.14), (0, -0.62, -0.02)], 0.018, o.m('Iron'), 6); o.mb.torus((0, -0.24, -0.13), 0.09, 0.014, o.m('Iron'), 12, 4, rot=(0, math.pi / 2, 0)); blob(o, (0, -1.46, 0), (0.045,) * 3, 'Gilt', 1, 0.0)
        for y in (-0.52, -1.24): o.mb.cyl((0, y, -0.02), (0, y, -0.16), 0.010, 0.010, o.m('Iron'), 4)
        z = -0.55; o.mb.box((0, -0.88, z), (0.06, 0.98, 0.78), o.m('SignWood'))
        for s in (-1, 1): o.mb.box((0, -0.88, z + s * 0.39), (0.10, 1.04, 0.055), o.m('Gilt')); o.mb.box((0, -0.88 + s * 0.49, z), (0.10, 0.055, 0.78), o.m('Gilt'))
    piece('sign_bracket', bracket, [])
    G = 'Gold'
    def sym(name, f): piece('mark_' + name, f, [])                    # each about 0.6 m, drawn in the plane y, z round the origin, 0.05 thick either side of x = 0
    B = lambda o, y, z, sy, sz, r=0.0, m=G, t=0.11: o.mb.box((0, y, z), (t, sy, sz), o.m(m), (r, 0, 0))
    C = lambda o, y, z, r, m=G, t=0.11, n=16: o.mb.cyl((-t / 2, y, z), (t / 2, y, z), r, r, o.m(m), n)
    def T_(o, y, z, r, t, arc=math.tau, a=0.0, m=G):                   # a ring, or part of one, standing out on both faces of the board (which is 0.06 thick)
        for x in (-0.034, 0.034):
            if arc == math.tau: o.mb.torus((x, y, z), r, t, o.m(m), 18, 5, rot=(0, -math.pi / 2, 0))
            else: o.mb.tube([(x, y + r * math.cos(a + arc * k / 12), z + r * math.sin(a + arc * k / 12)) for k in range(13)], t, o.m(m), 6)
    sym('anchor', lambda o: (B(o, 0, 0.02, 0.05, 0.46), B(o, 0, 0.15, 0.26, 0.05), T_(o, 0, 0.27, 0.05, 0.02), T_(o, 0, -0.03, 0.2, 0.028, math.pi, math.pi), B(o, 0.2, -0.05, 0.1, 0.05, 0.8), B(o, -0.2, -0.05, 0.1, 0.05, -0.8)))
    sym('bed', lambda o: (B(o, 0.0, -0.08, 0.52, 0.09), B(o, 0.25, 0.02, 0.05, 0.36), B(o, -0.25, -0.06, 0.05, 0.22), B(o, 0.15, 0.02, 0.15, 0.09, 0, 'FlowerWhite', 0.13), T_(o, -0.08, 0.17, 0.1, 0.03, 4.2, 0.9)))
    sym('mortar', lambda o: (o.mb.lathe((0, -0.02, -0.24), [(0.12, 0), (0.12, 0.04), (0.08, 0.08), (0.17, 0.3), (0.19, 0.3)], o.m(G), 14, scale=(0.5, 1, 1)), B(o, 0.08, 0.16, 0.05, 0.34, -0.45)))
    sym('compass', lambda o: (T_(o, 0, 0, 0.26, 0.022), [B(o, 0, 0, 0.07 if k % 2 == 0 else 0.045, 0.46 if k % 2 == 0 else 0.3, k * math.pi / 4) for k in range(4)], C(o, 0, 0, 0.055, 'Red', 0.14)))
    sym('scales', lambda o: (B(o, 0, 0.0, 0.04, 0.5), B(o, 0, 0.2, 0.5, 0.035), B(o, 0, -0.25, 0.22, 0.04), [(B(o, s * 0.235, 0.1, 0.012, 0.2, s * 0.3), B(o, s * 0.17, 0.1, 0.012, 0.2, -s * 0.3), o.mb.lathe((0, s * 0.205, -0.06), [(0.001, 0), (0.09, 0.03), (0.12, 0.07)], o.m(G), 12, scale=(0.6, 1, 1))) for s in (-1, 1)]))
    sym('shears', lambda o: ([(B(o, s * 0.05, 0.1, 0.05, 0.36, s * 0.2), T_(o, s * 0.10, -0.17, 0.08, 0.022)) for s in (-1, 1)], C(o, 0, -0.03, 0.03, 'Iron', 0.14)))
    sym('sphere', lambda o: armillary(o, 0, 0, 0, 0.24, G))
    sym('ship', lambda o: (o.mb.tube([(0, -0.27, 0.0), (0, -0.2, -0.13), (0, 0, -0.18), (0, 0.18, -0.13), (0, 0.27, 0.04)], [0.03, 0.06, 0.075, 0.07, 0.035], o.m(G), 8), B(o, 0.0, 0.09, 0.025, 0.36), B(o, 0.02, 0.10, 0.24, 0.20, 0, 'FlowerWhite', 0.05), B(o, 0.02, 0.10, 0.045, 0.17, 0, 'Red', 0.07), B(o, 0.02, 0.10, 0.17, 0.045, 0, 'Red', 0.07)))
    sym('barrel', lambda o: barrel_(o, 0, 0, -0.27, 0.6, 0.0, 'Wood'))
    sym('loaf', lambda o: (blob(o, (0, 0, 0), (0.10, 0.25, 0.14), 'Bread', 2, 0.03), [B(o, y, 0.05, 0.03, 0.17, 0.3, 'Linen', 0.16) for y in (-0.12, 0, 0.12)]))
    sym('boot', lambda o: (B(o, 0.05, 0.06, 0.16, 0.36, 0, 'Leather'), B(o, -0.03, -0.16, 0.34, 0.11, 0, 'Leather'), B(o, 0.05, 0.23, 0.19, 0.07, 0, G), B(o, 0.09, -0.24, 0.09, 0.05, 0, 'Dark')))
    sym('horseshoe', lambda o: (T_(o, 0, 0.02, 0.19, 0.04, 4.6, -0.73), [C(o, 0.19 * math.cos(a), 0.02 + 0.19 * math.sin(a), 0.014, 'Dark', 0.12, 6) for a in (-0.3, 0.4, 1.1, 2.0, 2.7, 3.4)]))
    sym('jug', lambda o: (o.mb.lathe((0, 0.02, -0.25), [(0.10, 0), (0.17, 0.14), (0.16, 0.26), (0.08, 0.36), (0.11, 0.46), (0.09, 0.46)], o.m('Terracotta'), 14, scale=(0.6, 1, 1)), T_(o, -0.15, 0.02, 0.1, 0.022, 3.6, 1.35, 'Terracotta')))
    sym('fish', lambda o: (o.mb.blob((0, -0.03, 0), (0.06, 0.22, 0.10), o.m('Pewter'), 1, 3, 0.02), B(o, 0.23, 0.05, 0.05, 0.16, -0.7, 'Pewter', 0.05), B(o, 0.23, -0.05, 0.05, 0.16, 0.7, 'Pewter', 0.05), C(o, -0.17, 0.02, 0.018, 'Dark', 0.10, 8)))
    sym('spool', lambda o: (B(o, 0, 0.21, 0.3, 0.05, 0, 'Wood', 0.16), B(o, 0, -0.21, 0.3, 0.05, 0, 'Wood', 0.16), [o.mb.torus((0, 0, -0.15 + 0.05 * k), 0.085, 0.028, o.m('Red'), 14, 5) for k in range(7)]))
    sym('rope', lambda o: [T_(o, 0, 0.0, 0.21 - 0.055 * k, 0.027, math.tau, 0.0, 'OldRope') for k in range(4)])
    sym('cloth', lambda o: [o.mb.cyl((0, -0.24, -0.14 + 0.14 * k), (0, 0.24, -0.14 + 0.14 * k), 0.066, 0.066, o.m(m), 12) for k, m in enumerate(('Blue', 'Red', 'Ochre'))])
    sym('key', lambda o: (B(o, 0.04, 0, 0.34, 0.045), T_(o, -0.2, 0, 0.075, 0.022), B(o, 0.17, -0.06, 0.04, 0.1), B(o, 0.10, -0.05, 0.035, 0.08)))
    sym('cross', lambda o: (B(o, 0, 0, 0.13, 0.5, 0, 'Red'), B(o, 0, 0, 0.5, 0.13, 0, 'Red'), B(o, 0, 0, 0.04, 0.42, 0, 'FlowerWhite', 0.13), B(o, 0, 0, 0.42, 0.04, 0, 'FlowerWhite', 0.13)))
    sym('fruit', lambda o: ([blob(o, (0, y, z), (0.08, 0.1, 0.1), 'Orange', k, 0.0) for k, (y, z) in enumerate(((-0.1, -0.08), (0.1, -0.08), (0, 0.07)))], [B(o, s * 0.09, 0.2, 0.16, 0.06, s * 0.5, 'Leaves', 0.05) for s in (-1, 1)]))


# ============================================================================ run
row('Row_A', 6.0, 2, col='ShutterGreen', seed=1); row('Row_B', 7.0, 3, col='ShutterBlue', balcony=True, band='BlueBand', seed=2, chimney=-0.28); row('Row_C', 6.0, 3, col='Wood', upper='rotula', jetty=0.45, seed=3)
row('Row_D', 8.0, 2, col='ShutterBlue', upper='shutter', band='Ochre', seed=4, chimney=-0.25); row('Row_E', 7.0, 2, col='ShutterGreen', upper='rotula', seed=5); row('Row_Low', 8.0, 1, col='ShutterBlue', band='BlueBand', seed=6)
row('Shop_A', 7.0, 2, ground='shop', goods='food', col='ShutterGreen', seed=11); row('Shop_B', 8.0, 3, ground='shop', goods='cloth', col='ShutterBlue', balcony=True, seed=12, chimney=-0.25); row('Shop_C', 7.0, 3, ground='shop', goods='mix', col='Wood', upper='rotula', jetty=0.45, seed=13)
row('Shop_D', 8.0, 2, ground='shop', goods='pots', col='ShutterGreen', band='Ochre', seed=14); row('Shop_E', 7.0, 2, ground='shop', goods='fish', col='ShutterBlue', upper='rotula', seed=15, chimney=-0.28)
row('Row_Wide', 11.0, 2, col='ShutterGreen', band='Ochre', seed=21, chimney=0.34); row('Row_Wide3', 10.0, 3, col='ShutterBlue', balcony=False, seed=22, chimney=-0.32)
hall('Hall_Trade', 16.0, 10.0, 2); hall('Hall_Council', 14.0, 10.0, 2, turret=True); hall('Hall_Hospital', 18.0, 10.0, 2, cross=True); chapel(); works('Works_A'); works('Works_B', 9.0, 8.0, 'Plaster', True)
if __name__ == '__main__' and '--no-pieces' not in sys.argv: pieces(); signs()
export_glb(os.path.join(ROOT, 'assets', 'towns', 'kit_iberia.glb'))
sys.path.insert(0, os.path.join(HERE, '..', 'towns', 'things')); import mend_shapes; print('MENDED %d: %d gathered, %d parted' % tuple(mend_shapes.mend(os.path.join(ROOT, 'assets', 'towns', 'kit_iberia.glb'), 0.10, 0.16)))
META['_doc'] = 'Written by tools/blender/build_town_kit.py. Blender axes (x, y; the front toward -y): Godot z = -y.'
json.dump(META, open(os.path.join(ROOT, 'data', 'kits', 'iberia_models.json'), 'w'), indent=1)
print('KIT buildings %d, pieces %d' % (len(META['buildings']), len(META['pieces'])), 'tris', sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == 'MESH' for p in o.data.polygons))
for o in sorted((o for o in bpy.data.objects if o.type == 'MESH'), key=lambda o: -len(o.data.polygons))[:14]: print('   ', o.name, len(o.data.polygons))
