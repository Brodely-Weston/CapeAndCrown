#!/usr/bin/env python3
"""Stage 2.68: what stands in the rooms of every building by its own making -- pillars, a smith's forge, sills and frames that stand out from the wall, windows and niches in it -- for the furniture to keep
clear of (scripts/town_rooms.gd: _blocks) -> godot/data/room_blocks.json: {building: [per storey: [[x0, z0, x1, z1, from, to], ..]]}, in the building's own frame, heights over that storey's floor.
Run after the kits have been built (build_kits.py, walk_kit.py) or the buildings of Lisbon and Iberia.      python3 tools/towns/build_blocks.py
"""
import glob, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from open_windows import Glb
G = os.path.join(HERE, '../../godot'); C = .12; TOP = 2.75


def boxes(T, m, k, stairs=False):
    x0, z0, x1, z1 = m['inner'][0], -m['inner'][3], m['inner'][2], -m['inner'][1]; fl = m['levels'][k]; e = .045
    lo = T.min(1); hi = T.max(1); lo[:, 1] -= fl; hi[:, 1] -= fl
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); L = np.linalg.norm(n, axis=1); n = np.abs(n / np.maximum(L, 1e-9)[:, None])
    s = (L > 1e-8) & (hi[:, 1] > .06) & (lo[:, 1] < TOP) & (hi[:, 0] > x0 - .02) & (lo[:, 0] < x1 + .02) & (hi[:, 2] > z0 - .02) & (lo[:, 2] < z1 + .02)
    s &= ~((n[:, 1] > .97) & (lo[:, 1] < .09))                                                                    # the floor
    for ax, a, b in ((0, x0, x1), (2, z0, z1)): s &= ~((n[:, ax] > .97) & ((hi[:, ax] < a + e) | (lo[:, ax] > b - e)))        # the walls themselves
    up = np.zeros(len(T), bool)                                                                                   # the stairs have their own place kept: only what hangs is to mind them (a seventh number, 1)
    for q in (k - 1, k):
        if 0 <= q < len(m.get('stairs', [])): st = m['stairs'][q]; up |= (lo[:, 2] > -st[3] - .12) & (hi[:, 2] < -st[1] + .12)
    s &= up if stairs else ~up
    if k == 0 and m.get('door') and not m.get('open'): s &= ~((lo[:, 2] > z1 - .25) & (np.abs((lo[:, 0] + hi[:, 0]) / 2 - (m['door'][0] if 'sign' in m else 0)) < m['door'][1] / 2 + .35) & (lo[:, 1] < 2.6))
    nx, nz = int(np.ceil((x1 - x0) / C)), int(np.ceil((z1 - z0) / C))
    if not s.any() or nx < 2 or nz < 2: return []
    A = np.full((nz, nx), 99.); B = np.full((nz, nx), -1.)
    for t in T[s]:
        t = t.copy(); t[:, 1] -= fl; m_ = max(1, int(np.ceil(max(np.ptp(t[:, 0]), np.ptp(t[:, 2]), np.ptp(t[:, 1])) / (C * .8)))); m_ = min(m_, 60)
        i, j = np.meshgrid(np.arange(m_ + 1), np.arange(m_ + 1)); ok = i + j <= m_; u, v = i[ok] / m_, j[ok] / m_; P = t[0] + (t[1] - t[0]) * u[:, None] + (t[2] - t[0]) * v[:, None]
        P = P[(P[:, 1] < TOP) & (P[:, 1] > .03) & (P[:, 0] > x0 - .03) & (P[:, 0] < x1 + .03) & (P[:, 2] > z0 - .03) & (P[:, 2] < z1 + .03)]
        if not len(P): continue
        a = np.clip(((P[:, 0] - x0) / C).astype(int), 0, nx - 1); b = np.clip(((P[:, 2] - z0) / C).astype(int), 0, nz - 1); np.minimum.at(A, (b, a), P[:, 1]); np.maximum.at(B, (b, a), P[:, 1])
    on = B > 0; out = []
    while on.any():
        j, i = np.argwhere(on)[0]; a, b = A[j, i], B[j, i]; w = 1; h = 1; fit = lambda J, I: on[J, I].all() and (np.abs(A[J, I] - a) < .3).all() and (np.abs(B[J, I] - b) < .3).all()
        while i + w < nx and fit(slice(j, j + 1), slice(i + w, i + w + 1)): w += 1
        while j + h < nz and fit(slice(j + h, j + h + 1), slice(i, i + w)): h += 1
        J, I = slice(j, j + h), slice(i, i + w); out.append([round(float(x), 2) for x in (x0 + i * C, z0 + j * C, x0 + (i + w) * C, z0 + (j + h) * C, A[J, I].min(), B[J, I].max())] + ([1] if stairs else [])); on[J, I] = False
    return out


def true_rooms(T, m):
    """The rooms round a court, each to the faces of its own walls (their makers' lists run on to the middle of the walls at their ends)."""
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); L = np.linalg.norm(n, axis=1); n = n / np.maximum(L, 1e-9)[:, None]; fl = m['levels'][0]; out = []
    for r in m['rooms']:
        x0, y0, x1, y1 = r[:4]; box = [x0, -y1, x1, -y0]                                    # (x0, z0, x1, z1)
        for ax, i, sg in ((0, 0, 1), (2, 1, 1), (0, 2, -1), (2, 3, -1)):
            o = 2 - ax; a, b = (box[1], box[3]) if ax == 0 else (box[0], box[2]); c = T.mean(1); at = (c[:, ax] - box[i]) * sg
            s = (n[:, ax] * sg > .97) & (at > .04) & (at < .62) & (np.minimum(T[:, :, o].max(1), b) - np.maximum(T[:, :, o].min(1), a) > .05) & (T[:, :, 1].max(1) > fl + .3) & (T[:, :, 1].min(1) < fl + 2.2)
            if not s.any(): continue
            k = np.round(c[s, ax], 2); A = {}
            for q, l in zip(k, L[s] / 2): A[q] = A.get(q, 0) + l
            q, area = max(A.items(), key=lambda e: e[1])
            if area > (b - a) * 1.0: box[i] = round(float(q), 3)
        out.append([box[0], -box[3], box[2], -box[1]] + list(r[4:]))
    return out


if __name__ == '__main__':
    out = {'_rooms': {}}; sets = [(json.load(open(G + '/data/walkable.json'))['buildings'], [G + '/assets/towns/walk_buildings.glb'])]
    for f in sorted(glob.glob(G + '/data/kits/*_models.json')):
        k = json.load(open(f.replace('_models', ''))); d = json.load(open(f))['buildings']; sets.append((d, [G + k[q].replace('res:/', '') for q in ('models', 'more') if k.get(q)]))
    for metas, files in sets:
        mesh = {}
        for f in files:
            g = Glb(f)
            for m in g.j['meshes']:
                if '_L' in m['name'] or m['name'].endswith('_Foot'): mesh[m['name']] = (g, m)
        for name, m in metas.items():
            if 'inner' not in m or m.get('type') in ('palace',): continue
            r = []
            for k in range(len(m['levels'])):
                q = mesh.get('%s_L%d' % (name, k))
                if q is None: r.append([]); continue
                g, me = q; T = np.concatenate([g.read(p['attributes']['POSITION'])[g.read(p['indices'])[:, 0]].reshape(-1, 3, 3) for p in me['primitives']]).astype(float); r.append(boxes(T, m, k) + boxes(T, m, k, True))
                if k == 0 and m.get('rooms'):
                    out['_rooms'][name] = w = true_rooms(T, m)
                    for q in w: r[0] += boxes(T, dict(m, inner=q[:4], stairs=[], door=None), 0)
            if any(r): out[name] = r
        print(len(metas), os.path.basename(files[0]), flush=True)
    p = G + '/data/room_blocks.json'; open(p, 'w').write(json.dumps(out, separators=(',', ':'))); print(len(out), 'buildings', sum(len(l) for n, r in out.items() if n != '_rooms' for l in r), 'boxes', os.path.getsize(p) // 1024, 'KB')
    for n in ('Shop_B', 'Italy_Fucina', 'Italy_Casa_B', 'Maghreb_Dar_A'): print(n, [(len(l), l[:2]) for l in out.get(n, [])])
    print(out['_rooms']['Maghreb_Dar_A'], out['_rooms']['Maghreb_Qasba'])
