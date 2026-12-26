"""Stage 2.33: the pictures of the small things. Each region of the world has one sheet of 2048 x 2048 with everything its things are made of: 56 pictures of
256 x 256 (28 the same for all regions, 28 of its own: cloths, carvings, wares, heaps of what is sold), a few kinds of leaves and some 120 plain colours. So a thing of wood, clay,
cloth and iron is still one surface with one material, and costs a single draw however many of it stand about.
    python tools/towns/things/atlas.py [regions...]     -> godot/assets/towns/things/<region>.webp and <region>_n.webp (relief, half the size)
A picture that repeats fills its square one and a half times over, so that a face up to half a repeat wide can always be laid within it."""
import os, sys, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__)); KITS = os.path.join(HERE, '..', 'kits'); sys.path.insert(0, KITS)
OUT = os.path.join(HERE, '..', '..', '..', 'godot', 'assets', 'towns', 'things')
S = 2048; Q = 256; PAD = 8; N = 512
KEEP = {}


def _old():
    """The painters of the buildings' pictures (kits/textures.py), without letting them write anything."""
    src = open(os.path.join(KITS, 'textures.py')).read(); src = src[:src.rindex('main()')]; g = {'__file__': os.path.join(KITS, 'textures.py'), '__name__': 'x'}; exec(compile(src, 'textures.py', 'exec'), g)
    def save(name, rgb, h=None, strength=3.0): KEEP['x'] = (np.clip(np.broadcast_to(rgb, (N, N, 3)), 0, 1).astype(np.float32), None if h is None else (np.asarray(h, np.float32), strength))
    g['save'] = save; return g


O = _old(); X, Y = O['X'], O['Y']; noise, col, mix, nrm, blur = (O[k] for k in ('noise', 'col', 'mix', 'nrm', 'blur')); RS = np.random.RandomState
def old(fn, *a, **k):
    def f(): O[fn]('x', *a, **k); return KEEP['x']
    return f

# ---- colours: sRGB, by name
COLOURS = dict(white=(.92, .90, .85), cream=(.90, .84, .70), black=(.11, .10, .10), dark=(.17, .14, .12), grey=(.52, .51, .49), ash=(.66, .64, .61), charcoal=(.20, .19, .19), red=(.66, .16, .13), crimson=(.50, .08, .12), brick=(.62, .30, .20), orange=(.86, .50, .16), ochre=(.78, .58, .28),
    yellow=(.88, .72, .28), straw=(.84, .74, .48), green=(.26, .44, .28), leafg=(.36, .52, .22), olive=(.42, .44, .22), dgreen=(.16, .30, .20), jade=(.44, .64, .50), turq=(.22, .58, .58), blue=(.20, .34, .56), sky=(.48, .64, .78), navy=(.12, .17, .32), indigo=(.17, .21, .38), purple=(.38, .18, .34), pink=(.84, .54, .54),
    brown=(.42, .28, .18), tan=(.68, .52, .35), dbrown=(.26, .17, .11), bone=(.90, .86, .74), ivory=(.93, .88, .76), shell=(.92, .84, .76), pearl=(.88, .87, .86), spond=(.84, .34, .20), iron=(.27, .27, .28), steel=(.58, .59, .61), tin=(.70, .71, .71), lead=(.48, .49, .52), copper=(.74, .42, .26), bronze=(.56, .41, .22),
    brass=(.80, .62, .28), gold=(.92, .71, .24), silver=(.80, .80, .79), verdi=(.38, .58, .48), terra=(.74, .42, .28), clayr=(.62, .32, .22), clayb=(.36, .24, .18), clayk=(.20, .16, .14), clayy=(.80, .64, .44), clayw=(.86, .80, .70), porc=(.90, .92, .92), celad=(.60, .70, .60), glazeb=(.30, .20, .13), glazeg=(.28, .46, .30), onggi=(.34, .22, .15), wax=(.90, .84, .62), candle=(.94, .90, .78), rope=(.66, .56, .38),
    paper=(.92, .88, .77), parch=(.86, .77, .58), leather=(.44, .27, .16), skin=(.74, .58, .42), fur=(.40, .29, .20), furd=(.22, .17, .13), furw=(.84, .80, .72), flesh=(.76, .40, .34), meat=(.56, .20, .16), fishc=(.62, .68, .72), salmon=(.84, .42, .30), bread=(.74, .50, .26), dough=(.90, .80, .60), cheese=(.90, .76, .42),
    pepper=(.20, .15, .12), clove=(.34, .19, .12), nutmeg=(.52, .34, .20), cinnamon=(.58, .32, .18), turmeric=(.88, .62, .14), saffron=(.86, .44, .10), rice=(.92, .90, .82), millet=(.82, .68, .36), maize=(.90, .70, .24), cacao=(.32, .18, .12), chili=(.72, .14, .08), bean=(.44, .16, .12), salt=(.94, .94, .93), sugar=(.88, .80, .66), coal=(.13, .13, .14), tar=(.09, .08, .08), water=(.28, .50, .56), wine=(.40, .08, .14), beer=(.72, .46, .16), milk=(.95, .93, .87),
    lemon=(.92, .80, .26), apple=(.70, .20, .14), fig=(.34, .18, .30), date=(.40, .22, .12), banana=(.90, .76, .26), melon=(.58, .66, .30), coco=(.44, .32, .20), cocog=(.46, .56, .24), taro=(.46, .34, .28), yam=(.52, .36, .24), squash=(.88, .54, .16), berry=(.30, .10, .24), flower=(.88, .40, .46), lotus=(.90, .66, .70), mari=(.92, .60, .10), sage=(.56, .60, .48), soil=(.32, .23, .16), sand=(.80, .72, .54), laccr=(.60, .10, .08), laccb=(.10, .08, .08), teal=(.12, .38, .40), moss=(.40, .46, .24), rust=(.52, .28, .16), lime=(.90, .89, .86), stonec=(.62, .60, .56), stoned=(.42, .41, .40), scoria=(.52, .22, .16), tuff=(.58, .54, .44), abal=(.44, .62, .66), obsid=(.13, .14, .16), wood_=(.52, .36, .22))
COLOURS = {k: tuple(np.array(v) * min(1, .86 / max(v))) for k, v in COLOURS.items()}; CN = list(COLOURS); assert len(CN) <= 128, len(CN)
def c3(c): return np.array(COLOURS[c] if isinstance(c, str) else c, float)
def px(c): return tuple(int(255 * v) for v in c3(c))


# ---- painters: (rgb N x N x 3, relief or None)
def cloth(c, thread=64, var=.10, seed=1, rib=0.0):
    def f():
        w = .5 + .25 * np.sin(2 * np.pi * X * thread) + .25 * np.sin(2 * np.pi * Y * thread); a = noise(5, seed=seed, oct=4); return col(c3(c), a, var) * (.93 + .12 * w)[..., None], (nrm(w + a * .6), 1.2)
    return f
def speck(c, seed=2, var=.12, dots=None, n=12, st=1.2):
    """Clay, stone, dough: a colour with a grain, and maybe grit in it."""
    def f():
        a = noise(n, seed=seed, oct=5, per=.6); b = noise(90, seed=seed + 3, oct=2); r = col(c3(c), a, var) * (.95 + .10 * b)[..., None]
        if dots: r = mix(r, np.ones((N, N, 3)) * c3(dots), np.clip((b - .70) * 8, 0, 1) * .6)
        return r, (nrm(a + .4 * b), st)
    return f
def heap(cs, n=14, var=.16, long=1.0, seed=3, dark=.34, top=None, st=3.4):
    """Many small things lying together: fruit, beans, shells, fish."""
    def f():
        q = RS(seed); im = np.ones((N, N, 3), np.float32) * c3(cs[0]) * dark; h = np.zeros((N, N), np.float32); yy, xx = np.mgrid[0:N, 0:N].astype(np.float32); r = N / n * .62
        for k in range(int(n * n * 1.9)):
            x, y, t = q.rand() * N, q.rand() * N, q.rand() * math.pi; b = c3(cs[q.randint(len(cs))]) * (1 + var * (q.rand() - .5) * 2); R_ = r * (.82 + .3 * q.rand()); m = int(R_ * max(1, long)) + 2; ii = (np.arange(int(y) - m, int(y) + m + 1)) % N; jj = (np.arange(int(x) - m, int(x) + m + 1)) % N
            dy, dx = np.meshgrid(np.arange(-m, m + 1), np.arange(-m, m + 1), indexing='ij'); u = (dx * math.cos(t) + dy * math.sin(t)) / (R_ * long); v = (-dx * math.sin(t) + dy * math.cos(t)) / R_; d = u * u + v * v; w = d < 1; z = np.sqrt(np.clip(1 - d, 0, 1)); sh = np.clip(.46 + .62 * z - .16 * (dx + dy) / R_ * .5, .3, 1.15); g = np.ix_(ii, jj); p = im[g]; e = b * sh[..., None]
            if top is not None: e = np.where((d < .05)[..., None], c3(top), e)
            p[w] = e[w]; im[g] = p; hh = h[g]; hh[w] = z[w] + k * 1e-4; h[g] = hh
        return np.clip(im, 0, 1), (nrm(h), st)
    return f
def lay(c, c2, rows=9, seed=5, st=2.4):
    """Fishes side by side, heads and tails."""
    def f():
        fy = (Y * rows) % 1 - .5; k = np.floor(Y * rows).astype(int); off = RS(seed).rand(rows)[k % rows]; fx = ((X * 2.0 + off) % 1); w = .46 * np.sin(np.pi * np.clip(fx * 1.18, 0, 1)) ** .6; tail = np.clip((fx - .84) / .16, 0, 1) * .36; w = np.maximum(w, tail); d = np.abs(fy) / np.maximum(w, 1e-3); on = d < 1; z = np.sqrt(np.clip(1 - d * d, 0, 1)); b = c3(c) * (.62 + .5 * z)[..., None]; b = np.where((fy < -.12 * 1)[..., None], c3(c2) * (.7 + .4 * z)[..., None], b)
        b = np.where((np.hypot((fx - .10) * 2.4, fy + .04) < .05)[..., None], (.05, .05, .05), b); return np.where(on[..., None], b, c3(c2) * .30), (nrm(z * on), st)
    return f


class Cv:
    """A drawing board of 1 x 1 on which patterns are laid."""
    def __init__(s, c): s.i = Image.new('RGB', (N, N), px(c)); s.d = ImageDraw.Draw(s.i)
    def r(s, x0, y0, x1, y1, c): s.d.rectangle((x0 * N, y0 * N, x1 * N - 1, y1 * N - 1), fill=px(c))
    def p(s, pts, c): s.d.polygon([(x * N, y * N) for x, y in pts], fill=px(c))
    def l(s, pts, c, w=.01): s.d.line([(x * N, y * N) for x, y in pts], fill=px(c), width=max(1, int(w * N)), joint='curve')
    def o(s, x, y, a, b, c, line=None, w=.01): s.d.ellipse(((x - a) * N, (y - b) * N, (x + a) * N, (y + b) * N), fill=px(c) if c else None, outline=px(line) if line else None, width=max(1, int(w * N)))
    def a(s, x, y, r, t0, t1, c, w=.01): s.d.arc(((x - r) * N, (y - r) * N, (x + r) * N, (y + r) * N), t0, t1, fill=px(c), width=max(1, int(w * N)))
    def text(s, x, y, t, size, c, font='/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc'): s.d.text((x * N, y * N), t, font=ImageFont.truetype(font, int(size * N)), fill=px(c), anchor='mm')
    def out(s, weave_=.10, st=1.0, seed=7, thread=72, age=.10):
        a = np.asarray(s.i, np.float32) / 255; w = .5 + .25 * np.sin(2 * np.pi * X * thread) + .25 * np.sin(2 * np.pi * Y * thread); g = noise(6, seed=seed, oct=5); lum = blur(a.mean(2), .8); return np.clip(a * (1 - weave_ / 2 + weave_ * w)[..., None] * (1 - age + 2 * age * g)[..., None], 0, 1), (nrm(w * weave_ + g * .2 + lum * .3), st)


def motif(v, y0, y1, k, c, n=8, c2=None):
    """A row of one figure across the board, between y0 and y1."""
    h = y1 - y0; m = (y0 + y1) / 2; w = 1 / n; c2 = c2 or c
    for i in range(-1, n + 1):
        x = (i + .5) * w
        if k == 'zig': v.l([(x - w / 2, y1 - h * .15), (x, y0 + h * .15), (x + w / 2, y1 - h * .15)], c, h * .24)
        elif k == 'tri': v.p([(x - w / 2, y1), (x, y0), (x + w / 2, y1)], c)
        elif k == 'dia': v.p([(x - w * .46, m), (x, y0 + h * .06), (x + w * .46, m), (x, y1 - h * .06)], c); v.p([(x - w * .22, m), (x, m - h * .22), (x + w * .22, m), (x, m + h * .22)], c2)
        elif k == 'dot': v.o(x, m, min(w, h) * .32, min(w, h) * .32, c)
        elif k == 'star': [v.p([(x + min(w, h) * .46 * math.cos(t + q), m + min(w, h) * .46 * math.sin(t + q)) for q in (0, math.pi / 2, math.pi, 3 * math.pi / 2)], c) for t in (0, math.pi / 4)]; v.o(x, m, min(w, h) * .15, min(w, h) * .15, c2)
        elif k == 'flower': [v.o(x + min(w, h) * .24 * math.cos(q * math.pi / 3), m + min(w, h) * .24 * math.sin(q * math.pi / 3), min(w, h) * .15, min(w, h) * .15, c) for q in range(6)]; v.o(x, m, min(w, h) * .13, min(w, h) * .13, c2)
        elif k == 'cross': v.r(x - w * .10, y0 + h * .1, x + w * .10, y1 - h * .1, c); v.r(x - w * .36, m - h * .12, x + w * .36, m + h * .12, c)
        elif k == 'step': [v.r(x - w * (.48 - .16 * q), y1 - h * (q + 1) / 3, x + w * (.48 - .16 * q), y1 - h * q / 3, c) for q in range(3)]
        elif k == 'key': v.l([(x - w * .42, y1 - h * .1), (x - w * .42, y0 + h * .14), (x + w * .28, y0 + h * .14), (x + w * .28, y1 - h * .3), (x - w * .1, y1 - h * .3), (x - w * .1, m)], c, h * .12)
        elif k == 'wave': v.a(x, m + h * .1, min(w, h) * .40, 180, 360, c, h * .14); v.a(x + w * .25, m, w * .16, 0, 200, c, h * .10)
        elif k == 'spiral': [v.a(x, m, min(w, h) * (.46 - .13 * q), 90 * q, 90 * q + 290, c, h * .10) for q in range(3)]
        elif k == 'bar': v.r(x - w * .25, y0, x + w * .25, y1, c)
        elif k == 'x': v.l([(x - w * .4, y0 + h * .1), (x + w * .4, y1 - h * .1)], c, h * .12); v.l([(x + w * .4, y0 + h * .1), (x - w * .4, y1 - h * .1)], c, h * .12)
        elif k == 'eye': v.o(x, m, w * .44, h * .36, c); v.o(x, m, w * .20, h * .18, c2)
        elif k == 'leaf': v.o(x - w * .16, m - h * .1, w * .2, h * .16, c); v.o(x + w * .2, m + h * .14, w * .2, h * .16, c); v.l([(x - w / 2, m + h * .3), (x, m), (x + w / 2, m - h * .3)], c2, h * .06)
        elif k == 'hook': v.p([(x - w * .4, y1), (x, y0), (x + w * .4, y0), (x + w * .4, m), (x + w * .1, m), (x, y1)], c)
        elif k == 'fish': v.o(x, m, w * .28, h * .24, c); v.p([(x + w * .2, m), (x + w * .44, m - h * .24), (x + w * .44, m + h * .24)], c)
        elif k == 'bird': v.o(x, m, w * .24, h * .18, c); v.p([(x - w * .1, m), (x - w * .44, m - h * .34), (x + .1 * w, m - h * .1)], c); v.p([(x + w * .1, m), (x + w * .4, m - h * .34), (x - .1 * w, m - h * .1)], c)
        elif k == 'face': v.r(x - w * .34, y0 + h * .1, x + w * .34, y1 - h * .1, c); [v.r(x + s_ * w * .16 - w * .07, m - h * .16, x + s_ * w * .16 + w * .07, m - h * .02, c2) for s_ in (-1, 1)]; v.r(x - w * .18, m + h * .14, x + w * .18, m + h * .24, c2)
def bands(bg, rows, **k):
    """rows: (share, ground, figure, its colour[, how many[, second colour]]): stripes across, filled with figures."""
    def f():
        v = Cv(bg); t = sum(r[0] for r in rows); y = 0
        for r in rows:
            h = r[0] / t; v.r(0, y, 1, y + h, r[1])
            if len(r) > 2 and r[2]: motif(v, y + h * .06, y + h * .94, r[2], r[3], r[4] if len(r) > 4 else 8, r[5] if len(r) > 5 else None)
            y += h
        return v.out(**k)
    return f
def stripes(cs, up=False, **k):
    """(colour, width)..., up and down unless up."""
    def f():
        v = Cv(cs[0][0]); t = sum(w for _, w in cs); x = 0
        for c, w in cs: v.r(*((x, 0, x + w / t, 1) if not up else (0, x, 1, x + w / t)), c); x += w / t
        return v.out(**k)
    return f
def plaid(bg, cs, n=4, **k):
    def f():
        a = np.ones((N, N, 3)) * c3(bg)
        for i, (c, o, w) in enumerate(cs):
            for ax in (X, Y): on = ((ax * n + o) % 1) < w; a[on] = a[on] * .5 + c3(c) * .5
        v = Cv(bg); v.i = Image.fromarray((a * 255).astype(np.uint8)); return v.out(**k)
    return f
def field(bg, k_, c, n=6, c2=None, half=True, **k):
    """A figure all over, row on row."""
    def f():
        v = Cv(bg)
        for j in range(n):
            if half and j % 2:
                w = Cv(bg); motif(w, 0, 1 / n, k_, c, n, c2); s = np.roll(np.asarray(w.i)[:N // n], N // n // 2, 1); v.i.paste(Image.fromarray(s), (0, j * N // n))
            else: motif(v, j / n, (j + 1) / n, k_, c, n, c2)
        return v.out(**k)
    return f
def rug(fieldc, border, figs, mid='med', edge='cream', n=10, arch=False, **k):
    """A knotted carpet or a flat-woven one, once over the sheet: figs = [colours of the figures]."""
    def f():
        v = Cv(edge); v.r(.03, .02, .97, .98, border); w = .13
        for a, b in ((.045, .045 + w * .72), (.955 - w * .72, .955)): motif(v, a, b, 'star', figs[0], n, figs[1])
        im = v.i.rotate(90); vv = Cv(border); vv.i = im; vv.d = ImageDraw.Draw(im); [motif(vv, a, b, 'star', figs[0], n, figs[1]) for a, b in ((.045, .045 + w * .72), (.955 - w * .72, .955))]; v.i = vv.i.rotate(-90); v.d = ImageDraw.Draw(v.i); v.r(.15, .15, .85, .85, edge); v.r(.165, .165, .835, .835, fieldc)
        if arch: v.p([(.165, .165), (.835, .165), (.835, .45), (.72, .40), (.60, .24), (.5, .19), (.40, .24), (.28, .40), (.165, .45)], figs[1]); [v.o(.5, .36 + .1 * i, .035, .045, figs[0]) for i in range(2)]; v.l([(.5, .2), (.5, .4)], figs[2], .008); motif(v, .70, .80, 'flower', figs[2], 7, figs[0])
        elif mid == 'med':
            for r, c in ((.30, figs[1]), (.24, figs[2]), (.17, figs[0]), (.09, fieldc)): [v.p([(.5 + r * math.cos(t + q * math.pi / 2), .5 + r * math.sin(t + q * math.pi / 2)) for q in range(4)], c) for t in (0, math.pi / 4)]
            [v.p([(x, y), (x + .11 * sx, y), (x, y + .11 * sy)], figs[1]) for x, sx in ((.165, 1), (.835, -1)) for y, sy in ((.165, 1), (.835, -1))]
        elif mid == 'oct':
            for x in (.30, .5, .70):
                for y in (.27, .5, .73): v.p([(x + .095 * math.cos(math.pi / 8 + q * math.pi / 4), y + .11 * math.sin(math.pi / 8 + q * math.pi / 4)) for q in range(8)], figs[1]); v.p([(x - .05, y), (x, y - .06), (x + .05, y), (x, y + .06)], figs[2])
        else: [motif(v, .17 + .11 * i, .28 + .11 * i, mid, figs[i % len(figs)], 7, figs[(i + 1) % len(figs)]) for i in range(6)]
        return v.out(.16, 1.6, thread=90, **k)
    return f
def writing(bg, ink, lines=11, up=False, seed=11, head=None, gilt=None, cols=1):
    """A page, seen from where nobody can read it."""
    def f():
        v = Cv(bg); q = RS(seed)
        for c in range(cols):
            x0, x1 = .10 + .80 * c / cols + (.02 if c else 0), .10 + .80 * (c + 1) / cols - .02
            for i in range(lines):
                y = .12 + .78 * i / lines; x = x0
                while x < x1 - .02: w = min(q.uniform(.02, .07), x1 - x); v.l([(x, y + q.uniform(-.004, .004)), (x + w, y)], ink, .016 if not up else .02); x += w + .018
        if head: v.r(.10, .10, .26, .26, head); v.o(.18, .18, .05, .05, gilt or 'gold')
        if up: v.i = v.i.rotate(90)
        return v.out(.0, .5, age=.10)
    return f
def carve(c, k_, n=4, deep=.5, seed=21, line=None, st=4.0, half=True):
    """Wood, bone or stone cut in a pattern: the figure stands up, its ground lies in shadow."""
    def f():
        a = np.asarray(Image.fromarray((field('black', k_, 'white', n, 'black', half)()[0] * 255).astype(np.uint8)).convert('L').filter(ImageFilter.GaussianBlur(3)), np.float32) / 255; a = np.clip(a * 1.6, 0, 1); g = noise(4, 60, seed, 4, .6); base = c3(c) * (.86 + .28 * g)[..., None]; r = base * (1 - deep + deep * a)[..., None]
        if line: r = mix(np.ones((N, N, 3)) * c3(line), r, a)
        return r, (a, st)
    return f
def glaze(bg, rows, **k): return bands(bg, rows, weave_=0.0, st=.4, age=.05, **k)
def tiles_(c1, c2, c4, n=3):
    """Glazed wall tiles: a star in each."""
    def f():
        v = Cv(c1)
        for i in range(n):
            for j in range(n):
                x, y = (i + .5) / n, (j + .5) / n; w = .5 / n; [v.p([(x + w * .86 * math.cos(t + q * math.pi / 2), y + w * .86 * math.sin(t + q * math.pi / 2)) for q in range(4)], c2) for t in (0, math.pi / 4)]; [v.p([(x + w * .5 * math.cos(t + q * math.pi / 2), y + w * .5 * math.sin(t + q * math.pi / 2)) for q in range(4)], c1) for t in (0, math.pi / 4)]; v.o(x, y, w * .24, w * .24, c4); [v.o(x + sx * w * .84, y + sy * w * .84, w * .16, w * .16, c4) for sx in (-1, 1) for sy in (-1, 1)]
                v.l([((i) / n, 0), (i / n, 1)], 'grey', .006); v.l([(0, j / n), (1, j / n)], 'grey', .006)
        return v.out(0, .8, age=.05)
    return f
def draw(fn, bg, **k):
    def f(): v = Cv(bg); fn(v); return v.out(**k)
    return f


# ---- scenes and sheets drawn by hand
def d_triptych(v):                       # Mother and child in the middle, saints beside, on gold
    v.r(0, 0, 1, .06, 'dbrown'); v.r(0, .94, 1, 1, 'dbrown'); [v.r(x - .012, 0, x + .012, 1, 'dbrown') for x in (.0, .25, .75, 1.0)]
    for x, robe, w in ((.125, 'crimson', .07), (.5, 'blue', .15), (.875, 'green', .07)): v.p([(x - w * .5, .45), (x + w * .5, .45), (x + w * 1.05, .93), (x - w * 1.05, .93)], robe); v.o(x, .34, w * .82, w * .95, 'yellow'); v.o(x, .35, w * .46, w * .60, 'dough'); v.p([(x - w * .5, .36), (x - w * .4, .26), (x + w * .4, .26), (x + w * .5, .36), (x + w * .62, .52), (x - w * .62, .52)], robe) if w > .1 else v.p([(x - w * .5, .34), (x, .25), (x + w * .5, .34)], 'brown'); v.o(x, .36, w * .36, w * .50, 'dough')
    v.o(.56, .58, .07, .08, 'yellow'); v.o(.56, .58, .042, .05, 'dough'); v.p([(.50, .63), (.62, .63), (.64, .80), (.49, .80)], 'white')
def d_icon(v):
    v.r(0, 0, 1, 1, 'brown'); v.r(.06, .06, .94, .94, 'gold'); v.p([(.20, .94), (.26, .60), (.40, .50), (.60, .50), (.74, .60), (.80, .94)], 'crimson'); v.o(.5, .34, .25, .25, 'yellow', 'brown', .008); v.p([(.33, .34), (.38, .16), (.62, .16), (.67, .34), (.70, .60), (.30, .60)], 'purple'); v.o(.5, .35, .105, .145, 'tan'); [v.o(.5 + s * .045, .33, .018, .010, 'dbrown') for s in (-1, 1)]; v.l([(.5, .33), (.49, .39)], 'brown', .008); v.l([(.47, .43), (.53, .43)], 'brick', .010); v.p([(.44, .62), (.70, .60), (.66, .84), (.42, .82)], 'ochre')
def d_tapestry(v):
    q = RS(3); [v.o(q.rand(), q.rand(), .016, .022, ('flower', 'yellow', 'white', 'leafg', 'red')[i % 5]) for i in range(170)]; v.p([(.15, .95), (.5, .72), (.85, .95)], 'green'); v.o(.5, .66, .17, .10, 'white'); v.p([(.60, .62), (.70, .40), (.76, .42), (.70, .66)], 'white'); v.o(.74, .39, .06, .04, 'white'); v.l([(.77, .36), (.86, .20)], 'ivory', .014); [v.r(x, .70, x + .03, .86, 'white') for x in (.38, .46, .56, .62)]
    for x in (.13, .87): v.r(x - .012, .30, x + .012, .74, 'brown'); v.o(x, .26, .09, .13, 'leafg'); [v.o(x + dx, .26 + dy, .016, .018, 'orange') for dx, dy in ((-.04, 0), (.03, .05), (.02, -.06))]
def d_map(v):
    v.p([(.55, .08), (.62, .20), (.58, .32), (.68, .40), (.90, .36), (.94, .08)], 'tan'); v.p([(.56, .46), (.70, .44), (.92, .52), (.94, .92), (.80, .92), (.72, .70), (.58, .62)], 'tan'); v.p([(.08, .50), (.22, .46), (.28, .66), (.20, .90), (.10, .80)], 'tan'); [v.l([(.40 + .5 * math.cos(t), .5 + .5 * math.sin(t)), (.40 - .3 * math.cos(t), .5 - .3 * math.sin(t))], 'brick' if i % 2 else 'green', .004) for i, t in enumerate(np.linspace(0, math.pi, 9)[:-1])]; v.o(.40, .5, .05, .05, 'blue', 'gold', .012); v.o(.2, .2, .03, .02, 'tan')
def d_books(v):
    q = RS(9); x = 0
    while x < 1: w = q.uniform(.05, .10); h = q.uniform(.72, .96); c = ('leather', 'crimson', 'dbrown', 'parch', 'dgreen', 'navy')[q.randint(6)]; v.r(x, 1 - h, x + w - .008, 1, c); [v.r(x, y, x + w - .008, y + .018, 'brass' if c != 'parch' else 'brown') for y in (1 - h * .8, 1 - h * .25)]; x += w
def d_ink(v):
    def hill(y, a, c, s): q = RS(s); P = [(x / 24, y - a * abs(math.sin(x / 24 * 5 + s)) * q.uniform(.6, 1)) for x in range(25)]; v.p(P + [(1, 1), (0, 1)], c)
    hill(.50, .30, 'ash', 1); v.r(0, .56, 1, .66, 'paper'); hill(.72, .16, 'grey', 4); v.r(0, .80, 1, 1, 'paper'); v.l([(.72, .92), (.76, .66), (.70, .46), (.78, .30)], 'charcoal', .022); [v.o(x, y, .10, .032, 'charcoal') for x, y in ((.68, .46), (.84, .38), (.76, .28), (.64, .62))]; v.p([(.20, .84), (.36, .84), (.32, .88), (.24, .88)], 'charcoal'); v.l([(.28, .84), (.28, .74)], 'charcoal', .006); v.r(.06, .08, .10, .15, 'red')
def d_pine(v):
    q = RS(4); [v.r(i / 6, j / 4, (i + 1) / 6 - .003, (j + 1) / 4 - .003, tuple(c3('gold') * q.uniform(.92, 1.04))) for i in range(6) for j in range(4)]; v.l([(.10, 1), (.16, .70), (.36, .56), (.60, .44), (.92, .40)], 'dbrown', .045); [v.o(x, y, .13, .055, 'dgreen') for x, y in ((.12, .52), (.30, .40), (.46, .34), (.66, .30), (.86, .28), (.76, .52), (.38, .66))]; v.p([(0, .92), (.3, .86), (.6, .94), (1, .88), (1, 1), (0, 1)], 'blue')
def d_scroll(v): v.r(0, 0, 1, 1, 'teal'); v.r(.10, .08, .90, .92, 'paper'); [v.text(.5, .20 + .20 * i, t, .20, 'black') for i, t in enumerate('山水清音')]; v.r(.76, .82, .84, .89, 'red')
def d_codex(v):
    q = RS(8); v.r(0, 0, 1, 1, 'cream')
    for i in range(3):
        for j in range(3): x, y = i / 3, j / 3; v.r(x, y, x + .333, y + .333, 'cream'); v.r(x + .327, y, x + .333, y + .333, 'red'); v.r(x, y + .327, x + .333, y + .333, 'red'); c = ('turq', 'red', 'ochre', 'jade')[q.randint(4)]; v.r(x + .06, y + .05, x + .18, y + .16, 'ochre'); v.p([(x + .04, y + .05), (x + .12, y + .01), (x + .24, y + .06), (x + .18, y + .08)], c); v.o(x + .14, y + .10, .015, .012, 'black'); v.r(x + .07, y + .16, x + .20, y + .24, c); v.r(x + .06, y + .24, x + .24, y + .28, 'white'); [v.o(x + .05 + .035 * d, y + .305, .011, .011, 'black') for d in range(q.randint(2, 7))]; v.r(x + .25, y + .10, x + .30, y + .20, ('red', 'black', 'turq')[q.randint(3)])
def d_formline(v):
    v.r(0, 0, 1, 1, 'woodp') if 'woodp' in COLOURS else v.r(0, 0, 1, 1, (.74, .58, .38))
    def ovoid(x, y, a, b, c, w): v.d.rounded_rectangle(((x - a) * N, (y - b) * N, (x + a) * N, (y + b) * N), radius=int(b * .8 * N), outline=px(c), width=int(w * N))
    for s in (-1, 1): ovoid(.5 + s * .22, .30, .19, .13, 'black', .035); v.o(.5 + s * .22, .30, .07, .055, 'black'); v.o(.5 + s * .22, .30, .03, .02, (.74, .58, .38)); ovoid(.5 + s * .27, .76, .17, .11, 'black', .03); v.d.rounded_rectangle(((.5 + s * .27 - .08) * N, .70 * N, (.5 + s * .27 + .08) * N, .82 * N), 20, fill=px('red')); v.p([(.5 + s * .06, .08), (.5 + s * .30, .02), (.5 + s * .42, .14), (.5 + s * .20, .13)], 'black')
    v.p([(.40, .46), (.60, .46), (.56, .56), (.44, .56)], 'red'); v.r(.20, .58, .80, .63, 'black'); [v.r(.24 + .07 * i, .585, .28 + .07 * i, .625, 'white') for i in range(8)]
def d_maori(v):
    v.r(0, 0, 1, 1, (.40, .16, .10))
    for x, y, d in ((.27, .27, 1), (.76, .30, -1), (.26, .76, -1), (.75, .76, 1)):
        for k in range(5): v.a(x, y, .23 - .045 * k, 70 * k * d, 70 * k * d + 300, (.18, .07, .05), .016); v.o(x, y, .035, .035, 'shell'); v.o(x, y, .015, .015, 'black')
def d_marq(v):
    for i in range(3):
        for j in range(2): x, y = (i + .5) / 3, (j + .5) / 2; v.r(x - .15, y - .23, x + .15, y + .23, (.44, .28, .16)); [v.o(x + s * .065, y - .08, .058, .075, 'dbrown') for s in (-1, 1)]; [v.o(x + s * .065, y - .08, .035, .048, (.52, .34, .20)) for s in (-1, 1)]; v.l([(x - .10, y + .09), (x + .10, y + .09)], 'dbrown', .05); v.l([(x - .08, y + .09), (x + .08, y + .09)], (.56, .38, .22), .018); [v.l([(x - .14, y + .15 + .025 * q), (x + .14, y + .15 + .025 * q)], 'dbrown', .008) for q in range(4)]
def d_gulf(v):
    v.o(.5, .5, .46, .48, (.30, .20, .13)); v.o(.5, .5, .40, .43, 'white'); v.o(.5, .5, .34, .38, (.36, .22, .14)); [v.o(.5 + s * .15, .36, .10, .10, 'white') for s in (-1, 1)]; [v.o(.5 + s * .15, .36, .06, .06, 'red') for s in (-1, 1)]; [v.o(.5 + s * .15, .36, .025, .025, 'black') for s in (-1, 1)]; v.p([(.5, .40), (.44, .58), (.56, .58)], 'red'); v.o(.5, .72, .18, .07, 'white'); v.o(.5, .72, .15, .035, 'black'); [v.a(.5, .5, .37, a, a + 24, 'red', .03) for a in range(0, 360, 45)]
def d_plaque(v):
    v.r(0, 0, 1, 1, (.46, .33, .18)); q = RS(2); [v.o(.08 + .12 * i, .08 + .12 * j, .022, .022, (.36, .25, .14)) for i in range(8) for j in range(8)]
    for x, s in ((.5, 1.0), (.18, .66), (.82, .66)): v.r(x - .10 * s, .50 - .12 * s, x + .10 * s, .50 + .12 * s, (.60, .44, .24)); v.o(x, .30 + .10 * (1 - s), .085 * s, .11 * s, (.66, .48, .27)); v.p([(x - .09 * s, .30 + .1 * (1 - s)), (x, .14 + .16 * (1 - s)), (x + .09 * s, .30 + .1 * (1 - s))], (.52, .37, .20)); v.p([(x - .12 * s, .5 + .12 * s), (x + .12 * s, .5 + .12 * s), (x + .16 * s, .5 + .36 * s), (x - .16 * s, .5 + .36 * s)], (.58, .42, .23)); [v.r(x + d * .05 * s - .03 * s, .5 + .36 * s, x + d * .05 * s + .03 * s, .5 + .46 * s, (.64, .47, .26)) for d in (-1, 1)]; v.l([(x - .09 * s, .42), (x + .09 * s, .42)], (.36, .25, .14), .012)
def d_shipwin(v): pass


# ---- what each region's sheet holds: name -> (painter, metres one repeat covers; 0: the whole picture once)
CORE = {
    'oak': (old('timber', (.50, .33, .19), 41), .8), 'darkw': (old('timber', (.30, .20, .13), 42), .8), 'greyw': (old('timber', (.56, .52, .46), 43), .8), 'palew': (old('timber', (.74, .58, .38), 44), .8), 'redw': (old('timber', (.50, .24, .15), 45), .8),
    'boards': (old('timber', (.58, .42, .27), 47, 8), 1.2), 'bark': (lambda: ((lambda a: (col((.40, .30, .22), a, .5), (a, 4.0)))(noise(18, 5, 61, 5, .6))), .7), 'bamboo': (lambda: (lambda h: (np.array((.80, .70, .42))[None, None] * (.50 + .6 * h + .12 * (noise(4, 30, 65) - .5))[..., None], (h, 3.0)))(np.sin(np.pi * ((Y * 8) % 1)) ** .6), .5),
    'weave': (old('weave', (.86, .72, .45), 66, 12, 12, True), .45), 'weaved': (old('weave', (.60, .44, .28), 67, 12, 12, True), .45), 'mat': (old('weave', (.84, .74, .50), 68, 8, 36), .7), 'straw': (old('strands', (.72, .58, .30), 71, 0, dens=26, strength=4.2), .7), 'thatch': (old('strands', (.74, .62, .40), 81, 4), 1.0),
    'linen': (cloth('white', 70), .6), 'wool': (cloth((.62, .54, .44), 40, .16), .6), 'canvas': (cloth((.80, .73, .58), 56, .12), .6), 'hide': (lambda: (lambda a: (col((.64, .47, .33), a, .26), (a, 1.6)))(noise(4, seed=73, oct=6, per=.6)), .8), 'ropet': (lambda: (lambda h: (np.array((.68, .57, .38))[None, None] * (.52 + .55 * h)[..., None], (h, 3.0)))(np.sin(np.pi * ((X * 10 + Y * 10) % 1)) ** .7), .25),
    'clay': (speck('terra', 91, .14), .5), 'plast': (old('plaster', (.90, .88, .82), 4), 1.0), 'earth': (old('mud', (.56, .43, .30), 7, False), 1.0), 'stone': (speck((.70, .67, .60), 93, .12, (.50, .48, .44), 8, 1.6), 1.0), 'cobble': (old('cells', [(.54, .53, .51), (.62, .59, .53), (.46, .47, .47)], 5, 13, (.40, .37, .32)), 1.0), 'brickt': (old('masonry', [(.66, .31, .21), (.60, .27, .18), (.71, .36, .24)], 8, 4, 31, .08, .1, (.76, .70, .60)), .7),
    'leaf': (lambda: (lambda f, a: (col((.34, .50, .20), a, .30) * (.72 + .40 * np.abs(np.sin(np.pi * f)))[..., None], (np.abs(np.sin(np.pi * f)), 2.0)))((X * 9 + np.abs(Y - .5) * 5) % 1, noise(5, seed=8, oct=4)), .5), 'foli': (heap(['leafg', (.30, .46, .18), (.42, .58, .26)], 13, .2, 1.5, 8, .42), .8), 'sod': (lambda: (lambda a, b: (mix(col((.42, .50, .22), a, .35), np.ones((N, N, 3)) * (.60, .58, .30), np.clip((b - .55) * 3, 0, 1) * .6), (nrm(a + b), 3.0)))(noise(10, seed=87, oct=6, per=.7), noise(60, seed=88, oct=3)), .8),
    'fishes': (lay('fishc', (.34, .42, .50)), .6)}
WHEAT = heap(['straw', (.80, .66, .36)], 30, .12, 1.7, 17, .5); FRUIT = heap(['apple', 'orange', 'lemon', 'leafg', 'apple'], 8, .1, 1.0, 5)
R = {
 'europe': {'tapest': (draw(d_tapestry, 'dgreen', st=1.4, weave_=.2), 0), 'altarp': (draw(d_triptych, 'gold', weave_=0, st=.5), 0), 'icon': (draw(d_icon, 'gold', weave_=0, st=.4), 0), 'map': (draw(d_map, 'parch', weave_=0, st=.4), 0), 'books': (draw(d_books, 'black', weave_=0, st=2), 0), 'page': (writing('parch', 'dbrown', 13, head='blue', cols=2), 0), 'rug': (rug('crimson', 'navy', ['yellow', 'red', 'blue'], 'oct'), 0),
    'strr': (stripes([('red', 1), ('cream', 1), ('red', 1), ('cream', 1)]), 1.0), 'strb': (stripes([('blue', 1), ('cream', 1), ('blue', 1), ('cream', 1)]), 1.0), 'strg': (stripes([('green', 1), ('ochre', 1), ('green', 1), ('ochre', 1)]), 1.0), 'embr': (bands('white', [(3, 'white'), (.7, 'white', 'zig', 'red', 14), (1.6, 'white', 'dia', 'red', 7, 'white'), (.7, 'white', 'zig', 'red', 14), (2, 'white')]), .6), 'broc': (field('crimson', 'flower', 'gold', 5, 'yellow'), .6), 'redcl': (cloth('red', 60), .6), 'bluecl': (cloth('blue', 60), .6), 'greencl': (cloth('green', 60), .6),
    'tartan': (plaid((.36, .30, .20), [('dgreen', 0, .3), ('red', .5, .08), ('ochre', .72, .05)], 3), .6), 'maiol': (glaze('porc', [(1, 'porc', 'leaf', 'blue', 6, 'green'), (.5, 'yellow', 'dot', 'blue', 14), (1.4, 'porc', 'flower', 'blue', 6, 'orange'), (.5, 'porc', 'zig', 'green', 12)]), .4), 'stove': (carve('glazeg', 'star', 4, .55), .9), 'fruit': (FRUIT, .5), 'grain': (WHEAT, .3), 'loaves': (heap(['bread', (.66, .42, .20), 'bread'], 6, .12, 1.3, 6), .7), 'cheeses': (heap(['cheese', 'dough'], 5, .1, 1.0, 9), .7), 'fur': (old('strands', (.42, .31, .22), 77, 0, dens=60), .5),
    'stockf': (lay((.80, .72, .54), (.70, .60, .42), 7), .7), 'carvo': (carve((.46, .30, .17), 'flower', 3, .5), .7), 'olives': (heap(['olive', (.30, .20, .26), 'olive'], 20, .15, 1.3, 12), .3), 'birch': (lambda: (lambda a, s: (mix(col((.86, .80, .70), a, .10), np.ones((N, N, 3)) * (.32, .25, .20), blur(s, .8) * .8), (a, 1.5)))(noise(5, 40, 63, 4), (noise(8, 48, 64, 2) > .74) * 1.0), .6), 'peat': (old('mud', (.24, .17, .12), 19, True), .6)},
 'islam': {'rug': (rug('crimson', 'navy', ['yellow', 'red', 'turq'], 'med'), 0), 'prayer': (rug('red', 'navy', ['yellow', 'dgreen', 'turq'], arch=True), 0), 'kilim': (rug('brick', 'indigo', ['cream', 'ochre', 'teal'], 'hook'), 0), 'zellij': (tiles_('porc', 'blue', 'green'), .5), 'iznik': (tiles_('white', 'blue', 'turq', 2), .5), 'engr': (carve('brass', 'flower', 5, .35, st=2.0), .5), 'strr': (stripes([('red', 1), ('cream', 1), ('red', 1), ('cream', 1)]), 1.0), 'strb': (stripes([('blue', 1), ('cream', 1), ('blue', 1), ('cream', 1)]), 1.0), 'strk': (stripes([('black', 3), ('furw', 1), ('black', 3), ('brick', 1)]), .8),
    'silkr': (field('crimson', 'leaf', 'gold', 5, 'yellow'), .6), 'silkg': (field('dgreen', 'flower', 'gold', 5, 'cream'), .6), 'redcl': (cloth('red', 60), .6), 'bluecl': (cloth('indigo', 60), .6), 'greencl': (cloth('dgreen', 60), .6), 'page': (writing('paper', 'black', 11, head='navy', seed=5), 0), 'books': (draw(d_books, 'black', weave_=0, st=2), 0), 'spicer': (heap(['turmeric', 'saffron'], 44, .1, 1, 2, .7), .3), 'spiceb': (heap(['pepper', 'clove'], 34, .2, 1, 4, .5), .25), 'fruit': (heap(['lemon', 'orange', 'apple', 'melon', 'fig'], 8, .1, 1.0, 5), .5), 'dates': (heap(['date', 'dbrown', 'date'], 18, .2, 1.5, 6), .3),
    'grain': (WHEAT, .3), 'loaves': (heap(['bread', 'dough'], 5, .1, 1.0, 6), .7), 'inlay': (carve('darkw' if 'darkw' in COLOURS else 'dbrown', 'star', 5, .1, line=None), .4), 'lattice': (draw(lambda v: [(v.l([(i / 8, 0), (i / 8, 1)], 'tan', .03), v.l([(0, i / 8), (1, i / 8)], 'tan', .03), [v.o(i / 8, j / 8, .032, .032, 'ochre') for j in range(9)]) for i in range(9)], 'dark', weave_=0, st=3), .6), 'coralr': (old('cells', [(.76, .72, .62), (.70, .65, .55), (.80, .77, .69)], 8, 21, (.66, .62, .52), .08, 2.4), .8), 'sadu': (bands('black', [(1, 'black', 'tri', 'white', 10), (.4, 'red'), (1.4, 'crimson', 'dia', 'black', 6, 'white'), (.4, 'red'), (1, 'black', 'zig', 'orange', 10)]), .5), 'porcb': (glaze('porc', [(.6, 'porc', 'wave', 'blue', 9), (1.6, 'porc', 'leaf', 'blue', 5, 'blue'), (.6, 'blue', 'dot', 'porc', 12)]), .4), 'goatw': (cloth((.24, .19, .15), 30, .2), .6)},
 'africa': {'strip': (stripes([('white', 3), ('indigo', 1), ('white', 2), ('indigo', 2), ('sky', 1), ('white', 3), ('indigo', 1)]), .7), 'mudcl': (bands('dbrown', [(1, 'dbrown', 'zig', 'cream', 8), (1.4, 'dbrown', 'dia', 'cream', 6, 'dbrown'), (.6, 'dbrown', 'dot', 'cream', 14), (1, 'dbrown', 'x', 'cream', 8)]), .7), 'raffia': (field('straw', 'dia', 'dbrown', 5, 'ochre', st=2.0), .5), 'raffp': (field((.72, .54, .30), 'key', (.34, .20, .12), 5), .5), 'indcl': (cloth('indigo', 50, .2), .6), 'redcl': (cloth('red', 50), .6), 'whitecl': (cloth('cream', 50), .6), 'plaque': (draw(d_plaque, 'bronze', weave_=0, st=3), 0), 'leopard': (lambda: (lambda a: (a, None))(np.where(((np.hypot((X * 7 + .5 * (np.floor(Y * 7) % 2)) % 1 - .5, (Y * 7) % 1 - .5) + .12 * (noise(20, seed=4) - .5)) < .34)[..., None] & ((np.hypot((X * 7 + .5 * (np.floor(Y * 7) % 2)) % 1 - .5, (Y * 7) % 1 - .5) + .12 * (noise(20, seed=4) - .5)) > .20)[..., None], (.20, .13, .08), (.84, .62, .32))), .7),
    'cowh': (lambda: (lambda a: (np.where((a > .52)[..., None], (.90, .86, .78), (.36, .22, .14)), (a, .8)))(noise(4, seed=12, oct=4)), 1.0), 'calab': (carve('ochre', 'zig', 5, .45, line='dbrown', st=1.5), .4), 'ivcarv': (carve('ivory', 'x', 6, .35, st=2.5), .3), 'carvw': (carve((.34, .21, .13), 'dia', 5, .5), .5), 'cbask': (field('straw', 'zig', 'dbrown', 6, st=2.0), .4), 'cbaskr': (field('straw', 'tri', 'brick', 6, 'dbrown', st=2.0), .4), 'claydec': (carve('clayr', 'x', 6, .35, st=2.5), .4), 'millet': (heap(['millet', 'straw'], 36, .12, 1, 17, .55), .3), 'yams': (heap(['yam', 'taro'], 7, .15, 1.7, 5), .7), 'kola': (heap(['flower', 'pink', 'crimson', 'dough'], 16, .15, 1.2, 7), .3), 'plant': (heap(['banana', 'leafg', 'banana'], 7, .12, 2.6, 8), .7), 'palmn': (heap(['orange', 'crimson', 'dark'], 14, .15, 1.2, 9), .4), 'gourds': (heap(['ochre', 'tan', 'squash'], 6, .12, 1, 10), .6), 'saltb': (speck('salt', 14, .10), .5), 'reedm': (field('straw', 'step', 'ochre', 6, st=1.4), .7), 'drumsk': (speck((.86, .78, .62), 15, .10), .5), 'mopane': (old('strands', (.60, .50, .30), 88, 0, dens=30), .7), 'ostr': (heap(['cream', 'bone'], 5, .05, 1.2, 22), .5), 'bodyc': (speck('brick', 16, .1), .5)},
 'india': {'block': (field('crimson', 'flower', 'cream', 6, 'indigo'), .5), 'blockb': (field('indigo', 'star', 'cream', 6, 'red'), .5), 'kalam': (bands('cream', [(1, 'cream', 'leaf', 'crimson', 6, 'dgreen'), (.4, 'indigo', 'dot', 'cream', 14), (1.6, 'cream', 'flower', 'indigo', 5, 'red'), (.4, 'crimson', 'zig', 'cream', 12)]), .7), 'patola': (field('crimson', 'dia', 'dgreen', 5, 'yellow'), .6), 'batik': (field('cream', 'flower', 'brown', 5, 'indigo'), .6), 'songket': (field('crimson', 'star', 'gold', 6, 'gold'), .5), 'songkg': (field('dgreen', 'dia', 'gold', 6, 'dgreen'), .5), 'ikat': (bands('navy', [(1.4, 'navy', 'hook', 'cream', 6), (.4, 'brick'), (1.6, 'brick', 'dia', 'navy', 5, 'cream'), (.4, 'navy'), (1, 'navy', 'zig', 'brick', 8)]), .8), 'plaid': (plaid('brick', [('indigo', 0, .3), ('yellow', .5, .06), ('white', .75, .05)], 3), .6), 'muslin': (cloth((.95, .94, .90), 90, .04), .5), 'orangec': (cloth('saffron', 60), .6),
    'gilt': (carve('gold', 'leaf', 4, .5, line='laccr'), .6), 'laccg': (field('laccr', 'leaf', 'gold', 6, 'gold', weave_=0), .4), 'relief': (carve('tuff', 'bird', 3, .5, st=5), .9), 'teakc': (carve((.40, .23, .12), 'flower', 4, .55), .6), 'bronzec': (carve('bronze', 'spiral', 5, .4), .4), 'porcb': (glaze('porc', [(.6, 'porc', 'wave', 'blue', 9), (1.6, 'porc', 'leaf', 'blue', 5, 'blue'), (.6, 'blue', 'dot', 'porc', 12)]), .4), 'palmms': (stripes([('parch', 4), ('brown', .5)] * 7, True), .3), 'pepperh': (heap(['pepper', 'dark'], 40, .3, 1, 4, .5), .2), 'spicem': (heap(['nutmeg', 'clove', 'nutmeg'], 24, .2, 1.3, 5), .3), 'turm': (heap(['turmeric', 'saffron'], 44, .1, 1, 2, .7), .3), 'riceh': (heap(['rice', 'cream'], 44, .08, 1.6, 3, .7), .25), 'mango': (heap(['mango' if 'mango' in COLOURS else 'yellow', 'orange', 'leafg', 'melon'], 8, .12, 1.3, 6), .5), 'bananas': (heap(['banana', 'leafg', 'banana'], 7, .1, 2.6, 8), .6), 'coconuts': (heap(['cocog', 'coco', 'cocog'], 5, .12, 1.1, 9), .8), 'cowries': (heap(['ivory', 'shell', 'white'], 28, .08, 1.4, 11), .25), 'betel': (heap(['leafg', 'green'], 9, .2, 1.3, 12, .4), .3), 'sagoh': (heap(['dough', 'tan'], 6, .1, 1.4, 13), .5)},
 'east': {'silkr': (field('crimson', 'flower', 'gold', 5, 'gold'), .6), 'silkb': (field('blue', 'wave', 'sky', 6), .6), 'silky': (field('yellow', 'spiral', 'orange', 5), .6), 'silkg': (field('jade', 'leaf', 'cream', 5, 'dgreen'), .6), 'hemp': (cloth((.76, .68, .52), 50, .12), .6), 'indcl': (cloth('indigo', 50, .14), .6), 'kasuri': (field('indigo', 'cross', 'white', 7), .5), 'redcl': (cloth('red', 60), .6), 'porcb': (glaze('porc', [(.5, 'porc', 'wave', 'blue', 10), (1.6, 'porc', 'flower', 'blue', 5, 'blue'), (.5, 'porc', 'key', 'blue', 10), (.4, 'blue')]), .4), 'buncheong': (glaze((.66, .66, .60), [(.6, (.60, .60, .55), 'dot', 'white', 16), (1.5, (.62, .62, .56), 'leaf', 'white', 6, 'white'), (.6, (.60, .60, .55), 'zig', 'white', 12)]), .4), 'ink': (draw(d_ink, 'paper', weave_=.03, st=.3), 0), 'pine': (draw(d_pine, 'gold', weave_=.03, st=.3), 0), 'scroll': (draw(d_scroll, 'paper', weave_=.03, st=.3), 0), 'shoji': (draw(lambda v: ([v.r(i / 4 - .012, 0, i / 4 + .012, 1, 'brown') for i in range(5)], [v.r(0, i / 6 - .010, 1, i / 6 + .010, 'brown') for i in range(7)]), 'paper', weave_=0, st=1), 0),
    'tatami': (old('weave', (.74, .73, .48), 69, 4, 60), .6), 'lacg': (field('laccb', 'leaf', 'gold', 5, 'gold', weave_=0), .4), 'lacr': (field('laccr', 'spiral', (.40, .05, .05), 6, weave_=0), .4), 'bashofu': (stripes([('cream', 5), ('brown', .6), ('cream', 1.2), ('indigo', .5), ('cream', 1.2), ('brown', .6), ('cream', 4)]), .5), 'attus': (bands((.70, .56, .38), [(2, (.70, .56, .38)), (2.2, 'indigo', 'spiral', 'white', 4), (2, (.70, .56, .38)), (.5, 'indigo')]), .8), 'riceh': (heap(['rice', 'cream'], 44, .08, 1.6, 3, .7), .25), 'fruit': (heap(['orange', 'apple', 'pink', 'leafg'], 8, .1, 1, 5), .5), 'veg': (heap(['leafg', 'white', 'jade', 'leafg'], 7, .1, 1.6, 7), .6), 'tea': (heap(['dgreen', 'olive', 'dark'], 34, .2, 1.8, 8), .25), 'coins': (heap(['bronze', 'rust', 'brass'], 16, .15, 1, 9, .4, 'dark'), .3), 'books': (stripes([('paper', 3), ('navy', .7), ('cream', 3), ('indigo', .7), ('paper', 2.4), ('ochre', .6)], True, weave_=0, st=2), .3), 'page': (writing('paper', 'black', 9, up=True, seed=12), 0), 'giltr': (carve('gold', 'leaf', 4, .5, line='laccr'), .6), 'salmon': (lay('salmon', (.60, .26, .18), 7), .7)},
 'pacific': {'tapat': (bands('cream', [(1.2, 'cream', 'tri', 'brown', 8), (.4, 'dbrown'), (1.4, 'tan', 'dia', 'dbrown', 6, 'cream'), (.4, 'dbrown'), (1.2, 'cream', 'leaf', 'brown', 6, 'dbrown')]), 1.0), 'masi': (bands('cream', [(1, 'cream', 'tri', 'black', 10), (.8, 'black', 'x', 'cream', 10), (1.2, 'cream', 'star', 'black', 7, 'cream'), (.8, 'black', 'zig', 'cream', 10)]), .8), 'kapa': (bands((.80, .62, .42), [(1, (.80, .62, .42), 'zig', 'brick', 14), (.5, 'brick'), (1, 'cream', 'tri', 'black', 12), (.5, (.80, .62, .42), 'bar', 'black', 24), (1, 'brick', 'zig', 'cream', 14)]), .7), 'barkw': (cloth('cream', 26, .10), .8), 'barkb': (cloth((.62, .44, .28), 26, .14), .8), 'feath': (field('red', 'dia', 'yellow', 3, 'red', st=1.4), 0), 'feathr': (old('strands', (.72, .16, .10), 78, 7, .6, 40), .4), 'maoric': (draw(d_maori, 'red', weave_=0, st=5), 0), 'taniko': (bands('black', [(1, 'black', 'tri', 'white', 8), (1.2, 'brick', 'dia', 'black', 6, 'white'), (1, 'black', 'zig', 'yellow', 8)]), .4), 'flaxm': (field('straw', 'step', 'black', 7, st=1.6), .7), 'pandan': (old('weave', (.86, .78, .56), 60, 9, 9), .5), 'pandanp': (field('straw', 'zig', 'brown', 7, st=1.6), .6), 'marq': (draw(d_marq, 'brown', weave_=0, st=5), 0), 'gulf': (draw(d_gulf, 'dbrown', weave_=0, st=2), 0),
    'carvw': (carve((.38, .24, .15), 'tri', 7, .5), .4), 'carvk': (carve((.34, .22, .14), 'zig', 4, .55), .5), 'massim': (carve((.30, .19, .12), 'spiral', 3, .5, line='white'), .6), 'sennit': (carve('coco', 'dia', 7, .5), .25), 'shellm': (stripes([('shell', 2), ('spond', 1), ('shell', 2), ('black', 1)] * 5, True, weave_=0), .3), 'tarop': (heap(['taro', 'yam', 'taro'], 7, .15, 1.4, 5), .6), 'breadf': (heap(['melon', 'leafg', 'cocog'], 5, .1, 1, 6), .7), 'coconuts': (heap(['coco', 'cocog', 'coco'], 5, .12, 1.1, 9), .8), 'bananas': (heap(['banana', 'leafg', 'banana'], 7, .1, 2.6, 8), .6), 'kumara': (heap(['fig', 'brick', 'flower'], 9, .15, 1.8, 13), .5), 'basaltt': (speck((.30, .31, .33), 23, .16, (.42, .42, .43), 10, 2), .9), 'corals': (old('cells', [(.80, .77, .69), (.74, .70, .61)], 8, 21, (.62, .58, .49), .08, 2.4), .8), 'tufft': (speck('tuff', 25, .14, (.40, .36, .30), 7, 2.2), .9), 'turtle': (lambda: (lambda a: (mix(np.ones((N, N, 3)) * (.30, .16, .08), np.ones((N, N, 3)) * (.84, .56, .22), np.clip((a - .42) * 5, 0, 1)), (a, .4)))(noise(5, seed=33, oct=3)), .5)},
 'latin': {'jaguar': (lambda: (lambda a: (a, None))(np.where(((np.hypot((X * 7 + .5 * (np.floor(Y * 7) % 2)) % 1 - .5, (Y * 7) % 1 - .5) + .12 * (noise(20, seed=4) - .5)) < .34)[..., None] & ((np.hypot((X * 7 + .5 * (np.floor(Y * 7) % 2)) % 1 - .5, (Y * 7) % 1 - .5) + .12 * (noise(20, seed=4) - .5)) > .20)[..., None], (.20, .13, .08), (.84, .62, .32))), .7), 'feathr': (old('strands', (.72, .16, .10), 78, 7, .6, 40), .4), 'petate': (old('weave', (.86, .76, .50), 59, 10, 20, True), .6), 'manta': (bands('cream', [(3, 'cream'), (.5, 'red'), (1.4, 'cream', 'key', 'indigo', 7), (.5, 'red'), (1, 'turq', 'step', 'cream', 9)]), .8), 'mantar': (bands('crimson', [(1, 'crimson', 'spiral', 'yellow', 6), (.4, 'black'), (1.2, 'turq', 'step', 'crimson', 8), (.4, 'black')]), .7), 'codex': (draw(d_codex, 'cream', weave_=.02, st=.3), 0), 'mosaic': (old('cells', [(.22, .58, .58), (.30, .66, .60), (.16, .48, .50)], 14, 40, (.10, .20, .20), .12, 1.4), .2), 'mayap': (glaze('orange', [(.6, 'orange', 'bar', 'black', 14), (1.6, 'cream', 'face', 'brick', 6, 'black'), (.4, 'black'), (.5, 'brick', 'dot', 'cream', 14)]), .4), 'mexp': (glaze('orange', [(.8, 'orange', 'spiral', 'black', 9), (.3, 'black'), (1, 'orange', 'zig', 'black', 12), (.3, 'black'), (.6, 'brick')]), .35), 'stucr': (carve('cream', 'spiral', 3, .4, line='brick', st=4), .8), 'glyph': (carve('stonec', 'face', 4, .5, st=4, half=False), .7), 'feathq': (old('strands', (.10, .44, .32), 78, 5, .6, 40), .5),
    'inca': (field('crimson', 'step', 'yellow', 6, 'black', False), .4), 'tocapu': (draw(lambda v: [(v.r(i / 5, j / 5, (i + 1) / 5 - .008, (j + 1) / 5 - .008, ('red', 'yellow', 'black', 'white', 'purple', 'green')[(i * 2 + j * 3) % 6]), v.r((i + .3) / 5, (j + .3) / 5, (i + .7) / 5, (j + .7) / 5, ('yellow', 'red', 'white', 'black', 'orange')[(i + j * 2) % 5]), v.l([(i / 5 + .02, j / 5 + .02), ((i + 1) / 5 - .03, (j + 1) / 5 - .03)], ('black', 'white')[(i + j) % 2], .012)) for i in range(5) for j in range(5)], 'red'), .6), 'incap': (glaze('clayr', [(.5, 'cream', 'bar', 'black', 16), (1.4, 'clayr', 'tri', 'black', 8), (.5, 'cream', 'x', 'black', 10), (.7, 'crimson')]), .4), 'mapu': (bands('black', [(1, 'black', 'step', 'white', 7), (.4, 'red'), (1.2, 'crimson', 'cross', 'white', 6), (.4, 'black')]), .7), 'tupip': (glaze('cream', [(.4, 'red'), (2, 'cream', 'key', 'red', 7), (.3, 'red'), (1, 'cream', 'zig', 'black', 14)]), .5), 'cotton': (cloth('cream', 40, .06), .6), 'cottonr': (stripes([('cream', 3), ('brick', 1), ('cream', 3), ('brown', 1)]), .5), 'guana': (old('strands', (.66, .44, .26), 79, 0, dens=50), .5), 'taing': (carve((.32, .19, .12), 'spiral', 4, .5), .4),
    'cacaoh': (heap(['cacao', 'dbrown', 'clove'], 20, .2, 1.4, 3), .3), 'maizeh': (heap(['maize', 'dough', 'bean', 'maize'], 9, .1, 2.6, 4), .5), 'beansh': (heap(['bean', 'black', 'cream', 'tan'], 26, .2, 1.5, 5), .3), 'chilih': (heap(['chili', 'orange', 'green', 'chili'], 11, .1, 2.6, 6), .4), 'squashh': (heap(['squash', 'leafg', 'ochre'], 5, .1, 1.1, 7), .7), 'manioc': (heap(['yam', 'brown', 'tan'], 6, .12, 2.6, 8), .7), 'cocal': (heap(['leafg', 'olive', 'green'], 22, .2, 1.6, 9, .5), .3)},
 'north': {'form': (draw(d_formline, 'tan', weave_=.02, st=2), 0), 'cedarm': (field((.72, .54, .34), 'step', 'black', 7, st=1.6), .7), 'bask1': (bands('straw', [(1, 'straw', 'step', 'dbrown', 9), (.4, 'straw'), (1, 'straw', 'zig', 'black', 10), (.4, 'straw')], st=2), .4), 'bask2': (bands('straw', [(1, 'straw', 'tri', 'black', 10), (.3, 'brick'), (1, 'straw', 'dia', 'brick', 8, 'straw'), (.3, 'black')], st=2), .4), 'splint': (old('weave', (.72, .56, .36), 58, 6, 6), .5), 'birch': (lambda: (lambda a, s: (mix(col((.86, .80, .70), a, .10), np.ones((N, N, 3)) * (.32, .25, .20), blur(s, .8) * .8), (a, 1.5)))(noise(5, 40, 63, 4), (noise(8, 48, 64, 2) > .74) * 1.0), .6), 'birchi': (bands((.62, .42, .26), [(1, (.62, .42, .26), 'leaf', 'cream', 5, 'cream'), (.5, (.62, .42, .26), 'zig', 'cream', 10), (1, (.62, .42, .26), 'spiral', 'cream', 6)], weave_=0, st=1), .5), 'elmb': (old('strands', (.42, .33, .25), 76, 0, dens=22), .7), 'bucks': (cloth((.80, .66, .46), 20, .12), .8), 'buckp': (bands((.80, .66, .46), [(2, (.80, .66, .46)), (1, (.80, .66, .46), 'spiral', 'brick', 5), (.5, (.80, .66, .46), 'tri', 'black', 10), (2, (.80, .66, .46))]), .9), 'beaver': (old('strands', (.34, .22, .14), 77, 0, dens=60), .5), 'deerf': (old('strands', (.62, .44, .28), 74, 0, dens=50), .5), 'bearf': (old('strands', (.16, .12, .10), 75, 0, dens=60), .5), 'iroqp': (carve('clayb', 'tri', 7, .4, st=3), .4), 'stampp': (carve('clayy', 'spiral', 5, .4, st=3), .4), 'wamp': (bands('purple', [(1, 'purple', 'dia', 'white', 8, 'purple'), (.6, 'purple', 'bar', 'white', 20)], weave_=.3), .3), 'corn': (heap(['maize', 'cream', 'bean', 'navy', 'maize'], 9, .1, 2.6, 4), .5), 'beansh': (heap(['bean', 'black', 'cream', 'tan'], 26, .2, 1.5, 5), .3), 'squashh': (heap(['squash', 'leafg', 'ochre'], 5, .1, 1.1, 7), .7), 'acorns': (heap(['tan', 'brown', 'tan'], 18, .15, 1.5, 8), .3), 'berries': (heap(['berry', 'crimson', 'navy'], 26, .15, 1, 9), .25), 'salmon': (lay('salmon', (.60, .26, .18), 7), .7), 'driedf': (lay((.76, .62, .42), (.62, .46, .28), 7), .7), 'steat': (speck((.44, .46, .45), 29, .14, (.60, .62, .60), 7, 1.0), .5), 'shells': (heap(['shell', 'ash', 'white', 'abal'], 11, .15, 1.2, 12), .5), 'carvf': (carve((.46, .32, .20), 'eye', 5, .5), .5), 'pitch': (speck('tar', 30, .2), .5)},
}
SMALL = {'folid': (heap([(.16, .32, .18), (.12, .26, .15), (.22, .38, .22)], 13, .2, 1.6, 8, .42), .9), 'folis': (heap([(.56, .62, .48), (.48, .55, .40), (.64, .69, .56)], 14, .15, 1.9, 9, .5), .9), 'folil': (heap([(.50, .66, .28), (.42, .60, .24), (.60, .72, .36)], 13, .2, 1.4, 10, .48), .9), 'foliy': (heap([(.66, .62, .26), (.54, .58, .22), (.76, .66, .30)], 13, .2, 1.5, 11, .48), .9), 'needle': (old('strands', (.18, .36, .24), 12, 5, .5, 60), .8), 'flowers': (heap([(.90, .52, .60), (.94, .72, .76), (.40, .56, .26)], 13, .1, 1, 13, .5), .8),
         'folir': (heap([(.44, .20, .16), (.34, .36, .18), (.56, .26, .18)], 13, .2, 1.4, 14, .5), .9), 'tareed': (old('strands', (.66, .54, .30), 15, 0, dens=30), .6)}      # half as large, the same for all regions
REGIONS = list(R)
def names(region): return list(CORE) + list(R[region])


def spot(region, name):
    """Where a picture lies on the sheet: (x, y of its corner, side) in shares of the sheet, how many metres one repeat covers (0: once), or a plain colour's middle."""
    if name[0] == '#': i = CN.index(name[1:]); return ('t', (i % 64) * 32 / S, (1936 + 32 * (i // 64)) / S, .40, .125)      # the same colour, grained: for heaps
    if name in COLOURS and name not in CORE and name not in R[region]: i = CN.index(name); return ('c', (i + .5) * 16 / S, (1792 + 8) / S)
    if name in SMALL: i = list(SMALL).index(name); return ('t', i * 128 / S, 1808 / S, SMALL[name][1], .5)
    L = names(region); i = L.index(name); return ('t', (i % 8) * Q / S, (i // 8) * Q / S, (CORE.get(name) or R[region][name])[1])


def sheet(region):
    im = np.zeros((S, S, 3), np.float32); nm = np.zeros((S, S, 3), np.float32); nm[:] = (.5, .5, 1); L = names(region); assert len(L) <= 56, (region, len(L))
    for i, n in enumerate(L):
        fn, m = CORE.get(n) or R[region][n]; rgb, h = fn(); w = Q - 2 * PAD; x, y = (i % 8) * Q, (i // 8) * Q; rgb = np.clip(rgb, 0, 1).astype(np.float32); rgb = rgb * .9 + rgb.mean(2, keepdims=True) * .1
        if h is None: nr = np.zeros((N, N, 3), np.float32); nr[..., 2] = 1
        else: hh, st = h; k = st * 5; gx = (np.roll(hh, -1, 1) - np.roll(hh, 1, 1)) * k; gy = (np.roll(hh, -1, 0) - np.roll(hh, 1, 0)) * k; l = np.sqrt(gx ** 2 + gy ** 2 + 1); nr = np.stack([-gx / l, gy / l, 1 / l], 2)
        for src, dst in ((rgb, im), (nr * .5 + .5, nm)):
            if m: big = np.tile(src, (3, 3, 1)); e = int(round(N * 1.5 * PAD / w)); a = big[N - e:N - e + int(N * 1.5) + 2 * e, N - e:N - e + int(N * 1.5) + 2 * e]; t = np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((Q, Q), Image.LANCZOS), np.float32) / 255
            else: t = np.pad(np.asarray(Image.fromarray((np.clip(src, 0, 1) * 255).astype(np.uint8)).resize((w, w), Image.LANCZOS), np.float32) / 255, ((PAD, PAD), (PAD, PAD), (0, 0)), mode='edge')
            dst[y:y + Q, x:x + Q] = t
    for i, n in enumerate(CN): im[1792:1808, i * 16:i * 16 + 16] = c3(n)
    q = RS(7)
    for i, n in enumerate(CN): g = np.asarray(Image.fromarray(q.randint(0, 255, (22, 22), np.uint8)).resize((32, 32), Image.BICUBIC), np.float32) / 255; im[1936 + 32 * (i // 64):1968 + 32 * (i // 64), (i % 64) * 32:(i % 64) * 32 + 32] = np.array(c3(n)) * (.66 + .46 * g)[..., None]
    for i, (n, (fn, m)) in enumerate(SMALL.items()):
        rgb, h = fn(); h, st = h; k = st * 5; gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k; l = np.sqrt(gx ** 2 + gy ** 2 + 1); nr = np.stack([-gx / l, gy / l, 1 / l], 2) * .5 + .5; e = int(round(N * 1.5 * PAD / (Q - 2 * PAD)))
        for src, dst in ((rgb, im), (nr, nm)): big = np.tile(np.clip(src, 0, 1), (3, 3, 1)); a = big[N - e:N - e + int(N * 1.5) + 2 * e, N - e:N - e + int(N * 1.5) + 2 * e]; dst[1808:1936, i * 128:i * 128 + 128] = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((128, 128), Image.LANCZOS), np.float32) / 255
    os.makedirs(OUT, exist_ok=True); f = os.path.join(OUT, region + '.webp'); Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8)).save(f, quality=88, method=6)
    Image.fromarray((np.clip(nm, 0, 1) * 255).astype(np.uint8)).resize((S // 2, S // 2), Image.LANCZOS).save(f[:-5] + '_n.webp', quality=88, method=6); return region, len(L), os.path.getsize(f) // 1024, os.path.getsize(f[:-5] + '_n.webp') // 1024


if __name__ == '__main__':
    from multiprocessing import Pool
    with Pool(2) as p:
        for r in p.imap(sheet, sys.argv[1:] or REGIONS): print(*r, flush=True)
