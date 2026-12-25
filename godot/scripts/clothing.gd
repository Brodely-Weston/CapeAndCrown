class_name Clothing
## Stage 1.83: what people wear, as items. A garment is {"id": its mesh (tools/people/wear.py), "col": [a colour for each part of
## it]}; what somebody has on is {slot: garment} -- eight slots (SLOTS), one thing in each. data/clothing.json says who looks how
## and wears what in each region of the world (scripts/regions.gd), and what the captain owns to begin with.
##
## Everybody is put together here: a "look" is all there is to know of how someone appears -- kind (man, woman, child), height,
## build, face, hair, colours and clothes -- made at random within what is likely for the people and the time (look()), and
## given to CharacterRig.spawn(). The captain's own is look_of_captain(): his clothes are Game.clothes, those in his sea chest
## Game.wardrobe. He changes only where there is somewhere to do it (can_change()): at an outfitter's ashore, or in port.

const FILE := "res://data/clothing.json"
static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func slots() -> Array:
	return data().slots


static func label(id: String) -> String:
	for k in ["man", "woman", "child"]:
		if People.has(k, id): return People.entry(k, id).label
	return id


static func slot_of(id: String) -> String:
	for k in ["man", "woman", "child"]:
		if People.has(k, id): return People.entry(k, id).slot
	return ""


static func garment(id: String, hex: Array) -> Dictionary:
	return {"id": id, "col": hex.map(func(h) -> Color: return h if h is Color else Color(String(h)))}


# ------------------------------------------------------------------ dressing people
## An outfit from the data ("pelote wool dark leather brass", ...) made up: {slot: garment}.
static func make_up(outfit: Array, kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var kept := {}
	var pals: Dictionary = data().palettes
	for line: String in outfit:
		var w := line.split(" ")
		if not People.has(kind, w[0]): continue
		var cols: Array = []
		var chance := 1.0
		for i in range(1, w.size()):
			var t := w[i]
			if t.begins_with("?"): chance = float(t.substr(1))
			elif t == "-": cols.append(Color(0.5, 0.45, 0.4))
			else:
				var p := t.get_slice("#", 0)
				var c := Color(String(pals[p][rng.randi() % pals[p].size()]))
				if kept.has(p) and "#" in t: c = kept[p]
				kept[p] = c
				cols.append(c.lightened(rng.randf_range(0.0, 0.07)) if rng.randf() < 0.5 else c.darkened(rng.randf_range(0.0, 0.10)))
		if rng.randf() > chance: continue
		out[People.entry(kind, w[0]).slot] = {"id": w[0], "col": cols}
	return out


## Heights of the time, in metres: [mean, spread] of men and women by region (from skeletons and later measurements, rounded).
const HEIGHT := {"": [1.68, 0.055], "north": [1.71, 0.058], "baltic": [1.71, 0.058], "isles": [1.71, 0.058], "russia": [1.69, 0.055], "iberia": [1.66, 0.055], "italy": [1.67, 0.055],
	"china": [1.64, 0.050], "japan": [1.57, 0.048], "korea": [1.62, 0.048], "ryukyu": [1.57, 0.048], "ainu": [1.59, 0.048], "java": [1.59, 0.048], "spice": [1.59, 0.048], "siam": [1.61, 0.048],
	"india": [1.63, 0.050], "gujarat": [1.64, 0.050], "mexico": [1.60, 0.048], "andes": [1.59, 0.046], "polynesia": [1.73, 0.055], "aotearoa": [1.72, 0.055], "guinea": [1.69, 0.055], "south": [1.70, 0.060],
	"woodlands": [1.71, 0.052], "cape": [1.58, 0.050], "main": [1.60, 0.048], "antilles": [1.61, 0.048]}


## Stage 2.22: what men do aboard: data().regions[..].crew says how each people dresses for it ("sailor" for any it has nothing for).
const ABOARD := ["sailor", "novice", "boatswain", "gunner", "soldier", "carpenter", "pilot", "rower"]
## Who the hands at their stations are, one after another; the fighting men and gunners only where there are guns.
const HANDS := ["sailor", "novice", "boatswain", "sailor", "gunner", "sailor", "carpenter", "soldier", "sailor", "sailor", "pilot", "gunner", "novice", "sailor", "soldier", "sailor"]
## How those who come up for a fight are dressed, by their posts (scripts/battle_stations.gd).
const AT_QUARTERS := {"boatswain": "boatswain", "gunner": "gunner", "loader": "sailor", "mate": "gunner", "powder": "novice", "shooter": "soldier", "arms": "soldier"}


static func hand(i: int, armed: bool) -> String:
	var h: String = HANDS[i % HANDS.size()]
	return "sailor" if not armed and h in ["gunner", "soldier"] else h


## Somebody of a region. who: man, woman, boy, girl. role: "" everyday; sailor or another of ABOARD, rich, or one of data().special.
## over: anything to be as given ({"hair": "crop", "fat": 0.8, ...}).
static func look(region: String, who: String, role := "", rng: RandomNumberGenerator = null, over := {}) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var D := data()
	var R: Dictionary = D.regions.get(region, D.regions.iberia)
	var P: Dictionary = R.people
	var kind := "child" if who in ["boy", "girl"] else who
	var trade := role                                                       # (Stage 2.22)
	if role in ABOARD: role = "sailor" if who == "man" else ""
	var pick := func(a: Array): return a[rng.randi() % a.size()]
	var L := {"kind": kind, "who": who, "region": region}
	# height, weight and fitness, bell-shaped about what was usual: lean by our lights, few of them stout, those who haul
	# and carry for a living the strongest
	var h: Array = HEIGHT.get(region, HEIGHT[""])
	var bell := func(spread: float, most: float) -> float: return clampf(rng.randfn(0.0, spread), -most, most)
	if kind == "child":
		L.tall = rng.randf_range(1.12, 1.40)                             # some seven to eleven years old
		L.fat = clampf(-0.15 + bell.call(0.35, 0.8), -1.0, 0.7)
		L.fit = rng.randf_range(0.0, 0.35)
	else:
		L.tall = (float(h[0]) + bell.call(float(h[1]), float(h[1]) * 2.3)) * (0.932 if kind == "woman" else 1.0)
		var easy := role in ["rich", "noble", "shipmaster", "captain"]
		L.fat = clampf((0.15 if easy else -0.22) + bell.call(0.42, 1.1), -1.0, 1.0)
		L.fit = clampf((0.65 if role in ["sailor", "guard", "corsair_captain"] else (0.2 if easy else 0.42)) + bell.call(0.24, 0.5), 0.0, 1.0) * (0.55 if kind == "woman" else 1.0)
	L.jaw = bell.call(0.45, 1.0)
	L.nose = bell.call(0.45, 1.0)
	L.long = bell.call(0.45, 1.0)
	L.skin = Color(String(pick.call(D.skins[P.skin])))
	L.skin = (L.skin as Color).lerp(Color(String(pick.call(D.skins[P.skin]))), rng.randf())
	var old := kind != "child" and rng.randf() < 0.13
	L.hair_col = Color(String(pick.call(D.hairs["grey" if old else P.hair])))
	L.hair = pick.call(P.styles[who])
	L.beard = ""
	if kind == "man" and rng.randf() < float(P.beard): L.beard = pick.call(["moustache", "goatee", "short_beard", "short_beard", "full_beard"] + (["long_beard", "full_beard"] if old or float(P.beard) > 0.6 else []))
	L.eye = Color(String(pick.call(D.eyes[P.eyes])))
	L.old = old
	var outfits: Array = D.special.get(role, []) if D.special.has(role) else R.get({"sailor": "sailor", "rich": "rich" if who == "man" else "rich_woman"}.get(role, who) if kind != "child" else who, R.man)
	if role == "sailor" and trade != "sailor": outfits = (R.get("crew", {}) as Dictionary).get(trade, outfits)
	L.trade = trade if role == "sailor" else ""
	L.wear = make_up(pick.call(outfits), kind, rng)
	L.merge(over, true)
	if not L.has("body"): L["body"] = body(L.fat, L.fit, rng)
	return L


## How much of each part of the body somebody has (People.PARTS), from two numbers: weight, -1 as thin as anybody gets .. 1 as stout, and strength, 0 .. 1.
## Every part takes its share of both; and, given a generator, each is a little more or less than that, as people are. None goes beyond LEAST and MOST.
const LEAST := {"shoulders": -0.6, "chest": -0.6, "belly": -0.35, "hips": -0.6, "arms": -0.6, "legs": -0.6, "neck": -0.6}
const MOST := 1.0
const UP := {"shoulders": 0.50, "chest": 0.90, "belly": 1.00, "hips": 0.95, "arms": 0.95, "legs": 0.95, "neck": 0.80}
const DOWN := {"shoulders": 0.25, "chest": 0.45, "belly": 0.30, "hips": 0.55, "arms": 0.55, "legs": 0.55, "neck": 0.40}
const STRONG := {"shoulders": 0.75, "chest": 0.55, "belly": 0.0, "hips": 0.05, "arms": 0.60, "legs": 0.35, "neck": 0.45}
static func body(weight: float, strength: float, rng: RandomNumberGenerator = null) -> Dictionary:
	var out := {}
	for k: String in UP:
		var v: float = weight * (UP[k] if weight > 0.0 else DOWN[k]) + (strength - 0.3) * STRONG[k]
		if rng != null: v += clampf(rng.randfn(0.0, 0.16), -0.3, 0.3)
		out[k] = clampf(v, LEAST[k], MOST)
	return out


# ------------------------------------------------------------------ the captain
static func new_game() -> void:
	var C: Dictionary = data().captain
	Game.clothes = {}
	for s in C.wear: Game.clothes[s] = garment(C.wear[s][0], C.wear[s][1])
	Game.wardrobe = C.chest.map(func(g: Array) -> Dictionary: return garment(g[0], g[1]))


static func look_of_captain() -> Dictionary:
	if Game.clothes.is_empty(): new_game()
	return {"kind": "man", "who": "man", "region": "iberia", "tall": 1.72, "fat": -0.1, "fit": 0.55, "jaw": 0.1, "nose": 0.0, "long": -0.1, "skin": Color("f0cfae"), "hair": "swept", "hair_col": Color("262a45"),
		"beard": "", "eye": Color("3f78b4"), "old": false, "captain": true, "body": body(-0.1, 0.55), "wear": Game.clothes.duplicate(true)}


## Why he can't change here ("" if he can): he does so only where there is an outfitter, or in port with his sea chest at hand.
static func why_not(place: String) -> String:
	return "" if place != "" else "He can change only at home, at an outfitter's, or in port."


## Put on garment i of the sea chest; what he had on in its place goes into the chest.
static func put_on(i: int) -> void:
	var g: Dictionary = Game.wardrobe[i]
	Game.wardrobe.remove_at(i)
	take_off(slot_of(g.id))
	Game.clothes[slot_of(g.id)] = g


static func take_off(slot: String) -> void:
	if Game.clothes.has(slot):
		Game.wardrobe.append(Game.clothes[slot])
		Game.clothes.erase(slot)


## Nobody goes about without these.
static func must_wear(slot: String) -> bool:
	return slot in ["shirt", "legs"]


static func save_state() -> Dictionary:
	var pack := func(g: Dictionary) -> Array: return [g.id, g.col.map(func(c: Color) -> String: return c.to_html(false))]
	var out := {"wear": {}, "chest": Game.wardrobe.map(pack)}
	for s in Game.clothes: out.wear[s] = pack.call(Game.clothes[s])
	return out


static func load_state(d: Dictionary) -> void:
	new_game()
	if d.is_empty(): return
	Game.clothes = {}
	for s in d.wear: Game.clothes[s] = garment(d.wear[s][0], d.wear[s][1])
	Game.wardrobe = d.chest.map(func(g: Array) -> Dictionary: return garment(g[0], g[1]))
