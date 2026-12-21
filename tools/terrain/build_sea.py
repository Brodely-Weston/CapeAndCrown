"""
Cape & Crown — the sea map (Stage 1.33): which way the waves run, how big they can get, and the ocean currents.
Reads godot/data/terrain_c.dat (the coarse terrain grid: heights, coast distance) and writes godot/data/sea.dat + sea.json.
Stage 1.44: one cell per coarse terrain point (120 m), and sea.dat / sea_tex.dat in 20 MB parts (tools/terrain/parts.py).

    python tools/terrain/build_sea.py

Per cell (CELL world units), five float32 values:
    swell_x, swell_z   the direction the dominant waves travel (unit vector; x = east, z = south)
    exposure           0..~1.3: how big the sea can get here. From the fetch, the stretch of open water the waves
                       have run across before arriving, measured back up-wave, plus a boost where they run
                       against a strong current (waves steepen, as in the Strait of Gibraltar)
    current_x, _z      the surface current, in world units per second (the HUD's knots are half that)

Wave directions follow the prevailing seas of the region: the Atlantic swell rolling in from the west-north-west
onto Iberia, France and the British Isles; the north-westerly swell running down into the North Sea; the Canary
trade-wind seas from the north-east; the Mediterranean's own seas from the north-west (mistral and westerlies).
Near the coast the waves turn toward the shore, as real swell refracts over the shallows.

The currents are the main ones of the region, given as streams along a course with a speed and a width (knots and
degrees): the Portugal and Canary Currents running south, the Azores current feeding the Gulf of Cadiz, the
Atlantic inflow through the Strait of Gibraltar and the Algerian Current along the Barbary coast, the Northern
(Liguro-Provencal) Current running south-west round the Gulf of Lion, the North Atlantic Drift along the shelf
edge to Norway, the Norwegian coastal current, the anticlockwise North Sea circulation and the net set up the
English Channel. Tides are left out.

The Mediterranean east (Stage 1.32): the Aegean's seas run south before the meltemi, the Adriatic's north-west before
the sirocco, the Black Sea's south-west before the north-easterlies. Currents: the Atlantic water running on past
Sicily along the Libyan and Egyptian coast, north up the Levant and west along Anatolia (the Levantine basin's
anticlockwise round); the anticlockwise Tyrrhenian and Adriatic circulations; the outflow of the Black Sea through
the Bosporus and the Dardanelles into the Aegean; and the Black Sea's anticlockwise Rim Current.
"""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from parts import write_parts

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
META = json.load(open(os.path.join(ROOT, "godot/data/terrain.json")))
W0, H0, C0, X0, Z0 = META["width"], META["height"], META["cell"], META["x0"], META["z0"]
# Stage 1.34: the coarse terrain grid has a point every 60 m -- exactly the cells sampled here
_raw = b"".join(open(os.path.join(ROOT, "godot/data", f), "rb").read() for f in META.get("coarse_files", ["terrain_c.dat"]))
T = np.frombuffer(_raw, "<f2").reshape(META["coarse_height"], META["coarse_width"], 2).astype(np.float32)
CS = META.get("coarse", 4)
DEG = 1500.0                 # Stage 1.44 (was 750): must match godot/scripts/world.gd DEG
SC = DEG / 750.0             # distances measured in metres (the fetch) grow with the map, so the seas keep their character
CELL = C0 * CS               # one sea cell per coarse terrain point
STEP = 1
H, W = (H0 + CS - 1) // CS, (W0 + CS - 1) // CS


def geo(lon, lat):
    return np.array([(lon + 20.0) * DEG, -(lat - 36.0) * DEG])


# coarse land mask and coast distance (positive inland)
hgt = T[::STEP, ::STEP, 0][:H, :W]
cst = T[::STEP, ::STEP, 1][:H, :W]
land = hgt > 0.0
jj, ii = np.mgrid[0:H, 0:W]
GX = X0 + ii * CELL
GZ = Z0 + jj * CELL
LON = GX / DEG - 20.0
LAT = 36.0 - GZ / DEG


def unit(a, b):
    v = np.array([a, b], float)
    return v / np.linalg.norm(v)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ---- prevailing wave directions, blended between regions
ATL = unit(0.92, 0.40)      # Atlantic swell from the WNW
NSEA = unit(0.30, 0.95)     # North Sea: from the NNW
MED = unit(0.72, 0.69)      # Mediterranean: mistral and westerlies, from the NW
TRADE = unit(-0.30, 0.95)   # off Morocco and the Canaries: trade seas from the NE turning the swell south
w_nsea = smooth(-3.5, -1.0, LON) * smooth(50.5, 52.5, LAT)
w_med = smooth(-6.2, -5.0, LON) * smooth(44.5, 43.0, LAT)
w_trade = smooth(34.0, 31.0, LAT) * smooth(-4.0, -7.0, LON)
w_atl = np.clip(1.0 - w_nsea - w_med - w_trade, 0.0, 1.0)
AEG = unit(-0.12, 1.0)      # Aegean: the meltemi from the north
ADR = unit(-0.62, -0.78)    # Adriatic: the sirocco from the south-east, up the sea's length
BLK = unit(-0.7, 0.7)       # Black Sea: north-easterlies
w_aeg = smooth(21.8, 22.8, LON) * smooth(29.2, 28.2, LON) * smooth(34.8, 35.8, LAT) * smooth(41.3, 40.6, LAT)
w_adr = smooth(12.0, 13.0, LON) * smooth(20.0, 19.2, LON) * smooth(40.6, 41.5, LAT) * smooth(46.0, 45.4, LAT)
w_blk = smooth(27.4, 28.4, LON) * smooth(40.9, 41.4, LAT)
# Africa (Stage 1.34): the long south-westerly swell of the South Atlantic (up the coast past the Cape and into the
# Gulf of Guinea), the south-east trade swell of the Indian Ocean, the monsoon seas north of it and the Red Sea's
# northerlies
SATL = unit(0.45, -0.89)    # from the SSW
GUI = unit(0.62, -0.78)     # Gulf of Guinea: from the SW
SIND = unit(-0.62, -0.78)   # south Indian Ocean: from the SE
MONS = unit(-0.55, -0.83)   # Arabian Sea and the Swahili coast: the south-west monsoon's long swell, from the S-SE
RED = unit(0.32, 0.95)      # Red Sea: from the NNW
w_satl = smooth(1.0, -3.0, LAT) * smooth(24.0, 20.0, LON)
w_gui = smooth(8.0, 5.0, LAT) * smooth(-1.0, 3.0, LAT) * smooth(-11.0, -7.0, LON) * smooth(14.0, 11.0, LON)
w_sind = smooth(-9.0, -13.0, LAT) * smooth(24.0, 28.0, LON)
w_mons = smooth(-13.0, -9.0, LAT) * smooth(26.0, 23.0, LAT) * smooth(37.5, 39.5, LON) * (1.0 - smooth(12.5, 13.5, LAT) * smooth(43.8, 43.0, LON))
w_red = smooth(32.0, 33.0, LON) * smooth(43.8, 43.0, LON) * smooth(12.5, 13.5, LAT) * smooth(30.5, 29.5, LAT)
# the Indian Ocean (Stage 1.36): the south-west monsoon's swell running up onto India's west coast and into the Bay of
# Bengal, and the shamal's short sea down the Persian Gulf
INDW = unit(0.6, -0.8)      # Arabian Sea east of Socotra: from the SW
BENG = unit(0.35, -0.94)    # Bay of Bengal: from the SSW
GULF = unit(0.7, 0.71)      # Persian Gulf: from the NW
w_gulf = smooth(47.5, 48.5, LON) * smooth(56.8, 56.0, LON) * smooth(23.8, 24.5, LAT) * smooth(31.0, 30.3, LAT)
w_beng = smooth(78.0, 80.5, LON) * smooth(4.0, 7.0, LAT)
w_indw = smooth(55.0, 60.0, LON) * smooth(-6.0, -2.0, LAT) * (1.0 - w_beng) * (1.0 - w_gulf)
w_mons = w_mons * (1.0 - smooth(55.0, 60.0, LON) * smooth(-6.0, -2.0, LAT)) * (1.0 - w_gulf)
w_af = np.clip(w_satl + w_gui + w_sind + w_mons + w_red + w_gulf + w_beng + w_indw, 0.0, 1.0)
w_east = np.clip(w_aeg + w_adr + w_blk, 0.0, 1.0)
keep = (1.0 - w_east) * (1.0 - w_af)
dx = (w_atl * ATL[0] + w_nsea * NSEA[0] + w_med * MED[0] + w_trade * TRADE[0]) * keep + w_aeg * AEG[0] + w_adr * ADR[0] + w_blk * BLK[0]
dz = (w_atl * ATL[1] + w_nsea * NSEA[1] + w_med * MED[1] + w_trade * TRADE[1]) * keep + w_aeg * AEG[1] + w_adr * ADR[1] + w_blk * BLK[1]
for wgt, v in ((w_satl, SATL), (w_gui, GUI), (w_sind, SIND), (w_mons, MONS), (w_red, RED), (w_gulf, GULF), (w_beng, BENG), (w_indw, INDW)):
    dx = dx + wgt * v[0]
    dz = dz + wgt * v[1]
n = np.hypot(dx, dz) + 1e-9
dx, dz = dx / n, dz / n

# refraction: within ~450 m of the coast the waves swing round to come in square to the shore
gz, gx = np.gradient(cst)
gn = np.hypot(gx, gz) + 1e-9
shx, shz = gx / gn, gz / gn                     # pointing inland (toward the shore)
dsea = -cst                                     # distance offshore
k = np.clip(1.0 - dsea / 450.0, 0.0, 1.0) ** 1.5 * 0.75
k *= (dx * shx + dz * shz > -0.2)               # only where the waves are heading shoreward at all
dx, dz = dx + (shx - dx) * k, dz + (shz - dz) * k
n = np.hypot(dx, dz) + 1e-9
dx, dz = dx / n, dz / n

# ---- fetch: open water measured back up-wave from each cell, out to 6 degrees (beyond the map W, S and N is ocean)
MAXF = 6.0 * DEG
fetch = np.zeros((H, W))
alive = ~land
px, pz = GX.copy(), GZ.copy()
for s in range(1, int(MAXF / CELL) + 1):
    px -= dx * CELL
    pz -= dz * CELL
    ci = np.floor((px - X0) / CELL).astype(int)
    cj = np.floor((pz - Z0) / CELL).astype(int)
    inside = (ci >= 0) & (ci < W) & (cj >= 0) & (cj < H)
    hit = np.zeros_like(alive)
    hit[inside] = land[cj[inside], ci[inside]]
    hit |= (ci >= W)                            # east of the map: the continent
    fetch = np.where(alive, fetch + CELL, fetch)
    alive &= ~hit
fetch = np.where(land, 0.0, fetch)
exposure = 1.0 - np.exp(-fetch / (1900.0 * SC))
exposure = np.maximum(exposure, 0.08)


# ---- currents
STREAMS = [   # [(lon, lat), ...], knots, half-width (deg)
    ([(-10.6, 44.5), (-10.1, 41.0), (-9.9, 38.0), (-9.6, 36.6)], 0.4, 1.1),                         # Portugal Current
    ([(-10.2, 35.8), (-11.0, 33.0), (-13.4, 30.2), (-16.4, 27.8), (-19.5, 26.3)], 0.6, 1.5),        # Canary Current
    ([(-14.5, 35.2), (-10.5, 35.9), (-7.5, 36.3), (-6.3, 36.0)], 0.4, 0.9),                         # Azores Current into the Gulf of Cadiz
    ([(-6.6, 35.95), (-5.6, 35.95), (-4.6, 36.1)], 1.7, 0.22),                                      # Atlantic inflow, Strait of Gibraltar
    ([(-4.6, 36.1), (-2.6, 36.3), (-1.0, 35.95), (1.5, 36.6), (5.0, 37.0), (9.5, 37.5)], 0.8, 0.4),  # Algerian Current
    ([(9.5, 44.0), (7.2, 43.4), (4.6, 43.1), (3.3, 42.4), (1.2, 41.0), (0.4, 39.6)], 0.45, 0.4),      # Northern Current
    ([(-12.5, 47.0), (-11.8, 51.0), (-10.6, 54.6), (-8.4, 57.1), (-5.0, 59.6), (0.0, 61.2), (4.5, 62.6)], 0.5, 1.4),  # North Atlantic Drift
    ([(8.6, 57.8), (6.2, 58.0), (5.0, 59.4), (4.7, 61.4), (5.6, 63.2), (8.6, 64.6), (11.6, 66.5), (13.8, 68.4),
      (17.0, 69.9), (21.0, 70.7), (25.6, 71.4)], 0.75, 0.45),                                     # Norwegian coastal current (Stage 1.47: on round to the North Cape)
    ([(-6.0, 61.6), (-1.0, 63.4), (4.0, 65.6), (9.0, 67.8), (14.0, 70.0), (19.0, 71.6)], 0.4, 1.3),  # the Norwegian Atlantic Current, offshore
    ([(26.5, 71.6), (31.0, 71.4), (36.0, 70.6), (41.5, 70.2), (47.0, 70.4)], 0.35, 0.9),        # the North Cape Current, east into the Barents Sea
    ([(39.8, 67.6), (39.0, 66.6), (37.5, 66.1), (35.5, 66.4), (34.6, 66.7)], 0.25, 0.25),       # out of the White Sea along Kola's Tersky coast
    ([(-21.0, 69.6), (-23.5, 68.0), (-25.5, 66.6)], 0.6, 0.8),                                  # the East Greenland Current, south past Iceland's north-west
    ([(-14.0, 63.2), (-18.5, 63.2), (-22.5, 63.7), (-24.3, 65.0), (-23.0, 66.4), (-18.0, 66.6), (-14.2, 65.6)], 0.25, 0.35),  # the Irminger round Iceland, clockwise
    ([(12.0, 54.6), (14.0, 55.0), (16.0, 55.6), (19.0, 56.6), (21.0, 58.0), (22.0, 59.3)], 0.15, 0.6),  # the Baltic's slow drift, north and east
    # Stage 1.50: the Pacific -- the South Equatorial Current running west under the trades, the East Australian Current
    # down the coast toward Tasmania, the North Equatorial Current past Hawai'i to the Marianas and the Equatorial
    # Countercurrent running east near 6 N past Pohnpei and Kosrae
    # (Stage 1.51: the map wraps at 165 W -- a stream across the seam is given in two pieces, each running a little past it)
    ([(-149.0, -14.0), (-160.0, -15.0), (-166.0, -15.3)], 0.5, 3.0),                                                  # South Equatorial
    ([(194.0, -15.3), (190.0, -15.5), (180.0, -16.0), (170.0, -15.5), (160.0, -13.0)], 0.5, 3.0),
    ([(153.8, -26.0), (154.0, -30.0), (152.6, -34.0), (151.0, -37.5), (149.5, -41.0)], 0.9, 1.0),                    # East Australian
    ([(-149.0, 15.0), (-160.0, 15.5), (-166.0, 15.2)], 0.5, 3.0),                                                     # North Equatorial
    ([(194.0, 15.2), (185.0, 14.5), (170.0, 13.5), (155.0, 13.5), (146.5, 13.0), (135.0, 13.5)], 0.5, 3.0),
    ([(130.0, 6.0), (145.0, 6.5), (160.0, 6.5), (175.0, 6.0), (190.0, 6.0)], 0.4, 1.6),                               # Equatorial Countercurrent
    # Stage 1.52: the Americas' Pacific side -- the Humboldt current running north up Chile and Peru and out west past
    # the Galapagos; the California current running south down the coast from Cape Flattery
    ([(-75.5, -45.0), (-74.0, -36.0), (-72.5, -28.0), (-71.8, -20.0), (-77.0, -12.0), (-81.5, -6.0), (-85.0, -2.0), (-92.0, -1.0)], 0.6, 1.8),  # Humboldt
    ([(-126.0, 49.0), (-125.5, 44.0), (-124.0, 39.0), (-121.5, 35.0), (-118.5, 31.0), (-115.5, 26.0)], 0.4, 1.4),                   # California
    # Stage 1.53: the Atlantic's North Equatorial Current into the Caribbean, the Caribbean Current running west to
    # Yucatan, the Antilles Current outside the islands, and the Florida Current out through the Straits
    ([(-20.0, 15.0), (-35.0, 14.5), (-50.0, 14.0), (-58.0, 13.5)], 0.4, 3.0),                                         # North Equatorial (Atlantic)
    ([(-60.0, 13.8), (-66.0, 14.2), (-72.0, 14.6), (-78.0, 15.5), (-83.0, 17.5), (-86.0, 20.5)], 0.6, 2.0),          # Caribbean Current
    ([(-60.0, 18.5), (-66.0, 20.5), (-72.0, 23.5), (-77.0, 26.5)], 0.25, 1.5),                                         # Antilles Current
    ([(-86.5, 23.5), (-83.0, 24.0), (-80.0, 24.5), (-79.7, 26.0), (-79.8, 28.5), (-80.0, 31.0)], 1.5, 0.6),            # Florida Current
    # Stage 1.56: the Yucatan Current north through the channel and the Gulf's Loop Current, round to the Straits
    ([(-86.2, 19.5), (-86.3, 21.0), (-86.0, 22.5)], 1.4, 0.7),                                                       # Yucatan Current
    ([(-86.0, 23.0), (-87.0, 25.0), (-87.5, 26.5), (-86.0, 27.2), (-84.5, 26.0), (-84.0, 24.5), (-83.5, 23.8)], 0.7, 1.2),  # Loop Current
    ([(-94.5, 21.0), (-96.5, 21.5), (-97.0, 23.5), (-96.8, 26.0)], 0.25, 1.0),                                        # western Gulf, north along Mexico
    # Stage 1.57: the South Equatorial Current reaching Brazil and splitting at Cape Sao Roque -- the North Brazil
    # (Guiana) Current north-west to the Pearl Coast, the Brazil Current south down the coast; the Caribbean coast's
    # westward set
    ([(-26.0, -4.0), (-30.0, -5.0), (-33.5, -5.8)], 0.5, 2.0),                                                       # South Equatorial, to Brazil
    ([(-34.5, -5.0), (-38.0, -2.5), (-44.0, -0.8), (-50.0, 2.5), (-55.0, 6.0), (-58.5, 8.0), (-61.0, 10.0)], 0.8, 1.4),  # North Brazil Current
    ([(-35.0, -7.5), (-37.0, -12.0), (-39.0, -17.0), (-41.0, -22.5), (-46.0, -25.0), (-48.0, -29.0)], 0.4, 1.4),       # Brazil Current
    ([(-63.0, 11.5), (-68.0, 12.0), (-72.0, 12.5), (-76.0, 11.5)], 0.4, 1.5),                                        # along Tierra Firme
    # Stage 1.58: the Gulf Stream from the Florida Strait up the coast and away east past the Grand Banks; the cold
    # Labrador Current down past Newfoundland
    ([(-80.0, 31.0), (-78.0, 33.5), (-75.3, 35.4), (-72.0, 37.5), (-66.0, 39.5), (-58.0, 41.0), (-48.0, 43.0), (-40.0, 45.5)], 1.2, 1.2),  # Gulf Stream
    ([(-58.0, 54.0), (-54.5, 51.5), (-52.5, 49.0), (-52.0, 46.5), (-50.5, 44.0)], 0.5, 1.2),                           # Labrador Current
    # Stage 1.68: the West Wind Drift east round the bottom of the world, squeezed through the Drake Passage (the Cape
    # Horn current) and turning north up Patagonia as the cold Falklands current
    ([(-90.0, -57.5), (-78.0, -57.8), (-68.0, -57.6), (-60.0, -57.0), (-45.0, -56.0), (-25.0, -55.0)], 0.7, 2.0),  # Cape Horn
    ([(-64.0, -55.5), (-62.0, -52.5), (-60.5, -49.0), (-59.0, -45.0), (-57.5, -41.0)], 0.5, 1.4),                  # Falklands
    ([(-75.5, -54.5), (-76.5, -50.0), (-76.0, -46.0)], 0.3, 1.4),                                                    # (Humboldt's head)
    ([(-2.2, 59.6), (-1.6, 57.6), (-0.4, 54.6), (1.6, 53.0), (3.6, 52.5), (5.2, 53.6), (7.6, 54.1), (8.1, 55.6), (8.6, 57.4)], 0.3, 0.55),  # North Sea
    ([(-5.6, 49.5), (-2.0, 50.1), (1.0, 50.6), (2.2, 51.2)], 0.25, 0.4),                             # English Channel
    ([(-5.4, 51.8), (-5.0, 53.9), (-5.5, 55.6)], 0.2, 0.35),                                         # Irish Sea
    # the Mediterranean east (Stage 1.32)
    ([(9.5, 37.5), (11.5, 37.3), (13.5, 36.4), (15.0, 34.6), (19.0, 32.9), (22.0, 33.0), (25.5, 32.2),
      (29.0, 31.6), (32.0, 31.7), (34.2, 32.2)], 0.45, 0.7),                                            # Atlantic water along Libya and Egypt
    ([(34.2, 32.2), (34.85, 33.5), (35.5, 34.8), (35.6, 36.0), (34.4, 36.4), (32.0, 36.4), (29.5, 36.2), (27.8, 36.6)], 0.4, 0.45),  # up the Levant, west along Anatolia
    ([(15.5, 38.4), (14.6, 40.0), (12.6, 41.4), (10.9, 42.6), (9.8, 43.8)], 0.3, 0.45),                 # Tyrrhenian, north along Italy
    ([(19.4, 40.0), (18.8, 41.8), (16.5, 43.2), (14.3, 44.6), (13.1, 45.4)], 0.35, 0.35),               # Adriatic, up the Dalmatian side
    ([(12.6, 45.0), (13.6, 43.6), (15.5, 42.1), (17.3, 41.0), (18.6, 40.0)], 0.35, 0.3),                 # ...and down the Italian side
    ([(29.12, 41.22), (29.05, 41.1), (29.0, 41.0)], 1.6, 0.05),                                          # Bosporus: the Black Sea flowing out
    ([(26.7, 40.42), (26.45, 40.22), (26.2, 40.04)], 1.4, 0.06),                                         # Dardanelles
    ([(26.1, 40.0), (25.4, 39.8), (24.3, 39.4), (23.6, 38.9), (24.2, 38.0)], 0.35, 0.4),                 # ...and on down the western Aegean
    ([(29.6, 41.3), (31.5, 41.35), (33.5, 42.0), (35.2, 42.15), (37.0, 41.25), (39.7, 41.15), (41.4, 41.7), (41.4, 42.6),
      (40.3, 43.6), (38.3, 44.5), (36.7, 44.95), (35.0, 44.45), (33.6, 44.5), (32.6, 45.4), (31.0, 46.0), (30.3, 45.1),
      (29.4, 43.9), (28.8, 42.7), (29.2, 41.55)], 0.5, 0.35),                                             # Black Sea Rim Current
    # Africa (Stage 1.34)
    ([(-19.5, 26.3), (-18.2, 21.0), (-18.0, 16.0), (-19.5, 12.0), (-23.0, 9.5)], 0.45, 1.6),            # Canary Current, south and out to the west
    ([(-14.0, 6.5), (-9.0, 4.6), (-4.0, 4.4), (1.0, 5.2), (4.5, 5.0), (7.5, 3.8)], 0.8, 1.0),            # Guinea Current, east along the Gulf
    ([(17.8, -34.6), (16.4, -30.0), (14.4, -24.0), (12.6, -18.5), (11.6, -14.0), (10.5, -10.0), (8.0, -5.0)], 0.5, 1.8),  # Benguela, up the coast
    ([(8.0, -4.5), (2.0, -2.5), (-6.0, -2.0), (-15.0, -3.0), (-26.0, -4.0)], 0.5, 1.6),                  # South Equatorial, away west
    ([(51.0, -14.0), (46.0, -12.2), (42.0, -11.3)], 0.45, 1.2),                                          # Indian South Equatorial, onto the coast
    ([(41.2, -11.5), (40.3, -14.0), (39.2, -17.0), (36.6, -20.5), (35.6, -23.5), (34.0, -26.0)], 0.6, 0.9),  # down the Mozambique Channel
    ([(34.0, -26.0), (32.6, -29.0), (30.5, -31.3), (28.0, -33.2), (25.5, -34.5), (22.0, -35.4), (18.5, -36.2)], 1.8, 0.65),  # the Agulhas
    ([(41.0, -11.0), (40.5, -8.0), (39.9, -5.0), (40.6, -2.6), (42.6, -0.6), (45.5, 1.8), (48.6, 5.5), (51.6, 10.0)], 0.8, 0.8),  # East African Coastal and Somali Current, north
    # East Asia (Stage 1.46)
    ([(121.8, 21.0), (122.2, 23.5), (123.2, 25.3), (126.0, 27.5), (128.5, 29.6), (131.0, 31.2), (134.0, 32.8), (137.5, 33.8),
      (140.5, 35.5), (143.5, 36.8)], 2.4, 0.9),                                                         # the Kuroshio, up Taiwan, past Ryukyu, along Japan
    ([(128.5, 33.3), (129.6, 34.6), (131.0, 35.8), (133.5, 37.0), (136.5, 38.5), (139.0, 40.5), (140.5, 42.0)], 0.8, 0.6),  # the Tsushima Current into the Sea of Japan
    ([(121.5, 30.6), (121.0, 29.0), (120.2, 27.0), (119.2, 25.2), (117.5, 23.4), (115.0, 22.3)], 0.5, 0.45),  # the China Coastal Current, south
]
cur_x = np.zeros((H, W))
cur_z = np.zeros((H, W))
for pts, kn, width in STREAMS:
    P = [geo(*q) for q in pts]
    best_d = np.full((H, W), 1e12)
    best_dx = np.zeros((H, W))
    best_dz = np.zeros((H, W))
    for a, b in zip(P[:-1], P[1:]):
        d = b - a
        L2 = float(d @ d)
        t = np.clip(((GX - a[0]) * d[0] + (GZ - a[1]) * d[1]) / L2, 0, 1)
        dist = np.hypot(GX - (a[0] + t * d[0]), GZ - (a[1] + t * d[1]))
        sel = dist < best_d
        best_d = np.where(sel, dist, best_d)
        u = d / np.sqrt(L2)
        best_dx = np.where(sel, u[0], best_dx)
        best_dz = np.where(sel, u[1], best_dz)
    f = np.exp(-(best_d / (width * DEG)) ** 2) * kn * 2.0      # knots -> world units per second (HUD: kn = u/s * 0.5)
    cur_x += best_dx * f
    cur_z += best_dz * f
# no current on land; it slackens right at the shore
slack = np.clip(0.35 + dsea / 120.0, 0.0, 1.0) * (~land)
cur_x *= slack
cur_z *= slack

# waves running against a strong current steepen (and grow)
cs = np.hypot(cur_x, cur_z)
oppose = np.clip(-(dx * cur_x + dz * cur_z) / (cs + 1e-9), 0.0, 1.0) * np.clip(cs / 2.5, 0.0, 1.0)
exposure = exposure * (1.0 + 0.35 * oppose)
exposure = np.where(land, 0.0, exposure)

# the files (Stage 1.34: float16, and the shader's texture in a file of its own, so neither passes 25 MB): sea.dat has
# the five channels one after another (the game reads each straight into an array); sea_tex.dat the wave channels
# interleaved as RGBA for the ocean shader's texture
planar = np.stack([dx, dz, exposure, cur_x, cur_z], 0).astype("<f2")
rgba = np.stack([dx, dz, exposure, np.zeros_like(dx)], -1).astype("<f2")
sea_files = write_parts(os.path.join(ROOT, "godot/data"), "sea.dat", planar)
tex_files = write_parts(os.path.join(ROOT, "godot/data"), "sea_tex.dat", rgba)
json.dump({"width": W, "height": H, "cell": CELL, "x0": X0, "z0": Z0, "format": 2, "sea_files": sea_files, "tex_files": tex_files,
           "layout": "sea.dat: 5 planar float16 channels (swell_x, swell_z, exposure, current_x, current_z); sea_tex.dat: RGBA float16 (swell_x, swell_z, exposure, 0)"},
          open(os.path.join(ROOT, "godot/data/sea.json"), "w"), indent=1)
sea = ~land
print("sea map %dx%d (cell %.0f): exposure mean %.2f, max %.2f; current max %.2f kn" % (W, H, CELL, exposure[sea].mean(), exposure.max(), cs.max() * 0.5))
for name, lon, lat in [("off Lisbon", -10.0, 38.7), ("Lisbon roads", -9.3, 38.6), ("Biscay", -5.0, 45.5), ("Gibraltar", -5.6, 35.97),
                       ("Gulf of Lion", 4.0, 42.8), ("North Sea", 3.0, 55.0), ("Channel", -1.0, 50.2), ("Canaries", -15.5, 29.0),
                       ("Algiers", 3.0, 36.9), ("Bergen", 4.7, 60.4), ("Aegean", 25.0, 37.5), ("Adriatic", 15.5, 43.0),
                       ("off Alexandria", 29.9, 31.5), ("Bosporus", 29.06, 41.1), ("Black Sea", 34.0, 43.5), ("off Beirut", 35.3, 33.9),
                       ("off Mina", -1.4, 4.7), ("off Kongo", 11.8, -6.2), ("off the Cape", 18.5, -35.0), ("Agulhas", 27.0, -34.0),
                       ("off Calicut", 75.2, 11.3), ("off Colombo", 79.6, 6.9), ("Bay of Bengal", 88.0, 16.0), ("Persian Gulf", 51.5, 27.0),
                       ("off Muscat", 59.0, 23.8), ("Maldives", 73.0, 4.4),
                       ("Mozambique", 41.0, -15.2), ("off Mombasa", 40.0, -4.2), ("Red Sea", 37.5, 21.0), ("off Aden", 45.2, 12.5)]:
    c = geo(lon, lat)
    i = int((c[0] - X0) / CELL); j = int((c[1] - Z0) / CELL)
    if 0 <= i < W and 0 <= j < H:
        print("  %-13s exposure %.2f  waves toward %5.0f deg  current %.2f kn toward %4.0f deg %s" % (name, exposure[j, i],
              (np.degrees(np.arctan2(dx[j, i], -dz[j, i])) + 360) % 360, cs[j, i] * 0.5,
              (np.degrees(np.arctan2(cur_x[j, i], -cur_z[j, i])) + 360) % 360, "(land)" if land[j, i] else ""))
