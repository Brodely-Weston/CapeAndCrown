"""
Stage 1.32: the Mediterranean east of Provence and Algeria, the Adriatic, the Aegean, the Levant and the Black Sea
(to 42 E) — and, since the map is a rectangle, the land and seas north of them to the map's top edge (the Baltic
comes along unpeopled, for a later stage).
Stage 1.34: Africa — south of 27 N the whole continent comes from Natural Earth, down to the Cape (36 S), west to the
Cape Verde islands (26 W) and east to the Horn, the Red Sea and Madagascar (52 E). Arabia, the Persian Gulf and the
Caspian's shores inside that frame come along unpeopled, as the Baltic did.
Stage 1.36: the Indian Ocean -- east to 93 E: the Persian Gulf, the Arabian Sea, India, Ceylon, the Maldives and the
Bay of Bengal to Chittagong (not Burma, Sumatra or beyond). Islands too small for the 1:50m data but needed for a
port (Male in the Maldives) or the map (Diu, Hormuz) are added as small round islets (EXTRA_ISLANDS).
Stage 1.37: east to 105 E, for the Strait of Malacca: the Malay peninsula, Sumatra (as mainland, not an island cone),
the Andaman Sea and the Gulf of Siam come along unpeopled except for Malacca's ports.
Stage 1.42: east to 110.5 E, for the mainland of South-East Asia (Siam, Cambodia, Champa, Dai Viet): channels up the
Chao Phraya to Ayutthaya, the Saigon river to Prey Nokor and the Red River to Thang Long.
Stage 1.43: east to 131.5 E, for the archipelago (Java, Borneo, the Philippines, the Moluccas and Banda): a channel up
the Musi to Palembang; Java, Sulawesi, Luzon and Mindanao take the mainland's terrain; Ternate, Tidore and Banda are
helped out as islets.
Stage 1.46: east to 146 E, for China, Korea, Japan and Ryukyu: channels up the Yangtze to Nanjing, the Pearl River to
Guangzhou, the Han to Hanseong, the Yodo to Kyoto, the Hai to Tianjin, the Min to Fuzhou, the Qiantang to Hangzhou, the
Huangpu to Shanghai and the Yong to Ningbo; Japan's narrow straits (Kanmon, Akashi, Kitan) opened.
Stage 1.47: north to 72 N, for the White Sea, the Barents Sea and the North Cape: Natural Earth everywhere north of
SEAM_ARCTIC (Norway's north, Iceland, a corner of Greenland, the Russian Arctic coast, unpeopled east of the Pechora);
channels up the Northern Dvina to Kholmogory, the Pechora to Pustozersk, the Narva to Ivangorod, the Daugava to Riga,
the Trave to Lubeck, the Swine and the Oder to Stettin, across the Frisches Haff to Konigsberg, up the Don to Azak and
into the Bay of Kotor; the Sound opened.
Stage 1.48: Sweden and Finland -- channels up the Göta älv, Slätbaken, the Gavleån and Vyborg Bay.
Stage 1.49: Norway -- the inner Oslofjord, the Glomma and the Skienselva; Marstrand's island.

    python tools/terrain/med_coasts.py             (then tools/terrain/build_terrain.py)
    python tools/terrain/med_coasts.py --refresh   (re-extract ne_east.json from Natural Earth first)

Coasts south of 27 N, east of 6.5 E (south of 46.5 N) and east of 10.9 E (further north) come from Natural Earth's 1:50m land
(public domain), kept in tools/terrain/ne_east.json (only the part this map needs). West of those lines the
hand-drawn coasts of the earlier stages are kept as they were; the two are joined by polygon union. Corsica,
Sardinia and Zealand, which lie across the line, now come from Natural Earth too.

At this map's scale (750 m to the degree) the narrowest straits would be a few metres wide, so they are opened to
a navigable width: the Bosporus, the Dardanelles, the Strait of Messina, the Strait of Kerch and the Rio strait into
the Gulf of Corinth. Islands smaller than MIN_ISLAND are dropped (the smallest Aegean rocks).

Writes tools/terrain/land.json (idempotent: it starts again from land_west.json, a copy of the hand-drawn coasts
saved the first time it runs).
"""
import json, math, os, sys
import shapely
from shapely.geometry import Polygon, MultiPolygon, LineString, box, shape, Point
from shapely.ops import unary_union
from shapely.affinity import translate

HERE = os.path.dirname(os.path.abspath(__file__))
LAND = os.path.join(HERE, 'land.json')
WEST = os.path.join(HERE, 'land_west.json')
NE_EAST = os.path.join(HERE, 'ne_east.json')
NE_URL = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_50m_land.geojson"

LON0, LON1, LAT0, LAT1 = -165.0, 195.0, -70.0, 84.8
# Stage 1.68: south to 70 S (was 48 S): Patagonia, Tierra del Fuego and Cape Horn, the Falklands, South Georgia, the
# far southern islands and Antarctica's coasts under their ice. (The map's corner is its north-west one, so moving its
# south edge moves no grid.)
# Stage 1.66: north to 84.8 N (was 72): the Arctic's coasts and islands, Greenland whole, and the pack ice of 1502 (the
# Little Ice Age) over the Arctic Ocean and its marginal seas -- solid ground to a ship (ICE_REGIONS). 12.8 degrees
# more = 19 200 m, a whole number of every grid's cells (terrain tiles 960 m, coarse 120 m, routing 100 / 400 m, chart
# 60 m): the grids keep their alignment, so everything south of 72 N comes out exactly as it was
# Stage 1.50: east across the 180th meridian and south to New Zealand. Stage 1.51: THE WHOLE GLOBE, wrapping round: the
# map runs from the seam at 165 W (LON0, open sea between Samoa and Hawai'i) east all the way round to the same meridian
# (LON1 = LON0 + 360; lon 180..195 = 180 W..165 W). The terrain grid runs a few cells past LON1 (its width rounds up to
# whole tiles), so the land there is the land just east of LON0 again (WRAP_PAD); the game wraps every lookup.
SEAM_AFRICA = 27.0        # Natural Earth everywhere south of this latitude (Stage 1.34)
SEAM_WEST = -19.5         # ...and everywhere west of this longitude (Stage 1.51: the Azores and the Americas)
WRAP_PAD = 0.6            # Stage 1.51: land drawn this far past LON1 (= just east of LON0 again), for the grid's last cells
SEAM_SOUTH = 6.5          # Natural Earth east of this, south of SEAM_LAT
SEAM_NORTH = 10.9         # ...and east of this further north
SEAM_LAT = 46.5
SEAM_ARCTIC = 62.6       # Stage 1.47: Natural Earth everywhere north of this (Norway's north, Iceland, the White Sea)
SIMPLIFY = 0.012          # degrees (about 9 m on this map)
MIN_ISLAND = 0.0025       # square degrees
DROP_WEST = {'Corsica', 'Sardinia', 'Zealand'}
# Stage 1.66: where the summer pack ice lay c. 1500 (map longitudes, -165..195). Sea inside these is made ice: land to
# the terrain, the routing grid and a ship's keel, drawn white and flat. It closes every Arctic passage -- the North-East
# by the Kara Sea and the Siberian seas, the North-West by the Canadian archipelago's channels and Lancaster Sound --
# and lies along East Greenland (the drift ice that cut the Norse colonies off), leaving open the Norwegian and
# Barents seas, Svalbard's west coast, the White Sea, Iceland's waters, Davis Strait, Hudson Bay and Bering Strait.
ICE_REGIONS = [
    [(LON0 - 1.0, 80.0), (LON1 + 1.0, 80.0), (LON1 + 1.0, 86.0), (LON0 - 1.0, 86.0)],     # the Arctic Ocean
    [(-25.0, 76.5), (10.0, 76.5), (10.0, 86.0), (-25.0, 86.0)],                             # Greenland Sea, Fram Strait
    [(-12.0, 76.5), (-16.0, 73.0), (-19.5, 70.0), (-27.0, 67.5), (-34.0, 65.5), (-39.5, 62.8), (-42.5, 60.0),
     (-44.0, 59.6), (-45.0, 62.0), (-42.0, 66.0), (-40.0, 70.0), (-35.0, 76.5)],              # East Greenland's drift ice
    [(20.0, 77.5), (60.0, 77.5), (60.0, 86.0), (20.0, 86.0)],                               # the northern Barents Sea
    [(45.0, 75.5), (60.0, 75.5), (60.0, 86.0), (45.0, 86.0)],                               # off Novaya Zemlya's north
    [(57.0, 69.3), (100.0, 69.3), (100.0, 86.0), (57.0, 86.0)],                             # the Kara Sea (and its gates)
    [(100.0, 70.5), (LON1 + 1.0, 70.5), (LON1 + 1.0, 86.0), (100.0, 86.0)],                 # Laptev, East Siberian, Chukchi
    [(LON0 - 1.0, 68.3), (-80.0, 68.3), (-80.0, 86.0), (LON0 - 1.0, 86.0)],                 # Beaufort, the archipelago
    [(-80.0, 73.5), (-55.0, 73.5), (-55.0, 86.0), (-80.0, 86.0)],                           # Baffin Bay's north, Lancaster
    # Stage 1.68: the Southern Ocean's pack ice, round Antarctica from 64 S (the Drake Passage open between Cape Horn and
    # the ice), and the Weddell Sea's, which reaches out past the South Orkneys
    [(LON0 - 1.0, LAT0 - 2.0), (LON1 + 1.0, LAT0 - 2.0), (LON1 + 1.0, -64.0), (LON0 - 1.0, -64.0)],
    [(-57.0, -64.5), (-15.0, -64.5), (-15.0, -60.5), (-57.0, -60.5)],
]
ICE_WOBBLE = 0.35         # degrees: the ice edge wanders this far either way (so it isn't ruled straight) where it
ICE_WOBBLE_OPEN = 1.1     # closes a passage (Canada, Baffin Bay -- each closed by more than this), and further over the
                          # open seas (the Kara Gates by more than 0.75, ICE_WOBBLE_KARA); tests/arctic_test.gd checks
ICE_WOBBLE_KARA = 0.75


def _wobble_amp(lo, la):
    if la < 0.0: return ICE_WOBBLE_OPEN          # (the Southern Ocean: nothing to keep shut)
    if -170.0 <= lo <= -55.0: return ICE_WOBBLE
    if 50.0 <= lo <= 102.0: return ICE_WOBBLE_KARA
    return ICE_WOBBLE_OPEN


def ice_wobble(g):
    """The ice edge given a ragged, natural line: points every 0.15 degrees moved by a smooth pseudo-noise."""
    def n(a, b, s):
        return (math.sin(a * 1.37 + b * 0.71 + s) * 0.5 + math.sin(a * 3.11 - b * 1.93 + s * 2.3) * 0.3
                + math.sin(a * 7.7 + b * 4.1 + s * 5.1) * 0.2)
    def move(xy):
        import numpy as _np
        out = _np.array(xy, float)
        for i, (lo, la) in enumerate(xy):
            a = _wobble_amp(lo, la)
            out[i] = (lo + a * 0.8 * n(lo * 0.9, la * 1.3, 1.0), la + a * n(lo * 1.1, la * 0.7, 4.0))
        return out
    return shapely.transform(shapely.segmentize(g, 0.15), move).buffer(0)
# ...and glaciers (drawn white only): Greenland's ice cap, everything north of GLACIER_LAT, Novaya Zemlya's north
GLACIER_LAT = 77.5
# Stage 1.66: the land south of FREEZE_LAT is taken as it was drawn at Stage 1.65 (land_frozen_s.json, that stage's
# land.json), and only the north from this script's own polygons -- so the Arctic's coming (and a fresh copy of the
# Natural Earth data, a hair different) leaves every coast and port further south exactly where it was. (Douglas-Peucker
# simplification is not local: a continent given new northern coasts was simplified differently all round.)
FROZEN_SOUTH = os.path.join(HERE, 'land_frozen_s.json')
FREEZE_LAT = 71.5
FREEZE_S = -47.5          # Stage 1.68: ...and north of this (the far south drawn afresh)
GLACIER_INSET = 0.45      # degrees: Greenland's ice-free coastal fringe

# straits opened to a navigable width: (name, [(lon, lat)...], width in degrees). 0.2 deg = 150 m on this map: the
# least that leaves a clear lane for the merchants' 50 m routing grid (water counts as open ~30 m from any shore).
# build_terrain.py carves them again after its coastline wander, so they stay open.
CHANNELS = [
    # Stage 1.68: the Strait of Magellan (Punta Dungeness, the First and Second Narrows, Paso Ancho, Cape Froward, Paso
    # Tortuoso, Long Reach, Cabo Pilar) and the Beagle channel past Ushuaia -- both narrower than Natural Earth's
    # 1:50m coast can show
    ('Strait of Magellan', [(-68.3, -52.38), (-68.9, -52.45), (-69.55, -52.52), (-70.0, -52.62), (-70.4, -52.75), (-70.7, -53.1),
        (-70.85, -53.5), (-71.0, -53.8), (-71.3, -53.95), (-71.9, -53.85), (-72.4, -53.6), (-72.9, -53.35), (-73.4, -53.05),
        (-74.0, -52.85), (-74.8, -52.68)], 0.14),
    ('Beagle channel', [(-70.6, -54.95), (-70.0, -54.88), (-69.5, -54.88), (-68.8, -54.87), (-68.3, -54.87), (-67.8, -54.91),
        (-67.3, -54.95), (-66.8, -55.0), (-66.4, -55.05)], 0.14),
    ('Bosporus', [(28.985, 40.985), (29.01, 41.03), (29.05, 41.08), (29.06, 41.13), (29.09, 41.19), (29.15, 41.25)], 0.2),
    ('Dardanelles', [(26.12, 40.0), (26.25, 40.08), (26.38, 40.17), (26.5, 40.27), (26.67, 40.38), (26.78, 40.45)], 0.22),
    ('Strait of Messina', [(15.64, 38.32), (15.63, 38.22), (15.61, 38.13), (15.58, 38.02)], 0.2),
    ('Strait of Kerch', [(36.58, 45.42), (36.6, 45.3), (36.6, 45.2), (36.55, 45.08)], 0.2),
    ('Rio strait', [(21.68, 38.27), (21.78, 38.31), (21.88, 38.36)], 0.2),
    # Stage 1.41: up the Shatt al-Arab to Basra
    ('Shatt al-Arab', [(48.95, 29.85), (48.62, 30.08), (48.3, 30.3), (48.02, 30.44), (47.86, 30.5)], 0.2),
    # Stage 1.42: up the rivers to Ayutthaya, Prey Nokor and Thang Long
    ('Chao Phraya', [(100.58, 13.42), (100.55, 13.7), (100.52, 13.95), (100.55, 14.18), (100.57, 14.35)], 0.2),
    ('Saigon river', [(106.98, 10.33), (106.85, 10.5), (106.76, 10.65), (106.72, 10.77)], 0.2),
    ('Red River', [(106.62, 20.2), (106.35, 20.42), (106.1, 20.62), (105.92, 20.85), (105.85, 21.03)], 0.2),
    # Stage 1.43: up the Musi to Palembang
    ('Musi', [(105.0, -2.25), (104.92, -2.42), (104.86, -2.62), (104.8, -2.82), (104.76, -2.98)], 0.2),
    # Stage 1.46: East Asia -- the rivers to the inland cities, and Japan's straits
    ('Yangtze', [(121.95, 31.3), (121.5, 31.55), (121.1, 31.78), (120.6, 31.9), (120.2, 32.0), (119.75, 32.25), (119.3, 32.25), (118.95, 32.18), (118.75, 32.08)], 0.25),
    ('Huangpu', [(121.52, 31.4), (121.5, 31.3), (121.49, 31.24)], 0.2),
    ('Pearl River', [(113.75, 22.45), (113.65, 22.75), (113.55, 22.95), (113.4, 23.06), (113.27, 23.12)], 0.2),
    ('Han River', [(126.45, 37.72), (126.62, 37.66), (126.75, 37.6), (126.85, 37.56), (126.94, 37.54)], 0.2),
    ('Yodo River', [(135.38, 34.66), (135.5, 34.72), (135.6, 34.8), (135.68, 34.88), (135.76, 34.95)], 0.2),
    ('Hai River', [(117.75, 38.97), (117.5, 39.03), (117.3, 39.1), (117.2, 39.13)], 0.2),
    ('Min River', [(119.68, 26.1), (119.5, 26.05), (119.3, 26.06)], 0.2),
    ('Qiantang', [(121.0, 30.38), (120.65, 30.32), (120.4, 30.28), (120.2, 30.25)], 0.2),
    ('Yong River', [(121.78, 29.98), (121.65, 29.92), (121.55, 29.87)], 0.2),
    ('Kanmon Strait', [(130.85, 33.92), (130.93, 33.96), (131.02, 33.96), (131.1, 33.93)], 0.2),
    ('Akashi Strait', [(134.92, 34.58), (135.0, 34.62), (135.1, 34.64)], 0.2),
    ('Kitan Strait', [(135.0, 34.33), (135.05, 34.27), (135.1, 34.2)], 0.2),
    # Stage 1.47: the Baltic, the White Sea and the Black Sea's north -- the rivers and lagoons to Muscovy's, Livonia's,
    # Prussia's, Pomerania's and the Hanse's towns; the Sound (too narrow at 1:50m) opened; the Bay of Kotor
    ('Oresund', [(12.55, 56.12), (12.62, 56.03), (12.68, 55.93), (12.72, 55.82)], 0.2),
    ('Trave', [(10.92, 53.98), (10.8, 53.92), (10.69, 53.87)], 0.2),
    ('Swine and Oder', [(14.27, 53.97), (14.29, 53.85), (14.4, 53.74), (14.55, 53.62), (14.6, 53.5), (14.57, 53.43)], 0.2),
    ('Frisches Haff', [(19.84, 54.66), (20.0, 54.67), (20.2, 54.69), (20.38, 54.7), (20.5, 54.71)], 0.2),
    ('Daugava', [(24.0, 57.08), (24.07, 56.99), (24.1, 56.95)], 0.2),
    ('Narva', [(28.0, 59.5), (28.1, 59.43), (28.2, 59.38)], 0.2),
    ('Northern Dvina', [(40.3, 64.85), (40.5, 64.62), (40.7, 64.5), (41.0, 64.42), (41.35, 64.32), (41.65, 64.23)], 0.25),
    ('Pechora', [(53.5, 68.3), (53.35, 68.05), (53.1, 67.8), (52.85, 67.62), (52.62, 67.54)], 0.25),
    ('Don', [(39.2, 47.13), (39.3, 47.12), (39.42, 47.11)], 0.2),
    ('Bay of Kotor', [(18.5, 42.43), (18.6, 42.46), (18.69, 42.47), (18.74, 42.45), (18.77, 42.42)], 0.2),
    # Stage 1.48: Sweden and Finland -- up the Göta älv to Nya Lödöse, Slätbaken to Söderköping, the Gavleån to Gävle and the
    # head of Vyborg Bay to Viborg
    ('Gota alv', [(11.84, 57.67), (11.91, 57.7), (11.97, 57.72)], 0.2),
    ('Slatbaken', [(16.45, 58.59), (16.37, 58.53), (16.32, 58.49)], 0.2),
    ('Gavlean', [(17.28, 60.71), (17.2, 60.69), (17.15, 60.67)], 0.2),
    ('Vyborg Bay', [(28.6, 60.59), (28.68, 60.65), (28.75, 60.71)], 0.2),
    # Stage 1.49: Norway -- the inner Oslofjord (too narrow at 1:50m) to Oslo, the Glomma to Borg, the Skienselva to Skien
    ('Oslofjord', [(10.58, 59.74), (10.6, 59.8), (10.64, 59.85), (10.69, 59.88), (10.75, 59.9)], 0.2),
    ('Glomma', [(11.1, 59.13), (11.1, 59.2), (11.11, 59.28)], 0.2),
    ('Skienselva', [(9.62, 59.1), (9.61, 59.16), (9.61, 59.21)], 0.2),
    # Stage 1.55: harbours the routing grid could not reach -- basins inland with no way out, or water too narrow to
    # sail (open water counts only ~30 m clear of a shore). Each runs from the sea to the port, traced once by a path
    # search over the game's heights that follows whatever water there is and crosses as little land as it can.
    # godot/tests/harbour_access_test.gd checks that every port's roads open on the routing grid's sea.
    ('Damietta branch', [(32.2036, 31.4010), (32.1236, 31.3477), (32.0169, 31.3343)], 0.2),
    ('Bach Dang', [(107.3875, 20.7915), (107.4408, 20.8715)], 0.2),
    ('Sakai roads', [(134.7209, 34.5991), (134.8276, 34.6257), (134.9342, 34.6257), (135.0409, 34.6257), (135.1476, 34.6257),
                     (135.2543, 34.6257), (135.3342, 34.7057)], 0.2),
    ('Kagoshima Bay', [(130.5315, 31.0631), (130.5448, 31.1031), (130.6248, 31.2098), (130.6515, 31.3164), (130.6515, 31.4231),
                       (130.6515, 31.5298)], 0.2),
    ('Trondheimsfjord', [(9.8443, 64.0730), (9.7910, 63.9930), (9.6843, 63.8863), (9.5777, 63.7797), (9.6177, 63.6863),
                         (9.7243, 63.6597), (9.8310, 63.5797), (9.9377, 63.5130), (10.0443, 63.4463), (10.1510, 63.4997),
                         (10.2577, 63.5263), (10.3643, 63.5530), (10.4710, 63.5530)], 0.2),
    ('Saltsjon', [(18.6680, 59.2581), (18.6280, 59.3381), (18.5347, 59.4181), (18.4280, 59.4181), (18.3213, 59.4181)], 0.2),
    ('Slatbaken outer', [(16.9333, 58.3980), (16.8800, 58.5047), (16.8400, 58.6113), (16.7467, 58.6380), (16.6400, 58.6247),
                         (16.5333, 58.6113), (16.4267, 58.5580), (16.3200, 58.5580)], 0.2),
    ('Oslofjord inner', [(10.5487, 58.9933), (10.5487, 59.0467), (10.5487, 59.1533), (10.5487, 59.2600), (10.5487, 59.3667),
                         (10.5487, 59.4733), (10.5487, 59.5800), (10.5753, 59.6867), (10.6820, 59.7933), (10.6820, 59.9000)], 0.2),
    ('Frierfjord', [(9.7287, 58.7300), (9.7287, 58.7833), (9.7287, 58.8900), (9.6620, 58.9967), (9.5953, 59.1033), (9.5420, 59.2100)], 0.2),
    # Stage 1.58: up the St Lawrence above Stadacona (Quebec) to Hochelaga (Montreal), where the river is far narrower
    # than a cell of the routing grid at this scale; and Roanoke Inlet through the Outer Banks, open in the 1500s
    # (it silted up in the 1800s) -- the way in to Roanoke Island and the sounds
    ('St Lawrence', [(-70.3, 47.45), (-71.0, 46.95), (-71.2, 46.81), (-71.6, 46.66), (-72.0, 46.47), (-72.55, 46.3),
                     (-73.05, 46.0), (-73.35, 45.75), (-73.55, 45.52)], 0.2),
    ('Roanoke Inlet', [(-75.42, 35.93), (-75.55, 35.92), (-75.64, 35.91)], 0.15),
]

# names for the larger islands Natural Earth gives (any point inside the island)
ISLANDS = {
    'Sicily': (14.2, 37.5), 'Sardinia': (9.0, 40.0), 'Corsica': (9.1, 42.2), 'Crete': (24.9, 35.2), 'Cyprus': (33.2, 35.0),
    'Euboea': (23.8, 38.6), 'Rhodes': (28.0, 36.2), 'Lesbos': (26.3, 39.2), 'Chios': (26.0, 38.37), 'Samos': (26.8, 37.73),
    'Corfu': (19.85, 39.6), 'Kefalonia': (20.55, 38.25), 'Zakynthos': (20.8, 37.78), 'Malta': (14.43, 35.9), 'Djerba': (10.9, 33.8),
    'Elba': (10.25, 42.78), 'Naxos': (25.45, 37.05), 'Andros': (24.85, 37.85), 'Lemnos': (25.25, 39.9), 'Thasos': (24.7, 40.68),
    'Kythira': (23.0, 36.25), 'Karpathos': (27.15, 35.6), 'Kos': (27.15, 36.85), 'Gotland': (18.5, 57.5), 'Oland': (16.6, 56.7),
    'Bornholm': (14.9, 55.1), 'Zealand': (11.8, 55.5), 'Lolland': (11.4, 54.8), 'Saaremaa': (22.5, 58.4), 'Hiiumaa': (22.6, 58.9),
    'Rugen': (13.4, 54.45), 'Aland': (19.95, 60.2), 'Brac': (16.6, 43.32), 'Hvar': (16.75, 43.15), 'Krk': (14.6, 45.07),
    'Cres': (14.4, 44.9), 'Lipari': (14.95, 38.48), 'Ischia': (13.9, 40.73), 'Capri': (14.24, 40.55), 'Aegina': (23.5, 37.73),
    'Salamis': (23.47, 37.93), 'Ikaria': (26.15, 37.6), 'Tenedos': (26.0, 39.83), 'Imbros': (25.85, 40.18), 'Samothrace': (25.55, 40.47),
    # Stage 1.34: Africa
    'Madagascar': (46.8, -19.0), 'Zanzibar': (39.35, -6.1), 'Pemba': (39.75, -5.15), 'Mafia': (39.7, -7.85),
    'Grande Comore': (43.33, -11.65), 'Anjouan': (44.42, -12.22), 'Moheli': (43.75, -12.3), 'Mayotte': (45.15, -12.82),
    'Bioko': (8.7, 3.5), 'Sao Tome': (6.6, 0.25), 'Principe': (7.4, 1.62), 'Annobon': (5.63, -1.43),
    'Santiago': (-23.62, 15.08), 'Fogo': (-24.38, 14.92), 'Brava': (-24.7, 14.85), 'Maio': (-23.18, 15.2), 'Boa Vista': (-22.8, 16.1),
    'Sal': (-22.93, 16.72), 'Sao Nicolau': (-24.25, 16.6), 'Sao Vicente': (-24.97, 16.85), 'Santo Antao': (-25.15, 17.05),
    'Dahlak': (40.1, 15.7), 'Lamu': (40.88, -2.27), 'Pate': (41.05, -2.1), 'Bazaruto': (35.48, -21.68),
    # Stage 1.36: the Indian Ocean
    'Ceylon': (80.7, 7.8), 'Socotra': (53.9, 12.5), 'Hormuz': (56.46, 27.06), 'Qeshm': (55.9, 26.8), 'Bahrain': (50.55, 26.05),
    'Mauritius': (57.55, -20.25), 'Reunion': (55.5, -21.1), 'Rodrigues': (63.4, -19.7), 'Kharg': (50.32, 29.25),
    'Masirah': (58.75, 20.4), 'Salsette': (72.88, 19.1), 'Andaman': (92.75, 12.5),
    # Stage 1.37: the Strait of Malacca
    'Sumatra': (101.5, -0.5), 'Penang': (100.25, 5.4), 'Langkawi': (99.8, 6.35), 'Bintan': (104.45, 1.05), 'Batam': (104.03, 1.08),
    'Great Nicobar': (93.85, 7.0), 'Phuket': (98.35, 7.95),
    # Stage 1.42
    'Hainan': (109.6, 19.2), 'Phu Quoc': (103.97, 10.23), 'Samui': (100.0, 9.5), 'Cat Ba': (107.05, 20.8),
    # Stage 1.43: the archipelago
    'Java': (110.0, -7.3), 'Sulawesi': (120.3, -2.0), 'Luzon': (121.0, 16.0), 'Mindanao': (125.0, 7.5), 'Borneo': (114.0, 0.5),
    'Bali': (115.1, -8.4), 'Lombok': (116.3, -8.6), 'Sumbawa': (117.4, -8.7), 'Flores': (121.0, -8.6), 'Timor': (124.7, -9.32), 'Sumba': (120.17, -9.84),
    'Halmahera': (127.9, 1.3), 'Seram': (129.5, -3.1), 'Buru': (126.6, -3.4), 'Ambon': (128.15, -3.65), 'Panay': (122.5, 11.1),
    'Negros': (123.0, 10.0), 'Cebu': (123.75, 10.4), 'Bohol': (124.2, 9.85), 'Leyte': (124.85, 10.9), 'Samar': (125.0, 11.8),
    'Mindoro': (121.0, 13.0), 'Palawan': (118.66, 9.83), 'Jolo': (121.0, 5.97), 'Bangka': (106.1, -2.1), 'Belitung': (107.9, -2.85),
    'Madura': (113.3, -7.05), 'Taiwan': (121.0, 23.7), 'Kyushu': (131.04, 32.51),
    'Australia': (122.58, -23.58),     # its west, unpeopled (and unknown to the Old World)
    # Stage 1.46: East Asia
    'Honshu': (138.0, 36.0), 'Shikoku': (133.5, 33.7), 'Hokkaido': (142.8, 43.4), 'Sakhalin': (142.8, 50.0),
    'Jeju': (126.55, 33.38), 'Tsushima': (129.3, 34.4), 'Okinawa': (127.95, 26.55), 'Awaji': (134.85, 34.4),
    'Sado': (138.4, 38.0), 'Hirado': (129.5, 33.3), 'Iki': (129.72, 33.79), 'Goto': (128.83, 32.7),
    'New Guinea': (141.26, -4.86),     # unpeopled on this map
    # Stage 1.47: the North
    'Iceland': (-18.6, 64.9), 'Greenland': (-45.0, 65.0), 'Baffin Island': (-70.0, 68.0), 'Victoria Island': (-110.0, 70.7), 'Novaya Zemlya': (55.0, 71.5), 'Vaygach': (59.5, 70.1),
    'Kolguyev': (49.0, 69.1), 'Solovetsky': (35.71, 65.08), 'Lofoten': (14.2, 68.2), 'Senja': (17.4, 69.3),
    'Soroya': (22.5, 70.6), 'Mageroya': (25.8, 71.0), 'Hinnoya': (16.0, 68.5), 'Kildin': (34.1, 69.33),
    # Stage 1.50: Oceania (east of 180 as lon + 360 up to 195, the seam; beyond it negative)
    'North Island': (175.5, -39.0), 'South Island': (170.5, -44.0), 'Stewart Island': (167.98, -46.98), 'Tasmania': (146.6, -42.0),
    'Tongatapu': (184.8, -21.18), "Vava'u": (186.0, -18.65), 'Viti Levu': (178.0, -17.8), 'Vanua Levu': (179.2, -16.6),
    'Lakeba': (181.2, -18.2), 'Upolu': (188.25, -13.9), "Savai'i": (187.6, -13.6), 'Tutuila': (189.3, -14.3),
    "Ra'iatea": (-151.43, -16.82), 'Tahiti': (-149.45, -17.65), "Hawai'i": (-155.50, 19.6), 'Maui': (-156.30, 20.8),
    "O'ahu": (-158.00, 21.45), "Kaua'i": (-159.50, 22.05), "Moloka'i": (-157.00, 21.13), 'Pohnpei': (158.22, 6.88),
    'Kosrae': (162.98, 5.32), 'Guam': (144.78, 13.45), 'Saipan': (145.75, 15.2), 'New Caledonia': (165.5, -21.3),
    'Espiritu Santo': (166.9, -15.4), 'Guadalcanal': (160.0, -9.6), 'New Britain': (150.5, -5.6), 'Rarotonga': (-159.77, -21.23),
    # Stage 1.51: Melanesia
    'Kiriwina': (151.05, -8.6), 'Woodlark': (152.8, -9.1), 'Fergusson': (150.6, -9.5), 'Normanby': (151.0, -10.0),
    'New Georgia': (157.5, -8.25), 'Malaita': (161.0, -9.0), 'Efate': (168.35, -17.65), 'Mare': (167.95, -21.5),
    'Kodiak': (-152.50, 57.5),
    # Stage 1.52: the eastern Pacific
    'Nuku Hiva': (-140.1, -8.85), 'Hiva Oa': (-139.0, -9.78), 'Rapa Nui': (-109.35, -27.12), 'Moresby Island': (-131.8, 52.8),
    'Graham Island': (-132.4, 53.6),
    # Stage 1.53: the Caribbean
    'Hispaniola': (-71.0, 19.0), 'Cuba': (-79.0, 21.8), 'Jamaica': (-77.3, 18.1), 'Puerto Rico': (-66.5, 18.2),
    'San Salvador': (-74.48, 24.05), 'Dominica': (-61.35, 15.42), 'Guadeloupe': (-61.55, 16.2), 'St Vincent': (-61.2, 13.25), 'Santa Cruz Island': (-119.75, 34.0), 'Puna': (-80.2, -2.85), 'Isla del Rey': (-78.95, 8.38), 'North America': (-100.0, 45.0), 'South America': (-60.0, -15.0),
    # Stage 1.56: the Gulf, Yucatan and Central America
    'Cozumel': (-86.9, 20.42), 'Guanaja': (-85.88, 16.46),
    # Stage 1.68: the far south
    'Tierra del Fuego': (-68.5, -53.9), 'East Falkland': (-58.8, -51.7), 'West Falkland': (-60.2, -51.7),
    'South Georgia': (-36.6, -54.3), 'Navarino': (-67.7, -55.0), 'Hoste': (-69.2, -55.2), 'Staten Island': (-64.3, -54.78),
    'Wellington': (-74.6, -49.3), 'Riesco': (-72.3, -52.7), 'Santa Ines': (-72.9, -53.7), 'Kerguelen': (69.5, -49.3),
    # Stage 1.57: Brazil, Tierra Firme and the South Atlantic
    'Terceira': (-27.2, 38.72), 'Sao Miguel': (-25.5, 37.78), 'St Helena': (-5.71, -15.96), 'Margarita': (-63.95, 11.0),
    'Trinidad': (-61.3, 10.45), 'Marajo': (-49.5, -1.0), 'Santa Catarina': (-48.5, -27.6),
    # Stage 1.58: North America's Atlantic coast
    'Newfoundland': (-56.0, 48.8), 'Cape Breton': (-60.8, 46.1), 'Long Island': (-73.0, 40.85), 'Prince Edward Island': (-63.3, 46.35),
    'Anticosti': (-63.0, 49.45), 'Nantucket': (-70.08, 41.28), 'Marthas Vineyard': (-70.62, 41.4), 'Roanoke Island': (-75.67, 35.9),
}
FORCE_MAINLAND = {'Tierra del Fuego', 'Sumatra', 'Java', 'Sulawesi', 'Luzon', 'Mindanao', 'Borneo', 'Honshu', 'Kyushu', 'Shikoku', 'Hokkaido', 'Sakhalin', 'Taiwan',
                  'Iceland', 'Greenland', 'Novaya Zemlya', 'North Island', 'South Island', 'Tasmania', 'New Caledonia', 'New Britain',
                  "Hawai'i", 'Viti Levu', 'Newfoundland'}    # big enough to have the mainland's coasts and hills, not an island's single cone
# (name, lon, lat, radius in degrees): islets added where the 1:50m data has nothing or too little, so a port has ground
# (Hormuz and Diu lie too close to the mainland at this scale -- a 60 m strait -- so their towns stand on the shore)
EXTRA_ISLANDS = [('Male', 73.51, 4.17, 0.22), ('North Male Atoll', 73.45, 4.75, 0.12), ('South Male Atoll', 73.42, 3.75, 0.1),
                 ('Ari Atoll', 72.85, 3.9, 0.1),
                 # Stage 1.43: the clove and nutmeg islands, too small at 1:50m
                 ('Ternate', 127.31, 0.82, 0.08), ('Tidore', 127.41, 0.66, 0.07), ('Banda', 129.88, -4.53, 0.06),
                 # Stage 1.49: Marstrand's island off Bohuslän
                 ('Marstrand', 11.57, 57.887, 0.05),
                 # Stage 1.50: Kosrae, below the 1:50m data's smallest islands
                 ('Kosrae', 162.97, 5.32, 0.07),
                 # Stage 1.51: Dobu and the Amphletts, below the 1:50m data's smallest islands
                 ('Dobu', 150.87, -9.735, 0.04), ('Amphlett', 150.83, -9.265, 0.035),
                 # Stage 1.52: Anaa atoll in the Tuamotu, and Mangareva, below the 1:50m data's smallest islands
                 ('Anaa', -145.52, -17.38, 0.06), ('Mangareva', -134.97, -23.14, 0.05),
                 # Stage 1.56: Matecumbe in the Florida Keys, below the 1:50m data's smallest islands
                 ('Matecumbe', -80.65, 24.93, 0.04)]
# (Ternate and Tidore are drawn larger than life, so each town has room on its island, with a strait kept between them)


def refresh():
    import urllib.request
    if os.environ.get('NE_FILE'):           # a copy already downloaded (curl handles the proxy better than urllib)
        gj = json.load(open(os.environ['NE_FILE']))
    else:
        print('downloading', NE_URL)
        with urllib.request.urlopen(NE_URL) as r:
            gj = json.load(r)
    region = unary_union([box(SEAM_SOUTH - 0.5, LAT0 - 0.5, LON1 + 1.0, LAT1 + 1.0), box(LON0 - 1.0, LAT0 - 1.0, LON1 + 1.0, SEAM_AFRICA + 0.5),
                          box(LON0 - 1.0, SEAM_ARCTIC - 0.5, LON1 + 1.0, LAT1 + 1.0), box(LON0 - 1.0, LAT0 - 1.0, SEAM_WEST + 0.5, LAT1 + 1.0)])
    out = []
    for f in gj['features']:
        g0 = shape(f['geometry'])
        # Stage 1.50: the map runs past 180 E, so the western hemisphere's land is taken again shifted by +360 degrees
        pieces = [g0.intersection(region)] if g0.intersects(region) else []
        g1 = translate(g0, 360.0)
        if g1.intersects(region):
            pieces.append(g1.intersection(region).intersection(box(180.0, -91, 400, 91)))
        for g in pieces:
          for p in (g.geoms if hasattr(g, 'geoms') else [g]):
            if isinstance(p, Polygon) and p.area > 1e-5:
                out.append([[round(x, 4), round(y, 4)] for x, y in p.exterior.coords] + [])
                for hole in p.interiors:
                    out.append({'hole_of': len(out) - 1, 'pts': [[round(x, 4), round(y, 4)] for x, y in hole.coords]})
    json.dump({'source': 'Natural Earth 1:50m land (public domain), ' + NE_URL, 'polys': out}, open(NE_EAST, 'w'))
    print('wrote', NE_EAST, len(out), 'rings')


def ne_land():
    d = json.load(open(NE_EAST))
    polys = []
    rings = d['polys']
    shells = {}
    for i, r in enumerate(rings):
        if isinstance(r, list):
            shells[i] = (r, [])
    for r in rings:
        if isinstance(r, dict):
            shells[r['hole_of']][1].append(r['pts'])
    for sh, holes in shells.values():
        polys.append(Polygon(sh, holes).buffer(0))
    return unary_union(polys)


def freeze_south(out, mainlands, K):
    """The frozen land south of FREEZE_LAT joined to this run's land north of it (pack ice kept as it is)."""
    F = json.load(open(FROZEN_SOUTH))
    ll = lambda pts: Polygon([(x / K - 20.0, 36.0 - z / K) for x, z in pts]).buffer(0)
    cut_s = box(LON0 - 3, FREEZE_S, LON1 + 3, FREEZE_LAT)                 # the frozen band
    band = cut_s
    south = [(q['name'], ll(q['pts'])) for q in F['land']]
    north = [(q['name'], ll(q['pts']).difference(band)) for q in out if q['name'] != 'Pack ice']
    # whole polygons of the old land that lie inside the band are kept exactly; only those crossing its edges are cut
    keep, joins = [], []
    for nm, g in south:
        if g.bounds[3] < FREEZE_LAT and g.bounds[1] > FREEZE_S:
            keep.append({'name': nm, 'pts': [[round((lo + 20.0) * K, 3), round(-(la - 36.0) * K, 3)] for lo, la in list(g.exterior.coords)[:-1]]})
        else:
            joins.append((nm, g.intersection(cut_s)))
    joined = unary_union([g for _, g in joins + north if not g.is_empty])
    for g in (joined.geoms if hasattr(joined, 'geoms') else [joined]):
        if not isinstance(g, Polygon) or g.area < MIN_ISLAND:
            continue
        name = None
        best = 0.0
        for nm, h in joins:
            if not h.is_empty and g.intersects(h) and h.area > best:
                name, best = nm, h.area
        if name is None:
            for nm, h in north:
                if not h.is_empty and g.intersects(h.representative_point()):
                    name = nm
                    break
        if name is None:
            c = g.representative_point()
            name = 'Islet %.2f %.2f' % (c.x, c.y)
        if g.area > 40.0:
            mainlands.add(name)
        keep.append({'name': name, 'pts': [[round((lo + 20.0) * K, 3), round(-(la - 36.0) * K, 3)] for lo, la in list(g.exterior.coords)[:-1]]})
    mainlands.update(F.get('mainlands', []))
    keep += [q for q in out if q['name'] == 'Pack ice']
    print('%.1f S to %.1f N as at Stage 1.65 (%d polygons kept whole, %d joined to the new north and south)' % (-FREEZE_S, FREEZE_LAT, len(keep) - len(joins), len(joins)))
    return keep


def main():
    if '--refresh' in sys.argv or not os.path.exists(NE_EAST):
        refresh()
    if not os.path.exists(WEST):
        json.dump(json.load(open(LAND)), open(WEST, 'w'))
        print('saved the hand-drawn coasts to', WEST)
    L = json.load(open(WEST))
    K = L['K']
    to_ll = lambda x, z: (x / K - 20.0, 36.0 - z / K)
    # the part of the map that Natural Earth draws
    east = unary_union([box(SEAM_SOUTH, LAT0 - 1, LON1 + 1, SEAM_LAT), box(SEAM_NORTH, SEAM_LAT - 0.001, LON1 + 1, LAT1 + 2),
                        box(LON0 - 2, LAT0 - 2, LON1 + 1, SEAM_AFRICA), box(LON0 - 2, SEAM_ARCTIC, LON1 + 1, LAT1 + 2),
                        box(LON0 - 2, LAT0 - 2, SEAM_WEST, LAT1 + 2)])
    frame = box(LON0 - 1, LAT0 - 1, LON1 + WRAP_PAD, LAT1 + 1)
    hand = []
    for p in L['land']:
        if p['name'] in DROP_WEST:
            continue
        g = Polygon([to_ll(x, z) for x, z in p['pts']]).buffer(0).difference(east)
        if not g.is_empty:
            hand.append((p['name'], g))
    ne = ne_land().intersection(east).intersection(frame)
    for nm, lo, la, r in EXTRA_ISLANDS:
        ne = unary_union([ne, Point(lo, la).buffer(r, 16)])
        ISLANDS[nm] = (lo, la)
    cut = unary_union([LineString(pts).buffer(w / 2, cap_style='flat') for _, pts, w in CHANNELS])
    # (Stage 1.47: cut from the hand-drawn coasts too -- the Trave to Lubeck crosses the seam)
    allland = unary_union([g for _, g in hand] + [ne]).difference(cut)
    # Stage 1.66: the pack ice -- its own polygons ("Pack ice"), lapping a little onto the land it meets so no crack of
    # water is left between, and the land's own polygons left exactly as they were (their simplified outlines, so
    # every coast and port south of the ice comes out as before)
    ice_reg = ice_wobble(unary_union([Polygon(r) for r in ICE_REGIONS])).intersection(frame)
    sea_ice = ice_reg.difference(allland)
    ice = sea_ice.buffer(0.02).intersection(ice_reg).buffer(0)
    parts = list(allland.geoms) if hasattr(allland, 'geoms') else [allland]
    green = unary_union([g for g in (allland.geoms if hasattr(allland, 'geoms') else [allland]) if g.contains(Point(-42.0, 72.0))])
    glacier = unary_union([green.buffer(-GLACIER_INSET), allland.intersection(box(LON0 - 2, GLACIER_LAT, LON1 + 2, LAT1 + 2)),
                           # (Stage 1.68) Antarctica and the islands south of 60 S; South Georgia and Heard Island under their
                           # ice caps; the Andes' southern ice fields (Patagonia's, and the Darwin range in Tierra del Fuego)
                           allland.intersection(box(LON0 - 2, LAT0 - 3, LON1 + 2, -60.0)),
                           allland.intersection(box(-38.2, -55.0, -35.5, -53.8)).buffer(-0.04),
                           allland.intersection(box(73.2, -53.3, 73.9, -52.9)),
                           allland.buffer(-0.08).intersection(Polygon([(-73.3, -48.3), (-73.0, -49.0), (-73.15, -50.0), (-73.0, -50.8),
                               (-73.3, -51.5), (-73.75, -51.25), (-73.6, -50.2), (-73.75, -49.3), (-73.55, -48.5)])),
                           allland.buffer(-0.06).intersection(Polygon([(-70.6, -54.45), (-69.9, -54.4), (-69.2, -54.5), (-68.9, -54.66),
                               (-69.6, -54.8), (-70.5, -54.72)])),
                           allland.intersection(box(53.0, 74.3, 70.0, 78.0)).buffer(-0.12)] +
                          # Stage 1.69: no green inside the pack ice -- every island in its regions (Wrangel, the New
                          # Siberian Islands, Severnaya Zemlya, the Canadian archipelago...) under snow and ice whole, and
                          # the part of a bigger island that reaches into them (Baffin's north, Svalbard's east), along
                          # the ice's own ragged edge, Greenland's ice-free fringe among them (Peary Land, the north-east:
                          # polar desert, not grass). The continents' coasts are left as they are: the ice meets them.
                          [p if ice_reg.contains(p.representative_point()) else p.intersection(ice_reg)
                           for p in parts if p.area < 400.0 and not p.equals(green) and p.intersects(ice_reg)] +
                          [green.intersection(ice_reg)]).buffer(0)
    def rings(geom):
        out_r = []
        for p in (geom.geoms if hasattr(geom, 'geoms') else [geom]):
            if not isinstance(p, Polygon) or p.area < 0.002:
                continue
            p = p.simplify(0.02, preserve_topology=True)
            out_r.append({'shell': [[round((lo + 20.0) * K, 1), round(-(la - 36.0) * K, 1)] for lo, la in list(p.exterior.coords)[:-1]],
                          'holes': [[[round((lo + 20.0) * K, 1), round(-(la - 36.0) * K, 1)] for lo, la in list(h.coords)[:-1]]
                                    for h in p.interiors if Polygon(h).area > 0.002]})
        return out_r
    ice_rings, glacier_rings = rings(ice), rings(glacier)
    print('pack ice: %.0f sq deg in %d pieces; glaciers %.0f sq deg in %d' % (ice.area, len(ice_rings), glacier.area, len(glacier_rings)))
    parts.sort(key=lambda g: -g.area)
    out = []
    names_used = {}
    mainlands = set(L.get('mainlands', []))
    for g in parts:
        if g.area < MIN_ISLAND:
            continue
        for hole in g.interiors:
            h = Polygon(hole)
            if h.area > 0.02:
                print('  (a lake or enclosed sea left out: %.3f sq deg near %.2f, %.2f)' % (h.area, h.centroid.x, h.centroid.y))
        g = Polygon(g.exterior).simplify(SIMPLIFY, preserve_topology=True)
        name = None
        for nm, hg in hand:
            if g.intersects(hg.representative_point()) and (name is None or hg.area > names_used.get(name, 0)):
                name = nm
                names_used[nm] = hg.area
        if name is None:
            for nm, (lo, la) in ISLANDS.items():
                if g.contains(Point(lo, la)):
                    name = nm
                    break
        if name is None:
            c = g.representative_point()
            name = 'Islet %.2f %.2f' % (c.x, c.y)
        if g.area > 40.0 or name in FORCE_MAINLAND:
            mainlands.add(name)
        pts = [[round((lo + 20.0) * K, 3), round(-(la - 36.0) * K, 3)] for lo, la in list(g.exterior.coords)[:-1]]
        out.append({'name': name, 'pts': pts})
    for g in (ice.geoms if hasattr(ice, 'geoms') else [ice]):
        if g.area < MIN_ISLAND:
            continue
        g = Polygon(g.exterior).simplify(SIMPLIFY, preserve_topology=True)
        mainlands.add('Pack ice')
        out.append({'name': 'Pack ice', 'pts': [[round((lo + 20.0) * K, 3), round(-(la - 36.0) * K, 3)] for lo, la in list(g.exterior.coords)[:-1]]})
    if os.path.exists(FROZEN_SOUTH):
        out = freeze_south(out, mainlands, K)
    # Stage 1.69: the great lakes (lakes.json, from lakes.py): water inside the land, kept apart from the land's own
    # polygons so no coast or port moves; build_terrain.py cuts them out of the land
    lakes = []
    if os.path.exists(os.path.join(HERE, 'lakes.json')):
        for lk in json.load(open(os.path.join(HERE, 'lakes.json')))['lakes']:
            g = Polygon(lk['pts']).buffer(0).simplify(SIMPLIFY, preserve_topology=True)
            if g.bounds[0] < LON0: g = translate(g, 360.0)
            if g.is_empty or not isinstance(g, Polygon): continue
            lakes.append({'name': lk['name'], 'pts': [[round((lo + 20.0) * K, 3), round(-(la - 36.0) * K, 3)] for lo, la in list(g.exterior.coords)[:-1]]})
        print('lakes: %d' % len(lakes))
        for lk in json.load(open(os.path.join(HERE, 'lakes.json')))['lakes']:
            g = Polygon(lk['pts']).buffer(0)
            if g.bounds[0] < LON0: g = translate(g, 360.0)
            wet = g.difference(allland).area
            if wet > 0.01 * g.area: print('  (lake %s: %.0f%% of it outside the land)' % (lk['name'], 100 * wet / g.area))
    L2 = {'K': K, 'bounds': {'x0': round((LON0 + 20.0) * K), 'x1': round((LON1 + 20.0) * K), 'z0': round(-(LAT1 - 36.0) * K), 'z1': round(-(LAT0 - 36.0) * K)},
          'land': out, 'mainlands': sorted(mainlands), 'ice': ice_rings, 'glacier': glacier_rings, 'lakes': lakes,
          'channels': [{'name': nm, 'pts': [[round((lo + 20.0) * K, 3), round(-(la - 36.0) * K, 3)] for lo, la in pts], 'width': w * K}
                       for nm, pts, w in CHANNELS]}
    json.dump(L2, open(LAND, 'w'))
    n = sum(len(p['pts']) for p in out)
    print('land.json: %d polygons, %d points; bounds lon %.0f..%.0f' % (len(out), n, LON0, LON1))
    big = [(p['name'], len(p['pts'])) for p in out[:12]]
    print('  largest:', big)


if __name__ == '__main__':
    main()
