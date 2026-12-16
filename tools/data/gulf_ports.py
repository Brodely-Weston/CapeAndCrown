"""
Stage 1.56: the Gulf of Mexico, Yucatan and the Caribbean coast of Central America in 1502.

    python tools/data/gulf_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Edits tools/terrain/ports_src.json (idempotent).

Briefly. No European had yet set foot on these shores. In 1502 Columbus, on his fourth voyage with four caravels,
met off the island of Guanaja (30 July) a Maya trading canoe "as long as a galley", eight feet wide, with twenty-five
paddlers and a palm-thatched cabin amidships, laden with cotton cloth, copper bells and axes, obsidian-edged swords,
cacao and maize beer; he then coasted Honduras (Punta Caxinas), the Mosquito Coast and Veragua, where the gold of
the Quibian's country drew him to found Belen (1503) before the Guaymi drove him out. Yucatan itself was first seen by
Spaniards in 1517 (Cordoba at Ecab and Champoton), the Gulf coast in 1518-19 (Grijalva, then Cortes at Cozumel,
Potonchan, Cempoala).

- Yucatan: since Mayapan fell (c. 1441) the peninsula was split into some sixteen provinces (kuchkabal). On the coast:
  Ecab in the north-east (its town, the Spaniards' "Gran Cairo", and walled Zama -- Tulum -- on its cliff), the island
  of Cuzamil (Cozumel) and its shrine of Ix Chel, goal of pilgrims from all Yucatan; Chactemal (Chetumal) on its bay,
  cacao and the canoe route south to Honduras; and on the west coast Ah Kin Pech (Campeche) and Chakan Putum (Champoton)
  of the Couoh lords. Their sea trade ran right round the peninsula in great canoes (chem), from the Gulf to Honduras.
- The Chontal (Putun) Maya of Tabasco: Xicalango on the Laguna de Terminos, where Aztec merchants (pochteca) met Maya
  traders -- the greatest market of the Gulf -- and Potonchan at the Grijalva's mouth.
- Coatzacualco at the mouth of its river, never conquered by the Aztecs (Malinche's homeland was near).
- The Totonac of Cempoala, its plastered buildings shining so white that Cortes's men took them for silver, and the
  hill town of Quiahuiztlan; tributaries of the Aztecs since the 1460s, and resentful of it. Vanilla is theirs.
- Tochpan (Tuxpan), an Aztec tributary province on the Gulf, with its own Aztec garrison.
- The Huastec (Teenek) of the Panuco and the Tamiahua lagoon, cotton weavers, half conquered by Ahuitzotl.
- Florida's Gulf coast: the Calusa, a kingdom of fishers without farming, ruled from Calos (Mound Key, Estero Bay),
  their canoes reaching Cuba and the Keys (Matecumbe); and their northern neighbours of Tampa Bay, the Tocobaga.
- The Bay of Honduras: the Pech (Paya) of the Bay Islands -- Guanaja -- and the coast by Punta Caxinas (Trujillo).
- Veragua: the Guaymi (Ngabe) chiefdoms of the Quibian on the Veragua river, gold workers, and Cerebaro on the great
  lagoon of Chiriqui (Bocas del Toro), where Columbus traded for gold discs in October 1502.

Flags: none of these peoples flew flags -- stand-in banners (tools/flags/build_flags.py, gulf()).
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

MAYA = ["rowboat", "chem"]
GULF = ["rowboat", "acalli"]
YARDS = {"Ecab": MAYA, "Cozumel": MAYA, "Chetumal": MAYA, "Champoton": MAYA, "Campeche": MAYA, "Chontal": MAYA,
         "Coatzacualco": GULF, "Totonac": GULF, "Aztec": GULF, "Huastec": GULF,
         "Calusa": ["rowboat", "twincanoe"], "Tocobaga": ["rowboat", "twincanoe"],
         "Pech": ["rowboat", "canoa"], "Veragua": ["rowboat", "acalli"]}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---------------------------------------------------------------- Yucatan
    "ecab": ("Ecab", "Ecab", -87.158, 21.487, "capital",
        "The chief town of the north-eastern province, by Cape Catoche: stone temples above a town so large the first "
        "Spaniards to see it will call it the Great Cairo."),
    "zama": ("Zama", "Ecab", -87.448, 20.217, "village",
        "A walled town on a cliff above the sea, its temple's lamp guiding canoes through the gap in the reef: the "
        "Spaniards will call it Tulum."),
    "cuzamil": ("Cuzamil", "Cozumel", -86.951, 20.492, "capital",
        "The island of swallows, sacred to Ix Chel: pilgrims cross from all Yucatan to her shrines, and the traders' "
        "canoes put in on their way round the peninsula."),
    "chactemal": ("Chactemal", "Chetumal", -88.309, 18.477, "capital",
        "The town on its bay at the foot of Yucatan, where the cacao groves are, and the canoe road south to Honduras "
        "begins."),
    "campeche": ("Ah Kin Pech", "Campeche", -90.538, 19.861, "capital",
        "A town of three thousand houses on the west coast of Yucatan, its temples painted, its people salt-makers and "
        "fishers."),
    "champoton": ("Chakan Putum", "Champoton", -90.72, 19.35, "capital",
        "The Couoh lords' town at a river mouth, its warriors the fiercest on the coast; Moch Couoh's men will "
        "drive off the first Spaniards to land."),
    # ---------------------------------------------------------------- Tabasco and the Gulf coast
    "xicalango": ("Xicalango", "Chontal", -91.746, 18.677, "port",
        "The great market of the Gulf on the Laguna de Terminos, where Aztec merchants and Maya traders meet: cacao, "
        "cloth, feathers, obsidian, slaves and salt change hands."),
    "potonchan": ("Potonchan", "Chontal", -92.642, 18.607, "capital",
        "The Chontal Maya capital at the mouth of the Grijalva, among cacao groves and rivers, its people traders by "
        "canoe."),
    "coatzacualco": ("Coatzacualco", "Coatzacualco", -94.42, 18.14, "capital",
        "A lordship at the mouth of the river of the serpent's sanctuary, never conquered by the Aztecs; rubber and "
        "cacao from the forests behind."),
    "cempoala": ("Cempoala", "Totonac", -96.33, 19.45, "capital",
        "The Totonac capital among gardens and canals, its plastered temples so white they shine like silver; the "
        "Aztecs' tax collectors are hated here. Vanilla, cotton and cloth."),
    "quiahuiztlan": ("Quiahuiztlan", "Totonac", -96.42, 19.66, "village",
        "A Totonac hill town over the sea, its tombs like little temples."),
    "tochpan": ("Tochpan", "Aztec", -97.32, 20.992, "port",
        "The Aztecs' tribute province on the Gulf, at the Tuxpan's mouth: cotton mantles, chillies and feathers go up "
        "to Tenochtitlan."),
    "tamiahua": ("Tamiahua", "Huastec", -97.462, 21.273, "village",
        "A Huastec fishing town on its long lagoon behind the sand bars."),
    "panuco": ("Panuco", "Huastec", -97.799, 22.245, "capital",
        "The Huastec country at the mouth of the Panuco: round temples, weavers of fine cotton, and lords who still "
        "hold out against the Aztecs."),
    # ---------------------------------------------------------------- Florida's Gulf coast
    "calos": ("Calos", "Calusa", -81.85, 26.42, "capital",
        "The Calusa king's island town of shell mounds and canals in Estero Bay, capital of a fishing kingdom that "
        "takes tribute from all south Florida."),
    "matecumbe": ("Matecumbe", "Calusa", -80.65, 24.93, "village",
        "An island town of the Keys under the Calusa, its canoes crossing to Cuba."),
    "tocobaga": ("Tocobaga", "Tocobaga", -82.69, 27.98, "capital",
        "The chief's town on its temple mound at the head of Tampa Bay, rival of the Calusa."),
    # ---------------------------------------------------------------- Honduras and Veragua
    "guanaja": ("Guanaja", "Pech", -85.89, 16.472, "capital",
        "The pine-covered island off Honduras where the Maya trading canoes put in on their way south."),
    "caxinas": ("Caxinas", "Pech", -85.993, 15.912, "village",
        "The point of the Honduras coast where Columbus will land in August 1502, among Pech villages and palms."),
    "veragua": ("Veragua", "Veragua", -81.153, 8.783, "capital",
        "The Quibian's country on the Veragua river, where the Guaymi wash gold from the streams and wear it in great "
        "discs; Columbus will try to found a town here and be driven out."),
    "cerebaro": ("Cerebaro", "Veragua", -82.243, 9.188, "village",
        "The great lagoon of Chiriqui, its islands and channels, where gold discs are traded for hawks' bells."),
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
    print('ports_src.json: %d ports (%d in the Gulf, Yucatan and Central America)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
