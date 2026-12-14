"""
Stage 1.41: the Indian Ocean's remaining shores, as they stood early in 1502 -- the head of the Persian Gulf (Basra,
Bahrain, Qatif, Julfar), the Orissa and Andhra coast, Arakan, Pegu and Siam's port of Tenasserim on the Andaman Sea,
and the Indian Ocean coast of Sumatra (Lamuri, Pedir, Pasai, Aru, Barus). The rest of South-East Asia comes in the
next stages.

    python tools/data/bay_ports.py    (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Adds them to tools/terrain/ports_src.json (idempotent). What each makes and wants is in tools/data/build_trade.py.

The shores early in 1502, briefly. Basra was held by the Musha'sha', a Shi'i confederation of the marshes, from 1436
until Shah Ismail's Safavids took it in 1508; Bahrain and Qatif were the Jabrid sultans' (masters of al-Hasa); Julfar,
the pearl town, owned Hormuz. The Gajapati king Prataparudra ruled Orissa and the Andhra coast down to Kondavidu, with
Masulipatnam its cloth port. Arakan (Mrauk U) held the coast south of Chittagong; the Mon kingdom of Pegu (Hanthawaddy,
under Binnya Ran II) the Irrawaddy delta and Martaban, sending its rice, rubies, lac and great junks to Malacca; and
Ayutthaya held Tenasserim, its window on the Bay of Bengal. In Sumatra the pepper ports of Pedir and Pasai were at
their height (Pires found Sumatra exporting more pepper than Malabar), Aru was Malacca's rival across the strait,
Barus sold the world's best camphor, and Aceh was still the small kingdom of Lamuri at the island's tip.

Flags (tools/flags/build_flags.py): Pegu flies the hamsa (the Mon royal bird) and Siam plain red (as its ships flew it
in the seventeenth century; nothing earlier is known); the rest are placeholder banners.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

ARAB = {"port": ["rowboat", "sambuk"], "village": ["rowboat", "sambuk"]}
COROMANDEL = {"port": ["rowboat", "dhoni", "parao", "sambuk"], "village": ["rowboat", "dhoni"]}
BURMA = {"capital": ["rowboat", "dhoni", "parao", "jong"], "port": ["rowboat", "dhoni", "parao", "jong"], "village": ["rowboat", "dhoni"]}
SUMATRA = {"capital": ["rowboat", "lancaran", "jong"], "port": ["rowboat", "lancaran", "jong"], "village": ["rowboat", "lancaran"]}
YARDS = {"Mushasha": ARAB, "Jabrid": ARAB, "Hormuz": ARAB, "Gajapati": COROMANDEL, "Arakan": COROMANDEL,
         "Pegu": BURMA, "Ayutthaya": BURMA, "Pasai": SUMATRA, "Pedir": SUMATRA, "Aceh": SUMATRA, "Aru": SUMATRA, "Barus": SUMATRA}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---- the head of the Persian Gulf
    "basra": ("Basra", "Mushasha", 47.84, 30.5, "port",
        "The old city on the Shatt al-Arab, held by the Musha'sha' of the marshes: dates and Arabian horses down the Gulf, "
        "the goods of India up the rivers to Baghdad."),
    "bahrain": ("Bahrain", "Jabrid", 50.58, 26.23, "port",
        "The Jabrid sultans' island of pearl banks and date gardens, sweet springs rising in the sea."),
    "qatif": ("Qatif", "Jabrid", 50.0, 26.56, "village",
        "The Jabrids' mainland port, where the caravans from al-Hasa come down to the sea."),
    "julfar": ("Julfar", "Hormuz", 55.95, 25.79, "village",
        "Hormuz's pearl town on the Arabian shore, home of famous pilots."),
    # ---- Orissa and the Andhra coast
    "masulipatnam": ("Masulipatnam", "Gajapati", 81.14, 16.17, "port",
        "The Gajapati king's cloth port at the Krishna's mouth: painted and woven cottons for Pegu, Malacca and the Gulf."),
    "puri": ("Puri", "Gajapati", 85.83, 19.8, "village",
        "The temple city of Jagannath on the Orissa shore, its pilgrims and its rice."),
    # ---- Arakan, Pegu and Tenasserim
    "arakan": ("Arakan", "Arakan", 92.9, 20.15, "port",
        "The landing for Mrauk U, Arakan's new royal city up the Kaladan: rice, and the trade of the Bengal border."),
    "cosmin": ("Cosmin", "Pegu", 94.4, 16.05, "village",
        "Pegu's western port up the Bassein river, the first landfall from India."),
    "pegu": ("Pegu", "Pegu", 96.3, 16.55, "capital",
        "The Mon kingdom of Hanthawaddy under Binnya Ran: rubies, lac, rice and great junks for Malacca, bought with "
        "the cloth of Coromandel and Gujarat."),
    "martaban": ("Martaban", "Pegu", 97.6, 16.5, "port",
        "Pegu's eastern port, famous for its great glazed jars that ships carry water in across the whole ocean."),
    "tenasserim": ("Tenasserim", "Ayutthaya", 98.6, 12.45, "port",
        "Siam's window on the Bay of Bengal, where goods cross overland to Ayutthaya; tin and sappanwood."),
    # ---- Sumatra, the Indian Ocean side
    "lamuri": ("Lamuri", "Aceh", 95.32, 5.56, "village",
        "The little kingdom of Aceh at Sumatra's northern tip, the first land the ships from India sight."),
    "pedir": ("Pedir", "Pedir", 96.0, 5.38, "capital",
        "Sumatra's richest pepper port, loading China junks and Gujarati ships alike."),
    "pasai": ("Pasai", "Pasai", 97.15, 5.15, "capital",
        "The oldest Muslim sultanate of the Indies: pepper, silk and gold of the interior, and its own coinage."),
    "aru": ("Aru", "Aru", 98.68, 3.78, "port",
        "Malacca's rival across the strait, whose raiders and camphor are both feared and sought."),
    "barus": ("Barus", "Barus", 98.4, 2.0, "village",
        "The camphor port of Sumatra's west coast, known to the merchants of Cairo and Canton for a thousand years."),
}

TERRAIN = {
    "pegu": [{"op": "ramp", "r": 400, "slope": 0.01}],          # the Irrawaddy delta's mud
    "cosmin": [{"op": "ramp", "r": 300, "slope": 0.01}],
    "basra": [{"op": "ramp", "r": 300, "slope": 0.01}],
    "masulipatnam": [{"op": "ramp", "r": 260, "slope": 0.015}],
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
    print('ports_src.json: %d ports (%d round the Bay and the Gulf)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
