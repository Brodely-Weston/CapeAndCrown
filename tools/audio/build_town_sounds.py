"""Stage 2.53: what is heard in a town on foot besides its shores: the voices of its people, their steps, and its doors.

    python tools/audio/build_town_sounds.py [voices|steps|doors]     -> godot/assets/audio/region/say_*, step_*, door_*

voices  say_<m|w|b|g>_<voice>_<take>: men, women, boys and girls, four voices each (a deep one, a clear one, a husky one, a quick one) and six phrases in each:
        0, 1 said quietly; 2 asked; 3 called out; 4 a laugh; 5 a grumble. (scripts/townsfolk.gd: which, by what mood he is in.)
steps   step_<shoe|bare>_<stone|earth|wood|leaf>_<walk|run>_<0..3>   (scripts/footsteps.gd)
doors   door_open, door_shut, door_locked, door_knock (scripts/town_doors.gd)
"""
import sys
import numpy as np
import build_region_sounds as A
from build_region_sounds import SR, PI2, save, band, air, seq, knock, creak, phrase

#        pitch, throat, pace, breath, gruff, lilt
VOICE = {'m': ((92, .95, 1.12, .05, .35, .9), (122, 1.0, 1.0, 0, 0, 1.0), (108, 1.03, 1.05, .55, .12, .8), (146, 1.07, .84, .05, 0, 1.35)),
         'w': ((176, 1.10, 1.10, .25, .08, .9), (212, 1.16, 1.0, 0, 0, 1.1), (190, 1.13, 1.04, .6, .10, .85), (244, 1.20, .84, .05, 0, 1.4)),
         'b': ((248, 1.24, 1.05, .1, .12, 1.0), (286, 1.30, .95, 0, 0, 1.2), (262, 1.27, 1.0, .5, .05, .9), (318, 1.34, .8, .05, 0, 1.5)),
         'g': ((284, 1.30, 1.06, .2, 0, 1.0), (326, 1.35, .95, 0, 0, 1.25), (300, 1.32, 1.02, .55, 0, .9), (358, 1.40, .8, .05, 0, 1.5))}


def voices():
    A.R = np.random.default_rng(2530)
    for who, vs in VOICE.items():
        for v, (f0, size, pace, br, gr, li) in enumerate(vs):
            say = lambda n, end, k=1.0, g=gr, p=pace: phrase(f0 * k, size, n, end, p, br, g, li)
            ha = seq([(i * .17 * pace, phrase(f0 * (1.32 - .07 * i), size, 1, '.', .8, br + .15, gr, li), 1 - .1 * i) for i in range(5 + v % 2)])
            takes = [say(5 + v % 3, '.'), say(8 - v % 3, '.'), say(4 + v % 3, '?'), say(4, '!', 1.12), ha, say(3 + v % 2, '.', .86, min(.6, gr + .3), pace * 1.2)]
            for i, x in enumerate(takes): save('say_%s_%d_%d' % (who, v, i), air(x, .10, .35, 5000), -19, .7)


def step(shoe, on, run):
    """One footfall. A shoe: the heel's knock and then the sole; bare: the soft slap of the ball of the foot."""
    R = A.R; n = int(.26 * SR); t = np.arange(n) / SR; x = np.zeros(n); hard = {'stone': 1.0, 'wood': .8, 'earth': .25, 'leaf': .12}[on]; f = R.uniform(.92, 1.08)
    def put(y, at, g):
        i = int(at * SR); m = min(len(y), n - i); x[i:i + m] += y[:m] * g
    hit = lambda lo, hi, d, s=-.3: band(int(d * 5 * SR), lo, hi, s) * np.exp(-np.arange(int(d * 5 * SR)) / SR / d) * np.minimum(1, np.arange(int(d * 5 * SR)) / (SR * .0015))
    gap = .035 if run else .062
    if shoe:
        put(knock({'stone': 430, 'wood': 190, 'earth': 120, 'leaf': 110}[on] * f, {'stone': .010, 'wood': .028, 'earth': .012, 'leaf': .012}[on]), .004, .9 * hard + .15)
        put(hit(300, 3800 if on == 'stone' else 2200, .010), .004, .20 * hard + .05); put(hit(200, 2600 if on in ('stone', 'wood') else 1500, .022), .004 + gap, .16)
        if on == 'stone': put(hit(2500, 7000, .012, 0), .004 + gap + .01, .05)
    else:
        put(hit(90, 700, .020), .004, .45); put(hit(250, 1500 if on == 'stone' else 1000, .014), .004 + gap * .4, .22)
        if on == 'wood': put(knock(150 * f, .024), .006, .35)
        if on == 'stone': put(hit(1200, 4200, .006), .006, .07)
    if on == 'earth':                                                                    # (grit under it)
        for _ in range(9 if shoe else 5): put(hit(1500, 6500, .003, 0), R.uniform(.0, .11), R.uniform(.02, .07))
    if on == 'leaf':                                                                     # (leaves and twigs brushed aside)
        put(band(int(.24 * SR), 2200, 8500, .2) * np.hanning(int(.24 * SR)), 0, .20)
        for _ in range(7): put(hit(2500, 9000, .004, 0), R.uniform(.0, .16), R.uniform(.05, .16))
    if run: x = np.tanh(x * 1.5 / (np.abs(x).max() + 1e-9))
    return x * np.minimum(1, (n - np.arange(n)) / 900)


def steps():
    A.R = np.random.default_rng(2531)
    for shoe in (1, 0):
        for on in ('stone', 'earth', 'wood', 'leaf'):
            for run in (0, 1):
                for i in range(4): save('step_%s_%s_%s_%d' % ('shoe' if shoe else 'bare', on, 'run' if run else 'walk', i), air(step(shoe, on, run), .06 if on in ('stone', 'wood') else .02, .18, 5000), None, (.62 if run else .45) * (1 if shoe else .8))


def doors():
    A.R = np.random.default_rng(2532)
    latch = seq([(0, knock(1500, .006), .5), (.05, knock(900, .010), .7)])
    save('door_open', air(seq([(0, latch, .8), (.12, creak(.8, 70), .5), (.86, knock(130, .03), .35)]), .12, .4))
    save('door_shut', air(seq([(0, creak(.35, 85), .3), (.33, knock(105, .05), 1), (.36, latch, .5)]), .16, .5))
    save('door_locked', air(seq([(0, latch, .7), (.10, knock(170, .02), .8), (.24, knock(160, .02), .7), (.30, latch, .4)]), .12, .4))
    save('door_knock', air(seq([(k * .21, knock((235, 225, 240)[k], .024), 1 - .1 * k) for k in range(3)]), .16, .5))


if __name__ == '__main__':
    for k in sys.argv[1:] or ['voices', 'steps', 'doors']: {'voices': voices, 'steps': steps, 'doors': doors}[k]()
