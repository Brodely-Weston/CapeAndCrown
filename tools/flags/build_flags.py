"""
Cape & Crown — Portuguese ship flags of c. 1500 (reign of King Manuel I, 1495–1521), drawn procedurally.
    python tools/flags/build_flags.py   → godot/assets/textures/flags/*.png

  royal_arms.png       main masthead: the king's arms on white — the Portuguese shield (five blue escutcheons,
                       each with five white bezants in saltire, on white; red bordure with seven gold castles),
                       crowned with an open royal crown
  order_of_christ.png  stern ensign: the red cross of the Order of Christ, with its white core, on white —
                       the flag of the Discoveries, flown as a naval flag and painted on the sails
  pennant.png          long masthead pennants: the Cross of Christ at the hoist, white fly edged in red
  castile.png, aragon.png, maghreb.png   flags for foreign merchantmen (Castile quartered castles and lions;
                       Aragon's red pales on gold; a plain red banner for the Maghrebi kingdoms)
  england.png, scotland.png, burgundy.png, france.png, hanse.png, denmark.png   the North (Stage 1.22): the
                       cross of St George; the saltire of St Andrew; the ragged red Cross of Burgundy of the
                       Habsburg Netherlands; gold lilies on blue; the Hanse's white over red; the Dannebrog
  venice.png, genoa.png, florence.png, papacy.png, ragusa.png, ottoman.png, hospitallers.png, mamluk.png,
  hafsid.png           the Mediterranean (Stage 1.32): St Mark's lion on crimson; the cross of St George
                       on white (Genoa's, the same as England's); Florence's red lily on white; the papal keys
                       on red; Ragusa's white banner of Libertas; the Ottoman red with a white crescent;
                       the Hospitallers' white cross on red; the Mamluk yellow with a crescent; Tunis' white
                       with a dark crescent (the last three as the period's portolan charts show them)
  kilwa.png, mombasa.png, malindi.png, swahili.png, mogadishu.png, adal.png, tahirid.png, ethiopia.png
                       Africa and the Red Sea (Stage 1.34): simple placeholder banners of our own for the Swahili
                       towns, the Adal sultanate, Tahirid Aden and Ethiopia -- not historical flags (little is known of
                       what most of them flew), to be redrawn if better evidence turns up
  kathiri.png ... bengal.png   the Indian Ocean (Stage 1.36): placeholder banners of the same kind for the
                       Kathiri, Sind, Gujarat, Ahmadnagar, Bijapur, Cannanore, Cochin and Bengal (we know of no record
                       of what they flew)
  hormuz.png, maldives.png, venad.png, vijayanagara.png, calicut.png, kotte.png, jaffna.png, malacca.png
                       (Stage 1.37) drawn from the record: Hormuz green with a yellow border and a silver crescent (as
                       the Portuguese commander Rui Freire de Andrade described it); the Maldives' plain red; Venad's
                       right-turning conch, white on red (its house device, later Travancore's flag); Vijayanagara's
                       royal sign -- the boar before a dagger under the sun and moon (the field colour is ours); the
                       Zamorin's war banner of Hanuman, red on white; Kotte's lion banner, the lion holding a sword,
                       within a leaf border; Jaffna's Nandi Kodi -- the couchant bull under the crescent moon and sun,
                       on saffron; and Malacca's red swallowtail with a black crescent, as the Cantino planisphere of
                       1502 shows it (cut with alpha; the flag shader discards it)
  pegu.png, ayutthaya.png, mushasha.png ... barus.png   (Stage 1.41) Pegu: the hamsa, the Mon kings' royal bird, gold
                       (the field is ours); Siam: plain red, as its ships flew it in the seventeenth century (nothing
                       earlier is known); placeholder banners for the Musha'sha' of Basra, the Jabrids, the Gajapati
                       kings, Arakan, Aceh, Pedir, Pasai, Aru and Barus
  muscovy.png ... crimea.png   the Slavic lands and the north (Stage 1.47): Muscovy's gold double-headed eagle on red;
                       Poland's crowned white eagle on red; Lithuania's Columns of Gediminas; the Teutonic Grand Master's
                       banner; Livonia the Order's black cross; Pomerania's red griffin; Hungary's bars and double cross;
                       the Crimean khans' tamga on blue (Muscovy's banner and Crimea's are reconstructions)
  sweden.png, norway.png   (Stages 1.48-1.49) Sweden's three crowns on blue; Norway's crowned lion with St Olav's axe on red
UV.x = 0 is the hoist (pole side). Godot assigns these by node name (scripts/toon_materials.gd).
"""
import math, os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'textures', 'flags')
WHITE = np.array([0.96, 0.95, 0.91]); RED = np.array([0.72, 0.09, 0.12]); BLUE = np.array([0.10, 0.20, 0.55])
GOLD = np.array([0.93, 0.74, 0.20]); DARK = np.array([0.25, 0.08, 0.06])
SS = 3   # supersampling


def canvas(w, h):
    yy, xx = np.mgrid[0:h * SS, 0:w * SS].astype(float) / SS
    return np.ones((h * SS, w * SS, 3)) * WHITE, xx, yy


def save(name, a, w, h):
    img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((w, h), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True); img.save(os.path.join(OUT, name)); print('wrote', name)


def shield_mask(xx, yy, cx, top, w, h):
    """Iberian shield: straight sides, rounded bottom."""
    x = (xx - cx) / (w / 2); y = (yy - top) / h
    straight = (np.abs(x) <= 1) & (y >= 0) & (y <= 0.55)
    round_ = (y > 0.55) & (x ** 2 + ((y - 0.55) / 0.45) ** 2 <= 1)
    return straight | round_


def christ_cross(a, xx, yy, cx, cy, A):
    """Cross pattée of the Order of Christ: red arms flaring to the ends, a thin white cross inside."""
    X, Y = xx - cx, yy - cy
    def arm(u, v):
        half = A * 0.1 + A * 0.2 * np.clip(u / A, 0, 1) ** 1.7
        return (u >= 0) & (u <= A) & (np.abs(v) <= half)
    m = arm(-Y, X) | arm(Y, X) | arm(X, Y) | arm(-X, Y)
    a[m] = RED
    inner = ((np.abs(X) < A * 0.04) & (np.abs(Y) < A * 0.86)) | ((np.abs(Y) < A * 0.04) & (np.abs(X) < A * 0.86))
    a[inner] = WHITE


def castle(a, xx, yy, cx, cy, s):
    """A small gold castle: three towers on a wall, a dark gate."""
    X, Y = xx - cx, yy - cy
    wall = (np.abs(X) < s * 0.5) & (Y > -s * 0.1) & (Y < s * 0.45)
    towers = np.zeros_like(wall)
    for tx, th in ((-0.38, 0.45), (0.0, 0.6), (0.38, 0.45)):
        towers |= (np.abs(X - tx * s) < s * 0.13) & (Y > -th * s) & (Y < 0)
        for mx in (-0.08, 0.08):   # merlons
            towers |= (np.abs(X - (tx + mx) * s) < s * 0.04) & (Y > -(th + 0.1) * s) & (Y < -th * s)
    a[wall | towers] = GOLD
    gate = (np.abs(X) < s * 0.09) & (Y > s * 0.15) & (Y < s * 0.45)
    a[gate] = DARK


def royal_arms():
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    cx, top, sw, sh = w * 0.5, h * 0.27, w * 0.30, h * 0.66
    outer = shield_mask(xx, yy, cx, top, sw, sh)
    a[outer] = RED
    bw = sw * 0.14
    inner = shield_mask(xx, yy, cx, top + bw, sw - 2 * bw, sh - 1.9 * bw)
    a[inner] = WHITE
    # seven castles round the bordure: three across the top, two down each side
    for (px, py) in ((cx - sw * 0.36, top + bw * 0.5), (cx, top + bw * 0.5), (cx + sw * 0.36, top + bw * 0.5),
                     (cx - sw * 0.43, top + sh * 0.42), (cx + sw * 0.43, top + sh * 0.42),
                     (cx - sw * 0.3, top + sh * 0.82), (cx + sw * 0.3, top + sh * 0.82)):
        castle(a, xx, yy, px, py, bw * 0.75)
    # five escutcheons (quinas) in cross, points down, each with five bezants in saltire
    ew, eh = sw * 0.17, sh * 0.2
    ic, iy = cx, top + bw + (sh - 1.9 * bw) * 0.44
    for (dx, dy) in ((0, 0), (0, -1), (0, 1), (-1, 0), (1, 0)):
        ex, ey = ic + dx * ew * 1.25, iy + dy * eh * 1.08
        m = shield_mask(xx, yy, ex, ey - eh / 2, ew, eh)
        a[m] = BLUE
        for (bx, by) in ((0, 0), (-1, -1), (1, -1), (-1, 1), (1, 1)):
            r = ew * 0.09
            b = (xx - (ex + bx * ew * 0.24)) ** 2 + (yy - (ey - eh * 0.06 + by * eh * 0.22)) ** 2 < r * r
            a[b] = WHITE
    # open royal crown over the shield
    ctop, cb = top - h * 0.19, top - h * 0.03
    band = (np.abs(xx - cx) < sw * 0.42) & (yy > cb - h * 0.05) & (yy < cb)
    a[band] = GOLD
    for k in range(5):
        px = cx + (k - 2) * sw * 0.2
        height = (0.15 if k % 2 == 0 else 0.11) * h
        leaf = (np.abs(xx - px) < sw * 0.06 * (1 - (cb - h * 0.05 - yy) / height)) & (yy > cb - h * 0.05 - height) & (yy < cb - h * 0.05)
        a[leaf] = GOLD
        ball = (xx - px) ** 2 + (yy - (cb - h * 0.05 - height)) ** 2 < (sw * 0.03) ** 2
        a[ball] = GOLD
    for k in range(4):   # jewels on the band
        j = (xx - (cx + (k - 1.5) * sw * 0.2)) ** 2 + (yy - (cb - h * 0.025)) ** 2 < (h * 0.012) ** 2
        a[j] = RED if k % 2 else BLUE
    save('royal_arms.png', a, w, h)


def order_of_christ():
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    christ_cross(a, xx, yy, w * 0.5, h * 0.5, h * 0.42)
    save('order_of_christ.png', a, w, h)


def pennant():
    w, h = 1024, 64
    a, xx, yy = canvas(w, h)
    edge = (yy < h * 0.1) | (yy > h * 0.9)
    a[edge & (xx > h * 1.1)] = RED
    christ_cross(a, xx, yy, h * 0.55, h * 0.5, h * 0.44)
    save('pennant.png', a, w, h)


def castile():
    """Crown of Castile: quartered — gold castle on red, purple lion on white."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    PURPLE = np.array([0.45, 0.12, 0.40])
    q = [(0, 0), (1, 1)]
    for (qi, qj) in ((0, 0), (1, 1), (0, 1), (1, 0)):
        x0, y0 = qi * w / 2, qj * h / 2
        m = (xx >= x0) & (xx < x0 + w / 2) & (yy >= y0) & (yy < y0 + h / 2)
        if qi == qj:
            a[m] = RED
            castle(a, xx, yy, x0 + w / 4, y0 + h / 4 + h * 0.04, h * 0.26)
        else:
            a[m] = WHITE
            cx, cy = x0 + w / 4, y0 + h / 4
            body = ((xx - cx) / (h * 0.16)) ** 2 + ((yy - cy - h * 0.02) / (h * 0.08)) ** 2 < 1
            head = (xx - (cx + h * 0.12)) ** 2 + (yy - (cy - h * 0.08)) ** 2 < (h * 0.055) ** 2
            legs = np.zeros_like(body)
            for lx in (-0.1, -0.03, 0.06, 0.12):
                legs |= (np.abs(xx - (cx + lx * h)) < h * 0.018) & (yy > cy) & (yy < cy + h * 0.14)
            tail = (np.abs(xx - (cx - h * 0.2)) < h * 0.015) & (yy > cy - h * 0.14) & (yy < cy)
            crown = (np.abs(xx - (cx + h * 0.12)) < h * 0.04) & (yy > cy - h * 0.16) & (yy < cy - h * 0.12)
            a[body | head | legs | tail] = PURPLE
            a[crown] = GOLD
    save('castile.png', a, w, h)


def aragon():
    """Crown of Aragon: four red pales on gold."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = GOLD
    for k in range(4):
        y0 = h * (1 + 2 * k) / 9
        a[(yy >= y0) & (yy < y0 + h / 9)] = RED
    save('aragon.png', a, w, h)


def maghreb():
    """Plain red banner, as flown by the Maghrebi kingdoms' ships (Wattasid Morocco, Zayyanid Tlemcen)."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = RED * 0.95
    save('maghreb.png', a, w, h)


def pirate():
    """Corsairs (game marking, not a period flag): a black field with a red band at the hoist, so a rover's sails
    read differently at a glance from the plain red of the Maghrebi kingdoms' honest ships."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.07, 0.06, 0.06])
    a[xx < w * 0.28] = RED * 0.9
    save('pirate.png', a, w, h)


def england():
    """Cross of St George: a red cross on white."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[(np.abs(xx - w / 2) < h * 0.1) | (np.abs(yy - h / 2) < h * 0.1)] = RED
    save('england.png', a, w, h)


def scotland():
    """Saltire of St Andrew: a white diagonal cross on blue."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.08, 0.26, 0.62])
    u, v = xx / w, yy / h
    a[(np.abs(u - v) < 0.1) | (np.abs(u - (1 - v)) < 0.1)] = WHITE
    save('scotland.png', a, w, h)


def burgundy():
    """Cross of Burgundy: a red saltire of two knotty staves (the ragged cross) on white."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    u, v = xx / w, yy / h
    for d in (u - v, u - (1 - v)):
        a[np.abs(d) < 0.055] = RED
    # the knots: short stubs along each staff
    for t in np.linspace(0.12, 0.88, 7):
        for (cx, cy, sx) in ((t, t, 1), (t, 1 - t, -1)):
            m = (np.abs((u - cx) * 1.0 + (v - cy) * sx) < 0.03) & (np.abs((u - cx) - (v - cy) * sx) < 0.13)
            a[m] = RED
    save('burgundy.png', a, w, h)


def france():
    """Royal France: three gold lilies on blue."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.10, 0.22, 0.58])
    for (cx, cy) in ((w * 0.33, h * 0.32), (w * 0.67, h * 0.32), (w * 0.5, h * 0.7)):
        s = h * 0.13
        petal = (np.abs(xx - cx) / (s * 0.28)) + (np.abs(yy - (cy - s * 0.2)) / (s * 0.75)) < 1
        side_l = ((xx - (cx - s * 0.55)) ** 2 + (yy - (cy - s * 0.05)) ** 2 < (s * 0.32) ** 2) & ~((xx - (cx - s * 0.35)) ** 2 + (yy - (cy - s * 0.3)) ** 2 < (s * 0.3) ** 2)
        side_r = ((xx - (cx + s * 0.55)) ** 2 + (yy - (cy - s * 0.05)) ** 2 < (s * 0.32) ** 2) & ~((xx - (cx + s * 0.35)) ** 2 + (yy - (cy - s * 0.3)) ** 2 < (s * 0.3) ** 2)
        band = (np.abs(xx - cx) < s * 0.55) & (np.abs(yy - (cy + s * 0.25)) < s * 0.09)
        foot = (np.abs(xx - cx) < s * 0.16) & (yy > cy + s * 0.25) & (yy < cy + s * 0.75)
        a[petal | side_l | side_r | band | foot] = GOLD
    save('france.png', a, w, h)


def hanse():
    """The Hanse's colours (as Lübeck's): white over red."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[yy >= h / 2] = RED
    save('hanse.png', a, w, h)


def denmark():
    """The Dannebrog: a white Nordic cross on red."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = RED
    a[(np.abs(xx - w * 0.37) < h * 0.07) | (np.abs(yy - h / 2) < h * 0.07)] = WHITE
    save('denmark.png', a, w, h)


def crescent(a, xx, yy, cx, cy, r, col, open_to=1.0):
    """A crescent: a disc less a disc set off toward the fly (open_to = +1) or the hoist (-1)."""
    outer = (xx - cx) ** 2 + (yy - cy) ** 2 < r * r
    inner = (xx - (cx + open_to * r * 0.42)) ** 2 + (yy - cy) ** 2 < (r * 0.82) ** 2
    a[outer & ~inner] = col


def venice():
    """Venice: the winged lion of St Mark, gold on crimson, holding his open book."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.62, 0.07, 0.10])
    crim = np.array([0.62, 0.07, 0.10])
    cx, cy = w * 0.52, h * 0.62                     # the body's middle; he faces the hoist
    body = ((xx - cx) / (w * 0.16)) ** 2 + ((yy - cy) / (h * 0.11)) ** 2 < 1
    chest = ((xx - (cx - w * 0.13)) / (w * 0.07)) ** 2 + ((yy - (cy - h * 0.06)) / (h * 0.15)) ** 2 < 1
    head = (xx - (cx - w * 0.2)) ** 2 + (yy - (cy - h * 0.24)) ** 2 < (h * 0.085) ** 2
    mane = (xx - (cx - w * 0.18)) ** 2 + (yy - (cy - h * 0.2)) ** 2 < (h * 0.12) ** 2
    muzzle = (np.abs(xx - (cx - w * 0.27)) < w * 0.03) & (np.abs(yy - (cy - h * 0.22)) < h * 0.04)
    # the wing: a fan rising from the shoulder toward the fly, its feathers marked in crimson
    sx, sy = cx - w * 0.06, cy - h * 0.08
    ang = np.arctan2(-(yy - sy), xx - sx); rad = np.hypot(xx - sx, yy - sy)
    wing = (ang > 0.45) & (ang < 1.45) & (rad < h * 0.42) & (rad > h * 0.03)
    feathers = wing & (np.abs(np.sin(ang * 14.0)) < 0.18) & (rad > h * 0.12)
    legs = np.zeros_like(body)
    for lx in (-0.12, -0.06, 0.08, 0.13):
        legs |= (np.abs(xx - (cx + w * lx)) < w * 0.017) & (yy > cy) & (yy < cy + h * 0.24)
    tail = (np.hypot(xx - (cx + w * 0.2), yy - (cy - h * 0.12)) < h * 0.13) & (np.hypot(xx - (cx + w * 0.2), yy - (cy - h * 0.12)) > h * 0.09) & (xx > cx + w * 0.17)
    book = (np.abs(xx - (cx - w * 0.3)) < w * 0.05) & (np.abs(yy - (cy + h * 0.02)) < h * 0.08)
    paw = (np.abs(xx - (cx - w * 0.22)) < w * 0.05) & (np.abs(yy - (cy + h * 0.0)) < h * 0.025)
    a[body | chest | head | mane | muzzle | wing | legs | tail | paw] = GOLD
    a[feathers] = crim
    a[book] = WHITE
    a[(np.abs(xx - (cx - w * 0.3)) < w * 0.004) & (np.abs(yy - (cy + h * 0.02)) < h * 0.08)] = DARK
    halo = (np.abs(np.hypot(xx - (cx - w * 0.2), yy - (cy - h * 0.24)) - h * 0.15) < h * 0.012)
    a[halo] = GOLD
    save('venice.png', a, w, h)


def genoa():
    """Genoa: the red cross of St George on white (the Republic's, flown long before England took it up)."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[(np.abs(xx - w / 2) < h * 0.09) | (np.abs(yy - h / 2) < h * 0.09)] = RED
    save('genoa.png', a, w, h)


def florence():
    """Florence: the red lily (giglio) on white."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    cx, cy, s = w * 0.5, h * 0.5, h * 0.32
    petal = (np.abs(xx - cx) / (s * 0.24)) + (np.abs(yy - (cy - s * 0.25)) / (s * 0.8)) < 1
    for sx in (-1, 1):
        side = ((xx - (cx + sx * s * 0.58)) ** 2 + (yy - (cy - s * 0.1)) ** 2 < (s * 0.34) ** 2) & ~((xx - (cx + sx * s * 0.36)) ** 2 + (yy - (cy - s * 0.38)) ** 2 < (s * 0.32) ** 2)
        stamen = (np.abs(xx - (cx + sx * s * 0.3)) < s * 0.05) & (yy > cy - s * 0.75) & (yy < cy - s * 0.2)
        a[side | stamen] = RED
    band = (np.abs(xx - cx) < s * 0.6) & (np.abs(yy - (cy + s * 0.25)) < s * 0.09)
    foot = (np.abs(xx - cx) < s * 0.18) & (yy > cy + s * 0.25) & (yy < cy + s * 0.8)
    a[petal | band | foot] = RED
    save('florence.png', a, w, h)


def papacy():
    """The Papal States: the keys of St Peter, gold and silver, crossed in saltire on red."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = RED
    u, v = xx - w / 2, yy - h / 2
    for (d, col) in ((u - v * 1.25, GOLD), (u + v * 1.25, WHITE * 0.95)):
        shaft = (np.abs(d) < h * 0.035) & (np.abs(v) < h * 0.34)
        a[shaft] = col
    for (sx, col) in ((1, GOLD), (-1, WHITE * 0.95)):
        bow = ((u - sx * h * 0.42) ** 2 + (v - h * 0.34) ** 2 < (h * 0.09) ** 2) & ~((u - sx * h * 0.42) ** 2 + (v - h * 0.34) ** 2 < (h * 0.045) ** 2)
        bit = (np.abs(u + sx * h * 0.42) < h * 0.08) & (np.abs(v + h * 0.33) < h * 0.035)
        a[bow | bit] = col
    save('papacy.png', a, w, h)


def ragusa():
    """Ragusa: the white banner of the Republic with the red scroll of LIBERTAS across it."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    band = (np.abs(yy - h / 2) < h * 0.12) & (np.abs(xx - w / 2) < w * 0.38)
    ends = (np.abs(yy - h / 2) < h * 0.07) & (np.abs(xx - w / 2) < w * 0.44)
    a[band | ends] = RED
    for k in range(8):                                    # the lettering, as white strokes
        x0 = w * (0.17 + k * 0.085)
        a[(np.abs(xx - x0) < w * 0.012) & (np.abs(yy - h / 2) < h * 0.07)] = WHITE
    save('ragusa.png', a, w, h)


def ottoman():
    """The Ottomans: red with a white crescent (simplified from the period's crescent banners)."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.74, 0.08, 0.10])
    crescent(a, xx, yy, w * 0.45, h * 0.5, h * 0.3, WHITE)
    save('ottoman.png', a, w, h)


def hospitallers():
    """The Knights of St John (Rhodes): a white cross on red."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = RED
    a[(np.abs(xx - w / 2) < h * 0.1) | (np.abs(yy - h / 2) < h * 0.1)] = WHITE
    save('hospitallers.png', a, w, h)


def mamluk():
    """The Mamluk sultanate: yellow with a white crescent, as the portolans show its ships and towns."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.93, 0.76, 0.22])
    crescent(a, xx, yy, w * 0.47, h * 0.5, h * 0.3, np.array([0.55, 0.08, 0.08]))
    save('mamluk.png', a, w, h)


def hafsid():
    """Hafsid Tunis: white with a dark crescent (as the period's charts show Tunis)."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    crescent(a, xx, yy, w * 0.47, h * 0.5, h * 0.3, np.array([0.12, 0.12, 0.14]), -1.0)
    save('hafsid.png', a, w, h)


def banner(name, field, draw):
    """A placeholder banner (Stage 1.34): a field colour and a simple device."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h)
    a[:] = np.array(field)
    draw(a, xx, yy, w, h)
    save(name, a, w, h)


def africa():
    GRN = np.array([0.12, 0.45, 0.25])
    banner('kilwa.png', [0.55, 0.08, 0.12], lambda a, xx, yy, w, h: (
        a.__setitem__((yy > h * 0.72), GOLD), a.__setitem__(((xx - w * 0.5) ** 2 + (yy - h * 0.38) ** 2 < (h * 0.17) ** 2), GOLD)))
    banner('mombasa.png', [0.72, 0.09, 0.12], lambda a, xx, yy, w, h: a.__setitem__((yy > h * 0.5), WHITE))
    banner('malindi.png', WHITE, lambda a, xx, yy, w, h: (
        a.__setitem__(((xx < h * 0.08) | (xx > w - h * 0.08) | (yy < h * 0.08) | (yy > h * 0.92)), GRN),
        a.__setitem__(((xx - w * 0.5) ** 2 + (yy - h * 0.5) ** 2 < (h * 0.2) ** 2), GRN)))
    banner('swahili.png', [0.45, 0.1, 0.1], lambda a, xx, yy, w, h: a.__setitem__((xx < w * 0.22), WHITE))
    banner('mogadishu.png', [0.18, 0.36, 0.66], lambda a, xx, yy, w, h: crescent(a, xx, yy, w * 0.47, h * 0.5, h * 0.3, WHITE))
    banner('adal.png', GRN, lambda a, xx, yy, w, h: crescent(a, xx, yy, w * 0.5, h * 0.5, h * 0.3, WHITE, -1.0))
    banner('tahirid.png', WHITE, lambda a, xx, yy, w, h: a.__setitem__((np.abs(xx - w * 0.5) / (w * 0.3) + np.abs(yy - h * 0.5) / (h * 0.38) < 1), RED))
    banner('ethiopia.png', GOLD, lambda a, xx, yy, w, h: a.__setitem__(((np.abs(xx - w * 0.5) < h * 0.07) & (np.abs(yy - h * 0.5) < h * 0.36)) |
                                                                     ((np.abs(yy - h * 0.5) < h * 0.07) & (np.abs(xx - w * 0.5) < h * 0.36)), RED))


def india():
    """Stage 1.36: placeholder banners for the Indian Ocean states (field and one simple device each)."""
    def put(mask_fn, col):
        def d(a, xx, yy, w, h):
            a[mask_fn(xx, yy, w, h)] = np.array(col)
        return d
    disc = lambda col, r=0.2: put(lambda xx, yy, w, h: (xx - w * 0.5) ** 2 + (yy - h * 0.5) ** 2 < (h * r) ** 2, col)
    hband = lambda col, y0, y1: put(lambda xx, yy, w, h: (yy > h * y0) & (yy < h * y1), col)
    vband = lambda col, x0, x1: put(lambda xx, yy, w, h: (xx > w * x0) & (xx < w * x1), col)
    border = lambda col: put(lambda xx, yy, w, h: (xx < h * 0.08) | (xx > w - h * 0.08) | (yy < h * 0.08) | (yy > h * 0.92), col)
    diamond = lambda col: put(lambda xx, yy, w, h: np.abs(xx - w * 0.5) / (w * 0.3) + np.abs(yy - h * 0.5) / (h * 0.38) < 1, col)
    W_, G_, R_, Y_ = [0.96, 0.95, 0.91], [0.12, 0.45, 0.25], [0.72, 0.09, 0.12], [0.93, 0.74, 0.20]
    banner('kathiri.png', W_, hband(G_, 0.55, 1.01))
    banner('samma.png', G_, disc(W_))
    banner('gujarat.png', [0.6, 0.06, 0.12], border(Y_))
    banner('ahmadnagar.png', [0.08, 0.32, 0.18], hband(W_, -0.01, 0.22))
    banner('bijapur.png', G_, disc(Y_))
    banner('kolathiri.png', R_, hband([0.92, 0.5, 0.12], 0.5, 1.01))
    banner('cochin.png', [0.2, 0.3, 0.62], border(W_))
    banner('bengal.png', [0.1, 0.42, 0.42], lambda a, xx, yy, w, h: crescent(a, xx, yy, w * 0.47, h * 0.5, h * 0.3, np.array(Y_)))


def ell(xx, yy, cx, cy, rx, ry):
    return ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 < 1


def box(xx, yy, x0, y0, x1, y1):
    return (xx >= x0) & (xx <= x1) & (yy >= y0) & (yy <= y1)


def poly(xx, yy, pts):
    """Even-odd point-in-polygon over the whole grid."""
    inside = np.zeros(xx.shape, bool)
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]; x2, y2 = pts[(i + 1) % n]
        if y1 == y2: continue
        cond = ((y1 > yy) != (y2 > yy)) & (xx < (x2 - x1) * (yy - y1) / (y2 - y1) + x1)
        inside ^= cond
    return inside


def historical():
    """Stage 1.37: the Indian Ocean flags that the record gives us (see the header)."""
    w, h = 512, 320
    SAFF = np.array([0.95, 0.55, 0.12]); SILV = np.array([0.88, 0.89, 0.9]); BLK = np.array([0.08, 0.07, 0.07])

    # Hormuz: green, a yellow border, a silver crescent
    a, xx, yy = canvas(w, h)
    a[:] = GOLD
    a[box(xx, yy, h * 0.1, h * 0.1, w - h * 0.1, h * 0.9)] = np.array([0.1, 0.45, 0.22])
    crescent(a, xx, yy, w * 0.5, h * 0.5, h * 0.25, SILV)
    save('hormuz.png', a, w, h)

    # the Maldives: plain red
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.78, 0.08, 0.1])
    save('maldives.png', a, w, h)

    # Venad: a white right-turning conch on red
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.75, 0.08, 0.1])
    cx, cy = w * 0.5, h * 0.52
    shell = ell(xx, yy, cx, cy, h * 0.16, h * 0.27) | poly(xx, yy, [(cx - h * 0.07, cy - h * 0.2), (cx + h * 0.02, cy - h * 0.42), (cx + h * 0.1, cy - h * 0.18)])
    lip = ell(xx, yy, cx + h * 0.12, cy + h * 0.05, h * 0.08, h * 0.2)
    a[shell | lip] = WHITE
    for k in range(4):                       # the whorls, turning to the right
        yk = cy - h * 0.2 + k * h * 0.1
        a[(np.abs(yy - (yk + (xx - cx) * 0.35)) < h * 0.01) & shell & (xx < cx + h * 0.1)] = np.array([0.7, 0.62, 0.55])
    a[ell(xx, yy, cx + h * 0.12, cy + h * 0.05, h * 0.03, h * 0.13)] = np.array([0.93, 0.78, 0.7])
    save('venad.png', a, w, h)

    # Vijayanagara: the boar facing a dagger, the sun and the moon above (saffron field: our choice)
    a, xx, yy = canvas(w, h)
    a[:] = SAFF
    dark = np.array([0.32, 0.12, 0.06])
    bx, by = w * 0.56, h * 0.62
    boar = ell(xx, yy, bx, by, w * 0.17, h * 0.15) | ell(xx, yy, bx - w * 0.15, by - h * 0.03, w * 0.08, h * 0.1)
    boar |= poly(xx, yy, [(bx - w * 0.2, by - h * 0.1), (bx - w * 0.3, by + h * 0.0), (bx - w * 0.29, by + h * 0.06), (bx - w * 0.19, by + h * 0.06)])
    boar |= poly(xx, yy, [(bx - w * 0.05, by - h * 0.14), (bx + w * 0.1, by - h * 0.17), (bx + w * 0.02, by - h * 0.08)])   # bristled back
    for lx in (-0.1, -0.04, 0.07, 0.12):
        boar |= box(xx, yy, bx + w * lx - w * 0.015, by, bx + w * lx + w * 0.015, by + h * 0.25)
    boar |= ell(xx, yy, bx + w * 0.17, by - h * 0.05, w * 0.012, h * 0.06)                      # tail
    a[boar] = dark
    a[poly(xx, yy, [(bx - w * 0.26, by + h * 0.02), (bx - w * 0.3, by - h * 0.06), (bx - w * 0.25, by - h * 0.0)])] = WHITE   # tusk
    a[ell(xx, yy, bx - w * 0.17, by - h * 0.07, w * 0.008, h * 0.014)] = GOLD                  # eye
    dx = w * 0.17                                                       # the dagger, point up, before the boar
    a[poly(xx, yy, [(dx - w * 0.012, h * 0.75), (dx + w * 0.012, h * 0.75), (dx, h * 0.3)])] = SILV
    a[box(xx, yy, dx - w * 0.035, h * 0.75, dx + w * 0.035, h * 0.78)] = GOLD
    a[box(xx, yy, dx - w * 0.008, h * 0.78, dx + w * 0.008, h * 0.88)] = dark
    a[ell(xx, yy, w * 0.35, h * 0.2, h * 0.08, h * 0.08)] = np.array([0.85, 0.15, 0.08])         # the sun
    crescent(a, xx, yy, w * 0.68, h * 0.2, h * 0.08, WHITE, -1.0)                               # the moon
    save('vijayanagara.png', a, w, h)

    # Calicut: the Zamorin's war banner, Hanuman in red on white
    a, xx, yy = canvas(w, h)
    a[:] = WHITE
    hr = np.array([0.72, 0.1, 0.08])
    cx = w * 0.5
    fig = ell(xx, yy, cx, h * 0.24, h * 0.075, h * 0.085)                                       # head
    fig |= ell(xx, yy, cx - h * 0.05, h * 0.27, h * 0.045, h * 0.035)                           # muzzle, facing the hoist
    fig |= poly(xx, yy, [(cx - h * 0.09, h * 0.33), (cx + h * 0.09, h * 0.33), (cx + h * 0.07, h * 0.6), (cx - h * 0.07, h * 0.6)])
    fig |= poly(xx, yy, [(cx - h * 0.07, h * 0.58), (cx - h * 0.02, h * 0.58), (cx - h * 0.12, h * 0.9), (cx - h * 0.18, h * 0.9)])   # striding legs
    fig |= poly(xx, yy, [(cx + h * 0.02, h * 0.58), (cx + h * 0.07, h * 0.58), (cx + h * 0.15, h * 0.9), (cx + h * 0.09, h * 0.9)])
    fig |= poly(xx, yy, [(cx - h * 0.08, h * 0.36), (cx - h * 0.05, h * 0.42), (cx - h * 0.25, h * 0.2), (cx - h * 0.28, h * 0.24)])  # raised arm
    fig |= poly(xx, yy, [(cx + h * 0.08, h * 0.36), (cx + h * 0.1, h * 0.42), (cx + h * 0.2, h * 0.58), (cx + h * 0.16, h * 0.6)])
    fig |= ell(xx, yy, cx - h * 0.3, h * 0.13, h * 0.06, h * 0.07)                              # the mace's head
    fig |= poly(xx, yy, [(cx - h * 0.3, h * 0.17), (cx - h * 0.27, h * 0.17), (cx - h * 0.22, h * 0.32), (cx - h * 0.25, h * 0.32)])
    rr = np.hypot(xx - (cx + h * 0.2), yy - h * 0.38)                                           # the tail, curled up
    fig |= (rr > h * 0.17) & (rr < h * 0.21) & ~((xx < cx + h * 0.2) & (yy > h * 0.38)) & (xx > cx + h * 0.05)
    a[fig] = hr
    save('calicut.png', a, w, h)

    # Kotte: the lion banner -- a lion with a sword, within a border of leaves, on white
    a, xx, yy = canvas(w, h)
    a[:] = WHITE
    bd = h * 0.1
    edge = ~box(xx, yy, bd, bd, w - bd, h - bd)
    a[edge] = np.array([0.15, 0.25, 0.6])
    leaf = edge & (np.sin((xx + yy) / (h * 0.045)) > 0.3)
    a[leaf] = np.array([0.75, 0.1, 0.1])
    lg = np.array([0.82, 0.58, 0.12]); cx, cy = w * 0.53, h * 0.6
    lion = ell(xx, yy, cx, cy, w * 0.16, h * 0.11) | ell(xx, yy, cx - w * 0.13, cy - h * 0.06, w * 0.07, h * 0.14)
    lion |= ell(xx, yy, cx - w * 0.17, cy - h * 0.22, h * 0.12, h * 0.12)                       # maned head
    lion |= ell(xx, yy, cx - w * 0.23, cy - h * 0.2, w * 0.035, h * 0.045)                      # muzzle
    for lx in (-0.12, -0.05, 0.08, 0.13):
        lion |= box(xx, yy, cx + w * lx - w * 0.016, cy, cx + w * lx + w * 0.016, cy + h * 0.22)
    lion |= poly(xx, yy, [(cx - w * 0.1, cy - h * 0.02), (cx - w * 0.08, cy + h * 0.03), (cx - w * 0.25, cy - h * 0.02), (cx - w * 0.25, cy - h * 0.07)])   # raised forepaw
    rr = np.hypot(xx - (cx + w * 0.19), yy - (cy - h * 0.12))
    lion |= (rr > h * 0.09) & (rr < h * 0.12) & (xx > cx + w * 0.16)
    a[lion] = lg
    a[ell(xx, yy, cx - w * 0.2, cy - h * 0.24, w * 0.008, h * 0.014)] = DARK
    sx = cx - w * 0.27                                                  # the sword, held up
    a[poly(xx, yy, [(sx - w * 0.01, cy - h * 0.06), (sx + w * 0.01, cy - h * 0.06), (sx, cy - h * 0.48)])] = SILV
    a[box(xx, yy, sx - w * 0.03, cy - h * 0.07, sx + w * 0.03, cy - h * 0.045)] = GOLD
    save('kotte.png', a, w, h)

    # Jaffna: the Nandi Kodi -- the couchant bull under the crescent moon and the sun, on saffron
    a, xx, yy = canvas(w, h)
    a[:] = SAFF
    cx, cy = w * 0.52, h * 0.66
    bull = ell(xx, yy, cx, cy, w * 0.19, h * 0.13) | ell(xx, yy, cx - w * 0.19, cy - h * 0.1, w * 0.06, h * 0.09)
    bull |= ell(xx, yy, cx - w * 0.06, cy - h * 0.13, w * 0.08, h * 0.08)                       # the hump
    bull |= box(xx, yy, cx - w * 0.2, cy + h * 0.06, cx + w * 0.17, cy + h * 0.15)              # folded legs
    bull |= poly(xx, yy, [(cx - w * 0.21, cy - h * 0.17), (cx - w * 0.24, cy - h * 0.29), (cx - w * 0.19, cy - h * 0.18)])   # horns
    bull |= poly(xx, yy, [(cx - w * 0.16, cy - h * 0.17), (cx - w * 0.14, cy - h * 0.29), (cx - w * 0.13, cy - h * 0.16)])
    a[bull] = WHITE
    a[ell(xx, yy, cx - w * 0.2, cy - h * 0.1, w * 0.007, h * 0.012)] = DARK
    bowl = ell(xx, yy, w * 0.5, h * 0.2, h * 0.13, h * 0.13) & ~ell(xx, yy, w * 0.5, h * 0.14, h * 0.13, h * 0.12)
    a[bowl] = SILV                                                      # the crescent moon, horns up
    a[ell(xx, yy, w * 0.5, h * 0.17, h * 0.06, h * 0.06)] = GOLD        # the sun within it
    save('jaffna.png', a, w, h)

    # Malacca: a red swallowtail with a black crescent (Cantino planisphere, 1502)
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.78, 0.1, 0.1])
    crescent(a, xx, yy, w * 0.38, h * 0.5, h * 0.24, BLK)
    notch = poly(xx, yy, [(w * 1.01, -1), (w * 1.01, h + 1), (w * 0.72, h * 0.5)])
    rgba = np.dstack([a, np.where(notch, 0.0, 1.0)])
    img = Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), 'RGBA').resize((w, h), Image.LANCZOS)
    img.save(os.path.join(OUT, 'malacca.png')); print('wrote malacca.png')


def bay():
    """Stage 1.41: the Bay of Bengal, the Gulf's head and Sumatra."""
    w, h = 512, 320
    # Pegu: the hamsa -- a goose-like bird with a crest and a long sweeping tail, gold on deep red
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.55, 0.08, 0.1])
    cx, cy = w * 0.5, h * 0.58
    bird = ell(xx, yy, cx, cy, w * 0.13, h * 0.14)
    bird |= ell(xx, yy, cx - w * 0.14, cy - h * 0.26, w * 0.045, h * 0.07)                     # head
    bird |= poly(xx, yy, [(cx - w * 0.1, cy - h * 0.05), (cx - w * 0.06, cy - h * 0.05), (cx - w * 0.12, cy - h * 0.22), (cx - w * 0.16, cy - h * 0.22)])   # neck
    bird |= poly(xx, yy, [(cx - w * 0.18, cy - h * 0.28), (cx - w * 0.25, cy - h * 0.24), (cx - w * 0.18, cy - h * 0.22)])   # beak
    bird |= poly(xx, yy, [(cx + w * 0.1, cy - h * 0.06), (cx + w * 0.3, cy - h * 0.38), (cx + w * 0.26, cy - h * 0.05), (cx + w * 0.13, cy + h * 0.06)])   # tail
    bird |= poly(xx, yy, [(cx - w * 0.13, cy - h * 0.3), (cx - w * 0.09, cy - h * 0.42), (cx - w * 0.12, cy - h * 0.29)])   # crest
    bird |= box(xx, yy, cx - w * 0.04, cy + h * 0.12, cx - w * 0.025, cy + h * 0.26) | box(xx, yy, cx + w * 0.03, cy + h * 0.12, cx + w * 0.045, cy + h * 0.26)
    a[bird] = GOLD
    a[ell(xx, yy, cx - w * 0.15, cy - h * 0.27, w * 0.007, h * 0.012)] = DARK
    a[poly(xx, yy, [(cx - w * 0.06, cy - h * 0.02), (cx + w * 0.12, cy - h * 0.03), (cx + w * 0.04, cy + h * 0.08)])] = np.array([0.8, 0.55, 0.12])   # wing
    save('pegu.png', a, w, h)
    # Siam: plain red
    a, xx, yy = canvas(w, h)
    a[:] = np.array([0.76, 0.12, 0.12])
    save('ayutthaya.png', a, w, h)
    # placeholders (simple devices chosen not to look like any modern flag)
    def put(mask_fn, col):
        def d(a, xx, yy, w, h):
            a[mask_fn(xx, yy, w, h)] = np.array(col)
        return d
    W_, G_, Y_ = [0.96, 0.95, 0.91], [0.12, 0.45, 0.25], [0.93, 0.74, 0.20]
    banner('mushasha.png', [0.1, 0.35, 0.2], put(lambda xx, yy, w, h: (yy > h * 0.78) | ((xx - w * 0.5) ** 2 + (yy - h * 0.42) ** 2 < (h * 0.14) ** 2), W_))
    banner('jabrid.png', [0.42, 0.14, 0.12], put(lambda xx, yy, w, h: np.abs(xx - w * 0.5) / (w * 0.2) + np.abs(yy - h * 0.5) / (h * 0.32) < 1, Y_))
    banner('gajapati.png', [0.95, 0.6, 0.15], put(lambda xx, yy, w, h: ell(xx, yy, w * 0.5, h * 0.55, w * 0.16, h * 0.2) | box(xx, yy, w * 0.36, h * 0.6, w * 0.64, h * 0.8), [0.45, 0.3, 0.6]))
    banner('arakan.png', [0.85, 0.78, 0.55], put(lambda xx, yy, w, h: poly(xx, yy, [(w * 0.5, h * 0.18), (w * 0.62, h * 0.82), (w * 0.38, h * 0.82)]), [0.55, 0.1, 0.1]))
    banner('aceh.png', [0.15, 0.4, 0.25], put(lambda xx, yy, w, h: np.abs(yy - h * 0.5 - (xx - w * 0.5) * 0.15) < h * 0.07, W_))
    banner('pedir.png', [0.7, 0.15, 0.1], put(lambda xx, yy, w, h: box(xx, yy, w * 0.3, h * 0.3, w * 0.7, h * 0.7), Y_))
    banner('pasai.png', W_, put(lambda xx, yy, w, h: ell(xx, yy, w * 0.5, h * 0.5, h * 0.22, h * 0.22) & ~ell(xx, yy, w * 0.5 + h * 0.08, h * 0.5, h * 0.18, h * 0.18), G_))
    banner('aru.png', [0.2, 0.2, 0.25], put(lambda xx, yy, w, h: (yy < h * 0.2) | (yy > h * 0.8), Y_))
    banner('barus.png', [0.35, 0.55, 0.3], put(lambda xx, yy, w, h: ell(xx, yy, w * 0.5, h * 0.5, w * 0.12, h * 0.3), W_))


def mainland():
    """Stage 1.42: placeholder banners for Patani, Cambodia, Champa and Dai Viet (no record of what they flew)."""
    def put(mask_fn, col):
        def d(a, xx, yy, w, h):
            a[mask_fn(xx, yy, w, h)] = np.array(col)
        return d
    W_, Y_ = [0.96, 0.95, 0.91], [0.93, 0.74, 0.20]
    # Patani: a white crescent-less disc over a green hoist band on yellow
    banner('patani.png', Y_, put(lambda xx, yy, w, h: (xx < w * 0.22) | ell(xx, yy, w * 0.6, h * 0.5, h * 0.17, h * 0.17), [0.12, 0.42, 0.3]))
    # Cambodia: a stepped temple-mountain in gold on deep blue-violet
    banner('cambodia.png', [0.22, 0.18, 0.45], put(lambda xx, yy, w, h: box(xx, yy, w * 0.3, h * 0.66, w * 0.7, h * 0.78) | box(xx, yy, w * 0.37, h * 0.5, w * 0.63, h * 0.66)
           | box(xx, yy, w * 0.44, h * 0.34, w * 0.56, h * 0.5) | poly(xx, yy, [(w * 0.5, h * 0.16), (w * 0.535, h * 0.34), (w * 0.465, h * 0.34)]), Y_))
    # Champa: a white lotus (three petals) on saffron-brown
    banner('champa.png', [0.62, 0.32, 0.12], put(lambda xx, yy, w, h: ell(xx, yy, w * 0.5, h * 0.48, w * 0.05, h * 0.2) | ell(xx, yy, w * 0.43, h * 0.56, w * 0.08, h * 0.1)
           | ell(xx, yy, w * 0.57, h * 0.56, w * 0.08, h * 0.1) | box(xx, yy, w * 0.37, h * 0.7, w * 0.63, h * 0.74), W_))
    # Dai Viet: a yellow border round a dark-green field (imperial yellow without the modern star)
    banner('daiviet.png', Y_, put(lambda xx, yy, w, h: box(xx, yy, w * 0.1, h * 0.16, w * 0.9, h * 0.84), [0.1, 0.32, 0.22]))


def east_asia():
    """Stage 1.46. The Japanese houses fly their kamon, black on white, as on their banners and sails: Ashikaga's
    maru ni futatsubiki (two bars in a ring), Hosokawa's kuyō (nine stars), the Ōuchi-bishi (a lozenge of four
    lozenges), Shimazu's maru ni jūji (a cross in a ring), Sō's sumitate yotsume-yui (four hollow lozenges), the
    Matsura mitsuboshi (three stars) and the Hōjō mitsu-uroko (three scales). Ryukyu: the Shō family's hidari
    mitsudomoe on the yellow of Ryukyu's ship banners. Ming: the dynasty's name, 明, in a white roundel on imperial
    yellow; Joseon: a command banner (令) -- neither had a flag in the modern sense, so both are reconstructions."""
    from PIL import ImageDraw, ImageFont
    W_, K_ = [0.95, 0.94, 0.90], [0.07, 0.07, 0.08]
    def put(mask_fn, col):
        def d(a, xx, yy, w, h):
            a[mask_fn(xx, yy, w, h)] = np.array(col)
        return d
    def both(*ds):
        def d(a, xx, yy, w, h):
            for f in ds: f(a, xx, yy, w, h)
        return d
    def ring(xx, yy, cx, cy, r0, r1):
        d = np.hypot(xx - cx, yy - cy); return (d < r1) & (d > r0)
    def diamond(xx, yy, cx, cy, r):
        return (np.abs(xx - cx) + np.abs(yy - cy)) < r
    def glyph(ch, col, cx, cy, size):
        def d(a, xx, yy, w, h):
            H_, W2 = a.shape[0], a.shape[1]
            im = Image.new('L', (W2, H_), 0); dr = ImageDraw.Draw(im)
            font = ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc', int(size * H_ / h))
            dr.text((cx * W2 / w, cy * H_ / h), ch, fill=255, font=font, anchor='mm')
            a[np.asarray(im) > 127] = np.array(col)
        return d
    cx, cy = 256, 160; R = 110
    # Ashikaga: two horizontal bars in a ring
    banner('ashikaga.png', W_, put(lambda xx, yy, w, h: ring(xx, yy, cx, cy, R * 0.8, R)
           | ((np.hypot(xx - cx, yy - cy) < R * 0.8) & ((np.abs(yy - (cy - R * 0.3)) < R * 0.13) | (np.abs(yy - (cy + R * 0.3)) < R * 0.13))), K_))
    # Hosokawa: kuyō -- a great star and eight round it
    def kuyo(xx, yy, w, h):
        m = np.hypot(xx - cx, yy - cy) < R * 0.34
        for k in range(8):
            a_ = k * np.pi / 4; m |= np.hypot(xx - cx - np.cos(a_) * R * 0.74, yy - cy - np.sin(a_) * R * 0.74) < R * 0.22
        return m
    banner('hosokawa.png', W_, put(kuyo, K_))
    # Ōuchi: the Ōuchi-bishi -- a flower lozenge: a lozenge outline holding a four-petalled flower
    def ouchi(xx, yy, w, h):
        m = diamond(xx, yy, cx, cy, R * 1.1) & ~diamond(xx, yy, cx, cy, R * 0.9)
        for dx, dy in ((0, -1), (1, 0), (0, 1), (-1, 0)):
            px, py = cx + dx * R * 0.36, cy + dy * R * 0.36
            m |= ((np.abs(xx - px) / (R * (0.2 if dx == 0 else 0.3)) + np.abs(yy - py) / (R * (0.3 if dx == 0 else 0.2))) < 1)
        m |= diamond(xx, yy, cx, cy, R * 0.12)
        return m
    banner('ouchi.png', W_, put(ouchi, K_))
    # Shimazu: a cross in a ring
    banner('shimazu.png', W_, put(lambda xx, yy, w, h: ring(xx, yy, cx, cy, R * 0.82, R)
           | ((np.hypot(xx - cx, yy - cy) < R * 0.82) & ((np.abs(xx - cx) < R * 0.13) | (np.abs(yy - cy) < R * 0.13))), K_))
    # Sō: four hollow lozenges set as a lozenge
    def yotsume(xx, yy, w, h):
        m = np.zeros(xx.shape, bool)
        for dx, dy in ((0, -1), (1, 0), (0, 1), (-1, 0)):
            m |= diamond(xx, yy, cx + dx * R * 0.5, cy + dy * R * 0.5, R * 0.42) & ~diamond(xx, yy, cx + dx * R * 0.5, cy + dy * R * 0.5, R * 0.22)
        return m
    banner('so.png', W_, put(yotsume, K_))
    # Matsura: three stars (one above, two below)
    banner('matsura.png', W_, put(lambda xx, yy, w, h: (np.hypot(xx - cx, yy - cy + R * 0.45) < R * 0.36)
           | (np.hypot(xx - cx + R * 0.5, yy - cy - R * 0.4) < R * 0.36) | (np.hypot(xx - cx - R * 0.5, yy - cy - R * 0.4) < R * 0.36), K_))
    # Hōjō: three scales -- three triangles stacked into a triangle
    def uroko(xx, yy, w, h):
        s_ = R * 1.0; top = cy - s_ * 0.8; bot = cy + s_ * 0.8; half = (bot - top) / 2
        m = np.zeros(xx.shape, bool)
        for (ax, ay) in ((cx, top), (cx - half / np.sqrt(3) * 1.0, top + half), (cx + half / np.sqrt(3) * 1.0, top + half)):
            m |= poly(xx, yy, [(ax, ay), (ax + half / np.sqrt(3), ay + half), (ax - half / np.sqrt(3), ay + half)])
        return m
    banner('hojo.png', W_, put(uroko, K_))
    # Ryukyu: hidari mitsudomoe, black on yellow
    def tomoe(xx, yy, w, h):
        dx, dy = xx - cx, yy - cy; r = np.hypot(dx, dy); th = np.arctan2(dy, dx)
        m = np.zeros(xx.shape, bool)
        for k in range(3):
            a0 = k * 2 * np.pi / 3
            hx, hy = cx + np.cos(a0) * R * 0.45, cy + np.sin(a0) * R * 0.45
            m |= np.hypot(xx - hx, yy - hy) < R * 0.27                                  # the head
            ph = (th - a0) % (2 * np.pi)                                               # the tail sweeps round, thinning
            f = ph / (2 * np.pi / 3 * 1.15)
            tail = (f < 1.0) & (np.abs(r - (R * 0.45 + f * R * 0.42)) < R * 0.27 * np.clip(1 - f, 0, None) ** 0.8)
            m |= tail & (r < R)
        return m
    banner('ryukyu.png', [0.93, 0.76, 0.18], put(tomoe, K_))
    # Ming: 明 in a white roundel on imperial yellow
    banner('ming.png', [0.93, 0.74, 0.12], both(put(lambda xx, yy, w, h: np.hypot(xx - 180, yy - cy) < 118, W_),
                                               glyph('明', [0.55, 0.06, 0.05], 180, cy, 170)))
    # Joseon: a command banner -- 令 in red on a white roundel, on blue
    banner('joseon.png', [0.14, 0.26, 0.52], both(put(lambda xx, yy, w, h: np.hypot(xx - cx, yy - cy) < 116, W_),
                                                  glyph('令', [0.70, 0.08, 0.06], cx, cy + 4, 170)))


def _P(cx, cy, s, pts, mirror=False):
    """Points given in units of s about (cx, cy) -> pixel points (mirrored left-right if asked)."""
    return [(cx + (-u if mirror else u) * s, cy + v * s) for u, v in pts]


def eagle(a, xx, yy, cx, cy, s, col, double=False, beak=None, crown=None, field=None):
    """A heraldic eagle displayed, wings raised: double-headed (Byzantine, Muscovy) or with one head turned to the hoist."""
    beak = col if beak is None else beak
    m = ell(xx, yy, cx, cy + 0.08 * s, 0.085 * s, 0.2 * s)
    wing = [(0.06, -0.04), (0.14, -0.16), (0.24, -0.33), (0.3, -0.43), (0.35, -0.36), (0.39, -0.2), (0.41, -0.04), (0.37, 0.03), (0.34, -0.01),
            (0.31, 0.06), (0.28, 0.0), (0.25, 0.09), (0.22, 0.03), (0.19, 0.11), (0.15, 0.05), (0.08, 0.1)]
    wings = poly(xx, yy, _P(cx, cy, s, wing)) | poly(xx, yy, _P(cx, cy, s, wing, True))
    m |= wings
    m |= poly(xx, yy, _P(cx, cy, s, [(-0.05, 0.24), (0.05, 0.24), (0.13, 0.41), (0.05, 0.37), (0.0, 0.44), (-0.05, 0.37), (-0.13, 0.41)]))
    talons = np.zeros_like(m)
    for mir in (False, True):
        m |= poly(xx, yy, _P(cx, cy, s, [(0.03, 0.2), (0.07, 0.19), (0.14, 0.31), (0.1, 0.33)], mir))
        talons |= poly(xx, yy, _P(cx, cy, s, [(0.09, 0.31), (0.19, 0.31), (0.2, 0.36), (0.16, 0.34), (0.14, 0.37), (0.12, 0.34), (0.09, 0.36)], mir))
    heads = [(0.15, False), (0.15, True)] if double else [(0.07, True)]
    bk = np.zeros_like(m); cr = np.zeros_like(m)
    for hx, mir in heads:
        m |= poly(xx, yy, _P(cx, cy, s, [(0.0, -0.06), (0.05, -0.1), (hx + 0.01, -0.25), (hx - 0.03, -0.3), (0.03, -0.17), (-0.01, -0.11)], mir))
        hxp = cx + (-hx if mir else hx) * s
        m |= ell(xx, yy, hxp, cy - 0.29 * s, 0.05 * s, 0.05 * s)
        bk |= poly(xx, yy, _P(cx, cy, s, [(hx + 0.035, -0.31), (hx + 0.1, -0.28), (hx + 0.035, -0.26)], mir))
        cr |= poly(xx, yy, _P(cx, cy, s, [(hx - 0.045, -0.335), (hx - 0.045, -0.4), (hx - 0.02, -0.365), (hx, -0.42), (hx + 0.02, -0.365),
                                         (hx + 0.045, -0.4), (hx + 0.045, -0.335)], mir))
    a[m] = col
    if field is not None:                                       # the feathers of the wings, drawn in the field's colour
        for mir in (False, True):
            sx, sy = cx + (-0.06 if mir else 0.06) * s, cy - 0.04 * s
            ang = np.arctan2(yy - sy, (xx - sx) * (-1 if mir else 1)); rad = np.hypot(xx - sx, yy - sy)
            a[wings & (np.abs(np.sin(ang * 9.0)) < 0.09) & (rad > 0.1 * s)] = field
    a[talons | bk] = beak
    if crown is not None:
        a[cr] = crown


def griffin(a, xx, yy, cx, cy, s, col, beak):
    """A griffin rampant facing the hoist: eagle's head, wing and fore-talons, a lion's hind quarters and tail."""
    P = lambda pts: poly(xx, yy, _P(cx, cy, s, pts))
    m = P([(-0.07, -0.18), (0.05, -0.21), (0.13, 0.0), (0.16, 0.2), (0.08, 0.29), (-0.02, 0.21), (-0.07, 0.0)])
    m |= P([(-0.07, -0.16), (-0.04, -0.27), (0.02, -0.2)])
    m |= ell(xx, yy, cx - 0.08 * s, cy - 0.29 * s, 0.065 * s, 0.06 * s)
    m |= P([(-0.04, -0.33), (0.03, -0.43), (0.0, -0.3)])                                     # the ear
    m |= P([(0.03, -0.15), (0.12, -0.31), (0.22, -0.44), (0.27, -0.37), (0.29, -0.21), (0.25, -0.06), (0.2, -0.11), (0.17, -0.03), (0.11, -0.09)])
    m |= P([(-0.04, -0.15), (-0.17, -0.17), (-0.21, -0.22), (-0.24, -0.15), (-0.18, -0.09), (-0.04, -0.04)])  # fore-legs
    m |= P([(-0.04, -0.02), (-0.18, 0.0), (-0.24, -0.04), (-0.26, 0.04), (-0.19, 0.09), (-0.04, 0.09)])
    m |= P([(0.04, 0.2), (-0.05, 0.33), (-0.13, 0.36), (-0.13, 0.41), (0.0, 0.4), (0.1, 0.26)])  # hind legs
    m |= P([(0.11, 0.22), (0.12, 0.38), (0.21, 0.41), (0.21, 0.36), (0.17, 0.34), (0.16, 0.2)])
    r = np.hypot(xx - (cx + 0.26 * s), yy - (cy + 0.12 * s))
    m |= (r > 0.09 * s) & (r < 0.125 * s) & ((xx > cx + 0.22 * s) | (yy > cy + 0.12 * s)) & (xx > cx + 0.14 * s)
    m |= ell(xx, yy, cx + 0.33 * s, cy + 0.01 * s, 0.035 * s, 0.05 * s)                      # the tail's tuft
    a[m] = col
    a[P([(-0.13, -0.31), (-0.21, -0.27), (-0.18, -0.24), (-0.13, -0.24)])] = beak
    for ux, vy in ((-0.25, -0.2), (-0.27, -0.13), (-0.27, -0.02), (-0.28, 0.05)):                 # claws
        a[P([(ux + 0.04, vy - 0.015), (ux - 0.02, vy), (ux + 0.04, vy + 0.015)])] = beak


def east_europe():
    """Stage 1.47: the Slavic lands, the Russian north, the Baltic orders and the Black Sea's north (see tools/data/east_europe_ports.py)."""
    w, h = 512, 320
    SCAR = np.array([0.70, 0.07, 0.10]); BLK = np.array([0.07, 0.06, 0.06]); GRN = np.array([0.15, 0.45, 0.2])
    # Muscovy: Ivan III's gold double-headed eagle on red (the eagle of his seal and of the Kremlin's walls; as a banner,
    # a reconstruction)
    a, xx, yy = canvas(w, h); a[:] = SCAR
    eagle(a, xx, yy, w * 0.5, h * 0.53, h * 0.95, GOLD, double=True, field=SCAR, crown=GOLD)
    save('muscovy.png', a, w, h)
    # Poland: the crowned white eagle on red, the kingdom's banner (the great banner of Krakow at Grunwald)
    a, xx, yy = canvas(w, h); a[:] = SCAR
    eagle(a, xx, yy, w * 0.5, h * 0.53, h * 0.95, WHITE, double=False, beak=GOLD, crown=GOLD, field=np.array([0.80, 0.78, 0.74]))
    save('poland.png', a, w, h)
    # Lithuania: the Columns of Gediminas, gold on red
    a, xx, yy = canvas(w, h); a[:] = SCAR
    cx, cy, s = w * 0.5, h * 0.55, h
    # a base line with a pillar rising from each end; a square on the middle of the base, half their height, and a third
    # stroke rising from the square's top
    col = box(xx, yy, cx - 0.26 * s, cy + 0.17 * s, cx + 0.26 * s, cy + 0.25 * s)
    col |= box(xx, yy, cx - 0.26 * s, cy - 0.3 * s, cx - 0.18 * s, cy + 0.25 * s)
    col |= box(xx, yy, cx + 0.18 * s, cy - 0.3 * s, cx + 0.26 * s, cy + 0.25 * s)
    col |= box(xx, yy, cx - 0.11 * s, cy - 0.06 * s, cx + 0.11 * s, cy + 0.2 * s)
    col |= box(xx, yy, cx - 0.04 * s, cy - 0.3 * s, cx + 0.04 * s, cy - 0.04 * s)
    a[col] = GOLD
    a[box(xx, yy, cx - 0.05 * s, cy + 0.0 * s, cx + 0.05 * s, cy + 0.11 * s)] = SCAR
    save('lithuania.png', a, w, h)
    # The Teutonic Order: the Grand Master's banner -- the black cross, a gold cross fleury on it, the eagle on a gold shield
    a, xx, yy = canvas(w, h)
    cx, cy = w * 0.5, h * 0.5
    a[(np.abs(xx - cx) < h * 0.1) | (np.abs(yy - cy) < h * 0.1)] = BLK
    gold = (np.abs(xx - cx) < h * 0.022) | (np.abs(yy - cy) < h * 0.022)
    gold &= (np.abs(xx - cx) < w * 0.44) & (np.abs(yy - cy) < h * 0.42)
    for ex, ey in ((cx - w * 0.44, cy), (cx + w * 0.44, cy), (cx, cy - h * 0.42), (cx, cy + h * 0.42)):
        gold |= ell(xx, yy, ex, ey, h * 0.05, h * 0.05)
    a[gold] = GOLD
    a[box(xx, yy, cx - h * 0.16, cy - h * 0.17, cx + h * 0.16, cy + h * 0.17)] = GOLD
    eagle(a, xx, yy, cx, cy + h * 0.02, h * 0.36, BLK, double=False)
    save('teutonic.png', a, w, h)
    # Livonia: the Order's plain banner, the black cross on white
    a, xx, yy = canvas(w, h)
    a[(np.abs(xx - w * 0.38) < h * 0.09) | (np.abs(yy - h / 2) < h * 0.09)] = BLK
    save('livonia.png', a, w, h)
    # Pomerania: the red griffin of the dukes on white
    a, xx, yy = canvas(w, h)
    griffin(a, xx, yy, w * 0.5, h * 0.52, h * 0.95, SCAR, GOLD)
    save('pomerania.png', a, w, h)
    # Hungary (and Croatia): the Arpads' bars of red and silver beside the silver double cross on its green hills
    a, xx, yy = canvas(w, h)
    left = xx < w / 2
    a[left & ((yy // (h / 8)).astype(int) % 2 == 0)] = SCAR
    a[~left] = SCAR
    cx = w * 0.75
    hills = ell(xx, yy, cx, h * 1.0, w * 0.06, h * 0.2) | ell(xx, yy, cx - w * 0.1, h * 1.05, w * 0.06, h * 0.18) | ell(xx, yy, cx + w * 0.1, h * 1.05, w * 0.06, h * 0.18)
    a[hills & ~left] = GRN
    dc = box(xx, yy, cx - h * 0.035, h * 0.1, cx + h * 0.035, h * 0.82)
    dc |= box(xx, yy, cx - h * 0.13, h * 0.24, cx + h * 0.13, h * 0.3) | box(xx, yy, cx - h * 0.18, h * 0.42, cx + h * 0.18, h * 0.48)
    a[dc] = WHITE
    save('hungary.png', a, w, h)
    # The Crimean Khanate: the Giray family's tamga (the 'comb'), gold on blue -- the sign of the khans' coins and seals;
    # the banner itself is a reconstruction
    a, xx, yy = canvas(w, h); a[:] = np.array([0.27, 0.55, 0.80])
    cx, cy, s = w * 0.5, h * 0.5, h
    t = box(xx, yy, cx - 0.2 * s, cy + 0.02 * s, cx + 0.2 * s, cy + 0.1 * s)                         # the cross-bar
    t |= box(xx, yy, cx - 0.04 * s, cy - 0.3 * s, cx + 0.04 * s, cy + 0.38 * s)                      # the stem (the middle tooth)
    for sx in (-1, 1):                                                                                  # the outer teeth, flaring
        t |= poly(xx, yy, _P(cx, cy, s, [(0.12, 0.1), (0.2, 0.1), (0.24, -0.22), (0.3, -0.3), (0.22, -0.3), (0.15, -0.2)], sx < 0))
    a[t] = GOLD
    save('crimea.png', a, w, h)


def nordic():
    """Stage 1.48: Sweden's three gold crowns on blue, two over one (the realm's banner of the 14th and 15th centuries)."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h); a[:] = np.array([0.12, 0.30, 0.62])
    for cx, cy in ((w * 0.34, h * 0.32), (w * 0.66, h * 0.32), (w * 0.5, h * 0.7)):
        s = h * 0.2
        c = box(xx, yy, cx - s * 0.62, cy + s * 0.08, cx + s * 0.62, cy + s * 0.36)                    # the band
        c |= poly(xx, yy, [(cx - s * 0.62, cy + s * 0.1), (cx - s * 0.72, cy - s * 0.42), (cx - s * 0.36, cy - s * 0.05), (cx, cy - s * 0.5),
                           (cx + s * 0.36, cy - s * 0.05), (cx + s * 0.72, cy - s * 0.42), (cx + s * 0.62, cy + s * 0.1)])
        for bx, by in ((-0.72, -0.48), (0.0, -0.57), (0.72, -0.48)):
            c |= ell(xx, yy, cx + bx * s, cy + by * s, s * 0.1, s * 0.1)
        a[c] = GOLD
        for bx in (-0.36, 0.0, 0.36):                                                                  # stones on the band
            a[ell(xx, yy, cx + bx * s, cy + s * 0.22, s * 0.07, s * 0.07)] = np.array([0.7, 0.1, 0.12])
    save('sweden.png', a, w, h)


def norway():
    """Stage 1.49: the realm's arms in banner form -- a gold lion rampant, crowned, holding St Olav's axe with a silver
    blade, on red (the kings of Norway's banner since Eirik Magnusson, c. 1280). He faces the hoist."""
    w, h = 512, 320
    a, xx, yy = canvas(w, h); a[:] = np.array([0.72, 0.08, 0.11])
    cx, cy, s = w * 0.52, h * 0.55, h * 0.95
    P = lambda pts: poly(xx, yy, _P(cx, cy, s, pts))
    m = P([(-0.08, -0.16), (0.05, -0.18), (0.12, 0.02), (0.14, 0.2), (0.06, 0.28), (-0.03, 0.2), (-0.07, 0.0)])   # the body
    mane = []
    for k in range(18):                                                                                            # the mane, in flames
        ang = math.pi * 2 * k / 18; rr = 0.135 if k % 2 == 0 else 0.095
        mane.append((-0.06 + rr * math.cos(ang), -0.24 + rr * 1.05 * math.sin(ang)))
    m |= P(mane)
    m |= ell(xx, yy, cx - 0.1 * s, cy - 0.26 * s, 0.065 * s, 0.06 * s)                                            # the face
    m |= P([(-0.15, -0.27), (-0.22, -0.24), (-0.2, -0.19), (-0.13, -0.19)])                                        # muzzle
    m |= P([(-0.05, -0.12), (-0.18, -0.15), (-0.23, -0.2), (-0.25, -0.13), (-0.18, -0.08), (-0.04, -0.03)])        # fore-legs
    m |= P([(-0.04, -0.01), (-0.2, 0.02), (-0.26, -0.02), (-0.27, 0.06), (-0.19, 0.1), (-0.04, 0.09)])
    m |= P([(0.03, 0.2), (-0.06, 0.33), (-0.14, 0.36), (-0.14, 0.41), (0.0, 0.4), (0.09, 0.26)])                   # hind legs
    m |= P([(0.1, 0.22), (0.12, 0.38), (0.21, 0.41), (0.21, 0.36), (0.16, 0.33), (0.15, 0.2)])
    tail = [(0.12, 0.2), (0.2, 0.12), (0.24, 0.0), (0.22, -0.1), (0.25, -0.2), (0.31, -0.26)]                      # tail, rising in an S
    for k in range(len(tail) - 1):
        for f in np.linspace(0, 1, 8):
            tx = tail[k][0] + (tail[k + 1][0] - tail[k][0]) * f; ty = tail[k][1] + (tail[k + 1][1] - tail[k][1]) * f
            m |= ell(xx, yy, cx + tx * s, cy + ty * s, 0.022 * s, 0.022 * s)
    m |= P([(0.29, -0.24), (0.36, -0.36), (0.35, -0.22), (0.4, -0.27), (0.34, -0.17)])                             # its tuft
    crown = P([(-0.13, -0.36), (-0.13, -0.43), (-0.1, -0.39), (-0.07, -0.45), (-0.04, -0.39), (-0.01, -0.43), (-0.01, -0.35)])
    a[m | crown] = GOLD
    a[ell(xx, yy, cx - 0.12 * s, cy - 0.27 * s, 0.015 * s, 0.015 * s)] = np.array([0.72, 0.08, 0.11])            # the eye
    # St Olav's axe, held upright in the fore-paws: a long gold haft and a silver bearded blade toward the hoist
    haft = poly(xx, yy, _P(cx, cy, s, [(-0.3, 0.32), (-0.27, 0.33), (-0.2, -0.42), (-0.23, -0.43)]))
    a[haft] = GOLD
    blade = poly(xx, yy, _P(cx, cy, s, [(-0.215, -0.4), (-0.33, -0.47), (-0.36, -0.36), (-0.33, -0.27), (-0.23, -0.3)]))
    a[blade] = np.array([0.88, 0.89, 0.9])
    save('norway.png', a, w, h)


def archipelago():
    """Stage 1.43: Bali's poleng check, Majapahit's eight-rayed sun (the Surya Majapahit; the field is ours), and
    placeholder banners for the other states of Java, Borneo, the Philippines and the Spice Islands."""
    def put(mask_fn, col):
        def d(a, xx, yy, w, h):
            a[mask_fn(xx, yy, w, h)] = np.array(col)
        return d
    def both(*ds):
        def d(a, xx, yy, w, h):
            for f in ds: f(a, xx, yy, w, h)
        return d
    W_, Y_, K_ = [0.96, 0.95, 0.91], [0.93, 0.74, 0.20], [0.08, 0.08, 0.08]
    def sun(xx, yy, w, h, cx, cy, r):              # an eight-rayed star: two overlapping squares and a disc
        u, v = (xx - cx) / r, (yy - cy) / r
        sq = (np.abs(u) < 0.62) & (np.abs(v) < 0.62)
        dm = (np.abs(u) + np.abs(v)) < 0.88
        return sq | dm | (u * u + v * v < 0.5)
    # Bali: the black-and-white poleng check of the temple cloths
    banner('bali.png', W_, put(lambda xx, yy, w, h: ((xx // (w / 8)).astype(int) + (yy // (h / 5)).astype(int)) % 2 == 0, K_))
    # Majapahit: the Surya Majapahit in gold on a dark crimson field
    banner('majapahit.png', [0.42, 0.06, 0.08], put(lambda xx, yy, w, h: sun(xx, yy, w, h, w * 0.5, h * 0.5, h * 0.36), Y_))
    banner('demak.png', [0.1, 0.36, 0.2], put(lambda xx, yy, w, h: poly(xx, yy, [(0, 0), (w * 0.34, h * 0.5), (0, h)]), Y_))
    banner('tuban.png', [0.14, 0.24, 0.5], put(lambda xx, yy, w, h: box(xx, yy, 0, h * 0.42, w, h * 0.5) | box(xx, yy, 0, h * 0.6, w, h * 0.68), W_))
    banner('gresik.png', W_, put(lambda xx, yy, w, h: ~box(xx, yy, w * 0.08, h * 0.12, w * 0.92, h * 0.88), [0.1, 0.4, 0.26]))
    banner('sunda.png', K_, put(lambda xx, yy, w, h: (np.abs(xx - w * 0.5) / (w * 0.22) + np.abs(yy - h * 0.5) / (h * 0.36)) < 1, Y_))
    banner('palembang.png', [0.5, 0.08, 0.08], put(lambda xx, yy, w, h: xx > w * 0.78, Y_))
    banner('brunei.png', Y_, put(lambda xx, yy, w, h: xx < w * 0.2, K_))
    banner('sulu.png', [0.12, 0.22, 0.5], put(lambda xx, yy, w, h: (np.abs(yy - h * (0.5 + 0.08 * np.sin(xx / w * 18))) < h * 0.04) & (xx > w * 0.15) & (xx < w * 0.85), W_))
    banner('cebu.png', [0.62, 0.12, 0.08], put(lambda xx, yy, w, h: (np.abs(np.hypot(xx - w * 0.5, yy - h * 0.5) - h * 0.26) < h * 0.04)
           | (np.hypot(xx - w * 0.5, yy - h * 0.5) < h * 0.1), W_))
    banner('butuan.png', [0.32, 0.16, 0.1], put(lambda xx, yy, w, h: ell(xx, yy, w * 0.5, h * 0.5, h * 0.24, h * 0.24), Y_))
    banner('ternate.png', Y_, put(lambda xx, yy, w, h: poly(xx, yy, [(0, 0), (w * 0.4, h * 0.5), (0, h)]), [0.55, 0.08, 0.08]))
    banner('tidore.png', [0.1, 0.36, 0.2], put(lambda xx, yy, w, h: box(xx, yy, w * 0.2, 0, w * 0.32, h), Y_))
    banner('banda.png', [0.42, 0.25, 0.12], put(lambda xx, yy, w, h: np.abs(np.hypot(xx - w * 0.5, yy - h * 0.5) - h * 0.24) < h * 0.07, [0.8, 0.12, 0.1]))
    banner('hitu.png', [0.14, 0.28, 0.48], put(lambda xx, yy, w, h: (np.abs(xx - w * 0.5) / (w * 0.14) + np.abs(yy - h * 0.5) / (h * 0.3)) < 1, W_))


royal_arms(); order_of_christ(); pennant(); castile(); aragon(); maghreb(); pirate()
england(); scotland(); burgundy(); france(); hanse(); denmark()
venice(); genoa(); florence(); papacy(); ragusa(); ottoman(); hospitallers(); mamluk(); hafsid()
africa()
india()
historical()
bay()
mainland()
archipelago()
east_asia()
def oceania():
    """Stage 1.50: STAND-INS. No people of the Pacific flew a flag; these banners are made up for the game from each
    people's own material culture -- tapa designs, feather colours, carving -- so their canoes can be told apart."""
    w, h = 512, 320
    TAPA = np.array([0.80, 0.66, 0.46]); BROWN = np.array([0.36, 0.18, 0.08]); BLACK = np.array([0.08, 0.06, 0.05])
    FRED = np.array([0.80, 0.10, 0.08]); YEL = np.array([0.98, 0.80, 0.15]); OCHRE = np.array([0.62, 0.18, 0.10])
    GREEN = np.array([0.22, 0.52, 0.36]); SAND = np.array([0.90, 0.84, 0.70])

    def stripes(a, xx, yy, col, y0, y1):
        a[box(xx, yy, 0, y0, w * 3, y1)] = col

    def tri_band(a, xx, yy, y, hgt, n, col, down=False):
        """A row of triangles across the banner (the commonest tapa border)."""
        for k in range(n):
            x0 = k * w / n; pts = [(x0, y + hgt), (x0 + w / n, y + hgt), (x0 + w / n / 2, y)] if not down else [(x0, y), (x0 + w / n, y), (x0 + w / n / 2, y + hgt)]
            a[poly(xx, yy, pts)] = col

    # Tonga: ngatu tapa -- brown panels on bark-cloth, a border of triangles, the Tu'i Tonga's red
    a, xx, yy = canvas(w, h); a[:] = TAPA
    stripes(a, xx, yy, BROWN, 0, 34); stripes(a, xx, yy, BROWN, h - 34, h)
    tri_band(a, xx, yy, 34, 30, 12, BROWN, down=True); tri_band(a, xx, yy, h - 64, 30, 12, BROWN)
    a[box(xx, yy, 0, 120, w, 200)] = FRED
    for k in range(6): a[poly(xx, yy, [(40 + k * 80, 160), (80 + k * 80, 125), (120 + k * 80, 160), (80 + k * 80, 195)])] = TAPA
    save('tonga.png', a, w, h)
    # Fiji: masi -- black stencilled lattice on white bark-cloth, a red parrot-feather band at the hoist
    a, xx, yy = canvas(w, h); a[:] = SAND
    for k in range(-6, 14):
        a[np.abs((xx - yy) - k * 48) < 4] = BLACK; a[np.abs((xx + yy) - k * 48) < 4] = BLACK
    a[box(xx, yy, 0, 0, 110, h)] = FRED; a[box(xx, yy, 110, 0, 122, h)] = BLACK
    save('fiji.png', a, w, h)
    # Samoa: siapo -- brown on tan, a band of leaf shapes, the fine mat's red feather fringe below
    a, xx, yy = canvas(w, h); a[:] = TAPA
    stripes(a, xx, yy, BROWN, 60, 70); stripes(a, xx, yy, BROWN, 250, 260)
    for k in range(8):
        cx = 32 + k * 64; a[ell(xx, yy, cx, 160, 26, 60)] = BROWN; a[(np.abs(xx - cx) < 3) & (np.abs(yy - 160) < 56)] = TAPA
    a[box(xx, yy, 0, h - 30, w, h)] = FRED
    save('samoa.png', a, w, h)
    # the Society Islands: the red feather girdle (maro 'ura) of the high chiefs and 'Oro, on yellow
    a, xx, yy = canvas(w, h); a[:] = YEL
    a[box(xx, yy, 0, 100, w, 220)] = FRED
    for k in range(16): a[ell(xx, yy, 16 + k * 32, 220, 14, 22)] = FRED
    save('society_islands.png', a, w, h)
    # Hawai'i: the feather cloak's red and yellow, crescents of the 'ahu 'ula
    def cloak(name, field, fig):
        a, xx, yy = canvas(w, h); a[:] = field
        r = np.hypot(xx - w / 2, yy + 140)
        for k, rr in enumerate((300, 380)):
            a[np.abs(r - rr) < 24] = fig
        a[ell(xx, yy, w / 2, h * 0.55, 46, 46)] = fig
        save(name, a, w, h)
    cloak('hawaii.png', FRED, YEL); cloak('maui.png', YEL, FRED)
    a, xx, yy = canvas(w, h); a[:] = FRED                     # O'ahu: red and yellow halved, black edging
    a[box(xx, yy, 0, 0, w, h / 2)] = YEL; stripes(a, xx, yy, BLACK, h / 2 - 8, h / 2 + 8)
    save('oahu.png', a, w, h)
    # the Maori: kowhaiwhai -- the rafter patterns' white koru on red ochre and black
    a, xx, yy = canvas(w, h); a[:] = OCHRE
    a[box(xx, yy, 0, 0, w, 90)] = BLACK; a[box(xx, yy, 0, h - 90, w, h)] = BLACK
    for k in range(5):
        cx = 52 + k * 102
        for (cy, sg) in ((90, 1), (h - 90, -1)):
            a[ell(xx, yy, cx, cy, 40, 40) & ~ell(xx, yy, cx, cy, 28, 28)] = SAND
            a[ell(xx, yy, cx + 6, cy + sg * 6, 12, 12)] = SAND
    save('maori.png', a, w, h)
    # Pohnpei and Kosrae: basalt black and coral white, the Saudeleur's walls in courses
    a, xx, yy = canvas(w, h); a[:] = SAND
    for k in range(5):
        y0 = 40 + k * 52
        for j in range(9): a[box(xx, yy, j * 60 + (k % 2) * 30, y0, j * 60 + (k % 2) * 30 + 50, y0 + 36)] = BLACK
    save('pohnpei.png', a, w, h)
    a, xx, yy = canvas(w, h); a[:] = BLACK
    a[box(xx, yy, 0, 120, w, 200)] = SAND; a[ell(xx, yy, w / 2, h / 2, 60, 60)] = GREEN
    save('kosrae.png', a, w, h)
    # the Chamorros: the latte stone, white on the sea's blue
    a, xx, yy = canvas(w, h); a[:] = np.array([0.10, 0.42, 0.58])
    for cx in (w * 0.33, w * 0.67):
        a[box(xx, yy, cx - 18, 140, cx + 18, 270)] = SAND
        a[ell(xx, yy, cx, 140, 60, 40) & (yy < 140)] = SAND
    save('chamorro.png', a, w, h)
    # the Motu: the lakatoi's crab-claw sails in red on white, the hiri's sign
    a, xx, yy = canvas(w, h); a[:] = SAND
    for cx in (w * 0.36, w * 0.64):
        a[poly(xx, yy, [(cx, 280), (cx - 110, 60), (cx - 40, 120), (cx + 20, 50)])] = FRED
    a[box(xx, yy, 0, 285, w, h)] = BROWN
    save('motu.png', a, w, h)


def melanesia_ainu():
    """Stage 1.51: STAND-INS for Melanesia and the Ainu (none of them flew flags), from their own art; and the Kakizaki's
    real crest, the Takeda split diamond (wari-bishi) in a ring, later the arms of the Matsumae."""
    w, h = 512, 320
    BLACK = np.array([0.08, 0.06, 0.05]); RED = np.array([0.72, 0.12, 0.08]); CREAM = np.array([0.92, 0.88, 0.78])
    OCHRE = np.array([0.80, 0.58, 0.22]); INDIGO = np.array([0.12, 0.16, 0.32]); GREEN = np.array([0.25, 0.50, 0.30])
    # Kiriwina: the kula canoe's splashboard (lagim) -- red, black and white scrolls
    a, xx, yy = canvas(w, h); a[:] = CREAM
    for cx, s in ((150, 1), (362, -1)):
        for r, col in ((110, RED), (82, CREAM), (60, BLACK), (36, CREAM), (18, RED)):
            a[ell(xx, yy, cx, h / 2, r, r * 0.9)] = col
    a[box(xx, yy, 0, 0, w, 26)] = BLACK; a[box(xx, yy, 0, h - 26, w, h)] = BLACK
    save('kiriwina.png', a, w, h)
    # Dobu: the volcano over the island, black on red
    a, xx, yy = canvas(w, h); a[:] = RED
    a[poly(xx, yy, [(90, 270), (230, 90), (282, 90), (422, 270)])] = BLACK
    a[box(xx, yy, 0, 270, w, h)] = CREAM
    save('dobu.png', a, w, h)
    # New Georgia: the tomoko's black hull inlaid with shell chevrons
    a, xx, yy = canvas(w, h); a[:] = BLACK
    for k in range(9):
        x = 30 + k * 56
        a[poly(xx, yy, [(x, 120), (x + 24, 160), (x, 200), (x + 12, 200), (x + 36, 160), (x + 12, 120)])] = CREAM
    a[box(xx, yy, 0, 60, w, 70)] = RED; a[box(xx, yy, 0, 250, w, 260)] = RED
    save('new_georgia.png', a, w, h)
    # Malaita: strings of shell money -- red, white and black discs in rows
    a, xx, yy = canvas(w, h); a[:] = OCHRE
    for j, col in enumerate((RED, CREAM, BLACK, RED, CREAM)):
        y = 40 + j * 60
        for k in range(26):
            a[ell(xx, yy, 10 + k * 19.6, y, 9, 14)] = col
    save('malaita.png', a, w, h)
    # Efate: the green of the kava gardens, a band of woven mat
    a, xx, yy = canvas(w, h); a[:] = GREEN
    a[box(xx, yy, 0, 110, w, 210)] = OCHRE
    for k in range(-8, 30):
        a[(np.abs((xx - yy * 0.6) - k * 24) < 5) & (yy > 110) & (yy < 210)] = np.array([0.6, 0.42, 0.16])
    save('efate.png', a, w, h)
    # the Kanak: the great house's carved roof spire (fleche faitiere), black on ochre
    a, xx, yy = canvas(w, h); a[:] = OCHRE
    a[box(xx, yy, w / 2 - 10, 40, w / 2 + 10, 290)] = BLACK
    a[ell(xx, yy, w / 2, 150, 46, 40)] = BLACK
    a[ell(xx, yy, w / 2, 150, 22, 18)] = OCHRE
    for y in (60, 90, 230, 260): a[box(xx, yy, w / 2 - 60, y, w / 2 + 60, y + 10)] = BLACK
    save('kanak.png', a, w, h)
    # the Ainu: the embroidery of an attush robe -- indigo, a band of morew spirals and aiushi thorns in cream and red
    a, xx, yy = canvas(w, h); a[:] = INDIGO
    a[box(xx, yy, 0, 100, w, 220)] = CREAM
    for k in range(5):
        cx = 52 + k * 102
        a[ell(xx, yy, cx, 160, 40, 40) & ~ell(xx, yy, cx, 160, 30, 30)] = INDIGO
        a[ell(xx, yy, cx + 8, 160, 14, 14) & ~ell(xx, yy, cx + 8, 160, 6, 6)] = RED
    for x in range(0, w, 32):
        a[poly(xx, yy, [(x, 100), (x + 16, 84), (x + 32, 100)])] = CREAM
        a[poly(xx, yy, [(x, 220), (x + 16, 236), (x + 32, 220)])] = CREAM
    save('ainu.png', a, w, h)
    # the Kakizaki: a ring round the Takeda split diamond, black on white
    a, xx, yy = canvas(w, h); a[:] = WHITE
    cx, cy = w / 2, h / 2
    a[ell(xx, yy, cx, cy, 120, 120) & ~ell(xx, yy, cx, cy, 104, 104)] = BLACK
    g = 7
    for sx in (-1, 1):
        for sy in (-1, 1):
            ox, oy = cx + sx * (34 + g), cy + sy * (28 + g)
            a[poly(xx, yy, [(ox - 40, oy), (ox, oy - 30), (ox + 40, oy), (ox, oy + 30)])] = BLACK
    save('kakizaki.png', a, w, h)


def east_pacific():
    """Stage 1.52: STAND-INS for eastern Polynesia and the Americas' Pacific coast -- none of these peoples flew flags
    (the Inca 'rainbow flag' is modern) -- from each one's own art."""
    w, h = 512, 320
    BLACK = np.array([0.08, 0.06, 0.05]); RED = np.array([0.72, 0.12, 0.08]); CREAM = np.array([0.92, 0.88, 0.78])
    OCHRE = np.array([0.80, 0.58, 0.22]); GOLDC = np.array([0.95, 0.75, 0.2]); SEA = np.array([0.10, 0.42, 0.58])
    TURQ = np.array([0.20, 0.65, 0.62]); GREEN = np.array([0.15, 0.48, 0.30]); NAVY = np.array([0.08, 0.14, 0.30])
    # Rarotonga: a staff god's notched outline, black on red-brown tapa
    a, xx, yy = canvas(w, h); a[:] = np.array([0.62, 0.32, 0.18])
    a[box(xx, yy, w / 2 - 14, 30, w / 2 + 14, 290)] = BLACK
    for k in range(6): a[box(xx, yy, w / 2 - 40, 50 + k * 40, w / 2 + 40, 62 + k * 40)] = BLACK
    a[ell(xx, yy, w / 2, 40, 34, 26)] = BLACK
    save('rarotonga.png', a, w, h)
    # the Marquesas: tattoo bands, black on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    for y0 in (40, 140, 240):
        a[box(xx, yy, 0, y0, w, y0 + 40)] = BLACK
        for k in range(16):
            x = k * 32
            a[poly(xx, yy, [(x, y0 + 40), (x + 16, y0 + 58), (x + 32, y0 + 40)])] = BLACK
    save('marquesas.png', a, w, h)
    # the Tuamotu: an atoll's white ring round its lagoon
    a, xx, yy = canvas(w, h); a[:] = NAVY
    a[ell(xx, yy, w / 2, h / 2, 140, 100) & ~ell(xx, yy, w / 2, h / 2, 110, 74)] = CREAM
    a[ell(xx, yy, w / 2, h / 2, 110, 74)] = TURQ
    save('tuamotu.png', a, w, h)
    # Mangareva: the pearl shell, white disc and gold lip on blue
    a, xx, yy = canvas(w, h); a[:] = SEA
    a[ell(xx, yy, w / 2, h / 2, 100, 100)] = GOLDC
    a[ell(xx, yy, w / 2, h / 2, 86, 86)] = CREAM
    save('mangareva.png', a, w, h)
    # Rapa Nui: a moai on its ahu, black on ochre
    a, xx, yy = canvas(w, h); a[:] = OCHRE
    a[box(xx, yy, 120, 260, 392, 290)] = BLACK
    a[poly(xx, yy, [(216, 260), (206, 120), (222, 70), (290, 70), (306, 120), (296, 260)])] = BLACK
    a[box(xx, yy, 214, 62, 298, 80)] = RED
    save('rapa_nui.png', a, w, h)
    # the Haida: formline ovoids, red and black on white
    a, xx, yy = canvas(w, h); a[:] = CREAM
    for cx, col in ((150, BLACK), (362, BLACK)):
        a[ell(xx, yy, cx, h / 2, 100, 70)] = col
        a[ell(xx, yy, cx, h / 2, 70, 44)] = CREAM
        a[ell(xx, yy, cx, h / 2, 46, 26)] = RED
    save('haida.png', a, w, h)
    # the Makah: a whale's flukes, white on the sea
    a, xx, yy = canvas(w, h); a[:] = SEA
    a[poly(xx, yy, [(w / 2, 250), (w / 2 - 10, 160), (w / 2 - 120, 90), (w / 2 - 20, 120), (w / 2, 140),
                    (w / 2 + 20, 120), (w / 2 + 120, 90), (w / 2 + 10, 160)])] = CREAM
    save('makah.png', a, w, h)
    # the Chumash: a sun from the painted caves, red and black rings on white
    a, xx, yy = canvas(w, h); a[:] = CREAM
    for r, col in ((110, RED), (90, CREAM), (70, BLACK), (52, CREAM), (36, RED)):
        a[ell(xx, yy, w / 2, h / 2, r, r)] = col
    for k in range(12):
        ang = k * math.pi / 6
        a[ell(xx, yy, w / 2 + math.cos(ang) * 135, h / 2 + math.sin(ang) * 135, 9, 9)] = BLACK
    save('chumash.png', a, w, h)
    # the Zapotec: the step-fret of Mitla's walls, white on red
    a, xx, yy = canvas(w, h); a[:] = RED
    for k in range(8):
        x = k * 64
        a[box(xx, yy, x + 8, 120, x + 20, 200)] = CREAM
        a[box(xx, yy, x + 8, 120, x + 52, 132)] = CREAM
        a[box(xx, yy, x + 40, 132, x + 52, 176)] = CREAM
        a[box(xx, yy, x + 28, 164, x + 52, 176)] = CREAM
    save('zapotec.png', a, w, h)
    # the Aztecs: a feather standard's quetzal green round a turquoise and gold disc
    a, xx, yy = canvas(w, h); a[:] = GREEN
    a[ell(xx, yy, w / 2, h / 2, 96, 96)] = GOLDC
    a[ell(xx, yy, w / 2, h / 2, 74, 74)] = TURQ
    a[ell(xx, yy, w / 2, h / 2, 30, 30)] = GOLDC
    for k in range(10):
        ang = k * math.pi / 5
        a[ell(xx, yy, w / 2 + math.cos(ang) * 52, h / 2 + math.sin(ang) * 52, 8, 8)] = CREAM
    save('aztec.png', a, w, h)
    # the Cueva: a hammered gold plaque, gold on red
    a, xx, yy = canvas(w, h); a[:] = RED
    a[ell(xx, yy, w / 2, h / 2, 90, 90)] = GOLDC
    for r in (70, 46, 22):
        a[ell(xx, yy, w / 2, h / 2, r, r) & ~ell(xx, yy, w / 2, h / 2, r - 8, r - 8)] = RED
    for x in (60, w - 60):
        a[poly(xx, yy, [(x, 60), (x + 26, h / 2), (x, h - 60), (x - 26, h / 2)])] = GOLDC
    save('cueva.png', a, w, h)
    # the Manteno: the spondylus shell, red on white
    a, xx, yy = canvas(w, h); a[:] = CREAM
    a[ell(xx, yy, w / 2, h / 2 + 10, 90, 80)] = RED
    for k in range(9):
        ang = math.pi * (0.1 + 0.8 * k / 8)
        a[poly(xx, yy, [(w / 2 + math.cos(ang) * 70, h / 2 + 10 - math.sin(ang) * 62), (w / 2 + math.cos(ang) * 120, h / 2 + 10 - math.sin(ang) * 110),
                        (w / 2 + math.cos(ang + 0.08) * 80, h / 2 + 10 - math.sin(ang + 0.08) * 70)])] = RED
    a[box(xx, yy, w / 2 - 50, h / 2 + 80, w / 2 + 50, h / 2 + 92)] = RED
    save('manteno.png', a, w, h)
    # the Inca: the Sapa Inca's red fringe (mascaypacha) under a gold sun
    a, xx, yy = canvas(w, h); a[:] = CREAM
    a[ell(xx, yy, w / 2, 120, 60, 60)] = GOLDC
    for k in range(16):
        ang = k * math.pi / 8
        a[ell(xx, yy, w / 2 + math.cos(ang) * 80, 120 + math.sin(ang) * 80, 10, 10)] = GOLDC
    for k in range(13):
        x = w / 2 - 120 + k * 20
        a[box(xx, yy, x, 220, x + 12, 290)] = RED
    a[box(xx, yy, w / 2 - 130, 210, w / 2 + 130, 222)] = BLACK
    save('inca.png', a, w, h)



def caribbean():
    """Stage 1.53: STAND-INS for the Taino chiefdoms, the Lucayans and the Kalinago (none flew flags), from their own
    art: the three-pointed stone zemi, petroglyph spirals, the cacique's duho seat, the conch, the Kalinago's red
    roucou body paint. Santo Domingo flies Castile's own colours."""
    w, h = 512, 320
    BLACK = np.array([0.08, 0.06, 0.05]); RED = np.array([0.72, 0.18, 0.08]); CREAM = np.array([0.92, 0.88, 0.78])
    YEL = np.array([0.92, 0.72, 0.22]); GREEN = np.array([0.20, 0.50, 0.30]); SEA = np.array([0.12, 0.45, 0.65])

    def spiral(a, xx, yy, cx, cy, r, col, turns=2.5, wdt=7):
        for k in range(260):
            t = k / 260.0
            ang = t * turns * 2 * math.pi
            rr = r * t
            a[ell(xx, yy, cx + math.cos(ang) * rr, cy + math.sin(ang) * rr, wdt, wdt)] = col

    # Xaragua: the three-pointed zemi stone, black on annatto red
    a, xx, yy = canvas(w, h); a[:] = RED
    a[ell(xx, yy, 256, 215, 140, 40)] = BLACK
    a[poly(xx, yy, [(206, 205), (256, 78), (306, 205)])] = BLACK
    a[ell(xx, yy, 124, 196, 34, 30)] = BLACK; a[ell(xx, yy, 388, 200, 28, 26)] = BLACK
    a[ell(xx, yy, 114, 190, 9, 7)] = CREAM; a[ell(xx, yy, 134, 192, 9, 7)] = CREAM
    a[box(xx, yy, 110, 208, 140, 212)] = CREAM
    save('xaragua.png', a, w, h)
    # Higuey: a petroglyph sun spiral, red on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    spiral(a, xx, yy, w / 2, h / 2, 110, RED)
    save('higuey.png', a, w, h)
    # Boriken: zigzag bands of the island's pottery, black on yellow
    a, xx, yy = canvas(w, h); a[:] = YEL
    for y0 in (70, 170):
        for k in range(16):
            x = k * 32
            a[poly(xx, yy, [(x, y0 + 60), (x + 16, y0), (x + 32, y0 + 60), (x + 24, y0 + 60), (x + 16, y0 + 24), (x + 8, y0 + 60)])] = BLACK
    save('boriken.png', a, w, h)
    # Cuba: twin spirals, white on black
    a, xx, yy = canvas(w, h); a[:] = BLACK
    spiral(a, xx, yy, 160, h / 2, 90, CREAM); spiral(a, xx, yy, 352, h / 2, 90, CREAM)
    save('cuba_taino.png', a, w, h)
    # Jamaica: the cacique's duho seat, black on green
    a, xx, yy = canvas(w, h); a[:] = GREEN
    a[poly(xx, yy, [(150, 200), (360, 120), (380, 140), (176, 222)])] = BLACK
    a[box(xx, yy, 170, 210, 190, 260)] = BLACK; a[box(xx, yy, 320, 160, 340, 260)] = BLACK
    a[ell(xx, yy, 140, 190, 26, 22)] = BLACK
    save('jamaica_taino.png', a, w, h)
    # the Lucayans: a conch, white on the sea
    a, xx, yy = canvas(w, h); a[:] = SEA
    spiral(a, xx, yy, w / 2, h / 2, 100, CREAM, 2.2, 14)
    for k in range(7):
        ang = -0.4 + k * 0.45
        a[poly(xx, yy, [(w / 2 + math.cos(ang) * 95, h / 2 + math.sin(ang) * 95), (w / 2 + math.cos(ang + 0.12) * 130, h / 2 + math.sin(ang + 0.12) * 130),
                        (w / 2 + math.cos(ang + 0.22) * 98, h / 2 + math.sin(ang + 0.22) * 98)])] = CREAM
    save('lucayans.png', a, w, h)
    # the Kalinago: roucou red with black zigzags of body paint
    a, xx, yy = canvas(w, h); a[:] = RED
    for y0 in (40, 140, 240):
        for k in range(10):
            x = k * 52
            a[poly(xx, yy, [(x, y0 + 30), (x + 26, y0), (x + 52, y0 + 30), (x + 52, y0 + 44), (x + 26, y0 + 14), (x, y0 + 44)])] = BLACK
    save('kalinago.png', a, w, h)

def gulf():
    """Stage 1.56: STAND-INS for the Maya provinces of Yucatan, the Chontal, the peoples of the Gulf coast, the Calusa
    and Tocobaga of Florida, the Pech and the Guaymi of Veragua (none flew flags), from their own art: the Maya sun
    glyph (kin) and Ix Chel's moon, the step-fret, the cacao pod, jaguar spots, quetzal plumes, the feathered serpent,
    El Tajin's niches, the Huastec wind jewel, the whelk, the hand-and-eye of the Gulf's mound builders, Veragua's
    gold discs. Tochpan flies the Aztecs' own stand-in."""
    w, h = 512, 320
    BLACK = np.array([0.08, 0.06, 0.05]); RED = np.array([0.70, 0.16, 0.10]); CREAM = np.array([0.93, 0.89, 0.78])
    MAYA = np.array([0.18, 0.55, 0.62]); OCHRE = np.array([0.80, 0.56, 0.20]); GREEN = np.array([0.12, 0.45, 0.28])
    GOLD = np.array([0.88, 0.68, 0.18]); BROWN = np.array([0.42, 0.22, 0.10]); SEA = np.array([0.10, 0.38, 0.52])
    cx, cy = w / 2, h / 2
    # Ecab: the kin (sun) glyph, four petals round a centre, black on Maya blue
    a, xx, yy = canvas(w, h); a[:] = MAYA
    for dx, dy in ((0, -1), (1, 0), (0, 1), (-1, 0)):
        a[ell(xx, yy, cx + dx * 62, cy + dy * 62, 46 if dx else 40, 40 if dx else 46)] = BLACK
    a[ell(xx, yy, cx, cy, 44, 44)] = CREAM; a[ell(xx, yy, cx, cy, 18, 18)] = BLACK
    save('ecab.png', a, w, h)
    # Cozumel: Ix Chel's crescent moon, white on Maya blue
    a, xx, yy = canvas(w, h); a[:] = MAYA
    a[ell(xx, yy, cx, cy, 100, 100) & ~ell(xx, yy, cx + 44, cy - 20, 92, 92)] = CREAM
    save('cozumel.png', a, w, h)
    # Chetumal: the cacao pod, brown on yellow
    a, xx, yy = canvas(w, h); a[:] = GOLD
    a[ell(xx, yy, cx, cy, 70, 120)] = BROWN
    for k in (-36, 0, 36):
        a[box(xx, yy, cx + k - 3, cy - 100, cx + k + 3, cy + 100) & ell(xx, yy, cx, cy, 66, 116)] = BLACK
    a[box(xx, yy, cx - 6, cy - 150, cx + 6, cy - 112)] = GREEN
    save('chetumal.png', a, w, h)
    # Champoton (the Couoh): jaguar spots, black rosettes on ochre
    a, xx, yy = canvas(w, h); a[:] = OCHRE
    for j in range(3):
        for i in range(5):
            x = 60 + i * 98 + (49 if j % 2 else 0); y = 60 + j * 100
            a[ell(xx, yy, x, y, 30, 26) & ~ell(xx, yy, x, y, 16, 13)] = BLACK
            a[ell(xx, yy, x, y, 6, 6)] = BLACK
    save('champoton.png', a, w, h)
    # Campeche: the step-fret, red on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    for k in range(4):
        x = 20 + k * 124
        a[box(xx, yy, x, 210, x + 110, 240)] = RED; a[box(xx, yy, x, 80, x + 28, 240)] = RED
        a[box(xx, yy, x, 80, x + 80, 108)] = RED; a[box(xx, yy, x + 52, 80, x + 80, 170)] = RED
        a[box(xx, yy, x + 52, 142, x + 110, 170)] = RED
    save('campeche.png', a, w, h)
    # the Chontal: the traders' quetzal plumes, green on red
    a, xx, yy = canvas(w, h); a[:] = RED
    for k in range(7):
        ang = math.radians(-60 + k * 20)
        bx, by = cx, h - 40
        tx, ty = bx + math.sin(ang) * 220, by - math.cos(ang) * 220
        a[poly(xx, yy, [(bx - 6, by), (tx - 14, ty), (tx, ty - 26), (tx + 14, ty), (bx + 6, by)])] = GREEN
    a[ell(xx, yy, cx, h - 40, 34, 22)] = GOLD
    save('chontal.png', a, w, h)
    # Coatzacualco: the feathered serpent, a wavy black body on yellow
    a, xx, yy = canvas(w, h); a[:] = GOLD
    for k in range(200):
        t = k / 200.0; x = 50 + t * 400; y = cy + math.sin(t * 3 * math.pi) * 70
        a[ell(xx, yy, x, y, 22, 22)] = BLACK
    a[ell(xx, yy, 466, cy, 36, 30)] = BLACK; a[ell(xx, yy, 474, cy - 8, 7, 7)] = CREAM
    save('coatzacualco.png', a, w, h)
    # the Totonac: El Tajin's niched pyramid, white on red
    a, xx, yy = canvas(w, h); a[:] = RED
    for k in range(4):
        y0 = 250 - k * 50; half = 190 - k * 40
        a[box(xx, yy, cx - half, y0 - 44, cx + half, y0)] = CREAM
        for n in range(-half + 20, half - 20, 36):
            a[box(xx, yy, cx + n, y0 - 34, cx + n + 18, y0 - 10)] = RED
    save('totonac.png', a, w, h)
    # the Huastec: the wind jewel, a cut conch with curved blades, white on black
    a, xx, yy = canvas(w, h); a[:] = BLACK
    a[ell(xx, yy, cx, cy, 64, 64)] = CREAM; a[ell(xx, yy, cx, cy, 30, 30)] = BLACK
    for k in range(5):
        ang = k * 2 * math.pi / 5
        p0 = (cx + math.cos(ang) * 60, cy + math.sin(ang) * 60)
        p1 = (cx + math.cos(ang + 0.5) * 130, cy + math.sin(ang + 0.5) * 130)
        p2 = (cx + math.cos(ang + 0.9) * 66, cy + math.sin(ang + 0.9) * 66)
        a[poly(xx, yy, [p0, p1, p2])] = CREAM
    save('huastec.png', a, w, h)
    # the Calusa: the whelk, white on the sea
    a, xx, yy = canvas(w, h); a[:] = SEA
    a[ell(xx, yy, cx - 20, cy, 120, 70)] = CREAM
    a[poly(xx, yy, [(cx + 80, cy - 30), (cx + 190, cy), (cx + 80, cy + 30)])] = CREAM
    for k in range(4):
        a[ell(xx, yy, cx - 100 + k * 40, cy, 6, 50)] = SEA
    save('calusa.png', a, w, h)
    # Tocobaga: the hand and eye of the Gulf's mound builders, black on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    a[box(xx, yy, cx - 70, cy - 20, cx + 70, cy + 120)] = BLACK
    for k in range(4):
        a[box(xx, yy, cx - 70 + k * 37, cy - 120, cx - 44 + k * 37, cy - 10)] = BLACK
    a[poly(xx, yy, [(cx + 70, cy + 40), (cx + 130, cy - 40), (cx + 150, cy - 20), (cx + 70, cy + 80)])] = BLACK
    a[ell(xx, yy, cx, cy + 50, 40, 22)] = CREAM; a[ell(xx, yy, cx, cy + 50, 14, 14)] = BLACK
    save('tocobaga.png', a, w, h)
    # the Pech: a band of white diamonds on red, green borders
    a, xx, yy = canvas(w, h); a[:] = RED
    a[box(xx, yy, 0, 0, w, 50)] = GREEN; a[box(xx, yy, 0, h - 50, w, h)] = GREEN
    for k in range(6):
        x = 43 + k * 85
        a[poly(xx, yy, [(x, cy - 50), (x + 34, cy), (x, cy + 50), (x - 34, cy)])] = CREAM
    save('pech.png', a, w, h)
    # Veragua: a beaten gold disc, on the forest's green
    a, xx, yy = canvas(w, h); a[:] = GREEN
    a[ell(xx, yy, cx, cy, 110, 110)] = GOLD
    for r in (90, 60, 30):
        a[ell(xx, yy, cx, cy, r, r) & ~ell(xx, yy, cx, cy, r - 6, r - 6)] = BROWN
    save('veragua.png', a, w, h)


def south_atlantic():
    """Stage 1.57: STAND-INS for the Tupi peoples of Brazil, the Arua of Marajo and the peoples of Tierra Firme (none flew
    flags), from their own art: genipapo body paint, the feather crown, the Tupinamba's sacred maraca rattle, the
    Guarani's maize, Marajoara pottery's painted meanders, Margarita's pearls, Trinidad's hummingbird, the Caquetio's
    sun, the Anu's houses on piles, the Tairona's gold bat-man pectoral and the Sinu's filigree ear ornament. The Azores
    and St Helena fly Portugal's own."""
    w, h = 512, 320
    BLACK = np.array([0.08, 0.06, 0.05]); RED = np.array([0.78, 0.20, 0.08]); CREAM = np.array([0.93, 0.89, 0.78])
    YEL = np.array([0.92, 0.74, 0.18]); GREEN = np.array([0.14, 0.46, 0.24]); BLUE = np.array([0.16, 0.42, 0.66])
    SKY = np.array([0.55, 0.75, 0.88]); BROWN = np.array([0.45, 0.28, 0.14]); GOLD = np.array([0.88, 0.68, 0.18])
    ORANGE = np.array([0.88, 0.46, 0.14]); DARKG = np.array([0.08, 0.25, 0.16])
    cx, cy = w / 2, h / 2
    # the Potiguara: genipapo lattice on urucum red
    a, xx, yy = canvas(w, h); a[:] = RED
    for k in range(-6, 14):
        x0 = k * 48
        a[poly(xx, yy, [(x0, 0), (x0 + 10, 0), (x0 + 10 + h * 0.6, h), (x0 + h * 0.6, h)])] = BLACK
        a[poly(xx, yy, [(x0 + h * 0.6, 0), (x0 + 10 + h * 0.6, 0), (x0 + 10, h), (x0, h)])] = BLACK
    save('potiguara.png', a, w, h)
    # the Caete: the feather crown, red, yellow and blue on white
    a, xx, yy = canvas(w, h); a[:] = CREAM
    cols = [RED, YEL, BLUE]
    for k in range(13):
        ang = math.radians(-78 + k * 13)
        bx, by = cx, 250
        tx, ty = bx + math.sin(ang) * 190, by - math.cos(ang) * 190
        a[poly(xx, yy, [(bx - 5, by), (tx - 13, ty), (tx, ty - 18), (tx + 13, ty), (bx + 5, by)])] = cols[k % 3]
    a[ell(xx, yy, cx, 252, 120, 20)] = BLACK
    save('caete.png', a, w, h)
    # the Tupinamba: the sacred maraca, a gourd rattle crowned with red feathers, on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    a[box(xx, yy, cx - 8, 200, cx + 8, 300)] = BROWN
    a[ell(xx, yy, cx, 160, 62, 74)] = BROWN
    a[ell(xx, yy, cx - 18, 150, 9, 12)] = BLACK; a[ell(xx, yy, cx + 18, 150, 9, 12)] = BLACK
    a[box(xx, yy, cx - 22, 180, cx + 22, 186)] = BLACK
    for k in range(7):
        ang = math.radians(-45 + k * 15)
        a[poly(xx, yy, [(cx - 4, 92), (cx + math.sin(ang) * 80 - 9, 92 - math.cos(ang) * 80), (cx + math.sin(ang) * 80 + 9, 92 - math.cos(ang) * 80), (cx + 4, 92)])] = RED
    save('tupinamba.png', a, w, h)
    # the Tupiniquim: genipapo diamonds, cream on black
    a, xx, yy = canvas(w, h); a[:] = BLACK
    for j in range(3):
        for i in range(6):
            x = 43 + i * 85; y = 55 + j * 105
            a[poly(xx, yy, [(x, y - 40), (x + 36, y), (x, y + 40), (x - 36, y)]) & ~poly(xx, yy, [(x, y - 22), (x + 20, y), (x, y + 22), (x - 20, y)])] = CREAM
    save('tupiniquim.png', a, w, h)
    # the Carijo: an ear of maize, yellow on green
    a, xx, yy = canvas(w, h); a[:] = GREEN
    a[ell(xx, yy, cx, cy, 46, 110)] = YEL
    for j in range(-4, 5):
        a[box(xx, yy, cx - 44, cy + j * 22 - 1, cx + 44, cy + j * 22 + 1) & ell(xx, yy, cx, cy, 46, 110)] = ORANGE
    a[poly(xx, yy, [(cx - 30, cy + 100), (cx - 90, cy + 150), (cx - 10, cy + 70)])] = DARKG
    a[poly(xx, yy, [(cx + 30, cy + 100), (cx + 90, cy + 150), (cx + 10, cy + 70)])] = DARKG
    save('carijo.png', a, w, h)
    # the Arua: Marajoara painted meander, red and black on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    for k, col in enumerate((RED, BLACK, RED, BLACK)):
        m = 30 + k * 28
        a[box(xx, yy, m, m - 10, w - m, m + 4) | box(xx, yy, m, h - m - 4, w - m, h - m + 10)] = col
        a[box(xx, yy, m - 10, m - 10, m + 4, h - m + 10) | box(xx, yy, w - m - 4, m - 10, w - m + 10, h - m + 10)] = col
    save('arua.png', a, w, h)
    # the Guaiqueri: a string of pearls on the sea
    a, xx, yy = canvas(w, h); a[:] = BLUE
    for k in range(16):
        ang = math.pi * (0.1 + 0.8 * k / 15)
        a[ell(xx, yy, cx + math.cos(ang) * 170, 60 + math.sin(ang) * 170, 13, 13)] = CREAM
    a[ell(xx, yy, cx, 255, 22, 26)] = CREAM
    save('guaiqueri.png', a, w, h)
    # the Cumanagoto: crossed arrows, black on orange
    a, xx, yy = canvas(w, h); a[:] = ORANGE
    for sg in (-1, 1):
        x0, y0, x1, y1 = cx - 170, cy + sg * 110, cx + 170, cy - sg * 110
        for t in range(120):
            f = t / 120.0
            a[ell(xx, yy, x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, 5, 5)] = BLACK
        a[poly(xx, yy, [(x1, y1), (x1 - 40, y1 + sg * 6), (x1 - 26, y1 + sg * 30)])] = BLACK
    save('cumanagoto.png', a, w, h)
    # Iere (Trinidad): the hummingbird, green on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    a[ell(xx, yy, cx, cy + 10, 70, 36)] = GREEN
    a[ell(xx, yy, cx + 70, cy - 10, 30, 28)] = GREEN
    a[poly(xx, yy, [(cx + 96, cy - 14), (cx + 200, cy - 2), (cx + 96, cy - 4)])] = BLACK
    a[poly(xx, yy, [(cx - 20, cy), (cx - 120, cy - 120), (cx + 30, cy - 10)])] = DARKG
    a[poly(xx, yy, [(cx - 60, cy + 20), (cx - 170, cy + 60), (cx - 150, cy + 90)])] = GREEN
    a[ell(xx, yy, cx + 78, cy - 16, 5, 5)] = BLACK
    save('iere.png', a, w, h)
    # the Caquetio: a sun, yellow on red
    a, xx, yy = canvas(w, h); a[:] = RED
    for k in range(12):
        ang = k * math.pi / 6
        a[poly(xx, yy, [(cx + math.cos(ang - 0.12) * 70, cy + math.sin(ang - 0.12) * 70), (cx + math.cos(ang) * 135, cy + math.sin(ang) * 135),
                        (cx + math.cos(ang + 0.12) * 70, cy + math.sin(ang + 0.12) * 70)])] = YEL
    a[ell(xx, yy, cx, cy, 72, 72)] = YEL
    save('caquetio.png', a, w, h)
    # the Anu: a house on piles over the water, black on sky
    a, xx, yy = canvas(w, h); a[:] = SKY
    a[box(xx, yy, 0, 230, w, h)] = BLUE
    for y in (250, 280): a[box(xx, yy, 0, y, w, y + 5)] = SKY
    for x in (170, 220, 292, 342): a[box(xx, yy, x - 5, 160, x + 5, 290)] = BLACK
    a[box(xx, yy, 150, 150, 362, 164)] = BLACK
    a[box(xx, yy, 178, 100, 334, 150)] = BROWN
    a[poly(xx, yy, [(150, 104), (cx, 40), (362, 104)])] = BLACK
    save('anu.png', a, w, h)
    # the Tairona: the gold bat-man pectoral, on deep green
    a, xx, yy = canvas(w, h); a[:] = DARKG
    a[poly(xx, yy, [(cx, 90), (cx + 170, 70), (cx + 140, 150), (cx + 60, 190), (cx, 230), (cx - 60, 190), (cx - 140, 150), (cx - 170, 70)])] = GOLD
    a[ell(xx, yy, cx, 105, 34, 30)] = GOLD
    a[ell(xx, yy, cx - 12, 100, 6, 6)] = DARKG; a[ell(xx, yy, cx + 12, 100, 6, 6)] = DARKG
    for k in (-1, 1): a[poly(xx, yy, [(cx + k * 22, 80), (cx + k * 40, 50), (cx + k * 34, 86)])] = GOLD
    save('tairona.png', a, w, h)
    # the Kalamari: the Sinu filigree ear ornament, gold on black
    a, xx, yy = canvas(w, h); a[:] = BLACK
    a[ell(xx, yy, cx, cy - 20, 120, 120) & ~ell(xx, yy, cx, cy - 20, 70, 70) & (yy > cy - 20)] = GOLD
    for k in range(9):
        ang = math.pi * k / 8
        a[box(xx, yy, cx + math.cos(ang) * 78 - 3, 0, cx + math.cos(ang) * 78 + 3, h) & ell(xx, yy, cx, cy - 20, 118, 118) & ~ell(xx, yy, cx, cy - 20, 72, 72) & (yy > cy - 20)] = BLACK
    a[ell(xx, yy, cx, cy - 60, 14, 14)] = GOLD
    save('kalamari.png', a, w, h)


def far_south():
    """Stage 1.68: STAND-INS for the peoples of the far south of South America (none flew flags), from their own art and
    lives: the Charrua's bolas and the river, the Guarani's woven basketry, the Querandi's rhea track, the Tehuelche's
    painted guanaco-hide cloak (its geometric "frets"), the Selk'nam's Hain body paint (white stripes and dots on red),
    the Yaghan's canoe with its fire, the Kawesqar's harpoon, the Chono's sea lion, the Huilliche's woven trarilonko
    stepped band, the Mapuche's kultrun drum (the four quarters of the world), and the Chango's sealskin raft."""
    w, h = 512, 320
    RED = np.array([0.66, 0.16, 0.10]); CREAM = np.array([0.93, 0.89, 0.78]); BLACK = np.array([0.08, 0.07, 0.06])
    OCHRE = np.array([0.70, 0.36, 0.14]); BLUE = np.array([0.12, 0.30, 0.56]); GREEN = np.array([0.14, 0.40, 0.22])
    YEL = np.array([0.94, 0.76, 0.22]); BROWN = np.array([0.42, 0.27, 0.15]); WHITE = np.array([0.96, 0.96, 0.94])
    GREY = np.array([0.42, 0.44, 0.46]); SEA = np.array([0.10, 0.36, 0.46]); SAND = np.array([0.80, 0.68, 0.46])
    cx, cy = w / 2, h / 2
    # the Charrua: three bolas stones on their thongs, over the river (blue band)
    a, xx, yy = canvas(w, h); a[:] = SAND
    a[box(xx, yy, 0, 230, w, 290)] = BLUE
    for ang in (-0.9, 0.0, 0.9):
        x = cx + math.sin(ang) * 120; y = 70 + (1 - math.cos(ang)) * 60 + 50
        for k in range(30):
            t = k / 30.0; a[ell(xx, yy, cx + (x - cx) * t, 70 + (y - 70) * t, 3, 3)] = BROWN
        a[ell(xx, yy, x, y, 24, 24)] = BLACK
    save('charrua.png', a, w, h)
    # the Guarani: a twilled basket weave, black and ochre diamonds
    a, xx, yy = canvas(w, h); a[:] = OCHRE
    for i in range(-2, 8):
        for j in range(-1, 4):
            x = 40 + i * 80 + (40 if j % 2 else 0); y = 40 + j * 80
            a[poly(xx, yy, [(x, y - 30), (x + 30, y), (x, y + 30), (x - 30, y)])] = BLACK
            a[poly(xx, yy, [(x, y - 14), (x + 14, y), (x, y + 14), (x - 14, y)])] = OCHRE
    save('guarani.png', a, w, h)
    # the Querandi: the rhea's three-toed track across the pampa, brown on green
    a, xx, yy = canvas(w, h); a[:] = GREEN
    for (x, y) in ((140, 220), (256, 120), (372, 220)):
        for ang in (-0.6, 0.0, 0.6):
            a[poly(xx, yy, [(x - 6, y), (x + 6, y), (x + math.sin(ang) * 60 + 6, y - math.cos(ang) * 60), (x + math.sin(ang) * 60 - 6, y - math.cos(ang) * 60)])] = CREAM
        a[ell(xx, yy, x, y, 12, 12)] = CREAM
    save('querandi.png', a, w, h)
    # the Tehuelche: the painted fret border of a guanaco-hide cloak, red and black on hide
    a, xx, yy = canvas(w, h); a[:] = SAND
    for y0 in (40, 230):
        a[box(xx, yy, 0, y0, w, y0 + 50)] = RED
        for k in range(9):
            x = 10 + k * 60
            a[box(xx, yy, x, y0 + 8, x + 40, y0 + 18)] = BLACK
            a[box(xx, yy, x + 30, y0 + 8, x + 40, y0 + 42)] = BLACK
            a[box(xx, yy, x, y0 + 32, x + 40, y0 + 42)] = BLACK
    a[poly(xx, yy, [(cx, 110), (cx + 50, cy), (cx, 210), (cx - 50, cy)])] = RED
    save('tehuelche.png', a, w, h)
    # the Selk'nam: Hain paint -- white stripes and dots on red
    a, xx, yy = canvas(w, h); a[:] = RED
    for x in range(40, w, 72): a[box(xx, yy, x, 20, x + 22, h - 20)] = WHITE
    for x in range(76, w - 20, 72):
        for y in range(50, h - 30, 44): a[ell(xx, yy, x, y, 8, 8)] = WHITE
    save('selknam.png', a, w, h)
    # the Yaghan: a bark canoe with its fire amidships, on the grey channel
    a, xx, yy = canvas(w, h); a[:] = GREY
    a[box(xx, yy, 0, 200, w, h)] = SEA
    a[poly(xx, yy, [(70, 150), (120, 205), (392, 205), (442, 150), (400, 185), (112, 185)])] = BROWN
    a[poly(xx, yy, [(cx - 22, 185), (cx, 110), (cx + 22, 185)])] = OCHRE
    a[poly(xx, yy, [(cx - 10, 185), (cx, 140), (cx + 10, 185)])] = YEL
    save('yaghan.png', a, w, h)
    # the Kawesqar: the barbed harpoon head, white on deep green
    a, xx, yy = canvas(w, h); a[:] = np.array([0.08, 0.24, 0.22])
    a[box(xx, yy, 60, cy - 8, 420, cy + 8)] = WHITE
    a[poly(xx, yy, [(400, cy - 30), (470, cy), (400, cy + 30), (412, cy)])] = WHITE
    for x in (330, 360): a[poly(xx, yy, [(x, cy - 8), (x - 26, cy - 34), (x - 14, cy - 8)])] = WHITE
    save('kawesqar.png', a, w, h)
    # the Chono: a sea lion on its rock, black on the sea
    a, xx, yy = canvas(w, h); a[:] = SEA
    a[poly(xx, yy, [(120, 260), (392, 260), (360, 220), (160, 220)])] = GREY
    a[ell(xx, yy, 250, 190, 90, 34)] = BLACK
    a[ell(xx, yy, 320, 140, 26, 40)] = BLACK
    a[ell(xx, yy, 330, 108, 24, 18)] = BLACK
    a[poly(xx, yy, [(170, 200), (130, 225), (150, 230), (190, 210)])] = BLACK
    save('chono.png', a, w, h)
    # the Huilliche: the stepped band of a woven trarilonko, white on blue
    a, xx, yy = canvas(w, h); a[:] = BLUE
    a[box(xx, yy, 0, 120, w, 200)] = WHITE
    for k in range(9):
        x = k * 64
        a[poly(xx, yy, [(x, 200), (x + 16, 184), (x + 16, 168), (x + 32, 168), (x + 32, 152), (x + 48, 152), (x + 48, 136), (x + 64, 136), (x + 64, 200)])] = BLUE
    save('huilliche.png', a, w, h)
    # the Mapuche: the kultrun drum's face -- the four quarters and the sun, on blue and green
    a, xx, yy = canvas(w, h); a[:] = BLUE
    a[box(xx, yy, 0, 2 * h // 3, w, h)] = GREEN
    a[ell(xx, yy, cx, cy - 10, 105, 105)] = CREAM
    a[box(xx, yy, cx - 5, cy - 115, cx + 5, cy + 95)] = RED
    a[box(xx, yy, cx - 105, cy - 15, cx + 105, cy - 5)] = RED
    for dx, dy in ((-52, -62), (52, -62), (-52, 42), (52, 42)):
        a[ell(xx, yy, cx + dx, cy + dy, 14, 14)] = RED
    save('mapuche.png', a, w, h)
    # the Chango: the sealskin raft (two floats and their deck) on the desert sea
    a, xx, yy = canvas(w, h); a[:] = SAND
    a[box(xx, yy, 0, 190, w, h)] = SEA
    for y in (160, 200): a[ell(xx, yy, cx, y, 160, 18)] = BROWN
    a[box(xx, yy, cx - 120, 168, cx + 120, 192)] = OCHRE
    a[box(xx, yy, cx - 4, 60, cx + 4, 168)] = BLACK
    save('chango.png', a, w, h)


def north_atlantic():
    """Stage 1.58: STAND-INS for the peoples of North America's Atlantic coast and Newfoundland (none flew flags), from
    their own art: the Beothuk's red ochre and carved bone pendants, the Mi'kmaq's eight-pointed star, the Innu's
    double curve, Stadacona's wampum (the esurgny Cartier was shown), Hochelaga's ring of palisades, the Wabanaki's
    dawn, the Wampanoag's wampum belt, the Lenape's turtle, the Chesapeake's copper gorget, Roanoke's shell beads, the
    sun cross and the forked eye of the south-east, and the Tequesta's shark teeth."""
    w, h = 512, 320
    BLACK = np.array([0.08, 0.06, 0.05]); RED = np.array([0.72, 0.18, 0.10]); CREAM = np.array([0.93, 0.89, 0.78])
    OCHRE = np.array([0.66, 0.24, 0.14]); PURPLE = np.array([0.32, 0.16, 0.36]); GREEN = np.array([0.16, 0.42, 0.24])
    YEL = np.array([0.94, 0.76, 0.22]); BLUE = np.array([0.14, 0.32, 0.55]); COPPER = np.array([0.76, 0.42, 0.20])
    BROWN = np.array([0.40, 0.26, 0.14]); NAVY = np.array([0.08, 0.16, 0.30])
    cx, cy = w / 2, h / 2
    # the Beothuk: carved bone pendants, cream on red ochre
    a, xx, yy = canvas(w, h); a[:] = OCHRE
    for x in (150, 256, 362):
        a[poly(xx, yy, [(x - 22, 70), (x + 22, 70), (x + 14, 250), (x, 270), (x - 14, 250)])] = CREAM
        for k in range(5):
            y = 95 + k * 32
            a[poly(xx, yy, [(x - 16, y), (x, y + 12), (x + 16, y), (x + 16, y + 6), (x, y + 18), (x - 16, y + 6)])] = OCHRE
    save('beothuk.png', a, w, h)
    # the Mi'kmaq: the eight-pointed star, red on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    pts = []
    for k in range(16):
        ang = k * math.pi / 8 - math.pi / 2
        r = 130 if k % 2 == 0 else 58
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    a[poly(xx, yy, pts)] = RED
    a[ell(xx, yy, cx, cy, 30, 30)] = CREAM
    save('mikmaq.png', a, w, h)
    # the Innu: the double curve, red on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    for sg in (-1, 1):
        for k in range(160):
            t = k / 160.0; ang = math.pi * (0.5 + 1.4 * t)
            x = cx + sg * (60 + math.cos(ang) * 60 * sg * -1) ; y = cy - 40 + math.sin(ang) * 80 * (1 - 0.4 * t)
            a[ell(xx, yy, x, y, 11, 11)] = RED
    a[box(xx, yy, cx - 8, cy - 20, cx + 8, cy + 120)] = RED
    save('innu.png', a, w, h)
    # Stadacona: wampum chevrons, white on purple
    a, xx, yy = canvas(w, h); a[:] = PURPLE
    for k in range(5):
        x = 30 + k * 100
        a[poly(xx, yy, [(x, 80), (x + 50, cy), (x, 240), (x + 26, 240), (x + 76, cy), (x + 26, 80)])] = CREAM
    save('stadacona.png', a, w, h)
    # Hochelaga: the town's ring of palisades round its longhouses, brown on green
    a, xx, yy = canvas(w, h); a[:] = GREEN
    for r in (130, 112, 94):
        a[ell(xx, yy, cx, cy, r, r) & ~ell(xx, yy, cx, cy, r - 8, r - 8)] = BROWN
    for k in range(-1, 2):
        a[box(xx, yy, cx - 50, cy + k * 30 - 9, cx + 50, cy + k * 30 + 9)] = CREAM
    save('hochelaga.png', a, w, h)
    # the Wabanaki, the people of the dawn: the sun rising from the sea
    a, xx, yy = canvas(w, h); a[:] = RED
    a[ell(xx, yy, cx, 220, 110, 110)] = YEL
    for k in range(9):
        ang = math.pi + k * math.pi / 8
        a[poly(xx, yy, [(cx + math.cos(ang - 0.06) * 125, 220 + math.sin(ang - 0.06) * 125), (cx + math.cos(ang) * 190, 220 + math.sin(ang) * 190),
                        (cx + math.cos(ang + 0.06) * 125, 220 + math.sin(ang + 0.06) * 125)])] = YEL
    a[box(xx, yy, 0, 220, w, h)] = BLUE
    for y in (245, 275): a[box(xx, yy, 0, y, w, y + 6)] = CREAM
    save('wabanaki.png', a, w, h)
    # the Wampanoag: a wampum belt, white diamonds on purple
    a, xx, yy = canvas(w, h); a[:] = PURPLE
    a[box(xx, yy, 0, 40, w, 52)] = CREAM; a[box(xx, yy, 0, h - 52, w, h - 40)] = CREAM
    for k in range(5):
        x = 52 + k * 102
        a[poly(xx, yy, [(x, cy - 70), (x + 50, cy), (x, cy + 70), (x - 50, cy)]) & ~poly(xx, yy, [(x, cy - 34), (x + 24, cy), (x, cy + 34), (x - 24, cy)])] = CREAM
    save('wampanoag.png', a, w, h)
    # the Lenape: the turtle, green on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    a[ell(xx, yy, cx, cy, 90, 70)] = GREEN
    a[ell(xx, yy, cx + 110, cy, 26, 20)] = GREEN
    for sx in (-1, 1):
        for sy in (-1, 1):
            a[ell(xx, yy, cx + sx * 60, cy + sy * 70, 22, 16)] = GREEN
    a[poly(xx, yy, [(cx - 90, cy), (cx - 130, cy - 10), (cx - 130, cy + 10)])] = GREEN
    for k in range(-1, 2):
        a[poly(xx, yy, [(cx + k * 45, cy - 30), (cx + k * 45 + 22, cy), (cx + k * 45, cy + 30), (cx + k * 45 - 22, cy)])] = BLACK
    save('lenape.png', a, w, h)
    # the Chesapeake: a copper gorget, on blue
    a, xx, yy = canvas(w, h); a[:] = BLUE
    a[ell(xx, yy, cx, cy, 105, 105)] = COPPER
    a[ell(xx, yy, cx, cy, 80, 80) & ~ell(xx, yy, cx, cy, 74, 74)] = BROWN
    a[ell(xx, yy, cx - 50, cy - 70, 7, 7)] = BLUE; a[ell(xx, yy, cx + 50, cy - 70, 7, 7)] = BLUE
    save('chesapeake.png', a, w, h)
    # Roanoke: strings of shell beads, white on brown
    a, xx, yy = canvas(w, h); a[:] = BROWN
    for j in range(4):
        y = 70 + j * 60
        for i in range(15):
            a[ell(xx, yy, 40 + i * 31, y, 12, 14)] = CREAM
            a[ell(xx, yy, 40 + i * 31, y, 3, 3)] = BROWN
    save('roanoke.png', a, w, h)
    # the Guale: the sun cross in its circle, black on cream
    a, xx, yy = canvas(w, h); a[:] = CREAM
    a[ell(xx, yy, cx, cy, 110, 110) & ~ell(xx, yy, cx, cy, 96, 96)] = BLACK
    a[box(xx, yy, cx - 14, cy - 80, cx + 14, cy + 80) | box(xx, yy, cx - 80, cy - 14, cx + 80, cy + 14)] = BLACK
    save('guale.png', a, w, h)
    # the Timucua: the forked eye, black and cream on red
    a, xx, yy = canvas(w, h); a[:] = RED
    a[ell(xx, yy, cx, cy - 20, 80, 40)] = CREAM; a[ell(xx, yy, cx, cy - 20, 26, 26)] = BLACK
    a[poly(xx, yy, [(cx - 70, cy + 20), (cx - 20, cy + 20), (cx - 40, cy + 120)])] = BLACK
    a[poly(xx, yy, [(cx + 20, cy + 20), (cx + 70, cy + 20), (cx + 40, cy + 120)])] = BLACK
    save('timucua.png', a, w, h)
    # the Tequesta: shark teeth, white on the deep sea
    a, xx, yy = canvas(w, h); a[:] = NAVY
    for x in (150, 256, 362):
        a[poly(xx, yy, [(x - 40, 230), (x + 40, 230), (x + 6, 90), (x - 4, 80)])] = CREAM
    save('tequesta.png', a, w, h)


east_europe()
nordic()
norway()
oceania()
melanesia_ainu()
east_pacific()
caribbean()
gulf()
south_atlantic()
north_atlantic()
far_south()
