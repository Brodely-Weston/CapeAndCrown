"""
Stage 1.51: Ezo -- Hokkaido and southern Sakhalin about 1502: the Ainu, and the Japanese foothold at the island's
south-western tip.

    python tools/data/ainu_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Edits tools/terrain/ports_src.json (idempotent).

Briefly. The Ainu lived by salmon, deer, sea mammals and trade, in river-mouth villages (kotan) under their own
headmen -- no state. Their plank-sided boats (itaomachip) carried salmon, kelp, furs, hawks and eagle feathers south to
the Japanese, for rice, sake, iron, cotton and the lacquerware and swords they treasured; from Sakhalin came Chinese
silk and beads by way of the Amur (the "Santan" trade). The Japanese (Wajin) had a dozen fortified posts along the
Oshima peninsula until Koshamain's rising of 1457 burned all but two; Kakizaki Nobuhiro, who had put it down, held
Katsuyama-date above Kaminokuni under the Ando clan, and his line moved to Matsumae only in 1514.

Flags: the Kakizaki's crest -- the split diamond of the Takeda in a ring (later the Matsumae arms); the Ainu, who flew
no flags, get a stand-in banner from their embroidery (tools/flags/build_flags.py, melanesia_ainu()).
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

YARDS = {"Kakizaki": ["rowboat", "kobaya", "kenminsen"], "Ainu": ["rowboat", "itaomachip"]}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    "kaminokuni": ("Kaminokuni", "Kakizaki", 140.09, 41.79, "capital",
        "The Kakizaki's fort of Katsuyama-date on its hill above the harbour, the Japanese foothold in Ezo since the "
        "Ainu rising of 1457: rice, sake and iron out, salmon, kelp and furs in."),
    "yoichi": ("Yoichi", "Ainu", 140.78, 43.21, "village",
        "An Ainu village at a river mouth on the Sea of Japan, its people known for their boats and trading voyages."),
    "ishikari": ("Ishikari", "Ainu", 141.33, 43.24, "port",
        "The mouth of the great Ishikari river, whose autumn salmon run feeds the villages far up the valley."),
    "soya": ("Soya", "Ainu", 141.96, 45.48, "village",
        "The northern cape, where the Ainu cross to Sakhalin and the trade from the Amur comes south."),
    "akkeshi": ("Akkeshi", "Ainu", 144.85, 43.01, "village",
        "A bay on the Pacific coast of the east, for sea-otter and seal pelts, and eagles from the cliffs."),
    "shiranushi": ("Shiranushi", "Ainu", 141.95, 46.05, "village",
        "The southern tip of Sakhalin, where Sakhalin Ainu bring Chinese silk and beads by way of the Amur."),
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
    print('ports_src.json: %d ports (%d in Ezo)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
