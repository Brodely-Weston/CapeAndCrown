#!/usr/bin/env python3
"""Stage 2.68: the land on the chart (the minimap, the World Map, the loading screen) painted as an atlas would have it: sand for the deserts, deep green for the forests of the tropics, dark for those of the
north, bare grey-green for the tundra, brown shaded ranges where the mountains are. Only the picture: the land one sails past is untouched, and so are the chart's coast lines, its water and its ice.
    python3 tools/terrain/paint_chart.py [picture to start from]          -> godot/assets/textures/world_map.png
Run it after build_terrain.py, which draws the plain chart (its land green and brown, one pixel to 60 m)."""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
Image.MAX_IMAGE_PIXELS = None
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'); OUT = os.path.join(ROOT, 'godot/assets/textures/world_map.png')
P = 25.0                                    # pixels to a degree
SAND, STEPPE, SAVANNA, JUNGLE, MED, WOOD, TAIGA, TUNDRA = range(8)
COL = np.array([(222, 196, 142), (196, 184, 124), (178, 178, 104), (88, 138, 78), (164, 172, 106), (122, 158, 92), (98, 134, 96), (164, 168, 142)], float)
# what a parallel would have, by itself: [degrees from the equator, which]
BANDS = [(0, JUNGLE), (7, JUNGLE), (12, SAVANNA), (19, SAVANNA), (25, STEPPE), (33, STEPPE), (38, MED), (43, WOOD), (54, WOOD), (60, TAIGA), (66, TAIGA), (71, TUNDRA), (90, TUNDRA)]
# and what is otherwise: which, longitude, latitude, how far east and west, how far north and south, how much
SPOTS = [(SAND, -3, 23, 15, 6, 3), (SAND, 20, 23, 15, 7, 3), (SAND, 30, 25, 6, 6, 3), (SAND, 47, 22, 9, 8, 3), (SAND, 41, 29, 6, 4, 2), (SAND, 56, 32, 6, 4, 2), (SAND, 63, 28, 5, 3, 2), (SAND, 71, 27, 4, 3, 2.5), (SAND, 60, 41, 9, 4, 2.4), (SAND, 83, 39, 7, 2.6, 3), (SAND, 102, 42, 11, 3.5, 2.6),
         (STEPPE, 50, 47, 12, 3, 2), (STEPPE, 70, 49, 14, 3, 2), (STEPPE, 112, 46, 8, 4, 1.6), (STEPPE, 90, 33, 11, 3.5, 2.2), (SAND, 126, -25, 11, 5.5, 2.6), (STEPPE, 134, -26, 16, 8, 1.6), (SAVANNA, 134, -15, 10, 3, 2), (WOOD, 149, -34, 4, 6, 2), (WOOD, 146, -42, 3, 2, 2),
         (SAND, 15, -24, 3.2, 6, 3), (STEPPE, 22, -24, 6, 5, 2), (STEPPE, 46, 6, 5, 6, 2.4), (SAND, -70, -23, 1.8, 6, 3), (STEPPE, -69, -44, 3.5, 6, 2.6), (WOOD, -73, -44, 1.6, 6, 3), (SAVANNA, -44, -10, 5, 6, 2), (JUNGLE, -62, -4, 13, 8, 2), (JUNGLE, -50, -24, 5, 5, 1.6), (SAVANNA, -52, -15, 6, 5, 1.4), (STEPPE, -63, -34, 5, 5, 1.5),
         (SAND, -113, 32, 5, 4, 2.6), (STEPPE, -105, 38, 8, 9, 1.8), (STEPPE, -103, 27, 4, 4, 1.6), (WOOD, -85, 35, 9, 7, 2.6), (WOOD, -122, 45, 3, 6, 2), (TAIGA, -95, 55, 25, 4, 1.4), (TUNDRA, -100, 66, 25, 3.5, 2), (JUNGLE, -90, 16, 6, 3.5, 2), (JUNGLE, -76, 20, 9, 3, 2),
         (JUNGLE, 21, 0, 10, 6, 2), (SAVANNA, 34, -3, 5, 8, 2.2), (SAVANNA, 28, -14, 9, 5, 1.6), (JUNGLE, 49, -18, 1.6, 7, 2), (JUNGLE, 75.5, 13, 1.6, 7, 2.4), (SAVANNA, 78, 19, 5, 5, 1.6), (JUNGLE, 91, 24, 4, 4, 2.4), (JUNGLE, 102, 14, 9, 9, 2.4), (JUNGLE, 113, 26, 9, 5, 2.4), (WOOD, 114, 35, 7, 4, 2), (WOOD, 128, 40, 8, 6, 2), (WOOD, 138, 36, 5, 4, 2.4), (JUNGLE, 125, 2, 22, 14, 2),
         (WOOD, 172, -41, 6, 6, 3), (WOOD, 4, 47, 8, 5, 1.8), (WOOD, -3, 54, 6, 5, 2), (MED, -5, 39, 5, 4, 2), (MED, 14, 41, 5, 4, 1.8), (MED, 30, 38, 9, 3, 1.8), (WOOD, -8, 43, 3, 1.2, 2), (MED, -3, 34.5, 8, 1.8, 2.6), (TUNDRA, 15, 69, 9, 2.4, 1.6), (TUNDRA, -19, 65, 4, 2, 3), (TAIGA, 95, 60, 40, 5, 1.2), (TUNDRA, 105, 70, 45, 2.6, 2)]
# the ranges: how high, how broad (degrees), and their line
RANGES = [(1.0, 1.7, [(73, 36), (78, 32), (84, 28.6), (90, 28), (96, 29)]), (.75, 2.6, [(78, 36), (86, 35), (94, 34), (100, 32)]), (.8, 1.2, [(70, 36), (74, 39), (80, 42), (88, 43.5)]), (.6, 1.4, [(86, 49), (92, 51), (100, 51), (110, 53)]), (.5, 1.5, [(100, 27), (102, 23), (104, 20), (107, 15)]), (.5, 1.0, [(97, 22), (98, 16), (99, 10), (102, 4)]),
          (.95, 1.3, [(-73, 8), (-76, 3), (-78.5, -3), (-76.5, -10), (-70, -16), (-67, -22), (-69.5, -30), (-71, -38), (-73, -47), (-71, -54)]), (.7, 1.8, [(-150, 63), (-138, 60), (-128, 54), (-119, 49), (-112, 44), (-107, 38), (-106, 33), (-105, 27), (-101, 21), (-97, 17.5), (-91, 15), (-85, 10.5), (-81, 8.6)]), (.6, .9, [(-123, 49), (-121.5, 43), (-119.5, 37.5), (-116, 32), (-112.5, 27)]), (.4, 1.0, [(-86, 34), (-81, 37), (-76, 41), (-71, 45), (-66, 48.5)]),
          (.8, .8, [(6.5, 44.3), (7.5, 46), (10.5, 46.7), (14, 47)]), (.45, .55, [(9, 44.4), (12, 43.3), (14, 42), (16, 40)]), (.6, .5, [(-1.6, 43), (1, 42.6), (2.8, 42.4)]), (.4, .6, [(-7, 42.8), (-4, 43)]), (.4, .6, [(-6, 40.3), (-3.6, 41)]), (.5, .5, [(-5.2, 36.9), (-3.2, 37.1), (-1.8, 38)]), (.55, .8, [(-9, 30.6), (-5, 32.5), (0, 34.2), (5, 36), (9, 36)]), (.4, .7, [(18, 49.3), (23, 48.6), (25.5, 46), (22.5, 45.2)]), (.5, .7, [(15.5, 44.8), (19, 42.6), (21, 40), (22.3, 38)]),
          (.6, 1.0, [(6.5, 60), (8, 62), (13, 65), (17, 68), (22, 69.5)]), (.8, .7, [(38, 43.8), (43, 42.8), (48, 41.2)]), (.6, 1.0, [(30, 37), (36, 37.6), (42, 38.6), (46, 35.5), (51, 31), (55, 28.5)]), (.55, .8, [(49, 36.6), (53, 36), (59, 37)]), (.45, .9, [(59, 52), (59.5, 58), (61, 64), (66, 68)]), (.6, .8, [(68, 35), (70, 31)]), (.45, .8, [(43.5, 13.5), (42.5, 18), (39, 24), (36, 28.5)]), (.8, 1.4, [(38, 14.5), (39, 10), (37, 7)]),
          (.6, 1.0, [(30, 1), (29, -4), (33.5, -9.5)]), (.55, .9, [(36.5, 0), (36, -4), (35, -9)]), (.6, .9, [(31, -24), (29.3, -29), (26, -31.6), (20.5, -33.5)]), (.4, .8, [(47, -15), (47, -20), (46.4, -23)]), (.4, .8, [(74, 20), (75, 14), (77, 9)]), (.45, 1.0, [(16.5, 21), (18, 19.6)]), (.45, 1.1, [(5, 23.5), (8, 23)]), (.35, 1.0, [(10, 6.5), (13, 8)]), (.45, 1.0, [(146, -17), (149, -23), (152, -29), (149, -35), (146.5, -37)]),
          (.8, 1.0, [(133, -3), (138, -4), (143, -5.8), (147, -8.5)]), (.6, .5, [(95.5, 5), (99, 1), (101.5, -2.5), (104.5, -5.4), (108, -7.3), (112, -7.8), (116, -8.4)]), (.5, 1.2, [(110, 1), (115, 4), (117, 6)]), (.6, .6, [(137, 35.4), (138.5, 36.5), (140.5, 39.5)]), (.6, .6, [(167.5, -45), (170.5, -43), (173, -41.6)]), (.5, 1.0, [(129, 57), (138, 60), (146, 63), (158, 66), (170, 67)]), (.5, .6, [(157, 52), (160, 57)]), (.45, .5, [(-4.8, 57.2), (-3.6, 56.9)]), (.35, .5, [(128, 41), (128.6, 37.5)]),
          (.45, .7, [(120.5, 23.8), (121.2, 23)]), (.45, .6, [(121, 17.5), (121, 16)]), (.4, 1.6, [(-44, -20), (-48, -26)]), (.4, .8, [(-62, 5.5), (-66, 3.5)]), (.5, .8, [(-19, 64.4), (-16, 64.6)]), (.35, .6, [(-76, 20.1), (-71, 18.9)])]


def noise(h, w, lo, slope, seed):
    r = np.random.default_rng(seed); fy = np.fft.fftfreq(h)[:, None] * h; fx = np.fft.rfftfreq(w)[None] * w; k = np.hypot(fx * h / w, fy); a = np.where(k >= lo, np.maximum(k, 1) ** -slope, 0)
    n = np.fft.irfft2(a * np.exp(2j * np.pi * r.random(k.shape)), s=(h, w)); return (n / n.std()).astype('f4')


def main():
    src = np.asarray(Image.open(sys.argv[1] if len(sys.argv) > 1 else OUT).convert('RGB')); H, W = src.shape[:2]; f = src.astype('i2')
    water = (f[..., 2] > f[..., 1] + 12) & (f[..., 2] > f[..., 0] + 30); ice = (f.min(-1) > 205); land = ~water & ~ice; del f
    q = 4; h, w = H // q, W // q; lon = (np.arange(w) + .5) * q / P - 165; lat = 84.8 - (np.arange(h) + .5) * q / P; X, Y = np.meshgrid(lon, lat)
    wx, wy = noise(h, w, 10, 1.7, 1) * 1.3, noise(h, w, 10, 1.7, 2) * 1.0; X, Y = X + wx, Y + wy                    # (no border runs straight)
    A = np.abs(Y); share = np.zeros((h, w, 8), 'f4')
    for (a, i), (b, j) in zip(BANDS, BANDS[1:]):
        t = np.clip((A - a) / (b - a), 0, 1); m = (A >= a) & (A < b); share[..., i] += np.where(m, 1 - t, 0); share[..., j] += np.where(m, t, 0)
    for k, x, y, rx, ry, g in SPOTS:
        d = ((X - x) / rx) ** 2 + ((Y - y) / ry) ** 2; share[..., k] += g * np.exp(-d * d * .8)
    share = share ** 1.6; share /= share.sum(-1, keepdims=True); base = share @ COL
    # the ranges: ridges side by side along their line, lit from the north-west
    high = np.zeros((h, w), 'f4')
    for up, wide, line in RANGES:
        d = np.full((h, w), 1e9)
        for (x0, y0), (x1, y1) in zip(line, line[1:]):
            c = np.cos(np.radians((y0 + y1) / 2)); ax, ay = (x1 - x0) * c, y1 - y0; t = np.clip((((X - x0) * c) * ax + (Y - y0) * ay) / (ax * ax + ay * ay), 0, 1); d = np.minimum(d, np.hypot((X - x0) * c - ax * t, Y - y0 - ay * t))
        high = np.maximum(high, up * np.exp(-(d / wide) ** 2 * 1.1))
    H2, W2 = H // 2, W // 2; big = lambda a, W_=W2, H_=H2: np.asarray(Image.fromarray(a.astype('f4')).resize((W_, H_), Image.BICUBIC))          # (the wash and the hills at half the size: it is a big sheet)
    high = big(high); rough = noise(H2, W2, 60, 1.35, 5); ridge = 1 - np.abs(noise(H2, W2, 90, 1.5, 8)) * .8
    relief = nd.gaussian_filter(high * (1.1 + 1.6 * np.clip(ridge, -.5, 1)) + .05 * rough, .7); gy, gx = np.gradient(relief); shade = np.clip((gx + gy) * 1.1, -.55, .55).astype('f4'); del gx, gy, relief
    m = np.clip(high * 1.15 - .12, 0, .8); snow = np.clip((high * (.7 + .5 * np.clip(ridge, 0, 1)) - .74) * 5, 0, .8); light = (1 + shade) * (1 + .022 * np.clip(rough, -2.5, 2.5)); wash = []
    for i in range(3):
        c = big(base[..., i]); c = c * (1 - m) + (164, 132, 96)[i] * m; c = c * (1 - snow) + (236, 234, 228)[i] * snow; wash.append(np.clip(c * light, 0, 255).astype('u1'))
    del high, rough, ridge, shade, m, snow, light, share, base
    wash = np.asarray(Image.fromarray(np.stack(wash, -1)).resize((W, H), Image.BICUBIC)); grain = np.clip(noise(1024, 1024, 60, .8, 6), -2.5, 2.5) * .012
    # drawn round with ink, and paler for a little way within
    dist = nd.distance_transform_edt(~water).astype('f4'); out = src.copy()
    for y in range(0, H, 256):
        d = dist[y:y + 256]; n = d.shape[0]; g = np.tile(grain, (1, W // 1024 + 1))[np.arange(y, y + n) % 1024][:, :W]; col = wash[y:y + 256].astype('f4') * (1 + g[..., None])
        k = (np.clip(1 - (d - 1) / 7, 0, 1) * .30)[..., None]; col = col * (1 - k) + np.array([240, 226, 180], 'f4') * k; ink = (np.clip(1.9 - d, 0, 1) * .62)[..., None]; col = col * (1 - ink) + np.array([72, 58, 40], 'f4') * ink
        l = land[y:y + 256]; out[y:y + 256][l] = np.clip(col, 0, 255)[l].astype('u1') & 0xFC
    Image.fromarray(out).save(OUT, optimize=True); print('CHART', W, H, os.path.getsize(OUT) >> 10, 'KB')


if __name__ == '__main__': main()
