"""Cape & Crown (Stage 2.24): what the great ships after 1502 have that those before them had not. Mixed into build_ship_hd.Ship; used by an entry of HD that has the key.

  tiers = dict(low=(strake, depth), low2=.., low3=..)    decks of guns one over another, each with lidded ports three strakes high (as `low` alone)
  head = dict(j, len, k)      the round of her bow is planked up to strake j only; there stand the beakhead's platform, its bulkhead, the curved head rails, the knee and her figurehead
  stern = dict(rows, ..)      a stern of glass: rows of lights, balustrades between them, a carved taffrail, and a quarter gallery on either side
  jib = dict(len, set=[..])   a jib-boom on the bowsprit, and headsails set on the stays to it
  masts: gal=(mast, yard's width, drop), stay to `gstay`; cj: a mizzen with a bare crossjack yard and a gaff sail (gaff=(gaff, boom, hoist))
  wheel = (y,)                a double steering wheel instead of tiller and whipstaff
  boats = [(x, y, length)]    her boats, on the beams over the waist; hammocks = (y from, y to): the crew's hammocks in the nettings along her rail
"""
import math
from mathutils import Matrix
from hd_mesh import HB, V, sail_tex
from tw_common import empty, material
TH = .10


class Later:
    # ------------------------------------------------------------------ her bow
    def headz(s, t): return s.zline(s.hd['head']['j'])(t)

    def head18(s):
        """Before the upper gun deck her bow ends: a flat bulkhead across it, two doors and two ports to fire ahead from; the platform over the beak; three curved rails a side; the knee; a crowned lion, gilt."""
        H, hb = s.H, s.hull; T = 'timber'; hd = s.hd['head']; K = hd['k']; t = H.tf; z0, z2 = s.headz(t), H.S(t); at = lambda x, z, o=0.0: V(x, H.raw(t, z).y + o, z); w = lambda z: H.raw(t, z).x - .02; j0 = hd['j']
        n = round(2 * w(z0) / .21); lay = s.hd['strakes']; sides = [(j, lay[j]) for j in range(j0, len(lay))]; kd = dict(t='tar', o='oak', p='paint', q='paint2', W='tar')
        for j, c in sides:                                                                      # planked across, her bands of paint carried round
            a, b = s.zline(j)(t), s.zline(j + 1)(t); out = .05 if c == 'W' else 0
            for i in range(10): f0, f1 = i / 10 * 2 - 1, (i + 1) / 10 * 2 - 1; hb.face([at(f0 * w(a), a, out), at(f1 * w(a), a, out), at(f1 * w(b), b, out), at(f0 * w(b), b, out)], (0, 1, .05), [s.trim.uv(kd[c], j, u * w(a) / 5 + j * .3, v) for u, v in ((f0, .03), (f1, .03), (f1, .97), (f0, .97))])
            if out: [hb.face([at(-w(z), z, 0), at(w(z), z, 0), at(w(z), z, out), at(-w(z), z, out)], (0, 0, q), [s.trim.uv('tar', 1, u, v) for u, v in ((0, .1), (1, .1), (1, .4), (0, .4))]) for z, q in ((a, -1), (b, 1))]
            hb.face([at(-w(a), a, -TH), at(w(a), a, -TH), at(w(b), b, -TH), at(-w(b), b, -TH)], (0, -1, 0), [s.trim.uv('oak', j, u, v) for u, v in ((0, .05), (2, .05), (2, .95), (0, .95))])
        for sd in (1, -1): hb.sweep([at(sd * (w(z) + .01), z, .02) for z in [z0 + (z2 - z0) * i / 8 for i in range(9)]], [(-.13, -.06), (.05, -.06), (.08, -.02), (.08, .07), (-.03, .07), (-.13, .03)], T, side=(sd, 0, 0), seed=1)
        for z in (s.zline(j0 + 7)(t), z2): hb.beam(at(-w(z) - .06, z, .06), at(w(z) + .06, z, .06), .16, .13, T, up=(0, 1, 0), bev=.02, seed=2)
        for sx in (-1, 1):
            x = sx * w(z0) * .36; dh = 1.75; hb.box(at(x, z0 + dh / 2, .04), (.74, .06, dh), 'paint2', bev=.01, seed=2); hb.box(at(x, z0 + dh / 2, .055), (.60, .06, dh - .14), 'paint', bev=.01, seed=1); hb.lathe([(.05, 0), (.05, .03), (0, .05)], at(x + sx * .22, z0 + .85, .085), (0, 1, 0), 8, m=s.GOLD)
            x = sx * w(z0) * .72; zc = s.zline(j0 + 2.5)(t); hb.box(at(x, zc, .03), (.96, .08, .96), 'paint2', bev=.01); hb.box(at(x, zc, .055), (.80, .07, .80), 'paint', bev=.01, seed=3); [hb.box(at(x + q * .22, zc, .10), (.06, .015, .70), m=s.IRON, bev=.003) for q in (-1, 1)]
            for f in (.30, .62, .92): x = sx * w(z2) * f; hb.box(at(x, (s.zline(j0 + 8)(t) + z2) / 2, .06), (.09, .06, z2 - s.zline(j0 + 8)(t) - .1), 'paint2', bev=.012, seed=int(f * 9))
        # the platform: gratings over the knees of the head
        zp = z0 - .04; Y0 = at(0, z0).y; L = hd['len']; N_ = H.raw(1, z0); hw = lambda y: max(.12, H.raw(min(1.0, H.t_at(y, z0)), z0).x if y < N_.y - .05 else 0)
        ts = [t - .004 + (.998 - t + .004) * i / 14 for i in range(15)]; ys = [H.raw(q, z0).y for q in ts]; e = [max(.02, H.raw(q, z0).x) for q in ts]
        for i in range(14):
            for v in range(8):
                f0, f1 = v / 4 - 1, (v + 1) / 4 - 1; hb.face([V(f0 * e[i], ys[i], zp), V(f1 * e[i], ys[i], zp), V(f1 * e[i + 1], ys[i + 1], zp), V(f0 * e[i + 1], ys[i + 1], zp)], (0, 0, 1), [s.trim.uv('deck', v, a / 5, b) for a, b in ((ys[i], 0), (ys[i], 1), (ys[i + 1], 1), (ys[i + 1], 0))])
        for sd in (1, -1):                                                                      # the top of the round of her bow, a moulded rail on it
            tr = s.stations(t - .002, .998); hb.sweep([V(*H.at(q, s.headz(q), 0, sd)[0]) for q in tr], [(x * sd, y) for x, y in ((-TH - .06, -.02), (.06, -.02), (.09, .02), (.07, .09), (-TH - .05, .09))], T, side=[V(H.at(q, s.headz(q), 0, sd)[1].x, H.at(q, s.headz(q), 0, sd)[1].y, 0) for q in tr], seed=1)
        bez = lambda a, b, c, d: (lambda f: a * (1 - f) ** 3 + b * 3 * f * (1 - f) ** 2 + c * 3 * f * f * (1 - f) + d * f ** 3)
        tip = V(.10, N_.y + L, z0 + 1.05 * K); rails = []
        A = [H.at(q, s.headz(q) + o, .06, 1)[0] for q, o in ((t + .004, .95 * K), (t + .012, .10), (t + .020, -.90 * K))]
        B = [(V(A[0].x * 1.0, N_.y - .4, z0 - .10 * K), V(.62, N_.y + L * .62, z0 - .75 * K), tip), (V(A[1].x * .92, N_.y + .1, z0 - .85 * K), V(.50, N_.y + L * .58, z0 - .95 * K), tip + V(-.02, -.28 * K, -.55 * K)), (V(A[2].x * .84, N_.y + .3, z0 - 1.75 * K), V(.42, N_.y + L * .52, z0 - 1.55 * K), tip + V(-.03, -.62 * K, -1.05 * K))]
        for a, (b, c, d) in zip(A, B): rails.append(bez(a, b, c, d))
        k = 18
        for sd in (1, -1):
            fl = lambda p: V(p.x * sd, p.y, p.z)
            for i, r in enumerate(rails): h = (.20, .17, .15)[i] * K; hb.sweep([fl(r(q / k)) for q in range(k + 1)], [(-.07 * K, -h / 2), (.05 * K, -h / 2), (.08 * K, 0), (.05 * K, h / 2), (-.07 * K, h / 2)], 'paint2' if i < 2 else T, side=(sd, 0, 0), seed=i, sc=[1.15 - .45 * q / k for q in range(k + 1)])
            for q in range(1, 7): f = .06 + q / 7.8; hb.beam(fl(rails[2](f)), fl(rails[0](f)) + V(0, 0, .04), .13 * K, .08 * K, 'paint2', up=(sd, 0, 0), seed=q)
            for i in (0, 1):                                                                    # carved work between the upper rails
                for q in range(14): f = (q + .5) / 14; a, b = rails[i](f), rails[i + 1](f); c = (a + b) / 2; hb.lathe([(0, -.02), (.07 * K, -.01), (.06 * K, .03), (0, .05)], fl(c), (sd, 0, 0), 7, m=s.GOLD, hard=2)
        for i in range(34):                                                                     # gratings and seats over it
            f = .10 + .74 * i / 33; p = rails[1](f)
            if p.y > N_.y and p.x > .14: hb.box((0, p.y, p.z + .04), (2 * p.x - .05, .07, .05), 'light', bev=0, seed=i)
        S_ = lambda q: H.raw(1, q)                                                              # the knee, grown from the stem
        zf = z0 - 3.4 * K; O = [(S_(v).y - .08, v) for v in (.4, 1.0, z0 - 4.0 * K, z0 - 3.0 * K, z0 - 2.0 * K, z0 - 1.2 * K, z0 - .3)] + [(N_.y + L * f, z0 + q * K) for f, q in ((.25, -.95), (.5, -.95), (.75, -.55), (.92, .25))] + [(N_.y + L * f, z0 + q * K) for f, q in ((.99, .10), (.90, -.70), (.70, -1.45), (.45, -2.15), (.27, -2.75))] + [(S_(v).y + o, v) for v, o in ((zf, .92), (zf * .72, .74), (zf * .42, .54), (zf * .15, .36))] + [(s.H.y(t) + .02 + o, s.H.keel_z(t) - o * .35) for t, o in ((.985, .22), (.965, .14), (.945, .04))] + [(s.H.y(t) - .10, s.H.keel_z(t) + .12) for t in (.945, .965, .985)]          # (Stage 2.76: the gripe: it goes on down her stem and dies into her keel; it had been cut off square at the water)
        hb.plate(O, .30 * K, (0, 0, 0), (0, 1, 0), (0, 0, 1), 'tar', seed=1); own = s.hull; s.hull = HB(s.trim); c = V(0, N_.y + L + .10 * K, z0 + .15 * K); s.lion(c, K); s.hull.build('OwnFigure', s.M, s.root); empty('FigureAt', c, s.root); s.hull = own          # (apart from her hull: it makes way for one that is bought)
        bs = s.hd['bowsprit']; b0 = s.sprit(.10); kn = V(0, b0.y - .2, H.raw(1, z0).z - 1.35 * K)      # the gammoning
        for i in range(9): o = V(0, (i - 4) * .075, 0); r = bs.get('r', .23) + .03; hb.tube([b0 + o + V(r, 0, .02), b0 + o + V(0, 0, r + .02), b0 + o + V(-r, 0, .02), kn + o * .8 + V(-.18, 0, 0), kn + o * .8 + V(0, 0, -.10), kn + o * .8 + V(.18, 0, 0)], .030, 6, m=s.ROPE, closed=True)

    def lion(s, c, K):
        """The crowned lion of Spain, rampant under the bowsprit."""
        hb = s.hull; G = s.GOLD; up = V(0, .50, 1).normalized(); f = V(0, 1, -.45).normalized()
        egg = lambda p, ax, r, l, seg=10: hb.lathe([(0, -l), (r * .62, -l * .78), (r, -l * .20), (r * .92, l * .30), (r * .55, l * .80), (0, l)], p, ax, seg, m=G, hard=2)
        egg(c + up * .55 * K, up, .27 * K, .62 * K); egg(c + up * 1.05 * K, up, .31 * K, .36 * K); h = c + up * 1.42 * K + f * .12 * K; egg(h, f, .23 * K, .27 * K); egg(h + f * .24 * K - up * .04 * K, f, .12 * K, .13 * K)
        for i in range(12): a = i / 12 * math.tau; q = V(math.cos(a), 0, 0) + f.cross(V(1, 0, 0)) * math.sin(a); egg(h - f * .06 * K + q * .24 * K, (q + f * -.6).normalized(), .07 * K, .15 * K, 6)          # his mane
        for sd in (1, -1):
            sh = c + up * 1.10 * K + V(.24 * sd * K, .08 * K, 0); el = sh + V(.10 * sd * K, .42 * K, -.02 * K); hb.tube([sh, el, el + V(-.06 * sd * K, .22 * K, .20 * K)], [.12 * K, .09 * K, .07 * K], 8, m=G); egg(el + V(-.07 * sd * K, .25 * K, .24 * K), (0, .6, 1), .09 * K, .11 * K, 7)
            hp = c + up * .22 * K + V(.20 * sd * K, 0, 0); kn = hp + V(.12 * sd * K, .30 * K, -.22 * K); hb.tube([hp, kn, c + V(.20 * sd * K, -.02 * K, -.55 * K), c + V(.20 * sd * K, .22 * K, -.66 * K)], [.17 * K, .13 * K, .09 * K, .08 * K], 8, m=G)
        t0 = h + up * .20 * K; hb.lathe([(.17 * K, 0), (.19 * K, .05 * K), (.17 * K, .07 * K)], t0, up, 12, m=G); [hb.lathe([(0, 0), (.035 * K, .02 * K), (0, .16 * K)], t0 + (V(1, 0, 0) * math.cos(a) + up.cross(V(1, 0, 0)) * math.sin(a)) * .17 * K + up * .06 * K, up, 5, m=G) for a in [i / 7 * math.tau for i in range(7)]]
        hb.tube([c + V(0, -.12 * K, .30 * K), c + V(0, -.42 * K, .25 * K), c + V(0, -.55 * K, .60 * K), c + V(0, -.40 * K, .85 * K)], [.06 * K, .05 * K, .045 * K, .08 * K], 7, m=G)

    # ------------------------------------------------------------------ her stern
    def pane(s, p, along, up, n, w, h, cols=3, rows=4, frame='paint2'):
        """A glazed light: glass set back in a painted frame with its bars."""
        hb = s.hull; p, a, u, n = V(*p), V(*along).normalized(), V(*up).normalized(), V(*n).normalized(); g = p + n * .010
        hb.face([g - a * w / 2 - u * h / 2, g + a * w / 2 - u * h / 2, g + a * w / 2 + u * h / 2, g - a * w / 2 + u * h / 2], n, [(0, 0), (1, 0), (1, 1), (0, 1)], s.mat('Pane', (.055, .085, .11), .25))
        for q in (-1, 1): hb.beam(p + a * q * (w / 2 + .035) - u * (h / 2 + .07), p + a * q * (w / 2 + .035) + u * (h / 2 + .07), .075, .10, frame, up=n, bev=.008, seed=q + 1); hb.beam(p + u * q * (h / 2 + .035) - a * w / 2, p + u * q * (h / 2 + .035) + a * w / 2, .075, .10, frame, up=n, bev=.008, seed=q + 2)
        for i in range(1, cols): o = a * (i / cols - .5) * w + n * .022; hb.face([p + o - a * .012 - u * h / 2, p + o + a * .012 - u * h / 2, p + o + a * .012 + u * h / 2, p + o - a * .012 + u * h / 2], n, [s.trim.uv(frame, 0, x, .5) for x in (0, .01, .01, 0)])
        for i in range(1, rows): o = u * (i / rows - .5) * h + n * .022; hb.face([p + o - a * w / 2 - u * .012, p + o + a * w / 2 - u * .012, p + o + a * w / 2 + u * .012, p + o - a * w / 2 + u * .012], n, [s.trim.uv(frame, 0, x, .5) for x in (0, .01, .01, 0)])

    def stern18(s):
        """Three rows of lights right across her and round both quarters, balustrades between them, the arms of Spain and gilt carving over all."""
        H, hb = s.H, s.hull; st = s.hd['stern']; T = 'timber'; out = st['out']; rows = st['rows']; hw = lambda z: H.raw(0, z).x
        def pt(z, x, o=0.0): p = H.raw(0, z); return V(x, p.y - o, z)
        za, zb = rows[0][0] - rows[0][1] / 2 - .75, rows[-1][0] + rows[-1][1] / 2 + .30; nb = (pt(zb, 0) - pt(za, 0)).normalized(); nb = V(0, -nb.z, nb.y).normalized(); nb = -nb if nb.y > 0 else nb; up = V(1, 0, 0).cross(nb); up = up if up.z > 0 else -up
        ext = lambda z: hw(z) + out * .92 * s.gal_e(z)
        for z, h in rows:
            X = ext(z) - .16; k = st['n']; w = 2 * X / k - .24
            for i in range(k): x = -X + 2 * X * (i + .5) / k; s.pane(pt(z, x, .06), (1, 0, 0), up, nb, w, h)
            for i in range(k + 1): x = -X + 2 * X * i / k; hb.beam(pt(z - h / 2 - .12, x, .12), pt(z + h / 2 + .12, x, .12), .11, .10, 'paint2', up=nb, bev=.015, seed=i); hb.lathe([(0, 0), (.07, .01), (.05, .05), (0, .07)], pt(z + h / 2 + .10, x, .17), nb, 7, m=s.GOLD, hard=2)
        for (z, h), (z_, h_) in zip([(rows[0][0] - 2.0, 1.0)] + rows, rows):                       # between two rows: a sill, a balustrade in relief on red, a cornice
            a, b = z_ - h_ / 2 - .16, max(z_ - h_ / 2 - .82, z + h / 2 + .20); X = ext(a)
            hb.face([pt(b, -ext(b), .05), pt(b, ext(b), .05), pt(a, X, .05), pt(a, -X, .05)], nb, [s.trim.uv('paint', 1, u, v) for u, v in ((0, .1), (2, .1), (2, .9), (0, .9))])
            for zz, d in ((a, .16), (b, .12)): hb.beam(pt(zz, -ext(zz) - .05, d), pt(zz, ext(zz) + .05, d), .13, .20, 'paint2', up=nb, bev=.02, seed=2)
            m = round(2 * X / .26)
            for i in range(m): x = -X + 2 * X * (i + .5) / m; hb.lathe([(.030, 0), (.05, (a - b) * .25), (.026, (a - b) * .6), (.042, (a - b) * .85), (.03, a - b - .10)], pt(b + .06, x, .09), up, 6, m=s.GOLD if i % 4 == 0 else 0, kind=None if i % 4 == 0 else 'paint2')
        # the taffrail: scrolls either side of a shield with the castles and lions, a crown over it; two gilt figures at the corners
        zt = H.top(0); X = hw(zt); z0 = zb + .22; c = pt((z0 + zt) / 2 + .10, 0, .10); hh = (zt - z0)
        hb.face([pt(z0, -hw(z0), .04), pt(z0, hw(z0), .04), pt(zt, X, .04), pt(zt, -X, .04)], nb, [s.trim.uv('paint', 2, u, v) for u, v in ((0, .1), (2, .1), (2, .9), (0, .9))]); hb.beam(pt(z0, -hw(z0) - .06, .14), pt(z0, hw(z0) + .06, .14), .15, .24, 'paint2', up=nb, bev=.02, seed=2)
        R = hh * .50; sh = [(-.72, .80), (.72, .80), (.72, -.20), (.50, -.70), (0, -1.0), (-.50, -.70), (-.72, -.20)]; hb.plate([(a * R * 1.12, b * R * 1.10) for a, b in sh], .10, c, (1, 0, 0), up, m=s.GOLD); W_ = s.mat('ShieldWhite', (.80, .765, .67)); qk = [((-.68, .02), (0, .76), 'paint'), ((0, .02), (.68, .76), None), ((-.68, -.68), (0, .02), None), ((0, -.68), (.68, .02), 'paint')]
        for (x0, y0), (x1, y1), kd in qk: O = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)] if y0 > 0 else [(x0, y1), (x0, -.20), (-.47 if x0 < 0 else 0, -.66 if x0 < 0 else -.92), (0 if x0 < 0 else .47, -.92 if x0 < 0 else -.66), (x1, -.20), (x1, y1)]; hb.plate([(a * R, b * R) for a, b in O], .03, c + nb * .065, (1, 0, 0), up, 'paint') if kd else hb.plate([(a * R, b * R) for a, b in O], .03, c + nb * .065, (1, 0, 0), up, m=W_)
        for x, y in ((-.34, .36), (.34, -.30)): p = c + nb * .085 + V(1, 0, 0) * x * R + up * y * R; [hb.plate([(a * R, b * R) for a, b in O], .025, p, (1, 0, 0), up, m=s.GOLD) for O in ([(-.20, -.22), (.20, -.22), (.20, .02), (-.20, .02)], [(-.20, .02), (-.08, .02), (-.08, .16), (-.20, .16)], [(-.06, .02), (.06, .02), (.06, .24), (-.06, .24)], [(.08, .02), (.20, .02), (.20, .16), (.08, .16)])]
        for x, y in ((.34, .36), (-.34, -.30)): p = c + nb * .085 + V(1, 0, 0) * x * R + up * y * R; hb.plate([(a * R, b * R) for a, b in ((-.16, -.22), (-.06, -.22), (-.02, -.06), (.08, -.22), (.17, -.20), (.08, .02), (.20, .10), (.12, .18), (.02, .10), (.04, .24), (-.10, .26), (-.14, .12), (-.06, .02))], .025, p, (1, 0, 0), up, 'paint', seed=1)
        cr = c + up * R * .92; hb.lathe([(R * .52, 0), (R * .56, .07), (R * .52, .10)], cr + nb * .02, up, 14, m=s.GOLD); [hb.tube([cr + V(1, 0, 0) * q * R * .5 + up * .08, cr + V(1, 0, 0) * q * R * .34 + up * R * .40, cr + up * R * .55], .035, 6, m=s.GOLD) for q in (-1, -.5, 0, .5, 1)]; hb.lathe([(0, -.08), (.08, 0), (0, .08)], cr + up * R * .62, up, 8, m=s.GOLD, hard=2)
        for sd in (1, -1):
            for i in range(5):                                                                 # scrolls and leaves
                x = sd * (R * 1.15 + (X - R * 1.5) * (i + .3) / 5); r = hh * (.30 - .035 * i); p = pt(z0 + hh * (.50 - .035 * i), x, .10); q = 1 if i % 2 else -1
                hb.tube([p + (V(1, 0, 0) * math.cos(a) + up * math.sin(a) * q) * r * (1 - .72 * f) for f, a in [(k / 16, k / 16 * 7.6 + 2.6) for k in range(17)]], [.055 - .030 * k / 16 for k in range(17)], 6, m=s.GOLD)
            p = pt(z0 + .1, sd * (X + .02), .16); hb.lathe([(.20, 0), (.24, .10), (.17, .42), (.20, .75), (.23, 1.0), (.14, 1.22), (.09, 1.28), (.15, 1.38), (.155, 1.52), (.08, 1.64), (0, 1.68)], p, up, 12, m=s.GOLD, hard=1.4, sc=hh / 1.75); hb.tube([p + up * hh * .62, p + up * hh * .70 + V(-sd * .32, -.10, 0), p + up * hh * .95 + V(-sd * .40, -.10, 0)], .06, 6, m=s.GOLD)
        for sd in (1, -1): s.quarter(sd)

    def gal_e(s, z):
        """How far the quarter gallery stands out at height z, 0..1: full at the rows of lights, drawn in above and below."""
        st = s.hd['stern']; R = st['rows']; a, b = R[0][0] - R[0][1] / 2 - .10, R[-1][0] + R[-1][1] / 2 + .12; k = lambda x: math.sin(min(1, max(0, x)) * math.pi / 2)
        return k(1 - (a - z) / st['foot']) if z < a else k(1 - (z - b) / st['dome']) if z > b else 1.0

    def quarter(s, sd):
        """A quarter gallery: closed, glazed on every floor, a dome over it and a carved drop below."""
        H, hb = s.H, s.hull; st = s.hd['stern']; R = st['rows']; out, L = st['out'], st['len']; lo, hi = R[0][0] - R[0][1] / 2 - .10 - st['foot'], R[-1][0] + R[-1][1] / 2 + .12 + st['dome']; nz, nu = 40, 16
        prof = lambda u: math.sin(min(1, u / .42) * math.pi / 2) ** .8                             # (u: 0 forward, 1 at the corner of the stern)
        def P(u, z, o=0.0):
            e = s.gal_e(z); y1 = H.raw(0, z).y - .05; y0 = y1 + L * (.55 + .45 * e); y = y0 + (y1 - y0) * u; t = max(.0008, H.t_at(y, z)); x = H.raw(t, z).x + .03; return V(sd * (x + out * e * prof(u) + o), y, z)
        zs = [lo + (hi - lo) * i / nz for i in range(nz + 1)]; us = [i / nu for i in range(nu + 1)]
        G = [[P(u, z) for u in us] for z in zs]
        def nrm(i, j): a = G[min(nz, i + 1)][j] - G[max(0, i - 1)][j]; b = G[i][min(nu, j + 1)] - G[i][max(0, j - 1)]; q = a.cross(b); q = q if q.x * sd > 0 else -q; return q.normalized() if q.length > 1e-9 else V(sd, 0, 0)
        N = [[nrm(i, j) for j in range(nu + 1)] for i in range(nz + 1)]; top = R[-1][0] + R[-1][1] / 2 + .12
        for i in range(nz):
            z = (zs[i] + zs[i + 1]) / 2; kind = 'tar' if z > top else 'paint'
            for j in range(nu): hb.face([G[i][j], G[i][j + 1], G[i + 1][j + 1], G[i + 1][j]], [N[i][j], N[i][j + 1], N[i + 1][j + 1], N[i + 1][j]], [s.trim.uv(kind, i // 3, us[q] * L / 5, .1 + .8 * v) for q, v in ((j, (i % 3) / 3), (j + 1, (i % 3) / 3), (j + 1, (i % 3 + 1) / 3), (j, (i % 3 + 1) / 3))])
            a, b = H.raw(0, zs[i]).x * sd - .02 * sd, H.raw(0, zs[i + 1]).x * sd - .02 * sd; hb.face([V(a, G[i][-1].y, zs[i]), G[i][-1], G[i + 1][-1], V(b, G[i + 1][-1].y, zs[i + 1])], (0, -1, -.05), [s.trim.uv(kind, 1, u, v) for u, v in ((0, .1), (.2, .1), (.2, .9), (0, .9))])          # its after face, level with the stern
        for z, h in R:
            for f in (.44, .66, .87):
                p, q = P(f - .02, z), P(f + .02, z); a = (q - p).normalized(); u_ = (P(f, z + .3) - P(f, z - .3)).normalized(); n = a.cross(u_); n = n if n.x * sd > 0 else -n; s.pane(P(f, z, .02), a, u_, n, L * .155, h, 2, 4)
        for z in [q for z, h in R for q in (z - h / 2 - .14, z + h / 2 + .14)] + [z - h / 2 - .72 for z, h in R[1:]]: hb.sweep([P(u, z, .03) for u in us], [(-.06, -.07), (.08, -.07), (.12, -.02), (.12, .03), (.07, .08), (-.06, .08)] if sd > 0 else [(.06, -.07), (-.08, -.07), (-.12, -.02), (-.12, .03), (-.07, .08), (.06, .08)], 'paint2', side=[V(N[0][0].x and sd, 0, 0)] * len(us), seed=1)
        for z, h in R[1:]:                                                                      # balusters in relief
            for i in range(11): f = .30 + .66 * i / 10; hb.lathe([(.028, 0), (.045, .14), (.025, .32), (.03, .46)], P(f, z - h / 2 - .66, .05), (0, 0, 1), 6, m=s.GOLD if i % 3 == 0 else 0, kind=None if i % 3 == 0 else 'paint2')
        for f in (.33, .55, .77, .97): hb.tube([P(f, z, .035) for z in [lo + (R[0][0] - R[0][1] / 2 - .2 - lo) * i / 6 for i in range(7)]], [.05 + .01 * i for i in range(7)], 6, m=s.GOLD)
        c = P(.75, lo + .02); hb.lathe([(0, -.42), (.10, -.36), (.06, -.26), (.17, -.12), (.20, .05)], V(c.x - .02 * sd, c.y, lo + .05), (0, 0, 1), 9, m=s.GOLD, hard=2); c = P(.80, hi - .05); hb.lathe([(.12, 0), (.16, .10), (.05, .22), (.09, .32), (0, .42)], V(c.x, c.y, hi - .08), (0, 0, 1), 9, m=s.GOLD, hard=2)

    # ------------------------------------------------------------------ aloft
    def aloft18(s, rg, fw):
        """Jib-boom and headsails."""
        b = s.hd['bowsprit']; j = s.hd.get('jib')
        if not j: return
        e = s.sprit(1); d = (e - s.sprit(0)).normalized(); up = V(1, 0, 0).cross(d); up = up if up.z > 0 else -up; a = s.sprit(.66) + up * .34; tip = a + d * j['len']; s.jibend = tip
        n = 5
        for i in range(n): p, q = a + (tip - a) * i / n, a + (tip - a) * (i + 1) / n; s.hull.cyl(p, q, .19 - .10 * i / n, .19 - .10 * (i + 1) / n, seg=12, m=s.SPAR, caps=i in (0, n - 1), tile=2.0)
        c = s.sprit(.985); s.hull.box(c + up * .17, (.56, .26, .98), 'tar', bev=.03, R=Matrix((V(1, 0, 0), d, up)).transposed()); s.hull.box(s.sprit(.70) + up * .17, (.42, .3, .5), T_, bev=.02, R=Matrix((V(1, 0, 0), d, up)).transposed())
        k = c - V(0, 0, 2.6); s.hull.cyl(c - V(0, 0, .1), k, .09, .06, seg=8, m=s.SPAR); [s.fw_tube(fw, rg, q, r, .022) for q, r in ((tip, k), (k, V(0, s.H.raw(1, 2.4).y + .1, 2.4)))]          # the dolphin striker and its stays
        [s.fw_tube(fw, rg, s.sprit(.95), V(0, s.H.raw(1, z).y + .08, z), .040) for z in (1.1,)]          # the bobstay
        if not hasattr(s, '_plain'): s._plain = sail_tex('sail_%s_top' % s.key, cross='none')
        for nm, f, mast, hz, foot in j['set']:                                                  # each: name, where on the boom its tack is, the mast its stay goes to, how high up it, how long its foot is
            tk = a + (tip - a) * f + up * .22; hd_ = s.heads[mast]; m0, m1 = hd_; top = m0 + (m1 - m0) * hz; s.fw_tube(fw, rg, top, tk, .026); rg.line(top, tk, .05, 'stay')
            rg.jib(nm, tk, top, foot * (tk.y - m0.y), .86, s._plain, {q: s.H.at(s.H.t_of(j['sheet']), s.H.top(s.H.t_of(j['sheet'])) + .05, -.05, q)[0] for q in (1, -1)})

    def fw_tube(s, fw, rg, a, b, r): fw.tube([a, b], r, 6, m=s.ROPE)

    def gallant(s, md, rg, fw, y, hd_, top_yard):
        """The topgallant mast fidded at the topmast's head, its cross-trees, its sail; the topmast's own shrouds; stays."""
        hb = s.hull; gl, gw, gd = md['gal']; r = md['r0'] * .34; nm = md['name']; a = hd_ - V(0, 0, 1.1); tip = hd_ + V(0, 0, gl - 1.1)
        for q in (-1, 1): hb.box(hd_ + V(q * .16, 0, -1.02), (.10, 1.9, .10), 'timber', bev=.015); hb.box(hd_ + V(0, q * .30, -.96), (2.1, .10, .08), 'timber', bev=.015)
        off = V(0, r * 2 + .05, 0); hb.cyl(a + off, tip + off, r, r * .45, seg=10, m=s.SPAR, tile=2.0); hb.lathe([(0, 0), (.10, .02), (.11, .06), (0, .12)], tip + off, seg=10, m=s.GOLD); rg.line(a + off, tip + off, r + .05, 'mast')
        rg.capr = r * .5; zy = tip.z - 1.2; yp = hd_.y + off.y + r + .14; g = md['gbrace']; br = {q: V(q * .25, g[0], g[1]) for q in (-1, 1)}
        rg.square(nm + 'Gal', (0, yp, zy), gw, gd, False, tip + off, br, {q: V(q * (md['topsail'] / 2 - .2), 0, .05) for q in (-1, 1)}, s._plain, .55, sheet_parent=top_yard)
        zt = md['_zt']; rt = md['_r']
        for sd in (1, -1):                                                                      # topmast shrouds from the rim of the top, with ratlines; one backstay to the rail
            bs = [V(sd * rt * .96, y + q, zt + .25) for q in (-.75, -.25, .25)]; h = hd_ - V(-.08 * sd, .02, 1.15)
            for p in bs: fw.tube([p, h], .022, 5, m=s.ROPE); rg.line(p, h, .045, 'topshroud')
            for i in range(1, 22):
                f = i / 24; fw.tube([bs[0] + (h - bs[0]) * f, bs[2] + (h - bs[2]) * f], .009, 4, m=s.ROPE)
            yb = md['backstay']; e = s.hold(yb, sd); q = hd_ + V(.1 * sd, 0, -.6); fw.tube([q, e], .028, 6, m=s.ROPE); rg.line(q, e, .05, 'stay')
        return tip + off

    def spanker(s, md, rg, fw):
        """The driver: a four-cornered sail between a gaff and a boom, abaft the mizzen."""
        H = s.H; gf, bm, ho = md['gaff']; y = H.y(md['t']); foot = H.deck(md['t']); z0 = foot + md['boomz']; yb = y - md['r0'] - .18; rail = lambda yy, sd: s.hold(yy, sd)
        rg.gaff('Spanker', V(0, yb, z0), gf, bm, ho, s._plain, md['r0'], s.heads[md['name']][0] * .7 + s.heads[md['name']][1] * .3, {q: V(q * 1.4, -H.L / 2 + .8, H.deck(.02) + .3) for q in (1, -1)}, {q: s.hold(-H.L / 2 + .9, q) for q in (1, -1)})

    # ------------------------------------------------------------------ on deck
    def wheel18(s):
        """A double wheel on its stand; Wheel turns with the rudder in the game."""
        pr = s.props; y = s.hd['wheel'][0]; H = s.H; z = H.deck_y(y); T = 'timber'; R = .74; hz = z + 1.06
        for q in (-1, 1): pr.plate([(-.44, 0), (.44, 0), (.30, .10), (.12, .55), (.13, 1.14), (.08, 1.24), (-.08, 1.24), (-.13, 1.14), (-.12, .55), (-.30, .10)], .09, (0, y + q * .30, z), (1, 0, 0), (0, 0, 1), T, seed=q + 1)
        pr.box((0, y, z + .03), (.80, 1.0, .06), 'light', bev=.01); w = HB(s.trim); w.cyl((0, -.42, 0), (0, .42, 0), .11, kind='light', seg=12); w.ring((0, 0, 0), .125, .022, (0, 1, 0), 12, 6, m=s.ROPE); [w.ring((0, q, 0), .125, .022, (0, 1, 0), 12, 6, m=s.ROPE) for q in (-.05, .05, -.1, .1)]
        for q in (-1, 1):
            yy = q * .48
            for r0, r1 in ((R - .13, R - .02),): w.lathe([(r0, -.045), (r1, -.045), (r1 + .02, 0), (r1, .045), (r0, .045), (r0, -.045)], (0, yy, 0), (0, 1, 0), 20, kind='timber')
            w.lathe([(0, -.06), (.13, -.05), (.13, .05), (0, .06)], (0, yy, 0), (0, 1, 0), 12, m=s.GOLD)
            for i in range(8): a = i / 8 * math.tau; d = V(math.sin(a), 0, math.cos(a)); w.lathe([(.030, .10), (.022, .30), (.034, .42), (.022, .60), (.022, R), (.034, R + .10), (.030, R + .20), (0, R + .23)], (0, yy, 0), d, 7, kind='light')
        e = empty('Wheel', (0, y, hz), s.root); w.build('WheelMesh', s.M, e); empty('HelmStand', (0, y - 1.12, z), s.root); s.H.helmy = y

    def rudder18(s, rud, kz):
        """Its head goes up into the counter at the lowest gun deck; the tiller sweeps there, out of sight."""
        w = s.hd['rud'][0]; zh = s.hd['rud'][1]; rud.plate([(.06, kz + .10), (-w, kz + .10), (-w * .97, -1.6), (-w * .80, -.3), (-w * .56, .7), (-.42, 1.2), (-.42, zh), (.06, zh)], .34, (0, 0, 0), (0, 1, 0), (0, 0, 1), 'tar', seed=1)
        for z in (kz * .85, kz * .55, kz * .25, .3): l = 1.7 if z < 0 else .7; [rud.box((q * .18, -l / 2 + .08, z), (.02, l, .13), m=s.IRON, bev=.004) for q in (-1, 1)]

    def boats18(s):
        """Her boats, one within reach of the other on beams across the waist, bottom up."""
        pr = s.props; H = s.H
        for x, y, L in s.hd.get('boats', ()):
            z = H.deck_y(y) + .34; B = L * .27; D = L * .115; n = 14; m = 9
            for q in (-.32, .32): pr.box((x, y + q * L, z - .20), (B + .5, .22, .26), 'timber', bev=.02, seed=1)
            G = []
            for i in range(n + 1): f = i / n; w = B / 2 * max(.02, (1 - abs(2 * f - 1) ** 2.6 * (1 if f > .5 else .45))); sh = .10 * D * (2 * f - 1) ** 2 * 3; G.append([V(x - w * math.cos(a), y - L / 2 + L * f, z + (D + sh * 0) * math.sin(a) ** .8 * (1 - .25 * abs(2 * f - 1) ** 3)) for a in [math.pi * k / (2 * m) for k in range(2 * m + 1)]])
            for i in range(n):
                for k in range(2 * m): q = [G[i][k], G[i][k + 1], G[i + 1][k + 1], G[i + 1][k]]; c = sum(q, V(0, 0, 0)) / 4 - V(x, y - L / 2 + L * (i + .5) / n, z - D * .3); pr.face(q, c.normalized(), [s.trim.uv('paint2' if k in (0, 2 * m - 1, 1, 2 * m - 2) else 'oak', k, u, v) for u, v in ((i * L / n / 5, .05), (i * L / n / 5, .95), ((i + 1) * L / n / 5, .95), ((i + 1) * L / n / 5, .05))])
            for g in (G[0], G[-1]): pr.face(g, (0, -1 if g is G[0] else 1, .1), [s.trim.uv('oak', 1, p.x / 5, .5) for p in g])
            pr.sweep([V(x, y - L / 2 + L * f, max(p.z for p in G[round(f * n)]) + .02) for f in [i / n for i in range(n + 1)]], [(-.05, -.04), (.05, -.04), (.04, .07), (-.04, .07)], 'timber', side=(1, 0, 0), seed=1)
            for q in (-.28, .28): g = G[round((q + .5) * n)]; pr.tube([p + (p - V(x, p.y, z)).normalized() * .03 for p in g], .022, 5, m=s.ROPE)

    def hammocks18(s):
        """The crew's hammocks, lashed up and stowed in the nettings along her rail."""
        H, hb = s.H, s.hull; a, b = s.hd['hammocks']; n = int((b - a) / .5)
        for sd in (1, -1):
            P = [H.at(H.t_of(a + (b - a) * i / n), H.S(H.t_of(a + (b - a) * i / n)) + .27, -.10, sd)[0] for i in range(n + 1)]; hb.sweep(P, [(-.17, -.20), (.17, -.20), (.20, 0), (.13, .16), (0, .20), (-.13, .16), (-.20, 0)], side=(1, 0, 0), m=s.CANVAS)
            for i in range(0, n + 1, 3): p = P[i]; [hb.cyl(p + V(q * .23, 0, -.30), p + V(q * .23, 0, .26), .016, m=s.IRON, seg=6) for q in (-1, 1)]


T_ = 'timber'
