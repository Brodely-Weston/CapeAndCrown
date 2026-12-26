"""Draws street plans of data/town_plans to look at:  python tools/towns/draw_plans.py OUT.jpg [columns] ports..."""
import sys, os, json, math, glob
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import build_layouts as bl
C = {'residential': (205, 190, 160), 'commercial': (222, 160, 88), 'industrial': (150, 150, 165), 'fishery': (128, 168, 190), 'civic': (200, 120, 96), 'worship': (170, 90, 150), 'harbour': (110, 130, 110), 'defence': (90, 80, 75)}


def draw(pid, W=620):
    for f in glob.glob(os.path.join(bl.OUT, '*.json')):
        d = json.load(open(f))
        if pid in d: p = d[pid]; break
    g = json.load(open(os.path.join(bl.GROUND, pid + '.json'))); B = bl.CUL[p['culture']]['B']; by = {b.get('model', b['name']): b for b in B.values()}; xs = [q for q in p['outline']] + [[b[1], b[2]] for b in p['buildings']]; a, b = min(q[0] for q in xs) - 14, max(q[0] for q in xs) + 14; c, e = min(q[1] for q in xs) - 26, max(q[1] for q in xs) + 14; k = W / max(b - a, e - c); im = Image.new('RGB', (W, W + 18), (60, 90, 110)); dr = ImageDraw.Draw(im); P = lambda t, u: ((t - a) * k, W - (u - c) * k + 18)
    import numpy as np
    h = np.array(g['h'], float).reshape(g['nu'], g['nt']) / 100; st = g['step']
    for i in range(g['nu']):
        for j in range(g['nt']):
            if h[i, j] > 0.8:
                t, u = g['t0'] + j * st, g['u0'] + i * st; v = min(60, int(h[i, j] * 2.2)); x, y = P(t, u)
                if -5 < x < W + 5 and 10 < y < W + 24: dr.rectangle((x - st * k / 2 - 1, y - st * k / 2 - 1, x + st * k / 2 + 1, y + st * k / 2 + 1), fill=(150 - v, 168 - v, 120 - v))
    if g['quay']: dr.line([P(q[0], q[1] + g['quay_w'] / 2) for q in g['quay']], fill=(170, 165, 150), width=max(2, int(g['quay_w'] * k)))
    for z in p['zones']: dr.polygon([P(*q) for q in z[1]], outline=C[z[0]])
    for q in p['canals']: dr.line([P(*v) for v in q[2]], fill=(70, 120, 160), width=max(2, int(q[1] * k)), joint='curve')
    for q in p['squares']: x0, y0 = P(q[2], q[5]); x1, y1 = P(q[4], q[3]); dr.rectangle((x0, y0, x1, y1), fill=(232, 222, 190) if q[1] != 'garden' else (150, 180, 110))
    for q in p['streets']: dr.line([P(*v) for v in q[3]], fill={'main': (240, 230, 200), 'steps': (210, 170, 150), 'earth': (205, 180, 140), 'canal': (70, 120, 160), 'bridge': (250, 250, 250), 'boardwalk': (120, 90, 60)}.get(q[1], (225, 214, 186)), width=max(1, int(q[2] * k)), joint='curve')
    for q in p['walls']: dr.line([P(*v) for v in q[1]], fill=(60, 45, 40), width=3)
    for q in p['fences']: dr.line([P(*v) for v in q[1]], fill=(120, 90, 50), width=1)
    for q in p['buildings']:
        s = by[q[0]]; r = [P(*v) for v in bl.rect(q[1], q[2], s['w'], s['d'], q[3])]; dr.polygon(r, fill=C[s['group']], outline=(50, 40, 35)); f = bl.unit(q[3]); m = P(q[1] + f[0] * s['d'] * .42, q[2] + f[1] * s['d'] * .42); dr.ellipse((m[0] - 1, m[1] - 1, m[0] + 1, m[1] + 1), fill=(30, 20, 20))
    for q in p['pieces']: m = P(q[1], q[2]); dr.point(m, fill=(30, 90, 30))
    dr.rectangle((0, 0, W, 17), fill=(25, 25, 25)); dr.text((4, 3), '%s (%s, %s) %d buildings' % (g['name'], p['culture'], p['size'], len(p['buildings'])), fill=(255, 255, 255)); return im


if __name__ == '__main__':
    a = sys.argv[2:]; n = int(a.pop(0)) if a[0].isdigit() else 3; I = [draw(p, 1860 // n) for p in a]; w, h = I[0].size; o = Image.new('RGB', (w * n, h * -(-len(I) // n)))
    for i, m in enumerate(I): o.paste(m, (i % n * w, i // n * h))
    o.save(sys.argv[1], quality=86)
