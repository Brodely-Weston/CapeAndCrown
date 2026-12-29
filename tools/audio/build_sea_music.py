"""Cape & Crown: music for the open sea, one sea after another (Stage 2.56). Heard only out of sight of a coast (scripts/music.gd offshore, scripts/regions.gd SEAS).

Our own tunes again, for the instruments of build_world_music.py: broader and slower than those of the coasts, with more air in them, and in each something of whoever sails that water.

    python tools/audio/build_sea_music.py [name ...]    -> godot/assets/audio/music/*.ogg
"""
import build_world_music as w
from build_world_music import *


def seas():
    # the Atlantic: outward bound, a broad 6/8 over a vihuela
    song('westering', 'Westering', 0.30, 6, n('D4'), 'mixo', {
        'A': "1:2 2 3:2 5 | 6:3 5:3 | 3:2 4 5:2 3 | 2:6 | 1:2 2 3:2 5 | 1':3 6:3 | 5:2 4 3 2 7, | 1:6",
        'B': "1':3 1':2 7 | 6:2 5 6:3 | 4:3 6:2 5 | 5:6 | 1':3 2':2 1' | 7:2 5 6:3 | 5 4 3 2:2 3 | 1:6",
        'C': "5:4 6:2 | 3:6 | 4:4 5:2 | 2:6 | 3:4 5:2 | 6:3 1':3 | 5:3 2:3 | 1:6"},
        [(2, '', 'v', ''), ('A', 'r', 'v', ''), ('A', 'rf', 'v', 'd'), ('B', 'f', 'vb', 'd'), ('C', 'r', 'v', ''), ('B', 'rf', 'vb', 'dj'), ('A', 'r', 'vb', 'd'), (1, '', 'v', '')],
        {'r': (recorder, 0.2, 0.8, 0), 'f': (fiddle, -0.2, 1.0, 0)},
        {'v': (lute, "1,:1 5, 1 3 1 5, | 7,,:1 4, 7, 2 7, 4, | 4,,:1 1, 4, 6, 4, 1, | 1,:1 5, 1 3 5 3", -0.3, 1.1, 0), 'b': (lambda f, d: lute(f, d, 0.2), "1,:6 | 7,,:6 | 4,,:6 | 1,:3 5,,:3", 0.0, 1.2, -1)},
        {'d': ('D.....t..t..', 0.2, 0.4), 'j': ('j..j..', 0.35, 0.5)}, field, swell=[(air, 1, -1, 16.0, 0.7), (air, 5, -1, 21.0, 0.4)])
    # the Mediterranean: a galley's long stroke; oud and fiddle over a frame drum
    song('middle_sea', 'Middle Sea', 0.26, 8, n('D4'), 'hijaz', {
        'A': "5:3 4 3:2 2:2 | 3:6 r:2 | 4:3 5 6:2 5:2 | 5:8 | 1':3 7 6:2 5:2 | 6 5 4:2 3:2 2:2 | 3:2 2 1 2:2 ~1:2 | 1:8",
        'B': "1:2 3:2 4:2 5:2 | 6:4 5:4 | 4 5 6 4 5:2 3:2 | 4:8 | 5:2 7:2 1':2 2':2 | 1':4 6:4 | 5 4 3 2 3:2 2:2 | 1:8"},
        [(2, '', 'o', 'd'), ('A', 'n', 'o', 'd'), ('A', 'u', 'o', 'd'), ('B', 'f', 'o', 'dk'), ('A', 'nf', 'o', 'dk'), ('B', 'u', 'o', 'd'), (1, '', 'o', 'd')],
        {'n': (ney, 0.15, 0.8, 0), 'f': (fiddle, -0.2, 0.9, 0), 'u': (oud, 0.1, 1.7, 0)},
        {'o': (oud, "1,:2 5, 1 5,:2 1:2 | 1,:2 5, 1 4,:2 2:2", -0.3, 0.9, 0)}, {'d': ('D..t..t.', 0.2, 0.5), 'k': ('..k..k.k', 0.35, 0.3)}, frame, swell=[(air, 1, -1, 15.0, 0.6), (pdrone, 1, -1, 20.0, 0.5)])
    # the North Sea and the Baltic: grey water, a keyed fiddle and a harp
    song('grey_water', 'Grey Water', 0.44, 6, n('E4'), 'aeolian', {
        'A': "1:2 3 4:2 5 | 5:3 r:3 | 6:2 5 4:2 3 | 4:6 | 5:2 7 1':2 7 | 5:3 4:3 | 3:2 4 2:2 7, | 1:6",
        'B': "1':3 7:3 | 6:2 5 4:3 | 5:3 3:3 | 2:6 | 3:2 4 5:3 | 4:2 3 2:3 | 1:2 2 7,:2 1 | 1:6"},
        [(2, '', 'h', ''), ('A', 'k', 'h', ''), ('B', 'k', 'h', ''), ('A', 'kr', 'h', 'd'), ('B', 'rb', 'h', 'd'), (1, '', 'h', '')],
        {'k': (keyed, 0.1, 1.1, 0), 'r': (recorder, -0.25, 0.6, 1), 'b': (bowed(1.2, amp=0.2), 0.2, 0.7, -1)},
        {'h': (harp, "1, 5, 1 3 1 5, | 6,, 3, 6, 1 6, 3, | 4,, 1, 4, 6, 4, 1, | 5,, 2, 5, 7, 5, 2,", -0.3, 0.9, 0)}, {'d': ('D.........t.', 0.1, 0.4)}, field, swell=[(drone, 1, -1, 16.0, 0.8)])
    # the Indian Ocean: with the monsoon astern
    song('monsoon_road', 'The Monsoon Road', 0.28, 8, n('D4'), 'kafi', {
        'A': "5:4 6:2 5:2 | 4:2 3:2 _4:4 | 5:3 6 7:2 6:2 | 5:8 | 1':4 7:2 6:2 | 7 6 5:2 4:4 | 3:2 4 5 3:2 ~2:2 | 1:8",
        'B': "1:2 2:2 3:2 5:2 | 4:6 3:2 | 2:2 4:2 3:2 1:2 | 2:8 | 5 6 7 1' 7:2 6:2 | 5:4 _6:4 | 4:2 3:2 2:2 ~3:2 | 1:8"},
        [(2, '', '', ''), ('A', 'b', '', ''), ('A', 'b', 'v', 'd'), ('B', 'v', 'v', 'd'), ('A', 'bv', 'v', 'dn'), ('B', 'b', 'v', 'dn'), (1, '', 'v', '')],
        {'b': (bansuri, 0.1, 0.95, 0), 'v': (vina, -0.2, 1.4, 0)},
        {'v': (vina, "1,:2 5,:2 1:4 | 1,:2 4,:2 1:4", 0.3, 0.8, 0)}, {'d': ('D..t.tD.t..t.t..', 0.25, 0.42), 'n': ('..n...n...n.n...', 0.35, 0.3)}, india, swell=[(tan, 1, -1, 3.6, 0.8), (air, 1, -1, 18.0, 0.5)])
    # the China Seas: an end-blown flute and a zither
    song('south_of_the_five_isles', 'South of the Five Isles', 0.62, 4, n('D4'), 'gong', {
        'A': "5:2 4 5 | 1':4 | 5:2 4 3 | 2:4 | 3:2 4 5 | 4:2 3 2 | 1 2 3 2 | 1:4",
        'B': "1':2 2' 1' | 5:4 | 4:2 5 4 | 3:4 | 2:2 3 4 | 5 4 3 2 | 3 2 1 5, | 1:4"},
        [(2, '', 'g', ''), ('A', 'x', 'g', ''), ('B', 'e', 'g', ''), ('A', 'xe', 'gp', ''), ('B', 'x', 'gp', ''), (1, '', 'g', 't')],
        {'x': (xiao, 0.15, 0.9, 0), 'e': (erhu, -0.15, 0.85, 0)},
        {'g': (guqin, "1, 4, 1:2 | 5,, 3, 5,:2 | 4,, 2, 4,:2 | 1, 4, 5,:2", -0.3, 1.1, 0), 'p': (gayageum, "r:1 5:0.5 4:0.5 r:2 | r:2 3:0.5 5:0.5 r:1", 0.35, 0.7, 1)}, {'t': ('g.......', 0.0, 0.25)}, {'g': lambda s: ageng(110.0, 6.0) * s}, swell=[(air, 1, -1, 17.0, 0.7)])
    # the Java and Banda seas: bronze and bamboo between the islands
    song('between_the_islands', 'Between the Islands', 0.36, 8, 277.0, 'slendro', {
        'A': "1:2 2:2 3:2 5:2 | 4:4 3:4 | 2:2 3:2 1:2 2:2 | 3:8 | 5:2 4:2 5:2 1':2 | 4:4 5:4 | 3 2 1:2 2:4 | 1:8",
        'B': "1':4 5:4 | 4:2 5:2 3:4 | 2:2 3:2 5:2 4:2 | 3:8 | 5 4 3 2 3:4 | 1:2 2:2 5,:4 | 1:2 3:2 2:4 | 1:8"},
        [(2, '', 'g', 'k'), ('A', 's', 'g', 'k'), ('B', 's', 'gb', 'k'), ('A', 'sr', 'gb', 'kc'), ('B', 'r', 'g', 'k'), (1, '', 'g', '')],
        {'s': (suling, 0.15, 0.75, 1), 'r': (rebab, -0.2, 0.8, 0)},
        {'g': (gender, "1 3 5 3 4 2 3 1 | 2 4 5 4 3 1 2 5,", -0.3, 0.75, 0), 'b': (bonang, "r:3 5:1 r:3 3:1 | r:3 4:1 r:2 2:1 1:1", 0.3, 0.5, 1)},
        {'k': ('K..t..k...t.k...', 0.1, 0.4), 'c': ('..c...c.', 0.35, 0.3)}, java, swell=[(ageng, 1, -2, 11.5, 0.35), (air, 1, -1, 18.0, 0.4)])
    # the South Sea: wayfinders, a nose flute, voices and a log
    song('the_star_path', 'The Star Path', 0.46, 6, n('F4'), 'mohanam', {
        'A': "1:3 2:3 | 3:4 2:2 | 5:3 4:3 | 3:6 | 5:3 1':3 | 4:4 3:2 | 2:3 3:3 | 1:6",
        'B': "3:2 3 4:3 | 5:6 | 4:2 5 3:3 | 2:6 | 3:2 3 4:3 | 1':3 5:3 | 4:2 3 2:3 | 1:6"},
        [(2, '', '', 'l'), ('A', 'n', '', 'l'), ('B', 'hm', '', 'lx'), ('A', 'nh', '', 'lx'), ('B', 'mp', '', 'lxp'), ('A', 'hm', '', 'lxp'), (1, '', '', 'l')],
        {'n': (nose, 0.15, 0.9, 0), 'h': (hum, -0.2, 0.8, -1), 'm': (mens, 0.2, 0.8, -1), 'p': (people, 0.0, 0.7, 0)}, {},
        {'l': ('l..m..l.h.m.', -0.3, 0.45), 'x': ('x.xx.x', 0.35, 0.5), 'p': ('P.....p...p.', 0.0, 0.5)}, logs, swell=[(air, 1, -1, 15.0, 0.8), (conch, 1, -1, 44.0, 0.35)])
    # the North Pacific: a flute with much breath in it, over plucked silk
    song('black_current', 'Black Current', 0.70, 4, n('A3'), 'mino', {
        'A': "1:3 2 | 3:4 | 2:2 3 4 | 5:4 | 4:3 3 | 4:2 5:2 | 3:2 ~2:2 | 1:4",
        'B': "5:3 4 | 1':4 | 5:2 4:2 | 3:4 | 4:2 3 2 | 3:4 | 2:2 5,:2 | 1:4"},
        [(2, '', 'k', ''), ('A', 'h', 'k', ''), ('B', 'h', 'k', 'd'), ('A', 'hd', 'k', 'd'), (1, '', 'k', '')],
        {'h': (hitoyogiri, 0.1, 0.85, 1), 'd': (daegeum, -0.2, 0.6, 1)},
        {'k': (gayageum, "1 4 5 4 | 5, 2 4 2 | 3, 1 3 1 | 5, 2 5 4", -0.3, 1.1, 0)}, {'d': ('d.......d...d...', 0.0, 0.45)}, low, swell=[(air, 1, -1, 16.0, 0.9)])
    # the high southern latitudes: nothing between here and the ice
    song('the_empty_quarter_of_the_sea', 'The Empty Quarter of the Sea', 0.80, 4, n('D4'), 'aeolian', {
        'A': "1:2 _3:2 | 5:4 | 4:2 3 2 | 3:4 | 1:2 _3:2 | 6:3 5 | 4 3 2:2 | 1:4",
        'B': "1':3 7 | 5:4 | 6:2 5 4 | 5:4 | 4:2 5 6 | 5:2 3:2 | 2 3 7,:2 | 1:4"},
        [(2, '', '', 'd'), ('A', 'm', '', 'd'), ('B', 'f', '', 'd'), ('A', 'mf', 'h', 'dw'), ('B', 'ml', 'h', 'dw'), (1, '', '', 'd')],
        {'m': (mens, 0.1, 1.0, 0), 'l': (mens, -0.2, 0.7, -1), 'f': (fiddle, -0.15, 0.9, 0)},
        {'h': (harp, "1,:0.5 5,:0.5 1:0.5 3:0.5 5:1 3:1 | 6,,:0.5 3,:0.5 6,:0.5 1:0.5 3:1 1:1", 0.3, 0.8, 0)}, {'d': ('D.....d.', 0.0, 0.7), 'w': ('....w...', 0.3, 0.35)}, low, swell=[(air, 1, -1, 13.0, 1.0), (air, 5, -2, 17.0, 0.7), (horn(0.18, 380, 0.5), 1, -1, 26.0, 0.5)])
    # the Caribbean and the Gulf: a fair trade wind
    song('trade_wind_islands', 'Trade Wind Islands', 0.24, 8, n('G4'), 'mixo', {
        'A': "3:2 5 3 r 2 1:2 | 2:3 3 5:4 | 6:2 5 3 r 5 6:2 | 5:8 | 3:2 5 3 r 2 1:2 | 2:3 4 3:4 | 2 1 7, 1 r 2 7,:2 | 1:8",
        'B': "5:2 6:2 1':3 6 | 5:3 3 5:4 | 4:2 5:2 6:3 4 | 5:8 | 1' 7 6 5 r 6 5:2 | 3:3 4 2:4 | 3 2 1 7, r 1 2:2 | 1:8"},
        [(2, '', 'v', 'x'), ('A', 'o', 'v', 'xd'), ('A', 'o', 'v', 'xd'), ('B', 'r', 'v', 'xdb'), ('A', 'or', 'v', 'xdb'), ('B', 'l', 'v', 'xd'), ('A', 'ol', 'v', 'xdb'), (1, '', 'v', 'x')],
        {'o': (ocarina, 0.15, 0.7, 0), 'r': (recorder, -0.2, 0.7, 0), 'l': (lambda f, d: lute(f, d, 0.7), 0.1, 1.5, 0)},
        {'v': (lute, "1,:3 1:1 5,:2 1:2 | 7,,:3 7,:1 4,:2 7,:2 | 4,,:3 4,:1 1,:2 4,:2 | 1,:3 1:1 5,:2 1:2", -0.3, 1.0, 0)}, {'x': ('x.xxx.xx', 0.35, 0.45), 'd': ('D..d..t.', 0.15, 0.45), 'b': ('b..b..b...b.b...', -0.35, 0.5)}, hand, swell=[(air, 1, -1, 17.0, 0.5)])
    # any sea by night
    song('stars_over_deep_water', 'Stars over Deep Water', 0.92, 4, n('G4'), 'lydian', {
        'A': "5:4 | 3:3 2 | 1:4 | r:4 | 3:2 5:2 | 7:3 6 | 5:4 | r:4 | 1':3 7 | 5:4 | 4:2 3:2 | 2:4 | 3:2 1:2 | 2:2 7,:2 | 1:4 | r:4"},
        [(2, '', 'hc', ''), ('A', 'v', 'hc', ''), ('A', 'fv', 'hc', ''), (2, '', 'hc', '')],
        {'v': (choir('u', 6, 0.8, 0.18), 0.0, 0.9, 0), 'f': (recorder, 0.2, 0.55, 0)},
        {'h': (harp, "1,:0.5 5,:0.5 2:0.5 5,:0.5 3:0.5 5,:0.5 2:0.5 5,:0.5 | 6,,:0.5 3,:0.5 1:0.5 3,:0.5 2:0.5 3,:0.5 1:0.5 3,:0.5 | 4,,:0.5 1,:0.5 6,:0.5 1,:0.5 1:0.5 1,:0.5 6,:0.5 1,:0.5 | 5,,:0.5 2,:0.5 7,:0.5 2,:0.5 2:0.5 2,:0.5 7,:0.5 2,:0.5", -0.25, 0.8, 0),
         'c': (chime, "r:3 5':1 | r:4 | r:1 3':3 | r:4", 0.3, 0.4, 0)}, swell=[(air, 1, -1, 16.0, 1.0), (air, 5, -1, 21.0, 0.6)])


if __name__ == '__main__':
    STEPS.update({'westering': 12, 'middle_sea': 8, 'grey_water': 12, 'monsoon_road': 16, 'between_the_islands': 16, 'the_star_path': 12, 'black_current': 16, 'trade_wind_islands': 8})
    seas()
