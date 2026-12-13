"""
Stage 1.22: the North — the coasts north of the first map (Brittany and the Channel, the Low Countries, the German
Bight and Jutland, Great Britain, Ireland, southern Norway, and the islands of the north).

    python tools/terrain/north_coasts.py      (then tools/terrain/med_coasts.py and tools/terrain/build_terrain.py)

Writes them into tools/terrain/land_west.json, the hand-drawn coasts (idempotent: running it again replaces what it
wrote before); med_coasts.py builds land.json from that file and Natural Earth's coasts further east. Coastlines
are hand-drawn at about the same detail as the first map's, in (longitude, latitude); a few estuaries are opened
wide enough for ships to reach the towns on them (Thames to London, Severn to Bristol, Humber to Hull, Forth to
Leith, Western Scheldt to Antwerp, Elbe to Hamburg, the Zuiderzee to Amsterdam).
"""
import json, math, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PATH = os.path.join(ROOT, 'tools/terrain/land_west.json')
L = json.load(open(PATH))
K = L['K']


def xz(lon, lat):
    return [round((lon + 20) * K, 3), round(-(lat - 36) * K, 3)]


# The continent's northern coast, from Brittany's north-west corner (after (-4.8, 48.5) in the old polygon) round to
# the Baltic shore of Holstein, then out past the map's eastern edge to rejoin the old polygon at (12, 44).
EUROPE_NORTH = [
    (-4.6, 48.62), (-4.0, 48.72), (-3.5, 48.83), (-3.0, 48.85), (-2.6, 48.6), (-2.0, 48.66), (-1.55, 48.65),
    (-1.6, 49.2), (-1.85, 49.7), (-1.25, 49.7), (-1.15, 49.38), (-0.5, 49.35), (0.15, 49.45), (0.2, 49.7),
    (1.1, 49.95), (1.55, 50.2), (1.6, 50.75), (1.85, 50.97), (2.4, 51.06), (3.2, 51.34),
    # the Western Scheldt up to Antwerp and back
    (3.55, 51.33), (3.95, 51.27), (4.25, 51.19), (4.47, 51.16), (4.47, 51.4), (4.1, 51.49), (3.75, 51.5),
    (3.48, 51.54), (3.6, 51.68), (3.85, 51.8), (4.05, 51.98), (4.32, 52.17), (4.55, 52.45), (4.65, 52.75),
    (4.73, 52.96),
    # into the Zuiderzee: West Friesland, the IJ at Amsterdam, the Gelderland and Frisian shores
    (4.95, 52.9), (5.12, 52.82), (5.32, 52.7), (5.12, 52.57), (5.05, 52.45), (4.92, 52.37), (5.2, 52.3),
    (5.5, 52.3), (5.82, 52.42), (5.88, 52.62), (5.65, 52.85), (5.42, 52.92), (5.4, 53.12), (5.75, 53.37),
    (6.3, 53.42), (6.95, 53.42), (7.05, 53.28), (7.25, 53.58), (7.85, 53.7), (8.3, 53.58), (8.55, 53.55),
    (8.6, 53.85), (8.85, 53.85),
    # the Elbe up to Hamburg and back
    (9.25, 53.78), (9.6, 53.55), (10.03, 53.46), (10.05, 53.68), (9.65, 53.77), (9.3, 53.95), (8.9, 54.02),
    (8.82, 54.3), (8.95, 54.5), (8.6, 54.9), (8.65, 55.3), (8.35, 55.5), (8.1, 55.6), (8.12, 56.0), (8.1, 56.6),
    (8.25, 56.9), (8.6, 57.1), (9.4, 57.15), (9.95, 57.55), (10.6, 57.75), (10.5, 57.3), (10.35, 56.95),
    (10.3, 56.55), (10.9, 56.4), (10.25, 56.15), (10.0, 55.75), (9.75, 55.5), (9.65, 55.05), (10.0, 54.55),
    (10.15, 54.38), (11.0, 54.4), (12.0, 54.4),
]

GREAT_BRITAIN = [
    (-5.72, 50.06), (-5.2, 49.96), (-4.75, 50.25), (-4.15, 50.33), (-3.65, 50.22), (-3.4, 50.6), (-2.95, 50.72),
    (-2.45, 50.55), (-1.95, 50.62), (-1.4, 50.82), (-0.8, 50.75), (0.25, 50.74), (0.95, 50.92), (1.38, 51.15),
    (1.42, 51.38), (0.95, 51.43),
    # the Thames up to London and back
    (0.55, 51.4), (0.2, 51.39), (-0.05, 51.39), (-0.2, 51.5), (-0.05, 51.61), (0.3, 51.61), (0.65, 51.6),
    (0.9, 51.64), (0.95, 51.78), (1.3, 51.95), (1.6, 52.2), (1.75, 52.48), (1.68, 52.75), (1.3, 52.96),
    (0.6, 52.98), (0.35, 52.82), (0.05, 52.85), (0.3, 53.1), (0.2, 53.4),
    # the Humber to Hull and back
    (0.0, 53.52), (-0.25, 53.6), (-0.45, 53.66), (-0.42, 53.78), (-0.15, 53.75), (0.12, 53.7), (0.0, 53.95),
    (-0.08, 54.12), (-0.4, 54.28), (-0.6, 54.49), (-1.15, 54.62), (-1.3, 54.8), (-1.42, 55.0), (-1.55, 55.35),
    (-1.75, 55.62), (-2.0, 55.8), (-2.3, 55.95), (-2.6, 55.98),
    # the Firth of Forth to Leith and back
    (-3.0, 55.92), (-3.2, 55.94), (-3.55, 55.98), (-3.55, 56.12), (-3.1, 56.12), (-2.85, 56.18), (-2.6, 56.27),
    (-2.85, 56.42), (-2.55, 56.55), (-2.2, 57.15), (-1.8, 57.45), (-1.95, 57.68), (-2.8, 57.7), (-3.5, 57.68),
    (-4.2, 57.5), (-4.05, 57.75), (-3.75, 57.88), (-3.1, 58.35), (-3.05, 58.64), (-3.6, 58.6), (-4.4, 58.55),
    (-5.0, 58.62), (-5.25, 58.3), (-5.4, 57.9), (-5.7, 57.55), (-5.65, 57.15), (-5.8, 56.95), (-6.15, 56.72),
    (-5.65, 56.48), (-5.55, 56.05), (-5.65, 55.6), (-5.8, 55.3), (-5.45, 55.45), (-5.2, 55.75), (-4.9, 55.92),
    (-4.85, 55.6), (-4.65, 55.45), (-4.95, 55.1), (-5.0, 54.85), (-5.15, 54.68), (-4.4, 54.72), (-3.85, 54.85),
    (-3.4, 54.92), (-3.55, 54.55), (-3.4, 54.25), (-2.95, 54.1), (-3.05, 53.8), (-3.05, 53.45), (-3.3, 53.35),
    (-3.9, 53.32), (-4.55, 53.42), (-4.68, 53.28), (-4.5, 53.1), (-4.78, 52.78), (-4.15, 52.75), (-4.1, 52.45),
    (-4.4, 52.2), (-4.75, 52.08), (-5.3, 51.88), (-5.15, 51.7), (-4.6, 51.65), (-4.25, 51.68), (-3.9, 51.6),
    (-3.55, 51.42), (-3.15, 51.45),
    # the Severn to Bristol and back
    (-2.9, 51.57), (-2.6, 51.65), (-2.4, 51.67), (-2.45, 51.45), (-2.85, 51.36), (-3.1, 51.22), (-3.6, 51.22),
    (-4.2, 51.2), (-4.55, 51.02), (-4.7, 50.75), (-5.0, 50.55), (-5.5, 50.22),
]

IRELAND = [
    (-7.4, 55.38), (-6.2, 55.22), (-5.75, 54.85), (-5.9, 54.65), (-5.45, 54.4), (-6.05, 54.0), (-6.25, 53.62),
    (-6.1, 53.3), (-6.0, 52.95), (-6.35, 52.2), (-7.0, 52.12), (-7.85, 51.88), (-8.3, 51.8), (-9.0, 51.55),
    (-9.8, 51.45), (-10.2, 51.8), (-10.3, 52.15), (-9.7, 52.6), (-9.3, 53.1), (-9.05, 53.25), (-9.6, 53.3),
    (-10.1, 53.45), (-9.9, 54.2), (-9.0, 54.3), (-8.5, 54.4), (-8.6, 54.65), (-8.3, 55.15),
]

# Southern Norway and the Swedish shore of the Kattegat (the polygon runs on past the map's edges).
SCANDINAVIA = [
    (7.05, 58.0), (6.6, 58.1), (5.6, 58.6), (5.6, 58.95), (5.2, 59.4), (5.3, 60.4), (4.95, 61.0), (5.0, 61.6),
    (5.25, 62.0), (6.0, 62.4), (7.0, 62.75), (8.0, 63.2), (9.5, 63.8), (15.0, 64.5), (15.0, 56.0), (12.9, 55.6),
    (12.5, 56.5), (11.8, 57.7), (11.2, 58.4), (11.0, 59.0), (10.5, 59.2), (10.0, 59.0), (9.0, 58.6), (8.0, 58.15),
]

# Islands: centre (lon, lat), half-widths (deg), rotation (deg), seed for the wobble.
ISLANDS = {
    "Isle of Wight": (-1.3, 50.67, 0.22, 0.07, 0, 1),
    "Isle of Man": (-4.52, 54.22, 0.13, 0.17, 20, 2),
    "Anglesey": (-4.35, 53.27, 0.18, 0.12, 0, 3),
    "Lewis and Harris": (-6.6, 58.05, 0.28, 0.42, 25, 4),
    "Uist": (-7.35, 57.35, 0.13, 0.45, 5, 5),
    "Skye": (-6.25, 57.3, 0.3, 0.28, 0, 6),
    "Mull": (-5.95, 56.45, 0.3, 0.16, -10, 7),
    "Islay": (-6.2, 55.8, 0.18, 0.15, 0, 8),
    "Orkney": (-3.05, 59.0, 0.32, 0.18, 0, 9),
    "Shetland": (-1.25, 60.35, 0.16, 0.45, 0, 10),
    "Faroe Islands": (-6.95, 62.05, 0.28, 0.24, 0, 11),
    "Jersey": (-2.13, 49.21, 0.1, 0.05, 0, 12),
    "Guernsey": (-2.58, 49.46, 0.07, 0.05, 0, 13),
    "Texel": (4.8, 53.08, 0.08, 0.1, 30, 14),
    "Funen": (10.4, 55.3, 0.42, 0.25, 0, 15),
    "Zealand": (11.8, 55.5, 0.75, 0.42, 0, 16),
}
# Big landmasses get the continent's rolling hills, not an island's volcanic cone (build_terrain.py reads this).
MAINLANDS = ["Europe", "Africa", "Great Britain", "Ireland", "Scandinavia",
             # low islands (Stage 1.23): rolling ground like the mainland, not a cone
             "Texel", "Funen", "Zealand", "Anglesey", "Orkney", "Isle of Wight", "Jersey", "Guernsey", "Islay", "Uist",
             # Stage 1.31: the Balearics are low islands too (Palma's bay is a plain), not volcanic cones
             "Mallorca", "Menorca", "Ibiza"]


def wobble_ellipse(lon, lat, rx, rz, rot, seed, n=22):
    pts = []
    a0 = math.radians(rot)
    for i in range(n):
        a = i / n * math.tau
        r = 1.0 + 0.12 * math.sin(a * 3 + seed) + 0.07 * math.sin(a * 5 + seed * 2.3)
        x, z = math.cos(a) * rx * r, math.sin(a) * rz * r
        x, z = x * math.cos(a0) - z * math.sin(a0), x * math.sin(a0) + z * math.cos(a0)
        pts.append(xz(lon + x, lat + z))
    return pts


land = [p for p in L['land'] if p['name'] not in ['Great Britain', 'Ireland', 'Scandinavia'] + list(ISLANDS)]
europe = next(p for p in land if p['name'] == 'Europe')
lonlat = [(x / K - 20, 36 - z / K) for x, z in europe['pts']]
# cut the old polygon after Brittany's corner and before (12, 44); splice the new northern coast between
i0 = next(i for i, (lo, la) in enumerate(lonlat) if abs(lo + 4.8) < 1e-6 and abs(la - 48.5) < 1e-6)
i1 = next(i for i, (lo, la) in enumerate(lonlat) if abs(lo - 12.0) < 1e-6 and abs(la - 44.0) < 1e-6)
europe['pts'] = europe['pts'][:i0 + 1] + [xz(*q) for q in EUROPE_NORTH] + europe['pts'][i1:]
land += [{"name": "Great Britain", "pts": [xz(*q) for q in GREAT_BRITAIN]},
         {"name": "Ireland", "pts": [xz(*q) for q in IRELAND]},
         {"name": "Scandinavia", "pts": [xz(*q) for q in SCANDINAVIA]}]
for name, (lo, la, rx, rz, rot, seed) in ISLANDS.items():
    land.append({"name": name, "pts": wobble_ellipse(lo, la, rx, rz, rot, seed)})
L['land'] = land
L['mainlands'] = MAINLANDS
L['bounds'] = {'x0': 0, 'x1': 9300, 'z0': -8100, 'z1': 3000}      # lon -20..11 E, lat 26..63 N (scale 1)
json.dump(L, open(PATH, 'w'))
print('polygons', len(land), 'europe points', len(europe['pts']))
