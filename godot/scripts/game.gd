extends Node

signal day_changed(day: int)
signal officers_changed        # somebody has been signed on, or paid off (Officers, Stage 2.38)
## Game-wide state that survives scene changes (sea <-> town), plus the loading overlay used between them.

var captain_name := ""         # Stage 2.84: what he is called ("" = Address.NAME); said at New Game
var ship_type := ""            # the player's current ship type ("" = default)
var ship_build: Dictionary = {}  # what she is built of, where that isn't the ordinary: part -> material (Shipwright, Stage 2.12)
var ship_relic := ""           # Stage 2.63: which of the ships there is only one of she is (data/wrecks.json), if any
var ship_name := ""            # the name he gave her ("" = none: she goes by her type)
var yard: Array = []            # ships on order (Shipwright.order)
var ship_hp := -1.0            # the player's hull durability, carried between scenes (-1 = undamaged)
var crew_taken: Dictionary = {}  # "port:day" -> {crew type: hands signed on there that day} (stock already taken)
var lodging := {}              # Stage 2.65: the bed he has paid for tonight: {port, key, role, n, night}
var crew_mix: Dictionary = {}  # the player's crew by type (data/crew_types.json); empty = not set yet (a full complement)
var officers: Dictionary = {}  # his officers: berth -> who has it (Officers, Stage 2.38)
var destination := ""          # the port whoever has the helm is to make for ("" = none: scripts/helmsman.gd)
var wrecks: Array = []         # Stage 2.63: every ship on the bottom that may be raised, in tow, in a harbour or at a yard (scripts/wrecks.gd)
var wreck: Dictionary = {}     # the player's foundered ship, left where she sank: {type, pos, heading, port}
var berth: Array = []          # Stage 2.40: [port, x, z]: where along that port's quay the ship was moored last
var port_id := "lisbon"        # the port the player is in or last visited
const START_CREW := 6
var arrival := "start"         # "start" = new game (begins ashore in Lisbon), "in_town", "from_town" = back aboard after going ashore
var fittings: Dictionary = {}  # the flagship's components: slot kind -> [component id or "" per slot] (ShipFittings, Stage 1.73)
var rig := 1.0                   # the flagship's rigging as a save had it (Ship.rig_state)
var shot: Dictionary = {}        # balls for the guns, in the magazine: kind -> how many (data/guns.json, Stage 1.93)
var yard_sold: Dictionary = {}  # armour and sails bought out of the yards: port -> [round, [which of that round's]] (ShipOutfit, Stage 2.44)
var old_guns: Dictionary = {}   # old guns bought out of founders' yards: port -> [month, [which of that month's]] (Guns.old_at, Stage 2.18)
var components: Dictionary = {}  # components owned and not fitted, in the fleet's stores: component id -> how many
var clothes: Dictionary = {}   # what the captain has on: slot -> garment (Clothing, Stage 1.83)
var wardrobe: Array = []       # the clothes in his sea chest
var visited: Dictionary = {}   # Stage 1.88: the ports he has been in (id -> true): these are marked on his charts,
var charted: Dictionary = {}   # and these, which he knows only from maps he has bought (Stage 1.89)
var film_back := {}            # Stage 2.42: where ashore he is to stand again after the closing film of the first errand {pos, facing, minutes, port}
var gold := 150000               # ducats (the one currency for now; Economy.START_GOLD for a new game)
var cargo: Dictionary = {}     # the player's hold: good id -> units (food and water may be part-eaten)
var arrears := 0.0             # wages earned and not yet paid (Stage 1.90: paid when he comes into port)
var unpaid := 0.0              # of that, what he couldn't pay when he should have...
var unpaid_since := 0          # ...since which day
var promised := false          # he has put the men off with a promise already (scripts/mutiny.gd)
var day := 0                   # days since the game began
var play_time := 0.0           # seconds played (saved with the game)
var pending_load: Dictionary = {}  # the scene state of a save being loaded (read by the scene on arrival "load")
var debug_trips := 0           # used by the --roundtrip test flag
var scenario := ""              # the test scenario this game began as ("" = the story)

## Time of day, in minutes after midnight. Ashore and in port one real second = one game minute (a day lasts 24
## real minutes); under way at sea the clock runs Settings.sea_clock() times faster (Stage 1.59: 8 by default, so an
## ocean crossing takes about the weeks it took in 1502 -- a day at sea lasts 3 real minutes).
var minutes := 8.0 * 60.0
var time_scale := 1.0          # a developer multiplier (--timescale) on top of the sea clock
var at_sea := false            # the player's ship is under way (set each frame by the sea scene; false ashore and docked)


## Game minutes per real second now.
func rate() -> float:
	return time_scale * (Settings.sea_clock() if at_sea else 1.0)


func _process(delta: float) -> void:
	pass_time(delta * rate())
	play_time += delta


## The clock goes on (a night's sleep is so many minutes at once: Captain.sleep).
func pass_time(mins: float) -> void:
	minutes += mins
	while minutes >= 1440.0:
		minutes -= 1440.0
		day += 1
		day_changed.emit(day)


## Game minutes since the game began.
func use_shot(kind: String, n: int) -> void:
	shot[kind] = maxi(0, int(shot.get(kind, 0)) - n)
	if int(shot[kind]) == 0: shot.erase(kind)


func total_minutes() -> float:
	return day * 1440.0 + minutes


## The captain is in this port: it goes on his charts. True if he had never been there before.
func visit(id: String) -> bool:
	if id == "" or visited.has(id): return false
	visited[id] = true
	return true


## Is this port on his charts, one way or the other?
func knows(id: String) -> bool:
	return visited.has(id) or charted.has(id)


## Ports copied from a map. Returns how many are new to him.
func chart(ids: Array) -> int:
	var n := 0
	for id: String in ids:
		if knows(id): continue
		charted[id] = true
		n += 1
	return n


## A fresh game: the player's own state back to the start (the sea's traffic carries on as it is).
func new_game() -> void:
	ship_type = "barca"                       # Stage 1.28: an old barca bought with years of savings...
	ship_hp = -1.0
	ship_build = {}
	ship_name = ""
	ship_relic = ""
	yard = []
	lodging = {}
	crew_mix = {"novice": START_CREW}         # ...and a handful of lads he grew up with
	crew_taken = {}
	officers = {}
	destination = ""
	fittings = {}
	old_guns = {}
	yard_sold = {}
	components = {}
	ShipFittings.stock_placeholders()
	fittings = ShipFittings.shape(ship_type, {"cannon": ["gun:berco:worn:4"]})     # Stage 1.93: four old swivels came with her
	shot = {"lead": 100}
	Combat.new_game()
	Combat.shot_kind = "lead"
	Clothing.new_game()
	wreck = {}
	Wrecks.new_game()
	port_id = "lisbon"
	berth = []
	visited = {"lisbon": true}
	charted = {}
	arrival = "start"
	minutes = 8.0 * 60.0
	day = 0
	play_time = 0.0
	pending_load = {}
	scenario = ""
	Economy.new_game()
	Fleet.new_game()
	Inventory.new_game()
	Captain.new_game()
	Quests.new_game()
	for o in [Skills, Renown, Loot, Lairs, Captains, Friends, Money]: o.new_game()          # Stage 2.39


## Test scenarios (Stage 1.35): a new game begun docked in another capital, with a ship of the local yard and her full
## complement of experienced hands, and the usual 150,000 ducats -- no prologue, no introduction. The first entry is
## the real game (the prologue, then ashore in Lisbon). [id, title, port, ship, note]
const SCENARIOS := [
	["story", "The Captain's Story", "lisbon", "barca", "Lisbon, 1502. The prologue, then ashore in Lisbon with an old barca and six lads."],
	["london", "London", "london", "bark", "England. An English bark."],
	["edinburgh", "Edinburgh (Leith)", "edinburgh", "bark", "Scotland. A Scots bark."],
	["antwerp", "Antwerp", "antwerp", "hulk", "The Habsburg Netherlands. A hulk."],
	["hamburg", "Hamburg", "hamburg", "cog", "The Hanse. A cog."],
	["seville", "Seville", "seville", "caravelaRedonda", "Castile. A caravela redonda."],
	["genoa", "Genoa", "genoa", "naveLatina", "The Republic of Genoa. A nave latina."],
	["venice", "Venice", "venice", "naveLatina", "The Most Serene Republic. A nave latina."],
	["rhodes", "Rhodes", "rhodes", "galiot", "The Knights Hospitaller. A galiot."],
	["constantinople", "Constantinople", "constantinople", "caramoussal", "The Ottoman sultan's capital. A caramoussal."],
	["alexandria", "Alexandria", "alexandria", "djerm", "The Mamluk sultanate. A djerm."],
	["tunis", "Tunis", "tunis", "galiot", "Hafsid Tunis. A galiot."],
	["elmina", "São Jorge da Mina", "elmina", "caravelaRedonda", "Portugal's Gold Coast castle. A caravela redonda."],
	["kilwa", "Kilwa", "kilwa", "sambuk", "The Swahili coast. A sambuk."],
	["aden", "Aden", "aden", "sambuk", "Tahirid Aden, gateway of the Red Sea. A sambuk."],
	["hormuz", "Hormuz", "hormuz", "sambuk", "The island kingdom at the mouth of the Gulf. A sambuk."],
	["cambay", "Cambay", "cambay", "sambuk", "The sultanate of Gujarat. A sambuk."],
	["calicut", "Calicut", "calicut", "parao", "The Zamorin's city, the pepper coast. A parao."],
	["colombo", "Colombo", "colombo", "dhoni", "The kingdom of Kotte, Ceylon. A dhoni."],
	["malacca", "Malacca", "malacca", "lancaran", "Sultan Mahmud Shah's city on the strait. A lancaran."],
	["pegu", "Pegu", "pegu", "jong", "The Mon kingdom of Hanthawaddy. A jong."],
	["pasai", "Pasai", "pasai", "jong", "The pepper sultanate of Sumatra. A jong."],
	["ayutthaya", "Ayutthaya", "ayutthaya", "wangkang", "King Ramathibodi's Siam, up the Chao Phraya. A wangkang."],
	["panduranga", "Champa", "panduranga", "ghe", "The last of Champa. A ghe."],
	["thanglong", "Dai Viet", "thanglong", "wangkang", "The Le emperors' city on the Red River. A wangkang."],
	["gresik", "Gresik", "gresik", "jong", "Java's spice mart. A jong."],
	["brunei", "Brunei", "brunei", "jong", "Sultan Bolkiah's water-town. A jong."],
	["cebu", "Cebu", "cebu", "karakoa", "The rajahnate of the Visayas. A karakoa."],
	["ternate", "Ternate", "ternate", "korakora", "The clove sultanate under its volcano. A kora-kora."],
	["guangzhou", "Ming China", "guangzhou", "shachuan", "Canton, up the Pearl River. A shachuan."],
	["hanseong", "Joseon", "hanseong", "maengseon", "The capital of Joseon on the Han. A maengseon."],
	["sakai", "Sakai", "sakai", "kenminsen", "The free merchant city of Japan. A kenminsen."],
	["hakata", "Hakata", "hakata", "sekibune", "The Ouchi's port on the China seas. A sekibune."],
	["naha", "Ryukyu", "naha", "wangkang", "King Sho Shin's harbour, crossroads of the eastern seas. A wangkang."],
	# Stage 1.47: the Baltic and the Russian north
	["kholmogory", "Kholmogory", "kholmogory", "koch", "Muscovy's Pomor town up the Northern Dvina. A koch, built for the ice."],
	["ivangorod", "Ivangorod", "ivangorod", "lodya", "Ivan III's fortress on the Narva, Muscovy's door on the Baltic. A lodya."],
	["danzig", "Danzig", "danzig", "hulk", "The Vistula's port under the Polish crown. A hulk."],
	["konigsberg", "Königsberg", "konigsberg", "cog", "The Teutonic Grand Master's seat. A cog."],
	["riga", "Riga", "riga", "hulk", "Livonia's Hanseatic town up the Daugava. A hulk."],
	["lubeck", "Lübeck", "lubeck", "hulk", "Queen of the Hanse. A hulk."],
	["gozleve", "Gözleve", "gozleve", "fusta", "The Crimean khan's port. A fusta."],
	# Stage 1.48
	["stockholm", "Stockholm", "stockholm", "hulk", "Sten Sture's Sweden. A hulk."],
	["abo", "Åbo", "abo", "skuta", "Finland's chief town. A peasant skuta."],
	["copenhagen", "Copenhagen", "copenhagen", "cog", "King Hans's Denmark, on the Sound. A cog."],
	# Stage 1.49
	["oslo", "Oslo", "oslo", "hulk", "The kingdom of Norway, under Akershus. A hulk."],
	["vagan", "Vågan", "vagan", "femboring", "The Lofoten cod fishery. A fembøring."],
	# Stage 1.50: Oceania
	["lapaha", "Lapaha", "lapaha", "tongiaki", "The Tu'i Tonga's seat on Tongatapu. A tongiaki double canoe."],
	["waipio", "Waipi'o", "waipio", "kaulua", "'Umi's royal valley on Hawai'i. A wa'a kaulua."],
	["tamaki", "Tamaki", "tamaki", "wakataua", "The pa of the Tamaki isthmus, Aotearoa. A waka taua."],
	["hagatna", "Hagatna", "hagatna", "proa", "The Chamorros of Guam. A flying proa."],
	["hanuabada", "Hanuabada", "hanuabada", "lakatoi", "The Motu and the hiri. A lakatoi."],
	# Stage 1.51: Melanesia and Ezo
	["kiriwina", "Kiriwina", "kiriwina", "masawa", "The Trobriands and the kula ring. A masawa."],
	["roviana", "Roviana", "roviana", "tomoko", "The war canoes of New Georgia. A tomoko."],
	["kaminokuni", "Kaminokuni", "kaminokuni", "kobaya", "The Kakizaki's post in Ezo. A kobaya."],
	["ishikari", "Ishikari", "ishikari", "itaomachip", "An Ainu salmon river. An itaomachip."],
	# Stage 1.52: the eastern Pacific
	["anakena", "Anakena", "anakena", "proa", "Rapa Nui, the most remote of all. A small canoe."],
	["jocay", "Jocay", "jocay", "balsa", "The Manteno spondylus traders. A balsa raft."],
	["chincha", "Chincha", "chincha", "balsa", "The Inca's merchant valley. A balsa raft."],
	["skidegate", "Skidegate", "skidegate", "tluu", "The Haida of Haida Gwaii. A cedar canoe."],
	["syuxtun", "Syuxtun", "syuxtun", "tomol", "The Chumash and the channel islands. A tomol."],
	# Stage 1.53: the Caribbean
	["santo_domingo", "Santo Domingo", "santo_domingo", "lightCaravel", "Hispaniola in Ovando's year. A caravel."],
	["guaynia", "Guaynia", "guaynia", "canoa", "Agueybana's Boriken. A Taino canoe."],
	["waitukubuli", "Waitukubuli", "waitukubuli", "piragua", "The Kalinago of Dominica. A war piragua."],
	# Stage 1.56: the Gulf, Yucatan and Central America
	["cuzamil", "Cuzamil", "cuzamil", "chem", "Ix Chel's island off Yucatan. A Maya trading canoe."],
	["cempoala", "Cempoala", "cempoala", "acalli", "The Totonac, under the Aztecs' tax collectors. A coasting canoe."],
	["calos", "Calos", "calos", "twincanoe", "The Calusa kingdom of Florida. Twin canoes."],
	# Stage 1.57: Brazil, Tierra Firme and the South Atlantic
	["kirimure", "Kirimure", "kirimure", "igara", "The Tupinamba of the Bay of All Saints. A war canoe."],
	["paraguachoa", "Paraguachoa", "paraguachoa", "canoa", "Margarita's pearl divers. A canoe."],
	["angra", "Angra", "angra", "lightCaravel", "Terceira in the Azores, where the India fleets call. A caravel."],
	# Stage 1.58: North America's Atlantic coast
	["unamaki", "Unama'ki", "unamaki", "birchbark", "The Mi'kmaq of Cape Breton. A birchbark canoe."],
	["hochelaga", "Hochelaga", "hochelaga", "birchbark", "The great town far up the St Lawrence. A birchbark canoe."],
	["manahatta", "Manahatta", "manahatta", "mishoon", "The Lenape at the river's mouth. A dugout."],
	# Stage 1.68: the far south of South America
	["ushuaia", "Ushuaia", "ushuaia", "barkcanoe", "The Yaghan on the Beagle channel, near the end of the world. A bark canoe."],
	["chiloe", "Chiloe", "chiloe", "dalca", "The Huilliche's great green island. A dalca of sewn planks."],
	["penco", "Penco", "penco", "wampo", "The Mapuche's bay beyond the Inca's reach. A dugout wampo."],
]


## The ship one starts with in a port that is no scenario of its own: the biggest hull its yard builds with a crew of no more than 80, or else the one with the fewest
## men. (Not the ships of later years, nor a rowing boat: where that is all there is, one comes in a barca.)
func _start_ship(p: Dictionary) -> String:
	var best := ""
	for s: String in p.get("ships", []):
		if not World.ships.has(s) or int(World.ships[s].price) <= 0 or World.ships[s].has("later") or World.ships[s].get("hidden", false): continue
		if best == "": best = s; continue
		var a: Dictionary = World.ships[s]
		var b: Dictionary = World.ships[best]
		var few := int(a.crew_max) <= 80
		if few != (int(b.crew_max) <= 80): best = s if few else best
		elif (float(a.tons) > float(b.tons)) if few else (int(a.crew_max) < int(b.crew_max)): best = s
	return best if best != "" else "barca"


## Begin a new game in scenario `id` (see SCENARIOS), or in the port of that id, and travel to it.
func start_scenario(id: String) -> void:
	new_game()
	if id == "story":
		arrival = "prologue"                  # the prologue film first, then ashore in Lisbon
		travel("res://scenes/main.tscn", "Anno Domini 1502…")
		return
	var sc: Array = []
	for s in SCENARIOS:
		if s[0] == id: sc = s
	if sc.is_empty():                         # (Stage 2.50: any port at all, with the ship its yard has to offer)
		var any := World.port_by_id(id)
		if any.is_empty(): return
		sc = [id, any.name, id, _start_ship(any), any.blurb]
	var p := World.port_by_id(String(sc[2]))
	var t: String = sc[3]
	if not World.ships.has(t) or not (t in p.get("ships", [])):
		t = _start_ship(p)                      # (a yard that has changed since)
	port_id = String(sc[2])
	visited = {port_id: true}
	ship_type = t
	ship_build = {}
	ship_name = ""
	ship_relic = ""
	yard = []
	crew_mix = {"experienced": int(World.ships[t].crew_max)}
	officers = {}
	destination = ""
	fittings = Guns.fit_out({"type": t, "uid": 1, "guns_new": true})                # (armed as the yard would send her out)
	shot = {}
	for g: Dictionary in Guns.sets(fittings):
		for k: String in Guns.gun(g.kind).takes: shot[k] = 200
	Combat.shot_kind = "iron"
	Economy.new_game()                        # the purse (150,000) and provisions for this crew
	arrival = "scenario"
	scenario = String(sc[1])
	travel("res://scenes/main.tscn", "%s, 1502…" % sc[1])


const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]


## The day and month, e.g. "14 Mar" (the game begins on 1 March: World.START_DAY_OF_YEAR; no leap years). No year:
## the game stays in 1502 until the story moves the date on (GUIDE.md, design notes); the seasons go round meanwhile.
func date_text() -> String: return date_of(day)


## The date so many days after the game began.
func date_of(n: int) -> String:
	var d := (World.START_DAY_OF_YEAR + n) % 365
	var m := 0
	while d >= int(MONTH_DAYS[m]):
		d -= int(MONTH_DAYS[m])
		m += 1
	return "%d %s" % [d + 1, MONTHS[m]]


func clock_text() -> String:
	var m := int(minutes)
	return "%02d:%02d" % [m / 60, m % 60]


func period() -> String:
	var h := minutes / 60.0
	if h < 5.0: return "Night"
	if h < 7.0: return "Dawn"
	if h < 12.0: return "Morning"
	if h < 17.0: return "Afternoon"
	if h < 20.5: return "Evening"
	return "Night"

const TOWN_SCENES := {"lisbon": "res://scenes/town.tscn", "lagos": "res://scenes/town.tscn", "porto": "res://scenes/town.tscn", "seville": "res://scenes/town.tscn", "malaga": "res://scenes/town.tscn", "valencia": "res://scenes/town.tscn", "palma": "res://scenes/town.tscn", "ceuta": "res://scenes/town.tscn", "funchal": "res://scenes/town.tscn", "laspalmas": "res://scenes/town.tscn", "barcelona": "res://scenes/town.tscn", "tavira": "res://scenes/town.tscn", "asilah": "res://scenes/town.tscn", "cartagena": "res://scenes/town.tscn", "lacoruna": "res://scenes/town.tscn", "bilbao": "res://scenes/town.tscn", "santacruz": "res://scenes/town.tscn", "nazare": "res://scenes/town.tscn", "sines": "res://scenes/town.tscn", "cagliari": "res://scenes/town.tscn", "ribeira_grande": "res://scenes/town.tscn", "elmina": "res://scenes/town.tscn", "sao_tome": "res://scenes/town.tscn", "santo_domingo": "res://scenes/town.tscn", "puerto_plata": "res://scenes/town.tscn", "angra": "res://scenes/town.tscn", "vila_franca": "res://scenes/town.tscn", "santa_helena": "res://scenes/town.tscn",
	"naples": "res://scenes/town.tscn", "genoa": "res://scenes/town.tscn", "palermo": "res://scenes/town.tscn", "livorno": "res://scenes/town.tscn", "civitavecchia": "res://scenes/town.tscn", "marseille": "res://scenes/town.tscn", "ancona": "res://scenes/town.tscn", "messina": "res://scenes/town.tscn", "ajaccio": "res://scenes/town.tscn", "taranto": "res://scenes/town.tscn", "syracuse": "res://scenes/town.tscn", "brindisi": "res://scenes/town.tscn", "ragusa": "res://scenes/town.tscn", "venice": "res://scenes/town.tscn", "cattaro": "res://scenes/town.tscn", "sebenico": "res://scenes/town.tscn", "spalato": "res://scenes/town.tscn", "zara": "res://scenes/town.tscn", "senj": "res://scenes/town.tscn", "rhodes": "res://scenes/town.tscn", "candia": "res://scenes/town.tscn", "chios": "res://scenes/town.tscn", "famagusta": "res://scenes/town.tscn", "corfu": "res://scenes/town.tscn", "chania": "res://scenes/town.tscn", "monemvasia": "res://scenes/town.tscn", "nauplia": "res://scenes/town.tscn", "malta": "res://scenes/town.tscn", "zante": "res://scenes/town.tscn",
	"bristol": "res://scenes/town.tscn", "calais": "res://scenes/town.tscn", "conwy": "res://scenes/town.tscn", "dublin": "res://scenes/town.tscn", "falmouth": "res://scenes/town.tscn", "galway": "res://scenes/town.tscn", "hull": "res://scenes/town.tscn", "london": "res://scenes/town.tscn", "milford": "res://scenes/town.tscn", "newcastle": "res://scenes/town.tscn", "plymouth": "res://scenes/town.tscn", "southampton": "res://scenes/town.tscn", "waterford": "res://scenes/town.tscn", "yarmouth": "res://scenes/town.tscn",
	"aberdeen": "res://scenes/town.tscn", "ayr": "res://scenes/town.tscn", "dundee": "res://scenes/town.tscn", "edinburgh": "res://scenes/town.tscn", "kirkwall": "res://scenes/town.tscn",
	"brest": "res://scenes/town.tscn", "dieppe": "res://scenes/town.tscn", "saint_malo": "res://scenes/town.tscn",
	"amsterdam": "res://scenes/town.tscn", "antwerp": "res://scenes/town.tscn", "enkhuizen": "res://scenes/town.tscn", "middelburg": "res://scenes/town.tscn",
	"danzig": "res://scenes/town.tscn", "hamburg": "res://scenes/town.tscn", "kolberg": "res://scenes/town.tscn", "konigsberg": "res://scenes/town.tscn", "lubeck": "res://scenes/town.tscn", "memel": "res://scenes/town.tscn", "palanga": "res://scenes/town.tscn", "pernau": "res://scenes/town.tscn", "puck": "res://scenes/town.tscn", "reval": "res://scenes/town.tscn", "riga": "res://scenes/town.tscn", "stettin": "res://scenes/town.tscn", "stralsund": "res://scenes/town.tscn", "visby": "res://scenes/town.tscn", "windau": "res://scenes/town.tscn",
	"abo": "res://scenes/town.tscn", "bergen": "res://scenes/town.tscn", "borg": "res://scenes/town.tscn", "borga": "res://scenes/town.tscn", "copenhagen": "res://scenes/town.tscn", "gavle": "res://scenes/town.tscn", "hafnarfjordur": "res://scenes/town.tscn", "kalmar": "res://scenes/town.tscn", "lodose": "res://scenes/town.tscn", "malmo": "res://scenes/town.tscn", "marstrand": "res://scenes/town.tscn", "oslo": "res://scenes/town.tscn", "rauma": "res://scenes/town.tscn", "ribe": "res://scenes/town.tscn", "skien": "res://scenes/town.tscn", "soderkoping": "res://scenes/town.tscn", "stavanger": "res://scenes/town.tscn", "stockholm": "res://scenes/town.tscn", "tonsberg": "res://scenes/town.tscn", "torshavn": "res://scenes/town.tscn", "trondheim": "res://scenes/town.tscn", "vagan": "res://scenes/town.tscn", "vardo": "res://scenes/town.tscn", "viborg": "res://scenes/town.tscn",
	"ivangorod": "res://scenes/town.tscn", "kholmogory": "res://scenes/town.tscn", "pustozersk": "res://scenes/town.tscn", "solovki": "res://scenes/town.tscn", "varzuga": "res://scenes/town.tscn",
	"algiers": "res://scenes/town.tscn", "bona": "res://scenes/town.tscn", "djerba": "res://scenes/town.tscn", "oran": "res://scenes/town.tscn", "safi": "res://scenes/town.tscn", "tripoli": "res://scenes/town.tscn", "tunis": "res://scenes/town.tscn",
	# Stage 2.65: India and Ceylon
	"mogadishu": "res://scenes/town.tscn", "zeila": "res://scenes/town.tscn", "berbera": "res://scenes/town.tscn", "massawa": "res://scenes/town.tscn", "barawa": "res://scenes/town.tscn", "pate": "res://scenes/town.tscn", "malindi": "res://scenes/town.tscn", "mombasa": "res://scenes/town.tscn", "zanzibar": "res://scenes/town.tscn", "kilwa": "res://scenes/town.tscn", "mozambique": "res://scenes/town.tscn", "sofala": "res://scenes/town.tscn", "sao_bras": "res://scenes/town.tscn", "mpinda": "res://scenes/town.tscn", "gwato": "res://scenes/town.tscn", "rio_cestos": "res://scenes/town.tscn", "serra_leoa": "res://scenes/town.tscn", "niumi": "res://scenes/town.tscn", "bezeguiche": "res://scenes/town.tscn", "arguim": "res://scenes/town.tscn",
	"cambay": "res://scenes/town.tscn", "diu": "res://scenes/town.tscn", "dabhol": "res://scenes/town.tscn", "chaul": "res://scenes/town.tscn", "goa": "res://scenes/town.tscn", "surat": "res://scenes/town.tscn", "calicut": "res://scenes/town.tscn", "cochin": "res://scenes/town.tscn", "colombo": "res://scenes/town.tscn", "quilon": "res://scenes/town.tscn", "cannanore": "res://scenes/town.tscn", "galle": "res://scenes/town.tscn", "jaffna": "res://scenes/town.tscn", "bhatkal": "res://scenes/town.tscn", "masulipatnam": "res://scenes/town.tscn", "pulicat": "res://scenes/town.tscn", "nagapattinam": "res://scenes/town.tscn", "kayal": "res://scenes/town.tscn", "puri": "res://scenes/town.tscn", "chittagong": "res://scenes/town.tscn", "arakan": "res://scenes/town.tscn", "male": "res://scenes/town.tscn",
	"alexandria": "res://scenes/town.tscn", "beirut": "res://scenes/town.tscn", "damietta": "res://scenes/town.tscn", "jaffa": "res://scenes/town.tscn", "jeddah": "res://scenes/town.tscn", "suakin": "res://scenes/town.tscn", "suez": "res://scenes/town.tscn", "tripoli_syria": "res://scenes/town.tscn",
	"antalya": "res://scenes/town.tscn", "azak": "res://scenes/town.tscn", "constantinople": "res://scenes/town.tscn", "durazzo": "res://scenes/town.tscn", "gallipoli": "res://scenes/town.tscn", "gozleve": "res://scenes/town.tscn", "kaffa": "res://scenes/town.tscn", "karystos": "res://scenes/town.tscn", "lepanto": "res://scenes/town.tscn", "modon": "res://scenes/town.tscn", "mytilene": "res://scenes/town.tscn", "ozu": "res://scenes/town.tscn", "salonica": "res://scenes/town.tscn", "sinop": "res://scenes/town.tscn", "smyrna": "res://scenes/town.tscn", "trebizond": "res://scenes/town.tscn", "valona": "res://scenes/town.tscn", "varna": "res://scenes/town.tscn",
	"aden": "res://scenes/town.tscn", "bahrain": "res://scenes/town.tscn", "basra": "res://scenes/town.tscn", "debal": "res://scenes/town.tscn", "hormuz": "res://scenes/town.tscn", "julfar": "res://scenes/town.tscn", "mocha": "res://scenes/town.tscn", "muscat": "res://scenes/town.tscn", "qalhat": "res://scenes/town.tscn", "qatif": "res://scenes/town.tscn", "shihr": "res://scenes/town.tscn", "socotra": "res://scenes/town.tscn", "zafar": "res://scenes/town.tscn",
	"pegu": "res://scenes/town.tscn", "martaban": "res://scenes/town.tscn", "cosmin": "res://scenes/town.tscn", "ayutthaya": "res://scenes/town.tscn", "preynokor": "res://scenes/town.tscn", "ligor": "res://scenes/town.tscn", "tenasserim": "res://scenes/town.tscn", "chanthaburi": "res://scenes/town.tscn", "kampot": "res://scenes/town.tscn", "thanglong": "res://scenes/town.tscn", "panduranga": "res://scenes/town.tscn", "vandon": "res://scenes/town.tscn", "thuanhoa": "res://scenes/town.tscn", "kauthara": "res://scenes/town.tscn", "patani": "res://scenes/town.tscn", "pedir": "res://scenes/town.tscn", "brunei": "res://scenes/town.tscn", "pasai": "res://scenes/town.tscn", "malacca": "res://scenes/town.tscn", "palembang": "res://scenes/town.tscn", "aru": "res://scenes/town.tscn", "kelantan": "res://scenes/town.tscn", "kedah": "res://scenes/town.tscn", "lamuri": "res://scenes/town.tscn", "barus": "res://scenes/town.tscn", "singapura": "res://scenes/town.tscn", "pahang": "res://scenes/town.tscn", "demak": "res://scenes/town.tscn", "tuban": "res://scenes/town.tscn", "kalapa": "res://scenes/town.tscn", "gresik": "res://scenes/town.tscn", "gelgel": "res://scenes/town.tscn", "pasuruan": "res://scenes/town.tscn", "banten": "res://scenes/town.tscn", "japara": "res://scenes/town.tscn", "cebu": "res://scenes/town.tscn", "hitu": "res://scenes/town.tscn", "sulu": "res://scenes/town.tscn", "butuan": "res://scenes/town.tscn", "ternate": "res://scenes/town.tscn", "tidore": "res://scenes/town.tscn", "manila": "res://scenes/town.tscn", "banda": "res://scenes/town.tscn", "nanjing": "res://scenes/town.tscn", "guangzhou": "res://scenes/town.tscn", "dengzhou": "res://scenes/town.tscn", "fuzhou": "res://scenes/town.tscn", "hangzhou": "res://scenes/town.tscn", "quanzhou": "res://scenes/town.tscn", "tianjin": "res://scenes/town.tscn", "ningbo": "res://scenes/town.tscn", "yuegang": "res://scenes/town.tscn", "shanghai": "res://scenes/town.tscn", "qiongzhou": "res://scenes/town.tscn", "hanseong": "res://scenes/town.tscn", "busan": "res://scenes/town.tscn", "yeompo": "res://scenes/town.tscn", "jeju": "res://scenes/town.tscn", "jepo": "res://scenes/town.tscn", "kyoto": "res://scenes/town.tscn", "kagoshima": "res://scenes/town.tscn", "odawara": "res://scenes/town.tscn", "kaminokuni": "res://scenes/town.tscn", "fuchu": "res://scenes/town.tscn", "akamagaseki": "res://scenes/town.tscn", "hirado": "res://scenes/town.tscn", "hakata": "res://scenes/town.tscn", "bonotsu": "res://scenes/town.tscn", "sakai": "res://scenes/town.tscn", "hyogo": "res://scenes/town.tscn", "obama": "res://scenes/town.tscn", "naha": "res://scenes/town.tscn", "ishikari": "res://scenes/town.tscn", "soya": "res://scenes/town.tscn", "yoichi": "res://scenes/town.tscn", "akkeshi": "res://scenes/town.tscn", "shiranushi": "res://scenes/town.tscn",
	"cempoala": "res://scenes/town.tscn", "coatzacualco": "res://scenes/town.tscn", "panuco": "res://scenes/town.tscn", "quiahuiztlan": "res://scenes/town.tscn", "tamiahua": "res://scenes/town.tscn", "tehuantepec": "res://scenes/town.tscn", "tochpan": "res://scenes/town.tscn", "xoconochco": "res://scenes/town.tscn", "campeche": "res://scenes/town.tscn", "chactemal": "res://scenes/town.tscn", "champoton": "res://scenes/town.tscn", "cuzamil": "res://scenes/town.tscn", "ecab": "res://scenes/town.tscn", "potonchan": "res://scenes/town.tscn", "xicalango": "res://scenes/town.tscn", "zama": "res://scenes/town.tscn", "arica": "res://scenes/town.tscn", "chanchan": "res://scenes/town.tscn", "chincha": "res://scenes/town.tscn", "coquimbo": "res://scenes/town.tscn", "pachacamac": "res://scenes/town.tscn", "tumbes": "res://scenes/town.tscn", "jocay": "res://scenes/town.tscn", "puna": "res://scenes/town.tscn", "salango": "res://scenes/town.tscn", "baracoa": "res://scenes/town.tscn", "boca_yuma": "res://scenes/town.tscn", "guanahani": "res://scenes/town.tscn", "guaynia": "res://scenes/town.tscn", "hairouna": "res://scenes/town.tscn", "iere": "res://scenes/town.tscn", "jagua": "res://scenes/town.tscn", "karukera": "res://scenes/town.tscn", "maima": "res://scenes/town.tscn", "waitukubuli": "res://scenes/town.tscn", "yaguana": "res://scenes/town.tscn", "calamar": "res://scenes/town.tscn", "caxinas": "res://scenes/town.tscn", "cerebaro": "res://scenes/town.tscn", "coro": "res://scenes/town.tscn", "cumana": "res://scenes/town.tscn", "gaira": "res://scenes/town.tscn", "guanaja": "res://scenes/town.tscn", "maracaibo": "res://scenes/town.tscn", "nata": "res://scenes/town.tscn", "paraguachoa": "res://scenes/town.tscn", "terarequi": "res://scenes/town.tscn", "veragua": "res://scenes/town.tscn", "acajutibiro": "res://scenes/town.tscn", "cabo_frio": "res://scenes/town.tscn", "guanabara": "res://scenes/town.tscn", "kirimure": "res://scenes/town.tscn", "marajo": "res://scenes/town.tscn", "meiembipe": "res://scenes/town.tscn", "parana_guazu": "res://scenes/town.tscn", "pernambuco": "res://scenes/town.tscn", "porto_seguro": "res://scenes/town.tscn", "sao_vicente": "res://scenes/town.tscn", "aliamapu": "res://scenes/town.tscn", "copiapo": "res://scenes/town.tscn", "ainil": "res://scenes/town.tscn", "arauco": "res://scenes/town.tscn", "chiloe": "res://scenes/town.tscn", "penco": "res://scenes/town.tscn", "aonikenk": "res://scenes/town.tscn", "chupat": "res://scenes/town.tscn", "guaitecas": "res://scenes/town.tscn", "karukinka": "res://scenes/town.tscn", "kawesqar": "res://scenes/town.tscn", "querandi": "res://scenes/town.tscn", "uruguay": "res://scenes/town.tscn", "ushuaia": "res://scenes/town.tscn", "wulaia": "res://scenes/town.tscn",
	"bonavista": "res://scenes/town.tscn", "unamaki": "res://scenes/town.tscn", "kjipuktuk": "res://scenes/town.tscn", "tadoussac": "res://scenes/town.tscn", "pentagoet": "res://scenes/town.tscn", "sowams": "res://scenes/town.tscn", "patuxet": "res://scenes/town.tscn", "manahatta": "res://scenes/town.tscn", "skicoak": "res://scenes/town.tscn", "roanoke": "res://scenes/town.tscn",
	"stadacona": "res://scenes/town.tscn", "hochelaga": "res://scenes/town.tscn",
	"calos": "res://scenes/town.tscn", "matecumbe": "res://scenes/town.tscn", "tocobaga": "res://scenes/town.tscn", "guale": "res://scenes/town.tscn", "saturiwa": "res://scenes/town.tscn", "seloy": "res://scenes/town.tscn", "tequesta": "res://scenes/town.tscn",
	"syuxtun": "res://scenes/town.tscn", "limuw": "res://scenes/town.tscn",
	"skidegate": "res://scenes/town.tscn", "ozette": "res://scenes/town.tscn",
	"lapaha": "res://scenes/town.tscn", "vavau": "res://scenes/town.tscn", "leulumoega": "res://scenes/town.tscn", "safotulafai": "res://scenes/town.tscn",
	"verata": "res://scenes/town.tscn", "lakeba": "res://scenes/town.tscn",
	"opoa": "res://scenes/town.tscn", "papara": "res://scenes/town.tscn", "avarua": "res://scenes/town.tscn", "anaa": "res://scenes/town.tscn", "taiohae": "res://scenes/town.tscn", "atuona": "res://scenes/town.tscn", "rikitea": "res://scenes/town.tscn",
	"waipio": "res://scenes/town.tscn", "kailua": "res://scenes/town.tscn", "lahaina": "res://scenes/town.tscn", "waikiki": "res://scenes/town.tscn",
	"anakena": "res://scenes/town.tscn",
	"tamaki": "res://scenes/town.tscn", "turanganui": "res://scenes/town.tscn", "arahura": "res://scenes/town.tscn",
	"nan_madol": "res://scenes/town.tscn", "leluh": "res://scenes/town.tscn", "hagatna": "res://scenes/town.tscn",
	"hanuabada": "res://scenes/town.tscn", "orokolo": "res://scenes/town.tscn", "kiriwina": "res://scenes/town.tscn", "muyuw": "res://scenes/town.tscn", "dobu": "res://scenes/town.tscn", "amphlett": "res://scenes/town.tscn", "roviana": "res://scenes/town.tscn", "langalanga": "res://scenes/town.tscn", "mele": "res://scenes/town.tscn", "hienghene": "res://scenes/town.tscn", "mare": "res://scenes/town.tscn"}          # (one scene for all: which town it is goes by port_id)


func has_town(id: String) -> bool:
	return TOWN_SCENES.has(id)


## Swap scenes behind the loading screen (Stage 1.71: scripts/loading.gd), which has the new scene's surroundings ready
## before it lifts.
var _travelling := false


func travel(path: String, text: String) -> void:
	if _travelling:
		return          # a second press while the screen is already fading: one trip only
	_travelling = true
	await Loading.travel(path, text)
	_travelling = false
