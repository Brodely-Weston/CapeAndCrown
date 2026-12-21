"""
Cape & Crown terrain builder: coastline polygons -> tiled heightmap for Godot.

    python tools/terrain/build_terrain.py

Reads tools/terrain/land.json and tools/terrain/ports_src.json, writes (Stage 1.34, format 2):
    godot/data/terrain.json      grid metadata and the tile index
    godot/data/terrain_c.dat     the coarse grid: float16 pairs (height, coast distance) every 120 m over the whole map,
                                 row-major (z rows, x columns), (H/8 + 1) x (W/8 + 1) points; in parts (terrain_c_1.dat,
                                 ...) when it passes 20 MB, listed in terrain.json "coarse_files" (tools/terrain/parts.py)
    godot/data/terrain_tN.dat    the fine tiles: 64 x 64 cells of 15 m, float16 pairs (height, coast distance), stored
                                 only where the ground near a coast needs them (index in terrain.json "tiles": -1 =
                                 coarse); split so that no file passes 20 MB
    godot/data/route.dat         the merchants' sea-routing grid (100 m; 50 m before Stage 1.44): one byte per cell, 1 = open water (in parts
                                 like terrain_c.dat; route.json "route_files", and "offing_files" for route_offing)
    godot/data/route_offing.dat  ...and each cell's distance from land in cells (capped at OFFING_CELLS); see merchants.gd
    godot/data/route_band.dat    the runs of open cells near land that offshore routes weigh (start, length; int32)
    godot/data/route_coarse.dat  the 400 m grid long voyages are planned on (Stage 1.34; 200 m before 1.44)
    godot/data/ports.json        ports with dock (water) and town (land) positions
    godot/assets/textures/world_map.png   the minimap / chart image, one pixel per 60 m
Heights are in metres; sea level is 0.

Why tiles: beyond ~250 m offshore the sea floor is flat (-14.6 m) and beyond ~900 m inland the hills no longer depend on
the distance to the shore, so only a band along each coast needs the 15 m grid. Everywhere else the game interpolates
the 120 m grid. Where a fine tile meets a coarse one, the fine tile is blended to the coarse surface over its last 8
cells, so the two always join. The world can now grow to the whole globe without one huge raster.

SCALE stretches the whole map (coastlines and the distances between ports; land.json holds the coastlines at
scale 1, K metres per degree). Local features — hills, beaches, the landforms round each town, the towns
themselves — keep their size in metres, so a larger SCALE means more sea and coast between the same places.
"""
import json, os, math, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from parts import write_parts
import shapely
from scipy.spatial import cKDTree
from shapely.geometry import Polygon as SPoly, box as sbox

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LAND = json.load(open(os.path.join(ROOT, 'tools/terrain/land.json')))
PORTS_SRC = json.load(open(os.path.join(ROOT, 'tools/terrain/ports_src.json')))
SCALE = 5.0                       # Stage 1.19: the world 2.5x the size it was; Stage 1.44: twice that again (1500 m/deg)
K = LAND['K'] * SCALE              # metres per degree of longitude / latitude
CELL = 15.0
TILE = 64                          # fine cells per tile side
CS = 8                             # fine cells per coarse cell (Stage 1.44: 120 m, was 60 m at half the scale)
CCELL = CELL * CS
MAP_CELL = 60.0                    # world_map.png pixel (Stage 1.44: 60 m, was 30 m at half the scale)
B = LAND['bounds']
X0, Z0 = B['x0'] * SCALE, B['z0'] * SCALE
W = int(math.ceil((B['x1'] * SCALE - X0) / CELL / TILE)) * TILE
H = int(math.ceil((B['z1'] * SCALE - Z0) / CELL / TILE)) * TILE
TW, TH = W // TILE, H // TILE
CW, CH = W // CS + 1, H // CS + 1
MAX_FILE = 20_000_000
t_start = time.time()
print('map %d x %d cells (%d x %d tiles), coarse %d x %d' % (W, H, TW, TH, CW, CH))

# ---- coastline smoothing (Stage 1.29): the polygons in land.json are coarse, with straight runs several km long.
# Corners are rounded off by Chaikin corner-cutting (each cut at most CUT_MAX from the corner, so big shapes keep
# their character), and later the shore is given a gentle natural wander (see COAST_WANDER) away from the ports.
CHAIKIN = 3
CUT_MAX = 260.0
def chaikin(P):
    for _ in range(CHAIKIN):
        d = np.roll(P, -1, axis=0) - P
        L = np.hypot(d[:, 0], d[:, 1]) + 1e-9
        c = np.minimum(0.25, CUT_MAX / L)[:, None]
        Q = np.empty((len(P) * 2, 2))
        Q[0::2] = P + d * c
        Q[1::2] = P + d * (1 - c)
        P = Q
    return P

MARGIN = 2600.0
MAINLANDS = set(LAND.get('mainlands', ['Europe', 'Africa']))
polys = []                                     # [pts (n,2), bbox (x0,z0,x1,z1), name]
for poly in LAND['land']:
    P = chaikin(np.array(poly['pts'], float) * SCALE)
    sp = SPoly(P)
    if not sp.is_valid: sp = sp.buffer(0)
    polys.append((P, (P[:, 0].min(), P[:, 1].min(), P[:, 0].max(), P[:, 1].max()), poly['name'], sp))
# Stage 1.69: the great lakes (land.json "lakes"): polygons of their own, cut out of the land, their shores coasts
LAKE_START = len(polys)
for lk in LAND.get('lakes', []):
    P = chaikin(np.array(lk['pts'], float) * SCALE)
    sp = SPoly(P)
    if not sp.is_valid: sp = sp.buffer(0)
    polys.append((P, (P[:, 0].min(), P[:, 1].min(), P[:, 0].max(), P[:, 1].max()), 'Lake: ' + lk['name'], sp))
LAKES = set(range(LAKE_START, len(polys)))
# every coastline segment, bucketed on a 2 km grid so a block only looks at the segments near it
SA = np.concatenate([p[0] for p in polys]); SB = np.concatenate([np.roll(p[0], -1, axis=0) for p in polys])
POLY_SHAPES = [p[3] for p in polys]
polys = [p[:3] for p in polys]
SP = np.concatenate([np.full(len(p[0]), k) for k, p in enumerate(polys)])
# Stage 1.69: only the edges that are really shores count as coastline. Where polygons overlap -- the pack ice laps onto
# the islands it meets, so no crack is left between them -- each one's edge runs inside the other, and taken as a coast
# it put a thread of water along it (the blue scribbles through the Arctic's ice): an edge lying inside another
# polygon is no coast. A lake's edge counts only where it lies on land (inside a land polygon).
MID = (SA + SB) * 0.5
REAL = np.ones(len(SA), bool)
LAND_IDS = [k for k in range(len(polys)) if k not in LAKES]
ICE_IDS = [k for k in LAND_IDS if polys[k][2] == 'Pack ice']
def _inside_any(k, ids):
    s = np.nonzero(SP == k)[0]
    bb = polys[k][1]
    hit = np.zeros(len(s), bool)
    for j in ids:
        bj = polys[j][1]
        if j == k or bj[0] > bb[2] or bj[2] < bb[0] or bj[1] > bb[3] or bj[3] < bb[1]: continue
        shapely.prepare(POLY_SHAPES[j])
        hit |= shapely.contains_xy(POLY_SHAPES[j], MID[s, 0], MID[s, 1])
    return s, hit
for k in LAND_IDS:
    s, hit = _inside_any(k, ICE_IDS if polys[k][2] != 'Pack ice' else LAND_IDS)
    REAL[s[hit]] = False
for k in LAKES:
    s, hit = _inside_any(k, LAND_IDS)
    REAL[s[~hit]] = False
print('coastline: %d of %d edges inside other polygons, not shores' % (int((~REAL).sum()), len(SA)))
BK = 2000.0
buckets = {}
bx0 = np.floor((np.minimum(SA[:, 0], SB[:, 0]) - MARGIN) / BK).astype(int); bx1 = np.floor((np.maximum(SA[:, 0], SB[:, 0]) + MARGIN) / BK).astype(int)
bz0 = np.floor((np.minimum(SA[:, 1], SB[:, 1]) - MARGIN) / BK).astype(int); bz1 = np.floor((np.maximum(SA[:, 1], SB[:, 1]) + MARGIN) / BK).astype(int)
for s in range(len(SA)):
    for bz in range(bz0[s], bz1[s] + 1):
        for bx in range(bx0[s], bx1[s] + 1):
            buckets.setdefault((bx, bz), []).append(s)
buckets = {k: np.array(v) for k, v in buckets.items()}
# the nearest-segment search: points sampled every 4 m along every segment in a k-d tree; the nearest sample names a
# segment, and the exact distance is taken to it and its neighbours either side (Stage 1.34: brute force over every
# segment near a tile was 90% of the build time)
SL = np.hypot(*(SB - SA).T)
def _tree(use):
    SN = np.where(use, np.maximum(1, np.ceil(SL / 4.0)), 0).astype(int)
    seg_of = np.repeat(np.arange(len(SA)), SN)
    frac = (np.arange(SN.sum()) - np.repeat(np.cumsum(SN) - SN, SN) + 0.5) / np.repeat(SN, SN)
    return cKDTree(SA[seg_of] + (SB - SA)[seg_of] * frac[:, None]), seg_of
TREE, SEG_OF = _tree(REAL)
# (Stage 1.69) the sea's own shores, lakes left out: which tiles get the fine grid goes by these (a lake's shores,
# far inland and never seen from a deck, are drawn from the coarse grid)
TREE_S, SEG_OF_S = _tree(REAL & (SP < LAKE_START))
POLY_START = np.concatenate([[0], np.cumsum([len(p[0]) for p in polys])])
print('%d polygons, %d coastline segments, %d samples (%.1f s)' % (len(polys), len(SA), len(SEG_OF), time.time() - t_start))
# Stage 1.66: the Arctic's pack ice (land.json "ice": land to everything else, levelled flat a metre or two above the
# sea and drawn white) and its glaciers ("glacier": drawn white only)
def ice_shapes(key):
    out = []
    for r in LAND.get(key, []):
        sp = SPoly(np.array(r['shell'], float) * SCALE, [np.array(h, float) * SCALE for h in r['holes']])
        if not sp.is_valid: sp = sp.buffer(0)
        out.append((sp, sp.bounds))
    return out
ICE = ice_shapes('ice')
GLACIER = ice_shapes('glacier')
def in_shapes(shapes, GX, GZ):
    x0, z0, x1, z1 = GX.min(), GZ.min(), GX.max(), GZ.max()
    m = np.zeros(GX.shape, bool)
    for sp, bb in shapes:
        if bb[0] > x1 or bb[2] < x0 or bb[1] > z1 or bb[3] < z0: continue
        clip = sp.intersection(sbox(x0 - 1, z0 - 1, x1 + 1, z1 + 1))
        if clip.is_empty: continue
        m |= shapely.contains_xy(clip, GX, GZ)
    return m
print('%d pieces of pack ice, %d glaciers' % (len(ICE), len(GLACIER)))


def seg_exact(fx, fz, s):
    ax, az, bx, bz = SA[s, 0], SA[s, 1], SB[s, 0], SB[s, 1]
    dx, dz = bx - ax, bz - az; L2 = dx * dx + dz * dz + 1e-9
    t = np.clip(((fx - ax) * dx + (fz - az) * dz) / L2, 0, 1)
    return np.hypot(fx - (ax + t * dx), fz - (az + t * dz))


def coast_dist(px, pz, cap, sea_only=False):
    """Distance from each point to the nearest coastline segment of any polygon (>= cap: 1e9)."""
    tree, seg_of = (TREE_S, SEG_OF_S) if sea_only else (TREE, SEG_OF)
    fx, fz = px.ravel(), pz.ravel()
    dq, iq = tree.query(np.stack([fx, fz], 1), distance_upper_bound=cap + 4.0)
    out = np.full(fx.shape, 1e9)
    ok = np.isfinite(dq)
    if ok.any():
        s0 = seg_of[iq[ok]]; p = SP[s0]; lo, n = POLY_START[p], POLY_START[p + 1] - POLY_START[p]
        best = np.full(ok.sum(), 1e9)
        for o in (-2, -1, 0, 1, 2):
            s = lo + (s0 - lo + o) % n
            use = REAL[s] & (p < LAKE_START) if sea_only else REAL[s]
            best = np.minimum(best, np.where(use, seg_exact(fx[ok], fz[ok], s), 1e9))
        out[ok] = np.where(best < cap, best, 1e9)
    return out.reshape(px.shape)


def seg_dist(px, pz, segs):
    """Distance from each point to the nearest of `segs` (chunked so memory stays small)."""
    d = np.full(px.shape, 1e9)
    if len(segs) == 0: return d
    fx, fz = px.ravel()[:, None], pz.ravel()[:, None]
    out = d.ravel()
    for k in range(0, len(segs), 256):
        s = segs[k:k + 256]
        ax, az, bx, bz = SA[s, 0][None], SA[s, 1][None], SB[s, 0][None], SB[s, 1][None]
        dx, dz = bx - ax, bz - az; L2 = dx * dx + dz * dz + 1e-9
        t = np.clip(((fx - ax) * dx + (fz - az) * dz) / L2, 0, 1)
        out = np.minimum(out, np.hypot(fx - (ax + t * dx), fz - (az + t * dz)).min(1))
    return out.reshape(px.shape)


def segs_near(x0, z0, x1, z1):
    ids = [buckets[(bx, bz)] for bz in range(int(math.floor(z0 / BK)), int(math.floor(z1 / BK)) + 1)
           for bx in range(int(math.floor(x0 / BK)), int(math.floor(x1 / BK)) + 1) if (bx, bz) in buckets]
    return np.unique(np.concatenate(ids)) if ids else np.zeros(0, int)


def raster_inside(k, gx0, gz0, step, nx, nz):
    """Which points of a regular grid (gx0 + i*step, gz0 + j*step) lie inside polygon k (exact; the polygon is
    clipped to the block first so a continent costs no more than an islet)."""
    x1, z1 = gx0 + (nx - 1) * step, gz0 + (nz - 1) * step
    clip = POLY_SHAPES[k].intersection(sbox(gx0 - step, gz0 - step, x1 + step, z1 + step))
    if clip.is_empty: return np.zeros((nz, nx), bool)
    GX, GZ = np.meshgrid(gx0 + np.arange(nx) * step, gz0 + np.arange(nz) * step)
    return shapely.contains_xy(clip, GX, GZ)


def overlaps(bb, x0, z0, x1, z1, pad=0.0):
    return bb[0] - pad <= x1 and bb[2] + pad >= x0 and bb[1] - pad <= z1 and bb[3] + pad >= z0


# islands: their size (deepest point inland, at scale 1) shapes the volcanic profile and limits the coast wander
islands = []                                   # [poly index, dmax]
for k, (P, bb, name) in enumerate(polys):
    if name in MAINLANDS or k in LAKES: continue
    step = 20.0
    nx, nz = int((bb[2] - bb[0]) / step) + 3, int((bb[3] - bb[1]) / step) + 3
    gx, gz = np.meshgrid(bb[0] - step + np.arange(nx) * step, bb[1] - step + np.arange(nz) * step)
    ins = raster_inside(k, bb[0] - step, bb[1] - step, step, nx, nz)
    segs = np.nonzero(SP == k)[0]
    dmax = float(seg_dist(gx[ins], gz[ins], segs).max()) if ins.any() else 1.0
    islands.append((k, max(dmax, 1.0)))
print('%d islands (%.1f s)' % (len(islands), time.time() - t_start))

# ---- value-noise fbm
def vnoise(x, z, seed):
    xi, zi = np.floor(x).astype(int), np.floor(z).astype(int); fx, fz = x - xi, z - zi
    def h(a, b): return (np.sin((a * 127.1 + b * 311.7 + seed * 74.7)) * 43758.5453) % 1.0
    u, v = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
    return (h(xi, zi) * (1 - u) + h(xi + 1, zi) * u) * (1 - v) + (h(xi, zi + 1) * (1 - u) + h(xi + 1, zi + 1) * u) * v
def fbm(x, z, oct=5, seed=1):
    t, a, f, norm = 0, 1.0, 1.0, 0
    for o in range(oct): t += a * vnoise(x * f, z * f, seed + o); norm += a; a *= 0.5; f *= 2.03
    return t / norm

COAST_WANDER = (95.0, 30.0)       # metres: broad, fine (Stage 1.29)
PORT_XZ = [((p['lon'] + 20) * K, -(p['lat'] - 36) * K, p) for p in PORTS_SRC]
CHANNELS = [(np.array(ch['pts'], float) * SCALE, ch['width'] * SCALE / 2.0) for ch in LAND.get('channels', [])]
BUMPS = [(-16.64, 28.27, 85 * SCALE, 160 * 1.4), (-5.355, 36.14, 22 * SCALE, 45 * 1.3),   # Teide, the Rock of Gibraltar
         (80.75, 7.05, 180 * SCALE, 180)]                                                   # Ceylon's hill country (Stage 1.36)
# islands too big for the volcanic profile (it rose 500 m within a few hundred metres of Colombo's shore): they get the
# mainland's rolling coast and inland hills, and a BUMP for their high ground
FLAT_ISLANDS = {'Ceylon',
                # (Stage 1.43) the middling islands of the archipelago: Java's neighbours, the Visayas, the Moluccas' big ones
                'Bali', 'Lombok', 'Sumbawa', 'Flores', 'Timor', 'Halmahera', 'Seram', 'Buru', 'Panay', 'Negros', 'Cebu', 'Bohol',
                'Leyte', 'Samar', 'Mindoro', 'Palawan', 'Jolo', 'Bangka', 'Belitung', 'Madura', 'Sumba',
                # (Stage 1.46) East Asia
                'Jeju', 'Tsushima', 'Okinawa', 'Awaji', 'Sado', 'Iki', 'Goto', 'Ganghwa', 'Hainan',
                # (Stage 1.47) the low islands of the north: the White Sea's monastery island, the tundra islands, the Baltic's
                'Solovetsky', 'Kolguyev', 'Vaygach', 'Saaremaa', 'Hiiumaa', 'Gotland', 'Oland', 'Rugen',
                # (Stage 1.50) the Pacific's raised-coral islands: Tongatapu, Vava'u, the Lau group, Guam and Saipan
                'Tongatapu', "Vava'u", 'Lakeba', 'Guam', 'Saipan',
                # (Stage 1.51) the Trobriands and the Loyalty Islands
                'Kiriwina', 'Mare',
                # (Stage 1.52) the Tuamotu
                'Anaa',
                # (Stage 1.57) the Amazon's delta island, Trinidad and Santa Catarina: low or hilly, not volcanic cones;
                # and Terceira, Sao Miguel and St Helena -- a few hundred metres across at this scale, where a cone left
                # Angra's and Vila Franca's houses no ground to stand on
                'Marajo', 'Trinidad', 'Santa Catarina', 'Terceira', 'Sao Miguel', 'St Helena',
                # (Stage 1.58) North America's low islands
                'Cape Breton', 'Long Island', 'Prince Edward Island', 'Anticosti', 'Nantucket', 'Marthas Vineyard', 'Roanoke Island'}
# (Stage 1.37) ...and the low mangrove and peat islands of the Strait of Malacca's Sumatran side (Rupat, Bengkalis and
# their neighbours): no cone, just the low rolling coast. Penang, Langkawi and the Riau islands keep theirs.
FLAT_BOX = (99.8, 103.6, 0.3, 3.4)      # lon0, lon1, lat0, lat1 of an island's centre
# (Stage 1.58) ...and every island of eastern North America, the Gulf's barrier islands and the Bahamas: low ground, river
# islands (Montreal's, Orleans) and sea islands -- none of them volcanoes
FLAT_BOX_NA = (-90.0, -52.0, 24.0, 52.0)


def is_flat(name, bb):
    if name in FLAT_ISLANDS: return True
    lon = (bb[0] + bb[2]) * 0.5 / K - 20.0
    lat = 36.0 - (bb[1] + bb[3]) * 0.5 / K
    if lat > 72.0:                       # (Stage 1.66) the high Arctic's islands: worn-down ground under ice, not cones
        return True
    if lat < -47.5:                      # (Stage 1.68) Patagonia's fjord islands, the Falklands, the sub-Antarctic: the
        return True                      # mountains of a drowned range and old worn-down ground -- not volcanic cones
    if FLAT_BOX_NA[0] <= lon <= FLAT_BOX_NA[1] and FLAT_BOX_NA[2] <= lat <= FLAT_BOX_NA[3]:
        return True
    return FLAT_BOX[0] <= lon <= FLAT_BOX[1] and FLAT_BOX[2] <= lat <= FLAT_BOX[3] and name not in ('Sumatra', 'Penang', 'Langkawi')


def field(gx0, gz0, step, nx, nz):
    """Signed coast distance, height and clipped coast distance on the regular grid gx0 + i*step, gz0 + j*step."""
    GX, GZ = np.meshgrid(gx0 + np.arange(nx) * step, gz0 + np.arange(nz) * step)
    x0, z0, x1, z1 = gx0, gz0, gx0 + (nx - 1) * step, gz0 + (nz - 1) * step
    # signed distance to the coastlines (positive inland), capped at 4 km
    dist = np.minimum(coast_dist(GX, GZ, MARGIN), 4000.0)
    inside = np.zeros(GX.shape, bool)
    lake = np.zeros(GX.shape, bool)
    for k, (P, bb, name) in enumerate(polys):
        if overlaps(bb, x0, z0, x1, z1):
            if k in LAKES: lake |= raster_inside(k, gx0, gz0, step, nx, nz)
            else: inside |= raster_inside(k, gx0, gz0, step, nx, nz)
    inside &= ~lake
    sd = np.where(inside, dist, -dist)
    # coastline wander (Stage 1.29): long, gentle bays and headlands plus a finer ripple, so no shore runs dead
    # straight. Faded out round every port and scaled down on small islands; the narrow straits (land.json
    # "channels", Stage 1.32) are kept clear of it and carved to their full width afterwards.
    wander = (fbm(GX / 1150, GZ / 1150, 3, 41) - 0.5) * 2 * COAST_WANDER[0] + (fbm(GX / 360, GZ / 360, 3, 57) - 0.5) * 2 * COAST_WANDER[1]
    keep = np.ones(GX.shape)
    for cx, cz, p in PORT_XZ:
        if cx + 1700 < x0 or cx - 1700 > x1 or cz + 1700 < z0 or cz - 1700 > z1: continue
        dd = np.hypot(GX - cx, GZ - cz)
        u = np.clip((dd - 650) / 900, 0, 1); keep = np.minimum(keep, u * u * (3 - 2 * u))
    for k, dmax in islands:
        bb = polys[k][1]
        if overlaps(bb, x0, z0, x1, z1, MARGIN):
            m = (GX >= bb[0] - MARGIN) & (GX <= bb[2] + MARGIN) & (GZ >= bb[1] - MARGIN) & (GZ <= bb[3] + MARGIN)
            keep = np.where(m, np.minimum(keep, np.clip(dmax / 700.0, 0.15, 1.0)), keep)
    chan_d = np.full(GX.shape, 1e9)
    for P, half in CHANNELS:
        if P[:, 0].min() - 900 > x1 or P[:, 0].max() + 900 < x0 or P[:, 1].min() - 900 > z1 or P[:, 1].max() + 900 < z0: continue
        d = np.full(GX.shape, 1e9)
        for a, b in zip(P[:-1], P[1:]):
            dx_, dz_ = b - a; L2 = dx_ * dx_ + dz_ * dz_ + 1e-9
            t = np.clip(((GX - a[0]) * dx_ + (GZ - a[1]) * dz_) / L2, 0, 1)
            d = np.minimum(d, np.hypot(GX - (a[0] + t * dx_), GZ - (a[1] + t * dz_)))
        chan_d = np.minimum(chan_d, d - half)
    u = np.clip(chan_d / 500.0, 0, 1)
    keep = np.minimum(keep, u * u * (3 - 2 * u))
    sd = np.minimum(sd + wander * keep, chan_d)

    n1 = fbm(GX / 650, GZ / 650, 5, 3)          # mountains
    n2 = fbm(GX / 140, GZ / 140, 3, 11)         # local relief
    n3 = fbm(GX / 300, GZ / 300, 3, 21)         # beach width variety
    beach = 10 + 16 * n3
    land = sd >= 0
    s = np.maximum(sd, 0.0)
    hgt = -0.6 + np.clip(s / beach, 0, 1) * 2.4                                   # sandy shore up to ~1.8 m
    hgt += np.clip((s - beach) / 180, 0, 1) ** 1.3 * (10 + 26 * n2)              # rolling hills
    mtn = np.clip((s - 150) / 700, 0, 1) ** 1.5 * (np.maximum(0, n1 - 0.35) * 380)   # inland mountains
    for k, dmax in islands:                     # (Stage 1.36) mostly lowland on the big flat islands; see BUMPS
        P, bb, name = polys[k]
        if is_flat(name, bb) and overlaps(bb, x0, z0, x1, z1):
            mtn = np.where(raster_inside(k, gx0, gz0, step, nx, nz), mtn * 0.2, mtn)
    hgt += mtn
    hgt = np.where(land, hgt, np.maximum(-14.0, sd * 0.06) - 0.6)
    # islands: volcanic profile so small islands still rise well above the sea (height from the island's size at
    # scale 1, so a bigger map doesn't make them proportionally taller)
    for k, dmax in islands:
        P, bb, name = polys[k]
        if is_flat(name, bb): continue
        if not overlaps(bb, x0, z0, x1, z1): continue
        ins = raster_inside(k, gx0, gz0, step, nx, nz)
        if not ins.any(): continue
        d = np.zeros(GX.shape)
        d[ins] = seg_dist(GX[ins], GZ[ins], np.nonzero(SP == k)[0])
        hgt += (40 + 1.2 * dmax / SCALE * 1.4) * (d / dmax) ** 1.1 * (0.75 + 0.5 * n2)
    for lon, lat, r, peak in BUMPS:
        cx, cz = (lon + 20) * K, -(lat - 36) * K
        if cx + r < x0 or cx - r > x1 or cz + r < z0 or cz - r > z1: continue
        kk = np.clip(1 - np.hypot(GX - cx, GZ - cz) / r, 0, 1)
        hgt += np.where(land, peak * kk ** 1.6, 0)
    # local landforms around towns, where the real ground differs from the generic rolling coast (ports_src "terrain"):
    #   ramp  — lower the ground to a gentle rise from the shore;  scale — soften the hills;  steep — raise a steep
    #   slope;  bump — a rounded rise;  cliff — a sea-cliff headland
    for _, _, p in PORT_XZ:
        for op in p.get('terrain', []):
            cx = (p['lon'] + op.get('dlon', 0.0) + 20) * K; cz = -(p['lat'] + op.get('dlat', 0.0) - 36) * K
            R = float(op['r'])
            if cx + R < x0 or cx - R > x1 or cz + R < z0 or cz - R > z1: continue
            d = np.hypot(GX - cx, GZ - cz)
            w = np.clip((R - d) / (R * 0.45), 0, 1); w = w * w * (3 - 2 * w)
            sdl = np.maximum(sd, 0)
            if op['op'] == 'ramp':
                target = np.minimum(hgt, 1.6 + sdl * op['slope'] + sdl * sdl * op.get('curve', 0.0))
            elif op['op'] == 'scale':
                target = np.where(hgt > 1.6, 1.6 + (hgt - 1.6) * op['k'], hgt)
            elif op['op'] == 'steep':
                target = np.maximum(hgt, np.minimum(op['max'], 1.6 + sdl * op['slope']))
            elif op['op'] == 'bump':
                kk = np.clip(1 - d / R, 0, 1); target = hgt + op['h'] * kk ** 1.5; w = np.ones_like(w)
            elif op['op'] == 'cliff':
                kk = np.clip(1 - d / R, 0, 1) ** 0.6; target = hgt + op['h'] * kk * np.clip(sdl / 6.0, 0, 1); w = np.ones_like(w)
            hgt = np.where(land, hgt * (1 - w) + target * w, hgt)
    # (Stage 1.66) the pack ice: a flat white floor a metre or two above the water
    if ICE:
        ice = in_shapes(ICE, GX, GZ)
        if ice.any():
            hgt = np.where(land & ice, np.minimum(hgt, 0.9 + 0.8 * n2), hgt)
    return sd, hgt, np.clip(sd, -1500, 1500)


# ---- pass 1: the coarse grid (120 m) over the whole map, in blocks
CB = 64
C_SD = np.zeros((CH, CW), np.float32); C_H = np.zeros((CH, CW), np.float32); C_C = np.zeros((CH, CW), np.float32)
for j0 in range(0, CH, CB):
    for i0 in range(0, CW, CB):
        nz, nx = min(CB, CH - j0), min(CB, CW - i0)
        sd, h, c = field(X0 + i0 * CCELL, Z0 + j0 * CCELL, CCELL, nx, nz)
        C_SD[j0:j0 + nz, i0:i0 + nx] = sd; C_H[j0:j0 + nz, i0:i0 + nx] = h; C_C[j0:j0 + nz, i0:i0 + nx] = c
    print('  coarse rows %d/%d (%.0f s)' % (min(j0 + CB, CH), CH, time.time() - t_start)) if (j0 // CB) % 8 == 0 else None
C_H16 = C_H.astype('<f2'); C_C16 = C_C.astype('<f2')          # what the game will read
print('coarse grid done (%.0f s)' % (time.time() - t_start))
# (Stage 1.69) round the lakes, the signed distance to the sea's own shores (lakes as land), for choosing the fine tiles
C_SDS = C_SD.copy()
LAKE_BB = [polys[k][1] for k in LAKES]
for j0 in range(0, CH, CB):
    for i0 in range(0, CW, CB):
        nz, nx = min(CB, CH - j0), min(CB, CW - i0)
        bx0, bz0 = X0 + i0 * CCELL, Z0 + j0 * CCELL
        bx1, bz1 = bx0 + nx * CCELL, bz0 + nz * CCELL
        if not any(overlaps(bb, bx0, bz0, bx1, bz1, 1500.0) for bb in LAKE_BB): continue
        GX, GZ = np.meshgrid(bx0 + np.arange(nx) * CCELL, bz0 + np.arange(nz) * CCELL)
        dist = np.minimum(coast_dist(GX, GZ, MARGIN, sea_only=True), 4000.0)
        inside = np.zeros(GX.shape, bool)
        for k in range(LAKE_START):
            if overlaps(polys[k][1], bx0, bz0, bx1, bz1):
                inside |= raster_inside(k, bx0, bz0, CCELL, nx, nz)
        C_SDS[j0:j0 + nz, i0:i0 + nx] = np.where(inside, dist, -dist)
print('lakes: the sea\'s own shores round them (%.0f s)' % (time.time() - t_start))

# ---- which tiles need the fine grid: any shore within reach, an island, a strait or a town's landform
need = np.zeros((TH, TW), bool)
TC = TILE // CS                    # coarse cells a tile side
ICE_TY = int(round((-(72.0 - 36.0) * K - Z0) / (CELL * TILE)))     # tile rows north of 72 N
ICE_TY_S = int(round((-(-60.0 - 36.0) * K - Z0) / (CELL * TILE)))  # ...and south of 60 S (Stage 1.68)
near = (C_SDS > -450) & (C_SDS < 1150)
for ty in range(TH):
    for tx in range(TW):
        # The tile's own coarse cells and one round them (TILE // CS = 8 a side). Stage 1.67: this had read 16 a tile
        # since Stage 1.44 -- right while a coarse cell was 4 fine ones, but not once it was 8 -- so each tile looked at
        # coarse cells twice as far from the map's corner as itself, and which coasts got the fine 15 m grid had little
        # to do with where they were: some two-thirds of the world's shores were drawn from the coarse 120 m grid.
        a, b = max(0, ty * TC - 1), min(CH, ty * TC + TC + 2); c, d = max(0, tx * TC - 1), min(CW, tx * TC + TC + 2)
        # (in the far north only shores on open water: where the pack ice meets the land, unseen from any deck, the
        # coarse grid will do -- Stage 1.66)
        if (ty < ICE_TY or ty > ICE_TY_S) and not (C_SDS[a:b, c:d] < -60.0).any():
            continue
        need[ty, tx] = near[a:b, c:d].any()
def mark(x0, z0, x1, z1):
    a, b = int((z0 - Z0) // (CELL * TILE)), int((z1 - Z0) // (CELL * TILE)); c, d = int((x0 - X0) // (CELL * TILE)), int((x1 - X0) // (CELL * TILE))
    need[max(0, a):max(0, min(TH, b + 1)), max(0, c):max(0, min(TW, d + 1))] = True
for k, dmax in islands:
    bb = polys[k][1]; mark(bb[0] - 300, bb[1] - 300, bb[2] + 300, bb[3] + 300)
for P, half in CHANNELS:
    mark(P[:, 0].min() - half - 300, P[:, 1].min() - half - 300, P[:, 0].max() + half + 300, P[:, 1].max() + half + 300)
for cx, cz, p in PORT_XZ:
    for op in p.get('terrain', []):
        R = float(op['r']); mark(cx - R - 200, cz - R - 200, cx + R + 200, cz + R + 200)
for lon, lat, r, peak in BUMPS:
    cx, cz = (lon + 20) * K, -(lat - 36) * K; mark(cx - r, cz - r, cx + r, cz + r)
index = np.full((TH, TW), -1, np.int32)
order = list(zip(*np.nonzero(need)))
for n, (ty, tx) in enumerate(order): index[ty, tx] = n
print('%d of %d tiles need the fine grid' % (len(order), TW * TH))


def coarse_bilinear(fx, fz, A):
    """The coarse grid A interpolated at fine-cell coordinates (fx, fz) (float arrays)."""
    cx, cz = fx / CS, fz / CS
    i, j = np.clip(np.floor(cx).astype(int), 0, CW - 2), np.clip(np.floor(cz).astype(int), 0, CH - 2)
    tx, tz = cx - i, cz - j
    a = A[j, i].astype(float); b = A[j, i + 1].astype(float); c = A[j + 1, i].astype(float); d = A[j + 1, i + 1].astype(float)
    return (a * (1 - tx) + b * tx) * (1 - tz) + (c * (1 - tx) + d * tx) * tz


# ---- pass 2: the fine tiles, blended into the coarse surface wherever they meet a coarse tile
FINE = np.zeros((len(order), TILE, TILE, 2), '<f2')
li = np.arange(TILE)
for n, (ty, tx) in enumerate(order):
    sd, h, c = field(X0 + tx * TILE * CELL, Z0 + ty * TILE * CELL, CELL, TILE, TILE)
    FX, FZ = np.meshgrid(tx * TILE + li, ty * TILE + li)
    wgt = np.ones((TILE, TILE))
    ramp = np.clip(li / 8.0, 0, 1)
    if tx == 0 or index[ty, tx - 1] < 0: wgt = np.minimum(wgt, ramp[None, :])
    if tx == TW - 1 or index[ty, tx + 1] < 0: wgt = np.minimum(wgt, ramp[::-1][None, :])
    if ty == 0 or index[ty - 1, tx] < 0: wgt = np.minimum(wgt, ramp[:, None])
    if ty == TH - 1 or index[ty + 1, tx] < 0: wgt = np.minimum(wgt, ramp[::-1][:, None])
    for ch, (v, A) in enumerate(((h, C_H16), (c, C_C16))):
        cb = coarse_bilinear(FX.astype(float), FZ.astype(float), A)
        FINE[n, :, :, ch] = (cb + (v - cb) * wgt).astype('<f2')
    if n % 300 == 0: print('  fine tiles %d/%d (%.0f s)' % (n, len(order), time.time() - t_start))
print('fine tiles done (%.0f s)' % (time.time() - t_start))

# ---- Stage 1.51: the map wraps round the globe. The grid runs a few cells past the seam (its width rounds up to whole
# tiles) and those cells were drawn from the same coastlines as the first ones, but the hills' noise depends on x, so
# the first few cells are blended into the run past the seam: across the seam the ground then runs on smoothly.
WRAP_P = int(round(360.0 * K / CELL))
if W * CELL >= 360.0 * K - 0.5:
    PC = WRAP_P // CS
    for c in range(min(4, CW - PC)):
        k = c / 4.0
        for A in (C_H16, C_C16):
            A[:, c] = (A[:, PC + c].astype(float) * (1 - k) + A[:, c].astype(float) * k).astype('<f2')
    tx_e = WRAP_P // TILE; off = WRAP_P - tx_e * TILE; band = min(32, W - WRAP_P)
    for ty in range(TH):
        n0 = index[ty, 0]
        if n0 < 0: continue
        ne = index[ty, tx_e]
        rows = ty * TILE + li
        for c in range(band):
            k = c / float(band)
            for ch, A in enumerate((C_H16, C_C16)):
                if ne >= 0:
                    east = FINE[ne, :, off + c, ch].astype(float)
                else:
                    east = coarse_bilinear(np.full(TILE, float(WRAP_P + c)), rows.astype(float), A)
                FINE[n0, :, c, ch] = (east * (1 - k) + FINE[n0, :, c, ch].astype(float) * k).astype('<f2')
    print('seam blended (the map wraps: %d cells round)' % WRAP_P)

# ---- write the terrain
out_dir = os.path.join(ROOT, 'godot/data')
for f in os.listdir(out_dir):
    if (f.startswith('terrain_t') and f.endswith('.dat')) or f in ('terrain.dat', 'terrain_s.dat'):
        os.remove(os.path.join(out_dir, f))
coarse_files = write_parts(out_dir, 'terrain_c.dat', np.stack([C_H16, C_C16], -1))
per_file = MAX_FILE // (TILE * TILE * 4)
files = []
for k in range(0, len(order), per_file):
    name = 'terrain_t%d.dat' % (k // per_file)
    FINE[k:k + per_file].tofile(os.path.join(out_dir, name)); files.append(name)
json.dump({'format': 2, 'width': W, 'height': H, 'cell': CELL, 'x0': X0, 'z0': Z0, 'sea_level': 0.0,
           'tile': TILE, 'coarse': CS, 'coarse_width': CW, 'coarse_height': CH, 'tiles_w': TW, 'tiles_h': TH,
           'tile_files': files, 'tiles_per_file': per_file, 'map_cell': MAP_CELL, 'coarse_files': coarse_files,
           'channels': ['height', 'coast_distance'], 'tiles': index.ravel().tolist()},
          open(os.path.join(out_dir, 'terrain.json'), 'w'), separators=(',', ':'))


def sample(x, z, ch):
    """Bilinear terrain sample at world positions (arrays), exactly as World._sample does in the game."""
    fx, fz = (np.asarray(x, float) - X0) / CELL, (np.asarray(z, float) - Z0) / CELL
    off = (fx < 0) | (fz < 0) | (fx >= W - 1) | (fz >= H - 1)
    fx, fz = np.clip(fx, 0, W - 1.001), np.clip(fz, 0, H - 1.001)
    ix, iz = np.floor(fx).astype(int), np.floor(fz).astype(int)
    tx, tz = fx - ix, fz - iz
    A = (C_H16, C_C16)[ch]
    def cell(i, j):
        t = index[j // TILE, i // TILE]
        v = coarse_bilinear(i.astype(float), j.astype(float), A)
        f = t >= 0
        v[f] = FINE[t[f], j[f] % TILE, i[f] % TILE, ch].astype(float)
        return v
    v = (cell(ix, iz) * (1 - tx) + cell(ix + 1, iz) * tx) * (1 - tz) + (cell(ix, iz + 1) * (1 - tx) + cell(ix + 1, iz + 1) * tx) * tz
    return np.where(off, -20.0 if ch == 0 else 3000.0, v)


def hat(x, z): return float(sample(np.array([x]), np.array([z]), 0)[0])


# ---- ports: town on land, dock in open water nearby
out = []
for x, z, p in PORT_XZ:
    tx, tz = x, z
    if hat(x, z) <= 0.5:
        best = None
        for r in range(6, int(240 * SCALE), 6):      # (Stage 1.44: the search grows with the map: a port given
                                                      # a little offshore is further off in metres)
            a = np.arange(32) / 32 * math.tau
            px, pz = x + np.cos(a) * r, z + np.sin(a) * r
            ok = np.nonzero(sample(px, pz, 0) > 0.8)[0]
            if len(ok): best = (px[ok[0]], pz[ok[0]]); break
        if best is None: print("NO LAND near", p["name"], x, z, hat(x, z)); best = (x, z)
        tx, tz = best
    dock = None
    a = np.arange(48) / 48 * math.tau; ca, sa = np.cos(a), np.sin(a)
    for r in range(20, 700, 8):
        px, pz = tx + ca * r, tz + sa * r
        ok = (sample(px, pz, 0) < -2.5) & (sample(px + ca * 80, pz + sa * 80, 0) < -3) & (sample(px + ca * 160, pz + sa * 160, 0) < -3) \
             & (sample(px - sa * 35, pz + ca * 35, 0) < -1.5) & (sample(px + sa * 35, pz - ca * 35, 0) < -1.5)
        k = np.nonzero(ok)[0]
        if len(k): dock = (px[k[0]] + ca[k[0]] * 20, pz[k[0]] + sa[k[0]] * 20); break
    if dock is None: print("NO DOCK near", p["name"]); dock = (tx, tz)
    q = {k: p[k] for k in ('id', 'name', 'nation', 'blurb', 'sells', 'demand', 'ships', 'big', 'kind')}
    if 'radius' in p: q['radius'] = p['radius']
    if 'shuns' in p: q['shuns'] = p['shuns']          # general goods a market won't deal in (tools/data/build_trade.py)
    q.update(town=[round(float(tx), 1), round(float(tz), 1)], dock=[round(float(dock[0]), 1), round(float(dock[1]), 1)])
    out.append(q)
json.dump(out, open(os.path.join(ROOT, 'godot/data/ports.json'), 'w'), indent=1, ensure_ascii=False)
print('ports', len(out), '(%.0f s)' % (time.time() - t_start))

# ---- the merchants' routing grid (scripts/merchants.gd: CELL 100 m, open where well out at sea or where the centre and
# the eight points of OPEN_SAMPLES round it are all deeper than 1.6 m), and each open cell's distance from land in
# cells, capped. Stage 1.44: 100 m cells (50 m before), so the grid keeps its size as the map doubles: the game's
# path-finding grids take some 56 bytes a cell
RCELL, OFFING = 100.0, 30
GW, GH = int(W * CELL / RCELL), int(H * CELL / RCELL)
route = np.zeros((GH, GW), np.uint8)
for j0 in range(0, GH, 256):
    jj, ii = np.mgrid[j0:min(GH, j0 + 256), 0:GW]
    cx, cz = X0 + (ii + 0.5) * RCELL, Z0 + (jj + 0.5) * RCELL
    op = -sample(cx, cz, 1) > 72.0
    shallow = np.zeros(cx.shape, bool)
    for ox, oz in ((0, 0), (14, 0), (-14, 0), (0, 14), (0, -14), (32, 32), (-32, 32), (32, -32), (-32, -32)):
        shallow |= sample(cx + ox, cz + oz, 0) > -1.6
    route[j0:j0 + cx.shape[0]] = np.where(op | ~shallow, 1, 0)
# (Stage 1.69) the lakes are no merchant's water: closed on the routing grid (a ship may still sail one, could it get there)
from PIL import Image as _Im, ImageDraw as _Dr
_lm = _Im.new('L', (GW, GH), 0); _ld = _Dr.Draw(_lm)
for k in LAKES:
    _ld.polygon([((x - X0) / RCELL, (z - Z0) / RCELL) for x, z in polys[k][0]], fill=255)
route[np.asarray(_lm) > 127] = 0
# Stage 1.44: pockets of open water cut off from the sea (a few cells in a creek or behind a sand spit) are closed, so a
# port's nearest open cell is always on the sea itself -- one such pocket by Arakan's berth stranded every route there
from scipy import ndimage
lab, nlab = ndimage.label(route == 1)
sizes = np.bincount(lab.ravel())
small = sizes < 1000
small[0] = False
route[small[lab]] = 0
print('route grid: %d pockets of open water closed (%d cells)' % (int(small.sum()), int(sizes[small].sum())))
# Stage 1.51: which body of open water each port's berth lies on ("sea" in ports.json). The routing grid does not wrap
# at the seam, so the world's sea falls in two -- the game plans no route between ports on different ones (a search
# that cannot succeed would otherwise comb the whole grid, at some gigabytes).
# Stage 1.68: ...nor round Cape Horn. Open water now joins the Atlantic to the Pacific south of South America, but no
# one would sail it before Magellan (1520), and the planner's seas are kept as they were: for labelling only, a line
# is drawn down the 68.6 W meridian from Patagonia (51.5 S) to the map's edge -- across the Strait of Magellan's mouth,
# Tierra del Fuego, the Beagle channel and the Drake Passage. Ships may sail it; the merchants plan no voyage across it.
lab_grid = route == 1
wx = int(round(((-68.6 + 20.0) * K - X0) / RCELL))
wz = int(round((-(-51.5 - 36.0) * K - Z0) / RCELL))
lab_grid[max(0, wz):, max(0, wx - 1):wx + 2] = False
lab, nlab = ndimage.label(lab_grid)
for q in out:
    ci, cj = int((q['dock'][0] - X0) // RCELL), int((q['dock'][1] - Z0) // RCELL)
    best = 0
    for r in range(0, 40):
        a0, a1, b0, b1 = max(0, cj - r), min(GH, cj + r + 1), max(0, ci - r), min(GW, ci + r + 1)
        win = lab[a0:a1, b0:b1]
        if (win > 0).any():
            best = int(np.bincount(win[win > 0]).argmax()); break
    q['sea'] = best
json.dump(out, open(os.path.join(ROOT, 'godot/data/ports.json'), 'w'), indent=1, ensure_ascii=False)
seas = sorted(set(q['sea'] for q in out))
print('route grid: the ports lie on %d bodies of water %s' % (len(seas), [(s, sum(1 for q in out if q['sea'] == s)) for s in seas]))
# distance from land (4-neighbour, in cells) for the open cells, by repeated dilation
dist = np.where(route == 0, 0, OFFING).astype(np.uint8)
frontier = route == 0
for k in range(1, OFFING):
    grow = np.zeros_like(frontier)
    grow[1:] |= frontier[:-1]; grow[:-1] |= frontier[1:]; grow[:, 1:] |= frontier[:, :-1]; grow[:, :-1] |= frontier[:, 1:]
    new = grow & (dist > k)
    dist[new] = k
    frontier = new
# Stage 1.36: two files the game reads as they are: route.dat (1 = open, 0 = blocked) and route_offing.dat (cells from
# land, capped; 0 on land)
route_files = write_parts(out_dir, 'route.dat', route.astype(np.uint8))
offing_files = write_parts(out_dir, 'route_offing.dat', np.where(route == 0, 0, dist).astype(np.uint8))
# ...and the runs of open water within OFFING_CELLS of land (flat index of each run's start, then its length, int32), the
# only cells an offshore route weighs -- so the game sets those without scanning the whole grid
band = ((route != 0) & (dist < 30)).astype(np.int8).ravel()
edges = np.diff(np.concatenate([[0], band, [0]]))
starts, ends = np.flatnonzero(edges == 1), np.flatnonzero(edges == -1)
np.stack([starts, ends - starts], axis=1).astype(np.int32).tofile(os.path.join(out_dir, 'route_band.dat'))
# the coarse routing grid for long voyages (Stage 1.34): Stage 1.44: a coarse cell is open if any of its 16 fine cells
# is, so the narrow straits (Singapore's) stay open on it; the game uses the coarse path only as a guide, joining its
# waypoints by short searches on the fine grid
RB = 4
CGW, CGH = GW // RB, GH // RB
blk = route[:CGH * RB, :CGW * RB].reshape(CGH, RB, CGW, RB)
coarse_route = blk.max(axis=(1, 3)).astype(np.uint8)
coarse_route.tofile(os.path.join(out_dir, 'route_coarse.dat'))
json.dump({'cell': RCELL, 'width': GW, 'height': GH, 'offing_cap': OFFING, 'coarse_block': RB, 'coarse_width': CGW, 'coarse_height': CGH,
           'route_files': route_files, 'offing_files': offing_files},
          open(os.path.join(out_dir, 'route.json'), 'w'))
print('route grid %d x %d, %.0f%% open (%.0f s)' % (GW, GH, 100 * (route == 1).mean(), time.time() - t_start))

# ---- the chart image for the minimap and the prologue (one pixel per MAP_CELL)
deep, shallow_c = np.array([0.16, 0.42, 0.66]), np.array([0.30, 0.66, 0.78])
sand, grass, hill = np.array([0.90, 0.83, 0.60]), np.array([0.55, 0.72, 0.42]), np.array([0.62, 0.55, 0.42])
MW, MH = int(W * CELL / MAP_CELL), int(H * CELL / MAP_CELL)
img = np.zeros((MH, MW, 3), np.uint8)
for j0 in range(0, MH, 256):
    jj, ii = np.mgrid[j0:min(MH, j0 + 256), 0:MW]
    hh = sample(X0 + (ii + 0.5) * MAP_CELL, Z0 + (jj + 0.5) * MAP_CELL, 0)[..., None]
    sea_c = deep + (shallow_c - deep) * np.clip(1.0 + hh / 10.0, 0, 1)
    land_c = grass + (hill - grass) * np.clip(hh / 160.0, 0, 1)
    img[j0:j0 + hh.shape[0]] = (np.where(hh < -0.5, sea_c, np.where(hh < 2.0, sand, land_c)) * 255).astype(np.uint8)
# (Stage 1.66) the ice and the glaciers white on the chart, and the mask the terrain shader whitens them by
# (ice_mask.png: one pixel per ICE_MASK_CELL metres, 255 = ice)
from PIL import ImageDraw
ICE_MASK_CELL = MAP_CELL * 4
mask_full = Image.new('L', (MW, MH), 0)
dr = ImageDraw.Draw(mask_full)
for key in ('ice', 'glacier'):
    for r in LAND.get(key, []):
        px = lambda pts: [((x * SCALE - X0) / MAP_CELL, (z * SCALE - Z0) / MAP_CELL) for x, z in pts]
        dr.polygon(px(r['shell']), fill=255)
        for h in r['holes']:
            dr.polygon(px(h), fill=0)
mk = np.asarray(mask_full) > 127
for j0 in range(0, MH, 256):
    jj, ii = np.mgrid[j0:min(MH, j0 + 256), 0:MW]
    hh = sample(X0 + (ii + 0.5) * MAP_CELL, Z0 + (jj + 0.5) * MAP_CELL, 0)
    m = mk[j0:j0 + hh.shape[0]] & (hh >= -0.5)
    shade = (0.93 + 0.05 * np.clip(hh / 200.0, 0, 1))[..., None] * np.array([0.97, 0.99, 1.0])
    img[j0:j0 + hh.shape[0]] = np.where(m[..., None], (shade * 255).astype(np.uint8), img[j0:j0 + hh.shape[0]])
Image.fromarray(img).save(os.path.join(ROOT, 'godot/assets/textures/world_map.png'))
# (the mask reaches some 300 m past the ice's edge, so the white runs right to the waterline instead of fading to sand)
from PIL import ImageFilter
mask_full.filter(ImageFilter.MaxFilter(11)).resize((MW // 4, MH // 4), Image.BILINEAR).save(os.path.join(ROOT, 'godot/assets/textures/ice_mask.png'))
tj = json.load(open(os.path.join(out_dir, 'terrain.json')))
tj['ice_mask_cell'] = ICE_MASK_CELL
json.dump(tj, open(os.path.join(out_dir, 'terrain.json'), 'w'), separators=(',', ':'))
sizes = sum(os.path.getsize(os.path.join(out_dir, f)) for f in files + ['terrain_c.dat'])
print('terrain %d x %d, %.1f MB in %d files, chart %d x %d (%.0f s)' % (W, H, sizes / 1e6, len(files) + 1, MW, MH, time.time() - t_start))
