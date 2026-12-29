"""Stage 2.34: what a build of the game leaves out (godot/export_presets.cfg, exclude_filter of every preset): the plans, buildings and small things
of cultures none of whose towns can be walked yet. They are only wanted once a town of theirs is in godot/data/town_layouts.json; run this again
whenever a town is opened:

    python3 tools/towns/export_filter.py          (tests/town_things_test.gd says when it is out of date)
"""
import glob, json, os, re, struct
G = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot')
J = lambda *p: json.load(open(os.path.join(G, 'data', *p), encoding='utf8'))
used = {v['plan'] for v in J('town_layouts.json').values() if isinstance(v, dict) and 'plan' in v}
files = {f for c in used for f in J('town_things', c + '.json')['files']}
out = ['tests/*', 'data/town_kits/*']
def pictures(p):                                                    # what textures a .glb asks for
    b = open(p, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; return {os.path.basename(i['uri']) for i in json.loads(b[20:20 + n]).get('images', []) if 'uri' in i}
C = os.path.join(G, 'assets', 'towns', 'cultures'); kept = set()     # (Stage 2.52: the buildings of the peoples whose towns can be walked in: data/kits)
kits = {os.path.basename(f)[:-5] for f in glob.glob(os.path.join(G, 'data', 'kits', '*.json'))}
for f in sorted(glob.glob(os.path.join(C, '*.glb'))):
    n = os.path.basename(f)
    if n[:-4].replace('_walk', '') in kits & used: kept |= pictures(f)
    else: out.append('assets/towns/cultures/' + n)
out += ['assets/towns/cultures/textures/' + os.path.basename(f) for f in sorted(glob.glob(os.path.join(C, 'textures', '*.webp'))) if os.path.basename(f) not in kept]
for c in sorted(os.path.basename(f)[:-5] for f in glob.glob(os.path.join(G, 'data', 'town_plans', '*.json'))):
    if c not in used: out.append('data/town_plans/%s.json' % c)
for c in sorted(os.path.basename(f)[:-5] for f in glob.glob(os.path.join(G, 'data', 'town_things', '*.json'))):
    if c not in used: out.append('data/town_things/%s.json' % c)
for f in sorted(os.path.basename(f)[:-4] for f in glob.glob(os.path.join(G, 'assets', 'towns', 'things', '*.glb'))):
    if f not in files: out += ['assets/towns/things/%s.glb' % f, 'assets/towns/things/%s.webp' % f, 'assets/towns/things/%s_n.webp' % f]
out = [p for p in out if '*' in p or os.path.exists(os.path.join(G, p))]
p = os.path.join(G, 'export_presets.cfg'); s = open(p, encoding='utf8').read()
s, n = re.subn(r'(?m)^exclude_filter=".*"$', 'exclude_filter="%s"' % ', '.join(out), s); open(p, 'w', encoding='utf8', newline='\n').write(s)
print('%d presets: %d left out; built with %s' % (n, len(out), ', '.join(sorted(used))))
