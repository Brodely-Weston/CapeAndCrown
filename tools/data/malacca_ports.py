"""
Stage 1.37: the sultanate of Malacca as it stood early in 1502 -- its capital on the strait and two of its ports at the
strait's two ends (Kedah in the north, Singapura in the south). The rest of South-East Asia (Sumatra's ports, Siam,
Java, the Spice Islands, China) comes later: the land is on the map, unpeopled.

    python tools/data/malacca_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Adds them to tools/terrain/ports_src.json (idempotent: entries with these ids are replaced). What each makes and
wants is in tools/data/build_trade.py.

Malacca early in 1502, briefly. Founded about 1400 by Parameswara of Singapura, Malacca had become the great market of
the East under Sultan Mahmud Shah: Gujarati, Tamil, Bengali, Javanese, Chinese and Ryukyuan ships met there with the
monsoons, trading the cloves, nutmeg and mace of the Spice Islands, Sumatran pepper and gold, Chinese silk and
porcelain, and the cotton cloth of India. Its bendahara and laksamana kept the strait with fleets of oared lancaran.
Kedah, the rice port at the strait's northern end, and Singapura, the old city at its southern end, owed it
allegiance. No Portuguese had yet seen it (Sequeira came in 1509; Albuquerque took it in 1511).

Its flag is the red swallowtail with a black crescent that the Cantino planisphere of 1502 draws at 'Malaqua'
(tools/flags/build_flags.py).
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

YARDS = {"Malacca": {"capital": ["rowboat", "dhoni", "lancaran", "jong"], "village": ["rowboat", "lancaran"]}}   # (the jong: Stage 1.41)

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    "malacca": ("Malacca", "Malacca", 102.25, 2.19, "capital",
        "Sultan Mahmud Shah's city on the strait, the market of the East: cloves and nutmeg from the Spice Islands, Chinese "
        "silk and porcelain, Sumatran pepper and gold, traded for the cloth of Gujarat and Coromandel. Eighty-four tongues "
        "are spoken in its streets."),
    "kedah": ("Kedah", "Malacca", 100.36, 6.10, "village",
        "Malacca's rice bowl at the northern end of the strait, with tin from the hills behind."),
    "singapura": ("Singapura", "Malacca", 103.85, 1.29, "village",
        "The old island city of Temasek at the strait's southern gate, now a village of the sea people under Malacca."),
}

TERRAIN = {
    "malacca": [{"op": "ramp", "r": 300, "slope": 0.03}],     # the low coast by the Malacca river
}


def main():
    src = json.load(open(SRC))
    keep = [p for p in src if p['id'] not in PORTS]
    for pid, (name, nation, lon, lat, kind, blurb) in PORTS.items():
        yard = YARDS[nation]
        ships = yard.get(kind) or yard.get("village")
        q = {"id": pid, "name": name, "nation": nation, "lon": lon, "lat": lat, "blurb": blurb, "sells": [], "demand": {},
             "ships": ships, "big": kind == "capital", "kind": kind}
        if pid in TERRAIN:
            q["terrain"] = TERRAIN[pid]
        keep.append(q)
    json.dump(keep, open(SRC, 'w'), indent=1, ensure_ascii=False)
    print('ports_src.json: %d ports (%d on the Strait of Malacca)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
