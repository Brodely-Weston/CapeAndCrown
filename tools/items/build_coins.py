"""Stage 2.86: a small model of every money in godot/data/currencies.json (godot/assets/coins/<id>.glb: some 2 units across, to be turned over in the
captain's belongings) and its picture (godot/assets/items/coin_<id>.png). The designs are drawn here after the kind of thing each bore.
    python tools/items/build_coins.py [id ...]        (needs bpy, numpy, Pillow with raqm; DejaVu, FreeSerif, Noto Serif CJK, Poppins)
"""
import json, math, os, random, subprocess, sys, tempfile
import bpy, bmesh
import numpy as np
from mathutils import Vector, noise
from PIL import Image, ImageDraw, ImageFilter, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_icons as I
ROOT = I.ROOT; OUT = os.path.join(ROOT, 'godot/assets/coins'); os.makedirs(OUT, exist_ok=True)
DATA = json.load(open(os.path.join(ROOT, 'godot/data/currencies.json')))['currencies']
S = 384; Q = 1000                                                    # a face in the texture; and as it is drawn
METAL = {'gold': ('e2ab3c', .9, .34), 'silver': ('c3c5c6', .9, .36), 'copper': ('a8653a', .85, .45), 'tin': ('a9adb0', .8, .5), 'bronze': ('8f7340', .8, .5), 'brass': ('b5924a', .85, .45), 'brown': ('77563a', .75, .55), 'lead': ('7f7a72', .7, .6)}
rgb = lambda h: np.array([v / 255 for v in bytes.fromhex(h)])


def font(ch, px, bold=True):
    f = {'ar': ['DejaVuSans-Bold.ttf'], 'cjk': ['NotoSerifCJK-Bold.ttc'], 'nag': ['Poppins-Bold.ttf', 'Poppins-SemiBold.ttf', 'Poppins-MediumItalic.ttf'], 'lat': ['FreeSerifBold.ttf', 'DejaVuSerif-Bold.ttf'], 'sym': ['DejaVuSans-Bold.ttf']}[ch]
    for n in f:
        r = subprocess.run(['fc-list', ':', 'file'], capture_output=True, text=True).stdout if not hasattr(font, 'l') else font.l
        font.l = r
        for l in r.split('\n'):
            if l.strip(': ').endswith('/' + n): return ImageFont.truetype(l.strip(': '), px)
    raise SystemExit(f)


# ------------------------------------------------------------------ what is struck on a coin (white on black, Q across)
class Die:
    def __init__(s): s.im = Image.new('L', (Q, Q), 0); s.d = ImageDraw.Draw(s.im)
    def poly(s, p, f=255): s.d.polygon([(x, y) for x, y in p], fill=f)
    def line(s, p, w, f=255):
        s.d.line(p, fill=f, width=int(w), joint='curve')
        for x, y in (p[0], p[-1]): s.dot(x, y, w / 2, f)
    def dot(s, x, y, r, f=255): s.d.ellipse([x - r, y - r, x + r, y + r], fill=f)
    def ring(s, x, y, r, w, f=255): s.d.ellipse([x - r, y - r, x + r, y + r], outline=f, width=int(w))
    def text(s, t, x, y, px, ch='lat', f=255): s.d.text((x, y), t, font=font(ch, int(px)), fill=f, anchor='mm')
    # -- figures
    def man(s, x, y, h, halo=False, staff=0, crown=False, wings=False):
        r = h * .1; s.dot(x, y - h * .42, r)
        s.poly([(x - h * .1, y - h * .3), (x + h * .1, y - h * .3), (x + h * .2, y + h * .5), (x - h * .2, y + h * .5)])
        for k in (-.09, 0, .09): s.line([(x + h * k * .5, y - h * .2), (x + h * k * 1.5, y + h * .47)], h * .018, 90)
        if halo: s.ring(x, y - h * .42, r * 1.75, h * .025)
        if crown: s.crown(x, y - h * .55, h * .2)
        if staff: s.line([(x, y - h * .18), (x + staff * h * .26, y - h * .12)], h * .07); s.line([(x + staff * h * .27, y - h * .5), (x + staff * h * .27, y + h * .5)], h * .03)
        if wings:
            for k in (-1, 1):
                for i in range(5): s.line([(x + k * h * .08, y - h * .22), (x + k * h * (.22 + .05 * i), y - h * (.42 - .13 * i))], h * .05)
    def crown(s, x, y, w):
        s.poly([(x - w / 2, y + w * .25), (x - w * .55, y - w * .2), (x - w * .25, y), (x, y - w * .35), (x + w * .25, y), (x + w * .55, y - w * .2), (x + w / 2, y + w * .25)])
        for k in (-.55, 0, .55): s.dot(x + w * k, y - w * (.38 if k == 0 else .25), w * .07)
        s.line([(x - w * .5, y + w * .36), (x + w * .5, y + w * .36)], w * .09)
    def head(s, x, y, h, k):                                          # in profile, k: which way he looks
        P = [(-.3, .55), (-.28, .2), (-.34, -.1), (-.3, -.4), (-.05, -.52), (.2, -.44), (.27, -.22), (.26, -.1), (.38, .06), (.28, .1), (.3, .2), (.26, .32), (.05, .36), (.12, .55)]
        s.poly([(x + k * a * h, y + b * h) for a, b in P]); s.dot(x + k * .14 * h, y - .1 * h, h * .035, 60)
        for i in range(3): s.line([(x - k * .2 * h, y - .3 * h + i * .18 * h), (x - k * .32 * h, y - .15 * h + i * .2 * h)], h * .04, 120)
        s.crown(x - k * .03 * h, y - .6 * h, h * .5)
    def shield(s, x, y, w, kind='lines'):
        P = [(x - w / 2, y - w * .55), (x + w / 2, y - w * .55), (x + w / 2, y + w * .1)] + [(x + w / 2 * math.cos(t), y + w * .1 + w * .52 * math.sin(t)) for t in np.linspace(0, math.pi, 14)] + [(x - w / 2, y + w * .1)]
        s.poly(P, 110); s.line(P + [P[0]], w * .05)
        if kind == 'quarters':
            s.line([(x, y - w * .5), (x, y + w * .55)], w * .04); s.line([(x - w * .5, y), (x + w * .5, y)], w * .04)
            for a, b, c in ((-.25, -.27, 0), (.25, .24, 0), (.25, -.27, 1), (-.25, .24, 1)):
                if c == 0: s.tower(x + a * w, y + b * w, w * .3)
                else: s.beast(x + a * w, y + b * w, w * .34)
        elif kind == 'lilies':
            for a, b in ((-.22, -.24), (.22, -.24), (0, .2)): s.text('⚜', x + a * w, y + b * w, w * .42, 'sym')
        elif kind == 'dots':
            for a, b in ((-.2, -.25), (.2, -.25), (0, 0), (-.16, .24), (.16, .24)): s.dot(x + a * w, y + b * w, w * .08)
        elif kind == 'cross': s.line([(x, y - w * .5), (x, y + w * .55)], w * .15); s.line([(x - w * .45, y - w * .08), (x + w * .45, y - w * .08)], w * .15)
        elif kind == 'bars':
            for a in (-.3, -.1, .1, .3): s.line([(x + a * w, y - w * .5), (x + a * w, y + w * .35)], w * .07)
    def tower(s, x, y, w):
        s.poly([(x - w / 2, y + w / 2), (x - w / 2, y - w * .1), (x + w / 2, y - w * .1), (x + w / 2, y + w / 2)])
        for k in (-.38, 0, .38): s.poly([(x + (k - .12) * w, y), (x + (k - .12) * w, y - w * (.6 if k == 0 else .42)), (x + (k + .12) * w, y - w * (.6 if k == 0 else .42)), (x + (k + .12) * w, y)])
        s.poly([(x - w * .1, y + w / 2), (x - w * .1, y + w * .22), (x, y + w * .1), (x + w * .1, y + w * .22), (x + w * .1, y + w / 2)], 30)
    def beast(s, x, y, w, horn=0, rider=False, lying=False):
        b = .1 if lying else 0
        s.d.ellipse([x - w * .42, y - w * (.16 - b), x + w * .3, y + w * (.16 + b)], fill=255)
        s.line([(x + w * .2, y), (x + w * .36, y - w * .3)], w * .14); s.d.ellipse([x + w * .28, y - w * .42, x + w * .54, y - w * .24], fill=255)
        for a in (-.34, -.2, .12, .24): s.line([(x + a * w, y + w * .08), (x + (a + (.14 if lying else .03)) * w, y + w * (.26 if lying else .46))], w * .07)
        s.line([(x - w * .4, y - w * .04), (x - w * .52, y - w * .2), (x - w * .42, y - w * .34)], w * .05)
        if horn == 1: s.line([(x + w * .4, y - w * .4), (x + w * .6, y - w * .74)], w * .035)
        if horn == 2: s.line([(x + w * .34, y - w * .4), (x + w * .26, y - w * .58)], w * .05); s.line([(x + w * .42, y - w * .4), (x + w * .5, y - w * .58)], w * .05); s.dot(x + w * .05, y - w * .18, w * .1)
        if rider: s.line([(x - w * .05, y - w * .05), (x - w * .03, y - w * .36)], w * .16); s.dot(x - w * .02, y - w * .5, w * .09); s.line([(x, y - w * .3), (x - w * .3, y - w * .5), (x - w * .5, y - w * .75)], w * .05)
    def keys(s, w=520):
        for k in (-1, 1):
            a, b = (500 + k * w * .42, 500 + w * .5), (500 - k * w * .36, 500 - w * .42); s.line([a, b], w * .07)
            s.ring(a[0], a[1], w * .14, w * .05)
            for t in (0, .14): x, y = b[0] + k * w * t, b[1] + w * t * 1.15; s.line([(x, y), (x - k * w * -.0 + k * w * .16, y - w * .15)], w * .07)


def face(name, sh, which):
    d = Die(); L = sh.get('lines2' if which and 'lines2' in sh else 'lines', [])
    if name == 'figures': d.man(330, 520, 560, True); d.man(655, 545, 470, staff=-.55); d.line([(500, 220), (500, 780)], 20); d.poly([(510, 220), (600, 260), (510, 310)])
    elif name == 'mandorla':
        P = [(500 + 215 * math.sin(t) * abs(math.sin(t)) ** .2, 500 - 335 * math.cos(t)) for t in np.linspace(0, math.tau, 60)]; d.line(P + P[:1], 16); d.man(500, 520, 480, True)
        for i in range(10): t = math.tau * (i + .5) / 10; d.dot(500 + 150 * math.sin(t), 500 - 255 * math.cos(t), 12)
    elif name == 'shield5':
        for x, y in ((500, 500), (500, 300), (500, 700), (300, 500), (700, 500)): d.shield(x, y, 150, 'dots')
        d.ring(500, 500, 330, 14)
    elif name == 'cross_plain': d.poly([(420, 190), (580, 190), (545, 455), (810, 420), (810, 580), (545, 545), (580, 810), (420, 810), (455, 545), (190, 580), (190, 420), (455, 455)])
    elif name == 'cross_long':
        d.line([(500, 60), (500, 940)], 46); d.line([(60, 500), (940, 500)], 46); d.ring(500, 500, 300, 12)
        for x, y in ((380, 380), (620, 380), (380, 620), (620, 620)): [d.dot(x + a, y + b, 28) for a, b in ((0, -32), (-30, 22), (30, 22))]
    elif name == 'cross_potent':
        d.line([(500, 220), (500, 780)], 50); d.line([(220, 500), (780, 500)], 50)
        for a, b in (((400, 220), (600, 220)), ((400, 780), (600, 780)), ((220, 400), (220, 600)), ((780, 400), (780, 600))): d.line([a, b], 46)
        for x, y in ((350, 350), (650, 350), (350, 650), (650, 650)): d.line([(x - 40, y), (x + 40, y)], 18); d.line([(x, y - 40), (x, y + 40)], 18)
    elif name == 'cross_fleury':
        d.line([(500, 270), (500, 730)], 40); d.line([(270, 500), (730, 500)], 40)
        for i in range(4):
            g = Die(); g.text('⚜', 500, 255, 230, 'sym'); d.im.paste(255, (0, 0), g.im.rotate(90 * i)); d.d = ImageDraw.Draw(d.im)
    elif name == 'faces': d.head(330, 560, 400, 1); d.head(670, 560, 400, -1)
    elif name == 'head': d.head(480, 560, 560, -1)
    elif name == 'shield4': d.shield(500, 520, 440, 'quarters'); d.crown(500, 205, 190)
    elif name == 'shield_lily': d.shield(500, 550, 420, 'lilies'); d.crown(500, 255, 250); d.text('✹', 500, 165, 70, 'sym')
    elif name == 'shield_cross': d.line([(500, 130), (500, 870)], 40); d.line([(130, 500), (870, 500)], 40); d.shield(500, 510, 380, 'cross')
    elif name == 'shield_tiara': d.shield(500, 600, 340, 'bars'); [d.crown(500, 340 - i * 55, 200 - i * 50) for i in range(3)]
    elif name == 'shields3': [d.shield(500 + 190 * math.sin(a), 500 - 190 * math.cos(a), 210, k) for a, k in ((0, 'cross'), (math.tau / 3, 'bars'), (-math.tau / 3, 'quarters'))]
    elif name == 'eagle':
        d.line([(500, 380), (500, 640)], 120); d.dot(500, 300, 52); d.poly([(530, 280), (600, 310), (530, 330)]); d.poly([(440, 640), (560, 640), (610, 800), (500, 770), (390, 800)])
        for k in (-1, 1):
            for i in range(6): d.line([(500 + k * 50, 400 + i * 22), (500 + k * (300 - i * 22), 250 + i * 86)], 44)
            d.line([(500 + k * 40, 620), (500 + k * 140, 740)], 24)
    elif name == 'castle': d.tower(500, 560, 480)
    elif name == 'lily': d.text('⚜', 500, 500, 820, 'sym')
    elif name == 'saint': d.man(500, 520, 620, True, 1)
    elif name == 'madonna': d.man(470, 520, 590, True, crown=False); d.man(600, 520, 230, True); d.line([(330, 800), (680, 800)], 30)
    elif name == 'keys': d.keys()
    elif name == 'angel': d.man(490, 440, 500, True, wings=True); d.line([(560, 200), (640, 820)], 20); d.line([(330, 800), (420, 720), (520, 810), (620, 730), (710, 790)], 46); d.dot(725, 770, 36)
    elif name == 'ship':
        d.poly([(220, 600), (780, 600), (720, 760), (290, 760)]); [d.line([(250, 790 + i * 36), (750, 790 + i * 36)], 12) for i in range(2)]
        d.line([(500, 170), (500, 600)], 34); d.line([(390, 270), (610, 270)], 34); d.shield(500, 510, 190, 'quarters'); [d.line([(500, 300), (x, 600)], 10) for x in (250, 750)]
    elif name == 'unicorn': d.beast(470, 560, 600, 1, lying=True); d.crown(655, 470, 110); d.line([(200, 740), (760, 740)], 16)
    elif name == 'sun':
        for i in range(16): t = math.tau * i / 16; r = 330 if i % 2 == 0 else 230; d.poly([(500 + 110 * math.cos(t - .16), 500 + 110 * math.sin(t - .16)), (500 + r * math.cos(t), 500 + r * math.sin(t)), (500 + 110 * math.cos(t + .16), 500 + 110 * math.sin(t + .16))])
        d.dot(500, 500, 105)
    elif name in ('letter_h', 'letter_s'): d.text(name[-1].upper(), 500, 560, 520); d.crown(500, 240, 260)
    elif name == 'crowns3': [d.crown(x, y, 230) for x, y in ((360, 400), (640, 400), (500, 640))]
    elif name == 'crown': d.crown(500, 500, 460)
    elif name == 'horseman': d.beast(470, 560, 640, rider=True)
    elif name == 'russian': [d.text(t, 500 + 20 * i, 290 + 210 * i, 200, 'sym') for i, t in enumerate(L)]
    elif name.startswith('arabic'):
        r = 400
        if name == 'arabic_square':
            d.ring(500, 500, 420, 12); d.poly([(210, 210), (790, 210), (790, 790), (210, 790)], 0); d.line([(210, 210), (790, 210), (790, 790), (210, 790), (210, 210)], 16); r = 270
            for a in range(4): g = Die(); g.text('سلطان', 500, 145, 90, 'ar'); d.im.paste(255, (0, 0), g.im.rotate(90 * a)); d.d = ImageDraw.Draw(d.im)
        if name == 'arabic_circle':
            d.ring(500, 500, 290, 14); r = 250
            for i in range(24): t = math.tau * i / 24; d.dot(500 + 370 * math.cos(t), 500 + 370 * math.sin(t), 22 if i % 3 else 34)
        n = max(1, len(L)); h = min(r * 2 / n * .95, r * 1.1)
        for i, t in enumerate(L):
            f = font('ar', 200); w = f.getlength(t); px = min(h, 200 * r * 1.75 / w * (1 if n == 1 or r > 300 else .9)); d.text(t, 500, 500 + (i - (n - 1) / 2) * r * 1.9 / max(n, 1.3) - px * .05, px, 'ar')
            if sh.get('ropes') and i < n - 1: d.line([(140, 500), (860, 500)], 16)
    elif name == 'seated':
        for x, h in ((370, 480), (640, 420)): d.dot(x, 500 - h * .42, h * .12); d.poly([(x - h * .13, 500 - h * .28), (x + h * .13, 500 - h * .28), (x + h * .1, 620), (x - h * .1, 620)]); d.line([(x - h * .3, 680), (x + h * .28, 690)], h * .17); d.poly([(x - 30, 300 - h * .1), (x + 30, 300 - h * .1), (x, 200 - h * .1)])
        d.line([(170, 780), (830, 780)], 26)
    elif name == 'nagari': [d.text(t, 500, 340 + 320 * i, 270 if i else 330, 'nag') for i, t in enumerate(L)]
    elif name == 'dots_boar': d.line([(260, 600), (420, 420), (640, 440), (740, 620)], 80); d.line([(330, 760), (680, 760)], 50); [d.dot(300 + i * 130, 270, 42) for i in range(4)]
    elif name == 'dots_lines': [d.dot(290 + 140 * i, 620 + 130 * j, 46) for i in range(4) for j in range(2)]; d.line([(250, 360), (500, 260), (760, 380)], 60)
    elif name == 'stick_king':
        d.dot(500, 230, 62); d.line([(500, 300), (500, 560)], 60); d.line([(300, 430), (500, 380), (690, 300)], 40); d.line([(500, 560), (400, 800)], 46); d.line([(500, 560), (610, 800)], 46); [d.dot(250, 560 + i * 80, 34) for i in range(3)]; d.line([(730, 250), (730, 700)], 26)
    elif name == 'bull': d.beast(470, 540, 640, 2); d.line([(180, 860), (800, 860)], 26)
    elif name == 'cast':
        t = sh['cast']; [d.text(c, x, y, 285, 'cjk') for c, x, y in zip(t, (500, 500, 795, 205), (205, 795, 500, 500))]; d.d.rectangle([345, 345, 655, 655], outline=255, width=26)
    elif name == 'plain': d.d.rectangle([345, 345, 655, 655], outline=255, width=26)
    elif name == 'ring': d.ring(500, 500, 150, 24)
    return d.im


def legend(t, r, px):
    """Words set round the edge, from the top, sunwise."""
    im = Image.new('L', (Q, Q), 0); f = font('lat', px); t = '✠ ' + ' · '.join(t.split(' ')) if t else ''; n = len(t)
    for i, ch in enumerate(t):
        g = Image.new('L', (Q, Q), 0); ImageDraw.Draw(g).text((500, 500 - r), ch, font=f if ch != '✠' else font('sym', px), fill=255, anchor='mm'); im.paste(255, (0, 0), g.rotate(-360 * i / n, Image.BICUBIC))
    return im


def strike(sh, which, metal, rng):
    """The face as height and as colour."""
    base, met, rough = METAL[metal]; kind = sh.get('front' if which == 0 else 'back', sh.get('kind')); leg = sh.get('legend' if which == 0 else 'legend2', '') or ''
    dev = face(kind, sh, which)
    if leg: k = .76; g = dev.resize((int(Q * k), int(Q * k)), Image.LANCZOS); dev = Image.new('L', (Q, Q), 0); dev.paste(g, ((Q - g.width) // 2, (Q - g.height) // 2))
    elif sh.get('kind') == 'coin': k = .86; g = dev.resize((int(Q * k), int(Q * k)), Image.LANCZOS); dev = Image.new('L', (Q, Q), 0); dev.paste(g, ((Q - g.width) // 2, (Q - g.height) // 2))
    d = ImageDraw.Draw(dev)
    if sh.get('kind') == 'coin' and sh['d'] > 10 and not sh.get('oval'):
        n = 90 if sh['d'] > 15 else 46
        for i in range(n): a = math.tau * i / n; d.ellipse([500 + 462 * math.cos(a) - 11, 500 + 462 * math.sin(a) - 11, 500 + 462 * math.cos(a) + 11, 500 + 462 * math.sin(a) + 11], fill=200)
        if leg: d.ellipse([500 - 345, 500 - 345, 500 + 345, 500 + 345], outline=170, width=10)
    h = np.asarray(dev).astype(np.float32) / 255
    if leg: h = np.maximum(h, np.asarray(legend(leg, 402, 88)).astype(np.float32) / 255 * .9)
    for i in range(sh.get('chops', 0) if which == 0 else sh.get('chops', 0) // 2):
        g = Die(); x, y = 500 + 330 * math.cos(i * 2.4 + which), 500 + 330 * math.sin(i * 2.4 + which); g.dot(x, y, 52); g.ring(x, y, 24, 12, 0); g.dot(x, y, 9, 0); h -= np.asarray(g.im).astype(np.float32) / 255 * .9
    small = lambda a, s: np.asarray(Image.fromarray(a.astype(np.float32), 'F').resize((s, s), Image.BOX if s <= Q else Image.BICUBIC))
    blur = lambda a, r: np.asarray(Image.fromarray(np.clip(a * 90 + 128, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 90 - 128 / 90
    h = small(h, S); hh = blur(h, 1.1) * .55 + blur(h, 3.2) * .6
    nz = np.zeros((S, S), np.float32)
    for s, a in ((7, .5), (19, .3), (61, .2), (S // 3, .14)): nz += small(rng.normal(0, 1, (s, s)), S) * a
    hh += nz * .07 * (1.6 if metal in ('bronze', 'brown', 'copper', 'tin') else 1)
    low = np.clip(blur(h, 7) - blur(h, 1.2), 0, 1); c = rgb(base)[None, None] * (1.0 + nz[..., None] * .07)
    dirt = np.clip(low * 1.7 + np.clip(nz, 0, 1) * .12, 0, .75)[..., None]
    c = c * (1 - dirt) + rgb(base)[None, None] * np.array([.30, .24, .2]) * dirt; c += (np.clip(blur(h, 1.2), 0, 1) * .06)[..., None]
    if metal in ('bronze', 'brown', 'copper'): g = np.clip(nz * .9 - .25, 0, .5)[..., None] * (.3 + low[..., None]); c = c * (1 - g) + rgb('5e8570') * g
    return hh, np.clip(c, 0, 1)


def image(a, name, data=False):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)); f = os.path.join(TMP, name + '.jpg'); im.save(f, quality=90, subsampling=0); b = bpy.data.images.load(f); b.pack()
    if data: b.colorspace_settings.name = 'Non-Color'
    return b


def normal(h, k=7.0):
    gy, gx = np.gradient(h); n = np.stack([-gx * k, gy * k, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); return n * .5 + .5


def mat(col, nor, met, rough, name='m'):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Metallic'].default_value = met; b.inputs['Roughness'].default_value = rough
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = image(col, name + 'c'); nt.links.new(t.outputs[0], b.inputs['Base Color'])
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = image(nor, name + 'n', True); u = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t.outputs[0], u.inputs['Color']); nt.links.new(u.outputs[0], b.inputs['Normal'])
    return m


def stuff(col, met=0.0, rough=.7, col2=None, bump=1.0, streak=(1, 1), name='s', px=192, f=5):
    """Any other substance: a tile of it."""
    rng = np.random.default_rng(len(name) * 7 + 3); n = np.zeros((px, px), np.float32)
    for s, a in ((f, .5), (f * 3, .3), (f * 8, .2), (px // 3, .12)):
        g = rng.normal(0, 1, (max(2, int(s * streak[1])), max(2, int(s * streak[0])))).astype(np.float32); g = np.pad(g, 2, mode='wrap'); im = Image.fromarray(g, 'F'); kx, ky = px / (g.shape[1] - 4), px / (g.shape[0] - 4)
        n += np.asarray(im.resize((int(g.shape[1] * kx), int(g.shape[0] * ky)), Image.BICUBIC).crop((int(2 * kx), int(2 * ky), int(2 * kx) + px, int(2 * ky) + px))) * a
    t = np.clip(n * .8 + .5, 0, 1)[..., None]; c = rgb(col) * (1 - t) + rgb(col2 or col) * t; c = c * (1 + .06 * n[..., None])
    return mat(c, normal(n * .25 * bump, 6), met, rough, name)


def metal(k, **a): c, m, r = METAL[k]; return stuff(c, m, r, a.pop('col2', None) or '%02x%02x%02x' % tuple(int(v * 255 * .82) for v in rgb(c)), name=k, **a)


def uv(o, k=.5):
    """A tile laid on from whichever side a face looks."""
    me = o.data; l = me.uv_layers.get('UVMap') or me.uv_layers.new(name='UVMap')
    for p in me.polygons:
        a = max(range(3), key=lambda i: abs(p.normal[i])); i, j = [(1, 2), (0, 2), (0, 1)][a]
        for q in p.loop_indices: v = me.vertices[me.loops[q].vertex_index].co; l.data[q].uv = (v[i] * k, v[j] * k)
    return o


def blob(r, m, at, sc=(1, 1, 1), rough=0.0, seed=0, rot=(0, 0, 0), sub=2):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    for v in bm.verts: v.co = Vector((v.co.x * sc[0], v.co.y * sc[1], v.co.z * sc[2])) * (1 + rough * noise.noise(v.co * (2.2 / r) + Vector((seed, 0, 0))))
    return uv(I.obj(bm, m, at, rot), 1.0)


def disc(m, R=1.0, thick=.1, hole=0.0, out=None, seed=0, n=72, at=(0, 0, 0), rot=(0, 0, 0), rings=5):
    """A struck or cast piece lying flat: front up, on the left half of the picture. hole: half the side of a square one. out(angle): the edge."""
    bm = bmesh.new(); l = bm.loops.layers.uv.new('UVMap'); rnd = random.Random(seed); ph = [rnd.uniform(0, 6.28) for _ in range(4)]
    edge = lambda a: (out(a) if out else 1.0) * R * (1 + .006 * math.sin(3 * a + ph[0]) + .005 * math.sin(5 * a + ph[1]) + .003 * math.sin(11 * a + ph[2]))
    inner = lambda a: hole / max(abs(math.cos(a)), abs(math.sin(a))) if hole else 0.0
    def put(top):
        z = thick / 2 * (1 if top else -1); V = []
        for i in range(rings + 1):
            k = i / rings
            if i == 0 and not hole: V.append([bm.verts.new((0, 0, z))] * n); continue
            r = [inner(a) + (edge(a) - inner(a)) * k for a in (math.tau * j / n for j in range(n))]
            V.append([bm.verts.new((r[j] * math.cos(math.tau * j / n), r[j] * math.sin(math.tau * j / n), z + (thick * .1 * (1 if top else -1) if i == rings else 0))) for j in range(n)])
        return V
    T, B = put(True), put(False)
    def tile(f, top):
        f.smooth = True
        for q in f.loops: x, y = q.vert.co.x / R, q.vert.co.y / R; u_ = .5 + x * .49; q[l].uv = ((u_ if top else 1 - u_) * .5 + (0 if top else .5), .5 + y * .49)
    for V, top in ((T, True), (B, False)):
        for a, b in zip(V, V[1:]):
            for j in range(n):
                k = (j + 1) % n; q = [a[j], b[j], b[k], a[k]] if a[j] is not a[k] else [a[j], b[j], b[k]]
                tile(bm.faces.new(q if top else q[::-1]), top)
    for a, b in ((B[-1], T[-1]),) + (((T[0], B[0]),) if hole else ()):
        for j in range(n): k = (j + 1) % n; tile(bm.faces.new([a[j], a[k], b[k], b[j]]), True)
    return I.obj(bm, m, at, rot)


def minted(c, metal_=None, sh=None):
    sh = sh or c['shape']; rng = np.random.default_rng(sum(map(ord, c['name']))); mt = metal_ or c['metal']; F = [strike(sh, i, mt, rng) for i in (0, 1)]
    return mat(np.concatenate([F[0][1], F[1][1]], 1), np.concatenate([normal(F[0][0]), normal(F[1][0])], 1), METAL[mt][1], METAL[mt][2], 'coin')


# ------------------------------------------------------------------ the pieces. Each is called twice: for its model and for its picture (pic)
def k_coin(c, pic):
    sh = c['shape']; m = minted(c); o = sh.get('oval'); out = (lambda a: math.hypot(math.cos(a), o * math.sin(a)) * (1 + .05 * math.sin(2 * a + 1))) if o else None
    t = sh.get('thick', 1.9) * 2 / sh['d'] * .75
    if not pic: disc(m, 1, t, out=out, rot=(math.pi / 2, 0, 0), seed=len(c['name'])); return
    disc(m, 1, t, out=out, rot=(.95, 0, .28), at=(.38, -.5, 1.0)); disc(m, 1, t, out=out, rot=(math.pi - .9, 0, math.pi + .1), at=(-.5, .45, 1.15), seed=4)


def k_square(c, pic):
    sh = dict(c['shape']); sh.update(front='arabic', back='arabic', d=9); m = minted(c, sh=sh); out = lambda a: .8 * min(1.34, 1 / max(abs(math.cos(a)), abs(math.sin(a))))
    if not pic: disc(m, 1, .07, out=out, rot=(math.pi / 2, 0, 0)); return
    disc(m, 1, .07, out=out, rot=(.95, 0, .3), at=(.4, -.5, 1)); disc(m, 1, .07, out=out, rot=(math.pi - .9, 0, math.pi - .15), at=(-.5, .4, 1.1))


def k_larin(c, pic):
    m = metal('silver', streak=(1, 4)); P = [(-.95 + 1.75 * i / 14, .2 + .03 * math.sin(i), .0) for i in range(15)] + [(.8 + .24 * math.sin(a), .2 * math.cos(a), 0) for a in np.linspace(.3, math.pi - .3, 9)] + [(.8 - 1.6 * i / 14, -.2 - .02 * math.sin(i * 1.3), 0) for i in range(15)]
    o = uv(I.tube(P, .135, m, 14))
    for v in o.data.vertices:                                         # (hammered flat where the die struck)
        k = math.exp(-((v.co.x + .55) / .5) ** 2); v.co.z *= 1 - .45 * k; v.co.y *= 1 + .35 * k
    for i in range(8): blob(.045, m, (-.75 + .07 * i, .2 * (1 if i % 2 else -1), .09), (1.4, .7, .4), sub=1)
    if pic: o.rotation_euler = (0, 0, .5)


def k_quill(c, pic):
    q = stuff('e6dcc2', 0, .35, 'cdbd97', .3, (1, 6), 'quill'); g = metal('gold', f=14, bump=3); s = stuff('a01f1c', 0, .25, name='seed'); k = stuff('17120f', 0, .3, name='eye')
    uv(I.tube([(-1.2 + 2.2 * i / 20, .35 + .05 * math.sin(i / 7), .2) for i in range(21)], .15, q, 16, lambda t: .55 + .45 * min(1, t * 2.2))); uv(I.tube([(1.0, .36, .2), (1.14, .36, .2)], .12, g, 12))
    b = stuff('7d6a50', 0, .9, '9a8768', 1, (1, 8), 'barb'); [blob(.13, b, (-1.15 - .09 * i, .33, .2), (1.3, .5 + .25 * i, .12), .2, i) for i in range(4)]
    rnd = random.Random(3); blob(.45, g, (.45, -.45, 0), (1.25, .95, .42), .35, 2, sub=4)
    for i in range(46): a = rnd.uniform(0, 6.28); r = rnd.uniform(.35, .85); blob(rnd.uniform(.02, .05), g, (.45 + r * math.cos(a), -.45 + r * .8 * math.sin(a), .02), rough=.3, seed=i, sub=1)
    for x, y in ((-.55, -.3), (-.75, -.55), (-.42, -.62)): blob(.085, s, (x, y, .08), (1.15, 1, 1)); blob(.04, k, (x + .03, y - .06, .12))


def k_manilla(c, pic):
    m = metal('copper', bump=1.6); P = [(math.cos(a), math.sin(a), 0) for a in np.linspace(math.radians(112), math.radians(428), 44)]; fl = lambda t: 1 + 1.25 * max(0, (abs(t - .5) - .4) / .1) ** 2
    o = uv(I.tube(P, .17, m, 16, fl))
    if not pic: o.rotation_euler = (math.pi / 2, 0, 0)


def shell(kind, at, rnd):
    if kind == 'cowrie':
        rot = (rnd.uniform(-.7, .7) + (math.pi if rnd.random() < .45 else 0), rnd.uniform(-.5, .5), rnd.uniform(0, 6.28)); r = .15; blob(r, rnd.choice(M['sh']), at, (1.12, .8, .6), rot=rot)
        q = Vector(at) + __import__('mathutils').Euler(rot).to_matrix() @ Vector((0, 0, -.084)); blob(.12, M['slit'], q, (1.0, .12, .12), rot=rot, sub=1)
    else: blob(.075, rnd.choice(M['sh']), at, (1.9, .85, .85), rot=(rnd.uniform(0, 6), rnd.uniform(-.5, .5), rnd.uniform(0, 6.28)), sub=2)


M = {}
def k_shells(c, pic):
    sh = c['shape']; rnd = random.Random(5); cow = sh['shell'] == 'cowrie'
    M['sh'] = [stuff(a, 0, .22, b, .2, name=a) for a, b in ((('efe6cf', 'd9c89e'), ('f3ecdc', 'e3cf9c'), ('e0cfae', 'c6a878')) if cow else (('a9a39a', '7d766e'), ('c3bcae', '8f877a'), ('8e8780', '5f5954')))]; M['slit'] = stuff('5b432c', 0, .8, name='slit')
    if sh['holder'] == 'basket':
        b = stuff('b08a52', 0, .9, '7e5c30', 2.4, (10, 2), 'wick'); I.lathe([(0, 0), (.62, 0), (.8, .25), (.86, .55), (.84, .6), (.76, .55), (.7, .4), (0, .4)], b, n=28); uv(bpy.context.collection.objects[-1], 1.2)
        for i in range(4): uv(I.tube([(r_ * math.cos(a), r_ * math.sin(a), z) for a in np.linspace(0, math.tau, 33)], .035, b, 6)) if (z := .08 + .15 * i) is not None and (r_ := .68 + .06 * i) else 0
        for i in range(95): a = rnd.uniform(0, 6.28); r = .72 * math.sqrt(rnd.random()); shell('olive', (r * math.cos(a), r * math.sin(a), .5 + .22 * (1 - (r / .75) ** 2) + rnd.uniform(0, .05)), rnd)
        for i in range(9): a = -1.9 + rnd.uniform(-.8, .8); r = rnd.uniform(1.0, 1.25); shell('olive', (r * math.cos(a), r * math.sin(a), .07), rnd)
    else:
        b = stuff('a79a63', 0, .9, '6f6a3a', 2.2, (2, 12), 'leaf'); rope = stuff('7a5a34', 0, .95, '5a4022', 2, (8, 2), 'coir')
        blob(.8, b, (-.15, .25, .6), (1.0, .88, .78), .1, 4, sub=4); [uv(I.tube([(-.15 + .82 * math.cos(a) * math.cos(t), .25 + .74 * math.sin(a) * math.cos(t), .6 + .66 * math.sin(t)) for t in np.linspace(0, math.tau, 33)], .035, rope, 6)) for a in (.3, 1.4, 2.5)]
        for i in range(26): a = -1.3 + rnd.uniform(-1.3, 1.3); r = rnd.uniform(.85, 1.3); shell('cowrie', (-.15 + r * math.cos(a), .25 + r * math.sin(a), .1 + (.14 if r < 1 else 0)), rnd)


def k_purse(c, pic):
    m = minted(c, sh=dict(kind='coin', front='arabic', back='arabic', d=14, lines=c['shape']['lines'])); cl = stuff('8d4b2c', 0, .95, '6b341d', 1.6, (6, 6), 'bag'); r = stuff('d2bd8a', 0, .9, name='cord')
    I.lathe([(0, 0), (.5, .02), (.68, .2), (.7, .45), (.52, .78), (.22, .98), (.2, 1.04), (.3, 1.2), (.38, 1.28), (.3, 1.24), (.14, 1.08), (0, 1.05)], cl, (-.25, .3, 0), n=30); o = uv(bpy.context.collection.objects[-1], .8)
    for v in o.data.vertices: a = math.atan2(v.co.y, v.co.x); v.co.x *= 1 + .07 * math.sin(7 * a) * min(1, v.co.z); v.co.y *= 1 + .07 * math.sin(7 * a) * min(1, v.co.z)
    uv(I.tube([(-.25 + .23 * math.cos(a), .3 + .23 * math.sin(a), 1.0) for a in np.linspace(0, math.tau, 25)], .04, r, 8)); uv(I.tube([(-.05, .15, 1.0), (.1, -.1, .8), (.14, -.24, .55)], .025, r, 6))
    for i, (x, y, z, a, b) in enumerate([(.55, -.45, .05, 0, 0), (.85, -.2, .05, .05, 0), (.68, -.38, .14, .12, -.1), (.1, -.72, .05, 0, 0), (-.25, -.68, .05, math.pi, 0), (.35, -.75, .15, .25, .1), (.95, -.62, .05, math.pi, 0)]): disc(m, .24, .06, n=28, rings=2, at=(x, y, z), rot=(a, b, i * 1.1), seed=i)


def k_salt(c, pic):
    m = stuff('e4dfd4', 0, .5, 'b7b0a5', 2.4, name='salt', f=7); r = stuff('b79a55', 0, .9, '8a7038', 2, (1, 8), 'reed'); o = uv(I.box(2.3, .42, .36, m, (0, 0, .2), bev=.07), .9)
    for v in o.data.vertices: v.co.y *= 1 - .18 * abs(v.co.x / 1.15) ** 3; v.co += Vector((noise.noise(v.co * 3) * .03, noise.noise(v.co * 3 + Vector((5, 0, 0))) * .03, noise.noise(v.co * 3 + Vector((0, 9, 0))) * .03))
    for x in (-.5, 0, .5): uv(I.box(.11, .47, .41, r, (x, 0, .2), bev=.02), 2)


def k_ganza(c, pic):
    m = metal('lead', bump=3, f=8, col2='8b6f4c'); blob(1.0, m, (0, 0, .2), (1.05, .85, .3), .22, 3, sub=5); blob(.3, m, (.95, -.62, .1), (1, .9, .5), .3, 8, sub=3); blob(.2, m, (-.9, -.7, .08), (1, 1, .5), .3, 5, sub=3)


def k_bullet(c, pic):
    m = metal('silver', bump=1.5)
    def one(at, rot, k):
        P = [(.5 * math.cos(a) * k, .5 * math.sin(a) * k, 0) for a in np.linspace(math.radians(-72), math.radians(252), 34)]; o = uv(I.tube(P, .47 * k, m, 18, lambda t: .6 + .4 * math.sin(math.pi * t) ** .7))
        for v in o.data.vertices: v.co.z *= .95
        for x, y, z in ((0, .93, .1), (.25, .55, .42)):
            for i in range(6): a = i * math.tau / 6; w = blob(.05 * k, m, (0, 0, 0), sub=1); w.location = Vector((x * k + .07 * k * math.cos(a), y * k, z * k + .07 * k * math.sin(a))); w.parent = o
        o.location = at; o.rotation_euler = rot
    one((0, 0, .55), (.5, 0, .2), 1.0); one((1.1, -.55, .3), (1.2, .3, 1.6), .5) if pic else one((1.25, -.1, .25), (1.2, .3, 1.6), .45)


def k_ring(c, pic):
    m = metal('gold', bump=1.2); P = [(.72 * math.cos(a), .72 * math.sin(a), 0) for a in np.linspace(math.radians(97), math.radians(443), 48)]; o = uv(I.tube(P, .3, m, 20, lambda t: .72 + .28 * math.sin(math.pi * t) ** .6))
    o.rotation_euler = (math.pi / 2, 0, 0) if not pic else (.5, 0, .3)
    for k in (-1, 1): w = uv(I.tube([(.72 * math.cos(a), .72 * math.sin(a), 0) for a in np.linspace(math.radians(90 + k * 9), math.radians(90 + k * 13), 3)], .245, m, 16)); w.rotation_euler = o.rotation_euler


def k_sycee(c, pic):
    m = metal('silver', bump=2.0); N = 56
    def one(at, rz, k):
        bm = bmesh.new(); R = []
        for a_, b_, z, up in ((.01, .01, 0, 0), (.5, .3, 0, 0), (.58, .36, .1, .05), (.8, .47, .42, .3), (1.0, .56, .6, .5), (.9, .46, .58, .46), (.6, .32, .42, .16), (.01, .01, .4, 0)):
            R.append([bm.verts.new((a_ * math.copysign(abs(math.cos(t)) ** .8, math.cos(t)) * k, b_ * (1 - .22 * math.cos(t * 2 + math.pi) * -1 * (a_ > .55)) * math.sin(t) * k, (z + up * abs(math.cos(t)) ** 3) * k)) for t in [math.tau * i / N for i in range(N)]])
        for a, b in zip(R, R[1:]):
            for i in range(N): bm.faces.new((a[i], a[(i + 1) % N], b[(i + 1) % N], b[i]))
        bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); return uv(I.obj(bm, m, at, (0, 0, rz)), .8)
    one((0, 0, 0), .35, 1.0); s = one((.95, -.75, .0), 1.2, .45)
    d = stuff('2c2622', 0, .6, name='chop'); [blob(.05, d, (x, y, .415), (1, 1, .1), sub=1) for x, y in ((-.05, .0), (.08, .05), (.0, .1))]


def k_string(c, pic):
    sh = c['shape']; mt = sh['col']; m = minted(c, mt, dict(kind='cast', front='cast', back='plain', cast=sh['cast']) if 'cast' in sh else dict(kind='coin', front='arabic', back='arabic', d=9, lines=sh['lines'])); sq = 'cast' in sh
    rope = stuff('8d6a3c', 0, .95, '5f4422', 2, (8, 2), 'rope'); rnd = random.Random(7); n = sh['n']; R = .36; T = .05
    L = n * T; a0 = L / 2.0; rad = L / (math.pi * (1.62 if sh.get('loop') else .95)); pts = []
    for i in range(n): a = -math.pi / 2 - a0 / rad + (i + .5) * T / rad * 1.0; pts.append((rad * math.cos(a + math.pi), rad * math.sin(a + math.pi), a + math.pi))
    for i, (x, y, a) in enumerate(pts): disc(m, R * rnd.uniform(.96, 1.0), T * .86, .085 if sq else .05, n=20, rings=1, at=(x + rnd.uniform(-.015, .015), y + rnd.uniform(-.015, .015), R + rnd.uniform(-.012, .02)), rot=(0, math.pi / 2, a + math.pi / 2), seed=i)
    for k, e in ((1, pts[-1]), (-1, pts[0])):
        d = Vector((-math.sin(e[2]), math.cos(e[2]), 0)) * k; p = Vector((e[0], e[1], R)); uv(I.tube([p - d * .2, p + d * .1, p + d * .3 + Vector((0, 0, -.1)), p + d * .5 + Vector((0, 0, -.3)), p + d * .78 + Vector((.05, 0, -.33))], .035, rope, 6)); blob(.075, rope, p + d * .09, sub=2)
    disc(m, .62, .06, .15 if sq else .07, at=(0, -rad * .2 + (.1 if sh.get('loop') else -.15), .52), rot=(1.15, 0, .12), n=56)


def k_bolt(c, pic):
    m = stuff('ddd5c0', 0, .95, 'c9bfa6', 1.3, (22, 22), 'weave', f=4); b = stuff('2f4a6b', 0, .95, '23384f', 1, (12, 4), 'band'); s = stuff('a82f24', 0, .9, name='seal')
    for i in range(6): uv(I.box(2.1 - .02 * (i % 2), .92, .135, m, (.012 * (i % 3), .01 * (i % 2), .08 + .13 * i), (0, 0, .008 * (i % 3 - 1)), .06), 1.5)
    for x in (-.55, .55): uv(I.box(.12, .98, .84, b, (x, 0, .41), bev=.03), 1)
    uv(I.box(.3, .3, .012, s, (0, -.05, .815), (0, 0, .05), 0), 1); uv(I.box(.17, .17, .014, m, (0, -.05, .816), (0, 0, .05), 0), 1)


def k_beans(c, pic):
    M_ = [stuff(a, 0, .6, b, 1.2, name=a) for a, b in (('6a3b22', '4c2816'), ('7c4a2c', '5a321c'), ('8b5a3a', '66402a'))]; g = stuff('b9793d', 0, .5, '8c5226', .8, name='gourd'); rnd = random.Random(9)
    I.lathe([(0, 0), (.45, .02), (.78, .22), (.98, .55), (.93, .56), (.72, .28), (.4, .12), (0, .1)], g, n=36); uv(bpy.context.collection.objects[-1])
    for i in range(120): a = rnd.uniform(0, 6.28); r = .82 * math.sqrt(rnd.random()); blob(.1, M_[i % 3], (r * math.cos(a), r * math.sin(a), .46 + .24 * (1 - (r / .85) ** 2) + rnd.uniform(0, .04)), (1.25, .78, .55), .12, i, (rnd.uniform(-.6, .6), rnd.uniform(-.6, .6), rnd.uniform(0, 6.28)))
    for i in range(7): a = -1.6 + rnd.uniform(-.9, .9); r = rnd.uniform(1.05, 1.3); blob(.1, M_[i % 3], (r * math.cos(a), r * math.sin(a), .06), (1.25, .78, .55), .12, i, (0, 0, rnd.uniform(0, 6.28)))


def leaf(P, m, t, at=(0, 0, 0), rot=(0, 0, 0)):
    bm = bmesh.new(); f = bm.faces.new([bm.verts.new((x, y, 0)) for x, y in P]); e = bmesh.ops.extrude_face_region(bm, geom=[f]); bmesh.ops.translate(bm, verts=[v for v in e['geom'] if isinstance(v, bmesh.types.BMVert)], vec=(0, 0, t)); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return uv(I.obj(bm, m, at, rot, False), .7)


def k_tajadera(c, pic):
    m = metal('copper', bump=2, col2='6f5a3c'); A = [(.17, -1.0), (.15, -.2), (.2, .1), (.45, .3), (.8, .3), (1.0, .12), (.98, -.08), (.84, -.1), (.86, -.02), (.9, .0), (1.06, .22), (.98, .48), (.72, .66), (.35, .76), (0, .8)]; P = A + [(-x, y) for x, y in A[:-1]][::-1]
    o = leaf(P, m, .06); o.rotation_euler = (math.pi / 2, 0, 0) if not pic else (.7, 0, .25)


def k_axes(c, pic):
    m = metal('copper', bump=2, col2='7d6242'); r = stuff('cdbb94', 0, .9, name='cot'); P = [(-.16, -.9), (.16, -.9), (.2, .1), (.3, .45), (.62, .78), (.3, .92), (0, .95), (-.3, .92), (-.62, .78), (-.3, .45), (-.2, .1)]
    for i in range(10): leaf(P, m, .035, (.014 * (i % 3), .02 * (i % 2), .055 * i), (0, 0, .05 * math.sin(i * 2.1)))
    for y in (-.45, -.37, -.05): uv(I.box(.47, .06, .66, r, (0, y, .28), (0, 0, .05), .02), 1)


def bead(P, r, t, mats, at_, n=9):
    """Little discs along a line, all in one mesh for each colour."""
    B = [bmesh.new() for _ in mats]
    for i, p in enumerate(P):
        q = Vector(P[min(i + 1, len(P) - 1)]) - Vector(P[max(i - 1, 0)]); M_ = q.to_track_quat('Z', 'Y').to_matrix().to_4x4(); M_.translation = Vector(p); bmesh.ops.create_cone(B[at_(i)], cap_ends=True, segments=n, radius1=r, radius2=r, depth=t, matrix=M_)
    for b, m in zip(B, mats): uv(I.obj(b, m, smooth=False), 2)


def k_beads(c, pic):
    sh = c['shape']; ms = [stuff(x, 0, .35, name=x, bump=.4) for x in sh['cols']]; P = []; n = 300
    for i in range(n): t = i / n; a = t * math.tau * 3.0; R = .62 + .28 * math.sin(a * .9 + .4) * .5 + .18 * t; P.append((R * 1.25 * math.cos(a), R * math.sin(a), .07 + .11 * (t * 3 % 1) * 0 + .09 * int(t * 3) + .03 * math.sin(a * 5)))
    bead(P, .07, .05, ms, lambda i: (i * 7 // 5) % 3)


def k_strands(c, pic):
    sh = c['shape']; ms = [stuff(x, 0, .4, name=x, bump=.4) for x in sh['cols']]; w = stuff('3b2413', 0, .4, '6b4521', name='turtle')
    for j in range(7): bead([(-1.15 + 2.3 * i / 62, (j - 3) * .115 + .03 * math.sin(i * .12 + j * .4), .1 + .1 * math.sin(math.pi * i / 62) + .02 * (j % 2)) for i in range(63)], .05, .03, ms, lambda i: [0, 0, 0, 1, 1, 2, 1, 1, 0, 3, 3, 1, 2, 2, 1, 0][(i // 4) % 16], 7)
    for x in (-1.2, -.4, .4, 1.2): uv(I.box(.07, .9, .1, w, (x, 0, .13 + .09 * (abs(x) < 1)), bev=.02), 1)
    bead([(1.25 + .12 * i / 2, .1 * math.sin(i), .1) for i in range(6)], .06, .05, [ms[1]], lambda i: 0); bead([(-1.25 - .12 * i / 2, .1 * math.sin(i), .1) for i in range(6)], .06, .05, [ms[1]], lambda i: 0)


def k_clamring(c, pic):
    m = stuff('efe8d6', 0, .28, 'e6d09a', .5, name='clam', f=3); I.lathe([(.56, -.17), (.84, -.2), (.97, -.12), (1.0, 0), (.97, .12), (.84, .2), (.56, .17), (.53, .0), (.56, -.17)], m, n=64); o = uv(bpy.context.collection.objects[-1], .35)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if len(f.verts) > 4], context='FACES'); bm.to_mesh(o.data)
    o.rotation_euler = (math.pi / 2, 0, 0) if not pic else (.5, .1, 0)


def build(id):
    global TMP
    c = DATA[id]; f = globals()['k_' + c['shape']['kind']]; TMP = tempfile.mkdtemp()
    bpy.ops.wm.read_factory_settings(use_empty=True); f(c, False); bpy.context.view_layer.update(); O = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    for o in O: o.data.transform(o.matrix_world); o.parent = None; o.matrix_world.identity()
    for o in O: o.select_set(True)
    bpy.context.view_layer.objects.active = O[0]
    if len(O) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; V = np.array([v.co for v in o.data.vertices]); mid = (V.max(0) + V.min(0)) / 2; k = 2 / max(V.max(0) - V.min(0))
    for v in o.data.vertices: v.co = (v.co - Vector(mid)) * k
    o.name = id; tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, id + '.glb'), export_format='GLB', export_yup=True, export_animations=False, export_image_format='JPEG', export_image_quality=82, use_selection=True)
    def g(): f(c, True)
    g.__name__ = 'coin_' + id; I.picture(g)
    print('%-15s %6d tris %5d KB' % (id, tris, os.path.getsize(os.path.join(OUT, id + '.glb')) // 1024), flush=True)


if __name__ == '__main__':
    for i in sys.argv[1:] or DATA: build(i)
