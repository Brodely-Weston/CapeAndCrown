class_name TownRooms
extends RefCounted
## Stage 1.78: furnishes the buildings of a town on foot. Each room is filled from a list that suits its use -- a family's
## kitchen, a bedroom, a weaver's or a cooper's shop, the tavern, the guard's room in a tower -- with pieces chosen and
## placed by the building's own seed, so no two houses are alike and each is the same on every visit. Pieces keep off the
## way from the door to the stairs, off each other, and tall ones off the windows. Positions are in the building's own
## frame (x across the front, +z toward the front door, y up from its ground).
## Result: {items: [[piece, position, yaw]], beds, spots, seats: [{pos, yaw, pose}], keeper, serve, work}

const HOUSEHOLD := ["cupboard", "shelf_pots", "talha", "jars", "chest", "barrel", "sacks", "table_side", "bench_wall", "basket_bread", "basket_fruit", "basket_fish", "stool", "plant", "spinner"]
const ON_WALLS := ["crucifix", "saint", "herbs", "hams", "herbs", "crucifix", "net", "hanging", "lantern"]
const TRADE := {
	"weaver": ["loom", "shelf_cloth", "spinner", "basket_wool", "basket_wool"], "baker": ["oven", "shelf_bread", "sacks", "basket_bread", "table_side", "basket_bread"],
	"cobbler": ["cobbler", "stool", "chest", "shelf_cloth"], "smith": ["forge", "barrel", "arms", "crate"], "cooper": ["cooper", "barrels", "planks", "barrel"],
	"potter": ["shelf_pots", "jars", "talha", "shelf_pots", "jars"], "fisher": ["oars", "basket_fish", "barrels", "rope_coils", "basket_fish"],
	"chandler": ["shelf_chandler", "rope_coils", "sailcloth", "barrel", "crate"], "mercer": ["shelf_cloth", "bales", "shelf_cloth", "chest"]}
const TRADE_NAME := {"weaver": "Weaver's house", "baker": "Bakery", "cobbler": "Shoemaker's", "smith": "Smithy", "cooper": "Cooper's shop", "potter": "Potter's house",
	"fisher": "Fisherman's house", "chandler": "Ship chandler's", "mercer": "Cloth merchant's"}
const TRADE_TITLE := {"weaver": "Weaver", "baker": "Baker", "cobbler": "Shoemaker", "smith": "Blacksmith", "cooper": "Cooper", "potter": "Potter", "fisher": "Fisherman",
	"chandler": "Chandler", "mercer": "Cloth Merchant"}

var rng := RandomNumberGenerator.new()
var pieces: Dictionary
var m: Dictionary                # the building's sizes (data/walkable.json)
var out := {}
var _taken: Array = []           # rectangles on this floor, building frame (x, z)
var more_wins: Array = []       # Stage 2.76: [[wall, along] ...] by storey: in the sides that no other house stands against
var _wins: Array = []            # [wall, along] window centres
var type_ := ""                 # the building's
var last_ := ""                  # the piece last put down
var _y := 0.0
var _x0 := 0.0; var _x1 := 0.0; var _z0 := 0.0; var _z1 := 0.0


## `things_`: what the culture has of its own (Stage 2.34); `ours`: Lisbon's furniture will do as well (in the towns of Portugal and Spain).
## `ways_`: the people's kit, for how they live (Stage 2.64: `floor`: on carpets and cushions; `faith`).
static func furnish(b: Dictionary, seed_: int, things_: TownThings = null, ours := true, ways_ := {}) -> Dictionary:
	var r := TownRooms.new()
	r.rng.seed = seed_
	r.things = things_
	r.ours = ours
	r.ways = ways_
	r.pieces = TownPlan.meta().furniture
	r.m = b.meta
	r.type_ = b.type
	r.more_wins = b.get("side_wins", [])
	r.out = {"items": [], "beds": [], "spots": [], "seats": [], "serve": [], "work": [], "keeper": {}}
	match String(b.meta.type):
		_ when things_ != null and b.role in ["Church", "Chapel"] and String(b.meta.get("role", "")) in ["Mosque", "Mosque_Small"] and b.meta.type != "mosque": r._mosque()          # (Stage 2.65: a mosque with the roofs of a temple)
		_ when things_ != null and b.role in ["Church", "Chapel"] and String(b.meta.get("role", "")) in ["Temple", "Great_Temple", "Shrine"]: r._temple()
		_ when b.role == "Stepwell" or b.role in TownLayout.GO_ROUND or b.role == "" and String(b.meta.get("role", "")) == "" and b.meta.get("group", "") == "civic": pass
		"church" when b.meta.has("solid"): r._church()
		"church": r._any_church()
		"mosque": r._mosque()
		_ when b.role == "Bath": r._bath()
		_ when b.role == "Tomb": r._tomb()
		_ when b.role == "Fountain": pass
		"warehouse": r._shed(b.role)
		"tower": r._guard()
		"palace": r._palace()
		"chapel": r._chapel()
		_ when things_ != null and b.role == "Kraal": r._kraal()
		_ when things_ != null and b.role in ["Bentang", "Hearth"]: r._open_place()
		_ when things_ != null and b.role == "Granary": pass
		_ when r.ways.get("floor", false) and things_ != null and b.role == "" and float(b.meta.get("round", 9.0)) < 3.0 and (not b.meta.has("doorless") or b.meta.has("lived")): r._hut()
		_ when r.ways.get("floor", false) and things_ != null and not b.role in ["Shipyard", "Timber", "Store", "Rack", "Crane", "Salt", "Foundry"]: r._floor_house(b)
		_: r._house(b)
	for v: Dictionary in r.out.seats: if r.ways.get("floor", false) and not v.has("how") and things_ != null: v["how"] = ""
	if things_ != null and things_.culture in NEW_WORLD and b.role in ["", "Tavern", "Council"] and r.out.seats.size() < 2 and not (b.meta.has("doorless") and not b.meta.has("lived") and b.role == ""): r._on_the_ground()
	r._settle()
	return r.out


# ------------------------------------------------------------------ Stage 2.68: nothing hangs in what stands before it
const FROM := {"arms_royal": 1.15, "crucifix": 1.5, "hams": 1.76, "hanging": 0.77, "herbs": 1.77, "lantern": 1.93, "net": 0.9, "request_board": 0.84, "saint": 1.37, "tapestry": 0.88}          # how high the foot of it is

## The room a thing takes up where it is: [from, to], in the building's frame.
func _box(it: Array) -> AABB:
	var p: Dictionary = piece(it[0])
	var yaw: float = it[2]
	var at: Vector3 = it[1]
	var into := Vector3(sin(yaw), 0, cos(yaw))
	var al := Vector3(cos(yaw), 0, -sin(yaw))
	var c := at
	if p.kind in ["wall", "hang"]: c += into * float(p.d) * 0.5 + al * float((p.get("off", Vector2.ZERO) as Vector2).x)
	elif p.has("off"): c += al * (p.off as Vector2).x + into * (p.off as Vector2).y
	var h := Vector3(absf(al.x) * float(p.w) + absf(into.x) * float(p.d), 0, absf(al.z) * float(p.w) + absf(into.z) * float(p.d)) * 0.5
	var lo := (float(p.min[2]) if p.has("min") else float(FROM.get(it[0], 0.8))) if p.kind == "hang" else 0.0
	return AABB(Vector3(c.x - h.x, at.y + lo, c.z - h.z), Vector3(h.x * 2.0, maxf(0.05, float(p.h) - lo), h.z * 2.0))


## What hangs on a wall had been hung there without a look at what stands before it. Each that is in the way of something goes along its wall to where there is room, and if there is none, it isn't hung.
func _settle() -> void:
	if m.type in ["church", "mosque", "palace"]: return
	var boxes: Array = out.items.map(func(it: Array) -> AABB: return _box(it) if it[0] != "chain" else AABB())
	var gone: Array = []
	for i in out.items.size():
		var it: Array = out.items[i]
		if it[0] in ["chain", "request_board"] or piece(it[0]).kind != "hang" or String(it[0]).contains("sign_"): continue
		var lv := 0
		for k in (m.levels as Array).size(): if it[1].y > float(m.levels[k]) - 0.5: lv = k
		var into := Vector2(sin(float(it[2])), cos(float(it[2])))
		var w := (0 if into.y < -0.7 else 2 if into.y > 0.7 else 1 if into.x < 0.0 else 3)
		var fits := func(a: AABB) -> bool:
			var g := AABB(a.position + Vector3(0.02, 0.02, 0.02), a.size - Vector3(0.04, 0.04, 0.04).min(a.size * 0.9))
			for j in boxes.size(): if j != i and not j in gone and g.intersects(boxes[j]): return false
			for q: Array in _blocks: if g.intersects(AABB(Vector3(q[0], _y + float(q[4]), q[1]), Vector3(float(q[2]) - float(q[0]), float(q[5]) - float(q[4]) + 0.02, float(q[3]) - float(q[1])))): return false
			return true
		_open_again(lv)
		for r: Array in (m.get("rooms", []) if lv == 0 else []):          # (round a court: the room he is in)
			if it[1].x > float(r[0]) - 0.1 and it[1].x < float(r[2]) + 0.1 and -it[1].z > float(r[1]) - 0.1 and -it[1].z < float(r[3]) + 0.1:
				_x0 = r[0]; _x1 = r[2]; _z0 = -float(r[3]); _z1 = -float(r[1])
		if fits.call(boxes[i]): continue
		var half := float(piece(it[0]).w) * 0.5
		var was: float = it[1].x if w in [0, 2] else it[1].z
		var lo := (_x0 if w in [0, 2] else _z0) + half + 0.04
		var hi := (_x1 if w in [0, 2] else _z1) - half - 0.04
		var found := false
		for k in range(1, 60):
			var to := was + (1.0 if k % 2 else -1.0) * float((k + 1) / 2) * 0.16
			if to < lo or to > hi: continue
			if _wins.any(func(q: Array) -> bool: return int(q[0]) == w and absf(float(q[1]) - to) < half + 0.55): continue
			var by := AABB(boxes[i].position + (Vector3(to - was, 0, 0) if w in [0, 2] else Vector3(0, 0, to - was)), boxes[i].size)
			var r := Rect2(by.position.x, by.position.z, by.size.x, by.size.z)
			if _taken.any(func(t: Rect2) -> bool: return t.intersects(r)): continue          # (the stairs and the door)
			if not fits.call(by): continue
			if w in [0, 2]: it[1].x = to
			else: it[1].z = to
			boxes[i] = by
			found = true
			break
		if not found: gone.append(i)
	gone.reverse()
	for i: int in gone: out.items.remove_at(i)


## The storey's measure, its windows, and what of it is stairs or door; no draw of the seed is spent.
func _open_again(level: int) -> void:
	var kept := rng.state
	_open(level)
	rng.state = kept


# ------------------------------------------------------------------ Stage 2.34: each people's own things
var things: TownThings
var ours := true
static var _alike := {}          # culture and name -> what may stand in for it

## What each piece the lists below ask for is for, so that another people's rooms can be furnished from the same lists with what it has.
## [uses, nearest first; words its name must have (one of them), if any]
const FOR := {
	"table": [["table"]], "table_long": [["table"]], "table_side": [["table", "store"]], "bench": [["sit"], ["bench"]], "bench_wall": [["sit"]], "stool": [["sit"]], "chair": [["sit"]],
	"bed": [["bed"]], "bed_red": [["bed"]], "bed_wool": [["bed"]], "bed_double": [["bed"]], "cradle": [["bed"], ["cradle"]], "chest": [["store"]], "cupboard": [["store"]],
	"shelf_pots": [["shelf"]], "shelf_cloth": [["craft:mercer", "shelf"], ["cloth", "silk"]], "shelf_books": [["craft:clerk", "shelf"], ["book"]], "shelf_bread": [["craft:baker", "shelf"], ["bread"]], "shelf_chandler": [["craft:chandler", "shelf"], ["chandler"]],
	"hearth": [["hearth"]], "barrel": [["store", "drink"]], "barrels": [["drink", "store"]], "casks": [["drink", "store"]], "crate": [["goods", "store"]], "crates": [["goods", "store"]], "sacks": [["food", "goods"]], "jars": [["store", "water"]], "talha": [["water", "store"]],
	"basket_bread": [["food", "cook"]], "basket_fish": [["food", "cook"]], "basket_fruit": [["food", "cook"]], "basket_wool": [["craft:weaver"]], "washstand": [["water"]],
	"loom": [["craft:weaver"], ["loom"]], "spinner": [["craft:weaver"]], "cooper": [["craft:cooper"]], "cobbler": [["craft:cobbler"]], "forge": [["craft:smith"]], "oven": [["craft:baker", "hearth"], ["oven", "tannur"]],
	"counter_tavern": [["drink"], ["counter"]], "counter_scales": [["craft:mercer"], ["counter"]], "counter_charts": [["craft:mercer"], ["counter"]], "counter_goods": [["craft:mercer"], ["counter"]], "desk": [["craft:clerk", "honour"], ["desk", "scribe"]],
	"arms": [["arms"]], "gun": [["arms"], ["gun"]], "rug": [["rug"]], "mat": [["rug"]], "crucifix": [["worship"]], "saint": [["worship"]], "herbs": [["wall"]], "hams": [["wall"]], "net": [["craft:fisher"]], "oars": [["craft:fisher"]], "hanging": [["wall", "honour"]], "lantern": [["light"]],
	"candle_stand": [["light"]], "rope_coils": [["quay"]], "bales": [["goods"]], "plant": [["pots"]]}


const RAW := ["timber", "planks", "sailcloth", "sawhorse", "pitch"]          # (Stage 2.52: a stack of planks is the same anywhere)

## The piece to use where the lists say `name`: one of the culture's own that serves the same purpose, stands the same way and takes no more room; Lisbon's
## itself among them where it belongs; "" if this people has nothing of the kind.
func _own(name: String) -> String:
	if TownThings.is_thing(name): return name
	if things == null or not FOR.has(name): return name if things == null or ours or name in RAW else ""
	var key := things.culture + name
	if not _alike.has(key):
		var p: Dictionary = pieces[name]
		var words: Array = FOR[name][1] if (FOR[name] as Array).size() > 1 else []
		var l: Array = []
		for use: String in FOR[name][0]:
			for n: String in (things.by.get(use, []) as Array) + (things.also.get(use, []) as Array):
				var t: Dictionary = things.info_[n]
				if t.kind != p.kind or n in l: continue
				if float(t.w) > float(p.w) * 1.5 + 0.25 or float(t.d) > float(p.d) * 1.5 + 0.25: continue
				if not words.is_empty() and not words.any(func(w: String) -> bool: return w in n.get_slice(":", 2)): continue
				l.append(n)
			if not l.is_empty(): break
		if ours: l.append(name)
		_alike[key] = l
	var l: Array = _alike[key]
	return l[rng.randi() % l.size()] if not l.is_empty() else ""


func piece(name: String) -> Dictionary:
	return TownThings.info(name) if TownThings.is_thing(name) else pieces[name]


static var _made := {}           # data/room_blocks.json (Stage 2.68: tools/towns/build_blocks.py)
var _blocks: Array = []          # of this storey: [x0, z0, x1, z1, from, to(, 1: of the stairs)]


static func made() -> Dictionary:
	if _made.is_empty(): _made = JSON.parse_string(FileAccess.get_file_as_string("res://data/room_blocks.json"))
	return _made


func _open(level: int) -> void:
	_taken.clear()
	var all_: Array = made().get(type_, [])
	_blocks = all_[level] if level < all_.size() else []
	_y = m.levels[level]
	_x0 = m.inner[0]; _x1 = m.inner[2]
	_z0 = -float(m.inner[3]); _z1 = -float(m.inner[1])
	_wins.clear()
	if m.has("wins"):                      # (Stage 2.52: as they are in the model)
		for q: Array in (m.wins[level] if level < (m.wins as Array).size() else []): _wins.append(q)
		if level < more_wins.size(): _wins.append_array(more_wins[level])
	elif m.type == "house":
		var w: float = m.size[0]
		var d: float = m.size[1]
		for q in maxi(1, int(w / 3.3)):
			var o := -w / 2.0 + w * (q + 0.5) / maxi(1, int(w / 3.3))
			_wins.append([0, o]); _wins.append([2, o])
		for q in (0 if m.get("party", false) else maxi(1, int(d / 3.3))):          # (none in a wall shared with the next house)
			var o := -d / 2.0 + d * (q + 0.5) / maxi(1, int(d / 3.3))
			_wins.append([1, -o]); _wins.append([3, -o])
	if level == 0:
		var dw: float = m.door[1]
		if m.has("way"): _take(float(m.way) - 0.75, float(m.way) + 0.75, _z1 - 1.3, _z1)                  # (Stage 2.64: in from the court)
		elif not m.has("open"): _take(door_x() - dw / 2 - 0.35, door_x() + dw / 2 + 0.35, _z1 - 1.7, _z1)
		else: _take(door_x() - 0.75, door_x() + 0.75, _z1 - 1.5, _z1)          # (Stage 2.72: a roof on posts too keeps a way in: beds and chests stood all along the front of a smithy)
	# the stairs from below and the stairs up, and the floor along the front of them
	var front := _z0
	if m.has("way"):                         # (Stage 2.64: beside a court the rooms are long and shallow: only the stairs themselves, their foot and their head are kept clear)
		for k in [level - 1, level]:
			if k < 0 or k >= (m.stairs as Array).size(): continue
			var s: Array = m.stairs[k]
			_take(_x0, float(s[2]) + (0.95 if k == level - 1 else 0.08), -float(s[3]), -float(s[1]) + 0.05)
			if k == level: _take(_x0, _x0 + 1.05, -float(s[1]), minf(-float(s[1]) + 0.9, _z1)); _take(_x0 + 0.5, maxf(float(m.way), _x0 + 1.0) if level == 0 else float(s[2]) + 0.95, -float(s[1]), -float(s[1]) + 0.72)
			if k == level - 1: _take(float(s[2]) + 0.05, float(s[2]) + 0.95, -float(s[1]), -float(s[1]) + 0.72)
		return
	for k in [level - 1, level]:
		if k >= 0 and k < (m.stairs as Array).size():
			var s: Array = m.stairs[k]
			_take(_x0, _x1, -float(s[3]), -float(s[1]))
			front = maxf(front, -float(s[1]))
	if front > _z0:
		_take(_x0, _x1, _z0, front + 0.75)
		if level == 0: _take((float(m.way) if m.has("way") else door_x()) - 0.45, (float(m.way) if m.has("way") else door_x()) + 0.45, front, _z1)
		elif not ours and _x1 - _x0 > 3.6 and _x1 - _x0 < 5.6:          # (Stage 2.52: and a way down a narrow room, with beds along one side of it only)
			var lane := _x0 + 2.25 if rng.randf() < 0.5 else _x1 - 3.05
			_take(lane, lane + 0.8, front, _z1)
	elif level == 0 and not ours and not m.has("open") and not m.has("way"): _take(door_x() - 0.45, door_x() + 0.45, minf(0.0, _z1 - 3.0), _z1)          # (and in from the door)


## Where along the front the door is.
func door_x() -> float: return float(m.door[0]) if m.has("sign") else 0.0


func _take(x0: float, x1: float, z0: float, z1: float) -> void:
	_taken.append(Rect2(x0, z0, x1 - x0, z1 - z0))


func _clear(r: Rect2, high := 1.2) -> bool:
	for q: Array in _blocks:                 # (Stage 2.68: a pillar, a forge, a window sill that a settle's back would come up against)
		if q.size() < 7 and float(q[4]) < high - 0.03 and r.position.x < float(q[2]) - 0.03 and r.end.x > float(q[0]) + 0.03 and r.position.y < float(q[3]) - 0.03 and r.end.y > float(q[1]) + 0.03: return false
	if r.position.x < _x0 - 0.01 or r.end.x > _x1 + 0.01 or r.position.y < _z0 - 0.01 or r.end.y > _z1 + 0.01: return false
	for t: Rect2 in _taken:
		if t.intersects(r): return false
	return true


func _put(name: String, x: float, z: float, yaw: float, dy := 0.0) -> void:
	if name == "": return
	if TownThings.is_thing(name) and piece(name).kind != "wall":          # (the middle of it goes there, wherever it is measured from)
		var o: Vector2 = piece(name).off
		x -= o.x * cos(yaw) + o.y * sin(yaw)
		z -= -o.x * sin(yaw) + o.y * cos(yaw)
	out.items.append([name, Vector3(x, _y + dy, z), yaw])


## Walls: 0 the front, 1 the right (+x), 2 the back, 3 the left. A piece against wall w, `along` it: its place, turn and ground.
func _on_wall(name: String, w: int, along: float) -> Array:
	var p: Dictionary = piece(name)
	var hw := float(p.w) * 0.5
	var d := float(p.d)
	match w:
		0: return [Vector2(along, _z1 - 0.02), PI, Rect2(along - hw, _z1 - d, hw * 2, d)]
		1: return [Vector2(_x1 - 0.02, along), -PI / 2, Rect2(_x1 - d, along - hw, d, hw * 2)]
		2: return [Vector2(along, _z0 + 0.02), 0.0, Rect2(along - hw, _z0, hw * 2, d)]
	return [Vector2(_x0 + 0.02, along), PI / 2, Rect2(_x0, along - hw, d, hw * 2)]


## Stand a piece against a wall somewhere it fits ([] if nowhere).
func wall_piece(asked: String, walls := [0, 1, 2, 3], tries := 26) -> Array:
	var name := _own(asked)
	if name == "": return []
	last_ = name
	var p: Dictionary = piece(name)
	for t in tries:
		var w: int = walls[rng.randi() % walls.size()]
		var lo := (_x0 if w in [0, 2] else _z0) + float(p.w) * 0.5
		var hi := (_x1 if w in [0, 2] else _z1) - float(p.w) * 0.5
		if hi < lo: continue
		var along := rng.randf_range(lo, hi)
		if rng.randf() < 0.45: along = lo if rng.randf() < 0.5 else hi          # (corners are where things end up)
		if float(p.h) > 1.3 and p.kind != "rug":
			var blocked := false
			for q in _wins:
				if q[0] == w and absf(q[1] - along) < float(p.w) * 0.5 + 0.55: blocked = true
			if blocked: continue
		var at := _on_wall(name, w, along)
		if p.kind != "hang":
			if not _clear(at[2], float(p.h)): continue
			_taken.append((at[2] as Rect2).grow(0.05))
		if p.kind == "free":                 # (what is made to stand free is measured from the middle of it: a gun had stood half in the wall)
			var o := Vector2(sin(float(at[1])), cos(float(at[1]))) * (float(p.d) * 0.5 + 0.04)
			_put(name, at[0].x + o.x, at[0].y + o.y, at[1])
		else:
			var o := Vector2(sin(float(at[1])), cos(float(at[1]))) * float(BEHIND.get(name, 0.0))
			_put(name, at[0].x + o.x, at[0].y + o.y, at[1])
		return [at[0], at[1], w]
	return []


const BEHIND := {"timber": 0.19, "hearth": 0.03}          # these reach back beyond the line they are set down by


## A piece out on the floor, `room` metres clear all round.
func floor_piece(asked: String, room := 0.4, tries := 30, turn := false) -> Array:
	var name := _own(asked)
	if name == "": return []
	last_ = name
	var p: Dictionary = piece(name)
	for t in tries:
		var tr := turn and rng.randf() < 0.5
		var w := float(p.d if tr else p.w)
		var d := float(p.w if tr else p.d)
		if _x1 - _x0 < w or _z1 - _z0 < d: continue
		var x := rng.randf_range(_x0 + w * 0.5, _x1 - w * 0.5)
		var z := rng.randf_range(_z0 + d * 0.5, _z1 - d * 0.5)
		var r := Rect2(x - w * 0.5, z - d * 0.5, w, d)
		if not _clear(r.grow(room).intersection(Rect2(_x0, _z0, _x1 - _x0, _z1 - _z0)), float(p.h)): continue
		_taken.append(r.grow(minf(room, 0.3)))
		_put(name, x, z, PI / 2 if tr else 0.0)
		return [Vector2(x, z), tr]
	return []


func _mark(list: String, x: float, z: float, face: Vector2, pose := "idle") -> void:
	var v := {"pos": Vector3(x, _y, z), "yaw": atan2(-face.x, -face.y), "pose": pose}
	if list == "keeper": out.keeper = v
	else: out[list].append(v)


## A table with benches or stools about it, and who sits there. Returns whether it found room.
func table_group(asked := "table", seats := true) -> bool:
	var name := _own(asked)
	var seat := _own("bench")
	if name == "": return false
	var p: Dictionary = piece(name)
	for t in 40:
		var tr := rng.randf() < 0.5
		var w := maxf(float(p.w), float(piece(seat).w) + 0.04 if seat != "" else 0.0)          # (a bench may be the longer)
		var d := float(p.d) + maxf(2.1, 2.0 * float(piece(seat).d) + 0.3 if seat != "" else 0.0)
		var ex := d if tr else w
		var ez := w if tr else d
		if _x1 - _x0 < ex or _z1 - _z0 < ez: continue
		var x := rng.randf_range(_x0 + ex * 0.5, _x1 - ex * 0.5)
		var z := rng.randf_range(_z0 + ez * 0.5, _z1 - ez * 0.5)
		var r := Rect2(x - ex * 0.5, z - ez * 0.5, ex, ez)
		if not _clear(r): continue
		_taken.append(r)
		_put(name, x, z, PI / 2 if tr else 0.0)
		for s in [-1.0, 1.0]:
			var off := float(p.d) * 0.5 + (0.28 if seat == "" else maxf(0.28, float(piece(seat).d) * 0.5 + 0.07))
			var q: Vector2 = Vector2(x + s * off, z) if tr else Vector2(x, z + s * off)
			var face: Vector2 = (Vector2(x, z) - q).normalized()
			if seat == "": continue
			_put(seat, q.x, q.y, PI / 2 if tr else 0.0)
			if seats:
				var al := Vector2(-face.y, face.x)
				for e in ([-0.38, 0.38] if asked == "table_long" else [0.3 * s]): _mark("seats", q.x + al.x * e, q.y + al.y * e, face, "sit")
		return true
	return false


func bed(name: String) -> bool:
	var walls := [0, 1, 3, 0]
	if m.has("way"): walls = ([1, 3] if _z1 - _z0 < 3.4 and _x1 - _x0 > _z1 - _z0 else [0, 2]) if minf(_z1 - _z0, _x1 - _x0) < 3.4 else [0, 1, 2, 3]          # (Stage 2.64: along a narrow room, not across it)
	if piece(name).get("kind", "") == "free" and piece(name).has("lie"): return _hammock(name)
	var at := wall_piece(name, walls, 40)
	if at.is_empty(): return false
	var into := Vector2(sin(at[1]), cos(at[1]))
	var own := piece(last_)
	var foot: Vector2 = at[0] + into * minf(2.01, float(own.d) - 0.05)
	var clear: Vector2 = at[0] + into * (float(own.d) + 0.3)
	var two: bool = float(own.w) > 1.35
	var up: float = float(own.lie[1]) if own.has("lie") else (0.62 if name == "bed_double" else 0.58)
	_take(clear.x - 0.45, clear.x + 0.45, clear.y - 0.45, clear.y + 0.45)
	for e in ([-0.36, 0.36] if two else [0.0]):
		var q: Vector2 = foot + Vector2(into.y, -into.x) * e
		out.beds.append({"pos": Vector3(q.x, _y + up, q.y), "yaw": at[1], "pose": "sleep", "w": float(own.w) * (0.5 if two else 1.0) - (0.02 if two else 0.0), "cover": last_})
	return true


## Stage 2.74: a hammock between its two posts: one lies along it.
func _hammock(name: String) -> bool:
	var at := floor_piece(name, 0.3, 50, true)
	if at.is_empty(): at = floor_piece(name, 0.02, 40, true)
	if at.is_empty(): return false
	_lie_in(name, at[0], Vector2(0, -1) if at[1] else Vector2(1, 0))
	return true


func _lie_in(name: String, c: Vector2, along: Vector2) -> void:
	var foot := c + along * 0.98
	out.beds.append({"pos": Vector3(foot.x, _y + float(piece(name).lie[1]), foot.y), "yaw": atan2(along.x, along.y), "pose": "sleep", "w": 0.7, "cover": name})


## Places to stand about in a room.
func spots(n: int, list := "spots") -> void:
	for t in 60:
		if n <= 0: return
		var q: Vector2 = Vector2(rng.randf_range(_x0 + 0.5, _x1 - 0.5), rng.randf_range(_z0 + 0.5, _z1 - 0.5))
		var ok := true
		for r: Rect2 in _taken.slice(1 if _y < 0.5 else 0):
			if r.grow(0.38).has_point(q): ok = false
		if not ok: continue
		_mark(list, q.x, q.y, Vector2.from_angle(rng.randf() * TAU))
		n -= 1


func _some(list: Array, n: int) -> void:
	var l := list.duplicate()
	while n > 0 and not l.is_empty():
		var name: String = l.pop_at(rng.randi() % l.size())
		if pieces[name].kind == "free": floor_piece(name, 0.05, 12, true) if name.begins_with("table") else _corner(name)
		else: wall_piece(name)
		n -= 1


## Small things (baskets, stools, a barrel) go by a wall rather than in the middle of the floor.
func _corner(asked: String) -> bool:
	var name := _own(asked)
	if name == "": return false
	var p: Dictionary = piece(name)
	for t in 20:
		var w := rng.randi() % 4
		var hw := float(p.w) * 0.5
		var hd := float(p.d) * 0.5
		var q: Vector2 = [Vector2(rng.randf_range(_x0 + hw, _x1 - hw), _z1 - hd - 0.05), Vector2(_x1 - hw - 0.05, rng.randf_range(_z0 + hd, _z1 - hd)),
			Vector2(rng.randf_range(_x0 + hw, _x1 - hw), _z0 + hd + 0.05), Vector2(_x0 + hw + 0.05, rng.randf_range(_z0 + hd, _z1 - hd))][w]
		var r := Rect2(q.x - hw, q.y - hd, hw * 2, hd * 2)
		if not _clear(r): continue
		_taken.append(r.grow(0.04))
		_put(name, q.x, q.y, rng.randf_range(-0.3, 0.3) if hw < 0.4 else 0.0)
		return true
	return false


# ------------------------------------------------------------------ rooms
func _house(b: Dictionary) -> void:
	var top: int = (m.levels as Array).size() - 1
	_open(0)
	var more := int(((_x1 - _x0) * (_z1 - _z0) - 30.0) / 7.0)         # a big room wants more in it
	match String(b.role):
		"Shipyard" when m.has("open"): _open_shed(); return
		"Shipyard", "Timber":
			for n in ["timber", "planks", "planks", "rope_coils", "sailcloth", "table_side", "barrels"]: wall_piece(n)
			_corner("pitch"); _corner("crate"); spots(2, "work")
		"Store", "Crane", "Salt", "Saltworks", "Ropewalk":
			for n in ["bales", "crates", "barrels", "sacks", "casks", "rope_coils", "bales", "crates", "sacks", "sailcloth", "barrels", "crates"]: wall_piece(n)
			for k in 3: _corner("crate")
			spots(2, "work")
		"Palace":
			wall_piece("arms_royal", [2]); _counter("desk"); wall_piece("arms", [1, 3]); wall_piece("bench_wall", [0, 1, 3]); wall_piece("bench_wall", [0, 1, 3]); floor_piece("candle_stand", 0.1); _some(["cupboard", "chest", "globe", "chair"], 3)
			_mark("work", -1.2, _z1 - 0.6, Vector2(0, -1), "stand"); _mark("work", 1.2, _z1 - 0.6, Vector2(0, -1), "stand")
			_rug("rug")
		"Castle":                                  # Stage 2.58: a house of the Teutonic knights: the hall
			wall_piece("arms", [2]); wall_piece("hearth", [1, 3, 2], 40); table_group("table_long"); table_group("table_long"); wall_piece("arms", [1, 3]); wall_piece("bench_wall", [0, 1, 3])
			wall_piece("bench_wall", [0, 1, 3]); wall_piece("crucifix"); wall_piece("chest"); wall_piece("shelf_books"); wall_piece("hanging"); spots(3)
		"Rack": return
		"Belfry": _some(["chest", "candle_stand"], 2)
		"Guild":
			_counter("counter_goods"); wall_piece("desk"); _work_at("desk"); wall_piece("shelf_books"); wall_piece("bales"); wall_piece("crates"); _some(["globe", "ledger_stand", "sacks", "chest", "shelf_books", "barrels"], 4); wall_piece("arms_royal")
		"Tavern":
			_counter("counter_tavern"); _host_beds(top); wall_piece("casks"); wall_piece("hearth"); table_group("table_long"); table_group("table_long"); table_group("table"); _some(["barrels", "jars", "bench_wall", "barrel"], 3); wall_piece("hams"); wall_piece("lantern")
			spots(3, "serve")
			_request_board()
		"Council":                                 # Stage 2.26: where the town's own business is done
			_counter("desk"); floor_piece("table_long", 0.6); wall_piece("arms_royal", [2, 1, 3]); _some(["chair", "chair", "bench_wall", "bench_wall", "bench_wall", "shelf_books", "shelf_books", "ledger_stand", "chest", "chest", "candle_stand"], 11); wall_piece("tapestry"); wall_piece("tapestry")
			spots(2, "work")
		"Hospital":                                # .. the King's new hospital of All Saints: a bed to each sick man, which was a new thing
			_counter("counter_scales"); for k in 7: bed(["bed", "bed_wool"][k % 2])
			_some(["washstand", "washstand", "chest", "jars", "shelf_pots", "shelf_pots", "stool", "stool", "candle_stand"], 9); wall_piece("crucifix"); wall_piece("saint"); wall_piece("herbs"); wall_piece("herbs")
			spots(2, "work")
		"Captain":                                 # Stage 1.87: the captain's own: one man's bed, his charts, and what belongs to the sea
			bed("bed_wool"); wall_piece("hearth", [1, 3, 2], 40); wall_piece("desk"); wall_piece("chest"); table_group("table", false)
			wall_piece("shelf_books"); wall_piece("rope_coils"); wall_piece("washstand"); wall_piece("oars"); wall_piece("cupboard"); wall_piece("chair"); wall_piece("table_side")
			floor_piece("globe", 0.1); _some(["barrel", "crate", "stool", "chest"], 3)
			wall_piece("arms"); wall_piece("net"); wall_piece("lantern"); wall_piece("saint"); _rug("mat")
		"Inn":
			_counter("counter_tavern"); _host_beds(top); wall_piece("hearth"); table_group("table_long"); table_group("table"); _some(["barrel", "bench_wall", "cupboard", "jars"], 3); wall_piece("saint")
		"Outfitter":
			_counter("counter_charts"); wall_piece("shelf_chandler"); wall_piece("shelf_chandler"); wall_piece("rope_coils"); wall_piece("sailcloth"); wall_piece("anchor"); _some(["barrel", "crates", "globe", "chest"], 3); wall_piece("lantern"); wall_piece("net")
		"Apothecary":                              # Stage 1.89: jars to the ceiling
			_counter("counter_scales"); wall_piece("shelf_pots"); wall_piece("shelf_pots"); wall_piece("shelf_pots"); wall_piece("jars"); wall_piece("shelf_books"); wall_piece("talha"); wall_piece("bench_wall")
			_some(["plant", "plant", "chest", "table_side", "basket_fruit"], 4)
			for k in 3: wall_piece("herbs")
			wall_piece("saint")
		"Chartmaker":
			_counter("counter_charts"); wall_piece("desk"); _work_at("desk"); floor_piece("map_table", 0.3); wall_piece("shelf_books"); wall_piece("shelf_books"); floor_piece("globe", 0.1); wall_piece("chest"); wall_piece("chair")
			wall_piece("arms_royal"); wall_piece("hanging"); wall_piece("lantern")
		"Foundry":                                 # Stage 2.44: where the guns are cast
			_counter("counter_goods"); wall_piece("forge", [1, 2, 3], 40); _work_at("forge"); wall_piece("gun"); wall_piece("gun"); wall_piece("arms"); wall_piece("planks"); _some(["barrel", "crate", "barrels", "crates", "gun"], 4); wall_piece("lantern"); wall_piece("saint")
		"Bank":
			_counter("counter_scales"); wall_piece("chest"); wall_piece("chest"); wall_piece("desk"); wall_piece("shelf_books"); wall_piece("bench_wall"); wall_piece("crucifix"); _rug("rug")
		_:
			var kids := rng.randf() < 0.35
			if b.trade != "":
				var list: Array = TRADE[b.trade]
				var first := wall_piece(list[0], [1, 2, 3], 40) if pieces[list[0]].kind == "wall" else []
				if not first.is_empty(): _stand_by(first, piece(last_))
				if b.trade != "baker" and b.trade != "smith": wall_piece("hearth", [1, 3, 2], 40)
				if top == 0: _beds(2, kids)
				_some(list.slice(1), list.size() - 1)
				table_group("table", true)
				_some(HOUSEHOLD, 2 + more)
			else:
				wall_piece("hearth", [1, 3, 2], 40)
				if top == 0: _beds(rng.randi_range(2, 3), kids)
				table_group("table", true)
				if more > 2 and rng.randf() < 0.5: table_group("table", true)
				_some(HOUSEHOLD, rng.randi_range(4, 6) + more)
			for k in rng.randi_range(1, 2): wall_piece(ON_WALLS[rng.randi() % ON_WALLS.size()])
			if rng.randf() < 0.5: _rug("mat")
	spots(2)
	for lv in range(1, top + 1):
		_open(lv)
		if b.role == "Inn":
			for k in 4: bed(["bed", "bed_red", "bed_wool"][k % 3])
			_some(["chest", "washstand", "stool", "chest"], 3)
		elif lv == top and top >= 2:
			bed("bed_wool"); _some(["crates", "sacks", "basket_wool", "chest", "jars", "spinner", "barrels"], 4)
		else:
			_beds(rng.randi_range(2, 3) if b.role != "Tavern" else 5, rng.randf() < 0.3 and b.role != "Tavern")
			_some(["chest", "washstand", "cupboard", "chair", "chest", "table_side", "spinner"], rng.randi_range(2, 4) + maxi(0, more / 2))
			wall_piece("crucifix" if rng.randf() < 0.6 else "saint")
			if b.role in ["Palace", "Bank", "Guild", "Council"]: wall_piece("hanging"); wall_piece("shelf_books")
			if rng.randf() < 0.5: _rug("rug" if rng.randf() < 0.4 else "mat")
		spots(1)


func _beds(n: int, cradle: bool) -> void:
	bed("bed_double" if rng.randf() < 0.65 else "bed")
	for k in n - 1: bed(["bed", "bed_red", "bed_wool"][rng.randi() % 3])
	if cradle: _corner("cradle")


func _rug(name: String) -> void:
	var x := rng.randf_range(_x0 + 1.2, _x1 - 1.2)
	var z := rng.randf_range(_z0 + 1.2, _z1 - 1.2)
	_put(name, x, z, 0.0, 0.0)


## Somebody working at a piece just placed.
func _stand_by(at: Array, p: Dictionary) -> void:
	var into := Vector2(sin(at[1]), cos(at[1]))
	var q: Vector2 = at[0] + into * (float(p.d) + 0.35)
	var r := 0.35 if things == null else 0.6                       # (room to get there, too)
	_take(q.x - r, q.x + r, q.y - r, q.y + r)
	_mark("work", q.x, q.y, -into, "work")


func _work_at(name: String) -> void:
	for it in out.items:
		if it[0] == name or it[0] == last_ and things and name in ["desk"]:
			_stand_by([Vector2(it[1].x, it[1].z), it[2]], piece(it[0]))
			return


## The counter (or desk) with its keeper behind it, his back to a side wall or the back.
## Stage 1.86: the tavern's request board, on a wall with room to stand before it (town.gd: where the captain reads it). Hung last
## and by a draw of its own, so that it moves none of the tables.
func _request_board() -> void:
	var p: Dictionary = pieces.request_board
	var own := RandomNumberGenerator.new()
	own.seed = hash(m.type) + 86
	for t in 900:
		var w := own.randi() % 4
		var lo := (_x0 if w in [0, 2] else _z0) + float(p.w) * 0.5
		var hi := (_x1 if w in [0, 2] else _z1) - float(p.w) * 0.5
		var along := own.randf_range(lo, hi)
		var at := _on_wall("request_board", w, along)
		var blocked := false
		if t < 600:                                      # (over a window only if there is no wall left)
			for q in _wins:
				if q[0] == w and absf(q[1] - along) < float(p.w) * 0.5 + 0.55: blocked = true
		for it in out.items:
			var o: Dictionary = piece(it[0])
			if o.kind == "hang" and absf(it[1].y - _y) < 0.5 and Vector2(it[1].x, it[1].z).distance_to(at[0]) < (float(p.w) + float(o.w)) * 0.5: blocked = true
		if blocked: continue
		var into := Vector2(sin(at[1]), cos(at[1]))
		var deep := 0.55 if t < 300 else 0.4
		var c: Vector2 = at[0] + into * deep
		var half := Vector2(0.7, deep - 0.05) if w in [0, 2] else Vector2(deep - 0.05, 0.7)
		if not _clear(Rect2(c - half, half * 2.0)): continue
		_put("request_board", at[0].x, at[0].y, at[1])
		out["board"] = {"pos": Vector3(c.x, _y, c.y), "yaw": at[1], "pose": "stand"}
		return


func _counter(asked: String) -> void:
	var name := _own(asked)
	if name == "": name = asked
	if name == "" or piece(name).is_empty(): _stand_in(); return
	var p: Dictionary = piece(name)
	var gap := 1.1
	for t in 220:
		var w: int = [1, 3, 2, 3, 1][rng.randi() % 5]
		var lo := (_x0 if w == 2 else _z0) + float(p.w) * 0.5
		var hi := (_x1 if w == 2 else _z1) - float(p.w) * 0.5
		if hi < lo: continue
		var al := rng.randf_range(lo, hi)
		var at := _on_wall(name, w, al)
		var into := Vector2(sin(at[1]), cos(at[1]))
		var deep := gap + float(p.d) + 0.5
		var c: Vector2 = at[0] + into * deep * 0.5
		var hx := float(p.w) * 0.5 if w == 2 else deep * 0.5
		var hz := deep * 0.5 if w == 2 else float(p.w) * 0.5
		# (and a way round one end of it)
		var end := 0.95 if rng.randf() < 0.5 else -0.95
		var r := Rect2(c.x - hx + 0.03, c.y - hz + 0.03, hx * 2 - 0.06, hz * 2 - 0.06)
		if t < 120: r = r.merge(Rect2(r.position + (Vector2(end, 0) if w == 2 else Vector2(0, end)), r.size))
		if not _clear(r): continue
		_taken.append(r)
		var q: Vector2 = at[0] + into * gap
		_put(name, q.x, q.y, at[1])
		var k: Vector2 = at[0] + into * 0.55
		_mark("keeper", k.x, k.y, into, "keeper")
		return
	_stand_in()


## Stage 2.73: where no counter goes in (a low room with a hearth in the middle), whoever keeps it stands where there is room, his back to the wall.
func _stand_in() -> void:
	if not out.keeper.is_empty(): return
	for t in 160:
		var x := rng.randf_range(_x0 + 0.5, _x1 - 0.5)
		var z := lerpf(_z0 + 0.5, _z1 - 0.9, t / 160.0)
		if not _clear(Rect2(x - 0.42, z - 0.42, 0.84, 0.95)): continue
		_take(x - 0.42, x + 0.42, z - 0.42, z + 0.53)
		_mark("keeper", x, z, Vector2(0, 1), "keeper")
		return


func _shed(role: String) -> void:
	_open(0)
	for x in [-4.0, 4.0]: _take(x - 0.35, x + 0.35, -0.35, 0.35)
	match role:
		"Shipyard":
			_put("hull_frame", -1.2, -0.3, PI / 2); _take(-6.0, 3.6, -2.5, 1.9)
			wall_piece("timber", [2]); wall_piece("planks", [1, 2]); floor_piece("sawhorse", 0.5); _corner("pitch"); wall_piece("rope_coils"); wall_piece("table_side", [0, 1, 3]); _some(["barrel", "crate", "sailcloth", "barrels"], 3)
			_mark("keeper", 5.6, 2.6, Vector2(-0.4, 1), "keeper")
			_mark("work", -4.0, 2.2, Vector2(0, -1), "work"); _mark("work", 0.6, 2.2, Vector2(0, -1), "work"); _mark("work", -2.0, -2.9, Vector2(0, 1), "work"); _mark("work", 2.4, -2.9, Vector2(0, 1), "work")
		"Foundry":                                 # Stage 2.44: an armoury's store
			_counter("counter_goods")
			for n in ["arms", "gun", "gun", "arms", "crates", "barrels", "gun", "table_side", "rope_coils", "gun", "crates", "planks", "sacks", "barrels"]: wall_piece(n)
			for k in 2: _corner("gun")
			for k in 3: _corner("barrel")
			spots(2, "work"); spots(1)
		"Timber":
			wall_piece("timber", [2]); wall_piece("timber", [0, 2]); wall_piece("planks"); wall_piece("planks"); floor_piece("sawhorse", 0.5); floor_piece("sawhorse", 0.5); _corner("pitch"); wall_piece("sailcloth"); wall_piece("oars"); _some(["barrel", "crates"], 2)
			spots(2, "work")
		_:
			for n in ["bales", "crates", "barrels", "sacks", "casks", "anchor", "rope_coils", "bales", "crates", "talha", "sailcloth"]: wall_piece(n)
			for k in 3: _corner("crate")
			spots(2, "work")


func _guard() -> void:
	_open(0)
	for n in ["arms", "bench_wall", "table_side", "chest"]: wall_piece(n)
	_some(["barrel", "stool", "crate", "gun"], 2)
	wall_piece("lantern")
	spots(1, "work")


## One room of a larger building: from here on the pieces keep within x0..x1, z0..z1 (building frame) on that storey.
func _room(level: int, x0: float, x1: float, z0: float, z1: float, doors: Array) -> void:
	_taken.clear()
	_wins.clear()
	_y = m.levels[level]
	_x0 = x0; _x1 = x1; _z0 = z0; _z1 = z1
	for k in [level - 1, level]:
		if k < 0 or k >= (m.stairs as Array).size(): continue
		var s: Array = m.stairs[k]
		_take(float(s[0]) - 1.3, float(s[2]) + 1.3, -float(s[3]), -float(s[1]) + 0.95)
	for d: Rect2 in doors: _taken.append(d)


func _titled(title: String) -> void:
	out.work[-1]["title"] = title


## The Paço da Ribeira (Stage 1.79). Its rooms are laid out by hand where it matters -- the throne, the map table, the
## guards -- and filled round about by the seed. Below: the storehouses of Guinea and India, and the guardroom in the
## tower's foot. Above: the great hall, the gallery over the square, the King's chamber. At the top: the map room.
func _palace() -> void:
	# the storehouses
	_room(0, -4.9, 14.8, -6.0, 2.7, [Rect2(-1.5, 0.6, 3.0, 2.1), Rect2(-4.9, -2.5, 1.6, 2.0), Rect2(2.6, -1.6, 0.8, 0.8), Rect2(9.2, -1.6, 0.8, 0.8)])
	_put("rug", 0, -0.6, 0.0); _take(-1.0, 1.0, -1.6, 0.6)
	for t in 2:
		_counter("counter_scales" if t == 0 else "counter_goods")
		if not out.keeper.is_empty():
			out.work.append(out.keeper.merged({"pose": "stand"}, true))
			out.keeper = {}
			_titled("Clerk of the Storehouses")
	var d := wall_piece("desk")
	if not d.is_empty():
		_stand_by(d, pieces.desk)
		_titled("Clerk of the Storehouses")
	for n in ["spice_chests", "spice_chests", "bales", "shelf_books", "sacks", "spice_chests", "crates", "barrels", "bales", "casks", "sacks", "crates", "chest"]: wall_piece(n)
	floor_piece("ledger_stand", 0.5)
	for n in ["crate", "barrel", "basket_wool", "crate"]: _corner(n)
	wall_piece("arms_royal", [2, 1])
	spots(2)
	_mark("work", -1.75, 3.65, Vector2(0, 1), "stand")            # two guards under the loggia, either side of the great door
	_mark("work", 1.75, 3.65, Vector2(0, 1), "stand")
	# the guardroom
	_room(0, -14.8, -5.5, -6.0, 2.7, [Rect2(-7.1, -2.5, 1.6, 2.0)])
	for n in ["bed_wool", "bed", "bed_wool", "bed"]: bed(n)
	for n in ["arms", "arms", "chest", "bench_wall"]: wall_piece(n)
	table_group("table", false)
	for n in ["gun", "barrel", "crate"]: _some([n], 1)
	wall_piece("crucifix"); wall_piece("lantern")
	spots(1)
	# the great hall: the throne under its canopy at the tower end, a carpet down the middle, benches and tapestries
	_room(1, -4.9, 14.8, -6.0, 2.7, [Rect2(-4.9, 0.9, 1.7, 1.8), Rect2(0.7, 1.0, 2.0, 1.7), Rect2(9.2, 1.0, 2.0, 1.7)])
	_put("throne", _x0 + 0.02, -1.6, PI / 2); _take(_x0, _x0 + 2.3, -3.3, 0.1)
	_put("carpet_long", 2.2, -1.6, 0.0); _take(-2.6, 6.8, -2.6, -0.6)
	for z in [-3.75, 0.5]: _put("candle_stand", -3.6, z, 0.0); _take(-4.0, -3.2, z - 0.4, z + 0.4)
	_put("chandelier", 0.8, -1.6, 0.0, 3.5); _put("chandelier", 7.6, -1.6, 0.0, 3.5)
	_mark("keeper", -1.7, 0.35, Vector2(1, 0), "keeper")
	_mark("work", -2.4, -4.3, Vector2(1, 0), "stand")
	_mark("work", 3.2, 0.6, Vector2(-0.4, -1), "stand"); _titled("Gentleman of the Court")
	_mark("work", 4.4, 0.3, Vector2(-1, 0.2), "stand"); _titled("Gentleman of the Court")
	_take(2.6, 5.0, -0.3, 1.2)
	for x in [-2.4, 1.75]: _put("tapestry", x, _z0 + 0.02, 0.0)            # (between the windows)
	for x in [3.8, 8.0]: _put("tapestry", x, _z1 - 0.02, PI)
	_put("tapestry", _x1 - 0.02, 0.9, -PI / 2)
	for n in ["bench_wall", "bench_wall", "bench_wall", "bench_wall", "chest", "cupboard", "chair", "chair"]: wall_piece(n)
	spots(2)
	# the gallery
	_room(1, -4.9, 14.5, 3.3, 5.9, [Rect2(0.7, 3.3, 2.0, 1.4), Rect2(9.2, 3.3, 2.0, 1.4)])
	for n in ["bench_wall", "bench_wall", "bench_wall"]: wall_piece(n, [2])
	for x in [-4.5, 14.1]: _put("plant", x, 5.5, 0.0)
	_mark("spots", 6.0, 5.2, Vector2(0, 1)); _mark("spots", -1.4, 5.2, Vector2(0, 1))
	# the King's chamber: ready, and not yet slept in
	_room(1, -14.8, -5.5, -6.0, 6.0, [Rect2(-7.1, 0.8, 1.6, 2.0)])
	_put("bed_double", -11.6, _z1 - 0.02, PI); _take(-12.5, -10.7, _z1 - 2.9, _z1)
	wall_piece("hearth", [3], 60)
	_put("rug", -10.2, 1.2, 0.0)
	for n in ["desk", "cupboard", "chest", "chest", "washstand", "chair", "table_side", "shelf_books", "chair"]: wall_piece(n)
	wall_piece("tapestry", [0, 1]); wall_piece("saint"); wall_piece("crucifix")
	spots(1)
	# the map room
	_room(2, -14.8, -5.6, -6.0, 6.0, [])
	_put("map_table", -10.2, 1.4, 0.0); _take(-12.0, -8.4, 0.2, 2.6)
	_put("chandelier", -10.2, 1.4, 0.0, 3.4)
	_mark("work", -10.2, 2.65, Vector2(0, -1), "stand"); _titled("Royal Cosmographer")
	_take(-10.8, -9.6, 2.3, 3.2)
	floor_piece("globe", 0.4)
	for n in ["shelf_books", "shelf_books", "desk", "chest", "shelf_books", "chair", "bench_wall", "shelf_chandler"]: wall_piece(n)
	_corner("globe"); wall_piece("arms_royal", [1])
	spots(1)


func _chapel() -> void:
	_open(0)
	_put("altar", 0, _z0 + 1.14, 0.0); _put("chandelier", 0, 0.0, 0.0, 3.2)
	for k in 4:
		for s: float in [-1.0, 1.0]:
			_put("pew", s * 1.75, -1.9 + k * 1.75, 0.0)
			for e: float in [-0.7, 0.7]: _mark("seats", s * 1.75 + e, -1.85 + k * 1.75, Vector2(0, -1), "sit")
	_put("candle_stand", -2.6, _z0 + 1.9, 0.0); _put("candle_stand", 2.6, _z0 + 1.9, 0.0); _put("saint", _x0 + 0.02, -1.4, PI / 2); _put("saint", _x1 - 0.02, -1.4, -PI / 2); _put("font", -2.6, _z1 - 0.9, 0.0)
	_mark("spots", 0.0, _z0 + 2.75, Vector2(0, 1), "stand"); _mark("spots", 2.4, _z1 - 0.8, Vector2(0, -1), "stand")


## Stage 2.52: a church of any shape: its altar at the end of the nave, a way up the middle from the door, benches either side as far as they go.
func _any_church() -> void:
	if ways.get("floor", false): ours = true; things = null          # (Stage 2.64: a church among those who sit on carpets has its pews all the same)
	_open(0)
	var mid := (_x0 + _x1) * 0.5
	var wide := _x1 - _x0
	var of := func(lisbon: String, use: String, has: String) -> String:          # this people's own, if they have such a thing
		var l: Array = things.all(use).filter(func(n: String) -> bool: return n.get_slice(":", 2).contains(has) and float(things.info_[n].h) < float(m.height) - 0.4 and float(things.info_[n].w) < wide - 1.3) if things and not ours else []
		return l[0] if not l.is_empty() else lisbon
	var name: String = of.call("altar" if wide > 5.8 and float(m.height) > 5.4 else "table_side", "altar", "")
	var altar: Dictionary = piece(name)
	_take(door_x() - 0.6, door_x() + 0.6, _z1 - 2.4, _z1)
	if absf(door_x() - mid) > 1.0: _take(minf(door_x(), mid) - 0.5, maxf(door_x(), mid) + 0.5, _z1 - 2.4, _z1 - 1.2)
	_take(mid - 0.6, mid + 0.6, _z0 + 2.6, _z1)
	if altar.kind == "free": _put(name, mid, _z0 + 0.4 + float(altar.d) * 0.5, 0.0)
	else: _put(name, mid, _z0 + 0.02, 0.0)
	_take(mid - float(altar.w) * 0.5, mid + float(altar.w) * 0.5, _z0, _z0 + float(altar.d) + 1.6)
	var pew_: String = of.call("pew", "worship", "pew")
	var pew: Dictionary = piece(pew_)
	var side_ := wide * 0.5 - 0.65
	var z := _z0 + float(altar.d) + 3.4
	while z < _z1 - 3.0 and side_ > float(pew.w) + 0.1:
		for s in [-1.0, 1.0]:
			var x: float = mid + s * minf(0.7 + float(pew.w) * 0.5, 0.65 + side_ * 0.5)
			var r := Rect2(x - float(pew.w) * 0.5, z - 0.5, float(pew.w), 1.0)
			if not _clear(r): continue
			_taken.append(r)
			_put(pew_, x, z, 0.0)
			for e in [-0.6, 0.6]: _mark("seats", x + e, z + 0.05, Vector2(0, -1), "sit")
		z += 2.3 if _z1 - _z0 > 14.0 else 1.9
	var light: String = of.call("candle_stand", "light", "candlestick")
	if wide > 5.0:
		for s in [-1.0, 1.0]:
			var q := Vector2(mid + s * minf(wide * 0.5 - 0.5, float(altar.w) * 0.5 + 0.7), _z0 + float(altar.d) + 0.6)
			_put(light, q.x, q.y, 0.0); _take(q.x - 0.3, q.x + 0.3, q.y - 0.3, q.y + 0.3)
	wall_piece("saint", [1, 3]); wall_piece("saint", [1, 3])
	if out.seats.is_empty():
		for k in 4 if ways.get("floor", false) else 1:
			var at := wall_piece("bench_wall", [1, 3])
			if at.is_empty() or not ways.get("floor", false): continue
			var into := Vector2(sin(at[1]), cos(at[1]))
			for e: float in [-0.4, 0.4]: _mark("seats", at[0].x + into.x * 0.3 + into.y * e, at[0].y + into.y * 0.3 - into.x * e, into, "sit")
	_corner("font") if of.call("font", "worship", "font") == "font" else _nook(of.call("font", "worship", "font"))
	if wide > 6.0: _nook(of.call("font", "worship", "statue")) if of.call("", "worship", "statue") != "" else false
	_mark("keeper", mid, _z0 + float(altar.d) + 1.1, Vector2(0, 1), "keeper")


## A given thing, in a corner or by a side wall.
func _nook(name: String) -> bool:
	var p: Dictionary = piece(name)
	var hw := float(p.w) * 0.5 + 0.1
	var hd := float(p.d) * 0.5 + 0.1
	for q: Vector2 in [Vector2(_x0 + hw, _z1 - hd), Vector2(_x1 - hw, _z1 - hd), Vector2(_x0 + hw, _z0 + hd), Vector2(_x1 - hw, _z0 + hd), Vector2(_x1 - hw, 0), Vector2(_x0 + hw, 0)]:
		var r := Rect2(q.x - hw, q.y - hd, hw * 2, hd * 2)
		if not _clear(r): continue
		_taken.append(r)
		_put(name, q.x, q.y, 0.0)
		return true
	return false


## A shed that stands open to the water: a ship's frame if there is room, timber along its walls.
func _open_shed() -> void:
	_open(0)
	var hf: Dictionary = pieces.hull_frame
	var mid := (_x0 + _x1) * 0.5
	if _z1 - _z0 > float(hf.w) + 3.0 and _x1 - _x0 > float(hf.d) + 3.4:
		var z := (_z0 + _z1) * 0.5
		_put("hull_frame", mid, z, 0.0 if float(hf.w) < float(hf.d) else PI / 2)
		var l := maxf(float(hf.w), float(hf.d)) * 0.5
		var w := minf(float(hf.w), float(hf.d)) * 0.5
		_take(mid - w - 0.2, mid + w + 0.2, z - l - 0.2, z + l + 0.2)
		for s in [-1.0, 1.0]: for e in [-0.5, 0.5]: _mark("work", mid + s * (w + 0.55), z + e * l, Vector2(-s, 0), "work"); _take(mid + s * (w + 0.55) - 0.4, mid + s * (w + 0.55) + 0.4, z + e * l - 0.4, z + e * l + 0.4)
	for n: String in ["timber", "planks", "timber", "planks", "rope_coils", "sailcloth", "barrels", "crate", "table_side"]:
		wall_piece(n, [1, 2, 3])
	floor_piece("sawhorse", 0.5); _corner("pitch")
	_corner("barrel")
	spots(1, "work")
	if not out.work.is_empty() and out.keeper.is_empty(): spots(1); if not out.spots.is_empty(): out.keeper = (out.spots.pop_back() as Dictionary).merged({"pose": "keeper"}, true)
	spots(1)


func _church() -> void:
	_open(0)
	_put("altar", 0, -12.4, 0.0)
	_put("chandelier", 0, -2.0, 0.0, 6.4); _put("chandelier", 0, 5.0, 0.0, 6.4)
	for k in 5:
		for s in [-1.0, 1.0]:
			_put("pew", s * 1.95, -5.0 + k * 2.3, 0.0)
			for e in [-0.7, 0.7]: _mark("seats", s * 1.95 + e, -4.95 + k * 2.3, Vector2(0, -1), "sit")
	_put("font", -4.3, 9.6, 0.0); _put("pulpit", 4.4, -7.6, 0.0)
	for q in [Vector2(-2.6, -9.4), Vector2(2.6, -9.4), Vector2(-4.6, 2.0), Vector2(4.6, 2.0)]: _put("candle_stand", q.x, q.y, 0.0)
	_put("saint", _x0 + 0.02, -0.4, PI / 2); _put("saint", _x1 - 0.02, -0.4, -PI / 2); _put("bench_wall", _x0 + 0.02, 6.6, PI / 2); _put("bench_wall", _x1 - 0.02, 6.6, -PI / 2)
	_mark("keeper", 0, -9.6, Vector2(0, 1), "keeper")


# ------------------------------------------------------------------ Stage 2.64: those who live on the floor
var ways := {}
const HOUSE_THINGS := ["chest", "round_chest", "basket_store", "wall_niche", "pot_shelf", "water_jars", "quern", "mortar", "grain_mortar", "food_basket", "grain_sacks", "spindle", "ewer_basin", "clay_lamp", "oil_lamp", "kitchen_board", "iznik_shelf", "waterskins", "saddle", "brazier"]
const HOUSE_WALLS := ["wall_cloth", "pegs_house", "pegs_kitchen", "wall_lantern", "icon_corner_greek", "lattice_screen"]
const KITCHEN := ["hooded_hearth", "tagine_stove", "clay_stove"]
const FLOOR_TRADE := {
	"weaver": ["treadle_loom", "pit_loom", "carpet_loom", "spindle", "cloth_shelf", "basket_store"], "baker": ["tannur", "kitchen_board", "grain_sacks", "food_basket", "quern", "grain_sacks"], "cobbler": ["slippers", "cloth_shelf", "chest", "hides_heap"],
	"smith": ["forge", "coppersmith", "water_jars", "chest"], "cooper": ["joiner", "chest", "round_chest"], "potter": ["wheel_for_pots", "pot_shelf", "water_jars", "goods_jars", "pot_shelf"], "fisher": ["net_making", "oars", "food_basket", "rope_coils", "basket_store"],
	"chandler": ["rope_coils", "goods_jars", "goods_bales", "chest", "rope_coils"], "mercer": ["cloth_shelf", "goods_bales", "cloth_shelf", "chest", "carpet_loom"]}


## One of its things by name (the first of these that this people has; "" if none).
func _has(names: Array) -> String:
	for n: String in names:
		var full := TownThings.PRE + things.culture + ":" + n
		if things.info_.has(full): return full
		for o: String in LIKE_IT.get(n, []) + AFRICA.get(n, []) + (FAR_EAST.get(n, []) if things.culture in FAR else []) + EAST.get(n, []) + (AMERICA.get(n, []) + ISLES.get(n, []) if things.culture in NEW_WORLD else []):                               # (Stage 2.65: or what others have in place of it)
			full = TownThings.PRE + things.culture + ":" + o
			if things.info_.has(full): return full
	return ""


## Stage 2.65: India and Ceylon sit on the floor as Arabia does, but on other things and round others.
const LIKE_IT := {"tray_table": ["leaf_meal"], "inlaid_table": ["low_table"], "drinks_tray": ["drinkers_mat"], "carpet": ["cloth_mat"], "kilim": ["cane_mat"], "reed_mat": ["cane_mat"], "serai_carpet": ["cloth_mat"], "floor_cushion": ["low_stool"],
	"floor_bed": ["string_bed"], "floor_bed_blue": ["wood_bed"], "strung_bed": ["string_bed"], "basket_store": ["cane_basket"], "water_jars": ["water_jar", "water_pots"], "quern": ["hand_mill"], "mortar": ["grind_stone"], "grain_mortar": ["rice_mortar"],
	"food_basket": ["food_baskets"], "grain_sacks": ["rice_sacks"], "spindle": ["charkha"], "ewer_basin": ["water_pots"], "oil_lamp": ["standing_lamp"], "kitchen_board": ["small_stove"], "brazier": ["standing_lamp"], "candle_stand": ["standing_lamp"], "book_shelf": ["scribe"],
	"sherbet_jars": ["toddy_jars", "store_jars"], "lute": ["veena"], "kettle_drums": ["sitting_drums", "barrel_drum"], "chess": ["dice_board"], "wall_lantern": ["pegs_house"], "mosque_lamps": ["hanging_lamp"], "prayer_rug": ["cloth_mat"], "cradle": ["cloth_cradle"],
	"goods_bales": ["cloth_bales", "muslin_bales", "pepper_sacks", "rice_sacks"], "frankincense": ["betel_set"], "pepper_store": ["pepper_sacks"], "treadle_loom": ["muslin_loom", "pit_loom"], "tannur": ["cook_fire"], "coppersmith": ["goldsmith"], "jeweller": ["goldsmith"],
	"slippers": ["carver"], "hides_heap": ["cane_basket"], "oars": ["paddles"], "governors_cushions": ["throne"], "divan": ["bench_house", "mat_seat"], "wall_niche": ["store_jars"], "saddlebags": ["cane_basket"]}


## Stage 2.67: and what the peoples of Guinea, Benin, Kongo and the Cape have in place of those.
const AFRICA := {"tray_table": ["meal_mat", "milk_baskets"], "inlaid_table": ["meal_mat"], "drinks_tray": ["meal_mat", "milk_baskets"], "floor_cloth": ["meal_mat", "ostrich_eggs"], "carpet": ["chief_mat", "leopard_skin", "cattle_hide", "mat_seat"], "kilim": ["mat_seat", "hide_seat"],
	"reed_mat": ["prayer_ground", "mat_seat"], "serai_carpet": ["chief_mat", "leopard_skin", "cattle_hide", "mat_seat"], "prayer_rug": ["mat_seat"], "cushion": ["round_stool", "mat_seat"], "floor_cushion": ["mat_seat"], "floor_bed": ["platform_bed", "hide_bed"], "floor_bed_blue": ["clay_bed", "sleeping_mat", "hide_bed"],
	"strung_bed": ["sleeping_mat", "hide_bed"], "counter": ["lidded_baskets", "milk_pots"], "scribe": ["ivory_saltcellar", "lidded_baskets", "milk_pots"], "chest": ["lidded_baskets", "milk_skins"], "round_chest": ["clay_granary_jar", "milk_baskets"], "basket_store": ["food_baskets", "milk_baskets"], "wall_niche": ["kora", "goura_bow", "paddles"],
	"pot_shelf": ["calabashes", "milk_pots"], "water_jars": ["watering_jars", "water_pot"], "quern": ["quern_slab"], "grain_mortar": ["mortar"], "grain_sacks": ["clay_granary_jar", "milk_skins"], "ewer_basin": ["water_pot"], "oil_lamp": ["iron_lamp", "tallow_lamp"], "clay_lamp": ["tallow_lamp"], "candle_stand": ["iron_lamp", "tallow_lamp"],
	"kitchen_board": ["calabash_pots"], "clay_stove": ["three_stone_hearth"], "brazier": ["iron_lamp", "drum_pot"], "wall_cloth": ["raffia_cloths", "bronze_plaques", "house_pegs", "hut_pegs"], "pegs_house": ["house_pegs", "hut_pegs"], "pegs_kitchen": ["kitchen_pegs", "hut_pegs"], "wall_lantern": ["house_pegs", "hut_pegs"],
	"sherbet_jars": ["palm_wine", "milk_skins"], "lute": ["balafon", "kora", "goura_bow"], "kettle_drums": ["drums", "drum_pot"], "chess": ["mancala"], "divan": ["meal_mat", "milk_baskets"], "governors_cushions": ["oba_stool", "chiefs_stool", "meal_mat", "milk_baskets"], "arms_rack": ["spears_shields", "assegais"], "horsetail_standards": ["horse_trappings", "coral_regalia", "umbrella"],
	"book_shelf": ["loft_shelf", "copper_beads"], "spice_shelf": ["loft_shelf", "calabashes"], "cloth_shelf": ["loft_shelf"], "jeweller": ["tusks", "copper_beads"], "goods_bales": ["kola_baskets", "pepper_and_cloth", "raffia_goods", "reed_mats"], "goods_jars": ["beer_pots", "milk_pots"], "pepper_store": ["salt_slabs", "pepper_and_cloth"], "saddlebags": ["goods_baskets", "pack_ox_load"],
	"incense": ["iron_lamp"], "temple_lamp": ["iron_lamp"], "quran_stand": ["writing_board"], "treadle_loom": ["strip_loom", "raffia_loom"], "pit_loom": ["strip_loom", "raffia_loom"], "tannur": ["three_stone_hearth"], "slippers": ["carver", "hide_stretching"], "hides_heap": ["hide_stretching"], "forge": ["smithy", "bronze_caster"], "coppersmith": ["copper_smith", "bronze_caster"],
	"joiner": ["carver"], "wheel_for_pots": ["coil_potter"], "oars": ["paddles"], "rope_coils": ["basket_maker"], "food_basket": ["food_baskets", "milk_baskets"], "bench_masonry": ["log_bench"], "mat_seat": ["hide_seat"]}


## Stage 2.71: and those of Dai Viet and Champa, who sit on mats by a low tray, sleep on a bed of planks and keep camphor-wood chests; with a few things more for the lands below the winds.
const EAST := {"tray_table": ["meal_tray"], "inlaid_table": ["meal_tray", "square_table"], "drinks_tray": ["meal_tray"], "floor_cloth": ["meal_tray", "footed_trays"], "carpet": ["floor_mat"], "kilim": ["floor_mat"], "reed_mat": ["floor_mat"], "serai_carpet": ["floor_mat"], "prayer_rug": ["floor_mat"], "mat_seat": ["floor_mat"],
	"cushion": ["floor_cushion"], "low_stool": ["stool"], "divan": ["meal_tray"], "floor_bed": ["plank_bed"], "floor_bed_blue": ["plank_bed", "platform_bed"], "strung_bed": ["plank_bed", "mat_bed"], "platform_bed": ["plank_bed"], "mat_bed": ["plank_bed"],
	"chest": ["camphor_chest"], "round_chest": ["wicker_trunk"], "wall_niche": ["zither"], "saddlebags": ["wicker_trunk"], "hides_heap": ["wicker_trunk"], "goods_jars": ["glazed_jars", "store_jars"], "store_jars": ["glazed_jars"], "goods_bales": ["rice_bales", "goods_silk"], "grain_sacks": ["rice_bales"], "rice_sacks": ["rice_bales"],
	"pepper_store": ["rice_bales", "goods_jars"], "frankincense": ["eaglewood"], "pot_shelf": ["dish_shelf"], "clay_stove": ["stove"], "cook_fire": ["stove"], "brazier": ["charcoal_brazier", "clay_lamp"], "candle_stand": ["paper_lamp", "oil_lamp"], "clay_lamp": ["oil_lamp"], "standing_lamp": ["paper_lamp"], "mosque_lamps": ["paper_lamp"],
	"ewer_basin": ["pails"], "water_pots": ["pails"], "quern": ["hand_mill", "grind_stone"], "mortar": ["rice_mortar"], "kitchen_board": ["small_stove"], "wall_cloth": ["writing_scroll"], "cloth_shelf": ["silk_shelf"], "spice_shelf": ["medicine_cabinet"], "scribe": ["book_shelf"], "jeweller": ["silversmith"], "goldsmith": ["silversmith"],
	"coppersmith": ["silversmith"], "slippers": ["lacquerer"], "pit_loom": ["treadle_loom"], "spindle": ["wheel_for_spinning", "backstrap_loom"], "lute": ["zither", "xylophone"], "kettle_drums": ["standing_drum", "gong_row"], "chess": ["go_board"], "sherbet_jars": ["wine_jars"], "toddy_jars": ["wine_jars"], "governors_cushions": ["mandarins_seat", "songket_dais"],
	"incense": ["incense_burner"], "temple_lamp": ["incense_burner", "oil_lamp"], "horsetail_standards": ["regalia", "banner"], "bench_masonry": ["stone_bench", "bench_street"], "quran_stand": ["book_shelf"], "offering_table": ["altar_table"], "wall_lantern": ["red_lantern"], "arms_rack": ["kris_wall"], "linga": ["cham_linga"], "ancestor_altar": ["ancestor_figures", "taotao", "offering_table", "offering_post", "spirit_house"]}


## Stage 2.73: and those of Korea, Japan, Ryukyu and the Ainu.
const FAR := ["joseon", "japan", "ryukyu", "ainu"]
const FAR_EAST := {"tray_table": ["soban", "meal_tray", "low_table", "hearth_seat"], "inlaid_table": ["low_table", "soban"], "drinks_tray": ["soban", "meal_tray", "low_table", "sake_offering"], "floor_cloth": ["low_table", "soban", "ireworu_mat"], "carpet": ["tatami", "patterned_mat"], "kilim": ["round_mat", "patterned_mat"],
	"reed_mat": ["tatami", "patterned_mat"], "serai_carpet": ["tatami", "patterned_mat"], "prayer_rug": ["round_mat", "patterned_mat"], "mat_seat": ["round_mat", "patterned_mat"], "cushion": ["floor_cushion", "silk_cushion"], "floor_cushion": ["silk_cushion", "round_mat", "patterned_mat"], "low_stool": ["floor_cushion"],
	"floor_bed": ["straw_bed", "quilts", "plank_bed"], "floor_bed_blue": ["quilts", "straw_bed", "plank_bed"], "strung_bed": ["straw_bed", "quilts", "plank_bed"], "platform_bed": ["kang", "straw_bed", "plank_bed"], "mat_bed": ["straw_bed", "quilts", "plank_bed"], "chest": ["karabitsu", "bandaji", "lacquer_tubs"],
	"round_chest": ["stacked_chest", "low_cabinet", "saranip_bags"], "wall_niche": ["low_cabinet", "stacked_chest", "swords_of_honour"], "saddlebags": ["saranip_bags"], "hides_heap": ["hide_frame"], "goods_jars": ["onggi_jars", "stoneware_jars", "awamori_jars"], "store_jars": ["onggi_jars", "stoneware_jars", "miso_barrels"],
	"goods_bales": ["ginseng_and_paper", "sulphur_and_shells", "copper_and_sulphur", "trade_furs"], "grain_sacks": ["millet_patch"], "pot_shelf": ["buncheong_shelf", "pots_herbs"], "clay_stove": ["kamado", "square_hearth"], "cook_fire": ["irori", "kamado", "square_hearth"], "brazier": ["tea_kettle", "shell_lamp"],
	"candle_stand": ["white_lantern", "shell_lamp"], "clay_lamp": ["shell_lamp"], "standing_lamp": ["shell_lamp"], "wall_lantern": ["white_lantern"], "ewer_basin": ["water_basin", "bark_pails"], "water_pots": ["bark_pails"], "water_jars": ["bark_pails"], "wall_cloth": ["gold_screen", "moonshine_screen", "shoji_screen"],
	"counter": ["barter_mat"], "scribe": ["barter_mat", "scholars_desk", "low_cabinet", "counter"], "treadle_loom": ["attus_loom"], "pit_loom": ["attus_loom", "banana_cloth"], "spindle": ["banana_fibre"], "lute": ["biwa", "sanshin", "tonkori"], "kettle_drums": ["festival_drum", "janggu"], "sherbet_jars": ["awamori_jars", "drinking_tubs"], "toddy_jars": ["awamori_jars", "drinking_tubs"],
	"governors_cushions": ["lords_dais", "governors_dais", "elders_mat"], "incense": ["inau_altar"], "horsetail_standards": ["war_banner"], "offering_table": ["sake_offering"], "arms_rack": ["sword_stand", "bows_quivers"], "recurved_bows": ["armour_stand"], "pegs_kitchen": ["drying_loft"], "food_basket": ["saranip_bags"], "basket_store": ["saranip_bags"],
	"joiner": ["carver"], "slippers": ["carver"], "coppersmith": ["carver"], "wheel_for_pots": ["carver"]}


## Stage 2.74: and those of the Americas, from the Mexica to Tierra del Fuego.
const NEW_WORLD := ["mexico", "maya", "taino", "tierrafirme", "brazil", "manteno", "andes", "chango", "mapuche", "patagonia", "algonquian", "iroquois", "florida", "chumash", "nwcoast", "tonga", "fiji", "polynesia", "hawaii", "rapanui", "maori", "micronesia", "melanesia"]          # (and since Stage 2.77 those of North America and the Pacific)
const AMERICA := {"tray_table": ["meal_mat", "meal_cloth", "meal_place"], "inlaid_table": ["meal_mat", "meal_cloth", "meal_place"], "drinks_tray": ["meal_mat", "meal_cloth", "meal_place"], "floor_cloth": ["meal_cloth", "meal_mat", "meal_place"], "divan": ["meal_mat", "meal_cloth", "meal_place"],
	"carpet": ["petate", "woven_rug", "mat", "hide_seat"], "kilim": ["petate", "hide_seat", "mat"], "reed_mat": ["petate", "mat", "hide_seat"], "serai_carpet": ["petate", "woven_rug", "hide_seat", "mat"], "prayer_rug": ["petate", "mat", "hide_seat"], "mat_seat": ["petate", "mat", "hide_seat"],
	"cushion": ["low_stool", "carved_stool", "log_stool", "tiana", "mat", "hide_seat"], "floor_cushion": ["low_stool", "carved_stool", "log_stool", "mat", "hide_seat"], "low_stool": ["carved_stool", "log_stool", "tiana"],
	"floor_bed": ["hammock", "sapling_bed", "cane_bed", "hide_bed"], "floor_bed_blue": ["hammock_striped", "blanket_bed", "hammock", "sapling_bed", "cane_bed", "hide_bed"], "strung_bed": ["hammock", "sapling_bed", "cane_bed", "hide_bed"],
	"counter": ["mat_cacao", "mat_goods", "mat_cloth", "mat_barter"], "scribe": ["codex", "bark_books", "quipu", "mat_goods", "mat_cloth", "mat_barter"], "chest": ["petlacalli", "baskets", "hung_bags"], "round_chest": ["baskets", "hung_bags"], "basket_store": ["baskets", "hung_bags"], "wall_niche": ["arms_rack"],
	"pot_shelf": ["painted_vases", "black_ware", "metawe", "bark_buckets", "store_jars", "baskets"], "water_jars": ["bark_buckets", "water_skins"], "quern": ["metate", "batan", "flying_metate", "grater", "manioc_grater", "cooking_stones"], "mortar": ["molcajete", "batan", "grater", "metate"], "grain_mortar": ["metate", "batan", "cassava_press", "manioc_press"],
	"food_basket": ["food_baskets"], "grain_sacks": ["store_jars", "pine_nuts", "food_baskets"], "ewer_basin": ["water_jars", "bark_buckets", "water_skins"], "clay_lamp": ["pine_torch"], "oil_lamp": ["clay_lamp", "pine_torch"], "candle_stand": ["pine_torch"], "standing_lamp": ["pine_torch"], "brazier": ["copal_burner", "clay_lamp", "pine_torch"],
	"kitchen_board": ["comal", "buren", "griddle", "flour_griddle", "guinea_pigs", "cooking_stones"], "clay_stove": ["three_stone_hearth", "hearth_ruka", "hearth", "cook_fire"], "wall_cloth": ["feather_shield", "cotton_belt", "royal_cloth", "poncho_wall", "painted_robes", "tumbaga_ornaments", "feather_cloak", "stucco_mask", "hung_bags", "house_pegs"],
	"pegs_house": ["house_pegs", "hung_bags"], "pegs_kitchen": ["kitchen_pegs", "hung_bags", "house_pegs"], "wall_lantern": ["rattles_flutes", "house_pegs", "hung_bags"], "sherbet_jars": ["pulque_jars", "corn_drink", "chicha_jars", "cauim_jars", "chicha_gourds", "metawe", "store_jars", "bark_buckets"], "lute": ["rattles_flutes"],
	"kettle_drums": ["huehuetl", "kultrun", "drum"], "chess": ["stick_dice"], "governors_cushions": ["jaguar_throne", "lords_bench", "duho", "mamas_seat", "elders_hammock_place", "stone_seat", "chief_seat"], "arms_rack": ["star_clubs", "harpoons"], "recurved_bows": ["macuahuitl", "ibirapema", "bolas"],
	"horsetail_standards": ["feather_shield", "gold_disc", "tumbaga_ornaments", "ibirapema", "cotton_belt"], "book_shelf": ["codex", "bark_books", "quipu", "baskets"], "spice_shelf": ["herb_pots", "herb_baskets"], "cloth_shelf": ["tribute", "baskets"], "jeweller": ["goldsmith", "shell_beads", "copper_smith"],
	"goods_bales": ["tribute", "cotton_and_parrots", "salt_and_honey", "pearls_and_salt", "spondylus_heaps", "spondylus", "llama_loads", "seaweed_bundles", "dried_conger", "brazilwood"], "goods_jars": ["store_jars", "metawe", "bark_buckets"], "pepper_store": ["salt_and_honey", "pearls_and_salt", "tribute", "spondylus", "brazilwood", "baskets"],
	"saddlebags": ["baskets", "hung_bags"], "incense": ["copal_burner", "incense_stand", "pine_torch"], "temple_lamp": ["pine_torch", "clay_lamp"], "treadle_loom": ["backstrap_loom", "witral_loom", "sail_loom", "spindle"], "pit_loom": ["backstrap_loom", "witral_loom", "sail_loom", "spindle", "basket_maker"],
	"tannur": ["comal", "buren", "griddle", "flour_griddle", "clay_stove", "three_stone_hearth", "cook_fire", "hearth"], "slippers": ["featherwork", "carver"], "hides_heap": ["guanaco_frame", "baskets"], "forge": ["goldsmith", "copper_smith", "copper_hooks", "stone_knapper"], "coppersmith": ["copper_smith", "goldsmith", "stone_knapper"], "joiner": ["carver"],
	"wheel_for_pots": ["coil_potter"], "oars": ["paddles", "double_paddles"], "rope_coils": ["basket_maker"], "bench_masonry": ["log_bench"], "quran_stand": ["codex", "bark_books"], "offering_table": ["copal_burner"],
	"ancestor_altar": ["stone_god", "censer_figure", "huaca_stone", "emerald_shrine", "zemi_wood", "zemi_stone", "maraca_shrine", "urns", "hain_masks", "red_ochre"]}


## Stages 2.77 to 2.79: and those of North America and of the Pacific.
const ISLES := {"tray_table": ["feast_dish", "food_mat"], "inlaid_table": ["food_mat", "kava_bowl", "yaqona_bowl", "awa_bowl"], "drinks_tray": ["kava_bowl", "yaqona_bowl", "awa_bowl", "sakau_stone", "black_drink", "drinking_baskets", "berry_drink", "drink_gourds", "food_mat"], "floor_cloth": ["food_mat", "feast_dish"], "divan": ["food_mat"],
	"carpet": ["patterned_mat", "cedar_mat", "hide_robe", "flax_mat", "reed_mat", "mat"], "kilim": ["hide_robe", "cedar_mat", "patterned_mat", "flax_mat", "reed_mat", "mat"], "reed_mat": ["flax_mat", "mat"], "serai_carpet": ["patterned_mat", "cedar_mat", "hide_robe", "flax_mat"], "prayer_rug": ["flax_mat"],
	"mat_seat": ["log_seat", "flax_mat", "mat"], "cushion": ["log_seat", "mat", "flax_mat", "reed_mat"], "floor_cushion": ["log_seat", "carved_stool", "mat", "flax_mat", "reed_mat"], "low_stool": ["log_seat", "carved_stool", "chiefs_stool", "mat"],
	"floor_bed": ["platform_bed", "bough_bed", "raised_bed", "plank_bed", "mat_bed", "fern_bed", "reed_bed"], "floor_bed_blue": ["platform_bed", "bark_bench", "raised_bed", "plank_bed", "mat_bed", "fern_bed", "reed_bed"], "strung_bed": ["mat_bed", "platform_bed", "raised_bed", "plank_bed", "fern_bed", "reed_bed"],
	"platform_bed": ["raised_bed", "plank_bed", "mat_bed", "fern_bed", "reed_bed"], "mat_bed": ["platform_bed", "raised_bed", "plank_bed", "fern_bed", "reed_bed"], "counter": ["barter_mat", "exchange_mat", "trade_shade"], "scribe": ["barter_mat", "exchange_mat"],
	"chest": ["birch_boxes", "bark_barrels", "bentwood_box", "plain_boxes", "carved_box", "treasure_box", "splint_baskets", "lidded_baskets", "seed_baskets", "kumara_baskets"], "round_chest": ["bark_barrels", "splint_baskets", "coiled_baskets", "lidded_baskets", "hung_baskets", "plain_boxes"],
	"basket_store": ["splint_baskets", "coiled_baskets", "seed_baskets", "lidded_baskets", "hung_baskets", "kumara_baskets"], "wall_niche": ["arms_rack", "clubs_and_spears", "obsidian_spears", "taiaha_rack", "headrests"], "pot_shelf": ["bark_buckets", "steatite_ollas", "wooden_bowls", "cooking_pots", "plain_boxes", "gourds_of_water"],
	"water_jars": ["water_pots", "pitched_bottles", "water_box", "gourds_of_water", "coconut_bottles"], "water_pots": ["pitched_bottles", "water_box", "gourds_of_water", "coconut_bottles"], "quern": ["corn_mortar", "acorn_mortar", "berry_mortar", "pounding_board", "poi_board", "fern_root_pounder", "rice_mortar", "coconut_grater"],
	"mortar": ["corn_mortar", "acorn_mortar", "berry_mortar", "pounding_board", "popoi_pounders", "coconut_grater", "betel_mortar"], "grain_mortar": ["corn_mortar", "acorn_mortar", "rice_mortar", "pounding_board", "fern_root_pounder"], "grain_sacks": ["corn_braids", "seed_baskets", "kumara_baskets", "food_baskets"],
	"ewer_basin": ["bark_buckets", "pitched_bottles", "water_box", "gourds_of_water"], "clay_lamp": ["shell_lamp", "stone_lamp", "candlenut_torch", "oil_lamp"], "oil_lamp": ["shell_lamp", "stone_lamp", "candlenut_torch"], "candle_stand": ["candlenut_torch", "stone_lamp"], "standing_lamp": ["candlenut_torch", "stone_lamp"],
	"brazier": ["fire", "hearth", "stone_lamp"], "kitchen_board": ["pot_on_fire", "stone_boiling", "pounding_board", "poi_board", "coconut_grater"], "clay_stove": ["pot_on_fire", "fire", "stone_boiling", "hearth"], "cook_fire": ["fire", "hearth"],
	"wall_cloth": ["masi_hanging", "ngatu_hanging", "kapa_hanging", "tapa_white", "cloak", "painted_screen", "feather_cloak", "key_masks", "false_face_masks", "masks", "gulf_boards", "massim_board", "carved_panel", "snowshoes", "shields", "wall_house"], "pegs_house": ["wall_house"],
	"pegs_kitchen": ["food_hook_rack", "store_loft", "wall_house"], "wall_lantern": ["rattles", "flutes", "nose_flutes", "food_hook_rack"],
	"sherbet_jars": ["kava_bowl", "yaqona_bowl", "awa_bowl", "sakau_stone", "black_drink", "drinking_baskets", "berry_drink", "maple_water", "maple_sap", "drink_gourds", "coconut_bottles", "gourds_of_water"], "lute": ["rattles", "flutes", "nose_flutes"],
	"kettle_drums": ["water_drum", "log_drum", "slit_drum", "sharkskin_drum", "gourd_drums", "kundu_drums", "lali_drums", "gong_board"], "chess": ["stick_game", "string_game", "konane_board"],
	"governors_cushions": ["sachem_mats", "sachem_seat", "chiefs_bench", "chiefs_mat", "chiefs_seat", "chiefs_backrest", "chiefs_mats", "chiefs_place", "fare_seat", "chiefs_platform"], "arms_rack": ["clubs_and_spears", "obsidian_spears", "taiaha_rack"],
	"recurved_bows": ["throwing_sticks", "throwing_clubs", "slingstones", "whaling_gear", "clubs_and_spears"], "horsetail_standards": ["wampum_and_furs", "pipe_and_strings", "copper_shield", "kahili", "fly_whisks", "feather_girdle", "feather_hats", "tabua", "shields", "taiaha_rack"],
	"book_shelf": ["plain_boxes", "carved_box", "splint_baskets", "stick_chart", "lidded_baskets"], "spice_shelf": ["herb_baskets", "hung_baskets"], "cloth_shelf": ["heaped_mats", "ngatu_rolls", "kie_mats", "cord_and_mats", "splint_baskets"], "jeweller": ["shell_beads", "bead_money", "shell_money", "fishhooks", "greenstone"],
	"goods_bales": ["furs", "wampum_and_furs", "corn_goods", "pearls_and_skins", "grease_boxes", "bead_money", "heaped_mats", "whale_teeth", "pearl_shell_heap", "turtle_shells", "salt_drying", "preserved_birds", "shell_money"],
	"goods_jars": ["bark_buckets", "bark_barrels", "steatite_ollas", "grease_boxes", "water_jars", "cooking_pots", "gourds_of_water", "glazed_jars"], "pepper_store": ["furs", "food_baskets"], "saddlebags": ["hung_baskets", "splint_baskets"], "incense": ["medicine_bundle", "rattles", "candlenut_torch", "stone_lamp"],
	"temple_lamp": ["candlenut_torch", "stone_lamp", "shell_lamp"], "treadle_loom": ["backstrap_loom", "cedar_weaving", "flax_weaving", "mat_weaving", "barkcloth_beating", "tapa_beating", "cord_and_mats", "basket_maker", "basket_weaving"],
	"pit_loom": ["backstrap_loom", "cedar_weaving", "flax_weaving", "barkcloth_beating", "tapa_beating", "mat_weaving", "cord_and_mats"], "spindle": ["cord_twisting", "cord_and_mats", "mat_weaving", "basket_weaving"], "tannur": ["pot_on_fire", "stone_boiling", "earth_oven", "fire"], "slippers": ["hide_frame", "carver"],
	"hides_heap": ["hide_frame", "furs"], "forge": ["knapper", "adze_grinding", "fishhooks"], "coppersmith": ["knapper", "adze_grinding"], "wheel_for_pots": ["coil_potter", "basket_maker", "basket_weaving", "carver"], "rope_coils": ["cord_and_mats", "cord_twisting"], "grain_store": ["store_loft"], "offering_table": ["medicine_bundle"],
	"ancestor_altar": ["medicine_bundle", "manitou_stone", "ancestor_figures", "shrine_poles", "sacred_stones", "spirit_strip", "god_images", "tiki", "feathered_god", "moai_kavakava", "tuahu_stones", "ancestor_shrine", "tree_fern_figure"]}


func _one_of(names: Array) -> String:
	var l: Array = names.map(func(n: String) -> String: return _has([n])).filter(func(n: String) -> bool: return n != "")
	return l[rng.randi() % l.size()] if not l.is_empty() else ""


## It is put where such a thing goes: against a wall, on it, in a corner. Whether there was room.
func _set_down(name: String, walls := [0, 1, 2, 3]) -> bool:
	if name == "": return false
	match String(piece(name).kind):
		"wall", "hang": return not wall_piece(name, walls).is_empty()
		"free": return _corner(name)
		"rug": _rug(name); return true
	return false


func _several(list: Array, n: int) -> void:
	var l := list.duplicate()
	while n > 0 and not l.is_empty(): if _set_down(_has([l.pop_at(rng.randi() % l.size())])): n -= 1


## A carpet with a low table on it, and cushions round that for two or four. Whether there was room.
func sit_round(most := 4, bare := false) -> bool:
	var low := _one_of(["tray_table", "inlaid_table", "drinks_tray", "floor_cloth", "tray_table"])
	if low == "": return false
	var out_: float = maxf(float(piece(low).w), float(piece(low).d)) * 0.5 + 0.50
	if String(piece(low).kind) == "rug": out_ = 0.86
	var far := maxf(1.22, out_ + 0.36)                                  # (Stage 2.68: as far as the cushions reach)
	var by := maxf(0.62, float(piece(low).d) * 0.5 + 0.06)
	for t in 60:
		var n := most if t < 30 else 2
		if t == 45 and minf(_x1 - _x0, _z1 - _z0) < 4.2: far = minf(far, 1.22); by = 0.62          # (in a hut one sits closer)
		var tr := rng.randf() < 0.5
		var h := Vector2(far, far) if n > 2 else (Vector2(by, far) if tr else Vector2(far, by))
		if _x1 - _x0 < h.x * 2.0 or _z1 - _z0 < h.y * 2.0: continue
		var c := Vector2(rng.randf_range(_x0 + h.x, _x1 - h.x), rng.randf_range(_z0 + h.y, _z1 - h.y))
		var r := Rect2(c - h, h * 2.0)
		if not _clear(r): continue
		_taken.append(r)
		if not bare: _put(_one_of(["carpet", "kilim", "reed_mat", "berber_rug", "carpet"]), c.x, c.y, PI / 2 if tr else 0.0)
		_put(low, c.x, c.y, 0.0, 0.018)
		for k in 4:
			var u: Vector2 = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)][k]
			if n == 2 and (absf(u.x) > 0.5) == tr: continue
			_cushion(c + u * out_, -u)
		return true
	return false


func _cushion(q: Vector2, face: Vector2) -> void:
	var name := _one_of(["cushion", "floor_cushion", "cushion"])
	var yaw := atan2(face.x, face.y)
	_put(name, q.x, q.y, yaw, 0.02)
	out.seats.append({"pos": Vector3(q.x, _y + float(piece(name).h) + 0.005, q.y), "yaw": atan2(-face.x, -face.y), "pose": "sit", "how": "floor"})


## A divan along a wall, and those who sit on it, their feet drawn up.
func divan(walls := [0, 1, 2, 3], name := "") -> bool:
	if name == "": name = _has(["divan"])
	if name == "": return false
	if String(piece(name).kind) != "wall": return sit_round([2, 4][rng.randi() % 2])          # (Stage 2.65: no divan here: mats round a meal, or betel)
	var at := wall_piece(name, walls, 40)
	if at.is_empty(): return false
	var into := Vector2(sin(at[1]), cos(at[1]))
	var along := Vector2(into.y, -into.x)
	for v: Array in piece(name).get("seats", []):
		var q: Vector2 = at[0] + along * float(v[0]) - into * float(v[1])
		out.seats.append({"pos": Vector3(q.x, _y + float(v[2]), q.y), "yaw": atan2(-into.x, -into.y), "pose": "sit", "how": "floor"})
	var free: Vector2 = at[0] + into * (float(piece(name).d) + 0.35)              # (room to come to it)
	_take(free.x - 0.4, free.x + 0.4, free.y - 0.35, free.y + 0.35)
	return true


func _host_beds(top: int) -> void:          # (Stage 2.65: where a tavern or an inn has no upper floor: for its two keepers, and one to let)
	if top == 0: for k in 3: bed(["bed_wool", "bed", "bed_wool"][k])


func _floor_beds(n: int) -> void:
	for k in n:
		if not bed(_one_of(["floor_bed", "floor_bed_blue", "strung_bed", "floor_bed"])) and things.culture in NEW_WORLD: _bed_along()
	if things.culture in NEW_WORLD and _z1 - _z0 > 12.0: for k in int((_z1 - _z0) / 3.0): _bed_along()          # (many families under one roof)


## Stage 2.77: in a longhouse, or under any roof that comes down low at the sides, one sleeps along the wall: on the benches that are built in there, or on a bed put lengthwise.
func _bed_along() -> bool:
	var name := _one_of(["floor_bed", "floor_bed_blue"])
	if name == "" or piece(name).kind != "wall": return false
	var w := minf(float(piece(name).w), 1.05)
	var l := float(piece(name).d)
	if _z1 - _z0 < l + 0.5 and _x1 - _x0 > l + 0.3:          # (long and very shallow: along the back)
		for t in 40:
			var x := rng.randf_range(_x0 + 0.1, _x1 - l - 0.1)
			var z := _z0 + w * 0.5 + 0.02
			var r := Rect2(x, z - w * 0.5, l, w)
			if _taken.any(func(q: Rect2) -> bool: return q.intersects(r)): continue
			_put(name, x, z, PI / 2)
			out.beds.append({"pos": Vector3(x + minf(2.01, l - 0.05), _y + (float(piece(name).lie[1]) if piece(name).has("lie") else 0.3), z), "yaw": PI / 2, "pose": "sleep", "w": minf(w, 0.9), "cover": name})
			return true
		return false
	for t in 40:
		var sg := -1.0 if rng.randf() < 0.5 else 1.0
		var side := absf(_x0 if sg < 0 else _x1)
		var x := sg * (side - w * 0.5)
		var z := rng.randf_range(_z0 + 0.1, _z1 - l - 0.1)
		var r := Rect2(x - w * 0.5, z, w, l)
		if _z1 - _z0 < l + 0.3 or _taken.any(func(q: Rect2) -> bool: return q.intersects(r)): continue
		var on := 0.0
		var stands := false
		for q: Array in _blocks:
			if not r.grow(-0.1).intersects(Rect2(float(q[0]), float(q[1]), float(q[2]) - float(q[0]), float(q[3]) - float(q[1]))): continue
			if float(q[5]) > 0.25 and float(q[5]) < 0.7: on = maxf(on, float(q[5]))
			elif float(q[4]) < 0.7: stands = true
		if stands: continue
		if on == 0.0: _put(name, x, z, 0.0)
		else: _taken.append(r)
		out.beds.append({"pos": Vector3(x, _y + (on + 0.02 if on > 0.0 else float(piece(name).lie[1]) if piece(name).has("lie") else 0.3), z + minf(2.01, l - 0.05)), "yaw": 0.0, "pose": "sleep", "w": minf(w, 0.9), "cover": name})
		return true
	return false


## Large rooms want more in them than one carpet: more company, and carpets where nobody sits.
func _more_of_it() -> void:
	var n := int(((_x1 - _x0) * (_z1 - _z0) - 14.0) / 11.0)
	for k in clampi(n, 0, 7):
		match k % 4:
			0: if not sit_round(4): divan()
			1: divan(); _set_down(_one_of(["candle_stand", "brazier", "chest", "round_chest"]))
			2: _set_down(_one_of(["wall_cloth", "wall_lantern", "lattice_screen"])); _loose_rug()
			3: _set_down(_one_of(["round_chest", "goods_jars", "ewer_basin", "basket_store"])); sit_round(2)


## A carpet where there is nothing else.
func _loose_rug() -> void:
	var name := _one_of(["carpet", "kilim", "serai_carpet", "berber_rug", "carpet"])
	if name == "": return
	var h := Vector2(float(piece(name).w), float(piece(name).d)) * 0.5
	for t in 30:
		var q := Vector2(rng.randf_range(_x0 + h.x, _x1 - h.x), rng.randf_range(_z0 + h.y, _z1 - h.y)) if _x1 - _x0 > h.x * 2.0 and _z1 - _z0 > h.y * 2.0 else Vector2.INF
		if q == Vector2.INF: return
		var r := Rect2(q - h, h * 2.0)
		if out.items.any(func(e: Array) -> bool: return absf(e[1].y - _y) < 0.1 and String(piece(e[0]).kind if e[0] != "chain" else "") == "rug" and r.grow(0.9).has_point(Vector2(e[1].x, e[1].z))) or not _clear(r): continue
		_put(name, q.x, q.y, 0.0)
		return


func _by_the_counter() -> void: _counter(_has(["counter"]))


## Stage 2.67: a round hut of one room: a bed at either side, the way in between them, and at the back the water pot, or the fire where there is room for one.
func _hut() -> void:
	_open(0)
	var ri: float = float(m.round) - 0.30
	var name := _one_of(["floor_bed", "floor_bed_blue", "strung_bed", "strung_bed"])
	if name == "": return
	var p := piece(name)
	var w := float(p.w)
	var l := float(p.d)
	var x := sqrt(maxf(0.0, ri * ri - l * l * 0.26)) - w * 0.5
	if p.kind == "free":                                             # (Stage 2.74: hammocks, at either side of the way in)
		x = minf(sqrt(maxf(0.0, ri * ri - w * w * 0.25)) - l * 0.5, ri - 0.75)
		for sg: float in ([-1.0, 1.0] if x - l * 0.5 > 0.3 else [-1.0]):
			_put(name, sg * maxf(x, 0.6), -0.1, PI / 2)
			_lie_in(name, Vector2(sg * maxf(x, 0.6), -0.1), Vector2(0, 1))
		_put(_one_of(["water_jars", "chest", "basket_store"]), 0.0, -ri + 0.12, 0.0)
		_mark("spots", 0.0, 0.35, Vector2(0, -1))
		return
	for sg: float in ([-1.0, 1.0] if x - w * 0.5 > 0.28 else [-1.0]):
		_put(name, sg * x, -l * 0.5 if p.kind == "wall" else 0.0, 0.0)
		out.beds.append({"pos": Vector3(sg * x, _y + (float(p.lie[1]) if p.has("lie") else 0.3), -l * 0.5 + minf(2.01, l - 0.05)), "yaw": 0.0, "pose": "sleep", "w": w, "cover": name})
	var pot := _one_of(["water_jars", "ewer_basin"])
	if ri > 2.15:
		_put(_has(KITCHEN), 0.0, -ri + 0.75, 0.0)
		if ri > 2.5: _put(_one_of(["chest", "basket_store", "goods_jars"]), 0.0, -ri + 0.12, 0.0)
	elif pot != "" and float(piece(pot).w) < 0.8: _put(pot, 0.0, -ri + 0.12 + (0.0 if piece(pot).kind == "wall" else float(piece(pot).d) * 0.5), 0.0)
	_mark("spots", 0.0, 0.35, Vector2(0, -1))


## Stage 2.74: where there is no room for a meal laid out: two sit on the ground, wherever nothing else is.
func _on_the_ground() -> void:
	_y = m.levels[0]
	var n := 0
	for t in 120:
		if n >= 2: return
		var q := Vector2(rng.randf_range(_x0 + 0.38, _x1 - 0.38), rng.randf_range(_z0 + 0.4, _z1 - 0.38))
		if t < 90 and not _clear(Rect2(q - Vector2(0.34, 0.34), Vector2(0.68, 0.68))) or t >= 90 and out.items.any(func(it: Array) -> bool: return it[0] != "chain" and _box(it).grow(0.12).has_point(Vector3(q.x, _y + 0.1, q.y))): continue
		if out.seats.any(func(v: Dictionary) -> bool: return Vector2(v.pos.x, v.pos.z).distance_to(q) < 0.7): continue
		var to := Vector2((_x0 + _x1) * 0.5, (_z0 + _z1) * 0.5) - q
		if to.length() < 0.2: to = Vector2(0, 1)
		_taken.append(Rect2(q - Vector2(0.3, 0.3), Vector2(0.6, 0.6)))
		out.seats.append({"pos": Vector3(q.x, _y + 0.03, q.y), "yaw": atan2(-to.x, -to.y), "pose": "sit", "how": "floor"})
		n += 1


## The cattle of the village, behind thorns.
func _kraal() -> void:
	_open(0)
	_take(-1.4, 1.4, _z1 - 2.5, _z1)
	for k in 9: floor_piece(TownThings.PRE + things.culture + (":cattle" if k < 5 else ":fat_tailed_sheep"), 0.5, 40, true)
	spots(2)


## A roof with nothing under it but company: the meeting platform, the common hearth.
func _open_place() -> void:
	_open(0)
	if (_x1 - _x0) < 5.0: _corner(_has(["clay_stove"]))
	else: _take(0.6, 2.4, -2.5, -0.8)                                # (the trunk of the tree it stands under)
	for k in 3: sit_round(4)
	spots(2)


func _floor_house(b: Dictionary) -> void:
	var top: int = (m.levels as Array).size() - 1
	var more: Array = m.get("rooms", [])
	_open(0)
	if m.has("open") and m.has("doorless") and not m.has("lived") and (things.culture in ["guinea", "benin", "kongo", "khoikhoi"] and not String(b.type).ends_with("_Tent") or things.culture in NEW_WORLD and b.role in ["", "Market"]):          # (Stage 2.67: a roof on posts: one works there and sleeps at home)
		for n: String in (["pit_loom", "spindle", "basket_store"] if String(b.type).contains("Weav") or String(b.type).contains("Loom") else ["wheel_for_pots", "goods_jars", "basket_store"] if String(b.type).contains("Pottery") else ["forge", "coppersmith", "basket_store"] if String(b.type).contains("Goldsmith") else (["forge", "water_jars"] if String(b.type).contains("Smith") else ["counter", "food_basket", "goods_jars"])): _set_down(_has([n]))
		if b.role == "Market" or b.trade != "": spots(2, "work")
		sit_round(2)
		return
	var big := int(((_x1 - _x0) * (_z1 - _z0) - 24.0) / 8.0)
	match String(b.role):
		"Tavern":
			_by_the_counter(); if top == 0 and more.is_empty(): _floor_beds(3)
			_set_down(_has(["sherbet_jars"])); _set_down(_has(KITCHEN))
			_request_board()
			sit_round(4); sit_round(4); divan(); sit_round(4); divan(); sit_round(2)
			_several(["lute", "kettle_drums", "chess", "brazier", "wall_lantern", "wall_cloth"], 4); spots(3, "serve")
		"Inn":
			_by_the_counter(); if top == 0 and more.is_empty(): _floor_beds(3)
			_set_down(_has(KITCHEN)); sit_round(4); divan(); sit_round(4); divan(); _several(["chest", "water_jars", "brazier", "saddlebags", "wall_lantern", "wall_cloth"], 4)
		"Outfitter":
			_by_the_counter(); for n in ["cloth_shelf", "slippers", "cloth_shelf", "chest", "goods_bales", "wall_cloth", "wall_lantern"]: _set_down(_has([n]))
		"Apothecary":
			_by_the_counter(); for n in ["spice_shelf", "spice_shelf", "book_shelf", "mortar", "water_jars", "goods_jars", "pegs_kitchen", "wall_lantern"]: _set_down(_has([n]))
		"Bank":
			_counter(_has(["scribe"])); divan(); for n in ["chest", "chest", "book_shelf", "wall_cloth", "jeweller", "brazier"]: _set_down(_has([n])); 
			sit_round(4)
		"Guild":
			_by_the_counter(); _set_down(_has(["scribe"])); _work_at("scribe"); divan(); for n in ["goods_bales", "pepper_store", "book_shelf", "goods_jars", "grain_sacks", "chest", "frankincense", "goods_bales", "wall_cloth", "wall_lantern"]: _set_down(_has([n]))
			spots(1, "work")
		"Council":
			_counter(_has(["scribe"])); divan([2, 1, 3], _has(["governors_cushions", "takht"])); for k in 3: divan()
			for n in ["wall_cloth", "wall_cloth", "horsetail_standards", "arms_rack", "book_shelf", "candle_stand", "brazier"]: _set_down(_has([n]))
			_rug(_has(["serai_carpet", "carpet"])); _rug(_has(["carpet"])); spots(2, "work")
		"Hospital":
			_by_the_counter(); _floor_beds(6); for n in ["spice_shelf", "water_jars", "ewer_basin", "mortar", "ewer_basin", "chest", "wall_lantern", "brazier"]: _set_down(_has([n]))
			spots(2, "work")
		"Chartmaker":
			_counter(_has(["scribe"])); for n in ["book_shelf", "book_shelf", "chest", "wall_cloth", "wall_lantern"]: _set_down(_has([n]))
			sit_round(4)
		"Castle":
			divan([2, 1, 3], _has(["governors_cushions", "takht"])); for n in ["arms_rack", "arms_rack", "recurved_bows", "gun", "stone_balls", "chest", "wall_cloth", "brazier"]: _set_down(_has([n]))
			sit_round(4); divan(); spots(2)
		_:
			if b.trade != "":
				var l: Array = FLOOR_TRADE[b.trade]
				var first := _has(l)
				var at := wall_piece(first, [1, 2, 3], 40) if piece(first).kind == "wall" else floor_piece(first, 0.75, 60)
				if not at.is_empty() and piece(first).kind == "wall": _stand_by(at, piece(last_))
				elif not at.is_empty():
					var q: Vector2 = at[0] + Vector2(0, float(piece(first).d) * 0.5 + 0.35)
					_take(q.x - 0.45, q.x + 0.45, q.y - 0.3, q.y + 0.5); _mark("work", q.x, q.y, Vector2(0, -1), "work")
				if top == 0 and more.is_empty(): _floor_beds(2)
				_several(l.slice(1), l.size() - 1)
				if more.is_empty(): sit_round(4)
				_several(HOUSE_THINGS, 2 + big)
			else:
				if not more.is_empty():                                       # (a house round a court: the best room is the one opposite the gate)
					divan(); sit_round(4); _several(["chest", "round_chest", "wall_niche", "book_shelf", "lute", "chess", "brazier"], 2 + maxi(0, big)); _set_down(_has(["wall_cloth"]))
				else:
					_set_down(_has(KITCHEN)); if top == 0: _floor_beds(rng.randi_range(2, 3))
					sit_round(4)
					if big > 1: divan()
					_several(HOUSE_THINGS, rng.randi_range(3, 5) + maxi(0, big))
			for k in rng.randi_range(1, 2): _set_down(_one_of(HOUSE_WALLS))
	if b.role in ["Tavern", "Inn", "Bank", "Guild", "Council", "Castle", "Chartmaker"] or b.role == "" and big > 2: _more_of_it()
	spots(2)
	for i in more.size(): _wing(b, more[i], i)
	for lv in range(1, top + 1):
		_open(lv)
		if b.role == "Inn": _floor_beds(4); _several(["chest", "ewer_basin", "saddlebags", "wall_lantern", "round_chest"], 3)
		else:
			_floor_beds(rng.randi_range(2, 3) if b.role != "Tavern" else 4); if rng.randf() < 0.5: sit_round(2)
			_several(["chest", "round_chest", "ewer_basin", "wall_niche", "basket_store", "spindle", "cloth_shelf", "cradle"], rng.randi_range(2, 4)); _set_down(_one_of(["wall_cloth", "pegs_house"]))
			_loose_rug(); _loose_rug()
		spots(1)


## One of the other wings about a court, gone into from there: [x0, y0, x1, y1, which way its door is ("gate": the way in goes through it), how far from the middle].
func _wing(b: Dictionary, w: Array, i: int) -> void:
	var z0 := -float(w[3])
	var z1 := -float(w[1])
	var doors: Array = []
	if w[4] == "gate":
		var g: float = float(m.door[1]) * 0.5 + 0.35
		doors.append(Rect2(-g, z0, g * 2.0, z1 - z0))
	else:
		var mid := (z0 + z1) * 0.5
		for sg: float in ([-1.0, 1.0] if float(w[5]) > 0.05 else [1.0]): doors.append(Rect2(float(w[2]) - 0.95 if w[4] == "r" else float(w[0]), mid + sg * float(w[5]) - 0.75, 0.95, 1.5))
	var was := m.stairs as Array
	m = m.merged({"stairs": []}, true)
	_room(0, w[0], w[2], z0, z1, doors)
	m = m.merged({"stairs": was}, true)
	match String(b.role):
		"Inn":
			if w[4] == "gate": _several(["saddlebags", "goods_bales", "goods_jars", "saddle", "grain_sacks", "goods_bales", "water_jars", "wall_lantern"], 6)
			elif i == 1: sit_round(4); sit_round(4); divan(); _several(["brazier", "chess", "lute", "wall_cloth"], 2)
			else: _floor_beds(4); _several(["chest", "ewer_basin", "saddlebags"], 2)
		"Guild", "Bank": _several(["goods_bales", "pepper_store", "goods_jars", "grain_sacks", "chest", "round_chest", "frankincense", "sugar_loaves", "goods_bales", "chest"], 7); (_several(["scribe"], 1) if w[4] != "gate" else null)
		"Council", "Castle":
			if w[4] == "gate": _several(["arms_rack", "arms_rack", "stone_balls", "gun", "bench_masonry", "wall_lantern"], 5); _mark("work", float(m.door[1]) * 0.5 + 0.7, z1 - 0.7, Vector2(-1, 0), "stand"); out.work[-1]["title"] = "Watchman"
			elif i == 1: divan(); divan(); _several(["book_shelf", "scribe", "chest", "brazier", "wall_cloth"], 4)
			else: _floor_beds(4); _several(["arms_rack", "chest", "ewer_basin"], 3)
		"Hospital":
			if w[4] == "gate": divan(); _several(["water_jars", "bench_masonry"], 2)
			else: _floor_beds(5); _several(["ewer_basin", "water_jars", "chest"], 2)
		_:
			if w[4] == "gate": _several(["bench_masonry", "water_jars", "grain_sacks", "saddlebags", "firewood", "basket_store", "goods_jars"], 3)
			elif i == 1: _set_down(_has(KITCHEN)); _several(["tannur", "quern", "pot_shelf", "water_jars", "kitchen_board", "food_basket", "mortar", "grain_mortar", "grain_sacks"], 5); _set_down(_has(["pegs_kitchen"]))
			else: _floor_beds(3); _several(["chest", "cradle", "round_chest", "basket_store", "ewer_basin"], 2); _set_down(_has(["pegs_house", "wall_cloth"]))
	if w[4] != "gate" and not b.role in ["Hospital", "Guild", "Bank"]: _more_of_it()
	elif w[4] != "gate": _loose_rug()
	spots(1)


## A mosque: its niche in the wall toward Mecca, the pulpit to the right of that, and rows of mats before it with somebody's place on each.
func _mosque() -> void:
	_open(0)
	var mid := (_x0 + _x1) * 0.5
	var wide := _x1 - _x0
	var deep := _z1 - _z0
	var high: float = float(m.height)
	for q: Array in m.get("pillars", []): _take(float(q[0]) - 0.34, float(q[0]) + 0.34, -float(q[1]) - 0.34, -float(q[1]) + 0.34)
	_put(_has(["mihrab"]), mid, _z0 + 0.02, 0.0); _take(mid - 0.8, mid + 0.8, _z0, _z0 + 0.35)
	var lamps := _has(["glass_lamps", "mosque_lamps"])
	if wide > 6.5:
		_put(_has(["minbar"]), mid + 1.75, _z0 + 0.02, 0.0); _take(mid + 1.15, mid + 2.35, _z0, _z0 + 2.65)
		for s: float in [-1.0, 1.0]:
			var x: float = mid + (-1.35 if s < 0.0 else 2.75)
			_put(_has(["candle_stand"]), x, _z0 + 0.5, 0.0); _take(x - 0.25, x + 0.25, _z0 + 0.25, _z0 + 0.75)
	_put(_has(["quran_stand"]), mid - 1.9, _z0 + 1.0, 0.0); _take(mid - 2.25, mid - 1.55, _z0 + 0.7, _z0 + 1.3)
	_put(_has(["incense"]), mid - 2.6, _z0 + 0.45, 0.0); _take(mid - 2.8, mid - 2.4, _z0 + 0.25, _z0 + 0.65)
	# the rows
	var step := 1.36
	var z := _z0 + (3.6 if deep > 7.0 else 2.4)
	var row := 0
	var fine := _has(["serai_carpet", "carpet"]) if things.culture == "ottoman" else _has(["reed_mat"])
	var most := 52 if wide > 15.0 else 18
	while z < _z1 - 0.95:
		var n := int((wide - 0.3) / 2.06)
		for i in n: _put(fine, mid + (i - (n - 1) * 0.5) * 2.06, z, 0.0)
		var k := int((wide - 0.7) / 1.02)
		for i in k:
			var x := mid + (i - (k - 1) * 0.5) * 1.02
			if out.seats.size() >= most or absf(x - door_x()) < 0.55 and z > _z1 - 2.6: continue
			if not _clear(Rect2(x - 0.36, z - 0.5, 0.72, 1.0)): continue
			if row < 2 and things.culture != "ottoman" or (i + row) % 3 == 0: _put(_has(["prayer_rug"]), x, z, 0.0, 0.012)
			out.seats.append({"pos": Vector3(x, _y + 0.03, z + 0.18), "yaw": 0.0, "pose": "sit", "how": "prayer"})
		z += step
		row += 1
	# lamps on their chains, over the rows
	var hang := minf(3.0, high - 1.0)
	for e: float in ([-0.27, 0.27] if wide > 12.0 else [0.0]):
		for f: float in ([0.36, 0.72] if deep > 11.0 else [0.55]):
			var at_ := Vector2(mid + e * wide, _z0 + f * deep)
			_put(lamps, at_.x, at_.y, 0.0, hang)
			if high - hang > 1.2: out.items.append(["chain", Vector3(at_.x, _y + hang + 0.75, at_.y), 0.0, high - hang - 0.70])
	_mark("keeper", mid + (0.0 if wide < 6.5 else -0.55), _z0 + 1.25, Vector2(0, 1), "keeper")
	if out.seats.size() > 8: spots(1)


## Stage 2.65: a temple: the god (or the Enlightened One) against the far wall, lamps before him, a bull that looks at him where there is room; and mats for whoever comes.
func _temple() -> void:
	_open(0)
	var mid := (_x0 + _x1) * 0.5
	var wide := _x1 - _x0
	var deep := _z1 - _z0
	if wide < 1.5 or deep < 1.5: _stand_in(); return
	for q: Array in m.get("pillars", []): _take(float(q[0]) - 0.34, float(q[0]) + 0.34, -float(q[1]) - 0.34, -float(q[1]) + 0.34)
	var its: String = ways.get("faith_of", {}).get(String(m.get("role", "")), ways.get("faith_here", ""))          # (Stage 2.73: a tablet for the sage, a mirror behind doors for a kami, the goddess of the sea)
	var god := _has(["buddha"]) if its == "buddha" else _has(["altar_table"]) if its in ["sages", "kami", "tao"] else _has(["ancestor_altar"]) if things.culture in NEW_WORLD else _has(["vishnu_shrine", "linga"])
	if god == "": god = _has(["buddha", "bronze_dancer", "vishnu_shrine", "tulsi", "ancestor_altar", "nkisi_figure", "shrine_mound"])
	var back := _z0 + 0.05
	if god != "":
		var g := piece(god)
		_put(god, mid, back if g.kind == "wall" else back + float(g.d) * 0.5, 0.0)
		_take(mid - float(g.w) * 0.5, mid + float(g.w) * 0.5, _z0, back + float(g.d))
		back += float(g.d)
	if wide > 2.4:
		for s: float in [-1.0, 1.0]:
			var x := mid + s * minf(wide * 0.5 - 0.35, 1.25)
			_put(_has(["temple_lamp", "standing_lamp"]), x, _z0 + 0.55, 0.0)
			_take(x - 0.25, x + 0.25, _z0 + 0.3, _z0 + 0.8)
	var inc := _has(["incense"])
	if deep > 4.0 and inc != "": _put(inc, mid - 0.62, back + 0.35, 0.0); _take(mid - 0.8, mid - 0.44, back + 0.15, back + 0.55)
	var bull := _has(["nandi"])
	if deep > 8.0 and wide > 5.0 and bull != "" and ways.get("faith_here", "") != "buddha": _put(bull, mid, back + 3.4, PI); _take(mid - 0.8, mid + 0.8, back + 2.4, back + 4.4)
	_mark("keeper", mid + (0.62 if deep > 4.0 else 0.0), back + 0.55, Vector2(0, 1), "keeper")
	_take(mid + 0.2, mid + 1.0, back + 0.2, back + 0.9)
	var z := back + 1.7
	while z < _z1 - 0.8 and out.seats.size() < 26:
		var k := int((wide - 0.6) / 1.15)
		for i in k:
			var x := mid + (i - (k - 1) * 0.5) * 1.15
			if absf(x - door_x()) < 0.6 and z > _z1 - 2.2 or absf(x - mid) < 0.5 or out.seats.size() >= 26: continue
			if not _clear(Rect2(x - 0.38, z - 0.4, 0.76, 0.8)): continue
			_put(_has(["mat_seat", "cane_mat"]), x, z, 0.0)
			out.seats.append({"pos": Vector3(x, _y + 0.03, z), "yaw": 0.0, "pose": "sit", "how": "floor"})
		z += 1.3
	if out.seats.is_empty():                                                        # (Stage 2.67: a small shrine: two or three before it)
		for s: float in [-1.0, 0.0, 1.0]:
			var q := Vector2(mid + s * minf(wide * 0.5 - 0.5, 0.95), minf(back + 1.25 + absf(s) * -0.2, _z1 - 0.5))
			_put(_has(["mat_seat", "cane_mat"]), q.x, q.y, 0.0)
			out.seats.append({"pos": Vector3(q.x, _y + 0.03, q.y), "yaw": 0.0, "pose": "sit", "how": "floor"})
	if deep > 6.0: spots(2)


## The bath: benches round the walls, basins by them, towels; and in the middle of a large one the warm stone.
func _bath() -> void:
	_open(0)
	var of := func(l: Array) -> String: return _has(l) if things else ""
	if things == null or not ways.get("floor", false):
		for n in ["bench_wall", "bench_wall", "bench_wall", "washstand", "washstand", "washstand", "barrel", "barrel", "jars", "stool", "stool"]: (_corner(n) if pieces[n].kind == "free" else wall_piece(n))
		wall_piece("hearth", [1, 2, 3], 40); wall_piece("lantern"); spots(3)
		return
	var l: Array = [["bench_masonry", "zellij_bench"], ["ewer_basin"], ["bench_masonry", "zellij_bench"], ["ewer_basin"], ["water_jars"], ["bench_masonry"], ["ewer_basin"], ["low_stool"], ["ewer_basin"], ["low_stool"], ["wall_cloth"], ["wall_cloth"], ["wall_lantern"], ["wall_lantern"]]
	var f: String = of.call(["fountain"])
	if f != "" and float(piece(f).w) < (_x1 - _x0) - 4.0: floor_piece(f, 1.3, 60)
	for e: Array in l: _set_down(of.call(e))
	divan(); spots(4)


## A holy man's tomb under its dome: the grave, lights about it, a stand for the book, mats for who comes to sit by him.
func _tomb() -> void:
	_open(0)
	if things == null: return
	var g := _has(["grave"])
	if g == "": return
	var mid := (_x0 + _x1) * 0.5
	var z := _z0 + (_z1 - _z0) * 0.42
	_put(g, mid, z, 0.0); _take(mid - 0.6, mid + 0.6, z - 1.15, z + 1.15)
	for s: float in [-1.0, 1.0]: _put(_has(["candle_stand"]), mid + s * 0.85, z - 0.8, 0.0); _take(mid + s * 0.85 - 0.25, mid + s * 0.85 + 0.25, z - 1.05, z - 0.55)
	_set_down(_has(["quran_stand"])); _set_down(_has(["wall_cloth"])); _put(_has(["reed_mat"]), mid, _z1 - 0.9, 0.0)
	spots(1)
