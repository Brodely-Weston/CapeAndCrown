"""
Stage 1.47: the Slavic lands and the Russian north as they stood early in 1502 -- with the Baltic shores between them
(the Teutonic Order's Prussia, Livonia, Pomerania, the Hanse's Lubeck), the Black Sea's northern coast, the Croatian
and Dalmatian Adriatic, and Norway's north and Iceland, which the map's move north to 72 N brings in.

    python tools/data/east_europe_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Adds them to tools/terrain/ports_src.json (idempotent). What each makes and wants is in tools/data/build_trade.py.

The north and east early in 1502, briefly. Ivan III, "sovereign of all Rus'", ruled from Moscow over Novgorod (annexed
1478) and all its northern lands: the White Sea coasts of the Pomors, their chief town Kholmogory up the Northern Dvina,
the Solovetsky Monastery on its island, the salmon villages of the Tersky coast, and since 1499 Pustozersk on the
Pechora, the first Russian town beyond the Arctic Circle. On the Baltic he had only the fortress of Ivangorod (1492),
facing Livonian Narva across the river; in 1494 he had shut the Hanse's office at Novgorod. Pskov was still a republic,
Muscovy's ally, with no harbour of its own. Poland under King Alexander held Danzig and Royal Prussia (since 1466);
his Grand Duchy of Lithuania -- most of whose people were Orthodox Ruthenians -- reached the sea only at Palanga, and
was at war with Muscovy (1500-03). The Teutonic Order, a Polish fief since 1466, kept the rest of Prussia from
Konigsberg; its Livonian branch, under Master Wolter von Plettenberg, ruled Livonia and Courland with the bishops and
the Hanseatic towns of Riga and Reval (and fought Muscovy in 1501-02). Bogislaw X, of the old Slavic house of the
Griffins, held all Pomerania from Stettin. On the Black Sea the Crimean Khanate of Mengli Giray, the Ottomans' ally,
held Kezlev (Gozleve) and the new fortress of Ozu, and in 1502 destroyed the Great Horde; the Ottomans themselves held
Kaffa and Azak. In the Adriatic the King of Hungary and Croatia kept Senj, Venice the Dalmatian towns.

Flags (tools/flags/build_flags.py): Muscovy a gold double-headed eagle on red (Ivan III's eagle, on his seal and on the
Kremlin's walls by 1497; a banner of it is a reconstruction); Poland the crowned white eagle on red, the kingdom's
banner; Lithuania the Columns of Gediminas, gold on red (one of the Grand Duchy's two banners at Grunwald); the Teutonic
Order the Grand Master's banner (the black cross on white with the gold cross fleury and the eagle shield); Livonia the
Order's plain black cross on white; Pomerania the red griffin on white; Hungary the red and silver bars of the Arpads
beside the double cross; the Crimean Khanate the Giray family's tamga, gold on blue (a reconstruction).
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

BALTIC = {"capital": ["rowboat", "cog", "hulk"], "port": ["rowboat", "cog", "hulk"], "village": ["rowboat", "cog"]}
MUSCOVY = {"port": ["rowboat", "shnyaka", "koch", "ushkuy", "lodya"], "village": ["rowboat", "shnyaka", "koch"]}
CRIMEA = {"port": ["rowboat", "caique", "fusta"], "village": ["rowboat", "caique"]}
HUNGARY = {"port": ["rowboat", "barca", "feluca", "bergantim", "fusta"]}
NORWAY = {"port": ["rowboat", "femboring", "knarr", "cog", "hulk"], "village": ["rowboat", "femboring", "knarr", "cog"]}
YARDS = {"Norway": NORWAY, "Poland": BALTIC, "Teutonic Order": BALTIC, "Livonia": BALTIC, "Pomerania": BALTIC, "Lithuania": {"village": ["rowboat", "cog"]},
         "Muscovy": MUSCOVY, "Crimea": CRIMEA, "Hungary": HUNGARY}
# nations already on the map build what their other ports of the same size build (see like())

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---- Muscovy
    "kholmogory": ("Kholmogory", "Muscovy", 41.65, 64.23, "port",
        "Up the Northern Dvina: the Pomors' chief town since Novgorod's day, where the furs, walrus ivory, salt, train oil "
        "and fish of the White Sea coasts are gathered for the river road south."),
    "ivangorod": ("Ivangorod", "Muscovy", 28.2, 59.38, "port",
        "Ivan III's stone fortress of 1492 on the Narva, facing Livonian Narva across the river: Muscovy's only door on "
        "the Baltic since he shut the Hanse's office at Novgorod in 1494."),
    "solovki": ("Solovetsky", "Muscovy", 35.71, 65.03, "village",
        "The Solovetsky Monastery on its island in the White Sea, founded in the 1430s: salt pans, fisheries and pilgrims."),
    "varzuga": ("Varzuga", "Muscovy", 36.62, 66.31, "village",
        "A Pomor salmon village on the Tersky coast of Kola, on record since 1466; its church of St Nicholas was "
        "consecrated in 1491."),
    "pustozersk": ("Pustozersk", "Muscovy", 52.62, 67.54, "village",
        "Founded in 1499 on the lower Pechora by Ivan III's princes Kurbsky and Ushaty: Muscovy's farthest outpost, "
        "for the furs of the Samoyeds and Yugra beyond the Urals."),
    # ---- Poland and Lithuania
    "danzig": ("Danzig", "Poland", 18.66, 54.35, "capital",
        "Gdańsk at the Vistula's mouth: a Hanseatic city under the Polish crown since 1466, through which the grain, "
        "timber, potash and pitch of the whole Vistula basin go out to the West."),
    "puck": ("Puck", "Poland", 18.41, 54.72, "village",
        "Putzig, the Polish crown's own small harbour on the Bay of Danzig, under the lee of the Hel spit."),
    "palanga": ("Palanga", "Lithuania", 21.07, 55.92, "village",
        "The Grand Duchy's one stretch of sea coast, between the Order's Prussia and Livonia: a fishing village and an "
        "amber beach."),
    # ---- the Teutonic Order in Prussia
    "konigsberg": ("Königsberg", "Teutonic Order", 20.5, 54.71, "capital",
        "Across the Frisches Haff and up the Pregel: the Grand Master's seat since the Order lost Marienburg in 1457. "
        "Amber -- the Order's monopoly -- grain, wax and furs."),
    "memel": ("Memel", "Teutonic Order", 21.13, 55.71, "village",
        "The Order's castle town at the mouth of the Curonian Lagoon, on the road between Prussia and Livonia."),
    # ---- Livonia
    "riga": ("Riga", "Livonia", 24.1, 56.95, "capital",
        "Up the Daugava: the great Hanseatic town of Livonia, forever quarrelling with its archbishop and the Order. "
        "Flax, hemp, wax and furs come down the river from Polotsk and Lithuania."),
    "reval": ("Reval", "Livonia", 24.75, 59.44, "port",
        "Tallinn on the Gulf of Finland, the Order's Hanseatic town below Toompea: salt and cloth go in, the Russian "
        "trade's wax and furs come out."),
    "pernau": ("Pernau", "Livonia", 24.5, 58.38, "village",
        "Pärnu at its river's mouth on the Gulf of Riga, a small Hanseatic town of the Order."),
    "windau": ("Windau", "Livonia", 21.56, 57.39, "village",
        "Ventspils, the Order's castle and harbour on the open Baltic coast of Courland."),
    # ---- Pomerania and the Hanse
    "stettin": ("Stettin", "Pomerania", 14.57, 53.43, "port",
        "Up the Swine and the Oder: the seat of Duke Bogislaw X, of the old Slavic house of the Griffins, who has "
        "united all Pomerania. Herring, grain and the Oder's trade."),
    "stralsund": ("Stralsund", "Pomerania", 13.09, 54.31, "port",
        "The proud Hanseatic town on the sound across from Rügen, which forced its peace on Denmark in 1370."),
    "kolberg": ("Kolberg", "Pomerania", 15.57, 54.18, "village",
        "Kołobrzeg, a Hanseatic salt town: its brine springs have been boiled since before the Germans came."),
    "lubeck": ("Lübeck", "Hanse", 10.69, 53.87, "capital",
        "Queen of the Hanse, up the Trave, where the League's diets sit: Lüneburg salt and Western cloth go east from "
        "here, furs, wax and grain come back."),
    # ---- the Black Sea's north
    "gozleve": ("Gözleve", "Crimea", 33.37, 45.19, "port",
        "Kezlev to the Tatars: the khan's chief port since the Ottomans handed it back in 1485. Salt from the lakes, "
        "grain, horses and hides."),
    "ozu": ("Özü", "Crimea", 31.54, 46.62, "village",
        "Ochakiv: the fortress Khan Mengli Giray built in 1492 where the Dnieper and the Bug reach the sea."),
    "azak": ("Azak", "Ottoman", 39.42, 47.11, "port",
        "The Italians' Tana, at the Don's mouth, Ottoman since 1475: sturgeon, caviar and the hides of the steppe."),
    # ---- the Adriatic
    "senj": ("Senj", "Hungary", 14.9, 44.99, "port",
        "Under the Velebit: since 1469 the King of Hungary and Croatia's captaincy against the Turks and Venice. Wheat "
        "and timber go out, salt comes in."),
    "sebenico": ("Sebenico", "Venice", 15.89, 43.73, "port",
        "Šibenik, a Venetian town since 1412, its cathedral of St James still being built in stone."),
    "spalato": ("Spalato", "Venice", 16.44, 43.51, "port",
        "Split, a town built inside the Emperor Diocletian's palace, Venetian since 1420."),
    "cattaro": ("Cattaro", "Venice", 18.77, 42.42, "port",
        "Kotor at the end of its winding bay under the mountains, Venetian since 1420 and now on the Ottoman border."),
    # ---- Norway's north and Iceland (the Norwegian crown; Stage 1.49: Norway, not Denmark)
    "trondheim": ("Nidaros", "Norway", 10.4, 63.43, "port",
        "Trondheim, the archbishop's city round St Olav's shrine: stockfish from the north and pilgrims from everywhere."),
    "vardo": ("Vardø", "Norway", 31.1, 70.37, "village",
        "Vardøhus, the Norwegian crown's fortress at the end of the known world, facing the Russians across the "
        "Varanger fjord."),
    "hafnarfjordur": ("Hafnarfjörður", "Norway", -21.95, 64.07, "village",
        "Iceland's harbour where English and Hanseatic ships come each summer for stockfish."),
}

TERRAIN = {
    "kholmogory": [{"op": "ramp", "r": 300, "slope": 0.01}],
    "pustozersk": [{"op": "ramp", "r": 250, "slope": 0.008}],
    "riga": [{"op": "ramp", "r": 300, "slope": 0.01}],
    "danzig": [{"op": "ramp", "r": 300, "slope": 0.01}],
    "konigsberg": [{"op": "ramp", "r": 300, "slope": 0.01}],
    "stettin": [{"op": "ramp", "r": 300, "slope": 0.01}],
    "lubeck": [{"op": "ramp", "r": 300, "slope": 0.01}],
}


def like(src, nation, kind):
    """The yard of another port of the same nation and size (or the nearest size) already on the map."""
    order = {"capital": ["capital", "port", "village"], "port": ["port", "capital", "village"], "village": ["village", "port", "capital"]}[kind]
    for k in order:
        for p in src:
            if p["nation"] == nation and p.get("kind") == k and p["id"] not in PORTS:
                ships = list(p["ships"])
                if k != kind and kind == "village":
                    ships = ships[:3]
                return ships
    raise SystemExit("no yard to copy for %s %s" % (nation, kind))


def main():
    src = json.load(open(SRC))
    keep = [p for p in src if p['id'] not in PORTS]
    for pid, (name, nation, lon, lat, kind, blurb) in PORTS.items():
        if nation in YARDS:
            yard = YARDS[nation]
            ships = yard.get(kind) or yard.get("port") or yard.get("capital")
        else:
            ships = like(src, nation, kind)
        q = {"id": pid, "name": name, "nation": nation, "lon": lon, "lat": lat, "blurb": blurb, "sells": [], "demand": {},
             "ships": ships, "big": kind == "capital", "kind": kind}
        if pid in TERRAIN:
            q["terrain"] = TERRAIN[pid]
        keep.append(q)
    json.dump(keep, open(SRC, 'w'), indent=1, ensure_ascii=False)
    print('ports_src.json: %d ports (%d in the north and east)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
