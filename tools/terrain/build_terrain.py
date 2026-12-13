"""
Cape & Crown terrain builder: coastline polygons -> heightmap for Godot.

    python tools/terrain/build_terrain.py

Reads tools/terrain/land.json and tools/terrain/ports_src.json, writes:
    godot/data/terrain.dat   float32 pairs (height, coast distance) per cell, row-major (z rows, x columns), little-endian:
                             the northern rows; godot/data/terrain_s.dat holds the rest (Stage 1.32: split in two so
                             neither file passes 25 MB)
    godot/data/terrain.json  grid metadata
    godot/data/ports.json    ports with dock (water) and town (land) positions
    godot/assets/textures/world_map.png   the minimap / chart image, one pixel per cell
Heights are in metres; sea level is 0.

SCALE stretches the whole map (coastlines and the distances between ports; land.json holds the coastlines at
scale 1, K metres per degree). Local features — hills, beaches, the landforms round each town, the towns
themselves — keep their size in metres, so a larger SCALE means more sea and coast between the same places.
"""
import json, os, math
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LAND = json.load(open(os.path.join(ROOT, 'tools/terrain/land.json')))
SCALE = 2.5                       # Stage 1.19: the world is 2.5x the size it was (ports 2.5x further apart)
K = LAND['K'] * SCALE              # metres per degree of longitude / latitude
CELL = 15.0
B = LAND['bounds']                 # Stage 1.32: lon -20..42 E, lat 26..63 N (the Mediterranean and Black Sea added)
X0, X1, Z0, Z1 = B['x0'] * SCALE, B['x1'] * SCALE, B['z0'] * SCALE, B['z1'] * SCALE
W, H = int((X1 - X0) / CELL) + 1, int((Z1 - Z0) / CELL) + 1
xs = X0 + np.arange(W) * CELL; zs = Z0 + np.arange(H) * CELL
GX, GZ = np.meshgrid(xs, zs)

# ---- coastline smoothing (Stage 1.29): the polygons in land.json are coarse, with straight runs several km long.
# Corners are rounded off by Chaikin corner-cutting (each cut at most CUT_MAX from the corner, so big shapes keep
# their character), and later the shore is given a gentle natural wander (see COAST_WANDER) away from the ports.
CHAIKIN = 3
CUT_MAX = 260.0
def chaikin(P):
    for _ in range(CHAIKIN):
        Q = []
        n = len(P)
        for i in range(n):
            a, b = P[i], P[(i + 1) % n]
            d = b - a; L = np.hypot(*d) + 1e-9
            c = min(0.25, CUT_MAX / L)
            Q.append(a + d * c); Q.append(b - d * c)
        P = np.array(Q)
    return P

# ---- signed distance to coastlines (positive inland). Each segment only touches the cells within MARGIN of it.
from matplotlib.path import Path as MPath
MARGIN = 2600.0
dist = np.full(GX.shape, 1e9); inside = np.zeros(GX.shape, bool); islands = []; small = []
def win(x0, z0, x1, z1):
    j0 = max(0, int((x0 - X0) / CELL)); j1 = min(W, int((x1 - X0) / CELL) + 2)
    i0 = max(0, int((z0 - Z0) / CELL)); i1 = min(H, int((z1 - Z0) / CELL) + 2)
    return slice(i0, i1), slice(j0, j1)
for poly in LAND['land']:
    P = chaikin(np.array(poly['pts'], float) * SCALE); n = len(P)
    bx0, bz0 = P.min(0) - MARGIN; bx1, bz1 = P.max(0) + MARGIN
    si, sj = win(bx0, bz0, bx1, bz1)
    if si.start >= si.stop or sj.start >= sj.stop: continue
    d = np.full((si.stop - si.start, sj.stop - sj.start), 1e9)
    gx, gz = GX[si, sj], GZ[si, sj]
    for i in range(n):
        ax, az = P[i]; bx, bz = P[(i + 1) % n]
        ti, tj = win(min(ax, bx) - MARGIN, min(az, bz) - MARGIN, max(ax, bx) + MARGIN, max(az, bz) + MARGIN)
        li = slice(max(0, ti.start - si.start), max(0, ti.stop - si.start)); lj = slice(max(0, tj.start - sj.start), max(0, tj.stop - sj.start))
        px, pz = gx[li, lj], gz[li, lj]
        if px.size == 0: continue
        dx, dz = bx - ax, bz - az; L2 = dx * dx + dz * dz + 1e-9
        t = np.clip(((px - ax) * dx + (pz - az) * dz) / L2, 0, 1)
        d[li, lj] = np.minimum(d[li, lj], np.hypot(px - (ax + t * dx), pz - (az + t * dz)))
    ins = MPath(P).contains_points(np.stack([gx.ravel(), gz.ravel()], 1)).reshape(gx.shape)
    dist[si, sj] = np.minimum(dist[si, sj], d); inside[si, sj] |= ins
    if poly['name'] not in LAND.get('mainlands', ['Europe', 'Africa']):
        dm = np.where(ins, d, 0.0)
        islands.append(((si, sj), dm))
        small.append(((si, sj), float(dm.max())))
dist = np.minimum(dist, 4000.0)
sd = np.where(inside, dist, -dist)
print('land fraction', inside.mean(), 'dist range', dist.min(), np.median(dist))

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

# coastline wander (Stage 1.29): long, gentle bays and headlands plus a finer ripple, so no shore runs dead straight.
# Faded out round every port (the towns, quays and docks are laid out on the shore as it was) and scaled down on
# small islands (a 200 m wander would swallow Porto Santo).
COAST_WANDER = (95.0, 30.0)       # metres: broad, fine
wander = (fbm(GX / 1150, GZ / 1150, 3, 41) - 0.5) * 2 * COAST_WANDER[0] + (fbm(GX / 360, GZ / 360, 3, 57) - 0.5) * 2 * COAST_WANDER[1]
keep = np.ones(GX.shape)
for p in json.load(open(os.path.join(ROOT, 'tools/terrain/ports_src.json'))):
    cx, cz = (p['lon'] + 20) * K, -(p['lat'] - 36) * K
    si, sj = win(cx - 1700, cz - 1700, cx + 1700, cz + 1700)
    dd = np.hypot(GX[si, sj] - cx, GZ[si, sj] - cz)
    u = np.clip((dd - 650) / 900, 0, 1); keep[si, sj] = np.minimum(keep[si, sj], u * u * (3 - 2 * u))
for (si, sj), size in small:
    keep[si, sj] = np.minimum(keep[si, sj], np.clip(size / 700.0, 0.15, 1.0))
# Stage 1.32: the narrow straits (land.json "channels", from med_coasts.py) stay clear of the wander and are carved to
# their full width afterwards, so ships always have a lane through
chan_d = np.full(GX.shape, 1e9)
for ch in LAND.get('channels', []):
    P = np.array(ch['pts'], float) * SCALE
    half = ch['width'] * SCALE / 2.0
    si, sj = win(P[:, 0].min() - 900, P[:, 1].min() - 900, P[:, 0].max() + 900, P[:, 1].max() + 900)
    gx, gz = GX[si, sj], GZ[si, sj]
    d = np.full(gx.shape, 1e9)
    for a, b in zip(P[:-1], P[1:]):
        dx_, dz_ = b - a; L2 = dx_ * dx_ + dz_ * dz_ + 1e-9
        t = np.clip(((gx - a[0]) * dx_ + (gz - a[1]) * dz_) / L2, 0, 1)
        d = np.minimum(d, np.hypot(gx - (a[0] + t * dx_), gz - (a[1] + t * dz_)))
    chan_d[si, sj] = np.minimum(chan_d[si, sj], d - half)
u = np.clip(chan_d / 500.0, 0, 1)
keep = np.minimum(keep, u * u * (3 - 2 * u))
sd = sd + wander * keep
sd = np.minimum(sd, chan_d)
print('coast wander: max', float(np.abs(wander).max()), '| straits carved:', len(LAND.get('channels', [])))

n1 = fbm(GX / 650, GZ / 650, 5, 3)          # mountains
n2 = fbm(GX / 140, GZ / 140, 3, 11)         # local relief
n3 = fbm(GX / 300, GZ / 300, 3, 21)         # beach width variety
beach = 10 + 16 * n3
hgt = np.where(sd < 0, np.maximum(-14.0, sd * 0.06) - 0.6, 0.0)
land = sd >= 0
s = sd[land]
h_l = -0.6 + np.clip(s / beach[land], 0, 1) * 2.4                                  # sandy shore up to ~1.8 m
ramp = np.clip((s - beach[land]) / 180, 0, 1)
h_l += ramp ** 1.3 * (10 + 26 * n2[land])                                           # rolling hills
h_l += np.clip((s - 150) / 700, 0, 1) ** 1.5 * (np.maximum(0, n1[land] - 0.35) * 380)  # inland mountains
hgt[land] = h_l
# islands: volcanic profile so small islands still rise well above the sea
for (si, sj), d in islands:
    # height from the island's size at scale 1 (a bigger map shouldn't make the islands proportionally taller)
    k = d / max(1.0, d.max())
    hgt[si, sj] += (40 + 1.2 * d.max() / SCALE * 1.4) * k ** 1.1 * (0.75 + 0.5 * n2[si, sj])

# Mount Teide (Tenerife) and the Rock of Gibraltar as landmark peaks
def bump(lon, lat, r, peak):
    cx, cz = (lon + 20) * K, -(lat - 36) * K
    d = np.hypot(GX - cx, GZ - cz); k = np.clip(1 - d / r, 0, 1)
    return np.where(land, peak * k ** 1.6, 0)
hgt += bump(-16.64, 28.27, 85 * SCALE, 160 * 1.4) + bump(-5.355, 36.14, 22 * SCALE, 45 * 1.3)

# local landforms around towns, where the real ground differs from the generic rolling coast (ports_src "terrain"):
#   ramp  — lower the ground to a gentle rise from the shore (salt flats of Tavira, Asilah's plain, Funchal's
#           amphitheatre of lower slopes under Madeira's peaks)
#   scale — soften the hills (the low Algarve coast at Lagos)
#   steep — raise a steep slope (Porto climbing the Douro's bank)
#   bump  — a rounded rise (Sines' castle hill);  cliff — a sea-cliff headland (Nazaré's Sítio)
for p in json.load(open(os.path.join(ROOT, 'tools/terrain/ports_src.json'))):
    for op in p.get('terrain', []):
        cx = (p['lon'] + op.get('dlon', 0.0) + 20) * K; cz = -(p['lat'] + op.get('dlat', 0.0) - 36) * K
        R = float(op['r']); d = np.hypot(GX - cx, GZ - cz)
        w = np.clip((R - d) / (R * 0.45), 0, 1); w = w * w * (3 - 2 * w)
        sdl = np.maximum(sd, 0)
        if op['op'] == 'ramp':
            target = np.minimum(hgt, 1.6 + sdl * op['slope'] + sdl * sdl * op.get('curve', 0.0))   # curve: steepening uphill
        elif op['op'] == 'scale':
            target = np.where(hgt > 1.6, 1.6 + (hgt - 1.6) * op['k'], hgt)
        elif op['op'] == 'steep':
            target = np.maximum(hgt, np.minimum(op['max'], 1.6 + sdl * op['slope']))
        elif op['op'] == 'bump':
            k = np.clip(1 - d / R, 0, 1); target = hgt + op['h'] * k ** 1.5; w = np.ones_like(w)
        elif op['op'] == 'cliff':
            k = np.clip(1 - d / R, 0, 1) ** 0.6; target = hgt + op['h'] * k * np.clip(sdl / 6.0, 0, 1); w = np.ones_like(w)
        hgt = np.where(land, hgt * (1 - w) + target * w, hgt)

hgt = hgt.astype('<f4')
# channel 2: signed distance to the coastline (m, positive inland) — drives coastal waves and foam
coast = np.clip(sd, -1500, 1500).astype('<f4')
os.makedirs(os.path.join(ROOT, 'godot/data'), exist_ok=True)
_T = np.stack([hgt, coast], axis=-1).astype('<f4')
_half = _T.shape[0] // 2
_T[:_half].tofile(os.path.join(ROOT, 'godot/data/terrain.dat'))
_T[_half:].tofile(os.path.join(ROOT, 'godot/data/terrain_s.dat'))
json.dump({'width': W, 'height': H, 'cell': CELL, 'x0': X0, 'z0': Z0, 'sea_level': 0.0, 'channels': ['height', 'coast_distance']},
          open(os.path.join(ROOT, 'godot/data/terrain.json'), 'w'), indent=1)

# ---- ports: town on land, dock in open water nearby
def hat(x, z):
    i, j = int(round((z - Z0) / CELL)), int(round((x - X0) / CELL))
    if 0 <= i < H and 0 <= j < W: return float(hgt[i, j])
    return -10.0
ports = json.load(open(os.path.join(ROOT, 'tools/terrain/ports_src.json')))
out = []
for p in ports:
    x, z = (p['lon'] + 20) * K, -(p['lat'] - 36) * K
    # nearest land point for the town
    tx, tz = x, z
    if hat(x, z) <= 0.5:
        best = None
        for r in range(6, 600, 6):
            for a in range(32):
                px, pz = x + math.cos(a / 32 * math.tau) * r, z + math.sin(a / 32 * math.tau) * r
                if hat(px, pz) > 0.8: best = (px, pz); break
            if best: break
        if best is None: print("NO LAND near", p["name"], x, z, hat(x, z)); best = (x, z)
        tx, tz = best
    # dock: nearest point with deep-ish water and open water beyond
    dock = None
    for r in range(20, 700, 8):
        for a in range(48):
            ca, sa = math.cos(a / 48 * math.tau), math.sin(a / 48 * math.tau)
            px, pz = tx + ca * r, tz + sa * r
            if hat(px, pz) < -2.5 and hat(px + ca * 80, pz + sa * 80) < -3 and hat(px + ca * 160, pz + sa * 160) < -3 \
               and hat(px - sa * 35, pz + ca * 35) < -1.5 and hat(px + sa * 35, pz - ca * 35) < -1.5:
                dock = (px + ca * 20, pz + sa * 20); break
        if dock: break
    q = {k: p[k] for k in ('id', 'name', 'nation', 'blurb', 'sells', 'demand', 'ships', 'big', 'kind') }
    if 'radius' in p: q['radius'] = p['radius']
    if 'shuns' in p: q['shuns'] = p['shuns']          # general goods a market won't deal in (tools/data/build_trade.py)
    q.update(town=[round(tx, 1), round(tz, 1)], dock=[round(dock[0], 1), round(dock[1], 1)])
    out.append(q)
json.dump(out, open(os.path.join(ROOT, 'godot/data/ports.json'), 'w'), indent=1, ensure_ascii=False)
print('terrain', W, 'x', H, 'range', float(hgt.min()), float(hgt.max()), '| ports', len(out))

# ---- the chart image for the minimap (one pixel per cell; was built pixel by pixel in game, slow on a big map)
try:
    from PIL import Image
    deep, shallow = np.array([0.16, 0.42, 0.66]), np.array([0.30, 0.66, 0.78])
    sand, grass, hill = np.array([0.90, 0.83, 0.60]), np.array([0.55, 0.72, 0.42]), np.array([0.62, 0.55, 0.42])
    hh = hgt.astype(float)[..., None]
    sea_c = deep + (shallow - deep) * np.clip(1.0 + hh / 10.0, 0, 1)
    land_c = grass + (hill - grass) * np.clip(hh / 160.0, 0, 1)
    img = np.where(hh < -0.5, sea_c, np.where(hh < 2.0, sand, land_c))
    Image.fromarray((img * 255).astype(np.uint8)).save(os.path.join(ROOT, 'godot/assets/textures/world_map.png'))
except ImportError:
    print('PIL not found: world_map.png not written')

if os.environ.get('PREVIEW'):
    import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
    plt.figure(figsize=(12, 9)); plt.imshow(np.where(hgt > 0, hgt, -1), cmap='terrain', extent=(X0, X1, Z1, Z0), vmin=-30, vmax=250)
    for q in out: plt.plot(*q['dock'], 'r.'); plt.plot(*q['town'], 'k.'); plt.text(q['town'][0] + 30, q['town'][1], q['name'], fontsize=7)
    plt.savefig(os.environ['PREVIEW'], dpi=90, bbox_inches='tight')
