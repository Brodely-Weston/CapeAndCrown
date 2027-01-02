extends Node
## Merchant fleets (autoload "Merchants"). Fleets of one to five merchantmen sail between ports with goods to
## sell and ports that want them, lie at anchor a while, then sail on. They are simulated everywhere, all the
## time (also while the player is ashore); the sea scene draws the ones near the camera (scripts/npc_ships.gd).
## Trade (Stage 1.21): each trading fleet carries a wallet (ducats; BUDGETS below). Leaving port it buys food and
## water for the passage and then whatever goods its wallet and hold allow that should fetch more where it is bound,
## from the port's stock (Economy autoload) — so its buying raises prices there and its selling lowers them at the
## other end. Routes are chosen by the live price gap between ports. Merchant crews draw no wages.
##
## Every ship is steered on its own: the leader along the fleet's sea route, the others to their place in line
## astern on the leader's track. Each looks ahead along its course for shoal water and other ships (where they
## will be, not just where they are) and bears away to whichever side is clear, preferring to starboard; if no
## course is clear it heaves to and waits. A leader held up by the player for long, or stuck behind another ship,
## sails round it by a detour waypoint while its fleet scatters, then the fleet closes up again. Leaving port, the
## ships weigh anchor one after another, each once the one ahead has made room.
##
## Pirate fleets (role "pirate") are small and quick: most often a lone corsair barca, at most three fustas.
## They prowl the waters off their lairs and size up every sail they sight: a lone ship or a weaker fleet they
## hunt down and attack; a fleet that outguns them they leave alone. Once engaged they fight it out (fleeing is
## A pirate fleet that is losing, or that finds a stronger ship or patrol bearing down on it, runs for open sea
## (PIRATES_MAY_FLEE). A fleet fired on fires back (Combat autoload does the gunnery).
##
## Ships that touch collide: they are pushed apart and lose way, and take damage by how hard they hit — a brush at
## a knot or two does nothing, a full-speed ramming can sink either ship (this includes the player's ship).

signal impact(at: Vector2, normal: Vector2, closing: float, involves_player: bool)   # where hulls struck, for effects
signal pirates_hunting(f: Dictionary)
signal pirates_fleeing(f: Dictionary)           # a pirate fleet is running from the player
signal backup_called(patrol: Dictionary, reinforcements: Dictionary)          # a pirate fleet has turned to chase the player
signal ship_sunk(f: Dictionary, s: Dictionary, cause: String)
signal ship_settled(s: Dictionary)          # Stage 2.68: .. and has gone down as far as she will (s.floats: she lies awash there; or she is gone)
signal collision(a_name: String, b_name: String, closing: float, damage_a: float, damage_b: float, involves_player: bool)
signal visual_reset(uid: int)                   # a ship changed hands: draw her afresh (her colours, her crew)

const FLEET_COUNT := 130         # Stage 1.22: the North added; 1.32: the Mediterranean east; 1.34: Africa; 1.36: India;
                                 # Stage 1.38: fewer, with each sea's share nearer its share of the period's shipping
                                 # Stage 1.44: 110 -- voyages take twice as long on the doubled map, so more are at sea
const CELL := 100.0                # sea routing grid (m; Stage 1.44: 100, was 50 at half the scale -- the same cells per
                                   # degree, so the path-finding grids keep their size: about 56 bytes a cell each)
const WORLD_SCALE := 5.0           # Stage 1.19: distances between ports grew 2.5x (route lengths below scale with it);
                                   # Stage 1.44: twice that again. Everything geographic below scales with it; what
                                   # is local (a port's roads, a patrol's round, a corsair's sight) keeps its metres
const ARRIVE := 30.0
## Stage 1.39: a merchant fleet counts as come into port this far from the end of its route (the roads) -- from there
## each ship makes for its own berth (round any headland, see _nav) -- so fleets don't queue at a busy harbour
## mouth. (It was 220 m. The player still docks within 70 m of a port: main.gd, unchanged.)
const ENTER_PORT := 480.0
## Stage 1.69: a ship working up to her berth in the roads that is still short of it after this long, or that keeps
## running into a ship lying there (BERTH_BUMPS), drops anchor where she is -- formation broken, as fleets did in a
## crowded road -- if that is clear water within BERTH_RADIUS of the pier head, or else is given a fresh, free berth
const BERTH_GIVE_UP := 45.0
const BERTH_BUMPS := 2
const BERTH_RADIUS := 900.0
const MARGIN := 7.0                # clearance kept from other hulls when steering (m)
const SAFE_CLOSING := 1.5          # closing speed below which a touch does no harm (world units/s ≈ 0.75 kn)
const DAMAGE_K := 0.7

## Most traders sail alone (Stage 1.21); fleets of several ships are the exception and big carrack fleets rare.
const KINDS := {
	"coastal":  {"name": "Coastal trader", "weight": 34, "ships": ["barca", "barca", "lightCaravel", "barinel"], "size": [1, 1],
		"goods": ["fish", "salt", "wine", "oil", "wheat", "fruit", "cork"], "dist": [150.0 * WORLD_SCALE, 1800.0 * WORLD_SCALE]},
	"caravels": {"name": "Caravel trader", "weight": 16, "ships": ["lightCaravel", "lightCaravel", "caravelaRedonda"], "size": [1, 2],
		"goods": ["wine", "oil", "cloth", "linen", "wool", "leather", "wax", "dates", "soap"], "dist": [400.0 * WORLD_SCALE, 3600.0 * WORLD_SCALE]},
	"barinels": {"name": "Salt and grain coaster", "weight": 18, "ships": ["barinel"], "size": [1, 1],
		"goods": ["salt", "wheat", "fish"], "dist": [150.0 * WORLD_SCALE, 2600.0 * WORLD_SCALE]},
	"grain":    {"name": "Grain ship", "weight": 10, "ships": ["caravelaRedonda", "nau", "nau"], "size": [1, 2],
		"goods": ["wheat"], "dist": [600.0 * WORLD_SCALE, 5000.0 * WORLD_SCALE]},
	"biscay":   {"name": "Biscay wool and iron trader", "weight": 9, "ships": ["nau", "barinel", "caravelaRedonda"], "size": [1, 2],
		"goods": ["iron", "wool", "alum", "tar"], "dist": [500.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE]},
	"sugar":    {"name": "Sugar convoy", "weight": 8, "ships": ["caravelaRedonda", "nau"], "size": [1, 3],
		"goods": ["sugar", "orchil", "kermes", "silk"], "dist": [500.0 * WORLD_SCALE, 7000.0 * WORLD_SCALE]},
	# the North (Stage 1.22): Channel and North Sea coasters, Hanseatic traders, and the long-haul wine-and-salt trade
	"northsea": {"name": "North Sea coaster", "weight": 22, "ships": ["barca", "barinel", "lightCaravel"], "size": [1, 1],
		"goods": ["wool", "cloth", "fish", "beer", "timber", "tin", "lead", "coal", "linen", "woad", "leather"], "dist": [150.0 * WORLD_SCALE, 2600.0 * WORLD_SCALE], "region": "north"},
	"hanse":    {"name": "Hanseatic trader", "weight": 9, "ships": ["nau", "caravelaRedonda", "barinel"], "size": [1, 2],
		"goods": ["timber", "tar", "furs", "wax", "stockfish", "beer", "wheat", "iron"], "dist": [500.0 * WORLD_SCALE, 5000.0 * WORLD_SCALE], "region": "north"},
	"wine":     {"name": "Wine and salt ship", "weight": 7, "ships": ["caravelaRedonda", "nau", "barinel"], "size": [1, 2],
		"goods": ["wine", "oil", "salt", "sugar", "fruit", "alum", "soap", "cork", "wool", "cloth", "tin", "lead"], "dist": [2500.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE]},
	"carracks": {"name": "Carrack fleet", "weight": 5, "ships": ["nau"], "size": [2, 3],
		"goods": ["pepper", "copper", "cloth", "silk", "coral", "sugar", "saffron"], "dist": [800.0 * WORLD_SCALE, 7000.0 * WORLD_SCALE], "capitals": true},
	# the Mediterranean east (Stage 1.32). "nations": only fleets fitted out in these nations' ports.
	"aegean":   {"name": "Greek coaster", "weight": 26, "ships": ["barca", "bergantim", "barinel"], "size": [1, 1],
		"goods": ["wine", "oil", "fruit", "wheat", "salt", "fish", "cotton", "mastic"], "dist": [150.0 * WORLD_SCALE, 2200.0 * WORLD_SCALE], "region": "east"},
	"levant":   {"name": "Levant trader", "weight": 14, "ships": ["carraque", "naveLatina", "caravelaRedonda", "nau"], "size": [1, 2],
		"goods": ["spices", "cotton", "silk", "sugar", "alum", "mastic", "carpets", "fruit", "incense"], "dist": [1200.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE], "region": "east"},
	"blacksea": {"name": "Black Sea grain ship", "weight": 9, "ships": ["nau", "caravelaRedonda", "carraque"], "size": [1, 2],
		"goods": ["wheat", "furs", "fish", "timber", "copper", "silk", "salt"], "dist": [500.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE], "region": "east"},
	"venetian": {"name": "Venetian merchant galleys", "weight": 7, "ships": ["galeaGrossa"], "size": [1, 3], "nations": ["Venice"], "long_haul": true, "escort": 0.5,
		"goods": ["spices", "cotton", "silk", "glass", "cloth", "incense", "mastic", "wheat"], "dist": [1500.0 * WORLD_SCALE, 16000.0 * WORLD_SCALE]},
	"genoese":  {"name": "Genoese carrack", "weight": 6, "ships": ["carraque"], "size": [1, 2], "nations": ["Genoa"], "long_haul": true,
		"goods": ["alum", "mastic", "silk", "wool", "coral", "wheat", "spices", "cloth"], "dist": [1000.0 * WORLD_SCALE, 16000.0 * WORLD_SCALE]},
	"ragusan":  {"name": "Ragusan carrack", "weight": 5, "ships": ["carraque", "marciliana"], "size": [1, 2], "nations": ["Ragusa"],
		"goods": ["silver", "salt", "cloth", "wheat", "leather", "wax", "spices"], "dist": [600.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE]},
	# Africa (Stage 1.34). The kinds above never go there (see _african); "guinea_run" joins the Guinea coast to
	# Portugal and the Atlantic islands, "indian" is the Swahili coast, the Horn and the Red Sea.
	"guinea":   {"name": "Guinea caravel", "weight": 4, "ships": ["lightCaravel", "caravelaRedonda", "caravelaRedonda"], "size": [1, 2],
		"nations": ["Portugal"], "goods": ["gold", "malagueta", "ivory", "sugar", "gum", "cotton", "copper", "linen", "cloth", "wheat", "glass", "wine"],
		"dist": [800.0 * WORLD_SCALE, 16000.0 * WORLD_SCALE], "region": "guinea_run", "long_haul": true},
	"swahili":  {"name": "Swahili coaster", "weight": 8, "ships": ["mtepe", "mtepe", "sambuk"], "size": [1, 1],
		"goods": ["ivory", "gold", "calico", "ambergris", "timber", "fruit", "wax", "leather", "incense", "dates"],
		"dist": [150.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE], "region": "indian", "lon": [30.0, 52.0]},
	"redsea":   {"name": "Red Sea trader", "weight": 10, "ships": ["sambuk", "sambuk", "naveLatina"], "size": [1, 2],
		"goods": ["spices", "calico", "incense", "gold", "ivory", "wheat", "gum", "timber", "coral", "copper"],
		"dist": [600.0 * WORLD_SCALE, 10000.0 * WORLD_SCALE], "region": "indian", "lon": [30.0, 60.0]},
	# the Indian Ocean (Stage 1.36). "ports": only between these; "nation": the fleet's colours whichever end it sails from
	"india_run": {"name": "Portuguese India armada", "weight": 3, "ships": ["nau", "nau", "caravelaRedonda"], "size": [2, 4],
		"ports": ["lisbon", "cochin", "cannanore"], "nation": "Portugal", "long_haul": true, "escort": 2.2,
		"goods": ["pepper", "ginger", "spices", "cinnamon", "copper", "coral", "silver", "gold", "linen", "cloth"],
		"dist": [20000.0 * WORLD_SCALE, 90000.0 * WORLD_SCALE]},
	"malabar":  {"name": "Gujarati spice ship", "weight": 12, "ships": ["sambuk", "naveLatina", "sambuk"], "size": [1, 2],
		"goods": ["pepper", "ginger", "spices", "cinnamon", "calico", "indigo", "horses", "rice", "pearls", "coir", "gems"],
		"dist": [1500.0 * WORLD_SCALE, 16000.0 * WORLD_SCALE], "region": "indian", "lon": [30.0, 141.0]},   # (Stage 1.50: not into the Pacific)
	"coaster_in": {"name": "Malabar coaster", "weight": 12, "ships": ["dhoni", "parao", "dhoni"], "size": [1, 1],
		"goods": ["rice", "coir", "cowries", "pepper", "fish", "calico", "iron", "sugar"],
		"dist": [150.0 * WORLD_SCALE, 4000.0 * WORLD_SCALE], "region": "indian", "lon": [66.0, 99.0]},
	# Stage 1.41: the great junks of Pegu, Sumatra and Malacca, across the Bay of Bengal and through the strait
	"junk":     {"name": "Junk", "weight": 6, "ships": ["jong", "jong", "lancaran"], "size": [1, 2],
		"nations": ["Pegu", "Ayutthaya", "Malacca", "Pasai", "Pedir", "Aceh", "Aru", "Barus", "Patani",
			"Demak", "Tuban", "Gresik", "Sunda", "Palembang", "Brunei"],
		"goods": ["rice", "pepper", "gems", "lac", "porcelain", "camphor", "gold", "tin", "calico", "spices", "silk", "aloeswood", "sappanwood", "wax", "pearls"],
		"dist": [1500.0 * WORLD_SCALE, 12000.0 * WORLD_SCALE], "region": "indian", "lon": [78.0, 132.0]},
	# Stage 1.43: Java's spice junks, Gresik and Tuban to Banda and the Moluccas and back to Malacca -- the archipelago's
	# great trade, with rice and Indian cloth going east and the cloves and nutmeg coming back
	"spice_run": {"name": "Spice junk", "weight": 6, "ships": ["jong", "jong", "lancaran"], "size": [1, 3],
		"nations": ["Gresik", "Tuban", "Demak", "Malacca", "Ternate", "Banda", "Hitu"],
		"goods": ["spices", "rice", "calico", "porcelain", "pepper", "silk", "iron"],
		"dist": [3000.0 * WORLD_SCALE, 12000.0 * WORLD_SCALE], "region": "indian", "lon": [100.0, 132.0]},
	# Stage 1.46: East Asia. Ming's coastal junks (the sea ban forbade going abroad, not the coasting trade); the Japanese
	# tally ships to Ningbo, the one port Ming opened to them; the Tsushima and Kyushu trade with Korea's three ports;
	# Japan's own coasting; and the Ryukyu junks, the middlemen of the East, from Naha to Fuzhou, Japan, Malacca and Siam
	"china_coast": {"name": "Chinese junk", "weight": 7, "ships": ["shachuan", "shachuan", "wangkang"], "size": [1, 3],
		"nations": ["Ming"], "goods": ["silk", "porcelain", "rice", "cotton", "salt", "sugar", "timber", "fish", "pearls", "aloeswood"],
		"dist": [400.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE], "region": "indian", "lon": [108.0, 123.0]},
	"tally_trade": {"name": "Tally ships", "weight": 2, "ships": ["kenminsen", "kenminsen", "kenminsen"], "size": [2, 3],
		"nations": ["Ouchi", "Hosokawa", "Ashikaga"], "goods": ["swords", "sulfur", "copper", "lacquerware", "silk", "porcelain"],
		"dist": [3000.0 * WORLD_SCALE, 14000.0 * WORLD_SCALE], "region": "indian", "lon": [117.0, 141.0], "lat": [20.0, 50.0]},
	"korea_trade": {"name": "Tsushima trader", "weight": 4, "ships": ["kenminsen", "kenminsen", "jounseon"], "size": [1, 2],
		"nations": ["So", "Ouchi", "Matsura", "Joseon"], "goods": ["copper", "sulfur", "cotton", "ginseng", "rice", "swords", "fish"],
		"dist": [300.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE], "region": "indian", "lon": [125.0, 136.0], "lat": [24.0, 50.0]},
	"japan_coast": {"name": "Japanese coaster", "weight": 5, "ships": ["kenminsen", "kenminsen", "kobaya"], "size": [1, 2],
		"nations": ["Ashikaga", "Hosokawa", "Ouchi", "Shimazu", "So", "Matsura", "Hojo", "Kakizaki"], "goods": ["rice", "copper", "sulfur", "timber", "fish", "swords", "lacquerware", "salt", "kelp"],
		"dist": [300.0 * WORLD_SCALE, 8000.0 * WORLD_SCALE], "region": "indian", "lon": [128.0, 146.0], "lat": [24.0, 50.0]},
	"ryukyu_trade": {"name": "Ryukyu junk", "weight": 3, "ships": ["wangkang", "shachuan", "wangkang"], "size": [1, 2],
		"nations": ["Ryukyu"], "goods": ["sulfur", "porcelain", "silk", "swords", "pepper", "sappanwood", "lacquerware"],
		"dist": [1500.0 * WORLD_SCALE, 14000.0 * WORLD_SCALE], "region": "indian", "lon": [99.0, 136.0]},
	# Stage 1.47: the Baltic -- the Hanse's and the Baltic towns' cogs and hulks between Lubeck, Danzig, Konigsberg, Riga and
	# Reval (and Ivangorod's Russian trade); the Dutch come in for Danzig's and Riga's grain, timber and flax; and the
	# Pomors' kochs and lodyas work the White Sea's coasts and round Kola to the Pechora and to Vardo
	"baltic": {"name": "Baltic trader", "weight": 9, "ships": ["cog", "cog", "hulk"], "size": [1, 2],
		"nations": ["Hanse", "Poland", "Teutonic Order", "Livonia", "Pomerania", "Lithuania", "Sweden", "Denmark"],
		"goods": ["wheat", "timber", "tar", "hemp", "furs", "wax", "amber", "salt", "fish", "beer", "cloth"],
		"dist": [300.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE], "region": "north", "lon": [9.5, 30.5]},
	"ommeland": {"name": "Dutch Baltic trader", "weight": 4, "ships": ["hulk", "hulk", "buss"], "size": [1, 3],
		"nations": ["Netherlands"], "goods": ["wheat", "timber", "tar", "hemp", "salt", "fish", "wine", "cloth"],
		"dist": [3000.0 * WORLD_SCALE, 14000.0 * WORLD_SCALE], "region": "north"},
	# Stage 1.49: Norway's stockfish -- the Nordland boats and knarrs carrying Lofoten's and the north's dried cod to Bergen
	"nordland": {"name": "Nordland stockfish boat", "weight": 5, "ships": ["femboring", "knarr", "knarr"], "size": [1, 2], "nations": ["Norway"],
		"ports": ["vagan", "trondheim", "vardo", "bergen", "stavanger"], "goods": ["stockfish", "fish", "wheat", "salt", "beer", "iron"],
		"dist": [300.0 * WORLD_SCALE, 16000.0 * WORLD_SCALE]},
	# Stage 1.48: the Swedish and Finnish peasants' own boats across to Stockholm, Reval, Åbo and Danzig
	"peasant": {"name": "Peasant skuta", "weight": 6, "ships": ["skuta"], "size": [1, 1], "nations": ["Sweden"],
		"goods": ["butter", "fish", "timber", "tar", "leather", "wheat", "salt", "iron"],
		"dist": [300.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE], "region": "north", "lon": [11.5, 30.5]},
	"pomor": {"name": "Pomor koch", "weight": 6, "ships": ["koch", "koch", "lodya"], "size": [1, 2], "nations": ["Muscovy"],
		"ports": ["kholmogory", "solovki", "varzuga", "pustozersk", "vardo"],
		"goods": ["furs", "walrus", "salt", "fish", "stockfish", "wheat", "iron", "cloth"],
		"dist": [300.0 * WORLD_SCALE, 14000.0 * WORLD_SCALE]},
	# ...and the balangays and praus of the Philippines, Sulu, Brunei and the Moluccas
	"prahu": {"name": "Island prau", "weight": 5, "ships": ["balangay", "balangay", "lancaran"], "size": [1, 2],
		"nations": ["Brunei", "Sulu", "Cebu", "Butuan", "Ternate", "Tidore", "Hitu", "Banda"],
		"goods": ["gold", "wax", "pearls", "spices", "cotton", "porcelain", "rice", "camphor", "calico"],
		"dist": [400.0 * WORLD_SCALE, 7000.0 * WORLD_SCALE], "region": "indian", "lon": [113.0, 132.0]},
	# Stage 1.42: the wangkangs of the Gulf of Siam and the coasts of Champa and Dai Viet
	"wangkang": {"name": "Wangkang", "weight": 5, "ships": ["wangkang", "wangkang", "jong"], "size": [1, 2],
		"nations": ["Ayutthaya", "Patani", "Cambodia", "Champa", "DaiViet", "Malacca", "Brunei"],
		"goods": ["rice", "sappanwood", "aloeswood", "ivory", "lac", "porcelain", "silk", "pepper", "gold", "cinnamon", "calico", "camphor"],
		"dist": [600.0 * WORLD_SCALE, 10000.0 * WORLD_SCALE], "region": "indian", "lon": [99.0, 122.0]},
	# Stage 1.37: the Strait of Malacca
	"malay": {"name": "Malay prau", "weight": 5, "ships": ["lancaran", "dhoni"], "size": [1, 2],
		"goods": ["rice", "tin", "fish", "spices", "calico", "porcelain"],
		"dist": [150.0 * WORLD_SCALE, 4000.0 * WORLD_SCALE], "region": "indian", "lon": [95.0, 132.0]},
	# Stage 1.50: Oceania -- the island peoples' own voyages: the double canoes of Tonga, Samoa, Fiji and the Society
	# Islands carrying tapa, mats, feathers and kava between the chiefdoms; Hawai'i's canoes between its islands; the
	# Chamorro and Caroline proas; the Motu lakatoi on the hiri; the Maori waka along Aotearoa's coasts
	"voyaging": {"name": "Voyaging canoe", "weight": 3, "ships": ["tongiaki", "tongiaki"], "size": [1, 2],
		"ports": ["lapaha", "vavau", "verata", "lakeba", "leulumoega", "safotulafai"],   # (Stage 1.51: not across the seam to Ra'iatea)
		"goods": ["tapa", "feathers", "kava", "pots", "pearls", "timber", "fish"], "dist": [300.0 * WORLD_SCALE, 14000.0 * WORLD_SCALE]},
	"hawaii_canoe": {"name": "Hawaiian double canoe", "weight": 3, "ships": ["kaulua"], "size": [1, 2],
		"ports": ["waipio", "kailua", "lahaina", "waikiki"], "goods": ["tapa", "feathers", "fish", "salt"],
		"dist": [150.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE]},
	"proa": {"name": "Flying proa", "weight": 2, "ships": ["proa"], "size": [1, 2], "ports": ["hagatna", "nan_madol", "leluh"],
		"goods": ["tortoiseshell", "kava", "rice", "pearls", "fish"], "dist": [300.0 * WORLD_SCALE, 14000.0 * WORLD_SCALE]},
	"hiri": {"name": "Hiri lakatoi", "weight": 2, "ships": ["lakatoi"], "size": [1, 3], "ports": ["hanuabada", "orokolo"],
		"goods": ["pots", "sago", "feathers", "pearls"], "dist": [150.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE]},
	# Stage 1.51: the kula expeditions of the Massim; the Solomons' war canoes; Kanak double canoes between New Caledonia,
	# the Loyalty Islands and Efate; Ainu boats round Ezo and to the Japanese at Kaminokuni
	"kula": {"name": "Kula expedition", "weight": 2, "ships": ["masawa"], "size": [2, 4], "ports": ["kiriwina", "muyuw", "dobu", "amphlett"],
		"goods": ["shellmoney", "pots", "sago", "timber", "pounamu"], "dist": [150.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE]},
	"solomons": {"name": "Tomoko", "weight": 1, "ships": ["tomoko"], "size": [1, 2], "ports": ["roviana", "langalanga"],
		"goods": ["shellmoney", "tortoiseshell"], "dist": [300.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE]},
	"kanak": {"name": "Kanak double canoe", "weight": 1, "ships": ["tongiaki"], "size": [1, 1], "ports": ["hienghene", "mare", "mele"],
		"goods": ["pounamu", "kava", "tapa", "fish"], "dist": [300.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE]},
	"ezo": {"name": "Ainu boat", "weight": 3, "ships": ["itaomachip"], "size": [1, 2], "ports": ["kaminokuni", "yoichi", "ishikari", "soya", "akkeshi", "shiranushi"],
		"goods": ["fish", "kelp", "furs", "hawks", "silk", "rice", "iron", "lacquerware"], "dist": [300.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE]},
	# Stage 1.52: the eastern Pacific -- canoes between the Society Islands, the Tuamotu, the Cooks, the Marquesas and
	# Mangareva; the spondylus rafts of the Manteno and the Chincha, from Panama's Pearl Islands down to Coquimbo; the
	# Mesoamerican coasting canoes; the Chumash tomols to the islands; the Haida's and Makah's canoes
	"east_polynesia": {"name": "Voyaging canoe", "weight": 2, "ships": ["tongiaki"], "size": [1, 2],
		"ports": ["opoa", "papara", "avarua", "anaa", "taiohae", "atuona", "rikitea"],
		"goods": ["tapa", "pearls", "feathers", "tortoiseshell", "kava", "timber", "fish"], "dist": [300.0 * WORLD_SCALE, 14000.0 * WORLD_SCALE]},
	"spondylus": {"name": "Balsa raft", "weight": 4, "ships": ["balsa", "balsa"], "size": [1, 3],
		"ports": ["jocay", "salango", "puna", "tumbes", "chanchan", "pachacamac", "chincha", "arica", "coquimbo", "terarequi", "copiapo", "aliamapu"],
		"goods": ["shellmoney", "copper", "silver", "gold", "cotton", "timber", "fish"], "dist": [300.0 * WORLD_SCALE, 16000.0 * WORLD_SCALE]},
	"acalli": {"name": "Coasting canoe", "weight": 2, "ships": ["acalli"], "size": [1, 3], "ports": ["tehuantepec", "xoconochco", "nata", "terarequi"],
		"goods": ["cacao", "cochineal", "cotton", "feathers", "salt", "gold", "pearls"], "dist": [300.0 * WORLD_SCALE, 12000.0 * WORLD_SCALE]},
	"tomol": {"name": "Tomol", "weight": 1, "ships": ["tomol"], "size": [1, 2], "ports": ["syuxtun", "limuw"],
		"goods": ["shellmoney", "fish", "furs"], "dist": [60.0 * WORLD_SCALE, 3000.0 * WORLD_SCALE]},
	"northwest": {"name": "Cedar canoe", "weight": 1, "ships": ["tluu"], "size": [1, 2], "ports": ["skidegate", "ozette"],
		"goods": ["furs", "fish", "timber", "shellmoney"], "dist": [300.0 * WORLD_SCALE, 12000.0 * WORLD_SCALE]},
	# Stage 1.53: the Caribbean -- the Indies fleets between Seville, the Canaries and Hispaniola; the Taino's great canoes
	# between the islands; the Kalinago's piraguas raiding north into Boriken and Hispaniola
	"indies": {"name": "Indies caravel", "weight": 3, "ships": ["caravelaRedonda", "nau", "lightCaravel"], "size": [1, 3],
		"ports": ["seville", "laspalmas", "santacruz", "santo_domingo", "puerto_plata"], "nations": ["Castile"], "long_haul": true, "escort": 0.5,
		"goods": ["gold", "cotton", "wheat", "wine", "oil", "cloth", "iron", "horses", "linen"], "dist": [3000.0 * WORLD_SCALE, 80000.0 * WORLD_SCALE]},
	"taino": {"name": "Taino canoe", "weight": 3, "ships": ["canoa"], "size": [1, 2],
		"ports": ["yaguana", "boca_yuma", "guaynia", "maima", "baracoa", "jagua", "guanahani"],
		"goods": ["cassava", "cotton", "tobacco", "fish", "gold", "shellmoney"], "dist": [300.0 * WORLD_SCALE, 12000.0 * WORLD_SCALE]},
	"kalinago": {"name": "Kalinago piragua", "weight": 1, "ships": ["piragua"], "size": [1, 3],
		"ports": ["waitukubuli", "karukera", "hairouna", "guaynia"], "goods": ["cassava", "cotton", "fish"],
		"dist": [300.0 * WORLD_SCALE, 12000.0 * WORLD_SCALE]},
	# Stage 1.56: the Gulf, Yucatan and Central America -- the Maya trading canoes right round Yucatan from the Gulf to
	# Honduras; the Gulf coast's canoes from Tabasco to the Panuco; the Calusa's twin canoes about Florida's bays and the
	# Keys; the Guaymi's canoes in Veragua; and Columbus's fourth voyage, the "High Voyage" of 1502-04, four caravels from
	# Santo Domingo coasting Honduras and Veragua in search of a strait to the Indies, trading hawks' bells for gold
	"maya": {"name": "Maya trading canoe", "weight": 3, "ships": ["chem"], "size": [1, 2],
		"ports": ["ecab", "zama", "cuzamil", "chactemal", "campeche", "champoton", "xicalango", "potonchan", "guanaja", "caxinas"],
		"goods": ["salt", "wax", "cacao", "cotton", "feathers", "copper", "pounamu", "fish"], "dist": [300.0 * WORLD_SCALE, 16000.0 * WORLD_SCALE]},
	"gulf_coast": {"name": "Gulf canoe", "weight": 2, "ships": ["acalli"], "size": [1, 2],
		"ports": ["xicalango", "potonchan", "coatzacualco", "cempoala", "quiahuiztlan", "tochpan", "tamiahua", "panuco"],
		"goods": ["cacao", "vanilla", "rubber", "cotton", "salt", "feathers", "fish"], "dist": [300.0 * WORLD_SCALE, 14000.0 * WORLD_SCALE]},
	"calusa": {"name": "Calusa canoes", "weight": 1, "ships": ["twincanoe"], "size": [1, 2], "ports": ["calos", "matecumbe", "tocobaga"],
		"goods": ["fish", "shellmoney", "furs", "tortoiseshell"], "dist": [300.0 * WORLD_SCALE, 8000.0 * WORLD_SCALE]},
	"guaymi": {"name": "Guaymi canoe", "weight": 1, "ships": ["acalli"], "size": [1, 2], "ports": ["veragua", "cerebaro"],
		"goods": ["gold", "fish", "cotton", "salt"], "dist": [150.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE]},
	"high_voyage": {"name": "Admiral's caravel", "weight": 1, "ships": ["lightCaravel"], "size": [2, 4],
		"ports": ["santo_domingo", "maima", "guanaja", "caxinas", "cerebaro", "veragua"], "nations": ["Castile"],
		"goods": ["gold", "cotton", "cacao", "cloth", "iron"], "dist": [300.0 * WORLD_SCALE, 40000.0 * WORLD_SCALE]},
	# Stage 1.57: Brazil, Tierra Firme and the Azores -- Noronha's brazilwood ships from Lisbon; the Azores' caravels;
	# the licensed Spanish caravels on the Pearl Coast (Guerra, Ojeda, Bastidas); the Tupi's war canoes along the coast;
	# the canoes of the Pearl Coast and of the coast from Coro to Calamar
	"brazil_wood": {"name": "Brazilwood ship", "weight": 2, "ships": ["nau", "caravelaRedonda"], "size": [1, 2],
		"ports": ["lisbon", "acajutibiro", "pernambuco", "kirimure", "porto_seguro", "cabo_frio", "guanabara"], "nations": ["Portugal"],
		"long_haul": true, "escort": 0.3,
		"goods": ["brazilwood", "feathers", "cotton", "iron", "cloth", "glass"], "dist": [3000.0 * WORLD_SCALE, 90000.0 * WORLD_SCALE]},
	"azores": {"name": "Azores caravel", "weight": 2, "ships": ["lightCaravel", "barinel"], "size": [1, 2],
		"ports": ["lisbon", "angra", "vila_franca", "funchal"], "nations": ["Portugal"],
		"goods": ["wheat", "woad", "cloth", "wine", "iron", "linen"], "dist": [3000.0 * WORLD_SCALE, 45000.0 * WORLD_SCALE]},
	"pearl_coast": {"name": "Pearl caravel", "weight": 2, "ships": ["lightCaravel"], "size": [1, 2],
		"ports": ["seville", "santo_domingo", "paraguachoa", "cumana", "coro", "gaira", "calamar"], "nations": ["Castile"], "long_haul": true,
		"goods": ["pearls", "gold", "brazilwood", "cloth", "iron", "glass", "wine"], "dist": [1000.0 * WORLD_SCALE, 80000.0 * WORLD_SCALE]},
	"tupi": {"name": "Tupi canoe", "weight": 2, "ships": ["igara"], "size": [1, 3],
		"ports": ["acajutibiro", "pernambuco", "kirimure", "porto_seguro", "cabo_frio", "guanabara", "sao_vicente", "meiembipe"],
		"goods": ["cassava", "cotton", "feathers", "fish", "brazilwood"], "dist": [300.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE]},
	"paria": {"name": "Paria canoe", "weight": 2, "ships": ["canoa"], "size": [1, 2], "ports": ["iere", "paraguachoa", "cumana"],
		"goods": ["pearls", "salt", "cotton", "tobacco", "cassava", "fish"], "dist": [300.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE]},
	"tierra_firme": {"name": "Coast canoe", "weight": 2, "ships": ["canoa"], "size": [1, 2], "ports": ["coro", "maracaibo", "gaira", "calamar"],
		"goods": ["gold", "salt", "cotton", "fish", "shellmoney", "tar"], "dist": [300.0 * WORLD_SCALE, 12000.0 * WORLD_SCALE]},
	# Stage 1.58: North America's Atlantic coast -- the Bristol men's voyages to the new found land (with their Azorean
	# partners) and the Corte-Reals' Portuguese caravels from Lisbon and Terceira; the birchbark canoes of the Gulf of St
	# Lawrence and the river; the dugouts of the Algonquian coast and of the south-east
	"new_found_land": {"name": "Bristol ship", "weight": 1, "ships": ["lightCaravel", "caravelaRedonda"], "size": [1, 2],
		"ports": ["bristol", "angra", "bonavista", "unamaki"], "nations": ["England"], "long_haul": true,
		"goods": ["furs", "hawks", "fish", "cloth", "iron"], "dist": [3000.0 * WORLD_SCALE, 80000.0 * WORLD_SCALE]},
	"terra_nova": {"name": "Corte-Real caravel", "weight": 1, "ships": ["lightCaravel"], "size": [1, 2],
		"ports": ["lisbon", "angra", "bonavista", "unamaki", "kjipuktuk"], "nations": ["Portugal"], "long_haul": true,
		"goods": ["furs", "hawks", "fish", "timber", "cloth", "iron"], "dist": [3000.0 * WORLD_SCALE, 80000.0 * WORLD_SCALE]},
	"st_lawrence": {"name": "Birchbark canoe", "weight": 2, "ships": ["birchbark"], "size": [1, 3],
		"ports": ["unamaki", "kjipuktuk", "tadoussac", "stadacona", "hochelaga", "pentagoet"],
		"goods": ["furs", "fish", "copper", "shellmoney", "tobacco"], "dist": [300.0 * WORLD_SCALE, 12000.0 * WORLD_SCALE]},
	"algonquian": {"name": "Mishoon", "weight": 2, "ships": ["mishoon"], "size": [1, 2],
		"ports": ["sowams", "patuxet", "manahatta", "skicoak", "roanoke"],
		"goods": ["shellmoney", "tobacco", "fish", "furs", "pearls", "copper"], "dist": [300.0 * WORLD_SCALE, 10000.0 * WORLD_SCALE]},
	# Stage 1.68: the far south of South America -- canoes on the Rio de la Plata; the Chono's and Huilliche's dalcas
	# among the islands from Chiloe to the Guaitecas; the Mapuche's wampos along their coast; the Yaghan's bark canoes on
	# the Beagle channel
	"plata": {"name": "Delta canoe", "weight": 1, "ships": ["igara"], "size": [1, 2],
		"ports": ["uruguay", "parana_guazu", "querandi"],
		"goods": ["fish", "leather", "feathers", "cassava", "pots"], "dist": [60.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE]},
	"chiloe": {"name": "Dalca", "weight": 1, "ships": ["dalca"], "size": [1, 2],
		"ports": ["guaitecas", "chiloe", "ainil"],
		"goods": ["fish", "furs", "timber", "wool", "kelp"], "dist": [300.0 * WORLD_SCALE, 12000.0 * WORLD_SCALE]},
	"araucania": {"name": "Wampo", "weight": 1, "ships": ["wampo"], "size": [1, 2],
		"ports": ["penco", "arauco", "ainil"],
		"goods": ["fish", "wool", "cloth", "gold", "pots"], "dist": [300.0 * WORLD_SCALE, 10000.0 * WORLD_SCALE]},
	"fuegian": {"name": "Bark canoe", "weight": 1, "ships": ["barkcanoe"], "size": [1, 2],
		"ports": ["ushuaia", "wulaia", "karukinka"],
		"goods": ["furs", "fish", "leather", "oil"], "dist": [200.0 * WORLD_SCALE, 6000.0 * WORLD_SCALE]},
	"southeast": {"name": "Dugout", "weight": 1, "ships": ["mishoon"], "size": [1, 2],
		"ports": ["guale", "saturiwa", "seloy", "tequesta", "matecumbe"],
		"goods": ["fish", "furs", "shellmoney", "tortoiseshell"], "dist": [300.0 * WORLD_SCALE, 10000.0 * WORLD_SCALE]},
	"waka": {"name": "Maori waka", "weight": 2, "ships": ["wakataua"], "size": [1, 1], "ports": ["tamaki", "turanganui", "arahura"],
		"goods": ["pounamu", "hemp", "fish"], "dist": [300.0 * WORLD_SCALE, 9000.0 * WORLD_SCALE]},
}
## Budget table: a trading fleet's wallet (ducats) per ship at the outset, [low, high]. Profits are kept up to
## WALLET_CAP times the high figure (the rest is sent home to the owners); a fleet that has lost most of its money
## is refinanced to the low figure when it next sails, so traffic never dies out.
const BUDGETS := {
	"coastal": [600.0, 2500.0], "barinels": [1200.0, 4000.0], "caravels": [2500.0, 7000.0], "grain": [2500.0, 9000.0],
	"biscay": [4000.0, 12000.0], "sugar": [6000.0, 18000.0], "carracks": [15000.0, 40000.0],
	"northsea": [800.0, 3000.0], "hanse": [5000.0, 14000.0], "wine": [5000.0, 15000.0],
	"aegean": [600.0, 2500.0], "levant": [8000.0, 22000.0], "blacksea": [3000.0, 9000.0], "venetian": [15000.0, 40000.0],
	"genoese": [10000.0, 28000.0], "ragusan": [5000.0, 14000.0],
	"guinea": [5000.0, 16000.0], "swahili": [600.0, 2500.0], "redsea": [4000.0, 12000.0],
	"india_run": [20000.0, 50000.0], "malabar": [5000.0, 15000.0], "coaster_in": [600.0, 2500.0], "malay": [600.0, 2500.0], "junk": [4000.0, 12000.0], "wangkang": [2500.0, 8000.0], "spice_run": [5000.0, 14000.0], "prahu": [800.0, 3000.0],
	"china_coast": [2500.0, 9000.0], "tally_trade": [15000.0, 40000.0], "korea_trade": [1500.0, 5000.0], "japan_coast": [1200.0, 4000.0], "ryukyu_trade": [5000.0, 15000.0],
	"baltic": [3000.0, 9000.0], "ommeland": [5000.0, 15000.0], "pomor": [1200.0, 4000.0], "peasant": [600.0, 2500.0], "nordland": [800.0, 3000.0],
	"voyaging": [600.0, 2500.0], "hawaii_canoe": [400.0, 1500.0], "proa": [400.0, 1500.0], "hiri": [400.0, 1500.0], "waka": [400.0, 1500.0],
	"kula": [400.0, 1500.0], "solomons": [400.0, 1500.0], "kanak": [400.0, 1500.0], "ezo": [600.0, 2500.0],
	"indies": [8000.0, 22000.0], "taino": [400.0, 1500.0], "kalinago": [300.0, 1200.0],
	"maya": [800.0, 3000.0], "gulf_coast": [600.0, 2500.0], "calusa": [300.0, 1200.0], "guaymi": [300.0, 1200.0], "high_voyage": [3000.0, 9000.0],
	"brazil_wood": [6000.0, 16000.0], "azores": [2500.0, 7000.0], "pearl_coast": [4000.0, 12000.0], "tupi": [300.0, 1200.0], "paria": [400.0, 1500.0],
	"tierra_firme": [500.0, 2000.0],
	"new_found_land": [3000.0, 9000.0], "terra_nova": [3000.0, 9000.0], "st_lawrence": [300.0, 1200.0], "algonquian": [300.0, 1200.0], "southeast": [300.0, 1200.0],
	"plata": [300.0, 1200.0], "chiloe": [300.0, 1200.0], "araucania": [300.0, 1200.0], "fuegian": [200.0, 800.0],
	"east_polynesia": [400.0, 1500.0], "spondylus": [1200.0, 4000.0], "acalli": [600.0, 2500.0], "tomol": [300.0, 1200.0], "northwest": [400.0, 1500.0],
}
const WALLET_CAP := 1.5
const REFINANCE := 0.4             # refinanced when the wallet falls under this share of the low figure
const STOCK_SHARE := 0.35          # buy at most this share of a port's stock of any one good
const MIN_MARGIN := 0.08           # ...and only goods expected to sell for this much more where bound
const SUPPLY_DAYS := [3.0, 90.0]   # provisions bought: half as much again as the passage and two days, within these
                                   # bounds (Stage 1.59: game days at the sea clock; was twice and a day, 2-10)
const PASSAGE_SPEED := 9.0         # world units/s a laden merchantman averages over a passage (for provisioning)

## Stage 1.38: where merchants choose to go. A pair of ports is worth its price gaps per day spent on the voyage, not
## per voyage, so a near market wins unless a far one pays much better; a fleet's tonnage sets how far it will trade at
## all (only big ships and convoys make the long voyages; the scheduled "long_haul" kinds go where they are sent); and
## no passage between ports of call is longer than LEG_DAYS, or than the food and water its holds can carry -- a longer
## voyage puts in at ports on the way, selling what pays there, buying for the next leg, watering and victualling.
const PORT_TURN := 880.0 * WORLD_SCALE          # a call in port, counted as the sailing distance it costs (world units)
const DIST_NORM := 4800.0 * WORLD_SCALE         # a voyage this long keeps the weight its price gaps give it
const REACH_BASE := 6000.0 * WORLD_SCALE     # how far (straight line) a fleet will trade: this...
const REACH_PER_TON := 24.0 * WORLD_SCALE    # ...and this per ton of its ships (one 30-ton barca 33.6 km; two 250-ton naus 90 km)
const LEG_DAYS := 5.0              # the longest passage between ports of call (Stage 1.44: 2.5 at half the scale -- the
                                   # same stretch of coast, twice the days). Stage 1.59: kept in the clock's old units
                                   # (a day = 1440 s of sailing) with LEG_RATIONS, so the route network -- the ports of
                                   # call, tuned and tested since -- doesn't move with the sea clock
const LEG_RATIONS := 30.0          # the rations a unit held when legs were reckoned (Economy.RATIONS is now 100)
const PROVISION_SHARE := 0.4       # the most of a hold given over to food and water
const STOP_OFFSET := 1600.0 * WORLD_SCALE        # a port of call lies within this of the route

## Some merchants keep a good offing: their routes stand well out from the coast between ports (longer, but
## clear of headlands and lee shores) — outside the patrols' watch, where corsairs may find them.
const OFFING_CELLS := 30.0        # routing cells (100 m) from land within which an offshore route pays extra
const OFFING_WEIGHT := 1.6        # extra cost per step right at the coast, fading to nothing at OFFING_CELLS
const OFFING_PORT_DIST := 800.0   # an offshore route's turning point lies outside every patrol's watch
const MAX_OFFING_DETOUR := 1.7    # ...and the route is at most this much longer than the direct one
const MERCHANT_GUNNERY := 0.5    # how much a merchantman's guns count in a pirate's reckoning (thin crews)
## Stage 1.40: some merchant fleets sail with warships of their own nation. A small coaster sails alone; a lone
## middling merchantman may have a small fighting ship astern of it; a big fleet may have a great warship leading as
## its flagship and another bringing up the rear. The rest sail unescorted -- prey for corsairs and for the player.
## Chances below, times the kind's "escort" factor (KINDS; 1 if not given).
const ESCORT_SMALL_TONS := 60.0    # merchantmen under this, sailing alone, never have an escort
const ESCORT_BIG_TONS := 300.0     # a fleet this big (all its merchantmen) counts as large
const ESCORT_MEDIUM_CHANCE := 0.3  # a middling fleet: one small fighting ship astern
const ESCORT_LARGE_CHANCE := 0.45  # a large fleet: a great warship leading...
const ESCORT_REAR_CHANCE := 0.4    # ...and, as often as not, another bringing up the rear
const LADEN := 0.88               # merchantmen sail deep-laden: a little slower than the same hull in ballast
const OFFSHORE_CHANCE := {"northsea": 0.35, "hanse": 0.55, "wine": 0.6, "coastal": 0.35, "barinels": 0.4, "caravels": 0.5, "grain": 0.55, "biscay": 0.6, "sugar": 0.6, "carracks": 0.6,
	"aegean": 0.25, "levant": 0.55, "blacksea": 0.5, "venetian": 0.3, "genoese": 0.6, "ragusan": 0.5, "guinea": 0.6, "swahili": 0.3, "redsea": 0.4, "india_run": 0.0, "malabar": 0.45, "coaster_in": 0.3, "malay": 0.3, "junk": 0.4, "spice_run": 0.4, "prahu": 0.2, "china_coast": 0.35, "tally_trade": 0.1, "korea_trade": 0.3, "japan_coast": 0.3, "ryukyu_trade": 0.3,
	"baltic": 0.4, "ommeland": 0.5, "pomor": 0.15, "peasant": 0.2, "nordland": 0.25,
	"voyaging": 0.5, "hawaii_canoe": 0.3, "proa": 0.5, "hiri": 0.2, "waka": 0.2, "kula": 0.3, "solomons": 0.2, "kanak": 0.3, "ezo": 0.2,
	"east_polynesia": 0.4, "spondylus": 0.3, "acalli": 0.15, "tomol": 0.1, "northwest": 0.2, "indies": 0.6, "taino": 0.3, "kalinago": 0.3,
	"maya": 0.3, "gulf_coast": 0.2, "calusa": 0.2, "guaymi": 0.1, "high_voyage": 0.4,
	"brazil_wood": 0.6, "azores": 0.5, "pearl_coast": 0.5, "tupi": 0.2, "paria": 0.2, "tierra_firme": 0.2,
	"new_found_land": 0.6, "terra_nova": 0.6, "st_lawrence": 0.2, "algonquian": 0.2, "southeast": 0.2,
	"plata": 0.1, "chiloe": 0.2, "araucania": 0.1, "fuegian": 0.1}

const PIRATE_COUNT := 32         # Stage 1.32: the Mediterranean east; 1.44: more sea to work
## tier: 0 a lone barca (may work inside a port's safe zone, never in the roads); 1 small raiders; 2 fustas;
## 3 the rare pirate galleon (a bounty prize). Stronger tiers keep further out to sea and chase harder.
const PIRATE_KINDS := {
	"skiff":      {"name": "Corsair barca", "weight": 38, "tier": 0, "ships": ["barca"]},
	"pair":       {"name": "Corsair barcas", "weight": 14, "tier": 1, "ships": ["barca", "barca"]},
	"raider":     {"name": "Corsair bergantim", "weight": 13, "tier": 1, "ships": ["bergantim"]},
	"raiders":    {"name": "Corsair raiders", "weight": 10, "tier": 1, "ships": ["bergantim", "barca"]},
	"bergantins": {"name": "Corsair bergantins", "weight": 7, "tier": 1, "ships": ["bergantim", "bergantim"]},
	"fusta":      {"name": "Corsair fusta", "weight": 8, "tier": 2, "ships": ["fusta"]},
	"fusta_pack": {"name": "Corsair fusta and consort", "weight": 6, "tier": 2, "ships": ["fusta", "bergantim"]},
	"squadron":   {"name": "Corsair squadron", "weight": 3, "tier": 2, "ships": ["fusta", "fusta", "fusta"]},
	"galiot":     {"name": "Corsair galiot", "weight": 5, "tier": 2, "ships": ["galiot"]},
	"feluccas":   {"name": "Corsair feluccas", "weight": 5, "tier": 1, "ships": ["feluca", "feluca"]},   # Stage 1.33
	"galleon":    {"name": "Pirate galleon", "weight": 1, "tier": 3, "ships": ["galleon"], "bounty": true},
}
## How far out from the nearest port each tier keeps (m): [nearest, typical].
const TIER_OFFSHORE := [[800.0, 1050.0], [900.0, 1200.0], [1000.0, 1400.0], [1300.0, 1800.0]]
## How far each tier follows a quarry that runs (m): the strong press the chase harder.
const CHASE_LIMIT := [950.0, 1100.0, 1350.0, 1500.0]
## Waters the corsairs haunt: off these ports (weight), well out to sea.
const LAIRS := {"algiers": 4, "oran": 4, "safi": 3, "asilah": 2, "cartagena": 2, "malaga": 2, "lagos": 2, "palma": 2, "laspalmas": 1,
	"galway": 2, "milford": 1, "kirkwall": 1, "brest": 2, "dieppe": 1, "hull": 1,     # the North: Irish, Welsh, Breton and Channel rovers
	# the East (Stage 1.32): the Barbary corsairs of Djerba and Tripoli (the Barbarossa brothers were starting out),
	# the Turkish rovers of the Albanian shore, the Morea and the islands, and Christian corsairs off Malta and Corsica
	"djerba": 4, "tripoli": 3, "bona": 2, "tunis": 2, "valona": 2, "modon": 2, "mytilene": 2, "karystos": 1, "antalya": 1,
	"malta": 1, "ajaccio": 1, "rhodes": 1}
const SAFE_RADIUS := 750.0        # round a port's roads: only a lone corsair barca starts a chase in here
const HARBOUR_RADIUS := 350.0     # nobody starts one this close in
const SIGHT := 800.0              # how far a pirate looks for prey (m)
const ENGAGE_RANGE := 300.0       # a hunt turns into a fight this close
const ENGAGE_RATIO := 1.0         # attack a fleet at least this outmatched by us...
const LONE_RATIO := 0.7           # ...or a lone ship even a little stronger than us
const OUTCLASSED := 0.4           # leave alone anything that makes us look this weak
const PIRATES_MAY_FLEE := true    # pirates run from a losing fight or a stronger pursuer
const FLEE_RATIO := 0.5           # in a fight, run when the odds fall below this
const THREAT_RANGE := 350.0       # a stronger ship this close (or a patrol coming for us) sets them running
const FLEE_SAFE := 650.0          # ...until it is this far astern

## Coastal patrols: every port (not villages, not the corsair havens) keeps one on a round off its roads.
const PATROL_KINDS := {
	"barcas":  {"name": "Coastal patrol", "weight": 5, "ships": ["barca", "barca"]},
	"caravel": {"name": "Coastal patrol caravel", "weight": 3, "ships": ["lightCaravel"]},
	"redonda": {"name": "Coastal patrol caravel", "weight": 2, "ships": ["caravelaRedonda"]},
	"fusta":   {"name": "Coastal patrol fusta", "weight": 2, "ships": ["fusta"]},
}
const BACKUP_KINDS := {
	"light_port":    {"name": "Harbour reinforcements", "ships": ["barca", "barca"]},
	"light_capital": {"name": "Harbour reinforcements", "ships": ["lightCaravel", "barca"]},
	"heavy_port":    {"name": "Harbour reinforcements", "ships": ["caravelaRedonda"]},
	"heavy_capital": {"name": "Royal war galley", "ships": ["galley"]},
}
const PATROL_RADIUS := 600.0      # the round a patrol sails off its port
const WATCH_RADIUS := 750.0       # corsairs inside this (from the roads: the safe zone) are engaged
const PATROL_FLEES := 0.3         # Stage 2.39: a patrol as badly beaten as this runs for home
const BACKUP_ODDS := 0.8          # a patrol this outmatched (or badly hurt) signals for help
const BACKUP_COOLDOWN := 240.0    # seconds before a port sends another wave
const BACKUP_HEAVY_COOLDOWN := 900.0   # ...and before it risks its heavier ship again
const BACKUP_WAVES := 2           # waves per alarm
const BACKUP_RESET := 900.0       # quiet seconds after which a new alarm may draw fresh waves

const NATION_ADJ := {"Corsairs": "Pirates", "Portugal": "Portuguese", "Castile": "Castilian", "Aragon": "Aragonese", "Morocco": "Moroccan", "Tlemcen": "Zayyanid",
	"England": "English", "Scotland": "Scottish", "Netherlands": "Netherlandish", "France": "French", "Hanse": "Hanseatic", "Denmark": "Danish",
	"Venice": "Venetian", "Genoa": "Genoese", "Florence": "Florentine", "Papal States": "Papal", "Ragusa": "Ragusan", "Ottoman": "Ottoman",
	"Hospitallers": "Hospitaller", "Mamluk": "Mamluk", "Hafsid": "Hafsid",
	"Kilwa": "Kilwan", "Mombasa": "Mombasan", "Malindi": "Malindian", "Swahili": "Swahili", "Mogadishu": "Benadir", "Adal": "Adali",
	"Tahirid": "Tahirid", "Ethiopia": "Ethiopian", "Jolof": "Wolof", "Mali": "Mandinka", "Benin": "Edo", "Kongo": "Kongo",
	"Sapes": "Sapi", "Kru": "Kru", "Khoikhoi": "Khoikhoi",
	"Hormuz": "Hormuzi", "Kathiri": "Kathiri", "Mahra": "Mahri", "Samma": "Sindhi", "Gujarat": "Gujarati", "Ahmadnagar": "Nizam Shahi",
	"Bijapur": "Adil Shahi", "Vijayanagara": "Vijayanagara", "Kolathiri": "Kolathiri", "Calicut": "the Zamorin's", "Cochin": "Cochinese",
	"Venad": "Venad", "Kotte": "Sinhalese", "Jaffna": "Jaffna", "Maldives": "Maldivian", "Bengal": "Bengali",
	"Malacca": "Malaccan",
	"Mushasha": "Musha'sha'", "Jabrid": "Jabrid", "Gajapati": "Gajapati", "Arakan": "Arakanese", "Pegu": "Peguan", "Ayutthaya": "Siamese",
	"Aceh": "Acehnese", "Pedir": "Pedir", "Pasai": "Pasai", "Aru": "Aru", "Barus": "Barus",
	"Patani": "Patani", "Cambodia": "Khmer", "Champa": "Cham", "DaiViet": "Vietnamese",
	"Demak": "Javanese", "Tuban": "Tuban", "Gresik": "Gresik", "Majapahit": "Majapahit", "Sunda": "Sundanese", "Palembang": "Palembang",
	"Bali": "Balinese", "Brunei": "Bruneian", "Sulu": "Tausug", "Cebu": "Cebuano", "Butuan": "Butuan", "Ternate": "Ternatan",
	"Tidore": "Tidorese", "Banda": "Bandanese", "Hitu": "Hitu",
	"Ming": "Chinese", "Joseon": "Korean", "Ashikaga": "Shogunal", "Hosokawa": "Hosokawa", "Ouchi": "Ouchi", "Shimazu": "Shimazu",
	"So": "Tsushima", "Matsura": "Matsura", "Hojo": "Hojo", "Ryukyu": "Ryukyuan",
	"Muscovy": "Muscovite", "Poland": "Polish", "Lithuania": "Lithuanian", "Teutonic Order": "Prussian", "Livonia": "Livonian",
	"Pomerania": "Pomeranian", "Crimea": "Crimean", "Hungary": "Hungarian", "Sweden": "Swedish", "Norway": "Norwegian",
	"Tonga": "Tongan", "Fiji": "Fijian", "Samoa": "Samoan", "Society Islands": "Ra'iatean", "Hawaii": "Hawaiian", "Maui": "Maui",
	"Oahu": "O'ahu", "Maori": "Maori", "Pohnpei": "Pohnpeian", "Kosrae": "Kosraean", "Chamorro": "Chamorro", "Motu": "Motu",
	"Kiriwina": "Trobriand", "Dobu": "Dobu", "New Georgia": "Roviana", "Malaita": "Malaitan", "Efate": "Efate", "Kanak": "Kanak",
	"Ainu": "Ainu", "Kakizaki": "Kakizaki",
	"Rarotonga": "Rarotongan", "Marquesas": "Marquesan", "Tuamotu": "Paumotu", "Mangareva": "Mangarevan", "Rapa Nui": "Rapa Nui",
	"Haida": "Haida", "Makah": "Makah", "Chumash": "Chumash", "Zapotec": "Zapotec", "Aztec": "Aztec", "Cueva": "Cueva",
	"Manteno": "Manteno", "Inca": "Inca",
	"Xaragua": "Taino", "Higuey": "Taino", "Boriken": "Taino", "Cuba": "Taino", "Jamaica": "Taino", "Lucayans": "Lucayan", "Kalinago": "Kalinago",
	"Ecab": "Maya", "Cozumel": "Maya", "Chetumal": "Maya", "Champoton": "Maya", "Campeche": "Maya", "Chontal": "Chontal",
	"Coatzacualco": "Coatzacualcan", "Totonac": "Totonac", "Huastec": "Huastec", "Calusa": "Calusa", "Tocobaga": "Tocobaga",
	"Pech": "Pech", "Veragua": "Guaymi",
	"Potiguara": "Potiguara", "Caete": "Caete", "Tupinamba": "Tupinamba", "Tupiniquim": "Tupiniquim", "Carijo": "Carijo", "Arua": "Arua",
	"Guaiqueri": "Guaiqueri", "Cumanagoto": "Cumanagoto", "Iere": "Iere", "Caquetio": "Caquetio", "Anu": "Anu", "Tairona": "Tairona",
	"Kalamari": "Kalamari",
	"Beothuk": "Beothuk", "Mikmaq": "Mi'kmaq", "Innu": "Innu", "Stadacona": "Stadaconan", "Hochelaga": "Hochelagan", "Wabanaki": "Wabanaki",
	"Wampanoag": "Wampanoag", "Lenape": "Lenape", "Chesapeake": "Chesepian", "Roanoke": "Roanoke", "Guale": "Guale", "Timucua": "Timucua",
	"Tequesta": "Tequesta",
	"Charrua": "Charrua", "Guarani": "Guarani", "Querandi": "Querandi", "Tehuelche": "Tehuelche", "Selknam": "Selk'nam", "Yaghan": "Yaghan",
	"Kawesqar": "Kawesqar", "Chono": "Chono", "Huilliche": "Huilliche", "Mapuche": "Mapuche", "Chango": "Chango"}
const DHOWS := {"dhoni": ["mtepe", "mtepe"], "parao": ["sambuk", "sambuk"],
	"barca": ["mtepe", "mtepe"], "barinel": ["mtepe", "sambuk"], "bergantim": ["mtepe", "mtepe"], "lightCaravel": ["sambuk", "sambuk"],
	"caravelaRedonda": ["sambuk", "sambuk"], "nau": ["sambuk", "sambuk"], "fusta": ["sambuk", "sambuk"], "galley": ["sambuk", "sambuk"]}
const INDIAN := {"barca": ["dhoni", "parao"], "barinel": ["dhoni", "sambuk"], "bergantim": ["parao", "parao"], "lightCaravel": ["sambuk", "parao"],
	"caravelaRedonda": ["sambuk", "parao"], "nau": ["sambuk", "sambuk"], "fusta": ["parao", "parao"], "galley": ["sambuk", "parao"],
	"mtepe": ["dhoni", "dhoni"]}
const MALAY := {"barca": ["dhoni", "lancaran"], "barinel": ["dhoni", "lancaran"], "bergantim": ["lancaran", "lancaran"], "lightCaravel": ["lancaran", "lancaran"],
	"caravelaRedonda": ["jong", "lancaran"], "nau": ["jong", "lancaran"], "fusta": ["lancaran", "lancaran"], "galley": ["lancaran", "lancaran"],
	"mtepe": ["dhoni", "dhoni"], "parao": ["lancaran", "lancaran"], "sambuk": ["jong", "dhoni"], "carraque": ["jong", "lancaran"]}
## Stage 1.41: Pegu and Siam -- coasters like the dhoni, the parao for war, and the great jong for the long trades
const BURMA := {"barca": ["dhoni", "parao"], "barinel": ["dhoni", "parao"], "bergantim": ["parao", "parao"], "lightCaravel": ["dhoni", "parao"],
	"caravelaRedonda": ["jong", "parao"], "nau": ["jong", "parao"], "fusta": ["parao", "parao"], "galley": ["parao", "parao"],
	"mtepe": ["dhoni", "dhoni"], "sambuk": ["jong", "parao"], "lancaran": ["dhoni", "parao"], "carraque": ["jong", "parao"]}
## Stage 1.46: Ming China (shachuan and wangkang for trade, the fuchuan for war), Japan (the kenminsen; the kobaya and
## sekibune for war), Korea (the joun-seon; the maengseon)
const CHINA := {"barca": ["wangkang", "fuchuan"], "barinel": ["shachuan", "fuchuan"], "bergantim": ["fuchuan", "fuchuan"], "lightCaravel": ["wangkang", "fuchuan"],
	"caravelaRedonda": ["shachuan", "fuchuan"], "nau": ["shachuan", "fuchuan"], "fusta": ["fuchuan", "fuchuan"], "galley": ["fuchuan", "fuchuan"],
	"dhoni": ["wangkang", "fuchuan"], "mtepe": ["wangkang", "wangkang"], "parao": ["fuchuan", "fuchuan"], "sambuk": ["shachuan", "fuchuan"],
	"lancaran": ["wangkang", "fuchuan"], "carraque": ["shachuan", "fuchuan"], "jong": ["shachuan", "fuchuan"]}
const JAPAN := {"barca": ["kenminsen", "kobaya"], "barinel": ["kenminsen", "sekibune"], "bergantim": ["kobaya", "kobaya"], "lightCaravel": ["kenminsen", "kobaya"],
	"caravelaRedonda": ["kenminsen", "sekibune"], "nau": ["kenminsen", "sekibune"], "fusta": ["kobaya", "kobaya"], "galley": ["sekibune", "sekibune"],
	"dhoni": ["kenminsen", "kobaya"], "mtepe": ["kenminsen", "kenminsen"], "parao": ["sekibune", "sekibune"], "sambuk": ["kenminsen", "sekibune"],
	"lancaran": ["kenminsen", "kobaya"], "carraque": ["kenminsen", "sekibune"], "jong": ["kenminsen", "sekibune"]}
const KOREA := {"barca": ["jounseon", "maengseon"], "barinel": ["jounseon", "maengseon"], "bergantim": ["maengseon", "maengseon"], "lightCaravel": ["jounseon", "maengseon"],
	"caravelaRedonda": ["jounseon", "maengseon"], "nau": ["jounseon", "maengseon"], "fusta": ["maengseon", "maengseon"], "galley": ["maengseon", "maengseon"],
	"dhoni": ["jounseon", "maengseon"], "mtepe": ["jounseon", "jounseon"], "parao": ["maengseon", "maengseon"], "sambuk": ["jounseon", "maengseon"],
	"lancaran": ["jounseon", "maengseon"], "carraque": ["jounseon", "maengseon"], "jong": ["jounseon", "maengseon"]}
## Stage 1.47: the Baltic's towns and orders sail cogs and hulks like the Hanse; Muscovy's Pomors the koch and the lodya,
## with the old ushkuy for war; the Crimean Tatars the caique and the fusta
const BALTIC := {"barca": ["cog", "cog"], "barinel": ["cog", "cog"], "lightCaravel": ["cog", "cog"],
	"caravelaRedonda": ["hulk", "hulk"], "nau": ["hulk", "hulk"], "fusta": ["cog", "cog"], "galley": ["hulk", "hulk"], "bergantim": ["cog", "cog"]}
const POMOR := {"barca": ["koch", "ushkuy"], "barinel": ["lodya", "ushkuy"], "lightCaravel": ["koch", "ushkuy"], "caravelaRedonda": ["lodya", "ushkuy"],
	"nau": ["lodya", "lodya"], "fusta": ["ushkuy", "ushkuy"], "galley": ["ushkuy", "ushkuy"], "bergantim": ["shnyaka", "ushkuy"],
	"cog": ["koch", "ushkuy"], "hulk": ["lodya", "lodya"], "knarr": ["koch", "koch"]}
const TATAR := {"barca": ["caique", "fusta"], "barinel": ["caique", "fusta"], "lightCaravel": ["caique", "fusta"], "caravelaRedonda": ["caique", "fusta"],
	"nau": ["caique", "fusta"], "fusta": ["fusta", "fusta"], "galley": ["fusta", "fusta"], "bergantim": ["caique", "fusta"]}
## Stage 1.43: the Philippines and Sulu -- the balangay for trade, the karakoa for war
const PHILIPPINES := {"barca": ["balangay", "karakoa"], "barinel": ["balangay", "karakoa"], "bergantim": ["karakoa", "karakoa"], "lightCaravel": ["balangay", "karakoa"],
	"caravelaRedonda": ["balangay", "karakoa"], "nau": ["balangay", "karakoa"], "fusta": ["karakoa", "karakoa"], "galley": ["karakoa", "karakoa"],
	"dhoni": ["balangay", "karakoa"], "mtepe": ["balangay", "balangay"], "parao": ["karakoa", "karakoa"], "sambuk": ["balangay", "karakoa"],
	"lancaran": ["balangay", "karakoa"], "carraque": ["balangay", "karakoa"]}
## ...and the Spice Islands: the kora-kora for war, Malay praus for trade
## Stage 1.50: Oceania's own canoes stand in for every foreign type there (no other hulls reached the Pacific)
const POLYNESIA := {"barca": ["tongiaki", "tongiaki"], "barinel": ["tongiaki", "tongiaki"], "bergantim": ["tongiaki", "tongiaki"], "lightCaravel": ["tongiaki", "tongiaki"], "caravelaRedonda": ["tongiaki", "tongiaki"], "nau": ["tongiaki", "tongiaki"], "fusta": ["tongiaki", "tongiaki"], "galley": ["tongiaki", "tongiaki"], "dhoni": ["tongiaki", "tongiaki"], "mtepe": ["tongiaki", "tongiaki"], "parao": ["tongiaki", "tongiaki"], "sambuk": ["tongiaki", "tongiaki"], "lancaran": ["tongiaki", "tongiaki"], "carraque": ["tongiaki", "tongiaki"], "jong": ["tongiaki", "tongiaki"], "wangkang": ["tongiaki", "tongiaki"], "ghe": ["tongiaki", "tongiaki"], "naveLatina": ["tongiaki", "tongiaki"]}
const HAWAII := {"barca": ["kaulua", "kaulua"], "barinel": ["kaulua", "kaulua"], "bergantim": ["kaulua", "kaulua"], "lightCaravel": ["kaulua", "kaulua"], "caravelaRedonda": ["kaulua", "kaulua"], "nau": ["kaulua", "kaulua"], "fusta": ["kaulua", "kaulua"], "galley": ["kaulua", "kaulua"], "dhoni": ["kaulua", "kaulua"], "mtepe": ["kaulua", "kaulua"], "parao": ["kaulua", "kaulua"], "sambuk": ["kaulua", "kaulua"], "lancaran": ["kaulua", "kaulua"], "carraque": ["kaulua", "kaulua"], "jong": ["kaulua", "kaulua"], "wangkang": ["kaulua", "kaulua"], "ghe": ["kaulua", "kaulua"], "naveLatina": ["kaulua", "kaulua"]}
const MAORI := {"barca": ["wakataua", "wakataua"], "barinel": ["wakataua", "wakataua"], "bergantim": ["wakataua", "wakataua"], "lightCaravel": ["wakataua", "wakataua"], "caravelaRedonda": ["wakataua", "wakataua"], "nau": ["wakataua", "wakataua"], "fusta": ["wakataua", "wakataua"], "galley": ["wakataua", "wakataua"], "dhoni": ["wakataua", "wakataua"], "mtepe": ["wakataua", "wakataua"], "parao": ["wakataua", "wakataua"], "sambuk": ["wakataua", "wakataua"], "lancaran": ["wakataua", "wakataua"], "carraque": ["wakataua", "wakataua"], "jong": ["wakataua", "wakataua"], "wangkang": ["wakataua", "wakataua"], "ghe": ["wakataua", "wakataua"], "naveLatina": ["wakataua", "wakataua"]}
const MICRONESIA := {"barca": ["proa", "proa"], "barinel": ["proa", "proa"], "bergantim": ["proa", "proa"], "lightCaravel": ["proa", "proa"], "caravelaRedonda": ["proa", "proa"], "nau": ["proa", "proa"], "fusta": ["proa", "proa"], "galley": ["proa", "proa"], "dhoni": ["proa", "proa"], "mtepe": ["proa", "proa"], "parao": ["proa", "proa"], "sambuk": ["proa", "proa"], "lancaran": ["proa", "proa"], "carraque": ["proa", "proa"], "jong": ["proa", "proa"], "wangkang": ["proa", "proa"], "ghe": ["proa", "proa"], "naveLatina": ["proa", "proa"]}
const PAPUA := {"barca": ["lakatoi", "proa"], "barinel": ["lakatoi", "proa"], "bergantim": ["lakatoi", "proa"], "lightCaravel": ["lakatoi", "proa"], "caravelaRedonda": ["lakatoi", "proa"], "nau": ["lakatoi", "proa"], "fusta": ["lakatoi", "proa"], "galley": ["lakatoi", "proa"], "dhoni": ["lakatoi", "proa"], "mtepe": ["lakatoi", "proa"], "parao": ["lakatoi", "proa"], "sambuk": ["lakatoi", "proa"], "lancaran": ["lakatoi", "proa"], "carraque": ["lakatoi", "proa"], "jong": ["lakatoi", "proa"], "wangkang": ["lakatoi", "proa"], "ghe": ["lakatoi", "proa"], "naveLatina": ["lakatoi", "proa"]}
const MASSIM := {"barca": ["masawa", "masawa"], "barinel": ["masawa", "masawa"], "bergantim": ["masawa", "masawa"], "lightCaravel": ["masawa", "masawa"], "caravelaRedonda": ["masawa", "masawa"], "nau": ["masawa", "masawa"], "fusta": ["masawa", "masawa"], "galley": ["masawa", "masawa"], "dhoni": ["masawa", "masawa"], "mtepe": ["masawa", "masawa"], "parao": ["masawa", "masawa"], "sambuk": ["masawa", "masawa"], "lancaran": ["masawa", "masawa"], "carraque": ["masawa", "masawa"], "jong": ["masawa", "masawa"], "wangkang": ["masawa", "masawa"], "ghe": ["masawa", "masawa"], "naveLatina": ["masawa", "masawa"]}
const SOLOMONS := {"barca": ["tomoko", "tomoko"], "barinel": ["tomoko", "tomoko"], "bergantim": ["tomoko", "tomoko"], "lightCaravel": ["tomoko", "tomoko"], "caravelaRedonda": ["tomoko", "tomoko"], "nau": ["tomoko", "tomoko"], "fusta": ["tomoko", "tomoko"], "galley": ["tomoko", "tomoko"], "dhoni": ["tomoko", "tomoko"], "mtepe": ["tomoko", "tomoko"], "parao": ["tomoko", "tomoko"], "sambuk": ["tomoko", "tomoko"], "lancaran": ["tomoko", "tomoko"], "carraque": ["tomoko", "tomoko"], "jong": ["tomoko", "tomoko"], "wangkang": ["tomoko", "tomoko"], "ghe": ["tomoko", "tomoko"], "naveLatina": ["tomoko", "tomoko"]}
const EZO := {"barca": ["itaomachip", "itaomachip"], "barinel": ["itaomachip", "itaomachip"], "bergantim": ["itaomachip", "itaomachip"], "lightCaravel": ["itaomachip", "itaomachip"], "caravelaRedonda": ["itaomachip", "itaomachip"], "nau": ["itaomachip", "itaomachip"], "fusta": ["itaomachip", "itaomachip"], "galley": ["itaomachip", "itaomachip"], "dhoni": ["itaomachip", "itaomachip"], "mtepe": ["itaomachip", "itaomachip"], "parao": ["itaomachip", "itaomachip"], "sambuk": ["itaomachip", "itaomachip"], "lancaran": ["itaomachip", "itaomachip"], "carraque": ["itaomachip", "itaomachip"], "jong": ["itaomachip", "itaomachip"], "wangkang": ["itaomachip", "itaomachip"], "ghe": ["itaomachip", "itaomachip"], "naveLatina": ["itaomachip", "itaomachip"]}
const CEDAR := {"barca": ["tluu", "tluu"], "barinel": ["tluu", "tluu"], "bergantim": ["tluu", "tluu"], "lightCaravel": ["tluu", "tluu"], "caravelaRedonda": ["tluu", "tluu"], "nau": ["tluu", "tluu"], "fusta": ["tluu", "tluu"], "galley": ["tluu", "tluu"], "dhoni": ["tluu", "tluu"], "mtepe": ["tluu", "tluu"], "parao": ["tluu", "tluu"], "sambuk": ["tluu", "tluu"], "lancaran": ["tluu", "tluu"], "carraque": ["tluu", "tluu"], "jong": ["tluu", "tluu"], "wangkang": ["tluu", "tluu"], "ghe": ["tluu", "tluu"], "naveLatina": ["tluu", "tluu"]}
const CHUMASH := {"barca": ["tomol", "tomol"], "barinel": ["tomol", "tomol"], "bergantim": ["tomol", "tomol"], "lightCaravel": ["tomol", "tomol"], "caravelaRedonda": ["tomol", "tomol"], "nau": ["tomol", "tomol"], "fusta": ["tomol", "tomol"], "galley": ["tomol", "tomol"], "dhoni": ["tomol", "tomol"], "mtepe": ["tomol", "tomol"], "parao": ["tomol", "tomol"], "sambuk": ["tomol", "tomol"], "lancaran": ["tomol", "tomol"], "carraque": ["tomol", "tomol"], "jong": ["tomol", "tomol"], "wangkang": ["tomol", "tomol"], "ghe": ["tomol", "tomol"], "naveLatina": ["tomol", "tomol"]}
const DUGOUT := {"barca": ["acalli", "acalli"], "barinel": ["acalli", "acalli"], "bergantim": ["acalli", "acalli"], "lightCaravel": ["acalli", "acalli"], "caravelaRedonda": ["acalli", "acalli"], "nau": ["acalli", "acalli"], "fusta": ["acalli", "acalli"], "galley": ["acalli", "acalli"], "dhoni": ["acalli", "acalli"], "mtepe": ["acalli", "acalli"], "parao": ["acalli", "acalli"], "sambuk": ["acalli", "acalli"], "lancaran": ["acalli", "acalli"], "carraque": ["acalli", "acalli"], "jong": ["acalli", "acalli"], "wangkang": ["acalli", "acalli"], "ghe": ["acalli", "acalli"], "naveLatina": ["acalli", "acalli"]}
const BALSA := {"barca": ["balsa", "balsa"], "barinel": ["balsa", "balsa"], "bergantim": ["balsa", "balsa"], "lightCaravel": ["balsa", "balsa"], "caravelaRedonda": ["balsa", "balsa"], "nau": ["balsa", "balsa"], "fusta": ["balsa", "balsa"], "galley": ["balsa", "balsa"], "dhoni": ["balsa", "balsa"], "mtepe": ["balsa", "balsa"], "parao": ["balsa", "balsa"], "sambuk": ["balsa", "balsa"], "lancaran": ["balsa", "balsa"], "carraque": ["balsa", "balsa"], "jong": ["balsa", "balsa"], "wangkang": ["balsa", "balsa"], "ghe": ["balsa", "balsa"], "naveLatina": ["balsa", "balsa"]}
const CANOA := {"barca": ["canoa", "canoa"], "barinel": ["canoa", "canoa"], "bergantim": ["canoa", "canoa"], "lightCaravel": ["canoa", "canoa"], "caravelaRedonda": ["canoa", "canoa"], "nau": ["canoa", "canoa"], "fusta": ["canoa", "canoa"], "galley": ["canoa", "canoa"], "dhoni": ["canoa", "canoa"], "mtepe": ["canoa", "canoa"], "parao": ["canoa", "canoa"], "sambuk": ["canoa", "canoa"], "lancaran": ["canoa", "canoa"], "carraque": ["canoa", "canoa"], "jong": ["canoa", "canoa"], "wangkang": ["canoa", "canoa"], "ghe": ["canoa", "canoa"], "naveLatina": ["canoa", "canoa"]}
const PIRAGUA := {"barca": ["piragua", "piragua"], "barinel": ["piragua", "piragua"], "bergantim": ["piragua", "piragua"], "lightCaravel": ["piragua", "piragua"], "caravelaRedonda": ["piragua", "piragua"], "nau": ["piragua", "piragua"], "fusta": ["piragua", "piragua"], "galley": ["piragua", "piragua"], "dhoni": ["piragua", "piragua"], "mtepe": ["piragua", "piragua"], "parao": ["piragua", "piragua"], "sambuk": ["piragua", "piragua"], "lancaran": ["piragua", "piragua"], "carraque": ["piragua", "piragua"], "jong": ["piragua", "piragua"], "wangkang": ["piragua", "piragua"], "ghe": ["piragua", "piragua"], "naveLatina": ["piragua", "piragua"]}
const BIRCHBARK := {"barca": ["birchbark", "birchbark"], "barinel": ["birchbark", "birchbark"], "bergantim": ["birchbark", "birchbark"], "lightCaravel": ["birchbark", "birchbark"], "caravelaRedonda": ["birchbark", "birchbark"], "nau": ["birchbark", "birchbark"], "fusta": ["birchbark", "birchbark"], "galley": ["birchbark", "birchbark"], "dhoni": ["birchbark", "birchbark"], "mtepe": ["birchbark", "birchbark"], "parao": ["birchbark", "birchbark"], "sambuk": ["birchbark", "birchbark"], "lancaran": ["birchbark", "birchbark"], "carraque": ["birchbark", "birchbark"], "jong": ["birchbark", "birchbark"], "wangkang": ["birchbark", "birchbark"], "ghe": ["birchbark", "birchbark"], "naveLatina": ["birchbark", "birchbark"]}
const MISHOON := {"barca": ["mishoon", "mishoon"], "barinel": ["mishoon", "mishoon"], "bergantim": ["mishoon", "mishoon"], "lightCaravel": ["mishoon", "mishoon"], "caravelaRedonda": ["mishoon", "mishoon"], "nau": ["mishoon", "mishoon"], "fusta": ["mishoon", "mishoon"], "galley": ["mishoon", "mishoon"], "dhoni": ["mishoon", "mishoon"], "mtepe": ["mishoon", "mishoon"], "parao": ["mishoon", "mishoon"], "sambuk": ["mishoon", "mishoon"], "lancaran": ["mishoon", "mishoon"], "carraque": ["mishoon", "mishoon"], "jong": ["mishoon", "mishoon"], "wangkang": ["mishoon", "mishoon"], "ghe": ["mishoon", "mishoon"], "naveLatina": ["mishoon", "mishoon"]}
const IGARA := {"barca": ["igara", "igara"], "barinel": ["igara", "igara"], "bergantim": ["igara", "igara"], "lightCaravel": ["igara", "igara"], "caravelaRedonda": ["igara", "igara"], "nau": ["igara", "igara"], "fusta": ["igara", "igara"], "galley": ["igara", "igara"], "dhoni": ["igara", "igara"], "mtepe": ["igara", "igara"], "parao": ["igara", "igara"], "sambuk": ["igara", "igara"], "lancaran": ["igara", "igara"], "carraque": ["igara", "igara"], "jong": ["igara", "igara"], "wangkang": ["igara", "igara"], "ghe": ["igara", "igara"], "naveLatina": ["igara", "igara"]}
## Stage 1.68: peoples of the pampa and Tierra del Fuego's plains who built no boats -- their few sail in borrowed rowboats
const ROWBOATS := {"barca": ["rowboat", "rowboat"], "barinel": ["rowboat", "rowboat"], "bergantim": ["rowboat", "rowboat"], "lightCaravel": ["rowboat", "rowboat"], "caravelaRedonda": ["rowboat", "rowboat"], "nau": ["rowboat", "rowboat"], "fusta": ["rowboat", "rowboat"], "galley": ["rowboat", "rowboat"], "dhoni": ["rowboat", "rowboat"], "mtepe": ["rowboat", "rowboat"], "parao": ["rowboat", "rowboat"], "sambuk": ["rowboat", "rowboat"], "lancaran": ["rowboat", "rowboat"], "carraque": ["rowboat", "rowboat"], "jong": ["rowboat", "rowboat"], "wangkang": ["rowboat", "rowboat"], "ghe": ["rowboat", "rowboat"], "naveLatina": ["rowboat", "rowboat"]}
const BARKCANOE := {"barca": ["barkcanoe", "barkcanoe"], "barinel": ["barkcanoe", "barkcanoe"], "bergantim": ["barkcanoe", "barkcanoe"], "lightCaravel": ["barkcanoe", "barkcanoe"], "caravelaRedonda": ["barkcanoe", "barkcanoe"], "nau": ["barkcanoe", "barkcanoe"], "fusta": ["barkcanoe", "barkcanoe"], "galley": ["barkcanoe", "barkcanoe"], "dhoni": ["barkcanoe", "barkcanoe"], "mtepe": ["barkcanoe", "barkcanoe"], "parao": ["barkcanoe", "barkcanoe"], "sambuk": ["barkcanoe", "barkcanoe"], "lancaran": ["barkcanoe", "barkcanoe"], "carraque": ["barkcanoe", "barkcanoe"], "jong": ["barkcanoe", "barkcanoe"], "wangkang": ["barkcanoe", "barkcanoe"], "ghe": ["barkcanoe", "barkcanoe"], "naveLatina": ["barkcanoe", "barkcanoe"]}
const DALCA := {"barca": ["dalca", "dalca"], "barinel": ["dalca", "dalca"], "bergantim": ["dalca", "dalca"], "lightCaravel": ["dalca", "dalca"], "caravelaRedonda": ["dalca", "dalca"], "nau": ["dalca", "dalca"], "fusta": ["dalca", "dalca"], "galley": ["dalca", "dalca"], "dhoni": ["dalca", "dalca"], "mtepe": ["dalca", "dalca"], "parao": ["dalca", "dalca"], "sambuk": ["dalca", "dalca"], "lancaran": ["dalca", "dalca"], "carraque": ["dalca", "dalca"], "jong": ["dalca", "dalca"], "wangkang": ["dalca", "dalca"], "ghe": ["dalca", "dalca"], "naveLatina": ["dalca", "dalca"]}
const WAMPO := {"barca": ["wampo", "wampo"], "barinel": ["wampo", "wampo"], "bergantim": ["wampo", "wampo"], "lightCaravel": ["wampo", "wampo"], "caravelaRedonda": ["wampo", "wampo"], "nau": ["wampo", "wampo"], "fusta": ["wampo", "wampo"], "galley": ["wampo", "wampo"], "dhoni": ["wampo", "wampo"], "mtepe": ["wampo", "wampo"], "parao": ["wampo", "wampo"], "sambuk": ["wampo", "wampo"], "lancaran": ["wampo", "wampo"], "carraque": ["wampo", "wampo"], "jong": ["wampo", "wampo"], "wangkang": ["wampo", "wampo"], "ghe": ["wampo", "wampo"], "naveLatina": ["wampo", "wampo"]}
const CHEM := {"barca": ["chem", "chem"], "barinel": ["chem", "chem"], "bergantim": ["chem", "chem"], "lightCaravel": ["chem", "chem"], "caravelaRedonda": ["chem", "chem"], "nau": ["chem", "chem"], "fusta": ["chem", "chem"], "galley": ["chem", "chem"], "dhoni": ["chem", "chem"], "mtepe": ["chem", "chem"], "parao": ["chem", "chem"], "sambuk": ["chem", "chem"], "lancaran": ["chem", "chem"], "carraque": ["chem", "chem"], "jong": ["chem", "chem"], "wangkang": ["chem", "chem"], "ghe": ["chem", "chem"], "naveLatina": ["chem", "chem"]}
const TWINCANOE := {"barca": ["twincanoe", "twincanoe"], "barinel": ["twincanoe", "twincanoe"], "bergantim": ["twincanoe", "twincanoe"], "lightCaravel": ["twincanoe", "twincanoe"], "caravelaRedonda": ["twincanoe", "twincanoe"], "nau": ["twincanoe", "twincanoe"], "fusta": ["twincanoe", "twincanoe"], "galley": ["twincanoe", "twincanoe"], "dhoni": ["twincanoe", "twincanoe"], "mtepe": ["twincanoe", "twincanoe"], "parao": ["twincanoe", "twincanoe"], "sambuk": ["twincanoe", "twincanoe"], "lancaran": ["twincanoe", "twincanoe"], "carraque": ["twincanoe", "twincanoe"], "jong": ["twincanoe", "twincanoe"], "wangkang": ["twincanoe", "twincanoe"], "ghe": ["twincanoe", "twincanoe"], "naveLatina": ["twincanoe", "twincanoe"]}
const MOLUCCAS := {"barca": ["lancaran", "korakora"], "barinel": ["lancaran", "korakora"], "bergantim": ["korakora", "korakora"], "lightCaravel": ["lancaran", "korakora"],
	"caravelaRedonda": ["lancaran", "korakora"], "nau": ["lancaran", "korakora"], "fusta": ["korakora", "korakora"], "galley": ["korakora", "korakora"],
	"dhoni": ["lancaran", "korakora"], "mtepe": ["lancaran", "lancaran"], "parao": ["korakora", "korakora"], "sambuk": ["lancaran", "korakora"],
	"carraque": ["lancaran", "korakora"]}
## Stage 1.42: the South China Sea coasts -- the wangkang for trade, the ghe for war, the jong for the longest runs
const SOUTH_CHINA_SEA := {"barca": ["wangkang", "ghe"], "barinel": ["wangkang", "ghe"], "bergantim": ["ghe", "ghe"], "lightCaravel": ["wangkang", "ghe"],
	"caravelaRedonda": ["wangkang", "ghe"], "nau": ["jong", "ghe"], "fusta": ["ghe", "ghe"], "galley": ["ghe", "ghe"], "dhoni": ["wangkang", "ghe"],
	"mtepe": ["wangkang", "wangkang"], "parao": ["ghe", "ghe"], "sambuk": ["wangkang", "ghe"], "lancaran": ["wangkang", "ghe"], "carraque": ["jong", "ghe"]}
## Stage 1.24: nations with their own ship types sail them in place of the Iberian ones (merchantmen, patrols and
## harbour reinforcements). [trade, war] replacement for each Iberian type.
const LOCAL_SHIPS := {
	"England": {"barca": ["crayer", "balinger"], "barinel": ["crayer", "balinger"], "lightCaravel": ["bark", "bark"],
		"caravelaRedonda": ["bark", "bark"], "nau": ["bark", "greatShip"], "fusta": ["balinger", "balinger"],
		"galley": ["greatShip", "greatShip"], "bergantim": ["balinger", "balinger"]},
	# Stage 1.25
	"Scotland": {"barca": ["crayer", "birlinn"], "barinel": ["crayer", "birlinn"], "lightCaravel": ["bark", "bark"],
		"caravelaRedonda": ["bark", "bark"], "nau": ["bark", "bark"], "fusta": ["birlinn", "birlinn"],
		"galley": ["bark", "greatShip"], "bergantim": ["birlinn", "birlinn"]},
	"France": {"barca": ["barque", "pinasse"], "barinel": ["barque", "pinasse"], "lightCaravel": ["barque", "barque"],
		"caravelaRedonda": ["nef", "nef"], "nau": ["nef", "carraque"], "fusta": ["pinasse", "pinasse"],
		"galley": ["carraque", "carraque"], "bergantim": ["pinasse", "pinasse"]},
	"Netherlands": {"barca": ["buss", "cog"], "barinel": ["buss", "cog"], "lightCaravel": ["buss", "cog"],
		"caravelaRedonda": ["hulk", "hulk"], "nau": ["hulk", "hulk"], "fusta": ["cog", "cog"],
		"galley": ["hulk", "hulk"], "bergantim": ["cog", "cog"]},
	"Hanse": {"barca": ["cog", "cog"], "barinel": ["cog", "cog"], "lightCaravel": ["cog", "cog"],
		"caravelaRedonda": ["hulk", "hulk"], "nau": ["hulk", "hulk"], "fusta": ["cog", "cog"],
		"galley": ["hulk", "hulk"], "bergantim": ["cog", "cog"]},
	"Norway": {"barca": ["knarr", "femboring"], "barinel": ["knarr", "cog"], "lightCaravel": ["cog", "cog"], "caravelaRedonda": ["hulk", "hulk"],
		"nau": ["hulk", "hulk"], "fusta": ["femboring", "cog"], "galley": ["hulk", "hulk"], "bergantim": ["femboring", "femboring"]},
	"Denmark": {"barca": ["cog", "cog"], "barinel": ["cog", "cog"], "lightCaravel": ["cog", "cog"],
		"caravelaRedonda": ["hulk", "hulk"], "nau": ["hulk", "hulk"], "fusta": ["cog", "cog"],
		"galley": ["hulk", "hulk"], "bergantim": ["cog", "cog"]},
	"Aragon": {"bergantim": ["fragata", "fragata"], "barinel": ["feluca", "barinel"], "lightCaravel": ["naveLatina", "lightCaravel"]},
	"Morocco": {"fusta": ["fusta", "galiot"], "galley": ["galiot", "galiot"]},
	"Tlemcen": {"fusta": ["fusta", "galiot"], "galley": ["galiot", "galiot"]},
	# the Mediterranean east (Stage 1.32): galleys and carracks, the Mediterranean's own ships
	# (Stage 1.33: with the region's own ships -- marciliana, nave latina, caramoussal, djerm, caique, felucca, great galley,
	# bastarda and tarida)
	"Venice": {"barca": ["barca", "feluca"], "barinel": ["marciliana", "fusta"], "lightCaravel": ["naveLatina", "galiot"],
		"caravelaRedonda": ["naveLatina", "galiot"], "nau": ["marciliana", "galley"], "fusta": ["fusta", "galiot"],
		"galley": ["galeaGrossa", "bastarda"], "bergantim": ["feluca", "fusta"]},
	"Genoa": {"barca": ["barca", "feluca"], "barinel": ["feluca", "bergantim"], "lightCaravel": ["naveLatina", "galiot"],
		"caravelaRedonda": ["carraque", "galiot"], "nau": ["carraque", "carraque"], "fusta": ["fusta", "galiot"], "galley": ["carraque", "galley"]},
	"Florence": {"barinel": ["feluca", "bergantim"], "lightCaravel": ["naveLatina", "galiot"], "caravelaRedonda": ["carraque", "galiot"],
		"nau": ["carraque", "galley"], "galley": ["carraque", "galley"], "bergantim": ["feluca", "bergantim"]},
	"Papal States": {"barinel": ["feluca", "bergantim"], "caravelaRedonda": ["naveLatina", "galiot"], "nau": ["carraque", "galley"],
		"galley": ["galiot", "galley"], "bergantim": ["feluca", "bergantim"]},
	"Ragusa": {"barinel": ["marciliana", "bergantim"], "lightCaravel": ["marciliana", "caravelaRedonda"], "caravelaRedonda": ["carraque", "caravelaRedonda"],
		"nau": ["carraque", "carraque"], "fusta": ["bergantim", "bergantim"], "galley": ["carraque", "carraque"], "bergantim": ["feluca", "bergantim"]},
	"Hospitallers": {"lightCaravel": ["naveLatina", "galiot"], "caravelaRedonda": ["carraque", "galiot"], "nau": ["carraque", "carraque"],
		"fusta": ["galiot", "galiot"], "galley": ["galley", "bastarda"], "bergantim": ["feluca", "bergantim"]},
	"Ottoman": {"barca": ["caique", "bergantim"], "barinel": ["caramoussal", "bergantim"], "lightCaravel": ["caramoussal", "fusta"],
		"caravelaRedonda": ["caramoussal", "galiot"], "nau": ["carraque", "bastarda"], "fusta": ["fusta", "galiot"], "galley": ["tarida", "galley"]},
	"Mamluk": {"barca": ["djerm", "barca"], "barinel": ["djerm", "bergantim"], "lightCaravel": ["naveLatina", "fusta"],
		"caravelaRedonda": ["naveLatina", "galiot"], "nau": ["carraque", "galley"], "fusta": ["fusta", "galiot"], "galley": ["tarida", "galley"]},
	"Hafsid": {"barinel": ["feluca", "bergantim"], "lightCaravel": ["naveLatina", "fusta"], "caravelaRedonda": ["naveLatina", "galiot"],
		"nau": ["carraque", "galiot"], "fusta": ["fusta", "galiot"], "galley": ["galiot", "galley"], "bergantim": ["feluca", "bergantim"]},
	# Stage 1.34: the Swahili towns, the Horn and Arabia sail dhows (patrols and harbour reinforcements too)
	"Kilwa": DHOWS, "Mombasa": DHOWS, "Malindi": DHOWS, "Swahili": DHOWS, "Mogadishu": DHOWS, "Adal": DHOWS, "Tahirid": DHOWS, "Ethiopia": DHOWS,
	# Stage 1.36: Arabia, Persia, Sind and Gujarat sail dhows; India's south, Ceylon, the Maldives and Bengal dhonis and paraos
	"Hormuz": DHOWS, "Kathiri": DHOWS, "Mahra": DHOWS, "Samma": DHOWS, "Gujarat": DHOWS,
	"Ahmadnagar": INDIAN, "Bijapur": INDIAN, "Vijayanagara": INDIAN, "Kolathiri": INDIAN, "Calicut": INDIAN, "Cochin": INDIAN,
	"Venad": INDIAN, "Kotte": INDIAN, "Jaffna": INDIAN, "Maldives": INDIAN, "Bengal": INDIAN,
	"Malacca": MALAY,     # Stage 1.37
	# Stage 1.41
	"Mushasha": DHOWS, "Jabrid": DHOWS, "Gajapati": INDIAN, "Arakan": INDIAN, "Pegu": BURMA, "Ayutthaya": SOUTH_CHINA_SEA,
	"Aceh": MALAY, "Pedir": MALAY, "Pasai": MALAY, "Aru": MALAY, "Barus": MALAY,
	"Patani": MALAY, "Cambodia": SOUTH_CHINA_SEA, "Champa": SOUTH_CHINA_SEA, "DaiViet": SOUTH_CHINA_SEA,
	"Demak": MALAY, "Tuban": MALAY, "Gresik": MALAY, "Majapahit": MALAY, "Sunda": MALAY, "Palembang": MALAY, "Bali": MALAY, "Brunei": MALAY,
	"Sulu": PHILIPPINES, "Cebu": PHILIPPINES, "Butuan": PHILIPPINES, "Ternate": MOLUCCAS, "Tidore": MOLUCCAS, "Banda": MOLUCCAS, "Hitu": MOLUCCAS,
	"Ming": CHINA, "Ryukyu": CHINA, "Joseon": KOREA, "Ashikaga": JAPAN, "Hosokawa": JAPAN, "Ouchi": JAPAN, "Shimazu": JAPAN, "So": JAPAN,
	"Matsura": JAPAN, "Hojo": JAPAN,
	"Poland": BALTIC, "Teutonic Order": BALTIC, "Livonia": BALTIC, "Pomerania": BALTIC, "Lithuania": BALTIC, "Muscovy": POMOR, "Crimea": TATAR,
	"Sweden": {"barca": ["skuta", "cog"], "barinel": ["skuta", "cog"], "lightCaravel": ["cog", "cog"], "caravelaRedonda": ["hulk", "hulk"],
		"nau": ["hulk", "hulk"], "fusta": ["cog", "cog"], "galley": ["hulk", "hulk"], "bergantim": ["skuta", "cog"]},
	"Hungary": {"barca": ["feluca", "fusta"], "lightCaravel": ["feluca", "fusta"], "caravelaRedonda": ["feluca", "fusta"], "nau": ["feluca", "fusta"],
		"galley": ["fusta", "fusta"], "barinel": ["feluca", "feluca"], "bergantim": ["feluca", "fusta"]},     # (Stage 1.50: no Portuguese bergantins on the Danube)
	# Stage 1.50: Oceania
	"Tonga": POLYNESIA, "Fiji": POLYNESIA, "Samoa": POLYNESIA,
	"Society Islands": POLYNESIA, "Hawaii": HAWAII, "Maui": HAWAII,
	"Oahu": HAWAII, "Maori": MAORI, "Pohnpei": MICRONESIA,
	"Kosrae": MICRONESIA, "Chamorro": MICRONESIA, "Motu": PAPUA,
	# Stage 1.51
	"Kiriwina": MASSIM, "Dobu": MASSIM, "New Georgia": SOLOMONS, "Malaita": SOLOMONS, "Efate": MICRONESIA, "Kanak": POLYNESIA,
	"Ainu": EZO, "Kakizaki": JAPAN,
	# Stage 1.52
	"Rarotonga": POLYNESIA, "Marquesas": POLYNESIA, "Tuamotu": POLYNESIA, "Mangareva": POLYNESIA, "Rapa Nui": MICRONESIA,
	"Haida": CEDAR, "Makah": CEDAR, "Chumash": CHUMASH, "Zapotec": DUGOUT, "Aztec": DUGOUT, "Cueva": DUGOUT,
	"Manteno": BALSA, "Inca": BALSA,
	# Stage 1.53
	"Xaragua": CANOA, "Higuey": CANOA, "Boriken": CANOA, "Cuba": CANOA, "Jamaica": CANOA, "Lucayans": CANOA, "Kalinago": PIRAGUA,
	# Stage 1.56
	"Ecab": CHEM, "Cozumel": CHEM, "Chetumal": CHEM, "Champoton": CHEM, "Campeche": CHEM, "Chontal": CHEM,
	"Coatzacualco": DUGOUT, "Totonac": DUGOUT, "Huastec": DUGOUT, "Veragua": DUGOUT,
	"Calusa": TWINCANOE, "Tocobaga": TWINCANOE, "Pech": CANOA,
	# Stage 1.57
	"Potiguara": IGARA, "Caete": IGARA, "Tupinamba": IGARA, "Tupiniquim": IGARA, "Carijo": IGARA, "Arua": IGARA,
	"Guaiqueri": CANOA, "Cumanagoto": PIRAGUA, "Iere": CANOA, "Caquetio": CANOA, "Anu": CANOA, "Tairona": CANOA, "Kalamari": CANOA,
	# Stage 1.58
	"Beothuk": BIRCHBARK, "Mikmaq": BIRCHBARK, "Innu": BIRCHBARK, "Stadacona": BIRCHBARK, "Hochelaga": BIRCHBARK, "Wabanaki": BIRCHBARK,
	"Wampanoag": MISHOON, "Lenape": MISHOON, "Chesapeake": MISHOON, "Roanoke": MISHOON, "Guale": MISHOON, "Timucua": MISHOON,
	"Tequesta": TWINCANOE,
	# Stage 1.68
	"Charrua": IGARA, "Guarani": IGARA, "Yaghan": BARKCANOE, "Kawesqar": BARKCANOE, "Chono": DALCA, "Huilliche": DALCA,
	"Mapuche": WAMPO, "Chango": BALSA, "Querandi": ROWBOATS, "Tehuelche": ROWBOATS, "Selknam": ROWBOATS,
}


func local_type(type_id: String, nation: String, war := false) -> String:
	var m: Dictionary = LOCAL_SHIPS.get(nation, {})
	if not m.has(type_id):
		return type_id
	var t: String = m[type_id][1 if war else 0]
	return t if World.ships.has(t) else type_id

# Stage 1.45: keeping fleets together
const FOLLOW_BOOST := 1.15          # a ship astern of her station may sail at up to this times her flagship's speed (+1)
const ENGAGED_HOLD := 8.0           # seconds a fleet counts as in action after the last sign of a fight
const REGROUP_WAIT := 220.0         # a straggler this far from her station: the flagship eases off...
const REGROUP_SLOW := 0.4           # ...down to this share of her pace when one is REGROUP_WAIT + 500 m astern
const ADRIFT_FAR := 300.0           # a ship further than this from her station and not closing on it is adrift...
const ADRIFT_REPLAN := 15.0         # ...after this long she plans a fresh path to her station
const ADRIFT_REJOIN := 45.0         # ...after this long, or ever further than REJOIN_FAR, she is put back on station
const REJOIN_FAR := 1500.0          #    (only out of the player's sight -- or after ADRIFT_GIVEUP whatever happens)
const REJOIN_HIDDEN := 2800.0
const ADRIFT_GIVEUP := 90.0
var player_engaged := 0.0           # seconds the player's ships still count as in action (a corsair hunting them)
const LOD_DIST := 3500.0           # fleets further than this from the player are simulated coarsely...
const LOD_STEP := 0.25             # ...a step every quarter second (the tests run at half-second steps anyway)
## Stage 1.54: fleets well beyond the ships' view distance are held "abstract" -- one position moving along the
## route at the fleet's pace, the consorts set on station behind it, with no steering, look-out or collisions.
## They come back to the full simulation this far past the view distance, long before they could be seen.
const ABSTRACT_MARGIN := 1600.0
## Stage 1.60: ships on land. Every LAND_CHECK seconds (and as a fleet is made) each ship is looked at: one standing
## where the ground is higher than LAND_H is aground. Merchantmen (with their cargo and provisions), patrols and the
## player's own ships are floated off into the nearest safe water; a pirate fleet is scrapped and another spawned
## elsewhere -- unless the player can see it, when it too is floated off rather than vanishing before his eyes.
const LAND_H := -0.5
const LAND_CHECK := 2.0
const PIRATE_SPAWN_TRIES := 8
var land_log := {}                 # for tests: merchants_floated, pirates_scrapped, pirates_redrawn, ...
var _land_t := 0.0
const ABSTRACT_HYST := 800.0      # ...and are let go again only this much further out
const ABSTRACT_STEP := 1.0        # seconds between an abstract fleet's steps
const ABSTRACT_CLEAR := 1500.0    # a fleet setting out is held abstract only once it is this far from where it weighed
var abstract_far := true          # the full-simulation tests turn it off
var abstract_log := {"held": 0, "woken": 0, "arrived": 0}

var fleets: Array = []
var player_trail: Array = []       # where the player's ship has been, newest first (Stage 1.31: escorts follow it)
var wrecks: Array = []        # [pos, heading, L, B]: abandoned hulls lying low in the water, to be steered round
var player: Node3D                 # the player's Ship while at sea (set by the sea scene), else null
var ready_done := false
var arrivals := 0
var collisions := 0
var sunk := 0
var detour_log := {}
var collision_log := {}          # what met what, for the tests
var _grid := PackedByteArray()     # 1 = open water
var _coast := PackedByteArray()    # cells from the nearest land (capped at OFFING_CELLS; 0 on land)
var _gw := 0
var _gh := 0
var _paths := {}                   # "a>b" -> PackedVector2Array
var _rng := RandomNumberGenerator.new()
var _next_id := 0
var _next_uid := 0
var _respawn: Array = []           # seconds until a lost fleet is replaced
var _contact := {}                 # "uidA:uidB" -> cooldown, so one touch counts once
var pirate_log := {}               # for tests: hunts, fights, wins, losses, passed over (outclassed)
var _lairs: Array = []             # [port id, roads, seaward direction, weight]
var _port_roads: Array = []        # [port id, roads point]
var _backup := {}                  # port id -> {cd, heavy_cd, waves, quiet}
var backup_log := {}
var trade_log := {"loads": 0, "ballast": 0, "sales": 0, "refinanced": 0, "spent_goods": 0, "spent_supplies": 0, "revenue": 0}


func _ready() -> void:
	_rng.randomize()
	if Loading.staged:
		return
	var t0 := Time.get_ticks_msec()
	Loading.run_now(load_steps())
	if OS.has_environment("TW_PROFILE"): print("PROFILE merchants ready %d ms (astar %d calls, %.0f ms; route picking %.0f ms)" % [Time.get_ticks_msec() - t0, astar_calls, astar_ms, pick_ms])


## Stage 1.71: the traffic's start-up in pieces, for the loading screen.
func load_steps() -> Array:
	return [["Plotting the sea roads…", 4.0, _load_grids], ["Sending out the merchant fleets…", 7.0, _load_merchants],
		["Rousing the corsairs…", 1.0, _load_pirates], ["Posting the patrols…", 3.0, _load_patrols], ["Clearing the shoals…", 0.5, _load_watch]]


var _li := 0                     # how far the step now running has got
var _patrol_list: Array = []


func _load_grids() -> float:
	_li += 1
	match _li:
		1: _build_grid()
		2: if _ag_off == null: _ag_off = _make_astar(OFFING_WEIGHT)
		3: if _ag == null: _ag = _make_astar(0.0)
		4: _load_coarse_route()
		_:
			# Stage 1.54: every kind's port pairs up front (built on a kind's first departure they stalled a frame)
			for k in KINDS:
				_kind_pairs_from(k, "")
			_count_trades()
			_li = 0
			return 1.0
	return _li / 5.0


func _load_merchants() -> float:
	if _li >= FLEET_COUNT:
		_li = 0
		return 1.0
	_li += 1
	var f := _new_fleet("quiet" if _li % 3 == 0 else "")          # (Stage 2.85: a third of them where there is hardly anybody yet)
	if f.is_empty():
		return 0.99 * _li / FLEET_COUNT
	fleets.append(f)
	# the world starts busy: fleets part-way along their routes, some in port
	if _rng.randf() < 0.3:
		_enter_port(f, true)
		f.wait = _rng.randf_range(10.0, 200.0)
	else:
		_load_cargo(f)
		var path: PackedVector2Array = f.path
		var k := _rng.randi_range(1, maxi(1, path.size() - 2))
		f.seg = k
		var lead: Vector2 = path[k - 1].lerp(path[k], _rng.randf())
		_place_line(f, lead, _heading_to(lead, path[k]))
	var at: Vector2 = f.ships[0].pos
	for p: Dictionary in World.ports: if at.distance_squared_to(Vector2(p.dock[0], p.dock[1])) < ROUND_ABOUT * ROUND_ABOUT: _round[p.id] = int(_round.get(p.id, 0)) + 1
	return 0.99 * _li / FLEET_COUNT


func _load_pirates() -> float:
	if _li == 0:
		_find_lairs()
	if _li >= PIRATE_COUNT:
		_li = 0
		return 1.0
	_li += 1
	var pf := _new_pirate_fleet()
	if not pf.is_empty():
		fleets.append(pf)
	return 0.99 * _li / PIRATE_COUNT


func _load_patrols() -> float:
	if _li == 0:
		_patrol_list = Array(_patrol_ports())
	if _li >= _patrol_list.size():
		_li = 0
		return 1.0
	var pt := _new_patrol(_patrol_list[_li])
	_li += 1
	if not pt.is_empty():
		fleets.append(pt)
	return 0.99 * _li / _patrol_list.size()


func _load_watch() -> void:
	# Stage 1.60: nobody starts the game aground (merchants and patrols are floated off, pirates drawn again)
	for f in fleets.duplicate():
		_land_watch(f, true)
	for f in fleets.duplicate():
		if f.get("remove", false): fleets.erase(f)
	ready_done = true


# ------------------------------------------------------------------ fleets and ships
func _new_ship(type_id: String) -> Dictionary:
	var st: Dictionary = World.ships[type_id]
	_next_uid += 1
	return {"uid": _next_uid, "type": type_id, "pos": Vector2.ZERO, "heading": 0.0, "speed": 0.0,
		"hp": float(st.hull_hp), "max_hp": float(st.hull_hp), "L": float(st.length), "B": float(st.beam), "tons": float(st.tons),
		"state": "sail", "sink": 0.0, "anchor": Vector2.ZERO, "launch": 0.0, "avoid_t": 0.0, "steer": 0.0, "blocker": "", "throttle": 1.0}


func _pick_kind() -> String:
	var total := 0
	for k in KINDS: total += int(KINDS[k].weight)
	var r := _rng.randi_range(1, total)
	for k in KINDS:
		r -= int(KINDS[k].weight)
		if r <= 0: return k
	return "coastal"


func _make_fleet(kind: String, route: Array, n: int) -> Dictionary:
	var K: Dictionary = KINDS[kind]
	var types: Array = []
	var nation: String = String(K.get("nation", World.port_by_id(route[0]).nation))
	for i in n:
		types.append(local_type(K.ships[_rng.randi() % K.ships.size()], nation))
	# the biggest hull leads
	types.sort_custom(func(a: String, b: String) -> bool: return float(World.ships[a].tons) > float(World.ships[b].tons))
	var ships: Array = []
	for t in types:
		var sh := _new_ship(t)
		sh.laden = LADEN
		var stt: Dictionary = World.ships[t]
		sh.crew = roundf(float(stt.crew_min) + (float(stt.crew_max) - float(stt.crew_min)) * _rng.randf_range(0.3, 0.75))   # thinner crews than a warship's
		sh.mix = CrewTypes.make_mix(int(sh.crew), "trade_galley" if float(stt.oar_speed) > 0.0 and float(stt.crew_min) > 20.0 else "trade", _rng)
		ships.append(sh)
	# Stage 1.40: the escort, if any -- the flagship ahead of the merchantmen, the other astern
	var esc := _escorts_for(kind, nation, types)
	for i in (esc[0] as Array).size():
		ships.insert(i, _new_escort(esc[0][i]))
	for t in esc[1]:
		ships.append(_new_escort(t))
	var f := {"id": _next_id, "kind": kind, "nation": nation, "from": route[0], "to": route[1],
		"path": route[2], "seg": 1, "state": "sail", "wait": 0.0, "trail": [], "ships": ships, "scatter": 0.0,
		"blocked": 0.0, "stuck": 0.0, "detours": 0, "role": "trade", "foes": {}, "offshore": route.size() > 3 and bool(route[3]),
		"wallet": _rng.randf_range(float(BUDGETS[kind][0]), float(BUDGETS[kind][1])) * n, "cargo": {}, "loaded_cap": 0.0,
		"spent": 0, "last_profit": 0, "basis": {},
		"final": String(route[4]) if route.size() > 4 else "", "stops": (route[5] as Array).duplicate() if route.size() > 5 else []}
	f.hails = String(route[0])                         # (Stage 2.85: the port she belongs to, and goes home to when there is nothing more for her where she is)
	_next_id += 1
	return f


## Stage 1.40: [warships ahead, warships astern] to sail with a new trading fleet (see ESCORT_*). Its own nation's
## war boats: the small escort from the fusta's place in LOCAL_SHIPS, the great one from the galley's -- or, on the
## ocean runs, an armed caravel and a carrack (no galley crosses the open sea).
func _escorts_for(kind: String, nation: String, types: Array) -> Array:
	var K: Dictionary = KINDS[kind]
	var mult := float(K.get("escort", 1.0))
	var tons := 0.0
	for t in types: tons += float(World.ships[t].tons)
	if mult <= 0.0 or (types.size() == 1 and tons < ESCORT_SMALL_TONS):
		return [[], []]
	var ocean: bool = K.get("long_haul", false) and kind != "venetian" and kind != "genoese"
	var small := local_type("caravelaRedonda" if ocean else "fusta", nation, true)
	var big := local_type("carraque" if ocean else "galley", nation, true)
	# (the dhow-sailing nations' "war" hulls are trading dhows: their merchants carried armed men, not warships)
	if small in NOT_ESCORTS: small = big
	if big in NOT_ESCORTS: big = small
	if big in NOT_ESCORTS:
		return [[], []]
	if tons >= ESCORT_BIG_TONS or types.size() >= 3:
		if _rng.randf() < ESCORT_LARGE_CHANCE * mult:
			return [[big], [big if _rng.randf() < 0.5 else small]] if _rng.randf() < ESCORT_REAR_CHANCE * mult else [[big], []]
		return [[], []]
	if _rng.randf() < ESCORT_MEDIUM_CHANCE * mult:
		return [[], [small]]
	return [[], []]


const NOT_ESCORTS := ["sambuk", "mtepe", "dhoni"]
## A warship sailing with merchantmen: fully manned with fighting men, carrying no goods.
func _new_escort(t: String) -> Dictionary:
	var sh := _new_ship(t)
	sh.escort = true
	sh.crew = roundf(float(World.ships[t].crew_max) * _rng.randf_range(0.8, 1.0))
	sh.mix = CrewTypes.make_mix(int(sh.crew), "patrol", _rng)
	return sh


## What a new merchant fleet is to be: {kind, n, from, reach, leg, cap, wallet} (the order for a Voyage). where: "" by the weights of the kinds, "quiet" in seas with few sails, "near" not far from the player.
func _fit_out(where := "") -> Dictionary:
	var kind := ""
	var from := ""
	if where != "":
		var q := _quiet_start(_focus() if where == "near" else Vector2.INF)
		if q.is_empty(): q = _quiet_start()
		if not q.is_empty():
			kind = q[0]
			from = q[1]
	if kind == "": kind = _pick_kind()
	var K: Dictionary = KINDS[kind]
	var n := _rng.randi_range(int(K.size[0]), int(K.size[1]))
	# Stage 1.38: the fleet's size first (its nominal hulls; the local ones are much the same), then a voyage
	# within its reach
	var types: Array = []
	var crews: Array = []
	var tons := 0.0
	var cap := 0.0
	for i in n:
		var t: String = K.ships[i % (K.ships as Array).size()]
		var st: Dictionary = World.ships[t]
		types.append(t)
		crews.append((float(st.crew_min) + float(st.crew_max)) * 0.5)
		tons += float(st.tons)
		cap += float(st.cargo)
	if from == "": from = _pick_origin(kind)
	return {"kind": kind, "n": n, "from": from, "reach": _reach(kind, tons), "leg": _leg_max(types, crews), "cap": cap * 0.8, "wallet": (float(BUDGETS[kind][0]) + float(BUDGETS[kind][1])) * 0.5 * n}


func _new_fleet(where := "") -> Dictionary:
	for attempt in 12:
		var w := _fit_out(where)
		if w.from == "": continue
		var route := Voyage.new(self, w).run()
		if route.is_empty(): continue
		return _make_fleet(w.kind, route, w.n)
	return {}


## Put a sailing fleet's ships in line astern behind a leader position, along the route behind it.
func _place_line(f: Dictionary, lead: Vector2, heading: float) -> void:
	var path: PackedVector2Array = f.path
	var back: Array = [lead]
	var k: int = f.seg - 1
	var cur := lead
	while k >= 0 and back.size() < 120:
		var to := path[k]
		var d := cur.distance_to(to)
		var steps := int(d / 4.0)
		for i in range(1, steps + 1):
			back.append(cur.lerp(to, float(i) / steps))
		cur = to
		k -= 1
	f.trail = back
	var ships: Array = f.ships
	(ships[0] as Dictionary).pos = lead
	(ships[0] as Dictionary).heading = heading
	for i in ships.size():
		var s: Dictionary = ships[i]
		s.state = "sail"
		var slot := _slot(f, i)
		s.pos = slot[0]
		s.heading = heading if i == 0 else float(slot[1])
		s.speed = 3.0


func _enter_port(f: Dictionary, instant := false) -> void:
	if f.get("role", "") == "pirate" or f.get("role", "") == "patrol":
		_patrol(f)
		return
	if f.has("smuggler") and Lairs.smuggler_there(f): return          # (Stage 2.39)
	if f.has("word"): Renown.deliver(f, f.to)
	arrivals += 1
	if not instant:
		_sell_cargo(f)
	if f.get("abstract", false): f.ships = (f.ships as Array).filter(func(s: Dictionary) -> bool: return not s.get("hired", false))          # (paid off)
	var p := World.port_by_id(f.to)
	f.state = "port"
	f.wait = _rng.randf_range(90.0, 260.0)
	f.scatter = 0.0
	# free berths in the roads, clear of the ships already lying there (Stage 1.69: by where they lie, not by how many
	# there are -- once a fleet in the middle of the row had left, the next to come in was given berths still taken)
	var spots := anchorage(p, (f.ships as Array).size(), 0, berths_taken(f.to, f))
	var out_dir := (Vector2(p.dock[0], p.dock[1]) - Vector2(p.town[0], p.town[1])).normalized()
	for i in (f.ships as Array).size():
		var s: Dictionary = f.ships[i]
		if s.state == "sinking": continue
		s.anchor = spots[i]
		s.anchor_heading = atan2(-out_dir.x, -out_dir.y)
		s.berth_t = 0.0
		s.bumps = 0
		if instant:
			s.pos = spots[i]
			s.heading = s.anchor_heading
			s.speed = 0.0
			s.state = "anchor"


func _depart(f: Dictionary) -> void:
	if f.has("smuggler"):
		Lairs.smuggler_sails(f)
		return
	var from: String = f.to
	var route: Array = Captains.route(f) if f.has("venture") else []          # (Stage 2.39: a captain of ours has his orders)
	if f.has("venture") and route.is_empty() and not Captains.at_large(f):
		f.wait = 30.0
		return
	if route.is_empty():
		# Stage 2.85: as it was worked out while she lay here; now, if it hasn't been
		var v: Voyage = f.get("plan")
		if v == null or v.what.from != from: v = _plan(f)
		route = v.run() if v != null else []
		if route.is_empty() and v != null and not v.what.has("to"): route = _homeward(f)
	f.erase("plan")
	if route.is_empty():
		f.wait = 60.0
		f.idle = int(f.get("idle", 0)) + 1
		if int(f.idle) >= 3 and f.get("abstract", false) and not f.has("venture"):          # (nothing to be done from here: paid off, and another sails instead)
			f.remove = true
			_respawn.append([2.0, "trade quiet"])
		return
	f.idle = 0
	f.final = String(route[4]) if route.size() > 4 else ""
	f.stops = (route[5] as Array).duplicate() if route.size() > 5 else []
	f.from = route[0]
	f.to = route[1]
	f.offshore = route.size() > 3 and bool(route[3])
	f.state = "sail"
	var lead: Dictionary = f.ships[0]
	# the route out starts from where the leader lies
	var path: PackedVector2Array = (route[2] as PackedVector2Array).duplicate()
	path[0] = lead.pos
	if path.size() >= 2:
		# fan out of the roads: each fleet by its own lane rather than all through one point
		var p0 := World.port_by_id(from)
		var out := (Vector2(p0.dock[0], p0.dock[1]) - Vector2(p0.town[0], p0.town[1])).normalized()
		var lane: Vector2 = path[1] + Vector2(-out.y, out.x) * float(int(f.id) % 5 - 2) * 45.0
		if World.height_at(lane.x, lane.y) < -3.0:
			path[1] = lane
	f.path = path
	_load_cargo(f)
	_hire(f)
	f.seg = 1
	f.trail = [lead.pos]
	f.blocked = 0.0
	f.stuck = 0.0
	f.progress_t = 0.0
	f.progress_d = INF
	# Stage 1.55: the way out of the roads is sailed, not assumed: where the first leg cuts across land (a river
	# bend, a fjord's turn) a proper sea route out takes its place
	_splice_leg(f)
	# weigh anchor one after another: each ship once the one ahead has made room
	for i in (f.ships as Array).size():
		var s: Dictionary = f.ships[i]
		if s.state == "anchor":
			s.launch = 0.0 if i == 0 else 4.0 * i


## Stage 2.85: what a fleet in port has to work out before she sails (Voyage): the next leg of the voyage she is on, or a new one; null if there is no trade of her kind from here and she is at home.
func _plan(f: Dictionary) -> Voyage:
	var from: String = f.to
	var final: String = f.get("final", "")
	var w := {}
	if final != "" and final != from:
		var stops: Array = f.get("stops", [])
		w = {"kind": f.kind, "from": from, "to": stops[0] if not stops.is_empty() else final, "final": final, "stops": stops.slice(1)}
	elif _kind_pairs_from(f.kind, from).is_empty():
		var home := _home_of(f)
		if home == "": return null
		w = {"kind": f.kind, "from": from, "to": home, "final": "", "stops": []}
	else:
		var rl := _fleet_range(f)
		w = {"kind": f.kind, "from": from, "reach": rl[0], "leg": rl[1], "cap": fleet_capacity(f) * 0.8, "wallet": float(f.get("wallet", 5000.0))}
	var v := Voyage.new(self, w)
	v.fleet = f
	return v


## Where a fleet goes that has no business of its own kind where she is: the port she hails from, or the nearest from which her kind trades.
func _home_of(f: Dictionary) -> String:
	var here := World.port_by_id(f.to)
	var home: String = f.get("hails", "")
	if home != "" and home != f.to and same_sea(here, World.port_by_id(home)): return home
	var at := Vector2(here.dock[0], here.dock[1])
	var best := ""
	var bd := INF
	for id: String in _origins.get(f.kind, {}):
		if id == f.to: continue
		var p := World.port_by_id(id)
		var d := Vector2(p.dock[0], p.dock[1]).distance_to(at)
		if d < bd and same_sea(here, p):
			bd = d
			best = id
	return best


func _homeward(f: Dictionary) -> Array:
	var home := _home_of(f)
	return [] if home == "" else Voyage.new(self, {"kind": f.kind, "from": f.to, "to": home, "final": "", "stops": []}).run()


const AHEAD := 30.0               # seconds before she sails that a fleet's next voyage is begun to be worked out
const A_FRAME := 1.2              # ms in a frame for that
var _plans: Array = []            # the voyages being worked out, first come first served

## A little more of them.
func _plan_on(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var most := A_FRAME * 1000.0 * maxf(1.0, delta * 60.0)
	while not _plans.is_empty():
		var v: RefCounted = _plans[0]
		if not v.done:
			var t := Time.get_ticks_usec()
			v.step()
			if v.done: pass
			elif _grid_task >= 0 and Time.get_ticks_usec() - t < 60 and delta < 0.1: return          # (another processor is at it)
		if v.done:
			_plans.pop_front()
			if v.fleet.is_empty(): _launch(v)
		if Time.get_ticks_usec() - t0 > most: return


## A fleet fitted out while the game goes on (to take the place of one lost, or paid off) lies in the roads of the port it will sail from.
func _launch(v: Voyage) -> void:
	if v.route.is_empty():
		_respawn.append([3.0, "trade"])
		return
	var p := World.port_by_id(v.what.from)
	if Vector2(p.dock[0], p.dock[1]).distance_to(_focus()) < Settings.view("ships") + 300.0:          # (not before the player's eyes)
		_respawn.append([10.0, "trade quiet"])
		return
	var nf := _make_fleet(v.what.kind, v.route, v.what.n)
	fleets.append(nf)
	nf.to = nf.from
	nf.final = ""
	nf.stops = []
	_enter_port(nf, true)
	_land_watch(nf, true)


var _prof_ms := 0.0
var _prof_n := 0
func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	if not OS.has_environment("TW_PROFILE"):
		_step(delta)
		return
	var t0 := Time.get_ticks_usec()
	_step(delta)
	_prof_ms += (Time.get_ticks_usec() - t0) / 1000.0
	_prof_n += 1
	if _prof_n == 300:
		print("PROFILE merchants %.2f ms/frame over 300 frames (%d fleets)" % [_prof_ms / 300.0, fleets.size()])
		_prof_ms = 0.0
		_prof_n = 0


const LOOK := 0.1
var _look_t := 0.0
var _look_n := -1
var _look_at := Vector2.INF
var _awake: Array = []            # those not held abstract
var _due: Array = []              # those to be moved on in this step
var _traders: Array = []          # by what they are, as at the last look
var _corsairs: Array = []
var _guards: Array = []


## How much time a fleet that is sailed in earnest has coming to it in this step: far off (Stage 1.22) a few times a second what has gathered since, near the player every frame.
func _pace(f: Dictionary, focus: Vector2, delta: float) -> void:
	if lead_pos(f).distance_squared_to(focus) > LOD_DIST * LOD_DIST:
		f.lod_acc = float(f.get("lod_acc", _rng.randf() * LOD_STEP)) + delta
		if float(f.lod_acc) < LOD_STEP:
			f.dt = 0.0
			return
		f.dt = minf(float(f.lod_acc), 1.0)
	else: f.dt = delta
	f.lod_acc = 0.0


func _look_over(focus: Vector2) -> void:
	_look_n = fleets.size()
	_look_at = focus
	_awake = []
	_due = []
	_traders = []
	_corsairs = []
	_guards = []
	var wake := Settings.view("ships") + ABSTRACT_MARGIN
	for f: Dictionary in fleets:
		match f.role:
			"trade": _traders.append(f)
			"pirate": _corsairs.append(f)
			"patrol": _guards.append(f)
		var was: bool = f.get("abstract", false)
		var lim := wake if was else wake + ABSTRACT_HYST
		var held := abstract_far and lead_pos(f).distance_squared_to(focus) > lim * lim and _can_abstract(f)
		if held != was:
			if held: _to_abstract(f)
			else: _to_full(f)
		if not held:
			_pace(f, focus, _step_d)
			_awake.append(f)
			_due.append(f)
			continue
		f.lod_acc = float(f.get("lod_acc", _rng.randf() * ABSTRACT_STEP)) + _look_t
		if float(f.lod_acc) < float(f.get("lod_at", ABSTRACT_STEP)):
			f.dt = 0.0
			continue
		f.dt = minf(float(f.lod_acc), 3.0)
		f.lod_at = ABSTRACT_STEP * _rng.randf_range(0.75, 1.25)          # (so that they don't fall into step: they had all been seen to in one frame of the sixty)
		f.lod_acc = 0.0
		_due.append(f)
	for k in 2:
		_count_round(World.ports[_round_i % World.ports.size()].id)
		_round_i += 1


var _step_d := 0.0
func _step(delta: float) -> void:
	_step_d = delta
	_even_t -= delta
	if _even_t <= 0.0:
		_even_t = 45.0
		_even_out()
	_clock += delta
	_refresh_prices(delta)
	# Stage 1.31: the flagship's wake, for the player's own ships to follow in line astern
	if player and is_instance_valid(player) and not player.docked:
		var pp := Vector2(player.position.x, player.position.z)
		if player_trail.is_empty() or (player_trail[0] as Vector2).distance_to(pp) > 4.0:
			player_trail.push_front(pp)
			if player_trail.size() > 200:
				player_trail.resize(200)
	# Stage 1.22: fleets far from the player (beyond anything drawn) are stepped a few times a second with the
	# time gathered since, not every frame — the sea is big now and most of it is out of sight
	# Stage 2.85: who is where is looked at ten times a second, not in every frame; in between only those near enough to be sailed in earnest are seen to
	var focus := _focus()
	_look_t += delta
	var look := _look_t >= LOOK or fleets.size() != _look_n or focus.distance_squared_to(_look_at) > 90000.0
	if look:
		_look_over(focus)
		_look_t = 0.0
	else:
		_due = _awake
		for f: Dictionary in _awake: _pace(f, focus, delta)
	for f: Dictionary in _due:
		var fdt: float = f.get("dt", delta)
		if fdt <= 0.0:
			continue
		if f.state == "port" and f.role != "escort":
			f.wait -= fdt
			if f.role == "trade" and float(f.wait) < AHEAD and not f.has("plan") and not f.has("venture") and not f.has("smuggler"):
				f.plan = _plan(f)
				if f.plan != null: _plans.append(f.plan)
			var all_anchored := true
			for s in f.ships:
				if s.state == "sail": all_anchored = false
			if f.wait <= 0.0 and all_anchored and (f.get("plan") == null or f.plan.done or float(f.wait) < -20.0):
				_depart(f)
		f.scatter = maxf(0.0, float(f.scatter) - fdt)
		f.engaged = maxf(0.0, float(f.get("engaged", 0.0)) - fdt)
		_hand_over_lead(f)
		if f.role == "pirate":
			_pirate_think(f, fdt)
		elif f.role == "patrol":
			_patrol_think(f, fdt)
		# Stage 1.45: a corsair or patrol hunting or fighting marks its quarry as engaged, so neither side breaks off
		# to regroup (see _adrift)
		if (f.role == "pirate" or f.role == "patrol") and (f.mode == "hunt" or f.mode == "fight" or f.mode == "flee"):
			f.engaged = ENGAGED_HOLD
			if f.target is String:
				player_engaged = ENGAGED_HOLD
			elif f.target != null:
				var tf := fleet_by_id(int(f.target))
				if not tf.is_empty():
					tf.engaged = ENGAGED_HOLD
		if f.get("abstract", false):
			_abstract_step(f, fdt)
	_plan_on(delta)
	player_engaged = maxf(0.0, player_engaged - delta)
	_tick_backup(delta)
	_land_t -= delta
	if _land_t <= 0.0:
		_land_t = LAND_CHECK
		for f in fleets:
			_land_watch(f, false)
	if look:
		for f in fleets.duplicate():
			if f.get("remove", false):
				fleets.erase(f)
				_awake.erase(f)
	# neighbours: ships bucketed on a coarse grid, so each only looks at the ones near it
	var buckets := {}
	var all: Array = []
	for f in _awake:
		if f.get("abstract", false):
			continue
		for i in (f.ships as Array).size():
			var s: Dictionary = f.ships[i]
			var key := Vector2i(int(floor(s.pos.x / 150.0)), int(floor(s.pos.y / 150.0)))
			if not buckets.has(key): buckets[key] = []
			buckets[key].append([f, i])
			all.append([f, i])
	for e in all:
		var edt: float = e[0].get("dt", delta)
		if edt > 0.0:
			_drive(e[0], e[1], edt, buckets)
	_collide(all, buckets, delta)
	# fleets that lost every ship are replaced after a while
	for f: Dictionary in (fleets.duplicate() if look else []):
		var alive := 0
		for s in f.ships:
			if s.state != "sinking" or float(s.sink) < 1.0: alive += 1
		if alive == 0:
			fleets.erase(f)
			if f.has("smuggler") or f.has("venture"): pass
			elif f.role == "pirate":
				_respawn.append([_rng.randf_range(150.0, 360.0), "pirate"])
			elif f.role == "escort":
				pass                      # the player's own ships: lost is lost
			elif f.role == "patrol":
				if not f.get("reinforce", false):
					_respawn.append([_rng.randf_range(240.0, 420.0), "patrol:" + String(f.from)])
			else:
				_respawn.append([_rng.randf_range(90.0, 240.0), "trade"])
	for k in range(_respawn.size() - 1, -1, -1):
		_respawn[k][0] = float(_respawn[k][0]) - delta
		if float(_respawn[k][0]) <= 0.0:
			var role: String = _respawn[k][1]
			_respawn.remove_at(k)
			if role == "pirate":
				var pf := _new_pirate_fleet("", true)
				if not pf.is_empty():
					fleets.append(pf)
				continue
			if role.begins_with("patrol:"):
				var pt := _new_patrol(role.substr(7))
				if not pt.is_empty():
					fleets.append(pt)
				continue
			var v := Voyage.new(self, _fit_out(role.trim_prefix("trade").strip_edges()))
			_plans.append(v)
	for key in _contact.keys():
		_contact[key] -= delta
		if _contact[key] <= 0.0: _contact.erase(key)


## Stage 1.54: may this fleet be held abstract? Not the player's own ships, nor anything in a chase or a fight,
## nor a fleet with a ship sinking or lashed alongside another.
func _can_abstract(f: Dictionary) -> bool:
	if f.role == "escort" or float(f.get("engaged", 0.0)) > 0.0:
		return false
	if (f.role == "pirate" or f.role == "patrol") and (f.mode == "hunt" or f.mode == "fight" or f.mode == "flee"):
		return false
	# working out of the roads (a narrow inlet, round a headland) wants the full simulation's steering
	if f.state == "sail" and f.role == "trade" and (f.path as PackedVector2Array).size() > 0 and lead_pos(f).distance_to(f.path[0]) < ABSTRACT_CLEAR:
		return false
	for s in f.ships:
		if s.state == "sinking" or s.get("held", false):
			return false
	return true


func _to_abstract(f: Dictionary) -> void:
	f.abstract = true
	f.lod_acc = _rng.randf() * ABSTRACT_STEP          # (Stage 2.85: not all of them in the same frame)
	abstract_log.held += 1
	if f.state == "port":
		_snap_anchors(f)


## Back to the full simulation: the ships keep their places and courses, with a fresh look-out.
func _to_full(f: Dictionary) -> void:
	f.abstract = false
	f.erase("beat")
	f.lod_acc = 0.0
	abstract_log.woken += 1
	f.blocked = 0.0
	f.stuck = 0.0
	f.abs_seg = -1
	f.abs_leg_end = -1
	# a hull that came to rest on the shore (the track behind a flagship cutting a point) is put back afloat: the
	# flagship in the nearest open water, the rest on station behind her
	var lead: Dictionary = f.ships[0]
	if f.state == "sail" and World.height_at(lead.pos.x, lead.pos.y) > -1.4:
		lead.pos = _cell_pos(_nearest_open(_cell_of(lead.pos)).x, _nearest_open(_cell_of(lead.pos)).y)
		f.trail = [lead.pos]
		abstract_log.refloated = int(abstract_log.get("refloated", 0)) + 1
	for i in range(1, (f.ships as Array).size()):
		var s: Dictionary = f.ships[i]
		if f.state == "sail" and s.state == "sail" and World.height_at(s.pos.x, s.pos.y) > -1.4:
			var slot := _slot(f, i)
			s.pos = slot[0] if World.height_at(slot[0].x, slot[0].y) < -1.4 else lead.pos - Vector2(-sin(lead.heading), -cos(lead.heading)) * (float(lead.L) + 16.0) * i
			s.heading = lead.heading
			abstract_log.refloated = int(abstract_log.get("refloated", 0)) + 1
	for s in f.ships:
		s.avoid_t = 0.0
		s.steer = s.heading
		s.throttle = 1.0
		s.blocker = ""
		s.clear_ahead = INF
		s.stall = 0.0


func _snap_anchors(f: Dictionary) -> void:
	for s in f.ships:
		if s.state == "sinking" or not s.has("anchor"): continue
		s.pos = s.anchor
		s.heading = s.get("anchor_heading", s.heading)
		s.speed = 0.0
		s.state = "anchor"


## One step of an abstract fleet: the flagship runs along her route at her own pace (the wind on her course, her
## hull and crew, as in _drive), the rest take station behind her on her track; in port they lie at anchor.
func _abstract_step(f: Dictionary, dt: float) -> void:
	if f.state == "port":
		_snap_anchors(f)
		return
	if float(f.get("linger", 0.0)) > 0.0 or f.has("beat"): return
	if f.role == "patrol" and not f.has("venture") and not f.has("word"):
		return                        # a patrol far off keeps its station (no fresh legs to plan round the roads)
	var ships: Array = f.ships
	var lead: Dictionary = ships[0]
	for s in ships:
		if s.state == "anchor": s.state = "sail"
	var fighter: bool = f.role == "pirate" or f.role == "patrol"
	var start: Vector2 = lead.pos
	var pos := start
	var v := _vmax(lead, World.wind_at(pos.x, pos.y), float(lead.heading)) * 0.92
	var go := v * dt
	var path: PackedVector2Array = f.path
	var sig := [path.size(), path[0] if path.size() > 0 else Vector2.ZERO, path[-1] if path.size() > 0 else Vector2.ZERO]
	if f.get("abs_sig", []) != sig:              # a fresh route (a departure, a patrol's next leg): look at it all
		f.abs_seg = -1
		f.abs_leg_end = -1
	while go > 0.0:
		# a leg the full simulation would steer along (out of the roads past a headland, say) is sailed here as a
		# straight line: where that line crosses land, a short sea route takes its place
		if f.seg < path.size() and int(f.get("abs_seg", -1)) != int(f.seg):
			f.abs_seg = f.seg
			if int(f.seg) > int(f.get("abs_leg_end", -1)) and pos.distance_to(path[f.seg]) > 20.0 and not _clear_line(pos, path[f.seg]):
				var leg := _leg(pos, path[f.seg], 0.0)
				if leg.size() < 2:
					abstract_log.leg_fail = int(abstract_log.get("leg_fail", 0)) + 1
					if OS.has_environment("TW_DIAG"): print("LEGFAIL %s %s seg %d/%d from %s to %s open %s %s" % [f.kind, f.from, f.seg, path.size(), pos, path[f.seg], _nearest_open(_cell_of(pos)), _nearest_open(_cell_of(path[f.seg]))])
				else:
					abstract_log.legs = int(abstract_log.get("legs", 0)) + 1
				if leg.size() >= 2:
					f.abs_leg_end = leg.size() - 1       # (the points of the new leg are not looked at again)
					for k in range(f.seg + 1, path.size()):
						leg.append(path[k])
					path = leg
					f.path = leg
					f.seg = 1
					f.abs_seg = 1
		if f.seg >= path.size():
			lead.pos = pos
			if fighter:
				_patrol(f)
			else:
				abstract_log.arrived += 1
				_enter_port(f)
				_snap_anchors(f)
			return
		var goal := path[f.seg]
		if not fighter and f.seg == path.size() - 1 and pos.distance_to(goal) < ENTER_PORT:
			lead.pos = pos
			abstract_log.arrived += 1
			_enter_port(f)
			_snap_anchors(f)
			return
		var d := pos.distance_to(goal)
		if d <= go:
			pos = goal
			go -= d
			f.seg += 1
		else:
			pos = pos.move_toward(goal, go)
			go = 0.0
		# never left standing on land (where the routing grid has no water off a port in a narrow inlet): carried on
		# along the route to the water beyond, at most a couple of kilometres
		if go <= 0.0 and World.height_at(pos.x, pos.y) > -1.0 and float(f.get("abs_skip", 0.0)) < 2000.0:
			go = 40.0
			f.abs_skip = float(f.get("abs_skip", 0.0)) + 40.0
		elif go <= 0.0:
			f.abs_skip = 0.0
	f.abs_sig = [path.size(), path[0] if path.size() > 0 else Vector2.ZERO, path[-1] if path.size() > 0 else Vector2.ZERO]
	if pos.distance_to(start) > 0.5:
		lead.heading = _heading_to(start, pos)
	lead.pos = pos
	lead.speed = v
	var trail: Array = f.trail
	if World.height_at(pos.x, pos.y) < -1.0 or trail.is_empty():
		trail.push_front(pos)
	if trail.size() > 120:
		trail.resize(120)
	for i in range(1, ships.size()):
		var s: Dictionary = ships[i]
		var slot := _slot(f, i)
		s.pos = slot[0]
		s.heading = slot[1]
		s.speed = v


## Where a follower should be: on the leader's track, its share of hull lengths astern (or loosely abeam when
## the fleet has scattered). Returns [position, heading].
func _slot(f: Dictionary, i: int) -> Array:
	var ships: Array = f.ships
	var lead: Dictionary = ships[0]
	if i == 0:
		return [lead.pos, lead.heading]
	var spacing := 0.0
	for k in range(1, i + 1):
		spacing += float(ships[k - 1].L) * 0.5 + float(ships[k].L) * 0.5 + 16.0
	if float(f.scatter) > 0.0:
		var fwd := Vector2(-sin(lead.heading), -cos(lead.heading))
		var side := Vector2(-fwd.y, fwd.x) * (1.0 if i % 2 == 1 else -1.0)
		return [(lead.pos as Vector2) - fwd * spacing * 0.7 + side * (30.0 + 12.0 * i), lead.heading]
	var trail: Array = f.trail
	# keep station a set gap behind the ship ahead (not a fixed distance behind the leader), so a ship that has
	# dropped back never has the one astern of it running up on it
	var prev: Dictionary = ships[i - 1]
	var gap := float(prev.L) * 0.5 + float(ships[i].L) * 0.5 + 16.0
	var start := 0
	var best := INF
	for k in trail.size():
		var dd := (trail[k] as Vector2).distance_squared_to(prev.pos)
		if dd < best:
			best = dd
			start = k
	var left := gap
	if i > 1 or best > 25.0:
		left += 0.0
	for k in range(start + 1, trail.size()):
		var a: Vector2 = trail[k - 1]
		var b: Vector2 = trail[k]
		var seg := a.distance_to(b)
		if seg < 0.01: continue
		if left <= seg:
			return [a.lerp(b, left / seg), _heading_to(b, a)]
		left -= seg
	spacing = gap
	var end: Vector2 = trail[-1] if not trail.is_empty() else prev.pos
	if trail.is_empty() or start >= trail.size() - 1:
		end = prev.pos
		left = gap
	var dir := Vector2(sin(prev.heading), cos(prev.heading))
	if trail.size() >= 2 and (trail[-2] as Vector2).distance_to(end) > 0.5:
		dir = (end - (trail[-2] as Vector2)).normalized()
	var p := end + dir * left
	# Stage 1.60: past the end of a short track (a fleet just out of the roads) the line astern was carried on
	# straight back -- over the town and inland, where an abstract fleet's ships were put. Back off toward the
	# track's end until the station is afloat.
	for k in 8:
		if World.height_at(p.x, p.y) < LAND_H - 1.0: break
		p = p.lerp(end, 0.5)
	return [p, _heading_to(p, end)]


func _vmax(s: Dictionary, w: Vector2, heading: float) -> float:
	var st: Dictionary = World.ships[s.type]
	var rel := angle_difference(w.x, heading)
	var eff := maxf(0.32, Ship.sail_efficiency(st.rig, rel))
	var hurt := clampf(float(s.hp) / float(s.max_hp), 0.5, 1.0)
	return float(st.speed) * float(s.get("quick", 1.0)) * float(s.get("handled", 1.0)) * eff * w.y * 0.82 * hurt * float(s.get("rig", 1.0)) * float(s.get("laden", 1.0)) * float(manning(s).speed)


## How well an NPC ship is manned (Ship.crew_effect of her crew over her full complement).
func manning(s: Dictionary) -> Dictionary:
	if s.has("_eff"):
		return s._eff                 # cached: crews don't change at sea (yet); clear _eff when they do
	var st: Dictionary = World.ships[s.type]
	if s.has("mix"):
		s._eff = CrewTypes.effect(s.mix, float(st.crew_max))
		return s._eff
	return Ship.crew_effect(float(s.get("crew", st.crew_max)) / maxf(1.0, float(st.crew_max)))


func _drive(f: Dictionary, i: int, delta: float, buckets: Dictionary) -> void:
	var s: Dictionary = f.ships[i]
	if s.get("held", false) and s.state != "sinking":
		s.speed = move_toward(float(s.speed), 0.0, delta * 3.0)      # lashed alongside in a boarding
		return
	if s.state == "sinking":
		if not s.has("floats"): s.floats = Wrecks.floats(s.pos)
		var was := float(s.sink)
		s.sink = minf(1.0, was + delta / 32.0)
		if was < 1.0 and float(s.sink) >= 1.0: ship_settled.emit(s)
		s.speed = move_toward(float(s.speed), 0.0, delta * 2.0)
		s.pos = (s.pos as Vector2) + Vector2(-sin(s.heading), -cos(s.heading)) * float(s.speed) * delta
		return
	if s.state == "anchor":
		s.speed = 0.0
		if f.state == "sail":
			s.launch = float(s.launch) - delta
			var ahead_clear := true
			if i > 0:
				var prev: Dictionary = f.ships[i - 1]
				ahead_clear = prev.state != "anchor" and (prev.pos as Vector2).distance_to(s.pos) > float(prev.L) + 25.0
			if float(s.launch) <= 0.0 and ahead_clear:
				s.state = "sail"
		return
	var pos: Vector2 = s.pos
	var w := World.wind_at(pos.x, pos.y)
	var goal := pos
	var want_speed := 0.0
	var face := NAN
	var fighter: bool = f.role == "pirate" or f.role == "patrol"
	var pirate_chase: bool = fighter and (f.mode == "hunt" or f.mode == "fight" or f.mode == "flee") and (i == 0 or f.mode == "fight")
	if pirate_chase:
		var pg := _pirate_goal(f, i, s, w)
		goal = pg[0]
		want_speed = pg[1]
		face = pg[2]
	elif f.role == "escort" and f.state == "sail":
		var eg := _escort_goal(f, i, s, w, delta)
		if eg.is_empty():
			return
		goal = eg[0]
		want_speed = eg[1]
	elif f.state == "sail":
		if i == 0:
			var path: PackedVector2Array = f.path
			if fighter and (f.seg >= path.size() or (f.seg == path.size() - 1 and pos.distance_to(path[f.seg]) < 60.0)):
				_patrol(f)
				return
			if f.seg >= path.size():
				_enter_port(f)
				return
			goal = path[f.seg]
			if not fighter and f.seg == path.size() - 1 and pos.distance_to(goal) < ENTER_PORT:
				_enter_port(f)
				return
			if pos.distance_to(goal) < ARRIVE:
				f.seg += 1
				f.progress_d = INF
				f.progress_t = 0.0
				if f.seg >= path.size():
					_enter_port(f)
					return
				goal = path[f.seg]
			# Stage 1.45: the flagship sets the pace (her consorts may match it, see FOLLOW_BOOST), easing off while a
			# straggler closes up (f.wait_for, from _regroup)
			want_speed = _vmax(s, w, float(s.heading)) * 0.92 * _wait_for(f) * float(f.get("hurry", 1.0))
			if float(f.get("linger", 0.0)) > 0.0: want_speed = 0.0
			if f.seg == path.size() - 1 and pos.distance_to(goal) < ENTER_PORT + 150.0:
				want_speed *= 0.6
		else:
			var slot := _slot(f, i)
			goal = slot[0]
			var lead: Dictionary = f.ships[0]
			var to_goal := goal - pos
			var fwd0 := Vector2(-sin(s.heading), -cos(s.heading))
			var d := to_goal.length()
			# catch up when astern of station, ease off when ahead of it. Stage 1.45: any ship in a fleet may make her
			# flagship's pace and a little more to close up, even where her own hull or crew would be slower
			var vmax := maxf(_vmax(s, w, float(s.heading)), absf(float(lead.speed)) * FOLLOW_BOOST + 1.0)
			want_speed = clampf(float(lead.speed) + (d - 6.0) * 0.08 * signf(to_goal.dot(fwd0) + 0.1), 0.0, vmax)
			if _adrift(f, s, goal, float(slot[1]), d, float(lead.speed), delta):
				return
			if d < 4.0:
				want_speed = float(lead.speed)
				goal = pos + Vector2(-sin(slot[1]), -cos(slot[1])) * 30.0
	else:
		# making for its anchor berth in the roads
		goal = s.anchor
		var d2 := pos.distance_to(goal)
		want_speed = minf(_vmax(s, w, float(s.heading)), d2 * 0.08 + 0.3)
		s.berth_t = float(s.get("berth_t", 0.0)) + delta
		if d2 >= 8.0 and (float(s.berth_t) > BERTH_GIVE_UP or int(s.get("bumps", 0)) >= BERTH_BUMPS):
			# Stage 1.69: short of the berth too long, or fouling the ships lying there: anchor here, out of formation,
			# if it is clear water near the pier head; else a fresh berth, free of everyone (and try again)
			var p := World.port_by_id(f.to)
			var dock := Vector2(p.dock[0], p.dock[1]) if not p.is_empty() else pos
			if pos.distance_to(dock) < BERTH_RADIUS and _can_anchor_at(s, pos):
				s.anchor = pos
				s.anchor_heading = s.heading
				d2 = 0.0
			else:
				var out_dir := (dock - Vector2(p.town[0], p.town[1])).normalized() if not p.is_empty() else Vector2.UP
				s.anchor = _open_spot(dock, out_dir, berths_taken(String(f.to)))
				s.berth_t = 0.0
				s.bumps = 0
				goal = s.anchor
		if d2 < 8.0:
			s.state = "anchor"
			s.speed = 0.0
			s.heading = s.get("anchor_heading", s.heading)
			return
	if i > 0 or f.state == "port" or pirate_chase or f.role == "escort":
		goal = _nav(s, goal, delta)
	var want_heading := _heading_to(pos, goal) if pos.distance_to(goal) > 0.5 else float(s.heading)
	if not is_nan(face):
		want_heading = face
	# look ahead for shoals and shipping; bear away to whichever side is clear, or heave to
	s.avoid_t = float(s.avoid_t) - delta
	if s.avoid_t <= 0.0:
		s.avoid_t = 0.25
		var res := _choose_course(f, i, s, want_heading, maxf(float(s.speed), want_speed), buckets, pos.distance_to(goal) + 15.0)
		s.steer = res[0]
		s.throttle = res[1]
		s.blocker = res[2]
		# room to stop: on the new course, and on the one she is still swinging off
		var near := _others_near(f, i, s, buckets)
		s.clear_ahead = INF
		for hh in [float(res[0]), float(s.heading)]:
			var ahead := _probe(s, hh, maxf(float(s.speed), 3.0), near, 0.0)
			if String(ahead[1]) != "land" and String(ahead[1]) != "":
				s.clear_ahead = minf(float(s.clear_ahead), float(ahead[0]))
	var chosen: float = s.steer
	want_speed *= float(s.throttle)
	# never faster than she can stop in the clear water ahead of her
	var room := float(s.get("clear_ahead", INF))
	# a hard turn is made with the sails eased, not at full speed
	var swing := absf(angle_difference(float(s.heading), chosen))
	if swing > 0.6:
		want_speed *= clampf(1.3 - swing * 0.55, 0.3, 1.0)
	if s.blocker == "nudging":
		want_speed = minf(want_speed, 0.6)
		room = INF
	if room < INF:
		want_speed = minf(want_speed, maxf(0.6, (room - float(s.L) * 0.5 - 6.0) * 0.35))
	# leader held up: by the player for a while, or by anything for longer -> sail round it
	if i == 0 and f.state == "sail" and not pirate_chase:
		var held: bool = float(s.throttle) < 0.75 and (s.blocker == "player" or String(s.blocker).begins_with("npc"))
		f.blocked = (float(f.blocked) + delta) if held else maxf(0.0, float(f.blocked) - delta * 0.5)
		var limit := 6.0 if s.blocker == "player" else 14.0
		if float(f.blocked) > limit and float(f.get("detour_cd", 0.0)) <= 0.0:
			var parts := String(s.blocker).split(":")
			var why := "player" if parts[0] == "player" else ("own fleet" if parts.size() > 1 and int(parts[1]) == int(f.id) else "other " + (parts[3] if parts.size() > 3 else "?"))
			detour_log[why] = detour_log.get(why, 0) + 1
		f.detour_cd = maxf(0.0, float(f.get("detour_cd", 0.0)) - delta)
		if float(f.blocked) > limit and float(f.detour_cd) <= 0.0:
			_detour(f, s)
			f.detour_cd = 30.0
		f.stuck = (float(f.stuck) + delta) if float(s.speed) < 0.4 else 0.0
		if float(f.stuck) > 25.0:
			_reroute(f)
		# Stage 1.55: sailing but getting no nearer her mark (round and round in a narrow river, beating off the same
		# shore): after a minute, a fresh sea route to it from where she is
		var dg := pos.distance_to(goal)
		if dg < float(f.get("progress_d", INF)) - 30.0:
			f.progress_d = dg
			f.progress_t = 0.0
		else:
			f.progress_t = float(f.get("progress_t", 0.0)) + delta
			if float(f.progress_t) > 60.0:
				f.progress_t = 0.0
				f.progress_d = INF
				nav_log.replans = int(nav_log.get("replans", 0)) + 1
				_splice_leg(f, true)
	# how long she has been held dead in the water by other shipping
	var held_up: bool = float(s.speed) < 0.5 and float(s.throttle) < 0.5 and String(s.blocker) != ""
	if held_up:
		s.stall = float(s.get("stall", 0.0)) + delta
	elif float(s.speed) > 1.0 or String(s.blocker) == "":
		s.stall = maxf(0.0, float(s.get("stall", 0.0)) - delta * 2.0)
	var turn_rate := 0.26 / (1.0 + float(s.tons) / 300.0)
	if float(s.throttle) < 1.0:
		turn_rate *= 1.6
	s.heading = rotate_toward(float(s.heading), chosen, turn_rate * delta)
	var acc := ((0.4 if f.role == "escort" else 0.15) if want_speed > float(s.speed) else 0.45)
	# hull close ahead: back the sails and drop anchor-way hard
	if room < float(s.L) * 0.5 + 25.0 and want_speed < float(s.speed):
		acc = 1.4
	s.speed = lerpf(float(s.speed), want_speed, 1.0 - exp(-acc * delta))
	var fwd := Vector2(-sin(s.heading), -cos(s.heading))
	var nxt := pos + fwd * float(s.speed) * delta
	var bow := nxt + fwd * float(s.L) * 0.5
	if World.height_at(bow.x, bow.y) > -1.4 or World.is_blocked(bow.x, bow.y) and World.height_at(bow.x, bow.y) > -10.0:
		s.speed = float(s.speed) * 0.6
		return
	s.pos = nxt
	if i == 0:
		var trail: Array = f.trail
		if trail.is_empty() or (trail[0] as Vector2).distance_to(nxt) > 4.0:
			trail.push_front(nxt)
			if trail.size() > 120:
				trail.resize(120)


## A ship whose goal lies behind land (a straggler far from its fleet, or one making for its berth round a
## headland) follows its own sea route there; otherwise it heads straight for the goal.
func _nav(s: Dictionary, goal: Vector2, delta: float) -> Vector2:
	var pos: Vector2 = s.pos
	s.nav_t = float(s.get("nav_t", 0.0)) - delta
	var path: PackedVector2Array = s.get("nav", PackedVector2Array())
	if pos.distance_to(goal) < 140.0 or (float(s.nav_t) <= 0.0 and _clear_line(pos, goal)):
		s.nav = PackedVector2Array()
		s.nav_t = 3.0
		return goal
	var goal_moved: bool = path.is_empty() or (path[path.size() - 1] as Vector2).distance_to(goal) > 200.0
	if float(s.nav_t) <= 0.0 and goal_moved:
		s.nav_t = 15.0
		var c_from := _cell_of(pos)
		var c_to := _cell_of(goal)
		var cells: Array = []
		if absi(c_from.x - c_to.x) < _gw / 2:        # (Stage 1.51: not across the seam, where the grid does not run on)
			cells = _astar(_nearest_open(c_from), _nearest_open(c_to))
		path = PackedVector2Array([pos])
		for c in cells: path.append(_cell_pos(c.x, c.y))
		path.append(goal)
		path = _smooth(_unwrap_path(path, pos))
		s.nav = path
	while path.size() > 1 and pos.distance_to(path[1]) < ARRIVE:
		path.remove_at(0)
		s.nav = path
	return path[1] if path.size() > 1 else goal


## Probe a course: is the water ahead clear of shoals and of other hulls (where they will be)? Returns the
## distance to the first obstruction (INF when clear) and what it is.
func _probe(s: Dictionary, heading: float, speed: float, others: Array, land_reach := INF) -> Array:
	var fwd := Vector2(-sin(heading), -cos(heading))
	var L: float = s.L
	var pos: Vector2 = s.pos
	var horizon := L * 0.6 + maxf(speed, 2.0) * 7.0 + 25.0
	var steps := 6
	for k in range(1, steps + 1):
		var d := horizon * float(k) / steps
		var t := d / maxf(speed, 1.0)
		var p := pos + fwd * d
		var bow := p + fwd * L * 0.5
		if d <= land_reach and (World.height_at(bow.x, bow.y) > -1.8 or World.height_at(p.x, p.y) > -1.8):
			return [d, "land"]
		for o in others:
			var op: Vector2 = o[0] + o[1] * minf(t, 8.0)
			var reach := (float(s.B) + float(o[2])) * 0.5 + MARGIN + float(o[3]) * 0.35
			if _capsule_point_dist(op, o[4], float(o[3]), p, fwd, L) < reach or _capsule_point_dist(op, o[4], float(o[3]), bow, fwd, L) < reach:
				return [d, o[5]]
	return [INF, ""]


func _choose_course(f: Dictionary, i: int, s: Dictionary, want: float, speed: float, buckets: Dictionary, land_reach: float) -> Array:
	var others := _others_near(f, i, s, buckets)
	# Gridlock breaker: a ship held dead in the water by other shipping for a long while edges on at a crawl,
	# slightly to starboard of her course. At that speed a touch is a harmless brush, and the hulls ease past.
	if float(s.get("stall", 0.0)) > 12.0 + float(s.uid % 7):
		s.stall = 0.0
		s.nudge = 10.0
	if float(s.get("nudge", 0.0)) > 0.0:
		s.nudge = float(s.nudge) - 0.25
		var h := wrapf(want - 0.35, -PI, PI)
		if _probe(s, h, 1.0, [], land_reach)[0] == INF:
			return [h, 1.0, "nudging"]
	# close quarters: a ship within a hull's length that is still closing. The give-way ship (the other is on
	# her starboard side, or dead ahead) stops and turns away; the stand-on ship holds her course, easing off.
	var me: Vector2 = s.pos
	var myv := Vector2(-sin(s.heading), -cos(s.heading)) * float(s.speed)
	for o in others:
		var gap := me.distance_to(o[0]) - (float(s.L) + float(o[3])) * 0.5
		if gap < 12.0:
			var rel: Vector2 = (o[1] as Vector2) - myv
			var closing_in: bool = rel.dot(me - (o[0] as Vector2)) < 0.0 or (rel.length() < 0.3 and gap < 4.0)
			if not closing_in: continue
			var bearing := angle_difference(float(s.heading), _heading_to(me, o[0]))
			var give_way := bearing < 0.25
			if give_way or gap < 3.0:
				var away := _heading_to(o[0], me)
				return [wrapf(away - 0.8, -PI, PI), 0.0 if gap < 3.0 else 0.25, o[5]]
			return [float(s.heading), 0.6, o[5]]
	var first := _probe(s, want, speed, others, land_reach)
	if first[0] == INF:
		s.hove = 0.0
		return [want, 1.0, ""]
	# bear away: starboard first (a pass port to port), then larboard, wider and wider
	for off: float in [0.3, -0.3, 0.6, -0.6, 0.95, -0.95, 1.35, -1.35, 1.8, -1.8]:
		var h := wrapf(want - off, -PI, PI)
		var r := _probe(s, h, speed, others, land_reach)
		if r[0] == INF:
			return [h, 0.75, first[1]]
	# nowhere clear: heave to until there is — but after a while, creep along whichever course is most open
	var near := float(first[0]) < float(s.L) * 0.6 + 30.0
	s.hove = float(s.get("hove", 0.0)) + 0.25
	if float(s.hove) > 6.0:
		var best_h := float(s.heading)
		var best_d := -1.0
		for k in 12:
			var h2 := float(k) / 12.0 * TAU - PI
			var r2 := _probe(s, h2, 1.5, others, land_reach)
			if float(r2[0]) > best_d:
				best_d = float(r2[0])
				best_h = h2
		if best_d > float(s.L) * 0.5 + 4.0:
			return [best_h, 0.3, first[1]]
	return [float(s.heading), 0.0 if near else 0.35, first[1]]


## Hulls near this ship as [position, velocity, beam, length, heading direction, tag].
func _others_near(f: Dictionary, i: int, s: Dictionary, buckets: Dictionary) -> Array:
	var out: Array = []
	var c := Vector2i(int(floor(s.pos.x / 150.0)), int(floor(s.pos.y / 150.0)))
	for dj in range(-1, 2):
		for di in range(-1, 2):
			var key := Vector2i(c.x + di, c.y + dj)
			if not buckets.has(key): continue
			for e in buckets[key]:
				var of: Dictionary = e[0]
				var oi: int = e[1]
				if of == f and oi == i: continue
				var o: Dictionary = of.ships[oi]
				if o.state == "sinking" and float(o.sink) > 0.6: continue
				# a fleet keeps station by its own rules: only the ship ahead in line counts among its own
				# ships astern in our own fleet keep clear of us, not we of them -- unless we have turned towards them
				if of == f and oi > i:
					var my_fwd := Vector2(-sin(s.heading), -cos(s.heading))
					if (o.pos - s.pos).dot(my_fwd) < float(s.L) * 0.5: continue
				var od := Vector2(-sin(o.heading), -cos(o.heading))
				out.append([o.pos, od * float(o.speed), o.B, o.L, od, "npc:%d:%d:%s" % [of.id, oi, o.state]])
	for w in wrecks:
		if (w[0] as Vector2).distance_to(s.pos) < 400.0:
			var wd := Vector2(-sin(w[1]), -cos(w[1]))
			out.append([w[0], Vector2.ZERO, w[3], w[2], wd, "wreck"])
	if player and is_instance_valid(player):
		var pp := Vector2(player.position.x, player.position.z)
		if pp.distance_to(s.pos) < 400.0:
			var ph: float = player.heading
			var pd := Vector2(-sin(ph), -cos(ph))
			out.append([pp, pd * float(player.speed), float(player.beam), float(player.length), pd, "player"])
	return out


## Shortest distance from point p to a ship's keel line (centre c, direction d, length L).
static func _capsule_point_dist(c: Vector2, d: Vector2, L: float, p: Vector2, _pd: Vector2, _pl: float) -> float:
	var half := L * 0.4
	var t := clampf((p - c).dot(d), -half, half)
	return p.distance_to(c + d * t)


## Sail round an obstruction: a waypoint abeam of whatever holds the leader up, on the side with open water,
## then back onto the route; the fleet scatters while it goes round.
func _detour(f: Dictionary, s: Dictionary) -> void:
	f.blocked = 0.0
	var pos: Vector2 = s.pos
	var fwd := Vector2(-sin(s.heading), -cos(s.heading))
	var block := pos + fwd * (float(s.L) + 40.0)
	if s.blocker == "player" and player and is_instance_valid(player):
		block = Vector2(player.position.x, player.position.z)
	var side := Vector2(-fwd.y, fwd.x)
	var best := Vector2.INF
	for sgn: float in [1.0, -1.0]:
		for dist: float in [70.0, 110.0, 160.0]:
			var c := block + side * sgn * dist + fwd * 20.0
			if World.height_at(c.x, c.y) < -2.5 and _clear_line(pos, c):
				best = c
				break
		if best != Vector2.INF: break
	if best == Vector2.INF:
		return
	var path: PackedVector2Array = f.path
	path.insert(int(f.seg), best)
	f.path = path
	f.scatter = 25.0
	f.detours = int(f.detours) + 1


## Stuck for good (beating against a lee shore, boxed in): find a fresh sea route from where the fleet is.
var nav_log := {}
## Replace the flagship's current leg by a sea route from where she lies, if it cuts across land (or `force`).
func _splice_leg(f: Dictionary, force := false) -> void:
	var path: PackedVector2Array = f.path
	var seg: int = f.seg
	if seg >= path.size():
		return
	var from: Vector2 = f.ships[0].pos
	if not force and _clear_line(from, path[seg]):
		return
	var leg := _leg(from, path[seg], 0.0)
	if leg.size() < 2:
		nav_log.splice_fail = int(nav_log.get("splice_fail", 0)) + 1
		return
	nav_log.spliced = int(nav_log.get("spliced", 0)) + 1
	for k in range(seg + 1, path.size()):
		leg.append(path[k])
	f.path = leg
	f.seg = 1


func _reroute(f: Dictionary) -> void:
	f.stuck = 0.0
	if f.role == "pirate" or f.role == "patrol":
		_patrol(f)
		return
	var lead: Dictionary = f.ships[0]
	var b := World.port_by_id(f.to)
	if World.wrap_w > 0.0 and absf(World.wrap_dx(roads(b).x - lead.pos.x) - (roads(b).x - lead.pos.x)) > 1.0:
		return                                   # (Stage 1.51: her port lies round the seam from her -- no search)
	var goal := _nearest_open(_cell_of(roads(b)))
	var cells := _astar(_nearest_open(_cell_of(lead.pos)), goal)
	if cells.is_empty():
		return
	var pts := PackedVector2Array([lead.pos])
	for c in cells: pts.append(_cell_pos(c.x, c.y))
	pts.append(roads(b))
	f.path = _smooth(_unwrap_path(pts, lead.pos))
	f.seg = 1
	f.scatter = 20.0


# ------------------------------------------------------------------ collisions
## Hulls that touch are pushed apart, lose way, and take damage by how hard they meet.
func _collide(all: Array, buckets: Dictionary, delta: float) -> void:
	var hulls: Array = []        # [pos, fwd, speed, L, B, tons, ref, uid, name]
	for e in all:
		var s: Dictionary = e[0].ships[e[1]]
		if s.state == "sinking" and float(s.sink) > 0.5: continue
		hulls.append([s.pos, Vector2(-sin(s.heading), -cos(s.heading)), float(s.speed), float(s.L), float(s.B), float(s.tons), s, "n%d" % s.uid, World.ships[s.type].name])
	var pl := player if player and is_instance_valid(player) else null
	if pl:
		var ph: float = pl.heading
		hulls.append([Vector2(pl.position.x, pl.position.z), Vector2(-sin(ph), -cos(ph)), float(pl.speed), float(pl.length), float(pl.beam),
			float(pl.stats.tons), pl, "player", "your ship"])
	var grid := {}
	for k in hulls.size():
		var p: Vector2 = hulls[k][0]
		var key := Vector2i(int(floor(p.x / 80.0)), int(floor(p.y / 80.0)))
		if not grid.has(key): grid[key] = []
		grid[key].append(k)
	for a in hulls.size():
		var A: Array = hulls[a]
		var key: Vector2i = Vector2i(int(floor(A[0].x / 80.0)), int(floor(A[0].y / 80.0)))
		for dj in range(-1, 2):
			for di in range(-1, 2):
				var k2 := Vector2i(key.x + di, key.y + dj)
				if not grid.has(k2): continue
				for b in grid[k2]:
					if b <= a: continue
					_resolve(A, hulls[b])


func _segment_closest(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2) -> Array:
	# closest points between two segments (2D)
	var d1 := a1 - a0
	var d2 := b1 - b0
	var r := a0 - b0
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	var c := d1.dot(r)
	var b := d1.dot(d2)
	var denom := a * e - b * b
	if denom > 1e-6:
		s = clampf((b * f - c * e) / denom, 0.0, 1.0)
	t = (b * s + f) / e if e > 1e-6 else 0.0
	if t < 0.0:
		t = 0.0
		s = clampf(-c / a, 0.0, 1.0) if a > 1e-6 else 0.0
	elif t > 1.0:
		t = 1.0
		s = clampf((b - c) / a, 0.0, 1.0) if a > 1e-6 else 0.0
	return [a0 + d1 * s, b0 + d2 * t]


func _resolve(A: Array, B: Array) -> void:
	if _held(A[6]) and _held(B[6]):
		return                        # lashed together in a boarding: the grapnels hold them, not the hulls
	var pa: Vector2 = A[0]
	var pb: Vector2 = B[0]
	if pa.distance_to(pb) > (float(A[3]) + float(B[3])) * 0.5 + 2.0:
		return
	# hulls as capsules along the keel: ends a half-beam in from bow and stern
	var ha := maxf(0.0, float(A[3]) * 0.5 - float(A[4]) * 0.5)
	var hb := maxf(0.0, float(B[3]) * 0.5 - float(B[4]) * 0.5)
	var fa: Vector2 = A[1]
	var fb: Vector2 = B[1]
	var cp := _segment_closest(pa - fa * ha, pa + fa * ha, pb - fb * hb, pb + fb * hb)
	var qa: Vector2 = cp[0]
	var qb: Vector2 = cp[1]
	var dist := qa.distance_to(qb)
	var reach := (float(A[4]) + float(B[4])) * 0.5 * 0.9
	if dist >= reach:
		return
	var n := (qa - qb) / dist if dist > 0.01 else Vector2(-fa.y, fa.x)
	var va: Vector2 = fa * float(A[2])
	var vb: Vector2 = fb * float(B[2])
	var closing := -(va - vb).dot(n)            # how fast they are coming together along the contact normal
	var ma := float(A[5]) + 10.0
	var mb := float(B[5]) + 10.0
	var pen := reach - dist
	# push apart, the lighter hull moving more
	_shift(A, n * pen * mb / (ma + mb))
	_shift(B, -n * pen * ma / (ma + mb))
	# while hulls are pressed together neither can drive on through the other: whatever part of each ship's
	# headway points into the contact is stopped (otherwise a ship pinned against another keeps "full speed"
	# on paper, and the next shift of the contact turns that into a phantom ram)
	_press(A, -n)
	_press(B, n)
	if closing <= 0.0:
		return
	# lose way: the part of each ship's speed driving into the other is taken off
	_slow(A, closing * mb / (ma + mb), n, -1.0)
	_slow(B, closing * ma / (ma + mb), n, 1.0)
	var key: String = A[7] + ":" + B[7]
	if _contact.has(key):
		return
	_contact[key] = 1.2
	collisions += 1
	impact.emit((qa + qb) * 0.5, n, closing, A[7] == "player" or B[7] == "player")
	var same: bool = A[6] is Dictionary and B[6] is Dictionary and _fleet_of(A[6]) == _fleet_of(B[6])
	# (Stage 1.69) a ship making for her berth that runs into one lying at anchor: counted, see BERTH_BUMPS
	for pair in [[A[6], B[6]], [B[6], A[6]]]:
		if pair[0] is Dictionary and pair[1] is Dictionary and (pair[0] as Dictionary).state == "sail" \
				and (pair[1] as Dictionary).state == "anchor" and (pair[0] as Dictionary).has("berth_t"):
			pair[0].bumps = int(pair[0].get("bumps", 0)) + 1
	var tag := ("same fleet " if same else "") + (_ship_state(A[6]) + "/" + _ship_state(B[6]))
	collision_log[tag] = collision_log.get(tag, 0) + 1
	if closing > 4.0:
		var hk := "HARD " + tag + (" i%s/i%s" % [_idx_of(A[6]), _idx_of(B[6])])
		collision_log[hk] = collision_log.get(hk, 0) + 1
	var dmg := DAMAGE_K * pow(maxf(0.0, closing - SAFE_CLOSING), 2.0)
	var da := dmg * 2.0 * mb / (ma + mb)
	var db := dmg * 2.0 * ma / (ma + mb)
	_hurt(A, da)
	_hurt(B, db)
	collision.emit(A[8], B[8], closing, da, db, A[7] == "player" or B[7] == "player")


func _held(ref) -> bool:
	if ref is Dictionary:
		return bool((ref as Dictionary).get("held", false))
	return ref != null and is_instance_valid(ref) and bool(ref.get("held"))


func _fleet_of(s: Dictionary) -> int:
	for f in fleets:
		if (f.ships as Array).has(s): return int(f.id)
	return -1


func _idx_of(ref) -> String:
	if ref is Dictionary:
		for f in fleets:
			var k := (f.ships as Array).find(ref)
			if k >= 0: return str(k)
	return "p"


func _ship_state(ref) -> String:
	if ref is Dictionary:
		var f_id := _fleet_of(ref)
		for f in fleets:
			if int(f.id) == f_id: return "%s:%s" % [f.state, ref.state]
	return "player"


func _shift(H: Array, v: Vector2) -> void:
	var ref = H[6]
	if ref is Dictionary:
		if (ref as Dictionary).state == "anchor":
			v *= 0.3
		var np: Vector2 = (ref.pos as Vector2) + v
		if World.height_at(np.x, np.y) > -1.4:
			return          # never shoved up onto the shore
		ref.pos = np
	else:
		var n3 := ref as Node3D
		n3.position += Vector3(v.x, 0.0, v.y)


func _press(H: Array, into_dir: Vector2) -> void:
	var fwd: Vector2 = H[1]
	var ref = H[6]
	var v := float(ref.speed)
	var into := (fwd * signf(v)).dot(into_dir)
	if into <= 0.05:
		return
	var keep := clampf(1.0 - into * 0.9, 0.0, 1.0)
	ref.speed = v * keep


func _slow(H: Array, dv: float, n: Vector2, sgn: float) -> void:
	var fwd: Vector2 = H[1]
	var into := absf(fwd.dot(n))
	var ref = H[6]
	var lose := dv * (0.4 + 0.6 * into)
	if ref is Dictionary:
		ref.speed = maxf(0.0, float(ref.speed) - lose)
	else:
		ref.speed = signf(float(ref.speed)) * maxf(0.0, absf(float(ref.speed)) - lose)


func _hurt(H: Array, dmg: float) -> void:
	if dmg <= 0.0:
		return
	var ref = H[6]
	if ref is Dictionary:
		damage_ship(ref, dmg, "collision")
	elif ref.has_method("apply_damage"):
		ref.apply_damage(dmg)


# ------------------------------------------------------------------ queries for drawing and debugging
## Every ship of a fleet as [position, heading, sink 0..1, uid, type, sailing?].
func ship_poses(f: Dictionary) -> Array:
	var out: Array = []
	for s in f.ships:
		out.append([s.pos, float(s.heading), float(s.sink), int(s.uid), s.type, s.state == "sail"])
	return out


func lead_pos(f: Dictionary) -> Vector2:
	return (f.ships[0] as Dictionary).pos


func lead_heading(f: Dictionary) -> float:
	return float((f.ships[0] as Dictionary).heading)


func describe(f: Dictionary) -> String:
	if f.role == "escort":
		var names: Array = []
		for s0 in f.ships:
			if s0.state != "sinking": names.append(World.ships[s0.type].name)
		return "Your fleet\n%s" % ", ".join(names)
	var counts := {}
	for s in f.ships:
		if s.state != "sinking": counts[s.type] = counts.get(s.type, 0) + 1
	if counts.is_empty(): return "%s\nSinking" % short_name(f)
	var parts: Array = []
	for t in counts:
		var nm: String = World.ships[t].name
		parts.append(("%d %ss" % [counts[t], nm]) if counts[t] > 1 else nm)
	if f.role == "pirate":
		var doing := "prowling"
		if f.mode == "hunt": doing = "giving chase to " + _target_name(f.target)
		elif f.mode == "fight": doing = "attacking " + _target_name(f.target)
		elif f.mode == "flee": doing = "fleeing"
		return "%s · Pirates%s\n%s · %s" % [PIRATE_KINDS[f.kind].name, "  · BOUNTY" if f.get("bounty", false) else "", ", ".join(parts), doing]
	if f.role == "patrol":
		var home_name: String = World.port_by_id(f.from).name
		var doing2 := "on patrol off " + home_name
		if f.mode == "hunt": doing2 = "giving chase to " + _target_name(f.target)
		elif f.mode == "fight": doing2 = "engaging " + _target_name(f.target)
		elif f.mode == "return": doing2 = "returning to " + home_name
		return "%s · %s\n%s · %s" % [short_name(f), NATION_ADJ.get(f.nation, f.nation), ", ".join(parts), doing2]
	# Stage 1.40: the merchantmen, and their escort apart
	var mcounts := {}
	var ecounts := {}
	for s in f.ships:
		if s.state != "sinking":
			var cc: Dictionary = ecounts if s.get("escort", false) else mcounts
			cc[s.type] = cc.get(s.type, 0) + 1
	var mparts: Array = []
	for t in mcounts:
		var nm2: String = World.ships[t].name
		mparts.append(("%d %ss" % [mcounts[t], nm2]) if mcounts[t] > 1 else nm2)
	parts = mparts
	if not ecounts.is_empty():
		var eparts: Array = []
		for t in ecounts:
			var nm3: String = World.ships[t].name
			eparts.append(("%d %ss" % [ecounts[t], nm3]) if ecounts[t] > 1 else nm3)
		parts.append("escorted by " + " and ".join(eparts))
	var dest := World.port_by_id(f.to)
	var where := ("bound for %s" % dest.name) if f.state == "sail" else ("at anchor off %s" % dest.name)
	var fin: String = f.get("final", "")
	if fin != "" and fin != f.to:
		var fname: String = World.port_by_id(fin).name
		where = ("bound for %s, calling at %s" % [fname, dest.name]) if f.state == "sail" else ("at anchor off %s, bound for %s" % [dest.name, fname])
	if f.state == "sail":
		where += " · " + cargo_text(f)
	if f.state == "sail" and float(f.scatter) > 0.0:
		where += " · keeping clear"
	return "%s · %s\n%s · %s" % [KINDS[f.kind].name, NATION_ADJ.get(f.nation, f.nation), ", ".join(parts), where]


## Developer tool: a fleet of the given kind leaving a port now, n ships long (for screenshots and tests).
func debug_fleet_from(port_id: String, kind: String, n := 0, depart := true) -> Dictionary:
	var route := _pick_route(kind, port_id)
	if route.is_empty():
		return {}
	var K: Dictionary = KINDS[kind]
	var f := _make_fleet(kind, route, n if n > 0 else int(K.size[1]))
	fleets.append(f)
	f.to = port_id
	_enter_port(f, true)
	if depart:
		f.wait = 0.0
		_depart(f)
	return f


static func _heading_to(a: Vector2, b: Vector2) -> float:
	var d := b - a
	return atan2(-d.x, -d.y)


## The open water off a port where routes begin and end, clear of the anchorage rows.
var _roads := {}
func roads(p: Dictionary) -> Vector2:
	if _roads.has(p.id):
		return _roads[p.id]
	var town := Vector2(p.town[0], p.town[1])
	var dock := Vector2(p.dock[0], p.dock[1])
	var out := (dock - town).normalized()
	var c := dock + out * 200.0
	var ok := false
	for push in 25:
		if World.height_at(c.x, c.y) < -3.0 and not World.hull_blocked(c, 0.0, 40.0, 10.0):
			ok = true
			break
		c += out * 15.0
	if not ok:
		# Stage 1.38: straight out from the town ran onto the far shore (a narrow gulf or river: Salonica, Corfu,
		# Zanzibar, Hamburg, Bristol, Middelburg) -- the nearest deep open water round the pier head instead, the
		# seaward side first
		var a0 := atan2(out.y, out.x)
		for ring in range(1, 40):
			var r := 60.0 + ring * 25.0
			var n := 8 + ring * 2
			var found := false
			for j in n:
				var a := a0 + (float((j + 1) / 2) / n) * TAU * (1.0 if j % 2 == 0 else -1.0)
				var q := dock + Vector2(cos(a), sin(a)) * r
				if World.height_at(q.x, q.y) < -3.0 and not World.hull_blocked(q, 0.0, 40.0, 10.0):
					c = q
					found = true
					break
			if found: break
	_roads[p.id] = c
	return c


## Where ships lie at anchor off a port: in the roads beyond the pier head, in rows either side of the
## approach; `first` skips the berths other ships already hold.
func anchorage(p: Dictionary, count: int, first: int, occupied: Array = []) -> Array:
	var town := Vector2(p.town[0], p.town[1])
	var dock := Vector2(p.dock[0], p.dock[1])
	var out := (dock - town).normalized()
	var side := Vector2(-out.y, out.x)
	var spots: Array = []
	var k := first - 1
	while spots.size() < count:
		k += 1
		var row := k / 8
		var col := k % 8
		var sgn := 1.0 if col % 2 == 0 else -1.0
		var c := dock + out * (62.0 + row * 36.0) + side * sgn * (36.0 + float(col / 2) * 27.0)
		var ok := false
		for push in 20:
			if not World.hull_blocked(c, atan2(-out.x, -out.y), 32.0, 9.0):
				ok = true
				break
			c += out * 12.0
		if not ok:
			# (Stage 1.32: a long row in a narrow estuary could run onto the far bank -- with more fleets a port can
			# hold 20+ ships. Look for open water in rings round the pier head instead, clear of the spots taken.)
			c = _open_spot(dock, out, spots + occupied)
		# (Stage 1.69) a berth where a ship already lies is passed over, after a few dozen tries the next free spot
		# round the pier head is taken instead
		if not _clear_of(c, occupied, 30.0) or not _clear_of(c, spots, 24.0):
			if k - first < count + 48: continue
			c = _open_spot(dock, out, spots + occupied)
		spots.append(c)
	return spots


## Stage 1.69: whether a ship may lie at anchor where she is: water under her keel and no other hull close aboard.
func _can_anchor_at(s: Dictionary, pos: Vector2) -> bool:
	if World.hull_blocked(pos, float(s.heading), float(s.L), float(s.B)):
		return false
	for o in fleets:
		for t in o.ships:
			if t == s or t.state == "sinking": continue
			if (t.pos as Vector2).distance_to(pos) < (float(t.L) + float(s.L)) * 0.45:
				return false
	return true


func _clear_of(c: Vector2, pts: Array, r: float) -> bool:
	for t in pts:
		if (t as Vector2).distance_to(c) < r: return false
	return true


## Stage 1.69: where the ships already lying in (or making for) a port's roads have their berths -- every fleet's but
## `except`.
func berths_taken(port_id: String, except: Dictionary = {}) -> Array:
	var out: Array = []
	for o in fleets:
		if o == except or o.state != "port" or String(o.to) != port_id: continue
		for s in o.ships:
			if s.state == "sinking": continue
			out.append(s.anchor if s.state != "anchor" and s.has("anchor") else s.pos)
	return out


func _open_spot(dock: Vector2, out: Vector2, taken: Array) -> Vector2:
	var hd := atan2(-out.x, -out.y)
	for ring in range(1, 16):
		var r := 40.0 + ring * 30.0
		var n := 6 + ring * 3
		for j in n:
			var a := atan2(out.y, out.x) + (float(j) / n) * TAU * (1.0 if j % 2 == 0 else -1.0) * 0.5
			var c := dock + Vector2(cos(a), sin(a)) * r
			if World.hull_blocked(c, hd, 32.0, 9.0): continue
			var clear := true
			for t in taken:
				if (t as Vector2).distance_to(c) < 26.0:
					clear = false
					break
			if clear: return c
	return dock + out * 62.0


## Choose a voyage for a fleet of this kind out of a port: a destination that wants what the port sells, within the kind's range and the fleet's reach.
var pick_ms := 0.0
## Returns [from, to, path, offshore] -- or, for a voyage put into legs, [from, first port of call, path to it,
## false, final destination, the ports of call after the first]. reach: how far the fleet will trade (straight
## line); leg: its longest passage between ports of call (route length). See _reach and _leg_max. At once: see Voyage.
func _pick_route(kind: String, from: String, reach := INF, leg := INF) -> Array:
	if from == "": from = _pick_origin(kind, reach)
	return Voyage.new(self, {"kind": kind, "from": from, "reach": reach, "leg": leg}).run()


const LOOK_AT := 5                # so many likely ports are gone into before she settles on one

## Where to, from w.from: [port, offshore], or []. Stage 2.85: a few of the ports that look well by the prices alone are drawn as before, and then each is weighed as her master would: what she could
## really buy here with the money and the room she has and sell there, for each day of it; how many others are on their way there with the same idea; and whether corsairs have been at work on the way.
func _choose(w: Dictionary) -> Array:
	var t0 := Time.get_ticks_usec()
	var out := _choose_impl(w)
	pick_ms += (Time.get_ticks_usec() - t0) / 1000.0
	pick_calls += 1
	if out.is_empty(): pick_fails[String(w.kind) + ":" + String(w.from)] = int(pick_fails.get(String(w.kind) + ":" + String(w.from), 0)) + 1
	return out


func _choose_impl(w: Dictionary) -> Array:
	var kind: String = w.kind
	var from: String = w.from
	if from == "": return []
	_know_prices()
	var reach: float = w.get("reach", INF)
	var cands: Array = []
	var total := 0.0
	for c: Array in _route_candidates(kind, from):
		if float(c[2]) > reach: continue
		cands.append(c)
		total += float(c[1])
	if cands.is_empty(): return []
	var best: Array = []
	var sum := 0.0
	var bound := _bound_for()
	for n in mini(LOOK_AT, cands.size()):
		var r := _rng.randf() * total
		var k := 0
		while k < cands.size() - 1:
			r -= float(cands[k][1])
			if r <= 0.0: break
			k += 1
		var c: Array = cands[k]
		cands[k] = cands[-1]
		cands.pop_back()
		total -= float(c[1])
		var worth := _worth(kind, from, c[0], float(c[2]), float(w.get("cap", 120.0)), float(w.get("wallet", 20000.0))) / (1.0 + 0.5 * float(bound.get(c[0], 0))) / (1.0 + 1.5 * danger(from, c[0]))
		worth = pow(worth, 1.4)
		sum += worth
		best.append([c[0], worth])
	var q := _rng.randf() * sum
	for e: Array in best:
		q -= float(e[1])
		if q <= 0.0 or is_same(e, best[-1]): return [e[0], _rng.randf() < float(OFFSHORE_CHANCE.get(kind, 0.3))]
	return []


## Ducats a day a hold of this size and a purse like this would bring in on that run.
func _worth(kind: String, from: String, to: String, d: float, cap: float, wallet: float) -> float:
	var buy: PackedFloat32Array = _buy_tab[from]
	var sell: PackedFloat32Array = _sell_tab[to]
	var have: PackedFloat32Array = _stock_tab[from]
	var theme: PackedByteArray = _theme[kind]
	var by: Array = []
	for gi: int in _buyable[from]:
		var m := sell[gi] / buy[gi] - 1.0
		if m > MIN_MARGIN: by.append([m * (1.15 if theme[gi] == 1 else 1.0), gi, m])
	by.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var room := cap
	var purse := wallet
	var gain := 0.0
	for e: Array in by:
		if room < 1.0 or purse < 1.0: break
		var gi: int = e[1]
		var n := minf(minf(have[gi] * STOCK_SHARE, room), minf(cap * 0.6, purse / buy[gi]))
		gain += n * buy[gi] * float(e[2]) * (1.3 if theme[gi] == 1 else 1.0)
		room -= n
		purse -= n * buy[gi]
	var days := (d * 1.25 + PORT_TURN) / (PASSAGE_SPEED * 1440.0)
	return (gain + 0.004 * minf(wallet, 20000.0) + 1.0) / maxf(days, 0.05)


## How many merchant fleets are bound for each port. (Those who lie in one have sold already.)
func _bound_for() -> Dictionary:
	var out := {}
	for f: Dictionary in fleets:
		if f.role != "trade" or f.state != "sail": continue
		out[f.to] = int(out.get(f.to, 0)) + 1
		var last: String = f.get("final", "")
		if last != "" and last != f.to: out[last] = int(out.get(last, 0)) + 1
	return out


# ------------------------------------------------------------------ Stage 2.85: where corsairs have been at work
const RAID_TIME := 1500.0         # seconds after which a raid counts for a third
const RAID_NEAR := 3000.0
const HIRE_AT := 0.35             # danger at which a merchantman who can pay for it takes a warship along
const HIRE_PRICE := 250.0
var _raids: Array = []            # [where, when]
var hired := 0                    # (tests)

## A merchant fleet has been set upon here.
func raid(at: Vector2) -> void:
	for r: Array in _raids:
		if (r[0] as Vector2).distance_to(at) < 400.0 and _clock - float(r[1]) < 120.0: return          # (the same one)
	_raids.append([at, _clock])
	if _raids.size() > 60: _raids.pop_front()


## How dangerous the way between two ports is held to be: about so many raids on it lately.
func danger(a_id: String, b_id: String) -> float:
	if _raids.is_empty(): return 0.0
	var a := World.port_by_id(a_id)
	var b := World.port_by_id(b_id)
	var pa := Vector2(a.dock[0], a.dock[1])
	var pb := Vector2(b.dock[0], b.dock[1])
	var d := 0.0
	for i in range(_raids.size() - 1, -1, -1):
		var old := (_clock - float(_raids[i][1])) / RAID_TIME
		if old > 4.0:
			_raids.remove_at(i)
			continue
		if Geometry2D.get_closest_point_to_segment(_raids[i][0], pa, pb).distance_to(_raids[i][0]) < RAID_NEAR: d += exp(-old)
	return d


## Before she sails: a warship hired to go with her, if the way is a bad one. Out of the player's sight only, where a ship may come out of the port unseen.
func _hire(f: Dictionary) -> void:
	if not f.get("abstract", false) or f.has("venture") or (f.ships as Array).any(func(s: Dictionary) -> bool: return s.get("escort", false)): return
	var n := 0
	var tons := 0.0
	for s: Dictionary in f.ships:
		if s.state == "sinking": continue
		n += 1
		tons += float(s.tons)
	if tons < ESCORT_SMALL_TONS or float(f.wallet) < HIRE_PRICE * 2.5 or danger(f.from, f.to) < HIRE_AT or _rng.randf() > 0.6: return
	var t := local_type("fusta", f.nation, true)
	if t in NOT_ESCORTS: return
	var w := _new_escort(t)
	w.hired = true
	var lead: Dictionary = f.ships[0]
	w.pos = anchorage(World.port_by_id(f.from), 1, 0, berths_taken(f.from) + (f.ships as Array).map(func(s: Dictionary) -> Vector2: return s.pos))[0]
	w.anchor = w.pos
	w.heading = lead.heading
	w.state = "anchor"
	(f.ships as Array).append(w)
	f.wallet = float(f.wallet) - HIRE_PRICE
	hired += 1


# ------------------------------------------------------------------ Stage 2.85: where new fleets are fitted out
var _origins := {}                # kind -> {port: how well its trade goes from there, by distances alone}
var _kinds_at := {}               # port -> the kinds that trade from it
var _round := {}                  # port -> merchant fleets within ROUND_ABOUT of it, as last counted
var _round_i := 0
const ROUND_ABOUT := 6000.0
const LOCAL_LEAST := 4            # merchant fleets there should be within LOCAL of the player
const LOCAL := 9000.0


func _count_trades() -> void:
	_origins = {}
	_kinds_at = {}
	for k: String in KINDS:
		if not _theme.has(k):
			var t := PackedByteArray()
			for g in Economy.order: t.append(1 if g in KINDS[k].goods else 0)
			_theme[k] = t
		var o := {}
		for pr: Array in _kind_pairs(k):
			if not pr[2]: continue
			o[pr[0].id] = float(o.get(pr[0].id, 0.0)) + DIST_NORM / (float(pr[3]) * 1.25 + PORT_TURN)
		_origins[k] = o
		if o.is_empty():                      # (Stage 2.85: the brazilwood ships and the cod fleet fetch what is not to be had where they fit out: they had never sailed)
			for pr: Array in _kind_pairs(k): o[pr[0].id] = float(o.get(pr[0].id, 0.0)) + DIST_NORM / (float(pr[3]) * 1.25 + PORT_TURN)
		for id: String in o: (_kinds_at.get_or_add(id, []) as Array).append(k)


func _quiet(id: String) -> float:
	return 1.0 / (1.0 + 0.45 * float(_round.get(id, 0)))


## A port for a new fleet of this kind to sail from: where its trade is good, and rather where there are few ships about.
func _pick_origin(kind: String, _reach_ := INF) -> String:
	var o: Dictionary = _origins[kind]
	var total := 0.0
	for id: String in o: total += float(o[id]) * _quiet(id)
	var r := _rng.randf() * total
	for id: String in o:
		r -= float(o[id]) * _quiet(id)
		if r <= 0.0: return id
	return "" if o.is_empty() else String(o.keys()[-1])


## ... or the port first, one with next to nobody about it, and then a kind of trade that goes on there. near: within LOCAL of this place, but out of sight of it.
func _quiet_start(near := Vector2.INF) -> Array:
	var total := 0.0
	var w := {}
	for id: String in _kinds_at:
		var p := World.port_by_id(id)
		var v := 0.5 if p.get("kind", "") == "village" else 1.0
		if near != Vector2.INF:
			var d := Vector2(p.dock[0], p.dock[1]).distance_to(near)
			if d > LOCAL or d < Settings.view("ships") + 500.0: continue
		else: v *= pow(_quiet(id), 2.0)
		w[id] = v
		total += v
	var r := _rng.randf() * total
	for id: String in w:
		r -= float(w[id])
		if r > 0.0: continue
		var all := 0.0
		for k: String in _kinds_at[id]: all += float(KINDS[k].weight)
		var q := _rng.randf() * all
		for k: String in _kinds_at[id]:
			q -= float(KINDS[k].weight)
			if q <= 0.0: return [k, id]
	return []


func _count_round(id: String) -> void:
	var p := World.port_by_id(id)
	var at := Vector2(p.dock[0], p.dock[1])
	var n := 0
	for f: Dictionary in _traders: if (f.ships[0].pos as Vector2).distance_squared_to(at) < ROUND_ABOUT * ROUND_ABOUT: n += 1
	_round[id] = n


## Every so often: a fleet lying in a crowded road where nobody sees it is paid off, and another fitted out where there is hardly a sail to be seen, or not far from the player if he has the sea to himself.
var _even_t := 20.0
var moved := 0                    # (tests)
func _even_out() -> void:
	var here := _focus()
	var about := 0
	for f: Dictionary in _traders: if (f.ships[0].pos as Vector2).distance_squared_to(here) < LOCAL * LOCAL: about += 1
	var local := about < LOCAL_LEAST
	var worst := {}
	var most := 2 if local else 4
	for f: Dictionary in _traders:
		if f.state != "port" or not f.get("abstract", false) or f.has("venture") or f.has("smuggler") or f.has("word") or f.has("quest") or String(f.get("final", "")) not in ["", f.to]: continue
		if local and (f.ships[0].pos as Vector2).distance_squared_to(here) < LOCAL * LOCAL: continue
		var n := int(_round.get(f.to, 0))
		if n > most:
			most = n
			worst = f
	if worst.is_empty(): return
	worst.remove = true
	moved += 1
	_respawn.append([2.0, "trade near" if local else "trade quiet"])


## Stage 1.38: how far (straight line) a fleet of this tonnage will trade; the scheduled long-haul kinds (the India
## armada, the Venetian galleys, the Genoese carracks, the Guinea caravels) go where they are sent.
func _reach(kind: String, tons: float) -> float:
	if KINDS[kind].get("long_haul", false):
		return INF
	return REACH_BASE + REACH_PER_TON * tons


## Stage 1.38: the longest passage (route length) a fleet makes between ports of call: LEG_DAYS, or less where the
## food and water its holds can carry run short sooner (provisions are bought for twice the passage and a day; big
## oared crews -- galleys, fustas, paraos -- eat through them fastest).
func _leg_max(types: Array, crews: Array) -> float:
	var cap := 0.0
	var per_day := 0.0
	for i in types.size():
		cap += float(World.ships[types[i]].cargo)
		per_day += 2.0 * float(crews[i]) / LEG_RATIONS
	var days := LEG_DAYS
	if per_day > 0.0:
		days = minf(days, (PROVISION_SHARE * cap / per_day - 1.0) / 2.0)
	return maxf(days, 0.5) * PASSAGE_SPEED * 1440.0


## [reach, leg] for a fleet as it now is.
func _fleet_range(f: Dictionary) -> Array:
	var types: Array = []
	var crews: Array = []
	var tons := 0.0
	for s in f.ships:
		if s.state == "sinking": continue
		types.append(s.type)
		crews.append(float(s.get("crew", World.ships[s.type].crew_min)))
		if not s.get("escort", false): tons += float(World.ships[s.type].tons)    # the merchantmen's tonnage sets the reach
	return [_reach(f.kind, tons), _leg_max(types, crews)]


## Stage 1.38: ports of call along a long route -- each the furthest port near the route (towns and cities before
## villages) that lies within one leg of the last; none where no port is near enough (the leg is then sailed long).
func _plan_stops(path: PackedVector2Array, a_id: String, b_id: String, leg: float) -> Array:
	var cum := PackedFloat32Array([0.0])
	var lo := path[0]
	var hi := path[0]
	for i in range(1, path.size()):
		cum.append(cum[i - 1] + path[i - 1].distance_to(path[i]))
		lo = lo.min(path[i])
		hi = hi.max(path[i])
	lo -= Vector2(STOP_OFFSET, STOP_OFFSET)
	hi += Vector2(STOP_OFFSET, STOP_OFFSET)
	var L: float = cum[cum.size() - 1]
	var near: Array = []          # [distance along the route, port id, village?]
	for p in World.ports:
		if p.id == a_id or p.id == b_id or int(LAIRS.get(p.id, 0)) >= 3: continue
		var q := Vector2(p.dock[0], p.dock[1])
		if q.x < lo.x or q.y < lo.y or q.x > hi.x or q.y > hi.y: continue
		var best := INF
		var along := 0.0
		for i in range(1, path.size()):
			var a := path[i - 1]
			var ab := path[i] - a
			var l2 := ab.length_squared()
			var t := 0.0 if l2 <= 0.0 else clampf((q - a).dot(ab) / l2, 0.0, 1.0)
			var dd := q.distance_squared_to(a + ab * t)
			if dd < best:
				best = dd
				along = cum[i - 1] + sqrt(l2) * t
		if best < STOP_OFFSET * STOP_OFFSET:
			near.append([along, p.id, p.get("kind", "") == "village"])
	near.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var stops: Array = []
	var cur := 0.0
	while L - cur > leg:
		var pick: Array = []
		var pick_score := -INF
		for e in near:
			var s: float = e[0]
			if s <= cur + leg * 0.3 or s > cur + leg: continue
			var score := s - (leg * 0.25 if e[2] else 0.0)
			if score > pick_score:
				pick_score = score
				pick = e
		if pick.is_empty():
			# no port within a leg (open ocean): the next one along the route, unless that is nearly there anyway
			for e in near:
				var s2: float = e[0]
				if s2 > cur + leg * 0.3 and s2 < L - leg * 0.3:
					pick = e
					break
		if pick.is_empty():
			break
		stops.append(pick[1])
		cur = float(pick[0])
	return stops


var _clock := 0.0
var pick_calls := 0
var pick_fails := {}            # kind:from -> picks that found no route (for tests)
var _buy_tab := {}
var _sell_tab := {}
var _stock_tab := {}
var _theme := {}          # kind -> PackedByteArray over Economy.order: 1 = one of the kind's own goods
var _buyable := {}        # port id -> indices of the goods it has in stock to sell (refreshed with the prices)
var _pairs := {}          # kind -> [[port a, port b, a makes one of the kind's goods], ...] (Stage 1.32)


func _know_prices() -> void:
	if _buy_tab.is_empty(): for p in World.ports: _price_row(p)


## One port's row of the live price tables (what it sells each good for, what it pays, what it has in stock).
func _price_row(p: Dictionary) -> void:
	var bp := PackedFloat32Array()
	var sp := PackedFloat32Array()
	var can := PackedInt32Array()
	var have := PackedFloat32Array()
	for g in Economy.order:
		have.append(Economy.stock(p.id, g))
		var in_stock := have[-1] >= 20.0
		if in_stock: can.append(bp.size())
		bp.append(float(Economy.buy_price(p.id, g)) if in_stock else INF)
		sp.append(float(Economy.sell_price(p.id, g)))
	_buy_tab[p.id] = bp
	_sell_tab[p.id] = sp
	_buyable[p.id] = can
	_stock_tab[p.id] = have


var _price_rr := 0
var _price_acc := 0.0
const PRICE_CYCLE := 100.0         # seconds to go round every port's prices once (Stage 2.85: was 12; markets move by the day, and a fleet that buys looks again)
## A few ports' prices at a time, round and round. Stage 1.54: by the clock, not the frame (four ports a frame
## cost 3 ms at 60 frames a second, and the tables are only read when a fleet picks its next voyage).
func _refresh_prices(delta: float) -> void:
	if _buy_tab.is_empty() or World.ports.is_empty():
		return
	_price_acc += delta * float(World.ports.size()) / PRICE_CYCLE
	var n := int(_price_acc)
	_price_acc -= float(n)
	for k in n:
		_price_row(World.ports[_price_rr % World.ports.size()])
		_price_rr += 1


## The port pairs a kind of merchant may sail between (region, nations, capitals, distance) — these never change,
## so they are worked out once per kind; only the price gaps are recomputed.
func _kind_pairs(key: String) -> Array:
	var K: Dictionary = KINDS[key]          # (Stage 2.85: by its own key; two kinds go by the name of Voyaging canoe, and the second had been given the ports of the first)
	if _pairs.has(key):
		return _pairs[key]
	var goods: Array = K.goods
	var out: Array = []
	# Stage 1.36: the ports either end may be, found once (filtering inside the pair loop cost seconds at 157 ports)
	var ok: Array = []
	for p in World.ports:
		if K.get("capitals", false) and p.get("kind", "") != "capital": continue
		if K.has("ports") and not (p.id in K.ports): continue
		if K.has("lon") and not _in_lon(p, K.lon): continue
		if K.has("lat") and not _in_lat(p, K.lat): continue
		if K.has("region") and not _in_region(p, K.region): continue
		if not K.has("region") and not K.has("ports") and _african(p) != "": continue
		ok.append(p)
	var guinea_run: bool = K.get("region", "") == "guinea_run"
	for a in ok:
		if K.has("nations") and not (a.nation in K.nations): continue
		var focus := false
		for g in a.sells:
			if g in goods: focus = true
		for b in ok:
			if b.id == a.id: continue
			if not same_sea(a, b): continue
			if guinea_run and _african(a) == "" and _african(b) == "": continue
			var d := Vector2(a.dock[0], a.dock[1]).distance_to(Vector2(b.dock[0], b.dock[1]))
			if d < float(K.dist[0]) or d > float(K.dist[1]): continue
			out.append([a, b, focus, d])
	_pairs[key] = out
	return out


## Stage 1.54: a kind's pairs out of one port (a departure looks at these, not at every pair of the kind).
var _pairs_from := {}
func _kind_pairs_from(key: String, from: String) -> Array:
	if not _pairs_from.has(key):
		var by := {}
		for pr in _kind_pairs(key):
			var aid: String = pr[0].id
			if not by.has(aid): by[aid] = []
			by[aid].append(pr)
		_pairs_from[key] = by
	return _pairs_from[key].get(from, [])


func _route_candidates(key: String, from: String) -> Array:
	var theme: PackedByteArray = _theme[key]
	var ba: PackedFloat32Array = _buy_tab[from]
	var can: PackedInt32Array = _buyable[from]
	var out: Array = []          # [port, how well it looks by its prices, how far]
	for pr in _kind_pairs_from(key, from):
		var b: Dictionary = pr[1]
		var w := 0.05
		var sb: PackedFloat32Array = _sell_tab[b.id]
		for gi: int in can:
			var m := sb[gi] / ba[gi] - 1.0 - MIN_MARGIN
			if m > 0.0:
				w += m * (2.0 if theme[gi] == 1 else 0.6)
		if b.get("kind", "") == "village": w *= 0.4
		if b.get("kind", "") == "capital": w *= 1.4
		# Stage 1.38: worth per day, not per voyage (the voyage's sailing, roughly, and its call in port)
		var d: float = pr[3]
		w *= DIST_NORM / (d * 1.25 + PORT_TURN)
		out.append([b.id, w, d])
	return out


func _build_grid() -> void:
	var r := World.terrain_rect()
	_gw = int(r.z / CELL)
	_gh = int(r.w / CELL)
	# Stage 1.34: worked out with the terrain (tools/terrain/build_terrain.py, the same rule as below). Stage 1.36: two
	# files of one byte a cell, read as they are -- route.dat (1 = open water) and route_offing.dat (cells from land)
	if FileAccess.file_exists("res://data/route.json") and FileAccess.file_exists("res://data/route_offing.dat"):
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
		if int(meta.width) == _gw and int(meta.height) == _gh and is_equal_approx(float(meta.cell), CELL):
			_grid = World.read_parts(meta.get("route_files", ["route.dat"]))       # Stage 1.44: in parts when big
			_coast = World.read_parts(meta.get("offing_files", ["route_offing.dat"]))
			return
		push_warning("route.dat does not match the terrain: building the routing grid here")
	_grid.resize(_gw * _gh)
	for j in _gh:
		for i in _gw:
			var c := _cell_pos(i, j)
			var open := 1
			if World.coast_distance(c.x, c.y) > 72.0:
				_grid[j * _gw + i] = 1       # well out at sea: every sample round it is deep (sea depth follows coast distance)
				continue
			for o: Vector2 in OPEN_SAMPLES:
				if World.height_at(c.x + o.x, c.y + o.y) > -1.6:
					open = 0
					break
			_grid[j * _gw + i] = open
	# how far each open cell is from land (in cells), for offshore routes
	_coast.resize(_gw * _gh)
	_coast.fill(255)
	var front: Array = []
	for k in _gw * _gh:
		if _grid[k] == 0:
			_coast[k] = 0
			front.append(k)
	var head := 0
	while head < front.size():
		var ci: int = front[head]
		head += 1
		var cd := float(_coast[ci])
		if cd >= OFFING_CELLS: continue
		var cx := ci % _gw
		var cy := ci / _gw
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx := cx + d.x
			var ny := cy + d.y
			if nx < 0 or ny < 0 or nx >= _gw or ny >= _gh: continue
			var ni := ny * _gw + nx
			if _coast[ni] > cd + 1.0:
				_coast[ni] = int(cd + 1.0)
				front.append(ni)


func _cell_pos(i: int, j: int) -> Vector2:
	return Vector2(World.x0 + (i + 0.5) * CELL, World.z0 + (j + 0.5) * CELL)


func _cell_of(p: Vector2) -> Vector2i:
	if World.wrap_w > 0.0:                 # Stage 1.51: round the seam
		return Vector2i(posmod(floori((p.x - World.x0) / CELL), int(round(World.wrap_w / CELL))), clampi(int((p.y - World.z0) / CELL), 0, _gh - 1))
	return Vector2i(clampi(int((p.x - World.x0) / CELL), 0, _gw - 1), clampi(int((p.y - World.z0) / CELL), 0, _gh - 1))


## Stage 1.51: a path worked out on the grid (whose cells lie in the map's one turn of the globe) put back into the
## frame of `ref` -- a ship just round the seam from the grid's own x.
func _unwrap_path(path: PackedVector2Array, ref: Vector2) -> PackedVector2Array:
	if World.wrap_w == 0.0:
		return path
	for i in path.size():
		path[i] = Vector2(ref.x + World.wrap_dx(path[i].x - ref.x), path[i].y)
	return path


## Stage 1.51: the player has been moved round the world by dx (main.gd): his trail and his own ships go with him.
func shift_player_side(dx: float) -> void:
	for i in player_trail.size():
		player_trail[i] = (player_trail[i] as Vector2) + Vector2(dx, 0.0)
	for f in fleets:
		if f.role == "escort":
			_shift_dict(f, dx)
			for s in f.ships:
				_shift_dict(s, dx)


func _shift_dict(d: Dictionary, dx: float) -> void:
	for k in d.keys():
		var v = d[k]
		if v is Vector2:
			d[k] = v + Vector2(dx, 0.0)
		elif v is PackedVector2Array:
			var pv: PackedVector2Array = v
			for i in pv.size(): pv[i] = pv[i] + Vector2(dx, 0.0)
			d[k] = pv
		elif v is Array:
			var a: Array = v
			for i in a.size():
				if a[i] is Vector2: a[i] = (a[i] as Vector2) + Vector2(dx, 0.0)


func _nearest_open(c: Vector2i) -> Vector2i:
	if _grid[c.y * _gw + c.x] == 1:
		return c
	for r in range(1, 12):
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				if absi(di) != r and absi(dj) != r: continue
				var q := Vector2i(c.x + di, c.y + dj)
				if q.x < 0 or q.y < 0 or q.x >= _gw or q.y >= _gh: continue
				if _grid[q.y * _gw + q.x] == 1: return q
	return c


## A sea route between two ports' roads: A* over the routing grid, then pulled taut where the water is clear.
## Stage 1.51: whether two ports' berths lie on the same body of water on the routing grid ("sea" in ports.json, from
## tools/terrain/build_terrain.py). The grid does not wrap at the seam, so ports either side of it are not.
func same_sea(a: Dictionary, b: Dictionary) -> bool:
	return not a.has("sea") or not b.has("sea") or int(a.sea) == int(b.sea)


## At once (see Voyage.Way, which does it a piece at a time).
func route_path(a_id: String, b_id: String, offshore := false) -> PackedVector2Array:
	var w := Voyage.Way.new(self, a_id, b_id, offshore)
	while not w.done: w.step(true)
	return w.path


## The turning points of a route with a good offing: well clear of the ports' waters (beyond the patrols' watch). [] where there is no such water on the way.
func _turns(plain: PackedVector2Array, total: float) -> Array:
	var turns: Array = []
	if total < 700.0: return turns
	var n_turns := 2 if total > 2200.0 else 1
	for t in n_turns:
		# a point part-way along the ordinary route, pushed out to sea across it
		var at := _point_along(plain, total * float(t + 1) / (n_turns + 1))
		var p: Vector2 = at[0]
		var perp := Vector2(-(at[1] as Vector2).y, (at[1] as Vector2).x)
		# which side is the sea: the one further from land
		var side := 1.0
		var c1 := _cell_of(p + perp * 200.0)
		var c2 := _cell_of(p - perp * 200.0)
		if _coast[c2.y * _gw + c2.x] > _coast[c1.y * _gw + c1.x]:
			side = -1.0
		for off: float in [250.0, 400.0, 550.0, 700.0, 850.0, 1000.0, 1250.0, 1500.0]:
			var c := p + perp * side * off
			var cell := _cell_of(c)
			var k := cell.y * _gw + cell.x
			if _grid[k] != 1 or _coast[k] < 5.0: continue
			if _patrolled_dist(c) < OFFING_PORT_DIST: continue
			turns.append(c)
			break
	return turns


## Another processor may be searching the coarse grid or the offshore one (Voyage.Leg): nobody else touches them till it has done.
var _grid_task := -1
func _grid_free() -> void:
	if _grid_task >= 0: WorkerThreadPool.wait_for_task_completion(_grid_task)
	_grid_task = -1


## Distance to the nearest port that keeps a patrol (villages and corsair havens don't).
func _patrolled_dist(p: Vector2) -> float:
	if _guarded.is_empty():
		for r in _port_roads:
			var port := World.port_by_id(r[0])
			if port.get("kind", "") == "village" or int(LAIRS.get(r[0], 0)) >= 3: continue
			_guarded.append(r[1])
	var best := INF
	for q: Vector2 in _guarded: best = minf(best, q.distance_squared_to(p))
	return sqrt(best)
var _guarded := PackedVector2Array()


func _path_len(p: PackedVector2Array) -> float:
	var d := 0.0
	for k in range(1, p.size()): d += p[k - 1].distance_to(p[k])
	return d


## [point, direction] at distance `d` along a path.
func _point_along(p: PackedVector2Array, d: float) -> Array:
	for k in range(1, p.size()):
		var seg := p[k - 1].distance_to(p[k])
		if d <= seg or k == p.size() - 1:
			var dir := (p[k] - p[k - 1]).normalized()
			return [p[k - 1] + dir * minf(d, seg), dir]
		d -= seg
	return [p[0], Vector2.RIGHT]


func _leg(a: Vector2, b: Vector2, offing: float) -> PackedVector2Array:
	var cells := _astar(_nearest_open(_cell_of(a)), _nearest_open(_cell_of(b)), offing)
	if cells.is_empty():
		return PackedVector2Array()
	var pts := PackedVector2Array([a])
	for c in cells: pts.append(_cell_pos(c.x, c.y))
	pts.append(b)
	return _smooth(_unwrap_path(pts, a))


var astar_calls := 0
var astar_ms := 0.0
func _astar(start: Vector2i, goal: Vector2i, offing := 0.0) -> Array:
	astar_calls += 1
	var t0 := Time.get_ticks_usec()
	var r := _astar_native(start, goal, offing)
	astar_ms += (Time.get_ticks_usec() - t0) / 1000.0
	return r


## Stage 1.22: Godot's own AStarGrid2D (native code) over the routing grid — the GDScript search below took ~35 ms a
## route on the bigger map. Two grids: plain, and one where water near the coast costs more (offshore routes).
var _ag: AStarGrid2D
var _ag_off: AStarGrid2D

func _make_astar(offing: float) -> AStarGrid2D:
	var ag := AStarGrid2D.new()
	ag.region = Rect2i(0, 0, _gw, _gh)
	ag.cell_size = Vector2(1, 1)
	ag.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	ag.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	ag.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	ag.update()
	# Stage 1.36: the land as runs of solid cells, found natively a row at a time (a script loop over every cell of the
	# bigger map took over a second)
	for j in _gh:
		var row_bytes := _grid.slice(j * _gw, (j + 1) * _gw)
		var i := row_bytes.find(0)
		while i >= 0:
			var e := row_bytes.find(1, i)
			if e < 0: e = _gw
			ag.fill_solid_region(Rect2i(i, j, e - i, 1), true)
			i = row_bytes.find(0, e) if e < _gw else -1
	if offing <= 0.0:
		return ag
	# Stage 1.36: only the open cells near land carry a weight; the terrain builder lists them as runs
	if FileAccess.file_exists("res://data/route_band.dat"):
		var runs := FileAccess.get_file_as_bytes("res://data/route_band.dat").to_int32_array()
		for r in range(0, runs.size(), 2):
			var k0 := runs[r]
			for k in range(k0, k0 + runs[r + 1]):
				var w := 1.0 + offing * maxf(0.0, 1.0 - _coast[k] / OFFING_CELLS)
				if w > 1.0001:
					ag.set_point_weight_scale(Vector2i(k % _gw, k / _gw), w)
		return ag
	for j in _gh:
		var row := j * _gw
		for i in _gw:
			if _grid[row + i] == 0:
				continue
			elif offing > 0.0:
				var w := 1.0 + offing * maxf(0.0, 1.0 - _coast[row + i] / OFFING_CELLS)
				if w > 1.0001:
					ag.set_point_weight_scale(Vector2i(i, j), w)
	return ag


func _astar_native(start: Vector2i, goal: Vector2i, offing: float) -> Array:
	if offing > 0.0 and absf(offing - OFFING_WEIGHT) > 0.001:
		return _astar_impl(start, goal, offing)
	# Stage 1.34: long voyages (down the African coasts, round the Cape) are found on the coarse grid first -- a full
	# search of the fine grid took a third of a second -- and joined to the ports by short searches on the fine grid
	if offing == 0.0 and maxi(absi(start.x - goal.x), absi(start.y - goal.y)) > LONG_ROUTE_CELLS:
		_grid_free()
		var lr := _astar_long(start, goal)
		if not lr.is_empty():
			return lr
	var ag: AStarGrid2D
	if offing > 0.0:
		_grid_free()
		if _ag_off == null: _ag_off = _make_astar(OFFING_WEIGHT)
		ag = _ag_off
	else:
		if _ag == null: _ag = _make_astar(0.0)
		ag = _ag
	if not ag.is_in_boundsv(start) or not ag.is_in_boundsv(goal) or ag.is_point_solid(start) or ag.is_point_solid(goal):
		return []
	return Array(ag.get_id_path(start, goal))


const LONG_ROUTE_CELLS := 240      # routes longer than this (100 m cells, ~24 km) use the coarse grid
var _cg := PackedByteArray()       # coarse routing grid (data/route_coarse.dat): 1 = every fine cell in it is open
var _cgw := 0
var _cgh := 0
var _cblock := 4
var _agc: AStarGrid2D


func _load_coarse_route() -> bool:
	if not _cg.is_empty():
		return true
	if not FileAccess.file_exists("res://data/route_coarse.dat"):
		return false
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
	if not meta.has("coarse_width") or int(meta.width) != _gw or int(meta.height) != _gh:
		return false
	_cgw = int(meta.coarse_width)
	_cgh = int(meta.coarse_height)
	_cblock = int(meta.coarse_block)
	_cg = FileAccess.get_file_as_bytes("res://data/route_coarse.dat")
	_agc = AStarGrid2D.new()
	_agc.region = Rect2i(0, 0, _cgw, _cgh)
	_agc.cell_size = Vector2(1, 1)
	_agc.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_agc.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_agc.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_agc.update()
	for j in _cgh:
		for i in _cgw:
			if _cg[j * _cgw + i] != 1:
				_agc.set_point_solid(Vector2i(i, j), true)
	return true


## The nearest open coarse cell to a fine cell (searching outward a few rings), or (-1, -1).
func _coarse_open_near(c: Vector2i) -> Vector2i:
	var cc := Vector2i(c.x / _cblock, c.y / _cblock)
	for r in range(0, 6):
		var best := Vector2i(-1, -1)
		var bd := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r: continue
				var q := cc + Vector2i(dx, dy)
				if q.x < 0 or q.y < 0 or q.x >= _cgw or q.y >= _cgh or _cg[q.y * _cgw + q.x] != 1: continue
				var d := Vector2(q * _cblock).distance_squared_to(Vector2(c))
				if d < bd:
					bd = d
					best = q
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func _astar_long(start: Vector2i, goal: Vector2i) -> Array:
	if not _load_coarse_route():
		return []
	if _ag == null: _ag = _make_astar(0.0)
	var cs := _coarse_open_near(start)
	var ce := _coarse_open_near(goal)
	if cs.x < 0 or ce.x < 0:
		return []
	var mid := _agc.get_id_path(cs, ce)
	if mid.is_empty():
		return []                      # (no way through on the coarse grid: the caller searches the fine grid)
	# Stage 1.44: a coarse cell is open where any of its fine cells is (so narrow straits stay open), so the coarse path
	# is only a guide: every LONG_STRIDE coarse cells a waypoint on open fine water, joined by short fine searches
	var half := Vector2i(_cblock / 2, _cblock / 2)
	var out: Array = [start]
	var at := start
	var k := LONG_STRIDE
	while true:
		var last := k >= mid.size() - 1
		var wp := goal if last else _nearest_open(mid[k] * _cblock + half)
		if wp != at:
			var seg := Array(_ag.get_id_path(at, wp))
			if seg.is_empty():
				return []
			out.append_array(seg.slice(1))
			at = wp
		if last:
			break
		k = mini(k + LONG_STRIDE, mid.size() - 1)
	return out
const LONG_STRIDE := 16             # coarse cells (400 m) between the waypoints of a long voyage


func _astar_impl(start: Vector2i, goal: Vector2i, offing := 0.0) -> Array:
	var n := _gw * _gh
	var g := PackedFloat32Array()
	g.resize(n)
	g.fill(1e20)
	var came := PackedInt32Array()
	came.resize(n)
	came.fill(-1)
	var closed := PackedByteArray()
	closed.resize(n)
	var si := start.y * _gw + start.x
	var gi := goal.y * _gw + goal.x
	g[si] = 0.0
	var heap: Array = [[_h(start, goal), si]]
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	while not heap.is_empty():
		var top: Array = _heap_pop(heap)
		var ci: int = top[1]
		if ci == gi:
			break
		if closed[ci] == 1: continue
		closed[ci] = 1
		var cx := ci % _gw
		var cy := ci / _gw
		for d: Vector2i in dirs:
			var nx := cx + d.x
			var ny := cy + d.y
			if nx < 0 or ny < 0 or nx >= _gw or ny >= _gh: continue
			var ni := ny * _gw + nx
			if _grid[ni] == 0 or closed[ni] == 1: continue
			if d.x != 0 and d.y != 0 and (_grid[cy * _gw + nx] == 0 or _grid[ny * _gw + cx] == 0): continue
			var step := 1.4142 if d.x != 0 and d.y != 0 else 1.0
			if offing > 0.0:
				step *= 1.0 + offing * maxf(0.0, 1.0 - _coast[ni] / OFFING_CELLS)
			var ng := g[ci] + step
			if ng < g[ni]:
				g[ni] = ng
				came[ni] = ci
				_heap_push(heap, [ng + _h(Vector2i(nx, ny), goal), ni])
	if came[gi] == -1 and gi != si:
		return []
	var out: Array = []
	var c := gi
	while c != -1:
		out.push_front(Vector2i(c % _gw, c / _gw))
		c = came[c]
	return out


func _h(a: Vector2i, b: Vector2i) -> float:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return float(maxi(dx, dy)) + 0.4142 * float(mini(dx, dy))


func _heap_push(h: Array, item: Array) -> void:
	h.append(item)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if float(h[p][0]) <= float(item[0]): break
		h[i] = h[p]
		i = p
	h[i] = item


func _heap_pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if h.is_empty():
		return top
	var i := 0
	var n := h.size()
	while true:
		var l := i * 2 + 1
		if l >= n: break
		var r := l + 1
		var m := l if r >= n or float(h[l][0]) <= float(h[r][0]) else r
		if float(h[m][0]) >= float(last[0]): break
		h[i] = h[m]
		i = m
	h[i] = last
	return top


func _clear_line(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var perp := (b - a).normalized().orthogonal() * 15.0
	# Stage 1.44: walked a routing cell (100 m) at a time; only where the cell lies within CLEAR_CELLS of a blocked cell
	# (land or shoal) are the heights sampled every 12 m -- on the doubled map, sampling the whole of every long
	# open-sea leg made the merchants' start three times slower
	var n := int(d / CELL) + 1
	for s in n:
		var p0 := a.lerp(b, float(s) / n)
		var c := _cell_of(p0)
		if c.x < 0 or c.y < 0 or c.x >= _gw or c.y >= _gh:
			return false
		if not _coast.is_empty() and _coast[c.y * _gw + c.x] >= CLEAR_CELLS:
			continue
		var p1 := a.lerp(b, float(s + 1) / n)
		var steps := int(p0.distance_to(p1) / 12.0) + 1
		for k in steps + 1:
			var p := p0.lerp(p1, float(k) / steps)
			if World.height_at(p.x, p.y) > -1.8 or World.height_at(p.x + perp.x, p.y + perp.y) > -1.4 or World.height_at(p.x - perp.x, p.y - perp.y) > -1.4:
				return false
	return true
const CLEAR_CELLS := 2              # cells from the nearest blocked cell beyond which open water needs no closer look
# a cell is open water if these points round its centre are all deeper than 1.6 m (Stage 1.44: nine, for 100 m cells;
# tools/terrain/build_terrain.py uses the same rule)
const OPEN_SAMPLES := [Vector2.ZERO, Vector2(14, 0), Vector2(-14, 0), Vector2(0, 14), Vector2(0, -14),
	Vector2(32, 32), Vector2(-32, 32), Vector2(32, -32), Vector2(-32, -32)]


func _smooth(pts: PackedVector2Array) -> PackedVector2Array:
	# Stage 1.22: galloping search for the furthest point in clear sight (doubling, then halving), instead of
	# trying every point back from the end — long northern routes made that the slowest part of starting up
	var out := PackedVector2Array([pts[0]])
	var i := 0
	while i < pts.size() - 1:
		i = _far_as_seen(pts, i)
		out.append(pts[i])
	return out


## The furthest point of them that can be sailed to in a straight line from the i-th.
func _far_as_seen(pts: PackedVector2Array, i: int) -> int:
	var last := pts.size() - 1
	var lo := i + 1
	var hi := -1
	var step := 2
	while true:
		var j := mini(i + step, last)
		if _clear_line(pts[i], pts[j]):
			lo = j
			if j == last: break
			step *= 2
		else:
			hi = j
			break
	if hi != -1:
		while hi - lo > 1:
			var mid := (lo + hi) / 2
			if _clear_line(pts[i], pts[mid]): lo = mid
			else: hi = mid
	return lo


# ------------------------------------------------------------------ pirates and coastal patrols
## Lairs: the port each corsair haunt lies off, and the seaward direction from it.
func _find_lairs() -> void:
	_lairs.clear()
	_port_roads.clear()
	for p in World.ports:
		_port_roads.append([p.id, roads(p)])
	for pid in LAIRS:
		var p := World.port_by_id(pid)
		if p.is_empty(): continue
		var out := (Vector2(p.dock[0], p.dock[1]) - Vector2(p.town[0], p.town[1])).normalized()
		_lairs.append([pid, roads(p), out, int(LAIRS[pid])])
	for id: String in Lairs.L:                                    # (Stage 2.39: and those that some lair's own people haunt)
		for pid: String in Lairs.L[id].haunts:
			var p := World.port_by_id(pid)
			if p.is_empty(): continue
			_lairs.append([pid, roads(p), (Vector2(p.dock[0], p.dock[1]) - Vector2(p.town[0], p.town[1])).normalized(), int(Lairs.L[id].haunts[pid]), id])


## Distance from a point to the nearest port's roads (the middle of its safe zone).
func coast_dist(p: Vector2) -> float:
	var best := INF
	for r in _port_roads:
		best = minf(best, (r[1] as Vector2).distance_to(p))
	return best


func in_safe_zone(p: Vector2) -> bool:
	return coast_dist(p) < SAFE_RADIUS


func _tier_of(f: Dictionary) -> int:
	return int(PIRATE_KINDS[f.kind].tier) if f.role == "pirate" else 0


## A haunt off a lair port: open water out to sea at the tier's distance from every port.
func _offshore_point(lair: Array, tier: int) -> Vector2:
	var band: Array = TIER_OFFSHORE[tier]
	var best := Vector2.INF
	var best_d := -1.0
	for attempt in 40:
		var out: Vector2 = (lair[2] as Vector2).rotated(_rng.randf_range(-1.3, 1.3))
		var p: Vector2 = (lair[1] as Vector2) + out * _rng.randf_range(float(band[0]), float(band[1]) + 300.0)
		var cell := _cell_of(p)
		if _grid[cell.y * _gw + cell.x] != 1 or World.height_at(p.x, p.y) > -4.0: continue
		var cd := coast_dist(p)
		if cd >= float(band[0]):
			return p
		if cd > best_d:
			best_d = cd
			best = p
	if best != Vector2.INF:
		return best
	return _sea_point_near(lair[1], 600.0)


## Open water for a pirate of `tier`: near `c`, at least the tier's distance out from every port.
func _pirate_water(c: Vector2, radius: float, tier: int) -> Vector2:
	var min_d: float = TIER_OFFSHORE[tier][0]
	for attempt in 40:
		var p := _sea_point_near(c, radius)
		if coast_dist(p) >= min_d:
			return p
	return _sea_point_near(c, radius)


func _pick_pirate_kind() -> String:
	var total := 0
	for k in PIRATE_KINDS: total += int(PIRATE_KINDS[k].weight)
	var r := _rng.randi_range(1, total)
	for k in PIRATE_KINDS:
		r -= int(PIRATE_KINDS[k].weight)
		if r <= 0: return k
	return "skiff"


## Stage 1.60: a pirate fleet whose ships would start on land is not used -- it is drawn again (another haunt, another
## spot), up to PIRATE_SPAWN_TRIES times; failing that, none now (a respawn is queued in its place).
func _new_pirate_fleet(kind := "", from_home := false) -> Dictionary:
	for attempt in PIRATE_SPAWN_TRIES:
		var f := _make_pirate_fleet(kind, from_home)
		if f.is_empty():
			return f
		if _aground(f).is_empty():
			return f
		land_log.pirates_redrawn = int(land_log.get("pirates_redrawn", 0)) + 1
	_respawn.append([_rng.randf_range(20.0, 60.0), "pirate"])
	return {}


## from_home (Stage 2.39): she puts to sea from her lair, not from out of nowhere on her hunting ground.
func _make_pirate_fleet(kind := "", from_home := false) -> Dictionary:
	if _lairs.is_empty():
		return {}
	if kind == "":
		kind = _pick_pirate_kind()
	var tier := int(PIRATE_KINDS[kind].tier)
	# a haunt out of the player's sight, as far out to sea as the fleet's strength demands
	var lair: Array = []
	var centre := Vector2.ZERO
	for attempt in 12:
		var lt := 0
		for l in _lairs: lt += int(l[3])
		var q := _rng.randi_range(1, lt)
		for l in _lairs:
			q -= int(l[3])
			if q <= 0:
				lair = l
				break
		centre = _offshore_point(lair, tier)
		if player == null or not is_instance_valid(player) or centre.distance_to(Vector2(player.position.x, player.position.z)) > 1500.0:
			break
	var base: String = lair[4] if lair.size() > 4 else Lairs.home_of(centre)
	var own: Dictionary = Lairs.L[base].ships if base != "" else {}
	var types: Array = (PIRATE_KINDS[kind].ships as Array).map(func(t: String) -> String: return own.get(t, t))
	types.sort_custom(func(a: String, b: String) -> bool: return float(World.ships[a].tons) > float(World.ships[b].tons))
	var ships: Array = []
	for t in types:
		var sh := _new_ship(t)
		sh.crew = roundf(float(World.ships[t].crew_max) * _rng.randf_range(0.7, 1.0))
		sh.mix = CrewTypes.make_mix(int(sh.crew), "pirate_strong" if int(PIRATE_KINDS[kind].tier) >= 2 else "pirate", _rng)
		ships.append(sh)
	var f := {"id": _next_id, "kind": kind, "nation": "Corsairs", "from": lair[0], "to": lair[0], "path": PackedVector2Array([centre, centre]),
		"seg": 1, "state": "sail", "wait": 0.0, "trail": [], "ships": ships, "scatter": 0.0, "blocked": 0.0, "stuck": 0.0,
		"detours": 0, "role": "pirate", "foes": {}, "mode": "prowl", "target": null, "lair": centre, "think": _rng.randf(),
		"rest": 30.0, "hunt_t": 0.0, "orbit": 1.0 if _rng.randf() < 0.5 else -1.0, "bounty": bool(PIRATE_KINDS[kind].get("bounty", false)),
		"base": base, "booty": {}, "cruise": 0.0 if from_home else _rng.randf_range(0.0, Lairs.CRUISE * 0.8)}
	if not own.is_empty(): f.label = "Corsair %s%s" % [String(World.ships[types[0]].name).to_lower(), "" if types.size() == 1 else " and consort" if types.size() == 2 else " squadron"]
	_next_id += 1
	if from_home and base != "": _place_line(f, Lairs.L[base].roads, float(Lairs.L[base].face))
	else: _place_line(f, centre, _rng.randf_range(-PI, PI))
	_patrol(f)
	return f


func _sea_point_near(c: Vector2, radius: float) -> Vector2:
	for attempt in 30:
		var p := c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, radius)
		var cell := _cell_of(p)
		if _grid[cell.y * _gw + cell.x] == 1 and World.height_at(p.x, p.y) < -4.0:
			return p
	# inland, or on a shoal: widen the search, in rings, for an open cell over deep water (Stage 1.43: the nearest open
	# routing cell alone could lie on the shore -- a patrol off Hamburg, its round reaching inland into Schleswig, was
	# spawned on the coast of Kiel Bay and never got off it)
	var c0 := _cell_of(c)
	for r in range(0, 120, 2):
		for k in (1 if r == 0 else 16):
			var q := c0 + Vector2i(Vector2.from_angle(k * TAU / 16.0) * r)
			if q.x >= 0 and q.y >= 0 and q.x < _gw and q.y < _gh and _grid[q.y * _gw + q.x] == 1:
				var cp := _cell_pos(q.x, q.y)
				if World.height_at(cp.x, cp.y) < -4.0:
					return cp
	var cc := _nearest_open(c0)
	return _cell_pos(cc.x, cc.y)


## Stage 1.60: the indices of a fleet's ships (not sinking) that stand on land.
func _aground(f: Dictionary) -> Array:
	var out: Array = []
	for i in (f.ships as Array).size():
		var s: Dictionary = f.ships[i]
		if s.state == "sinking": continue
		if World.height_at(s.pos.x, s.pos.y) > LAND_H:
			out.append(i)
	return out


## Safe water near `p`: an open routing cell over deep water (the nearest, searching outward).
func _safe_water(p: Vector2) -> Vector2:
	return _sea_point_near(p, 40.0)


## Stage 1.60: a fleet with ships on land. `spawn`: it has just been made (a pirate fleet is then always scrapped).
func _land_watch(f: Dictionary, spawn: bool) -> void:
	if f.get("remove", false):
		return
	var bad := _aground(f)
	if bad.is_empty():
		return
	if f.role == "pirate":
		var seen := false
		if not spawn and player and is_instance_valid(player):
			var pp := Vector2(player.position.x, player.position.z)
			seen = lead_pos(f).distance_to(pp) < Settings.view("ships") + 200.0
		if not seen:
			f.remove = true
			_respawn.append([_rng.randf_range(20.0, 60.0), "pirate"])
			land_log.pirates_scrapped = int(land_log.get("pirates_scrapped", 0)) + 1
			if OS.has_environment("TW_DIAG"): print("LANDWATCH scrapped pirates %s %d at %s" % [f.kind, f.id, lead_pos(f)])
			return
	# float her off: the flagship into the nearest safe water, the rest on station behind her (or beside her)
	var key := "merchants_floated" if f.role == "trade" else String(f.role) + "_floated"
	land_log[key] = int(land_log.get(key, 0)) + bad.size()
	if OS.has_environment("TW_DIAG"): print("LANDWATCH floated %s %s %d (%d ships) at %s state %s" % [f.role, f.kind, f.id, bad.size(), lead_pos(f), f.state])
	var lead: Dictionary = f.ships[0]
	if 0 in bad:
		lead.pos = _safe_water(lead.pos)
		lead.speed = 0.0
		if f.state == "sail":
			f.trail = [lead.pos]
			# carry on from here: a fresh leg to the next point of the route
			if f.role == "pirate" or f.role == "patrol":
				_patrol(f)
			elif f.role == "trade" and f.seg < (f.path as PackedVector2Array).size():
				var path: PackedVector2Array = f.path
				path[f.seg - 1] = lead.pos
				f.path = path
				_splice_leg(f)
	for i in bad:
		if i == 0: continue
		var s: Dictionary = f.ships[i]
		var q: Vector2 = (_slot(f, i)[0]) if f.state == "sail" else (s.get("anchor", s.pos) as Vector2)
		if World.height_at(q.x, q.y) > LAND_H - 1.0:
			q = _safe_water(lead.pos + Vector2.from_angle(_rng.randf() * TAU) * (float(s.L) + 20.0))
		s.pos = q
		s.speed = 0.0
		if s.state == "anchor" or f.state == "port":
			s.anchor = q
	for i in bad:
		var s: Dictionary = f.ships[i]
		s.stall = 0.0
		s.avoid_t = 0.0
		s.blocker = ""


## A fresh beat: pirates across their hunting ground (kept as far out as their tier demands), patrols on their
## round off the home port, reinforcements back to the roads they came from.
func _patrol(f: Dictionary) -> void:
	var lead: Dictionary = f.ships[0]
	var pos: Vector2 = lead.pos
	var goal: Vector2
	# Stage 2.39: there may be something else to be done first
	var way := PackedVector2Array()
	if f.has("word"):                                      # (word to be brought to a port)
		if f.get("haven", "") != "" and pos.distance_to(roads(World.port_by_id(f.haven))) < 200.0:
			Renown.deliver(f, f.haven)
			f.erase("haven")
		else: way = Renown.way_to_tell(f)
	elif f.has("venture"): way = Captains.next_way(f)
	if way.is_empty() and (f.role == "pirate" or f.has("venture")) and not f.has("word"): way = Lairs.errand(f)
	if way.size() >= 2:
		f.path = way
		f.seg = 1
		f.trail = [pos]
		f.stuck = 0.0
		return
	if f.role == "patrol":
		var home: Vector2 = f.home
		if f.get("reinforce", false):
			goal = home
		else:
			# the next point of a ring round the roads
			f.leg = int(f.get("leg", 0)) + 1
			var a := float(f.leg) * TAU / 5.0 + float(f.id)
			goal = _sea_point_near(home + Vector2.from_angle(a) * (Captains.ROUND if f.has("venture") else PATROL_RADIUS), 120.0)
	else:
		goal = _lurk_point(f)
		for attempt in 4:
			if goal.distance_to(pos) >= 300.0: break
			goal = _pirate_water(f.lair, 700.0, _tier_of(f))
	f.replans = int(f.get("replans", 0)) + 1
	if f.role == "pirate" and f.get("abstract", false) and ready_done:          # (Stage 2.85: out of sight there is no hurry: she lies to till her way is worked out, a piece at a time)
		var b := Voyage.Beat.new(self, f, goal)
		f.beat = b
		_plans.append(b)
		f.path = PackedVector2Array([pos])
		f.seg = 1
		f.trail = [pos]
		f.stuck = 0.0
		return
	f.erase("beat")
	var cells := _astar(_nearest_open(_cell_of(pos)), _nearest_open(_cell_of(goal)))
	var pts := PackedVector2Array([pos])
	for c in cells: pts.append(_cell_pos(c.x, c.y))
	pts.append(goal)
	f.path = _smooth(pts) if pts.size() > 2 else pts
	f.seg = 1
	f.trail = [pos]
	f.stuck = 0.0


## Where a corsair beats next: often out on a sea lane near its haunt, somewhere ahead of a merchant fleet that is
## passing (out of every safe zone, at the tier's distance from the coast); otherwise anywhere on its ground.
func _lurk_point(f: Dictionary) -> Vector2:
	var tier := _tier_of(f)
	# a lone barca will lie in wait closer in (still clear of the roads); the rest keep their distance
	var min_d: float = HARBOUR_RADIUS + 200.0 if tier == 0 else float(TIER_OFFSHORE[tier][0])
	if _rng.randf() < 0.7:
		var cands: Array = []
		var mine := power_of(_units_of_fleet(f))
		for o: Dictionary in _traders:
			if o.state != "sail" or o.has("smuggler"): continue
			# (Stage 2.85: whether she passes near at all, first)
			var by: Array = []
			var path: PackedVector2Array = o.path
			for k in range(int(o.seg), path.size()): if path[k].distance_squared_to(f.lair) < 1800.0 * 1800.0: by.append(path[k])
			if by.is_empty(): continue
			# only the lanes of ships we could take
			var theirs := _units_of_fleet(o)
			var odds := mine / maxf(1.0, power_of(theirs))
			if odds < ENGAGE_RATIO and not (theirs.size() == 1 and odds >= LONE_RATIO): continue
			for q: Vector2 in by: if coast_dist(q) >= min_d: cands.append(q)
		if not cands.is_empty():
			var q2: Vector2 = cands[_rng.randi() % cands.size()]
			return _pirate_water(q2, 150.0, tier)
	return _pirate_water(f.lair, 700.0, tier)


## When the leader goes down, the next ship still afloat takes the lead (sinking ships drop to the back).
## Stage 1.45: the flagship eases off while any of her consorts is well astern of station (not in action): at full pace
## with all in place, down to REGROUP_SLOW of it with one REGROUP_WAIT + 500 m off.
func _wait_for(f: Dictionary) -> float:
	if float(f.get("engaged", 0.0)) > 0.0:
		return 1.0
	var worst := 0.0
	for k in range(1, (f.ships as Array).size()):
		var o: Dictionary = f.ships[k]
		if o.state == "sail":
			worst = maxf(worst, float(o.get("station_d", 0.0)))
	return lerpf(1.0, REGROUP_SLOW, clampf((worst - REGROUP_WAIT) / 500.0, 0.0, 1.0))


## Stage 1.45: the fallback for a ship that has lost her place in the fleet (not in action). Far from her station and
## not closing on it, she is adrift: after ADRIFT_REPLAN she plans a fresh path there; after ADRIFT_REJOIN -- or at
## once if she is more than REJOIN_FAR off -- she is put back on station, if neither she nor her station is in the
## player's sight; after ADRIFT_GIVEUP she is put back regardless. True when she was moved.
var rejoins := 0
func _adrift(f: Dictionary, s: Dictionary, slot: Vector2, slot_heading: float, d: float, lead_speed: float, dt: float) -> bool:
	s.station_d = d
	var engaged: bool = float(f.get("engaged", 0.0)) > 0.0 or (f.role == "escort" and player_engaged > 0.0) or s.get("held", false)
	if engaged or d < ADRIFT_FAR:
		s.adrift = 0.0
		s.best_d = d
		s.replanned = false
		return false
	if d < float(s.get("best_d", INF)) - 20.0:
		s.best_d = d                       # closing on her station: not adrift
		s.adrift = 0.0
		s.replanned = false
	else:
		s.adrift = float(s.get("adrift", 0.0)) + dt
	var hidden := _out_of_sight(s.pos) and _out_of_sight(slot)
	if (hidden and (d > REJOIN_FAR or float(s.adrift) > ADRIFT_REJOIN)) or float(s.adrift) > ADRIFT_GIVEUP:
		if World.height_at(slot.x, slot.y) < -2.5:
			s.pos = slot
			s.heading = slot_heading
			s.speed = lead_speed
			s.nav = PackedVector2Array()
			s.adrift = 0.0
			s.best_d = 0.0
			s.station_d = 0.0
			s.replanned = false
			rejoins += 1
			return true
	if float(s.adrift) > ADRIFT_REPLAN and not s.get("replanned", false):
		s.nav = PackedVector2Array()        # _nav plans afresh at its next call
		s.nav_t = 0.0
		s.replanned = true
	return false


func _out_of_sight(p: Vector2) -> bool:
	if player == null or not is_instance_valid(player):
		return true
	return Vector2(player.position.x, player.position.z).distance_to(p) > REJOIN_HIDDEN


func _hand_over_lead(f: Dictionary) -> void:
	var ships: Array = f.ships
	if ships.size() < 2 or (ships[0] as Dictionary).state != "sinking":
		return
	var alive: Array = []
	var dead: Array = []
	for s in ships:
		(dead if s.state == "sinking" else alive).append(s)
	if alive.is_empty():
		return
	f.ships = alive + dead
	f.trail = [(alive[0] as Dictionary).pos]
	f.scatter = 15.0


## Fighting strength: firepower and fighting men against hull to soak up the blows (a Lanchester-style product).
## Merchant crews are thin; corsairs and patrols are fully manned.
static func power_of(units: Array) -> float:
	var fire := 0.0
	var hp := 0.0
	for u in units:
		fire += float(u.guns) + float(u.crew) / 8.0
		hp += maxf(0.0, float(u.hp))
	return fire * hp


## How dangerous a ship looks in a fight. A merchantman's few guns are poorly served by a thin crew of sailors,
## so it counts for less than its gun deck suggests (MERCHANT_GUNNERY); corsairs and patrols are fully manned.
func _unit_from_stats(st: Dictionary, role: String, hp: float, crew := -1.0) -> Dictionary:
	if role == "trade":
		return {"guns": float(st.cannons) * MERCHANT_GUNNERY, "crew": crew if crew >= 0.0 else float(st.crew_min) + (float(st.crew_max) - float(st.crew_min)) * 0.25, "hp": hp}
	return {"guns": float(st.cannons), "crew": crew if crew >= 0.0 else float(st.crew_max), "hp": hp}


## Where the first of a fleet's ships still afloat lies (INF if none).
func _afloat_pos(f: Dictionary) -> Vector2:
	for s in f.ships:
		if s.state != "sinking": return s.pos
	return Vector2.INF


func _units_of_fleet(f: Dictionary) -> Array:
	var out: Array = []
	for s in f.ships:
		if s.state == "sinking": continue
		var hands := float(s.get("crew", -1.0))
		if hands >= 0.0 and s.has("mix"):
			hands *= float(CrewTypes.mix_factors(s.mix).fight)      # corsairs and veterans count for more in a fight
		var u := _unit_from_stats(World.ships[s.type], "patrol" if s.get("escort", false) else f.get("role", "trade"), float(s.hp), hands)
		u.merge({"pos": s.pos, "heading": float(s.heading), "speed": float(s.speed), "L": float(s.L), "ref": s})
		out.append(u)
	return out


func _player_units() -> Array:
	if player == null or not is_instance_valid(player) or player.wrecked or player.docked:
		return []
	var st: Dictionary = player.stats
	return [{"guns": float(Guns.count(ShipFittings.of(-1))), "crew": float(player.crew_count) * float(CrewTypes.mix_factors(player.crew_mix).fight),
		"hp": float(player.hp), "pos": Vector2(player.position.x, player.position.z), "heading": float(player.heading),
		"speed": float(player.speed), "L": float(player.length), "ref": player}]


## The ships of a target that are still afloat and at sea: "player" or a fleet id.
func _prey(target) -> Array:
	if target == null:
		return []
	if target is String:
		return _player_units()
	var tf := fleet_by_id(int(target))
	if tf.is_empty() or tf.state == "port":
		return []
	return _units_of_fleet(tf)


func _target_name(target) -> String:
	if target == null: return "?"
	if target is String: return "you"
	var tf := fleet_by_id(int(target))
	if tf.is_empty(): return "?"
	return short_name(tf).to_lower()


## The odds a fleet sees: our strength over theirs.
func pirate_odds(f: Dictionary, prey: Array) -> float:
	var them := power_of(prey)
	if them <= 0.0:
		return INF
	return power_of(_units_of_fleet(f)) / them


func _nearest(units: Array, to: Vector2) -> float:
	var near := INF
	for u in units: near = minf(near, (u.pos as Vector2).distance_to(to))
	return near


## Once a second: look about, choose prey, decide when to close and when to give up the chase.
func _pirate_think(f: Dictionary, delta: float) -> void:
	f.rest = maxf(0.0, float(f.rest) - delta)
	f.hunt_t = float(f.hunt_t) + delta
	f.think = float(f.think) - delta
	if float(f.think) > 0.0:
		return
	f.think = 1.0
	f.cruise = float(f.get("cruise", 0.0)) + 1.0
	f.linger = maxf(0.0, float(f.get("linger", 0.0)) - 1.0)
	var me := _units_of_fleet(f)
	if me.is_empty():
		return
	var lead: Vector2 = (me[0].pos as Vector2)
	var tier := _tier_of(f)
	match String(f.mode):
		"prowl":
			# something stronger coming for us (a patrol, or a ship that outclasses us closing in): run
			var threat = _threat(f, lead)
			if threat != null:
				_flee(f, threat)
				return
			# attacked by someone we can take on: turn and fight
			for key in (f.foes as Dictionary):
				if key is int and not _prey(key).is_empty():
					_start(f, key, "fight")
					return
			if float(f.rest) > 0.0:
				return
			var best = null
			var best_score := 0.0
			var cands: Array = []
			if not _player_units().is_empty():
				cands.append(["player", _player_units()])
			for o in _traders:
				if o.state != "sail" or o.has("smuggler"): continue
				if (o.ships[0].pos as Vector2).distance_squared_to(lead) > SIGHT * SIGHT: continue
				cands.append([o.id, _units_of_fleet(o)])
			var avoid: Dictionary = f.get("avoid", {})
			for k in avoid.keys():
				avoid[k] = float(avoid[k]) - 1.0
				if float(avoid[k]) <= 0.0: avoid.erase(k)
			for c in cands:
				var prey: Array = c[1]
				if prey.is_empty() or avoid.has(str(c[0])): continue
				var pp: Vector2 = prey[0].pos
				var d := pp.distance_to(lead)
				if d > SIGHT: continue
				# the coast is watched: only a lone barca chances its luck inside a port's safe zone, and never in
				# the roads themselves
				var cd := coast_dist(pp)
				if cd < HARBOUR_RADIUS or (tier > 0 and cd < SAFE_RADIUS):
					continue
				var odds := pirate_odds(f, prey)
				var lone := prey.size() == 1
				if odds < OUTCLASSED or (odds < ENGAGE_RATIO and not (lone and odds >= LONE_RATIO)):
					var seen: Dictionary = f.get("passed", {})
					f.passed = seen
					if not seen.has(str(c[0])):
						seen[str(c[0])] = true
						pirate_log.passed_over = int(pirate_log.get("passed_over", 0)) + 1
					continue
				var score := minf(odds, 3.0) * (1.5 if lone else 1.0) / (1.0 + d / 300.0)
				if score > best_score:
					best_score = score
					best = c[0]
			if best != null:
				_start(f, best, "hunt")
		"hunt", "fight":
			var prey := _prey(f.target)
			if prey.is_empty():
				_end_fight(f, _why_over(f))
				return
			var near := _nearest(prey, lead)
			# how far they will follow: the strong ones press the chase harder (even towards a port)
			var give_up: float = float(f.get("chase", CHASE_LIMIT[tier]))
			if f.get("desperate", false):          # Stage 2.42 (scripts/ambush.gd): she weighs no odds; she runs only when she is badly hurt, and then not fast
				var hurt := true
				for s in f.ships: if s.state != "sinking" and float(s.hp) > float(s.max_hp) * 0.3: hurt = false
				if hurt:
					for s in f.ships: s.laden = 0.5
					_flee(f, f.target)
				elif near < ENGAGE_RANGE:
					if f.mode != "fight": f.hunt_t = 0.0
					f.mode = "fight"
					_guns_out(f)
				return
			var threat2 = _threat(f, lead)
			if threat2 != null and PIRATES_MAY_FLEE:
				_flee(f, threat2)
				return
			if f.mode == "hunt":
				var odds := pirate_odds(f, prey)
				# before the first shot the odds may still be weighed again (an escort came into view, say)
				if odds < OUTCLASSED or near > give_up or float(f.hunt_t) > 300.0 + 100.0 * tier:
					_end_fight(f, "gave up")
					return
				if near < ENGAGE_RANGE:
					f.mode = "fight"
					f.hunt_t = 0.0
					pirate_log.fights = int(pirate_log.get("fights", 0)) + 1
					if f.target is int: raid(lead)
			else:
				if near > give_up * 1.3:
					_end_fight(f, "lost them")
					return
				if PIRATES_MAY_FLEE and pirate_odds(f, prey) < FLEE_RATIO:
					_flee(f, f.target)
					return
				_guns_out(f)
		"flee":
			var prey2 := _prey(f.target)
			if prey2.is_empty() or _nearest(prey2, lead) > FLEE_SAFE or float(f.hunt_t) > 240.0:
				# shaken off: keep clear of that one for a while
				var av: Dictionary = f.get("avoid", {})
				f.avoid = av
				av[str(f.target)] = 240.0
				_end_fight(f, "escaped")
				f.rest = 60.0


## Who is bearing down on us that we cannot fight: a patrol hunting us, or any ship (the player included) that
## outclasses us and is already close. Returns its target key, or null.
func _threat(f: Dictionary, lead: Vector2):
	if not PIRATES_MAY_FLEE:
		return null
	for o in _guards:
		if o.mode == "patrol" or o.mode == "return": continue
		if not (o.target is int and int(o.target) == int(f.id)): continue
		var units := _units_of_fleet(o)
		if units.is_empty() or _nearest(units, lead) > THREAT_RANGE * 2.0: continue
		if pirate_odds(f, units) < 1.2:
			return o.id
	var pu := _player_units()
	if not pu.is_empty() and _nearest(pu, lead) < THREAT_RANGE and pirate_odds(f, pu) < OUTCLASSED:
		return "player"
	return null


func _flee(f: Dictionary, from) -> void:
	if f.target != null and str(f.target) != str(from):
		f.foes.erase(f.target)
	f.mode = "flee"
	f.target = from
	f.hunt_t = 0.0
	f.scatter = 20.0
	pirate_log.fled = int(pirate_log.get("fled", 0)) + 1
	if from is String:
		pirates_fleeing.emit(f)


func _start(f: Dictionary, target, mode: String) -> void:
	f.mode = mode
	f.target = target
	f.hunt_t = 0.0
	f.scatter = 0.0
	var key := ("%s hunts" % f.role) if mode == "hunt" else ("%s fights" % f.role)
	pirate_log[key] = int(pirate_log.get(key, 0)) + 1
	if f.role == "pirate" and mode == "hunt":
		pirate_log.hunts = int(pirate_log.get("hunts", 0)) + 1
	if target is String and f.role == "pirate":
		pirates_hunting.emit(f)


## Guns out: we fire on them, and they on us.
func _guns_out(f: Dictionary) -> void:
	var foes: Dictionary = f.foes
	foes[f.target] = maxf(float(foes.get(f.target, 0.0)), 20.0)
	if not (f.target is String):
		var tf := fleet_by_id(int(f.target))
		var tfoes: Dictionary = tf.get("foes", {})
		tf.foes = tfoes
		tfoes[f.id] = maxf(float(tfoes.get(f.id, 0.0)), 60.0)


func _why_over(f: Dictionary) -> String:
	if f.mode != "fight":
		return "lost sight"
	if f.target is String:
		if player != null and is_instance_valid(player) and not player.wrecked: return "prey escaped"
		return "won"
	var tf0 := fleet_by_id(int(f.target))
	if not tf0.is_empty() and tf0.state == "port": return "prey reached port"
	return "won"


func _end_fight(f: Dictionary, why: String) -> void:
	f.last_target = f.target
	pirate_log["%s %s" % [f.role, why]] = int(pirate_log.get("%s %s" % [f.role, why], 0)) + 1
	if f.role == "pirate":
		pirate_log[why] = int(pirate_log.get(why, 0)) + 1
	if f.target != null:
		f.foes.erase(f.target)
	f.target = null
	f.scatter = 20.0
	if f.role == "patrol":
		f.mode = "return" if f.get("reinforce", false) else "patrol"
	else:
		f.mode = "prowl"
		f.rest = 45.0 if why == "won" else 20.0
	_patrol(f)


## Where a fighting ship steers while hunting or fighting: [goal, speed, heading to face (or NAN)].
func _pirate_goal(f: Dictionary, i: int, s: Dictionary, w: Vector2) -> Array:
	var pos: Vector2 = s.pos
	var vmax := _vmax(s, w, float(s.heading))
	var prey := _prey(f.target)
	if prey.is_empty():
		return [pos + Vector2(-sin(s.heading), -cos(s.heading)) * 50.0, vmax * 0.5, NAN]
	# the nearest of them (each of our ships picks its own)
	var t: Dictionary = prey[0]
	var bd := INF
	for u in prey:
		var d := (u.pos as Vector2).distance_to(pos)
		if d < bd:
			bd = d
			t = u
	var tp: Vector2 = t.pos
	var tvel := Vector2(-sin(t.heading), -cos(t.heading)) * float(t.speed)
	var rel := pos - tp
	var d0 := rel.length()
	if f.mode == "flee" and f.role == "patrol" and pos.distance_to(f.home) > 60.0: return [f.home, vmax, NAN]          # (Stage 2.39: home)
	if f.mode == "flee":
		# away from the pursuer, bending towards open water away from the coast
		var away := rel.normalized() if d0 > 1.0 else Vector2.UP
		var best_p := pos + away * 300.0
		var best_score := -INF
		for k in 7:
			var dir := away.rotated((k - 3) * 0.35)
			var c := pos + dir * 300.0
			if World.height_at(c.x, c.y) > -4.0: continue
			var sc := coast_dist(c) * 0.004 + dir.dot(away) * 2.0
			if sc > best_score:
				best_score = sc
				best_p = c
		return [best_p, vmax, NAN]
	var lead_t := clampf(d0 / maxf(vmax, 4.0), 0.0, 40.0)
	var intercept := tp + tvel * lead_t
	if f.mode == "hunt":
		return [intercept, vmax, NAN]
	if f.get("boarders", false) and f.target is String and not (player and is_instance_valid(player) and bool(player.get("wrecked"))):
		# Stage 1.31: a crew that fancies its chances hand to hand comes alongside to board (scripts/boarding.gd);
		# Stage 1.64: never a wreck
		var tf := Vector2(-sin(t.heading), -cos(t.heading))
		var perp := Vector2(-tf.y, tf.x)
		var sgn := 1.0 if rel.dot(perp) >= 0.0 else -1.0
		var spot := tp + perp * sgn * (float(s.B) * 0.5 + 6.0)
		if d0 > 70.0:
			return [spot + tvel * lead_t * 0.5, vmax, NAN]
		var spd := clampf(float(t.speed) + (spot.distance_to(pos) - 2.0) * 0.3, 0.0, minf(vmax, float(t.speed) + 3.0))
		return [spot + tvel * 2.0, spd, NAN]
	var bat: Dictionary = Combat.batteries(s.type)
	var R := 55.0 + float(t.L) * 0.5 + float(s.L) * 0.5
	if bat.has("bow") and not bat.has("port"):
		# a galley points her bow guns at the prey and holds off at gun range
		if d0 > R + 40.0:
			return [intercept, vmax, NAN]
		var closing := (rel.normalized() if d0 > 1.0 else Vector2.UP).dot(tvel)
		var spd := clampf(-closing + (d0 - R) * 0.3, 0.0, vmax)
		return [tp, spd, _heading_to(pos, tp)]
	# a sailing ship circles her prey, broadside on
	if d0 > R + 120.0:
		return [intercept, vmax, NAN]
	var ang := rel.angle() + float(f.orbit) * 0.6
	var goal := tp + tvel * 2.5 + Vector2.from_angle(ang) * R
	return [goal, vmax * 0.85, NAN]


# ------------------------------------------------------------------ coastal patrols
func _new_patrol(pid: String, kind := "", reinforce := false) -> Dictionary:
	var p := World.port_by_id(pid)
	if p.is_empty():
		return {}
	if kind == "":
		var total := 0
		for k in PATROL_KINDS: total += int(PATROL_KINDS[k].weight)
		var r := _rng.randi_range(1, total)
		for k in PATROL_KINDS:
			r -= int(PATROL_KINDS[k].weight)
			if r <= 0:
				kind = k
				break
	var K: Dictionary = PATROL_KINDS[kind] if PATROL_KINDS.has(kind) else BACKUP_KINDS[kind]
	var ships: Array = []
	for t0 in K.ships:
		var t := local_type(t0, p.nation, true)
		var sh := _new_ship(t)
		sh.crew = roundf(float(World.ships[t].crew_max) * _rng.randf_range(0.8, 1.0))
		sh.mix = CrewTypes.make_mix(int(sh.crew), "patrol", _rng)
		ships.append(sh)
	var home := roads(p)
	var f := {"id": _next_id, "kind": kind, "nation": p.nation, "from": pid, "to": pid, "path": PackedVector2Array([home, home]),
		"seg": 1, "state": "sail", "wait": 0.0, "trail": [], "ships": ships, "scatter": 0.0, "blocked": 0.0, "stuck": 0.0,
		"detours": 0, "role": "patrol", "foes": {}, "mode": "hunt" if reinforce else "patrol", "target": null, "home": home,
		"think": _rng.randf(), "rest": 0.0, "hunt_t": 0.0, "orbit": 1.0 if _rng.randf() < 0.5 else -1.0, "leg": _rng.randi() % 5,
		"reinforce": reinforce, "called": false}
	_next_id += 1
	var start := home if reinforce else _sea_point_near(home + Vector2.from_angle(_rng.randf() * TAU) * PATROL_RADIUS, 120.0)
	var out := (Vector2(p.dock[0], p.dock[1]) - Vector2(p.town[0], p.town[1])).normalized()
	_place_line(f, start, atan2(-out.x, -out.y))
	_patrol(f)
	return f


## Stage 1.38: guard fleets were kept by the naval powers at their capitals and chief naval bases -- not by every
## trading town. (Before, every town and city kept one: half the ships at sea were patrols.)
const NO_NAVY := ["kilwa", "mombasa", "malindi", "mogadishu", "zeila", "butuan", "hitu"]       # capitals that kept no war fleet at sea
const NAVAL_BASES := ["lagos", "malaga", "cartagena", "palma", "ceuta", "tavira", "plymouth", "dieppe", "marseille", "messina",
	"corfu", "candia", "famagusta", "gallipoli", "diu", "goa"]
## Stage 2.85: and of the capitals, those of powers that had ships of war at sea in 1502 (or war canoes, in Tonga and Fiji). With the chiefdoms of both Americas and the Pacific on the map there were
## more patrols than merchantmen.
const NAVIES := ["Portugal", "Castile", "Aragon", "France", "England", "Scotland", "Denmark", "Sweden", "Hanse", "Netherlands", "Poland", "Teutonic Order", "Venice", "Genoa", "Ragusa", "Hospitallers", "Mamluk", "Ottoman",
	"Hafsid", "Tahirid", "Hormuz", "Gujarat", "Calicut", "Bengal", "Pegu", "Ayutthaya", "Champa", "DaiViet", "Malacca", "Pasai", "Palembang", "Patani", "Demak", "Tuban", "Sunda", "Bali", "Brunei", "Sulu", "Ternate", "Tidore",
	"Ming", "Joseon", "Ryukyu", "Ouchi", "Matsura", "So", "Shimazu", "Hojo", "Tonga", "Fiji"]
func _patrol_ports() -> Array:
	var out: Array = []
	for p in World.ports:
		if int(LAIRS.get(p.id, 0)) >= 3: continue      # the corsairs' own havens keep no patrol against them
		if (p.get("kind", "") == "capital" and p.nation in NAVIES and not (p.id in NO_NAVY)) or p.id in NAVAL_BASES:
			out.append(p.id)
	return out


## Once a second: a patrol keeps watch over the waters off its port and goes for any corsair inside them;
## losing, it signals the port for help (see _call_backup).
func _patrol_think(f: Dictionary, delta: float) -> void:
	f.think = float(f.think) - delta
	f.hunt_t = float(f.hunt_t) + delta
	if float(f.think) > 0.0:
		return
	f.think = 1.0
	f.linger = maxf(0.0, float(f.get("linger", 0.0)) - 1.0)          # (Stage 2.86: a hunter of ours who had put in to be mended lay there for good)
	var lead := _afloat_pos(f)
	if lead == Vector2.INF:
		return
	var home: Vector2 = f.home
	match String(f.mode):
		"patrol", "return":
			# corsairs inside the watched waters
			var best = null
			var bd := INF
			var ign: Dictionary = f.get("ignore", {})
			for k in ign.keys():
				ign[k] = float(ign[k]) - 1.0
				if float(ign[k]) <= 0.0: ign.erase(k)
			for o in _corsairs:
				if absf(o.ships[0].pos.x - home.x) > 9000.0: continue
				if ign.has(o.id) or o.get("desperate", false): continue          # (Stage 2.42: the corsair of the first errand is the captain's to deal with)
				# a lone barca minding its own business is left for others (the player) to deal with; patrols go
				# for corsairs that are attacking someone, or stronger ones inside the safe zone
				if _tier_of(o) == 0 and o.mode != "hunt" and o.mode != "fight" and not f.has("venture"): continue
				var op := _afloat_pos(o)          # Stage 1.54: just where it is (not its full fighting strength)
				if op == Vector2.INF: continue
				if op.distance_to(home) > (Captains.WATCH if f.has("venture") else WATCH_RADIUS): continue
				if f.has("venture") and not Captains.fancies(f, o): continue
				var d := op.distance_to(lead)
				if d < bd:
					bd = d
					best = o.id
			# or anyone who fired on us
			for key in (f.foes as Dictionary):
				if best == null and not _prey(key).is_empty():
					best = key
			# (Stage 2.39) a captain whom this nation holds for a pirate
			if best == null and not f.has("venture") and not ign.has("player") and Renown.hunted(f.nation):
				var pu := _player_units()
				if not pu.is_empty() and _nearest(pu, lead) < SIGHT * 1.1 and pirate_odds(f, pu) > OUTCLASSED: best = "player"
			if best != null:
				_start(f, best, "hunt")
				if best is String: Renown.told.emit("%s of %s has made you out, and comes for you!" % [short_name(f), TownNames.the_realm(f.nation)])
				return
			if f.mode == "return" and lead.distance_to(home) < 120.0:
				f.remove = true          # reinforcements stand down in port
		"hunt", "fight":
			var prey := _prey(f.target)
			if prey.is_empty():
				_end_fight(f, "won" if f.mode == "fight" else "lost sight")
				return
			var pp: Vector2 = prey[0].pos
			var near := _nearest(prey, lead)
			# a patrol guards its own waters; it does not chase far out to sea
			if pp.distance_to(home) > WATCH_RADIUS * (1.4 if not f.has("venture") else 5.0) and not f.get("sent", false):
				_end_fight(f, "chased off")
				var ign: Dictionary = f.get("ignore", {})
				f.ignore = ign
				ign[f.get("last_target", -1)] = 90.0
				return
			if f.mode == "hunt" and near < ENGAGE_RANGE:
				f.mode = "fight"
				f.hunt_t = 0.0
			if f.mode == "fight":
				_guns_out(f)
				if not f.reinforce and not f.called and not f.has("venture"):
					var odds := pirate_odds(f, prey)
					var hp_left := 0.0
					var hp_max := 0.0
					for s in f.ships:
						hp_max += float(s.max_hp)
						if s.state != "sinking": hp_left += float(s.hp)
					if odds < BACKUP_ODDS or hp_left < hp_max * 0.55:
						_call_backup(f, odds)
				# Stage 2.39: beaten, she saves herself, into her port if she can
				if pirate_odds(f, prey) < PATROL_FLEES:
					f.mode = "flee"
					f.hunt_t = 0.0
					f.scatter = 20.0
		"flee":
			var prey3 := _prey(f.target)
			if prey3.is_empty() or _nearest(prey3, lead) > FLEE_SAFE or lead.distance_to(home) < 90.0 or float(f.hunt_t) > 200.0:
				var ig: Dictionary = f.get("ignore", {})
				f.ignore = ig
				ig[f.target] = 240.0
				if lead.distance_to(home) < 400.0:
					for s in f.ships: if s.state != "sinking": s.hp = maxf(float(s.hp), float(s.max_hp) * 0.6)          # (patched up under the guns of the port)
				_end_fight(f, "got away")


## A patrol losing its fight signals its port. The port answers with what it can spare: a light squadron, or at
## a capital (or for a desperate fight) a heavier ship — each kind only so often, and only a couple of waves per
## alarm. Reinforcements join the fight, then sail home and stand down.
func _call_backup(f: Dictionary, odds: float) -> void:
	var pid: String = f.from
	var p := World.port_by_id(pid)
	var b: Dictionary = _backup.get(pid, {"cd": 0.0, "heavy_cd": 0.0, "waves": 0, "quiet": 0.0})
	_backup[pid] = b
	if float(b.cd) > 0.0 or int(b.waves) >= BACKUP_WAVES:
		backup_log.refused = int(backup_log.get("refused", 0)) + 1
		return
	var capital: bool = p.get("kind", "") == "capital"   # a capital sends better ships
	# the first wave is the light squadron; the heavier ship comes for a second call, or at once if desperate
	var heavy: bool = float(b.heavy_cd) <= 0.0 and (int(b.waves) >= 1 or odds < 0.3)
	var kind: String
	if heavy:
		kind = "heavy_capital" if capital else "heavy_port"
		b.heavy_cd = BACKUP_HEAVY_COOLDOWN
	else:
		kind = "light_capital" if capital else "light_port"
	b.cd = BACKUP_COOLDOWN
	b.waves = int(b.waves) + 1
	b.quiet = 0.0
	f.called = true
	var nf := _new_patrol(pid, kind, true)
	if nf.is_empty():
		return
	nf.target = f.target
	fleets.append(nf)
	backup_log[kind] = int(backup_log.get(kind, 0)) + 1
	backup_called.emit(f, nf)


func _tick_backup(delta: float) -> void:
	for pid in _backup:
		var b: Dictionary = _backup[pid]
		b.cd = maxf(0.0, float(b.cd) - delta)
		b.heavy_cd = maxf(0.0, float(b.heavy_cd) - delta)
		b.quiet = float(b.quiet) + delta
		if float(b.quiet) > BACKUP_RESET:      # the alarm is over: the port may answer afresh next time
			b.waves = 0


# ------------------------------------------------------------------ damage and queries used by Combat
func fleet_by_id(id: int) -> Dictionary:
	for f in fleets:
		if int(f.id) == id: return f
	return {}


func short_name(f: Dictionary) -> String:
	if f.is_empty(): return ""
	if f.has("label"): return f.label
	match String(f.get("role", "trade")):
		"escort": return "Your fleet"
		"pirate": return PIRATE_KINDS[f.kind].name
		"patrol": return (BACKUP_KINDS[f.kind].name if BACKUP_KINDS.has(f.kind) else PATROL_KINDS[f.kind].name)
	return KINDS[f.kind].name


func damage_ship(s: Dictionary, dmg: float, cause: String) -> void:
	if s.state == "sinking" or dmg <= 0.0:
		return
	s.hp = float(s.hp) - dmg
	if float(s.hp) <= 0.0:
		s.state = "sinking"
		sunk += 1
		var f: Dictionary = {}
		for o in fleets:
			if (o.ships as Array).has(s): f = o
		var key := "%s %s by %s" % [f.get("role", "?"), s.type, cause]
		pirate_log[key] = int(pirate_log.get(key, 0)) + 1
		if f.get("role", "") == "trade": raid(s.pos)
		ship_sunk.emit(f, s, cause)


## The player fired on this fleet: pirates and patrols turn on the player; merchants answer fire (Combat).
func provoked_by_player(f: Dictionary) -> void:
	var role: String = f.get("role", "")
	if (role == "pirate" or role == "patrol") and not (f.target is String and f.target == "player"):
		_start(f, "player", "fight")


## Developer tool: a pirate fleet of `kind` placed at `at`, heading `heading`, already after the player if `hunt`.
func debug_pirates_at(kind: String, at: Vector2, heading: float, hunt := true) -> Dictionary:
	var f := _new_pirate_fleet(kind)
	if f.is_empty():
		return f
	f.path = PackedVector2Array([at, at])
	f.seg = 1
	f.lair = at
	_place_line(f, at, heading)
	for s in f.ships: s.speed = 8.0
	f.rest = 0.0
	if hunt:
		f.mode = "hunt"
		f.target = "player"
	fleets.append(f)
	return f


# ------------------------------------------------------------------ trade
## Hold space of a fleet's ships still afloat (cargo units).
func fleet_capacity(f: Dictionary) -> float:
	var c := 0.0
	for s in f.ships:
		if s.state != "sinking" and not s.get("escort", false):
			c += float(World.ships[s.type].cargo)
	return c


## Leaving port: buy provisions for the passage, then goods that should sell for more where the fleet is bound.
func _load_cargo(f: Dictionary) -> void:
	if f.get("role", "trade") != "trade":
		return
	var from: String = f.from
	var to: String = f.to
	var K: Dictionary = KINDS[f.kind]
	var n_ships := 0
	for s in f.ships:
		if s.state != "sinking" and not s.get("escort", false): n_ships += 1
	var lo := float(BUDGETS[f.kind][0]) * n_ships
	var hi := float(BUDGETS[f.kind][1]) * n_ships
	if float(f.wallet) < lo * REFINANCE and not f.has("venture"):
		f.wallet = lo
		trade_log.refinanced += 1
	var cap := fleet_capacity(f)
	# Stage 1.38: what is still aboard from the last leg stays aboard (bound on for the voyage's destination)
	var carried := 0.0
	for g in f.cargo: carried += float(f.cargo[g])
	if (f.cargo as Dictionary).is_empty():
		f.spent = 0
		f.basis = {}
	f.loaded_cap = cap
	cap -= carried
	# provisions for the passage (eaten on the way: they leave the port's stock and the fleet's purse)
	var length := 0.0
	var path: PackedVector2Array = f.path
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	var passage_days := length / PASSAGE_SPEED * Settings.sea_clock() / 1440.0     # game days at sea (Stage 1.59)
	var days := clampf(passage_days * 1.5 + 2.0, SUPPLY_DAYS[0], SUPPLY_DAYS[1])
	var food := 0.0
	var water := 0.0
	var share_m := 0.0            # the merchantmen's share of the rations: the escorts stow theirs in their own holds
	var share_all := 0.0
	for s in f.ships:
		if s.state == "sinking": continue
		var mix: Dictionary = s.get("mix", {})
		if mix.is_empty():
			mix = {"experienced": int(s.get("crew", World.ships[s.type].crew_min))}
		var r := Economy.daily_rations(mix)
		food += float(r.food)
		water += float(r.water)
		share_all += float(r.food)
		if not s.get("escort", false): share_m += float(r.food)
	var merchant_part := share_m / share_all if share_all > 0.0 else 1.0
	# no more than PROVISION_SHARE of the merchantmen's holds (big oared crews on long legs would fill them; Stage 1.59)
	if food + water > 0.0:
		days = minf(days, maxf(SUPPLY_DAYS[0], PROVISION_SHARE * float(f.loaded_cap) / ((food + water) * maxf(0.05, merchant_part))))
	var supply_cost := 0
	for pair: Array in [["food", food], ["water", water]]:
		var want := int(ceil(float(pair[1]) * days))
		var nb := Economy.affordable(from, pair[0], float(f.wallet), want)
		var c := Economy.take(from, pair[0], nb)
		f.wallet = float(f.wallet) - c
		supply_cost += c
		cap -= nb * merchant_part
	trade_log.spent_supplies += supply_cost
	# goods, best expected return first
	var reserve := minf(float(supply_cost) * 1.5, float(f.wallet) * 0.4)           # (Stage 2.85: not all she has: a big ship had sailed empty for fear of her next provisions)
	#          # keep enough to provision the next passage
	var final: String = f.get("final", "")
	var cands: Array = []
	_know_prices()
	var there: PackedFloat32Array = _sell_tab[to]                       # (Stage 2.85: what is said to be paid there, not inquired into good by good: that took 3 ms)
	var beyond: PackedFloat32Array = _sell_tab[final] if final != "" and final != to else there
	var gi := -1
	for g in Economy.order:
		gi += 1
		if Economy.stock(from, g) < 5.0: continue
		# for the next port of call, or the voyage's end, whichever pays better
		var sell := maxf(there[gi], beyond[gi])
		var margin := sell / float(Economy.buy_price(from, g)) - 1.0
		if g in K.goods: margin = margin * 1.15 + 0.02
		if margin > MIN_MARGIN or margin > (-0.2 if g in K.goods else 0.0) and (f.cargo as Dictionary).is_empty():
			cands.append([margin, g])
	cands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var poor := not cands.is_empty() and float(cands[0][0]) <= MIN_MARGIN
	if not poor: cands = cands.filter(func(c: Array) -> bool: return float(c[0]) > MIN_MARGIN)          # (Stage 2.85: what hardly pays is taken only rather than sail empty)
	if poor: cap *= 0.3
	var total_cap := cap
	var spent_now := 0
	for c in cands:
		if cap < 1.0: break
		var g: String = c[1]
		var n_max := mini(int(floor(Economy.stock(from, g) * STOCK_SHARE)), int(floor(cap)))
		if cands.size() > 1:
			n_max = mini(n_max, int(ceil(total_cap * 0.6)))      # spread the risk over more than one good
		var n := Economy.affordable(from, g, float(f.wallet) - reserve, n_max)
		if n <= 0: continue
		var cost := Economy.take(from, g, n)
		f.wallet = float(f.wallet) - cost
		f.spent = int(f.spent) + cost
		spent_now += cost
		var had := float(f.cargo.get(g, 0))
		f.basis[g] = (float(f.basis.get(g, 0.0)) * had + float(cost)) / (had + n)      # what a unit cost, on average
		f.cargo[g] = int(had) + n
		cap -= n
	trade_log.spent_goods += spent_now
	if f.cargo.is_empty():
		trade_log.ballast += 1
	else:
		trade_log.loads += 1


## Arriving: sell the hold (what went down with ships lost on the way is gone).
func _sell_cargo(f: Dictionary) -> void:
	if f.get("role", "trade") != "trade" or (f.get("cargo", {}) as Dictionary).is_empty():
		return
	var frac := 1.0
	if float(f.loaded_cap) > 0.0:
		frac = clampf(fleet_capacity(f) / float(f.loaded_cap), 0.0, 1.0)
	var revenue := 0
	var cost_sold := 0.0
	var old_spent := int(f.spent)
	# Stage 1.38: at a port of call only what pays here is sold; the rest goes on to the voyage's destination
	var calling: bool = String(f.get("final", "")) != "" and f.final != f.to
	var keep := {}
	var basis: Dictionary = f.get("basis", {})
	for g in f.cargo:
		var n := int(floor(float(f.cargo[g]) * frac))
		if n <= 0: continue
		if calling and basis.has(g) and float(Economy.sell_price(f.to, g)) < float(basis[g]) * (1.0 + MIN_MARGIN):
			keep[g] = n
			continue
		revenue += roundi(Economy.give(f.to, g, n) * (Captains.bargain(f) if f.has("venture") else 1.0))
		cost_sold += float(basis.get(g, 0.0)) * n
	f.cargo = keep
	f.spent = int(round(maxf(0.0, float(f.spent) - cost_sold))) if not keep.is_empty() else 0
	f.last_profit = revenue - (int(round(cost_sold)) if not basis.is_empty() else old_spent)
	f.wallet = minf(float(f.wallet) + revenue, INF if f.has("venture") else float(BUDGETS[f.kind][1]) * (f.ships as Array).size() * WALLET_CAP)
	trade_log.sales += 1
	trade_log.revenue += revenue


## "salt 30, wine 4" or "in ballast".
func cargo_text(f: Dictionary) -> String:
	var c: Dictionary = f.get("cargo", {})
	if c.is_empty():
		return "in ballast"
	var parts: Array = []
	for g in c:
		parts.append("%s %d" % [Economy.good_name(g).to_lower(), int(c[g])])
	return "laden with " + ", ".join(parts)


## Where the player is (or, ashore, the town they are in): the centre of the finely simulated sea.
var cine_focus := Vector2.INF     # the prologue's camera (Stage 1.28): the sea is simulated finely there instead
func _focus() -> Vector2:
	if cine_focus != Vector2.INF:
		return cine_focus
	if player and is_instance_valid(player):
		return Vector2(player.position.x, player.position.z)
	var p := World.port_by_id(Game.port_id)
	if not p.is_empty():
		return Vector2(p.dock[0], p.dock[1])
	return Vector2.ZERO


## "north": the ports of the North (Brittany and above); "east": the Mediterranean from Provence and Bona eastward
## (Stage 1.32); "west": the rest of the south; anything else: the whole south.
func _in_region(p: Dictionary, region: String) -> bool:
	var lat := World.latitude(float(p.dock[1]))
	var lon := World.longitude(float(p.dock[0]))
	var east := lon >= 6.5
	var af := _african(p)
	# Stage 1.47: the Black Sea's and the Sea of Azov's north shores (Ozu, Azak) lie above 46.5 N but are the east's
	var south := lat <= 46.5 or (lon > 27.0 and lon < 42.5 and lat < 48.0)
	match region:
		"north": return not south and af != "pacific"          # (Stage 2.85: Hanseatic cogs had been met in the St Lawrence, and among the Haida)
		"east": return south and east and af == ""
		"west": return south and not east and af == ""
		"guinea_run": return af == "guinea" or (af == "" and south and not east)
		"indian", "guinea": return af == region
	return south and af == ""


## Stage 1.36: a kind's "lon" band keeps it to its own waters (the Swahili coasters off India, say).
## Stage 1.51: ...and a "lat" band (the Japanese coasters stay off Guam and Papua, which share their longitudes).
func _in_lat(p: Dictionary, band: Array) -> bool:
	var lat := World.latitude(float(p.dock[1]))
	return lat >= float(band[0]) and lat <= float(band[1])


func _in_lon(p: Dictionary, band: Array) -> bool:
	var lon := World.longitude(float(p.dock[0]))
	return lon >= float(band[0]) and lon <= float(band[1])


## Stage 1.34: which African waters a port lies on: "guinea" (the Atlantic coast and islands south of the Canaries, round
## to the Cape), "indian" (the Swahili coast, the Horn, Arabia and the Red Sea up to Suez), or "" (not Africa's).
func _african(p: Dictionary) -> String:
	var lat := World.latitude(float(p.dock[1]))
	var lon := World.longitude(float(p.dock[0]))
	if lon >= 60.0:
		return "indian"            # (Stage 1.46: all of Asia's waters east of Arabia, China, Korea and Japan included)
	if lon < -32.0:
		return "pacific"           # (Stage 1.51: the map wraps -- west of the Azores lie the Americas and the eastern Pacific;
		                           # Stage 1.53: the Caribbean too -- its trades are given by their ports)
	if (lat < 30.5 and lon >= 32.0) or (lat < 27.5 and lon >= 25.0):
		return "indian"
	if lat < -12.0 and lon < 6.0:
		return "pacific"           # (Stage 1.57: St Helena, alone in the South Atlantic -- no Guinea trade calls there)
	if lat < 27.5:
		return "guinea"
	return ""


# ------------------------------------------------------------------ the player's own ships (Stage 1.31)
## A fleet of role "escort" sailing the player's other ships (Fleet autoload): it follows the flagship in line
## astern, and lies in the roads while she is in port. Its ships are the Fleet's own dictionaries.
func make_escort(ships: Array) -> Dictionary:
	var f := {"id": _next_id, "kind": "escort", "nation": "Portugal", "from": Game.port_id, "to": Game.port_id,
		"path": PackedVector2Array(), "seg": 0, "state": "sail", "wait": 0.0, "trail": [], "ships": ships.duplicate(),
		"scatter": 0.0, "blocked": 0.0, "stuck": 0.0, "detours": 0, "role": "escort", "foes": {}, "offshore": false,
		"wallet": 0.0, "cargo": {}, "loaded_cap": 0.0, "spent": 0, "last_profit": 0, "mode": "escort", "target": null}
	_next_id += 1
	fleets.append(f)
	return f


## Anchor the player's ships in a port's roads (at once if `instant`, e.g. after loading a game).
func escort_anchor(f: Dictionary, p: Dictionary, instant: bool) -> void:
	if p.is_empty():
		return
	f.state = "port"
	f.to = p.id
	var spots := anchorage(p, (f.ships as Array).size(), 0, berths_taken(String(p.id), f))
	var out_dir := (Vector2(p.dock[0], p.dock[1]) - Vector2(p.town[0], p.town[1])).normalized()
	for i in (f.ships as Array).size():
		var s: Dictionary = f.ships[i]
		if s.state == "sinking": continue
		s.anchor = spots[i]
		s.anchor_heading = atan2(-out_dir.x, -out_dir.y)
		s.berth_t = 0.0
		s.bumps = 0
		if instant:
			s.pos = spots[i]
			s.heading = s.anchor_heading
			s.speed = 0.0
			s.state = "anchor"
		elif s.state != "anchor":
			s.state = "sail"


## The flagship has put to sea: weigh anchor and follow her.
func escort_sail(f: Dictionary) -> void:
	f.state = "sail"
	for i in (f.ships as Array).size():
		var s: Dictionary = f.ships[i]
		if s.state == "anchor":
			s.launch = 3.0 + i * 4.0


## Where one of the player's ships steers at sea: her place in line astern on the flagship's wake, so many hull
## lengths back. Far astern (or after a load), she is simply placed there. [goal, speed] or [] when placed.
func _escort_goal(f: Dictionary, i: int, s: Dictionary, w: Vector2, delta: float) -> Array:
	if player == null or not is_instance_valid(player):
		return [s.pos, 0.0]
	var pp := Vector2(player.position.x, player.position.z)
	var gap := float(player.length) * 0.5 + 18.0 + float(f.ships[0].L) * 0.5
	for k in range(1, i + 1):
		gap += float(f.ships[k - 1].L) * 0.5 + 18.0 + float(f.ships[k].L) * 0.5
	# walk back along the wake
	var goal := pp - Vector2(-sin(player.heading), -cos(player.heading)) * gap
	var left := gap
	var trail := player_trail
	var dir := Vector2(-sin(player.heading), -cos(player.heading))
	for k in range(1, trail.size()):
		var a: Vector2 = trail[k - 1]
		var b: Vector2 = trail[k]
		var seg := a.distance_to(b)
		if seg < 0.01: continue
		if left <= seg:
			goal = a.lerp(b, left / seg)
			dir = (a - b) / seg
			break
		left -= seg
	var pos: Vector2 = s.pos
	var d := pos.distance_to(goal)
	# left far behind (a fast passage, a game just loaded) or stranded: she finds her way back, or is put back on
	# station (Stage 1.45: see _adrift)
	if _adrift(f, s, goal, atan2(-dir.x, -dir.y), d, float(player.speed), delta):
		return []
	var fwd := Vector2(-sin(s.heading), -cos(s.heading))
	var to_goal := goal - pos
	# the fleet keeps together: a ship astern of her station may make the flagship's pace (and a little more to
	# close up) even where her own hull or thin crew would be slower
	var vmax := maxf(_vmax(s, w, float(s.heading)), absf(float(player.speed)) * 1.15 + 1.0)
	var want := clampf(float(player.speed) + (d - 5.0) * 0.12 * signf(to_goal.dot(fwd) + 0.1), 0.0, vmax)
	if d < 5.0:
		return [pos + dir * 30.0, float(player.speed)]
	return [goal, want]


## A ship that changed hands is drawn afresh (scripts/npc_ships.gd listens).
func forget_visual(uid: int) -> void:
	visual_reset.emit(uid)
