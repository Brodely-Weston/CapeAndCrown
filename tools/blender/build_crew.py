"""
Tidewake — placeholder anime-style crew (original designs): a sailor body and the captain.

    blender --background --python tools/blender/build_crew.py -- --out godot/assets/models/crew.glb

Life-size (~1.7 m) with anime proportions: large head with a tapered jaw and pointed chin, big eyes,
voluminous hair locks with a highlight band, slim torso, long legs, small hands and feet.
Characters face +Y in Blender (Godot's -Z "forward"), feet at Z = 0.
Each character is a hierarchy of rigid parts with joint origins, animated procedurally in Godot:
    <P>_Hips > <P>_Torso > <P>_Head (+ hair, hat/bandana), <P>_ArmL, <P>_ArmR ;  <P>_Hips > <P>_LegL, <P>_LegR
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

HIP_Z, WAIST_Z, SHOULDER_Z, NECK_Z = 0.92, 1.00, 1.34, 1.39
HEAD_C, HEAD_R = 1.54, 0.162           # head centre height and radius (head is stretched 1.12x vertically)
SHOULDER_X, HIP_X, ARM_LEN, LEG_LEN = 0.175, 0.085, 0.60, 0.90


# ----------------------------------------------------------------------------- face
def face_tex(name, skin, eye, hair):
    """Equirectangular head texture (front = longitude 90) with large anime eyes."""
    W, H = 1024, 512
    lon = (np.arange(W) + 0.5) / W * 360.0
    lat = 90.0 - (np.arange(H) + 0.5) / H * 180.0
    LON, LAT = np.meshgrid(lon, lat)
    a = np.ones((H, W, 3)) * np.array(skin)
    a *= (0.92 + 0.08 * np.clip((LAT + 60) / 120, 0, 1))[..., None]
    def ell(cx, cy, rx, ry): return ((LON - cx) / rx) ** 2 + ((LAT - cy) / ry) ** 2
    eye = np.array(eye); hair = np.array(hair)
    for side in (-1, 1):
        cx, cy = 90 + 21 * side, -11
        a[ell(cx, cy, 13.0, 18.0) < 1] = [0.99, 0.98, 0.97]                              # white
        iris = ell(cx - 0.5 * side, cy - 1.0, 10.2, 16.0) < 1
        g = np.clip((LAT - (cy - 14)) / 28, 0, 1)[..., None]
        a[iris] = (eye * 1.15 * (1 - g) + eye * 0.35 * g)[iris]                           # gradient: light below, dark above
        a[(ell(cx - 0.5 * side, cy - 1.0, 10.2, 16.0) < 1) & (ell(cx - 0.5 * side, cy - 1.0, 8.9, 14.5) >= 1)] = eye * 0.3  # iris rim
        a[ell(cx - 0.5 * side, cy - 1.5, 4.2, 7.8) < 1] = [0.07, 0.05, 0.09]              # pupil
        a[ell(cx - 3.6 * side, cy + 5.5, 3.2, 4.2) < 1] = [1, 1, 1]                       # big highlight
        a[ell(cx + 2.6 * side, cy - 6.5, 1.4, 1.7) < 1] = [1, 1, 1]                       # small highlight
        top = (np.abs(ell(cx, cy - 1.5, 14.3, 19.0) - 1) < 0.24) & (LAT > cy + 7)         # thick upper lash
        a[top] = [0.10, 0.06, 0.07]
        wing = ell(cx + 13.5 * side, cy + 6.5, 3.4, 1.7) < 1                              # outer lash flick
        a[wing] = [0.10, 0.06, 0.07]
        low = (np.abs(ell(cx, cy + 1, 12.0, 17.5) - 1) < 0.12) & (LAT < cy - 13) & (np.abs(LON - cx) > 3)
        a[low] = [0.35, 0.22, 0.2]
        brow = (np.abs(ell(cx + 1 * side, cy + 16, 11, 5) - 1) < 0.2) & (LAT > cy + 19)
        a[brow] = hair * 0.55
        blush = ell(cx + 7 * side, -29, 8.5, 3.0) < 1
        a[blush] = a[blush] * 0.65 + np.array([1.0, 0.55, 0.55]) * 0.35
    a[(np.abs(ell(90, -40, 4.5, 2.2) - 1) < 0.4) & (LAT < -40)] = [0.60, 0.28, 0.28]     # small smile
    a[ell(91, -28, 0.9, 2.2) < 1] *= 0.8                                                  # nose tick
    return save_png(name, a)


# ----------------------------------------------------------------------------- head and hair
def head(mb, c, r, m_face, m_skin):
    """UV sphere (u = longitude, v = latitude) shaped into an anime head: round cranium, tapered jaw, pointed chin."""
    nlon, nlat = 36, 22; base = len(mb.v)
    for j in range(nlat + 1):
        lat = -math.pi / 2 + math.pi * j / nlat
        for i in range(nlon + 1):
            lon = 2 * math.pi * i / nlon
            x, y, z = math.cos(lat) * math.cos(lon), math.cos(lat) * math.sin(lon), math.sin(lat)
            if z < 0:
                k = (-z) ** 1.5
                x *= 1 - 0.50 * k                     # narrow jaw
                y *= 1 - 0.30 * k
                if y > 0: y += 0.10 * k * max(0.0, 1 - abs(x) * 3)   # chin forward
                z *= 1.18
            else:
                z *= 1.06
            y *= 0.95
            mb.v.append(Vector(c) + Vector((x * r, y * r, z * r)))
    for j in range(nlat):
        for i in range(nlon):
            a = base + j * (nlon + 1) + i
            mb.face([a, a + 1, a + nlon + 2, a + nlon + 1], [(i / nlon, j / nlat), ((i + 1) / nlon, j / nlat), ((i + 1) / nlon, (j + 1) / nlat), (i / nlon, (j + 1) / nlat)], m_face)
    for s in (-1, 1):
        mb.blob((c[0] + s * r * 0.93, c[1] - r * 0.08, c[2] - r * 0.12), (0.02, 0.035, 0.045), m_skin, 1, 3, 0.02)


def lock(mb, root, direction, length, width, m, curl=0.0, flat=0.45, seg=6):
    """A pointed hair lock: flattened cone from `root` along `direction`, optionally curling."""
    d = Vector(direction).normalized()
    up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, 1, 0))
    side = d.cross(up).normalized(); nrm = side.cross(d).normalized()
    rings = 5; base = len(mb.v)
    for k in range(rings + 1):
        t = k / rings
        p = Vector(root) + d * length * t + nrm * curl * length * t * t
        rad = width * (1 - t) ** 0.8 + 0.002
        for i in range(seg):
            a = i / seg * math.tau
            mb.v.append(p + side * math.cos(a) * rad + nrm * math.sin(a) * rad * flat)
    for k in range(rings):
        for i in range(seg):
            j = (i + 1) % seg; o = base + k * seg
            mb.face([o + i, o + seg + i, o + seg + j, o + j], [(i / seg, k / rings), (i / seg, (k + 1) / rings), ((i + 1) / seg, (k + 1) / rings), ((i + 1) / seg, k / rings)], m)


def hair(mb, c, r, m, m_hi, style, seed):
    rr = np.random.default_rng(seed); C = Vector(c)
    mb.blob(tuple(C + Vector((0, -r * 0.10, r * 0.16))), (r * 1.13, r * 1.12, r * 1.0), m, 2, seed, 0.025)   # volume
    # highlight band (the classic anime hair sheen)
    mb.torus(tuple(C + Vector((0, -r * 0.02, r * 0.62))), r * 0.92, r * 0.07, m_hi, 24, 4, math.pi * 1.15, rot=(0.45, 0, math.pi * 0.42))
    # bangs: big swept locks over the forehead
    n = 7
    for k in range(n):
        u = (k - (n - 1) / 2) / ((n - 1) / 2)
        root = C + Vector((u * r * 0.62, r * 0.55, r * 0.78))
        dirv = Vector((u * 0.35 + (0.25 if style == 'swept' else 0.0), 0.55, -1.0))
        lock(mb, tuple(root), tuple(dirv), r * (0.62 + 0.18 * rr.random()) * (1.0 - 0.2 * abs(u)), r * 0.22, m, curl=0.22)
    # side locks framing the face down to the jaw
    for s in (-1, 1):
        for k in range(2):
            root = C + Vector((s * r * 0.86, r * (0.25 - k * 0.35), r * 0.35))
            lock(mb, tuple(root), (s * 0.12, 0.05, -1.0), r * (1.35 - k * 0.25), r * 0.2, m, curl=0.12)
    # back and crown: spiky locks
    count = 9 if style == 'spiky' else 6
    for k in range(count):
        a = math.pi * (0.15 + 0.7 * k / (count - 1))                 # around the back
        dirv = Vector((math.cos(a) * 1.0, -math.sin(a) * 0.9, -0.35 if style != 'spiky' else 0.15))
        root = C + Vector((math.cos(a) * r * 0.8, -math.sin(a) * r * 0.8, r * 0.45))
        lock(mb, tuple(root), tuple(dirv), r * (0.8 + 0.4 * rr.random()), r * 0.26, m, curl=-0.25)
    for k in range(3 if style == 'spiky' else 1):                    # crown tufts
        lock(mb, tuple(C + Vector(((k - 1) * r * 0.3, -r * 0.1, r * 1.0))), ((k - 1) * 0.4, -0.5, 0.8), r * 0.55, r * 0.18, m, curl=-0.3)
    if style == 'tail':
        lock(mb, tuple(C + Vector((0, -r * 1.0, r * 0.05))), (0, -0.35, -1.0), r * 2.4, r * 0.3, m, curl=0.15)


# ----------------------------------------------------------------------------- body
def build_character(prefix, M, look, captain=False):
    root = empty('Sailor' if prefix == 'S' else 'Captain', (0, 0, 0))
    # hips (+ the captain's long coat skirt)
    h = MB()
    h.lathe((0, 0, 0), [(0.115, -0.13), (0.135, -0.07), (0.125, 0.04)], M['Pants'], 16, scale=(1, 0.75, 1))
    h.torus((0, 0, 0.0), 0.127, 0.02, M['Belt'], 18, 5, rot=(0, 0, 0))
    h.box((0.0, 0.098, 0.0), (0.06, 0.02, 0.05), M['Trim'])
    if captain:
        h.lathe((0, 0, 0), [(0.14, 0.03), (0.17, -0.18), (0.22, -0.48), (0.235, -0.56), (0.22, -0.565)], M['Coat'], 18, scale=(1, 0.8, 1))
        h.lathe((0, 0, 0), [(0.233, -0.555), (0.24, -0.59), (0.225, -0.59)], M['Trim'], 18, scale=(1, 0.8, 1))
    hips = h.build(prefix + '_Hips', M['_list'], root); hips.location = (0, 0, WAIST_Z)
    # torso: slim, narrow waist
    t = MB()
    top = M['Coat'] if captain else M['Shirt']
    t.lathe((0, 0, 0), [(0.115, 0), (0.12, 0.1), (0.145, 0.22), (0.16, 0.31), (0.1, 0.355), (0.04, 0.375)], top, 18, scale=(1, 0.64, 1))
    t.cyl((0, 0, 0.35), (0, 0, 0.43), 0.034, 0.034, M['Skin'], 10)
    if captain:
        t.lathe((0, 0, 0.33), [(0.075, 0), (0.085, 0.07), (0.09, 0.075)], M['Coat'], 14, scale=(1, 0.8, 1))   # high collar
        for s in (-1, 1): t.box((s * 0.045, 0.098, 0.18), (0.022, 0.012, 0.33), M['Trim'])
        t.box((0, 0.104, 0.29), (0.07, 0.02, 0.08), M['Shirt'])
        t.box((0.0, 0.104, 0.17), (0.045, 0.018, 0.4), M['Sash'], (0, 0.72, 0))
        for s in (-1, 1): t.blob((s * 0.16, 0, 0.32), (0.06, 0.055, 0.025), M['Trim'], 1, 5, 0.0)
    else:
        t.box((0, 0.093, 0.28), (0.08, 0.02, 0.08), M['Skin'])
    torso = t.build(prefix + '_Torso', M['_list'], hips)
    # head
    hd = MB(); hc = (0, 0.0, HEAD_C - NECK_Z)
    head(hd, hc, HEAD_R, M['Face'], M['Skin'])
    hair(hd, hc, HEAD_R, M['Hair'], M['HairHi'], look['style'], look['seed'])
    head_o = hd.build(prefix + '_Head', M['_list'], torso); head_o.location = (0, 0, NECK_Z - WAIST_Z)
    if captain:
        ht = MB(); c = (0, -0.01, hc[2] + 0.115)
        ht.lathe(c, [(0.001, 0.0), (0.33, 0.0), (0.32, 0.022), (0.16, 0.03), (0.155, 0.15), (0.11, 0.2), (0.001, 0.21)], M['Hat'], 28, rot=(-0.14, 0, 0))
        ht.torus((c[0], c[1], c[2] + 0.045), 0.158, 0.016, M['Trim'], 22, 4, rot=(-0.14, 0, 0))
        lock(ht, (c[0] - 0.12, c[1] + 0.06, c[2] + 0.1), (-0.25, -1.0, 0.35), 0.42, 0.05, M['Feather'], curl=0.3, flat=0.25)
        ht.build('C_Hat', M['_list'], head_o)
    else:
        bd = MB(); c = (0, -0.015, hc[2] + 0.07)
        bd.blob(c, (HEAD_R * 1.2, HEAD_R * 1.17, HEAD_R * 0.72), M['Bandana'], 2, 7, 0.02)
        lock(bd, (c[0] + 0.04, c[1] - HEAD_R * 1.05, c[2] - 0.02), (0.3, -0.6, -0.8), 0.16, 0.035, M['Bandana'], curl=0.0, flat=0.3)
        lock(bd, (c[0] - 0.04, c[1] - HEAD_R * 1.05, c[2] - 0.02), (-0.3, -0.6, -0.9), 0.14, 0.035, M['Bandana'], flat=0.3)
        bd.build('S_Bandana', M['_list'], head_o)
    # arms: slim, small hands
    for side, nm in ((-1, 'L'), (1, 'R')):
        a = MB(); sleeve = M['Coat'] if captain else M['Shirt']; elbow = -ARM_LEN * 0.47
        a.blob((0, 0, -0.01), (0.05, 0.05, 0.05), sleeve, 1, 11, 0.0)
        a.cyl((0, 0, 0), (0, 0, elbow), 0.045, 0.038, sleeve, 12, False)
        if captain:
            a.cyl((0, 0, elbow), (0, 0.01, -ARM_LEN * 0.85), 0.038, 0.042, sleeve, 12, False)
            a.cyl((0, 0.01, -ARM_LEN * 0.78), (0, 0.01, -ARM_LEN * 0.88), 0.052, 0.054, M['Trim'], 12)
            hand_m = M['Glove']
        else:
            a.blob((0, 0, elbow), (0.04, 0.04, 0.04), sleeve, 1, 12, 0.0)                  # rolled sleeve
            a.cyl((0, 0, elbow), (0, 0.01, -ARM_LEN * 0.9), 0.034, 0.026, M['Skin'], 12, False)
            hand_m = M['Skin']
        a.cyl((0, 0.01, -ARM_LEN * 0.88), (0, 0.01, -ARM_LEN * 0.93), 0.026, 0.026, hand_m, 8, False)
        a.blob((0, 0.012, -ARM_LEN * 0.975), (0.03, 0.02, 0.045), hand_m, 1, 13, 0.02)
        arm = a.build(prefix + '_Arm' + nm, M['_list'], torso); arm.location = (side * SHOULDER_X, 0, SHOULDER_Z - WAIST_Z)
    # legs: long, small feet
    for side, nm in ((-1, 'L'), (1, 'R')):
        g = MB(); knee = -LEG_LEN * 0.5
        g.blob((0, 0, 0), (0.07, 0.07, 0.065), M['Pants'], 1, 14, 0.0)
        g.cyl((0, 0, 0), (0, 0, knee), 0.066, 0.05, M['Pants'], 12, False)
        g.blob((0, 0, knee), (0.05, 0.052, 0.05), M['Pants'], 1, 15, 0.0)
        if captain:
            g.cyl((0, 0, knee + 0.06), (0, 0, -LEG_LEN + 0.05), 0.056, 0.042, M['Boots'], 12, False)
            g.cyl((0, 0, knee + 0.02), (0, 0, knee + 0.09), 0.062, 0.062, M['Boots'], 12)
            g.blob((0, 0.04, -LEG_LEN + 0.03), (0.042, 0.1, 0.035), M['Boots'], 1, 16, 0.0)
        else:
            g.cyl((0, 0, knee), (0, 0, -LEG_LEN * 0.8), 0.05, 0.042, M['Pants'], 12, False)
            g.cyl((0, 0, -LEG_LEN * 0.8), (0, 0, -LEG_LEN + 0.05), 0.032, 0.03, M['Skin'], 10, False)
            g.blob((0, 0.04, -LEG_LEN + 0.03), (0.04, 0.095, 0.033), M['Shoes'], 1, 16, 0.0)
        leg = g.build(prefix + '_Leg' + nm, M['_list'], hips); leg.location = (side * HIP_X, 0, HIP_Z - WAIST_Z)
    return root


def mats(look, captain):
    names = ['Skin', 'Face', 'Hair', 'HairHi', 'Shirt', 'Pants', 'Shoes', 'Belt', 'Bandana', 'Coat', 'Trim', 'Hat', 'Feather', 'Glove', 'Boots', 'Sash']
    hi = tuple(min(1.0, c * 1.6 + 0.12) for c in look['hair'])
    cols = dict(Skin=look['skin'], Hair=look['hair'], HairHi=hi, Shirt=look['shirt'], Pants=look['pants'], Shoes=(0.25, 0.17, 0.11), Belt=(0.30, 0.20, 0.12),
                Bandana=(0.72, 0.16, 0.14), Coat=(0.12, 0.20, 0.42), Trim=(0.85, 0.66, 0.25), Hat=(0.14, 0.12, 0.13), Feather=(0.80, 0.14, 0.14),
                Glove=(0.55, 0.40, 0.26), Boots=(0.20, 0.13, 0.09), Sash=(0.70, 0.12, 0.14))
    pre = 'Capt' if captain else 'Crew'
    M = {}
    for n in names:
        if n == 'Face':
            M[n] = material(pre + 'Face', img=face_tex(pre.lower() + '_face', look['skin'], look['eye'], look['hair']), rough=1)
        else:
            M[n] = material(pre + n, tuple(c ** 2.2 for c in cols[n]), rough=0.9)      # sRGB-authored colours -> linear
    M['_list'] = [M[n] for n in names]
    for i, n in enumerate(names): M[n] = i
    return M


def props():
    pm = {n: material('Prop' + n, tuple(x ** 2.2 for x in c)) for n, c in (('Wood', (0.55, 0.40, 0.25)), ('Rag', (0.85, 0.82, 0.72)), ('Iron', (0.25, 0.25, 0.28)))}
    L_ = [pm['Wood'], pm['Rag'], pm['Iron']]
    m = MB(); m.cyl((0, 0, 0.35), (0, 0, -1.05), 0.018, 0.018, 0, 6); m.blob((0, 0, -1.12), (0.12, 0.05, 0.1), 1, 1, 21, 0.25); m.build('Mop', L_)
    c = MB(); c.box((0, 0.17, -0.05), (0.38, 0.3, 0.3), 0, uv_scale=0.4); c.build('Crate_Small', L_)
    k = MB(); k.cyl((0, 0, 0.05), (0, 0, -0.26), 0.014, 0.014, 0, 6); k.box((0, 0, -0.28), (0.045, 0.13, 0.045), 2); k.build('Hammer', L_)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sailor = dict(skin=(0.95, 0.82, 0.70), hair=(0.40, 0.25, 0.14), eye=(0.35, 0.55, 0.75), shirt=(0.93, 0.91, 0.86), pants=(0.36, 0.38, 0.50), style='spiky', seed=3)
    captain = dict(skin=(0.97, 0.87, 0.78), hair=(0.15, 0.20, 0.42), eye=(0.30, 0.60, 0.95), shirt=(0.97, 0.96, 0.93), pants=(0.85, 0.80, 0.68), style='swept', seed=8)
    build_character('S', mats(sailor, False), sailor, False)
    build_character('C', mats(captain, True), captain, True)
    props()
    export_glb(OUT)
    if PREVIEW:
        bpy.data.objects['Captain'].location.x = 0.45
        bpy.data.objects['Sailor'].location.x = -0.45
        scn = bpy.context.scene
        cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); scn.collection.objects.link(cam); scn.camera = cam
        cam.location = (0.15, 3.3, 1.2); cam.rotation_euler = (math.radians(90), 0, math.radians(180)); cam.data.lens = 55
        sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3.5; sun.rotation_euler = (0.9, 0.2, 2.8); scn.collection.objects.link(sun)
        w = bpy.data.worlds.new('W'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.6, 0.72, 0.85, 1); scn.world = w
        for o in [o for o in bpy.data.objects if o.name in ('Mop', 'Crate_Small', 'Hammer')]: o.location.x = -3
        scn.render.engine = 'CYCLES'; scn.cycles.samples = 24; scn.cycles.device = 'CPU'
        scn.render.resolution_x, scn.render.resolution_y = 900, 800; scn.render.filepath = PREVIEW
        bpy.ops.render.render(write_still=True)

main()
