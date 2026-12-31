class_name TownLayout
extends RefCounted
## Stage 2.26: a town on foot laid out by zones, as in a city builder. A town with a street plan in data/town_layouts.json is not
## built house for house as the open world has it: its quay, walls, towers and palace are (they come from the same blueprint), and
## between them its streets and squares run as drawn, and every frontage fills itself, wall to wall, with what belongs to its zone:
##   residential   houses, with kitchen gardens and washing lines       commercial   shops with their counters open on the street
##   industrial    workshops, timber and barrels in the yards            fishery      (a kind of industrial) low houses, nets, boats
##   civic         the public buildings and the better houses round them
## What each zone builds, in what proportion, and what stands about it is the culture's town kit (data/kits/<kit>.json), shared by all
## the towns of those nations. Every building is tagged with its zone (b.zone), its street and its number along it.
## Places are given as [t, u]: metres along the quay from its middle, and inland of it. Result, in the town's own coordinates:
##   sites      [{type, role, zone, trade, at, az, street}]: buildings, their front toward az
##   streets    [{name, kind, w, pts, paving, gutter, steps}]      squares   [{name, paving, c, ax, az, h, opt}]
##   pieces     [[name, place, facing (az), what it stands on: "" | "tilt"]]      meets   [[place, reach, kind]]

const CELL := 0.5
const KITS := "res://data/kits/%s.json"

static var _all := {}
static var _kits := {}
static var _plans := {}

var spec: Dictionary
var kit: Dictionary
var pid := ""
var sites: Array = []
var streets: Array = []
var squares: Array = []
var pieces: Array = []
var meets: Array = []
var rng := RandomNumberGenerator.new()
var shore := Vector2.ZERO
var out := Vector2.ZERO
var side := Vector2.ZERO
var plan: TownPlan
var log_ := []                          # what could not be put where it was asked for (tests)

var _x0 := 0.0
var _z0 := 0.0
var _nx := 0
var _nz := 0
var _occ := PackedByteArray()           # what is on each half metre: 0 nothing, 1 a building, 2 street or square, 3 out of bounds, 4 a piece, 5 before a door
var _stands: Array = []                 # every house as it is: [middle, along its front, half size]


static func has(port: String) -> bool:
	if _all.is_empty(): _all = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_layouts.json"))
	return _all.has(port)


static func kit_of(name: String) -> Dictionary:
	if not _kits.has(name):
		var k: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KITS % name))
		k["parts"] = JSON.parse_string(FileAccess.get_file_as_string(k.meta))
		_kits[name] = k
	return _kits[name]


## The kit for towns of a nation ({} if none has been made for its people yet).
static func kit_for(nation: String) -> String:
	for f in DirAccess.get_files_at("res://data/kits"):
		if f.ends_with(".json") and not f.ends_with("_models.json") and nation in kit_of(f.get_basename()).get("nations", []): return f.get_basename()
	return ""


func at(t: float, u: float) -> Vector2:
	return shore + side * t - out * u


## Stage 2.34: a town's plan. Lisbon's is drawn in data/town_layouts.json itself; an entry with "plan" there takes the finished one that
## tools/towns/build_layouts.py made (data/town_plans/<culture>.json), with whatever else the entry says put over it.
static func spec_of(port: String) -> Dictionary:
	if not has(port): return {}
	var e: Dictionary = _all[port]
	if not e.has("plan"): return e
	if not _plans.has(port): _plans[port] = ((JSON.parse_string(FileAccess.get_file_as_string("res://data/town_plans/%s.json" % e.plan)) as Dictionary)[port] as Dictionary).merged(e, true)
	return _plans[port]


## Every building has its place in it already.
func finished() -> bool:
	return spec.has("buildings")


var things: TownThings                  # Stage 2.34: what the culture has for its rooms and streets (null: Lisbon, which has its own)


## A piece's measures, of the town kit or of the culture's things.
func part(name: String) -> Dictionary:
	return TownThings.info(name) if TownThings.is_thing(name) else kit.parts.pieces[name]


## One of those that will do for a use: "stall", "tree", "goods"...
func any(use: String) -> String:
	var l: Array = (kit.get("uses", {}).get(use, []) as Array) + (things.all(use).filter(func(n: String) -> bool: return things.info_[n].kind == "free") if things else [])
	return l[rng.randi() % l.size()] if not l.is_empty() else ""


func is_stall(name: String) -> bool:
	return "stall" in TownThings.info(name)["for"] if TownThings.is_thing(name) else name.begins_with("stall")


func leans(name: String) -> bool:
	return TownThings.info(name)["for"][0] in TownThings.LEANS if TownThings.is_thing(name) else name in TownWalk.LEAN


## Which way "n", "s", "e", "w" is: inland, to the water, along the quay. (A finished plan has degrees too: 0 the water, 90 along the quay.)
func dir(d: Variant) -> Vector2:
	if not d is String: return out * cos(deg_to_rad(float(d))) + side * sin(deg_to_rad(float(d)))
	return {"n": -out, "s": out, "e": -side, "w": side}[d]


func tu(q: Vector2) -> Vector2:
	return Vector2((q - shore).dot(side), -(q - shore).dot(out))


# ------------------------------------------------------------------ laying it out
func lay(plan_: TownPlan, port: String) -> void:
	plan = plan_
	pid = port
	spec = spec_of(port)
	kit = kit_of(spec.kit)
	if finished() and TownThings.has(spec.culture): things = TownThings.of(spec.culture)
	shore = plan.shore
	out = plan.out
	side = plan.side
	rng.seed = hash(port + " streets")
	if finished(): plan.canals = TownCanals.of(plan, spec)
	if finished(): WaterWalks.read(plan, spec)
	_grid()
	for s: Array in spec.squares:
		var o: Dictionary = s[6]
		var front: float = s[3]
		var mid_ := at((float(s[2]) + float(s[4])) * 0.5, (float(s[3]) + float(s[5])) * 0.5) + plan.origin
		if finished() and front < 16.0 and not plan.quay.is_empty() and (not plan.ramped() or World.height_at(mid_.x, mid_.y) < plan.DECK + 1.9):      # (Stage 2.34: a square by the water runs down to the quay)
			for t: float in [float(s[2]), (float(s[2]) + float(s[4])) * 0.5, float(s[4])]:
				var past: float = plan.quay_at(at(t, front))[0] - plan.quay_w - 2.5
				if plan.quay_at(at(t, front))[1] < 1.0: front = minf(front, float(s[3]) - past)
		var a := at(s[2], front)
		var b := at(s[4], s[5])
		squares.append({"name": s[0], "paving": s[1], "c": (a + b) * 0.5, "ax": side, "az": -out, "h": Vector2(absf(s[4] - s[2]), absf(s[5] - s[3])) * 0.5, "opt": o})
	for s: Array in spec.streets:
		if s[1] == "boardwalk": continue                                  # (Stage 2.71: over the water: water_walks.gd)
		if s[1] == "bridge" and plan.canals: continue                    # (they are built, not laid: town_canals.gd)
		var k: Dictionary = kit.streets[s[1]]
		streets.append({"name": s[0], "kind": s[1], "w": float(s[2]), "pts": _dense((s[3] as Array).map(func(p: Array) -> Vector2: return at(p[0], p[1]))), "paving": k.paving, "gutter": k.gutter, "steps": k.get("steps", false), "order": k.order, "front": k.get("front", true), "lamps": k.lamps})
	if finished(): _approaches()
	for q in squares: _fill_rect(q.c, q.ax, q.az, q.h - Vector2(0.3, 0.3), 2)
	for s in streets: _fill_line(s.pts, s.w * 0.5 - (0.05 if s.steps else 0.3), 2)            # (a little short: what fronts on it stands right at its edge)
	for s in streets:                                                  # (no house's corner on the stairs)
		if not s.steps: continue
		for i in s.pts.size() - 1: _stands.append([(s.pts[i] + s.pts[i + 1]) * 0.5, (s.pts[i + 1] - s.pts[i]).normalized(), Vector2(s.pts[i].distance_to(s.pts[i + 1]) * 0.5, s.w * 0.5 - 0.02)])
	if finished():
		_lay_finished()
		return
	for s: Array in spec.sites: _site(s)
	for s in sites: s["fixed"] = true                                # (where it stands by hand)
	for p: Array in spec.pieces: _piece(p[0], at(p[1], p[2]), dir(p[3]), p[4] if p.size() > 4 else "", true)
	for q in squares:
		if not q.opt.get("soft", false): _round_square(q)
	var by := streets.filter(func(s: Dictionary) -> bool: return s.front)
	by.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.order < b.order)
	for s in by:
		for sgn: float in [1.0, -1.0]: _frontage(s.pts, s.w * 0.5, sgn, s.name, 0.0 if s.order < 2 else 0.25)
	_tidy()
	_by_the_doors()
	_yards()
	_groves()
	_in_order()
	_overhead()
	for m: Array in spec.meet: meets.append([at(m[0], m[1]), float(m[2]), m[3]])


## Stage 2.34: a plan has its great buildings on ground of their own, and its gates in the wall, a few metres from the next street or square: the way
## from that to their doors is paved too.
func _approaches() -> void:
	var from: Array = []                                           # [where, which way it looks, how wide]
	var house: Array = []
	for b: Array in spec.buildings:
		var az := dir(b[3])
		var p := _print(b[0], at(b[1], b[2]) + az * float(meta(b[0]).size[1]) * 0.5, az)
		house.append([p[0], az, p[1]])
		var dm := meta(b[0])
		if b[5] != "": from.append([(p[0] as Vector2) + az * (p[1] as Vector2).y + (Vector2(az.y, -az.x) * float(dm.door[0]) if dm.has("sign") else Vector2.ZERO), az, 6.0 if b[5] in ["Church", "Mosque", "Basilica"] else (5.0 if b[5] in ["Council", "Guild", "Hospital", "Palace"] else 3.2)])
	for g: Array in plan.gates: from.append([(g[0] as Vector2) - (g[1] as Vector2) * 1.2, -(g[1] as Vector2), 4.6])
	for e: Array in from:
		var q: Vector2 = (e[0] as Vector2) + (e[1] as Vector2) * 0.4
		var best := Vector2.INF
		var far := 26.0
		for s in squares:
			var d := q - (s.c as Vector2)
			var near: Vector2 = (s.c as Vector2) + s.ax * clampf(d.dot(s.ax), -s.h.x + 1.0, s.h.x - 1.0) + s.az * clampf(d.dot(s.az), -s.h.y + 1.0, s.h.y - 1.0)
			if near.distance_to(q) < far and (near.distance_to(q) < 2.0 or (near - q).normalized().dot(e[1]) > 0.35): far = near.distance_to(q); best = near
		var there := 2.2                                               # so near is on it already
		for s in streets:
			if s.kind == "path" or s.get("way_in", false): continue
			for i in s.pts.size() - 1:
				var near := Geometry2D.get_closest_point_to_segment(q, s.pts[i], s.pts[i + 1])
				if near.distance_to(q) < far and (near - q).normalized().dot(e[1]) > 0.35: far = near.distance_to(q); best = near; there = float(s.w) * 0.5 + 0.9
		if best == Vector2.INF or far <= there: continue
		var clear := true
		for k in int(far) + 1:
			var c := q.lerp(best, k / maxf(far, 1.0))
			for h: Array in house:
				var d := c - (h[0] as Vector2)
				var ax := Vector2(h[1].y, -h[1].x)
				if k > 0 and absf(d.dot(ax)) < h[2].x + 0.5 and absf(d.dot(h[1])) < h[2].y + 0.5: clear = false
		if not clear: continue
		var kind: Dictionary = kit.streets.lane
		streets.append({"name": "", "kind": "lane", "w": e[2], "pts": PackedVector2Array([q, best]), "paving": kind.paving, "gutter": false, "steps": false, "order": 3, "front": false, "lamps": 0.0, "way_in": true})


## What the plans of other peoples call a house, and what it is to the game (Stage 2.52).
const GO_ROUND := ["Stupa", "Arch", "Torii", "Drum_Tower", "Bear_Cage", "Wayside", "Ball_Court", "Altar", "Wind_Temple", "Rewe"]          # (Stage 2.73: what one goes round or under, not into: tools/towns/kits/walk_kit.py)
const ROLES := {"Cathedral": "Church", "Basilica": "Church", "Arsenal": "Shipyard", "Smith": "", "Casa": "", "Mill": "", "Craft": ""}


## Stage 2.34: a plan with every building in its place: they are stood there, and what the plan leaves open -- pots by the doors, goods in the street,
## what is in the yards -- is chosen by the zone.
func _lay_finished() -> void:
	var all_: Array = spec.buildings
	var kit_roles: Dictionary = (kit.get("roles", {}) as Dictionary).merged(kit.get("roles_by", {}).get(spec.get("nation", ""), {}), true)
	if not kit_roles.is_empty():                                     # (Stage 2.64: the greatest house of prayer goes before the others; a village's one mosque is its Friday mosque)
		all_ = all_.filter(func(b: Array) -> bool: return b[5] == "Basilica") + all_.filter(func(b: Array) -> bool: return b[5] != "Basilica")
		if not all_.any(func(b: Array) -> bool: return kit_roles.get(b[5], b[5]) == "Church"):
			for i in all_.size():
				if all_[i][5] != "Mosque_Small": continue
				all_[i] = (all_[i] as Array).duplicate()
				all_[i][5] = "Mosque"
				break
	for b: Array in all_:
		var az := dir(b[3])
		var front := at(b[1], b[2]) + az * float(meta(b[0]).size[1]) * 0.5
		var p := _print(b[0], front, az)
		if _hits(p[0], Vector2(az.y, -az.x), p[1] - Vector2(0.35, 0.35)): log_.append("%s at %.1v stands in something" % [b[0], Vector2(b[1], b[2])])
		var role: String = kit_roles.get(b[5], ROLES.get(b[5], b[5]))
		if role in ["", "Store"] and meta(b[0]).has("doorless") and not meta(b[0]).has("open_front"): role = "Rack"          # (Stage 2.58: nobody's home: racks for drying fish, a net shed)
		if role == "Shipyard" and float(b[2]) > 70.0 and (spec.buildings as Array).any(func(o: Array) -> bool: return o[5] == "Shipyard" and float(o[2]) <= 70.0): role = "Timber"                       # (no ship was built that far from the water: it is where the wood is kept)
		_put_building(b[0], front, az, spec.zones[int(b[4])][0] if int(b[4]) >= 0 and int(b[4]) < (spec.zones as Array).size() else spec.zone, role, "smith" if b[5] == "Smith" or String(b[0]).ends_with("_Smithy") else ("weaver" if String(b[0]).contains("_Weavers_") else b[6]), _nearest_street(front))
	for p: Array in spec.pieces:
		var name := any(p[0])
		if name == "": log_.append("nothing for " + str(p[0])); continue
		_piece(name, at(p[1], p[2]), dir(p[3]), "", true)
	_tidy()
	_compounds()
	_by_the_doors()
	_yards()
	_groves()
	_in_order()
	_overhead()
	for m: Array in spec.meet: meets.append([at(m[0], m[1]), float(m[2]), m[3]])


# ------------------------------------------------------------------ Stage 2.37: houses that belong together stand together
## The houses of a row wall to wall, with no slit between them that is neither one thing nor the other; those at a bend set back until their corners are clear of each
## other; and whatever gap is then left at the front that nobody could walk through, closed with a piece of wall, or with a door to the yard.
const SLIT := 0.95                       # metres: narrower is no alley
var tidied := {"moved": 0, "back": 0, "closed": 0}

func _tidy() -> void:
	var n := sites.size()
	var was: Array = sites.map(func(s: Dictionary) -> Vector2: return s.c)
	# ---- the rows: whom has each to his right?
	var right := {}
	var left := {}
	for i in n:
		var a: Dictionary = sites[i]
		var best := -1
		var near := 0.8
		for j in n:
			var b: Dictionary = sites[j]
			if i == j or left.has(j) or (a.c as Vector2).distance_squared_to(b.c) > 900.0: continue
			if absf(angle_difference(a.az.angle(), b.az.angle())) > 0.03 or not _plain(a) or not _plain(b): continue
			var d: Vector2 = (b.front as Vector2) - _middle(a)
			var gap: float = (_middle(b) - _middle(a)).dot(a.ax) - a.h.x - b.h.x
			if absf(d.dot(a.az)) > 0.6 or gap < -0.4 or gap > near: continue
			near = gap
			best = j
		if best >= 0:
			right[i] = best
			left[best] = i
	for i in n:
		if left.has(i) or not right.has(i): continue
		var row: Array = [i]
		while right.has(row[-1]): row.append(right[row[-1]])
		var still := row.find_custom(func(k: int) -> bool: return _fixed(sites[k]))
		if still < 0: still = 0
		for k in range(still + 1, row.size()):
			if _fixed(sites[row[k]]): continue
			_shift(sites[row[k]], sites[i].ax * -_gap(sites[row[k - 1]], sites[row[k]]))
		for k in range(still - 1, -1, -1):
			if _fixed(sites[row[k]]): continue
			_shift(sites[row[k]], sites[i].ax * _gap(sites[row[k]], sites[row[k + 1]]))
	# ---- the bends
	var gone := PackedInt32Array()
	for round_ in 3:
		for i in n:
			for j in i:
				if i in gone or j in gone: continue
				var pair: Array = [i, j]
				if (sites[i].c as Vector2).distance_squared_to(sites[j].c) > 900.0 or not _into(sites[i], sites[j], _room(sites[i], sites[j])): continue
				var best := -1
				var by := Vector2.ZERO
				var least := INF
				for k: int in pair:
					var s: Dictionary = sites[k]
					if _fixed(s): continue
					for v: Array in [[-s.az, 1.0], [s.ax, 1.15], [-s.ax, 1.15], [(s.ax - s.az).normalized(), 1.1], [(-s.ax - s.az).normalized(), 1.1]]:
						for step in range(1, 25):
							var far := step * 0.06
							if far * float(v[1]) >= least: break
							_shift(s, v[0] * far)
							var clear := true
							for m in n:
								if m != k and not m in gone and (sites[m].c as Vector2).distance_squared_to(s.c) < 900.0 and _into(s, sites[m], _room(s, sites[m])): clear = false; break
							_shift(s, v[0] * -far)
							if clear:
								best = k
								by = v[0] * far
								least = far * float(v[1])
								break
				if best >= 0:
					_shift(sites[best], by)
					tidied.back += 1
				elif round_ == 2:                                   # (no room for both: the smaller one makes way for a garden)
					var free := pair.filter(func(k: int) -> bool: return not _fixed(sites[k]))
					if free.is_empty(): continue
					free.sort_custom(func(p: int, q: int) -> bool: return sites[p].h.x * sites[p].h.y < sites[q].h.x * sites[q].h.y)
					gone.append(free[0])
					tidied.gone = int(tidied.get("gone", 0)) + 1
	for i in gone:
		_fill_rect(was[i], sites[i].ax, sites[i].az, sites[i].h, 0)
		_fill_rect((sites[i].front as Vector2) + sites[i].door + sites[i].az * 1.0, sites[i].ax, sites[i].az, Vector2(0.75, 0.9), 0)
		_stands[sites[i].stand] = [Vector2(1e6, 1e6), Vector2.RIGHT, Vector2.ZERO]
	if not gone.is_empty():
		var keep: Array = range(n).filter(func(i: int) -> bool: return not i in gone)
		was = keep.map(func(i: int) -> Vector2: return was[i])
		sites = keep.map(func(i: int) -> Dictionary: return sites[i])
		n = sites.size()
	for i in n:
		if (sites[i].c as Vector2).distance_to(was[i]) > 0.02: tidied.moved += 1
	# ---- what is taken now
	for i in n:
		if (sites[i].c as Vector2) == was[i]: continue
		_fill_rect(was[i], sites[i].ax, sites[i].az, sites[i].h, 0)
	for s in sites:
		_fill_rect(s.c, s.ax, s.az, s.h, 1)
		_fill_rect((s.front as Vector2) + s.door + s.az * 1.0, s.ax, s.az, Vector2(0.75, 0.9), 5)
		_stands[s.stand] = [s.c, s.ax, s.h]
	# ---- the slits
	for i in n:
		for e: float in [-1.0, 1.0]:
			var a: Dictionary = sites[i]
			var p: Vector2 = a.c + a.az * a.h.y + a.ax * a.h.x * e
			var best := Vector2.INF
			var turn := Vector2.ZERO
			for j in n:
				var b: Dictionary = sites[j]
				if i == j or (a.c as Vector2).distance_squared_to(b.c) > 900.0 or (a.az as Vector2).dot(b.az) < 0.35: continue
				var q: Vector2 = b.c + b.az * b.h.y - b.ax * b.h.x * e
				# (straight across to the other's side wall, if his front stands further out)
				var v := p - q
				if v.dot(b.az) < 0.0: q = Geometry2D.get_closest_point_to_segment(p, q, q - b.az * 3.0)
				if p.distance_to(q) < minf(SLIT, p.distance_to(best)) and (q - p).dot(a.ax) * e > 0.0: best = q; turn = (a.az + b.az).normalized()
			if best == Vector2.INF or p.distance_to(best) < 0.07: continue
			var mid := (p + best) * 0.5
			var across := (best - p) * e
			var face := Vector2(-across.y, across.x).normalized()
			if face.dot(turn) < 0.0: face = -face
			mid -= face * 0.22
			if pieces.any(func(o: Array) -> bool: return String(o[0]).begins_with("infill") and (o[1] as Vector2).distance_to(mid) < 0.6): continue
			if not kit.parts.pieces.has("infill"): continue
			pieces.append(["infill_gate" if p.distance_to(best) > 0.72 else "infill", mid, face, p.distance_to(best) + 0.16])
			_stands.append([mid, Vector2(face.y, -face.x), Vector2(p.distance_to(best) * 0.5, 0.15)])
			tidied.closed += 1


func _fixed(s: Dictionary) -> bool:
	return s.get("fixed", false) or finished() and s.role != ""


## The middle of its front, of the whole of it (a church has its tower beside it).
func _middle(s: Dictionary) -> Vector2:
	return (s.c as Vector2) + s.az * s.h.y


func _gap(a: Dictionary, b: Dictionary) -> float:
	return (_middle(b) - _middle(a)).dot(a.ax) - a.h.x - b.h.x


func _shift(s: Dictionary, v: Vector2) -> void:
	for k: String in ["c", "front", "at"]: s[k] += v


## How near two may be: wall to wall in a row, a hand's breadth at a bend.
static func _room(a: Dictionary, b: Dictionary) -> float:
	if absf(angle_difference(a.az.angle(), b.az.angle())) > 0.03: return 0.05
	return -0.04 if _plain(a) and _plain(b) else 0.24


## With bare walls at its sides, made to stand in a row. (The halls and workshops have buttresses and windows there.)
static func _plain(s: Dictionary) -> bool:
	if TownPlan.meta().buildings[s.type].get("party", false): return true          # (Stage 2.52: a culture's own)
	return String(s.type).begins_with("Row_") or String(s.type).begins_with("Shop_")


## Does one stand in the other, or nearer than this?
func _into(a: Dictionary, b: Dictionary, room: float) -> bool:
	var d: Vector2 = (b.c as Vector2) - a.c
	for u: Vector2 in [a.ax, a.az, b.ax, b.az]:
		var r: float = absf(u.dot(a.ax)) * a.h.x + absf(u.dot(a.az)) * a.h.y + absf(u.dot(b.ax)) * b.h.x + absf(u.dot(b.az)) * b.h.y
		if absf(d.dot(u)) > r + room: return false
	return true


## What stands by the doors, in the street and in the yards of each zone of a finished town: by what it is for.
const ABOUT := {
	"residential": {"door": [["pots", 5], ["bench", 2], ["goods", 1]], "street": [["", 1]], "yard": [["garden", 4], ["tree", 3], ["animal", 3], ["yard", 3], ["firewood", 1]]},
	"commercial": {"door": [["goods", 2], ["pots", 2]], "street": [["goods", 3], ["cart", 2], ["bench", 1]], "yard": [["goods", 3], ["tree", 2], ["yard", 1]]},
	"industrial": {"door": [["goods", 2], ["firewood", 1]], "street": [["goods", 2], ["cart", 2]], "yard": [["timber", 2], ["planks", 2], ["goods", 2], ["firewood", 2], ["pitch_pot", 1]]},
	"fishery": {"door": [["fish_baskets", 3], ["pots", 1]], "street": [["fish_baskets", 2], ["goods", 1]], "yard": [["net_rack", 3], ["fish_rack", 3], ["boat", 2], ["garden", 1]]},
	"civic": {"door": [["pots", 1]], "street": [["bench", 2]], "yard": [["tree", 3], ["bench", 1], ["garden", 1]]}}


## One of what a zone has at its doors, in its streets or yards ("" for nothing).
func _about(zone: String, where: String) -> String:
	if not finished(): return _pick(kit.zones[zone][where])
	var use := _pick(ABOUT.get(zone, ABOUT.residential)[where])
	return any(use) if use != "" else ""


static func _dense(p: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in p: o.append(v)
	return o


# ------------------------------------------------------------------ what is taken
func _grid() -> void:
	var r := Rect2(shore, Vector2.ZERO)
	for q in plan.outline: r = r.expand(q)
	r = r.grow(12.0)
	_x0 = r.position.x
	_z0 = r.position.y
	_nx = int(r.size.x / CELL) + 1
	_nz = int(r.size.y / CELL) + 1
	_occ.resize(_nx * _nz)
	for j in _nz:
		for i in _nx:
			if (i % 4 == 0 and j % 4 == 0):                             # (the edge of town is a smooth line: every two metres will do)
				var q := Vector2(_x0 + i * CELL + 0.75, _z0 + j * CELL + 0.75)
				var out_ := 0 if plan.inside_outline(q) and World.height_at(q.x + plan.origin.x, q.y + plan.origin.y) > 0.55 else 3
				for b in mini(4, _nz - j):
					for a in mini(4, _nx - i): _occ[(j + b) * _nx + i + a] = out_
	if plan.canals:                                                     # (Stage 2.52: the canals, the flags along them and the feet of their bridges)
		for j in _nz:
			for i in _nx:
				if _occ[j * _nx + i] == 0 and plan.canals.edge(Vector2(_x0 + (i + 0.5) * CELL, _z0 + (j + 0.5) * CELL)) < TownCanals.KERB + 0.3: _occ[j * _nx + i] = 3
		for b: Dictionary in plan.canals.bridges: _fill_line(PackedVector2Array([b.a - b.dir * 2.5, b.b + b.dir * 2.5]), float(b.hw) + 0.3, 2)
	for i in plan.quay.size() - 1:                                      # the quay and what is before it
		var a: Vector2 = plan.quay[i][0]
		var b: Vector2 = plan.quay[i + 1][0]
		var n: Vector2 = plan.quay[i][1]
		_fill_rect((a + b) * 0.5 - n * (plan.quay_w * 0.5 - 8.0), (b - a).normalized(), n, Vector2(a.distance_to(b) * 0.5 + 0.3, plan.quay_w * 0.5 + 9.0), 3)
	for b in plan.buildings:
		_fill_rect(b.c, b.ax, b.az, b.he + Vector2(0.8, 0.8), 1)
		_stands.append([b.c, b.ax, b.he + Vector2(1.6, 1.6)])
		_fill_rect(b.c + b.az * (b.he.y + 1.6), b.ax, b.az, Vector2(1.2, 1.2), 5)


func _fill_rect(c: Vector2, ax: Vector2, az: Vector2, h: Vector2, v: int) -> void:
	var r := h.length()
	for j in range(maxi(0, int((c.y - r - _z0) / CELL)), mini(_nz, int((c.y + r - _z0) / CELL) + 2)):
		for i in range(maxi(0, int((c.x - r - _x0) / CELL)), mini(_nx, int((c.x + r - _x0) / CELL) + 2)):
			var d := Vector2(_x0 + i * CELL, _z0 + j * CELL) - c
			if absf(d.dot(ax)) <= h.x and absf(d.dot(az)) <= h.y and (_occ[j * _nx + i] != 3 or v == 3): _occ[j * _nx + i] = v


func _fill_line(pts: PackedVector2Array, hw: float, v: int) -> void:
	for n in pts.size() - 1:
		var a := pts[n]
		var ab := pts[n + 1] - a
		var r := Rect2(a, Vector2.ZERO).expand(pts[n + 1]).grow(hw)
		for j in range(maxi(0, int((r.position.y - _z0) / CELL)), mini(_nz, int((r.end.y - _z0) / CELL) + 2)):
			for i in range(maxi(0, int((r.position.x - _x0) / CELL)), mini(_nx, int((r.end.x - _x0) / CELL) + 2)):
				var q := Vector2(_x0 + i * CELL, _z0 + j * CELL)
				if q.distance_to(a + ab * clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)) <= hw and _occ[j * _nx + i] != 3: _occ[j * _nx + i] = v


func occ(q: Vector2) -> int:
	var i := int(round((q.x - _x0) / CELL))
	var j := int(round((q.y - _z0) / CELL))
	return _occ[j * _nx + i] if i >= 0 and j >= 0 and i < _nx and j < _nz else 3


## Is this rectangle of ground free? `over`: what it may stand on besides nothing.
func _free(c: Vector2, ax: Vector2, az: Vector2, h: Vector2, over := 0) -> bool:
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(0, 0)]:
		var v := occ(c + ax * h.x * s.x + az * h.y * s.y)
		if v != 0 and v != over: return false
	var nx := maxi(1, ceili(h.x * 2.0 / CELL))
	var nz := maxi(1, ceili(h.y * 2.0 / CELL))
	for j in nz + 1:
		for i in nx + 1:
			var v := occ(c + ax * (-h.x + 2.0 * h.x * i / nx) + az * (-h.y + 2.0 * h.y * j / nz))
			if v != 0 and v != over: return false
	return true


## Does a house here stand in another? (The half metres of the grid are too coarse for corners.)
func _hits(c: Vector2, ax: Vector2, h: Vector2) -> bool:
	for o: Array in _stands:
		var d: Vector2 = (o[0] as Vector2) - c
		if d.length_squared() > 1600.0: continue
		var bx: Vector2 = o[1]
		var bh: Vector2 = o[2]
		var apart := false
		for u: Vector2 in [ax, ax.orthogonal(), bx, bx.orthogonal()]:
			var r := absf(u.dot(ax)) * h.x + absf(u.dot(ax.orthogonal())) * h.y + absf(u.dot(bx)) * bh.x + absf(u.dot(bx.orthogonal())) * bh.y
			if absf(d.dot(u)) > r - 0.05: apart = true; break
		if not apart: return true
	return false


## Nothing before the door?
func _door_free(front: Vector2, az: Vector2) -> bool:
	for k: float in [0.4, 0.9, 1.4, 1.9]:
		for e: float in [-1.0, 0.0, 1.0]:
			if occ(front + az * k + az.orthogonal() * e) in [1, 4]: return false
	return true


# ------------------------------------------------------------------ buildings
func meta(type: String) -> Dictionary:
	return plan.meta().buildings[type]


## The footprint of a building of this type with the middle of its front at `front`: [centre, half size, how far its door is off that centre].
func _print(type: String, front: Vector2, az: Vector2) -> Array:
	var m := meta(type)
	var ax := Vector2(az.y, -az.x)
	var w: float = m.size[0]
	var d: float = m.size[1]
	var x0 := -w * 0.5
	var x1 := w * 0.5
	var back := d
	if m.has("solid"):                                                  # (its bell tower beside it, its apse behind)
		x1 = maxf(x1, float(m.solid[0][2]))
		back = d * 0.5 + float(m.inner[3]) + 0.5
	return [front - az * back * 0.5 + ax * (x0 + x1) * 0.5, Vector2((x1 - x0) * 0.5, back * 0.5)]


func _put_building(type: String, front: Vector2, az: Vector2, zone: String, role := "", trade := "", street := "") -> void:
	var p := _print(type, front, az)
	var ax := Vector2(az.y, -az.x)
	_fill_rect(p[0], ax, az, p[1], 1)
	_stands.append([p[0], ax, p[1]])
	var door := ax * float(meta(type).door[0]) if meta(type).has("sign") else Vector2.ZERO
	_fill_rect(front + door + az * 1.0, ax, az, Vector2(0.75, 0.9), 5)
	sites.append({"door": door, "type": type, "role": role, "zone": zone, "trade": trade, "front": front, "at": front - az * float(meta(type).size[1]) * 0.5, "ax": ax, "az": az, "street": street, "c": p[0], "h": p[1], "stand": _stands.size() - 1})


func _site(s: Array) -> void:
	var az := dir(s[4])
	var front := at(s[2], s[3]) + az * float(meta(s[0]).size[1]) * 0.5
	var p := _print(s[0], front, az)
	if not _free(p[0], Vector2(az.y, -az.x), az, p[1] - Vector2(0.3, 0.3), 2): log_.append("%s (%s): something is in the way" % [s[1], s[0]])
	_put_building(s[0], front, az, zone_at(front - az), s[1], "", _nearest_street(front))
	_fill_rect(front + az * 0.9, Vector2(az.y, -az.x), az, Vector2(1.6, 0.8), 5)              # (its doorstep is kept clear)


func zone_at(q: Vector2) -> String:
	var v := tu(q)
	for z: Array in spec.zones:
		var poly := PackedVector2Array()
		for p: Array in z[1]: poly.append(Vector2(p[0], p[1]))
		if Geometry2D.is_point_in_polygon(v, poly): return z[0]
	return spec.zone


func _nearest_street(q: Vector2) -> String:
	var best := ""
	var bd := INF
	for s in streets:
		for i in s.pts.size() - 1:
			var d: float = q.distance_to(Geometry2D.get_closest_point_to_segment(q, s.pts[i], s.pts[i + 1])) - s.w * 0.5
			if d < bd: bd = d; best = s.name
	for s in squares:
		var v: Vector2 = q - s.c
		var d := Vector2(maxf(0.0, absf(v.dot(s.ax)) - s.h.x), maxf(0.0, absf(v.dot(s.az)) - s.h.y)).length()
		if d < bd: bd = d; best = s.name
	return best


func _choose(z: Dictionary, last: String) -> String:
	var sum := 0
	for k: String in z.buildings: if k != last: sum += int(z.buildings[k])
	var r := rng.randi() % maxi(1, sum)
	for k: String in z.buildings:
		if k == last: continue
		r -= int(z.buildings[k])
		if r < 0: return k
	return last


func _round_square(q: Dictionary) -> void:
	var h: Vector2 = q.h
	var c: Vector2 = q.c
	var P := PackedVector2Array([c - q.ax * h.x - q.az * h.y, c + q.ax * h.x - q.az * h.y, c + q.ax * h.x + q.az * h.y, c - q.ax * h.x + q.az * h.y])
	for i in 4:
		var a := P[i]
		var b := P[(i + 1) % 4]
		var mid := (a + b) * 0.5
		var n := (b - a).orthogonal().normalized()
		_frontage(PackedVector2Array([a, b]), 0.0, 1.0 if n.dot(mid - c) > 0.0 else -1.0, q.name, 0.0)


## Fill one side of a street (or of a square) with houses, wall against wall, an alley left between one row and the next.
func _frontage(pts: PackedVector2Array, hw: float, sgn: float, name: String, set_back: float) -> void:
	var left := 0                                                        # houses still to come in this row
	var last := ""
	for n in pts.size() - 1:
		var a := pts[n]
		var b := pts[n + 1]
		var L := a.distance_to(b)
		var d := (b - a) / L
		var az := -(d.orthogonal() * sgn)                                 # (they face the street)
		var s := 0.0
		while s < L - 3.0:
			var zone := zone_at(a + d * (s + 3.0) - az * (hw + 3.0))
			var z: Dictionary = kit.zones[zone]
			if left <= 0: left = rng.randi_range(int(z.run[0]), int(z.run[1]))
			var type := _choose(z, last)
			var put := false
			for tries in 3:
				var w: float = meta(type).size[0]
				if s + w > L + 0.6: type = _narrowest(z); w = meta(type).size[0]
				if s + w > L + 0.6: break
				var front := a + d * (s + w * 0.5) - az * (hw + set_back)
				var p := _print(type, front, az)
				if _free(p[0], Vector2(az.y, -az.x), az, p[1] - Vector2(0.13, 0.13)) and not _hits(p[0], Vector2(az.y, -az.x), p[1]) and _door_free(front, az):
					var tr: Array = z.trades.get(type, [""])
					_put_building(type, front, az, zone, "", tr[rng.randi() % tr.size()], name)
					last = type
					s += w
					left -= 1
					put = true
					if left <= 0: s += 2.2
					break
				type = _narrowest(z) if tries == 1 else _choose(z, type)
			if not put:
				s += CELL
				if left < int(z.run[0]): left = 0


func _narrowest(z: Dictionary) -> String:
	var best := ""
	for k: String in z.buildings: if best == "" or float(meta(k).size[0]) < float(meta(best).size[0]): best = k
	return best


# ------------------------------------------------------------------ what stands about
func _half(name: String) -> Array:
	var p: Dictionary = part(name)
	var x0: float = p.min[0]
	var y0: float = p.min[1]
	return [Vector2(float(p.size[0]), float(p.size[1])) * 0.5, Vector2(x0 + float(p.size[0]) * 0.5, -(y0 + float(p.size[1]) * 0.5))]


## Put a piece somewhere if there is room. by_hand: where the plan says, on a square too.
func _piece(name: String, q: Vector2, az: Vector2, with := "", by_hand := false, over := 0) -> bool:
	if not TownThings.is_thing(name) and not kit.parts.pieces.has(name): log_.append("no piece " + name); return false
	var hc := _half(name)
	var ax := Vector2(az.y, -az.x)
	var c: Vector2 = q + ax * hc[1].x + az * hc[1].y
	var ok := _free(c, ax, az, hc[0] - Vector2.ONE * (0.25 if by_hand else 0.05), 2 if by_hand else over)
	if ok and not by_hand and _hits(c, ax, hc[0] + Vector2.ONE * (0.2 if leans(name) else -0.04)): ok = false
	if not ok and by_hand and finished():                             # (Stage 2.49: the plan doesn't know which tree or garden it will be, so it may need to stand a little to one side)
		for k in 40:
			var v := Vector2.from_angle(k * TAU / 8.0 + (k / 8) * 0.4) * (0.6 + 0.6 * (k / 8))
			if _free(c + v, ax, az, hc[0] - Vector2.ONE * 0.05, 0) and not _hits(c + v, ax, hc[0] - Vector2.ONE * 0.04):
				q += v
				c += v
				ok = true
				break
	if not ok:
		if by_hand: log_.append("%s at %.1v: something is in the way" % [name, tu(q)])
		return false
	_fill_rect(c, ax, az, hc[0] + Vector2.ONE * (-0.1 if by_hand else 0.12), 4)
	_own[pieces.size()] = _stands.size()
	_stands.append([c, ax, hc[0] + Vector2.ONE * (0.25 if leans(name) else -0.05)])
	pieces.append([name, q, az])
	if with != "": pieces.append([with, q, az])
	return true


func _pick(list: Array) -> String:
	var sum := 0.0
	for e: Array in list: sum += float(e[1])
	var r := rng.randf() * sum
	for e: Array in list:
		r -= float(e[1])
		if r <= 0.0: return e[0]
	return ""


## Pots, barrels and benches by the doors; carts and goods at the edge of the wider streets.
func _by_the_doors() -> void:
	for b in sites:
		var hw: float = b.h.x
		if b.role == "" and rng.randf() < 0.45 and float(meta(b.type).size[0]) > 6.5 and not String(b.type).begins_with("Shop"):
			var name := _about(b.zone, "door")
			if name != "":
				var h: Vector2 = _half(name)[0]
				var x := (1.45 + h.x) * (1.0 if rng.randf() < 0.5 else -1.0)
				if absf(x) + h.x < hw: _piece(name, b.front + b.az * (h.y + 0.16) + b.ax * x, b.az if name != "bench_wood" else b.az, "", false, 2)
	for s in streets:
		if s.w < 4.6: continue
		var run := 6.0
		for n in s.pts.size() - 1:
			var a: Vector2 = s.pts[n]
			var d: Vector2 = (s.pts[n + 1] - a).normalized()
			var L: float = a.distance_to(s.pts[n + 1])
			while run < L - 3.0:
				var sgn := 1.0 if rng.randf() < 0.5 else -1.0
				var nrm := d.orthogonal() * sgn
				var zone := zone_at(a + d * run + nrm * (s.w * 0.5 + 2.0))
				var name := _about(zone, "street")
				if name != "":
					var h: Vector2 = _half(name)[0]
					var turn := d if h.y > h.x else -nrm                          # (long things lie along the street)
					var deep := minf(h.x, h.y)
					var q: Vector2 = a + d * run + nrm * (s.w * 0.5 - deep - 0.35)
					var clear := true
					for b in sites: if minf((b.front as Vector2).distance_to(q), ((b.front as Vector2) + (b.door as Vector2)).distance_to(q)) < 2.3 + maxf(h.x, h.y): clear = false; break
					if clear and s.w * 0.5 - 2.0 * deep > 0.9: _piece(name, q, turn, "", false, 2)
				run += rng.randf_range(9.0, 17.0)
			run -= L


## The yards behind the houses.
## Stage 2.67: the fence of woven mats round a family's huts, open toward the middle of the village; and nowhere across a way or against a wall.
func _compounds() -> void:
	var names: Array = things.all("fence") if things != null and spec.has("fences") else []
	if names.is_empty(): return
	var wide: float = _half(names[0])[0].x * 2.0
	for f: Array in spec.fences:
		var line: Array = (f[1] as Array).map(func(q: Array) -> Vector2: return at(q[0], q[1]))
		var gone := wide * 0.5
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var l := a.distance_to(line[i + 1])
			while gone <= l:
				var d: Vector2 = ((line[i + 1] as Vector2) - a) / l
				_piece(names[0], a + d * gone, Vector2(-d.y, d.x))
				gone += wide
			gone -= l


func _yards() -> void:
	for b in sites:
		if b.role in ["Church", "Palace"]: continue
		for t in 5:
			var name := _about(b.zone, "yard")
			if name == "": continue
			var h: Vector2 = _half(name)[0]
			var q: Vector2 = b.front - b.az * (b.h.y * 2.0 + h.y + rng.randf_range(0.5, 5.5)) + b.ax * rng.randf_range(-b.h.x, b.h.x)
			if _piece(name, q, b.az * (1.0 if rng.randf() < 0.5 else -1.0)): break
	# whatever open ground is left inside the walls: orchards and gardens where people live, stacks and stores where they work
	for j in range(4, _nz - 4, 11):
		for i in range(4, _nx - 4, 11):
			if rng.randf() < 0.42: continue
			var q := Vector2(_x0 + i * CELL, _z0 + j * CELL) + Vector2(rng.randf_range(-1.8, 1.8), rng.randf_range(-1.8, 1.8))
			if occ(q) != 0: continue
			var name := _about(zone_at(q), "yard")
			if name != "": _piece(name, q, (side if rng.randf() < 0.5 else -out) * (1.0 if rng.randf() < 0.5 else -1.0))


## Stage 2.36: larger trees, wherever there is still room for the whole of one: pines toward the water and the open country, cork oaks and carobs with their shade where
## people live, an almond or an olive in what is left over; for a culture that has any ("grove" among its things). Their own dice, so that nothing else is moved by them.
func _groves() -> void:
	var culture: String = spec.get("culture", "") if finished() else String(spec.kit)
	if not TownThings.has(culture): return
	var t := TownThings.of(culture)
	var big: Array = t.all("grove")
	if big.is_empty(): return
	var own := RandomNumberGenerator.new()
	own.seed = hash(pid + " trees")
	var small: Array = t.all("tree")
	var put: Array = []                                           # [where, how wide]
	for round_ in 2:                                              # (the large ones first)
		for j in range(3, _nz - 3, 4 if round_ == 0 else 5):
			for i in range(3, _nx - 3, 4 if round_ == 0 else 5):
				var q := Vector2(_x0 + i * CELL, _z0 + j * CELL) + Vector2(own.randf_range(-1.2, 1.2), own.randf_range(-1.2, 1.2))
				var chance := own.randf()
				var which := own.randi()
				if occ(q) != 0 or chance > 0.5: continue
				var u := tu(q).y
				var name: String = big[which % big.size()] if round_ == 0 else small[which % small.size()]
				if round_ == 0 and name.ends_with("cork_oak") and u < 45.0: name = big[0]
				if zone_at(q) in ["industrial", "fishery"] and chance > 0.15: continue
				var wide: float = float(part(name).size[0]) * 0.5
				if put.any(func(e: Array) -> bool: return (e[0] as Vector2).distance_to(q) < (float(e[1]) + wide) * (1.25 if round_ == 0 else 1.1) + 1.5): continue
				if _piece(name, q, Vector2.from_angle(own.randf() * TAU)): put.append([q, wide])


# ------------------------------------------------------------------ Stage 2.59: the streets kept clear
## Everything that stands about was put where there was room, by whoever put it there: and so a tree could come up through the paving, and a cart stand across a street, or at a crossing,
## any way round. Now all of it is gone over once more: what is on a street or by one stands at its edge, lengthways along it (a bench with its back to the houses), nothing stands where
## streets meet, and a tree by a street, or on the paving of a square, stands in a bed of its own. On open ground a tree grows out of the grass as before.
const BY := 1.9                          # metres from its edge within which a thing is said to be along a street
const CROSSING := 2.6                    # clear of where streets meet, besides half the breadth of the other
const STAYS := ["infill", "infill_gate", "laundry", "street_arch", "door_awning", "tree_bed", "ship_on_stocks", "pergola"]
var ordered := {"turned": 0, "moved": 0, "gone": 0, "beds": 0}          # (tests)
var _own := {}                           # which of _stands is a piece's
var _ways: Array = []                    # Stage 2.65: the streets, and the way along behind the quay, which is built as one but had not counted: trees stood in the middle of it
var _near := {}                          # squares of 8 m -> the pieces of street in them: [street, a, b]
var _meet: Array = []                    # where streets meet: [place, how far to keep off]


func _by_street() -> void:
	_near.clear()
	_meet.clear()
	_ways = streets.duplicate()
	if plan.quay.size() > 1:
		var back := PackedVector2Array()
		for e: Array in plan.quay: back.append((e[0] as Vector2) - (e[1] as Vector2) * (plan.quay_w + 1.7))
		_ways.append({"pts": back, "w": 6.0, "paving": "cobble", "quay": true})
	for i in _ways.size():
		var s: Dictionary = _ways[i]
		for n in s.pts.size() - 1:
			var a: Vector2 = s.pts[n]
			var b: Vector2 = s.pts[n + 1]
			var r := Rect2(a, Vector2.ZERO).expand(b).grow(s.w * 0.5 + BY + 3.0)
			for y in range(floori(r.position.y / 8.0), floori(r.end.y / 8.0) + 1):
				for x in range(floori(r.position.x / 8.0), floori(r.end.x / 8.0) + 1): _near.get_or_add(Vector2i(x, y), []).append([i, a, b])
	for i in streets.size():
		for e: Vector2 in [streets[i].pts[0], streets[i].pts[-1]]:
			for q: Array in _near.get(Vector2i(floori(e.x / 8.0), floori(e.y / 8.0)), []):
				if q[0] == i: continue
				var at_: Vector2 = Geometry2D.get_closest_point_to_segment(e, q[1], q[2])
				var w: float = _ways[q[0]].w
				if at_.distance_to(e) < w * 0.5 + 1.2:
					_meet.append([at_, maxf(w, streets[i].w) * 0.5 + CROSSING])
					break


## The street nearest to a place: [how far outside its edge (less than 0: on it), along it, away from its middle, the street, the place on its middle line]; [] if there is none near.
func street_by(q: Vector2) -> Array:
	var best := []
	for e: Array in _near.get(Vector2i(floori(q.x / 8.0), floori(q.y / 8.0)), []):
		var m := Geometry2D.get_closest_point_to_segment(q, e[1], e[2])
		var d: float = m.distance_to(q) - float(_ways[e[0]].w) * 0.5
		if best.is_empty() or d < best[0]:
			var along: Vector2 = (e[2] - e[1]).normalized()
			var off := along.orthogonal() * (1.0 if (q - m).dot(along.orthogonal()) >= 0.0 else -1.0)
			best = [d, along, off, _ways[e[0]], m]
	return best


func on_paving(q: Vector2) -> bool:
	for s in squares:
		if s.opt.get("soft", false) or s.paving in ["earth", "garden"]: continue
		var d: Vector2 = q - s.c
		if absf(d.dot(s.ax)) < s.h.x + 0.3 and absf(d.dot(s.az)) < s.h.y + 0.3: return true
	return false


func is_tree(name: String) -> bool:
	if TownThings.is_thing(name): return "tree" in TownThings.info(name)["for"] or "grove" in TownThings.info(name)["for"]
	return name.contains("tree") and name != "tree_bed"


## A tree that comes with a bed or a tub.
func _bedded(name: String) -> bool:
	for b: Array in part(name).boxes: if float(b[4]) < 0.6 and float(b[2]) - float(b[0]) > 1.0: return true
	return false


## Room for it there, whatever it stood in before.
func _room_at(c: Vector2, ax: Vector2, h: Vector2, me: int) -> bool:
	var az := ax.orthogonal()
	for x: float in [-1.0, 0.0, 1.0]:
		for y: float in [-1.0, 0.0, 1.0]:
			if occ(c + ax * h.x * x + az * h.y * y) in [1, 3, 5]: return false
	for i in _stands.size():
		if i == me: continue
		var o: Array = _stands[i]
		var d: Vector2 = (o[0] as Vector2) - c
		if d.length_squared() > 900.0: continue
		var bx: Vector2 = o[1]
		var bh: Vector2 = o[2]
		var apart := false
		for u: Vector2 in [ax, az, bx, bx.orthogonal()]:
			if absf(d.dot(u)) > absf(u.dot(ax)) * h.x + absf(u.dot(az)) * h.y + absf(u.dot(bx)) * bh.x + absf(u.dot(bx.orthogonal())) * bh.y - 0.05: apart = true; break
		if not apart: return false
	return true


func _in_order() -> void:
	_by_street()
	var beds: Array = []
	var gone := {}
	var bed: bool = kit.parts.pieces.has("tree_bed")
	for i in pieces.size():                                     # (Stage 2.65: beds that a plan puts in a street: to its edge, and the tree with it)
		if pieces[i][0] != "tree_bed": continue
		var was: Vector2 = pieces[i][1]
		var s := street_by(was)
		if s.is_empty() or float(s[0]) > 0.9: continue
		var with_: Array = pieces.filter(func(o: Array) -> bool: return is_tree(o[0]) and (o[1] as Vector2).distance_to(was) < 0.3)
		var to := Vector2.INF
		for side_: float in ([-1.0] if (s[3] as Dictionary).has("quay") else [1.0, -1.0]):
			var off: Vector2 = s[2] if not (s[3] as Dictionary).has("quay") else out * -1.0
			if side_ < 0.0 and not (s[3] as Dictionary).has("quay"): off = -off
			for k: float in [0.0, 1.5, -1.5, 3.0, -3.0, 5.0, -5.0, 7.0, -7.0]:
				var at_: Vector2 = (s[4] as Vector2) + off * (float((s[3] as Dictionary).w) * 0.5 + 1.05) + (s[1] as Vector2) * k
				var e := street_by(at_)
				if e.is_empty() or float(e[0]) < 0.95 or not _room_at(at_, s[1], Vector2(0.92, 0.92), _own.get(i, -1)): continue
				to = at_
				break
			if to != Vector2.INF: break
		if to == Vector2.INF:
			gone[i] = true
			for o: Array in with_: gone[pieces.find(o)] = true
			continue
		pieces[i][1] = to
		pieces[i][2] = s[1]
		if _own.has(i): _stands[_own[i]] = [to, s[1], Vector2(0.95, 0.95)]
		for o: Array in with_: o[1] = to
		ordered.moved += 1
	for i in pieces.size():
		var p: Array = pieces[i]
		var name: String = p[0]
		if name in STAYS or is_stall(name): continue
		var hc := _half(name)
		var az: Vector2 = p[2]
		var ax := Vector2(az.y, -az.x)
		var me: int = _own.get(i, -1)
		if is_tree(name):
			if gone.has(i) or pieces.any(func(o: Array) -> bool: return o[0] == "tree_bed" and (o[1] as Vector2).distance_to(p[1]) < 0.3): continue
			var q: Vector2 = p[1]
			var s := street_by(q)
			var paved := on_paving(q)
			if s.is_empty() and not paved or not paved and float(s[0]) > BY + 0.75: continue          # (streets of steps are made a good metre wider when the town is built)
			var tub := _bedded(name)
			var put := Vector2.INF
			var turn: Vector2 = s[1] if not s.is_empty() else side
			var tries: Array = [q]
			if not s.is_empty() and float(s[0]) < 1.05:
				tries.clear()                                               # out of the street, or failing that along it a little way
				for k: float in [0.0, 1.5, -1.5, 3.0, -3.0, 4.5, -4.5]:
					var e := street_by((s[4] as Vector2) + (s[2] as Vector2) * (float((s[3] as Dictionary).w) * 0.5 + 1.05) + (s[1] as Vector2) * k)
					if not e.is_empty() and float(e[0]) > 0.95: tries.append((e[4] as Vector2) + (e[2] as Vector2) * (float((e[3] as Dictionary).w) * 0.5 + float(e[0])))
			for t: Vector2 in tries:
				if _meet.any(func(m: Array) -> bool: return (m[0] as Vector2).distance_to(t) < float(m[1]) + 0.4): continue
				if _room_at(t, turn, Vector2(0.92, 0.92), me):
					put = t
					break
			if put == Vector2.INF:
				if not paved and float(s[0]) > BY: continue
				gone[i] = true
				continue
			if put.distance_to(q) > 0.05: ordered.moved += 1
			p[1] = put
			if me >= 0: _stands[me] = [put, turn, Vector2(0.95, 0.95)]
			if not tub and bed: beds.append(["tree_bed", put, turn, put.distance_to(q) > 0.05])
			elif tub: p[2] = turn
			continue
		if name.contains("well") or name.contains("fountain") or name in ["pelourinho_stone", "cruzeiro", "kiln", "lavadouro", "haystack"]: continue
		var c: Vector2 = (p[1] as Vector2) + ax * hc[1].x + az * hc[1].y
		var s := street_by(c)
		if s.is_empty() or on_paving(c): continue
		var reach: float = absf((s[2] as Vector2).dot(ax)) * hc[0].x + absf((s[2] as Vector2).dot(az)) * hc[0].y          # (how far it reaches toward the street)
		if float(s[0]) - reach > 0.5: continue
		var w: float = (s[3] as Dictionary).w
		var along: Vector2 = s[1]
		var off: Vector2 = s[2]
		var skew := minf(absf(az.dot(along)), absf(az.dot(off))) > 0.2
		var far := _meet.all(func(m: Array) -> bool: return (m[0] as Vector2).distance_to(c) > float(m[1]) + maxf(hc[0].x, hc[0].y) * 0.7)
		var deep := minf(hc[0].x, hc[0].y)
		if not skew and far and (float(s[0]) + reach > -0.75 or float(s[0]) - reach >= 0.0) and reach < deep + 0.2 and w * 0.5 + float(s[0]) - reach > 0.8: continue          # (as it should be: at the edge, along it)
		# along the edge: outside it, if there is room, else just inside
		var az2: Vector2 = -off if hc[0].x >= hc[0].y else along * (1.0 if az.dot(along) >= 0.0 else -1.0)
		var ax2 := Vector2(az2.y, -az2.x)
		var done := false
		for at_: float in [w * 0.5 + deep + 0.12, w * 0.5 - deep - 0.10]:
			if at_ < w * 0.5 and (w < 4.6 or at_ - deep < 1.3): continue
			for k: float in [0.0, 1.6, -1.6, 3.2, -3.2, 5.0, -5.0, 7.0, -7.0]:
				var e := street_by((s[4] as Vector2) + along * k + off * at_)
				if e.is_empty() or absf(float(e[0]) - (at_ - w * 0.5)) > 0.25 or absf((e[1] as Vector2).dot(along)) < 0.96: continue
				var c2: Vector2 = (s[4] as Vector2) + along * k + off * at_
				if _meet.any(func(m: Array) -> bool: return (m[0] as Vector2).distance_to(c2) < float(m[1]) + maxf(hc[0].x, hc[0].y) * 0.7): continue
				if not _room_at(c2, ax2, hc[0] - Vector2.ONE * 0.04, me): continue
				p[1] = c2 - ax2 * hc[1].x - az2 * hc[1].y
				p[2] = az2
				if me >= 0: _stands[me] = [c2, ax2, hc[0] + Vector2.ONE * (0.25 if leans(name) else -0.05)]
				ordered.moved += 1
				if skew: ordered.turned += 1
				done = true
				break
			if done: break
		if not done: gone[i] = true
	ordered.gone = gone.size()
	ordered.beds = beds.size()
	for i in gone: if _own.has(i): _stands[_own[i]] = [Vector2(1e6, 1e6), Vector2.RIGHT, Vector2.ZERO]
	var keep: Array = []
	for i in pieces.size(): if not gone.has(i): keep.append(pieces[i])
	pieces = keep
	for b: Array in beds:                                       # (Stage 2.67: and none against a house or among the crates, whichever was put there last)
		var wide: float = 1.32 if b[3] else 0.92                  # (one that was moved: its crown too)
		if _bed_free(b[1], b[2], wide): pieces.append(b.slice(0, 3))
		else:
			pieces = pieces.filter(func(o: Array) -> bool: return not (is_tree(o[0]) and (o[1] as Vector2).distance_to(b[1]) < 0.3))
			ordered.gone += 1


func _bed_free(q: Vector2, ax: Vector2, wide: float) -> bool:
	var h := Vector2(wide, wide)
	var clash := func(c: Vector2, bx: Vector2, bh: Vector2) -> bool:
		var d := c - q
		return [ax, ax.orthogonal(), bx, bx.orthogonal()].all(func(u: Vector2) -> bool: return absf(d.dot(u)) < absf(u.dot(ax)) * h.x + absf(u.dot(ax.orthogonal())) * h.y + absf(u.dot(bx)) * bh.x + absf(u.dot(bx.orthogonal())) * bh.y - 0.05)
	for t: Dictionary in sites: if (t.c as Vector2).distance_to(q) < 30.0 and clash.call(t.c, t.ax, t.h): return false
	for o: Array in pieces:
		if (o[1] as Vector2).distance_to(q) > 6.0 or (o[1] as Vector2).distance_to(q) < 0.3 and is_tree(o[0]): continue
		var hc := _half(o[0])
		var az: Vector2 = o[2]
		var ox := Vector2(az.y, -az.x)
		if clash.call((o[1] as Vector2) + ox * hc[1].x + az * hc[1].y, ox, hc[0]): return false
	return true


## Washing lines across the lanes where people live: from an upper window to the one over the way.
func _overhead() -> void:
	for s in streets:
		if s.w > 4.3 or s.paving == "earth": continue
		var run := 9.0
		for n in s.pts.size() - 1:
			var a: Vector2 = s.pts[n]
			var d: Vector2 = (s.pts[n + 1] - a).normalized()
			var L: float = a.distance_to(s.pts[n + 1])
			while run < L - 4.0:
				var q := a + d * run
				run += 13.0
				var name: String = kit.zones[zone_at(q)].over
				if name == "": continue
				var nrm := d.orthogonal()
				var walls := 0
				for e: float in [1.0, -1.0]:
					for b in sites:
						if b.trade == "" and b.role == "" and (b.az as Vector2).dot(nrm * -e) > 0.97 and absf(((b.front as Vector2) - q).dot(d)) < b.h.x - 2.4 and absf(absf(((b.front as Vector2) - q).dot(nrm)) - s.w * 0.5) < 0.6 and (meta(b.type).levels as Array).size() > 1: walls += 1; break
				if walls == 2: pieces.append([name, q, d])
			run -= L
