"""Stages 2.31 and 2.32: the peoples whose towns the game has, what their towns are made up of and what stands in them. One table for both
the street plans (tools/towns/build_layouts.py) and the building models (tools/towns/kits/build_kits.py), so that they cannot disagree.

culture(key, title, nations, pattern, districts, names, ...)
  nations    the nations of data/ports.json whose ports are built this way; ports: single ports besides (they win over nations)
  pattern    how its towns grow (build_layouts.py), and that pattern's own settings
  districts  [zone type, name, a, b, from]: a -1..1 along the shore, b 0..1 from the water inland; from 0 every place, 1 ports, 2 capitals
  names      {'main', 'street', 'lane', 'square'}: names to draw from, in the town's own tongue where such names are known to us and in plain
             English where they are not (we make no words up for a language)
B(name, group, w, d, kind, z, role, n, ...)
  group      residential commercial industrial fishery civic worship harbour defence: the .glb the model goes in
  w, d       its plot in metres, front and depth (eaves may reach past it)
  z          how often it is met with in which district: 'r3c1' three parts in residential streets, one in commercial (r c i f v = civic)
  role, n    a building the game needs, and how many of it a village, a port and a capital have; at: where (a district's type, 'market', 'quay')
  the rest   how it is built: tools/towns/kits/build.py, under `kind`"""
CULTURES = {}
_cur = None
GROUPS = ['residential', 'commercial', 'industrial', 'fishery', 'civic', 'worship', 'harbour', 'defence']
ZONES = {'r': 'residential', 'c': 'commercial', 'i': 'industrial', 'f': 'fishery', 'v': 'civic'}


def culture(key, title, nations=(), ports=(), pattern=('organic', {}), districts=(), names=None, base=None, **k):
    global _cur
    _cur = dict(key=key, title=title, nations=list(nations), ports=list(ports), pattern=pattern, districts=[tuple(d) for d in districts], names=names or {}, base=base or {}, B={}, **k); CULTURES[key] = _cur


def B(name, group, w, d, kind='house', z='', role='', n=(0, 0, 0), at='', **k):
    full = _cur['key'].capitalize() + '_' + name; assert full not in _cur['B'], full; assert group in GROUPS, group
    kw = dict(_cur['base']) if kind == 'house' else {}; kw.update(k); weights = {}; i = 0
    while i < len(z):
        j = i + 1
        while j < len(z) and z[j].isdigit(): j += 1
        weights[ZONES[z[i]]] = int(z[i + 1:j]); i = j
    _cur['B'][full] = dict(name=full, group=group, w=w, d=d, kind=kind, zones=weights, role=role, n=tuple(n), at=at, kw=kw)


def load():
    if not CULTURES:
        from . import europe, islam, africa, asia, pacific, america  # noqa: F401
    return CULTURES


def of_port(p):
    """The culture of a port of data/ports.json."""
    for c in CULTURES.values():
        if p['id'] in c['ports']: return c['key']
    for c in CULTURES.values():
        if p['nation'] in c['nations']: return c['key']
    return ''
