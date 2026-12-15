"""
Stage 1.51: Melanesia about 1502 -- the island peoples between New Guinea and Fiji whose exchange voyages a ship could
meet: the kula ring of the Massim islands off New Guinea's eastern tip, the shell-money makers and war-canoe raiders of
the Solomons, the chiefs of Efate in Vanuatu and the Kanak chiefdoms of New Caledonia and the Loyalty Islands.

    python tools/data/melanesia_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Edits tools/terrain/ports_src.json (idempotent).

Briefly.
- The Massim and the kula: a ring of islands -- the Trobriands (Kiriwina), Woodlark (Muyuw), the Amphletts, Dobu and on
  south and east -- whose men sailed their masawa canoes in great expeditions to exchange red spondylus-shell necklaces
  (soulava), passed round the ring clockwise, for white conus-shell armshells (mwali), passed the other way; with them
  went the everyday trade: the Amphletts' pots, Woodlark's canoe hulls and axe stone, yams, sago, pigs. Kiriwina's
  chiefs (the Tabalu of Omarakana) were the one hereditary rank in the ring.
- The Solomons: the Roviana lagoon of New Georgia, home of the plank-built tomoko war canoe; Langalanga lagoon on
  Malaita, where shell money (strings of red, white and black shell discs) is made.
- Vanuatu: Efate's paramount chiefs (Roi Mata's line is a little later), and the kava of the islands, kava's homeland.
- New Caledonia: the Kanak chiefdoms of the north-east coast (Hienghene) with their greenstone ceremonial axes, and the
  Loyalty Islands (Mare), in touch with Tonga.

Flags: none -- stand-in banners again (tools/flags/build_flags.py, melanesia_ainu()).
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

YARDS = {"Kiriwina": ["rowboat", "masawa"], "Dobu": ["rowboat", "masawa"], "New Georgia": ["rowboat", "tomoko"],
         "Malaita": ["rowboat", "tomoko"], "Efate": ["rowboat", "proa"], "Kanak": ["rowboat", "tongiaki"]}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    "kiriwina": ("Kiriwina", "Kiriwina", 151.04, -8.45, "capital",
        "The largest of the Trobriand Islands, rich in yams, whose Tabalu chiefs of Omarakana hold the highest rank in "
        "the kula ring; the great canoes set out from its lagoon for Dobu."),
    "muyuw": ("Muyuw", "Kiriwina", 152.72, -9.11, "village",
        "Woodlark Island, where the kula canoes' hulls are hewn and the axe stone is quarried."),
    "dobu": ("Dobu", "Dobu", 150.87, -9.77, "capital",
        "The small, feared island under the volcano at the Dawson Strait, a hub of the kula ring: necklaces come in from "
        "the south, armshells from the Trobriands."),
    "amphlett": ("Amphlett", "Dobu", 150.83, -9.29, "village",
        "The steep little Amphlett islands, whose women's thin clay pots go round the whole ring."),
    "roviana": ("Roviana", "New Georgia", 157.3, -8.33, "capital",
        "The lagoon of New Georgia, home of the tomoko, the inlaid plank-built war canoe, and of its headhunting chiefs."),
    "langalanga": ("Langalanga", "Malaita", 160.8, -9.02, "capital",
        "The lagoon on Malaita's west coast where shell money is made, red, white and black discs strung by the fathom."),
    "mele": ("Mele", "Efate", 168.27, -17.69, "capital",
        "The bay of Efate, seat of the island's paramount chiefs, among gardens of yams, taro and kava."),
    "hienghene": ("Hienghene", "Kanak", 164.95, -20.68, "capital",
        "A Kanak chiefdom of New Caledonia's north-east coast, its great houses with tall carved spires among the "
        "coconut palms; greenstone ceremonial axes."),
    "mare": ("Mare", "Kanak", 167.88, -21.55, "village",
        "The southernmost of the Loyalty Islands, raised coral, whose people sail to New Caledonia and know the Tongans."),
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
    print('ports_src.json: %d ports (%d in Melanesia)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
