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
	var out: Dictionary = (d[""].get(role, {}) as Dictionary).duplicate()
	for l: Dictionary in _under(land): out = out.merged(l.get(role, {}), true).merged(l.get(key, {}), true)
	return out.merged(own.get(role, {}), true).merged(own.get(key, {}), true)


## Stage 2.64: a land, and before it what it shares with others (`under`: "@arabic", "@islam"), the most general first.
static func _under(land: Dictionary) -> Array:
	var out: Array = [land]
	while (out[0] as Dictionary).has("under"): out.push_front(_data()[out[0].under])
	return out


## Stage 2.49: what is the same in all the towns of one crown: the signs in its own tongue ("@Portugal" in the file). Lagos has all its own.
static func _land(port: String) -> Dictionary:
	if port == "lagos" or port == "lisbon": return {}
	var as_: String = _data().get(port, {}).get("land", "")                # (Stage 2.52: where the crown is one and the tongue another: Sicily under Aragon, Naples under France)
	if as_ != "": return _data().get(as_, {})
	for p: Dictionary in World.ports: if p.id == port: return _data().get("@" + String(p.nation), {})
	return {}


## What somebody of this title says, or somebody who is doing this ("" if the town has nothing of its own for it). which: his number, to choose by.
static func line(port: String, what: String, which := 0) -> String:
	var all: Array = [_data().get(port, {})]
	var land := _under(_land(port))
	land.reverse()
	all.append_array(land)
	if not port in ["lagos", "lisbon"] and not is_same(_land(port), _data().get("@Portugal")): all.append(_data()[""])          # (Stage 2.64: what anybody might say; the Portuguese have theirs in scripts/townsfolk.gd)
	for d: Dictionary in all:
		var l: Variant = d.get("lines", {}).get(what, "")
		if l is Array: return l[posmod(which, (l as Array).size())]
		if l != "": return l
	return ""


## Where he works, as he would say it ("" if nothing particular).
static func work(port: String, role: String) -> String:
	var own: String = _data().get(port, {}).get("work", {}).get(role, "")
	var land := _under(_land(port))
	land.reverse()
	for l: Dictionary in land: if own == "": own = l.get("work", {}).get(role, "")
	return own


static func clerk(port: String) -> String:
	var c: String = _data().get(port, {}).get("clerk", "")
	var land := _under(_land(port))
	land.reverse()
	for l: Dictionary in land: if c == "": c = l.get("clerk", "")
	return c if c != "" else "Clerk"


const REALMS := {"Tonga": "Empire of Tonga", "Samoa": "Chiefdoms of Samoa", "Fiji": "Chiefdoms of Fiji", "Hawaii": "Kingdom of Hawaiʻi", "Maui": "Kingdom of Maui", "Oahu": "Kingdom of Oʻahu", "Marquesas": "Marquesas Islands", "Tuamotu": "Tuamotu Islands", "Pohnpei": "Realm of the Saudeleur", "Kosrae": "Kingdom of Kosrae", "Chamorro": "Chamorro Islands", "Maori": "Iwi of Aotearoa", "Calusa": "Kingdom of the Calusa", "Timucua": "Timucua Chiefdoms", "Tocobaga": "Chiefdom of Tocobaga", "Tequesta": "Chiefdom of Tequesta", "Guale": "Chiefdom of Guale", "Beothuk": "Beothuk Country", "Mikmaq": "Miꞌkmaꞌki", "Innu": "Innu Country", "Wabanaki": "Wabanaki Country", "Wampanoag": "Wampanoag Country", "Lenape": "Lenape Country", "Chesapeake": "Chiefdom of the Chesapeake", "Roanoke": "Chiefdom of Roanoke", "Chumash": "Chumash Country", "Haida": "Haida Gwaii", "Makah": "Makah Country",
	"Aztec": "Aztec Empire", "Totonac": "Totonac Lordship of Cempoala", "Huastec": "Huastec Country", "Zapotec": "Zapotec Kingdom", "Coatzacualco": "Lordship of Coatzacualco", "Ecab": "Province of Ecab", "Cozumel": "Island of Cuzamil", "Chetumal": "Province of Chactemal", "Campeche": "Province of Ah Kin Pech", "Champoton": "Province of Chakan Putum", "Chontal": "Land of the Chontal Maya", "Xaragua": "Chiefdom of Xaragua", "Higuey": "Chiefdom of Higüey", "Boriken": "Chiefdoms of Boriken", "Jamaica": "Chiefdoms of Xaymaca", "Cuba": "Chiefdoms of Cuba", "Lucayans": "Lucayan Islands", "Kalinago": "Kalinago Islands", "Caquetio": "Chiefdom of Manaure", "Manteno": "Lordship of the Manteño", "Inca": "Inca Empire",
	"Ming": "Great Ming", "Joseon": "Kingdom of Joseon", "Ashikaga": "Ashikaga Shogunate", "Hosokawa": "Domain of the Hosokawa", "Ouchi": "Domain of the Ōuchi", "Shimazu": "Domain of the Shimazu", "So": "Domain of the Sō", "Matsura": "Domain of the Matsura", "Hojo": "Domain of the Hōjō", "Kakizaki": "Domain of the Kakizaki", "Ryukyu": "Kingdom of Ryukyu",
	"Portugal": "Kingdom of Portugal", "Castile": "Crown of Castile", "Aragon": "Crown of Aragon", "France": "Kingdom of France", "England": "Kingdom of England", "Scotland": "Kingdom of Scotland", "Denmark": "Kingdom of Denmark",
	"Norway": "Kingdom of Norway", "Sweden": "Kingdom of Sweden", "Venice": "Republic of Venice", "Genoa": "Republic of Genoa", "Florence": "Republic of Florence", "Ragusa": "Republic of Ragusa", "Hanse": "The Hanse", "Papal States": "Papal States", "Hospitallers": "Knights of Saint John", "Hungary": "Kingdom of Hungary", "Ottoman": "Ottoman Empire", "Mamluk": "Mamluk Sultanate",
	"Netherlands": "Burgundian Netherlands", "Poland": "Kingdom of Poland", "Lithuania": "Grand Duchy of Lithuania", "Teutonic Order": "Teutonic Order", "Livonia": "Livonian Order", "Pomerania": "Duchy of Pomerania", "Muscovy": "Grand Duchy of Muscovy",
	"Crimea": "Crimean Khanate", "Gujarat": "Sultanate of Gujarat", "Ahmadnagar": "Sultanate of Ahmadnagar", "Bijapur": "Sultanate of Bijapur", "Kolathiri": "Kingdom of the Kolathiri", "Calicut": "Kingdom of the Zamorin", "Cochin": "Kingdom of Cochin", "Venad": "Kingdom of Venad", "Kotte": "Kingdom of Kotte",
	"Jaffna": "Kingdom of Jaffna", "Vijayanagara": "Empire of Vijayanagara", "Gajapati": "Gajapati Kingdom", "Bengal": "Sultanate of Bengal", "Kilwa": "Sultanate of Kilwa", "Mombasa": "Sultanate of Mombasa", "Malindi": "Sultanate of Malindi", "Mogadishu": "Sultanate of Mogadishu", "Swahili": "Swahili Towns", "Adal": "Sultanate of Adal", "Ethiopia": "Empire of Ethiopia", "Jolof": "Jolof Kingdom", "Mali": "Empire of Mali", "Benin": "Kingdom of Benin", "Kongo": "Kingdom of Kongo", "Arakan": "Kingdom of Arakan", "Maldives": "Sultanate of the Maldives", "Morocco": "Kingdom of Fez", "Tlemcen": "Kingdom of Tlemcen", "Hafsid": "Kingdom of Tunis", "Tahirid": "Tahirid Sultanate", "Hormuz": "Kingdom of Hormuz", "Jabrid": "Jabrid Emirate", "Kathiri": "Kathiri Sultanate", "Mahra": "Mahra Sultanate", "Mushasha": "Emirate of the Mushasha", "Samma": "Samma Sultanate of Sindh",
	"Pegu": "Kingdom of Pegu", "Ayutthaya": "Kingdom of Ayutthaya", "Cambodia": "Kingdom of Cambodia", "DaiViet": "Dai Viet", "Champa": "Kingdom of Champa", "Malacca": "Sultanate of Malacca", "Aceh": "Sultanate of Aceh", "Pedir": "Sultanate of Pedir", "Pasai": "Sultanate of Pasai", "Aru": "Kingdom of Aru", "Barus": "Kingdom of Barus", "Patani": "Sultanate of Patani", "Palembang": "Principality of Palembang", "Brunei": "Sultanate of Brunei", "Demak": "Sultanate of Demak", "Tuban": "Regency of Tuban", "Gresik": "Regency of Gresik", "Majapahit": "Kingdom of Majapahit", "Sunda": "Kingdom of Sunda", "Bali": "Kingdom of Bali", "Cebu": "Rajahnate of Cebu", "Butuan": "Rajahnate of Butuan", "Sulu": "Sultanate of Sulu", "Ternate": "Sultanate of Ternate", "Tidore": "Sultanate of Tidore", "Banda": "Banda Islands", "Hitu": "Hitu"}

static func realm(nation: String) -> String:
	return REALMS.get(nation, nation)


## Stage 2.39: in the middle of a sentence: "the Kingdom of Portugal", but "Lübeck".
static func the_realm(nation: String) -> String:
	var r := realm(nation)
	if r.begins_with("The "): return "the " + r.substr(4)
	return "the " + r if REALMS.has(nation) else r
