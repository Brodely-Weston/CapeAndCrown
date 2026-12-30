"""Stage 2.59: ten calls of gulls, no two alike, heard now and then under way (godot/scripts/region_audio.gd): one bird or several, near and far off.
    python tools/audio/build_seabirds.py  -> godot/assets/audio/region/seabird_0..9.ogg"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import build_region_sounds as B
from build_region_sounds import tone, seq, air, rough

H = (1, 0.75, 0.55, 0.35, 0.2, 0.1)
R = np.random.default_rng(1502)
B.R = R


def mew(f, d, up=1.25, down=0.7, g=0.25):                       # a rising cry that falls away
    return tone([(0, f * 0.75), (g, f * up), (0.6, f * (up - 0.12)), (1, f * down)], d, H, 0.02, 0.07)


def ha(f, d=0.13): return rough(tone([(0, f * 0.8), (0.35, f * 1.15), (1, f * 0.75)], d, H, 0.012, 0.04), 1500, 5000, 0.12)


def far(x, g=0.5): return air(x * g, 0.7, 1.6, 2200)


def mix(*parts):
    n = max(int(s * B.SR) + len(x) for s, x in parts); y = np.zeros(n)
    for s, x in parts: i = int(s * B.SR); y[i:i + len(x)] += x
    return y


def calls():
    yield air(mew(1080, 0.62, 1.3, 0.62), 0.22)                                                               # one long mew
    yield air(seq([(0, mew(1220, 0.26), 0.8), (0.42, mew(1180, 0.24), 0.65)]), 0.2)                            # two short
    t, p = 0.0, [(0, mew(1000, 0.7, 1.2, 0.8), 0.9)]                                                          # the long call: slow, then a quick laugh dying away
    t = 0.85
    for k in range(9): p.append((t, ha(1120 - 14 * k), 0.95 - 0.07 * k)); t += 0.21 - 0.007 * k
    yield air(seq(p), 0.25)
    yield air(seq([(k * 0.33, tone([(0, 560), (0.3, 690), (1, 520)], 0.17, H, 0.015, 0.05), 0.8 - 0.1 * k) for k in range(3)]), 0.2)      # low: kow, kow, kow
    yield far(seq([(0, mew(1350, 0.34), 1), (0.6, mew(1290, 0.3), 0.8), (1.15, mew(1310, 0.42), 0.9)]))           # a long way off
    yield air(tone([(0, 1500), (0.2, 2150), (0.5, 1950), (1, 1300)], 0.5, (1, 0.5, 0.25, 0.1), 0.02, 0.12), 0.25)    # a young bird's squeal
    yield mix((0, air(seq([(0, mew(1150, 0.4), 0.9), (0.55, mew(1120, 0.3), 0.7)]), 0.2)), (0.75, far(seq([(0, mew(1420, 0.3), 1), (0.45, mew(1380, 0.28), 0.8)]), 0.35)))   # one answers another
    yield far(seq([(k * 0.17, ha(1010 + 25 * (k % 2)), 0.6 + 0.06 * k if k < 6 else 1.2 - 0.08 * k) for k in range(12)]), 0.55)                    # laughing, far astern
    yield air(seq([(0, tone([(0, 900), (0.5, 1060), (1, 1500)], 0.42, H, 0.05, 0.05), 0.7), (0.5, mew(1240, 0.55, 1.28, 0.55), 0.95)]), 0.22)            # asks, and cries
    yield mix(*[(R.uniform(0, 2.2), far(mew(R.uniform(980, 1500), R.uniform(0.22, 0.45)), R.uniform(0.2, 0.5))) for _ in range(7)])                   # a few together over something


if __name__ == '__main__':
    for i, x in enumerate(calls()): B.save('seabird_%d' % i, x); print(i, round(len(x) / B.SR, 2), 's')
