"""
Cape & Crown — ship classes and stats. Writes godot/data/ships.json and godot/data/ship_classes.json.

    python tools/data/build_ship_stats.py

Every hull has a size (tons, length, beam) and a class. Its stats come from the size, then the class bends them:

    adventure  the all-rounder and baseline: balanced durability, hold, speed and guns
    cargo      gives up some durability and most guns for a much bigger hold, at moderate speed
    combat     the toughest hulls with the most guns, carrying soldiers; small hold, slower
    courier    gives up nearly all hold and guns for the best speed, with moderate durability

Size baseline (before the class):  durability = 30 + 1.05·tons,  hold = 1.15·tons,  guns = 1.5 + tons/16,
sailing speed from the hull's slenderness (length/beam) and length, less a little for weight; galleys, low and
with small rigs, sail at 78 %. Oared hulls add their rowers to the crew. Edit HULLS or CLASSES and re-run.
"""
import json, os, math

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

CLASSES = {
    "adventure": {"name": "Adventure", "blurb": "The all-rounder: balanced durability, hold, speed and guns.",
                  "hp": 1.00, "cargo": 1.00, "guns": 1.00, "speed": 1.00, "crew": 1.00, "accel": 1.00, "turn": 1.00, "price": 1.00},
    "cargo":     {"name": "Cargo", "blurb": "A big hold at moderate speed, paid for with lighter timbers and few guns.",
                  "hp": 0.85, "cargo": 1.45, "guns": 0.55, "speed": 0.96, "crew": 0.80, "accel": 0.90, "turn": 0.92, "price": 0.95},
    "combat":    {"name": "Combat", "blurb": "The toughest hulls and the most guns, crowded with soldiers; small hold, slower.",
                  "hp": 1.40, "cargo": 0.55, "guns": 1.50, "speed": 0.93, "crew": 1.50, "accel": 0.92, "turn": 0.95, "price": 1.30},
    "courier":   {"name": "Courier", "blurb": "Built for speed: almost no hold and few guns, moderately sturdy.",
                  "hp": 0.90, "cargo": 0.35, "guns": 0.30, "speed": 1.30, "crew": 0.70, "accel": 1.25, "turn": 1.20, "price": 1.00},
}

# id: name, class, hull family, rig, length, beam, tons, oars per side (0 = none), rowers per oar, steering, model
HULLS = {
    "barca":           ("Barca", "adventure", "barca", "square", 12.5, 4.0, 30, 0, 0, "tiller", "ships/barca"),
    "bergantim":       ("Bergantim", "courier", "galley", "lateen", 15.0, 3.0, 20, 6, 1, "tiller", "ships/bergantim"),
    "lightCaravel":    ("Light Caravel", "adventure", "caravel", "lateen", 18.0, 5.0, 50, 0, 0, "tiller", "caravel"),
    "barinel":         ("Barinel", "cargo", "barca", "mixed", 17.0, 5.0, 60, 5, 1, "tiller", "ships/barinel"),
    "caravelaRedonda": ("Caravela Redonda", "adventure", "caravel", "mixed", 22.0, 6.2, 90, 0, 0, "tiller", "ships/caravelaRedonda"),
    "fusta":           ("Fusta", "combat", "galley", "lateen", 24.0, 4.0, 60, 10, 2, "tiller", "ships/fusta"),
    "nau":             ("Nau", "cargo", "carrack", "square", 28.0, 8.5, 250, 0, 0, "whipstaff", "ships/nau"),
    "galleon":         ("Galleon", "combat", "galleon", "square", 32.0, 9.0, 400, 0, 0, "whipstaff", "ships/galleon"),
    "galley":          ("War Galley", "combat", "galley", "lateen", 40.0, 5.5, 170, 14, 4, "tiller", "ships/galley"),
    # England (Stage 1.24)
    "crayer":          ("Crayer", "cargo", "barca", "mixed", 14.0, 4.6, 40, 0, 0, "tiller", "ships/crayer"),
    "balinger":        ("Balinger", "adventure", "barca", "mixed", 19.0, 4.4, 40, 8, 1, "tiller", "ships/balinger"),
    "bark":            ("Bark", "adventure", "carrack", "mixed", 22.0, 6.6, 100, 0, 0, "tiller", "ships/bark"),
    "greatShip":       ("Great Ship", "combat", "carrack", "mixed", 36.0, 10.5, 600, 0, 0, "whipstaff", "ships/greatShip"),
    # France (Stage 1.25)
    "nef":             ("Nef", "cargo", "carrack", "mixed", 20.0, 7.0, 90, 0, 0, "tiller", "ships/nef"),
    "barque":          ("Barque", "adventure", "barca", "mixed", 15.0, 4.8, 50, 0, 0, "tiller", "ships/barque"),
    "pinasse":         ("Pinasse", "adventure", "barca", "lateen", 17.0, 3.8, 30, 7, 1, "tiller", "ships/pinasse"),
    "carraque":        ("Carraque", "combat", "carrack", "mixed", 34.0, 10.0, 500, 0, 0, "whipstaff", "ships/carraque"),
    # older designs and the North's own (Stage 1.25)
    "cog":             ("Cog", "cargo", "cog", "square", 22.0, 7.2, 120, 0, 0, "tiller", "ships/cog"),
    "hulk":            ("Hulk", "cargo", "carrack", "mixed", 26.0, 8.0, 220, 0, 0, "tiller", "ships/hulk"),
    "buss":            ("Herring Buss", "cargo", "barca", "square", 18.0, 5.2, 70, 0, 0, "tiller", "ships/buss"),
    "knarr":           ("Knarr", "cargo", "barca", "square", 16.0, 4.6, 25, 0, 0, "tiller", "ships/knarr"),
    "birlinn":         ("Birlinn", "adventure", "barca", "square", 16.0, 3.6, 25, 9, 1, "tiller", "ships/birlinn"),
    "fragata":         ("Fragata", "courier", "galley", "lateen", 12.0, 2.8, 12, 6, 1, "tiller", "ships/fragata"),
    "galiot":          ("Galiot", "combat", "galley", "lateen", 28.0, 4.2, 70, 13, 1, "tiller", "ships/galiot"),
    # Stage 1.33: the Mediterranean's own ships
    "galeaGrossa":     ("Great Galley", "cargo", "galley", "lateen", 44.0, 7.0, 250, 16, 3, "tiller", "ships/galeaGrossa"),
    "bastarda":        ("Bastarda", "combat", "galley", "lateen", 46.0, 6.6, 230, 16, 5, "tiller", "ships/bastarda"),
    "tarida":          ("Tarida", "cargo", "galley", "lateen", 34.0, 6.6, 150, 12, 2, "tiller", "ships/tarida"),
    "naveLatina":      ("Nave Latina", "adventure", "caravel", "lateen", 24.0, 6.8, 130, 0, 0, "tiller", "ships/naveLatina"),
    "marciliana":      ("Marciliana", "cargo", "carrack", "mixed", 22.0, 7.6, 160, 0, 0, "tiller", "ships/marciliana"),
    "caramoussal":     ("Caramoussal", "adventure", "carrack", "mixed", 20.0, 6.2, 110, 0, 0, "tiller", "ships/caramoussal"),
    "feluca":          ("Felucca", "courier", "galley", "lateen", 15.0, 3.6, 20, 7, 1, "tiller", "ships/feluca"),
    "djerm":           ("Djerm", "cargo", "barca", "lateen", 18.0, 5.6, 60, 0, 0, "tiller", "ships/djerm"),
    "caique":          ("Caique", "adventure", "barca", "lateen", 10.0, 2.4, 6, 5, 1, "tiller", "ships/caique"),
    # Stage 1.34: the dhows of the Indian Ocean coasts
    "sambuk":          ("Sambuk", "cargo", "barca", "lateen", 19.0, 5.4, 70, 0, 0, "tiller", "ships/sambuk"),
    "mtepe":           ("Mtepe", "cargo", "barca", "square", 14.0, 4.2, 35, 0, 0, "tiller", "ships/mtepe"),
    # Stage 1.36: the Indian Ocean
    "parao":           ("Parao", "combat", "galley", "lateen", 18.0, 3.4, 25, 9, 1, "tiller", "ships/parao"),
    "dhoni":           ("Dhoni", "adventure", "barca", "square", 12.5, 3.4, 15, 0, 0, "tiller", "ships/dhoni"),
    # Stage 1.37: Malacca
    "lancaran":        ("Lancaran", "combat", "galley", "square", 20.0, 4.0, 35, 10, 1, "tiller", "ships/lancaran"),
    # Stage 1.41: the great junk of Java, Pegu and the Malay ports
    "jong":            ("Jong", "cargo", "carrack", "square", 32.0, 9.0, 350, 0, 0, "tiller", "ships/jong"),
    # Stage 1.42: the mainland of South-East Asia
    "wangkang":        ("Wangkang", "cargo", "carrack", "junk", 24.0, 7.0, 100, 0, 0, "tiller", "ships/wangkang"),
    "ghe":             ("Ghe", "combat", "galley", "square", 20.0, 3.6, 30, 12, 1, "tiller", "ships/ghe"),
    # Stage 1.43: the Spice Islands and the Philippines (B is the hull's; the outriggers reach far beyond it)
    "korakora":        ("Kora-kora", "combat", "galley", "square", 22.0, 2.6, 20, 10, 1, "tiller", "ships/korakora"),
    "karakoa":         ("Karakoa", "combat", "galley", "square", 24.0, 3.0, 25, 11, 2, "tiller", "ships/karakoa"),
    "balangay":        ("Balangay", "cargo", "caravel", "square", 16.0, 4.2, 40, 0, 0, "tiller", "ships/balangay"),
    # Stage 1.46: East Asia ("junk" rig: battened lug sails, fore-and-aft)
    "fuchuan":         ("Fuchuan", "combat", "carrack", "junk", 30.0, 8.6, 300, 0, 0, "tiller", "ships/fuchuan"),
    "shachuan":        ("Shachuan", "cargo", "carrack", "junk", 28.0, 7.6, 250, 0, 0, "tiller", "ships/shachuan"),
    "kenminsen":       ("Kenminsen", "cargo", "carrack", "square", 26.0, 7.2, 150, 0, 0, "tiller", "ships/kenminsen"),
    "sekibune":        ("Sekibune", "combat", "galley", "square", 22.0, 4.6, 40, 14, 1, "tiller", "ships/sekibune"),
    "kobaya":          ("Kobaya", "courier", "galley", "square", 14.0, 3.0, 12, 8, 1, "tiller", "ships/kobaya"),
    "maengseon":       ("Maengseon", "combat", "barca", "junk", 20.0, 6.0, 80, 8, 1, "tiller", "ships/maengseon"),
    "jounseon":        ("Joun-seon", "cargo", "barca", "junk", 22.0, 7.0, 120, 0, 0, "tiller", "ships/jounseon"),
    # Stage 1.47: the Russian north -- the Pomors' ice ships and fishing boats, and Novgorod's river raider
    "koch":            ("Koch", "adventure", "cog", "square", 18.0, 5.6, 45, 4, 1, "tiller", "ships/koch"),
    "lodya":           ("Lodya", "cargo", "cog", "square", 24.0, 7.0, 150, 0, 0, "tiller", "ships/lodya"),
    "ushkuy":          ("Ushkuy", "combat", "galley", "square", 15.0, 3.4, 15, 8, 1, "tiller", "ships/ushkuy"),
    "shnyaka":         ("Shnyaka", "adventure", "barca", "square", 10.0, 2.6, 6, 3, 1, "tiller", "ships/shnyaka"),
    # Stage 1.48: the Swedish and Finnish peasants' trading boat
    "skuta":           ("Skuta", "cargo", "barca", "square", 14.0, 4.4, 35, 2, 1, "tiller", "ships/skuta"),
    # Stage 1.49: the Nordland boat of the Lofoten fishery
    "femboring":       ("Fembøring", "adventure", "barca", "square", 13.0, 3.4, 12, 5, 1, "tiller", "ships/femboring"),
    # Stage 1.50: Oceania -- double canoes, the flying proa, the Motu lakatoi and the Maori war canoe, all under
    # crab-claw sails ("lateen": swung fore-and-aft)
    "tongiaki":        ("Tongiaki", "adventure", "caravel", "lateen", 22.0, 6.8, 30, 5, 1, "tiller", "ships/tongiaki"),
    "kaulua":          ("Wa'a kaulua", "combat", "caravel", "lateen", 18.0, 5.4, 18, 6, 1, "tiller", "ships/kaulua"),
    "proa":            ("Proa (sakman)", "courier", "barca", "lateen", 12.0, 4.3, 6, 2, 1, "tiller", "ships/proa"),
    "lakatoi":         ("Lakatoi", "cargo", "barca", "lateen", 15.0, 7.6, 35, 0, 0, "tiller", "ships/lakatoi"),
    "wakataua":        ("Waka taua", "combat", "galley", "lateen", 22.0, 1.9, 12, 14, 1, "tiller", "ships/wakataua"),
    # Stage 1.51: Melanesia and Ezo
    "masawa":          ("Masawa", "adventure", "barca", "lateen", 13.0, 4.4, 10, 3, 1, "tiller", "ships/masawa"),
    "tomoko":          ("Tomoko", "combat", "galley", "square", 15.0, 1.4, 8, 12, 1, "tiller", "ships/tomoko"),
    "itaomachip":      ("Itaomachip", "cargo", "barca", "square", 11.0, 2.2, 10, 3, 1, "tiller", "ships/itaomachip"),
    # Stage 1.52: the Pacific coast of the Americas
    "balsa":           ("Balsa raft", "cargo", "barca", "square", 14.0, 5.6, 25, 0, 0, "tiller", "ships/balsa"),
    "tomol":           ("Tomol", "adventure", "barca", "square", 8.0, 1.3, 3, 3, 1, "tiller", "ships/tomol"),
    "tluu":            ("Tluu", "combat", "galley", "square", 16.0, 2.0, 10, 9, 1, "tiller", "ships/tluu"),
    "acalli":          ("Acalli", "cargo", "barca", "square", 14.0, 2.0, 8, 8, 1, "tiller", "ships/acalli"),
    # Stage 1.53: the Caribbean
    "canoa":           ("Canoa", "cargo", "barca", "square", 18.0, 2.4, 14, 11, 1, "tiller", "ships/canoa"),
    "chem":            ("Chem", "cargo", "barca", "square", 20.0, 2.5, 16, 12, 1, "tiller", "ships/chem"),
    "twincanoe":       ("Twin Canoe", "cargo", "barca", "square", 12.0, 3.2, 8, 5, 1, "tiller", "ships/twincanoe"),
    "igara":           ("Igara", "combat", "galley", "square", 15.0, 1.6, 7, 9, 1, "tiller", "ships/igara"),
    "birchbark":       ("Birchbark Canoe", "cargo", "barca", "square", 8.0, 1.2, 3, 3, 1, "tiller", "ships/birchbark"),
    "mishoon":         ("Mishoon", "cargo", "barca", "square", 11.0, 1.0, 5, 5, 1, "tiller", "ships/mishoon"),
    "barkcanoe":       ("Bark Canoe", "cargo", "barca", "square", 6.5, 1.0, 2, 2, 1, "tiller", "ships/barkcanoe"),
    "dalca":           ("Dalca", "cargo", "barca", "square", 10.0, 1.4, 4, 4, 1, "tiller", "ships/dalca"),
    "wampo":           ("Wampo", "cargo", "barca", "square", 9.0, 1.0, 4, 4, 1, "tiller", "ships/wampo"),
    "piragua":         ("Piragua", "combat", "galley", "square", 14.0, 1.8, 8, 9, 1, "tiller", "ships/piragua"),
    "rowboat":         ("Rowboat", "adventure", "barca", "square", 5.0, 1.7, 1, 1, 0, "tiller", "ships/rowboat"),
    # Stage 2.20: ships that come after 1502 (the list in GUIDE.md); see LATER below
    "galleass":        ("Galleass", "combat", "galley", "lateen", 50.0, 9.2, 700, 20, 5, "tiller", "ships/galleass"),
    "santisimaTrinidad": ("Santísima Trinidad", "combat", "galleon", "square", 61.4, 16.2, 2900, 0, 0, "wheel", "ships/santisimaTrinidad"),
    # an easter egg (hidden: in no shipyard and not in the handling test): the rowboat, rowed from inside a red tube
    "tubeboat":        ("Tubeboat", "adventure", "barca", "square", 5.0, 1.7, 1, 1, 0, "tiller", "ships/tubeboat"),
}
## Hand-set values where the size formulas don't fit (the rowboat: one man, no guns, oars only, free).
OVERRIDES = {"rowboat": {"speed": 0.0, "crew_min": 1, "crew_max": 1, "cargo": 4, "cannons": 0, "hull_hp": 15, "price": 0, "turn": 1.8,
                         "accel": 0.5, "sail_rate": 0.5},
             # Stage 2.04: a war galley of 1502 had her great gun and four or six lesser ones ahead, and light pieces over them
             "galley": {"cannons": 12}, "bastarda": {"cannons": 14},
             "knarr": {"cannons": 0}, "djerm": {"cannons": 0}, "caique": {"cannons": 0}, "mtepe": {"cannons": 0}, "dhoni": {"cannons": 0}, "jong": {"cannons": 2}, "wangkang": {"cannons": 2},
             # Stage 1.46: the Ming navy's bronze fire-tubes; the Joseon navy's chongtong; no guns at all in Japan until 1543
             "fuchuan": {"cannons": 8}, "shachuan": {"cannons": 2}, "maengseon": {"cannons": 4}, "jounseon": {"cannons": 0},
             "kenminsen": {"cannons": 0}, "sekibune": {"cannons": 0}, "kobaya": {"cannons": 0},
             # Stage 1.47: the Pomors went to sea unarmed; a lodya might carry a pair of light pieces
             "koch": {"cannons": 0}, "lodya": {"cannons": 2}, "ushkuy": {"cannons": 0}, "shnyaka": {"cannons": 0}, "skuta": {"cannons": 0}, "femboring": {"cannons": 0},
             # Stage 1.50: no iron, no guns in the Pacific
             "tongiaki": {"cannons": 0}, "kaulua": {"cannons": 0}, "proa": {"cannons": 0}, "lakatoi": {"cannons": 0}, "wakataua": {"cannons": 0},
             "masawa": {"cannons": 0}, "tomoko": {"cannons": 0}, "itaomachip": {"cannons": 0},
             "balsa": {"cannons": 0}, "tomol": {"cannons": 0}, "tluu": {"cannons": 0}, "acalli": {"cannons": 0}, "canoa": {"cannons": 0}, "piragua": {"cannons": 0},
             "chem": {"cannons": 0}, "twincanoe": {"cannons": 0}, "igara": {"cannons": 0},
             "birchbark": {"cannons": 0}, "mishoon": {"cannons": 0}, "barkcanoe": {"cannons": 0}, "dalca": {"cannons": 0},
             "wampo": {"cannons": 0}}
## Stage 2.20: ships of later than 1502. TEMPORARY, while they are tried: free (price 0), and to be had at Lisbon's yard only, whoever is king there; nobody else sails them, and
## no yard builds them to order. When the story's clock runs, take a ship out of LATER, give her yards in the port tables, and she has the price her size gives her.
LATER = {"galleass": 1535, "santisimaTrinidad": 1769}               # ship: the year she comes in
UNTIL = {"galleass": 1718, "santisimaTrinidad": 1805}               # ... and the last year such a ship was in use: she takes guns as late as that. All others: 1502 (Stage 2.81)
OVERRIDES["galleass"] = {"cannons": 40, "bow_guns": 10}
# Stage 2.24: 134 ports on four decks (the return of 19 October 1805), some 1,050 people at Trafalgar; so slow and unhandy, above all in light winds, that the fleet called her El Ponderoso.
# (the size formulas are for ships of 1502: her speed and turning are set by hand, a little under the great ship's)
OVERRIDES["santisimaTrinidad"] = {"cannons": 134, "crew_max": 1048, "crew_min": 260, "speed": 13.4, "turn": 0.42, "accel": 0.036, "sail_rate": 0.10}
TUBEBOAT_HIDDEN = False      # TEMPORARY (Stage 1.26c): offered in the port screen's Ships tab for testing; set True to hide it again
# Stage 2.15: no more people than can sit down in them
for _k, _n in {"barkcanoe": (4, 7), "masawa": (9, 14), "birchbark": (7, 12), "tomoko": (28, 38), "proa": (6, 11)}.items(): OVERRIDES.setdefault(_k, {}).update(crew_min=_n[0], crew_max=_n[1])
OVERRIDES["tubeboat"] = dict(OVERRIDES["rowboat"], hidden=TUBEBOAT_HIDDEN, crew_hidden=True)
## What the sails carry (Godot shows the mark only under the ship's own colours; see scripts/npc_ships.gd).
SAIL_MARK = {"crayer": "george", "balinger": "george", "bark": "george", "greatShip": "george", "cog": "stripes", "knarr": "stripes",
             "nef": "none", "barque": "none", "pinasse": "none", "carraque": "none", "hulk": "none", "buss": "none", "birlinn": "none",
             "fragata": "none", "galiot": "none", "rowboat": "none", "tubeboat": "none",
             "galeaGrossa": "none", "galleass": "none", "santisimaTrinidad": "none", "bastarda": "none", "tarida": "none", "naveLatina": "none", "marciliana": "none",
             "caramoussal": "none", "feluca": "none", "djerm": "none", "caique": "none",
             "sambuk": "none", "mtepe": "none", "parao": "none", "dhoni": "none", "lancaran": "none", "jong": "none", "wangkang": "none", "ghe": "none", "korakora": "none", "karakoa": "none", "balangay": "none",
             "fuchuan": "none", "shachuan": "none", "kenminsen": "none", "sekibune": "none", "kobaya": "none", "maengseon": "none", "jounseon": "none",
             "koch": "none", "lodya": "none", "ushkuy": "none", "shnyaka": "none", "skuta": "none", "femboring": "none",
             "tongiaki": "none", "kaulua": "none", "proa": "none", "lakatoi": "none", "wakataua": "none", "masawa": "none", "tomoko": "none", "itaomachip": "none",
             "balsa": "none", "tomol": "none", "tluu": "none", "acalli": "none", "canoa": "none", "piragua": "none", "chem": "none", "twincanoe": "none", "igara": "none", "birchbark": "none", "mishoon": "none", "barkcanoe": "none", "dalca": "none", "wampo": "none"}
OAR_SPEED = {"bergantim": (13.0, 140), "barinel": (8.0, 150), "fusta": (13.0, 150), "galley": (14.0, 120), "balinger": (11.0, 150),
             "pinasse": (11.5, 150), "birlinn": (12.0, 160), "fragata": (12.0, 140), "galiot": (13.5, 150), "rowboat": (6.0, 600), "tubeboat": (6.0, 600),
             "galeaGrossa": (10.5, 120), "bastarda": (14.0, 120), "tarida": (9.0, 130), "feluca": (11.5, 150), "galleass": (8.5, 110), "caique": (9.0, 300),
             "parao": (13.5, 150), "lancaran": (12.5, 150), "ghe": (13.0, 150), "korakora": (14.0, 150), "karakoa": (13.5, 150),
             "sekibune": (13.5, 150), "kobaya": (14.5, 140), "maengseon": (10.0, 150),
             "koch": (6.5, 200), "ushkuy": (12.5, 170), "shnyaka": (10.0, 220), "skuta": (5.5, 240), "femboring": (9.5, 220),
             "tongiaki": (6.5, 220), "kaulua": (8.0, 220), "proa": (7.0, 240), "wakataua": (13.0, 180),
             "masawa": (7.0, 240), "tomoko": (13.5, 180), "itaomachip": (6.5, 240),
             "tomol": (9.0, 240), "tluu": (12.0, 200), "acalli": (9.0, 240),
             "canoa": (10.0, 220), "piragua": (12.0, 200), "chem": (9.5, 240), "twincanoe": (8.0, 220), "igara": (11.0, 210), "birchbark": (9.0, 240), "mishoon": (8.0, 220), "barkcanoe": (8.0, 220), "dalca": (8.5, 240), "wampo": (8.0, 220)}   # (speed, endurance s)
NATION = {"crayer": "England", "balinger": "England", "bark": "England", "greatShip": "England",
          "nef": "France", "barque": "France", "pinasse": "France", "carraque": "France",
          "cog": "Hanse", "hulk": "Hanse", "buss": "Netherlands", "knarr": "Norway", "birlinn": "Scotland",
          "fragata": "Aragon", "galiot": "Morocco", "rowboat": "any", "tubeboat": "any",
          "galeaGrossa": "Venice", "galleass": "Venice", "santisimaTrinidad": "Castile", "bastarda": "Ottoman", "tarida": "Ottoman", "naveLatina": "Venice", "marciliana": "Venice",
          "caramoussal": "Ottoman", "feluca": "Genoa", "djerm": "Mamluk", "caique": "Ottoman",
          "sambuk": "Arabia", "mtepe": "Swahili coast", "parao": "Malabar", "dhoni": "Maldives", "lancaran": "Malacca", "jong": "Java, Pegu and the Malay ports", "wangkang": "Siam and Dai Viet", "ghe": "Dai Viet and Champa",
          "korakora": "Ternate, Tidore and the Moluccas", "karakoa": "Cebu and the Visayas", "balangay": "the Philippines and Sulu",
          "fuchuan": "Ming China (Fujian)", "shachuan": "Ming China (the Yangtze and the north)", "kenminsen": "Japan", "sekibune": "Japan",
          "kobaya": "Japan", "maengseon": "Joseon Korea", "jounseon": "Joseon Korea",
          "koch": "the Pomors of the White Sea", "lodya": "the Pomors of the White Sea", "ushkuy": "Novgorod and the Russian north",
          "shnyaka": "the Pomors (the Murman cod fishery)", "skuta": "the peasants of Sweden, Finland and Åland", "femboring": "Norway (Nordland and Lofoten)",
          "tongiaki": "Tonga, Samoa, Fiji and the Society Islands", "kaulua": "Hawai'i", "proa": "the Chamorros and the Carolines",
          "lakatoi": "the Motu of Papua", "wakataua": "the Maori of Aotearoa",
          "masawa": "the Massim islands (the kula ring)", "tomoko": "the Solomon Islands (New Georgia)", "itaomachip": "the Ainu of Ezo",
          "balsa": "the Manteno and the Chincha (Ecuador and Peru)", "tomol": "the Chumash of California",
          "tluu": "the Haida and the North-West Coast", "acalli": "Mesoamerica and the Isthmus",
          "canoa": "the Taino of the Greater Antilles", "piragua": "the Kalinago of the Lesser Antilles",
          "chem": "the Maya of Yucatan and the Gulf", "twincanoe": "the Calusa of Florida",
          "igara": "the Tupi of Brazil", "birchbark": "the Mi'kmaq, Innu, Beothuk and the St Lawrence",
          "mishoon": "the Algonquians and the peoples of the south-east",
          "barkcanoe": "the Yaghan and Kawesqar of Tierra del Fuego", "dalca": "the Chono and the Huilliche of Chiloe",
          "wampo": "the Mapuche and Huilliche of Chile"}   # where built; the rest Portuguese/Iberian
ERA = {"cog": "13th–14th c.", "knarr": "Norse, 9th–14th c.", "nef": "13th–15th c.", "hulk": "15th c.", "balinger": "14th–15th c.",
       "birlinn": "12th–17th c.", "tarida": "12th–16th c.", "naveLatina": "13th–15th c.",
       "ushkuy": "14th–15th c."}       # older designs still to be met with (shown in the ship summary)

DOC = ("Ship types (generated by tools/data/build_ship_stats.py — edit there). class = adventure | cargo | combat | courier "
       "(see ship_classes.json). speed = top speed under full sail at 100% efficiency (world units/s; knots = speed * 0.5). "
       "accel = how quickly speed approaches its target (1/s). sail_rate = fraction of full sail set or furled per second. "
       "turn = turn rate multiplier. oar_speed > 0: can row (R); oar_endurance = seconds before the rowers tire. "
       "hull_hp = durability, cargo = hold capacity in cargo units (one unit of goods, or of food or water = 100 rations; every hold takes 33 days' food and water for 60% of her crew in at most half its space), cannons = the most guns she can carry, in sets fitted to her cannon slots (guns.json), crew_min/crew_max include rowers; "
       "crew_min is never below 20 % of crew_max, the fewest hands that can sail her (see Ship.crew_effect). "
       "slots = places for ship components of each kind (see slots() in the script). "
       "later = she comes in that year only: for now free at Lisbon, for trying out. bow_guns = of her cannons, how many fire ahead (a galley without it has them all there). "
       "gun_tons = tonnes of guns she can carry, gun_max = kg of the heaviest single gun she can mount, until = the last year whose guns she takes (without it 1502). "
       "model = glb under assets/models/. steering = 'tiller', 'whipstaff' or 'wheel'.")


## Provisions (Stage 1.21). Food and water are carried as cargo: one unit of either feeds one hand for
## RATIONS_PER_UNIT days. Every hold is made big enough that provisions for SUPPLY_DAYS at SUPPLY_CREW of her full
## complement take at most SUPPLY_SHARE of it, so a well-found ship always has room to spare for trade.
RATIONS_PER_UNIT = 100                    # Stage 1.59: was 30 (and SUPPLY_DAYS 10) -- the same space, so no hold changes
SUPPLY_DAYS = 10 * RATIONS_PER_UNIT / 30
SUPPLY_CREW = 0.6
SUPPLY_SHARE = 0.5


def supply_units(crew_max, days=SUPPLY_DAYS, share=SUPPLY_CREW):
    """Cargo units of food plus water for `share` of the crew for `days`."""
    return 2.0 * crew_max * share * days / RATIONS_PER_UNIT


def stats(i, h):
    name, cls, hull, rig, L, B, T, oars, per_oar, steering, model = h
    c = CLASSES[cls]
    galley = hull == "galley"
    speed0 = (14 + 1.2 * L / B + 0.08 * L - 0.012 * T) * 1.1 * (0.78 if galley else 1.0)
    rowers = oars * 2 * per_oar
    oar_speed, oar_end = OAR_SPEED.get(i, (0.0, 0))
    guns = (1.5 + T / 16) * c["guns"]
    return {
        "name": name, "class": cls, "hull": hull, "rig": rig, "length": L, "beam": B, "tons": T,
        "speed": round(speed0 * c["speed"], 1),
        # Stage 1.24b: floored, so the heaviest hulls (the 600 t great ship) still gather way — the straight line
        # went negative past 566 t and the ship could never move
        "accel": round(max(0.06, 0.34 - 0.0006 * T) * c["accel"], 3),
        "sail_rate": round(max(0.12, 0.42 - 0.0007 * T) * (1.1 if cls == "courier" else 1.0), 3),
        "turn": round((1.55 - 0.022 * L) * c["turn"] + (0.15 if oars else 0.0), 2),
        "oar_speed": oar_speed, "oar_endurance": oar_end,
        "crew_min": max(max(3, round((2 + 0.06 * T) * c["crew"])) + rowers, math.ceil(0.2 * (round((10 + 0.35 * T) * c["crew"]) + rowers))),
        "crew_max": round((10 + 0.35 * T) * c["crew"]) + rowers,
        "cargo": hold(T, c, round((10 + 0.35 * T) * c["crew"]) + rowers),
        "cannons": max(1, round(guns)),
        "hull_hp": round((30 + 1.05 * T) * c["hp"]),
        "price": int(round(((300 + 85 * T) * c["price"] + 20 * guns) / 100.0) * 100),
        "model": model, "steering": steering, "origin": NATION.get(i, "Iberia"), "sail_mark": SAIL_MARK.get(i, "christ"),
        **({"era": ERA[i]} if i in ERA else {}),
    }


def hold(T, c, crew_max):
    base = round(1.15 * T * c["cargo"])
    floor = math.ceil(supply_units(crew_max) / SUPPLY_SHARE)
    return max(base, floor)


## Slots for ship components (Stage 1.73; the screen is scripts/fittings_panel.gd, the rules scripts/ship_fittings.gd).
## How many of each kind a ship has follows from her weight, her class and the guns she was built for:
##   armor   by weight, from 20 t (a canoe has none); a fighting ship has one more; a courier, built light, has none
##   sail    by weight; explorers from 50 t and couriers have one more, galley hulls (oars first) one less; none without sails
##   cannon  by the guns she carries (itself weight x class); a ship that carries no guns has nowhere to mount them
##   figurehead  one, on every ship (Stage 1.74)
##   special     special equipment: one on a large ship, LARGE tons or more (Stage 1.74)
## The barca (30 t) is the measure: one each of armor, sail and cannon. SLOTS_SET gives a ship other numbers by hand, e.g. {"nau": {"cannon": 4}}.
SLOTS_SET = {"santisimaTrinidad": {"cannon": 12}}          # (the heavier guns come twelve to a set at most: twelve sets for 134)
LARGE = 150


## Stage 2.81: what guns she can bear. gun_tons: all of them together (barrels, in tonnes of 1000 kg), a share of her burden by what she was built for. The Santisima Trinidad had some 280 t of guns on
## 2,900 tons; the Vasa about 70 on 1,200, a merchantman rarely more than a thirtieth. gun_max: the heaviest single gun (kg) her deck and sides will stand: it grows as the root of her burden; a galley's
## lies along her keel, and may be half as heavy again, but all of them stand in her bow, so that together they weigh less; a boat with sides of sewn or lashed plank, or an outrigger, bears half.
GUN_SHARE = {"combat": .100, "adventure": .085, "cargo": .040, "courier": .065}
LIGHT_BUILT = {"parao", "korakora", "karakoa", "balangay", "ghe", "lancaran", "sambuk", "mtepe", "dhoni"}


def bears(i, s):
    if s["cannons"] == 0: return {"gun_tons": 0, "gun_max": 0}
    T = s["tons"]; k = .5 if i in LIGHT_BUILT else 1.5 if s["hull"] == "galley" else .72 if s["class"] == "cargo" else 1.0
    return {"gun_tons": round(max(T * (min(.065, GUN_SHARE[s["class"]]) if s["hull"] == "galley" and i != "galleass" else GUN_SHARE[s["class"]]), s["cannons"] * .25), 1), "gun_max": int(round(min(4000, 150 * T ** .5 * k) / 10) * 10)}


def step(x, limits):
    """How many of `limits` x has reached."""
    return sum(x >= l for l in limits)


def slots(i, s):
    T, cls, guns = s["tons"], s["class"], s["cannons"]
    armor = 0 if cls == "courier" else step(T, (20, 60, 150, 300, 500)) + (1 if cls == "combat" and T >= 20 else 0)
    sail = 1 + step(T, (50, 150, 300))
    sail += 1 if cls == "courier" or (cls == "adventure" and T >= 50) else 0
    sail = max(1, sail - 1) if s["hull"] == "galley" and cls != "courier" else sail
    if s["speed"] <= 0:
        sail = 0
    cannon = step(guns, (1, 4, 9, 18, 30, 45))
    return {"armor": armor, "sail": sail, "cannon": cannon, "figurehead": 1, "special": int(T >= LARGE), **SLOTS_SET.get(i, {})}


ships = {"_doc": DOC}
for i, h in HULLS.items():
    ships[i] = stats(i, h)
    ships[i].update(OVERRIDES.get(i, {}))
    if i in LATER: ships[i].update(price=0, later=LATER[i])
    ships[i]["slots"] = slots(i, ships[i])
    ships[i]["cannons"] += ships[i]["cannons"] % 2            # (Stage 1.93: guns come in pairs, one for each side)
    ships[i].update(bears(i, ships[i]))
    if i in UNTIL: ships[i]["until"] = UNTIL[i]
out = os.path.join(ROOT, "godot", "data")
with open(os.path.join(out, "ships.json"), "w") as f:
    f.write("{\n")
    items = list(ships.items())
    for k, (key, v) in enumerate(items):
        f.write(" %s: %s%s\n" % (json.dumps(key), json.dumps(v, ensure_ascii=False), "," if k < len(items) - 1 else ""))
    f.write("}\n")
json.dump({k: {kk: vv for kk, vv in v.items()} for k, v in CLASSES.items()}, open(os.path.join(out, "ship_classes.json"), "w"), indent=1)
print("%-16s %-9s %5s %5s %5s %5s %5s %5s %6s %8s %8s" % ("ship", "class", "hp", "cargo", "guns", "speed", "turn", "crew", "price", "10d@60%", "spare"))
for i in HULLS:
    s = ships[i]
    need = supply_units(s["crew_max"])
    print("%-16s %-9s %5d %5d %5d %5.1f %5.2f %2d-%-3d %6d %8.1f %7.0f%%" % (i, s["class"], s["hull_hp"], s["cargo"], s["cannons"], s["speed"], s["turn"], s["crew_min"], s["crew_max"], s["price"], need, 100 * (1 - need / s["cargo"])))
