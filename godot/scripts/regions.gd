class_name Regions
## Stage 1.72: the world's regions as the ear knows them: whose music is played there, what is heard along the shore
## and in the towns. A place belongs to the region of the nearest port within REACH of it (by the port's nation; a
## European trading post overseas belongs to the coast it stands on), else it is open sea. Used by the Music autoload
## and scripts/region_audio.gd; the sounds are made by tools/audio/build_world_music.py and build_region_sounds.py.

const REACH := 7500.0          # metres (5 degrees)

const NATIONS := {
	"iberia": ["Portugal", "Castile", "Aragon"],
	"italy": ["Genoa", "Venice", "Florence", "Papal States", "Ragusa", "Hungary", "Hospitallers"],
	"north": ["England", "France", "Netherlands", "Hanse"],
	"isles": ["Scotland"],
	"baltic": ["Denmark", "Norway", "Sweden", "Pomerania", "Poland", "Teutonic Order", "Livonia", "Lithuania"],
	"russia": ["Muscovy"],
	"levant": ["Ottoman", "Mamluk", "Crimea"],
	"maghreb": ["Morocco", "Tlemcen", "Hafsid"],
	"arabia": ["Tahirid", "Hormuz", "Kathiri", "Mahra", "Jabrid", "Mushasha", "Adal", "Ethiopia"],
	"guinea": ["Jolof", "Mali", "Sapes", "Kru"],
	"kongo": ["Benin", "Kongo"],
	"cape": ["Khoikhoi"],
	"swahili": ["Kilwa", "Mombasa", "Malindi", "Swahili", "Mogadishu"],
	"gujarat": ["Samma", "Gujarat", "Ahmadnagar", "Bijapur", "Bengal"],
	"india": ["Vijayanagara", "Calicut", "Cochin", "Kolathiri", "Venad", "Gajapati", "Jaffna", "Kotte", "Maldives"],
	"siam": ["Arakan", "Pegu", "Ayutthaya", "Cambodia", "Champa"],
	"java": ["Malacca", "Aceh", "Pedir", "Pasai", "Aru", "Barus", "Patani", "Palembang", "Sunda", "Demak", "Gresik", "Tuban", "Majapahit", "Bali"],
	"spice": ["Brunei", "Cebu", "Butuan", "Sulu", "Ternate", "Tidore", "Banda", "Hitu"],
	"china": ["Ming", "DaiViet"],
	"japan": ["Ashikaga", "Hosokawa", "Ouchi", "Shimazu", "So", "Matsura", "Hojo", "Kakizaki"],
	"korea": ["Joseon"],
	"ryukyu": ["Ryukyu"],
	"ainu": ["Ainu"],
	"polynesia": ["Tonga", "Fiji", "Samoa", "Hawaii", "Maui", "Oahu", "Society Islands", "Marquesas", "Tuamotu", "Mangareva", "Rapa Nui", "Rarotonga",
		"Pohnpei", "Kosrae", "Chamorro"],
	"aotearoa": ["Maori"],
	"melanesia": ["Kiriwina", "Dobu", "Motu", "New Georgia", "Malaita", "Efate", "Kanak"],
	"northwest": ["Haida", "Makah", "Chumash"],
	"mexico": ["Aztec", "Totonac", "Huastec", "Zapotec", "Ecab", "Cozumel", "Chetumal", "Campeche", "Champoton", "Chontal", "Pech", "Coatzacualco"],
	"andes": ["Inca", "Manteno", "Chango"],
	"antilles": ["Boriken", "Cuba", "Higuey", "Xaragua", "Jamaica", "Lucayans", "Kalinago"],
	"main": ["Iere", "Tairona", "Kalamari", "Caquetio", "Anu", "Cumanagoto", "Guaiqueri", "Cueva", "Veragua", "Tupinamba", "Tupiniquim", "Potiguara",
		"Caete", "Carijo", "Arua", "Guarani"],
	"woodlands": ["Beothuk", "Mikmaq", "Innu", "Stadacona", "Hochelaga", "Wabanaki", "Wampanoag", "Lenape", "Chesapeake", "Roanoke", "Guale",
		"Timucua", "Tequesta", "Calusa", "Tocobaga"],
	"south": ["Charrua", "Querandi", "Tehuelche", "Selknam", "Yaghan", "Kawesqar", "Chono", "Huilliche", "Mapuche"],
}

## Each region's tunes and how likely each is by day and by night. The crew's own (CREW) are mixed in everywhere, seldom.
const TUNES := {
	"home": {"leaving_the_tagus": [1.0, 0.3], "the_long_swell": [1.0, 0.8], "saltwater_reel": [1.0, 0.2], "lantern_watch": [0.4, 1.6]},
	"iberia": {"the_road_to_seville": [1.0, 0.8], "leaving_the_tagus": [0.9, 0.3], "lantern_watch": [0.2, 1.0]},
	"italy": {"serenissima": [1.0, 0.5], "gardens_of_tlemcen": [0.15, 0.1], "lantern_watch": [0.2, 0.9]},
	"north": {"wool_and_tin": [1.0, 0.8], "saltwater_reel": [0.7, 0.2], "lantern_watch": [0.1, 0.7]},
	"isles": {"the_isles": [1.0, 1.0], "wool_and_tin": [0.4, 0.3]},
	"baltic": {"skerry_light": [1.0, 0.8], "wool_and_tin": [0.4, 0.4]},
	"russia": {"bells_over_the_dvina": [1.0, 1.0], "skerry_light": [0.3, 0.2]},
	"levant": {"the_golden_horn": [1.0, 0.8], "stars_over_ormuz": [0.1, 0.6]},
	"maghreb": {"gardens_of_tlemcen": [1.0, 0.7], "stars_over_ormuz": [0.1, 0.6]},
	"arabia": {"the_nakhoda": [1.0, 0.5], "stars_over_ormuz": [0.4, 1.2]},
	"guinea": {"balafon_at_niumi": [1.0, 0.7], "ivory_and_brass": [0.35, 0.3]},
	"kongo": {"ivory_and_brass": [1.0, 0.8], "balafon_at_niumi": [0.35, 0.3]},
	"cape": {"blue_water": [1.0, 0.6], "the_doldrums": [0.4, 1.0]},
	"swahili": {"kilwa_sands": [1.0, 0.7], "the_nakhoda": [0.4, 0.2], "stars_over_ormuz": [0.0, 0.5]},
	"gujarat": {"sails_of_cambay": [1.0, 1.0], "monsoon_at_calicut": [0.35, 0.25]},
	"india": {"monsoon_at_calicut": [1.0, 0.8], "sails_of_cambay": [0.35, 0.6]},
	"siam": {"river_of_kings": [1.0, 0.9], "moon_over_majapahit": [0.2, 0.4]},
	"java": {"moon_over_majapahit": [1.0, 1.0], "clove_wind": [0.4, 0.2]},
	"spice": {"clove_wind": [1.0, 0.6], "moon_over_majapahit": [0.35, 0.6]},
	"china": {"tribute_ships": [1.0, 0.3], "pearl_river_lanterns": [0.6, 1.3]},
	"japan": {"inland_sea": [1.0, 0.4], "sakai_by_night": [0.4, 1.3]},
	"korea": {"morning_calm": [1.0, 0.9], "inland_sea": [0.2, 0.2]},
	"ryukyu": {"naha_harbour": [1.0, 0.9], "inland_sea": [0.2, 0.2]},
	"ainu": {"tonkori": [1.0, 1.0], "inland_sea": [0.2, 0.2]},
	"polynesia": {"voyaging_canoes": [1.0, 0.4], "nose_flute": [0.5, 1.2]},
	"aotearoa": {"voyaging_canoes": [0.8, 0.4], "nose_flute": [0.8, 1.0]},
	"melanesia": {"garamut": [1.0, 0.8], "nose_flute": [0.2, 0.5]},
	"northwest": {"cedar_coast": [1.0, 0.9], "long_river": [0.2, 0.3]},
	"mexico": {"feathered_serpent": [1.0, 0.8], "areyto": [0.2, 0.2]},
	"andes": {"tumbes_shore": [1.0, 0.9], "the_uttermost_south": [0.1, 0.4]},
	"antilles": {"areyto": [1.0, 0.5], "hammock_and_tide": [0.5, 1.2]},
	"main": {"areyto": [1.0, 0.5], "hammock_and_tide": [0.5, 1.2], "tumbes_shore": [0.1, 0.1]},
	"woodlands": {"long_river": [0.8, 1.0], "longhouse_fire": [1.0, 0.6]},
	"south": {"the_uttermost_south": [1.0, 1.0], "blue_water": [0.4, 0.2]},
	"ocean": {"blue_water": [1.0, 0.6], "the_long_swell": [0.8, 0.6], "saltwater_reel": [0.5, 0.1], "lantern_watch": [0.2, 1.0]},
	"calms": {"the_doldrums": [1.0, 1.0], "blue_water": [0.7, 0.4], "the_long_swell": [0.4, 0.3], "lantern_watch": [0.1, 0.6]},
	"ice": {"ice_blink": [1.0, 1.0], "the_long_swell": [0.25, 0.2]},
}
const CREW := {"leaving_the_tagus": [0.08, 0.02], "the_long_swell": [0.10, 0.08], "saltwater_reel": [0.08, 0.02], "lantern_watch": [0.02, 0.12]}

## What is heard drifting from a town's shore (assets/audio/region/shore_<id>.ogg); none for a region not listed.
const SHORE := {"iberia": "spain", "italy": "italy", "north": "north", "isles": "isles", "baltic": "baltic", "russia": "russia", "levant": "levant",
	"maghreb": "maghreb", "arabia": "arabia", "guinea": "guinea", "kongo": "kongo", "swahili": "swahili", "gujarat": "gujarat", "india": "india",
	"siam": "siam", "java": "java", "spice": "spice", "china": "china", "japan": "japan", "korea": "korea", "ryukyu": "ryukyu", "ainu": "ainu",
	"polynesia": "polynesia", "aotearoa": "polynesia", "melanesia": "melanesia", "northwest": "northwest", "mexico": "mexico", "andes": "andes",
	"antilles": "caribbean", "main": "caribbean", "woodlands": "woodlands", "south": "south"}

const CHRISTIAN := ["iberia", "italy", "north", "isles", "baltic", "russia"]
const AMERICAS := ["northwest", "mexico", "andes", "antilles", "main", "woodlands", "south"]

## Single sounds: how likely; when (d day, n night, t twilight); where: "shore" (within `within` m of land), "town" (near a
## port), "sea" (more than `off` m out; the map measures the coast no farther than 1500 m); `in` the regions that have it or `not_in`;
## `lat` a band of latitudes; `habitat`.
const CALLS := [
	{"s": ["gull_0", "gull_1", "gull_2", "gull_3", "gull_4", "gull_5", "gull_6"], "w": 3.0, "when": "dt", "where": "shore", "within": 1200.0, "abslat": [18.0, 75.0], "high": true},
	{"s": ["tern_0", "tern_1", "tern_2", "tern_3"], "w": 2.0, "when": "dt", "where": "shore", "within": 1200.0, "abslat": [0.0, 35.0], "high": true},
	{"s": ["tern_0", "tern_1", "tern_2", "tern_3"], "w": 2.0, "when": "dt", "where": "shore", "within": 1400.0, "abslat": [58.0, 90.0], "high": true},
	{"s": ["parrot_0", "parrot_1", "parrot_2", "parrot_3"], "w": 1.6, "when": "dt", "where": "shore", "within": 500.0, "habitat": "jungle", "not_in": ["polynesia", "swahili", "arabia"]},
	{"s": ["dove", "dove_1"], "w": 0.8, "when": "dt", "where": "shore", "within": 400.0, "in": ["iberia", "italy", "levant", "maghreb", "arabia", "guinea", "kongo", "swahili", "gujarat", "india"]},
	{"s": ["owl", "owl_1", "owl_2"], "w": 0.8, "when": "n", "where": "shore", "within": 450.0, "habitat": "woods"},
	{"s": ["loon", "loon_1"], "w": 0.8, "when": "nt", "where": "shore", "within": 900.0, "in": ["woodlands", "baltic", "russia", "isles"], "abslat": [43.0, 72.0]},
	{"s": ["eagle", "eagle_1"], "w": 0.6, "when": "d", "where": "shore", "within": 900.0, "in": ["northwest", "woodlands", "baltic", "isles", "ainu"], "high": true},
	{"s": ["howler"], "w": 0.7, "when": "t", "where": "shore", "within": 600.0, "in": ["main", "mexico"], "habitat": "jungle"},
	{"s": ["gibbon"], "w": 0.9, "when": "td", "where": "shore", "within": 600.0, "in": ["java", "siam"], "habitat": "jungle"},
	{"s": ["hyena"], "w": 0.6, "when": "n", "where": "shore", "within": 500.0, "in": ["guinea", "swahili", "cape", "arabia"]},
	{"s": ["penguin_0", "penguin_1"], "w": 1.5, "when": "dt", "where": "shore", "within": 700.0, "in": ["south", "cape"]},
	{"s": ["seal_0", "seal_1", "seal_2"], "w": 1.0, "when": "dtn", "where": "shore", "within": 700.0, "in": ["south", "cape", "northwest", "andes", "isles", "baltic", "ainu", "aotearoa"]},
	{"s": ["albatross"], "w": 1.0, "when": "dt", "where": "sea", "off": 400.0, "lat": [-65.0, -28.0], "high": true},
	{"s": ["whale_blow", "whale_blow_1"], "w": 0.35, "when": "dtn", "where": "sea", "off": 900.0},
	{"s": ["whale_song_0", "whale_song_1"], "w": 0.3, "when": "n", "where": "sea", "off": 1400.0, "calm": true},
	{"s": ["ice_crack_0", "ice_crack_1", "ice_groan"], "w": 2.0, "when": "dtn", "where": "ice"},
	{"s": ["timber_creak"], "w": 1.0, "when": "dtn", "where": "town", "within": 170.0},
	{"s": ["cock", "cock_1"], "w": 1.6, "when": "t", "where": "town", "within": 600.0, "not_in": ["northwest", "mexico", "andes", "antilles", "main", "woodlands", "south", "ainu", "cape"]},
	{"s": ["dog", "dog_1", "dog_2"], "w": 0.6, "when": "tn", "where": "town", "within": 600.0},
	{"s": ["church_bell"], "w": 0.8, "when": "dt", "where": "town", "within": 900.0, "in": CHRISTIAN},
	{"s": ["coppersmith"], "w": 0.8, "when": "d", "where": "town", "within": 420.0, "in": ["levant", "maghreb", "arabia", "swahili", "gujarat", "india", "java"], "not_village": true},
	{"s": ["temple_bell"], "w": 0.7, "when": "dtn", "where": "town", "within": 900.0, "in": ["japan", "korea", "china", "siam"], "not_village": true},
	# Stage 1.90: more of them
	{"s": ["songbird_0", "songbird_1"], "w": 1.3, "when": "dt", "where": "shore", "within": 350.0, "habitat": "woods"},
	{"s": ["crow_0", "crow_1"], "w": 0.8, "when": "dt", "where": "shore", "within": 500.0, "in": ["iberia", "italy", "north", "isles", "baltic", "russia", "japan", "korea", "china", "woodlands", "india"]},
	{"s": ["kite"], "w": 0.6, "when": "d", "where": "shore", "within": 700.0, "in": ["india", "gujarat", "china", "japan", "guinea", "swahili", "arabia", "levant", "iberia"], "high": true},
	{"s": ["wolf"], "w": 0.35, "when": "n", "where": "shore", "within": 500.0, "in": ["russia", "baltic", "woodlands", "northwest", "ainu"]},
	{"s": ["monkey"], "w": 0.7, "when": "dt", "where": "shore", "within": 450.0, "in": ["india", "java", "siam", "spice", "guinea", "kongo", "main", "mexico", "japan"], "habitat": "jungle"},
	{"s": ["cicada"], "w": 0.9, "when": "d", "where": "shore", "within": 350.0, "abslat": [0.0, 42.0], "not_in": ["south", "andes"]},
	{"s": ["frogs_0", "frogs_1"], "w": 0.9, "when": "nt", "where": "shore", "within": 350.0, "habitat": "jungle"},
	{"s": ["camel"], "w": 0.5, "when": "dt", "where": "town", "within": 200.0, "in": ["maghreb", "arabia", "levant", "gujarat"]},
	{"s": ["donkey"], "w": 0.5, "when": "dt", "where": "town", "within": 220.0, "in": ["iberia", "italy", "maghreb", "levant", "arabia", "swahili"]},
	{"s": ["sheep", "goat"], "w": 0.6, "when": "dt", "where": "town", "within": 200.0, "in": ["iberia", "italy", "north", "isles", "baltic", "maghreb", "levant", "arabia", "gujarat"]},
	{"s": ["sparrows"], "w": 0.9, "when": "dt", "where": "town", "within": 170.0, "not_in": ["south", "polynesia", "aotearoa"]},
	{"s": ["hammer", "adze"], "w": 1.0, "when": "d", "where": "town", "within": 200.0, "not_village": true},
	{"s": ["cart"], "w": 0.7, "when": "dt", "where": "town", "within": 150.0, "in": ["iberia", "italy", "north", "isles", "baltic", "russia", "levant", "maghreb", "india", "gujarat", "china"], "not_village": true},
	{"s": ["hawker_0", "hawker_1"], "w": 0.8, "when": "d", "where": "town", "within": 130.0, "not_village": true},
	{"s": ["fish_leap"], "w": 0.8, "when": "dtn", "where": "sea", "off": 60.0},
	{"s": ["dolphins"], "w": 0.45, "when": "dt", "where": "sea", "off": 250.0, "abslat": [0.0, 55.0]},
	{"s": ["petrel"], "w": 0.5, "when": "nt", "where": "sea", "off": 500.0},
]

static var _of := {}


static func of_nation(n: String) -> String:
	if _of.is_empty():
		for r in NATIONS:
			for m in NATIONS[r]: _of[m] = r
	return _of.get(n, "")


## The region a port's shore belongs to.
static func of_port(p: Dictionary) -> String:
	var r := of_nation(p.nation)
	if r == "iberia":                           # Portuguese and Castilian posts overseas
		var lat := World.latitude(float(p.dock[1]))
		if lat < 26.0:
			var lon := World.longitude(float(p.dock[0]))
			return "antilles" if lon < -40.0 else ("guinea" if lon < 5.0 else "kongo")
	return r


## The nearest port and how far it is: [port, metres] (the world is round: x wraps).
static func nearest_port(at: Vector2) -> Array:
	var best := {}
	var d := INF
	for p in World.ports:
		var q := Vector2(World.wrap_dx(float(p.dock[0]) - at.x), float(p.dock[1]) - at.y).length_squared()
		if q < d:
			d = q
			best = p
	return [best, sqrt(d)]


## Stage 2.56: the seas, each with a tune of its own (tools/audio/build_sea_music.py), heard only out of sight of a coast (Music.offshore); by day, by night.
const SEAS := {
	"atlantic": {"westering": [1.0, 0.5]}, "mediterranean": {"middle_sea": [1.0, 0.6]}, "north_sea": {"grey_water": [1.0, 0.6]}, "caribbean": {"trade_wind_islands": [1.0, 0.4], "westering": [0.3, 0.2]},
	"indian": {"monsoon_road": [1.0, 0.6]}, "china": {"south_of_the_five_isles": [1.0, 0.8]}, "java": {"between_the_islands": [1.0, 0.7]}, "south_sea": {"the_star_path": [1.0, 0.9]},
	"north_pacific": {"black_current": [1.0, 0.8]}, "southern": {"the_empty_quarter_of_the_sea": [1.0, 0.8]}, "arctic": {"ice_blink": [0.8, 0.8], "grey_water": [0.6, 0.3]},
}
const NIGHT_SEA := {"stars_over_deep_water": [0.0, 0.9]}

## Which sea that is.
static func sea_at(at: Vector2) -> String:
	var lat := World.latitude(at.y)
	var lon := fposmod(World.longitude(at.x) + 180.0, 360.0) - 180.0
	if lat < -40.0: return "southern"
	if lat > 66.0: return "arctic"
	if lon > -6.0 and lon < 42.0 and lat > 30.0 and lat < 47.5 and not (lon < 0.0 and lat > 43.0): return "mediterranean"
	if lon > -12.0 and lon < 31.0 and lat > 49.5: return "north_sea"
	if lon > -98.0 and lon < -60.0 and lat > 8.5 and lat < 30.5: return "caribbean" if not (lon > -84.0 and lat < 9.5 or lat < 17.0 and lon < -92.0 or lat < 12.0 and lon < -84.5) else "south_sea"
	if lon > -70.0 and lon < 20.0 or lon <= -60.0 and lon > -82.0 and lat > 25.0: return "atlantic"
	if lon >= 20.0 and lon < 99.0: return "indian"
	if lon >= 99.0 and lon < 132.0 and lat < 6.0 and lat > -14.0: return "java"
	if lon >= 99.0 and lon < 123.5 and lat >= 6.0 and lat < 42.0: return "china"
	if lon >= 99.0 and lon < 116.0 and lat <= -14.0: return "indian"
	return "north_pacific" if lat > 24.0 else "south_sea"


## The region whose music belongs at a place: a people's coast, or "ocean", "calms" (the doldrums) or "ice".
static func at_place(at: Vector2) -> String:
	var lat := World.latitude(at.y)
	var n := nearest_port(at)
	if n[1] < 3000.0:
		return of_port(n[0])                      # (Vardo and Ushuaia live beside the ice, not on it)
	if lat > 70.0 or lat < -58.0 or icy(at):
		return "ice"
	if n[1] < REACH:
		return of_port(n[0])
	return "calms" if absf(lat) < 11.0 else "ocean"


## Ice on the water or the land close by?
static func icy(at: Vector2) -> bool:
	if World.on_ice(at.x, at.y): return true
	for k in 8:
		if World.on_ice(at.x + cos(k * TAU / 8.0) * 1500.0, at.y + sin(k * TAU / 8.0) * 1500.0): return true
	return false


## What the land hereabouts sounds like: "ice", "dry", "palm", "jungle" or "woods".
static func habitat(at: Vector2, region: String) -> String:
	var lat := World.latitude(at.y)
	var lon := World.longitude(at.x)
	if region == "ice": return "ice"
	if World.climate(lon, lat).y > 0.45: return "dry"
	if lon > 113.0 and lon < 142.0 and lat < -17.0 and lat > -36.0: return "dry"        # Australia's west
	if region in ["polynesia", "antilles"] and absf(lat) < 30.0: return "palm"
	return "jungle" if absf(lat) < 23.5 else "woods"


## {tune: weight} for a region by day or night, the crew's own tunes mixed in.
static func tunes(region: String, night: bool) -> Dictionary:
	if region.begins_with("sea:"):                       # (Stage 2.56: "sea:<which>:<the region it is nearest to>": its own before all, and still something of the others)
		var of_ := tunes(region.get_slice(":", 2), night)
		for t in of_: of_[t] = float(of_[t]) * 0.45
		for d: Dictionary in [SEAS.get(region.get_slice(":", 1), {}), NIGHT_SEA]:
			for t: String in d: of_[t] = maxf(float(of_.get(t, 0.0)), 1.6 * float(d[t][1 if night else 0]))
		return of_
	var out := {}
	var i := 1 if night else 0
	for t in CREW: out[t] = CREW[t][i]
	var own: Dictionary = TUNES.get(region, TUNES.home)
	for t in own: out[t] = maxf(out.get(t, 0.0), own[t][i])
	return out
