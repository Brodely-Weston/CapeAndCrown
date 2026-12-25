"""Stage 2.19: packs the encyclopedia's pictures into sheets (some 760 pictures in two dozen files).  python tools/encyclopedia/pack.py
Loose pictures (<name>.webp) lie in tools/encyclopedia/new; a name that is already in a sheet replaces what is there, a new one takes the next free place. The rest of each sheet stays. The size by kind: port_* 480 x 270,
people_*, dress_* and crew_* 320 x 320, all else 240 x 240 with a clear ground. Writes godot/assets/encyclopedia/sheet_<kind>_<n>.webp and godot/data/encyclopedia_pictures.json: name -> [sheet, x, y, w, h]. Then empty the folder, and run build.py."""
import json, os
from PIL import Image
H = os.path.dirname(os.path.abspath(__file__)); G = os.path.join(H, '../../godot'); NEW = os.path.join(H, 'new'); A = os.path.join(G, 'assets/encyclopedia'); J = os.path.join(G, 'data/encyclopedia_pictures.json')
KINDS = {'ports': (480, 270, 4, 8, 'RGB'), 'people': (320, 320, 6, 6, 'RGB'), 'things': (240, 240, 8, 8, 'RGBA')}      # width, height, columns, rows
where = json.load(open(J)) if os.path.exists(J) else {}
kind = lambda n: 'ports' if n.startswith('port_') else 'people' if n.split('_')[0] in ('people', 'dress', 'crew') else 'things'
count = {k: sum(kind(n) == k for n in where) for k in KINDS}; sheets = {}
for f in sorted(os.listdir(NEW)) if os.path.isdir(NEW) else []:
    n = f[:-5]; k = kind(n); w, h, c, r, mode = KINDS[k]
    if n not in where: i = count[k]; count[k] += 1; q = i % (c * r); where[n] = ['sheet_%s_%d' % (k, i // (c * r)), q % c * w, q // c * h, w, h]
    s, x, y = where[n][:3]; p = os.path.join(A, s + '.webp')
    if s not in sheets: sheets[s] = Image.open(p).convert(mode) if os.path.exists(p) else Image.new(mode, (w * c, h * r))
    im = Image.open(os.path.join(NEW, f)).convert(mode); assert im.size == (w, h), (f, im.size); sheets[s].paste(im, (x, y))
for s, im in sheets.items(): im.save(os.path.join(A, s + '.webp'), quality=92, method=6)
json.dump(where, open(J, 'w', newline='\n'), indent=0, separators=(',', ':'), sort_keys=True); print(len(where), 'pictures;', len(sheets), 'sheets written')
