"""Stage 2.31: a street plan for every port that cannot be walked in yet (all but Lisbon, whose plan is drawn by hand in data/town_layouts.json).
    godot --headless --path godot -s ../tools/towns/dump_ground.gd -- /tmp/ground      what each town has to stand on
    python tools/towns/build_layouts.py [ports...]                                       -> godot/data/town_plans/<culture>.json
    python tools/towns/draw_plans.py OUT.jpg ports...                                    to look at them
Each town grows the way its people's towns did (cultures/*.py: pattern): lanes spreading from the market and the quay over the ground as it lies, long
plots side by side behind a wharf, a walled chequerboard with its yamen, wards round a temple square, a ring of great houses round the dance ground, a
row along the beach. Everything is in the town's own measure, [t, u]: metres along the quay from its middle, metres inland. What a plan holds:
  culture kit size zone  zones [[type, corners, name]]  squares streets sites pieces quay meet    as in data/town_layouts.json; and besides
  buildings [[type, t, u, facing, district, use, trade]]   every building, facing in degrees: 0 the water, 90 along the quay (t rising), 180 inland
  walls [[kind, line, closed]]  gates, towers (among the buildings)  fences [[kind, line]]  canals [[name, width, line]]  outline"""
import sys, os, json, math, random, heapq, collections, re
import numpy as np
import cv2
from scipy import ndimage as nd
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra
from shapely.geometry import Polygon, LineString, Point, MultiPoint, box
from shapely.ops import unary_union, voronoi_diagram
from shapely.prepared import prep
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import cultures
ROOT = os.path.join(HERE, '..', '..', 'godot', 'data'); GROUND = os.environ.get('GROUND', '/tmp/ground'); OUT = os.path.join(ROOT, 'town_plans')
G = 2.0                                                              # metres between points of the working grid
CAP = 300                     # Stage 2.35: no more buildings than this. Godot can't lay the ways of a town of much more than 330 in one piece (GUIDE.md), and Lisbon, with 302,
                              # is to be among the greatest. A larger plan is drawn again on less ground; within walls, which stay, the outermost houses give way to gardens.
SIZE = {'village': 0, 'port': 1, 'capital': 2}
CUL = cultures.load(); DONE = {k for k, v in json.load(open(os.path.join(ROOT, 'town_layouts.json'))).items() if isinstance(v, dict) and 'plan' not in v}      # (drawn by hand: Lisbon)
_ib = json.load(open(os.path.join(ROOT, 'kits', 'iberia_models.json')))['buildings']
MADE = {'Iberia_Church': ('Church', 23.0, 28.5), 'Iberia_Warehouse': ('Warehouse', 16, 10), 'Iberia_Warehouse_B': ('Warehouse', 16, 10)}
for b in CUL['iberia']['B'].values():
    if b['name'] in MADE: b['model'], b['w'], b['d'] = MADE[b['name']]
    else: b['model'] = b['name'][7:]; b['w'], b['d'] = _ib[b['model']]['size']
# Stage 2.49: what one knows a town by. A castle: a court within a wall, a tower at each corner and the keep at the back of it (where it stands, its width and depth, the size of the keep).
CASTLES = {'tavira': (59, 106, 27, 26, 1.5), 'ceuta': (-46, 95, 27, 26, 1.5), 'sines': (45, 60, 20, 19, 1.1), 'asilah': (-18, 60, 24, 23, 1.3), 'elmina': (-60, 30, 27, 26, 1.4),
           # (Stage 2.52: Naples' Castel Nuovo, the castles of Taranto, Brindisi and Syracuse, Corfu's Old Fortress, Famagusta's citadel, Saint Angelo over Birgu, and those of Zante, Nauplia and Monemvasia)
           'naples': (-75, 45, 31, 30, 1.7), 'taranto': (45, 45, 24, 23, 1.3), 'brindisi': (-45, 50, 24, 23, 1.3), 'syracuse': (40, 45, 24, 23, 1.3), 'corfu': (70, 45, 27, 26, 1.4), 'famagusta': (60, 35, 25, 24, 1.3), 'malta': (45, 50, 24, 23, 1.2), 'zante': (20, 75, 21, 20, 1.1), 'nauplia': (-35, 70, 21, 20, 1.1), 'monemvasia': (30, 70, 20, 19, 1.0)}
# Stage 2.58, the North, as they stood in 1502: the Tower of London; Dublin, Bristol, Southampton and Newcastle castles, Conwy's; Edinburgh's on its rock; Brest, Dieppe and Saint-Malo; the Steen of Antwerp;
# the ducal castle of Stettin, those of the Order at Riga, Reval, Pernau, Windau and Memel (Koenigsberg's is a building of its own); Copenhagen, Malmoe, Tre Kronor, Kalmar, Viborg, Aabo; Akershus, Bergenhus, Toensberg, Vardoehus; Ivangorod.
CASTLES |= {'london': (-80, 35, 32, 31, 1.7), 'dublin': (-55, 70, 26, 25, 1.4), 'bristol': (-65, 60, 25, 24, 1.4), 'southampton': (45, 70, 23, 22, 1.2), 'conwy': (-35, 35, 22, 21, 1.1), 'newcastle': (25, 45, 20, 19, 1.1), 'calais': (60, 70, 24, 23, 1.2),
            'edinburgh': (60, 130, 29, 28, 1.6), 'ayr': (35, 40, 20, 19, 1.0), 'kirkwall': (-20, 55, 20, 19, 1.0), 'brest': (-30, 35, 23, 22, 1.2), 'dieppe': (65, 75, 24, 23, 1.2), 'saint_malo': (-60, 60, 24, 23, 1.3), 'antwerp': (50, 25, 26, 25, 1.4),
            'stettin': (-40, 90, 26, 25, 1.3), 'reval': (45, 110, 26, 25, 1.4), 'pernau': (-30, 35, 20, 19, 1.0), 'windau': (25, 35, 20, 19, 1.0), 'memel': (-25, 35, 20, 19, 1.0),
            'copenhagen': (70, 35, 29, 28, 1.6), 'malmo': (-75, 50, 26, 25, 1.4), 'stockholm': (55, 45, 30, 29, 1.7), 'kalmar': (-75, 45, 27, 26, 1.5), 'viborg': (60, 45, 26, 25, 1.5), 'abo': (-70, 45, 26, 25, 1.4),
            'oslo': (75, 45, 27, 26, 1.4), 'bergen': (-75, 40, 26, 25, 1.4), 'tonsberg': (20, 70, 20, 19, 1.0), 'vardo': (-25, 40, 20, 19, 1.0), 'ivangorod': (50, 60, 28, 27, 1.5)}
# Stage 2.64, the Ottoman coasts: Yedikule, the Heptapyrgion of Salonica, the walls the Genoese left at Kaffa and Azak, the citadels of Trebizond, Sinop, Smyrna, Antalya, Varna, Valona and Gallipoli, Modon, Lepanto, Mytilene, the red castle of Karystos, Durazzo, Oezue, Goezleve
CASTLES |= {'constantinople': (-95, 60, 29, 28, 1.6), 'salonica': (55, 105, 27, 26, 1.4), 'kaffa': (-60, 60, 27, 26, 1.4), 'trebizond': (50, 80, 26, 25, 1.4), 'sinop': (-55, 60, 25, 24, 1.3), 'smyrna': (-45, 85, 25, 24, 1.3), 'antalya': (60, 70, 25, 24, 1.3), 'varna': (-60, 60, 24, 23, 1.2), 'valona': (55, 70, 24, 23, 1.2), 
            'azak': (-60, 60, 26, 25, 1.4), 'gozleve': (55, 60, 24, 23, 1.2), 'modon': (30, 35, 21, 20, 1.1), 'lepanto': (-25, 65, 21, 20, 1.1), 'mytilene': (30, 45, 21, 20, 1.2), 'karystos': (-25, 65, 20, 19, 1.1), 'durazzo': (-30, 40, 21, 20, 1.1), 'ozu': (25, 40, 20, 19, 1.1)}
# The round tower over the harbour: Seville's gilded one, the fort of Funchal, Santo Domingo's on the Ozama.
CASTLES |= {'arguim': (45, 62, 20, 19, 1.1)}          # (Stage 2.67: the king's fort, of 1455)
HARBOUR_TOWERS = {'seville': (-120, 14), 'funchal': (-62, 8)} | {k: (-70, 9) for k in ('malaga', 'valencia', 'palma', 'laspalmas', 'barcelona', 'cartagena', 'lacoruna', 'bilbao', 'santacruz', 'cagliari', 'santo_domingo', 'genoa', 'livorno', 'messina', 'palermo', 'marseille', 'civitavecchia', 'rhodes', 'chios', 'candia', 'chania')}
HARBOUR_TOWERS |= {'southampton': (-60, 9), 'waterford': (28, 8), 'calais': (-60, 9), 'visby': (55, 9), 'hull': (62, 9), 'dieppe': (-60, 9), 'stralsund': (60, 9), 'galway': (-65, 9)}          # (God's House Tower, Reginald's, the Rysbank, the powder tower of Visby ...)
HARBOUR_TOWERS |= {k: (-65, 9) for k in ('kaffa', 'salonica', 'antalya', 'smyrna', 'algiers', 'tunis', 'tripoli', 'alexandria', 'beirut', 'tripoli_syria', 'aden')} | {'oran': (62, 9), 'safi': (60, 9), 'jeddah': (62, 9), 'muscat': (60, 9)}
WAY_IN = {'Ottoman': ('Kale İçi', 'Kale Yolu'), 'Crimea': ('Kale İçi', 'Kale Yolu'), 'England': ('Castle Bailey', 'Castle Gate'), 'Scotland': ('Castle Close', 'Castle Gait'), 'France': ('Cour du Château', 'Rue du Château'), 'Netherlands': ('Steenplein', 'Steenstraat'), 'Pomerania': ('Schlosshof', 'Schlossstraße'), 'Livonia': ('Burghof', 'Burgstraße'),
          'Teutonic Order': ('Burghof', 'Burgstraße'), 'Denmark': ('Slotsgården', 'Slotsgade'), 'Norway': ('Borggården', 'Slottsgaten'), 'Sweden': ('Borggården', 'Slottsgatan'), 'Muscovy': ('Kremlin', 'Krepostnaya Ulitsa')}
ISLETS = {'nan_madol': 3, 'leluh': 2}
CANALS = {'venice': 3, 'ayutthaya': 3, 'amsterdam': 2, 'nan_madol': 9, 'leluh': 4}
TRADES = {'commercial': ['mercer', 'potter', 'baker', 'cobbler', 'weaver', 'mercer'], 'industrial': ['smith', 'cooper', 'chandler', 'potter'], 'fishery': ['fisher', 'fisher', '', 'chandler'], 'residential': ['', '', '', '', 'weaver'], 'civic': ['']}
CONT = {'ming', 'joseon', 'japan', 'ryukyu', 'vietnam'}              # (cities laid out by the compass and the rule)
TOWERLESS = {'riga': [(153, 94), (-52, 148)], 'stockholm': [(-73, 184), (-83, 135), (92, 162)], 'amsterdam': [(6, 133)], 'ayutthaya': [(-87, 160)], 'guangzhou': [(-44, 119), (7, 130)], 'busan': [(41, 125)], 'kyoto': [(31, 183), (-10, 191), (-53, 188), (86, 153)]}       # (Stage 2.58) where a wall has no tower: the ground beside it is too steep to come to its door
WITHOUT = {'anakena': [(-81, 80)], 'taiohae': [(43, 93), (-77, 122)], 'stadacona': [(-71, 23), (-78, 1), (-75, 89), (-75, 78)], 'rhodes': [(-147, 188)], 'edinburgh': [(-43, 25), (112, 75)], 'calais': [(-33, 17.5)], 'kholmogory': [(39, 100), (-55, 81)], 'ivangorod': [(12, 54), (63, 110)], 'ternate': [(48.7, 57.6)], 'cochin': [(-36, 78.5)], 'odawara': [(131, 5)], 'guaynia': [(-39, 82)], 'jocay': [(-53, 92)], 'panuco': [(-89, 134), (83, 41)], 'tochpan': [(81, 28)], 'chincha': [(45, 125)]}                                    # a house left out (its place): where the way to a tower of the wall has to go up
NEWEST = ('algonquian', 'iroquois', 'florida', 'chumash', 'nwcoast', 'tonga', 'fiji', 'polynesia', 'hawaii', 'rapanui', 'maori', 'micronesia', 'melanesia')          # (Stages 2.77 to 2.79: North America and the Pacific: a spring or a well to each)
LOW = ('roanoke', 'lakeba', 'matecumbe', 'amphlett', 'dobu')          # (Stage 2.77: hardly two metres of island over the sea: one builds nearer to the water)
UNWALLED = {'venice'}                                                # (the lagoon was wall enough)
FENCE = {'millet': 'reed', 'mud': 'mud'}


def unit(deg): a = math.radians(deg); return math.sin(a), -math.cos(a)       # the way a building faces, in [t, u]
def rect(t, u, w, d, deg):
    f = unit(deg); s = (-f[1], f[0]); return [(t + s[0] * a * w / 2 + f[0] * b * d / 2, u + s[1] * a * w / 2 + f[1] * b * d / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


class Town:
    def __init__(s, pid, scale=1.0):
        s.scale = scale; s.gone = []
        g = s.g = json.load(open(os.path.join(GROUND, pid + '.json'))); s.pid = pid; s.size = s.size0 = SIZE.get(g['kind'], 1); s.r = random.Random(pid + '/plan'); s.np = np.random.RandomState(abs(hash_(pid)) % 2 ** 31)
        s.key = cultures.of_port(g); c = s.c = dict(CUL[s.key]); alt = c.get('alt', {})
        for o in (c.get('by_nation', {}).get(g['nation']), c.get('by_port', {}).get(pid)):
            if o:
                o = dict(o)
                if isinstance(o.get('districts'), str): s.tag = o['districts']; o['districts'] = alt[o['districts']]
                c.update(o)
        s.kind, s.o = c['pattern']; s.o = dict(s.o); s.wid = s.o.get('widths', (6.0, 4.6, 3.2)); s.log = []
        s.B = {k: b for k, b in c['B'].items() if s.may(b)}
        s.zw = {z: [(b, b['zones'][z]) for b in s.B.values() if b['zones'].get(z) and not b['kw'].get('quarter')] for z in cultures.ZONES.values()}
        s.qw_ = {}                                                                    # (Stage 2.64: a quarter with houses of its own, by the district's name)
        for b in s.B.values():
            for z, w in b['zones'].items():
                if b['kw'].get('quarter'): s.qw_.setdefault(b['kw']['quarter'], []).append((b, w))
        s.zw['civic'] = s.zw['civic'] + [(b, max(1, w // 3)) for b, w in s.zw['residential']]
        for z in s.zw:
            if not s.zw[z]: s.zw[z] = s.zw['residential']
        s.squares = []; s.streets = []; s.canals = []; s.banks = []; s.waters = Polygon(); s.placed = []; s.hash = collections.defaultdict(list); s.fences = []; s.walls = []; s.pieces = []; s.quayp = []; s.meets = []; s.reserve = []; s.names_used = collections.Counter()
        s.ground()

    def may(s, b):
        o = b['kw'].get('only')
        return not o or any(x in (s.pid, s.g['nation'], getattr(s, 'tag', '')) for x in o.split(','))

    # ------------------------------------------------------------------ the ground
    def ground(s):
        g = s.g; h = np.array(g['h'], float).reshape(g['nu'], g['nt']) / 100; s.t0, s.u0 = g['t0'], g['u0']; s.nt = int((g['nt'] - 1) * g['step'] / G); s.nu = int((g['nu'] - 1) * g['step'] / G)
        U, T = np.meshgrid(np.arange(s.nu) * G / g['step'], np.arange(s.nt) * G / g['step'], indexing='ij'); s.h = nd.map_coordinates(h, [U, T], order=1); gy, gx = np.gradient(nd.gaussian_filter(s.h, 1.0), G); s.slope = np.hypot(gx, gy)
        s.T = s.t0 + np.arange(s.nt) * G; s.U = s.u0 + np.arange(s.nu) * G; TT, UU = np.meshgrid(s.T, s.U); s.TT, s.UU = TT, UU
        q = sorted(g['quay']); s.quay = q; s.qw = g['quay_w'] if q else 0.0; land = s.h > (1.15 if s.pid == 'roanoke' else 1.25 if s.pid in LOW else 1.6 if s.c.get('open') else 1.0)                     # (Stage 2.49: one walks above 1.15 m only)
        if q:
            qt = [p[0] for p in q]; qu = [p[1] for p in q]; front = np.interp(s.T, qt, qu); inr = (s.T >= qt[0]) & (s.T <= qt[-1]); land &= ~((UU < front[None] + s.qw + 1.0) & inr[None]); s.front = np.where(inr, front + s.qw + 1.0, np.nan)
        else: s.front = np.full(s.nt, np.nan)
        ok = land & (s.slope < (0.5 if s.size == 2 else 0.45)); ok = nd.binary_opening(ok, iterations=1)
        prof = {'ring': (52, 72, 92), 'palisade': (52, 72, 92), 'scatter': (48, 70, 82), 'strand': (56, 84, 105), 'green': (50, 76, 100), 'compounds': (64, 92, 120), 'plaza': (56, 92, 118), 'ribbon': (56, 95, 140), 'temple': (56, 100, 150), 'alun': (56, 98, 140)}.get(s.kind, (54, 98, 150)); R = s.R = s.o.get('R', prof)[s.size] * s.scale
        if g.get('walls') and len(g['walls']) > 5:
            w = g['walls']; e = [(p[0], p[1]) for p in w]; poly = Polygon(e + ([(e[-1][0], -40), (e[0][0], -40)])); poly = poly.buffer(0); poly = max(poly.geoms, key=lambda a: a.area) if poly.geom_type != 'Polygon' else poly; s.wallpoly = poly; m = s.raster(poly.buffer(-3.0)); s.stone = True
        else:
            s.stone = False; s.wallpoly = None; ang = np.arctan2(UU - 0.32 * R, TT); ph = s.np.rand(6) * 6.28; rr = R * (1 + 0.10 * np.sin(2 * ang + ph[0]) + 0.08 * np.sin(3 * ang + ph[1]) + 0.05 * np.sin(5 * ang + ph[2])); m = np.hypot(TT / 1.12, UU - 0.45 * R) < rr
        near = np.hypot(TT, UU) < R * 2.1; tn = ok & m & near; lab, n = nd.label(tn)
        if n == 0: tn = land & near & (np.hypot(TT, UU) < R); lab, n = nd.label(tn); s.log.append('no level ground')
        area = np.bincount(lab.ravel()); area[0] = 0; d = np.full(n + 1, 1e9)
        for i in range(1, n + 1):
            if area[i] > 60: c = lab == i; d[i] = np.hypot(TT[c], UU[c] - 12).min() - math.sqrt(area[i]) * 1.2
        s.town = lab == (int(np.argmin(d)) if d.min() < 1e9 else int(np.argmax(area)))
        if not s.stone and s.town.sum() * G * G < 0.4 * R * R:                               # (cramped: let it run on along whatever there is)
            m2 = ok & (np.hypot(TT, UU - 0.4 * R) < R * 1.5) & near; lab, n = nd.label(m2); c = collections.Counter(lab[s.town].tolist()); c.pop(0, None)
            if c: s.town = lab == c.most_common(1)[0][0]
        s.town = nd.binary_fill_holes(s.town) & ok | s.town; s.dist_in = nd.distance_transform_edt(np.pad(s.town, 1))[1:-1, 1:-1] * G; s.outline = s.polyof(s.town)
        s.area = float(s.town.sum()) * G * G; full = 1.25 * R * R; s.room = max(0.32, min(1.0, math.sqrt(s.area / full)))
        for k in range(2):
            if s.size and s.area < (0, 7000 if R > 90 else 4200, 17000 if R > 120 else 8000)[s.size]: s.size -= 1
        if s.c.get('walled') and not s.stone: s.own_wall()
        us = UU[s.town]; s.umin, s.umax = np.quantile(us, 0.02), np.quantile(us, 0.97); s.water()

    def own_wall(s):
        """A wall where history has one and the open world hadn't (by_port: walled=1): along the edge of town, but for its waterfront."""
        s.town = nd.binary_opening(s.town, iterations=3) & s.town; lab, n = nd.label(s.town); a = np.bincount(lab.ravel()); a[0] = 0; s.town = lab == int(np.argmax(a))
        out = s.polyof(s.town); out = out.buffer(9).buffer(-9).simplify(1.0); s.town = s.raster(out) & s.town; s.outline = out
        ring = out.buffer(3.4, 6).simplify(1.2).exterior; n = int(ring.length / 2); P = [ring.interpolate(i * ring.length / n) for i in range(n)]
        sea = [min(s.height(p.x + 5 * math.sin(k), p.y + 5 * math.cos(k)) for k in range(0, 6)) < 1.1 or p.y < 14 and abs(p.x) < (s.quay[-1][0] + 4 if s.quay else 0) for p in P]
        k0 = max(range(n), key=lambda i: next((j for j in range(1, n) if not sea[(i - j) % n]), n) if sea[i] and not sea[(i + 1) % n] else -1); run = []                # (from where the longest stretch of water ends)
        for j in range(1, n + 1):
            i = (k0 + j) % n
            if sea[i] and len(run) > 12: break
            if not sea[i]: run.append([P[i].x, P[i].y])
        s.g['walls'] = run; s.stone = True

    def water(s):
        """Shallow water before the town: where houses may stand on their piles."""
        w = (s.h < 0.6) & (s.h > -4.0) & (np.hypot(s.TT, s.UU) < s.R * 2.1); s.shoal = nd.binary_opening(w, iterations=2)

    def raster(s, poly):
        im = np.zeros((s.nu, s.nt), np.uint8)
        for p in (poly.geoms if poly.geom_type.startswith('Multi') else [poly]):
            if p.is_empty: continue
            cv2.fillPoly(im, [np.round(np.array([((x - s.t0) / G, (y - s.u0) / G) for x, y in p.exterior.coords])).astype(np.int32)], 1)
        return im > 0

    def polyof(s, m):
        cs, _ = cv2.findContours(m.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE); c = max(cs, key=cv2.contourArea)[:, 0, :]
        p = Polygon([(s.t0 + x * G, s.u0 + y * G) for x, y in c]).buffer(1.0).simplify(1.4); return max(p.geoms, key=lambda a: a.area) if p.geom_type != 'Polygon' else p

    def ij(s, t, u): return int(round((u - s.u0) / G)), int(round((t - s.t0) / G))
    def inside(s, t, u, m=None):
        i, j = s.ij(t, u); m = s.town if m is None else m; return 0 <= i < s.nu and 0 <= j < s.nt and bool(m[i, j])
    def height(s, t, u): i, j = s.ij(t, u); return s.h[min(max(i, 0), s.nu - 1), min(max(j, 0), s.nt - 1)]
    def shoreu(s, t):
        """Where the town's ground begins at t."""
        j = min(max(s.ij(t, 0)[1], 0), s.nt - 1); c = np.flatnonzero(s.town[:, j]); return s.U[c[0]] if len(c) else None

    def spot(s, a, b):
        """A place in town from the table's a (-1..1 along the shore) and b (0..1 inland)."""
        u = s.umin + (s.umax - s.umin) * b; m = s.town & (np.abs(s.UU - u) < 14)
        if not m.any(): m = s.town
        ts = s.TT[m]; t = np.quantile(ts, 0.03 + 0.94 * (a + 1) / 2); c = np.argwhere(s.town); d = np.hypot(s.T[c[:, 1]] - t, s.U[c[:, 0]] - u) - np.minimum(s.dist_in[s.town], 12) * 0.8; k = c[int(np.argmin(d))]; return float(s.T[k[1]]), float(s.U[k[0]])

    # ------------------------------------------------------------------ districts
    def districts(s):
        s.mir = s.r.choice((1, -1)) if s.pid not in ('constantinople', 'venice') else 1; ren = s.c.get('rename', {}); s.zones = []
        for z, n, a, b, f in s.c['districts']:
            if f > s.size: continue
            j = s.r.uniform(-0.06, 0.06); t, u = s.spot(max(-1, min(1, a * s.mir + j)), min(1, max(0, b + s.r.uniform(-0.04, 0.04))))
            if any(math.hypot(t - q[2], u - q[3]) < 7 for q in s.zones): continue
            s.zones.append([z, ren.get(n, n), t, u])
        pts = np.array([(q[2], q[3]) for q in s.zones]); wt = np.array([{'commercial': 6, 'civic': 4}.get(q[0], 0) for q in s.zones])
        D = np.stack([np.hypot(s.TT - p[0], s.UU - p[1]) for p in pts]); s.zmap = np.argmin(D, 0); s.zones_poly = []
        try: vd = voronoi_diagram(MultiPoint([tuple(p) for p in pts]), envelope=box(-600, -600, 900, 900)); cells = list(vd.geoms)
        except Exception: cells = []
        out = s.outline.buffer(8)
        for q in s.zones:
            c = [v for v in cells if v.contains(Point(q[2], q[3]))]; p = (c[0].intersection(out) if c else out); p = max(p.geoms, key=lambda a: a.area) if p.geom_type != 'Polygon' else p; s.zones_poly.append([q[0], [[round(x, 1), round(y, 1)] for x, y in p.simplify(0.8).exterior.coords[:-1]], q[1]])

    def zone_at(s, t, u): i, j = s.ij(t, u); return int(s.zmap[min(max(i, 0), s.nu - 1), min(max(j, 0), s.nt - 1)])
    def seeds(s, z): return [(q[2], q[3]) for q in s.zones if q[0] == z]

    def name(s, k):
        pool = s.c['names'].get(k) or s.c['names'].get('street') or ['Path']; i = s.names_used[k]; s.names_used[k] += 1
        if i == 0 and k not in ('main',): s.r_order = getattr(s, 'r_order', {}); s.r_order[k] = s.r.sample(pool, len(pool))
        p = getattr(s, 'r_order', {}).get(k, pool)
        if i < len(p): return p[i]
        if k == 'main': return s.name('street')
        return p[i % len(p)] + ' ' + ('II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI')[min(9, i // len(p) - 1)]

    # ------------------------------------------------------------------ what is taken
    def near(s, poly):
        a, b, c, d = poly.bounds; out = set()
        for i in range(int(a // 24), int(c // 24) + 1):
            for j in range(int(b // 24), int(d // 24) + 1): out.update(s.hash[(i, j)])
        return out

    def claim(s, poly, what):
        k = len(s.reserve); s.reserve.append((poly, what)); a, b, c, d = poly.bounds
        for i in range(int(a // 24), int(c // 24) + 1):
            for j in range(int(b // 24), int(d // 24) + 1): s.hash[(i, j)].append(k)

    def free(s, poly, gap=0.0, over=(), water=False, slope=3.4, edge=True):
        p = poly.buffer(gap, join_style=2) if gap else poly
        for k in s.near(p):                                                   # (`gap` is kept from other houses, not from the way they stand on)
            q, what = s.reserve[k]
            if what in over: continue
            v = poly if what in ('street', 'square', 'canal') else p
            if v.intersects(q) and v.intersection(q).area > (0.008 if what == 'house' and s.c.get('open') else 0.12): return False       # (a town that is to be walked: not even a corner in the neighbour's)
        m = s.shoal if water else s.town; hs = []
        for t, u in list(poly.exterior.coords[:-1]) + [(poly.centroid.x, poly.centroid.y)] + [((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) for a, b in zip(poly.exterior.coords, list(poly.exterior.coords)[1:])]:
            if edge and not s.inside(t, u, m): return False
            hs.append(s.height(t, u))
        return water or max(hs) - min(hs) < slope

    def put(s, b, t, u, face, use='', trade='', zone=None):
        p = Polygon(rect(t, u, b['w'], b['d'], face)); s.claim(p, 'house'); f = unit(face); dw = Polygon(rect(t + f[0] * (b['d'] / 2 + 1.0), u + f[1] * (b['d'] / 2 + 1.0), 1.8, 2.0, face)); s.claim(dw, 'door')
        s.placed.append([b['name'], round(t, 2), round(u, 2), round(face % 360, 1), s.zone_at(t, u) if zone is None else zone, use, trade]); return p

    def door_ok(s, b, t, u, face):
        f = unit(face); dw = Polygon(rect(t + f[0] * (b['d'] / 2 + 1.0), u + f[1] * (b['d'] / 2 + 1.0), 1.6, 1.8, face)); return not any(s.reserve[k][1] in ('house', 'canal', 'fence') and s.reserve[k][0].intersects(dw) for k in s.near(dw))

    # ------------------------------------------------------------------ squares
    def square(s, t, u, w, d, name, paving='earth', role='', **o):
        """The clear, level place nearest to (t, u) with room for w by d; [t, u] of its middle, or None."""
        for shrink in (1.0, 0.8, 0.62, 0.48):
            W, D = w * shrink, d * shrink; m = s.town.copy()
            for p, what in s.reserve: m &= ~s.raster(p.buffer(1.5))
            kt, ku = max(1, int(round(W / G))), max(1, int(round(D / G))); e = nd.binary_erosion(m, np.ones((ku | 1, kt | 1))); c = np.argwhere(e)
            if not len(c): continue
            rise = nd.maximum_filter(s.h, (ku, kt)) - nd.minimum_filter(s.h, (ku, kt))
            if s.c.get('open') and shrink > 0.5:                                # (Stage 2.49: no terrace cut deep into a hillside: rather a smaller square)
                c = c[rise[c[:, 0], c[:, 1]] < 3.4]
                if not len(c): continue
            cost = np.hypot(s.T[c[:, 1]] - t, s.U[c[:, 0]] - u) + 5 * np.maximum(0, rise[c[:, 0], c[:, 1]] - 1.2); k = c[int(np.argmin(cost))]
            if cost.min() > 70 and shrink > 0.5: continue
            t, u = float(s.T[k[1]]), float(s.U[k[0]]); W, D = min(W, (kt | 1) * G), min(D, (ku | 1) * G); a = [round(t - W / 2, 1), round(u - D / 2, 1), round(t + W / 2, 1), round(u + D / 2, 1)]
            if role: o['role'] = role
            s.squares.append([name, paving] + a + [o]); s.claim(box(*a), 'square'); return t, u, W, D
        s.log.append('no room for a square: ' + name); return None

    # ------------------------------------------------------------------ ways
    def graph(s):
        """The town's ground as a net of steps, uphill dearer than along; what stands in the way is left out."""
        m = nd.binary_erosion(s.town, iterations=1) if s.dist_in.max() > 14 else s.town; m = m | False
        for p, what in s.reserve:
            if what in ('house', 'canal'): m &= ~s.raster(p.buffer(2.6 if what == 'house' else 0.5))
        s.way = m; idx = -np.ones(m.shape, int); c = np.argwhere(m); idx[m] = np.arange(len(c)); s.cells = c; s.idx = idx; w = s.o.get('wiggle', 0.5); n = nd.gaussian_filter(s.np.rand(*m.shape), 2.2); n = (n - n.min()) / (np.ptp(n) or 1); near = np.exp(-s.dist_in / 6.0); ex = (1 + w * 2.2 * n + near * 0.8)
        I, J, V = [], [], []
        for di, dj in ((0, 1), (1, 0), (1, 1), (1, -1), (1, 2), (2, 1), (1, -2), (2, -1)):
            a = idx[max(0, 0):s.nu - di, max(0, -dj):s.nt - max(0, dj)]; b = idx[di:, max(0, dj):s.nt + min(0, dj)]; ha = s.h[0:s.nu - di, max(0, -dj):s.nt - max(0, dj)]; hb = s.h[di:, max(0, dj):s.nt + min(0, dj)]; ea = ex[0:s.nu - di, max(0, -dj):s.nt - max(0, dj)]; k = (a >= 0) & (b >= 0); l = math.hypot(di, dj) * G; gr = np.abs(ha - hb)[k] / l; I.append(a[k]); J.append(b[k]); V.append(l * (1 + (gr * 7) ** 2) * ea[k])
        I, J, V = map(np.concatenate, (I, J, V)); s.net = csr_matrix((V, (I, J)), shape=(len(c), len(c)))

    def cell(s, t, u):
        d = np.hypot(s.T[s.cells[:, 1]] - t, s.U[s.cells[:, 0]] - u); return int(np.argmin(d))

    def network(s, extra=None):
        """The points of the net that streets, squares and the quay already reach."""
        m = np.zeros((s.nu, s.nt), np.uint8)
        for st in s.streets: cv2.polylines(m, [np.round(np.array([((x - s.t0) / G, (y - s.u0) / G) for x, y in st[3]])).astype(np.int32)], False, 1, 1)
        for q in s.squares: a, b = s.ij(q[2], q[3]); c, d = s.ij(q[4], q[5]); m[a:c + 1, b:d + 1] = 1
        for j in range(s.nt):
            if s.front[j] == s.front[j]:
                i = s.ij(0, s.front[j])[0]; m[max(0, i - 1):i + 2, j] = 1
        if extra is not None: m |= extra.astype(np.uint8)
        return (m > 0) & s.way

    def path(s, k, src):
        """The easiest way from what is already there (src) to point k of the net."""
        idx = s.idx[src]; idx = idx[idx >= 0]
        if not len(idx): return None
        d, pre, _ = dijkstra(s.net, directed=False, indices=idx, min_only=True, return_predecessors=True)
        if not np.isfinite(d[k]): return None
        p = [k]
        while pre[p[-1]] >= 0 and len(p) < 4000: p.append(int(pre[p[-1]]))
        return p[::-1]

    def smooth(s, p):
        P = [(float(s.T[s.cells[k][1]]), float(s.U[s.cells[k][0]])) for k in p]
        if len(P) < 2: return P
        L = list(LineString(P).simplify(1.7).coords)
        for _ in range(2):
            if len(L) < 3: break
            Q = [L[0]]
            for a, b in zip(L, L[1:]): Q += [(a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25), (a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75)]
            L = Q[:1] + Q[2:-2] + [L[-1]] if len(Q) > 5 else L
        l = LineString(L).simplify(0.35); q = l.buffer(1.6)
        if any(s.reserve[k][1] == 'house' and s.reserve[k][0].intersects(q) for k in s.near(q)): l = LineString(P).simplify(0.3)     # (a corner cut through a house)
        return [(round(float(x), 1), round(float(y), 1)) for x, y in l.coords]

    def street(s, pts, kind, w, name=None):
        l = LineString(pts)
        for q in s.squares:                                                       # (it ends where it comes out on a square)
            b = box(*q[2:6]).buffer(-0.6)
            if l.intersects(b): r = l.difference(b); l = max(r.geoms, key=lambda a: a.length) if r.geom_type.startswith('Multi') and not r.is_empty else r
            if l.is_empty: return False
        if l.length < 5: return False
        if s.c.get('open'):
            cut = s.beside(l, w)
            if cut is not None:
                name = name or s.name({'main': 'main', 'street': 'street'}.get(kind, 'lane')); return any([s.lay(q, kind, w, name) for q in cut])
        return s.lay(l, kind, w, name)

    def beside(s, l, w):
        """Stage 2.49: a street that would run along beside another, half on it, uses that one instead: what is left of it, or None if it keeps clear."""
        from shapely.ops import substring, unary_union, nearest_points
        old = [LineString(e[3]) for e in s.streets if e[1] != 'bridge' and len(e[3]) > 1]
        if not old: return None
        u = unary_union([o.buffer(e[2] / 2 + w / 2 + 0.6, cap_style=2) for o, e in zip(old, [e for e in s.streets if e[1] != 'bridge' and len(e[3]) > 1])]); n = max(4, int(l.length / 0.5)); on = [u.covers(l.interpolate(i / n, normalized=True)) for i in range(n + 1)]
        runs = []; step = l.length / n
        for i, q in enumerate(on):
            if runs and runs[-1][0] == q: runs[-1][2] = i
            else: runs.append([q, i, i])
        gone = [r for r in runs if r[0] and (r[2] - r[1]) * step > w + 8.0]
        if not gone: return None
        net = unary_union(old); out = []; at = 0
        for r in gone + [[1, n, n]]:
            if (r[1] - at) * step > 6.0:
                p = [tuple(c) for c in substring(l, at / n, r[1] / n, normalized=True).coords]
                if at > 0: q = nearest_points(net, Point(p[0]))[0]; p = [(q.x, q.y)] + p
                if r[1] < n: q = nearest_points(net, Point(p[-1]))[0]; p = p + [(q.x, q.y)]
                out.append(LineString(p).simplify(0.3))
            at = r[2]
        return out

    def lay(s, l, kind, w, name=None):
        if l.length < 5: return False
        for f in (1.0, 0.8, 0.62, 0.5):                                             # (narrower where it must squeeze by)
            q = l.buffer(w * f / 2 - 0.05, cap_style=2, join_style=2)
            if not any(s.reserve[k][1] == 'house' and s.reserve[k][0].intersection(q).area > 0.6 for k in s.near(q)): break
        w = round(max(2.0, w * f), 1)
        pts = [[round(x, 1), round(y, 1)] for x, y in l.coords]; rise = max((abs(s.height(*a) - s.height(*b)) / max(1, math.dist(a, b)) for a, b in zip(pts, pts[1:]) if math.dist(a, b) > 3), default=0)
        k = kind if kind != 'earthlane' else 'earth'
        if rise > 0.24 and w <= 4.6 and k == 'lane': k = 'steps'
        name = name or s.name({'main': 'main', 'street': 'street'}.get(kind, 'lane'))
        for k_, p_ in (s.stairs(l, k) if s.c.get('open') and k != 'steps' else [(k, pts)]): s.streets.append([name, k_, min(w, 4.6) if k_ == 'steps' and k != 'steps' else w, p_])
        s.claim(l.buffer(w / 2 - 0.05, cap_style=2, join_style=2), 'street'); return True

    def stairs(s, l, k, steep=0.34):
        """Stage 2.49: where a street climbs too steeply for a cart it goes up in steps (Porto, Funchal): the street in stretches, [kind, points]."""
        n = max(2, int(round(l.length / 2.5))); P = [l.interpolate(i / n, normalized=True) for i in range(n + 1)]; H = nd.gaussian_filter1d([s.height(p.x, p.y) for p in P], 1.0, mode='nearest'); g = np.abs(np.diff(H)) / (l.length / n) > steep
        g = nd.binary_dilation(nd.binary_closing(np.pad(g, 4), iterations=3)[4:-4], iterations=1) if g.any() else g
        runs = []
        for i, q in enumerate(g):
            if runs and runs[-1][0] == q: runs[-1][2] = i + 1
            else: runs.append([q, i, i + 1])
        while len(runs) > 1 and min(b - a for _, a, b in runs) < 3:                  # (no stretch so short that it is neither)
            j = min(range(len(runs)), key=lambda i: runs[i][2] - runs[i][1]); runs[j][0] = not runs[j][0]; out = []
            for r in runs:
                if out and out[-1][0] == r[0]: out[-1][2] = r[2]
                else: out.append(r)
            runs = out
        if len(runs) == 1: return [('steps' if runs[0][0] else k, [[round(x, 1), round(y, 1)] for x, y in l.coords])]
        cut = []
        from shapely.ops import substring
        for q, a, b in runs: cut.append(('steps' if q else k, [[round(x, 1), round(y, 1)] for x, y in substring(l, a / n, b / n, normalized=True).coords]))
        return cut

    def kindof(s, k): return k if s.o.get('outer') != 'earth' or k == 'canal' else ('main' if k == 'main' and s.size == 2 and s.key in ('ming', 'siam', 'joseon', 'mexico', 'maya', 'coromandel', 'burma') else 'earth')

    def link(s, t, u, kind, w):
        """A street from what is there to (t, u)."""
        p = s.path(s.cell(t, u), s.network()); return bool(p) and len(p) > 3 and s.street(s.smooth(p), s.kindof(kind), w, s.name(kind))

    def grow(s, far, dead=0.0, most=140, kind='lane', w=None, least=0.0):
        """Lanes, until nobody lives further than `far` from one."""
        w = w or s.wid[2]
        inner = s.way & (s.dist_in > 3.0); bad = np.zeros_like(s.way)
        for n in range(most):
            net = s.network(); d = nd.distance_transform_edt(~net) * G; d[~inner | bad] = 0; k = int(np.argmax(d + 0.02 * s.dist_in * (d > 0))); i, j = divmod(k, s.nt)
            if d[i, j] < far: break
            c = s.idx[i, j]; p = s.path(int(c), net)
            if not p or len(p) < 3: bad |= np.hypot(s.TT - s.T[j], s.UU - s.U[i]) < 8; continue
            pts = p
            if s.r.random() > dead:
                a = s.cells[p[0]]; r = max(14.0, d[i, j] * 1.1); far2 = net & (np.hypot(s.TT - s.T[a[1]], s.UU - s.U[a[0]]) > r); q = s.path(int(c), far2)
                if q and len(q) > 2 and len(q) * G < 90 and len(set(q) & set(p)) < 4: pts = p + q[::-1][1:]
            wide = w if n > 5 or s.size == 0 else s.wid[1]
            if not s.street(s.smooth(pts), s.kindof('street' if wide > w else kind), wide, s.name('street' if wide > w else 'lane')): bad |= np.hypot(s.TT - s.T[j], s.UU - s.U[i]) < 5

    # ------------------------------------------------------------------ buildings along the ways
    def slots(s, step=3.0):
        """Places along every street, round every square and behind the quay: (point on its edge, the way it runs, the way in, street)."""
        out = []
        for st in s.streets:
            l = LineString(st[3]); n = max(1, int(l.length / step))
            for k in range(n + 1):
                a = l.interpolate(k * l.length / n); b = l.interpolate(min(l.length, k * l.length / n + 1.0)); c = l.interpolate(max(0, k * l.length / n - 1.0)); d = (b.x - c.x, b.y - c.y); L = math.hypot(*d) or 1; d = (d[0] / L, d[1] / L)
                for sg in (1, -1): nn = (-d[1] * sg, d[0] * sg); out.append((a.x + nn[0] * st[2] / 2, a.y + nn[1] * st[2] / 2, d, nn, st[0]))
        for q in s.squares:
            a, b, c, d = q[2:6]
            for (x0, y0, x1, y1, nn) in ((a, b, c, b, (0, -1)), (a, d, c, d, (0, 1)), (a, b, a, d, (-1, 0)), (c, b, c, d, (1, 0))):
                L = math.hypot(x1 - x0, y1 - y0); n = max(1, int(L / step))
                for k in range(n + 1): out.append((x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n, (abs(nn[1]), abs(nn[0])), nn, q[0]))
        for j in range(0, s.nt, 2):
            if s.front[j] == s.front[j]: out.append((s.T[j], s.front[j], (1, 0), (0, 1), 'quay'))
        return out

    def targets(s, b):
        z = b['at']; gz = {'worship': 'civic', 'harbour': 'quay', 'commercial': 'market', 'civic': 'civic', 'fishery': 'fishery', 'industrial': 'industrial', 'residential': 'residential', 'defence': 'edge'}
        if not z: z = gz[b['group']]
        if s.c.get('open') and b['role'] == 'Shipyard': return [(k * s.R * 0.45, s.umin) for k in (0.8 * s.mir, -0.8 * s.mir, 0.55 * s.mir, -0.55 * s.mir, 0.1)]        # (Stage 2.49: by the water, not on the hill)
        if z == 'market': return [s.market]
        if z == 'quarter': return [(q[2], q[3]) for q in s.zones if q[1] == b['kw']['quarter']] or [s.market]
        if z == 'quay': return [(k * s.R * 0.45, s.umin) for k in (0.35 * s.mir, -0.4 * s.mir, 0.75 * s.mir, -0.8 * s.mir, 0.1)]
        if z == 'edge':
            c = np.argwhere(s.town & (s.dist_in < 14) & (s.UU > s.umin + 0.4 * (s.umax - s.umin))); c = c if len(c) else np.argwhere(s.town); k = [c[s.np.randint(len(c))] for _ in range(6)]; return [(s.T[q[1]], s.U[q[0]]) for q in k]
        q = s.seeds(z)
        if not q and z == 'industrial': q = [(s.R * 0.6 * s.mir, s.umin + 6)]
        q = sorted(q, key=lambda a: math.hypot(a[0], a[1] - 30)) or [s.market]; return q

    def facing(s, b, want):
        """Which way sacred and public buildings look: churches with the altar to the east, mosques with their backs to Mecca, Chinese halls to the south."""
        k = b['kind']; f = None
        o, si = s.g['out'], s.g['side']; to = lambda wx, wz: math.degrees(math.atan2(wx * si[0] + wz * si[1], wx * o[0] + wz * o[1]))
        if k in ('church', 'greek', 'rus_church', 'stave') or b['name'] == 'Iberia_Church': f = to(-1, 0); f = min((want + q for q in (0, 90, 180, 270)), key=lambda a: abs((a - f + 180) % 360 - 180)) if s.size else f
        elif b['role'].startswith('Mosque'): m = MECCA; f = to(s.g['shore'][0] - m[0], s.g['shore'][1] - m[1])
        elif k in ('cnhall', 'cncourt', 'drumtower') and s.key in CONT: f = to(0, 1); f = min((want + q for q in (0, 90, 180, 270)), key=lambda a: abs((a - f + 180) % 360 - 180))
        elif k in ('shikhara', 'gopura', 'deul', 'kerala', 'kalan', 'candi'): f = to(1, 0); f = min((want + q for q in (0, 90, 180, 270)), key=lambda a: abs((a - f + 180) % 360 - 180)) if s.kind in ('temple', 'alun', 'grid') else f
        return want if f is None else f

    def big(s, b, tgt, use, court=9.0):
        """A great building on ground of its own, with clear ground before it."""
        if s.c.get('open') and b['name'] == 'Iberia_Church': b = dict(b, d=32.0)                    # (its apse stands out behind: found when Lagos was opened)
        w, d = b['w'], b['d']; m = s.town.copy()
        for p, what in s.reserve: m &= ~s.raster(p.buffer(1.0))
        edt = nd.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1] * G; c = np.argwhere(edt >= min(w, d) / 2 + 1)
        if not len(c): return False
        cost = np.hypot(s.T[c[:, 1]] - tgt[0], s.U[c[:, 0]] - tgt[1]); o = np.argsort(cost); mt, mu = s.market
        for sl in (3.0, 5.0, 8.0):
            for k in o[:: max(1, len(o) // 900)]:
                if cost[k] > s.R * 0.95: break
                t, u = float(s.T[c[k][1]]), float(s.U[c[k][0]]); base = math.degrees(math.atan2(mt - t, -(mu - u))); snap = round(base / 90) * 90; f0 = s.facing(b, snap)
                for f in ([f0] if b['role'].startswith('Mosque') else [f0, f0 + 90, f0 - 90, f0 + 180]):
                    p = Polygon(rect(t, u, w + 1.6, d + 1.6, f)); v = unit(f); q = Polygon(rect(t + v[0] * (d + court) / 2, u + v[1] * (d + court) / 2, w * 0.8, court, f))
                    if s.free(p, slope=sl) and s.free(q, over=('square', 'street', 'court'), slope=sl + 1, edge=False) and s.inside(t + v[0] * (d / 2 + court - 2), u + v[1] * (d / 2 + court - 2)): s.put(b, t, u, f, use); s.claim(q, 'court'); s.courts.append((t + v[0] * (d / 2 + 3), u + v[1] * (d / 2 + 3))); return True
        return False

    def site(s, b, tgt, use, slots, reach=None, setback=0.0):
        """A building the game needs, on the frontage nearest to where it belongs."""
        w, d = b['w'], b['d']; best = sorted(slots, key=lambda a: math.hypot(a[0] - tgt[0], a[1] - tgt[1]))
        for a in best[:520]:
            face = math.degrees(math.atan2(-a[3][0], a[3][1])); t, u = a[0] + a[3][0] * (d / 2 + 0.15 + setback), a[1] + a[3][1] * (d / 2 + 0.15 + setback); p = Polygon(rect(t, u, w, d, face))
            if s.free(p, 0.35) and s.door_ok(b, t, u, face): s.put(b, t, u, face, use); return True
        return False

    def wanted(s, big):
        out = []
        for b in s.B.values():
            n = b['n'][s.size]
            if not n and b['role'] in ('Council', 'Tavern', 'Shipyard', 'Store') and b['n'][s.size0]: n = 1              # (what the game cannot do without)
            if not b['role'] or not n or b['group'] == 'defence' and b['role'] in ('Gate', 'Tower'): continue
            if (b['w'] * b['d'] >= 210) != big: continue
            t = s.targets(b)
            for k in range(n): out.append((k, b, t[k % len(t)]))
        order = {'Church': 0, 'Cathedral': 0, 'Mosque': 0, 'Temple': 0, 'Great_Temple': 0, 'Basilica': 0, 'Council': 1, 'Palace': 1, 'Castle': 2, 'Guild': 3, 'Tavern': 3, 'Shipyard': 3, 'Store': 4}; out.sort(key=lambda a: (a[0], order.get(a[1]['role'], 5), -a[1]['w'] * a[1]['d'])); return out

    def castle(s):
        import collections as _c
        s.towers = []; s.keep = None
        if not s.c.get('open'): return
        if s.pid in CASTLES:
            tt, tu, w, d, k = CASTLES[s.pid]; m = s.town.copy(); mt, mu = s.market
            for p, what in s.reserve: m &= ~s.raster(p.buffer(6.0))
            kt, ku = int(round((w + 3) / G)) | 1, int(round((d + 3) / G)) | 1; c = np.argwhere(nd.binary_erosion(m, np.ones((ku, kt))))
            if not len(c): s.log.append('no room for the castle')
            else:
                rise = (nd.maximum_filter(s.h, (ku, kt)) - nd.minimum_filter(s.h, (ku, kt)))[c[:, 0], c[:, 1]]; cost = np.hypot(s.T[c[:, 1]] - tt, s.U[c[:, 0]] - tu) + 14 * np.maximum(0, rise - 1.5); q = c[int(np.argmin(cost))]; t, u = float(s.T[q[1]]), float(s.U[q[0]])
                f = 's' if u - mu > abs(t - mt) * 0.6 else ('w' if t < mt else 'e'); v = {'s': (0, -1), 'e': (-1, 0), 'w': (1, 0)}[f]
                if f != 's': w, d = d, w
                a = [round(t - w / 2, 1), round(u - d / 2, 1), round(t + w / 2, 1), round(u + d / 2, 1)]; e = (w if v[0] else d) / 2; s.keep = a + [list(v), k, round(float(rise.min()), 1)]
                s.claim(box(*a).buffer(1.6, join_style=2), 'house'); g = [(t + v[0] * (e + x), u + v[1] * (e + x)) for x in (1.0, 6.0)]; s.claim(LineString(g).buffer(3.0, cap_style=2), 'court'); s.courts.append(g[1]); s.gateway = [[round(z, 1) for z in (t + v[0] * (e - 1.0), u + v[1] * (e - 1.0))], [round(z, 1) for z in g[1]]]
        if s.pid in HARBOUR_TOWERS:
            tt, tu = HARBOUR_TOWERS[s.pid]; m = s.town.copy()
            for p, what in s.reserve: m &= ~s.raster(p.buffer(1.0))
            edt = nd.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1] * G; c = np.argwhere(edt >= 7.0); c = c[np.argsort(np.hypot(s.T[c[:, 1]] - tt, s.U[c[:, 0]] - tu))]
            for i, j in c[:400]:
                t, u = float(s.T[j]), float(s.U[i]); p = Point(t, u).buffer(7.2)
                if s.free(p, slope=4.0): s.towers.append(['Tower', round(t, 1), round(u, 1)]); s.claim(p, 'house'); q = math.hypot(t, 45 - u) or 1; g = LineString([(t - t / q * 4, u + (45 - u) / q * 4), (t - t / q * 9, u + (45 - u) / q * 9)]); s.claim(g.buffer(1.5, cap_style=2), 'court'); s.courts.append(g.coords[-1]); break
            else: s.log.append('no room for the tower by the harbour')

    def landmarks(s):
        s.courts = []; s.castle()
        for k, b, t in s.wanted(True):
            if b['kind'] == 'shed' and b['at'] in ('industrial', 'fishery') or b['at'] == 'quay':
                sd = s.seeds(b['at']) or [t]; t = min(sd, key=lambda a: a[1]) if b['at'] != 'quay' else t; t = (t[0], s.umin)
            if not s.big(b, t, b['role'], 7.0 if b['group'] not in ('worship', 'civic') else 10.0): s.log.append('no room for ' + b['name'])

    def services(s):
        sl = s.slots()
        for k, b, t in s.wanted(False):
            if b['role'] in getattr(s, 'early', ()): continue
            if b['role'] in ('Granary', 'Field_Watch', 'Rack', 'Bear_Cage', 'Mound'): s.later.append((b, t)); continue
            if b['kind'] in ('platform', 'tomb', 'mill', 'watch', 'totem', 'kraal', 'mound', 'pillar_tomb', 'torii', 'inaw', 'rewe', 'dancering', 'paifang', 'trilithon', 'drums', 'pagoda', 'stupa') or b['at'] == 'edge' or not sl:
                if s.big(b, t, b['role'], 3.0): continue
            if not s.site(b, t, b['role'], sl) and not s.big(b, t, b['role'], 2.5): s.log.append('no room for ' + b['name'])

    def pick(s, z, last='', wmax=99.0, quarter=''):
        A = s.qw_.get(quarter) or s.zw[z]; L = [(b, w) for b, w in A if b['w'] <= wmax and (b['name'] != last or len(A) < 3) and not b['kw'].get('water')]
        if not L: return None
        r = s.r.random() * sum(w for _, w in L)
        for b, w in L:
            r -= w
            if r <= 0: return b
        return L[-1][0]

    def frontage(s, pts, hw, sg, det=None, back=0.0, run=(3, 7), zone=None, close=False):
        """Fill one side of a way with buildings: wall to wall in rows, or each on its own with gaps det=(least, most)."""
        l = LineString(pts); L = l.length; x = 0.6; left = 0; last = ''; miss = 0; n = 0
        while x < L - 3.0:
            zi = s.zone_at(*[c + o for c, o in zip(l.interpolate(min(L, x + 3)).coords[0], (0, 0))]) if zone is None else zone; z = s.zones[zi][0]
            if left <= 0: left = s.r.randint(*run)
            done = False
            for tr in range(4):
                b = s.pick(z, last, L - x + 1.2, s.zones[zi][1]) if tr < 3 else min((q for q, _ in s.zw[z] if not q['kw'].get('water')), key=lambda q: q['w'], default=None)
                if b is None: continue
                w, d = b['w'], b['d']
                if x + w > L + 1.0: continue
                a, c = l.interpolate(x), l.interpolate(min(L, x + w)); m = ((a.x + c.x) / 2, (a.y + c.y) / 2); v = (c.x - a.x, c.y - a.y); q = math.hypot(*v) or 1; v = (v[0] / q, v[1] / q); nn = (-v[1] * sg, v[0] * sg); mid = l.interpolate(min(L, x + w / 2)); bow = max(0.0, (mid.x - m[0]) * nn[0] + (mid.y - m[1]) * nn[1])
                off = hw + bow + back + (s.r.uniform(0, 0.8) if det else 0.0) + 0.02; t, u = m[0] + nn[0] * (off + d / 2), m[1] + nn[1] * (off + d / 2); face = math.degrees(math.atan2(-nn[0], nn[1])) + (s.r.uniform(-3, 3) if det and det[1] > 2 else 0); p = Polygon(rect(t, u, w, d, face)); zz = s.zone_at(t, u)
                if s.free(p, max(0.0, (det[0] * 0.5 if det else 0.0))) and s.door_ok(b, t, u, face):
                    tr_ = TRADES.get(s.zones[zz][0], ['']); s.put(b, t, u, face, '', s.r.choice(tr_) if s.o.get('outer') != 'earth' or s.key in ('ming', 'japan', 'joseon', 'malabar', 'bengal', 'burma', 'siam', 'java', 'malay', 'ryukyu', 'vietnam', 'coromandel', 'swahili') else ''); last = b['name']; x += w; left -= 1; done = True; n += 1
                    if det: x += s.r.uniform(*det)
                    elif left <= 0: x += 2.0
                    break
            if not done: x += 1.5
        return n

    def fill(s, det=None, run=(3, 7), only=None):
        order = {'main': 0, 'street': 1, 'canal': 1, 'steps': 2, 'lane': 2, 'earth': 1, 'path': 3}
        for q in s.squares:
            if q[6].get('soft'): continue
            a, b, c, d = q[2:6]
            for p, sg in ((((a, b), (c, b)), -1), (((a, d), (c, d)), 1), (((a, b), (a, d)), 1), (((c, b), (c, d)), -1)): s.frontage(p, 0.3, sg, det, run=run)
        fr = [(s.T[j], s.front[j]) for j in range(s.nt) if s.front[j] == s.front[j]]
        if len(fr) > 2: s.frontage(LineString(fr).simplify(1.2).coords, 0.4, 1, det, run=run)
        for st in sorted(s.streets, key=lambda q: (order.get(q[1], 2), -q[2])):
            if st[1] == 'path': continue
            for sg in (1, -1): s.frontage(st[3], st[2] / 2, sg, det, back=0.0 if order.get(st[1], 2) < 2 or not det else 0.4, run=run)

    def strew(s, gap, zones=None, most=400, facing=None, far=0.0, tries=None, pickz=None):
        """Houses standing free wherever there is room, each with `gap` round it."""
        c = np.argwhere(s.town & (s.dist_in > 3)); n = 0; o = s.np.permutation(len(c))
        for k in o[:tries or 2600]:
            t, u = float(s.T[c[k][1]]) + s.r.uniform(-1, 1), float(s.U[c[k][0]]) + s.r.uniform(-1, 1); zi = s.zone_at(t, u); z = s.zones[zi][0]
            if zones and z not in zones: continue
            b = s.pick(pickz or z)
            if b is None: continue
            f = facing(t, u) if facing else s.r.uniform(0, 360)
            if s.free(Polygon(rect(t, u, b['w'], b['d'], f)), gap / 2) and s.free(Polygon(rect(t, u, b['w'], b['d'], f)), 1.2, over=('street',) if False else ()): s.put(b, t, u, f); n += 1
            if n >= most: break
        return n

    def lesser(s):
        """Granaries, watch platforms and the like, among the houses."""
        for b, tgt in s.later:
            h = [q for q in s.placed if s.B[q[0]]['group'] in ('residential', 'civic')]; s.r.shuffle(h); ok = False
            for q in sorted(h, key=lambda a: math.hypot(a[1] - tgt[0], a[2] - tgt[1]) + s.r.uniform(0, 30))[:40]:
                for k in range(8):
                    a = s.r.uniform(0, 6.28); r = (s.B[q[0]]['w'] + s.B[q[0]]['d']) / 4 + (b['w'] + b['d']) / 4 + s.r.uniform(1.5, 5); t, u = q[1] + r * math.cos(a), q[2] + r * math.sin(a); f = s.r.uniform(0, 360)
                    if s.free(Polygon(rect(t, u, b['w'], b['d'], f)), 0.7): s.put(b, t, u, f, b['role']); ok = True; break
                if ok: break
            if not ok: s.log.append('no room for ' + b['name'])

    # ------------------------------------------------------------------ how towns grow
    def begin(s, mk=None, ck=None, paved=True):
        S = s.size; pv = ('cobble', 'flag') if paved else ('earth', 'earth'); sq = s.c['names'].get('square', ['Square']); mk = mk or ((18, 14), (30, 22), (42, 30))[S]
        w = s.wid[2]; cm = s.seeds('commercial') or [(0.0, s.umin + 10)]; m = min(cm, key=lambda a: math.hypot(a[0], a[1] - s.umin - 12)); m = (m[0] * 0.6, s.umin + mk[1] / 2 + 3 if s.size else m[1])
        pick = lambda *k: next((n for n in sq for q in k if q in n.lower()), sq[0]); s.market = m; r = s.square(m[0], m[1], *mk, sq[0], pv[0] if S else 'earth', 'market')
        if r: s.market = (r[0], r[1])
        s.later = []; s.sq = sq

    def quayways(s):
        """Stage 2.49: a street from the market straight down to the quay (or the beach), and one more from either half of the quay into the town."""
        if not s.squares: return
        q = s.squares[0]; m = np.zeros((s.nu, s.nt), bool); a, b = s.ij(q[2], q[3]); c, d = s.ij(q[4], q[5]); m[max(0, a):c + 1, max(0, b):d + 1] = 1; m &= s.way
        fr = [(s.T[j], s.front[j]) for j in range(s.nt) if s.front[j] == s.front[j]]; mid = (q[2] + q[4]) / 2
        if not fr:
            u = s.shoreu(mid); fr = [(mid, u + 5.5)] if u is not None else []
        if not fr or not m.any(): return
        near = min(fr, key=lambda e: abs(e[0] - mid) + 0.3 * abs(e[1] - q[3]))
        if q[3] - near[1] > 5:
            x = min(max(near[0], q[2] + 3), q[4] - 3); l = LineString([(round(x, 1), q[3]), (round(float(near[0]), 1), round(float(near[1]) - 1.5, 1))]); z = l.buffer(3)
            if not any(s.reserve[k][1] == 'house' and s.reserve[k][0].intersects(z) for k in s.near(z)): s.street(list(l.coords), 'street', 5.0); return
            p = s.path(s.cell(near[0], near[1] + 2), m)
            if p and len(p) > 2: P = s.smooth(p); s.street(P + [(round(float(near[0]), 1), round(float(near[1]) - 1.5, 1))] if len(P) > 1 else P, 'street', 5.0)

    def links(s, seeds=True):
        k = 0
        far = sorted([(q[2], q[3], q[0]) for q in s.zones], key=lambda a: (a[2] != 'civic', -a[1]))
        c = np.argwhere(s.way); back = c[np.argmax(s.U[c[:, 0]] - 0.25 * np.abs(s.T[c[:, 1]]))]; s.link(float(s.T[back[1]]), float(s.U[back[0]]), 'main', s.wid[0])
        for p in s.courts: s.link(p[0], p[1], 'street', s.wid[1])
        for t, u, z in far: s.link(t, u, 'street', s.wid[1])
        if s.size:
            for sg in (1, -1): q = c[np.argmax(sg * s.T[c[:, 1]] - 0.6 * np.abs(s.U[c[:, 0]] - s.umin - 0.45 * (s.umax - s.umin)))]; s.link(float(s.T[q[1]]), float(s.U[q[0]]), 'street', s.wid[1])

    def squares2(s):
        """The lesser squares, in the districts that have none."""
        n = (0, 1, 4)[s.size]; done = 0
        for z, nm, t, u in s.zones:
            if done >= n or z in ('industrial', 'fishery'): continue
            if any(math.hypot(t - (q[2] + q[4]) / 2, u - (q[3] + q[5]) / 2) < 45 for q in s.squares): continue
            a = (24, 18) if z == 'commercial' else (18, 15)
            if s.square(t, u, a[0], a[1], s.sq[(1 + done) % len(s.sq)], 'cobble' if s.o.get('outer') != 'earth' else 'earth', '' if z != 'residential' else 'play'): done += 1

    def canals_(s):
        n = CANALS.get(s.pid, 0)
        if not n or s.kind in ('grid', 'strand') and s.pid not in ISLETS: return
        mt, mu = s.market; T = s.TT[s.town]; a, b = np.quantile(T, 0.04), np.quantile(T, 0.96); ds = s.umax - s.umin; L = []
        # (Stage 2.52: from the sea and back to the sea, one running into another, as water that is to stay clean has to; the Rio di San Marco just past the end of the quay)
        if s.pid == 'venice': L = [('Canal Grande', 13.0, [(-122, -98), (-104, -40), (-104, 12), (-78, 40), (-30, 52), (8, 44), (52, 50), (76, 74), (74, 94), (90, 110), (112, 100)]), ('Rio di San Marco', 5.0, [(117, -34), (113, 20), (110, 45), (117, 70), (111, 103)]), ('Rio di Canaregio', 6.0, [(-104, -10), (-122, 20), (-112, 62), (-70, 84), (-10, 88), (40, 92), (74, 92)])]
        elif s.pid == 'amsterdam': L = [('Singel', 7.0, [(-46, -78), (-54, -46), (-60, -22), (-62, 24), (-48, 64), (-14, 86), (24, 92), (52, 80), (68, 46), (68, 6), (60, -20), (53, -44)])]          # (Stage 2.58: a ring of water round the old town, in from the harbour and out again)
        elif s.pid in ISLETS:                                                      # (Stage 2.79: a town of islets made by hand, with the sea let in between them: two canals or three from the water inland, and one across them)
            q = next(p for p, w in s.reserve if w == 'square').bounds; x0, x1 = q[0] - 6.5, q[2] + 6.5; far = [e for e in ((a + x0) / 2, (x1 + b) / 2) if ISLETS[s.pid] == 3]; xs = [x0, x1] + ([max(far, key=lambda e: abs(e - (x0 if e < x0 else x1)))] if far else []); up = max(s.umin + ds * .56, q[3] + 7)
            L = [(('Great canal', 'Canal of the Kitchens', 'Canal of the Tombs')[k], (8.0, 6.0, 6.0)[k], [(x, s.umin - 8), (x + (1 if x > 0 else -1), s.umin + ds * .5), (x, s.umax + 4)]) for k, x in enumerate(xs)] + [('Side canal', 5.5, [(a - 4, up), (0, up + 3), (b + 4, up)])]
        elif n: L = [('Canal' + (' ' + 'I' * (k + 1) if n > 1 else ''), 7.0, [(a + (b - a) * (k + 1) / (n + 1) + 4 * math.sin(k * 2), s.umin - 6), (a + (b - a) * (k + 1) / (n + 1) + 3, s.umin + ds * .5), (a + (b - a) * (k + 1) / (n + 1) - 2, s.umax + 6)]) for k in range(n)]
        for nm, w, p in L:
            if s.pid not in ('venice', 'amsterdam', *ISLETS):                                                 # (not through the market)
                e = (34 if p[1][0] >= mt else -34) if abs(p[1][0] - mt) < 32 else 0; p = [(x + e, y) for x, y in p]
            q = p
            for _ in range(3): q = [q[0]] + [v for e, f in zip(q, q[1:]) for v in ((e[0] * .75 + f[0] * .25, e[1] * .75 + f[1] * .25), (e[0] * .25 + f[0] * .75, e[1] * .25 + f[1] * .75))] + [q[-1]]
            if s.stone and len(s.g['walls']) > 5 and s.pid not in ('venice', 'amsterdam'):               # (Stage 2.72: and no farther than the town's own wall)
                g = LineString([v[:2] for v in s.g['walls']]).buffer(6.0); k = next((i for i, v in enumerate(q) if v[1] > 40 and LineString(q[i - 1:i + 1]).intersects(g)), None)
                if k: x = LineString(q[k - 1:k + 1]).difference(g); q = q[:k] + ([next(v for v in (x.geoms if x.geom_type.startswith('Multi') else [x]) if v.distance(Point(q[k - 1])) < .1).coords[-1]] if not x.is_empty else [])
            l = LineString(q).simplify(0.4); s.canals.append([nm, w, [[round(x, 1), round(y, 1)] for x, y in l.coords]]); s.claim(l.buffer(w / 2, cap_style=2), 'canal')
        s.waters = unary_union([LineString(p).buffer(w / 2, cap_style=1 if s.pid == 'venice' else 2) for _, w, p in s.canals])
        if s.c.get('open'):                                                       # (its banks: where they part water and land)
            [s.town.__iand__(~s.raster(LineString(p).buffer(w / 2 + 0.6))) for _, w, p in s.canals]; land = lambda x, y: max(s.height(x + a, y + b) for a in (-3, 0, 3) for b in (-3, 0, 3)) > 0.75
            for r in [r for g in (s.waters.geoms if s.waters.geom_type.startswith('Multi') else [s.waters]) for r in [g.exterior, *g.interiors]]:
                P = list(LineString(r.coords).simplify(0.12).segmentize(2.0).coords); ok = [land(*p) for p in P]; k = next((i for i in range(len(P)) if not ok[i]), 0); P = P[k:-1] + P[:k + 1]; ok = ok[k:-1] + ok[:k + 1]; run = []
                for p, o in list(zip(P, ok)) + [(None, False)]:
                    if o: run.append([round(p[0], 2), round(p[1], 2)])
                    else:
                        if len(run) > 2: s.banks.append(run)
                        run = []

    def bridge(s):
        """The banks of the canals tied together: what the ways make of a town cut in pieces."""
        for nm, w, p in s.canals:
            l = LineString(p); n = max(2, int(l.length / (6 if s.c.get('open') else 48))); last = -99
            for k in range(1, n):
                x = l.length * k / n
                if x - last < (40 if s.c.get('open') else 0): continue
                a, b = l.interpolate(x - 1), l.interpolate(x + 1); v = (b.x - a.x, b.y - a.y); q = math.hypot(*v); nn = (-v[1] / q, v[0] / q); m = l.interpolate(x); e = w / 2 + (7 if not s.c.get('open') else 6 if w > 8 else 3.6); pts = [(m.x - nn[0] * e, m.y - nn[1] * e), (m.x + nn[0] * e, m.y + nn[1] * e)]
                if all(s.inside(*z) for z in pts) and (not s.c.get('open') or LineString(pts).intersection(s.waters).length < w * 1.3) and not any(s.reserve[i][1] == 'house' and s.reserve[i][0].distance(LineString(pts)) < 2 for i in s.near(LineString(pts).buffer(3))): last = x; s.streets.append([s.bridgename(w), 'bridge', 3.4, [[round(c, 1) for c in z] for z in pts]]); s.claim(LineString(pts).buffer(1.7, cap_style=2), 'street')
        if s.pid == 'venice':                                                       # (the great one is where the Grand Canal turns)
            b = [g for g in s.streets if g[1] == 'bridge' and math.dist(*g[3]) > 20]
            if b: g = min(b, key=lambda g: abs(g[3][0][0] - 45)); g[0] = 'Ponte di Rialto'

    def bridgename(s, w):
        n = len([1 for g in s.streets if g[1] == 'bridge'])
        if s.pid != 'venice': return 'Bridge %d' % (n + 1)
        return ['Ponte della Paglia', 'Ponte dei Greci', 'Ponte San Polo', 'Ponte dei Frari', 'Ponte delle Guglie', 'Ponte San Barnaba', 'Ponte dei Pugni', 'Ponte dei Carmini', 'Ponte del Diavolo', 'Ponte dei Barcaroli', 'Ponte San Lorenzo', 'Ponte della Tana', 'Ponte dei Tre Archi', 'Ponte San Zulian'][n % 14]

    def organic(s):
        s.begin(); s.canals_(); s.landmarks(); s.squares2(); s.graph(); s.bridge(); s.c.get('open') and s.quayways(); s.links(); s.grow(s.o.get('block', 19) * 0.92, s.o.get('dead', 0.12)); s.services(); s.fill(s.o.get('detached')); s.lesser()
        if s.o.get('detached') and s.o['detached'][1] > 2.6: s.strew(3.0, most=(8, 25, 60)[s.size])

    def comb(s):
        """High street behind the waterfront, long plots between."""
        s.begin(); s.canals_(); s.landmarks(); s.squares2(); s.graph(); s.bridge(); dep = (s.umax - s.umin); rows = [min(46, dep * 0.45)] + ([96] if dep > 125 else []) + ([146] if dep > 180 else [])
        for k, du in enumerate(rows):
            run = []
            for j in range(0, s.nt):
                u0 = s.front[j] if s.front[j] == s.front[j] else s.shoreu(s.T[j])
                if u0 is None: continue
                u = nd_mean(s, j) + du
                if s.inside(s.T[j], u, s.way): run.append((s.T[j], u))
                else:
                    if len(run) * G > 24: s.ruled(run, 'main' if k == 0 else 'street')
                    run = []
            if len(run) * G > 24: s.ruled(run, 'main' if k == 0 else 'street')
        t = -s.R * 1.2 + s.r.uniform(0, 12)
        while t < s.R * 1.2:
            u0 = s.shoreu(t)
            if u0 is not None:
                run = []
                for u in np.arange(u0, u0 + rows[-1] + 2, G):
                    if s.inside(t, u, s.way): run.append((t + 1.2 * math.sin(u / 17), u))
                    elif len(run) > 7: break
                    else: run = []
                if len(run) * G > 18: s.ruled(run, 'lane')
            t += s.o.get('block', 20) * 1.55 + s.r.uniform(-3, 4)
        s.links(); s.grow(s.o.get('block', 20) * 0.92, 0.1); s.services(); s.fill(None); s.lesser()

    def ruled(s, run, kind):
        w = s.wid[{'main': 0, 'street': 1}.get(kind, 2)]; p = list(LineString(run).simplify(0.8).coords)
        l = LineString(p)
        for st in s.streets:
            if LineString(st[3]).buffer(st[2] / 2 + w / 2 + 3).intersection(l).length > 0.45 * l.length: return False
        return s.street(p, s.kindof(kind), w, s.name(kind))

    def lines(s, bt, bu, t0, u0, wig=0.0, w=None, kind=None, turn=0.0):
        """A chequerboard over the town, its corner at (t0, u0)."""
        nT, nU = int(s.R * 1.6 / bt) + 1, int(s.R * 2.4 / bu) + 1; jt = {k: s.r.uniform(-wig, wig) * 5 for k in range(-nT, nT + 1)}; ju = {k: s.r.uniform(-wig, wig) * 5 for k in range(-nU, nU + 1)}
        for ax, n in ((1, nU), (0, nT)):
            for k in sorted(range(-n, n + 1), key=abs):
                run = []; big = k == 0
                for x in np.arange(-s.R * 1.7, s.R * 2.4, G):
                    b = wig * 2.0 * math.sin(x / 23 + k); q = (x, u0 + k * bu + ju[k] + b) if ax else (t0 + k * bt + jt[k] + b, x)
                    if s.inside(*q, s.way) and not any(s.reserve[i][1] in ('house', 'canal') and s.reserve[i][0].distance(Point(q)) < 2.2 for i in s.near(Point(q).buffer(2.4))): run.append(q)
                    else:
                        if len(run) * G > 16: s.ruled(run, kind or ('main' if big else ('street' if k % 2 == 0 else 'lane')))
                        run = []
                if len(run) * G > 16: s.ruled(run, kind or ('main' if big else ('street' if k % 2 == 0 else 'lane')))

    def grid(s):
        if s.pid in ISLETS: s.begin(paved=False); s.canals_(); s.landmarks(); s.squares2(); s.graph(); s.bridge(); s.links(); s.services(); s.strew(3.0, most=(20, 45, 72)[s.size], facing=s.toward_sea); s.lesser(); return
        s.begin(paved=s.o.get('outer') != 'earth'); s.landmarks(); s.squares2(); s.graph(); bt, bu = s.o['block']; k = (0.8, 0.9, 1.0)[s.size]; n = CANALS.get(s.pid, 0)
        q = next((p for p, w in s.reserve if w == 'square'), None); t0 = s.market[0] - (q.bounds[2] - q.bounds[0]) / 2 - 3 if q is not None else 0; u0 = s.market[1] + ((q.bounds[3] - q.bounds[1]) / 2 + s.wid[0] / 2 if q is not None else 10)
        if n: s.lines(bt * k, bu * k, t0, u0, 0.2, kind='canal'); s.links(); s.services(); s.strew(3.5, most=70, facing=s.toward_sea); s.lesser(); return
        s.lines(bt * k, bu * k, t0, u0, s.o.get('wiggle', 0.0)); s.links(); s.grow(max(bt, bu) * 0.52, 0.2); s.services(); s.fill(s.o.get('detached'), (4, 9)); s.lesser()
        if s.o.get('detached') and s.o['detached'][1] > 2.6: s.strew(3.2, most=(6, 20, 50)[s.size])

    def ringroads(s, t, u, w, d, n, step):
        for k in range(1, n + 1):
            a, b = w / 2 + k * step - step * 0.55, d / 2 + k * step - step * 0.55; c = [(t - a, u - b), (t + a, u - b), (t + a, u + b), (t - a, u + b), (t - a, u - b)]
            for p, q in zip(c, c[1:]):
                L = math.dist(p, q); run = []
                for x in np.arange(0, L + .1, G):
                    v = (p[0] + (q[0] - p[0]) * x / L, p[1] + (q[1] - p[1]) * x / L)
                    if s.inside(*v, s.way): run.append(v)
                    else:
                        if len(run) * G > 14: s.ruled(run, 'main' if k == 1 else 'street')
                        run = []
                if len(run) * G > 14: s.ruled(run, 'main' if k == 1 else 'street')

    def temple(s):
        """Streets in rings round the great temple, for its car to be drawn round."""
        s.begin(paved=False); s.landmarks(); s.squares2(); s.graph(); T = next((p for p in s.placed if s.B[p[0]]['role'] in ('Temple', 'Great_Temple')), None)
        if T: b = s.B[T[0]]; f = round(T[3] / 90) % 2; s.ringroads(T[1], T[2], b['w'] if not f else b['d'], b['d'] if not f else b['w'], (1, 2, 3)[s.size], 26)
        s.links(); s.grow(s.o['block'] * 0.95, 0.2); s.services(); s.fill(s.o.get('detached')); s.lesser()

    def alun(s):
        """The great green before the regent's house, mosque and market about it."""
        s.begin(paved=False); S = s.size; a = (22, 38, 60)[S] * s.room; c = s.seeds('civic') or [s.market]; s.square(c[0][0], c[0][1], a, a, s.sq[0] if s.pid != 'kalapa' else 'Alun-alun', 'garden' if s.g['nation'] != 'Bali' else 'earth', 'terreiro'); s.squares[0][0] = s.sq[1]; s.landmarks(); s.graph(); q = s.squares[-1]; s.ringroads((q[2] + q[4]) / 2, (q[3] + q[5]) / 2, q[4] - q[2], q[5] - q[3], 1, 7); bt, bu = s.o['block']; s.lines(bt, bu, (q[2] + q[4]) / 2, q[5] + 4, 0.3); s.links(); s.grow(18, 0.2); s.services(); s.fill(s.o.get('detached')); s.lesser(); s.strew(3.2, most=(6, 20, 45)[S])

    def plaza(s):
        """Wards round a temple square; the houses on their platforms, each by itself."""
        S = s.size; s.begin(((14, 12), (24, 20), (32, 26))[S], paved=False); c = [q for q in s.zones if q[0] == 'civic']; a = [q * s.room for q in ((26, 20), (42, 32), (56, 42))[S]]; c = c[0] if c else s.zones[0]; s.squares[0][0] = s.sq[1 if len(s.sq) > 1 else 0]; s.square(c[2], c[3], a[0], a[1], s.sq[0] if s.sq[0] != s.squares[0][0] else s.sq[-1], 'flag' if s.key in ('mexico', 'maya') else 'earth', 'terreiro'); s.landmarks(); s.graph()
        if s.o.get('grid') and S: q = s.squares[-1]; s.lines(40, 34, q[2] - 4, q[5] + 4, 0.15)
        s.links(); s.grow(s.o['block'] * 0.9, 0.35); s.services(); s.fill((s.o['gap'], s.o['gap'] + 4)); s.lesser(); s.strew(s.o['gap'] + 1.6, most=(10, 30, 60)[S])

    def shorelines(s, du, m=None):
        """Lines keeping du from the water's edge, along the town."""
        land = s.h > 0.9
        for j in range(s.nt):
            if s.front[j] == s.front[j]: land[:, j] &= s.U > s.front[j] - 2
        d = nd.distance_transform_edt(land) * G; big = nd.gaussian_filter(d, 1.5); cs, _ = cv2.findContours((big > du).astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE); out = []
        for c in cs:
            run = []
            for x, y in [tuple(p[0]) for p in c] + [tuple(c[0][0])]:
                if s.way[y, x] and s.dist_in[y, x] > 2.0 and s.U[y] < s.umin + 0.75 * (s.umax - s.umin) + du: run.append((s.T[x], s.U[y]))
                else:
                    if len(run) > 9: out.append(run)
                    run = []
            if len(run) > 9: out.append(run)
        return [list(LineString(r).simplify(1.4).coords) for r in out]

    def ribbon(s):
        """Rows of houses along the shore, and out over the water where that is how they live."""
        s.begin(paved=False); s.canals_(); s.landmarks(); s.squares2(); s.graph(); s.bridge(); b = s.o.get('block', 24); wet = s.pid in s.c.get('water', []); n = s.o['rows'] if s.size else min(2, s.o['rows'])
        for k in range(n):
            for l in s.shorelines(9 + k * b * 1.35): s.ruled(l, 'main' if k == 0 else 'street')
        if wet: s.piles()                                                               # (Stage 2.71: before the ways are tied together, so that one can walk out to them)
        s.links(); s.grow(b * (0.95 if s.size else 1.2), 0.25); s.services(); s.fill(s.o['gap']); s.lesser(); s.strew(s.o['gap'][1] * 0.8, most=(8, 26, 60)[s.size])

    def piles(s, facing=None):
        """Houses over the water, along walks on piles."""
        W = [b for b in s.B.values() if b['kw'].get('water')]
        if not W: return
        made = 0; land = s.h > 0.9; Lin = nd.distance_transform_edt(~land) * G; gy, gx = np.gradient(nd.gaussian_filter(Lin - nd.distance_transform_edt(land) * G, 4.0)); cs, _ = cv2.findContours(land.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE); heads = []
        for c in cs:
            for x, y in c[:, 0, :]:
                t, u = float(s.T[x]), float(s.U[y])
                if 0 < x < s.nt - 1 and 0 < y < s.nu - 1 and np.hypot(t, u - 0.4 * s.R) < s.R * 1.35 and not any(math.hypot(t - q[0], u - q[1]) < s.qw + 9 for q in s.quay): heads.append((math.hypot(t - s.market[0], u - s.market[1]), t, u, float(gx[y, x]), float(gy[y, x])))
        heads.sort(); used = []
        for _, t0, u0, vx, vy in heads:
            L = math.hypot(vx, vy)
            if s.pid == 'langalanga' and any(box(*q[2:6]).distance(Point(t0, u0)) < 7 for q in s.squares): continue          # (the stair of the first walk stood in the bank of the landing)
            if L < 1e-3 or any(math.dist((t0, u0), q) < 27 for q in used) or len(used) >= (4, 7, 12)[s.size]: continue
            vx, vy = vx / L, vy / L; n = 0
            while n < s.R * 0.62 and (lambda i, j: 0 <= i < s.nu and 0 <= j < s.nt and s.h[i, j] > -4.0 and (n < 8 or s.h[i, j] < 0.8))(*s.ij(t0 + vx * n, u0 + vy * n)): n += 2
            l = LineString([(t0 - vx * 4, u0 - vy * 4), (t0 + vx * n, u0 + vy * n)])
            if n < 24 or len(s.quay) > 1 and LineString(s.quay).distance(l) < s.qw + 3 or not s.free(l.buffer(1.3, cap_style=2), over=('square', 'street', 'court'), water=True, edge=False): continue
            used.append((t0, u0)); s.streets.append([s.name('lane') + ' boardwalk', 'boardwalk', 2.4, [[round(a, 1), round(b, 1)] for a, b in l.coords]]); s.claim(l.buffer(1.2, cap_style=2), 'street'); y = 7.0; face = math.degrees(math.atan2(vy, vx))
            c = np.argwhere(s.way); hx, hy = t0 - vx * 4, u0 - vy * 4                   # (and a path to it from the nearest street)
            if len(c):
                q = c[np.argsort(np.hypot(s.T[c[:, 1]] - hx, s.U[c[:, 0]] - hy))[::6][:200]]
                for i, j in q:
                    p = LineString([(hx, hy), (float(s.T[j]), float(s.U[i]))]); hit = any(s.reserve[k][1] in ('house', 'canal') and s.reserve[k][0].intersects(p.buffer(1.2)) for k in s.near(p.buffer(1.5)))
                    if not hit: s.streets.append([s.name('lane'), 'lane', 2.6, [[round(a, 1), round(b, 1)] for a, b in p.coords]]); s.claim(p.buffer(1.4, cap_style=2), 'street'); break
            while y < n - 6:
                w = 0
                for sg in (1, -1):
                    b = s.r.choice(W); nx, ny = -vy * sg, vx * sg; tt, uu = t0 + vx * (y + b['w'] / 2) + nx * (1.4 + b['d'] / 2), u0 + vy * (y + b['w'] / 2) + ny * (1.4 + b['d'] / 2); f = math.degrees(math.atan2(-nx, ny)); w = max(w, b['w'])
                    if s.free(Polygon(rect(tt, uu, b['w'], b['d'], f)), 0.5, water=True): s.put(b, tt, uu, f, zone=s.zone_at(tt, uu)); made += 1
                y += w + s.r.uniform(1.6, 4)
        if made: s.meets.append([0, s.umin, 4.0, 'quay'])
        elif s.pid: s.log.append('no shallow water for houses on piles')

    def seaward(s, t, u): return 0.0

    def strand(s):
        """The houses in a row (or two, three) behind the beach, looking out over it."""
        s.begin((10, 9) if not s.size else (16, 12), paved=False); s.landmarks(); s.graph(); fr = s.o.get('front', 6); dp = 16 if s.key != 'nwcoast' else 27
        for k in range(s.o['rows'] + (s.size > 1)):
            for l in s.shorelines(fr + 3 + k * (dp + 8)):
                if LineString(l).length < 14: continue
                if s.ruled(l, 'main' if k == 0 else 'lane'):
                    st = s.streets[-1]; ln = LineString(st[3]); m = ln.interpolate(ln.length / 2); m2 = ln.interpolate(ln.length / 2 + 1); v = (m2.x - m.x, m2.y - m.y); nn = (-v[1], v[0]); up = 1 if s.sea(m.x + nn[0] * 6, m.y + nn[1] * 6) > s.sea(m.x - nn[0] * 6, m.y - nn[1] * 6) else -1; s.rowside.append((st, up))
        s.links(); s.services()
        for st, up in s.rowside: s.frontage(st[3], st[2] / 2, up, s.o['gap'], back=1.5)
        s.lesser(); s.strew(s.o['gap'][0] + 2.5, most=(9, 24, 44)[s.size], facing=s.toward_sea)
        if s.pid in s.c.get('water', []): s.piles()

    def sea(s, t, u):
        if not hasattr(s, '_sea'): s._sea = nd.distance_transform_edt(s.h > 0.9) * G
        i, j = s.ij(t, u); return s._sea[min(max(i, 0), s.nu - 1), min(max(j, 0), s.nt - 1)]

    def toward_sea(s, t, u): v = (s.sea(t + 6, u) - s.sea(t - 6, u), s.sea(t, u + 6) - s.sea(t, u - 6)); return math.degrees(math.atan2(-v[0], v[1])) + s.r.uniform(-8, 8) if v != (0, 0) else 0.0

    def around(s, c, half, off, gap, z='civic', full=1.0, rect_=False, b=None, start=None):
        """Buildings all round a place, looking in at it."""
        n = 0; a = s.r.uniform(0, 6.28) if start is None else start; end = a + 6.2832 * full
        while a < end:
            q = b or s.pick(z)
            if q is None: return n
            w, d = q['w'], q['d']; v = (math.cos(a), math.sin(a)); r = min(half[0] / max(1e-6, abs(v[0])), half[1] / max(1e-6, abs(v[1]))) if rect_ else 1.3 * half[0] * half[1] / math.hypot(half[1] * v[0], half[0] * v[1]); r += off + d / 2; t, u = c[0] + v[0] * r, c[1] + v[1] * r
            if rect_: face = (90.0 if v[0] < 0 else 270.0) if abs(v[0]) * half[1] > abs(v[1]) * half[0] else (180.0 if v[1] < 0 else 0.0)
            else: face = math.degrees(math.atan2(-v[0], v[1]))
            if s.free(Polygon(rect(t, u, w, d, face)), gap / 2): s.put(q, t, u, face); n += 1; a += (w + gap) / r * (0.8 if rect_ else 1.0)
            else: a += 0.10 * 20 / max(20, r)
        return n

    def core(s, w, d, name, role='terreiro', paving='earth'):
        c = s.seeds('civic') or [(0, s.umin + 0.45 * (s.umax - s.umin))]; r = s.square(c[0][0], c[0][1], w, d, name, paving, role); return r or (s.market[0], s.market[1], 10, 10)

    def green(s):
        S = s.size; sq = s.c['names']['square']; s.begin((9, 8), paved=False); s.squares[0][0] = sq[1] if len(sq) > 1 else sq[0]; a = [q * s.room for q in ((26, 20), (38, 28), (50, 36))[S]]; c = s.core(a[0], a[1], sq[0], paving='garden'); s.landmarks(); s.graph(); s.links(); s.services(); g = s.o['gap']
        s.around(c, (c[2] / 2, c[3] / 2), 2.5, g * 0.7, 'residential', rect_=True); s.around(c, (c[2] / 2 + 17, c[3] / 2 + 17), 4, g, 'residential', rect_=False); s.pale(s.o.get('pale')); s.lesser(); s.strew(g + 1, most=(12, 32, 60)[S], facing=lambda t, u: math.degrees(math.atan2(c[0] - t, -(c[1] - u))) + s.r.uniform(-20, 20))
        if s.pid in s.c.get('water', []): s.piles()

    def ring(s):
        """Great houses round one open place."""
        S = s.size; sq = s.c['names']['square']; s.begin((9, 8), paved=False); s.squares[0][0] = next((n for n in sq if 'Landing' in n or 'Watering' in n), sq[-1]); long = s.o.get('long'); a = [q * s.room for q in ((30, 24), (38, 32), (48, 40))[S]] if not s.o.get('kraal') else (24, 24); c = s.core(a[0], a[1], sq[0]); s.landmarks_ring(c); s.graph(); g = s.o.get('gap', 4)
        s.around(c, (c[2] / 2, c[3] / 2), 2.0, g, 'residential', rect_=s.o.get('plaza') == 'rect')
        if s.o.get('rings', 1) + (S > 1) > 1: s.around(c, (c[2] / 2 + 15, c[3] / 2 + 15), 3.5, g + 1, 'residential')
        if S > 1 and not long: s.around(c, (c[2] / 2 + 31, c[3] / 2 + 31), 3.5, g + 2, 'residential')
        s.graph(); s.links(); s.services(); s.pale(s.o.get('pale')); s.lesser(); s.strew(g + 2.5, zones=('residential', 'fishery', 'industrial', 'commercial'), most=(5, 14, 26)[S] if not long else (2, 5, 8)[S], facing=lambda t, u: math.degrees(math.atan2(c[0] - t, -(c[1] - u))))

    def landmarks_ring(s, c):
        """The chief's house and the temple at the ends of the open place, the rest as elsewhere."""
        s.courts = []; hw, hd = c[2] / 2, c[3] / 2; ends = [(0, 1, 0.0), (1, 0, 270.0), (-1, 0, 90.0), (0, -1, 180.0)]
        s.early = {'Council', 'Temple', 'Council_House'}
        for k, b, t in s.wanted(True) + [q for q in s.wanted(False) if q[1]['role'] in s.early]:
            ok = False
            if b['role'] != 'Kraal' and b['group'] in ('civic', 'worship') and b['kind'] not in ('platform',) or b['kind'] == 'mound':
                for vx, vy, f in ends:
                    q = (c[0] + vx * (hw + b['d'] / 2 + 2.5), c[1] + vy * (hd + b['d'] / 2 + 2.5))
                    if s.free(Polygon(rect(q[0], q[1], b['w'], b['d'], f)), 1.0): s.put(b, q[0], q[1], f, b['role']); ok = True; break
            if not ok and b['role'] == 'Ball_Court' and hw * 2 > b['w'] + 2 and hd * 2 > b['d'] + 2: s.placed.append([b['name'], round(c[0], 1), round(c[1], 1), 0.0, s.zone_at(c[0], c[1]), b['role'], '']); s.claim(Polygon(rect(c[0], c[1], b['w'], b['d'], 0)), 'court'); ok = True
            if not ok and b['role'] == 'Kraal': s.placed.append([b['name'], round(c[0], 1), round(c[1], 1), 0.0, s.zone_at(c[0], c[1]), b['role'], '']); s.claim(Polygon(rect(c[0], c[1], b['w'], b['d'], 0)), 'court'); ok = True
            if not ok and not s.big(b, t if b['group'] not in ('harbour', 'fishery') else (t[0], s.umin), b['role'], 5.0): s.log.append('no room for ' + b['name'])

    def palisade(s):
        """Longhouses side by side within a round palisade."""
        S = s.size; sq = s.c['names']['square']; s.begin((9, 8), paved=False); s.squares[0][0] = sq[-1] if 'Landing' in sq[-1] else 'Landing'; c = s.core(*((22, 18), (28, 22), (32, 26))[S], sq[0]); s.landmarks_ring(c); g = s.o['gap']
        L = [b for b in s.zw['residential']]; a = s.r.choice((0.0, 90.0)); mt, mu = c[0], c[1]
        for ring in range(2):
            for uu in np.arange(-s.R, s.R, 11.0):
                x = -s.R
                while x < s.R:
                    b = s.pick('residential') or L[0][0]; w, d = b['w'], b['d']; q = (mt + uu, mu + x + d / 2) if a == 0 else (mt + x + d / 2, mu + uu); f = a if a == 0 else 270.0
                    if math.hypot(q[0] - mt, q[1] - mu) < s.R * 0.95 and s.free(Polygon(rect(q[0], q[1], w, d, f)), g / 2): s.put(b, q[0], q[1], f); x += d + g
                    else: x += 3.0
        s.graph(); s.links(); s.services(); s.pale(1); s.lesser()

    def scatter(s):
        S = s.size; sq = s.c['names']['square']; s.begin((9, 8), paved=False); s.squares[0][0] = next((n for n in sq if 'Landing' in n or 'landing' in n), sq[-1]); c = s.core(*((16, 14), (24, 18), (28, 22))[S], sq[0]); s.landmarks(); s.graph(); s.links(); s.services(); g = s.o['gap']; many = (12, 26, 34)[S] if not s.o.get('camp') else (6, 11, 15)[S]
        f = (lambda t, u: s.toward_sea(t, u) + s.r.uniform(-25, 25)) if s.o.get('camp') else (lambda t, u: math.degrees(math.atan2(c[0] - t, -(c[1] - u))) + s.r.uniform(-30, 30))
        s.strew(g, zones=('residential', 'civic'), most=many, facing=f, pickz='residential'); s.strew(g * 0.7, zones=('fishery', 'commercial', 'industrial'), most=many // 4 + 1, facing=s.toward_sea); s.lesser()

    def compounds(s):
        """Fenced yards, each a family's: huts round a court."""
        S = s.size; s.begin((16, 13) if not S else (24, 18), paved=False); s.landmarks(); s.graph(); s.links(); s.services(); g = s.o['gap']; n = (6, 14, 26)[S]; c = np.argwhere(s.town & (s.dist_in > 9)); o = s.np.permutation(len(c)); made = 0
        for k in o:
            if made >= n: break
            t, u = float(s.T[c[k][1]]), float(s.U[c[k][0]]); z = s.zones[s.zone_at(t, u)][0]
            if z in ('fishery', 'commercial') and s.r.random() < 0.8: continue
            if s.o.get('rect'): b = next((b for b in s.B.values() if b['name'].endswith('_Compound')), None); ok = b and s.free(Polygon(rect(t, u, b['w'], b['d'], 0)), g / 2); f = math.degrees(math.atan2(s.market[0] - t, -(s.market[1] - u))); f = round(f / 90) * 90; made += bool(ok and s.put(b, t, u, f)); continue
            m = s.r.randint(*s.o['ring']); r = 3.6 + m * 1.35
            if not s.free(Point(t, u).buffer(r + 3.2, 6), g / 2, slope=5.0): continue
            gate = math.atan2(s.market[1] - u, s.market[0] - t); k2 = 0
            for i in range(m):
                a = gate + (i + 1) * 6.2832 / (m + 1); b = s.pick('residential'); q = (t + r * 0.78 * math.cos(a), u + r * 0.78 * math.sin(a))
                if b and s.free(Polygon(rect(q[0], q[1], b['w'], b['d'], 0)), 0.3): s.put(b, q[0], q[1], math.degrees(math.atan2(t - q[0], -(u - q[1])))); k2 += 1
            ring = [[round(t + (r + 3.0) * math.cos(gate + 0.22 + a), 1), round(u + (r + 3.0) * math.sin(gate + 0.22 + a), 1)] for a in np.linspace(0, 6.2832 - 0.44, 18)]; s.fences.append([FENCE.get(s.o.get('fence'), 'reed'), ring]); s.claim(LineString(ring).buffer(0.3), 'fence'); made += 1
        s.lesser(); s.strew(3.0, zones=('fishery', 'commercial', 'industrial'), most=(5, 9, 14)[S], facing=s.toward_sea)
        if s.o.get('rect'): s.strew(4.0, zones=('residential', 'civic'), most=(8, 14, 20)[S])

    # ------------------------------------------------------------------ walls
    def pale(s, yes):
        """A palisade round the houses, with its gates."""
        if not yes or s.g['kind'] == 'village' and s.r.random() < 0.4: return
        gate = next((b for b in s.B.values() if b['role'] == 'Gate'), None)
        if not gate: return
        P = [Polygon(rect(p[1], p[2], s.B[p[0]]['w'], s.B[p[0]]['d'], p[3])) for p in s.placed if s.B[p[0]]['group'] in ('residential', 'civic', 'worship') and s.B[p[0]]['role'] not in ('Tomb', 'Field_Watch')]
        if len(P) < 5: return
        c = s.seeds('civic')[0]; P.sort(key=lambda p: p.centroid.distance(Point(c))); h = unary_union(P).convex_hull.buffer(3.5, 8).simplify(0.5)
        line = h.exterior; keep = []; run = []
        for x in np.arange(0, line.length, 1.0):
            p = line.interpolate(x); q = Point(p.x, p.y).buffer(0.5); ok = s.inside(p.x, p.y, s.h > 0.9) and not any(s.reserve[k][1] in ('house', 'door') and s.reserve[k][0].intersects(q) for k in s.near(q))
            if ok: run.append((p.x, p.y))
            elif len(run) > 3: keep.append(run); run = []
            else: run = []
        if len(run) > 3: keep.append(run)
        gates = []
        for st in s.streets:
            i = LineString(st[3]).intersection(line)
            for p in (i.geoms if i.geom_type.startswith('Multi') else [i]):
                if p.geom_type != 'Point' or any(math.dist((p.x, p.y), g) < 22 for g in gates): continue
                a = line.project(p); q1, q2 = line.interpolate(max(0, a - 1)), line.interpolate(min(line.length, a + 1)); v = (q2.x - q1.x, q2.y - q1.y); n = (v[1], -v[0]); cc = h.centroid; n = n if n[0] * (p.x - cc.x) + n[1] * (p.y - cc.y) > 0 else (-n[0], -n[1]); f = math.degrees(math.atan2(n[0], -n[1])); po = Polygon(rect(p.x, p.y, gate['w'], gate['d'], f))
                if s.free(po, 0.2, over=('street', 'square', 'court', 'door'), edge=False, slope=6): gates.append((p.x, p.y)); s.c.get('open') or s.put(gate, p.x, p.y, f, 'Gate')          # (Stage 2.74: town_walls.gd makes the gate of a town one walks in)
        if not gates and s.key in NEWEST:                                          # (Stage 2.77: no path goes out: a gate toward the landing, then, and one on the far side)
            for to in (Point(s.market[0], s.market[1] - 60), Point(2 * h.centroid.x - s.market[0], 2 * h.centroid.y - s.market[1])):
                x0 = line.project(to)
                for o in sorted(np.arange(-60, 61, 2.0), key=abs):
                    p = line.interpolate((x0 + o) % line.length); a = (x0 + o) % line.length; q1, q2 = line.interpolate(max(0, a - 1)), line.interpolate(min(line.length, a + 1)); v = (q2.x - q1.x, q2.y - q1.y); L = math.hypot(*v) or 1; n = (v[1] / L, -v[0] / L); cc = h.centroid; n = n if n[0] * (p.x - cc.x) + n[1] * (p.y - cc.y) > 0 else (-n[0], -n[1])
                    e = LineString([(p.x - n[0] * 5, p.y - n[1] * 5), (p.x + n[0] * 5, p.y + n[1] * 5)])
                    if any(math.dist((p.x, p.y), g) < 22 for g in gates) or not s.inside(*e.coords[1], s.h > 0.7) or any(s.reserve[k][1] in ('house', 'door') and s.reserve[k][0].intersects(e.buffer(2.0)) for k in s.near(e.buffer(3))): continue
                    gates.append((p.x, p.y)); s.streets.append([s.name('street'), 'earth', 3.0, [[round(c, 1) for c in q] for q in e.coords]]); s.claim(e.buffer(1.5, cap_style=2), 'street'); break
        if not gates: return
        kind = 'palisade'
        for r in keep:
            l = LineString(r)
            for g in gates: l = l.difference(Point(g).buffer(gate['w'] / 2 - 0.2))
            for p in (l.geoms if l.geom_type.startswith('Multi') else [l]):
                if not p.is_empty and p.length > 2: s.claim(p.buffer(0.4), 'fence'); s.walls.append([kind, [[round(x, 1), round(y, 1)] for x, y in p.simplify(0.4).coords], False])

    def stonewall(s):
        """The town wall as the open world has it, its gates where the streets go out."""
        if not s.stone or s.pid in UNWALLED: return
        w = LineString([(p[0], p[1]) for p in s.g['walls']]).simplify(0.6); gate = next((b for b in s.B.values() if b['role'] == 'Gate'), None); tower = next((b for b in s.B.values() if b['role'] == 'Tower' and b['group'] == 'defence'), None)
        if s.c.get('open'): gate = tower = None                                    # (Stage 2.52: a town to be walked in has them of its wall: town_walls.gd)
        kind = {'ming': 'brick', 'joseon': 'stone', 'maghreb': 'mud', 'arabia': 'mud', 'burma': 'brick', 'vietnam': 'brick', 'lowlands': 'brick', 'hanse': 'brick', 'bengal': 'brick', 'japan': 'earth', 'rus': 'log'}.get(s.key, 'stone'); gates = []
        s.gatepts = []
        ends = [(math.dist(e, c), e, st) for st in s.streets for e in (st[3][0], st[3][-1]) for c in [w.interpolate(w.project(Point(e))).coords[0]] if math.dist(e, c) < 17]
        for d, e, st in sorted(ends, key=lambda a: (a[2][1] != 'main', a[2][2] < 4, a[0])):
            p = w.interpolate(w.project(Point(e)))
            if s.height(p.x, p.y) < 1.0 or any(math.dist((p.x, p.y), g) < 58 for g in gates) or len(gates) >= (2, 4, 6)[s.size]: continue
            gates.append((p.x, p.y))
        if not gates: p = w.interpolate(w.length / 2); gates.append((p.x, p.y))
        cc = s.outline.centroid
        def face(p): a = w.project(Point(p)); q1, q2 = w.interpolate(max(0, a - 2)), w.interpolate(min(w.length, a + 2)); n = (q2.y - q1.y, -(q2.x - q1.x)); n = n if n[0] * (p[0] - cc.x) + n[1] * (p[1] - cc.y) > 0 else (-n[0], -n[1]); return math.degrees(math.atan2(n[0], -n[1]))
        if gate:
            for g in gates: s.placed.append([gate['name'], round(g[0], 1), round(g[1], 1), round(face(g) % 360, 1), s.zone_at(*g), 'Gate', ''])
        if tower:
            n = max(2, int(w.length / 62))
            for k in range(n + 1):
                p = w.interpolate(w.length * k / n)
                if all(math.dist((p.x, p.y), g) > 17 for g in gates) and min(s.height(p.x + a, p.y + b) for a in (-4, 4) for b in (-4, 4)) > 0.8: s.placed.append([tower['name'], round(p.x, 1), round(p.y, 1), round((face((p.x, p.y)) + 180) % 360, 1), s.zone_at(p.x, p.y), 'Tower', ''])
        poly = lambda p: Polygon(rect(p[1], p[2], s.B[p[0]]['w'], s.B[p[0]]['d'], p[3])); need = [poly(p) for p in s.placed if p[5] and p[5] not in ('Gate', 'Tower')]
        gone = [p for p in s.placed if p[5] in ('Gate', 'Tower') and any(q.distance(poly(p)) < 1.2 for q in need)]
        if len(gone) and sum(p[5] == 'Gate' for p in s.placed) == sum(p[5] == 'Gate' for p in gone): gone = [p for p in gone if p[5] != 'Gate']
        s.placed = [p for p in s.placed if p not in gone]; gates = [g for g in gates if not any(p[5] == 'Gate' and math.dist(g, (p[1], p[2])) < 1 for p in gone)]
        keep = [Polygon(rect(p[1], p[2], s.B[p[0]]['w'] + 1, s.B[p[0]]['d'] + 1, p[3])) for p in s.placed if p[5] in ('Gate', 'Tower')]
        s.placed = [p for p in s.placed if p[5] in ('Gate', 'Tower') or not any(q.intersects(Polygon(rect(p[1], p[2], s.B[p[0]]['w'], s.B[p[0]]['d'], p[3]))) for q in keep)]
        l = w
        for g in gates: l = l.difference(Point(g).buffer((gate['w'] if gate else 8) / 2 - 0.3))
        for p in (l.geoms if l.geom_type.startswith('Multi') else [l]):
            runs = [[]]; wet = 0
            for x, y in p.segmentize(3.0).coords:                                     # (Stage 2.52: it ends at the water's edge; it doesn't go on across to the next island)
                if s.height(x, y) > 0.4: runs[-1].append((x, y)); wet = 0
                else:
                    wet += 1
                    if wet == 5 and runs[-1]: runs.append([])
            for dry in runs:
                q = LineString(dry).simplify(0.4) if len(dry) > 1 else LineString()
                if q.length > (14 if len(runs) > 1 else 2) and q.distance(s.outline) < 25: s.walls.append([kind, [[round(x, 1), round(y, 1)] for x, y in q.coords], False])

    # ------------------------------------------------------------------ what stands about, and where people meet
    def dress(s):
        old = s.key in ('iberia', 'venetia', 'italy', 'aegean', 'france', 'britain', 'scotland', 'lowlands', 'hanse', 'nordic', 'rus'); am = s.o.get('outer') == 'earth' and s.kind in ('ring', 'scatter', 'strand', 'green', 'palisade', 'plaza')
        def pc(n, t, u, f=0, r=1.0):
            p = Point(t, u).buffer(r, 4)
            if s.key in NEWEST and any(q[1] == 'boardwalk' and LineString(q[3]).distance(Point(t, u)) < 3.6 for q in s.streets): return False          # (nothing in the way at the head of a walk of boards)
            if s.free(p, 0, over=('square', 'court'), edge=False, slope=4) and s.height(t, u) > 0.6: s.pieces.append([n, round(t, 1), round(u, 1), 'nesw'[int(f) % 4] if False else {0: 's', 1: 'w', 2: 'n', 3: 'e'}[int(f) % 4]]); s.claim(p, 'piece'); return True
        for q in s.squares:
            a, b, c, d = q[2:6]; w, h = c - a, d - b; m = ((a + c) / 2, (b + d) / 2); role = q[6].get('role', '')
            if role == 'market':
                nx, ny = max(1, int((w - 5) / 5.2)), max(1, int((h - 5) / 6.0))
                for i in range(nx):
                    for j in range(ny):
                        if s.r.random() < 0.72: pc('mat_goods' if am else 'stall', a + 3.6 + i * 5.2 + s.r.uniform(-.4, .4), b + 3.6 + j * 6.0, s.r.choice((0, 0, 2)), 1.6)
                pc('well' if not am else 'fire', m[0] + 2.6, m[1] + 2.8, 0, 1.2); pc('goods', a + 1.8, b + 2.0, 0); pc('goods', c - 1.8, d - 2.0, 0)
            elif role == 'terreiro':
                for k in range(4 if not am else 2): pc('tree', a + 3 + (w - 6) * (k % 2), b + 3 + (h - 6) * (k // 2), 0, 1.3)
                if am: pc('fire', m[0], m[1], 0, 1.4)
            else:
                pc('fountain' if s.size == 2 and not am else 'well', m[0], m[1], 0, 1.8); pc('tree', a + 2.6, b + 2.6, 0, 1.2); pc('tree', c - 2.6, d - 2.6, 0, 1.2); pc('bench', m[0] - 4.5, m[1], 3); pc('bench', m[0] + 4.5, m[1], 1)
            s.meets.append([round(m[0], 1), round(m[1], 1), round(min(9.0, min(w, h) * 0.4), 1), 'square'])
        if s.key in ('guinea', 'benin', 'kongo', 'swahili', 'burma', 'siam', 'vietnam', 'malay', 'java', 'eastisles', 'ming', 'joseon', 'japan', 'ryukyu', 'mexico', 'maya', 'andes', 'manteno', 'taino', 'tierrafirme', 'brazil', 'mapuche', 'chango', 'patagonia', *NEWEST) and not any(p[0] in ('well', 'fountain') for p in s.pieces):          # (Stage 2.67: no town without water)
            for k in range(60):
                n = len(s.pieces); m = next((q for q in s.meets if q[3] == 'square'), s.meets[0]) if s.key in NEWEST else s.meets[0]; pc('well', m[0] + math.cos(k * 2.4) * (3 + k * .35), m[1] + math.sin(k * 2.4) * (3 + k * .35), 0, 1.2)
                if len(s.pieces) > n: break
        for z in ('fishery', 'industrial'):
            for t, u in s.seeds(z):
                for k in range((4, 7, 10)[s.size]):
                    a = t + s.r.uniform(-24, 24); b = s.shoreu(a)
                    if b is not None: pc(s.r.choice(['net_rack', 'boat', 'fish_baskets', 'fish_rack'] if z == 'fishery' else ['timber', 'planks', 'pitch_pot', 'goods']), a, b + s.r.uniform(2, 14), s.r.randint(0, 3), 2.0)
        for t, u in s.gone: pc('garden', t, u, 0, 1.8); pc('tree', t + s.r.uniform(2.6, 4.0), u + s.r.uniform(-3, 3), 0, 1.0); pc('tree', t - s.r.uniform(2.6, 4.0), u + s.r.uniform(-3, 3), 0, 1.0)
        houses = [p for p in s.placed if s.B[p[0]]['group'] in ('residential', 'fishery')]; s.r.shuffle(houses)
        for p in houses[:(12, 30, 60)[s.size]]:
            f = unit(p[3]); b = s.B[p[0]]; q = (p[1] - f[0] * (b['d'] / 2 + 3.4), p[2] - f[1] * (b['d'] / 2 + 3.4)); pc(s.r.choice(['garden', 'tree', 'pots', 'tree'] if not am else ['garden', 'tree', 'pots', 'fire', 'firewood']), q[0], q[1], 0, 1.8)
        if s.quay:
            t = s.quay[0][0] + 8
            while t < s.quay[-1][0] - 8:
                if s.r.random() < 0.6: s.quayp.append([s.r.choice(['goods', 'goods', 'barrels', 'crane', 'nets', 'timber'] if old else ['goods', 'goods', 'jars', 'nets', 'baskets']), round(t, 1)])
                t += s.r.uniform(8, 16)
            s.meets += [[round(k * (s.quay[-1][0] - s.quay[0][0]) / 2 * 0.6, 1), round(s.quay[len(s.quay) // 2][1] + 3, 1), 4.0, 'quay'] for k in (-1, 0, 1)]
        for st in [q for q in s.streets if q[1] in ('main', 'street')][:(2 if s.c.get('open') and s.size == 0 else 1, 4, 8)[s.size]]: l = LineString(st[3]); p = l.interpolate(l.length * 0.5); s.meets.append([round(p.x, 1), round(p.y, 1), 3.5, 'street'])

    # ------------------------------------------------------------------ and what it comes to
    def run(s):
        s.rowside = []; s.districts(); getattr(s, s.kind)(); s.stonewall(); s.thin(CAP); s.placed = [p for p in s.placed if p[5] not in ('', 'Store', 'Craft') or not any(math.dist(q, (p[1], p[2])) < 3 for q in WITHOUT.get(s.pid, []))]; s.dress(); return s.plan()

    def thin(s, most):
        """Within town walls: the dwellings furthest from the middle make way for gardens and orchards, as many towns had them, until no more than `most` are left."""
        over = len(s.placed) - most
        if over <= 0 or not s.stone: return
        m = ((s.squares[0][2] + s.squares[0][4]) / 2, (s.squares[0][3] + s.squares[0][5]) / 2) if s.squares else (0, 40)
        can = [p for p in s.placed if not p[5] and not p[6] and s.B[p[0]]['group'] == 'residential']; can.sort(key=lambda p: -math.dist(m, (p[1], p[2])) + s.r.uniform(0, 12)); away = can[:over]; ids = {id(p) for p in away}
        at = {(round(p[1], 1), round(p[2], 1)) for p in away}; s.placed = [p for p in s.placed if id(p) not in ids]
        for k, (q, what) in enumerate(s.reserve):
            c = q.centroid
            if what == 'house' and any(abs(c.x - a) < 0.2 and abs(c.y - b) < 0.2 for a, b in at):
                s.reserve[k] = (Point(1e6, 1e6).buffer(0.1), 'gone')
                if k + 1 < len(s.reserve) and s.reserve[k + 1][1] == 'door': s.reserve[k + 1] = (Point(1e6, 1e6).buffer(0.1), 'gone')
        s.gone = [(p[1], p[2]) for p in away]; s.log.append('%d dwellings by the wall left as gardens' % len(away))

    def unique(s):
        o = {'brick': 1} if s.key in ('hanse', 'lowlands') and s.pid not in ('visby', 'reval') or s.pid in ('copenhagen', 'malmo') else {}          # (Stage 2.58: town walls of brick: town_walls.gd)
        if getattr(s, 'towers', None): o['towers'] = s.towers
        if s.pid in TOWERLESS: o['towerless'] = TOWERLESS[s.pid]
        if getattr(s, 'keep', None):
            o['castle'] = s.keep[:6]; s.squares.append([WAY_IN[s.g['nation']][0] if s.g['nation'] in WAY_IN and s.key not in ('iberia', 'italy') else 'Castillo' if s.key == 'iberia' and s.g['nation'] in ('Castile', 'Aragon') else {'Venice': 'Castello', 'Genoa': 'Castello', 'France': 'Castello', 'Hospitallers': 'Castello'}.get(s.g['nation'], 'Castelo') if s.key == 'iberia' or s.g['nation'] != 'Aragon' else 'Castello', 'earth'] + s.keep[:4] + [{'role': 'castle', 'tilt': 0.03}]); s.streets.append(['Porta do Castelo' if s.key == 'iberia' else WAY_IN.get(s.g['nation'], ('Castello', 'Via del Castello'))[1], 'street', 4.4, s.gateway])
        return o

    def plan(s):
        cult = s.c; ib = s.key == 'iberia'; nm = lambda n: CUL['iberia']['B'][n].get('model', n) if ib else n
        deg = lambda f: {0: 's', 90: 'w', 180: 'n', 270: 'e'}.get(f, f)
        used = collections.Counter(p[4] for p in s.placed); uq = s.unique()
        return {'culture': s.key, 'kit': s.key, 'size': s.g['kind'] or 'port', 'nation': s.g['nation'], 'zone': 'residential', 'zones': [z for z in s.zones_poly], 'squares': s.squares, 'streets': [[*q[:3], [e for i, e in enumerate(q[3]) if not i or e != q[3][i - 1]]] for q in s.streets], 'sites': [[nm(p[0]), p[5], p[1], p[2], deg(p[3])] for p in s.placed if p[5]], 'buildings': [[nm(p[0])] + (p[1:] if p[5] or not s.B[p[0]]['kw'].get('store') else p[1:5] + ['Granary', '']) for p in s.placed], 'pieces': s.pieces, 'quay': s.quayp, 'meet': s.meets, 'walls': s.walls, 'fences': s.fences, 'canals': s.canals, **({'banks': s.banks} if s.banks else {}), 'outline': [[round(x, 1), round(y, 1)] for x, y in s.outline.simplify(1.0).exterior.coords[:-1]]} | uq


def nd_mean(s, j):
    """The waterfront at t, evened out over some forty metres."""
    k = [s.front[i] if s.front[i] == s.front[i] else s.shoreu(s.T[i]) for i in range(max(0, j - 10), min(s.nt, j + 11))]; k = [q for q in k if q is not None]; return float(np.mean(k)) if k else 0.0


def hash_(t):
    h = 2166136261
    for c in t.encode(): h = (h ^ c) * 16777619 & 0xffffffff
    return h


_j = os.path.join(GROUND, 'jeddah.json'); MECCA = [a + b for a, b in zip(json.load(open(_j))['shore'], (60.0, 0.0))] if os.path.exists(_j) else [0, 0]


def make(pid):
    try:
        t = Town(pid); p = t.run(); k = 1.0; first = len(p['buildings'])
        for _ in range(8):
            n = len(p['buildings'])
            if n <= CAP + 2: break
            k *= max(0.80, math.sqrt((CAP - 8) / n) * 0.985); t = Town(pid, k); p = t.run()
        if first > CAP + 2: t.log.append('was %d' % first)
        return pid, p, t.log
    except Exception as e:
        import traceback; return pid, None, [traceback.format_exc()[-900:]]


def save(f, d):
    with open(f, 'w') as o: o.write('{\n' + ',\n'.join('%s:%s' % (json.dumps(q), json.dumps(w, separators=(',', ':'), ensure_ascii=False)) for q, w in d.items()) + '\n}\n')


def main():
    ports = json.load(open(os.path.join(ROOT, 'ports.json'))); ids = [p['id'] for p in ports if p['id'] not in DONE]; only = sys.argv[1:]; ids = [i for i in ids if not only or i in only]
    from multiprocessing import Pool
    with Pool(2) as pool: res = pool.map(make, ids, chunksize=2)
    os.makedirs(OUT, exist_ok=True); by = collections.defaultdict(dict); bad = 0
    for pid, p, log in res:
        if p is None: print('FAILED', pid, log[0]); bad += 1; continue
        by[p['culture']][pid] = p
        if only or log: print(pid, p['culture'], p['size'], len(p['buildings']), 'buildings', len(p['streets']), 'streets', len(p['squares']), 'squares', len(p['zones']), 'districts', '|', '; '.join(log))
    for k, v in by.items():
        f = os.path.join(OUT, k + '.json'); d = json.load(open(f)) if os.path.exists(f) and only else {}; d.update(v); d = {q: d[q] for q in sorted(d)}
        save(f, d)
    print('plans', sum(len(v) for v in by.values()), 'failed', bad)


if __name__ == '__main__': main()
