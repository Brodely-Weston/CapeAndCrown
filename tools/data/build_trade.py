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
    "tin":    ("Tin", 95, "🪙", "specialty", "Ingots from the stannaries of Cornwall and Devon, and the tin of the Malay hills, for bronze and pewter."),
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
    # --- Africa and the Red Sea (Stage 1.34)
    "gold":   ("Gold Dust", 420, "🟡", "specialty", "The gold of the Akan fields, traded at Mina, and of the Monomotapa's mines, brought down to Sofala."),
    "ivory":  ("Ivory", 220, "🦷", "specialty", "Elephant tusks from both coasts of Africa, for Europe's carvers and India's bangle makers."),
    "malagueta": ("Grains of Paradise", 150, "🌰", "specialty", "Malagueta pepper of the Grain Coast and Benin: a cheaper pepper, sold in Lisbon and Antwerp."),
    "gum":    ("Gum Arabic", 90, "🫙", "specialty", "Acacia gum from the Sahel, brought to Arguim and Suakin: for dyers, painters and apothecaries."),
    "ambergris": ("Ambergris", 300, "🐋", "specialty", "Washed up on the beaches of the Swahili coast: worth its weight in gold to perfumers and physicians."),
    "calico": ("Cotton Cloth", 95, "🧣", "specialty", "Cotton cloth of Gujarat, brought by way of Aden, and the famous weaves of Mogadishu: the money of the Swahili trade."),
    # --- the Indian Ocean (Stage 1.36)
    "cinnamon": ("Cinnamon", 280, "🪵", "specialty", "The bark of Ceylon's cinnamon gardens, the finest in the world."),
    "ginger": ("Ginger", 150, "🫚", "specialty", "Dried ginger root of Malabar, shipped with the pepper."),
    "indigo": ("Indigo", 180, "🫐", "specialty", "Blue dye cakes from Gujarat and Sind, for the dyers of Europe and the Levant."),
    "pearls": ("Pearls", 380, "⚪", "specialty", "From the pearl banks of Bahrain and the Gulf of Mannar."),
    "horses": ("Horses", 320, "🐎", "specialty", "Arabian and Persian warhorses, shipped from Hormuz and Arabia to the cavalry of the Deccan and Vijayanagara. Each takes the room of a cargo unit."),
    "rice": ("Rice", 28, "🍚", "general", "The rice of Kanara, Coromandel and Bengal, which fed Arabia, the Maldives and the Swahili coast."),
    "cowries": ("Cowrie Shells", 70, "🐚", "specialty", "Gathered in the Maldives and used as small change from Bengal to Africa."),
    "gems": ("Gems", 400, "💎", "specialty", "Rubies, sapphires and cat's-eyes of Ceylon."),
    "porcelain": ("Porcelain", 240, "🏺", "specialty", "Blue-and-white porcelain of China, brought to Malacca by the junks; a rare wonder in Europe."),
    "camphor": ("Camphor", 220, "🌳", "specialty", "Camphor of Barus and Aru in Sumatra: a medicine and a perfume prized from India to Cairo."),
    "lac": ("Lac", 120, "🟤", "specialty", "Stick-lac of Pegu and Martaban: a crimson dye and a varnish, wanted from Cambay to Venice."),
    "swords": ("Japanese Swords", 300, "🗡️", "specialty", "Tachi and katana from the forges of Bizen, Mino and Sagami: tens of thousands went to Ming with every tally fleet."),
    "sulfur": ("Sulphur", 80, "🟨", "specialty", "From Japan's and Ryukyu's volcanoes, for China's gunpowder."),
    "ginseng": ("Ginseng", 260, "🌱", "specialty", "Korea's wild mountain root, the best in the world, prized by every physician in China and Japan."),
    "lacquerware": ("Lacquerware", 200, "🍱", "specialty", "Japanese and Ryukyuan lacquered boxes, trays and screens, gold on black and red."),
    "aloeswood": ("Aloeswood", 300, "🪵", "specialty", "Calambac, the resinous heartwood of Champa's forests: burned as incense from Cairo to Japan, worth more than its weight in silver."),
    "sappanwood": ("Sappanwood", 70, "🟥", "specialty", "The red dyewood of Siam and Cambodia, shipped by the junkload to China."),
    "coir": ("Coir Rope", 40, "🪢", "specialty", "Coconut-fibre rope of the Maldives and Malabar: the Indian Ocean's ships are sewn and rigged with it."),
}

M = ("wine", "beer")   # Muslim ports' markets don't deal in these

# port id: (makes, wants {good: keenness}, shuns, note)
PORTS = {
    # ---------------------------------------------------------------- Portugal
    "lisbon": (["pepper", "salt"], {"porcelain": 1.35, "copper": 1.6, "linen": 1.4, "cloth": 1.4, "coral": 1.4, "tin": 1.25, "lead": 1.25, "wheat": 1.5, "tar": 1.3, "timber": 1.3,
        "gold": 1.4, "ivory": 1.3, "malagueta": 1.35, "cinnamon": 1.4, "pearls": 1.3, "gems": 1.3}, [],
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
    "seville": (["soap", "kermes", "oil", "wine"], {"cloth": 1.45, "linen": 1.4, "pepper": 1.4, "wax": 1.35, "lead": 1.25, "dates": 1.2, "gold": 1.3,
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
    "london": (["cloth", "beer"], {"spices": 1.4, "pepper": 1.45, "sugar": 1.4, "alum": 1.4, "woad": 1.35, "malagueta": 1.3, "ginger": 1.25, "fruit": 1.35, "coal": 1.3, "soap": 1.25, "silk": 1.3, "furs": 1.25,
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
    "antwerp": (["copper", "cloth"], {"spices": 1.45, "glass": 1.25, "pepper": 1.45, "sugar": 1.4, "malagueta": 1.4, "gum": 1.25, "ivory": 1.3, "cinnamon": 1.35,
        "ginger": 1.3, "indigo": 1.35, "alum": 1.4, "tin": 1.3, "orchil": 1.3, "woad": 1.25,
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
    "genoa": (["silk", "coral"], {"alum": 1.45, "mastic": 1.3, "spices": 1.35, "cotton": 1.3, "wool": 1.35, "gold": 1.3, "indigo": 1.25, "wheat": 1.5, "timber": 1.3,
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
    "venice": (["glass", "salt"], {"lac": 1.25, "aloeswood": 1.3, "spices": 1.5, "cotton": 1.4, "silk": 1.3, "alum": 1.35, "mastic": 1.25, "incense": 1.3, "silver": 1.3, "gold": 1.3,
        "ivory": 1.3, "gum": 1.25, "ambergris": 1.3, "cinnamon": 1.4, "ginger": 1.3, "indigo": 1.3, "pearls": 1.35, "gems": 1.35,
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
    "alexandria": (["spices", "incense", "wheat"], {"copper": 1.5, "coral": 1.45, "cloth": 1.45, "silver": 1.4, "tin": 1.3, "timber": 1.5, "ivory": 1.3, "ambergris": 1.3, "cinnamon": 1.3,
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
    # ---------------------------------------------------------------- Africa and the Red Sea (Stage 1.34)
    "arguim": (["gum", "gold", "leather"], {"wheat": 1.5, "cloth": 1.4, "linen": 1.3, "silver": 1.25, "iron": 1.3}, [],
        "Gum arabic, gold dust and hides from the Saharan caravans, bought with wheat, cloth and silver."),
    "ribeira_grande": (["cotton", "salt", "leather"], {"wheat": 1.5, "wine": 1.4, "iron": 1.3, "cloth": 1.3, "linen": 1.25, "oil": 1.25}, [],
        "Salt from Sal and Maio, cotton grown and woven into the 'panos' of the islands, and hides; everything else shipped in."),
    "elmina": (["gold"], {"copper": 1.6, "linen": 1.45, "cloth": 1.45, "glass": 1.3, "wine": 1.3, "wheat": 1.4, "iron": 1.3, "cotton": 1.25}, [],
        "Gold for brass and copper (manillas and basins), Flemish and Indian cloth, linen and Venetian beads."),
    "sao_tome": (["sugar"], {"wheat": 1.55, "wine": 1.45, "oil": 1.35, "cloth": 1.3, "iron": 1.35, "linen": 1.25}, [],
        "Sugar from the new mills; the settlers' bread, wine and oil all came from Portugal."),
    "bezeguiche": (["leather", "cotton"], {"iron": 1.4, "cloth": 1.35, "glass": 1.3, "copper": 1.25}, [],
        "Hides and cotton of the Wolof country, for iron, cloth and beads (and the horses the Jolof prized)."),
    "niumi": (["ivory", "wax"], {"iron": 1.35, "glass": 1.3, "cloth": 1.3, "salt": 1.4}, [],
        "Ivory and beeswax from up the Gambia; salt, iron and beads were wanted in return."),
    "serra_leoa": (["ivory", "wax"], {"iron": 1.4, "cloth": 1.3, "salt": 1.35, "copper": 1.3}, [],
        "Ivory (and the carved Sapi ivories prized in Lisbon) and wax."),
    "rio_cestos": (["malagueta"], {"iron": 1.35, "glass": 1.3, "cloth": 1.3, "salt": 1.35}, [],
        "Malagueta pepper, the 'grains of paradise' that gave the Grain Coast its name."),
    "gwato": (["ivory", "malagueta", "cotton"], {"copper": 1.6, "coral": 1.5, "cloth": 1.35, "linen": 1.3, "glass": 1.3}, [],
        "Benin ivory, its own pepper and cotton cloth; the Oba's court wanted brass for its plaques and coral for its regalia."),
    "mpinda": (["ivory", "copper"], {"linen": 1.45, "cloth": 1.4, "glass": 1.35, "iron": 1.3, "wine": 1.3, "salt": 1.3}, [],
        "Ivory and the copper of Mindouli; the Kongo court wanted linen, cloth and wine."),
    "sao_bras": (["leather"], {"iron": 1.4, "copper": 1.45}, [],
        "Cattle and hides from the Khoikhoi herders, who wanted iron and copper."),
    "sofala": (["gold", "ivory"], {"calico": 1.6, "glass": 1.35, "silk": 1.2, "wheat": 1.2}, M,
        "Gold and ivory from the interior, bought with Indian cloth and glass beads."),
    "mozambique": (["ambergris", "fish"], {"calico": 1.45, "glass": 1.25, "wheat": 1.3, "iron": 1.3}, M,
        "A watering and trading station: ambergris and fish, and millet and rice from the mainland."),
    "kilwa": (["gold", "ambergris"], {"calico": 1.55, "silk": 1.3, "glass": 1.3, "carpets": 1.2, "iron": 1.3}, M,
        "The Sofala gold passed through Kilwa's customs; Indian cloth, silk and beads paid for it."),
    "zanzibar": (["fruit", "ambergris"], {"calico": 1.45, "iron": 1.3, "glass": 1.25}, M,
        "Fruit and rice of the island, and ambergris."),
    "mombasa": (["ivory", "wax"], {"calico": 1.5, "silk": 1.3, "glass": 1.3, "iron": 1.3}, M,
        "Ivory, honey and wax, millet and rice."),
    "malindi": (["ivory", "ambergris"], {"calico": 1.5, "glass": 1.3, "copper": 1.3, "silk": 1.25}, M,
        "Ivory and ambergris, traded with the Gujarati ships that called every monsoon."),
    "pate": (["timber", "ivory"], {"calico": 1.4, "iron": 1.3, "dates": 1.3}, M,
        "Mangrove poles for the roofs of Arabia, and ivory."),
    "barawa": (["leather", "ambergris"], {"calico": 1.35, "iron": 1.3, "dates": 1.25}, M,
        "Hides from the herders of the hinterland, and ambergris from the beaches."),
    "mogadishu": (["calico", "ivory"], {"silk": 1.3, "glass": 1.25, "copper": 1.3, "iron": 1.3, "dates": 1.3}, M,
        "Its own cotton cloth, famous as far as Cairo, and ivory; it bought silk, copper and iron."),
    "berbera": (["incense", "leather"], {"calico": 1.35, "dates": 1.3, "iron": 1.3}, M,
        "Myrrh and frankincense from the Somali hills, and hides."),
    "zeila": (["incense", "ivory"], {"calico": 1.4, "iron": 1.35, "glass": 1.2, "spices": 1.2, "silk": 1.2}, M,
        "Myrrh, ivory and hides from the highlands; cloth and iron went inland."),
    "aden": (["spices", "calico"], {"camphor": 1.3, "aloeswood": 1.35, "gold": 1.45, "ivory": 1.35, "coral": 1.4, "copper": 1.4, "ambergris": 1.3, "silver": 1.3, "rice": 1.3, "coir": 1.3}, M,
        "The great entrepôt: Indian spices and cloth landed and reshipped up the Red Sea; gold, ivory, coral and copper went east."),
    "mocha": (["incense"], {"calico": 1.3, "iron": 1.3, "timber": 1.35}, M,
        "Yemeni incense and aloes; not yet the coffee port it would become."),
    "massawa": (["gold", "ivory"], {"calico": 1.45, "silk": 1.3, "iron": 1.35, "glass": 1.2}, [],
        "Gold and ivory from the Ethiopian highlands, for Indian cloth, silk and iron."),
    "suakin": (["gum", "gold"], {"calico": 1.4, "spices": 1.2, "iron": 1.3, "wheat": 1.3}, M,
        "Gold, ivory and gum from the Sudan by caravan; cloth and spices went inland."),
    "jeddah": (["spices", "incense"], {"wheat": 1.5, "timber": 1.4, "gold": 1.3, "coral": 1.3, "ivory": 1.2, "rice": 1.3}, M,
        "The spice ships from Aden and India unloaded here for Cairo; Mecca's grain came from Egypt."),
    "suez": (["spices"], {"timber": 1.5, "iron": 1.35, "tar": 1.3, "wheat": 1.3}, M,
        "Spices landed for the caravan to Cairo; timber and iron were carried across the desert for the Red Sea ships."),
    # ---------------------------------------------------------------- the Indian Ocean (Stage 1.36)
    "hormuz": (["horses", "pearls"], {"spices": 1.3, "calico": 1.3, "sugar": 1.3, "ginger": 1.3, "rice": 1.4, "gems": 1.25, "coir": 1.3, "porcelain": 1.35, "lac": 1.25}, M,
        "Persian and Arabian horses and Gulf pearls; the island grew nothing and bought its rice, and the spices and cloth of India "
        "passed through its customs house."),
    "muscat": (["dates", "fish"], {"rice": 1.4, "calico": 1.3, "timber": 1.3, "coir": 1.3}, M,
        "Dates and dried fish; rice, cloth and ship timber came from India."),
    "qalhat": (["horses"], {"rice": 1.35, "calico": 1.3, "iron": 1.25}, M,
        "Horses of the Omani interior for India."),
    "shihr": (["incense", "horses"], {"rice": 1.4, "calico": 1.35, "spices": 1.2, "timber": 1.3}, M,
        "Frankincense and horses; the Hadramaut lived on Indian rice and cloth."),
    "zafar": (["incense"], {"rice": 1.35, "calico": 1.3}, M,
        "The frankincense of Dhofar."),
    "socotra": (["incense"], {"rice": 1.4, "calico": 1.3, "iron": 1.3}, [],
        "Socotran aloes and dragon's blood (counted with the drugs), for rice and cloth."),
    "debal": (["calico", "leather"], {"horses": 1.3, "spices": 1.2, "ivory": 1.3, "timber": 1.3}, M,
        "Sindi cotton cloth and hides; horses and ivory came in."),
    "diu": (["calico", "indigo"], {"horses": 1.4, "ivory": 1.3, "gold": 1.3, "copper": 1.3, "coral": 1.3}, M,
        "Gujarati cloth and indigo for Aden, Hormuz and Malacca; ivory, gold, copper and coral in return."),
    "cambay": (["calico", "indigo"], {"ivory": 1.4, "gold": 1.35, "horses": 1.4, "copper": 1.35, "coral": 1.35, "spices": 1.2, "silver": 1.3,
        "porcelain": 1.3, "tin": 1.25, "camphor": 1.3, "lac": 1.3, "aloeswood": 1.3}, M,
        "The cotton cloth of Gujarat's looms and the indigo of its fields; East African ivory and gold, horses, copper and coral paid for them."),
    "surat": (["cotton", "wheat"], {"horses": 1.3, "iron": 1.3, "copper": 1.25}, M,
        "Raw cotton and grain of the Tapti valley."),
    "chaul": (["calico", "wheat"], {"horses": 1.45, "copper": 1.3, "coral": 1.3}, M,
        "Deccan cloth and grain; horses for the Nizam Shahi cavalry."),
    "dabhol": (["calico", "rice"], {"horses": 1.45, "pearls": 1.3, "silk": 1.2, "copper": 1.3}, M,
        "Cloth and rice of the Konkan; horses and pearls in."),
    "goa": (["rice", "iron"], {"horses": 1.5, "pearls": 1.3, "silk": 1.25, "coral": 1.3, "copper": 1.3}, M,
        "Rice and Deccan iron; the horse trade was Goa's great business."),
    "bhatkal": (["rice", "iron", "sugar"], {"horses": 1.5, "copper": 1.3, "coral": 1.3, "pearls": 1.3}, [],
        "Rice, iron and sugar of Kanara; warhorses for Vijayanagara."),
    "pulicat": (["calico", "rice"], {"spices": 1.3, "copper": 1.3, "horses": 1.3, "gold": 1.3, "porcelain": 1.25, "tin": 1.2}, [],
        "The painted and printed cottons of Coromandel, and rice."),
    "nagapattinam": (["rice", "calico"], {"horses": 1.3, "copper": 1.25, "spices": 1.2}, [],
        "Rice and cloth of the Kaveri delta."),
    "kayal": (["pearls", "calico"], {"horses": 1.4, "rice": 1.3, "copper": 1.25}, [],
        "Pearls of the Mannar banks, and cloth."),
    "cannanore": (["pepper", "ginger"], {"copper": 1.4, "coral": 1.35, "horses": 1.3, "rice": 1.3, "gold": 1.3}, [],
        "Pepper and ginger for copper, coral and gold."),
    "calicut": (["pepper", "spices"], {"copper": 1.5, "coral": 1.45, "gold": 1.4, "silver": 1.3, "horses": 1.35, "rice": 1.35, "cloth": 1.2}, [],
        "Malabar pepper and the cloves, nutmeg and mace of the East, bought by Arab, Gujarati and now Portuguese merchants "
        "with copper, coral, gold and silver."),
    "cochin": (["pepper", "coir"], {"copper": 1.45, "coral": 1.4, "gold": 1.35, "rice": 1.35, "silver": 1.3}, [],
        "Pepper (loaded at the Portuguese factory) and coir rope."),
    "quilon": (["pepper", "ginger"], {"copper": 1.4, "rice": 1.3, "coral": 1.3, "horses": 1.25}, [],
        "Pepper and ginger of Venad."),
    "colombo": (["cinnamon", "gems"], {"rice": 1.45, "calico": 1.4, "copper": 1.3, "coral": 1.3}, [],
        "Cinnamon and gems; Ceylon bought its rice and cloth from India."),
    "galle": (["cinnamon", "coir"], {"rice": 1.4, "calico": 1.3, "iron": 1.25}, [],
        "Cinnamon from the southern gardens, and coir."),
    "jaffna": (["pearls", "fish"], {"rice": 1.35, "calico": 1.3, "iron": 1.3}, [],
        "Pearls of the northern banks, and fish."),
    "male": (["cowries", "coir", "fish"], {"rice": 1.5, "calico": 1.4, "iron": 1.3, "sugar": 1.2}, M,
        "Cowries, coir and dried fish (the famous 'Maldive fish'); every grain of rice came from India."),
    # ---- the Gulf, the Bay of Bengal and Sumatra (Stage 1.41)
    "basra": (["dates", "horses"], {"spices": 1.35, "calico": 1.4, "pepper": 1.3, "rice": 1.35, "sugar": 1.25}, M,
        "Dates and Arabian horses down the Gulf; the goods of India up the rivers to Baghdad."),
    "bahrain": (["pearls", "dates"], {"rice": 1.45, "calico": 1.35, "timber": 1.4, "iron": 1.25}, M,
        "The Gulf's finest pearl banks; every plank and grain came from elsewhere."),
    "qatif": (["dates", "horses"], {"rice": 1.4, "calico": 1.3}, M, "Al-Hasa's dates and horses."),
    "julfar": (["pearls", "fish"], {"rice": 1.4, "timber": 1.3}, M, "Pearls and dried fish."),
    "masulipatnam": (["calico", "rice"], {"spices": 1.3, "copper": 1.3, "horses": 1.35, "camphor": 1.3, "porcelain": 1.25, "gold": 1.25}, [],
        "The painted and woven cottons of the Andhra coast."),
    "puri": (["rice", "sugar"], {"salt": 1.3, "iron": 1.2}, [], "Orissa's rice."),
    "arakan": (["rice", "ivory"], {"calico": 1.35, "salt": 1.3, "iron": 1.25, "cowries": 1.3}, [],
        "Rice and elephants' ivory from the Arakan hills."),
    "cosmin": (["rice", "timber"], {"calico": 1.35, "salt": 1.25}, [], "Delta rice and teak."),
    "pegu": (["gems", "lac"], {"calico": 1.55, "copper": 1.35, "spices": 1.3, "porcelain": 1.3, "pepper": 1.25, "coral": 1.3}, [],
        "Rubies from the hills, lac and rice; Pegu paid for Coromandel and Gujarati cloth in gold and silver."),
    "martaban": (["lac", "rice"], {"calico": 1.4, "salt": 1.3, "iron": 1.25}, [],
        "Lac, rice, and the great Martaban jars."),
    "tenasserim": (["tin", "rice"], {"calico": 1.4, "pepper": 1.2, "porcelain": 1.25}, [],
        "Tin and rice; Siam's goods came over the hills."),
    "lamuri": (["pepper"], {"rice": 1.4, "calico": 1.35, "iron": 1.2}, M, "Pepper."),
    "pedir": (["pepper", "silk"], {"calico": 1.5, "rice": 1.4, "copper": 1.25, "porcelain": 1.25, "horses": 1.2}, M,
        "Sumatra's greatest pepper port, and silk of its own."),
    "pasai": (["pepper", "gold"], {"calico": 1.5, "rice": 1.4, "porcelain": 1.3, "copper": 1.25, "coral": 1.25}, M,
        "Pepper, and the gold of the Minangkabau highlands."),
    "aru": (["camphor", "rice"], {"calico": 1.4, "iron": 1.25, "salt": 1.25}, M, "Camphor, rice and forest goods."),
    "barus": (["camphor", "gold"], {"calico": 1.45, "rice": 1.4, "salt": 1.3, "iron": 1.25}, [],
        "The world's best camphor, and gold."),
    # ---- East Asia (Stage 1.46)
    "nanjing": (["silk", "porcelain"], {"pepper": 1.45, "sappanwood": 1.4, "horses": 1.3, "sulfur": 1.3, "swords": 1.25, "spices": 1.3, "aloeswood": 1.25}, [],
        "The southern capital: silk and porcelain; the court wanted pepper, dyewood and horses."),
    "guangzhou": (["silk", "porcelain"], {"pepper": 1.5, "spices": 1.4, "sappanwood": 1.4, "aloeswood": 1.35, "ivory": 1.3, "camphor": 1.25}, [],
        "Where the South Seas' goods came in: pepper, spices, dyewoods; silk and porcelain went out."),
    "quanzhou": (["porcelain", "sugar"], {"pepper": 1.4, "spices": 1.35, "sappanwood": 1.3, "pearls": 1.25}, [], "Fujian's porcelain and sugar."),
    "yuegang": (["porcelain", "silk"], {"silver": 1.5, "pepper": 1.35, "sappanwood": 1.3, "gold": 1.3}, [], "The smugglers' wares, for silver."),
    "fuzhou": (["silk", "timber"], {"sulfur": 1.4, "horses": 1.3, "pepper": 1.3, "sappanwood": 1.3, "lacquerware": 1.25}, [], "The Ryukyu trade: silk out, sulphur and horses in."),
    "ningbo": (["silk", "porcelain"], {"swords": 1.45, "sulfur": 1.35, "copper": 1.35, "lacquerware": 1.3}, [], "The Japan trade: swords, sulphur and copper for silk."),
    "hangzhou": (["silk", "rice"], {"pepper": 1.35, "sappanwood": 1.3, "ginseng": 1.3, "copper": 1.2}, [], "Silk and rice of the Lower Yangtze."),
    "shanghai": (["cotton", "rice"], {"iron": 1.3, "salt": 1.25, "pepper": 1.3}, [], "Songjiang's cotton cloth."),
    "dengzhou": (["salt", "fish"], {"rice": 1.35, "silk": 1.2, "iron": 1.25, "ginseng": 1.3}, [], "Salt and fish of Shandong."),
    "tianjin": (["salt", "rice"], {"silk": 1.35, "porcelain": 1.3, "pepper": 1.4, "spices": 1.3, "sugar": 1.3}, [], "Beijing's port: the capital's wants."),
    "qiongzhou": (["aloeswood", "pearls"], {"rice": 1.35, "iron": 1.3, "silk": 1.2}, [], "Hainan's agarwood and pearls."),
    "hanseong": (["ginseng", "cotton"], {"silk": 1.45, "porcelain": 1.35, "pepper": 1.35, "sappanwood": 1.35, "copper": 1.3, "sulfur": 1.3}, [],
        "Ginseng and cotton cloth; the court wanted Chinese silk, dyewood and Japanese copper."),
    "busan": (["cotton", "rice"], {"copper": 1.4, "sulfur": 1.35, "pepper": 1.3, "sappanwood": 1.3, "swords": 1.2}, [],
        "Korean cotton cloth and rice, for Japanese copper and sulphur."),
    "jepo": (["cotton"], {"copper": 1.35, "sulfur": 1.3, "rice": 1.2}, [], "Cotton cloth for the Tsushima men."),
    "yeompo": (["fish", "cotton"], {"copper": 1.3, "salt": 1.2}, [], "Fish and cloth."),
    "jeju": (["horses", "fish"], {"rice": 1.4, "cotton": 1.3, "salt": 1.25}, [], "Horses for the Ming tribute."),
    "kyoto": (["swords", "lacquerware"], {"silk": 1.5, "porcelain": 1.4, "cotton": 1.35, "ginseng": 1.3, "sappanwood": 1.25}, [],
        "Swords and lacquer; the court and the temples wanted Chinese silk and porcelain."),
    "obama": (["fish", "timber"], {"rice": 1.3, "silk": 1.25, "cotton": 1.3}, [], "Fish and timber of Wakasa."),
    "sakai": (["swords", "lacquerware"], {"silk": 1.45, "porcelain": 1.35, "cotton": 1.35, "pepper": 1.3, "sappanwood": 1.3}, [],
        "The merchants' city: swords and lacquer out, silk and cloth in."),
    "hyogo": (["copper", "rice"], {"silk": 1.35, "cotton": 1.3, "porcelain": 1.25}, [], "Copper and rice."),
    "akamagaseki": (["copper", "sulfur"], {"silk": 1.45, "porcelain": 1.35, "cotton": 1.35, "ginseng": 1.25}, [],
        "The Ōuchi's copper and sulphur."),
    "hakata": (["sulfur", "swords"], {"silk": 1.45, "porcelain": 1.35, "cotton": 1.35, "pepper": 1.3, "ginseng": 1.25}, [],
        "Sulphur and swords for the China and Korea trades."),
    "kagoshima": (["sulfur", "timber"], {"silk": 1.4, "porcelain": 1.3, "cotton": 1.3}, [], "Satsuma's sulphur."),
    "bonotsu": (["sulfur"], {"silk": 1.35, "pepper": 1.3, "sappanwood": 1.3}, [], "Sulphur for Ryukyu and China."),
    "fuchu": (["copper", "fish"], {"rice": 1.5, "cotton": 1.45, "silk": 1.3, "ginseng": 1.25}, [],
        "Tsushima grows little rice: it lives by carrying Japanese copper to Korea and Korean cloth home."),
    "hirado": (["swords", "fish"], {"silk": 1.4, "porcelain": 1.3, "pepper": 1.3, "cotton": 1.3}, [], "Swords and fish."),
    "odawara": (["lacquerware", "timber"], {"silk": 1.4, "cotton": 1.35, "porcelain": 1.3}, [], "Odawara lacquer and Sagami timber."),
    "naha": (["sulfur", "porcelain"], {"pepper": 1.4, "sappanwood": 1.4, "swords": 1.3, "silk": 1.3, "ivory": 1.25, "spices": 1.3}, [],
        "Ryukyu's sulphur, and the Chinese wares it carried south; pepper and sappanwood it carried north."),
    # ---- the archipelago: Java, Sunda, Palembang, Bali, Brunei, the Philippines and the Spice Islands (Stage 1.43)
    "kalapa": (["pepper", "rice"], {"calico": 1.5, "porcelain": 1.3, "iron": 1.3, "silk": 1.3, "spices": 1.25, "salt": 1.2}, [],
        "Sunda's pepper, rice and tamarind; Indian cloth and Chinese wares came in."),
    "banten": (["pepper"], {"calico": 1.45, "iron": 1.3, "salt": 1.25}, [], "Pepper of the Sunda strait."),
    "demak": (["rice", "spices"], {"calico": 1.5, "timber": 1.2, "porcelain": 1.3, "silk": 1.3, "iron": 1.3, "pepper": 1.25}, M,
        "Rice of the Javanese plain, and the cloves its junks brought back from the east."),
    "japara": (["timber", "rice"], {"iron": 1.35, "calico": 1.35, "salt": 1.25}, M, "Teak and rice, and the shipwrights' trade."),
    "tuban": (["rice", "cotton"], {"calico": 1.4, "porcelain": 1.3, "spices": 1.3, "iron": 1.25, "silk": 1.25}, M,
        "Rice and cotton of the old Majapahit country."),
    "gresik": (["spices", "rice"], {"calico": 1.55, "porcelain": 1.35, "silk": 1.35, "pepper": 1.3, "gold": 1.3, "iron": 1.25}, M,
        "The cloves and nutmeg gathered from the east, and Java's rice to pay for them."),
    "pasuruan": (["rice", "cotton"], {"calico": 1.35, "salt": 1.3, "iron": 1.25}, [], "Rice and cotton."),
    "palembang": (["wax", "rice"], {"calico": 1.45, "porcelain": 1.35, "iron": 1.3, "salt": 1.3, "silk": 1.25}, [],
        "Beeswax, honey and rice down the Musi."),
    "gelgel": (["cotton", "rice"], {"porcelain": 1.4, "iron": 1.35, "silk": 1.3, "calico": 1.25, "gold": 1.25}, [],
        "Balinese cotton cloth and rice; the court wanted Chinese copper, porcelain and silk."),
    "brunei": (["camphor", "gold"], {"porcelain": 1.4, "silk": 1.35, "calico": 1.4, "iron": 1.3, "rice": 1.3, "spices": 1.25}, M,
        "Camphor of Borneo's forests and its river gold; the China junks brought porcelain and silk."),
    "manila": (["gold", "wax"], {"porcelain": 1.45, "silk": 1.35, "iron": 1.35, "calico": 1.3}, M,
        "Luzon gold and beeswax for Chinese porcelain and silk."),
    "cebu": (["gold", "cotton"], {"porcelain": 1.45, "silk": 1.35, "iron": 1.35, "calico": 1.3, "rice": 1.2}, [],
        "Visayan gold and cotton; Chinese porcelain was the measure of a chief's wealth."),
    "butuan": (["gold", "wax"], {"porcelain": 1.45, "silk": 1.35, "iron": 1.3, "calico": 1.3}, [], "Gold of the Agusan, and beeswax."),
    "sulu": (["pearls", "wax"], {"porcelain": 1.4, "rice": 1.4, "calico": 1.35, "iron": 1.3, "silk": 1.3}, M,
        "Pearls and mother-of-pearl from the Sulu banks; it lived on rice brought in."),
    "ternate": (["spices"], {"calico": 1.6, "rice": 1.55, "porcelain": 1.4, "iron": 1.35, "silk": 1.35, "gold": 1.3}, M,
        "Cloves -- with Tidore, all the world's cloves. The islands grew little food: rice and Indian cloth paid for them."),
    "tidore": (["spices"], {"calico": 1.6, "rice": 1.55, "porcelain": 1.4, "iron": 1.35, "silk": 1.3}, M, "Cloves."),
    "banda": (["spices"], {"rice": 1.6, "calico": 1.55, "porcelain": 1.35, "iron": 1.35, "salt": 1.3}, M,
        "Nutmeg and mace, grown nowhere else; the Bandanese bought rice and cloth from the Javanese."),
    "hitu": (["spices"], {"rice": 1.5, "calico": 1.45, "iron": 1.3, "porcelain": 1.3, "silk": 1.25}, M, "Cloves of Ambon."),
    # ---- mainland South-East Asia (Stage 1.42)
    "ayutthaya": (["rice", "sappanwood"], {"calico": 1.5, "porcelain": 1.35, "copper": 1.3, "camphor": 1.25, "pepper": 1.25, "silk": 1.3}, [],
        "Siam's rice fed Malacca; sappanwood, deerskins and ivory went to China. Indian cloth and Chinese goods came in."),
    "chanthaburi": (["pepper", "gems"], {"salt": 1.3, "iron": 1.25, "calico": 1.3}, [], "Pepper and sapphires."),
    "ligor": (["tin", "rice"], {"calico": 1.4, "salt": 1.25, "iron": 1.2}, [], "Tin and rice of the peninsula."),
    "patani": (["gold", "porcelain"], {"calico": 1.45, "pepper": 1.3, "rice": 1.35, "spices": 1.3, "copper": 1.25}, M,
        "Gold of the hills and the goods of the China junks."),
    "kelantan": (["gold"], {"rice": 1.35, "calico": 1.3, "salt": 1.25}, M, "River gold."),
    "pahang": (["gold", "tin"], {"rice": 1.4, "calico": 1.35, "salt": 1.25}, M, "Gold from the inland washings, and tin."),
    "kampot": (["pepper", "rice"], {"calico": 1.3, "salt": 1.3}, [], "Pepper and rice."),
    "preynokor": (["ivory", "lac"], {"calico": 1.4, "porcelain": 1.3, "salt": 1.3, "iron": 1.25}, [], "Ivory, lac and rice."),
    "panduranga": (["aloeswood", "cotton"], {"calico": 1.35, "porcelain": 1.3, "iron": 1.3, "copper": 1.25, "silk": 1.25}, [],
        "Calambac, the finest aloeswood in the world, and Cham cotton."),
    "kauthara": (["aloeswood", "fish"], {"rice": 1.3, "iron": 1.25}, [], "Aloeswood and salt fish."),
    "thuanhoa": (["rice", "fish"], {"salt": 1.25, "iron": 1.2}, [], "Rice of the new provinces."),
    "vandon": (["porcelain", "cinnamon"], {"pepper": 1.35, "sappanwood": 1.3, "aloeswood": 1.3, "silver": 1.3}, [],
        "Vietnamese wares, and the cinnamon of the hills, for the foreign junks."),
    "thanglong": (["silk", "porcelain"], {"pepper": 1.35, "sappanwood": 1.3, "silver": 1.35, "ivory": 1.25, "calico": 1.25}, [],
        "Silk and fine Vietnamese ceramics; the court wanted pepper, dyewood and silver."),
    # ---- the Strait of Malacca (Stage 1.37)
    "malacca": (["spices", "porcelain"], {"calico": 1.55, "rice": 1.45, "copper": 1.3, "silver": 1.3,
        "coral": 1.3, "horses": 1.2, "salt": 1.2, "aloeswood": 1.3, "sappanwood": 1.25, "swords": 1.25, "lacquerware": 1.25, "sulfur": 1.2}, M,
        "The fine spices of the Moluccas and Chinese porcelain (Malay tin came by way of Kedah); it bought the cloth of Gujarat and "
        "Coromandel above all, and Java's and Pegu's rice fed it."),
    "kedah": (["rice", "tin"], {"calico": 1.4, "salt": 1.3, "iron": 1.25}, M,
        "Rice and tin for Malacca."),
    "singapura": (["fish"], {"rice": 1.45, "calico": 1.3, "iron": 1.2}, M,
        "Fish and the sea people's forest goods; rice came from Malacca."),
    "chittagong": (["rice", "sugar", "silk"], {"cowries": 1.45, "horses": 1.35, "spices": 1.25, "copper": 1.3, "salt": 1.3}, M,
        "Bengal's rice and sugar, its muslins and silk; cowries were Bengal's small change."),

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
