"""
Stage 1.32: the ports of the Mediterranean east of Barcelona and Algiers, the Adriatic, the Aegean, the Levant and the
Black Sea, as they stood in 1502.

    python tools/data/med_ports.py     (then tools/data/build_trade.py and tools/terrain/build_terrain.py)

Adds them to tools/terrain/ports_src.json (idempotent: entries with these ids are replaced). What each makes and
wants is in tools/data/build_trade.py. Positions are the old towns' harbours (longitude, latitude); the terrain
builder finds the town's ground and a berth in open water nearby.

The political map of 1502, briefly: Venice held the Dalmatian coast, Corfu, Crete, Cyprus (since 1489), Nauplia and
Monemvasia, Zante, and the Apulian ports pledged to her by Naples (Brindisi, 1496–1509), but had just lost Modon,
Coron, Lepanto and Durazzo to the Ottomans (1499–1501). The Ottoman sultan Bayezid II ruled from Constantinople
over the Balkans, Anatolia and the Black Sea shores (Kaffa taken from Genoa in 1475). Egypt and Syria were the
Mamluk sultanate's, the end of the spice road from the Red Sea. The Knights of St John held Rhodes. Genoa (under
French protection since 1499) kept Chios and Corsica. Naples had been seized by Louis XII of France in 1501 (the
Spanish under Gonzalo de Córdoba held Taranto and the south, and would take it all in 1503). Sicily and Sardinia
were the Crown of Aragon's. Tunis was the Hafsids'. Ragusa (Dubrovnik) was a free republic under Ottoman
protection. Florence's sea port was Livorno; the Papal States had Civitavecchia and Ancona.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

# shipyards by nation and size of place
YARDS = {
    "Venice":       {"capital": ["rowboat", "barca", "feluca", "bergantim", "fusta", "galiot", "galley", "bastarda", "galeaGrossa", "naveLatina",
                                 "marciliana", "caravelaRedonda", "carraque", "nau"],
                     "port": ["rowboat", "barca", "feluca", "bergantim", "fusta", "galiot", "naveLatina", "marciliana", "caravelaRedonda"],
                     "village": ["rowboat", "barca", "feluca", "bergantim"]},
    "Genoa":        {"capital": ["rowboat", "barca", "feluca", "bergantim", "lightCaravel", "naveLatina", "caravelaRedonda", "carraque", "nau", "galleon", "galley"],
                     "port": ["rowboat", "barca", "feluca", "bergantim", "naveLatina", "caravelaRedonda", "carraque"], "village": ["rowboat", "barca", "feluca", "bergantim"]},
    "Florence":     {"port": ["rowboat", "barca", "feluca", "bergantim", "galiot", "naveLatina", "carraque"]},
    "Papal States":       {"port": ["rowboat", "barca", "feluca", "bergantim", "fusta", "galiot"]},
    "Ragusa":       {"capital": ["rowboat", "barca", "feluca", "bergantim", "lightCaravel", "marciliana", "naveLatina", "caravelaRedonda", "carraque", "nau"]},
    "Ottoman":      {"capital": ["rowboat", "caique", "barca", "bergantim", "fusta", "galiot", "galley", "bastarda", "tarida", "caramoussal", "carraque"],
                     "port": ["rowboat", "caique", "barca", "bergantim", "fusta", "galiot", "caramoussal"], "village": ["rowboat", "caique", "barca", "bergantim"]},
    "Hospitallers": {"capital": ["rowboat", "barca", "feluca", "bergantim", "fusta", "galiot", "galley", "bastarda", "carraque"]},
    "Mamluk":       {"capital": ["rowboat", "barca", "djerm", "bergantim", "fusta", "galiot", "galley", "naveLatina"],
                     "port": ["rowboat", "barca", "djerm", "bergantim", "fusta", "naveLatina"], "village": ["rowboat", "barca", "djerm"]},
    "Hafsid":       {"capital": ["rowboat", "barca", "feluca", "bergantim", "fusta", "galiot", "galley", "naveLatina"],
                     "port": ["rowboat", "barca", "feluca", "bergantim", "fusta", "galiot"], "village": ["rowboat", "barca", "feluca"]},
    "Aragon":       {"port": ["rowboat", "barca", "fragata", "feluca", "bergantim", "lightCaravel", "barinel", "caravelaRedonda", "naveLatina", "galley"],
                     "village": ["rowboat", "barca", "fragata", "feluca"]},
    "France":       {"capital": ["rowboat", "barca", "feluca", "barque", "pinasse", "fusta", "galiot", "galley", "nef", "naveLatina", "carraque"],
                     "port": ["rowboat", "barca", "feluca", "barque", "pinasse", "galiot", "nef", "naveLatina", "carraque"]},
}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---- France
    "marseille": ("Marseille", "France", 5.36, 43.29, "port",
        "Provence's great port, French since 1481: Levant goods come in by the galleys, and the king's galleys winter here."),
    "naples": ("Naples", "France", 14.26, 40.84, "capital",
        "Taken by Louis XII in 1501. The French hold the city and the Castel Nuovo; Gonzalo de Córdoba's Spaniards hold the south."),
    # ---- Genoa
    "genoa": ("Genoa", "Genoa", 8.93, 44.40, "capital",
        "La Superba: bankers to half of Europe and masters of the great carracks, under French protection since 1499."),
    "chios": ("Chios", "Genoa", 26.14, 38.37, "port",
        "The Maona of Chios, a Genoese company island off the Ottoman coast: mastic, silk and alum pass through here."),
    "ajaccio": ("Ajaccio", "Genoa", 8.74, 41.92, "village",
        "A new Genoese town on Corsica's west coast, founded in 1492 by the Bank of St George."),
    # ---- Florence and the Papal States
    "livorno": ("Livorno", "Florence", 10.31, 43.55, "port",
        "Florence's harbour since 1421 (Pisa is in revolt): wool comes in for the city's cloth, and silks go out."),
    "civitavecchia": ("Civitavecchia", "Papal States", 11.79, 42.09, "port",
        "The port of Rome, under Pope Alexander VI. Alum from the papal mines of Tolfa is shipped from here."),
    "ancona": ("Ancona", "Papal States", 13.51, 43.62, "port",
        "The papal port on the Adriatic, trading with Ragusa and the Ottoman shore across the water."),
    # ---- Venice
    "venice": ("Venice", "Venice", 12.34, 45.43, "capital",
        "La Serenissima, Queen of the Adriatic: the Arsenal builds her galleys, and the spices of Alexandria pass through the Rialto."),
    "zara": ("Zara", "Venice", 15.23, 44.12, "port",
        "Venice's chief city on the Dalmatian coast, walled against the Turks."),
    "brindisi": ("Brindisi", "Venice", 17.94, 40.64, "village",
        "An Apulian port pledged to Venice by Naples in 1496."),
    "corfu": ("Corfu", "Venice", 19.92, 39.62, "port",
        "The gate of the Adriatic, Venetian since 1386, under its double fortress."),
    "zante": ("Zante", "Venice", 20.90, 37.79, "village",
        "Venetian since 1485: currants and olive oil, and a lookout over the Ottoman Morea."),
    "nauplia": ("Nauplia", "Venice", 22.80, 37.57, "village",
        "One of Venice's last footholds in the Morea, under the rock of Palamidi."),
    "monemvasia": ("Monemvasia", "Venice", 23.06, 36.69, "village",
        "A rock fortress joined to the Morea by a causeway; its sweet wine is the malmsey of every northern table."),
    "candia": ("Candia", "Venice", 25.13, 35.34, "port",
        "The capital of Venetian Crete: malmsey, cheese and sugar, and the island's galley squadron."),
    "chania": ("La Canea", "Venice", 24.02, 35.52, "village",
        "Western Crete's harbour under its Venetian lighthouse."),
    "famagusta": ("Famagusta", "Venice", 33.94, 35.12, "port",
        "Venetian since 1489: Cyprus' sugar, cotton and salt, and a waystation for pilgrims to Jaffa."),
    # ---- Ragusa
    "ragusa": ("Ragusa", "Ragusa", 18.11, 42.64, "capital",
        "The free republic of Ragusa, paying tribute to the sultan and trading with all: carracks, salt and Balkan silver."),
    # ---- the Ottomans
    "constantinople": ("Constantinople", "Ottoman", 28.97, 41.01, "capital",
        "Istanbul, the seat of Sultan Bayezid II: the Golden Horn crowded with galleys and the caravans of Asia at its gates."),
    "gallipoli": ("Gallipoli", "Ottoman", 26.67, 40.41, "port",
        "The Ottoman navy's first base, guarding the Dardanelles."),
    "salonica": ("Salonica", "Ottoman", 22.94, 40.63, "port",
        "Thessaloniki, where Jews expelled from Spain in 1492 have begun weaving woollen cloth."),
    "smyrna": ("Smyrna", "Ottoman", 27.14, 38.42, "port",
        "A small Ottoman port at the head of its gulf, shipping figs, raisins and cotton."),
    "karystos": ("Karystos", "Ottoman", 24.42, 38.01, "village",
        "Southern Euboea under the castle of Castel Rosso, taken from Venice with the rest of Negroponte in 1470."),
    "modon": ("Modon", "Ottoman", 21.70, 36.82, "village",
        "The eye of Venice in the Morea until 1500, when Bayezid took it after a great siege."),
    "lepanto": ("Lepanto", "Ottoman", 21.83, 38.39, "village",
        "Nafpaktos in the Gulf of Corinth, an Ottoman galley base since 1499."),
    "valona": ("Valona", "Ottoman", 19.49, 40.47, "port",
        "Vlorë, the Ottoman port nearest Italy, a base for raids across the Strait of Otranto."),
    "durazzo": ("Durazzo", "Ottoman", 19.44, 41.31, "village",
        "Durrës, taken from Venice in 1501."),
    "mytilene": ("Mytilene", "Ottoman", 26.56, 39.10, "village",
        "Lesbos, Ottoman since the fall of the Gattilusi in 1462."),
    "antalya": ("Antalya", "Ottoman", 30.70, 36.88, "port",
        "Adalia on the south coast of Anatolia, trading timber and grain with Cyprus and Egypt."),
    "varna": ("Varna", "Ottoman", 27.92, 43.20, "port",
        "The Black Sea port of Bulgaria, shipping grain and hides to Constantinople."),
    "kaffa": ("Kaffa", "Ottoman", 35.38, 45.03, "port",
        "Feodosia in the Crimea, Genoa's great colony until 1475: furs, slaves, grain and salt fish from the steppe."),
    "sinop": ("Sinop", "Ottoman", 35.15, 42.02, "port",
        "The best harbour of the Black Sea's south shore, with its shipyards and copper from the hills behind."),
    "trebizond": ("Trebizond", "Ottoman", 39.72, 41.00, "port",
        "The old Byzantine empire's capital, Ottoman since 1461, where the silk road from Tabriz reaches the sea."),
    # ---- the Knights of St John
    "rhodes": ("Rhodes", "Hospitallers", 28.23, 36.45, "capital",
        "The Knights Hospitaller's island fortress, which held out against the sultan's great siege of 1480."),
    # ---- the Mamluks
    "alexandria": ("Alexandria", "Mamluk", 29.90, 31.20, "capital",
        "The spice market of the West: pepper, cloves and nutmeg come up the Red Sea and the Nile, and the Venetians buy them here."),
    "damietta": ("Damietta", "Mamluk", 31.81, 31.42, "village",
        "The Nile's eastern mouth: rice, flax and sugar of the Delta."),
    "jaffa": ("Jaffa", "Mamluk", 34.75, 32.05, "village",
        "The pilgrims' landing for Jerusalem, little more than a ruined harbour."),
    "beirut": ("Beirut", "Mamluk", 35.50, 33.90, "port",
        "Damascus' harbour: spices, silk and cotton, bought by Venice's galleys every autumn."),
    "tripoli_syria": ("Tripoli of Syria", "Mamluk", 35.83, 34.44, "port",
        "Tarabulus under its crusader castle: silk, soap and cotton of Syria."),
    # ---- the Hafsids (Tunis) and Tripoli of Barbary
    "tunis": ("Tunis", "Hafsid", 10.30, 36.82, "capital",
        "The Hafsid sultan's capital, reached through the channel of La Goulette: wool, wax and oil for Italian cloth and coral."),
    "bona": ("Bona", "Hafsid", 7.77, 36.90, "village",
        "Annaba: wool and hides, and coral fished off the cape."),
    "djerba": ("Djerba", "Hafsid", 10.86, 33.88, "village",
        "A low island of olives and palms, a haunt of the corsairs."),
    "tripoli": ("Tripoli", "Hafsid", 13.18, 32.90, "port",
        "Tripoli of Barbary, the end of the caravan road from Bornu: dates, wax and leather."),
    # ---- the Crown of Aragon in the islands, and Spanish Taranto
    "cagliari": ("Cagliari", "Aragon", 9.11, 39.21, "port",
        "Aragonese Sardinia's capital: salt, grain and cheese, and coral from Alghero."),
    "palermo": ("Palermo", "Aragon", 13.37, 38.12, "port",
        "The Aragonese viceroy's seat in Sicily: the island's grain feeds half the Mediterranean, and its sugar mills are famed."),
    "messina": ("Messina", "Aragon", 15.56, 38.19, "port",
        "The silk port on its strait, where every ship bound for the Levant passes."),
    "syracuse": ("Syracuse", "Aragon", 15.29, 37.07, "village",
        "An old Greek city on its island of Ortygia."),
    "malta": ("Birgu", "Aragon", 14.52, 35.89, "village",
        "Malta's harbour town under Fort St Angelo, a fief of the Sicilian crown."),
    "taranto": ("Taranto", "Aragon", 17.24, 40.47, "village",
        "Held by Gonzalo de Córdoba's Spaniards since March 1502."),
}

# terrain touches (see build_terrain.py): a few towns whose ground differs from the generic rolling coast
TERRAIN = {
    "venice": [{"op": "ramp", "r": 260, "slope": 0.01}],            # the lagoon: barely above the water
    "alexandria": [{"op": "ramp", "r": 260, "slope": 0.012}],
    "damietta": [{"op": "ramp", "r": 200, "slope": 0.01}],
    "monemvasia": [{"op": "bump", "dlon": 0.03, "dlat": 0.0, "r": 40, "h": 45}],
    "ragusa": [{"op": "steep", "r": 120, "slope": 0.25, "max": 45}],
    "genoa": [{"op": "steep", "r": 150, "slope": 0.3, "max": 55}],
}


def main():
    src = json.load(open(SRC))
    keep = [p for p in src if p['id'] not in PORTS]
    for pid, (name, nation, lon, lat, kind, blurb) in PORTS.items():
        yard = YARDS[nation]
        ships = yard.get(kind) or yard.get("port") or yard.get("capital")
        q = {"id": pid, "name": name, "nation": nation, "lon": lon, "lat": lat, "blurb": blurb, "sells": [], "demand": {},
             "ships": ships, "big": kind == "capital", "kind": kind}
        if pid in TERRAIN:
            q["terrain"] = TERRAIN[pid]
        keep.append(q)
    json.dump(keep, open(SRC, 'w'), indent=1, ensure_ascii=False)
    print('ports_src.json: %d ports (%d in the Mediterranean east)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
