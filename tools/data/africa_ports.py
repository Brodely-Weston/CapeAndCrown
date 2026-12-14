"""
Stage 1.34: the ports of Africa south of Morocco, the Swahili coast, the Horn and the Red Sea, as they stood in 1502.

    python tools/data/africa_ports.py     (then tools/data/build_trade.py and tools/terrain/build_terrain.py)

Adds them to tools/terrain/ports_src.json (idempotent: entries with these ids are replaced). What each makes and
wants is in tools/data/build_trade.py. Positions are the old towns' harbours (longitude, latitude); the terrain
builder finds the town's ground and a berth in open water nearby.

Africa in 1502, briefly. Portugal held a chain of trading forts down the west coast: Arguim (1445), Ribeira Grande in
the Cape Verde islands (1462), São Jorge da Mina on the Gold Coast (1482) and São Tomé (settled 1493), and traded with
the Jolof, the Mandinka of the Gambia, the kingdom of Benin and the kingdom of Kongo (whose king had been baptised in
1491). Beyond Kongo the coast was empty of ports as far as the Cape, where Dias (1488) and da Gama (1497) had watered at
the bay of São Brás among the Khoikhoi herders. On the east coast the Swahili city-states traded gold, ivory and
ambergris for Indian cloth and beads: Kilwa (whose sultan had just been made to pay tribute by da Gama, in July 1502)
with Sofala and Mozambique under its sway, Mombasa (hostile to the Portuguese), Malindi (their ally since 1498, where
da Gama found his pilot), Zanzibar, Pate and Barawa, and Mogadishu, the great town of the Benadir coast. Beyond the
Horn, Zeila and Berbera were the ports of the Adal sultanate; Massawa was Ethiopia's door to the sea; Aden was the
Tahirid sultans'; and Suakin, Jeddah (the port of Mecca) and Suez looked to the Mamluk sultan in Cairo.

The kingdoms of Benin and Kongo, the Jolof, the Mandinka, the Sapes of Serra Leoa, the Kru of the Grain Coast and the
Khoikhoi kept no sea-going ships of their own (their canoes worked the rivers and the surf), so their landings are
villages: no patrols, and no merchant fleets fitted out there. The flags drawn for the African states are simple
placeholder banners of our own (tools/flags/build_flags.py), not historical ones.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

# shipyards by nation and size of place (the Swahili, Arab and Red Sea yards build dhows: the sambuk and the mtepe)
YARDS = {
    "Portugal":  {"port": ["rowboat", "barca", "lightCaravel", "barinel", "caravelaRedonda"], "village": ["rowboat", "barca"]},
    "Kilwa":     {"capital": ["rowboat", "mtepe", "sambuk"], "port": ["rowboat", "mtepe", "sambuk"]},
    "Mombasa":   {"capital": ["rowboat", "mtepe", "sambuk"]},
    "Malindi":   {"capital": ["rowboat", "mtepe", "sambuk"]},
    "Swahili":   {"port": ["rowboat", "mtepe", "sambuk"], "village": ["rowboat", "mtepe"]},
    "Mogadishu": {"capital": ["rowboat", "mtepe", "sambuk"]},
    "Adal":      {"capital": ["rowboat", "sambuk"], "port": ["rowboat", "sambuk"]},
    "Tahirid":   {"capital": ["rowboat", "sambuk", "naveLatina"], "village": ["rowboat", "sambuk"]},
    "Ethiopia":  {"port": ["rowboat", "sambuk"]},
    "Mamluk":    {"port": ["rowboat", "sambuk", "naveLatina"], "village": ["rowboat", "sambuk"]},
    "_village":  {"village": ["rowboat"]},
}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---- the Portuguese forts of Guinea
    "arguim": ("Arguim", "Portugal", -16.45, 20.6, "port",
        "Prince Henry's island fort and trading post on the Saharan coast: gum, gold dust and hides from the caravans."),
    "ribeira_grande": ("Ribeira Grande", "Portugal", -23.61, 14.92, "port",
        "The Portuguese town of the Cape Verde islands, on Santiago: salt, cotton cloth and hides, and every Guinea ship waters here."),
    "elmina": ("São Jorge da Mina", "Portugal", -1.35, 5.08, "port",
        "The great castle of the Gold Coast, built in 1482: the gold of the Akan comes down to be traded for brass, cloth and beads."),
    "sao_tome": ("São Tomé", "Portugal", 6.73, 0.34, "port",
        "An island colony under the equator since 1493: sugar cane on the slopes, and the depot for the trade of Benin and Kongo."),
    # ---- the African kingdoms and peoples of the west coast (landings, no fleets of their own)
    "bezeguiche": ("Bezeguiche", "Jolof", -17.40, 14.67, "village",
        "The bay behind Cape Verde, where the ships anchor off Gorée to trade with the Wolof of the Jolof kingdom."),
    "niumi": ("Niumi", "Mali", -16.55, 13.45, "village",
        "A Mandinka kingdom at the mouth of the Gambia, under the old empire of Mali: gold, ivory and wax come down the river."),
    "serra_leoa": ("Serra Leoa", "Sapes", -13.22, 8.48, "village",
        "The lion mountains and their sheltered estuary, a watering place for the Guinea ships; the Sapes carve fine ivory."),
    "rio_cestos": ("Rio dos Cestos", "Kru", -9.58, 5.45, "village",
        "The Grain Coast, named for the malagueta pepper (grains of paradise) the Kru bring out to the ships in their canoes."),
    "gwato": ("Gwato", "Benin", 5.18, 5.85, "village",
        "The landing for the great city of Benin, whose Oba trades ivory, pepper and cloth for brass, coral and linen."),
    "mpinda": ("Mpinda", "Kongo", 12.35, -6.07, "village",
        "The port of Soyo at the mouth of the Congo, for the Christian kingdom of Kongo: ivory, copper and raffia cloth."),
    "sao_bras": ("Angra de São Brás", "Khoikhoi", 22.14, -34.18, "village",
        "The watering bay beyond the Cape where Dias landed in 1488; Khoikhoi herders trade cattle for iron and copper."),
    # ---- the Swahili coast
    "sofala": ("Sofala", "Kilwa", 34.73, -20.15, "port",
        "The southernmost Swahili town, where the gold of the Monomotapa's lands comes down to the coast."),
    "mozambique": ("Mozambique", "Kilwa", 40.74, -15.03, "port",
        "A coral island town under a sheikh subject to Kilwa, where da Gama first met the Swahili in 1498."),
    "kilwa": ("Kilwa", "Kilwa", 39.51, -8.96, "capital",
        "Kilwa Kisiwani, greatest of the Swahili towns, mistress of the Sofala gold trade. Da Gama made its sultan pay tribute this July."),
    "zanzibar": ("Zanzibar", "Swahili", 39.19, -6.16, "port",
        "An island town of fruit and rice, under its own king, trading with Kilwa, Mombasa and Arabia."),
    "mombasa": ("Mombasa", "Mombasa", 39.67, -4.06, "capital",
        "A proud, rich island city of stone houses, no friend to the Portuguese since da Gama's first visit."),
    "malindi": ("Malindi", "Malindi", 40.12, -3.22, "capital",
        "Mombasa's rival and Portugal's friend: here in 1498 da Gama found the pilot who took him to India."),
    "pate": ("Pate", "Swahili", 41.08, -2.10, "port",
        "The chief town of the Lamu islands, shipping mangrove poles and ivory to Arabia."),
    "barawa": ("Barawa", "Swahili", 44.06, 1.11, "village",
        "A small independent town of the Benadir coast, between the desert and the sea."),
    "mogadishu": ("Mogadishu", "Mogadishu", 45.34, 2.04, "capital",
        "The great city of the Benadir coast, famous for its woven cloth, which it ships to Egypt and Arabia."),
    # ---- the Horn and the Red Sea
    "berbera": ("Berbera", "Adal", 45.01, 10.44, "port",
        "A seasonal market town on the Gulf of Aden: myrrh, frankincense and hides for the ships from Aden."),
    "zeila": ("Zeila", "Adal", 43.47, 11.35, "capital",
        "The port of the Adal sultanate, through which the trade of the Ethiopian highlands passes."),
    "aden": ("Aden", "Tahirid", 45.03, 12.78, "capital",
        "The Tahirid sultans' fortress port in its volcano, gateway of the Red Sea: Indian cloth and spices change ships here."),
    "mocha": ("Mocha", "Tahirid", 43.25, 13.32, "village",
        "A small Yemeni town by the strait of Bab-el-Mandeb."),
    "massawa": ("Massawa", "Ethiopia", 39.45, 15.61, "port",
        "Ethiopia's door to the sea, an island harbour under the Bahr Negash: gold and ivory from the highlands."),
    "suakin": ("Suakin", "Mamluk", 37.33, 19.10, "port",
        "A coral-built island town under the Mamluk sultan's protection: gold, ivory and gum from the Sudan."),
    "jeddah": ("Jeddah", "Mamluk", 39.17, 21.49, "port",
        "The port of Mecca, under a Mamluk governor: the spices of the Indies pass through on their way to Cairo."),
    "suez": ("Suez", "Mamluk", 32.55, 29.97, "port",
        "The head of the Red Sea, three days' march from Cairo, where the Mamluks build their Red Sea ships."),
}

# terrain touches (see build_terrain.py)
TERRAIN = {
    "aden": [{"op": "steep", "r": 150, "slope": 0.3, "max": 60}],      # the crater walls behind the town
    "gwato": [{"op": "ramp", "r": 220, "slope": 0.01}],                  # the mangrove creeks of the Benin river
    "mpinda": [{"op": "ramp", "r": 220, "slope": 0.012}],
}


def main():
    src = json.load(open(SRC))
    keep = [p for p in src if p['id'] not in PORTS]
    for pid, (name, nation, lon, lat, kind, blurb) in PORTS.items():
        yard = YARDS.get(nation) or YARDS["_village"]
        ships = yard.get(kind) or yard.get("port") or yard.get("capital") or yard.get("village")
        q = {"id": pid, "name": name, "nation": nation, "lon": lon, "lat": lat, "blurb": blurb, "sells": [], "demand": {},
             "ships": ships, "big": kind == "capital", "kind": kind}
        if pid in TERRAIN:
            q["terrain"] = TERRAIN[pid]
        keep.append(q)
    json.dump(keep, open(SRC, 'w'), indent=1, ensure_ascii=False)
    print('ports_src.json: %d ports (%d in Africa and the Red Sea)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
