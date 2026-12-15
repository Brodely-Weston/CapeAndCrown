"""
Stage 1.53: the Caribbean early in 1502 -- the Taino chiefdoms of the Greater Antilles and the Bahamas, the Kalinago
(Island Caribs) of the Lesser Antilles, and the Spaniards' first colony on Hispaniola.

    python tools/data/caribbean_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Edits tools/terrain/ports_src.json (idempotent).

Briefly. Ten years after Columbus, Spain held only Hispaniola. Santo Domingo, founded on the Ozama's east bank in
1496-98, was the capital; in April 1502 Nicolas de Ovando arrived as governor with thirty ships and 2,500 colonists,
and after the hurricane of that summer rebuilt the town on the west bank in stone; he founded Puerto Plata on the
north coast the same year. Gold washed from the Cibao's rivers by Taino forced labour went home to Seville. Taino
chiefdoms still stood: Xaragua in the west under Anacaona (massacred by Ovando in 1503), Higuey in the east under
Cotubanama (subdued 1504); Boriken (Puerto Rico) under the great cacique Agueybana, Cuba's chiefdoms and Jamaica
(Xaymaca) untouched -- Columbus would be marooned on Jamaica's north coast in 1503-04 -- and the Lucayans of the
Bahamas, Columbus's first landfall. Taino canoes (the word is theirs) carried up to a hundred paddlers. The
Kalinago of Dominica, Guadeloupe and St Vincent raided the Taino islands in their piraguas.

Flags: Castile's own for Santo Domingo; none of the island peoples flew flags -- stand-in banners (tools/flags/
build_flags.py, caribbean()).
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

TAINO = ["rowboat", "canoa"]
YARDS = {"Castile": ["rowboat", "barca", "lightCaravel"], "Xaragua": TAINO, "Higuey": TAINO, "Boriken": TAINO,
         "Cuba": TAINO, "Jamaica": TAINO, "Lucayans": TAINO, "Kalinago": ["rowboat", "piragua"]}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    "santo_domingo": ("Santo Domingo", "Castile", -69.89, 18.44, "port",
        "The Spaniards' capital of the Indies at the mouth of the Ozama, being rebuilt in stone by the new governor "
        "Ovando: gold from the Cibao goes home to Seville, and every ship from Spain brings colonists."),
    "puerto_plata": ("Puerto Plata", "Castile", -70.69, 19.79, "village",
        "Ovando's new harbour town on Hispaniola's north coast, under the mountain the Spaniards call Isabel de Torres."),
    "yaguana": ("Yaguana", "Xaragua", -72.63, 18.52, "capital",
        "The court of Xaragua in the west of Hispaniola, where the cacica Anacaona, poet and dancer, rules her brother's "
        "lands: cotton, cassava and fine wooden seats."),
    "boca_yuma": ("Boca de Yuma", "Higuey", -68.58, 18.37, "capital",
        "The river mouth of Higuey, the eastern chiefdom of Hispaniola, where Cotubanama's people hold out against the "
        "Spaniards."),
    "guaynia": ("Guaynia", "Boriken", -66.75, 17.99, "capital",
        "The south coast of Boriken, seat of the great cacique Agueybana, whose ball courts are ringed with carved stones."),
    "maima": ("Maima", "Jamaica", -77.2, 18.44, "capital",
        "A Taino town on Xaymaca's north shore, a bay where the great canoes of the island put out."),
    "baracoa": ("Baracoa", "Cuba", -74.49, 20.36, "capital",
        "The bay at the eastern end of Cuba, where the Taino of Maisi grow cassava and cotton below the flat-topped mountain."),
    "jagua": ("Jagua", "Cuba", -80.46, 22.11, "village",
        "A sheltered bay on Cuba's south coast, rich in fish, in the chiefdom of Jagua."),
    "guanahani": ("Guanahani", "Lucayans", -74.53, 24.05, "capital",
        "The Lucayan island where Columbus first came ashore in 1492, its people fishers and cotton spinners."),
    "waitukubuli": ("Waitukubuli", "Kalinago", -61.39, 15.3, "capital",
        "Dominica, the Kalinago's mountain stronghold, its rivers in deep forest; their war piraguas raid the Taino islands."),
    "karukera": ("Karukera", "Kalinago", -61.6, 16.0, "village",
        "Guadeloupe, 'the island of beautiful waters', a Kalinago island of villages along the rivers."),
    "hairouna": ("Hairouna", "Kalinago", -61.15, 13.25, "village",
        "St Vincent, the Kalinago's southern island, green and steep under its volcano."),
}

TERRAIN = {}


def main():
    src = json.load(open(SRC))
    keep = [p for p in src if p['id'] not in PORTS]
    for pid, (name, nation, lon, lat, kind, blurb) in PORTS.items():
        q = {"id": pid, "name": name, "nation": nation, "lon": lon, "lat": lat, "blurb": blurb, "sells": [], "demand": {},
             "ships": list(YARDS[nation]), "big": kind == "capital", "kind": kind}
        if pid in TERRAIN:
            q["terrain"] = TERRAIN[pid]
        keep.append(q)
    json.dump(keep, open(SRC, 'w'), indent=1, ensure_ascii=False)
    print('ports_src.json: %d ports (%d in the Caribbean)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
