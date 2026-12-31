#!/usr/bin/env python3
"""Stage 2.72: lay the land flat round a town that stood on a plain: Ayutthaya, on its island among the rice fields; Tianjin and Shanghai, on the mud of two great rivers.

    python3 tools/towns/level_land.py [port ...]        changes godot/data/terrain_t*.dat and terrain_c*.dat where the land lies

The hills behind a coast come from the terrain's own rule (the land climbs from every shore). Here what stands higher than LOW is pressed down to a
tenth within `flat` metres of the middle, and less and less from there to `rim`, so that no edge shows. Doing it twice does nothing more (it looks first).
Afterwards: dump_ground.gd and build_layouts.py for the port, its ground (dump_streets, build_streets, pack_streets) and bake_sea_town.gd.
"""
import json, os, sys
import numpy as np
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'data')
LOW, KEEP = 2.0, 0.08
PLAINS = {'ayutthaya': dict(c=(181181.0, 32475.0), flat=480.0, rim=1250.0), 'tianjin': dict(c=(205518.0, -4647.0), flat=420.0, rim=1200.0), 'shanghai': dict(c=(212520.0, 7124.0), flat=320.0, rim=1000.0)}

def pressed(h, x, z, p):
    d = np.hypot(x - p['c'][0], z - p['c'][1]); t = np.clip((d - p['flat']) / (p['rim'] - p['flat']), 0, 1); k = KEEP + (1 - KEEP) * t * t * (3 - 2 * t)
    return np.where(h > LOW, LOW + (h - LOW) * k, h)

def main(names):
    m = json.load(open(os.path.join(D, 'terrain.json'))); T = m['tile']; c = m['cell']; N = T * T * 4; files = {}
    def tile(i):
        f = m['tile_files'][i // m['tiles_per_file']]
        if f not in files: files[f] = np.fromfile(os.path.join(D, f), '<f2')
        k = (i % m['tiles_per_file']) * N // 2; return files[f][k:k + N // 2].reshape(T, T, 2)
    co = np.concatenate([np.fromfile(os.path.join(D, f), '<f2') for f in m['coarse_files']]).reshape(m['coarse_height'], m['coarse_width'], 2); size = [os.path.getsize(os.path.join(D, f)) for f in m['coarse_files']]; touched = False
    for n in names:
        p = PLAINS[n]; r = p['rim']; ix = [int((p['c'][0] + s * r - m['x0']) / c) for s in (-1, 1)]; iz = [int((p['c'][1] + s * r - m['z0']) / c) for s in (-1, 1)]; todo = []; top = 0.0
        for j in range(iz[0] // T, iz[1] // T + 1):
            for i in range(ix[0] // T, ix[1] // T + 1):
                k = m['tiles'][j * m['tiles_w'] + i]
                if k < 0: print('  (coarse only: tile %d %d)' % (i, j)); continue
                a = tile(k); X = m['x0'] + (i * T + np.arange(T))[None] * c; Z = m['z0'] + (j * T + np.arange(T))[:, None] * c; near = np.hypot(X - p['c'][0], Z - p['c'][1]) < p['flat']; top = max(top, a[..., 0][near].max() if near.any() else 0); todo.append((a, X, Z))
        if top < 8: print(n, 'lies flat already: highest %.1f m' % top); continue
        for a, X, Z in todo: a[..., 0] = pressed(a[..., 0].astype(float), X, Z, p)
        s = c * m['coarse']; i0, i1 = [int((p['c'][0] + q * r - m['x0']) / s) + (q > 0) for q in (-1, 1)]; j0, j1 = [int((p['c'][1] + q * r - m['z0']) / s) + (q > 0) for q in (-1, 1)]; a = co[j0:j1 + 1, i0:i1 + 1]
        a[..., 0] = pressed(a[..., 0].astype(float), m['x0'] + np.arange(i0, i1 + 1)[None] * s, m['z0'] + np.arange(j0, j1 + 1)[:, None] * s, p); touched = True; print(n, 'pressed down from %.1f m; %d tiles' % (top, len(todo)))
    if not touched: return
    for f, a in files.items(): a.tofile(os.path.join(D, f)); print('  wrote', f)
    b = co.tobytes(); k = 0
    for f, z in zip(m['coarse_files'], size):
        old = open(os.path.join(D, f), 'rb').read()
        if old != b[k:k + z]: open(os.path.join(D, f), 'wb').write(b[k:k + z]); print('  wrote', f)
        k += z

main(sys.argv[1:] or list(PLAINS))
