class_name Guns
## Stage 1.93: guns, and what they fire (data/guns.json). Guns are bought and fitted in sets of 2 to 16 of a kind, one set to a cannon slot; a set is a ship component like any
## other (ShipFittings), its id "gun:<kind>:<how many>". A ship has so many cannon slots, and may carry so many guns in them all together (data/ships.json: slots, cannons).
## A sailing ship has half of every set on either side; a galley has them all in the bow. (Stage 2.20) A galleass has some ahead and the rest on her sides ("bow_guns" in ships.json).
## Stage 2.18: a gun may be cast (or forged) of better or poorer metal, and be more or less eaten by rust. Both are part of its kind, wherever a kind is asked for: "saker" is one of
## ordinary bronze as it left the founder, "saker:royal", "saker:worn", "saker:royal:worn" others (key(), base(), metal(), state()), and gun() gives each its own figures.

const FILE := "res://data/guns.json"
const HOLD_BACK := 0.92                      # other people's gunners don't fire at the very end of their range

static var _data := {}
static var _icons := {}


static func data() -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


## Stage 2.18: `id` may name its metal and state too.
static func gun(id: String) -> Dictionary:
	if not ":" in id: return data().guns.get(id, {})
	if not _made.has(id): _made[id] = _make(id)
	return _made[id]


static var _made := {}

## The figures of a gun of this metal in this state: the kind's own, changed by both. {} if there is no such gun.
static func _make(id: String) -> Dictionary:
	var g: Dictionary = data().guns.get(base(id), {})
	var m: Dictionary = data().metals.get(metal(id), {})
	if g.is_empty() or m.is_empty() or m.family != g.metal or key(base(id), metal(id), state(id)) != id: return {}
	var s: Dictionary = data().states[state(id)]
	var out := g.duplicate()
	for k: String in m.effects: out[k] = float(g[k]) * (1.0 + float(m.effects[k])) * (1.0 + float(s.effects[k]))
	out.accuracy = minf(float(out.accuracy), 0.97)
	out.price = int(round(float(g.price) * float(m.price) * float(s.price) / 5.0)) * 5
	var name: String = String(g.name).trim_prefix("Wrought-iron ") if m.adj != "" else String(g.name)
	var words: Array = [s.adj[g.metal], m.adj, name.to_lower()].filter(func(w: String) -> bool: return w != "")
	out.name = " ".join(words)
	out.name = String(out.name).left(1).to_upper() + String(out.name).substr(1)
	return out


## The name such a gun goes by: what is ordinary is left out.
static func key(kind: String, metal_ := "", state_ := "pristine") -> String:
	return kind + (":" + metal_ if metal_ != "" and metal_ != plain(kind) else "") + (":" + state_ if state_ != "pristine" else "")


static func base(id: String) -> String:
	return id.get_slice(":", 0)


## The ordinary metal of a kind of gun.
static func plain(id: String) -> String:
	return String(data().guns.get(base(id), {}).get("metal", "bronze"))


static func metal(id: String) -> String:
	for p in id.split(":").slice(1): if not data().states.has(p): return p
	return plain(id)


static func state(id: String) -> String:
	for p in id.split(":").slice(1): if data().states.has(p): return p
	return "pristine"


## The metals a kind of gun can be made of, the poorest first.
static func metals_of(kind: String) -> Array:
	var out: Array = data().metals.keys().filter(func(m: String) -> bool: return data().metals[m].family == plain(kind))
	out.sort_custom(func(a: String, b: String) -> bool: return int(data().metals[a].rank) < int(data().metals[b].rank))
	return out


static func state_name(id: String) -> String:
	return data().states[state(id)].name[plain(id)]


## "Royal bronze, corroded".
static func make_text(id: String) -> String:
	return "%s, %s" % [data().metals[metal(id)].name, state_name(id).to_lower()]


## What its metal and its state do to it, in words: "+12% damage, −10% reload time" ("" for an ordinary gun as new).
static func make_effects(id: String) -> String:
	var g := gun(id)
	var b := gun(base(id))
	var out: Array = []
	for k: Array in [["damage", "damage"], ["range", "range"], ["accuracy", "accuracy"], ["reload", "reload time"]]:
		var d := roundi((float(g[k[0]]) / float(b[k[0]]) - 1.0) * 100.0)
		if d != 0: out.append("%s%d%% %s" % ["+" if d > 0 else "−", absi(d), k[1]])
	return ", ".join(out)


static func shot(id: String) -> Dictionary:
	return data().shot.get(id, {})


static func shots() -> Array:
	return data().shot.keys()


static func set_id(kind: String, n: int) -> String:
	return "gun:%s:%d" % [kind, n]


## [kind (with its metal and state), how many] of a component id; ["", 0] if it is no set of guns.
static func parts(id: String) -> Array:
	var p := id.split(":")
	if p.size() < 3 or p[0] != "gun" or not p[-1].is_valid_int(): return ["", 0]
	var k := ":".join(p.slice(1, -1))
	return [k, int(p[-1])] if not gun(k).is_empty() else ["", 0]


## A set as a ship component (ShipFittings.component).
static func component(id: String) -> Dictionary:
	var p := parts(id)
	if p[1] == 0: return {}
	var g := gun(p[0])
	return {"kind": "cannon", "name": "%s ×%d" % [g.name, p[1]], "guns": p[1], "gun": p[0], "effects": {}, "blurb": g.blurb}


## The numbers of a gun, in words.
static func figures(kind: String) -> String:
	var g := gun(kind)
	return "%s lb  ·  weighs %s  ·  range %d m  ·  damage %.1f a ball  ·  reloads in %d s  ·  accuracy %d%%  ·  %s" % [pounds(g), heavy(float(g.kg)), int(g.range), float(g.damage), int(round(float(g.reload))), int(round(float(g.accuracy) * 100.0)), turns(kind)]


## "½", "1½", "24".
static func pounds(g: Dictionary) -> String:
	var n := int(float(g.lb))
	return ("" if n == 0 else str(n)) + ("½" if float(g.lb) - n > 0.25 else "")


## "640 kg", "3.3 t".
static func heavy(kg_: float) -> String:
	return "%d kg" % roundi(kg_) if kg_ < 1000.0 else "%.1f t" % (kg_ / 1000.0)


## How readily it is turned, in words (degrees depend on where in the ship it stands: arc_text()).
static func turns(kind: String) -> String:
	var t := float(gun(kind).get("train", 1.0))
	return "swings freely" if gun(kind).get("swivel", false) else ("turns easily" if t > 1.03 else ("turns well" if t > 0.93 else ("slow to turn" if t > 0.77 else "hardly turns")))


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
	var tr := float(s.get("train", 1.0))
	if absf(tr - 1.0) > 0.06: out.append("a %s arc of fire" % ("wider" if tr > 1.0 else "narrower"))
	return ", ".join(out)


static func icon(id: String) -> Texture2D:
	var f := "res://assets/items/%s.png" % id
	if not _icons.has(f): _icons[f] = load(f) if ResourceLoader.exists(f) else null
	return _icons[f]


## The picture of any component there is one of: a set of guns.
static func component_icon(id: String) -> Texture2D:
	if id.begins_with("fig_") or id.begins_with("eq_"): return icon("gear_" + id)          # (Stage 2.63: figureheads and special equipment)
	var p := parts(id)
	if id.begins_with("fit:"): return icon("gear_%s_%s" % [id.get_slice(":", 1), id.get_slice(":", 2)])          # (Stage 2.46: armour and sails: tests/gear_pictures.gd)
	return picture(p[0]) if p[1] > 0 else null


## A gun's picture. Those of one kind are on a sheet (tools/items/build_guns.py): a row for each metal, a column for each state.
static func picture(id: String) -> Texture2D:
	if not ":" in id: return icon("gun_" + id)
	if _icons.has(id): return _icons[id]
	var sheet := icon("guns_" + base(id))
	if sheet == null: return icon("gun_" + base(id))
	var rows := metals_of(id)
	var size := Vector2(sheet.get_width() / float(data().states.size()), sheet.get_height() / float(rows.size()))
	var a := AtlasTexture.new()
	a.atlas = sheet
	a.region = Rect2(Vector2(data().states.keys().find(state(id)), rows.find(metal(id))) * size, size)
	_icons[id] = a
	return a


# ------------------------------------------------------------------ what a ship carries
## The most guns this type of ship may carry.
static func room(type: String) -> int:
	return int(World.ships.get(type, {}).get("cannons", 0))


## How many are in her slots.
static func count(fittings: Dictionary) -> int:
	var n := 0
	for id: String in fittings.get("cannon", []): n += int(parts(id)[1])
	return n


## Stage 2.81: what she can bear, as well as how many. All her guns together (tonnes), the heaviest single one (kg), and the last year whose guns she takes: a ship of 1502 was not built for those that
## came after her (data/ships.json: gun_tons, gun_max, until; the guns' own: kg, year).
static func burden(type: String) -> float: return float(World.ships.get(type, {}).get("gun_tons", 0.0))
static func stoutest(type: String) -> float: return float(World.ships.get(type, {}).get("gun_max", 0.0))
static func until(type: String) -> int: return int(World.ships.get(type, {}).get("until", 1502))


## Of a later day than 1502: to be had at Lisbon only, for nothing, and only ships of their own time can mount them, while all of it is tried.
static func later(kind: String) -> bool: return int(gun(kind).get("year", 1500)) > 1502


## What the guns in these slots weigh, in tonnes.
static func weight(fittings: Dictionary) -> float:
	var kg_ := 0.0
	for id: String in fittings.get("cannon", []):
		var p := parts(id)
		if p[1] > 0: kg_ += float(gun(p[0]).kg) * int(p[1])
	return kg_ / 1000.0


## Why no ship of this type can mount this kind of gun, however few ("" if she can).
static func unfit(type: String, kind: String) -> String:
	var g := gun(kind)
	if g.is_empty() or room(type) == 0: return "She was not built to carry guns."
	if int(g.year) > until(type): return "A gun of a later day (%d): %s." % [int(g.year), "ships of 1502 were not built for it" if until(type) <= 1502 else "her like had gone out of use by then"]
	if float(g.kg) > stoutest(type): return "Too heavy for her: one weighs %s, and her deck and sides will bear no gun above %s." % [heavy(float(g.kg)), heavy(stoutest(type))]
	return ""


## Her sets: [{slot, kind, n}].
static func sets(fittings: Dictionary) -> Array:
	var out: Array = []
	var c: Array = fittings.get("cannon", [])
	for i in c.size():
		var p := parts(c[i])
		if p[1] > 0: out.append({"slot": i, "kind": p[0], "n": p[1]})
	return out


## Are all her guns ahead?
static func is_galley(type: String) -> bool:
	return String(World.ships.get(type, {}).get("hull", "")) == "galley" and bow_guns(type) == 0


## Of the guns of a ship that has some ahead and some on her sides, how many are ahead (0: she has them all in one way or the other).
static func bow_guns(type: String) -> int:
	return int(World.ships.get(type, {}).get("bow_guns", 0))


## Her sets shared out between bow and sides, each set as far as it goes: [{slot, kind, n: ahead, side: on either side}].
static func shared(all_sets: Array, bow: int, all: int) -> Array:
	var out: Array = []
	var n := 0
	var ahead := 0
	for p: Dictionary in all_sets:
		n += int(p.n)
		var b := mini(roundi(float(n) * bow / maxf(1.0, all) * 0.5) * 2, bow) - ahead        # (in pairs, as the guns come)
		b = clampi(b, 0, int(p.n))
		ahead += b
		out.append({"slot": p.slot, "kind": p.kind, "n": b, "side": ceili((int(p.n) - b) / 2.0)})
	return out


## The guns that bear on each side (Stage 2.23: and where each set stands: `look`, `turn`, see bearing_of()): {"bow": [{slot, kind, n}]} or {"port": [...], "starboard": [...]}, or all three; empty if she has none.
static func batteries(type: String, fittings: Dictionary) -> Dictionary:
	var s := sets(fittings)
	if s.is_empty(): return {}
	if is_galley(type): return {"bow": _placed(type, "bow", s)}
	if bow_guns(type) > 0:
		var sh := shared(s, bow_guns(type), room(type))
		var out := {}
		for w: String in ["bow", "port", "starboard"]:
			var own: Array = sh.map(func(p: Dictionary) -> Dictionary: return {"slot": p.slot, "kind": p.kind, "n": p.n if w == "bow" else p.side}).filter(func(p: Dictionary) -> bool: return int(p.n) > 0)
			if not own.is_empty(): out[w] = _placed(type, w, own)
		return out
	var half := s.map(func(p: Dictionary) -> Dictionary: return {"slot": p.slot, "kind": p.kind, "n": int(ceil(int(p.n) / 2.0))})
	return {"port": _placed(type, "port", half), "starboard": _placed(type, "starboard", half.duplicate(true))}


## Stage 2.23: how far each set can be trained. ---------------------------------------------------------------------------------------------------------------------------------
static var _places := {}
static var _arcs := {}

## Where the guns of a side stand, in the order its places are filled: [[what, how far forward 0..1, degrees she looks forward (bow: to starboard)]].
static func places(type: String, side: String) -> Array:
	if _places.is_empty(): _places = JSON.parse_string(FileAccess.get_file_as_string("res://data/gun_places.json"))
	return _places.get(type, {}).get({"bow": "B", "port": "P", "starboard": "S"}[side], [])


## What the place allows a set of n guns that starts at the first'th place of that side: Vector2(which way it looks: radians forward of straight out (bow: to starboard), how far to either side).
static func bearing_of(type: String, side: String, first: int, n: int, kind: String) -> Vector2:
	var swivel: bool = gun(kind).get("swivel", false)
	var key_ := "%s %s %d %d %s" % [type, side, first, n, swivel]
	if not _arcs.has(key_):
		var R: Dictionary = data().places
		var list := places(type, side)
		var mid := 0.0
		var half := 0.0
		var k := 0
		for i in n:
			var p: Array = list[first + i] if first + i < list.size() else (["low", 0.5, 0] if side != "bow" else ["flank", 0.9, 0])      # (more guns than places: the rest are below)
			mid += float(p[2]) + (0.0 if side == "bow" else clampf((float(p[1]) - 0.45) / 0.45, -1.0, 1.0) * float(R.look))
			half += float((R[p[0]] as Array)[1 if swivel else 0])
			k += 1
		_arcs[key_] = Vector2(deg_to_rad(mid / maxf(1.0, k)), deg_to_rad(half / maxf(1.0, k)))
	return _arcs[key_]


## The arc of a set (one of batteries(), with its `look` and `turn`) with this shot in it: Vector2(from, to), radians from straight out as angles on the water go (Combat.battery_dir(..).angle_to()).
static func arc(p: Dictionary, side: String, shot_ := "") -> Vector2:
	var half := float(p.turn) * float(gun(p.kind).get("train", 1.0)) * (float(shot(shot_).get("train", 1.0)) if shot_ != "" else 1.0)
	half = minf(half, 1.30)
	var mid := float(p.look) * (-1.0 if side == "starboard" else 1.0)
	return Vector2(mid - half, mid + half)


## "trains 34° either way, looking 6° ahead", for a slot's guns.
static func arc_text(p: Dictionary, side: String, shot_ := "") -> String:
	var a := arc(p, side, shot_)
	var off := roundi(rad_to_deg(float(p.look)))
	return "%d° either way" % roundi(rad_to_deg(a.y - a.x) * 0.5) + ("" if absi(off) < 2 or side == "bow" else ", looking %d° %s" % [absi(off), "forward" if off > 0 else "aft"])


## Each set of a side told where it stands.
static func _placed(type: String, side: String, list: Array) -> Array:
	var i := 0
	for p: Dictionary in list:
		var b := bearing_of(type, side, i, int(p.n), p.kind)
		p.look = b.x
		p.turn = b.y
		i += int(p.n)
	return list


## What sort of captain has this ship, for how good her guns are: "pirate", "patrol" or "trade".
static func _keeper(s: Dictionary) -> String:
	if s.get("escort", false): return "patrol"
	for f: Dictionary in Merchants.fleets:
		if (f.ships as Array).any(func(o: Dictionary) -> bool: return is_same(o, s)):
			var r: String = f.get("role", "trade")
			return "patrol" if r == "escort" else (r if data().quality.has(r) else "trade")
	return "trade"


static func _draw(rng: RandomNumberGenerator, odds: Array) -> int:
	var x: float = rng.randf() * odds.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	for i in odds.size():
		x -= float(odds[i])
		if x < 0.0: return i
	return odds.size() - 1


## This kind of gun as somebody else's might be: its metal the best there is of it up to this rank.
static func _as_kept(kind: String, rank: int, state_: String) -> String:
	var m := plain(kind)
	for k: String in metals_of(kind): if int(data().metals[k].rank) <= rank: m = k
	return key(kind, m, state_)


## "Corroded" and the like: how the guns in these slots have kept, if all alike ("" if not, or if they are as new).
static func state_of(fittings: Dictionary) -> String:
	var s := sets(fittings)
	if s.is_empty() or state(s[0].kind) == "pristine": return ""
	return state_name(s[0].kind) if s.all(func(p: Dictionary) -> bool: return state(p.kind) == state(s[0].kind)) else ""


## What one of the sea's other ships is armed with: made up when it is first asked, as her builders would have done it, and hers from then on (whoever takes her has them).
## (Stage 2.18) All her guns are of one quality: s.guns_new = as the founder sends them out; else as people of her sort keep them (data/guns.json: quality).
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
	var how := RandomNumberGenerator.new()
	how.seed = hash(int(s.get("uid", 0)) * 104729 + 218)
	var q: Dictionary = data().quality[_keeper(s)] if not s.get("guns_new", false) else {"metals": [0, 1], "states": [1]}
	var rank := _draw(how, q.metals)
	var kept: String = data().states.keys()[_draw(how, q.states)]
	if O.own.has(s.type):                                                              # (Stage 2.81: a ship of a later day, as she was armed)
		for i in mini(slots, (O.own[s.type] as Array).size()): f.cannon[i] = set_id(_as_kept(O.own[s.type][i][0], rank, kept), int(O.own[s.type][i][1]))
		return f
	var spare := burden(s.type)                                                        # (Stage 2.81: what she can still bear, in tonnes)
	var least: Array = (O[data().origins.get(String(st.get("origin", "")), "west")][0] as Array).duplicate()
	least.sort_custom(func(a: String, b: String) -> bool: return float(gun(a).kg) < float(gun(b).kg))
	var feather := float(gun(least[0]).kg) / 1000.0
	if is_galley(s.type) and float(st.tons) >= 150.0 and left > 4 and unfit(s.type, "courser") == "":                      # (a great galley's one great gun; and its fellow)
		f.cannon[0] = set_id(_as_kept("courser", rank, kept), 2)
		left -= 2
		spare -= 2.0 * float(gun("courser").kg) / 1000.0
	for i in slots:
		if f.cannon[i] != "" or left <= 0: continue
		var open: int = (f.cannon as Array).count("")
		var n := int(ceil(left / float(open) / 2.0)) * 2
		var kind: String = least[0]
		for k in kinds.size():                                                         # (the first of those her builders use that she can bear, with something left for the rest)
			var K: String = kinds[(from + i + k) % kinds.size()]
			var m := clampi(n, 2, mini(left, int(gun(K).sizes[1])))
			if unfit(s.type, K) == "" and float(gun(K).kg) * m / 1000.0 <= (spare - (left - m) * feather) * (1.0 if open == 1 else 0.6) :
				kind = K
				break
		n = clampi(n, 2, mini(left, int(gun(kind).sizes[1])))
		f.cannon[i] = set_id(_as_kept(kind, rank, kept), n)
		left -= n
		spare -= float(gun(kind).kg) * n / 1000.0
	return f


# ------------------------------------------------------------------ founders: where they are to be had
static func founders_at(port: Dictionary) -> Array:
	var r := Regions.of_nation(String(port.get("nation", "")))
	return data().founders.keys().filter(func(g: String) -> bool: return r in data().founders[g])


## The kinds of gun sold in a port, cheapest first.
static func sold_at(port: Dictionary) -> Array:
	var here := founders_at(port)
	var tier := _tier(port)
	var out: Array = data().guns.keys().filter(func(k: String) -> bool: return not later(k) and int(gun(k).tier) <= tier and (gun(k).makers as Array).any(func(m: String) -> bool: return m in here))
	out.sort_custom(func(a: String, b: String) -> bool: return float(gun(a).price) < float(gun(b).price))
	return out


## Stage 2.81, TEMPORARY, while guns and ships of later than 1502 are tried: all such guns at Lisbon, for nothing, the oldest first.
static func later_at(port: Dictionary) -> Array:
	if String(port.get("id", "")) != "lisbon": return []
	var out: Array = data().guns.keys().filter(later)
	out.sort_custom(func(a: String, b: String) -> bool: return [int(gun(a).year), float(gun(a).kg)] < [int(gun(b).year), float(gun(b).kg)])
	return out


static func _tier(port: Dictionary) -> int:
	return {"village": 1, "port": 2, "capital": 3}.get(String(port.get("kind", "port")), 1)


## The metals a port's founders will cast (or forge) this kind of gun in.
static func metals_at(port: Dictionary, kind: String) -> Array:
	return metals_of(kind).filter(func(m: String) -> bool: return int(data().metals[m].tier) <= _tier(port))


## Old guns lying in a founder's yard, taken out of ships: another lot every month. Set ids, some of them kinds he couldn't cast himself.
static func old_at(port: Dictionary, month: int) -> Array:
	var here := founders_at(port)
	var kinds: Array = data().guns.keys().filter(func(k: String) -> bool: return not later(k) and int(gun(k).tier) <= _tier(port) + 1 and (gun(k).makers as Array).any(func(m: String) -> bool: return m in here))
	if kinds.is_empty(): return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d old guns" % [port.id, month])
	var out: Array = []
	for i in rng.randi_range(1, 1 + _tier(port)):
		var k: String = kinds[rng.randi() % kinds.size()]
		var n := clampi(2 * rng.randi_range(1, 4), int(gun(k).sizes[0]), int(gun(k).sizes[1]))
		out.append(set_id(_as_kept(k, _draw(rng, data().quality.old.metals), data().states.keys()[_draw(rng, data().quality.old.states)]), n))
	return out


## This set scoured, bored out and made as new; and what the founder asks for it (more than it adds to what he would give for them).
static func mended(id: String) -> String:
	var p := parts(id)
	return set_id(key(base(p[0]), metal(p[0])), p[1])


static func mend_cost(id: String) -> int:
	return int(ceil((price(mended(id)) - price(id)) * 0.6))


## The sizes a kind of gun is sold in.
static func sizes(kind: String) -> Array:
	return range(int(gun(kind).sizes[0]), int(gun(kind).sizes[1]) + 1, 2)


static func price(id: String) -> int:
	var p := parts(id)
	return int(gun(p[0]).price) * int(p[1]) if p[1] > 0 and not later(p[0]) else 0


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
