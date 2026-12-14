"""
Stage 1.43: South-East Asia, chunks 3 and 4 -- the archipelago as it stood early in 1502. Java's north coast (Demak,
Japara, Tuban, Gresik, and Pasuruan for what was left of Majapahit), Sunda (Sunda Kalapa, Banten), Palembang, Bali,
Brunei (with Maynila, its outpost on Luzon), and further east the Spice Islands (Ternate, Tidore, Banda, Hitu on Ambon)
and the Philippines (Sulu, Cebu, Butuan). China, Japan and Korea stay off the map for now.

    python tools/data/archipelago_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Adds them to tools/terrain/ports_src.json (idempotent). What each makes and wants is in tools/data/build_trade.py.

The archipelago early in 1502, briefly. Majapahit was a shadow, its court at Daha far inland; the trade of Java's north
coast was in the hands of Muslim port lords -- Raden Patah at Demak (with Japara its harbour), the lords of Tuban
(still loyal to the old order, behind their walls) and of Gresik, the great spice mart where the Moluccan cloves and
the Banda nutmeg were gathered for Malacca. Pasuruan and Blambangan, further east, held to the Hindu kings. West Java
was the Hindu kingdom of Sunda, ruled from Pakuan inland and trading pepper through Sunda Kalapa and Banten. Palembang,
up the Musi, lived on its old name and its river trade. Bali was the Gelgel kingdom's. Brunei under Sultan Bolkiah was
at its height: about 1500 it had made Maynila on Luzon its own, beside the old lakans of Tondo. In the Moluccas the
sultans of Ternate (Bayanullah) and Tidore ruled the only clove islands in the world and fought each other for them;
the Banda islands, the only home of the nutmeg, were run by their merchant elders (orang kaya); Hitu on Ambon was
their ally. To the north the sultanate of Sulu had stood some fifty years, and the Visayan rajahnates of Cebu and Butuan
traded gold with the Chinese junks.

Flags (tools/flags/build_flags.py): Bali flies the black-and-white poleng check; Majapahit's banner is the Surya
Majapahit, the dynasty's eight-rayed sun (the field is ours); the others are placeholders -- we know of no record of
what they flew.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

JAVA = {"capital": ["rowboat", "lancaran", "jong"], "port": ["rowboat", "lancaran", "jong"], "village": ["rowboat", "lancaran"]}
PHIL = {"capital": ["rowboat", "balangay", "karakoa"], "port": ["rowboat", "balangay", "karakoa"], "village": ["rowboat", "balangay"]}
MOLUCCA = {"capital": ["rowboat", "lancaran", "korakora"], "port": ["rowboat", "lancaran", "korakora"], "village": ["rowboat", "korakora"]}
YARDS = {"Demak": JAVA, "Tuban": JAVA, "Gresik": JAVA, "Majapahit": JAVA, "Sunda": JAVA, "Palembang": JAVA, "Bali": JAVA,
         "Brunei": {"capital": ["rowboat", "lancaran", "jong", "balangay"], "port": ["rowboat", "balangay", "karakoa"]},
         "Sulu": PHIL, "Cebu": PHIL, "Butuan": PHIL, "Ternate": MOLUCCA, "Tidore": MOLUCCA, "Banda": MOLUCCA, "Hitu": MOLUCCA}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---- Java and Sunda
    "kalapa": ("Sunda Kalapa", "Sunda", 106.81, -6.11, "capital",
        "The harbour of the Hindu kingdom of Sunda, whose king rules from Pakuan in the hills: pepper, rice and tamarind."),
    "banten": ("Banten", "Sunda", 106.15, -6.02, "port",
        "Sunda's western pepper port, looking out on the Strait of Sunda."),
    "demak": ("Demak", "Demak", 110.6, -6.84, "capital",
        "Raden Patah's city on the Muria strait, the first of Java's sultanates, with its great timber mosque: rice and "
        "teak, and the rising power of the coast."),
    "japara": ("Japara", "Demak", 110.66, -6.58, "port",
        "Demak's harbour and shipyard, where the jongs of Java are built of teak."),
    "tuban": ("Tuban", "Tuban", 112.05, -6.89, "capital",
        "The old walled port of the Majapahit kings, its lords Muslim now but loyal to the old order: rice and cotton."),
    "gresik": ("Gresik", "Gresik", 112.66, -7.15, "capital",
        "Java's great spice mart, ruled by its merchant lord: the cloves of the Moluccas and the nutmeg of Banda are "
        "gathered here for Malacca."),
    "pasuruan": ("Pasuruan", "Majapahit", 112.9, -7.63, "port",
        "East Java's Hindu port, still holding to Majapahit's kings at Daha."),
    # ---- Sumatra's east, Bali, Borneo
    "palembang": ("Palembang", "Palembang", 104.76, -2.98, "capital",
        "The old seat of Srivijaya up the Musi river, a town of floating houses: rice, honey and beeswax."),
    "gelgel": ("Gelgel", "Bali", 115.4, -8.57, "capital",
        "The Balinese court of the Gelgel kings, heirs of Majapahit's Hindu culture: cotton cloth and rice."),
    "brunei": ("Brunei", "Brunei", 114.98, 4.92, "capital",
        "Sultan Bolkiah's water-town on its bay, the great power of Borneo and the seas north of it: camphor, gold, "
        "and the goods of the China junks."),
    # ---- the Philippines
    "manila": ("Maynila", "Brunei", 120.96, 14.59, "port",
        "Brunei's outpost on Manila Bay, beside the old Tondo of the lakans: gold and beeswax for Chinese porcelain."),
    "cebu": ("Cebu", "Cebu", 123.9, 10.3, "capital",
        "The rajahnate of the Visayas, a busy harbour of the China junks: gold, cotton and beeswax."),
    "butuan": ("Butuan", "Butuan", 125.52, 8.98, "capital",
        "The old gold-working rajahnate of northern Mindanao, home of the balangay."),
    "sulu": ("Jolo", "Sulu", 121.0, 6.06, "capital",
        "The sultanate of Sulu, some fifty years old: pearls and mother-of-pearl, and its trade with China and Brunei."),
    # ---- the Spice Islands
    "ternate": ("Ternate", "Ternate", 127.39, 0.82, "capital",
        "Sultan Bayanullah's island under its volcano, the greatest of the clove kingdoms -- and Tidore's rival."),
    "tidore": ("Tidore", "Tidore", 127.46, 0.61, "capital",
        "The rival clove sultanate across the strait from Ternate."),
    "banda": ("Banda", "Banda", 129.9, -4.52, "port",
        "The nutmeg islands, the only ones in the world, ruled by their merchant elders: nutmeg and mace."),
    "hitu": ("Hitu", "Hitu", 128.2, -3.58, "capital",
        "The Muslim league of Ambon's north coast, ally of Ternate and the Bandanese: cloves."),
}

TERRAIN = {
    "palembang": [{"op": "ramp", "r": 300, "slope": 0.01}],     # the Musi's swamps
    "demak": [{"op": "ramp", "r": 300, "slope": 0.01}],
    "brunei": [{"op": "ramp", "r": 250, "slope": 0.01}],
    # a shelf for the towns on the volcanic islands' flanks
    "ternate": [{"op": "ramp", "r": 70, "slope": 0.06}],
    "tidore": [{"op": "ramp", "r": 65, "slope": 0.06}],
    "banda": [{"op": "ramp", "r": 50, "slope": 0.06}],
}


def main():
    src = json.load(open(SRC))
    keep = [p for p in src if p['id'] not in PORTS]
    for pid, (name, nation, lon, lat, kind, blurb) in PORTS.items():
        yard = YARDS[nation]
        ships = yard.get(kind) or yard.get("port") or yard.get("village")
        q = {"id": pid, "name": name, "nation": nation, "lon": lon, "lat": lat, "blurb": blurb, "sells": [], "demand": {},
             "ships": ships, "big": kind == "capital", "kind": kind}
        if pid in TERRAIN:
            q["terrain"] = TERRAIN[pid]
        keep.append(q)
    json.dump(keep, open(SRC, 'w'), indent=1, ensure_ascii=False)
    print('ports_src.json: %d ports (%d in the archipelago)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
