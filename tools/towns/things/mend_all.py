"""Stage 2.46: puts right the sets that other scripts build (run after any of them): the furniture and the houses one walks into, the sea's view of the kits, the props of the shores and the corsairs' lairs.   python3 mend_all.py"""
import os, json, mend_shapes as M
G = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'godot'); W = json.load(open(os.path.join(G, 'data', 'walkable.json')))['furniture']
part = M.Shape.part
for f, far, by, kind in (('towns/walk_furniture', .17, .0045, lambda n: W.get(n, {}).get('kind', 'free')), ('towns/walk_buildings', .03, .0045, lambda n: 'free'), ('towns/sea_iberia', .06, .02, lambda n: 'free'), ('models/props', .06, .02, lambda n: 'free'), ('models/lair', .09, .0045, lambda n: 'free')):
    M.Shape.part = lambda s, near=.0035, by=by: part(s, near, by)          # (what is looked at from far off must be further apart)
    print(f, '%d things, %d gathered, %d parted' % tuple(M.mend(os.path.join(G, 'assets', f + '.glb'), far, max(far, .13), kind)))
# the houses of every culture (tools/towns/kits/build_kits.py): what lies in one plane only; their windows and doors hang where they hang
M.Shape.part = lambda s, near=.0035, by=.008: part(s, near, by); M.Shape.gather = lambda s, *a, **k: 0
D = os.path.join(G, 'assets', 'towns', 'cultures')
if __name__ == '__main__':
    from multiprocessing import Pool
    with Pool(2) as p: t = p.map(M.mend, [os.path.join(D, f) for f in sorted(os.listdir(D)) if f.endswith('.glb')], chunksize=1); print('cultures: %d buildings, %d parted' % (sum(x[0] for x in t), sum(x[2] for x in t)))
