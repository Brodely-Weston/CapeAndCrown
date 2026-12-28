"""Stage 2.46: the outer side of every hull that can be armoured, measured from her model: how far out her planking is, every quarter metre along and every hand up, from a little under the water to her rail; and where her
gun ports are, which are kept open. Armour is laid on it (godot/scripts/ship_gear.gd).      python3 tools/ships_sides.py -> godot/data/hull_sides.json      (after a ship's model has been made or changed)"""
import os, sys, json, struct, base64, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'towns', 'things')); import check_shapes as K
G = os.path.join(HERE, '..', 'godot'); S = json.load(open(os.path.join(G, 'data', 'ships.json'))); DZ, DY, LOW = .25, .10, -.5


def quat(q): x, y, z, w = q; return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def world(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); X = {}
    def go(i, R, o):
        d = J['nodes'][i]; r = quat(d.get('rotation', [0, 0, 0, 1])) * np.array(d.get('scale', [1, 1, 1])); t = np.array(d.get('translation', [0, 0, 0])); R2, o2 = R @ r, R @ t + o; X.setdefault(d['name'], (R2, o2)); [go(c, R2, o2) for c in d.get('children', [])]
    [go(i, np.eye(3), np.zeros(3)) for i in J['scenes'][0]['nodes']]; return X


def fair(W, rail, mid, z0):
    """Her sheer as one fair curve, and her side whole under it: where something in the way (a channel, a port's lid) had hidden it, what is on either side of that is carried across. -> W, the sheer in cm"""
    nz, ny = W.shape; q = np.minimum(np.array(rail) / 100., mid + .95); x = np.linspace(-1, 1, nz); ok = np.array(rail) > 30; ok &= q > mid - .5
    for _ in range(4):
        p = np.polyfit(x[ok], q[ok], 4); d = q - np.polyval(p, x); ok2 = ok & (d > -.12) & (d < .30)
        if ok2.sum() < nz // 4: break
        ok = ok2
    s = np.minimum(np.polyval(p, x), mid + .95); lo, hi = np.where(ok)[0][[0, -1]]; s[:lo] = s[lo]; s[hi:] = s[hi]; W = W.copy()
    for j in range(min(ny, int((s.max() - LOW) / DY) + 3)):
        g = np.where(W[:, j] > 0)[0]
        if len(g) < 4: continue
        for a, b in zip(g, g[1:]):
            if 1 < b - a <= 10: W[a + 1:b, j] = np.interp(np.arange(a + 1, b), (a, b), W[[a, b], j])
        for i in np.where(W[:, j] == 0)[0]:                    # and up to the sheer from below
            if j > 0 and W[i, j - 1] > 0 and LOW + (j - 1) * DY < s[i] + .1: W[i, j] = W[i, j - 1]
    from numpy.lib.stride_tricks import sliding_window_view as sw
    V = np.pad(W, ((3, 3), (0, 0)), mode='edge'); m = np.median(sw(V, 7, 0), -1); W = np.where((W > 0) & (m > 0) & (abs(W - m) > .07), m, W); return W, np.round(s * 100).astype(int)


out = {}
for id, st in S.items():
    if id[0] == '_' or not st['slots'].get('armor'): continue
    f = os.path.join(G, 'assets', 'models', st.get('model', 'caravel') + '.glb'); X = world(f); T = []; ports = []
    for name, P in K.glb(f):
        if name not in X: continue
        R, o = X[name]
        if name == 'Hull': T += [(t @ R.T + o) for m, t in P if m.startswith(('Hull', 'Timber', 'Wood', 'Plank'))] or [t @ R.T + o for m, t in P]
        elif name.startswith('GunPort_') and P: q = np.concatenate([t @ R.T + o for m, t in P]).reshape(-1, 3); ports.append([np.sign(q[:, 0].mean()) if abs(q[:, 0].mean()) > .3 else 0, *q[:, 2:0:-1].min(0), *q[:, 2:0:-1].max(0)])
    if not T: print(id, 'no hull'); continue
    T = np.concatenate(T); N = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); L = np.linalg.norm(N, axis=1); ok = L > 1e-9; T, N = T[ok], N[ok] / L[ok, None]; c = T.mean(1); ok = (N[:, 0] * np.sign(c[:, 0]) > .25) & (T[:, :, 1].max(1) > LOW); T = T[ok]; T[:, :, 0] = abs(T[:, :, 0]); z0 = T[:, :, 2].min(); nz = int((T[:, :, 2].max() - z0) / DZ) + 1; ny = int((min(T[:, :, 1].max(), 12) - LOW) / DY) + 1; A = np.zeros((nz, ny), np.float32)
    for t in T:                                                # each triangle laid on the grid, looked at from the side
        q = t[:, [2, 1]]; a = np.floor((q.min(0) - (z0, LOW)) / (DZ, DY)).astype(int); b = np.ceil((q.max(0) - (z0, LOW)) / (DZ, DY)).astype(int); a = np.maximum(a, 0); b = np.minimum(b, (nz - 1, ny - 1))
        if (b < a).any(): continue
        e, g = q[1] - q[0], q[2] - q[0]; D = e[0] * g[1] - e[1] * g[0]
        if abs(D) < 1e-9: continue
        I, H = np.meshgrid(np.arange(a[0], b[0] + 1), np.arange(a[1], b[1] + 1), indexing='ij'); p = np.stack([z0 + I * DZ, LOW + H * DY], -1) - q[0]; u = (p[..., 0] * g[1] - p[..., 1] * g[0]) / D; v = (e[0] * p[..., 1] - e[1] * p[..., 0]) / D; k = (u >= -.02) & (v >= -.02) & (u + v <= 1.02); x = t[0, 0] + u * (t[1, 0] - t[0, 0]) + v * (t[2, 0] - t[0, 0]); A[I[k], H[k]] = np.maximum(A[I[k], H[k]], x[k])
    rail = np.zeros(nz, np.float32); foot = np.zeros(nz, np.float32); B = np.zeros_like(A)
    for i in range(nz):
        r = A[i]; w = np.where(r > .12)[0]
        if len(w) < 4: continue
        j = w[0]; e = j; gap = 0
        while e + 1 + gap < ny and gap < 4:                    # up her side as far as it goes without a break or a ledge (an outrigger, a channel)
            n = r[e + 1 + gap]
            if n > .12 and n - r[e] < .30 + .06 * gap and r[e] - n < .45: e += 1 + gap; gap = 0
            else: gap += 1
        good = np.where(r[j:e + 1] > .12)[0] + j; B[i, j:e + 1] = np.interp(np.arange(j, e + 1), good, r[good]); rail[i] = LOW + e * DY; foot[i] = LOW + j * DY
    W = B.copy()                                               # small things that stand out of it (wales, lugs) do not make a hill of the plating: the middle one of five along her
    for i in range(nz):
        q = B[max(0, i - 2):i + 3]; q = np.where(q > 0, q, np.nan)
        with np.errstate(all='ignore'):
            import warnings; warnings.simplefilter('ignore'); m = np.nanmedian(q, 0)
        W[i] = np.where(B[i] > 0, np.maximum(np.nan_to_num(m), B[i] - .06), 0)
    ry = np.array([np.median(rail[max(0, i - 2):i + 3]) for i in range(nz)]); mid = np.median(ry[nz // 3:2 * nz // 3])
    ny = min(ny, int((ry.max() - LOW) / DY) + 3); W = W[:, :ny]
    W, ry = fair(W, ry * 100, float(mid), z0); ry = ry / 100.
    out[id] = {'z': round(float(z0), 3), 'n': [nz, ny], 'rail': [int(round(v * 100)) for v in ry], 'mid': round(float(mid), 2), 'ports': [[int(p[0])] + [round(float(v), 2) for v in p[1:]] for p in ports], 'x': base64.b64encode(np.round(W * 1000).astype('<u2').tobytes()).decode()}
    print('%-16s %3d x %2d  rail amidships %.1f  widest %.1f (beam %.1f)  %d ports' % (id, nz, ny, mid, W.max(), st['beam'], len(ports)))
json.dump({'_doc': 'tools/ships_sides.py: x = half breadth in mm at [along her from z every %.2f m][up from %.1f every %.2f m]; 0: no side there' % (DZ, LOW, DY), 'dz': DZ, 'dy': DY, 'low': LOW, 'ships': out}, open(os.path.join(G, 'data', 'hull_sides.json'), 'w'), separators=(',', ':'))
print(len(out), 'ships,', os.path.getsize(os.path.join(G, 'data', 'hull_sides.json')) // 1024, 'kB')
