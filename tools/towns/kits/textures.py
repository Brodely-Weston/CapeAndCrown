"""Stage 2.32: the pictures of materials.py, painted from noise: 512 x 512, repeating, with a relief map where the thing has one.
    python tools/towns/kits/textures.py        -> godot/assets/towns/cultures/textures/*.webp"""
import os, sys, math
import numpy as np
from PIL import Image
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', '..', '..', 'godot', 'assets', 'towns', 'cultures', 'textures')
N = 512; Y, X = np.mgrid[0:N, 0:N] / N
R = lambda s: np.random.RandomState(s)


def noise(cx, cy=None, seed=0, oct=4, per=0.5):
    """Smooth noise that repeats; cx, cy: how many bumps across and down."""
    cy = cy or cx; out = np.zeros((N, N)); a = 1.0; tot = 0
    for o in range(oct):
        nx, ny = min(N, cx * 2 ** o), min(N, cy * 2 ** o); g = R(seed + o).rand(ny, nx); g = np.pad(g, 2, mode='wrap')
        yy = (np.arange(N) + 0.5) * ny / N - 0.5 + 2; xx = (np.arange(N) + 0.5) * nx / N - 0.5 + 2
        out += a * nd.map_coordinates(g, np.meshgrid(yy, xx, indexing='ij'), order=3, mode='nearest'); tot += a; a *= per
    return np.clip(out / tot, 0, 1)

def blur(a, s): return nd.gaussian_filter(a, s, mode='wrap')
def nrm(a): return (a - a.min()) / (np.ptp(a) or 1)

def save(name, rgb, h=None, strength=3.0):
    rgb = np.clip(rgb, 0, 1); rgb = rgb * 0.88 + rgb.mean(2, keepdims=True) * 0.12; Image.fromarray((rgb * 255).astype(np.uint8)).save(os.path.join(OUT, name + '.webp'), quality=86, method=6)
    if h is not None:
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength * 8; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength * 8; l = np.sqrt(gx ** 2 + gy ** 2 + 1)
        Image.fromarray(((np.stack([-gx / l, gy / l, 1 / l], 2) * 0.5 + 0.5) * 255).astype(np.uint8)).save(os.path.join(OUT, name + '_n.webp'), quality=88, method=6)

def col(base, v, amt): return np.array(base)[None, None] * (1 + amt * (v[..., None] - 0.5) * 2)
def mix(a, b, k): return a * (1 - k[..., None]) + b * k[..., None]


def plaster(name, base, seed, grime=0.10):
    a = noise(5, seed=seed, oct=5); b = noise(26, seed=seed + 9, oct=3); c = col(base, a, 0.06) * (1 + 0.05 * (b[..., None] - 0.5)); s = noise(9, 3, seed + 3, 4); c = mix(c, c * np.array([0.84, 0.80, 0.72]), np.clip((s - 0.56) * 4, 0, 1) * grime * 3)
    save(name, c, nrm(a * 0.6 + b * 0.4), 1.2)

def mud(name, base, seed, straw=True):
    a = noise(6, seed=seed, oct=6, per=0.6); h = a.copy(); c = col(base, a, 0.14); rr = R(seed)
    if straw:
        for _ in range(420):
            x, y, t, l = rr.rand() * N, rr.rand() * N, rr.rand() * math.pi, rr.randint(5, 16)
            for k in range(l): i, j = int(y + k * math.sin(t)) % N, int(x + k * math.cos(t)) % N; c[i, j] = c[i, j] * 0.6 + np.array([0.80, 0.68, 0.44]) * 0.4; h[i, j] += 0.08
    save(name, c, nrm(h), 1.8)

def courses(rows, per, seed, jitter=0.25, mortar=0.05, wob=0.0):
    """Stones or bricks in courses: (id of each, how far from its edge 0..1 in units of a course)."""
    hts = R(seed).uniform(1 - jitter * 0.6, 1 + jitter * 0.6, rows); hts = np.cumsum(hts / hts.sum()); ed = np.concatenate([[0], hts]); yy = Y + wob * (noise(8, seed=seed + 5) - 0.5) * 0.03; yy %= 1.0; row = np.clip(np.searchsorted(ed, yy, side='right') - 1, 0, rows - 1); idm = np.zeros((N, N), int); dist = np.zeros((N, N))
    xx = (X + wob * (noise(8, seed=seed + 6) - 0.5) * 0.03) % 1.0
    for r in range(rows):
        m = row == r; q = R(seed * 31 + r); wd = q.uniform(1 - jitter, 1 + jitter, per); wd = np.cumsum(wd / wd.sum()); e = np.concatenate([[0], wd]); off = (r % 2) * 0.5 / per + q.rand() * jitter / per; x = (xx[m] + off) % 1.0; k = np.clip(np.searchsorted(e, x, side='right') - 1, 0, per - 1)
        dx = np.minimum(x - e[k], e[k + 1] - x) * rows; dy = np.minimum(yy[m] - ed[r], ed[r + 1] - yy[m]) * rows; idm[m] = r * per + k; dist[m] = np.minimum(dx, dy)
    return idm, dist, np.clip(dist / mortar, 0, 1)

def masonry(name, bases, rows, per, seed, jitter=0.25, mortar=0.07, joint=(0.72, 0.68, 0.60), wob=0.0, var=0.12, rough=0.10, strength=3.0, alt=None):
    idm, d, k = courses(rows, per, seed, jitter, mortar, wob); q = R(seed); b = np.array(bases); pick = b[q.randint(0, len(b), idm.max() + 1)] * (1 + var * (q.rand(idm.max() + 1) - 0.5)[:, None] * 2)
    if alt is not None: pick = np.array([alt[(i // per) % len(alt)] for i in range(idm.max() + 1)]) * (1 + var * (q.rand(idm.max() + 1) - 0.5)[:, None] * 2)
    a = noise(14, seed=seed + 2, oct=5, per=0.6); c = pick[idm] * (1 + rough * (a[..., None] - 0.5) * 2); c = mix(np.array(joint)[None, None] * (0.9 + 0.2 * a[..., None]), c, k); edge = np.clip(d / (mortar * 3), 0, 1); c *= (0.90 + 0.10 * edge)[..., None]
    save(name, c, nrm(k * 0.8 + edge * 0.35 + 0.25 * a), strength)

def cells(name, bases, n, seed, joint, var=0.14, strength=3.0, gap=0.05, squash=1.0, rnd=0.42):
    """Fieldstones: no courses at all."""
    q = R(seed); nx, ny = n, int(n * squash); P = np.array([((i + 0.5 + q.uniform(-rnd, rnd)) / nx, (j + 0.5 + q.uniform(-rnd, rnd)) / ny) for j in range(ny) for i in range(nx)]); W = np.concatenate([P + (dx, dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]); W2 = W * (1, 1 / squash * squash)
    from scipy.spatial import cKDTree
    t = cKDTree(W2); Q = np.stack([X.ravel() + 0.012 * (noise(12, seed=seed + 7).ravel() - 0.5), Y.ravel() + 0.012 * (noise(12, seed=seed + 8).ravel() - 0.5)], 1); d, i = t.query(Q, k=2); idm = (i[:, 0] % len(P)).reshape(N, N); e = ((d[:, 1] - d[:, 0]) * n).reshape(N, N); k = np.clip(e / (gap * 3), 0, 1); k = k * k * (3 - 2 * k)
    b = np.array(bases); pick = b[q.randint(0, len(b), len(P))] * (1 + var * (q.rand(len(P)) - 0.5)[:, None] * 2); a = noise(16, seed=seed + 2, oct=5, per=0.6); c = pick[idm] * (1 + 0.12 * (a[..., None] - 0.5) * 2); c = mix(np.array(joint)[None, None] * (0.85 + 0.3 * a[..., None]), c, k); save(name, c, nrm(np.clip(e / 0.5, 0, 1) ** 0.5 * 0.8 + 0.2 * a), strength)

def timber(name, base, seed, planks=4, var=0.16, seam=0.6):
    """Boards lying along x."""
    q = R(seed); r = np.floor(Y * planks).astype(int); sh = q.rand(planks); br = 1 + var * (q.rand(planks) - 0.5) * 2; g = noise(3, 64, seed, 4, 0.6); f = noise(2, 20, seed + 5, 3); fy = (Y * planks) % 1; e = np.minimum(fy, 1 - fy); k = np.clip(e / 0.035, 0, 1); g2 = np.stack([np.roll(g[i], int(sh[r[i, 0]] * N)) for i in range(N)]); c = np.array(base)[None, None] * br[r][..., None] * (1 + 0.20 * (g2[..., None] - 0.5) * 2 + 0.12 * (f[..., None] - 0.5)); c *= (1 - seam * (1 - k))[..., None]; save(name, c, nrm(k + 0.35 * g2), 2.0)

def strands(name, base, seed, rows=0, dark=0.5, dens=80, slant=0.0, strength=3.2, tip=(1.12, 1.08, 1.0)):
    """Thatch, reeds: stalks lying down the slope, in overlapping courses."""
    a = noise(dens, 5, seed, 3, 0.6); b = noise(dens * 2, 9, seed + 3, 2); f = noise(7, 5, seed + 5, 4); h = 0.6 * a + 0.4 * b; c = np.array(base)[None, None] * (0.62 + 0.62 * h[..., None]) * (0.86 + 0.28 * f[..., None])
    if rows:
        wob = (noise(24, 2, seed + 8, 3) - 0.5) * 0.35; fy = (Y * rows + wob) % 1.0; sh = np.clip(fy / 0.16, 0, 1); c *= (dark + (1 - dark) * sh)[..., None]; c = mix(c, c * np.array(tip), np.clip((fy - 0.72) / 0.28, 0, 1)); h = h * 0.5 + 0.5 * fy
    save(name, c, nrm(h), strength)

def weave(name, base, seed, n=16, m=None, diag=False):
    x, y = (X, Y) if not diag else ((X + Y) % 1.0, (X - Y) % 1.0); m = m or n; i, j = np.floor(x * n).astype(int), np.floor(y * m).astype(int); fx, fy = (x * n) % 1, (y * m) % 1; o = (i + j) % 2 == 0; h = np.where(o, np.sin(np.pi * fx) * (0.6 + 0.4 * np.sin(np.pi * fy)), np.sin(np.pi * fy) * (0.6 + 0.4 * np.sin(np.pi * fx))); q = R(seed).rand(n * m + 1); tone = np.where(o, q[(j % m) * n % (n * m)], q[(i % n) * 3 % (n * m)]); a = noise(40, seed=seed, oct=2); c = np.array(base)[None, None] * (0.60 + 0.5 * h + 0.10 * tone + 0.08 * a)[..., None]; save(name, c, nrm(h), 2.6)

def tiles(name, bases, rows, cols, seed, kind='barrel', var=0.12, strength=3.4):
    q = R(seed); r = np.floor(Y * rows).astype(int) % rows; off = 0.5 * (r % 2) if kind in ('flat', 'slate') else 0.0; xx = (X * cols + off); i = np.floor(xx).astype(int) % cols; fx = xx % 1; fy = (Y * rows) % 1; b = np.array(bases); pick = b[q.randint(0, len(b), rows * cols)] * (1 + var * (q.rand(rows * cols) - 0.5)[:, None] * 2); c = pick[r * cols + i]; a = noise(20, seed=seed, oct=4)
    if kind == 'barrel':  h = np.where(fx < 0.62, np.sin(np.pi * fx / 0.62), 0.42 - 0.42 * np.sin(np.pi * (fx - 0.62) / 0.38)); sh = 0.52 + 0.56 * h
    elif kind == 'pan':   h = 0.5 + 0.5 * np.sin(TAU * (fx - 0.12)); sh = 0.66 + 0.40 * h
    elif kind == 'asia':  h = np.where(fx < 0.36, np.sin(np.pi * fx / 0.36), 0.18 * np.cos(np.pi * (fx - 0.36) / 0.64 * 2) ** 2); sh = 0.58 + 0.50 * h
    else:                 e = np.minimum(fx, 1 - fx); h = np.clip(e / 0.05, 0, 1) * 0.5; sh = 0.72 + 0.56 * h
    lap = np.clip(fy / 0.10, 0, 1); c = c * (sh * (0.62 + 0.38 * lap) * (0.90 + 0.2 * a))[..., None]; save(name, c, nrm(h * 0.7 + 0.35 * fy), strength)

TAU = math.tau


def main():
    os.makedirs(OUT, exist_ok=True)
    plaster('plaster', (0.95, 0.93, 0.88), 4); plaster('limewash', (0.88, 0.87, 0.82), 14, 0.05); plaster('ochre', (0.86, 0.68, 0.40), 24); plaster('pinkwash', (0.86, 0.62, 0.52), 34); plaster('bluewash', (0.62, 0.74, 0.84), 44); plaster('greywash', (0.74, 0.73, 0.70), 54); plaster('redwash', (0.68, 0.30, 0.22), 64); plaster('stucco', (0.87, 0.83, 0.74), 74, 0.16); plaster('stuccored', (0.70, 0.24, 0.18), 84, 0.16)
    mud('mud', (0.66, 0.52, 0.37), 3); mud('redclay', (0.62, 0.33, 0.22), 5, False); mud('daub', (0.74, 0.62, 0.46), 6); mud('earth', (0.60, 0.48, 0.34), 7, False)
    masonry('mudbrick', [(0.68, 0.54, 0.38), (0.62, 0.49, 0.34)], 10, 6, 11, 0.12, 0.08, (0.56, 0.44, 0.30))
    masonry('rubble', [(0.62, 0.58, 0.52), (0.55, 0.53, 0.50), (0.70, 0.64, 0.55)], 9, 7, 12, 0.55, 0.10, (0.70, 0.66, 0.58), 1.0, 0.16)
    cells('fieldstone', [(0.52, 0.52, 0.51), (0.60, 0.57, 0.52), (0.44, 0.46, 0.47)], 8, 13, (0.66, 0.63, 0.56))
    masonry('ashlar', [(0.76, 0.72, 0.63), (0.72, 0.68, 0.60)], 7, 4, 14, 0.18, 0.035, (0.60, 0.56, 0.48), var=0.07); masonry('sandstone', [(0.82, 0.66, 0.46), (0.78, 0.61, 0.42)], 7, 4, 15, 0.18, 0.035, (0.62, 0.48, 0.33), var=0.08); masonry('whitestone', [(0.83, 0.81, 0.75), (0.79, 0.77, 0.71)], 7, 4, 16, 0.2, 0.03, (0.74, 0.71, 0.64), var=0.05)
    masonry('ablaq', None or [(1, 1, 1)], 8, 4, 17, 0.0, 0.03, (0.55, 0.50, 0.42), var=0.06, alt=[(0.86, 0.80, 0.68), (0.42, 0.36, 0.33)]); masonry('ablaqred', [(1, 1, 1)], 8, 4, 18, 0.0, 0.03, (0.60, 0.50, 0.42), var=0.06, alt=[(0.88, 0.80, 0.66), (0.66, 0.36, 0.26)])
    masonry('granite', [(0.60, 0.61, 0.62), (0.55, 0.56, 0.58), (0.65, 0.65, 0.64)], 6, 4, 19, 0.3, 0.045, (0.48, 0.48, 0.47), 0.4, 0.09); cells('coralrag', [(0.76, 0.72, 0.62), (0.70, 0.65, 0.55), (0.80, 0.77, 0.69)], 11, 21, (0.72, 0.68, 0.58), 0.08, 2.4)
    cells('incastone', [(0.58, 0.55, 0.51), (0.53, 0.51, 0.48), (0.62, 0.58, 0.53)], 5, 22, (0.34, 0.32, 0.29), 0.08, 2.6, 0.022, 1.2, 0.30); masonry('basalt', [(0.30, 0.31, 0.33), (0.36, 0.36, 0.37), (0.25, 0.26, 0.28)], 11, 2, 23, 0.5, 0.09, (0.14, 0.14, 0.14), 0.5, 0.14); masonry('laterite', [(0.62, 0.35, 0.22), (0.56, 0.30, 0.19)], 7, 4, 24, 0.12, 0.05, (0.42, 0.24, 0.16), var=0.1, rough=0.2)
    for nm, b, j, s in (('brick', [(0.66, 0.31, 0.21), (0.60, 0.27, 0.18), (0.71, 0.36, 0.24)], (0.78, 0.72, 0.62), 31), ('brickdark', [(0.46, 0.20, 0.15), (0.38, 0.17, 0.14), (0.52, 0.25, 0.18)], (0.66, 0.60, 0.52), 32), ('brickyellow', [(0.80, 0.68, 0.46), (0.75, 0.62, 0.41), (0.84, 0.73, 0.52)], (0.72, 0.68, 0.58), 33), ('brickpink', [(0.78, 0.50, 0.38), (0.72, 0.44, 0.33), (0.82, 0.56, 0.44)], (0.80, 0.70, 0.58), 34), ('brickgrey', [(0.50, 0.52, 0.53), (0.45, 0.47, 0.49), (0.55, 0.56, 0.56)], (0.72, 0.71, 0.68), 35)): masonry(nm, b, 20, 8, s, 0.05, 0.11, j, var=0.09)
    for nm, b, s in (('wood', (0.50, 0.33, 0.19), 41), ('wooddark', (0.30, 0.20, 0.13), 42), ('woodgrey', (0.56, 0.52, 0.46), 43), ('woodpale', (0.74, 0.58, 0.38), 44), ('woodred', (0.50, 0.24, 0.15), 45), ('tarred', (0.17, 0.14, 0.12), 46)): timber(nm, b, s)
    f = (Y * 8) % 1; h = np.sin(np.pi * f) ** 0.7; g = noise(3, 60, 120, 4, 0.6); save('logwall', np.array((0.52, 0.38, 0.25))[None, None] * ((0.42 + 0.62 * h) * (0.86 + 0.3 * g))[..., None], h, 3.6)
    for nm, b, s_ in (('boardsv', (0.56, 0.46, 0.34), 121), ('boardsred', (0.50, 0.24, 0.15), 122), ('boardsfalu', (0.56, 0.17, 0.12), 123), ('boardsochre', (0.78, 0.58, 0.28), 124), ('boardstar', (0.24, 0.18, 0.14), 125), ('boardsgrey', (0.58, 0.55, 0.50), 126)):
        q = R(s_); k = np.floor(X * 8).astype(int); br = 1 + 0.18 * (q.rand(8) - 0.5) * 2; fx = (X * 8) % 1; e = np.clip(np.minimum(fx, 1 - fx) / 0.05, 0, 1); g = noise(64, 3, s_, 4, 0.6); save(nm, np.array(b)[None, None] * (br[k] * (0.86 + 0.28 * g) * (0.45 + 0.55 * e))[..., None], e + 0.3 * g, 2.4)
    idm, d_, k_ = courses(9, 5, 130, 0.12, 0.10, 0.0); a = noise(18, seed=131, oct=5, per=0.6); r_ = np.floor(Y * 9).astype(int); brick = (r_ % 3 != 0); kk, dd, bb = courses(27, 8, 132, 0.05, 0.12); c = np.where(brick[..., None], np.array((0.80, 0.76, 0.66)) * (0.9 + 0.2 * R(5).rand(200)[idm % 200])[..., None], np.array((0.66, 0.34, 0.24)) * (0.9 + 0.2 * R(6).rand(400)[kk % 400])[..., None]); m_ = np.where(brick, k_, bb); save('ablaqtr', mix(np.ones((N, N, 3)) * (0.78, 0.73, 0.64), c * (0.92 + 0.16 * a[..., None]), m_), nrm(m_ + 0.3 * a), 2.6)
    a = noise(26, seed=133, oct=5, per=0.8); b = noise(60, 40, 134, 3); save('leafy', col((0.30, 0.42, 0.18), nrm(a * 0.6 + b * 0.6), 0.75), nrm(a + b), 4.0)
    timber('boards', (0.58, 0.42, 0.27), 47, 8); timber('door', (0.36, 0.22, 0.13), 48, 4, 0.12, 0.8)
    for nm, b, s in (('carved', (0.52, 0.34, 0.19), 51), ('carvedteak', (0.38, 0.22, 0.12), 52)):
        u, v = (X * 4) % 1 - 0.5, (Y * 4) % 1 - 0.5; r = np.hypot(u, v); t = np.arctan2(v, u); h = np.clip(np.cos(8 * t) * 0.25 + 0.32 - r, 0, 0.12) * 6 + np.clip(0.05 - np.abs(r - 0.42), 0, 0.05) * 12 + np.clip(0.09 - r, 0, 0.09) * 8; e = np.minimum(np.abs(u - 0.5), np.abs(v - 0.5)); e = np.minimum(e, np.minimum(np.abs(u + 0.5), np.abs(v + 0.5))); h += (e < 0.04) * 0.9; h = blur(np.clip(h, 0, 1), 1.2); save(nm, np.array(b)[None, None] * (0.52 + 0.72 * h + 0.14 * noise(30, 6, s))[..., None], h, 3.0)
    a = noise(18, 5, 61, 5, 0.6); save('bark', col((0.40, 0.30, 0.22), a, 0.5), a, 4.0); a = noise(6, 5, 62, 5, 0.6); save('elmbark', mix(col((0.46, 0.37, 0.28), a, 0.4), np.full((N, N, 3), 0.18), np.clip(1 - np.minimum((Y * 3) % 1, 1 - (Y * 3) % 1) / 0.03, 0, 1)), a, 4.0)
    a = noise(5, 40, 63, 4); s = (noise(8, 48, 64, 2) > 0.74) * 1.0; save('birchbark', mix(col((0.86, 0.80, 0.70), a, 0.10), np.ones((N, N, 3)) * (0.32, 0.25, 0.20), blur(s, 0.8) * 0.8), a, 1.5)
    f = (X * 14) % 1; h = np.sin(np.pi * f) ** 0.6; kn = np.clip(1 - np.abs(((Y * 3 + R(5).rand(14)[np.floor(X * 14).astype(int) % 14]) % 1) - 0.5) / 0.025, 0, 1); save('bamboo', np.array((0.78, 0.68, 0.40))[None, None] * (0.45 + 0.6 * h - 0.2 * kn + 0.12 * noise(30, 4, 65))[..., None], h + 0.3 * kn, 3.0)
    weave('weave', (0.88, 0.74, 0.46), 66, 12, 12, True); weave('weavedark', (0.62, 0.46, 0.29), 67, 12, 12, True); weave('reedmat', (0.84, 0.74, 0.50), 68, 8, 36); weave('tatami', (0.76, 0.74, 0.50), 69, 4, 60); weave('wattle', (0.56, 0.42, 0.28), 70, 8, 22)
    strands('reeds', (0.78, 0.68, 0.44), 71, 0, dens=44); strands('palmwall', (0.72, 0.60, 0.36), 72, 3, 0.55, 30); a = noise(4, seed=73, oct=5); save('hide', col((0.66, 0.50, 0.36), a, 0.22), a, 1.4)
    strands('thatch', (0.74, 0.62, 0.40), 81, 4); strands('thatchdark', (0.46, 0.38, 0.28), 82, 4); strands('thatchgold', (0.86, 0.70, 0.38), 83, 4); strands('palmthatch', (0.62, 0.53, 0.35), 84, 6, 0.42, 48); strands('grassthatch', (0.66, 0.60, 0.38), 85, 3, 0.6, 64); strands('cypressbark', (0.42, 0.32, 0.24), 86, 9, 0.45, 40)
    a = noise(10, seed=87, oct=6, per=0.7); b = noise(60, seed=88, oct=3); save('turf', mix(col((0.42, 0.50, 0.22), a, 0.35), np.ones((N, N, 3)) * (0.60, 0.58, 0.30), np.clip((b - 0.55) * 3, 0, 1) * 0.6), nrm(a + b), 3.0)
    tiles('rooftile', [(0.78, 0.38, 0.22), (0.72, 0.33, 0.19), (0.84, 0.45, 0.27)], 8, 10, 91); tiles('rooftileold', [(0.72, 0.46, 0.32), (0.64, 0.40, 0.28), (0.78, 0.56, 0.40), (0.60, 0.50, 0.40)], 8, 10, 92); tiles('pantile', [(0.74, 0.34, 0.20), (0.68, 0.30, 0.18)], 8, 9, 93, 'pan'); tiles('flattile', [(0.62, 0.32, 0.21), (0.55, 0.28, 0.19), (0.67, 0.38, 0.26)], 10, 10, 94, 'flat')
    tiles('slate', [(0.36, 0.40, 0.46), (0.32, 0.35, 0.41), (0.42, 0.45, 0.50)], 9, 7, 95, 'slate', 0.14, 2.4); tiles('stoneslate', [(0.52, 0.51, 0.47), (0.46, 0.46, 0.43), (0.58, 0.55, 0.49)], 7, 5, 96, 'slate', 0.16, 3.0); tiles('shingle', [(0.52, 0.45, 0.37), (0.48, 0.42, 0.35), (0.55, 0.48, 0.40)], 10, 12, 97, 'flat', 0.08, 2.4)
    tiles('tilegrey', [(0.42, 0.44, 0.46), (0.38, 0.40, 0.42)], 9, 9, 98, 'asia'); tiles('tilegreen', [(0.20, 0.44, 0.34), (0.17, 0.39, 0.31)], 9, 9, 99, 'asia'); tiles('tileyellow', [(0.86, 0.62, 0.20), (0.80, 0.56, 0.17)], 9, 9, 100, 'asia')
    e = np.minimum((X * 4) % 1, 1 - (X * 4) % 1); r = np.clip(1 - e / 0.06, 0, 1); a = noise(8, 5, 101, 5); save('lead', col((0.56, 0.58, 0.60), a, 0.14) * (1 + 0.16 * r)[..., None], r, 2.0)
    masonry('slab', [(0.66, 0.63, 0.57), (0.61, 0.59, 0.54)], 4, 3, 102, 0.2, 0.03, (0.46, 0.44, 0.40), var=0.08); idm = (np.floor(X * 4) + np.floor(Y * 4)).astype(int) % 2; e = np.minimum(np.minimum((X * 4) % 1, 1 - (X * 4) % 1), np.minimum((Y * 4) % 1, 1 - (Y * 4) % 1)); k = np.clip(e / 0.03, 0, 1); a = noise(12, seed=103); save('tilefloor', np.where(idm[..., None] == 0, (0.70, 0.40, 0.28), (0.78, 0.52, 0.36)) * (0.9 + 0.2 * a[..., None]) * (0.7 + 0.3 * k[..., None]), k, 1.6)
    cells('pebbles', [(0.60, 0.58, 0.54), (0.50, 0.50, 0.49), (0.70, 0.66, 0.58)], 16, 104, (0.42, 0.38, 0.32), 0.18, 3.0); cells('coralgravel', [(0.78, 0.75, 0.67), (0.72, 0.68, 0.60)], 26, 105, (0.62, 0.58, 0.49), 0.10, 2.0)
    save('trimstone', col((0.84, 0.80, 0.71), noise(10, seed=106, oct=5), 0.09), noise(10, seed=106, oct=5), 1.2)
    u, v = (X * 8) % 1 - 0.5, (Y * 8) % 1 - 0.5; u2, v2 = (X * 8 + 0.5) % 1 - 0.5, (Y * 8 + 0.5) % 1 - 0.5; line = np.minimum(np.abs(np.abs(u) + np.abs(v) - 0.5), 1); k = np.clip((line - 0.03) / 0.03, 0, 1); q = R(107).rand(200); save('glaze', np.array((0.60, 0.72, 0.68))[None, None] * (0.25 + 0.75 * k)[..., None], k, 1.0)
    r = np.hypot((X * 4) % 1 - 0.5, (Y * 4) % 1 - 0.5); t = np.arctan2((Y * 4) % 1 - 0.5, (X * 4) % 1 - 0.5); star = r < 0.30 + 0.09 * np.cos(8 * t); ring = np.abs(r - (0.34 + 0.09 * np.cos(8 * t))) < 0.03; c = np.where(star[..., None], (0.16, 0.36, 0.58), (0.86, 0.88, 0.84)); c = np.where(ring[..., None], (0.20, 0.54, 0.52), c); e = np.minimum(np.minimum((X * 4) % 1, 1 - (X * 4) % 1), np.minimum((Y * 4) % 1, 1 - (Y * 4) % 1)); save('bluetile', c * (0.75 + 0.25 * np.clip(e / 0.02, 0, 1))[..., None], np.clip(e / 0.02, 0, 1), 0.8)
    from materials import MATS
    need = {d['tex'] for d in MATS.values() if d.get('tex')}; have = {f[:-5] for f in os.listdir(OUT) if f.endswith('.webp')}; print('missing', need - have, 'relief missing', {d['tex'] for d in MATS.values() if d.get('n') and d['tex'] + '_n' not in have}, 'files', len(have), 'kB', sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith('.webp')) // 1024)
main()
