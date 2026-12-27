"""Stage 2.35: which faces of the buildings lie in one another? Two faces that look the same way, in the same plane and over one another, are drawn by turns
as the camera moves: they flicker. Reads what tools/towns/dump_faces.gd wrote.

    godot --headless --path godot -s ../tools/towns/dump_faces.gd -- <port>
    python3 tools/towns/check_flicker.py /tmp/dump_<port>        (each building by itself, then each with its neighbours)
"""
import json, sys, collections
import numpy as np
NEAR = 0.010          # metres between them at which they still do it from across a square
LEAST = 0.01          # square metres


RAYS = [np.array(v, float) / np.linalg.norm(v) for v in ((0, 0, 1), (.7, 0, 1), (-.7, 0, 1), (0, .7, 1), (0, -.7, 1), (.6, .6, 1), (-.6, .6, 1), (.6, -.6, 1), (-.6, -.6, 1), (2, 0, 1), (-2, 0, 1), (0, 2, 1), (0, -2, 1))]
def seen(T, p, n, far=2.0):
    """Can this place be looked at from two metres off, by anybody?"""
    u = np.cross(n, [0, 1, 0] if abs(n[1]) < .9 else [1, 0, 0]); u /= np.linalg.norm(u); v = np.cross(n, u); o = p + n * .025
    e1 = T[:, 1] - T[:, 0]; e2 = T[:, 2] - T[:, 0]; s = o - T[:, 0]; q = np.cross(s, e1)
    for r in RAYS:
        d = u * r[0] + v * r[1] + n * r[2]; h = np.cross(d, e2); a = (e1 * h).sum(1); ok = abs(a) > 1e-9; f = np.where(ok, 1 / np.where(ok, a, 1), 0)
        x = f * (s * h).sum(1); y = f * (q @ d); t = f * (e2 * q).sum(1)
        if not (ok & (x >= 0) & (y >= 0) & (x + y <= 1) & (t > 1e-4) & (t < far)).any(): return True
    return False


def middle(P, Q):
    """Somewhere in both triangles (3D)."""
    best = None
    for a in np.linspace(.05, .9, 9):
        for b in np.linspace(.05, .95 - a, 6):
            p = P[0] + a * (P[1] - P[0]) + b * (P[2] - P[0]); m = np.stack([Q[1] - Q[0], Q[2] - Q[0]], 1); w = np.linalg.lstsq(m, p - Q[0], rcond=None)[0]; k = min(w[0], w[1], 1 - w.sum())
            if best is None or k > best[0]: best = (k, p)
    return best[1]


def clip(P, Q):
    """Area of the convex polygon P within the convex Q (both anticlockwise, 2D)."""
    out = [tuple(p) for p in P]
    for i in range(len(Q)):
        a = Q[i]; b = Q[(i + 1) % len(Q)]; ex, ey = b[0] - a[0], b[1] - a[1]; inp = out; out = []
        if not inp: return 0.0
        s = [ex * (p[1] - a[1]) - ey * (p[0] - a[0]) for p in inp]
        for j in range(len(inp)):
            k = (j + 1) % len(inp)
            if s[j] >= 0: out.append(inp[j])
            if (s[j] > 0) != (s[k] > 0) and s[j] != s[k]:
                t = s[j] / (s[j] - s[k]); out.append((inp[j][0] + t * (inp[k][0] - inp[j][0]), inp[j][1] + t * (inp[k][1] - inp[j][1])))
    return abs(sum(out[i][0] * out[(i + 1) % len(out)][1] - out[(i + 1) % len(out)][0] * out[i][1] for i in range(len(out)))) / 2 if len(out) > 2 else 0.0


def pairs(T, who, skip_same=False):
    """T: (n,3,3); who: n labels (building, mesh). Yields (i, j, area)."""
    N = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); A = np.linalg.norm(N, axis=1) / 2; ok = np.where(A > 0.004)[0]
    N = N[ok] / (2 * A[ok, None]); C = T[ok].mean(1); D = (N * C).sum(1); lo = T[ok].min(1) - .01; hi = T[ok].max(1) + .01
    key = np.round(N * 40).astype(int); bins = collections.defaultdict(list)
    for i, k in enumerate(map(tuple, key)): bins[k].append(i)
    done = set()
    for k, I in bins.items():
        J = [j for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1) for j in bins.get((k[0] + dx, k[1] + dy, k[2] + dz), ())]
        J = np.array(sorted(J)); 
        for i in I:
            c = J[(J > i)]
            if not len(c): continue
            c = c[(hi[c] >= lo[i]).all(1) & (lo[c] <= hi[i]).all(1)]
            if not len(c): continue
            c = c[((N[c] @ N[i]) > 0.9995) & (abs((T[ok[c]] - C[i]) @ N[i]).max(1) < NEAR * 2) & (abs((C[c] - C[i]) @ N[i]) < NEAR)]
            for j in c:
                a, b = ok[i], ok[j]
                if skip_same and who[a][0] == who[b][0]: continue
                u = np.cross(N[i], [0, 1, 0] if abs(N[i][1]) < .9 else [1, 0, 0]); u /= np.linalg.norm(u); v = np.cross(N[i], u)
                P = np.stack([T[a] @ u, T[a] @ v], 1); Q = np.stack([T[b] @ u, T[b] @ v], 1)
                for X in (P, Q):
                    pass
                s = lambda X: (X[1][0] - X[0][0]) * (X[2][1] - X[0][1]) - (X[1][1] - X[0][1]) * (X[2][0] - X[0][0])
                if s(P) < 0: P = P[::-1]
                if s(Q) < 0: Q = Q[::-1]
                ar = clip(P, Q)
                if ar > LEAST / 4: yield a, b, ar


def load(stem):
    info = json.load(open(stem + '.json')); raw = open(stem + '.bin', 'rb').read(); B = []
    for b in info:
        T = []; W = []
        for p in b['parts']:
            v = np.frombuffer(raw, np.float32, p['n'] * 3, p['at']).reshape(-1, 3, 3).astype(float); T.append(v); m = p['mesh'].split('/'); W += [(b['key'], m[0].split('_', 2)[-1] or m[1], m[2])] * len(v)
        x = np.array(b['x']).reshape(4, 3); B.append((b, np.concatenate(T), W, x))
    return B


if __name__ == '__main__':
    B = load(sys.argv[1]); done_ = set(); total = 0
    print('--- each by itself (m2 of doubled faces: that can be seen: which parts, materials, where and which way they look)')
    for b, T, W, x in B:
        if b['type'] in done_: continue
        done_.add(b['type']); S = collections.defaultdict(lambda: [0., None])
        for i, j, a in pairs(T, W):
            n = np.cross(T[i][2] - T[i][0], T[i][1] - T[i][0]); n /= np.linalg.norm(n); p = middle(T[i], T[j])
            if p[1] < -.2 or not seen(T, p, n): continue
            k = tuple(sorted((W[i][1:], W[j][1:]))); S[k][0] += a; S[k][1] = np.r_[p, n] if S[k][1] is None else S[k][1]
        for k, (a, c) in sorted(S.items(), key=lambda q: -q[1][0]):
            if a > LEAST: total += a; print('%-15s %7.2f  %s | %s   near %s' % (b['type'], a, ' '.join(k[0]), ' '.join(k[1]), np.round(c, 2)))
    print('--- with their neighbours')
    G = [T @ x[:3] + x[3] for b, T, W, x in B]; box = [(g.min((0, 1)), g.max((0, 1))) for g in G]; S = collections.defaultdict(lambda: [0., 0, None])
    for i in range(len(B)):
        for j in range(i + 1, len(B)):
            if (box[i][1] < box[j][0] - .02).any() or (box[j][1] < box[i][0] - .02).any(): continue
            lo = np.maximum(box[i][0], box[j][0]) - .05; hi = np.minimum(box[i][1], box[j][1]) + .05
            mi = ((G[i].max(1) > lo) & (G[i].min(1) < hi)).all(1); mj = ((G[j].max(1) > lo) & (G[j].min(1) < hi)).all(1)
            T = np.concatenate([G[i][mi], G[j][mj]]); W = [w for w, m in zip(B[i][2], mi) if m] + [w for w, m in zip(B[j][2], mj) if m]
            for p, q, a in pairs(T, W, True):
                k = tuple(sorted((W[p][2] + ' ' + W[p][1].split('_')[-1], W[q][2] + ' ' + W[q][1].split('_')[-1]))); S[k][0] += a; S[k][1] += 1; S[k][2] = (W[p][0], W[q][0], np.round(T[p].mean(0), 1).tolist())
    for k, (a, n, w) in sorted(S.items(), key=lambda q: -q[1][0]): total += a; print('%8.2f  %-34s %-34s %s' % (a, k[0], k[1], w))
    print('FLICKER %.2f m2' % total)
