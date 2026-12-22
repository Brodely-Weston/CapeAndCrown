"""Cape & Crown: the main theme (Stage 1.76), played over the prologue film of the Lisbon story.

    python tools/audio/build_theme.py      -> godot/assets/audio/music/cape_and_crown.ogg  (numpy, scipy, ffmpeg)

The tune is "Leaving the Tagus" (build_music.py), told slowly and then in full. It is scored to the film's shots
(scripts/prologue.gd): FILM below holds the second each begins, worked out from the captions' reading times -- if the
captions change, so must these.
"""
import numpy as np

import build_music as bm
from build_music import Track, freq, recorder, fiddle, lute, drone, tabor
from build_world_music import harp, shawm, hum, mens, air
from world_voices import skin

FILM = dict(title=0.0, chart=6.2, fleet=40.1, lisbon=61.9, seville=77.6, antwerp=94.8, corsairs=111.4, cape=126.5, quay=146.9, end=178.5)

A1 = 'A3 D4 D4 F4 E4 D4 | G4:2 E4 C4 E4 G4 | A4 D4 D4 F4 E4 D4 | E4 C4 A3 D4:3'
A2 = 'A3 D4 D4 F4 G4 A4 | C5 A4 G4 A4 F4 D4 | G4 F4 E4 F4 D4 C4 | D4:3 D4:3'
B1 = 'A4 D5 D5 C5 A4 G4 | A4:2 F4 G4 E4 C4 | A4 D5 D5 C5 D5 E5 | F5 E5 D5 C5:3'
B2 = 'D5 C5 A4 G4 A4 C5 | A4 F4 D4 E4 C4 A3 | D4 E4 F4 G4 E4 C4 | D4:3 D4:3'
PA1, PA2 = ['Dm', 'C', 'Dm', 'Am'], ['Dm', 'F', 'C', 'Dm']
PB1, PB2 = ['Dm', 'F', 'Dm', 'C'], ['F', 'Dm', 'C', 'Dm']
JIG = [(0.0, [0], 0.5), (0.0, [2], 0.5), (0.5, [1, 3], 0.5)]
SLOW = [(0.0, [0], 0.6), (1 / 6, [1], 0.5), (2 / 6, [2], 0.5), (0.5, [3], 0.5), (4 / 6, [2], 0.3), (5 / 6, [1], 0.2)]
deep = skin(52, 0.5, 0.05, 0.34, 0.06, ring=0.9)


def slow_chords(T, prog, t, bar, gain, voice=harp):
    for b, ch in enumerate(prog):
        for at, idx, ln in SLOW:
            for i in idx:
                T.put(voice(freq(bm.CHORDS[ch][i]), ln * bar), t + (b + at) * bar, -0.25, gain * (1.0 if at == 0 else 0.7))


def held(T, voice, notes, t, each, gain, pan=0.0):
    for k, n in enumerate(notes):
        T.put(voice(freq(n), each * 0.98), t + k * each, pan, gain)


def build():
    T = Track(FILM['end'] + 8)
    # the title: out of nothing, a drone and a drum far off; the tune's first four notes
    T.put(drone(freq('D3'), FILM['fleet'] + 3), 0.0, 0.0, 0.7)
    T.put(air(freq('D2'), FILM['fleet'] + 4), 0.0, 0.0, 1.3)
    T.put(deep(1.0), 0.3, 0.0, 0.8); T.put(deep(0.8), 3.2, 0.0, 0.8)
    T.melody(recorder, 'A3:1 D4:1.5 F4:0.5 E4:3', 1.4, 0.75, 0.1, 1.0)
    # the old chart: the whole tune, slowly, on a harp and one recorder; voices under its second half
    u = (FILM['fleet'] - FILM['chart'] - 0.6) / 48
    t, bar = FILM['chart'] + 0.2, 6 * u
    slow_chords(T, PA1 + PA2, t, bar, 1.3)
    T.melody(recorder, A1, t, u, 0.12, 0.85)
    T.melody(fiddle, A2, t + 4 * bar, u, -0.12, 1.15)
    T.melody(recorder, A2, t + 4 * bar, u, 0.15, 0.55, transpose=2.0)
    held(T, hum, ['D3', 'F3', 'E3', 'D3'], t + 4 * bar, bar, 0.55)
    for k in range(12): T.put(deep(0.25 + 0.06 * k), t + 7 * bar + k * bar / 12, 0.0, 0.7)      # a roll that brings in the sea
    # the India fleet, Lisbon, Seville, Antwerp: the jig, in full
    u = (FILM['corsairs'] - FILM['fleet']) / (6 * 53)
    bar = 6 * u
    t = FILM['fleet']
    full = [(A1, PA1, 'sf', 1), (A2, PA2, 'sf', 1), (B1, PB1, 'sr', 1), (B2, PB2, 'srf', 1),                        # the fleet
            (A1, PA1, 'r', 0), (A2, PA2, 'r', 0), (B1, PB1, 'rf', 0),                                              # Lisbon
            (B2, PB2, 'f', 1), (A1, PA1, 'f', 1), (A2, PA2, 'fr', 1),                                               # Seville
            (B1, PB1, 'sr', 1), (B2, PB2, 'sr', 1), (A2, PA2, 'srf', 1)]                                           # Antwerp
    T.put(drone(freq('D3'), 53 * bar + 2), t, 0.0, 0.9)
    for line, prog, who, drums in full:
        if 's' in who: T.melody(shawm, line, t, u, 0.12, 0.75, swing=0.1)
        if 'f' in who: T.melody(fiddle, line, t, u, -0.18, 1.1, transpose=1.0 if 's' not in who else 0.5, swing=0.1)
        if 'r' in who: T.melody(recorder, line, t, u, 0.2, 0.8, transpose=2.0 if 's' in who else 1.0, swing=0.1)
        if who in ('sf', 'srf'): held(T, mens, [{'Dm': 'D3', 'C': 'C3', 'Am': 'A2', 'F': 'F3'}[c] for c in prog], t, bar, 0.7)
        T.chords(prog, t, bar, JIG, gain=1.1)
        T.drums(t, 4, bar, [(0.0, 1.0), (0.5, 0.6)] + ([(1 / 3, 0.35), (5 / 6, 0.45)] if drums else []), gain=0.85 if drums else 0.45)
        t += 4 * bar
    T.put(lute(freq('D3'), bar), t, -0.2, 1.4); T.put(deep(1.0), t, 0.0, 0.9)                                       # (the 53rd bar: cut off)
    # corsairs: the drum alone, quick, and the tune turned dark, low on the fiddle
    t = FILM['corsairs']
    n = 11; bar = (FILM['cape'] - t) / n; u = bar / 6
    T.put(drone(freq('A2'), n * bar), t, 0.0, 1.3)
    for b in range(n):
        for at, s in ((0, 1.0), (1 / 6, 0.4), (2 / 6, 0.5), (0.5, 0.9), (4 / 6, 0.4), (5 / 6, 0.6)):
            T.put(deep(s), t + (b + at) * bar, 0.0, 0.75 * (1 if b < n - 1 else 0.4))
            if b % 2: T.put(tabor(s * 0.5), t + (b + at) * bar, 0.25, 0.8)
    T.melody(fiddle, 'A3:3 Bb3:3 | A3 D4 D4 F4 E4 D4 | C4:2 Bb3 A3:3 | A3 D4 D4 F4 G4 A4 | Bb4:3 A4:3 | G4 F4 E4 D4:3 | Bb3:3 A3:3 | A3:6', t + bar, u, -0.1, 1.5)
    T.melody(shawm, 'A4:3 Bb4:3 | A4:6', t + 5 * bar, u, 0.2, 0.45)
    # Cape St Vincent at sunset: one recorder, almost alone
    t = FILM['cape'] + 0.4
    bar = (FILM['quay'] - t) / 4; u = bar / 6
    T.put(air(freq('D2'), FILM['end'] - t), t, 0.0, 1.2)
    T.put(drone(freq('D3'), FILM['end'] - t), t, 0.0, 0.6)
    T.melody(recorder, A1, t, u, 0.1, 0.95)
    slow_chords(T, PA1, t, bar, 0.9)
    # the quay, and home: the tune's end, warm, everyone softly; then it stops where a voyage would begin
    t = FILM['quay']
    bar = (FILM['end'] - 2.0 - t) / 8; u = bar / 6
    slow_chords(T, PA2 + PB2, t, bar, 1.2, lambda f, d: lute(f, d, 0.35) * 1.3)
    T.melody(fiddle, A2, t, u, -0.12, 1.0)
    T.melody(recorder, B2, t + 4 * bar, u, 0.12, 0.85)
    T.melody(fiddle, B2, t + 4 * bar, u, -0.15, 0.6, transpose=0.5)
    held(T, hum, ['D3', 'F3', 'E3', 'D3'], t, bar, 0.8)
    held(T, mens, ['F3', 'D3', 'C3', 'D3'], t + 4 * bar, bar, 0.6)
    for i, nn in enumerate(['D3', 'A3', 'D4', 'F#4', 'A4', 'D5']):                                                     # a major chord to end on: hope
        T.put(harp(freq(nn), 5.0), FILM['end'] - 2.0 + 0.09 * i, -0.2 + 0.08 * i, 1.3)
    # the shape of the whole, in dB: quiet under the title and the chart, up as the fleet appears, down for the sunset
    F = FILM
    pts = [(0, -5), (F['chart'], -5), (F['fleet'] - 5, -5), (F['fleet'], 1), (F['corsairs'], 1), (F['corsairs'] + 1, 0), (F['cape'] - 1, -1),
           (F['cape'] + 1, -4), (F['quay'] - 2, -4), (F['quay'] + 3, -1.5), (F['end'] + 8, -1.5)]
    g = 10 ** (np.interp(np.arange(len(T.L)) / bm.SR, [p[0] for p in pts], [p[1] for p in pts]) / 20)
    T.L *= g
    T.R *= g
    T.finish('cape_and_crown', 'Cape & Crown')


if __name__ == '__main__':
    build()
