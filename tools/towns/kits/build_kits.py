"""Stage 2.32: builds the culture kits: every building in tools/towns/cultures/, grouped by culture and by what it is for.
    python tools/towns/kits/textures.py                  the pictures they share
    python tools/towns/kits/build_kits.py [cultures...]
-> godot/assets/towns/cultures/<culture>.glb          (its buildings under a node for each type: Residential, Commercial, Industrial, Fishery, Civic, Worship, Harbour, Defence)
   godot/data/town_kits/<culture>.json                (what is in them: sizes, rooms, floors, doors, stairs, districts, trades)"""
import os, sys, json, time, traceback
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.dirname(HERE))
import cultures, build, kinds, mend, doorway, panes
from headroom import enterable
from mesh import write_glb
ROOT = os.path.join(HERE, '..', '..', '..', 'godot'); OUT = os.path.join(ROOT, 'assets', 'towns', 'cultures'); DATA = os.path.join(ROOT, 'data', 'town_kits')
TYPES = ['residential', 'commercial', 'industrial', 'fishery', 'civic', 'worship', 'harbour', 'defence']
FONT = {'ming': 'cn', 'japan': 'jp', 'joseon': 'kr'}


def one(spec, rows=False):
    
    first = spec; was = None
    for turn in range(8):
        build.FLIGHTS.clear(); build.RAMPS.clear(); b = build.Building(spec, rows); kinds.KINDS[spec['kind']](b)
        if not enterable(b.meta, spec['kind'], spec): break                                   # (a granary keeps its painted hatch)
        doorway.open_way(b, spec['kind'])
        r = doorway.room(b); k = 'fh' if spec['kind'] == 'house' else 'h'; now = b.k.get(k, spec['kw'].get(k, 2.5 if k == 'fh' else None))
        if was is not None and r < was + by * .4 and spec is not first: spec = first; was = None; first = None; continue      # (it wasn't that)
        if r >= doorway.LEAST - .03 or turn >= 6 or now is None or first is None: break
        was = r
        by = min(.6, doorway.LEAST - r + .01); spec = dict(spec, kw=dict(spec['kw'], **{k: [now[0] + by] + list(now[1:]) if isinstance(now, (list, tuple)) else round(now + by, 3)})) # (Stage 2.48: too low to get in, even stooping: built again a little higher)
    if build.FLIGHTS and 'porch' not in spec['kw'].get('x', ()) and b.meta.get('sill', (b.meta.get('levels') or [0])[0]) > .6: b.meta['ladder'] = build.FLIGHTS[0]                          # (treads with air between them: walked up as a slope)
    if build.RAMPS: b.meta['ramps'] = list(build.RAMPS)
    b.meta['_opened'] = (panes.open_(b), panes.apart(b))                                                    # (Stage 2.76: no glass on a blind wall)
    mend.whole([m for _, m in b.objects() if not m.empty()]); b.meta.setdefault('ridge', round(float(getattr(b, 'zr', b.meta['height'])), 2))
    if enterable(b.meta, first['kind'] if first else spec['kind'], spec):
        h = doorway.headmap(b); b.meta['enter'] = True
        if 'porch' in spec['kw'].get('x', ()): b.meta['aside'] = True
        if h: b.meta['head'] = h
    return b


def kit(key):
    build.GLAZED = key in ('britain', 'france', 'hanse', 'lowlands', 'nordic', 'scotland', 'italy', 'venetia', 'aegean', 'ottoman', 'rus', 'guinea')          # (Stage 2.76: where a small window has a pane in it; elsewhere it has a lattice, or stands open)
    c = cultures.load()[key]; opened = [0, 0]; t0 = time.time(); groups = {}; meta = {}; bad = []; rows = c['pattern'][0] in ('organic', 'comb', 'grid', 'temple') and not (c['pattern'][1].get('detached') or (0, 0))[1] > 1.5
    for name, s in c['B'].items():
        try: b = one(s, rows and bool(s['zones']) and s['w'] < 9.6 and s['kind'] == 'house' and set(s['zones']) & {'residential', 'commercial', 'fishery', 'industrial'} != set())
        except Exception: bad.append((name, traceback.format_exc()[-600:])); continue
        o = [x for x in b.objects() if not x[1].empty()]; groups.setdefault(s['group'], []).extend(o); m = b.meta; o_ = m.pop('_opened'); opened = [opened[0] + o_[0], opened[1] + o_[1]]; m['zones'] = s['zones']; m['role'] = s['role']; m['tris'] = sum(x[1].tris() for x in o); lo = [min(x[1].bounds()[0][i] for x in o) for i in range(3)]; hi = [max(x[1].bounds()[1][i] for x in o) for i in range(3)]; m['box'] = [round(float(v), 2) for v in lo + hi]
        if s['kw'].get('only'): m['only'] = s['kw']['only'].split(',')
        meta[name] = m
    os.makedirs(OUT, exist_ok=True); f = os.path.join(OUT, key + '.glb'); write_glb(f, {g: groups[g] for g in TYPES if g in groups}); size = os.path.getsize(f)
    os.makedirs(DATA, exist_ok=True); D = {'culture': key, 'title': c['title'], 'nations': c['nations'], 'ports': c['ports'], 'model': 'res://assets/towns/cultures/%s.glb' % key, 'types': {g: [n for n, m in meta.items() if m['group'] == g] for g in TYPES if g in groups}, 'districts': sorted({d[0] for d in c['districts']}), 'buildings': meta}
    with open(os.path.join(DATA, key + '.json'), 'w') as f: f.write(json.dumps(D, ensure_ascii=False, separators=(',', ':')).replace('"buildings":{', '"buildings":{\n').replace('},"' + key.capitalize(), '},\n"' + key.capitalize()) + '\n')
    if any(opened): print('   %s: %d panes had a wall behind them, %d lay in one plane with something' % (key, *opened), flush=True)
    return key, len(meta), sum(m['tris'] for m in meta.values()), size, bad, time.time() - t0


def main():
    keys = sys.argv[1:] or [k for k, c in cultures.load().items() if not c.get('made')]
    from multiprocessing import Pool
    T = [0, 0, 0]
    with Pool(2) as p:
        for k, n, t, s, bad, dt in p.imap_unordered(kit, keys, chunksize=1):
            print('%-12s %3d buildings %7d triangles %6d kB  %.0f s' % (k, n, t, s // 1024, dt), flush=True); T = [T[0] + n, T[1] + t, T[2] + s]
            for a, e in bad: print('   FAILED', a, e[-330:].replace('\n', ' | '))
    print('all: %d buildings, %d triangles, %.1f MB' % (T[0], T[1], T[2] / 1e6))


if __name__ == '__main__': main()
