"""
Stage 1.52: the eastern Pacific about 1502 -- the islands of eastern Polynesia and the Pacific coast of the Americas,
all on the western side of the map's seam (165 W). No European had yet seen any of them: Balboa reached the Pacific at
Panama in 1513, Pizarro's pilot met a Manteno trading raft off Ecuador in 1526.

    python tools/data/east_pacific_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Edits tools/terrain/ports_src.json (idempotent).

Eastern Polynesia, briefly. The long voyages that settled it had mostly ended by 1450; the islands kept in touch with
their neighbours -- the Society Islands with the Tuamotu, the Australs and the Cooks -- while the Marquesas, Mangareva
and above all Rapa Nui went their own ways. Rarotonga's ariki ruled from the districts round the island; the Marquesan
valleys warred with one another; Anaa was the Tuamotu's strongest atoll; Mangareva had cut down its forests; on Rapa Nui
the moai were still being raised, and the Miru line of the ariki mau lived at Anakena.

The Americas' Pacific coast:
- The Haida of Haida Gwaii (Skidegate) and the Makah of Cape Flattery (Ozette), cedar-plank house villages and great
  dugout canoes; the Makah hunted whales.
- The Chumash of the Santa Barbara channel (Syuxtun) and the islands (Limuw, Santa Cruz Island, where the shell-bead money
  was made), and their tomol, the sewn-plank canoe.
- The Isthmus of Tehuantepec, held by the Zapotec king Cosijoeza against the Aztecs; Xoconochco, the cacao coast the
  Aztecs had just conquered under Ahuitzotl.
- The Cueva chiefdoms of the Isthmus of Panama: Nata, and the cacique of the Pearl Islands (Terarequi).
- The Manteno-Huancavilca of the Ecuadorian coast, the raft traders of the spondylus shell (Jocay, Salango) and the
  island lords of Puna.
- Tawantinsuyu, the Inca Empire under Huayna Capac: Tumbes, the Inca port on the north coast; Chan Chan, the Chimu
  capital conquered c. 1470; Pachacamac, the great oracle; Chincha, whose six thousand merchants sailed balsa rafts north
  for spondylus; Arica; Coquimbo in the south.

Flags: none of these peoples flew flags (the Inca's "rainbow flag" is a 20th-century invention) -- stand-in banners
(tools/flags/build_flags.py, east_pacific()).
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

POLY = ["rowboat", "tongiaki"]
YARDS = {"Rarotonga": POLY, "Marquesas": POLY, "Tuamotu": POLY, "Mangareva": POLY, "Rapa Nui": ["rowboat", "proa"],
         "Haida": ["rowboat", "tluu"], "Makah": ["rowboat", "tluu"], "Chumash": ["rowboat", "tomol"],
         "Zapotec": ["rowboat", "acalli"], "Aztec": ["rowboat", "acalli"], "Cueva": ["rowboat", "acalli"],
         "Manteno": ["rowboat", "balsa"], "Inca": ["rowboat", "balsa"]}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---------------------------------------------------------------- eastern Polynesia
    "avarua": ("Avarua", "Rarotonga", -159.78, -21.2, "capital",
        "Rarotonga's north shore, under the island's jagged green peaks, where the ariki's road runs round the island."),
    "anaa": ("Anaa", "Tuamotu", -145.5, -17.35, "capital",
        "The strongest of the Tuamotu atolls, its warriors feared across the Low Islands; pearl shell from the lagoons."),
    "taiohae": ("Taiohae", "Marquesas", -140.1, -8.92, "capital",
        "A deep bay on Nuku Hiva, its valleys walled by cliffs, each valley's tribe at war with the next."),
    "atuona": ("Atuona", "Marquesas", -139.03, -9.8, "village",
        "A valley of Hiva Oa under Mount Temetiu, its stone platforms carved with tiki."),
    "rikitea": ("Rikitea", "Mangareva", -134.97, -23.12, "capital",
        "The chief village of Mangareva, in a lagoon rich in pearl shell, its hills cleared of their old forests."),
    "anakena": ("Anakena", "Rapa Nui", -109.32, -27.08, "port",
        "The white beach where Hotu Matu'a landed and the Miru kings live, under a row of moai facing inland."),
    # ---------------------------------------------------------------- the north-west coast and California
    "skidegate": ("Skidegate", "Haida", -131.97, 53.27, "capital",
        "A Haida town of great cedar-plank houses and carved poles, on the inlet between the islands of Haida Gwaii."),
    "ozette": ("Ozette", "Makah", -124.71, 48.16, "port",
        "The Makah whaling village at the cape, its long houses of cedar on the beach behind the reefs."),
    "syuxtun": ("Syuxtun", "Chumash", -119.7, 34.41, "capital",
        "A Chumash town on the Santa Barbara channel, its domed houses of tule on the shore and tomols on the beach."),
    "limuw": ("Limuw", "Chumash", -119.72, 34.03, "village",
        "Santa Cruz Island, where the Chumash drill the olivella-shell beads that are money along the whole coast."),
    # ---------------------------------------------------------------- Mesoamerica and the Isthmus
    "tehuantepec": ("Tehuantepec", "Zapotec", -95.19, 16.16, "capital",
        "The Zapotec kingdom on the isthmus, its king Cosijoeza holding the fortress of Guiengola against the Aztecs."),
    "xoconochco": ("Xoconochco", "Aztec", -92.39, 14.66, "port",
        "The cacao coast, newly conquered by the Aztecs: cacao, quetzal plumes and jaguar skins go up to Tenochtitlan."),
    "nata": ("Nata", "Cueva", -80.46, 8.17, "capital",
        "A Cueva chiefdom on the bay of Parita, rich in maize fields and in the gold of the hills."),
    "terarequi": ("Terarequi", "Cueva", -78.96, 8.41, "village",
        "The Pearl Islands' chief island, whose cacique's divers bring up the finest pearls of the coast."),
    # ---------------------------------------------------------------- Ecuador and Tawantinsuyu
    "jocay": ("Jocay", "Manteno", -80.72, -0.94, "capital",
        "The Manteno lords' town on its bay, among stone seats carved for chiefs; balsa rafts for the spondylus trade."),
    "salango": ("Salango", "Manteno", -80.83, -1.59, "village",
        "A Manteno shrine and port, where the divers go down for the red spondylus shell."),
    "puna": ("Puna", "Manteno", -80.17, -2.73, "village",
        "The island at the mouth of the Guayas, its lords enemies of Tumbes across the gulf; balsa logs from the river."),
    "tumbes": ("Tumbes", "Inca", -80.49, -3.53, "port",
        "The Inca's northernmost port, with a fortress, a temple of the Sun and a house of the chosen women."),
    "chanchan": ("Chan Chan", "Inca", -79.08, -8.12, "port",
        "The vast adobe city of the Chimu kings, conquered by the Inca a generation ago; its smiths now work for Cuzco."),
    "pachacamac": ("Pachacamac", "Inca", -76.91, -12.27, "capital",
        "The oracle of the creator god on its pyramids above the sea, to which pilgrims come from the whole empire."),
    "chincha": ("Chincha", "Inca", -76.21, -13.44, "port",
        "The rich valley whose lord's merchants sail north for spondylus and trade up into the highlands to Cuzco."),
    "arica": ("Arica", "Inca", -70.34, -18.48, "village",
        "A fishing town under its headland, at the foot of the road up to Lake Titicaca."),
    "coquimbo": ("Coquimbo", "Inca", -71.34, -29.95, "village",
        "A bay of the empire's far south, where copper comes down from the mines of the hills."),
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
    print('ports_src.json: %d ports (%d in the eastern Pacific)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
