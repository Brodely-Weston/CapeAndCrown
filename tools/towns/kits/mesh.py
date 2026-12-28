"""Stage 2.32: meshes for the culture kits, in plain Python (no Blender needed), and the .glb files they are kept in.

Metres, x to the right of someone facing the building, the front toward -y, z up (as tools/blender/build_town_kit.py has it).
Texture coordinates come by themselves: every material knows how many metres one repeat of its picture covers (materials.py)."""
import math, json, struct
import numpy as np
from materials import MATS

TAU = math.tau


def rotm(rot):
    rx, ry, rz = rot
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    return np.array([[cz * cy, cz * sy * sx - sz * cx, cz * sy * cx + sz * sx], [sz * cy, sz * sy * sx + cz * cx, sz * sy * cx - cz * sx], [-sy, cy * sx, cy * cx]])


class Mesh:
    def __init__(s):
        s.t = {}                                  # material -> [positions, normals, uvs] of triangles
        s.R = np.eye(3); s.o = np.zeros(3); s.stack = []

    # ---- a frame of its own for what is drawn next
    def at(s, x=0.0, y=0.0, z=0.0, rz=0.0):
        s.stack.append((s.R, s.o)); s.o = s.o + s.R @ np.array([x, y, z], float); s.R = s.R @ rotm((0, 0, rz)); return s
    def __enter__(s): return s
    def __exit__(s, *a): s.R, s.o = s.stack.pop()

    def _put(s, mat, P, N, U):
        if mat not in MATS: raise KeyError('no such material: ' + mat)
        e = s.t.setdefault(mat, ([], [], [])); e[0].append((s.R @ P.T).T + s.o); e[1].append((s.R @ N.T).T); e[2].append(U)

    # ---- faces
    def poly(s, pts, mat, uv=None, n=None, both=False):
        """A flat face, seen from the side on which its points run anticlockwise. n: a normal for each point (a rounded surface)."""
        P = np.array(pts, float); k = len(P); nn = np.zeros(3)
        for i in range(k): nn += np.cross(P[i], P[(i + 1) % k])
        l = np.linalg.norm(nn)
        if l < 1e-9: return
        nn /= l; N = np.tile(nn, (k, 1)) if n is None else np.array(n, float)
        if uv is None:
            sc = MATS[mat].get('m', 2.0)
            if abs(nn[2]) > 0.9: U = P[:, :2] / sc
            else:
                h = np.array([-nn[1], nn[0], 0]); h /= np.linalg.norm(h); up = np.cross(nn, h)
                U = np.stack([P @ h, P @ up], 1) / sc
            U = np.stack([U[:, 0], -U[:, 1]], 1)
        else: U = np.stack([np.array(uv, float)[:, 0], -np.array(uv, float)[:, 1]], 1)
        ix = [j for i in range(1, k - 1) for j in (0, i, i + 1)]
        s._put(mat, P[ix], N[ix], U[ix])
        if both: ix = [j for i in range(1, k - 1) for j in (0, i + 1, i)]; s._put(mat, P[ix], -N[ix], U[ix])

    def box(s, c, size, mat, rot=None, skip=''):
        """skip: faces left out, of 'x' -x, 'X' +x, 'y', 'Y', 'z', 'Z'."""
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2; R = rotm(rot) if rot else None; c = np.array(c, float); sc = MATS[mat].get('m', 2.0)
        F = {'x': ((-hx, hy, -hz), (-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), 1, 2), 'X': ((hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz), (hx, -hy, hz), 1, 2),
             'y': ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz), 0, 2), 'Y': ((hx, hy, -hz), (-hx, hy, -hz), (-hx, hy, hz), (hx, hy, hz), 0, 2),
             'z': ((-hx, hy, -hz), (hx, hy, -hz), (hx, -hy, -hz), (-hx, -hy, -hz), 0, 1), 'Z': ((-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz), 0, 1)}
        g = MATS[mat].get('grain')                # (a board's grain runs along it)
        for k, (a, b, d, e, u, v) in F.items():
            if k in skip: continue
            Q = np.array([a, b, d, e], float); W = Q + c if R is None else Q
            U = np.stack([W[:, u] / sc, W[:, v] / sc], 1)
            if g and size[v] > size[u]: U = U[:, ::-1]
            if R is not None: Q = (R @ Q.T).T
            s.poly(Q + c, mat, U)

    def quad(s, a, b, c, d, mat, uv=None, both=False): s.poly([a, b, c, d], mat, uv, None, both)

    # ---- turned things
    def cyl(s, p0, p1, r0, r1, mat, seg=8, caps=True):
        p0, p1 = np.array(p0, float), np.array(p1, float); d = p1 - p0; L = np.linalg.norm(d)
        if L < 1e-6: return
        d /= L; a = np.cross(d, [0, 0, 1.0]) if abs(d[2]) < 0.9 else np.cross(d, [1.0, 0, 0]); a /= np.linalg.norm(a); b = np.cross(d, a); sc = MATS[mat].get('m', 2.0)
        A = [math.cos(TAU * i / seg) * a + math.sin(TAU * i / seg) * b for i in range(seg + 1)]; rm = max(r0, r1); rep = max(1, round(TAU * rm / sc)) / seg; sl = (r0 - r1) / L
        for i in range(seg):
            q = [p0 + A[i] * r0, p0 + A[i + 1] * r0, p1 + A[i + 1] * r1, p1 + A[i] * r1]; n = [(A[j] + d * sl) / math.hypot(1, sl) for j in (i, i + 1, i + 1, i)]
            u = [(i * rep, 0), ((i + 1) * rep, 0), ((i + 1) * rep, L / sc), (i * rep, L / sc)]
            if r1 < 1e-4: q, n, u = q[:3], n[:3], u[:3]
            s.poly(q, mat, [(x, y) for x, y in u], n)
        if caps:
            if r0 > 1e-3: s.poly([p0 + A[i] * r0 for i in range(seg, 0, -1)], mat)
            if r1 > 1e-3: s.poly([p1 + A[i] * r1 for i in range(seg)], mat)

    def lathe(s, c, prof, mat, seg=12, scale=(1, 1), arc=(0.0, TAU), sharp=0.6, flat=False, flute=None):
        """prof: [(radius, height)] from below; turned about a line straight up through c. flute(angle) -> a factor for the radius."""
        c = np.array(c, float); sc = MATS[mat].get('m', 2.0); n = len(prof); full = abs(arc[1] - arc[0] - TAU) < 1e-6; rm = max(p[0] for p in prof); rep = max(1, round(rm * abs(arc[1] - arc[0]) / sc)) / seg
        seglen = [0.0]; sn = []
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
            l = math.hypot(r1 - r0, z1 - z0); seglen.append(seglen[-1] + l); sn.append((z1 - z0, r0 - r1) if l < 1e-9 else ((z1 - z0) / l, (r0 - r1) / l))
        def nrm(k, j):                           # the slope's normal at point j of segment k, rounded where the profile bends little
            a = sn[k]
            for q in ((k - 1) if j == k else (k + 1),):
                if 0 <= q < len(sn) and a[0] * sn[q][0] + a[1] * sn[q][1] > sharp: a = (a[0] + sn[q][0], a[1] + sn[q][1])
            l = math.hypot(*a) or 1.0; return a[0] / l, a[1] / l
        ang = [arc[0] + (arc[1] - arc[0]) * i / seg for i in range(seg + 1)]; f = [flute(a) if flute else 1.0 for a in ang]
        for k in range(n - 1):
            (r0, z0), (r1, z1) = prof[k], prof[k + 1]; n0, n1 = nrm(k, k), nrm(k, k + 1)
            for i in range(seg):
                P = []; N = []; U = []
                for (r, z, nn, j, v) in ((r0, z0, n0, i, seglen[k]), (r0, z0, n0, i + 1, seglen[k]), (r1, z1, n1, i + 1, seglen[k + 1]), (r1, z1, n1, i, seglen[k + 1])):
                    if r < 1e-4 and P and np.allclose(P[-1], c + [0, 0, z]): continue
                    a = ang[j]; P.append(c + np.array([r * f[j] * math.cos(a) * scale[0], r * f[j] * math.sin(a) * scale[1], z])); am = a if not flat else (ang[i] + ang[i + 1]) / 2
                    q = np.array([nn[0] * math.cos(am) / scale[0], nn[0] * math.sin(am) / scale[1], nn[1]]); N.append(q / (np.linalg.norm(q) or 1)); U.append((j * rep, v / sc))
                if len(P) >= 3: s.poly(P, mat, U, None if flute else N)
        # Stage 2.47: a small thing turned on the lathe (a jar, a bell, a finial, a chimney's hood) is not left open: one could see into it, and out of its other side
        if full and rm < 0.75 and prof[-1][1] >= prof[0][1]:
            for (r, z), up in ((prof[0], 0), (prof[-1], 1)):
                if r > 0.02: s.poly([c + np.array([r * f[i] * math.cos(ang[i]) * scale[0], r * f[i] * math.sin(ang[i]) * scale[1], z]) for i in (range(seg) if up else range(seg - 1, -1, -1))], mat)

    def tube(s, pts, r, mat, seg=6):
        P = [np.array(p, float) for p in pts]; R = r if isinstance(r, (list, tuple)) else [r] * len(P)
        # Stage 2.46: one skin from end to end, mitred at the bends (it had been a row of straight pieces, with a gap to be seen through at every bend of a trunk)
        D = [(b - a) / max(np.linalg.norm(b - a), 1e-9) for a, b in zip(P, P[1:])]; T = [D[0]] + [(a + b) / max(np.linalg.norm(a + b), 1e-6) for a, b in zip(D, D[1:])] + [D[-1]]; sc = MATS[mat].get('m', 2.0); rep = max(1, round(TAU * max(R) / sc)) / seg
        x = np.cross(D[0], [0, 0, 1.0]) if abs(D[0][2]) < .9 else np.cross(D[0], [1.0, 0, 0]); x /= np.linalg.norm(x); rings = []; L = [0.0]
        for i, p in enumerate(P):
            d = D[min(i, len(D) - 1)]; x = x - d * (x @ d); x /= np.linalg.norm(x); y = np.cross(d, x); ring = []
            for j in range(seg + 1):
                e = math.cos(TAU * j / seg) * x + math.sin(TAU * j / seg) * y; q = e * R[i]; m = T[i]; k = m @ d; q = q - d * ((q @ m) / k if abs(k) > .3 else 0); ring.append((p + q, e))
            rings.append(ring); i and L.append(L[-1] + float(np.linalg.norm(P[i] - P[i - 1])))
        for i in range(len(P) - 1):
            for j in range(seg):
                (a, na), (b, nb), (c, nc), (e, ne) = rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j]; q, n, u = [a, b, c, e], [na, nb, nc, ne], [(j * rep, L[i] / sc), ((j + 1) * rep, L[i] / sc), ((j + 1) * rep, L[i + 1] / sc), (j * rep, L[i + 1] / sc)]
                if R[i + 1] < 1e-4: q, n, u = q[:3], n[:3], u[:3]
                s.poly(q, mat, u, n)
        if R[0] > 1e-3: s.poly([rings[0][j][0] for j in range(seg, 0, -1)], mat)
        if R[-1] > 1e-3: s.poly([rings[-1][j][0] for j in range(seg)], mat)

    def torus(s, c, R_, r, mat, seg=16, rs=5, arc=(0.0, TAU), up='y'):
        """A ring (or part of one); up: the line it is turned about."""
        ax = {'y': lambda a: np.array([math.cos(a), 0, math.sin(a)]), 'z': lambda a: np.array([math.cos(a), math.sin(a), 0]), 'x': lambda a: np.array([0, math.cos(a), math.sin(a)])}[up]
        w = {'y': np.array([0, -1.0, 0]), 'z': np.array([0, 0, 1.0]), 'x': np.array([1.0, 0, 0])}[up]; c = np.array(c, float); sc = MATS[mat].get('m', 2.0)
        for i in range(seg):
            a, b = [arc[0] + (arc[1] - arc[0]) * (i + e) / seg for e in (0, 1)]
            for j in range(rs):
                P = []; N = []
                for (g, q) in ((a, j), (b, j), (b, j + 1), (a, j + 1)): t = TAU * q / rs; n = ax(g) * math.cos(t) + w * math.sin(t); P.append(c + ax(g) * R_ + n * r); N.append(n)
                u = [(R_ * a / sc, j / rs * 0.3), (R_ * b / sc, j / rs * 0.3), (R_ * b / sc, (j + 1) / rs * 0.3), (R_ * a / sc, (j + 1) / rs * 0.3)]
                k = np.cross(P[1] - P[0], P[3] - P[0])
                if k @ N[0] < 0: P.reverse(); N.reverse(); u.reverse()
                s.poly(P, mat, u, N)

    def blob(s, c, r, mat, seg=8, rough=0.0, seed=0):
        """An egg; rough: how uneven."""
        rng = np.random.RandomState(abs(int(seed * 7)) + 1); rx, ry, rz = r if isinstance(r, (tuple, list)) else (r, r, r); c = np.array(c, float); m = max(3, seg // 2); sc = MATS[mat].get('m', 2.0)
        J = 1 + rough * (rng.rand(m + 1, seg + 1) - 0.5) * 2; J[:, seg] = J[:, 0]; J[0] = J[0, 0]; J[m] = J[m, 0]
        def pt(i, j): p = math.pi * i / m - math.pi / 2; a = TAU * j / seg; q = np.array([math.cos(p) * math.cos(a), math.cos(p) * math.sin(a), math.sin(p)]); return c + q * J[i, j] * (rx, ry, rz), q / (rx, ry, rz) / np.linalg.norm(q / (rx, ry, rz)), (j / seg * TAU * rx / sc, i / m * math.pi * rz / sc)
        for i in range(m):
            for j in range(seg):
                Q = [pt(i, j), pt(i, j + 1), pt(i + 1, j + 1), pt(i + 1, j)]
                if i == 0: Q = [Q[0], Q[2], Q[3]]
                elif i == m - 1: Q = Q[:3]
                s.poly([q[0] for q in Q], mat, [q[2] for q in Q], [q[1] for q in Q])

    def grid(s, G, mat, uv, both=False, smooth=True):
        """A surface through rows of points G[i][j]; uv(i, j)."""
        G = np.array(G, float); a, b = G.shape[:2]; N = np.zeros_like(G)
        for i in range(a - 1):
            for j in range(b - 1): n = np.cross(G[i, j + 1] - G[i, j], G[i + 1, j] - G[i, j]) + np.cross(G[i + 1, j] - G[i + 1, j + 1], G[i, j + 1] - G[i + 1, j + 1]); [N.__setitem__(q, N[q] + n) for q in ((i, j), (i + 1, j), (i, j + 1), (i + 1, j + 1))]
        L = np.linalg.norm(N, axis=2, keepdims=True); L[L < 1e-9] = 1; N /= L
        for i in range(a - 1):
            for j in range(b - 1):
                k = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; P = [G[q] for q in k]
                keep = [q for q in range(4) if not np.allclose(P[q], P[q - 1], atol=1e-5)]
                if len(keep) >= 3: s.poly([P[q] for q in keep], mat, [uv(*k[q]) for q in keep], [N[k[q]] for q in keep] if smooth else None, both)

    # ---- counting and keeping
    def tris(s): return sum(len(p) for e in s.t.values() for p in e[0]) // 3
    def bounds(s): A = np.concatenate([p for e in s.t.values() for p in e[0]]); return A.min(0), A.max(0)
    def empty(s): return not s.t


# ============================================================================ .glb
def write_glb(path, groups, tex_dir='textures/'):
    """groups: {type: [(name, Mesh)]}: an empty node for each type, its buildings under it. Pictures are not packed in: every kit points at the same few beside it."""
    J = {'asset': {'version': '2.0', 'generator': 'Cape & Crown tools/towns/kits'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'materials': [], 'accessors': [], 'bufferViews': [], 'buffers': [{}],
         'extensionsUsed': ['KHR_mesh_quantization', 'EXT_texture_webp']}      # (Godot reads whole numbers for places and normals well enough, but turns a file away that says it must)
    buf = bytearray(); mi = {}; ti = {}
    def view(b, target, stride=None):
        while len(buf) % 4: buf.append(0)
        v = {'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(b), 'target': target}
        if stride: v['byteStride'] = stride
        buf.extend(b); J['bufferViews'].append(v); return len(J['bufferViews']) - 1
    def acc(b, typ, ct, n, target, stride=None, **k): J['accessors'].append(dict({'bufferView': view(b, target, stride), 'componentType': ct, 'count': n, 'type': typ}, **k)); return len(J['accessors']) - 1
    def tex(f):
        if f not in ti:
            J.setdefault('images', []).append({'uri': tex_dir + f, 'mimeType': 'image/webp'}); J.setdefault('samplers', [{'magFilter': 9729, 'minFilter': 9987, 'wrapS': 10497, 'wrapT': 10497}]); J.setdefault('textures', []).append({'sampler': 0, 'extensions': {'EXT_texture_webp': {'source': len(J['images']) - 1}}}); ti[f] = len(J['textures']) - 1
        return ti[f]
    def mat(n):
        if n not in mi:
            d = MATS[n]; p = {'baseColorFactor': [((c + 0.055) / 1.055) ** 2.4 if c > 0.04 else c / 12.92 for c in (d['c'] if not d.get('tex') else (1, 1, 1))] + [1], 'metallicFactor': d.get('metal', 0.0), 'roughnessFactor': d.get('rough', 0.9)}; m = {'name': n, 'pbrMetallicRoughness': p}
            if d.get('tex'):
                p['baseColorTexture'] = {'index': tex(d['tex'] + '.webp')}
                if d.get('n'): m['normalTexture'] = {'index': tex(d['tex'] + '_n.webp'), 'scale': d['n']}
            J['materials'].append(m); mi[n] = len(J['materials']) - 1
        return mi[n]
    for g in groups: J['scenes'][0]['nodes'].append(len(J['nodes'])); J['nodes'].append({'name': g.capitalize(), 'children': []})
    top = {g: J['nodes'][i] for i, g in enumerate(groups)}
    for g, name, me in [(g, *o) for g, l in groups.items() for o in l]:
        if me.empty(): continue
        prims = []
        A = lambda p: np.stack([p[:, 0], p[:, 2], -p[:, 1]], 1)                                   # z up -> y up
        for mn, (Ps, Ns, Us) in me.t.items():
            P = np.round(A(np.concatenate(Ps)), 3).astype(np.float32); N = np.round(np.clip(A(np.concatenate(Ns)), -1, 1) * 127).astype(np.int8); U = np.round(np.concatenate(Us), 3).astype(np.float32)
            key = np.concatenate([np.round(P * 1000).astype(np.int64), N.astype(np.int64), np.round(U * 1000).astype(np.int64)], 1); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)
            P, N, U = P[first], N[first], U[first]; n = len(P); N4 = np.zeros((n, 4), np.int8); N4[:, :3] = N
            tri = inv.reshape(-1, 3); tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
            if not len(tri): continue
            pr = {'attributes': {'POSITION': acc(P.tobytes(), 'VEC3', 5126, n, 34962, min=[float(x) for x in P.min(0)], max=[float(x) for x in P.max(0)]), 'NORMAL': acc(N4.tobytes(), 'VEC3', 5120, n, 34962, 4, normalized=True), 'TEXCOORD_0': acc(U.tobytes(), 'VEC2', 5126, n, 34962)}, 'material': mat(mn)}
            it = np.uint16 if n < 65535 else np.uint32; pr['indices'] = acc(tri.astype(it).tobytes(), 'SCALAR', 5123 if it is np.uint16 else 5125, tri.size, 34963); prims.append(pr)
        J['meshes'].append({'name': name, 'primitives': prims}); J['nodes'].append({'name': name, 'mesh': len(J['meshes']) - 1}); top[g]['children'].append(len(J['nodes']) - 1)
    while len(buf) % 4: buf.append(0)
    J['buffers'][0]['byteLength'] = len(buf); j = json.dumps(J, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    with open(path, 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(buf))); f.write(struct.pack('<II', len(j), 0x4E4F534A)); f.write(j); f.write(struct.pack('<II', len(buf), 0x004E4942)); f.write(buf)
    return len(buf)
