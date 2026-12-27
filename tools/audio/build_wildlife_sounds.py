"""Stage 2.39: the animals' own noises that tools/audio/build_region_sounds.py had not made already (scripts/wildlife.gd plays them): splashes, a walrus, auks, gannets.
    python tools/audio/build_wildlife_sounds.py"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_region_sounds as B
from build_region_sounds import SR, PI2, R, save, band, tone, seq, air, rough

def drops(dur, k, lo, hi):
    """Water falling back: a patter of small plops."""
    p = []
    for _ in range(k):
        f = R.uniform(lo, hi); n = int(0.05 * SR); t = np.arange(n) / SR
        p.append((R.uniform(0.05, dur) ** 1.2, np.sin(PI2 * np.cumsum(f * (1 + 1.2 * t / 0.05)) / SR) * np.exp(-t / 0.012), R.uniform(0.1, 0.5)))
    return seq(p)

for i in range(2):
    n = int(0.6 * SR); t = np.arange(n) / SR
    save('splash_%d' % i, air(seq([(0, band(n, 350 + 150 * i, 5200, -0.3) * np.exp(-t / 0.09) * np.minimum(1, t / 0.005), 1), (0.04, drops(0.45, 14, 700, 2600), 0.5)]), 0.08, 0.3))
n = int(2.2 * SR); t = np.arange(n) / SR
save('splash_big', air(seq([(0, band(n, 60, 900, -0.5) * np.exp(-t / 0.35) * np.minimum(1, t / 0.02), 1), (0.05, band(n, 400, 5000, -0.4) * np.exp(-t / 0.55) * np.minimum(1, t / 0.06), 0.7), (0.3, drops(1.6, 60, 400, 2200), 0.35)]), 0.3, 1.2))
for i in range(2):          # a walrus: grunts, and a bellow
    save('walrus_%d' % i, air(seq([(k * R.uniform(0.5, 0.75), rough(tone([(0, 95), (0.3, 150 + 20 * i), (1, 80)], R.uniform(0.35, 0.8), (1, 0.9, 0.9, 0.8, 0.6, 0.5, 0.3), 0.02, 0.15, (27, 0.6)), 120, 1300, 0.7), R.uniform(0.6, 1)) for k in range(3 + i)]), 0.3))
    save('auk_%d' % i, air(seq([(k * 0.55, rough(tone([(0, 210), (0.35, 290 + 40 * i), (0.8, 250), (1, 180)], 0.45, (1, 0.8, 0.7, 0.4, 0.3), 0.04, 0.12, (38, 0.5)), 250, 1800, 0.5), 1 - 0.2 * k) for k in range(2 + i)]), 0.2))
    save('gannet_%d' % i, air(seq([(k * 0.27, rough(tone([(0, 520), (0.3, 760 + 60 * i), (1, 560)], 0.17, (1, 0.9, 0.8, 0.6, 0.4, 0.3), 0.01, 0.05, (80, 0.5)), 600, 4200, 0.6), R.uniform(0.7, 1)) for k in range(4 + 2 * i)]), 0.2))
