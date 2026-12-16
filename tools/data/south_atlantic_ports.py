"""
Stage 1.57: Brazil, the Caribbean coast of South America (Tierra Firme), the Azores and St Helena in 1502.

    python tools/data/south_atlantic_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Edits tools/terrain/ports_src.json (idempotent).

Briefly.
- Brazil: Cabral had come ashore at Porto Seguro in April 1500 and claimed the land for Portugal; the expedition of
  1501-02 (Goncalo Coelho, with Amerigo Vespucci aboard) ran the coast south from Cape Sao Roque, naming its capes
  and bays by the saints' days -- the Bay of All Saints (1 November 1501), Rio de Janeiro (1 January 1502), Sao Vicente
  (22 January 1502). In 1502 the Crown leased the trade in brazilwood, the red dyewood that gave the land its name, to
  a consortium of Lisbon merchants under Fernao de Noronha, whose ships loaded logs cut and carried down to the shore
  by the Tupi in exchange for iron tools. There was no Portuguese town yet. The coast belonged to Tupi-speaking
  peoples, villages of great thatched longhouses round a plaza inside a palisade, often at war with one another: the
  Potiguara in the north-east, the Caete of Pernambuco, the Tupinamba of the Bay of All Saints and -- as the Tamoio --
  of Guanabara and Cabo Frio, the Tupiniquim of Porto Seguro and Sao Vicente, the Carijo (Guarani) of the south; and at
  the Amazon's mouth the Arua of Marajo, where Pinzon had entered the "fresh-water sea" in 1500.
- Tierra Firme: Columbus sighted the Paria coast in 1498; since 1499 Spanish licensed voyages (Nino and Guerra, Ojeda,
  Bastidas) had traded and raided along it for the pearls of Margarita and Cubagua, gold, brazilwood and slaves. Ojeda
  named "Venezuela", little Venice, after the Anu's villages on piles in the lagoons of Maracaibo, and in 1502 came
  back to found a short-lived post on the Guajira. The Guaiqueri pearl divers of Margarita (Paraguachoa); the
  Cumanagoto of Cumana by the salt pans of Araya; the Arawak of Trinidad (Iere, "land of the hummingbird"); the
  Caquetio of Coro under their lord Manaure; the Anu of the lake; the Tairona of the Sierra Nevada's coast, whose
  goldwork Bastidas traded for in 1501; and the Kalamari of the bay Bastidas named Cartagena.
- The Azores: Portuguese since the 1430s-40s, peopled by Portuguese and Flemings; Angra on Terceira the islands' chief
  port, where the India fleets put in on the way home; Vila Franca do Campo the chief town of Sao Miguel. Wheat and
  woad (pastel) for Flanders.
- St Helena: found uninhabited by Joao da Nova on 21 May 1502, on his way home from India; a watering place for the
  India fleets, with a chapel built (it is said) from the timbers of a wrecked carrack.

Flags: Portugal's own for the Azores and St Helena; none of the Native peoples flew flags -- stand-in banners
(tools/flags/build_flags.py, south_atlantic()).
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

TUPI = ["rowboat", "igara"]
CANOE = ["rowboat", "canoa"]
YARDS = {"Portugal": ["rowboat", "barca", "bergantim", "lightCaravel", "barinel"],
         "Potiguara": TUPI, "Caete": TUPI, "Tupinamba": TUPI, "Tupiniquim": TUPI, "Carijo": TUPI, "Arua": TUPI,
         "Guaiqueri": CANOE, "Cumanagoto": ["rowboat", "piragua"], "Iere": CANOE, "Caquetio": CANOE, "Anu": CANOE,
         "Tairona": CANOE, "Kalamari": CANOE}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---------------------------------------------------------------- the Azores and St Helena
    "angra": ("Angra", "Portugal", -27.203, 38.66, "port",
        "Terceira's harbour in its bay under Monte Brasil, the Azores' chief port: the India fleets put in here on the "
        "way home, and wheat and woad go out to Lisbon and Flanders."),
    "vila_franca": ("Vila Franca do Campo", "Portugal", -25.43, 37.72, "village",
        "The chief town of Sao Miguel, on the south shore behind its islet, among fields of wheat and woad."),
    "santa_helena": ("Santa Helena", "Portugal", -5.72, -15.93, "village",
        "A steep green island alone in the ocean, found by Joao da Nova this May: fresh water, wild goats and a "
        "chapel for the India fleets on their way home."),
    # ---------------------------------------------------------------- Brazil
    "marajo": ("Marajo", "Arua", -48.555, -0.788, "capital",
        "The Arua's island at the mouth of the Amazon, where the river's fresh water runs far out to sea; Pinzon "
        "came this way in 1500."),
    "acajutibiro": ("Acajutibiro", "Potiguara", -34.95, -6.69, "capital",
        "A Potiguara village of longhouses by the bay of cashew trees, on the coast that runs out to Cape Sao Roque."),
    "pernambuco": ("Pernambuco", "Caete", -34.874, -8.023, "capital",
        "The Caete's coast behind its long reef of stone (paranambuco, 'the sea that breaks'), rich in brazilwood."),
    "kirimure": ("Kirimure", "Tupinamba", -38.489, -12.939, "capital",
        "The great bay the Portuguese named for All Saints, its shores lined with Tupinamba villages, each a ring of "
        "longhouses inside a palisade."),
    "porto_seguro": ("Porto Seguro", "Tupiniquim", -39.07, -16.45, "capital",
        "The safe harbour behind the reef where Cabral's fleet anchored in April 1500 and said the first mass; the "
        "Tupiniquim cut brazilwood for iron tools."),
    "cabo_frio": ("Cabo Frio", "Tupinamba", -42.02, -22.88, "village",
        "The cold cape, where the brazilwood grows thick behind the dunes and the Portuguese ships come to load it."),
    "guanabara": ("Guanabara", "Tupinamba", -43.214, -22.917, "village",
        "The great bay among the sugar-loaf mountains, which the Portuguese took for a river's mouth on the first day "
        "of 1502; the Tupinamba here call themselves Tamoio, 'the grandfathers'."),
    "sao_vicente": ("Sao Vicente", "Tupiniquim", -46.39, -23.97, "village",
        "An island in the mangrove channels below the coastal mountains, named by the Portuguese on St Vincent's day "
        "1502; the trail up to the plateau begins here."),
    "meiembipe": ("Meiembipe", "Carijo", -48.531, -27.585, "capital",
        "The island of the Carijo, the Guarani of the southern coast, farmers of maize and manioc, reputed the "
        "gentlest people of the coast."),
    # ---------------------------------------------------------------- Tierra Firme
    "iere": ("Iere", "Iere", -61.465, 10.6, "capital",
        "The land of the hummingbird -- Trinidad -- its Arawak villages on the shore of the Gulf of Paria, where the "
        "Orinoco's water turns the sea brown."),
    "paraguachoa": ("Paraguachoa", "Guaiqueri", -63.85, 10.98, "capital",
        "Margarita, the island of the Guaiqueri, the pearl divers; Spanish caravels have come for its pearls since "
        "1499."),
    "cumana": ("Cumana", "Cumanagoto", -64.165, 10.445, "capital",
        "The Cumanagoto's river mouth on the Gulf of Cariaco, by the great salt pans of Araya."),
    "coro": ("Coro", "Caquetio", -69.644, 11.465, "capital",
        "The Caquetio country of the great cacique Manaure, among dunes and thorn scrub, whose people trade across to "
        "the islands of Curacao and Aruba."),
    "maracaibo": ("Maracaibo", "Anu", -71.6, 10.68, "capital",
        "The Anu's villages built on piles over the lagoons by the lake: little Venice, Ojeda called it -- Venezuela."),
    "gaira": ("Gaira", "Tairona", -74.193, 11.211, "capital",
        "A Tairona town of round stone-founded houses and stairways on the bay under the snows of the Sierra Nevada; "
        "its goldsmiths' work is the finest of the coast."),
    "calamar": ("Calamar", "Kalamari", -75.519, 10.4, "capital",
        "The town of the Kalamari on the bay Bastidas named Cartagena, in 1501; its people fight with poisoned arrows."),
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
    print('ports_src.json: %d ports (%d in Brazil, Tierra Firme and the South Atlantic islands)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
