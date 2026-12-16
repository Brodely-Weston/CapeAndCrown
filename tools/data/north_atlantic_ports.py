"""
Stage 1.58: the Atlantic coast of North America and Newfoundland in 1502.

    python tools/data/north_atlantic_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Edits tools/terrain/ports_src.json (idempotent).

Briefly. No European lived on this coast. John Cabot had reached the "new found land" from Bristol in 1497 and been
lost the next year; the brothers Gaspar and Miguel Corte-Real, Azoreans of Terceira, sailed for Portugal in 1500-02 --
Gaspar brought back some fifty captives from Newfoundland or Nova Scotia in 1501 and vanished; Miguel went to look for
him in May 1502 and vanished too. In 1501-02 a Bristol syndicate with Azorean partners (the "Company Adventurers to
the New Found Land") sent ships each summer and brought home hawks, eagles and three natives "clothed in beasts'
skins". The great cod fishery had not begun. Verrazzano (1524) and Cartier (1534-35) would be the first to describe
the peoples of the coast and the St Lawrence; the Spaniards would find Florida in 1513.

- Newfoundland: the Beothuk, hunters and fishers who painted themselves with red ochre ("Red Indians") and lived in
  bark-covered conical mamateeks; their summer camps on the north-east coast (Bonavista, by tradition Cabot's landfall).
- The Mi'kmaq of Unama'ki (Cape Breton) and K'jipuktuk (Halifax harbour), sea-going in their high-ended birchbark
  canoes; the Innu at Tadoussac, where the Saguenay meets the St Lawrence -- already a meeting place for trade.
- The St Lawrence Iroquoians: Stadacona (Quebec) under Donnacona, and Hochelaga (Montreal), a palisaded town of some
  fifty longhouses among maize fields, which Cartier would visit in 1535; both gone by 1600.
- The Wabanaki of the Penobscot (Pentagoet); the Wampanoag of Sowams (Pokanoket) and Patuxet (later Plymouth); the
  Lenape of Manahatta; the Algonquians of the Chesapeake (Skicoak) and of Roanoke Island in the Carolina sounds --
  maize farmers in villages of bark- and mat-covered houses, who made wampum from whelk and quahog shell.
- The south: the Guale of the Georgia sea islands, the Timucua chiefdoms of the St Johns (Saturiwa, and Seloy where
  St Augustine would be founded), and the Tequesta at the mouth of the Miami river, tributary to the Calusa.

Flags: none of these peoples flew flags -- stand-in banners (tools/flags/build_flags.py, north_atlantic()).
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

BARK = ["rowboat", "birchbark"]
DUG = ["rowboat", "mishoon"]
YARDS = {"Beothuk": BARK, "Mikmaq": BARK, "Innu": BARK, "Stadacona": BARK, "Hochelaga": BARK, "Wabanaki": BARK,
         "Wampanoag": DUG, "Lenape": DUG, "Chesapeake": DUG, "Roanoke": DUG, "Guale": DUG, "Timucua": DUG,
         "Tequesta": ["rowboat", "twincanoe"]}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---------------------------------------------------------------- Newfoundland and the Gulf of St Lawrence
    "bonavista": ("Bonavista", "Beothuk", -53.116, 48.623, "capital",
        "A cape of the new-found land where the Beothuk come in summer for seals, birds and salmon; John Cabot, they say, "
        "first saw land here in 1497."),
    "unamaki": ("Unama'ki", "Mikmaq", -60.204, 46.177, "capital",
        "Cape Breton, 'the land of fog', the Mi'kmaq's island of lakes and coves, where their council meets."),
    "kjipuktuk": ("K'jipuktuk", "Mikmaq", -63.601, 44.655, "village",
        "The great harbour of the Mi'kmaq's south coast, a summer fishing camp among the spruce."),
    "tadoussac": ("Tadoussac", "Innu", -69.712, 48.21, "capital",
        "Where the dark Saguenay meets the St Lawrence and the whales come up to feed: the Innu meet here every summer "
        "to trade furs and copper."),
    "stadacona": ("Stadacona", "Stadacona", -71.18, 46.788, "capital",
        "Donnacona's town under the great rock where the St Lawrence narrows, among fields of maize, beans and squash."),
    "hochelaga": ("Hochelaga", "Hochelaga", -73.57, 45.5, "capital",
        "A town of some fifty longhouses inside a triple palisade at the foot of the mountain, far up the St Lawrence "
        "among its maize fields."),
    # ---------------------------------------------------------------- New England to the Chesapeake
    "pentagoet": ("Pentagoet", "Wabanaki", -68.774, 44.378, "capital",
        "The Penobscot's mouth among its islands, where the Wabanaki come down from the woods to fish and gather shell."),
    "sowams": ("Sowams", "Wampanoag", -71.27, 41.72, "capital",
        "The Pokanoket sachem's village at the head of the great bay, among cornfields and shell middens."),
    "patuxet": ("Patuxet", "Wampanoag", -70.66, 41.96, "village",
        "A Wampanoag fishing village on its harbour by the cape, among cleared fields of maize."),
    "manahatta": ("Manahatta", "Lenape", -73.978, 40.692, "capital",
        "The island of many hills at the mouth of the great river, where the Lenape fish for oysters and shad."),
    "skicoak": ("Skicoak", "Chesapeake", -76.312, 36.903, "capital",
        "The chief town of the Chesepians at the mouth of the great bay of the Chesapeake, its people farmers, fishers "
        "and makers of shell beads."),
    "roanoke": ("Roanoke", "Roanoke", -75.67, 35.9, "capital",
        "A palisaded village of bark-covered longhouses on its island in the sounds behind the outer banks."),
    # ---------------------------------------------------------------- Georgia and Florida's Atlantic coast
    "guale": ("Guale", "Guale", -81.181, 31.633, "capital",
        "The Guale's chief town on its sea island among the salt marshes, round a great council house."),
    "saturiwa": ("Saturiwa", "Timucua", -81.43, 30.4, "capital",
        "The Timucua chiefdom at the mouth of the river of May (the St Johns), whose chief rules thirty villages."),
    "seloy": ("Seloy", "Timucua", -81.298, 29.905, "village",
        "A Timucua village by the inlet behind the barrier islands, among shell mounds and live oaks."),
    "tequesta": ("Tequesta", "Tequesta", -80.211, 25.795, "capital",
        "The Tequesta's town at the mouth of the Miami river, tributary to the Calusa king, its canoes on the Biscayne "
        "bay."),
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
    print('ports_src.json: %d ports (%d on the Atlantic coast of North America)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
