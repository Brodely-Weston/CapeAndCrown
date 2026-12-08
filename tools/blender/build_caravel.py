"""
Tidewake — stylized Caravela Latina generator for Blender 5.x

Run (from the repository root):
    blender --background --python tools/blender/build_caravel.py -- --out godot/assets/models/caravel.glb
or with the bpy module:
    python tools/blender/build_caravel.py --out godot/assets/models/caravel.glb

Axes (Blender): +X starboard, +Y bow, +Z up. Waterline at Z = 0. Length 18 m, beam 5 m.
glTF export converts to Godot's Y-up, so the bow faces -Z in Godot (Godot's "forward").

Named nodes used by Godot (ship.gd):
    Pivot_Main / Pivot_Mizzen   yard pivots (rotate around Y to brace the yard)
    Sail_Main / Sail_Mizzen     sails (scale local Y to furl toward the yard, scale X to flip the belly)
    FlagPole / EnsignPole       rotate around Y to stream downwind
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tw_common import *

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
OUT, PREVIEW = 'caravel.glb', None
for i, a in enumerate(argv):
    if a == '--out': OUT = argv[i + 1]
    if a == '--preview': PREVIEW = argv[i + 1]
OUT = os.path.abspath(OUT)

# ------------------------------------------------------------------ hull lines
L, B = 18.0, 5.0
MAIN_DECK, TOLDA_DECK, TOLDA_T = 1.25, 2.55, 0.28

def half_beam(t):
    if t > 0.45: return B / 2 * max(0.0, 1 - ((t - 0.45) / 0.55) ** 2.2) ** 0.62
    return B / 2 * (1 - 0.36 * ((0.45 - t) / 0.45) ** 1.8)
def _ss(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def sheer(t):
    # main sheer + a stepped-up bulwark around the sterncastle (tolda) so its sides are closed
    return 1.7 + 0.75 * (max(0.0, t - 0.72) / 0.28) ** 2 + _ss(TOLDA_T + 0.035, TOLDA_T - 0.02, t) * (1.5 + 0.35 * max(0.0, TOLDA_T - t) / TOLDA_T)
def keel_z(t):
    if t < 0.5: return -1.7 + 0.25 * ((0.5 - t) / 0.5) ** 2
    return -1.7 * max(0.0, 1 - ((t - 0.5) / 0.5) ** 3) ** 0.7
def deck_z(t): return TOLDA_DECK if t < TOLDA_T else MAIN_DECK + 0.12 * (max(0.0, t - 0.6) / 0.4) ** 2
def hull_pt(t, s):
    hb, zs, zk = half_beam(t), sheer(t), keel_z(t)
    a = s * math.pi / 2; p = 0.62 + 0.9 * abs(t - 0.45)
    x = hb * math.sin(a) ** p
    x *= 1 - 0.05 * max(0.0, (s - 0.78) / 0.22) ** 2
    z = zk + (zs - zk) * (1 - math.cos(a))
    y = -L / 2 + t * L
    v = (z - zk) / max(0.01, zs - zk)
    if t > 0.8: y += (t - 0.8) / 0.2 * 0.9 * v * v
    if t < 0.04: y -= (1 - t / 0.04) * 0.4 * v
    return Vector((x, y, z))
def edge_x(t, z):
    best = 0.0
    for j in range(41):
        p = hull_pt(t, j / 40)
        if p.z <= z: best = p.x
    return best

# ------------------------------------------------------------------ sail / flag textures
def sail_tex(name, corners, cross=True):
    """Canvas with stitched panels, corner patches, reef band, soft stress wrinkles and the Cross of the Order of Christ."""
    S = 1024; yy, xx = np.mgrid[0:S, 0:S] / S                     # xx = u, yy = 1 - v (row 0 = top = yard)
    a = np.ones((S, S, 3)) * np.array([0.93, 0.89, 0.80]); hgt = np.zeros((S, S))
    weave = periodic_noise(S, 64, 3, 2); a *= (0.97 + 0.05 * weave)[..., None]
    seam = (np.abs(((xx * 26) % 1) - 0.5) > 0.47).astype(float)
    a *= (1 - 0.13 * seam)[..., None]; hgt += seam * 0.5
    (tu, tv), (pu, pv), (cu, cv) = [(u, 1 - v) for (u, v) in corners]
    for (u0, v0, sz) in ((tu, tv, 0.05), (pu, pv, 0.05), (cu, cv, 0.06)):   # reinforcement patches
        d = np.hypot(xx - u0, yy - v0); m = d < sz
        a[m] *= 0.95; hgt[m] += 0.2
    for (u0, v0) in ((tu, tv), (pu, pv)):                          # stress wrinkles radiating toward the clew
        ang = np.arctan2(yy - v0, xx - u0); d = np.hypot(xx - u0, yy - v0)
        jitter = periodic_noise(S, 8, 11, 3) * 3.0
        w = (np.sin(ang * 34 + jitter) * 0.5 + 0.5) ** 8 * np.exp(-d * 9.0)
        a *= (1 - 0.05 * w)[..., None]; hgt += w * 0.35
    reef = np.abs(yy - (min(tv, pv) + 0.16)) < 0.003                # reef band with points
    a[reef] *= 0.75
    pts = reef & ((xx * 60) % 1 < 0.15); a[np.roll(pts, 6, 0)] *= 0.6
    grad = np.clip((yy - min(tv, pv)) / max(0.05, cv - min(tv, pv)), 0, 1); a *= (1 - 0.07 * grad)[..., None]
    if cross:
        cxu, cyv = (tu + pu + cu) / 3, (tv + pv + cv) / 3
        X, Y = (xx - cxu) * S, (yy - cyv) * S; A, n, W = 180, 34, 100
        def arm(u, v):
            half = n / 2 + (W - n) / 2 * np.clip(u / A, 0, 1) ** 1.6
            return (u >= 0) & (u <= A - 10 * (1 - (np.abs(v) / (W / 2)) ** 2)) & (np.abs(v) <= half)
        m = arm(-Y, X) | arm(Y, X) | arm(X, Y) | arm(-X, Y)
        a[m] = np.array([0.60, 0.05, 0.09]) * (0.95 + 0.08 * weave[m])[:, None] * (1 - 0.12 * seam[m])[:, None]
        inner = ((np.abs(X) < 6) & (np.abs(Y) < A - 34)) | ((np.abs(Y) < 6) & (np.abs(X) < A - 34))
        a[inner] = [0.95, 0.92, 0.85]
    return save_png(name, a), save_png(name + '_n', normal_from_height(hgt * 0.4 + weave * 0.05, 2.0), colorspace='Non-Color')

def flag_tex():
    a = np.ones((80, 128, 3)) * np.array([0.95, 0.93, 0.88])
    a[8:72, 54:74] = [0.70, 0.08, 0.12]; a[30:50, 20:108] = [0.70, 0.08, 0.12]
    a[14:66, 61:67] = [0.95, 0.93, 0.88]; a[37:43, 26:102] = [0.95, 0.93, 0.88]
    return save_png('flag_portugal', a)
def pennant_tex():
    a = np.ones((32, 256, 3)) * np.array([0.95, 0.93, 0.88]); a[:, :40] = [0.70, 0.08, 0.12]; a[13:19, 40:] = [0.70, 0.08, 0.12]
    return save_png('pennant', a)

# ------------------------------------------------------------------ build
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    hp, hpn = planks_tex('hull_planks', 1024, 20, [0.60, 0.42, 0.25], 0.22, grime=0.25, seed=2)
    hd, hdn = planks_tex('hull_tarred', 1024, 20, [0.30, 0.21, 0.14], 0.18, grime=0.15, seed=3)
    hb_, hbn = planks_tex('hull_band', 512, 6, [0.46, 0.17, 0.11], 0.12, nails=False, seed=4)
    bt, btn = planks_tex('hull_bottom', 512, 10, [0.88, 0.84, 0.74], 0.08, 0.85, 0.03, grime=0.2, seed=5)
    dk, dkn = planks_tex('deck_planks', 1024, 14, [0.80, 0.64, 0.43], 0.16, seed=6)
    wd, wdn = planks_tex('wood_light', 512, 6, [0.64, 0.47, 0.29], 0.2, seed=7)
    M = [material('Hull', img=hp, normal=hpn, normal_strength=0.8), material('HullBottom', img=bt, normal=btn, normal_strength=0.4),
         material('Deck', img=dk, normal=dkn, normal_strength=0.7), material('Wood', img=wd, normal=wdn, normal_strength=0.5),
         material('DarkWood', (0.24, 0.16, 0.10)), material('Spar', (0.66, 0.50, 0.32)), material('Rope', (0.47, 0.38, 0.25), rough=1),
         material('Iron', (0.16, 0.16, 0.18), rough=0.5, metal=0.6), material('Bronze', (0.36, 0.21, 0.07), rough=0.4, metal=0.8),
         material('Glass', (1.0, 0.85, 0.5), emit=(1.0, 0.65, 0.25)), material('Canvas', (0.82, 0.76, 0.60), rough=1),
         material('HullTarred', img=hd, normal=hdn, normal_strength=0.8), material('HullBand', img=hb_, normal=hbn, normal_strength=0.5)]
    HULL, BOTTOM, DECK, WOOD, DARK, SPAR, ROPE, IRON, BRONZE, GLASS, CANVAS, TARRED, BAND = range(13)
    root = empty('Caravel', (0, 0, 0))

    # ---- hull shell (zones: tallow bottom, tarred lower hull, natural planking, painted sheer strake)
    hb = MB(); NS, NJ = 96, 28
    for side in (1, -1):
        rows = [[(hull_pt(i / NS, j / NJ).x * side, hull_pt(i / NS, j / NJ).y, hull_pt(i / NS, j / NJ).z) for j in range(NJ + 1)] for i in range(NS + 1)]
        start = len(hb.f)
        hb.grid(rows, HULL, uvs=lambda i, j: [(i / NS * 3, j / NJ), ((i + 1) / NS * 3, j / NJ), ((i + 1) / NS * 3, (j + 1) / NJ), (i / NS * 3, (j + 1) / NJ)])
        for k, fi in enumerate(range(start, len(hb.f))):
            j = k % NJ; s = (j + 0.5) / NJ
            zc = sum(hb.v[q].z for q in hb.f[fi]) / 4
            hb.mat[fi] = BOTTOM if zc < -0.05 else TARRED if s < 0.62 else BAND if 0.80 < s < 0.93 else HULL
            if side < 0: hb.f[fi] = list(reversed(hb.f[fi])); hb.uv[fi] = list(reversed(hb.uv[fi]))
    f0 = hb.f[NJ * (NS // 2) + NJ // 2]; nrm = (hb.v[f0[1]] - hb.v[f0[0]]).cross(hb.v[f0[2]] - hb.v[f0[0]])
    if nrm.x < 0:
        hb.f = [list(reversed(f)) for f in hb.f]; hb.uv = [list(reversed(u)) for u in hb.uv]
    # decks
    def deck_rows(t0, t1, n, zf):
        rows = []
        for i in range(n + 1):
            t = t0 + (t1 - t0) * i / n; z = zf(t); x = max(0.02, edge_x(t, z) - 0.07); y = hull_pt(t, 0.9).y
            rows.append([(-x, y, z), (x, y, z)])
        return rows
    hb.grid(deck_rows(0.012, 0.985, 50, lambda t: MAIN_DECK if t < TOLDA_T else deck_z(t)), DECK, uvs=lambda i, j: [(i / 50 * 6, j), ((i + 1) / 50 * 6, j), ((i + 1) / 50 * 6, j + 1), (i / 50 * 6, j + 1)])
    hb.grid(deck_rows(0.0, TOLDA_T + 0.004, 14, lambda t: TOLDA_DECK), DECK, uvs=lambda i, j: [(i / 14 * 1.7, j), ((i + 1) / 14 * 1.7, j), ((i + 1) / 14 * 1.7, j + 1), (i / 14 * 1.7, j + 1)])
    for sd in (1, -1):
        rows = []
        for i in range(61):
            t = i / 60; zs = sheer(t); zd = min(deck_z(t), zs - 0.05); x = (edge_x(t, zs - 0.01) - 0.07) * sd; y = hull_pt(t, 1).y
            rows.append([(x, y, zd), (x, y, zs)])
        st = len(hb.f); hb.grid(rows, WOOD, uvs=lambda i, j: [(i / 60 * 8, j * 0.3), ((i + 1) / 60 * 8, j * 0.3), ((i + 1) / 60 * 8, (j + 1) * 0.3), (i / 60 * 8, (j + 1) * 0.3)])
        if sd > 0:
            for fi in range(st, len(hb.f)): hb.f[fi] = list(reversed(hb.f[fi]))
        # cap rail, wales, rubbing skids, scuppers
        hb.tube([(hull_pt(i / 60 * 0.995, 1).x * sd + 0.02 * sd, hull_pt(i / 60 * 0.995, 1).y, hull_pt(i / 60 * 0.995, 1).z + 0.04) for i in range(61)], 0.08, DARK, 8)
        for s in (0.62, 0.80):
            hb.tube([((hull_pt(0.02 + i / 60 * 0.95, s).x + 0.045) * sd, hull_pt(0.02 + i / 60 * 0.95, s).y, hull_pt(0.02 + i / 60 * 0.95, s).z) for i in range(61)], 0.09, DARK, 8)
        for t in (0.36, 0.52, 0.66):
            pts = [((hull_pt(t, s).x + 0.07) * sd, hull_pt(t, s).y, hull_pt(t, s).z) for s in np.linspace(0.5, 0.98, 8)]
            hb.tube(pts, 0.055, DARK, 6)
        for i in range(10):
            t = 0.33 + i * 0.055; p_ = hull_pt(t, 0.84)
            hb.box(((p_.x + 0.02) * sd, p_.y, p_.z + 0.05), (0.06, 0.22, 0.09), DARK)
        for i in range(6):
            t = 0.02 + i * 0.045; a_, b_ = hull_pt(t, 0.82), hull_pt(t, 1)
            hb.cyl(((a_.x + 0.05) * sd, a_.y, a_.z), ((b_.x + 0.05) * sd, b_.y, b_.z), 0.05, 0.05, DARK, 6)
        h = hull_pt(0.93, 0.83); hb.cyl(((h.x - 0.02) * sd, h.y, h.z), ((h.x + 0.08) * sd, h.y, h.z), 0.12, 0.12, IRON, 10)
        hb.torus(((h.x + 0.08) * sd, h.y, h.z), 0.14, 0.04, DARK, 12, 4, rot=(0, math.pi / 2, 0))
        # cathead beam at the bow
        c = hull_pt(0.88, 1.0); hb.box(((c.x + 0.35) * sd, c.y, c.z + 0.05), (0.9, 0.22, 0.22), DARK, (0, 0, 0.35 * sd))
        # channels (chainwale boards) for the shrouds
        for (t0, t1) in ((0.58, 0.68), (0.22, 0.29)):
            ca, cb = hull_pt(t0, 0.9), hull_pt(t1, 0.9)
            hb.box((((ca.x + cb.x) / 2 + 0.22) * sd, (ca.y + cb.y) / 2, (ca.z + cb.z) / 2), (0.36, abs(cb.y - ca.y) + 0.4, 0.08), DARK)
    # transom with framed windows and carved rail
    tp = [hull_pt(0, j / 18) for j in range(19)]
    loop = [(-p.x, p.y - 0.01, p.z) for p in reversed(tp)] + [(p.x, p.y - 0.01, p.z) for p in tp[1:]]
    base = len(hb.v); hb.v += [Vector(p) for p in loop]
    hb.face([base + i for i in range(len(loop))], [((p[0] + 2) / 2, p[2] / 1.5) for p in loop], HULL)
    for x in (-0.6, 0.6):
        hb.box((x, -L / 2 - 0.40, 2.85), (0.62, 0.06, 0.5), DARK); hb.box((x, -L / 2 - 0.44, 2.85), (0.44, 0.06, 0.34), GLASS)
        hb.box((x, -L / 2 - 0.47, 2.85), (0.04, 0.04, 0.34), DARK); hb.box((x, -L / 2 - 0.47, 2.85), (0.44, 0.04, 0.04), DARK)
    hb.box((0, -L / 2 - 0.38, 2.5), (2.8, 0.12, 0.14), DARK); hb.box((0, -L / 2 - 0.42, 3.2), (2.4, 0.1, 0.1), BAND)
    # keel, stem, sternpost
    hb.tube([(0, -L / 2 + i / 40 * L, keel_z(i / 40) - 0.08) for i in range(41)], 0.14, DARK, 6)
    stem = [(0, hull_pt(1, j / 14).y + 0.06, hull_pt(1, j / 14).z) for j in range(15)] + [(0, hull_pt(1, 1).y + 0.25, sheer(1) + 0.5)]
    hb.tube(stem, 0.13, DARK, 8)
    hb.cyl((0, -L / 2 - 0.02, keel_z(0)), (0, -L / 2 - 0.42, sheer(0) + 0.1), 0.13, 0.13, DARK, 8)
    # pintles / gudgeons on the sternpost (the rudder itself is a separate object so it can turn)
    for z in (-0.9, 0.2, 1.3):
        hb.torus((0, -L / 2 - 0.1 - z * 0.12, z), 0.12, 0.035, IRON, 10, 4)
    # tolda bulkhead, door, windows, balustrade, ladder
    yb = hull_pt(TOLDA_T, 0.9).y + 0.02; w = edge_x(TOLDA_T, TOLDA_DECK) - 0.08
    hb.box((0, yb, (MAIN_DECK + TOLDA_DECK) / 2), (w * 2, 0.08, TOLDA_DECK - MAIN_DECK), WOOD, uv_scale=1.5)
    hb.box((0, yb + 0.03, MAIN_DECK + 0.53), (0.8, 0.1, 1.08), DARK); hb.box((0, yb + 0.06, MAIN_DECK + 0.53), (0.66, 0.06, 0.95), WOOD)
    hb.torus((0.22, yb + 0.1, MAIN_DECK + 0.55), 0.04, 0.01, IRON, 8, 4, rot=(math.pi / 2, 0, 0))
    for x in (-1.3, 1.3): hb.box((x, yb + 0.03, MAIN_DECK + 0.85), (0.42, 0.1, 0.36), DARK); hb.box((x, yb + 0.06, MAIN_DECK + 0.85), (0.3, 0.06, 0.26), GLASS)
    hb.box((0, yb, TOLDA_DECK + 0.62), (w * 2, 0.14, 0.08), DARK)
    for i in range(15):
        x = -w + 2 * w * i / 14; hb.lathe((x, yb, TOLDA_DECK), [(0.05, 0), (0.06, 0.08), (0.035, 0.18), (0.055, 0.32), (0.035, 0.5), (0.05, 0.6)], WOOD, 6)
    for i in range(5): hb.box((1.7, yb + 0.25 + i * 0.12, MAIN_DECK + 0.25 + i * 0.26), (0.6, 0.18, 0.05), WOOD)
    for x in (1.38, 2.02): hb.cyl((x, yb + 0.15, MAIN_DECK), (x, yb + 0.75, TOLDA_DECK + 0.1), 0.035, 0.035, WOOD, 5)

    # ---- masts, rigging, props
    rig = MB(); pr = MB()
    masts = [dict(name='Main', y=2.9, foot=MAIN_DECK, h=14.2, r0=0.24, rake=0.13, yard=19.0, fore=0.45, ang=0.95, clew=(-2.2, 1.55), shrouds=(0.6, 0.63, 0.66), sheet=(1.2, -1.2, 2.0)),
             dict(name='Mizzen', y=-5.3, foot=TOLDA_DECK, h=9.0, r0=0.16, rake=0.10, yard=11.5, fore=0.45, ang=0.95, clew=(-8.4, 3.4), shrouds=(0.24, 0.27), sheet=(0.9, -8.3, 3.2))]
    main_top = None
    for md in masts:
        y, foot, h, r0, rake = md['y'], md['foot'], md['h'], md['r0'], md['rake']
        top = Vector((0, y + h * math.sin(rake), foot + h * math.cos(rake)))
        axis = (top - Vector((0, y, foot))).normalized()
        hb.cyl((0, y, foot), tuple(top), r0, r0 * 0.55, SPAR, 12)
        hb.cyl((0, y, foot), (0, y, foot + 0.18), r0 * 1.7, r0 * 1.5, DARK, 12)
        for k in range(5):  # rope wooldings around the mast
            c = Vector((0, y, foot)) + axis * (1.2 + k * 0.55); rr = r0 * (1 - (c.z - foot) / h * 0.45) + 0.025
            hb.torus(tuple(c), rr, 0.03, ROPE, 12, 4, rot=(rake, 0, 0))
        hb.box((0, top.y - 0.05, top.z - 0.35), (r0 * 2.6, r0 * 2.6, 0.9), DARK, (rake, 0, 0))
        for sx in (-1, 1): pr.cyl((sx * r0 * 1.3, top.y - 0.05, top.z - 0.35), (sx * r0 * 1.3 + 0.01, top.y - 0.05, top.z - 0.1), 0.06, 0.06, DARK, 6)
        if main_top is None: main_top = top
        # pin rail with belaying pins around the mast foot
        pr.box((0, y - 0.55, foot + 0.55), (1.6, 0.12, 0.1), DARK)
        for k in range(7): pr.cyl((-0.6 + k * 0.2, y - 0.55, foot + 0.45), (-0.6 + k * 0.2, y - 0.55, foot + 0.75), 0.022, 0.022, WOOD, 5)
        for sx in (-0.75, 0.75): pr.box((sx, y - 0.55, foot + 0.28), (0.1, 0.1, 0.56), DARK)
        for sd in (1, -1):
            for tt in md['shrouds']:
                hp_ = hull_pt(tt, 0.9); bot = Vector(((hp_.x + 0.38) * sd, hp_.y, hp_.z + 0.05)); hi = Vector((0.12 * sd, top.y - 0.1, top.z - 0.8))
                mid = bot + (hi - bot) * 0.13
                rig.cyl(tuple(hi), tuple(mid), 0.03, 0.03, ROPE, 5, False)
                for o in (-0.05, 0.05): rig.cyl((mid.x + o, mid.y, mid.z), (bot.x + o, bot.y, bot.z), 0.012, 0.012, ROPE, 4, False)
                pr.lathe(tuple(mid), [(0.001, -0.14), (0.08, -0.08), (0.09, 0), (0.08, 0.08), (0.001, 0.14)], DARK, 6)
                pr.lathe(tuple(bot + Vector((0, 0, 0.12))), [(0.001, -0.1), (0.07, -0.05), (0.075, 0), (0.07, 0.05), (0.001, 0.1)], DARK, 6)
                a_, b_ = hull_pt(tt, 0.72), hull_pt(tt, 0.9)
                pr.cyl(((a_.x + 0.06) * sd, a_.y, a_.z), (bot.x, bot.y, bot.z + 0.05), 0.025, 0.025, IRON, 4)
        # ---- yard pivot
        attach = Vector((0, y + h * 0.8 * math.sin(rake), foot + h * 0.8 * math.cos(rake)))
        piv = empty('Pivot_' + md['name'], tuple(attach), root)
        ang = md['ang']; Rinv = Matrix.Rotation(ang, 3, 'X')
        to_local = lambda p, attach=attach, Rinv=Rinv: Rinv @ (Vector(p) - attach)
        Ly = md['yard']; yf, ya = Ly * md['fore'], -Ly * (1 - md['fore'])
        yd = MB()
        yd.cyl((0, yf, 0), (0, yf - Ly * 0.62, 0), 0.06, 0.14, SPAR, 10)
        yd.cyl((0.1, ya + Ly * 0.62, 0.05), (0.1, ya, 0.05), 0.13, 0.05, SPAR, 10)
        for i in range(9): yd.torus((0.05, yf - Ly * 0.38 - i * Ly * 0.028, 0.02), 0.2, 0.03, ROPE, 10, 4, rot=(math.pi / 2, 0, 0))
        yd.torus((-0.05, 0, 0.1), r0 * 1.3, 0.05, ROPE, 12, 5, rot=(0, math.pi / 2, 0))
        tl = to_local(top)
        for o in (-0.06, 0.06): yd.cyl((o, 0.4, 0.1), (tl.x + o, tl.y, tl.z - 0.4), 0.03, 0.03, ROPE, 5, False)   # double halyard
        yd.lathe((0, 0.45, 0.25), [(0.001, -0.18), (0.1, -0.1), (0.11, 0), (0.1, 0.1), (0.001, 0.18)], 4, 6)            # halyard block
        tack = (0, hull_pt(1, 1).y + 0.15, sheer(1) + 0.4) if md['name'] == 'Main' else (0, -1.6, MAIN_DECK + 2.6)
        tk = to_local(tack); yd.cyl((0, yf - 0.1, -0.05), tuple(tk), 0.03, 0.03, ROPE, 5, False)
        # brace (vang) from the yard peak down to the quarter
        for sx in (-1, 1):
            q = to_local((sx * 1.6, -L / 2 + 0.8, sheer(0.05) + 0.1)); yd.cyl((0, ya + 0.5, 0), tuple(q), 0.02, 0.02, ROPE, 4, False)
        yo = yd.build('Yard_' + md['name'], M, piv); yo.rotation_euler = (-ang, 0, 0)
        # ---- sail
        cl = to_local((0, md['clew'][0], md['clew'][1]))
        Tp, Pp, Cp = Vector((0, yf - 0.25, -0.12)), Vector((0, ya + 0.3, -0.12)), Vector((0, cl.y, cl.z))
        N = 26; size = (Tp - Pp).length
        ymin, ymax = min(Tp.y, Pp.y, Cp.y), max(Tp.y, Pp.y, Cp.y); span = max(ymax - ymin, -Cp.z + 0.2)
        UV = lambda p: ((p.y - ymin) / span, 1 + p.z / span)
        sm = MB(); idx = {}
        for i in range(N + 1):
            for j in range(N + 1 - i):
                a, b = i / N, j / N; c = 1 - a - b
                p = Tp * a + Pp * b + Cp * c
                p.x += 27 * a * b * c * size * 0.075 + math.sin(math.pi * (1 - c)) * c * 0.4
                p.x += 0.04 * math.sin(a * 23 + b * 7) * (1 - c)    # slight cloth ripple
                idx[(i, j)] = sm.add_v(p)
        for i in range(N):
            for j in range(N - i):
                tri = [idx[(i, j)], idx[(i + 1, j)], idx[(i, j + 1)]]
                sm.face(tri, [UV(sm.v[k]) for k in tri], 0)
                if j < N - i - 1:
                    tri = [idx[(i + 1, j)], idx[(i + 1, j + 1)], idx[(i, j + 1)]]
                    sm.face(tri, [UV(sm.v[k]) for k in tri], 0)
        img, nimg = sail_tex('sail_' + md['name'].lower(), [UV(Tp), UV(Pp), UV(Cp)])
        smat = material('Sail_' + md['name'], img=img, normal=nimg, normal_strength=0.5, rough=1)
        for (p, q) in ((Tp, Cp), (Cp, Pp)):
            sm.cyl((0.02, p.y, p.z), (0.02, q.y, q.z), 0.025, 0.025, 1, 4, False)
        sh = to_local(md['sheet']); sm.cyl((0.05, Cp.y, Cp.z), tuple(sh), 0.02, 0.02, 1, 4, False)   # sheet
        sm.lathe((0.05, Cp.y, Cp.z - 0.15), [(0.001, -0.14), (0.08, -0.07), (0.09, 0), (0.08, 0.07), (0.001, 0.14)], 1, 6)
        so = sm.build('Sail_' + md['name'], [smat, M[ROPE]], piv, smooth=True); so.rotation_euler = (-ang, 0, 0)

    # ---- deck furniture
    pr.box((0, 0.4, MAIN_DECK + 0.11), (1.5, 2.0, 0.22), DARK)
    for i in range(-6, 7): pr.box((i * 0.11, 0.4, MAIN_DECK + 0.23), (0.04, 1.9, 0.04), WOOD)
    for i in range(-8, 9): pr.box((0, 0.4 + i * 0.11, MAIN_DECK + 0.24), (1.4, 0.04, 0.04), WOOD)
    # ship's boat upside down on chocks
    pr.lathe((0, -1.6, MAIN_DECK + 0.3), [(1.0 * math.cos(a), 1.0 * math.sin(a)) for a in np.linspace(0, math.pi / 2, 9)][::-1] + [(0.001, 0)], WOOD, 18, scale=(0.75, 1.7, 0.42))
    pr.box((0, -1.6, MAIN_DECK + 0.72), (0.06, 3.3, 0.06), DARK)
    for yy in (-2.6, -0.6): pr.box((0, yy, MAIN_DECK + 0.12), (1.3, 0.16, 0.24), DARK)
    # barrels, crates, sacks, coils
    bprof = [(0.001, 0)] + [(0.3 + 0.06 * math.sin(i / 8 * math.pi), i / 8 * 0.8) for i in range(9)] + [(0.001, 0.8)]
    for (x, y) in [(1.3, -3.6), (1.3, -2.9), (0.75, -3.25), (-1.35, -3.5), (-1.35, 4.8), (-0.8, 5.1)]:
        pr.lathe((x, y, MAIN_DECK), bprof, WOOD, 14)
        for hz in (0.12, 0.4, 0.68): pr.torus((x, y, MAIN_DECK + hz), 0.335, 0.02, IRON, 16, 4)
    for (x, y, r) in [(1.25, 3.8, 0.2), (1.2, 4.6, -0.1), (-1.25, 3.9, 0.05)]:
        pr.box((x, y, MAIN_DECK + 0.28), (0.7, 0.7, 0.55), WOOD, (0, 0, r), uv_scale=0.7)
        pr.box((x, y, MAIN_DECK + 0.28), (0.72, 0.06, 0.57), DARK, (0, 0, r))
    for k, (x, y) in enumerate([(-1.1, 2.2), (-0.8, 2.5), (-1.25, 2.6)]):
        pr.lathe((x, y, MAIN_DECK), [(0.001, 0), (0.28, 0.02), (0.3, 0.2), (0.22, 0.42), (0.08, 0.5), (0.001, 0.5)], CANVAS, 10, scale=(1, 0.8, 1), rot=(0, 0, k))
    for (x, y, z) in [(0.6, 1.9, MAIN_DECK), (-0.6, 1.9, MAIN_DECK), (-1.0, -8.0, TOLDA_DECK), (-0.5, -4.6, MAIN_DECK), (0.4, 6.0, MAIN_DECK + 0.1)]:
        pr.torus((x, y, z + 0.06), 0.28, 0.06, ROPE, 18, 6); pr.torus((x, y, z + 0.16), 0.22, 0.055, ROPE, 16, 6)
    # windlass with bars
    pr.cyl((-1.0, 6.6, MAIN_DECK + 0.45), (1.0, 6.6, MAIN_DECK + 0.45), 0.2, 0.2, WOOD, 12)
    for x in (-1.05, 1.05): pr.box((x, 6.6, MAIN_DECK + 0.4), (0.16, 0.4, 0.8), DARK)
    for k in range(4):
        a = k * math.pi / 4; pr.cyl((0.6, 6.6 - math.cos(a) * 0.5, MAIN_DECK + 0.45 - math.sin(a) * 0.5), (0.6, 6.6 + math.cos(a) * 0.5, MAIN_DECK + 0.45 + math.sin(a) * 0.5), 0.03, 0.03, DARK, 5)
    # bitts, firebox (cook stove) with chimney, binnacle
    for x in (-0.55, 0.55): pr.box((x, 3.9, MAIN_DECK + 0.45), (0.16, 0.16, 0.9), DARK)
    pr.box((0, 3.9, MAIN_DECK + 0.75), (1.3, 0.14, 0.12), DARK)
    pr.box((0.9, 5.6, MAIN_DECK + 0.35), (0.9, 0.8, 0.7), DARK); pr.box((0.9, 5.6, MAIN_DECK + 0.72), (0.95, 0.85, 0.06), IRON)
    pr.cyl((1.1, 5.8, MAIN_DECK + 0.72), (1.1, 5.8, MAIN_DECK + 1.5), 0.1, 0.08, IRON, 8)
    pr.box((0, -3.2, MAIN_DECK + 0.45), (0.45, 0.45, 0.9), WOOD); pr.lathe((0, -3.2, MAIN_DECK + 0.9), [(0.2, 0), (0.18, 0.18), (0.001, 0.22)], BRONZE, 10)
    # stern lantern
    lz = sheer(0) + 0.05; ly = -L / 2 - 0.3
    pr.cyl((0, ly, lz), (0, ly, lz + 1.2), 0.05, 0.05, IRON, 6)
    pr.lathe((0, ly, lz + 1.14), [(0.001, 0), (0.12, 0), (0.17, 0.42), (0.001, 0.42)], GLASS, 6)
    for k in range(6):
        a = k / 6 * math.tau; pr.cyl((math.cos(a) * 0.16, ly + math.sin(a) * 0.16, lz + 1.15), (math.cos(a) * 0.17, ly + math.sin(a) * 0.17, lz + 1.56), 0.012, 0.012, IRON, 4)
    pr.lathe((0, ly, lz + 1.56), [(0.22, 0), (0.001, 0.25)], IRON, 6)
    # anchors with cable
    for sd in (1, -1):
        p = hull_pt(0.86, 0.95); c = Vector(((p.x + 0.2) * sd, p.y, p.z - 0.55))
        pr.cyl(c + Vector((0, 0, -0.85)), c + Vector((0, 0, 0.85)), 0.05, 0.05, IRON, 6)
        pr.torus(c + Vector((0, 0, -0.85)), 0.42, 0.045, IRON, 10, 5, math.pi, rot=(math.pi / 2, math.pi, 0))
        for s_ in (-1, 1): pr.lathe(c + Vector((s_ * 0.42, 0, -0.85)), [(0.001, 0), (0.12, 0.05), (0.001, 0.2)], IRON, 4, rot=(0, -0.5 * s_, 0))
        pr.box(c + Vector((0, 0, 0.75)), (0.08, 1.1, 0.08), WOOD)
        pr.torus(c + Vector((0, 0, 0.95)), 0.1, 0.02, IRON, 8, 4, rot=(0, math.pi / 2, 0))
        hh = hull_pt(0.93, 0.83); rig.tube([c + Vector((0, 0, 0.95)), Vector(((hh.x + 0.15) * sd, hh.y - 0.3, hh.z - 0.3)), Vector(((hh.x + 0.08) * sd, hh.y, hh.z))], 0.035, ROPE, 5)
    # swivel guns
    for sd in (1, -1):
        for t in (0.4, 0.5, 0.74):
            zs = sheer(t); x = (edge_x(t, zs) - 0.02) * sd; y = hull_pt(t, 1).y; c = Vector((x, y, zs + 0.08))
            pr.cyl(c, c + Vector((0, 0, 0.3)), 0.03, 0.03, IRON, 5)
            pr.torus(c + Vector((0, 0, 0.32)), 0.08, 0.02, IRON, 8, 4, math.pi, rot=(math.pi / 2, 0, 0))
            pr.lathe(c + Vector((-0.38 * sd, 0, 0.36)), [(0.001, 0), (0.08, 0), (0.085, 0.12), (0.075, 0.15), (0.06, 0.8), (0.07, 0.86), (0.07, 0.93), (0.03, 0.93)], BRONZE, 10, rot=(0, math.pi / 2 * sd, 0))
            pr.cyl(c + Vector((-0.38 * sd, 0, 0.36)), c + Vector((-0.85 * sd, 0, 0.36)), 0.015, 0.015, IRON, 4)
    rig.cyl(tuple(main_top + Vector((0, 0, -0.1))), tuple(main_top + Vector((0, 0, 1.6))), 0.03, 0.03, SPAR, 5)
    rig.cyl((0, -L / 2 - 0.5, sheer(0)), (0, -L / 2 - 0.55, sheer(0) + 2.4), 0.03, 0.03, SPAR, 5)

    # ---- steering: rudder hung on the raked sternpost, its stock rising above the taffrail, and a tiller
    # lying over the sterncastle deck. Rudder and tiller share the stock, so Godot turns both together
    # (object 'Rudder' about its local axis = the sternpost line; 'Tiller' is its child).
    RAKE = 0.12
    hinge = Vector((0, -L / 2 - 0.12, 0.0))
    rud = MB()
    prof = [(0.05, -1.55), (-1.0, -1.55), (-0.8, 0.4), (-0.38, 2.2), (-0.12, 2.6), (0.05, 2.6)]
    rb = len(rud.v)
    for x in (-0.08, 0.08):
        for (dy, z) in prof: rud.v.append(Vector((x, dy, z)))
    n = len(prof)
    rud.face([rb + i for i in range(n)], [((dy + 1) / 1.2, (z + 1.6) / 4.5) for dy, z in prof], WOOD, False)
    rud.face([rb + n + i for i in reversed(range(n))], [((prof[i][0] + 1) / 1.2, (prof[i][1] + 1.6) / 4.5) for i in reversed(range(n))], WOOD, False)
    for i in range(n):
        j = (i + 1) % n; rud.face([rb + i, rb + n + i, rb + n + j, rb + j], [(0, 0), (1, 0), (1, 1), (0, 1)], DARK, False)
    for z in (-0.9, 0.2, 1.3):
        w = 0.8 if z < 0 else 0.6
        for x in (-0.09, 0.09): rud.box((x, -w / 2, z), (0.02, w, 0.1), IRON)
    stock_top = 3.85
    rud.cyl((0, 0, 2.5), (0, 0, stock_top), 0.11, 0.1, DARK, 10)                                # rudder stock / head
    rud.box((0, 0, stock_top - 0.05), (0.26, 0.26, 0.16), DARK)
    ro = rud.build('Rudder', M, root); ro.location = tuple(hinge); ro.rotation_euler = (RAKE, 0, 0)
    til = MB()
    TL = 2.5
    til.box((0, 0.1, 0), (0.12, 0.3, 0.14), DARK)                                                  # mortise at the rudder head
    til.lathe((0, 0.15, 0), [(0.075, 0), (0.07, 0.8), (0.055, 1.8), (0.045, TL - 0.15), (0.05, TL - 0.1), (0.035, TL)], WOOD, 8, rot=(-math.pi / 2 - 0.08, 0, 0))
    to = til.build('Tiller', M, ro)
    to.location = (0, 0, stock_top - 0.12); to.rotation_euler = (-RAKE, 0, 0)                      # level again relative to the hull
    # where the captain stands to work the tiller (Godot keeps the captain beside the moving tiller end)
    empty('HelmStand', (0.45, hinge.y + 2.3, TOLDA_DECK), root)

    hb.build('Hull', M, root); rig.build('Rigging', M, root); pr.build('Props', M, root)

    # ---- flags
    fmat = material('Flag', img=flag_tex(), rough=1); pmat = material('Pennant', img=pennant_tex(), rough=1)
    def flag_plane(name, w, h, mat, parent, taper=0.0, seg=12, z0=0.0):
        f = MB(); rows = []
        for i in range(seg + 1):
            x = w * i / seg; hh = h * (1 - taper * i / seg)
            rows.append([(x, 0, z0 - hh / 2), (x, 0, z0 + hh / 2)])
        f.grid(rows, 0, uvs=lambda i, j: [(i / seg, j), ((i + 1) / seg, j), ((i + 1) / seg, j + 1), (i / seg, j + 1)])
        return f.build(name, [mat], parent)
    fp = empty('FlagPole', tuple(main_top + Vector((0, 0, 1.15))), root)
    flag_plane('Flag', 2.4, 1.5, fmat, fp); flag_plane('Pennant', 6.0, 0.35, pmat, fp, taper=0.85, seg=24, z0=-1.1)
    ep = empty('EnsignPole', (0, -L / 2 - 0.55, sheer(0) + 1.9), root)
    flag_plane('Ensign', 1.6, 1.0, fmat, ep, seg=10)

    export_glb(OUT)
    if PREVIEW:
        scn = bpy.context.scene
        cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); scn.collection.objects.link(cam); scn.camera = cam
        cam.location = (22, 14, 9); cam.rotation_euler = (math.radians(72), 0, math.radians(122))
        sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3; sun.rotation_euler = (0.7, 0.2, 2.2); scn.collection.objects.link(sun)
        w = bpy.data.worlds.new('W'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.55, 0.72, 0.9, 1); scn.world = w
        scn.render.engine = 'CYCLES'; scn.cycles.samples = 24; scn.cycles.device = 'CPU'
        scn.render.resolution_x, scn.render.resolution_y = 1200, 760; scn.render.filepath = PREVIEW
        bpy.ops.render.render(write_still=True)

main()
