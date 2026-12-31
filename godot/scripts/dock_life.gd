class_name DockLife
extends Node3D
## Stage 2.62: the ships at a town's quay are lived in. From the quay a gangplank goes up to each of them (where data/gangways.json says one can come over her side), with steps down to her
## deck where the bulwark is high. The stevedores (townsfolk.gd) have places for their loads on her deck as well as along the quay, and go to and fro with crates, kegs and sacks; townspeople
## come aboard for a talk or a look about them, and go home again; and some of the captain's own hands take their ease aboard his ship: at dice round a crate, with a line over the side, mending,
## or leaning about, and now and then ashore for a word with somebody on the quay.
## This has where everything is; who goes where, and how, is the townsfolk's business. A place on a deck is one like any other ({pos, yaw, pose}) with "deck": which ship it is on. All of them
## are where the ship lies in a calm; what she rises and falls by is added last (Townsfolk.update).

const WIDE := 0.66
const REACH := 7.5                 # metres of water a plank may go over
const COPING := 0.18               # how much higher the edge of the quay is (quay_brush.gd)
const BROAD := 0.96                # how broad that edge is, from its brink inwards
const UNDER := 0.10                # what is under the top of a plank: its boards and the battens they are nailed to
const GUESTS := 2                  # ships put in for the day where a town has few of her own

static var _ways := {}

var town: TownWalk
var decks: Array = []              # {ship, type, own, rest (Transform3D), space, prof, foot, wait, head, inner, plank, using: [], berths, ring, looks, idle, dy, shut}


static func ways(type_id: String) -> Dictionary:
	if _ways.is_empty():
		var t: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/gangways.json"))
		if t is Dictionary: _ways = t
	return _ways.get(type_id, {})


# ------------------------------------------------------------------ who else is in port
## Ships in for the day, besides those the open world has at this quay: of the sort one buys here. [{type, nation, pos (in the town), heading}]; taken: [[pos, length]...] of those that lie here.
static func guests(plan: TownPlan, port: Dictionary, taken: Array) -> Array:
	var out: Array = []
	if plan.quay.size() < 4: return out
	var kinds: Array = (port.get("ships", []) as Array).filter(func(t: String) -> bool: return World.ships.has(t) and float(World.ships[t].length) > 9.0 and float(World.ships[t].length) < 32.0 and not ways(t).is_empty())
	if kinds.is_empty(): return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(port.id)) + int(Game.day / 5.0)
	var want := GUESTS - (taken.size() - 1)
	for d: Dictionary in plan.piers:                                             # (Stage 2.65: the small ones at the piers)
		if out.size() >= want: break
		var small: Array = kinds.filter(func(t: String) -> bool: return QuayWorks.low(t))
		if small.is_empty(): break
		var type: String = small[rng.randi() % small.size()]
		var st: Dictionary = World.ships[type]
		var at: Vector2 = (d.c as Vector2) + (d.n as Vector2) * (float(d.out) + QuayWorks.DEEP + 0.5 + float(st.beam) * 0.5)
		if taken.any(func(v: Array) -> bool: return (v[0] as Vector2).distance_to(at) < (float(v[1]) + float(st.length)) * 0.5 + 5.0): continue
		var way: Vector2 = (d.along as Vector2) * (1.0 if rng.randf() < 0.5 else -1.0)
		if not clear_water(plan, at, way, d.n, st): continue
		taken.append([at, float(st.length)])
		out.append({"type": type, "nation": port.nation, "pos": at, "heading": atan2(-way.x, -way.y)})
	if plan.dips.is_empty(): kinds = kinds.filter(func(t: String) -> bool: return not QuayWorks.too_low(t))
	if kinds.is_empty(): return out
	var order: Array = range(1, plan.quay.size() - 1)
	order.sort_custom(func(a: int, b: int) -> bool: return absf(plan.quay[a][2]) < absf(plan.quay[b][2]))
	for i: int in order:
		if out.size() >= want: break
		if absf(plan.quay[i][2]) > 95.0: break
		var type: String = kinds[rng.randi() % kinds.size()]
		var st: Dictionary = World.ships[type]
		var n: Vector2 = plan.quay[i][1]
		var at: Vector2 = plan.quay[i][0] + n * (1.5 + float(st.beam) * 0.5)
		if taken.any(func(v: Array) -> bool: return (v[0] as Vector2).distance_to(at) < (float(v[1]) + float(st.length)) * 0.5 + 5.0): continue
		var way := Vector2(-n.y, n.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		if not clear_water(plan, at, way, n, st): continue
		taken.append([at, float(st.length)])
		out.append({"type": type, "nation": port.nation, "pos": at, "heading": atan2(-way.x, -way.y)})
	return out


## Whether she has water under her there, and nothing of the quay or in the harbour touches her.
static func clear_water(plan: TownPlan, at: Vector2, way: Vector2, n: Vector2, st: Dictionary) -> bool:
	var off := plan.loc(Vector2.ZERO)
	for u: float in [-0.52, -0.3, 0.0, 0.3, 0.52]:
		for v: float in [-0.5, 0.0, 0.5]:
			var q := at + way * u * float(st.length) + n * v * float(st.beam) * (0.7 if absf(u) > 0.5 else 1.0)
			if World.height_at(q.x - off.x, q.y - off.y) > -0.35: return false
			if plan.quay_at(q)[1] > 0.6: return false                 # (over the stones)
			for d: Dictionary in plan.piers:                          # (Stage 2.65)
				var l := QuayWorks._of(d, q)
				if absf(l.x) < float(d.half) + 1.2 and l.y < float(d.out) + QuayWorks.DEEP + 0.25 and l.y > -4.0: return false
			for jt in plan.jetties:
				for k in (jt[0] as Array).size() - 1:
					if Geometry2D.get_closest_point_to_segment(q, jt[0][k], jt[0][k + 1]).distance_to(q) < 4.5: return false
	return true


## Those the open world has further off the quay (she has to steer clear of them there) lie nearer to it here: near enough for a plank.
static func alongside(plan: TownPlan, at: Vector2, heading: float, st: Dictionary) -> Vector2:
	if plan.quay.is_empty(): return at
	var best: Vector2 = plan.quay[0][0]
	var n := Vector2.ZERO
	for e: Array in plan.quay:
		if (e[0] as Vector2).distance_to(at) < best.distance_to(at) or n == Vector2.ZERO:
			best = e[0]
			n = e[1]
	var way := Vector2(-sin(heading), -cos(heading))
	if absf(way.dot(n)) > 0.3: return at
	for k in 30:
		var to := at - n * 0.25
		if (to - best).dot(n) < 1.4 + float(st.beam) * 0.5 or not clear_water(plan, to, way, n, st): break
		at = to
	return at


# ------------------------------------------------------------------ going aboard
## ships: town.gd's; own: the captain's.
func setup(p_town: TownWalk, ships: Array, own: Node3D) -> void:
	town = p_town
	for s: Dictionary in ships: add(s, own)


func add(s: Dictionary, own: Node3D) -> Dictionary:
	var type_id: String = s.get("type", Game.ship_type if Game.ship_type != "" else "barca")
	var w := ways(type_id)
	if w.is_empty() or not s.node.visible: return {}
	var node: Node3D = s.node
	var rest := Transform3D(Basis(Vector3.UP, node.rotation.y), Vector3(node.position.x, float(s.y), node.position.z))
	var guns := ShipGuns.on(_model(node))
	var D := DeckSpace.of(type_id, guns, ShipGear.stands(_model(node)))
	var d := {"ship": node, "s": s, "type": type_id, "own": node == own, "rest": rest, "space": D, "using": [], "berths": [], "ring": {}, "looks": [], "idle": [], "dy": 0.0, "shut": false, "k": decks.size()}
	_profile(d)
	if not _find_way(d, w): return {}
	_build(d)
	_places(d)
	decks.append(d)
	return d


static func _model(node: Node3D) -> Node3D:
	return node if node.find_child("DeckProfile", false, false) else (node.get_child(0) as Node3D if node.get_child_count() > 0 else node)


func _profile(d: Dictionary) -> void:
	var pts: Array = []
	var m: Node3D = d.ship
	var dp := m.find_child("DeckProfile", true, false)
	if dp:
		for c: Node3D in dp.get_children():
			var x := Transform3D()
			var n: Node = c
			while n != m:
				x = (n as Node3D).transform * x
				n = n.get_parent()
			pts.append(Vector2(x.origin.z, x.origin.y))
	pts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	d.prof = pts


## How high her deck is there (in her own space).
func deck_y(d: Dictionary, p: Vector2) -> float:
	var pts: Array = d.prof
	if pts.size() < 2: return 1.05
	var i := clampi(roundi((p.y - pts[0].x) / (pts[-1].x - pts[0].x) * (pts.size() - 1)), 0, pts.size() - 1)
	for l: Array in (d.space as DeckSpace).ladders:                            # (whoever is on a ladder at all is on its rungs)
		if p.y > l[1] and p.y < l[2] and absf(p.x - l[0]) < 0.45: return lerpf(l[3], l[4], (p.y - l[1]) / (l[2] - l[1]))
	return (d.space as DeckSpace).height(p, pts[i].y)


func at(d: Dictionary, p: Vector2, up := 0.0) -> Vector3:
	return (d.rest as Transform3D) * Vector3(p.x, deck_y(d, p) + up, p.y)


## Where the plank goes over her side, and where it stands on the quay.
func _find_way(d: Dictionary, w: Dictionary) -> bool:
	var x: Transform3D = d.rest
	var plan := town.plan
	var e: Array = plan.quay_at(Vector2(x.origin.x, x.origin.z)) if not plan.quay.is_empty() else []
	var n: Vector2 = town.ship_at.n
	var pier := {}
	for v: Dictionary in plan.piers:
		var l := QuayWorks._of(v, Vector2(x.origin.x, x.origin.z))
		if absf(l.x) < float(v.half) and l.y > float(v.out) and l.y < float(v.out) + 14.0: pier = v
	if not pier.is_empty(): n = pier.n
	elif not e.is_empty():
		var near := INF
		for q: Array in plan.quay:
			var far := (q[0] as Vector2).distance_to(Vector2(x.origin.x, x.origin.z))
			if far < near:
				near = far
				n = q[1]
	var side := "L" if (x.basis.inverse() * Vector3(-n.x, 0, -n.y)).x < 0.0 else "R"
	var sgn := -1.0 if side == "L" else 1.0
	# (Stage 2.68: not where a post of the pier stands in the way, if there is another place)
	var post: Array = QuayWorks.posts(pier, pier.timber) if not pier.is_empty() else []
	var clear_of := func(g: Array) -> bool:
		var at_ := x * Vector3(g[5], 0, g[0])
		var lx := QuayWorks._of(pier, Vector2(at_.x, at_.z)).x
		return absf(lx) < float(pier.half) - WIDE * 0.5 and post.all(func(v: float) -> bool: return absf(v - lx) > WIDE * 0.5 + 0.26)
	var ways_: Array = w.get(side, [])
	if not post.is_empty(): ways_ = ways_.filter(clear_of) + ways_.filter(func(g: Array) -> bool: return not clear_of.call(g))
	for g: Array in ways_:
		var inner := Vector2(g[1], g[0])
		if (d.space as DeckSpace).at(inner) == 0: continue                        # (a gun stands there)
		var head := x * Vector3(float(g[3]) - sgn * 0.12, float(g[4]) + 0.05, g[0])
		var out3 := x.basis * Vector3(sgn, 0, 0)
		var out := Vector2(out3.x, out3.z).normalized()
		var hull := Vector2(head.x, head.z) + out * absf(float(g[5]) - float(g[3]))
		var gap := -1.0
		for k in int(REACH / 0.15):
			if town.free_at(hull + out * k * 0.15):
				gap = k * 0.15
				break
		if gap < 0.0: continue
		var edge := hull + out * gap
		# (Stage 2.68: the plank lies ON the coping, or on the pier's edge, and rises or falls from there clear over both the stones and her side; from a tall ship it comes down to the stones
		# themselves where it passes over the coping. How high its two ends must be for that is worked out as it lies: _clear())
		d.over = []
		var under: Array = g[6] if g.size() > 6 else [g[4], g[4]]
		for i in under.size(): d.over.append([i * 0.1, float(under[i])])                # (metres out from its head, in her own space)
		d.stones = []
		d.out = out
		d.sgn = sgn
		d.inner = inner
		d.rail = Vector3(float(g[3]) - sgn * 0.12, float(g[4]) + UNDER, g[0])
		d.head = x * (d.rail as Vector3)
		var from := Vector2(head.x, head.z)
		var rim := town.brink(hull, out, gap + 1.5)
		var foot := Vector2.INF
		var lip := Vector2.INF
		d.steep = false
		d.flat = false
		if rim != Vector2.INF and not pier.is_empty():
			var top := town.ground_y(rim + out * 0.3)
			lip = rim + out * 0.75
			foot = rim + out * 1.25
			if town.free_at(foot + out * 0.4): foot += out * 0.4
			d.flat = true
			d.stones = [[from.distance_to(rim), top + 0.07], [from.distance_to(lip), top]]
			d.low = Vector3(lip.x, top + UNDER, lip.y)
		elif rim != Vector2.INF:
			var top := plan.deck(rim + out * 1.0) + COPING + 0.02
			if head.y < top - 0.75: continue
			d.stones = [[from.distance_to(rim), top], [from.distance_to(rim) + BROAD, top]]
			var g_in := town.ground_y(rim + out * (BROAD + 1.0))
			for far: float in [0.35, 0.8, 1.3, 1.9, 2.6, 3.6, 5.0, 7.0, 9.0, 11.5, 14.0]:                       # (all the way down to the stones, where that is clear of the coping and not too flat)
				var to := rim + out * (BROAD + far)
				var y := lerpf(g_in + UNDER * 0.6, head.y, (BROAD + far - BROAD) / (BROAD + far + from.distance_to(rim)))
				if y < top + UNDER or not town.free_at(to) or not town.free_at(to + out * 0.6): continue
				if (head.y - g_in) / from.distance_to(to) > 0.62: continue
				foot = to
				lip = to
				d.steep = true
				d.low = Vector3(to.x, g_in + UNDER * 0.6, to.y)
				break
			if not d.steep:
				lip = rim + out * ((BROAD - 0.22) if head.y > top + UNDER * 1.5 else 0.26)          # (going down to her: from the very brink, or its end would stand high in the air)
				d.low = Vector3(lip.x, top + UNDER, lip.y)
				for far: float in [0.42, 0.7, 1.0]:
					if foot == Vector2.INF and town.free_at(rim + out * (BROAD + far)): foot = rim + out * (BROAD + far)
		else:                                                                          # (a beach, or a bank: there is no edge to clear)
			var rise := absf(head.y - town.ground_y(edge + out * 0.8))
			for far: float in [maxf(1.25, rise * 1.9 - gap), 1.25, 2.0]:
				if foot == Vector2.INF and town.free_at(edge + out * far) and town.ground_y(edge + out * far) > 0.3: foot = edge + out * far
			if foot != Vector2.INF:
				lip = foot
				d.steep = true
				d.low = Vector3(foot.x, town.ground_y(foot) + UNDER * 0.6, foot.y)
		if foot == Vector2.INF or not town.free_at(foot): continue
		var ends := _clear(d, 0.0)
		if (ends[1] as Vector3).y - (d.head as Vector3).y > 0.8 or (ends[0] as Vector3).y - (d.low as Vector3).y > 0.6: continue          # (she has something in the way there)
		d.head = ends[1]
		d.low = ends[0]
		d.foot = Vector3(foot.x, town.ground_y(foot) + (0.0 if not d.steep else 0.06), foot.y)
		d.lip = (d.low as Vector3) if not d.steep else (d.foot as Vector3).lerp(d.head, 0.5)
		var wait := foot + out * 0.9 + out.rotated(PI * 0.5) * 0.7
		if not town.free_at(wait): wait = foot + out * 0.9
		if not town.free_at(wait): wait = foot + out * 0.5
		d.wait = Vector3(wait.x, town.ground_y(wait), wait.y)
		return true
	return false


## Where its two ends lie when she rides `dy` higher than in a calm: [low, head], raised just as far as it takes to clear her side and the stones.
func _clear(d: Dictionary, dy: float) -> Array:
	var head: Vector3 = (d.head as Vector3) + Vector3(0, dy, 0)
	var low: Vector3 = d.low
	var L := maxf(0.3, Vector2(head.x - low.x, head.z - low.z).length())
	var up: float = (d.rest as Transform3D).origin.y + dy
	for r in 8:
		for c: Array in d.over:
			var f: float = float(c[0]) / L
			if f > 1.0: break
			var lack := float(c[1]) + up + UNDER - lerpf(head.y, low.y, f)
			if lack <= 0.0: continue
			if f < 0.6: head.y += lack / (1.0 - f)
			else: low.y += lack / f
		for c: Array in d.stones:
			var f: float = float(c[0]) / L
			if f > 1.0: continue
			var lack := float(c[1]) + UNDER - lerpf(head.y, low.y, f)
			if lack <= 0.0: continue
			if f > 0.4: low.y += lack / f
			else: head.y += lack / (1.0 - f)
	return [low, head]


func _build(d: Dictionary) -> void:
	var from: Vector3 = d.low
	var long: float = (d.head as Vector3).distance_to(from) + 0.16
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3: HandProps._box(s, Vector3((i - 1) * WIDE / 3.0, -0.03, -long * 0.5 + 0.08), Vector3(WIDE / 3.0 - 0.012, 0.055, long), [HandProps.PALE, HandProps.PALE.darkened(0.07), HandProps.PALE.lightened(0.05)][i])
	for i in int(long / 0.42): HandProps._box(s, Vector3(0, 0.008, -0.25 - i * 0.42), Vector3(WIDE - 0.05, 0.026, 0.05), HandProps.WOOD)
	for e: float in [-1.0, 1.0]: HandProps._box(s, Vector3(e * WIDE * 0.36, -0.074, -long * 0.5 + 0.08), Vector3(0.07, 0.04, long - 0.4), HandProps.WOOD.darkened(0.1))
	var mi := MeshInstance3D.new()
	mi.name = "Gangplank"
	mi.mesh = s.commit()
	mi.material_override = HandProps._material()
	mi.visibility_range_end = 220.0
	add_child(mi)
	d.plank = mi
	# (the captain has no business up there: it is as a wall to him from where it leaves the quay)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDE, 2.2, maxf(0.6, long - (0.7 if d.steep else 0.2)))
	cs.shape = box
	cs.position = Vector3(0, 0.75, -(0.7 if d.steep else 0.2) - box.size.z * 0.5)
	body.add_child(cs)
	mi.add_child(body)
	_lay(d)
	if not d.steep:                                                  # (a block to step up by, against the coping; the plank's low end rests on a baulk)
		var b := SurfaceTool.new()
		b.begin(Mesh.PRIMITIVE_TRIANGLES)
		var bo := MeshInstance3D.new()
		var ground := town.ground_y(Vector2((d.foot as Vector3).x, (d.foot as Vector3).z))
		var top: float = d.stones[-1][1]
		var out3 := Vector3((d.out as Vector2).x, 0, (d.out as Vector2).y)
		var room := (d.low as Vector3).y - 0.055 - top
		if room > 0.01: HandProps._box(b, Vector3(0, top + room * 0.5 - ground, 0.06), Vector3(WIDE + 0.10, room, 0.12), HandProps.WOOD)
		if top - ground > 0.12:
			var edge := float(d.stones[-1][0]) - Vector2((d.head as Vector3).x - (d.low as Vector3).x, (d.head as Vector3).z - (d.low as Vector3).z).length()
			HandProps._box(b, Vector3(0, 0.045, -edge - 0.17), Vector3(WIDE, 0.09, 0.30), HandProps.PALE.darkened(0.05))
		bo.mesh = b.commit()
		bo.material_override = HandProps._material()
		bo.visibility_range_end = 120.0
		add_child(bo)
		bo.global_transform = Transform3D(Basis.looking_at(out3, Vector3.UP), Vector3((d.low as Vector3).x, ground, (d.low as Vector3).z))
		d.board = bo
	# steps down to her deck, where there is a drop
	var inner: Vector2 = d.inner
	var low := deck_y(d, inner)
	var rail: Vector3 = d.rail
	var drop := rail.y - low
	if drop > 0.42:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := maxi(1, int(ceil(drop / 0.30)) - 1)
		var run := minf(0.24, maxf(0.12, (absf(rail.x - inner.x) + 0.10) / n))
		for i in n:
			var h := drop * (i + 1.0) / (n + 1.0)
			var x: float = rail.x - float(d.sgn) * (0.10 + run * (n - i - 0.5))
			HandProps._box(t, Vector3(x, low + h - 0.02, rail.z), Vector3(run + 0.02, 0.04, WIDE - 0.06), HandProps.PALE)
			for e: float in [-1.0, 1.0]: HandProps._box(t, Vector3(x, low + (h - 0.04) * 0.5, rail.z + e * (WIDE * 0.5 - 0.07)), Vector3(run, h - 0.04, 0.045), HandProps.WOOD)
		var st := MeshInstance3D.new()
		st.name = "BoardingSteps"
		st.mesh = t.commit()
		st.material_override = HandProps._material()
		st.visibility_range_end = 120.0
		(d.ship as Node3D).add_child(st)
		d.steps = st


## The plank between the quay and her side, wherever she has got to.
func _lay(d: Dictionary) -> void:
	var e := _clear(d, d.dy)
	(d.plank as Node3D).global_transform = Transform3D(Basis.looking_at(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.UP), e[0])


## What there is to do on her deck, and where.
func _places(d: Dictionary) -> void:
	var D: DeckSpace = d.space
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(d.type) + int((d.foot as Vector3).x * 10.0)
	var reach := D.within_reach([d.inner])
	var cells: Array = []
	for j in D.nz:
		for i in D.nx:
			if D.at_cell(Vector2i(i, j)) == 2 and reach[j * D.nx + i] == 1 and (D.roof.is_empty() or D.roof[j * D.nx + i] != 2): cells.append(D.point(Vector2i(i, j)))
	var used: Array = [[d.inner, 1.0]]
	var clear := func(q: Vector2, r: float) -> bool: return used.all(func(u: Array) -> bool: return q.distance_to(u[0]) > float(u[1]) + r)
	var yaw_of := func(v: Vector2) -> float:                                    # (the way someone faces who looks along v in her space)
		var g: Vector3 = (d.rest as Transform3D).basis * Vector3(v.x, 0, v.y)
		return atan2(-g.x, -g.z)
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = cells[i]; cells[i] = cells[j]; cells[j] = t
	var room := cells.size() * D.cell * D.cell
	var level := deck_y(d, d.inner)
	if not d.own: cells = cells.filter(func(q: Vector2) -> bool: return absf(deck_y(d, q) - level) < 0.7)          # (nobody goes up a ladder with a cask, or in her Sunday skirts)
	# ---- four who stand together
	if room > 5.0:
		for r: float in [0.70, 0.58]:
			for c: Vector2 in cells:
				if not clear.call(c, 0.9): continue
				var turn := PI * 0.25
				var spots: Array = []
				for i in 4:
					var u := Vector2.from_angle(turn + i * TAU / 4.0)
					if D.at(c + u * r) != 2 or absf(deck_y(d, c + u * r) - deck_y(d, c)) > 0.12: break
					spots.append({"pos": at(d, c + u * r), "yaw": yaw_of.call(-u), "pose": "idle", "deck": d.k})
				if spots.size() < 4: continue
				var g := at(d, c)
				d.ring = {"c": Vector2(g.x, g.z), "kind": "own" if d.own else "deck", "spots": spots, "next": 0.0, "lines": 0, "who": -1}
				used.append([c, r + 0.3])
				break
			if not d.ring.is_empty(): break
	if d.own: _ease(d, cells, used, clear, yaw_of, room)
	else:
		# ---- and where loads are set down: to the sides, so that the middle stays clear
		var most := clampi(int(room / 4.0), 0, 5)
		var by_side := cells.duplicate()
		by_side.sort_custom(func(a: Vector2, b: Vector2) -> bool: return absf(a.x) - absf(a.y) * 0.03 > absf(b.x) - absf(b.y) * 0.03)
		for c: Vector2 in by_side:
			if d.berths.size() >= most: break
			var u := Vector2(-signf(c.x) if absf(c.x) > 0.3 else 0.0, 0.0)
			for v: Vector2 in ([u, Vector2(0, 1), Vector2(0, -1)] if u != Vector2.ZERO else [Vector2(0, 1), Vector2(0, -1)]):
				var stand := c + v * 0.62
				if D.at(stand) != 2 or not clear.call(c, 0.45) or not clear.call(stand, 0.2) or absf(deck_y(d, stand) - deck_y(d, c)) > 0.08: continue
				var yaw: float = yaw_of.call(-v)
				d.berths.append({"place": {"pos": at(d, stand), "yaw": yaw, "pose": "idle", "deck": d.k}, "ground": Transform3D(Basis(Vector3.UP, yaw), at(d, c)), "load": {}, "want": -1, "deck": d.k, "y": at(d, c).y})
				used.append([c, 0.5])
				used.append([stand, 0.35])
				break
	# ---- and by the rail, for a look about
	for c: Vector2 in cells:
		if d.looks.size() >= (3 if room > 14.0 else 1): break
		var v := Vector2(signf(c.x) if c.x != 0.0 else 1.0, 0)
		if D.at(c + v * 0.42) == 2 or not clear.call(c, 0.4): continue
		d.looks.append({"pos": at(d, c), "yaw": yaw_of.call(v), "pose": "idle", "deck": d.k, "does": ["gaze", "lookout", "lean_back", "crossed", "behind", "think"]})
		used.append([c, 0.35])


## The captain's own people taking their ease: round a crate with their mugs and dice; with a line over the seaward side; mending; or doing nothing much.
func _ease(d: Dictionary, cells: Array, used: Array, clear: Callable, yaw_of: Callable, room: float) -> void:
	var D: DeckSpace = d.space
	var flat := func(a: Vector2, b: Vector2) -> bool: return D.at(b) == 2 and absf(deck_y(d, a) - deck_y(d, b)) < 0.08
	var thing := func(kind: String, c: Vector2, turn: float) -> void:
		var it := HandProps.instance(kind)
		it.position = Vector3(c.x, deck_y(d, c), c.y)
		it.rotation.y = turn
		it.visibility_range_end = 120.0
		(d.ship as Node3D).add_child(it)
	if room > 7.0:
		for c: Vector2 in cells:
			if not clear.call(c, 0.75): continue
			var seats: Array = []
			for a: float in [0.0, 0.5, 1.0, 1.5]:
				var u := Vector2.from_angle(a * PI)
				if flat.call(c, c + u * 0.72): seats.append(u)
			if seats.size() < 2: continue
			thing.call("crate", c, 0.0)
			for u: Vector2 in seats.slice(0, 3):
				thing.call("keg", c + u * 0.74, 0.0)
				d.idle.append({"pos": at(d, c + u * 0.74), "yaw": yaw_of.call(-u), "pose": "sit", "deck": d.k, "seated": "drink" if d.idle.size() % 2 == 0 else ""})
			used.append([c, 1.0])
			break
	var fished := false
	for c: Vector2 in cells:
		if d.idle.size() >= 8: break
		if not clear.call(c, 0.42): continue
		var sea := Vector2(-float(d.sgn), 0)
		if not fished and signf(c.x) == sea.x and D.at(c + sea * 0.42) != 2 and absf(c.y) < 6.0:
			fished = true
			d.idle.append({"pos": at(d, c), "yaw": yaw_of.call(sea), "pose": "idle", "deck": d.k, "does": ["fish"]})
			used.append([c, 0.5])
		elif d.idle.size() < 7 and D.at(c + Vector2(0, 0.6)) == 2:
			var i: int = d.idle.size()
			d.idle.append({"pos": at(d, c), "yaw": yaw_of.call(Vector2.from_angle(c.x * 7.0 + c.y * 3.0)), "pose": "idle", "deck": d.k,
				"does": [["mend"], ["stretch", "yawn", "crossed", "lean_back"], ["coil"], ["crossed", "gaze", "hips", "yawn"], ["dance", "bounce", "clasp"], ["sew"]][i % 6]})
			used.append([c, 0.5])


## How many of the captain's hands are to be seen about her.
func hands() -> int:
	var all_ := 0
	for k: String in Game.crew_mix: all_ += int(Game.crew_mix[k])
	if Game.crew_mix.is_empty(): all_ = 8
	for d: Dictionary in decks:
		if d.own: return clampi(int(minf(float(all_), (d.idle.size() + d.looks.size() + d.ring.get("spots", []).size()) * 0.7)), 0, 8)
	return 0


# ------------------------------------------------------------------ the ways aboard
## From the quay to a place on her: [foot of the plank, head of it, her deck, ... the place].
func on(k: int, to: Vector3) -> PackedVector3Array:
	var d: Dictionary = decks[k]
	var out := PackedVector3Array([d.foot, d.lip, d.head])
	out.append_array(across(k, at(d, d.inner), to, true))
	return out


## And from where he is on her to the quay.
func off(k: int, from: Vector3) -> PackedVector3Array:
	var d: Dictionary = decks[k]
	var l: Vector3 = (d.rest as Transform3D).affine_inverse() * from
	if absf(l.x) > absf((d.rail as Vector3).x) - 0.1 and absf(l.z - (d.rail as Vector3).z) < 0.6 and signf(l.x) == float(d.sgn): return PackedVector3Array([d.foot])
	var out := across(k, from, at(d, d.inner), false)
	out.append_array([d.head, d.lip, d.foot])
	return out


func across(k: int, from: Vector3, to: Vector3, first: bool) -> PackedVector3Array:
	var d: Dictionary = decks[k]
	var inv := (d.rest as Transform3D).affine_inverse()
	var a := inv * from
	var b := inv * to
	var out := PackedVector3Array()
	if first: out.append(from)
	var was := Vector2(a.x, a.z)
	for q: Vector2 in (d.space as DeckSpace).way(was, Vector2(b.x, b.z)):
		var n := maxi(1, int(was.distance_to(q) / 0.10))                       # (a deck has a sheer to it, and ladders)
		var y0 := deck_y(d, was)
		var kept := was
		for i in range(1, n + 1):
			var v := was.lerp(q, float(i) / n)
			var y := deck_y(d, v)
			if i < n and v.distance_to(kept) < 0.45 and absf(y - y0) < 0.10: continue
			out.append(at(d, v))
			y0 = y
			kept = v
		was = q
	if out.is_empty() or out[-1].distance_to(to) > 0.02: out.append(to)
	return out


## Whether he may set foot on the plank: nobody is coming the other way, and there is room behind whoever goes before him.
func may_pass(k: int, p: Dictionary, up: bool) -> bool:
	var d: Dictionary = decks[k]
	if d.shut and up: return false
	for i in range(d.using.size() - 1, -1, -1):
		var u: Array = d.using[i]
		if is_same(u[0], p) or not on_plank(d, u[0], u[1]): d.using.remove_at(i)
		elif u[1] != up or (u[0].node as Node3D).global_position.distance_to(p.node.global_position) < 1.3: return false
	d.using.append([p, up])
	return true


func on_plank(d: Dictionary, p: Dictionary, up: bool) -> bool:
	if p.arrived or p.path.is_empty(): return false
	if up: return int(p.pi) >= int(p.on_at) and int(p.pi) <= int(p.on_at) + 3 and int(p.target.get("deck", -1)) == int(d.k)
	return int(p.pi) >= int(p.off_at) - 3 and int(p.pi) < int(p.off_at) + 1 and int(p.off_at) > 0


## Every frame, after the ships have moved.
func update(eye: Vector3) -> void:
	for d: Dictionary in decks:
		if d.shut: continue
		d.dy = (d.ship as Node3D).position.y - (d.rest as Transform3D).origin.y
		for b: Dictionary in d.berths:
			b.ground.origin.y = float(b.y) + float(d.dy)
			if not b.load.is_empty(): (b.load.node as Node3D).position.y = b.ground.origin.y
		if eye.distance_squared_to(d.foot) < 14400.0: _lay(d)


## The captain has another ship, or hers has had to make room: nobody goes aboard any more.
func shut(d: Dictionary) -> void:
	if d.shut: return
	d.shut = true
	if is_instance_valid(d.plank): d.plank.queue_free()
	d.plank = null
	if d.has("board"): d.board.queue_free()
