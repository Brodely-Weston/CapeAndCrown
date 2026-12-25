"""
Cape & Crown — rigging shared by every ship generator (build_ships.py and build_caravel.py).

Sails are built with their full belly and a second UV map Godot's sail shader reads (shaders/toon_sail.gdshader):
    UV2.x = how much this point bellies and ripples (0 along every edge, 1 in the middle of the cloth)
    UV2.y = how free it is to flap when the sail luffs (0 along the yard, 1 at the foot / clews)
Running rigging (halyards, lifts, braces, sheets, tacks) is NOT baked into the meshes: each rope is a pair of
markers that Godot joins every frame with a sagging, swaying line (scripts/ship_ropes.gd), so ropes stay attached
to yards that brace round and sails that furl. Standing rigging (shrouds, stays) is baked, and also listed as
Line_* marker pairs so the sail shader can push the cloth out of the way instead of letting a rope pass through it.

Marker names (all under the model root unless noted):
    Rope_<n>_<slack‰>_<radius mm>_A / _B   ends of a running rope (A and B can belong to different moving parts)
    Line_<n>_<radius mm>_<group>_A / _B     a straight obstacle for the sail cloth (shroud, stay, mast)
    Shrouds_<Mast>_<L|R>                    one side's shrouds as a separate mesh (lateen masts cast off the lee set)
    Pivot_<Name> > Yard_<Name>, Sail_<Name> yard and sail; children SideOffset_<Name> (lateen: how far the yard
                                            hangs beside the mast) and BraceLimit_<Name> (x = largest brace, rad)
    Clew_<Name> (lateen) / ClewL_<Name>, ClewR_<Name> (square)   sail corners (children of the sail)
"""
import math
from mathutils import Vector, Matrix
from tw_common import MB, empty, material


class Rig:
    def __init__(s, root, M, ROPE, SPAR, DARK, IRON):
        s.root, s.M = root, M
        s.ROPE, s.SPAR, s.DARK, s.IRON = ROPE, SPAR, DARK, IRON
        s.nrope = 0
        s.capr = 0.0                       # (Stage 2.13) the mast's radius at its head: halyards leave its face, not its heart
        s.nline = 0
        s.lines = empty('StandingLines', (0, 0, 0), root)

    # ------------------------------------------------------------------ markers
    def rope(s, pa, a, pb, b, slack=0.03, r=0.022):
        nm = 'Rope_%02d_%d_%d' % (s.nrope, round(slack * 1000), round(r * 1000))
        s.nrope += 1
        empty(nm + '_A', tuple(a), pa)
        empty(nm + '_B', tuple(b), pb)

    def line(s, a, b, r, group='x'):
        nm = 'Line_%03d_%d_%s' % (s.nline, round(r * 1000), group)
        s.nline += 1
        empty(nm + '_A', tuple(a), s.lines)
        empty(nm + '_B', tuple(b), s.lines)

    # ------------------------------------------------------------------ standing rigging
    def shrouds(s, mast, top, bottoms, ratlines=True, deadeyes_mb=None):
        """bottoms: {+1: [Vector...], -1: [...]} chainplate ends per side (starboard +1, larboard -1)."""
        for sd, tag in ((1, 'R'), (-1, 'L')):
            mb = MB(); pts = []
            for bot in bottoms[sd]:
                hi = Vector((0.12 * sd, top.y - 0.1, top.z - 0.8))
                mid = bot + (hi - bot) * 0.1
                mb.cyl(tuple(hi), tuple(mid), 0.03, 0.03, s.ROPE, 5, False)
                for o in (-0.05, 0.05): mb.cyl((mid.x + o, mid.y, mid.z), (bot.x + o, bot.y, bot.z), 0.012, 0.012, s.ROPE, 4, False)
                mb.lathe(tuple(mid), [(0.001, -0.14), (0.08, -0.08), (0.09, 0), (0.08, 0.08), (0.001, 0.14)], s.DARK, 6)
                s.line(hi, bot, 0.05, mast + tag)
                pts.append((mid, hi))
            if ratlines and len(pts) >= 3:
                span = top.z - pts[0][0].z
                for q in range(1, int(span / 0.45)):
                    f = q * 0.45 / span
                    if f > 0.85: break
                    for k in range(len(pts) - 1):
                        a_ = pts[k][0] + (pts[k][1] - pts[k][0]) * f; b_ = pts[k + 1][0] + (pts[k + 1][1] - pts[k + 1][0]) * f
                        mb.cyl(tuple(a_), tuple(b_), 0.01, 0.01, s.ROPE, 3, False)
            mb.build('Shrouds_%s_%s' % (mast, tag), s.M, s.root)

    def stay(s, mb, a, b, r=0.035):
        mb.cyl(tuple(a), tuple(b), r, r, s.ROPE, 5, False)
        s.line(a, b, r + 0.03, 'stay')

    # ------------------------------------------------------------------ lateen
    def lateen(s, name, attach, top, ang, yf, ya, mast_r, tack, clew, sheets, vangs, tex, brace_limit=1.05, crab=False):
        """attach: where the yard hangs on the mast; yf / ya: yard length forward / aft of the mast;
        tack, clew: world points for the tack rope's end and the sail's clew; sheets, vangs: two world points each.
        crab (Stage 1.50): the Oceanic crab-claw sail -- a second spar (Boom_<name>, a child of the sail so it furls with
        it) along the foot from the tack to the clew, and the free edge between the spars' ends cut deeply concave."""
        root = s.root
        Ly = yf + ya
        piv = empty('Pivot_' + name, tuple(attach), root)
        off = mast_r + 0.1 + 0.002 * Ly + 0.06              # the yard hangs just beside the mast
        empty('SideOffset_' + name, (off, 0, 0), piv)
        empty('BraceLimit_' + name, (brace_limit, 0, 0), piv)
        Rinv = Matrix.Rotation(ang, 3, 'X')
        O = Vector((off, 0, 0))
        to_local = lambda p: Rinv @ (Vector(p) - Vector(attach) - O)
        yd = MB()
        yd.cyl((0, yf, 0), (0, yf - Ly * 0.62, 0), 0.05 + 0.002 * Ly, 0.1 + 0.002 * Ly, s.SPAR, 10)
        yd.cyl((0.1, -ya + Ly * 0.62, 0.05), (0.1, -ya, 0.05), 0.09 + 0.002 * Ly, 0.04, s.SPAR, 10)
        for i in range(9): yd.torus((0.05, yf - Ly * 0.38 - i * Ly * 0.028, 0.02), 0.15 + 0.003 * Ly, 0.03, s.ROPE, 10, 4, rot=(math.pi / 2, 0, 0))
        yd.lathe((0, 0.45, 0.25), [(0.001, -0.18), (0.1, -0.1), (0.11, 0), (0.1, 0.1), (0.001, 0.18)], s.DARK, 6)   # halyard block
        yo = yd.build('Yard_' + name, s.M, piv); yo.location = O; yo.rotation_euler = (-ang, 0, 0)
        # the sail, hanging from the yard with its full belly toward +x
        cl = to_local(clew)
        Tp, Pp, Cp = Vector((0, yf - 0.25, -0.12)), Vector((0, -ya + 0.3, -0.12)), Vector((0, cl.y, cl.z))
        N = 26; size = (Tp - Pp).length
        ymin, ymax = min(Tp.y, Pp.y, Cp.y), max(Tp.y, Pp.y, Cp.y); span = max(ymax - ymin, -Cp.z + 0.2)
        UV = lambda p: ((p.y - ymin) / span, 1 + p.z / span)
        sm = MB(); sm.w2 = []; idx = {}
        for i in range(N + 1):
            for j in range(N + 1 - i):
                a, b = i / N, j / N; c = max(0.0, 1 - a - b)
                p = Tp * a + Pp * b + Cp * c
                inner = 27 * a * b * c
                p.x += inner * size * 0.075 + math.sin(math.pi * (1 - c)) * c * 0.03 * size * (a * b * 4)
                if crab and b + c > 1e-6:                    # the claw: the edge from peak to clew bites in toward the tack
                    e = b / (b + c); p += (Tp - p) * (0.42 * math.sin(math.pi * e) * (1 - a) ** 4)
                idx[(i, j)] = sm.add_v(p)
                sm.w2.append((min(1.0, inner * 1.2), c ** 0.7 * (1.0 - c ** 6)))      # corners stay pinned (ropes are made fast there)
        for i in range(N):
            for j in range(N - i):
                tri = [idx[(i, j)], idx[(i + 1, j)], idx[(i, j + 1)]]; sm.face(tri, [UV(sm.v[k]) for k in tri], 0)
                if j < N - i - 1:
                    tri = [idx[(i + 1, j)], idx[(i + 1, j + 1)], idx[(i, j + 1)]]; sm.face(tri, [UV(sm.v[k]) for k in tri], 0)
        img, nimg = tex([UV(Tp), UV(Pp), UV(Cp)])
        smat = material('Sail_' + name, img=img, normal=nimg, normal_strength=0.5, rough=1)
        so = sm.build('Sail_' + name, [smat], piv, smooth=True); so.location = O; so.rotation_euler = (-ang, 0, 0)
        empty('Clew_' + name, tuple(Cp), so)
        if crab:
            bm = MB(); bm.cyl(tuple(Tp + Vector((0.08, -0.2, 0.1))), tuple(Cp + Vector((0.08, 0, 0))), 0.07 + 0.002 * Ly, 0.05, s.SPAR, 8)
            bm.build('Boom_' + name, s.M, so)
        # running rigging
        s.rope(yo, (0, 0.45, 0.25), root, Vector(top) - Vector((-s.capr, 0, 0.45)), 0.005, 0.03)        # halyard
        s.rope(yo, (0, yf - 0.1, -0.05), root, tack, 0.02, 0.028)                                 # tack
        for v in vangs: s.rope(yo, (0.1, -ya + 0.5, 0.0), root, v, 0.03, 0.02)                    # vangs to the quarters
        for q in sheets: s.rope(so, Cp, root, q, 0.04, 0.02)                                      # sheets
        return yo, so

    # ------------------------------------------------------------------ the Oceanic lateen (Stage 2.10)
    def crab(s, name, tack, top, ang, yard, bang, boom, mast_y, sheets, vangs, tex, bite=0.34, bow=0.06, brace_limit=0.5, off=0.3):
        """The crab-claw sail as it was really set: two curved spars that meet at the tack, which rests in the bow; the upper is hoisted by a halyard to
        the masthead. Pivot_<name> is at the tack, so the whole claw swings about it. ang, bang: how steeply the spars rise; bite: how deep the claw is cut."""
        root = s.root; piv = empty('Pivot_' + name, tuple(tack), root); empty('SideOffset_' + name, (off, 0, 0), piv); empty('BraceLimit_' + name, (brace_limit, 0, 0), piv)
        Rinv = Matrix.Rotation(ang, 3, 'X'); O = Vector((off, 0, 0)); loc = lambda p: Rinv @ (Vector(p) - Vector(tack) - O)
        d = Rinv @ Vector((0, -math.cos(bang), math.sin(bang)))
        Y = lambda f: Vector((0, -yard * f, bow * yard * math.sin(math.pi * min(1, f * .92)) ))
        B = lambda f: d * boom * f + Vector((0, 0, -1)) * (bow * 1.1 * boom * math.sin(math.pi * min(1, f * .95)))
        r = 0.045 + 0.0035 * yard
        yd = MB(); n = 12
        for i in range(n): yd.cyl(tuple(Y(i / n)), tuple(Y((i + 1) / n)), r * (1 - .5 * i / n), r * (1 - .5 * (i + 1) / n), s.SPAR, 8)
        for i in range(1, 22): yd.torus(tuple(Y(i / 22)), r * (1.25 - .45 * i / 22), .010, s.ROPE, 8, 3, rot=(math.pi / 2, 0, 0))
        yo = yd.build('Yard_' + name, s.M, piv); yo.location = O; yo.rotation_euler = (-ang, 0, 0)
        NU, NS_ = 14, 18; sm = MB(); sm.w2 = []; idx = {}; size = (yard + boom) / 2
        for i in range(NU + 1):
            for j in range(NS_ + 1):
                u, f = i / NU, j / NS_; e = .985 * f * (1 - bite * math.sin(math.pi * u) ** 1.2); p = Y(e) * (1 - u) + B(e) * u + Vector((0, 0, -.03 * (1 - 2 * u))); bl = math.sin(math.pi * u) * e * (1 - .35 * f)
                p.x += .085 * size * bl; idx[(i, j)] = sm.add_v(p); sm.w2.append((min(1.0, bl * 1.1), .30 * math.sin(math.pi * u) * f))
        for i in range(NU):
            for j in range(NS_):
                q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; k = [idx[a] for a in q]; uv = [(a[0] / NU, 1 - a[1] / NS_) for a in q]
                if j == 0: k, uv = k[:3], uv[:3]
                sm.face(k, uv, 0)
        img, nimg = tex; so = sm.build('Sail_' + name, [material('Sail_' + name, img=img, normal=nimg, normal_strength=0.5, rough=1)], piv, smooth=True); so.location = O; so.rotation_euler = (-ang, 0, 0)
        bm = MB()
        for i in range(n): bm.cyl(tuple(B(i / n)), tuple(B((i + 1) / n)), r * .85 * (1 - .45 * i / n), r * .85 * (1 - .45 * (i + 1) / n), s.SPAR, 8)
        bm.build('Boom_' + name, s.M, so); C = B(.97); empty('Clew_' + name, tuple(C), so)
        f = (tack[1] - mast_y) / max(.1, math.cos(ang)) / yard
        s.rope(yo, tuple(Y(f)), root, tuple(Vector(top) - Vector((0, 0, .12))), 0.004, 0.026)
        s.rope(yo, tuple(Y(min(.9, f + .22))), root, tuple(Vector(top) - Vector((0, 0, .2))), 0.01, 0.014)
        for v in vangs: s.rope(yo, tuple(Y(.80)), root, v, .03, .014)
        for q in sheets: s.rope(so, tuple(B(.62)), root, q, .03, .017)
        return yo, so

    # ------------------------------------------------------------------ junk (Stage 1.46)
    def junk(s, name, attach, top, mast_r, w, drop, lead, battens, tex, sheet_to, brace_limit=1.25, peak=0.24, fine=False):
        """A battened lug sail of the Chinese and Korean kind, set fore-and-aft on an unstayed mast. Pivot_<name> sits
        on the mast at the yard; in its frame the sail lies in the plane x = just beside the mast, `lead` of its length
        forward of the mast and the rest aft, the yard rising aft to a peak and the leech fanned out. Full-length
        bamboo battens stiffen it (Battens_<name>, a child of the sail, so they reef with it); a crowfoot of sheetlets
        from the batten ends runs to one block at `sheet_to`. The game swings and fills it like a lateen (a name that
        does not begin "Sq")."""
        root = s.root
        piv = empty('Pivot_' + name, tuple(attach), root)
        empty('BraceLimit_' + name, (brace_limit, 0, 0), piv)
        off = mast_r + 0.1; side = 0.0
        if fine: side, off = mast_r + 0.17, 0.0          # (Stage 2.07: yard and sail are objects set beside the mast, so that only the belly turns when the wind does)
        fwd, aft = lead * w, (1 - lead) * w
        peak = peak * drop
        T, P = Vector((off, fwd, 0.0)), Vector((off, -aft, peak))
        F, C = Vector((off, fwd * 0.92, -drop)), Vector((off, -aft * 1.06, -drop))
        def pt(u, v):
            h = T + (P - T) * u; f = F + (C - F) * u
            q = h + (f - h) * v
            q.y -= 0.09 * w * math.sin(math.pi * v) * u ** 3          # the fanned, rounded leech
            q.x += (0.022 if fine else 0.035) * w * math.sin(math.pi * u) * math.sin(math.pi * v)
            if fine: q.x += .055 * abs(math.sin(math.pi * v * (battens + 1))) * math.sin(math.pi * u) ** .5; q.y += .07 * u ** 8 * abs(math.sin(math.pi * v * (battens + 1)))          # (every panel fills by itself, and its free edge is cut hollow)
            return q
        yd = MB()
        yd.cyl(tuple(T + Vector((0.02, 0.3, 0.06))), tuple(P + Vector((0.02, -0.2, 0.06))), 0.07 + 0.002 * w, 0.05 + 0.001 * w, s.SPAR, 8)
        yd.lathe((off, 0.0, 0.3), [(0.001, -0.15), (0.09, -0.08), (0.1, 0), (0.09, 0.08), (0.001, 0.15)], s.DARK, 6)   # halyard block
        yo = yd.build('Yard_' + name, s.M, piv)
        NU, NV = 16, 4 * (battens + 1) if fine else 14; sm = MB(); sm.w2 = []; idx = {}
        for i in range(NU + 1):
            for j in range(NV + 1):
                u, v = i / NU, j / NV
                idx[(i, j)] = sm.add_v(pt(u, v))
                sm.w2.append((0.6 * math.sin(math.pi * u) * math.sin(math.pi * v), (0.2 if fine else 0.55) * v ** 0.8))   # stiff: battens hold it
        for i in range(NU):
            for j in range(NV):
                q = [idx[(i, j)], idx[(i, j + 1)], idx[(i + 1, j + 1)], idx[(i + 1, j)]]
                sm.face(q, [(i / NU, 1 - j / NV), (i / NU, 1 - (j + 1) / NV), ((i + 1) / NU, 1 - (j + 1) / NV), ((i + 1) / NU, 1 - j / NV)], 0)
        img, nimg = tex
        smat = material('Sail_' + name, img=img, normal=nimg, normal_strength=0.5, rough=1)
        so = sm.build('Sail_' + name, [smat], piv, smooth=True)
        empty('Clew_' + name, tuple(C), so)
        bt = MB(); ends = []
        for k in range(1, battens + 2):
            v = min(1.0, k / (battens + 1))
            a, b = pt(0.0, v) + Vector((0.04, 0.15, 0)), pt(1.0, v) + Vector((0.04, -0.15, 0))
            if fine:                                       # a split bamboo on either face, lashed through; the lowest is the boom; a parrel holds each to the mast
                foot = k == battens + 1; r = .058 + .002 * w if foot else .026 + .001 * w
                for o in ((-.03,) if foot else (-.075, 0.0)): bt.cyl(tuple(a + Vector((o, 0, 0))), tuple(b + Vector((o, 0, 0))), r, r * .8, s.SPAR, 6)
                for q in range(9): c_ = a + (b - a) * ((q + .5) / 9); bt.torus(tuple(c_ + Vector((-.037, 0, 0))), r + .035, .009, s.ROPE, 6, 3, rot=(math.pi / 2, 0, 0))
                f = (a.y) / max(.01, a.y - b.y); zc = a.z + (b.z - a.z) * f; bt.torus((-side, 0, zc), mast_r + .12, .016, s.ROPE, 14, 4)
            else: bt.cyl(tuple(a), tuple(b), 0.045 + 0.0015 * w, 0.035 + 0.001 * w, s.SPAR, 6)
            ends.append(b)
        bt.build('Battens_' + name, s.M, so)
        # running rigging: halyard to the masthead, a parrel round the mast, sheetlets from every other batten end
        if fine: yo.location = so.location = (side, 0, 0)
        s.rope(yo, (off, 0.0, 0.3), root, Vector(top) - Vector((-s.capr, 0, 0.3)), 0.004, 0.03)
        if fine:                                           # sheetlets from the batten ends to two euphroes, and from each a sheet to the deck; topping lifts under the boom
            half = (len(ends) + 1) // 2; mid = Vector((off, C.y - .16 * w, 0))
            for q, part in enumerate((ends[:half], ends[half:])):
                if not part: continue
                zc = sum(e.z for e in part) / len(part) - .16 * drop; e_ = Vector((off, min(e.y for e in part) - (.10 if q else .13) * w, zc)); u = MB(); u.lathe(tuple(e_), [(0.001, -.26), (.05, -.20), (.045, 0), (.05, .20), (0.001, .26)], s.DARK, 6); u.build('Euphroe%d_%s' % (q, name), s.M, so)
                for i, e in enumerate(part): s.rope(so, e, so, e_ + Vector((0, 0, .18 - .36 * i / max(1, len(part) - 1))), .012, .011)
                s.rope(so, e_ - Vector((0, 0, .24)), root, Vector(sheet_to) + Vector((.12 * (1 - 2 * q), 0, 0)), .03, .017)
            for e in (F * .55 + C * .45, F * .12 + C * .88): s.rope(root, Vector(top) - Vector((-s.capr - .05, 0, .45)), so, e + Vector((-.05, 0, -.06)), .006, .012)
            return yo, so
        for k, e in enumerate(ends):
            if k % 2 == len(ends) % 2 or k == len(ends) - 1:
                s.rope(so, e, root, sheet_to, 0.04, 0.018)
        return yo, so

    # ------------------------------------------------------------------ square
    def square(s, name, pivot_pos, w, drop, course, mast_top, braces, sheets, tex, brace_limit=0.55, sheet_parent=None, tye=None):
        """A square sail hanging from its yard. Pivot_<name> sits at the yard's centre; the sail hangs along -Z
        (Godot furls it by scaling local Y toward the yard) and bellies forward (+Y).
        braces / sheets: {+1: world point, -1: world point} (sheets may be local to sheet_parent, e.g. the yard below)."""
        root = s.root
        piv = empty('Pivot_' + name, tuple(pivot_pos), root)
        empty('BraceLimit_' + name, (brace_limit, 0, 0), piv)
        yd = MB()
        yd.cyl((-w / 2 - 0.3, 0, 0), (0, 0, 0), 0.04 + 0.002 * w, 0.07 + 0.004 * w, s.SPAR, 10); yd.cyl((0, 0, 0), (w / 2 + 0.3, 0, 0), 0.07 + 0.004 * w, 0.04 + 0.002 * w, s.SPAR, 10)
        yd.torus((0, -0.12, 0), 0.18 + 0.01 * w, 0.04, s.ROPE, 12, 4, rot=(math.pi / 2, 0, 0))
        for sx in (-1, 1): yd.lathe((sx * w * 0.48, 0, 0.12), [(0.001, -0.1), (0.06, -0.05), (0.065, 0), (0.06, 0.05), (0.001, 0.1)], s.DARK, 6)   # lift blocks
        yo = yd.build('Yard_' + name, s.M, piv)
        NX, NZ = 18, 12; sm = MB(); sm.w2 = []; idx = {}
        belly = 0.07 * drop
        for i in range(NX + 1):
            for j in range(NZ + 1):
                u, v = i / NX, j / NZ
                x = (u - 0.5) * w * (1.0 + 0.04 * v)
                z = -0.12 - v * drop * (1 - 0.06 * math.sin(math.pi * u))
                prof = math.sin(math.pi * u) ** 0.9 * math.sin(math.pi * (0.1 + 0.85 * v))
                y = 0.06 + belly * prof
                idx[(i, j)] = sm.add_v(Vector((x, y, z)))
                sm.w2.append((math.sin(math.pi * u) * math.sin(math.pi * v), v ** 0.8 * (1.0 - (abs(2 * u - 1) * v) ** 6)))
        for i in range(NX):
            for j in range(NZ):
                q = [idx[(i, j)], idx[(i + 1, j)], idx[(i + 1, j + 1)], idx[(i, j + 1)]]
                sm.face(q, [(i / NX, 1 - j / NZ), ((i + 1) / NX, 1 - j / NZ), ((i + 1) / NX, 1 - (j + 1) / NZ), (i / NX, 1 - (j + 1) / NZ)], 0)
        img, nimg = tex
        smat = material('Sail_' + name, img=img, normal=nimg, normal_strength=0.5, rough=1)
        so = sm.build('Sail_' + name, [smat], piv, smooth=True)
        clews = {}
        for sx, tag in ((-1, 'L'), (1, 'R')):
            p = sm.v[idx[(0 if sx < 0 else NX, NZ)]]
            clews[sx] = p.copy()
            empty('Clew%s_%s' % (tag, name), tuple(p), so)
        # running rigging: lifts and tye to the masthead, braces aft to the rail, sheets from the clews
        if mast_top is not None:
            for sx in (-1, 1): s.rope(yo, (sx * w * 0.48, 0, 0.12), root, Vector(mast_top) + Vector((sx * max(0.15, s.capr), -0.1 if not s.capr else 0.0, -0.3)), 0.004, 0.02)
            s.rope(yo, (0, -0.12, 0.15), root, tye or Vector(mast_top) - Vector((0, 0.05 - s.capr, 0.5)), 0.004, 0.03)
        for sx in (-1, 1):
            if braces: s.rope(yo, (sx * (w / 2 + 0.15), 0, 0), root, braces[sx], 0.035, 0.02)
            if sheets: s.rope(so, clews[sx], sheet_parent or root, sheets[sx], 0.05, 0.022)
        return yo, so

    # ------------------------------------------------------------------ sails of the eighteenth century (Stage 2.24)
    def jib(s, name, tack, head, foot, hoist, tex, sheets):
        """A headsail on a stay: Pivot_<name> at its tack, the stay is its "yard" (no spar), foot: how far aft its clew is. hoist: how much of the stay it uses."""
        root = s.root; tack, head = Vector(tack), Vector(head); d = head - tack; ang = math.atan2(d.z, -d.y); Ly = d.length * hoist; piv = empty('Pivot_' + name, tuple(tack), root); empty('BraceLimit_' + name, (0.10, 0, 0), piv)
        Rm = Matrix.Rotation(-ang, 3, 'X'); Ri = Rm.inverted(); Cw = Vector((0, -foot, foot * .16)); Tp, Pp, Cp = Vector((0, -.25, -.10)), Vector((0, -Ly, -.10)), Ri @ Cw
        yd = MB(); yd.cyl((0, -.1, 0), (0, -Ly - .2, 0), .020, .020, s.ROPE, 5); yo = yd.build('Yard_' + name, s.M, piv); yo.rotation_euler = (-ang, 0, 0)
        N = 18; size = Ly; sm = MB(); sm.w2 = []; idx = {}; ys = [Tp.y, Pp.y, Cp.y]; y0, sp = min(ys), max(max(ys) - min(ys), -Cp.z + .2)
        for i in range(N + 1):
            for j in range(N + 1 - i):
                a, b = i / N, j / N; c = max(0.0, 1 - a - b); p = Tp * a + Pp * b + Cp * c; inner = 27 * a * b * c; p.x += inner * size * .045; idx[(i, j)] = sm.add_v(p); sm.w2.append((min(1.0, inner * 1.2), c ** .7 * (1 - c ** 6)))
        UV = lambda p: ((p.y - y0) / sp, 1 + p.z / sp)
        for i in range(N):
            for j in range(N - i):
                for tri in [[(i, j), (i + 1, j), (i, j + 1)]] + ([[(i + 1, j), (i + 1, j + 1), (i, j + 1)]] if j < N - i - 1 else []): k = [idx[q] for q in tri]; sm.face(k, [UV(sm.v[q]) for q in k], 0)
        img, nimg = tex; so = sm.build('Sail_' + name, [material('Sail_' + name, img=img, normal=nimg, normal_strength=.5, rough=1)], piv, smooth=True); so.rotation_euler = (-ang, 0, 0); empty('Clew_' + name, tuple(Cp), so)
        for q in sheets: s.rope(so, Cp, root, sheets[q], .05, .018)
        return yo, so

    def gaff(s, name, at, gf, bm, ho, tex, mast_r, top, sheets, vangs, ang=.60):
        """A driver: hung from a gaff, spread below by a boom. Pivot_<name> is at the gaff's jaws (it furls up to the gaff); at: the boom's jaws; gf, bm: how long they are; ho: the luff."""
        root = s.root; at = Vector(at); jaw = at + Vector((0, 0, ho)); piv = empty('Pivot_' + name, tuple(jaw), root); empty('BraceLimit_' + name, (.75, 0, 0), piv); pk = Vector((0, -gf * math.cos(ang), gf * math.sin(ang))); T, P, F, C = Vector((0, -.10, -.10)), pk * .97 + Vector((0, 0, -.10)), Vector((0, -.10, -ho + .25)), Vector((0, -bm * .95, -ho + .55))
        yd = MB(); yd.cyl((0, .25, -.10), tuple(pk), .13, .07, s.SPAR, 10); yd.torus((0, .05 + mast_r, -.03), mast_r + .06, .03, s.ROPE, 14, 4); yd.cyl((0, .25, -ho), (0, -bm, -ho + .30), .15, .09, s.SPAR, 10); yd.torus((0, .05 + mast_r, -ho), mast_r + .06, .03, s.ROPE, 14, 4); yo = yd.build('Yard_' + name, s.M, piv)
        NU, NV = 16, 14; sm = MB(); sm.w2 = []; idx = {}
        for i in range(NU + 1):
            for j in range(NV + 1):
                u, v = i / NU, j / NV; a = T + (P - T) * u; b = F + (C - F) * u; p = a + (b - a) * v; bl = math.sin(math.pi * u) * math.sin(math.pi * v); p.x += .05 * ho * bl; idx[(i, j)] = sm.add_v(p); sm.w2.append((bl, .4 * bl))
        for i in range(NU):
            for j in range(NV): q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; sm.face([idx[a] for a in q], [(a[0] / NU, 1 - a[1] / NV) for a in q], 0)
        img, nimg = tex; so = sm.build('Sail_' + name, [material('Sail_' + name, img=img, normal=nimg, normal_strength=.5, rough=1)], piv, smooth=True); empty('Clew_' + name, tuple(C), so)
        s.rope(yo, tuple(pk * .62 + Vector((0, 0, .1))), root, tuple(Vector(top) - Vector((0, .2, .5))), .004, .026); s.rope(yo, tuple(pk * .95), root, tuple(Vector(top) - Vector((0, .2, .2))), .006, .020)
        for q in sheets: s.rope(yo, (0, -bm * .86, -ho + .16), root, tuple(sheets[q]), .03, .022); s.rope(yo, tuple(pk), root, tuple(vangs[q]), .03, .018)
        return yo, so
