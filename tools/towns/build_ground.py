"""
Cape & Crown — the ground of towns on foot (Stage 2.26): tiling textures for shaders/town_street.gdshader.

    python tools/towns/build_ground.py     -> godot/assets/towns/ground/streets.webp (colour, with the height in alpha), streets_n.webp (normals)

Five layers one under another, imported as a texture array (the .import files say so: keep them), in this order:

cobble  water-worn stones set close, as the streets of Lisbon were from the 1480s on          slab    dressed granite in uneven courses (the Rua Nova)
flag    big worn limestone flags (church squares, the edges of open squares)                  earth   trodden earth: pebbles, dust, old puddles
grass   rough grass, thin and worn in places
Every texture repeats without a seam; how many metres one covers is in the shader.
"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'towns', 'ground'); os.makedirs(OUT, exist_ok=True)
N = 1024
blur = lambda a, s: gaussian_filter(a, s, mode='wrap')
def noise(cells, seed, octaves=4, p=0.5):
    r = np.random.default_rng(seed); out = np.zeros((N, N)); amp = 1; tot = 0
    for o in range(octaves):
        c = min(N, cells * 2 ** o); g = r.random((c, c)); y, x = np.mgrid[0:N, 0:N] * c / N; i, j = y.astype(int), x.astype(int); fy, fx = y - i, x - j; fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        i2, j2 = (i + 1) % c, (j + 1) % c; out += amp * ((g[i, j] * (1 - fx) + g[i, j2] * fx) * (1 - fy) + (g[i2, j] * (1 - fx) + g[i2, j2] * fx) * fy); tot += amp; amp *= p
    return out / tot
SHEETS = [[], []]
def save(name, rgb, h, strength):
    h = np.clip(h, 0, 1); SHEETS[0].append((np.dstack([np.clip(rgb, 0, 1), h]) * 255 + .5).astype(np.uint8))
    s = blur(h, 0.8); dx = (np.roll(s, -1, 1) - np.roll(s, 1, 1)) * strength; dy = (np.roll(s, -1, 0) - np.roll(s, 1, 0)) * strength; n = np.dstack([-dx, dy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    SHEETS[1].append(((n * .5 + .5) * 255 + .5).astype(np.uint8)); print(name)
def cells(pts, squash=1.0):
    """For each pixel: nearest stone, distance to it, distance to the edge between it and the next."""
    k = len(pts); T = np.concatenate([pts + np.array([a, b]) for a in (-1, 0, 1) for b in (-1, 0, 1)]); y, x = np.mgrid[0:N, 0:N] / N; q = np.stack([x.ravel(), y.ravel()], 1) + 0.5 / N; d, i = cKDTree(T).query(q, k=2)
    a, b = T[i[:, 0]], T[i[:, 1]]; m = (a + b) / 2; e = np.abs(((q - m) * (b - a)).sum(1)) / np.linalg.norm(b - a, axis=1)
    return (i[:, 0] % k).reshape(N, N), d[:, 0].reshape(N, N), e.reshape(N, N)
def relax(n, seed, it=6, jit=0.5):
    r = np.random.default_rng(seed); g = int(np.sqrt(n)); p = (np.stack(np.meshgrid(np.arange(g), np.arange(g)), -1).reshape(-1, 2).astype(float) + 0.5); p[:, 0] += 0.5 * (p[:, 1].astype(int) % 2); p += (r.random(p.shape) - 0.5) * 2 * jit * 0.62; return (p / g) % 1.0

def cobble():
    p = relax(26 * 26, 5, jit=0.55); r = np.random.default_rng(1); i, d, e = cells(p); s = 1 / 26
    dome = np.clip(e / (s * 0.30), 0, 1); dome = 1 - (1 - dome) ** 2.2; size = 0.80 + 0.20 * r.random(len(p)); h = dome * size[i] * 0.86 + 0.04 * noise(60, 2)
    hue = np.array([(0.60, 0.56, 0.50), (0.52, 0.50, 0.48), (0.66, 0.60, 0.51), (0.46, 0.44, 0.43), (0.58, 0.50, 0.43), (0.70, 0.66, 0.58)]); c = hue[r.integers(0, 6, len(p))] * (0.90 + 0.18 * r.random((len(p), 1)))
    rgb = c[i] * (0.86 + 0.22 * noise(48, 3)[..., None]) * (0.62 + 0.42 * dome[..., None] ** 0.7); dirt = np.array((0.36, 0.30, 0.22)) * (0.8 + 0.4 * noise(30, 4)[..., None]); k = np.clip((0.40 - dome) / 0.40, 0, 1)[..., None] ** 0.8
    moss = np.clip((noise(6, 8, 3) - 0.56) * 6, 0, 1)[..., None] * k * 0.55; rgb = rgb * (1 - k) + dirt * k; rgb = rgb * (1 - moss) + np.array((0.33, 0.38, 0.20)) * moss
    save('cobble', rgb, h, 9.0)

def courses(rows, wmin, wmax, seed, joint, rough):
    """Stones in courses: index, and distance to the stone's edge in texture units."""
    r = np.random.default_rng(seed); hs = r.uniform(0.85, 1.15, rows); hs = hs / hs.sum(); ys = np.concatenate([[0], np.cumsum(hs)]); y, x = np.mgrid[0:N, 0:N] / N; w = (noise(9, seed + 1, 3) - 0.5) * rough; w2 = (noise(9, seed + 2, 3) - 0.5) * rough; y = (y + w) % 1; x = (x + w2) % 1
    idx = np.zeros((N, N), int); e = np.zeros((N, N)); n = 0
    for k in range(rows):
        cuts = [0.0]; 
        while cuts[-1] < 1 - wmax * 1.3: cuts.append(cuts[-1] + r.uniform(wmin, wmax))
        cuts = np.array(cuts); off = r.random(); xx = (x + off) % 1; m = (y >= ys[k]) & (y < ys[k + 1]); j = np.searchsorted(cuts, xx, 'right') - 1; hi = np.append(cuts[1:], 1.0)
        ee = np.minimum(np.minimum(xx - cuts[j], hi[j] - xx), np.minimum(y - ys[k], ys[k + 1] - y)); idx[m] = n + j[m]; e[m] = ee[m]; n += len(cuts)
    return idx, e, n

def slab():
    i, e, n = courses(9, 0.13, 0.24, 11, 0.004, 0.010); r = np.random.default_rng(12); edge = np.clip(e / 0.011, 0, 1); lev = r.random(n) * 0.16
    speck = np.random.default_rng(3).random((N, N)); speck = blur(speck, 0.9); speck = (speck - speck.mean()) / speck.std(); wear = noise(7, 14, 4)
    h = (1 - (1 - edge) ** 2) * (0.74 + lev[i]) + 0.05 * wear + 0.012 * speck; tone = np.array([(0.66, 0.63, 0.58), (0.60, 0.58, 0.55), (0.70, 0.65, 0.57), (0.56, 0.55, 0.54)])[r.integers(0, 4, n)] * (0.92 + 0.14 * r.random((n, 1)))
    rgb = tone[i] * (0.88 + 0.20 * wear[..., None] + 0.028 * speck[..., None]) * (0.80 + 0.20 * np.clip(e / 0.03, 0, 1)[..., None]); k = (1 - np.clip(e / 0.0062, 0, 1))[..., None]; rgb = rgb * (1 - k) + np.array((0.30, 0.26, 0.20)) * k
    crack = np.clip(1 - np.abs(noise(5, 21, 5) - 0.5) / 0.006, 0, 1) * (noise(4, 22, 2) > 0.60) * (edge > 0.9); rgb *= 1 - 0.35 * crack[..., None]; h -= 0.10 * crack
    save('slab', rgb, h, 7.0)

def flag():
    i, e, n = courses(5, 0.18, 0.34, 31, 0.004, 0.006); r = np.random.default_rng(32); edge = np.clip(e / 0.007, 0, 1); lev = r.random(n) * 0.10; wear = noise(6, 34, 5); pit = np.clip((noise(70, 35, 2) - 0.68) * 5, 0, 1)
    h = (1 - (1 - edge) ** 2) * (0.78 + lev[i]) + 0.07 * wear - 0.06 * pit; tone = np.array([(0.80, 0.75, 0.65), (0.76, 0.72, 0.64), (0.84, 0.78, 0.67), (0.73, 0.68, 0.60)])[r.integers(0, 4, n)] * (0.94 + 0.10 * r.random((n, 1)))
    rgb = tone[i] * (0.86 + 0.24 * wear[..., None]) * (1 - 0.16 * pit[..., None]) * (0.84 + 0.16 * np.clip(e / 0.025, 0, 1)[..., None]); k = (1 - np.clip(e / 0.0045, 0, 1))[..., None]; rgb = rgb * (1 - k) + np.array((0.36, 0.32, 0.24)) * k
    save('flag', rgb, h, 6.0)

def earth():
    a = noise(5, 41, 6, 0.55); b = noise(18, 42, 5); h = 0.35 + 0.30 * a + 0.16 * b; rgb = np.array((0.60, 0.48, 0.34)) * (0.74 + 0.36 * a[..., None] + 0.16 * (b[..., None] - 0.5)); r = np.random.default_rng(43)
    for (cnt, rad, seed) in ((900, 0.0036, 44), (240, 0.0065, 45), (50, 0.011, 46)):                       # the stones in it
        p = np.random.default_rng(seed).random((cnt, 2)); i, d, _ = cells(p); rr = rad * (0.55 + 0.75 * r.random(cnt)); q = np.clip(1 - (d / rr[i]) ** 2, 0, 1); m = (q > 0)[..., None]; col = np.array([(0.62, 0.57, 0.49), (0.53, 0.50, 0.46), (0.70, 0.63, 0.52)])[r.integers(0, 3, cnt)] * (0.88 + 0.2 * r.random((cnt, 1))); rgb = np.where(m, col[i] * (0.72 + 0.34 * np.sqrt(q))[..., None], rgb); h = h + 0.24 * np.sqrt(q) * (rad / 0.0065) ** 0.5
        sh = np.clip(blur((q > 0).astype(float), 2.2) - (q > 0), 0, 1)[..., None]; rgb *= 1 - 0.35 * sh
    damp = np.clip((noise(4, 48, 4) - 0.60) * 5, 0, 1)[..., None]; rgb = rgb * (1 - 0.22 * damp); save('earth', rgb, h, 7.0)

def grass():
    r = np.random.default_rng(51); g = np.zeros((N, N)); base = noise(7, 52, 5); col = np.zeros((N, N, 3)); col[:] = np.array((0.34, 0.36, 0.17)); col *= (0.7 + 0.5 * base[..., None]); h = 0.25 * base
    n = 26000; xs, ys = r.random(n) * N, r.random(n) * N; an = r.normal(-np.pi / 2, 0.55, n); ln = r.uniform(9, 26, n); sh = r.random(n); tone = np.array([(0.42, 0.50, 0.20), (0.34, 0.45, 0.17), (0.52, 0.54, 0.25), (0.60, 0.56, 0.32)])[r.choice(4, n, p=[.4, .35, .17, .08])]
    order = np.argsort(sh)
    for t in np.linspace(0, 1, 22):                                                          # short strokes, the taller ones over the others
        px = (xs + np.cos(an) * ln * t + 3 * np.sin(sh * 9) * t * t) % N; py = (ys + np.sin(an) * ln * t) % N; z = 0.30 + 0.62 * sh * (0.35 + 0.65 * t)
        for dx in (0, 1):
            j = (px.astype(int) + dx) % N; i = py.astype(int); up = z > h[i, j]; o = order[up[order]]; h[i[o], j[o]] = z[o]; col[i[o], j[o]] = tone[o] * (0.55 + 0.55 * t) * (0.82 + 0.3 * base[i[o], j[o]][:, None])
    bare = np.clip((noise(6, 57, 4) - 0.62) * 7, 0, 1)[..., None]; col = col * (1 - 0.7 * bare) + np.array((0.50, 0.41, 0.28)) * 0.7 * bare; save('grass', np.dstack([blur(col[..., k], 0.5) for k in range(3)]), blur(h, 0.6), 4.0)

for f in (cobble, slab, flag, earth, grass): f()
Image.fromarray(np.concatenate(SHEETS[0]), 'RGBA').save(os.path.join(OUT, 'streets.webp'), quality=92, method=6, exact=True)
Image.fromarray(np.concatenate(SHEETS[1]), 'RGB').save(os.path.join(OUT, 'streets_n.webp'), quality=94, method=6)
IMPORT = '''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://assets/towns/ground/%s.webp"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal=1
slices/vertical=5
'''
for n in ('streets', 'streets_n'):
    f = os.path.join(OUT, n + '.webp.import')
    if not os.path.exists(f): open(f, 'w').write(IMPORT % n)
