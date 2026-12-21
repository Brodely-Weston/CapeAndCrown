"""
Stage 1.68: the far south of South America in 1502 -- the Rio de la Plata, Patagonia, Tierra del Fuego and Chile south
of the Inca frontier.

    python tools/data/far_south_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Edits tools/terrain/ports_src.json (idempotent).

Briefly. No European had seen any of this coast. Amerigo Vespucci's Portuguese voyage of 1501-02 ran down Brazil and
perhaps on into the South Atlantic; Solis would find the Rio de la Plata in 1516 (and be killed on its shore), Magellan
the strait in 1520, wintering at San Julian among the "Patagones"; Valdivia would found his city at Ainil in 1552. The
Inca held Chile to about the Maipo, with forts beyond; south of the Maule the Mapuche were never conquered.

- The Rio de la Plata: the Charrua on the north shore (Uruguay), hunters and fishers in dugouts on the great rivers; the
  Guarani of the Parana delta islands (Chandule), canoe-borne farmers; the Querandi on the pampa of the south shore.
- Patagonia: the Tehuelche (Aonikenk in the south), tall guanaco hunters with hide tents -- Magellan's Patagones at San
  Julian -- and the northern Tehuelche of the Chubut ("chupat", clear). No boats.
- Tierra del Fuego: the Selk'nam of the island's plains (Karukinka, "our land"), hunters on foot; the Yaghan of the
  Beagle channel and the islands to Cape Horn, who lived in their bark canoes with a fire in the middle (Ushuaia, "bay
  penetrating westward"; Wulaia on Navarino); the Kawesqar of the western channels, canoe nomads too.
- Chile: the Chono of the Guaitecas islands and the Chonos archipelago, seal and shellfish hunters in their dalcas
  (sewn plank boats); the Huilliche of Chiloe and of Ainil (Valdivia), "a kind of little Venice" of canals and a market
  town; the Mapuche between the Itata and the Tolten, farmers who never bowed to the Inca (Penco, Arauco); in the
  Inca's own lands the Picunche valley of Aliamapu (Valparaiso); and on the desert coast to the north the Chango,
  fishermen on sealskin rafts (Copiapo's bay).

Flags: none of these peoples flew flags -- stand-in banners (tools/flags/build_flags.py, far_south()).
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

BARE = ["rowboat"]
YARDS = {"Charrua": ["rowboat", "igara"], "Guarani": ["rowboat", "igara"], "Querandi": BARE, "Tehuelche": BARE,
         "Selknam": BARE, "Yaghan": ["rowboat", "barkcanoe"], "Kawesqar": ["rowboat", "barkcanoe"],
         "Chono": ["rowboat", "dalca"], "Huilliche": ["rowboat", "dalca", "wampo"], "Mapuche": ["rowboat", "wampo"],
         "Chango": ["rowboat", "balsa"], "Inca": ["rowboat", "balsa"]}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---------------------------------------------------------------- the Rio de la Plata
    "uruguay": ("Uruguay", "Charrua", -57.84, -34.47, "capital",
        "The Charrua's shore where the river of painted birds meets the great silver estuary, their dugouts drawn up "
        "among the reeds and their fishing camps on the islands."),
    "parana_guazu": ("Parana Guazu", "Guarani", -58.55, -34.17, "capital",
        "The Guarani of the delta islands, farmers of maize and manioc in their great thatched houses, at home in their "
        "canoes among a thousand channels."),
    "querandi": ("Querandi", "Querandi", -58.37, -34.6, "capital",
        "A camp of the Querandi, hunters of deer and rhea on the pampa, by a creek on the estuary's southern shore."),
    # ---------------------------------------------------------------- Patagonia
    "chupat": ("Chupat", "Tehuelche", -65.07, -43.32, "village",
        "The clear river's mouth on the dry Patagonian coast, where the northern Tehuelche come down to fish and hunt sea "
        "lions."),
    "aonikenk": ("Aonikenk", "Tehuelche", -67.71, -49.3, "capital",
        "A great bay on the windy steppe where the southern Tehuelche pitch their guanaco-hide tents: tall hunters with "
        "bolas and bows, and the rhea's feathers in their hair."),
    # ---------------------------------------------------------------- Tierra del Fuego
    "karukinka": ("Karukinka", "Selknam", -67.72, -53.79, "capital",
        "The Selk'nam's island, 'our land': at the great river's mouth on its windswept Atlantic plain, where they hunt "
        "the guanaco and gather at low tide."),
    "ushuaia": ("Ushuaia", "Yaghan", -68.3, -54.81, "capital",
        "'The bay that runs westward' on the Beagle channel, under snowy peaks: the Yaghan's beech-bark canoes, each with "
        "its fire, among the shell middens."),
    "wulaia": ("Wulaia", "Yaghan", -68.15, -55.05, "village",
        "A Yaghan cove on Navarino's sheltered western shore, a gathering place among the beech woods."),
    "kawesqar": ("Kawesqar", "Kawesqar", -72.42, -53.69, "capital",
        "Canoe nomads of the western channels, where the strait winds among glaciers and the rain never stops: a "
        "sheltered bay where their bark canoes gather."),
    # ---------------------------------------------------------------- Chile
    "guaitecas": ("Guaitecas", "Chono", -73.74, -43.88, "capital",
        "The Chono's islands at the mouth of the great gulf: seal hunters and shellfish divers in their sewn-plank dalcas."),
    "chiloe": ("Chiloe", "Huilliche", -73.76, -42.48, "village",
        "The Huilliche's great green island of potato fields and fishing weirs, its sheltered inner sea full of dalcas."),
    "ainil": ("Ainil", "Huilliche", -73.25, -39.81, "capital",
        "A market town of canals and wetlands up the Ainil river, 'a kind of little Venice', where the coast's shellfish "
        "meet the valley's maize and beans."),
    "penco": ("Penco", "Mapuche", -72.99, -36.74, "capital",
        "The Mapuche's bay beyond the Inca's reach, among the maize and potato fields of a people who will bow to no one."),
    "arauco": ("Arauco", "Mapuche", -73.32, -37.24, "village",
        "A Mapuche village on its gulf under the coastal hills, fishing in dugout wampos."),
    "aliamapu": ("Aliamapu", "Inca", -71.62, -33.04, "village",
        "A Picunche fishing valley on its bay in the Inca's southern lands, tributary through the governor of Quillota."),
    "copiapo": ("Copiapo", "Chango", -70.82, -27.07, "capital",
        "A bay on the desert coast where the Chango hunt sea lions and fish from rafts of inflated sealskins, and trade "
        "dried fish for the valley's copper."),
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
    print('ports_src.json: %d ports (%d in the far south of South America)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
