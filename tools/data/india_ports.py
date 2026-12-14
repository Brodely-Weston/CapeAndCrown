"""
Stage 1.36: the ports of the Indian Ocean as they stood early in 1502 -- the Persian Gulf and southern Arabia, Sind and
Gujarat, the Konkan and Malabar coasts, Ceylon, the Maldives, the Coromandel coast and Bengal (east to Chittagong; the
lands beyond the Bay of Bengal come later).

    python tools/data/india_ports.py     (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Adds them to tools/terrain/ports_src.json (idempotent: entries with these ids are replaced). What each makes and
wants is in tools/data/build_trade.py.

The Indian Ocean early in 1502, briefly. Hormuz, an island kingdom at the mouth of the Persian Gulf, held the Omani
coast (Muscat, Qalhat) and grew rich on Persian horses, pearls and the transit trade. The Kathiri sultans held the
Hadramaut and Dhofar coasts (al-Shihr, Zafar); the Mahra sultans Socotra. Sind was the Samma dynasty's. The sultanate
of Gujarat (Mahmud Begada) was the great trading power of the west coast -- Cambay and Diu, where Malik Ayaz was
governor. The Deccan sultanates had split from the Bahmanis: Ahmadnagar held Chaul, Bijapur Dabhol and Goa. The
Hindu empire of Vijayanagara reached both coasts (Bhatkal in the west, Pulicat and Nagapattinam on Coromandel).
Malabar, the pepper coast, was divided between the Zamorin of Calicut, the Kolathiri raja of Cannanore, the raja of
Cochin and the kingdom of Venad at Quilon. Cabral had left a factory at Cochin in 1500 after his men were killed at
Calicut, and Portugal now traded at Cochin and Cannanore -- but owned no port in India yet. In Ceylon the kingdom of
Kotte held the cinnamon coast, Jaffna the north. The Maldives were a sultanate; Bengal was the sultanate of Alauddin
Husain Shah, with Chittagong its great port.

Flags (tools/flags/build_flags.py): Hormuz, the Maldives, Venad, Vijayanagara, Calicut, Kotte and Jaffna fly flags drawn
from the record (Stage 1.37); the rest are simple placeholder banners of our own, and the Mahra of Socotra fly none.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

ARAB = {"capital": ["rowboat", "sambuk", "naveLatina"], "port": ["rowboat", "sambuk"], "village": ["rowboat", "sambuk"]}
MALABAR = {"capital": ["rowboat", "dhoni", "parao", "sambuk"], "port": ["rowboat", "dhoni", "parao", "sambuk"], "village": ["rowboat", "dhoni"]}
ISLES = {"capital": ["rowboat", "dhoni", "sambuk"], "port": ["rowboat", "dhoni", "sambuk"], "village": ["rowboat", "dhoni"]}
YARDS = {
    "Hormuz": ARAB, "Kathiri": ARAB, "Mahra": {"village": ["rowboat"]}, "Samma": ARAB,
    "Gujarat": {"capital": ["rowboat", "dhoni", "sambuk", "naveLatina"], "port": ["rowboat", "dhoni", "sambuk", "naveLatina"], "village": ["rowboat", "dhoni", "sambuk"]},
    "Ahmadnagar": MALABAR, "Bijapur": MALABAR, "Vijayanagara": MALABAR,
    "Kolathiri": MALABAR, "Calicut": MALABAR, "Cochin": MALABAR, "Venad": MALABAR,
    "Kotte": ISLES, "Jaffna": ISLES, "Maldives": ISLES, "Bengal": ISLES,
}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---- the Persian Gulf and southern Arabia
    "hormuz": ("Hormuz", "Hormuz", 56.46, 27.08, "capital",
        "The island kingdom at the mouth of the Gulf: Persian horses, Gulf pearls and the silks of Persia meet the spices of India. "
        "'If the world were a ring, Hormuz would be its jewel.'"),
    "muscat": ("Muscat", "Hormuz", 58.59, 23.62, "port",
        "Hormuz's harbour on the Omani coast, where the ships bound for India take on water."),
    "qalhat": ("Qalhat", "Hormuz", 59.37, 22.70, "village",
        "An old Omani city under Hormuz, shipping Arabian horses to India."),
    "shihr": ("Al-Shihr", "Kathiri", 49.60, 14.76, "port",
        "The Kathiri sultans' port on the Hadramaut coast: frankincense, and horses for the Deccan."),
    "zafar": ("Zafar", "Kathiri", 54.10, 17.00, "village",
        "The incense coast of Dhofar, where the frankincense trees grow."),
    "socotra": ("Socotra", "Mahra", 53.95, 12.65, "village",
        "An island of aloes and dragon's blood, ruled by the Mahra sultans of the mainland; its people are Christians of an old rite."),
    # ---- Sind and Gujarat
    "debal": ("Debal", "Samma", 67.40, 24.75, "port",
        "The port of Sind at the mouths of the Indus, under the Samma rulers of Thatta."),
    "diu": ("Diu", "Gujarat", 70.98, 20.71, "port",
        "Gujarat's island fortress port, governed by Malik Ayaz and crowded with ships from Aden, Hormuz and Malacca."),
    "cambay": ("Cambay", "Gujarat", 72.62, 22.30, "capital",
        "The great port of Sultan Mahmud Begada's Gujarat, at the head of its gulf of tides: cotton cloth and indigo for half the Indian Ocean."),
    "surat": ("Surat", "Gujarat", 72.83, 21.17, "village",
        "A growing Gujarati town on the Tapti river."),
    # ---- the Konkan and the Deccan sultanates
    "chaul": ("Chaul", "Ahmadnagar", 72.93, 18.55, "port",
        "The sea port of the new Nizam Shahi sultanate of Ahmadnagar."),
    "dabhol": ("Dabhol", "Bijapur", 73.18, 17.58, "port",
        "A rich port of the Adil Shahi sultanate of Bijapur, trading with Aden and Hormuz."),
    "goa": ("Goa", "Bijapur", 73.85, 15.50, "port",
        "The island city on the Mandovi, where Bijapur lands the Arabian and Persian horses for its cavalry."),
    # ---- Vijayanagara
    "bhatkal": ("Bhatkal", "Vijayanagara", 74.56, 13.97, "port",
        "The chief western port of the Vijayanagara empire: rice, iron and sugar out, warhorses in."),
    "pulicat": ("Pulicat", "Vijayanagara", 80.32, 13.42, "port",
        "Coromandel's great cloth port, trading painted cottons to Malacca and Pegu."),
    "nagapattinam": ("Nagapattinam", "Vijayanagara", 79.84, 10.77, "village",
        "An old Chola port on the Coromandel coast."),
    "kayal": ("Kayal", "Vijayanagara", 78.12, 8.57, "village",
        "The pearl fishery of the Gulf of Mannar."),
    # ---- Malabar, the pepper coast
    "cannanore": ("Cannanore", "Kolathiri", 75.37, 11.87, "port",
        "Seat of the Kolathiri raja, friendly to the Portuguese: pepper and ginger, and a Portuguese factory."),
    "calicut": ("Calicut", "Calicut", 75.78, 11.25, "capital",
        "The Zamorin's city, the greatest pepper market of Malabar. Cabral's men were killed here in 1500, and he bombarded it in reply."),
    "cochin": ("Cochin", "Cochin", 76.26, 9.97, "port",
        "The raja of Cochin, the Zamorin's rival, welcomed Cabral in 1500; the Portuguese factory here loads pepper for Lisbon."),
    "quilon": ("Quilon", "Venad", 76.60, 8.88, "port",
        "The pepper port of the Venad kingdom, home to an old community of St Thomas Christians."),
    # ---- Ceylon and the Maldives
    "colombo": ("Colombo", "Kotte", 79.85, 6.94, "port",
        "The harbour of the Sinhalese kingdom of Kotte: cinnamon, gems and elephants."),
    "galle": ("Galle", "Kotte", 80.22, 6.03, "village",
        "A harbour on Ceylon's southern cape, among the cinnamon gardens."),
    "jaffna": ("Jaffna", "Jaffna", 80.02, 9.66, "village",
        "The Tamil kingdom of Jaffna in Ceylon's north, by the pearl banks."),
    "male": ("Malé", "Maldives", 73.51, 4.17, "port",
        "The Maldive sultan's island: cowrie shells (the small change of Bengal and Africa), coir rope and dried fish."),
    # ---- Bengal
    "chittagong": ("Chittagong", "Bengal", 91.83, 22.33, "capital",
        "The great sea port of Alauddin Husain Shah's Bengal: rice, sugar, fine muslins and silk."),
}

# terrain touches (see build_terrain.py)
TERRAIN = {
    "cambay": [{"op": "ramp", "r": 260, "slope": 0.01}],        # the mudflats at the head of the gulf
    "debal": [{"op": "ramp", "r": 240, "slope": 0.01}],         # the Indus delta
    "chittagong": [{"op": "ramp", "r": 220, "slope": 0.012}],
    "hormuz": [{"op": "steep", "r": 120, "slope": 0.25, "max": 40}],
    "colombo": [{"op": "ramp", "r": 650, "slope": 0.04}],       # the low, wet coastal plain (no hills behind the town)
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
    print('ports_src.json: %d ports (%d in the Indian Ocean)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
