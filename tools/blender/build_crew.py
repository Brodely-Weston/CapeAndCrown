"""
Cape & Crown — placeholder anime-style crew (original designs): a sailor body and the captain.

    blender --background --python tools/blender/build_crew.py -- --out godot/assets/models/crew.glb

Life-size (~1.7 m) with anime proportions: large head with a tapered jaw and pointed chin, big eyes,
voluminous hair locks with a highlight band, slim torso, long legs, small hands and feet.
Characters face +Y in Blender (Godot's -Z "forward"), feet at Z = 0.
Each character is a hierarchy of rigid parts with joint origins, animated procedurally in Godot:
    <P>_Hips > <P>_Torso > <P>_Head (+ hair, hat/bandana), <P>_ArmL, <P>_ArmR ;  <P>_Hips > <P>_LegL, <P>_LegR
P = S (sailor), C (captain), X (corsair), K (corsair captain); arms are <P>_Arm* > <P>_Fore* (elbow), legs <P>_Leg* > <P>_Shin* (knee); townsfolk M (Townsman), W (Woman), B (Boy), G (Girl), with <P>_Skirt/_SkirtSit and a hat part. "Left" is the character's own left (-X).
Hand props: Mop, Crate_Small, Hammer (origin at the grip). Parrot (with Parrot_Head, Parrot_WingL/R, origin at its
feet) rides the corsair captain's shoulder.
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


def hair(mb, c, r, m, m_hi, style, seed, covered=False):
    """covered: a cap/bandana/kerchief sits on top, so no highlight band or crown tufts poke through it."""
    rr = np.random.default_rng(seed); C = Vector(c)
    vs = 0.88 if style == 'kerchief' else 1.0                         # tied up small under a kerchief
    mb.blob(tuple(C + Vector((0, -r * 0.10, r * 0.16))), (r * 1.13 * vs, r * 1.12 * vs, r * 1.0 * vs), m, 2, seed, 0.025)   # volume
    # highlight band (the classic anime hair sheen)
    if not covered:
        mb.torus(tuple(C + Vector((0, -r * 0.02, r * 0.62))), r * 0.92, r * 0.07, m_hi, 24, 4, math.pi * 1.15, rot=(0.45, 0, math.pi * 0.42))
    # bangs: big swept locks over the forehead
    n = 0 if style == 'kerchief' else 7                              # hair tied back under a kerchief: no bangs
    for k in range(n):
        u = (k - (n - 1) / 2) / ((n - 1) / 2)
        root = C + Vector((u * r * (0.45 if style == 'kerchief' else 0.62), r * 0.55, r * (0.7 if style == 'kerchief' else 0.78)))
        dirv = Vector((u * 0.35 + (0.25 if style == 'swept' else 0.0), 0.55, -1.0))
        lock(mb, tuple(root), tuple(dirv), r * (0.48 + 0.12 * rr.random()) * (1.0 - 0.2 * abs(u)), r * 0.22, m, curl=0.22)   # ends above the brows
    # side locks framing the face down to the jaw
    for s in (-1, 1):
        for k in range(2):
            root = C + Vector((s * r * 0.86, r * (0.25 - k * 0.35), r * 0.35))
            lock(mb, tuple(root), (s * 0.12, 0.05, -1.0), r * (1.35 - k * 0.25), r * 0.2, m, curl=0.12)
    # back and crown: spiky locks
    count = 9 if style == 'spiky' else 6
    if style == 'braids': count = 4
    if style == 'kerchief': count = 0                                # hair is tied up under the kerchief
    for k in range(count):
        a = math.pi * (0.15 + 0.7 * k / (count - 1))                 # around the back
        dirv = Vector((math.cos(a) * 1.0, -math.sin(a) * 0.9, -0.35 if style != 'spiky' else 0.15))
        root = C + Vector((math.cos(a) * r * 0.8, -math.sin(a) * r * 0.8, r * 0.45))
        lock(mb, tuple(root), tuple(dirv), r * (0.8 + 0.4 * rr.random()), r * 0.26, m, curl=-0.25)
    for k in (range(0) if covered else range(3 if style == 'spiky' else (0 if style in ('capped', 'braids', 'kerchief') else 1))):   # crown tufts
        lock(mb, tuple(C + Vector(((k - 1) * r * 0.3, -r * 0.1, r * 1.0))), ((k - 1) * 0.4, -0.5, 0.8), r * 0.55, r * 0.18, m, curl=-0.3)
    if style == 'braids':                                            # two short braids behind the shoulders
        for s in (-1, 1):
            pts = [C + Vector((s * r * 0.45, -r * 0.82, -r * 0.05 - k * r * 0.24)) for k in range(7)]
            for k, p in enumerate(pts):
                mb.blob(tuple(p + Vector((s * 0.004 * (k % 2), 0, 0))), (r * 0.15, r * 0.15, r * 0.17), m, 1, seed + k, 0.0)
    if style == 'tail':
        lock(mb, tuple(C + Vector((0, -r * 1.0, r * 0.05))), (0, -0.35, -1.0), r * 2.4, r * 0.3, m, curl=0.15)


# ----------------------------------------------------------------------------- body
def head_point(c, r, lon_deg, lat_deg, out=1.0):
    """A point on the anime head surface (same shaping as head()), pushed `out` times the radius."""
    lat, lon = math.radians(lat_deg), math.radians(lon_deg)
    x, y, z = math.cos(lat) * math.cos(lon), math.cos(lat) * math.sin(lon), math.sin(lat)
    if z < 0:
        k = (-z) ** 1.5
        x *= 1 - 0.50 * k; y *= 1 - 0.30 * k
        if y > 0: y += 0.10 * k * max(0.0, 1 - abs(x) * 3)
        z *= 1.18
    else:
        z *= 1.06
    y *= 0.95
    return Vector(c) + Vector((x, y, z)) * r * out


ROOT_NAMES = {'S': 'Sailor', 'C': 'Captain', 'X': 'Corsair', 'K': 'CorsairCaptain'}


def build_character(prefix, M, look, captain=False, corsair=False):
    root = empty(ROOT_NAMES[prefix], (0, 0, 0))
    # hips (+ the captain's long coat skirt; a corsair's baggy breeches and sash)
    h = MB()
    if corsair and not captain:
        h.lathe((0, 0, 0), [(0.13, -0.15), (0.155, -0.08), (0.135, 0.04)], M['Pants'], 16, scale=(1, 0.8, 1))
    else:
        h.lathe((0, 0, 0), [(0.115, -0.13), (0.135, -0.07), (0.125, 0.04)], M['Pants'], 16, scale=(1, 0.75, 1))
    h.torus((0, 0, 0.0), 0.127, 0.02, M['Belt'], 18, 5, rot=(0, 0, 0))
    h.box((0.0, 0.098, 0.0), (0.06, 0.02, 0.05), M['Trim'])
    if corsair:
        # a broad sash knotted at the left hip, its ends hanging
        h.lathe((0, 0, 0), [(0.14, -0.035), (0.148, 0.0), (0.14, 0.04)], M['Sash'], 18, scale=(1, 0.8, 1), outward=True)
        h.blob((-0.12, 0.06, -0.01), (0.035, 0.03, 0.035), M['Sash'], 1, 31, 0.1)
        lock(h, (-0.12, 0.07, -0.03), (-0.15, 0.25, -1.0), 0.26, 0.04, M['Sash'], curl=0.1, flat=0.3)
        lock(h, (-0.13, 0.05, -0.03), (-0.3, 0.1, -1.0), 0.2, 0.035, M['Sash'], curl=-0.1, flat=0.3)
    if captain:
        h.lathe((0, 0, 0), [(0.14, 0.03), (0.17, -0.18), (0.22, -0.48), (0.235, -0.56), (0.22, -0.565)], M['Coat'], 18, scale=(1, 0.92, 1), outward=True)
        h.lathe((0, 0, 0), [(0.233, -0.555), (0.24, -0.59), (0.225, -0.59)], M['Trim'], 18, scale=(1, 0.92, 1), outward=True)
    hips = h.build(prefix + '_Hips', M['_list'], root); hips.location = (0, 0, WAIST_Z)
    # torso: slim, narrow waist
    t = MB()
    top = M['Coat'] if captain else M['Shirt']
    t.lathe((0, 0, 0), [(0.115, 0), (0.12, 0.1), (0.145, 0.22), (0.16, 0.31), (0.1, 0.355), (0.04, 0.375)], top, 18, scale=(1, 0.64, 1))
    t.cyl((0, 0, 0.35), (0, 0, 0.43), 0.034, 0.034, M['Skin'], 10)
    if corsair and not captain:
        # an open sleeveless vest over the loose shirt
        partial_lathe(t, [(0.119, 0.02), (0.126, 0.1), (0.151, 0.22), (0.166, 0.31), (0.11, 0.352)], math.radians(128), math.radians(412), 16, M['Coat'], scale=(1, 0.66, 1))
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
    hair(hd, hc, HEAD_R, M['Hair'], M['HairHi'], look['style'], look['seed'], covered=True)
    head_o = hd.build(prefix + '_Head', M['_list'], torso); head_o.location = (0, 0, NECK_Z - WAIST_Z)
    if corsair:
        hb = MB()
        if captain:
            # an eye patch over the right eye on a cord round the head, and a pointed beard
            eye = head_point(hc, HEAD_R, 69, -11, 1.0)
            nrm = (eye - Vector(hc)).normalized()
            hb.cyl(tuple(eye - nrm * 0.004), tuple(eye + nrm * 0.016), HEAD_R * 0.24, HEAD_R * 0.22, M['Patch'], 14)
            cord = [head_point(hc, HEAD_R, lo, la, 1.035) for lo, la in ((60, 4), (35, 14), (5, 22), (-40, 24), (-90, 24), (-140, 24), (-185, 22), (-215, 18), (-235, 14))]
            hb.tube([eye + nrm * 0.008] + cord, 0.0045, M['Patch'], 6)
            chin = head_point(hc, HEAD_R, 90, -78, 1.0)
            hb.blob(tuple(chin + Vector((0, 0.012, -0.018))), (0.038, 0.03, 0.05), M['Hair'], 1, 33, 0.08)
            lock(hb, tuple(chin + Vector((0, 0.02, -0.05))), (0, 0.25, -1.0), 0.07, 0.02, M['Hair'], curl=0.1, flat=0.5)
            for sd in (-1, 1):   # moustache
                lock(hb, tuple(head_point(hc, HEAD_R, 90 + sd * 4, -42, 1.02)), (sd * 1.0, 0.25, -0.35), 0.06, 0.011, M['Hair'], curl=0.3, flat=0.5)
        # a gold earring in the left ear
        ear = (hc[0] - HEAD_R * 0.95, hc[1] - HEAD_R * 0.08, hc[2] - HEAD_R * 0.3)
        hb.torus((ear[0] - 0.004, ear[1], ear[2] - 0.02), 0.016, 0.0045, M['Gold'], 14, 5, rot=(0, math.pi / 2, 0))
        hb.build(prefix + '_Trappings', M['_list'], head_o)
    if captain and corsair:
        # a wide slouch hat with its brim turned up on one side and a great plume
        ht = MB(); c = (0, -0.01, hc[2] + 0.11)
        ht.lathe(c, [(0.001, 0.0), (0.37, 0.0), (0.36, 0.024), (0.165, 0.03), (0.16, 0.12), (0.13, 0.17), (0.001, 0.18)], M['Hat'], 28, rot=(-0.12, 0.22, 0))
        ht.torus((c[0], c[1], c[2] + 0.04), 0.163, 0.018, M['Sash'], 22, 4, rot=(-0.12, 0.22, 0))
        lock(ht, (c[0] + 0.12, c[1] - 0.04, c[2] + 0.07), (0.45, -1.0, 0.3), 0.4, 0.075, M['Feather'], curl=0.45, flat=0.25)
        lock(ht, (c[0] + 0.11, c[1] - 0.02, c[2] + 0.06), (0.6, -0.8, 0.35), 0.3, 0.05, M['Gold'], curl=0.45, flat=0.25)
        ht.build('K_Hat', M['_list'], head_o)
    elif corsair:
        # a knotted head scarf with long tails
        bd = MB(); c = (0, -0.015, hc[2] + 0.07)
        bd.blob(c, (HEAD_R * 1.2, HEAD_R * 1.17, HEAD_R * 0.74), M['Bandana'], 2, 9, 0.025)
        bd.blob((c[0] - 0.06, c[1] - HEAD_R * 1.05, c[2] - 0.03), (0.035, 0.03, 0.03), M['Bandana'], 1, 10, 0.1)
        lock(bd, (c[0] - 0.05, c[1] - HEAD_R * 1.1, c[2] - 0.04), (0.2, -0.5, -0.9), 0.26, 0.04, M['Bandana'], curl=0.15, flat=0.3)
        lock(bd, (c[0] - 0.08, c[1] - HEAD_R * 1.08, c[2] - 0.04), (-0.4, -0.5, -0.9), 0.22, 0.04, M['Bandana'], curl=-0.1, flat=0.3)
        bd.build('X_Headscarf', M['_list'], head_o)
    elif captain:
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
    # arms: upper arm (<P>_Arm*) with the forearm (<P>_Fore*, origin at the elbow) as a child, so elbows can bend
    for side, nm in ((-1, 'L'), (1, 'R')):
        a = MB(); sleeve = M['Coat'] if captain else M['Shirt']; elbow = -ARM_LEN * 0.47
        a.blob((0, 0, -0.01), (0.05, 0.05, 0.05), sleeve, 1, 11, 0.0)
        a.cyl((0, 0, 0), (0, 0, elbow), 0.045, 0.038, sleeve, 12, False)
        a.blob((0, 0, elbow), (0.04, 0.04, 0.04), sleeve, 1, 12, 0.0)
        arm = a.build(prefix + '_Arm' + nm, M['_list'], torso); arm.location = (side * SHOULDER_X, 0, SHOULDER_Z - WAIST_Z)
        f = MB(); Z0 = -elbow                                  # forearm geometry relative to the elbow
        f.blob((0, 0, 0), (0.039, 0.039, 0.039), sleeve, 1, 18, 0.0)
        if captain:
            f.cyl((0, 0, 0), (0, 0.01, -ARM_LEN * 0.85 + Z0), 0.038, 0.042, sleeve, 12, False)
            f.cyl((0, 0.01, -ARM_LEN * 0.78 + Z0), (0, 0.01, -ARM_LEN * 0.88 + Z0), 0.052, 0.054, M['Trim'], 12)
            hand_m = M['Glove']
        else:
            f.blob((0, 0, -0.01), (0.041, 0.041, 0.04), sleeve, 1, 12, 0.0)              # rolled sleeve
            f.cyl((0, 0, 0), (0, 0.01, -ARM_LEN * 0.9 + Z0), 0.034, 0.026, M['Skin'], 12, False)
            hand_m = M['Skin']
        f.cyl((0, 0.01, -ARM_LEN * 0.88 + Z0), (0, 0.01, -ARM_LEN * 0.93 + Z0), 0.026, 0.026, hand_m, 8, False)
        f.blob((0, 0.012, -ARM_LEN * 0.975 + Z0), (0.03, 0.02, 0.045), hand_m, 1, 13, 0.02)
        fore = f.build(prefix + '_Fore' + nm, M['_list'], arm); fore.location = (0, 0, elbow)
    # legs: thigh (<P>_Leg*) with the shin (<P>_Shin*, origin at the knee) as a child, so knees can bend
    for side, nm in ((-1, 'L'), (1, 'R')):
        g = MB(); knee = -LEG_LEN * 0.5
        g.blob((0, 0, 0), (0.07, 0.07, 0.065), M['Pants'], 1, 14, 0.0)
        g.cyl((0, 0, 0), (0, 0, knee), 0.066, 0.05, M['Pants'], 12, False)
        g.blob((0, 0, knee), (0.051, 0.053, 0.051), M['Pants'], 1, 15, 0.0)
        leg = g.build(prefix + '_Leg' + nm, M['_list'], hips); leg.location = (side * HIP_X, 0, HIP_Z - WAIST_Z)
        sh = MB(); foot = -LEG_LEN - knee                       # shin geometry is relative to the knee
        sh.blob((0, 0, 0), (0.049, 0.05, 0.049), M['Boots'] if captain else M['Pants'], 1, 17, 0.0)
        if captain:
            sh.cyl((0, 0, 0.04), (0, 0, foot + 0.05), 0.056, 0.042, M['Boots'], 12, False)
            sh.cyl((0, 0, 0.0), (0, 0, 0.07), 0.062, 0.062, M['Boots'], 12)
            sh.blob((0, 0.04, foot + 0.03), (0.042, 0.1, 0.035), M['Boots'], 1, 16, 0.0)
        else:
            cut = 0.55 if corsair else 0.8                    # corsairs' breeches end below the knee, bare legs and feet
            sh.cyl((0, 0, 0), (0, 0, -LEG_LEN * cut - knee), 0.054 if corsair else 0.05, 0.05 if corsair else 0.042, M['Pants'], 12, False)
            sh.cyl((0, 0, -LEG_LEN * cut - knee), (0, 0, foot + 0.05), 0.034, 0.03, M['Skin'], 10, False)
            sh.blob((0, 0.04, foot + 0.03), (0.04, 0.095, 0.033), M['Skin'] if corsair else M['Shoes'], 1, 16, 0.0)
        shin = sh.build(prefix + '_Shin' + nm, M['_list'], leg); shin.location = (0, 0, knee)
    return root


# ----------------------------------------------------------------------------- townsfolk (Lisbon, c. 1502)
# Men: a belted woollen pelote (knee-short tunic) over linen shirt and hose, with a round barrete cap.
# Women: linen chemise (camisa), laced bodice (corpete), long saia skirt with an apron, white kerchief (lenço).
# Children dress as small adults: boys in tunic and hose, girls in bodice and long skirt, braids.
# Skirts and tunic skirts come as two meshes, <P>_Skirt (standing) and <P>_SkirtSit (draped over the thighs),
# swapped by Godot when someone sits, so the rigid legs never pass through cloth.
BODIES = {
    'M': dict(hip=0.92, waist=1.00, shoulder=1.34, neck=1.39, head_c=1.54, head_r=0.162, sx=0.175, hx=0.085, arm=0.60, g=1.0),
    'W': dict(hip=0.88, waist=0.96, shoulder=1.28, neck=1.33, head_c=1.475, head_r=0.158, sx=0.158, hx=0.08, arm=0.56, g=0.9),
    'B': dict(hip=0.62, waist=0.69, shoulder=0.95, neck=0.995, head_c=1.122, head_r=0.148, sx=0.13, hx=0.062, arm=0.42, g=0.74),
    'G': dict(hip=0.60, waist=0.67, shoulder=0.92, neck=0.965, head_c=1.09, head_r=0.146, sx=0.125, hx=0.06, arm=0.41, g=0.72),
}
ROOTS = {'M': 'Townsman', 'W': 'Woman', 'B': 'Boy', 'G': 'Girl'}
TOWN_MATS = ['Skin', 'Face', 'Hair', 'HairHi', 'Cloth1', 'Cloth2', 'Cloth3', 'Linen', 'Shoes', 'Belt']


def town_mats(k, look):
    hi = tuple(min(1.0, c * 1.6 + 0.12) for c in look['hair'])
    cols = dict(Skin=look['skin'], Hair=look['hair'], HairHi=hi, Cloth1=look['c1'], Cloth2=look['c2'], Cloth3=look['c3'],
                Linen=(0.93, 0.91, 0.85), Shoes=(0.30, 0.20, 0.12), Belt=(0.28, 0.18, 0.10))
    M = {}
    for n in TOWN_MATS:
        nm = 'Town%s%s' % (k, n)
        if n == 'Face':
            M[n] = material(nm, img=face_tex('town_%s_face' % k.lower(), look['skin'], look['eye'], look['hair']), rough=1)
        else:
            M[n] = material(nm, tuple(x ** 2.2 for x in cols[n]), rough=0.9)
    M['_list'] = [M[n] for n in TOWN_MATS]
    for i, n in enumerate(TOWN_MATS): M[n] = i
    return M


def _interp(prof, z):
    """Radius of a (r, z) profile at height z (profile may run up or down)."""
    pts = sorted(prof, key=lambda p: p[1])
    for (r0, z0), (r1, z1) in zip(pts, pts[1:]):
        if z0 <= z <= z1:
            return r0 + (r1 - r0) * (z - z0) / max(1e-6, z1 - z0)
    return pts[0][0] if z < pts[0][1] else pts[-1][0]


def partial_lathe(mb, prof, a0, a1, seg, m, scale=(1, 1, 1), grow=0.0):
    """A strip of a surface of revolution between angles a0..a1 (radians; +Y = pi/2), faces pointing outward."""
    base = len(mb.v)
    for (r, z) in prof:
        for i in range(seg + 1):
            a = a0 + (a1 - a0) * i / seg
            mb.v.append(Vector((math.cos(a) * (r + grow) * scale[0], math.sin(a) * (r + grow) * scale[1], z * scale[2])))
    for k in range(len(prof) - 1):
        for i in range(seg):
            o = base + k * (seg + 1)
            idx = [o + i, o + i + 1, o + seg + 2 + i, o + seg + 1 + i]
            uvs = [(i / seg, k), ((i + 1) / seg, k), ((i + 1) / seg, k + 1), (i / seg, k + 1)]
            if prof[k + 1][1] < prof[k][1]: idx.reverse(); uvs.reverse()
            mb.face(idx, uvs, m)


def lap_tube(mb, y0, y1, zc, rx, rz, m, droop=0.0, seg=18, rings=6, hang_k=0.25):
    """Cloth draped over seated thighs: an elliptical tube along +Y (forward), closed at the back."""
    base = len(mb.v)
    for k in range(rings + 1):
        t = k / rings; y = y0 + (y1 - y0) * t; z0 = zc - droop * t
        for i in range(seg):
            a = i / seg * math.tau
            hang = 1 + hang_k * t * (math.sin(a) < 0)                 # cloth hangs lower toward the knees
            mb.v.append(Vector((math.cos(a) * rx * (1 + 0.12 * t * hang_k), y, z0 + math.sin(a) * rz * hang)))
    for k in range(rings):
        for i in range(seg):
            j = (i + 1) % seg; o = base + k * seg
            mb.face([o + i, o + seg + i, o + seg + j, o + j], [(i / seg, k / rings), (i / seg, (k + 1) / rings), ((i + 1) / seg, (k + 1) / rings), ((i + 1) / seg, k / rings)], m)
    ctr = len(mb.v); mb.v.append(Vector((0, y0 - 0.02, zc)))
    for i in range(seg):
        mb.face([base + (i + 1) % seg, base + i, ctr], [(0, 0), (1, 0), (0.5, 1)], m)


def build_townsfolk(k, M, look):
    B = BODIES[k]; g = B['g']; female = k in 'WG'
    tz = (B['shoulder'] - B['waist']) / 0.34
    hip_off = B['hip'] - B['waist']                     # leg joints sit this far below the hips node
    leg_len = B['hip'] - 0.02
    root = empty(ROOTS[k], (0, 0, 0))
    S = lambda prof: [(r * g, z * tz) for (r, z) in prof]
    # ---- hips: hose/underskirt, belt or waistband; skirts as separate parts
    h = MB()
    h.lathe((0, 0, 0), S([(0.115, -0.13), (0.135, -0.07), (0.125, 0.04)]), M['Cloth2'] if not female else M['Linen'], 16, scale=(1, 0.75, 1))
    hips = h.build(k + '_Hips', M['_list'], root); hips.location = (0, 0, B['waist'])
    sk = MB(); ss = MB()
    if not female:
        tunic = S([(0.142, 0.03), (0.168, -0.06), (0.192, -0.16), (0.207, -0.25), (0.196, -0.256)])
        sk.lathe((0, 0, 0), tunic, M['Cloth1'], 20, scale=(1, 0.85, 1), outward=True)
        ss.lathe((0, 0, 0), tunic[:2], M['Cloth1'], 20, scale=(1, 0.85, 1), outward=True)
        lap_tube(ss, -0.15 * g, 0.30 * tz, hip_off, 0.205 * g, 0.098 * g, M['Cloth1'], droop=0.02)
        for mb_ in (sk, ss):                              # belt and purse over the tunic
            mb_.lathe((0, 0, 0), S([(0.15, -0.026), (0.154, -0.02), (0.154, 0.02), (0.15, 0.026)]), M['Belt'], 20, scale=(1, 0.85, 1))
            mb_.box((0.16 * g, 0.03 * g, -0.07 * tz), (0.04 * g, 0.07 * g, 0.09 * tz), M['Belt'], (0, 0, 0.3))
    else:
        zs = (B['waist'] - 0.05) / 0.90
        skirt = [(0.136 * g, 0.02), (0.158 * g, -0.03 * zs), (0.20 * g, -0.25 * zs), (0.30 * g, -0.6 * zs), (0.36 * g, -0.9 * zs)]
        sk.lathe((0, 0, 0), skirt, M['Cloth1'], 24, outward=True)
        partial_lathe(sk, [(r, z) for (r, z) in skirt[:4] if z > -0.62 * zs], math.radians(52), math.radians(128), 8, M['Linen'], grow=0.006 * g)   # apron
        ss.lathe((0, 0, 0), skirt[:2], M['Cloth1'], 24, outward=True)
        thigh = leg_len * 0.5; shin_len = leg_len * 0.5
        lap_tube(ss, -0.19 * g, thigh + 0.05 * g, hip_off, 0.245 * g, 0.12 * g, M['Cloth1'], droop=0.0, hang_k=0.3)
        drape = [(1.0, hip_off + 0.11 * g), (1.04, hip_off - 0.1), (1.1, hip_off - shin_len * 0.6), (1.14, hip_off - shin_len + 0.07)]
        base = len(ss.v); segd = 14; a0, a1 = math.radians(-25), math.radians(205)   # front and sides of the hanging skirt
        for (f, z) in drape:
            for i in range(segd + 1):
                a = a0 + (a1 - a0) * i / segd
                ss.v.append(Vector((math.cos(a) * 0.245 * g * f, thigh + math.sin(a) * 0.15 * g * f, z)))
        for q in range(len(drape) - 1):
            for i in range(segd):
                o = base + q * (segd + 1)
                ss.face([o + i + 1, o + i, o + segd + 1 + i, o + segd + 2 + i], [(0, 0), (1, 0), (1, 1), (0, 1)], M['Cloth1'])
        partial_lathe(ss, [(0.15 * g, -0.0), (0.2 * g, -0.12), (0.24 * g, -0.2)], math.radians(200), math.radians(340), 10, M['Cloth1'])   # skirt behind, over the bench
        for mb_ in (sk, ss):
            mb_.lathe((0, 0, 0), [(0.137 * g, -0.012), (0.141 * g, -0.008), (0.141 * g, 0.03), (0.137 * g, 0.034)], M['Cloth2'], 24)
    sk.build(k + '_Skirt', M['_list'], hips)
    ss.build(k + '_SkirtSit', M['_list'], hips)
    # ---- torso
    t = MB()
    if not female:
        prof = S([(0.123, -0.03), (0.126, 0.1), (0.15, 0.22), (0.165, 0.31), (0.1, 0.355), (0.04, 0.375)])
        t.lathe((0, 0, 0), prof, M['Cloth1'], 18, scale=(1, 0.66, 1))
        for q in range(5):                                # buttons down the front
            z = (0.05 + q * 0.055) * tz
            t.blob((0, _interp(prof, z) * 0.66 + 0.004, z), (0.009 * g, 0.006, 0.009 * g), M['Belt'], 1, q, 0.0)
        t.lathe((0, 0, 0), S([(0.05, 0.335), (0.056, 0.385), (0.046, 0.396)]), M['Linen'], 14, scale=(1, 0.9, 1))   # shirt collar
    else:
        bod = S([(0.112, -0.035), (0.113, 0.08), (0.131, 0.17), (0.143, 0.24), (0.142, 0.272)])
        t.lathe((0, 0, 0), bod, M['Cloth2'], 18, scale=(1, 0.66, 1))
        t.lathe((0, 0, 0), S([(0.144, 0.262), (0.151, 0.31), (0.096, 0.355), (0.04, 0.375)]), M['Linen'], 18, scale=(1, 0.66, 1))
        for q in range(5):                                # front lacing
            z = (0.02 + q * 0.048) * tz; y = _interp(bod, z + 0.02 * tz) * 0.66 + 0.003
            for s in (-1, 1):
                t.box((0, y, z + 0.02 * tz), (0.05 * g, 0.004, 0.005), M['Belt'], (0, s * 0.6, 0))
    t.cyl((0, 0, 0.34 * tz), (0, 0, (0.43 * tz)), 0.034 * g, 0.034 * g, M['Skin'], 10)
    torso = t.build(k + '_Torso', M['_list'], hips)
    # ---- head, hair and head-dress
    hd = MB(); r = B['head_r']; hc = (0, 0.0, B['head_c'] - B['neck'])
    head(hd, hc, r, M['Face'], M['Skin'])
    style = {'M': 'capped', 'B': 'spiky', 'W': 'kerchief', 'G': 'braids'}[k]
    hair(hd, hc, r, M['Hair'], M['HairHi'], style, look['seed'], covered=True)
    head_o = hd.build(k + '_Head', M['_list'], torso); head_o.location = (0, 0, B['neck'] - B['waist'])
    C = Vector(hc)
    if k == 'W':                                          # kerchief framing the face, knotted at the nape
        kc = MB()
        kc.blob(tuple(C + Vector((0, -r * 0.2, r * 0.2))), (r * 1.24, r * 1.22, r * 1.05), M['Cloth3'], 2, 31, 0.0)
        for s in (-1, 1):
            lock(kc, tuple(C + Vector((s * r * 0.15, -r * 1.3, -r * 0.45))), (s * 0.35, -0.5, -1.0), r * 0.9, r * 0.2, M['Cloth3'], curl=0.0, flat=0.3)
        kc.blob(tuple(C + Vector((0, -r * 1.33, -r * 0.42))), (r * 0.2, r * 0.16, r * 0.16), M['Cloth3'], 1, 32, 0.0)
        kc.build('W_Kerchief', M['_list'], head_o)
    elif k == 'G':
        rb = MB()
        for s in (-1, 1):
            rb.blob(tuple(C + Vector((s * r * 0.45, -r * 0.82, -r * 1.58))), (r * 0.2, r * 0.14, r * 0.12), M['Cloth3'], 1, 33, 0.0)
        rb.build('G_Ribbons', M['_list'], head_o)
    else:                                                 # round barrete cap
        cp = MB(); cz = r * 0.74
        cp.lathe(tuple(C + Vector((0, -r * 0.08, cz))), [(0.001, -0.002), (r * 1.08, -0.002), (r * 1.12, r * 0.12), (r * 1.0, r * 0.42), (r * 0.6, r * 0.62), (0.001, r * 0.66)], M['Cloth3'], 24)
        cp.build(k + '_Cap', M['_list'], head_o)
    # ---- arms (upper arm + forearm hinged at the elbow)
    al = B['arm']
    for side, nm in ((-1, 'L'), (1, 'R')):
        a = MB(); elbow = -al * 0.47
        sleeve = M['Linen'] if female else M['Cloth1']
        a.blob((0, 0, -0.01), (0.052 * g, 0.052 * g, 0.052 * g), sleeve, 1, 11, 0.0)
        if female:
            a.blob((0, 0, -0.04 * tz), (0.055 * g, 0.055 * g, 0.06 * tz), M['Linen'], 1, 12, 0.0)     # puffed chemise sleeve
        a.cyl((0, 0, 0), (0, 0, elbow), 0.046 * g, 0.039 * g, sleeve, 12, False)
        a.blob((0, 0, elbow), (0.041 * g, 0.041 * g, 0.041 * g), sleeve, 1, 12, 0.0)
        arm = a.build(k + '_Arm' + nm, M['_list'], torso); arm.location = (side * B['sx'], 0, B['shoulder'] - B['waist'])
        f = MB(); Z0 = -elbow
        f.blob((0, 0, 0), (0.039 * g, 0.039 * g, 0.039 * g), sleeve, 1, 18, 0.0)
        f.cyl((0, 0, 0), (0, 0.01, -al * 0.86 + Z0), 0.039 * g, 0.034 * g, sleeve, 12, False)
        f.cyl((0, 0.01, -al * 0.82 + Z0), (0, 0.01, -al * 0.875 + Z0), 0.04 * g, 0.041 * g, M['Linen'], 12)    # cuff
        f.cyl((0, 0.01, -al * 0.87 + Z0), (0, 0.01, -al * 0.93 + Z0), 0.026 * g, 0.026 * g, M['Skin'], 8, False)
        f.blob((0, 0.012, -al * 0.975 + Z0), (0.03 * g, 0.02 * g, 0.045 * g), M['Skin'], 1, 13, 0.02)
        fore = f.build(k + '_Fore' + nm, M['_list'], arm); fore.location = (0, 0, elbow)
    # ---- legs (hose for men and boys; stockings under the skirt for women and girls); shins bend at the knee
    for side, nm in ((-1, 'L'), (1, 'R')):
        lg = MB(); knee = -leg_len * 0.5
        hose = M['Cloth2']
        lg.blob((0, 0, 0), (0.07 * g, 0.07 * g, 0.065 * g), hose, 1, 14, 0.0)
        lg.cyl((0, 0, 0), (0, 0, knee), 0.064 * g, 0.049 * g, hose, 12, False)
        lg.blob((0, 0, knee), (0.051 * g, 0.052 * g, 0.051 * g), hose, 1, 15, 0.0)
        leg = lg.build(k + '_Leg' + nm, M['_list'], hips); leg.location = (side * B['hx'], 0, hip_off)
        sh = MB(); foot = -leg_len - knee
        sh.blob((0, 0, 0), (0.049 * g, 0.05 * g, 0.049 * g), hose, 1, 17, 0.0)
        sh.cyl((0, 0, 0), (0, 0, foot + 0.07), 0.049 * g, 0.034 * g, hose, 12, False)
        sh.blob((0, 0.035 * g, foot + 0.03), (0.045 * g, 0.1 * g, 0.034), M['Shoes'], 1, 16, 0.0)
        shin = sh.build(k + '_Shin' + nm, M['_list'], leg); shin.location = (0, 0, knee)
    return root


def mats(look, captain, pre=None, over=None):
    names = ['Skin', 'Face', 'Hair', 'HairHi', 'Shirt', 'Pants', 'Shoes', 'Belt', 'Bandana', 'Coat', 'Trim', 'Hat', 'Feather', 'Glove', 'Boots', 'Sash', 'Patch', 'Gold']
    hi = tuple(min(1.0, c * 1.6 + 0.12) for c in look['hair'])
    cols = dict(Skin=look['skin'], Hair=look['hair'], HairHi=hi, Shirt=look['shirt'], Pants=look['pants'], Shoes=(0.25, 0.17, 0.11), Belt=(0.30, 0.20, 0.12),
                Bandana=(0.72, 0.16, 0.14), Coat=(0.12, 0.20, 0.42), Trim=(0.85, 0.66, 0.25), Hat=(0.14, 0.12, 0.13), Feather=(0.80, 0.14, 0.14),
                Glove=(0.55, 0.40, 0.26), Boots=(0.20, 0.13, 0.09), Sash=(0.70, 0.12, 0.14), Patch=(0.06, 0.05, 0.05), Gold=(0.95, 0.75, 0.25))
    cols.update(over or {})
    pre = pre or ('Capt' if captain else 'Crew')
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


def parrot():
    """A green parrot with red and blue wings, standing; origin between its feet. Parts: Parrot (body) >
    Parrot_Head (neck pivot), Parrot_WingL / Parrot_WingR (shoulder pivots). Faces +Y like the characters."""
    pm = {n: material('Parrot' + n, tuple(x ** 2.2 for x in c), rough=0.8) for n, c in (
        ('Green', (0.22, 0.66, 0.24)), ('Red', (0.85, 0.16, 0.12)), ('Blue', (0.20, 0.38, 0.85)), ('Beak', (0.95, 0.85, 0.55)),
        ('Eye', (0.05, 0.05, 0.06)), ('White', (0.97, 0.97, 0.95)), ('Feet', (0.45, 0.45, 0.48)))}
    L_ = [pm[k] for k in ('Green', 'Red', 'Blue', 'Beak', 'Eye', 'White', 'Feet')]
    G, R, B, K, E, W, F = range(7)
    b = MB()
    b.blob((0, 0, 0.085), (0.042, 0.045, 0.065), G, 2, 41, 0.02)                 # body, upright
    b.blob((0, 0.018, 0.07), (0.034, 0.03, 0.045), R, 1, 42, 0.02)               # red breast
    lock(b, (0, -0.03, 0.04), (0, -0.35, -1.0), 0.13, 0.03, B, curl=0.05, flat=0.3)   # tail
    lock(b, (0, -0.028, 0.045), (0, -0.25, -1.0), 0.11, 0.022, R, curl=0.05, flat=0.3)
    for sd in (-1, 1):
        b.cyl((sd * 0.014, 0.005, 0.03), (sd * 0.014, 0.012, 0.0), 0.006, 0.005, F, 6)
        b.box((sd * 0.014, 0.018, 0.002), (0.012, 0.03, 0.006), F)
    body = b.build('Parrot', L_)
    hd = MB()
    hd.blob((0, 0.006, 0.035), (0.034, 0.036, 0.036), G, 2, 43, 0.02)
    hd.cyl((0, 0.034, 0.032), (0, 0.062, 0.012), 0.014, 0.002, K, 8)               # hooked beak
    hd.blob((0, 0.04, 0.026), (0.012, 0.016, 0.012), K, 1, 44, 0.0)
    for sd in (-1, 1):
        hd.blob((sd * 0.026, 0.02, 0.042), (0.01, 0.006, 0.011), W, 1, 45, 0.0)
        hd.blob((sd * 0.031, 0.022, 0.043), (0.005, 0.004, 0.006), E, 1, 46, 0.0)
    head_o = hd.build('Parrot_Head', L_, body); head_o.location = (0, 0.004, 0.14)
    for sd, nm in ((-1, 'L'), (1, 'R')):
        w = MB()
        w.blob((sd * 0.006, -0.012, -0.03), (0.012, 0.03, 0.055), R, 1, 47 + sd, 0.03)
        lock(w, (sd * 0.008, -0.025, -0.06), (sd * 0.1, -0.35, -1.0), 0.06, 0.018, B, curl=0.05, flat=0.3)
        wing = w.build('Parrot_Wing' + nm, L_, body); wing.location = (sd * 0.04, 0.0, 0.12)
    return body


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sailor = dict(skin=(0.95, 0.82, 0.70), hair=(0.40, 0.25, 0.14), eye=(0.35, 0.55, 0.75), shirt=(0.93, 0.91, 0.86), pants=(0.36, 0.38, 0.50), style='spiky', seed=3)
    captain = dict(skin=(0.97, 0.87, 0.78), hair=(0.15, 0.20, 0.42), eye=(0.30, 0.60, 0.95), shirt=(0.97, 0.96, 0.93), pants=(0.85, 0.80, 0.68), style='swept', seed=8)
    build_character('S', mats(sailor, False), sailor, False)
    build_character('C', mats(captain, True), captain, True)
    # corsairs: a sailor with a head scarf, open vest, sash, earring and bare feet; their captain in a long
    # crimson coat, slouch hat and plume, eye patch and beard (the parrot is a separate prop)
    corsair = dict(skin=(0.82, 0.62, 0.46), hair=(0.12, 0.10, 0.10), eye=(0.40, 0.28, 0.16), shirt=(0.88, 0.84, 0.74), pants=(0.40, 0.34, 0.26), style='spiky', seed=5)
    rover = dict(skin=(0.90, 0.74, 0.60), hair=(0.34, 0.20, 0.11), eye=(0.30, 0.22, 0.14), shirt=(0.95, 0.93, 0.88), pants=(0.18, 0.16, 0.16), style='swept', seed=11)
    build_character('X', mats(corsair, False, 'Pir', dict(Coat=(0.30, 0.22, 0.16), Bandana=(0.20, 0.20, 0.24), Sash=(0.72, 0.18, 0.14), Belt=(0.22, 0.15, 0.10))), corsair, False, True)
    build_character('K', mats(rover, True, 'PirCapt', dict(Coat=(0.48, 0.08, 0.10), Trim=(0.88, 0.70, 0.28), Hat=(0.10, 0.09, 0.10), Feather=(0.95, 0.95, 0.92),
        Sash=(0.12, 0.10, 0.12), Glove=rover['skin'], Boots=(0.12, 0.09, 0.08), Patch=(0.04, 0.03, 0.03))), rover, True, True)
    parrot()
    towns = {
        'M': dict(skin=(0.93, 0.78, 0.64), hair=(0.22, 0.15, 0.10), eye=(0.45, 0.32, 0.20), c1=(0.55, 0.30, 0.20), c2=(0.30, 0.25, 0.22), c3=(0.20, 0.18, 0.18), seed=21),
        'W': dict(skin=(0.96, 0.84, 0.74), hair=(0.30, 0.18, 0.11), eye=(0.40, 0.30, 0.22), c1=(0.62, 0.18, 0.15), c2=(0.22, 0.20, 0.24), c3=(0.95, 0.94, 0.90), seed=22),
        'B': dict(skin=(0.95, 0.82, 0.70), hair=(0.35, 0.22, 0.12), eye=(0.35, 0.50, 0.30), c1=(0.32, 0.42, 0.28), c2=(0.36, 0.30, 0.24), c3=(0.45, 0.20, 0.15), seed=23),
        'G': dict(skin=(0.96, 0.85, 0.75), hair=(0.55, 0.34, 0.16), eye=(0.30, 0.45, 0.70), c1=(0.25, 0.32, 0.52), c2=(0.45, 0.25, 0.20), c3=(0.80, 0.20, 0.25), seed=24),
    }
    for k, look in towns.items():
        build_townsfolk(k, town_mats(k, look), look)
    props()
    export_glb(OUT)
    if PREVIEW:
        for nm, x in (('Sailor', -1.5), ('Captain', -0.9), ('Townsman', -0.3), ('Woman', 0.3), ('Boy', 0.85), ('Girl', 1.35), ('Corsair', 2.0), ('CorsairCaptain', 2.65)):
            bpy.data.objects[nm].location.x = x
        for nm in ('W_SkirtSit', 'M_SkirtSit', 'B_SkirtSit', 'G_SkirtSit'):
            bpy.data.objects[nm].hide_render = True
        scn = bpy.context.scene
        cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); scn.collection.objects.link(cam); scn.camera = cam
        bpy.data.objects['Parrot'].location = (2.65 + 0.16, 0.0, 1.38)
        cam.location = (0.55, 6.2, 1.0); cam.rotation_euler = (math.radians(90), 0, math.radians(180)); cam.data.lens = 50
        sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3.5; sun.rotation_euler = (0.9, 0.2, 2.8); scn.collection.objects.link(sun)
        w = bpy.data.worlds.new('W'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.6, 0.72, 0.85, 1); scn.world = w
        for o in [o for o in bpy.data.objects if o.name in ('Mop', 'Crate_Small', 'Hammer')]: o.location.x = -3
        scn.render.engine = 'CYCLES'; scn.cycles.samples = 24; scn.cycles.device = 'CPU'
        scn.render.resolution_x, scn.render.resolution_y = 1500, 800; scn.render.filepath = PREVIEW
        bpy.ops.render.render(write_still=True)

main()
