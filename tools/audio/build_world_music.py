"""Cape & Crown: music for the regions of the world (Stage 1.72).

Original tunes, one or two for each musical region the game's ports lie in, for instruments its people played (or the
nearest we can stand behind) c.1500, in that music's own kind of scale -- including the ones a piano has no keys for:
the neutral thirds of the maqamat, the near-equal five and seven steps of Java, Siam and the balafon. They are ours, in
the manner of each tradition: none is a transcription of an old or sacred piece, and most of the traditions left no
notation from 1502 to copy. scripts/regions.gd says where each is heard.

    python tools/audio/build_world_music.py [name ...]    -> godot/assets/audio/music/*.ogg  (numpy, scipy, ffmpeg)

How a tune is written: scale degrees, "1 2 3:2 5' 6, r" -- 1 is the tonic, ' an octave up, , an octave down, :2 two units
long, r a rest, ~ a quick grace note from the step above, _ from the step below; bars (|) must add up (checked).
"""
import re
import sys

import numpy as np

import build_music as bm
from build_music import SR, RNG, Track, recorder, fiddle, lute, drone, tabor
from world_voices import (pluck, flute, reed, bowed, bars, gong, bell, choir, horn, pad, tanpura, skin, shaker, wood, jingle)

S = {  # scales, in cents from the tonic
    'major': (0, 200, 400, 500, 700, 900, 1100), 'mixo': (0, 200, 400, 500, 700, 900, 1000), 'dorian': (0, 200, 300, 500, 700, 900, 1000),
    'aeolian': (0, 200, 300, 500, 700, 800, 1000), 'phrygian': (0, 100, 300, 500, 700, 800, 1000), 'lydian': (0, 200, 400, 600, 700, 900, 1100),
    'hijaz': (0, 110, 385, 500, 700, 800, 1000), 'rast': (0, 200, 350, 500, 700, 900, 1050), 'bayati': (0, 145, 300, 500, 700, 800, 1000),
    'mayamalava': (0, 100, 400, 500, 700, 800, 1100), 'mohanam': (0, 200, 400, 700, 900), 'kafi': (0, 200, 300, 500, 700, 900, 1000),
    'slendro': (0, 240, 480, 720, 960), 'pelog': (0, 130, 270, 675, 790), 'siam': (0, 171, 343, 686, 857), 'balafon': (0, 185, 370, 700, 880),
    'gong': (0, 200, 400, 700, 900), 'yu': (0, 300, 500, 700, 1000), 'ritsu': (0, 200, 500, 700, 900), 'ryukyu': (0, 400, 500, 700, 1100),
    'mino': (0, 300, 500, 700, 1000)}
TOK = re.compile(r"([~_]?)([1-9])([',]*)(?::([\d.]+))?$")


def notes(line):
    out = []
    for tok in line.split():
        if tok == '|': continue
        if tok[0] == 'r':
            out.append((None, 0, '', float(tok[2:]) if ':' in tok else 1.0)); continue
        m = TOK.match(tok)
        assert m, 'bad token %r' % tok
        out.append((int(m.group(2)) - 1, m.group(3).count("'") - m.group(3).count(','), m.group(1), float(m.group(4) or 1)))
    return out


def length(line): return sum(x[3] for x in notes(line))


def pitch(tonic, scale, d, o):
    n = len(scale)
    return tonic * 2 ** ((scale[d % n] + 1200 * (d // n + o)) / 1200)


def play(T, voice, line, t, unit, tonic, scale, pan=0.0, gain=1.0, octave=0, late=0.0, human=0.008):
    for d, o, orn, ln in notes(line):
        dur = ln * unit
        if d is not None:
            f = pitch(tonic, scale, d, o + octave)
            at = max(0.0, t + late + RNG.normal(0, human))
            g = gain * (1 + 0.07 * RNG.standard_normal())
            if orn and dur > 0.18:
                gr = min(0.09, dur * 0.3)
                T.put(voice(pitch(tonic, scale, d + (1 if orn == '~' else -1), o + octave) if d > 0 or orn == '~' else f, gr), at, pan, g * 0.7)
                T.put(voice(f, (dur - gr) * 0.96), at + gr, pan, g)
            else:
                T.put(voice(f, dur * 0.96), at, pan, g)
        t += dur
    return t


def song(name, title, unit, bar, tonic, scale, parts, form, leads=None, acc=None, drums=None, kit=None, swell=None, tail=2.0, vary=None):
    """form: [(part or a number of bars without a tune, leads, accompaniments, drums), ...], each a string of one-letter
    names. An accompaniment is (voice, line, pan, gain, octave), its line repeated through the section. A drum part is
    (pattern, pan, gain): one character a step, spread over the bar, naming hits in `kit` (capitals louder), . a rest."""
    if WANT and name not in WANT: return
    sc = S[scale]
    for k, p in parts.items():
        assert abs(length(p) / bar % 1) < 1e-6, '%s part %s: %.2f units, bar %.1f' % (name, k, length(p), bar)
    nb = lambda s: s[0] if not isinstance(s[0], str) else sum(length(parts[c]) for c in s[0]) / bar
    total = sum(nb(s) for s in form) * bar * unit
    T = Track(total + tail + 4.5)
    if swell:                                             # a drone or pad under everything: [(voice, degree, octave, seconds each, gain)]
        for v, d, o, every, g in swell:
            t = 0.0
            while t < total:
                T.put(v(pitch(tonic, sc, d - 1, o), min(every * 1.25, total + tail + 2 - t)), t, RNG.uniform(-0.3, 0.3), g)
                t += every
    t = 0.0
    for sec in form:
        n = nb(sec)
        end = t + n * bar * unit
        if isinstance(sec[0], str):
            line = ' '.join(parts[c] for c in sec[0])
            for L in sec[1]:
                v, pan, g, o = leads[L][:4]
                play(T, v, line, t, unit, tonic, sc, pan, g, o, leads[L][4] if len(leads[L]) > 4 else 0.0)
        for A in sec[2]:
            v, line, pan, g, o = acc[A]
            u = t
            while u < end - 1e-6:
                u = play(T, v, line, u, unit, tonic, sc, pan, g, o)
        for D in sec[3]:
            pat, pan, g = drums[D]
            pat = pat.replace(' ', '')
            nbar = max(1, round(len(pat) / max(1, STEPS.get(name, 8))))
            step = nbar * bar * unit / len(pat)
            k = 0
            while t + k * step < end - 1e-6:
                c = pat[k % len(pat)]
                if c != '.':
                    T.put(kit[c.lower()](1.0 if c.isupper() else 0.6), max(0, t + k * step + RNG.normal(0, 0.005)), pan, g * RNG.uniform(0.88, 1.08))
                k += 1
        t = end
    T.finish(name, title)


WANT = set(sys.argv[1:])
STEPS = {}                                                # drum steps to a bar, by tune (8 unless said)

# ---- the instruments
harp = pluck(decay=0.7, damp=0.55, rolloff=1.3, pos=0.3, pair=0, ring=2.0)
gusli = pluck(decay=0.5, damp=0.6, rolloff=1.15, pos=0.2, pair=2.0, ring=2.2)
oud = pluck(decay=1.5, damp=0.85, rolloff=1.25, pos=0.2, pair=1.8, bend=14, ring=0.9, amp=0.2)
kora = pluck(decay=0.9, damp=0.7, rolloff=1.2, pos=0.16, pair=0, buzz=0.25, ring=1.6)
vina = pluck(decay=0.6, damp=0.35, rolloff=0.95, pos=0.1, pair=0, slide=22, bend=25, ring=1.4, amp=0.13)
guqin = pluck(decay=0.45, damp=0.5, rolloff=1.35, pos=0.25, pair=0, slide=14, ring=2.6, amp=0.2)
pipa = pluck(decay=2.0, damp=0.6, rolloff=0.9, pos=0.08, pair=0, ring=0.8, amp=0.12)
biwa = pluck(decay=1.4, damp=0.5, rolloff=0.9, pos=0.09, pair=0, buzz=0.35, bend=18, ring=1.4, amp=0.13)
gayageum = pluck(decay=0.9, damp=0.8, rolloff=1.2, pos=0.17, pair=0, slide=30, bend=20, ring=1.6)
sanshin = pluck(decay=3.2, damp=0.9, rolloff=0.95, pos=0.07, pair=0, ring=0.6, amp=0.17)
tonkori = pluck(decay=1.1, damp=0.9, rolloff=1.3, pos=0.4, pair=0, ring=1.5)
ney = flute(breath=0.16, partials=(1, 0.32, 0.12, 0.05), vib=0.006, rate=5.2, scoop=35, chiff=0.05, a=0.09)
bansuri = flute(breath=0.09, partials=(1, 0.22, 0.06, 0.02), vib=0.006, rate=5.0, scoop=45, chiff=0.04, a=0.08)
hitoyogiri = flute(breath=0.2, partials=(1, 0.25, 0.14, 0.05), vib=0.009, rate=4.2, scoop=70, chiff=0.10, a=0.1, delay=0.6)
xiao = flute(breath=0.11, partials=(1, 0.18, 0.05, 0.02), vib=0.005, rate=4.6, scoop=30, chiff=0.04, a=0.1)
daegeum = flute(breath=0.12, partials=(1, 0.35, 0.3, 0.14, 0.08), vib=0.011, rate=4.4, scoop=60, chiff=0.06, a=0.09)
suling = flute(breath=0.08, partials=(1, 0.12, 0.05), vib=0.008, rate=5.6, scoop=40, chiff=0.05, a=0.06)
panpipe = flute(breath=0.28, partials=(1, 0.05, 0.22, 0.02), vib=0.002, scoop=10, chiff=0.35, a=0.02)
ocarina = flute(breath=0.07, partials=(1, 0.03, 0.05), vib=0.005, scoop=25, chiff=0.06, a=0.04)
cedar = flute(breath=0.13, partials=(1, 0.28, 0.08, 0.03), vib=0.008, rate=4.7, scoop=80, chiff=0.10, a=0.07)
nose = flute(breath=0.15, partials=(1, 0.06, 0.02), vib=0.004, scoop=50, chiff=0.02, a=0.12)
shawm = reed(1.0, 0.005, formant=1200)
zurna = reed(1.05, 0.007, formant=1000, amp=0.13)
pipes = reed(1.0, 0.0, formant=1300, a=0.012, drone=True, amp=0.13)
pdrone = reed(0.9, 0.0, formant=500, a=0.6, drone=True, amp=0.05)
rebab = bowed(1.0, slide=40)
erhu = bowed(0.95, vib=0.009, slide=50, amp=0.18)
keyed = bowed(0.85, vib=0.002, a=0.05, amp=0.2)
balafon = bars((1, 3.0, 6.1), (6, 14, 22), (1, 0.3, 0.1), buzz=0.5, ring=0.7)
ranat = bars((1, 3.9, 8.8), (7, 16, 24), (1, 0.25, 0.08), ring=0.6)
khong = bars((1, 2.4, 4.1, 5.6), (2.6, 5, 9, 13), (1, 0.4, 0.2, 0.08), ring=1.6, click=0.05)
saron = bars((1, 2.71, 5.15), (1.8, 5, 10), (1, 0.28, 0.12), beat=3.2, ring=2.0, click=0.06)
gender = bars((1, 2.02, 4.0), (0.9, 3, 7), (1, 0.12, 0.04), beat=2.1, ring=2.6, click=0.02)
bonang = bars((1, 1.52, 2.9), (3, 6, 10), (1, 0.35, 0.15), beat=2.6, ring=1.2, click=0.05)
stones = bars((1, 2.3, 4.2), (3.5, 8, 14), (1, 0.3, 0.1), ring=1.2)
ageng = gong(0.3, 0.8)
chime = bell(1.1, 0.16)
great = bell(0.45, 0.3)
conch = horn(0.32, 420)
ivory = horn(0.26, 650, 0.06)
mens = choir('o', 5, amp=0.2)
hum = choir('m', 5, 0.5, amp=0.26)
people = choir('a', 6, 0.12, amp=0.16)
air = pad(0.07)
tan = tanpura()

frame = {'d': skin(78, 0.5, 0.04, 0.16, 0.12), 't': skin(330, 0.2, 0.01, 0.03, 0.9, 2000, 7000), 'j': jingle(), 'k': skin(420, 0.1, 0.01, 0.02, 0.5, 2500, 8000)}
hand = {'d': skin(72, 0.8, 0.03, 0.13, 0.15), 't': skin(300, 0.25, 0.015, 0.06, 0.5), 's': skin(420, 0.2, 0.01, 0.035, 1.0, 1500, 6000), 'x': shaker(), 'b': wood(880, 0.03, 0.22)}
india = {'d': skin(82, -0.22, 0.09, 0.22, 0.05), 't': skin(390, 0.03, 0.01, 0.10, 0.25), 'n': skin(520, 0.02, 0.01, 0.05, 0.4), 'c': jingle(0.14)}
logs = {'l': wood(150, 0.10), 'm': wood(215, 0.08), 'h': wood(320, 0.06), 'x': shaker(2500, 8000, 0.13), 'p': skin(62, 0.6, 0.04, 0.22, 0.1), 't': skin(150, 0.4, 0.02, 0.09, 0.3)}
mexica = {'h': skin(66, 0.5, 0.05, 0.24, 0.12), 't': skin(140, 0.3, 0.02, 0.08, 0.4), 'l': wood(262, 0.09), 'k': wood(350, 0.07), 'x': shaker(3500, 10000, 0.12)}
low = {'d': skin(58, 0.5, 0.05, 0.28, 0.08), 't': skin(120, 0.3, 0.02, 0.1, 0.2), 'x': shaker(2200, 7000, 0.16), 'w': skin(190, -0.35, 0.05, 0.10, 0.1)}
janggu = {'d': skin(85, 0.3, 0.03, 0.2, 0.1), 'k': skin(310, 0.1, 0.01, 0.04, 0.9, 2000, 7000), 'r': skin(300, 0.1, 0.01, 0.02, 0.5, 2500, 8000)}
java = {'k': skin(95, 0.3, 0.03, 0.16, 0.05), 't': skin(210, 0.2, 0.02, 0.07, 0.2), 'c': jingle(0.08)}
field = {'d': tabor, 't': lambda s: tabor(s * 0.7), 'j': jingle()}

A4 = 440.0
n = bm.freq


def europe():
    # Castile and Aragon: a romance over vihuela strums, castanets
    song('the_road_to_seville', 'The Road to Seville', 0.36, 6, n('E4'), 'phrygian', {
        'A': "1:2 1 2:2 3 | 4:2 3 2:3 | 3:2 4 5:2 4 | 3 2 1 2:3 | 5:2 5 6:2 5 | 4:2 3 4:3 | 3 4 3 2:2 ~1 | 1:6",
        'B': "1' 7 6 5:3 | 6 5 4 3:3 | 4:2 5 6 5 4 | 5:6 | 1' 7 6 5:2 6 | 4 5 4 3:2 2 | 3 2 1 2:2 ~1 | 1:6"},
        [(2, '', 's', ''), ('A', 'v', 's', ''), ('A', 'r', 's', 'c'), ('B', 'v', 's', 'c'), ('A', 'vr', 's', 'c'), ('B', 'r', 's', 'c'), ('A', 'v', 's', '')],
        {'v': (lambda f, d: lute(f, d, 0.8), 0.15, 1.9, 0), 'r': (recorder, -0.2, 0.75, 0)},
        {'s': (lute, "1,:1 5, 1 3 1 5, | 7,,:1 4, 7, 2 7, 4, | 6,,:1 3, 6, 1 6, 3, | 2,:1 5, 7, 2 7, 5,", -0.25, 1.0, 0)},
        {'c': ('k..kk.', 0.3, 0.35)}, {'k': wood(1900, 0.012, 0.3)})
    # Italy: a saltarello for shawm and lute
    song('serenissima', 'Serenissima', 0.19, 6, n('G4'), 'mixo', {
        'A': "1:2 2 3:2 4 | 5:2 5 4 3 2 | 3:2 4 5 4 3 | 2:3 2:3 | 1:2 2 3:2 4 | 5:2 6 5 4 3 | 4 3 2 3 2 7, | 1:3 1:3",
        'B': "5:2 6 7:2 6 | 5 6 5 4:3 | 4:2 5 6:2 5 | 4 5 4 3:3 | 3 4 5 4 3 2 | 3:2 1 2:2 7, | 1 2 3 2 1 7, | 1:3 1:3"},
        [(2, '', 'l', 'd'), ('A', 'r', 'l', ''), ('A', 'r', 'l', 'd'), ('B', 's', 'l', 'd'), ('B', 's', 'l', 'd'), ('A', 'sr', 'l', 'dj'), ('B', 'r', 'l', 'd'), ('A', 'sr', 'l', 'dj'), ('B', 'sf', 'l', 'dj'), ('A', 'sfr', 'l', 'dj')],
        {'s': (shawm, 0.15, 0.9, 0), 'r': (recorder, -0.2, 0.9, 1), 'f': (fiddle, -0.1, 0.8, 0)},
        {'l': (lute, "1,:3 5,:2 5, | 1,:3 5,:3 | 7,,:3 4,:2 4, | 5,,:3 5,:3", -0.3, 1.3, 0)},
        {'d': ('D..t.tD..t..', 0.25, 0.55), 'j': ('j.jj.j', 0.35, 0.8)}, field)
    # the North Sea: a slow pavan, recorders in consort
    song('wool_and_tin', 'Wool and Tin', 0.46, 4, n('D4'), 'dorian', {
        'A': "1:2 1 2 | 3:2 2 1 | 7,:2 1 2 | 2:4 | 3:2 4 5 | 5 4 3 2 | 1 7, 1:2 | 1:4",
        'B': "5:2 5 6 | 7:2 6 5 | 4 5 6 4 | 5:4 | 5 4 3 4 | 3 2 1 2 | 3 2 1 7, | 1:4",
        'C': "3 4 5 6 | 5:2 3:2 | 4 3 2 1 | 2:4 | 1:2 3:2 | 5 4 3 2 | 1 2 7, 7, | 1:4"},
        [('A', 'r', 'h', ''), ('A', 'rb', 'h', 'd'), ('B', 'f', 'h', 'd'), ('B', 'fb', 'h', 'd'), ('C', 'r', 'h', 'd'), ('A', 'rfb', 'h', 'd')],
        {'r': (recorder, 0.15, 0.9, 1), 'f': (fiddle, -0.2, 1.1, 0), 'b': (recorder, -0.1, 0.7, 0, 0.0)},
        {'h': (harp, "1,:2 5, 1 | 7,,:2 5, 7, | 6,,:2 3, 6, | 5,,:2 2, 5,", -0.25, 1.3, 0)}, {'d': ('D...t.t.', 0.2, 0.45)}, field)
    # Scotland and the Isles: a slow ground for the pipes, varied
    song('the_isles', 'The Isles', 0.62, 4, n('A3'), 'mixo', {
        'A': "1:2 _3 5 | 5:2 6 5 | 3:2 _2 1 | 2:4 | 1:2 _3 5 | 6:2 1' 6 | 5 3 2 3 | 1:4",
        'B': "5 _6 5 3 | 1':2 6 5 | 3 _5 3 2 | 2:4 | 5 _6 1' 6 | 5:2 3 5 | 2 _3 2 1 | 1:4"},
        [(1, '', '', ''), ('A', 'p', '', ''), ('B', 'p', '', ''), ('A', 'h', 'h', ''), ('B', 'ph', 'h', '')],
        {'p': (pipes, 0.1, 1.0, 1), 'h': (harp, -0.25, 1.4, 1)},
        {'h': (harp, "1, 5, 1 5, | 1, 5, 2 5, | 7,, 4, 7, 4, | 5,, 2, 5, 2,", -0.3, 1.0, 0)},
        swell=[(pdrone, 1, -1, 20.0, 1.0), (pdrone, 1, 0, 20.0, 0.7), (pdrone, 5, -1, 20.0, 0.6)])
    # Norway, Sweden, Finland, the Baltic: keyed fiddle over its drones
    song('skerry_light', 'Skerry Light', 0.4, 3, n('D4'), 'lydian', {
        'A': "1 3 5 | 5:2 4 | 3 4 5 | 3:3 | 2 3 4 | 5 6 5 | 4 3 2 | 1:3",
        'B': "5 6 7 | 1':2 7 | 6 5 6 | 5:3 | 5 4 3 | 4 5 6 | 5 4 2 | 1:3",
        'C': "1' 7 6 | 5 3 5 | 4 6 5 | 3:3 | 2 4 3 | 1 3 5 | 4 2 7, | 1:3"},
        [(2, '', 'g', ''), ('A', 'k', 'g', ''), ('A', 'k', 'g', ''), ('B', 'k', 'g', ''), ('A', 'kr', 'g', ''), ('C', 'k', 'g', ''), ('C', 'kr', 'g', ''), ('B', 'r', 'g', ''), ('A', 'k', 'g', '')],
        {'k': (keyed, 0.1, 1.15, 0), 'r': (recorder, -0.25, 0.5, 1)},
        {'g': (gusli, "1, 5, 1 | 1, 5, 2", -0.3, 0.8, 0)}, swell=[(drone, 1, -1, 14.0, 0.9)])
    # Muscovy: low voices, gusli and bells
    song('bells_over_the_dvina', 'Bells over the Dvina', 0.8, 4, n('A3'), 'aeolian', {
        'A': "1:2 2 3 | 2:2 1:2 | 3:2 4 5 | 4:4 | 3:2 4 3 | 2:2 7,:2 | 1 2 3 2 | 1:4",
        'B': "5:2 5 4 | 5:4 | 6:2 5 4 | 3:4 | 4 3 2:2 | 3 2 1:2 | 2 1 7,:2 | 1:4"},
        [(2, '', 'gb', ''), ('A', 'm', 'g', ''), ('B', 'ml', 'g', ''), ('A', 'ml', 'gb', ''), (2, '', 'gb', '')],
        {'m': (mens, 0.1, 1.0, 0), 'l': (mens, -0.2, 0.8, -1)},
        {'g': (gusli, "1,:0.5 5,:0.5 1:0.5 3:0.5 5:0.5 3:0.5 1:0.5 5,:0.5", -0.3, 0.7, 0), 'b': (great, "1:4 | 5,:2 1:2", 0.3, 0.35, 1)})


def islam():
    # the Ottoman and Mamluk Levant: a prelude on the reed flute, then a slow measure
    song('the_golden_horn', 'The Golden Horn', 0.34, 8, n('D4'), 'hijaz', {
        'P': "1:4 ~2:2 1:2 | 1:2 2 3:3 2:2 | 3:2 4:2 5:4 | 5 4 3 2 3:4 | 2:2 3 2 1:4",
        'A': "5:2 5 4 3:2 4 5 | 4 3 2 3 2:2 1:2 | 1 2 3 4 3:2 2 3 | 4 3 2 1 2:4 | 5:2 6 5 4:2 3 4 | 3 4 5 4 3:2 2:2 | 3 2 1 2 3 2 ~1:2 | 1:8",
        'B': "1':2 7 6 5:2 6 7 | 6 5 4 5 6:2 5:2 | 5 6 7 6 5 4 3 4 | 5:8 | 6:2 5 4 3:2 4 5 | 4 3 2 3 4 3 2:2 | 3 2 1 2 3 2 ~1:2 | 1:8"},
        [('P', 'n', '', ''), ('A', 'o', 'b', 'u'), ('A', 'on', 'b', 'u'), ('B', 'n', 'b', 'u'), ('A', 'on', 'b', 'u')],
        {'n': (ney, 0.1, 0.9, 1), 'o': (oud, -0.2, 1.7, 0)}, {'b': (oud, "1,:2 r 1, 5,,:2 1,:2", -0.3, 1.0, 0)},
        {'u': ('D.t.D.tk', 0.25, 0.7)}, frame, swell=[(air, 1, -1, 12.0, 0.8)])
    # the Maghreb: an Andalusi air, rebab and oud together
    song('gardens_of_tlemcen', 'Gardens of Tlemcen', 0.30, 6, n('G3'), 'rast', {
        'A': "1:2 1 2 3 4 | 5:2 4 3:3 | 4 3 2 3 4 5 | 4:3 3:3 | 5:2 6 5 4 3 | 4:2 3 2:3 | 3 2 1 7, 1 2 | 1:6",
        'B': "5 6 7 1':3 | 7 6 5 6:3 | 5 4 3 4 5 6 | 5:6 | 1' 7 6 5 6 4 | 5 4 3 2:3 | 3 4 3 2 1 7, | 1:6"},
        [(2, '', 'b', 'd'), ('A', 'o', 'b', 'd'), ('A', 'or', 'b', 'd'), ('B', 'r', 'b', 'dj'), ('B', 'orn', 'b', 'dj'), ('A', 'r', 'b', 'd'), ('A', 'orn', 'b', 'dj')],
        {'o': (oud, -0.2, 1.6, 0), 'r': (rebab, 0.2, 1.0, 0, 0.02), 'n': (ney, 0.0, 0.5, 1, 0.03)},
        {'b': (oud, "1,:3 5,:3 | 1,:3 5,,:3", -0.3, 1.1, 0)}, {'d': ('D..t.tD.t.t.', 0.25, 0.65), 'j': ('j.j.jj', 0.35, 0.8)}, frame)
    # Arabia, the Red Sea and the Gulf: the dhow crews' drums and clapping, a voice and oud
    STEPS['the_nakhoda'] = 8
    song('the_nakhoda', 'The Nakhoda', 0.21, 8, n('A3'), 'bayati', {
        'A': "1:2 2 3 4:2 3:2 | 4 3 2 3 1:4 | 1:2 2 3 4 5 4 3 | 4:4 r:4 | 5:2 4 3 4:2 3 2 | 3:2 2 1 2:4 | 1 2 3 2 1:2 7,:2 | 1:4 r:4",
        'H': "4:4 5:4 | 4:2 3:2 4:4 | 3:4 2:2 3:2 | 1:8"},
        [(2, '', '', 'm'), ('A', 'o', 'b', 'm'), ('H', 'v', 'b', 'mc'), ('A', 'on', 'b', 'mc'), ('H', 'v', 'b', 'mc'), ('A', 'o', 'b', 'mc'), ('H', 'v', 'b', 'mc'), ('A', 'on', 'b', 'mc'), ('H', 'v', 'b', 'm')],
        {'o': (oud, -0.2, 1.7, 0), 'n': (ney, 0.2, 0.5, 1, 0.02), 'v': (mens, 0.05, 1.1, 0)},
        {'b': (oud, "1,:3 1, r:2 5,,:2", -0.3, 1.1, 0)}, {'m': ('d.tkD.t.', 0.25, 0.7), 'c': ('..s...ss', -0.35, 0.35)}, dict(frame, s=skin(900, 0, 0.01, 0.012, 1.2, 1200, 5000, 0.02)))
    # the open desert coast by night: ney alone over a hum
    song('stars_over_ormuz', 'Stars over Ormuz', 0.75, 4, n('E4'), 'bayati', {
        'A': "1:3 ~2 | 3:2 2 1 | 2:4 | r:4 | 3:2 4 5 | 4:3 ~3 | 3:4 | r:4 | 5:2 6 5 | 4 3 4:2 | 3 2 3 2 | 1:4"},
        [(2, '', '', ''), ('A', 'n', '', ''), ('A', 'o', '', 'd')],
        {'n': (ney, 0.1, 0.8, 0), 'o': (oud, -0.15, 1.5, 0)}, {}, {'d': ('d.....t.', 0.2, 0.3)}, frame,
        swell=[(air, 1, -1, 11.0, 1.0), (air, 5, -1, 14.0, 0.6)])


def africa():
    # Senegambia and the Guinea coast: balafon and harp-lute in crossing rhythms
    STEPS['balafon_at_niumi'] = 12
    song('balafon_at_niumi', 'Balafon at Niumi', 0.16, 12, n('F3'), 'balafon', {
        'A': "5:2 4 5 r 3 5:2 3 2 r 1 | 3:2 2 3 r 1 2:2 1 5, r 1 | 5:2 4 5 r 3 5:2 1' 5 r 3 | 2:2 3 2 r 5, 1:3 r:3",
        'B': "1':2 5 1' r 5 4:2 5 3 r 2 | 5:2 3 5 r 3 2:2 3 1 r 5, | 1:2 2 3 r 5 4:2 3 2 r 3 | 2:2 1 5, r 5, 1:3 r:3"},
        [(2, '', 'k', ''), (2, '', 'kc', 'x'), ('A', 'b', 'kc', 'xd'), ('A', 'b', 'kc', 'xd'), ('B', 'b', 'kc', 'xdb'), ('A', 'bf', 'kc', 'xdb'), ('B', 'bf', 'kc', 'xdb'), ('B', 'b', 'k', 'xdb'), ('A', 'bf', 'kc', 'xdb'), ('A', 'b', 'k', 'xd'), (2, '', 'kc', 'x')],
        {'b': (balafon, 0.15, 1.2, 1), 'f': (ocarina, -0.2, 0.35, 1)},
        {'k': (kora, "1, 5, 1 r 3 5, 2 r 1 5, 3 r | 5,, 2, 5, r 1 3, 5, r 2 5, 1 r", -0.3, 1.2, 1), 'c': (balafon, "1:3 5,:3 1:3 3,:3", 0.35, 0.6, 0)},
        {'x': ('X.xX.xX.xX.x', 0.4, 0.6), 'd': ('D..t.sD.t.s.', -0.1, 0.6), 'b': ('B.b.bB.b.b.b', -0.4, 0.4)}, hand)
    # Benin and Kongo: ivory horns, thumb-played keys, deep drums
    STEPS['ivory_and_brass'] = 8
    song('ivory_and_brass', 'Ivory and Brass', 0.24, 8, n('C4'), 'mixo', {
        'A': "1:3 5,:3 1:2 | 2:3 1:3 r:2 | 1:3 5,:3 3:2 | 2:4 r:4",
        'K': "5 3 r 2 3 1 r 5, | 1 2 r 3 2 r 1:2 | 5 3 r 5 6 5 r 3 | 2 3 r 1 1:2 r:2"},
        [(2, '', '', 'd'), ('A', 'h', '', 'd'), ('K', 'l', 's', 'dx'), ('K', 'l', 's', 'dx'), ('AA', 'hv', 's', 'dx'), ('K', 'l', 's', 'dxb'), ('K', 'lv', 's', 'dxb'), ('A', 'h', 's', 'dxb'), ('K', 'l', 's', 'dx'), ('A', 'hv', '', 'd')],
        {'h': (ivory, 0.2, 0.9, 0), 'l': (bars((1, 5.4, 9.6), (3.5, 9, 16), (1, 0.12, 0.05), buzz=0.3, ring=1.0), -0.15, 1.0, 1), 'v': (people, -0.1, 0.5, 0)},
        {'s': (bars((1, 5.4), (3.5, 9), (1, 0.1), ring=1.0), "1 r 5, r 1 r 6, r | 1 r 5, 5, r 4, r:2", -0.35, 0.8, 0)},
        {'d': ('D..tD.t.D.tt.sD.', 0.1, 0.8), 'x': ('x.xXx.xX', 0.4, 0.5), 'b': ('B..b..b.', -0.4, 0.45)}, hand)
    # the Swahili coast: a taarab-like lilt before taarab: oud, flute and ngoma drums
    STEPS['kilwa_sands'] = 12
    song('kilwa_sands', 'Kilwa Sands', 0.17, 12, n('A3'), 'dorian', {
        'A': "1:3 3:2 2 1:3 5,:3 | 1:2 2 3:3 4:3 3:3 | 5:3 4:2 3 4:3 2:3 | 3:2 2 1:3 r:6 | 5:3 5:2 6 5:3 4:3 | 3:2 4 5:3 3:3 1:3 | 2:3 3:2 2 1:2 7, 2:3 | 1:6 r:6",
        'C': "1':6 7:3 6:3 | 5:6 r:6 | 6:3 5:3 4:3 3:3 | 5:6 r:6"},
        [(2, '', 'b', 'k'), ('A', 'o', 'b', 'kn'), ('A', 'on', 'b', 'kn'), ('C', 'v', 'b', 'kn'), ('C', 'vn', 'b', 'kn'), ('A', 'n', 'b', 'kn'), ('C', 'vn', 'b', 'kn'), (2, '', 'b', 'k')],
        {'o': (oud, -0.2, 1.7, 0), 'n': (ney, 0.2, 0.55, 1, 0.01), 'v': (people, 0.0, 0.85, 0)},
        {'b': (oud, "1,:3 5,:3 1:3 5,:3 | 7,,:3 4,:3 7,:3 4,:3", -0.3, 0.9, 0)},
        {'k': ('X.xx.xX.xx.x', 0.4, 0.55), 'n': ('D..t.tD.dt..', 0.05, 0.7)}, hand)


def india_():
    # the Malabar and Coromandel coasts: vina and mridangam over the drone
    song('monsoon_at_calicut', 'Monsoon at Calicut', 0.25, 8, n('D3'), 'mayamalava', {
        'P': "1:4 ~2:2 1:2 | 3:3 2 1:4 | 3:2 4:2 5:4 | 6 5 4 3 4:2 5:2 | 5:8",
        'A': "5:2 5 4 3 4 5:2 | 6 5 4 3 2:2 1:2 | 1 2 3 4 5:2 ~6:2 | 5:4 r:4 | 5 6 7 1':3 7 6 | 5 4 3 4 5 4 3 2 | 3:2 2 1 2:2 7,:2 | 1:4 r:4",
        'B': "1':2 1' 7 6 7 1':2 | 2' 1' 7 6 5:4 | 5 6 7 6 5 4 3 4 | 5:8 | 6 5 4 5 4 3 4 3 | 2 3 2 1 2 3 4 5 | 4 3 2 3 2 1 7, 2 | 1:8"},
        [('P', 'v', '', ''), ('A', 'v', '', 'm'), ('A', 'vf', '', 'm'), ('B', 'f', '', 'mc'), ('B', 'vf', '', 'mc'), ('A', 'v', '', 'mc')],
        {'v': (vina, -0.1, 1.9, 1), 'f': (bansuri, 0.2, 0.7, 2, 0.02)}, {}, {'m': ('D.tnD.tn d.tnttnn', 0.2, 0.6), 'c': ('C...c...', 0.4, 0.8)}, india,
        swell=[(tan, 5, -1, 3.2, 0.9), (tan, 1, 0, 1.6, 0.6), (tan, 1, -1, 3.2, 0.9)])
    # Gujarat, the Deccan and Bengal: a boatman's air for the bamboo flute
    song('sails_of_cambay', 'Sails of Cambay', 0.31, 6, n('E4'), 'mohanam', {
        'A': "1:2 2 3:3 | 5:2 4 3:3 | 3 4 5 4 3 2 | 3:6 | 5:2 1' 5 4 3 | 4:2 3 2:3 | 3 2 1 2 5, 2 | 1:6",
        'B': "5 4 5 1':3 | 2' 1' 5 1':3 | 5 4 3 4 5 4 | 3:6 | 1':2 5 4:2 3 | 2 3 4 3:3 | 2 3 2 1 5, 2 | 1:6"},
        [(2, '', 's', ''), ('A', 'f', 's', ''), ('A', 'f', 's', 'd'), ('B', 'f', 's', 'd'), ('B', 'fs', 's', 'dc'), ('A', 's', 's', 'dc'), ('A', 'fs', 's', 'dc')],
        {'f': (bansuri, 0.15, 0.9, 0), 's': (rebab, -0.2, 0.8, 0, 0.02)}, {'s': (vina, "1, 4, 1 2 1 4,", -0.3, 0.7, 0)},
        {'d': ('D.ntn.d.ntn.', 0.2, 0.5), 'c': ('C..c..', 0.4, 0.7)}, india, swell=[(tan, 1, -1, 1.86, 0.7), (tan, 4, -2, 3.72, 0.8)])


def southeast_asia():
    # Java, Bali and the Malay ports: bronze, in slendro -- the slow core tune, the quick doubling, gongs marking the cycle
    song('moon_over_majapahit', 'Moon over Majapahit', 0.36, 8, n('C4'), 'slendro', {
        'A': "3:2 2:2 3:2 5:2 | 3:2 2:2 1:2 5,:2 | 1:2 2:2 3:2 2:2 | 5:2 3:2 2:2 1:2",
        'B': "5:2 5:2 1':2 5:2 | 4:2 5:2 3:2 2:2 | 3:2 5:2 3:2 2:2 | 1:2 2:2 5,:2 1:2",
        'S': "5:4 4 5 3:2 | 2:3 3 2 1:3 | 1 2 3:4 5:2 | 3 2 1 2 1:4"},
        [('A', 's', 'g', ''), ('A', 'sd', 'gn', 'k'), ('B', 'sd', 'gn', 'k'), ('S', 'f', 'gnc', 'k'), ('A', 'sd', 'gnb', 'kc'), ('B', 'sdf', 'gnb', 'kc'), ('A', 's', 'g', 'k')],
        {'s': (saron, -0.1, 1.0, 0), 'd': (gender, 0.2, 0.7, 1, 0.36), 'f': (suling, 0.15, 0.8, 1)},
        {'g': (ageng, "1:32", 0.0, 1.3, -2), 'n': (gong(0.8, 0.4, 2.5), "r:4 5,:4 r:4 5,:4 r:4 5,:4 r:4 1:4", 0.3, 0.7, -1),
         'b': (bonang, "3 2 3 5 3 2 3 r | 3 2 1 2 1 5, 1 r", -0.35, 0.45, 1), 'c': (gender, "1 3 2 3 5 3 2 3", 0.3, 0.45, 1)},
        {'k': ('k..tk.tt', 0.2, 0.55), 'c': ('..c...c.', 0.4, 0.5)}, java)
    # the spice islands and the Philippines: kettle-gong rows and drums, brighter, in pelog
    song('clove_wind', 'Clove Wind', 0.17, 8, n('D4'), 'pelog', {
        'A': "1 r 3 4 r 3 4 5 | 4 r 3 2 r 3 1 r | 1 r 3 4 r 5 1' r | 5 4 r 3 4:2 r:2",
        'B': "1' r 5 4 r 5 1' r | 5 4 3 r 4 3 2 r | 3 r 4 5 r 4 3 2 | 3 2 r 5, 1:2 r:2"},
        [(4, '', '', 'k'), ('AA', 'b', 'g', 'k'), ('B', 'b', 'g', 'kl'), ('B', 'b', 'gs', 'kl'), ('AA', 'bf', 'gs', 'kl'), ('BB', 'bf', 'gs', 'kl'), ('AA', 'b', 'gs', 'kl'), ('B', 'bf', 'gs', 'kl'), ('A', 'b', 'g', 'k')],
        {'b': (bonang, -0.1, 1.1, 0), 'f': (suling, 0.2, 0.5, 1)},
        {'g': (gong(0.7, 0.6), "1:16", 0.2, 1.0, -2), 's': (saron, "1:2 4:2 3:2 4:2", 0.35, 0.5, 0)}, {'k': ('K.ktK.t.', 0.15, 0.6), 'l': ('M.m.hM.m', -0.35, 0.4)}, dict(java, m=wood(240, 0.06), h=wood(330, 0.05)))
    # Siam, Pegu, Cambodia and Champa: xylophone and gong-circle, seven near-equal steps
    song('river_of_kings', 'River of Kings', 0.27, 8, n('F4'), 'siam', {
        'A': "3:2 2 3 5:2 3 5 | 1':2 5 3 5:4 | 5 4 3 4 3 2 1 2 | 3:4 r:4 | 1:2 2 3 2:2 1 5, | 1 2 3 5 3:4 | 2 3 2 1 5,:2 2:2 | 1:8",
        'B': "5:3 4 5:2 1':2 | 2' 1' 5 1' 5:4 | 4 5 4 3 2 3 5 4 | 3:8 | 5 3 2 3 1 2 3 5 | 3:2 2:2 1:4 | 5, 1 2 3 2 1 5, 2 | 1:8"},
        [(2, '', 'k', 'd'), ('A', 'r', 'k', 'dc'), ('A', 'rp', 'k', 'dc'), ('B', 'p', 'k', 'dc'), ('B', 'rp', 'k', 'dc'), ('A', 'r', 'k', 'dc'), (2, '', 'k', '')],
        {'r': (ranat, -0.15, 1.2, 0), 'p': (reed(0.85, 0.008, formant=850, amp=0.11), 0.2, 0.7, 0, 0.015)},
        {'k': (khong, "1:2 3:2 5:2 3:2 | 1:2 2:2 5,:2 1:2", 0.3, 0.6, -1)}, {'d': ('k.t.kk.t', 0.1, 0.5), 'c': ('c...C...', 0.4, 0.8)}, java)


def east_asia():
    # China: the seven-stringed qin and the end-blown xiao
    song('pearl_river_lanterns', 'Pearl River Lanterns', 0.52, 4, n('G3'), 'gong', {
        'A': "5:2 1' 5 | 4:2 3:2 | 2 3 4 3 | 2:4 | 3:2 4 5 | 4 3 2:2 | 1 2 3 5, | 1:4",
        'B': "1':2 2' 1' | 5:4 | 4 5 1' 5 | 4:4 | 5 4 3 2 | 3:2 1:2 | 2 3 2 5, | 1:4"},
        [(2, '', 'q', ''), ('A', 'g', '', ''), ('A', 'xg', 'q', ''), ('B', 'x', 'qp', 'w'), ('B', 'xe', 'qp', 'w'), ('A', 'xge', 'q', 'w'), (1, '', 'q', '')],
        {'g': (guqin, -0.15, 2.0, 0), 'x': (xiao, 0.15, 0.9, 1), 'e': (erhu, -0.05, 0.6, 0, 0.02)},
        {'q': (guqin, "1,:2 4,:2 | 5,,:2 3,:2", -0.25, 1.2, 0), 'p': (pipa, "1:0.5 3:0.5 4:0.5 3:0.5 5:0.5 4:0.5 3:0.5 2:0.5", 0.35, 0.5, 1)},
        {'w': ('w.......', 0.3, 0.25)}, {'w': wood(700, 0.04, 0.4)})
    song('tribute_ships', 'Tribute Ships', 0.24, 8, n('D4'), 'yu', {
        'A': "1:2 2 3 4:2 3 4 | 5:2 4 3 4:4 | 3 4 3 2 1:2 2 3 | 2:4 r:4 | 4:2 5 4 3:2 2 3 | 4 3 2 3 1:4 | 2 3 4 2 3 2 1 5, | 1:4 r:4",
        'B': "1':2 5 4 5:2 1':2 | 5 4 3 4 5:4 | 4 5 4 3 2 3 4 3 | 4:8 | 5 4 5 1' 5 4 3 2 | 3:2 4:2 2:4 | 3 2 1 2 3 2 5, 2 | 1:8"},
        [(2, '', 'p', 'd'), ('A', 'p', 'b', 'dw'), ('A', 'pe', 'b', 'dw'), ('B', 'e', 'pb', 'dwg'), ('B', 'ex', 'pb', 'dwg'), ('A', 'pex', 'b', 'dwg'), ('B', 'px', 'b', 'dw')],
        {'p': (pipa, -0.2, 1.8, 0), 'e': (erhu, 0.1, 1.0, 0, 0.01), 'x': (xiao, 0.25, 0.6, 1)},
        {'p': (pipa, "1 4 3 4 1 4 2 4", 0.35, 0.7, 0), 'b': (guqin, "1,:4 4,:4", -0.3, 1.2, 0)},
        {'d': ('D..tD.t.', 0.15, 0.45), 'w': ('..w...w.', 0.4, 0.3), 'g': ('G...............', 0.3, 0.6)},
        {'d': skin(80, 0.4, 0.04, 0.18, 0.1), 't': skin(260, 0.2, 0.02, 0.05, 0.5), 'w': wood(760, 0.04, 0.35), 'g': lambda s: gong(1.2, 0.4)(150, 0.5) * s})
    # Japan: the one-node bamboo flute and the lute of the blind priests; as much silence as sound
    song('sakai_by_night', 'Sakai by Night', 0.85, 4, n('D4'), 'ritsu', {
        'A': "1:3 ~2 | 3:4 | 4:2 3 2 | 1:4 | r:2 5,:2 | 1:2 2 3 | 2:4 | r:4 | 4:3 ~5 | 4 3 2:2 | 3 2 1 5, | 1:4"},
        [(1, '', 'b', ''), ('A', 'h', 'b', 'w'), ('A', 'hb', 'b', 'w')],
        {'h': (hitoyogiri, 0.1, 0.9, 0), 'b': (biwa, -0.2, 1.2, 0, 0.03)},
        {'b': (biwa, "1,:0.15 4,:0.15 1:1.7 r:2 | r:4 | 5,,:0.15 2,:0.15 5,:3.7 | r:4", -0.25, 1.5, 0)}, {'w': ('w...............', 0.35, 0.35)}, {'w': wood(1100, 0.02, 0.4)},
        swell=[(air, 1, -1, 13.0, 0.5)])
    song('inland_sea', 'The Inland Sea', 0.42, 4, n('G4'), 'ritsu', {
        'A': "1:2 2 3 | 4:2 3:2 | 2 3 2 1 | 5,:4 | 1 2 3 4 | 5:2 4:2 | 3 2 1 2 | 1:4",
        'B': "4:2 5 4 | 1':2 5:2 | 4 3 4 5 | 4:4 | 3:2 4 3 | 2 1 5,:2 | 1 3 2 5, | 1:4"},
        [(2, '', 'k', ''), ('A', 'f', 'k', 'd'), ('A', 'f', 'k', 'dw'), ('B', 'fh', 'k', 'dw'), ('B', 'f', 'k', 'dw'), ('A', 'fh', 'k', 'dw'), (1, '', 'k', '')],
        {'f': (flute(breath=0.12, partials=(1, 0.4, 0.2, 0.1), vib=0.007, scoop=50, chiff=0.12, a=0.05), 0.15, 0.8, 0), 'h': (hitoyogiri, -0.15, 0.5, -1, 0.03)},
        {'k': (biwa, "1, 4, 1 4, | 5,, 2, 5, 2,", -0.25, 1.0, 0)}, {'d': ('D...t...d.t.....', 0.2, 0.5), 'w': ('....w...', 0.4, 0.25)},
        {'d': skin(90, 0.4, 0.03, 0.15, 0.1), 't': skin(330, 0.15, 0.02, 0.06, 0.5), 'w': wood(1100, 0.02, 0.4)})
    # Korea: twelve-stringed zither and the great bamboo flute, in long threes
    song('morning_calm', 'Morning Calm', 0.40, 6, n('F3'), 'ritsu', {
        'A': "1:3 2 3:2 | 4:3 3 2:2 | 3:4 ~2:2 | 1:6 | 4:3 5 4:2 | 1':3 5 4:2 | 3 4 3 2 1 2 | 1:6",
        'B': "1':3 ~2' 1':2 | 5:3 4 5:2 | 4:2 3 4 5 4 | 3:6 | 4:3 3 2:2 | 3:2 2 1:3 | 2 3 2 1 5,:2 | 1:6"},
        [(2, '', 'g', 'j'), ('A', 'g', '', 'j'), ('A', 'dg', '', 'j'), ('B', 'd', 'g', 'j'), ('A', 'dg', 'g', 'j')],
        {'g': (gayageum, -0.15, 2.0, 0), 'd': (daegeum, 0.15, 0.75, 1)}, {'g': (gayageum, "1, 4, 1 2 1 4,", -0.3, 1.0, 0)},
        {'j': ('D..k.rd.kr..', 0.2, 0.5)}, janggu)
    # Ryukyu: the snakeskin three-string and its island scale
    song('naha_harbour', 'Naha Harbour', 0.29, 4, n('C4'), 'ryukyu', {
        'A': "1 r 2 3 | 4:2 3 4 | 5 4 3 2 | 3:4 | 4 5 1' 5 | 4 3 4:2 | 3 2 1 5, | 1:4",
        'B': "1':2 5 1' | 5 4 3 4 | 2 3 4 5 | 4:4 | 3 4 3 2 | 1:2 2 3 | 2 1 5, 2 | 1:4"},
        [(4, '', 's', ''), ('A', 's', 's', ''), ('A', 's', 's', 'dw'), ('B', 'sv', 's', 'dw'), ('B', 'sf', 's', 'dw'), ('A', 'sv', 's', 'dw'), ('A', 'sf', 's', 'dw'), ('B', 'sv', 's', 'dw'), ('A', 's', 's', 'dw')],
        {'s': (sanshin, -0.1, 1.9, 0), 'v': (people, 0.1, 0.55, 0, 0.02), 'f': (suling, 0.2, 0.45, 1)},
        {'s': (sanshin, "1, 4, 1 4,", -0.3, 0.9, 0)}, {'d': ('D...d.t.', 0.2, 0.5), 'w': ('..w...w.', 0.4, 0.4)},
        {'d': skin(95, 0.4, 0.03, 0.12, 0.1), 't': skin(240, 0.2, 0.02, 0.05, 0.4), 'w': wood(1400, 0.015, 0.4)})
    # the Ainu: the five-stringed tonkori, each string one note, a pattern turning on itself
    song('tonkori', 'Tonkori', 0.23, 8, n('D4'), 'gong', {
        'A': "1 4, 2 4, 1 4, 5, r | 1 4, 2 3 2 4, 1 r | 3 1 2 4, 1 4, 5, r | 1 5, 4, 5, 1:2 r:2",
        'V': "1:4 2:4 | 1:8 | 5,:4 1:4 | 1:8"},
        [('A', 't', '', ''), ('AA', 't', '', ''), ('A', 't', 'v', ''), ('A', 't', '', 'b'), ('AA', 't', 'v', 'b'), ('AA', 't', '', 'b'), ('A', 't', '', '')],
        {'t': (tonkori, -0.05, 2.0, 0)}, {'v': (hum, "1:8 | 2:4 1:4 | 5,:8 | 1:8", 0.1, 0.8, -1)}, {'b': ('d.......', 0.1, 0.3)}, low)


def oceania():
    # Polynesia: shark-skin drums, slit drums, conch and voices
    song('voyaging_canoes', 'Voyaging Canoes', 0.19, 8, n('G3'), 'major', {
        'A': "1:4 3:2 4:2 | 5:6 r:2 | 5:2 4:2 3:2 2:2 | 3:6 r:2 | 3:4 4:2 5:2 | 6:4 5:4 | 3:2 2:2 1:2 2:2 | 1:6 r:2",
        'B': "5:4 5:4 | 6:2 5:2 3:4 | 4:4 3:2 2:2 | 3:8"},
        [(2, '', 'c', ''), (2, '', '', 'p'), (4, '', '', 'pt'), ('A', 'v', '', 'pt'), ('B', 'vw', '', 'pto'), ('A', 'vw', '', 'pto'), ('B', 'n', '', 'p'), ('A', 'vw', '', 'pto'), ('A', 'vw', '', 'pto'), (4, '', '', 'pto'), (2, '', 'c', '')],
        {'v': (people, 0.05, 1.2, 0), 'w': (mens, -0.2, 0.9, -1), 'n': (nose, 0.2, 0.7, 1)},
        {'c': (conch, "1:12 r:4", 0.2, 1.0, 0)}, {'p': ('P.p.P.pp', 0.0, 0.9), 't': ('T.ttT.t.', 0.2, 0.5), 'o': ('L.mhL.mhLm.hLmhh', -0.35, 0.4)}, logs)
    # Hawai'i and the Marquesas by night: a nose flute
    song('nose_flute', 'Under the Breadfruit', 0.62, 4, n('A3'), 'gong', {
        'A': "3:2 4 3 | 2:2 1:2 | 2 3 2 1 | 5,:4 | 1:2 2 3 | 4:2 3:2 | 2 1 2 5, | 1:4", 'B': "4:2 5 4 | 3:4 | 2 3 4 3 | 2:4 | 3:2 2 1 | 2:2 5,:2 | 1 2 1 5, | 1:4"},
        [(2, '', 'v', ''), ('A', 'n', 'v', ''), ('B', 'n', 'v', 'p'), ('A', 'n', 'v', 'p')], {'n': (nose, 0.1, 1.1, 1)}, {'v': (hum, "1:8 | 4,:8", -0.1, 0.9, 0)},
        {'p': ('p.......', 0.1, 0.35)}, logs)
    # Melanesia: bundled panpipes handing the tune across, garamut slit drums
    STEPS['garamut'] = 8
    song('garamut', 'Garamut', 0.2, 8, n('C4'), 'gong', {
        'A': "1 3 1 4 3 1 3 r | 4 3 4 5 4 3 1 r | 1 3 1 4 3 4 5 r | 4 3 1 3 1:2 r:2", 'B': "5 4 5 1' 5 4 3 r | 4 5 4 3 1 3 4 r | 5 4 3 4 3 1 5, r | 1 3 4 3 1:2 r:2"},
        [(4, '', '', 'g'), ('AA', 'p', '', 'g'), ('AA', 'pq', 'l', 'gx'), ('BB', 'pq', 'l', 'gx'), ('AA', 'pq', 'l', 'gx'), ('B', 'p', 'l', 'g'), ('BB', 'pq', 'l', 'gx'), ('A', 'pq', 'l', 'gx'), (2, '', '', 'g')],
        {'p': (panpipe, -0.3, 0.8, 1), 'q': (panpipe, 0.3, 0.55, 1, 0.1)}, {'l': (panpipe, "1:4 4,:4 | 5,:4 1:4", 0.0, 0.7, 0)},
        {'g': ('L.lmL.mhLl.mL.h.', 0.0, 0.8), 'x': ('x.X.x.X.', 0.4, 0.5)}, logs)


def americas():
    # Mexico and the Maya coast: upright drum, two-toned log drum, clay flutes, shells on the dancers' ankles
    song('feathered_serpent', 'Feathered Serpent', 0.22, 8, n('E4'), 'mino', {
        'A': "1:2 2:2 3:2 2:2 | 1:4 5,:2 r:2 | 1:2 2:2 4:2 3:2 | 2:6 r:2 | 4:2 5 4 3:2 2:2 | 3:4 1:4 | 2:2 1:2 5,:2 1:2 | 1:6 r:2",
        'B': "5:4 4:2 5:2 | 1':6 r:2 | 5 4 3 4 5:2 4:2 | 3:6 r:2"},
        [(1, '', 'c', ''), (3, '', '', 'h'), (2, '', '', 'hl'), ('A', 'o', '', 'hl'), ('A', 'op', '', 'hlx'), ('B', 'o', '', 'hlx'), ('B', 'op', '', 'hlx'), ('A', 'op', '', 'hlx'), (2, '', '', 'hlx'), ('B', 'o', '', 'hl'), (2, '', 'c', 'h')],
        {'o': (ocarina, 0.15, 0.9, 1), 'p': (ocarina, -0.2, 0.55, 0, 0.02)}, {'c': (conch, "1,:7 r", 0.1, 1.2, 0)},
        {'h': ('H..tH.t.', 0.0, 0.85), 'l': ('L.kLkL.k', 0.25, 0.45), 'x': ('X.x.X.x.', -0.35, 0.55)}, mexica)
    # the Andes and Peru's desert coast: panpipes in pairs over a slow drum
    song('tumbes_shore', 'Tumbes Shore', 0.3, 4, n('E4'), 'mino', {
        'A': "1 2 3:2 | 4 3 2 3 | 4 5 4:2 | 3:4 | 4 3 2 1 | 2:2 3 2 | 1 5, 1:2 | 1:4",
        'B': "5 1' 5:2 | 4 5 4 3 | 4:2 3 2 | 3:4 | 5 4 3 2 | 3 2 1:2 | 2 1 5, 2 | 1:4"},
        [(2, '', '', 'b'), ('A', 'p', '', 'b'), ('A', 'pq', 'l', 'b'), ('B', 'p', 'l', 'bx'), ('B', 'pq', 'l', 'bx'), ('A', 'o', 'l', 'b'), ('A', 'pqo', 'l', 'bx'), ('B', 'pqo', 'l', 'bx'), ('A', 'pq', 'l', 'b')],
        {'p': (panpipe, -0.3, 0.9, 0), 'q': (panpipe, 0.3, 0.6, -1, 0.02), 'o': (cedar, 0.05, 0.7, 0)}, {'l': (panpipe, "1,:2 4,:2 | 3,:2 4,:2", 0.1, 0.6, 0)},
        {'b': ('D..dD...', 0.0, 0.7), 'x': ('x.X.x.X.', 0.35, 0.4)}, low)
    # the Caribbean, Brazil and the Main: rattles, a log drum, cane flutes and voices answering
    song('areyto', 'Areyto', 0.21, 8, n('A3'), 'gong', {
        'A': "3:2 3 4 3:2 1:2 | 2:2 1 2 5,:4 | 1:2 2 3 4:2 3:2 | 2:4 r:4", 'R': "5:2 4:2 3:4 | 4:2 3:2 2:4 | 3:2 2:2 1:2 2:2 | 1:4 r:4"},
        [(2, '', '', 'x'), (2, '', '', 'xm'), ('A', 'v', '', 'xm'), ('R', 'w', '', 'xm'), ('A', 'v', '', 'xm'), ('R', 'wv', '', 'xmd'), ('A', 'f', '', 'xmd'), ('R', 'f', '', 'xmd'), ('A', 'vf', '', 'xmd'), ('R', 'wvf', '', 'xmd'), ('A', 'v', '', 'xm'), ('R', 'wv', '', 'xm')],
        {'v': (choir('a', 2, 0.08, 0.2), 0.05, 1.0, 1), 'w': (people, -0.1, 1.0, 0), 'f': (cedar, 0.25, 0.7, 1)}, {},
        {'x': ('X.xxX.x.', 0.4, 0.8), 'm': ('L.m.L.ml', -0.1, 0.6), 'd': ('P...P.p.', 0.0, 0.6)}, logs)
    # and at night in the hammocks: two cane flutes and a gourd
    song('hammock_and_tide', 'Hammock and Tide', 0.55, 6, n('D4'), 'gong', {
        'A': "3:2 4 3:3 | 2:2 1 2:3 | 3:2 4 5:2 4 | 3:6 | 4:2 3 2:3 | 1:2 2 5,:3 | 1 2 3 2:2 5, | 1:6",
        'B': "5:3 4:2 5 | 1':3 5:3 | 4:2 3 4:2 5 | 3:6 | 2:3 3:2 4 | 3:2 2 1:3 | 2:2 1 5,:2 2 | 1:6"},
        [(2, '', 'h', 'x'), ('A', 'f', 'h', 'x'), ('B', 'fg', 'h', 'xm')], {'f': (nose, 0.15, 1.0, 0), 'g': (cedar, -0.2, 0.55, -1, 0.02)},
        {'h': (hum, "1:6 | 4,:6", -0.1, 0.8, -1)}, {'x': ('x..x..', 0.35, 0.6), 'm': ('m..l..', -0.3, 0.3)}, logs)
    # the eastern woodlands: the cedar flute, a water drum
    song('long_river', 'Long River', 0.62, 4, n('F#4'), 'mino', {
        'A': "5:2 ~4 3 | 4:3 r | 3 2 1:2 | r:4 | 1:2 2 3 | 4:2 ~3 2 | 1:3 r | r:4", 'B': "4:2 5 1' | 5:3 r | 4 3 4 2 | 3:3 r | 2:2 3 2 | 1:2 5,:2 | 1:4 | r:4"},
        [(1, '', '', 'w'), ('A', 'c', '', 'w'), ('B', 'c', '', 'wx'), ('A', 'ch', '', 'wx')], {'c': (cedar, 0.1, 0.9, 0), 'h': (hum, -0.15, 0.7, -2)}, {},
        {'w': ('w.w.w.w.', -0.1, 0.45), 'x': ('..x...x.', 0.35, 0.4)}, low, swell=[(air, 1, -2, 12.0, 0.7)])
    # and a round dance in the longhouse: water drum, horn rattle, a leader and those who answer him
    song('longhouse_fire', 'Longhouse Fire', 0.25, 4, n('A3'), 'mino', {
        'A': "4:2 4 3 | 4 3 2:2 | 4 4 3 2 | 1:3 r", 'R': "2:2 3 2 | 1:3 r | 2 1 5,:2 | 1:3 r", 'B': "5:2 5 4 | 5 4 3:2 | 4:2 3 2 | 3:3 r"},
        [(4, '', '', 'w'), (2, '', '', 'wx'), ('A', 'v', '', 'wx'), ('R', 'g', '', 'wx'), ('A', 'v', '', 'wx'), ('R', 'g', '', 'wx'), ('B', 'v', '', 'wx'), ('R', 'g', '', 'wx'), ('A', 'f', '', 'w'), ('R', 'f', '', 'w'),
         ('B', 'v', '', 'wx'), ('R', 'g', '', 'wx'), ('A', 'v', '', 'wx'), ('R', 'g', '', 'wx'), ('B', 'vf', '', 'wx'), ('R', 'gf', '', 'wx'), ('A', 'v', '', 'wx'), ('R', 'g', '', 'wx'), (2, '', '', 'wx')],
        {'v': (choir('a', 2, 0.07, 0.2), 0.1, 1.0, 0), 'g': (people, -0.1, 0.9, 0), 'f': (cedar, 0.2, 0.7, 1)}, {},
        {'w': ('W.w.W.w.', -0.05, 0.9), 'x': ('x.X.x.X.', 0.35, 0.7)}, low)
    # the north-west coast: box drums in the great houses
    song('cedar_coast', 'Cedar Coast', 0.33, 4, n('D3'), 'mino', {
        'A': "4:2 4 3 | 4:3 r | 3:2 2 1 | 2:3 r | 4:2 3 2 | 1:3 r | 2 1 5,:2 | 1:4"},
        [(4, '', '', 'd'), ('A', 'v', '', 'd'), ('A', 'vl', '', 'dx'), ('A', 'f', '', 'd'), ('A', 'vl', '', 'dx'), ('A', 'vlf', '', 'dx'), (2, '', '', 'd')],
        {'v': (people, 0.05, 1.0, 1), 'l': (mens, -0.15, 0.9, 0), 'f': (cedar, 0.2, 0.6, 2)}, {}, {'d': ('D.d.D.d.', 0.0, 0.9), 'x': ('..x...x.', 0.35, 0.5)}, low)
    # Patagonia and the Horn: almost nothing
    song('the_uttermost_south', 'The Uttermost South', 0.95, 4, n('C4'), 'mino', {
        'A': "1:3 ~2 | 3:4 | r:4 | 4:2 3 2 | 1:4 | r:4 | 5,:2 1:2 | 2:4 | 1:4"},
        [(2, '', '', ''), ('A', 'h', '', ''), ('A', 'c', '', 'd')], {'h': (hum, 0.0, 1.0, -1), 'c': (cedar, 0.15, 0.6, 0)}, {}, {'d': ('d.......', 0.1, 0.35)}, low,
        swell=[(air, 1, -1, 13.0, 1.0), (air, 4, -1, 17.0, 0.7), (air, 5, 0, 19.0, 0.35)])


def open_sea():
    # out of sight of land: the ship's own music, thin over a great deal of water
    song('blue_water', 'Blue Water', 0.5, 6, n('D4'), 'mixo', {
        'A': "5:3 3:2 4 | 5:6 | 6:3 5:2 3 | 2:6 | 3:3 5:2 6 | 1':3 6:3 | 5:2 3 2:3 | 1:6", 'B': "1':3 7:2 6 | 5:6 | 4:3 5:2 6 | 5:6 | 3:2 4 5:3 | 6:2 5 3:3 | 2:3 3:2 2 | 1:6"},
        [(2, '', 'l', ''), ('A', 'r', 'l', ''), ('B', 'f', 'l', ''), ('A', 'rf', 'l', '')], {'r': (recorder, 0.15, 0.7, 0), 'f': (fiddle, -0.15, 0.9, 0)},
        {'l': (lute, "1,:1 5, 1 3 1 5, | 7,,:1 4, 7, 2 7, 4,", -0.25, 0.9, 0)}, swell=[(air, 1, -1, 14.0, 0.8), (air, 5, -1, 18.0, 0.5)])
    song('the_doldrums', 'The Doldrums', 0.9, 4, n('A3'), 'dorian', {
        'A': "1:4 | 3:2 2:2 | 5:4 | r:4 | 4:2 3:2 | 2:4 | 1:3 ~2 | 1:4"},
        [(2, '', 'h', ''), ('A', 'l', 'h', ''), ('A', 'f', 'h', '')], {'l': (lambda f, d: lute(f, d, 0.7), 0.1, 2.0, 1), 'f': (fiddle, -0.1, 0.8, 0)}, {'h': (harp, "1:1 5 r:2 | r:1 4 r:2", -0.3, 0.8, 0)},
        swell=[(air, 1, -1, 12.0, 1.1), (air, 5, -1, 15.0, 0.8), (air, 3, 0, 21.0, 0.3)])
    song('ice_blink', 'Ice Blink', 1.0, 4, n('E4'), 'aeolian', {
        'A': "1:4 | 5:4 | 3:2 4:2 | 2:4 | r:4 | 7,:4 | 1:4 | r:4"},
        [(2, '', 'c', ''), ('A', 'v', 'c', ''), ('A', 'v', 'cs', '')], {'v': (choir('u', 5, 0.9, 0.2), 0.0, 1.0, 0)},
        {'c': (chime, "r:1 5':1.5 1':1.5 r:4 3':2.5 r:1.5 | r:2 7:3 r:3", 0.25, 0.6, 1), 's': (stones, "r:3 1:5 | r:5 5:3", -0.3, 0.5, 0)},
        swell=[(air, 1, -1, 14.0, 1.0), (air, 5, 0, 17.0, 0.4), (air, 1, -2, 19.0, 0.8)])


DRUM_STEPS = {'the_road_to_seville': 6, 'serenissima': 12, 'gardens_of_tlemcen': 12, 'sails_of_cambay': 12, 'morning_calm': 12, 'sakai_by_night': 16, 'hammock_and_tide': 6}
ALL = (europe, islam, africa, india_, southeast_asia, east_asia, oceania, americas, open_sea)

if __name__ == '__main__':
    STEPS.update(DRUM_STEPS)
    for g in ALL:
        g()
