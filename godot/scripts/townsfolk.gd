class_name Townsfolk
extends Node3D
## Lisbon's residents. Everyone has a home (a bed in one of the townhouses) and a job, and follows the clock:
##   night          asleep in bed (tavern and inn staff keep late hours and sleep through the morning instead)
##   early morning  pottering about at home
##   day            at work: shopkeepers at their counters, guards, shipwrights, clerks, vendors, stevedores…
##                  or, for townsfolk without a trade, shopping at the market and hearing Mass at midday
##   evening        home again, or a cup of wine at the tavern or the inn first
## Walking uses a navigation mesh baked from the town's collision, so people use doors and stairs.
## Stage 1.78: for a whole town (some 160 people). Those indoors out of the player's sight aren't drawn, and those far
## off move and are posed less often, so the number about costs little.

const FIRST := ["João", "Pedro", "Afonso", "Diogo", "Duarte", "Fernão", "Gonçalo", "Lopo", "Martim", "Nuno", "Rodrigo", "Vasco",
	"Álvaro", "Bartolomeu", "Estêvão", "Gil", "Henrique", "Lourenço", "Rui", "Tomé", "Simão", "Jorge", "Brás", "Aires"]
const LAST := ["Pires", "Eanes", "Fernandes", "Gonçalves", "Lopes", "Martins", "Dias", "Vaz", "Correia", "Barbosa", "Teixeira",
	"Coelho", "Soares", "Rodrigues", "Cabral", "Nunes", "Mendes", "Rocha", "Pacheco", "Serrão"]
const FIRST_F := ["Maria", "Inês", "Catarina", "Isabel", "Beatriz", "Leonor", "Joana", "Brites", "Filipa", "Guiomar", "Violante",
	"Margarida", "Constança", "Branca", "Teresa", "Mécia", "Clara", "Ana", "Antónia", "Helena"]
const TOWN_TITLES := ["Townsman", "Cooper", "Rope-maker", "Sailmaker", "Carpenter", "Fisherman", "Water-carrier", "Mason"]
const MUSLIM_TITLES := ["Townsman", "Porter", "Rope-maker", "Sailmaker", "Carpenter", "Fisherman", "Water-carrier", "Mason", "Student", "Pedlar"]          # (Stage 2.64)
const MUSLIM_WOMEN := ["Townswoman", "Laundress", "Seamstress", "Spinner", "Water-carrier", "Midwife"]
const WOMEN_TITLES := ["Townswoman", "Laundress", "Seamstress", "Fishwife", "Baker", "Spinner", "Water-seller"]
## character model per kind: [root name in crew.glb, part prefix]. Sailors are men only (here: the stevedores).
const ARMED := ["Palace Guard", "Watchman", "Night Watchman", "Town Guard"]
const BEARING := ["Palace Guard", "Watchman", "Town Guard"]
const SPEED := 1.6
const ADULTS := 130
const CHILDREN := 30
const ADULTS_CITY := 190          # Stage 2.26: in a town of streets, with a shop at every other door
const CHILDREN_CITY := 36
const FAR_FROM := 18.0           # metres past which a person is drawn as one simple mesh
const DRAW_TO := 150.0          # metres past which nobody is drawn
const NIGHT_KEYS := ["Tavern", "Inn"]          # houses that never shut: two keepers, by turns (Stage 2.65)

var walk: TownWalk
var nav_map: RID
var titles := {}                                # building key -> keeper title
var rng := RandomNumberGenerator.new()
var people: Array = []
var homes := {}                                 # key -> {beds: [], spots: [], residents: [], role, trade}
var places := {}                                # empty name -> {pos, yaw, pose, key, taken}
var keeper_places := {}
var shop_points: Array = []
var dock_points: Array = []
var serve_points: Array = []
var play_points: Array = []
var rings: Array = []           # Stage 1.82: where people stop to talk (TownWalk._gatherings)
var _t := 0.0
var life: DockLife               # Stage 2.62: the ships at the quay, and the ways aboard them (null: none)
var _check := 0
var teleports := 0              # people who couldn't find a path (debug)
var trips := 0
var speed_mul := 1.0            # testing: walk faster along with a sped-up clock


## Everybody in a town is made from its seed: Lisbon's is the year.
func seed_() -> int:
	return 1502 if walk == null or walk.pid == "lisbon" else 1502 + absi(hash(walk.pid)) % 1000000


## Stage 2.34: how many live here, and from where, as the town's entry in data/town_layouts.json has it ("folk").
func _census(what: String, else_: Variant) -> Variant:
	if walk == null or walk.plan.layout == null: return else_
	if walk.plan.layout.finished():                       # (a town that says nothing of it: by how many houses it has)
		var n: int = walk.plan.layout.spec.buildings.size()
		else_ = {"adults": clampi(int(n * 0.7), 12, 190), "children": clampi(int(n * 0.14), 3, 36), "dock": clampi(int(n / 16.0), 2, 10)}.get(what, else_)
	return walk.plan.layout.spec.get("folk", {}).get(what, else_)


func setup(data: Dictionary, p_nav: RID, p_titles: Dictionary) -> void:
	nav_map = p_nav
	titles = p_titles
	rng.seed = seed_()
	homes = data.homes
	places = data.places
	keeper_places = data.keepers
	shop_points = data.shop
	dock_points = data.dock
	serve_points = data.serve
	play_points = data.play
	rings = data.get("gather", [])
	handy = data.get("handy", {})
	if life:
		for d: Dictionary in life.decks:
			if not d.ring.is_empty(): _add_ring(d.ring)
	_reach()
	_assign()
	_stock()


## Stage 2.37: a workbench that the furniture has shut in is worked at from as near as one can get to it.
func _reach() -> void:
	if walk == null: return
	NavigationServer3D.map_force_update(nav_map)
	for nm: String in places:
		if not nm.contains("_Work_"): continue
		var v: Dictionary = places[nm]
		var b: int = walk.plan.building_at(Vector2(v.pos.x, v.pos.z))
		if b < 0: continue
		var h: Dictionary = walk.plan.buildings[b]
		var out: Vector2 = h.sill + h.az * 0.8
		var way := TownWalk.way(nav_map, Vector3(out.x, walk.ground_y(out), out.y), v.pos)
		if way.is_empty(): continue
		var end := way[-1]
		if Vector2(end.x, end.z).distance_to(Vector2(v.pos.x, v.pos.z)) > 0.75 and absf(end.y - v.pos.y) < 1.0: v.pos = Vector3(end.x, v.pos.y, end.z)


## A few people a call (the loading screen); returns the share who are up and about.
func spawn_some(minutes: float) -> float:
	for i in 4:
		if _coming.is_empty(): return 1.0
		var c: Array = _coming.pop_front()
		var p := _add_person(c[0], c[1])
		_set_activity(p, _activity(p, minutes), true)
	return 0.99 * people.size() / maxf(1.0, people.size() + _coming.size())


var _coming: Array = []         # [job, {home, bed}] yet to be made


func _assign() -> void:
	var keys := homes.keys()
	keys.sort()
	for i in range(keys.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = keys[i]; keys[i] = keys[j]; keys[j] = tmp
	var free := {}                              # home -> its beds still empty
	for k in keys: free[k] = (homes[k].beds as Array).duplicate()
	var heads := {}                             # home -> the surname of whoever came first
	var settle := func(job: Dictionary, key: String) -> void:
		if not heads.has(key): heads[key] = _names("last", LAST)[rng.randi() % _names("last", LAST).size()]
		job["surname"] = heads[key] if job.role != "guard" else _names("last", LAST)[(hash(key) + _coming.size() * 7) % _names("last", LAST).size()]          # (comrades, not brothers)
		_coming.append([job, {"home": key, "bed": free[key].pop_front()}])
	# jobs, and who does them in Lisbon c. 1502 (sex: M man, W woman, S sailor-dressed man, N noble)
	var jobs: Array = []
	for key in ["Palace", "Shipyard", "Foundry", "Guild", "Market", "Tavern", "Inn", "Church", "Outfitter", "Bank", "Apothecary", "Chartmaker", "Council", "Hospital", "Store"]:
		if keeper_places.has(key):
			var sex := "N" if key == "Palace" else ("W" if key in ["Market", "Inn"] and not muslim() else "M")
			jobs.append({"role": "keeper", "key": key, "place": key + "_Keeper", "title": titles.get(key, "Keeper"), "sex": sex, "live": key})
			if key == "Church" and faith() != "": jobs[-1]["of"] = _faith_in(key)
			if key in NIGHT_KEYS: _by_turns(jobs)
	for key: String in _more_keepers():                      # (Stage 2.34: a second tavern, a second inn)
		var role: String = keeper_places[key].role
		jobs.append({"role": "keeper", "key": role, "post": key, "place": key + "_Keeper", "title": titles.get(role, "Keeper"), "sex": "M" if role in ["Inn", "Church", "Shipyard", "Foundry", "Guild", "Bank", "Council", "Hospital"] or muslim() else "W", "live": key})
		if role in ["Church", "Chapel"] and faith() != "":       # (Stage 2.66: each house of prayer by one of its own faith)
			var its := _faith_in(key)
			jobs[-1].merge({"sex": "M", "of": its, "title": {"": "Priest", "islam": "Imam" if role == "Church" else "Muezzin", "hindu": "Temple Priest", "buddha": "Bhikkhu" if not _census("region", "") in FAR_EAST else "Buddhist Monk", "elders": "Keeper of the Shrine", "tao": "Taoist Priest", "sages": "Master of Rites", "kami": "Shrine Priest", "sun": "Priest"}[its]}, true)
		if role in NIGHT_KEYS: _by_turns(jobs)
	var place_names := places.keys()
	place_names.sort()
	var vendor := 0
	for nm in place_names:
		var pl: Dictionary = places[nm]
		if not String(nm).contains("_Work_"): continue
		match pl.key:
			"Palace": jobs.append({"role": "post", "key": "Palace", "place": nm, "title": pl.get("title", "Palace Guard"), "sex": "N" if pl.get("title", "") in ["Gentleman of the Court", "Royal Cosmographer"] else "M"})
			"Shipyard": jobs.append({"role": "post", "key": "Shipyard", "place": nm, "title": "Shipwright", "sex": "M"})
			"Foundry": jobs.append({"role": "post", "key": "Foundry", "place": nm, "title": "Gunsmith", "sex": "M"})
			"Guild": jobs.append({"role": "post", "key": "Guild", "place": nm, "title": "Clerk of the Casa" if walk == null or walk.pid == "lisbon" else TownNames.clerk(walk.pid), "sex": "M"})
			"Guard": jobs.append({"role": "post", "key": "Guard", "place": nm, "title": "Watchman", "sex": "M"})
			"Store", "Timber": jobs.append({"role": "post", "key": pl.key, "place": nm, "title": "Warehouseman" if pl.key == "Store" else "Sawyer", "sex": "M"})
			_ when pl.get("title", "") == "Watchman": jobs.append({"role": "post", "key": "Guard", "place": nm, "title": "Watchman", "sex": "M"})
			"Trade":
				var w: bool = (pl.trade == "weaver" or (pl.trade == "baker" and rng.randf() < 0.5)) and not muslim()
				jobs.append({"role": "post", "key": "Trade", "place": nm, "title": "Joiner" if muslim() and pl.trade == "cooper" else TownRooms.TRADE_TITLE[pl.trade], "sex": "W" if w else "M", "live": pl.home})
			"Market":
				var w := vendor % 3 != 2 if not muslim() else vendor % 4 == 2
				jobs.append({"role": "post", "key": "Market", "place": nm, "title": "Market Woman" if w else "Market Vendor", "sex": "W" if w else "M"})
				vendor += 1
	for i in 2 * keeper_places.keys().filter(func(k: String) -> bool: return k.begins_with("Tavern")).size(): jobs.append({"role": "serve", "key": "Tavern", "shift": "early" if i % 2 == 0 else "late", "live": "Tavern", "title": "Serving Girl" if not muslim() else "Serving Man", "sex": "W" if not muslim() else "M"})
	for i in int(_census("dock", 10)):
		jobs.append({"role": "dock", "key": "Quay", "title": "Stevedore", "sex": "S"})
	var city: bool = walk != null and walk.plan.layout != null
	# (Stage 2.36: and some whose work is in the streets, by the water and at the wells, however many workshops there are: these had taken up all who lived here)
	var all_: int = maxi(int(_census("adults", ADULTS_CITY if city else ADULTS)), jobs.size() + clampi(jobs.size() / 5, 6, 34))
	var size_: String = walk.plan.layout.spec.get("size", "port") if city else "port"          # (Stage 2.65: the watch, and those who are about by night)
	for i in {"capital": 5, "port": 3, "village": 1}.get(size_, 3): jobs.append({"role": "watch", "key": "Guard", "shift": "watch", "title": "Night Watchman", "sex": "M"})
	for i in {"capital": 7, "port": 4, "village": 2}.get(size_, 4): jobs.append({"role": "shopper", "key": "", "shift": "owl", "sex": "M", "title": (TOWN_TITLES if not muslim() else MUSLIM_TITLES)[rng.randi() % (TOWN_TITLES if not muslim() else MUSLIM_TITLES).size()]})
	if walk != null and not walk.guard.is_empty():            # (Stage 2.68: and its guard, by turns: half of them by day, half by night; some of them on the walls)
		var S := TownGuard.size_of(walk)
		var men := clampi(mini(int(S.men), int(all_ * 0.2)), 2, 16)
		var aloft_: int = mini(mini(int(S.wall), walk.guard.tracks.size() * 2), men / 2)
		all_ += men                                              # (besides those who live there: a small town had been left with hardly anybody but guards)
		var near_ := _guardhouses(free)
		for i in men:
			var j := {"role": "guard", "key": "Guard", "shift": "gday" if i % 2 == 0 else "gnight", "title": "Town Guard", "sex": "M", "track": (i / 2) % walk.guard.tracks.size() if i < aloft_ else -1}
			if not near_.is_empty(): j["live"] = near_[i / 3 % near_.size()]
			jobs.append(j)
	while jobs.size() < all_:
		var w := rng.randf() < (0.62 if not muslim() else 0.34)
		jobs.append({"role": "shopper", "key": "", "sex": "W" if w else "M",
			"title": (WOMEN_TITLES[rng.randi() % WOMEN_TITLES.size()] if w else TOWN_TITLES[rng.randi() % TOWN_TITLES.size()]) if not muslim() else (MUSLIM_WOMEN[rng.randi() % MUSLIM_WOMEN.size()] if w else MUSLIM_TITLES[rng.randi() % MUSLIM_TITLES.size()])})
	var hands: Array = []                                     # (Stage 2.62: and the captain's own people, who live aboard)
	for i in (life.hands() if life else 0): hands.append({"role": "crew", "key": "Ship", "title": "Seaman" if i > 0 else "Boatswain", "sex": "S"})
	for k: String in homes:                                   # (Stage 2.65: in an inn or a tavern a bed or two stay free for whoever pays; the two keepers have one between them if there are too few)
		if not homes[k].role in NIGHT_KEYS: continue
		var beds: Array = free[k]
		homes[k]["guest"] = []
		for i in (0 if beds.size() < 2 else 1 if beds.size() < 6 else 2): homes[k].guest.append(beds.pop_back())
		if beds.size() == 1 or beds.size() < 4 and not homes[k].guest.is_empty(): beds.insert(1, beds[0])
	# those whose work is where they live move in first; then somebody into every house, then a second, a third
	var rest: Array = []
	for j in jobs:
		if j.has("live") and not (free.get(j.live, []) as Array).is_empty(): settle.call(j, j.live)
		else: rest.append(j)
	for round_ in 6:
		for k in keys:
			if rest.is_empty(): break
			var n: int = (homes[k].beds as Array).size() - (free[k] as Array).size()
			if n <= round_ and not (free[k] as Array).is_empty(): settle.call(rest.pop_front(), k)
	if not hands.is_empty() and not homes.has("_ship"): homes["_ship"] = {"beds": [], "spots": [], "residents": [], "role": "", "trade": ""}
	for j: Dictionary in hands: _coming.append([j, {"home": "_ship", "bed": {}}])
	# children in the beds left over
	var children := 0
	for k in keys:
		if children >= int(_census("children", CHILDREN_CITY if city else CHILDREN)): break
		if (free[k] as Array).is_empty() or homes[k].role != "": continue
		for c in (2 if (free[k] as Array).size() > 1 and rng.randf() < 0.4 else 1):
			var girl := rng.randf() < 0.5
			settle.call({"role": "child", "key": "", "sex": "G" if girl else "B", "title": "Girl" if girl else "Boy"}, k)
			children += 1


## Stage 2.68: the houses nearest the guard's posts, in which they live, two or three together.
func _guardhouses(free: Dictionary) -> Array:
	if walk.guard.posts.is_empty(): return []
	var at: Array = []
	for k: String in homes:
		if homes[k].role != "" or homes[k].trade != "" or (free[k] as Array).size() < 2: continue
		var q: Vector3 = free[k][0].pos
		var d := INF
		for v: Dictionary in walk.guard.posts: d = minf(d, (v.pos as Vector3).distance_to(q))
		at.append([d, k])
	at.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	return at.slice(0, 6).map(func(a: Array) -> String: return a[1])


## Stage 2.64: do the people of this town pray toward Mecca?
func muslim() -> bool:
	return faith() == "islam" and not walk.plan.layout.kit.has("share")


## Stage 2.65: whose is the greatest house of prayer here: "islam", "hindu", "buddha", "" (Christian); kit: data/kits/<culture>.json. In Gujarat and Bengal a sultan rules and most of those he rules pray elsewhere (`share`).
func faith() -> String:
	return walk.faith() if walk != null else ""


## Whether he goes to the greatest house of prayer, or to one of the others.
func _of_the_house(p: Dictionary) -> bool:
	var region: String = (p.look as Dictionary).get("region", "")
	if muslim(): return _faithful(p)
	if faith() in ["", "buddha", "elders", "tao", "sages", "sun"]: return true
	return absi(hash([p.id, "faith"])) % 100 < int(float(walk.plan.layout.kit.get("share", 0.82)) * 100.0)


## Stage 2.67: in a Muslim town: whoever is of the town itself, or comes from another such land.
func _faithful(p: Dictionary) -> bool:
	var region: String = (p.look as Dictionary).get("region", "")
	return region in FAITHFUL or region == _census("region", "")


const AFRICAN := ["guinea", "kongo", "cape"]
const FAITHFUL := ["levant", "maghreb", "arabia"]
const GODLY := {"": [["Yeshaq", "Tekle", "Kidane", "Gebre"], ["Mikael", "Haylu", "Maryam"]], "islam": [["Ahmad", "Ibrahim", "Yusuf", "Hasan", "Zayn", "Musa", "Ismail", "Khalil"], ["Shaykh", "Sayyid", "Qazi", "Maulavi"]], "hindu": [["Shankara", "Narayana", "Vishnu", "Damodara", "Raghava", "Keshava", "Govinda", "Madhava"], ["Bhatta", "Sharma", "Dikshita", "Acharya"]]}
const INDIAN := ["gujarat", "india"]
const WINDS := ["siam", "java", "spice"]          # (Stage 2.71: below the winds)
const EASTERN := ["vietnam", "china", "korea", "japan", "ryukyu", "ainu"]
const NEW_WORLD := ["mexico", "antilles", "main", "andes", "south", "woodlands", "northwest", "polynesia", "aotearoa", "melanesia"]          # (Stage 2.74)
const FAR_EAST := ["china", "korea", "japan", "ryukyu", "ainu"]          # (Stage 2.73)

func _dress_there(job: Dictionary, was: String) -> String:
	if job.title in ARMED: return "" if _census("region", "") in AFRICAN else "guard_winds" if _census("region", "") in WINDS else "guard_east"
	if job.role == "keeper" and (job.key == "Church" or job.has("of")): return "imam" if job.get("of", "islam") == "islam" else "monk"
	if job.role == "keeper" and job.key in ["Guild", "Bank", "Council", "Store", "Hospital", "Apothecary", "Chartmaker", "Palace"]: return "rich"
	return "" if was in ["noble"] else was


static var _people_names := {}

## Stage 2.64: what people are called here (data/people_names.json; `ours`: Portugal's). which: "m", "f", "last"; from: a stranger's part of the world.
func _names(which: String, ours: Array, from := "") -> Array:
	if walk == null or walk.pid == "lisbon": return ours
	if _people_names.is_empty(): _people_names = JSON.parse_string(FileAccess.get_file_as_string("res://data/people_names.json"))
	var N := _people_names
	var key := ""
	if from != "": key = N.regions.get(from, "")
	else: key = N.ports.get(walk.pid, N.nations.get(World.port_by_id(walk.pid).get("nation", ""), ""))
	return N[key][which] if key != "" else ours


## Stage 2.73: in China, Korea and Japan the family goes before the man.
func _whole_name(first: String, last: String, region: String) -> String:
	var N := _people_names
	if N.is_empty(): return "%s %s" % [first, last]
	var key: String = N.regions.get(region, "") if region != _census("region", "") else N.ports.get(walk.pid, N.nations.get(World.port_by_id(walk.pid).get("nation", ""), ""))
	return "%s %s" % ([last, first] if key != "" and N[key].get("family_first", false) else [first, last])


## Whose house of prayer that is: "islam", "hindu", "buddha", or "" a church.
func _faith_in(key: String) -> String:
	for b: Dictionary in walk.plan.buildings:
		if b.key != key: continue
		if b.meta.type == "church": return ""
		if String(b.meta.get("role", "")) in ["Mosque", "Mosque_Small"]: return "islam"
		var of_: Dictionary = walk.plan.layout.kit.get("faith_of", {}) if walk.plan.layout else {}          # (Stage 2.73: the shrines of Japan, beside its temples)
		if of_.has(String(b.meta.get("role", ""))): return of_[String(b.meta.role)]
		return "hindu" if faith() == "islam" and walk.plan.layout.kit.has("share") else faith()
	return faith()


func _more_keepers() -> Array:
	var l: Array = keeper_places.keys().filter(func(k: String) -> bool: return keeper_places[k].get("role", k) != k or k == "Chapel" and faith() != "")          # (Stage 2.67: the first chapel had been left without)
	l.sort()
	return l


func _add_person(job: Dictionary, b: Dictionary) -> Dictionary:
	# (Stage 1.83) Lisbon's own people, and a few of the many who came there: Genoese and Flemings, Moors, and Africans
	var region: String = "iberia" if job.role == "crew" else _census("region", "iberia")          # (Stage 2.64: whoever keeps a shop or plies a trade is of the town as well: they had all been dressed in Iberia)
	var roll := rng.randf()
	if job.role in ["shopper", "dock"]: region = "guinea" if roll < 0.07 else ("maghreb" if roll < 0.11 else ("north" if roll < 0.16 else ("italy" if roll < 0.20 else "iberia")))
	var from: Array = _census("from", [])                 # (Stage 2.34: [[people, share]...], the rest its own)
	if not from.is_empty() and job.role in ["shopper", "dock"]:
		region = _census("region", "iberia")
		for e: Array in from:
			roll -= float(e[1])
			if roll < 0.0: region = e[0]; break
	elif walk != null and walk.pid != "lisbon": region = _census("region", "iberia")          # (Stage 2.67: who comes to Lisbon doesn't come to a village at the Cape)
	if walk != null and (walk.pid == "mpinda" and job.role == "keeper" and job.key == "Church" or walk.pid == "arguim" and job.get("of", "x") == ""): region = "iberia"          # (Stage 2.67: a friar from Portugal)
	var who: String = {"W": "woman", "B": "boy", "G": "girl"}.get(job.sex, "man")
	var dress: String = {"N": "noble", "S": "sailor"}.get(job.sex, "")
	if muslim() and (region in FAITHFUL or region == _census("region", "")): dress = _dress_there(job, dress)
	elif region in AFRICAN and job.title in ARMED: dress = ""
	elif region in INDIAN and job.title in ARMED: dress = "guard_india"
	elif region in WINDS and job.title in ARMED: dress = "guard_winds"
	elif region in EASTERN and job.title in ARMED: dress = {"korea": "guard_korea", "japan": "guard_japan", "ryukyu": "guard_ryukyu", "ainu": "guard_ainu"}.get(region, "guard_china")
	elif region in NEW_WORLD and job.title in ARMED: dress = "guard_" + region
	elif job.title in ARMED: dress = "guard"
	elif job.role == "keeper" and (job.key == "Church" or job.has("of")): dress = {"": "monk", "islam": "imam", "hindu": "priest", "buddha": "bhikkhu" if not region in FAR_EAST else "monk_east", "elders": "rich" if not region in ["antilles", "main"] else "piache", "tao": "taoist", "sages": "scholar", "kami": "kannushi", "sun": "priest_andes" if region == "andes" else "priest_mexico"}[job.get("of", faith())]
	elif (region in INDIAN or region in AFRICAN or region in WINDS or region in EASTERN or region in NEW_WORLD) and job.role == "keeper": dress = "rich" if job.key in ["Guild", "Bank", "Council", "Store", "Hospital", "Apothecary", "Chartmaker", "Palace"] else ""
	elif job.role == "keeper" and job.key == "Hospital": dress = "monk"
	elif job.role == "keeper" and job.key in ["Guild", "Bank", "Council", "Store"]: dress = "rich"
	elif job.role == "keeper" and job.key in ["Apothecary", "Chartmaker"]: dress = String(job.key).to_lower()
	elif job.title == "Baker" and who == "man": dress = "baker"
	var own := RandomNumberGenerator.new()                  # (his looks by themselves: how faces are made is not to change who goes where)
	own.seed = seed_() * 7919 + people.size()
	var m := CharacterRig.spawn(Clothing.look(region, who, dress, own))
	add_child(m.node)
	var looks := {"Palace Guard": "stern", "Clerk of the Casa": "cool"}
	# Stage 2.54: what sort of person he is, and with it, more likely than not, the face he has and how he walks
	var self_ := RandomNumberGenerator.new()
	self_.seed = own.seed + 77003
	var nature := Personality.choose(job, m.look.get("old", false), self_)
	var from_ := str(own.state)
	var face_: String = looks.get(job.title, Personality.KINDS[nature].face if self_.randf() < 0.7 else "")
	CharacterRig.randomize_face(m, own, face_)
	var female: bool = job.sex in ["W", "G"]
	var strange: String = region if region != _census("region", "iberia") or walk == null or walk.pid == "lisbon" else ""          # (a stranger has a name from where he comes from: Stage 2.64)
	var firsts := _names("f" if female else "m", FIRST_F if female else FIRST, strange)
	var first: String = firsts[rng.randi() % firsts.size()]
	if job.has("of") and GODLY.has(job.of) and (region in INDIAN or walk.pid == "massawa"):                # (Stage 2.66: no Haridas is an imam)
		var g: Array = GODLY[job.of]
		first = g[0][own.randi() % g[0].size()]
		if not (g[1] as Array).is_empty(): job["surname"] = g[1][own.randi() % g[1].size()]
	if strange != "" and not walk == null and walk.pid != "lisbon":
		var lasts := _names("last", LAST, strange)
		job["surname"] = lasts[own.randi() % lasts.size()]
	while String(job.get("shift", "")) in ["night", "late"] and firsts.size() > 3 and homes[b.home].residents.any(func(q: Dictionary) -> bool: return String(q.name).begins_with(first + " ")): first = firsts[own.randi() % firsts.size()]          # (Stage 2.65)
	CharacterRig.set_gait(m, Personality.gait(nature, job.role == "child", _gait_of(job, m, own), self_), own)
	var p := m
	var kind_: Dictionary = Personality.KINDS[nature]
	p.merge({
		"face_from": [from_, face_], "up_till": 0.0, "trade": places.get(job.get("place", ""), {}).get("trade", ""),
		"nature": nature, "voice": int(kind_.voice) if self_.randf() < 0.55 else self_.randi() % 4, "tempo": float(kind_.tempo) * self_.randf_range(0.93, 1.07), "clk": self_.randf() * 50.0,
		"hurry": 1.0, "loiter": 0.0, "in_talk": false, "move": {}, "sprang": 0.0,
		"id": people.size(), "name": _whole_name(first, job.get("surname", _names("last", LAST)[rng.randi() % _names("last", LAST).size()]), region),
		"title": job.title, "role": job.role, "key": job.key, "post": job.get("post", job.key), "place": job.get("place", ""), "sex": job.sex,
		"home": b.home, "bed": b.bed, "shift": job.get("shift", ""), "rise_by": 0.0, "late_by": 0.0,
		"jitter": rng.randf_range(-25.0, 25.0), "tavern_goer": rng.randf() < 0.4 and job.sex in ["M", "S"] and job.role != "keeper",
		"act": "", "target": {}, "path": PackedVector3Array(), "pi": 0, "arrived": true, "idle_t": 0.0,
		"wait": 0.0, "tries": 0, "seat": "", "talk_t": 0.0, "phase": rng.randf() * TAU,
		"deck": -1, "lift": 0.0, "off_at": 0, "on_at": 1000000, "last_deck": -1, "load": {}, "berth": {}, "haul": "", "haul_t": 0.0, "doing": "", "doing_t": 0.0, "key_was": "", "mix": 0.0, "fetched": false,
		"bp": Vector2.ZERO, "br": 0.2 if job.role == "child" else (0.3 if job.role == "dock" else BodySpace.R), "bw": 1.0, "bpush": 0.0,
		"y": 0.0, "d": INF, "from": Vector2.INF, "stand": Vector2.ZERO, "held": 0.0, "held_d": INF, "replans": 0, "back": 0.0, "gave": false,
		"beside": false, "strayed": false, "give_way": 0.0, "shoved": 0.0, "say_until": 0.0, "says": 0, "heed": 0.0, "pitch": rng.randf_range(0.9, 1.12), "turn": false,
		"aloft": false, "track": job.get("track", -1), "beat": people.size() * 3, "acc": 0.0, "skip": 1, "at": -1, "seen": true,
		"speed": float(m.gait.pace) * lerpf(1.0, float(kind_.pace), 0.6), "lane": own.randf(),
	}, true)
	p.goer = p.tavern_goer
	var hrs := Personality.hours(nature, self_)              # (Stage 2.65; who keeps a shop opens it when the others do, within the half hour)
	p.rise_by = hrs[0] * (0.25 if job.role == "keeper" else 1.0)
	p.late_by = hrs[1] * (0.4 if job.role == "keeper" else 1.0)
	# seen from beyond FAR_FROM he is one mesh in one material (CharacterRig.far_mesh); a stevedore has another with his arms round a load
	CharacterRig.walk_pose(p, 0.0, 0.0, 0.0)
	p["far"] = CharacterRig.far_mesh(p)
	if job.role == "dock":
		TownPoses.grasp(p, "crate", TownPoses._trunk(p) * TownPoses.laden_at(p, "crate"), false)
		p["fars"] = [p.far, CharacterRig.far_mesh(p)]
		(p.fars[1] as MeshInstance3D).visible = false
		p.node.add_child(p.fars[1])
	p["is_far"] = false
	# (near to, it stands in for his shadow: one thing to draw, not ten)
	CharacterRig.shadows(p, false)
	for mi: MeshInstance3D in (p.parts.Hips as Node3D).find_children("*", "MeshInstance3D", true, false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(p.far as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	p.node.add_child(p.far)
	homes[b.home].residents.append(p)
	people.append(p)
	return p


## Stage 1.92: how he goes about, by what he is and how he is made.
func _gait_of(job: Dictionary, m: Dictionary, own: RandomNumberGenerator) -> String:
	var some := func(a: Array) -> String: return a[own.randi() % a.size()]
	if job.sex == "B": return some.call(["skip", "scamper", "scamper", "easy"])
	if job.sex == "G": return some.call(["skip", "skip", "scamper", "easy"])
	if job.title in ARMED: return "march"
	if job.role == "dock": return "laden" if own.randf() < 0.7 else "swagger"
	if job.sex == "N" or job.role == "keeper" and job.key in ["Church", "Guild", "Bank", "Palace"]: return "stately"
	if m.look.get("old", false): return some.call(["shuffle", "shuffle", "weary", "stroll"])
	if job.sex == "W": return some.call(["demure", "graceful", "graceful", "easy", "brisk", "skirts", "stroll"] if m.look.wear.has("legs") else ["graceful", "easy", "brisk", "demure"])
	if job.sex == "S" or String(job.title).contains("ailor") or String(job.title) in ["Fisherman", "Pilot", "Boatman"]: return "swagger"
	return some.call(["easy", "easy", "brisk", "stroll", "swagger", "weary", "brisk"])


# ------------------------------------------------------------------ the daily round
func _activity(p: Dictionary, minutes: float) -> String:
	if p.shift != "": return _shift(p, minutes)
	var t := fposmod(minutes - float(p.jitter), 1440.0)
	if p.role == "keeper" and p.key == Quests.awaited(): return "work"          # Stage 1.87: he waits up for the captain
	if p.role == "crew": return "crew"
	# Stage 2.65: nobody keeps quite his neighbour's hours: `rise_by` and `late_by` are how much later than most he gets up and goes to bed (Personality.hours)
	var up := 330.0 + float(p.rise_by)                          # 05:30
	var down := 1320.0 + float(p.late_by)                       # 22:00
	if t < up and t + 1440.0 < down: t += 1440.0             # (past midnight, and still about)
	if p.role == "child":
		if t < 390.0 + float(p.rise_by) * 0.4 or t >= 1260.0 + float(p.late_by) * 0.25: return "sleep"          # 21:00–06:30
		if t < 480.0 or (t >= 720.0 and t < 810.0) or t >= 1080.0: return "home"
		return "play"
	if t < up or t >= down: return "sleep"
	var start := 450.0 + float(p.rise_by)
	if t < start:                                            # 05:30–07:30 (Stage 2.36: and for some, the day's water first)
		if t > start - 50.0 and _fetches(p): return "draw"
		return "gather" if float(p.rise_by) < -40.0 and int(p.id) % 3 == 0 and p.role != "keeper" and t > up + 25.0 else "home"          # (a turn in the cool of the morning)
	var work_end := (1140.0 if p.role == "keeper" else 1110.0) + float(p.rise_by) * 0.5
	if p.role == "keeper" and p.key == "Church":
		if t < 1200.0: return "work"
	elif p.role == "shopper":
		var s := t - float(p.rise_by)
		if s < 510.0: return "draw" if _fetches(p) else "home"
		if s < 690.0: return "shop"
		if t < 780.0: return "church" if not muslim() or p.sex != "W" or not _faithful(p) else "shop"
		if s < 840.0: return "home"
		if s < 1050.0: return "shop"
	elif t < work_end:
		# (Stage 2.29: who has a stall or a workshop leaves it now and then for a word with the neighbours: in a town of trades there were
		# hardly any others about to stand and talk)
		if p.role in ["post", "dock"] and p.sex != "W" and t > 722.0 and t < 765.0 and int(p.id) % 4 == 1 and muslim() and _faithful(p): return "church"          # (Stage 2.64: the noon prayer)
		if p.role == "post" and p.key in ["Trade", "Market"] and t > start + 60.0 and (int(t / 25.0) + int(p.id)) % 5 == 0: return "gather"
		return "work"
	if p.tavern_goer and t < down - 30.0: return "tavern"
	if p.role != "keeper" and int(p.id) % 5 < 2 and t < 1215.0 + float(p.late_by) * 0.6: return "gather"      # out for the air till dusk
	if float(p.late_by) > 60.0 and p.role != "keeper" and t > 1200.0 and t < down - 20.0 and (int(t / 35.0) + int(p.id)) % 3 == 0: return "gather"          # (and those who can't sleep, again)
	return "home"


## Stage 2.65: those who take turns. A house that never shuts has two keepers, by day and by night, and both sleep under its roof; the watch goes its rounds from dusk till dawn, and there are
## always a few whom the night suits better than the day.
func _shift(p: Dictionary, minutes: float) -> String:
	var t := fposmod(minutes, 1440.0)
	if p.role == "keeper" and p.key == Quests.awaited(): return "work" if p.shift == "day" else ("sleep" if t >= 480.0 and t < 960.0 else "home")
	match String(p.shift):
		"day":
			if t >= 390.0 and t < 1110.0: return "work"      # 06:30–18:30
			return "sleep" if t >= 1290.0 or t < 325.0 else "home"
		"night":
			if t >= 1110.0 or t < 390.0: return "work"
			return "sleep" if t >= 465.0 and t < 955.0 else "home"          # 07:45–15:55
		"early":                                                                # the girls at table
			if t >= 400.0 and t < 960.0: return "work"
			return "sleep" if t >= 1275.0 or t < 340.0 else "home"
		"late":
			if t >= 870.0 or t < 60.0: return "work"
			return "sleep" if t >= 95.0 and t < 620.0 else "home"
		"gday":                                                                 # the guard (Stage 2.68): 06:00-18:00, and the other half of it from then on
			if t >= 360.0 and t < 1080.0: return "guard"
			if t >= 1125.0 and t < 1230.0: return "tavern" if p.tavern_goer else "gather" if int(p.id) % 3 == 0 else "home"
			return "sleep" if t >= 1290.0 or t < 325.0 else "home"
		"gnight":
			if t >= 1080.0 or t < 360.0: return "guard"
			if t >= 930.0 and t < 1035.0 and int(p.id) % 2 == 0: return "gather"
			return "sleep" if t >= 420.0 and t < 900.0 else "home"
	t = fposmod(minutes - float(p.jitter), 1440.0)                                # "watch", "owl"
	if t >= 1230.0 or t < 330.0: return "watch"
	if p.shift == "owl" and t >= 1080.0: return "tavern" if p.tavern_goer else "gather"
	return "sleep" if t >= 400.0 and t < 870.0 else ("home" if t < 1000.0 or t >= 1080.0 else "shop")


## Stage 2.36: one in five of those without a shop goes for water before the day's work, if the town has a well or a fountain.
func _fetches(p: Dictionary) -> bool:
	return (p.role == "shopper" or p.role == "post" and p.sex == "W" and p.key == "Trade") and int(p.id) % 5 == 1 and not (handy.get("well", []) as Array).is_empty()


## Those with a trade that is plied out of doors, and where (town_walk.gd _handy).
const CRAFT := {"Laundress": "wash", "Water-carrier": "well", "Water-seller": "well", "Fisherman": "fish", "Carpenter": "timber", "Rope-maker": "rope", "Sailmaker": "net",
	"Cooper": "staves", "Fishwife": "net", "Mason": "timber"}

func _craft(p: Dictionary) -> Dictionary:
	var kind: String = CRAFT.get(p.title, "")
	if kind == "wash" and not handy.has(kind): kind = "well"             # (no washing place: at the fountain)
	if kind == "" or not handy.has(kind): return {}
	return _pick(handy[kind], p, false)


## A bench, if one is free. The old like one best.
func _bench(p: Dictionary, share: float) -> Dictionary:
	if not handy.has("bench") or rng.randf() > (0.45 if p.look.get("old", false) else share): return {}
	return _pick(handy.bench, p, false)


# ------------------------------------------------------------------ Stage 2.36: the stevedores and their loads
# There are so many crates, kegs and sacks on the quay, each lying before one of the places along it. A stevedore goes to one, takes it up, carries it to a place that is
# free, sets it down, gets his breath, and goes for the next. The loads stay where they were put down.

var handy := {}                 # what is done where about the town: "well", "wash", "net", "fish", "timber", "rope", "staves", "bench" -> [{pos, yaw, pose}]
var berths: Array = []          # {place, ground: Transform3D, load: {} or one of loads, want: who is on his way to it, or -1}
var loads: Array = []           # {node, kind, body}
var hauled := 0                 # loads set down so far (tests)

func _stock() -> void:
	var men := _coming.filter(func(c: Array) -> bool: return c[0].role == "dock").size()
	if men == 0 or walk == null: return
	for v: Dictionary in walk.berths():
		var before := (v.pos as Vector3) - Vector3(sin(v.yaw), 0, cos(v.yaw)) * 0.62
		if not walk.free_at(Vector2(before.x, before.z)): continue
		berths.append({"place": v, "ground": Transform3D(Basis(Vector3.UP, v.yaw), before), "load": {}, "want": -1})
	if life:                                                  # (Stage 2.62: as many again on the decks of the ships)
		for d: Dictionary in life.decks: berths.append_array(d.berths)
	var own := RandomNumberGenerator.new()
	own.seed = seed_() + 236
	for i in mini(men * 2, berths.size() / 2):
		var b: Dictionary = berths[(i * 2 + (own.randi() % 2)) % berths.size()]
		if not b.load.is_empty(): continue
		var kind: String = ["crate", "sack", "keg", "sack", "crate"][own.randi() % 5]
		var node := HandProps.instance(kind)
		node.visibility_range_end = DRAW_TO
		add_child(node)
		var body := StaticBody3D.new()
		body.collision_layer = BODY_LAYER                     # (solid to the captain, like the people)
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = TownPoses.LOADS[kind]
		cs.shape = box
		cs.position.y = box.size.y * 0.5
		body.add_child(cs)
		node.add_child(body)
		var l := {"node": node, "kind": kind, "body": body}
		loads.append(l)
		_lay(l, b)


func _lay(l: Dictionary, b: Dictionary) -> void:
	b.load = l
	b.want = -1
	l.node.transform = b.ground
	l.node.visible = true
	l.body.collision_layer = BODY_LAYER


func _let_go(p: Dictionary) -> void:
	if not p.berth.is_empty() and int(p.berth.want) == int(p.id): p.berth.want = -1
	p.berth = {}


## Where a stevedore goes next.
func _dock_place(p: Dictionary) -> Dictionary:
	_let_go(p)
	var here: Vector3 = p.node.global_position
	var full: bool = p.load.is_empty()
	if full and rng.randf() < 0.14:
		var q := _join(p, ["quay", "deck"])
		if not q.is_empty(): return q
	var best := {}
	var score := -INF
	for b: Dictionary in berths:
		if int(b.want) >= 0 or b.load.is_empty() == full: continue
		var on: int = b.get("deck", -1)
		if on >= 0 and life.decks[on].shut: continue
		var d := here.distance_to(b.place.pos)
		var s: float = -d if full else -absf(d - 24.0)           # (the nearest of the loads; and some way with it)
		if full: s += 9.0 if on != int(p.last_deck) else 0.0
		elif (on >= 0) != (int(p.last_deck) >= 0): s += 22.0          # (Stage 2.62: what lay on the quay goes aboard, and what was aboard comes ashore)
		s += rng.randf() * 12.0
		if s > score:
			score = s
			best = b
	if best.is_empty(): return _pick(dock_points, p)
	best.want = p.id
	p.berth = best
	return best.place


## Taking up what lies before him, or setting down what he carries.
func _haul(p: Dictionary, delta: float) -> void:
	var node: Node3D = p.node
	var off := angle_difference(node.rotation.y, float(p.target.yaw))
	if absf(off) > 0.05:                                        # (he turns to it first)
		node.rotation.y += clampf(off, -4.5 * delta * speed_mul, 4.5 * delta * speed_mul)
		if float(p.haul_t) == 0.0 and absf(off) > 0.4:
			_walk_show(p, delta)
			return
	var up: bool = p.haul == "lift"
	var l: Dictionary = p.berth.load if up else p.load
	p.haul_t = minf(1.0, float(p.haul_t) + delta * speed_mul / 2.3)
	var u: float = p.haul_t if up else 1.0 - float(p.haul_t)
	if up: l.body.collision_layer = 0
	if p.seen and not p.is_far:
		TownPoses.lift(p, l.node, l.kind, p.berth.ground, u, _t)
		_show(p, "haul", _t + p.phase * 3.0, false, delta)
	if float(p.haul_t) < 1.0: return
	p.haul = ""
	p.last_deck = int(p.berth.get("deck", -1))
	if up:
		p.load = l
		p.berth.load = {}
		_let_go(p)
		p.target = _target_for(p, p.act)
		_go(p)
		_laden_show(p)
	else:
		var b: Dictionary = p.berth
		p.load = {}
		_lay(l, b)
		p.berth = {}
		hauled += 1
		p.idle_t = rng.randf_range(4.0, 13.0)
		p.doing = ["brow", "hips", "", "brow"][rng.randi() % 4]
		p.doing_t = 60.0


func _laden_show(p: Dictionary) -> void:
	if p.load.is_empty(): return
	(p.load.node as Node3D).visible = p.seen
	if p.seen: TownPoses.carry(p, p.load.node, p.load.kind)


func _target_for(p: Dictionary, act: String) -> Dictionary:
	var to := _place_for(p, act)
	if not to.is_empty(): return to
	to = _pick(homes[p.home].spots, p)                     # (nowhere to do it: he stays at home)
	return to if not to.is_empty() else p.bed


func _place_for(p: Dictionary, act: String) -> Dictionary:
	var h: Dictionary = homes[p.home]
	match act:
		"sleep":
			p.tavern_goer = p.goer
			return p.bed
		"home":
			return _pick(h.spots, p) if not h.spots.is_empty() else p.bed
		"work":
			match p.role:
				"keeper": return keeper_places[p.post]
				"post": return places[p.place]
				"dock": return _dock_place(p)
				"serve": return _pick(serve_points, p)
		"watch": return _round(p)
		"guard": return TownGuard.next(self, p)
		"draw":                                            # to the well, and home with it
			p.fetched = not p.fetched
			var w: Dictionary = _pick(handy.well, p, false) if p.fetched and handy.has("well") else {}
			if not w.is_empty(): return w
			return _pick(h.spots, p) if not h.spots.is_empty() else p.bed
		"crew": return _at_ease(p)
		"gather":
			if life and rng.randf() < 0.16:                          # (Stage 2.62: aboard one of the ships, for a look about)
				var v := _pick(_decks_free("looks"), p, false)
				if not v.is_empty(): return v
			if p.role == "post" and rng.randf() < 0.3:               # (a line in the water, if he has nobody to talk to)
				var f := _pick(handy.get("fish", []), p, false)
				if not f.is_empty(): return f
			var s := _bench(p, 0.14)
			if not s.is_empty(): return s
			var r := _join(p, ["square", "street", "quay", "garden", "deck"])
			return r if not r.is_empty() else _pick(shop_points, p)
		"shop":
			if rng.randf() < 0.42:
				var c := _craft(p)
				if not c.is_empty(): return c
			var s := _bench(p, 0.04)
			if not s.is_empty(): return s
			# between one stall and the next, a word with somebody
			if rng.randf() < 0.55:
				var r := _join(p, ["square", "street", "quay", "garden", "deck"])
				if not r.is_empty(): return r
			return _pick(shop_points, p)
		"play":
			return _pick(play_points, p)
		"church", "tavern":
			var prefixes := ["Church_Patron"] if act == "church" else ["Tavern_Patron", "Inn_Patron"]
			var free: Array = []
			for nm in places:
				if places[nm].key == "Trade": continue
				if act == "church" and faith() != "" and places[nm].get("others", false) == _of_the_house(p): continue          # (each to his own)
				for pre in prefixes:
					if String(nm).begins_with(pre) and places[nm].taken == -1:
						free.append(nm)
			if not free.is_empty():
				var nm: String = free[rng.randi() % free.size()]
				places[nm].taken = p.id
				p.seat = nm
				return places[nm]
			if act == "church": return _pick(shop_points, p)
			# every seat taken: a few drink standing, the rest go home (there are the serving girls to think of)
			var standing := 0
			for q in people: if q.act == "tavern" and q.seat == "" and not is_same(q, p): standing += 1
			var at: Dictionary = _pick(serve_points, p, false) if standing < 4 else {}
			if not at.is_empty(): return at
			p.act = "home"
			p.tavern_goer = false
			if not h.spots.is_empty(): return _pick(h.spots, p)
	return p.bed


## Stage 2.65: by night: from the quay to a square and on through the streets; now and then a word with whoever else is up.
func _round(p: Dictionary) -> Dictionary:
	if rng.randf() < (0.22 if p.shift == "watch" else 0.45):
		var r := _join(p, ["square", "street", "quay"])
		if not r.is_empty(): return r
	if p.shift == "owl" and rng.randf() < 0.25:
		var f := _pick(handy.get("fish", []) + handy.get("bench", []), p, false)
		if not f.is_empty(): return f
	var all_: Array = dock_points + shop_points
	for g: Dictionary in rings:
		if not g.kind in ["street", "square"]: continue
		var v: Dictionary = (g.spots[0] as Dictionary).duplicate()          # (to stop at, not to stand and wait for company)
		v.erase("ring")
		all_.append(v)
	return _pick(all_, p)


func _by_turns(jobs: Array) -> void:
	jobs[-1]["shift"] = "day"
	jobs.append((jobs[-1] as Dictionary).merged({"shift": "night", "title": "Night " + String(jobs[-1].title), "sex": "M"}, true))


## Stage 2.62: all the places of that sort on the ships at the quay.
func _decks_free(what: String, own := false) -> Array:
	var out: Array = []
	for d: Dictionary in life.decks: if not d.shut and d.own == own: out.append_array(d[what])
	return out


## One of the captain's hands, with nothing to do: round the crate, by the rail, with the others; or down on the quay for a while.
func _at_ease(p: Dictionary) -> Dictionary:
	var ashore: bool = int(p.deck) < 0
	if not ashore and int(p.id) % 3 != 0 and rng.randf() < 0.22:
		var q := _join(p, ["quay"])
		if not q.is_empty(): return q
	if rng.randf() < 0.35:
		var q := _join(p, ["own"])
		if not q.is_empty(): return q
	var idle := _decks_free("idle", true)
	var to := _pick(idle.filter(func(v: Dictionary) -> bool: return v.pose == "sit"), p, false) if rng.randf() < 0.45 else {}
	if to.is_empty(): to = _pick(idle + _decks_free("looks", true), p, false)
	if to.is_empty(): to = _join(p, ["own", "quay"])
	return to if not to.is_empty() else (p.target if not p.target.is_empty() else _pick(dock_points, p))


## Stage 2.64: a circle on a deck, whose places know whose they are: without that all who came had been given the first of them, and stood in one another.
func _add_ring(ring: Dictionary) -> void:
	for v: Dictionary in ring.spots: v["ring"] = rings.size()
	rings.append(ring)


## The captain has changed ships: his hands go over to the new one, and whoever was aboard one that had to make room is ashore.
func move_aboard(was: Array, now: Dictionary, gone: Array) -> void:
	for d: Dictionary in life.decks:
		if d.shut: continue
		if not d in was and not gone.any(func(s: Dictionary) -> bool: return s.node == d.ship): continue
		life.shut(d)
		for b: Dictionary in d.berths: if not b.load.is_empty(): (b.load.node as Node3D).visible = false
	if not now.is_empty() and not now.ring.is_empty(): _add_ring(now.ring)
	for p in people:
		if p.role == "crew" or int(p.deck) >= 0 and life.decks[p.deck].shut or int(p.target.get("deck", -1)) >= 0 and life.decks[p.target.deck].shut:
			p.deck = -1
			_set_activity(p, p.act, true)


## One of these places that nobody else has, or is on his way to.
func _pick(list: Array, p: Dictionary, must := true) -> Dictionary:
	if list.is_empty(): return {}                          # (Stage 2.34: a village has no shop, or no square)
	var k := rng.randi() % list.size()
	for i in mini(list.size(), 14):
		var v: Dictionary = list[(k + i * 7) % list.size()] if list.size() % 7 != 0 else list[(k + i) % list.size()]
		var free := true
		for q in people:
			if is_same(q, p) or q.target.is_empty(): continue
			var d: Vector3 = (q.target.pos as Vector3) - (v.pos as Vector3)
			if absf(d.x) < 0.6 and absf(d.z) < 0.6 and absf(d.y) < 1.0:
				free = false
				break
		if free: return v
	return list[k] if must else {}


# ------------------------------------------------------------------ Stage 1.80: keeping clear of each other
# Everyone near the captain has a body (body_space.gd). Those who walk go round whoever stands in the way, on the walkable
# ground only; those who stand make way and step back afterwards; the seated and the sleeping stay put. The captain is one
# of the bodies too, and for him the nearest people are solid (BODY_LAYER): he bumps into them, and they move aside.

const MIND := 45.0              # metres from the captain within which people mind each other
const CELL := 1.7
const BODY_LAYER := 4
const SOLID := 8                # how many of those nearest him the captain can bump into
var squeezes := 0               # times someone hopelessly held up slipped past (tests)
var _cells := {}
var _minding: Array = []
var _cap := {"bp": Vector2.INF, "br": 0.36,                # (a little more than his body: they make way before he is up against them)
	 "bw": 0.0, "y": 0.0, "id": -1}
var _solid: Array = []


func _gather(player_pos: Vector3) -> void:
	_cells.clear()
	_minding.clear()
	_cap.bp = Vector2(player_pos.x, player_pos.z)
	_cap.y = player_pos.y
	_cells[Vector2i((_cap.bp as Vector2 / CELL).floor())] = [_cap]
	for p in people:
		if not p.seen or float(p.d) > MIND or p.aloft: continue
		var at: Vector3 = p.node.global_position
		p.bp = Vector2(at.x, at.z)
		p.y = at.y
		_minding.append(p)
		if int(p.deck) >= 0: continue                                 # (aboard: a deck is not the quay, and its places are set well apart)
		var c := Vector2i(((p.bp as Vector2) / CELL).floor())
		if _cells.has(c): _cells[c].append(p)
		else: _cells[c] = [p]
	# (Stage 2.36: and the loads on the ground, to be gone round)
	for i in berths.size():
		var b: Dictionary = berths[i]
		if b.load.is_empty() or b.has("deck"): continue
		var o: Vector3 = b.ground.origin
		if o.distance_squared_to(player_pos) > MIND * MIND: continue
		if not b.has("thing"): b["thing"] = {"bp": Vector2(o.x, o.z), "br": 0.24, "bw": 0.0, "y": o.y, "id": 100000 + i, "arrived": true, "held": 0.0}
		_cells.get_or_add(Vector2i(((b.thing.bp as Vector2) / CELL).floor()), []).append(b.thing)


## Whoever is within a couple of steps of him, on his storey. Leaving a seat or making for one, he may brush past others
## who are sitting there: the furniture is set closer than people walk.
func _around(p: Dictionary) -> Array:
	var out: Array = []
	var at: Vector2 = p.bp
	var c := Vector2i((at / CELL).floor())
	var brush: bool = at.distance_to(p.from) < 1.3 or p.target.pose in ["sit", "sleep"] and at.distance_to(Vector2(p.target.pos.x, p.target.pos.z)) < 1.5
	for j in range(-1, 2):
		for i in range(-1, 2):
			for o: Dictionary in _cells.get(c + Vector2i(i, j), []):
				if is_same(o, p) or absf(float(o.y) - float(p.y)) > 1.2: continue
				if brush and float(o.bw) == 0.0 and int(o.id) >= 0: continue
				if float(o.get("thin", 0.0)) > 0.0: continue
				if (o.bp as Vector2).distance_squared_to(at) < 2.6: out.append(o)
	return out


## Whether there is room for a person there: floor under him, no wall, furniture or edge of the quay where he would be.
var _room: PhysicsShapeQueryParameters3D

func _roomy(q: Vector2, y: float) -> bool:
	if _room == null:
		_room = PhysicsShapeQueryParameters3D.new()
		var c := CylinderShape3D.new()
		c.radius = 0.12
		c.height = 1.1 if walk == null or not walk.any_low() else 0.7
		_room.shape = c
		_room.collision_mask = 1 | TownWalk.EDGE_LAYER
	var sp := get_world_3d().direct_space_state
	_room.transform.origin = Vector3(q.x, y + 0.40 + (_room.shape as CylinderShape3D).height * 0.5, q.y)
	if not sp.intersect_shape(_room, 1).is_empty(): return false
	return not sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 0.5, q.y), Vector3(q.x, y - 0.45, q.y), 1)).is_empty()


func _can_go(from: Vector2, to: Vector2, p: Dictionary) -> bool:
	if _roomy(to, p.y): return true
	if p.arrived or p.path.is_empty() or p.pi >= p.path.size():
		# standing close up against a table or a counter: anywhere there is nothing in between
		if _roomy(from, p.y): return false
		var over := to + (to - from).normalized() * 0.12
		for h: float in [0.35, 1.0]:
			if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(from.x, float(p.y) + h, from.y), Vector3(over.x, float(p.y) + h, over.y), 1 | TownWalk.EDGE_LAYER)): return false
		return true
	# a place set close against something, the last step to it and the first one back; and never stuck in a wall
	var nxt: Vector3 = p.path[p.pi]
	var goal := Vector2(nxt.x, nxt.z)
	if to.distance_to(goal) >= from.distance_to(goal): return false
	return to.distance_to(Vector2(p.target.pos.x, p.target.pos.z)) < 1.9 or from.distance_to(p.from) < 1.9 or not _roomy(from, p.y)


## Walking among others: one frame of it. Returns where he gets to.
func _walk_round(p: Dictionary, others: Array, left: float, delta: float) -> Vector3:
	var node: Node3D = p.node
	var pos := node.global_position
	var nxt: Vector3 = p.path[p.pi]
	var goal := Vector2(nxt.x, nxt.z)
	var last: bool = p.pi == p.path.size() - 1
	var from: Vector2 = p.bp
	# Stage 2.43: three seconds in one place: a step back, one aside, and a new way (Unstuck)
	if Unstuck.busy(p):
		var s: Dictionary = Unstuck.step(p, delta * speed_mul, others, func(a: Vector2, b: Vector2, _q: Dictionary) -> bool: return _roomy(b, p.y))
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-(s.face as Vector2).x, -(s.face as Vector2).y), minf(1.0, delta * 6.0))
		p.phase += CharacterRig.steps(p, s.went, absf(s.went) / maxf(delta, 0.001))
		p.strayed = true
		if s.done: _go.call_deferred(p)
		return Vector3(p.bp.x, pos.y, p.bp.y)
	# (Stage 2.54: lower than the way he should be on: up out of it)
	if float(p.held) > 0.8 and nxt.y > pos.y + Climbing.LOW and _climb_out(p, goal, nxt.y): return pos
	var fast_ := Unstuck.watch(p, delta * speed_mul)
	if fast_ and nxt.y > pos.y + 0.25 and _climb_out(p, goal, nxt.y): return pos
	if fast_ and not Unstuck.begin(p, goal):
		var way: Array = Array(p.path).slice(int(p.pi), mini(p.path.size(), int(p.pi) + 4)).map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.z))
		var to: Vector2 = Unstuck.landing(p, way, others, func(q: Vector2) -> bool: return _roomy(q, nxt.y))
		Unstuck.reset(p)
		if to != Vector2.INF:
			teleports += 1
			p.bp = to
			p.strayed = false
			_go.call_deferred(p)
			return Vector3(to.x, nxt.y, to.y)
	p.thin = maxf(0.0, float(p.get("thin", 0.0)) - delta)
	if float(p.thin) > 0.0: others = others.filter(func(o: Dictionary) -> bool: return int(o.id) < 0)
	if float(p.back) > 0.0:
		# letting someone by: a few steps back the way he came
		p.back = float(p.back) - delta
		var b: Vector3 = p.path[maxi(0, int(p.pi) - 1)]
		goal = Vector2(b.x, b.z)
	var q := BodySpace.steer(p, goal, left, others, _can_go)
	var dist := from.distance_to(goal)
	var went := from.distance_to(q)
	p.bp = q
	p.strayed = true
	if went > 0.0001:
		node.rotation.y = lerp_angle(node.rotation.y, atan2(from.x - q.x, from.y - q.y), minf(1.0, delta * 6.0))
	p.phase += CharacterRig.steps(p, went, went / maxf(delta, 0.001))
	var y := lerpf(pos.y, nxt.y, clampf(went / maxf(dist, 0.001), 0.0, 1.0)) if float(p.back) <= 0.0 else pos.y
	if float(p.back) > 0.0: return Vector3(q.x, y, q.y)
	var rest := q.distance_to(goal)
	if rest < (0.04 if last else 0.2):
		p.pi += 1
		p.strayed = false
		p.held = 0.0
		p.held_d = INF
	elif rest < float(p.held_d) - 0.05:
		p.held_d = rest
		p.held = 0.0
	else:
		p.held = float(p.held) + delta * speed_mul
	p.bpush = 0.12 if float(p.held) > 0.5 else 0.0
	var h: float = p.held
	var full := false
	if not p.target.pose in ["sit", "sleep"]:
		var spot := Vector2(p.target.pos.x, p.target.pos.z)
		for o: Dictionary in others:
			if int(o.id) >= 0 and o.arrived and (o.bp as Vector2).distance_to(spot) < 0.45 and q.distance_to(o.bp) < float(o.br) + float(p.br) + 0.2: full = true
	if (h > 0.4 or full) and q.distance_to(Vector2(p.target.pos.x, p.target.pos.z)) < 1.0 and absf(pos.y - p.target.pos.y) < 0.6 and not p.target.pose in ["sit", "sleep"]:
		p.pi = p.path.size()             # someone is in his place: beside him will do
		p.beside = true
	elif h > 1.0 and int(p.replans) < 4 and not _roomy(q + (goal - q).normalized() * 0.2, p.y):
		# gone so far round somebody that a wall is in the way now: think again from here
		p.replans = int(p.replans) + 1
		_go.call_deferred(p)
	elif h > 3.0 and int(p.replans) < 4 and (p.act in ["home", "shop", "play", "gather"] or p.role in ["dock", "serve"] and p.act == "work"):
		# no getting past: something else will do as well
		p.replans = int(p.replans) + 1
		p.target = _target_for(p, p.act)
		_go.call_deferred(p)
	elif h > 2.0 and not p.gave:
		# face to face in a narrow place: one of the two goes back a little
		p.gave = true
		for o: Dictionary in others:
			if int(o.id) > int(p.id) and not o.arrived and float(o.held) > 0.5: p.back = 1.3 / speed_mul
	elif h > 6.0:
		p.held = 0.0
		p.gave = false
		p.thin = 1.0 / speed_mul
		squeezes += 1
	return Vector3(q.x, y, q.y)


## Those who touch are moved apart; those who were pushed off the spot where they stood go back to it.
func _make_way(delta: float) -> void:
	for p: Dictionary in _minding: p.was = p.bp
	var pair: Array = [null, null]
	for p: Dictionary in _minding + [_cap]:
		if float(p.get("thin", 0.0)) > 0.0 or int(p.get("deck", -1)) >= 0: continue
		var at: Vector2 = p.bp
		var c := Vector2i((at / CELL).floor())
		for j in range(-1, 2):
			for i in range(-1, 2):
				for o: Dictionary in _cells.get(c + Vector2i(i, j), []):
					if int(o.id) <= int(p.id) or float(o.bw) + float(p.bw) <= 0.0 or float(o.get("thin", 0.0)) > 0.0: continue
					if (o.bp as Vector2).distance_squared_to(p.bp) > 0.55 or absf(float(o.y) - float(p.y)) > 1.2: continue
					if int(p.id) >= 0 and (_brushing(p, o) or _brushing(o, p)): continue
					pair[0] = p
					pair[1] = o
					BodySpace.relax(pair, delta * speed_mul, _can_go)
	for p: Dictionary in _minding:
		var by := (p.bp as Vector2).distance_to(p.was)
		if by < 0.0005: continue
		p.give_way = 1.0
		p.strayed = true
		p.shoved = by / maxf(delta, 0.001)
		_stand_at(p, p.bp, p.node.global_position.y)


func _brushing(p: Dictionary, o: Dictionary) -> bool:
	return float(o.bw) == 0.0 and not p.arrived and ((p.bp as Vector2).distance_to(p.from) < 1.3 or p.target.pose in ["sit", "sleep"])


func _stand_at(p: Dictionary, q: Vector2, y: float) -> void:
	var r := PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 0.9, q.y), Vector3(q.x, y - 1.2, q.y), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(r)
	p.node.global_position = Vector3(q.x, hit.position.y if hit else y, q.y)


## Pushed off his spot, he goes back to it when there is room again. True while he is about it.
func _back_to_spot(p: Dictionary, delta: float) -> bool:
	if float(p.bw) == 0.0 or int(p.deck) >= 0: return false
	p.give_way = float(p.give_way) - delta
	if float(p.give_way) > 0.0:
		p.phase += CharacterRig.steps(p, float(p.shoved) * delta, p.shoved)
		p.shoved = lerpf(p.shoved, 0.0, minf(1.0, delta * 8.0))
		return float(p.shoved) > 0.15
	var d := (p.bp as Vector2).distance_to(p.stand)
	if d < (0.04 if p.back > 0.0 else 0.18):
		p.back = 0.0
		return false
	var others := _around(p)
	for o: Dictionary in others:
		if (o.bp as Vector2).distance_to(p.stand) < float(o.br) + float(p.br) + 0.05:
			p.back = 0.0
			return false
	p.back = 1.0
	var from: Vector2 = p.bp
	var q := BodySpace.steer(p, p.stand, SPEED * 0.8 * speed_mul * delta, others, _can_go)
	if q == from: return false
	p.bp = q
	p.phase += CharacterRig.steps(p, from.distance_to(q), from.distance_to(q) / maxf(delta, 0.001))
	p.node.rotation.y = lerp_angle(p.node.rotation.y, atan2(from.x - q.x, from.y - q.y), minf(1.0, delta * 6.0))
	_stand_at(p, q, p.node.global_position.y)
	if q.distance_to(p.stand) < 0.04: p.turn = true
	return true


## The people nearest the captain, solid to him.
func _be_solid(player_pos: Vector3) -> void:
	if _solid.is_empty():
		for i in SOLID:
			var b := AnimatableBody3D.new()
			b.sync_to_physics = false
			b.collision_layer = 0
			b.collision_mask = 0
			var cs := CollisionShape3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.25
			cap.height = 1.6
			cs.shape = cap
			cs.position.y = 0.8
			b.add_child(cs)
			add_child(b)
			_solid.append(b)
	var near: Array = []
	for p: Dictionary in _minding:
		var d := (p.node as Node3D).global_position.distance_squared_to(player_pos)
		if d < 9.0 and not (p.arrived and p.target.pose == "sleep"): near.append([d, p])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in SOLID:
		var b: AnimatableBody3D = _solid[i]
		b.collision_layer = BODY_LAYER if i < near.size() else 0
		if i < near.size(): b.global_position = near[i][1].node.global_position


func _set_activity(p: Dictionary, act: String, instant: bool) -> void:
	Sleeper.up(p)
	if p.seat != "":
		places[p.seat].taken = -1
		p.seat = ""
	p.act = act
	if p.haul == "lift" and not p.berth.is_empty() and not p.berth.load.is_empty(): _lay(p.berth.load, p.berth)          # (Stage 2.41: not left in the air)
	p.haul = ""
	if not p.load.is_empty() and (instant or act != "work"):          # (set down where there is room for it)
		var room := berths.filter(func(b: Dictionary) -> bool: return b.load.is_empty() and int(b.want) in [-1, int(p.id)])
		if not room.is_empty():
			_lay(p.load, room[rng.randi() % room.size()])
			p.load = {}
	_let_go(p)
	p.fetched = false
	p.target = _target_for(p, act)
	if instant:
		p.beside = false
		_arrive(p)
		if act == "guard" and int(p.track) >= 0: p.aloft = true
	else:
		_go(p)


var _routed := -1                 # the frame in which somebody last had his way looked up

func _go(p: Dictionary) -> void:
	var node: Node3D = p.node
	node.rotation.x = 0.0
	p.arrived = false
	p.bw = 1.0
	p.from = Vector2(node.global_position.x, node.global_position.z)
	p.held = 0.0
	p.held_d = INF
	p.back = 0.0
	p.gave = false
	p.beside = false
	p.bpush = 0.0
	var from := node.global_position
	var to: Vector3 = p.target.pos
	var path := PackedVector3Array()
	if _routed == Engine.get_process_frames() and walk and walk.routes:       # (one way found a frame, so that a street setting out at once isn't felt)
		p.wait = 0.02
		p.path = PackedVector3Array()
		return
	_routed = Engine.get_process_frames()
	# (Stage 2.62: from the deck of one of the ships, or to one: by her gangplank)
	var k_from: int = p.deck if life and int(p.deck) >= 0 and not life.decks[p.deck].shut else -1
	var k_to: int = p.target.get("deck", -1)
	var head := PackedVector3Array()
	var tail := PackedVector3Array()
	p.off_at = 0
	p.on_at = 1000000
	if k_from >= 0:
		from.y -= float(p.lift)
		if k_to == k_from:
			p.path = life.across(k_from, from, to, true)
			p.pi = 1 if p.path.size() > 1 else 0
			p.off_at = 1000000
			p.tries = 0
			p.hurry = 0.85
			return
		head = life.off(k_from, from)
		from = life.decks[k_from].foot
	if k_to >= 0:
		tail = life.on(k_to, to)
		to = tail[0]
	if NavigationServer3D.map_get_iteration_id(nav_map) > 0:
		path = walk.route(nav_map, from, to, float(p.lane)) if walk else TownWalk.way(nav_map, from, to)          # (Stage 2.26: by the streets)
	if path.size() < 2:
		p.tries += 1
		if p.tries > 3:
			teleports += 1
			if OS.is_debug_build() and OS.get_cmdline_user_args().has("--log"):
				print("  no path: %s (%s) %s -> %s  %s" % [p.name, p.act, from, to, p.target.pose])
			_arrive(p)                    # can't find a way (or not ready yet): just be there
			return
		p.wait = 1.0
		p.path = PackedVector3Array()
		return
	p.tries = 0
	trips += 1
	if path[path.size() - 1].distance_to(to) > 0.05:
		path.append(to)                  # last step onto the bench / into the bed
	if not head.is_empty() or not tail.is_empty():
		p.off_at = head.size() if not head.is_empty() else 0
		path = head + path.slice(1)
		if not tail.is_empty():
			p.on_at = path.size() - 1
			path = path + tail.slice(1)
			if head.is_empty(): path = PackedVector3Array([from]) + path; p.on_at += 1
	p.path = path
	p.pi = 1 if head.is_empty() else 0
	p.hurry = _urgency(p)


## Stage 2.54: how pressing it is, what he is on his way to: to work he steps out, and more so with a long way to go; in the evening he strolls; out of the rain he runs.
func _urgency(p: Dictionary) -> float:
	var far := 0.0
	for i in range(1, p.path.size()): far += (p.path[i - 1] as Vector3).distance_to(p.path[i])
	var h := 1.0
	match String(p.act):
		"work":
			h = 0.98 if p.role in ["dock", "serve", "keeper"] else 1.04
			if far > 60.0: h = 1.16 if far < 140.0 else 1.30              # (late, or will be)
			if p.title in BEARING: h = 1.0
		"church": h = 1.12 if far > 40.0 else 0.96
		"home", "sleep": h = 1.08 if far > 80.0 else 0.98
		"tavern": h = 1.10
		"draw": h = 1.0
		"shop": h = 0.92
		"gather": h = 0.90
	var wet := Weather.rain_amount(Weather.local) if walk != null and p.role != "dock" else 0.0
	if wet > 0.15: h *= 1.0 + 0.5 * wet
	return h * rng.randf_range(0.93, 1.08)


func _arrive(p: Dictionary, walked := false) -> void:
	var node: Node3D = p.node
	p.arrived = true
	p.deck = p.target.get("deck", -1)
	p.tries = 0
	p.replans = 0
	p.path = PackedVector3Array()
	if not p.beside: node.global_position = p.target.pos
	p.haul = ""
	if not p.berth.is_empty():
		if p.beside or not is_same(p.target, p.berth.place): _let_go(p)
		else:
			p.haul = "lift" if p.load.is_empty() else "lower"
			p.haul_t = 0.0
	p.beside = false
	p.stand = Vector2(node.global_position.x, node.global_position.z)
	p.bp = p.stand
	p.bw = 0.0 if p.target.pose in ["sit", "sleep"] else 1.0
	p.bpush = 0.0
	p.back = 0.0
	p.give_way = 0.0
	p.at = walk.plan.building_at(p.stand) if walk else -1
	if p.target.pose == "sleep":
		node.rotation = Vector3(PI / 2.0, float(p.target.yaw) + PI, 0.0)    # on his back, head on the pillow
	elif walked and p.seen and float(p.d) < 40.0:
		p.turn = p.haul == ""                              # (Stage 2.36: he turns round, instead of standing the other way all at once)
	else:
		node.rotation = Vector3(0.0, p.target.yaw, 0.0)
	if p.haul == "":
		p.doing = _choose(p)
		p.doing_t = rng.randf_range(9.0, 24.0)
	p.idle_t = rng.randf_range(8.0, 25.0)
	if p.target.has("craft"): p.idle_t = rng.randf_range(25.0, 70.0) if p.act != "draw" else 14.0
	if p.target.has("ring"): p.idle_t = rng.randf_range(40.0, 95.0)
	if p.act == "watch" and not p.target.has("ring") and not p.target.has("craft"): p.idle_t = rng.randf_range(3.0, 11.0)
	if p.act == "guard": p.idle_t = rng.randf_range(70.0, 160.0) if p.target.has("post") else rng.randf_range(2.5, 8.0)
	if int(p.deck) >= 0 and p.role != "dock": p.idle_t = rng.randf_range(25.0, 80.0)


## Call every frame with the clock, the captain's position, and the building and storey he is in (-1: out of doors).
func update(delta: float, minutes: float, player_pos: Vector3, room := -1, level := 0) -> void:
	_t += delta
	_n += 1
	dark = minutes >= 1200.0 or minutes < 330.0
	# re-check a few people's schedules per frame
	for k in mini(3, people.size()):
		_check = (_check + 1) % people.size()
		var q: Dictionary = people[_check]
		var act := _activity(q, minutes)
		if q.act == "door":                                            # (Stage 2.55: he was knocked up; back to bed when it is over)
			if _t < float(q.up_till) or q.talk_t > 0.0 or q.in_talk or float(q.loiter) > 0.0: continue
		if q.aloft and act != q.act:                                   # (Stage 2.68: down from the wall when nobody is by to see it)
			if q.seen and float(q.d) < 34.0: continue
			TownGuard.down(self, q)
		if act != q.act and q.load.is_empty() and q.haul == "":          # (what a man has on his shoulder he sets down first)
			_set_activity(q, act, false)
	drawn = 0
	_arms_left = 10
	_gather(player_pos)
	for p in people:
		p.acc += delta
		if (_n + int(p.id)) % int(p.skip) != 0 and p.talk_t <= 0.0: 
			if p.seen: drawn += 1
			continue
		var d: float = p.acc
		p.acc = 0.0
		_see(p, player_pos, room, level)
		if p.seen: drawn += 1
		if float(p.lift) != 0.0: p.node.global_position.y -= float(p.lift)
		p.lift = 0.0
		_step(p, d, player_pos)
	if life:                                                          # (Stage 2.62: those aboard rise and fall with her)
		for p in people:
			if int(p.deck) < 0: continue
			var up: float = life.decks[p.deck].dy
			if up != float(p.lift):
				p.node.global_position.y += up - float(p.lift)
				p.lift = up
	_make_way(delta)
	_be_solid(player_pos)
	_converse(delta, player_pos)


var dark := false               # Stage 2.65: night: some take a lantern with them
var _n := 0
var _arms_left := 0             # Stage 2.43: how many more this frame have their arms held against what is about them
var drawn := 0                  # how many are drawn now (tests)


## Whether someone can be seen from where the captain is, and so how often he need be moved.
func _see(p: Dictionary, player_pos: Vector3, room: int, level: int) -> void:
	var node: Node3D = p.node
	var at := node.global_position
	var d := at.distance_to(player_pos)
	p.d = d
	var seen := d < DRAW_TO
	if p.at >= 0 and seen:
		var b: Dictionary = walk.plan.buildings[p.at]
		if p.at == room:
			var lv: Array = b.meta.levels
			seen = level + 1 >= lv.size() or at.y < b.y + float(lv[level + 1]) - 0.4
		else:
			seen = walk.in_loggia(b, at) or d < 22.0 and b.open > 0.02 or d < 13.0 or not p.arrived and (b.sill as Vector2).distance_to(Vector2(at.x, at.z)) < 2.2
	if seen != p.seen:
		p.seen = seen
		node.visible = seen
		if not p.load.is_empty(): (p.load.node as Node3D).visible = seen
	if p.has("fars"):
		var as_: MeshInstance3D = p.fars[0 if p.load.is_empty() else 1]
		if not is_same(as_, p.far):
			(p.far as MeshInstance3D).visible = false
			p.far = as_
	var far: bool = d > FAR_FROM + (0.0 if p.is_far else 2.0) and not (p.arrived and p.target.pose in ["sit", "sleep"])
	if far != p.is_far:
		p.is_far = far
		(p.parts.Hips as Node3D).visible = not far
		(p.sk as Node3D).visible = not far
	(p.far as MeshInstance3D).visible = far or not (p.arrived and p.target.pose in ["sit", "sleep"])
	(p.far as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if not far else (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d < 50.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	p.skip = (1 if d < 28.0 else (2 if d < 60.0 else 4)) if seen else (3 if d < 40.0 else 8)


func _step(p: Dictionary, delta: float, player_pos: Vector3) -> void:
	var node: Node3D = p.node
	if p.talk_t > 0.0 and p.haul == "":                         # (Stage 2.41: with a load half up he finishes that first: it had hung in the air while he talked)
		p.talk_t -= delta
		var d := player_pos - node.global_position
		if p.target.pose != "sleep" and p.target.pose != "sit":
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 5.0))
		_pose(p, _t < float(p.say_until) + 0.2, delta)
		return
	if p.aloft:
		TownGuard.on_wall(self, p, delta)
		return
	if p.act == "guard" and p.arrived and int(p.track) >= 0:      # (at the foot of the wall: up, as soon as nobody looks)
		if not p.seen or float(p.d) > 34.0: p.aloft = true; return
	if p.arrived and p.haul != "":
		_haul(p, delta)
		return
	if not (p.move as Dictionary).is_empty():
		_spring(p, delta)
		return
	if float(p.loiter) > 0.0 or p.in_talk:                       # Stage 2.54: he stands there for a little, looking after the captain, before he goes back to whatever it was
		p.loiter = float(p.loiter) - delta
		if not p.target.pose in ["sleep", "sit"] or not p.arrived:
			var to := player_pos - node.global_position
			if Vector2(to.x, to.z).length() < 9.0: node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 2.5))
		if p.arrived and float(p.loiter) <= 0.0 and not p.target.pose in ["sleep", "sit"]: p.turn = true
		if p.seen: _pose(p, false, delta)
		return
	if p.arrived:
		# roaming activities pick somewhere new after a while
		if p.act in ["home", "shop", "play", "gather", "draw", "crew", "watch", "guard"] or (p.act == "work" and p.role in ["dock", "serve"]):
			p.idle_t -= delta * (2.5 if p.act == "play" else 1.0)
			if p.idle_t <= 0.0 and p.target.has("ring") and _comes_to(p):
				p.idle_t = 8.0                                  # (Stage 2.54: somebody is on his way over for a word)
			elif p.idle_t <= 0.0:
				p.target = _target_for(p, p.act)
				_go(p)
				return
		if p.seen and float(p.d) < MIND and _back_to_spot(p, delta):
			_walk_show(p, delta)
			return
		if p.turn:
			node.rotation.y = lerp_angle(node.rotation.y, float(p.target.yaw), minf(1.0, delta * 5.0))
			if absf(angle_difference(node.rotation.y, float(p.target.yaw))) < 0.03: p.turn = false
		elif p.target.has("ring") and p.seen:
			# facing whoever has the word, and he the rest
			node.rotation.y = lerp_angle(node.rotation.y, float(p.target.yaw) + float(p.heed), minf(1.0, delta * 3.0))
		if p.seen: _pose(p, _t < float(p.say_until), delta)
		return
	if p.path.is_empty():
		p.wait -= delta
		if p.wait <= 0.0:
			_go(p)
		if p.seen: _pose(p, false, delta)
		return
	var pos := node.global_position
	var was := pos
	var foot := Footsteps.foot(p.phase)
	var left: float = SPEED * speed_mul * _pace(p) * delta
	var y := pos.y
	var gate: bool = int(p.pi) == int(p.on_at) + 1 and int(p.deck) < 0 or int(p.deck) >= 0 and int(p.off_at) < 1000000 and int(p.pi) == int(p.off_at) - 3 and int(p.off_at) > 2
	if gate and not p.get("let", false):                             # (Stage 2.62: one way at a time on a gangplank)
		var up: bool = int(p.deck) < 0
		if not life.may_pass(int(p.target.deck) if up else int(p.deck), p, up):
			if up:
				var by: Vector3 = life.decks[p.target.deck].wait
				var before := 0                                          # (Stage 2.65: one behind the other, not all on the one spot)
				for q in people: if int(q.id) < int(p.id) and not q.arrived and int(q.deck) < 0 and int(q.target.get("deck", -1)) == int(p.target.deck) and q.node.global_position.distance_to(by) < 6.0: before += 1
				if before > 0:
					var o: Vector2 = (life.decks[p.target.deck].out as Vector2).rotated(PI * 0.5)
					for e: float in [1.0, -1.0]:
						var w := Vector2(by.x, by.z) + o * e * 0.85 * before
						if walk and walk.free_at(w): by = Vector3(w.x, walk.ground_y(w), w.y); break
				if pos.distance_to(by) > 0.15: node.global_position = pos.move_toward(by, left)
			if p.seen: _pose(p, false, delta)
			return
		p.let = true
		if up:
			p.deck = p.target.deck
			p.strayed = false
	elif not gate: p.let = false
	var aboard: bool = int(p.deck) >= 0
	if aboard and not gate and _held_aboard(p, delta):               # (Stage 2.65: on a deck too nobody walks through another, or stands in him)
		if p.seen: _pose(p, false, delta)
		return
	var others: Array = _around(p) if p.seen and float(p.d) < MIND and not aboard else []
	if not others.is_empty() or p.strayed and p.seen and not aboard:
		pos = _walk_round(p, others, left, delta)
		y = pos.y
		left = 0.0
	else:
		p.phase += CharacterRig.steps(p, left, left / maxf(delta, 0.001))
		p.held = 0.0
		p.bpush = 0.0
	while left > 0.0 and p.pi < p.path.size():
		var nxt: Vector3 = p.path[p.pi]
		var to := Vector3(nxt.x - pos.x, 0.0, nxt.z - pos.z)
		var dist := to.length()
		if aboard and absf(nxt.y - y) > dist * 1.2:                    # (Stage 2.62: up a ladder, or down it: rung by rung)
			var rungs := absf(nxt.y - y) * 2.0
			if rungs > left:
				y = lerpf(y, nxt.y, left / rungs)
				pos += to * (left / rungs)
				if dist > 0.01: node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 6.0))
				left = 0.0
				continue
			left -= rungs
			dist = 0.0
			pos.x = nxt.x
			pos.z = nxt.z
			y = nxt.y
			p.pi += 1
			continue
		if dist <= left:
			y = nxt.y
			pos.x = nxt.x
			pos.z = nxt.z
			p.pi += 1
			left -= maxf(dist, 0.001)
		else:
			y = lerpf(y, nxt.y, left / dist)
			pos += to / dist * left
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 6.0))
			left = 0.0
	if aboard:
		pos.y = y
		if int(p.pi) >= int(p.off_at) and int(p.off_at) > 0 and int(p.on_at) + 1 > int(p.pi): p.deck = -1           # (ashore again)
	elif p.seen or (_n / 8 + int(p.id)) % 4 == 0:
		# feet on the real floor (the navigation mesh floats a little above it)
		var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, pos.y + 0.9, pos.z), Vector3(pos.x, pos.y - 1.2, pos.z), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		pos.y = hit.position.y if hit else y
	else: pos.y = y
	if steps and p.seen and float(p.d) < Footsteps.NEAR and Footsteps.foot(p.phase) != foot: steps.tread(p, pos, _runs(p) or _pace(p) * SPEED > 2.6, p.d)
	if p.seen and speed_mul < 2.0 and float(p.d) < MIND and not aboard and not (p.move as Dictionary).size() > 0:
		# (Stage 2.54: down from something, or up onto it: not all at once)
		var by := pos.y - was.y
		if by < -0.40 or by > 0.40 and by < Climbing.HIGH:
			p.move = {"kind": "leap" if by < 0.0 else "climb", "from": was, "to": pos + Vector3(0, 0, 0), "high": absf(by), "u": 0.0}
			pos = was
		elif _runs(p) and p.load.is_empty(): _skip_over(p, pos, delta)
	node.global_position = pos
	if walk:
		p.at = walk.plan.building_at(Vector2(pos.x, pos.z))
		walk.at_door(pos)
	if p.pi >= p.path.size():
		_arrive(p, true)
	if p.seen: _walk_show(p, delta)


## Aboard, with somebody just before him on his way: he lets him go first, but not for ever.
func _held_aboard(p: Dictionary, delta: float) -> bool:
	if int(p.pi) >= p.path.size(): return false
	var at: Vector3 = p.node.global_position
	var to: Vector3 = (p.path[p.pi] as Vector3) - at
	to.y = 0.0
	if to.length() < 0.01: return false
	to = to.normalized()
	for q in people:
		if is_same(q, p) or int(q.deck) != int(p.deck) or q.arrived: continue
		var v: Vector3 = q.node.global_position - at
		if absf(v.y) > 0.9: continue
		v.y = 0.0
		var d := v.length()
		if d > 0.75 or d > 0.05 and v.dot(to) < d * 0.3 or d <= 0.05 and int(q.id) < int(p.id): continue
		var facing: bool = not q.path.is_empty() and int(q.pi) < q.path.size() and ((q.path[q.pi] as Vector3) - q.node.global_position).dot(to) < 0.0
		if facing and int(p.id) < int(q.id): continue                                # (of two who meet one goes on)
		p.held = float(p.held) + delta
		return float(p.held) < 2.5
	p.held = 0.0
	return false


# ------------------------------------------------------------------ Stage 2.54: jumping and climbing
var steps: Footsteps              # Stage 2.53
var climbed := 0                  # (tests)
var leapt := 0

## In the middle of a jump or a climb.
func _spring(p: Dictionary, delta: float) -> void:
	var c: Dictionary = p.move
	var node: Node3D = p.node
	var from: Vector3 = c.from
	var to: Vector3 = c.to
	var up: bool = c.kind == "climb"
	c.u = minf(1.0, float(c.u) + delta * maxf(1.0, speed_mul * 0.5) / (Climbing.lasts(c.high) * 1.15 if up else 0.36 + 0.12 * from.distance_to(to)))
	var u: float = c.u
	node.global_position = Climbing.along(from, to, u) if up else Climbing.arc(from, to, maxf(0.12, 0.35 - 0.15 * float(c.high)), u)
	p.bp = Vector2(node.global_position.x, node.global_position.z)
	var way := to - from
	if Vector2(way.x, way.z).length() > 0.05: node.rotation.y = lerp_angle(node.rotation.y, atan2(-way.x, -way.z), minf(1.0, delta * 9.0))
	if u >= 1.0:
		if up: climbed += 1
		else: leapt += 1
		p.move = {}
		Unstuck.reset(p)
		p.held = 0.0
		p.strayed = false
		if steps and p.seen: steps.tread(p, to, not up, p.d)
		if c.get("afresh", false): _go.call_deferred(p)
	if p.is_far or not p.seen: return
	if up: TownPoses.climb(p, u, c.high, node.global_position.y - from.y)
	else: TownPoses.leap(p, 1.0 - 2.0 * u, _t)
	_show(p, c.kind, _t, false, delta)


## Out of a hole, or over what he is stood against: toward the way he is going, or failing that to whichever side it can be done. `level`: how high the ground he wants is.
func _climb_out(p: Dictionary, goal: Vector2, level: float) -> bool:
	var feet: Vector3 = p.node.global_position
	if not p.load.is_empty(): return false
	var d := goal - Vector2(feet.x, feet.z)
	if d.length() < 0.05: d = Vector2(0, -1)
	var own: int = walk.plan.building_at(Vector2(feet.x, feet.z)) if walk else -1
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
		var v := d.rotated(a).normalized()
		var e := Climbing.find(get_world_3d().direct_space_state, feet, Vector3(v.x, 0, v.y))
		if e.is_empty() or absf((e.top as Vector3).y - level) > 0.45: continue
		if walk and walk.plan.building_at(Vector2(e.top.x, e.top.z)) != own: continue
		p.move = {"kind": "climb", "from": feet, "to": e.top, "high": e.high, "u": 0.0, "afresh": true}
		return true
	return false


## A child at a run now and then takes a leap at nothing at all.
func _skip_over(p: Dictionary, pos: Vector3, delta: float) -> void:
	p.sprang = float(p.sprang) - delta
	if float(p.sprang) > 0.0 or p.pi >= p.path.size(): return
	p.sprang = rng.randf_range(2.5, 9.0) / float(p.tempo)
	var to: Vector3 = p.path[p.pi]
	var d := Vector3(to.x - pos.x, 0, to.z - pos.z)
	if d.length() < 2.2 or not _around(p).is_empty(): return
	var at := pos + d.normalized() * 1.5
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.9, 0), at - Vector3(0, 1.0, 0), 1))
	if hit.is_empty() or absf(hit.position.y - pos.y) > 0.2 or not _roomy(Vector2(at.x, at.z), pos.y): return
	p.move = {"kind": "leap", "from": pos, "to": hit.position, "high": 0.0, "u": 0.0}


## Stage 2.48: under a low door or eave he stoops, as far as he must.
func _bend(p: Dictionary, delta: float) -> void:
	if walk == null or not walk.any_low(): return
	var x: Transform3D = (p.node as Node3D).global_transform
	var clear: float = walk.headroom(x.origin, -x.basis.z.normalized())
	var to := CharacterRig.stoop_for(p, clear - 0.04) if clear < 1.95 else 0.0
	var k: float = p.get("stoop", 0.0)
	if p.arrived and p.target.get("pose", "") in ["sit", "sleep"]: to = 0.0
	if k != to: p["stoop"] = move_toward(k, to, delta * (4.5 if to > k else 2.6) * maxf(1.0, speed_mul))


## Children at play run; a man with a load is slower.
func _pace(p: Dictionary) -> float:
	if float(p.get("stoop", 0.0)) > 0.0: return float(p.speed) * lerpf(1.0, 0.6, p.stoop)
	if not p.load.is_empty(): return float(p.speed) * 0.85
	return float(p.speed) * (1.75 if _runs(p) else float(p.hurry))


func _runs(p: Dictionary) -> bool:
	return p.act == "play" and int(p.id) % 4 != 0 and not p.arrived


func _walk_show(p: Dictionary, delta: float) -> void:
	(p.far as MeshInstance3D).set_instance_shader_parameter("stride", p.phase)
	(p.far as MeshInstance3D).set_instance_shader_parameter("hip", p.hip_z)
	(p.far as MeshInstance3D).set_instance_shader_parameter("swing", 0.85 if p.load.is_empty() and not p.arrived else 0.0)
	if p.is_far:
		_laden_show(p)
		return
	CharacterRig.on_slope(p, (p.node as Node3D).global_position, delta)
	_bend(p, delta)
	CharacterRig.walk_pose(p, p.phase, 1.0, _t, _runs(p))
	_bear(p, _t)
	_show(p, "walk", _t + p.phase * 3.0, false, delta)


# ------------------------------------------------------------------ what he is about (Stage 2.36: the postures are in town_poses.gd)
## What he has with him out of doors.
func _bears(p: Dictionary) -> String:
	if p.act == "work":
		if p.title in BEARING: return "halberd"
		return "tray" if p.role == "serve" else ""
	if p.act == "guard": return "halberd" if not dark or p.target.has("post") or int(p.id) % 3 != 0 else "lantern"
	if p.act == "draw": return "jar"
	if p.act == "watch" or p.shift == "" and dark and p.role != "crew" and int(p.id) % 3 == 0 and float(p.d) < 60.0: return "lantern"          # (Stage 2.65)
	if p.act != "shop" and not (p.act == "gather" and p.sex == "W"): return ""
	if p.title in ["Water-carrier", "Water-seller"]: return "jar"
	if p.title == "Laundress": return "washing"
	return "basket" if p.sex == "W" and int(p.id) % 10 < 6 else ""


func _bear(p: Dictionary, t: float) -> void:
	if not p.load.is_empty():
		_laden_show(p)
		return
	var what := _bears(p)
	if what != "": TownPoses.bear(p, what, t)


const TRADE_DOES := {"weaver": ["weave"], "baker": ["knead"], "cobbler": ["sew", "mallet"], "smith": ["hammer"], "cooper": ["mallet", "low"], "potter": ["throw_pot"],
	"fisher": ["mend"], "chandler": ["wares"], "mercer": ["wares", "sew"]}

## Stage 2.41: what goes through their hands ("wares": the rest, a parcel), and what a cobbler sews at
const GOODS := {"baker": "loaf", "cobbler": "shoe", "potter": "pot"}

## What takes up room or calls attention: not among people talking together.
const LARGE := ["dance", "kick", "wave", "stretch", "bounce", "gaze", "lookout", "sulk", "hop"]

## What he does now that he is there, for the next while.
func _choose(p: Dictionary) -> String:
	var some := func(a: Array) -> String: return a[rng.randi() % a.size()]
	var pose_: String = p.target.pose
	p.goods = GOODS.get(places.get(p.place, {}).get("trade", ""), "parcel")
	if p.target.has("craft"): return pose_
	if p.target.has("does"): return some.call(p.target.does)             # (Stage 2.62: aboard)
	var mine := Personality.idle(p, rng) if _bears(p) == "" else ""          # Stage 2.54: what comes naturally to him
	if p.act == "play" and rng.randf() < 0.5: return mine
	if p.act == "play": return some.call(["toss", "hop", "crouch", "crouch", "", "toss"] if p.sex == "B" else ["toss", "hop", "", "clasp", "crouch"])
	if p.role == "dock" and p.act == "work" and not p.target.has("ring"): return mine if rng.randf() < 0.5 else some.call(["brow", "hips", ""])
	if mine != "" and pose_ in ["work", "stand", "keeper"] and not p.title in BEARING and rng.randf() < (0.30 if p.nature == "weary" else 0.14): return mine if not mine in LARGE or p.nature != "stern" else "clasp"
	match pose_:
		"work":
			match p.key:
				"Shipyard": return ["hammer", "low", "saw"][int(p.id) % 3]
				"Timber": return "saw"
				"Foundry": return some.call(["hammer", "low", "wares"])
				"Guild": return "write"
				"Store": return some.call(["write", "wares", "hips"])
				"Trade": return some.call(TRADE_DOES.get(places.get(p.place, {}).get("trade", ""), ["wares"]))
			return "wares"
		"stand", "idle" when p.act == "guard": return "guard"
		"stand":
			if p.title in BEARING: return "guard"
			match p.key:
				"Market": return some.call(["wares", "wares", "cry", "clasp", "hips"])
				"Guild": return some.call(["write", "write", "think"])
				"Store": return some.call(["write", "hips", "think"])
				"Palace": return some.call(["behind", "clasp", "hips"])
				"Trade": return some.call(["wares", "clasp"])
			return some.call(["clasp", "behind", "hips"])
		"keeper":
			match p.key:
				"Tavern", "Inn": return some.call(["wipe", "lean", "lean", "clasp"])
				"Church": return "clasp"
				"Palace": return some.call(["behind", "clasp"])
				"Market": return some.call(["wares", "clasp", "cry"])
				"Shipyard": return some.call(["hips", "think"])
				"Foundry": return some.call(["hips", "clasp", "lean"])
			return some.call(["lean", "write", "clasp", "wares"])
		"browse": return some.call(["pick", "pick", "think"])
	if p.target.has("ring") and mine != "" and not mine in LARGE and rng.randf() < 0.55: return mine
	if p.target.has("ring"): return some.call(["clasp", "hips", "", "think"] if p.sex != "W" else ["clasp", "", "clasp", "hips"])
	if p.act == "door": return "yawn" if rng.randf() < 0.5 else "clasp"
	if p.act == "home": return "sweep" if (int(p.id) + int(_t / 50.0)) % (3 if p.sex == "W" else 8) == 0 and p.role != "child" else some.call(["", "clasp", "hips"])
	if mine != "" and rng.randf() < 0.65: return mine
	return some.call(["", "hips", "think", "behind", "clasp"])


func _pose(p: Dictionary, talking: bool, delta: float) -> void:
	if p.is_far:
		_laden_show(p)
		return
	_bend(p, delta)
	p.clk = float(p.clk) + delta * (float(p.tempo) if p.arrived and p.talk_t <= 0.0 else 1.0)          # (Stage 2.54: one works fast, another slow)
	var t: float = p.clk
	var pose_name: String = p.target.pose if p.arrived else "walk"
	var key := pose_name
	p.doing_t = float(p.doing_t) - delta
	if p.arrived and float(p.doing_t) <= 0.0:
		p.doing = _choose(p)
		p.doing_t = rng.randf_range(9.0, 24.0)
	match pose_name:
		"sleep":
			Sleeper.pose(p, t + float(p.id))              # (Stage 2.44: on the bed, his head on the pillow)
		"sit" when p.target.get("how", "") == "prayer":                  # Stage 2.64: in the mosque: all together
			var what_ := TownPoses.at_prayer(_t) if p.act == "church" else "listen"
			key = "pray " + what_
			TownPoses.pray(p, what_, t)
		"sit" when p.target.get("how", "") == "floor":
			key = "floor"
			var part: String = "drink" if p.act == "tavern" and int(p.id) % 3 != 0 else ""
			TownPoses.on_floor(p, part, t, 1.0 if talking else (0.5 if p.act in ["tavern", "gather", "home"] and sin(t * 0.21 + float(p.id)) > 0.3 else 0.0))
		"sit":
			TownPoses.seated(p, "drink" if p.act == "tavern" or p.target.get("seated", "") == "drink" else ("pray" if p.act == "church" else ""), t, 1.0 if talking else (0.5 if p.act in ["tavern", "gather", "crew"] and sin(t * 0.21 + float(p.id)) > 0.3 else 0.0))
		"walk":
			CharacterRig.walk_pose(p, p.phase, 0.0, t)
			_bear(p, t)
		_:
			var what: String = p.doing
			if not p.load.is_empty(): what = ""
			elif (p.talk_t > 0.0 or float(p.loiter) > 0.0) and what != "guard": what = "speak" if talking else ("clasp" if p.role in ["keeper", "post"] else "hips" if int(p.id) % 3 == 0 else "")
			elif talking and p.target.has("ring"): what = "speak"
			key = what
			if what == "crouch":
				CharacterRig.crouch_pose(p, t)
				TownPoses.before(p, "marbles", Vector3(0.05, 0.0, -0.42))
			else: TownPoses.act(p, what, t, maxf(0.0, sin(t * 3.0)) * 0.5 if talking else 0.0)
			if not p.load.is_empty(): _laden_show(p)
			elif what in ["pick", "", "speak", "clasp", "think", "hips"]:
				var b := _bears(p)
				if b != "" and not (b == "halberd"): TownPoses.bear(p, b, t)
	_show(p, key, t, talking, delta)


## The last of it: from the posture he was in to this one in a moment, not at once; what he has done with, put away; his face and his clothes.
func _show(p: Dictionary, key: String, t: float, talking: bool, delta: float) -> void:
	if key != p.key_was:
		p.key_was = key
		p.mix = 1.0 if p.has("limbs") and (p.load.is_empty() or key == "haul") and float(p.d) < 22.0 and key != "sleep" else 0.0
		p.limbs_from = p.get("limbs", {}).duplicate()
	var limbs: Dictionary = p.get_or_add("limbs", {})
	var m: float = p.mix
	if m > 0.0:
		p.mix = maxf(0.0, m - delta * speed_mul / 0.38)
		var k := smoothstep(0.0, 1.0, 1.0 - m)
		for part: String in CharacterRig.PARTS:
			var n: Node3D = p.parts[part]
			n.quaternion = (p.limbs_from[part] as Quaternion).slerp(n.quaternion.normalized(), k)
		(p.parts.Hips as Node3D).position = (p.limbs_from.at as Vector3).lerp((p.parts.Hips as Node3D).position, k)
	if float(p.d) < 24.0:
		for part: String in CharacterRig.PARTS: limbs[part] = (p.parts[part] as Node3D).quaternion.normalized()
		limbs["at"] = (p.parts.Hips as Node3D).position
	else: p.erase("limbs")
	TownPoses.put_away(p)
	_face(p, t, talking, delta)
	# Stage 2.43: his arms stop at walls, tables and other people (Limbs); not those that hold something up, nor in bed
	if float(p.d) < 10.0 and _arms_left > 0 and p.load.is_empty() and key != "sleep" and p.has("bp"):
		_arms_left -= 1
		var beside: Array = []
		for o: Dictionary in _around(p): if (o.bp as Vector2).distance_squared_to(p.bp) < 1.0: beside.append(Vector3(o.bp.x, p.node.global_position.y, o.bp.y))
		Limbs.hold(p, get_world_3d().direct_space_state, (p.node as Node3D).global_transform, beside, p.get("busy", ""))
	CharacterRig.cloth_update(p)
	if key == "sleep" and p.arrived and p.seen: Sleeper.cover(p, p.target)          # ... and under the blanket


func _face(p: Dictionary, t: float, talking: bool, delta: float) -> void:
	var mood := ""
	var chat := talking
	if p.arrived and p.target.pose == "sleep":
		mood = "sleep"
	elif p.talk_t > 0.0:
		mood = Moods.of(p, p.get("says_it", ""))                              # (Stage 1.92: as what he is saying is meant)
	elif p.arrived and p.target.has("ring") and int(p.target.ring) < rings.size() and rings[p.target.ring].has("mood"):
		var g: Dictionary = rings[p.target.ring]                              # among others: the one who speaks, and how each of the rest takes it
		var hear: Array = Moods.HEARD.get(g.mood, [""])
		mood = g.mood if int(g.who) == int(p.id) else hear[int(p.id) % hear.size()]
	elif talking: mood = Moods.of(p, "")
	elif p.title == "Palace Guard":
		mood = "stern"
	elif p.act == "tavern":
		var c := sin(t * 0.31 + float(p.id))
		mood = "happy" if c > 0.55 else "smile"
		chat = sin(t * 0.53 + float(p.id) * 1.7) > 0.25                      # chatting across the table
	elif p.act == "play":
		var c := sin(t * 0.43 + float(p.id) * 2.1)
		mood = "happy" if c > 0.3 else ("surprised" if c < -0.75 else "smile")
	elif p.act == "work" and p.role == "dock":
		mood = "angry" if sin(t * 0.2 + float(p.id)) > 0.85 else ""          # the odd grumble under a heavy crate
	if mood == "" and p.talk_t <= 0.0: mood = Personality.mood(p, _t)              # Stage 2.54: the look he has when nothing is the matter
	CharacterRig.face_update(p, delta, t, mood, chat)


# ------------------------------------------------------------------ queries for the town scene
func nearest(pos: Vector3, radius: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := radius
	for p in people:
		if (p.act == "sleep" and p.arrived) or not p.seen:
			continue
		var d := (p.node as Node3D).global_position.distance_to(pos)
		if d < bd and absf((p.node as Node3D).global_position.y - pos.y) < 1.5:
			bd = d
			best = p
	return best


func keeper_present(key: String, post := "") -> bool:
	for p in people:
		if p.role == "keeper" and p.key == key and post in ["", p.post]:
			return p.act == "work" and p.arrived
	return false


## Stage 2.55: somebody has knocked: out of bed, or up from his table, and to the door. pos: where he stands behind it, yaw: looking out.
func rouse(p: Dictionary, pos: Vector3, yaw: float) -> void:
	p.up_till = _t + 60.0
	Sleeper.up(p)
	if p.seat != "":
		places[p.seat].taken = -1
		p.seat = ""
	p.act = "door"
	p.target = {"pos": pos, "yaw": yaw, "pose": "stand"}
	p.hurry = 1.15
	_go(p)


## The captain speaks to somebody: he turns, and answers aloud (as long as there is to say).
func talk(p: Dictionary, text := "", mood := "") -> void:
	p["says_it"] = mood
	p.talk_t = 5.0
	p.in_talk = not (p.act == "sleep" and p.arrived)
	p.loiter = 0.0
	p.says = clampi(1 + text.length() / 45, 1, 3)
	p.say_until = 0.0
	if p.act == "sleep" and p.arrived: p.says = 0


## The captain has closed the conversation.
func hush() -> void:
	for p in people:
		if p.says > 0 or p.talk_t > 0.0 or p.in_talk:
			p.says = 0
			p.talk_t = minf(p.talk_t, 0.6)
			if p.in_talk: p.loiter = float(Personality.of(p).linger) * rng.randf_range(0.8, 1.3)
			p.in_talk = false
			if p.act == "door": p.up_till = _t + p.loiter + 0.5


# ------------------------------------------------------------------ Stage 1.82: talk
# People gather by twos, threes and fours at the rings about the town (TownWalk._gatherings), speak in turn and listen to
# each other. What is heard is the tune of speech, no words (assets/audio/region/say_*, build_town_sounds.py),
# from the one who is speaking and only from close by: the town's sound bed has no crowd in it any more.

## Stage 2.53: four voices each for men, women, boys and girls (say_<who>_<voice>_<take>: build_town_sounds.py), everyone keeping his own; and how it is said goes by the mood: takes 0 and 1
## plainly, 2 asked, 3 called out, 4 a laugh, 5 a grumble.
const TAKES := {"": [0, 1, 0, 1, 2], "smile": [0, 1, 1, 4], "happy": [4, 1, 3, 0], "surprised": [2, 3, 2], "thoughtful": [0, 2, 1], "worried": [2, 0, 2], "sad": [5, 0, 1], "sly": [4, 1, 0], "stern": [5, 0, 1], "angry": [5, 3, 5]}
const EARSHOT := 17.0           # metres from the captain within which a conversation is heard
const AT_ONCE := 2              # how many of them at a time (the nearest)
var spoken := 0                 # phrases said (tests), and how many of them aloud
var aloud := 0
var _voices: Array = []
var _said := {}


## Is anybody on his way to where p stands talking?
func _comes_to(p: Dictionary) -> bool:
	for q in people:
		if not q.arrived and q.target.get("ring", -1) == p.target.ring and not is_same(q, p): return true
	return false


## A place in a ring where somebody is already waiting or talking; else, now and then, an empty one.
func _join(p: Dictionary, kinds: Array) -> Dictionary:
	if rings.is_empty() or p.role == "child": return {}
	var held := {}                          # ring -> how many are there or on their way
	var used := {}
	for q in people:
		if is_same(q, p) or not q.target.has("ring"): continue
		held[q.target.ring] = held.get(q.target.ring, 0) + 1
		used[q.target.pos] = true
	var best := -1
	var score := 0.0
	var here: Vector3 = p.node.global_position
	for i in rings.size():
		var g: Dictionary = rings[i]
		var n: int = held.get(i, 0)
		if n >= 4 or not g.kind in kinds or p.target.get("ring", -1) == i: continue
		var s: float = [0.3, 7.0, 2.5, 0.8][n] * rng.randf_range(0.3, 1.0) / (1.0 + Vector2(here.x, here.z).distance_to(g.c) / 60.0)          # (Stage 2.54: rather over to somebody who stands alone than off to an empty corner)
		if s > score:
			score = s
			best = i
	if best < 0: return {}
	# opposite somebody before beside him
	var spots: Array = rings[best].spots
	for k: int in [0, 2, 1, 3]:
		if used.has(spots[k].pos): continue
		if k == 0 and not used.has(spots[2].pos) and used.has(spots[1].pos): continue
		return spots[k]
	for v in spots: if not used.has(v.pos): return v
	return {}


func _converse(delta: float, player_pos: Vector3) -> void:
	# whoever is answering the captain
	for p in _minding:
		if p.says > 0 and p.talk_t > 0.0 and _t > float(p.say_until) + 0.25:
			p.says -= 1
			_say(p, -1.0, true)
			p.talk_t = maxf(p.talk_t, float(p.say_until) - _t + 1.5)
	# (Stage 2.53: and the children at their games)
	for p in _minding:
		if p.act == "play" and float(p.d) < EARSHOT and _t > float(p.say_until) + 2.0 and rng.randf() < delta * 0.045 * float(p.tempo): _say(p, p.d, true)
	var near: Array = []
	for i in rings.size():
		var g: Dictionary = rings[i]
		var d := Vector2(player_pos.x, player_pos.z).distance_to(g.c)
		if d < MIND: near.append([d, g, i])
	if near.is_empty(): return
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var there := {}
	for p in _minding:
		if p.arrived and p.target.has("ring"):
			if not there.has(p.target.ring): there[p.target.ring] = []
			there[p.target.ring].append(p)
	var heard := 0
	for e: Array in near:
		var g: Dictionary = e[1]
		var who: Array = there.get(e[2], [])
		if who.size() < 2:
			for p in who: p.heed = 0.0
			g.next = _t + 1.0
			continue
		if e[0] < EARSHOT: heard += 1
		if who.any(func(p: Dictionary) -> bool: return p.talk_t > 0.0): g.next = _t + 1.0       # (the captain has broken in)
		if _t < float(g.next): continue
		# someone else has the word now
		var others: Array = who.filter(func(p: Dictionary) -> bool: return int(p.id) != int(g.who))
		var p: Dictionary = others[rng.randi() % others.size()] if rng.randf() < 0.85 else who[rng.randi() % who.size()]
		g.who = p.id
		_say(p, e[0], heard <= AT_ONCE and e[0] < EARSHOT)
		g.lines += 1
		if not g.has("mood") or int(g.lines) % 4 == 1: g["mood"] = ["smile", "happy", "happy", "smile", "", "surprised", "worried", "sad", "angry", "sly", "thoughtful"][rng.randi() % 11]      # (another matter)
		g.next = float(p.say_until) + rng.randf_range(0.3, 1.3)
		if int(g.lines) % 6 == 0: g.next += rng.randf_range(2.5, 6.0)                              # a lull
		# the rest turn a little toward him
		for q in who:
			var to: Vector2 = (p.bp as Vector2) - (q.bp as Vector2)
			q.heed = 0.0 if is_same(p, q) else clampf(angle_difference(float(q.target.yaw), atan2(-to.x, -to.y)), -0.6, 0.6)


## One phrase from him. `loud`: to be heard, not only seen.
func _say(p: Dictionary, _d: float, loud: bool) -> void:
	spoken += 1
	var kind: String = {"W": "w", "G": "g", "B": "b"}.get(p.sex, "m")
	var mood: String = p.get("says_it", "") if p.talk_t > 0.0 else (rings[p.target.ring].get("mood", "") if p.arrived and p.target.has("ring") else "happy")
	if mood == "" or not TAKES.has(mood): mood = Personality.mood(p, _t)
	var some: Array = TAKES[mood]
	var take: int = some[rng.randi() % some.size()]
	if take == int(_said.get(p.id, -1)): take = some[(some.find(take) + 1) % some.size()]        # (not the same again)
	_said[p.id] = take
	var s: AudioStream = load("res://assets/audio/region/say_%s_%d_%d.ogg" % [kind, int(p.voice) % 4, take])
	p.say_until = _t + s.get_length() / float(p.pitch)
	if not loud or not (p.talk_t > 0.0 or Music.let_ambient()): return        # (while there is a tune, only he who answers the captain is heard)
	if p.talk_t <= 0.0: Music.ambient(s.get_length())
	var a: AudioStreamPlayer3D
	for v in _voices: if not v.playing: a = v
	if a == null:
		if _voices.size() < AT_ONCE + 2:
			a = AudioStreamPlayer3D.new()
			a.bus = "Ambience"
			a.unit_size = 5.0
			a.max_distance = 34.0
			add_child(a)
			_voices.append(a)
		elif float(p.talk_t) > 0.0: a = _voices[0]        # (one who answers the captain is heard before any other)
		else: return
	aloud += 1
	a.stream = s
	a.pitch_scale = p.pitch
	a.volume_db = -5.0 if p.talk_t > 0.0 else -9.0
	a.global_position = p.node.global_position + Vector3(0, 1.5, 0)
	a.play()


## How full the tavern and the inn are of people sitting over their cups (0..1), for the murmur inside.
func company(key: String) -> float:
	var n := 0
	for p in people:
		if p.act == "tavern" and p.arrived and String(p.seat).begins_with(key): n += 1
	return clampf(n / 8.0, 0.0, 1.0)


func home_label(key: String) -> String:
	var res: Array = homes.get(key, {}).get("residents", [])
	if res.is_empty():
		return "A townhouse (to let)"
	var surname := String(res[0].name).get_slice(" ", 0 if _people_names.get(_people_names.get("nations", {}).get(World.port_by_id(walk.pid).get("nation", "") if walk else "", ""), {}).get("family_first", false) else 1)
	return "Home of the %s household" % surname


## Where he works, as he would say it.
func _his_work(p: Dictionary) -> String:
	var work_place := {"Palace": "the palace", "Shipyard": "the shipyard", "Foundry": "the gunfoundry", "Guild": "the Casa da Índia", "Market": "the market",
		"Tavern": "the tavern", "Inn": "the inn", "Church": "the Sé", "Outfitter": "the outfitter's", "Bank": "the money changer's", "Apothecary": "the apothecary's", "Chartmaker": "the chartmaker's", "Quay": "the quay", "Guard": "the walls", "Store": "the warehouse", "Timber": "the timber shed", "Trade": "the workshop", "": "the market"}
	var wp: String = work_place.get(p.key, "work")
	if walk != null and walk.pid != "lisbon": wp = TownNames.work(walk.pid, p.key) if TownNames.work(walk.pid, p.key) != "" else {"Guild": "the customs house", "Church": "the church"}.get(p.key, wp)
	return wp


func line(p: Dictionary, minutes: float) -> String:
	if p.act != "watch" and p.title != "Night Watchman" and walk != null and walk.pid != "lisbon":              # Stage 2.34: what is said only in this town
		var what: String = p.title if p.act == "work" and p.role == "post" else ("play" if p.role == "child" and p.act == "play" else ("talk" if p.target.has("ring") and p.arrived and p.act in ["gather", "shop"] else ("shop" if p.act == "shop" and not (p.sex == "W" and int(p.id) % 2 == 0) else (p.role if p.act == "work" else ""))))
		var h_ := minutes / 60.0
		if what == "" and p.role != "crew" and (int(p.deck) < 0 or not p.act in ["gather", "shop"]):                                          # (Stage 2.64: and whatever else he is about)
			match String(p.act):
				"home", "draw", "door": what = "child_home" if p.role == "child" else ("home_early" if h_ < 12.0 and h_ > 4.0 else "home_late")
				"shop": what = "shop_w"
				"gather", "church", "tavern": what = p.act
		if what == "talk" and int(p.id) % 2 == 0 and muslim() and TownNames.line(walk.pid, "gather", 0) != "" and p.act == "gather" and int(p.id) % 5 == 0: what = "gather"
		var own := TownNames.line(walk.pid, what, int(p.id) / (2 if what == "shop_w" else 1)) if what != "" else ""
		if own != "": return own.replace("%w", _his_work(p))
	var h := minutes / 60.0
	var wp := _his_work(p)
	if p.act == "watch" or p.title == "Night Watchman":     # Stage 2.65
		if p.shift == "watch": return ["[stern] Who goes there? … Ah. Captain. Mind the steps, half the lamps are out.", "[calm] All's well, Captain. It generally is, at this hour. That's what the lantern is for.", "[thoughtful] You hear the whole town breathing, on a night like this. And one dog."][int(p.id) % 3]
		return ["[thoughtful] I can't sleep, Captain, so I walk. The streets are better company than the ceiling.", "[smile] Another one who is up! I thought I had the town to myself.", "[calm] I'm for the water, Captain. The fish bite best before the bells.", "[sly] What does a captain want in the streets at this hour? No, don't tell me."][int(p.id) % 4]
	if p.act == "guard" or p.title == "Town Guard" and p.act == "work":                                   # Stage 2.68
		if p.has("post") and p.target.has("post") and int(p.id) % 3 == 0: return "[stern] I stand here so that others needn't, Captain. Pass, and keep your steel where it hangs."
		return ["[stern] Keep the peace while you're ashore, Captain, and we shall never need each other's names.", "[calm] Gate, quay, square, and gate again. I could walk it asleep, and some nights I believe I do.",
			"[thoughtful] It is never the enemy we are called out for, Captain. It is two neighbours and a goat.", "[calm] All quiet. If your men mean to change that, have them do it after my watch.",
			"[smile] You come and go with the wind, Captain. I come and go with the bell. I'm told mine is the steadier trade."][int(p.id) % 5]
	if p.role == "crew":                                   # Stage 2.62
		return ["[smile] All quiet aboard, Captain. She rides easy, and so do we.", "[happy] A line over the side, a drop in the mug, and nobody shouting for the topsail. I could get used to it, Captain.",
			"[sly] Don't tell the boatswain, Captain, but I'm two reais up at dice.", "[calm] We'll be ready when you are, Captain. Take your time ashore. Please.",
			"[thoughtful] I've patched that jacket so often there's more patch than jacket. It'll do for one more voyage.", "[happy] Good ground underfoot, Captain! It keeps moving when I stop, though."][int(p.id) % 6]
	if int(p.deck) >= 0 and p.act in ["gather", "shop"] and int(p.id) % 2 == 0:
		return ["[happy] The master lets us come aboard for the breeze, Captain. And for the news.", "[surprised] Have you seen how they sleep in these things, Captain? Like herrings in a cask."][int(p.id) % 4 / 2]
	if p.role == "child":
		match p.act:
			"play": return ["[surprised] Are you a real sea captain? Have you seen a sea serpent?", "[happy] Catch me if you can!",
				"[surprised] My father says the ships bring elephants from India one day!", "[happy] I'm going to sail to Calicut when I'm big."][int(p.id) % 4]
			_: return "[worried] Mother says I mustn't talk to strangers… but you're a captain, so it's all right."
	if p.target.has("ring") and p.arrived and p.act in ["gather", "shop"]:
		return ["[angry] We were just saying, Captain: thirty houses in the Rua Nova, and every one let to a Florentine.", "[sly] You'll settle it, Captain. Is it farther to India or to the Indies?",
			"[sad] My cousin sailed with Cabral. He won't speak of it, but he never sleeps with the lamp out.", "[worried] Pepper is down two cruzados, and he says it will fall again. What do you say?",
			"[happy] Don't mind us, Captain. Half of it's gossip, and the other half's worse."][int(p.id) % 5]
	match p.act:
		"gather": return "[happy] A fine evening for it, Captain. Too fine to be indoors."
		"home":
			if h < 12.0:
				return "[smile] Bom dia, Captain! A bite of bread and I'm off to %s." % wp if p.role != "shopper" else "[smile] Bom dia, Captain! I'll be at the market once the stalls are up."
			return "[sad] Boa noite, Captain. A long day at %s — my bed is calling." % wp
		"shop":
			if p.sex == "W" and int(p.id) % 2 == 0:
				return ["Bread, oil and a little salt fish — that's supper sorted.", "[thoughtful] The washing won't do itself, but the market comes first!"][int(p.id) % 4 / 2]
			return ["[angry] Sardines this fresh, and the price they ask! Still, it's Lisbon.", "They say pepper from Calicut is coming in on the next fleet.",
				"Good cloth from Flanders today, Captain. Feel the weave.", "[happy] Oranges from the Algarve — sweet as honey."][int(p.id) % 4]
		"church":
			return "[stern] Shh, Captain — Mass is about to begin."
		"tavern":
			return "[happy] Sit with us, Captain! To fair winds and full holds!"
		"work":
			match p.role:
				"post":
					match p.title:
						"Gentleman of the Court": return "[calm] The King still sleeps up at the Alcáçova, but the business is done here now. Nearer the ships, and nearer the pepper."
						"Clerk of the Storehouses": return "[stern] Guinea on this side, India on that. Every sack is weighed twice, Captain, and written down three times."
						"Royal Cosmographer": return "[stern] Look all you like, but copy nothing. A man was hanged for less than this chart, or so they tell us."
						"Palace Guard": return "[stern] Move along, Captain. Only those summoned may approach His Majesty."
						"Shipwright": return "Oak from the Alentejo, pine from Leiria. She'll be a fine nau when she's done."
						"Watchman": return "All quiet on the walls, Captain. The gates shut at nightfall."
						"Warehouseman": return "Sugar from Madeira, wool from England, pepper from God knows where. Mind the bales."
						"Sawyer": return "[sad] Two men, one saw, and a pine as long as a caravel. We'll be at it till Christmas."
						"Weaver": return "Wool from the Alentejo, Captain. This piece is promised to the mercer by Sunday."
						"Baker": return "Bread for the houses and biscuit for the ships. The oven's never cold."
						"Shoemaker": return "[thoughtful] A deck ruins good leather, Captain. Bring them to me when the soles go."
						"Gunsmith": return "[stern] You cast her, you bore her, you prove her with a double charge. Then you stop holding your breath."
						"Blacksmith": return "[angry] Nails, hinges, bolts -- the shipyard eats iron faster than I can beat it."
						"Cooper": return "[stern] A cask that leaks has killed more sailors than any storm. Mine don't leak."
						"Chandler": return "Rope, pitch, canvas and tallow: all a ship eats that her crew doesn't."
						"Fisherman": return "[calm] The nets want mending before the tide. Sit, if you don't mind the smell."
						"Clerk of the Casa": return "[stern] Every peppercorn is weighed and written down, Captain. Every one."
						_: return "[happy] Fresh today, Captain! Have a look, have a look."
				"dock": return "[angry] Mind your back, Captain — salt for Flanders, coming through!"
				"serve": return "[smile] Wine, Captain? We've a good red from Ribatejo tonight."
	return "Good day, Captain."
