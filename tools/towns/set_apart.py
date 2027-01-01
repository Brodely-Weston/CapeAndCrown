#!/usr/bin/env python3
"""Stage 2.76: Iberia's models come from Blender, not from tools/towns/kits: this does for them what kits/panes.py apart() and walk_kit.py sides() do there. The panes of a side's windows (<T>_SideL ...) are set 2 cm
before the wall instead of in its very plane; and any pane in one plane with something else is set off it. After open_windows.py; a second run finds nothing more to do.
    python3 tools/towns/set_apart.py"""
import os, re, sys
import numpy as np
from open_windows import Glb, TOWNS

BY = .02


def hits(T, o, d, mx):
    e1 = T[:, 1] - T[:, 0]; e2 = T[:, 2] - T[:, 0]; h = np.cross(d, e2); a = (e1 * h).sum(1); ok = np.abs(a) > 1e-9; f = np.where(ok, 1 / np.where(ok, a, 1), 0); s = o - T[:, 0]; u = f * (s * h).sum(1); q = np.cross(s, e1); v = f * (q @ d); t = f * (e2 * q).sum(1)
    return t[ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (np.abs(t) < mx)]


def main(path):
    g = Glb(path); names = [re.sub('^sea ', '', m['name']) for m in g.j['materials']]; n = 0; nxt = len(g.j['accessors'])
    for m in g.j['meshes']:
        side = re.search(r'_Side([LRB])$', m['name']); P = [(names[p['material']], p, g.read(p['attributes']['POSITION']).astype(float), g.read(p['indices'])[:, 0].reshape(-1, 3), g.read(p['attributes']['NORMAL']).astype(float)) for p in m['primitives']]
        if side:
            ax, sg = {'L': (0, -1), 'R': (0, 1), 'B': (2, -1)}[side.group(1)]; w = {}
            for k, p, V, I, N in P:
                if k not in ('Dark', 'Window', 'Glaze'): continue
                V = V.copy(); low = float((V[:, ax] * sg).min()); w = round(low * 2) / 2                      # (every wall of the kit stands on half a metre)
                if abs(low - w) > .015: continue
                V[:, ax] += sg * BY; g.new[nxt] = (np.ascontiguousarray(V.astype('<f4')), 'VEC3', 34962); p['attributes']['POSITION'] = nxt; nxt += 1; n += 1
            continue
        O = [V[I] for k, p, V, I, N in P if k not in ('Dark', 'Window', 'Glaze')]
        if not O: continue
        O = np.concatenate(O); lo, hi = O.min(1), O.max(1)
        for k, p, V, I, N in P:
            if k not in ('Window', 'Glaze'): continue
            V = V.copy(); T = V[I]; ar = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; mv = {}
            for i in np.nonzero(ar > .1)[0]:
                t = T[i]; c = t.mean(0); near = ((hi > t.min(0) - .02) & (lo < t.max(0) + .02)).all(1)
                if not near.any(): continue
                d = N[I[i][0]]; d = d / max(1e-9, np.linalg.norm(d))
                if sum(len(hits(O[near], q, d, .01)) > 0 for q in (c, (c + t[0]) / 2, (c + t[1]) / 2, (c + t[2]) / 2)) >= 3:
                    for j in I[i]: mv[j] = d
            if mv:
                for j, d in mv.items(): V[j] += d * BY
                g.new[nxt] = (np.ascontiguousarray(V.astype('<f4')), 'VEC3', 34962); p['attributes']['POSITION'] = nxt; nxt += 1; n += len(mv) // 3
    pal = [m for m in g.j['meshes'] if m['name'].startswith('Palace_L')]                       # (the palace's halls have one tall light within where there are two arches without: its panes are not to be looked through)
    if pal and 'Window' in names and 'GlassPale' not in names:
        w = names.index('Window'); g.j['materials'].append(dict(g.j['materials'][w], name='GlassPale')); n += 1
        for m in pal:
            for p in m['primitives']:
                if p['material'] == w: p['material'] = len(g.j['materials']) - 1
    if n: g.save()
    print('%s: %d' % (os.path.basename(path), n))


if __name__ == '__main__':
    for f in sys.argv[1:] or [os.path.join(TOWNS, x) for x in ('kit_iberia.glb', 'sea_iberia.glb', 'walk_buildings.glb')]: main(f)
