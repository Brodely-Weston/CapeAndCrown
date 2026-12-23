"""Cape & Crown: the sounds of the world's shores (Stage 1.72), all synthesised.

    python tools/audio/build_region_sounds.py [beds|calls|shore|voices|more]     -> godot/assets/audio/region/*.ogg

beds   seamless stereo loops (32 s): woods, jungle, palms, desert, ice, harbour. Everything in them is laid on a circle
       (noise shaped in the frequency domain, sounds that run past the end carried round to the start), so there is no seam
calls  single sounds played now and then round the ship: birds, beasts, whales, ice, the noises of a town
shore  music as it comes over the water from a town: a phrase of its region's tune (build_world_music.py) on one
       instrument and a drum, dulled by the distance
more   (Stage 1.90) other voices for the calls, new ones, the ship's timbers, canvas and water, and her crew
voices what people say to each other in a town on foot (no words, only the tune of talk), and a tavern's murmur
scripts/region_audio.gd (and, for the voices, scripts/townsfolk.gd) plays them and scripts/regions.gd says where.
"""
import os
import subprocess
import sys

import numpy as np
from scipy.interpolate import PchipInterpolator

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'audio', 'region')
R = np.random.default_rng(1572)
PI2 = 2 * np.pi


def save(name, x, rms=None, peak=0.75, sr=SR):
    x = np.asarray(x, float)
    if x.ndim == 1: x = x[:, None]
    x = x / (np.abs(x).max() + 1e-9) * peak
    if rms is not None:
        x = x * min(1.0, 10 ** (rms / 20) / (np.sqrt((x ** 2).mean()) + 1e-9))
    os.makedirs(OUT, exist_ok=True)
    p = os.path.join(OUT, name + '.ogg')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(sr), '-ac', str(x.shape[1]), '-i', '-', '-c:a', 'libvorbis',
                    '-q:a', '4', p], input=(x * 32767).astype('<i2').tobytes(), check=True)
    print('%-18s %5.1f s %4d kB' % (name, len(x) / sr, os.path.getsize(p) // 1024))


def band(n, lo, hi, slope=0.0):
    """Noise between lo and hi Hz with soft shoulders; it repeats exactly after n samples."""
    X = np.fft.rfft(R.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    g = 1 / (1 + (lo / np.maximum(f, 1)) ** 6) / (1 + (f / hi) ** 6) * np.maximum(f, 20) ** slope
    y = np.fft.irfft(X * g, n)
    return y / (y.std() + 1e-9)


def slow(n, period, lo=0.0, hi=1.0):
    """A slow random swell between lo and hi, itself periodic."""
    k = max(1, int(n / SR / period))
    t = np.arange(n) / n
    s = sum(R.uniform(0.4, 1) * np.sin(PI2 * (max(1, k + d) * t) + R.uniform(0, 7)) for d in (-2, -1, 0, 1, 3))
    s = (s - s.min()) / (np.ptp(s) + 1e-9)
    return lo + (hi - lo) * s


def add(bed, x, at, pan=0.0, g=1.0):
    n = len(bed)
    i = (int(at * SR) + np.arange(len(x))) % n
    bed[i, 0] += x * g * np.sqrt(0.5 * (1 - pan))
    bed[i, 1] += x * g * np.sqrt(0.5 * (1 + pan))


def tone(contour, dur, harm=(1,), a=0.01, r=0.03, am=None):
    """A cry: pitch follows contour [(share of the time, Hz), ...]."""
    n = int(dur * SR)
    u = np.linspace(0, 1, n)
    f = PchipInterpolator([c[0] for c in contour], [c[1] for c in contour])(u)      # (rounded: a straight slide sounds like a machine)
    f = f * (1 + 0.006 * np.interp(u, np.linspace(0, 1, 9), R.standard_normal(9)))
    ph = PI2 * np.cumsum(f) / SR
    s = sum(h * np.sin((k + 1) * ph) * (f * (k + 1) < 10000) for k, h in enumerate(harm))
    if am: s = s * (1 - am[1] + am[1] * (0.5 + 0.5 * np.sin(PI2 * am[0] * u * dur)))
    t = u * dur
    return s * np.minimum(1, t / a) * np.minimum(1, (dur - t) / r)


def seq(parts, tail=0.0):
    """[(start, sound, gain)] -> one sound"""
    n = max(max(0, int(s * SR)) + len(x) for s, x, g in parts) + int(tail * SR)
    y = np.zeros(n)
    for s, x, g in parts:
        i = max(0, int(s * SR)); y[i:i + len(x)] += x * g
    return y


def air(x, wet=0.25, length=0.9, lp=3500):
    """Open air and a hillside: a soft late echo."""
    n = int(length * SR)
    ir = band(n, 150, lp) * np.exp(-np.arange(n) / SR / (length * 0.25))
    m = len(x) + n
    w = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)
    y = np.concatenate([x, np.zeros(n)])
    y = y + wet * w / (np.abs(w).max() + 1e-9) * np.abs(x).max()
    k = int(0.1 * SR); y[-k:] *= np.linspace(1, 0, k)
    return y


# ------------------------------------------------------------------ beds
L = 32
N = L * SR


def stereo(f): return np.stack([f(), f()], 1)


def songbird(kind):
    if kind == 0:   # a trill
        return seq([(i * 0.07, tone([(0, 4200), (1, 3500)], 0.05), 1 - i * 0.04) for i in range(R.integers(6, 12))])
    if kind == 1:   # two notes, high and low
        f = R.uniform(3000, 3600)
        return seq([(i * 0.42, tone([(0, f), (1, f * 0.98)], 0.14), 1) for i in range(3)] + [(0.18 + i * 0.42, tone([(0, f * 0.8), (1, f * 0.78)], 0.17), 0.9) for i in range(3)])
    if kind == 2:   # a warble
        t = 0; p = []
        for i in range(R.integers(7, 13)):
            d = R.uniform(0.05, 0.16); f = R.uniform(2200, 4600)
            p.append((t, tone([(0, f), (0.5, f * R.uniform(0.8, 1.3)), (1, f * R.uniform(0.8, 1.2))], d), R.uniform(0.5, 1))); t += d + R.uniform(0.01, 0.06)
        return seq(p)
    return seq([(i * 0.16, tone([(0, 5200), (0.3, 6200), (1, 5000)], 0.06), 0.8) for i in range(R.integers(2, 6))])


def cricket(f, pulses=3):
    return seq([(i * 0.022, tone([(0, f), (1, f * 0.985)], 0.016, a=0.003, r=0.006), 1) for i in range(pulses)])


def crickets(bed, n, lo, hi, g):
    for _ in range(n):
        p = cricket(R.uniform(lo, hi), R.integers(2, 5))
        k = int(L * R.uniform(1.3, 3.2)); pan = R.uniform(-0.9, 0.9); off = R.uniform(0, L); gg = g * R.uniform(0.3, 1)
        for i in range(k): add(bed, p, off + i * L / k, pan, gg * (0.4 + 0.6 * float(np.sin(PI2 * i / k * 2 + off) > -0.6)))


def frog(f):
    n = R.integers(5, 14)
    return seq([(i * 0.035, tone([(0, f), (1, f * 0.9)], 0.028, (1, 0.7, 0.4, 0.2), 0.003, 0.01), np.sin(np.pi * (i + 1) / (n + 1))) for i in range(n)])


def syllables(dur, f0):
    """Somebody talking, too far off for words: a voice's buzz through moving formants, cut into syllables."""
    n = int(dur * SR); t = np.arange(n) / SR
    k = max(3, int(dur * 4.2))
    f = f0 * np.interp(t, np.linspace(0, dur, k), R.uniform(0.85, 1.2, k))
    ph = PI2 * np.cumsum(f) / SR
    F1 = np.interp(t, np.linspace(0, dur, k), R.uniform(320, 760, k)); F2 = np.interp(t, np.linspace(0, dur, k), R.uniform(900, 2000, k))
    s = np.zeros(n)
    for h in range(1, 18):
        s += np.sin(h * ph) / h ** 0.5 * (np.exp(-((h * f - F1) / 130) ** 2) + 0.5 * np.exp(-((h * f - F2) / 200) ** 2))
    e = np.clip(np.interp(t, np.linspace(0, dur, 2 * k + 1), np.tile([0.05, 1], k + 1)[:2 * k + 1] * R.uniform(0.5, 1, 2 * k + 1)), 0, 1)
    return s * e * np.minimum(1, t / 0.05) * np.minimum(1, (dur - t) / 0.05)


def knock(f, d=0.03):
    n = int(0.25 * SR); t = np.arange(n) / SR
    return (np.sin(PI2 * f * t) + 0.5 * np.sin(PI2 * f * 2.4 * t)) * np.exp(-t / d) + band(n, 500, 4000) * np.exp(-t / 0.006) * 0.4


def creak(dur=0.9, f=90):
    n = int(dur * SR); t = np.arange(n) / SR
    rate = np.interp(t, [0, dur * 0.4, dur], [f * 0.5, f, f * 0.6]) * (1 + 0.1 * np.sin(PI2 * 3 * t))
    ph = np.cumsum(rate) / SR
    x = np.zeros(n); x[1:][np.diff(np.floor(ph)) > 0] = R.uniform(0.5, 1, int((np.diff(np.floor(ph)) > 0).sum()))
    m = 600; ir = sum(np.exp(-np.arange(m) / SR / 0.006) * np.sin(PI2 * q * np.arange(m) / SR) for q in (520, 870, 1430))
    return np.convolve(x, ir)[:n] * np.sin(np.pi * t / dur) ** 0.7


def beds():
    leaves = lambda lo=900, hi=5200, per=5: stereo(lambda: band(N, lo, hi, -0.5) * slow(N, per, 0.15, 1.0))
    # woods
    b = leaves() * 0.16
    for _ in range(26): add(b, air(songbird(R.integers(0, 4)), 0.35), R.uniform(0, L), R.uniform(-0.9, 0.9), R.uniform(0.08, 0.4))
    save('woods_day', b, -27)
    b = leaves(600, 3500, 7) * 0.10
    crickets(b, 7, 3800, 4900, 0.12)
    save('woods_night', b, -29)
    # jungle
    b = leaves(700, 4500, 6) * 0.13
    for f, pan in ((4300, -0.6), (5150, 0.5), (6100, 0.1)):   # cicadas: a rattle that swells and sinks
        t = np.arange(N) / SR
        rate = round(R.uniform(90, 130) * L) / L
        c = band(N, f * 0.94, f * 1.06) * (0.5 + 0.5 * np.sin(PI2 * rate * t)) ** 2 * slow(N, 9, 0.0, 1) ** 2
        add(b, c, 0, pan, 0.11)
    for _ in range(22):
        k = R.integers(0, 4)
        f = R.uniform(900, 2600)
        x = [lambda: seq([(i * 0.3, tone([(0, f), (0.6, f * 1.6), (1, f * 1.5)], 0.22, (1, 0.2)), 1) for i in range(3)]),
             lambda: tone([(0, f * 1.4), (1, f * 0.7)], 0.7, (1, 0.15), 0.05, 0.2),
             lambda: seq([(i * 0.09, tone([(0, f * 1.2), (1, f)], 0.06, (1, 0.4)), 1) for i in range(9)]), lambda: songbird(2)][k]()
        add(b, air(x, 0.6, 1.4), R.uniform(0, L), R.uniform(-0.9, 0.9), R.uniform(0.08, 0.35))
    save('jungle_day', b, -27)
    b = leaves(500, 3000, 8) * 0.08
    crickets(b, 10, 2900, 6200, 0.10)
    for _ in range(9):                                        # frogs, each at his own pool
        f = R.uniform(260, 900); at = R.uniform(0, L); pan = R.uniform(-0.9, 0.9); g = R.uniform(0.05, 0.22)
        for i in range(R.integers(4, 9)): add(b, air(frog(f * R.uniform(0.98, 1.02)), 0.4), at + i * R.uniform(0.8, 1.3), pan, g)
    save('jungle_night', b, -28)
    # palms: dry fronds clattering, small waves on coral sand
    b = stereo(lambda: band(N, 1800, 8000, -0.2) * slow(N, 3.5, 0.0, 1) ** 2 * (0.75 + 0.25 * band(N, 3, 14))) * 0.10
    b += stereo(lambda: band(N, 250, 2600, -0.8) * slow(N, 6, 0.0, 1) ** 2.5) * 0.22
    save('palm_shore', b, -27)
    # desert: a hollow wind with sand in it
    def howl(lo, hi, q, per):
        t = np.arange(N) / SR
        c = slow(N, per, lo, hi)
        ph = PI2 * np.cumsum(c) / SR
        w = band(N, 1, q)
        return w * np.sin(ph) + band(N, 1, q) * np.cos(ph)
    def loopwind(lo, hi, q, per, gust):
        global N
        n0 = N; f = 2 * SR; N = n0 + f
        x = howl(lo, hi, q, per); N = n0
        k = np.linspace(0, np.pi / 2, f)
        y = x[:n0].copy(); y[:f] = x[:f] * np.sin(k) + x[n0:n0 + f] * np.cos(k)
        return y * slow(n0, gust, 0.1, 1)
    b = stereo(lambda: loopwind(260, 520, 90, 8, 7) * 0.5 + band(N, 60, 400, -0.7) * slow(N, 8, 0.3, 1) * 0.7 + band(N, 3500, 9000) * slow(N, 4, 0, 1) ** 3 * 0.12)
    save('dry_wind', b, -27)
    b = stereo(lambda: loopwind(420, 950, 45, 6, 6) * 0.45 + loopwind(180, 330, 40, 9, 9) * 0.5 + band(N, 50, 300, -0.6) * slow(N, 9, 0.3, 1) * 0.6 + band(N, 5000, 10000) * slow(N, 5, 0, 1) ** 2 * 0.05)
    save('ice_wind', b, -27)
    # a harbour by day: people, mallets, timber, a creaking hoist
    b = stereo(lambda: band(N, 150, 1200, -0.6) * slow(N, 6, 0.5, 1)) * 0.03
    for _ in range(95): add(b, air(syllables(R.uniform(0.7, 2.6), R.choice([R.uniform(95, 150), R.uniform(180, 260)])), 0.5, 0.8, 2200), R.uniform(0, L), R.uniform(-0.8, 0.8), R.uniform(0.03, 0.13))
    for _ in range(7):
        at = R.uniform(0, L); f = R.uniform(300, 900); per = R.uniform(0.42, 0.75); pan = R.uniform(-0.8, 0.8); g = R.uniform(0.06, 0.2)
        for i in range(R.integers(3, 8)): add(b, air(knock(f), 0.4), at + i * per + R.normal(0, 0.012), pan, g * R.uniform(0.7, 1))
    for _ in range(7): add(b, air(creak(R.uniform(0.6, 1.5), R.uniform(50, 120)), 0.3), R.uniform(0, L), R.uniform(-0.8, 0.8), 0.05)
    save('harbour', b, -27)


# ------------------------------------------------------------------ calls
def gull(f, n, long=False):
    p = []; t = 0
    for i in range(n):
        d = (0.42 if long and i == 0 else 0.24) * R.uniform(0.9, 1.1); g = f * (1 - 0.03 * i)
        p.append((t, tone([(0, g * 0.75), (0.25, g * 1.25), (0.6, g * 1.1), (1, g * 0.7)], d, (1, 0.75, 0.55, 0.35, 0.2, 0.1), 0.02, 0.06), 1 - 0.07 * i)); t += d + R.uniform(0.05, 0.12)
    return air(seq(p), 0.2)


def rough(x, lo, hi, g): return x + band(len(x), lo, hi) * np.abs(x) * g


def calls():
    for i, (f, n, l) in enumerate(((1150, 6, True), (1000, 2, False), (1300, 4, True))): save('gull_%d' % i, gull(f, n, l))
    for i in range(2):   # terns: a rasping kee-arr
        save('tern_%d' % i, air(seq([(k * 0.38, rough(tone([(0, 3000), (0.3, 3900), (1, 2500)], 0.24, (1, 0.5, 0.2), am=(70, 0.7)), 2000, 7000, 0.3), 1 - 0.15 * k) for k in range(2 + i)]), 0.15))
    for i in range(2):   # parrots
        save('parrot_%d' % i, air(seq([(k * R.uniform(0.22, 0.3), rough(tone([(0, 1500), (0.3, 2600), (0.7, 2100), (1, 1300)], 0.2, (1, 0.8, 0.6, 0.4), am=(95, 0.6)), 1500, 6000, 0.5), R.uniform(0.6, 1)) for k in range(3 + 2 * i)]), 0.4, 1.3))
    owl = lambda f, pat: air(seq([(t, tone([(0, f * 0.95), (0.3, f), (1, f * 0.92)], d, (1, 0.12), 0.06, 0.12), g) for t, d, g in pat]), 0.6, 1.6, 1500)
    save('owl', owl(390, ((0, 0.5, 1), (1.5, 0.12, 0.5), (1.75, 0.12, 0.6), (2.0, 0.9, 0.9))))
    save('dove', owl(520, ((0, 0.25, 0.7), (0.4, 0.55, 1), (1.2, 0.3, 0.8), (1.6, 0.3, 0.7), (2.3, 0.25, 0.7), (2.7, 0.55, 1), (3.5, 0.3, 0.8))))
    save('loon', air(seq([(0, tone([(0, 640), (0.3, 700), (0.45, 1050), (0.8, 1080), (1, 900)], 1.6, (1, 0.15, 0.05), 0.15, 0.4), 1), (2.3, tone([(0, 700), (0.2, 1080), (0.4, 800), (0.6, 1120), (0.8, 820), (1, 900)], 1.1, (1, 0.15), 0.06, 0.2, (8, 0.4)), 0.7)]), 0.7, 2.4, 2500))
    save('eagle', air(seq([(k * 0.17 + 0.25, tone([(0, 3100), (0.3, 3500), (1, 2500)], 0.12, (1, 0.25)), 0.9 - k * 0.07) for k in range(8)] + [(0, tone([(0, 2600), (1, 3300)], 0.2, (1, 0.2)), 0.8)]), 0.4, 1.4))
    # an albatross's and a penguin's bray, a seal's bark, howlers, gibbons, a hyena
    bray = lambda f, d: rough(tone([(0, f * 0.8), (0.4, f * 1.2), (1, f * 0.85)], d, (1, 0.9, 0.8, 0.7, 0.55, 0.4, 0.3, 0.2), 0.05, 0.1, (38, 0.5)), 400, 2500, 0.4)
    save('albatross', air(seq([(0, bray(330, 0.5), 0.8), (0.65, bray(300, 0.6), 0.7)]), 0.15))
    for i in range(2): save('penguin_%d' % i, air(seq([(k * 0.62, bray(210 + 40 * i, 0.34), 0.6 + 0.08 * k) for k in range(4)] + [(2.6, bray(250 + 40 * i, 1.1), 1)]), 0.25))
    for i in range(2): save('seal_%d' % i, air(seq([(k * R.uniform(0.4, 0.5), rough(tone([(0, 260), (0.2, 420 + 60 * i), (1, 220)], 0.24, (1, 0.9, 0.9, 0.7, 0.5, 0.4, 0.2), 0.01, 0.08, (55, 0.4)), 300, 2200, 0.5), R.uniform(0.7, 1)) for k in range(4 + i)]), 0.3))
    n = int(6.5 * SR); t = np.arange(n) / SR
    howl = band(n, 180, 900, -0.3) * (0.5 + 0.5 * np.sin(PI2 * 31 * t)) * np.sin(np.pi * t / 6.5) ** 0.8 * (0.6 + 0.4 * np.sin(PI2 * 0.75 * t) ** 2)
    save('howler', air(howl + 0.6 * tone([(0, 170), (0.5, 260), (1, 150)], 6.5, (1, 0.8, 0.8, 0.6, 0.4), 0.8, 1.5, (31, 0.6)), 0.6, 2.0, 900))
    g, at, d = [], 0, 1.0
    for k in range(9):
        f = 620 + 45 * k; g.append((at, tone([(0, f), (0.7, f * 1.45), (1, f * 1.5)], d * 0.8, (1, 0.1), 0.08, 0.1), 0.5 + 0.06 * k)); at += d; d *= 0.84
    save('gibbon', air(seq(g), 0.7, 2.2, 3000))
    save('hyena', air(seq([(k * 1.5, tone([(0, 280), (0.6, 330), (0.85, 760), (1, 700)], 1.0, (1, 0.35, 0.12), 0.1, 0.12), 1 - 0.1 * k) for k in range(3)]), 0.7, 2.2, 1500))
    # whales: the blow close by; a song felt through the hull
    n = int(2.6 * SR); t = np.arange(n) / SR
    save('whale_blow', air((band(n, 250, 2600, -0.4) * np.minimum(1, t / 0.05) * np.exp(-t / 0.42) + 0.35 * band(n, 120, 700) * np.clip((t - 1.3) / 0.3, 0, 1) * np.exp(-np.clip(t - 1.6, 0, None) / 0.2)) * np.minimum(1, (2.6 - t) / 0.2), 0.2))
    for i in range(2):
        p = [(0, tone([(0, 190), (0.5, 300), (1, 240)], 2.6, (1, 0.4, 0.15), 0.6, 0.8), 0.9), (3.2, tone([(0, 420), (0.4, 250), (1, 160)], 2.2, (1, 0.3, 0.1), 0.4, 0.7), 0.8), (6.0, tone([(0, 110), (0.6, 170), (1, 120)], 3.0, (1, 0.6, 0.3), 0.8, 1.0, (9, 0.3)), 1), (9.4, tone([(0, 300), (0.7, 620), (1, 560)], 1.4, (1, 0.2), 0.3, 0.4), 0.5)]
        save('whale_song_%d' % i, air(seq(p if i == 0 else [(12 - s - len(x) / SR, x[::-1], q) for s, x, q in p]), 1.0, 3.0, 900))
    # ice: a crack that runs away, a berg's groan
    for i in range(2):
        n = int(1.6 * SR); t = np.arange(n) / SR
        x = band(n, 150, 5000, -0.3) * np.exp(-t / 0.03) + 0.8 * np.sin(PI2 * np.cumsum(90 + 900 * np.exp(-t / 0.05)) / SR) * np.exp(-t / 0.12)
        p = [(0, x, 1)] + [(R.uniform(0.08, 1.2), knock(R.uniform(400, 1600), 0.015), R.uniform(0.1, 0.4)) for _ in range(9 + 5 * i)]
        save('ice_crack_%d' % i, air(seq(p), 0.7, 2.6, 2000))
    n = int(5 * SR); t = np.arange(n) / SR
    save('ice_groan', air(creak(5.0, 38) * 0.7 + tone([(0, 62), (0.4, 88), (0.7, 70), (1, 55)], 5.0, (1, 0.8, 0.6, 0.5, 0.3), 0.8, 1.5, (6, 0.5)) * 0.8, 0.5, 2.2, 900))
    # a town: cock-crow, dogs, a coppersmith, bells
    c = lambda pts, d: rough(tone(pts, d, (1, 0.9, 0.7, 0.5, 0.35, 0.2), 0.02, 0.06, (42, 0.15)), 900, 4000, 0.15)
    save('cock', air(seq([(0, c([(0, 520), (1, 640)], 0.16), 0.6), (0.24, c([(0, 640), (0.5, 760), (1, 700)], 0.2), 0.8), (0.5, c([(0, 760), (1, 800)], 0.16), 0.8), (0.72, c([(0, 780), (0.25, 940), (0.6, 820), (1, 480)], 0.95), 1)]), 0.5, 1.4))
    save('dog', air(seq([(s, rough(tone([(0, 300), (0.25, 560), (1, 260)], 0.15, (1, 0.9, 0.7, 0.5, 0.3), 0.006, 0.07), 400, 3000, 0.7), q) for s, q in ((0, 1), (0.36, 0.9), (1.3, 0.8), (1.62, 0.9), (1.95, 0.7))]), 0.5, 1.2))
    def ting(f):
        n = int(0.9 * SR); t = np.arange(n) / SR
        return sum(a * np.sin(PI2 * f * r * t) * np.exp(-t / d) for r, a, d in ((1, 1, 0.12), (2.76, 0.6, 0.07), (5.4, 0.3, 0.03))) + band(n, 1500, 8000) * np.exp(-t / 0.004) * 0.3
    save('coppersmith', air(seq([(i * 0.31 + (0.1 if i % 4 == 3 else 0), ting(1180 if i % 4 else 1090), 1.0 if i % 4 == 0 else 0.6) for i in range(17)]), 0.5, 1.0))
    def bell(f, d, n):
        n = int(n * SR); t = np.arange(n) / SR
        return sum(a * np.exp(-t / (d * q)) * np.sin(PI2 * f * r * t + R.uniform(0, 6)) for r, a, q in ((0.5, 0.5, 1.4), (1, 1, 1), (1.19, 0.6, 0.8), (1.5, 0.35, 0.6), (2, 0.6, 0.55), (2.52, 0.25, 0.35), (3.01, 0.2, 0.25), (4.1, 0.1, 0.15))) * np.minimum(1, t / 0.002) * np.minimum(1, (n / SR - t) / 0.4)
    save('church_bell', air(seq([(i * 1.9 + R.normal(0, 0.03), bell(392 if i % 2 == 0 else 330, 1.3, 4.5), R.uniform(0.8, 1)) for i in range(5)]), 0.3, 1.8, 2500))
    x = bell(118, 3.2, 9.0); n = len(x); t = np.arange(n) / SR
    save('temple_bell', air(x * (1 + 0.25 * np.sin(PI2 * 1.3 * t)) + 0.5 * np.exp(-t / 0.08) * np.sin(PI2 * 75 * t), 0.4, 2.2, 1500))
    save('timber_creak', air(seq([(0, creak(1.2, 70), 1), (1.5, creak(0.8, 95), 0.6)]), 0.15))


# ------------------------------------------------------------------ music from the shore
SHORE = {  # sound: (tune, part, lead, accompaniment, drums)
    'spain': ('the_road_to_seville', 'A', 'v', 's', ''), 'italy': ('serenissima', 'AB', 's', '', 'd'), 'north': ('wool_and_tin', 'A', 'r', '', 'd'),
    'isles': ('the_isles', 'A', 'p', '', ''), 'baltic': ('skerry_light', 'AB', 'k', '', ''), 'russia': ('bells_over_the_dvina', 'A', 'm', 'g', ''),
    'levant': ('the_golden_horn', 'A', 'n', '', 'u'), 'maghreb': ('gardens_of_tlemcen', 'A', 'o', '', 'd'), 'arabia': ('the_nakhoda', 'H', 'v', '', 'mc'),
    'guinea': ('balafon_at_niumi', 'AB', 'b', '', 'd'), 'kongo': ('ivory_and_brass', 'AK', 'h', '', 'db'), 'swahili': ('kilwa_sands', 'C', 'v', '', 'kn'),
    'india': ('monsoon_at_calicut', 'A', 'v', '', 'm'), 'gujarat': ('sails_of_cambay', 'A', 'f', '', 'd'), 'java': ('moon_over_majapahit', 'A', 's', 'gn', 'k'),
    'spice': ('clove_wind', 'AAB', 'b', 'g', 'k'), 'siam': ('river_of_kings', 'A', 'r', '', 'dc'), 'china': ('tribute_ships', 'A', 'p', '', 'w'),
    'japan': ('sakai_by_night', 'A', 'h', '', ''), 'korea': ('morning_calm', 'A', 'g', '', 'j'), 'ryukyu': ('naha_harbour', 'AB', 's', '', 'd'),
    'ainu': ('tonkori', 'AAA', 't', '', ''), 'polynesia': ('voyaging_canoes', 'AB', 'v', '', 'pto'), 'melanesia': ('garamut', 'AAB', 'p', '', 'g'),
    'mexico': ('feathered_serpent', 'AB', 'o', '', 'hl'), 'andes': ('tumbes_shore', 'AB', 'p', '', 'b'), 'caribbean': ('areyto', 'AR', 'w', '', 'xm'),
    'woodlands': ('long_river', 'B', 'c', '', 'w'), 'northwest': ('cedar_coast', 'A', 'v', '', 'd'), 'south': ('the_uttermost_south', 'A', 'h', '', '')}


def shore():
    import build_world_music as w
    real = w.song
    by = {}
    for k, v in SHORE.items(): by[v[0]] = (k, v)

    def finish(self, name, title):
        full = self.L + self.R
        F = np.fft.rfft(full); f = np.fft.rfftfreq(len(full), 1 / w.SR)
        full = np.fft.irfft(F / (1 + (f / 1900) ** 2) / (1 + (90 / np.maximum(f, 1)) ** 4), len(full))
        x = air(full[::2], 0.55, 1.8, 1600)
        e = np.abs(x) > np.abs(x).max() * 0.004
        x = x[:len(x) - int(np.argmax(e[::-1]))]
        x[:int(0.02 * SR)] *= np.linspace(0, 1, int(0.02 * SR)); x[-SR:] *= np.linspace(1, 0, SR)
        save('shore_' + by[name][0], x, -20)

    def song(name, title, unit, bar, tonic, scale, parts, form, *a, **k):
        if name in by:
            _, (_, part, lead, acc, dr) = by[name]
            k['swell'] = None
            real(name, title, unit, bar, tonic, scale, parts, [(part, lead, acc, dr)], *a, **k)
    w.WANT = set()
    w.Track.finish = finish
    w.song = song
    w.STEPS.update(w.DRUM_STEPS)
    for g in w.ALL: g()


# ------------------------------------------------------------------ voices (Stage 1.82)
VOWELS = {'a': (750, 1250, 2600), 'e': (480, 1850, 2550), 'i': (310, 2200, 2950), 'o': (470, 900, 2500), 'u': (340, 750, 2350), 'A': (620, 1450, 2500)}


def phrase(f0, size, n, end):
    """Somebody speaking close by, no words in it: n syllables, a pitch that falls through the phrase and turns at its end
    (end: '.' down, '?' up, '!' high in the middle), each syllable a consonant and a vowel. size: 1 a man's throat, more for a smaller one."""
    out = []
    stress = R.integers(1, max(2, n - 1))
    for i in range(n):
        u = i / max(1, n - 1)
        f = f0 * (1.12 - 0.22 * u) * R.uniform(0.94, 1.06) * (1.16 if i == stress else 1) * (1.12 if end == '!' and 0.2 < u < 0.7 else 1)
        f2 = f * R.uniform(0.92, 1.06)
        if i == n - 1: f2 = f * {'.': 0.78, '?': 1.38, '!': 0.85}[end]
        d = R.uniform(0.10, 0.17) * (1.25 if i == stress else 1) * (1.5 if i == n - 1 else 1)
        k = R.choice(['stop', 'nasal', 'fric', 'liquid', 'none'], p=[0.32, 0.22, 0.18, 0.2, 0.08])
        if k == 'fric': out.append(band(int(0.055 * SR), 2600, 7000) * np.sin(np.linspace(0, np.pi, int(0.055 * SR))) * 0.05)
        elif k == 'stop': out += [np.zeros(int(0.035 * SR)), band(int(0.012 * SR), 700, 4000) * np.linspace(1, 0, int(0.012 * SR)) * 0.08]
        m = int(d * SR); t = np.arange(m) / m
        ph = PI2 * np.cumsum(f + (f2 - f) * t + f * 0.012 * np.sin(PI2 * 5.5 * t * d)) / SR
        a, b = (VOWELS[R.choice(list(VOWELS), p=[0.24, 0.2, 0.14, 0.2, 0.1, 0.12])] for _ in 'ab')
        start = {'nasal': (280, 1100, 2300), 'liquid': (380, 1200, 2400)}.get(k, tuple(0.8 * q for q in a))
        F = [(start[j] + (a[j] - start[j]) * np.clip(t / 0.3, 0, 1) + (b[j] - a[j]) * 0.35 * np.clip((t - 0.5) * 2, 0, 1)) * size for j in range(3)]
        x = np.zeros(m); fi = f + (f2 - f) * t
        for h in range(1, int(4800 / f)):
            x += np.sin(h * ph + h * h * 0.3) / h ** 0.75 * (np.exp(-((h * fi - F[0]) / 110) ** 2) + 0.55 * np.exp(-((h * fi - F[1]) / 150) ** 2) + 0.3 * np.exp(-((h * fi - F[2]) / 220) ** 2) + 0.05)
        x += band(m, 1500, 5000) * 0.012
        env = np.minimum(1, t / (0.25 if k in ('nasal', 'liquid') else 0.1)) * np.minimum(1, (1 - t) / (0.5 if i == n - 1 else 0.22))
        out.append(x * env * (1 - 0.3 * u) * (1.2 if i == stress else 1) * R.uniform(0.85, 1.1))
        if R.random() < 0.12 and i < n - 2: out.append(np.zeros(int(R.uniform(0.08, 0.2) * SR)))
    return np.concatenate(out)


def voices():
    """What people in the street say to each other and to the captain: talk_<m|w|c>_<n>; and the tavern's murmur."""
    global R
    R = np.random.default_rng(1582)
    for who, f0, size, count in (('m', 118, 1.0, 8), ('w', 205, 1.16, 8), ('c', 300, 1.32, 4)):
        for i in range(count):
            x = phrase(f0 * R.uniform(0.95, 1.06), size, [3, 5, 6, 8, 9, 7, 11, 4][i], '.?.!..?!'[i])
            save('talk_%s_%d' % (who, i), air(x, 0.10, 0.35, 5000), -19, 0.7)
    # a room full of people drinking: voices on every side, a mug set down, a laugh
    b = stereo(lambda: band(N, 180, 900, -0.6) * slow(N, 5, 0.5, 1)) * 0.02
    for _ in range(120):
        who = R.choice(3, p=[0.72, 0.26, 0.02])
        x = phrase((112, 200, 290)[who] * R.uniform(0.88, 1.15), (1, 1.16, 1.3)[who], R.integers(4, 13), R.choice(list('..?!')))
        add(b, air(x, 0.35, 0.7, 2600), R.uniform(0, L), R.uniform(-0.8, 0.8), R.uniform(0.05, 0.2))
    for _ in range(9):
        f = R.uniform(150, 260)
        x = seq([(i * R.uniform(0.15, 0.19), phrase(f * (1.15 - 0.05 * i), 1.0, 1, '.'), 1 - 0.1 * i) for i in range(R.integers(3, 7))])
        add(b, air(x, 0.35, 0.7, 2600), R.uniform(0, L), R.uniform(-0.7, 0.7), R.uniform(0.08, 0.2))
    for _ in range(16): add(b, air(knock(R.uniform(240, 700), 0.04), 0.35, 0.6), R.uniform(0, L), R.uniform(-0.8, 0.8), R.uniform(0.04, 0.12))
    save('tavern', b, -25)


def more():
    """Stage 1.90: second and third voices for what there was one of, new kinds, the noises of the ship herself, and her crew."""
    global R
    R = np.random.default_rng(1590)
    for i, (f, n, l) in enumerate(((1080, 3, False), (1220, 8, True), (930, 1, True), (1380, 5, False))): save('gull_%d' % (i + 3), gull(f, n, l))
    for i in range(2): save('tern_%d' % (i + 2), air(seq([(k * R.uniform(0.3, 0.5), rough(tone([(0, 2700 + 300 * i), (0.3, 3600 + 300 * i), (1, 2300)], R.uniform(0.18, 0.3), (1, 0.5, 0.2), am=(62 + 12 * i, 0.7)), 2000, 7000, 0.3), R.uniform(0.6, 1)) for k in range(4 - i)]), 0.15))
    for i in range(2): save('parrot_%d' % (i + 2), air(seq([(k * R.uniform(0.2, 0.42), rough(tone([(0, 1300), (0.4, 2300 + 400 * i), (1, 1200)], R.uniform(0.14, 0.3), (1, 0.8, 0.6, 0.4), am=(80 + 30 * i, 0.6)), 1500, 6000, 0.5), R.uniform(0.5, 1)) for k in range(4 + i)]), 0.4, 1.3))
    hoot = lambda f, pat: air(seq([(t, tone([(0, f * 0.95), (0.3, f), (1, f * 0.92)], d, (1, 0.12), 0.06, 0.12), g) for t, d, g in pat]), 0.6, 1.6, 1500)
    save('owl_1', hoot(330, ((0, 0.6, 1), (1.1, 0.6, 0.8)))); save('owl_2', air(seq([(0, tone([(0, 900), (0.3, 1250), (1, 1000)], 0.35, (1, 0.2), 0.05, 0.1), 0.7), (0.7, tone([(0, 950), (0.3, 1300), (1, 980)], 0.3, (1, 0.2), 0.05, 0.1), 0.6)]), 0.7, 1.8, 2000))
    save('dove_1', hoot(470, ((0, 0.4, 1), (0.6, 0.4, 0.9), (1.2, 0.7, 1), (2.6, 0.4, 0.8), (3.2, 0.7, 0.9))))
    save('loon_1', air(tone([(0, 600), (0.25, 640), (0.4, 960), (0.75, 940), (1, 620)], 2.4, (1, 0.15, 0.05), 0.2, 0.6), 0.8, 2.6, 2500))
    save('eagle_1', air(seq([(k * 0.13, tone([(0, 3400), (1, 2700)], 0.1, (1, 0.25)), 0.5 + 0.05 * k) for k in range(5)] + [(0.75, tone([(0, 3300), (1, 2300)], 0.5, (1, 0.2)), 1)]), 0.4, 1.4))
    save('seal_2', air(seq([(k * R.uniform(0.5, 0.9), rough(tone([(0, 200), (0.3, 340), (1, 170)], 0.5, (1, 0.9, 0.9, 0.7, 0.5, 0.4, 0.2), 0.03, 0.15, (40, 0.5)), 250, 1800, 0.5), R.uniform(0.7, 1)) for k in range(3)]), 0.4))
    n = int(3.4 * SR); t = np.arange(n) / SR
    save('whale_blow_1', air(sum(band(n, 200, 2200, -0.4) * np.clip((t - a) / 0.05, 0, 1) * np.exp(-np.clip(t - a, 0, None) / 0.35) * g for a, g in ((0, 1), (1.7, 0.7))) * np.minimum(1, (3.4 - t) / 0.2), 0.25))
    bark = lambda f, g: rough(tone([(0, f), (0.25, f * 1.8), (1, f * 0.85)], 0.14, (1, 0.9, 0.7, 0.5, 0.3), 0.006, 0.07), 400, 3000, 0.7)
    save('dog_1', air(seq([(a, bark(420, 1), q) for a, q in ((0, 0.9), (0.24, 1), (0.5, 0.8))]), 0.5, 1.2)); save('dog_2', air(seq([(a, bark(210, 1), q) for a, q in ((0, 1), (0.9, 0.9), (1.4, 0.7), (2.8, 0.8))]), 0.6, 1.4))
    c = lambda pts, d: rough(tone(pts, d, (1, 0.9, 0.7, 0.5, 0.35, 0.2), 0.02, 0.06, (36, 0.2)), 900, 4000, 0.18)
    save('cock_1', air(seq([(0, c([(0, 600), (1, 720)], 0.2), 0.7), (0.28, c([(0, 700), (0.4, 830), (1, 780)], 0.24), 0.8), (0.6, c([(0, 860), (0.2, 1020), (0.7, 860), (1, 430)], 1.25), 1)]), 0.6, 1.6))
    # beasts of field and farm, crows, sparrows, a kite, wolves, monkeys, a camel
    save('sheep', air(seq([(a, rough(tone([(0, f * 0.9), (0.2, f), (1, f * 0.88)], d, (1, 0.9, 0.8, 0.6, 0.5, 0.3), 0.04, 0.12, (13, 0.55)), 400, 2600, 0.3), g) for a, f, d, g in ((0, 330, 0.8, 1), (1.4, 420, 0.6, 0.6), (2.5, 300, 0.9, 0.8))]), 0.4, 1.2))
    save('goat', air(seq([(a, rough(tone([(0, f), (0.2, f * 1.1), (1, f * 0.95)], d, (1, 0.8, 0.8, 0.6, 0.5, 0.4), 0.02, 0.1, (21, 0.7)), 600, 3200, 0.3), g) for a, f, d, g in ((0, 470, 0.55, 1), (0.8, 500, 0.7, 0.9))]), 0.4, 1.2))
    save('donkey', air(seq([(k * 0.95, rough(tone([(0, 560), (1, 640)], 0.36, (1, 0.8, 0.7, 0.6, 0.4), 0.03, 0.05, (52, 0.3)), 500, 3000, 0.6), 0.75) for k in range(4)] + [(k * 0.95 + 0.42, rough(tone([(0, 260), (1, 200)], 0.42, (1, 0.9, 0.9, 0.8, 0.6, 0.4), 0.03, 0.1, (44, 0.4)), 300, 2200, 0.6), 1 - 0.12 * k) for k in range(4)]), 0.5, 1.6))
    save('camel', air(rough(tone([(0, 120), (0.3, 190), (0.6, 150), (1, 110)], 2.2, (1, 0.9, 0.9, 0.8, 0.6, 0.5, 0.4), 0.2, 0.5, (17, 0.6)), 200, 1400, 0.6), 0.3, 1.0))
    caw = lambda f: rough(tone([(0, f), (0.3, f * 1.12), (1, f * 0.86)], 0.32, (1, 0.9, 0.9, 0.7, 0.6, 0.4, 0.3), 0.02, 0.08, (58, 0.7)), 900, 3800, 0.6)
    save('crow_0', air(seq([(k * 0.55, caw(560), 1 - 0.1 * k) for k in range(3)]), 0.45, 1.4)); save('crow_1', air(seq([(0, caw(500), 0.8), (1.3, caw(620), 1), (1.75, caw(600), 0.8)]), 0.5, 1.6))
    save('sparrows', air(seq([(R.uniform(0, 3.0), tone([(0, R.uniform(3600, 4600)), (0.4, R.uniform(4300, 5600)), (1, R.uniform(3300, 4300))], R.uniform(0.04, 0.09), (1, 0.2)), R.uniform(0.2, 1)) for _ in range(38)]), 0.2, 0.6, 6000))
    save('kite', air(tone([(0, 2300), (0.12, 3000), (0.25, 2500), (0.4, 2900), (0.55, 2450), (0.7, 2800), (1, 2100)], 1.7, (1, 0.18), 0.05, 0.4), 0.5, 1.6))
    for i in range(2): save('songbird_%d' % i, air(seq([(k * R.uniform(1.0, 1.5), songbird((2, 0, 1)[(k + i) % 3]), R.uniform(0.6, 1)) for k in range(3)]), 0.3, 1.0, 6000))
    save('wolf', air(seq([(0, tone([(0, 300), (0.2, 480), (0.7, 500), (1, 380)], 3.0, (1, 0.35, 0.12), 0.3, 0.8), 0.9), (2.0, tone([(0, 360), (0.25, 600), (0.7, 580), (1, 420)], 2.6, (1, 0.3, 0.1), 0.3, 0.8), 0.6)]), 1.0, 3.0, 1600))
    save('monkey', air(seq([(k * R.uniform(0.1, 0.17), tone([(0, 900), (0.5, 1500 + 60 * k), (1, 1000)], 0.08, (1, 0.6, 0.3), 0.01, 0.03), 0.4 + 0.05 * k) for k in range(12)]), 0.5, 1.4))
    save('cicada', air(band(int(4.2 * SR), 3800, 6400) * np.clip(np.interp(np.arange(int(4.2 * SR)) / SR, [0, 0.8, 3.2, 4.2], [0, 1, 1, 0]), 0, 1) * (0.55 + 0.45 * np.sign(np.sin(PI2 * 46 * np.arange(int(4.2 * SR)) / SR))), 0.1, 0.4, 7000))
    for i in range(2): save('frogs_%d' % i, air(seq([(R.uniform(0, 2.6), frog(R.uniform(500, 1500 - 500 * i)), R.uniform(0.3, 1)) for _ in range(7)]), 0.4, 1.0))
    # a working town: an adze, a hammer, a cart, a porter's shout
    save('hammer', air(seq([(k * 0.52 + R.normal(0, 0.02), knock(R.uniform(520, 640), 0.03), R.uniform(0.7, 1)) for k in range(7)]), 0.5, 1.2)); save('adze', air(seq([(k * 0.8 + R.normal(0, 0.04), knock(R.uniform(260, 330), 0.05), R.uniform(0.6, 1)) for k in range(5)]), 0.5, 1.2))
    n = int(5 * SR); t = np.arange(n) / SR
    save('cart', air((band(n, 60, 700, -0.5) * (0.6 + 0.4 * np.abs(np.sin(PI2 * 1.3 * t))) + 0.5 * seq([(k * 0.38, knock(R.uniform(150, 260), 0.03), R.uniform(0.3, 1)) for k in range(12)] + [(0, np.zeros(n), 0)])[:n] + 0.25 * creak(5, 60)) * np.sin(np.pi * t / 5) ** 0.7, 0.2, 0.6))
    for i in range(2): save('hawker_%d' % i, air(seq([(0, phrase(150 + 60 * i, 1.0 + 0.12 * i, 3, '!'), 1), (1.3, phrase(160 + 60 * i, 1.0 + 0.12 * i, 5 - i, '?'), 0.9)]), 0.6, 1.5, 3000))
    # the ship: her timbers, her canvas, water along the side, a block, a rope taking the strain; a fish leaping, dolphins
    for i in range(4): save('ship_creak_%d' % i, air(seq([(0, creak(R.uniform(0.7, 1.7), R.uniform(45, 95)), 1)] + ([(R.uniform(1.6, 2.2), creak(R.uniform(0.5, 0.9), R.uniform(60, 120)), 0.6)] if i % 2 else [])), 0.12, 0.4))
    for i in range(3):
        n = int(1.5 * SR); t = np.arange(n) / SR; x = np.zeros(n)
        for k in range(3 + 2 * i): a = R.uniform(0, 1.0); x += band(n, 90, 1100, -0.3) * np.clip((t - a) / 0.012, 0, 1) * np.exp(-np.clip(t - a, 0, None) / R.uniform(0.04, 0.1)) * R.uniform(0.4, 1)
        save('sail_flap_%d' % i, air(x, 0.1, 0.3))
    for i in range(3):
        n = int(2.4 * SR); t = np.arange(n) / SR; b = np.zeros(n)
        for _ in range(26): k = R.integers(0, n - 2000); m = R.integers(300, 1500); b[k:k + m] += np.sin(PI2 * np.cumsum(R.uniform(350, 1100) * np.linspace(1, 1.5, m)) / SR) * np.exp(-np.linspace(0, 5, m)) * R.uniform(0.1, 0.5)
        save('hull_lap_%d' % i, (band(n, 200, 2400, -0.3) * 0.35 * np.sin(np.pi * t / 2.4) ** 2 * (0.6 + 0.4 * np.sin(PI2 * (1.2 + i * 0.4) * t)) + b * np.sin(np.pi * t / 2.4)))
    for i in range(2): save('block_%d' % i, air(seq([(a, knock(R.uniform(380, 700), 0.02), g) for a, g in ((0, 1), (0.13 + 0.05 * i, 0.6), (0.31, 0.35))] + [(0.4, creak(0.6, 130), 0.35)]), 0.15, 0.4))
    for i in range(4):          # (single waves, beside the five of build_sea_sounds.py)
        d = 3.6 + 0.8 * i; n = int(d * SR); t = np.arange(n) / SR; c = 1.0 + 0.35 * i
        up = np.where(t < c, (t / c) ** 2, np.exp(-(t - c) * (0.9 - 0.1 * i)))
        save('swell_%d' % i, (band(n, 60, 500, -0.4) * up + 0.55 * band(n, 500, 5500, -0.35) * np.clip((t - c * 0.75) / 0.4, 0, 1) * np.exp(-np.clip(t - c, 0, None) * 1.3)) * np.minimum(1, t / 0.1) * np.minimum(1, (d - t) / 0.5))
    n = int(1.0 * SR); t = np.arange(n) / SR
    save('fish_leap', air(seq([(0, band(n, 500, 6000, -0.2) * np.exp(-t / 0.05) * np.minimum(1, t / 0.004), 0.5), (0.55, band(n, 300, 5000, -0.3) * np.exp(-t / 0.13) * np.minimum(1, t / 0.006), 1)]), 0.1, 0.3))
    save('dolphins', air(seq([(k * 0.7 + R.uniform(0, 0.2), band(int(0.5 * SR), 500, 4500, -0.3) * np.exp(-np.arange(int(0.5 * SR)) / SR / 0.09), R.uniform(0.5, 1)) for k in range(4)] + [(0.3 + k * 0.9, tone([(0, 5200), (0.5, 8200), (1, 6000)], 0.5, (1,), 0.05, 0.1), 0.18) for k in range(3)]), 0.1, 0.4, 6000))
    save('petrel', air(seq([(k * 0.33, tone([(0, 1500), (0.5, 1900), (1, 1300)], 0.2, (1, 0.5, 0.3), am=(45, 0.6)), 0.5 + 0.08 * k) for k in range(6)]), 0.3, 1.0))
    # her crew: men calling along the deck, a laugh, a pull on a rope, somebody whistling
    for i in range(6): save('crew_talk_%d' % i, air(seq([(0, phrase(R.uniform(98, 140), 1.0, int(R.integers(4, 9)), '.?!.!?'[i]), 1), (R.uniform(1.6, 2.4), phrase(R.uniform(98, 145), 1.0, int(R.integers(2, 6)), '.!.?!.'[i]), 0.8)]), 0.12, 0.4, 4200), -19, 0.7)
    for i in range(2): save('crew_call_%d' % i, air(seq([(0, phrase((165, 150)[i], 1.0, 2, '!'), 1), (0.9, phrase((175, 140)[i], 1.0, 3 - i, '!'), 0.9)]), 0.35, 1.0, 3800), -18, 0.75)
    for i in range(2):
        f = (185, 150)[i]; save('crew_laugh_%d' % i, air(seq([(k * R.uniform(0.16, 0.19), phrase(f * (1.18 - 0.05 * k), 1.0, 1, '.'), 1 - 0.09 * k) for k in range(6 + i)] + [(0.35, phrase(f * 0.8, 1.0, 1, '.'), 0.4), (0.55, phrase(f * 0.78, 1.0, 1, '.'), 0.4)]), 0.15, 0.5, 4200), -19, 0.7)
    save('crew_haul', air(seq([(k * 1.35, seq([(0, phrase(150, 1.0, 1, '?'), 0.7), (0.42, phrase(118, 1.0, 1, '.'), 1), (0.47, phrase(104, 1.0, 1, '.'), 0.7), (0.5, phrase(131, 1.0, 1, '.'), 0.6)]), 1) for k in range(4)]), 0.2, 0.6, 3800), -19, 0.7)
    for i, notes in enumerate((((67, 1), (69, .5), (71, .5), (74, 1.5), (71, .5), (69, 1), (67, 2)), ((62, .5), (65, .5), (69, 1), (67, .5), (65, .5), (64, 1), (62, 1.5)))):
        p = []; a = 0
        for m, d in notes: f = 440 * 2 ** ((m + 12 - 69) / 12); p.append((a, tone([(0, f * 0.97), (0.2, f), (1, f * 1.003)], d * 0.42, (1, 0.04), 0.03, 0.05, (5.5, 0.12)) + band(int(d * 0.42 * SR), f * 0.8, f * 1.3) * 0.02, 0.8)); a += d * 0.45
        save('crew_whistle_%d' % i, air(seq(p), 0.2, 0.6), -22, 0.5)


if __name__ == '__main__':
    todo = sys.argv[1:] or ['beds', 'calls', 'shore', 'voices', 'more']
    sys.argv = sys.argv[:1]
    for k in todo: {'beds': beds, 'calls': calls, 'shore': shore, 'voices': voices, 'more': more}[k]()
