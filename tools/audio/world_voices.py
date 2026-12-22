"""Cape & Crown: the instruments of the world's music (Stage 1.72), for build_world_music.py.

Simple physical-ish models, all synthesised: plucked strings (partials that die at their own rates, a pluck point, a
bend), end-blown and side-blown flutes (a tone with breath in it), reeds, struck bars, gongs and bells (their real,
inharmonic partials), voices (a buzz through vowel formants) and drums (a skin whose pitch falls, a slap, a rattle).
Each voice takes (frequency, seconds) and returns a mono note.
"""
import numpy as np
from build_music import SR, RNG, noise_band, body


def _env(n, a, r, sus=1.0):
    e = np.full(n, sus)
    na, nr = max(1, min(n, int(a * SR))), max(1, min(n, int(r * SR)))
    e[:na] = np.linspace(0, sus, na)
    e[-nr:] *= np.linspace(1, 0, nr) ** 1.5
    return e


def pluck(decay=1.2, rolloff=1.1, damp=0.75, pos=0.13, inharm=0.0004, bend=0.0, ring=1.4, buzz=0.0, pair=1.5, slide=0.0, amp=0.17, partials=14):
    """decay: how fast it dies; damp: how much faster the high partials do; bend: cents it starts sharp and falls;
    slide: cents of a slow waver (a stopped string pressed and let go); buzz: a rattle on the string."""
    def voice(f, dur):
        n = int((dur + ring) * SR)
        t = np.arange(n) / SR
        cents = bend * np.exp(-t / 0.05)
        if slide:
            cents = cents + slide * np.sin(2 * np.pi * 4.6 * t) * np.clip((t - 0.12) / 0.3, 0, 1) * np.exp(-t * 1.2)
        ph = 2 * np.pi * np.cumsum(f * 2 ** (cents / 1200)) / SR
        s = np.zeros(n)
        for k in range(1, partials):
            st = np.sqrt(1 + inharm * k * k)
            if f * k * st > 11000: break
            a = abs(np.sin(np.pi * k * pos)) / k ** rolloff
            for c in ((-pair, pair) if pair else (0,)):
                s += a * np.exp(-t * (decay + damp * k)) * np.sin(ph * k * st * 2 ** (c / 1200) + RNG.uniform(0, 6)) * (0.5 if pair else 1.0)
        if buzz:
            s += buzz * np.tanh(6 * s) * np.exp(-t * 4) * 0.4
        s += noise_band(n, 1200, 6000) * np.exp(-t / 0.006) * 0.10
        end = int(dur * SR)
        d = np.ones(n)
        d[end:] = np.exp(-(t[end:] - t[end]) / 0.35)
        return s * d * np.minimum(1, t / 0.0015) * amp * 2
    return voice


def flute(breath=0.05, partials=(1, 0.1, 0.16, 0.03), vib=0.004, rate=4.8, scoop=0.0, chiff=0.12, a=0.04, delay=0.35, amp=0.5):
    """scoop: cents it starts flat and rises (the shakuhachi's and the cedar flute's way into a note)."""
    def voice(f, dur):
        n = int((dur + 0.14) * SR)
        t = np.arange(n) / SR
        cents = -scoop * np.exp(-t / 0.06)
        ramp = np.clip((t - delay) / 0.5, 0, 1)
        ph = 2 * np.pi * np.cumsum(f * 2 ** (cents / 1200) * (1 + vib * ramp * np.sin(2 * np.pi * rate * t + RNG.uniform(0, 6)))) / SR
        s = sum(p * np.sin((k + 1) * ph) for k, p in enumerate(partials))
        s = s * (1 + 0.10 * ramp * np.sin(2 * np.pi * rate * t))
        if breath:
            s += breath * noise_band(n, f * 0.9, min(9000, f * 5)) * (1 + 0.4 * np.sin(2 * np.pi * 0.7 * t))
        return (s * _env(n, a, 0.12, 0.9) + noise_band(n, 1200, 5000) * np.exp(-t / 0.018) * chiff) * amp
    return voice


def reed(bright=1.0, vib=0.005, rate=5.5, formant=1100, a=0.03, drone=False, amp=0.16):
    """Shawm, zurna, bagpipe chanter: every partial there, loudest round a formant."""
    def voice(f, dur):
        n = int((dur + 0.08) * SR)
        t = np.arange(n) / SR
        ramp = 0 if drone else np.clip((t - 0.25) / 0.4, 0, 1)
        ph = 2 * np.pi * np.cumsum(f * (1 + vib * ramp * np.sin(2 * np.pi * rate * t))) / SR
        s = np.zeros(n)
        for k in range(1, 22):
            if f * k > 9500: break
            s += np.sin(k * ph + 0.3 * k) / k ** (1.25 / bright) * (0.35 + 1.3 * np.exp(-((f * k - formant) / 700) ** 2))
        return s * _env(n, a, 0.07) * amp
    return voice


def bowed(dark=1.0, vib=0.006, a=0.09, amp=0.2, slide=0.0):
    """Rebab, erhu, keyed fiddle."""
    def voice(f, dur):
        n = int((dur + 0.15) * SR)
        t = np.arange(n) / SR
        ramp = np.clip((t - 0.2) / 0.35, 0, 1)
        ph = 2 * np.pi * np.cumsum(f * 2 ** (-slide * np.exp(-t / 0.07) / 1200) * (1 + vib * ramp * np.sin(2 * np.pi * 5.3 * t + RNG.uniform(0, 6)))) / SR
        s = sum(np.sin(k * ph) / k ** dark * body(f * k) for k in range(1, 16) if f * k < 9000)
        s = s + 0.02 * noise_band(n, 2000, 7000)
        return s * _env(n, a, 0.14, 0.85) * amp
    return voice


def bars(ratios=(1, 3.93, 9.2), decays=(3.5, 9, 18), amps=(1, 0.35, 0.12), beat=0.0, click=0.10, buzz=0.0, ring=1.5, amp=0.35):
    """Struck bars and kettles: xylophones (wood, soon gone), metallophones (bronze, long, a pair beating together)."""
    def voice(f, dur):
        n = int((min(dur, 2.5) + ring) * SR)
        t = np.arange(n) / SR
        s = np.zeros(n)
        for r, d, a in zip(ratios, decays, amps):
            if f * r > 12000: continue
            s += a * np.exp(-t * d) * np.sin(2 * np.pi * f * r * t)
            if beat: s += a * np.exp(-t * d) * np.sin(2 * np.pi * (f * r + beat) * t)
        if buzz:
            s += buzz * np.sign(np.sin(2 * np.pi * f * t)) * np.exp(-t * 9) * noise_band(n, 800, 4000)
        s += click * noise_band(n, 800, 5000) * np.exp(-t / 0.005)
        fade = int(0.3 * SR); s[-fade:] *= np.linspace(1, 0, fade)
        return s * np.minimum(1, t / 0.001) * amp * (0.6 if beat else 1)
    return voice


def gong(decay=0.35, amp=0.5, wob=1.6):
    def voice(f, dur):
        n = int(min(9.0, dur + 5.0) * SR)
        t = np.arange(n) / SR
        s = np.zeros(n)
        for r, a, d in ((1, 1, 1), (1.004 + wob / f, 0.7, 1), (1.52, 0.3, 1.7), (2.0, 0.42, 1.6), (2.71, 0.2, 2.6), (3.4, 0.12, 3.5), (4.9, 0.08, 5)):
            s += a * np.exp(-t * decay * d) * np.sin(2 * np.pi * f * r * t + RNG.uniform(0, 6))
        fade = int(1.0 * SR); s[-fade:] *= np.linspace(1, 0, fade)
        return s * np.minimum(1, t / 0.02) * amp * 0.5
    return voice


def bell(decay=0.6, amp=0.3):
    def voice(f, dur):
        n = int(min(7.0, dur + 4.0) * SR)
        t = np.arange(n) / SR
        s = np.zeros(n)
        for r, a, d in ((0.5, 0.5, 0.6), (1, 1, 1), (1.19, 0.6, 1.3), (1.5, 0.35, 1.6), (2.0, 0.6, 1.8), (2.52, 0.25, 3), (3.01, 0.2, 4), (4.1, 0.12, 6)):
            s += a * np.exp(-t * decay * d) * np.sin(2 * np.pi * f * r * t + RNG.uniform(0, 6))
        fade = int(0.8 * SR); s[-fade:] *= np.linspace(1, 0, fade)
        return s * np.minimum(1, t / 0.003) * amp * 0.5
    return voice


VOWELS = {'a': ((700, 1.0, 110), (1150, 0.5, 130), (2600, 0.18, 200)), 'o': ((430, 1.0, 90), (820, 0.45, 110), (2500, 0.08, 200)),
          'u': ((330, 1.0, 80), (700, 0.2, 100), (2300, 0.04, 200)), 'm': ((250, 1.0, 90), (900, 0.05, 150), (2200, 0.02, 200))}


def choir(vowel='o', people=5, a=0.35, amp=0.16):
    """Wordless voices: a few people a little apart in pitch and time."""
    def voice(f, dur):
        n = int((dur + 0.45) * SR)
        t = np.arange(n) / SR
        s = np.zeros(n)
        for p in range(people):
            det = 2 ** (RNG.normal(0, 7) / 1200)
            ph = 2 * np.pi * np.cumsum(f * det * (1 + 0.005 * np.sin(2 * np.pi * RNG.uniform(4.2, 5.6) * t + RNG.uniform(0, 6)))) / SR + RNG.uniform(0, 6)
            for k in range(1, 26):
                fk = f * k
                if fk > 4500: break
                g = sum(w * np.exp(-((fk - c) / (b * 1.6)) ** 2) for c, w, b in VOWELS[vowel]) + 0.03
                s += np.sin(k * ph) * g / k ** 0.6
        return s * _env(n, a, 0.4) * amp / people ** 0.7
    return voice


def horn(amp=0.3, formant=420, a=0.12):
    """Conch, side-blown ivory horn: a soft brassy tone that slides up to its note."""
    def voice(f, dur):
        n = int((dur + 0.25) * SR)
        t = np.arange(n) / SR
        ph = 2 * np.pi * np.cumsum(f * 2 ** (-90 * np.exp(-t / 0.09) / 1200) * (1 + 0.003 * np.sin(2 * np.pi * 4 * t))) / SR
        s = sum(np.sin(k * ph) / k ** 1.1 * np.exp(-((f * k - formant) / 900) ** 2) for k in range(1, 12))
        s = s + 0.05 * noise_band(n, 200, 1800)
        return s * _env(n, a, 0.25) * amp
    return voice


def pad(amp=0.06):
    """Not an instrument: air and distance, for the empty oceans and the ice."""
    def voice(f, dur):
        n = int(dur * SR)
        t = np.arange(n) / SR
        s = np.zeros(n)
        for r, a in ((1, 1), (1.003, 0.8), (2.002, 0.35), (0.997, 0.8), (3.0, 0.10)):
            s += a * np.sin(2 * np.pi * f * r * t + RNG.uniform(0, 6)) * (1 + 0.4 * np.sin(2 * np.pi * RNG.uniform(0.05, 0.16) * t + RNG.uniform(0, 6)))
        return s * _env(n, min(3.5, dur * 0.35), min(4.0, dur * 0.4)) * amp
    return voice


def tanpura(amp=0.10):
    """One pluck of the drone string: the curved bridge makes the high partials bloom after the pluck."""
    def voice(f, dur):
        n = int((dur + 3.0) * SR)
        t = np.arange(n) / SR
        s = np.zeros(n)
        for k in range(1, 22):
            if f * k > 6000: break
            s += np.sin(2 * np.pi * f * k * t + RNG.uniform(0, 6)) / k ** 0.75 * np.exp(-t * (0.7 + 0.05 * k)) * np.minimum(1, t / (0.01 + 0.012 * k))
        fade = int(0.6 * SR); s[-fade:] *= np.linspace(1, 0, fade)
        return s * amp
    return voice


# ------------------------------------------------------------------ drums: (strength) -> hit
def skin(f0, drop=0.7, fall=0.03, decay=0.12, slap=0.0, lo=1500, hi=6000, slap_t=0.03, ring=0.45, amp=0.5):
    def hit(s=1.0):
        n = int(ring * SR)
        t = np.arange(n) / SR
        f = f0 * (1 + drop * np.exp(-t / fall))
        x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay) + 0.35 * np.sin(2 * np.pi * np.cumsum(f * 1.59) / SR) * np.exp(-t / (decay * 0.5))
        if slap: x += noise_band(n, lo, hi) * np.exp(-t / slap_t) * slap
        x *= np.minimum(1, t / 0.0015) * np.minimum(1, (ring - t) / 0.05)
        return x * s * amp
    return hit


def shaker(lo=3000, hi=9500, length=0.11, rise=0.35, amp=0.16):
    def hit(s=1.0):
        n = int(length * SR)
        t = np.linspace(0, 1, n)
        return noise_band(n, lo, hi) * np.where(t < rise, t / rise, (1 - t) / (1 - rise)) ** 1.6 * s * amp
    return hit


def wood(f0, decay=0.05, amp=0.4):
    """Slit drum, clapper: a hollow log."""
    def hit(s=1.0):
        n = int(0.4 * SR)
        t = np.arange(n) / SR
        x = np.sin(2 * np.pi * f0 * t) * np.exp(-t / decay) + 0.4 * np.sin(2 * np.pi * f0 * 2.63 * t) * np.exp(-t / (decay * 0.4))
        return (x + noise_band(n, 600, 3000) * np.exp(-t / 0.006) * 0.4) * s * amp
    return hit


def jingle(amp=0.10):
    def hit(s=1.0):
        n = int(0.25 * SR)
        t = np.arange(n) / SR
        return sum(np.sin(2 * np.pi * f * t + RNG.uniform(0, 6)) for f in (4120, 5230, 6410, 7350)) * np.exp(-t / 0.05) * s * amp * 0.4
    return hit
