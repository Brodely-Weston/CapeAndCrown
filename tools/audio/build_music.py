"""Cape & Crown: background music (Stage 1.28).

Four short, mild instrumentals in the manner of early-16th-century dance tunes and sailors' airs: modal melodies
(Dorian, Aeolian, Mixolydian) on instruments a Portuguese or Spanish ship's company might have heard c.1500 —
recorder, fiddle (rebec/vielle), lute, a hurdy-gurdy drone and a pipe-and-tabor drum. All tunes are original.
Everything is synthesised here (additive voices, a plucked-string model and a generated room reverb); no samples.

    python tools/audio/build_music.py        -> godot/assets/audio/music/*.ogg  (needs numpy, scipy and ffmpeg)
"""
import os
import re
import subprocess
import tempfile

import numpy as np
from scipy.signal import fftconvolve

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'godot', 'assets', 'audio', 'music')
RNG = np.random.default_rng(1502)

NOTE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def freq(name):
    m = re.fullmatch(r'([A-G])([#b]?)(-?\d)', name)
    n = NOTE[m.group(1)] + {'': 0, '#': 1, 'b': -1}[m.group(2)] + (int(m.group(3)) + 1) * 12
    return 440.0 * 2.0 ** ((n - 69) / 12.0)


def parse(line):
    """'A3 D4:2 | F4 r:2' -> [(note or None, length in units)]; bars ('|') are only for reading."""
    out = []
    for tok in line.split():
        if tok == '|':
            continue
        nm, _, ln = tok.partition(':')
        out.append((None if nm == 'r' else nm, float(ln) if ln else 1.0))
    return out


# ------------------------------------------------------------------ voices (each returns a mono note, float64)

def env(n, a, r, sustain=1.0):
    e = np.full(n, sustain)
    na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    e[:na] = np.linspace(0.0, sustain, na)
    if nr < n:
        e[-nr:] *= np.linspace(1.0, 0.0, nr) ** 1.5
    return e


def vibrato(t, f, depth, delay, rate=5.2):
    ramp = np.clip((t - delay) / 0.4, 0.0, 1.0)
    return 2 * np.pi * np.cumsum(f * (1.0 + depth * ramp * np.sin(2 * np.pi * rate * t + RNG.uniform(0, 6)))) / SR


def noise_band(n, lo, hi):
    x = RNG.standard_normal(n)
    X = np.fft.rfft(x)
    fr = np.fft.rfftfreq(n, 1 / SR)
    X[(fr < lo) | (fr > hi)] = 0
    y = np.fft.irfft(X, n)
    return y / (np.abs(y).max() + 1e-9)


def recorder(f, dur):
    n = int((dur + 0.12) * SR)
    t = np.arange(n) / SR
    ph = vibrato(t, f, 0.004, 0.35, 4.8)
    s = np.sin(ph) + 0.10 * np.sin(2 * ph) + 0.16 * np.sin(3 * ph) + 0.03 * np.sin(4 * ph)
    s += 0.035 * noise_band(n, f * 0.8, f * 4)                        # breath
    chiff = noise_band(n, 1500, 5000) * np.exp(-t / 0.012) * 0.12          # the tongued start
    return (s * env(n, 0.035, 0.1, 0.9) + chiff) * 0.5


BODY = [(280, 1.3), (520, 1.0), (1050, 1.25), (2600, 0.9), (4200, 0.45)]


def body(fh):
    return 0.35 + sum(g * np.exp(-((fh - c) / (c * 0.35)) ** 2) for c, g in BODY)


def fiddle(f, dur):
    n = int((dur + 0.15) * SR)
    t = np.arange(n) / SR
    ph = vibrato(t, f, 0.0055, 0.22, 5.4)
    s = np.zeros(n)
    for k in range(1, 18):
        if f * k > 9000:
            break
        s += np.sin(k * ph) / k * body(f * k)
    bow = 1.0 + 0.04 * np.sin(2 * np.pi * 3.1 * t)                        # the bow's pressure wavers a little
    return s * env(n, 0.07, 0.14, 0.85) * bow * 0.22


def lute(f, dur, bright=0.5):
    n = int((dur + 1.2) * SR)
    t = np.arange(n) / SR
    s = np.zeros(n)
    pos = 0.13 + 0.1 * (1.0 - bright)                                      # where the string is plucked
    for k in range(1, 14):
        fk = f * k * (1.0 + 0.0004 * k * k)
        if fk > 10000:
            break
        a = abs(np.sin(np.pi * k * pos)) / k ** 1.1
        dec = np.exp(-t * (1.1 + 0.75 * k))
        for cents in (-1.6, 1.6):                                          # a lute's paired courses, a hair apart
            s += a * dec * np.sin(2 * np.pi * fk * 2 ** (cents / 1200) * t + RNG.uniform(0, 6))
    damp = np.ones(n)
    end = int(dur * SR)
    if end < n:
        damp[end:] = np.exp(-(t[end:] - t[end]) / 0.18)                    # damped when the next chord comes
    return s * damp * np.minimum(1.0, t / 0.002) * 0.16


def drone(f, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    s = np.zeros(n)
    for fr in (f, f * 1.5):                                                # tonic and fifth, like a hurdy-gurdy
        ph = 2 * np.pi * fr * t + RNG.uniform(0, 6)
        for k in range(1, 9):
            s += np.sin(k * ph) / k ** 1.5 * body(fr * k)
    wheel = 1.0 + 0.06 * np.sin(2 * np.pi * 0.37 * t) + 0.03 * np.sin(2 * np.pi * 1.9 * t)
    return s * wheel * env(n, 2.5, 3.0, 1.0) * 0.045


def tabor(strength=1.0):
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 75 + 70 * np.exp(-t / 0.03)
    thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.11)
    snare = noise_band(n, 1800, 6000) * np.exp(-t / 0.07) * 0.35         # the tabor's snare
    return (thump + snare) * 0.28 * strength


# ------------------------------------------------------------------ arrangement

CHORDS = {'Dm': ['D3', 'A3', 'D4', 'F4'], 'C': ['C3', 'G3', 'C4', 'E4'], 'Am': ['A2', 'E3', 'A3', 'C4'],
          'G': ['G2', 'D3', 'G3', 'B3'], 'F': ['F2', 'C3', 'F3', 'A3'], 'Em': ['E3', 'B3', 'E4', 'G4'],
          'D': ['D3', 'A3', 'D4', 'F#4'], 'A': ['A2', 'E3', 'A3', 'C#4'], 'Bm': ['B2', 'F#3', 'B3', 'D4']}


class Track:
    def __init__(self, seconds):
        self.L = np.zeros(int(seconds * SR))
        self.R = np.zeros(int(seconds * SR))

    def put(self, x, at, pan=0.0, gain=1.0):
        i = int(at * SR)
        if i >= len(self.L):
            return
        x = x[:len(self.L) - i] * gain
        self.L[i:i + len(x)] += x * np.sqrt(0.5 * (1.0 - pan))
        self.R[i:i + len(x)] += x * np.sqrt(0.5 * (1.0 + pan))

    def melody(self, voice, line, start, unit, pan=0.0, gain=1.0, transpose=1.0, swing=0.0):
        t = start
        for k, (nm, ln) in enumerate(parse(line)):
            d = ln * unit
            sw = swing * unit if (k % 2 == 1 and ln == 1.0) else 0.0         # a lilt on paired eighths
            if nm:
                self.put(voice(freq(nm) * transpose, d * 0.96), t + sw, pan, gain * (1.0 + 0.06 * RNG.standard_normal()))
            t += d
        return t

    def chords(self, prog, start, bar, pattern, pan=-0.3, gain=1.0):
        """pattern: [(time within the bar 0..1, which chord tones (indices), length as a share of the bar)]"""
        for b, ch in enumerate(prog):
            tones = CHORDS[ch]
            for at, idx, ln in pattern:
                for j, i in enumerate(idx):
                    self.put(lute(freq(tones[i]), ln * bar, 0.4 + 0.15 * j), start + (b + at) * bar + j * 0.012, pan,
                             gain * (1.0 if at == 0 else 0.75))

    def drums(self, start, bars, bar, beats, pan=0.25, gain=1.0):
        for b in range(bars):
            for at, s in beats:
                self.put(tabor(s), start + (b + at) * bar + RNG.normal(0, 0.004), pan, gain)

    def finish(self, name, title):
        room = 2.4
        n = int(room * SR)
        t = np.arange(n) / SR
        out = []
        for ch in (self.L, self.R):
            ir = RNG.standard_normal(n) * np.exp(-t / 0.5)
            ir = np.convolve(ir, np.ones(6) / 6, 'same')                   # duller late reflections
            ir[:int(0.012 * SR)] = 0
            wet = fftconvolve(ch, ir)[:len(ch)]
            wet *= np.abs(ch).max() / (np.abs(wet).max() + 1e-9)
            out.append(ch + 0.28 * wet)
        st = np.stack(out, 1)
        fade = int(3.0 * SR)
        st[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
        st *= 10 ** (-20 / 20) / (np.sqrt(np.mean(st ** 2)) + 1e-9)       # all at one level, and a quiet one:
        st *= min(1.0, 0.8 / (np.abs(st).max() + 1e-9))                     # this is background music
        os.makedirs(OUT, exist_ok=True)
        pcm = (np.clip(st, -1, 1) * 32767).astype('<i2')
        with tempfile.TemporaryDirectory() as tmp:
            raw = os.path.join(tmp, 'm.raw')
            pcm.tofile(raw)
            path = os.path.join(OUT, name + '.ogg')
            subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '2', '-i', raw,
                            '-c:a', 'libvorbis', '-q:a', '4', '-metadata', 'title=' + title,
                            '-metadata', 'artist=Cape & Crown', path], check=True)
        print('%-22s %5.1f s  %s' % (name, len(st) / SR, path))


# ------------------------------------------------------------------ 1. a jig in D Dorian

def leaving_the_tagus():
    unit = 0.205                                                           # an eighth (6/8)
    bar = 6 * unit
    A = ('A3 D4 D4 F4 E4 D4 | G4:2 E4 C4 E4 G4 | A4 D4 D4 F4 E4 D4 | E4 C4 A3 D4:3 | '
         'A3 D4 D4 F4 G4 A4 | C5 A4 G4 A4 F4 D4 | G4 F4 E4 F4 D4 C4 | D4:3 D4:3')
    B = ('A4 D5 D5 C5 A4 G4 | A4:2 F4 G4 E4 C4 | A4 D5 D5 C5 D5 E5 | F5 E5 D5 C5:3 | '
         'D5 C5 A4 G4 A4 C5 | A4 F4 D4 E4 C4 A3 | D4 E4 F4 G4 E4 C4 | D4:3 D4:3')
    pa = ['Dm', 'C', 'Dm', 'Am', 'Dm', 'F', 'C', 'Dm']
    pb = ['Dm', 'F', 'Dm', 'C', 'F', 'Dm', 'C', 'Dm']
    jig = [(0.0, [0], 0.5), (0.0, [2], 0.5), (0.5, [1, 3], 0.5)]
    T = Track(16 * 2 * 2 * bar + 4 * bar + 6)
    t0 = 2 * bar
    T.chords(['Dm', 'Dm'], 0, bar, jig, gain=0.9)                          # the lute sets the pace
    T.put(drone(freq('D3'), 34 * 2 * bar + 4), 0.2, 0.0)
    t = t0
    for rnd in range(2):
        for part, prog in ((A, pa), (A, pa), (B, pb), (B, pb)):
            voice = recorder if rnd == 0 else fiddle
            T.melody(voice, part, t, unit, pan=0.15, gain=1.0 if voice is recorder else 1.25, swing=0.12)
            if rnd == 1 and part is B:
                T.melody(recorder, part, t, unit, pan=-0.2, gain=0.5, transpose=0.5, swing=0.12)
            T.chords(prog, t, bar, jig)
            if rnd == 1 or part is B:
                T.drums(t, 8, bar, [(0.0, 1.0), (0.5, 0.6)], gain=0.8)
            t += 8 * bar
    T.chords(['Dm'], t, bar * 2, [(0.0, [0, 1, 2, 3], 1.0)])
    T.finish('leaving_the_tagus', 'Leaving the Tagus')


# ------------------------------------------------------------------ 2. a slow air in A Aeolian (3/4)

def the_long_swell():
    unit = 0.82                                                            # a quarter (3/4)
    bar = 3 * unit
    A = 'A4:2 C5 | B4:2 G4 | A4 E4 G4 | A4:3 | C5:2 D5 | E5:2 C5 | D5 B4 G4 | E4:3'
    B = 'E5:2 D5 | C5:2 A4 | G4 A4 B4 | C5:3 | D5 C5 B4 | A4:2 G4 | E4 G4 B4 | A4:3'
    pa = ['Am', 'G', 'Am', 'Am', 'C', 'Am', 'G', 'Em']
    pb = ['C', 'Am', 'G', 'C', 'G', 'Am', 'Em', 'Am']
    waltz = [(0.0, [0], 0.4), (1 / 3, [1, 2], 0.3), (2 / 3, [2, 3], 0.33)]
    T = Track(34 * bar + 7)
    T.put(drone(freq('A2'), 34 * bar + 4), 0.0, 0.0)
    T.chords(['Am'], 0, bar, waltz, gain=0.8)
    t = bar
    for rnd in range(2):
        T.melody(fiddle, A + ' | ' + B, t, unit, pan=0.1, gain=1.15)
        if rnd == 1:
            T.melody(recorder, A + ' | ' + B, t, unit, pan=-0.25, gain=0.45, transpose=2.0 ** (-5 / 12))   # a fourth below, softly (organum)
        T.chords(pa + pb, t, bar, waltz, gain=0.85)
        t += 16 * bar
    T.chords(['Am'], t, bar, [(0.0, [0, 1, 2, 3], 1.0)])
    T.finish('the_long_swell', 'The Long Swell')


# ------------------------------------------------------------------ 3. a pipe-and-tabor reel in G Mixolydian

def saltwater_reel():
    unit = 0.27                                                            # an eighth (4/4)
    bar = 8 * unit
    A = ('G4:2 B4 D5 G5:2 D5 B4 | C5 B4 A4 G4 F4:2 A4:2 | G4:2 B4 D5 E5 D5 C5 B4 | A4 G4 F4 A4 G4:4 | '
         'D5:2 G5 D5 E5 D5 C5 B4 | C5:2 E5 C5 B4 A4 G4 B4 | A4 B4 C5 A4 F4 G4 A4 F4 | G4:4 G4:2 D4:2')
    B = ('G5:2 F5 E5 D5:2 B4:2 | C5 D5 E5 C5 D5:4 | G5:2 F5 E5 D5 C5 B4 A4 | B4 G4 A4 F4 G4:4 | '
         'D5 E5 F5 D5 E5 D5 C5 B4 | C5:2 A4 C5 B4 G4 B4 D5 | C5 B4 A4 G4 F4 A4 C5 A4 | G4:4 G4:4')
    pa = ['G', 'F', 'G', 'G', 'G', 'C', 'F', 'G']
    pb = ['G', 'C', 'G', 'G', 'F', 'C', 'F', 'G']
    reel = [(0.0, [0], 0.25), (0.25, [1, 2], 0.25), (0.5, [0], 0.25), (0.75, [2, 3], 0.25)]
    T = Track(34 * bar + 7)
    T.drums(0, 2, bar, [(0.0, 1.0), (0.5, 0.7)])
    t = 2 * bar
    for rnd in range(2):
        for part, prog in ((A, pa), (B, pb)):
            T.melody(recorder, part, t, unit, pan=0.1, gain=1.0, swing=0.08)
            if rnd == 1:
                T.melody(fiddle, part, t, unit, pan=-0.2, gain=0.7, transpose=0.5, swing=0.08)
            T.chords(prog, t, bar, reel, gain=0.8)
            T.drums(t, 8, bar, [(0.0, 1.0), (0.25, 0.4), (0.5, 0.75), (0.75, 0.4)], gain=0.75)
            t += 8 * bar
    T.chords(['G'], t, bar, [(0.0, [0, 1, 2, 3], 1.0)])
    T.drums(t, 1, bar, [(0.0, 1.1)])
    T.finish('saltwater_reel', 'Saltwater Reel')


# ------------------------------------------------------------------ 4. a night piece in E Dorian (4/4)

def lantern_watch():
    unit = 0.95                                                            # a quarter (4/4)
    bar = 4 * unit
    M = ('E4:2 G4 A4 | B4:3 A4 | G4 F#4 E4 D4 | E4:4 | B4:2 D5 C#5 | B4:2 A4:2 | G4 A4 B4 F#4 | E4:4 | '
         'G4:2 A4 B4 | D5:3 B4 | A4 G4 F#4 D4 | E4:4')
    prog = ['Em', 'Em', 'D', 'Em', 'Em', 'A', 'D', 'Em', 'Em', 'D', 'D', 'Em']
    slow = [(0.0, [0], 0.5), (0.25, [1], 0.25), (0.5, [2], 0.25), (0.75, [3], 0.25)]
    T = Track(26 * bar + 8)
    T.put(drone(freq('E2'), 26 * bar + 4), 0.0, 0.0, 0.8)
    T.chords(['Em'], 0, bar, slow)
    t = bar
    for rnd in range(2):
        T.melody((lambda f, d: lute(f, d, 0.7)) if rnd == 0 else recorder, M, t, unit, pan=0.15,
                 gain=1.6 if rnd == 0 else 0.7)
        T.chords(prog, t, bar, slow, gain=0.7)
        t += 12 * bar
    T.chords(['Em'], t, bar, [(0.0, [0, 1, 2, 3], 1.0)])
    T.finish('lantern_watch', 'Lantern Watch')


if __name__ == '__main__':
    leaving_the_tagus()
    the_long_swell()
    saltwater_reel()
    lantern_watch()
