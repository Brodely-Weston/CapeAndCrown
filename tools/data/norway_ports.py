"""
Stage 1.49: Norway as it stood early in 1502 -- its old market towns (kjøpstader) round the Oslofjord and in Bohuslän,
and the Lofoten fishery -- and the realm itself, which now sails under its own colours: Bergen, Stavanger, Nidaros,
Vardø and the Norwegian crown's lands over the sea, the Faroes (Tórshavn) and Iceland (Hafnarfjörður), move from
Denmark to Norway.

    python tools/data/norway_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Edits tools/terrain/ports_src.json (idempotent): adds the new ports and gives the Norwegian ones their nation and yards.

Norway early in 1502, briefly. A kingdom of its own in the union under King Hans of Denmark, governed by Danish and
German nobles from Akershus (Oslo) and Bergenhus; in 1501-02 the Norwegian magnate Knut Alvsson rose against the king
and was killed under safe-conduct in 1502. Bergen's stockfish trade was in the hands of the Hanse's Kontor. The
medieval market towns were Bergen, Oslo, Nidaros, Tønsberg, Stavanger, Skien, Borg (Sarpsborg), and in Bohuslän,
still Norwegian, Marstrand and Konghelle; Vágar in Lofoten, the only medieval town of the north, had faded after 1400,
but the great winter cod fishery off Lofoten went on as before, its fish dried on the racks and shipped south to Bergen.

Flag (tools/flags/build_flags.py): the realm's arms in banner form, a gold crowned lion holding St Olav's axe on red --
the kings of Norway's banner since Eirik Magnusson (1280), flown over Akershus as late as the 1690s.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

NORWAY = {"port": ["rowboat", "femboring", "knarr", "cog", "hulk"], "village": ["rowboat", "femboring", "knarr", "cog"]}
OLD = {"bergen": "port", "stavanger": "village", "trondheim": "port", "vardo": "village", "torshavn": "village", "hafnarfjordur": "village"}
NOFEM = {"torshavn", "hafnarfjordur"}     # the islands' boats are their own; the Nordland boat stays on the coast

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    "oslo": ("Oslo", "Norway", 10.75, 59.9, "port",
        "The bishop's town at the head of the Oslofjord, under the royal castle of Akershus, the seat of the union "
        "king's governors: timber and the eastern valleys' trade."),
    "tonsberg": ("Tønsberg", "Norway", 10.41, 59.27, "village",
        "Norway's oldest town by its own reckoning, under the ruins of King Haakon's castle on the hill."),
    "borg": ("Borg", "Norway", 11.11, 59.28, "village",
        "Sarpsborg, St Olav's town by the great falls of the Glomma, where the eastern valleys' timber comes down."),
    "skien": ("Skien", "Norway", 9.61, 59.21, "village",
        "The market town of Telemark at the head of its river: timber, and iron from the hills."),
    "marstrand": ("Marstrand", "Norway", 11.57, 57.89, "village",
        "Haakon IV's island town off Bohuslän, its harbour busy whenever the herring come to the coast."),
    "vagan": ("Vågan", "Norway", 14.47, 68.2, "village",
        "Vágar in Lofoten, the old market of the north: every winter thousands of fishermen come for the spawning cod, "
        "and the stockfish goes south to Bergen."),
}

TERRAIN = {"oslo": [{"op": "ramp", "r": 280, "slope": 0.012}]}


def main():
    src = json.load(open(SRC))
    keep = [p for p in src if p['id'] not in PORTS]
    for p in keep:
        if p['id'] in OLD:
            p['nation'] = 'Norway'
            yard = list(NORWAY[OLD[p['id']]])
            if p['id'] in NOFEM:
                yard.remove('femboring')
            p['ships'] = yard
    for pid, (name, nation, lon, lat, kind, blurb) in PORTS.items():
        q = {"id": pid, "name": name, "nation": nation, "lon": lon, "lat": lat, "blurb": blurb, "sells": [], "demand": {},
             "ships": list(NORWAY[kind]), "big": kind == "capital", "kind": kind}
        if pid in TERRAIN:
            q["terrain"] = TERRAIN[pid]
        keep.append(q)
    json.dump(keep, open(SRC, 'w'), indent=1, ensure_ascii=False)
    print('ports_src.json: %d ports (%d new in Norway; %d moved to Norway)' % (len(keep), len(PORTS), len(OLD)))


if __name__ == '__main__':
    main()
