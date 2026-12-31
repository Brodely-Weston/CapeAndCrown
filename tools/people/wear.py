"""Cape & Crown: the wardrobe (Stage 1.83). Each garment is a function of the body that wears it, returning its parts: solids
cut from the body's own shape grown outward (S) and small ready-made pieces (M), each in a colour zone 0..3 of the garment.
Because it is made anew for every kind and build of body, a garment written once fits men, women and children, thin or stout.

To add one: write a function under @item(name, label, slot, ...), give it colours in godot/data/clothing.json, run build_people.py.
slots, from the skin out: shirt, legs, feet, body, waist, over, neck, head. `covers`: what of the layers beneath it hides.
"""
from shapes import *
ITEMS = {}
def item(name, label, slot, who='mwc', covers=None, hat=None, soft=False):
    """hat: 'brim' (hair shows below it) or 'full' (no hair is seen); soft: hangs free of the limbs (a cloak)."""
    def reg(f): ITEMS[name] = dict(fn=f, label=label, slot=slot, who=who, covers=covers or (lambda b: {}), hat=hat, soft=soft); return f
    return reg
def S(zone, f, h=.010, tris=1000, box=None): return ('s', zone, f, h, tris, box)
def M(zone, m): return ('m', zone, m)

# ------------------------------------------------------------------ cutting out
def wrinkle(b, P, amp):
    if not amp: return 0
    x, y, z = (P / b.g).T; return amp * b.g * (np.sin(z * 46 + 9 * np.abs(x) + 5 * np.sin(x * 21 + y * 17)) * .6 + np.sin(z * 71 - 23 * np.abs(x) + y * 40) * .4)
def top(b, d, zlo, sleeve, neck=.010, dip=.03, folds=0., puff=0., k=.045, v=0., drop=0., wide=.05):
    """What is worn on the trunk, from zlo up. sleeve: 0..1 down the arm (None: no arms); neck: how much wider than the neck its
    opening is, dipping `dip` in front, with a slit `v` long; puff: fullness of the sleeve; drop: a hanging sleeve, that deep."""
    Ls = None if sleeve is None else sleeve * b.L
    def f(P):
        a, on = b.arm(P); D = b.sdf(P, k) - d * b.g; g = b.g; hung = None
        for sd in SIDES if sleeve is not None and (puff or drop) else ():
            here = (np.sign(P[:, 0]) == sd) & (on > .02 * g); 
            if puff: x = np.minimum(rcone(P, mir(b.S + b.arm_dir * .04 * g, sd), mir(b.S + b.arm_dir * Ls * .62, sd), (.048 + puff * .6) * g, (.047 + puff) * g), rcone(P, mir(b.S + b.arm_dir * Ls * .6, sd), mir(b.S + b.arm_dir * Ls * .98, sd), (.047 + puff) * g, .034 * g)); D = np.where(here, smin(D, x, .02), D)
            if drop:
                dn = unit(A([.345, 0, -1.]))      # (as it hangs from an arm held so far out)
                m = lambda t, w: mir(b.S + b.arm_dir * Ls * t + dn * drop * g * w, sd); q = lambda x: x * A([1, 1, 1])
                sl = rcone(P * A([1, .72, 1]), m(.42, .05) * A([1, .72, 1]), m(.97, .42) * A([1, .72, 1]), wide * .8 * g, (wide * .6 + drop * .42) * g); sl = smax(smax(sl, (d * 1.15 + .012) * g - b.sdf(P, .03, False), .005), a - Ls, .005); hung = sl if hung is None else np.minimum(hung, sl)      # (clear of the trunk)
        D = D + wrinkle(b, P, folds); D = np.where(on > 0, D, smax(D, zlo - P[:, 2], .006))
        fr = np.clip((P[:, 1] + .02 * g) / (.08 * g), 0, 1); r = np.hypot(P[:, 0], (P[:, 1] + .012) * (1 - .25 * fr)); D = smax(D, -np.maximum(r - (b.neck_r / g + .008 + .010 * b.fp + neck) * g, b.sh - .015 * g - dip * g * fr ** 1.3 - P[:, 2]), .005)
        D = smax(D, P[:, 2] - b.sh - .060 * g, .004)
        if v: D = smax(D, -np.maximum(np.abs(P[:, 0]) - np.clip(P[:, 2] - (b.sh - v * g), 0, .2) * .45, np.maximum(-P[:, 1], b.sh - v * g - P[:, 2])), .004)
        D = smax(D, on + .035 * g, .006) if Ls is None else np.where(on > 0, smax(D, a - Ls, .005), D); return D if hung is None else smin(D, hung, .010)
    return f
def flare(b, secs, folds=9, amp=.06, gap=None):
    """What hangs from the waist: sections as in loft, its folds deepening toward the hem; gap (at the waist, at the hem): open in front."""
    zt, zb = max(s[0] for s in secs), min(s[0] for s in secs)
    def f(P):
        _, _, (rx, ry, cy) = secs_at(secs, P[:, 2]); th = np.arctan2(P[:, 1] - cy, P[:, 0]); u = np.clip((zt - P[:, 2]) / (zt - zb), 0, 1)
        w = 1 + amp * u ** 1.1 * (np.cos(folds * th + .8 * np.sin(2 * th)) + .35 * np.cos(folds * 2 * th + 1.3)); D = (np.sqrt((P[:, 0] / rx) ** 2 + ((P[:, 1] - cy) / ry) ** 2) / w - 1) * np.minimum(rx, ry)
        D = np.maximum(D, np.maximum(zb - P[:, 2], P[:, 2] - zt)); return D if gap is None else smax(D, -np.maximum(np.abs(P[:, 0]) - (gap[0] + (gap[1] - gap[0]) * u) * b.g, cy - P[:, 1]), .006)
    return f
def hang(b, d, z, w, zt=None):
    """Sections for a skirt d off the body at waist and hips, reaching down to z, w wider at the hem than at the hips."""
    g = b.g; h, t = b.T[1], b.T[3]; zt = zt or b.waist + .014; rx, ry = max(h[1], t[1]) + (d + .012) * g, max(h[2], t[2]) + (d + .016) * g; z = min(z, b.hip - .06 * g)
    m = b.T[2]; mid = [(m[0], max(m[1] + (d + .006) * g, (rx + t[1] + d * g) / 2), max(m[2] + (d + .008) * g, (ry + t[2] + d * g) / 2), (m[3] - .004) / (1 if b.fp else 2))] if b.hip + .03 < m[0] < zt - .01 else []      # (over the belly)
    return [(zt, t[1] + d * g, t[2] + d * g, t[3])] + mid + [(b.hip + .02, rx, ry, -.012), (z, rx + w * g, ry + w * g, -.012)]
def legs(b, d, z0, z1=None, loose=0., folds=0., gather=0., cuffr=.052):
    z1 = z1 or b.waist - .008; g = b.g
    def f(P):
        D = b.sdf(P, .03) - d * g
        for sd in SIDES if loose else ():
            h, k, an = mir(b.Hp, sd), mir(b.Kn, sd), mir(b.An, sd); at = lambda z: h + (k - h) * (h[2] - z) / (h[2] - k[2]) if z > k[2] else k + (an - k) * (k[2] - z) / (k[2] - an[2]); zb = z0 + (.05 * g if gather else 0)
            r0, r1 = (.088 + loose * .5) * g, ((.060 + loose) if z0 > k[2] - .08 else (.050 + loose)) * g; D = smin(D, rcone(P, h, k if zb < k[2] else at(zb), r0, (.060 + loose) * g if zb < k[2] else r1), .03)
            if zb < k[2]: D = smin(D, rcone(P, k, at(zb), (.060 + loose) * g, r1), .02)
            if gather: D = smin(D, rcone(P, at(zb), at(z0), r1 * .95, cuffr * g), .012)
        a, on = b.arm(P); D = D + wrinkle(b, P, folds); D = np.where((P[:, 2] < b.hip - .09 * g) & (np.abs(P[:, 0]) < .004) & (loose < .06), D + .004, D); return np.maximum(smax(smax(D, z0 - P[:, 2], .006), P[:, 2] - z1, .006), on)
    return f
def cuff(b, f, l0, l1, grow):
    def g(P): a, on = b.arm(P); return np.maximum(smax(np.maximum(f(P) - grow, -on), np.maximum(a - l1 * b.L, l0 * b.L - a), .003), .030 * b.g - loft(P, b.T))      # (on the sleeve, not on the hip beside it)
    return g
def edge(f, dist, w, grow=.0055):
    """A band w wide on the surface of f, along where dist = 0."""
    return lambda P: smax(f(P) - grow, np.abs(dist(P)) - w, .002)
def girdle(b, f, z, w, grow, slope=0., lump=0.):
    return lambda P: smax(np.maximum(f(P) - grow - wrinkle(b, P * A([.3, .3, 1.6]), lump), b.arm(P)[1] + .012), np.abs(P[:, 2] - z + slope * P[:, 0]) - w, .004)
def collar(b, z0, z1, r0, r1, t, y=-.012, lean=.2, gap=None):
    def f(P):
        z = P[:, 2] - lean * P[:, 1]; u = np.clip((z - z0) / (z1 - z0), 0, 1); r = (b.neck_r / b.g + .010 * b.fp + r0 + (r1 - r0) * u) * b.g; D = smax(np.abs(np.hypot(P[:, 0], P[:, 1] - y) - r) - t, np.maximum(z0 - z, z - z1), .003)
        return D if gap is None else smax(D, -np.maximum(np.abs(P[:, 0]) - gap, -P[:, 1]), .004)
    return f
def front(f, z, x=0.):
    lo, hi = 0., .5
    for _ in range(24):
        m = (lo + hi) / 2
        if f(A([[x, m, z]]))[0] < 0: lo = m
        else: hi = m
    return A([x, hi, z])
def crossed(b, f, w=.017, grow=.004, z=None, lap=.045):
    """The bands of a robe crossed over in front, left over right (the wearer's own left)."""
    zc = (z or b.waist) + .02; zt = b.sh + .03 * b.g; k = (b.neck_r + .020 * b.g + lap * b.g) / (zt - zc); fr = lambda P: -P[:, 1] + .01
    line = lambda P, sd: (sd * P[:, 0] + lap * b.g - k * (P[:, 2] - zc)) / np.hypot(1, k)
    return [S(1, lambda P: smax(np.maximum(f(P) - grow, fr(P)), np.maximum(np.abs(line(P, -1)) - w * b.g, zc - .02 - P[:, 2]), .003), .008, 420), S(1, lambda P: smax(np.maximum(f(P) - grow * .5, fr(P)), np.maximum(np.maximum(np.abs(line(P, 1)) - w * b.g, zc - P[:, 2]), line(P, -1) + w * b.g * .2), .003), .008, 420)]
def feet(b, up=.055, d=.010, toe=.012, sole=0.):
    def f(P):
        D = 9.; g = b.g
        for sd in SIDES: an = mir(b.An, sd); D = np.minimum(D, smin(rcone(P, an + A([0, -.014, -.032]) * g, an + A([sd * .012, .114 + toe, -.050]) * g, (.036 + d) * g, (.028 + d) * g), rcone(P, an + A([0, 0, -.02]), an + A([0, 0, .08]), (.036 + d) * g, (.038 + d) * g), .055))
        return smax(smax(D, .002 - P[:, 2], .003), P[:, 2] - (b.An[2] + up * g - .3 * np.maximum(0, P[:, 1] - .01)), .004)
    return f
FB = lambda b, z: ((-.25, -.15, -.01), (.25, .27, z))
HB = lambda b, w=.26, up=.30: (b.hc - A([w, w + .04, .22]) * b.hs, b.hc + A([w, w, up]) * b.hs)
z0 = lambda b: b.waist
HEM = {'knee': lambda b: b.knee + .04 * b.g, 'calf': lambda b: b.knee - .17 * b.g, 'ankle': lambda b: .085 * b.g, 'thigh': lambda b: b.knee + .19 * b.g, 'floor': lambda b: .055 * b.g}

# ================================================================== next the skin
def shirt_(b, d, sl, **k): return top(b, d, b.waist - .050 * b.g, sl, **k)      # (it ends out of sight, under the waistband)
@item('shirt', 'Linen shirt', 'shirt', 'mwc', lambda b: dict(arm=.90, lo=b.hip, hi=9))
def _(b): f = shirt_(b, .008, .93, neck=.004, dip=.02, folds=.0020, puff=.009, v=.10); return [S(0, f, .010, 1700), S(0, cuff(b, f, .90, .955, .003), .008, 220), S(0, collar(b, b.sh + .012, b.sh + .040 * b.g, .010, .009, .006 * b.g), .006, 300, None)]
@item('loose_shirt', 'Sailor\'s shirt', 'shirt', 'mc', lambda b: dict(arm=.55, lo=b.hip, hi=9))
def _(b): f = shirt_(b, .013, .58, neck=.010, dip=.040, folds=.0032, puff=.015, v=.17); return [S(0, f, .010, 1700), S(0, cuff(b, f, .555, .60, .006), .008, 260)]
@item('chemise', 'Chemise', 'shirt', 'wc', lambda b: dict(arm=.70, lo=b.hip, hi=b.chest + .05 * b.g))
def _(b): f = shirt_(b, .008, .74, neck=.040, dip=.058, folds=.0020, puff=.011); return [S(0, f, .010, 1700), S(0, cuff(b, f, .71, .765, .004), .008, 240)]
@item('tunic_shirt', 'Cotton undershirt', 'shirt', 'mwc', lambda b: dict(arm=.40, lo=b.hip, hi=9))
def _(b): return [S(0, shirt_(b, .009, .44, neck=.012, dip=.028, folds=.0018), .010, 1300)]
@item('wrap_top', 'Breast wrap', 'shirt', 'wc', lambda b: dict(lo=b.chest - .07 * b.g, hi=b.chest + .04 * b.g))
def _(b): f = lambda P: b.sdf(P, .05) - .010 * b.g - wrinkle(b, P * A([.3, .3, 1.5]), .003); return [S(0, girdle(b, f, b.chest + .004, .066 * b.g, 0), .009, 900), S(1, girdle(b, f, b.chest + .062 * b.g, .008 * b.g, .003), .008, 420)]
@item('choli', 'Short bodice', 'shirt', 'wc', lambda b: dict(arm=.28, lo=b.chest - .07 * b.g, hi=b.chest + .06 * b.g))
def _(b): f = top(b, .008, b.chest - .075 * b.g, .30, neck=.034, dip=.055); return [S(0, f, .009, 1200), S(1, cuff(b, f, .275, .315, .003), .007, 240), S(1, edge(f, lambda P: np.maximum(np.abs(P[:, 2] - b.chest + .070 * b.g), b.arm(P)[1] * 9), .008), .007, 420)]

# ================================================================== legs
@item('hose', 'Woollen hose', 'legs', 'mc', lambda b: dict(lo=0, hi=b.waist))
def _(b): return [S(0, legs(b, .006, b.An[2] - .03), .010, 1500)]
@item('breeches', 'Knee breeches', 'legs', 'mc', lambda b: dict(lo=b.knee, hi=b.waist))
def _(b): return [S(0, legs(b, .012, b.knee - .05 * b.g, None, .034, .0025, 1), .010, 1600)]
@item('breeches_stockings', 'Breeches and stockings', 'legs', 'mc', lambda b: dict(lo=0, hi=b.waist))
def _(b): return [S(0, legs(b, .012, b.knee - .05 * b.g, None, .034, .0025, 1), .010, 1600), S(1, legs(b, .004, b.An[2] + .012, b.knee + .02 * b.g), .009, 700)]
@item('trousers', 'Loose trousers', 'legs', 'mwc', lambda b: dict(lo=b.An[2] + .08 * b.g, hi=b.waist))
def _(b): return [S(0, legs(b, .012, b.An[2] + .045 * b.g, None, .024, .0024), .010, 1600)]
@item('sirwal', 'Baggy trousers', 'legs', 'mwc', lambda b: dict(lo=b.An[2] + .05 * b.g, hi=b.waist))
def _(b): return [S(0, legs(b, .014, b.An[2] + .02 * b.g, None, .062, .0032, 1, .044), .010, 1700)]
@item('hakama', 'Pleated wide trousers', 'waist', 'mwc', lambda b: dict(lo=b.An[2] + .04 * b.g, hi=b.waist + .03))
def _(b):
    g = b.g; f = flare(b, hang(b, .018, .095 * g, .055, b.waist + .035), 13, .035); return [S(0, lambda P: smax(f(P), -np.maximum(np.abs(P[:, 0]) - .004 - .02 * np.clip(b.hip - .12 * g - P[:, 2], 0, .5), P[:, 2] - b.hip + .12 * g), .004), .011, 2000), S(1, girdle(b, f, b.waist + .012 * g, .018 * g, .005), .008, 460)] + [M(1, blade([front(f, b.waist, x * .2) + A([0, .008, 0]), front(f, b.waist - .06 * g, x) + A([0, .010, 0]), front(f, b.waist - .15 * g, x * 1.3) + A([0, .010, 0])], .010 * g, .004, (0, 0, b.waist))) for x in (.016, -.016)]
@item('loincloth', 'Loincloth', 'legs', 'mc', lambda b: dict(lo=b.hip - .10 * b.g, hi=b.hip + .070 * b.g))
def _(b):
    g = b.g; f = lambda P: b.sdf(P, .03) - .012 * g; w = b.hip + .085 * g; base = lambda P: np.maximum(smax(f(P), np.maximum(P[:, 2] - w, b.hip - .115 * g + .10 * np.maximum(0, np.abs(P[:, 0]) - .03) - P[:, 2] - .35 * np.maximum(0, np.abs(P[:, 0]) - .06)), .004), b.arm(P)[1])
    fl = lambda s: lambda P: smax(np.abs(P[:, 1] - s * (max(b.T[1][2], b.T[2][2]) + .026 * g) - .006 * np.sin(P[:, 0] * 70)) - .005, np.maximum(np.abs(P[:, 0]) - .066 * g, np.maximum(P[:, 2] - w + .006, b.knee + .11 * g - P[:, 2])), .004)
    return [S(0, base, .009, 1100), S(1, girdle(b, f, w - .012 * g, .015 * g, .006, 0, .002), .008, 420), S(0, fl(1), .009, 420), S(0, fl(-1), .009, 420)]
@item('wrap_kilt', 'Short wrap', 'legs', 'mwc', lambda b: dict(lo=b.knee + .02, hi=b.waist + .012))
def _(b):
    g = b.g; f = flare(b, hang(b, .012, b.knee + .03 * g, .022, b.waist), 7, .035); return [S(0, f, .010, 1500), S(1, girdle(b, f, b.waist - .018 * g, .018 * g, .006, 0, .002), .008, 460), S(1, edge(f, lambda P: P[:, 2] - b.knee - .055 * g, .012 * g), .009, 620), S(2, lambda P: smax(f(P) - .004, np.maximum(np.abs(P[:, 0] - .055 * g - .10 * (b.waist - P[:, 2])) - .020 * g, -P[:, 1]), .003), .009, 360)]
@item('wrap_skirt', 'Long wrap', 'legs', 'mwc', lambda b: dict(lo=b.An[2] + .05, hi=b.waist + .012))
def _(b):
    g = b.g; f = flare(b, hang(b, .012, .105 * g, .020, b.waist), 7, .030); return [S(0, f, .011, 1900), S(1, girdle(b, f, b.waist - .018 * g, .018 * g, .006, 0, .002), .008, 460), S(1, edge(f, lambda P: P[:, 2] - .150 * g, .020 * g), .010, 640), S(2, lambda P: smax(f(P) - .004, np.maximum(np.abs(P[:, 0] - .050 * g - .05 * (b.waist - P[:, 2])) - .026 * g, -P[:, 1]), .003), .010, 480)]
@item('dhoti', 'Dhoti', 'legs', 'mc', lambda b: dict(lo=b.knee - .06, hi=b.waist))
def _(b):
    g = b.g; f = legs(b, .014, b.knee - .12 * g, b.waist - .01, .040, .0050, 1, .060); return [S(0, f, .010, 1700), S(1, girdle(b, f, b.waist - .022 * g, .016 * g, .006, 0, .003), .008, 460), M(0, blade([front(f, b.waist - .03 * g) + A([0, .006, 0]), front(f, b.hip - .04 * g) + A([0, .030, 0]), A([0, front(f, b.hip - .04 * g)[1] + .02, b.knee + .10 * g]), A([0, front(f, b.hip - .04 * g)[1] + .01, b.knee - .02 * g])], .050 * g, .014, (0, -.2, b.hip), 8, 8, (.5, .8, 1, .9, .5)))]
@item('skirt', 'Full skirt', 'legs', 'wc', lambda b: dict(lo=0, hi=b.waist))
def _(b):
    g = b.g; f = flare(b, hang(b, .014, .062 * g, .105, b.waist + .016), 12, .050); return [S(0, f, .012, 2300), S(1, edge(f, lambda P: P[:, 2] - .108 * g, .013 * g), .010, 900)]
@item('feather_skirt', 'Fibre skirt', 'legs', 'mwc', lambda b: dict(lo=b.knee + .02, hi=b.waist + .012))
def _(b):
    g = b.g; s = hang(b, .012, b.knee + .02 * g, .040, b.waist); f = flare(b, s, 30, .035); return [S(0, lambda P: f(P) + .010 * np.maximum(0, np.sin(np.arctan2(P[:, 1], P[:, 0]) * 30)) * np.clip((b.knee + .10 * g - P[:, 2]) / .08, 0, 1) * 3, .009, 2100), S(1, girdle(b, flare(b, s, 7, 0), b.waist - .014 * g, .016 * g, .008), .008, 460)]

# ================================================================== feet
@item('shoes', 'Leather shoes', 'feet', 'mwc', lambda b: dict(lo=0, hi=b.An[2] + .03 * b.g))
def _(b): return [S(0, feet(b), .008, 560, FB(b, .25))]
@item('sandals', 'Sandals', 'feet', 'mwc')
def _(b):
    g = b.g; f = feet(b, .04, .003, .008); return [S(0, lambda P: smax(feet(b, .05, .010, .012)(P), P[:, 2] - .014, .002), .007, 420, FB(b, .1)), S(1, lambda P: smax(f(P) - .003, np.minimum(np.abs(P[:, 1] - .060 * g - .4 * (P[:, 2] - .04)) - .008, np.abs(P[:, 1] + .030 * g - .5 * (P[:, 2] - .05)) - .008), .002), .006, 420, FB(b, .2))]
def boots_(b, z, d=.012):
    def f(P):
        D = feet(b, .09, d)(P); g = b.g
        for sd in SIDES: k, an = mir(b.Kn, sd), mir(b.An, sd); m = an + (k - an) * .6 + A([0, -.012, 0]); D = smin(D, smax(smin(rcone(P, an, m, (.036 + d) * g, (.056 + d + .008 * b.fp) * g), rcone(P, m, k, (.056 + d + .008 * b.fp) * g, (.056 + d + .008 * b.fp) * g), .02), P[:, 2] - z, .004), .02)
        return D
    return f
@item('boots', 'Riding boots', 'feet', 'mc', lambda b: dict(lo=0, hi=b.knee))
def _(b): g = b.g; f = boots_(b, b.knee + .035 * g); return [S(0, f, .008, 950, FB(b, b.knee + .1)), S(1, lambda P: smax(f(P) - .009 - .12 * np.maximum(0, P[:, 2] - b.knee + .02), np.maximum(b.knee - .025 * g - P[:, 2], P[:, 2] - b.knee - .042 * g), .003), .008, 420, FB(b, b.knee + .1))]
@item('soft_boots', 'Soft hide boots', 'feet', 'mwc', lambda b: dict(lo=0, hi=b.knee - .12 * b.g))
def _(b): g = b.g; z = b.knee - .10 * g; f = boots_(b, z, .014); return [S(0, lambda P: f(P) + wrinkle(b, P, .002), .009, 850, FB(b, b.knee + .05)), S(1, lambda P: smax(f(P) - .007, np.abs(P[:, 2] - z + .018 * g) - .018 * g, .003), .008, 420, FB(b, b.knee + .05))]

# ================================================================== the body
def tunic_(b, d, sleeve, z, w, pleats=9, amp=.045, gap=None, **k):
    """A garment cut in one from the shoulders to z."""
    f = top(b, d, b.waist - .012, sleeve, **k); s = flare(b, hang(b, d, z, w), pleats, amp, gap); return lambda P: smin(f(P), s(P), .012), f, s
def belt_(b, f, zone=2, metal=3, w=.016): g = b.g; u = girdle(b, f, b.waist, w * g, .006); return [S(zone, u, .008, 480, ((-.35, -.32, b.waist - .06), (.35, .35, b.waist + .06))), S(metal, lambda P: smax(np.abs(np.maximum(np.abs(P[:, 0]) - .012 * g, np.abs(P[:, 2] - b.waist) - .012 * g)) - .0045 * g, np.abs(u(P)) - .006, .002), .0038, 160, ((-.03, 0, b.waist - .03), (.03, .35, b.waist + .03)))]
@item('pelote', 'Wool tunic, belted', 'body', 'mc', lambda b: dict(arm=.80, lo=b.knee + .14 * b.g, hi=9))
def _(b):
    g = b.g; z = b.knee + .10 * g; h, f, s = tunic_(b, .016, .84, z, .045, 11, .05, neck=.008, dip=.022, folds=.0010, puff=.019); zs = np.linspace(b.waist + .05 * g, b.sh - .065 * g, 5); px = b.T[3][1] * .78
    return [S(0, h, .0105, 3000), S(1, edge(h, lambda P: P[:, 2] - z - .012 * g, .010 * g), .009, 620), S(1, lambda P: smax(f(P) - .004, np.maximum(np.abs(P[:, 0]) - .012 * g, np.maximum(-P[:, 1], np.maximum(b.waist - P[:, 2], P[:, 2] - b.sh + .045 * g))), .003), .007, 200), S(0, collar(b, b.sh + .000, b.sh + .036 * g, .013, .010, .006 * g, lean=.16), .006, 320)] \
        + belt_(b, h) + [M(3, ball(front(f, q) + A([0, .004, 0]), A([.0065, .0045, .0065]) * g)) for q in zs] + [S(2, lambda P: smax(ell(P, (-px, front(h, b.waist - .06 * g, -px)[1] + .012, b.waist - .075 * g), A([.038, .024, .044]) * g), P[:, 2] - b.waist + .035 * g, .006), .008, 200)]
@item('doublet', 'Doublet', 'body', 'mc', lambda b: dict(arm=.86, lo=b.hip + .05 * b.g, hi=9))
def _(b):
    g = b.g; h, f, s = tunic_(b, .015, .90, b.hip - .02 * g, .012, 8, .02, neck=.008, dip=.020, folds=.0006, puff=.015); zs = np.linspace(b.waist - .02 * g, b.sh - .055 * g, 8)
    return [S(0, h, .0100, 2600), S(1, edge(h, lambda P: np.maximum(np.abs(P[:, 2] - b.hip - .002), b.arm(P)[1] * 9), .008 * g), .008, 480), S(1, cuff(b, f, .865, .905, .004), .007, 240), S(1, collar(b, b.sh + .000, b.sh + .044 * g, .013, .011, .006 * g, lean=.16), .006, 340)] + [M(3, ball(front(f, q) + A([0, .003, 0]), A([.0060, .0045, .0060]) * g)) for q in zs] + [S(1, lambda P: smax(h(P) - .0045, np.maximum(np.abs(np.abs(P[:, 0]) - .050 * g - .12 * np.maximum(0, P[:, 2] - b.waist)) - .005 * g, np.maximum(-P[:, 1], np.maximum(b.waist + .01 - P[:, 2], P[:, 2] - b.sh + .02 * g))), .002), .0065, 420)]
@item('bodice', 'Laced bodice', 'body', 'wc', lambda b: dict(lo=b.waist - .01, hi=b.chest + .03 * b.g))
def _(b):
    g = b.g; f = top(b, .015, b.waist - .035 * g, None, .048, .088, 0); T = [S(0, f, .009, 1200), S(1, girdle(b, f, b.waist - .022 * g, .013 * g, .004), .008, 420), S(2, lambda P: smax(f(P) - .002, np.maximum(np.abs(P[:, 0]) - (.012 + .10 * np.clip(P[:, 2] - b.waist, 0, .2)) * g, np.maximum(-P[:, 1], np.maximum(b.waist - .005 - P[:, 2], P[:, 2] - b.chest - .045 * g))), .003), .007, 180)]
    for z in np.linspace(b.waist + .025 * g, b.chest + .010 * g, 5):
        x = (.014 + .10 * (z - b.waist)) * g + .008
        for sd in SIDES: p, q = front(f, z, x * sd), front(f, z + .018 * g, -x * sd); T.append(M(3, blade([p + A([0, .004, 0]), (p + q) / 2 + A([0, .009, 0]), q + A([0, .004, 0])], .0028, .0022, (0, 0, z), 4, 4, (1, 1, 1, 1, 1))))
    return T
@item('gown', 'Woman\'s gown', 'body', 'wc', lambda b: dict(arm=.78, lo=0, hi=b.chest + .05 * b.g))
def _(b):
    g = b.g; h, f, s = tunic_(b, .014, .82, .060 * g, .105, 12, .045, neck=.036, dip=.060, folds=.0008, puff=.012, drop=.045); return [S(0, h, .0115, 3400), S(1, edge(h, lambda P: P[:, 2] - .100 * g, .015 * g), .010, 860), S(1, edge(f, lambda P: np.hypot(P[:, 0], (P[:, 1] + .012) * (1 - .25 * np.clip((P[:, 1] + .02 * g) / (.08 * g), 0, 1))) - b.neck_r - (.050 + .010 * b.fp) * g + np.where(P[:, 2] > b.chest, 0, 9), .008 * g, .004), .007, 420), S(1, cuff(b, f, .79, .835, .004), .007, 300), S(2, girdle(b, h, b.waist + .004, .013 * g, .006), .008, 460)]
@item('long_tunic', 'Long tunic', 'body', 'mwc', lambda b: dict(arm=.80, lo=b.knee - .14 * b.g, hi=9))
def _(b):
    g = b.g; z = b.knee - .17 * g; h, f, s = tunic_(b, .018, .84, z, .040, 8, .035, neck=.010, dip=.030, folds=.0012, puff=.020, v=.11); return [S(0, h, .0110, 3000), S(1, edge(h, lambda P: P[:, 2] - z - .014 * g, .012 * g), .010, 700), S(1, cuff(b, f, .79, .85, .004), .007, 260), S(1, lambda P: smax(f(P) - .004, np.maximum(np.abs(np.abs(P[:, 0]) - .45 * np.clip(P[:, 2] - b.sh + .11 * g, 0, .2) - .009 * g) - .007 * g, np.maximum(-P[:, 1], b.sh - .125 * g - P[:, 2])), .003), .007, 240)]
@item('knee_tunic', 'Knee-length tunic', 'body', 'mwc', lambda b: dict(arm=.45, lo=b.knee + .045 * b.g, hi=9))
def _(b):
    g = b.g; z = b.knee + .03 * g; h, f, s = tunic_(b, .015, .50, z, .028, 7, .035, neck=.014, dip=.034, folds=.0012); return [S(0, h, .0105, 2600), S(1, edge(h, lambda P: P[:, 2] - z - .020 * g, .014 * g), .009, 640), S(1, cuff(b, f, .45, .51, .004), .007, 260), S(2, lambda P: smax(f(P) - .003, np.maximum(np.maximum(np.abs(P[:, 0]) - .016 * g, b.chest - .06 * g - P[:, 2]), -P[:, 1]), .003), .008, 200), S(1, edge(f, lambda P: np.hypot(P[:, 0], P[:, 1] + .012) - b.neck_r - .034 * g + np.where(P[:, 2] > b.chest + .03, 0, 9), .008 * g, .004), .007, 360)]
@item('huipil', 'Woven huipil', 'body', 'wc', lambda b: dict(arm=.30, lo=b.hip - .05, hi=9))
def _(b):
    g = b.g; z = b.hip - .13 * g; h, f, s = tunic_(b, .022, .34, z, .020, 5, .020, neck=.022, dip=.030, folds=.0010, puff=.030); T = [S(0, h, .0105, 2400)]
    for q in (0, 1): T.append(S(1 + q, edge(h, lambda P, q=q: P[:, 2] - z - (.014 + .032 * q) * g, .010 * g), .009, 560))
    return T + [S(1, lambda P: smax(f(P) - .003, np.maximum(np.maximum(np.abs(P[:, 0]) - .066 * g, np.abs(P[:, 2] - b.chest - .015 * g) - .048 * g), -P[:, 1]), .003), .008, 200), S(2, lambda P: smax(f(P) - .005, np.maximum(np.abs(np.abs(P[:, 0]) - .058 * g) - .006 * g, np.maximum(np.abs(P[:, 2] - b.chest - .015 * g) - .048 * g, -P[:, 1])), .002), .007, 160)]
@item('wrap_robe', 'Crossed robe', 'body', 'mwc', lambda b: dict(arm=.86, lo=b.An[2] + .05, hi=9))
def _(b):
    g = b.g; h, f, s = tunic_(b, .017, .90, .095 * g, .022, 5, .018, neck=.018, dip=.075, folds=.0008, drop=.125, wide=.050); return [S(0, h, .0115, 3400), S(1, edge(h, lambda P: P[:, 2] - .112 * g, .012 * g), .010, 560), S(1, cuff(b, f, .875, .912, .003), .008, 300)] + crossed(b, h) + [S(1, collar(b, b.sh - .004 * g, b.sh + .034 * g, .026, .020, .006 * g, -.014, .34, .030 * g), .007, 300)]
@item('long_robe', 'Wide-sleeved gown', 'body', 'mwc', lambda b: dict(arm=.90, lo=b.An[2], hi=9))
def _(b):
    g = b.g; h, f, s = tunic_(b, .022, .97, .075 * g, .060, 8, .032, neck=.018, dip=.060, folds=.0010, drop=.200, wide=.060); return [S(0, h, .0120, 3600), S(1, edge(h, lambda P: P[:, 2] - .098 * g, .020 * g), .010, 700), S(1, cuff(b, f, .92, .985, .003), .009, 360)] + crossed(b, h, .020) + [S(1, collar(b, b.sh - .004 * g, b.sh + .036 * g, .028, .022, .007 * g, -.014, .34, .030 * g), .007, 300)]
@item('wrap_jacket', 'Crossed jacket', 'body', 'mwc', lambda b: dict(arm=.86, lo=b.hip - .025 * b.g, hi=9))
def _(b):
    g = b.g; h, f, s = tunic_(b, .015, .92, b.hip - .03 * g, .014, 5, .014, neck=.016, dip=.070, folds=.0012, drop=.040, wide=.046); return [S(0, h, .0105, 2600), S(1, cuff(b, f, .86, .935, .003), .008, 260)] + crossed(b, h, .015) + [S(1, collar(b, b.sh - .004 * g, b.sh + .032 * g, .024, .018, .006 * g, -.014, .34, .030 * g), .007, 300)]
@item('short_jacket', 'Short jacket with ribbon', 'body', 'wc', lambda b: dict(arm=.86, lo=b.chest - .04, hi=9))
def _(b):
    g = b.g; f = top(b, .014, b.chest - .065 * g, .94, neck=.016, dip=.060, folds=.0008, drop=.060, wide=.046); p = front(f, b.chest + .010 * g, .014 * g) + A([0, .008, 0])
    return [S(0, f, .0100, 2000), S(1, cuff(b, f, .86, .955, .003), .008, 260)] + crossed(b, f, .013, z=b.chest - .050 * g) + [M(2, blade([p, p + A([.012 * sd, .012, -.10 * g]), p + A([.020 * sd, .012, -.22 * g - .03 * (sd > 0)])], .013 * g, .003, (0, 0, b.chest), 5, 7, (.6, 1, 1, 1, .8))) for sd in SIDES] + [M(2, blade([p, p + A([-.030 * g, .014, .010]), p + A([-.050 * g, .004, -.012])], .014 * g, .005, (0, 0, b.chest), 5, 6, (.4, 1, 1, .8, .5)))]
@item('high_skirt', 'High-waisted skirt', 'legs', 'wc', lambda b: dict(lo=0, hi=b.chest - .04))
def _(b):
    g = b.g; zt = b.chest - .040 * g; w = b.T[4]; f = flare(b, [(zt, w[1] + .020 * g, w[2] + .032 * g, w[3] + .006), (b.waist, w[1] + .050 * g, w[2] + .058 * g, 0), (b.hip, b.T[1][1] + .075 * g, b.T[1][2] + .085 * g, -.008), (.060 * g, b.T[1][1] + .135 * g, b.T[1][2] + .145 * g, -.010)], 14, .040); return [S(0, f, .012, 2500), S(1, lambda P: smax(np.maximum(f(P) - .005, b.arm(P)[1]), np.abs(P[:, 2] - zt + .018 * g) - .018 * g, .004), .009, 460), S(1, edge(f, lambda P: P[:, 2] - .110 * g, .018 * g), .010, 860)]
@item('side_robe', 'Side-fastened robe', 'body', 'mwc', lambda b: dict(arm=.86, lo=b.An[2] + .05, hi=9))
def _(b):
    g = b.g; h, f, s = tunic_(b, .017, .90, .095 * g, .040, 7, .028, neck=.008, dip=.016, folds=.0008, drop=.060, wide=.050); ln = lambda P: P[:, 2] - (b.sh - .010 * g - 1.15 * np.clip(-P[:, 0], 0, .11 * g) - .15 * g * step(.09 * g, .16 * g, -P[:, 0]))
    return [S(0, h, .0115, 3300), S(1, edge(h, lambda P: P[:, 2] - .112 * g, .014 * g), .010, 640), S(1, cuff(b, f, .84, .912, .003), .008, 280), S(1, lambda P: smax(f(P) - .004, np.maximum(np.abs(ln(P)) - .010 * g, np.maximum(np.maximum(-P[:, 1], P[:, 0] - .02 * g), b.arm(P)[1])), .003), .007, 260), S(1, collar(b, b.sh + .000, b.sh + .034 * g, .012, .010, .005 * g, lean=.16), .006, 320), S(2, girdle(b, h, b.waist - .01 * g, .013 * g, .006), .008, 460)]
@item('kaftan', 'Kaftan', 'over', 'mwc', lambda b: dict(arm=.84, lo=b.An[2] + .10, hi=9, gap=.03))
def _(b):
    g = b.g; z = .150 * g; h, f, s = tunic_(b, .026, .90, z, .060, 8, .035, (.016, .060), neck=.010, dip=.030, folds=.0008, puff=.026); op = lambda P: np.maximum(np.abs(P[:, 0]) - (.012 + .10 * np.maximum(0, P[:, 2] - b.waist)) * g, -P[:, 1]); q = lambda P: smax(h(P), -op(P), .005)
    gw = lambda P: np.abs(P[:, 0]) - np.where(P[:, 2] < b.waist, (.016 + .044 * (b.waist - P[:, 2]) / (b.waist - z)) * g, (.012 + .10 * np.maximum(0, P[:, 2] - b.waist)) * g)
    return [S(0, q, .0115, 3400), S(1, lambda P: smax(h(P) - .004, np.maximum(np.maximum(gw(P) - .018 * g, -gw(P) - .003), -P[:, 1]), .003), .009, 900), S(1, edge(q, lambda P: P[:, 2] - z - .016 * g, .013 * g), .010, 660), S(1, cuff(b, f, .85, .912, .004), .008, 260)] + [M(3, ball(front(h, q_, sd * (.022 * g + .10 * max(0, q_ - b.waist) * g)) + A([0, .005, 0]), A([.012, .005, .0045]) * g)) for q_ in np.linspace(b.waist, b.chest + .03 * g, 5) for sd in SIDES]
@item('parka', 'Fur parka', 'body', 'mwc', lambda b: dict(arm=.90, lo=b.hip - .04, hi=9))
def _(b):
    g = b.g; z = b.hip - .14 * g; h, f, s = tunic_(b, .034, .97, z, .024, 6, .012, neck=.010, dip=.012, folds=.0016, puff=.032, k=.06); fur = lambda P: .0035 * np.sin(P[:, 0] * 190) * np.sin(P[:, 1] * 200) * np.sin(P[:, 2] * 180)
    return [S(0, h, .0110, 2600), S(1, lambda P: smax(h(P) - .012 + fur(P), np.abs(P[:, 2] - z - .022 * g) - .024 * g, .008), .010, 700), S(1, lambda P: cuff(b, f, .90, .985, .012)(P) + fur(P), .009, 300), S(1, lambda P: collar(b, b.sh - .012 * g, b.sh + .040 * g, .034, .040, .022 * g, lean=.28)(P) + fur(P), .009, 420), S(2, edge(h, lambda P: P[:, 2] - z - .064 * g, .008 * g), .009, 480)]
@item('hide_tunic', 'Fringed hide tunic', 'body', 'mwc', lambda b: dict(arm=.60, lo=b.knee + .13, hi=9))
def _(b):
    g = b.g; z = b.knee + .05 * g; h, f, s = tunic_(b, .018, .66, z, .026, 5, .018, neck=.016, dip=.036, folds=.0014, puff=.018); fr = lambda P: .5 + .5 * np.sin(np.arctan2(P[:, 1], P[:, 0]) * 34); return [S(0, lambda P: smax(h(P), (z + .055 * g) * (fr(P) < .28) - P[:, 2], .003), .0095, 3000), S(1, edge(h, lambda P: P[:, 2] - z - .072 * g, .008 * g), .009, 560), S(1, edge(f, lambda P: np.maximum(np.abs(P[:, 2] - b.chest - .055 * g), b.arm(P)[1] * 9), .010 * g), .008, 460), S(1, cuff(b, f, .62, .67, .004), .007, 240)]

# ================================================================== round the waist
@item('belt', 'Leather belt', 'waist', 'mwc')
def _(b): return belt_(b, lambda P: b.sdf(P, .05) - .036 * b.g, 0, 1, .017)
@item('sash', 'Sash', 'waist', 'mc', lambda b: dict(lo=b.waist - .03, hi=b.waist + .01))
def _(b):
    g = b.g; f = lambda P: b.sdf(P, .05) - .034 * g; x = -.105 * g; y = front(f, b.waist - .02, x)[1]; return [S(0, girdle(b, f, b.waist - .02, .034 * g, 0, .10, .003), .009, 620), M(0, ball((x, y + .004, b.waist - .03 * g), A([.026, .019, .024]) * g))] + [M(0, blade([(x, y + .010, b.waist - .04 * g), (x + q * .5, y + .024, b.waist - (.05 + l * .4) * g), (x + q * 2, y + .014, b.waist - (.04 + l) * g)], .024 * g, .006, (0, -.4, b.waist), 6, 8, (.6, 1, 1, 1, .8))) for q, l in ((-.012, .21), (.018, .16))]
@item('wide_sash', 'Broad sash', 'waist', 'mwc', lambda b: dict(lo=b.waist - .04, hi=b.waist + .06))
def _(b):
    g = b.g; f = lambda P: b.sdf(P, .06) - .040 * g; return [S(0, girdle(b, f, b.waist + .012 * g, .052 * g, 0), .009, 700), S(1, girdle(b, f, b.waist + .010 * g, .006 * g, .004), .007, 420)] + ([S(0, lambda P: ell(P, (0, -b.T[3][2] - .062 * g, b.waist + .030 * g), A([.080, .030, .062]) * g), .009, 260)] if b.kind == 'woman' else [])
@item('apron', 'Linen apron', 'waist', 'wc', lambda b: {})
def _(b):
    g = b.g; f = flare(b, hang(b, .020, .062 * g, .110, b.waist + .016), 12, .050); return [S(0, lambda P: smax(f(P), np.maximum(np.maximum(np.abs(P[:, 0]) - (.075 + .14 * np.clip(b.waist - P[:, 2], 0, 1)) * g, -P[:, 1]), b.knee - .13 * g - P[:, 2]), .004), .010, 760), S(0, girdle(b, f, b.waist + .002, .010 * g, .003), .008, 420)]

# ================================================================== over all
@item('jerkin', 'Open jerkin', 'over', 'mc', lambda b: dict(lo=b.hip, hi=9, gap=.03))
def _(b): g = b.g; f = top(b, .024, b.hip - .035, None, .012, .06, .0008); return [S(0, lambda P: smax(f(P), -np.maximum(np.abs(P[:, 0]) - .022 * g - .10 * np.abs(P[:, 2] - b.waist - .03), -P[:, 1]), .006), .010, 1500)]
@item('waistcoat', 'Waistcoat', 'body', 'mc', lambda b: dict(lo=b.hip + .02, hi=b.sh + .02))
def _(b): g = b.g; f = top(b, .015, b.hip + .01, None, .010, .05, 0, v=.09); return [S(0, f, .009, 1200)] + [M(3, ball(front(f, z) + A([0, .002, 0]), A([.0062, .0045, .0062]) * g)) for z in np.linspace(b.waist - .02, b.chest + .01, 6)]
@item('coat', 'Sea captain\'s coat', 'over', 'mc', lambda b: dict(arm=.86, lo=b.knee + .04, hi=9, gap=.07))
def _(b):
    g = b.g; f0 = top(b, .024, b.waist - .02, .90, .014, .05, .0008, .012); zb = b.knee - .02; s = flare(b, hang(b, .026, zb, .060, b.waist + .012), 8, .045, (.030, .120)); op = lambda P: np.maximum(np.abs(P[:, 0]) - (.030 + .16 * np.abs(P[:, 2] - b.waist - .02)) * g, -P[:, 1]); f = lambda P: smax(f0(P), -op(P), .006)
    h = lambda P: smin(f(P), s(P), .010); full = lambda P: smin(f0(P), flare_full(P), .010); flare_full = flare(b, hang(b, .026, zb, .060, b.waist + .012), 8, .045); ed = lambda P: np.abs(P[:, 0]) - np.where(P[:, 2] < b.waist, (.030 + .090 * (b.waist - P[:, 2]) / (b.waist - zb)) * g, (.030 + .16 * np.abs(P[:, 2] - b.waist - .02)) * g)
    return [S(0, h, .0110, 3200), S(1, lambda P: smax(full(P) - .004, np.maximum(np.maximum(ed(P) - .016 * g, -ed(P) - .003), np.maximum(-P[:, 1], P[:, 2] - b.sh + .0)), .003), .009, 900), S(1, edge(h, lambda P: P[:, 2] - zb - .012 * g, .011 * g), .010, 620), S(1, cuff(b, f0, .80, .905, .010), .008, 320), S(0, cuff(b, f0, .815, .89, .013), .008, 300), S(0, collar(b, b.sh - .030 * g, b.sh + .056 * g, .026, .028, .007 * g, -.018, .30, .035 * g), .007, 420)] + [M(3, ball(front(f0, z, sd * (.058 + .16 * abs(z - b.waist - .02)) * g) + A([0, .003, 0]), A([.008, .005, .008]) * g)) for z in np.linspace(b.waist + .05, b.chest + .03, 4) for sd in SIDES]
@item('merchant_gown', 'Merchant\'s gown', 'over', 'mc', lambda b: dict(arm=.40, lo=b.knee - .10, hi=9, gap=.05))
def _(b):
    g = b.g; z = b.knee - .13 * g; h, f, s = tunic_(b, .030, .52, z, .060, 8, .045, (.034, .075), neck=.016, dip=.040, folds=.0008, puff=.040); op = lambda P: np.maximum(np.abs(P[:, 0]) - (.034 + .04 * np.maximum(0, P[:, 2] - b.waist)) * g, -P[:, 1]); gw = lambda P: np.abs(P[:, 0]) - np.where(P[:, 2] < b.waist, (.034 + .041 * (b.waist - P[:, 2]) / (b.waist - z)) * g, .036 * g)
    return [S(0, lambda P: smax(h(P), -op(P), .006), .0115, 3200), S(1, lambda P: smax(h(P) - .013, np.maximum(np.maximum(gw(P) - .046 * g, -gw(P) - .004), -P[:, 1]), .005), .010, 1000), S(1, collar(b, b.sh - .022 * g, b.sh + .040 * g, .026, .030, .012 * g, -.018, .30, .036 * g), .008, 360), S(1, cuff(b, f, .46, .535, .010), .009, 280)]
def cape_(b, zb, d=.034, w=.05, gap=(.09, .24), arm=.62):
    """Hung from the shoulders over the arms."""
    g = b.g; sx, sy = b.S[0] + .055 * g, b.T[6][2] + d * g; secs = [(b.sh + .036 * g, b.neck_r + .026 * g, b.neck_r + .022 * g, -.018), (b.sh - .000 * g, sx * .86, sy * 1.02, -.016), (b.sh - .060 * g, sx * 1.12, sy * 1.18, -.016), (b.waist, sx * 1.42 + .02 * b.fp, sy * 1.45 + .03 * b.fp, -.024), (zb, sx * 1.42 + w * g, sy * 1.50 + w * g, -.034)]; return flare(b, secs, 9, .055, gap)
@item('cloak', 'Cloak', 'over', 'mwc', lambda b: dict(arm=.85, lo=b.chest + .03 * b.g, hi=9, gap=.13), soft=True)
def _(b): g = b.g; z = b.knee - .05 * g; f = cape_(b, z); return [S(0, f, .0115, 2700), S(1, lambda P: smax(f(P) - .004, np.minimum(np.abs(P[:, 2] - z - .012 * g) - .011 * g, 9), .003), .010, 620), S(1, collar(b, b.sh + .004 * g, b.sh + .036 * g, .026, .022, .009 * g, -.016, .26), .007, 360), M(3, ball((0, front(collar(b, b.sh + .004 * g, b.sh + .036 * g, .026, .022, .009 * g, -.016, .26), b.sh + .035 * g)[1] + .002, b.sh + .030 * g), A([.013, .006, .013]) * g))]
@item('mantle', 'Knotted mantle', 'over', 'mc', lambda b: dict(arm=.85, lo=b.chest + .03 * b.g, hi=9, gap=.13), soft=True)
def _(b):
    g = b.g; z = b.knee + .05 * g; f = cape_(b, z, .030, .02, (.030, .30)); x = .050 * g; y = front(cape_(b, z, .030, .02), b.sh - .030 * g, x)[1]
    return [S(0, f, .0115, 2500), S(1, edge(f, lambda P: P[:, 2] - z - .020 * g, .016 * g), .010, 620), M(0, ball((0, y + .004, b.sh - .022 * g), A([.040, .020, .022]) * g))] + [M(0, blade([(q * .4, y + .010, b.sh - .03 * g), (q * .8, y + .026, b.sh - .08 * g), (q, y + .020, b.sh - .15 * g)], .018 * g, .006, (0, 0, b.sh - .1), 6, 6)) for q in (.018, -.018)]
@item('poncho', 'Woven poncho', 'over', 'mwc', lambda b: dict(arm=.35, lo=b.waist, hi=9), soft=True)
def _(b):
    g = b.g; z = b.hip - .10 * g; f = cape_(b, z, .032, .0, None); T = [S(0, f, .0115, 2300)]
    for i, y in enumerate((.018, .062, .105)): T.append(S(1 + i % 2, edge(f, lambda P, y=y: P[:, 2] - z - y * g, .012 * g), .010, 560))
    return T + [S(1, lambda P: smax(f(P) - .003, np.maximum(np.abs(P[:, 0]) - .014 * g, z + .13 * g - P[:, 2]), .003), .009, 320)]
@item('sari', 'Draped sari', 'over', 'wc', lambda b: dict(lo=b.An[2] + .05, hi=b.waist))
def _(b):
    g = b.g; s = flare(b, hang(b, .018, .070 * g, .045, b.waist - .004), 10, .035); f = lambda P: b.sdf(P, .055) - .026 * g; dg = lambda P: (P[:, 2] - b.waist - .040 * g - 1.25 * (P[:, 0] * np.where(P[:, 1] > 0, 1, -.35) + .02 * g)) / 1.6; bnd = lambda P: np.maximum(smax(f(P) - wrinkle(b, P * A([1, 1, .8]), .003), np.abs(dg(P) - .02 * g) - .062 * g, .006), np.maximum(b.arm(P)[1] * .6, P[:, 2] - b.sh - .05 * g))
    x = b.S[0] * .62; back = [(x, -.030 * g, b.sh + .035 * g), (x + .010, -.105 * g - .02 * b.fp, b.chest), (x + .020, -.165 * g - .03 * b.fp, b.hip), (x + .016, -.170 * g - .03 * b.fp, b.knee + .12 * g)]
    return [S(0, s, .0115, 2200), S(1, edge(s, lambda P: P[:, 2] - .100 * g, .018 * g), .010, 700), S(0, bnd, .0095, 900), S(1, lambda P: smax(bnd(P) - .003, np.abs(dg(P) + .032 * g) - .008 * g, .002), .008, 420), M(0, blade(back, .068 * g, .010, (x, .2, b.chest), 8, 10, (1, 1, 1, 1, 1))), M(1, blade([A(p) + A([0, -.008, 0]) for p in back[2:]], .070 * g, .008, (x, .2, b.chest), 8, 4, (0, 0, .2, 1, 1)))]
@item('shawl', 'Shawl', 'over', 'wc', lambda b: dict(arm=.30, lo=b.chest + .03 * b.g, hi=9, gap=.09), soft=True)
def _(b): g = b.g; z = b.waist - .02 * g; f = cape_(b, z, .030, .0, (.012, .15)); return [S(0, f, .0105, 1700), S(1, edge(f, lambda P: P[:, 2] - z - .014 * g, .012 * g), .009, 520)]

# ------------------------------------------------------------------ Stage 2.22: what people wear at sea
@item('slops', 'Seaman\'s slops', 'legs', 'mc', lambda b: dict(lo=b.knee - .02, hi=b.waist))
def _(b): g = b.g; f = legs(b, .014, b.knee - .11 * g, None, .086, .0060); return [S(0, f, .010, 1700), S(1, edge(f, lambda P: P[:, 2] - b.knee + .092 * g, .010 * g, .003), .008, 520)]
@item('calf_trousers', 'Rolled trousers', 'legs', 'mc', lambda b: dict(lo=b.knee - .10 * b.g, hi=b.waist))
def _(b): g = b.g; z = b.knee - .19 * g; f = legs(b, .012, z, None, .026, .0028); return [S(0, f, .010, 1500), S(1, lambda P: smax(f(P) - .010 - wrinkle(b, P * A([.5, .5, 2.]), .002), np.abs(P[:, 2] - z - .026 * g) - .024 * g, .006), .008, 620)]
@item('breechcloth', 'Breechcloth', 'legs', 'mc', lambda b: dict(lo=b.hip - .10 * b.g, hi=b.hip + .070 * b.g))
def _(b):
    g = b.g; f = lambda P: b.sdf(P, .03) - .011 * g; w = b.hip + .085 * g; base = lambda P: np.maximum(smax(f(P) + wrinkle(b, P, .002), np.maximum(P[:, 2] - w, b.hip - .105 * g + .22 * np.maximum(0, np.abs(P[:, 0]) - .03) - P[:, 2]), .004), b.arm(P)[1]); return [S(0, base, .009, 1100), S(1, girdle(b, f, w - .012 * g, .013 * g, .005, 0, .002), .008, 420)]
@item('sea_smock', 'Hooded sea smock', 'body', 'mc', lambda b: dict(arm=.86, lo=b.knee + .20 * b.g, hi=9))
def _(b):
    g = b.g; z = b.knee + .15 * g; h, f, s = tunic_(b, .021, .92, z, .040, 7, .040, neck=.014, dip=.030, folds=.0022, puff=.024, v=.10); y = -(b.T[7][2] if len(b.T) > 7 else .07) - .030 * g; r = b.neck_r + .036 * g
    hood = lambda P: smin(np.hypot(np.hypot(P[:, 0], (P[:, 1] + .014) * .95) - r, (P[:, 2] - b.sh - .010 * g + .20 * P[:, 1]) * .8) - .019 * g, ell(P, (0, y - .022 * g, b.sh - .040 * g), A([.078, .036, .088]) * g), .04)
    return [S(0, h, .0105, 2900), S(1, edge(h, lambda P: P[:, 2] - z - .012 * g, .009 * g), .009, 600), S(0, cuff(b, f, .86, .925, .006), .008, 260), S(0, lambda P: smax(hood(P) + wrinkle(b, P, .002), -np.maximum(np.abs(P[:, 0]) - .030 * g, -P[:, 1]), .008), .008, 900)]
@item('leather_apron', 'Leather apron', 'waist', 'm', lambda b: {})
def _(b):
    g = b.g; f = flare(b, hang(b, .040, b.knee + .02 * g, .040, b.waist + .016), 5, .02); u = lambda P: b.sdf(P, .06) - .036 * g; T = b.chest + .070 * g
    return [S(0, lambda P: smax(f(P), np.maximum(np.maximum(np.abs(P[:, 0]) - .150 * g, .02 - P[:, 1]), b.knee + .03 * g - P[:, 2]), .006), .010, 700), S(0, lambda P: smax(u(P), np.maximum(np.maximum(np.abs(P[:, 0]) - (.135 - .30 * np.clip(P[:, 2] - b.waist, 0, .2)) * g, -P[:, 1]), np.maximum(b.waist - .01 - P[:, 2], P[:, 2] - T)), .005), .009, 420), S(1, girdle(b, lambda P: b.sdf(P, .05) - .037 * g, b.waist + .002, .011 * g, .004), .008, 440),
            S(1, lambda P: smax(np.maximum(u(P), P[:, 2] - b.sh - .05 * g), np.maximum(np.abs(np.abs(P[:, 0]) - .078 * g) - .009 * g, np.maximum(T - .01 - P[:, 2], .02 - P[:, 1])), .003), .008, 200)]
@item('sleeveless_jacket', 'Sleeveless crossed jacket', 'body', 'mc', lambda b: dict(lo=b.hip - .02 * b.g, hi=9))
def _(b):
    g = b.g; h, f, s = tunic_(b, .016, None, b.hip - .05 * g, .016, 5, .014, neck=.018, dip=.070, folds=.0012); return [S(0, h, .0105, 1900), S(1, edge(h, lambda P: P[:, 2] - b.hip + .040 * g, .008 * g), .008, 420)] + crossed(b, h, .015) + [S(1, collar(b, b.sh - .004 * g, b.sh + .032 * g, .024, .018, .006 * g, -.014, .34, .030 * g), .007, 300)]
@item('brigandine', 'Brigandine', 'over', 'm', lambda b: dict(lo=b.hip + .02, hi=9))
def _(b):
    g = b.g; h, f, s = tunic_(b, .026, None, b.hip - .055 * g, .014, 5, .008, neck=.012, dip=.030, folds=0); T = [S(0, h, .0105, 1900), S(2, edge(h, lambda P: P[:, 2] - b.hip + .046 * g, .008 * g), .008, 420), S(2, lambda P: smax(h(P) - .003, np.maximum(np.abs(P[:, 0]) - .007 * g, -P[:, 1]), .003), .007, 180)]
    for i, z in enumerate(np.linspace(b.hip - .012 * g, b.chest + .035 * g, 8)):
        for x in (.030, .068, .106): T += [M(1, ball(front(h, z, sd * (x + .010 * (i % 2)) * g) + A([0, .001, 0]), A([.0046, .0036, .0046]) * g)) for sd in SIDES]
    return T
@item('breastplate', 'Breastplate', 'over', 'm', lambda b: dict(lo=b.waist - .01, hi=b.sh - .05 * b.g))
def _(b):
    g = b.g; f = top(b, .028, b.waist - .015 * g, None, .030, .055, 0, k=.070); keel = lambda P: f(P) - .016 * g * np.exp(-np.abs(P[:, 0]) / (.045 * g)) * (P[:, 1] > 0) * np.clip((b.sh - .05 * g - P[:, 2]) / (.10 * g), 0, 1); s = flare(b, hang(b, .034, b.hip - .02 * g, .040, b.waist + .010), 5, 0)
    lam = lambda i: lambda P: smax(s(P) - .004 * (i % 2) * g, np.abs(P[:, 2] - b.waist + (.012 + .034 * i) * g) - .019 * g, .003)
    return [S(0, keel, .0090, 1700), S(1, edge(f, lambda P: np.maximum(np.abs(P[:, 2] - b.waist + .004 * g), 0), .006 * g, .006), .007, 380)] + [S(0, lam(i), .009, 460) for i in range(3)]
@item('quilted_coat', 'Quilted armour', 'over', 'm', lambda b: dict(arm=.10, lo=b.knee + .22 * b.g, hi=9))
def _(b):
    g = b.g; z = b.knee + .17 * g; h, f, s = tunic_(b, .030, None, z, .030, 5, .010, neck=.012, dip=.026, folds=0); q = lambda P: h(P) + .0100 * (1 - np.abs(np.sin(np.arctan2(P[:, 1], P[:, 0]) * 11))) ** 3 * (np.abs(P[:, 0]) > .01 * g)
    return [S(0, q, .0092, 3000), S(1, edge(h, lambda P: P[:, 2] - z - .010 * g, .012 * g), .009, 560), S(1, lambda P: smax(h(P) - .003, np.maximum(np.abs(P[:, 0]) - .012 * g, -P[:, 1]), .003), .008, 260), S(1, collar(b, b.sh - .002 * g, b.sh + .036 * g, .016, .014, .008 * g, lean=.16), .006, 320), S(2, girdle(b, h, b.waist, .020 * g, .006, 0, .002), .008, 460)]
@item('rain_cape', 'Straw rain cape', 'over', 'm', lambda b: dict(arm=.60, lo=b.waist + .04, hi=9, gap=.09), soft=True)
def _(b):
    g = b.g; T = []
    for i, (z, d) in enumerate(((b.hip - .10 * g, .030), (b.chest - .03 * g, .046))):
        f = cape_(b, z, d, .0, (.020, .13)); T.append(S(0, lambda P, f=f, z=z: f(P) + (.007 + .012 * np.clip((z + .10 * g - P[:, 2]) / (.10 * g), 0, 1)) * np.abs(np.sin(np.arctan2(P[:, 1] + .02, P[:, 0]) * 26)), .0092, 2300 - 700 * i))
    return T + [S(1, collar(b, b.sh + .004 * g, b.sh + .040 * g, .028, .024, .010 * g, -.016, .26), .007, 360)]

# ================================================================== round the neck
@item('neckcloth', 'Neckcloth', 'neck', 'mc')
def _(b): g = b.g; f = collar(b, b.sh + .008, b.sh + .046 * g, .014, .011, .010 * g); y = front(f, b.sh + .035 * g)[1]; return [S(0, lambda P: f(P) + wrinkle(b, P * 1.4, .003), .0065, 420), M(0, blade([(0, y - .004, b.sh + .018), (.004, y + .022 * g, b.sh - .03 * g), (-.002, y + .036 * g, b.sh - .095 * g)], .024 * g, .008, (0, 0, b.sh - .1), 6, 6))]
def string_(b, drop, n, r, zones, out=.030, r2=None):
    f = lambda P: b.sdf(P, .045) - out * b.g; g = b.g; T = []
    for i in range(n):
        t = i / n * 2 * np.pi; x = np.sin(t) * (b.neck_r + .040 * g); fr = .5 + .5 * np.cos(t); z = b.sh + .022 * g - (drop + .030) * g * fr ** 1.6; y = front(f, z, x)[1] if fr > .42 else -.018 + np.cos(t) * (b.neck_r + .034 * g); T.append(M(zones[i % len(zones)], ball((x, y + .002, z), (r2 if r2 is not None and i == 0 else r) * g)))
    return T
@item('beads', 'String of beads', 'neck', 'mwc')
def _(b): return string_(b, .055, 30, .0082, (0, 0, 1))
@item('shell_collar', 'Shell necklace', 'neck', 'mwc')
def _(b): return string_(b, .040, 24, A([.0085, .006, .013]), (0,)) + string_(b, .075, 26, A([.0085, .006, .013]), (1, 0))
@item('gold_chain', 'Gold chain and medal', 'neck', 'mwc')
def _(b): return string_(b, .120, 40, .0058, (0,), .040, A([.017, .006, .017]))
@item('broad_collar', 'Broad feathered collar', 'neck', 'mwc')
def _(b):
    f = lambda P: b.sdf(P, .06) - .032 * b.g; g = b.g; r = lambda P: np.hypot(P[:, 0], P[:, 1] + .012) - b.neck_r; ok = lambda P: np.maximum(b.chest - .02 - P[:, 2], 0) * 9; return [S(i, lambda P, i=i: smax(f(P) - .003 * i, np.abs(r(P) - (.028 + .030 * i) * g) - .017 * g + ok(P), .003), .009, 620) for i in range(3)]

# ================================================================== the head
q_ = lambda b, P: (P - b.hc) / b.hs
@item('barrete', 'Flat wool cap', 'head', 'mc', hat='brim')
def _(b): Q = lambda P: turn(P, b.hc + A([0, -.018, .072]) * b.hs, -.12, .10) / b.hs; return [S(0, lambda P: smin(ell(Q(P), (.008, -.008, .036), (.128, .132, .046)), loft(Q(P), [(-.012, .098, .115, 0), (.03, .100, .117, 0)], 2), .02) * b.hs, .008, 700, HB(b)), S(1, lambda P: loft(Q(P), [(-.020, .101, .1185, 0), (.012, .102, .1195, 0)], 2) * b.hs, .007, 380, HB(b))]
@item('bonnet', 'Sailor\'s knitted cap', 'head', 'mc', hat='brim')
def _(b): Q = lambda P: turn(P, b.hc + A([0, -.016, .050]) * b.hs, -.22) / b.hs; return [S(0, lambda P: smin(smin(ell(Q(P), (0, 0, .012), (.100, .118, .092)), ell(Q(P), (-.02, -.055, .085), (.052, .055, .044)), .05), ell(Q(P), (-.045, -.10, .085), (.034, .036, .030)), .035) * b.hs, .008, 760, HB(b)), S(1, lambda P: loft(Q(P), [(-.012, .1025, .1205, 0), (.016, .104, .122, 0)], 2) * b.hs, .007, 380, HB(b))]
@item('kerchief', 'Linen kerchief', 'head', 'wc', hat='full')
def _(b):
    fc = lambda P: smin(ell(q_(b, P), (0, -.020, .030), (.097, .118, .106)), ell(q_(b, P), (0, -.085, -.050), (.070, .052, .058)), .06); return [S(0, lambda P: smax(fc(P) - .003 * np.sin(q_(b, P)[:, 2] * 60 + 14 * np.abs(q_(b, P)[:, 0])), q_(b, P)[:, 1] * .80 - (q_(b, P)[:, 2] * .72 + .029), .006) * b.hs, .008, 950, HB(b))] + [M(0, blade([b.hc + A(p) * b.hs for p in ((sd * .01, -.128, -.075), (sd * .030, -.143, -.115), (sd * .034, -.123, -.180))], .026 * b.hs, .006, b.hc)) for sd in SIDES]
def hat_(b, c, crown, r, up=lambda x, y: 0 * x, t=.0055, tilt=-.10, roll=.0, h=.0085, tris=1700, round_=0.):
    """A crown on a brim r wide, bent by up(x, y)."""
    Q = lambda P: turn(P, b.hc + A(c) * b.hs, tilt, roll) / b.hs
    def f(P):
        q = Q(P); rr = np.hypot(q[:, 0], q[:, 1] * .95); br = smax(np.abs(q[:, 2] - up(q[:, 0], q[:, 1])) - t, rr - r, .004); top_ = crown[-1][0]; return smin(br, smin(loft(q, crown, 2.15), ell(q, (0, 0, top_ - .004), (crown[-1][1], crown[-1][2], .016 + round_)), .015), .012) * b.hs
    return S(0, f, h, tris, HB(b, r + .06)), Q
@item('plumed_hat', 'Plumed hat', 'head', 'mc', hat='brim')
def _(b):
    p, Q = hat_(b, (0, -.014, .070), [(-.012, .100, .117, 0), (.05, .097, .113, 0), (.095, .092, .106, -.002)], .232, lambda x, y: .55 * np.maximum(0, np.abs(x) - .10) ** 1.25 * (1 + .7 * (x < 0)) - .10 * np.maximum(0, y - .1), roll=.06); w = lambda q: b.hc + (A([0, -.014, .070]) + A(q)) * b.hs
    return [p, S(1, lambda P: loft(Q(P), [(.006, .1025, .1195, 0), (.026, .1015, .1185, 0)], 2.2) * b.hs, .007, 380, HB(b))] + [M(2, blade([w((-.098, .03, .03)), w((-.150 + dx, -.03, .115)), w((-.165 + dx, -.14 * l, .150)), w((-.13 + dx * 1.6, -.27 * l, .085))], wd * b.hs, .010, b.hc, 6, 9)) for dx, l, wd in ((0, 1, .040), (.02, .86, .034), (-.022, .8, .030))]
@item('felt_hat', 'Broad felt hat', 'head', 'mwc', hat='brim')
def _(b): p, Q = hat_(b, (0, -.014, .068), [(-.012, .100, .117, 0), (.05, .094, .110, 0), (.075, .086, .100, 0)], .185, lambda x, y: .25 * np.maximum(0, np.abs(x) - .09) - .16 * np.maximum(0, np.abs(y) - .1), round_=.022); return [p, S(1, lambda P: loft(Q(P), [(.006, .1025, .1195, 0), (.024, .1005, .1175, 0)], 2.15) * b.hs, .007, 380, HB(b))]
@item('straw_hat', 'Woven conical hat', 'head', 'mwc', hat='brim')
def _(b):
    def f(P): q = turn(P, b.hc + A([0, -.012, .062]) * b.hs, -.08) / b.hs; r = np.hypot(q[:, 0], q[:, 1]); return smax(np.abs(q[:, 2] - .108 + .50 * r + .0015 * np.sin(r * 330)) * .894 - .0050, r - .232, .003) * b.hs
    return [S(0, f, .0090, 1500, HB(b, .30)), S(1, lambda P: smax(f(P) - .003, np.abs(np.hypot(P[:, 0], P[:, 1]) / b.hs - .226) * b.hs - .007, .002), .009, 640, HB(b, .30)), S(1, collar(b, b.chin - .012, b.chin + .001, .006, .006, .0035, .02, 0), .006, 220)]
@item('turban', 'Turban', 'head', 'mc', hat='full')
def _(b):
    Q = lambda P: turn(P, b.hc + A([0, -.016, .058]) * b.hs, -.16) / b.hs
    def f(P): q = Q(P); th = np.arctan2(q[:, 1], q[:, 0]); D = np.minimum(smin(ell(q, (0, 0, .020), (.122, .134, .062)), ell(q, (0, -.006, .062), (.092, .102, .050)), .02), 9); return (D + .0055 * np.abs(np.sin((q[:, 2] + .035 * np.cos(th)) * 78))) * b.hs
    return [S(0, f, .0078, 1700, HB(b)), S(1, lambda P: ell(Q(P), (0, -.004, .070), (.062, .070, .066)) * b.hs, .008, 300, HB(b)), M(1, ball(b.hc + A([0, .122, .078]) * b.hs, A([.011, .006, .015]) * b.hs))]
@item('skullcap', 'Round cap', 'head', 'mwc', hat='brim')
def _(b): Q = lambda P: turn(P, b.hc + A([0, -.018, .060]) * b.hs, -.14) / b.hs; return [S(0, lambda P: smin(loft(Q(P), [(-.012, .0985, .116, 0), (.050, .090, .106, 0)], 2), ell(Q(P), (0, 0, .048), (.090, .106, .012)), .008) * b.hs, .008, 560, HB(b)), S(1, lambda P: loft(Q(P), [(-.016, .1010, .1185, 0), (.006, .1005, .118, 0)], 2) * b.hs, .007, 380, HB(b))]
@item('tall_cap', 'Tall black cap', 'head', 'mc', hat='brim')
def _(b): Q = lambda P: turn(P, b.hc + A([0, -.022, .066]) * b.hs, -.16) / b.hs; return [S(0, lambda P: smin(loft(Q(P), [(-.012, .0985, .1160, 0), (.045, .0975, .114, -.004)], 2.4), loft(Q(P), [(.030, .078, .072, -.036), (.120, .072, .058, -.046)], 3), .018) * b.hs, .008, 700, HB(b)), S(1, lambda P: loft(Q(P), [(-.016, .1005, .1185, 0), (.004, .1000, .1180, 0)], 2.3) * b.hs, .007, 360, HB(b))]
@item('horsehair_hat', 'Horsehair hat', 'head', 'mc', hat='brim')
def _(b): p, Q = hat_(b, (0, -.018, .084), [(-.030, .092, .108, 0), (.02, .078, .090, 0), (.120, .068, .078, 0)], .205, lambda x, y: -.012 * ((x * x + y * y) / .04), t=.0040, tilt=-.06, tris=1500); return [p, S(1, collar(b, b.chin - .012, b.chin + .001, .006, .006, .0035, .02, 0), .006, 220)]
@item('veil', 'Head veil', 'head', 'wc', hat='full')
def _(b):
    g = b.g; hs = b.hs; zc = b.hc[2] / 1.
    def f(P):
        q = q_(b, P); H = ell(q, (0, -.018, .030), (.099, .121, .109)) * hs; N = loft(P, [(b.sh - .085 * g, b.S[0] * 1.02, b.T[6][2] + .040 * g, -.020), (b.sh + .000, b.S[0] * .86, b.T[7][2] + .030 * g, -.020), (b.sh + .050 * g, .086 * hs, .092 * hs, -.020), (b.hc[2] - .03 * hs, .092 * hs, .104 * hs, -.014)], 2.1); D = smin(H, N, .03) - .0035 * np.sin(q[:, 2] * 52 + 16 * np.abs(q[:, 0])) * hs
        return smax(D, -np.maximum(ell(q, (0, .115, -.030), (.066, .085, .100)) * hs, b.chin - .035 - P[:, 2]), .006)
    return [S(0, f, .0092, 1900, (A([-.26, -.26, b.sh - .1 * g]), A([.26, .26, b.H + .06])))]
@item('fur_hood', 'Fur hood', 'head', 'mwc', hat='full')
def _(b):
    hs = b.hs; fur = lambda P: .0035 * np.sin(P[:, 0] * 190) * np.sin(P[:, 1] * 200) * np.sin(P[:, 2] * 180); fc = lambda P: smin(ell(q_(b, P), (0, -.022, .026), (.108, .128, .116)), ell(q_(b, P), (0, -.020, -.080), (.088, .090, .080)), .05) * hs; pl = lambda P: (q_(b, P)[:, 1] * .95 - .046 - .10 * q_(b, P)[:, 2]) * hs
    return [S(0, lambda P: smax(smax(fc(P), pl(P), .006), -ell(q_(b, P), (0, .06, -.022), (.070, .12, .092)) * hs, .006), .0088, 1100, HB(b)), S(1, lambda P: smax(fc(P) - .012, np.abs(pl(P)) - .018, .010) + fur(P) if False else smax(smax(fc(P) - .014 * hs, np.abs(pl(P)) - .018 * hs, .008), -ell(q_(b, P), (0, .06, -.022), (.071, .12, .093)) * hs, .006) + fur(P), .0085, 900, HB(b))]
@item('fur_hat', 'Fur-trimmed hat', 'head', 'mwc', hat='brim')
def _(b): hs = b.hs; fur = lambda P: .0035 * np.sin(P[:, 0] * 190) * np.sin(P[:, 1] * 200) * np.sin(P[:, 2] * 180); Q = lambda P: turn(P, b.hc + A([0, -.018, .060]) * hs, -.12) / hs; return [S(0, lambda P: smin(ell(Q(P), (0, 0, .040), (.098, .112, .070)), ell(Q(P), (0, -.01, .105), (.045, .050, .035)), .04) * hs, .008, 560, HB(b)), S(1, lambda P: loft(Q(P), [(-.018, .108, .126, 0), (.010, .116, .134, 0), (.038, .108, .126, 0)], 2) * hs + fur(P), .008, 720, HB(b))]
@item('headband', 'Woven headband', 'head', 'mwc')
def _(b): return [S(0, lambda P: smax(ell(q_(b, P), (0, -.015, .033), (.1080, .1260, .1200)), np.abs(q_(b, P)[:, 2] - .046 - .22 * q_(b, P)[:, 1] * -.4) - .0105, .003) * b.hs, .0070, 420, HB(b))]
@item('feather_band', 'Feathered headband', 'head', 'mwc')
def _(b):
    hs = b.hs; T = [S(0, lambda P: smax(ell(q_(b, P), (0, -.015, .033), (.1080, .1260, .1200)), np.abs(q_(b, P)[:, 2] - .046 + .09 * q_(b, P)[:, 1]) - .0105, .003) * hs, .0070, 420, HB(b))]
    for i in range(7): u = i / 6 * 2 - 1; a = np.radians(270 + u * 62); p = A([np.cos(a) * .106, np.sin(a) * .124 - .015, .056]); o = A([np.cos(a) * .35, np.sin(a) * .45, 1.]); l = .150 - .045 * abs(u); T.append(M(1 + i % 2, blade([b.hc + (p + o * l * t + A([0, -.03 * t * t, 0])) * hs for t in (0, .35, .7, 1)], .0165 * hs, .004, b.hc + A([0, 0, .1]) * hs, 5, 7, (.45, .9, 1, .85, .1))))
    return T
@item('feather_crown', 'Feather crown', 'head', 'mc')
def _(b):
    hs = b.hs; T = [S(0, lambda P: smax(ell(q_(b, P), (0, -.015, .033), (.1090, .1270, .1210)), np.abs(q_(b, P)[:, 2] - .048 + .09 * q_(b, P)[:, 1]) - .0125, .003) * hs, .0070, 440, HB(b))]
    for i in range(16): a = np.radians(90 + (i / 15 * 2 - 1) * 170); p = A([np.cos(a) * .106, np.sin(a) * .124 - .015, .056]); o = A([np.cos(a) * .42, np.sin(a) * .42, 1.]); T.append(M(1 + i % 3, blade([b.hc + (p + o * (.120 + .02 * (i % 2)) * t) * hs for t in (0, .35, .7, 1)], .0180 * hs, .004, b.hc + A([0, 0, .1]) * hs, 5, 6, (.5, .95, 1, .85, .15))))
    return T

# ------------------------------------------------------------------ Stage 2.22: at sea: round the neck and on the head
@item('whistle', 'Boatswain\'s whistle', 'neck', 'mc')
def _(b):
    T = string_(b, .125, 38, .0040, (0,), .046); g = b.g; p = front(lambda P: b.sdf(P, .045) - .046 * g, b.sh - .135 * g) + A([0, .006, 0]); return T + [M(1, blade([p, p + A([.004, .003, -.030 * g]), p + A([-.002, .003, -.062 * g])], .0062 * g, .0060 * g, (0, 0, b.chest), 6, 6, (.8, 1, 1, .9, .6))), M(1, ball(p + A([.006, .004, -.066 * g]), .0095 * g))]
@item('powder_horn', 'Powder horn', 'neck', 'mc')
def _(b):
    g = b.g; f = lambda P: b.sdf(P, .06) - .040 * g; ln = lambda P: (P[:, 2] - b.waist - .02 * g - 1.12 * (P[:, 0] + .150 * g)) / 1.5; x = -b.T[3][1] - .058 * g; z = b.waist - .055 * g
    return [S(0, lambda P: smax(f(P), np.maximum(np.abs(ln(P)) - .013 * g, np.maximum(b.arm(P)[1] * .6, b.waist - .06 * g - P[:, 2])), .003), .0085, 760), M(1, blade([(x, .055 * g, z + .060 * g), (x - .008, .030 * g, z - .002), (x - .006, -.030 * g, z - .028 * g), (x + .004, -.085 * g, z - .012 * g)], .026 * g, .024 * g, (0, 0, z), 8, 9, (.25, .55, .8, 1, .95))), M(2, ball((x, .060 * g, z + .066 * g), .0085 * g))]
@item('hood', 'Woollen hood', 'head', 'mc', hat='full')
def _(b):
    g = b.g; hs = b.hs; hd = lambda P: smin(ell(q_(b, P), (0, -.024, .026), (.107, .128, .114)), ell(q_(b, P), (0, -.105, .060), (.040, .070, .050)), .05) * hs; N = lambda P: loft(P, [(b.sh - .075 * g, b.S[0] * 1.10, b.T[6][2] + .052 * g, -.018), (b.sh + .005, b.S[0] * .90, b.T[7][2] + .040 * g, -.018), (b.sh + .050 * g, .092 * hs, .098 * hs, -.016), (b.hc[2] - .03 * hs, .098 * hs, .110 * hs, -.014)], 2.1)
    f = lambda P: smax(smin(hd(P), N(P), .035) - .0030 * np.sin(q_(b, P)[:, 2] * 48 + 12 * np.abs(q_(b, P)[:, 0])) * hs, -np.maximum(ell(q_(b, P), (0, .118, -.026), (.068, .090, .092)) * hs, b.chin - .020 - P[:, 2]), .006)
    return [S(0, f, .0092, 1700, (A([-.28, -.28, b.sh - .1 * g]), A([.28, .28, b.H + .06]))), S(1, lambda P: smax(N(P) - .004, np.abs(P[:, 2] - b.sh + .064 * g) - .010 * g, .003), .009, 480, (A([-.28, -.28, b.sh - .1 * g]), A([.28, .28, b.H + .06])))]
@item('thrum_cap', 'Thrummed cap', 'head', 'mc', hat='brim')
def _(b): Q = lambda P: turn(P, b.hc + A([0, -.016, .052]) * b.hs, -.18) / b.hs; sh = lambda P: .0040 * np.sin(P[:, 0] * 210) * np.sin(P[:, 1] * 200) * np.sin(P[:, 2] * 170); return [S(0, lambda P: smin(ell(Q(P), (0, 0, .018), (.106, .124, .096)), ell(Q(P), (0, -.02, .100), (.030, .032, .030)), .04) * b.hs + sh(P), .0078, 1000, HB(b)), S(1, lambda P: loft(Q(P), [(-.016, .108, .126, 0), (.018, .110, .128, 0)], 2) * b.hs + sh(P), .0078, 560, HB(b))]
@item('head_wrap', 'Knotted headcloth', 'head', 'mc', hat='brim')
def _(b):
    Q = lambda P: turn(P, b.hc + A([0, -.018, .054]) * b.hs, -.20) / b.hs; w = lambda q: b.hc + A(q) * b.hs
    return [S(0, lambda P: (smin(ell(Q(P), (0, 0, .010), (.100, .118, .088)), loft(Q(P), [(-.018, .101, .119, 0), (.010, .103, .121, 0)], 2), .010) + .0022 * np.sin(Q(P)[:, 2] * 90 + 7 * Q(P)[:, 0] * 10)) * b.hs, .0078, 760, HB(b)), S(1, lambda P: smax((loft(Q(P), [(-.018, .1035, .1215, 0), (.004, .1050, .1230, 0)], 2)) * b.hs, -9 * np.ones(len(P)), .002), .0072, 420, HB(b)), M(0, ball(w((.012, -.142, .024)), A([.024, .017, .019]) * b.hs))] + [M(0, blade([w((.012, -.146, .020)), w((sd * .030, -.158, -.018)), w((sd * .040, -.146, -.070 - .02 * (sd > 0)))], .019 * b.hs, .006, b.hc, 6, 6)) for sd in SIDES]
@item('kettle_hat', 'Iron hat', 'head', 'm', hat='brim')
def _(b): p, Q = hat_(b, (0, -.014, .062), [(-.012, .102, .119, 0), (.045, .094, .110, 0), (.085, .066, .080, 0), (.112, .026, .036, 0)], .162, lambda x, y: -.42 * np.maximum(0, np.hypot(x, y * .95) - .105), t=.0045, tilt=-.10, h=.0080, tris=1700); return [p, S(1, lambda P: smax(np.abs(np.hypot(Q(P)[:, 0], Q(P)[:, 1] * .95) - .158) * b.hs - .006, np.abs(Q(P)[:, 2] + .42 * .054) * b.hs - .007, .003), .007, 460, HB(b)), S(2, collar(b, b.chin - .012, b.chin + .001, .006, .006, .0040, .02, 0), .006, 220)]
@item('spired_helm', 'Spired helmet', 'head', 'm', hat='full')
def _(b):
    hs = b.hs; Q = lambda P: turn(P, b.hc + A([0, -.016, .050]) * hs, -.10) / hs; g = b.g; rib = lambda P: .0022 * np.sin(np.arctan2(Q(P)[:, 1], Q(P)[:, 0]) * 14)
    ml = lambda P: smax(np.abs(loft(P, [(b.sh + .015 * g, .118 * hs, .120 * hs, -.020), (b.hc[2] - .02 * hs, .104 * hs, .122 * hs, -.016), (b.hc[2] + .06 * hs, .101 * hs, .119 * hs, -.014)], 2.1)) - .0050, -np.maximum(np.abs(P[:, 0]) - .076 * hs, -P[:, 1] + .02), .004)
    return [S(0, lambda P: (loft(Q(P), [(-.012, .104, .121, 0), (.035, .100, .116, 0), (.085, .066, .076, 0), (.125, .022, .025, 0), (.175, .005, .006, 0)], 2) + rib(P)) * hs, .0075, 1300, HB(b)), S(1, lambda P: loft(Q(P), [(-.018, .1065, .1240, 0), (.008, .1070, .1245, 0)], 2) * hs, .007, 420, HB(b)), S(2, ml, .0080, 800, (A([-.22, -.24, b.sh - .02 * g]), A([.22, .22, b.H])))]
