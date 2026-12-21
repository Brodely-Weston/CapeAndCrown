"""Stage 1.69: the world's great lakes as they were c. 1502 -> tools/terrain/lakes.json (lon/lat rings).

Until now the land was solid from coast to coast: the Caspian, the Great Lakes, Baikal, Victoria and the rest were
missing. They are taken from Natural Earth's 1:50 m lakes (public domain; download ne_50m_lakes.geojson and pass its
path), with what 1502 did not have left out -- every reservoir (and a few modern ones Natural Earth calls lakes), the
Australian salt pans that are dry most years, the IJsselmeer (in 1502 the Zuiderzee, already open sea on this map) and
the Sivash and Laguna Madre (sea lagoons) -- and what has changed since put back by hand: the Aral Sea whole (its
shoreline of the 1950s, before it was drained), Lake Chad at its size before the droughts of the 1970s, and the lakes
of the Valley of Mexico round Tenochtitlan. The Caspian is the hole Natural Earth's land leaves round it. Lakes north
of 70 N (frozen most of the year, under the pack-ice region) are left as land.

    python3 tools/terrain/lakes.py /path/to/ne_50m_lakes.geojson
"""
import json, os, sys
from shapely.geometry import shape, Polygon

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'lakes.json')
MIN_AREA = 0.1            # square degrees (about 470 m across on this map)
SKIP = {'Mälaren',          # (in 1502 barely above the sea and all but a bay of it; drawn so round Stockholm already)
        'IJsselmeer', 'Syvash', 'Lago Madre', 'Lake Tharthar', 'Razzaza Lake', 'Cabonga Reservoir', 'Sarygamysh Köli',
        'North Aral Sea', 'South Aral Sea', 'Lake Chad', 'Lake Eyre North', 'Lake Eyre South', 'Lake Torrens',
        'Lake Gairdner', 'Lake Frome', 'Lake Mackay', 'Lake Barlee', 'Lake Disappointment'}
HAND = {
    # the Aral Sea of the 1950s (some 68 000 sq km)
    'Aral Sea': [(58.25, 45.95), (58.7, 46.35), (59.3, 46.55), (59.9, 46.75), (60.6, 46.85), (61.25, 46.95), (61.75, 46.7),
                 (61.6, 46.35), (61.2, 46.2), (61.0, 45.95), (61.4, 45.6), (61.85, 45.2), (61.9, 44.7), (61.6, 44.25),
                 (61.1, 43.9), (60.5, 43.75), (59.9, 43.55), (59.35, 43.7), (58.9, 43.95), (58.35, 44.3), (58.2, 44.9),
                 (58.25, 45.4)],
    # Lake Chad of the 1960s (some 22 000 sq km)
    'Lake Chad': [(13.3, 13.45), (13.55, 13.85), (13.95, 14.05), (14.4, 14.0), (14.75, 13.75), (15.0, 13.3), (14.9, 12.95),
                  (14.55, 12.72), (14.1, 12.7), (13.65, 12.9), (13.38, 13.15)],
    # the lakes of the Valley of Mexico (Texcoco with Xochimilco and Chalco to the south), some 2 000 sq km
    'Lake Texcoco': [(-99.16, 19.62), (-99.02, 19.66), (-98.93, 19.55), (-98.93, 19.42), (-98.85, 19.30), (-98.9, 19.22),
                     (-99.1, 19.24), (-99.17, 19.30), (-99.13, 19.40), (-99.16, 19.50)],
}


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else '/tmp/ne/ne_50m_lakes.geojson'
    out = []
    for f in json.load(open(src))['features']:
        p = f['properties']
        if p.get('featurecla') == 'Reservoir' or str(p.get('name')) in SKIP:
            continue
        g = shape(f['geometry'])
        for poly in (g.geoms if hasattr(g, 'geoms') else [g]):
            if poly.area < MIN_AREA or poly.centroid.y > 70.0:
                continue
            out.append({'name': str(p.get('name') or 'Lake'), 'pts': [[round(x, 4), round(y, 4)] for x, y in poly.exterior.coords[:-1]]})
    for name, pts in HAND.items():
        out.append({'name': name, 'pts': [list(xy) for xy in pts]})
    # the Caspian: the hole in Natural Earth's land
    ne = json.load(open(os.path.join(HERE, 'ne_east.json')))
    for r in ne['polys']:
        if isinstance(r, dict) and Polygon(r['pts']).area > 30.0:
            out.append({'name': 'Caspian Sea', 'pts': [[round(x, 4), round(y, 4)] for x, y in r['pts'][:-1]]})
    names = sorted(set(o['name'] for o in out))
    json.dump({'source': 'Natural Earth 1:50m lakes (public domain), less reservoirs and modern changes; see lakes.py',
               'lakes': out}, open(OUT, 'w'))
    print('lakes.json: %d lakes (%s)' % (len(out), ', '.join(names[:12]) + ' ...'))


if __name__ == '__main__':
    main()
