"""Shared helpers for Cape & Crown's Blender generators: mesh builder, materials, procedural textures."""
import bpy, math, os, tempfile
import numpy as np
from mathutils import Vector, Matrix

TEXDIR = os.path.join(tempfile.gettempdir(), 'capeandcrown_tex', str(os.getpid()))          # (Stage 2.57: one for each run: built side by side, ships had been given each other's paint)
os.makedirs(TEXDIR, exist_ok=True)
rng = np.random.default_rng(1502)


# ------------------------------------------------------------------ procedural texture tools
def periodic_noise(n, cells, seed=0, octaves=4, persistence=0.5):
    """Tileable fractal value noise in [0,1], shape (n, n)."""
    r = np.random.default_rng(seed); out = np.zeros((n, n)); amp, total = 1.0, 0.0
    for o in range(octaves):
        c = cells * 2 ** o; g = r.random((c, c))
        xs = np.arange(n) * c / n; i0 = np.floor(xs).astype(int); f = xs - i0; f = f * f * (3 - 2 * f)
        i1 = (i0 + 1) % c; i0 = i0 % c
        a = g[i0][:, i0] * (1 - f)[None, :] + g[i0][:, i1] * f[None, :]
        b = g[i1][:, i0] * (1 - f)[None, :] + g[i1][:, i1] * f[None, :]
        out += amp * (a * (1 - f)[:, None] + b * f[:, None]); total += amp; amp *= persistence
    return out / total

def normal_from_height(h, strength=2.0):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-dx, dy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5

def save_png(name, arr, folder=None, colorspace='sRGB'):
    """arr: (h, w, 3|4) floats 0..1, row 0 = top. Returns a loaded bpy image."""
    folder = folder or TEXDIR; os.makedirs(folder, exist_ok=True)
    h, w = arr.shape[:2]
    rgba = np.concatenate([arr, np.ones((h, w, 1))], axis=2) if arr.shape[2] == 3 else arr
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels.foreach_set(np.flipud(np.clip(rgba, 0, 1)).astype(np.float32).ravel())
    path = os.path.join(folder, name + '.png'); img.filepath_raw = path; img.file_format = 'PNG'; img.save()
    img.colorspace_settings.name = 'Non-Color' if colorspace != 'sRGB' else 'sRGB'
    return img

def planks_tex(name, n, rows, base, var=0.2, seam=0.5, grain=0.10, nails=True, grime=0.0, seed=1, stitches=False):
    """Painted plank texture + matching normal map. Returns (albedo_img, normal_img).
    stitches (Stage 1.47): planks sewn together with withies (the Pomors' 'sewn' boats) -- a row of lashings across
    every seam instead of nails."""
    r = np.random.default_rng(seed); a = np.zeros((n, n, 3)); hgt = np.ones((n, n))
    gn = periodic_noise(n, 8, seed + 3, 4)
    streak = periodic_noise(n, 4, seed + 9, 3)
    rh = n / rows
    for row in range(rows):
        y0, y1 = int(row * rh), int((row + 1) * rh)
        x = -int(r.random() * n * 0.6)
        while x < n:
            ln = int(n * (0.3 + r.random() * 0.45)); k = 1 + (r.random() - 0.5) * var
            tint = np.array(base) * k * (1 + (r.random() - 0.5) * 0.06 * np.array([1, 0.6, 0.3]))
            for xx0 in (x, x - n, x + n):   # wrap horizontally so it tiles
                xa, xb = max(0, xx0), min(n, xx0 + ln)
                if xb <= xa: continue
                yy = np.arange(y0, y1)[:, None]; xx = np.arange(xa, xb)[None, :]
                gr = 1 + grain * (np.sin(xx * 0.045 + yy * 0.7 + r.random() * 6 + gn[y0:y1, xa:xb] * 8) * 0.6 + (gn[y0:y1, xa:xb] - 0.5))
                a[y0:y1, xa:xb] = tint * gr[..., None]
                if xa == xx0 or xa == 0 and xx0 < 0:
                    a[y0:y1, xa:min(n, xa + 2)] *= seam; hgt[y0:y1, xa:min(n, xa + 2)] = 0.3
                if nails and xa == xx0:
                    for ny in (y0 + int(rh * 0.3), y0 + int(rh * 0.7)):
                        for nx in (xa + 6, min(n - 3, xa + ln - 8)):
                            if 0 <= nx < n - 2: a[ny - 1:ny + 2, nx - 1:nx + 2] *= 0.55; hgt[ny - 1:ny + 2, nx - 1:nx + 2] = 0.6
            x += ln
        sh = max(2, int(rh * 0.07))
        a[y0:y0 + sh] *= seam; hgt[y0:y0 + sh] = 0.2
        if stitches:
            step = max(6, n // 48); half = max(2, int(rh * 0.16))
            for sx in range(int(r.random() * step), n - 3, step):
                ya, yb = max(0, y0 - half), min(n, y0 + half)
                a[ya:yb, sx:sx + 2] = a[ya:yb, sx:sx + 2] * 0.45 + np.array([0.20, 0.16, 0.09]) * 0.55
                hgt[ya:yb, sx:sx + 2] = 0.85
        a[y1 - sh:y1] *= 0.9                                    # slight shading at plank bottoms
    a *= (0.92 + 0.16 * streak)[..., None]
    if grime > 0:
        g = np.linspace(0, 1, n)[:, None]; a *= (1 - grime * g ** 2 * (0.6 + 0.8 * periodic_noise(n, 6, seed + 5, 3)))[..., None]
    return save_png(name, a), save_png(name + '_n', normal_from_height(hgt * 0.5 + gn * 0.15, 3.0), colorspace='Non-Color')

def plaster_tex(name, n=512, base=(0.95, 0.93, 0.88), seed=4):
    nz = periodic_noise(n, 6, seed, 5); dirt = periodic_noise(n, 3, seed + 1, 3)
    a = np.ones((n, n, 3)) * np.array(base) * (0.94 + 0.1 * nz)[..., None]
    g = np.linspace(0, 1, n)[:, None]
    a *= (1 - 0.18 * g ** 3 * (0.5 + dirt))[..., None]      # weathering toward the ground
    return save_png(name, a), save_png(name + '_n', normal_from_height(nz, 1.2), colorspace='Non-Color')

def tiles_tex(name, n=512, base=(0.78, 0.36, 0.20), rows=12, cols=10, seed=6):
    """Curved terracotta roof tiles (rows run horizontally)."""
    r = np.random.default_rng(seed); a = np.zeros((n, n, 3)); hgt = np.zeros((n, n))
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    rh, cw = n / rows, n / cols
    for row in range(rows):
        off = (row % 2) * cw / 2
        u = ((xx + off) % cw) / cw; v = ((yy - row * rh) / rh)
        m = (yy >= row * rh) & (yy < (row + 1) * rh)
        bump = np.sin(u * math.pi)                              # barrel tile profile
        shade = 0.72 + 0.32 * bump - 0.18 * v                   # darker under the overlap
        cell = (np.floor((xx + off) / cw) + row * 31).astype(int)
        var = 1 + (np.sin(cell * 12.9898) * 43758.5453 % 1 - 0.5) * 0.18
        a[m] = (np.array(base)[None, :] * (shade * var)[m][:, None])
        hgt[m] = (bump * (1 - v * 0.4))[m]
    a *= (0.94 + 0.12 * periodic_noise(n, 5, seed, 4))[..., None]
    return save_png(name, a), save_png(name + '_n', normal_from_height(hgt, 2.5), colorspace='Non-Color')

def stone_tex(name, n=512, base=(0.72, 0.68, 0.60), rows=8, seed=8, mortar=0.55):
    """Ashlar masonry blocks."""
    r = np.random.default_rng(seed); a = np.zeros((n, n, 3)); hgt = np.ones((n, n))
    nz = periodic_noise(n, 10, seed, 4); rh = n / rows
    for row in range(rows):
        y0, y1 = int(row * rh), int((row + 1) * rh); x = -int(r.random() * n * 0.3)
        while x < n:
            ln = int(n * (0.12 + r.random() * 0.14)); k = 1 + (r.random() - 0.5) * 0.18
            for xx0 in (x, x + n):
                xa, xb = max(0, xx0), min(n, xx0 + ln)
                if xb > xa:
                    a[y0:y1, xa:xb] = np.array(base) * k
                    a[y0:y1, xa:min(n, xa + 3)] *= mortar; hgt[y0:y1, xa:min(n, xa + 3)] = 0
            x += ln
        a[y0:y0 + 3] *= mortar; hgt[y0:y0 + 3] = 0
    a *= (0.88 + 0.24 * nz)[..., None]
    return save_png(name, a), save_png(name + '_n', normal_from_height(hgt * 0.6 + nz * 0.4, 2.0), colorspace='Non-Color')

def flat_noise_tex(name, n, base, amount=0.12, cells=6, seed=10):
    nz = periodic_noise(n, cells, seed, 5)
    return save_png(name, np.ones((n, n, 3)) * np.array(base) * (1 - amount / 2 + amount * nz)[..., None])


# ------------------------------------------------------------------ materials
def material(name, color=(1, 1, 1), img=None, normal=None, normal_strength=0.6, rough=0.8, metal=0.0, emit=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = (*color, 1)
    bsdf.inputs['Roughness'].default_value = rough; bsdf.inputs['Metallic'].default_value = metal
    if img:
        tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = img
        nt.links.new(tn.outputs['Color'], bsdf.inputs['Base Color'])
    if normal:
        tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = normal; tn.image.colorspace_settings.name = 'Non-Color'
        nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = normal_strength
        nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    if emit:
        bsdf.inputs['Emission Color'].default_value = (*emit, 1); bsdf.inputs['Emission Strength'].default_value = 2.0
    return m


# ------------------------------------------------------------------ mesh builder
def rot_matrix(rot):
    return Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')

class MB:
    """Collects geometry, then builds one Blender object. Each face has a material index and smooth flag."""
    def __init__(s): s.v, s.f, s.uv, s.mat, s.sm = [], [], [], [], []; s.custom_normals = None; s.w2 = None   # w2: optional per-vertex (u, v) exported as a second UV map
    def face(s, idx, uvs, m, smooth=True): s.f.append(list(idx)); s.uv.append(list(uvs)); s.mat.append(m); s.sm.append(smooth)
    def add_v(s, p): s.v.append(Vector(p)); return len(s.v) - 1

    def part_faces(s, by=0.013, near=0.0101, rounds=5):
        """Stage 2.35: no two faces of different pieces in the same plane, looking the same way and over one another: drawn by turns, they flicker. The smaller
        of the two is brought out by some millimetres, so that it is always the one seen. Returns how many were moved."""
        import collections
        up = list(range(len(s.v)))
        def root(i):
            while up[i] != i: up[i] = up[up[i]]; i = up[i]
            return i
        for f in s.f:
            for i in f[1:]: up[root(i)] = root(f[0])
        def clip(P, Q):
            out = P
            for i in range(len(Q)):
                a, b = Q[i], Q[(i + 1) % len(Q)]; inp, out = out, []
                if not inp: return 0.0
                t = [(b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) for p in inp]
                for j in range(len(inp)):
                    k = (j + 1) % len(inp)
                    if t[j] >= 0: out.append(inp[j])
                    if (t[j] > 0) != (t[k] > 0) and t[j] != t[k]: u = t[j] / (t[j] - t[k]); out.append((inp[j][0] + u * (inp[k][0] - inp[j][0]), inp[j][1] + u * (inp[k][1] - inp[j][1])))
            return abs(sum(out[i][0] * out[i - 1][1] - out[i - 1][0] * out[i][1] for i in range(len(out)))) / 2
        moved = 0
        for _ in range(rounds):
            F = []; bins = collections.defaultdict(list)
            for k, f in enumerate(s.f):
                P = [s.v[i] for i in f]; n = Vector((0, 0, 0))
                for i in range(1, len(P) - 1): n += (P[i] - P[0]).cross(P[i + 1] - P[0])
                if n.length < 0.006: continue
                area = n.length / 2; n = n.normalized(); d = n.dot(P[0])
                if max(abs(n.dot(p) - d) for p in P) > 0.002: continue
                a = n.cross(Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))).normalized(); b = n.cross(a)
                F.append((k, n, d, area, P, root(f[0]))); bins[(round(n.x * 20), round(n.y * 20), round(n.z * 20), round(d * 50))].append(len(F) - 1)
            push = {}
            for i, (k, n, d, area, P, isl) in enumerate(F):
                a = n.cross(Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))).normalized(); b = n.cross(a); A = [(p.dot(a), p.dot(b)) for p in P]
                key = (round(n.x * 20), round(n.y * 20), round(n.z * 20), round(d * 50))
                for e in (-1, 0, 1):
                    for j in bins.get(key[:3] + (key[3] + e,), ()):
                        if j <= i: continue
                        k2, n2, d2, area2, P2, isl2 = F[j]
                        if isl2 == isl or n.dot(n2) < 0.9998 or abs(d2 - d) > near: continue
                        B = [(p.dot(a), p.dot(b)) for p in P2]
                        if max(x for x, _ in A) < min(x for x, _ in B) or max(x for x, _ in B) < min(x for x, _ in A) or max(y for _, y in A) < min(y for _, y in B) or max(y for _, y in B) < min(y for _, y in A): continue
                        if clip(A, B) > 0.002: q = i if area < area2 else j; push[F[q][0]] = F[q][1]
            if not push: break
            for k, n in push.items():
                for i in s.f[k]: s.v[i] = s.v[i] + n * by
            moved += len(push)
        return moved

    def box(s, c, size, m, rot=(0, 0, 0), uv_scale=None):
        """Axis box. uv_scale (metres per texture tile) gives world-scaled UVs; None = 0..1 per face."""
        R = rot_matrix(rot); hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        P = [Vector(c) + (R @ Vector((x, y, z))) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]
        b = len(s.v); s.v += P
        faces = [((0, 1, 3, 2), size[2], size[1]), ((4, 6, 7, 5), size[1], size[2]), ((0, 4, 5, 1), size[0], size[2]),
                 ((2, 3, 7, 6), size[2], size[0]), ((0, 2, 6, 4), size[1], size[0]), ((1, 5, 7, 3), size[0], size[1])]
        for q, du, dv in faces:
            su, sv = (du / uv_scale, dv / uv_scale) if uv_scale else (1, 1)
            uv = [(0, 0), (su, 0), (su, sv), (0, sv)]
            if uv_scale and q[1] - q[0] == 1: uv = [(b_, a_) for a_, b_ in uv]        # (these two begin upward: courses lie level on every side; Stage 2.26)
            s.face([b + i for i in q], uv, m, False)

    def frame(s, d):
        d = d.normalized(); up = Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((1, 0, 0))
        a = d.cross(up).normalized(); b = a.cross(d).normalized()
        if a.cross(b).dot(d) < 0: b = -b      # keep the winding counter-clockwise so faces point outward
        return a, b

    def cyl(s, p0, p1, r0, r1, m, seg=8, caps=True, uv_scale=None):
        p0, p1 = Vector(p0), Vector(p1); a, b = s.frame(p1 - p0); base = len(s.v); ln = (p1 - p0).length
        for p, r in ((p0, r0), (p1, r1)):
            for i in range(seg):
                ang = i / seg * math.tau; s.v.append(p + (a * math.cos(ang) + b * math.sin(ang)) * r)
        us = (math.tau * max(r0, r1) / uv_scale) if uv_scale else 1; vs = (ln / uv_scale) if uv_scale else ln
        for i in range(seg):
            j = (i + 1) % seg
            s.face([base + i, base + j, base + seg + j, base + seg + i], [(i / seg * us, 0), ((i + 1) / seg * us, 0), ((i + 1) / seg * us, vs), (i / seg * us, vs)], m)
        if caps:
            s.face([base + i for i in reversed(range(seg))], [(0.5 + 0.5 * math.cos(i / seg * math.tau), 0.5 + 0.5 * math.sin(i / seg * math.tau)) for i in reversed(range(seg))], m, False)
            s.face([base + seg + i for i in range(seg)], [(0.5 + 0.5 * math.cos(i / seg * math.tau), 0.5 + 0.5 * math.sin(i / seg * math.tau)) for i in range(seg)], m, False)

    def tube(s, pts, r, m, seg=6, closed_ends=False):
        pts = [Vector(p) for p in pts]; base = len(s.v); n = len(pts)
        rr = r if isinstance(r, (list, tuple)) else [r] * n
        for k, p in enumerate(pts):
            d = (pts[min(k + 1, n - 1)] - pts[max(k - 1, 0)]); a, b = s.frame(d)
            for i in range(seg):
                ang = i / seg * math.tau; s.v.append(p + (a * math.cos(ang) + b * math.sin(ang)) * rr[k])
        for k in range(n - 1):
            for i in range(seg):
                j = (i + 1) % seg; o = base + k * seg
                s.face([o + i, o + j, o + seg + j, o + seg + i], [(i / seg, k * 0.5), ((i + 1) / seg, k * 0.5), ((i + 1) / seg, (k + 1) * 0.5), (i / seg, (k + 1) * 0.5)], m)

    def lathe(s, c, prof, m, seg=12, scale=(1, 1, 1), rot=(0, 0, 0), uv_v=1.0, outward=False):
        """Surface of revolution about Z. Faces point outward where the profile rises; with outward=True
        they also point outward (away from the axis) where it descends, e.g. a skirt traced downward."""
        R = rot_matrix(rot); base = len(s.v)
        for (r, z) in prof:
            for i in range(seg + 1):
                ang = i / seg * math.tau
                s.v.append(Vector(c) + R @ Vector((math.cos(ang) * r * scale[0], math.sin(ang) * r * scale[1], z * scale[2])))
        n = len(prof)
        for k in range(n - 1):
            for i in range(seg):
                o = base + k * (seg + 1)
                idx = [o + i, o + i + 1, o + seg + 2 + i, o + seg + 1 + i]
                uvs = [(i / seg, k / (n - 1) * uv_v), ((i + 1) / seg, k / (n - 1) * uv_v), ((i + 1) / seg, (k + 1) / (n - 1) * uv_v), (i / seg, (k + 1) / (n - 1) * uv_v)]
                if outward and prof[k + 1][1] < prof[k][1]:
                    idx.reverse(); uvs.reverse()
                s.face(idx, uvs, m)

    def torus(s, c, R_, r, m, seg=12, rs=5, arc=math.tau, rot=(0, 0, 0)):
        Rm = rot_matrix(rot); base = len(s.v); closed = arc >= math.tau; n = seg if closed else seg + 1
        for i in range(n):
            u = i / seg * arc
            for j in range(rs):
                v = j / rs * math.tau
                s.v.append(Vector(c) + Rm @ Vector(((R_ + r * math.cos(v)) * math.cos(u), (R_ + r * math.cos(v)) * math.sin(u), r * math.sin(v))))
        for i in range(seg):
            i2 = (i + 1) % n if closed else i + 1
            for j in range(rs):
                j2 = (j + 1) % rs
                s.face([base + i * rs + j, base + i2 * rs + j, base + i2 * rs + j2, base + i * rs + j2], [(i / seg, j / rs), ((i + 1) / seg, j / rs), ((i + 1) / seg, (j + 1) / rs), (i / seg, (j + 1) / rs)], m)

    def blob(s, c, radii, m, subdiv=1, seed=0, jitter=0.12):
        """Lumpy ellipsoid (icosphere) for foliage/rocks. Records outward 'fluffy' normals from its centre."""
        t = (1 + 5 ** 0.5) / 2
        verts = [Vector(v).normalized() for v in [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]]
        faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
        for _ in range(subdiv):
            cache = {}; nf = []
            def mid(a, b):
                k = (min(a, b), max(a, b))
                if k not in cache: verts.append((verts[a] + verts[b]).normalized()); cache[k] = len(verts) - 1
                return cache[k]
            for a, b, cc in faces:
                ab, bc, ca = mid(a, b), mid(b, cc), mid(cc, a); nf += [(a, ab, ca), (b, bc, ab), (cc, ca, bc), (ab, bc, ca)]
            faces = nf
        r = np.random.default_rng(seed); base = len(s.v); C = Vector(c)
        for v in verts:
            k = 1 + (r.random() - 0.5) * 2 * jitter
            s.v.append(C + Vector((v.x * radii[0], v.y * radii[1], v.z * radii[2])) * k)
            if s.custom_normals is not None: s.custom_normals.append(v.copy())
        for a, b, cc in faces:
            s.face([base + a, base + b, base + cc], [(0.5 + verts[i].x * 0.5, 0.5 + verts[i].z * 0.5) for i in (a, b, cc)], m)

    def grid(s, rows, m, uvs=None):
        base = len(s.v); nr, nc = len(rows), len(rows[0])
        for row in rows: s.v += [Vector(p) for p in row]
        for i in range(nr - 1):
            for j in range(nc - 1):
                o = base + i * nc + j
                uv = uvs(i, j) if uvs else [(i / (nr - 1), j / (nc - 1)), ((i + 1) / (nr - 1), j / (nc - 1)), ((i + 1) / (nr - 1), (j + 1) / (nc - 1)), (i / (nr - 1), (j + 1) / (nc - 1))]
                s.face([o, o + nc, o + nc + 1, o + 1], uv, m)

    def build(s, name, mats, parent=None, smooth=False, collection=None):
        me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in s.v], [], s.f)
        uvl = me.uv_layers.new(name='UVMap')
        for fi, poly in enumerate(me.polygons):
            for k, loop in enumerate(poly.loop_indices):
                uvl.data[loop].uv = s.uv[fi][k] if k < len(s.uv[fi]) else (0, 0)
            poly.material_index = s.mat[fi]; poly.use_smooth = s.sm[fi] or smooth
        if s.w2 is not None:
            lv = [0] * len(me.loops); me.loops.foreach_get('vertex_index', lv)
            flat = []
            for vi in lv: flat.extend(s.w2[vi] if vi < len(s.w2) else (0.0, 0.0))
            me.uv_layers.new(name='UV2')
            me.uv_layers['UV2'].data.foreach_set('uv', flat)
        for m in mats: me.materials.append(m)
        me.validate(); me.update()
        if s.custom_normals is not None and len(s.custom_normals) == len(me.vertices):
            try:
                me.normals_split_custom_set_from_vertices([tuple(n) for n in s.custom_normals])
            except Exception as e:
                print('custom normals skipped:', e)
        ob = bpy.data.objects.new(name, me); (collection or bpy.context.collection).objects.link(ob)
        if parent: ob.parent = parent
        return ob

def empty(name, loc, parent=None):
    e = bpy.data.objects.new(name, None); e.location = loc; bpy.context.collection.objects.link(e)
    if parent: e.parent = parent
    return e

def export_glb(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True, export_apply=False,
                              export_image_format='AUTO', export_materials='EXPORT')
    print('EXPORTED', path)
