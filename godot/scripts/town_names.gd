class_name TownNames
## Stage 2.34: what the houses of a walkable town are called, what stands over their doors, and what its people say (data/town_names.json). Each town may
## have its own; what it hasn't got is taken from what would do for any. (Lisbon's own are in scripts/town.gd and scripts/townsfolk.gd.)

static var _all := {}


static func _data() -> Dictionary:
	if _all.is_empty(): _all = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_names.json"))
	return _all


## What there is to say of a house: {sign, name, map, keeper, line}. key: the house ("Tavern2"); role: what it is ("Tavern").
static func of(port: String, key: String, role: String) -> Dictionary:
	var d := _data()
	var own: Dictionary = d.get(port, {})
	var land := _land(port)
	return (d[""].get(role, {}) as Dictionary).merged(land.get(role, {}), true).merged(land.get(key, {}), true).merged(own.get(role, {}), true).merged(own.get(key, {}), true)


## Stage 2.49: what is the same in all the towns of one crown: the signs in its own tongue ("@Portugal" in the file). Lagos has all its own.
static func _land(port: String) -> Dictionary:
	if port == "lagos" or port == "lisbon": return {}
	var as_: String = _data().get(port, {}).get("land", "")                # (Stage 2.52: where the crown is one and the tongue another: Sicily under Aragon, Naples under France)
	if as_ != "": return _data().get(as_, {})
	for p: Dictionary in World.ports: if p.id == port: return _data().get("@" + String(p.nation), {})
	return {}


## What somebody of this title says, or somebody who is doing this ("" if the town has nothing of its own for it). which: his number, to choose by.
static func line(port: String, what: String, which := 0) -> String:
	var l: Variant = _data().get(port, {}).get("lines", {}).get(what, _land(port).get("lines", {}).get(what, ""))
	return l[posmod(which, (l as Array).size())] if l is Array else l


## Where he works, as he would say it ("" if nothing particular).
static func work(port: String, role: String) -> String:
	return _data().get(port, {}).get("work", {}).get(role, "")


static func clerk(port: String) -> String:
	return _data().get(port, {}).get("clerk", _land(port).get("clerk", "Clerk"))


const REALMS := {"Portugal": "Kingdom of Portugal", "Castile": "Crown of Castile", "Aragon": "Crown of Aragon", "France": "Kingdom of France", "England": "Kingdom of England", "Scotland": "Kingdom of Scotland", "Denmark": "Kingdom of Denmark",
	"Norway": "Kingdom of Norway", "Sweden": "Kingdom of Sweden", "Venice": "Republic of Venice", "Genoa": "Republic of Genoa", "Florence": "Republic of Florence", "Ragusa": "Republic of Ragusa", "Hanse": "The Hanse", "Papal States": "Papal States", "Hospitallers": "Knights of Saint John", "Hungary": "Kingdom of Hungary", "Ottoman": "Ottoman Empire", "Mamluk": "Mamluk Sultanate",
	"Netherlands": "Burgundian Netherlands", "Poland": "Kingdom of Poland", "Lithuania": "Grand Duchy of Lithuania", "Teutonic Order": "Teutonic Order", "Livonia": "Livonian Order", "Pomerania": "Duchy of Pomerania", "Muscovy": "Grand Duchy of Muscovy"}

static func realm(nation: String) -> String:
	return REALMS.get(nation, nation)


## Stage 2.39: in the middle of a sentence: "the Kingdom of Portugal", but "Lübeck".
static func the_realm(nation: String) -> String:
	var r := realm(nation)
	if r.begins_with("The "): return "the " + r.substr(4)
	return "the " + r if REALMS.has(nation) else r
