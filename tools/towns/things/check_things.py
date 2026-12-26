"""Stage 2.33: does every culture have what its street plans and rooms ask for?  python3 check_things.py -> what is missing, and how many it has to choose from."""
import os, json, glob, sys
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.join(HERE, '..', '..', '..', 'godot', 'data')
ROOM = 'sit bed store hearth cook water food light wall drink honour arms music'.split()
bad = 0; use = {}
for f in glob.glob(os.path.join(D, 'town_plans', '*.json')):
    p = json.load(open(f)); c = p.get('culture'); s = use.setdefault(c, {})
    def walk(v):
        if isinstance(v, dict):
            for k, w in v.items():
                if k == 'pieces' and isinstance(w, dict): [s.__setitem__(n, s.get(n, 0) + len(q)) for n, q in w.items()]
                elif k == 'pieces': [s.__setitem__(q[0] if isinstance(q, list) else q.get('kind'), s.get(q[0] if isinstance(q, list) else q.get('kind'), 0) + 1) for q in w]
                else: walk(w)
        elif isinstance(v, list) and v and isinstance(v[0], (dict, list)): [walk(w) for w in v]
    walk(p)
for f in sorted(glob.glob(os.path.join(D, 'town_things', '*.json'))):
    j = json.load(open(f)); c = j['culture']; has = {}; T = j['things']; T = list(T.values()) if isinstance(T, dict) else T
    for t in T: [has.__setitem__(u, has.get(u, 0) + 1) for u in t['for']]
    need = [n for n in use.get(c, {})] + ROOM
    miss = [n for n in need if n not in has]
    if not any('table' in t['for'] or 'rug' in t['for'] for t in T): miss.append('table/rug')
    if not any(u in ('altar', 'worship') for t in T for u in t['for']): miss.append('altar')
    if len([u for u in has if u.startswith('craft:')]) < 4: miss.append('crafts')
    bad += len(miss); print('%-12s %3d things, %2d uses%s' % (c, len(T), len(has), '   MISSING ' + ' '.join(miss) if miss else ''))
print('all there' if not bad else '%d missing' % bad); sys.exit(bool(bad))
