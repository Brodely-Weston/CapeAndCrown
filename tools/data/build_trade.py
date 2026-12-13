"""
Cape & Crown — trade goods and what every settlement makes and wants (Stage 1.27). Writes godot/data/goods.json and the
"sells" / "demand" / "shuns" of every port in tools/terrain/ports_src.json and godot/data/ports.json.

    python tools/data/build_trade.py

Two kinds of trade goods:

    general    everyday bulk goods (grain, salt, fish, wine, timber...). Every market deals in them, a little of each
               even where nobody makes them; small towns make and want mostly these.
    specialty  the regional goods (spices, sugar, dyes, alum, tin, stockfish...). Only a town that makes one sells it,
               and only a town that wants one buys it: elsewhere it is not traded at all.

The shape of trade: small towns each make one or two things the region was known for c.1502 and want the
everyday goods they lack; the capitals make one or two finished or imported luxuries and want many specialties
(the raw materials of their workshops and the luxuries of their courts). No production chains yet: the
lists only say who has what and who wants what.

PORTS below: (makes, wants, shuns). "wants" maps a good to how keenly (1.2 mild .. 1.6 desperate). "shuns" are
general goods a market won't deal in (wine and beer in the Muslim ports). The notes are the history behind each
line; edit them freely and re-run.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# id: (name, base price in ducats per cargo unit, icon, kind, blurb)
GOODS = {
    # --- provisions (sold everywhere, eaten at sea)
    "food":   ("Food", 14, "🍞", "supply", "Ship's biscuit, salt meat, beans and oil: one unit feeds a hand for thirty days."),
    "water":  ("Water", 5, "💧", "supply", "Fresh water in casks: one unit waters a hand for thirty days."),
    # --- general goods
    "wheat":  ("Grain", 30, "🌾", "general", "Wheat, rye and barley. Towns that can't feed themselves pay well for it."),
    "salt":   ("Salt", 25, "🧂", "general", "Sea salt from the pans, for the fisheries and every larder."),
    "fish":   ("Salt Fish", 35, "🐟", "general", "Salted herring, pilchards, hake and tunny in barrels."),
    "wine":   ("Wine", 60, "🍷", "general", "Casks of wine from the vineyards of the south and of France."),
    "oil":    ("Olive Oil", 55, "🫒", "general", "For lamps and kitchens, and for the clothworkers who grease the wool."),
    "beer":   ("Beer", 30, "🍺", "general", "Hopped beer of Holland and the Hanse, which keeps at sea."),
    "timber": ("Timber", 35, "🪵", "general", "Oak, pine and fir: planks, beams and masts."),
    "tar":    ("Pitch & Tar", 40, "🛢️", "general", "Naval stores from the northern pine forests, for every ship's seams and rigging."),
    "wool":   ("Wool", 70, "🧶", "general", "Raw fleeces, sorted and baled for the looms."),
    "leather":("Hides", 80, "🟫", "general", "Ox and goat hides, raw and tanned."),
    "iron":   ("Iron", 90, "⚒️", "general", "Bar iron and ironware: nails, anchors, tools."),
    # --- specialties
    "pepper": ("Pepper", 260, "🌶️", "specialty", "Black pepper from Malabar, landed at Lisbon by the India fleets."),
    "sugar":  ("Sugar", 120, "🍬", "specialty", "Loaf sugar from the mills of Madeira, the Canaries, Valencia, Sicily, Crete and Cyprus."),
    "silk":   ("Silk", 200, "🎀", "specialty", "Raw and woven silk of Valencia and Granada, Calabria, Bursa and Syria."),
    "coral":  ("Red Coral", 180, "🪸", "specialty", "Fished off Catalonia, Sardinia, Barbary and the Strait; wanted for rosaries and for the India and Levant trades."),
    "orchil": ("Orchil Dye", 140, "🟣", "specialty", "A purple dye made from lichen gathered on the cliffs of the Canaries."),
    "kermes": ("Kermes Grain", 210, "🔴", "specialty", "The scarlet 'grain' dye, gathered from the oak scrub of Andalusia."),
    "woad":   ("Woad", 65, "🔵", "specialty", "Blue dye balls from the woad fields of Picardy."),
    "alum":   ("Alum", 75, "🧊", "specialty", "From the papal mines of Tolfa and the new ones of Mazarrón: the mordant every dyer needs to fix a colour."),
    "cloth":  ("Woollen Cloth", 110, "🧵", "specialty", "Broadcloth and kerseys from the looms of England and Flanders."),
    "linen":  ("Linen & Canvas", 85, "⛵", "specialty", "Breton canvas and Holland linen: sailcloth, sheets and shirts."),
    "tin":    ("Tin", 95, "🪙", "specialty", "Ingots from the stannaries of Cornwall and Devon, for bronze and pewter."),
    "lead":   ("Lead", 50, "🔘", "specialty", "Pigs of lead from the Mendips and the Pennines, for roofs, pipes and shot."),
    "copper": ("Copper", 120, "🟠", "specialty", "German and Hungarian copper sold at Antwerp, and Anatolian copper from Sinop; it buys spices in India and Egypt."),
    "coal":   ("Sea Coal", 15, "⚫", "specialty", "Coal from the Tyne and the Forth, shipped by sea to fire forges and hearths."),
    "furs":   ("Furs", 230, "🦊", "specialty", "Sable, marten and squirrel from the Baltic and Norway, and from the steppe by way of Kaffa."),
    "stockfish": ("Stockfish", 45, "🎣", "specialty", "Cod dried hard on the racks of Norway and the Faroes; it keeps for years."),
    "wax":    ("Beeswax", 130, "🕯️", "specialty", "For church candles and seals, from Barbary and the Baltic."),
    "soap":   ("Castile Soap", 55, "🧼", "specialty", "The white olive-oil soap of Seville."),
    "cork":   ("Cork", 22, "🪹", "specialty", "Bark of the Alentejo cork oaks: floats, stoppers and soles."),
    "fruit":  ("Figs & Raisins", 45, "🍇", "specialty", "Dried figs, raisins and almonds of Málaga and the Algarve."),
    "dates":  ("Dates", 50, "🌴", "specialty", "From the oases beyond the Atlas, by caravan to the Barbary ports."),
    "saffron":("Saffron", 320, "🌼", "specialty", "Hand-picked from the crocus fields of Aragon; worth more than pepper by weight."),
    # --- the Levant (Stage 1.32)
    "spices": ("Cloves & Nutmeg", 340, "🧄", "specialty", "The fine spices of the Indies (cloves, nutmeg, mace, cinnamon), up the Red Sea to Alexandria and Beirut."),
    "cotton": ("Cotton", 60, "☁️", "specialty", "Raw cotton of Syria, Cyprus, Malta and Anatolia, for the fustian weavers of Italy and Germany."),
    "mastic": ("Mastic", 260, "💧", "specialty", "The fragrant resin of Chios' lentisk trees, grown nowhere else: chewed, burnt and taken as medicine."),
    "glass":  ("Venetian Glass", 150, "🍶", "specialty", "Mirrors, beads and crystal from the furnaces of Murano."),
    "carpets":("Carpets", 190, "🧺", "specialty", "Knotted carpets of Anatolia, the pride of every Italian merchant's table."),
    "incense":("Incense & Drugs", 160, "🪔", "specialty", "Frankincense, myrrh, rhubarb and aloes of Arabia and the Indies, sold at Alexandria."),
    "silver": ("Balkan Silver", 300, "🥈", "specialty", "Bar silver from the mines of Serbia and Bosnia, shipped from Ragusa."),
}

M = ("wine", "beer")   # Muslim ports' markets don't deal in these

# port id: (makes, wants {good: keenness}, shuns, note)
PORTS = {
    # ---------------------------------------------------------------- Portugal
    "lisbon": (["pepper", "salt"], {"copper": 1.6, "linen": 1.4, "cloth": 1.4, "coral": 1.4, "tin": 1.25, "lead": 1.25, "wheat": 1.5, "tar": 1.3, "timber": 1.3}, [],
        "Pepper from the India fleets (from 1501), Setúbal salt. Copper, lead, coral and cloth are what the Portuguese traded in India "
        "and Guinea; canvas and naval stores fit out the fleets; Lisbon never grew enough grain."),
    "porto": (["wine", "fish", "timber"], {"iron": 1.4, "wheat": 1.4, "salt": 1.3, "tar": 1.25}, [],
        "Douro wine, fish, and timber for the Douro shipyards; Basque iron and grain came in."),
    "lagos": (["fruit", "fish"], {"cloth": 1.45, "copper": 1.4, "linen": 1.3, "wheat": 1.4, "iron": 1.3}, [],
        "Algarve figs, almonds and tunny. As the old base of the Guinea trade it wanted cloth and brass and copper for the "
        "African coast."),
    "tavira": (["fruit", "salt", "fish"], {"wheat": 1.4, "iron": 1.3, "timber": 1.25}, [],
        "Tunny fisheries (almadravas), salt pans, figs and almonds."),
    "sines": (["cork", "fish"], {"wheat": 1.4, "wine": 1.25, "iron": 1.3}, [],
        "The harbour of the Alentejo cork forests; cork went to England and Flanders."),
    "nazare": (["fish", "salt"], {"wheat": 1.35, "timber": 1.3, "iron": 1.25}, [],
        "A fishing village on a beach."),
    "funchal": (["sugar", "wine", "timber"], {"wheat": 1.6, "cloth": 1.3, "iron": 1.35, "fish": 1.3, "salt": 1.2}, [],
        "Madeira: the great sugar island of the age, named for its woods. Its grain came from the Azores and Portugal."),
    "ceuta": (["coral", "fish"], {"wheat": 1.6, "wine": 1.35, "oil": 1.3, "iron": 1.3, "timber": 1.25}, [],
        "A Portuguese garrison living on shipped-in supplies; coral was fished in the Strait."),
    "asilah": (["wheat", "leather", "wax"], {"cloth": 1.35, "iron": 1.3, "oil": 1.25, "wine": 1.25}, [],
        "Portuguese Arzila bought grain, hides and wax from the country around it."),
    # ---------------------------------------------------------------- Castile
    "seville": (["soap", "kermes", "oil", "wine"], {"cloth": 1.45, "linen": 1.4, "pepper": 1.4, "wax": 1.35, "lead": 1.25, "dates": 1.2,
        "timber": 1.35, "tar": 1.35, "iron": 1.3, "fish": 1.3}, [],
        "Andalusian olive oil and Jerez wine, the white soap of Seville and kermes grain. Northern cloth and linen, spices, wax for the "
        "churches, and naval stores for the Indies voyages came in."),
    "malaga": (["fruit", "wine", "silk", "oil"], {"iron": 1.35, "fish": 1.3, "wheat": 1.3, "timber": 1.2}, [],
        "Málaga raisins, wine and oil, and the silk of the old kingdom of Granada."),
    "cartagena": (["alum", "wool", "salt"], {"wheat": 1.4, "iron": 1.3, "wine": 1.2, "fish": 1.2}, [],
        "The alum of Mazarrón (worked from the 1460s) and Murcian wool."),
    "lacoruna": (["fish", "timber", "wine"], {"salt": 1.4, "oil": 1.3, "wheat": 1.3, "iron": 1.25}, [],
        "Galician hake and sardines, Ribeiro wine for England, oak and chestnut; salt for the fisheries came in."),
    "bilbao": (["iron", "wool", "fish"], {"wheat": 1.45, "wine": 1.35, "oil": 1.3, "salt": 1.25, "tar": 1.25}, [],
        "Basque bar iron, and Castilian merino wool shipped to Flanders by the Burgos merchants; the hills grew little grain."),
    "laspalmas": (["sugar", "orchil", "fish"], {"wheat": 1.45, "cloth": 1.3, "iron": 1.3, "wine": 1.25, "timber": 1.25}, [],
        "Gran Canaria: sugar mills, and orchil lichen from the cliffs."),
    "santacruz": (["sugar", "orchil"], {"wheat": 1.45, "cloth": 1.3, "iron": 1.3, "wine": 1.25}, [],
        "Tenerife, conquered 1496: new sugar plantations, and orchil."),
    # ---------------------------------------------------------------- Aragon
    "barcelona": (["coral", "saffron"], {"sugar": 1.35, "pepper": 1.35, "alum": 1.4, "orchil": 1.3, "kermes": 1.3, "silk": 1.25,
        "cotton": 1.25, "wool": 1.4, "wheat": 1.4, "leather": 1.25}, [],
        "Catalan coral fishing and the saffron of Aragon. Its cloth, silk and leather workshops wanted wool, hides, alum and dyes."),
    "valencia": (["silk", "sugar"], {"pepper": 1.35, "cloth": 1.3, "alum": 1.35, "wax": 1.3, "tin": 1.2, "dates": 1.25,
        "wheat": 1.5, "fish": 1.3}, [],
        "Valencian silk and the sugar of Gandía. The city imported grain, fish and northern goods."),
    "palma": (["salt", "oil", "wool"], {"wheat": 1.45, "iron": 1.3, "timber": 1.3, "fish": 1.25}, [],
        "Majorcan oil and wool, and the salt of Ibiza."),
    # ---------------------------------------------------------------- Barbary
    "safi": (["wheat", "leather", "wax"], {"cloth": 1.4, "linen": 1.3, "iron": 1.35, "timber": 1.2}, M,
        "Grain, Moroccan leather and wax, bought by Portuguese and Genoese for cloth and iron."),
    "algiers": (["wax", "dates", "leather"], {"cloth": 1.4, "silk": 1.3, "linen": 1.3, "iron": 1.4, "timber": 1.35}, M,
        "Wax, hides and Saharan dates. Cloth, linen, silk and iron came from Europe."),
    "oran": (["wheat", "wool", "dates"], {"cloth": 1.35, "linen": 1.25, "iron": 1.35}, M,
        "The port of Tlemcen: grain, wool and caravan goods."),
    # ---------------------------------------------------------------- England (and Calais, Wales, Ireland)
    "london": (["cloth", "beer"], {"spices": 1.4, "pepper": 1.45, "sugar": 1.4, "alum": 1.4, "woad": 1.35, "fruit": 1.35, "coal": 1.3, "soap": 1.25, "silk": 1.3, "furs": 1.25,
        "wine": 1.45, "oil": 1.35}, [],
        "English broadcloth, and beer from the Flemish brewers of Southwark. London wanted spices, sugar and fruit, "
        "Tyne coal, furs for the Skinners, and oil, alum and woad for its clothworkers."),
    "bristol": (["cloth", "lead", "leather"], {"wine": 1.5, "oil": 1.35, "woad": 1.35, "cork": 1.25, "stockfish": 1.3, "iron": 1.3}, [],
        "West Country cloth and Mendip lead; the great Gascon and Iberian wine port, which also imported woad and oil for "
        "the clothiers, cork, and stockfish (the Iceland trade)."),
    "southampton": (["wool", "cloth"], {"wine": 1.4, "alum": 1.35, "woad": 1.3, "soap": 1.2, "cork": 1.2, "oil": 1.3}, [],
        "Hampshire wool and kerseys. The Italian galleys called here with alum and sweet wines."),
    "plymouth": (["tin", "fish"], {"wine": 1.35, "linen": 1.3, "salt": 1.3, "wheat": 1.25}, [],
        "Devon tin and pilchards; Breton canvas and wine came in."),
    "falmouth": (["tin", "fish"], {"wheat": 1.35, "salt": 1.3}, [],
        "Cornish tin and pilchards."),
    "hull": (["lead", "wool", "cloth"], {"timber": 1.4, "tar": 1.4, "wine": 1.35, "iron": 1.3}, [],
        "Pennine lead, Yorkshire wool and cloth; Baltic timber, tar and Swedish iron came in."),
    "newcastle": (["coal", "wool"], {"wheat": 1.35, "wine": 1.25, "timber": 1.3}, [],
        "Sea coal from the Tyne, shipped to London, Flanders and France."),
    "yarmouth": (["fish", "wheat"], {"salt": 1.4, "timber": 1.3}, [],
        "The great autumn herring fair, and Norfolk grain."),
    "calais": (["wool", "leather"], {"wheat": 1.4, "beer": 1.3, "wine": 1.25, "coal": 1.25}, [],
        "The English wool staple on the Continent; the garrison lived on imports."),
    "milford": (["wool", "fish", "leather"], {"wine": 1.35, "salt": 1.3, "iron": 1.3}, [],
        "Welsh wool and hides."),
    "conwy": (["wool", "leather"], {"salt": 1.3, "wine": 1.25, "wheat": 1.3}, [],
        "North Welsh wool and hides."),
    "dublin": (["leather", "wool", "fish"], {"wine": 1.4, "salt": 1.3, "iron": 1.3, "cloth": 1.2}, [],
        "Irish hides, wool and fish."),
    "waterford": (["fish", "leather"], {"wine": 1.35, "salt": 1.3}, [],
        "Irish fish and hides for Bristol and France."),
    "galway": (["fish", "leather"], {"wine": 1.45, "salt": 1.3, "iron": 1.3}, [],
        "Salmon, herring and hides, traded for Spanish wine."),
    # ---------------------------------------------------------------- Scotland
    "edinburgh": (["coal", "wool"], {"cloth": 1.4, "pepper": 1.3, "sugar": 1.3, "linen": 1.25, "wine": 1.45, "iron": 1.35, "timber": 1.35}, [],
        "Leith shipped wool, hides and Forth coal, and brought back fine cloth, spices and wine from Flanders and France."),
    "aberdeen": (["fish", "wool", "leather"], {"wine": 1.35, "timber": 1.3, "iron": 1.3}, [],
        "Salmon, wool and hides."),
    "dundee": (["fish", "wool"], {"wine": 1.3, "timber": 1.3}, [],
        "Salmon and wool."),
    "ayr": (["fish", "leather"], {"salt": 1.3, "wine": 1.3}, [],
        "Herring and hides."),
    "kirkwall": (["fish", "wheat"], {"timber": 1.45, "salt": 1.3, "beer": 1.2}, [],
        "Orkney (Scottish since 1468): bere barley and fish; the islands have no trees."),
    # ---------------------------------------------------------------- the Low Countries
    "antwerp": (["copper", "cloth"], {"spices": 1.45, "glass": 1.25, "pepper": 1.45, "sugar": 1.4, "alum": 1.4, "tin": 1.3, "orchil": 1.3, "woad": 1.25,
        "saffron": 1.3, "coral": 1.2, "kermes": 1.3, "furs": 1.25, "wine": 1.35, "wool": 1.4}, [],
        "1502: the Portuguese spice staple has just come to Antwerp, and the Fuggers sell German copper there. Flemish "
        "cloth went out; spices, sugar, dyes, alum and English wool and tin came in."),
    "amsterdam": (["wheat", "fish", "beer", "tar"], {"salt": 1.4, "wine": 1.3, "wool": 1.25, "leather": 1.2, "stockfish": 1.2}, [],
        "Baltic grain and naval stores, herring and Holland beer."),
    "middelburg": (["wine", "salt"], {"wool": 1.35, "leather": 1.3, "wheat": 1.3, "timber": 1.25}, [],
        "The French wine staple and refined Zeeland salt; Scottish wool and hides came in."),
    "enkhuizen": (["fish"], {"salt": 1.4, "timber": 1.3, "wheat": 1.25}, [],
        "Herring busses."),
    # ---------------------------------------------------------------- France
    "saint_malo": (["linen", "salt", "fish"], {"wine": 1.3, "iron": 1.3, "timber": 1.25}, [],
        "Breton canvas, Bay salt and fish."),
    "brest": (["linen", "fish"], {"wine": 1.3, "iron": 1.3, "wheat": 1.2}, [],
        "Linen of the Léon, and fish."),
    "dieppe": (["woad", "fish"], {"salt": 1.35, "wine": 1.3, "timber": 1.2, "coal": 1.2}, [],
        "Herring, and the woad of Picardy for the dyers of Flanders and England."),
    # ---------------------------------------------------------------- the Hanse and Denmark-Norway
    "hamburg": (["furs", "wax", "beer", "iron"], {"cloth": 1.4, "stockfish": 1.3, "pepper": 1.35, "sugar": 1.3, "saffron": 1.3, "fruit": 1.25,
        "wine": 1.4, "salt": 1.35, "oil": 1.3}, [],
        "Hamburg beer, and Baltic furs, wax and Swedish iron. Cloth, Bergen stockfish, spices, saffron and wine came in."),
    "bergen": (["stockfish", "furs", "timber"], {"wheat": 1.55, "beer": 1.4, "cloth": 1.3, "salt": 1.3, "wine": 1.2}, [],
        "The Hanseatic kontor: Norwegian stockfish and furs for grain, beer and cloth."),
    "stavanger": (["timber", "fish", "tar"], {"wheat": 1.45, "salt": 1.3, "beer": 1.25}, [],
        "Norwegian timber for Scotland and Holland."),
    "ribe": (["leather", "wheat"], {"salt": 1.3, "wine": 1.25, "iron": 1.25}, [],
        "Jutland grain, and hides from the ox droves."),
    "torshavn": (["stockfish", "wool"], {"wheat": 1.5, "timber": 1.45, "salt": 1.3, "beer": 1.25}, [],
        "Faroese stockfish and wool; no grain, no trees."),
    # ---------------------------------------------------------------- the Mediterranean east (Stage 1.32)
    "marseille": (["coral", "wine", "oil"], {"spices": 1.35, "cloth": 1.3, "cotton": 1.25, "alum": 1.25, "wheat": 1.35, "timber": 1.25}, [],
        "Provençal coral fishing, wine and oil; Levant spices and cotton came in by the galleys of Jacques Cœur's successors."),
    "naples": (["silk", "wine"], {"spices": 1.4, "cloth": 1.4, "glass": 1.25, "wool": 1.3, "iron": 1.3, "timber": 1.2, "leather": 1.2}, [],
        "Calabrian silk and Greco wine. A great city of courtiers and lawyers: spices, fine cloth and Venetian glass."),
    "genoa": (["silk", "coral"], {"alum": 1.45, "mastic": 1.3, "spices": 1.35, "cotton": 1.3, "wool": 1.35, "wheat": 1.5, "timber": 1.3,
        "salt": 1.2, "wine": 1.2}, [],
        "Genoese velvets and damasks, and coral from the Barbary banks. Its dyers needed alum (its own Phocaea mines were lost "
        "to the Turks in 1455) and its fleets carried mastic, spices and cotton; the city never fed itself."),
    "chios": (["mastic", "silk"], {"wheat": 1.45, "cloth": 1.35, "iron": 1.3, "timber": 1.2, "wine": 1.2}, [],
        "The Maona's monopoly of mastic, and Chian silk. Grain and western cloth came in."),
    "ajaccio": (["timber", "wine", "fish"], {"wheat": 1.35, "cloth": 1.25, "iron": 1.3, "salt": 1.25}, [],
        "Corsican chestnut and oak, wine and fish."),
    "livorno": (["cloth", "silk"], {"wool": 1.5, "alum": 1.4, "kermes": 1.35, "woad": 1.25, "wheat": 1.4, "leather": 1.2}, [],
        "Florence's fine woollens and silks, made from English and Spanish wool dyed with alum, kermes and woad."),
    "civitavecchia": (["alum", "salt"], {"spices": 1.3, "incense": 1.4, "wax": 1.4, "cloth": 1.3, "wheat": 1.4, "wine": 1.2, "fish": 1.25}, [],
        "Tolfa alum, the Pope's monopoly since 1462. Rome wanted wax and incense for its churches, and spices and cloth for its court."),
    "ancona": (["wheat", "oil"], {"carpets": 1.3, "leather": 1.25, "wax": 1.3, "cotton": 1.25, "silver": 1.2, "iron": 1.3}, [],
        "Marche grain and oil, traded across the Adriatic for Balkan hides, wax and silver and Ottoman carpets."),
    "venice": (["glass", "salt"], {"spices": 1.5, "cotton": 1.4, "silk": 1.3, "alum": 1.35, "mastic": 1.25, "incense": 1.3, "silver": 1.3,
        "carpets": 1.25, "wheat": 1.45, "timber": 1.35, "wool": 1.3, "oil": 1.25}, [],
        "Murano glass and Chioggia salt. The Rialto bought everything the Levant sent: spices, cotton, silk, alum, mastic, "
        "incense; the Arsenal ate timber, and the city lived on imported grain."),
    "zara": (["salt", "fish"], {"wheat": 1.35, "cloth": 1.3, "iron": 1.25, "oil": 1.2}, [],
        "Salt from the pans of Pag and Dalmatian fish."),
    "brindisi": (["oil", "wheat"], {"timber": 1.3, "iron": 1.3, "cloth": 1.25, "salt": 1.2}, [],
        "Apulian oil and grain, the reason Venice took the Apulian ports."),
    "corfu": (["oil", "salt"], {"wheat": 1.45, "cloth": 1.3, "iron": 1.3, "timber": 1.2}, [],
        "Olive oil and salt; the garrison and fleet station lived on imported grain."),
    "zante": (["fruit", "oil"], {"wheat": 1.45, "cloth": 1.3, "iron": 1.25}, [],
        "Currants (the 'raisins of Corinth') and oil."),
    "nauplia": (["silk", "oil"], {"wheat": 1.35, "cloth": 1.3, "iron": 1.3, "wine": 1.2}, [],
        "Silk and oil of the Argolid."),
    "monemvasia": (["wine", "oil"], {"wheat": 1.5, "cloth": 1.3, "iron": 1.3, "timber": 1.25}, [],
        "Malvasia: the sweet malmsey named for the town."),
    "candia": (["wine", "sugar", "oil"], {"wheat": 1.45, "cloth": 1.35, "iron": 1.3, "timber": 1.35, "glass": 1.2}, [],
        "Cretan malmsey, sugar and oil; the island needed grain, timber and iron for its galleys."),
    "chania": (["oil", "wine"], {"wheat": 1.4, "cloth": 1.25, "iron": 1.25}, [],
        "Oil and wine of western Crete."),
    "famagusta": (["sugar", "cotton", "salt"], {"wheat": 1.35, "cloth": 1.4, "glass": 1.25, "iron": 1.3, "timber": 1.3}, [],
        "Cypriot sugar of the Cornaro plantations, cotton and the salt of Larnaca."),
    "ragusa": (["silver", "salt"], {"cloth": 1.45, "spices": 1.3, "cotton": 1.25, "glass": 1.2, "wheat": 1.5, "wool": 1.3, "leather": 1.25,
        "oil": 1.25}, [],
        "Silver of the Serbian and Bosnian mines, carried down by caravan, and the salt of Ston. The republic resold Italian cloth "
        "and Levant goods into the Balkans; it had little land and bought grain."),
    "constantinople": (["carpets", "silk"], {"cloth": 1.5, "glass": 1.35, "spices": 1.4, "tin": 1.35, "furs": 1.3, "wheat": 1.5, "timber": 1.3,
        "oil": 1.25, "iron": 1.3, "wool": 1.25}, [],
        "Anatolian carpets and the silks of Bursa. The capital wanted Italian and English cloth, Venetian glass, spices, tin for "
        "its foundries and furs for its courtiers' robes; the city ate the grain of Thrace and the Black Sea."),
    "gallipoli": (["fish", "wheat"], {"iron": 1.35, "tar": 1.35, "cloth": 1.3, "linen": 1.3}, [],
        "Fish and Thracian grain; the naval arsenal wanted iron, tar and sailcloth."),
    "salonica": (["cloth", "wheat"], {"wool": 1.4, "alum": 1.3, "kermes": 1.25, "iron": 1.25, "oil": 1.2}, [],
        "The woollens of the Sephardic weavers, and Macedonian grain."),
    "smyrna": (["fruit", "cotton"], {"cloth": 1.35, "iron": 1.3, "glass": 1.2, "wine": 1.2}, [],
        "Figs, raisins and cotton of the Aegean shore."),
    "karystos": (["wheat", "oil"], {"cloth": 1.3, "iron": 1.3, "salt": 1.25}, [],
        "Euboean grain and oil, and the green marble of the old quarries."),
    "modon": (["wine", "oil"], {"wheat": 1.35, "iron": 1.3, "cloth": 1.25}, [],
        "Morean wine (Romania) and oil."),
    "lepanto": (["timber", "wheat"], {"iron": 1.3, "cloth": 1.25, "salt": 1.25}, [],
        "Timber and grain of the Gulf of Corinth."),
    "valona": (["wheat", "leather"], {"iron": 1.3, "cloth": 1.3, "salt": 1.3}, [],
        "Albanian grain and hides."),
    "durazzo": (["wheat", "salt"], {"cloth": 1.3, "iron": 1.3, "oil": 1.2}, [],
        "Grain and salt."),
    "mytilene": (["oil", "fruit"], {"wheat": 1.4, "cloth": 1.3, "iron": 1.25}, [],
        "Lesbian oil and figs."),
    "antalya": (["timber", "leather", "wheat"], {"cloth": 1.35, "iron": 1.3, "sugar": 1.2, "linen": 1.2}, M,
        "Taurus timber, hides and grain, traded to Cyprus and Egypt."),
    "varna": (["wheat", "leather"], {"cloth": 1.35, "salt": 1.3, "iron": 1.3, "oil": 1.3}, [],
        "Bulgarian grain and hides for the capital."),
    "kaffa": (["furs", "fish", "wheat"], {"cloth": 1.45, "silk": 1.25, "wine": 1.3, "oil": 1.3, "iron": 1.25}, [],
        "Steppe furs, salted sturgeon and caviar, and grain."),
    "sinop": (["copper", "timber"], {"wheat": 1.35, "cloth": 1.3, "salt": 1.3, "oil": 1.2}, M,
        "Copper of the Küre mines, and Black Sea timber for the shipyards."),
    "trebizond": (["silk", "fruit"], {"cloth": 1.4, "tin": 1.25, "wheat": 1.35, "oil": 1.25, "salt": 1.25}, [],
        "Persian silk from Tabriz, and hazelnuts."),
    "rhodes": (["sugar", "wine"], {"wheat": 1.55, "iron": 1.45, "timber": 1.4, "cloth": 1.35, "wax": 1.3, "glass": 1.2, "tin": 1.25, "lead": 1.3}, [],
        "The Order's sugar and wine. A garrison island: grain, iron, timber, and lead and tin for its walls and guns."),
    "alexandria": (["spices", "incense", "wheat"], {"copper": 1.5, "coral": 1.45, "cloth": 1.45, "silver": 1.4, "tin": 1.3, "timber": 1.5,
        "iron": 1.4, "oil": 1.3, "fruit": 1.2}, M,
        "The spices and drugs of the Indies, and the grain of the Nile. Egypt paid for them in western copper, coral, cloth and "
        "silver, and bought timber and iron (it had neither)."),
    "damietta": (["sugar", "linen", "wheat"], {"timber": 1.45, "iron": 1.35, "oil": 1.3, "cloth": 1.25}, M,
        "Delta sugar, flax and linen, rice and grain."),
    "jaffa": (["cotton", "soap"], {"timber": 1.35, "iron": 1.3, "wheat": 1.25, "cloth": 1.25}, M,
        "Palestinian cotton and the olive-oil soap of Nablus."),
    "beirut": (["spices", "cotton"], {"cloth": 1.45, "copper": 1.4, "coral": 1.35, "silver": 1.3, "timber": 1.3, "iron": 1.3}, M,
        "Spices by the caravans from Damascus, and Syrian cotton."),
    "tripoli_syria": (["silk", "soap", "cotton"], {"cloth": 1.4, "copper": 1.3, "timber": 1.35, "iron": 1.3, "oil": 1.2}, M,
        "Syrian silk, soap and cotton."),
    "tunis": (["wax", "wool", "oil"], {"cloth": 1.45, "linen": 1.3, "silk": 1.25, "glass": 1.2, "iron": 1.4, "timber": 1.4, "wheat": 1.3}, M,
        "Wax, wool and oil, bought by Genoese, Venetian and Catalan merchants in the Funduqs for cloth, linen and iron."),
    "bona": (["coral", "leather", "wool"], {"cloth": 1.3, "iron": 1.3, "timber": 1.25}, M,
        "Coral of the Barbary banks, hides and wool."),
    "djerba": (["oil", "dates"], {"wheat": 1.4, "cloth": 1.3, "iron": 1.3, "timber": 1.3}, M,
        "Olive oil and dates."),
    "tripoli": (["dates", "wax", "leather"], {"cloth": 1.35, "iron": 1.35, "linen": 1.25, "wheat": 1.35, "timber": 1.3}, M,
        "Caravan goods from the Sahara: dates, wax and hides."),
    "cagliari": (["salt", "wheat", "coral"], {"cloth": 1.35, "iron": 1.3, "oil": 1.2, "wine": 1.2}, [],
        "Sardinian salt and grain, and Alghero coral."),
    "palermo": (["wheat", "sugar"], {"cloth": 1.4, "spices": 1.25, "linen": 1.25, "alum": 1.2, "timber": 1.3, "iron": 1.3}, [],
        "Sicily's grain (the 'granary of the Mediterranean') and the sugar of the Palermo mills."),
    "messina": (["silk", "wheat"], {"cloth": 1.35, "wool": 1.25, "iron": 1.3, "timber": 1.3, "wine": 1.2}, [],
        "Sicilian and Calabrian silk, shipped through the strait."),
    "syracuse": (["wheat", "salt", "fish"], {"iron": 1.3, "cloth": 1.25, "timber": 1.3}, [],
        "Grain, salt and tunny."),
    "malta": (["cotton", "fish"], {"wheat": 1.55, "timber": 1.4, "iron": 1.3, "wine": 1.2, "oil": 1.2}, [],
        "Maltese cotton; the island fed itself only a few months of the year."),
    "taranto": (["fish", "oil", "wool"], {"wheat": 1.3, "iron": 1.3, "cloth": 1.25, "timber": 1.25}, [],
        "Fish of the Mare Piccolo, Apulian oil and the wool of the Tavoliere flocks."),

}


def main():
    # goods.json
    out = {"_doc": "Trade goods (Stage 1.27, written by tools/data/build_trade.py). base = the price in ducats of one cargo "
                   "unit at a port holding a normal stock. kind: supply (provisions, sold everywhere), general (every market "
                   "deals in them) or specialty (only where made or wanted). Every good takes one cargo unit per unit."}
    for g, (name, base, icon, kind, blurb) in GOODS.items():
        e = {"name": name, "base": base, "icon": icon, "kind": kind, "blurb": blurb}
        if kind == "supply":
            e["supply"] = True
            e["rations"] = 30
        out[g] = e
    json.dump(out, open(os.path.join(ROOT, "godot/data/goods.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)

    # checks
    problems = []
    made, wanted = {}, {}
    for pid, (mk, wn, sh, note) in PORTS.items():
        for g in list(mk) + list(wn) + list(sh):
            if g not in GOODS or GOODS[g][3] == "supply":
                problems.append(f"{pid}: unknown good {g}")
        for g in mk: made.setdefault(g, []).append(pid)
        for g in wn: wanted.setdefault(g, []).append(pid)
        if set(mk) & set(wn): problems.append(f"{pid}: makes and wants {set(mk) & set(wn)}")
    for g, v in GOODS.items():
        if v[3] == "supply": continue
        if not made.get(g): problems.append(f"nobody makes {g}")
        if not wanted.get(g): problems.append(f"nobody wants {g}")

    for path, key in (("tools/terrain/ports_src.json", None), ("godot/data/ports.json", None)):
        full = os.path.join(ROOT, path)
        ports = json.load(open(full, encoding="utf-8"))
        ids = {p["id"] for p in ports}
        for pid in ids - set(PORTS): problems.append(f"{path}: no trade line for {pid}")
        for pid in set(PORTS) - ids: problems.append(f"{path}: trade line for unknown port {pid}")
        for p in ports:
            if p["id"] not in PORTS: continue
            mk, wn, sh, note = PORTS[p["id"]]
            p["sells"] = list(mk)
            p["demand"] = dict(wn)
            if sh: p["shuns"] = list(sh)
            else: p.pop("shuns", None)
            if p.get("kind") == "capital":
                spec_w = [g for g in wn if GOODS[g][3] == "specialty"]
                spec_m = [g for g in mk if GOODS[g][3] == "specialty"]
                if len(spec_w) < 3 or not 1 <= len(spec_m) <= 2:
                    problems.append(f"capital {p['id']}: makes {spec_m}, wants {spec_w}")
        json.dump(ports, open(full, "w", encoding="utf-8"), indent=1, ensure_ascii=False)

    for g in GOODS:
        if GOODS[g][3] == "supply": continue
        print(f"  {g:10s} {GOODS[g][3]:9s} made at {', '.join(made.get(g, []))}  |  wanted at {', '.join(wanted.get(g, []))}")
    if problems:
        print("PROBLEMS:\n  " + "\n  ".join(problems))
        raise SystemExit(1)
    print(f"{len(GOODS) - 2} trade goods, {len(PORTS)} ports: ok")


if __name__ == "__main__":
    main()
