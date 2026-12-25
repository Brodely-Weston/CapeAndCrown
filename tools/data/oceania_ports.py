"""
Stage 1.50: Oceania as it stood about 1502 -- the island peoples of the Pacific, none of whom any European had yet
seen (Magellan reached Guam in 1521; Tasman, Cook and the rest came long after).

    python tools/data/oceania_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Edits tools/terrain/ports_src.json (idempotent). The map wraps round the globe with its seam at 165 W (Stage 1.51):
longitudes from 180 to 195 are written as lon + 360 (Tonga, Samoa, Lakeba), those further east as ordinary west
longitudes (Hawai'i at -155.6, Ra'iatea at -151.4).

The Pacific about 1500, briefly.
- Tonga: the Tu'i Tonga, sacred paramount of a maritime chiefdom whose reach ran to 'Uvea, Futuna, Samoa and Fiji's
  Lau islands, ruled from Lapaha (Mu'a) on the Fanga'uta lagoon of Tongatapu, among the stone-faced royal tombs (langi);
  about 1470 the 24th Tu'i Tonga gave up the day-to-day rule to a new line, the Tu'i Ha'atakalaua.
- Fiji: many chiefdoms, none paramount; Verata on Viti Levu's east coast was held the senior, and the Lau islands
  (Lakeba) lived half in Tonga's world.
- Samoa: Salamasina, about 1500, the first to hold all four of the great titles (the tafa'ifa), from A'ana (Leulumoega).
- The Society Islands: Opoa on Ra'iatea, the marae Taputapuatea, the religious centre of eastern Polynesia; Tahiti's
  chiefdoms (Papara, the Teva).
- Hawai'i: separate kingdoms on each island. On Hawai'i island 'Umi-a-Liloa (c. 1490-1525) took the rule from his
  half-brother at Waipi'o and later moved to Kona (Kailua); Pi'ilani ruled Maui from Lahaina; O'ahu's chiefs held court
  at Waikiki.
- Aotearoa: the Maori, many iwi and hapu, no state; the pa on the Tamaki isthmus, Turanganui on the east coast; the
  pounamu (greenstone) of the Arahura river on the South Island's west coast, traded the length of both islands.
- Pohnpei: the Saudeleur dynasty and its basalt city Nan Madol (the usual dating has the dynasty fall about 1628;
  a recent study argues earlier). Kosrae: the paramount's stone town of Leluh.
- Guam: the Chamorros (Hagatna), with their latte-stone houses and swift proas.
- Papua: the Motu villages of the Port Moresby coast (Hanuabada) and their hiri voyages -- lakatoi laden with clay
  pots sailing west on the south-east trade to the Gulf of Papua (Orokolo) for sago, home on the north-west monsoon.

Australia (and New Guinea's interior and north coast, New Caledonia, Vanuatu and the Solomons) stay unpeopled on this
map: their peoples had no ports or seafaring trade a ship could call at.

Flags: none of these peoples flew flags; each nation gets a stand-in banner drawn from its own material culture
(tools/flags/build_flags.py, oceania()), marked as such in the patch notes.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

POLY = ["rowboat", "tongiaki"]
YARDS = {"Tonga": POLY, "Fiji": POLY, "Samoa": POLY, "Society Islands": POLY,
         "Hawaii": ["rowboat", "kaulua"], "Maui": ["rowboat", "kaulua"], "Oahu": ["rowboat", "kaulua"],
         "Maori": ["rowboat", "wakataua"], "Pohnpei": ["rowboat", "proa"], "Kosrae": ["rowboat", "proa"],
         "Chamorro": ["rowboat", "proa"], "Motu": ["rowboat", "lakatoi"]}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    "lapaha": ("Lapaha", "Tonga", 184.82, -21.14, "capital",
        "Mu'a on the Fanga'uta lagoon of Tongatapu, the seat of the sacred Tu'i Tonga among the stone-faced royal "
        "tombs; tribute comes in from 'Uvea, Samoa and the Lau islands."),
    "vavau": ("Vava'u", "Tonga", 186.02, -18.65, "village",
        "The northern islands of Tonga, round a deep sheltered harbour among steep green hills."),
    "verata": ("Verata", "Fiji", 178.58, -17.85, "capital",
        "The old chiefdom on Viti Levu's east coast that Fijians hold the senior of all; red parrot feathers, pots "
        "and the great double canoes' hulls."),
    "lakeba": ("Lakeba", "Fiji", 181.17, -18.19, "village",
        "The chief island of the Lau group, half in Tonga's world: Tongan canoes come here for timber and feathers."),
    "leulumoega": ("Leulumoega", "Samoa", 188.12, -13.83, "capital",
        "The seat of A'ana on Upolu, where Salamasina holds all four of Samoa's great titles; fine mats and tapa."),
    "safotulafai": ("Safotulafai", "Samoa", 187.79, -13.68, "village",
        "The meeting ground of the orators of Savai'i, the largest island of Samoa."),
    "opoa": ("Opoa", "Society Islands", -151.42, -16.86, "capital",
        "Ra'iatea's sacred shore and the great marae Taputapuatea, where voyagers from all eastern Polynesia come to "
        "the god 'Oro."),
    "papara": ("Papara", "Society Islands", -149.54, -17.76, "village",
        "The Teva chiefs' district on Tahiti's south coast, under the island's high peaks."),
    "waipio": ("Waipi'o", "Hawaii", -155.57, 20.13, "capital",
        "The royal valley on Hawai'i's windward coast, between cliffs a thousand feet high, where the young 'Umi has "
        "taken the rule."),
    "kailua": ("Kailua", "Hawaii", -156.00, 19.64, "port",
        "The sheltered Kona coast in the lee of Hualalai, its fishponds and royal surf."),
    "lahaina": ("Lahaina", "Maui", -156.68, 20.87, "capital",
        "Pi'ilani's royal seat on Maui's sunny lee shore, with its breadfruit groves and taro patches."),
    "waikiki": ("Waikiki", "Oahu", -157.83, 21.27, "capital",
        "The O'ahu chiefs' court among coconut groves and fishponds by the surf."),
    "tamaki": ("Tamaki", "Maori", 174.8, -36.85, "capital",
        "The narrow isthmus between two harbours, crowned with terraced pa on its volcanic cones: the richest gardens "
        "of Aotearoa."),
    "turanganui": ("Turanganui", "Maori", 178.03, -38.68, "port",
        "The east coast bay where the Horouta and Takitimu canoes landed in the old stories."),
    "arahura": ("Arahura", "Maori", 170.97, -42.71, "village",
        "The river mouth on Te Wai Pounamu's west coast where the greenstone is found, prized from one end of "
        "Aotearoa to the other."),
    "nan_madol": ("Nan Madol", "Pohnpei", 158.31, 6.84, "capital",
        "The Saudeleur kings' city of basalt-log walls built on the reef off Temwen: ninety-odd islets of stone and "
        "canals."),
    "leluh": ("Leluh", "Kosrae", 163.03, 5.33, "capital",
        "The paramount chief's walled town of basalt on its island off Kosrae."),
    "hagatna": ("Hagatna", "Chamorro", 144.74, 13.48, "capital",
        "The Chamorros' chief village on Guam, its houses raised on latte stones, its beach lined with proas."),
    "hanuabada": ("Hanuabada", "Motu", 147.14, -9.47, "capital",
        "The great Motu village built on piles over the water; its women's clay pots go west on the hiri every year."),
    "orokolo": ("Orokolo", "Motu", 145.3, -7.87, "village",
        "A village of the Gulf of Papua at the far end of the hiri, where the lakatoi trade their pots for sago."),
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
    print('ports_src.json: %d ports (%d in Oceania)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
