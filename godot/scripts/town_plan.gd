class_name TownPlan
extends RefCounted
## Stage 1.78: the plan of a town on foot, drawn from the town the open world has there. scripts/towns.gd builds the
## town from its seed as it does for the sea (blueprint()); this works out from that what walking needs:
##   ground    a fine grid of heights (1 m): the terrain, levelled a little under each building and before its door, and
##             brought up flush with the quay; and what covers it (worn earth, lanes, cobbles) as vertex colours
##   mask      where one may walk: inside the town wall (or a little outside the last houses), on the quay and its jetties
##   buildings each house, church, shed and tower that has a walk-in twin (data/walkable.json), its place, use and trade
## Everything is in the town's own coordinates: metres from `origin` (the port's "town" point), x east, z south, y up.

const S := 1.0                   # metres between ground samples
const MARGIN := 16.0             # the ground laid here reaches this far past the walkable area
const DECK := 1.6                # Harbours.TOP
const LARGE_HOUSES := ["House_D", "House_B", "House_Flat_B"]

static var _meta := {}

var pid := ""
var origin := Vector2.ZERO
var bp := {}                     # towns.gd blueprint()
var g := {}                      # its lanes, squares, quay...
var buildings: Array = []        # {key, type, meta, xf (Transform3D), y, tint, c, ax, az, he (footprint), role, trade}
var nx := 0
var nz := 0
var ox := 0.0
var oz := 0.0
var h := PackedFloat32Array()    # ground height per sample
var h0 := PackedFloat32Array()   # ... as the terrain has it, before anything was levelled
var inside := PackedInt32Array() # the building standing on each sample (its index + 1)
var cover := PackedColorArray()  # r paving, g wear, a cover (ground_overlay.gdshader)
var mask := PackedByteArray()    # 1 = may be walked on
var quay: Array = []             # [point, seaward normal, t]
var quay_w := 0.0
var jetties: Array = []          # [[centre line points], [directions], half width, deck height, t]
var piers: Array = []            # Stage 2.65: QuayWorks: what small ships lie at; `dips`: where the quay itself is lowered; `wooden`: of boards
var dips: Array = []
var wooden := false
var outline := PackedVector2Array()
var market := Vector2.ZERO
var market_r := 0.0
var shore := Vector2.ZERO
var out := Vector2.ZERO
var side := Vector2.ZERO
var castle := Vector2.INF        # Stage 2.49: the middle of its castle's court, if it has one
var gates: Array = []            # Stage 2.34: of a finished town's own wall: [where, outward]
var decor: Array = []            # [name, Transform3D]: everything small that stands about (stalls, wells, carts, trees)


static func meta() -> Dictionary:
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/walkable.json"))
		for f in DirAccess.get_files_at("res://data/kits"):                       # (Stage 2.26: and what the culture kits have)
			if not f.ends_with("_models.json"): continue
			var kit := f.trim_suffix("_models.json")
			var b: Dictionary = TownLayout.kit_of(kit).parts.buildings
			for k: String in b: _meta.buildings[k] = (b[k] as Dictionary).merged({"kit": kit})
		var true_: Dictionary = TownRooms.made().get("_rooms", {})          # (Stage 2.68: the rooms round a court, to the faces of their walls)
		for k: String in true_: if _meta.buildings.has(k): _meta.buildings[k].rooms = true_[k]
		for k: String in ["Tower", "Tower_Square"]: for of: String in Props.FACED: _meta.buildings[k + of] = _meta.buildings[k]          # (Stage 2.58: Props.brick)
	return _meta


## The measures of a piece of furniture: of Lisbon's, or (Stage 2.34) of a culture's own things.
static func furn(name: String) -> Dictionary:
	return TownThings.info(name) if TownThings.is_thing(name) else meta().furniture[name]


## Stage 2.26: how this town's streets, squares and zones are laid out (null: as the open world has it).
var layout: TownLayout
var streets: TownStreets


func loc(p: Vector2) -> Vector2:
	return p - origin


## Read the blueprint: buildings, quay, jetties, squares; how far the walkable ground reaches.
func read(blueprint: Dictionary) -> void:
	bp = blueprint
	g = bp.g
	var p: Dictionary = bp.port
	pid = p.id
	origin = Vector2(p.town[0], p.town[1])
	shore = loc(g.shore)
	out = g.out
	side = g.side
	quay_w = g.quay[1]
	for q in g.quay[0]: quay.append([loc(q[0]), q[1], q[2]])
	if g.has("market"):
		market = loc(g.market[0])
		market_r = g.market[1]
	for j in g.jetties: jetties.append(_jetty(j))
	dips = g.get("dips", [])
	wooden = g.get("wooden", false)
	for d: Dictionary in g.get("piers", []): piers.append(d.merged({"c": loc(d.c)}, true))
	var types: Dictionary = meta().buildings
	var laid := TownLayout.has(pid)
	var done: bool = laid and TownLayout.spec_of(pid).has("outline")
	if laid: bp.items = (bp.items as Array).filter(func(it: Array) -> bool: return _stands(it[0]))
	if done:                                     # (Stage 2.34: a finished plan has its own walls; of the open world's there is left what stands outside them)
		var o := _spec_line(TownLayout.spec_of(pid).outline)
		var far := func(x: Transform3D) -> bool:
			var q := Vector2(x.origin.x, x.origin.z) - origin
			if Geometry2D.is_point_in_polygon(q, o): return false
			for i in o.size(): if q.distance_to(Geometry2D.get_closest_point_to_segment(q, o[i], o[(i + 1) % o.size()])) < 14.0: return false
			return true
		for it: Array in bp.items:                             # (Stage 2.49: a mill that stood where there is town now goes, and its sails with it)
			if it[0] != "Windmill": continue
			for x: Transform3D in it[1]:
				if far.call(x): continue
				for c in (bp.node as Node3D).find_children("*", "MeshInstance3D", true, false): if c.mesh == Props.mesh("Windmill_Sails") and c.transform.origin.distance_to(x.origin) < 14.0: c.free()
		if bp.has("sails"): bp.sails = (bp.sails as Array).filter(func(n) -> bool: return is_instance_valid(n))
		bp.items = (bp.items as Array).filter(func(it: Array) -> bool: return String(it[0]).begins_with("Windmill") and (it[1] as Array).all(far))
		bp.items.append_array(TownWalls.items(self, TownLayout.spec_of(pid)))
	for it in bp.items:
		var name: String = it[0]
		for k in (it[1] as Array).size():
			var x: Transform3D = it[1][k]
			x.origin -= Vector3(origin.x, 0, origin.y)
			if types.has(name):
				_add_building(name, x, (it[2][k] as Color).linear_to_srgb() if k < (it[2] as Array).size() else Color(1, 1, 1))
			else:
				decor.append([name, x])
	_trace_outline()
	if laid: _lay_out()


## What a town laid out by zones keeps of the open world's: its defences, its palace, the quay's cargo and the mills outside.
static func _stands(name: String) -> bool:
	return Props.bare(name) in ["Wall", "Tower", "Tower_Square", "Palace", "Castle_Keep"] or name.begins_with("Windmill")


func _lay_out() -> void:
	layout = TownLayout.new()
	layout.lay(self, pid)
	for q in layout.squares:
		if q.opt.get("role", "") == "market":
			market = q.c
			market_r = minf(q.h.x, q.h.y)
		elif q.opt.get("role", "") == "terreiro": g["terreiro"] = [q.c + origin, minf(q.h.x, q.h.y)]
	for s in layout.sites:
		var x := Transform3D(Basis(Vector3.UP, atan2(s.az.x, s.az.y)), Vector3(s.at.x, 0.0, s.at.y))
		_add_building(s.type, x, TINTS[hash("%.1v" % s.at) % TINTS.size()])
		buildings[-1].merge({"zone": s.zone, "street": s.street, "trade": s.trade, "role": s.role, "key": s.role}, true)
	for b in buildings: if not b.has("zone"): b["zone"] = "civic"
	_off_the_paving()


## Stage 2.53: a house whose corner stood in the street, or in the edge of a square, steps back out of it by as much (if there is room behind): the paving had run on into its walls.
func _off_the_paving() -> void:
	const BY := 0.09                                                   # how far clear of it
	for b in buildings:
		if b.meta.type in ["tower", "palace", "church"]: continue
		var was := _crowd(b, b.c)
		var gone := Vector2.ZERO
		for round_ in 3:
			var push := Vector2.ZERO
			for e: Vector2 in _round(b, gone):
				var v := _paved(e)
				if v.length() > push.length(): push = v
			if push.length() < 0.03 or push.length() > 0.6: break
			var to := gone + push.normalized() * (push.length() + BY)
			if to.length() > 0.8 or _crowd(b, b.c + to) > was + 0.01: break
			gone = to
		if gone == Vector2.ZERO: continue
		for k: String in ["c", "step", "sill"]: b[k] = (b[k] as Vector2) + gone
		b.xf = Transform3D((b.xf as Transform3D).basis, (b.xf as Transform3D).origin + Vector3(gone.x, 0, gone.y))
		moved += 1


var moved := 0

## Points along the foot of its walls.
static func _round(b: Dictionary, by: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	var h: Vector2 = b.he
	for s: float in [-1.0, 1.0]:
		var n := maxi(2, int(h.x * 2.0))
		for i in n + 1: o.append((b.c as Vector2) + by + (b.ax as Vector2) * lerpf(-h.x, h.x, float(i) / n) + (b.az as Vector2) * h.y * s)
		n = maxi(2, int(h.y * 2.0))
		for i in range(1, n): o.append((b.c as Vector2) + by + (b.ax as Vector2) * h.x * s + (b.az as Vector2) * lerpf(-h.y, h.y, float(i) / n))
	return o


## The shortest way out of the paving for what stands at q (ZERO: it isn't on any).
func _paved(q: Vector2) -> Vector2:
	var out_ := Vector2.ZERO
	for s: Dictionary in layout.streets:
		if s.kind == "path": continue
		var hw: float = float(s.w) * 0.5
		for i in s.pts.size() - 1:
			var a: Vector2 = s.pts[i]
			var ab: Vector2 = s.pts[i + 1] - a
			var t := (q - a).dot(ab) / maxf(0.0001, ab.length_squared())
			if t < 0.0 or t > 1.0: continue
			var v := q - (a + ab * t)
			var d := v.length()
			if d < hw and d > 0.3 and hw - d > out_.length(): out_ = v / d * (hw - d)
	for s: Dictionary in layout.squares:
		var v := q - (s.c as Vector2)
		var x := v.dot(s.ax)
		var z := v.dot(s.az)
		var dx: float = s.h.x - absf(x)
		var dz: float = s.h.y - absf(z)
		if dx <= 0.0 or dz <= 0.0 or minf(dx, dz) < out_.length(): continue
		out_ = (s.ax as Vector2) * signf(x) * dx if dx < dz else (s.az as Vector2) * signf(z) * dz
	return out_


## How far the houses round it stand into this one, were its middle at c.
func _crowd(b: Dictionary, c: Vector2) -> float:
	var most := 0.0
	for o in buildings:
		if o.n == b.n or (o.c as Vector2).distance_to(c) > (o.he as Vector2).length() + (b.he as Vector2).length(): continue
		var least := INF
		for ax: Vector2 in [b.ax, b.az, o.ax, o.az]:
			var r: float = absf(ax.dot(b.ax)) * b.he.x + absf(ax.dot(b.az)) * b.he.y + absf(ax.dot(o.ax)) * o.he.x + absf(ax.dot(o.az)) * o.he.y
			least = minf(least, r - absf(ax.dot((o.c as Vector2) - c)))
		most = maxf(most, least)
	return most


## Limewash, mostly, and the ochres and pinks people put in it.
const TINTS := [Color(1, 1, 1), Color(1, 1, 1), Color(1.0, 0.98, 0.93), Color(1.0, 0.95, 0.84), Color(0.99, 0.90, 0.74), Color(0.98, 0.88, 0.82), Color(0.93, 0.96, 0.98), Color(1, 1, 0.97)]


func _add_building(name: String, x: Transform3D, tint: Color) -> void:
	var m: Dictionary = meta().buildings[name]
	var az := Vector2(x.basis.z.x, x.basis.z.z).normalized()
	var ax := Vector2(x.basis.x.x, x.basis.x.z).normalized()
	if m.type != "tower":                                   # (Stage 2.35: no two houses of a row in quite the same plane, where they would flicker)
		var by := float(buildings.size() % 3 - 1) * 0.015
		x.origin += Vector3(az.x, 0, az.y) * by
	var c := Vector2(x.origin.x, x.origin.z)
	if m.type == "tower" and az.dot(_inward(c)) < 0.0:
		x.basis = x.basis.rotated(Vector3.UP, PI)           # its door opens on the town
		az = -az
		ax = -ax
	if m.type == "tower" and m.has("round"):
		var f := _inward(c)
		x.basis = Basis(Vector3.UP, atan2(f.x, f.y))
		az = f
		ax = Vector2(f.y, -f.x)
	var s := Vector2(x.basis.x.length(), x.basis.z.length())
	# its footprint: the walls round the rooms, and any solid part beside them (a church's tower)
	var r := Rect2(-float(m.size[0]) * 0.5, -float(m.size[1]) * 0.5, m.size[0], m.size[1])
	if not m.has("sign"): r = r.merge(Rect2(m.inner[0] - 0.4, -float(m.inner[3]) - 0.4,          # (a culture kit's size is all of it: Stage 2.52)
		 float(m.inner[2]) - float(m.inner[0]) + 0.8, float(m.inner[3]) - float(m.inner[1]) + 0.8))
	if m.has("solid"):
		for q in m.solid: r = r.merge(Rect2(q[0], -float(q[3]), float(q[2]) - float(q[0]), float(q[3]) - float(q[1])))
	var mid := r.get_center() * s
	# (Stage 2.35: and what of that it really stands on; the ground is cut away under this and nowhere else. A church is a nave, a tower beside it and a round
	# apse; the corners between them are open ground.) Of its own measure from the middle: [middle, half size], or [middle, radius]
	var parts: Array = []
	if m.has("feet"):                                       # (Stage 2.52: as measured from its model)
		for q: Array in m.feet: parts.append([Vector2(float(q[0]) + float(q[2]), -float(q[1]) - float(q[3])) * 0.5 * s - mid, Vector2(float(q[2]) - float(q[0]), float(q[3]) - float(q[1])) * 0.5 * s])
	elif m.has("solid"):
		parts.append([-mid, Vector2(m.size[0], m.size[1]) * 0.5 * s])
		for q in m.solid: parts.append([Vector2(float(q[0]) + float(q[2]), -float(q[1]) - float(q[3])) * 0.5 * s - mid, Vector2(float(q[2]) - float(q[0]), float(q[3]) - float(q[1])) * 0.5 * s])
		if m.get("type", "") == "church": parts.append([Vector2(0.0, -float(m.size[1]) * 0.5) * s - mid, 4.45 * minf(s.x, s.y)])
	elif m.has("round"): parts.append([-mid, 4.85 * minf(s.x, s.y)])
	var front: float = (4.85 if m.has("round") else float(m.size[1]) * 0.5) * s.y
	var dx := float(m.door[0]) * s.x if m.has("sign") else 0.0          # (Stage 2.52: a door needn't be in the middle of the front)
	buildings.append({"key": "", "type": name, "meta": m, "xf": x, "y": 0.0, "tint": tint, "c": c + ax * mid.x + az * mid.y, "ax": ax, "az": az,
		"he": r.size * 0.5 * s, "role": "", "trade": "", "front": front, "step": c + ax * dx + az * front, "off": dx - mid.x, "n": buildings.size(), "parts": parts,
		# (where the door itself is: a palace's stands back behind its loggia)
		"sill": c + ax * dx + az * (front - float(m.get("porch", 0.0)) * s.y)})


func _inward(c: Vector2) -> Vector2:
	var mid := castle if castle != Vector2.INF and c.distance_to(castle) < 24.0 else shore - out * 45.0
	return (mid - c).normalized()


## A jetty's deck, as Harbours.jetty() draws it.
func _jetty(j: Array) -> Array:
	var length: float = j[2]
	var steps := maxi(2, int(length / 4.0))
	var p: Vector2 = loc(j[0])
	var d: Vector2 = (j[1] as Vector2).normalized()
	var pts: Array = [p]
	var dirs: Array = [d]
	for i in steps:
		p += d * (length / steps)
		d = d.rotated(float(j[4]) / steps)
		pts.append(p)
		dirs.append(d)
	return [pts, dirs, float(j[3]) * 0.5, DECK + 0.18, float(j[5])]


## A line of a finished plan ([t, u]) in the town's own metres.
func _spec_line(l: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p: Array in l: o.append(shore + side * float(p[0]) - out * float(p[1]))
	return o


## The edge of town, as a distance from the shore point in each direction: the inner face of the town wall where there is
## one, else a little outside the last houses. (The water is bounded by the quay, not by this.)
const RAYS := 120
var _reach := PackedFloat32Array()
var _edge := PackedVector2Array()          # Stage 2.34: the edge of a finished plan, as it is drawn (else empty: the distances below say where it is)
func _trace_outline() -> void:
	if TownLayout.has(pid) and TownLayout.spec_of(pid).has("outline"):
		_edge = _spec_line(TownLayout.spec_of(pid).outline)
		if not quay.is_empty():                # (and the quay before it)
			if Geometry2D.is_polygon_clockwise(_edge): _edge.reverse()
			# (Stage 2.36: from every metre of the quay back to where the town begins, so that no strip between the two is left outside and fenced off)
			var inner := _edge
			for least: float in [6.0, 11.0, 16.0, 22.0]:
				var front := PackedVector2Array()
				var back := PackedVector2Array()
				for i in quay.size() - 1:
					for e in 4:
						var p: Vector2 = (quay[i][0] as Vector2).lerp(quay[i + 1][0], e / 4.0)
						var n: Vector2 = (quay[i][1] as Vector2).lerp(quay[i + 1][1], e / 4.0).normalized()
						var deep := quay_w + least
						for k in 34:
							if Geometry2D.is_point_in_polygon(p - n * (quay_w + k), inner):
								deep = maxf(deep, quay_w + k + 2.0)
								break
						front.append(p + n * 4.0)
						back.append(p - n * deep)
				back.reverse()
				front.append_array(back)
				if Geometry2D.is_polygon_clockwise(front): front.reverse()
				var m := Geometry2D.merge_polygons(inner, front).filter(func(q: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(q))
				m.sort_custom(func(a: PackedVector2Array, b: PackedVector2Array) -> bool: return _area(a) > _area(b))
				if m.is_empty() or m.size() > 1 and _area(m[1]) > 30.0: continue
				_edge = m[0]
				break
		outline = _edge
		return
	_reach.resize(RAYS)
	_reach.fill(-1.0)
	var walled := PackedByteArray()
	walled.resize(RAYS)
	if g.has("wall_line"):
		var line: Array = g.wall_line
		for i in line.size() - 1:
			for k in 24:
				var v: Vector2 = loc((line[i] as Vector2).lerp(line[i + 1], k / 24.0)) - shore
				var b := posmod(int(round(v.angle() / TAU * RAYS)), RAYS)
				_reach[b] = v.length() - 2.6
				walled[b] = 1
	for b in RAYS:
		if walled[b]: continue
		var dir := Vector2.from_angle(b * TAU / RAYS)
		var best := 26.0
		for bd in buildings:
			var v: Vector2 = bd.c - shore
			var dd := absf(angle_difference(v.angle(), dir.angle()))
			if dd < 0.5 and v.dot(dir) > 0.0:
				best = maxf(best, (v.length() + 13.0) * cos(dd))
		_reach[b] = best
	for pass_ in 3:
		var r2 := _reach.duplicate()
		for b in RAYS:
			if not walled[b]: r2[b] = (_reach[posmod(b - 1, RAYS)] + _reach[b] * 2.0 + _reach[(b + 1) % RAYS]) / 4.0
		_reach = r2
	for b in RAYS: outline.append(shore + Vector2.from_angle(b * TAU / RAYS) * _reach[b])


static func _area(q: PackedVector2Array) -> float:
	var a := 0.0
	for i in q.size(): a += q[i].cross(q[(i + 1) % q.size()])
	return absf(a) * 0.5


## How far inside the edge of town a place is (outside it: less than nothing).
func within(q: Vector2) -> float:
	if _edge.is_empty():
		var v := q - shore
		return reach(v) - v.length()
	var d := INF
	for i in _edge.size(): d = minf(d, q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, _edge[i], _edge[(i + 1) % _edge.size()])))
	return sqrt(d) * (1.0 if Geometry2D.is_point_in_polygon(q, _edge) else -1.0)


func inside_outline(q: Vector2) -> bool:
	if not _edge.is_empty(): return Geometry2D.is_point_in_polygon(q, _edge)
	var v := q - shore
	return v.length() < reach(v)


## How far out from the shore point the town goes in this direction.
func reach(v: Vector2) -> float:
	var f := fposmod(v.angle() / TAU, 1.0) * RAYS
	var b := int(f) % RAYS
	return lerpf(_reach[b], _reach[(b + 1) % RAYS], f - floorf(f))


# ------------------------------------------------------------------ the ground
func size_grid() -> void:
	var r := Rect2(shore, Vector2.ZERO)
	for q in outline: r = r.expand(q)
	for q in quay: r = r.expand((q[0] as Vector2) + (q[1] as Vector2) * 3.0)
	for j in jetties:
		for q in j[0]: r = r.expand(q)
	for d: Dictionary in piers: r = r.expand((d.c as Vector2) + (d.n as Vector2) * 9.0)
	for b in buildings: r = r.expand(b.c)
	r = r.grow(MARGIN)
	ox = floorf(r.position.x)
	oz = floorf(r.position.y)
	nx = int(ceil(r.size.x / S)) + 2
	nz = int(ceil(r.size.y / S)) + 2


func ground_rect() -> Rect2:
	return Rect2(ox, oz, (nx - 1) * S, (nz - 1) * S)


## The terrain's own surface on the fine grid: the same smooth curve through the height map the drawn terrain follows.
func lay_terrain() -> void:
	h.resize(nx * nz)
	var cell: float = World.cell
	var col := PackedInt32Array()
	var wx := PackedFloat32Array()
	col.resize(nx)
	wx.resize(nx * 4)
	for i in nx:
		var f := (ox + i * S + origin.x - World.x0) / cell
		col[i] = floori(f)
		_weights(f - floorf(f), wx, i * 4)
	var c0 := col[0] - 1
	var fz0 := (oz + origin.y - World.z0) / cell
	var r0 := floori(fz0) - 1
	var rows := int(ceil(nz * S / cell)) + 5
	var cols := col[nx - 1] - c0 + 4
	var part := PackedFloat32Array()
	part.resize(rows * nx)
	for r in rows:
		var src := PackedFloat32Array()
		src.resize(cols)
		for c in cols: src[c] = World.cell_height(c0 + c, r0 + r)
		for i in nx:
			var a := col[i] - 1 - c0
			var w := i * 4
			part[r * nx + i] = src[a] * wx[w] + src[a + 1] * wx[w + 1] + src[a + 2] * wx[w + 2] + src[a + 3] * wx[w + 3]
	var wz := PackedFloat32Array()
	wz.resize(4)
	for j in nz:
		var f := (oz + j * S + origin.y - World.z0) / cell
		_weights(f - floorf(f), wz, 0)
		var a := (floori(f) - 1 - r0) * nx
		var w0 := wz[0]; var w1 := wz[1]; var w2 := wz[2]; var w3 := wz[3]
		var o := j * nx
		for i in nx:
			h[o + i] = part[a + i] * w0 + part[a + nx + i] * w1 + part[a + nx * 2 + i] * w2 + part[a + nx * 3 + i] * w3
	h0 = h.duplicate()
	if canals: canals.prepare()
	inside.resize(nx * nz)
	for b in buildings:
		_each_near(b, 0.0, func(k: int, x: float, z: float) -> void: if stands_on(b, x, z): inside[k] = b.n + 1)


static func _weights(t: float, into: PackedFloat32Array, at: int) -> void:
	into[at] = 0.5 * (-t + 2.0 * t * t - t * t * t)
	into[at + 1] = 0.5 * (2.0 - 5.0 * t * t + 3.0 * t * t * t)
	into[at + 2] = 0.5 * (t + 4.0 * t * t - 3.0 * t * t * t)
	into[at + 3] = 0.5 * (-t * t + t * t * t)


var canals: TownCanals                 # Stage 2.52: (null: none)
var floor_: TownFloor                  # Stage 2.37: its ground as built beforehand (null: none, and it is made of the plan's square metres)

func height(q: Vector2) -> float:
	if canals:
		var y := canals.height(q)
		if y > -INF: return y
	if floor_ and floor_.has(q) and building_at(q) < 0: return floor_.height(q)
	return _sample(h, q)


## How much the ground was raised here (what stands on it moves with it).
func raised(q: Vector2) -> float:
	return _sample(h, q) - _sample(h0, q)


func building_at(q: Vector2) -> int:
	var i := int(round((q.x - ox) / S))
	var j := int(round((q.y - oz) / S))
	return inside[j * nx + i] - 1 if i >= 0 and j >= 0 and i < nx and j < nz else -1


func _sample(h: PackedFloat32Array, q: Vector2) -> float:
	var fx := clampf((q.x - ox) / S, 0.0, nx - 1.001)
	var fz := clampf((q.y - oz) / S, 0.0, nz - 1.001)
	var i := int(fx)
	var j := int(fz)
	var a := j * nx + i
	return lerpf(lerpf(h[a], h[a + 1], fx - i), lerpf(h[a + nx], h[a + nx + 1], fx - i), fz - j)


## How far from its middle the wall with a building's door in it stands (its own measure).
static func wall_face(m: Dictionary) -> float:
	return (4.85 if m.has("round") else float(m.size[1]) * 0.5) - float(m.get("porch", 0.0))


## How far inland of the quay's front edge q lies, and how far along it is past the quay's ends: [u, past]
func quay_at(q: Vector2) -> Array:
	var best := INF
	var u := INF
	var past := 0.0
	for i in quay.size() - 1:
		var a: Vector2 = quay[i][0]
		var b: Vector2 = quay[i + 1][0]
		var ab := b - a
		var t := (q - a).dot(ab) / maxf(0.01, ab.length_squared())
		var tc := clampf(t, 0.0, 1.0)
		var n: Vector2 = ((quay[i][1] as Vector2).lerp(quay[i + 1][1], tc)).normalized()
		var d := q.distance_to(a + ab * tc)
		if d < best:
			best = d
			u = 1.0 - (q - (a + ab * tc)).dot(n)
			past = 0.0
			if (i == 0 and t < 0.0) or (i == quay.size() - 2 and t > 1.0): past = absf(t - tc) * ab.length()
	return [u, past]


## Stage 2.65: how far the quay is lowered there (QuayWorks.dips), and how high its deck is.
func lowered(q: Vector2) -> float:
	if dips.is_empty() or q.distance_squared_to(shore) > 900.0: return 0.0
	var best := 0
	for i in quay.size(): if (quay[i][0] as Vector2).distance_squared_to(q) < (quay[best][0] as Vector2).distance_squared_to(q): best = i
	var t: float = quay[best][2]
	var off: Vector2 = q - quay[best][0]
	var u := -off.dot(quay[best][1])
	if best > 0 and best < quay.size() - 1:
		var ab: Vector2 = (quay[best + 1][0] as Vector2) - quay[best - 1][0]
		t += off.dot(ab) / maxf(0.01, ab.length_squared()) * (float(quay[best + 1][2]) - float(quay[best - 1][2]))
	return QuayWorks.dip_at(dips, t, u)


func deck(q: Vector2) -> float: return DECK - lowered(q)


## The pier under this place ({}: none), within its edges by so much.
func pier_at(q: Vector2, in_ := 0.0) -> Dictionary:
	for d: Dictionary in piers: if QuayWorks.on(d, q, in_): return d
	return {}


## quay_at() for every ground sample near the quay (elsewhere u is INF).
var qu := PackedFloat32Array()
var qpast := PackedFloat32Array()
func _quay_field() -> void:
	qu.resize(nx * nz)
	qu.fill(INF)
	qpast.resize(nx * nz)
	var near := PackedFloat32Array()
	near.resize(nx * nz)
	near.fill(INF)
	var reach := quay_w + (34.0 if ramped() else 14.0)
	for n in quay.size() - 1:
		var a: Vector2 = quay[n][0]
		var ab: Vector2 = quay[n + 1][0] - a
		var na: Vector2 = quay[n][1]
		var nb: Vector2 = quay[n + 1][1]
		var l2 := maxf(0.01, ab.length_squared())
		var len_ := ab.length()
		var first := n == 0
		var last := n == quay.size() - 2
		_brush(Rect2(a, Vector2.ZERO).expand(a + ab).grow(reach), func(k: int, q: Vector2) -> void:
			var t := (q - a).dot(ab) / l2
			var tc := clampf(t, 0.0, 1.0)
			var v := q - a - ab * tc
			var d := v.length_squared()
			if d < near[k]:
				near[k] = d
				qu[k] = 1.0 - v.dot(na.lerp(nb, tc).normalized())
				qpast[k] = absf(t - tc) * len_ if (first and t < 0.0) or (last and t > 1.0) else 0.0)


## ("ramp": false in data/town_layouts.json would keep a town to the older rules, as Lisbon is; Lagos was until Stage 2.51.)
func ramped() -> bool:
	return layout != null and layout.finished() and layout.spec.get("ramp", true)


## Bring the ground up to the quay, flush with its deck, and level it under the buildings.
func shape_ground() -> void:
	if not quay.is_empty():
		_quay_field()
		for k in nx * nz:
			var u := qu[k]
			if ramped() and u > quay_w and u < quay_w + 33.0:                          # (Stage 2.49: where the land climbs steeply behind the quay, it is cut back until one can walk up it)
				h[k] = minf(h[k], DECK + 0.05 + (u - quay_w) * 0.46 + qpast[k] * 0.5)
			if u < 0.0 or u > quay_w + 12.0: continue
			if u < 3.2 and (qpast[k] < 0.3 or not ramped()):                         # (Stage 2.49: under the quay, not on along the beach past its end) (well below the deck behind the wall's face)
				h[k] = minf(h[k], -1.0)
				continue
			var w := (1.0 - smoothstep(quay_w, quay_w + 11.0, u)) * (1.0 - smoothstep(0.0, 7.0, qpast[k]))
			var deck := DECK - (0.05 if u > quay_w - 1.2 else 0.6)
			h[k] = lerpf(h[k], deck, w)
	if layout:                                 # (Stage 2.26: a town of streets has its own way of being levelled)
		streets = TownStreets.new(self)
		streets.shape()
		return
	# each building stands level with the ground before its door
	for b in buildings:
		var door: Vector2 = b.step + b.az * 1.0
		b.y = clampf(height(door), height(b.c) - 1.1, height(b.c) + 1.1)
		if b.meta.type == "palace": b.y = (b.xf as Transform3D).origin.y          # (the ground is brought to it)
		if b.y < DECK and absf(b.y - DECK) < 0.6: b.y = maxf(b.y, DECK - 0.05)
		# (no floor just at a boundary of the navigation mesh's 0.2 m layers, where rounding would break it into pieces)
		for tries in 6:
			var near := false
			for lv in b.meta.levels:
				var f: float = (b.y + float(lv) * (b.xf as Transform3D).basis.y.length()) / 0.2
				if absf(f - roundf(f)) < 0.08: near = true
			if not near: break
			b.y -= 0.017
	var base := h.duplicate()
	var sum_w := PackedFloat32Array()
	var sum_h := PackedFloat32Array()
	var top_w := PackedFloat32Array()
	var lid := PackedFloat32Array()
	for a in [sum_w, sum_h, top_w]: a.resize(nx * nz)
	lid.resize(nx * nz)
	lid.fill(INF)
	const B := 4.0
	for b in buildings:
		var grand: bool = b.meta.type == "palace"
		var wide := 8.0 if grand else B
		_each_near(b, wide + 1.5, func(k: int, lx: float, lz: float) -> void:
			var dx := maxf(0.0, absf(lx) - b.he.x)
			var dz := maxf(0.0, absf(lz) - b.he.y)
			# (the ground before the door is level for a pace or two)
			if lz > 0.0 and absf(lx - b.off) < 1.9: dz = maxf(0.0, dz - 1.7)
			var d := sqrt(dx * dx + dz * dz)
			if d < 1.5: lid[k] = minf(lid[k], b.y)
			if d >= wide: return
			var hold := smoothstep(quay_w, quay_w + 3.5, qu[k]) if grand and d > 0.0 and not qu.is_empty() else 1.0      # (never up through the quay)
			var w := (1.0 - smoothstep(0.0, wide, d)) * hold
			w = w * w + 0.0001
			sum_w[k] += w
			sum_h[k] += w * b.y
			top_w[k] = maxf(top_w[k], (1.0 - smoothstep(0.6, wide, d)) * hold))
	for k in nx * nz:
		if sum_w[k] > 0.0: h[k] = lerpf(base[k], sum_h[k] / sum_w[k], top_w[k])
		if h[k] > lid[k]: h[k] = lid[k]
	for b in buildings:                        # and out of sight under its own floor
		_each_near(b, 0.0, func(k: int, lx: float, lz: float) -> void:
			if stands_on(b, lx, lz): h[k] = b.y - (0.3 if absf(lx) < b.he.x - 1.3 and absf(lz) < b.he.y - 1.3 else 0.03))


## Whether a building stands on this place (from its middle, along its front and out of it), and by how much at least.
static func stands_on(b: Dictionary, lx: float, lz: float, by := 0.0) -> bool:
	if b.parts.is_empty(): return absf(lx) <= b.he.x - by and absf(lz) <= b.he.y - by
	for p: Array in b.parts:
		var v := Vector2(lx, lz) - (p[0] as Vector2)
		if (p[1] is float and v.length() <= float(p[1]) - by) or (p[1] is Vector2 and absf(v.x) <= p[1].x - by and absf(v.y) <= p[1].y - by): return true
	return false


func _each_near(b: Dictionary, grow: float, f: Callable) -> void:
	var r: float = (b.he as Vector2).length() + grow
	var c: Vector2 = b.c
	for j in range(maxi(0, int((c.y - r - oz) / S)), mini(nz, int((c.y + r - oz) / S) + 2)):
		for i in range(maxi(0, int((c.x - r - ox) / S)), mini(nx, int((c.x + r - ox) / S) + 2)):
			var v := Vector2(ox + i * S, oz + j * S) - c
			var lx: float = v.dot(b.ax)
			var lz: float = v.dot(b.az)
			if absf(lx) <= b.he.x + grow and absf(lz) <= b.he.y + grow: f.call(j * nx + i, lx, lz)


## Where one may walk. The rim of the laid ground is then sunk a little, to slip under the terrain round it unseen.
func make_mask() -> void:
	var beach := layout != null                                  # (Stage 2.49: the strand before a town belongs to it, and the ground behind its quay: no edge of the town short of the water; Stage 2.51: in Lisbon and Lagos too)
	var low := 1.15 if not beach else 0.75 if ramped() else 0.35          # (Lisbon's shipyard lies on a flat strand)
	mask.resize(nx * nz)
	for j in nz:
		for i in nx:
			var q := Vector2(ox + i * S, oz + j * S)
			var k := j * nx + i
			if i < 6 or j < 6 or i >= nx - 6 or j >= nz - 6: continue
			if h[k] > low and (inside_outline(q) or beach and _strand(q)): mask[k] = 1
	if not quay.is_empty():
		for k in nx * nz:
			if qu[k] < quay_w + 1.0: mask[k] = 1 if (qu[k] > 0.75 and qpast[k] < 0.01 or beach and qpast[k] > 0.6 and h[k] > low - 0.05 and _strand(Vector2(ox + (k % nx) * S, oz + (k / nx) * S))) and (beach or inside_outline(Vector2(ox + (k % nx) * S, oz + (k / nx) * S))) else 0          # (and, Stage 2.49, the strand at either end of it)
	for jt in jetties: _mask_jetty(jt)
	for d: Dictionary in piers:                                  # (Stage 2.65)
		var r := Rect2(d.c, Vector2.ZERO).grow(float(d.half) + 14.0)
		for j in range(maxi(0, int((r.position.y - oz) / S)), mini(nz, int((r.end.y - oz) / S) + 1)):
			for i in range(maxi(0, int((r.position.x - ox) / S)), mini(nx, int((r.end.x - ox) / S) + 1)):
				var q := Vector2(ox + i * S, oz + j * S)
				if QuayWorks.on(d, q, 0.55) or absf((q - (d.c as Vector2)).dot(d.along)) < QuayWorks.STAIR - 0.45 and absf((q - (d.c as Vector2)).dot(d.n)) < 1.6: mask[j * nx + i] = 1
	for b in buildings:
		_each_near(b, 0.0, func(k: int, _lx: float, _lz: float) -> void: mask[k] = 1)
	if beach: _to_the_towers()
	for jt in jetties:                                            # (Stage 2.71: the path to a walk over the water, if it lies outside of the town's edge)
		if jt.size() < 6: continue
		for s: Dictionary in layout.streets:
			var l: PackedVector2Array = s.pts
			if minf(l[0].distance_to(jt[0][0]), l[-1].distance_to(jt[0][0])) > 12.0: continue
			for n in l.size() - 1:
				_brush(Rect2(l[n], Vector2.ZERO).expand(l[n + 1]).grow(3.0), func(k: int, q: Vector2) -> void: if h[k] > 0.7 and q.distance_to(Geometry2D.get_closest_point_to_segment(q, l[n], l[n + 1])) < float(s.w) * 0.5 + 0.8: mask[k] = 1)
	if ramped(): _to_the_jetties()
	for b in buildings:                                           # (Stage 2.72: the foot of a house's ladder, where it comes down at the very edge of the town)
		if not b.meta.has("ladder") or b.get("afloat", false): continue
		var foot: Vector2 = b.step + b.az * ((-float(b.meta.ladder[3]) + float(b.meta.front)) * (b.xf as Transform3D).basis.z.length() + 0.6)
		_brush(Rect2(foot, Vector2.ZERO).grow(2.6), func(k: int, q: Vector2) -> void: if h[k] > low and q.distance_to(foot) < 2.5: mask[k] = 1)
	for b in buildings:
		if b.get("afloat", false): _brush(Rect2(b.step, Vector2.ZERO).grow(2.2), func(k: int, q: Vector2) -> void: if absf((q - (b.step as Vector2)).dot(b.ax)) < 0.72 and absf((q - (b.step as Vector2)).dot(b.az)) < 1.7: mask[k] = 1)
	if canals: canals.mask()
	_no_islands()
	for j in nz:
		for i in nx:
			var e := mini(mini(i, nx - 1 - i), mini(j, nz - 1 - j))
			if e < 4: h[j * nx + i] -= 0.7 if e == 0 else 0.12          # (no more: the terrain is dug away from here on inward, and a beach that sank had notches of water in it: Stage 2.49)


func _strand(q: Vector2) -> bool:
	return inside_outline(q) or inside_outline(q - out * 12.0) or inside_outline(q - out * 24.0)


## Stage 2.36: a place shut off all round, in the middle of the town (a dip in the ground, a corner by the quay), is not the edge of it: it would only be
## an invisible wall in one's way.
func _no_islands() -> void:
	var out := PackedByteArray()
	out.resize(nx * nz)
	var todo := PackedInt32Array([0])
	out[0] = 1
	while not todo.is_empty():
		var k := todo[-1]
		todo.remove_at(todo.size() - 1)
		var i := k % nx
		for e: int in [k - 1 if i > 0 else -1, k + 1 if i < nx - 1 else -1, k - nx, k + nx]:
			if e < 0 or e >= nx * nz or out[e] == 1 or mask[e] == 1: continue
			out[e] = 1
			todo.append(e)
	for k in nx * nz: if mask[k] == 0 and out[k] == 0 and h[k] > 0.4: mask[k] = 1


## Stage 2.49: the last tower of a town wall stands where the wall comes down to the beach, on ground so low that nobody could have got to its door: a way is trodden, and filled, from there to the town.
func _to_the_towers() -> void:
	var main := PackedByteArray()
	main.resize(nx * nz)
	var c0 := Vector2i(clampi(int(round(market.x - ox)), 1, nx - 2), clampi(int(round(market.y - oz)), 1, nz - 2))
	var todo := PackedInt32Array([c0.y * nx + c0.x])
	while not todo.is_empty():
		var k := todo[-1]
		todo.remove_at(todo.size() - 1)
		if main[k] == 1 or inside[k] != 0: continue
		if [0, 1, -1, nx, -nx, nx + 1, nx - 1, 1 - nx, -1 - nx].any(func(d: int) -> bool: return mask[k + d] == 0): continue          # (a way is as wide as a man, not a line)
		main[k] = 1
		for d: int in [1, -1, nx, -nx]: if k + d > nx + 1 and k + d < nx * nz - nx - 2 and main[k + d] == 0: todo.append(k + d)
	for b in buildings:
		if b.meta.type != "tower": continue
		var q: Vector2 = b.sill + b.az * 1.0
		var k0 := int(round(q.y - oz)) * nx + int(round(q.x - ox))
		if k0 < 0 or k0 >= nx * nz or main[k0] == 1: continue
		var by := {k0: -1}
		var row: Array = [k0]
		var i := 0
		var found := -1
		while i < row.size() and i < 4000:
			var k: int = row[i]
			i += 1
			if main[k] == 1: found = k; break
			for d: int in [1, -1, nx, -nx]:
				var e := k + d
				if e < nx * 7 or e >= nx * (nz - 7) or e % nx < 7 or e % nx > nx - 8 or by.has(e) or inside[e] != 0 or h[e] < 0.45: continue
				by[e] = k
				row.append(e)
		while found >= 0:
			for d: int in [0, 1, -1, nx, -nx, nx + 1, nx - 1, 1 - nx, -1 - nx]:
				if inside[found + d] != 0: continue
				mask[found + d] = 1
				h[found + d] = maxf(h[found + d], 1.2)
			found = by[found]


## Stage 2.49: where the bank of a river is low (Seville) a landing stage beside the quay began a dozen metres out from anywhere one could stand: a causeway of earth is thrown up to its foot.
func _to_the_jetties() -> void:
	for jt in jetties:
		var foot: Vector2 = jt[0][0]
		var back := -(jt[1][0] as Vector2)
		if not quay.is_empty() and float(quay_at(foot)[0]) < quay_w + 1.0 and float(quay_at(foot)[1]) < 0.5: continue          # (it goes out from the quay)
		var to := 0
		for e in range(2, 46):
			var q := foot + back * float(e)
			var k := int(round(q.y - oz)) * nx + int(round(q.x - ox))
			if k < nx or k >= nx * (nz - 1): break
			if mask[k] == 1 and h[k] > 1.25: to = e; break
		if to == 0: continue
		var end := foot + back * float(to + 1)
		var y1 := height(end)
		var side_ := back.orthogonal()
		var box := Rect2(foot, Vector2.ZERO).expand(end).grow(6.0)
		for j in range(maxi(1, int(box.position.y - oz)), mini(nz - 1, int(box.end.y - oz) + 2)):
			for i in range(maxi(1, int(box.position.x - ox)), mini(nx - 1, int(box.end.x - ox) + 2)):
				var v := Vector2(ox + i, oz + j) - foot
				var along := v.dot(back)
				var off := absf(v.dot(side_))
				if along < -0.4 or along > to + 1.0 or off > 5.0: continue
				var k := j * nx + i
				if inside[k] != 0: continue
				h[k] = maxf(h[k], lerpf(DECK - 0.06, y1, clampf(along / (to + 1.0), 0.0, 1.0)) - maxf(0.0, off - 2.2) * 0.75)
				if off < 2.4: mask[k] = 1


func _mask_jetty(jt: Array) -> void:
	var pts: Array = jt[0]
	for n in pts.size() - 1:
		var a: Vector2 = pts[n]
		var b: Vector2 = pts[n + 1]
		if n == 0: a -= (b - a).normalized() * 3.0             # (run back onto the quay)
		var ab := b - a
		var r := Rect2(a, Vector2.ZERO).expand(b).grow(jt[2] + 1.0)
		for j in range(maxi(0, int((r.position.y - oz) / S)), mini(nz, int((r.end.y - oz) / S) + 1)):
			for i in range(maxi(0, int((r.position.x - ox) / S)), mini(nx, int((r.end.x - ox) / S) + 1)):
				var q := Vector2(ox + i * S, oz + j * S)
				var t := (q - a).dot(ab) / ab.length_squared()
				var last := n == pts.size() - 2
				if t < 0.0 or t > (1.0 - 0.8 / ab.length() if last else 1.0): continue
				if q.distance_to(a + ab * t) < float(jt[2]) - (0.75 if jt.size() < 6 else 0.42): mask[j * nx + i] = 1


func walkable(q: Vector2) -> bool:
	var i := int(round((q.x - ox) / S))
	var j := int(round((q.y - oz) / S))
	return i >= 0 and j >= 0 and i < nx and j < nz and mask[j * nx + i] == 1


## Worn earth, lanes and squares, as the open world's TownGround lays them, painted on the fine grid.
func paint() -> void:
	cover.resize(nx * nz)
	if streets:
		streets.maps()
		floor_ = TownFloor.of(pid, streets.sign_())          # (Stage 2.37)
		QuayWorks.fit(self)
		if not dips.is_empty(): for k in nx * nz: if qu[k] < 8.0: h[k] -= lowered(Vector2(ox + (k % nx) * S, oz + (k / nx) * S))
		return
	var a: Array = bp.ground
	var worn: Vector2 = loc(a[2][0])
	var wr: float = a[2][1]
	for j in nz:
		for i in nx:
			var d := Vector2(ox + i * S, oz + j * S).distance_to(worn)
			var v := clampf((1.0 - d / maxf(1.0, wr)) * 1.6, 0.0, 1.0) * 0.55
			cover[j * nx + i] = Color(0.0, 0.25, 0.0, v)
	for sq in a[1]:
		var c := loc(sq[0])
		var r: float = sq[1]
		_brush(Rect2(c, Vector2.ZERO).grow(r + 3.0), func(k: int, q: Vector2) -> void:
			var al := 1.0 - smoothstep(r - 0.5, r + 2.0, q.distance_to(c))
			_lay(k, float(sq[2]), 0.9, al))
	for ln in a[0]:
		var pts: Array = ln[0]
		var hw := float(ln[1]) * 0.5
		var pave := float(ln[2])
		for n in pts.size() - 1:
			var p0 := loc(pts[n])
			var p1 := loc(pts[n + 1])
			var ab := p1 - p0
			if ab.length() < 0.1: continue
			_brush(Rect2(p0, Vector2.ZERO).expand(p1).grow(hw + 2.0), func(k: int, q: Vector2) -> void:
				var t := clampf((q - p0).dot(ab) / ab.length_squared(), 0.0, 1.0)
				_lay(k, pave, 0.8, 1.0 - smoothstep(hw * 0.6, hw + 1.4, q.distance_to(p0 + ab * t))))
	# a trodden step before each door
	for b in buildings:
		var c: Vector2 = b.step + b.az * 0.6
		_brush(Rect2(c, Vector2.ZERO).grow(3.0), func(k: int, q: Vector2) -> void: _lay(k, cover[k].r, 0.7, 0.8 * (1.0 - smoothstep(0.9, 2.6, q.distance_to(c)))))


func _brush(r: Rect2, f: Callable) -> void:
	for j in range(maxi(0, int((r.position.y - oz) / S)), mini(nz, int((r.end.y - oz) / S) + 2)):
		for i in range(maxi(0, int((r.position.x - ox) / S)), mini(nx, int((r.end.x - ox) / S) + 2)):
			f.call(j * nx + i, Vector2(ox + i * S, oz + j * S))


func _lay(k: int, pave: float, wear: float, al: float) -> void:
	if al <= 0.0: return
	var c := cover[k]
	cover[k] = Color(lerpf(c.r, pave, al) if pave < c.r else maxf(c.r, pave * al), maxf(c.g, wear * al), 0.0, maxf(c.a, al))


## The edge of the walkable ground as short segments [a, b]: the smoothed mask's half-way contour (marching squares), so
## that one slides along it rather than catching on steps.
func rim() -> Array:
	var f := PackedFloat32Array()
	f.resize(nx * nz)
	for k in nx * nz: f[k] = mask[k]
	for pass_ in 2:
		var g2 := f.duplicate()
		for j in range(1, nz - 1):
			for i in range(1, nx - 1):
				var k := j * nx + i
				if mask[k] == mask[k - 1] and mask[k] == mask[k + 1] and mask[k] == mask[k - nx] and mask[k] == mask[k + nx] and f[k] == mask[k] and f[k - 1] == f[k] and f[k + 1] == f[k] and f[k - nx] == f[k] and f[k + nx] == f[k]: continue
				g2[k] = f[k] * 0.4 + (f[k - 1] + f[k + 1] + f[k - nx] + f[k + nx]) * 0.15
		f = g2
	var segs: Array = []
	for j in nz - 1:
		for i in nx - 1:
			var k := j * nx + i
			var a := f[k]
			var b := f[k + 1]
			var c := f[k + nx + 1]
			var d := f[k + nx]
			var m := int(a > 0.5) | (int(b > 0.5) << 1) | (int(c > 0.5) << 2) | (int(d > 0.5) << 3)
			if m == 0 or m == 15: continue
			var x := ox + i * S
			var z := oz + j * S
			var n := Vector2(x + S * _cut(a, b), z)
			var e := Vector2(x + S, z + S * _cut(b, c))
			var s := Vector2(x + S * _cut(d, c), z + S)
			var w := Vector2(x, z + S * _cut(a, d))
			match m:
				1, 14: segs.append([w, n])
				2, 13: segs.append([n, e])
				4, 11: segs.append([e, s])
				8, 7: segs.append([s, w])
				3, 12: segs.append([w, e])
				6, 9: segs.append([n, s])
				5: segs.append([w, n]); segs.append([e, s])
				10: segs.append([n, e]); segs.append([s, w])
	return segs


static func _cut(a: float, b: float) -> float:
	return clampf((0.5 - a) / (b - a), 0.0, 1.0) if absf(b - a) > 0.0001 else 0.5


# ------------------------------------------------------------------ who lives and works where
## Give the town's offices and shops a building each -- the likeliest one nearest where it belongs -- and a trade to some
## of the houses. `roles`: the keys of town.gd BUILDINGS.
func assign(rng: RandomNumberGenerator) -> void:
	var quay_mid: Vector2 = shore - out * 24.0
	var plaza: Vector2 = loc(g.terreiro[0]) if g.has("terreiro") else market
	var free := func(types: Array, near: Vector2) -> Dictionary:
		var best := {}
		var bd := INF
		for b in buildings:
			if b.role != "" or not (b.type in types): continue
			var d: float = (b.c as Vector2).distance_to(near)
			if d < bd:
				bd = d
				best = b
		return best
	var fixed: bool = layout != null and layout.finished()                    # (Stage 2.34: a finished plan has said who lives where, and what the town hasn't got)
	var give := func(role: String, types: Array, near: Vector2) -> void:
		if fixed: return
		if buildings.any(func(b): return b.role == role): return             # (Stage 2.26: the street plan has given it a house)
		var b: Dictionary = free.call(types, near)
		if b.is_empty(): b = free.call(["House_A", "House_B", "House_C", "House_D", "House_Flat_A", "House_Flat_B", "House_Tall", "Cottage_A", "Cottage_B"], near)
		if not b.is_empty():
			b.role = role
			b.key = role
	var sheds: Array = buildings.filter(func(b): return b.meta.type == "warehouse")
	for b in buildings:
		if b.meta.type == "church" and b.role == "": b.role = "Church"; b.key = "Church"; break
	if not sheds.is_empty() and layout == null:
		var s: Dictionary = sheds[sheds.size() / 2]
		s.role = "Shipyard"
		s.key = "Shipyard"
	for b in buildings:
		if b.meta.type == "palace": b.role = "Palace"; b.key = "Palace"
	if not buildings.any(func(b): return b.role == "Palace"): give.call("Palace", ["House_D"], plaza)
	give.call("Guild", ["House_D", "House_Flat_B"], market)
	give.call("Tavern", LARGE_HOUSES, quay_mid + side * 55.0)
	give.call("Inn", ["House_D", "House_A", "House_C"], quay_mid + side * 85.0)
	give.call("Outfitter", ["House_B", "House_A"], quay_mid + side * 30.0)
	give.call("Bank", ["House_A", "House_C"], market)
	if fixed: _name_doors()
	_foundry()
	var n := 0
	var shed_n := 0
	var tower_n := 0
	for b in buildings:
		if b.key != "": continue
		match b.meta.type:
			"warehouse": b.key = "Shed%d" % shed_n; b.role = "Store" if shed_n % 2 else "Timber"; shed_n += 1
			"tower": b.key = "Tower%d" % tower_n; b.role = "Guard"; tower_n += 1
			"church": b.key = "Chapel%d" % n; b.role = "Chapel"
			_:
				b.key = "Home%03d" % n
				n += 1
				if layout: continue                                   # (what is carried on in it goes by its zone)
				if rng.randf() < 0.42:
					var near_quay: bool = quay_at(b.c)[0] < 70.0 if not quay.is_empty() else false
					var t: Array = ["fisher", "cooper", "fisher", "chandler"] if near_quay and rng.randf() < 0.6 else ["weaver", "baker", "cobbler", "smith", "potter", "cooper", "weaver", "mercer"]
					b.trade = t[rng.randi() % t.size()]
	if fixed: return
	_shops()
	_captains_house()


## Stage 2.44: where guns are sold, in the towns one can walk in: in Lisbon the smithy nearest the shipyard, in Lagos the second storehouse, by the quay. (A village has none: there the port screen sells them.)
func _foundry() -> void:
	if buildings.any(func(b): return b.role == "Foundry"): return
	var best := {}
	var yard_ := shore
	for b in buildings: if b.role == "Shipyard": yard_ = b.c
	if pid == "lagos":
		for b in buildings: if b.key == "Store2": best = b
	elif layout != null:                                      # (and in the other Iberian towns, Stage 2.49)
		for b in buildings:
			if b.meta.has("open") or b.meta.has("doorless") and not b.meta.has("open_front"): continue          # (Stage 2.65: nor in a dyer's yard)
			if b.trade == "smith" and (best.is_empty() or (b.c as Vector2).distance_to(yard_) < (best.c as Vector2).distance_to(yard_)): best = b
	if best.is_empty(): return
	best.role = "Foundry"
	best.key = "Foundry"
	best.trade = ""


## Stage 2.34: a town may have two taverns, and three chapels: the first goes by its role, the next by "Tavern2"...
func _name_doors() -> void:
	var seen := {}
	for b in buildings:
		if b.role == "" or b.meta.type == "tower": continue
		seen[b.role] = int(seen.get(b.role, 0)) + 1
		b.key = b.role if seen[b.role] == 1 else "%s%d" % [b.role, seen[b.role]]


## Stage 1.89: two householders who have opened shop: an apothecary by the market, and a chartmaker by the Casa da Índia.
func _shops() -> void:
	var near := {"Apothecary": market, "Chartmaker": market}
	for b in buildings:
		if b.role == "Guild": near.Chartmaker = b.step
	for role: String in near:
		if buildings.any(func(b): return b.role == role): continue
		var best := {}
		var bd := INF
		for b in buildings:
			if b.role != "" or b.trade != "" or b.meta.type != "house" or not (b.meta.levels as Array).size() in [2, 3]: continue
			var d: float = (b.step as Vector2).distance_to(near[role])
			if d < bd:
				bd = d
				best = b
		if best.is_empty(): continue
		best.role = role
		best.key = role


## Stage 1.87: a small house of one room for the captain himself, a short walk from the tavern on the way to the quay.
func _captains_house() -> void:
	var tavern := Vector2.INF
	for b in buildings:
		if b.role == "Tavern": tavern = b.step
	if tavern == Vector2.INF: return
	var best := {}
	var bd := INF
	for b in buildings:
		if b.role != "" or b.trade != "" or b.meta.type != "house" or (b.meta.levels as Array).size() != 1: continue
		var d: float = (b.step as Vector2).distance_to(tavern)
		var q: float = absf(d - 60.0) + (quay_at(b.c)[0] * 0.3 if not quay.is_empty() else 0.0)
		if d > 35.0 and q < bd:
			bd = q
			best = b
	if best.is_empty(): return
	best.role = "Captain"
	best.key = "Captain"
