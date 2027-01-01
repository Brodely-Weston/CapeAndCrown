"""Stage 2.18: what guns are made of, and how it has kept -> godot/assets/textures/guns/<metal>.png.
    python tools/items/build_gun_metal.py            (numpy, Pillow)
One sheet for each metal in data/guns.json: a column for each state; above the colour, below the relief (a normal map). Every square is seamless. It is laid once round a barrel (across) and repeats for every metre of its length (down).
Iron rusts; bronze doesn't: it goes brown, then green, and is pitted in the end.
"""
import json, os
import numpy as np
from PIL import Image
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..'); OUT = os.path.join(ROOT, 'godot/assets/textures/guns'); N = 256
Y, X = np.mgrid[0:N, 0:N] / N


def noise(seed, fine, across=1.0, down=1.0, rough=1.8):
    """Seamless clouds 0..1 with an even spread of values; `fine`: how many to the sheet; across, down: drawn out if below 1."""
    r = np.random.default_rng(seed); f = np.fft.fft2(r.normal(size=(N, N))); k = np.hypot(np.fft.fftfreq(N)[None] * N / across, np.fft.fftfreq(N)[:, None] * N / down)
    a = np.real(np.fft.ifft2(f / (1 + (k / fine) ** 2) ** rough * (k > 0))); return np.argsort(np.argsort(a.ravel())).reshape(N, N) / (N * N - 1)


def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a + (b - a) * t[..., None]
C = lambda *c: np.ones((N, N, 3)) * np.array(c, float)


def leaves():
    """The chased band of a prince's gun: a running stem with curled leaves between two mouldings, twice to the metre. Height 0..1, and where the band is."""
    h = np.zeros((N, N)); v = (Y * 2) % 1; band = step(.20, .23, v) * (1 - step(.77, .80, v)); w = (v - .5) / .27; u = X * 4
    stem = .55 * np.sin(u * 2 * np.pi); h = np.maximum(h, 1 - step(.06, .15, abs(w - stem)))
    for i in range(8):
        cu, s = (i + .5) / 2, 1 if i % 2 == 0 else -1; du = (u - cu + 2) % 4 - 2; dw = w - (-.35 * s); r = np.hypot(du * 2.1, dw); a = np.arctan2(dw * s, du)
        h = np.maximum(h, (1 - step(.05, .14, abs(r - .40 - .05 * np.sin(a * 5)))) * .9); h = np.maximum(h, 1 - step(.12, .20, r))
    rim = np.maximum(1 - step(.012, .022, abs(v - .20)), 1 - step(.012, .022, abs(v - .80))); return np.maximum(h * band, rim), band


def fresh(metal):
    """[colour, relief] of the metal as it left the shop."""
    fine, soft, turn = noise(1, 60), noise(2, 6), noise(3, 50, 1 / 12, 1)           # turn: the marks of the lathe and the scraper, round the barrel
    if metal == 'leaded': b = noise(4, 14); c = mix(C(134, 118, 84), C(100, 98, 90), step(.45, .75, b)); return c * (1 + .16 * (fine - .5) + .10 * (soft - .5))[..., None], .35 * fine + .5 * b
    if metal == 'bronze': return C(158, 114, 56) * (1 + .10 * (turn - .5) + .14 * (soft - .5))[..., None], .3 * turn + .15 * fine
    if metal == 'bell': g = noise(5, 90); return mix(C(176, 160, 122), C(150, 138, 110), step(.4, .8, g)) * (1 + .07 * (soft - .5))[..., None], .35 * g
    if metal == 'gunmetal': return mix(C(184, 106, 58), C(168, 92, 50), soft) * (1 + .07 * (turn - .5))[..., None], .15 * turn
    if metal == 'royal':
        h, band = leaves(); c = mix(C(170, 112, 44), C(98, 58, 26), band * (1 - h) * .85); return mix(c, C(232, 184, 76), h) * (1 + .06 * (turn - .5))[..., None], h * 3.0 + .1 * turn
    if metal == 'bog': s = noise(6, 26, 1, 1 / 5); return mix(C(84, 72, 62), C(50, 44, 41), step(.4, .7, s)) * (1 + .25 * (fine - .5))[..., None], .9 * s + .6 * fine
    if metal == 'iron': s = noise(7, 40, 1, 1 / 4); return C(72, 70, 71) * (1 + .22 * (s - .5) + .12 * (soft - .5))[..., None], .5 * s + .25 * fine
    if metal == 'coldshort': g = noise(9, 46); return mix(C(104, 102, 100), C(66, 62, 60), step(.5, .8, g)) * (1 + .12 * (soft - .5))[..., None], .7 * g + .3 * fine          # (Stage 2.81: cast iron: grained as the mould left it, blacked over)
    if metal == 'castiron': return C(54, 53, 55) * (1 + .10 * (fine - .5) + .12 * (soft - .5))[..., None], .55 * fine
    if metal == 'twicemelted': return C(70, 73, 78) * (1 + .07 * (fine - .5) + .08 * (soft - .5))[..., None], .3 * fine
    if metal == 'solidbored': return C(88, 92, 99) * (1 + .09 * (turn - .5) + .06 * (soft - .5))[..., None], .22 * turn + .1 * fine
    if metal == 'fine': return C(98, 103, 112) * (1 + .08 * (turn - .5) + .10 * (soft - .5))[..., None], .15 * turn
    if metal == 'steeled':
        q = noise(8, 7); z = np.sin((X * 3 + Y * 9 + q * 1.6) * 2 * np.pi); z = .5 + .5 * np.tanh(z * 2.2); return mix(C(52, 57, 68), C(140, 147, 158), z) * (1 + .08 * (fine - .5))[..., None], .4 * z


def aged(metal, family, state):
    c, h = fresh(metal); i = ['pristine', 'worn', 'rusty', 'ruined'].index(state)
    if i == 0: return c, h
    n, fine, pit = noise(20, 9) * .72 + noise(21, 40) * .28, noise(22, 70), noise(23, 34); share = (0, .16, .52, .78)[i]; t = step(1 - share - .07, 1 - share + .07, n)
    if family != 'bronze':
        c = mix(c, C(92, 72, 56), np.full((N, N), (0, .30, .45, .6)[i])); rust = mix(C(138, 70, 32), C(84, 42, 26), noise(24, 24)); rust = mix(rust, C(178, 98, 44), step(.72, .95, fine) * .8)
    else:
        c = mix(c, C(82, 62, 40), np.full((N, N), (0, .38, .60, .7)[i])); rust = mix(C(92, 126, 104), C(66, 92, 78), noise(24, 24)); rust = mix(rust, C(146, 170, 144), step(.70, .95, fine) * .8)
    c = mix(c, rust, t * (.75 if i == 1 else .86)); h = h * (1 - .8 * t) + t * (.5 + 1.0 * fine) * (.5, .5, 1.0, 1.5)[i]
    if i >= 2: p = step(1 - (0, 0, .10, .26)[i], 1 - (0, 0, .04, .16)[i], pit); c = mix(c, c * .30, p); h = h - p * (0, 0, 1.6, 3.0)[i]
    return c, h


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); D = json.load(open(os.path.join(ROOT, 'godot/data/guns.json'), encoding='utf-8'))
    for m, M in D['metals'].items():
        o = Image.new('RGB', (N * len(D['states']), N * 2))
        for i, s in enumerate(D['states']):
            c, h = aged(m, M['family'], s); o.paste(Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)), (N * i, 0))
            gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 1.1, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 1.1; n = np.stack([-gx, gy, np.ones((N, N))], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
            o.paste(Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)), (N * i, N))
        o.save(os.path.join(OUT, m + '.png'))
