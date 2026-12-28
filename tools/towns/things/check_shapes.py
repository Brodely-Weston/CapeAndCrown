"""Stage 2.46: is everything of a piece? For each thing in a .glb (a culture's things, a kit, the props of the shores): parts that touch nothing on the way to the ground (fruit in the air, a branch short of its trunk), parts wholly under the ground,
and faces that lie in one another and can be seen (they flicker).      python3 check_shapes.py <files.glb ...> [--gap=.012] [--only=name] [--all]"""
import os, sys, json, struct, ctypes, subprocess, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); SO = '/tmp/shapes_%d.so' % int(os.path.getmtime(os.path.join(HERE, 'shapes.c')))
if not os.path.exists(SO): subprocess.check_call(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', '-o', SO, os.path.join(HERE, 'shapes.c'), '-lm'])
C = ctypes.CDLL(SO); F = ctypes.POINTER(ctypes.c_float); I = ctypes.POINTER(ctypes.c_int); C.apart.argtypes = [F, I, ctypes.c_int, ctypes.c_float, F]; C.doubled.argtypes = [F, ctypes.c_int, ctypes.c_float, ctypes.c_float, F, ctypes.c_int]
DT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}


def glb(path):
    """-> [(name, [(material, tris (n,3,3) in Godot's axes: y up)])], a mesh by its own origin."""
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); B = b[28 + n:]
    def acc(i):
        a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; d = np.dtype(DT[a['componentType']]); k = NC[a['type']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride', 0) or d.itemsize * k
        r = np.lib.stride_tricks.as_strided(np.frombuffer(B, np.uint8, (a['count'] - 1) * st + d.itemsize * k, o), (a['count'], d.itemsize * k), (st, 1)).copy().view(d).reshape(a['count'], k); return r
    out = []
    for nd in J['nodes']:
        if 'mesh' not in nd: continue
        S = []
        for p in J['meshes'][nd['mesh']]['primitives']:
            P = acc(p['attributes']['POSITION']).astype(np.float32)
            if 'scale' in nd and J['accessors'][p['attributes']['POSITION']]['componentType'] != 5126: P = P * np.array(nd['scale'], np.float32)
            ix = acc(p['indices']).ravel().astype(int) if 'indices' in p else np.arange(len(P)); m = J['materials'][p['material']] if 'material' in p else {}; S.append((m.get('name', '?'), P[ix].reshape(-1, 3, 3)))
        out.append((nd['name'], S))
    return out


def parts(T):
    """Which of its triangles hang together by their corners."""
    q = np.round(T.reshape(-1, 3) / .0012).astype(np.int64); _, k = np.unique(q, axis=0, return_inverse=True); k = k.reshape(-1, 3); up = np.arange(k.max() + 1)
    while True:
        m = up[k].min(1); new = up.copy(); [np.minimum.at(new, k[:, i], m) for i in range(3)]; new = new[new]
        if (new == up).all(): break
        up = new
    return np.unique(up[k[:, 0]], return_inverse=True)[1]


def check(S, gap=.012, wall=False, hang=False, far=1.0):
    T = np.concatenate([t for _, t in S]); mat = np.concatenate([[i] * len(t) for i, (_, t) in enumerate(S)]); a = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1); T = T[a > 1e-7]; mat = mat[a > 1e-7]
    w = parts(T); o = np.argsort(w, kind='stable'); T = np.ascontiguousarray(T[o]); w = w[o]; mat = mat[o]; c = w[-1] + 1; at = np.searchsorted(w, np.arange(c + 1)).astype(np.int32); D = np.zeros((c, c), np.float32)
    C.apart(T.ctypes.data_as(F), at.ctypes.data_as(I), int(c), far, D.ctypes.data_as(F))
    lo = np.array([T[at[i]:at[i + 1]].min((0, 1)) for i in range(c)]); hi = np.array([T[at[i]:at[i + 1]].max((0, 1)) for i in range(c)])
    on = lo[:, 1] < .02
    if wall: on |= lo[:, 2] < lo[:, 2].min() + .03
    if hang or not on.any(): on |= hi[:, 1] > hi[:, 1].max() - .02
    while True:
        new = on | (D[:, on] < gap).any(1)
        if (new == on).all(): break
        on = new
    loose = []
    off = np.where(~on)[0]; seen = set()
    for i in off:                                             # by clusters that hang together among themselves
        if i in seen: continue
        g = {i}; st = [i]
        while st: j = st.pop(); [(g.add(k), st.append(k)) for k in off if k not in g and D[j, k] < gap]
        seen |= g; G = sorted(g); loose.append((float(D[np.ix_(G, np.where(on)[0])].min()), len(G), S[mat[at[G[0]]]][0], np.round((lo[G].min(0) + hi[G].max(0)) / 2, 2).tolist(), np.round(hi[G].max(0) - lo[G].min(0), 2).tolist()))
    under = [(np.round(lo[i], 2).tolist(), np.round(hi[i], 2).tolist()) for i in range(c) if hi[i][1] < .004] if not hang else []
    buf = np.zeros(3 * 400, np.float32); n = C.doubled(T.ctypes.data_as(F), len(T), .0035, .0004, buf.ctypes.data_as(F), 400); d = [(float(buf[3 * i + 2]), S[mat[int(buf[3 * i])]][0], np.round(T[int(buf[3 * i])].mean(0), 2).tolist(), np.round(T[int(buf[3 * i + 1])].mean(0), 2).tolist()) for i in range(n)]
    return loose, under, d, c, len(T)


if __name__ == '__main__':
    A = dict(a[2:].split('=') if '=' in a else (a[2:], '1') for a in sys.argv[1:] if a[:2] == '--'); tot = [0, 0, 0, 0]
    for f in [a for a in sys.argv[1:] if a[:2] != '--']:
        kinds = {}
        for j in os.listdir(os.path.join(HERE, '../../../godot/data/town_things')):
            for t in json.load(open(os.path.join(HERE, '../../../godot/data/town_things', j)))['things'].values(): kinds[(t['file'], t['node'])] = t['kind']
        for name, S in glb(f):
            if 'only' in A and A['only'] not in name: continue
            k = kinds.get((os.path.basename(f)[:-4], name), 'free'); L, U, D, c, n = check(S, float(A.get('gap', .012)), k in ('wall', 'hang'), k in ('lamp', 'hang')); tot[0] += 1; tot[1] += bool(L); tot[2] += bool(U); ar = sum(d[0] for d in D); tot[3] += ar > .004
            if L or U or ar > .004: print('%-12s %-26s %-5s %s%s%s' % (os.path.basename(f)[:-4], name, k, 'LOOSE ' + ' '.join('%.0fmm x%d %s@%s' % (l[0] * 1000, l[1], l[2], l[3]) for l in sorted(L, reverse=True)[:4]) + ('+%d ' % (len(L) - 4) if len(L) > 4 else ' ') if L else '', 'UNDER %d ' % len(U) if U else '', 'FLICKER %.0f cm2 %s@%s' % (ar * 1e4, max(D)[1], max(D)[2]) if ar > .004 else ''))
    print('%d things: %d with loose parts, %d with parts under the ground, %d that flicker' % tuple(tot))
