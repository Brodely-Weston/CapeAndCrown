"""
Cape & Crown — the Portuguese fleet c. 1502. A parametric generator for every ship type except the light caravel
(which keeps its hand-tuned build_caravel.py), built the same way: lofted planked hull with castle steps,
planked decks and bulkheads, wales and channels, masts with shrouds, ratlines and stays, lateen or square
sails with the Cross of the Order of Christ, a hanging rudder with tiller (and a whipstaff on the big ships),
guns, deck furniture, and markers for the crew and rowers.

    blender --background --python tools/blender/build_ships.py -- --outdir godot/assets/models/ships [--only nau] [--preview DIR]

Life scale (1 unit = 1 m). Blender axes: +X starboard, +Y bow, +Z up, waterline at Z = 0.
Node names Godot reads (scripts/ship.gd, scripts/crew.gd):
    Pivot_<Name> / Sail_<Name>     yard pivot and its sail; names beginning "Sq" are square sails, others lateen
    FlagPole*, EnsignPole          stream downwind
    Rudder > Tiller > TillerGrip   steering (the grip is where the helmsman's hands go); Whipstaff on whipstaff ships
    HelmStand                      where the captain stands
    Crew_<job>_<n>[_A|_B]          deck crew stations (walkers have two ends)
    Rower_<L|R>_<n>, Oar_<L|R>_<n> rowers' seats (facing aft) and oars (pivot at the thole pin, blade along +X)
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tw_common import *
from ship_rig import Rig

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
OUTDIR, ONLY, PREVIEW = 'ships', None, None
for i, a in enumerate(argv):
    if a == '--outdir': OUTDIR = argv[i + 1]
    if a == '--only': ONLY = argv[i + 1].split(',')
    if a == '--preview': PREVIEW = argv[i + 1]
OUTDIR = os.path.abspath(OUTDIR)

# ============================================================================ the ship types
# L, B: length and beam; D: keel depth below the waterline; FB: freeboard (sheer height) amidships;
# bulwark: rail height above the main deck; aft/fore: castle tiers (t, rise); masts; oars per side; crew stations.
# outrigger (Stage 1.43): dict(off=gap from the hull's side to each float, n=booms, gallery=paddlers' walkway on the booms)
SPECS = {
    'bergantim': dict(  # small, fast oared craft with one lateen sail: dispatch boat and coastal raider
        L=15.0, B=3.0, D=0.9, FB=1.0, bulwark=0.35, bow_rise=0.35, stern_rise=0.6, stern_w=0.35, bow_p=1.6, galley=True,
        aft=[(0.14, 0.4)], fore=[(0.9, 0.3)], ram=1.6, oars=dict(n=6, t0=0.24, t1=0.78), band=(0.55, 0.12, 0.10), upper=(0.86, 0.80, 0.68),
        masts=[dict(name='Main', kind='lateen', t=0.6, h=8.2, r0=0.13, rake=0.1, yard=10.5)],
        guns=dict(bow=1, swivels=1), steering='tiller', tiller=1.7, awning=True,
        crew=[('lookout', 0.87, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0), ('idle', 0.07, 0.4, None, 180)],
        props=[('coil', 0.5, 0.0), ('barrel', 0.2, 0.45), ('barrel', 0.2, -0.45)]),
    'barca': dict(  # the humble barca of the first voyages down the African coast: one square sail, half-decked
        L=12.5, B=4.0, D=1.2, FB=1.35, bulwark=0.55, bow_rise=0.5, stern_rise=0.3, stern_w=0.55,
        aft=[(0.2, 1.0)], fore=[], band=(0.22, 0.32, 0.45), upper=(0.62, 0.45, 0.28),
        masts=[dict(name='SqMain', kind='square', t=0.56, h=8.6, r0=0.19, rake=0.04, course=6.4, drop=5.6)],
        guns=dict(swivels=2), steering='tiller', tiller=2.0,
        crew=[('haul', 0.5, 0.45, None, 0), ('lookout', 0.92, 0.0, None, 0), ('coil', 0.36, -0.8, None, 180)],
        props=[('barrel', 0.78, 1.1), ('barrel', 0.78, 0.5), ('crate', 0.3, 1.0), ('sacks', 0.72, -0.9), ('grating', 0.66, 0.0), ('coil', 0.86, -0.6)]),
    'barinel': dict(  # bigger cousin of the barca: square main, lateen mizzen, and sweeps for calms and rivers
        L=17.0, B=5.0, D=1.5, FB=1.6, bulwark=0.55, bow_rise=0.6, stern_rise=0.4, stern_w=0.58,
        aft=[(0.24, 1.2)], fore=[(0.88, 0.6)], oars=dict(n=5, t0=0.34, t1=0.78), band=(0.50, 0.30, 0.12), upper=(0.62, 0.45, 0.28),
        masts=[dict(name='SqMain', kind='square', t=0.58, h=11.0, r0=0.22, rake=0.04, course=8.6, drop=7.6),
               dict(name='Mizzen', kind='lateen', t=0.13, h=6.5, r0=0.13, rake=0.08, yard=7.5)],
        guns=dict(swivels=3), steering='tiller', tiller=2.3,
        crew=[('haul', 0.53, 0.45, None, 0), ('lookout', 0.93, 0.0, None, 0), ('repair', 0.3, 1.2, None, -90), ('coil', 0.15, -0.6, None, 180)],
        props=[('grating', 0.66, 0.0), ('barrel', 0.84, 1.0), ('barrel', 0.84, 0.4), ('crate', 0.27, -1.1), ('coil', 0.83, -0.7), ('firebox', 0.8, -1.0)]),
    'fusta': dict(  # light galley used in the Indian Ocean and off Morocco: one big lateen, 10 oars a side
        L=24.0, B=4.0, D=1.1, FB=1.05, bulwark=0.35, bow_rise=0.35, stern_rise=0.75, stern_w=0.32, bow_p=1.6, galley=True,
        aft=[(0.13, 0.45)], fore=[(0.855, 0.35)], ram=2.6, oars=dict(n=10, t0=0.18, t1=0.82), band=(0.12, 0.25, 0.45), upper=(0.86, 0.80, 0.68),
        masts=[dict(name='Main', kind='lateen', t=0.62, h=11.5, r0=0.17, rake=0.1, yard=15.5)],
        guns=dict(bow=3, swivels=3), steering='tiller', tiller=2.2, awning=True,
        crew=[('lookout', 0.86, 0.0, None, 0), ('haul', 0.58, 0.0, None, 0), ('idle', 0.06, 0.5, None, 180), ('carry', 0.24, 0.0, 0.8, None)],
        props=[('coil', 0.52, 0.0), ('barrel', 0.16, 0.55), ('barrel', 0.16, -0.55)]),
    'caravelaRedonda': dict(  # the "round" caravel: square foremast for running, two lateens for the wind
        L=22.0, B=6.2, D=2.0, FB=2.0, bulwark=0.55, bow_rise=0.7, stern_rise=0.3, stern_w=0.6,
        aft=[(0.26, 1.45)], fore=[(0.9, 0.75)], band=(0.46, 0.17, 0.11), upper=(0.60, 0.42, 0.25),
        masts=[dict(name='SqFore', kind='square', t=0.8, h=11.5, r0=0.2, rake=0.05, course=7.4, drop=6.6, top=True, topmast=4.5, topsail=4.4),
               dict(name='Main', kind='lateen', t=0.55, h=16.5, r0=0.27, rake=0.12, yard=21.0),
               dict(name='Mizzen', kind='lateen', t=0.16, h=9.5, r0=0.17, rake=0.1, yard=11.5)],
        guns=dict(swivels=4), steering='tiller', tiller=2.5, boat=True,
        crew=[('haul', 0.51, 0.5, None, 0), ('haul', 0.76, 0.5, None, 0), ('lookout', 0.95, 0.0, None, 0), ('swab', 0.32, -1.5, 0.7, None),
              ('carry', 0.34, 1.6, 0.72, None), ('repair', 0.62, 2.1, None, -90), ('coil', 0.18, -0.8, None, 180), ('idle', 0.45, -2.2, None, 90)],
        props=[('grating', 0.64, 0.0), ('barrel', 0.84, 1.8), ('barrel', 0.84, 1.2), ('crate', 0.71, -1.8), ('sacks', 0.69, 1.9),
               ('windlass', 0.86, 0.0), ('firebox', 0.81, -1.6), ('coil', 0.88, -1.4), ('binnacle', 0.24, 0.0)]),
    'galley': dict(  # the war galley: long, low, a beak and bow guns, 14 oars a side shown, poop with its awning
        L=40.0, B=5.5, D=1.4, FB=1.15, bulwark=0.35, bow_rise=0.45, stern_rise=1.0, stern_w=0.3, bow_p=1.5, galley=True,
        aft=[(0.12, 0.5)], fore=[(0.86, 0.45)], ram=5.0, oars=dict(n=14, t0=0.16, t1=0.84), band=(0.62, 0.10, 0.10), upper=(0.88, 0.84, 0.74),
        masts=[dict(name='Main', kind='lateen', t=0.58, h=17.0, r0=0.24, rake=0.1, yard=26.0),
               dict(name='Fore', kind='lateen', t=0.81, h=11.0, r0=0.17, rake=0.15, yard=15.0)],
        guns=dict(bow=5, swivels=6), steering='tiller', tiller=2.6, awning=True,
        crew=[('lookout', 0.87, 0.0, None, 0), ('haul', 0.55, 0.0, None, 0), ('haul', 0.78, 0.0, None, 0),
              ('idle', 0.05, 0.6, None, 180), ('carry', 0.22, 0.0, 0.84, None)],
        props=[('coil', 0.5, 0.0), ('coil', 0.75, 0.0), ('barrel', 0.14, 0.9), ('barrel', 0.14, -0.9)]),
    'nau': dict(  # the carrack of the India run: towering castles, square courses and topsails, whipstaff steering
        L=28.0, B=8.5, D=2.6, FB=2.6, bulwark=0.9, bow_rise=0.5, stern_rise=0.3, stern_w=0.62,
        aft=[(0.3, 2.2), (0.14, 2.0)], fore=[(0.83, 2.3)], overhang=2.4, band=(0.62, 0.48, 0.18), upper=(0.58, 0.40, 0.24),
        masts=[dict(name='SqFore', kind='square', t=0.8, h=14.5, r0=0.3, rake=0.08, course=10.0, drop=8.5, top=True, topmast=6.5, topsail=6.2),
               dict(name='SqMain', kind='square', t=0.51, h=19.0, r0=0.42, rake=0.03, course=14.5, drop=11.5, top=True, topmast=8.5, topsail=8.8),
               dict(name='Mizzen', kind='lateen', t=0.22, h=11.5, r0=0.22, rake=0.08, yard=14.0)],
        bowsprit=dict(len=10.0, ang=0.5, sprit=7.0), guns=dict(ports=4, swivels=4), steering='whipstaff', boat=True,
        crew=[('haul', 0.48, 0.7, None, 0), ('haul', 0.77, 0.6, None, 0), ('lookout', 0.91, 0.0, None, 0), ('swab', 0.34, -2.3, 0.7, None),
              ('carry', 0.35, 2.4, 0.72, None), ('repair', 0.6, 3.2, None, -90), ('coil', 0.25, -1.4, None, 180), ('idle', 0.08, 1.2, None, 90),
              ('idle', 0.88, -1.6, None, 90), ('idle', 0.62, -3.1, None, 90)],
        props=[('grating', 0.62, 0.0), ('capstan', 0.4, 0.0), ('barrel', 0.68, 3.0), ('barrel', 0.68, 2.4), ('crate', 0.44, -3.0), ('crate', 0.44, 3.0),
               ('sacks', 0.66, -3.0), ('firebox', 0.71, -2.0), ('coil', 0.72, 1.6), ('binnacle', 0.27, 0.0), ('barrel', 0.9, 1.0)]),
    'galleon': dict(  # the new galleon: lower forecastle set back, long beakhead, square transom with galleries, four masts
        L=32.0, B=9.0, D=2.9, FB=2.6, bulwark=0.9, bow_rise=0.4, stern_rise=0.45, stern_w=0.82, tmax=0.42,
        aft=[(0.3, 2.1), (0.16, 2.0)], fore=[(0.81, 1.9)], beak=4.6, band=(0.70, 0.14, 0.12), upper=(0.52, 0.36, 0.22), paint=(0.82, 0.62, 0.22),
        masts=[dict(name='SqFore', kind='square', t=0.77, h=15.5, r0=0.32, rake=0.06, course=10.5, drop=9.0, top=True, topmast=7.0, topsail=6.8),
               dict(name='SqMain', kind='square', t=0.5, h=20.5, r0=0.45, rake=0.03, course=15.0, drop=12.0, top=True, topmast=9.0, topsail=9.4),
               dict(name='Mizzen', kind='lateen', t=0.255, h=12.5, r0=0.24, rake=0.08, yard=15.0),
               dict(name='Bonaventure', kind='lateen', t=0.09, h=9.0, r0=0.17, rake=0.08, yard=10.0)],
        bowsprit=dict(len=11.0, ang=0.42, sprit=7.6), guns=dict(ports=6, lower=7, swivels=4), steering='whipstaff', boat=True,
        crew=[('haul', 0.47, 0.7, None, 0), ('haul', 0.74, 0.6, None, 0), ('lookout', 0.88, 0.0, None, 0), ('swab', 0.33, -2.5, 0.68, None),
              ('carry', 0.34, 2.6, 0.7, None), ('repair', 0.58, 3.4, None, -90), ('coil', 0.26, -1.3, None, 180), ('idle', 0.06, 1.2, None, 90),
              ('idle', 0.85, -1.8, None, 90), ('idle', 0.42, -3.4, None, 90), ('idle', 0.42, 3.4, None, -90), ('swab', 0.18, -1.6, 0.27, None)],
        props=[('grating', 0.62, 0.0), ('grating', 0.38, 0.0), ('capstan', 0.55, 0.0), ('barrel', 0.7, 3.0), ('barrel', 0.7, 2.4), ('crate', 0.66, -3.2),
               ('sacks', 0.68, -2.6), ('firebox', 0.72, 2.0), ('coil', 0.74, -1.4), ('binnacle', 0.27, 0.0)]),

    # ---- England, c. 1502 (Stage 1.24): Tudor green-and-white upper works; sails bear the red cross of St George
    'crayer': dict(  # the small English coaster of the Channel and North Sea trades: one square sail and a mizzen
        L=14.0, B=4.6, D=1.3, FB=1.45, bulwark=0.6, bow_rise=0.55, stern_rise=0.35, stern_w=0.56,
        aft=[(0.2, 1.1)], fore=[(0.9, 0.5)], band=(0.16, 0.38, 0.22), upper=(0.58, 0.43, 0.27), sail_cross='george',
        masts=[dict(name='SqMain', kind='square', t=0.56, h=9.6, r0=0.2, rake=0.04, course=7.2, drop=6.2),
               dict(name='Mizzen', kind='lateen', t=0.12, h=5.6, r0=0.12, rake=0.08, yard=6.2)],
        guns=dict(swivels=2), steering='tiller', tiller=2.0,
        crew=[('haul', 0.52, 0.45, None, 0), ('lookout', 0.92, 0.0, None, 0), ('coil', 0.34, -0.8, None, 180)],
        props=[('barrel', 0.78, 1.1), ('barrel', 0.78, 0.5), ('crate', 0.3, 1.0), ('sacks', 0.72, -0.9), ('grating', 0.66, 0.0), ('coil', 0.86, -0.6)]),
    'balinger': dict(  # the balinger: a long, light English sailing barge with sweeps, used for war and dispatches
        L=19.0, B=4.4, D=1.2, FB=1.3, bulwark=0.5, bow_rise=0.55, stern_rise=0.5, stern_w=0.45,
        aft=[(0.16, 0.8)], fore=[(0.88, 0.5)], oars=dict(n=8, t0=0.25, t1=0.8), band=(0.16, 0.38, 0.22), upper=(0.86, 0.82, 0.72),
        sail_cross='george',
        masts=[dict(name='SqMain', kind='square', t=0.56, h=11.0, r0=0.2, rake=0.05, course=8.2, drop=7.0),
               dict(name='Mizzen', kind='lateen', t=0.13, h=6.0, r0=0.12, rake=0.08, yard=6.8)],
        guns=dict(swivels=3), steering='tiller', tiller=2.2,
        crew=[('lookout', 0.93, 0.0, None, 0), ('haul', 0.55, 0.0, None, 0), ('idle', 0.08, 0.5, None, 180), ('coil', 0.3, 0.0, None, 180)],
        props=[('coil', 0.5, 0.0), ('barrel', 0.9, 0.6), ('barrel', 0.9, -0.6)]),
    'bark': dict(  # the English bark: a handy three-master, square fore and main with a main topsail, lateen mizzen
        L=22.0, B=6.6, D=2.1, FB=2.1, bulwark=0.6, bow_rise=0.6, stern_rise=0.35, stern_w=0.62,
        aft=[(0.26, 1.5)], fore=[(0.88, 1.1)], band=(0.16, 0.38, 0.22), upper=(0.60, 0.44, 0.27), paint=(0.88, 0.86, 0.80),
        sail_cross='george',
        masts=[dict(name='SqFore', kind='square', t=0.8, h=12.0, r0=0.22, rake=0.06, course=8.2, drop=7.0),
               dict(name='SqMain', kind='square', t=0.52, h=16.0, r0=0.3, rake=0.03, course=11.0, drop=9.0, top=True, topmast=5.5, topsail=6.4),
               dict(name='Mizzen', kind='lateen', t=0.17, h=9.5, r0=0.17, rake=0.08, yard=11.0)],
        bowsprit=dict(len=7.0, ang=0.45, sprit=5.0), guns=dict(ports=3, swivels=2), steering='tiller', tiller=2.5, boat=True,
        crew=[('haul', 0.5, 0.5, None, 0), ('haul', 0.77, 0.5, None, 0), ('lookout', 0.94, 0.0, None, 0), ('swab', 0.32, -1.6, 0.7, None),
              ('carry', 0.34, 1.7, 0.72, None), ('repair', 0.62, 2.2, None, -90), ('coil', 0.2, -0.8, None, 180), ('idle', 0.45, -2.3, None, 90)],
        props=[('grating', 0.64, 0.0), ('barrel', 0.84, 1.8), ('barrel', 0.84, 1.2), ('crate', 0.7, -1.9), ('sacks', 0.69, 2.0),
               ('windlass', 0.86, 0.0), ('firebox', 0.81, -1.6), ('coil', 0.88, -1.4), ('binnacle', 0.24, 0.0)]),
    'greatShip': dict(  # the King's great ship (the Regent, the Sovereign): a four-masted carrack with towering castles
        L=36.0, B=10.5, D=3.2, FB=2.9, bulwark=1.0, bow_rise=0.55, stern_rise=0.35, stern_w=0.64,
        aft=[(0.3, 2.4), (0.15, 2.2)], fore=[(0.82, 2.7)], overhang=3.0, band=(0.16, 0.38, 0.22), upper=(0.56, 0.40, 0.24),
        paint=(0.88, 0.86, 0.80), sail_cross='george',
        masts=[dict(name='SqFore', kind='square', t=0.8, h=17.0, r0=0.34, rake=0.07, course=12.0, drop=10.0, top=True, topmast=7.5, topsail=7.4),
               dict(name='SqMain', kind='square', t=0.5, h=23.0, r0=0.5, rake=0.03, course=17.0, drop=13.5, top=True, topmast=10.0, topsail=10.5),
               dict(name='Mizzen', kind='lateen', t=0.25, h=14.0, r0=0.26, rake=0.08, yard=17.0),
               dict(name='Bonaventure', kind='lateen', t=0.1, h=10.0, r0=0.19, rake=0.08, yard=11.5)],
        bowsprit=dict(len=12.0, ang=0.5, sprit=8.0), guns=dict(ports=7, lower=8, swivels=6), steering='whipstaff', boat=True,
        crew=[('haul', 0.47, 0.8, None, 0), ('haul', 0.76, 0.7, None, 0), ('lookout', 0.9, 0.0, None, 0), ('swab', 0.33, -2.8, 0.68, None),
              ('carry', 0.34, 2.9, 0.7, None), ('repair', 0.58, 3.9, None, -90), ('coil', 0.26, -1.5, None, 180), ('idle', 0.07, 1.3, None, 90),
              ('idle', 0.86, -2.0, None, 90), ('idle', 0.42, -3.9, None, 90), ('idle', 0.42, 3.9, None, -90), ('swab', 0.18, -1.8, 0.27, None)],
        props=[('grating', 0.62, 0.0), ('grating', 0.38, 0.0), ('capstan', 0.55, 0.0), ('barrel', 0.7, 3.4), ('barrel', 0.7, 2.7), ('crate', 0.66, -3.6),
               ('sacks', 0.68, -3.0), ('firebox', 0.72, 2.3), ('coil', 0.74, -1.6), ('binnacle', 0.27, 0.0)]),

    # ---- France, c. 1502 (Stage 1.25): royal blue upper works, plain canvas
    'nef': dict(  # the old French and Mediterranean nef: a deep round ship, one great square sail, castles fore and aft
        L=20.0, B=7.0, D=2.0, FB=2.0, bulwark=0.7, bow_rise=0.75, stern_rise=0.45, stern_w=0.66,
        aft=[(0.25, 1.6)], fore=[(0.86, 1.3)], band=(0.14, 0.22, 0.52), upper=(0.60, 0.44, 0.27), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.55, h=14.0, r0=0.3, rake=0.04, course=11.0, drop=9.0, top=True, topmast=3.5, topsail=4.0),
               dict(name='Mizzen', kind='lateen', t=0.15, h=8.0, r0=0.15, rake=0.08, yard=9.5)],
        guns=dict(swivels=3), steering='tiller', tiller=2.4, boat=True,
        crew=[('haul', 0.52, 0.6, None, 0), ('lookout', 0.93, 0.0, None, 0), ('carry', 0.35, 1.5, 0.7, None), ('coil', 0.2, -0.9, None, 180),
              ('repair', 0.6, 2.0, None, -90)],
        props=[('grating', 0.64, 0.0), ('barrel', 0.8, 1.7), ('barrel', 0.8, 1.1), ('crate', 0.7, -1.8), ('sacks', 0.68, 1.9), ('windlass', 0.86, 0.0)]),
    'barque': dict(  # the French barque of the Breton and Norman coasts: square fore and main, a lateen mizzen
        L=15.0, B=4.8, D=1.4, FB=1.5, bulwark=0.6, bow_rise=0.6, stern_rise=0.35, stern_w=0.56,
        aft=[(0.2, 1.0)], fore=[(0.9, 0.5)], band=(0.14, 0.22, 0.52), upper=(0.86, 0.82, 0.70), sail_cross='none',
        masts=[dict(name='SqFore', kind='square', t=0.8, h=7.5, r0=0.15, rake=0.08, course=5.0, drop=4.4),
               dict(name='SqMain', kind='square', t=0.52, h=10.0, r0=0.21, rake=0.04, course=7.4, drop=6.4),
               dict(name='Mizzen', kind='lateen', t=0.13, h=6.0, r0=0.12, rake=0.08, yard=6.6)],
        guns=dict(swivels=2), steering='tiller', tiller=2.0,
        crew=[('haul', 0.5, 0.45, None, 0), ('lookout', 0.93, 0.0, None, 0), ('coil', 0.33, -0.8, None, 180)],
        props=[('barrel', 0.7, 1.1), ('barrel', 0.7, 0.5), ('crate', 0.3, 1.0), ('sacks', 0.66, -0.9), ('coil', 0.88, -0.6)]),
    'pinasse': dict(  # the pinasse of Bayonne and Brittany: long, light and quick, two lateens and sweeps
        L=17.0, B=3.8, D=1.0, FB=1.1, bulwark=0.4, bow_rise=0.45, stern_rise=0.45, stern_w=0.4,
        aft=[(0.13, 0.5)], fore=[(0.9, 0.35)], oars=dict(n=7, t0=0.24, t1=0.8), band=(0.14, 0.22, 0.52), upper=(0.86, 0.82, 0.70),
        sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.56, h=9.5, r0=0.15, rake=0.1, yard=12.0),
               dict(name='Fore', kind='lateen', t=0.82, h=7.0, r0=0.12, rake=0.14, yard=8.5)],
        guns=dict(swivels=2), steering='tiller', tiller=2.0,
        crew=[('lookout', 0.94, 0.0, None, 0), ('haul', 0.58, 0.0, None, 0), ('idle', 0.06, 0.4, None, 180)],
        props=[('coil', 0.5, 0.0), ('barrel', 0.9, 0.5), ('barrel', 0.9, -0.5)]),
    'carraque': dict(  # the French grande nef (La Cordelière, La Charente): a towering four-masted carrack of war
        L=34.0, B=10.0, D=3.1, FB=2.8, bulwark=1.0, bow_rise=0.55, stern_rise=0.4, stern_w=0.64,
        aft=[(0.3, 2.3), (0.15, 2.2)], fore=[(0.82, 2.6)], overhang=2.8, band=(0.14, 0.22, 0.52), upper=(0.56, 0.40, 0.24),
        paint=(0.85, 0.72, 0.30), sail_cross='none',
        masts=[dict(name='SqFore', kind='square', t=0.8, h=16.0, r0=0.33, rake=0.07, course=11.5, drop=9.5, top=True, topmast=7.0, topsail=7.0),
               dict(name='SqMain', kind='square', t=0.5, h=22.0, r0=0.48, rake=0.03, course=16.0, drop=13.0, top=True, topmast=9.5, topsail=10.0),
               dict(name='Mizzen', kind='lateen', t=0.25, h=13.5, r0=0.25, rake=0.08, yard=16.0),
               dict(name='Bonaventure', kind='lateen', t=0.1, h=9.5, r0=0.18, rake=0.08, yard=11.0)],
        bowsprit=dict(len=11.0, ang=0.5, sprit=7.6), guns=dict(ports=6, lower=7, swivels=6), steering='whipstaff', boat=True,
        crew=[('haul', 0.47, 0.8, None, 0), ('haul', 0.76, 0.7, None, 0), ('lookout', 0.9, 0.0, None, 0), ('swab', 0.33, -2.7, 0.68, None),
              ('carry', 0.34, 2.8, 0.7, None), ('repair', 0.58, 3.7, None, -90), ('coil', 0.26, -1.5, None, 180), ('idle', 0.07, 1.3, None, 90),
              ('idle', 0.86, -2.0, None, 90), ('idle', 0.42, -3.7, None, 90), ('idle', 0.42, 3.7, None, -90)],
        props=[('grating', 0.62, 0.0), ('grating', 0.38, 0.0), ('capstan', 0.55, 0.0), ('barrel', 0.7, 3.3), ('barrel', 0.7, 2.6), ('crate', 0.66, -3.4),
               ('sacks', 0.68, -2.9), ('firebox', 0.72, 2.2), ('coil', 0.74, -1.6), ('binnacle', 0.27, 0.0)]),

    # ---- older designs still met with in 1502, and the North's own (Stage 1.25)
    'cog': dict(  # the cog of the Hanse and the North (13th-14th c., a few still trading): one square sail, straight stems
        L=22.0, B=7.2, D=2.2, FB=2.4, bulwark=0.9, bow_rise=0.95, stern_rise=0.85, stern_w=0.72,
        aft=[(0.2, 1.5)], fore=[(0.9, 1.3)], band=(0.55, 0.15, 0.12), upper=(0.56, 0.40, 0.25), sail_cross='stripes',
        masts=[dict(name='SqMain', kind='square', t=0.55, h=15.0, r0=0.32, rake=0.03, course=11.5, drop=10.0)],
        guns=dict(swivels=2), steering='tiller', tiller=2.6,
        crew=[('haul', 0.52, 0.6, None, 0), ('lookout', 0.93, 0.0, None, 0), ('carry', 0.36, 1.6, 0.7, None), ('coil', 0.22, -0.9, None, 180)],
        props=[('grating', 0.62, 0.0), ('barrel', 0.78, 1.8), ('barrel', 0.78, 1.2), ('crate', 0.7, -1.9), ('sacks', 0.68, 2.0), ('windlass', 0.84, 0.0)]),
    'hulk': dict(  # the hulk (holk) that replaced the cog in the 15th c.: a deep, round, banana-curved hull, main and mizzen
        L=26.0, B=8.0, D=2.4, FB=2.4, bulwark=0.9, bow_rise=0.85, stern_rise=0.75, stern_w=0.55,
        aft=[(0.26, 1.8)], fore=[(0.86, 1.5)], band=(0.30, 0.22, 0.15), upper=(0.54, 0.39, 0.24), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.55, h=17.0, r0=0.36, rake=0.03, course=13.0, drop=11.0, top=True, topmast=5.0, topsail=5.6),
               dict(name='Mizzen', kind='lateen', t=0.18, h=10.0, r0=0.2, rake=0.08, yard=12.0)],
        guns=dict(ports=2, swivels=2), steering='tiller', tiller=2.8, boat=True,
        crew=[('haul', 0.5, 0.7, None, 0), ('lookout', 0.92, 0.0, None, 0), ('carry', 0.36, 2.0, 0.7, None), ('repair', 0.62, 2.6, None, -90),
              ('coil', 0.24, -1.0, None, 180), ('idle', 0.45, -2.6, None, 90)],
        props=[('grating', 0.64, 0.0), ('barrel', 0.8, 2.2), ('barrel', 0.8, 1.6), ('crate', 0.7, -2.2), ('sacks', 0.68, 2.3), ('windlass', 0.86, 0.0)]),
    'buss': dict(  # the Dutch herring buss: a long, low fishing and cargo ship with three square-rigged masts
        L=18.0, B=5.2, D=1.8, FB=1.7, bulwark=0.6, bow_rise=0.6, stern_rise=0.35, stern_w=0.6,
        aft=[(0.18, 0.8)], fore=[], band=(0.18, 0.36, 0.26), upper=(0.62, 0.46, 0.28), sail_cross='none',
        masts=[dict(name='SqFore', kind='square', t=0.82, h=9.0, r0=0.17, rake=0.05, course=6.2, drop=5.4),
               dict(name='SqMain', kind='square', t=0.52, h=11.5, r0=0.22, rake=0.03, course=8.0, drop=7.0),
               dict(name='SqMizzen', kind='square', t=0.2, h=7.0, r0=0.14, rake=0.04, course=4.6, drop=4.0)],
        guns=dict(swivels=1), steering='tiller', tiller=2.2,
        crew=[('haul', 0.5, 0.5, None, 0), ('lookout', 0.94, 0.0, None, 0), ('carry', 0.36, 1.2, 0.72, None), ('coil', 0.3, -0.9, None, 180)],
        props=[('barrel', 0.68, 1.5), ('barrel', 0.68, 0.9), ('barrel', 0.62, -1.4), ('barrel', 0.4, 1.4), ('grating', 0.62, 0.0), ('coil', 0.88, -0.6)]),
    'knarr': dict(  # the Norse knarr (and its heirs on the Norwegian coast): an open, double-ended trader, one striped sail
        L=16.0, B=4.6, D=1.3, FB=1.2, bulwark=0.35, bow_rise=1.0, stern_rise=1.0, stern_w=0.22,
        aft=[], fore=[], band=(0.20, 0.18, 0.16), upper=(0.55, 0.40, 0.25), sail_cross='stripes',
        masts=[dict(name='SqMain', kind='square', t=0.5, h=10.5, r0=0.2, rake=0.02, course=8.4, drop=7.2)],
        guns=dict(), steering='tiller', tiller=1.8,
        crew=[('haul', 0.5, 0.4, None, 0), ('lookout', 0.9, 0.0, None, 0), ('coil', 0.3, -0.6, None, 180)],
        props=[('barrel', 0.68, 0.9), ('barrel', 0.68, 0.3), ('sacks', 0.36, 0.8), ('crate', 0.34, -0.8), ('coil', 0.82, -0.4)]),
    'birlinn': dict(  # the birlinn of the Isles: a West Highland galley, clinker-built, a square sail and oars
        L=16.0, B=3.6, D=0.9, FB=0.95, bulwark=0.35, bow_rise=0.95, stern_rise=0.9, stern_w=0.22,
        aft=[], fore=[], oars=dict(n=9, t0=0.2, t1=0.82), band=(0.22, 0.20, 0.18), upper=(0.55, 0.40, 0.25), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.55, h=9.0, r0=0.16, rake=0.02, course=6.6, drop=5.6)],
        guns=dict(swivels=1), steering='tiller', tiller=1.7,
        crew=[('lookout', 0.92, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0)],
        props=[('coil', 0.48, 0.0), ('barrel', 0.9, 0.4)]),
    'fragata': dict(  # the Mediterranean fragata: a small, fast open boat with oars and one lateen, for dispatches
        L=12.0, B=2.8, D=0.8, FB=0.9, bulwark=0.3, bow_rise=0.35, stern_rise=0.5, stern_w=0.35, bow_p=1.6, galley=True,
        aft=[(0.12, 0.35)], fore=[], oars=dict(n=6, t0=0.25, t1=0.78), band=(0.62, 0.50, 0.14), upper=(0.86, 0.80, 0.68),
        sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.62, h=6.8, r0=0.11, rake=0.1, yard=8.5)],
        guns=dict(), steering='tiller', tiller=1.5,
        crew=[('lookout', 0.92, 0.0, None, 0), ('haul', 0.58, 0.0, None, 0)],
        props=[('coil', 0.5, 0.0), ('barrel', 0.88, 0.3)]),
    'galiot': dict(  # the galiot (galeota) of the Barbary coast: a light galley, bigger than a fusta, with a fore lateen
        L=28.0, B=4.2, D=1.1, FB=1.05, bulwark=0.35, bow_rise=0.35, stern_rise=0.75, stern_w=0.32, bow_p=1.6, galley=True,
        aft=[(0.12, 0.45)], fore=[(0.86, 0.35)], ram=3.0, oars=dict(n=13, t0=0.17, t1=0.83), band=(0.10, 0.40, 0.28), upper=(0.86, 0.80, 0.68),
        sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.6, h=12.5, r0=0.18, rake=0.1, yard=17.0),
               dict(name='Fore', kind='lateen', t=0.82, h=8.0, r0=0.13, rake=0.15, yard=10.0)],
        guns=dict(bow=3, swivels=4), steering='tiller', tiller=2.3, awning=True,
        crew=[('lookout', 0.87, 0.0, None, 0), ('haul', 0.58, 0.0, None, 0), ('haul', 0.8, 0.0, None, 0), ('idle', 0.06, 0.5, None, 180),
              ('carry', 0.24, 0.0, 0.8, None)],
        props=[('coil', 0.52, 0.0), ('barrel', 0.15, 0.6), ('barrel', 0.15, -0.6)]),
    # ---- Stage 1.33: the Mediterranean's own ships (prototypes)
    'galeaGrossa': dict(  # the Venetian great galley (galea grossa / da mercato): the state convoys' (mude) cargo galley, three lateens
        L=44.0, B=7.0, D=1.7, FB=1.55, bulwark=0.4, bow_rise=0.5, stern_rise=1.1, stern_w=0.4, bow_p=1.5, galley=True,
        aft=[(0.13, 0.8)], fore=[(0.87, 0.6)], ram=3.0, oars=dict(n=16, t0=0.18, t1=0.84), band=(0.55, 0.10, 0.10), upper=(0.86, 0.80, 0.68),
        sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.56, h=18.0, r0=0.27, rake=0.1, yard=26.0),
               dict(name='Fore', kind='lateen', t=0.81, h=12.0, r0=0.18, rake=0.15, yard=15.0),
               dict(name='Mizzen', kind='lateen', t=0.22, h=10.0, r0=0.16, rake=0.08, yard=11.0)],
        guns=dict(bow=3, swivels=6), steering='tiller', tiller=2.8, awning=True,
        crew=[('lookout', 0.88, 0.0, None, 0), ('haul', 0.54, 0.0, None, 0), ('haul', 0.78, 0.0, None, 0), ('haul', 0.25, 0.0, None, 0),
              ('idle', 0.05, 0.6, None, 180), ('carry', 0.3, 0.0, 0.8, None)],
        props=[('crate', 0.45, 0.0), ('sacks', 0.62, 0.0), ('barrel', 0.68, 0.0), ('coil', 0.72, 0.0), ('barrel', 0.14, 1.0), ('barrel', 0.14, -1.0)]),
    'bastarda': dict(  # the bastarda (Ottoman bastarda / baştarda): a big, broad flagship galley, gilded, with lanterns on the poop
        L=46.0, B=6.6, D=1.5, FB=1.3, bulwark=0.4, bow_rise=0.5, stern_rise=1.3, stern_w=0.38, bow_p=1.5, galley=True,
        aft=[(0.13, 0.7)], fore=[(0.86, 0.55)], ram=5.5, oars=dict(n=16, t0=0.17, t1=0.84), band=(0.50, 0.08, 0.10), upper=(0.86, 0.80, 0.68),
        paint=(0.82, 0.66, 0.26), sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.58, h=19.0, r0=0.28, rake=0.1, yard=28.0),
               dict(name='Fore', kind='lateen', t=0.82, h=12.0, r0=0.19, rake=0.15, yard=16.0)],
        guns=dict(bow=5, swivels=8), steering='tiller', tiller=2.8, awning=True,
        crew=[('lookout', 0.88, 0.0, None, 0), ('haul', 0.55, 0.0, None, 0), ('haul', 0.79, 0.0, None, 0),
              ('idle', 0.05, 0.7, None, 180), ('idle', 0.05, -0.7, None, 180), ('carry', 0.22, 0.0, 0.84, None)],
        props=[('coil', 0.5, 0.0), ('coil', 0.76, 0.0), ('barrel', 0.14, 1.0), ('barrel', 0.14, -1.0)]),
    'tarida': dict(  # the tarida: a broad, slow oared transport for horses, troops and bulk cargo, following the war fleets
        L=34.0, B=6.6, D=1.6, FB=1.5, bulwark=0.5, bow_rise=0.45, stern_rise=0.8, stern_w=0.5, bow_p=1.7, galley=True,
        aft=[(0.12, 0.6)], fore=[(0.88, 0.45)], oars=dict(n=12, t0=0.2, t1=0.82), band=(0.30, 0.22, 0.15), upper=(0.62, 0.46, 0.30),
        sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.57, h=15.0, r0=0.25, rake=0.1, yard=21.0),
               dict(name='Fore', kind='lateen', t=0.82, h=10.0, r0=0.17, rake=0.15, yard=12.5)],
        guns=dict(swivels=4), steering='tiller', tiller=2.6,
        crew=[('lookout', 0.9, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0), ('idle', 0.06, 0.6, None, 180), ('carry', 0.3, 0.0, 0.76, None)],
        props=[('sacks', 0.4, 0.0), ('crate', 0.48, 0.0), ('sacks', 0.66, 0.0), ('barrel', 0.72, 0.0), ('coil', 0.78, 0.0)]),
    'naveLatina': dict(  # the nave latina: the Mediterranean's lateen-rigged sailing merchantman, two or three great lateens
        L=24.0, B=6.8, D=2.0, FB=2.0, bulwark=0.6, bow_rise=0.7, stern_rise=0.4, stern_w=0.58,
        aft=[(0.24, 1.4)], fore=[(0.88, 0.7)], band=(0.18, 0.30, 0.48), upper=(0.60, 0.44, 0.27), sail_cross='none',
        masts=[dict(name='Fore', kind='lateen', t=0.78, h=15.0, r0=0.27, rake=0.14, yard=19.0),
               dict(name='Main', kind='lateen', t=0.47, h=13.0, r0=0.24, rake=0.1, yard=16.0),
               dict(name='Mizzen', kind='lateen', t=0.17, h=8.5, r0=0.15, rake=0.08, yard=9.5)],
        guns=dict(swivels=4), steering='tiller', tiller=2.5, boat=True,
        crew=[('haul', 0.6, 0.5, None, 0), ('haul', 0.74, 0.5, None, 0), ('lookout', 0.94, 0.0, None, 0), ('carry', 0.33, 1.6, 0.7, None),
              ('coil', 0.18, -0.8, None, 180), ('repair', 0.62, 2.1, None, -90)],
        props=[('grating', 0.64, 0.0), ('barrel', 0.82, 1.8), ('barrel', 0.82, 1.2), ('crate', 0.7, -1.9), ('sacks', 0.68, 1.9), ('windlass', 0.86, 0.0)]),
    'marciliana': dict(  # the Adriatic marciliana: a broad, flat-floored, high-sterned merchantman, square fore and main, lateen mizzen
        L=22.0, B=7.6, D=1.5, FB=1.9, bulwark=0.65, bow_rise=0.45, stern_rise=0.55, stern_w=0.7,
        aft=[(0.25, 1.7)], fore=[(0.9, 0.45)], band=(0.42, 0.14, 0.10), upper=(0.58, 0.42, 0.26), sail_cross='none',
        masts=[dict(name='SqFore', kind='square', t=0.8, h=10.0, r0=0.22, rake=0.06, course=7.0, drop=6.0),
               dict(name='SqMain', kind='square', t=0.52, h=15.0, r0=0.33, rake=0.03, course=11.5, drop=9.5, top=True, topmast=4.0, topsail=4.6),
               dict(name='Mizzen', kind='lateen', t=0.16, h=8.0, r0=0.15, rake=0.08, yard=9.0)],
        guns=dict(swivels=2), steering='tiller', tiller=2.6, boat=True,
        crew=[('haul', 0.5, 0.6, None, 0), ('lookout', 0.93, 0.0, None, 0), ('carry', 0.36, 1.8, 0.7, None), ('coil', 0.2, -0.9, None, 180),
              ('repair', 0.62, 2.4, None, -90)],
        props=[('grating', 0.64, 0.0), ('barrel', 0.8, 2.0), ('barrel', 0.8, 1.4), ('crate', 0.7, -2.1), ('sacks', 0.66, 2.2), ('sacks', 0.42, -2.2), ('windlass', 0.86, 0.0)]),
    'caramoussal': dict(  # the Ottoman caramoussal (karamürsel): a small merchantman with a towering poop, low bow, tall main topsail
        L=20.0, B=6.2, D=1.9, FB=1.8, bulwark=0.6, bow_rise=0.4, stern_rise=0.6, stern_w=0.6,
        aft=[(0.3, 1.5), (0.14, 1.3)], fore=[], band=(0.12, 0.36, 0.26), upper=(0.62, 0.46, 0.28), paint=(0.70, 0.16, 0.12), sail_cross='none',
        masts=[dict(name='SqFore', kind='square', t=0.82, h=8.5, r0=0.18, rake=0.1, course=5.6, drop=4.8),
               dict(name='SqMain', kind='square', t=0.53, h=13.5, r0=0.29, rake=0.03, course=9.4, drop=7.6, top=True, topmast=6.0, topsail=6.4),
               dict(name='Mizzen', kind='lateen', t=0.2, h=7.0, r0=0.14, rake=0.08, yard=7.5)],
        guns=dict(swivels=4), steering='tiller', tiller=2.3, boat=True,
        crew=[('haul', 0.5, 0.5, None, 0), ('lookout', 0.94, 0.0, None, 0), ('carry', 0.38, 1.4, 0.74, None), ('coil', 0.22, -0.8, None, 180)],
        props=[('grating', 0.64, 0.0), ('barrel', 0.8, 1.5), ('barrel', 0.8, 0.9), ('crate', 0.7, -1.6), ('sacks', 0.66, 1.7)]),
    'feluca': dict(  # the felucca (feluca): a light, decked coaster of Italy and the Levant, two lateens and a few oars a side
        L=15.0, B=3.6, D=0.9, FB=1.0, bulwark=0.3, bow_rise=0.45, stern_rise=0.5, stern_w=0.38, bow_p=1.6, galley=True,
        aft=[(0.12, 0.35)], fore=[], oars=dict(n=7, t0=0.24, t1=0.74), band=(0.16, 0.34, 0.52), upper=(0.86, 0.80, 0.68),
        sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.58, h=8.4, r0=0.13, rake=0.12, yard=10.5),
               dict(name='Fore', kind='lateen', t=0.86, h=5.6, r0=0.1, rake=0.18, yard=6.4)],
        guns=dict(swivels=1), steering='tiller', tiller=1.7,
        crew=[('lookout', 0.92, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0), ('idle', 0.06, 0.3, None, 180)],
        props=[('coil', 0.5, 0.0), ('barrel', 0.8, 0.4), ('crate', 0.78, -0.4)]),
    'djerm': dict(  # the djerm (germa) of the Nile and Alexandria: a broad, shallow cargo boat under two very tall lateens
        L=18.0, B=5.6, D=0.8, FB=1.15, bulwark=0.4, bow_rise=0.7, stern_rise=0.5, stern_w=0.5, bow_p=1.7,
        aft=[(0.15, 0.6)], fore=[], band=(0.48, 0.36, 0.18), upper=(0.62, 0.48, 0.32), sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.62, h=13.0, r0=0.22, rake=0.12, yard=17.0),
               dict(name='Mizzen', kind='lateen', t=0.27, h=9.0, r0=0.16, rake=0.08, yard=10.0)],
        guns=dict(), steering='tiller', tiller=2.2,
        crew=[('haul', 0.58, 0.5, None, 0), ('lookout', 0.92, 0.0, None, 0), ('carry', 0.4, 1.2, 0.8, None), ('coil', 0.1, -0.5, None, 180)],
        props=[('sacks', 0.42, 0.9), ('sacks', 0.42, -0.9), ('sacks', 0.5, 0.0), ('crate', 0.76, 0.8), ('sacks', 0.76, -0.8), ('barrel', 0.84, 0.0)]),
    'caique': dict(  # the caique (kayık) of Constantinople and the Aegean: a sharp, light boat, a few oars and one small lateen
        L=10.0, B=2.4, D=0.6, FB=0.8, bulwark=0.25, bow_rise=0.5, stern_rise=0.45, stern_w=0.3, bow_p=1.7, galley=True,
        aft=[], fore=[], oars=dict(n=5, t0=0.25, t1=0.72), band=(0.20, 0.42, 0.38), upper=(0.88, 0.82, 0.70),
        sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.66, h=5.6, r0=0.09, rake=0.12, yard=6.6)],
        guns=dict(), steering='tiller', tiller=1.3,
        crew=[('lookout', 0.9, 0.0, None, 0), ('haul', 0.6, 0.0, None, 0)],
        props=[('coil', 0.45, 0.0), ('barrel', 0.85, 0.0)]),
    # ---- Stage 1.34: the dhows of the Swahili coast, Arabia and the Red Sea (prototypes)
    'sambuk': dict(  # the sambuk: the Arab trading dhow of the Red Sea and the Gulf, a raised poop and two great lateens
        L=19.0, B=5.4, D=1.7, FB=1.6, bulwark=0.5, bow_rise=0.9, stern_rise=0.6, stern_w=0.55, bow_p=1.4,
        aft=[(0.2, 1.1)], fore=[], band=(0.86, 0.80, 0.68), upper=(0.62, 0.46, 0.30), sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.6, h=14.0, r0=0.24, rake=0.18, yard=18.0),
               dict(name='Mizzen', kind='lateen', t=0.24, h=8.0, r0=0.14, rake=0.1, yard=9.0)],
        guns=dict(swivels=1), steering='tiller', tiller=2.2,
        crew=[('haul', 0.58, 0.5, None, 0), ('lookout', 0.92, 0.0, None, 0), ('carry', 0.4, 1.2, 0.78, None), ('coil', 0.12, -0.5, None, 180)],
        props=[('sacks', 0.42, 1.0), ('sacks', 0.42, -1.0), ('crate', 0.74, 0.9), ('barrel', 0.76, -0.9), ('coil', 0.84, 0.0)]),
    'mtepe': dict(  # the mtepe: the Swahili coast's sewn boat, double-ended with a tall decorated stem, one square mat sail
        L=14.0, B=4.2, D=1.1, FB=1.2, bulwark=0.35, bow_rise=1.0, stern_rise=0.7, stern_w=0.35, bow_p=1.6,
        aft=[(0.14, 0.5)], fore=[], band=(0.20, 0.16, 0.12), upper=(0.58, 0.44, 0.30), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.56, h=9.5, r0=0.2, rake=0.04, course=7.4, drop=6.6)],
        guns=dict(), steering='tiller', tiller=1.9,
        crew=[('haul', 0.52, 0.45, None, 0), ('lookout', 0.92, 0.0, None, 0), ('coil', 0.12, -0.4, None, 180)],
        props=[('sacks', 0.36, 0.7), ('sacks', 0.36, -0.7), ('sacks', 0.72, 0.6), ('crate', 0.74, -0.6)]),
    # ---- Stage 1.36: the Indian Ocean (prototypes)
    'parao': dict(  # the parao of Malabar: the Zamorin's light oared war boat, low and fast, one lateen and a crowd of fighting men
        L=18.0, B=3.4, D=0.8, FB=0.95, bulwark=0.3, bow_rise=0.55, stern_rise=0.6, stern_w=0.32, bow_p=1.6, galley=True,
        aft=[(0.12, 0.35)], fore=[], oars=dict(n=9, t0=0.2, t1=0.8), band=(0.55, 0.30, 0.10), upper=(0.70, 0.52, 0.32),
        sail_cross='none',
        masts=[dict(name='Main', kind='lateen', t=0.6, h=9.0, r0=0.14, rake=0.12, yard=11.5)],
        guns=dict(swivels=2), steering='tiller', tiller=1.8,
        crew=[('lookout', 0.9, 0.0, None, 0), ('haul', 0.58, 0.0, None, 0), ('idle', 0.06, 0.3, None, 180)],
        props=[('coil', 0.5, 0.0), ('barrel', 0.86, 0.3), ('crate', 0.84, -0.3)]),
    'dhoni': dict(  # the dhoni of the Maldives and Ceylon: a light, sweet-lined boat with a tall curved prow and one square sail
        L=12.5, B=3.4, D=0.8, FB=1.0, bulwark=0.3, bow_rise=1.3, stern_rise=0.5, stern_w=0.4, bow_p=1.5,
        aft=[(0.14, 0.4)], fore=[], band=(0.85, 0.82, 0.74), upper=(0.62, 0.48, 0.32), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.58, h=8.0, r0=0.16, rake=0.04, course=6.0, drop=5.6)],
        guns=dict(), steering='tiller', tiller=1.7,
        crew=[('haul', 0.52, 0.4, None, 0), ('lookout', 0.9, 0.0, None, 0)],
        props=[('sacks', 0.36, 0.6), ('sacks', 0.36, -0.6), ('coil', 0.72, 0.0)]),
    # ---- Stage 1.37: Malacca (prototype)
    'lancaran': dict(  # the lancaran: the Malay oared warship of the strait, two masts with canted tanja sails (drawn as
                       # raked square sails for now), a fighting deck and two quarter rudders (here one tiller)
        L=20.0, B=4.0, D=0.9, FB=1.05, bulwark=0.35, bow_rise=0.75, stern_rise=0.7, stern_w=0.4, bow_p=1.5, galley=True,
        aft=[(0.13, 0.45)], fore=[(0.9, 0.35)], oars=dict(n=10, t0=0.2, t1=0.8), band=(0.30, 0.18, 0.10), upper=(0.72, 0.30, 0.16),
        sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.54, h=10.5, r0=0.17, rake=0.14, course=6.4, drop=6.4),
               dict(name='SqFore', kind='square', t=0.84, h=7.5, r0=0.13, rake=0.2, course=4.6, drop=4.6)],
        guns=dict(swivels=2), steering='tiller', tiller=1.9,
        crew=[('lookout', 0.92, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0), ('idle', 0.08, 0.3, None, 180)],
        props=[('coil', 0.5, 0.0), ('barrel', 0.7, 0.3), ('crate', 0.7, -0.3)]),
    # ---- Stage 1.41: South-East Asia (prototype)
    # ---- Stage 1.43: the Spice Islands and the Philippines (prototypes)
    'korakora': dict(  # the kora-kora: the Moluccan war canoe -- long and narrow, high upswept ends, double outriggers
                       # carrying galleries of paddlers, a fighting deck for the warriors, one tripod-mast tanja sail
        L=22.0, B=2.6, D=0.8, FB=0.9, bulwark=0.25, bow_rise=1.6, stern_rise=1.5, stern_w=0.3, bow_p=1.4, galley=True,
        aft=[], fore=[], oars=dict(n=10, t0=0.24, t1=0.76), band=(0.62, 0.12, 0.08), upper=(0.86, 0.78, 0.60),
        sail_cross='none', outrigger=dict(off=3.6, n=3, gallery=True),
        masts=[dict(name='SqMain', kind='square', t=0.55, h=8.0, r0=0.12, rake=0.12, course=5.4, drop=5.0)],
        guns=dict(swivels=2), steering='tiller', tiller=1.6,
        crew=[('lookout', 0.92, 0.0, None, 0), ('haul', 0.55, 0.0, None, 0), ('idle', 0.1, 0.2, None, 180)],
        props=[('coil', 0.5, 0.0), ('barrel', 0.7, 0.25), ('crate', 0.3, -0.25)]),
    'karakoa': dict(  # the karakoa: the Visayan raiding ship -- a crescent hull, outrigger galleries for the paddlers,
                      # a raised fighting platform amidships, two tanja sails
        L=24.0, B=3.0, D=0.9, FB=1.0, bulwark=0.3, bow_rise=2.0, stern_rise=1.9, stern_w=0.32, bow_p=1.4, galley=True,
        aft=[(0.14, 0.45)], fore=[], oars=dict(n=11, t0=0.22, t1=0.78), band=(0.18, 0.14, 0.10), upper=(0.72, 0.56, 0.36),
        sail_cross='none', outrigger=dict(off=3.2, n=4, gallery=True),
        masts=[dict(name='SqMain', kind='square', t=0.5, h=8.6, r0=0.13, rake=0.1, course=5.6, drop=5.4),
               dict(name='SqFore', kind='square', t=0.74, h=6.6, r0=0.1, rake=0.16, course=4.0, drop=3.8)],
        guns=dict(swivels=2), steering='tiller', tiller=1.6,
        crew=[('lookout', 0.93, 0.0, None, 0), ('haul', 0.5, 0.0, None, 0), ('idle', 0.1, 0.2, None, 180)],
        props=[('coil', 0.6, 0.0), ('crate', 0.35, 0.3), ('barrel', 0.35, -0.3)]),
    'balangay': dict(  # the balangay: the plank-built trading boat of the Philippines and Sulu -- edge-joined planks on
                       # a keel, high ends, a tanja sail; no outriggers
        L=16.0, B=4.2, D=1.3, FB=1.3, bulwark=0.35, bow_rise=1.0, stern_rise=1.0, stern_w=0.4, bow_p=1.3, tmax=0.5,
        aft=[], fore=[], band=(0.30, 0.22, 0.14), upper=(0.70, 0.55, 0.36), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.52, h=10.0, r0=0.16, rake=0.12, course=6.8, drop=6.6)],
        guns=dict(swivels=0), steering='tiller', tiller=1.8,
        crew=[('haul', 0.52, 0.6, None, 0), ('lookout', 0.9, 0.0, None, 0), ('coil', 0.15, 0.3, None, 180)],
        props=[('sacks', 0.36, 0.8), ('sacks', 0.36, -0.8), ('crate', 0.66, 0.7), ('barrel', 0.66, -0.7)]),
    'jong': dict(  # the jong: the great trading junk of Java, Pegu and the Malay ports -- a deep, many-planked hull with no
                   # frames to speak of, two quarter rudders and three or four masts of canted tanja sails (drawn as raked
                   # square sails for now); the Portuguese found them bigger than their naus and all but unarmed
        L=32.0, B=9.0, D=2.6, FB=2.9, bulwark=0.6, bow_rise=1.3, stern_rise=1.5, stern_w=0.62, bow_p=1.2,
        aft=[(0.16, 1.4)], fore=[(0.9, 0.8)], band=(0.36, 0.24, 0.14), upper=(0.58, 0.42, 0.26), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.52, h=19.0, r0=0.34, rake=0.12, course=13.0, drop=11.0),
               dict(name='SqFore', kind='square', t=0.76, h=14.0, r0=0.26, rake=0.18, course=9.4, drop=8.2),
               dict(name='SqMizzen', kind='square', t=0.26, h=11.0, r0=0.2, rake=0.08, course=7.0, drop=6.2)],
        guns=dict(swivels=2), steering='tiller', tiller=2.6,
        crew=[('haul', 0.52, 1.0, None, 0), ('lookout', 0.92, 0.0, None, 0), ('carry', 0.4, -1.4, 0.7, None),
              ('coil', 0.14, 0.5, None, 180), ('idle', 0.66, -1.2, None, 90)],
        props=[('sacks', 0.4, 1.6), ('sacks', 0.4, -1.6), ('crate', 0.64, 1.4), ('barrel', 0.64, -1.4), ('coil', 0.82, 0.0),
               ('crate', 0.3, 0.0)]),
    # ---- Stage 1.42: the mainland of South-East Asia (prototypes)
    'wangkang': dict(  # the wangkang: the Chinese-style trading junk of Siam, Dai Viet and the Gulf -- a flat transom stern,
                       # a high poop, a single deep rudder, and battened lug sails (Stage 1.46: the junk rig proper)
        L=24.0, B=7.0, D=1.9, FB=2.2, bulwark=0.5, bow_rise=0.8, stern_rise=1.4, stern_w=0.82, bow_p=0.9, tmax=0.55, bow_w=0.3,
        aft=[(0.18, 1.2)], fore=[(0.92, 0.4)], band=(0.55, 0.16, 0.10), upper=(0.40, 0.30, 0.22), sail_cross='none', eyes=True,
        junk_color=(0.66, 0.46, 0.30),
        masts=[dict(name='JMain', kind='junk', t=0.5, h=15.0, r0=0.26, rake=0.0, w=10.0, drop=10.5, lead=0.22, battens=7),
               dict(name='JFore', kind='junk', t=0.82, h=10.5, r0=0.18, rake=0.14, w=6.5, drop=7.0, lead=0.28, battens=5)],
        guns=dict(swivels=1), steering='tiller', tiller=2.2,
        crew=[('haul', 0.5, 0.8, None, 0), ('lookout', 0.9, 0.0, None, 0), ('coil', 0.15, 0.4, None, 180)],
        props=[('sacks', 0.38, 1.2), ('sacks', 0.38, -1.2), ('crate', 0.64, 1.0), ('barrel', 0.64, -1.0)]),
    'ghe': dict(  # the ghe: the Vietnamese and Cham oared war boat -- long, low and fast, a crowd of rowers and soldiers,
                  # one mat sail
        L=20.0, B=3.6, D=0.8, FB=0.95, bulwark=0.3, bow_rise=0.7, stern_rise=0.8, stern_w=0.35, bow_p=1.5, galley=True,
        aft=[(0.12, 0.4)], fore=[], oars=dict(n=12, t0=0.18, t1=0.82), band=(0.12, 0.12, 0.12), upper=(0.62, 0.20, 0.12),
        sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.56, h=8.5, r0=0.14, rake=0.1, course=5.6, drop=5.4)],
        guns=dict(swivels=2), steering='tiller', tiller=1.8,
        crew=[('lookout', 0.92, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0), ('idle', 0.08, 0.3, None, 180)],
        props=[('coil', 0.5, 0.0), ('barrel', 0.7, 0.3), ('crate', 0.7, -0.3)]),
    # ---- Stage 1.46: East Asia
    'fuchuan': dict(  # the fuchuan (Fujian ship): the Ming navy's sea-going war junk -- a deep V hull, transom bow and
                      # towering stern castle, eyes on the bow, three battened sails on unstayed masts, the foremast raked
        L=30.0, B=8.6, D=2.4, FB=3.0, bulwark=0.8, bow_rise=1.6, stern_rise=2.2, stern_w=0.85, bow_w=0.42, bow_p=1.2, tmax=0.5,
        aft=[(0.22, 1.8), (0.1, 1.3)], fore=[(0.86, 1.0)], band=(0.60, 0.14, 0.09), upper=(0.42, 0.30, 0.20), eyes=True,
        sail_cross='none', junk_color=(0.60, 0.38, 0.24),
        masts=[dict(name='JMain', kind='junk', t=0.5, h=20.0, r0=0.42, rake=0.0, w=12.0, drop=14.0, lead=0.22, battens=8),
               dict(name='JFore', kind='junk', t=0.8, h=14.0, r0=0.3, rake=0.14, w=8.0, drop=10.0, lead=0.28, battens=6),
               dict(name='JMizzen', kind='junk', t=0.1, h=9.0, r0=0.2, rake=-0.04, w=5.0, drop=6.0, lead=0.3, battens=4)],
        guns=dict(swivels=4), steering='tiller', tiller=3.0,
        crew=[('haul', 0.5, 1.2, None, 0), ('lookout', 0.86, 0.0, None, 0), ('idle', 0.62, -1.4, None, 90), ('coil', 0.3, 0.6, None, 180)],
        props=[('barrel', 0.6, 1.8), ('barrel', 0.6, -1.8), ('crate', 0.4, 1.6), ('coil', 0.7, 0.0)]),
    'shachuan': dict(  # the shachuan (sand ship): the flat-bottomed trading junk of the Yangtze and the northern coasts --
                       # broad, shallow, square at both ends, built to sit on the mud flats at low water
        L=28.0, B=7.6, D=1.2, FB=2.2, bulwark=0.6, bow_rise=0.6, stern_rise=1.4, stern_w=0.88, bow_w=0.5, bow_p=1.0, tmax=0.5,
        aft=[(0.16, 1.6)], fore=[], band=(0.22, 0.24, 0.20), upper=(0.50, 0.38, 0.24), eyes=True, sail_cross='none',
        junk_color=(0.56, 0.42, 0.28),
        masts=[dict(name='JMain', kind='junk', t=0.52, h=17.0, r0=0.36, rake=0.0, w=10.0, drop=12.0, lead=0.22, battens=7),
               dict(name='JFore', kind='junk', t=0.8, h=13.0, r0=0.26, rake=0.08, w=7.0, drop=9.0, lead=0.28, battens=6),
               dict(name='JMizzen', kind='junk', t=0.1, h=8.0, r0=0.18, rake=-0.04, w=4.5, drop=5.0, lead=0.3, battens=4)],
        guns=dict(swivels=1), steering='tiller', tiller=2.8,
        crew=[('haul', 0.52, 1.0, None, 0), ('lookout', 0.88, 0.0, None, 0), ('carry', 0.4, -1.4, 0.7, None), ('coil', 0.3, 0.5, None, 180)],
        props=[('sacks', 0.42, 1.8), ('sacks', 0.42, -1.8), ('crate', 0.64, 1.6), ('sacks', 0.64, -1.6), ('barrel', 0.3, 1.2)]),
    'kenminsen': dict(  # the kenminsen: the great Japanese ships that carried the tally trade to Ming -- a broad wasen hull,
                        # a deckhouse (yagura) aft, one great sail of straw matting and a small fore sail
        L=26.0, B=7.2, D=1.6, FB=2.3, bulwark=0.7, bow_rise=1.6, stern_rise=1.0, stern_w=0.75, bow_p=1.3, tmax=0.48,
        aft=[(0.2, 1.6)], fore=[], band=(0.25, 0.18, 0.12), upper=(0.56, 0.43, 0.29), sail_cross='none', sail_cloth='mat',
        masts=[dict(name='SqMain', kind='square', t=0.5, h=15.0, r0=0.34, rake=0.0, course=10.0, drop=11.0),
               dict(name='SqFore', kind='square', t=0.86, h=8.0, r0=0.16, rake=0.3, course=4.0, drop=4.0)],
        guns=dict(swivels=1), steering='tiller', tiller=2.6,
        crew=[('haul', 0.52, 1.0, None, 0), ('lookout', 0.9, 0.0, None, 0), ('carry', 0.4, -1.3, 0.7, None), ('coil', 0.25, 0.5, None, 180)],
        props=[('crate', 0.4, 1.6), ('crate', 0.4, -1.6), ('barrel', 0.64, 1.5), ('sacks', 0.64, -1.5)]),
    'sekibune': dict(  # the sekibune: the Japanese sea-lords' fighting ship -- long and narrow, rowed by many oars, its rail
                       # walled with plank shields (tate-ita), one mat sail
        L=22.0, B=4.6, D=1.0, FB=1.3, bulwark=0.35, bow_rise=1.3, stern_rise=0.9, stern_w=0.55, bow_p=1.4, galley=True,
        aft=[(0.15, 0.8)], fore=[], oars=dict(n=14, t0=0.18, t1=0.82), band=(0.20, 0.15, 0.10), upper=(0.52, 0.40, 0.27),
        sail_cross='none', sail_cloth='mat', shields=(0.12, 0.88),
        masts=[dict(name='SqMain', kind='square', t=0.55, h=10.0, r0=0.2, rake=0.0, course=6.5, drop=6.2)],
        guns=dict(swivels=1), steering='tiller', tiller=2.0,
        crew=[('lookout', 0.92, 0.0, None, 0), ('haul', 0.55, 0.0, None, 0), ('idle', 0.08, 0.3, None, 180)],
        props=[('coil', 0.5, 0.0), ('crate', 0.7, 0.3), ('barrel', 0.7, -0.3)]),
    'kobaya': dict(  # the kobaya: the small, fast Japanese war boat -- a handful of oars a side, shields along the rail
        L=14.0, B=3.0, D=0.8, FB=1.0, bulwark=0.3, bow_rise=1.0, stern_rise=0.6, stern_w=0.5, bow_p=1.4, galley=True,
        aft=[], fore=[], oars=dict(n=8, t0=0.2, t1=0.8), band=(0.20, 0.15, 0.10), upper=(0.55, 0.42, 0.28),
        sail_cross='none', sail_cloth='mat', shields=(0.15, 0.85),
        masts=[dict(name='SqMain', kind='square', t=0.5, h=7.0, r0=0.13, rake=0.0, course=4.5, drop=4.4)],
        guns=dict(swivels=0), steering='tiller', tiller=1.5,
        crew=[('lookout', 0.9, 0.0, None, 0), ('haul', 0.5, 0.0, None, 0)],
        props=[('coil', 0.5, 0.0), ('crate', 0.72, 0.0)]),
    'maengseon': dict(  # the maengseon: the early Joseon navy's warship -- a flat-bottomed, square-ended Korean hull, rowed
                        # and sailed, two battened sails of cotton
        L=20.0, B=6.0, D=1.2, FB=1.8, bulwark=0.6, bow_rise=0.8, stern_rise=1.0, stern_w=0.8, bow_w=0.55, bow_p=1.0, tmax=0.5,
        aft=[(0.15, 0.8)], fore=[], oars=dict(n=8, t0=0.25, t1=0.75), band=(0.30, 0.22, 0.14), upper=(0.58, 0.46, 0.32),
        sail_cross='none', junk_color=(0.82, 0.75, 0.62),
        masts=[dict(name='JMain', kind='junk', t=0.55, h=13.0, r0=0.26, rake=0.0, w=8.0, drop=9.0, lead=0.22, battens=6),
               dict(name='JFore', kind='junk', t=0.84, h=9.0, r0=0.18, rake=0.06, w=5.0, drop=6.0, lead=0.28, battens=5)],
        guns=dict(swivels=2), steering='tiller', tiller=2.2,
        crew=[('lookout', 0.92, 0.0, None, 0), ('haul', 0.55, 0.8, None, 0), ('idle', 0.1, 0.3, None, 180)],
        props=[('coil', 0.5, 0.0), ('barrel', 0.68, 0.9), ('crate', 0.68, -0.9)]),
    'jounseon': dict(  # the joun-seon: the Joseon grain transport that carried the provinces' tax rice to the capital --
                       # the same square-ended hull, broader, two cotton battened sails
        L=22.0, B=7.0, D=1.3, FB=2.0, bulwark=0.6, bow_rise=0.7, stern_rise=0.9, stern_w=0.82, bow_w=0.55, bow_p=1.0, tmax=0.5,
        aft=[(0.14, 1.0)], fore=[], band=(0.30, 0.22, 0.14), upper=(0.58, 0.46, 0.32), sail_cross='none',
        junk_color=(0.80, 0.72, 0.58),
        masts=[dict(name='JMain', kind='junk', t=0.52, h=15.0, r0=0.3, rake=0.0, w=9.0, drop=10.0, lead=0.22, battens=7),
               dict(name='JFore', kind='junk', t=0.8, h=10.0, r0=0.2, rake=0.06, w=5.5, drop=7.0, lead=0.28, battens=5)],
        guns=dict(swivels=0), steering='tiller', tiller=2.4,
        crew=[('haul', 0.52, 0.9, None, 0), ('lookout', 0.9, 0.0, None, 0), ('carry', 0.4, -1.2, 0.7, None)],
        props=[('sacks', 0.4, 1.6), ('sacks', 0.4, -1.6), ('sacks', 0.62, 1.5), ('sacks', 0.62, -1.5), ('crate', 0.3, 0.0)]),

    # ---- Stage 1.47: the Russian north -- the Pomors' ice ships and Novgorod's river boats
    'koch': dict(  # the koch of the Pomors: an egg-shaped hull that floes squeeze upward instead of crushing, a second
                   # skin of planks at the waterline against the ice (the 'kotsa'), planks sewn with withies, a flat deck
                   # with a cabin aft, a square sail of reindeer leather on the main and a small one forward, sweeps for the leads
        L=18.0, B=5.6, D=1.5, FB=1.75, bulwark=0.45, bow_rise=0.7, stern_rise=0.55, stern_w=0.42, tmax=0.48, bow_p=1.9,
        tumble=0.2, tumble_from=0.42, ice_belt=True, sewn=True,
        aft=[(0.17, 1.0)], fore=[], oars=dict(n=4, t0=0.32, t1=0.7), band=(0.28, 0.21, 0.14), upper=(0.52, 0.40, 0.27),
        sail_cross='none', sail_cloth='hide',
        masts=[dict(name='SqMain', kind='square', t=0.52, h=11.5, r0=0.22, rake=0.02, course=7.6, drop=6.6),
               dict(name='SqFore', kind='square', t=0.84, h=7.0, r0=0.14, rake=0.06, course=4.2, drop=3.8)],
        guns=dict(), steering='tiller', tiller=2.1,
        crew=[('haul', 0.52, 0.6, None, 0), ('lookout', 0.93, 0.0, None, 0), ('carry', 0.36, 1.2, 0.68, None), ('coil', 0.26, -0.8, None, 180)],
        props=[('barrel', 0.64, 1.3), ('barrel', 0.64, 0.7), ('sacks', 0.42, -1.3), ('crate', 0.72, -1.2), ('grating', 0.6, 0.0), ('coil', 0.86, -0.5)]),
    'lodya': dict(  # the Pomors' sea lodya (morskaya lod'ya): their big decked cargo ship for the White Sea and the Murman
                    # coast, two square-rigged masts, built for ice like the koch but larger and fuller
        L=24.0, B=7.0, D=2.0, FB=2.2, bulwark=0.7, bow_rise=0.85, stern_rise=0.7, stern_w=0.5, tmax=0.48,
        tumble=0.12, tumble_from=0.55, ice_belt=True,
        aft=[(0.2, 1.3)], fore=[], band=(0.26, 0.19, 0.13), upper=(0.54, 0.41, 0.27), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.5, h=15.5, r0=0.32, rake=0.02, course=11.0, drop=9.6),
               dict(name='SqFore', kind='square', t=0.82, h=10.5, r0=0.21, rake=0.06, course=6.8, drop=6.0)],
        guns=dict(swivels=2), steering='tiller', tiller=2.6, boat=True,
        crew=[('haul', 0.5, 0.7, None, 0), ('lookout', 0.93, 0.0, None, 0), ('carry', 0.36, 1.8, 0.7, None), ('repair', 0.62, 2.3, None, -90),
              ('coil', 0.27, -1.0, None, 180)],
        props=[('grating', 0.62, 0.0), ('barrel', 0.78, 1.8), ('barrel', 0.78, 1.2), ('sacks', 0.68, -2.0), ('crate', 0.4, -1.9), ('windlass', 0.88, 0.0)]),
    'ushkuy': dict(  # the ushkuy of Novgorod's river raiders (ushkuiniki): a light, open, double-ended boat that could be
                     # dragged over the portages between rivers, a square sail, oars along her length, steered by a sweep
        L=15.0, B=3.4, D=0.7, FB=0.95, bulwark=0.3, bow_rise=1.05, stern_rise=0.95, stern_w=0.2, tmax=0.5,
        aft=[], fore=[], oars=dict(n=8, t0=0.2, t1=0.8), band=(0.24, 0.20, 0.16), upper=(0.52, 0.40, 0.26), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.52, h=8.0, r0=0.15, rake=0.02, course=6.0, drop=5.0)],
        guns=dict(), steering='sweep', tiller=2.2,
        crew=[('lookout', 0.92, 0.0, None, 0), ('haul', 0.55, 0.0, None, 0)],
        props=[('coil', 0.46, 0.0), ('barrel', 0.88, 0.3), ('sacks', 0.12, 0.0)]),
    'shnyaka': dict(  # the shnyaka: the Pomors' small sewn boat for the cod fishery off the Murman coast -- open, pointed at
                      # both ends, a square sail and two pairs of oars
        L=10.0, B=2.6, D=0.65, FB=0.9, bulwark=0.3, bow_rise=0.7, stern_rise=0.6, stern_w=0.25, sewn=True,
        aft=[], fore=[], oars=dict(n=3, t0=0.3, t1=0.7), band=(0.26, 0.20, 0.15), upper=(0.55, 0.43, 0.29), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.56, h=7.0, r0=0.12, rake=0.02, course=4.8, drop=4.2)],
        guns=dict(), steering='tiller', tiller=1.6,
        crew=[('lookout', 0.9, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0)],
        props=[('barrel', 0.8, 0.3), ('coil', 0.4, 0.0), ('sacks', 0.25, 0.0)]),
    # ---- Stage 1.48: Sweden and Finland
    'skuta': dict(  # the skuta of the Swedish and Finnish peasants, who sailed their own produce -- butter, fish, firewood,
                    # timber -- across to Stockholm and Reval: a beamy clinker-built boat, half-decked, one square sail
        L=14.0, B=4.4, D=1.2, FB=1.4, bulwark=0.45, bow_rise=0.75, stern_rise=0.6, stern_w=0.3, tmax=0.48, clinker=7,
        aft=[(0.16, 0.6)], fore=[], oars=dict(n=2, t0=0.38, t1=0.62), band=(0.26, 0.2, 0.15), upper=(0.58, 0.45, 0.30),
        sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.54, h=10.0, r0=0.19, rake=0.02, course=7.4, drop=6.4)],
        guns=dict(), steering='tiller', tiller=1.9,
        crew=[('haul', 0.52, 0.5, None, 0), ('lookout', 0.92, 0.0, None, 0), ('carry', 0.36, 0.9, 0.68, None)],
        props=[('barrel', 0.66, 1.0), ('barrel', 0.66, 0.4), ('sacks', 0.42, -1.0), ('crate', 0.72, -0.9), ('coil', 0.86, -0.4)]),
    # ---- Stage 1.49: Norway
    'femboring': dict(  # the fembøring, biggest of the Nordland boats -- the Viking ship's heir that carried the north's
                        # fishermen to the Lofoten cod: open, clinker-built, double-ended with tall stem posts, a square
                        # sail and oars, a rudder on the sternpost and a little cabin (løfting) aft
        L=13.0, B=3.4, D=0.75, FB=1.0, bulwark=0.3, bow_rise=1.0, stern_rise=0.9, stern_w=0.2, tmax=0.5, clinker=6, stem_posts=1.1,
        aft=[(0.12, 0.45)], fore=[], oars=dict(n=5, t0=0.25, t1=0.75), band=(0.24, 0.2, 0.16), upper=(0.6, 0.46, 0.3),
        sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.52, h=9.5, r0=0.15, rake=0.02, course=6.6, drop=5.6)],
        guns=dict(), steering='tiller', tiller=1.8,
        crew=[('lookout', 0.9, 0.0, None, 0), ('haul', 0.55, 0.0, None, 0), ('coil', 0.3, 0.0, None, 180)],
        props=[('barrel', 0.68, 0.3), ('coil', 0.42, 0.0), ('sacks', 0.8, 0.0)]),
    # ---- Stage 1.50: Oceania -- double canoes, the proa, the lakatoi and the Maori war canoe, under crab-claw sails of
    # plaited pandanus (the 'Oceanic lateen', swung end for end when they go about), steered by great paddles
    'tongiaki': dict(  # the Tongan tongiaki: the great voyaging double canoe of the Tu'i Tonga's day, two hulls of equal
                       # length under a deck, one raked mast and a crab-claw sail (the asymmetric kalia, from Fiji's drua,
                       # replaced it only in the 18th century)
        L=22.0, B=2.6, D=1.0, FB=1.25, bulwark=0.25, bow_rise=0.5, stern_rise=0.5, stern_w=0.14, tmax=0.5,
        hulls=dict(offs=[4.2], scale=1.0, beams=6, platform=0.5), aft=[], fore=[], oars=dict(n=5, t0=0.25, t1=0.7),
        band=(0.30, 0.20, 0.13), upper=(0.55, 0.40, 0.26), sail_cross='pandanus',
        masts=[dict(name='Main', kind='lateen', crab=True, ang=1.12, t=0.52, h=11.0, r0=0.2, rake=0.18, yard=17.0)],
        guns=dict(), steering='sweep', tiller=2.4,
        crew=[('lookout', 0.9, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0), ('idle', 0.3, 0.0, None, 180)],
        props=[('crate', 0.45, 0.0), ('sacks', 0.68, 0.0), ('coil', 0.8, 0.0)]),
    'kaulua': dict(  # the Hawaiian wa'a kaulua: a double canoe of two equal hulls under a platform (pola), the chiefs'
                     # voyaging and war canoe, with a crab-claw sail
        L=18.0, B=2.0, D=0.85, FB=1.05, bulwark=0.22, bow_rise=0.55, stern_rise=0.45, stern_w=0.14, tmax=0.5,
        hulls=dict(offs=[3.4], scale=1.0, beams=5, platform=0.45), aft=[], fore=[], oars=dict(n=6, t0=0.22, t1=0.75),
        band=(0.18, 0.14, 0.12), upper=(0.40, 0.28, 0.18), sail_cross='pandanus',
        masts=[dict(name='Main', kind='lateen', crab=True, ang=1.15, t=0.5, h=10.0, r0=0.16, rake=0.15, yard=14.0)],
        guns=dict(), steering='sweep', tiller=2.2,
        crew=[('lookout', 0.9, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0)],
        props=[('crate', 0.45, 0.0), ('coil', 0.75, 0.0)]),
    'proa': dict(  # the Micronesian flying proa (Chamorro sakman): a narrow hull asymmetric across, one outrigger always
                   # to windward, a crab-claw sail swung end for end to go about -- the fastest sail in the world in 1521
        L=12.0, B=1.3, D=0.7, FB=0.85, bulwark=0.2, bow_rise=0.45, stern_rise=0.45, stern_w=0.12, tmax=0.5,
        outrigger=dict(off=3.0, n=2, sides=(1,)), aft=[], fore=[], oars=dict(n=2, t0=0.35, t1=0.65),
        band=(0.55, 0.12, 0.08), upper=(0.50, 0.36, 0.22), sail_cross='pandanus',
        masts=[dict(name='Main', kind='lateen', crab=True, ang=1.18, t=0.5, h=7.5, r0=0.12, rake=0.1, yard=11.0)],
        guns=dict(), steering='sweep', tiller=1.6,
        crew=[('lookout', 0.86, 0.0, None, 0), ('haul', 0.55, 0.0, None, 0)],
        props=[('coil', 0.4, 0.0)]),
    'lakatoi': dict(  # the Motu lakatoi of the hiri: dugout hulls lashed side by side under a wide deck, two crab-claw
                      # sails, laden with clay pots going west and sago coming home
        L=15.0, B=1.6, D=0.8, FB=0.95, bulwark=0.15, bow_rise=0.3, stern_rise=0.3, stern_w=0.18, tmax=0.5,
        hulls=dict(offs=[-2.0, 2.0, 4.0], scale=1.0, beams=5, platform=0.6), aft=[], fore=[],
        band=(0.32, 0.22, 0.14), upper=(0.52, 0.38, 0.24), sail_cross='pandanus',
        masts=[dict(name='Main', kind='lateen', crab=True, ang=1.15, t=0.36, h=8.5, r0=0.15, rake=0.08, yard=11.0),
               dict(name='Fore', kind='lateen', crab=True, ang=1.15, t=0.72, h=8.0, r0=0.14, rake=0.08, yard=10.0)],
        guns=dict(), steering='sweep', tiller=2.0,
        crew=[('lookout', 0.9, 0.0, None, 0), ('haul', 0.55, 0.0, None, 0)],
        props=[('barrel', 0.5, 0.0), ('barrel', 0.6, 0.0), ('sacks', 0.25, 0.0)]),
    'wakataua': dict(  # the Maori waka taua: a long war canoe hollowed from one great totara, its carved prow and tall
                       # sternpost, painted with red ochre, driven by paddlers; a small sail for a fair wind
        L=22.0, B=1.9, D=0.6, FB=0.85, bulwark=0.25, bow_rise=0.7, stern_rise=0.9, stern_w=0.14, tmax=0.5, stem_posts=2.2,
        aft=[], fore=[], oars=dict(n=14, t0=0.14, t1=0.86), band=(0.55, 0.12, 0.08), upper=(0.50, 0.16, 0.10),
        paint=(0.58, 0.14, 0.09), sail_cross='pandanus',
        masts=[dict(name='Main', kind='lateen', crab=True, ang=1.2, t=0.62, h=6.5, r0=0.11, rake=0.08, yard=9.0)],
        guns=dict(), steering='sweep', tiller=2.0,
        crew=[('lookout', 0.92, 0.0, None, 0), ('haul', 0.6, 0.0, None, 0)],
        props=[('coil', 0.45, 0.0)]),
    # ---- Stage 1.51: Melanesia and Ezo
    'masawa': dict(  # the masawa: the Massim's kula canoe -- a dugout hull built up with planks, one outrigger, carved and
                     # painted splashboards at both ends, a tall sail of pandanus matting; sailed either way (no bow, no stern)
        L=13.0, B=1.5, D=0.8, FB=0.95, bulwark=0.3, bow_rise=0.55, stern_rise=0.55, stern_w=0.12, tmax=0.5,
        outrigger=dict(off=3.2, n=3, sides=(1,)), aft=[], fore=[], oars=dict(n=3, t0=0.3, t1=0.7),
        band=(0.85, 0.82, 0.74), upper=(0.60, 0.16, 0.10), paint=(0.86, 0.84, 0.78), sail_cross='pandanus',
        masts=[dict(name='Main', kind='lateen', crab=True, ang=1.2, t=0.5, h=8.0, r0=0.13, rake=0.06, yard=11.5)],
        guns=dict(), steering='sweep', tiller=1.7,
        crew=[('lookout', 0.88, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0)],
        props=[('sacks', 0.4, 0.0), ('coil', 0.7, 0.0)]),
    'tomoko': dict(  # the tomoko: the Solomons' war canoe -- sewn planks on a keel, no outrigger and no sail, the stem and
                     # sternpost rising high and inlaid with shell, black with a red line; thirty paddlers
        L=15.0, B=1.4, D=0.6, FB=0.75, bulwark=0.2, bow_rise=1.1, stern_rise=1.2, stern_w=0.1, tmax=0.5, sewn=True,
        stem_posts=3.2, aft=[], fore=[], oars=dict(n=12, t0=0.12, t1=0.88), band=(0.70, 0.14, 0.10),
        upper=(0.10, 0.09, 0.08), paint=(0.10, 0.09, 0.08), sail_cross='none', masts=[],
        guns=dict(), steering='sweep', tiller=1.8,
        crew=[('lookout', 0.9, 0.0, None, 0), ('idle', 0.5, 0.0, None, 0)],
        props=[('coil', 0.45, 0.0)]),
    'itaomachip': dict(  # the Ainu itaomachip: a dugout bottom built up with sewn plank sides, a square sail of mat, oars
                         # and a steering oar -- the boat that carried salmon, kelp and furs to the Japanese
        L=11.0, B=2.2, D=0.8, FB=1.0, bulwark=0.35, bow_rise=0.6, stern_rise=0.5, stern_w=0.2, sewn=True,
        aft=[], fore=[], oars=dict(n=3, t0=0.3, t1=0.7), band=(0.40, 0.30, 0.20), upper=(0.55, 0.42, 0.28), sail_cross='none',
        sail_cloth='mat',
        masts=[dict(name='SqMain', kind='square', t=0.55, h=7.0, r0=0.12, rake=0.02, course=4.6, drop=4.2)],
        guns=dict(), steering='sweep', tiller=1.6,
        crew=[('lookout', 0.9, 0.0, None, 0), ('haul', 0.56, 0.0, None, 0)],
        props=[('barrel', 0.7, 0.0), ('sacks', 0.3, 0.0), ('coil', 0.45, 0.0)]),
    # ---- Stage 1.52: the Pacific coast of the Americas
    'balsa': dict(  # the sailing balsa raft of the Manteno and Chincha traders: an odd number of balsa logs lashed side by
                    # side under a cane deck with a hut, a cotton square sail on a bipod-like mast, steered by dagger
                    # boards (guaras) lifted and lowered; drawn here as seven logs
        L=14.0, B=0.75, D=0.45, FB=0.6, bulwark=0.05, bow_rise=0.2, stern_rise=0.15, stern_w=0.3, tmax=0.5,
        hulls=dict(offs=[-2.4, -1.6, -0.8, 0.8, 1.6, 2.4], scale=1.0, beams=6, platform=0.7), aft=[], fore=[],
        band=(0.80, 0.70, 0.52), upper=(0.82, 0.72, 0.55), sail_cross='none',
        masts=[dict(name='SqMain', kind='square', t=0.58, h=8.5, r0=0.14, rake=0.02, course=6.0, drop=5.6)],
        guns=dict(), steering='sweep', tiller=2.0,
        crew=[('lookout', 0.88, 0.0, None, 0), ('haul', 0.58, 0.0, None, 0)],
        props=[('sacks', 0.35, 1.2), ('barrel', 0.3, -1.2), ('crate', 0.75, 0.9), ('sacks', 0.25, 0.0)]),
    'tomol': dict(  # the Chumash tomol: planks of redwood driftwood sewn together and sealed with tar, no sail, paddled by
                    # a crew of three or four -- out to the islands and back
        L=8.0, B=1.3, D=0.6, FB=0.75, bulwark=0.15, bow_rise=0.6, stern_rise=0.55, stern_w=0.2, tmax=0.5, sewn=True,
        aft=[], fore=[], oars=dict(n=3, t0=0.25, t1=0.75), band=(0.20, 0.13, 0.10), upper=(0.55, 0.18, 0.12),
        sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.4,
        crew=[('lookout', 0.85, 0.0, None, 0)], props=[('sacks', 0.5, 0.0)]),
    'tluu': dict(  # the Haida tluu: a great cedar dugout, its sides spread with steam, a tall carved and painted prow,
                   # paddled; the Haida's canoes were traded the length of the coast
        L=16.0, B=2.0, D=0.8, FB=0.95, bulwark=0.2, bow_rise=1.4, stern_rise=0.9, stern_w=0.14, tmax=0.5, stem_posts=1.2,
        aft=[], fore=[], oars=dict(n=9, t0=0.18, t1=0.82), band=(0.12, 0.10, 0.09), upper=(0.62, 0.14, 0.10),
        paint=(0.10, 0.09, 0.08), sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.8,
        crew=[('lookout', 0.9, 0.0, None, 0), ('idle', 0.5, 0.0, None, 0)], props=[('coil', 0.45, 0.0)]),
    'acalli': dict(  # the acalli: the great dugout canoe of the Mesoamerican and Isthmian coasts, paddled, with an awning
                     # amidships for the merchant and his goods
        L=14.0, B=2.0, D=0.7, FB=0.85, bulwark=0.15, bow_rise=0.4, stern_rise=0.35, stern_w=0.3, tmax=0.5,
        aft=[], fore=[], oars=dict(n=8, t0=0.15, t1=0.85), band=(0.36, 0.24, 0.15), upper=(0.50, 0.36, 0.22),
        sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.7,
        crew=[('lookout', 0.9, 0.0, None, 0), ('idle', 0.5, 0.0, None, 0)],
        props=[('sacks', 0.45, 0.0), ('crate', 0.55, 0.0), ('sacks', 0.62, 0.0)]),
    # ---- Stage 1.53: the Caribbean
    'canoa': dict(  # the Taino canoa (the word is theirs): a great dugout of ceiba or cedar, broad and flat-floored, painted,
                    # paddled by as many as seventy or eighty; no sail
        L=18.0, B=2.4, D=0.75, FB=0.9, bulwark=0.15, bow_rise=0.35, stern_rise=0.3, stern_w=0.25, tmax=0.5,
        aft=[], fore=[], oars=dict(n=11, t0=0.12, t1=0.88), band=(0.62, 0.22, 0.12), upper=(0.52, 0.38, 0.24),
        paint=(0.72, 0.30, 0.15), sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.9,
        crew=[('lookout', 0.9, 0.0, None, 0), ('idle', 0.5, 0.0, None, 0)],
        props=[('sacks', 0.4, 0.0), ('sacks', 0.6, 0.0)]),
    'piragua': dict(  # the Kalinago piragua: a dugout raised with a plank strake on each side, high-ended, painted, paddled
                      # by the raiders of the Lesser Antilles
        L=14.0, B=1.8, D=0.8, FB=0.95, bulwark=0.25, bow_rise=0.8, stern_rise=0.7, stern_w=0.18, tmax=0.5, clinker=2,
        aft=[], fore=[], oars=dict(n=9, t0=0.15, t1=0.85), band=(0.20, 0.12, 0.09), upper=(0.68, 0.16, 0.10),
        paint=(0.70, 0.18, 0.10), sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.7,
        crew=[('lookout', 0.9, 0.0, None, 0), ('idle', 0.5, 0.0, None, 0)], props=[('coil', 0.45, 0.0)]),
    # ---- Stage 1.56: the Gulf, Yucatan and Central America
    'chem': dict(  # the Maya trading canoe (chem): Columbus met one off Guanaja in 1502 "as long as a galley", eight feet
                   # wide, twenty-five paddlers, a palm-thatched cabin amidships over the goods and the merchant's family
        L=20.0, B=2.5, D=0.8, FB=0.95, bulwark=0.15, bow_rise=0.5, stern_rise=0.45, stern_w=0.22, tmax=0.5,
        aft=[], fore=[], oars=dict(n=12, t0=0.1, t1=0.9), band=(0.30, 0.20, 0.12), upper=(0.46, 0.32, 0.20),
        paint=(0.18, 0.36, 0.48), sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=2.0,
        hut=dict(t0=0.4, t1=0.62, h=1.15),
        crew=[('lookout', 0.9, 0.0, None, 0), ('idle', 0.3, 0.0, None, 0)],
        props=[('sacks', 0.48, 0.3), ('crate', 0.55, -0.3), ('sacks', 0.72, 0.0)]),
    'twincanoe': dict(  # the Calusa's two dugouts lashed side by side under a platform of poles, paddled: the Spaniards
                        # saw them carrying the king's people and goods about the bays and to the Keys
        L=12.0, B=1.2, D=0.6, FB=0.75, bulwark=0.12, bow_rise=0.35, stern_rise=0.3, stern_w=0.2, tmax=0.5,
        hulls=dict(offs=[2.0], scale=1.0, beams=5, platform=0.4), aft=[], fore=[], oars=dict(n=5, t0=0.2, t1=0.8),
        band=(0.26, 0.18, 0.11), upper=(0.42, 0.30, 0.19), sail_cross='none', masts=[], guns=dict(), steering='sweep',
        tiller=1.6, crew=[('lookout', 0.88, 0.0, None, 0), ('idle', 0.5, 0.0, None, 0)],
        props=[('sacks', 0.45, 1.0), ('coil', 0.6, 0.6)]),
    # ---- Stage 1.57: Brazil
    'igara': dict(  # the Tupi igara: a long canoe of one great sheet of bark (or a dugout), its seams sewn and caulked,
                    # paddled by twenty or thirty; the Tupinamba went to war in fleets of them along the coast
        L=15.0, B=1.6, D=0.55, FB=0.7, bulwark=0.1, bow_rise=0.7, stern_rise=0.6, stern_w=0.12, tmax=0.5, sewn=True,
        aft=[], fore=[], oars=dict(n=9, t0=0.12, t1=0.88), band=(0.42, 0.34, 0.26), upper=(0.50, 0.40, 0.29),
        sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.7,
        crew=[('lookout', 0.9, 0.0, None, 0), ('idle', 0.5, 0.0, None, 0)], props=[('sacks', 0.45, 0.0)]),
    # ---- Stage 1.58: North America's Atlantic coast
    'birchbark': dict(  # the birchbark canoe of the north-east: sheets of birch bark sewn with spruce root over cedar
                        # ribs and gummed with spruce resin, high-ended; the Mi'kmaq's sea-going ones crossed open water
                        # to Newfoundland, and the Beothuk's had a peaked, crescent sheer
        L=8.0, B=1.2, D=0.45, FB=0.62, bulwark=0.08, bow_rise=0.95, stern_rise=0.9, stern_w=0.1, tmax=0.5, sewn=True,
        aft=[], fore=[], oars=dict(n=3, t0=0.25, t1=0.75), band=(0.80, 0.74, 0.60), upper=(0.72, 0.64, 0.50),
        sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.3,
        crew=[('lookout', 0.85, 0.0, None, 0)], props=[('sacks', 0.5, 0.0)]),
    'mishoon': dict(  # the mishoon: the dugout of the Algonquian coast south of Cape Cod and of the south-east, a pine or
                      # chestnut log hollowed by fire and scraped with shells, low and plain, paddled by up to twenty
        L=11.0, B=1.0, D=0.55, FB=0.65, bulwark=0.08, bow_rise=0.25, stern_rise=0.2, stern_w=0.3, tmax=0.5,
        aft=[], fore=[], oars=dict(n=5, t0=0.2, t1=0.8), band=(0.22, 0.16, 0.11), upper=(0.38, 0.27, 0.17),
        sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.5,
        crew=[('lookout', 0.88, 0.0, None, 0), ('idle', 0.5, 0.0, None, 0)], props=[('sacks', 0.5, 0.0)]),
    # ---- Stage 1.68: the far south of South America
    'barkcanoe': dict(  # the bark canoe of the Yaghan and Kawesqar: three sheets of southern-beech bark sewn with whale
                        # sinew over split-wood ribs, the ends drawn up and lashed; a fire burned on a bed of clay
                        # amidships, the women paddled and the men stood forward with the harpoon
        L=6.5, B=1.0, D=0.45, FB=0.6, bulwark=0.08, bow_rise=0.6, stern_rise=0.55, stern_w=0.12, tmax=0.5, sewn=True,
        aft=[], fore=[], oars=dict(n=2, t0=0.3, t1=0.7), band=(0.36, 0.26, 0.18), upper=(0.46, 0.34, 0.24),
        sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.2,
        crew=[('lookout', 0.85, 0.0, None, 0)], props=[('coil', 0.5, 0.0)]),
    'dalca': dict(  # the dalca of the Chono and the Huilliche of Chiloe: three broad planks of alerce or larch, shaped by
                    # fire, sewn with bamboo-cane fibre and caulked with bark, pointed and upswept at both ends; paddled
                    # (a sail of matting only later), it carried families and their goods among the islands
        L=10.0, B=1.4, D=0.6, FB=0.75, bulwark=0.1, bow_rise=0.55, stern_rise=0.5, stern_w=0.14, tmax=0.5, sewn=True,
        aft=[], fore=[], oars=dict(n=4, t0=0.2, t1=0.8), band=(0.48, 0.36, 0.24), upper=(0.56, 0.42, 0.28),
        sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.5,
        crew=[('lookout', 0.88, 0.0, None, 0), ('idle', 0.5, 0.0, None, 0)], props=[('sacks', 0.45, 0.0)]),
    'wampo': dict(  # the Mapuche wampo: a dugout of a single great trunk (raulí or laurel), hollowed by fire and adze, for
                    # fishing, the rivers and the crossings to Mocha and Santa María islands
        L=9.0, B=1.0, D=0.55, FB=0.65, bulwark=0.08, bow_rise=0.3, stern_rise=0.25, stern_w=0.3, tmax=0.5,
        aft=[], fore=[], oars=dict(n=4, t0=0.2, t1=0.8), band=(0.30, 0.20, 0.12), upper=(0.44, 0.31, 0.19),
        sail_cross='none', masts=[], guns=dict(), steering='sweep', tiller=1.4,
        crew=[('lookout', 0.88, 0.0, None, 0), ('idle', 0.5, 0.0, None, 0)], props=[('sacks', 0.5, 0.0)]),
    # the rowboat has its own hand-built model: tools/blender/build_rowboat.py (Stage 1.26)
}


def _ss(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)


class Hull:
    """Hull lines for a spec. t runs from the stern (0) to the bow (1); s from the keel (0) to the sheer (1)."""
    def __init__(s, sp):
        s.sp = sp; s.L, s.B = sp['L'], sp['B']; s.MD = sp['FB'] - sp['bulwark']
        s.aft = sorted(sp.get('aft', []), key=lambda a: -a[0]); s.fore = sp.get('fore', [])
    def half_beam(s, t):
        tm = s.sp.get('tmax', 0.45); B = s.B
        bw = s.sp.get('bow_w', 0.0)                   # Stage 1.46: a flat transom bow (Chinese and Korean hulls)
        if t > tm: return B / 2 * (bw + (1 - bw) * max(0.0, 1 - ((t - tm) / (1 - tm)) ** s.sp.get('bow_p', 2.2)) ** 0.62)
        return B / 2 * (1 - (1 - s.sp['stern_w']) * ((tm - t) / tm) ** 1.8)
    def keel_z(s, t):
        D = s.sp['D']
        if t < 0.5: return -D + 0.15 * D * ((0.5 - t) / 0.5) ** 2
        return -D * max(0.0, 1 - ((t - 0.5) / 0.5) ** 3) ** 0.7
    def sheer(s, t):
        sp = s.sp
        z = sp['FB'] + sp['bow_rise'] * (max(0.0, t - 0.72) / 0.28) ** 2 + sp['stern_rise'] * (max(0.0, 0.3 - t) / 0.3) ** 2
        for (te, rise) in s.aft: z += rise * _ss(te + 0.03, te - 0.012, t)
        for (ts, rise) in s.fore: z += rise * _ss(ts - 0.03, ts + 0.012, t)
        return z
    def main_deck(s, t): return s.MD + 0.1 * (max(0.0, t - 0.6) / 0.4) ** 2 + 0.06 * (max(0.0, 0.3 - t) / 0.3) ** 2
    def deck_z(s, t):
        z = s.main_deck(t)
        for (te, rise) in s.aft:
            if t < te: z += rise
        for (ts, rise) in s.fore:
            if t >= ts: z += rise
        return z
    def y(s, t): return -s.L / 2 + t * s.L
    def stem_y(s, z):
        """How far forward the stem is at height z (it rakes forward as it rises; see hull_pt at t = 1)."""
        zk, zs = s.keel_z(1), s.sheer(1)
        v = min(1.0, max(0.0, (z - zk) / max(0.01, zs - zk)))
        return s.y(1) + 0.05 * s.L * v * v
    def t_of(s, y): return (y + s.L / 2) / s.L
    def hull_pt(s, t, sv):
        hb, zs, zk = s.half_beam(t), s.sheer(t), s.keel_z(t)
        a = sv * math.pi / 2; p = 0.62 + 0.9 * abs(t - 0.45)
        x = hb * math.sin(a) ** p
        tf = s.sp.get('tumble_from', 0.78)                    # Stage 1.47: the Pomors' egg-shaped sides (see 'koch')
        x *= 1 - s.sp.get('tumble', 0.05) * max(0.0, (sv - tf) / (1.0 - tf)) ** 2
        if s.sp.get('clinker'):           # Stage 1.48: lapstrake planking -- each strake laps outside the one below it
            n = s.sp['clinker']; lap = 0.035 + 0.002 * s.B
            x += lap * ((sv * n) % 1.0) * min(1.0, x / 0.35)
        z = zk + (zs - zk) * (1 - math.cos(a))
        y = s.y(t); v = (z - zk) / max(0.01, zs - zk)
        if t > 0.8: y += (t - 0.8) / 0.2 * 0.05 * s.L * v * v
        if t < 0.04: y -= (1 - t / 0.04) * (0.012 if s.sp['stern_w'] > 0.75 else 0.022) * s.L * v
        return Vector((x, y, z))
    def edge_x(s, t, z):
        best = 0.0
        for j in range(41):
            p = s.hull_pt(t, j / 40)
            if p.z <= z: best = p.x
        return best
    def deck_half(s, t): return max(0.05, s.edge_x(t, s.deck_z(t) + 0.02) - 0.12)
    def tier_bounds(s):
        """Deck regions as (t0, t1, extra height)."""
        cuts = [0.0] + sorted([te for te, _ in s.aft]) + sorted([ts for ts, _ in s.fore]) + [1.0]
        return [(cuts[i], cuts[i + 1]) for i in range(len(cuts) - 1)]


# ============================================================================ textures
def lateen_tex(name, corners, cross=True, style='christ'):
    S = 1024; yy, xx = np.mgrid[0:S, 0:S] / S
    if style == 'pandanus':          # Stage 1.50: the Pacific's sails of plaited pandanus leaf, sewn in strips
        a = np.ones((S, S, 3)) * np.array([0.80, 0.69, 0.47]); hgt = np.zeros((S, S))
        weave = periodic_noise(S, 128, 17, 2); a *= (0.9 + 0.14 * weave)[..., None]
        diag = (((xx + yy) * 110) % 1 < 0.5) ^ (((xx - yy) * 110) % 1 < 0.5); a *= (0.95 + 0.07 * diag)[..., None]; hgt += diag * 0.15
        strip = (np.abs(((xx * 9) % 1) - 0.5) > 0.47).astype(float); a *= (1 - 0.22 * strip)[..., None]; hgt += strip * 0.7
        return save_png(name, a), save_png(name + '_n', normal_from_height(hgt * 0.4 + weave * 0.05, 2.0), colorspace='Non-Color')
    a = np.ones((S, S, 3)) * np.array([0.93, 0.89, 0.80]); hgt = np.zeros((S, S))
    weave = periodic_noise(S, 64, 3, 2); a *= (0.97 + 0.05 * weave)[..., None]
    seam = (np.abs(((xx * 26) % 1) - 0.5) > 0.47).astype(float)
    a *= (1 - 0.13 * seam)[..., None]; hgt += seam * 0.5
    (tu, tv), (pu, pv), (cu, cv) = [(u, 1 - v) for (u, v) in corners]
    for (u0, v0, sz) in ((tu, tv, 0.05), (pu, pv, 0.05), (cu, cv, 0.06)):
        m = np.hypot(xx - u0, yy - v0) < sz; a[m] *= 0.95; hgt[m] += 0.2
    for (u0, v0) in ((tu, tv), (pu, pv)):
        ang = np.arctan2(yy - v0, xx - u0); d = np.hypot(xx - u0, yy - v0)
        w = (np.sin(ang * 34 + periodic_noise(S, 8, 11, 3) * 3.0) * 0.5 + 0.5) ** 8 * np.exp(-d * 9.0)
        a *= (1 - 0.05 * w)[..., None]; hgt += w * 0.35
    if cross: _cross(a, (tu + pu + cu) / 3 * S, (tv + pv + cv) / 3 * S, 180, weave, seam, style)
    return save_png(name, a), save_png(name + '_n', normal_from_height(hgt * 0.4 + weave * 0.05, 2.0), colorspace='Non-Color')

def junk_tex(name, base, battens):
    """Stage 1.46: a junk sail -- cloth (or matting) in narrow vertical panels, darker where each batten is lashed."""
    S = 1024; yy, xx = np.mgrid[0:S, 0:S] / S
    a = np.ones((S, S, 3)) * np.array(base); hgt = np.zeros((S, S))
    weave = periodic_noise(S, 64, 7, 2); a *= (0.94 + 0.1 * weave)[..., None]
    seam = (np.abs(((xx * 22) % 1) - 0.5) > 0.46).astype(float); a *= (1 - 0.12 * seam)[..., None]; hgt += seam * 0.4
    for k in range(1, battens + 2):
        v = min(0.985, k / (battens + 1))
        band = np.abs(yy - v) < 0.008; a[band] *= 0.62; hgt[band] += 0.8
        a[(np.abs(yy - v) < 0.02) & ((xx * 40) % 1 < 0.12)] *= 0.7            # the lashings
    stain = periodic_noise(S, 6, 9, 3); a *= (0.9 + 0.14 * stain)[..., None]
    return save_png(name, a), save_png(name + '_n', normal_from_height(hgt * 0.4 + weave * 0.05, 2.0), colorspace='Non-Color')

def square_tex(name, cross=True, bonnet=True, style='christ', cloth='linen'):
    """Square sail: vertical cloths, a laced-on bonnet along the foot, reef points, the cross on courses.
    cloth 'mat' (Stage 1.46): the woven straw matting (mushiro) of Japanese sails, in horizontal strips, no bonnet.
    cloth 'hide' (Stage 1.47): the Pomors' sails of rovduga, soft reindeer leather -- a patchwork of tanned skins sewn
    together with sinew, darker at the seams."""
    S = 1024; yy, xx = np.mgrid[0:S, 0:S] / S
    if cloth == 'hide':
        rng = np.random.default_rng(47)
        a = np.ones((S, S, 3)) * np.array([0.66, 0.50, 0.33]); hgt = np.zeros((S, S))
        grain = periodic_noise(S, 96, 13, 3); a *= (0.9 + 0.16 * grain)[..., None]
        nr, nc = 6, 5
        for i in range(nr):
            for j in range(nc):
                y0, y1 = i / nr, (i + 1) / nr; off = (0.5 / nc) if i % 2 else 0.0
                x0, x1 = j / nc + off, (j + 1) / nc + off
                m = (yy >= y0) & (yy < y1) & (((xx >= x0) & (xx < x1)) | ((xx + 1 >= x0) & (xx + 1 < x1)))
                a[m] *= 0.86 + 0.22 * rng.random()
        hs = (np.abs(((yy * nr) % 1) - 0.5) > 0.485)
        vs = np.abs((((xx - (np.floor(yy * nr) % 2) * 0.5 / nc) * nc) % 1) - 0.5) > 0.488
        seam = (hs | vs).astype(float); a *= (1 - 0.35 * seam)[..., None]; hgt += seam * 0.8
        a[(hs | vs) & ((xx * 160 + yy * 160) % 1 < 0.3)] *= 0.7                     # the sinew stitches
        a[yy < 0.025] *= 0.8; a[yy > 0.975] *= 0.8; a[(xx < 0.02) | (xx > 0.98)] *= 0.8
        sag = np.sin(np.pi * xx) * np.sin(np.pi * np.clip(yy, 0, 1)); a *= (1 - 0.08 * sag)[..., None]
        return save_png(name, a), save_png(name + '_n', normal_from_height(hgt * 0.4 + grain * 0.12, 2.0), colorspace='Non-Color')
    if cloth == 'mat':
        a = np.ones((S, S, 3)) * np.array([0.74, 0.63, 0.43]); hgt = np.zeros((S, S))
        weave = periodic_noise(S, 128, 5, 2); a *= (0.9 + 0.16 * weave)[..., None]
        strip = (np.abs(((yy * 14) % 1) - 0.5) > 0.44).astype(float); a *= (1 - 0.2 * strip)[..., None]; hgt += strip * 0.6
        diag = ((xx * 90 + yy * 90) % 1 < 0.5).astype(float); a *= (0.97 + 0.04 * diag)[..., None]; hgt += diag * 0.1
        a[(xx < 0.02) | (xx > 0.98)] *= 0.8
        return save_png(name, a), save_png(name + '_n', normal_from_height(hgt * 0.4 + weave * 0.05, 2.0), colorspace='Non-Color')
    a = np.ones((S, S, 3)) * np.array([0.93, 0.89, 0.80]); hgt = np.zeros((S, S))
    weave = periodic_noise(S, 64, 5, 2); a *= (0.97 + 0.05 * weave)[..., None]
    seam = (np.abs(((xx * 16) % 1) - 0.5) > 0.465).astype(float)
    a *= (1 - 0.13 * seam)[..., None]; hgt += seam * 0.5
    a[yy < 0.025] *= 0.82; a[yy > 0.975] *= 0.85; a[(xx < 0.02) | (xx > 0.98)] *= 0.85        # tablings
    for r in (0.14, 0.22):
        band = np.abs(yy - r) < 0.003; a[band] *= 0.8
        a[band & ((xx * 50) % 1 < 0.2)] *= 0.6
    if bonnet:
        lace = np.abs(yy - 0.78) < 0.004; a[lace] *= 0.7; a[(np.abs(yy - 0.78) < 0.012) & ((xx * 70) % 1 < 0.25)] *= 0.75
    sag = np.sin(np.pi * xx) * np.sin(np.pi * np.clip(yy, 0, 1)); a *= (1 - 0.06 * sag)[..., None]
    if cross: _cross(a, 0.5 * S, 0.45 * S, 260, weave, seam, style)
    return save_png(name, a), save_png(name + '_n', normal_from_height(hgt * 0.4 + weave * 0.05, 2.0), colorspace='Non-Color')

def _cross(a, cx, cy, A, weave, seam, style='christ'):
    S = a.shape[0]; yy, xx = np.mgrid[0:S, 0:S]
    X, Y = xx - cx, yy - cy; n, W = A * 0.19, A * 0.56
    if style in ('none', 'pandanus'):
        return
    if style == 'stripes':
        # broad vertical stripes, red and white, right across the sail (cogs and Norse ships)
        m = ((xx / S * 7.0) % 1.0) < 0.5
        a[m] = np.array([0.66, 0.12, 0.10]) * (0.95 + 0.08 * weave[m])[:, None] * (1 - 0.12 * seam[m])[:, None]
        return
    if style == 'george':
        # the plain red cross of St George, right across the sail (English ships, Stage 1.24)
        m = (np.abs(X) < A * 0.14) | (np.abs(Y) < A * 0.14)
        m &= (np.abs(X) < A * 1.5) & (np.abs(Y) < A * 1.5)
        a[m] = np.array([0.72, 0.08, 0.10]) * (0.95 + 0.08 * weave[m])[:, None] * (1 - 0.12 * seam[m])[:, None]
        return
    def arm(u, v):
        half = n / 2 + (W - n) / 2 * np.clip(u / A, 0, 1) ** 1.6
        return (u >= 0) & (u <= A - 10 * (1 - (np.abs(v) / (W / 2)) ** 2)) & (np.abs(v) <= half)
    m = arm(-Y, X) | arm(Y, X) | arm(X, Y) | arm(-X, Y)
    a[m] = np.array([0.60, 0.05, 0.09]) * (0.95 + 0.08 * weave[m])[:, None] * (1 - 0.12 * seam[m])[:, None]
    inner = ((np.abs(X) < A * 0.035) & (np.abs(Y) < A * 0.8)) | ((np.abs(Y) < A * 0.035) & (np.abs(X) < A * 0.8))
    a[inner] = [0.95, 0.92, 0.85]

def flag_tex():
    a = np.ones((80, 128, 3)) * np.array([0.95, 0.93, 0.88])
    a[8:72, 54:74] = [0.70, 0.08, 0.12]; a[30:50, 20:108] = [0.70, 0.08, 0.12]
    a[14:66, 61:67] = [0.95, 0.93, 0.88]; a[37:43, 26:102] = [0.95, 0.93, 0.88]
    return save_png('flag_portugal', a)

def pennant_tex():
    a = np.ones((32, 256, 3)) * np.array([0.95, 0.93, 0.88]); a[:, :40] = [0.70, 0.08, 0.12]; a[13:19, 40:] = [0.70, 0.08, 0.12]
    return save_png('pennant', a)


# ============================================================================ the builder
def build(key, sp):
    bpy.ops.wm.read_factory_settings(use_empty=True); _SQ_TEX.clear()
    global XSTYLE; XSTYLE = sp.get('sail_cross', 'christ')
    cloth = sp.get('sail_cloth', 'linen')
    H = Hull(sp); L, B = H.L, H.B
    rng = np.random.default_rng(abs(hash(key)) % 9999)
    up = sp.get('upper', (0.60, 0.42, 0.25)); bandc = sp['band']
    sewn = sp.get('sewn', False)
    hp, hpn = planks_tex('hull_planks', 1024, 20, list(up), 0.22, grime=0.25, seed=2, nails=not sewn, stitches=sewn)
    hd, hdn = planks_tex('hull_tarred', 1024, 20, [0.30, 0.21, 0.14], 0.18, grime=0.15, seed=3, nails=not sewn, stitches=sewn)
    hb_, hbn = planks_tex('hull_band', 512, 6, list(bandc), 0.12, nails=False, seed=4)
    bt, btn = planks_tex('hull_bottom', 512, 10, [0.88, 0.84, 0.74], 0.08, 0.85, 0.03, grime=0.2, seed=5)
    dk, dkn = planks_tex('deck_planks', 1024, 14, [0.80, 0.64, 0.43], 0.16, seed=6)
    wd, wdn = planks_tex('wood_light', 512, 6, [0.64, 0.47, 0.29], 0.2, seed=7)
    paint = sp.get('paint', bandc)
    M = [material('Hull', img=hp, normal=hpn, normal_strength=0.8), material('HullBottom', img=bt, normal=btn, normal_strength=0.4),
         material('Deck', img=dk, normal=dkn, normal_strength=0.7), material('Wood', img=wd, normal=wdn, normal_strength=0.5),
         material('DarkWood', (0.24, 0.16, 0.10)), material('Spar', (0.66, 0.50, 0.32)), material('Rope', (0.47, 0.38, 0.25), rough=1),
         material('Iron', (0.16, 0.16, 0.18), rough=0.5, metal=0.6), material('Bronze', (0.36, 0.21, 0.07), rough=0.4, metal=0.8),
         material('Glass', (1.0, 0.85, 0.5), emit=(1.0, 0.65, 0.25)), material('Canvas', (0.82, 0.76, 0.60), rough=1),
         material('HullTarred', img=hd, normal=hdn, normal_strength=0.8), material('HullBand', img=hb_, normal=hbn, normal_strength=0.5),
         material('Paint', tuple(c ** 2.2 for c in paint)), material('Awning', (0.55, 0.06, 0.06), rough=1), material('Gold', (0.85, 0.62, 0.2), rough=0.4, metal=0.8),
         material('Thatch', (0.62, 0.50, 0.28), rough=1)]
    HULL, BOTTOM, DECK, WOOD, DARK, SPAR, ROPE, IRON, BRONZE, GLASS, CANVAS, TARRED, BAND, PAINT, AWNING, GOLD, THATCH = range(17)
    root = empty(key, (0, 0, 0))
    galley = sp.get('galley', False)

    # ---- hull shell
    hb = MB(); NS, NJ = 110, 28
    band_lo, band_hi = (0.70, 0.86) if galley else (0.80, 0.93)
    for side in (1, -1):
        rows = [[tuple(Vector((H.hull_pt(i / NS, j / NJ).x * side, H.hull_pt(i / NS, j / NJ).y, H.hull_pt(i / NS, j / NJ).z))) for j in range(NJ + 1)] for i in range(NS + 1)]
        start = len(hb.f)
        hb.grid(rows, HULL, uvs=lambda i, j: [(i / NS * L / 6, j / NJ), ((i + 1) / NS * L / 6, j / NJ), ((i + 1) / NS * L / 6, (j + 1) / NJ), (i / NS * L / 6, (j + 1) / NJ)])
        for k, fi in enumerate(range(start, len(hb.f))):
            j = k % NJ; sv = (j + 0.5) / NJ; i = k // NJ; t = (i + 0.5) / NS
            zc = sum(hb.v[q].z for q in hb.f[fi]) / 4
            m = BOTTOM if zc < -0.05 else TARRED if sv < (0.5 if galley else 0.62) else BAND if band_lo < sv < band_hi else HULL
            if m == HULL and 'paint' in sp and sv > band_hi and int(t * 30) % 3 != 0: m = PAINT   # painted panels on the upperworks
            hb.mat[fi] = m
            if side < 0: hb.f[fi] = list(reversed(hb.f[fi])); hb.uv[fi] = list(reversed(hb.uv[fi]))
    f0 = hb.f[NJ * (NS // 2) + NJ // 2]; nrm = (hb.v[f0[1]] - hb.v[f0[0]]).cross(hb.v[f0[2]] - hb.v[f0[0]])
    if nrm.x < 0:
        hb.f = [list(reversed(f)) for f in hb.f]; hb.uv = [list(reversed(u)) for u in hb.uv]

    # ---- Stage 1.50: more hulls -- the Pacific's double canoes (Tonga's kalia with its smaller second hull, Hawaii's
    # wa'a kaulua) and the Motu lakatoi of several hulls lashed together: copies of the shell beside the main one, each
    # decked over, joined by cross-beams and a platform
    if sp.get('hulls'):
        hl = sp['hulls']; sc = hl.get('scale', 1.0)
        nf0 = len(hb.f); src_f = [list(f) for f in hb.f[:nf0]]; src_uv = [list(u) for u in hb.uv[:nf0]]; src_m = list(hb.mat[:nf0])
        for xo in hl['offs']:
            vmap = {}
            for fi in range(nf0):
                nf = []
                for vi in src_f[fi]:
                    if vi not in vmap:
                        v = hb.v[vi]; hb.v.append(Vector((xo + v.x * sc, v.y * sc, v.z))); vmap[vi] = len(hb.v) - 1
                    nf.append(vmap[vi])
                hb.face(nf, src_uv[fi], src_m[fi])
            rows = []
            for k in range(25):
                t = 0.06 + 0.88 * k / 24; w = max(0.05, H.deck_half(t) * sc); z = H.main_deck(t) + 0.02
                rows.append([(xo - w, H.y(t) * sc, z), (xo + w, H.y(t) * sc, z)])
            hb.grid(rows, DECK)
            for k in range(hl.get('beams', 5)):
                t = 0.25 + 0.5 * k / max(1, hl.get('beams', 5) - 1); y = H.y(t); z = H.sheer(t) + 0.12
                hb.cyl((0.0, y, z), (xo, y * sc, z), 0.09, 0.09, SPAR, 6)
        x0, x1 = min(hl['offs'] + [0.0]), max(hl['offs'] + [0.0]); zp = H.sheer(0.5) + 0.22
        hb.box(((x0 + x1) / 2, H.y(0.5), zp), (x1 - x0 - 0.4, hl.get('platform', 0.4) * L, 0.1), DECK, uv_scale=1.5)

    # ---- Stage 1.49: tall stem posts (the Nordland boats' 'stavn'), rising well above the gunwale at both ends
    if sp.get('stem_posts'):
        hs = sp['stem_posts']
        for t_, dirn in ((1.0, 1), (0.0, -1)):
            tp = H.hull_pt(t_, 1.0); y0, z0 = tp.y, tp.z
            hb.tube([(0, y0 - dirn * 0.12, z0 - 0.4), (0, y0 + dirn * 0.06, z0 + 0.45 * hs), (0, y0 + dirn * 0.02, z0 + hs)], 0.08, WOOD, 8)
            hb.tube([(0, y0 + dirn * 0.02, z0 + hs), (0, y0 - dirn * 0.12, z0 + hs * 1.08)], 0.06, WOOD, 6)

    # ---- Stage 1.47: the ice skin (Russian 'kotsa', which gave the koch its name): a second layer of planking round the
    # waterline, from just below it to a little above, so floes grind on sacrificial boards and not on the hull
    if sp.get('ice_belt'):
        ib, ibn = planks_tex('hull_kotsa', 512, 8, [0.36, 0.27, 0.18], 0.2, grime=0.1, seed=8, nails=not sewn, stitches=sewn)
        M.append(material('IceBelt', img=ib, normal=ibn, normal_strength=0.8)); ICE = len(M) - 1
        def sv_at(t, z):
            lo, hi = 0.0, 1.0
            for _ in range(24):
                mid = (lo + hi) / 2
                if H.hull_pt(t, mid).z < z: lo = mid
                else: hi = mid
            return (lo + hi) / 2
        NB, NJB, T0, T1, TH = 70, 5, 0.05, 0.95, 0.08
        z_hi = min(0.8, H.MD * 0.55)
        for side in (1, -1):
            rows, inner = [], []
            for i in range(NB + 1):
                t = T0 + (T1 - T0) * i / NB
                a_, b_ = sv_at(t, max(-0.45, H.keel_z(t) + 0.15)), sv_at(t, z_hi)
                taper = min(1.0, min(t - T0, T1 - t) / 0.06)
                row, inn = [], []
                for j in range(NJB + 1):
                    p = H.hull_pt(t, a_ + (b_ - a_) * j / NJB)
                    off = TH * taper * (0.55 if j in (0, NJB) else 1.0) + 0.004
                    row.append((side * (p.x + off), p.y, p.z))
                    if j in (0, NJB): inn.append((side * p.x, p.y, p.z))
                rows.append(row); inner.append(inn)
            st = len(hb.f)
            hb.grid(rows, ICE, uvs=lambda i, j: [(i / NB * L / 5, j / NJB), ((i + 1) / NB * L / 5, j / NJB), ((i + 1) / NB * L / 5, (j + 1) / NJB), (i / NB * L / 5, (j + 1) / NJB)])
            fz = hb.f[st + (NB // 2) * NJB + NJB // 2]
            nn = (hb.v[fz[1]] - hb.v[fz[0]]).cross(hb.v[fz[2]] - hb.v[fz[0]])
            if nn.x * side < 0:
                for k in range(st, len(hb.f)): hb.f[k] = list(reversed(hb.f[k])); hb.uv[k] = list(reversed(hb.uv[k]))
            for e, j in ((0, 0), (1, NJB)):           # close the belt's top and bottom edges against the hull
                for i in range(NB):
                    q = [inner[i][e], rows[i][j], rows[i + 1][j], inner[i + 1][e]]
                    b0 = len(hb.v); hb.v += [Vector(c) for c in q]
                    hb.face([b0, b0 + 1, b0 + 2, b0 + 3], [(0, 0), (1, 0), (1, 1), (0, 1)], DARK)
                    hb.face([b0 + 3, b0 + 2, b0 + 1, b0], [(0, 1), (1, 1), (1, 0), (0, 0)], DARK)

    # ---- decks (one grid per level), inner bulwarks, bulkheads at each castle step
    def deck_rows(t0, t1, n, z):
        rows = []
        for i in range(n + 1):
            t = t0 + (t1 - t0) * i / n; zz = z(t); x = max(0.02, H.edge_x(t, zz) - 0.07); y = H.hull_pt(t, 0.9).y
            rows.append([(-x, y, zz), (x, y, zz)])
        return rows
    for (t0, t1) in H.tier_bounds():
        tm = (t0 + t1) / 2; extra = H.deck_z(tm) - H.main_deck(tm)
        a0, a1 = max(0.006, t0), min(0.985, t1 + (0.004 if t1 < 1 else 0))
        n = max(4, int((a1 - a0) * 60))
        hb.grid(deck_rows(a0, a1, n, lambda t, e=extra: H.main_deck(t) + e), DECK,
                uvs=lambda i, j, n=n, a0=a0, a1=a1: [(i / n * (a1 - a0) * L / 3, j), ((i + 1) / n * (a1 - a0) * L / 3, j), ((i + 1) / n * (a1 - a0) * L / 3, j + 1), (i / n * (a1 - a0) * L / 3, j + 1)])
    for sd in (1, -1):
        rows = []
        for i in range(91):
            t = i / 90; zs = H.sheer(t); zd = min(H.deck_z(t), zs - 0.05); x = (H.edge_x(t, zs - 0.01) - 0.07) * sd; y = H.hull_pt(t, 1).y
            rows.append([(x, y, zd), (x, y, zs)])
        st = len(hb.f); hb.grid(rows, WOOD, uvs=lambda i, j: [(i / 90 * L / 2, j * 0.3), ((i + 1) / 90 * L / 2, j * 0.3), ((i + 1) / 90 * L / 2, (j + 1) * 0.3), (i / 90 * L / 2, (j + 1) * 0.3)])
        if sd > 0:
            for fi in range(st, len(hb.f)): hb.f[fi] = list(reversed(hb.f[fi]))
        # cap rail, wales, skids, scuppers, channels
        hb.tube([(H.hull_pt(i / 80 * 0.995, 1).x * sd + 0.02 * sd, H.hull_pt(i / 80 * 0.995, 1).y, H.hull_pt(i / 80 * 0.995, 1).z + 0.04) for i in range(81)], 0.06 + 0.002 * L, DARK, 8)
        for sv in ((0.55, 0.72) if galley else (0.62, 0.80)):
            hb.tube([((H.hull_pt(0.02 + i / 80 * 0.95, sv).x + 0.045) * sd, H.hull_pt(0.02 + i / 80 * 0.95, sv).y, H.hull_pt(0.02 + i / 80 * 0.95, sv).z) for i in range(81)], 0.07 + 0.002 * L, DARK, 8)
        if not galley:
            for t in np.linspace(0.36, 0.68, max(2, int(L / 8))):
                pts = [((H.hull_pt(t, s_).x + 0.07) * sd, H.hull_pt(t, s_).y, H.hull_pt(t, s_).z) for s_ in np.linspace(0.5, 0.98, 8)]
                hb.tube(pts, 0.055, DARK, 6)
            for i in range(int(L / 1.8)):
                t = 0.3 + i * 0.4 / int(L / 1.8); p_ = H.hull_pt(t, 0.84)
                hb.box(((p_.x + 0.02) * sd, p_.y, p_.z + 0.05), (0.06, 0.22, 0.09), DARK)
            h_ = H.hull_pt(0.93, 0.83); hb.cyl(((h_.x - 0.02) * sd, h_.y, h_.z), ((h_.x + 0.08) * sd, h_.y, h_.z), 0.12, 0.12, IRON, 10)
            c_ = H.hull_pt(0.88, 1.0); hb.box(((c_.x + 0.35) * sd, c_.y, c_.z + 0.05), (0.9, 0.22, 0.22), DARK, (0, 0, 0.35 * sd))
        for md in sp['masts']:
            t = md['t'] - 0.02
            ca, cb = H.hull_pt(t - 0.035, 0.9), H.hull_pt(t + 0.02, 0.9)
            if not galley:
                hb.box((((ca.x + cb.x) / 2 + 0.22) * sd, (ca.y + cb.y) / 2, (ca.z + cb.z) / 2), (0.36, abs(cb.y - ca.y) + 0.4, 0.08), DARK)
    # bulkheads at the castle steps: wall, door, windows, a balustrade along the top
    def bulkhead(t, z_lo, z_hi, facing):
        yb = H.hull_pt(t, 0.9).y + 0.02 * facing; w = H.edge_x(t, z_hi) - 0.08
        hb.box((0, yb, (z_lo + z_hi) / 2), (w * 2, 0.08, z_hi - z_lo), WOOD, uv_scale=1.5)
        if z_hi - z_lo > 1.2:
            hb.box((0, yb + 0.03 * facing, z_lo + 0.53), (0.8, 0.1, 1.08), DARK); hb.box((0, yb + 0.06 * facing, z_lo + 0.53), (0.66, 0.06, 0.95), WOOD)
            for x in (-w * 0.55, w * 0.55):
                if z_hi - z_lo > 1.5: hb.box((x, yb + 0.03 * facing, z_lo + 0.95), (0.42, 0.1, 0.36), DARK); hb.box((x, yb + 0.06 * facing, z_lo + 0.95), (0.3, 0.06, 0.26), GLASS)
        hb.box((0, yb, z_hi + 0.72), (w * 2, 0.12, 0.07), DARK)
        for i in range(int(w * 2 / 0.32) + 1):
            x = -w + i * 0.32
            if abs(x) <= w: hb.lathe((x, yb, z_hi), [(0.045, 0), (0.055, 0.08), (0.032, 0.2), (0.05, 0.36), (0.032, 0.56), (0.045, 0.7)], WOOD, 6)
        # ladder up the side of the bulkhead
        lx = w * 0.62
        for i in range(int((z_hi - z_lo) / 0.26)): hb.box((lx, yb + facing * (0.25 + i * 0.12), z_lo + 0.25 + i * 0.26), (0.6, 0.18, 0.05), WOOD)
    for (te, rise) in H.aft:
        bulkhead(te, H.deck_z(te + 0.005), H.deck_z(te - 0.005), 1)
    for (ts, rise) in H.fore:
        bulkhead(ts, H.deck_z(ts - 0.005), H.deck_z(ts + 0.005), -1)

    # ---- stern: transom with windows and carved rail (square sterns get galleries); keel, stem, sternpost
    tp = [H.hull_pt(0, j / 18) for j in range(19)]
    loop = [(-p.x, p.y - 0.01, p.z) for p in reversed(tp)] + [(p.x, p.y - 0.01, p.z) for p in tp[1:]]
    base = len(hb.v); hb.v += [Vector(p) for p in loop]
    hb.face([base + i for i in range(len(loop))], [((p[0] + 2) / 2, p[2] / 1.5) for p in loop], HULL)
    ys = tp[-1].y - 0.03; zs0 = H.sheer(0)
    if not galley:
        sw = tp[-1].x
        rows_w = 2 if sp['stern_w'] > 0.75 else 1
        for r in range(rows_w):
            zw = zs0 - 0.75 - r * 1.25
            for x in np.linspace(-sw * 0.55, sw * 0.55, 2 + int(sw)):
                hb.box((x, ys - 0.03, zw), (0.62, 0.06, 0.5), DARK); hb.box((x, ys - 0.07, zw), (0.44, 0.06, 0.34), GLASS)
                hb.box((x, ys - 0.1, zw), (0.04, 0.04, 0.34), DARK); hb.box((x, ys - 0.1, zw), (0.44, 0.04, 0.04), DARK)
        hb.box((0, ys, zs0 - 0.3), (sw * 1.8, 0.12, 0.14), DARK); hb.box((0, ys - 0.04, zs0 + 0.35), (sw * 1.6, 0.1, 0.1), BAND)
        if sp['stern_w'] > 0.75:                                    # galleon: stern gallery balcony and quarter galleries
            zg = zs0 - 1.35
            hb.box((0, ys - 0.55, zg - 0.45), (sw * 1.7, 1.1, 0.12), DARK)
            hb.box((0, ys - 1.08, zg + 0.1), (sw * 1.7, 0.06, 0.06), DARK)
            for x in np.linspace(-sw * 0.85, sw * 0.85, int(sw * 4)): hb.cyl((x, ys - 1.07, zg - 0.4), (x, ys - 1.07, zg + 0.1), 0.025, 0.025, WOOD, 5)
            for sd in (1, -1):
                q = H.hull_pt(0.05, 1.0); zq = H.sheer(0.05) - 1.6
                hb.box(((q.x + 0.22) * sd, q.y, zq), (0.5, 1.7, 1.25), PAINT); hb.box(((q.x + 0.22) * sd, q.y, zq + 0.66), (0.62, 1.85, 0.08), DARK)
                hb.box(((q.x + 0.22) * sd, q.y, zq - 0.66), (0.62, 1.85, 0.08), DARK)
                for yy in (-0.45, 0.0, 0.45):
                    hb.box(((q.x + 0.48) * sd, q.y + yy, zq + 0.05), (0.04, 0.34, 0.5), DARK); hb.box(((q.x + 0.5) * sd, q.y + yy, zq + 0.05), (0.03, 0.24, 0.38), GLASS)
                hb.lathe(((q.x + 0.22) * sd, q.y, zq + 0.7), [(0.42, 0), (0.25, 0.25), (0.001, 0.4)], DARK, 8, scale=(1, 2.0, 1))
            hb.lathe((0, ys - 0.1, zs0 + 0.5), [(0.001, 0), (0.25, 0.1), (0.2, 0.6), (0.001, 0.75)], GOLD, 10)   # carved crest
    hb.tube([(0, -L / 2 + i / 50 * L, H.keel_z(i / 50) - 0.08) for i in range(51)], 0.1 + 0.003 * L, DARK, 6)
    stem = [(0, H.hull_pt(1, j / 14).y + 0.06, H.hull_pt(1, j / 14).z) for j in range(15)] + [(0, H.hull_pt(1, 1).y + 0.25, H.sheer(1) + 0.5)]
    if sp.get('bow_w'):
        # Stage 1.46: the transom bow, closed like the stern, with a heavy bow plank across its head
        bp = [H.hull_pt(1, j / 18) for j in range(19)]
        loopb = [(p.x, p.y + 0.01, p.z) for p in reversed(bp)] + [(-p.x, p.y + 0.01, p.z) for p in bp[1:]]
        base = len(hb.v); hb.v += [Vector(p) for p in loopb]
        hb.face([base + i for i in range(len(loopb))], [((p[0] + 2) / 2, p[2] / 1.5) for p in loopb], HULL)
        hb.box((0, bp[-1].y + 0.06, H.sheer(1) - 0.15), (bp[-1].x * 2 + 0.2, 0.16, 0.32), DARK)
        for x in (-0.3, 0.3): hb.box((x, bp[-1].y + 0.1, H.sheer(1) + 0.35), (0.16, 0.16, 0.7), DARK)   # mooring bitts
    else:
        hb.tube(stem, 0.1 + 0.002 * L, DARK, 8)
    if sp.get('eyes'):
        # Stage 1.46: the oculi painted on a Chinese junk's bow, so she can see her way
        for sd in (1, -1):
            q = H.hull_pt(0.94, 0.84); n = Vector((sd, 0.25, 0)).normalized()
            c = Vector((q.x * sd, q.y, q.z)) + n * 0.02
            hb.cyl(tuple(c), tuple(c + n * 0.03), 0.42, 0.42, CANVAS, 14)
            hb.cyl(tuple(c + n * 0.02), tuple(c + n * 0.05), 0.2, 0.2, DARK, 12)
    if sp.get('shields'):
        # Stage 1.46: a Japanese warship's tate-ita -- a wall of plank shields along the rail, loopholed between
        t0, t1 = sp['shields']
        n_sh = int((t1 - t0) * L / 0.95)
        for sd in (1, -1):
            for k in range(n_sh):
                ta, tb = t0 + (t1 - t0) * k / n_sh, t0 + (t1 - t0) * (k + 0.92) / n_sh
                pa, pb = H.hull_pt(ta, 1.0), H.hull_pt(tb, 1.0)
                mid = (pa + pb) / 2; ang = math.atan2(pb.x - pa.x, pb.y - pa.y)
                hb.box((sd * (mid.x + 0.03), mid.y, mid.z + 0.55), (0.07, (pb - pa).length, 1.1), WOOD, (0, 0, -sd * ang))
    hb.cyl((0, -L / 2 - 0.02, H.keel_z(0)), (0, -L / 2 - 0.02 - 0.012 * L, zs0 + 0.1), 0.12, 0.12, DARK, 8)
    for z in np.linspace(H.keel_z(0) * 0.6, H.MD * 0.8, 3): hb.torus((0, -L / 2 - 0.1 - z * 0.012 * L / 1.5 * 0.1, z), 0.12, 0.035, IRON, 10, 4)

    # ---- forecastle overhang (nau) / beakhead (galleon) / ram, outriggers and benches (galleys)
    bow_y = H.hull_pt(1, 1).y; pr = MB(); rig = MB()
    if 'overhang' in sp:
        ts = H.fore[0][0]; zf = H.deck_z(ts + 0.01); w = H.edge_x(ts, zf) + 0.1; y0 = H.y(ts) + 0.4; apex = bow_y + sp['overhang']
        tri = [(-w, y0), (w, y0), (0, apex)]
        for zz, flip in ((zf, False), (zf - 0.35, True)):
            ids = [hb.add_v(Vector((x, y, zz))) for (x, y) in tri]
            hb.face(list(reversed(ids)) if flip else ids, [(0, 0), (1, 0), (0.5, 1)], DECK if not flip else DARK, False)
        for (x0, y0_), (x1, y1_) in ((tri[1], tri[2]), (tri[2], tri[0])):
            ids = [hb.add_v(Vector(p)) for p in ((x0, y0_, zf - 0.35), (x1, y1_, zf - 0.35), (x1, y1_, zf + 0.85), (x0, y0_, zf + 0.85))]
            hb.face(ids, [(0, 0), (1, 0), (1, 1), (0, 1)], HULL, False)
            hb.tube([(x0, y0_, zf + 0.9), (x1, y1_, zf + 0.9)], 0.07, DARK, 6)
            for k in range(1, 8):
                f = k / 8; hb.box((x0 + (x1 - x0) * f, y0_ + (y1_ - y0_) * f, zf + 0.25), (0.08, 0.08, 0.5), BAND)
        hb.tube([(0, bow_y - 0.2, H.sheer(1) - 0.6), (0, apex - 0.4, zf - 0.4), (0, apex, zf - 0.1)], 0.16, DARK, 8)
    if 'beak' in sp:
        zb = H.main_deck(1) + 0.2; apex = bow_y + sp['beak']
        yb = H.stem_y(zb)                      # the stem at the beakhead's height (it rakes: bow_y is at the rail)
        tri = [(-0.9, yb - 0.6), (0.9, yb - 0.6), (0, apex)]
        ids = [hb.add_v(Vector((x, y, zb))) for (x, y) in tri]; hb.face(ids, [(0, 0), (1, 0), (0.5, 1)], DECK, False)
        ids = [hb.add_v(Vector((x, y, zb - 0.15))) for (x, y) in tri]; hb.face(list(reversed(ids)), [(0, 0), (0.5, 1), (1, 0)], DARK, False)
        z0 = H.keel_z(1) + 0.6
        knee = [(H.stem_y(z0) - 0.1, z0), (H.stem_y(zb - 1.1) + (apex - H.stem_y(zb - 1.1)) * 0.45, zb - 1.1), (apex - 0.3, zb - 0.4)]
        hb.tube([(0, knee[0][0], z0), (0, knee[1][0], zb - 1.1), (0, apex - 0.3, zb - 0.4), (0, apex + 0.2, zb + 0.1)], 0.22, DARK, 10)
        # the head timbers: a solid web between the stem and the knee of the head, so nothing hangs in the air
        def knee_y(z):
            for (ya, za), (yb_, zb_) in zip(knee, knee[1:]):
                if za <= z <= zb_: return ya + (yb_ - ya) * (z - za) / max(1e-6, zb_ - za)
            return knee[-1][0]
        hs = [z0 + (zb - 0.15 - z0) * k / 8 for k in range(9)]
        for sx in (0.09, -0.09):
            for za, zc in zip(hs, hs[1:]):
                q = [(sx, H.stem_y(za) - 0.15, za), (sx, knee_y(min(za, zb - 0.4)), za), (sx, knee_y(min(zc, zb - 0.4)), zc), (sx, H.stem_y(zc) - 0.15, zc)]
                ids = [hb.add_v(Vector(p)) for p in q]
                hb.face(ids if sx > 0 else list(reversed(ids)), [(0, 0), (1, 0), (1, 1), (0, 1)], DARK, False)
        for sd in (1, -1):
            hb.tube([(0, apex, zb + 0.3), (sd * 0.9, bow_y - 0.6, zb + 0.7), (sd * (H.half_beam(0.95) + 0.06), H.y(0.95), H.sheer(0.95) - 0.3)], 0.06, DARK, 6)
            hb.tube([(0, apex, zb), (sd * 0.95, bow_y - 0.6, zb)], 0.06, PAINT, 6)
        hb.lathe((0, apex + 0.25, zb + 0.15), [(0.001, 0), (0.2, 0.1), (0.25, 0.4), (0.12, 0.7), (0.001, 0.8)], GOLD, 10, rot=(-0.6, 0, 0))   # lion figurehead
    if 'ram' in sp:
        zr = H.main_deck(1) + 0.05
        y0 = H.stem_y(zr - 0.25) - 0.5          # its heel runs into the stem (which rakes forward: bow_y is at the rail)
        yr = H.stem_y(zr) + sp['ram'] + 0.4      # the spur's point, as far beyond the stem as before
        hb.tube([(0, y0, zr - 0.25), (0, (y0 + yr) * 0.5, zr - 0.05), (0, yr, zr + 0.15)], [0.24, 0.16, 0.05], DARK, 8)
        hb.tube([(0, (y0 + yr) * 0.5, zr - 0.05), (0, y0 + (yr - y0) * 0.95, zr + 0.13)], 0.06, IRON, 6)
        for sx in (1, -1):                      # the spur's knees: lashed and bolted to the bow on either side
            hb.tube([(sx * 0.05, H.stem_y(zr + 0.5) - 0.6, zr + 0.45), (sx * 0.12, H.stem_y(zr) + 0.5, zr - 0.02), (0, H.stem_y(zr) + 1.4, zr - 0.08)], 0.07, DARK, 6)
    rowers, oars = [], []
    if galley:
        ap = max(H.half_beam(t) for t in np.linspace(0.3, 0.7, 9)) + 0.55     # the outrigger frame (apostis)
        zap = H.main_deck(0.5) + 0.42
        t_a0, t_a1 = 0.1, 0.88
        for sd in (1, -1):
            hb.tube([(sd * ap, H.y(t_a0), zap), (sd * ap, H.y(t_a1), zap)], 0.07, DARK, 8)
            hb.tube([(sd * (H.half_beam(t_a0) + 0.05), H.y(t_a0 - 0.02), zap - 0.05), (sd * ap, H.y(t_a0), zap)], 0.06, DARK, 6)
            hb.tube([(sd * (H.half_beam(t_a1) + 0.05), H.y(t_a1 + 0.02), zap - 0.05), (sd * ap, H.y(t_a1), zap)], 0.06, DARK, 6)
            for t in np.arange(t_a0 + 0.04, t_a1, 2.0 / L):
                hb.cyl((sd * (H.half_beam(t) - 0.05), H.y(t), zap - 0.12), (sd * ap, H.y(t), zap - 0.05), 0.045, 0.045, DARK, 6)
        # central gangway (corsia) and rowing benches
        t_c0, t_c1 = H.aft[0][0] if H.aft else 0.1, H.fore[0][0] if H.fore else 0.9
        hb.box((0, (H.y(t_c0) + H.y(t_c1)) / 2, H.main_deck(0.5) + 0.15), (0.9, H.y(t_c1) - H.y(t_c0), 0.3), WOOD, uv_scale=1.5)
    od = sp.get('oars')
    if od:
        n = od['n']
        for k in range(n):
            t = od['t0'] + (od['t1'] - od['t0']) * k / max(1, n - 1)
            for sd, nm in ((1, 'R'), (-1, 'L')):
                if galley:
                    xt, zt = ap, zap + 0.06; xr = (0.45 + H.deck_half(t)) / 2 + 0.1
                    zbench = H.main_deck(t) + 0.46
                    pr.box((sd * xr, H.y(t) + 0.55, zbench - 0.02), (H.deck_half(t) - 0.5, 0.32, 0.06), WOOD)
                    for xx in (0.55, H.deck_half(t) - 0.1): pr.box((sd * xx, H.y(t) + 0.55, zbench - 0.24), (0.06, 0.28, 0.44), DARK)
                    pr.box((sd * xr, H.y(t) - 0.2, H.main_deck(t) + 0.12), (H.deck_half(t) - 0.5, 0.1, 0.1), DARK)   # foot-stretcher
                else:
                    zs_ = H.sheer(t); xt = H.edge_x(t, zs_ - 0.01) - 0.02; zt = zs_ + 0.08; xr = max(0.6, H.deck_half(t) - 0.9)
                    zbench = H.main_deck(t) + 0.46
                    pr.box((sd * xr, H.y(t) + 0.55, zbench - 0.02), (0.9, 0.32, 0.06), WOOD)
                    pr.box((sd * xr, H.y(t) + 0.55, zbench - 0.24), (0.8, 0.06, 0.44), DARK)
                    pr.cyl((sd * xt, H.y(t) - 0.08, zt - 0.1), (sd * xt, H.y(t) - 0.08, zt + 0.15), 0.025, 0.025, IRON, 5)
                pr.cyl((sd * xt, H.y(t) + 0.08, zt - 0.1), (sd * xt, H.y(t) + 0.08, zt + 0.15), 0.025, 0.025, IRON, 5)       # thole pin
                # the oar: handle inboard by the rower, blade in the water
                reach = (4.0 if galley else 2.8) + 0.08 * B
                drop = zt - 0.1; ang = math.atan2(drop, reach); outl = math.hypot(reach, drop); inl = abs(xt - xr) + 0.12
                om = MB()
                om.cyl((-inl * math.cos(ang), 0, inl * math.sin(ang)), (outl * math.cos(ang), 0, -outl * math.sin(ang)), 0.035, 0.03, SPAR, 6)
                om.box((-inl * math.cos(ang) + 0.12, 0, inl * math.sin(ang)), (0.28, 0.05, 0.05), DARK)
                bc = Vector(((outl - 0.45) * math.cos(ang), 0, -(outl - 0.45) * math.sin(ang)))
                om.box(tuple(bc), (0.9, 0.04, 0.18), WOOD, (0, ang, 0))
                oe = empty('Oar_%s_%d' % (nm, k), (sd * xt, H.y(t), zt), root)
                if sd < 0: oe.rotation_euler = (0, 0, math.pi)
                om.build('OarMesh_%s_%d' % (nm, k), M, oe)
                gi = inl - 0.12; empty('OarGrip_%s_%d' % (nm, k), (-gi * math.cos(ang), 0, gi * math.sin(ang)), oe)
                re_ = empty('Rower_%s_%d' % (nm, k), (sd * xr, H.y(t) + 0.55, H.main_deck(t)), root); re_.rotation_euler = (0, 0, math.pi)
    if sp.get('awning'):                                              # the poop's arched awning (carroza)
        te = H.aft[0][0]; zp = H.deck_z(0.01); w = H.edge_x(te * 0.6, zp) - 0.15
        n_h = 5
        for k in range(n_h):
            t = 0.02 + (te - 0.02) * k / (n_h - 1); wk = min(w, H.edge_x(t, zp) - 0.15)
            pr.torus((0, H.y(t), zp + 1.0), wk, 0.035, DARK, 18, 4, math.pi, rot=(math.pi / 2, 0, 0))
        aw = MB(); rows = []
        for k in range(n_h):
            t = 0.02 + (te - 0.02) * k / (n_h - 1); wk = min(w, H.edge_x(t, zp) - 0.15)
            rows.append([(math.cos(a) * wk, H.y(t), zp + 1.0 + math.sin(a) * wk) for a in np.linspace(0, math.pi, 13)])
        aw.grid(rows, AWNING, uvs=lambda i, j: [(i / 4, j / 12), ((i + 1) / 4, j / 12), ((i + 1) / 4, (j + 1) / 12), (i / 4, (j + 1) / 12)])
        aw.build('Awning', M, root)
        for x in (-0.6, 0, 0.6):                                     # stern lanterns
            pr.cyl((x, H.y(0.0) - 0.2, H.sheer(0)), (x, H.y(0.0) - 0.3, H.sheer(0) + 1.6), 0.04, 0.04, IRON, 5)
            pr.lathe((x, H.y(0.0) - 0.3, H.sheer(0) + 1.6), [(0.001, 0), (0.12, 0), (0.15, 0.35), (0.001, 0.45)], GLASS, 6)

    if sp.get('hut'):                                                 # (Stage 1.56) a palm-thatched shelter amidships on posts
        hu = sp['hut']; t0, t1, hh = hu['t0'], hu['t1'], hu.get('h', 1.1)
        n_h = 5; rows = []
        for k in range(n_h):
            t = t0 + (t1 - t0) * k / (n_h - 1); z0 = H.main_deck(t); w = H.edge_x(t, H.sheer(t)) - 0.08
            rows.append([(-w - 0.12, H.y(t), z0 + hh), (0.0, H.y(t), z0 + hh + 0.55 * w), (w + 0.12, H.y(t), z0 + hh)])
            if k in (0, n_h - 1, n_h // 2):
                for sd in (-1, 1):
                    pr.cyl((sd * w, H.y(t), z0), (sd * w, H.y(t), z0 + hh), 0.045, 0.045, SPAR, 5)
        th = MB()
        th.grid(rows, THATCH, uvs=lambda i, j: [(i / 4, j / 2), ((i + 1) / 4, j / 2), ((i + 1) / 4, (j + 1) / 2), (i / 4, (j + 1) / 2)])
        th.build('Hut', M, root)
        # its underside too (the grid is one-sided)
        th2 = MB(); th2.grid([list(reversed(r)) for r in rows], THATCH, uvs=lambda i, j: [(i / 4, j / 2), ((i + 1) / 4, j / 2), ((i + 1) / 4, (j + 1) / 2), (i / 4, (j + 1) / 2)])
        th2.build('HutUnder', M, root)

    if sp.get('outrigger'):                                           # (Stage 1.43) booms, floats and the paddlers' galleries
        og = sp['outrigger']; off = og['off']; nb = og.get('n', 3); zb = H.main_deck(0.5) + 0.35
        for sd in og.get('sides', (1, -1)):          # (Stage 1.50: the Micronesian proa carries one, on the windward side)
            xf = sd * (B / 2 + off)
            pr.cyl((xf, H.y(0.14), 0.12), (xf, H.y(0.22), 0.06), 0.05, 0.2, DARK, 10)
            pr.cyl((xf, H.y(0.22), 0.06), (xf, H.y(0.78), 0.06), 0.2, 0.2, DARK, 10)
            pr.cyl((xf, H.y(0.78), 0.06), (xf, H.y(0.86), 0.12), 0.2, 0.05, DARK, 10)
            for k in range(nb):
                t = 0.3 + 0.4 * k / max(1, nb - 1); y = H.y(t)
                pr.cyl((sd * 0.2, y, zb), (xf, y, zb), 0.07, 0.07, SPAR, 6)
                pr.cyl((xf, y, 0.1), (xf, y, zb), 0.05, 0.05, SPAR, 5)
                pr.cyl((xf * 0.75, y, 0.08), (xf * 0.75, y, zb), 0.04, 0.04, SPAR, 5)
            if og.get('gallery'):
                for xg in (0.55, 0.8):
                    pr.box((sd * (B / 2 + off * xg), H.y(0.5), zb + 0.08), (0.45, 0.42 * L, 0.06), WOOD, uv_scale=1.5)

    # ---- masts and sails
    # Every yard is sized and every sail cut so that nothing can foul when braced round: a lateen yard never
    # reaches the next mast, every sail's foot clears whatever deck it can swing over by head height, and the
    # running rigging is live (ship_rig.py / scripts/ship_ropes.gd).
    rg = Rig(root, M, ROPE, SPAR, DARK, IRON)
    masts = sorted(sp['masts'], key=lambda m: m['t'])
    flag_tops = []           # (world point, parent, local point)
    lateens = [md for md in masts if md['kind'] == 'lateen']
    first_lateen = lateens[-1]['name'] if lateens else None
    squares = [md for md in masts if md['kind'] == 'square']
    def max_deck(t0, t1):
        return max(H.deck_z(min(0.999, max(0.001, t0 + (t1 - t0) * k / 24))) for k in range(25))
    def rail_pt(t, sx, up=0.15, inset=0.12):
        t = min(0.99, max(0.02, t)); z = H.sheer(t)
        return Vector((sx * (H.edge_x(t, z - 0.01) - inset), H.y(t), z + up))
    for md in masts:
        t = md['t']; y = H.y(t); foot = H.deck_z(t); h, r0, rake = md['h'], md['r0'], md['rake']
        top = Vector((0, y + h * math.sin(rake), foot + h * math.cos(rake)))
        axis = (top - Vector((0, y, foot))).normalized()
        hb.cyl((0, y, foot - 0.05), tuple(top), r0, r0 * 0.6, SPAR, 12)
        hb.cyl((0, y, foot), (0, y, foot + 0.18), r0 * 1.7, r0 * 1.5, DARK, 12)
        rg.line((0, y, foot), top, r0 + 0.06, 'mast')
        for k in range(int(h / 2.8)):
            c = Vector((0, y, foot)) + axis * (1.2 + k * 0.55); rr = r0 * (1 - (c.z - foot) / h * 0.4) + 0.025
            hb.torus(tuple(c), rr, 0.03, ROPE, 12, 4, rot=(rake, 0, 0))
        hb.box((0, top.y - 0.05, top.z - 0.35), (r0 * 2.6, r0 * 2.6, 0.9), DARK, (rake, 0, 0))
        pr.box((0, y - 0.55, foot + 0.55), (min(1.6, B * 0.3), 0.12, 0.1), DARK)
        for k in range(7): pr.cyl((-0.6 + k * 0.2, y - 0.55, foot + 0.45), (-0.6 + k * 0.2, y - 0.55, foot + 0.75), 0.022, 0.022, WOOD, 5)
        mast_top = top
        if md.get('top'):                                               # fighting top and topmast
            zt = foot + h * 0.93; ty = y + h * 0.93 * math.sin(rake); rt = 0.9 + 0.035 * h
            hb.cyl((0, ty, zt - 0.08), (0, ty, zt + 0.06), rt, rt, DARK, 16)
            hb.lathe((0, ty, zt + 0.06), [(rt, 0), (rt + 0.02, 0.5), (rt - 0.08, 0.55), (rt - 0.1, 0.06)], WOOD, 16)
            hb.torus((0, ty, zt + 0.55), rt, 0.04, DARK, 16, 4)
            mast_top = Vector((0, ty, zt + md['topmast']))
            hb.cyl((0, ty, zt - 0.6), tuple(mast_top), r0 * 0.55, r0 * 0.35, SPAR, 10)
            hb.box((0, ty - 0.05, mast_top.z - 0.25), (r0 * 1.5, r0 * 1.5, 0.5), DARK)
            rg.line((0, ty, zt - 0.6), mast_top, r0 * 0.55 + 0.06, 'mast')
            rg.line((-rt, ty, zt + 0.3), (rt, ty, zt + 0.3), 0.32, 'top')          # the top itself, as two crossed bars
            rg.line((0, ty - rt, zt + 0.3), (0, ty + rt, zt + 0.3), 0.32, 'top')
        # shrouds with deadeyes and ratlines, one mesh per side
        n_sh = 2 + int(h / 6); bottoms = {1: [], -1: []}
        for sd in (1, -1):
            for k in range(n_sh):
                tt = t - 0.012 - k * (0.5 / L * 1.2)
                if galley:
                    bot = Vector((sd * (ap if 0.1 < tt < 0.88 else H.half_beam(tt) + 0.1), H.y(tt), zap if 0.1 < tt < 0.88 else H.sheer(tt)))
                else:
                    hp_ = H.hull_pt(tt, 0.9); bot = Vector(((hp_.x + 0.38) * sd, hp_.y, hp_.z + 0.05))
                bottoms[sd].append(bot)
        if md['kind'] != 'junk':                       # (Stage 1.46: junk masts stood unstayed)
            rg.shrouds(md['name'], top, bottoms, ratlines=not galley)
        # stays: square masts only (lateen masts were stayed by their shrouds and halyard), forward to the next
        # square mast's foot, the bowsprit or the stem
        if md['kind'] == 'square':
            ahead_sq = [m for m in squares if m['t'] > t]
            if ahead_sq:
                m2 = ahead_sq[0]; st_to = Vector((0, H.y(m2['t']) + 0.3, H.deck_z(m2['t']) + 1.2))
            elif 'bowsprit' in sp:
                st_to = Vector((0, bow_y + sp['bowsprit']['len'] * 0.55 * math.cos(sp['bowsprit']['ang']) - 1.2, H.sheer(1) - 0.3 + sp['bowsprit']['len'] * 0.55 * math.sin(sp['bowsprit']['ang'])))
            else:
                st_to = Vector((0, bow_y + 0.1, H.sheer(1) + 0.3))
            rg.stay(rig, top - Vector((0, 0, 0.6)), st_to)
        others = [H.y(m['t']) for m in masts if m is not md]
        ahead = min([yy - y for yy in others if yy > y], default=None)
        behind = min([y - yy for yy in others if yy < y], default=None)

        if md['kind'] == 'lateen':
            ang = md.get('ang', 0.95); cosA = math.cos(ang)
            attach = Vector((0, y + h * 0.8 * math.sin(rake), foot + h * 0.8 * math.cos(rake)))
            Ly = md['yard']
            reach_f = (ahead - 1.4) if ahead is not None else (bow_y + 0.8 - attach.y)
            reach_a = (behind - 1.4) if behind is not None else (attach.y + L / 2 + 0.8)
            yf = min(Ly * 0.45, reach_f / cosA); ya = min(Ly * 0.55, reach_a / cosA)
            Rm = Matrix.Rotation(-ang, 3, 'X'); off = r0 + 0.1 + 0.002 * (yf + ya) + 0.06; O = Vector((off, 0, 0))
            Tp = attach + O + Rm @ Vector((0, yf - 0.25, -0.12))
            if md['name'] == first_lateen:
                tack = Vector((0, bow_y + 0.15, max(H.sheer(1) + 0.4, H.deck_z(0.97) + 2.0)))
            else:
                ty_ = attach.y + min(Ly * 0.3, (ahead or 99.0) - 1.6); tack = Vector((0, ty_, H.deck_z(H.t_of(ty_)) + 1.2))
            cy = attach.y - min(Ly * 0.3, reach_a - 0.4)
            # the foot must clear, by head height, every deck it can swing over
            cz = H.deck_z(H.t_of(cy)) + 2.0
            for k in range(1, 21):
                f = k / 20; py = Tp.y + (cy - Tp.y) * f
                r = abs(py - attach.y) + 0.5
                req = max_deck(H.t_of(attach.y - r), H.t_of(attach.y + r)) + 2.0
                cz = max(cz, (req - Tp.z * (1 - f)) / f)
            if md.get('crab'):                         # the claw's lower spar rises well aft: the V opens wide
                cy = attach.y - min(Ly * 0.42, reach_a - 0.4); cz = max(cz, Tp.z + Ly * 0.3)
            clew = Vector((0, cy, cz))
            qt = H.t_of(min(cy - 1.5, attach.y - 1.0))
            sheets = [rail_pt(qt, sx) for sx in (-1, 1)]
            vangs = [rail_pt(0.04, sx, 0.3) for sx in (-1, 1)]
            cross = md['name'] == first_lateen or md['name'] == 'Main'
            nm = md['name']
            yo, so = rg.lateen(nm, attach, top, ang, yf, ya, r0, tack, clew, sheets, vangs,
                               lambda corners, nm=nm, cross=cross: lateen_tex('sail_' + nm.lower(), corners, cross=cross, style=XSTYLE),
                               crab=md.get('crab', False))
            peak_local = Vector((0.1, -ya + 0.35, 0.2))
            stf = MB(); stf.cyl(tuple(peak_local), tuple(peak_local + Vector((0, 0, 1.4))), 0.03, 0.03, SPAR, 5)
            stf.build('FlagStaff_' + nm, M, yo)
            flag_tops.append((attach + O + Rm @ (peak_local + Vector((0, 0, 1.4))), yo, peak_local + Vector((0, 0, 1.0))))
        elif md['kind'] == 'junk':                     # Stage 1.46: the battened lug sail of China and Korea
            zy = foot + h * 0.9
            ya_ = y + (zy - foot) * math.tan(rake)
            sw = md['w']; aft_len = (1 - md.get('lead', 0.28)) * sw
            st = H.t_of(max(-L / 2 + 0.8, ya_ - aft_len * 0.9))
            sheet_to = Vector((0, H.y(st), H.deck_z(st) + 1.0))
            nm = md['name']
            jkey = ('junk', md.get('battens', 6))
            if jkey not in _SQ_TEX: _SQ_TEX[jkey] = junk_tex('sail_junk_%d' % md.get('battens', 6), sp.get('junk_color', (0.70, 0.50, 0.32)), md.get('battens', 6))
            # the foot clears, by head height, every deck the sail can swing over
            req = max_deck(H.t_of(max(-L / 2, ya_ - aft_len * 1.1)), H.t_of(min(L / 2, ya_ + sw * md.get('lead', 0.28)))) + 2.0
            rg.junk(nm, (0, ya_, zy), top, r0, sw, min(md['drop'], zy - req), md.get('lead', 0.28), md.get('battens', 6), _SQ_TEX[jkey], sheet_to)
            flag_tops.append((top + Vector((0, 0, 1.4)), root, top + Vector((0, 0, 1.0))))
            rig.cyl(tuple(top + Vector((0, 0, -0.1))), tuple(top + Vector((0, 0, 1.4))), 0.03, 0.03, SPAR, 5)
        else:
            zy = foot + h * 0.82
            yp = y + (zy - foot) * math.tan(rake) + r0 + 0.12
            lim = 0.55
            reach = md['course'] / 2 * math.sin(lim)
            req = max_deck(H.t_of(yp - reach - 0.3), H.t_of(yp + reach + 0.9)) + max(sp['bulwark'] + 0.6, 2.0)
            drop = min(md['drop'], zy - 0.12 - req)
            tb = H.t_of(yp - md['course'] * 0.45)
            braces = {sx: rail_pt(tb, sx, 0.25) for sx in (-1, 1)}
            sheets = {sx: rail_pt(H.t_of(yp - 2.5), sx, 0.1) for sx in (-1, 1)}
            key = (True, True)
            if cloth in ('mat', 'hide'): key = (cloth,)
            if key not in _SQ_TEX:
                _SQ_TEX[key] = (square_tex('sail_mat', cloth='mat') if cloth == 'mat' else square_tex('sail_hide', cloth='hide') if cloth == 'hide'
                                else square_tex('sail_sq_11', cross=True, bonnet=True, style=XSTYLE))
            cyo, cso = rg.square(md['name'], (0, yp, zy), md['course'], drop, True, top, braces, sheets, _SQ_TEX[key], lim)
            if md.get('top'):
                zt = foot + h * 0.93; zy2 = zt + md['topmast'] * 0.82
                yp2 = y + (zy2 - foot) * math.tan(rake) + r0 + 0.12
                key2 = (False, False)
                if key2 not in _SQ_TEX: _SQ_TEX[key2] = square_tex('sail_sq_00', cross=False, bonnet=False)
                tb2 = H.t_of(yp2 - md['topsail'] * 0.9)
                braces2 = {sx: rail_pt(tb2, sx, 0.3) for sx in (-1, 1)}
                csheets = {sx: Vector((sx * (md['course'] / 2 - 0.2), 0, 0.05)) for sx in (-1, 1)}
                rg.square(md['name'] + 'Top', (0, yp2, zy2), md['topsail'], md['topmast'] * 0.82 - 0.95, False, mast_top, braces2, csheets,
                          _SQ_TEX[key2], lim, sheet_parent=cyo)
            flag_tops.append((mast_top + Vector((0, 0, 1.4)), root, mast_top + Vector((0, 0, 1.0))))
            rig.cyl(tuple(mast_top + Vector((0, 0, -0.1))), tuple(mast_top + Vector((0, 0, 1.4))), 0.03, 0.03, SPAR, 5)
    # bowsprit and spritsail
    if 'bowsprit' in sp:
        bs = sp['bowsprit']; ba = bs['ang']; s0 = Vector((0, bow_y - 1.2, H.sheer(1) - 0.3))
        tip = s0 + Vector((0, math.cos(ba), math.sin(ba))) * bs['len']
        hb.cyl(tuple(s0), tuple(tip), 0.22, 0.1, SPAR, 10)
        rg.line(s0, tip, 0.25, 'sprit')
        sp_pt = s0 + (tip - s0) * 0.78 + Vector((0, 0, -0.25))
        key = (False, False)
        if key not in _SQ_TEX: _SQ_TEX[key] = square_tex('sail_sq_00', cross=False, bonnet=False)
        braces = {sx: rail_pt(0.96, sx, 0.4) for sx in (-1, 1)}
        sheets = {sx: rail_pt(0.92, sx, 0.2) for sx in (-1, 1)}
        # slung from the bowsprit (a sling at the yard's middle, lifts from its arms to the bowsprit end) and braced
        # round with the wind like the other square sails
        syo, _ = rg.square('SqSprit', sp_pt, bs['sprit'], bs['sprit'] * 0.48, False, tip + Vector((0, 0, 0.45)), braces, sheets, _SQ_TEX[key], 0.35)
        above = s0 + (tip - s0) * 0.78
        hb.cyl(tuple(sp_pt + Vector((0, 0, 0.04))), tuple(above), 0.06, 0.06, ROPE, 6)
        hb.torus(tuple(above), 0.24, 0.05, ROPE, 10, 4, rot=(ba - math.pi / 2, 0, 0))
    # flags: big flag and pennant at the tallest masthead, small flags on the others, ensign at the stern
    fmat = material('Flag', img=flag_tex(), rough=1); pmat = material('Pennant', img=pennant_tex(), rough=1)
    def flag_plane(name, w, h, mat, parent, taper=0.0, seg=12, z0=0.0):
        f = MB(); rows = []
        for i in range(seg + 1):
            x = w * i / seg; hh = h * (1 - taper * i / seg)
            rows.append([(x, 0, z0 - hh / 2), (x, 0, z0 + hh / 2)])
        f.grid(rows, 0, uvs=lambda i, j: [(i / seg, j), ((i + 1) / seg, j), ((i + 1) / seg, j + 1), (i / seg, j + 1)])
        return f.build(name, [mat], parent)
    order = sorted(range(len(flag_tops)), key=lambda i: -flag_tops[i][0].z)
    for rank, i in enumerate(order):
        _, parent, local = flag_tops[i]; sc = 0.6 + 0.03 * L
        fp = empty('FlagPole' if rank == 0 else 'FlagPole%d' % rank, tuple(local), parent)
        if rank == 0:
            flag_plane('Flag', 1.6 * sc, 1.0 * sc, fmat, fp); flag_plane('Pennant', 4.0 * sc, 0.25 * sc, pmat, fp, taper=0.85, seg=24, z0=-0.8 * sc)
        else:
            flag_plane('Pennant%d' % rank, 2.6 * sc, 0.22 * sc, pmat, fp, taper=0.85, seg=16)
    ys_e = H.hull_pt(0, 1).y - 0.5
    rig.cyl((0, ys_e, H.sheer(0)), (0, ys_e - 0.05, H.sheer(0) + 2.2), 0.03, 0.03, SPAR, 5)
    ep = empty('EnsignPole', (0, ys_e - 0.05, H.sheer(0) + 1.8), root)
    flag_plane('Ensign', 0.8 + 0.035 * L, 0.5 + 0.022 * L, fmat, ep, seg=10)

    # ---- guns
    gd = sp.get('guns', {})
    def swivel(c, sd):
        pr.cyl(c, c + Vector((0, 0, 0.3)), 0.03, 0.03, IRON, 5)
        pr.torus(c + Vector((0, 0, 0.32)), 0.08, 0.02, IRON, 8, 4, math.pi, rot=(math.pi / 2, 0, 0))
        pr.lathe(c + Vector((-0.38 * sd, 0, 0.36)), [(0.001, 0), (0.08, 0), (0.085, 0.12), (0.075, 0.15), (0.06, 0.8), (0.07, 0.86), (0.07, 0.93), (0.03, 0.93)], BRONZE, 10, rot=(0, math.pi / 2 * sd, 0))
    for sd in (1, -1):
        for k in range(gd.get('swivels', 0)):
            if galley:
                # on a galley the swivels (versos, falconets) ride on the outrigger rail between the oars
                od_ = sp['oars']; tk = od_['t0'] + (od_['t1'] - od_['t0']) * (k + 0.5) / gd['swivels']
                step = (od_['t1'] - od_['t0']) / max(1, od_['n'] - 1)
                tk = od_['t0'] + (round((tk - od_['t0']) / step - 0.5) + 0.5) * step     # halfway between two oars
                c = Vector((ap * sd, H.y(tk), zap + 0.05)); swivel(c, sd)
                continue
            t = 0.28 + k * 0.5 / max(1, gd.get('swivels', 1))
            zs_ = H.sheer(t); c = Vector(((H.edge_x(t, zs_) - 0.02) * sd, H.hull_pt(t, 1).y, zs_ + 0.08)); swivel(c, sd)
    def carriage_gun(x, y, z, sd, size=1.0):
        pr.box((x - sd * 0.1, y, z + 0.22 * size), (0.75 * size, 0.6 * size, 0.3 * size), DARK)
        for yy in (-0.22, 0.22):
            pr.cyl((x - sd * 0.3 * size, y + yy * size, z + 0.12 * size), (x - sd * 0.3 * size, y + yy * size, z + 0.13 * size), 0.15 * size, 0.15 * size, DARK, 8)
        pr.lathe((x - sd * 0.45 * size, y, z + 0.5 * size), [(0.001, 0), (0.14, 0), (0.15, 0.2), (0.12, 0.3), (0.1, 1.5), (0.12, 1.6), (0.06, 1.62)], BRONZE, 10, scale=(size, size, size), rot=(0, math.pi / 2 * sd, 0))
    if gd.get('ports') or gd.get('lower'):
        for sd in (1, -1):
            for tier, n, zf in (('main', gd.get('ports', 0), lambda t: H.main_deck(t) + 0.45), ('lower', gd.get('lower', 0), lambda t: H.main_deck(t) - 1.0)):
                for k in range(n):
                    t = 0.33 + k * 0.4 / max(1, n - 1) if n > 1 else 0.5
                    zp = zf(t); xe = H.edge_x(t, zp + 0.3); yp = H.y(t)
                    pr.box(((xe + 0.03) * sd, yp, zp), (0.08, 0.62, 0.55), DARK)                      # port frame
                    pr.box(((xe + 0.06) * sd, yp, zp + 0.42), (0.06, 0.6, 0.5), PAINT, (0.0, -0.9 * sd, 0))   # open lid
                    pr.lathe(((xe + 0.4) * sd, yp, zp), [(0.001, 0), (0.1, 0), (0.12, 0.08), (0.09, 0.4), (0.001, 0.4)], BRONZE, 8, rot=(0, -math.pi / 2 * sd, 0))  # muzzle
                    if tier == 'main': carriage_gun((xe - 0.7) * sd, yp, H.main_deck(t), sd)
    if gd.get('bow'):
        # Stage 1.30: the galley's bow battery, as on Mediterranean galleys of c.1500: the big centreline piece (the
        # cannone di corsia) runs out over the spur along the ship's axis, lighter pieces either side of it, all on
        # slide carriages on the forward deck, firing ahead. Each gun is placed as far forward as the narrowing bow
        # lets its carriage fit, with its muzzle just clear of the bow rail.
        n = gd['bow']
        sizes = {1: [0.7], 2: [0.75, 0.75], 3: [0.5, 0.95, 0.5], 4: [0.55, 0.75, 0.75, 0.55], 5: [0.45, 0.65, 1.0, 0.65, 0.45]}[n]
        ts = H.fore[0][0] if H.fore else 0.88
        xs = [0.0] * n                                               # side by side, each with a little room
        h = n // 2
        if n % 2:
            for k in range(h + 1, n): xs[k] = xs[k - 1] + 0.34 * (sizes[k - 1] + sizes[k]) + 0.05
        else:
            xs[h] = 0.34 * sizes[h] + 0.09
            for k in range(h + 1, n): xs[k] = xs[k - 1] + 0.34 * (sizes[k - 1] + sizes[k]) + 0.05
        for k in range(h): xs[k] = -xs[n - 1 - k]
        GUN = [(0.001, 0), (0.15, 0), (0.16, 0.12), (0.15, 0.2), (0.12, 0.3), (0.1, 1.2), (0.09, 1.75), (0.115, 1.8), (0.115, 1.9), (0.07, 1.92)]
        for k in range(n):
            x, size = xs[k], sizes[k]
            lb = 1.92 * size
            half = abs(x) + 0.31 * size + 0.06                        # room the carriage needs either side of the bore
            tc = 0.995                                                # the carriage's middle: as far forward as it fits
            while tc > ts and H.deck_half(tc) < half: tc -= 0.0025
            zd = H.deck_z(tc)
            ym = min(H.y(tc) + 0.7 * lb, H.stem_y(zd + 0.45) + 0.3)   # the muzzle: over the rail, never past the stem
            yb_ = ym - lb                                             # the breech
            if H.t_of(yb_) < ts + 0.005:                              # keep the whole gun on the raised forward deck
                yb_ = H.y(ts + 0.005); ym = yb_ + lb
            zg = H.deck_z(H.t_of(yb_) + 0.002)
            zc = zg + 0.3 * size + 0.12                               # the bore's height
            pr.box((x, yb_ + lb * 0.42, zg + 0.1), (0.62 * size, lb * 0.8, 0.2), DARK)          # the slide
            pr.box((x, yb_ + lb * 0.3, zg + 0.2 + 0.08 * size), (0.5 * size, lb * 0.5, 0.18 * size), WOOD)   # the carriage
            for sx in (-1, 1):                                        # its cheeks
                pr.box((x + sx * 0.23 * size, yb_ + lb * 0.3, zc - 0.05), (0.06, lb * 0.45, 0.3 * size), DARK)
            pr.torus((x, yb_ + lb * 0.42, zc), 0.13 * size + 0.03, 0.025, IRON, 10, 4, rot=(math.pi / 2, 0, 0))   # the capsquare
            pr.lathe((x, yb_, zc), GUN, BRONZE, 12, scale=(size, size, size), rot=(-math.pi / 2, 0, 0))
            pr.lathe((x, yb_ - 0.01, zc), [(0.001, 0), (0.06 * size, 0), (0.06 * size, 0.05), (0.001, 0.12)], BRONZE, 8, rot=(math.pi / 2, 0, 0))  # cascabel
            pr.box((x, yb_ - 0.35, zg + 0.03), (0.3, 0.5, 0.06), WOOD)   # a shot-tub's board / step for the gunner
            print('  bow gun %d: x %.2f size %.2f breech t %.3f muzzle t %.3f z %.2f  carriage fits: %s' % (k, x, size, H.t_of(yb_), H.t_of(ym), zc, H.deck_half(H.t_of(yb_ + 0.3 * lb)) >= half - 0.02))
        # a few round shot racked by the guns
        for sx in (-1, 1):
            xr = sx * min(H.deck_half(ts + 0.02) - 0.15, max(abs(v) for v in xs) + 0.45)
            for j in range(3): pr.lathe((xr, H.y(ts + 0.015) + j * 0.17, H.deck_z(ts + 0.02) + 0.02), [(0.001, 0), (0.07, 0.07), (0.001, 0.14)], IRON, 8)

    # ---- deck furniture
    bprof = [(0.001, 0)] + [(0.3 + 0.06 * math.sin(i / 8 * math.pi), i / 8 * 0.8) for i in range(9)] + [(0.001, 0.8)]
    for kind, t, x in sp.get('props', []):
        y = H.y(t); z = H.deck_z(t); x = max(-H.deck_half(t) + 0.4, min(H.deck_half(t) - 0.4, x))
        if kind == 'barrel':
            pr.lathe((x, y, z), bprof, WOOD, 14)
            for hz in (0.12, 0.4, 0.68): pr.torus((x, y, z + hz), 0.335, 0.02, IRON, 16, 4)
        elif kind == 'crate':
            r = float(rng.uniform(-0.2, 0.2)); pr.box((x, y, z + 0.28), (0.7, 0.7, 0.55), WOOD, (0, 0, r), uv_scale=0.7); pr.box((x, y, z + 0.28), (0.72, 0.06, 0.57), DARK, (0, 0, r))
        elif kind == 'sacks':
            for k in range(3): pr.lathe((x + (k - 1) * 0.35, y + (k % 2) * 0.3, z), [(0.001, 0), (0.28, 0.02), (0.3, 0.2), (0.22, 0.42), (0.08, 0.5), (0.001, 0.5)], CANVAS, 10, scale=(1, 0.8, 1), rot=(0, 0, k))
        elif kind == 'coil':
            pr.torus((x, y, z + 0.06), 0.28, 0.06, ROPE, 18, 6); pr.torus((x, y, z + 0.16), 0.22, 0.055, ROPE, 16, 6)
        elif kind == 'grating':
            w_ = min(1.5, H.deck_half(t) * 0.7); pr.box((0, y, z + 0.11), (w_, 2.0, 0.22), DARK)
            for i in range(-int(w_ / 0.22), int(w_ / 0.22) + 1): pr.box((i * 0.11, y, z + 0.23), (0.04, 1.9, 0.04), WOOD)
            for i in range(-8, 9): pr.box((0, y + i * 0.11, z + 0.24), (w_ - 0.1, 0.04, 0.04), WOOD)
        elif kind == 'windlass':
            w_ = min(1.0, H.deck_half(t) - 0.3)
            pr.cyl((-w_, y, z + 0.45), (w_, y, z + 0.45), 0.2, 0.2, WOOD, 12)
            for xx in (-w_ - 0.05, w_ + 0.05): pr.box((xx, y, z + 0.4), (0.16, 0.4, 0.8), DARK)
        elif kind == 'capstan':
            pr.lathe((x, y, z), [(0.45, 0), (0.45, 0.12), (0.3, 0.18), (0.25, 0.8), (0.4, 0.9), (0.4, 1.05), (0.001, 1.1)], WOOD, 14)
            for k in range(4):
                a = k * math.pi / 4; pr.cyl((x - math.cos(a) * 1.3, y - math.sin(a) * 1.3, z + 0.95), (x + math.cos(a) * 1.3, y + math.sin(a) * 1.3, z + 0.95), 0.04, 0.04, DARK, 5)
        elif kind == 'firebox':
            pr.box((x, y, z + 0.35), (0.9, 0.8, 0.7), DARK); pr.box((x, y, z + 0.72), (0.95, 0.85, 0.06), IRON)
            pr.cyl((x + 0.2, y + 0.2, z + 0.72), (x + 0.2, y + 0.2, z + 1.5), 0.1, 0.08, IRON, 8)
        elif kind == 'binnacle':
            pr.box((x, y, z + 0.45), (0.45, 0.45, 0.9), WOOD); pr.lathe((x, y, z + 0.9), [(0.2, 0), (0.18, 0.18), (0.001, 0.22)], BRONZE, 10)
    if sp.get('boat'):                                                  # the ship's boat upside down on chocks
        tb = 0.6; yb_ = H.y(tb); zb_ = H.deck_z(tb); bl = min(5.0, L * 0.17); bw = min(1.6, B * 0.2)
        pr.lathe((0, yb_, zb_ + 0.5), [(1.0 * math.cos(a), 1.0 * math.sin(a)) for a in np.linspace(0, math.pi / 2, 9)][::-1] + [(0.001, 0)], WOOD, 18, scale=(bw / 2, bl / 2, 0.45))
        for yy in (-bl * 0.3, bl * 0.3): pr.box((0, yb_ + yy, zb_ + 0.25), (bw * 0.9, 0.16, 0.5), DARK)
    # anchors at the bows
    if not galley:
        for sd in (1, -1):
            p = H.hull_pt(0.86, 0.95); c = Vector(((p.x + 0.2) * sd, p.y, p.z - 0.55)); s_ = 0.6 + 0.02 * L
            pr.cyl(c + Vector((0, 0, -0.85 * s_)), c + Vector((0, 0, 0.85 * s_)), 0.05, 0.05, IRON, 6)
            pr.torus(c + Vector((0, 0, -0.85 * s_)), 0.42 * s_, 0.045, IRON, 10, 5, math.pi, rot=(math.pi / 2, math.pi, 0))
            pr.box(c + Vector((0, 0, 0.75 * s_)), (0.08, 1.1 * s_, 0.08), WOOD)

    # ---- steering: rudder on the sternpost, tiller on the stock; whipstaff ships add the vertical lever
    if sp.get('steering') == 'sweep':
        # Stage 1.47: a steering sweep (the Russian 'potes'') over the sternpost, as on the river boats of Novgorod: it
        # swings on a crutch at the stern head; the loom runs forward to the helmsman, the blade trails aft in the water
        pv = Vector((0, H.y(0) + 0.15, H.sheer(0.0) + 0.1))
        Lr = 0.3 * L; tip = Vector((0, -Lr, -0.75 - pv.z))
        rud = MB()
        rud.cyl((0, 0, 0), tip * 0.8, 0.075, 0.065, WOOD, 8)
        bc = tip * 0.9
        rud.box(tuple(bc), (0.07, 0.45 * Lr, 0.55), WOOD)
        rud.box((0, 0, 0), (0.22, 0.22, 0.2), DARK)
        ro = rud.build('Rudder', M, root); ro.location = tuple(pv)
        pr.cyl((0, pv.y, H.deck_z(0.01)), (0, pv.y, pv.z - 0.08), 0.09, 0.08, DARK, 8)          # the crutch post
        TL = sp.get('tiller', 2.0)
        til = MB(); til.cyl((0, 0, 0), (0, TL, 0.3), 0.065, 0.045, WOOD, 8)
        to = til.build('Tiller', M, ro); to.location = (0, 0, 0)
        empty('TillerGrip', (0, TL - 0.08, 0.28), to)
        empty('HelmStand', (0.45, pv.y + TL * 0.9, H.deck_z(H.t_of(pv.y + TL * 0.9))), root)
        hb.build('Hull', M, root); rig.build('Rigging', M, root); pr.build('Props', M, root)
        dp = empty('DeckProfile', (0, 0, 0), root)
        for k in range(int(L / 0.25) + 1):
            t = min(0.995, max(0.005, k * 0.25 / L)); empty('Deck_%03d' % k, (0, H.y(t), H.deck_z(t)), dp)
        for k, (job, t, x, tb, yaw) in enumerate(sp.get('crew', [])):
            def pt(tt, xx):
                xx = max(-H.deck_half(tt) + 0.45, min(H.deck_half(tt) - 0.45, xx)); return (xx, H.y(tt), H.deck_z(tt))
            if tb is None:
                e = empty('Crew_%s_%d' % (job, k), pt(t, x), root); e.rotation_euler = (0, 0, math.radians(yaw))
            else:
                empty('Crew_%s_%d_A' % (job, k), pt(t, x), root); empty('Crew_%s_%d_B' % (job, k), pt(tb, x), root)
        return root
    RAKE = 0.1
    hinge = Vector((0, -L / 2 - 0.12, 0.0))
    rud = MB(); kz = H.keel_z(0)
    whip = sp.get('steering') == 'whipstaff'
    stock_top = (H.main_deck(0.02) + 1.0) if whip else (H.deck_z(0.01) + 1.25)
    wdt = 0.8 + 0.03 * L
    prof = [(0.05, kz + 0.1), (-wdt, kz + 0.1), (-wdt * 0.8, 0.4), (-wdt * 0.38, H.MD), (-0.12, H.MD + 0.4), (0.05, H.MD + 0.4)]
    rb = len(rud.v)
    for x in (-0.08, 0.08):
        for (dy, z) in prof: rud.v.append(Vector((x, dy, z)))
    n = len(prof)
    rud.face([rb + i for i in range(n)], [((dy + 1) / 1.2, (z + 1.6) / 4.5) for dy, z in prof], WOOD, False)
    rud.face([rb + n + i for i in reversed(range(n))], [((prof[i][0] + 1) / 1.2, (prof[i][1] + 1.6) / 4.5) for i in reversed(range(n))], WOOD, False)
    for i in range(n):
        j = (i + 1) % n; rud.face([rb + i, rb + n + i, rb + n + j, rb + j], [(0, 0), (1, 0), (1, 1), (0, 1)], DARK, False)
    for z in np.linspace(kz * 0.7, H.MD * 0.7, 3):
        for x in (-0.09, 0.09): rud.box((x, -0.35, z), (0.02, 0.7, 0.1), IRON)
    rud.cyl((0, 0, H.MD + 0.3), (0, 0, stock_top), 0.11, 0.1, DARK, 10)
    rud.box((0, 0, stock_top - 0.05), (0.26, 0.26, 0.16), DARK)
    ro = rud.build('Rudder', M, root); ro.location = tuple(hinge); ro.rotation_euler = (RAKE, 0, 0)
    til = MB(); TL = sp.get('tiller', 2.5) if not whip else 3.0
    til.box((0, 0.1, 0), (0.12, 0.3, 0.14), DARK)
    til.lathe((0, 0.15, 0), [(0.075, 0), (0.07, TL * 0.3), (0.055, TL * 0.7), (0.045, TL - 0.15), (0.05, TL - 0.1), (0.035, TL)], WOOD, 8, rot=(-math.pi / 2 - 0.06, 0, 0))
    to = til.build('Tiller', M, ro); to.location = (0, 0, stock_top - 0.12); to.rotation_euler = (-RAKE, 0, 0)
    g = empty('TillerGrip', (0, TL - 0.05, -0.17), to)                  # where the helmsman's hands go
    if whip:
        # the whipstaff: a vertical lever through the half-deck, worked from above; Godot tilts it with the rudder
        tw = H.aft[-1][0] + 0.012 + 1.25 / L; yw = H.y(tw); zw = H.deck_z(tw)
        wh = MB(); wh.cyl((0, 0, -0.3), (0, 0, 1.45), 0.05, 0.04, WOOD, 8); wh.lathe((0, 0, 1.4), [(0.05, 0), (0.06, 0.1), (0.001, 0.16)], DARK, 8)
        pr.box((0, yw, zw + 0.06), (0.5, 0.5, 0.12), DARK); pr.torus((0, yw, zw + 0.14), 0.12, 0.03, IRON, 10, 4)
        we = empty('Whipstaff', (0, yw, zw), root); wh.build('WhipstaffMesh', M, we)
        empty('HelmStand', (0, yw - 0.6, zw), root)
    else:
        empty('HelmStand', (0.45, hinge.y + TL * 0.95, H.deck_z(0.01)), root)

    hb.build('Hull', M, root); rig.build('Rigging', M, root); pr.build('Props', M, root)

    # ---- deck height profile (Godot's crew walk on it): one marker every 0.25 m along the centreline
    dp = empty('DeckProfile', (0, 0, 0), root)
    for k in range(int(L / 0.25) + 1):
        t = min(0.995, max(0.005, k * 0.25 / L)); empty('Deck_%03d' % k, (0, H.y(t), H.deck_z(t)), dp)

    # ---- crew stations
    for k, (job, t, x, tb, yaw) in enumerate(sp.get('crew', [])):
        def pt(tt, xx):
            xx = max(-H.deck_half(tt) + 0.45, min(H.deck_half(tt) - 0.45, xx)); return (xx, H.y(tt), H.deck_z(tt))
        if tb is None:
            e = empty('Crew_%s_%d' % (job, k), pt(t, x), root); e.rotation_euler = (0, 0, math.radians(yaw))
        else:
            empty('Crew_%s_%d_A' % (job, k), pt(t, x), root); empty('Crew_%s_%d_B' % (job, k), pt(tb, x), root)
    return root


_SQ_TEX = {}
XSTYLE = 'christ'


def preview(path, sp):
    scn = bpy.context.scene; L = sp['L']; Hm = max([m['h'] + m.get('topmast', 0) for m in sp['masts']] or [2.0])
    tgt = Vector((0, 0, Hm * 0.38))
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); scn.collection.objects.link(cam); scn.camera = cam
    cam.data.lens = 35
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 3; sun.rotation_euler = (0.7, 0.2, 2.2); scn.collection.objects.link(sun)
    w = bpy.data.worlds.new('W'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.55, 0.72, 0.9, 1); scn.world = w
    sea = MB(); sea.box((0, 0, -0.02), (L * 6, L * 6, 0.02), 0); sea.build('Sea', [material('SeaP', (0.05, 0.2, 0.3), rough=0.3)])
    man = MB(); man.cyl((0, 0, 0), (0, 0, 1.7), 0.22, 0.2, 0); man.build('Scale', [material('ManP', (0.9, 0.2, 0.1))]).location = (0.6, 0, Hull(sp).deck_z(0.5))
    scn.render.engine = 'CYCLES'; scn.cycles.samples = 12; scn.cycles.device = 'CPU'
    scn.render.resolution_x, scn.render.resolution_y = 1000, 640
    d = max(L * 1.55, Hm * 2.1)
    for tag, dirv in (('', Vector((0.8, 0.55, 0.3))), ('_b', Vector((-0.75, -0.6, 0.45)))):
        cam.location = tgt + dirv.normalized() * d
        cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
        scn.render.filepath = path.replace('.png', tag + '.png'); bpy.ops.render.render(write_still=True)


HD_SHIPS = ('santisimaTrinidad', 'galleass', 'barca', 'barinel', 'crayer', 'balinger', 'barque', 'pinasse', 'buss', 'caravelaRedonda', 'naveLatina', 'nau', 'bark', 'nef', 'hulk', 'cog', 'marciliana', 'caramoussal', 'galleon', 'greatShip', 'carraque', 'bergantim', 'fusta', 'fragata', 'feluca', 'caique', 'galiot', 'galley', 'bastarda', 'galeaGrossa', 'tarida',
            'knarr', 'birlinn', 'koch', 'lodya', 'ushkuy', 'shnyaka', 'skuta', 'femboring', 'itaomachip',
            'sambuk', 'mtepe', 'dhoni', 'parao', 'djerm', 'lancaran', 'jong', 'ghe', 'korakora', 'karakoa', 'balangay', 'wangkang', 'fuchuan', 'shachuan', 'maengseon', 'jounseon', 'kenminsen', 'sekibune', 'kobaya',
            'tongiaki', 'kaulua', 'proa', 'lakatoi', 'wakataua', 'masawa', 'balsa', 'tomoko', 'tomol', 'tluu', 'acalli', 'canoa', 'chem', 'twincanoe', 'igara', 'birchbark', 'mishoon', 'barkcanoe', 'dalca', 'wampo', 'piragua')            # Stage 1.94: these are built by build_ship_hd.py, from their lines here
if __name__ == '__main__':
    os.makedirs(OUTDIR, exist_ok=True)
    for key, sp in SPECS.items():
        if key in HD_SHIPS or (ONLY and key not in ONLY): continue
        build(key, sp)
        export_glb(os.path.join(OUTDIR, key + '.glb'))
        if PREVIEW:
            os.makedirs(PREVIEW, exist_ok=True); preview(os.path.join(PREVIEW, key + '.png'), sp)
        print('BUILT', key)
