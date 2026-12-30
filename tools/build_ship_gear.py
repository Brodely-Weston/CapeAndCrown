"""Stage 2.46: the timber, bamboo, canvas and matting of what is put on a ship in a yard, new and worn.     python3 tools/build_ship_gear.py -> godot/assets/textures/gear/<what>[_worn].png, 512 x 512, repeating"""
import os, numpy as np
from PIL import Image, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'assets', 'textures', 'gear'); os.makedirs(OUT, exist_ok=True); S = 512; Y, X = np.mgrid[0:S, 0:S] / S


def noise(n, m, seed):                                   # repeating
    r = np.random.RandomState(seed).rand(m, n); r = np.pad(r, 2, mode='wrap'); im = Image.fromarray((r * 255).astype(np.uint8)); k = np.asarray(im.resize(((n + 4) * S // n, (m + 4) * S // m), Image.BICUBIC), float) / 255; a, b = 2 * S // m, 2 * S // n; return k[a:a + S, b:b + S]
def grain(seed, along=4): return .5 * noise(along, 128, seed) + .3 * noise(along * 3, 64, seed + 1) + .2 * noise(8, 8, seed + 2)
def save(c, name): Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name + '.png'))
def col(rgb, k): return np.array(rgb)[None, None] * k[..., None]
def dots(c, P, r, rgb, lit=.35):
    for x, y in P:
        dx = (X - x + .5) % 1 - .5; dy = (Y - y + .5) % 1 - .5; d = np.hypot(dx, dy); m = np.clip((r - d) * S / 1.5, 0, 1)[..., None]; c = c * (1 - .45 * np.clip((r * 1.7 - d) * S / 6, 0, 1)[..., None] * (1 - m)); c = c * (1 - m) + m * np.array(rgb) * (1 + lit * np.clip((-dx - dy) / r, -1, 1))[..., None]
    return c
def aged(c, seed, holes=True):
    g = c.mean(2, keepdims=True); n = noise(6, 6, seed)[..., None]; c = c * .35 + (g * np.array([.98, .97, .92])) * .65; c = c * (.62 + .5 * n); c = c * (1 - np.clip(noise(24, 10, seed + 3)[..., None] - .62, 0, 1) * 1.6) + np.clip(noise(10, 10, seed + 5)[..., None] - .66, 0, 1) * np.array([.12, .22, .08]) * 1.6
    return dots(c, np.random.RandomState(seed).rand(70, 2), .0065, (.07, .05, .04), 0) if holes else c


# doubled planking: 2 m along, 1 m up: four strakes, their butts shifted, each fastened with two nails
def planks():
    k = np.zeros((S, S)); base = np.random.RandomState(5)
    for i in range(4): m = (Y * 4).astype(int) == i; k += m * (.80 + .30 * grain(20 + i * 7) + base.uniform(-.06, .06))
    c = col((.66, .47, .28), k); v = (Y * 4) % 1; seam = np.minimum(v, 1 - v); c *= (1 - .75 * np.clip(1 - seam / .035, 0, 1))[..., None]; c *= (1 + .10 * np.clip(1 - abs(v - .10) / .07, 0, 1))[..., None]; P = []
    for i in range(4):
        b = (i * .37 + .11) % 1; m = ((Y * 4).astype(int) == i); d = abs((X - b + .5) % 1 - .5); c *= (1 - .8 * m * np.clip(1 - d / .004, 0, 1))[..., None]; P += [((b + s * .018) % 1, (i + q) / 4) for s in (-1, 1) for q in (.3, .7)] + [((b + j / 4) % 1, (i + q) / 4) for j in (1, 2, 3) for q in (.3, .7)]
    return dots(c, P, .0068, (.27, .24, .22))
# a wale: 2 m along, its height once; great timbers scarfed one into the next, and through-bolts
def wale():
    c = col((.40, .25, .14), .72 + .5 * grain(60, 3)); d = abs((X + (Y - .5) * .35 - .5 + .5) % 1 - .5); c *= (1 - .75 * np.clip(1 - d / .006, 0, 1))[..., None]; e = np.minimum(Y, 1 - Y); c *= (1 - .35 * np.clip(1 - e / .10, 0, 1))[..., None]
    return dots(c, [(x, y) for x in (.12, .37, .62, .87) for y in (.30, .70)], .022, (.30, .30, .33))
# a rider: across once, 1 m up; oak with an iron strap over it and its bolts
def rider():
    c = np.transpose(col((.44, .29, .17), .74 + .5 * grain(80, 3)), (1, 0, 2)); e = np.minimum(X, 1 - X); c *= (1 - .35 * np.clip(1 - e / .12, 0, 1))[..., None]; b = (abs(Y - .5) < .085); i = .26 + .10 * noise(16, 16, 9); c = np.where(b[..., None], col((1.0, 1.02, 1.12), i), c); ed = np.clip(1 - abs(abs(Y - .5) - .085) / .008, 0, 1); c *= (1 - .6 * ed)[..., None]
    return dots(c, [(.22, .5), (.5, .5), (.78, .5), (.5, .12), (.5, .88)], .036, (.40, .40, .44))
# bamboo: 2 m along, one pole's height once; its joints, and the lashing
def bamboo():
    j = np.minimum((X * 4 + .02) % 1, 1 - (X * 4 + .02) % 1); c = col((.74, .66, .36), .80 + .30 * grain(120, 6)); c *= (1 + .16 * np.clip(1 - j / .06, 0, 1) - .55 * np.clip(1 - j / .014, 0, 1))[..., None]; v = Y - .42; c *= (1.10 - 1.5 * v * v * 2)[..., None]; g = noise(4, 2, 7)[..., None]; c = c * (1 - .30 * g) + c * np.array([.80, 1.05, .70]) * .30 * g
    r = abs((X + .62) % 1 - .5) < .030; t = .55 + .35 * abs(np.sin((X * 1.0 + Y * .16) * np.pi * 90)); return np.where(r[..., None], col((.56, .45, .28), t), c)
# canvas and mats, as greys round one half (a sail is multiplied by them, twice)
def canvas(cloths=4):
    w = .5 + .018 * (np.sin(X * np.pi * 2 * 128) + np.sin(Y * np.pi * 2 * 128)) + .05 * (noise(8, 8, 3) - .5); u = (X * cloths) % 1; s = np.minimum(u, 1 - u); w *= 1 - .22 * np.clip(1 - s / .03, 0, 1); return np.repeat(w[..., None], 3, 2) * np.array([1.02, 1.0, .95])
def matting():
    a, b = (X * 24) % 2, (Y * 24) % 2; o = (a < 1) ^ (b < 1); f = np.where(o, np.sin((X * 24 % 1) * np.pi), np.sin((Y * 24 % 1) * np.pi)); w = .30 + .20 * f + .06 * (noise(12, 12, 4) - .5); st = np.where(o, np.sin(Y * 24 * np.pi * 8), np.sin(X * 24 * np.pi * 8)); w += .012 * st; q = np.minimum((Y * 3) % 1, 1 - (Y * 3) % 1); w *= 1 - .3 * np.clip(1 - q / .02, 0, 1); return w[..., None] * np.array([1.04, .90, .58])
def patched(c, seed):
    r = np.random.RandomState(seed); c = c * (.80 + .24 * noise(5, 5, seed)[..., None]) * np.array([.97, .94, .86])
    for _ in range(5):
        x, y, w, h, t = r.uniform(0, 1), r.uniform(0, 1), r.uniform(.09, .17), r.uniform(.08, .15), r.uniform(.82, 1.14); dx = abs((X - x + .5) % 1 - .5); dy = abs((Y - y + .5) % 1 - .5); m = (dx < w / 2) & (dy < h / 2); e = np.minimum(w / 2 - dx, h / 2 - dy); c = np.where(m[..., None], c * t, c); st = m & (e < .012) & (e > .004) & ((((X + Y) * 60) % 1) < .55); c = np.where(st[..., None], c * .55, c)
    return c


for n, c, h in (('planks', planks(), True), ('wale', wale(), True), ('rider', rider(), True), ('bamboo', bamboo(), False)): save(c, n); save(aged(c, len(n) * 11, h), n + '_worn')
for n, c in (('canvas', canvas()), ('matting', matting())): save(c, n); save(patched(c, len(n)), n + '_worn')
# (Stage 2.63) netting: one mesh of it, on the slant, repeating
a = np.minimum(abs((X + Y) % 1 - .5), abs((X - Y) % 1 - .5)); k = np.clip((.5 - np.maximum(abs((X + Y) % 1 - .5), abs((X - Y) % 1 - .5))) * -40 + 3.2, 0, 1); im = np.zeros((S, S, 4)); im[..., :3] = 1; im[..., 3] = k; Image.fromarray((im * 255).astype(np.uint8)).resize((64, 64), Image.LANCZOS).save(os.path.join(OUT, 'net.png'))
print('gear', len(os.listdir(OUT)))
