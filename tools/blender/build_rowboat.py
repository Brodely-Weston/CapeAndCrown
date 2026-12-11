"""
Cape & Crown — the rowboat (Stage 1.26), modelled on its own rather than by the ship generator: a clinker-built
ship's boat of c. 1500, five metres long. Overlapping strakes (each plank's lower edge lapping over the one below),
a tarred bottom, a painted sheer strake, a flat transom with a small hung rudder and tiller, steamed ribs inside,
bottom boards, three thwarts and the stern sheets, a pair of thole pins each side at the rowing thwart, two oars,
a water cask, a coil of line and a grapnel, and a little ensign on a staff at the transom.

    blender --background --python tools/blender/build_rowboat.py -- --out godot/assets/models/ships/rowboat.glb [--preview DIR]
    ... -- --tube --out godot/assets/models/ships/tubeboat.glb      (the tubeboat: an easter egg, Stage 1.26b)

Same conventions and node names as build_ships.py (scripts/ship.gd, scripts/crew.gd read them): +X starboard,
+Y bow, +Z up, waterline Z = 0. Oar_<L|R>_0 (pivot at the thole pins, blade along +X; the left one turned 180°)
with OarMesh_ and OarGrip_; Rower_<L|R>_0 (the captain rows from the middle thwart; crew.gd seats him on the left
seat and works the right oar unseen); Rudder > Tiller > TillerGrip; HelmStand; EnsignPole > Ensign; DeckProfile.
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tw_common import *

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
OUT, PREVIEW, TUBE = 'rowboat.glb', None, False
for i, a in enumerate(argv):
    if a == '--out': OUT = argv[i + 1]
    if a == '--tube': TUBE = True          # the tubeboat (an easter egg): the captain rows from inside the red scale tube
    if a == '--preview': PREVIEW = argv[i + 1]
OUT = os.path.abspath(OUT)

L, B = 5.0, 1.72                     # length overall, beam
Y0, Y1 = -L / 2 + 0.1, L / 2         # transom, stem head
STRAKES = 6
LAP = 0.016                          # how far each plank's lower edge stands proud of the plank below


def half_beam(t):
    """Half-breadth at the sheer, t from transom (0) to stem (1): a broad transom, full amidships, a fine bow."""
    full = 0.5 * B
    aft = 0.66 + 0.34 * math.sin(min(1.0, t / 0.45) * math.pi / 2)
    fwd = 1.0 if t < 0.5 else math.cos((t - 0.5) / 0.5 * math.pi / 2) ** 0.75
    return max(0.0, full * aft * fwd)


def sheer_z(t):
    return 0.58 + 0.20 * (1 - t) ** 3 * 0.6 + 0.30 * t ** 3.2          # rising a little aft and more at the bow


def keel_z(t):
    base = -0.24
    if t > 0.7:
        base += (t - 0.7) / 0.3 * 0.36 * ((t - 0.7) / 0.3)             # the forefoot sweeps up into the stem
    if t < 0.12:
        base += (0.12 - t) / 0.12 * 0.08
    return base


def y_of(t):
    return Y0 + (Y1 - Y0) * t


def section(t, s):
    """Outer hull point: s from the keel (0) to the sheer (1)."""
    hb = half_beam(t)
    zk, zs = keel_z(t), sheer_z(t)
    x = hb * math.sin(s * math.pi / 2) ** 0.62
    z = zk + (zs - zk) * (1 - math.cos(s * math.pi / 2)) ** 0.85
    return x, z


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    oak, oakn = planks_tex('rb_oak', 512, 4, [0.58, 0.43, 0.27], 0.18, nails=True, grime=0.18, seed=31)
    tar, tarn = planks_tex('rb_tar', 512, 4, [0.18, 0.14, 0.11], 0.12, nails=False, grime=0.1, seed=32)
    paint, paintn = planks_tex('rb_paint', 512, 4, [0.30, 0.42, 0.52], 0.1, nails=False, grime=0.15, seed=33)
    inner, innern = planks_tex('rb_inner', 512, 6, [0.66, 0.50, 0.32], 0.16, seed=34)
    M = [material('Hull', img=oak, normal=oakn, normal_strength=0.7), material('HullBottom', img=tar, normal=tarn, normal_strength=0.5),
         material('HullBand', img=paint, normal=paintn, normal_strength=0.5), material('Deck', img=inner, normal=innern, normal_strength=0.6),
         material('DarkWood', (0.24, 0.16, 0.10)), material('Spar', (0.66, 0.50, 0.32)), material('Rope', (0.47, 0.38, 0.25), rough=1),
         material('Iron', (0.15, 0.15, 0.17), rough=0.5, metal=0.6), material('Cask', (0.52, 0.36, 0.22))]
    HULL, TAR, BAND, DECK, DARK, SPAR, ROPE, IRON, CASK = range(9)
    root = empty('rowboat', (0, 0, 0))

    # ---- the planking, strake by strake, both sides, outside and in
    hb = MB()
    NT = 40
    ts = [i / NT for i in range(NT + 1)]
    for sd in (1, -1):
        for k in range(STRAKES):
            s0, s1 = k / STRAKES, (k + 1) / STRAKES
            mat = TAR if k < 3 else (BAND if k == STRAKES - 1 else HULL)
            rows = 3
            for i in range(NT):
                for j in range(rows):
                    a, b2 = s0 + (s1 - s0) * j / rows, s0 + (s1 - s0) * (j + 1) / rows
                    quad = []
                    for (t, s, u) in ((ts[i], a, j / rows), (ts[i + 1], a, j / rows), (ts[i + 1], b2, (j + 1) / rows), (ts[i], b2, (j + 1) / rows)):
                        x, z = section(t, s)
                        off = LAP * (1 - u) * min(1.0, half_beam(t) / 0.25)        # proud lower edge, fading into the stem
                        quad.append(hb.add_v((sd * (x + off), y_of(t), z - off * 0.3)))
                    uv = [(ts[i] * L / 1.2, (k + j / rows) * 0.25), (ts[i + 1] * L / 1.2, (k + j / rows) * 0.25),
                          (ts[i + 1] * L / 1.2, (k + (j + 1) / rows) * 0.25), (ts[i] * L / 1.2, (k + (j + 1) / rows) * 0.25)]
                    if sd < 0:
                        quad.reverse(); uv.reverse()
                    hb.face(quad, uv, mat, False)
        # inside of the planking (seen from within the open boat)
        for i in range(NT):
            for j in range(12):
                a, b2 = j / 12, (j + 1) / 12
                quad = []
                for (t, s) in ((ts[i], a), (ts[i], b2), (ts[i + 1], b2), (ts[i + 1], a)):
                    x, z = section(t, s)
                    quad.append(hb.add_v((sd * max(0.0, x - 0.03), y_of(t), z + 0.03)))
                uv = [(ts[i] * L / 1.2, a), (ts[i] * L / 1.2, b2), (ts[i + 1] * L / 1.2, b2), (ts[i + 1] * L / 1.2, a)]
                if sd < 0:
                    quad.reverse(); uv.reverse()
                hb.face(quad, uv, DECK, False)
    # gunwale (a rubbing strip outside, a capping on top) and the stem and keel
    for sd in (1, -1):
        pts = []
        for i in range(NT + 1):
            x, z = section(ts[i], 1.0)
            pts.append((sd * (x + 0.012), y_of(ts[i]), z - 0.02))
        hb.tube(pts, 0.035, DARK, 6)
        cap = []
        for i in range(NT + 1):
            x, z = section(ts[i], 1.0)
            cap.append((sd * (x - 0.015), y_of(ts[i]), z + 0.015))
        hb.tube(cap, 0.03, SPAR, 5)
    keel = [(0, y_of(t), keel_z(t) - 0.03) for t in ts]
    hb.tube(keel, 0.05, DARK, 6)
    stem = [(0, Y1 - 0.03, keel_z(1.0)), (0, Y1 + 0.03, (keel_z(1.0) + sheer_z(1.0)) / 2), (0, Y1, sheer_z(1.0) + 0.08)]
    hb.tube(stem, 0.055, DARK, 6)
    # transom: a flat board across the stern, with its knee
    tz0, tz1 = keel_z(0.0), sheer_z(0.0)
    outline = [section(0.0, j / 16) for j in range(17)]
    for side in (1, -1):
        ids = [hb.add_v((0, Y0 - 0.01 * side, tz0))]
        for (x, z) in outline:
            ids.append(hb.add_v((x, Y0 - 0.01 * side, z)))
        for (x, z) in reversed(outline):
            ids.append(hb.add_v((-x, Y0 - 0.01 * side, z)))
        for k in range(1, len(ids) - 1):
            tri = [ids[0], ids[k], ids[k + 1]]
            uv = [(0.5, 0), (0, 1), (1, 1)]
            if side < 0:
                tri.reverse()
            hb.face(tri, uv, HULL, False)
    hb.box((0, Y0 + 0.02, (tz0 + tz1) / 2), (0.07, 0.06, tz1 - tz0), DARK)
    hb.build('Hull', M, root)

    # ---- inside: ribs, bottom boards, thwarts, stern sheets, thole pins
    pr = MB()
    for t in np.arange(0.08, 0.9, 0.07):
        pts = []
        for j in range(13):
            s = j / 12
            x, z = section(t, s)
            pts.append((max(0.0, x - 0.045), y_of(t), z + 0.04))
        pr.tube(list(reversed([(-p[0], p[1], p[2]) for p in pts])) + pts[1:], 0.022, SPAR, 4)
    # bottom boards laid right across, just above the waterline (the sea must not show inside the boat)
    floor_z = 0.07
    fl = MB()
    left, right = [], []
    for i in range(NT + 1):
        t = ts[i]
        lo, hi = 0.0, 1.0
        for _ in range(30):                                # where the inside of the planking meets the floor level
            mid = (lo + hi) / 2
            if section(t, mid)[1] + 0.03 < floor_z: lo = mid
            else: hi = mid
        x = max(0.0, section(t, lo)[0] - 0.03)
        left.append(fl.add_v((-x, y_of(t), floor_z)))
        right.append(fl.add_v((x, y_of(t), floor_z)))
    for i in range(NT):
        fl.face([left[i], right[i], right[i + 1], left[i + 1]], [(ts[i] * L / 2.5, 0), (ts[i] * L / 2.5, 1.0), (ts[i + 1] * L / 2.5, 1.0), (ts[i + 1] * L / 2.5, 0)], DECK, False)
    for k in range(-4, 5):                                 # the seams between the boards
        fl.box((k * 0.17, y_of(0.45), floor_z + 0.006), (0.012, y_of(0.85) - y_of(0.05), 0.004), DARK)
    fl.build('Floor', M, root)
    THWARTS = (0.30, 0.52, 0.76)
    ROW_T = 0.52
    for t in THWARTS:
        z = sheer_z(t) - 0.28
        w = 2 * (section(t, 1.0)[0] - 0.05)
        pr.box((0, y_of(t), z), (w, 0.24, 0.04), DECK, uv_scale=1.0)
        pr.box((0, y_of(t), (z + floor_z) / 2), (0.05, 0.05, z - floor_z), DARK)       # pillar under the thwart
        pr.box((0, y_of(t), z + 0.02), (0.05, 0.05, 0.01), DARK)
        for sd in (1, -1):                                                              # risers it rests on
            pr.box((sd * (w / 2 - 0.02), y_of(t), z - 0.04), (0.04, 0.5, 0.04), DARK)
    # stern sheets: the U-shaped seat round the stern, where a passenger (or the helmsman) sits
    zs_ = sheer_z(0.06) - 0.3
    w0 = 2 * (section(0.06, 1.0)[0] - 0.06)
    pr.box((0, y_of(0.06), zs_), (w0, 0.34, 0.04), DECK)
    for sd in (1, -1):
        pr.box((sd * (section(0.14, 1.0)[0] - 0.2), y_of(0.15), zs_), (0.26, 0.55, 0.04), DECK)
    # thole pins: a pair each side at the rowing thwart, with a pad on the gunwale
    oars = []
    for sd, nm in ((1, 'R'), (-1, 'L')):
        x, z = section(ROW_T + 0.06, 1.0)
        xt, zt = x - 0.01, z + 0.04
        pr.box((sd * xt, y_of(ROW_T + 0.06), zt - 0.01), (0.07, 0.28, 0.03), DARK)
        for dy in (-0.07, 0.07):
            pr.cyl((sd * xt, y_of(ROW_T + 0.06) + dy, zt), (sd * xt, y_of(ROW_T + 0.06) + dy, zt + 0.16), 0.016, 0.014, IRON, 5)
        oars.append((sd, nm, xt, zt + 0.06))
    # stores: a water cask lashed under the fore thwart, a coil of line, a grapnel in the bows
    cy = y_of(0.68)
    for k in range(3):
        pr.cyl((-0.22 + k * 0.001, cy, floor_z + 0.17), (0.22, cy, floor_z + 0.17), 0.16 - 0.02 * abs(k - 1), 0.16 - 0.02 * abs(k - 1), CASK, 12)
    for xh in (-0.15, 0.15):
        pr.torus((xh, cy, floor_z + 0.17), 0.165, 0.012, IRON, 14, 4, rot=(0, math.pi / 2, 0))
    pr.torus((0.25, y_of(0.84), floor_z + 0.05), 0.12, 0.025, ROPE, 14, 4)
    pr.torus((0.25, y_of(0.84), floor_z + 0.09), 0.10, 0.025, ROPE, 14, 4)
    gy = y_of(0.88)
    pr.cyl((-0.15, gy, floor_z + 0.05), (-0.15, gy, floor_z + 0.4), 0.02, 0.02, IRON, 5)
    for a in range(4):
        ang = a * math.pi / 2
        pr.tube([(-0.15, gy, floor_z + 0.07), (-0.15 + 0.13 * math.cos(ang), gy + 0.13 * math.sin(ang), floor_z + 0.12),
                 (-0.15 + 0.15 * math.cos(ang), gy + 0.15 * math.sin(ang), floor_z + 0.2)], 0.014, IRON, 4)
    pr.build('Props', M, root)

    # ---- oars (pivot at the thole pins; handle inboard to the rower amidships, blade in the water)
    for (sd, nm, xt, zt) in oars:
        reach, drop = 2.0, zt - 0.05
        ang = math.atan2(drop, reach); outl = math.hypot(reach, drop); inl = xt - 0.08
        om = MB()
        om.cyl((-inl * math.cos(ang), 0, inl * math.sin(ang)), (outl * math.cos(ang), 0, -outl * math.sin(ang)), 0.026, 0.022, SPAR, 6)
        om.cyl((-inl * math.cos(ang) - 0.02, 0, inl * math.sin(ang)), (-inl * math.cos(ang) + 0.14, 0, inl * math.sin(ang) - 0.01),
               0.03, 0.03, DARK, 6)                                                             # the grip
        bc = Vector(((outl - 0.35) * math.cos(ang), 0, -(outl - 0.35) * math.sin(ang)))
        om.box(tuple(bc), (0.7, 0.025, 0.13), SPAR, (0, ang, 0))
        oe = empty('Oar_%s_0' % nm, (sd * xt, y_of(ROW_T + 0.06), zt), root)
        if sd < 0:
            oe.rotation_euler = (0, 0, math.pi)
        om.build('OarMesh_%s_0' % nm, M, oe)
        gi = inl - 0.06
        empty('OarGrip_%s_0' % nm, (-gi * math.cos(ang), 0, gi * math.sin(ang)), oe)
        # the captain sits amidships on the rowing thwart, facing aft (crew.gd uses the left seat; the right is unseen)
        re_ = empty('Rower_%s_0' % nm, (sd * 0.12, y_of(ROW_T) + 0.0, sheer_z(ROW_T) - 0.28 - 0.42), root)
        re_.rotation_euler = (0, 0, math.pi)

    # ---- rudder and tiller hung on the transom
    rz0, rz1 = keel_z(0.0) - 0.05, sheer_z(0.0) + 0.1
    rud = MB()
    rud.box((0, -0.12, (rz0 + rz1) / 2 - 0.1), (0.04, 0.26, rz1 - rz0 - 0.2), DARK)
    rud.box((0, -0.05, rz1 - 0.05), (0.06, 0.08, 0.12), DARK)
    for zz in (rz0 + 0.25, rz1 - 0.25):
        rud.cyl((0, 0.0, zz), (0, 0.04, zz), 0.03, 0.03, IRON, 6)
    ro = rud.build('Rudder', M, root)
    ro.location = (0, Y0 - 0.06, 0)
    tl = MB()
    tl.cyl((0, 0, 0), (0, 0.9, -0.08), 0.022, 0.018, SPAR, 6)
    to = tl.build('Tiller', M, ro)
    to.location = (0, -0.02, rz1 - 0.02)
    empty('TillerGrip', (0, 0.82, -0.07), to)
    empty('HelmStand', (0.0, y_of(0.1), floor_z + 0.02), root)

    # ---- ensign on a staff at the transom
    rig = MB()
    rig.cyl((0.18, Y0 + 0.05, sheer_z(0.0) - 0.1), (0.18, Y0 - 0.02, sheer_z(0.0) + 1.15), 0.016, 0.012, SPAR, 5)
    rig.build('Rigging', M, root)
    ep = empty('EnsignPole', (0.18, Y0 - 0.02, sheer_z(0.0) + 1.0), root)
    a = np.ones((80, 128, 3)) * np.array([0.95, 0.93, 0.88])
    a[8:72, 54:74] = [0.70, 0.08, 0.12]; a[30:50, 20:108] = [0.70, 0.08, 0.12]
    fmat = material('Flag', img=save_png('flag_portugal', a), rough=1)
    f = MB(); rows = []
    w, h, seg = 0.5, 0.32, 8
    for i in range(seg + 1):
        rows.append([(w * i / seg, 0, -h / 2), (w * i / seg, 0, h / 2)])
    f.grid(rows, 0, uvs=lambda i, j: [(i / seg, j), ((i + 1) / seg, j), ((i + 1) / seg, j + 1), (i / seg, j + 1)])
    f.build('Ensign', [fmat], ep)

    # ---- deck profile (where people stand along the boat) and the standing-rigging group (none)
    dp = empty('DeckProfile', (0, 0, 0), root)
    for k in range(int(L / 0.25) + 1):
        t = min(0.995, max(0.005, k * 0.25 / L))
        empty('Deck_%03d' % k, (0, y_of(t), floor_z + 0.02), dp)
    empty('StandingLines', (0, 0, 0), root)
    if TUBE:
        # the tubeboat: the red 1.7 m scale post from the previews, now part of the boat — the captain is in there
        tm = MB()
        tm.cyl((0, 0, 0), (0, 0, 1.7), 0.18, 0.16, 0, 8)
        to = tm.build('Tube', [material('TubeRed', (0.9, 0.2, 0.1), rough=0.6)], root)
        to.location = (0.0, y_of(ROW_T) - 0.05, floor_z)
    return root


def preview(path):
    scn = bpy.context.scene
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); scn.collection.objects.link(cam); scn.camera = cam
    cam.data.lens = 40
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3; sun.rotation_euler = (0.7, 0.2, 2.2)
    scn.collection.objects.link(sun)
    w = bpy.data.worlds.new('W'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.55, 0.72, 0.9, 1); scn.world = w
    sea = MB(); sea.box((0, 0, -0.01), (30, 30, 0.02), 0); sea.build('Sea', [material('SeaP', (0.05, 0.2, 0.3), rough=0.3)])
    if not TUBE:
        man = MB(); man.cyl((0, 0, 0), (0, 0, 1.7), 0.18, 0.16, 0); man.build('Scale', [material('ManP', (0.9, 0.2, 0.1))]).location = (0.0, y_of(0.52), keel_z(0.5) + 0.2)
    scn.render.engine = 'CYCLES'; scn.cycles.samples = 16; scn.cycles.device = 'CPU'
    scn.render.resolution_x, scn.render.resolution_y = 1000, 640
    tgt = Vector((0, 0, 0.3))
    for tag, dirv, d in (('', Vector((0.8, 0.55, 0.45)), 7.5), ('_b', Vector((-0.6, -0.7, 0.6)), 7.0), ('_top', Vector((0.05, -0.2, 1.0)), 6.0)):
        cam.location = tgt + dirv.normalized() * d
        cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
        scn.render.filepath = path.replace('.png', tag + '.png'); bpy.ops.render.render(write_still=True)


build()
export_glb(OUT)
if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    preview(os.path.join(PREVIEW, 'tubeboat.png' if TUBE else 'rowboat_unique.png'))
print('BUILT', 'tubeboat' if TUBE else 'rowboat')
