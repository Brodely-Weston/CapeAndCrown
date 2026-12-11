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
UV.x = 0 is the hoist (pole side). Godot assigns these by node name (scripts/toon_materials.gd).
"""
import os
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


royal_arms(); order_of_christ(); pennant(); castile(); aragon(); maghreb(); pirate()
england(); scotland(); burgundy(); france(); hanse(); denmark()
