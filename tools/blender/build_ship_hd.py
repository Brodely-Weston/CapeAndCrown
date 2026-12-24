"""Cape & Crown -- the detailed ships (Stage 1.94). The barca is the first; the others are to follow her, one at a time.

    python tools/blender/build_ship_hd.py --outdir godot/assets/models/ships [--only barca]      (Blender's bpy, numpy)

A ship that has an entry in HD below is built here instead of in build_ships.py. Her lines (length, beam, sheer, masts) still come from
SPECS there, and every node name the game reads is the same. What is new:
  * every strake, deck plank, rail and frame is a piece of its own, and takes a strip of ONE timber texture to itself (hd_mesh.Trim)
  * GunMount_<P|S>_<n>    where a gun may stand: on the deck at the inside of the bulwark, facing outboard, child Rail = the top of the rail.
                          The game puts the guns fitted in her cannon slots there (scripts/ship_guns.gd), n = the order they are filled in.
    GunPort_<P|S>_<n>     the piece of bulwark that closes the port there: shown while the mount is empty or carries a swivel gun
  * Whole_<k> / Broken_<k> (k = 1, 2)    the parts of her that are shot away, sound and broken; the game shows one or the other
Blender axes: +X starboard, +Y bow, +Z up, waterline at Z = 0; 1 unit = 1 m.
"""
import bpy, math, os, random, sys
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_ships as BS
from tw_common import empty, export_glb, material
from mathutils import Matrix
from hd_mesh import HB, Trim, V, lateen_tex, sail_tex, spar_tex
from ship_rig import Rig

# mounts: (side, y): side +1 starboard; in the order they are filled, so the first gun of each side stands amidships-aft. The two sides are staggered,
#         so that long guns run in past each other. port: half the width of the opening.
# wounds: (stage, side, first strake, last strake, y from, y to): strakes counted up from the waterline, 0 the lowest
HD = {
    'barca': dict(
        mounts=[(1, -1.60), (-1, -2.62), (1, 2.85), (-1, 1.78)], port=.33,
        strakes='tttWppWoo', upper='oopo', hatch=(4.05, .84, .78), barrels=[(-1.02, 3.62), (-.68, -5.86)], sacks=(.92, 4.05), coils=[(-.62, 5.0), (.95, -.35)],
        belay=dict(SqMain=(-3.42, -.98)), crew=[('haul', .45, 0.0, 0), ('lookout', 0.0, 5.25, 0), ('coil', -1.0, -.75, 180)],
        wounds=[(1, 1, 3, 5, -3.35, -2.55), (1, -1, 1, 3, 2.7, 3.45), (1, -1, 7, 8, 3.1, 3.75), (2, 1, 1, 4, 1.25, 2.3), (2, -1, 3, 5, -1.9, -.95), (2, 1, 7, 8, 3.75, 4.5), (2, -1, 7, 8, -1.75, -1.1), (2, 1, 10, 11, -5.5, -4.7)],
        deckwounds=[(2, -.55, 2.35, .30, .55)]),
    'barinel': dict(  # Stage 1.95. The barca's bigger cousin: a forecastle, a lateen mizzen, five sweeps a side. Rowers and guns share the waist: each has a stretch of rail to itself
        spec=dict(tiller=2.1, masts=[dict(name='SqMain', kind='square', t=.58, h=11.0, r0=.22, rake=.04, course=8.6, drop=7.6), dict(name='Mizzen', kind='lateen', t=.158, h=6.5, r0=.13, rake=.08, yard=7.5)]),
        palette=dict(paint=(.50, .17, .09), oak=(.57, .39, .23), tar=(.25, .185, .14)),
        mounts=[(1, -3.00), (-1, -1.90), (1, 2.10), (-1, 3.16)], port=.33, oars={1: [-2.02, -.90, .30, 3.06, 4.24], -1: [-3.38, -.90, .30, 1.60, 4.22]},
        strakes='ttttWppWoo', upper='oooppoo', fore='oppo', hatch=(5.12, 1.0, .84), barrels=[(-1.22, 5.32), (-1.08, 5.96), (-1.15, -7.35)], hearth=(1.12, 5.75), coils=[(.62, 7.25), (-1.25, -5.35)],
        ladder=1.42, belay=dict(SqMain=(-3.60, -.35)), crew=[('haul', .45, .58, 0), ('lookout', 0.0, 7.45, 0), ('repair', .30, 4.30, -90), ('coil', -.75, -5.15, 180)], fenders=(-5.6, 4.9), cat=(.945, .892), hawse=.965, bitts=6.98,
        wounds=[(1, 1, 4, 6, 3.35, 4.25), (1, -1, 1, 4, -4.5, -3.6), (1, -1, 8, 9, 4.75, 5.45), (2, 1, 1, 4, -1.95, -.80), (2, -1, 4, 6, 1.95, 2.95), (2, 1, 8, 9, 4.85, 5.60), (2, -1, 8, 9, -2.95, -2.40), (2, 1, 12, 13, -5.65, -4.85)],
        deckwounds=[(2, -.20, -.35, .30, .52)]),

    # ---- Stage 1.96: the barca's relatives in the north
    'crayer': dict(  # the small English coaster: oak, with the Tudors' green about her
        spec=dict(tiller=1.9, masts=[dict(name='SqMain', kind='square', t=.56, h=9.6, r0=.2, rake=.04, course=7.2, drop=6.2), dict(name='Mizzen', kind='lateen', t=.155, h=5.6, r0=.12, rake=.08, yard=6.2)]),
        palette=dict(paint=(.13, .31, .18), oak=(.60, .44, .27)), mounts=[(1, -1.72), (-1, -2.70)], port=.33, strakes='tttWppWoo', upper='oooppoo', fore='opo', hatch=(2.75, 1.15, 1.0), barrels=[(1.32, 4.15), (1.22, 4.82), (-1.38, 4.05)], sacks=(-1.05, 1.95), coils=[(.62, 5.35), (1.35, -.55)],
        ladder=1.25, belay=dict(SqMain=(-3.42, -.92)), crew=[('haul', .45, .02, 0), ('lookout', 0.0, 6.28, 0), ('coil', -1.0, -.75, 180)], fenders=(-4.5, 3.9), cat=(.950, .902), hawse=.965, bitts=5.35,
        wounds=[(1, 1, 3, 5, 2.3, 3.2), (1, -1, 1, 3, -1.9, -1.0), (1, -1, 7, 8, 2.2, 2.85), (2, 1, 1, 4, -3.4, -2.4), (2, -1, 3, 5, 2.7, 3.6), (2, 1, 7, 8, 3.0, 3.7), (2, -1, 7, 8, -1.75, -1.15), (2, 1, 11, 12, -6.85, -6.30)], deckwounds=[(2, .30, -.85, .30, .50)]),
    'balinger': dict(  # the English sailing barge: long and low, whitewashed over green, six sweeps a side
        palette=dict(paint=(.13, .31, .18), paint2=(.80, .765, .67)), mounts=[(1, -4.92), (-1, -3.88), (1, 2.12), (-1, 3.18)], port=.33, oars={1: [-2.85, -1.65, -.45, .75, 4.15, 5.30], -1: [-2.85, -1.65, -.45, .75, 4.15, 5.30]},
        strakes='tttWpWqq', upper='qpppq', fore='qpq', barrels=[(-.82, 6.55), (.80, 6.62)], coils=[(-.55, -7.95), (.0, -.95)],
        ladder=1.10, belay=dict(SqMain=(-5.68, -1.05)), crew=[('lookout', 0.0, 8.05, 0), ('haul', .45, .30, 0), ('idle', -.55, -7.55, 180), ('coil', 0.0, -2.1, 180)], fenders=(-6.6, 6.2), cat=(.948, .895), hawse=.965, bitts=7.15,
        wounds=[(1, 1, 2, 4, 3.9, 4.8), (1, -1, 1, 3, -5.6, -4.7), (1, -1, 6, 7, -2.55, -1.95), (2, 1, 1, 3, -2.4, -1.3), (2, -1, 2, 4, 3.8, 4.9), (2, 1, 6, 7, 5.62, 6.25), (2, -1, 6, 7, 4.42, 5.02), (2, 1, 9, 10, -9.2, -8.62)], deckwounds=[(2, .1, 5.0, .26, .50)]),
    'barque': dict(  # the French barque of the Breton coast: three masts, whitewashed over blue, three guns a side
        spec=dict(tiller=1.9, masts=[dict(name='SqFore', kind='square', t=.80, h=7.5, r0=.15, rake=.08, course=5.0, drop=4.4, sh=2), dict(name='SqMain', kind='square', t=.52, h=10.0, r0=.21, rake=.04, course=7.4, drop=6.4, gap=.5), dict(name='Mizzen', kind='lateen', t=.155, h=6.0, r0=.12, rake=.08, yard=6.6)]),
        palette=dict(paint=(.13, .20, .45), paint2=(.80, .765, .67)), mounts=[(1, -3.24), (-1, -2.26), (1, -1.28), (-1, 1.08), (1, 2.10), (-1, 3.14)], port=.33, strakes='tttWppWqq', upper='qqppqq', fore='qpq', hatch=(5.42, .86, .72), barrels=[(-1.60, -.55), (-1.60, .12)], coils=[(-.62, 6.5), (1.55, .35)],
        ladder=1.18, belay=dict(SqFore=(1.58, 2.62), SqMain=(-3.93, -.60)), crew=[('haul', .45, -.62, 0), ('lookout', 0.0, 6.78, 0), ('coil', -.75, -1.25, 180)], fenders=(-4.9, 2.95), cat=(.950, .902), hawse=.965, bitts=6.05,
        wounds=[(1, 1, 3, 5, -2.7, -1.8), (1, -1, 1, 3, 1.3, 2.3), (1, -1, 7, 8, -3.5, -2.9), (2, 1, 1, 4, .9, 2.0), (2, -1, 3, 5, -3.6, -2.6), (2, 1, 7, 8, -2.6, -1.95), (2, -1, 7, 8, 1.75, 2.45), (2, 1, 11, 12, -7.30, -6.70)], deckwounds=[(2, .15, 2.6, .30, .50)]),
    'pinasse': dict(  # the pinasse of Bayonne: long, narrow and quick, two lateens, five sweeps a side; yellow over blue
        spec=dict(masts=[dict(name='Main', kind='lateen', t=.56, h=9.5, r0=.15, rake=.1, yard=12.0), dict(name='Fore', kind='lateen', t=.82, h=7.0, r0=.12, rake=.14, yard=8.5, sh=2)]),
        palette=dict(paint=(.13, .20, .45), paint2=(.74, .55, .24)), mounts=[(1, -3.48), (-1, -2.44), (1, 1.98), (-1, 3.00)], port=.33, oars={1: [-5.10, -1.55, -.60, .55, 3.90], -1: [-5.10, -1.55, -.60, .55, 3.90]},
        strakes='ttWpWqq', upper='qpq', fore='qq', barrels=[(-.62, 6.32), (.60, 6.38)], coils=[(-.50, -7.7), (.0, -.95)],
        ladder=.55, belay={}, crew=[('lookout', 0.0, 7.48, 0), ('haul', .35, .30, 0), ('idle', .42, -7.55, 180)], fenders=(-6.4, 4.75), cat=(.950, .902), hawse=.965, bitts=6.85,
        wounds=[(1, 1, 1, 3, -1.5, -.6), (1, -1, 1, 3, 2.3, 3.2), (1, -1, 5, 6, -1.34, -.80), (2, 1, 1, 3, 2.4, 3.4), (2, -1, 1, 3, -4.9, -3.9), (2, 1, 5, 6, 2.65, 3.30), (2, -1, 5, 6, -4.65, -4.0)], deckwounds=[(2, -.05, -1.9, .24, .46)]),
    'buss': dict(  # the Dutch herring buss: a plain working ship, three square sails, herring barrels lashed along her sides
        spec=dict(tiller=1.9, masts=[dict(name='SqFore', kind='square', t=.82, h=9.0, r0=.17, rake=.05, course=6.2, drop=5.4), dict(name='SqMain', kind='square', t=.52, h=11.5, r0=.22, rake=.03, course=8.0, drop=7.0), dict(name='SqMizzen', kind='square', t=.135, h=7.0, r0=.14, rake=.04, course=4.6, drop=4.0)]),
        palette=dict(paint=(.12, .30, .29), oak=(.55, .375, .22), tar=(.23, .165, .12)), mounts=[(1, -3.42), (-1, -2.38), (1, 1.98), (-1, 3.02)], port=.33, strakes='ttttWppWoo', upper='ooppo', hatch=(4.25, 1.4, .95), barrels=[(1.92, -1.15), (1.98, -.50), (1.98, .15), (1.95, .80), (-1.95, -.95), (-1.98, -.30), (-1.95, .35), (-1.62, 5.35), (1.62, 5.30)], baskets=[(-1.55, 4.55), (1.62, 4.50), (-1.52, -4.55)], coils=[(-.62, 7.35)],
        ladder=1.45, belay=dict(SqFore=(1.36, 4.05), SqMain=(-4.85, -1.62), SqMizzen=(-7.65, -7.12)), crew=[('haul', .50, -.40, 0), ('lookout', 0.0, 7.75, 0), ('carry', .85, -4.6, None, .85, .2), ('coil', -.85, -1.55, 180)], fenders=(-6.3, 6.4), bitts=8.12,
        wounds=[(1, 1, 4, 6, 2.7, 3.6), (1, -1, 1, 4, 1.5, 2.5), (1, -1, 8, 9, -4.3, -3.6), (2, 1, 1, 4, -2.7, -1.7), (2, -1, 4, 6, -3.9, -3.0), (2, 1, 8, 9, -2.75, -2.05), (2, -1, 8, 9, 1.55, 2.25), (2, 1, 11, 12, -8.80, -8.22)], deckwounds=[(2, -.40, -3.4, .30, .52)]),

    # ---- Stage 1.97: the caravels
    'lightCaravel': dict(  # the caravela latina of the discoveries. Her lines were in build_caravel.py, a script of her own, and her file is still assets/models/caravel.glb
        out='../caravel.glb', spec=dict(L=18.0, B=5.0, D=1.7, FB=1.7, bulwark=.45, bow_rise=.75, stern_rise=.35, stern_w=.64, aft=[(.28, 1.3)], fore=[], tiller=2.5,
                 masts=[dict(name='Main', kind='lateen', t=.665, h=14.0, r0=.27, rake=.12, yard=19.0, sheet=-3.12), dict(name='Mizzen', kind='lateen', t=.205, h=9.0, r0=.17, rake=.10, yard=11.5)]),
        palette=dict(paint=(.44, .10, .075), oak=(.62, .43, .26)), mounts=[(1, -2.55), (-1, -1.55), (1, -.50), (-1, .55), (1, 3.95), (-1, 4.95)], port=.33, strakes='ttttWppoWoo', upper='oooopppo', hatch=(1.68, 1.15, .84),
        barrels=[(-1.92, 1.50), (-1.92, 2.15), (1.98, .60), (-1.15, 6.18)], hearth=(1.28, 5.30), sacks=(.95, 6.35), coils=[(-.55, 7.25), (1.35, -4.75), (.62, 2.95)], ladder=1.38, belay={},
        crew=[('swab', -.95, -4.7, None, -1.0, -7.2), ('haul', .42, 2.42, 0), ('lookout', 0.0, 7.55, 0), ('carry', .20, -2.95, None, .15, .95), ('repair', 1.62, 1.75, -90), ('coil', -.85, -8.0, 180)], fenders=(-7.55, 6.1), bitts=8.05,
        wounds=[(1, 1, 4, 6, -2.0, -1.0), (1, -1, 1, 4, -1.0, 0.0), (1, -1, 9, 10, -.75, -.10), (2, 1, 1, 4, 4.4, 5.5), (2, -1, 4, 6, 3.6, 4.6), (2, 1, 9, 10, .30, 1.0), (2, -1, 9, 10, 3.6, 4.3), (2, 1, 14, 15, -8.6, -7.9)], deckwounds=[(2, .25, -1.0, .30, .52)]),
    'caravelaRedonda': dict(  # the "round" caravel: a square foremast with a fighting top, two lateens; red and whitewash
        spec=dict(masts=[dict(name='SqFore', kind='square', t=.80, h=11.5, r0=.2, rake=.05, course=7.4, drop=6.6, top=True, topmast=4.5, topsail=4.4, sh=2), dict(name='Main', kind='lateen', t=.55, h=16.5, r0=.27, rake=.12, yard=21.0, sheet=-5.72, tack=5.82), dict(name='Mizzen', kind='lateen', t=.16, h=9.5, r0=.17, rake=.10, yard=11.5)]),
        palette=dict(paint=(.44, .10, .075), paint2=(.80, .765, .67)), mounts=[(1, -3.25), (-1, -4.28), (1, -1.20), (-1, -2.22), (1, 2.10), (-1, 3.15), (1, 4.20), (-1, 5.20)], port=.33, strakes='ttttWpppoWoo', upper='ooopqqpoo', fore='opqpo', hatch=(-.12, 1.35, 1.0),
        barrels=[(-2.42, -1.05), (-2.46, -.38), (2.46, -.15), (2.46, .52), (-1.38, 7.45), (-1.22, 8.12)], hearth=(1.22, 7.72), coils=[(.70, 9.6), (-1.5, -6.0), (2.25, 1.25)], binnacle=(-.55, -8.15), ladder=1.80,
        belay=dict(SqFore=(2.62, 4.70, 3.68)), crew=[('haul', .50, .62, 0), ('haul', .55, 5.62, 0), ('lookout', 0.0, 9.95, 0), ('swab', -1.35, -6.0, None, -1.35, -8.8), ('carry', .30, -4.5, None, .95, -.9), ('repair', 2.20, -.85, -90), ('coil', -.95, -9.3, 180), ('idle', -2.05, .55, 90)],
        fenders=(-6.35, 7.35), cat=(.950, .905), hawse=.965, bitts=8.55,
        wounds=[(1, 1, 4, 7, -2.6, -1.6), (1, -1, 1, 4, -1.7, -.7), (1, -1, 10, 11, -1.65, -.95), (2, 1, 1, 4, 2.6, 3.8), (2, -1, 4, 7, 3.4, 4.5), (2, 1, 10, 11, 2.85, 3.52), (2, -1, 10, 11, 3.85, 4.50), (2, 1, 15, 16, -10.4, -9.6)], deckwounds=[(2, .1, 3.7, .32, .55)]),
    'naveLatina': dict(  # the lateen merchantman of Venice: three great lateens, five guns a side, blue about her
        spec=dict(masts=[dict(name='Fore', kind='lateen', t=.78, h=15.0, r0=.27, rake=.14, yard=19.0, sh=2, sheet=1.60), dict(name='Main', kind='lateen', t=.47, h=13.0, r0=.24, rake=.10, yard=16.0, sh=2, gap=.55, sheet=-6.62), dict(name='Mizzen', kind='lateen', t=.17, h=8.5, r0=.15, rake=.08, yard=9.5)]),
        palette=dict(paint=(.12, .24, .43), oak=(.58, .42, .26)), mounts=[(1, -4.20), (-1, -5.22), (1, -2.20), (-1, -3.20), (1, .12), (-1, 1.12), (1, 2.12), (-1, 3.12), (1, 4.12), (-1, 5.12)], port=.33, strakes='ttttWppooWoo', upper='ooopppoo', fore='oppo', hatch=(8.0, 1.35, 1.05),
        barrels=[(-2.72, -.35), (-2.72, -1.02), (-2.70, -1.68), (-1.72, 7.35), (-1.60, 8.05)], hearth=(1.70, 7.45), sacks=(2.55, -.75), coils=[(.75, 10.3), (-1.9, -6.8), (.55, 6.0)], binnacle=(-.60, -8.75), ladder=1.95, belay={},
        crew=[('haul', .45, -1.28, 0), ('haul', .45, 6.15, 0), ('lookout', 0.0, 10.55, 0), ('carry', .35, -5.3, None, .35, -1.95), ('coil', -1.25, -7.1, 180), ('repair', 2.30, -1.45, -90)], fenders=(-7.05, 7.9), cat=(.945, .895), hawse=.965, bitts=9.15,
        wounds=[(1, 1, 4, 6, -3.6, -2.6), (1, -1, 1, 4, 1.2, 2.3), (1, -1, 10, 11, -2.6, -1.95), (2, 1, 1, 4, 2.4, 3.6), (2, -1, 4, 6, 3.4, 4.4), (2, 1, 10, 11, .75, 1.42), (2, -1, 10, 11, 1.95, 2.60), (2, 1, 15, 16, -11.3, -10.5)], deckwounds=[(2, -.1, 4.6, .32, .55)]),
}
KIND = dict(t='tar', o='oak', p='paint', q='paint2', W='wale', b='bottom')
TH = .10                       # her side is this thick


class Lines(BS.Hull):
    """Her lines without the castles: the planking runs in one sweep from end to end, and the quarterdeck's sides stand on top of it."""
    def __init__(s, sp):
        super().__init__(dict(sp, aft=[], fore=[])); s.te, s.rise = sp['aft'][0]; s.yb = s.y(s.te); s.HANCE = .62
        s.ts, s.frise = sp['fore'][0] if sp.get('fore') else (2.0, 0.0); s.HF = .50; s.yf = s.raw(s.ts, s.main_deck(s.ts) + s.frise).y if s.frise else 99.0      # (yf: where the step up to the forecastle deck really is: her bow rakes)
    def S(s, t): return s.sheer(min(1, max(0, t)))
    def W(s, t): return -.05 + .22 * max(0, (t - .72) / .28) ** 2
    def raw(s, t, z):
        t = min(1.0, max(0.0, t)); hb, zs, zk = s.half_beam(t), s.S(t), s.keel_z(t); v = (z - zk) / max(.01, zs - zk); vv = min(1.0, max(0.0, v)); a = math.acos(1 - vv); p = .62 + .9 * abs(t - .45)
        x = hb * max(0.0, math.sin(a)) ** p * (1 - .05 * max(0.0, (a / (math.pi / 2) - .78) / .22) ** 2) - max(0.0, z - zs) * .06 * min(1, hb)
        y = s.y(t)
        if t > .8: y += (t - .8) / .2 * .05 * s.L * vv * v
        if t < .04: y -= (1 - t / .04) * .022 * s.L * v
        return V(max(0.0, x), y, z)
    def at(s, t, z, off=0.0, side=1):
        """A point on her side and the way it faces; off: this far out of the planking (inboard if negative)."""
        t0, t1 = max(.0015, min(.985, t - .004)), max(.0095, min(.993, t + .004)); zz = max(z, s.keel_z(min(.985, t)) + .03); n = (s.raw(t1, zz) - s.raw(t0, zz)).cross(s.raw(min(.985, max(.002, t)), zz + .02) - s.raw(min(.985, max(.002, t)), zz - .02)) * -1
        if n.x < 0: n = -n
        n = n.normalized() if n.length > 1e-9 else V(1, 0, 0); p = s.raw(t, z) + n * off
        if off < 0: p.x = max(0.0, p.x)
        return V(p.x * side, p.y, p.z), V(n.x * side, n.y, n.z)
    def edge(s, t, z, side=1): return s.raw(t, z).x * side                       # (the outside of the planking)
    def inner(s, t, z): return max(.02, s.raw(t, z).x - TH)
    def deck(s, t): return s.main_deck(t) + (s.rise if t < s.te else 0.0) + (s.frise if t > s.ts else 0.0)
    def deck_y(s, y): return s.main_deck(s.t_of(y)) + (s.rise if y < s.yb else 0.0) + (s.frise if y > s.yf else 0.0)
    def top(s, t): return s.S(t) + (s.rise if t < s.te else 0.0) + (s.frise if t > s.ts else 0.0)
    def bounds(s, t, n): return [s.W(t) + (s.S(t) - s.W(t)) * j / n for j in range(n + 1)]
    def fend(s, h): return s.t_of(s.y(s.ts) - s.HF * (1 - min(1, max(0, h))) ** 2.4)      # ... and where the forecastle's side begins
    def qend(s, h): return s.t_of(s.yb + s.HANCE * (1 - min(1, max(0, h))) ** 2.4)      # where the quarterdeck's side ends, h of the way up it


class Ship:
    def __init__(s, key):
        s.key, s.hd = key, HD[key]; s.sp = dict(BS.SPECS.get(key, {}), **s.hd.get('spec', {})); s.H = Lines(s.sp); s.L, s.B = s.H.L, s.H.B; bpy.ops.wm.read_factory_settings(use_empty=True)
        s.trim = Trim(s.hd.get('palette')); ti, tn = s.trim.paint(); sa, sn = spar_tex()
        s.M = [material('Hull', img=ti, normal=tn, normal_strength=.55), material('Rope', (.17, .115, .062), rough=1), material('Iron', (.040, .037, .035)), material('Spar', img=sa, normal=sn, normal_strength=.35), material('DarkWood', (.105, .055, .027)),
               material('Glass', (.10, .11, .10), emit=(.26, .15, .05)), material('Canvas', (.36, .28, .175), rough=1), material('Gold', (.72, .47, .12), rough=.4, metal=.8)]
        s.ROPE, s.IRON, s.SPAR, s.DARK, s.GLASS, s.CANVAS, s.GOLD = range(1, 8); s.root = empty(key, (0, 0, 0)); s.hull, s.props = HB(s.trim), HB(s.trim); s.whole = {1: HB(s.trim), 2: HB(s.trim)}; s.broken = {1: HB(s.trim), 2: HB(s.trim)}; s.rng = random.Random(1502)
        s.NS = len(s.hd['strakes']); s.sill = s.NS - 2; s.lids = [HB(s.trim) for _ in s.hd['mounts']]

    # ------------------------------------------------------------------ her side
    def stations(s, a, b):
        """Where the planking is bent: every 28 cm, closer at the bow, and at the edges of every port and wound. The same for all of it, so no two planks part."""
        if not hasattr(s, 'T'):
            H = s.H; cut = sorted({round(H.t_of(q), 6) for d, y in s.hd['mounts'] for q in (y - s.hd['port'], y + s.hd['port'])} | {round(H.t_of(w[k]), 6) for w in s.hd['wounds'] for k in (4, 5)} | {H.te - .012, H.te - .004} | ({H.ts + .008} if H.frise else set())); t = 0.0; T = list(cut)
            while t < 1.0:
                if all(abs(t - c) > .005 for c in cut): T.append(t)
                t += .0225 if t < .80 else (.0125 if t < .93 else .007)
            s.T = sorted(T)
        return [a] + [t for t in s.T if a + .0005 < t < b - .0005] + [b]

    def strake(s, mb, side, j, a, b, zlo, zhi, kind, off=0.0, seed=None, inside=False, ends=None, tilt=0.0):
        """One run of planking from t = a to b between two heights (functions of t). ends: its forward end as a function of height, 0..1."""
        H = s.H; seed = j * 5 + (0 if side > 0 else 3) if seed is None else seed; wale = kind == 'wale'; e = .014; P, N, U = [], [], []
        base = -TH if inside else off; rows = [(0, -.012, -.35), (e, 0, -.12), (e * 2.2, 0, 0), (-e * 2.2, 0, 0), (-e, 0, .06), (0, -.012, .15)]
        if wale: rows = [(0, -.02, -1.6), (0, .045, -1.6), (.018, .062, -.5), (.035, .064, 0), (-.035, .064, 0), (-.018, .062, .5), (0, .045, 1.6), (0, -.02, 1.6)]
        if kind == 'bottom': rows = [(0, 0, 0), (0, 0, 0)]
        ts = s.stations(a, b)
        for i, t in enumerate(ts):
            f = (t - a) / (b - a); lo, hi = zlo(t), zhi(t); A, B_, C = [], [], []
            for q, (dz, o, lean) in enumerate(rows):
                z = (lo if q < len(rows) / 2 else hi) + dz; tt = t
                if ends:
                    e_ = ends(max(0, min(1, (z - lo + ends.z0(t)) / ends.h))); tt = e_ + (b - e_) * f if ends.start else a + (e_ - a) * f; zz = z - H.S(t) + H.S(tt)
                else: zz = z
                p, n = H.at(tt, zz, base + (-o if inside else o) + tilt * f, side); up = V(0, 0, 1)
                if inside: n = -n
                A.append(p); B_.append((n + up * lean).normalized()); C.append(s.trim.uv('timber' if wale else kind, seed, (p.y + H.L / 2) / s.trim.U + seed * .173, .03 + .94 * min(1, max(0, (z - lo) / max(.01, hi - lo)))))
            P.append(A); N.append(B_); U.append(C)
        mb.grid(P, N, U)
        if wale:
            for i in (0, -1): mb.face([P[i][q] for q in range(len(rows))], (0, -1 if i == 0 else 1, 0), [s.trim.uv('end', 0, .1 + q * .01, .5) for q in range(len(rows))])

    def cuts(s, side, j):
        """What is let into strake j on this side: [(t from, t to, 'port', k) or (.., 'wound', wound)]."""
        out = []; H = s.H
        if s.sill <= j < s.NS:
            for k, (sd, y) in enumerate(s.hd['mounts']):
                if sd == side: out.append((round(H.t_of(y - s.hd['port']), 6), round(H.t_of(y + s.hd['port']), 6), 'port', k))
        for w in s.hd['wounds']:
            if w[1] == side and w[2] <= j <= w[3]: out.append((round(H.t_of(w[4]), 6), round(H.t_of(w[5]), 6), 'wound', w))
        return sorted(out, key=lambda c: c[0])

    def runs(s, side, j, a, b):
        """The strake from a to b in pieces: [(from, to, mesh builder)]."""
        out, t = [], a
        for (c, d, what, k) in s.cuts(side, j):
            if d <= a or c >= b: continue
            if c > t: out.append((t, c, s.hull))
            out.append((c, d, s.lids[k] if what == 'port' else s.whole[k[0]])); t = d
        return out + [(t, b, s.hull)]

    def zline(s, j):
        """The lower edge of strake j, as a function of t."""
        H, n = s.H, s.NS
        if j <= n: return lambda t: H.W(t) + (H.S(t) - H.W(t)) * j / n
        if j >= 100: return lambda t: H.S(t) + H.frise * (j - 100) / len(s.hd['fore'])          # (the forecastle's strakes are numbered from 100)
        m = len(s.hd['upper']); return lambda t: H.S(t) + H.rise * (j - n) / m

    def side(s, sd):
        H = s.H; n = s.NS; hb = s.hull
        for k in range(6):                                                                    # below the water: broad bands of planking payed with tallow
            zl = lambda t, k=k: H.keel_z(t) + (H.W(t) - H.keel_z(t)) * (k / 6) ** 1.25; zh = lambda t, k=k: H.keel_z(t) + (H.W(t) - H.keel_z(t)) * ((k + 1) / 6) ** 1.25
            s.strake(hb, sd, 40 + k, 0.0, 1.0, zl, zh, 'bottom')
        for j, c in enumerate(s.hd['strakes']):
            for a, b, mb in s.runs(sd, j, 0.0, 1.0): s.strake(mb, sd, j, a, b, s.zline(j), s.zline(j + 1), KIND[c])
        m = len(s.hd['upper'])
        class End:                                                                            # the quarterdeck's side, cut off forward in a hollow curve
            h = H.rise; start = False
            def __init__(q, j): q.j = j
            def z0(q, t): return H.rise * q.j / m
            def __call__(q, u): return H.qend(u)
        for j, c in enumerate(s.hd['upper']):
            for a, b, mb in s.runs(sd, n + j, 0.0, H.te - .012): s.strake(mb, sd, n + j, a, b, s.zline(n + j), s.zline(n + j + 1), KIND[c])
            s.strake(hb, sd, n + j, H.te - .012, H.te + .03, s.zline(n + j), s.zline(n + j + 1), KIND[c], ends=End(j)); s.strake(hb, sd, n + j, H.te - .012, H.te + .03, s.zline(n + j), s.zline(n + j + 1), 'oak', inside=True, ends=End(j))
        # ---- inside: the bulwark's lining, the timbers' heads standing up it, and the waterway along the deck's edge
        fw = min(.985, H.ts + .02)
        for j in range(s.sill - 1, n):
            zl = (lambda t: min(H.main_deck(t), H.S(t) - .1) - .02) if j == s.sill - 1 else s.zline(j)
            for a, b, mb in s.runs(sd, max(j, s.sill), H.te - .004, fw) if j >= s.sill else [(H.te - .004, fw, hb)]: s.strake(mb, sd, j, a, b, zl, s.zline(j + 1), 'oak', inside=True, seed=j * 7 + 11 + sd)
        qa = H.te - .012
        for j in range(3):
            f = lambda t, j=j: H.deck(min(t, H.te - .001)) - .02 + (H.S(t) + H.rise - H.deck(min(t, H.te - .001)) + .02) * j / 3
            for a, b, mb in (s.runs(sd, n + m - 1, .004, qa) if j else [(.004, qa, hb)]): s.strake(mb, sd, j, a, b, f, (lambda t, j=j: H.deck(min(t, H.te - .001)) - .02 + (H.S(t) + H.rise - H.deck(min(t, H.te - .001)) + .02) * (j + 1) / 3), 'oak', inside=True, seed=j * 3 + 2 + sd)
        for lo, hi in [(a, b) for a, b in ((.02, H.te - .015), (H.te + .012, min(.955, H.ts - .004)), (H.ts + .012, .965)) if a < b]:                                # waterways
            ts = s.stations(lo, hi); hb.sweep([V(H.inner(t, H.deck(t)) * sd, H.raw(t, H.deck(t)).y, H.deck(t)) for t in ts], [(.02, -.01), (-.11, -.01), (-.11, .022), (-.085, .035), (.02, .06)], 'timber', side=(sd, 0, 0), seed=2)
        ports = [H.t_of(y + q * (s.hd['port'] + .05)) for (d, y) in s.hd['mounts'] if d == sd for q in (-1, 1)]; hurt = [w for w in s.hd['wounds'] if w[1] == sd and w[3] == n - 1]
        heads = [t for t in [H.te + .025 + .606 / H.L * k for k in range(24) if H.te + .025 + .606 / H.L * k < min(.906, H.ts - .012)] if all(abs(H.y(t) - y) > s.hd['port'] + .17 for d, y in s.hd['mounts'] if d == sd) and not any(H.t_of(w[4]) - .012 < t < H.t_of(w[5]) + .012 for w in hurt)]
        for y, w in [(t, .085) for t in heads] + [(t, .10) for t in ports] + [(H.t_of(w[k]) + (.008 if k == 5 else -.008), .09) for w in hurt for k in (4, 5)]:
            z0, z1 = H.main_deck(y) - .02, H.S(y) - .02; a, na = H.at(y, z0, -TH - .035, sd); b, _ = H.at(y, z1, -TH - .035, sd); hb.beam(a, b, w, .085, 'timber', up=na, seed=int(y * 90))
        for t in [.03 + .5625 / H.L * k for k in range(12) if .03 + .5625 / H.L * k < H.te - .03]: z0, z1 = H.deck(t) - .02, H.S(t) + H.rise - .02; a, na = H.at(t, z0, -TH - .03, sd); b, _ = H.at(t, z1, -TH - .03, sd); hb.beam(a, b, .08, .075, 'timber', up=na, seed=int(t * 90))
        # ---- the rails. The main rail runs from the foot of the quarterdeck to the stem, in pieces round the ports and the wounds
        RAIL = [(-TH - .075, -.012), (.045, -.012), (.062, .012), (.045, .055), (.02, .068), (-TH - .05, .068), (-TH - .075, .045)]
        def rail(mb, a, b): ts = s.stations(a, b); mb.sweep([V(*H.at(t, H.S(t), 0, sd)[0]) for t in ts], [(x * sd, y) for x, y in RAIL], 'timber', side=[V(H.at(t, H.S(t), 0, sd)[1].x, H.at(t, H.S(t), 0, sd)[1].y, 0) for t in ts], seed=1, u0=a * H.L / s.trim.U)
        s.rail = getattr(s, 'rail', {}); s.rail[sd] = rail
        for a, b, mb in s.runs(sd, n - 1, H.t_of(H.yb + H.HANCE) - .004, H.fend(0) + .004 if H.frise else .996): rail(mb, a, b)
        top = lambda t: H.S(t) + H.rise
        def qrail(mb, a, b): ts = s.stations(a, b); mb.sweep([V(*H.at(t, top(t), 0, sd)[0]) for t in ts], [(x * sd, y) for x, y in RAIL], 'timber', side=[V(sd, 0, 0)] * len(ts), seed=2)
        for a, b, mb in s.runs(sd, n + m - 1, -.002, H.te - .012): qrail(mb, a, b)
        s.qrail = getattr(s, 'qrail', {}); s.qrail[sd] = qrail
        path = [V(*H.at(H.te - .012, top(H.te - .012), 0, sd)[0])] + [V(*H.at(H.qend(h), H.S(H.te) + H.rise * h, 0, sd)[0]) for h in (1.0, .985, .95, .88, .78, .66, .52, .38, .25, .14, .06, .01)] + [V(*H.at(H.t_of(H.yb + H.HANCE + .05), H.S(H.te) + .0, 0, sd)[0])]
        hb.sweep(path, [(x * sd, y) for x, y in RAIL], 'timber', side=(sd, 0, 0), seed=2)
        # ---- outside: fenders between the wales, the chainwale and its irons, a cathead and a hawse hole
        if H.frise: s.fore_side(sd, RAIL)
        zW = [j for j, c in enumerate(s.hd['strakes']) if c == 'W']; tc, ta = s.hd.get('cat', (.888, .842))
        for y in s.hd.get('fenders', (-4.6, 3.35)): t = H.t_of(y); a, na = H.at(t, s.zline(zW[0])(t) + .1, .05, sd); b, _ = H.at(t, s.zline(zW[1])(t) + .02, .05, sd); hb.beam(a, b, .13, .07, 'timber', up=na, seed=3)
        t = s.hd.get('hawse', .925); p, na = H.at(t, H.S(t) - .24, 0, sd); hb.ring(p + na * .012, .075, .028, na, 14, 6, m=s.IRON); hb.cyl(p - na * .02, p + na * .014, .07, kind='dark', seg=12)
        t = tc; p, na = H.at(t, H.top(t), 0, sd); a = V(p.x - .55 * sd, p.y - .10, p.z + .125); b = V(p.x + .52 * sd, p.y + .16, p.z + .215); hb.beam(a, b, .15, .15, 'timber', bev=.02, seed=4)
        d = (b - a).normalized(); hb.ring(b - d * .03, .10, .014, d, 10, 5, m=s.IRON); s.cat = getattr(s, 'cat', {}); s.cat[sd] = b
        hb.beam(p + V(.02 * sd, .01, -.40) + na * .02, p + V(.40 * sd, .12, .10), .09, .09, 'timber', seed=1)

    # ------------------------------------------------------------------ decks
    def decks(s):
        H, hb = s.H, s.hull; W = .165
        for t0, t1, seed in [z for z in ((.004, H.te, 3), (H.te, min(.985, H.ts + .012), 0), (H.ts, .988, 5)) if z[0] < z[1]]:
            ts = s.stations(t0, t1); dk = lambda t: H.main_deck(t) + (H.rise if t0 < H.te else H.frise if t0 >= H.ts else 0.0); e = [H.inner(t, dk(t)) + .015 for t in ts]; ys = [H.raw(t, dk(t)).y for t in ts]; ys[-1] = ys[-1] if t0 >= H.te else H.yb + .04; ys[0] = ys[0] if t0 < H.te else H.yf - .04 if t0 >= H.ts else H.yb - .02; half = int(H.B / 2 / W) + 1
            for i in range(-half, half):
                x0, x1 = i * W, (i + 1) * W; pick = (i * 5 + 40 + seed) % 6; du = ((i * 7 + 60) % 11) / 11 + seed * .1; g = .006
                def piece(mb, ka, kb, ya=None, yb=None):
                    for k in range(ka, kb):
                        q, u = [], []
                        for kk, X in ((k, x0), (k, x1), (k + 1, x1), (k + 1, x0)): x = min(e[kk], max(-e[kk], X)); q.append(V(x, ys[kk], dk(ts[kk]))); u.append(s.trim.uv('deck', pick, ys[kk] / s.trim.U + du, (x - x0) / W))
                        mb.face(q, (0, 0, 1), u)
                piece(hb, 0, len(ts) - 1)
        # the edge of the quarterdeck: a nosing on a beam, the bulkhead under it planked upright, a low door into the cuddy, a ladder, a breast rail
        z1, z0 = H.deck(H.te - .001), H.main_deck(H.te); yb = H.yb; w = H.inner(H.te, z1); lx = s.hd.get('ladder', 1.04); ns = round(H.rise / .25) - 1; dh = H.rise - .115; T = 'timber'
        hb.sweep([V(-w - .03, yb + .03, z1), V(w + .03, yb + .03, z1)], [(.05, .012), (.05, -.05), (.02, -.075), (-.06, -.075), (-.06, .012)], T, side=(0, 1, 0), seed=1)
        n = round(2 * w / .1625); pw = 2 * w / n; dx, dw = -w * .36, .36; door = H.rise > .85          # (under a lower deck there is no room for a door)
        for i in range(n):
            x = -w + (i + .5) * pw
            if door and abs(x - dx) < dw + .02: continue
            hb.box((x, yb + .015, (z0 + z1) / 2 - .03), (pw - .004, .05, z1 - z0 - .05), 'oak', bev=.007, seed=i * 5 + 1)
        if door: s.door(hb, dx, dw, dh, yb, z0)
        for i in range(ns if H.rise >= .6 else 0): hb.box((lx, yb + .02 + (ns - i) * .17, z0 + H.rise / (ns + 1) * (i + 1) - .01), (.56, .17, .035), 'light', seed=i, bev=.008)
        for q in ((-1, 1) if H.rise >= .6 else ()): hb.beam((lx + q * .29, yb + .19 + .17 * ns, z0 + .01), (lx + q * .29, yb + .05, z0 + H.rise - .02), .045, .15, T, up=(0, 1, 0), seed=q + 2)
        ly = yb + .0; posts = [-w + .04, -w * .42, .12, lx - .40]
        if w > 2: posts = [-w + .04, -w * .62, -w * .22, .22 * w, lx - .40]
        if H.rise < .6:                                                                      # (hardly more than a step: no rail to it, and a broad box to step on)
            hb.box((0, yb + .20, z0 + H.rise / 4), (1.0, .28, H.rise / 2), 'light', bev=.012); return s.fore_step() if H.frise else None
        for x in posts: hb.box((x, ly, z1 + .33), (.08, .08, .70), T, seed=int(x * 9)); hb.lathe([(.03, 0), (.052, .03), (.045, .065), (0, .085)], (x, ly, z1 + .74), seg=10, kind='timber')
        hb.box((( posts[0] + posts[-1]) / 2, ly, z1 + .70), (posts[-1] - posts[0] + .16, .10, .07), T, bev=.02); hb.box(((posts[0] + posts[-1]) / 2, ly, z1 + .10), (posts[-1] - posts[0], .055, .05), T)
        for a, b in zip(posts, posts[1:]):
            k = max(1, int((b - a) / .19))
            for i in range(1, k): x = a + (b - a) * i / k; hb.lathe([(.022, 0), (.024, .06), (.034, .10), (.020, .20), (.033, .33), (.020, .45), (.026, .50), (.022, .55)], (x, ly, z1 + .125), seg=8, kind='light')

        if H.frise: s.fore_step()

    def door(s, hb, dx, dw, dh, yb, z0):
        T = 'timber'
        for q in (-1, 1): hb.box((dx + q * (dw + .03), yb + .03, z0 + dh / 2 + .01), (.09, .09, dh + .035), T, seed=q + 3)
        hb.box((dx, yb + .03, z0 + dh), (dw * 2 + .15, .09, .09), T); hb.box((dx, yb + .035, z0 + .02), (dw * 2, .10, .05), T)
        for i in range(4): hb.box((dx - dw + (i + .5) * dw / 2, yb + .012, z0 + dh / 2), (dw / 2 - .004, .035, dh - .085), 'light', bev=.006, seed=i)
        for z in (.18, dh - .185): hb.box((dx - .06, yb + .034, z0 + z), (dw * 1.5, .012, .045), m=s.IRON, bev=.003)
        hb.ring((dx + dw - .12, yb + .045, z0 + .45), .035, .007, (0, 1, 0), 10, 5, m=s.IRON)

    # ------------------------------------------------------------------ the forecastle: its sides on the main sheer, hollowed down to the waist; the step up to its deck
    def fore_side(s, sd, RAIL):
        H, hb = s.H, s.hull; lay = s.hd['fore']; m = len(lay); a0 = H.ts + .008; top = lambda t: H.S(t) + H.frise
        class Start:
            h = H.frise; start = True
            def __init__(q, j): q.j = j
            def z0(q, t): return H.frise * q.j / m
            def __call__(q, u): return H.fend(u)
        for j, c in enumerate(lay):
            for a, b, mb in s.runs(sd, 100 + j, a0, 1.0): s.strake(mb, sd, 100 + j, a, b, s.zline(100 + j), s.zline(101 + j), KIND[c])
            for k in (0, 1): s.strake(hb, sd, 100 + j, H.ts - .03, a0, s.zline(100 + j), s.zline(101 + j), KIND[c] if k == 0 else 'oak', inside=k == 1, ends=Start(j))
        dk = lambda t: H.main_deck(t) + H.frise - .02
        for j in range(3): s.strake(hb, sd, j, a0, .988, (lambda t, j=j: dk(t) + (top(t) - dk(t)) * j / 3), (lambda t, j=j: dk(t) + (top(t) - dk(t)) * (j + 1) / 3), 'oak', inside=True, seed=j * 3 + 4 + sd)
        for t in [H.ts + .022 + .5 / H.L * k for k in range(8) if H.ts + .022 + .5 / H.L * k < .965]: a, na = H.at(t, dk(t), -TH - .03, sd); b, _ = H.at(t, top(t) - .02, -TH - .03, sd); hb.beam(a, b, .08, .075, 'timber', up=na, seed=int(t * 90))
        ts = s.stations(a0, .996); hb.sweep([V(*H.at(t, top(t), 0, sd)[0]) for t in ts], [(x * sd, y) for x, y in RAIL], 'timber', side=[V(H.at(t, top(t), 0, sd)[1].x, H.at(t, top(t), 0, sd)[1].y, 0) for t in ts], seed=2)
        path = [V(*H.at(H.fend(0) - .004, H.S(H.fend(0)), 0, sd)[0])] + [V(*H.at(H.fend(h), H.S(H.fend(h)) + H.frise * h, 0, sd)[0]) for h in (.02, .08, .18, .32, .48, .64, .78, .89, .96, 1.0)] + [V(*H.at(a0, top(a0), 0, sd)[0])]
        hb.sweep(path, [(x * sd, y) for x, y in RAIL], 'timber', side=(sd, 0, 0), seed=2)

    def fore_step(s):
        H, hb = s.H, s.hull; T = 'timber'; z1, z0 = H.main_deck(H.ts) + H.frise, H.main_deck(H.ts); y = H.yf; w = H.inner(H.ts, z1)
        hb.sweep([V(-w - .03, y - .03, z1), V(w + .03, y - .03, z1)], [(-.05, .012), (-.05, -.05), (-.02, -.075), (.06, -.075), (.06, .012)], T, side=(0, 1, 0), seed=1); n = round(2 * w / .168); pw = 2 * w / n
        for i in range(n): x = -w + (i + .5) * pw; hb.box((x, y - .015, (z0 + z1) / 2 - .03), (pw - .004, .05, z1 - z0 - .05), 'oak', bev=.007, seed=i * 5 + 2)
        for i in (range(2) if H.frise > .4 else ()): hb.box((0, y - .16 - (1 - i) * .20, z0 + H.frise * (i + 1) / 3 - .02), (.70, .20, .04), 'light', seed=i, bev=.008)
        if H.frise <= .4: hb.box((0, y - .16, z0 + H.frise / 4), (.80, .26, H.frise / 2), 'light', bev=.012); return
        for q in (-1, 1): hb.plate([(-.50, 0), (0, 0), (0, H.frise * 2 / 3 - .02), (-.24, H.frise * 2 / 3 - .02), (-.27, H.frise / 3), (-.50, H.frise / 3 - .02)], .045, (q * .36, y - .035, z0), (0, 1, 0), (0, 0, 1), T, seed=1)
        # the ship's bell in its little frame on the forecastle's edge
        for q in (-1, 1): hb.box((.95 + q * .17, y + .07, z1 + .36), (.065, .08, .72), T, seed=q + 1)
        hb.box((.95, y + .07, z1 + .74), (.50, .11, .06), T, bev=.015); hb.lathe([(0, .235), (.035, .23), (.055, .19), (.066, .09), (.100, .01), (.104, 0), (.085, .005), (.05, .10), (0, .12)], (.95, y + .07, z1 + .44), seg=14, m=s.GOLD); hb.cyl((.95, y + .07, z1 + .67), (.95, y + .07, z1 + .72), .012, m=s.IRON, seg=6); hb.cyl((.95, y + .07, z1 + .36), (.95, y + .07, z1 + .56), .008, .014, m=s.IRON, seg=6)

    # ------------------------------------------------------------------ sweeps, and the benches they are pulled from
    def oars(s):
        H, pr = s.H, s.props
        for sd, tag in ((1, 'R'), (-1, 'L')):
            for k, y in enumerate(s.hd['oars'][sd]):
                t = H.t_of(y); zd = H.main_deck(t); p, na = H.at(t, H.S(t), -TH / 2 - .01, sd); zt = p.z + .165; xt = abs(p.x); xr = H.inner(t, zd) - .80
                pr.box((p.x, y, p.z + .085), (.11, .34, .055), 'timber', bev=.012, seed=k); [pr.cyl((p.x, y + q * .065, p.z + .10), (p.x, y + q * .065, p.z + .27), .017, .013, kind='light', seg=6) for q in (-1, 1)]          # the thole pins on their block
                pr.box((sd * xr, y + .55, zd + .44), (.86, .30, .05), 'light', bev=.012, seed=k + 1)
                for q in (-.36, .36): pr.plate([(-.13, 0), (.13, 0), (.10, .20), (.13, .415), (-.13, .415), (-.10, .20)], .045, (sd * xr + q, y + .55, zd), (0, 1, 0), (0, 0, 1), 'timber', seed=k)
                pr.box((sd * xr, y - .16, zd + .055), (.80, .10, .09), 'timber', bev=.015, seed=k + 2)                                                    # (a stretcher for his feet)
                reach = 2.8 + .08 * H.B; ang = math.atan2(zt - .1, reach); outl = math.hypot(reach, zt - .1); inl = xt - xr + .12; d = V(math.cos(ang), 0, -math.sin(ang)); om = HB(s.trim)
                om.cyl(d * -(inl - .30), d * (outl - .95), .036, .030, seg=8, m=s.SPAR, tile=2.0); om.cyl(d * -(inl + .04), d * -(inl - .30), .021, .025, seg=8, m=s.SPAR); om.cyl(d * -.16, d * .14, .042, m=s.ROPE, seg=8)
                om.plate([(-.98, -.028), (-.70, -.045), (-.30, -.082), (-.04, -.090), (0, -.070), (0, .070), (-.04, .090), (-.30, .082), (-.70, .045), (-.98, .028)], .032, d * outl, d, (math.sin(ang), 0, math.cos(ang)), 'light', seed=k)
                e = empty('Oar_%s_%d' % (tag, k), (sd * xt, y, zt), s.root); e.rotation_euler = (0, 0, 0 if sd > 0 else math.pi); om.build('OarMesh_%s_%d' % (tag, k), s.M, e); empty('OarGrip_%s_%d' % (tag, k), tuple(d * -(inl - .12)), e); r = empty('Rower_%s_%d' % (tag, k), (sd * xr, y + .55, zd), s.root); r.rotation_euler = (0, 0, math.pi)

    # ------------------------------------------------------------------ ends: transom, stern post, keel and stem
    def ends(s):
        H, hb = s.H, s.hull; n = s.NS; m = len(s.hd['upper']); edges = [s.zline(j)(0) for j in range(n + m + 1)]; zk = H.keel_z(0)
        def pt(z, x, o=0.0): p = H.raw(0, z); return V(x, p.y - o, z)
        nb = V(0, -1, -.1).normalized(); lay = s.hd['strakes'] + s.hd['upper']; zb = [zk + (edges[0] - zk) * k / 5 for k in range(6)]
        for i in range(5): a, b = H.raw(0, zb[i]).x, H.raw(0, zb[i + 1]).x; hb.face([pt(zb[i], -a), pt(zb[i], a), pt(zb[i + 1], b), pt(zb[i + 1], -b)], nb, [s.trim.uv('bottom', i, x / 5 + .3 * i, v) for x, v in ((-a, 0), (a, 0), (b, 1), (-b, 1))])
        for j, c in enumerate(lay):
            z, y = edges[j], edges[j + 1]; a, b = H.raw(0, z).x, H.raw(0, y).x; o = .045 if c == 'W' else 0.0; k = KIND[c] if c != 'W' else 'timber'
            for za, zb_, aa, bb, lean, va, vb in ((z, z + .014, a, a, -.6, 0, .09), (z + .014, y - .014, a, b, 0, .09, .91), (y - .014, y, b, b, .6, .91, 1)):
                hb.face([pt(za, -aa, o - (.012 if lean < 0 else 0)), pt(za, aa, o - (.012 if lean < 0 else 0)), pt(zb_, bb, o - (.012 if lean > 0 else 0)), pt(zb_, -bb, o - (.012 if lean > 0 else 0))], nb + V(0, 0, lean), [s.trim.uv(k, j * 3 + 1, x / 5 + .37 * j, v) for x, v in ((-aa, va), (aa, va), (bb, vb), (-bb, vb))])
            if o:
                for zz, q in ((z, -1), (y, 1)): x = H.raw(0, zz).x; hb.face([pt(zz, -x), pt(zz, x), pt(zz, x, o), pt(zz, -x, o)], (0, 0, q), [s.trim.uv('timber', 1, a_ / 5, v) for a_, v in ((-x, .1), (x, .1), (x, .4), (-x, .4))])
        zt = edges[-1]; zd = H.deck(.004)
        for k in range(3):                                                                    # inside the taffrail
            a, b = zd - .02 + (zt - zd) * k / 3, zd - .02 + (zt - zd) * (k + 1) / 3 + .02 * (k == 2); x, y = H.raw(0, a).x - TH * .5, H.raw(0, b).x - TH * .5; hb.face([pt(a, -x, -TH), pt(a, x, -TH), pt(b, y, -TH), pt(b, -y, -TH)], (0, 1, .1), [s.trim.uv('oak', k * 5 + 2, X / 5 + .2 * k, v) for X, v in ((-x, 0), (x, 0), (y, 1), (-y, 1))])
        for sd in (1, -1):                                                                    # fashion pieces up the corners
            hb.sweep([pt(z, H.raw(0, z).x * sd + .012 * sd, .012) for z in [zk + .1 + (zt - zk - .06) * i / 16 for i in range(17)]], [(-.09, -.045), (.035, -.045), (.05, -.02), (.05, .045), (-.02, .045), (-.09, .02)], 'timber', side=(sd, 0, 0), seed=1)
        x = H.raw(0, zt).x; hb.sweep([pt(zt + .06 + .10 * math.cos(i / 12 * math.pi - math.pi / 2), -x - .02 + (2 * x + .04) * i / 12, -.02) for i in range(13)], [(-.085, -.05), (.085, -.05), (.10, -.02), (.085, .03), (-.085, .03), (-.10, -.02)], 'timber', side=(0, 1, 0), seed=1)          # the taffrail, a shallow arch
        for i in range(12):
            f = lambda q: -x + 2 * x * q / 12; g = lambda q: zt + .02 + .10 * math.cos(q / 12 * math.pi - math.pi / 2)
            for o, nn in ((0, nb), (-TH, -nb)): hb.face([pt(zt - .01, f(i), o), pt(zt - .01, f(i + 1), o), pt(g(i + 1), f(i + 1), o), pt(g(i), f(i), o)], nn, [s.trim.uv('oak', 2, a / 5, b) for a, b in ((f(i), .1), (f(i + 1), .1), (f(i + 1), .6), (f(i), .6))])
        z = H.S(0) - .02; y = pt(z, 0).y
        lw = min(.66, H.raw(0, z).x * .5); wide = H.raw(0, z).x > 1.12
        for sx in (-lw, lw):                                                                # two small stern lights with shutters
            hb.box((sx, y - .012, z), (.40, .06, .36), 'timber', (.1, 0, 0), .015, 3); hb.box((sx, y - .040, z), (.28, .02, .24), m=s.GLASS, rot=(.1, 0, 0), bev=0)
            for q in ((-1, 1) if wide else ()): hb.box((sx + q * .315, y - .035, z), (.20, .025, .34), 'light', (.1, 0, 0), .008, q + 1)
            hb.box((sx, y - .053, z), (.022, .02, .25), 'timber', (.1, 0, 0), 0); hb.box((sx, y - .053, z), (.29, .02, .022), 'timber', (.1, 0, 0), 0)
        KP = [(-.075, .03), (.075, .03), (.075, -.13), (.055, -.16), (-.055, -.16), (-.075, -.13)]
        hb.sweep([V(0, -H.L / 2 - .04, H.keel_z(0))] + [V(0, H.y(t), H.keel_z(t)) for t in [i / 40 for i in range(1, 37)]], KP, 'timber', seed=2)
        st = [V(0, H.y(t), H.keel_z(t) - .02) for t in (.89, .91, .93, .95, .965, .98, .99)] + [H.raw(1, .02 + (H.S(1) - .02) * i / 14) + V(0, .02, 0) for i in range(15)] + ([H.raw(1, H.S(1) + H.frise * i / 4) + V(0, .02, 0) for i in range(1, 5)] if H.frise else []); top = st[-1]; st += [top + V(0, .07, .16), top + V(0, .13, .32), top + V(0, .20, .46)]
        hb.sweep(st, [(-.085, -.09), (.085, -.09), (.085, .06), (.045, .13), (-.045, .13), (-.085, .06)], 'timber', seed=1); hb.lathe([(0, 0), (.09, .01), (.11, .07), (.075, .12), (0, .14)], st[-1] + V(0, .012, -.03), (0, .4, 1), 10, kind='timber')
        hb.sweep([V(0, H.raw(1, H.top(1)).y - q, H.top(1) - .10 - q * .10) for q in (0.02, .16, .30, .42)], [(-.24, 0), (.24, 0), (.24, .10), (-.24, .10)], 'timber', seed=4)          # breasthook
        hb.sweep([pt(z, 0, .06) for z in [zk - .10 + (zd - .25 - zk) * i / 8 for i in range(9)]], [(-.08, -.08), (.08, -.08), (.08, .08), (-.08, .08)], 'timber', seed=2)          # sternpost
        # kevels to belay to; bitts forward
        for sd in (1, -1):
            for y in [y for q in s.hd['belay'].values() for y in q]:
                t = H.t_of(y); p, _ = H.at(t, H.top(t) - .13, -TH - .06, sd); hb.box(p, (.06, .07, .09), 'timber', bev=.01); hb.cyl(p + V(-.03 * sd, -.17, .035), p + V(-.03 * sd, .17, .035), .022, kind='light', seg=8)
        yb = s.hd.get('bitts', 5.55); zb = H.deck_y(yb)
        for sx in (-.2, .2): hb.box((sx, yb, zb + .27), (.12, .12, .60), 'timber', bev=.02, seed=2)
        hb.cyl((-.38, yb - .02, zb + .40), (.38, yb - .02, zb + .40), .05, kind='timber', seg=10)

    # ------------------------------------------------------------------ gun ports, and what shot does
    def ports(s):
        H = s.H; hw = s.hd['port']; n = s.NS; cnt = {1: 0, -1: 0}
        for k, (sd, y) in enumerate(s.hd['mounts']):
            t = H.t_of(y); a, b = H.t_of(y - hw), H.t_of(y + hw); mb = s.lids[k]; tag = 'S' if sd > 0 else 'P'; i = cnt[sd]; cnt[sd] += 1; zs = s.zline(s.sill)
            # the sill and the port's cheeks, seen when it is open (the same from outside and in)
            for tt, q in ((a, 1), (b, -1)): P = [H.at(tt, zs(tt), 0, sd)[0], H.at(tt, zs(tt), -TH, sd)[0], H.at(tt, H.S(tt), -TH, sd)[0], H.at(tt, H.S(tt), 0, sd)[0]]; s.hull.face(P, (0, q, 0), [s.trim.uv('end', 0, u, v) for u, v in ((0, 0), (.02, 0), (.02, 1), (0, 1))])
            A, na = H.at(a, zs(a), 0, sd); B, nb = H.at(b, zs(b), 0, sd); s.hull.sweep([A - na * TH / 2 + V(0, -.02, -.01), B - nb * TH / 2 + V(0, .02, -.01)], [(-TH / 2 - .05, -.02), (TH / 2 + .02, -.02), (TH / 2 + .02, .03), (-TH / 2 - .05, .03)], 'timber', side=(1, 0, 0), seed=2)
            for tt, q in ((a - .0075, -1), (b + .0075, 1)): p, _ = H.at(tt, zs(tt) + .06, -TH - .085, sd); s.hull.ring(p, .042, .010, (0, 1, 0), 10, 5, m=s.IRON); s.hull.cyl(p + V(.05 * sd, 0, .035), p + V(-.005 * sd, 0, .035), .018, m=s.IRON, seg=6)
            # the closing piece: an iron socket for a swivel gun in the rail over it, straps inside to hold it
            p, na = H.at(t, H.S(t), -TH / 2 - .015, sd); mb.lathe([(.085, .062), (.085, .085), (.05, .094), (.032, .094), (.032, .070)], p, seg=12, m=s.IRON)
            for q in (-.62, .62): c, nn = H.at(H.t_of(y + q * hw), zs(t) + .155, -TH - .018, sd); mb.box(c, (.014, .05, .33), m=s.IRON, bev=.003, rot=(0, 0, 0))
            m = mb.build('GunPort_%s_%d' % (tag, i), s.M, s.root); back = min(H.inner(H.t_of(y + q), H.main_deck(t) + .5) for q in ((-.40, 0, .40) if s.key in ('barca', 'barinel') else (-.50, 0, .50))) - .085; e = empty('GunMount_%s_%d' % (tag, i), (back * sd, y, H.main_deck(t)), s.root); e.rotation_euler = (0, 0, -math.pi / 2 * sd)                 # (square to the keel, and so far in that a carriage's corners clear the bulwark where it curves)
            r = empty('Rail_%s_%d' % (tag, i), (0, abs(p.x) - back, H.S(t) + .09 - H.main_deck(t)), e)

    def wounds(s):
        H, rg = s.H, s.rng; n = s.NS; m = len(s.hd['upper']); lay = s.hd['strakes'] + s.hd['upper']
        def spike(mb, p, d, l, r, kind='raw'):
            d = d.normalized(); x = d.orthogonal().normalized(); y = d.cross(x); q = [p + x * r, p + y * r * .5, p - x * r, p - y * r * .5]
            for i in range(4): a, b = q[i], q[(i + 1) % 4]; mb.face([a, b, p + d * l], (a + b) / 2 - p, [s.trim.uv(kind, 0, u, v) for u, v in ((0, .2), (0, .8), (l / 5, .5))])
        for (lv, sd, j0, j1, ya, yb) in s.hd['wounds']:
            mb = s.broken[lv]; ta, tb = H.t_of(ya), H.t_of(yb); upper = j1 == n - 1 or j1 == n + m - 1; q0 = n <= j0 < 100; mid = (ta + tb) / 2; h0, h1 = s.zline(j0), s.zline(j1 + 1)
            if not upper:                                                                     # a dark hole with her ribs across it, and its edges
                P = [[H.at(ta + (tb - ta) * i / 4, h0(mid) + (h1(mid) - h0(mid)) * k / 3, -.085, sd)[0] for k in range(4)] for i in range(5)]; mb.grid(P, [[H.at(mid, h0(mid), 0, sd)[1]] * 4] * 5, [[s.trim.uv('dark', 0, i * .1, k / 3) for k in range(4)] for i in range(5)])
                for f in (.30, .74): t = ta + (tb - ta) * f; a, na = H.at(t, h0(t) - .02, -.050, sd); b, _ = H.at(t, h1(t) + .02, -.050, sd); mb.beam(a, b, .11, .06, 'char' if f > .5 else 'timber', up=na, seed=2)
                for tt, q in ((ta, 1), (tb, -1)): mb.face([H.at(tt, h0(tt), 0, sd)[0], H.at(tt, h1(tt), 0, sd)[0], H.at(tt, h1(tt), -.085, sd)[0], H.at(tt, h0(tt), -.085, sd)[0]], (0, q, 0), [s.trim.uv('raw', 0, a, b) for a, b in ((0, 0), (0, 1), (.03, 1), (.03, 0))])
                for hh, q in ((h0, 1), (h1, -1)):
                    for i in range(4): t0, t1 = ta + (tb - ta) * i / 4, ta + (tb - ta) * (i + 1) / 4; mb.face([H.at(t0, hh(t0), 0, sd)[0], H.at(t1, hh(t1), 0, sd)[0], H.at(t1, hh(t1), -.085, sd)[0], H.at(t0, hh(t0), -.085, sd)[0]], (0, 0, q), [s.trim.uv('raw', 0, a, b) for a, b in ((i * .05, .1), (i * .05 + .05, .1), (i * .05 + .05, .7), (i * .05, .7))])
            for inside in ((False, True) if upper else (False,)):
                for j in range(j0, j1 + 1):
                    c = KIND[lay[j]] if not inside else 'oak'; zl, zh = s.zline(j), s.zline(j + 1); ctr = 1 - abs((j + .5 - (j0 + j1 + 1) / 2) / ((j1 - j0 + 1) / 2)) if not upper else (j - j0 + 1) / (j1 - j0 + 1)
                    for end, q in ((ta, 1), (tb, -1)):                                       # what is left of the plank at either end, torn into three tongues
                        keep = (.46 - .30 * ctr) * (tb - ta) * rg.uniform(.75, 1.15); bend = rg.uniform(-.01, .05) * (1 if not inside else -1)
                        full = keep * .55; ko = (.062 if c == 'wale' else 0.0) + (-TH if inside else 0); kq = [H.at(tt, zl(tt) + (zh(tt) - zl(tt)) * vv, ko, sd) for tt, vv in ((end, 0), (end + q * full, 0), (end + q * full, 1), (end, 1))]; sd_ = j * 5 + (0 if sd > 0 else 3); ck = c if c != 'wale' else 'timber'
                        mb.face([a for a, _ in kq], [(-b if inside else b) for _, b in kq], [s.trim.uv(ck, sd_, (a.y + H.L / 2) / s.trim.U + sd_ * .173, vv) for (a, _), vv in zip(kq, (0, 0, 1, 1))])
                        if c == 'wale': [mb.face([kq[a][0], kq[b][0], kq[b][0] - kq[b][1] * .064, kq[a][0] - kq[a][1] * .064], (0, 0, w), [s.trim.uv('timber', 1, x, y) for x, y in ((0, .2), (.03, .2), (.03, .6), (0, .6))]) for a, b, w in ((0, 1, -1), (3, 2, 1))]
                        for v in range(3):
                            l = full + keep * rg.uniform(.05, .75); v0, v1 = v / 3, (v + 1) / 3; ks = 'char' if rg.random() < .08 else c if c != 'wale' else 'timber'; pts = []; o = (.062 if c == 'wale' else 0.0)
                            for tt, vv, f in ((end + q * full * .98, v0, 0), (end + q * l * .93, v0 + .02, 1), (end + q * (l + .010 + .03 * keep), (v0 + v1) / 2 + rg.uniform(-.1, .1), 1.3), (end + q * l * .88, v1 - .02, 1), (end + q * full * .98, v1, 0)): z = zl(tt) + (zh(tt) - zl(tt)) * vv; pts.append(H.at(tt, z, (-TH if inside else o) + bend * f, sd))
                            nn = [(-b if inside else b) for a, b in pts]; uv = [s.trim.uv(ks, j * 5 + (0 if sd > 0 else 3), (a.y + H.L / 2) / s.trim.U + (j * 5 + (0 if sd > 0 else 3)) * .173, vv) for (a, b), vv in zip(pts, (v0, v0, (v0 + v1) / 2, v1, v1))]
                            mb.face([a for a, _ in pts], nn, uv); mb.face([a - b * .022 for a, b in pts], [-x for x in nn], [s.trim.uv('raw', 0, i * .02, .2 + .15 * i) for i in range(5)])          # (and the broken wood behind)
                            [mb.face([pts[i][0], pts[i + 1][0], pts[i + 1][0] - pts[i + 1][1] * .022, pts[i][0] - pts[i][1] * .022], V(0, q * .6, (i - 1.5) * .5), [s.trim.uv('raw', 0, x, y) for x, y in ((0, .3), (.02, .3), (.02, .6), (0, .6))]) for i in range(4)]
                            if rg.random() < .22: spike(mb, pts[2][0] - pts[2][1] * .01, V(pts[2][1].x * rg.uniform(.0, .8), q, rg.uniform(-.3, .4)), rg.uniform(.05, .12), .012)
            if upper:                                                                         # the rail over it: two stumps, and a length of it hanging by its splinters
                f = s.qrail[sd] if q0 else s.rail[sd]; w = tb - ta; f(mb, ta, ta + w * .16); f(mb, tb - w * .22, tb); top = (lambda t: H.S(t) + (H.rise if q0 else 0) + .03)
                for t, q in ((ta + w * .16, 1), (tb - w * .22, -1)):
                    p = H.at(t, top(t), -.05, sd)[0]
                    for i in range(5): spike(mb, p + V(rg.uniform(-.09, .09), 0, rg.uniform(-.03, .03)), V(rg.uniform(-.2, .2), q, rg.uniform(-.25, .25)), rg.uniform(.06, .17), .024)
                a = H.at(tb - w * .25, top(mid) + .0, .03, sd)[0]; b = H.at(ta + w * .42, top(mid) - .36, .20, sd)[0]; mb.beam(a, b, .09, .05, 'timber', seed=1)
                for i in range(3): spike(mb, b + V(0, 0, (i - 1) * .02), (b - a) + V(rg.uniform(-.1, .1), 0, rg.uniform(-.1, .1)), .14, .018)
        for (lv, x, y, wx, wy) in s.hd['deckwounds']:                                        # planks of the deck stove in
            mb = s.broken[lv]; z = H.main_deck(H.t_of(y)) + .004; hole = [(x + wx * math.cos(a) * r, y + wy * math.sin(a) * r) for a, r in [(i / 14 * math.tau, rg.uniform(.75, 1.05)) for i in range(14)]]
            mb.face([V(a, b, z) for a, b in hole], (0, 0, 1), [s.trim.uv('dark', 0, a, .5) for a, b in hole])
            for i in range(16): a = i / 16 * math.tau; p = V(x + wx * math.cos(a), y + wy * math.sin(a), z); spike(mb, p, V(-math.cos(a) * .35, -math.sin(a), rg.uniform(.08, .35)), rg.uniform(.10, .24), .024, 'raw' if i % 3 else 'char')
        for k in (1, 2): s.whole[k].build('Whole_%d' % k, s.M, s.root); s.broken[k].build('Broken_%d' % k, s.M, s.root)

    # ------------------------------------------------------------------ mast, sail, rigging, flags
    def rig(s):
        H = s.H; rg = Rig(s.root, [s.M[s.ROPE], s.M[s.SPAR], s.M[s.DARK], s.M[s.IRON]], 0, 1, 2, 3); fw = HB(s.trim); fly = []
        for i, md in enumerate(s.sp['masts']): fly.append(s.mast(md, rg, fw, i))
        s.flags(fly, fw); fw.build('Rigging', s.M, s.root)

    def mast(s, md, rg, fw, order):
        H, hb = s.H, s.hull; lat = md['kind'] == 'lateen'; t = md['t']; y = H.y(t); foot = H.deck(t); h, r0, rake = md['h'], md['r0'], md['rake']; top = V(0, y + h * math.sin(rake), foot + h * math.cos(rake)); ax = (top - V(0, y, foot)).normalized(); at = lambda d: V(0, y, foot) + ax * d; R = lambda d: r0 * (1 - .36 * (d / h) ** 1.4)
        for i in range(6): a, b = h * i / 6, h * (i + 1) / 6; hb.cyl(at(a) - ax * (.05 if i == 0 else 0), at(b), R(a), R(b), seg=16, m=s.SPAR, caps=i in (0, 5), tile=2.0, turns=2)
        hb.lathe([(r0 * 1.0, .16), (r0 * 1.35, .15), (r0 * 1.62, .06), (r0 * 1.75, .055), (r0 * 1.8, 0)][::-1], (0, y, foot), seg=16, kind='timber')
        for d in ((1.25, 2.5, 3.75, 5.0) if h > 8 else (1.2, 2.4)): [hb.ring(at(d + q * .042), R(d) + .012, .021, ax, 16, 6, m=s.ROPE) for q in (-1, 0, 1)]
        for q in ((-1, 1) if not md.get('top') else ()): hb.beam(at(h - 1.15) + V(q * (R(h) + .045), 0, 0), at(h - .28) + V(q * (R(h) + .03), 0, 0), .08, .20, 'timber', up=(1, 0, 0), seed=q + 1, bev=.02)
        if not md.get('top'): hb.box(at(h - .30), (.62, .20, .09), 'timber', rot=(rake, 0, 0), bev=.02); hb.box(at(h - .30), (.20, .56, .08), 'timber', rot=(rake, 0, 0), bev=.02); hb.lathe([(R(h) * .95, 0), (R(h) * 1.5, .03), (R(h) * 1.5, .10), (.05, .16), (0, .17)], at(h - .02), ax, 12, kind='timber')
        rg.line((0, y, foot), top, r0 + .06, 'mast'); nm = md['name']; ch = {}; bot = {1: [], -1: []}; ys = [y - .15 - md.get('gap', .6) * k for k in range(md.get('sh', 3))]; j = s.NS + 2 if y < H.yb else s.NS - 2; low = [k for k, c in enumerate(s.hd['strakes']) if c == 'W'][1 if y < H.yb else 0]
        for sd in (1, -1):
            pts = []
            for yy in [ys[-1] - .32] + ys[::-1] + [ys[0] + .32]: tt = H.t_of(yy); pts.append(H.at(tt, s.zline(j)(tt) - .03, .03, sd))
            zc = sum(p.z for p, _ in pts) / len(pts); s.hull.sweep([V(p.x, p.y, zc) for p, _ in pts], [(-.03, 0), (.30 * sd, .0), (.33 * sd, .02), (.33 * sd, .05), (.30 * sd, .07), (-.03, .07)] if sd > 0 else [(.03, 0), (-.30, 0), (-.33, .02), (-.33, .05), (-.30, .07), (.03, .07)], 'timber', side=(1, 0, 0), seed=3)          # the chainwale
            for k, yy in enumerate(ys):
                tt = H.t_of(yy); p, na = H.at(tt, zc, 0, sd); e = V(p.x + .30 * sd, yy, zc + .075); bot[sd].append(e + V(0, 0, .05)); lo, nl = H.at(tt, s.zline(low)(tt) + .06, .075, sd); s.hull.beam(e + V(.035 * sd, 0, .06), lo, .035, .014, m=s.IRON, up=(sd, 0, 0), bev=.003); s.hull.lathe([(0, 0), (.028, .004), (.018, .02), (0, .022)], lo, nl, 8, m=s.IRON)
                hb.ring(e + V(0, 0, .02), .045, .011, (0, 1, 0), 10, 5, m=s.IRON)
            for yy in (ys[-1] - .2, (ys[0] + ys[-1]) / 2, ys[0] + .2): tt = H.t_of(yy); p, na = H.at(tt, zc - .24, .02, sd); s.hull.beam(p, V(H.at(tt, zc, 0, sd)[0].x + .25 * sd, yy, zc + .01), .07, .07, 'timber', seed=2)
        rg.shrouds(nm, top, bot)
        if lat: return s.lateen(md, rg, top, foot, y)
        nxt = min([m for m in s.sp['masts'] if m['kind'] == 'square' and m['t'] > t], key=lambda m: m['t'], default=None); st = H.raw(1, H.top(1)) + V(0, .20, .30) if nxt is None else V(0, H.y(nxt['t']) - nxt['r0'] - .02, H.deck(nxt['t']) + 1.75)          # (her stay: to the stem, or the foot of the mast ahead)
        if nxt: fw.ring((0, H.y(nxt['t']) + .05, H.deck(nxt['t']) + 1.75), nxt['r0'] + .02, .025, (0, 0, 1), 14, 6, m=s.ROPE)
        fw.tube([top - V(0, 0, .6), st], .034, 7, m=s.ROPE); fw.ring(st, .12, .03, (0, 1, .35), 12, 6, m=s.ROPE); fw.lathe([(0, -.15), (.075, -.09), (.09, 0), (.075, .09), (0, .15)], st + (top - st).normalized() * .55, (top - st), 8, m=s.DARK); rg.line(top - V(0, 0, .6), st, .065, 'stay')
        # the pin rail at the mast's foot
        yr = y - .56; T = 'timber'
        for q in (-.52, .52): hb.box((q, yr, foot + .34), (.09, .09, .72), T, seed=1); hb.lathe([(.035, 0), (.055, .03), (.045, .07), (0, .09)], (q, yr, foot + .70), seg=8, kind='timber')
        hb.box((0, yr, foot + .52), (1.26, .13, .075), T, bev=.015)
        for i in range(5): x = -.36 + i * .18; hb.lathe([(.012, -.13), (.016, .02), (.026, .04), (.030, .10), (.022, .16), (0, .175)], (x, yr, foot + .56), seg=8, kind='light'); (hb.tube([(x + .05 * math.cos(a), yr - .035 - .02 * math.sin(a * 2), foot + .30 + .20 * math.sin(a)) for a in [k / 12 * math.tau for k in range(12)]], .014, 5, m=s.ROPE, closed=True) if i % 2 == 0 else None)
        zy = foot + h * .82; yp = y + (zy - foot) * math.tan(rake) + r0 + .12; reach = md['course'] / 2 * math.sin(.55); rt = lambda yy, sd, up, inn: H.at(H.t_of(yy), H.top(H.t_of(yy)) + up, inn, sd)[0]
        req = max(H.deck(min(.999, max(.001, H.t_of(yp + q)))) for q in (-reach - .3, 0, reach + .9)) + 2.0; drop = min(md['drop'], zy - .12 - req); be = s.hd['belay'][nm]
        cy_, _ = rg.square(nm, (0, yp, zy), md['course'], drop, True, top, {q: rt(be[0], q, .075, -.05) for q in (-1, 1)}, {q: rt(be[1], q, .075, -.05) for q in (-1, 1)}, s.square_cloth(), .55)
        if md.get('top'): top = s.top(md, rg, y, foot, cy_, be)
        fw.cyl(top + V(0, 0, .1), top + V(0, 0, 1.4), .028, seg=8, m=s.SPAR); fw.lathe([(0, 0), (.05, .02), (.055, .06), (0, .11)], top + V(0, 0, 1.38), seg=8, m=s.GOLD)
        return top, s.root, top + V(0, 0, 1.0)

    def top(s, md, rg, y, foot, course, be):
        """The fighting top, the topmast fidded through it, and a topsail sheeted to the course's yard. Returns the topmast's head."""
        H, hb = s.H, s.hull; h, rake, r0 = md['h'], md['rake'], md['r0']; zt = foot + h * .93; ty = y + h * .93 * math.sin(rake); r = .72 + .025 * h; tm = md['topmast']; hd_ = V(0, ty, zt + tm)
        for q in (-1, 1): hb.box((q * .22, ty, zt - .13), (.11, r * 1.7, .12), 'timber', bev=.015); hb.box((0, ty + q * .22, zt - .06), (r * 1.7, .11, .10), 'timber', bev=.015)
        k = 9
        for i in range(k): x0, x1 = -r + 2 * r * i / k, -r + 2 * r * (i + 1) / k; w = math.sqrt(max(0, r * r - max(abs(x0), abs(x1)) ** 2 * .98)) if i not in (0, k - 1) else r * .42; hb.box(((x0 + x1) / 2, ty, zt + .02), ((x1 - x0) - .008, max(.3, 2 * w), .045), 'deck', bev=.006, seed=i)
        hb.lathe([(r * .98, 0), (r * 1.12, .62)], (0, ty, zt + .01), seg=22, kind='oak', seed=2); hb.lathe([(r * 1.06, .62), (r * .93, .03)], (0, ty, zt + .01), seg=22, kind='oak', seed=3)
        for z, a in ((.03, 1.0), (.62, 1.12)): hb.lathe([(r * a - .05, -.03), (r * a + .035, -.03), (r * a + .045, .0), (r * a + .035, .035), (r * a - .05, .035)], (0, ty, zt + z), seg=22, kind='timber', hard=.5)
        hb.cyl((0, ty, zt - .55), tuple(hd_), r0 * .60, r0 * .36, seg=12, m=s.SPAR, tile=2.0, turns=2); [hb.ring((0, ty, zt + z), r0 * .72, .02, (0, 0, 1), 14, 5, m=s.ROPE) for z in (.75, .80, -.40, -.35)]; hb.lathe([(r0 * .5, 0), (r0 * .75, .03), (r0 * .75, .10), (0, .17)], hd_ - V(0, 0, .04), seg=10, kind='timber')
        rg.line((0, ty, zt - .5), hd_, r0 * .6 + .06, 'mast'); rg.line((-r, ty, zt + .3), (r, ty, zt + .3), .34, 'top'); rg.line((0, ty - r, zt + .3), (0, ty + r, zt + .3), .34, 'top')
        z2 = zt + tm * .84; yp = ty + r0 * .5 + .16; rt = lambda yy, sd: H.at(H.t_of(yy), H.top(H.t_of(yy)) + .075, -.05, sd)[0]
        if not hasattr(s, '_plain'): s._plain = sail_tex('sail_%s_top' % s.key, cross='none')
        rg.square(md['name'] + 'Top', (0, yp, z2), md['topsail'], tm * .84 - .98, False, hd_, {q: rt(be[2], q) for q in (-1, 1)}, {q: V(q * (md['course'] / 2 - .2), 0, .05) for q in (-1, 1)}, s._plain, .55, sheet_parent=course); return hd_

    def square_cloth(s):
        if not hasattr(s, '_cloth'): s._cloth = sail_tex('sail_' + s.key, cross=s.sp.get('sail_cross', 'christ'))
        return s._cloth

    def lateen(s, md, rg, top, foot, y):
        """A lateen yard and sail. It hangs so that nothing fouls as it swings: the clew a man's height over whatever deck it passes, the tack made fast at the break of the deck."""
        H = s.H; nm, h, rake, r0, Ly = md['name'], md['h'], md['rake'], md['r0'], md['yard']; ang = md.get('ang', .95); at = V(0, y + h * .8 * math.sin(rake), foot + h * .8 * math.cos(rake)); ca = math.cos(ang); others = [H.y(m['t']) for m in s.sp['masts'] if m is not md]
        ahead = min([q - y for q in others if q > y], default=None); behind = min([y - q for q in others if q < y], default=None); ra = behind - 1.4 if behind is not None else at.y + H.L / 2 + .8; rf = ahead - 1.4 if ahead is not None else H.raw(1, H.top(1)).y + .8 - at.y
        yf, ya = min(Ly * .45, rf / ca), min(Ly * .55, ra / ca); off = r0 + .1 + .002 * (yf + ya) + .06; Rm = Matrix.Rotation(-ang, 3, 'X'); O = V(off, 0, 0); Tp = at + O + Rm @ V(0, yf - .25, -.12)
        tack = V(0, H.yb + .02, H.deck(H.te - .001) + .76) if y < H.yb else None; cy = at.y - min(Ly * .3, ra - .4); cz = H.deck_y(cy) + 2.0
        for k in range(1, 21):
            f = k / 20; q = abs(Tp.y + (cy - Tp.y) * f - at.y) + .5; need = max(H.deck_y(min(H.L / 2 - .1, max(-H.L / 2 + .1, at.y - q + 2 * q * i / 24))) for i in range(25)) + 2.0; cz = max(cz, (need - Tp.z * (1 - f)) / f)
        if tack is None:                             # the foremost: to the stem head; one abaft another: to a ring in the deck
            if ahead is None: tack = H.raw(1, H.top(1)) + V(0, .16, .30)
            else: ty = md.get('tack') or min(at.y + min(Ly * .3, ahead - 1.0), H.y(max(m['t'] for m in s.sp['masts'])) - .9); tack = V(0, ty, H.deck_y(ty) + .07); s.hull.ring(tack - V(0, 0, .02), .045, .011, (1, 0, 0), 10, 5, m=s.IRON)
        rt = lambda yy, sd, up: H.at(max(.02, H.t_of(yy)), H.top(max(.02, H.t_of(yy))) + up, -.05, sd)[0]; q = md.get('sheet', min(cy - 1.5, at.y - 1.0))
        yo, so = rg.lateen(nm, at, top, ang, yf, ya, r0, tack, V(0, cy, cz), [rt(q, sd, .075) for sd in (-1, 1)], [rt(-H.L / 2 + .45, sd, .075) for sd in (-1, 1)], lambda c: lateen_tex('sail_%s_%s' % (s.key, nm.lower()), c, cross=s.sp.get('sail_cross', 'christ')))
        pk = V(.1, -ya + .35, .2); st = HB(s.trim); st.cyl(pk, pk + V(0, 0, 1.4), .022, seg=6, m=s.SPAR); st.build('FlagStaff_' + nm, s.M, yo); return at + O + Rm @ (pk + V(0, 0, 1.4)), yo, pk + V(0, 0, 1.0)

    def flags(s, fly, fw):
        H = s.H; f, p = material('Flag', img=BS.flag_tex(), rough=1), material('Pennant', img=BS.pennant_tex(), rough=1); sc = .6 + .03 * H.L
        def plane(nm, w, h, mat, parent, taper=0.0, seg=12, z0=0.0):
            mb = HB()
            for i in range(seg): a, b = i / seg, (i + 1) / seg; ha, hb_ = h * (1 - taper * a) / 2, h * (1 - taper * b) / 2; mb.face([(w * a, 0, z0 - ha), (w * b, 0, z0 - hb_), (w * b, 0, z0 + hb_), (w * a, 0, z0 + ha)], (0, -1, 0), [(a, 0), (b, 0), (b, 1), (a, 1)])
            mb.build(nm, [mat], parent)
        fly.sort(key=lambda q: -q[0].z)
        for i, (_, par, loc) in enumerate(fly[1:], 1): plane('Pennant%d' % i, 2.6 * sc, .22 * sc, p, empty('FlagPole%d' % i, tuple(loc), par), .85, 16)
        e = empty('FlagPole', tuple(fly[0][2]), fly[0][1]); plane('Flag', 1.6 * sc, sc, f, e); plane('Pennant', 4 * sc, .25 * sc, p, e, .85, 24, -.8 * sc)
        zt = H.S(0) + H.rise; ye = H.raw(0, zt).y - .13; fw.cyl((.34, ye + .03, zt - .32), (.34, ye - .22, zt + 2.2), .03, .022, seg=8, m=s.SPAR); fw.lathe([(0, 0), (.04, .015), (.045, .05), (0, .09)], (.34, ye - .222, zt + 2.19), seg=8, m=s.GOLD); [fw.box((.34, ye + .05 - q * .08, zt - .22 + q * .16), (.12, .13, .04), m=s.IRON, bev=.004) for q in (0, 1)]
        plane('Ensign', .8 + .035 * H.L, .5 + .022 * H.L, f, empty('EnsignPole', (.34, ye - .19, zt + 1.8), s.root), seg=10)

    # ------------------------------------------------------------------ what lies about on deck; anchors; rudder; markers
    def hatch(s, pr, y, wx, wy):
        z = s.H.deck_y(y); T = 'timber'
        for q in (-1, 1): pr.box((q * wx / 2, y, z + .07), (.09, wy + .09, .18), T, seed=q + 1, bev=.018); pr.box((0, y + q * wy / 2, z + .07), (wx - .09, .09, .18), T, seed=q + 2, bev=.018)
        pr.box((0, y, z + .06), (wx - .08, wy - .08, .02), 'dark', bev=0)
        for i in range(6): f = (i + .5) / 6 - .5; pr.box((f * (wx - .09), y, z + .135), (.055, wy - .09, .035), 'light', bev=0, seed=i); pr.box((0, y + f * (wy - .09), z + .142), (wx - .09, .055, .035), 'light', bev=0, seed=i + 1)

    def gear(s):
        H, pr = s.H, s.props; hd = s.hd; dz = H.deck_y; T = 'timber'
        if 'hatch' in hd: s.hatch(pr, *hd['hatch'])
        if 'binnacle' in hd:                                                                # the compass in its box, a lamp beside it
            x, y = hd['binnacle']; z = dz(y); pr.box((x, y, z + .42), (.44, .40, .80), 'light', bev=.02); pr.box((x, y, z + .84), (.52, .48, .06), T, bev=.02); pr.lathe([(.15, 0), (.17, .03), (.16, .06), (0, .06)], (x, y, z + .87), seg=16, m=s.GOLD); pr.box((x, y - .205, z + .55), (.26, .015, .26), m=s.GLASS, bev=0)
        for (x, y) in hd.get('baskets', []):                                                 # nets in their baskets
            z = dz(y); pr.lathe([(.24, 0), (.31, .30), (.33, .31), (.31, .33), (.28, .28), (0, .25)], (x, y, z), seg=14, m=s.ROPE, hard=.9); [pr.ring((x, y, z + q), .245 + .22 * q, .012, (0, 0, 1), 16, 5, m=s.ROPE) for q in (.06, .14, .22)]; pr.lathe([(.27, .27), (.22, .36), (.10, .42), (0, .43)], (x, y, z), seg=10, m=s.CANVAS, hard=2)
        for (x, y) in hd['barrels']:
            z = dz(y); prof = [(.225, 0), (.262, .16), (.283, .34), (.283, .42), (.262, .60), (.225, .76)]; pr.lathe(prof, (x, y, z), seg=16, kind='light', seed=int(y * 7), hard=1.5); pr.lathe([(.225, .76), (.205, .76), (.20, .735), (0, .735)], (x, y, z), seg=16, kind='light')
            for a, r in ((.05, .236), (.20, .270), (.56, .270), (.71, .236)): pr.lathe([(r, -.022), (r + .009, -.02), (r + .009, .02), (r, .022)], (x, y, z + a), seg=16, m=s.IRON)
        if 'sacks' in hd: x, y = hd['sacks']; z = dz(y)
        for i, (dx, dy, hz, a) in enumerate(((0, 0, 0, .3), (-.10, -.44, 0, 1.2), (-.02, -.20, .24, .8)) if 'sacks' in hd else ()): pr.lathe([(0, 0), (.20, .01), (.27, .08), (.28, .16), (.22, .25), (.10, .30), (0, .305)], (x + dx, y + dy, z + hz), seg=12, m=s.CANVAS, hard=2); pr.lathe([(.04, .27), (.035, .33), (.075, .39), (0, .38)], (x + dx + .06, y + dy, z + hz), seg=8, m=s.CANVAS)
        for (x, y) in hd['coils']:
            z = dz(y)
            for k, r in enumerate((.25, .25, .21)): pr.ring((x, y, z + .03 + k * .05), r, .03, (0, 0, 1), 18, 6, m=s.ROPE)
            for r in (.19, .13): pr.ring((x, y, z + .028), r, .028, (0, 0, 1), 16, 6, m=s.ROPE)
        if 'hearth' in hd:                                                                  # a firebox lined with brick and sand, a pot over it
            x, y = hd['hearth']; z = dz(y)
            for q in (-1, 1): pr.box((x + q * .36, y, z + .23), (.06, .74, .40), T, seed=q + 1); pr.box((x, y + q * .34, z + .23), (.66, .06, .40), T, seed=q + 2)
            pr.box((x, y, z + .34), (.66, .62, .10), 'char', bev=0); [pr.cyl((x - .22 + i * .15, y - .20, z + .40), (x - .16 + i * .11, y + .20, z + .43), .035, kind='char', seg=6) for i in range(4)]
            for q in (-1, 1): pr.cyl((x + q * .30, y, z + .38), (x + q * .30, y, z + .98), .014, m=s.IRON, seg=6)
            pr.cyl((x - .33, y, z + .96), (x + .33, y, z + .96), .014, m=s.IRON, seg=6); pr.lathe([(0, 0), (.10, .01), (.155, .08), (.16, .16), (.14, .23), (.16, .25), (.13, .25), (.12, .20), (0, .19)], (x, y, z + .56), seg=12, m=s.IRON); pr.tube([(x - .14, y, z + .80), (x - .08, y, z + .92), (x + .08, y, z + .92), (x + .14, y, z + .80)], .008, 5, m=s.IRON)
        for sd in (1, -1):                                                                    # an anchor under each cathead, flat against the bow, clear of the planking
            c = s.cat[sd]; tc, t = hd.get('cat', (.888, .842)); a, na = H.at(t, H.top(tc) - (.27 if not H.frise else .62), .13, sd); al = V(-.18 * sd * 0, -1, -.16).normalized(); al = (al - na * al.dot(na)).normalized(); top = c + V(0, -.02, -.30); shank = (a - top); L = 1.12 * (H.L / 12.5) ** .5; d = shank.normalized(); foot = top + d * L; sidew = V(0, 0, 1); sidew = (sidew - d * sidew.dot(d)).normalized(); out = d.cross(sidew)
            pr.cyl(top, foot, .030, .038, seg=8, m=s.IRON); pr.ring(top - d * .07, .075, .014, out, 12, 6, m=s.IRON)
            for q in (-1, 1):
                pr.tube([foot, foot + sidew * q * .16 - d * .025, foot + sidew * q * .30 - d * .12, foot + sidew * q * .38 - d * .26], [.038, .034, .028, .016], 8, m=s.IRON); f = foot + sidew * q * .335 - d * .185
                pr.plate([(-.10, -.055), (.10, 0), (-.10, .055)], .014, f - sidew * q * .02, along=(sidew * q * .45 - d).normalized(), up=out, m=s.IRON)
            pr.beam(top + d * .08 - out * .48, top + d * .08 + out * .48, .07, .09, T, up=d, bev=.015); pr.tube([c + V(0, 0, -.05), top - d * .14], .016, 6, m=s.ROPE); p = H.at(t + .01, H.top(t) - .02, .05, sd)[0]; pr.tube([foot - d * .18, (foot + p) / 2 + na * .06, p], .014, 6, m=s.ROPE)
        # ---- steering
        TL = s.sp['tiller']; kz = H.keel_z(0); st = H.deck(.01) + 1.25; rud = HB(s.trim); w = .8 + .03 * H.L; O = [(.05, kz + .06), (-w, kz + .06), (-w * .97, -.35), (-w * .72, .42), (-w * .40, H.MD), (-.12, H.MD + .42), (.05, H.MD + .42)]
        rud.plate(O, .13, (0, 0, 0), (0, 1, 0), (0, 0, 1), 'tar', seed=1)
        for q in (-1, 1):
            for i in range(1, 5): yy = -w * i / 5; rud.box((q * .067, yy, (kz + .30) / 2 - .05), (.006, .012, 1.0), 'dark', bev=0)                       # (the planks it is made of)
            for z in (kz * .72, -.12, H.MD * .62): l = .62 if z < 0 else .42; rud.box((q * .072, -l / 2 + .04, z), (.016, l, .075), m=s.IRON, bev=.004)
        rud.cyl((0, 0, H.MD + .25), (0, 0, st), .10, .095, 'timber', 12); rud.box((0, 0, st - .06), (.25, .25, .22), T, bev=.03)
        for q in (0, .17): rud.box((0, 0, st - .14 + q), (.265, .265, .03), m=s.IRON, bev=.005)
        ro = rud.build('Rudder', s.M, s.root); ro.location = (0, -H.L / 2 - .12, 0); ro.rotation_euler = (.1, 0, 0); til = HB(s.trim); a = .06; d = V(0, math.cos(a), -math.sin(a))
        til.box((0, .10, 0), (.13, .30, .13), T, bev=.02); til.lathe([(.062, .12), (.060, TL * .3), (.050, TL * .7), (.040, TL - .32), (.044, TL - .30), (.033, TL - .27), (.036, TL - .10), (.044, TL - .05), (.030, TL), (0, TL + .01)], (0, 0, 0), d, 10, kind='light', hard=1.5)
        to = til.build('Tiller', s.M, ro); to.location = (0, 0, st - .12); to.rotation_euler = (-.1, 0, 0); empty('TillerGrip', (0, TL - .05, -.17), to); empty('HelmStand', (.45, -H.L / 2 - .12 + TL * .95, H.deck(.01)), s.root)

    def markers(s):
        H = s.H; dp = empty('DeckProfile', (0, 0, 0), s.root)
        for k in range(int(H.L / .25) + 1): t = min(.995, max(.005, k * .25 / H.L)); empty('Deck_%03d' % k, (0, H.y(t), H.deck_y(H.y(t))), dp)
        for k, (job, x, y, yaw, *to) in enumerate(s.hd['crew']):
            if to: [empty('Crew_%s_%d_%s' % (job, k, q), (a, b, H.deck_y(b)), s.root) for q, a, b in (('A', x, y), ('B', *to))]; continue
            e = empty('Crew_%s_%d' % (job, k), (x, y, H.deck_y(y)), s.root); e.rotation_euler = (0, 0, math.radians(yaw))

    def build(s):
        for sd in (1, -1): s.side(sd)
        s.decks(); s.ends(); s.ports(); s.wounds(); s.rig(); s.gear(); (s.oars() if s.hd.get('oars') else None); s.hull.build('Hull', s.M, s.root); s.props.build('Props', s.M, s.root); s.markers(); print(s.key, 'triangles: hull', s.hull.tris(), 'props', s.props.tris(), 'ports', [m.tris() for m in s.lids], 'whole', [m.tris() for m in s.whole.values()], 'broken', [m.tris() for m in s.broken.values()])


if __name__ == '__main__':
    av = sys.argv; out = av[av.index('--outdir') + 1] if '--outdir' in av else os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/models/ships'); only = av[av.index('--only') + 1].split(',') if '--only' in av else list(HD)
    for key in only: Ship(key).build(); export_glb(os.path.normpath(os.path.join(os.path.abspath(out), HD[key].get('out', key + '.glb'))))
