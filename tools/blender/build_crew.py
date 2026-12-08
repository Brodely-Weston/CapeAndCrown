"""
Tidewake — placeholder anime-style crew (original designs): a sailor body and the captain.

    blender --background --python tools/blender/build_crew.py -- --out godot/assets/models/crew.glb

Characters face +Y in Blender (Godot's -Z "forward"), feet at Z = 0, ~1.7 m tall.
Each character is a hierarchy of rigid parts with joint origins, animated procedurally in Godot:
    <P>_Hips > <P>_Torso > <P>_Head (+ hair/hat), <P>_ArmL, <P>_ArmR ;  <P>_Hips > <P>_LegL, <P>_LegR
P = S (sailor) or C (captain). "Left" is the character's own left (-X).
Hand props: Mop, Crate_Small, Hammer (origin at the grip).
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tw_common import *

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
OUT, PREVIEW = 'crew.glb', None
for i, a in enumerate(argv):
    if a == '--out': OUT = argv[i + 1]
    if a == '--preview': PREVIEW = argv[i + 1]
OUT = os.path.abspath(OUT)

HIP_Z, WAIST_Z, SHOULDER_Z, NECK_Z, HEAD_Z = 0.90, 0.95, 1.33, 1.37, 1.53
SHOULDER_X, HIP_X, ARM_LEN, LEG_LEN = 0.20, 0.09, 0.62, 0.86


def face_tex(name, skin, eye, hair, captain=False):
    """Equirectangular head texture with big anime eyes facing +Y (longitude 90 deg)."""
    W, H = 1024, 512
    lon = (np.arange(W) + 0.5) / W * 360.0
    lat = 90.0 - (np.arange(H) + 0.5) / H * 180.0
    LON, LAT = np.meshgrid(lon, lat)
    a = np.ones((H, W, 3)) * np.array(skin)
    shade = np.clip((LAT + 60) / 120, 0, 1)
    a *= (0.88 + 0.12 * shade)[..., None]
    def ell(cx, cy, rx, ry): return ((LON - cx) / rx) ** 2 + ((LAT - cy) / ry) ** 2
    for side in (-1, 1):
        cx, cy = 90 + 17 * side, -3
        white = ell(cx, cy, 9.5, 12) < 1
        a[white] = [0.99, 0.98, 0.97]
        iris = ell(cx, cy - 1.5, 6.8, 10.5) < 1
        grad = np.clip((LAT - (cy - 12)) / 22, 0, 1)[..., None]
        a[iris] = (np.array(eye) * 0.45 + np.array(eye) * 0.75 * (1 - grad))[iris]
        a[ell(cx, cy - 2, 3.0, 5.0) < 1] = [0.08, 0.06, 0.10]
        a[ell(cx - 2.5 * side, cy + 3.5, 1.9, 2.4) < 1] = [1, 1, 1]
        a[ell(cx + 2.0 * side, cy - 5, 1.0, 1.2) < 1] = [1, 1, 1]
        lid = (np.abs(ell(cx, cy - 1, 10.5, 13.5) - 1) < 0.22) & (LAT > cy + 4)
        a[lid] = [0.12, 0.08, 0.08]
        brow = (np.abs(ell(cx, cy + 9, 9, 6) - 1) < 0.18) & (LAT > cy + 13)
        a[brow] = np.array(hair) * 0.6
        blush = ell(cx + 6 * side, -17, 8, 3) < 1
        a[blush] = a[blush] * 0.7 + np.array([1.0, 0.55, 0.55]) * 0.3
    mouth = (np.abs(ell(90, -18, 5, 2.5) - 1) < 0.35) & (LAT < -18)
    a[mouth] = [0.62, 0.30, 0.28]
    a[ell(90, -9, 1.2, 1.6) < 1] *= 0.85
    return save_png(name, a)


def head(mb, c, r, m_face, m_ear):
    """UV sphere (u = longitude, v = latitude) so the face texture wraps correctly."""
    nlon, nlat = 32, 18; base = len(mb.v)
    for j in range(nlat + 1):
        lat = -math.pi / 2 + math.pi * j / nlat
        for i in range(nlon + 1):
            lon = 2 * math.pi * i / nlon
            x, y, z = math.cos(lat) * math.cos(lon), math.cos(lat) * math.sin(lon), math.sin(lat)
            z *= 1.08; y *= 0.96
            if z < -0.3: y *= 0.92 + 0.08 * (z + 1)      # narrower jaw
            mb.v.append(Vector(c) + Vector((x * r, y * r, z * r)))
    for j in range(nlat):
        for i in range(nlon):
            a = base + j * (nlon + 1) + i
            mb.face([a, a + 1, a + nlon + 2, a + nlon + 1], [(i / nlon, j / nlat), ((i + 1) / nlon, j / nlat), ((i + 1) / nlon, (j + 1) / nlat), (i / nlon, (j + 1) / nlat)], m_face)
    for s in (-1, 1):
        mb.blob((c[0] + s * r * 0.97, c[1] - r * 0.05, c[2] - r * 0.05), (0.025, 0.04, 0.05), m_ear, 1, 3, 0.02)


def hair(mb, c, r, m, style, seed):
    rr = np.random.default_rng(seed)
    mb.blob((c[0], c[1] - r * 0.12, c[2] + r * 0.18), (r * 1.08, r * 1.06, r * 0.98), m, 2, seed, 0.03)     # cap
    n = 7
    for k in range(n):                                                                                       # bangs
        x = (k - (n - 1) / 2) / ((n - 1) / 2) * r * 0.75
        mb.lathe((c[0] + x, c[1] + r * 0.82, c[2] + r * 0.55), [(0.045, 0), (0.04, -0.06), (0.001, -0.17 - 0.04 * rr.random())], m, 6, scale=(1.0, 0.55, 1.0), rot=(-0.35, 0, x * 1.2))
    for s in (-1, 1):                                                                                        # side locks
        mb.lathe((c[0] + s * r * 0.92, c[1] + r * 0.25, c[2] + r * 0.2), [(0.05, 0), (0.04, -0.12), (0.001, -0.26)], m, 6, scale=(0.6, 1.0, 1.0), rot=(0, 0, 0))
    if style == 'spiky':
        for k in range(9):
            a = rr.random() * math.tau; e = rr.uniform(0.1, 0.9)
            d = Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e) - 0.4, math.sin(e))).normalized()
            p = Vector(c) + d * r * 0.95 + Vector((0, 0, r * 0.15))
            ax = math.atan2(math.hypot(d.x, d.y), d.z); az = math.atan2(d.y, d.x) - math.pi / 2
            mb.lathe(tuple(p), [(0.055, 0), (0.001, 0.16 + 0.06 * rr.random())], m, 6, rot=(ax, 0, az))
    elif style == 'tail':
        mb.lathe((c[0], c[1] - r * 1.0, c[2] + r * 0.1), [(0.05, 0), (0.06, -0.12), (0.035, -0.32), (0.001, -0.42)], m, 8, rot=(0.35, 0, 0))


def build_character(prefix, M, look, captain=False):
    root = empty('Sailor' if prefix == 'S' else 'Captain', (0, 0, 0))
    hips_o = Vector((0, 0, WAIST_Z))
    # ---- hips (+ coat skirt for the captain)
    h = MB()
    h.lathe((0, 0, 0), [(0.13, -0.15), (0.155, -0.08), (0.15, 0.04)], M['Pants'], 14, scale=(1, 0.72, 1))
    h.torus((0, 0, 0.0), 0.152, 0.025, M['Belt'], 18, 5)
    h.box((0.0, 0.11, 0.0), (0.07, 0.03, 0.06), M['Trim'])
    if captain:
        h.lathe((0, 0, 0), [(0.165, 0.02), (0.20, -0.2), (0.26, -0.52), (0.24, -0.53)], M['Coat'], 16, scale=(1, 0.78, 1))
        h.lathe((0, 0, 0), [(0.255, -0.52), (0.262, -0.555), (0.245, -0.555)], M['Trim'], 16, scale=(1, 0.78, 1))
    hips = h.build(prefix + '_Hips', M['_list'], root); hips.location = hips_o
    # ---- torso
    t = MB()
    top_m = M['Coat'] if captain else M['Shirt']
    t.lathe((0, 0, 0), [(0.14, 0), (0.15, 0.12), (0.17, 0.27), (0.18, 0.36), (0.12, 0.40), (0.05, 0.42)], top_m, 16, scale=(1, 0.68, 1))
    t.cyl((0, 0, 0.38), (0, 0, 0.45), 0.045, 0.045, M['Skin'], 10)
    if captain:
        for s in (-1, 1):
            t.box((s * 0.06, 0.112, 0.2), (0.025, 0.012, 0.38), M['Trim'], (0, 0, 0))           # coat lapels
        t.box((0, 0.118, 0.33), (0.1, 0.02, 0.1), M['Shirt'])                                   # white jabot
        t.box((0.0, 0.118, 0.18), (0.055, 0.02, 0.46), M['Sash'], (0, 0.75, 0))                   # baldric across the chest
        for s in (-1, 1): t.blob((s * 0.18, 0, 0.36), (0.07, 0.06, 0.03), M['Trim'], 1, 5, 0.0)  # epaulette pads
    else:
        t.box((0, 0.105, 0.30), (0.10, 0.02, 0.10), M['Skin'])                                  # open collar
    torso = t.build(prefix + '_Torso', M['_list'], hips); torso.location = (0, 0, 0)
    # ---- head
    hd = MB()
    hr = 0.162
    head(hd, (0, 0.0, HEAD_Z - NECK_Z), hr, M['Face'], M['Skin'])
    hair(hd, (0, 0.0, HEAD_Z - NECK_Z), hr, M['Hair'], look['style'], look['seed'])
    head_o = hd.build(prefix + '_Head', M['_list'], torso); head_o.location = (0, 0, NECK_Z - WAIST_Z)
    if captain:
        ht = MB()
        c = (0, -0.01, HEAD_Z - NECK_Z + 0.1)
        ht.lathe(c, [(0.001, 0.0), (0.34, 0.0), (0.33, 0.025), (0.17, 0.035), (0.165, 0.17), (0.12, 0.22), (0.001, 0.23)], M['Hat'], 24, rot=(-0.12, 0, 0.0))
        ht.torus((c[0], c[1], c[2] + 0.05), 0.168, 0.018, M['Trim'], 20, 4, rot=(-0.12, 0, 0))
        ht.blob((c[0] - 0.14, c[1] - 0.05, c[2] + 0.17), (0.04, 0.2, 0.05), M['Feather'], 1, 9, 0.05)
        hat = ht.build('C_Hat', M['_list'], head_o)
    else:
        bd = MB()
        c = (0, -0.01, HEAD_Z - NECK_Z + 0.06)
        bd.blob(c, (hr * 1.12, hr * 1.1, hr * 0.62), M['Bandana'], 2, 7, 0.02)
        bd.lathe((c[0], c[1] - hr * 1.05, c[2] - 0.02), [(0.03, 0), (0.025, -0.12), (0.001, -0.17)], M['Bandana'], 6, rot=(0.6, 0, 0.3))
        bd.build('S_Bandana', M['_list'], head_o)
    # ---- arms (origin at shoulder, hanging down -Z)
    for side, nm in ((-1, 'L'), (1, 'R')):
        a = MB()
        sleeve = M['Coat'] if captain else M['Shirt']
        elbow = -ARM_LEN * 0.48
        a.blob((0, 0, 0), (0.065, 0.065, 0.06), sleeve, 1, 11, 0.0)
        a.cyl((0, 0, 0), (0, 0.0, elbow), 0.055, 0.047, sleeve, 10, False)
        if captain:
            a.cyl((0, 0, elbow), (0, 0.01, -ARM_LEN * 0.88), 0.047, 0.05, sleeve, 10, False)
            a.cyl((0, 0.01, -ARM_LEN * 0.80), (0, 0.01, -ARM_LEN * 0.9), 0.06, 0.06, M['Trim'], 10)          # cuff
            a.cyl((0, 0.01, -ARM_LEN * 0.9), (0, 0.01, -ARM_LEN * 0.94), 0.034, 0.034, M['Glove'], 8, False)
        else:
            a.blob((0, 0, elbow), (0.05, 0.05, 0.05), M['Skin'], 1, 12, 0.0)
            a.cyl((0, 0, elbow), (0, 0.01, -ARM_LEN * 0.92), 0.042, 0.034, M['Skin'], 10, False)
        a.blob((0, 0.012, -ARM_LEN * 0.98), (0.04, 0.03, 0.055), M['Glove'] if captain else M['Skin'], 1, 13, 0.02)
        arm = a.build(prefix + '_Arm' + nm, M['_list'], torso); arm.location = (side * SHOULDER_X, 0, SHOULDER_Z - WAIST_Z)
    # ---- legs (origin at hip joint)
    for side, nm in ((-1, 'L'), (1, 'R')):
        g = MB()
        knee = -LEG_LEN * 0.5
        g.blob((0, 0, 0), (0.08, 0.08, 0.07), M['Pants'], 1, 14, 0.0)
        g.cyl((0, 0, 0), (0, 0.0, knee), 0.078, 0.06, M['Pants'], 10, False)
        g.blob((0, 0, knee), (0.06, 0.062, 0.06), M['Pants'], 1, 15, 0.0)
        if captain:
            g.cyl((0, 0, knee + 0.08), (0, 0, -LEG_LEN + 0.06), 0.066, 0.055, M['Boots'], 10, False)
            g.cyl((0, 0, knee + 0.04), (0, 0, knee + 0.1), 0.072, 0.072, M['Boots'], 10)
        else:
            g.cyl((0, 0, knee), (0, 0, -LEG_LEN * 0.82), 0.058, 0.05, M['Pants'], 10, False)
            g.cyl((0, 0, -LEG_LEN * 0.82), (0, 0, -LEG_LEN + 0.06), 0.04, 0.038, M['Skin'], 8, False)
        g.blob((0, 0.05, -LEG_LEN + 0.035), (0.055, 0.12, 0.045), M['Boots'] if captain else M['Shoes'], 1, 16, 0.0)
        leg = g.build(prefix + '_Leg' + nm, M['_list'], hips); leg.location = (side * HIP_X, 0, HIP_Z - WAIST_Z)
    return root


def mats(prefix, look, captain):
    names = ['Skin', 'Face', 'Hair', 'Shirt', 'Pants', 'Shoes', 'Belt', 'Bandana', 'Coat', 'Trim', 'Hat', 'Feather', 'Glove', 'Boots', 'Sash']
    cols = dict(Skin=look['skin'], Hair=look['hair'], Shirt=look['shirt'], Pants=look['pants'], Shoes=(0.25, 0.17, 0.11), Belt=(0.30, 0.20, 0.12),
                Bandana=(0.72, 0.16, 0.14), Coat=(0.12, 0.20, 0.42), Trim=(0.85, 0.66, 0.25), Hat=(0.14, 0.12, 0.13), Feather=(0.80, 0.14, 0.14),
                Glove=(0.55, 0.40, 0.26), Boots=(0.20, 0.13, 0.09), Sash=(0.70, 0.12, 0.14))
    M = {}
    for n in names:
        mname = prefix + '_' + n if n in ('Face',) else 'Crew' + n if not captain else 'Capt' + n
        if n == 'Face':
            M[n] = material(('CaptFace' if captain else 'CrewFace'), img=face_tex(('capt' if captain else 'crew') + '_face', look['skin'], look['eye'], look['hair'], captain), rough=1)
        else:
            M[n] = material(mname, tuple(c ** 2.2 for c in cols[n]), rough=0.9)   # sRGB-authored colours -> linear
    M['_list'] = [M[n] for n in names]
    for i, n in enumerate(names): M[n] = i
    return M


def props():
    pm = {n: material('Prop' + n, c) for n, c in (('Wood', (0.55, 0.40, 0.25)), ('Rag', (0.85, 0.82, 0.72)), ('Iron', (0.25, 0.25, 0.28)))}
    L_ = [pm['Wood'], pm['Rag'], pm['Iron']]
    m = MB(); m.cyl((0, 0, 0.35), (0, 0, -1.05), 0.02, 0.02, 0, 6); m.blob((0, 0, -1.12), (0.12, 0.05, 0.1), 1, 1, 21, 0.25); m.build('Mop', L_)
    c = MB(); c.box((0, 0.18, -0.05), (0.42, 0.34, 0.34), 0, uv_scale=0.4); c.build('Crate_Small', L_)
    k = MB(); k.cyl((0, 0, 0.05), (0, 0, -0.28), 0.015, 0.015, 0, 6); k.box((0, 0, -0.3), (0.05, 0.14, 0.05), 2); k.build('Hammer', L_)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sailor_look = dict(skin=(0.93, 0.78, 0.64), hair=(0.32, 0.20, 0.12), eye=(0.30, 0.45, 0.62), shirt=(0.92, 0.90, 0.84), pants=(0.36, 0.38, 0.48), style='spiky', seed=3)
    captain_look = dict(skin=(0.96, 0.85, 0.75), hair=(0.16, 0.22, 0.42), eye=(0.25, 0.55, 0.85), shirt=(0.97, 0.96, 0.93), pants=(0.85, 0.80, 0.68), style='spiky', seed=8)
    build_character('S', mats('S', sailor_look, False), sailor_look, False)
    build_character('C', mats('C', captain_look, True), captain_look, True)
    props()
    export_glb(OUT)
    if PREVIEW:
        bpy.data.objects['Captain'].location.x = 0.8
        scn = bpy.context.scene
        cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); scn.collection.objects.link(cam); scn.camera = cam
        cam.location = (0.4, 4.2, 1.25); cam.rotation_euler = (math.radians(90), 0, math.radians(180)); cam.data.lens = 60
        sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3.5; sun.rotation_euler = (0.9, 0.2, 2.6); scn.collection.objects.link(sun)
        w = bpy.data.worlds.new('W'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.6, 0.72, 0.85, 1); scn.world = w
        for o in [o for o in bpy.data.objects if o.name in ('Mop', 'Crate_Small', 'Hammer')]: o.location.x = -1.5
        scn.render.engine = 'CYCLES'; scn.cycles.samples = 24; scn.cycles.device = 'CPU'
        scn.render.resolution_x, scn.render.resolution_y = 900, 700; scn.render.filepath = PREVIEW
        bpy.ops.render.render(write_still=True)

main()
