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
from hd_mesh import HB, Trim, V, junk_tex, lateen_tex, sail_tex, spar_tex
from ship_rig import Rig
from ship_later import Later

# mounts: (side, y): side +1 starboard; in the order they are filled, so the first gun of each side stands amidships-aft. The two sides are staggered,
#         so that long guns run in past each other. port: half the width of the opening.
# wounds: (stage, side, first strake, last strake, y from, y to): strakes counted up from the waterline, 0 the lowest
HD = {
    'barca': dict(
        mounts=[(1, -1.60), (-1, -2.62), (1, 2.85), (-1, 1.78)], port=.37,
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
        palette=dict(paint=(.13, .31, .18), paint2=(.80, .765, .67)), mounts=[(1, -4.92), (-1, -3.88), (1, 2.12), (-1, 3.18)], port=.37, oars={1: [-2.85, -1.65, -.45, .75, 4.15, 5.30], -1: [-2.85, -1.65, -.45, .75, 4.15, 5.30]},
        strakes='tttWpWqq', upper='qpppq', fore='qpq', barrels=[(-.82, 6.55), (.80, 6.62)], coils=[(-.55, -7.95), (.0, -.95)],
        ladder=1.10, belay=dict(SqMain=(-5.68, -1.05)), crew=[('lookout', 0.0, 8.05, 0), ('haul', .45, .30, 0), ('idle', -.55, -7.55, 180), ('coil', 0.0, -2.1, 180)], fenders=(-6.6, 6.2), cat=(.948, .895), hawse=.965, bitts=7.15,
        wounds=[(1, 1, 2, 4, 3.9, 4.8), (1, -1, 1, 3, -5.6, -4.7), (1, -1, 6, 7, -2.55, -1.95), (2, 1, 1, 3, -2.4, -1.3), (2, -1, 2, 4, 3.8, 4.9), (2, 1, 6, 7, 5.62, 6.25), (2, -1, 6, 7, 4.42, 5.02), (2, 1, 9, 10, -9.2, -8.62)], deckwounds=[(2, .1, 5.0, .26, .50)]),
    'barque': dict(  # the French barque of the Breton coast: three masts, whitewashed over blue, three guns a side
        spec=dict(tiller=1.9, masts=[dict(name='SqFore', kind='square', t=.80, h=7.5, r0=.15, rake=.08, course=5.0, drop=4.4, sh=2), dict(name='SqMain', kind='square', t=.52, h=10.0, r0=.21, rake=.04, course=7.4, drop=6.4, gap=.5), dict(name='Mizzen', kind='lateen', t=.155, h=6.0, r0=.12, rake=.08, yard=6.6)]),
        palette=dict(paint=(.13, .20, .45), paint2=(.80, .765, .67)), mounts=[(1, -3.24), (-1, -2.26), (1, -1.28), (-1, 1.08), (1, 2.10), (-1, 3.14)], port=.37, strakes='tttWppWqq', upper='qqppqq', fore='qpq', hatch=(5.42, .86, .72), barrels=[(-1.60, -.55), (-1.60, .12)], coils=[(-.62, 6.5), (1.55, .35)],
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
        palette=dict(paint=(.12, .30, .29), oak=(.55, .375, .22), tar=(.23, .165, .12)), mounts=[(1, -3.42), (-1, -2.38), (1, 1.98), (-1, 3.02)], port=.37, strakes='ttttWppWoo', upper='ooppo', hatch=(4.25, 1.4, .95), barrels=[(1.92, -1.15), (1.98, -.50), (1.98, .15), (1.95, .80), (-1.95, -.95), (-1.98, -.30), (-1.95, .35), (-1.62, 5.35), (1.62, 5.30)], baskets=[(-1.55, 4.55), (1.62, 4.50), (-1.52, -4.55)], coils=[(-.62, 7.35)],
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
        palette=dict(paint=(.44, .10, .075), paint2=(.80, .765, .67)), mounts=[(1, -3.25), (-1, -4.28), (1, -1.20), (-1, -2.22), (1, 2.10), (-1, 3.15), (1, 4.20), (-1, 5.20)], port=.37, strakes='ttttWpppoWoo', upper='ooopqqpoo', fore='opqpo', hatch=(-.12, 1.35, 1.0),
        barrels=[(-2.42, -1.05), (-2.46, -.38), (2.46, -.15), (2.46, .52), (-1.38, 7.45), (-1.22, 8.12)], hearth=(1.22, 7.72), coils=[(.70, 9.6), (-1.5, -6.0), (2.25, 1.25)], binnacle=(-.55, -8.15), ladder=1.80,
        belay=dict(SqFore=(2.62, 4.70, 3.68)), crew=[('haul', .50, .62, 0), ('haul', .55, 5.62, 0), ('lookout', 0.0, 9.95, 0), ('swab', -1.35, -6.0, None, -1.35, -8.8), ('carry', .30, -4.5, None, .95, -.9), ('repair', 2.20, -.85, -90), ('coil', -.95, -9.3, 180), ('idle', -2.05, .55, 90)],
        fenders=(-6.35, 7.35), cat=(.950, .905), hawse=.965, bitts=8.55,
        wounds=[(1, 1, 4, 7, -2.6, -1.6), (1, -1, 1, 4, -1.7, -.7), (1, -1, 10, 11, -1.65, -.95), (2, 1, 1, 4, 2.6, 3.8), (2, -1, 4, 7, 3.4, 4.5), (2, 1, 10, 11, 2.85, 3.52), (2, -1, 10, 11, 3.85, 4.50), (2, 1, 15, 16, -10.4, -9.6)], deckwounds=[(2, .1, 3.7, .32, .55)]),
    'naveLatina': dict(  # the lateen merchantman of Venice: three great lateens, five guns a side, blue about her
        spec=dict(masts=[dict(name='Fore', kind='lateen', t=.78, h=15.0, r0=.27, rake=.14, yard=19.0, sh=2, sheet=1.60), dict(name='Main', kind='lateen', t=.47, h=13.0, r0=.24, rake=.10, yard=16.0, sh=2, gap=.55, sheet=-6.62), dict(name='Mizzen', kind='lateen', t=.17, h=8.5, r0=.15, rake=.08, yard=9.5)]),
        palette=dict(paint=(.12, .24, .43), oak=(.58, .42, .26)), mounts=[(1, -4.20), (-1, -5.22), (1, -2.20), (-1, -3.20), (1, .12), (-1, 1.12), (1, 2.12), (-1, 3.12), (1, 4.12), (-1, 5.12)], port=.37, strakes='ttttWppooWoo', upper='ooopppoo', fore='oppo', hatch=(8.0, 1.35, 1.05),
        barrels=[(-2.72, -.35), (-2.72, -1.02), (-2.70, -1.68), (-1.72, 7.35), (-1.60, 8.05)], hearth=(1.70, 7.45), sacks=(2.55, -.75), coils=[(.75, 10.3), (-1.9, -6.8), (.55, 6.0)], binnacle=(-.60, -8.75), ladder=1.95, belay={},
        crew=[('haul', .45, -1.28, 0), ('haul', .45, 6.15, 0), ('lookout', 0.0, 10.55, 0), ('carry', .35, -5.3, None, .35, -1.95), ('coil', -1.25, -7.1, 180), ('repair', 2.30, -1.45, -90)], fenders=(-7.05, 7.9), cat=(.945, .895), hawse=.965, bitts=9.15,
        wounds=[(1, 1, 4, 6, -3.6, -2.6), (1, -1, 1, 4, 1.2, 2.3), (1, -1, 10, 11, -2.6, -1.95), (2, 1, 1, 4, 2.4, 3.6), (2, -1, 4, 6, 3.4, 4.4), (2, 1, 10, 11, .75, 1.42), (2, -1, 10, 11, 1.95, 2.60), (2, 1, 15, 16, -11.3, -10.5)], deckwounds=[(2, -.1, 4.6, .32, .55)]),

    # ---- Stage 1.98: the great carrack of the India run
    'nau': dict(  # a poop over the quarterdeck, a forecastle that leans out past her stem, tops and topsails, a spritsail; two guns a side fire through lidded ports under the quarterdeck
        spec=dict(FB=2.6, bulwark=1.02, aft=[(.30, 2.2), (.14, 2.0)], fore=[(.83, 2.4)], over=2.0, tiller=2.5,
                  masts=[dict(name='SqFore', kind='square', t=.885, h=12.4, r0=.29, rake=.06, course=10.0, drop=7.6, top=True, topmast=6.5, topsail=6.2, sh=3, gap=.45),
                         dict(name='SqMain', kind='square', t=.51, h=19.0, r0=.42, rake=.03, course=14.5, drop=11.5, top=True, topmast=8.5, topsail=8.8, sh=4, gap=.50),
                         dict(name='Mizzen', kind='lateen', t=.235, h=11.0, r0=.22, rake=.08, yard=13.5, sh=3, gap=.50)]),
        bowsprit=dict(len=10.5, ang=.45, sprit=7.0, grapnel=True), whip=-8.55, pavis=True, lantern=True, capstan=(0, -1.95), open=3,
        palette=dict(paint=(.44, .10, .075), paint2=(.80, .765, .67), oak=(.55, .385, .23), tar=(.22, .165, .125)), port=.35,
        mounts=[(1, -3.05), (-1, -3.05), (1, 2.20), (-1, 2.20), (1, 5.05), (-1, 5.05), (1, -6.72, 'lid'), (-1, -6.72, 'lid'), (1, -9.52, 'lid'), (-1, -9.52, 'lid')],
        strakes='tttWpoWoooo', upper='ooooWqppq', poop='oooWqppq', fore='oooooWqppq', hatch=(3.62, 1.7, 1.3), barrels=[(-3.35, 3.40), (-3.35, 4.02), (3.30, .62), (3.30, 1.24), (-1.15, 7.55), (-1.05, 8.25)], hearth=(-2.55, 7.05), sacks=(3.2, 3.85),
        coils=[(1.9, -8.9), (-1.6, 11.3), (1.05, 6.6), (-1.9, -11.6)], binnacle=(.95, -7.9), ladder=2.35, ladders=(1.80, 1.95), belay=dict(SqFore=(3.30, 6.45, 3.85), SqMain=(-6.45, -1.95, -6.00)),
        crew=[('haul', .62, -.62, 0), ('haul', .55, 5.6, 0), ('lookout', 0.0, 13.3, 0), ('swab', -2.0, -6.4, None, -2.0, -8.9), ('carry', 1.5, -4.0, None, 1.35, 6.2), ('repair', 2.85, -1.2, -90), ('coil', -1.2, -12.0, 180), ('idle', 1.5, -11.2, 90), ('idle', 1.35, 11.6, 90), ('idle', -2.9, -.4, 90)],
        fenders=(-10.6, -4.6, -1.9, .95, 3.62, 6.6), cat=(.925, .893), anchor=2.0, hawse=.965, bitts=11.75,
        wounds=[(1, 1, 3, 5, -2.6, -1.4), (1, -1, 1, 4, 2.6, 3.9), (1, -1, 9, 10, 3.05, 4.15), (2, 1, 1, 4, 4.3, 5.8), (2, -1, 3, 5, -5.2, -4.0), (2, 1, 9, 10, 3.05, 4.25), (2, -1, 9, 10, -.9, .3), (2, 1, 15, 17, -7.0, -6.05)], deckwounds=[(2, -1.9, .6, .42, .70)]),

    # ---- Stage 1.99: the other round ships
    'bark': dict(  # the English bark: a handy three-master in the Tudors' green and white, a small forecastle leaning out over her bow, a spritsail
        spec=dict(aft=[(.26, 1.5)], fore=[(.86, 1.7)], over=1.1, tiller=2.3,
                  masts=[dict(name='SqFore', kind='square', t=.80, h=12.0, r0=.22, rake=.05, course=8.2, drop=7.0, sh=2),
                         dict(name='SqMain', kind='square', t=.52, h=16.0, r0=.30, rake=.03, course=11.0, drop=9.0, top=True, topmast=5.5, topsail=6.4),
                         dict(name='Mizzen', kind='lateen', t=.17, h=9.5, r0=.17, rake=.08, yard=11.0)]),
        bowsprit=dict(len=7.6, ang=.45, sprit=5.0), palette=dict(paint=(.12, .30, .17), paint2=(.80, .765, .67), oak=(.60, .43, .26)), port=.37,
        mounts=[(1, -3.30), (-1, -4.18), (1, -1.32), (-1, -2.25), (1, 2.35), (-1, 1.40), (1, 4.42), (-1, 3.42)], strakes='tttWppWoo', upper='ooWqpq', fore='ooooWqp', hatch=(5.42, .9, .66), barrels=[(-2.62, 4.75), (-2.45, 5.42), (2.72, .72)], hearth=(-1.35, 6.95), sacks=(2.62, 1.45),
        coils=[(.75, 9.4), (-1.6, -7.9), (-1.1, .25)], binnacle=(-.75, -8.35), ladder=1.85, ladders=(0, 1.55), belay=dict(SqFore=(2.90, 5.45), SqMain=(-5.95, -.45, -6.45)),
        crew=[('haul', .55, -.72, 0), ('haul', .95, 5.72, 0), ('lookout', 0.0, 10.2, 0), ('swab', -1.35, -6.4, None, -1.35, -9.3), ('carry', .55, -4.0, None, 1.25, 5.6), ('repair', 2.45, -.35, -90), ('coil', -.9, -9.9, 180), ('idle', -2.3, .45, 90)],
        fenders=(-6.4, .9, 5.9), cat=(.945, .905), anchor=1.45, hawse=.965, bitts=9.15,
        wounds=[(1, 1, 3, 5, -2.7, -1.7), (1, -1, 1, 3, 1.9, 2.9), (1, -1, 7, 8, -3.42, -3.0), (2, 1, 1, 3, 3.2, 4.4), (2, -1, 3, 5, -4.4, -3.4), (2, 1, 7, 8, 3.1, 3.65), (2, -1, 7, 8, 2.1, 2.7), (2, 1, 12, 13, -8.6, -7.8)], deckwounds=[(2, .35, 2.1, .34, .58)]),
    'nef': dict(  # the old French nef: round at both ends, battlemented castles built out over bow and stern, one great sail and a small mizzen; blue and gold
        spec=dict(aft=[(.25, 1.6)], fore=[(.86, 1.7)], over=1.2, stern_w=.40, aft_w=.74, tiller=2.3,
                  masts=[dict(name='SqMain', kind='square', t=.55, h=14.0, r0=.30, rake=.04, course=11.0, drop=9.0, top=True, topmast=3.8, topsail=4.4), dict(name='Mizzen', kind='lateen', t=.155, h=8.0, r0=.15, rake=.08, yard=9.0)]),
        palette=dict(paint=(.09, .16, .40), paint2=(.72, .52, .17), oak=(.58, .42, .26)), port=.37, crenel=True, mounts=[(1, -2.95), (-1, -2.95), (1, 3.45), (-1, 3.45)], strakes='tttWppWoo', upper='oooWqpq', fore='ooooWpq', hatch=(2.25, 1.5, .90),
        barrels=[(-2.95, 1.75), (-2.98, 1.08), (2.98, 1.55), (-1.35, 5.95), (-1.25, 6.60)], sacks=(2.95, -1.05), hearth=(-2.55, 4.85), coils=[(.7, 8.6), (-1.6, -6.0)], ladder=1.95, ladders=(0, 1.70), belay=dict(SqMain=(-5.70, -1.05, -5.35)),
        crew=[('haul', .55, -.25, 0), ('lookout', 0.0, 9.3, 0), ('carry', .7, -3.4, None, 1.30, 4.6), ('coil', -.95, -7.6, 180), ('repair', 2.6, .55, -90)], fenders=(-3.9, -1.7, 1.7, 5.3), cat=(.945, .905), anchor=1.45, hawse=.965, bitts=8.35, windlass=5.70,
        wounds=[(1, 1, 3, 5, -2.1, -1.1), (1, -1, 1, 3, 2.2, 3.3), (1, -1, 7, 8, -2.2, -1.5), (2, 1, 1, 3, 3.6, 4.7), (2, -1, 3, 5, -3.6, -2.6), (2, 1, 7, 8, 2.0, 2.7), (2, -1, 7, 8, 4.2, 4.8), (2, 1, 9, 11, -6.9, -6.1)], deckwounds=[(2, .1, -1.9, .36, .58)]),
    'hulk': dict(  # the hulk of the Hanse: deep and round, her planks sweeping up like a banana's skin, overlapping; two masts; plain oak and ochre
        spec=dict(aft=[(.26, 1.8)], fore=[(.86, 1.7)], over=1.3, bow_rise=1.05, stern_rise=1.0, stern_w=.34, aft_w=.66, tiller=2.7,
                  masts=[dict(name='SqMain', kind='square', t=.55, h=17.0, r0=.36, rake=.03, course=13.0, drop=11.0, top=True, topmast=5.0, topsail=5.8, sh=4, gap=.5), dict(name='Mizzen', kind='lateen', t=.18, h=10.0, r0=.20, rake=.08, yard=11.5)]),
        palette=dict(paint=(.55, .38, .12), oak=(.50, .345, .20), tar=(.20, .15, .115)), port=.37, lap=.030, open=3, mounts=[(1, -4.05), (-1, -4.05), (1, -1.72), (-1, -1.72), (1, 3.20), (-1, 3.20), (1, 5.60), (-1, 5.60)],
        strakes='ttttWpoWooo', upper='oooWoppo', fore='oooWopo', hatch=(4.40, 1.7, 1.15), barrels=[(-3.45, 4.12), (-3.42, 4.75), (3.42, 4.12), (3.40, 4.75), (3.52, 1.65), (3.52, 2.30), (-1.6, 7.85)], sacks=(-3.40, 1.95), hearth=(-2.65, 7.05), coils=[(.75, 11.1), (-1.7, -8.0)],
        ladder=2.25, ladders=(0, 1.95), belay=dict(SqMain=(-7.15, -2.65, -6.80)), windlass=7.75,
        crew=[('haul', .62, .35, 0), ('lookout', 0.0, 12.0, 0), ('carry', 1.25, -4.9, None, 1.45, 6.7), ('repair', 2.75, .55, -90), ('coil', -1.15, -10.0, 180), ('idle', -2.8, .35, 90)], fenders=(-5.3, -2.9, 1.9, 4.4, 6.9), cat=(.945, .905), anchor=1.5, hawse=.965, bitts=10.85,
        wounds=[(1, 1, 3, 6, -3.4, -2.3), (1, -1, 1, 4, 3.9, 5.1), (1, -1, 9, 10, 1.75, 2.55), (2, 1, 1, 4, 5.2, 6.6), (2, -1, 3, 6, -3.6, -2.5), (2, 1, 9, 10, -3.3, -2.6), (2, -1, 9, 10, 4.1, 4.75), (2, 1, 11, 13, -8.6, -7.7)], deckwounds=[(2, -.2, 2.5, .40, .65)]),
    'cog': dict(  # the cog: a straight stem and sternpost, a flat floor, overlapping planks, the ends of her beams showing through them, battlemented castles, one striped sail
        spec=dict(aft=[(.22, 1.6)], fore=[(.88, 1.7)], over=.6, straight=(.50, .42), bow_p=2.5, bow_rise=.80, stern_rise=.70, stern_w=.10, aft_w=.74, tiller=2.6, masts=[dict(name='SqMain', kind='square', t=.55, h=15.0, r0=.32, rake=.02, course=11.5, drop=10.0, sh=4, gap=.5)]),
        palette=dict(paint=(.46, .10, .075), paint2=(.80, .765, .67), oak=(.60, .43, .27), tar=(.25, .185, .135)), port=.37, lap=.036, open=3, crenel=True, beams=(-5.0, -2.45, 2.15, 4.75, 7.1), mounts=[(1, -3.55), (-1, -3.55), (1, -1.32), (-1, -1.32), (1, 3.40), (-1, 3.40)],
        strakes='tttoooWooo', upper='ooWqpqo', fore='ooWqpqo', hatch=(2.25, 1.5, .95), barrels=[(-3.05, 2.20), (-3.08, 1.55), (3.08, 1.55), (3.05, 2.20), (-2.45, 5.15), (-2.35, 5.80)], sacks=(2.75, 5.05), hearth=(-1.15, 5.95), coils=[(.65, 9.3), (-1.2, -6.4)],
        ladder=2.05, ladders=(0, 1.55), belay=dict(SqMain=(-5.9, -2.30)), windlass=6.85, crew=[('haul', .60, .15, 0), ('lookout', 0.0, 9.75, 0), ('carry', .95, -3.9, None, 1.20, 5.6), ('coil', -.95, -8.2, 180)], fenders=(), cat=(.950, .920), anchor=1.35, hawse=.962, bitts=9.35,
        wounds=[(1, 1, 3, 5, -3.0, -2.0), (1, -1, 1, 3, 2.5, 3.6), (1, -1, 8, 9, 1.85, 2.65), (2, 1, 1, 3, 3.4, 4.6), (2, -1, 3, 5, -2.4, -1.4), (2, 1, 8, 9, 4.15, 4.9), (2, -1, 8, 9, -2.8, -2.3), (2, 1, 10, 12, -7.6, -6.9)], deckwounds=[(2, .1, 4.4, .36, .60)]),
    'marciliana': dict(  # the Adriatic marciliana: broad and flat-floored, a high stern and hardly any forecastle, three masts; Venetian red and gold
        spec=dict(tiller=2.5, masts=[dict(name='SqFore', kind='square', t=.80, h=10.0, r0=.22, rake=.06, course=7.0, drop=6.0, sh=2), dict(name='SqMain', kind='square', t=.52, h=15.0, r0=.33, rake=.03, course=11.5, drop=9.5, top=True, topmast=4.2, topsail=4.8), dict(name='Mizzen', kind='lateen', t=.16, h=8.0, r0=.15, rake=.08, yard=9.0)]),
        palette=dict(paint=(.47, .095, .065), paint2=(.70, .50, .17), oak=(.61, .45, .28)), port=.37, mounts=[(1, -3.25), (-1, -3.25), (1, 2.30), (-1, 2.30), (1, 4.55), (-1, 4.55)], strakes='ttWppWoo', upper='ooooWpq', fore='op', hatch=(3.42, 1.9, 1.15),
        barrels=[(-3.28, 3.12), (-3.25, 3.75), (3.28, .95), (3.28, .30), (-1.85, 7.35), (-1.70, 7.98)], sacks=(-3.10, .75), hearth=(1.95, 7.25), baskets=[(3.15, 3.42), (2.55, 6.35)], coils=[(.75, 9.35), (-1.7, -7.4)], ladder=2.15, belay=dict(SqFore=(3.33, 5.18), SqMain=(-6.05, -1.55, -6.50)),
        crew=[('haul', .58, -.80, 0), ('lookout', 0.0, 9.9, 0), ('carry', .85, -4.0, None, 1.25, 5.9), ('coil', -1.0, -9.0, 180), ('repair', 2.75, -.75, -90)], fenders=(-6.4, -1.9, 1.3, 6.1), cat=(.945, .895), hawse=.965, bitts=8.45,
        wounds=[(1, 1, 2, 4, -2.6, -1.6), (1, -1, 1, 3, 2.9, 4.0), (1, -1, 6, 7, 3.05, 3.8), (2, 1, 1, 3, 3.4, 4.6), (2, -1, 2, 4, -4.4, -3.4), (2, 1, 6, 7, 3.1, 3.75), (2, -1, 6, 7, -2.5, -1.85), (2, 1, 12, 13, -8.5, -7.7)], deckwounds=[(2, -.1, 1.55, .38, .60)]),
    'caramoussal': dict(  # the Ottoman caramoussal: a towering poop, a low open bow, a tall main topsail; green and red
        spec=dict(aft=[(.30, 1.5), (.14, 1.3)], fore=[], tiller=2.2, masts=[dict(name='SqFore', kind='square', t=.86, h=8.5, r0=.18, rake=.10, course=5.6, drop=4.8, sh=2, gap=.5), dict(name='SqMain', kind='square', t=.53, h=13.5, r0=.29, rake=.03, course=9.4, drop=7.6, top=True, topmast=6.0, topsail=6.4, gap=.45),
                  dict(name='Mizzen', kind='lateen', t=.215, h=7.6, r0=.14, rake=.08, yard=8.0, sh=2)]),
        palette=dict(paint=(.09, .28, .20), paint2=(.50, .12, .085), oak=(.63, .47, .29)), port=.37, lantern=True, mounts=[(1, -2.04), (-1, -2.965), (1, 1.64), (-1, -1.11), (1, 3.66), (-1, 2.65), (1, 5.69), (-1, 4.675)], strakes='ttWppWoo', upper='ooWpqp', poop='ooWpq',
        barrels=[(-2.62, .95), (-2.62, .30), (-1.65, 6.65)], sacks=(-2.0, 6.02), coils=[(.55, 8.05), (-1.6, -5.0)], ladder=1.72, ladders=(1.30, 0), belay=dict(SqFore=(.75, 6.42), SqMain=(-4.45, -.36, -4.85)),
        crew=[('haul', .52, -.60, 0), ('lookout', 0.0, 8.05, 0), ('carry', .15, -3.0, None, .55, 5.4), ('coil', -.85, -8.6, 180)], fenders=(-5.0, -3.4, .8, 5.6), bitts=8.55,
        wounds=[(1, 1, 2, 4, -1.5, -.5), (1, -1, 1, 3, 2.4, 3.4), (1, -1, 6, 7, 3.45, 3.90), (2, 1, 1, 3, 2.9, 4.0), (2, -1, 2, 4, -3.6, -2.7), (2, 1, 6, 7, 2.42, 2.92), (2, -1, 6, 7, 5.42, 5.95), (2, 1, 11, 12, -6.3, -5.6)], deckwounds=[(2, .05, 4.1, .30, .52)]),

    # ---- Stage 2.00 (6.1): the galleon
    'galleon': dict(  # The new man-of-war: longer and lower than the carrack, two decks of guns behind lidded ports, the forecastle low and set back from the prow with a beakhead before it, a square
        # tuck stern with an open gallery round it, four masts (square on the two foremost, lateen on the two aftermost), the mainmast about as long as the keel. After the galleons in Joao de Castro's
        # Roteiro do Mar Roxo (1541), Baker's drawings (c. 1580) and the usual proportions. Blue and white, the colours of the arms of Portugal; King Manuel's armillary sphere on her stern
        spec=dict(L=32.0, B=9.0, D=3.2, FB=3.55, bulwark=1.02, bow_rise=.62, stern_rise=.78, stern_w=.80, tmax=.42, follow=True, tum=.115, aft=[(.34, 2.1), (.17, 2.0)], fore=[(.73, 1.9)], tf=.925, tiller=2.6,
                  masts=[dict(name='SqFore', kind='square', t=.80, h=14.2, r0=.31, rake=.03, course=10.5, drop=8.6, top=True, topmast=7.0, topsail=6.8, ys=(9.15, 8.65, 8.15), chain=(106, 101)),
                         dict(name='SqMain', kind='square', t=.505, h=20.5, r0=.45, rake=.02, course=15.0, drop=12.0, top=True, topmast=9.0, topsail=9.2, ys=(-.40, -.90, -1.92, -2.42, -2.92), chain=(12, 9)),
                         dict(name='Mizzen', kind='lateen', t=.275, h=12.0, r0=.24, rake=.05, yard=14.0, sh=3, gap=.55, chain=(19, 16)),
                         dict(name='Bonaventure', kind='lateen', t=.065, h=8.6, r0=.17, rake=.06, yard=9.0, sh=2, gap=.50, chain=(205, 201))]),
        bowsprit=dict(len=11.5, ang=.42, sprit=7.0, heel=.16), beak=4.5, gallery=dict(fwd=3.4, out=.80), whip=-9.05, lantern=3, sphere=True, zig={'upper': 6, 'fore': 5, 'poop': 5}, capstan=(0, -2.45), open=3, low=(4, .30),
        palette=dict(red=(.44, .10, .075), paint=(.055, .135, .29), paint2=(.80, .765, .67), oak=(.50, .34, .195), tar=(.17, .125, .095)), port=.385,
        mounts=[(1, -.20, 'low'), (-1, -.20, 'low'), (1, -2.60, 'low'), (-1, -2.60, 'low'), (1, 2.20, 'low'), (-1, 2.20, 'low'), (1, -5.00, 'low'), (-1, -5.00, 'low'), (1, 4.60, 'low'), (-1, 4.60, 'low'), (1, -7.40, 'low'), (-1, -7.40, 'low'),
                (1, 7.00, 'low'), (-1, 7.00, 'low'), (1, -9.80, 'low'), (-1, -9.80, 'low'), (1, 9.30, 'low'), (-1, 9.30, 'low'), (1, -12.20, 'low'), (-1, -12.20, 'low'),
                (1, -1.40, 'deck'), (-1, -1.40, 'deck'), (1, 1.00, 'deck'), (-1, 1.00, 'deck'), (1, -3.80, 'deck'), (-1, -3.80, 'deck'), (1, 3.40, 'deck'), (-1, 3.40, 'deck'), (1, 5.80, 'deck'), (-1, 5.80, 'deck'),
                (1, -6.20, 'lid'), (-1, -6.20, 'lid'), (1, -8.60, 'lid'), (-1, -8.60, 'lid'), (1, 9.05, 'lid'), (-1, 9.05, 'lid'), (1, -11.00, 'lid'), (-1, -11.00, 'lid'), (1, -13.40, 'lid'), (-1, -13.40, 'lid')],
        strakes='tttWoooWpqpWooo', upper='ooooWqpqo', poop='oooWqpqo', fore='oooWqpqo', hatch=(2.75, 1.9, 1.5), hatch2=(5.05, 1.2, .9), barrels=[(4.0, 2.05), (-4.0, 2.05), (-4.0, 4.45), (4.0, 4.45), (4.0, -.25), (-1.9, 6.75), (-2.5, 6.80)],
        shot=[(3.9, -2.60), (-4.0, -.42), (3.9, 2.55), (-3.9, 2.55), (3.9, 4.95), (-3.9, 4.95), (-4.0, -2.60)], coils=[(1.9, -9.6), (-1.6, 11.7), (-2.1, -13.9), (1.7, 7.0)], binnacle=(1.0, -8.35), ladder=.98, ladders=(1.55, .74),
        belay=dict(SqFore=(2.20, 7.02, 4.60), SqMain=(-7.55, -2.62, -6.95)),
        crew=[('haul', .66, -.72, 0), ('haul', -.5, 7.05, 0), ('lookout', 0.0, 12.7, 0), ('swab', -2.2, -6.4, None, -2.2, -9.7), ('carry', 1.15, -3.2, None, 1.10, 4.3), ('repair', 3.0, -.25, -90), ('coil', -1.4, -12.6, 180), ('idle', 1.5, -11.6, 90), ('idle', 1.45, 11.2, 90), ('idle', -3.0, 2.2, 90),
              ('carry', -1.15, 5.2, None, -1.2, -2.9), ('idle', -1.6, 9.0, -90)],
        fenders=(-11.0, -8.6, -6.2, -3.8, 1.0, 3.4, 5.8, 8.2), cat=(.905, .862), anchor=2.3, hawse=.955, bitts=11.35,
        wounds=[(1, 1, 8, 10, -1.95, -.85), (1, -1, 1, 2, 2.9, 4.2), (1, -1, 13, 14, 1.85, 2.55), (1, 1, 8, 10, 6.2, 7.3), (2, 1, 1, 2, 5.2, 6.6), (2, -1, 8, 10, -4.5, -3.2), (2, 1, 13, 14, 4.25, 4.95), (2, -1, 13, 14, -.55, .15), (2, 1, 19, 21, -9.7, -8.7), (2, -1, 8, 10, 5.0, 6.1)], deckwounds=[(2, -2.2, .35, .42, .70)]),

    # ---- Stage 2.01 (6.2): the two great carracks of war
    'greatShip': dict(  # the King's great ship, the Regent and the Sovereign: a four-masted carrack with mighty castles and a low waist, three tiers of guns, in the Tudors' green and white, St George's shields along her castles, a rose on her stern
        spec=dict(L=36.0, B=10.5, D=3.4, FB=3.6, bulwark=1.02, bow_rise=.62, stern_rise=.70, stern_w=.66, follow=True, tum=.085, aft=[(.34, 2.4), (.17, 2.16)], fore=[(.80, 2.64)], over=2.4, tiller=2.6,
                  masts=[dict(name='SqFore', kind='square', t=.880, h=15.2, r0=.34, rake=.05, course=12.0, drop=9.2, top=True, topmast=7.5, topsail=7.4, ys=(13.75, 13.25, 12.75), chain=(107, 101)),
                         dict(name='SqMain', kind='square', t=.502, h=23.0, r0=.50, rake=.02, course=17.0, drop=13.5, top=True, topmast=10.0, topsail=10.5, ys=(-.35, -.85, -2.35, -2.85, -3.30), chain=(12, 9)),
                         dict(name='Mizzen', kind='lateen', t=.289, h=14.0, r0=.26, rake=.04, yard=16.0, ys=(-7.35, -7.80, -9.40), chain=(17, 15)),
                         dict(name='Bonaventure', kind='lateen', t=.085, h=9.6, r0=.19, rake=.06, yard=10.5, sh=2, gap=.50, chain=(206, 202))]),
        bowsprit=dict(len=12.0, ang=.48, sprit=8.0, grapnel=True), whip=-9.25, lantern=3, pavis=True, badge='rose', capstan=(0, -2.70), open=3, low=(4, .30),
        palette=dict(red=(.44, .10, .075), paint=(.10, .30, .16), paint2=(.80, .765, .67), oak=(.51, .355, .21), tar=(.19, .14, .105)), port=.385,
        mounts=[(1, -0.50, 'low'), (-1, -0.50, 'low'), (1, -2.80, 'low'), (-1, -2.80, 'low'), (1, 1.80, 'low'), (-1, 1.80, 'low'), (1, -5.10, 'low'), (-1, -5.10, 'low'), (1, 4.10, 'low'), (-1, 4.10, 'low'), (1, -7.40, 'low'), (-1, -7.40, 'low'), (1, 6.40, 'low'), (-1, 6.40, 'low'), (1, -9.70, 'low'), (-1, -9.70, 'low'), (1, 8.70, 'low'), (-1, 8.70, 'low'), (1, -12.00, 'low'), (-1, -12.00, 'low'), (1, 11.00, 'low'), (-1, 11.00, 'low'), (1, -14.30, 'low'), (-1, -14.30, 'low'), (1, -1.65, 'deck'), (-1, -1.65, 'deck'), (1, 0.65, 'deck'), (-1, 0.65, 'deck'), (1, -3.95, 'deck'), (-1, -3.95, 'deck'), (1, 2.95, 'deck'), (-1, 2.95, 'deck'), (1, -6.36, 'lid'), (-1, -6.36, 'lid'), (1, 5.25, 'deck'), (-1, 5.25, 'deck'), (1, -8.55, 'lid'), (-1, -8.55, 'lid'), (1, 7.55, 'deck'), (-1, 7.55, 'deck'), (1, -10.85, 'lid'), (-1, -10.85, 'lid'), (1, 9.85, 'deck'), (-1, 9.85, 'deck'), (1, -13.15, 'lid'), (-1, -13.15, 'lid'), (1, -15.45, 'lid'), (-1, -15.45, 'lid'), (1, -6.60, 'qdeck'), (-1, -6.60, 'qdeck'), (1, -8.55, 'qdeck'), (-1, -8.55, 'qdeck'), (1, -10.50, 'qdeck'), (-1, -10.50, 'qdeck'), (1, -12.70, 'qlid'), (-1, -12.70, 'qlid'), (1, -14.90, 'qlid'), (-1, -14.90, 'qlid')],
        strakes='tttWoooWpqpWooo', upper='ooooWqpqpq', poop='oooWqpqpq', fore='ooooooWqpqp', hatch=(3.55, 2.1, 1.6), hatch2=(6.45, 1.3, .95), barrels=[(4.6, 1.55), (4.6, 2.1), (-4.6, 1.8), (-4.6, 4.1), (4.6, 6.2), (4.6, 6.75), (-.62, 10.42), (-.03, 10.44)],
        shot=[(4.6, -.5), (-4.6, -.5), (4.6, 4.1), (-4.6, 6.4), (4.6, 8.7), (-4.6, 8.6), (-4.6, -2.8)], coils=[(1.9, -7.6), (-1.7, 15.2), (-2.1, -16.3), (1.7, 8.7)], binnacle=(1.05, -8.35), ladder=1.0, ladders=(.76, .95),
        belay=dict(SqFore=(4.10, 8.72, 6.40), SqMain=(-9.52, -2.80, -7.58)),
        crew=[('haul', .7, -1.05, 0), ('haul', -.6, 8.6, 0), ('lookout', 0.0, 16.2, 0), ('swab', -1.0, -7.0, None, -1.0, -10.6), ('carry', 1.25, -3.6, None, 1.35, 5.6), ('repair', 3.2, -.5, -90), ('coil', -1.6, -14.2, 180), ('idle', 1.6, -13.4, 90), ('idle', 1.7, 14.6, 90), ('idle', -3.1, 1.8, 90),
              ('carry', -1.25, 7.0, None, -1.3, -3.2), ('idle', -2.0, 12.4, -90), ('swab', 1.9, -15.0, None, 1.9, -12.8), ('idle', 3.1, 4.1, -90)],
        fenders=(-13.15, -10.85, -8.55, -6.25, -3.95, .65, 2.95, 5.25, 7.55), cat=(.930, .895), anchor=2.5, hawse=.965, bitts=15.35,
        wounds=[(1, 1, 8, 10, -1.55, -.35), (1, -1, 1, 2, 2.4, 3.9), (1, -1, 13, 14, 1.45, 2.15), (1, 1, 8, 10, 7.0, 8.2), (2, 1, 1, 2, 4.7, 6.3), (2, -1, 8, 10, -5.0, -3.6), (2, 1, 13, 14, 3.75, 4.45), (2, -1, 13, 14, -.85, -.15), (2, 1, 19, 21, -9.9, -9.0), (2, -1, 8, 10, 4.6, 5.8)], deckwounds=[(2, -2.6, .7, .44, .72)]),
    'carraque': dict(  # the French grande nef, the Cordeliere of Anne of Brittany and her sisters: as tall, a little shorter; royal blue sown with golden lilies, the Franciscan cord with its knots carved round her castles
        spec=dict(L=34.0, B=10.0, D=3.3, FB=3.6, bulwark=1.02, bow_rise=.80, stern_rise=.90, stern_w=.60, follow=True, tum=.095, aft=[(.315, 2.4), (.16, 2.16)], fore=[(.79, 2.4)], over=2.9, tiller=2.6,
                  masts=[dict(name='SqFore', kind='square', t=.875, h=14.6, r0=.33, rake=.05, course=11.5, drop=8.8, top=True, topmast=7.0, topsail=7.0, ys=(12.75, 12.25, 11.75), chain=(106, 101)),
                         dict(name='SqMain', kind='square', t=.505, h=22.0, r0=.48, rake=.02, course=16.0, drop=13.0, top=True, topmast=9.5, topsail=10.0, ys=(-.95, -1.45, -1.95, -3.30, -3.80), chain=(12, 9)),
                         dict(name='Mizzen', kind='lateen', t=.263, h=13.5, r0=.25, rake=.04, yard=15.0, ys=(-7.72, -8.16, -8.60), chain=(17, 15)),
                         dict(name='Bonaventure', kind='lateen', t=.085, h=9.2, r0=.18, rake=.06, yard=10.0, sh=2, gap=.50, chain=(206, 202))]),
        bowsprit=dict(len=11.5, ang=.50, sprit=7.6, grapnel=True), whip=-9.40, lantern=True, lys={'upper': 6, 'poop': 5, 'fore': 7}, cord=True, badge='lys', capstan=(0, -3.35), open=3, low=(4, .30),
        palette=dict(red=(.44, .10, .075), paint=(.075, .125, .36), paint2=(.66, .47, .15), oak=(.57, .40, .24), tar=(.20, .15, .11)), port=.385,
        mounts=[(1, -1.50, 'low'), (-1, -1.50, 'low'), (1, 0.80, 'low'), (-1, 0.80, 'low'), (1, -3.80, 'low'), (-1, -3.80, 'low'), (1, 3.10, 'low'), (-1, 3.10, 'low'), (1, -6.10, 'low'), (-1, -6.10, 'low'), (1, 5.40, 'low'), (-1, 5.40, 'low'), (1, -8.40, 'low'), (-1, -8.40, 'low'), (1, 7.70, 'low'), (-1, 7.70, 'low'), (1, -10.70, 'low'), (-1, -10.70, 'low'), (1, 10.00, 'low'), (-1, 10.00, 'low'), (1, -13.00, 'low'), (-1, -13.00, 'low'), (1, -0.35, 'deck'), (-1, -0.35, 'deck'), (1, -2.65, 'deck'), (-1, -2.65, 'deck'), (1, 1.95, 'deck'), (-1, 1.95, 'deck'), (1, -4.95, 'deck'), (-1, -4.95, 'deck'), (1, 4.25, 'deck'), (-1, 4.25, 'deck'), (1, -7.25, 'lid'), (-1, -7.25, 'lid'), (1, 6.55, 'deck'), (-1, 6.55, 'deck'), (1, -9.55, 'lid'), (-1, -9.55, 'lid'), (1, 8.85, 'deck'), (-1, 8.85, 'deck'), (1, -11.85, 'lid'), (-1, -11.85, 'lid'), (1, -14.15, 'lid'), (-1, -14.15, 'lid'), (1, -7.10, 'qdeck'), (-1, -7.10, 'qdeck'), (1, -9.20, 'qdeck'), (-1, -9.20, 'qdeck'), (1, -12.90, 'qlid'), (-1, -12.90, 'qlid')],
        strakes='tttWoooWqpqWooo', upper='ooooWqpppq', poop='oooWqpppq', fore='oooooWqppq', hatch=(3.15, 2.0, 1.5), hatch2=(5.45, 1.3, .9), barrels=[(4.4, .8), (-4.4, .8), (-4.4, 3.1), (4.4, 5.15), (4.4, 5.7), (-.62, 9.49), (-.03, 9.51)],
        shot=[(4.4, 3.1), (-4.4, 5.4), (4.4, -1.5), (-4.4, -1.5), (4.4, 7.7), (-4.4, 7.7)], coils=[(1.9, -8.2), (-1.6, 14.3), (-2.0, -15.2), (1.7, 7.7)], binnacle=(1.05, -7.55), ladder=1.0, ladders=(1.2, .95),
        belay=dict(SqFore=(3.10, 7.70, 5.40), SqMain=(-10.45, -3.80, -8.16)),
        crew=[('haul', .7, -1.05, 0), ('haul', -.6, 7.5, 0), ('lookout', -.7, 13.9, 0), ('swab', -1.6, -7.2, None, -1.6, -10.6), ('carry', 1.25, -4.2, None, 1.35, 4.8), ('repair', 3.0, .8, -90), ('coil', -1.5, -13.2, 180), ('idle', 1.6, -12.6, 90), ('idle', 1.7, 13.6, 90), ('idle', -3.0, 3.1, 90),
              ('carry', -1.25, 6.0, None, -1.3, -4.0), ('idle', -1.9, 11.4, -90)],
        fenders=(-11.85, -9.55, -7.25, -4.95, -.35, 1.95, 4.25, 6.55), cat=(.930, .895), anchor=2.4, hawse=.965, bitts=14.5,
        wounds=[(1, 1, 8, 10, .1, 1.3), (1, -1, 1, 2, 3.0, 4.4), (1, -1, 13, 14, 2.75, 3.45), (1, 1, 8, 10, 6.0, 7.2), (2, 1, 1, 2, 5.2, 6.7), (2, -1, 8, 10, -4.6, -3.95), (2, 1, 13, 14, 5.05, 5.75), (2, -1, 13, 14, .45, 1.15), (2, 1, 19, 21, -10.9, -10.0), (2, -1, 8, 10, 4.6, 5.8)], deckwounds=[(2, -2.5, 1.0, .42, .70)]),

    # ---- Stage 2.02 (7): the small galleys. bow: the platform their guns stand on: y of its front edge, how long, half how wide, how many guns on it (and on the arrumbada over them), how far apart
    'bergantim': dict(  # the brigantine: a small quick galley, six oars a side on an outrigger, one lateen, two guns over her spur
        spec=dict(aft=[(.14, .40)], fore=[], tiller=1.55, masts=[dict(name='Main', kind='lateen', t=.605, h=8.2, r0=.13, rake=.10, yard=10.5, sh=2, sheet=-4.6)]),
        palette=dict(paint=(.46, .10, .075), paint2=(.80, .765, .67), oak=(.62, .45, .28), tar=(.23, .17, .125)), mounts=[], port=.33, strakes='tWpWo', upper='pq', corsia=(.42, .22), apostis=.56, spur=1.7, bow=dict(y=6.95, len=2.95, w=1.18, n=(2,), gap=1.02),
        oars={q: [round(-4.35 + 1.28 * k, 2) for k in range(6)] for q in (1, -1)}, awning=('CanvasRed', 1.24), helm=.27, barrels=[], coils=[(.42, -5.75)], belay={}, crew=[('lookout', .0, 4.15, 0), ('haul', .02, .55, 0), ('idle', -.35, -6.2, 180)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.95,
        wounds=[(1, 1, 1, 2, -1.2, -.4), (1, -1, 1, 2, 1.4, 2.2), (2, 1, 1, 2, 2.3, 3.1), (2, -1, 1, 2, -3.0, -2.2), (2, 1, 3, 4, -.55, .15), (2, -1, 3, 4, .75, 1.4)], deckwounds=[]),
    'fusta': dict(  # the fusta: long and lean, ten oars a side, a spur, and the arrumbada, the fighting platform over her guns
        spec=dict(aft=[(.13, .45)], fore=[], tiller=1.9, masts=[dict(name='Main', kind='lateen', t=.60, h=11.8, r0=.17, rake=.06, yard=15.0, sh=3, sheet=-7.0)]),
        palette=dict(paint=(.08, .18, .38), paint2=(.80, .765, .67), oak=(.60, .43, .27), tar=(.21, .155, .115)), mounts=[], port=.33, strakes='tWpWo', upper='pq', corsia=(.45, .24), apostis=.58, spur=2.8, wings=True, lantern=True,
        bow=dict(y=11.05, len=3.0, w=2.62, n=(5, 3), gap=1.0, up=1.24), oars={q: [round(-7.35 + 1.46 * k, 2) for k in range(10)] for q in (1, -1)}, awning=('CanvasBlue', 1.2), barrels=[], coils=[(.65, -9.3)], belay={},
        crew=[('lookout', .35, 8.75, 0), ('haul', .02, 1.35, 0), ('idle', -.40, -10.0, 180), ('carry', .0, -7.4, None, .0, .8)], fenders=(), nocat=True, bitts=None, hawse=.95, nolights=True,
        wounds=[(1, 1, 1, 2, -2.4, -1.4), (1, -1, 1, 2, 2.6, 3.6), (2, 1, 1, 2, 4.2, 5.2), (2, -1, 1, 2, -5.4, -4.4), (2, 1, 3, 4, -.9, -.1), (2, -1, 3, 4, 1.5, 2.3)], deckwounds=[]),
    'fragata': dict(  # the fragata: an open dispatch boat, six oars a side pulled over the gunwale, one lateen; the red and gold of Aragon
        spec=dict(aft=[(.13, .30)], fore=[], tiller=1.35, masts=[dict(name='Main', kind='lateen', t=.60, h=7.9, r0=.12, rake=.10, yard=9.0, sh=2, gap=.5, sheet=-3.7)]),
        palette=dict(paint=(.47, .10, .07), paint2=(.74, .53, .16), oak=(.63, .46, .29)), mounts=[], port=.33, strakes='tWqpo', upper='q', bow=dict(y=5.65, len=2.95, w=1.14, n=(2,), gap=1.02), oars={q: [round(-3.75 + .93 * k, 2) for k in range(6)] for q in (1, -1)}, thwarts=True,
        barrels=[], coils=[(.38, -4.75)], belay={}, crew=[('lookout', .0, 2.92, 0), ('haul', .0, .2, 0)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.95,
        wounds=[(1, 1, 1, 3, -1.0, -.3), (1, -1, 1, 3, .8, 1.5), (2, 1, 1, 3, 1.6, 2.3), (2, -1, 1, 3, -2.5, -1.8)], deckwounds=[]),
    'feluca': dict(  # the felucca: a light decked coaster of Genoa, two lateens, seven oars a side over the gunwale, a little tilt over her stern
        spec=dict(aft=[(.13, .32)], fore=[], tiller=1.55, masts=[dict(name='Main', kind='lateen', t=.565, h=8.4, r0=.13, rake=.12, yard=10.0, sh=2, gap=.5, sheet=-4.7), dict(name='Fore', kind='lateen', t=.868, h=6.2, r0=.10, rake=.16, yard=6.4, sh=2, ys=[4.22, 3.88])]),
        palette=dict(paint=(.10, .25, .40), paint2=(.80, .765, .67), oak=(.61, .45, .28)), mounts=[], port=.33, strakes='tWpqo', upper='p', bow=dict(y=6.95, len=2.95, w=1.36, n=(2,), gap=1.44), oars={q: [round(-4.65 + 1.0 * k, 2) for k in range(7)] for q in (1, -1)}, thwarts=True, awning=('Canvas', 1.18),
        barrels=[], coils=[(.42, -5.9)], belay={}, crew=[('lookout', .0, 4.15, 0), ('haul', .0, .2, 0), ('idle', -.4, -6.3, 180)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.95,
        wounds=[(1, 1, 1, 3, -1.4, -.6), (1, -1, 1, 3, 1.0, 1.8), (2, 1, 1, 3, 2.2, 3.0), (2, -1, 1, 3, -3.3, -2.5)], deckwounds=[]),
    'caique': dict(  # the kayik of Constantinople: a sharp, light boat, five oars a side, one small lateen; no guns
        spec=dict(aft=[(.17, .20)], fore=[], tiller=1.15, bow_rise=.55, stern_rise=.45, masts=[dict(name='Main', kind='lateen', t=.665, h=5.6, r0=.09, rake=.12, yard=6.6, sh=2, gap=.42, sheet=-2.9)]),
        palette=dict(paint=(.09, .30, .27), paint2=(.52, .13, .08), oak=(.66, .49, .31)), mounts=[], port=.33, strakes='tWqpo', upper='q', oars={q: [round(-2.75 + .92 * k, 2) for k in range(5)] for q in (1, -1)}, thwarts=True, barrels=[(.0, 3.05)], coils=[(.32, -3.75)], baskets=[(.0, 2.35)], belay={},
        crew=[('lookout', .0, 3.65, 0), ('haul', .0, .95, 0)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.95,
        wounds=[(1, 1, 1, 3, -.9, -.25), (1, -1, 1, 3, .4, 1.05), (2, 1, 1, 3, 1.3, 1.95), (2, -1, 1, 3, -2.2, -1.55)], deckwounds=[]),
    # ---- Stage 2.03: the large galleys
    'galiot': dict(  # the galiot of the Barbary coast: bigger than a fusta, thirteen oars a side, a foremast; five guns and five over them
        spec=dict(aft=[(.12, .45)], fore=[], tiller=2.1, masts=[dict(name='Main', kind='lateen', t=.57, h=13.2, r0=.19, rake=.07, yard=17.0, sh=3, sheet=-8.2), dict(name='Fore', kind='lateen', t=.795, h=11.4, r0=.15, rake=.06, yard=11.0, sh=2, sheet=1.4)]),
        palette=dict(paint=(.08, .27, .15), paint2=(.80, .765, .67), oak=(.60, .43, .27), tar=(.21, .155, .115)), mounts=[], port=.33, strakes='tWpWo', upper='pq', corsia=(.46, .25), apostis=.70, apto=True, spur=3.0, wings=True, lantern=True, tilt=1.1,
        bow=dict(y=13.0, len=3.05, w=2.76, n=(5, 5), gap=1.03, up=1.24), oars={q: [round(-9.05 + 1.32 * k, 2) for k in range(13)] for q in (1, -1)}, awning=('CanvasGreen', 1.2), barrels=[], coils=[(.65, -11.2)], belay={},
        crew=[('lookout', .35, 10.55, 0), ('haul', .02, 1.2, 0), ('haul', .02, 7.1, 0), ('idle', -.40, -11.9, 180), ('carry', .0, -9.0, None, .0, .6)], fenders=(), nocat=True, bitts=None, hawse=.95, nolights=True,
        wounds=[(1, 1, 1, 2, -3.0, -1.9), (1, -1, 1, 2, 3.0, 4.1), (2, 1, 1, 2, 5.0, 6.1), (2, -1, 1, 2, -6.4, -5.3), (2, 1, 3, 4, -1.1, -.2), (2, -1, 3, 4, 1.7, 2.6)], deckwounds=[]),
    'galley': dict(  # the war galley: sixteen oars a side, a long spur, five guns in her bow, light pieces on the arrumbada over them
        spec=dict(aft=[(.12, .50)], fore=[], tiller=2.5, masts=[dict(name='Main', kind='lateen', t=.565, h=17.0, r0=.25, rake=.06, yard=24.0, sh=4, gap=.6, sheet=-12.2), dict(name='Fore', kind='lateen', t=.812, h=13.4, r0=.19, rake=.05, yard=14.0, sh=3, gap=.5, sheet=3.2)]),
        palette=dict(paint=(.46, .085, .065), paint2=(.80, .765, .67), oak=(.60, .43, .27), tar=(.21, .155, .115)), mounts=[], port=.33, strakes='tWpWo', upper='pq', corsia=(.55, .30), apostis=.95, apto=True, spur=4.4, wings=True, lantern=True, tilt=1.1, gilt='rose',
        bow=dict(y=18.65, len=3.05, w=3.84, n=(5, 7), gap=1.03, up=1.24), oars={q: [round(-13.55 + 1.64 * k, 2) for k in range(16)] for q in (1, -1)}, awning=('CanvasRed', 1.2), barrels=[], coils=[(.8, -16.0)], belay={},
        crew=[('lookout', .35, 16.2, 0), ('haul', .02, 1.4, 0), ('haul', .02, 11.0, 0), ('idle', -.6, -17.1, 180), ('carry', .0, -13.2, None, .0, .8)], fenders=(), nocat=True, bitts=None, hawse=.95, nolights=True,
        wounds=[(1, 1, 1, 2, -4.4, -3.2), (1, -1, 1, 2, 4.0, 5.2), (2, 1, 1, 2, 7.2, 8.4), (2, -1, 1, 2, -9.4, -8.2), (2, 1, 3, 4, -1.6, -.5), (2, -1, 3, 4, 2.0, 3.1)], deckwounds=[]),
    'bastarda': dict(  # the bastarda, a Turkish captain-general's galley: broad in the stern, gilt, three lanterns, seven guns ahead and seven light ones over them
        spec=dict(aft=[(.13, .70)], fore=[], tiller=2.7, masts=[dict(name='Main', kind='lateen', t=.565, h=19.0, r0=.29, rake=.06, yard=27.0, sh=4, gap=.6, sheet=-13.6), dict(name='Fore', kind='lateen', t=.822, h=15.0, r0=.21, rake=.05, yard=15.5, sh=3, gap=.5, sheet=5.0)]),
        palette=dict(paint=(.44, .06, .055), paint2=(.05, .23, .15), oak=(.57, .40, .25), tar=(.20, .145, .11)), mounts=[], port=.33, strakes='tWpqWo', upper='pqp', corsia=(.60, .32), apostis=1.12, apto=True, spur=4.8, wings=True, lantern=3, tilt=1.1, gilt='crescent',
        bow=dict(y=21.6, len=3.05, w=3.90, n=(7, 7), gap=1.03, up=1.24), oars={q: [round(-15.3 + 1.75 * k, 2) for k in range(17)] for q in (1, -1)}, awning=('CanvasRed', 1.2, 'CanvasGreen'), barrels=[], coils=[(1.0, -17.9)], belay={},
        crew=[('lookout', .35, 19.2, 0), ('haul', .02, 1.7, 0), ('haul', .02, 13.2, 0), ('idle', .75, -19.0, 180), ('idle', -.75, -19.2, 180), ('carry', .0, -14.9, None, .0, 1.0)], fenders=(), nocat=True, bitts=None, hawse=.95, nolights=True,
        wounds=[(1, 1, 2, 3, -5.0, -3.8), (1, -1, 2, 3, 4.4, 5.6), (2, 1, 2, 3, 8.4, 9.6), (2, -1, 2, 3, -11.0, -9.8), (2, 1, 4, 5, -1.8, -.6), (2, -1, 4, 5, 2.2, 3.4)], deckwounds=[]),
    'galeaGrossa': dict(  # the great galley of Venice's convoys: deep and broad for cargo, three lateens, sixteen oars a side for calms and harbours
        spec=dict(aft=[(.13, .80)], fore=[], tiller=2.7, masts=[dict(name='Main', kind='lateen', t=.55, h=18.0, r0=.29, rake=.06, yard=25.0, sh=4, gap=.6, sheet=-9.8), dict(name='Fore', kind='lateen', t=.80, h=14.0, r0=.20, rake=.06, yard=14.5, sh=3, gap=.5, sheet=4.8), dict(name='Mizzen', kind='lateen', t=.225, h=11.0, r0=.17, rake=.05, yard=11.0, sh=2)]),
        palette=dict(paint=(.45, .075, .06), paint2=(.80, .765, .67), oak=(.59, .43, .27), tar=(.22, .16, .12)), mounts=[], port=.33, strakes='ttWpqWo', upper='qpo', corsia=(.62, .30), apostis=.70, apto=True, spur=2.6, wings=True, lantern=True, tilt=1.1, gilt='rose',
        bow=dict(y=20.7, len=3.05, w=3.22, n=(6, 4), gap=1.03, up=1.24), oars={q: [round(-14.7 + 1.68 * k, 2) for k in range(16)] for q in (1, -1)}, awning=('CanvasRed', 1.2), barrels=[(-1.9, -17.2), (-1.85, -17.9), (1.9, -17.2)], coils=[(1.1, -17.0)], belay={},
        crew=[('lookout', .35, 18.35, 0), ('haul', .02, 1.0, 0), ('haul', .02, 12.0, 0), ('haul', .02, -13.3, 0), ('idle', -.7, -18.6, 180), ('carry', .0, -10.6, None, .0, .6)], fenders=(), nocat=True, bitts=None, hawse=.95, nolights=True,
        wounds=[(1, 1, 1, 4, -4.8, -3.6), (1, -1, 1, 4, 4.4, 5.6), (2, 1, 1, 4, 8.0, 9.2), (2, -1, 1, 4, -10.4, -9.2), (2, 1, 5, 6, -1.8, -.6), (2, -1, 5, 6, 2.2, 3.4)], deckwounds=[]),
    'tarida': dict(  # the tarida: a broad, plain oared transport; horses are led in by the doors in her quarters
        spec=dict(aft=[(.12, .60)], fore=[], tiller=2.3, masts=[dict(name='Main', kind='lateen', t=.56, h=15.0, r0=.25, rake=.07, yard=20.0, sh=4, gap=.6, sheet=-10.4), dict(name='Fore', kind='lateen', t=.80, h=10.6, r0=.17, rake=.08, yard=12.0, sh=2, sheet=2.4)]),
        palette=dict(paint=(.33, .20, .11), paint2=(.66, .52, .33), oak=(.56, .41, .26), tar=(.20, .15, .115)), mounts=[], port=.33, strakes='ttWopoo', upper='oo', corsia=(.62, .26), apostis=.62, apto=True, tilt=1.1, horseport=[(1, -14.3), (-1, -14.3)],
        bow=dict(y=16.0, len=3.0, w=3.18, n=(6,), gap=1.03), oars={q: [round(-9.6 + 1.62 * k, 2) for k in range(12)] for q in (1, -1)}, awning=('Canvas', 1.2), barrels=[(-1.75, -13.7), (-1.7, -14.4)], sacks=(1.75, -13.7), coils=[(1.0, -13.4)], belay={},
        crew=[('lookout', .0, 13.15, 0), ('haul', .02, 1.1, 0), ('haul', .02, 8.8, 0), ('idle', -.6, -14.9, 180), ('carry', .0, -9.4, None, .0, .7)], fenders=(), nocat=True, bitts=None, hawse=.95, nolights=True,
        wounds=[(1, 1, 1, 4, -3.4, -2.3), (1, -1, 1, 4, 3.2, 4.3), (2, 1, 1, 4, 6.0, 7.1), (2, -1, 1, 4, -7.0, -5.9), (2, 1, 5, 6, -1.2, -.2), (2, -1, 5, 6, 1.8, 2.8)], deckwounds=[]),
    # ---- Stage 2.04: the North. Overlapping planks, sterns as sharp as the bow, sails of wool, hide and matting
    'knarr': dict(  # the knarr's heir on the Norwegian coast: an open double-ended trader, her cargo amidships, one broad striped sail
        spec=dict(aft=[(.15, .02)], drise=.34, sharp=2.2, stern_w=.03, rake=.075, bow_rise=1.05, stern_rise=1.0, tiller=1.9, masts=[dict(name='SqMain', kind='square', t=.50, h=10.5, r0=.19, rake=.02, course=8.6, drop=7.4, sh=3)]),
        palette=dict(paint=(.42, .13, .08), oak=(.55, .39, .235), tar=(.22, .16, .115)), mounts=[], port=.33, lap=.034, strakes='tttoooWo', upper='o', posts=((1.15, .55), (1.0, .55)), hatch=(1.55, 1.7, 1.15), barrels=[(-1.60, 1.0), (-1.62, 1.66), (1.62, 1.0), (1.60, 1.70), (-1.25, 4.5)], sacks=(1.45, 3.1), chests=[(-1.35, -2.6), (1.35, -3.4)], coils=[(.0, 5.35), (-.7, -4.6)], anchors=[(.45, 4.6, .5)],
        belay=dict(SqMain=(-4.9, -2.1)), crew=[('haul', .45, -.05, 0), ('lookout', .0, 6.0, 0), ('coil', -.75, -4.2, 180), ('carry', .75, -2.2, None, .95, 4.3)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.94,
        wounds=[(1, 1, 1, 3, -2.8, -1.9), (1, -1, 1, 3, 1.8, 2.7), (2, 1, 1, 3, 2.9, 3.8), (2, -1, 1, 3, -4.0, -3.1), (2, 1, 5, 6, -1.0, -.3), (2, -1, 5, 6, .4, 1.1)], deckwounds=[]),
    'birlinn': dict(  # the birlinn of the Isles: long, lean and open, seven oars a side round her guns, one square sail, a tall stem and stern
        spec=dict(aft=[(.10, .02)], drise=.26, sharp=2.2, stern_w=.03, rake=.07, bow_rise=1.05, stern_rise=1.0, tiller=1.5, masts=[dict(name='SqMain', kind='square', t=.55, h=9.0, r0=.15, rake=.02, course=6.8, drop=5.8, sh=2)]),
        palette=dict(paint=(.10, .20, .27), paint2=(.78, .74, .63), oak=(.52, .365, .22), tar=(.20, .15, .11)), mounts=[(1, -3.48), (-1, -2.44), (1, 1.46), (-1, 2.48)], inset=.06, port=.33, lap=.028, strakes='ttopoWo', upper='o', posts=((1.35, .75), (1.2, .75)), oars={q: [-5.80, -4.86, -1.55, -.62, .16, 3.50, 4.46] for q in (1, -1)}, barrels=[], coils=[(.0, 6.35)],
        belay=dict(SqMain=(-5.0, -1.9)), crew=[('lookout', .0, 6.55, 0), ('haul', .30, .15, 0)], fenders=(), nocat=True, bitts=None, nolights=True, nopins=True, hawse=.95,
        wounds=[(1, 1, 1, 2, -1.6, -.8), (1, -1, 1, 2, .9, 1.7), (2, 1, 1, 2, 3.3, 4.2), (2, -1, 1, 2, -4.6, -3.7), (2, 1, 4, 4, .9, 1.4), (2, -1, 4, 4, -1.3, -.6)], deckwounds=[]),
    'koch': dict(  # the koch of the Pomors: egg-shaped, so that the ice lifts her, a second skin of planks at the waterline, sewn seams, sails of reindeer hide
        spec=dict(aft=[(.18, 1.0)], sharp=2.7, stern_w=.04, egg=.17, bow_p=2.5, tiller=2.1, masts=[dict(name='SqMain', kind='square', t=.52, h=11.5, r0=.22, rake=.02, course=7.8, drop=6.8), dict(name='SqFore', kind='square', t=.83, h=7.4, r0=.14, rake=.05, course=4.4, drop=4.0, sh=2)]),
        palette=dict(paint=(.33, .20, .12), oak=(.53, .39, .245), tar=(.19, .14, .10), light=(.50, .385, .25)), mounts=[], port=.33, strakes='ttttooWoo', upper='oooo', sewn=True, icebelt=True, hatch=(3.05, 1.4, 1.1), barrels=[(-2.05, 1.7), (-2.05, 2.35), (1.35, 5.1)], sacks=(2.0, 3.3), chests=[(2.0, -2.9)], coils=[(.0, 7.1), (-1.3, -4.5)], anchors=[(-.75, 6.6, -.4)], ladder=1.15,
        oars={q: [-2.55, -1.35, 1.25, 4.0] for q in (1, -1)}, belay=dict(SqFore=(1.7, 4.9), SqMain=(-5.0, -2.0)), crew=[('haul', .50, -.15, 0), ('lookout', .0, 7.65, 0), ('carry', .85, -4.4, None, .95, 2.0), ('coil', -1.0, -4.2, 180)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.95,
        wounds=[(1, 1, 4, 5, -3.6, -2.7), (1, -1, 3, 5, 2.4, 3.3), (2, 1, 3, 5, 2.9, 3.9), (2, -1, 4, 5, -3.4, -2.5), (2, 1, 7, 7, -1.0, -.3), (2, -1, 7, 7, .5, 1.2), (2, 1, 10, 11, -7.4, -6.7)], deckwounds=[(2, .1, -2.4, .30, .5)]),
    'lodya': dict(  # the sea lodya, the Pomors' big trader: decked, full, two square sails, built for the ice like the koch
        spec=dict(aft=[(.20, 1.3)], sharp=2.8, stern_w=.05, egg=.11, bow_p=2.5, tiller=2.5, masts=[dict(name='SqMain', kind='square', t=.50, h=15.5, r0=.32, rake=.02, course=11.2, drop=9.8, sh=4, gap=.55), dict(name='SqFore', kind='square', t=.815, h=10.8, r0=.21, rake=.05, course=7.0, drop=6.2)]),
        palette=dict(paint=(.44, .12, .075), oak=(.56, .41, .255), tar=(.20, .148, .108), light=(.52, .40, .26)), mounts=[(1, 1.80), (-1, 2.85)], inset=.17, port=.37, open=3, strakes='ttttooWooo', upper='ooWpo', icebelt=True, hatch=(5.25, 1.7, 1.2), barrels=[(-2.95, -.55), (-2.95, .12), (-2.95, .79), (2.95, -.55), (2.95, .12), (-2.0, 7.2)], sacks=(2.85, -3.3), chests=[(-2.85, -4.0), (-2.85, -5.0)], hearth=(1.75, 6.95), coils=[(.70, 9.4), (-1.7, -6.3), (2.6, 5.3)], anchors=[(-.95, 9.1, -.4)], ladder=1.7,
        belay=dict(SqFore=(3.35, 6.35), SqMain=(-6.3, -2.6)), crew=[('haul', .60, -.10, 0), ('lookout', .0, 10.25, 0), ('carry', 1.15, -6.0, None, 1.25, 4.0), ('repair', 2.55, 6.3, -90), ('coil', -1.2, -6.1, 180)], fenders=(), nocat=True, bitts=8.9, nolights=True, hawse=.955,
        wounds=[(1, 1, 4, 5, -4.4, -3.3), (1, -1, 3, 5, 4.0, 5.0), (2, 1, 3, 5, 4.3, 5.5), (2, -1, 4, 5, -4.2, -3.1), (2, 1, 8, 9, -1.9, -1.1), (2, -1, 8, 9, -2.9, -2.1), (2, 1, 11, 12, -10.0, -9.2)], deckwounds=[(2, .1, -3.0, .34, .56)]),
    'ushkuy': dict(  # the river raiders' boat: light enough to drag over a portage, eight oars a side, a steering oar over her quarter
        spec=dict(aft=[(.11, .02)], drise=.24, sharp=2.1, stern_w=.03, rake=.075, bow_rise=1.10, stern_rise=1.0, tiller=1.5, masts=[dict(name='SqMain', kind='square', t=.53, h=8.0, r0=.14, rake=.02, course=6.0, drop=5.2, sh=2)]),
        palette=dict(paint=(.44, .13, .08), paint2=(.72, .60, .40), oak=(.56, .41, .255), tar=(.19, .14, .105)), mounts=[], port=.33, lap=.022, strakes='ttoqpo', upper='o', posts=((1.25, 1.1, 'ball'), (1.05, 1.0)), oars={q: [round(-4.75 + 1.17 * k, 2) for k in range(8)] for q in (1, -1)}, thwarts=True, barrels=[], coils=[(.0, 5.05)], sacks=(.35, -5.55), qrudder=(1, -5.45),
        belay=dict(SqMain=(-4.6, -1.7)), crew=[('lookout', .0, 5.75, 0), ('haul', .25, .10, 0)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.95,
        wounds=[(1, 1, 1, 2, -2.2, -1.4), (1, -1, 1, 2, 1.4, 2.2), (2, 1, 1, 2, 2.6, 3.4), (2, -1, 1, 2, -3.9, -3.1)], deckwounds=[]),
    'shnyaka': dict(  # the Murman cod boat: small, sewn, open, sharp at both ends
        spec=dict(aft=[(.13, .02)], drise=.20, sharp=2.2, stern_w=.03, rake=.055, tiller=1.25, masts=[dict(name='SqMain', kind='square', t=.57, h=7.0, r0=.11, rake=.02, course=4.9, drop=4.4, sh=2, gap=.45)]),
        palette=dict(paint=(.12, .24, .27), oak=(.58, .435, .28), tar=(.21, .155, .115)), mounts=[], port=.33, strakes='ttooo', upper='o', sewn=True, posts=((.45, .35), (.40, .35)), oars={q: [-2.35, -1.05, 1.35] for q in (1, -1)}, thwarts=True, barrels=[(.0, 2.95)], baskets=[(-.35, .30), (.38, .05)], coils=[(.30, -3.35)],
        belay=dict(SqMain=(-3.1, -.9)), crew=[('lookout', .0, 3.65, 0), ('haul', .15, .35, 0)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.94,
        wounds=[(1, 1, 1, 2, -1.4, -.7), (1, -1, 1, 2, .6, 1.3), (2, 1, 1, 2, 1.7, 2.4), (2, -1, 1, 2, -2.4, -1.7)], deckwounds=[]),
    'skuta': dict(  # the skuta of the Swedish and Finnish peasants: beamy, lapped, half-decked, butter and firewood for Stockholm
        spec=dict(aft=[(.17, .55)], sharp=2.4, stern_w=.05, bow_p=2.4, tiller=1.8, masts=[dict(name='SqMain', kind='square', t=.54, h=10.0, r0=.18, rake=.02, course=7.6, drop=6.6, sh=3, gap=.5)]),
        palette=dict(paint=(.42, .12, .08), oak=(.58, .43, .275), tar=(.24, .18, .13)), mounts=[], port=.33, lap=.034, strakes='tttoooWo', upper='oo', posts=((.45, .3), None), hatch=(2.35, 1.5, 1.0), barrels=[(-1.52, 1.25), (-1.52, 1.90), (1.52, 1.90), (-1.45, 3.1)], sacks=(1.4, 3.1), chests=[(1.42, -2.7)], coils=[(.0, 5.25), (-1.0, -3.7)], anchors=[(-.55, 4.7, -.4)],
        oars={q: [-1.60, 1.0] for q in (1, -1)}, belay=dict(SqMain=(-3.9, -1.55)), crew=[('haul', .45, -.05, 0), ('lookout', .0, 5.75, 0), ('carry', .75, -3.4, None, .85, 1.0)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.94,
        wounds=[(1, 1, 1, 3, -2.8, -1.9), (1, -1, 1, 3, 2.3, 3.2), (2, 1, 1, 3, 2.4, 3.3), (2, -1, 1, 3, -3.0, -2.1), (2, 1, 5, 6, -.9, -.2), (2, -1, 5, 6, .3, 1.0)], deckwounds=[(2, .0, -2.6, .26, .45)]),
    'femboring': dict(  # the fembøring of Nordland, the longship's grandchild: lapped planks, tall slender stems, a little cabin abaft her mast
        spec=dict(aft=[(.13, .02)], drise=.24, sharp=2.1, stern_w=.03, rake=.075, bow_rise=1.05, stern_rise=.95, tiller=1.35, masts=[dict(name='SqMain', kind='square', t=.53, h=9.5, r0=.14, rake=.02, course=6.8, drop=5.8, sh=2)]),
        palette=dict(paint=(.10, .22, .20), paint2=(.78, .73, .61), oak=(.60, .45, .285), tar=(.21, .158, .118)), mounts=[], port=.33, lap=.034, strakes='ttoooq', upper='o', posts=((1.55, .45), (1.45, .45)), oars={q: [-1.55, -.45, 1.30, 2.40, 3.45] for q in (1, -1)}, thwarts=True, vaults=[dict(y0=-3.75, y1=-2.05, w=.78, h=1.16, door=.88)], barrels=[], baskets=[(.0, -.45)], coils=[(.0, 4.9)],
        belay=dict(SqMain=(-4.1, -1.5)), crew=[('lookout', .0, 5.15, 0), ('haul', .15, -.05, 0)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.94,
        wounds=[(1, 1, 1, 2, -2.0, -1.2), (1, -1, 1, 2, 1.2, 2.0), (2, 1, 1, 2, 2.2, 3.0), (2, -1, 1, 2, -3.3, -2.5)], deckwounds=[]),
    'itaomachip': dict(  # the Ainu's itaomachip: a hollowed trunk with sewn planks set up on it, a sail of matting, a steering oar
        spec=dict(aft=[(.12, .02)], drise=.18, sharp=2.0, stern_w=.05, rake=.085, rake2=.06, bow_rise=.75, stern_rise=.6, tiller=1.2, sail_cloth='mat', masts=[dict(name='SqMain', kind='square', t=.56, h=7.0, r0=.11, rake=.02, course=4.7, drop=4.3, sh=2, gap=.45)]),
        palette=dict(paint=(.34, .12, .075), paint2=(.13, .10, .085), oak=(.58, .44, .29), tar=(.30, .22, .155)), mounts=[], port=.33, strakes='tttpq', upper='o', sewn=True, posts=((.55, .2), (.35, .2)), oars={q: [-2.75, -1.35, 1.45] for q in (1, -1)}, thwarts=True, barrels=[(.0, 3.05)], sacks=(.18, -3.65), baskets=[(-.30, .15)], coils=[(.05, 3.75)], qrudder=(1, -4.05),
        belay=dict(SqMain=(-3.4, -1.1)), crew=[('lookout', .0, 4.15, 0), ('haul', .15, .25, 0)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.94,
        wounds=[(1, 1, 1, 2, -1.7, -1.0), (1, -1, 1, 2, .7, 1.4), (2, 1, 1, 2, 1.8, 2.5), (2, -1, 1, 2, -2.8, -2.1)], deckwounds=[]),
    # ---- Stage 2.05: the Indian Ocean and the Nile
    'sambuk': dict(  # the sambuk of the Red Sea: a long raking stem, a square carved stern, two great lateens, two guns a side; white below, blue about her poop
        spec=dict(aft=[(.21, 1.1)], rake=.135, bow_p=1.9, bow_rise=1.05, tiller=2.2, masts=[dict(name='Main', kind='lateen', t=.60, h=14.0, r0=.24, rake=.16, yard=18.5, sh=3, sheet=-5.2), dict(name='Mizzen', kind='lateen', t=.24, h=8.6, r0=.15, rake=.10, yard=9.5, sh=2)]),
        palette=dict(paint=(.08, .27, .36), paint2=(.80, .76, .66), oak=(.56, .39, .23), tar=(.70, .66, .57)), mounts=[(1, -2.75), (-1, -1.70), (1, 3.15), (-1, 4.20)], port=.33, strakes='ttttWoWoo', upper='opqpo', hatch=(.05, 1.6, 1.2), jars=[(-1.95, .3), (-1.95, .85), (-1.95, 1.4), (1.95, 1.0), (1.95, 1.55)], barrels=[], sacks=(1.75, -.7), chests=[(-1.7, -4.3)], coils=[(.0, 7.1), (-1.3, -6.6)], ladder=1.35, belay={},
        crew=[('haul', .45, 1.35, 0), ('lookout', .0, 7.75, 0), ('carry', .95, -4.9, None, 1.15, 2.1), ('coil', -1.0, -6.4, 180)], fenders=(), nocat=True, anchors=[(-.55, 6.6, -.4)], bitts=5.95, hawse=.94,
        wounds=[(1, 1, 5, 6, -1.6, -.7), (1, -1, 1, 3, .4, 1.4), (2, 1, 1, 3, .8, 1.8), (2, -1, 5, 6, 2.2, 3.1), (2, 1, 7, 8, .9, 1.6), (2, -1, 7, 8, -.3, .4), (2, 1, 11, 12, -8.0, -7.2)], deckwounds=[(2, .1, -3.0, .30, .5)]),
    'mtepe': dict(  # the mtepe of Lamu: not a nail in her, sewn from end to end, a proud camel's neck of a stem, a square sail of matting, a thatched shelter
        spec=dict(aft=[(.15, .02)], drise=.34, sharp=2.1, stern_w=.03, rake=.115, rake2=.075, bow_rise=1.05, stern_rise=.85, sail_cloth='mat', tiller=1.65, masts=[dict(name='SqMain', kind='square', t=.56, h=9.6, r0=.18, rake=.04, course=7.6, drop=6.6, sh=3, gap=.5)]),
        palette=dict(paint=(.42, .13, .08), paint2=(.76, .70, .57), oak=(.50, .35, .21), tar=(.24, .165, .11)), mounts=[], port=.33, strakes='tttooopq', upper='o', sewn=True, posts=((1.65, 1.25, 'ball'), (.55, .3)), eyes=(.93, .34, .15), vaults=[dict(y0=-4.05, y1=-1.75, w=1.12, h=.62, kind='thatch', shape='gable', wall=.62, back=False, front=False, over=.12)],
        jars=[(-1.55, 1.1), (-1.55, 1.65), (1.55, 1.3)], sacks=(1.35, 2.6), barrels=[], chests=[(-1.35, 2.7)], coils=[(.0, 4.6)], belay=dict(SqMain=(-4.35, -1.6)), crew=[('haul', .45, .30, 0), ('lookout', .0, 5.15, 0), ('coil', .55, 3.9, 180)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.94,
        wounds=[(1, 1, 1, 3, -2.2, -1.4), (1, -1, 1, 3, 1.8, 2.6), (2, 1, 1, 3, 2.4, 3.2), (2, -1, 1, 3, -3.0, -2.2), (2, 1, 5, 5, -.8, -.1), (2, -1, 5, 5, .2, .9)], deckwounds=[]),
    'dhoni': dict(  # the dhoni of the Maldives: coconut timber sewn with coir, a light sweet hull, and the prow that curves up like a new moon
        spec=dict(aft=[(.14, .02)], drise=.24, sharp=2.1, stern_w=.04, rake=.085, rake2=.05, bow_rise=1.15, stern_rise=.55, sail_cloth='mat', tiller=1.45, masts=[dict(name='SqMain', kind='square', t=.57, h=8.2, r0=.14, rake=.03, course=6.0, drop=5.4, sh=2)]),
        palette=dict(paint=(.09, .33, .36), paint2=(.82, .78, .68), oak=(.62, .46, .29), tar=(.27, .19, .125)), mounts=[], port=.33, strakes='ttooqp', upper='o', sewn=True, posts=((2.05, 1.35, 'ball'), (.40, .2)), jars=[(-1.05, -1.5), (1.05, -1.7)], sacks=(.95, 1.9), barrels=[], baskets=[(-.95, 1.7), (-.90, 2.35)], coils=[(.0, 3.9)],
        belay=dict(SqMain=(-3.9, -1.4)), crew=[('haul', .40, .25, 0), ('lookout', .0, 4.55, 0)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.94,
        wounds=[(1, 1, 1, 2, -2.0, -1.2), (1, -1, 1, 2, 1.2, 2.0), (2, 1, 1, 2, 2.1, 2.9), (2, -1, 1, 2, -2.8, -2.0)], deckwounds=[]),
    'parao': dict(  # the parao of Malabar: the Zamorin's war boat, nine oars a side, small guns in her bow on two stages, a thatched shelter aft
        spec=dict(aft=[(.13, .30)], fore=[], sharp=2.0, stern_w=.05, rake=.05, tiller=1.5, bow_rise=.50, stern_rise=.55, masts=[dict(name='Main', kind='lateen', t=.565, h=9.8, r0=.14, rake=.08, yard=12.0, sh=2, gap=.5, sheet=-5.4)]),
        palette=dict(paint=(.52, .24, .06), paint2=(.42, .07, .055), oak=(.56, .40, .245), tar=(.20, .145, .105)), mounts=[], port=.33, strakes='tWqpo', upper='q', corsia=(.40, .22), apostis=.55, apto=True, posts=((.95, 1.0, 'ball'), (1.45, 1.0, 'ball')), eyes=(.955, .30, .12), tilt=1.0,
        bow=dict(y=8.35, len=2.95, w=1.80, n=(3, 3), gap=1.03, up=1.24), oars={q: [round(-5.55 + 1.12 * k, 2) for k in range(9)] for q in (1, -1)}, vaults=[dict(y0=-7.9, y1=-6.45, w=.92, h=.55, kind='thatch', shape='gable', wall=1.92, back=False, front=False, over=.15)], barrels=[], coils=[(.40, -6.35)], belay={},
        crew=[('lookout', .30, 5.95, 0), ('haul', .02, .75, 0), ('idle', -.30, -6.55, 180)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.95, helm=.27,
        wounds=[(1, 1, 1, 2, -1.7, -.9), (1, -1, 1, 2, 1.6, 2.4), (2, 1, 1, 2, 2.7, 3.5), (2, -1, 1, 2, -3.9, -3.1), (2, 1, 3, 4, -.7, .0), (2, -1, 3, 4, .9, 1.6)], deckwounds=[]),
    'djerm': dict(  # the djerm of the Nile: broad and shallow, her bow swept up against the bank, two enormous lateens, a cargo of grain and jars under a mat roof
        spec=dict(aft=[(.16, .55)], rake=.10, bow_p=2.6, bow_rise=1.15, stern_rise=.55, stern_w=.42, tiller=2.1, masts=[dict(name='Main', kind='lateen', t=.62, h=13.4, r0=.22, rake=.10, yard=18.0, sh=3, sheet=-3.4), dict(name='Mizzen', kind='lateen', t=.26, h=9.4, r0=.16, rake=.07, yard=10.5, sh=2)]),
        palette=dict(paint=(.10, .32, .36), paint2=(.74, .50, .17), oak=(.62, .46, .28), tar=(.30, .215, .145)), mounts=[], port=.33, strakes='tttWpqoo', upper='pq', posts=((.75, .55), None), vaults=[dict(y0=-2.75, y1=-.75, w=1.35, h=.95, kind='thatch', shape='round', wall=.25, back=False, front=False)],
        jars=[(-2.15, .1), (-2.15, .65), (-2.15, 1.2), (-2.15, 1.75), (2.15, .1), (2.15, .65), (2.15, 3.3), (2.12, 3.85)], sacks=(-2.0, 3.5), barrels=[], chests=[(1.9, -4.6)], coils=[(.0, 6.2), (-1.2, -7.0)], belay={}, crew=[('haul', .45, 1.65, 0), ('lookout', .0, 6.9, 0), ('carry', 1.65, -3.9, None, 1.55, 2.6), ('coil', -1.0, -6.6, 180)], fenders=(), nocat=True, bitts=5.4, nolights=True, hawse=.94,
        wounds=[(1, 1, 1, 2, -1.8, -.8), (1, -1, 1, 2, 2.4, 3.4), (2, 1, 1, 2, 3.0, 4.0), (2, -1, 1, 2, -3.9, -2.9), (2, 1, 4, 5, .8, 1.6), (2, -1, 4, 5, -.3, .5)], deckwounds=[(2, .0, 4.3, .30, .5)]),
    # ---- Stage 2.06: South-East Asia. Sails hung aslant, rudders on both quarters, floats of bamboo
    'lancaran': dict(  # the lancaran of Malacca: a lean oared warship, two tanja sails of matting, a rudder on either quarter, her guns on two stages in the bow
        spec=dict(aft=[(.13, .42)], fore=[], sharp=2.1, stern_w=.05, rake=.05, bow_rise=.55, stern_rise=.75, tiller=1.6, sail_cloth='mat', masts=[dict(name='SqMain', kind='square', t=.52, h=10.6, r0=.16, rake=.07, course=6.6, drop=6.0, cant=.32, sh=2), dict(name='SqFore', kind='square', t=.745, h=8.8, r0=.13, rake=.10, course=4.6, drop=4.4, cant=.32, sh=2)]),
        palette=dict(paint=(.45, .08, .055), paint2=(.10, .082, .07), oak=(.56, .39, .235), tar=(.18, .125, .09)), mounts=[], port=.33, strakes='tWpqo', upper='pq', corsia=(.44, .24), apostis=.56, apto=True, posts=((1.0, 1.1, 'ball'), (1.7, 1.15, 'ball')), eyes=(.955, .32, .13), qrudder=(1, -8.25, True), over=.6,
        bow=dict(y=9.25, len=2.95, w=1.80, n=(3, 3), gap=1.03, up=1.24), oars={q: [round(-6.35 + 1.14 * k, 2) for k in range(10)] for q in (1, -1)}, vaults=[dict(y0=-9.0, y1=-7.55, w=1.02, h=.58, kind='thatch', shape='gable', wall=1.95, back=False, front=False, over=.15)], barrels=[], coils=[(.55, -7.2)], belay=dict(SqMain=(-5.3, -2.5), SqFore=(-.9, 2.3)),
        crew=[('lookout', .30, 6.85, 0), ('haul', .02, -.15, 0), ('idle', -.35, -7.45, 180)], fenders=(), nocat=True, bitts=None, nolights=True, nopins=True, hawse=.95,
        wounds=[(1, 1, 1, 2, -2.0, -1.1), (1, -1, 1, 2, 1.9, 2.8), (2, 1, 1, 2, 3.1, 4.0), (2, -1, 1, 2, -4.5, -3.6), (2, 1, 3, 4, -.8, -.1), (2, -1, 3, 4, 1.0, 1.8)], deckwounds=[]),
    'jong': dict(  # the jong of Java: a mountain of a merchantman, plank upon plank and no frames to speak of, three great tanja sails, two quarter rudders, a thatched house on her deck
        spec=dict(aft=[(.17, 1.45)], fore=[], sharp=2.7, stern_w=.05, aft_w=.46, bow_p=2.5, rake=.07, rake2=.05, bow_rise=1.35, stern_rise=1.0, tiller=2.6, sail_cloth='mat', bulwark=.75, masts=[dict(name='SqMain', kind='square', t=.53, h=20.0, r0=.36, rake=.05, course=13.0, drop=11.0, cant=.30, sh=4), dict(name='SqFore', kind='square', t=.80, h=15.5, r0=.27, rake=.10, course=9.2, drop=8.2, cant=.30, sh=3), dict(name='SqMizzen', kind='square', t=.225, h=12.4, r0=.21, rake=.04, course=7.0, drop=6.2, cant=.30, sh=2)]),
        palette=dict(paint=(.40, .11, .06), paint2=(.76, .68, .50), oak=(.50, .345, .205), tar=(.20, .14, .10)), mounts=[(1, 4.10), (-1, 4.10)], port=.37, open=3, strakes='tttttooWooWoo', upper='oWpqpo', posts=((.8, .6), None), qrudder=(1, -12.4, True), blade=.75, eyes=(.94, .62, .26), hatch=(6.45, 2.0, 1.5), vaults=[dict(y0=-7.6, y1=-2.2, w=2.3, h=1.15, kind='thatch', shape='gable', wall=1.55, over=.3, back=False, front=False)],
        jars=[(-3.75, .2), (-3.75, .75), (-3.75, 1.3), (-3.75, 1.85), (3.75, .2), (3.75, .75), (3.72, 6.3), (3.70, 6.85), (-3.70, 6.6)], sacks=(3.5, 1.7), barrels=[], chests=[(-1.35, -4.0), (-1.35, -5.2), (1.35, -4.6)], hearth=(-2.3, 8.35), coils=[(.9, 11.6), (-2.0, -11.8), (3.2, -9.6)], anchors=[(-1.2, 11.4, -.4)], ladder=1.9,
        belay=dict(SqMain=(-6.6, -3.4), SqFore=(1.4, 5.6), SqMizzen=(-15.2, -11.9)), crew=[('haul', .75, .15, 0), ('lookout', .0, 13.4, 0), ('carry', 3.1, -8.6, None, 2.6, 3.0), ('coil', -1.6, -11.2, 180), ('idle', -2.9, 3.0, 90), ('repair', 3.2, 7.6, -90)], fenders=(), nocat=True, bitts=11.0, nolights=True, hawse=.955,
        wounds=[(1, 1, 5, 6, -5.0, -3.8), (1, -1, 2, 4, 1.4, 2.6), (2, 1, 2, 4, 5.4, 6.8), (2, -1, 5, 6, -7.2, -6.0), (2, 1, 11, 12, 1.6, 2.6), (2, -1, 11, 12, -1.6, -.6), (2, 1, 14, 16, -14.4, -13.4)], deckwounds=[(2, .1, 2.6, .36, .6)]),
    'ghe': dict(  # the ghe of Dai Viet and Champa: long and low, black and red lacquer, twelve oars a side, an eye on either bow, a sail of matting
        spec=dict(aft=[(.12, .36)], fore=[], sharp=2.1, stern_w=.05, rake=.055, bow_rise=.55, stern_rise=.85, tiller=1.6, sail_cloth='mat', masts=[dict(name='SqMain', kind='square', t=.575, h=9.6, r0=.14, rake=.05, course=5.8, drop=5.4, cant=.16, sh=2)]),
        palette=dict(paint=(.47, .055, .04), paint2=(.075, .062, .058), oak=(.55, .385, .235), tar=(.13, .095, .075)), mounts=[], port=.33, strakes='tWqpq', upper='p', corsia=(.42, .22), apostis=.56, apto=True, posts=((1.0, .85, 'ball'), (1.75, 1.2, 'ball')), eyes=(.95, .33, .16), over=.6, tilt=1.0,
        bow=dict(y=9.25, len=2.95, w=1.80, n=(3, 3), gap=1.03, up=1.24), oars={q: [round(-6.7 + 1.0 * k, 2) for k in range(12)] for q in (1, -1)}, vaults=[dict(y0=-9.0, y1=-7.65, w=.92, h=.52, kind='thatch', shape='round', wall=1.80, back=False, front=False, over=.10)], barrels=[], coils=[(.42, -7.35)], belay=dict(SqMain=(-4.4, -1.2)),
        crew=[('lookout', .30, 6.85, 0), ('haul', .02, .95, 0), ('idle', -.30, -7.55, 180)], fenders=(), nocat=True, bitts=None, nolights=True, nopins=True, hawse=.95, helm=.27,
        wounds=[(1, 1, 1, 2, -2.0, -1.1), (1, -1, 1, 2, 1.9, 2.8), (2, 1, 1, 2, 3.1, 4.0), (2, -1, 1, 2, -4.5, -3.6), (2, 1, 3, 4, -.8, -.1), (2, -1, 3, 4, 1.0, 1.8)], deckwounds=[]),
    'korakora': dict(  # the kora-kora of the Moluccas: a serpent's head and tail swept up out of the water, floats of bamboo, paddlers on the walkways beside her
        spec=dict(aft=[(.11, .02)], drise=.24, fore=[], sharp=2.0, stern_w=.05, rake=.06, bow_rise=.60, stern_rise=.70, tiller=1.4, sail_cloth='mat', masts=[dict(name='SqMain', kind='square', t=.555, h=8.8, r0=.12, rake=.06, course=5.4, drop=5.0, cant=.32, sh=2, gap=.45)]),
        palette=dict(paint=(.50, .075, .05), paint2=(.80, .72, .52), oak=(.58, .43, .27), tar=(.19, .135, .10)), mounts=[], port=.33, strakes='tqpqo', upper='o', posts=((2.5, 1.5), (2.5, 1.7)), naga=1.0, eyes=None, outrigger=dict(booms=(-4.6, -1.6, 2.4, 4.9), off=3.5, gallery=(1.42, 2.36), past=2.0), qrudder=(1, -8.15), over=.4,
        bow=dict(y=10.15, len=2.95, w=1.29, n=(2, 2), gap=1.03, up=1.24), oars={q: [round(-5.0 + 1.0 * k, 2) for k in range(10)] for q in (1, -1)}, barrels=[], jars=[(-.80, -2.9), (.80, -2.9), (-.80, 4.2)], chests=[(.0, -6.6)], coils=[(.40, 4.6)], sacks=(.55, 3.0), belay=dict(SqMain=(-4.2, -.8)),
        crew=[('lookout', .0, 6.45, 0), ('haul', .25, .95, 0), ('idle', -.25, -5.6, 180)], fenders=(), nocat=True, bitts=None, nolights=True, nopins=True, hawse=.95,
        wounds=[(1, 1, 1, 2, -2.0, -1.2), (1, -1, 1, 2, 1.7, 2.5), (2, 1, 1, 2, 3.0, 3.8), (2, -1, 1, 2, -4.2, -3.4)], deckwounds=[]),
    'karakoa': dict(  # the karakoa of the Visayas: a crescent of a hull, shields along her galleries, two tanja sails, a datu's shelter aft
        spec=dict(aft=[(.13, .02)], drise=.28, fore=[], sharp=2.0, stern_w=.05, rake=.065, bow_rise=.75, stern_rise=.85, tiller=1.5, sail_cloth='mat', masts=[dict(name='SqMain', kind='square', t=.49, h=9.6, r0=.13, rake=.05, course=5.8, drop=5.4, cant=.32, sh=2, gap=.45), dict(name='SqFore', kind='square', t=.71, h=8.0, r0=.11, rake=.08, course=4.2, drop=4.0, cant=.32, sh=2, gap=.45)]),
        palette=dict(paint=(.14, .22, .30), paint2=(.72, .47, .13), oak=(.56, .41, .255), tar=(.19, .135, .10)), mounts=[], port=.33, strakes='ttopq', upper='o', posts=((2.3, 1.35), (2.4, 1.5)), naga=1.1, outrigger=dict(booms=(-5.4, -2.0, 1.4, 4.8), off=3.4, gallery=(1.62, 2.58), past=2.1, shields=True), qrudder=(1, -8.9, True), over=.4,
        bow=dict(y=11.1, len=2.95, w=1.80, n=(3, 3), gap=1.03, up=1.24), oars={q: [round(-5.7 + 1.0 * k, 2) for k in range(11)] for q in (1, -1)}, vaults=[dict(y0=-10.0, y1=-8.35, w=.98, h=.60, kind='thatch', shape='gable', wall=1.95, back=False, front=False, over=.15)], barrels=[], jars=[(-.95, -3.3), (.95, -3.3), (.95, 2.0)], chests=[(-.85, -7.6)], coils=[(.40, 6.0)], sacks=(-.80, 1.7), belay=dict(SqMain=(-6.2, -3.2), SqFore=(-1.6, 2.0)),
        crew=[('lookout', .30, 8.65, 0), ('haul', .25, -.65, 0), ('idle', -.25, -6.4, 180)], fenders=(), nocat=True, bitts=None, nolights=True, nopins=True, hawse=.95,
        wounds=[(1, 1, 1, 2, -2.4, -1.5), (1, -1, 1, 2, 2.0, 2.9), (2, 1, 1, 2, 3.4, 4.3), (2, -1, 1, 2, -4.9, -4.0)], deckwounds=[]),
    'balangay': dict(  # the balangay of the Philippines and Sulu: planks pegged edge to edge on a keel, high ends, one tanja sail, a low thatched house
        spec=dict(aft=[(.13, .02)], drise=.30, sharp=2.2, stern_w=.04, rake=.075, bow_rise=1.05, stern_rise=1.0, tiller=1.6, sail_cloth='mat', masts=[dict(name='SqMain', kind='square', t=.53, h=10.6, r0=.16, rake=.05, course=7.0, drop=6.4, cant=.32, sh=3, gap=.45)]),
        palette=dict(paint=(.42, .12, .07), paint2=(.70, .52, .22), oak=(.55, .395, .245), tar=(.23, .165, .115)), mounts=[(1, 1.75), (-1, 2.80)], port=.33, strakes='tttooWo', upper='o', posts=((1.35, .9, 'ball'), (1.35, .95, 'ball')), eyes=(.93, .36, .15), qrudder=(1, -6.35, True), vaults=[dict(y0=-4.7, y1=-2.2, w=.98, h=.66, kind='thatch', shape='gable', wall=.55, back=False, front=False, over=.15)],
        jars=[(-1.65, -.9), (-1.65, -.35), (1.65, -.9), (1.65, -.35)], sacks=(1.35, 4.0), barrels=[], chests=[(-1.35, 4.15)], coils=[(.0, 5.35)], belay=dict(SqMain=(-4.6, -1.9)), crew=[('haul', .45, .05, 0), ('lookout', .0, 6.05, 0), ('coil', .45, -1.2, 180)], fenders=(), nocat=True, bitts=None, nolights=True, hawse=.94,
        wounds=[(1, 1, 1, 3, -3.0, -2.1), (1, -1, 1, 3, .8, 1.7), (2, 1, 1, 3, 2.8, 3.6), (2, -1, 1, 3, -3.8, -2.9)], deckwounds=[]),

    # ---- Stage 2.07: China
    'wangkang': dict(  # the wangkang of Siam, Dai Viet and Ryukyu: a trader of the southern Chinese kind, her flat bow red, white-eyed, two sails of plaited bamboo, a mat roof over the waist
        spec=dict(bow_w=.40, bow_p=1.7, rake=.075, stern_w=.80, bow_rise=1.15, stern_rise=1.0, bulwark=.75, aft=[(.18, 1.25)], fore=[], tiller=2.3, masts=[dict(name='JMain', kind='junk', t=.53, h=16.5, r0=.27, rake=.0, w=8.6, drop=12.6, lead=.22, battens=7, peak=.18), dict(name='JFore', kind='junk', t=.825, h=11.6, r0=.19, rake=.04, w=6.0, drop=8.4, lead=.24, battens=6, peak=.18)]),
        palette=dict(paint=(.50, .10, .065), paint2=(.80, .765, .67), oak=(.54, .385, .23), tar=(.25, .18, .13), bottom=(.70, .67, .59)), mounts=[(1, -3.30), (-1, -2.25)], port=.33, strakes='tttWoopWoo', upper='opppo', prow=dict(paint=(4, 'paint'), horns=.75, hornkind='paint', beam=.5), eyes=(.945, .62, .27), jrudder=(1.55, .55), fret=True, nolights=True, windlass=9.9,
        vaults=[dict(y0=-6.6, y1=-4.35, w=1.7, h=.75, kind='thatch', wall=1.35, back=False, front=False, over=.15)], hatch=(-.85, 1.5, 1.1), jars=[(-2.95, -.7), (-2.95, -.15), (-2.95, .4), (2.95, 2.9), (2.95, 3.45)], sacks=(2.6, 1.0), barrels=[], chests=[(-2.7, 3.2)], hearth=(1.95, 5.2), coils=[(1.1, 8.6), (-1.7, -10.4), (-1.9, 4.9)], wanchors=[(-1.25, 8.0, .25)],
        ladder=1.5, belay={}, crew=[('haul', .75, .55, 0), ('lookout', .55, 10.75, 0), ('carry', 1.5, -3.9, None, 1.5, 3.9), ('coil', -1.2, -9.6, 180)], fenders=(), nocat=True, bitts=None, hawse=.95,
        wounds=[(1, 1, 4, 6, 2.0, 3.0), (1, -1, 1, 3, -5.0, -4.0), (2, 1, 1, 3, -1.6, -.4), (2, -1, 4, 6, 3.4, 4.6), (2, 1, 8, 9, 4.6, 5.4), (2, -1, 8, 9, .2, 1.0), (2, 1, 11, 13, -10.6, -9.8)], deckwounds=[(2, .1, 3.6, .34, .55)]),
    'fuchuan': dict(  # the fuchuan, Fujian's war junk: a deep hull, high at both ends and widening aft, a flat bow, a castle of two decks at the stern, bamboo palisades along her rails, eight guns
        spec=dict(bow_w=.44, bow_p=1.8, rake=.085, stern_w=.86, bow_rise=1.45, stern_rise=1.35, bulwark=.95, aft=[(.25, 2.05), (.115, 1.95)], fore=[(.875, .95)], tiller=2.7, masts=[dict(name='JMain', kind='junk', t=.535, h=23.5, r0=.40, rake=.0, w=10.0, drop=18.2, sheet=-7.10, lead=.22, battens=9, peak=.10), dict(name='JFore', kind='junk', t=.825, h=16.0, r0=.28, rake=.03, w=7.0, drop=11.8, lead=.24, battens=7, peak=.10), dict(name='JMizzen', kind='junk', t=.165, h=12.0, r0=.19, rake=.0, w=4.4, drop=7.2, lead=.26, battens=5, peak=.10)]),
        palette=dict(paint=(.50, .095, .06), paint2=(.10, .23, .17), oak=(.50, .35, .21), tar=(.215, .155, .115), bottom=(.74, .71, .63)), mounts=[(1, -2.55), (-1, -1.50), (1, 4.05), (-1, 5.10), (1, -5.20), (-1, -4.15), (1, 7.05), (-1, 8.10)], port=.36, open=3, strakes='tttWooWoppWoo', upper='oWpppqo', poop='opppqo', fore='ppo',
        prow=dict(paint=(5, 'paint'), horns=1.05, hornkind='paint', beam=.7), eyes=(.948, 1.05, .34), jrudder=(1.95, .75), fret=True, nolights=True, clouds=True, bamboo=[(-14.6, -12.0), (-11.0, -7.7), (-6.6, 10.3)], windlass=12.9,
        hatch=(2.35, 1.9, .95), hatch2=(-.05, 1.6, .85), shot=[(3.6, 2.6), (-3.6, 3.6), (3.6, -3.9)], barrels=[(-3.6, .4), (-3.6, 1.0)], jars=[(3.6, .3), (3.6, .85), (-3.5, -6.6), (3.4, 8.6)], chests=[], coils=[(-1.6, 9.6), (-2.2, -9.0), (1.9, -13.2), (-1.4, 12.2)], wanchors=[(1.25, 9.2, -.15)],
        ladder=1.75, ladders=(1.45, 1.2), belay={}, crew=[('haul', .95, .75, 0), ('lookout', .7, 14.0, 0), ('carry', 2.35, -6.9, None, 2.35, 9.1), ('repair', 3.0, 5.6, -90), ('idle', -2.4, 2.4, 90), ('coil', -1.6, -9.4, 180), ('idle', 1.6, -12.7, 90)], fenders=(), nocat=True, bitts=None, hawse=.945,
        wounds=[(1, 1, 7, 9, 1.4, 2.6), (1, -1, 2, 5, -7.0, -5.8), (1, -1, 11, 12, 2.6, 3.5), (2, 1, 2, 5, -4.6, -3.2), (2, -1, 7, 9, 6.0, 7.2), (2, 1, 11, 12, .0, .9), (2, -1, 15, 17, -10.6, -9.4), (2, 1, 15, 17, -12.6, -11.6)], deckwounds=[(2, .3, 6.2, .36, .60)]),
    'shachuan': dict(  # the shachuan, the sand ship of the Yangtze: flat-bottomed, square at both ends, low and open, her two masts very tall, a leeboard on either side
        spec=dict(box=.34, flat=(.26, .66), D=1.05, bow_w=.56, bow_p=2.3, rake=.06, stern_w=.86, bow_rise=.75, stern_rise=.65, bulwark=.72, aft=[(.16, 1.05)], fore=[], tiller=2.6, masts=[dict(name='JMain', kind='junk', t=.53, h=21.0, r0=.35, rake=.0, w=9.2, drop=17.0, lead=.22, battens=9, peak=.08), dict(name='JFore', kind='junk', t=.82, h=15.5, r0=.25, rake=.03, w=6.6, drop=12.2, lead=.24, battens=7, peak=.08)]),
        palette=dict(paint=(.12, .14, .13), paint2=(.78, .74, .64), oak=(.575, .43, .265), tar=(.24, .18, .135), bottom=(.62, .58, .49)), mounts=[(1, -4.10), (-1, -3.05)], port=.33, strakes='ttWooqWppo', upper='oppo', prow=dict(horns=.0, beam=.9), eyes=(.955, .50, .23), jrudder=(1.8, .45), fret=True, nolights=True, leeboards=(3.4, 3.9), windlass=11.6,
        hatch=(-.90, 1.9, 1.2), hatch2=(4.15, 1.9, 1.3), vaults=[dict(y0=-13.0, y1=-10.7, w=1.8, h=.70, kind='thatch', wall=1.95, back=False, front=False, over=.15)], bales=[(-2.6, -6.6, 3), (2.6, -6.7, 3), (-2.6, 2.0, 2), (2.6, 6.2, 2)], jars=[(-3.2, 5.6), (-3.2, 6.15), (3.25, .3), (3.25, .85)], sacks=(2.9, 2.6), barrels=[], hearth=(-2.0, 7.7), coils=[(1.5, 9.9), (-1.8, -9.9)], wanchors=[(-1.5, 10.0, .2), (1.9, 10.6, -.2)],
        ladder=1.6, belay={}, crew=[('haul', .85, .55, 0), ('lookout', .8, 12.6, 0), ('carry', 1.45, -5.3, None, 1.45, 6.6), ('coil', -1.5, -10.6, 180), ('idle', -2.6, -1.4, 90)], fenders=(), nocat=True, bitts=None, hawse=.95,
        wounds=[(1, 1, 3, 5, 5.0, 6.2), (1, -1, 1, 3, -6.4, -5.2), (2, 1, 1, 3, -2.2, -.9), (2, -1, 3, 5, 5.4, 6.6), (2, 1, 8, 9, -.4, .5), (2, -1, 8, 9, 3.4, 4.3), (2, 1, 11, 12, -12.0, -11.1)], deckwounds=[(2, -.2, 2.3, .34, .5)]),
    # ---- Stage 2.08: Korea
    'maengseon': dict(  # the maengseon of the Joseon navy: a flat-bottomed Korean hull pegged together without a nail, great planks stood on end across her bow, beams through her sides, eight oars a side, cotton sails
        spec=dict(box=.32, flat=(.26, .62), D=1.0, bow_w=.56, bow_p=2.4, rake=.085, stern_w=.80, bow_rise=1.05, stern_rise=.85, bulwark=.62, aft=[(.15, .85)], fore=[], tiller=2.1, sail_cloth='cotton', masts=[dict(name='JMain', kind='junk', t=.54, h=13.6, r0=.25, rake=.0, w=7.2, drop=10.8, sheet=-6.68, lead=.22, battens=7, peak=.07), dict(name='JFore', kind='junk', t=.83, h=10.0, r0=.18, rake=.03, w=4.8, drop=7.4, lead=.24, battens=5, peak=.07)]),
        palette=dict(paint=(.38, .13, .085), paint2=(.13, .27, .22), oak=(.60, .455, .29), tar=(.47, .35, .225), timber=(.40, .285, .185), bottom=(.44, .36, .26)), mounts=[(1, -5.70), (-1, -4.62), (1, 3.10), (-1, 4.18)], port=.33, lap=.045, strakes='tttooooo', upper='oooo', prow=dict(up=True, horns=0, beam=.7), jrudder=(1.5, .5), fret=True, nolights=True, oars={q: [-3.85, -2.80, -1.75, -.70, .35, 1.40, 5.10, 6.15] for q in (1, -1)},
        beams=(-6.4, -3.4, -.2, 2.2, 5.0, 7.2), shelves=[dict(y0=-3.95, y1=2.20, out=.34, up=.38, wall=.62, floor=False, boards=.42)], barrels=[], jars=[(-.35, -4.0)], chests=[], sacks=(.55, 5.2), coils=[(.45, 7.9), (-1.6, -8.9)], shot=[(.55, -3.9)], wanchors=[(-.85, 7.95, .1)],
        ladder=1.25, belay={}, crew=[('haul', .60, .35, 0), ('lookout', .35, 9.2, 0), ('idle', .0, -1.6, 180), ('coil', -1.2, -8.4, 180)], fenders=(), nocat=True, bitts=None, hawse=.95,
        wounds=[(1, 1, 3, 5, -2.2, -1.2), (1, -1, 1, 3, 2.4, 3.5), (2, 1, 1, 3, 3.9, 5.0), (2, -1, 3, 5, -3.4, -2.3), (2, 1, 9, 10, -9.0, -8.2)], deckwounds=[(2, .2, 2.3, .28, .45)]),
    'jounseon': dict(  # the joun-seon, the tax-rice ship of Joseon: the same pegged hull, broader and plain, deep in bales of rice, two sails of rush matting
        spec=dict(box=.30, flat=(.26, .64), D=1.2, bow_w=.60, bow_p=2.4, rake=.08, stern_w=.82, bow_rise=.95, stern_rise=.80, bulwark=.70, aft=[(.14, .85)], fore=[], tiller=2.3, sail_cloth='rush', masts=[dict(name='JMain', kind='junk', t=.535, h=16.0, r0=.29, rake=.0, w=8.0, drop=12.2, lead=.22, battens=8, peak=.07), dict(name='JFore', kind='junk', t=.815, h=11.6, r0=.21, rake=.03, w=5.6, drop=8.6, lead=.24, battens=6, peak=.07)]),
        palette=dict(paint=(.33, .22, .13), oak=(.62, .48, .31), tar=(.50, .375, .245), timber=(.42, .30, .195), bottom=(.45, .37, .27)), mounts=[], port=.33, lap=.05, strakes='tttooooo', upper='oooo', prow=dict(horns=0, beam=.9), jrudder=(1.6, .5), fret=True, nolights=True, beams=(-7.2, -4.6, -1.6, 1.8, 4.6, 7.6), windlass=9.2,
        vaults=[dict(y0=-6.4, y1=-3.3, w=2.2, h=.85, kind='thatch', wall=1.45, back=False, front=False, over=.2)], hatch=(-.85, 1.5, 1.0), bales=[(-2.55, -1.3, 3), (2.55, -1.2, 3), (-1.0, -5.6, 2), (-2.5, 3.0, 3), (2.5, 3.2, 3), (1.0, 3.3, 2)], jars=[(2.85, 5.4), (2.85, 5.95), (-2.9, .9)], barrels=[], hearth=(-1.6, 5.8), coils=[(1.4, 7.9), (-1.7, -9.7)], wanchors=[(-1.2, 7.95, .15)],
        ladder=1.4, belay={}, crew=[('haul', .75, .30, 0), ('lookout', .6, 10.0, 0), ('carry', 1.35, -2.9, None, 1.7, 5.0), ('idle', -1.5, -8.9, 180)], fenders=(), nocat=True, bitts=None, hawse=.95,
        wounds=[(1, 1, 3, 5, 2.0, 3.1), (1, -1, 1, 3, -4.0, -2.9), (2, 1, 1, 3, -3.4, -2.2), (2, -1, 3, 5, 2.6, 3.7), (2, 1, 7, 7, 4.9, 5.7), (2, -1, 7, 7, 4.2, 5.0), (2, -1, 9, 10, -10.0, -9.2)], deckwounds=[(2, .1, 2.2, .30, .45)]),
    # ---- Stage 2.09: Japan
    'kenminsen': dict(  # the kenminsen, a great ship hired for the shogun's embassies to Ming: a hull of broad boards on a flat keel-plank, a tall black stem, two sails of straw matting, a cabin for the envoys, walkways out over her sides
        spec=dict(box=.44, flat=(.24, .56), D=1.45, bow_p=1.9, rake=.10, stern_w=.78, bow_rise=1.75, stern_rise=1.05, bulwark=.75, aft=[(.17, 1.35)], fore=[], tiller=2.5, sail_cloth='mat', masts=[dict(name='SqMain', kind='square', t=.525, h=16.5, r0=.34, rake=.0, course=10.4, drop=10.0, bare=(-8.6, -10.4)), dict(name='SqFore', kind='square', t=.835, h=10.6, r0=.19, rake=.05, course=5.6, drop=5.4, bare=(3.4,))]),
        palette=dict(paint=(.085, .07, .06), paint2=(.42, .09, .07), oak=(.66, .52, .345), tar=(.40, .295, .19), timber=(.43, .31, .205), light=(.60, .47, .32), bottom=(.40, .33, .25)), mounts=[], port=.33, lap=.05, strakes='ttooopoo', upper='oopo', posts=((1.7, .05), None), jrudder=(1.75, .55), fret=True, nolights=True, beams=(-6.6, -3.0, .9, 4.6, 8.0),
        houses=[dict(y0=-7.0, y1=-3.2, w=2.0, wall=1.75, h=.72, door=1)], shelves=[dict(y0=-8.2, y1=6.2, out=.80, up=.10, rail=.55)], hatch=(1.95, 1.7, 1.1), bales=[(-2.6, 3.5, 3), (2.6, 3.4, 3)], chests=[(-2.75, -.2), (2.75, -.4), (2.75, .6)], jars=[(-2.95, .95), (-2.95, 1.5), (2.8, 5.3)], barrels=[], hearth=(1.4, 5.2), coils=[(-1.0, 7.1), (1.6, -11.0)], wanchors=[(.95, 9.95, -.1)], ladder=1.5,
        belay=dict(SqMain=(-5.4, -2.6), SqFore=(5.2, 6.8)), crew=[('haul', .75, .10, 0), ('lookout', -.5, 11.6, 0), ('carry', -1.7, -2.4, None, -1.5, 6.0), ('coil', -1.6, -10.9, 180), ('idle', 1.8, -1.6, 90)], fenders=(), nocat=True, bitts=None, hawse=.955,
        wounds=[(1, 1, 4, 5, 2.0, 3.1), (1, -1, 1, 3, -4.0, -2.9), (2, 1, 1, 3, -2.6, -1.4), (2, -1, 4, 5, 2.6, 3.7), (2, 1, 9, 10, -11.6, -10.7)], deckwounds=[(2, .3, 3.9, .32, .5)]),
    'sekibune': dict(  # the sekibune of the sea-lords: long, narrow and sharp, her rowers behind a wall of planks pierced for bowmen, a curtain in indigo and white along it, a roof over the helm
        spec=dict(box=.50, flat=(.24, .55), bow_p=1.7, rake=.115, stern_w=.62, bow_rise=1.55, stern_rise=.85, bulwark=.42, aft=[(.135, .70)], fore=[], tiller=1.9, sail_cloth='mat', masts=[dict(name='SqMain', kind='square', t=.525, h=11.0, r0=.20, rake=.0, course=6.8, drop=6.6, bare=(-7.6,))]),
        palette=dict(paint=(.09, .13, .25), paint2=(.82, .79, .71), oak=(.63, .49, .32), tar=(.11, .09, .075), timber=(.33, .235, .155), light=(.60, .47, .32), bottom=(.38, .31, .23)), mounts=[], port=.33, lap=.035, strakes='ttotooo', upper='too', posts=((2.0, .10), None), jrudder=(1.15, .40), fret=True, nolights=True, oars={q: [round(-7.20 + 1.0 * k, 2) for k in range(14)] for q in (1, -1)},
        shelves=[dict(y0=-7.95, y1=7.05, out=.42, up=.36, wall=1.02, floor=False, maku=True, ends='fore')], vaults=[dict(y0=-10.5, y1=-8.35, w=1.15, h=.42, kind='light', shape='gable', wall=1.98, back=False, front=False, over=.12)], chests=[(.0, -4.7)], barrels=[], jars=[], sacks=(.05, 3.6), coils=[(.0, -2.0), (.45, 7.9)], wanchors=[], belay=dict(SqMain=(-3.4, -1.5)), over=.10,
        crew=[('lookout', .0, 8.9, 0), ('haul', .02, 1.35, 0), ('idle', .0, -6.2, 180)], fenders=(), nocat=True, bitts=None, hawse=.96,
        wounds=[(1, 1, 1, 3, -3.4, -2.4), (1, -1, 1, 3, 2.2, 3.2), (2, 1, 1, 3, 4.0, 5.0), (2, -1, 1, 3, -5.6, -4.5)], deckwounds=[]),
    'kobaya': dict(  # the kobaya, the sea-lords' scout: a slip of a boat, eight oars a side behind a low wall of planks, one small sail of matting
        spec=dict(box=.52, flat=(.24, .52), D=.62, bow_p=1.6, rake=.12, stern_w=.60, bow_rise=1.15, stern_rise=.55, bulwark=.40, aft=[(.11, .02)], fore=[], tiller=1.3, sail_cloth='mat', masts=[dict(name='SqMain', kind='square', t=.521, h=7.6, r0=.12, rake=.0, course=4.4, drop=4.3, bare=(-4.9,))]),
        palette=dict(paint=(.09, .13, .25), paint2=(.82, .79, .71), oak=(.64, .50, .33), tar=(.13, .105, .085), timber=(.34, .24, .16), light=(.60, .47, .32), bottom=(.38, .31, .23)), mounts=[], port=.33, lap=.03, strakes='tottoo', upper='o', posts=((1.35, .12), None), jrudder=(.85, .28), nolights=True, thwarts=True, oars={q: [round(-4.40 + .92 * k, 2) for k in range(8)] for q in (1, -1)},
        shelves=[dict(y0=-4.75, y1=3.25, out=.20, up=.34, wall=.50, floor=False, maku=True, dy=1.0)], barrels=[], coils=[(.0, 3.7)], belay=dict(SqMain=(-2.6, -1.1)), crew=[('lookout', .0, 4.75, 0), ('haul', .02, 1.20, 0)], fenders=(), nocat=True, bitts=None, hawse=.955,
        wounds=[(1, 1, 1, 2, -2.2, -1.4), (1, -1, 1, 2, 1.0, 1.8), (2, 1, 1, 2, 2.0, 2.8), (2, -1, 1, 2, -3.6, -2.8)], deckwounds=[]),
    # ---- Stage 2.20: ships that come after 1502 (the list in GUIDE.md). For now at Lisbon's yard only, free, to be tried
    'galleass': dict(  # the galleass (No. 98): Venice's answer of the 1530s and Lepanto's of 1571: a great galley's body, a round castle of guns in her bow, more under and on her poop, and guns between the benches all along her sides; twenty
        # oars a side with five men to each, three lateens. After the Venetian galleasses at Lepanto (some 47 to 50 m, about 40 guns with the light ones, Bragadin's and Duodo's) and Furttenbach's plate (1629)
        spec=dict(L=50.0, B=9.2, D=2.5, FB=1.95, bulwark=.36, bow_rise=.55, stern_rise=1.15, stern_w=.46, bow_p=1.6, rake=.03, castle=True, drise=1.95, aft=[(.186, 2.6)], fore=[], tiller=2.7, sail_cross='none', galley=True,
                  masts=[dict(name='Main', kind='lateen', t=.548, h=20.0, r0=.36, rake=.06, yard=30.0, ys=(1.38, .78, .18, -.42, -1.02), sheet=-11.6), dict(name='Fore', kind='lateen', t=.805, h=17.5, r0=.29, rake=.05, yard=21.0, sh=4, gap=.5, sheet=5.6), dict(name='Mizzen', kind='lateen', t=.232, h=14.0, r0=.24, rake=.05, yard=15.0, sh=3, gap=.5)]),
        palette=dict(paint=(.46, .075, .06), paint2=(.80, .765, .67), oak=(.57, .41, .255), tar=(.21, .155, .115), red=(.44, .10, .075)), port=.37, open=1,
        mounts=[(1, 2.18), (-1, 2.18), (1, -2.9), (-1, -2.9), (1, 7.26), (-1, 7.26), (1, -7.98), (-1, -7.98), (1, -11.82), (-1, -11.82), (1, 12.34), (-1, 12.34), (1, 16.18), (-1, 16.18), (1, -17.0, 'under'), (-1, -17.0, 'under'), (1, -18.95, 'under'), (-1, -18.95, 'under'), (1, -20.9, 'under'), (-1, -20.9, 'under'), (1, -22.85, 'under'), (-1, -22.85, 'under'), (1, -17.6, 'qdeck'), (-1, -18.75, 'qdeck'), (1, -19.9, 'qdeck'), (-1, -21.05, 'qdeck')],
        strakes='ttWpqWo', upper='ooooWpqpooo', corsia=(.62, .10), apostis=.95, apto=True, spur=3.4, wings=True, lantern=3, gilt='rose', reach=9.0, loom=True, bow=dict(tower=True, y=25.0, len=5.9, w=4.45, up=2.0, ahead=(0, 1.55, -1.55, 3.05, -3.05), yaw=(0, 4, 4, 9, 9), side=19.95),
        oars={q: [-14.72, -13.48, -10.88, -9.64, -7.04, -5.8, -4.56, -1.96, -0.72, 0.52, 3.12, 4.36, 5.6, 8.2, 9.44, 10.68, 13.28, 14.52, 17.12, 18.36] for q in (1, -1)}, barrels=[], shot=[], coils=[(.9, -23.0)], belay={},
        crew=[('lookout', .0, 21.4, 0), ('haul', .02, 1.0, 0), ('haul', .02, 13.6, 0), ('haul', .02, -14.6, 0), ('idle', -.9, -22.6, 180), ('idle', .9, -16.2, 0), ('carry', .0, -11.0, None, .0, .6), ('carry', .1, 5.0, None, .1, 12.0)], fenders=(), nocat=True, bitts=None, hawse=.95, nolights=True,
        wounds=[(1, 1, 1, 4, -5.4, -4.0), (1, -1, 1, 4, 5.2, 6.6), (2, 1, 1, 4, 9.0, 10.4), (2, -1, 1, 4, -12.0, -10.6), (2, 1, 1, 4, 0.2, 1.5)], deckwounds=[]),
    # ---- Stage 2.24
    'santisimaTrinidad': dict(  # Nuestra Senora de la Santisima Trinidad, No. 112 of the list: built at Havana in 1769 with three gun decks, her quarterdeck and forecastle joined into a fourth in the 1790s; as she was
        # at Trafalgar. The return of 19 October 1805 gives 220 1/2 by 58 feet of Burgos (61.4 by 16.2 m), 28 3/4 deep; ports for 32 guns of 36 pounds, 34 of 24, 36 of 12 and the lighter ones above. Dark red
        # with white bands. Three masts: courses, topsails, topgallants, a driver, three headsails, a spritsail
        spec=dict(L=57.6, B=17.3, D=7.7, FB=8.95, bulwark=1.14, bow_rise=.45, stern_rise=1.15, stern_w=.74, tmax=.47, bow_p=3.3, follow=True, tum=.03, egg=.27, aft=[(.215, 2.25)], tf=.930, tuck=(3.1, .30), tiller=2.0, sail_cross='none',
                  masts=[dict(name='SqFore', kind='square', t=.800, h=19.0, r0=.46, rake=.0, course=26.0, drop=12.4, top=True, tr=2.1, topmast=14.5, topsail=19.0, gal=(10.0, 12.6, 6.2), gbrace=(-3.4, 44.0), backstay=11.2, ys=(17.2, 16.4, 15.0, 14.2, 13.2, 12.4, 11.6), chain=(26, 21)),
                         dict(name='SqMain', kind='square', t=.440, h=21.0, r0=.52, rake=.015, course=29.5, drop=14.2, top=True, tr=2.3, topmast=16.5, topsail=21.5, gal=(11.2, 14.2, 7.0), gbrace=(-14.6, 36.0), backstay=-10.6, ys=(-3.6, -4.8, -5.4, -6.6, -7.2, -8.2, -9.0, -9.8), chain=(26, 21)),
                         dict(name='SqMizzen', kind='square', cj=True, t=.245, h=15.6, r0=.36, rake=.03, course=19.5, drop=8.0, top=True, tr=1.7, topmast=11.5, topsail=14.6, gal=(7.6, 9.6, 4.6), gbrace=(-3.4, 38.0), backstay=-19.6, gaff=(9.6, 12.6, 7.4), boomz=5.1, ys=(-15.2, -16.0, -16.8, -17.6), chain=(30, 27))]),
        bowsprit=dict(len=15.0, ang=.58, sprit=10.5, heel=.10, r=.42), ensign=(4.6, 3.0), jib=dict(len=12.0, sheet=17.5, set=[('Jib', .96, 'SqFore', .97, .72), ('ForeStay', .40, 'SqFore', .60, .74), ('FlyingJib', .02, 'SqFore', .26, .74)]),
        head=dict(j=21, len=5.6, k=1.45), stern=dict(rows=[(5.35, 1.15), (7.75, 1.20), (10.15, 1.20)], n=9, out=1.05, len=4.4, foot=1.9, dome=1.5), wheel=(-12.3,), rud=(1.95, 3.6), postz=3.4, lantern=3, lampk=1.7, step=.0125, capstan=(0, 9.6), open=3, nolights=True,
        tiers=dict(low=(6, .32), low2=(14, .32), low3=(22, .32)), palette=dict(red=(.44, .10, .075), paint=(.34, .055, .050), paint2=(.82, .79, .70), oak=(.52, .37, .22), tar=(.085, .075, .070), bottom=(.46, .27, .17)), port=.42, wale='tar',
        mounts=[(1, -2.35, 'low'), (-1, -2.35, 'low'), (1, 0.6, 'low'), (-1, 0.6, 'low'), (1, -5.3, 'low'), (-1, -5.3, 'low'), (1, 3.55, 'low'), (-1, 3.55, 'low'), (1, -8.25, 'low'), (-1, -8.25, 'low'), (1, 6.5, 'low'), (-1, 6.5, 'low'), (1, -11.2, 'low'), (-1, -11.2, 'low'), (1, 9.45, 'low'), (-1, 9.45, 'low'), (1, -14.15, 'low'), (-1, -14.15, 'low'), (1, 12.4, 'low'), (-1, 12.4, 'low'), (1, -17.1, 'low'), (-1, -17.1, 'low'), (1, 15.35, 'low'), (-1, 15.35, 'low'), (1, -20.05, 'low'), (-1, -20.05, 'low'), (1, 18.3, 'low'), (-1, 18.3, 'low'), (1, -23.0, 'low'), (-1, -23.0, 'low'), (1, 21.25, 'low'), (-1, 21.25, 'low'), (1, -0.875, 'low2'), (-1, -0.875, 'low2'), (1, -3.825, 'low2'), (-1, -3.825, 'low2'), (1, 2.075, 'low2'), (-1, 2.075, 'low2'), (1, -6.775, 'low2'), (-1, -6.775, 'low2'), (1, 5.025, 'low2'), (-1, 5.025, 'low2'), (1, -9.725, 'low2'), (-1, -9.725, 'low2'), (1, 7.975, 'low2'), (-1, 7.975, 'low2'), (1, -12.675, 'low2'), (-1, -12.675, 'low2'), (1, 10.925, 'low2'), (-1, 10.925, 'low2'), (1, -15.625, 'low2'), (-1, -15.625, 'low2'), (1, 13.875, 'low2'), (-1, 13.875, 'low2'), (1, -18.575, 'low2'), (-1, -18.575, 'low2'), (1, 16.825, 'low2'), (-1, 16.825, 'low2'), (1, -21.525, 'low2'), (-1, -21.525, 'low2'), (1, 19.775, 'low2'), (-1, 19.775, 'low2'), (1, -24.475, 'low2'), (-1, -24.475, 'low2'), (1, 22.725, 'low2'), (-1, 22.725, 'low2'), (1, -2.35, 'low3'), (-1, -2.35, 'low3'), (1, 0.6, 'low3'), (-1, 0.6, 'low3'), (1, -5.3, 'low3'), (-1, -5.3, 'low3'), (1, 3.55, 'low3'), (-1, 3.55, 'low3'), (1, -8.25, 'low3'), (-1, -8.25, 'low3'), (1, 6.5, 'low3'), (-1, 6.5, 'low3'), (1, -11.2, 'low3'), (-1, -11.2, 'low3'), (1, 9.45, 'low3'), (-1, 9.45, 'low3'), (1, -14.15, 'low3'), (-1, -14.15, 'low3'), (1, 12.4, 'low3'), (-1, 12.4, 'low3'), (1, -17.1, 'low3'), (-1, -17.1, 'low3'), (1, 15.35, 'low3'), (-1, 15.35, 'low3'), (1, -20.05, 'low3'), (-1, -20.05, 'low3'), (1, 18.3, 'low3'), (-1, 18.3, 'low3'), (1, -23.0, 'low3'), (-1, -23.0, 'low3'), (1, 21.25, 'low3'), (-1, 21.25, 'low3'), (1, 23.6, 'low3'), (-1, 23.6, 'low3'), (1, -0.875, 'deck'), (-1, -0.875, 'deck'), (1, -3.825, 'deck'), (-1, -3.825, 'deck'), (1, 2.075, 'deck'), (-1, 2.075, 'deck'), (1, -6.775, 'deck'), (-1, -6.775, 'deck'), (1, 5.025, 'deck'), (-1, 5.025, 'deck'), (1, -9.725, 'deck'), (-1, -9.725, 'deck'), (1, 7.975, 'deck'), (-1, 7.975, 'deck'), (1, -12.675, 'deck'), (-1, -12.675, 'deck'), (1, 10.925, 'deck'), (-1, 10.925, 'deck'), (1, -14.35, 'deck'), (-1, -14.35, 'deck'), (1, 13.875, 'deck'), (-1, 13.875, 'deck'), (1, -18.575, 'lid'), (-1, -18.575, 'lid'), (1, 16.825, 'deck'), (-1, 16.825, 'deck'), (1, -21.525, 'lid'), (-1, -21.525, 'lid'), (1, 19.775, 'deck'), (-1, 19.775, 'deck'), (1, -24.475, 'lid'), (-1, -24.475, 'lid'), (1, 22.725, 'deck'), (-1, 22.725, 'deck')],
        strakes='tttWWtpppqWppqpppqWppqpppqWpqppp', upper='qppqpppq', hatch=(2.2, 2.2, 1.8), hatch2=(-9.2, 1.6, 1.3), barrels=[(-1.9, -10.4), (1.9, -10.4)], coils=[(2.2, -14.2), (-2.4, 12.8), (2.3, 18.6), (-2.6, -20.0), (1.6, -22.8)], shot=[(4.6, .6), (-4.6, .6), (4.6, -5.3), (-4.6, -5.3), (4.6, 6.5), (-4.6, 6.5)],
        binnacle=(0, -11.0), ladder=3.4, boats=[(-1.35, 6.2, 8.6), (1.35, 5.6, 7.6)], hammocks=(-15.0, 22.6), roomf=1.75,
        belay=dict(SqFore=(3.2, 9.2, -.6), SqMain=(-17.6, -11.6, -20.6), SqMizzen=(-8.2, -18.0, -9.6)),
        crew=[('haul', .75, -4.9, 0), ('haul', -.75, 14.9, 0), ('lookout', 0.0, 23.6, 0), ('swab', -3.0, -7.6, None, -3.0, -1.2), ('carry', 3.1, -8.4, None, 3.1, 1.2), ('repair', 4.4, 9.6, -90), ('coil', -2.0, -20.6, 180), ('idle', 2.4, -22.4, 90), ('idle', 2.2, 19.6, 90), ('idle', -4.2, 8.6, 90),
              ('carry', -3.2, 11.6, None, -3.2, 1.0), ('idle', -2.6, 18.4, -90), ('swab', 2.6, -19.0, None, 2.6, -17.6), ('idle', 4.3, 13.4, -90), ('idle', -3.6, -12.4, 90), ('idle', 3.6, -13.6, -90), ('swab', 2.8, 16.8, None, 2.8, 21.0), ('idle', -1.4, -25.4, 0)],
        fenders=(), cat=(.912, .868), catk=2.2, anchor=5.4, hawse=.962, hawsez=3.35, bitts=11.6,
        wounds=[(1, 1, 10, 12, -8.0, -6.4), (1, -1, 18, 20, 3.4, 4.9), (1, -1, 2, 4, 9.0, 11.0), (1, 1, 18, 20, 12.2, 13.8), (2, 1, 2, 4, -4.0, -1.6), (2, -1, 10, 12, -10.8, -8.8), (2, 1, 10, 12, 8.6, 10.6), (2, -1, 18, 20, -14.0, -12.2), (2, -1, 30, 31, 2.75, 4.05), (1, 1, 30, 31, -6.10, -4.90), (2, 1, 30, 31, 8.65, 9.95)], deckwounds=[(2, -3.6, 3.6, .55, .85), (2, 2.4, -7.0, .45, .75)]),
}
# ---- Stage 2.57: the sterns that were not flat about 1502, where all had been given one. The flat "stern panel" is an Iberian thing of the late fifteenth century: the oldest picture of it is Basque, about 1475, and
# in Duarte d'Armas' drawings of Portugal's harbours in 1509 it is everywhere; so the ships of Portugal and Castile keep theirs, as do the marciliana, a flat-floored lagoon trader with a square stern, and the Chinese and Japanese, whose sterns are flat transoms by their build. But:
#  tuck    (how high, as a share of her side, and how far forward, as a share of her length): the round tuck of the carracks and of the North (the Mataro ship, Master W.A., Barbari's Venice of 1500; the Mary Rose as she was
#          first built): below the wing transom her planks curve in and run home to the sternpost, and only above it she is flat
#  sharp   galleys and their kin, and the ships of the Arabian Sea before the Portuguese came: no transom at all. Her planks come round to a sternpost: a galley's blunt and full, a sambuk's fine.
#          (R. Castro, Stern Configurations, shiplib.org 2020; for the dhows Archaeology 50.3, 1997, and the Qatar Digital Library's list of ships: the square stern came in after the Portuguese.)
TUCK = dict(tuck_=(.60, .20)); GAL = dict(sharp=4.6, stern_w=.05, rake=.045, rake2=.045, rocker=.10)
STERN = {**{k: TUCK for k in ('bark', 'crayer', 'balinger', 'hulk', 'nef', 'buss', 'barque', 'naveLatina', 'caramoussal')}, 'greatShip': dict(tuck_=(.52, .20)), 'carraque': dict(tuck_=(.52, .20)),
         **{k: GAL for k in ('galley', 'galiot', 'fusta', 'bergantim', 'feluca', 'tarida', 'galeaGrossa', 'bastarda', 'fragata', 'caique')}, 'sambuk': dict(sharp=2.5, stern_w=.05, rake2=.085)}
KIND = dict(t='tar', o='oak', p='paint', q='paint2', W='wale', b='bottom')
TH = .10                       # her side is this thick


class Lines(BS.Hull):
    """Her lines without the castles: the planking runs in one sweep from end to end, and the quarterdeck's sides stand on top of it."""
    def __init__(s, sp):
        super().__init__(dict(sp, aft=[], fore=[])); s.te, s.rise = sp['aft'][0]; s.dr = sp.get('drise', s.rise); s.sharp = sp.get('sharp'); s.yb = s.y(s.te); s.HANCE = .62
        s.ts, s.frise = sp['fore'][0] if sp.get('fore') else (2.0, 0.0); s.HF = .50; s.te2, s.rise2 = sp['aft'][1] if len(sp['aft']) > 1 else (-1.0, 0.0); s.yp = s.y(s.te2); s.bul = sp['bulwark']; s.aftw = sp.get('aft_w', 0.0); s.tum = sp.get('tum', .06); s.tf = sp.get('tf', 9.0); s.over = sp.get('over', 0.0); s.plat = s.dais = None; s.cor = 0.0; s.yf = s.raw(s.ts, s.main_deck(s.ts) + s.frise).y if s.frise else 99.0; s.yw = s.raw(s.tf, s.main_deck(s.tf)).y if s.tf < 1 else 999.0      # (yw: the wall before the forecastle; yf: where the step up to the forecastle deck really is: her bow rakes)
    def half_beam(s, t):                                                              # (sharp: she is as fine aft as forward, and her planks run home to a sternpost)
        tm = s.sp.get('tmax', .45)
        if not s.sharp or t > tm: return super().half_beam(t)
        w = s.sp['stern_w']; return s.B / 2 * (w + (1 - w) * max(0.0, 1 - ((tm - t) / tm) ** s.sharp) ** .62)
    def main_deck(s, t): return s.sheer(min(1, max(0, t))) - s.sp['bulwark'] if s.sp.get('follow') else super().main_deck(t)          # (follow: her decks run with her sheer, and every port sits alike)
    headf = None
    def head(s, t): return s.headf(t) if s.headf else s.main_deck(t) + .30                                    # (the top of her side before the forecastle, where the beakhead springs)
    def keel_z(s, t):
        if 'box' in s.sp: a, b = s.sp.get('flat', (.30, .62)); return -s.sp['D'] * (1 - (max(0, (a - t) / a) ** 2) * .55 if t < a else max(0.0, 1 - ((t - b) / (1 - b)) ** 1.7) if t > b else 1.0)          # (a flat bottom that turns up to her bow)
        if s.sp.get('straight'): return -s.sp['D']
        if s.sharp and t < .5: return -s.sp['D'] * (1 - s.sp.get('rocker', .35) * ((.5 - t) / .5) ** 3)
        return super().keel_z(t)
    def S(s, t): return s.sheer(min(1, max(0, t)))
    def W(s, t): return -.05 + .22 * max(0, (t - .72) / .28) ** 2
    def raw(s, t, z):
        t = min(1.0, max(0.0, t)); hb, zs, zk = s.half_beam(t), s.S(t), s.keel_z(t); v = (z - zk) / max(.01, zs - zk); vv = min(1.0, max(0.0, v)); a = math.acos(1 - vv); p = .62 + .9 * abs(t - .45) if 'box' not in s.sp else s.sp['box'] + .5 * abs(t - .45)          # (box: how square she is in section)
        x = hb * max(0.0, math.sin(a)) ** p * (1 - .05 * max(0.0, (a / (math.pi / 2) - .78) / .22) ** 2) * (1 - s.sp.get('egg', 0) * max(0.0, (vv - .42) / .58) ** 2) - max(0.0, z - zs) * s.tum * min(1, hb)
        y = s.y(t)
        st = s.sp.get('straight')                                                             # (a cog's stem and sternpost: straight, raking out from a flat keel)
        if st: y += -(zs - z) * st[0] * max(0.0, (t - .68) / .32) ** 1.4 + (zs - z) * st[1] * max(0.0, (.30 - t) / .30) ** 1.4
        elif t > .8 and s.tf < 1: y += (t - .8) / .2 * .05 * s.L * min(1.0, v) ** 2
        elif t > .8: y += (t - .8) / .2 * s.sp.get('rake', .05) * s.L * vv * v
        elif s.sharp and t < .2: y -= (.2 - t) / .2 * s.sp.get('rake2', s.sp.get('rake', .05)) * s.L * vv * v
        if t < .04 and not s.sharp: y -= (1 - t / .04) * .022 * s.L * v
        def out(rise):                                                                        # how far built out at this height: wholly at the castle's deck, even where her sheer sweeps up to it
            if not s.aftw: return min(1.0, (z - zs) / max(.5, rise - s.bul)) ** .85
            d = s.main_deck(t) + rise - .03; b = min(zs, d - .75); return min(1.0, max(0.0, (z - b) / (d - b))) ** .85
        if 'tuck' in s.sp and t < s.sp['tuck'][1]: zt, tl = s.sp['tuck']; k = min(1.0, max(0.0, (z - zk) / (zt - zk))); x *= 1 - (1 - t / tl) ** 1.7 * (1 - k ** 2.2) * .95          # (her run: she narrows to the sternpost below the wing transom, and the counter hangs over it)
        if s.over and t > s.ts and (z > zs or s.aftw):                                                  # a tall forecastle: it leans out over the bow to its deck, and stands upright from there
            u = (t - s.ts) / (1 - s.ts); w = out(s.frise); x += (s.half_beam(s.ts) * max(0.0, 1 - u ** 2.5) ** .72 - max(0.0, z - zs) * .03 - x) * w; y += s.over * u * u * w
        if s.aftw and t < s.te:                                                    # an aftercastle built out over a narrow stern
            u = 1 - t / s.te; w = out(s.rise); x += (s.half_beam(s.te) * (1 - u ** 1.8) + s.aftw * s.B / 2 * u ** 1.8 - max(0.0, z - zs) * .03 - x) * w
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
    def t_at(s, y, z):
        """The station whose side is at y at this height (the bow rakes)."""
        a, b = 0.0, 1.0
        for _ in range(24): m = (a + b) / 2; a, b = (m, b) if s.raw(m, z).y < y else (a, m)
        return a
    def deck(s, t): return s.main_deck(t) + (s.rise2 if t < s.te2 else 0.0) + (s.dr if t < s.te else 0.0) + (s.frise if s.ts < t < s.tf else 0.0)
    def deck_y(s, y):
        """The level people stand on: on a galley the gangway between the benches, and the platform in her bow."""
        if s.plat and y > s.plat[0]: return s.plat[1]
        if s.dais and y > s.dais[0]: return s.dais[1]
        return s.deck_y_(y) + (s.cor if s.cor and s.yb < y else 0.0)
    def deck_y_(s, y): return s.main_deck(s.t_of(y)) + (s.rise2 if y < s.yp else 0.0) + (s.dr if y < s.yb else 0.0) + (s.frise if s.yf < y < s.yw else 0.0)
    def pend(s, h): return s.t_of(s.yp + s.HANCE * (1 - min(1, max(0, h))) ** 2.4)      # (and the poop's)
    def top(s, t): return s.head(t) if t > s.tf else s.S(t) + (s.rise2 if t < s.te2 else 0.0) + (s.rise if t < s.te else 0.0) + (s.frise if t > s.ts else 0.0)
    def bounds(s, t, n): return [s.W(t) + (s.S(t) - s.W(t)) * j / n for j in range(n + 1)]
    def fend(s, h): return s.t_of(s.y(s.ts) - s.HF * (1 - min(1, max(0, h))) ** 2.4)      # ... and where the forecastle's side begins
    def qend(s, h): return s.t_of(s.yb + s.HANCE * (1 - min(1, max(0, h))) ** 2.4)      # where the quarterdeck's side ends, h of the way up it


class Ship(Later):
    def __init__(s, key):
        s.key, s.hd = key, dict(HD[key]); s.what = [m[2] if len(m) > 2 else '' for m in s.hd['mounts']]; s.lidded = [w != '' for w in s.what]; s.hd['mounts'] = [m[:2] for m in s.hd['mounts']]; s.sp = dict(BS.SPECS.get(key, {}), **s.hd.get('spec', {})); s.sp.update(STERN.get(key, {})); s.H = Lines(s.sp); s.tuck()
        s.H = Lines(s.sp); s.L, s.B = s.H.L, s.H.B; s.bow_ = s.hd.get('bow'); s.H.cor = s.hd.get('corsia', (0, 0))[1]
        if s.bow_: b = s.bow_; b['z'] = s.H.S(1) + .06; s.H.plat = (b['y'] - b['len'], b['z'] + b.get('up', 0.0)); s.H.dais = (s.H.plat[0] - b['dais'][0], s.H.plat[1] + b['dais'][1]) if 'dais' in b else None
        bpy.ops.wm.read_factory_settings(use_empty=True)
        s.trim = Trim(s.hd.get('palette')); ti, tn = s.trim.paint(); sa, sn = spar_tex()
        s.M = [material('Hull', img=ti, normal=tn, normal_strength=.55), material('Rope', (.17, .115, .062), rough=1), material('Iron', (.040, .037, .035)), material('Spar', img=sa, normal=sn, normal_strength=.35), material('DarkWood', (.105, .055, .027)),
               material('Glass', (.10, .11, .10), emit=(.26, .15, .05)), material('Canvas', (.36, .28, .175), rough=1), material('Gold', (.72, .47, .12), rough=.4, metal=.8)]
        s.ROPE, s.IRON, s.SPAR, s.DARK, s.GLASS, s.CANVAS, s.GOLD = range(1, 8); s.WHITE = 8; s.M += [material('ShieldWhite', (.80, .765, .67), rough=1)] if s.hd.get('pavis') else []; s.root = empty(key, (0, 0, 0)); s.hull, s.props = HB(s.trim), HB(s.trim); s.whole = {1: HB(s.trim), 2: HB(s.trim)}; s.broken = {1: HB(s.trim), 2: HB(s.trim)}; s.rng = random.Random(1502)
        s.NS = len(s.hd['strakes']); s.sill = s.NS - s.hd.get('open', 2); s.lap = s.hd.get('lap', 0.0); s.tiers = s.hd.get('tiers') or ({'low': s.hd['low']} if s.hd.get('low') else {}); s.headj = s.hd['head']['j'] if 'head' in s.hd else s.sill; s.heads = {}; s.H.headf = s.headz if 'head' in s.hd else None; s.lids = [HB(s.trim) for _ in s.hd['mounts']]; s.easy(); s.hd['belay'] = {k: tuple(s.beside(y) for y in v) for k, v in s.hd.get('belay', {}).items()}

    def tier(s, k):
        """Of a port with a lid: the strake its sill is on, and the deck behind it."""
        H, w = s.H, s.what[k]
        if w in s.tiers: return s.tiers[w][0], lambda t: s.lowdeck(t, w)
        if w[:1] == 'q': return s.NS + len(s.hd['upper']) - 3, lambda t: H.main_deck(t) + H.dr
        return (s.NS if w == 'under' else s.sill), H.main_deck

    def easy(s):
        """Stage 2.80: room for the largest guns. A gun behind a lid stands so high that the lowest barrel clears the sill, and square to a deck that climbs fore and aft (heel), so that neither wheel is in it; and the head of its port is cut as much higher as the thickest
        barrel needs (not where the rail is its head: there she stands no higher than goes under it)."""
        H = s.H; s.lifted, s.headup, s.heel = {}, {}, {}
        for k, (sd, y) in enumerate(s.hd['mounts']):
            if not s.lidded[k]: continue
            j0, dk = s.tier(k); z = dk(H.t_of(y)); zs, zt = s.zline(j0), s.zline(j0 + 3) if s.what[k] not in ('lid', 'deck') else H.S; free = s.what[k] in s.tiers or s.what[k] in ('lid', 'under')
            stage = zs(H.t_of(y)) - z > .50; z = zs(H.t_of(y)) - .32 if stage else z; s.heel[k] = 0.0 if stage else max(-.13, min(.13, math.atan((dk(H.t_of(y + .45)) - dk(H.t_of(y - .45))) / .9)))
            up = max(0.0, max(zs(H.t_of(y + q)) for q in (-.15, .15)) + .016 - .346 - z); head = min(zt(H.t_of(y + q)) for q in (-.22, .22)) - 1.016 - z
            s.lifted[k] = up if free else max(-.02, min(up, head)); s.headup[k] = max(0.0, up - head) if free else 0.0

    def beside(s, y):
        """The place nearest y along her rail that is not at an open gun port, on either side."""
        bad = [(q - s.hd['port'] - .24, q + s.hd['port'] + .24) for (d, q), w in zip(s.hd['mounts'], s.what) if w in ('', 'deck', 'qdeck') and (q > s.H.yb) == (y > s.H.yb)]
        return next((v for i in range(60) for v in (y + .02 * i, y - .02 * i) if not any(a < v < b for a, b in bad)), y)

    def over(s, side, j, a, b, mb):
        """A run of strake j in pieces, with how much is cut off its lower edge where the head of a port is let into it."""
        H = s.H; C = sorted((round(H.t_of(y - s.hd['port']), 6), round(H.t_of(y + s.hd['port']), 6), s.headup[k]) for k, (sd, y) in enumerate(s.hd['mounts']) if sd == side and s.headup.get(k, 0) > .002 and s.tier(k)[0] + 3 == j); out, t = [], a
        for c, d, h in C:
            if d <= a or c >= b: continue
            c, d = max(a, c), min(b, d)
            if c > t + 1e-5: out.append((t, c, mb, 0.0))
            out.append((c, d, mb, h)); t = d
        return out + ([(t, b, mb, 0.0)] if b > t + 1e-5 else [])

    def tuck(s):
        """tuck_, in shares of her size, into metres."""
        if 'tuck_' in s.sp: f, l = s.sp['tuck_']; z0, z1 = s.H.W(0), s.H.S(0); s.sp['tuck'] = (z0 + (z1 - z0) * f, l)

    # ------------------------------------------------------------------ her side
    def stations(s, a, b):
        """Where the planking is bent: every 28 cm, closer at the bow, and at the edges of every port and wound. The same for all of it, so no two planks part."""
        if not hasattr(s, 'T'):
            H = s.H; cut = sorted({round(H.t_of(q), 6) for d, y in (s.hd['mounts'] if 'tiers' not in s.hd else ()) for q in (y - s.hd['port'], y + s.hd['port'])} | {round(H.t_of(w[k]), 6) for w in s.hd['wounds'] for k in (4, 5)} | {H.te - .012, H.te - .004} | ({H.ts + .008} if H.frise else set()) | ({H.te2 - .012, H.te2 - .004} if H.rise2 else set())); t = 0.0; T = list(cut)
            while t < 1.0:
                if all(abs(t - c) > .005 for c in cut): T.append(t)
                t += (.0035 if t < .03 else .008) if s.sp.get('sharp', 0) > 3 and t < .12 else .010 if 'tuck_' in s.sp and t < .20 else s.hd.get('step', .0225) if t < .80 else (.0125 if t < .93 else .007)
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
                if s.lap and not inside and not wale and kind != 'bottom': o += s.lap * (1 - q / (len(rows) - 1)) if q else -.01
                p, n = H.at(tt, zz, base + (-o if inside else o) + tilt * f, side); up = V(0, 0, 1)
                if inside: n = -n
                A.append(p); B_.append((n + up * lean).normalized()); C.append(s.trim.uv(s.hd.get('wale', 'timber') if wale else kind, seed, (p.y + H.L / 2) / s.trim.U + seed * .173, .03 + .94 * min(1, max(0, (z - lo) / max(.01, hi - lo)))))
            P.append(A); N.append(B_); U.append(C)
        mb.grid(P, N, U)
        if wale:
            for i in ((0, -1) if not ends else (0,) if ends.start else (-1,)): mb.face([P[i][q] for q in range(len(rows))], (0, -1 if i == 0 else 1, 0), [s.trim.uv('end', 0, .1 + q * .01, .5) for q in range(len(rows))])

    def cuts(s, side, j):
        """What is let into strake j on this side: [(t from, t to, 'port', k) or (.., 'wound', wound)]."""
        out = []; H = s.H
        if s.sill <= j < s.NS:
            for k, (sd, y) in enumerate(s.hd['mounts']):
                if sd == side and s.what[k] in ('', 'lid', 'deck'): out.append((round(H.t_of(y - s.hd['port']), 6), round(H.t_of(y + s.hd['port']), 6), 'port', k))
        for tier in [w for w, (j0, _) in getattr(s, 'tiers', {}).items() if j0 <= j < j0 + 3]:
            for k, (sd, y) in enumerate(s.hd['mounts']):
                if sd == side and s.what[k] == tier: out.append((round(H.t_of(y - s.hd['port']), 6), round(H.t_of(y + s.hd['port']), 6), 'port', k))
        if s.NS <= j < s.NS + 3:
            for k, (sd, y) in enumerate(s.hd['mounts']):
                if sd == side and s.what[k] == 'under': out.append((round(H.t_of(y - s.hd['port']), 6), round(H.t_of(y + s.hd['port']), 6), 'port', k))
        top = s.NS + len(s.hd['upper'])
        if top - 3 <= j < top:
            for k, (sd, y) in enumerate(s.hd['mounts']):
                if sd == side and s.what[k][:1] == 'q': out.append((round(H.t_of(y - s.hd['port']), 6), round(H.t_of(y + s.hd['port']), 6), 'port', k))
        for w in s.hd['wounds']:
            if w[1] == side and w[2] <= j <= w[3]: out.append((round(H.t_of(w[4]), 6), round(H.t_of(w[5]), 6), 'wound', w))
        return sorted(out, key=lambda c: c[0])

    def runs(s, side, j, a, b, rail=False):
        """The strake from a to b in pieces: [(from, to, mesh builder)]."""
        out, t = [], a
        for (c, d, what, k) in s.cuts(side, j):
            if d <= a or c >= b or (rail and what == 'port' and s.lidded[k]): continue          # (the rail runs on over a port with a lid)
            if c > t: out.append((t, c, s.hull))
            out.append((c, d, s.lids[k] if what == 'port' else s.whole[k[0]])); t = d
        return out + [(t, b, s.hull)]

    def zline(s, j):
        """The lower edge of strake j, as a function of t."""
        H, n = s.H, s.NS
        if j <= n: return lambda t: H.W(t) + (H.S(t) - H.W(t)) * j / n
        if j >= 200: return lambda t: H.S(t) + H.rise + H.rise2 * (j - 200) / len(s.hd['poop'])          # (the poop's from 200)
        if j >= 100: return lambda t: H.S(t) + H.frise * (j - 100) / len(s.hd['fore'])          # (the forecastle's strakes are numbered from 100)
        m = len(s.hd['upper']); return lambda t: H.S(t) + H.rise * (j - n) / m

    def side(s, sd):
        H = s.H; n = s.NS; hb = s.hull
        for k in range(6):                                                                    # below the water: broad bands of planking payed with tallow
            zl = lambda t, k=k: H.keel_z(t) + (H.W(t) - H.keel_z(t)) * (k / 6) ** 1.25; zh = lambda t, k=k: H.keel_z(t) + (H.W(t) - H.keel_z(t)) * ((k + 1) / 6) ** 1.25
            s.strake(hb, sd, 40 + k, 0.0, 1.0, zl, zh, 'bottom')
        for j, c in enumerate(s.hd['strakes']):
            for a, b, mb, h in [q for r in s.runs(sd, j, 0.0, 1.0 if j < s.headj or H.tf > 1 else H.tf) for q in s.over(sd, j, *r)]: s.strake(mb, sd, j, a, b, (lambda t, z=s.zline(j), h=h: z(t) + h), s.zline(j + 1), KIND[c])
        m = len(s.hd['upper'])
        class End:                                                                            # the quarterdeck's side, cut off forward in a hollow curve
            h = H.rise; start = False
            def __init__(q, j): q.j = j
            def z0(q, t): return H.rise * q.j / m
            def __call__(q, u): return H.qend(u)
        for j, c in enumerate(s.hd['upper']):
            for a, b, mb, h in [q for r in s.runs(sd, n + j, 0.0, H.te - .012) for q in s.over(sd, n + j, *r)]: s.strake(mb, sd, n + j, a, b, (lambda t, z=s.zline(n + j), h=h: z(t) + h), s.zline(n + j + 1), KIND[c])
            s.strake(hb, sd, n + j, H.te - .012, H.te + .03, s.zline(n + j), s.zline(n + j + 1), KIND[c], ends=End(j)); s.strake(hb, sd, n + j, H.te - .012, H.te + .03, s.zline(n + j), s.zline(n + j + 1), 'oak', inside=True, ends=End(j))
        # ---- inside: the bulwark's lining, the timbers' heads standing up it, and the waterway along the deck's edge
        fw = min(.985 if 'head' not in s.hd else H.tf - .003, H.t_at(H.yf + .15, H.main_deck(H.ts)) if s.sp.get('straight') else H.ts + .02)
        for j in range(s.sill - 1, n):
            zl = (lambda t: min(H.main_deck(t), H.S(t) - .1) - .02) if j == s.sill - 1 else s.zline(j)
            for a, b, mb in s.runs(sd, max(j, s.sill), H.te - .004, fw) if j >= s.sill else [(H.te - .004, fw, hb)]: s.strake(mb, sd, j, a, b, zl, s.zline(j + 1), 'oak', inside=True, seed=j * 7 + 11 + sd)
        qa = H.te - .012; q0 = H.te2 - .004 if H.rise2 else .004
        for j in range(3):
            cut = (0, .298, .65, 1) if any(w[:1] == 'q' for w in s.what) else (0, 1 / 3, 2 / 3, 1); f = lambda t, j=j: H.deck(min(t, H.te - .001)) - .02 + (H.S(t) + H.rise - H.deck(min(t, H.te - .001)) + .02) * cut[j]
            for a, b, mb in (s.runs(sd, n + m - 1, q0, qa) if j else [(q0, qa, hb)]): s.strake(mb, sd, j, a, b, f, (lambda t, j=j: H.deck(min(t, H.te - .001)) - .02 + (H.S(t) + H.rise - H.deck(min(t, H.te - .001)) + .02) * cut[j + 1]), 'oak', inside=True, seed=j * 3 + 2 + sd)
        for lo, hi in [(a, b) for a, b in ((.02, H.te2 - .015), (max(.02, H.te2 + .012), H.te - .015), (H.te + .012, min(.955 if 'head' not in s.hd else H.tf - .004, H.ts - .004)), (H.ts + .012, .965)) if a < b]:                                # waterways
            ts = s.stations(lo, hi); hb.sweep([V(H.inner(t, H.deck(t)) * sd, H.raw(t, H.deck(t)).y, H.deck(t)) for t in ts], [(.02, -.01), (-.11, -.01), (-.11, .022), (-.085, .035), (.02, .06)], 'timber', side=(sd, 0, 0), seed=2)
        ports = [H.t_of(y + q * (s.hd['port'] + .05)) for (d, y), w in zip(s.hd['mounts'], s.what) if d == sd and w in ('', 'lid', 'deck') for q in (-1, 1)]; hurt = [w for w in s.hd['wounds'] if w[1] == sd and w[3] == n - 1]
        heads = [t for t in [H.te + .025 + .606 / H.L * k for k in range(max(24, int(H.L * 1.6))) if H.te + .025 + .606 / H.L * k < min(.906, H.ts - .012)] if all(abs(H.y(t) - y) > s.hd['port'] + .17 for (d, y), w in zip(s.hd['mounts'], s.what) if d == sd and w in ('', 'lid', 'deck')) and not any(H.t_of(w[4]) - .012 < t < H.t_of(w[5]) + .012 for w in hurt)]
        for y, w in [(t, .085) for t in heads] + [(t, .10) for t in ports] + [(H.t_of(w[k]) + (1 if k == 5 else -1) * min(.008, .17 / H.L), .09) for w in hurt for k in (4, 5)]:
            z0, z1 = H.main_deck(y) - .02, H.S(y) - .02; a, na = H.at(y, z0, -TH - .035, sd); b, _ = H.at(y, z1, -TH - .035, sd); hb.beam(a, b, w, .085, 'timber', up=na, seed=int(y * 90))
        for t in [.03 + .5625 / H.L * k for k in range(max(24, int(H.L))) if max(.02, H.te2 + .02) < .03 + .5625 / H.L * k < H.te - .03 and not any(d == sd and w[:1] == 'q' and abs(H.y(.03 + .5625 / H.L * k) - y) < s.hd['port'] + .12 for (d, y), w in zip(s.hd['mounts'], s.what))]: z0, z1 = H.deck(t) - .02, H.S(t) + H.rise - .02; a, na = H.at(t, z0, -TH - .03, sd); b, _ = H.at(t, z1, -TH - .03, sd); hb.beam(a, b, .08, .075, 'timber', up=na, seed=int(t * 90))
        # ---- the rails. The main rail runs from the foot of the quarterdeck to the stem, in pieces round the ports and the wounds
        RAIL = [(-TH - .075, -.012), (.045, -.012), (.062, .012), (.045, .055), (.02, .068), (-TH - .05, .068), (-TH - .075, .045)]
        def rail(mb, a, b): ts = s.stations(a, b); mb.sweep([V(*H.at(t, H.S(t), 0, sd)[0]) for t in ts], [(x * sd, y) for x, y in RAIL], 'timber', side=[V(H.at(t, H.S(t), 0, sd)[1].x, H.at(t, H.S(t), 0, sd)[1].y, 0) for t in ts], seed=1, u0=a * H.L / s.trim.U)
        s.rail = getattr(s, 'rail', {}); s.rail[sd] = rail
        for a, b, mb in s.runs(sd, n - 1, H.t_of(H.yb + H.HANCE) - .004, H.fend(0) + .004 if H.frise else .996 if 'head' not in s.hd else H.tf, True): rail(mb, a, b)
        top = lambda t: H.S(t) + H.rise
        def qrail(mb, a, b): ts = s.stations(a, b); mb.sweep([V(*H.at(t, top(t), 0, sd)[0]) for t in ts], [(x * sd, y) for x, y in RAIL], 'timber', side=[V(sd, 0, 0)] * len(ts), seed=2)
        for a, b, mb in s.runs(sd, n + m - 1, H.t_of(H.yp + H.HANCE) - .004 if H.rise2 else -.002, H.te - .012, True): qrail(mb, a, b)
        s.qrail = getattr(s, 'qrail', {}); s.qrail[sd] = qrail
        path = [V(*H.at(H.te - .012, top(H.te - .012), 0, sd)[0])] + [V(*H.at(H.qend(h), H.S(H.te) + H.rise * h, 0, sd)[0]) for h in (1.0, .985, .95, .88, .78, .66, .52, .38, .25, .14, .06, .01)] + [V(*H.at(H.t_of(H.yb + H.HANCE + .05), H.S(H.te) + .0, 0, sd)[0])]
        hb.sweep(path, [(x * sd, y) for x, y in RAIL], 'timber', side=(sd, 0, 0), seed=2)
        # ---- outside: fenders between the wales, the chainwale and its irons, a cathead and a hawse hole
        if H.frise: s.fore_side(sd, RAIL)
        if H.rise2: s.poop_side(sd, RAIL)
        if s.hd.get('pavis'): s.pavis(sd)
        if s.hd.get('crenel'): s.crenel(sd)
        for part, j in s.hd.get('zig', {}).items(): s.zigzag(sd, part, j)
        for part, j in s.hd.get('lys', {}).items(): s.lilies(sd, part, j)
        if s.hd.get('cord'): s.cord(sd)
        for y in s.hd.get('beams', ()): t = H.t_of(y); z = H.main_deck(t) - .20; p, na = H.at(t, z, 0, sd); hb.box((p.x - .10 * sd, y, z), (.62, .27, .25), 'timber', bev=.03, seed=int(y * 3)); hb.box((p.x + .213 * sd, y, z), (.012, .20, .18), 'end', bev=0)
        zW = [j for j, c in enumerate(s.hd['strakes']) if c == 'W']; tc, ta = s.hd.get('cat', (.888, .842))
        for y in s.hd.get('fenders', (-4.6, 3.35)): t = H.t_of(y); a, na = H.at(t, s.zline(zW[0])(t) + .1, .05, sd); b, _ = H.at(t, s.zline(zW[1])(t) + .02, .05, sd); hb.beam(a, b, .13, .07, 'timber', up=na, seed=3)
        t = s.hd.get('hawse', .925); p, na = H.at(t, s.hd['hawsez'] if 'hawsez' in s.hd else H.S(t) - .24 if H.tf > 1 else H.main_deck(t) - .42, 0, sd); hk = s.hd.get('catk', 1); hb.ring(p + na * .012, .075 * hk, .028 * hk, na, 14, 6, m=s.IRON); hb.cyl(p - na * .02, p + na * .014, .07 * hk, kind='dark', seg=12)
        if s.hd.get('nocat'): return
        t = tc; p, na = H.at(t, H.top(t), 0, sd); a = V(p.x - .55 * hk * sd, p.y - .10 * hk, p.z + .125 * hk); b = V(p.x + .62 * hk * sd, p.y + .16 * hk, p.z + .215 * hk); hb.beam(a, b, .15 * hk ** .7, .15 * hk ** .7, 'timber', bev=.02, seed=4)
        d = (b - a).normalized(); hb.ring(b - d * .03, .10 * hk ** .7, .014 * hk, d, 10, 5, m=s.IRON); s.cat = getattr(s, 'cat', {}); s.cat[sd] = b
        hb.beam(p + V(.02 * sd, .01, -.40) + na * .02, p + V(.40 * sd, .12, .10), .09, .09, 'timber', seed=1)

    # ------------------------------------------------------------------ decks
    def decks(s):
        H, hb = s.H, s.hull; W = .165
        room = [k for k, l in enumerate(s.lidded) if l]; s.under = H.t_at(H.yf + .12, H.main_deck(H.ts)) if s.sp.get('straight') else H.ts + .012          # (how far the deck runs in under the forecastle)
        for t0, t1, seed, up in [z for z in ((.004, H.te2, 2, H.rise + H.rise2), (max(.004, H.te2), H.te, 3, H.dr), (H.te, min(.985 if 'head' not in s.hd else H.tf, s.under), 0, 0.0), (H.ts, .988 if H.tf > 1 else H.tf, 5, H.frise), (H.tf - .004, .985 if 'head' not in s.hd else 0, 0, 0.0)) if z[0] < z[1]]:
            ts = s.stations(t0, t1); dk = lambda t: H.main_deck(t) + up; e = [H.inner(t, dk(t)) + .015 for t in ts]; ys = [H.raw(t, dk(t)).y for t in ts]; ys[-1] = ys[-1] if t0 >= H.te else (H.yb if t0 >= H.te2 else H.yp) + .04; ys[0] = (H.yp - .02 if t0 == H.te2 else ys[0]) if t0 < H.te else ys[0] if t0 > H.ts + .01 else H.yf - .04 if t0 >= H.ts else H.yb - .02; half = int(H.B / 2 / W) + 1
            for i in range(-half, half):
                x0, x1 = i * W, (i + 1) * W; pick = (i * 5 + 40 + seed) % 6; du = ((i * 7 + 60) % 11) / 11 + seed * .1; g = .006
                def piece(mb, ka, kb, ya=None, yb=None):
                    for k in range(ka, kb):
                        q, u = [], []
                        for kk, X in ((k, x0), (k, x1), (k + 1, x1), (k + 1, x0)): x = min(e[kk], max(-e[kk], X)); q.append(V(x, ys[kk], dk(ts[kk]))); u.append(s.trim.uv('deck', pick, ys[kk] / s.trim.U + du, (x - x0) / W))
                        mb.face(q, (0, 0, 1), u)
                piece(hb, 0, len(ts) - 1)
        if room: s.gunroom()
        # the edge of the quarterdeck: a nosing on a beam, the bulkhead under it planked upright, a low door into the cuddy, a ladder, a breast rail
        hr = H.dr if s.sp.get('castle') else H.rise          # (castle: her quarterdeck lies lower than the top of its sides by more than the bulwark, for the guns on it)
        z1, z0 = H.deck(H.te - .001), H.main_deck(H.te); yb = H.yb; empty('Ladder_0', (s.hd.get('ladder', 1.04), yb, z1), s.root) if H.tf < 1 or 'low' in s.hd else None; w = H.inner(H.te, z1); lx = s.hd.get('ladder', 1.04); ns = round(hr / .25) - 1; dh = min(1.85, hr - .115); T = 'timber'
        hb.sweep([V(-w - .03, yb + .03, z1), V(w + .03, yb + .03, z1)], [(.05, .012), (.05, -.05), (.02, -.075), (-.06, -.075), (-.06, .012)], T, side=(0, 1, 0), seed=1)
        n = round(2 * w / .1625); pw = 2 * w / n; dx, dw = -w * .36, .36; door = hr > .85          # (under a lower deck there is no room for a door)
        for i in range(n):
            x = -w + (i + .5) * pw
            if door and abs(x - dx) < dw + .02:
                if z1 - z0 - dh > .2: hb.box((x, yb + .015, (z0 + dh + .045 + z1 - .055) / 2), (pw - .004, .05, z1 - z0 - dh - .10), 'oak', bev=.007, seed=i * 5 + 1)
                continue
            hb.box((x, yb + .015, (z0 + z1) / 2 - .03), (pw - .004, .05, z1 - z0 - .05), 'oak', bev=.007, seed=i * 5 + 1)
        s.cheeks(H.te, yb + .015, z0, z1, w)
        if door: s.door(hb, dx, dw, dh, yb, z0)
        for i in range(ns if hr >= .6 else 0): hb.box((lx, yb + .02 + (ns - i) * .17, z0 + hr / (ns + 1) * (i + 1) - .01), (.56, .17, .035), 'light', seed=i, bev=.008)
        for q in ((-1, 1) if hr >= .6 else ()): hb.beam((lx + q * .29, yb + .19 + .17 * ns, z0 + .01), (lx + q * .29, yb + .05, z0 + hr - .02), .045, .15, T, up=(0, 1, 0), seed=q + 2)
        ly = yb + .0; posts = [-w + .04, -w * .42, .12, lx - .40]
        if w > 2: posts = s.posts(w, lx)
        if hr < .6:                                                                      # (hardly more than a step: no rail to it, and a broad box to step on)
            hb.box((0, yb + .20, z0 + H.dr / 4), (1.0, .28, H.dr / 2), 'light', bev=.012); return s.fore_step() if H.frise else None
        for x in posts: hb.box((x, ly, z1 + .33), (.08, .08, .70), T, seed=int(x * 9)); hb.lathe([(.03, 0), (.052, .03), (.045, .065), (0, .085)], (x, ly, z1 + .74), seg=10, kind='timber')
        hb.box((( posts[0] + posts[-1]) / 2, ly, z1 + .70), (posts[-1] - posts[0] + .16, .10, .07), T, bev=.02); hb.box(((posts[0] + posts[-1]) / 2, ly, z1 + .10), (posts[-1] - posts[0], .055, .05), T)
        for a, b in zip(posts, posts[1:]):
            k = max(1, int((b - a) / .19))
            for i in range(1, k): x = a + (b - a) * i / k; s.bal(x, ly, z1, (b - a) / k, i, 8)

        if H.rise2: s.brk(H.yp, H.deck(H.te2 + .001), H.deck(H.te2 - .001), H.inner(H.te2, H.deck(H.te2 - .001)), s.hd['ladders'][0], 1)
        if H.frise: s.fore_step()

    def posts(s, w, lx):
        """Where a breast rail's posts stand, from her side to the ladder. (Stage 2.87: on a wide ship one of them had come beyond the last, and stood in the head of the ladder.)"""
        return [x for x in (-w + .04, -w * .62, -w * .22, .22 * w) if x < lx - .60] + [lx - .40]

    def bal(s, x, y, z1, w, i, seg):
        """One baluster of a breast rail: turned; or, in the East, a square bar of a lattice."""
        if not s.hd.get('fret'): return s.hull.lathe([(.022, 0), (.024, .06), (.034, .10), (.020, .20), (.033, .33), (.020, .45), (.026, .50), (.022, .55)], (x, y, z1 + .125), seg=seg, kind='light')
        s.hull.box((x, y, z1 + .40), (.034, .034, .56), 'light', bev=0, seed=i); s.hull.box((x - w / 2, y, z1 + (.30 if i % 2 else .50)), (w, .030, .030), 'light', bev=0, seed=i)

    def mat(s, name, col, rough=1):
        """A material of its own, once there is something made of it."""
        if not any(m.name.split('.')[0] == name for m in s.M): s.M += [material(name, col, rough=rough)]
        return next(i for i, m in enumerate(s.M) if m.name.split('.')[0] == name)

    def cheeks(s, t, y, z0, z1, w):
        """Where her sides lean in, the wedge between the last plank of a bulkhead and the side."""
        a = s.H.inner(t, z0 + .02) + .02
        if a - w < .04: return
        for sd in (1, -1):
            for o in (.026, -.026): s.hull.face([V(sd * (w - .03), y + o, z0), V(sd * a, y + o, z0), V(sd * (w + .02), y + o, z1 - .04), V(sd * (w - .03), y + o, z1 - .04)], (0, 1 if o > 0 else -1, 0), [s.trim.uv('oak', 3, u, v) for u, v in ((0, .1), (0, .95), (.4, .3), (.4, .1))])

    def brk(s, yb, z0, z1, w, lx, f):
        """Where one deck ends a man's height above the next, which lies towards the bow (f = 1) or the stern (-1): bulkhead, door, ladder and breast rail."""
        hb = s.hull; T = 'timber'; rise = z1 - z0; dh = min(1.85, rise - .115); ns = round(rise / .25) - 1; dx, dw = -w * .36, .36; n = round(2 * w / .1625); pw = 2 * w / n; (empty('Ladder_%d' % (1 if f > 0 else 2), (lx, yb, z1), s.root) if s.H.tf < 1 or 'low' in s.hd else None)
        hb.sweep([V(-w - .03, yb + .03 * f, z1), V(w + .03, yb + .03 * f, z1)], [(y * f, z) for y, z in ((.05, .012), (.05, -.05), (.02, -.075), (-.06, -.075), (-.06, .012))], T, side=(0, 1, 0), seed=1)
        for i in range(n):
            x = -w + (i + .5) * pw; b = z0 if abs(x - dx) >= dw + .02 else z0 + dh + .045
            if z1 - b > .16: hb.box((x, yb + .015 * f, (b + z1) / 2 - .03), (pw - .004, .05, z1 - b - .05), 'oak', bev=.007, seed=i * 5 + 1)
        s.cheeks(s.H.t_at(yb, z0), yb + .015 * f, z0, z1, w); s.door(hb, dx, dw, dh, yb, z0, f)
        for i in range(ns): hb.box((lx, yb + f * (.02 + (ns - i) * .17), z0 + rise / (ns + 1) * (i + 1) - .01), (.56, .17, .035), 'light', seed=i, bev=.008)
        for q in (-1, 1): hb.beam((lx + q * .29, yb + f * (.19 + .17 * ns), z0 + .01), (lx + q * .29, yb + f * .05, z0 + rise - .02), .045, .15, T, up=(0, 1, 0), seed=q + 2)
        posts = s.posts(w, lx)
        for x in posts: hb.box((x, yb, z1 + .33), (.08, .08, .70), T, seed=int(x * 9)); hb.lathe([(.03, 0), (.052, .03), (.045, .065), (0, .085)], (x, yb, z1 + .74), seg=10, kind='timber')
        hb.box(((posts[0] + posts[-1]) / 2, yb, z1 + .70), (posts[-1] - posts[0] + .16, .10, .07), T, bev=.02); hb.box(((posts[0] + posts[-1]) / 2, yb, z1 + .10), (posts[-1] - posts[0], .055, .05), T)
        for a, b in zip(posts, posts[1:]):
            k = max(1, int((b - a) / .22))
            for i in range(1, k): x = a + (b - a) * i / k; s.bal(x, yb, z1, (b - a) / k, i, 6)

    def poop_side(s, sd, RAIL):
        """The poop's sides, standing on the quarterdeck's as those stand on the hull."""
        H, hb = s.H, s.hull; lay = s.hd['poop']; m = len(lay); a1 = H.te2 - .012; top = lambda t: H.S(t) + H.rise + H.rise2
        class End:
            h = H.rise2; start = False
            def __init__(q, j): q.j = j
            def z0(q, t): return H.rise2 * q.j / m
            def __call__(q, u): return H.pend(u)
        for j, c in enumerate(lay):
            for a, b, mb in s.runs(sd, 200 + j, 0.0, a1): s.strake(mb, sd, 200 + j, a, b, s.zline(200 + j), s.zline(201 + j), KIND[c])
            for k in (0, 1): s.strake(hb, sd, 200 + j, a1, H.te2 + .03, s.zline(200 + j), s.zline(201 + j), KIND[c] if k == 0 else 'oak', inside=k == 1, ends=End(j))
        dk = lambda t: H.deck(min(t, H.te2 - .001)) - .02
        for j in range(3): s.strake(hb, sd, j, .004, a1, (lambda t, j=j: dk(t) + (top(t) - dk(t)) * j / 3), (lambda t, j=j: dk(t) + (top(t) - dk(t)) * (j + 1) / 3), 'oak', inside=True, seed=j * 3 + 6 + sd)
        for t in [.025 + .5625 / H.L * k for k in range(12) if .025 + .5625 / H.L * k < H.te2 - .02]: a, na = H.at(t, dk(t), -TH - .03, sd); b, _ = H.at(t, top(t) - .02, -TH - .03, sd); hb.beam(a, b, .08, .075, 'timber', up=na, seed=int(t * 90))
        ts = s.stations(-.002, a1); hb.sweep([V(*H.at(t, top(t), 0, sd)[0]) for t in ts], [(x * sd, y) for x, y in RAIL], 'timber', side=[V(sd, 0, 0)] * len(ts), seed=2)
        path = [V(*H.at(a1, top(a1), 0, sd)[0])] + [V(*H.at(H.pend(h), H.S(H.te2) + H.rise + H.rise2 * h, 0, sd)[0]) for h in (1.0, .985, .95, .88, .78, .66, .52, .38, .25, .14, .06, .01)] + [V(*H.at(H.t_of(H.yp + H.HANCE + .05), H.S(H.te2) + H.rise, 0, sd)[0])]
        hb.sweep(path, [(x * sd, y) for x, y in RAIL], 'timber', side=(sd, 0, 0), seed=2)

    LYS = [[(-.055, -.17), (.055, -.17), (.030, -.02), (.075, .10), (0, .24), (-.075, .10), (-.030, -.02)], [(.035, -.05), (.12, .08), (.19, .06), (.17, -.03), (.13, .01), (.05, -.13)], [(-.035, -.05), (-.05, -.13), (-.13, .01), (-.17, -.03), (-.19, .06), (-.12, .08)], [(-.10, -.075), (.10, -.075), (.10, -.035), (-.10, -.035)]]

    def lilies(s, sd, part, j):
        """Golden lilies along a castle's side, three strakes of blue high."""
        H = s.H; base, y0, y1 = {'upper': (s.NS, -H.L / 2 - .1, H.yb - .75), 'poop': (200, -H.L / 2 - .1, H.yp - .65), 'fore': (100, H.yf + .60, H.raw(.975, H.top(1)).y)}[part]; mid = s.zline(base + j + (1 if part == 'fore' else 1)); n = max(1, round((y1 - y0) / .78))
        for i in range(n):
            y = y0 + (y1 - y0) * (i + .5) / n; z = mid(H.t_of(y)) + (.12 if part != 'fore' else 0); t = H.t_at(y, z)
            if part == 'upper' and any(d == sd and w[:1] == 'q' and abs(q - y) < .72 for (d, q), w in zip(s.hd['mounts'], s.what)): continue
            if any(w[1] == sd and w[2] <= base + j + 1 and w[3] >= base + j and w[4] - .3 < y < w[5] + .3 for w in s.hd['wounds']): continue
            p, na = H.at(t, z, .014, sd); al = V(0, 0, 1).cross(na).normalized(); up = na.cross(al).normalized(); [s.hull.plate([(a * 1.15, b * 1.15) for a, b in O], .012, p, along=al, up=up, m=s.GOLD) for O in s.LYS]

    def cord(s, sd):
        """The cord of St Francis, with its knots, carved along the foot of her castles' paint: Anne of Brittany's own badge."""
        H = s.H
        for base, j, t0, t1 in ((s.NS, 4, .004, H.te - .02), (200, 3, .004, H.te2 - .02), (100, 5, H.ts + .02, .975)):
            f = s.zline(base + j); ts = [t0 + (t1 - t0) * i / 40 for i in range(41)]; P = [H.at(t, f(t) + .12, .085, sd)[0] for t in ts]; s.hull.tube(P, .034, 6, m=s.GOLD); run = 0.0
            for a, b in zip(P, P[1:]):
                run += (b - a).length
                if run > 1.15: run = 0.0; d = (b - a).normalized(); [s.hull.ring(b + d * q, .050, .022, d, 10, 5, m=s.GOLD) for q in (-.045, 0, .045)]; s.hull.tube([b + V(.02 * sd, 0, -.03), b + V(.03 * sd, .02, -.12), b + V(.02 * sd, -.01, -.21)], .018, 5, m=s.GOLD)

    def badge(s, pt):
        """What is carved high on her stern: the Tudors' rose, or the three lilies of France under a crown."""
        H, hb = s.H, s.hull; z = H.S(0) + H.rise + H.rise2 * .60; c = pt(z, 0, .06); u = V(0, .1, 1).normalized(); x = V(1, 0, 0); n = V(0, -1, .1).normalized()
        if s.hd['badge'] == 'rose':
            hb.lathe([(0, 0), (.66, 0), (.70, .02), (.70, .05), (.66, .07), (0, .07)], c + V(0, .05, 0), n, 28, kind='paint', hard=.6); hb.ring(c, .69, .035, n, 30, 6, m=s.GOLD)
            for r, k, m, d in ((.36, .24, 'red', .03), (.20, .155, None, .065)):
                for i in range(5): a = math.pi / 2 + i / 5 * math.tau + (.63 if m is None else 0); q = c + n * d + (x * math.cos(a) + u * math.sin(a)) * r; hb.lathe([(k, 0), (k * .9, .035), (0, .05)], q, n, 12, m=0 if m else s.WHITE, kind=m, hard=1.5)
            hb.lathe([(.10, 0), (.08, .05), (0, .06)], c + n * .10, n, 12, m=s.GOLD, hard=2)
        else:
            hb.plate([(-.62, .60), (.62, .60), (.62, -.10), (.42, -.52), (0, -.80), (-.42, -.52), (-.62, -.10)], .06, c, x, u, 'paint', seed=0); O = [(-.62, .60), (.62, .60), (.62, -.10), (.42, -.52), (0, -.80), (-.42, -.52), (-.62, -.10)]; hb.tube([c + n * .035 + x * a + u * b for a, b in O], .035, 6, m=s.GOLD, closed=True)
            for a, b in ((-.29, .24), (.29, .24), (0, -.32)): [hb.plate([(p * 1.25, q * 1.25) for p, q in L], .03, c + n * .045 + x * a + u * b, x, u, m=s.GOLD) for L in s.LYS]
            hb.beam(c + u * .70 - x * .40, c + u * .70 + x * .40, .10, .10, m=s.GOLD, up=u); [hb.plate([(-.07, 0), (.07, 0), (.045, .14), (0, .22), (-.045, .14)], .05, c + u * .74 + x * (i * .185), x, u, m=s.GOLD) for i in (-2, -1, 0, 1, 2)]

    def zigzag(s, sd, part, j):
        """A row of painted triangles along strake j of a castle's side, white on her colour."""
        H = s.H; base, y0, y1 = {'upper': (s.NS, -H.L / 2 - .25, H.yb - .55), 'poop': (200, -H.L / 2 - .25, H.yp - .50), 'fore': (100, H.yf + .45, H.raw(H.tf, H.S(H.tf)).y - .12 if H.tf < 1 else H.L / 2)}[part]; lo, hi = s.zline(base + j), s.zline(base + j + 1); n = max(1, round((y1 - y0) / .42))
        for i in range(n):
            P = []
            for f, v in ((i + .06, .10), (i + .94, .10), (i + .5, .90)): y = y0 + (y1 - y0) * f / n; tt = H.t_at(y, lo(H.t_of(y))); P.append(H.at(tt, lo(tt) + (hi(tt) - lo(tt)) * v, .009, sd))
            if not any(w[1] == sd and w[2] <= base + j <= w[3] and w[4] - .3 < P[2][0].y < w[5] + .3 for w in s.hd['wounds']): s.hull.face([p for p, _ in P], [q for _, q in P], [s.trim.uv('paint2', 0, .1 + i * .01, v) for v in (.3, .3, .6)])

    def crenel(s, sd):
        """Battlements along the castles' rails."""
        H, hb = s.H, s.hull; run = [(.012, H.te - .03)] + ([(H.ts + .03, .975)] if H.over else [])
        for t0, t1 in run:
            y0, y1 = H.raw(t0, H.top(t0)).y, H.raw(t1, H.top(t1)).y; n = max(1, round((y1 - y0) / .80))
            for i in range(n):
                y = y0 + (y1 - y0) * (i + .5) / n; t = H.t_at(y, H.S(H.t_of(y)) + (H.rise if y < 0 else H.frise)); z = H.top(t); p, na = H.at(t, z - .01, -.045, sd); al = V(0, 0, 1).cross(na).normalized(); w = (y1 - y0) / n * .29
                hb.plate([(-w, .04), (w, .04), (w, .40), (-w, .40)], .075, p, along=al, up=(0, 0, 1), kind='oak', seed=i); hb.beam(p + V(0, 0, .425) - al * (w + .025), p + V(0, 0, .425) + al * (w + .025), .13, .055, 'timber', up=(0, 0, 1), seed=i)

    def pavis(s, sd):
        """The shields of the knights aboard, hung along the poop and the forecastle: white, with the cross of the Order of Christ."""
        H, hb = s.H, s.hull
        for y0, y1 in ((-H.L / 2 + .15, H.yp - .30), (H.yf + .55, H.raw(.978, H.top(1)).y)):
            n = int((y1 - y0) / .56)
            for i in range(n + 1):
                y = y0 + (y1 - y0) * i / n; z = H.top(H.t_of(y)) - .42; t = H.t_at(y, z); p, na = H.at(t, z, .062, sd); al = V(0, 0, 1).cross(na).normalized(); up = na.cross(al).normalized()
                hb.plate([(-.20, .27), (.20, .27), (.20, -.02), (.13, -.18), (0, -.29), (-.13, -.18), (-.20, -.02)], .025, p, along=al, up=up, m=s.WHITE); q = p + na * .016
                for O in ([(-.028, -.20), (.028, -.20), (.028, .22), (-.028, .22)], [(-.15, .02), (.15, .02), (.15, .076), (-.15, .076)]): hb.plate(O, .008, q, along=al, up=up, kind='red' if 'red' in s.trim.rows else 'paint', seed=i)

    def gunroom(s):
        """The steerage under the quarterdeck, where guns stand at lidded ports: its deck, and darkness round it (seen only through the ports)."""
        H = s.H; ys = [y for (d, y), w in zip(s.hd['mounts'], s.what) if w in ('lid', 'under')]; aft = [y for y in ys if y < H.yb]; low = {q: [y for (d, y), w in zip(s.hd['mounts'], s.what) if w == q] for q in s.tiers}
        if aft: s.room(max(min(aft) - 1.5, -H.L / 2 + .15), H.yb, H.main_deck, (H.dr if s.sp.get('castle') else H.rise) - .06)
        if any(y > H.yf for y in ys): s.room(H.yf, H.yw - .15, H.main_deck, H.frise - .06)
        cab = [y for (d, y), w in zip(s.hd['mounts'], s.what) if w == 'qlid']
        if cab: s.room(min(cab) - 1.4, H.yp, lambda t: H.main_deck(t) + H.rise, H.rise2 - .06)
        for i, (q, ys_) in enumerate(low.items()):
            nx = list(s.tiers)[i + 1] if i + 1 < len(s.tiers) else None
            if ys_: s.room(min(ys_) - 1.4, max(ys_) + s.hd.get('roomf', 1.4), (lambda t, q=q: s.lowdeck(t, q)), (lambda t, nx=nx: s.lowdeck(t, nx) - .06) if nx else None)

    def lowdeck(s, t, w='low'): return s.zline(s.tiers[w][0])(t) - s.tiers[w][1]

    def room(s, a, b, deck, high):
        H, hb = s.H, s.hull; D = lambda pts, n: hb.face(pts, n, [s.trim.uv('dark', 0, i * .1, .5) for i in range(len(pts))])
        k = max(10, round((b - a) / .9)); Y = [a + (b - a) * i / k for i in range(k + 1)]; tt = [H.t_of(y) if y < 0 else H.t_at(y, deck(H.t_of(y))) for y in Y]; z = [deck(t) for t in tt]; W = [H.inner(t, q) + .02 for t, q in zip(tt, z)]; tc = [H.t_of(y) if y < 0 else H.t_at(y, q + (high if high and not callable(high) else 1.6)) for y, q in zip(Y, z)]; c = [high(t) for t in tc] if callable(high) else [deck(t) + high for t in tc] if high else [H.main_deck(t) - .06 for t in tc]; C = [H.inner(t, q) + .02 for t, q in zip(tc, c)]          # (Stage 2.76: her bow rakes: what is overhead there belongs to a station farther aft than what is under foot. It had come up through the galleon's forecastle deck)
        for i in range(k):
            for sd in (1, -1):
                for v in range(4): f = v / 4, (v + 1) / 4; hb.face([V(sd * W[i] * f[0], Y[i], z[i]), V(sd * W[i + 1] * f[0], Y[i + 1], z[i + 1]), V(sd * W[i + 1] * f[1], Y[i + 1], z[i + 1]), V(sd * W[i] * f[1], Y[i], z[i])], (0, 0, 1), [s.trim.uv('deck', v, y / 5, u) for y, u in ((Y[i], 0), (Y[i + 1], 0), (Y[i + 1], 1), (Y[i], 1))])
                D([V(0, Y[i], c[i]), V(0, Y[i + 1], c[i + 1]), V(sd * C[i + 1], Y[i + 1], c[i + 1]), V(sd * C[i], Y[i], c[i])], (0, 0, -1)); m = .012 * sd; D([V(m, Y[i], z[i]), V(m, Y[i + 1], z[i + 1]), V(m, Y[i + 1], c[i + 1]), V(m, Y[i], c[i])], (sd, 0, 0))
        D([V(-W[0], a, z[0]), V(W[0], a, z[0]), V(C[0], a, c[0]), V(-C[0], a, c[0])], (0, 1, 0)); D([V(-W[-1], b - .03, z[-1]), V(W[-1], b - .03, z[-1]), V(C[-1], b - .03, c[-1]), V(-C[-1], b - .03, c[-1])], (0, -1, 0))

    def door(s, hb, dx, dw, dh, yb, z0, f=1):
        T = 'timber'
        for q in (-1, 1): hb.box((dx + q * (dw + .03), yb + f * .03, z0 + dh / 2 + .01), (.09, .09, dh + .035), T, seed=q + 3)
        hb.box((dx, yb + f * .03, z0 + dh), (dw * 2 + .15, .09, .09), T); hb.box((dx, yb + f * .035, z0 + .02), (dw * 2, .10, .05), T)
        for i in range(4): hb.box((dx - dw + (i + .5) * dw / 2, yb + f * .012, z0 + dh / 2), (dw / 2 - .004, .035, dh - .085), 'light', bev=.006, seed=i)
        for z in (.18, dh - .185): hb.box((dx - .06, yb + f * .034, z0 + z), (dw * 1.5, .012, .045), m=s.IRON, bev=.003)
        hb.ring((dx + dw - .12, yb + f * .045, z0 + .45), .035, .007, (0, 1, 0), 10, 5, m=s.IRON)

    # ------------------------------------------------------------------ the forecastle: its sides on the main sheer, hollowed down to the waist; the step up to its deck
    def fore_side(s, sd, RAIL):
        H, hb = s.H, s.hull; lay = s.hd['fore']; m = len(lay); a0 = H.ts + .008; top = lambda t: H.S(t) + H.frise
        class Start:
            h = H.frise; start = True
            def __init__(q, j): q.j = j
            def z0(q, t): return H.frise * q.j / m
            def __call__(q, u): return H.fend(u)
        for j, c in enumerate(lay):
            for a, b, mb in s.runs(sd, 100 + j, a0, min(1.0, H.tf)): s.strake(mb, sd, 100 + j, a, b, s.zline(100 + j), s.zline(101 + j), KIND[c])
            for k in (0, 1): s.strake(hb, sd, 100 + j, H.ts - .03, a0, s.zline(100 + j), s.zline(101 + j), KIND[c] if k == 0 else 'oak', inside=k == 1, ends=Start(j))
        dk = lambda t: H.main_deck(t) + H.frise - .02
        for j in range(3): s.strake(hb, sd, j, a0, min(H.tf, .997 if H.over else .988), (lambda t, j=j: dk(t) + (top(t) - dk(t)) * j / 3), (lambda t, j=j: dk(t) + (top(t) - dk(t)) * (j + 1) / 3), 'oak', inside=True, seed=j * 3 + 4 + sd)
        for t in [H.ts + .022 + .5 / H.L * k for k in range(16) if H.ts + .022 + .5 / H.L * k < min(.965, H.tf - .012)]: a, na = H.at(t, dk(t), -TH - .03, sd); b, _ = H.at(t, top(t) - .02, -TH - .03, sd); hb.beam(a, b, .08, .075, 'timber', up=na, seed=int(t * 90))
        ts = s.stations(a0, min(.996, H.tf)); hb.sweep([V(*H.at(t, top(t), 0, sd)[0]) for t in ts], [(x * sd, y) for x, y in RAIL], 'timber', side=[V(H.at(t, top(t), 0, sd)[1].x, H.at(t, top(t), 0, sd)[1].y, 0) for t in ts], seed=2)
        path = [V(*H.at(H.fend(0) - .004, H.S(H.fend(0)), 0, sd)[0])] + [V(*H.at(H.fend(h), H.S(H.fend(h)) + H.frise * h, 0, sd)[0]) for h in (.02, .08, .18, .32, .48, .64, .78, .89, .96, 1.0)] + [V(*H.at(a0, top(a0), 0, sd)[0])]
        hb.sweep(path, [(x * sd, y) for x, y in RAIL], 'timber', side=(sd, 0, 0), seed=2)

    def fore_step(s):
        H, hb = s.H, s.hull; T = 'timber'; z1, z0 = H.main_deck(H.ts) + H.frise, H.main_deck(H.ts); y = H.yf; w = H.inner(H.ts, z1)
        if H.tf < 1: s.wall()
        if H.frise > 1.5: lx = s.hd['ladders'][1]; s.brk(y, z0, z1, w - .03, lx, -1); return s.bell(y, z1, lx + .80 if abs(lx - .95) < .55 else .95)
        hb.sweep([V(-w - .03, y - .03, z1), V(w + .03, y - .03, z1)], [(-.05, .012), (-.05, -.05), (-.02, -.075), (.06, -.075), (.06, .012)], T, side=(0, 1, 0), seed=1); n = round(2 * w / .168); pw = 2 * w / n
        for i in range(n): x = -w + (i + .5) * pw; hb.box((x, y - .015, (z0 + z1) / 2 - .03), (pw - .004, .05, z1 - z0 - .05), 'oak', bev=.007, seed=i * 5 + 2)
        for i in (range(2) if H.frise > .4 else ()): hb.box((0, y - .16 - (1 - i) * .20, z0 + H.frise * (i + 1) / 3 - .02), (.70, .20, .04), 'light', seed=i, bev=.008)
        if H.frise <= .4: hb.box((0, y - .16, z0 + H.frise / 4), (.80, .26, H.frise / 2), 'light', bev=.012); return
        for q in (-1, 1): hb.plate([(-.50, 0), (0, 0), (0, H.frise * 2 / 3 - .02), (-.24, H.frise * 2 / 3 - .02), (-.27, H.frise / 3), (-.50, H.frise / 3 - .02)], .045, (q * .36, y - .035, z0), (0, 1, 0), (0, 0, 1), T, seed=1)
        s.bell(y, z1)

    def wall(s):
        """The forecastle's front, planked up and down across her bow, with a door out to the head and two small ports; and what is left of her side before it."""
        H, hb = s.H, s.hull; T = 'timber'; t = H.tf; z0, z1, z2 = H.main_deck(t), H.main_deck(t) + H.frise, H.S(t) + H.frise; at = lambda x, z, o=0.0: V(x, H.raw(t, z).y + o, z); w = lambda z: H.raw(t, z).x - .03
        n = round(2 * w(z0) / .17); up = [z0 - .03, H.S(t), z2]
        for i in range(n):
            f = (i + .5) / n * 2 - 1
            for a, b in zip(up, up[1:]):
                x0, x1 = f * w(a), f * w(b)
                if a < H.S(t) - .01 and abs(x0 + .62) < .36: continue
                hb.beam(at(x0, a), at(x1, b), 2 * w(z0) / n - .004, .055, 'oak', up=(0, 1, 0), bev=.006, seed=i * 5 + 3)
        # the door, to port of the bowsprit; over it the planks begin again
        zt = z0 + 1.0; hb.box(at(-.62, (z0 + zt) / 2, .01) , (.66, .05, zt - z0 - .03), 'light', bev=.01, seed=2); [hb.box(at(-.62 + q * .37, (z0 + zt) / 2, .02), (.08, .10, zt - z0), T, seed=q + 2) for q in (-1, 1)]; hb.box(at(-.62, zt, .02), (.84, .10, .08), T); [hb.box(at(-.66, z0 + q, .045), (.50, .014, .05), m=s.IRON, bev=.003) for q in (.22, .78)]
        for sx in (-1, 1): x = sx * w(z1) * .66; hb.box(at(x, z0 + .62, .03), (.42, .06, .42), T, seed=1); hb.box(at(x, z0 + .62, .065), (.33, .02, .33), 'paint', bev=.004); hb.ring(at(x, z0 + .56, .085), .04, .009, (0, 1, 0), 10, 5, m=s.IRON)
        for z, h, d in ((H.S(t), .11, .07), (z1 - .02, .09, .06)): hb.beam(at(-w(z) - .04, z, .04), at(w(z) + .04, z, .04), h, d, T, up=(0, 1, 0), seed=2)
        hb.beam(at(-w(z2) - .06, z2 + .025, 0), at(w(z2) + .06, z2 + .025, 0), .08, .19, T, up=(0, 1, 0), bev=.02, seed=1)
        lay = s.hd['fore']; m = len(lay)
        for j, c in enumerate(lay):                                                             # her bands of paint carried across
            if c in 'pq': a, b = H.S(t) + H.frise * j / m, H.S(t) + H.frise * (j + 1) / m; hb.beam(at(-w(a), (a + b) / 2, .032), at(w(a), (a + b) / 2, .032), b - a - .006, .014, KIND[c], up=(0, 1, 0), bev=.003, seed=j)
        for i in range(-3, 4): x = i * w(z1) * .27; hb.beam(at(x, z1, -.05), at(x, z2 - .02, -.05), .08, .07, T, up=(0, 1, 0), seed=i + 4)
        hd_ = lambda q: H.head(q)
        for sd in (1, -1):
            ts = s.stations(t, .990); s.strake(hb, sd, 3, t, .990, lambda q: H.main_deck(q) - .03, hd_, 'oak', inside=True, seed=5 + sd)
            hb.sweep([V(*H.at(q, hd_(q), 0, sd)[0]) for q in ts], [(x * sd, z) for x, z in [(-TH - .06, -.012), (.05, -.012), (.065, .015), (.05, .06), (-TH - .04, .06)]], T, side=[V(H.at(q, hd_(q), 0, sd)[1].x, H.at(q, hd_(q), 0, sd)[1].y, 0) for q in ts], seed=1)
        s.beakhead()

    def beakhead(s):
        """The beak: two pairs of rails springing from her bows and meeting well before the stem, planked between, a grating to stand on, the long knee under it all."""
        H, hb = s.H, s.hull; T = 'timber'; L = s.hd['beak']; N_ = H.raw(1, H.head(1)); z = N_.z; k = 14
        def bez(a, b, c, d): return lambda f: a * (1 - f) ** 3 + b * 3 * f * (1 - f) ** 2 + c * 3 * f * f * (1 - f) + d * f ** 3
        lay = s.hd['strakes']; j0 = lay.index('pqp'); zA, za = s.zline(j0 + 4), s.zline(j0); A, a_ = H.at(.952, zA(.952), .035, 1)[0], H.at(.945, za(.945), .035, 1)[0]; tip = V(.05, N_.y + L, z + .95)
        U = bez(A, V(A.x * .80, N_.y + .3, z - .02), V(.42, N_.y + L * .62, z + .22), tip); W = bez(a_, V(a_.x * .78, N_.y + .1, z - .86), V(.30, N_.y + L * .55, z - .42), tip + V(-.01, -.22, -.30)); P = lambda f, v, sd: (lambda p: V(p.x * sd, p.y, p.z))(W(f) + (U(f) - W(f)) * v)
        for sd in (1, -1):
            for j, kind in enumerate(('paint', 'paint2', 'paint', 'oak')):
                for o, q in ((0.0, 1), (-.045, -1)):
                    R = [[P(i / k, (j + e) / 4, sd) + V(o * sd, 0, 0) for e in (0, 1)] for i in range(k + 1)]; nn = [(R[min(k, i + 1)][0] - R[max(0, i - 1)][0]).cross(V(0, 0, 1)).normalized() * (1 if sd > 0 else -1) for i in range(k + 1)]; nn = [(-a if a.x * sd < 0 else a) * q for a in nn]
                    hb.grid(R, [[a, a] for a in nn], [[s.trim.uv(kind if q > 0 else 'oak', j + 2, r[0].y / s.trim.U, v) for v in (.04, .96)] for r in R])
            for f, r in ((1.0, (.10, .12)), (0.0, (.10, .13))): pts = [P(i / k, f, sd) + V(.012 * sd, 0, 0) for i in range(k + 1)]; hb.sweep(pts, [(-r[0] / 2, -r[1] / 2), (r[0] / 2, -r[1] / 2), (r[0] / 2 + .015, 0), (r[0] / 2, r[1] / 2), (-r[0] / 2, r[1] / 2)], T, side=(1, 0, 0), seed=int(f) + 1)
            for i in range(1, 7): f = i / 7.4; hb.beam(P(f, .0, sd) + V(.035 * sd, 0, -.02), P(f, 1.0, sd) + V(.035 * sd, 0, .02), .085, .05, T, up=(sd, 0, 0), seed=i)
        for i in range(30):                                                                     # the grating over it
            f = .10 + .78 * i / 29; p = P(f, .55, 1)
            if p.y > N_.y - .15 and p.x > .10: hb.box((0, p.y, p.z), (2 * p.x - .05, .055, .045), 'light', bev=0, seed=i)
        for q in (-.55, 0, .55): a, b = P(.24, .55, 1), P(.84, .55, 1); hb.beam(V(q * a.x, a.y, a.z - .05), V(q * b.x, b.y, b.z - .05), .07, .05, 'light', up=(0, 0, 1), bev=0)
        S_ = lambda q: H.raw(1, q)                                                              # the knee of the head, grown from the stem
        lo = max(.35, z - 3.3); O = [(S_(v).y - .06, v) for v in [lo + (z - .15 - lo) * i / 7 for i in range(8)]] + [(N_.y + L * f, z + q) for f, q in ((.25, -.22), (.5, -.06), (.75, .22), (.94, .56))] + [(N_.y + L * f, z + q) for f, q in ((.96, .40), (.80, -.02), (.60, -.42), (.40, -.80), (.24, -1.18))] + [(S_(z - q).y + o, z - q) for q, o in ((1.62, .62), (2.05, .40), (2.55, .24))] + [(S_(lo).y + .10, lo)]          # (it dies away down the stem; it had been cut off square)
        hb.plate(O, .17, (0, 0, 0), (0, 1, 0), (0, 0, 1), T, seed=1)
        c = V(0, N_.y + L + .02, z + 1.00); hb.lathe([(0, -.13), (.13, -.12), (.16, 0), (.13, .12), (0, .13)], c, (1, 0, 0), 14, kind='timber'); [hb.lathe([(0, 0), (.095, 0), (.075, .03), (0, .045)], c + V(q * .13, 0, 0), (q, 0, 0), 12, m=s.GOLD) for q in (-1, 1)]; hb.cyl(c + V(0, -.32, -.16), c, .11, .13, kind='timber', seg=10)          # a scroll carved at its end
        b0 = s.sprit(.13); kn = V(0, b0.y - .1, z - .50)                                          # the gammoning: the bowsprit lashed down to the knee
        for i in range(5): o = V(0, (i - 2) * .055, 0); hb.tube([b0 + o + V(.17, 0, .02), b0 + o + V(0, 0, .19), b0 + o + V(-.17, 0, .02), kn + o * .8 + V(-.10, 0, 0), kn + o * .8 + V(0, 0, -.08), kn + o * .8 + V(.10, 0, 0)], .021, 6, m=s.ROPE, closed=True)

    def galleries(s):
        """An open gallery round her stern at the great cabin's floor, on carved brackets, with a rail of turned balusters.
        Stage 2.59: along her sides it falls with her sheer, as her wales and painted strakes do: it used to lie level across them."""
        H, hb = s.H, s.hull; T = 'timber'; g = s.hd['gallery']; z = H.main_deck(0) + H.rise + .02; out = g['out']; Y0 = H.raw(0, z).y; ya = Y0 + g['fwd']; X = lambda y: H.raw(H.t_at(y, z), z).x; bend = lambda x: Y0 - out - .18 * (1 - (x / (X(Y0) + out)) ** 2)
        zf = lambda y: z + (H.S(H.t_at(max(y, Y0), z)) - H.S(0)); P = lambda q: V(q[0], q[1], zf(q[1]))
        side = [(X(ya + .8) - .02, ya + .8), (X(ya) + out * .82, ya), (X((ya + Y0) / 2) + out, (ya + Y0) / 2), (X(Y0) + out, Y0 + .1)]; c = X(Y0) + out * .86; back = [(c * f, bend(c * f)) for f in (1, .5, 0, -.5, -1)]; path = side + back + [(-x, y) for x, y in side[::-1]]
        inn = [(X(y) - .10, y) for x, y in side[:-1]] + [(X(Y0) - .10, Y0 + .12)] + [(c * f * .82, Y0 + .12) for f in (1, .5, 0, -.5, -1)]; inn += [(-x, y) for x, y in inn[:4][::-1]]
        for i in range(len(path) - 1):
            q = [path[i], path[i + 1], inn[i + 1], inn[i]]
            for zz, n in ((0, 1), (-.10, -1)): hb.face([V(x, y, zf(y) + zz) for x, y in q], (0, 0, n), [s.trim.uv('deck' if n > 0 else 'oak', 1, x / 5 + y / 5, .1 + .8 * (k > 1)) for k, (x, y) in enumerate(q)])
            a, b = P(path[i]), P(path[i + 1]); d = b - a; o = V(d.y, -d.x, 0).normalized(); ln = d.length
            hb.beam(a - V(0, 0, .06), b - V(0, 0, .06), .10, .20, T, up=(0, 0, 1), seed=i); hb.beam(a + o * .055 - V(0, 0, .06), b + o * .055 - V(0, 0, .06), .012, .11, 'paint', up=(0, 0, 1), bev=0, seed=i)
            hb.beam(a + V(0, 0, .88), b + V(0, 0, .88), .13, .075, T, up=(0, 0, 1), bev=.02, seed=i + 1); hb.beam(a + V(0, 0, .13), b + V(0, 0, .13), .075, .05, T, up=(0, 0, 1), seed=i + 2); k = max(1, round(ln / .20))
            for j in range(1, k): p = a + d * j / k; hb.lathe([(.026, 0), (.028, .06), (.044, .12), (.046, .20), (.024, .32), (.020, .44), (.036, .54), (.026, .60), (.026, .70)], p + V(0, 0, .15), seg=7, kind='light')
        for i, (x, y) in enumerate(path[1:-1]): hb.box((x, y, zf(y) + .42), (.11, .11, .98), T, seed=i, bev=.015); hb.lathe([(.05, 0), (.075, .035), (.065, .10), (0, .14)], (x, y, zf(y) + .91), seg=10, m=s.GOLD)
        prof = [(0, 0), (.96, 0), (.93, -.10), (.72, -.16), (.52, -.34), (.34, -.42), (.20, -.62), (0, -.72)]                # the brackets, two curves and a drop
        for f in (-1, -.66, -.33, 0, .33, .66, 1): x = f * X(Y0) * .92; zz = z - .16; hb.plate([(a * out * 1.05, b) for a, b in prof], .10, (x, H.raw(0, zz - .3).y + .10, zz), (0, -1, 0), (0, 0, 1), T, seed=int(f * 3) + 4)
        for sd in (1, -1):
            for y in (ya + .02, (ya + Y0) / 2, Y0 + .30): zz = zf(y) - .16; hb.plate([(a * out * .92, b) for a, b in prof], .10, (sd * (X(y) - .10), y, zz), (sd, 0, 0), (0, 0, 1), T, seed=3)
            y = Y0 + 1.15; zd = zf(y); tt = H.t_at(y, zd + .5); p, na = H.at(tt, zd + .5, .03, sd); q, _ = H.at(tt, zd + 1.5, .03, sd); hb.beam(H.at(tt, zd + .02, .03, sd)[0], q, .72, .05, T, up=na, seed=2); hb.beam(H.at(tt, zd + .06, .055, sd)[0], H.at(tt, zd + 1.46, .055, sd)[0], .56, .03, 'light', up=na, seed=3)          # a door out to it on either side

    def bell(s, y, z1, x=.95):
        """The ship's bell in its little frame on the forecastle's edge."""
        hb, T = s.hull, 'timber'
        for q in (-1, 1): hb.box((x + q * .17, y + .07, z1 + .36), (.065, .08, .72), T, seed=q + 1)
        hb.box((x, y + .07, z1 + .74), (.50, .11, .06), T, bev=.015); hb.lathe([(0, .235), (.035, .23), (.055, .19), (.066, .09), (.100, .01), (.104, 0), (.085, .005), (.05, .10), (0, .12)], (x, y + .07, z1 + .44), seg=14, m=s.GOLD); hb.cyl((x, y + .07, z1 + .67), (x, y + .07, z1 + .72), .012, m=s.IRON, seg=6); hb.cyl((x, y + .07, z1 + .36), (x, y + .07, z1 + .56), .008, .014, m=s.IRON, seg=6)

    # ------------------------------------------------------------------ sweeps, and the benches they are pulled from
    def oars(s):
        H, pr = s.H, s.props
        for sd, tag in ((1, 'R'), (-1, 'L')):
            for k, y in enumerate(s.hd['oars'][sd]):
                t = H.t_of(y); zd = H.main_deck(t); p, na = H.at(t, H.S(t), -TH / 2 - .01, sd); zt = p.z + .165; xt = abs(p.x); xr = H.inner(t, zd) - .80; ap = s.hd.get('apostis'); wb = .86; reach = 2.8 + .08 * H.B
                if ap: xt = s.ap; zt = s.zap + .125; xi = H.inner(t, zd + .4) - .06; c = s.hd['corsia'][0]; xr = (c + xi) / 2 + .04; wb = xi - c - .02; reach = s.hd.get('reach', 4.0 + .08 * H.B); p = V(xt * sd, y, s.zap - .03)
                elif s.hd.get('outrigger', {}).get('gallery'): x0, x1 = s.hd['outrigger']['gallery']; zd = s.zg; xt = x1 + .02; zt = zd + .39; xr = (x0 + x1) / 2 + .02; wb = x1 - x0 - .12; reach = 1.55; p = V(xt * sd, y, zd + .235)
                elif s.hd.get('thwarts'): xi = H.inner(t, zd + .4) - .03; xr = xi * .53; reach = 2.7
                (pr.box((p.x, y, p.z + .085), (.11, .34, .055), 'timber', bev=.012, seed=k) if not ap and not s.hd.get('outrigger') else None); [pr.cyl((p.x, y + q * .065, p.z + .10), (p.x, y + q * .065, p.z + .27), .017, .013, kind='light', seg=6) for q in (-1, 1)]          # the thole pins on their block
                if s.hd.get('thwarts'):                                                    # (an open boat: thwarts from side to side)
                    if sd > 0: pr.box((0, y + .55, zd + .44), (2 * xi, .26, .05), 'light', bev=.012, seed=k + 1); pr.box((0, y + .55, zd + .21), (.10, .10, .42), 'timber', seed=k); pr.box((0, y - .12, zd + .05), (1.5 * xi, .09, .08), 'timber', bev=.015, seed=k + 2); [pr.plate([(-.13, .42), (.13, .42), (.13, .40), (0, .12)], .05, (q * (xi - .03), y + .55, zd), (0, 1, 0), (0, 0, 1), 'timber', seed=k) for q in (-1, 1)]
                else: pr.box((sd * xr, y + .55, zd + .44), (wb, .30, .05), 'light', bev=.012, seed=k + 1)
                for q in (() if s.hd.get('thwarts') else (-wb * .42, wb * .42)): pr.plate([(-.13, 0), (.13, 0), (.10, .20), (.13, .415), (-.13, .415), (-.10, .20)], .045, (sd * xr + q, y + .55, zd), (0, 1, 0), (0, 0, 1), 'timber', seed=k)
                (pr.box((sd * xr, y - .16, zd + .055), (wb - .06, .10, .09), 'timber', bev=.015, seed=k + 2) if not s.hd.get('thwarts') else None)                                                    # (a stretcher for his feet)
                if s.hd.get('loom'): xb = xr; xr = min(xi - .32, max(xr, xt - 2.75)); wb += 2 * (xr - xb)          # (where she narrows her men sit further out, or the loom would be over their heads; it reaches in to the gangway for the others)
                ang = math.atan2(zt - .1, reach); outl = math.hypot(reach, zt - .1); inl = xt - xr + .12; d = V(math.cos(ang), 0, -math.sin(ang)); om = HB(s.trim)
                om.cyl(d * -(inl - .30), d * (outl - .95), .036, .030, seg=8, m=s.SPAR, tile=2.0); om.cyl(d * -(inl + .04 + (wb * .5 - .25 if s.hd.get('loom') else 0)), d * -(inl - .30), .021, .025, seg=8, m=s.SPAR); om.cyl(d * -.16, d * .14, .042, m=s.ROPE, seg=8)
                om.plate([(-.98, -.028), (-.70, -.045), (-.30, -.082), (-.04, -.090), (0, -.070), (0, .070), (-.04, .090), (-.30, .082), (-.70, .045), (-.98, .028)], .032, d * outl, d, (math.sin(ang), 0, math.cos(ang)), 'light', seed=k)
                e = empty('Oar_%s_%d' % (tag, k), (sd * xt, y, zt), s.root); e.rotation_euler = (0, 0, 0 if sd > 0 else math.pi); om.build('OarMesh_%s_%d' % (tag, k), s.M, e); empty('OarGrip_%s_%d' % (tag, k), tuple(d * -(inl - .12)), e); r = empty('Rower_%s_%d' % (tag, k), (sd * xr, y + .55, zd), s.root); r.rotation_euler = (0, 0, math.pi)

    # ------------------------------------------------------------------ ends: transom, stern post, keel and stem
    def ends(s):
        H, hb = s.H, s.hull; n = s.NS; m = len(s.hd['upper']); mp = len(s.hd.get('poop', '')); edges = [s.zline(j)(0) for j in range(n + m + 1)] + [s.zline(201 + j)(0) for j in range(mp)]; zk = H.keel_z(0)
        def pt(z, x, o=0.0): p = H.raw(0, z); return V(x, p.y - o, z)
        nb = V(0, -1, -.1).normalized(); lay = s.hd['strakes'] + s.hd['upper'] + s.hd.get('poop', ''); zb = [zk + (edges[0] - zk) * k / 5 for k in range(6)]
        for i in range(5): a, b = H.raw(0, zb[i]).x, H.raw(0, zb[i + 1]).x; hb.face([pt(zb[i], -a), pt(zb[i], a), pt(zb[i + 1], b), pt(zb[i + 1], -b)], nb, [s.trim.uv('bottom', i, x / 5 + .3 * i, v) for x, v in ((-a, 0), (a, 0), (b, 1), (-b, 1))])
        for j, c in enumerate(lay):
            z, y = edges[j], edges[j + 1]; a, b = H.raw(0, z).x, H.raw(0, y).x; o = .045 if c == 'W' else 0.0; k = KIND[c] if c != 'W' else s.hd.get('wale', 'timber')
            for za, zb_, aa, bb, lean, va, vb in ((z, z + .014, a, a, -.6, 0, .09), (z + .014, y - .014, a, b, 0, .09, .91), (y - .014, y, b, b, .6, .91, 1)):
                hb.face([pt(za, -aa, o - (.012 if lean < 0 else 0)), pt(za, aa, o - (.012 if lean < 0 else 0)), pt(zb_, bb, o - (.012 if lean > 0 else 0)), pt(zb_, -bb, o - (.012 if lean > 0 else 0))], nb + V(0, 0, lean), [s.trim.uv(k, j * 3 + 1, x / 5 + .37 * j, v) for x, v in ((-aa, va), (aa, va), (bb, vb), (-bb, vb))])
            if o:
                for zz, q in ((z, -1), (y, 1)): x = H.raw(0, zz).x; hb.face([pt(zz, -x), pt(zz, x), pt(zz, x, o), pt(zz, -x, o)], (0, 0, q), [s.trim.uv('timber', 1, a_ / 5, v) for a_, v in ((-x, .1), (x, .1), (x, .4), (-x, .4))])
        zt = edges[-1]; zd = H.deck(.004)
        for k in range(3):                                                                    # inside the taffrail
            a, b = zd - .02 + (zt - zd) * k / 3, zd - .02 + (zt - zd) * (k + 1) / 3 + .02 * (k == 2); x, y = H.raw(0, a).x - TH * .5, H.raw(0, b).x - TH * .5; hb.face([pt(a, -x, -TH), pt(a, x, -TH), pt(b, y, -TH), pt(b, -y, -TH)], (0, 1, .1), [s.trim.uv('oak', k * 5 + 2, X / 5 + .2 * k, v) for X, v in ((-x, 0), (x, 0), (y, 1), (-y, 1))])
        fine = H.raw(0, zt).x < .3
        for sd in (1, -1) if not fine else ():                                                # fashion pieces up the corners
            hb.sweep([pt(z, H.raw(0, z).x * sd + .012 * sd, .012) for z0 in [s.sp['tuck'][0] - .10 if 'tuck_' in s.sp else zk + .1] for z in [z0 + (zt + .04 - z0) * i / 16 for i in range(17)]], [(-.09, -.045), (.035, -.045), (.05, -.02), (.05, .045), (-.02, .045), (-.09, .02)], 'timber', side=(sd, 0, 0), seed=1)
        x = H.raw(0, zt).x; fine or hb.sweep([pt(zt + .06 + .10 * math.cos(i / 12 * math.pi - math.pi / 2), -x - .02 + (2 * x + .04) * i / 12, -.02) for i in range(13)], [(-.085, -.05), (.085, -.05), (.10, -.02), (.085, .03), (-.085, .03), (-.10, -.02)], 'timber', side=(0, 1, 0), seed=1)          # the taffrail, a shallow arch
        for i in range(12 if not fine else 0):
            f = lambda q: -x + 2 * x * q / 12; g = lambda q: zt + .02 + .10 * math.cos(q / 12 * math.pi - math.pi / 2)
            for o, nn in ((0, nb), (-TH, -nb)): hb.face([pt(zt - .01, f(i), o), pt(zt - .01, f(i + 1), o), pt(g(i + 1), f(i + 1), o), pt(g(i), f(i), o)], nn, [s.trim.uv('oak', 2, a / 5, b) for a, b in ((f(i), .1), (f(i + 1), .1), (f(i + 1), .6), (f(i), .6))])
        if 'stern' in s.hd: s.stern18()
        if 'gallery' in s.hd: s.galleries(); zz = H.main_deck(0) + H.rise + .86; q = pt(zz, 0, .02); hb.box(tuple(q), (.74, .06, 1.62), 'timber', (.1, 0, 0), .02, 1); hb.box((0, q.y - .035, zz - .02), (.58, .03, 1.50), 'light', (.1, 0, 0), .01, 2); [hb.box((-.06, q.y - .055 - e * .1, zz + e), (.42, .012, .05), m=s.IRON, rot=(.1, 0, 0), bev=.003) for e in (-.5, .5)]
        if s.hd.get('sphere'): s.sphere(pt)
        if s.hd.get('badge'): s.badge(pt)
        for z, sx, y, wide in [] if s.hd.get('nolights') or fine else [(z, sx, pt(z, 0).y, H.raw(0, z).x > 1.12) for z in ([H.S(0) - .02] if not H.aftw else [H.S(0) + max(.5, H.rise - H.bul) * .62]) + ([H.main_deck(0) + H.rise + 1.12] if H.rise2 else []) for lw in [min(.66 if not H.rise2 else 1.15, H.raw(0, z).x * .5)] for sx in ((-lw, lw) if not H.rise2 or 'gallery' in s.hd else (-lw, 0, lw) if z > H.S(0) else (-lw, lw))]:                                                                # two small stern lights with shutters
            s.light(V(sx, y, z), .30, .26, (.1, 0, 0))
            for q in ((-1, 1) if wide else ()): hb.box((sx + q * .315, y - .035, z), (.20, .025, .34), 'light', (.1, 0, 0), .008, q + 1)
        if s.hd.get('crenel'):
            x = H.raw(0, zt).x - .25; k = max(3, round(2 * x / .82))
            for i in range(k): a = -x + 2 * x * (i + .5) / k; w = x / k * .58; q = pt(zt, a, -.05); hb.box((a, q.y, zt + .30), (2 * w, .075, .36), 'oak', bev=.008, seed=i); hb.box((a, q.y, zt + .50), (2 * w + .05, .13, .055), 'timber', seed=i)
        KP = [(-.075, .03), (.075, .03), (.075, -.13), (.055, -.16), (-.055, -.16), (-.075, -.13)]
        if 'box' in s.sp: pass                                                                 # (flat-bottomed: no keel to see)
        elif s.sp.get('straight'): hb.sweep([H.raw(0, H.keel_z(0)) + V(0, -.04, 0), H.raw(1, H.keel_z(1)) + V(0, .04, 0)], KP, 'timber', seed=2)
        else: hb.sweep([V(0, -H.L / 2 - .04, H.keel_z(0))] + [V(0, H.y(t), H.keel_z(t)) for t in [i / 40 for i in range(1, 33)]], KP, 'timber', seed=2)
        st = ([H.raw(1, H.keel_z(1) + (.02 - H.keel_z(1)) * i / 7) + V(0, .02, 0) for i in range(7)] if s.sp.get('straight') else [V(0, H.y(t), H.keel_z(t) - .02) for t in (.785, .81, .84, .87, .895, .915, .935, .952, .967, .98, .99)]) + [H.raw(1, .02 + ((H.S(1) if H.tf > 1 else H.head(1)) - .02) * i / 14) + V(0, .02, 0) for i in range(15)] + ([] if H.tf < 1 else [H.raw(1, H.S(1) + H.frise * i / 4) + V(0, .02, 0) for i in range(1, 5)] if H.frise else []); top = st[-1]; st += [top + V(0, .07, .16), top + V(0, .13, .32), top + V(0, .20, .46)] if H.tf > 1 and not s.bow_ else [top + V(0, .03, .12)]
        post = s.hd.get('posts', (None, None))
        if s.sp.get('bow_w'): s.prow(); st = None
        elif post[0]: st = st[:-3] if H.tf > 1 and not s.bow_ else st[:-1]; s.post(st, *post[0]); st = None
        if st: hb.sweep(st, [(-.085, -.09), (.085, -.09), (.085, .06), (.045, .13), (-.045, .13), (-.085, .06)], 'timber', seed=1); hb.lathe([(0, 0), (.09, .01), (.11, .07), (.075, .12), (0, .14)], st[-1] + V(0, .012, -.03), (0, .4, 1), 10, kind='timber')
        if not s.sp.get('bow_w'): hb.sweep([V(0, H.raw(1, H.top(1)).y - q, H.top(1) - .10 - q * .10) for q in (0.02, .16, .30, .42)], [(-.24, 0), (.24, 0), (.24, .10), (-.24, .10)], 'timber', seed=4)          # breasthook
        if H.sharp and not H.aftw:                                                            # her sternpost, the match of the stem
            a = [pt(z, 0, .02) for z in [zk - .10 + (H.top(0) - zk + .10) * i / 14 for i in range(15)]]; s.post(a, *(post[1] or (.22, .1)))
            hb.sweep([V(0, H.raw(0, H.top(0)).y + q, H.top(0) - .10 - q * .10) for q in (.02, .16, .30, .42)], [(-.24, 0), (.24, 0), (.24, .10), (-.24, .10)], 'timber', seed=4)
        else: hb.sweep([pt(z, 0, .06) for z in [zk - .10 + ((s.hd['postz'] if 'postz' in s.hd else H.S(0) + .55 if H.rise2 else zd - .25) - zk) * i / 8 for i in range(9)]], [(-.08, -.08), (.08, -.08), (.08, .08), (-.08, .08)], 'timber', seed=2)          # sternpost
        if s.hd.get('clouds'): s.clouds(pt)
        # kevels to belay to; bitts forward
        for sd in (1, -1):
            for y in [y for q in s.hd['belay'].values() for y in q]:
                t = H.t_of(y); p, _ = H.at(t, H.top(t) - .13, -TH - .06, sd); hb.box(p, (.06, .07, .09), 'timber', bev=.01); hb.cyl(p + V(-.03 * sd, -.17, .035), p + V(-.03 * sd, .17, .035), .022, kind='light', seg=8)
        yb = s.hd.get('bitts', 5.55)
        if yb is None: return
        zb = H.deck_y(yb)
        for sx in (-.2, .2): hb.box((sx, yb, zb + .27), (.12, .12, .60), 'timber', bev=.02, seed=2)
        hb.cyl((-.38, yb - .02, zb + .40), (.38, yb - .02, zb + .40), .05, kind='timber', seg=10)

    def prow(s):
        """A flat bow, as the Chinese and the Koreans build: planked across (or up and down), a heavy beam over its head, and her sides running on past it like a pair of horns."""
        H, hb = s.H, s.hull; o = s.hd.get('prow', {}); T = 'timber'; lay = s.hd['strakes'] + s.hd.get('fore', ''); n = s.NS; E_ = [H.keel_z(1) + .004] + [s.zline(j)(1.0) for j in range(n + 1)] + [s.zline(101 + j)(1.0) for j in range(len(s.hd.get('fore', '')))]; zt = E_[-1]
        X = lambda z: H.raw(1, z).x; pt = lambda z, x, q=0.0: V(x, H.raw(1, z).y + q, z)
        def nn(z): d = H.raw(1, min(zt, z + .1)) - H.raw(1, max(E_[0], z - .1)); return V(0, d.z, -d.y).normalized()
        for j, (a, b) in enumerate(zip(E_, E_[1:])):
            c = 'b' if j == 0 else lay[j - 1]; kind = 'oak' if c == 'W' else KIND[c]
            if o.get('up') and j: continue
            if o.get('paint') and j > o['paint'][0]: kind = o['paint'][1]
            for k in range(3): u, v = a + (b - a) * k / 3, a + (b - a) * (k + 1) / 3; hb.face([pt(u, X(u)), pt(u, -X(u)), pt(v, -X(v)), pt(v, X(v))], nn((u + v) / 2), [s.trim.uv(kind, j * 3 + 2, x / 5 + .31 * j, w) for x, w in ((X(u), k / 3), (-X(u), k / 3), (-X(v), (k + 1) / 3), (X(v), (k + 1) / 3))])
        if o.get('up'):                                                                       # heavy planks standing side by side
            k = max(5, round(2 * X(zt) / .34)); Z = [E_[1] + (zt - E_[1]) * i / 8 for i in range(9)]
            for i in range(k):
                f, g = -1 + 2 * i / k, -1 + 2 * (i + 1) / k
                for u, v in zip(Z, Z[1:]): hb.face([pt(u, g * X(u)), pt(u, f * X(u)), pt(v, f * X(v)), pt(v, g * X(v))], nn((u + v) / 2), [s.trim.uv('oak', i * 3 + 1, z / 5 + i * .21, w) for z, w in ((u, 1), (u, 0), (v, 0), (v, 1))])
            for f in (.36, .72): z = E_[1] + (zt - E_[1]) * f; hb.box(pt(z, 0, .03), (2 * X(z) + .10, .07, .16), T, rot=(-math.atan2(nn(z).z, nn(z).y) * -1, 0, 0), seed=3, bev=.012)
        zd = H.deck(.984) - .04
        for k in range(4): a, b = zd + (zt - zd) * k / 4, zd + (zt - zd) * (k + 1) / 4; hb.face([pt(a, -X(a) + .04, -TH), pt(a, X(a) - .04, -TH), pt(b, X(b) - .04, -TH), pt(b, -X(b) + .04, -TH)], -nn(b), [s.trim.uv('oak', k * 5 + 1, x / 5 + .2 * k, v) for x, v in ((-X(a), 0), (X(a), 0), (X(b), 1), (-X(b), 1))])
        a, b = .972, .9985; za = H.deck(.984); ya, yb_ = H.raw(a, za).y, H.raw(1, za).y - TH + .02; wa, wb = H.inner(a, za) + .02, X(za) - .03          # (the last of the deck and the lining, up into the corners)
        for i in range(12): f, g = -1 + i / 6, -1 + (i + 1) / 6; hb.face([V(f * wa, ya, H.deck(a) + .003), V(g * wa, ya, H.deck(a) + .003), V(g * wb, yb_, za + .003), V(f * wb, yb_, za + .003)], (0, 0, 1), [s.trim.uv('deck', i, y_ / 5, v) for y_, v in ((ya, 0), (ya, 1), (yb_, 1), (yb_, 0))])
        for sd in (1, -1):
            for k in range(3):
                d = lambda t, q: H.deck(min(t, .984)) - .03 + (H.top(t) - H.deck(min(t, .984)) + .03) * q / 3; P = [[H.at(t, d(t, q), -TH - .004, sd)[0] for q in (k, k + 1)] for t in (a, .985, b)]; hb.grid(P, [[-H.at(t, H.S(t), 0, sd)[1]] * 2 for t in (a, .985, b)], [[s.trim.uv('oak', k + 3, r[0].y / 5, v) for v in (.04, .96)] for r in P])
        x = X(zt); hb.box(pt(zt, 0, .03), (2 * x + o.get('beam', .5), .24, .22), T, bev=.03, seed=2); hb.box(pt(zt, 0, -.02) + V(0, 0, .13), (2 * x + .06, .34, .05), T, bev=.012, seed=1)
        for sd in (1, -1):
            z0 = E_[1] - .05; hb.sweep([pt(z, sd * (X(z) + .015), .015) for z in [z0 + (zt - z0) * i / 14 for i in range(15)]], [(-.09, -.045), (.035, -.045), (.05, -.02), (.05, .045), (-.02, .045), (-.09, .02)], T, side=(sd, 0, 0), seed=1)
            l = o.get('horns', 0)
            if l: p = pt(zt, sd * (x + .02), -.05); hb.sweep([p + V(sd * .10 * f * l, l * (.30 * f + .25 * f * f), l * (.10 * f + .85 * f * f)) for f in [i / 8 for i in range(9)]], [(-.07, -.16), (.07, -.16), (.07, .10), (-.07, .10)], o.get('hornkind', T), side=(sd, 0, 0), seed=2, sc=[1 - .45 * i / 8 for i in range(9)])
        for q in ((-.30, .30) if o.get('bitts', True) else ()): hb.box(pt(zt, q * min(1, x), -.26) + V(0, 0, .02), (.13, .13, .72), T, bev=.02, seed=2)

    def clouds(s, pt):
        """Her stern painted, as the shipyards of Fujian do: a sun in the middle, scrolls of cloud about it."""
        H, hb = s.H, s.hull; z = (H.S(0) + H.top(0)) / 2; r = min(.52, (H.top(0) - H.S(0)) * .30); c = pt(z, 0, .02); hb.lathe([(0, 0), (r, 0), (r, .035), (r * .9, .05), (0, .05)], c + V(0, .03, 0), (0, -1, -.1), 26, kind='paint2', hard=.6); hb.ring(c + V(0, -.012, 0), r, .030, (0, 1, .1), 28, 6, m=s.GOLD); hb.ring(c + V(0, -.018, 0), r * .55, .020, (0, 1, .1), 22, 6, m=s.GOLD)
        W = H.raw(0, z).x
        for sx in (1, -1):
            for f, dz, k in ((.42, .12, 1.0), (.66, -.16, .8), (.86, .14, .62)):
                q = [(math.cos(a) * r * k * .62 * (1 - i / 26), math.sin(a) * r * k * .62 * (1 - i / 26)) for i, a in enumerate([j / 20 * math.tau * 1.55 for j in range(21)])]; hb.tube([pt(z + dz + b, sx * (W * f + a), .022) for a, b in q], .020, 5, m=s.GOLD)

    def post(s, path, l, turn, end=None, w=.085):
        """A stem or sternpost carried up past her rail: on from the way it is going, bending by `turn` radians in l metres, and finer to its head."""
        n0 = len(path); d = (path[-1] - path[-2]).normalized(); a = math.atan2(d.z, abs(d.y)); f = 1 if d.y >= 0 else -1; p = path[-1]; path = list(path); n = max(3, round(l / .12)); k = 12 if abs(turn) > 2 else n; n = max(n, k)
        for i in range(n): a += turn / n; p = p + V(0, f * math.cos(a), math.sin(a)) * l / n; path.append(p)
        sc = [1.0] * n0 + [1 - .42 * (i + 1) / n for i in range(n)]
        s.hull.sweep(path, [(-w, -.10), (w, -.10), (w, .05), (w * .5, .12), (-w * .5, .12), (-w, .05)], 'timber', seed=1, sc=sc); s.tips = getattr(s, 'tips', []) + [(path[-1], (path[-1] - path[-2]).normalized(), f)]
        if end == 'ball': s.hull.lathe([(0, -.10), (.07, -.07), (.10, 0), (.07, .07), (0, .10)], path[-1], (1, 0, 0), 12, kind='timber', hard=2)

    def jar(s):
        """Fired clay (a material of its own, once there is something made of it)."""
        if not any(m.name.startswith('Clay') for m in s.M): s.M += [material('Clay', (.30, .12, .055), rough=.9)]
        return next(i for i, m in enumerate(s.M) if m.name.startswith('Clay'))

    def naga(s):
        """A carved serpent's head on her stem: jaws, crest, an eye of shell; and tassels hung from the ends."""
        hb = s.hull; (p, d, f) = s.tips[0]; k = s.hd['naga']; fw = V(0, f * 1.0, .10).normalized(); up = V(0, -.10 * f, 1).normalized(); c = p + d * .05
        hb.plate([(a * k, b * k) for a, b in ((-.20, -.12), (.10, -.14), (.46, -.02), (.56, .10), (.44, .14), (.36, .06), (.16, .08), (.20, .16), (.46, .24), (.58, .36), (.44, .42), (.20, .40), (.04, .48), (-.02, .66), (-.10, .46), (-.24, .56), (-.22, .30), (-.34, .16))], .15 * k, c, fw, up, 'paint', seed=1)
        for sd in (1, -1):
            hb.lathe([(.055 * k, -.01), (.055 * k, .012), (0, .03)], c + (fw * .20 + up * .31) * k + V(sd * .078 * k, 0, 0), (sd, 0, 0), 12, m=s.WHITE if len(s.M) > 8 and s.hd.get('pavis') else s.GOLD, hard=.6); hb.lathe([(.026 * k, .024), (0, .044)], c + (fw * .21 + up * .31) * k + V(sd * .078 * k, 0, 0), (sd, 0, 0), 8, m=s.DARK)
            hb.tube([c + (fw * a + up * b) * k + V(sd * .085 * k, 0, 0) for a, b in ((-.26, .02), (-.05, .0), (.18, .03), (.40, .10))], .018 * k, 6, m=s.GOLD)
        for (q, e, g) in s.tips:                                                              # tassels of dyed fibre
            for i in range(3): t = q - e * (.12 + .17 * i) + V(0, -.04 * g, -.03); hb.lathe([(.012, 0), (.045, -.04), (.060, -.20), (.050, -.34), (0, -.36)][::-1], t + V((i - 1) * .02, -.05 * g, 0), (0, 0, 1), 8, kind='paint2' if 'paint2' in s.trim.rows and i % 2 else 'paint', hard=2)

    def outrigger(s):
        """Booms across her, bamboo floats, and the walkways on them where her paddlers sit."""
        H, hb = s.H, s.hull; o = s.hd['outrigger']; ys = o['booms']; z = H.S(.5) + .09; xf = H.B / 2 + o['off']; a, b = ys[0] - o.get('past', 1.7), ys[-1] + o.get('past', 1.7); T = 'timber'
        for y in ys:
            for q in (-.07, .07): hb.tube([(x, y + q, z + .16 * max(0, 1 - (x / (xf * .72)) ** 2) - (.20 * max(0, (abs(x) / xf - .72) / .28) ** 1.5 if abs(x) > xf * .72 else 0)) for x in [-xf - .25 + (2 * xf + .5) * i / 18 for i in range(19)]], .045, 7, m=s.SPAR)
            for sd in (1, -1):
                for q in (-.07, .07): hb.cyl((sd * (xf - .10), y + q, z - .12), (sd * xf, y + q * 2.4, .20), .026, .024, seg=6, m=s.SPAR); 
                hb.ring((sd * xf, y, .10), .235, .020, (0, 1, 0), 12, 5, m=s.ROPE); hb.ring((sd * (H.edge(H.t_of(y), H.S(H.t_of(y))) - .02), y, z + .02), .11, .018, (1, 0, 0), 10, 5, m=s.ROPE)
        for sd in (1, -1):
            for dx, dz in ((-.13, 0), (.13, 0), (0, .20)):                                     # the float: three great bamboos lashed together, turned up forward
                hb.tube([(sd * xf + dx, y, .02 + dz + .42 * max(0, (y - b + 1.6) / 1.6) ** 2) for y in [a + (b - a) * i / 16 for i in range(17)]], .115, 9, m=s.SPAR)
        if not o.get('gallery'): return
        x0, x1 = o['gallery']; y0, y1 = min(s.hd['oars'][1]) - .55, max(s.hd['oars'][1]) + 1.05; zg = s.zg
        for sd in (1, -1):
            for i in range(5): xa = x0 + (x1 - x0) * i / 5; w = (x1 - x0) / 5 - .015; hb.box((sd * (xa + w / 2), (y0 + y1) / 2, zg - .022), (w, y1 - y0, .035), 'light', bev=.008, seed=i)
            for i in range(int((y1 - y0) / .8) + 1): y = y0 + .1 + (y1 - y0 - .2) * i / int((y1 - y0) / .8); hb.beam((sd * (x0 - .10), y, zg - .07), (sd * (x1 + .06), y, zg - .07), .06, .06, T, seed=i)
            hb.beam((sd * (x1 + .02), y0, zg + .30), (sd * (x1 + .02), y1, zg + .30), .055, .05, 'light', seed=2, bev=.012); [hb.cyl((sd * (x1 + .02), y0 + .05 + (y1 - y0 - .1) * i / 10, zg - .06), (sd * (x1 + .02), y0 + .05 + (y1 - y0 - .1) * i / 10, zg + .29), .022, seg=6, m=s.SPAR) for i in range(11)]
            if o.get('shields'):                                                               # tall shields along the rail
                for i in range(int((y1 - y0) / .62)): y = y0 + .33 + .62 * i; hb.plate([(-.17, -.32), (0, -.42), (.17, -.32), (.19, .30), (0, .40), (-.19, .30)], .03, (sd * (x1 + .065), y, zg + .16), (0, 1, 0), (sd * .10, 0, 1), 'paint' if i % 2 else 'paint2', seed=i); hb.lathe([(.07, 0), (.05, .03), (0, .045)], (sd * (x1 + .085), y, zg + .16), (sd, 0, .0), 10, kind='light', hard=2)

    def stitches(s):
        """Her planks are sewn to one another: a row of stitches along every seam."""
        H = s.H
        for sd in (1, -1):
            for j in range(1, s.NS):
                z = s.zline(j); n = int(H.L * .94 / .24)
                for i in range(n):
                    t = .03 + .94 * (i + (j % 2) * .5) / n
                    if any(c[0] - .004 < t < c[1] + .004 for q in (j - 1, j) for c in s.cuts(sd, q)): continue
                    p, na = H.at(t, z(t), .016 + s.lap * .5, sd); al = V(0, 0, 1).cross(na).normalized(); up = na.cross(al).normalized(); s.hull.beam(p - up * .042 - al * .012, p + up * .042 + al * .012, .016, .014, m=s.ROPE, up=na, bev=0)

    def icebelt(s):
        """The kotsa: a second skin of planks at the waterline, for the ice to grind on."""
        H = s.H; ts = s.stations(.012, .984)
        for sd in (1, -1):
            z = [lambda t, q=q: H.W(t) + q for q in (-.34, -.11, .12, .35)]
            for k in range(3): s.strake(s.hull, sd, 60 + k, .012, .984, z[k], z[k + 1], 'light', off=.055, seed=k)
            for q in (0, 3):                                                                   # its edges, top and bottom
                P = [[H.at(t, z[q](t), o, sd)[0] for o in (-.02, .056)] for t in ts]; s.hull.grid(P, [[V(0, 0, 1 if q else -1)] * 2] * len(ts), [[s.trim.uv('light', 1, p[0].y / 5, v) for v in (.1, .4)] for p in P])

    def vault(s, y0, y1, w, h, zb=None, kind='oak', shape='round', back=True, front=True, door=0.0, over=.0, wall=.0, x0=0.0):
        """A little house on her deck, or a roof on posts (wall: how high they stand): half-round of boards, or a gable of palm thatch."""
        H, hb = s.H, s.hull; z = min(H.deck_y(y0 + (y1 - y0) * i / 6) for i in range(7)) - .02 if zb is None else zb; W = w if callable(w) else (lambda y: w); th = kind == 'thatch'; n = max(2, round((y1 - y0 + 2 * over) / (.34 if th else .16))); mt = 0
        if th: s.M += [material('Thatch', (.36, .26, .125), rough=1)] if not any(m.name.startswith('Thatch') for m in s.M) else []; mt = next(i for i, m in enumerate(s.M) if m.name.startswith('Thatch'))
        prof = [(math.copysign(abs(math.cos(a)) ** .7, math.cos(a)), math.sin(a)) for a in [math.pi * i / 12 for i in range(13)]] if shape == 'round' else [(1.18, -.16), (.92, .14), (.62, .44), (.31, .74), (0, 1.0), (-.31, .74), (-.62, .44), (-.92, .14), (-1.18, -.16)]
        zt = z + wall; m = len(prof)
        for i in range(n):
            a, b = y0 - over + (y1 - y0 + 2 * over) * i / n, y0 - over + (y1 - y0 + 2 * over) * (i + 1) / n; lift = .035 * (i % 2) if th else 0; g = 0 if th else .004
            for q in range(m - 1):
                (xa, za), (xb, zb_) = prof[q], prof[q + 1]
                for o, sg in ((0, 1), (-.05 if not th else -.10, -1)):
                    P = [V(x0 + x * (W(y) + o + lift), y, zt + zz * (h + o + lift)) for x, zz, y in ((xa, za, a + g), (xb, zb_, a + g), (xb, zb_, b - g), (xa, za, b - g))]; nn = V((xa + xb) / 2 / max(.2, W(a)), 0, (za + zb_) / 2 / h + (.35 if th else 0)).normalized() * sg
                    hb.face(P, nn, [s.trim.uv(kind, i, (q + u) / m * .5, v) for u, v in ((0, .05), (1, .05), (1, .95), (0, .95))] if not th else [(q / 2, i), (q / 2 + .5, i), (q / 2 + .5, i + 1), (q / 2, i + 1)], mt)
                if th or i in (0, n - 1): y = a if i == 0 else b; P = [V(x0 + x * (W(y) + o + lift), y if i in (0, n - 1) else b, zt + zz * (h + o + lift)) for x, zz, o in ((xa, za, 0), (xb, zb_, 0), (xb, zb_, -.05 if not th else -.10), (xa, za, -.05 if not th else -.10))]; hb.face(P, (0, -1 if i == 0 else 1, 0), [s.trim.uv('end', 0, .1, .1)] * 4 if not th else [(0, 0)] * 4, mt)
        for y, on, f in ((y0 + .03, back, -1), (y1 - .03, front, 1)):                        # its ends, boarded upright, a door in one
            k = round(2 * W(y) / .17)
            for i in range(k if on else 0):
                x = -W(y) + W(y) * 2 * (i + .5) / k; u = abs(x) / W(y); top = zt + h * ((1 - u ** 2.6) ** .5 if shape == 'round' else max(0, 1 - u * .97)) - .04
                bz = z + door if f > 0 and door and abs(x + W(y) * .3) < .27 else z
                if top - bz > .08: hb.box((x0 + x, y, (bz + top) / 2), (2 * W(y) / k - .004, .045, top - bz), 'oak', bev=.006, seed=i)
        if wall:
            for y in [y0 + .1 + (y1 - y0 - .2) * i / max(1, round((y1 - y0) / 1.3)) for i in range(max(1, round((y1 - y0) / 1.3)) + 1)]:
                for q in (-1, 1): d = H.deck_y(y); hb.cyl((x0 + q * (W(y) * .92 - .05), y, d - .02), (x0 + q * (W(y) * .92 - .05), y, zt + h * .10 - .10), .045, .040, seg=8, m=s.SPAR)
                hb.cyl((x0 - W(y) * .92, y, zt + h * .10 - .13), (x0 + W(y) * .92, y, zt + h * .10 - .13), .035, seg=8, m=s.SPAR)

    # ------------------------------------------------------------------ gun ports, and what shot does
    def ports(s):
        H = s.H; hw = s.hd['port']; n = s.NS; cnt = {1: 0, -1: 0}
        for k, (sd, y) in enumerate(s.hd['mounts']):
            t = H.t_of(y); a, b = H.t_of(y - hw), H.t_of(y + hw); mb = s.lids[k]; tag = 'S' if sd > 0 else 'P'; i = cnt[sd]; cnt[sd] += 1; low = s.what[k] in s.tiers; und = s.what[k] == 'under'; q_ = s.what[k][:1] == 'q'; j0 = s.tiers[s.what[k]][0] if low else n + len(s.hd['upper']) - 3 if q_ else n if und else s.sill; zs, zt = s.zline(j0), (s.zline(j0 + 3) if low or q_ or und else H.S)
            if s.headup.get(k): zt = lambda t, z=zt, h=s.headup[k]: z(t) + h
            lip = .002 if s.lidded[k] else .03
            # the sill and the port's cheeks, seen when it is open (the same from outside and in)
            for tt, q in ((a, 1), (b, -1)): P = [H.at(tt, zs(tt), 0, sd)[0], H.at(tt, zs(tt), -TH, sd)[0], H.at(tt, zt(tt), -TH, sd)[0], H.at(tt, zt(tt), 0, sd)[0]]; s.hull.face(P, (0, q, 0), [s.trim.uv('end', 0, u, v) for u, v in ((0, 0), (.02, 0), (.02, 1), (0, 1))])
            A, na = H.at(a, zs(a), 0, sd); B, nb = H.at(b, zs(b), 0, sd); s.hull.sweep([A - na * TH / 2 + V(0, -.02, -.01), B - nb * TH / 2 + V(0, .02, -.01)], [(-TH / 2 - .05, -.02), (TH / 2 + .02, -.02), (TH / 2 + .02, lip), (-TH / 2 - .05, lip)], 'timber', side=(1, 0, 0), seed=2)
            for tt, q in ((a - .0075, -1), (b + .0075, 1)) if not s.lidded[k] else (): p, _ = H.at(tt, zs(tt) + .06, -TH - .085, sd); s.hull.ring(p, .042, .010, (0, 1, 0), 10, 5, m=s.IRON); s.hull.cyl(p + V(.05 * sd, 0, .035), p + V(-.005 * sd, 0, .035), .018, m=s.IRON, seg=6)
            if s.lidded[k]: s.lid(k, sd, y, t, a, b, tag, i, zs, zt, s.lowdeck(t, s.what[k]) if low else H.main_deck(t) + (H.dr if q_ else 0)); continue
            # the closing piece: an iron socket for a swivel gun in the rail over it, straps inside to hold it
            p, na = H.at(t, H.S(t), -TH / 2 - .015, sd); mb.lathe([(.085, .062), (.085, .085), (.05, .094), (.032, .094), (.032, .070)], p, seg=12, m=s.IRON)
            for q in (-.62, .62): c, nn = H.at(H.t_of(y + q * hw), zs(t) + .155, -TH - .018, sd); mb.box(c, (.014, .05, .33), m=s.IRON, bev=.003, rot=(0, 0, 0))
            m = mb.build('GunPort_%s_%d' % (tag, i), s.M, s.root); zg = H.S(t); yc = sum(H.at(e_, zg, o_, sd)[0].y for e_ in (a, b) for o_ in (0, -TH)) / 4; far = abs(yc - y) > .08; y = yc if far else y; near = (lambda q: H.t_at(q, H.main_deck(t) + .5)) if far else H.t_of          # (Stage 2.25: as lid())
            back = min(H.inner(near(y + q), H.main_deck(t) + .5) for q in ((-.40, 0, .40) if s.key in ('barca', 'barinel') else (-.50, 0, .50))) - s.hd.get('inset', .085); e = empty('GunMount_%s_%d' % (tag, i), (back * sd, y, H.main_deck(t)), s.root); e.rotation_euler = (0, 0, -math.pi / 2 * sd)                 # (square to the keel, and so far in that a carriage's corners clear the bulwark where it curves)
            r = empty('Rail_%s_%d' % (tag, i), ((y - p.y) * sd if far else 0, abs(p.x) - back, H.S(t) + .09 - H.main_deck(t)), e)

    def lid(s, k, sd, y, t, a, b, tag, i, zs, zt, zd):
        """A port in her side with a lid on hinges: GunPort_ is the lid shut, GunOpen_ the same raised, its red inside showing."""
        H = s.H; hw = s.hd['port']; mb = s.lids[k]; z0, z1 = zs(t), zt(t); hh = z1 - z0; n = s.NS
        s.hull.face([H.at(a, zt(a), 0, sd)[0], H.at(b, zt(b), 0, sd)[0], H.at(b, zt(b), -TH, sd)[0], H.at(a, zt(a), -TH, sd)[0]], (0, 0, -1), [s.trim.uv('timber', 0, u, v) for u, v in ((0, 0), (.1, 0), (.1, .5), (0, .5))])
        for yy, q in ((y - hw - .035, 0), (y + hw + .035, 1)): tt = H.t_of(yy); p, na = H.at(tt, z0 - .04, .012, sd); r, _ = H.at(tt, z1 + .06, .012, sd); s.hull.beam(p, r, .07, .05, 'timber', up=na, seed=q)
        p, na = H.at(H.t_of(y - hw - .07), z1 + .035, .016, sd); r, _ = H.at(H.t_of(y + hw + .07), z1 + .035, .016, sd); s.hull.beam(p, r, .07, .06, 'timber', up=na, seed=3)
        for q in (-.55, .55):                                                                 # shut: strap hinges down the planks, a ring to haul it up by
            tt = H.t_of(y + q * hw); p, na = H.at(tt, z1 + .02, .012, sd); r, _ = H.at(tt, z0 + .10, .012, sd); mb.beam(p, r, .055, .014, m=s.IRON, up=na, bev=.003); mb.cyl(p + V(0, -.05, 0), p + V(0, .05, 0), .022, m=s.IRON, seg=8)
        p, na = H.at(t, z0 + .16, .02, sd); mb.ring(p, .045, .010, na, 10, 5, m=s.IRON); mb.build('GunPort_%s_%d' % (tag, i), s.M, s.root)
        up = HB(s.trim); p, na = H.at(t, z1 + .02, .05, sd); d = V(sd * .94, 0, .34).normalized(); nn = V(-sd * .34, 0, .94); e = p + d * hh
        up.beam(p, e, hw * 2 - .02, .055, 'red' if 'red' in s.trim.rows else 'paint', up=nn, seed=1, bev=.008)
        for q in (-.55, .55): c = V(0, q * hw, 0); up.beam(p + c + nn * .034, p + c + nn * .034 + d * hh * .86, .055, .014, m=s.IRON, up=nn, bev=.003); up.cyl(p + c + V(0, -.05, 0), p + c + V(0, .05, 0), .022, m=s.IRON, seg=8)
        for q in (-1, 1): up.tube([p + V(-.03 * sd, q * hw * .8, .42), e - d * .06 + V(0, q * hw * .8, 0) + nn * .03], .011, 5, m=s.ROPE)
        up.build('GunOpen_%s_%d' % (tag, i), s.M, s.root)
        # (Stage 2.25: where her side rakes and curves in, at the bow of a tall ship, the port is not where its station is at the sheer: the gun stands behind the port as cut)
        up_ = z0 - zd > .50; zd = (z0 - .32 if up_ else zd) + s.lifted[k]          # (and where the ports climb with her sheer over a level deck, it stands on a stage, level with its port)
        zg = zd + .72; yc = sum(H.at(e, zg, o_, sd)[0].y for e in (a, b) for o_ in (0, -TH)) / 4; far = abs(yc - y) > .03; y = yc if far else y; near = (lambda q: H.t_at(q, zg)) if far else H.t_of
        back = min(H.inner(near(y + q), zd + .5) for q in (-.50, 0, .50)) - .085; h_ = s.heel[k]; rot = Matrix.Rotation(h_, 3, 'X') @ Matrix.Rotation(-math.pi / 2 * sd, 3, 'Z'); at_ = V(back * sd, y + .66 * math.sin(h_), zd + .66 * math.sin(h_) * math.tan(h_)); o = empty('GunMount_%s_%d' % (tag, i), tuple(at_), s.root); o.rotation_euler = rot.to_euler(); r_ = rot.transposed(); e_ = empty('Rail_%s_%d' % (tag, i), tuple(r_ @ (V(abs(H.at(t, z0, 0, sd)[0].x) * sd - (TH / 2 + .02) * sd, y, z0 + .035) - at_)), o); e_.rotation_euler = (Matrix.Rotation(-h_ * sd, 3, 'Y')).to_euler(); (empty('OnDeck_%s_%d' % (tag, i), (0, 0, 0), o) if s.what[k] in ('deck', 'qdeck') else None)
        if up_: s.hull.box(((back - .95) * sd, y, zd - .04), (2.3, 1.0, .07), 'timber', bev=.008, seed=k)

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
        if s.hd.get('bowsprit'): s.bowsprit(rg, fw)
        s.fly, s.fw = fly, fw

    def colours(s): s.flags(s.fly, s.fw); s.fw.build('Rigging', s.M, s.root)          # (last of all: her ensign has to fly clear of whatever stands by it)

    def lift(s, x, y, z, w):
        """How much higher a flag of width w, its foot at z, must fly at (x, y) not to be blown into an awning or a roof."""
        near = lambda p: math.hypot(p[0] - x, p[1] - y) < w + .08 and z - .10 < p[2] < z + 1.7 and math.hypot(p[0], p[1] - y) > .03 and all(math.hypot(p[0], p[1] - m) > .75 for m in ms)
        ms = [s.H.y(m['t']) for m in s.sp.get('masts', ()) if 't' in m]; q = [p[2] for m in (s.hull, s.props) for p in m.p if near(p)]; return max(0.0, max(q) + .14 - z) if q else 0.0

    def spread(s, ys, sd, low=-1, at=None, top=None):
        """Stage 2.13: her shrouds on this side set between her gun ports, not in front of them: a raised lid would hang in them, and the guns fire through them."""
        H = s.H; hw = s.hd['port'] + .17; bad = []; out = []
        for k, (q, y) in enumerate(s.hd['mounts']):
            if q != sd or s.what[k] in s.tiers and s.tiers[s.what[k]][0] + 3 <= low: continue
            z = H.S(H.t_of(y)) - .4 if not s.lidded[k] else s.zline(s.tier(k)[0])(H.t_of(y)) + .4; f = 0.0 if at is None else max(0.0, min(.9, (z + .2 - at(y)) / (top.z - at(y)))); bad.append((y, f))          # (Stage 2.80: f: how far up the shrouds this port is: they lean to their mast)
        foul = lambda v: any(abs(v + (top.y - v) * f - y if top is not None else v - y) < hw or abs(v - y) < hw - .07 and f < .02 for y, f in bad)
        for y in sorted(ys, reverse=True):
            c = [y + e * i * .02 for i in range(110) for e in (1, -1)]; ok = [v for v in c if not foul(v) and all(abs(v - o) >= .24 for o in out)]; out.append(ok[0] if ok else y)
            if not ok: print('   %s: no place clear of her guns for a shroud at %.2f' % (s.key, y))
        return sorted(out, reverse=True)

    def mast(s, md, rg, fw, order):
        H, hb = s.H, s.hull; lat = md['kind'] == 'lateen'; t = md['t']; y = H.y(t); foot = H.deck(t); h, r0, rake = md['h'], md['r0'], md['rake']; top = V(0, y + h * math.sin(rake), foot + h * math.cos(rake)); ax = (top - V(0, y, foot)).normalized(); at = lambda d: V(0, y, foot) + ax * d; R = lambda d: r0 * (1 - .36 * (d / h) ** 1.4)
        for i in range(6): a, b = h * i / 6, h * (i + 1) / 6; hb.cyl(at(a) - ax * (.05 if i == 0 else 0), at(b), R(a), R(b), seg=16, m=s.SPAR, caps=i in (0, 5), tile=2.0, turns=2)
        hb.lathe([(r0 * 1.0, .16), (r0 * 1.35, .15), (r0 * 1.62, .06), (r0 * 1.75, .055), (r0 * 1.8, 0)][::-1], (0, y, foot), seg=16, kind='timber')
        if md['kind'] == 'junk': return s.junk(md, rg, fw, at, R, ax, top, foot, y)
        for d in ((1.25, 2.5, 3.75, 5.0) if h > 8 else (1.2, 2.4)): [hb.ring(at(d + q * .042), R(d) + .012, .021, ax, 16, 6, m=s.ROPE) for q in (-1, 0, 1)]
        for q in ((-1, 1) if not md.get('top') else ()): hb.beam(at(h - 1.15) + V(q * (R(h) + .045), 0, 0), at(h - .28) + V(q * (R(h) + .03), 0, 0), .08, .20, 'timber', up=(1, 0, 0), seed=q + 1, bev=.02)
        if not md.get('top'): hb.box(at(h - .30), (.62, .20, .09), 'timber', rot=(rake, 0, 0), bev=.02); hb.box(at(h - .30), (.20, .56, .08), 'timber', rot=(rake, 0, 0), bev=.02); hb.lathe([(R(h) * .95, 0), (R(h) * 1.5, .03), (R(h) * 1.5, .10), (.05, .16), (0, .17)], at(h - .02), ax, 12, kind='timber')
        rg.line((0, y, foot), top, r0 + .06, 'mast'); nm = md['name']; rg.capr = R(h * .9) + .035; cap = at(h * .93 - .16) + V(0, 0, .5) if md.get('top') else top          # (Stage 2.13: under a fighting top all her standing rigging, and the lifts of the course, stop short of its floor)
        ch = {}; bot = {1: [], -1: []}; ys = list(md['ys']) if 'ys' in md else [y - .15 - md.get('gap', .6) * k for k in range(md.get('sh', 3))]; tall = y > H.yf and H.over; j = 106 if tall else s.NS + 2 if y < H.yb else s.NS - 2; low = 101 if tall else ([k for k, c in enumerate(s.hd['strakes']) if c == 'W'] + [max(1, s.NS - 3)] * 2)[1 if y < H.yb else 0]; T_ = (lambda yy: H.t_at(yy, s.zline(j)(H.t_of(yy)))) if tall else H.t_of
        if 'chain' in md: j, low = md['chain']; T_ = lambda yy: H.t_at(yy, s.zline(j)(H.t_of(yy)))
        for sd in (1, -1) if md.get('bare') else ():                                         # (no shrouds: a pair of stays aft holds her mast up)
            for q, yb_ in enumerate(md['bare']): e = s.hold(yb_, sd); a_ = top - V(-.10 * sd, .05, .75 + .1 * q); fw.tube([a_, e], .026, 6, m=s.ROPE); fw.ring(e, .07, .02, (0, 1, .3), 10, 5, m=s.ROPE); rg.line(a_, e, .055, 'stay')
        ys0 = ys
        for sd in (1, -1) if not md.get('bare') else ():
            pts = []; ys = s.spread(ys0, sd, low if s.tiers else -1, lambda q: s.zline(j)(max(.001, min(.999, T_(q)))), cap)
            for yy in [ys[-1] - .32] + ys[::-1] + [ys[0] + .32]: tt = T_(yy); pts.append(H.at(tt, s.zline(j)(tt) - .03, .03, sd))
            zc = sum(p.z for p, _ in pts) / len(pts); s.hull.sweep([V(p.x, p.y, zc) for p, _ in pts], [(-.03, 0), (.30 * sd, .0), (.33 * sd, .02), (.33 * sd, .05), (.30 * sd, .07), (-.03, .07)] if sd > 0 else [(.03, 0), (-.30, 0), (-.33, .02), (-.33, .05), (-.30, .07), (.03, .07)], 'timber', side=(1, 0, 0), seed=3)          # the chainwale
            for k, yy in enumerate(ys):
                tt = T_(yy); p, na = H.at(tt, zc, 0, sd); e = V(p.x + .30 * sd, yy, zc + .075); bot[sd].append(e + V(0, 0, .05)); lo, nl = H.at(tt, s.zline(low)(tt) + .06, .075, sd); s.hull.beam(e + V(.035 * sd, 0, .06), lo, .035, .014, m=s.IRON, up=(sd, 0, 0), bev=.003); s.hull.lathe([(0, 0), (.028, .004), (.018, .02), (0, .022)], lo, nl, 8, m=s.IRON)
                hb.ring(e + V(0, 0, .02), .045, .011, (0, 1, 0), 10, 5, m=s.IRON)
            for yy in (ys[-1] - .2, (ys[0] + ys[-1]) / 2, ys[0] + .2): tt = T_(yy); p, na = H.at(tt, zc - .24, .02, sd); s.hull.beam(p, V(H.at(tt, zc, 0, sd)[0].x + .25 * sd, yy, zc + .01), .07, .07, 'timber', seed=2)
        if not md.get('bare'): rg.shrouds(nm, cap + V(0, 0, .3) if md.get('top') else top, bot)
        if lat: return s.lateen(md, rg, top, foot, y)
        nxt = min([m for m in s.sp['masts'] if m['kind'] == 'square' and m['t'] > t], key=lambda m: m['t'], default=None); st = (s.sprit(.42) if s.hd.get('bowsprit') else H.raw(1, H.top(1)) + V(0, .20, .30)) if nxt is None else V(0, H.y(nxt['t']) - nxt['r0'] - .02, H.deck(nxt['t']) + 1.75)          # (her stay: to the stem, or the foot of the mast ahead)
        if nxt: fw.ring((0, H.y(nxt['t']) + .05, H.deck(nxt['t']) + 1.75), nxt['r0'] + .02, .025, (0, 0, 1), 14, 6, m=s.ROPE)
        legs = [st]; sa = cap + V(0, R(h * .93) + .05, -.6)          # (Stage 2.15: the stay leaves the fore side of her mast, not its heart)
        if nxt is None and s.bow_: x = s.bow_['w'] + .10; y_ = H.plat[0] - .12; t_ = H.t_of(y_); legs = [V(q * max(H.edge(t_, H.S(t_)) - .04, .3), y_, H.S(t_) + .08) for q in (-1, 1)]; st = legs[1]          # (a gun platform fills her bow: her stay is a pair, led down before it on either side)
        for l_ in legs[:-1]: fw.tube([sa, l_], .028, 7, m=s.ROPE); fw.ring(l_, .10, .026, (0, 1, .35), 12, 6, m=s.ROPE); rg.line(sa, l_, .06, 'stay')
        fw.tube([sa, st], .034, 7, m=s.ROPE); fw.ring(st, .12, .03, (0, 1, .35), 12, 6, m=s.ROPE); fw.lathe([(0, -.15), (.075, -.09), (.09, 0), (.075, .09), (0, .15)], st + (cap - st).normalized() * .55, (cap - st), 8, m=s.DARK); rg.line(sa, st, .065, 'stay')
        # the pin rail at the mast's foot
        yr = y - .56; T = 'timber'; pins = not (s.hd.get('thwarts') or s.hd.get('nopins'))
        for q in (-.52, .52) if pins else (): hb.box((q, yr, foot + .34), (.09, .09, .72), T, seed=1); hb.lathe([(.035, 0), (.055, .03), (.045, .07), (0, .09)], (q, yr, foot + .70), seg=8, kind='timber')
        if pins: hb.box((0, yr, foot + .52), (1.26, .13, .075), T, bev=.015)
        for i in range(5 if pins else 0): x = -.36 + i * .18; hb.lathe([(.012, -.13), (.016, .02), (.026, .04), (.030, .10), (.022, .16), (0, .175)], (x, yr, foot + .56), seg=8, kind='light'); (hb.tube([(x + .05 * math.cos(a), yr - .035 - .02 * math.sin(a * 2), foot + .30 + .20 * math.sin(a)) for a in [k / 12 * math.tau for k in range(12)]], .014, 5, m=s.ROPE, closed=True) if i % 2 == 0 else None)
        zy = foot + h * .82; yp = y + (zy - foot) * math.tan(rake) + r0 + .12; reach = md['course'] / 2 * math.sin(.55); rt = lambda yy, sd, up, inn: H.at(H.t_of(yy), H.top(H.t_of(yy)) + up, inn, sd)[0]
        cant = md.get('cant', 0.0); req = max(H.deck(min(.999, max(.001, H.t_of(yp + q)))) for q in (-reach - .3, 0, reach + .9)) + 2.0 + s.hd.get('over', 0) + md['course'] * .5 * math.sin(cant); drop = min(md['drop'], zy - .12 - req); be = s.hd['belay'][nm]
        if md.get('cj'):                                                                      # (a crossjack: a yard that only spreads the foot of the topsail)
            cb = HB(s.trim); w_ = md['course']; [cb.cyl((0, 0, 0), (q * w_ / 2, 0, 0), .16, .08, seg=10, m=s.SPAR) for q in (-1, 1)]; cy_ = cb.build('Crossjack', s.M, s.root, (0, yp, zy)); sl = None; [s.fw_tube(fw, rg, V(q * w_ * .46, yp, zy + .1), cap, .018) for q in (-1, 1)]; s.fw_tube(fw, rg, V(0, yp, zy + .1), cap, .03)
            if not hasattr(s, '_plain'): s._plain = sail_tex('sail_%s_top' % s.key, cross='none')
        else: cy_, sl = rg.square(nm, (0, yp, zy), md['course'], drop, True, cap, {q: rt(be[0], q, .075, -.05) for q in (-1, 1)}, {q: rt(be[1], q, .075, -.05) for q in (-1, 1)}, s.square_cloth(), .55)
        if cant:                                                                              # the tanja sail of the Malay seas: an oblong hung aslant, with a boom along its foot
            bm = HB(s.trim); wd = md['course']; bm.cyl((-wd * .54, .06, -.17 - drop), (wd * .54, .06, -.17 - drop), .050, .040, seg=8, m=s.SPAR)
            for i in range(9): u = -.5 + (i + .5) / 9; bm.ring((u * wd * 1.02, .06, -.15 - drop), .07, .012, (1, 0, 0), 8, 4, m=s.ROPE)
            bm.build('Boom_' + nm, s.M, sl)
            for o in (cy_, sl): o.rotation_euler = (0, cant, 0); o.location = (wd * .07 * math.cos(cant), 0, -wd * .07 * math.sin(cant))
        if md.get('top'): top = s.top(md, rg, y, foot, cy_, be, fw)
        if md.get('gaff'): s.spanker(md, rg, fw)
        fw.cyl(top + V(0, 0, .1), top + V(0, 0, 1.4), .028, seg=8, m=s.SPAR); fw.lathe([(0, 0), (.05, .02), (.055, .06), (0, .11)], top + V(0, 0, 1.38), seg=8, m=s.GOLD)
        return top, s.root, top + V(0, 0, 1.0)

    def hold(s, y, sd): H = s.H; return H.at(H.t_of(y), H.top(H.t_of(y)) + .07, -.06, sd)[0]          # (where a stay is made fast)

    def junk(s, md, rg, fw, at, R, ax, top, foot, y):
        """A mast of the East, held up by its step and two stout cheeks at the deck and by nothing else, and the battened sail hoisted on it."""
        H, hb = s.H, s.hull; nm, h, r0 = md['name'], md['h'], md['r0']; T = 'timber'
        for sx in (-1, 1): hb.box((sx * (r0 + .11), y, foot + .52), (.16, .52, 1.12), T, bev=.025, seed=sx + 2)
        for z in (.30, .86): hb.box((0, y - r0 - .13, foot + z), (2 * r0 + .50, .10, .13), T, bev=.015, seed=2); hb.box((0, y + r0 + .13, foot + z), (2 * r0 + .50, .10, .13), T, bev=.015, seed=3)
        for i in range(1, 6): hb.ring(at(h * i / 6.6), R(h * i / 6.6) + .008, .018, ax, 14, 5, m=s.IRON)
        for sx in (-1, 1): hb.beam(at(h - .95) + V(sx * (R(h) + .03), 0, 0), at(h + .10) + V(sx * (R(h) + .02), 0, 0), .07, .24, T, up=(1, 0, 0), bev=.02, seed=sx + 1)
        hb.cyl(at(h - .12) - V(R(h) + .09, 0, 0), at(h - .12) + V(R(h) + .09, 0, 0), .075, kind='light', seg=10); rg.line((0, y, foot), top, r0 + .05, 'mast')
        w, lead, n = md['w'], md.get('lead', .22), md['battens']; pk = md.get('peak', .13); zy = foot + (at(h * .985).z - foot) - .35; a = V(0, 0, 0); ra, rf = (1 - lead) * w * 1.06 + .4, lead * w + .4
        roofs = [(v['y0'] - v.get('over', 0), v['y1'] + v.get('over', 0), H.deck_y((v['y0'] + v['y1']) / 2) + v.get('wall', 0) + v['h'] + v.get('rise', 0) + .25) for v in list(s.hd.get('vaults', ())) + list(s.hd.get('houses', ()))]
        req = max([H.deck_y(max(-H.L / 2 + .1, min(H.L / 2 - .1, y - ra + (ra + rf) * i / 24))) + 2.05 + s.hd.get('over', 0) for i in range(25)] + [z for p, q, z in roofs if q > y - ra and p < y + rf]); zy -= pk * min(md['drop'], (zy - req) / (1 + pk)) * .55; drop = min(md['drop'], zy - .05 - req); p = at((zy - foot) / max(.01, ax.z))
        if not hasattr(s, '_junk'): s._junk = {}
        if n not in s._junk: s._junk[n] = junk_tex('sail_%s_%d' % (s.key, n), n, s.sp.get('sail_cloth', 'bamboo'))
        ys = md.get('sheet', y - ra - .2); ys = max(ys, H.raw(0, H.top(0)).y + .25); st = V(0, ys, H.deck_y(ys) + .16); hb.cyl(st - V(.62, 0, .02), st + V(.62, 0, -.02), .035, kind='light', seg=8); [hb.box(st + V(q * .60, 0, -.09), (.08, .10, .20), T, bev=.01) for q in (-1, 1)]          # (a horse on deck for the sheets)
        rg.capr = R(h) + .15          # (Stage 2.15: halyard and lifts clear of the cheeks at her masthead)
        rg.junk(nm, p, top, r0, w, drop, lead, n, s._junk[n], st, md.get('swing', 1.2), pk, True); print('   %s: foot of the sail %.2f, drop %.2f of %.2f' % (nm, zy - drop, drop, md['drop']))
        fw.cyl(top + V(0, 0, .0), top + V(0, 0, 1.5), .028, seg=8, m=s.SPAR); fw.lathe([(0, 0), (.05, .02), (.055, .06), (0, .11)], top + V(0, 0, 1.48), seg=8, m=s.GOLD); return top + V(0, 0, .1), s.root, top + V(0, 0, 1.1)

    def shelf(s, y0, y1, out, up=.12, wall=0.0, floor=True, maku=False, ends=False, rail=.0, dy=1.1, boards=.30):
        """What stands out over her sides on the ends of her beams: a walkway, a wall of planks with loopholes for the archers (tate-ita), a painted curtain along it."""
        H, hb = s.H, s.hull; T = 'timber'; n = max(1, round((y1 - y0) / dy)); Y = [y0 + (y1 - y0) * i / n for i in range(n + 1)]; Z = lambda y: H.S(H.t_of(y)) + .07 + up; X = lambda y: H.edge(H.t_of(y), H.S(H.t_of(y)))
        for sd in (1, -1):
            for i, y in enumerate(Y):
                hb.beam((sd * (X(y) - .32), y, Z(y) + .04), (sd * (X(y) + out + .16), y, Z(y) + .04), .11, .12, T, up=(0, 1, 0), bev=.015, seed=i); hb.box((sd * (X(y) + out + .165), y, Z(y) + .04), (.012, .09, .09), 'end', bev=0)
                if up > .2: hb.box((sd * (X(y) - .05), y, Z(y) - up / 2), (.09, .10, up), T, seed=i, bev=.01)
            for a, b in zip(Y, Y[1:]):
                xa, xb, za, zb = X(a), X(b), Z(a), Z(b); m = max(2, round(out / .20))
                for k in range(m if floor else 0): f, g = (k + .5) / m, .96 / m; hb.beam((sd * (xa + .05 + (out - .05) * f), a + .004, za + .115), (sd * (xb + .05 + (out - .05) * f), b - .004, zb + .115), (out - .05) * g, .04, 'light', up=(0, 0, 1), bev=.005, seed=k + int(a))
                hb.beam((sd * (xa + out + .02), a + .003, za + .15), (sd * (xb + out + .02), b, zb + .15), .10, .11, T, up=(0, 0, 1), bev=.012, seed=int(a))
                if wall:
                    m = max(1, round((b - a) / boards)); hb.beam((sd * (xa + out), a + .003, za + .20 + wall), (sd * (xb + out), b, zb + .20 + wall), .10, .08, T, up=(0, 0, 1), bev=.012, seed=int(a) + 1)
                    for k in range(m):
                        f = (k + .5) / m; q = V(sd * (xa + (xb - xa) * f + out), a + (b - a) * f, za + (zb - za) * f + .20); an = math.atan2(-(xb - xa) * sd, b - a); wd = (b - a) / m - .008; hole = wall > .7 and k % 3 == 1
                        for u, v in (((0, .56), (.74, 1)) if hole else ((0, 1),)): hb.box(q + V(0, 0, wall * (u + v) / 2), (.045, wd, wall * (v - u)), 'oak', rot=(0, 0, an), bev=.006, seed=k * 5 + int(a * 3))
                        if hole: [hb.box(q + V(0, e * wd * .36, wall * .65), (.046, wd * .28, wall * .18), 'oak', rot=(0, 0, an), bev=0, seed=k) for e in (-1, 1)]
                        if maku: hb.box(q + V(sd * .034, 0, wall * .84), (.012, wd + .004, wall * .30), 'paint' if (k + int(round(a * 2))) % 2 else 'paint2', rot=(0, 0, an), bev=0, seed=k)
                elif rail:
                    m = max(1, round((b - a) / .55))
                    for z, r in ((rail, .035), (rail * .55, .022)): hb.beam((sd * (xa + out), a + .003, za + .20 + z), (sd * (xb + out), b, zb + .20 + z), r * 2, r * 2, 'light', up=(0, 0, 1), bev=.01, seed=1)
                    for k in range(m): f = (k + .5) / m; hb.box((sd * (xa + (xb - xa) * f + out), a + (b - a) * f, za + (zb - za) * f + .20 + rail / 2), (.04, .04, rail), 'light', bev=0, seed=k)
        for y in ((y0, y1) if ends is True else (y1,) if ends else ()):                      # across her, before and behind, with a way through in the middle
            w = X(y) + out; z = Z(y) + .20; k = round((w - .52) / boards)
            for sd in (1, -1):
                for i in range(k): f = .52 + (w - .52) * (i + .5) / k; hb.box((sd * f, y, z + wall / 2 - .10), ((w - .52) / k - .008, .045, wall + .20), 'oak', bev=.006, seed=i)
                hb.box((sd * .50, y, z + wall / 2 - .30), (.09, .09, wall + .75), T, bev=.012, seed=1)
            hb.box((0, y, z + wall), (2 * w + .10, .10, .08), T, bev=.012, seed=2)

    def bamboo(s, runs):
        """A palisade of bamboo lashed along her rails, open where a gun looks out."""
        H, hb = s.H, s.hull; m = s.mat('Bamboo', (.40, .33, .12), .8)
        for sd in (1, -1):
            gaps = [y for (d, y), w in zip(s.hd['mounts'], s.what) if d == sd]
            for y0, y1 in runs:
                k = round((y1 - y0) / .092); p = [y0 + (y1 - y0) * i / k for i in range(k + 1)]; run = []
                for i, y in enumerate(p + [None]):
                    if y is not None and all(abs(y - g) > s.hd['port'] + .16 for g in gaps): t = H.t_at(y, H.top(H.t_of(y))); a = H.at(t, H.top(t) + .03, -.05, sd)[0]; run.append(a); hb.cyl(a, a + V(0, 0, .60 + .035 * ((i * 7) % 5)), .031, .027, seg=6, m=m); continue
                    if len(run) > 2:
                        for z in (.16, .46): [hb.tube([q + V(o * sd, 0, z) for q in run[::4] + [run[-1]]], .022, 5, m=m) for o in (-.048, .048)]; [hb.ring(q + V(0, 0, z), .062, .010, (0, 1, 0), 7, 3, m=s.ROPE) for q in run[::4]]
                    run = []

    def light(s, c, w, h, rot):
        """Stage 2.13: a small window in her stern (outward is -y before `rot`): a deep frame, nothing behind its bars but the dark of the cabin."""
        hb = s.hull; R = Matrix.Rotation(rot[0], 3, 'X'); at = lambda x, o, z: tuple(V(*c) + R @ V(x, -o, z))
        hb.box(at(0, .010, 0), (w + .06, .02, h + .06), 'dark', rot=rot, bev=0)
        for q in (-1, 1): hb.box(at(q * (w / 2 + .035), .045, 0), (.07, .11, h + .14), 'timber', rot=rot, bev=.010, seed=q + 1); hb.box(at(0, .045, q * (h / 2 + .035)), (w + .01, .11, .07), 'timber', rot=rot, bev=.010, seed=q + 4)
        hb.box(at(0, .050, 0), (.020, .020, h), 'timber', rot=rot, bev=0); hb.box(at(0, .050, 0), (w, .020, .020), 'timber', rot=rot, bev=0)

    def clear(s):
        """Stage 2.13: no rope of hers goes through her planking or her gear: one that does is made fast somewhere else, as near as will serve."""
        from mathutils.bvhtree import BVHTree
        bpy.context.view_layer.update(); P, F, H = [], [], s.H
        for m in [s.hull, s.props] + list(getattr(s, 'whole', {}).values()) + list(getattr(s, 'lids', [])): k = len(P); P += [tuple(p) for p in m.p]; F += [tuple(i + k for i in f) for f in m.f]
        tree = BVHTree.FromPolygons(P, F); obs = {o.name: o for o in bpy.data.objects}
        for nm in sorted(obs):
            if not (nm.startswith('Rope_') and nm.endswith('_B') and obs[nm].parent == s.root): continue
            A, B = obs[nm[:-1] + 'A'].matrix_world.translation, obs[nm]; b = B.location.copy()
            def foul(p):
                d = p - A; L_ = d.length; u = d / L_; return L_ > .9 and tree.ray_cast(A + u * .45, u, L_ - .45 - .28)[0] is not None
            if not foul(b): continue
            if b.z > H.deck_y(b.y) + 3.2: print('   %s %s: her %s still touches something aloft' % (s.key, nm, tuple(round(v, 2) for v in b))); continue
            sd = 1 if b.x > 0 else -1; rail = abs(b.x) > .5 * H.edge(max(.01, min(.99, H.t_of(b.y))), H.S(max(.01, min(.99, H.t_of(b.y))))); C = []
            for i in range(0, 41):
                for e in ((1, -1) if i else (1,)):
                    y = b.y + e * i * .25
                    if not -H.L / 2 + .3 < y < H.L / 2 + (.2 if rail else -.6): continue
                    if rail:
                        t = max(.012, min(.988, H.t_of(y))); C += [(i * .25, s.hold(y, sd))] + [(i * .25 + o, H.at(t, H.top(t) - .02, o, sd)[0]) for o in (.10,)]
                        for o in (.35, .7, 1.05, 1.4, 1.8):                    # (over a wall that stands out from her side)
                            q = V((H.edge(t, H.S(t)) + o) * sd, y, H.S(t) + 3.0); g = tree.ray_cast(q, V(0, 0, -1), 3.2)
                            if g[0] is not None and g[1].z > .5 and abs(g[0].x) > abs(b.x) - .15 and g[0].z < H.top(t) + 1.3: C.append((i * .25 + o, g[0] + V(0, 0, .03)))
                    else: C += [(i * .25 + abs(x - b.x), V(x, y, b.z - H.deck_y(b.y) + H.deck_y(y))) for x in (b.x, b.x + .35, b.x - .35, b.x + .7, b.x - .7, b.x + 1.1, b.x - 1.1)]
            C = [(w, p) for w, p in sorted(C, key=lambda c: c[0]) if not foul(p)]
            if not C: print('   %s %s: no better place than %s' % (s.key, nm, tuple(round(v, 2) for v in b))); continue
            p = C[0][1]; B.location = p; s.hull.ring(p - V(0, 0, .01), .05, .012, (0, 1, .3), 10, 5, m=s.IRON); print('   %s %s: %s -> %s' % (s.key, nm, tuple(round(v, 2) for v in b), tuple(round(v, 2) for v in p)))

    def house(s, y0, y1, w, wall, h, x=0.0, door=1, win=True, roof='light', over=.28):
        """A cabin on her deck: boarded walls, latticed windows, a sliding door, and a roof of boards with battens down the seams."""
        H, hb = s.H, s.hull; T = 'timber'; z = min(H.deck_y(y0), H.deck_y(y1)) - .02; zt = z + wall; yc = (y0 + y1) / 2
        for sx in (1, -1):
            k = max(2, round((y1 - y0) / .95)); d = (y1 - y0) / k
            for i in range(k + 1): hb.box((x + sx * w, y0 + d * i, z + wall / 2), (.10, .10, wall), T, seed=i, bev=.012)
            for i in range(k):
                c = y0 + d * (i + .5); wn = win and wall > 1.2; a = .50 if wn else 1.0; hb.box((x + sx * w, c, z + wall * a / 2), (.045, d - .10, wall * a), 'oak', bev=.006, seed=i * 5 + sx)
                if wn: hb.box((x + sx * (w - .012), c, z + wall * .72), (.02, d - .10, wall * .44), 'light', bev=0, seed=9); hb.box((x + sx * (w + .004), c, z + wall * .72), (.012, d - .16, wall * .38), 'dark', bev=0); [hb.box((x + sx * (w + .035), c, z + wall * (.72 + e * .215)), (.09, d - .08, .045), T, bev=.006) for e in (-1, 1)]; [hb.box((x + sx * (w + .052), y0 + d * i + .10 + (d - .20) * q / 7, z + wall * .72), (.022, .020, wall * .42), T, bev=0) for q in range(8)]; hb.box((x + sx * (w + .052), c, z + wall * .72), (.024, d - .10, .022), T, bev=0)
            hb.box((x + sx * w, yc, z + wall * .50), (.07, y1 - y0, .06), T, bev=.01); hb.box((x + sx * w, yc, zt - .03), (.10, y1 - y0 + .1, .10), T, bev=.012)
        for y, f in ((y0, -1), (y1, 1)):
            k = round(2 * w / .24)
            for i in range(k):
                q = -w + 2 * w * (i + .5) / k; top = zt + h * (1 - abs(q) / (w + over)) - .06; open_ = f == door and abs(q) < .42; b = z + min(1.55, wall - .1) if open_ else z; hb.box((x + q, y, (b + top) / 2), (2 * w / k - .005, .045, top - b), 'oak', bev=.005, seed=i * 3 + f)
            if f == door: hb.box((x, y - .02 * f, z + min(1.55, wall - .1) / 2), (.84, .03, min(1.55, wall - .1)), 'dark', bev=0); hb.box((x - .20, y + .02 * f, z + min(1.55, wall - .1) / 2), (.42, .03, min(1.55, wall - .1) - .04), 'light', bev=.006); [hb.box((x + q * .46, y + .01 * f, z + min(1.55, wall - .1) / 2), (.08, .09, min(1.55, wall - .1)), T, bev=.01) for q in (-1, 1)]; hb.box((x, y + .01 * f, z + min(1.55, wall - .1)), (1.0, .09, .08), T, bev=.01)
        ya, yb = y0 - over, y1 + over; k = round((yb - ya) / .30)
        for sx in (1, -1):
            e = V(x + sx * (w + over), 0, zt - .02); r = V(x, 0, zt + h); u = (e - r).normalized(); nn = V(sx * -u.z * sx, 0, abs(u.x)).normalized(); nn = V(sx * abs(u.z), 0, abs(u.x))
            for i in range(k): c = ya + (yb - ya) * (i + .5) / k; hb.beam(r + V(0, c, 0), e + V(0, c, 0), .05, (yb - ya) / k - .006, roof, up=nn, bev=.006, seed=i); (hb.beam(r + V(0, c + (yb - ya) / k / 2, 0) + nn * .035, e + V(0, c + (yb - ya) / k / 2, 0) + nn * .035, .035, .05, T, up=nn, bev=0, seed=i) if i < k - 1 else None)
            for y in (ya + .02, yb - .02): hb.beam(r + V(0, y, 0) + nn * .02, e + V(0, y, 0) + nn * .02 + u * .05, .13, .06, T, up=nn, bev=.012, seed=2)
        hb.box((x, (ya + yb) / 2, zt + h + .05), (.17, yb - ya + .16, .11), T, bev=.025, seed=1)

    def top(s, md, rg, y, foot, course, be, fw=None):
        """The fighting top, the topmast fidded through it, and a topsail sheeted to the course's yard. Returns the topmast's head."""
        H, hb = s.H, s.hull; h, rake, r0 = md['h'], md['rake'], md['r0']; zt = foot + h * .93; ty = y + h * .93 * math.sin(rake); r = md.get('tr', .72 + .025 * h); tm = md['topmast']; hd_ = V(0, ty, zt + tm)
        for q in (-1, 1): hb.box((q * .22, ty, zt - .13), (.11, r * 1.7, .12), 'timber', bev=.015); hb.box((0, ty + q * .22, zt - .06), (r * 1.7, .11, .10), 'timber', bev=.015)
        k = 9
        for i in range(k): x0, x1 = -r + 2 * r * i / k, -r + 2 * r * (i + 1) / k; w = math.sqrt(max(0, r * r - max(abs(x0), abs(x1)) ** 2 * .98)) if i not in (0, k - 1) else r * .42; hb.box(((x0 + x1) / 2, ty, zt + .02), ((x1 - x0) - .008, max(.3, 2 * w), .045), 'deck', bev=.006, seed=i)
        hb.lathe([(r * .98, 0), (r * 1.12, .62)], (0, ty, zt + .01), seg=22, kind='oak', seed=2); hb.lathe([(r * 1.06, .62), (r * .93, .03)], (0, ty, zt + .01), seg=22, kind='oak', seed=3)
        for z, a in ((.03, 1.0), (.62, 1.12)): hb.lathe([(r * a - .05, -.03), (r * a + .035, -.03), (r * a + .045, .0), (r * a + .035, .035), (r * a - .05, .035)], (0, ty, zt + z), seg=22, kind='timber', hard=.5)
        hb.cyl((0, ty, zt - .55), tuple(hd_), r0 * .60, r0 * .36, seg=12, m=s.SPAR, tile=2.0, turns=2); [hb.ring((0, ty, zt + z), r0 * .72, .02, (0, 0, 1), 14, 5, m=s.ROPE) for z in (.75, .80, -.40, -.35)]; hb.lathe([(r0 * .5, 0), (r0 * .75, .03), (r0 * .75, .10), (0, .17)], hd_ - V(0, 0, .04), seg=10, kind='timber')
        rg.line((0, ty, zt - .5), hd_, r0 * .6 + .06, 'mast'); rg.line((-r, ty, zt + .3), (r, ty, zt + .3), .34, 'top'); rg.line((0, ty - r, zt + .3), (0, ty + r, zt + .3), .34, 'top')
        rg.capr = r0 * .36; z2 = zt + tm * .84; yp = ty + r0 * .5 + .16; rt = lambda yy, sd: H.at(H.t_of(yy), H.top(H.t_of(yy)) + .075, -.05, sd)[0]
        if not hasattr(s, '_plain'): s._plain = sail_tex('sail_%s_top' % s.key, cross='none')
        s.heads[md['name']] = (V(0, ty, zt), hd_); md['_zt'], md['_r'] = zt, r
        tyo, _ = rg.square(md['name'] + 'Top', (0, yp, z2), md['topsail'], tm * .84 - .98, False, hd_, {q: rt(be[2], q) for q in (-1, 1)}, {q: V(q * (md['course'] / 2 - .2), 0, .05) for q in (-1, 1)}, s._plain, .55, sheet_parent=course)
        return s.gallant(md, rg, fw, ty, hd_, tyo) if md.get('gal') else hd_

    def sprit(s, f):
        """A point f of the way along the bowsprit from where it lies on the forecastle's rail (f < 0: inboard of it) to its end."""
        b = s.hd['bowsprit']; o = s.H.raw(1, s.H.top(1)) + V(b.get('heel', .24), 0, .30); return o + V(0, math.cos(b['ang']), math.sin(b['ang'])) * b['len'] * f

    def bowsprit(s, rg, fw):
        """The bowsprit, stepped below and lying over the forecastle's rail beside the stem; and the spritsail slung under it."""
        b = s.hd['bowsprit']; H = s.H; a, o, e = s.sprit(-.42 if H.tf > 1 else -.24), s.sprit(0), s.sprit(1); d = (e - a).normalized(); n = 5
        for i in range(n): p, q = a + (e - a) * i / n, a + (e - a) * (i + 1) / n; r = lambda f: b.get('r', .23) * (1 - .478 * f); s.hull.cyl(p, q, r(i / n), r((i + 1) / n), seg=14, m=s.SPAR, caps=i in (0, n - 1), tile=2.0, turns=2)
        [s.hull.ring(o + d * (k * .05 - .1), b.get('r', .23) - .015, .022, d, 14, 6, m=s.ROPE) for k in range(5)]; rg.line(a, e, .26, 'sprit'); at = s.sprit(.74); ctr = at - V(0, 0, .42); rt = lambda t, sd: H.at(t, H.top(t) + .075, -.05, sd)[0]
        [fw.ring(at + d * (k * .045 - .045), .17, .02, d, 12, 5, m=s.ROPE) for k in range(3)]; fw.cyl(ctr, at, .03, m=s.ROPE, seg=6)
        if b.get('grapnel'):                                                                   # Stage 2.76: the grapnel on its chain that the great carracks carried there, to be let fall on whoever they ran aboard of (Master W.A.'s kraeck, about 1470)
            g = s.sprit(.985) - V(0, 0, .14); l = 1.15; k = 14; [fw.ring(g - V(0, 0, l * (i + .5) / k), .042, .012, ((1, 0, 0) if i % 2 else (0, 1, 0)), 8, 5, m=s.IRON) for i in range(k)]; q = g - V(0, 0, l); fw.cyl(q, q - V(0, 0, .62), .035, .045, m=s.IRON, seg=8)
            for i in range(4): u = V(math.cos(i * math.pi / 2 + .4), math.sin(i * math.pi / 2 + .4), 0); m_ = q - V(0, 0, .60); fw.tube([m_, m_ + u * .20 - V(0, 0, .10), m_ + u * .38 - V(0, 0, .02), m_ + u * .46 + V(0, 0, .17)], [.035, .032, .028, .010], 6, m=s.IRON)
            fw.ring(g + V(0, 0, .14), b.get('r', .23) * .54 + .015, .018, d, 12, 5, m=s.IRON)
        if not hasattr(s, '_plain'): s._plain = sail_tex('sail_%s_top' % s.key, cross='none')
        rg.capr = 0.0; rg.square('SqSprit', ctr, b['sprit'], b['sprit'] * .46, False, e + V(0, -.1, .35), {q: rt(.950 if H.tf > 1 else H.tf - .012, q) for q in (-1, 1)}, {q: rt(.925 if H.tf > 1 else H.tf - .035, q) for q in (-1, 1)}, s._plain, .35, tye=e - V(0, .14, .23)); s.aloft18(rg, fw)

    def square_cloth(s):
        if not hasattr(s, '_cloth'): s._cloth = sail_tex('sail_' + s.key, cross=s.sp.get('sail_cross', 'christ')) if s.sp.get('sail_cloth', 'linen') == 'linen' else BS.square_tex('sail_' + s.key, cross=False, cloth=s.sp['sail_cloth'])
        return s._cloth

    def lateen(s, md, rg, top, foot, y):
        """A lateen yard and sail. It hangs so that nothing fouls as it swings: the clew a man's height over whatever deck it passes, the tack made fast at the break of the deck."""
        H = s.H; nm, h, rake, r0, Ly = md['name'], md['h'], md['rake'], md['r0'], md['yard']; ang = md.get('ang', .95); at = V(0, y + h * .8 * math.sin(rake), foot + h * .8 * math.cos(rake)); ca = math.cos(ang); others = [H.y(m['t']) for m in s.sp['masts'] if m is not md]
        ahead = min([q - y for q in others if q > y], default=None); behind = min([y - q for q in others if q < y], default=None); ra = behind - 1.4 if behind is not None else at.y + H.L / 2 + .8; rf = ahead - 1.4 if ahead is not None else H.raw(1, H.top(1)).y + .8 - at.y
        yf, ya = min(Ly * .45, rf / ca), min(Ly * .55, ra / ca); off = r0 + .1 + .002 * (yf + ya) + .06; Rm = Matrix.Rotation(-ang, 3, 'X'); O = V(off, 0, 0); Tp = at + O + Rm @ V(0, yf - .25, -.12)
        tack = V(0, H.yb + .02, H.deck(H.te - .001) + .76) if y < H.yb else None; cy = at.y - min(Ly * .3, ra - .4); tilt = lambda y: H.deck_y(y) + (s.hd.get('tilt', 0) if y < H.yb else 0); cz = tilt(cy) + 2.0
        gal = s.hd.get('corsia') or s.hd.get('thwarts')                                     # (a galley's sail abaft the mast never swings out over her gun platform)
        for k in range(1, 21):
            f = k / 20; q = abs(Tp.y + (cy - Tp.y) * f - at.y) + .5; need = max(tilt(min(H.L / 2 - .1, max(-H.L / 2 + .1, at.y - q + (1.3 if gal and Tp.y + (cy - Tp.y) * f < at.y else 2) * q * i / 24))) for i in range(25)) + 2.0; cz = max(cz, (need - Tp.z * (1 - f)) / f)
        if tack is None:                             # the foremost: to the stem head; one abaft another: to a ring in the deck
            if ahead is None and s.bow_ and s.bow_.get('tower'): tack = V(0, s.bow_['y'] - .06, H.plat[1] + 1.18)
            elif ahead is None: tack = H.raw(1, H.top(1)) + V(0, .16, .30)
            else: ty = md.get('tack') or min(at.y + min(Ly * .3, ahead - 1.0), H.y(max(m['t'] for m in s.sp['masts'])) - .9); tack = V(0, ty, H.deck_y(ty) + .07); s.hull.ring(tack - V(0, 0, .02), .045, .011, (1, 0, 0), 10, 5, m=s.IRON)
        rt = lambda yy, sd, up: H.at(max(.02, H.t_of(yy)), H.top(max(.02, H.t_of(yy))) + up, -.05, sd)[0]; q = md.get('sheet', min(cy - 1.5, at.y - 1.0))
        yo, so = rg.lateen(nm, at, top, ang, yf, ya, r0, tack, V(0, cy, cz), [rt(q, sd, .075) for sd in (-1, 1)], [rt(H.yb + .22 if s.hd.get('awning') else -H.L / 2 + .45, sd, .075) for sd in (-1, 1)], lambda c: lateen_tex('sail_%s_%s' % (s.key, nm.lower()), c, cross=s.sp.get('sail_cross', 'christ')))
        pk = V(.06, -ya + .3, 0); u = Rm.transposed() @ V(0, 0, 1); st = HB(s.trim); st.cyl(pk, pk + u * 1.4, .022, seg=6, m=s.SPAR); st.build('FlagStaff_' + nm, s.M, yo); return at + O + Rm @ (pk + u * 1.4), yo, pk + u * 1.0

    def flags(s, fly, fw):
        H = s.H; f, p = material('Flag', img=BS.flag_tex(), rough=1), material('Pennant', img=BS.pennant_tex(), rough=1); sc = .6 + .03 * H.L
        def plane(nm, w, h, mat, parent, taper=0.0, seg=12, z0=0.0):
            mb = HB()
            for i in range(seg): a, b = i / seg, (i + 1) / seg; ha, hb_ = h * (1 - taper * a) / 2, h * (1 - taper * b) / 2; mb.face([(w * a, 0, z0 - ha), (w * b, 0, z0 - hb_), (w * b, 0, z0 + hb_), (w * a, 0, z0 + ha)], (0, -1, 0), [(a, 0), (b, 0), (b, 1), (a, 1)])
            mb.build(nm, [mat], parent)
        def upright(e):                                                                        # (it hangs from a yard that slopes: the flag itself does not)
            q, a = e.parent, 0.0
            while q: a += q.rotation_euler.x; q = q.parent
            e.rotation_euler = (-a, 0, 0); return e
        fly.sort(key=lambda q: -q[0].z)
        for i, (_, par, loc) in enumerate(fly[1:], 1): plane('Pennant%d' % i, 2.6 * sc, .22 * sc, p, upright(empty('FlagPole%d' % i, tuple(loc), par)), .85, 16)
        e = upright(empty('FlagPole', tuple(fly[0][2]), fly[0][1])); plane('Flag', 1.6 * sc, sc, f, e); plane('Pennant', 4 * sc, .25 * sc, p, e, .85, 24, -.8 * sc)
        zt = H.S(0) + H.rise + H.rise2; ye = H.raw(0, zt).y - .13; xe = .34
        if H.raw(0, zt).x < .3: te = .055; zt = H.top(te); ye = H.raw(te, zt).y; xe = H.inner(te, zt) - .03          # (a sharp stern: it stands inside her rail)
        if s.hd.get('staff'): xe, ye, zt = s.hd['staff']
        up = s.lift(xe, ye - .19, zt + 1.8 - (.5 + .022 * H.L) / 2, .8 + .035 * H.L)
        fw.cyl((xe, ye + .03, zt - .32), (xe, ye - .22, zt + 2.2 + up), .03, .022, seg=8, m=s.SPAR); fw.lathe([(0, 0), (.04, .015), (.045, .05), (0, .09)], (xe, ye - .222, zt + 2.19 + up), seg=8, m=s.GOLD); [fw.box((xe, ye + .05 - q * .08, zt - .22 + q * .16), (.12, .13, .04), m=s.IRON, bev=.004) for q in (0, 1)]
        ew, eh = s.hd.get('ensign', (.8 + .035 * H.L, .5 + .022 * H.L)); plane('Ensign', ew, eh, f, empty('EnsignPole', (xe, ye - .19, zt + 1.8 + up), s.root), seg=10)

    # ------------------------------------------------------------------ what lies about on deck; anchors; rudder; markers
    def galley(s):
        """What makes her a galley: the gangway (corsia) between the benches, the outrigger (apostis) her oars are pulled on, the spur, and the platform in her bow with the guns."""
        H, hb, pr = s.H, s.hull, s.props; T = 'timber'; b = s.bow_; end = (H.dais or H.plat)[0] if b else H.y(.90)
        if s.hd.get('corsia'):
            c, h = s.hd['corsia']; a = H.yb + .06; n = round((end - a) / 1.2); ys = [a + (end - a) * i / n for i in range(n + 1)]; z = lambda y: H.main_deck(H.t_of(y)) + h
            for y0, y1 in zip(ys, ys[1:]):
                for k in range(5): x0, x1 = -c + 2 * c * k / 5, -c + 2 * c * (k + 1) / 5; hb.face([V(x0, y0, z(y0)), V(x1, y0, z(y0)), V(x1, y1, z(y1)), V(x0, y1, z(y1))], (0, 0, 1), [s.trim.uv('deck', k + 1, y / 5 + k * .23, v) for y, v in ((y0, 0), (y0, 1), (y1, 1), (y1, 0))])
                for q in (-1, 1): hb.beam((q * (c - .02), y0 + .002, z(y0) - h / 2 + .01), (q * (c - .02), y1 - .002, z(y1) - h / 2 + .01), .05, h, 'oak', up=(q, 0, 0), bev=.004, seed=2); hb.beam((q * c, y0 + .002, z(y0) + .005), (q * c, y1 - .002, z(y1) + .005), .07, .05, T, up=(0, 0, 1), bev=.01, seed=1)
            s.ap = max(H.half_beam(t / 20) for t in range(6, 15)) + s.hd['apostis']; s.zap = H.main_deck(.5) + .44; y0, y1 = min(s.hd['oars'][1]) - .55, (H.plat[0] - .10 if s.hd.get('apto') else max(s.hd['oars'][1]) + .75)
            for sd in (1, -1):
                hb.beam((sd * s.ap, y0, s.zap), (sd * s.ap, y1, s.zap), .15, .11, T, up=(0, 0, 1), bev=.02, seed=1); hb.beam((sd * (s.ap + .079), y0 + .05, s.zap), (sd * (s.ap + .079), y1 - .05, s.zap), .008, .07, 'paint', up=(0, 0, 1), bev=0, seed=1)
                for y in [y0 + .04 + (y1 - y0 - .08) * i / nb for nb in [9 if H.L < 26 else round((y1 - y0) / 1.5)] for i in range(nb + 1)]:                 # the brackets that carry it (bacalari)
                    if any(d == sd and abs(m - y) < s.hd['port'] + .30 for d, m in s.hd['mounts']): continue
                    t = H.t_of(y); p, _ = H.at(t, H.S(t) - .02, -.02, sd); q, _ = H.at(t, H.S(t) - .42, .01, sd); hb.beam(p + V(-.03 * sd, 0, .07), (sd * (s.ap + .03), y, s.zap - .035), .08, .07, T, up=(0, 0, 1), seed=int(y * 3)); hb.beam(q, (sd * (s.ap - .06), y, s.zap - .08), .05, .06, T, up=(0, 0, 1), seed=2)
                for y, q in ((y0, -1), (y1, 1)): t = H.t_of(y + q * .02); p, _ = H.at(t, H.S(t), 0, sd); hb.beam(p + V(-.05 * sd, 0, .06), (sd * (s.ap + .06), y, s.zap), .16, .10, T, up=(0, 0, 1), bev=.02, seed=2)
        if s.hd.get('spur'):                                                                   # a long beak well above the water: to board over, not to ram with
            S1 = H.raw(1, H.S(1) - .16); e = S1 + V(0, s.hd['spur'], .20); a = S1 + V(0, -.55, -.10); hb.beam(a, S1 + V(0, s.hd['spur'] * .55, .06), .20, .22, T, up=(0, 0, 1), bev=.03, seed=1); hb.lathe([(.12, 0), (.10, .5), (.065, s.hd['spur'] * .46 - .12), (.05, s.hd['spur'] * .46), (0, s.hd['spur'] * .46 + .16)], S1 + V(0, s.hd['spur'] * .53, .05), (e - S1).normalized(), 10, kind=T)
            hb.lathe([(.075, 0), (.07, .16), (.05, .30), (0, .40)], e - (e - S1).normalized() * .22, (e - S1).normalized(), 10, m=s.IRON)
            for sd in (1, -1):
                p, _ = H.at(.955, H.S(.955) - .10, .02, sd); hb.sweep([p, (p + S1) / 2 + V(.05 * sd, .25, .02), S1 + V(.13 * sd, .30, .02), S1 + V(.09 * sd, s.hd['spur'] * .5, .08)], [(-.045, -.06), (.045, -.06), (.045, .06), (-.045, .06)], T, side=(1, 0, 0), seed=2)
            for q in (.35, .43, .51): hb.ring(S1 + V(0, s.hd['spur'] * q, .02 + q * .08), .145, .02, (0, 1, .05), 12, 5, m=s.ROPE)
        if s.hd.get('wings'):                                                                  # the tall curved horns of her stern
            zt = H.top(0)
            for sd in (1, -1): x = H.raw(0, zt).x; y = H.raw(0, zt).y; hb.sweep([V(sd * (x - .03), y + .5, zt + .04), V(sd * x, y - .02, zt + .10), V(sd * (x + .02), y - .40, zt + .32), V(sd * (x - .02), y - .62, zt + .72), V(sd * (x - .08), y - .60, zt + 1.08)], [(-.045, -.10), (.045, -.10), (.045, .10), (-.045, .10)], T, side=(1, 0, 0), seed=1); hb.lathe([(0, -.09), (.07, -.05), (.09, 0), (.07, .05), (0, .09)], V(sd * (x - .08), y - .58, zt + 1.13), (1, 0, 0), 10, m=s.GOLD, hard=2)
        for sd, y in s.hd.get('horseport', ()):                                                 # the great door in her quarter that horses are led in by, shut and caulked for the sea
            t = H.t_of(y); zc = H.S(t) - .56; p, na = H.at(t, zc, -.02, sd); al = V(0, 0, 1).cross(na).normalized(); up = na.cross(al).normalized(); w, h = .66, .60
            [hb.plate([(-w + (2 * w) * i / 6 + .008, -h), (-w + (2 * w) * (i + 1) / 6 - .008, -h), (-w + (2 * w) * (i + 1) / 6 - .008, h), (-w + (2 * w) * i / 6 + .008, h)], .07, p + na * .035, along=al, up=up, kind='light', seed=i) for i in range(6)]
            [hb.beam(p + na * .06 + al * a0 + up * b0, p + na * .06 + al * a1 + up * b1, .13, .13, T, up=na, bev=.018, seed=k) for k, (a0, b0, a1, b1) in enumerate(((-w - .06, -h - .12, -w - .06, h + .12), (w + .06, -h - .12, w + .06, h + .12), (-w - .12, h + .07, w + .12, h + .07), (-w - .12, -h - .07, w + .12, -h - .07)))]
            for q in (-.40, .40): hb.beam(p + na * .085 + al * -w + up * q, p + na * .085 + al * (w * .75) + up * q, .10, .022, m=s.IRON, up=na, bev=.004); [hb.lathe([(0, -.01), (.022, 0), (0, .016)], p + na * .10 + al * (-w * .85 + k * .26) + up * q, na, 6, m=s.IRON) for k in range(6)]
            hb.ring(p + na * .11 + al * (w * .5), .10, .016, na, 12, 5, m=s.IRON)
        if s.hd.get('gilt'):                                                                   # her poop carved and gilt: a moulding, roses and crescents
            rows = [(t, H.top(t)) for t in [H.te * (.03 + .94 * i / 12) for i in range(13)]]
            for sd in (1, -1):
                open_ = [y for (q, y), w in zip(s.hd['mounts'], s.what) if q == sd and w[:1] == 'q']; e_ = s.hd['port'] + .09          # (Stage 2.80: it stops at a port on either side of it)
                for d in (.09, H.rise * .5 + .30):
                    ys_ = [H.y(rows[0][0])] + [v for y in sorted(open_) if d < .2 for v in (y - e_, y + e_)] + [H.y(rows[-1][0])]
                    for a_, b_ in zip(ys_[::2], ys_[1::2]): hb.tube([H.at(t, H.top(t) - d, .022, sd)[0] for t in [H.t_of(a_ + (b_ - a_) * i / 6) for i in range(7)]], .024, 6, m=s.GOLD)
                for i in range(7):
                    t = H.te * (.09 + .82 * i / 6)
                    if any(abs(H.y(t) - y) < e_ + .12 for y in open_): continue
                    p, na = H.at(t, H.top(t) - (.195 + H.rise * .25), .012, sd); al = V(0, 0, 1).cross(na).normalized(); up = na.cross(al).normalized(); r = .115 + H.rise * .03
                    if i % 2 and s.hd['gilt'] == 'crescent': A = [(r * math.cos(a), r * math.sin(a)) for a in [math.radians(60 + 240 * k / 12) for k in range(13)]] + [(r * .34 + r * .72 * math.cos(a), r * .72 * math.sin(a)) for a in [math.radians(255 - 150 * k / 8) for k in range(9)]]; hb.tube([p + na * .012 + al * (x + r * .1) + up * y for x, y in A[:13]], .026, 6, m=s.GOLD)
                    else: hb.lathe([(r, 0), (r, .015), (r * .72, .028), (r * .40, .018), (r * .30, .042), (0, .050)], p, na, 16, m=s.GOLD, hard=.8); [hb.lathe([(.022, 0), (.018, .02), (0, .03)], p + na * .018 + (al * math.cos(a) + up * math.sin(a)) * r * .62, na, 6, m=s.GOLD) for a in [k / 8 * math.tau for k in range(8)]]
        if not b: return
        if b.get('tower'): return s.tower()
        yf, z, w, L = b['y'], b['z'], b['w'], b['len']; y0 = yf - L; k = 0
        def floor(z, w, y0, y1):
            n = round(2 * w / .165)
            for i in range(n): x0, x1 = -w + 2 * w * i / n, -w + 2 * w * (i + 1) / n; hb.box(((x0 + x1) / 2, (y0 + y1) / 2, z - .025), (x1 - x0 - .005, y1 - y0, .05), 'deck', bev=.005, seed=i)
            hb.box((0, (y0 + y1) / 2, z - .046), (2 * w - .02, y1 - y0 - .02, .016), T, bev=0)             # (under the seams)
            for y in (y0 + .06, (y0 + y1) / 2, y1 - .05): hb.box((0, y, z - .10), (2 * w - .04, .13, .11), T, seed=int(y))
        def coam(z, w, yf=yf, L=L):                                                                        # the sill they fire over, and a low rail either side
            hb.box((0, yf + .055, z + .13), (2 * w + .06, .11, .27), T, bev=.015, seed=2); hb.box((0, yf + .115, z + .13), (2 * w - .10, .012, .16), 'paint', bev=0); [hb.box((q * (w - .03), yf - L / 2, z + .16), (.06, L - .02, .32), 'oak', bev=.01, seed=1) for q in (-1, 1)]; [hb.box((q * (w - .03), yf - L / 2, z + .335), (.11, L + .04, .05), T, bev=.012, seed=2) for q in (-1, 1)]
        def guns(z, n, below, yf=yf):
            nonlocal k
            for i in sorted(range(n), key=lambda i: (abs(i - (n - 1) / 2), i)):
                x = (i - (n - 1) / 2) * b['gap']; e = empty('GunMount_B_%d' % k, (x, yf, z), s.root); empty('Rail_B_%d' % k, (0, .055, .268), e); hb.lathe([(.06, .262), (.06, .285), (.032, .290), (.030, .270)], (x, yf + .055, z), seg=10, m=s.IRON); (empty('Below_B_%d' % k, (0, 0, 0), e) if below else None); k += 1
        floor(z, w, y0, yf); coam(z, w)
        for y in (y0 + .10, yf - L * .45, yf - .12):                                          # knees up to it from her sides
            t = min(.97, H.t_of(y))
            for sd in (1, -1):
                p, _ = H.at(t, H.S(t) - .42, .02, sd); q = V(sd * (w - .10), y, z - .14)
                if w > abs(p.x) + .15: hb.beam(p, q, .09, .10, T, up=(0, 1, 0), bev=.012, seed=2)
        hb.box((0, y0 - .02, (z + H.main_deck(H.t_of(y0))) / 2 - .05), (min(2 * w, 2 * H.inner(H.t_of(y0), H.S(H.t_of(y0)) - .1)) - .04, .05, z - H.main_deck(H.t_of(y0)) - .10), 'oak', bev=.006, seed=3)
        guns(z, b['n'][0], len(b['n']) > 1)
        zc = H.main_deck(H.t_of(y0)) + H.cor
        if len(b['n']) > 1:
            u = z + b['up']; wu = w - .12; floor(u, wu, y0, yf); coam(u, wu)
            for y in (y0 + .08, (y0 + yf) / 2, yf - .10):
                for sd in (1, -1): hb.beam((sd * (w - .01), y, z - .04), (sd * (wu + .03), y, u - .10), .11, .11, T, up=(0, 1, 0), bev=.015, seed=int(y))
            def breast(wu, u, y0, yf):                                                         # a breastwork either side of it, painted
                L = yf - y0
                for sd in (1, -1):
                    for i in range(6): y = y0 + .1 + (L - .2) * i / 5; hb.box((sd * (wu - .03), y, u + .62), (.055, .055, .56), T, seed=i)
                    hb.box((sd * (wu - .03), (y0 + yf) / 2, u + .90), (.09, L + .02, .055), T, bev=.012); hb.box((sd * (wu + .005), (y0 + yf) / 2, u + .60), (.02, L - .06, .36), 'paint2', bev=0); hb.box((sd * (wu + .017), (y0 + yf) / 2, u + .60), (.012, L - .10, .14), 'paint', bev=0)
            breast(wu, u, y0, yf); guns(u, b['n'][1], False); n = 5
            if H.dais:                                                                         # a third battery, on a stage behind the arrumbada, to fire over the heads of the men on it
                yd, v = H.dais; wd = b['dais'][2]; floor(v, wd, yd, y0); coam(v, wd, y0, y0 - yd); breast(wd, v, yd, y0); guns(v, b['n'][2], False, y0); hb.box((0, y0 - .03, (u + v) / 2 - .06), (2 * wd - .06, .05, v - u - .10), 'oak', bev=.006, seed=4)
                [hb.box((0, y0 + .03, u + (v - u) * k / 4), (.50, .07, .045), 'light', bev=.008, seed=k) for k in (1, 2, 3)]; [hb.box((sd * (wd - .08), y0 - .03, (z + v) / 2 - .10), (.12, .12, v - z - .12), T, bev=.012, seed=2) for sd in (1, -1)]
                for y in (yd + .12, (yd + y0) / 2):
                    t = H.t_of(y)
                    for sd in (1, -1): p, _ = H.at(t, H.S(t) - .10, -.05, sd); hb.beam(p, (sd * (wd - .10), y, v - .15), .12, .12, T, up=(0, 1, 0), bev=.015, seed=int(y))
                y0, u = yd, v; n = round((u - zc) / .26)
            empty('Ladder_0', (0, y0, u), s.root); empty('Ladder_1', (0, H.yb, H.deck(H.te - .001)), s.root)
            for i in range(n - 1): hb.box((0, y0 - .06 - (n - 1 - i) * .15, zc + (u - zc) * (i + 1) / n - .02), (.52, .15, .04), 'light', seed=i, bev=.008)
            for q in (-1, 1): hb.beam((q * .27, y0 - .12 - .15 * (n - 1), zc), (q * .27, y0 - .05, u - .03), .045, .13, T, up=(0, 1, 0), seed=q + 2)
        else: hb.box((0, y0 - .20, (zc + z) / 2 - (z - zc) / 4), (.62, .30, (z - zc) / 2), 'light', bev=.012)
        for sd in (1, -1):                                                                     # a grapnel hung either side of it
            x = w - .25; g = V(sd * (w + .10), yf - L + .35, z - .10); pr.cyl(g, g + V(0, 0, -.62), .020, .026, seg=7, m=s.IRON); pr.ring(g + V(0, 0, .04), .05, .012, (0, 1, 0), 10, 5, m=s.IRON); [pr.tube([g + V(0, 0, -.62), g + V(math.cos(a) * .13, math.sin(a) * .13, -.60), g + V(math.cos(a) * .22, math.sin(a) * .22, -.44)], [.024, .020, .010], 6, m=s.IRON) for a in (.3, .3 + math.pi / 2, .3 + math.pi, .3 + math.pi * 1.5)]

    def tower(s):
        """The galleass's round castle in the bow (Stage 2.20): two batteries one over the other behind a curved wall, firing ahead and to either side; lidded ports below and above."""
        H, hb = s.H, s.hull; b = s.bow_; T = 'timber'; y0, z, w = b['y'] - b['len'], b['z'], b['w']; u = H.plat[1]; yc = y0 + b.get('straight', 1.5); d = b['y'] - yc; hw = .34
        P = [V(w, y0, 0), V(w, yc, 0)] + [V(math.copysign(abs(math.cos(a)) ** .92, math.cos(a)) * w, yc + d * math.sin(a) ** .92, 0) for a in [math.pi * i / 96 for i in range(1, 96)]] + [V(-w, yc, 0), V(-w, y0, 0)]
        A = [0.0]; [A.append(A[-1] + (q - p).length) for p, q in zip(P, P[1:])]; LN = A[-1]
        def at(l):                                                                            # along the wall, from starboard aft round to port: where, and which way it faces
            l = min(LN, max(0.0, l)); i = max(0, min(len(P) - 2, next((k for k in range(len(A) - 1) if A[k + 1] >= l), len(P) - 2))); f = (l - A[i]) / (A[i + 1] - A[i])
            t_ = (P[min(len(P) - 1, i + 2)] - P[max(0, i - 1)]).normalized() if 0 < i < len(P) - 2 else (P[i + 1] - P[i]).normalized(); return P[i] + (P[i + 1] - P[i]) * f, V(t_.y, -t_.x, 0)
        def where(x, side=None):                                                              # the place along it at this x ahead, or this y on a side
            c = [LN * k / 1600 for k in range(1601)]; return min(c, key=lambda l: abs(at(l)[0].x - x) + (9 if at(l)[0].y < yc else 0)) if side is None else min(c, key=lambda l: abs(at(l)[0].y - x) + (9 if at(l)[0].x * side < w * .8 else 0))
        ports = []                                                                            # (l, floor, tag, n, yaw)
        for lv, fl in ((0, z), (1, u)):
            for i, x in enumerate(b['ahead']): ports.append((where(x), fl, 'B', lv * len(b['ahead']) + i, -math.radians(b['yaw'][i]) * (1 if x > 0 else -1)))
            for sd in (1, -1): n_ = sum(1 for q, _ in s.hd['mounts'] if q == sd) + lv; ports.append((where(b['side'], sd), fl, 'S' if sd > 0 else 'P', n_, -math.pi / 2 * sd))
        HW = {}          # (a port the gun looks out of askew is as much wider)
        for l, _, _, _, yaw in ports: k = abs(V(-math.sin(yaw), math.cos(yaw), 0).dot(at(l)[1])); HW[l] = hw / k + TH * math.tan(math.acos(min(1, k)))
        L = sorted({round(LN * k / 84, 4) for k in range(85)} | {round(l + q * HW[l], 4) for l, *_ in ports for q in (-1, 1)}); L = [l for i, l in enumerate(L) if i == 0 or l - L[i - 1] > .012 or any(abs(l - p[0] + q * HW[p[0]]) < .001 for p in ports for q in (-1, 1))]
        S0, S1 = .32, 1.05                                                                     # sill and head of a port over the floor
        rows = [(z - .34, z - .06, 'wale'), (z - .06, z + .13, 'oak'), (z + .13, z + S0, 'oak')] + [(z + S0 + .73 / 3 * i, z + S0 + .73 / 3 * (i + 1), 'oak') for i in range(3)] + [(z + S1, z + S1 + .30, 'paint'), (z + S1 + .30, u - .32, 'paint2'), (u - .32, u - .16, 'paint'), (u - .16, u + .08, 'wale'), (u + .08, u + S0, 'oak')] + [(u + S0 + .73 / 3 * i, u + S0 + .73 / 3 * (i + 1), 'oak') for i in range(3)] + [(u + S1, u + S1 + .07, 'oak')]
        for j, (za, zb, kind) in enumerate(rows):
            o = .06 if kind == 'wale' else 0.0; k_ = T if kind == 'wale' else kind
            for a, c in zip(L, L[1:]):
                m = (a + c) / 2
                if any(abs(m - l) < HW[l] and za >= fl + S0 - .01 and zb <= fl + S1 + .01 for l, fl, *_ in ports): continue
                (p, n), (q, v) = at(a), at(c); uv = [s.trim.uv(k_, j * 3 + 1, x / s.trim.U + j * .31, y) for x, y in ((a, .03), (c, .03), (c, .97), (a, .97))]
                Z = V(0, 0, 1); hb.grid([[p + n * o + Z * za, p + n * o + Z * zb], [q + v * o + Z * za, q + v * o + Z * zb]], [[n, n], [v, v]], [[uv[0], uv[3]], [uv[1], uv[2]]])
                iv = [s.trim.uv('oak', j * 3 + 2, x / s.trim.U + j * .37, y) for x, y in ((a, .03), (c, .03), (c, .97), (a, .97))]; hb.grid([[p - n * TH + Z * za, p - n * TH + Z * zb], [q - v * TH + Z * za, q - v * TH + Z * zb]], [[-n, -n], [-v, -v]], [[iv[0], iv[3]], [iv[1], iv[2]]])
                if o: [hb.face([p + Z * h, q + Z * h, q + v * o + Z * h, p + n * o + Z * h], (0, 0, g), [s.trim.uv(T, 1, x / 5, y) for x, y in ((a, .1), (c, .1), (c, .4), (a, .4))]) for h, g in ((za, -1), (zb, 1))]
        ring = [at(l) for l in L]
        hb.sweep([p + V(0, 0, u + S1 + .07) for p, _ in ring], [(-TH - .075, -.012), (.045, -.012), (.062, .012), (.045, .055), (.02, .068), (-TH - .05, .068), (-TH - .075, .045)], T, side=[n for _, n in ring], seed=1)
        for h in (z + S1 + .02, u - .34): hb.tube([p + n * .022 + V(0, 0, h) for p, n in ring[1:-1]], .022, 6, m=s.GOLD)
        front = lambda x: max(q.y for q in [at(LN * k / 400)[0] for k in range(401)] if abs(q.x) >= min(w * .995, abs(x))) if abs(x) < w else yc
        n = round(2 * w / .165)
        for fl in (z, u):                                                                     # its two floors
            for i in range(n): x0, x1 = -w + 2 * w * i / n, -w + 2 * w * (i + 1) / n; yb_ = front(max(abs(x0), abs(x1))) - .06; hb.box(((x0 + x1) / 2, (y0 + yb_) / 2, fl - .025), (x1 - x0 - .005, yb_ - y0, .05), 'deck', bev=.005, seed=i); hb.box(((x0 + x1) / 2, (y0 + yb_) / 2, fl - .058), (x1 - x0 + .002, yb_ - y0, .014), T, bev=0)
            for k in range(6): y = y0 + .35 + (b['y'] - y0 - .9) * k / 5; xw = max(abs(q.x) for q in [at(LN * i / 400)[0] for i in range(401)] if abs(q.y - y) < .12 or (y < yc and q.y <= yc)) - .12; hb.box((0, y, fl - .13), (2 * xw, .15, .14), T, seed=k)
        for i in range(11):                                                                   # the knees it is carried on, from her sides
            l = LN * (.03 + .94 * i / 10); p, nn = at(l); t = H.t_of(min(p.y, H.L / 2 - .6)); sd = 1 if p.x > 0 else -1; h, _ = H.at(min(.985, t), H.S(min(.985, t)) - .75, .02, sd)
            if abs(p.x) > abs(h.x) + .25: hb.beam(h, p - nn * .10 + V(0, 0, z - .30), .13, .15, T, up=(0, 1, 0), bev=.015, seed=i); hb.beam(V(h.x, h.y, z - .30) * .5 + (h * .5), p * .6 + V(h.x, h.y, 0) * .4 + V(0, 0, z - .32), .09, .10, T, up=(0, 1, 0), bev=.01, seed=i + 1)
        # ---- its ports
        for l, fl, tag, k, yaw in ports:
            hw = HW[l]; p, nn = at(l); al = V(-nn.y, nn.x, 0); Z = V(0, 0, 1); c = p + Z * fl; a0, a1 = at(l - hw), at(l + hw)
            for (e, v), g in ((a0, 1), (a1, -1)): hb.face([e + Z * (fl + S0), e - v * TH + Z * (fl + S0), e - v * TH + Z * (fl + S1), e + Z * (fl + S1)], al * g * (1 if (a1[0] - a0[0]).dot(al) > 0 else -1), [s.trim.uv('end', 0, x, y) for x, y in ((0, 0), (.02, 0), (.02, 1), (0, 1))])
            for h, g in ((S0, 1), (S1, -1)): hb.face([a0[0] + Z * (fl + h), a1[0] + Z * (fl + h), a1[0] - a1[1] * TH + Z * (fl + h), a0[0] - a0[1] * TH + Z * (fl + h)], (0, 0, g), [s.trim.uv(T, 0, x, y) for x, y in ((0, 0), (.1, 0), (.1, .5), (0, .5))])
            for g in (-1, 1): e, v = at(l + g * (hw + .045)); hb.beam(e + v * .015 + Z * (fl + S0 - .05), e + v * .015 + Z * (fl + S1 + .05), .075, .05, T, up=v, seed=g + 1)
            for h in (S0 - .04, S1 + .04): hb.beam(at(l - hw - .08)[0] + nn * .018 + Z * (fl + h), at(l + hw + .08)[0] + nn * .018 + Z * (fl + h), .075, .06, T, up=nn, seed=2)
            m = HB(s.trim); mid = (a0[0] + a1[0]) / 2; W2 = (a1[0] - a0[0]).length
            m.beam(mid - nn * .02 + Z * (fl + S0 + .01), mid - nn * .02 + Z * (fl + S1 - .01), W2 - .02, .055, 'oak', up=nn, seed=k, bev=.008)
            for g in (-.55, .55): m.beam(mid + nn * .015 + al * g * hw + Z * (fl + S0 + .08), mid + nn * .015 + al * g * hw + Z * (fl + S1), .055, .014, m=s.IRON, up=nn, bev=.003)
            m.ring(mid + nn * .03 + Z * (fl + S0 + .16), .045, .010, nn, 10, 5, m=s.IRON); m.build('GunPort_%s_%d' % (tag, k), s.M, s.root)
            up = HB(s.trim); q = mid + nn * .05 + Z * (fl + S1 + .02); f = (nn * .94 + Z * .34).normalized(); v = (Z * .94 - nn * .34).normalized(); hh = S1 - S0
            up.beam(q, q + f * hh, W2 - .02, .055, 'red' if 'red' in s.trim.rows else 'paint', up=v, seed=1, bev=.008); [up.beam(q + al * g * hw + v * .034, q + al * g * hw + v * .034 + f * hh * .86, .055, .014, m=s.IRON, up=v, bev=.003) for g in (-.55, .55)]
            [up.tube([q + al * g * hw * .8 - nn * .03 + Z * .36, q + f * (hh - .06) + al * g * hw * .8 + v * .03], .011, 5, m=s.ROPE) for g in (-1, 1)]; up.build('GunOpen_%s_%d' % (tag, k), s.M, s.root)
            dr = V(-math.sin(yaw), math.cos(yaw), 0); bk = TH + .10 + .66 * math.tan(math.acos(min(1, dr.dot(nn)))); o = empty('GunMount_%s_%d' % (tag, k), tuple(c - dr * bk), s.root); o.rotation_euler = (0, 0, yaw); empty('Rail_%s_%d' % (tag, k), (0, bk - TH / 2 - .02, S0 + .035), o); (empty('OnDeck_%s_%d' % (tag, k), (0, 0, 0), o) if fl == u else None)
        # ---- its after side: bulkhead, door, ladder, breast rail
        t0 = H.t_of(y0); zc = H.main_deck(t0) + H.cor; wi = H.inner(t0, H.S(t0) - .05); s.brk(y0, zc - H.cor, u, min(wi, w) - .02, 0.0, -1); empty('Ladder_0', (0, y0, u), s.root); empty('Ladder_1', (s.hd.get('ladder', 1.04), H.yb, H.deck(H.te - .001)), s.root) if not (H.tf < 1 or 'low' in s.hd) else None
        k = max(1, round((w - wi) / .17))
        for sd in (1, -1):
            for i in range(k): x = wi + (w - wi) * (i + .5) / k; hb.box((sd * x, y0 - .015, (z - .30 + u) / 2 - .02), ((w - wi) / k - .004, .05, u - z + .26), 'oak', bev=.007, seed=i * 5 + 1)
            hb.box((sd * (wi + w) / 2, y0, u + .70), (w - wi + .06, .10, .07), T, bev=.02); hb.box((sd * (wi + w) / 2, y0, u + .10), (w - wi, .055, .05), T); hb.box((sd * (w - .05), y0, u + .55), (.12, .12, 1.16), T, bev=.015, seed=1); hb.box((sd * (wi + w) / 2, y0 - .02, u - .06), (w - wi + .04, .10, .09), T, seed=2)
            [s.bal(sd * (wi + (w - wi) * (i + .5) / 5), y0, u, (w - wi) / 5, i, 6) for i in range(5)]

    def awning(s):
        """The tilt over her poop (tendal), cloth on hoops."""
        H = s.H; name, h0, *c2 = s.hd['awning']; c2 = c2[0] if c2 else 'CanvasWhite'; col = {'CanvasGreen': (.022, .115, .05), 'CanvasWhite': (.72, .66, .54), 'CanvasRed': (.23, .022, .018), 'CanvasBlue': (.022, .06, .19), 'Canvas': (.36, .28, .175)}; M = [material(name, col[name], rough=1), material(c2, col[c2], rough=1), s.M[0]]
        ya, yb = H.raw(0, H.top(0)).y + .06, H.yb - .10; n = 6; g = HB(s.trim); f = HB(s.trim); rows = []
        for i in range(n):
            y = ya + (yb - ya) * i / (n - 1); t = min(H.te - .001, max(.004, H.t_of(y))); w = H.raw(t, H.top(t)).x - .05; z = H.top(t); zd = H.deck(t); rows.append([V(math.copysign(abs(math.cos(a)) ** .55, math.cos(a)) * (w + .06 * math.sin(a)), y, z + (zd + h0 - z) * min(1, math.sin(a) * 1.6) + math.sin(a) * (1.18 + .10 * math.sin(math.pi * i / (n - 1)))) for a in [math.pi * q / 14 for q in range(15)]]); g.tube([p - V(p.x, 0, max(.25, p.z - z)).normalized() * .055 + V(0, .03 if i == 0 else -.03 if i == n - 1 else 0, 0) for p in rows[-1]], .026, 6, m=s.SPAR)          # (Stage 2.13: inside the cloth, all of them)
        for i in range(n - 1):
            for q in range(14):
                P = [rows[i][q], rows[i + 1][q], rows[i + 1][q + 1], rows[i][q + 1]]; nn = (P[2] - P[0]).cross(P[1] - P[3]); nn = nn if nn.z > 0 or (abs(nn.z) < .01 and nn.x * P[0].x > 0) else -nn; c = (P[0] + P[1] + P[2] + P[3]) / 4 - V(0, (P[0].y + P[1].y) / 2, H.deck(.05)); nn = nn if nn.dot(c) > 0 else -nn; f.face(P, nn, [(0, 0), (1, 0), (1, 1), (0, 1)], m=(q // 2) % 2)
        g.build('AwningHoops', s.M, s.root); f.build('Awning', M, s.root)

    def lamps(s, pr, n):
        H = s.H; zt = H.top(0); y = H.raw(0, zt).y - .16
        for k, x in enumerate((0,) if n is True else (0, -H.raw(0, zt).x * .72, H.raw(0, zt).x * .72)):
            u = (1.0 if k == 0 else .74) * s.hd.get('lampk', 1.0); h = .62 if k == 0 else .44; pr.tube([(x, y + .14, zt + .10), (x, y - .12, zt + .30 * u), (x, y - .20, zt + h)], .032, 8, m=s.IRON); c = V(x, y - .20, zt + h); L = lambda p: [(a * u, b * u) for a, b in p]
            pr.lathe(L([(0, 0), (.10, 0), (.17, .06), (.17, .09)]), c, seg=8, m=s.GOLD); pr.lathe(L([(.15, .09), (.20, .50)]), c, seg=8, m=s.GLASS, hard=.2); pr.lathe(L([(.23, .50), (.22, .54), (.12, .68), (.05, .72), (.05, .78), (0, .82)]), c, seg=8, m=s.GOLD); [pr.beam(c + V(.155 * math.cos(a), .155 * math.sin(a), .09) * u, c + V(.205 * math.cos(a), .205 * math.sin(a), .50) * u, .018, .018, m=s.GOLD, bev=0) for a in [i / 8 * math.tau for i in range(8)]]

    def sphere(s, pt):
        """King Manuel's badge, the armillary sphere, gilt on her stern, between two shields of the Order of Christ."""
        H, hb = s.H, s.hull; z = H.S(0) + H.rise + H.rise2 * .69; c = pt(z, 0, .10); R = .46; s.M += [material('ShieldWhite', (.80, .765, .67), rough=1)] if len(s.M) < 9 else []
        hb.lathe([(0, 0), (.57, 0), (.605, .02), (.605, .05), (.57, .07), (0, .07)], c + V(0, .085, 0), (0, -1, -.1), 28, kind='paint', hard=.6); hb.ring(c + V(0, .02, 0), .595, .032, (0, 1, .1), 30, 6, m=s.GOLD)
        for ax, r in (((0, 1, .1), R), ((1, .25, 0), R * .98), ((-1, .30, 0), R * .98), ((.42, .22, 1), R * .97), ((0, .30, 1), R * .96)):          # its circles, seen nearly edge on: flattened against the stern
            a = V(*ax).normalized(); u = a.orthogonal().normalized(); v = a.cross(u); hb.tube([(lambda p: c + V(p.x, -.03 + p.y * .10, p.z))((u * math.cos(k / 28 * math.tau) + v * math.sin(k / 28 * math.tau)) * r) for k in range(28)], .020, 6, m=s.GOLD, closed=True)
        hb.beam(c + V(-.24, -.04, -.50), c + V(.24, -.04, .50), .035, .035, m=s.GOLD, up=(0, 1, 0)); hb.lathe([(0, -.07), (.05, -.05), (.07, 0), (.05, .05), (0, .07)], c + V(0, -.06, 0), (0, 0, 1), 12, m=s.GOLD, hard=2)
        for sx in (-1, 1):
            p = pt(z + .05, sx * H.raw(0, z).x * .60, .03); hb.plate([(-.36, .46), (.36, .46), (.36, -.06), (.24, -.32), (0, -.50), (-.24, -.32), (-.36, -.06)], .05, p, (1, 0, 0), (0, .1, 1), m=8); q = p + V(0, -.032, 0)
            for O in ([(-.05, -.36), (.05, -.36), (.05, .38), (-.05, .38)], [(-.27, .03), (.27, .03), (.27, .13), (-.27, .13)]): hb.plate(O, .014, q, (1, 0, 0), (0, .1, 1), 'red' if 'red' in s.trim.rows else 'paint', seed=1)

    def hatch(s, pr, y, wx, wy):
        z = s.H.deck_y(y); T = 'timber'
        for q in (-1, 1): pr.box((q * wx / 2, y, z + .07), (.09, wy + .09, .18), T, seed=q + 1, bev=.018); pr.box((0, y + q * wy / 2, z + .07), (wx - .09, .09, .18), T, seed=q + 2, bev=.018)
        pr.box((0, y, z + .06), (wx - .08, wy - .08, .02), 'dark', bev=0)
        for i in range(6): f = (i + .5) / 6 - .5; pr.box((f * (wx - .09), y, z + .135), (.055, wy - .09, .035), 'light', bev=0, seed=i); pr.box((0, y + f * (wy - .09), z + .142), (wx - .09, .055, .035), 'light', bev=0, seed=i + 1)

    def gear(s):
        H, pr = s.H, s.props; hd = s.hd; dz = H.deck_y; T = 'timber'
        def aboard(x, y, r): return x if s.sp.get('platform') or hd.get('raft') else math.copysign(min(abs(x), min(H.inner(H.t_of(y + q), dz(y) + h) for q in (-.3, 0, .3) for h in (.02, .7)) - .10 - r), x) if x else x          # (nothing stands through her side)
        if 'hatch' in hd: s.hatch(pr, *hd['hatch'])
        if 'hatch2' in hd: s.hatch(pr, *hd['hatch2'])
        for (x, y) in hd.get('shot', []):                                                     # a rack of iron balls by the guns
            z = dz(y); x = aboard(x, y, .12); pr.box((x, y, z + .06), (.20, .74, .12), T, bev=.012, seed=1); [pr.lathe([(0, -.062), (.044, -.044), (.062, 0), (.044, .044), (0, .062)], (x, y - .28 + i * .14, z + .155), seg=8, m=s.IRON, hard=2) for i in range(5)]
        if 'binnacle' in hd:                                                                # the compass in its box, a lamp beside it
            x, y = hd['binnacle']; z = dz(y); pr.box((x, y, z + .42), (.44, .40, .80), 'light', bev=.02); pr.box((x, y, z + .84), (.52, .48, .06), T, bev=.02); pr.lathe([(.15, 0), (.17, .03), (.16, .06), (0, .06)], (x, y, z + .87), seg=16, m=s.GOLD); pr.box((x, y - .205, z + .55), (.26, .015, .26), m=s.GLASS, bev=0)
        if 'windlass' in hd:                                                                # a barrel on its side between two posts, turned with handspikes
            y = hd['windlass']; z = dz(y); w = min(1.25, H.inner(H.t_of(y), z) - 1.1)
            for q in (-1, 1): pr.box((q * w, y, z + .36), (.13, .34, .74), T, bev=.02, seed=q + 1); pr.beam((q * w, y + .12, z + .05), (q * w, y + .62, z + .05), .11, .10, T, seed=2)
            pr.cyl((-w + .06, y, z + .46), (w - .06, y, z + .46), .155, kind='light', seg=8); [pr.ring((x, y, z + .46), .165, .022, (1, 0, 0), 12, 5, m=s.ROPE) for x in (-.09, -.045, 0, .045, .09)]
            for x, a in ((-w * .55, .5), (w * .5, -.35)): pr.beam((x, y, z + .46), (x, y + math.sin(a) * .85, z + .46 + math.cos(a) * .85), .055, .055, 'light', bev=.01)
        if 'capstan' in hd:
            x, y = hd['capstan']; z = dz(y); pr.lathe([(.44, 0), (.44, .06), (.30, .10), (.24, .30), (.21, .55), (.25, .74), (.31, .78), (.31, .98), (.27, 1.02), (0, 1.02)], (x, y, z), seg=18, kind='timber', hard=.8); [pr.beam(V(x, y, z) + V(math.cos(a), math.sin(a), 0) * .25 + V(0, 0, .12), V(x, y, z) + V(math.cos(a), math.sin(a), 0) * .22 + V(0, 0, .74), .07, .07, 'light', up=(math.cos(a), math.sin(a), 0), seed=k) for k, a in enumerate([i / 6 * math.tau for i in range(6)])]
            [pr.box((x, y, z + .88), (1.7, .065, .065), 'light', rot=(0, 0, a), bev=.012, seed=1) for a in (.35, .35 + math.pi / 2)]
        if hd.get('lantern'):                                                               # the great lantern on the taffrail
            s.lamps(pr, hd['lantern'])
        for (x, y) in ():
            c = V(0, 0, 0); pr.lathe([(0, 0), (.10, 0), (.17, .06), (.17, .09)], c, seg=8, m=s.GOLD); pr.lathe([(.15, .09), (.20, .50)], c, seg=8, m=s.GLASS, hard=.2); pr.lathe([(.23, .50), (.22, .54), (.12, .68), (.05, .72), (.05, .78), (0, .82)], c, seg=8, m=s.GOLD); [pr.beam(c + V(.155 * math.cos(a), .155 * math.sin(a), .09), c + V(.205 * math.cos(a), .205 * math.sin(a), .50), .018, .018, m=s.GOLD, bev=0) for a in [i / 8 * math.tau for i in range(8)]]
        for (x, y) in hd.get('baskets', []):                                                 # nets in their baskets
            z = dz(y); x = aboard(x, y, .34); pr.lathe([(.24, 0), (.31, .30), (.33, .31), (.31, .33), (.28, .28), (0, .25)], (x, y, z), seg=14, m=s.ROPE, hard=.9); [pr.ring((x, y, z + q), .245 + .22 * q, .012, (0, 0, 1), 16, 5, m=s.ROPE) for q in (.06, .14, .22)]; pr.lathe([(.27, .27), (.22, .36), (.10, .42), (0, .43)], (x, y, z), seg=10, m=s.CANVAS, hard=2)
        for (x, y) in hd['barrels']:
            z = dz(y); x = aboard(x, y, .29); prof = [(.225, 0), (.262, .16), (.283, .34), (.283, .42), (.262, .60), (.225, .76)]; pr.lathe(prof, (x, y, z), seg=16, kind='light', seed=int(y * 7), hard=1.5); pr.lathe([(.225, .76), (.205, .76), (.20, .735), (0, .735)], (x, y, z), seg=16, kind='light')
            for a, r in ((.05, .236), (.20, .270), (.56, .270), (.71, .236)): pr.lathe([(r, -.022), (r + .009, -.02), (r + .009, .02), (r, .022)], (x, y, z + a), seg=16, m=s.IRON)
        if 'sacks' in hd: x, y = hd['sacks']; z = dz(y); x = aboard(x, y, .30)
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
        if s.hd.get('sewn'): s.stitches()
        if s.hd.get('outrigger'): s.zg = s.H.S(.5) + .27; s.outrigger()
        if s.hd.get('icebelt'): s.icebelt()
        for v in s.hd.get('vaults', ()): s.vault(**v)
        for v in s.hd.get('houses', ()): s.house(v['y0'], v['y1'], v['w'], v['wall'], v['h'], **{k: q for k, q in v.items() if k in ('x', 'door', 'win', 'roof', 'over')})
        for v in s.hd.get('shelves', ()): s.shelf(**v)
        if hd.get('bamboo'): s.bamboo(hd['bamboo'])
        for (x, y, n) in hd.get('bales', []):                                                  # bales of rice in straw, laid athwart her in heaps
            z = dz(y); st = s.mat('Straw', (.50, .37, .16)); x = aboard(x, y, .46); hp = []
            for lv in range(n):
                for i in range(n - lv): hp.append((y - (n - 1) * .22 + lv * .22 + i * .44, z + .21 + lv * .36))
            for i, (yy, zz) in enumerate(hp): pr.lathe([(0, -.40), (.10, -.39), (.17, -.36), (.205, -.20), (.21, 0), (.205, .20), (.17, .36), (.10, .39), (0, .40)], (x, yy, zz), (1, 0, 0), 11, m=st, hard=1.3); [pr.ring((x + q, yy, zz), .212, .012, (1, 0, 0), 11, 4, m=s.ROPE) for q in (-.24, 0, .24)]
        for (x, y, a) in hd.get('wanchors', []):                                               # an anchor of hard wood: two arms shod with iron, the stock low down by them
            z = dz(y) + .10; d = V(math.sin(a), math.cos(a), 0); o = V(d.y, -d.x, 0); c = V(x, y, z); pr.beam(c - d * .95, c + d * .80, .13, .13, T, bev=.02, seed=2); pr.beam(c - o * .62 + d * .28 + V(0, 0, .10), c + o * .62 + d * .28 + V(0, 0, .10), .10, .10, 'light', bev=.02, seed=1); pr.ring(c - d * .92, .10, .018, o, 12, 5, m=s.ROPE)
            for q in (-1, 1): e = c + d * .10 + o * q * .40; pr.beam(c + d * .80, e, .12, .10, T, bev=.02, seed=q + 2); pr.beam(e + (c + d * .80 - e) * .22, e - (c + d * .80 - e).normalized() * .05, .125, .108, m=s.IRON, bev=.01)
            [pr.ring(c + d * q, .085, .016, d, 10, 4, m=s.ROPE) for q in (.60, .64, .68, .24, .32)]
        for sd in (1, -1) if hd.get('leeboards') else ():                                      # boards let down over her lee side to hold her up to the wind (stowed on edge, half raised)
            y, l = hd['leeboards']; t = H.t_of(y); zt = H.S(t) - .06; p = H.raw(t, zt); X_ = max(H.edge(H.t_of(y + q), z) for q in (-l * .8, -l * .4, 0) for z in (zt, .6, .0)) + .10; pr.plate([(.16, .12), (-.10, .20), (-l * .55, -.30), (-l * .96, -1.05), (-l, -1.45), (-l * .82, -1.62), (-l * .45, -1.32), (.02, -.35), (.18, -.10)], .09, (sd * X_, y, zt - .10), (0, 1, 0), (0, 0, 1), 'oak', seed=2)
            for f in (.25, .55, .80): pr.box((sd * (X_ + .05), y - l * f, zt - .10 - 1.42 * f + .02), (.02, .09, .62), m=s.IRON, bev=.003, rot=(.45, 0, 0))
            pr.cyl((sd * (X_ - .14), y, zt - .10), (sd * (X_ + .10), y, zt - .10), .06, kind='light', seg=10); pr.tube([(sd * X_, y - l * .9, zt - 1.15), (sd * (X_ + .02), y - l * .82, zt - .3), (sd * (H.edge(H.t_of(y - l * .8), H.S(H.t_of(y - l * .8))) - .05), y - l * .8, H.S(H.t_of(y - l * .8)) + .08)], .018, 6, m=s.ROPE)
        for (x, y) in hd.get('chests', []):                                                    # a sea chest, iron on its corners
            z = dz(y); x = aboard(x, y, .30); pr.box((x, y, z + .19), (.44, .78, .36), 'oak', bev=.012, seed=int(y * 3)); pr.box((x, y, z + .405), (.48, .82, .07), T, bev=.02, seed=2); [pr.box((x, y + q * .27, z + .215), (.455 if k else .492, .045, .37 if k else .078), m=s.IRON, bev=0) if k else pr.box((x, y + q * .27, z + .405), (.492, .045, .078), m=s.IRON, bev=0) for q in (-1, 1) for k in (0, 1)]
        for (x, y) in hd.get('jars', []):                                                      # great jars of oil, water, rice wine or dates
            z = dz(y); x = aboard(x, y, .24); pr.lathe([(0, 0), (.13, 0), (.19, .10), (.245, .30), (.225, .48), (.13, .60), (.105, .66), (.135, .71), (.115, .73), (.085, .68), (0, .66)], (x, y, z), seg=14, m=s.jar(), hard=1.1); [pr.ring((x, y, z + q), r, .012, (0, 0, 1), 14, 5, m=s.ROPE) for q, r in ((.16, .222), (.44, .236))]
        for sd in (1, -1) if hd.get('eyes') else ():                                           # she sees her way: an eye on either bow
            t, dz_, r = hd['eyes']; p, na = H.at(t, H.S(t) - dz_, .028, sd); s.hull.lathe([(r, -.03), (r, 0), (r * .94, .012), (0, .016)], p, na, 22, m=s.mat('ShieldWhite', (.80, .765, .67)), hard=.5); s.hull.ring(p + na * .008, r, r * .11, na, 22, 6, m=s.DARK); s.hull.lathe([(r * .48, .012), (r * .46, .026), (0, .034)], p, na, 16, m=s.DARK, hard=.5)
        if hd.get('naga'): s.naga()
        for (x, y, a) in hd.get('anchors', []):                                                # an anchor lying on her deck, its stock unshipped beside it
            z = dz(y) + .05; d = V(math.sin(a), math.cos(a), 0); o = V(d.y, -d.x, 0); c = V(x, y, z); f = c + d * .55; pr.cyl(c - d * .55, f, .026, .034, seg=8, m=s.IRON); pr.ring(c - d * .62, .07, .013, o, 12, 6, m=s.IRON); pr.beam(c - o * .42 - d * .1 + V(0, 0, .05), c + o * .42 - d * .2 + V(0, 0, .05), .07, .08, T, bev=.012)
            [pr.tube([f, f + o * q * .16 - d * .02, f + o * q * .30 - d * .11, f + o * q * .37 - d * .25], [.034, .030, .024, .014], 7, m=s.IRON) for q in (-1, 1)]
        if s.bow_ or s.hd.get('corsia'): s.galley()
        if s.hd.get('awning'): s.awning()
        if hd.get('boats'): s.boats18()
        if hd.get('hammocks'): s.hammocks18()
        for sd in (1, -1) if not hd.get('nocat') else ():                                     # an anchor under each cathead, flat against the bow, clear of the planking
            c = s.cat[sd]; tc, t = hd.get('cat', (.888, .842)); a, na = H.at(t, H.top(tc) - hd.get('anchor', .27 if not H.frise else .62), .13, sd); al = V(-.18 * sd * 0, -1, -.16).normalized(); al = (al - na * al.dot(na)).normalized(); top = c + V(0, -.02, -.30); shank = (a - top); L = 1.12 * (H.L / 12.5) ** .5; d = shank.normalized(); foot = top + d * L; sidew = V(0, 0, 1); sidew = (sidew - d * sidew.dot(d)).normalized(); out = d.cross(sidew)
            pr.cyl(top, foot, .030, .038, seg=8, m=s.IRON); pr.ring(top - d * .07, .075, .014, out, 12, 6, m=s.IRON)
            for q in (-1, 1):
                pr.tube([foot, foot + sidew * q * .16 - d * .025, foot + sidew * q * .30 - d * .12, foot + sidew * q * .38 - d * .26], [.038, .034, .028, .016], 8, m=s.IRON); f = foot + sidew * q * .335 - d * .185
                pr.plate([(-.10, -.055), (.10, 0), (-.10, .055)], .014, f - sidew * q * .02, along=(sidew * q * .45 - d).normalized(), up=out, m=s.IRON)
            pr.beam(top + d * .08 - out * .48, top + d * .08 + out * .48, .07, .09, T, up=d, bev=.015); pr.tube([c + V(0, 0, -.05), top - d * .14], .016, 6, m=s.ROPE); p = H.at(t + .01, H.top(t) - .02, .05, sd)[0]; pr.tube([foot - d * .18, (foot + p) / 2 + na * .06, p], .014, 6, m=s.ROPE)
        if 'sweep' in hd: return s.sweep_oar() if hd['sweep'] else None
        # ---- steering
        if hd.get('qrudder'):                                                                  # a steering oar, or a rudder hung over her quarter; the tiller comes in over the rail to the middle of her
            sq, yq, *both = hd['qrudder']; t = H.t_of(yq); zq = H.top(t); xr = H.raw(t, zq).x + .15; D = -H.keel_z(t); zt = max(zq + .42, H.deck_y(yq) + .98); b = .38; TL = (xr - .28) / math.cos(b)
            def blade(mb):
                mb.cyl((0, 0, zt + .10), (0, 0, .15), .055, .062, 'light', 10); mb.cyl((0, 0, .152), (0, 0, -D - .25), .0615, .045, 'light', 10); w = hd.get('blade', .42); mb.plate([(.07, .25), (.10, -.10), (.10, -D - .35), (.02, -D - .50), (-w * .75, -D - .46), (-w, -D - .25), (-w * .92, -.45), (-.10, .12)], .05, (0, 0, 0), (0, 1, 0), (0, 0, 1), 'oak', seed=1)
                for z in (-.25, -D * .7): mb.box((0, -w * .30, z), (.062, w * .8, .05), m=s.IRON if not hd.get('sewn') else s.ROPE, bev=.004)
            rud = HB(s.trim); blade(rud); rud.box((0, 0, zt), (.15, .15, .16), T, bev=.02); ro = rud.build('Rudder', s.M, s.root); ro.location = (sq * xr, yq, 0); ro.rotation_euler = (.10, 0, 0)
            d = V(-sq * math.cos(b), math.sin(b), 0); til = HB(s.trim); til.lathe([(.045, .02), (.046, TL * .4), (.036, TL - .25), (.040, TL - .06), (.028, TL), (0, TL + .01)], (0, 0, 0), d, 10, kind='light', hard=1.5); to = til.build('Tiller', s.M, ro); to.location = (0, 0, zt); to.rotation_euler = (-.10, 0, 0); g = d * (TL - .05); empty('TillerGrip', (g.x, g.y, -.10), to)
            empty('HelmStand', (sq * xr + g.x - sq * .5, yq + g.y - .18, H.deck_y(yq + g.y - .18)), s.root)
            for q in ((sq, -sq) if both else (sq,)):                                           # the chock it lies in on the rail, and its lashing
                x = H.raw(t, zq).x; pr.box((q * (x + .05), yq + .13, zq + .04), (.30, .12, .20), T, bev=.02, seed=1); pr.box((q * (x + .05), yq - .13, zq + .04), (.30, .12, .20), T, bev=.02, seed=2); [pr.ring((q * xr, yq, zq + .02 + k * .035), .085, .016, (0, 0, 1), 12, 5, m=s.ROPE) for k in range(3)]
            if both: pr.M = Matrix.Translation((-sq * xr, yq, 0)) @ Matrix.Rotation(.10, 4, 'X'); blade(pr); pr.M = None
            return
        TL = s.sp['tiller']; kz = H.keel_z(0); st = H.main_deck(.01) + 1.0 if hd.get('whip') else H.deck(.01) + 1.25; rud = HB(s.trim); w = .8 + .03 * H.L; O = [(.05, kz + .06), (-w, kz + .06), (-w * .97, -.35), (-w * .72, .42), (-w * .40, H.MD), (-.12, H.MD + .42), (.05, H.MD + .42)]
        if hd.get('wheel'):
            s.rudder18(rud, kz); ro = rud.build('Rudder', s.M, s.root); ro.location = (0, -H.L / 2 - .16, 0); ro.rotation_euler = (.03, 0, 0); return s.wheel18()
        if hd.get('jrudder'): w, dp = hd['jrudder']; O = [(.05, kz - dp), (-w * .92, kz - dp + .10), (-w, kz - dp + .30), (-w * .98, .42), (-w * .86, .62), (-.20, .74), (-.12, H.MD + .42), (.05, H.MD + .42)]          # (deep and square; it can be hoisted up in shoal water)
        rud.plate(O, .13, (0, 0, 0), (0, 1, 0), (0, 0, 1), 'tar', seed=1)
        for q in (-1, 1):
            for i in range(1, 5): yy = -w * i / 5; rud.box((q * .067, yy, (kz + .30) / 2 - .05), (.006, .012, min(1.0, .25 - kz * .9)), 'dark', bev=0)                       # (the planks it is made of)
            for z in (kz * .72, -.12, H.MD * .62): l = .62 if z < 0 else .42; rud.box((q * .072, -l / 2 + .04, z), (.016, l, .075), m=s.IRON, bev=.004)
        rud.cyl((0, 0, H.MD + .25), (0, 0, st), .10, .095, 'timber', 12); rud.box((0, 0, st - .06), (.25, .25, .22), T, bev=.03)
        for q in (0, .17): rud.box((0, 0, st - .14 + q), (.265, .265, .03), m=s.IRON, bev=.005)
        ro = rud.build('Rudder', s.M, s.root); sk = s.sp.get('straight') or ((0, (H.raw(0, kz * .5).y - H.raw(0, H.MD).y) / (H.MD - kz * .5)) if H.sharp else None); rk = math.atan(sk[1]) if sk else .1; yh = H.raw(0, 0).y - .15 if sk else -H.L / 2 - .12; ro.location = (0, yh, 0); ro.rotation_euler = (rk, 0, 0); til = HB(s.trim); a = .06; d = V(0, math.cos(a), -math.sin(a))
        til.box((0, .10, 0), (.13, .30, .13), T, bev=.02); til.lathe([(.062, .12), (.060, TL * .3), (.050, TL * .7), (.040, TL - .32), (.044, TL - .30), (.033, TL - .27), (.036, TL - .10), (.044, TL - .05), (.030, TL), (0, TL + .01)], (0, 0, 0), d, 10, kind='light', hard=1.5)
        if H.sharp and not H.aftw: rud = HB(s.trim); rud.beam((-.03, 0, 0), (.21, 0, 0), .15, .13, T, bev=.02); rud.build('RudderYoke', s.M, ro, (0, 0, (st - .12) / math.cos(rk)))          # (she has a tall sternpost: the tiller passes beside it)
        to = til.build('Tiller', s.M, ro); to.location = (.18 if H.sharp and not H.aftw else 0, 0, (st - .12) / math.cos(rk) if sk else st - .12); to.rotation_euler = (-rk, 0, 0); empty('TillerGrip', (0, TL - .05, -.17), to); (empty('HelmStand', (hd.get('helm', .45), yh - (math.tan(rk) * st if sk else 0) + TL * .95, H.deck(.01)), s.root) if not hd.get('whip') else None)
        if hd.get('whip'):                                                                  # a lever that comes up through the quarterdeck from the tiller below; the game leans it over as she steers
            y = hd['whip']; z = dz(y); pr.box((0, y, z + .035), (.62, .34, .07), T, bev=.02); pr.box((0, y, z + .072), (.46, .10, .01), 'dark', bev=0); wh = HB(s.trim); wh.lathe([(.042, -.25), (.042, .30), (.034, .80), (.030, 1.30), (.040, 1.36), (.040, 1.42), (0, 1.46)], seg=10, kind='light', hard=1.2)
            e = empty('Whipstaff', (0, y, z), s.root); wh.build('WhipstaffMesh', s.M, e); empty('HelmStand', (0, y - .60, z), s.root)

    def markers(s):
        H = s.H; dp = empty('DeckProfile', (0, 0, 0), s.root)
        for k in range(int(H.L / .25) + 1): t = min(.995, max(.005, k * .25 / H.L)); empty('Deck_%03d' % k, (0, H.y(t), H.deck_y(H.y(t))), dp)
        for k, (job, x, y, yaw, *to) in enumerate(s.hd['crew']):
            if to: [empty('Crew_%s_%d_%s' % (job, k, q), (a, b, H.deck_y(b)), s.root) for q, a, b in (('A', x, y), ('B', *to))]; continue
            e = empty('Crew_%s_%d' % (job, k), (x, y, H.deck_y(y)), s.root); e.rotation_euler = (0, 0, math.radians(yaw))

    def build(s):
        for sd in (1, -1): s.side(sd)
        s.decks(); s.ends(); s.ports(); s.wounds(); (s.head18() if s.hd.get('head') else None); s.rig(); s.gear(); (s.oars() if s.hd.get('oars') else None); s.colours(); s.clear(); s.hull.build('Hull', s.M, s.root); s.props.build('Props', s.M, s.root); s.markers(); print(s.key, 'triangles: hull', s.hull.tris(), 'props', s.props.tris(), 'ports', [m.tris() for m in s.lids], 'whole', [m.tris() for m in s.whole.values()], 'broken', [m.tris() for m in s.broken.values()])


if __name__ == '__main__':
    av = sys.argv; out = av[av.index('--outdir') + 1] if '--outdir' in av else os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/models/ships'); only = av[av.index('--only') + 1].split(',') if '--only' in av else list(HD)
    for key in only: Ship(key).build(); export_glb(os.path.normpath(os.path.join(os.path.abspath(out), HD[key].get('out', key + '.glb'))))
