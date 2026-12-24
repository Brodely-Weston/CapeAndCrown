class_name Guns
## Stage 1.93: guns, and what they fire (data/guns.json). Guns are bought and fitted in sets of 2 to 16 of a kind, one set to a cannon slot; a set is a ship component like any
## other (ShipFittings), its id "gun:<kind>:<how many>". A ship has so many cannon slots, and may carry so many guns in them all together (data/ships.json: slots, cannons).
## A sailing ship has half of every set on either side; a galley has them all in the bow.

const FILE := "res://data/guns.json"
const HOLD_BACK := 0.92                      # other people's gunners don't fire at the very end of their range

static var _data := {}
static var _icons := {}


static func data() -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func gun(id: String) -> Dictionary:
	return data().guns.get(id, {})


static func shot(id: String) -> Dictionary:
	return data().shot.get(id, {})


static func shots() -> Array:
	return data().shot.keys()


static func set_id(kind: String, n: int) -> String:
	return "gun:%s:%d" % [kind, n]


## [kind, how many] of a component id; ["", 0] if it is no set of guns.
static func parts(id: String) -> Array:
	var p := id.split(":")
	return [p[1], int(p[2])] if p.size() == 3 and p[0] == "gun" and not gun(p[1]).is_empty() else ["", 0]


## A set as a ship component (ShipFittings.component).
static func component(id: String) -> Dictionary:
	var p := parts(id)
	if p[1] == 0: return {}
	var g := gun(p[0])
	return {"kind": "cannon", "name": "%s ×%d" % [g.name, p[1]], "guns": p[1], "gun": p[0], "effects": {}, "blurb": g.blurb}


## The numbers of a gun, in words.
static func figures(kind: String) -> String:
	var g := gun(kind)
	return "%d lb  ·  range %d m  ·  damage %.1f a ball  ·  reloads in %d s  ·  accuracy %d%%" % [int(g.lb), int(g.range), float(g.damage), int(round(float(g.reload))), int(round(float(g.accuracy) * 100.0))]


static func takes(kind: String) -> String:
	return ", ".join((gun(kind).takes as Array).map(func(s: String) -> String: return String(shot(s).name).to_lower()))


## What a shot does, in words.
static func shot_figures(id: String) -> String:
	var s := shot(id)
	var out: Array = []
	if float(s.hull) >= 0.9: out.append("full damage to the hull")
	elif float(s.hull) >= 0.2: out.append("%d%% damage to the hull" % int(float(s.hull) * 100.0))
	if float(s.rig) >= 0.5: out.append("cuts sails and rigging")
	if float(s.crew) >= 0.5: out.append("kills crew")
	if float(s.burn) > 0.0: out.append("sets her on fire")
	if float(s.range) < 1.0: out.append("%d%% of the gun's range" % int(float(s.range) * 100.0))
	return ", ".join(out)


static func icon(id: String) -> Texture2D:
	var f := "res://assets/items/%s.png" % id
	if not _icons.has(f): _icons[f] = load(f) if ResourceLoader.exists(f) else null
	return _icons[f]


## The picture of any component there is one of: a set of guns.
static func component_icon(id: String) -> Texture2D:
	var p := parts(id)
	return icon("gun_" + String(p[0])) if p[1] > 0 else null


# ------------------------------------------------------------------ what a ship carries
## The most guns this type of ship may carry.
static func room(type: String) -> int:
	return int(World.ships.get(type, {}).get("cannons", 0))


## How many are in her slots.
static func count(fittings: Dictionary) -> int:
	var n := 0
	for id: String in fittings.get("cannon", []): n += int(parts(id)[1])
	return n


## Her sets: [{slot, kind, n}].
static func sets(fittings: Dictionary) -> Array:
	var out: Array = []
	var c: Array = fittings.get("cannon", [])
	for i in c.size():
		var p := parts(c[i])
		if p[1] > 0: out.append({"slot": i, "kind": p[0], "n": p[1]})
	return out


static func is_galley(type: String) -> bool:
	return String(World.ships.get(type, {}).get("hull", "")) == "galley"


## The guns that bear on each side: {"bow": [{slot, kind, n}]} or {"port": [...], "starboard": [...]}; empty if she has none.
static func batteries(type: String, fittings: Dictionary) -> Dictionary:
	var s := sets(fittings)
	if s.is_empty(): return {}
	if is_galley(type): return {"bow": s}
	var half := s.map(func(p: Dictionary) -> Dictionary: return {"slot": p.slot, "kind": p.kind, "n": int(ceil(int(p.n) / 2.0))})
	return {"port": half, "starboard": half}


## What one of the sea's other ships is armed with: made up when it is first asked, as her builders would have done it, and hers from then on (whoever takes her has them).
static func fit_out(s: Dictionary) -> Dictionary:
	if s.has("fittings"): return s.fittings
	var f := ShipFittings.shape(s.type, {})
	s.fittings = f
	var left := room(s.type)
	var slots: int = (f.cannon as Array).size()
	if left <= 0 or slots == 0: return f
	var st: Dictionary = World.ships[s.type]
	var O: Dictionary = data().outfits
	var kinds: Array = O[data().origins.get(String(st.get("origin", "")), "west")][0 if float(st.tons) < 60.0 else (1 if float(st.tons) < 200.0 else 2)]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(int(s.get("uid", 0)) * 7919 + 1502)
	var from := rng.randi() % kinds.size()
	if is_galley(s.type) and float(st.tons) >= 150.0 and left > 4:                      # (a great galley's one great gun; and its fellow)
		f.cannon[0] = set_id("courser", 2)
		left -= 2
	for i in slots:
		if f.cannon[i] != "" or left <= 0: continue
		var open: int = (f.cannon as Array).count("")
		var kind: String = kinds[(from + i) % kinds.size()]
		var n := int(ceil(left / float(open) / 2.0)) * 2
		n = clampi(n, 2, mini(left, int(gun(kind).sizes[1])))
		f.cannon[i] = set_id(kind, n)
		left -= n
	return f


# ------------------------------------------------------------------ founders: where they are to be had
static func founders_at(port: Dictionary) -> Array:
	var r := Regions.of_nation(String(port.get("nation", "")))
	return data().founders.keys().filter(func(g: String) -> bool: return r in data().founders[g])


## The kinds of gun sold in a port, cheapest first.
static func sold_at(port: Dictionary) -> Array:
	var here := founders_at(port)
	var tier: int = {"village": 1, "port": 2, "capital": 3}.get(String(port.get("kind", "port")), 1)
	var out: Array = data().guns.keys().filter(func(k: String) -> bool: return int(gun(k).tier) <= tier and (gun(k).makers as Array).any(func(m: String) -> bool: return m in here))
	out.sort_custom(func(a: String, b: String) -> bool: return float(gun(a).price) < float(gun(b).price))
	return out


## The sizes a kind of gun is sold in.
static func sizes(kind: String) -> Array:
	return range(int(gun(kind).sizes[0]), int(gun(kind).sizes[1]) + 1, 2)


static func price(id: String) -> int:
	var p := parts(id)
	return int(gun(p[0]).price) * int(p[1]) if p[1] > 0 else 0


## What the founder gives for them again.
static func worth(id: String) -> int:
	return price(id) / 2


## The shot sold in a port: what its founders' guns fire, and stone anywhere that has a founder.
static func shot_at(port: Dictionary) -> Array:
	var want := {}
	for k in sold_at(port):
		for s in gun(k).takes: want[s] = true
	return shots().filter(func(s: String) -> bool: return want.has(s))


## What this gun fires, asked for `want`: that, if it can and there is some; else its own ball, or whatever there is that it takes ("" if nothing). lots: shot -> how many; {} for no end of it.
static func fires(kind: String, want: String, lots: Dictionary, endless := false) -> String:
	var t: Array = gun(kind).takes
	if want in t and (endless or int(lots.get(want, 0)) > 0): return want
	for s: String in t:
		if s in ["stone", "iron", "lead"] and (endless or int(lots.get(s, 0)) > 0): return s
	return ""
