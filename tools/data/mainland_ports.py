"""
Stage 1.42: mainland South-East Asia as it stood early in 1502 -- Siam (Ayutthaya, up the Chao Phraya; Ligor;
Chanthaburi), the sultanate of Patani, Malacca's east-coast vassals Kelantan and Pahang, Cambodia (Prey Nokor, Kampot),
what was left of Champa (Panduranga, Kauthara) and Dai Viet (Thang Long up the Red River, Van Don, Thuan Hoa). Java,
Borneo, the Spice Islands and the Philippines come in the next stages; China stays off the map for now.

    python tools/data/mainland_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Adds them to tools/terrain/ports_src.json (idempotent). What each makes and wants is in tools/data/build_trade.py.

The mainland early in 1502, briefly. Ayutthaya (King Ramathibodi II) was the great power of the Gulf of Siam, its
capital an island city far up the Chao Phraya, its vassal Ligor (Nakhon Si Thammarat) ruling the peninsula's
Siamese half -- Ligor had invaded Pahang only two years before. Patani, a Malay sultanate under strong Siamese
influence, was for the moment Malacca's vassal, as were Kelantan (since 1499) and Pahang (since about 1470). Cambodia,
long past Angkor, ruled from the Mekong near Phnom Penh, with the Mekong delta and the coast round to Kampot still
Khmer. Champa had been broken by Dai Viet in 1471: its rump survived in the south, in Panduranga (Phan Rang) and
Kauthara (Nha Trang). Dai Viet under the Le emperors (Le Hien Tong) ruled from Thang Long, its foreign trade kept to
the island anchorage of Van Don.

Flags (tools/flags/build_flags.py): placeholder banners for Patani, Cambodia, Champa and Dai Viet -- we know of no
record of what they flew. Siam flies the plain red of Stage 1.41.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

SIAM = {"capital": ["rowboat", "wangkang", "ghe", "jong"], "port": ["rowboat", "wangkang", "ghe"], "village": ["rowboat", "wangkang"]}
MALAY = {"capital": ["rowboat", "lancaran", "jong", "wangkang"], "port": ["rowboat", "lancaran", "jong"], "village": ["rowboat", "lancaran"]}
VIET = {"capital": ["rowboat", "wangkang", "ghe"], "port": ["rowboat", "wangkang", "ghe"], "village": ["rowboat", "wangkang"]}
YARDS = {"Ayutthaya": SIAM, "Patani": MALAY, "Malacca": MALAY, "Cambodia": VIET, "Champa": VIET, "DaiViet": VIET}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---- Siam and the peninsula
    "ayutthaya": ("Ayutthaya", "Ayutthaya", 100.57, 14.35, "capital",
        "King Ramathibodi's island city on the Chao Phraya, its gilded spires rising over the floods: rice, sappanwood, "
        "deerskins and ivory, and junks for China and Malacca."),
    "chanthaburi": ("Chanthaburi", "Ayutthaya", 102.12, 12.55, "village",
        "Siam's eastern town, among its pepper gardens and gem pits."),
    "ligor": ("Ligor", "Ayutthaya", 99.97, 8.43, "port",
        "Nakhon Si Thammarat, Siam's great vassal on the peninsula, whose lord marched on Pahang in 1500."),
    "patani": ("Patani", "Patani", 101.25, 6.87, "capital",
        "The Malay sultanate where Chinese junks meet the peninsula's trade: rice, gold and Chinese goods."),
    "kelantan": ("Kelantan", "Malacca", 102.23, 6.13, "village",
        "A gold river under Malacca since 1499."),
    "pahang": ("Pahang", "Malacca", 103.35, 3.5, "village",
        "Malacca's sultanate of the east coast, rich in gold from the inland washings."),
    # ---- Cambodia
    "kampot": ("Kampot", "Cambodia", 104.18, 10.6, "village",
        "Cambodia's outlet on the Gulf of Siam, below the pepper hills."),
    "preynokor": ("Prey Nokor", "Cambodia", 106.72, 10.77, "port",
        "The Khmer forest port up the Saigon river, at the edge of the great delta: ivory, lac and rice."),
    # ---- Champa
    "panduranga": ("Panduranga", "Champa", 108.99, 11.57, "capital",
        "What remains of Champa after 1471, ruled from Phan Rang under its brick towers: aloeswood and the trade of "
        "the coast."),
    "kauthara": ("Kauthara", "Champa", 109.19, 12.25, "village",
        "Nha Trang, below the Po Nagar towers: Champa's northern harbour."),
    # ---- Dai Viet
    "thuanhoa": ("Thuan Hoa", "DaiViet", 107.6, 16.47, "village",
        "Dai Viet's southern frontier province, taken from Champa."),
    "vandon": ("Van Don", "DaiViet", 107.45, 21.07, "port",
        "The island anchorage among the karsts where Dai Viet lets the foreign junks trade."),
    "thanglong": ("Thang Long", "DaiViet", 105.85, 21.03, "capital",
        "The Le emperors' city on the Red River: silk, cinnamon and fine ceramics."),
}

TERRAIN = {
    "ayutthaya": [{"op": "ramp", "r": 400, "slope": 0.01}],     # the flooded rice plain
    "thanglong": [{"op": "ramp", "r": 400, "slope": 0.01}],     # the Red River delta
    "preynokor": [{"op": "ramp", "r": 300, "slope": 0.01}],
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
    print('ports_src.json: %d ports (%d on the mainland of South-East Asia)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
