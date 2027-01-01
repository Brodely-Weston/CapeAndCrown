class_name TownWalk
extends Node3D
## Stage 1.78: a town to walk in, made from the town the open world has there (scripts/town_plan.gd works out the plan).
## The sea's quay, jetties, walls, trees and carts stand where they stand at sea; each house, church, shed and tower is
## replaced by its hollow twin (assets/towns/walk_buildings.glb) with a door, stairs and furnished rooms; the ground is
## laid again finely enough to walk on, and the country round it is the sea scene's own terrain.
## Rooms are furnished only near the player (NEAR_ROOMS) and cleared again (FAR_ROOMS); lights are few and near.
## (Stage 2.25: every building stands there in full from the first moment, however far off. Until then those past 75 m were
## the open world's sealed models, and changed into these as one came nearer; the whole town is only 340,000 triangles.)

const DOOR_LAYER := 8            # Stage 2.55: a shut door: the captain meets it, and who opens it for himself does not
const EDGE_LAYER := 2            # the unseen fence round the walkable area: people meet it, cameras and feet don't
const WHOLE_AT := 16.0           # past this a shut building is drawn as one mesh of the very same walls, roof and doors (_whole): nothing to be seen of it
const NEAR_ROOMS := 20.0
const FAR_ROOMS := 38.0
const TILE := 40                 # ground samples per drawn tile

var pid := "lisbon"
var plan := TownPlan.new()


## Stage 2.34: the plan, its layout and its streets know one another, so they would never be let go: some 20 MB for every time one went ashore.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or plan == null: return
	if plan.streets:
		plan.streets.plan = null
		plan.streets.lay = null
	if plan.layout: plan.layout.plan = null
	plan.layout = null
	plan.streets = null
var world: Node3D                # world coordinates: what the open world's scripts build goes here
var terrain: Node3D
var folk_data := {}              # what Townsfolk.setup() needs
var ship_at := {}                # where the player's ship lies: {pos, yaw, exit, spawn}
var guard := {}                 # Stage 2.68: posts, rounds and wall walks (town_guard.gd)
var lamps: Array[OmniLight3D] = []
var nav_ms := 0
var at_once := false             # no loading screen to wait behind (a scene launched directly)
var ms := {}                     # how long each stage took (tests)
var _parts := {}                 # building type -> {levels: [Mesh], roof: Mesh, door: Mesh, faces: PackedVector3Array}
var _furn := {}                  # furniture name -> Mesh
var _faces := PackedVector3Array()         # everything solid, for the navigation mesh
var _blocked := PackedByteArray()          # ground samples with something standing on them
var _trees: Array = []
var _k := 0
var _region: NavigationRegion3D
var _tiles := 0
var _nav_done := false
var _body: StaticBody3D


func steps() -> Array:
	return [["Drawing up the town…", 2.0, _step_plan], ["Raising the hills…", 3.0, _step_terrain], ["Laying the streets…", 2.0, _step_ground],
		["Raising the houses…", 3.0, _step_buildings], ["Setting out the market…", 1.0, _step_decor], ["Setting out the market…", 1.0, _step_pieces], ["Furnishing the rooms…", 1.0, _step_places],
		["Finding the way about…", 4.0, _step_nav]]


func _clock(name: String, t0: int) -> void:
	ms[name] = ms.get(name, 0.0) + (Time.get_ticks_usec() - t0) / 1000.0


# ------------------------------------------------------------------ the plan and the country round
func _step_plan() -> float:
	var t0 := Time.get_ticks_usec()
	var towns: Node3D = preload("res://scripts/towns.gd").new()
	plan.read(towns.blueprint(pid))
	towns.free()
	world = Node3D.new()
	world.name = "World"
	world.position = -Vector3(plan.origin.x, 0, plan.origin.y)
	add_child(world)
	_body = StaticBody3D.new()
	_body.name = "Solid"
	add_child(_body)
	_clock("blueprint", t0); t0 = Time.get_ticks_usec()
	plan.size_grid()
	plan.lay_terrain()
	_clock("terrain grid", t0); t0 = Time.get_ticks_usec()
	plan.shape_ground()
	_clock("shape", t0); t0 = Time.get_ticks_usec()
	plan.make_mask()
	_clock("mask", t0); t0 = Time.get_ticks_usec()
	plan.paint()
	_clock("paint", t0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pid + "roles")
	plan.assign(rng)
	_blocked.resize(plan.nx * plan.nz)
	return 1.0


func _step_terrain() -> float:
	if terrain == null:
		terrain = preload("res://scripts/terrain.gd").new()
		terrain.view_radius = minf(1900.0, Settings.view("terrain"))
		terrain.tree_range = minf(900.0, Settings.view("trees"))
		var r := plan.ground_rect()
		r.position += plan.origin
		var core := r.grow(-8.5)
		var deep := 3.5 if plan.canals == null else 14.0                # (clear of the canals' beds, also where one cuts through a rise: Amsterdam)
		terrain.dig = func(x: float, z: float) -> float: return deep if core.has_point(Vector2(x, z)) else 0.0
		terrain.tree_ok = _tree_ok
		world.add_child(terrain)
		terrain._mat.set_shader_parameter("world_offset", plan.origin)
	return terrain.prime([plan.origin])


## A tree of the country stands in town too, unless a house, a lane or the quay has taken its place.
func _tree_ok(x: float, z: float) -> bool:
	var q := Vector2(x, z) - plan.origin
	if not plan.ground_rect().grow(-2.0).has_point(q): return true
	if plan.layout and plan.inside_outline(q): return false                     # (inside the walls its trees are planted: Stage 2.26)
	for d: Vector2 in [Vector2.ZERO, Vector2(2.2, 0), Vector2(-2.2, 0), Vector2(0, 2.2), Vector2(0, -2.2)]:
		if plan.building_at(q + d) >= 0: return false
	var i := int((q.x - plan.ox) / plan.S)
	var j := int((q.y - plan.oz) / plan.S)
	var c := plan.cover[j * plan.nx + i]
	if c.g > 0.55 or (not plan.quay.is_empty() and plan.quay_at(q)[0] < plan.quay_w + 6.0): return false
	if absf(plan.raised(q)) > 0.35: return false
	_trees.append(q)
	return true


# ------------------------------------------------------------------ the ground
## Stage 2.53: under a building the ground is hollowed out, and from the first metre of that hollow it slopes up to the street outside. Where a wall stands a little within its own square of
## ground (a round tower, a corner cut across two squares) there was a slot along its foot, deep enough to fall into and too narrow to climb out of. Where nothing outside stands
## higher than the floor the hollow begins a metre further in.
func _brims() -> void:
	var nx := plan.nx
	for b in plan.buildings:
		plan._each_near(b, 0.0, func(k: int, _lx: float, _lz: float) -> void:
			if plan.inside[k] != b.n + 1 or plan.h[k] > b.y - 0.02: return
			var out_ := false
			for d: int in [1, -1, nx, -nx, nx + 1, nx - 1, 1 - nx, -1 - nx]:
				if plan.inside[k + d] == b.n + 1: continue
				if plan.inside[k + d] != 0 or plan.h[k + d] > b.y + 0.10: return
				out_ = true
			if out_: plan.h[k] = b.y - 0.02)


func _step_ground() -> float:
	var t0 := Time.get_ticks_usec()
	var nx := plan.nx
	var nz := plan.nz
	if _k == 0:
		_brims()
		var shape := CollisionShape3D.new()
		var hm := HeightMapShape3D.new()
		hm.map_width = nx
		hm.map_depth = nz
		var low := plan.h
		if plan.floor_:                                     # (Stage 2.37: the built ground is walked on itself; this stays under it, out of the way)
			low = low.duplicate()
			for j in nz:
				for i in nx:
					if not (plan.floor_.covers(i, j) and plan.floor_.covers(i - 1, j) and plan.floor_.covers(i, j - 1) and plan.floor_.covers(i - 1, j - 1)): continue
					# (Stage 2.53: at its edges only just under it: where it had been so all the way there was a trench along them, by towers and at the quay's ends, that nobody got out of)
					var deep := true
					for e: Vector2i in [Vector2i(-2, -2), Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, -2), Vector2i(-2, -1), Vector2i(1, -1), Vector2i(-2, 0), Vector2i(1, 0), Vector2i(-2, 1), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
						if not plan.floor_.covers(i + e.x, j + e.y): deep = false; break
					low[j * nx + i] -= 0.8 if deep else 0.05
			_floor()
		hm.map_data = low
		shape.shape = hm
		shape.position = Vector3(plan.ox + (nx - 1) * 0.5, 0, plan.oz + (nz - 1) * 0.5)
		_body.add_child(shape)
		_decks()
		if plan.wooden: add_child(QuayWorks.boards(plan))
		_canals()
		var over := WaterWalks.mesh(plan)
		if over != null:
			var wm := MeshInstance3D.new()
			wm.name = "WaterWalks"
			wm.mesh = over
			wm.material_override = Harbours.material()
			add_child(wm)
		_treads()
		_fence()
		_water()
	var tx := int(ceil((nx - 1) / float(TILE)))
	var tz := int(ceil((nz - 1) / float(TILE)))
	if _k >= tx * tz:
		_k = 0
		return 1.0
	var i0 := (_k % tx) * TILE
	var j0 := (_k / tx) * TILE
	var i1 := mini(nx - 1, i0 + TILE)
	var j1 := mini(nz - 1, j0 + TILE)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var w := i1 - i0 + 1
	var h := plan.h
	var deep := true
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * nx + i
			var y := h[k]
			if y > -3.0: deep = false
			v.append(Vector3(plan.ox + i, y, plan.oz + j))
			# (a building's own hollow under its floor doesn't bend the light at its foot)
			var l := h[k - 1] if i > 0 and plan.inside[k - 1] == 0 else y
			var r := h[k + 1] if i < nx - 1 and plan.inside[k + 1] == 0 else y
			var u := h[k - nx] if j > 0 and plan.inside[k - nx] == 0 else y
			var d := h[k + nx] if j < nz - 1 and plan.inside[k + nx] == 0 else y
			n.append(Vector3(l - r, 2.0, u - d).normalized())
			c.append(plan.cover[k])
	for j in j1 - j0:
		for i in i1 - i0:
			var a := j * w + i
			if plan.floor_ and plan.floor_.covers(i0 + i, j0 + j): continue
			idx.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
			var k := (j0 + j) * nx + i0 + i
			if plan.mask[k] + plan.mask[k + 1] + plan.mask[k + nx] + plan.mask[k + nx + 1] < (4 if plan.layout else 1): continue          # (Stage 2.49: no way is planned beyond where the captain can go)
			if plan.layout and minf(minf(h[k], h[k + 1]), minf(h[k + nx], h[k + nx + 1])) < 0.2: continue                   # (nor under a landing stage)
			if plan.inside[k] and plan.inside[k + 1] and plan.inside[k + nx] and plan.inside[k + nx + 1]: continue
			_faces.append_array([v[a], v[a + 1], v[a + w], v[a + 1], v[a + w + 1], v[a + w]])
	if not deep and not idx.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, _ground_mat())
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_k += 1
	_clock("ground", t0)
	return 0.99 * _k / (tx * tz)


## Stage 2.37: the ground that was built beforehand: to see, to walk on, and for the navigation mesh.
func _floor() -> void:
	var f := plan.floor_
	var mat := TownFloor.material(plan.streets.material())
	var kit: String = plan.layout.spec.kit if plan.layout else "iberia"
	if not f.greened and not kit in TownStreets.RAINED_ON and not TownStreets.WILDS.has(kit): mat.set_shader_parameter("lush", TownStreets.lush(kit))          # (Stage 2.76)
	for i in f.tiles.size():
		var mi := MeshInstance3D.new()
		mi.name = "Floor_%d" % i
		mi.mesh = f.tiles[i]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var faces := f.tiles[i].get_faces()
		_add_faces(faces)
		_faces.append_array(_within_edge(faces))
	for i in f.edging.size():
		var mi := MeshInstance3D.new()
		mi.name = "Edging_%d" % i
		mi.mesh = f.edging[i]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 130.0
		mi.visibility_range_end_margin = 10.0
		add_child(mi)


## Stage 2.51: of the built ground, what lies within the edge of the town. (The ways were laid to the very brink of the quay, three quarters of a metre past where the captain can go, and led one
## along the unseen edge there with a shoulder against it.)
func _within_edge(faces: PackedVector3Array) -> PackedVector3Array:
	if faces.is_empty(): return faces
	var a := Vector2i(1 << 20, 1 << 20)
	var b := -a
	for p in faces:
		a = Vector2i(mini(a.x, int(p.x - plan.ox)), mini(a.y, int(p.z - plan.oz)))
		b = Vector2i(maxi(b.x, int(p.x - plan.ox) + 1), maxi(b.y, int(p.z - plan.oz) + 1))
	var whole := true
	for j in range(maxi(0, a.y), mini(plan.nz, b.y + 1)):
		for i in range(maxi(0, a.x), mini(plan.nx, b.x + 1)):
			if plan.mask[j * plan.nx + i] == 0: whole = false; break
		if not whole: break
	if whole: return faces
	var out := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		if plan.walkable(Vector2(faces[i].x, faces[i].z)) and plan.walkable(Vector2(faces[i + 1].x, faces[i + 1].z)) and plan.walkable(Vector2(faces[i + 2].x, faces[i + 2].z)):
			out.append(faces[i]); out.append(faces[i + 1]); out.append(faces[i + 2])
	return out


var _gmat: ShaderMaterial
func _ground_mat() -> ShaderMaterial:
	if _gmat == null:
		_gmat = terrain._mat.duplicate()
		var o: ShaderMaterial = TownGround.material(plan.bp.ground[3]).duplicate()
		o.set_shader_parameter("world_offset", plan.origin)
		o.set_shader_parameter("sett_scale", 2.6)
		if plan.streets:                         # Stage 2.26: a town of streets
			_gmat.shader = preload("res://shaders/town_terrain.gdshader")
			_gmat.set_shader_parameter("street_map_b", plan.streets.map_b)
			_gmat.set_shader_parameter("map_rect", plan.streets.rect())
			o = plan.streets.material()
		_gmat.next_pass = o
	return _gmat


## Stage 2.49: on a steep hill the ground beside a house can lie deeper than its walls go down (three metres): there it stands on a plinth of masonry.
static func plinth(plan: TownPlan, b: Dictionary) -> float:
	var low := [b.y]
	plan._each_near(b, 1.6, func(k: int, lx: float, lz: float) -> void:
		if plan.inside[k] != b.n + 1 and TownPlan.stands_on(b, lx, lz, -1.6): low[0] = minf(low[0], plan.h[k]))
	return low[0]


func _plinths() -> void:
	if not plan.ramped(): return
	var f := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for b in plan.buildings:
		var low := plinth(plan, b)
		if low > b.y - 2.6: continue
		var parts: Array = b.parts if not b.parts.is_empty() else [[Vector2.ZERO, b.he]]
		for p: Array in parts:
			var ring := PackedVector2Array()
			if p[1] is Vector2: for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: ring.append((p[0] as Vector2) + e * ((p[1] as Vector2) + Vector2(0.06, 0.06)))
			else: for i in 14: ring.append((p[0] as Vector2) + Vector2.from_angle(i * TAU / 14.0) * (float(p[1]) + 0.06))
			var run := 0.0
			for i in ring.size():
				var u0: Vector2 = b.c + b.ax * ring[i].x + b.az * ring[i].y
				var r1 := ring[(i + 1) % ring.size()]
				var u1: Vector2 = b.c + b.ax * r1.x + b.az * r1.y
				var L := u0.distance_to(u1)
				var out_ := (u1 - u0).orthogonal().normalized()
				if out_.dot((u0 + u1) * 0.5 - (b.c + b.ax * (p[0] as Vector2).x + b.az * (p[0] as Vector2).y)) < 0.0: out_ = -out_
				var hi := b.y - 2.35 as float
				var v := [_v3(u0, low - 0.8), _v3(u1, low - 0.8), _v3(u1, hi), _v3(u0, hi)]
				var t := [Vector2(run, low - 0.8), Vector2(run + L, low - 0.8), Vector2(run + L, hi), Vector2(run, hi)]
				var turn := (v[2] - v[0] as Vector3).cross(v[1] - v[0] as Vector3).dot(_v3(out_, 0.0)) < 0.0
				for e: int in ([0, 2, 1, 0, 3, 2] if turn else [0, 1, 2, 0, 2, 3]):
					f.append(v[e])
					uv.append(t[e])
					uv2.append(Vector2(b.n, 0))
					n.append(_v3(out_, 0.0))
				run += L
	if f.is_empty(): return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = f
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Plinths"
	mi.mesh = mesh
	mi.material_override = plan.streets.material(2)
	add_child(mi)
	_add_faces(f)
	_faces.append_array(f)


## Stage 2.26: the steps of the steep lanes.
func _treads() -> void:
	_plinths()
	var st: Array = plan.streets.steps() if plan.streets else []
	if st.is_empty(): return
	var mi := MeshInstance3D.new()
	mi.name = "Steps"
	mi.mesh = st[0]
	mi.material_override = plan.streets.material(2)
	add_child(mi)
	_add_faces(st[1])
	_faces.append_array(st[1])


## Stage 2.52: the banks of its canals and the bridges over them.
func _canals() -> void:
	if plan.canals == null: return
	var mi := MeshInstance3D.new()
	mi.name = "Canals"
	mi.mesh = plan.canals.mesh()
	mi.material_override = Harbours.material()
	add_child(mi)
	var boat: Array = plan.layout.things.by.get("boat", []) if plan.layout.things else []
	boat = boat.filter(func(n: String) -> bool: return "gondola" in n) + boat
	if not boat.is_empty():
		var i_ := TownThings.info(boat[0])
		for x: Transform3D in plan.canals.moorings(i_.d, i_.w):
			var g := MeshInstance3D.new()
			g.mesh = TownThings.mesh(boat[0])
			g.transform = x
			g.visibility_range_end = 260.0
			add_child(g)
	var f := plan.canals.faces(0.0)
	_add_faces(f[0])
	_add_faces(f[1], true)
	f = plan.canals.faces(1.0)
	_faces.append_array(f[0])
	_faces.append_array(f[1])


## What is walked on but isn't ground: the quay's deck and the jetties, with a short slope up onto each.
func _decks() -> void:
	_add_faces(_deck_faces(0.0))
	_faces.append_array(_deck_faces(0.75))


## (in: how far within its edge. Stage 2.51: the ways over it keep as far from the brink as the captain has to: TownPlan.make_mask)
func _deck_faces(in_: float) -> PackedVector3Array:
	var f := PackedVector3Array()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void: _quad(f, a, b, c, d)
	for i in plan.quay.size() - 1:
		var a: Vector2 = plan.quay[i][0]
		var b: Vector2 = plan.quay[i + 1][0]
		var na: Vector2 = plan.quay[i][1]
		var nb: Vector2 = plan.quay[i + 1][1]
		if not plan.dips.is_empty() and minf(a.distance_to(plan.shore), b.distance_to(plan.shore)) < 24.0:          # (Stage 2.65: where it is lowered, in small pieces)
			for k in 4:
				for m in 7:
					var p: Array = []
					for e: Array in [[k, m], [k + 1, m], [k + 1, m + 1], [k, m + 1]]:
						var w: Vector2 = a.lerp(b, e[0] / 4.0) + na.lerp(nb, e[0] / 4.0).normalized() * lerpf(1.0 if in_ == 0.0 else -in_, -plan.quay_w, e[1] / 7.0)
						p.append(_v3(w, plan.deck(w)))
					quad.call(p[0], p[1], p[2], p[3])
			continue
		quad.call(_v3(a + na * (1.0 if in_ == 0.0 else -in_), plan.DECK), _v3(b + nb * (1.0 if in_ == 0.0 else -in_), plan.DECK), _v3(b - nb * plan.quay_w, plan.DECK), _v3(a - na * plan.quay_w, plan.DECK))
	for d: Dictionary in plan.piers: for v: Array in QuayWorks.faces(d, 0.0 if in_ == 0.0 else 0.5): quad.call(v[0], v[1], v[2], v[3])
	for b: Dictionary in plan.buildings:
		if not b.get("afloat", false): continue
		var v := WaterWalks.planks(b)
		quad.call(v[0], v[1], v[2], v[3])
	for jt in plan.jetties:
		var pts: Array = jt[0]
		var dirs: Array = jt[1]
		var hw: float = float(jt[2]) - in_
		var y: float = jt[3]
		var d0: Vector2 = dirs[0]
		var s0 := Vector2(-d0.y, d0.x) * hw
		var foot: Vector2 = pts[0] - d0 * (1.6 + in_ * 2.0)
		quad.call(_v3(foot - s0, plan.DECK - 0.02), _v3(foot + s0, plan.DECK - 0.02), _v3(pts[0] + s0 - d0 * 0.3, y), _v3(pts[0] - s0 - d0 * 0.3, y))
		quad.call(_v3(pts[0] - s0 - d0 * 0.3, y), _v3(pts[0] + s0 - d0 * 0.3, y), _v3(pts[0] + s0, y), _v3(pts[0] - s0, y))
		for i in pts.size() - 1:
			var sa := Vector2(-dirs[i].y, dirs[i].x) * hw
			var sb := Vector2(-dirs[i + 1].y, dirs[i + 1].x) * hw
			quad.call(_v3(pts[i] - sa, y), _v3(pts[i] + sa, y), _v3(pts[i + 1] + sb, y), _v3(pts[i + 1] - sb, y))
	return f


static func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## A quad facing up, whichever way round its corners come.
static func _quad(f: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if (b - a).cross(c - a).y > 0.0: f.append_array([a, c, b, a, d, c])
	else: f.append_array([a, b, c, a, c, d])


func _add_faces(f: PackedVector3Array, both := false, body: StaticBody3D = null) -> void:
	if f.is_empty(): return
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = both
	sh.set_faces(f)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	(body if body else _body).add_child(cs)


func _fence() -> void:
	var f := PackedVector3Array()
	for s in plan.rim():
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var lo := minf(plan.height(a), plan.height(b)) - 3.0
		var hi := maxf(maxf(plan.height(a), plan.height(b)), plan.DECK) + 6.0
		f.append_array([_v3(a, lo), _v3(b, lo), _v3(b, hi), _v3(a, lo), _v3(b, hi), _v3(a, hi)])
	var body := StaticBody3D.new()
	body.name = "Edge"
	body.collision_layer = EDGE_LAYER
	body.collision_mask = 0
	add_child(body)
	_add_faces(f, true, body)


var water_mat: ShaderMaterial
func _water() -> void:
	water_mat = ShaderMaterial.new()
	water_mat.shader = preload("res://shaders/town_water.gdshader")
	water_mat.set_shader_parameter("normal_tex", load("res://assets/textures/ocean_normal.png"))
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	var pm := PlaneMesh.new()
	pm.size = Vector2(4600, 4600)
	mi.mesh = pm
	mi.material_override = water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ------------------------------------------------------------------ buildings
static var _parts_kept := {}                # town kit -> what its buildings are made of (Stage 2.34)
static var _furn_kept := {}


static func _toon(src: MeshInstance3D) -> Mesh:
	var m: Mesh = src.mesh.duplicate()
	for i in m.get_surface_count(): m.surface_set_material(i, ToonMaterials.convert_material(m.surface_get_material(i)))
	return m


func _load_parts() -> void:
	var own: String = plan.layout.spec.kit + TownWalls.facing(plan.layout.spec) if plan.layout else ""
	if _parts_kept.has(own):
		_parts = _parts_kept[own]
		_furn = _furn_kept
		return
	var files := {}                          # (Stage 2.26: a culture's buildings are in its kit)
	for t: String in TownPlan.meta().buildings:
		var kit: String = TownPlan.meta().buildings[t].get("kit", "")
		if kit != "" and (plan.layout == null or plan.layout.spec.kit != kit): continue
		var more := kit + "+"                    # (Stage 2.52: a culture's foundations and side windows)
		if kit != "" and not files.has(more) and TownLayout.kit_of(kit).has("more"): files[more] = load(TownLayout.kit_of(kit).more).instantiate()
		if not files.has(kit): files[kit] = load(TownLayout.kit_of(kit).models if kit != "" else "res://assets/towns/walk_buildings.glb").instantiate()
		var s: Node = files[kit]
		var m: Dictionary = TownPlan.meta().buildings[t]
		if t != Props.bare(t):                # (Stage 2.58: a tower of stone, laid in brick)
			if plan.layout == null or t.trim_prefix(Props.bare(t)) != TownWalls.facing(plan.layout.spec): continue
			for mi: MeshInstance3D in s.find_children(Props.bare(t) + "_*", "MeshInstance3D", true, false):
				var twin := MeshInstance3D.new()
				twin.name = String(mi.name).replace(Props.bare(t), t)
				if Props.bare(t) == "Tower" and String(mi.name).begins_with("Tower_Square"): continue
				twin.mesh = Props.brick(mi.mesh, TownWalls.facing(plan.layout.spec))
				twin.transform = mi.transform
				s.add_child(twin)
				twin.owner = s if s.owner == null else s.owner
		var p := {"levels": [], "roof": null, "door": null, "faces": PackedVector3Array()}
		var f: PackedVector3Array = p.faces
		for k in (m.levels as Array).size():
			var mi := s.find_child("%s_L%d" % [t, k], true, false) as MeshInstance3D
			var ft: MeshInstance3D = files[more].find_child(t + "_Foot", true, false) if k == 0 and files.has(more) else null
			p.levels.append(_toon(mi) if ft == null else _joined(_toon(mi), _toon(ft)))
			f.append_array(_solid(mi.mesh.get_faces(), m, k))
			if ft != null and m.has("treads") and m.type != "pyramid": f.append_array(ft.mesh.get_faces())          # (Stage 2.58: the steps up to a porch go on below)
		# (for finding the way, a flight is a closed box with a link from its foot to its head: too narrow and steep for
		# the navigation mesh to run up it reliably)
		var plain := f.duplicate()
		for k in (m.stairs as Array).size():
			_stair_slope(f, m, k)
			var s_: Array = m.stairs[k]
			var y0: float = m.levels[k]
			plain.append_array(_box_faces(AABB(Vector3(float(s_[0]) + 0.35, y0, -float(s_[3])), Vector3(float(s_[2]) - float(s_[0]) - 0.7, float(m.levels[k + 1]) - y0 - 0.02, float(s_[3]) - float(s_[1])))).slice(12))
		if m.has("treads"):                      # (Stage 2.58: and up to the porch: tools/towns/kits/walk_kit.py)
			for r: Array in [m.treads] + (m.get("slopes", []) as Array):          # (Stage 2.74: a pyramid may have a stair on more than one side)
				var a_ := Vector3(r[0], r[1], r[2])
				var b_ := Vector3(r[3], r[4], r[5])
				var side_ := (b_ - a_).cross(Vector3.UP).normalized() * float(r[6])
				_quad(f, a_ - side_, a_ + side_, b_ + side_, b_ - side_)
				_quad(plain, a_ - side_, a_ + side_, b_ + side_, b_ - side_)
		p.faces = f
		p.plan = plain
		p.proud = _proud(plain, m) if m.has("sign") else PackedVector2Array()
		var roof := s.find_child(t + "_Roof", true, false) as MeshInstance3D
		if roof: p.roof = _toon(roof)
		var dm := s.find_child(t + "_Door", true, false) as MeshInstance3D
		if dm and m.has("sign"): p.door = _leaf(_toon(dm), m)
		elif dm: p.door = _toon(dm)
		p.sides = []
		for e: String in ["L", "R", "B"]:
			var sm := s.find_child("%s_Side%s" % [t, e], true, false) as MeshInstance3D
			if sm == null and files.has(more): sm = files[more].find_child("%s_Side%s" % [t, e], true, false) as MeshInstance3D
			if sm: p.sides.append([_toon(sm), {"L": Vector2(-1, 0), "R": Vector2(1, 0), "B": Vector2(0, -1)}[e]])
		p.whole = _whole(p, m)
		_parts[t] = p
	for f in files.values(): f.free()
	_parts_kept.clear()                      # (one town at a time)
	_parts_kept[own] = _parts
	if not _furn_kept.is_empty():
		_furn = _furn_kept
		return
	var s: Node = load("res://assets/towns/walk_furniture.glb").instantiate()
	for n: String in TownPlan.meta().furniture: _furn[n] = _toon(s.find_child(n, true, false))
	s.free()
	_furn_kept = _furn


## Stage 2.52: a culture kit has its door where it stands in the house: here it is a leaf that hangs from its edge.
static func _leaf(mesh: Mesh, m: Dictionary) -> ArrayMesh:
	var out := ArrayMesh.new()
	var x := Transform3D(Basis(), -Vector3(m.doors[0].x, m.levels[0], TownPlan.wall_face(m) - (0.2 if m.has("porch") else 0.16)))
	for i in mesh.get_surface_count():
		var st := SurfaceTool.new()
		st.append_from(mesh, i, x)
		st.commit(out)
		out.surface_set_material(i, mesh.surface_get_material(i))
	return out


static func _joined(a: ArrayMesh, b: ArrayMesh) -> ArrayMesh:
	for i in b.get_surface_count():
		a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.surface_get_arrays(i))
		a.surface_set_material(a.get_surface_count() - 1, b.surface_get_material(i))
	return a


## Stage 2.76: where a house that stands open lies lower than the ground before it, the cut edge of that ground, from the top of it down to the floor. (One had looked in under the street there.)
func _bank(b: Dictionary) -> void:
	var st: SurfaceTool = null
	var floor_: float = b.y + float(b.meta.levels[0])
	var he: Vector2 = b.he - Vector2(0.10, 0.10)
	var c: Array = [Vector2(-he.x, -he.y), Vector2(he.x, -he.y), Vector2(he.x, he.y), Vector2(-he.x, he.y)]
	for i in 4:
		var n := maxi(2, int((c[i] as Vector2).distance_to(c[(i + 1) % 4]) / 0.5))
		for k in n:
			var v: Array = []
			var over := false
			for u: float in [float(k) / n, float(k + 1) / n]:
				var l: Vector2 = (c[i] as Vector2).lerp(c[(i + 1) % 4], u)
				var q: Vector2 = b.c + b.ax * l.x + b.az * l.y
				var y := plan.height(q)
				over = over or y > floor_ - 0.02
				v.append(_v3(q, maxf(y + 0.015, floor_ - 0.24)))
				v.append(_v3(q, floor_ - 0.25))
			if not over: continue
			if st == null:
				st = SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for e: Array in [[0, 1, 3, 0, 3, 2], [0, 3, 1, 0, 2, 3]]:                          # (from within and from without)
				for j: int in e:
					st.set_uv(Vector2((v[j] as Vector3).x + (v[j] as Vector3).z, (v[j] as Vector3).y) * 0.5)
					st.add_vertex(v[j])
	if st == null: return
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Bank"
	mi.mesh = st.commit()
	mi.material_override = ToonMaterials.make(Color(0.40, 0.29, 0.19))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## A building of this type with its doors shut, all in one: a surface for each material, instead of some for every storey, the roof and each leaf.
static func _whole(p: Dictionary, m: Dictionary) -> ArrayMesh:
	var by := {}                             # material and make-up -> SurfaceTool
	var mats := {}
	var add := func(mesh: Mesh, x: Transform3D) -> void:
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			var k := "%d %d" % [mat.get_instance_id() if mat else 0, mesh.surface_get_format(i) & 0xFF]
			if not by.has(k):
				by[k] = SurfaceTool.new()
				mats[k] = mat
			(by[k] as SurfaceTool).append_from(mesh, i, x)
	for l: Mesh in p.levels: add.call(l, Transform3D())
	if p.roof: add.call(p.roof, Transform3D())
	if p.door: for d in m.doors: add.call(p.door, Transform3D(Basis(Vector3.UP, 0.0 if d.dir > 0 else PI), Vector3(d.x, m.levels[0], TownPlan.wall_face(m) - (0.2 if m.has("porch") else 0.16))))
	var out := ArrayMesh.new()
	for k: String in by:
		(by[k] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mats[k])
	return out


## A storey's faces without its stairs' treads (a slope is walked on instead).
## Stage 2.52: where a house has something at the height of a man out before its walls (a shop's counter, a porch's posts, a stair up the side): a point every few decimetres,
## in its own measure, so that people's ways go round it.
func _proud(faces: PackedVector3Array, m: Dictionary) -> PackedVector2Array:
	var seen := {}
	var hx := float(m.size[0]) * 0.5 + 0.12
	var hz := float(m.size[1]) * 0.5 + 0.12
	var door := float(m.door[0])
	var way_ := float(m.door[1]) * 0.5 + 0.35
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		if minf(a.y, minf(b.y, c.y)) > 1.85 or maxf(a.y, maxf(b.y, c.y)) < 0.4: continue
		if maxf(absf(a.x), maxf(absf(b.x), absf(c.x))) < hx and maxf(absf(a.z), maxf(absf(b.z), absf(c.z))) < hz: continue
		var n := clampi(int(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.3) + 1, 1, 24)
		for u in n + 1:
			for w in n + 1 - u:
				var p := a + (b - a) * (float(u) / n) + (c - a) * (float(w) / n)
				if p.y < 0.4 or p.y > 1.85 or (absf(p.x) < hx and absf(p.z) < hz): continue
				if p.z > 0.0 and absf(p.x - door) < way_: continue
				seen[Vector2i(roundi(p.x / 0.3), roundi(p.z / 0.3))] = true
	var out := PackedVector2Array()
	for e: Vector2i in seen: out.append(Vector2(e) * 0.3)
	return out


func _solid(faces: PackedVector3Array, m: Dictionary, level: int) -> PackedVector3Array:
	var boxes: Array = []
	if level < (m.stairs as Array).size():
		var s: Array = m.stairs[level]
		# (Stage 2.76: not as far as the wall behind the flight. That had been taken away with the treads, and whoever pressed against it on the stair slid into the thickness of the wall and stuck there)
		boxes.append(AABB(Vector3(s[0] - 0.1, float(m.levels[level]) + 0.005, -float(s[3]) + 0.015), Vector3(s[2] - s[0] + 0.2, float(m.levels[level + 1]) - float(m.levels[level]) + 0.02, s[3] - s[1] - 0.03)))
	if boxes.is_empty(): return faces
	var out := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		if boxes[0].has_point((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0): continue
		out.append(faces[i]); out.append(faces[i + 1]); out.append(faces[i + 2])
	return out


func _stair_slope(f: PackedVector3Array, m: Dictionary, k: int) -> void:
	var s: Array = m.stairs[k]
	var y0: float = m.levels[k]
	var y1: float = m.levels[k + 1]
	var n := maxi(8, int(round((y1 - y0) / 0.2)))
	var run: float = (float(s[2]) - float(s[0])) / n
	var going := float(s[4])
	var xa: float = s[0] if going > 0 else s[2]
	var xb: float = s[2] if going > 0 else s[0]
	var foot := xa - going * run
	var head := xb - going * run
	var za := -float(s[3])
	var zb := -float(s[1])
	_quad(f, Vector3(foot, y0, za), Vector3(foot, y0, zb), Vector3(head, y1, zb), Vector3(head, y1, za))
	_quad(f, Vector3(head, y1, za), Vector3(head, y1, zb), Vector3(xb, y1, zb), Vector3(xb, y1, za))
	# closed in beneath, so nobody walks through them
	for z in [za, zb]:
		f.append_array([Vector3(foot, y0, z), Vector3(head, y0, z), Vector3(head, y1, z), Vector3(foot, y0, z), Vector3(head, y1, z), Vector3(head, y0, z)])
	if k > 0 and m.stairs[k - 1] == s: return              # (Stage 2.52: straight over the flight below, whose head is here: one comes out under this one's upper end)
	f.append_array([Vector3(xb, y0, za), Vector3(xb, y0, zb), Vector3(xb, y1 - 0.02, zb), Vector3(xb, y0, za), Vector3(xb, y1 - 0.02, zb), Vector3(xb, y0, zb)])
	f.append_array([Vector3(xb, y0, za), Vector3(xb, y1 - 0.02, zb), Vector3(xb, y1 - 0.02, za), Vector3(xb, y0, za), Vector3(xb, y1 - 0.02, za), Vector3(xb, y1 - 0.02, zb)])


func _step_buildings() -> float:
	var t0 := Time.get_ticks_usec()
	if _parts.is_empty(): _load_parts()
	if _k >= plan.buildings.size():
		_k = 0
		return 1.0
	var b: Dictionary = plan.buildings[_k]
	var m: Dictionary = b.meta
	var p: Dictionary = _parts[b.type]
	var at := Transform3D(b.xf.basis, Vector3(b.xf.origin.x, b.y, b.xf.origin.z))
	b.at = at
	b.inv = at.affine_inverse()
	var node := Node3D.new()
	node.transform = at
	node.name = b.key
	add_child(node)
	b.node = node
	if m.has("head"): _is_low(b)
	b.levels = []
	b.leaves = []
	b.open = 0.0
	b.want = 0.0
	var bare: Array = range((p.sides as Array).size()).filter(func(i: int) -> bool: return side_open(plan, b, p.sides[i][1])) if plan.layout else []          # (Stage 2.26: windows where no other house stands against it)
	var o := TownWindows.opened(p, m, bare) if not bare.is_empty() and m.has("inner") else {}          # (Stage 2.76: with holes in the walls for them)
	b.side_wins = o.get("wins", [])
	for k in p.levels.size(): b.levels.append(_piece(node, o.levels[k] if not o.is_empty() else p.levels[k], b.tint))
	b.roof = _piece(node, p.roof, b.tint) if p.roof else null
	for d in (m.doors if p.door else []):
		var leaf := _piece(node, p.door, b.tint)
		leaf.position = Vector3(d.x, m.levels[0], (b.front - float(m.get("porch", 0.0))) / at.basis.z.length() - (0.2 if m.has("porch") else 0.16))
		leaf.rotation.y = 0.0 if d.dir > 0 else PI
		b.leaves.append([leaf, float(d.dir)])
	b.ajar = false                    # (Stage 2.55: opened by the captain, and left so)
	b.shutter = null
	if not (b.leaves as Array).is_empty():
		var db := StaticBody3D.new()
		db.collision_layer = DOOR_LAYER
		db.collision_mask = 0
		var ds := CollisionShape3D.new()
		var dbx := BoxShape3D.new()
		var sc := at.basis.get_scale()
		dbx.size = Vector3((float(m.door[1]) + 0.12) * sc.x, (float(m.door[2]) + 0.1) * sc.y, 0.14)
		ds.shape = dbx
		db.add_child(ds)
		add_child(db)
		var mid := at * Vector3(float(m.door[0]) if m.has("sign") else 0.0, float(m.levels[0]) + float(m.door[2]) * 0.5, (b.leaves[0][0] as Node3D).position.z)
		db.global_transform = Transform3D(at.basis.orthonormalized(), mid)
		b.shutter = ds
	b.sides = []
	for i: int in bare.size(): b.sides.append(_piece(node, o.sides[i] if not o.is_empty() else p.sides[bare[i]][0], b.tint))
	b.whole = _piece(node, o.whole if not o.is_empty() else p.whole, b.tint)
	b.whole.visible = false
	# Stage 2.26, for the sake of three hundred houses: its shadow is cast by one plain mesh of the same shape, not by every moulding apart; and what
	# stands behind it isn't drawn at all
	for n: MeshInstance3D in b.levels + b.sides + [b.whole] + ([b.roof] if b.roof else []): n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not p.has("shade"): p.shade = shade_mesh(p.whole)
	var sh := MeshInstance3D.new()
	sh.mesh = p.shade
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	node.add_child(sh)
	if m.type in ["house", "warehouse", "church"] and not m.has("open"):
		var oc := OccluderInstance3D.new()
		var bx := BoxOccluder3D.new()
		bx.size = Vector3(float(m.size[0]) - 0.5, float(m.get("height", 3.0)) + 0.8, float(m.size[1]) - 0.7)
		if m.has("sign"):                      # (Stage 2.52: no more than its rooms: it may have an arcade before it, or stand open)
			bx.size.x = float(m.inner[2]) - float(m.inner[0])
			bx.size.z = float(m.inner[3]) - float(m.inner[1])
			oc.position = Vector3(float(m.inner[0]) + float(m.inner[2]), 0, -float(m.inner[1]) - float(m.inner[3])) * 0.5
		oc.occluder = bx
		oc.position.y = bx.size.y * 0.5 - 1.0
		node.add_child(oc)
		b.occluder = oc
	if (m.has("open") or m.has("doorless") or m.has("open_front")) and (b.parts as Array).is_empty(): _bank(b)
	# walls and floors, and a slope up to the doorstep
	var f: PackedVector3Array = p.faces.duplicate()
	var hw: float = m.door[1] * 0.5 + 0.25
	var z: float = b.front / at.basis.z.length()
	var dx := float(m.door[0]) if m.has("sign") else 0.0
	var x0 := dx - hw
	var x1 := dx + hw
	if m.has("hall_x"):                       # all along a loggia
		x0 = m.hall_x
		x1 = m.inner[2]
		z -= 0.1
	var z2 := 0.5 + (float(m.get("porch", 0.0)) if m.has("sign") else 0.0)
	if m.has("sill"): z2 = maxf(z2, 1.3)                             # (Stage 2.71: over the threshold of a court's gate, as far as its yard: a hole was left there)
	var sill: float = m.get("sill", m.levels[0])                     # (Stage 2.65: a temple whose hall stands high within its court has its gate on the ground)
	_quad(f, Vector3(x0, -0.06, z + 1.0), Vector3(x1, -0.06, z + 1.0), Vector3(x1, sill, z + 0.16), Vector3(x0, sill, z + 0.16))
	_quad(f, Vector3(x0, sill, z + 0.16), Vector3(x1, sill, z + 0.16), Vector3(x1, sill, z - z2), Vector3(x0, sill, z - z2))
	if m.has("sign"):                         # (Stage 2.52: and down at either side of it, so that nobody who cuts the corner catches his foot)
		var up: float = sill
		for e: Array in [[x0, -0.7], [x1, 0.7]]:
			var ox: float = float(e[0]) + float(e[1])
			_quad(f, Vector3(e[0], up, z + 0.16), Vector3(e[0], up, z - 0.05), Vector3(ox, -0.06, z - 0.05), Vector3(ox, -0.06, z + 0.55))
			_quad(f, Vector3(e[0], up, z + 0.16), Vector3(e[0], -0.06, z + 1.0), Vector3(lerpf(e[0], ox, 0.5), -0.06, z + 0.80), Vector3(ox, -0.06, z + 0.55))
	for e: Array in m.get("ramps", []):       # (Stage 2.65: and up the steps of a temple's platform)
		var a0 := float(e[0]) - float(e[1])
		var a1 := float(e[0]) + float(e[1])
		_quad(f, Vector3(a0, e[3], -float(e[2])), Vector3(a1, e[3], -float(e[2])), Vector3(a1, e[5], -float(e[4])), Vector3(a0, e[5], -float(e[4])))
	if at.basis.get_scale().is_equal_approx(Vector3.ONE):            # (Stage 2.26: one shape for all of a type)
		if not p.has("shape"):
			p.shape = ConcavePolygonShape3D.new()
			(p.shape as ConcavePolygonShape3D).set_faces(p.faces)
		var cs := CollisionShape3D.new()
		cs.shape = p.shape
		cs.transform = at
		_body.add_child(cs)
		_add_faces(at * f.slice(p.faces.size()))
	else: _add_faces(at * f)
	f = f.slice(p.faces.size())
	_faces.append_array(at * p.plan)
	_faces.append_array(at * f)
	for k in (m.stairs as Array).size():
		var s: Array = m.stairs[k]
		var mid := -(float(s[1]) + float(s[3])) * 0.5
		var up := float(s[4]) > 0.0
		var ln := NavigationLink3D.new()
		var lo := (float(m.inner[0]) + float(s[0])) * 0.5            # the landings at either end
		var hi := (float(m.inner[2]) + float(s[2])) * 0.5
		if lo < float(s[0]) - 0.6: lo = float(s[0]) - 0.6
		if hi > float(s[2]) + 0.6: hi = float(s[2]) + 0.6
		ln.start_position = at * Vector3(lo if up else hi, m.levels[k], mid)
		ln.end_position = at * Vector3(hi if up else lo, m.levels[k + 1], mid)
		add_child(ln)
	for e: Array in m.get("ramps", []):          # (Stage 2.65: a seam of the walking map may run right along the top of the steps)
		var way_ := signf(float(e[4]) - float(e[2]))
		for off: Vector2 in [Vector2(0.0, 0.0), Vector2(0.4, 0.5), Vector2(-0.4, 0.5)]:
			var rl := NavigationLink3D.new()
			rl.start_position = at * Vector3(float(e[0]) + off.x, e[3], -float(e[2]) + (0.3 + off.y) * way_)
			rl.start_position.y = maxf(rl.start_position.y - 0.4, ground_y(Vector2(rl.start_position.x, rl.start_position.z)))
			rl.end_position = at * Vector3(float(e[0]) + off.x * 0.8, e[5], -float(e[4]) - 0.5 * way_)
			add_child(rl)
	if m.has("treads"):                          # (Stage 2.58: from the ground, wherever that is beside this house, up to its porch)
		var a_ := at * Vector3(m.treads[0], m.treads[1], m.treads[2])
		var b_ := at * Vector3(m.treads[3], m.treads[4], m.treads[5])
		var foot_ := a_
		for i in 40:
			var q := b_.lerp(a_, i / 39.0)
			if q.y <= ground_y(Vector2(q.x, q.z)) + 0.05:
				foot_ = q
				break
		var flat_ := Vector3(a_.x - b_.x, 0.0, a_.z - b_.z).normalized()
		var wide_ := flat_.cross(Vector3.UP)
		for e: Vector3 in [Vector3(0.0, 0.45, 0.35), Vector3(0.45, 0.9, 0.85), Vector3(-0.45, 0.9, 0.85)]:          # (three ways to come at it: with one, a pot or a bank at its foot had shut the whole house. Stage 2.71)
			var ln := NavigationLink3D.new()
			ln.start_position = foot_ + flat_ * e.y + wide_ * e.x
			ln.start_position.y = ground_y(Vector2(ln.start_position.x, ln.start_position.z))
			ln.end_position = b_ - flat_ * e.z + wide_ * e.x
			add_child(ln)
	for e: Vector2 in p.get("proud", PackedVector2Array()):
		var w: Vector3 = at * Vector3(e.x, 0.0, e.y)
		var i0 := int(round(w.x - plan.ox))
		var j0 := int(round(w.z - plan.oz))
		if i0 >= 0 and j0 >= 0 and i0 < plan.nx and j0 < plan.nz and Vector2(plan.ox + i0, plan.oz + j0).distance_to(Vector2(w.x, w.z)) < 0.6 and plan.inside[j0 * plan.nx + i0] == 0: _blocked[j0 * plan.nx + i0] = 1
	b.fit = TownRooms.furnish(b, hash(pid + b.key), plan.layout.things if plan.layout else null, plan.layout != null and plan.layout.spec.kit == "iberia", (plan.layout.kit as Dictionary).merged({"faith_here": faith()}) if plan.layout else {})
	b.room = null
	for it in b.fit.items:
		if it[0] == "chain": continue
		var fm: Dictionary = TownPlan.furn(it[0])
		if fm.solid: _faces.append_array(at * (Transform3D(Basis(Vector3.UP, it[2]), it[1]) * (TownSolids.faces(_room_name(it[0])) if TownSolids.has(_room_name(it[0])) else _box_faces(_box_of(fm, 1.0)))))
	_k += 1
	_clock("buildings", t0)
	return 0.99 * _k / plan.buildings.size()


## Is there nobody's house against this side of it? (which: (-1, 0) its left, (1, 0) its right, (0, -1) its back.)
static func side_open(plan_: TownPlan, b: Dictionary, which: Vector2) -> bool:
	for y: float in [-0.36, 0.0, 0.36]:
		var q: Vector2 = b.c + (b.ax * (b.he.x + 0.6) * which.x + b.az * b.he.y * 2.0 * y if which.x != 0.0 else b.az * (b.he.y + 0.6) * which.y + b.ax * b.he.x * 2.0 * y)
		if plan_.layout.occ(q) != 1: return true
	return false


func _piece(parent: Node3D, mesh: Mesh, tint: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_instance_shader_parameter("inst_tint", tint)
	mi.lod_bias = 8.0                      # (their mouldings, frames and shutters stay on them too)
	parent.add_child(mi)
	return mi


## A piece of furniture's solid box in its own frame. (`least`: tall enough that nobody plans a way over it.)
static func _box_of(fm: Dictionary, least := 0.0) -> AABB:
	var d: float = fm.d
	var h := clampf(float(fm.h), least, 2.0)
	var o: Vector2 = fm.get("off", Vector2.ZERO)                        # (Stage 2.34: a thing needn't stand in the middle of its own measure)
	return AABB(Vector3(-float(fm.w) * 0.5 + o.x, 0, 0.0 if fm.kind == "wall" else -d * 0.5 + o.y), Vector3(fm.w, h, d))


static func _room_name(n: String) -> String:
	return n if TownThings.is_thing(n) else "room:" + n


static func _box_faces(b: AABB) -> PackedVector3Array:
	var a := b.position
	var e := b.end
	var p := [Vector3(a.x, a.y, a.z), Vector3(e.x, a.y, a.z), Vector3(e.x, a.y, e.z), Vector3(a.x, a.y, e.z), Vector3(a.x, e.y, a.z), Vector3(e.x, e.y, a.z), Vector3(e.x, e.y, e.z), Vector3(a.x, e.y, e.z)]
	var f := PackedVector3Array()
	for q in [[4, 5, 6, 7], [3, 2, 1, 0], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		f.append_array([p[q[0]], p[q[1]], p[q[2]], p[q[0]], p[q[2]], p[q[3]]])
	return f


# ------------------------------------------------------------------ what stands about
func _step_decor() -> float:
	var t0 := Time.get_ticks_usec()
	var node: Node3D = plan.bp.node
	for c in node.find_children("*", "MultiMeshInstance3D", true, false):
		if c.has_meta("prop"): c.free()
	for c in node.find_children("*", "MeshInstance3D", true, false):
		# (the quay's great flat deck, close to, would catch its own shadow in stripes)
		if not c.has_meta("prop") and c.get_aabb().size.y < 8.0: c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(node)
	for c in node.get_children():                                        # (Stage 2.76: the great cranes of the northern quays, and whatever else says how solid it is)
		if c is Node3D and c.has_meta("solid"):
			var x: Transform3D = c.transform
			x.origin -= Vector3(plan.origin.x, 0, plan.origin.y)
			for b: AABB in c.get_meta("solid"): _stand_box(x, b)
	var lists := {}
	var tints := {}
	var types: Dictionary = TownPlan.meta().buildings
	for it in plan.bp.items:
		if types.has(it[0]): continue
		if not lists.has(it[0]): lists[it[0]] = []; tints[it[0]] = []
		var own: Array = []
		for k in (it[1] as Array).size():
			var x: Transform3D = it[1][k]
			var q := Vector2(x.origin.x, x.origin.z) - plan.origin
			if plan.quay.is_empty() or plan.quay_at(q)[0] > plan.quay_w: x.origin.y += plan.raised(q)
			if Decor.SIZE.has(it[0]) and plan.building_at(q) >= 0: continue
			if it.size() > 3: own.append(x)
			else: lists[it[0]].append(x)
			if k < (it[2] as Array).size(): tints[it[0]].append(it[2][k])
			var at_ := Transform3D(x.basis, x.origin - Vector3(plan.origin.x, 0, plan.origin.y))
			if it.size() > 3 and at_.basis.y.length() < 0.9: pass                                                # (the piece over its gate: nobody's way)
			elif it.size() > 3: _stand_box(at_, AABB(Vector3(-6, -1.5, -1.2), Vector3(12, 10.5, 2.4)))          # (a castle's wall: town_walls.gd)
			else: _solid_decor(it[0], at_)
		if not own.is_empty(): world.add_child(TownWalls.stone(own, "Wall" + (TownWalls.facing(plan.layout.spec) if plan.layout else "")))
	for name: String in lists:
		if lists[name].is_empty(): continue
		if Decor.SIZE.has(name): world.add_child(Decor.multimesh(name, lists[name]))
		else: world.add_child(Props.multimesh(name, lists[name], tints[name]))
	for q: Vector2 in _trees:
		if plan.walkable(q): _stand_box(Transform3D(Basis(), _v3(q, plan.height(q))), AABB(Vector3(-0.3, -0.5, -0.3), Vector3(0.6, 3.0, 0.6)))
	if plan.layout == null: _lanterns_and_signs()
	var pl := get_node_or_null("Plinths") as MeshInstance3D          # (of the stone the houses' own feet are of)
	if pl:
		for b in plan.buildings:
			for c: MeshInstance3D in b.node.find_children("*", "MeshInstance3D", true, false):
				for i in (c.mesh.get_surface_count() if c.mesh is ArrayMesh else 0):
					if (c.mesh as ArrayMesh).surface_get_name(i) == "Stone": pl.material_override = c.get_active_material(i); break
			if not (pl.material_override as ShaderMaterial).get_shader_parameter("only") is int: break
	_clock("decor", t0)
	return 1.0


# ---- Stage 2.26: what the town's kit has for its streets, squares, yards and gardens
static var _kit_kept := {}                 # town kit -> its pieces
var _kit_meshes := {}
var pieces: Array = []                     # [[name, node]]
const LEAN := ["hedge", "flowerbed", "kitchen_garden", "timber_stack", "plank_stack", "ropewalk", "net_rack", "handcart", "oxcart", "boat_upturned", "bench_stone", "fish_rack"]     # these lie as the ground does

func kit_mesh(name: String) -> Mesh:
	if _kit_meshes.is_empty(): _kit_meshes = _kit_kept.get_or_add(plan.layout.spec.kit, {})
	if TownThings.is_thing(name): return TownThings.mesh(name)
	if not _kit_meshes.has(name):
		var s: Node = load(plan.layout.kit.get("piece_models", plan.layout.kit.models)).instantiate()
		for n: String in plan.layout.kit.parts.pieces:
			var mi := s.find_child(n, true, false) as MeshInstance3D
			if mi: _kit_meshes[n] = _toon(mi)
		s.free()
		if plan.layout.kit.has("own_pieces"):                      # (Stage 2.64: and what a people makes its own way: the ring round a tree)
			s = load(plan.layout.kit.more).instantiate()
			for n: String in plan.layout.kit.own_pieces: _kit_meshes[n] = _toon(s.find_child(n, true, false))
			s.free()
	return _kit_meshes[name]


## Stage 2.46: what of a piece is on the ground: the rectangle round all of it that is lower than a hand (in its own space, x across and z forward). A tree's is its trunk. (Pieces had been set down by the lowest ground under all of them,
## crown and awning and all: on Lisbon's hills orange trees had been as deep as two metres and a half in the street.)
static var FOOTING := {}
var left_out := 0                         # (tests)
var stood: Array = []                      # [middle, radius] of all that stands about already

static func foot_of(name: String, mesh: Mesh) -> Rect2:
	if not FOOTING.has(name):
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for v: Vector3 in mesh.get_faces():
			if v.y > 0.14: continue
			lo = lo.min(Vector2(v.x, v.z))
			hi = hi.max(Vector2(v.x, v.z))
		FOOTING[name] = Rect2(lo, hi - lo) if lo.is_finite() else Rect2(-0.1, -0.1, 0.2, 0.2)
	return FOOTING[name]


## How the ground lies under it at q: [its height at the middle of the foot by the plane through it all, how far it comes above that plane, how far below, the lowest, the plane's slopes along ax and az, the highest]
func _lie(foot: Rect2, q: Vector2, ax: Vector2, az: Vector2) -> Array:
	var c := foot.get_center()
	var h := foot.size * 0.5
	var v: Array[Vector3] = []
	var mean := 0.0
	var lo := INF
	var hi := -INF
	for i in 5:
		for j in 5:
			var e := Vector2(h.x * (i - 2) * 0.47, h.y * (j - 2) * 0.47)
			var l := c + e
			var y := ground_y(q + ax * l.x + az * l.y)
			v.append(Vector3(e.x, y, e.y))
			mean += y / 25.0
			lo = minf(lo, y)
			hi = maxf(hi, y)
	var s := Vector2.ZERO
	var n := Vector2.ZERO
	for p in v:
		s += Vector2(p.x, p.z) * (p.y - mean)
		n += Vector2(p.x * p.x, p.z * p.z)
	s = Vector2(s.x / maxf(n.x, 0.0001), s.y / maxf(n.y, 0.0001))
	var up := 0.0
	var down := 0.0
	for p in v:
		var d := p.y - (mean + s.x * p.x + s.y * p.z)
		up = maxf(up, d)
		down = maxf(down, -d)
	return [mean, up, down, lo, s, hi]


func _step_pieces() -> float:
	if plan.layout == null: return 1.0
	var t0 := Time.get_ticks_usec()
	var lay := plan.layout
	var all: Array = lay.pieces.duplicate()
	for q_: Array in lay.spec.get("quay", []):               # along the edge of the quay, their fronts to the water
		var q := q_
		if lay.finished():                                   # (Stage 2.34: a finished plan has what it is for, not which)
			q = [lay.any(q_[0]), q_[1]]
			if q[0] == "": continue
		var best := 1
		while best < plan.quay.size() - 1 and (float(plan.quay[best][2]) - float(q[1])) * (float(plan.quay[0][2]) - float(q[1])) > 0.0: best += 1
		var f := clampf(inverse_lerp(float(plan.quay[best - 1][2]), float(plan.quay[best][2]), float(q[1])), 0.0, 1.0)
		var edge: Vector2 = (plan.quay[best - 1][0] as Vector2).lerp(plan.quay[best][0], f)
		var n: Vector2 = plan.quay[best - 1][1]
		var h: Array = lay._half(q[0])
		var at_: Vector2 = edge - n * ((h[0] as Vector2).y + 0.9) - n * (h[1] as Vector2).y
		if q[0] == "quay_crane" or q_[0] == "crane": at_ = edge - n * (1.9 if plan.ramped() else 2.6)
		if plan.jetties.any(func(j: Array) -> bool: return (j[0][0] as Vector2).distance_to(at_) < 6.5): continue
		if plan.piers.any(func(d: Dictionary) -> bool: return (d.c as Vector2).distance_to(at_) < 5.5): continue          # (Stage 2.65: the way to the stairs is kept clear)
		all.append([q[0], at_, n])
	var beds := all.filter(func(p: Array) -> bool: return p[0] == "tree_bed")           # (Stage 2.61: these first: where one can't lie, its tree isn't planted)
	all = beds + all.filter(func(p: Array) -> bool: return p[0] != "tree_bed")
	var no_bed: Array = []
	for p: Array in beds:                                        # (Stage 2.68: and each clear of kerbs, walls and corners: a step aside, or made smaller, or not there at all)
		var fit := _fit_bed(p[1], p[2])
		if fit.is_empty():
			no_bed.append(p[1])
			continue
		if (fit[0] as Vector2).distance_to(p[1]) > 0.01:
			for o: Array in all: if lay.is_tree(o[0]) and (o[1] as Vector2).distance_to(p[1]) < 0.3: o[1] = fit[0]
		p[1] = fit[0]
		if float(fit[1]) < 1.0: p.append(fit[1])
	all = all.filter(func(p: Array) -> bool: return p[0] != "tree_bed" or not no_bed.any(func(o: Vector2) -> bool: return is_same(o, p[1]) or o == p[1]))
	for p: Array in all:
		var name: String = p[0]
		var q: Vector2 = p[1]
		var az: Vector2 = p[2]
		var ax := Vector2(az.y, -az.x)
		if not no_bed.is_empty() and lay.is_tree(name) and no_bed.any(func(o: Vector2) -> bool: return o.distance_to(q) < 0.3): continue
		var hc: Array = lay._half(name)
		var c: Vector2 = q + ax * hc[1].x + az * hc[1].y
		var basis := Basis(Vector3(ax.x, 0, ax.y), Vector3.UP, Vector3(az.x, 0, az.y))
		var on := ground_y(q)
		var stone := 0.0                                      # how high a footing it needs
		var mesh := kit_mesh(name)
		var foot := foot_of(name, mesh)
		if name != "laundry":
			var g := _lie(foot, q, ax, az)
			if maxf(g[1], g[2]) > 0.16:                       # not on so uneven a piece of ground, if there is a better one by it
				var best_: float = g[1] + g[2]
				var r: float = foot.size.length() * 0.5
				for k in 24:
					var q2 := q + Vector2.from_angle(k * TAU / 8.0) * (0.5 + 0.5 * (k / 8))
					var c2 := q2 + ax * foot.get_center().x + az * foot.get_center().y
					var by := lay.street_by(c2)
					if not by.is_empty() and float(by[0]) < r * 0.7 and not name.begins_with("tree_bed"): continue          # (Stage 2.59: not out into the street)
					if lay.is_tree(name) and (lay.on_paving(q2) or not lay.street_by(q2).is_empty() and float(lay.street_by(q2)[0]) <= lay.BY): continue          # (one that grows in the open stays there)
					if name == "tree_bed" or lay.is_tree(name) and all.any(func(o: Array) -> bool: return o[0] == "tree_bed" and (o[1] as Vector2).distance_to(p[1]) < 0.3): continue          # (a tree and its bed stay together)
					if not free_at(c2) or stood.any(func(o: Array) -> bool: return (o[0] as Vector2).distance_to(c2) < float(o[1]) + r): continue
					if [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)].any(func(e: Vector2) -> bool: return not free_at(c2 + ax * foot.size.x * 0.5 * e.x + az * foot.size.y * 0.5 * e.y)): continue
					var g2 := _lie(foot, q2, ax, az)
					if float(g2[1]) + float(g2[2]) < best_ - 0.05:
						best_ = float(g2[1]) + float(g2[2])
						g = g2
						q = q2
			if name == "tree_bed" and float(g[1]) < 0.75 and float(g[2]) < 0.75: pass                         # (built up on the low side: its footing)
			elif maxf(foot.size.x, foot.size.y) >= 0.75 and (float(g[1]) > 0.45 or float(g[2]) > 0.45 or float(g[5]) - float(g[3]) > 1.3):          # (across the edge of a terrace, and no room for it by there: not at all)
				left_out += 1
				if name == "tree_bed": no_bed.append(p[1])
				continue
			var low: bool = lay.leans(name) or name in ["barrels_pyramid", "kitchen_garden", "crates_group", "sawpit", "sacks_group", "haystack", "haystack_small"] or (float(lay.part(name).size[2]) < 1.4 and not name.contains("well") and not name.contains("fountain") and not name.contains("trough"))
			if maxf(foot.size.x, foot.size.y) < 0.75: on = float(g[3]) - 0.02                                  # (a tree, by its trunk; not by the ground under all of its crown)
			elif low and (g[4] as Vector2).length() < 0.5:                                                    # it lies as the ground does
				var sl: Vector2 = g[4]
				basis = Basis(Vector3(ax.x, sl.x, ax.y).normalized(), Vector3(-sl.x * ax.x - sl.y * az.x, 1.0, -sl.x * ax.y - sl.y * az.y).normalized(), Vector3(az.x, sl.y, az.y).normalized()).orthonormalized()
				on = float(g[0]) - sl.dot(foot.get_center()) - 0.01 + minf(float(g[1]) * 0.5, 0.10)
			else:                                                                                              # it stands upright: where the ground falls away under it, on a footing of stone
				var hi: float = g[5]
				var lo: float = g[3]
				on = lo + minf(minf(hi - lo, 0.7), 0.35 + (hi - lo - 0.35) * 0.5 if hi - lo > 0.35 else INF) - (0.02 if hi - lo > 0.06 else 0.0)
				if hi - lo > 0.06: stone = on - lo + 0.12
			stood.append([q + ax * foot.get_center().x + az * foot.get_center().y, foot.size.length() * 0.5])
		var x := Transform3D(basis, _v3(q, on))
		if p.size() > 3: x.basis = x.basis.scaled_local(Vector3(p[3], 1.0, p[3] if name == "tree_bed" else 1.0))           # (Stage 2.37: drawn out to fit)
		if lay.finished() and not name in ["laundry", "street_arch", "door_awning"]:
			var box := _upright(x, mesh.get_aabb().grow(-0.04))
			if _in_the_way(box, 0.5 if name.begins_with("infill") else 0.11, name):
				left_out += 1
				if name.contains("infill"): _unshut.append(q)
				if name == "tree_bed": no_bed.append(p[1])
				continue
			_boxes.append([box, name])
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = mesh
		mi.transform = x
		if maxf(hc[0].x, hc[0].y) < 1.1 and float(lay.part(name).size[2]) < 1.3:
			mi.visibility_range_end = 150.0
			mi.visibility_range_end_margin = 15.0          # (Stage 2.41: no fading: half transparent, it showed the black shell of its outline)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if not _kit_meshes.has(name + " shade"): _kit_meshes[name + " shade"] = shade_mesh(mi.mesh)
		var sh := MeshInstance3D.new()
		sh.mesh = _kit_meshes[name + " shade"]
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		sh.visibility_range_end = 90.0
		mi.add_child(sh)
		pieces.append([name, mi])
		if stone > 0.0:
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(foot.size.x + 0.10, stone, foot.size.y + 0.10)
			b.mesh = bm
			b.material_override = FOOTING.get_or_add("m", ToonMaterials.make(Color(0.66, 0.63, 0.57)))
			b.position = Vector3(foot.get_center().x, -stone * 0.5 + 0.012, foot.get_center().y)
			b.visibility_range_end = 150.0
			b.name = "Footing"
			mi.add_child(b)
		var solid := name if TownThings.is_thing(name) else "kit_%s:%s" % [lay.spec.kit, name]
		if TownSolids.has(solid): _stand(solid, x)
		else: for b: Array in lay.part(name).boxes: _stand_box(x, AABB(Vector3(b[0], -0.25, -float(b[3])), Vector3(float(b[2]) - float(b[0]), float(b[4]) + 0.25, float(b[3]) - float(b[1]))), name)
	_lanterns_and_signs()
	_gates()
	if plan.layout: guard = TownGuard.lay(self)
	_tufts()
	_clock("pieces", t0)
	return 1.0


## Where a bed can lie: [place, how large] ([]: nowhere there). All of its rim must be on the same ground as its middle, off the edging of the street, and none of it in a wall or its footing.
func _fit_bed(q: Vector2, ax: Vector2) -> Array:
	for k: float in [1.0, 0.78]:
		if _bed_lies(q, ax, k): return [q, k]
		for r: float in [0.15, 0.3, 0.5, 0.75, 1.05]:
			for i in 16:
				var c := q + Vector2.from_angle(i * TAU / 16.0) * r
				if _bed_lies(c, ax, k): return [c, k]
	return []


## The edging stones of the streets, as points: by squares of 2 metres.
var _kerbs := {}

func _read_kerbs() -> void:
	_kerbs[Vector2i(1 << 20, 0)] = []
	if plan.floor_ == null: return
	for m: ArrayMesh in plan.floor_.edging:
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in range(0, ix.size(), 3):
				var a := v[ix[t]]
				var b := v[ix[t + 1]]
				for w: Vector3 in [a, (a + b) * 0.5, (b + v[ix[t + 2]]) * 0.5]:
					var c := Vector2i(floori(w.x * 0.5), floori(w.z * 0.5))
					if not _kerbs.has(c): _kerbs[c] = []
					(_kerbs[c] as Array).append(Vector2(w.x, w.z))


func _bed_lies(q: Vector2, ax: Vector2, k: float) -> bool:
	if _kerbs.is_empty(): _read_kerbs()
	var half := 0.92 * k + 0.16
	var c0 := Vector2i(floori(q.x * 0.5), floori(q.y * 0.5))
	for j in range(-1, 2):
		for i in range(-1, 2):
			for w: Vector2 in _kerbs.get(c0 + Vector2i(i, j), []):
				if absf((w - q).dot(ax)) < half and absf((w - q).dot(ax.orthogonal())) < half: return false
	for i in 16:
		var d := Vector2.from_angle(i * TAU / 16.0)
		var sq := 1.0 / maxf(absf(d.dot(ax)), absf(d.dot(ax.orthogonal())))          # (to its corners, where it is square)
		var rim := q + d * 0.92 * k * minf(sq, 1.32)
		if plan.building_at(rim + d * 0.20) >= 0: return false
	return true


## Stage 2.34: the doors of the town's gates, shut: they look into the street, and out over the road.
func _gates() -> void:
	var low := TownWalls.facing(plan.layout.spec) if plan.layout else ""
	if not low in Props.LOW: low = ""
	for g: Array in plan.gates:
		var q: Vector2 = g[0]
		var o: Vector2 = g[1]
		for e: float in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			mi.name = "Gate"
			mi.mesh = TownWalls.door() if low == "" else TownWalls.low_door()
			var at: Vector2 = q + o * e * {"": 1.22, "_Pale": 0.24, "_Rag": 1.12}[low]
			mi.transform = Transform3D(Basis(Vector3.UP, atan2(o.x * e, o.y * e)), _v3(at, plan.height(at) - 0.12))
			add_child(mi)


## Stage 2.36: grass, flowers and bushes in the open ground (scripts/greenery.gd); it used to be tufts alone.
func _tufts() -> void:
	Greenery.plant(self)


func _solid_decor(name: String, x: Transform3D) -> void:
	if name.begins_with("Wall") or name == "Windmill_Sails" or name == "Bush": return
	name = Props.bare(name)
	if TownSolids.has("decor:" + name):
		_stand("decor:" + name, x)
		return
	var b := AABB()
	if Decor.SIZE.has(name):
		var s: Vector2 = Decor.SIZE[name]
		b = AABB(Vector3(-s.x, -0.3, -s.y), Vector3(s.x * 2, 1.5, s.y * 2))
	elif name.begins_with("Tree"):
		b = AABB(Vector3(-0.35, -0.5, -0.35), Vector3(0.7, 3.0, 0.7))
	else:
		var r := Props.footprint(name)
		b = AABB(Vector3(r.position.x, -0.3, r.position.y), Vector3(r.size.x, 2.3, r.size.y))
	_stand_box(x, b)


## Something with an outline of its own (Stage 2.36: scripts/town_solids.gd).
func _stand(name: String, x: Transform3D) -> void:
	var c := Vector2(x.origin.x, x.origin.z)
	if not plan.ground_rect().has_point(c): return
	if not _is_soft(name, x, TownSolids.of(name)): TownSolids.stand(_body, name, x)
	_faces.append_array(x * TownSolids.faces(name))
	var r := 0.0
	for e: Array in TownSolids.of(name): for q: Vector2 in e[1]: r = maxf(r, q.length())
	r = r * x.basis.get_scale().x + 0.5
	for j in range(int(c.y - r - plan.oz), int(c.y + r - plan.oz) + 2):
		for i in range(int(c.x - r - plan.ox), int(c.x + r - plan.ox) + 2):
			if i < 0 or j < 0 or i >= plan.nx or j >= plan.nz: continue
			if TownSolids.away(name, x, Vector2(plan.ox + i, plan.oz + j)) < 0.45: _blocked[j * plan.nx + i] = 1


## Stage 2.53: what one may walk through (PropKinds): no wall round it, but known, for how it holds one up and what it sounds like.
var _soft := {}                  # square of four metres -> [[name, its place inverted, outline, slow]]
func _is_soft(name: String, x: Transform3D, outline: Array) -> bool:
	if not PropKinds.through(name): return false
	var inv := x.affine_inverse()
	for e: Array in outline:
		var on := {}
		for q: Vector2 in e[1]:
			var w := x * Vector3(q.x, 0, q.y)
			on[Vector2i(floori(w.x / 4.0), floori(w.z / 4.0))] = true
		var c := x * Vector3(0, 0, 0)
		on[Vector2i(floori(c.x / 4.0), floori(c.z / 4.0))] = true
		for k: Vector2i in on: _soft.get_or_add(k, []).append([name, inv, e[1], PropKinds.slow(name)])
	return true


## What soft thing he is in the middle of there: [name, how fast one gets on in it] ([]: none).
func brush_at(p: Vector3) -> Array:
	for e: Array in _soft.get(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)), []):
		var l: Vector3 = (e[1] as Transform3D) * p
		if absf(l.y) < 1.5 and Geometry2D.is_point_in_polygon(Vector2(l.x, l.z), e[2]): return [e[0], e[3]]
	return []


func _stand_box(x: Transform3D, b: AABB, name := "") -> void:
	var c := Vector2(x.origin.x, x.origin.z)
	if not plan.ground_rect().has_point(c): return
	var s := x.basis.get_scale()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = b.size * s
	cs.shape = bs
	cs.transform = Transform3D(x.basis.orthonormalized(), x * b.get_center())
	var o := PackedVector2Array([Vector2(b.position.x, b.position.z), Vector2(b.end.x, b.position.z), Vector2(b.end.x, b.end.z), Vector2(b.position.x, b.end.z)])
	if name == "" or not _is_soft(name, x, [[b.size.y, o]]): _body.add_child(cs)
	else: cs.free()
	_faces.append_array(x * _box_faces(b))
	var r := (Vector2(b.size.x * s.x, b.size.z * s.z) * 0.5).length() + 0.5
	var inv := x.affine_inverse()
	for j in range(int(c.y - r - plan.oz), int(c.y + r - plan.oz) + 2):
		for i in range(int(c.x - r - plan.ox), int(c.x + r - plan.ox) + 2):
			if i < 0 or j < 0 or i >= plan.nx or j >= plan.nz: continue
			var l := inv * Vector3(plan.ox + i, x.origin.y, plan.oz + j)
			if l.x > b.position.x - 0.45 and l.x < b.end.x + 0.45 and l.z > b.position.z - 0.45 and l.z < b.end.z + 0.45: _blocked[j * plan.nx + i] = 1


## Room to stand here, out of doors.
func free_at(q: Vector2) -> bool:
	if not plan.walkable(q) or plan.building_at(q) >= 0: return false
	return _blocked[int(round(q.y - plan.oz)) * plan.nx + int(round(q.x - plan.ox))] == 0


func ground_y(q: Vector2) -> float:
	var pier := plan.pier_at(q)
	if not pier.is_empty(): return QuayWorks.height(pier, q)
	if not plan.quay.is_empty():
		var qa := plan.quay_at(q)
		if qa[0] < plan.quay_w and qa[1] < 0.5: return plan.deck(q)
	for jt in plan.jetties:                                   # (Stage 2.49: out on a landing stage one stands on its boards, not on the bed of the river)
		var pts: Array = jt[0]
		if q.distance_to(pts[0]) > 130.0: continue
		for i in pts.size() - 1:
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1])) < float(jt[2]) and (q - (pts[0] as Vector2)).dot(jt[1][0]) > -0.2: return jt[3]
	return plan.streets.surface(q) if plan.streets else plan.height(q)


var signs := {}                  # key -> [text, big]
## Stage 2.53: what one treads on there, for the sound of it (scripts/footsteps.gd): "stone", "earth", "wood" or "leaf".
var _treads_on := PackedByteArray()          # by square metres: 1 paved
func footing(at: Vector3) -> String:
	var q := Vector2(at.x, at.z)
	var n := plan.building_at(q)
	var br := brush_at(at)
	if not br.is_empty() and PropKinds.of(br[0]) == "greenery": return "leaf"
	if n >= 0:
		var b: Dictionary = plan.buildings[n]
		var lv: Array = b.meta.levels
		if at.y > b.y + 1.2 or lv.size() > 1 and at.y > b.y + float(lv[1]) - 0.4: return "wood"
		return "stone" if b.meta.has("solid") or float(b.meta.get("height", 6.0)) > 5.0 else ("wood" if float(b.meta.get("height", 6.0)) > 3.6 else "earth")
	var pier := plan.pier_at(q)
	if not pier.is_empty(): return "wood" if pier.timber else "stone"
	for jt in plan.jetties:
		var pts: Array = jt[0]
		if q.distance_to(pts[0]) > 130.0: continue
		for i in pts.size() - 1:
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1])) < float(jt[2]) and (q - (pts[0] as Vector2)).dot(jt[1][0]) > -0.2: return "wood"
	if not plan.quay.is_empty():
		var qa := plan.quay_at(q)
		if qa[0] < plan.quay_w and qa[1] < 0.5: return "wood" if plan.wooden else "stone"
	if _treads_on.is_empty(): _pave_map()
	var i := int(round(q.x - plan.ox))
	var j := int(round(q.y - plan.oz))
	return "stone" if i >= 0 and j >= 0 and i < plan.nx and j < plan.nz and _treads_on[j * plan.nx + i] == 1 else "earth"


func _pave_map() -> void:
	_treads_on.resize(plan.nx * plan.nz)
	if plan.layout == null:
		for k in plan.cover.size(): _treads_on[k] = 1 if plan.cover[k].r * plan.cover[k].a > 0.3 else 0
		return
	var soft := ["earth", "sand", "garden", "grass", ""]
	var lay := func(r: Rect2, inside: Callable) -> void:
		for j in range(maxi(0, int(r.position.y - plan.oz)), mini(plan.nz, int(r.end.y - plan.oz) + 2)):
			for i in range(maxi(0, int(r.position.x - plan.ox)), mini(plan.nx, int(r.end.x - plan.ox) + 2)):
				if inside.call(Vector2(plan.ox + i, plan.oz + j)): _treads_on[j * plan.nx + i] = 1
	for s: Dictionary in plan.layout.squares:
		if s.paving in soft: continue
		var h: Vector2 = s.h
		lay.call(Rect2(s.c, Vector2.ZERO).grow(h.length()), func(q: Vector2) -> bool: return absf((q - s.c).dot(s.ax)) < h.x + 0.3 and absf((q - s.c).dot(s.az)) < h.y + 0.3)
	for s: Dictionary in plan.layout.streets:
		if s.paving in soft: continue
		var pts: PackedVector2Array = s.pts
		for n in pts.size() - 1:
			lay.call(Rect2(pts[n], Vector2.ZERO).expand(pts[n + 1]).grow(float(s.w) * 0.5 + 0.5), func(q: Vector2) -> bool: return q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[n], pts[n + 1])) < float(s.w) * 0.5 + 0.35)



func _lanterns_and_signs() -> void:
	# lamp-posts round the squares and along the quay
	var at: Array = []
	for c in [[plan.market, plan.market_r]] + ([[plan.loc(plan.g.terreiro[0]), plan.g.terreiro[1]]] if plan.g.has("terreiro") else []):
		for i in 7: at.append(c[0] + Vector2.from_angle(i * TAU / 7.0) * float(c[1]) * 0.85)
	for i in range(3, plan.quay.size(), 6): at.append(plan.quay[i][0] - (plan.quay[i][1] as Vector2) * (plan.quay_w - 1.0))
	if plan.layout: at.append_array(_street_lamps())
	var own: String = plan.layout.things.culture if plan.layout and plan.layout.things else ""
	var bare: bool = (own in ["guinea", "benin", "kongo", "khoikhoi"] and pid != "arguim") or own in TownRooms.NEW_WORLD          # (Stage 2.67: no iron and glass here: a pot of fire on a post; at the Cape the fires on the ground)
	for i in at.size():
		var q: Vector2 = at[i]
		if bare and ((own == "khoikhoi" or own in TownRooms.NEW_WORLD and not own in ["mexico", "maya", "andes", "manteno"]) and i % 3 > 0 or own == "khoikhoi" or i % 2 == 1): continue
		if free_at(q) and (plan.layout == null or _lamp_ok(q)): _lamp_post(q, ("t:%s:" % own + (("torch_post" if TownThings.is_thing("t:%s:torch_post" % own) and plan.layout.things.info_.has("t:%s:torch_post" % own) else "torch") if own in TownRooms.NEW_WORLD else "fire_post")) if bare else "")
	for b in plan.buildings:
		if bare: break
		var m: Dictionary = b.meta
		var public: bool = b.role != "" and m.type != "tower"
		var z: float = (b.front - float(m.get("porch", 0.0))) / (b.at as Transform3D).basis.z.length()
		var hw: float = m.door[1] * 0.5
		if public or b.n % 2 == 0 or m.type == "tower":
			var lan := MeshInstance3D.new()
			lan.mesh = _furn.lantern
			var lx := (float(m.door[0]) if m.has("sign") else 0.0)
			lx += (-hw - 0.75) * (1.0 if lx - hw - 1.0 > -float(m.size[0]) * 0.5 else -1.0)
			lan.position = Vector3(lx, 0.25, z + 0.06)
			if m.get("open", 0) != 0: lan.free(); continue
			b.node.add_child(lan)
			_lamp(b.node, Vector3(lx, 2.3, z + 0.9), 9.0)


## Stage 2.49: a thing as an upright box: [middle, x axis, half size, bottom, top]; those that stand in the town already; and is a new one in the way of a house, of its door or its sign, or of another?
## (The plan is drawn on a grid of half metres, and houses are shifted a little afterwards to stand wall to wall.)
var _boxes: Array = []
var _doorways: Array = []
var _unshut: Array = []

static func _upright(x: Transform3D, a: AABB) -> Array:
	var c := x * a.get_center()
	var ax := Vector2(x.basis.x.x, x.basis.x.z)
	var s := ax.length()
	return [Vector2(c.x, c.z), ax / s, Vector2(a.size.x, a.size.z) * 0.5 * s, c.y - a.size.y * 0.5 * s, c.y + a.size.y * 0.5 * s]


static func _depth(a: Array, b: Array) -> float:
	var best := minf(a[4], b[4]) - maxf(a[3], b[3])
	if best <= 0.0: return 0.0
	var d: Vector2 = b[0] - a[0]
	for u: Vector2 in [a[1], (a[1] as Vector2).orthogonal(), b[1], (b[1] as Vector2).orthogonal()]:
		var o: float = absf(u.dot(a[1])) * a[2].x + absf(u.dot((a[1] as Vector2).orthogonal())) * a[2].y + absf(u.dot(b[1])) * b[2].x + absf(u.dot((b[1] as Vector2).orthogonal())) * b[2].y - absf(d.dot(u))
		if o <= 0.0: return 0.0
		best = minf(best, o)
	return best


func _in_the_way(box: Array, much: float, name := "") -> bool:
	if _doorways.is_empty():
		for b in plan.buildings:
			_doorways.append([b.sill + b.az * 0.9, b.az, Vector2(0.55, 0.9), b.y + 0.1, b.y + 1.9])
			if b.role == "" and b.trade == "": continue
			var at := TownSigns.places(b, 2.0)
			if float(at.x) > 100.0: continue
			var v: Vector3 = b.at * Vector3(at.x, 0, float(at.out) + 0.5)
			_doorways.append([Vector2(v.x, v.z), b.ax, Vector2(0.75, 1.3), b.y + 2.5, b.y + 4.4])
	for b in plan.buildings:
		if (b.c as Vector2).distance_to(box[0]) < 25.0 and _depth(box, [b.c, b.ax, b.he, b.y - 1.0, b.y + float(b.meta.get("height", 3.0))]) > much: return true
	for d: Array in _doorways: if (d[0] as Vector2).distance_to(box[0]) < 15.0 and _depth(d, box) > 0.04: return true
	for o: Array in _boxes:
		if (o[0][0] as Vector2).distance_to(box[0]) > 12.0 or (name + String(o[1])).contains("tree") and (name + String(o[1])).contains("tree_bed") and (o[0][0] as Vector2).distance_to(box[0]) < 0.6: continue
		if _depth(o[0], box) > (0.11 if name != "" else 0.01): return true
	return false


## Room for a post: nothing beside it, and no sign hanging over it.
func _lamp_ok(q: Vector2) -> bool:
	if plan.buildings.any(func(b: Dictionary) -> bool: return (b.step as Vector2).distance_to(q) < 1.7): return false          # (Stage 2.73: nor on a doorstep, at the side of a square)
	if plan.layout.finished() and _in_the_way([q, Vector2(1, 0), Vector2(0.2, 0.2), ground_y(q), ground_y(q) + 3.6], 0.01): return false
	for d: Vector2 in [Vector2.ZERO, Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
		if plan.layout.occ(q + d) == 4: return false
	if not free_at(q): return false
	for b in plan.buildings:
		if (b.c as Vector2).distance_to(q) > 16.0 or (b.role == "" and b.trade == ""): continue
		var at := TownSigns.places(b, 2.0)
		if float(at.x) > 100.0: continue
		var v: Vector3 = b.at * Vector3(at.x, 0, float(at.out) + 0.6)
		if Vector2(v.x, v.z).distance_to(q) < 1.5: return false
	return true


## Stage 2.26: along the paved streets, now on this side, now on that, by the wall between two doors.
func _street_lamps() -> Array:
	var out: Array = []
	for s in plan.layout.streets:
		if float(s.lamps) <= 0.0: continue
		var run := 8.0
		var sgn := 1.0
		for i in s.pts.size() - 1:
			var a: Vector2 = s.pts[i]
			var d: Vector2 = (s.pts[i + 1] - a).normalized()
			var L: float = a.distance_to(s.pts[i + 1])
			while run < L - 3.0:
				for e: float in [0.0, 1.5, -1.5, 3.0, -3.0]:
					var q: Vector2 = a + d * (run + e) + d.orthogonal() * sgn * (s.w * 0.5 - 0.45)
					if not _lamp_ok(q) or plan.buildings.any(func(b: Dictionary) -> bool: return (b.step as Vector2).distance_to(q) < 1.9 + (1.2 if String(b.type).begins_with("Shop") else 0.0) or _hides_sign(b, q)): continue
					if out.any(func(o: Vector2) -> bool: return o.distance_to(q) < 9.0): continue
					out.append(q)
					break
				sgn = -sgn
				run += float(s.lamps)
			run -= L
	return out


## Stage 2.52: would a lamp-post at q stand before the board or the bracket of this house? (Where a culture's houses have them: beside the door, not over it.)
func _hides_sign(b: Dictionary, q: Vector2) -> bool:
	if not b.meta.has("sign") or b.role == "" and b.trade == "": return false
	var v := q - (b.c as Vector2)
	var z: float = v.dot(b.az) - float(b.he.y)
	if z < -0.5 or z > 4.0: return false
	var x: float = v.dot(b.ax)
	var g: Dictionary = b.meta.sign
	for e: Array in [[g.board.get("L", []), 1.9], [g.get("bracket", []), 0.9]]:
		if (e[0] as Array).size() and absf(x - float(e[0][0])) < float(e[1]) + z * 0.25: return true
	return false


func _lamp(parent: Node3D, at: Vector3, reach: float) -> void:
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.74, 0.42)
	o.omni_range = reach
	o.omni_attenuation = 1.1
	o.distance_fade_enabled = true         # (only the near ones cost anything)
	o.distance_fade_begin = 55.0
	o.distance_fade_length = 20.0
	o.position = at
	parent.add_child(o)
	lamps.append(o)


var _post: ArrayMesh
var glows: Array[ShaderMaterial] = []      # the lamp-posts' panes, lit at night
var posts: Array = []                      # the lamp-posts

func _lamp_post(q: Vector2, own := "") -> void:
	if own != "":
		var fp := MeshInstance3D.new()
		fp.mesh = TownThings.mesh(own)
		fp.position = _v3(q, ground_y(q))
		add_child(fp)
		posts.append(fp)
		_stand_box(Transform3D(Basis(), fp.position), AABB(Vector3(-0.12, 0, -0.12), Vector3(0.24, 1.9, 0.24)))
		_lamp(fp, Vector3(0, 2.1, 0), 11.0)
		return
	if _post == null:
		_post = ArrayMesh.new()
		var iron := ToonMaterials.make(Color(0.16, 0.14, 0.13), false, true)
		var pane := ToonMaterials.make(Color(1.0, 0.86, 0.55))
		glows.append(pane)
		for part in [[Vector3(0.12, 2.9, 0.12), 1.45, iron], [Vector3(0.36, 0.14, 0.36), 0.07, iron], [Vector3(0.24, 0.32, 0.24), 3.06, pane], [Vector3(0.34, 0.07, 0.34), 3.26, iron], [Vector3(0.3, 0.05, 0.3), 2.9, iron]]:
			var bm := BoxMesh.new()
			bm.size = part[0]
			var st := SurfaceTool.new()
			st.append_from(bm, 0, Transform3D(Basis(), Vector3(0, part[1], 0)))
			st.commit(_post)
			_post.surface_set_material(_post.get_surface_count() - 1, part[2])
	var mi := MeshInstance3D.new()
	mi.mesh = _post
	mi.position = _v3(q, ground_y(q))
	add_child(mi)
	posts.append(mi)
	_stand_box(Transform3D(Basis(), mi.position), AABB(Vector3(-0.15, 0, -0.15), Vector3(0.3, 3.0, 0.3)))
	_lamp(mi, Vector3(0, 3.0, 0), 14.0)

var _brackets: Array = []              # [where, node]
var _boards: Array = []                # where one stands to read it

## Stage 2.34: in a narrow street no two brackets hang in each other's way, and none before the board of the house over the road.
func _one_sign_at_a_time(b: Dictionary) -> void:
	var close := func(u: Vector3, v: Vector3, far: float) -> bool: return Vector2(u.x - v.x, u.z - v.z).length() < far and absf(u.y - v.y) < 1.4
	var bd := b.node.get_node_or_null("Sign") as Node3D
	if bd:
		for d: float in [0.6, 1.7]:
			var at: Vector3 = b.node.transform * (bd.position + Vector3(0, 0, d))
			_boards.append(at)
			for e: Array in _brackets.duplicate():
				if close.call(e[0], at, 1.1):
					_brackets.erase(e)
					e[1].free()
	var br := b.node.get_node_or_null("Bracket") as Node3D
	if br == null: return
	var hung: Vector3 = b.node.transform * (br.position + Vector3(0, -0.5, 0.88))
	if plan.ramped():                                         # (Stage 2.49: nor in the wall of the house that stands forward beside it)
		for o: Dictionary in plan.buildings:
			var v := Vector2(hung.x, hung.z) - (o.c as Vector2)
			if o.n != b.n and absf(v.dot(o.ax)) < (o.he as Vector2).x + 0.3 and absf(v.dot(o.az)) < (o.he as Vector2).y + 0.3: br.free(); return
	if _brackets.any(func(e: Array) -> bool: return close.call(e[0], hung, 2.0)) or _boards.slice(0, _boards.size() - (2 if bd else 0)).any(func(v: Vector3) -> bool: return close.call(v, hung, 1.1)): br.free()
	else: _brackets.append([hung, br])


var _signed: Array = []
func sign_on(b: Dictionary, text: String, big: bool) -> void:
	if plan.layout:
		kit_mesh("sign_bracket")
		if plan.layout.finished() and b.role == "":                    # (Stage 2.49: across a narrow lane two shops' boards would hide one another: the second does without)
			for o: Dictionary in _signed: if (o.sill as Vector2).distance_to(b.sill) < 5.5 and (o.az as Vector2).dot(b.az) < -0.3: return
		_signed.append(b)
		TownSigns.hang(b, text, plan.layout.kit, _kit_meshes)
		if plan.layout.finished(): _one_sign_at_a_time(b)
		return
	var m: Dictionary = b.meta
	var l := Label3D.new()
	l.text = text
	l.font_size = 72 if big else 48
	l.outline_size = 14
	l.pixel_size = 0.0075 if big else 0.006
	l.modulate = Color(1, 0.96, 0.85)
	l.outline_modulate = Color(0.25, 0.14, 0.06)
	l.visibility_range_end = 140.0 if big else 80.0                 # (the lettering; its board hangs there always)
	l.visibility_range_end_margin = 15.0
	l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	l.double_sided = false
	var s: float = (b.at as Transform3D).basis.z.length()
	l.position = Vector3(0, float(m.door[2]) + 0.42, b.front / s + 0.2)
	if m.has("porch"): l.position = Vector3(0, 4.5, b.front / s + 0.3)
	b.node.add_child(l)
	if _board == null: _board = ToonMaterials.make(Color(0.34, 0.22, 0.12), false, true)
	var bm := BoxMesh.new()
	var ts := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size) * l.pixel_size
	bm.size = Vector3(ts.x + 0.3, ts.y + 0.1, 0.06)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = _board
	mi.position = l.position - Vector3(0, 0, 0.08)
	b.node.add_child(mi)


var _board: Material


# ------------------------------------------------------------------ places for people
func _place(b: Dictionary, v: Dictionary) -> Dictionary:
	var at: Transform3D = b.at
	return {"pos": at * (v.pos as Vector3), "yaw": atan2(b.az.x, b.az.y) + float(v.yaw), "pose": v.pose}.merged({"how": v.how} if v.has("how") else {}).merged({"title": v.title} if v.has("title") else ({"w": v.w, "cover": v.cover} if v.has("cover") else {}))


func _step_places() -> float:
	var t0 := Time.get_ticks_usec()
	var homes := {}
	var places := {}
	var keepers := {}
	var shop: Array = []
	var dock: Array = []
	var serve: Array = []
	var play: Array = []
	var trades := {}
	for b in plan.buildings:
		var fit: Dictionary = b.fit
		var spots: Array = fit.spots.map(func(v): return _place(b, v))
		var is_home: bool = b.role == "" and b.meta.type in ["house", "court"]
		if is_home or (b.role in ["Palace", "Guild", "Tavern", "Inn", "Outfitter", "Bank", "Apothecary", "Chartmaker"] and not fit.beds.is_empty()):
			var down: Array = fit.seats.map(func(v): return _place(b, v)) if is_home else []
			homes[b.key] = {"beds": fit.beds.map(func(v): return _place(b, v)), "spots": spots + down, "residents": [], "role": b.role, "trade": b.trade}
		if b.key == "Store" and fit.keeper.is_empty() and not fit.work.is_empty() and pid != "lisbon" and TownNames.of(pid, b.key, "Store").has("keeper"):
			fit.keeper = (fit.work.pop_front() as Dictionary).merged({"pose": "keeper"}, true)          # (Stage 2.35: a storehouse whose factor one has business with)
		if not fit.keeper.is_empty(): keepers[b.key] = _place(b, fit.keeper).merged({"role": b.role})
		if b.role in ["Tavern", "Inn", "Church"]:
			var k := 0
			for v in fit.seats:
				places["%s_Patron_%02d" % [b.role, k + (100 * String(b.key).trim_prefix(b.role).to_int() if b.key != b.role else 0)]] = _place(b, v).merged({"key": b.role, "taken": -1})
				k += 1
		if b.role == "Chapel":
			for v in fit.seats: places["Church_Patron_%d" % (200 + places.size())] = _place(b, v).merged({"key": "Church", "taken": -1}).merged({"others": true} if _other_faith(b) else {})          # (Stage 2.64: a church in a Muslim town: for those who go to one)
		if b.role == "Tavern": serve += (fit.serve if not fit.serve.is_empty() else fit.spots).map(func(v): return _place(b, v))
		var k2 := 0
		for v in fit.work:
			var kind: String = b.role if b.role != "" else "Trade"
			places["%s_Work_%s_%d" % [kind, b.key, k2]] = _place(b, v).merged({"key": kind, "home": b.key, "trade": b.trade, "taken": -1})
			k2 += 1
	# the market: a trader behind each stall, customers before it
	var stalls: Array = plan.decor.filter(func(d): return String(d[0]).begins_with("stall"))
	if plan.layout: stalls = pieces.filter(func(d): return plan.layout.is_stall(d[0])).map(func(d): return [d[0], (d[1] as Node3D).transform])
	stalls.sort_custom(func(a, b): return _flat(a[1].origin).distance_to(plan.market) < _flat(b[1].origin).distance_to(plan.market))
	var k := 0
	for s in stalls:
		var x: Transform3D = s[1]
		var fz := Vector2(x.basis.z.x, x.basis.z.z).normalized()
		var fx := Vector2(fz.y, -fz.x)
		var c := _flat(x.origin)
		var back := c - fz * 1.55
		if free_at(back):
			var v := {"pos": _v3(back, ground_y(back)), "yaw": atan2(-fz.x, -fz.y), "pose": "stand"}
			if not keepers.has("Market"): keepers["Market"] = v.merged({"pose": "keeper", "role": "Market"}, true)
			elif k < 12: places["Market_Work_%02d" % k] = v.merged({"key": "Market", "taken": -1})
			k += 1
		for e in [-0.8, 0.8]:
			var q: Vector2 = c + fz * 1.75 + fx * float(e)
			if free_at(q): shop.append({"pos": _v3(q, ground_y(q)), "yaw": atan2(fz.x, fz.y), "pose": "browse"})
	# children at play in the squares, stevedores along the quay, people passing the time of day
	for c in ([plan.market] + ([plan.loc(plan.g.terreiro[0])] if plan.g.has("terreiro") else []) + (plan.layout.squares.filter(func(s): return s.opt.get("role", "") == "play" or s.paving in ["garden", "cobble"] and s.opt.get("role", "") != "market").map(func(s): return s.c) if plan.layout else [])):
		for i in 18:
			var a := i * 2.4
			var q: Vector2 = c + Vector2.from_angle(a) * (4.0 + i * 0.8)
			if not free_at(q): continue
			var v := {"pos": _v3(q, ground_y(q)), "yaw": -a, "pose": "idle"}
			if i % 2 == 0: play.append(v)
			else: shop.append(v)
	for i in plan.quay.size():
		var t: float = plan.quay[i][2]
		if absf(t) > 110.0 or i % 3 != 0: continue
		var q: Vector2 = plan.quay[i][0] - (plan.quay[i][1] as Vector2) * (2.4 if i % 2 else 5.0)
		if free_at(q): dock.append({"pos": _v3(q, plan.deck(q)), "yaw": atan2(-plan.quay[i][1].x, -plan.quay[i][1].y), "pose": "idle"})
	for d: Dictionary in plan.piers:                          # (Stage 2.65: out on the piers too)
		for e: float in [-0.62, 0.62]:
			var q: Vector2 = (d.c as Vector2) + (d.along as Vector2) * float(d.half) * e + (d.n as Vector2) * (float(d.out) + 1.0)
			if free_at(q): dock.append({"pos": _v3(q, ground_y(q)), "yaw": atan2(-d.n.x, -d.n.y), "pose": "idle"})
	var gather := _gatherings(shop + play + dock)
	if shop.is_empty(): shop = dock.duplicate()
	if play.is_empty(): play = shop.duplicate()
	if serve.is_empty(): serve = shop.duplicate()
	var handy := _handy()
	folk_data = {"handy": handy, "homes": homes, "places": places, "keepers": keepers, "shop": shop, "dock": dock, "serve": serve, "play": play, "gather": gather}
	_berth()
	_clock("places", t0)
	return 1.0


## Stage 2.36: where along the quay a load can be set down: two rows of places, three metres and more from one to the next, clear of what stands there.
func berths() -> Array:
	var out: Array = []
	for row: float in [2.6, 5.2]:
		for i in range(1, plan.quay.size() - 1):
			if absf(plan.quay[i][2]) > 110.0 or row > plan.quay_w - 1.5: continue
			var n: Vector2 = plan.quay[i][1]
			var q: Vector2 = plan.quay[i][0] - n * row
			if not free_at(q) or not free_at(q + n * 0.7) or not free_at(q - n * 0.7) or q.distance_to(plan.shore) < 5.0 or at_stairs(q, 3.2): continue
			if out.any(func(v: Dictionary) -> bool: return _flat(v.pos).distance_to(q) < 3.2): continue
			out.append({"pos": _v3(q, plan.deck(q)), "yaw": atan2(-n.x, -n.y), "pose": "idle"})
	return out


## Stage 2.36: what there is about the town to do something at: [kind, posture, where before it (x, z in the piece's own space), which way he faces, ...].
const USES := {
	"wellhead": ["well", "draw", [[0.0, 1.42, 0.0], [1.52, 0.0, PI / 2]]], "fountain_small": ["well", "dip", [[0.0, 1.72, 0.0], [1.72, 0.0, PI / 2], [-1.72, 0.0, -PI / 2]]],
	"fountain_big": ["well", "dip", [[0.9, 3.42, 0.0], [-0.9, 3.42, 0.0], [3.42, 0.9, PI / 2], [-3.42, -0.9, -PI / 2]]], "fountain_wall": ["well", "dip", [[-1.4, 1.95, 0.0], [1.4, 1.95, 0.0]]],
	"lavadouro": ["wash", "scrub", [[-1.4, 1.62, 0.0], [0.2, 1.62, 0.0], [1.3, 1.62, 0.0], [-0.6, -1.62, PI], [1.2, -1.62, PI]]],
	"net_rack": ["net", "mend", [[-1.2, 0.56, 0.0], [0.9, 0.56, 0.0]]], "boat_upturned": ["timber", "mallet", [[1.42, 0.6, PI / 2], [-1.42, -0.8, -PI / 2]]],
	"plank_stack": ["timber", "saw", [[0.6, 1.22, 0.0]]], "timber_stack": ["timber", "mallet", [[0.8, 1.78, 0.0]]], "ropewalk": ["rope", "twist", [[1.2, 1.2, 0.0], [-1.4, -1.2, PI]]],
	"staves": ["staves", "mallet", [[0.0, 1.35, 0.0]]],
	"bench_stone": ["bench", "sit", [[-0.45, 0.02, PI], [0.45, 0.02, PI]]], "bench_wood": ["bench", "sit", [[-0.42, 0.02, PI], [0.42, 0.02, PI]]]}

## Stage 2.64: the same for what is a people's own (scripts/town_things.gd), from what it is for and its size: its wells, benches and net racks had stood there and nobody came to them.
static func _use_of(name: String) -> Array:
	var t := TownThings.info(name)
	var front := -float(t.min[1])                                            # (how far it reaches forward)
	var back := front - float(t.d)
	var mid := float(t.min[0]) + float(t.w) * 0.5
	match String(t["for"][0]):
		"well": return ["well", "draw", [[mid, front + 0.42, 0.0], [mid + float(t.w) * 0.5 + 0.42, (front + back) * 0.5, PI / 2]]]
		"fountain": return ["well", "dip", [[mid - 0.5, front + 0.40, 0.0], [mid + 0.5, front + 0.40, 0.0]]] if t.kind == "free" else []
		"net_rack": return ["net", "mend", [[mid - float(t.w) * 0.25, front + 0.42, 0.0], [mid + float(t.w) * 0.25, front + 0.42, 0.0]]]
		"timber", "planks": return ["timber", "mallet", [[mid + 0.4, front + 0.5, 0.0]]]
		"bench": return ["bench", "sit", (t.get("seats", []) as Array).map(func(v: Array) -> Array: return [v[0], -float(v[1]) + 0.02, PI, float(v[2]) - 0.49])]
	return []


func _handy() -> Dictionary:
	var out := {}
	if plan.layout == null: return out
	for e: Array in pieces:
		if not USES.has(e[0]) and not TownThings.is_thing(e[0]): continue
		var x: Transform3D = (e[1] as Node3D).transform
		var use: Array = USES[e[0]] if USES.has(e[0]) else _use_of(e[0])
		if use.is_empty(): continue
		for v: Array in use[2]:
			var at := x * Vector3(v[0], 0, v[1])
			var q := _flat(at)
			var side: Vector3 = x.basis.orthonormalized() * Vector3(sin(v[2]), 0, cos(v[2]))              # (his back to this)
			var stand := q if use[0] != "bench" else q - Vector2(side.x, side.z) * 0.7
			if not plan.walkable(stand) or plan.building_at(stand) >= 0 or absf(ground_y(stand) - x.origin.y) > 0.4: continue
			out.get_or_add(use[0], []).append({"pos": _v3(q, x.origin.y + (float(v[3]) if v.size() > 3 else 0.0) if use[0] == "bench" else ground_y(q)), "yaw": atan2(side.x, side.z), "pose": use[1], "craft": use[0]})
	for b: Dictionary in plan.buildings:                              # (Stage 2.64: a fountain that is a building of its own)
		if b.role != "Fountain": continue
		for e: float in [-0.75, 0.75]:
			var q: Vector2 = b.front_at + b.az * 0.62 + b.ax * e if b.has("front_at") else b.c + b.az * (float((b.he as Vector2).y) + 0.62) + b.ax * e
			if plan.walkable(q) and free_at(q + b.az * 0.5): out.get_or_add("well", []).append({"pos": _v3(q, ground_y(q)), "yaw": atan2(b.az.x, b.az.y), "pose": "dip", "craft": "well"})
	# a line in the water, from the edge of the quay
	for i in range(3, plan.quay.size() - 3, 5):
		var n: Vector2 = plan.quay[i][1]
		var q: Vector2 = plan.quay[i][0] - n * 0.95
		if absf(plan.quay[i][2]) < 14.0 or at_stairs(q, 4.0) or not plan.walkable(q) or not free_at(q - n * 0.8): continue
		out.get_or_add("fish", []).append({"pos": _v3(q, plan.deck(q)), "yaw": atan2(-n.x, -n.y), "pose": "fish", "craft": "fish"})
	for d: Dictionary in plan.piers:
		var q: Vector2 = (d.c as Vector2) + (d.along as Vector2) * (float(d.half) - 0.75) + (d.n as Vector2) * (float(d.out) + 1.2)
		if plan.walkable(q): out.get_or_add("fish", []).append({"pos": _v3(q, ground_y(q)), "yaw": atan2(-d.along.x, -d.along.y), "pose": "fish", "craft": "fish"})
	return out


## Stage 1.82: where people stop to talk: small rings of places facing each other, about the squares, before the church,
## the palace and the tavern, on the quay and at street corners; clear of doors, stalls and the captain's berth.
func _gatherings(others: Array) -> Array:
	var at: Array = []                      # [where, "square" | "quay" | "street"]
	if plan.layout:                          # (Stage 2.26: round the fountains, in the squares and the garden, where streets cross)
		for m: Array in plan.layout.meets:
			for r: float in [float(m[1]), float(m[1]) * 0.55, float(m[1]) * 1.4]:
				for i in 7: at.append([(m[0] as Vector2) + Vector2.from_angle(i * TAU / 7.0 + r) * r, m[2]])
	for c in ([plan.market] + ([plan.loc(plan.g.terreiro[0])] if plan.g.has("terreiro") else [])):
		for r: float in [8.0, 14.0, 20.0]:
			for i in 6: at.append([c + Vector2.from_angle(i * TAU / 6.0 + r) * r, "square"])
	for i in range(4, plan.quay.size() - 4, 5):
		if absf(plan.quay[i][2]) < 110.0: at.append([plan.quay[i][0] - (plan.quay[i][1] as Vector2) * (plan.quay_w - 2.6), "quay"])
	for b in plan.buildings:
		if not b.meta.type in ["house", "court"] and not b.role in ["Church", "Palace"] and b.role == "": continue
		if b.role == "" and int(b.n) % (4 if plan.layout == null else 9) != 0: continue
		var along := Vector2(b.az.y, -b.az.x)
		for s: float in [3.6, -3.6]: at.append([b.step + b.az * 2.6 + along * s, "street"])
	var out: Array = []
	var count := {"square": 0, "quay": 0, "street": 0, "garden": 0}
	for e in at:
		var c: Vector2 = e[0]
		if count[e[1]] >= {"square": 22 if plan.layout else 9, "quay": 5, "street": 18 if plan.layout else 14, "garden": 4}[e[1]]: continue
		if out.any(func(g): return (g.c as Vector2).distance_to(c) < 7.0): continue
		if others.any(func(v): return _flat(v.pos).distance_to(c) < 1.7 and absf(v.pos.y - ground_y(c)) < 2.0): continue
		if plan.buildings.any(func(b): return (b.step as Vector2).distance_to(c) < 2.8): continue
		if not plan.quay.is_empty() and (c.distance_to(plan.shore) < 9.0 or at_stairs(c, 4.0)): continue
		var turn := out.size() * 0.7
		var spots: Array = []
		for i in 4:
			var u := Vector2.from_angle(turn + i * TAU / 4.0)
			var q := c + u * 0.72
			if not free_at(q) or not free_at(c + u * 1.1) or absf(ground_y(q) - ground_y(c)) > 0.35: break
			spots.append({"pos": _v3(q, ground_y(q)), "yaw": atan2(u.x, u.y), "pose": "idle", "ring": out.size()})
		if spots.size() < 4: continue
		count[e[1]] += 1
		out.append({"c": c, "kind": e[1], "spots": spots, "next": 0.0, "lines": 0, "who": -1})
	return out


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Stage 2.65: whose the greatest house of prayer is here (townsfolk.gd), and whether this one is of others.
func faith() -> String:
	if plan.layout == null: return ""
	var k: Dictionary = plan.layout.kit
	return k.get("faith_by", {}).get(plan.bp.port.nation, k.get("faith", ""))


func _other_faith(b: Dictionary) -> bool:
	var f := faith()
	if f == "": return false
	if b.meta.type == "church": return true
	return (String(b.meta.get("role", "")) in ["Mosque", "Mosque_Small"]) != (f == "islam")


## Before the stairs down to a pier.
func at_stairs(q: Vector2, r: float) -> bool: return plan.piers.any(func(d: Dictionary) -> bool: return (d.c as Vector2).distance_to(q) < r)


## Stage 2.65: from out on the water inward: where the quay, or a pier, begins (INF: neither, within so many metres).
func brink(from: Vector2, in_: Vector2, most: float) -> Vector2:
	for k in int(most / 0.05):
		var q := from + in_ * k * 0.05
		if not plan.pier_at(q).is_empty(): return q
		if plan.quay.is_empty(): continue
		var u := plan.quay_at(q)
		if u[1] < 0.3 and float(u[0]) > -0.09 and float(u[0]) < 2.0: return q
	return Vector2.INF


## The player's berth: the clear length of quay before the middle of the town.
func _berth() -> void:
	var best := 0
	for i in plan.quay.size():
		if absf(plan.quay[i][2]) < absf(plan.quay[best][2]): best = i
	var type_id := Game.ship_type if Game.ship_type != "" else "barca"
	var st: Dictionary = World.ships.get(type_id, World.ships.lightCaravel)
	if QuayWorks.low(type_id):                              # (Stage 2.65: a low hull lies at the pier, a tall one at the quay, clear of it)
		for d: Dictionary in plan.piers:
			var face: Vector2 = (d.c as Vector2) + (d.n as Vector2) * (float(d.out) + QuayWorks.DEEP - 1.0)
			if not DockLife.clear_water(plan, face + (d.n as Vector2) * (1.5 + float(st.beam) * 0.5), d.along, d.n, st): continue
			var mid: Vector2 = (d.c as Vector2) + (d.n as Vector2) * (float(d.out) + QuayWorks.DEEP * 0.5)
			var at := mid + (d.along as Vector2) * (float(d.half) - 2.0)
			if not free_at(at): at = mid
			ship_at = {"p": face, "n": d.n, "along": d.along, "spawn": _v3(at, ground_y(at)), "face": atan2(d.n.x, d.n.y), "pier": d}
			return
	elif not plan.piers.is_empty():
		var bd := INF
		for i in range(1, plan.quay.size() - 1):
			var t: float = plan.quay[i][2]
			var half_ := float(st.length) * 0.5
			if absf(t) >= bd or minf(absf(t - float(plan.quay[0][2])), absf(t - float(plan.quay[-1][2]))) < half_ * 0.7: continue
			if plan.piers.any(func(d: Dictionary) -> bool: return absf(((plan.quay[i][0] as Vector2) - (d.c as Vector2)).dot(d.along)) < half_ + float(d.half) + 2.5 and (plan.quay[i][0] as Vector2).distance_to(d.c) < 90.0): continue
			if plan.jetties.any(func(j: Array) -> bool: return (j[0][0] as Vector2).distance_to(plan.quay[i][0]) < half_ + float(j[2]) + 3.0): continue
			bd = absf(t)
			best = i
	var p: Vector2 = plan.quay[best][0] if not plan.quay.is_empty() else plan.shore
	var n: Vector2 = plan.quay[best][1] if not plan.quay.is_empty() else plan.out
	var along := Vector2(-n.y, n.x)
	# one comes ashore clear of her rigging, a little past her bow or stern
	var past := float(st.length) * 0.5 + 7.0
	var spawn := p - n * 5.0
	for t: float in [past, -past, past + 3.0, -past - 3.0, past + 6.0, -past - 6.0, 0.0]:
		if free_at(p - n * 5.0 + along * t): spawn = p - n * 5.0 + along * t; break
	if not free_at(spawn) and plan.ramped():                 # (Stage 2.49: a beach full of boats: the nearest clear place)
		for i in range(1, 400):
			var q := spawn + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.1
			if free_at(q) and free_at(q + n * 1.2) and free_at(q - n * 1.2): spawn = q; break
	ship_at = {"p": p, "n": n, "along": along, "spawn": _v3(spawn, ground_y(spawn)), "face": atan2(n.x, n.y)}


# ------------------------------------------------------------------ the ways about
func _step_nav() -> float:
	if _region == null:
		var t0 := Time.get_ticks_msec()
		nav_ms = t0
		_region = NavigationRegion3D.new()
		add_child(_region)
		NavigationServer3D.region_set_use_async_iterations(_region.get_rid(), false)
		var map := get_world_3d().navigation_map
		NavigationServer3D.map_set_link_connection_radius(map, 0.8)
		NavigationServer3D.map_set_use_async_iterations(map, false)      # (the ways are asked for as soon as it is laid)
		NavigationServer3D.map_set_cell_size(map, 0.16)
		NavigationServer3D.map_set_cell_height(map, 0.2)
		NavigationServer3D.map_set_merge_rasterizer_cell_scale(map, 0.1)
		NavigationServer3D.map_set_edge_connection_margin(map, 0.35)
		# (Stage 2.36: in tiles, each a region of its own: one mesh has room for 65,000 corners, and Lisbon with all its trees and bushes has more. And two can be laid at once.)
		var src := NavigationMeshSourceGeometryData3D.new()
		src.add_faces(_faces, Transform3D.IDENTITY)
		_faces = PackedVector3Array()
		var r := plan.ground_rect()
		var across := maxi(1, ceili(r.size.x / 170.0))
		var down := maxi(1, ceili(r.size.y / 170.0))
		var step := Vector2(ceilf(r.size.x / across / 0.16), ceilf(r.size.y / down / 0.16)) * 0.16
		var from := (r.position / 0.16).floor() * 0.16
		_tiles = across * down
		for i in _tiles:
			var region := _region if i == 0 else NavigationRegion3D.new()
			if i > 0:
				add_child(region)
				NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
			var nm := NavigationMesh.new()
			nm.cell_size = 0.16
			nm.cell_height = 0.2
			nm.agent_radius = 0.16
			nm.agent_height = 1.6 if _low.is_empty() else 1.0             # (Stage 2.48: where there are low doors, people stoop)
			nm.agent_max_climb = 0.25
			nm.agent_max_slope = 50.0
			nm.edge_max_length = 0.0
			nm.border_size = 0.64 if _tiles > 1 else 0.0
			var at := from + Vector2(i % across, i / across) * step
			nm.filter_baking_aabb = AABB(Vector3(at.x, -4.0, at.y), Vector3(step.x, 100.0, step.y)).grow(0.0)
			if _tiles > 1:
				nm.filter_baking_aabb.position -= Vector3(0.64, 0.0, 0.64)
				nm.filter_baking_aabb.size += Vector3(1.28, 0.0, 1.28)
			if at_once:
				NavigationServer3D.bake_from_source_geometry_data(nm, src)
				region.navigation_mesh = nm
				continue
			NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func() -> void:
				region.navigation_mesh = nm
				nav_ms = Time.get_ticks_msec() - t0
				_tiles -= 1
				_nav_done = _tiles == 0)
		if at_once:
			nav_ms = Time.get_ticks_msec() - nav_ms
			return 1.0
	if not _nav_done:
		OS.delay_msec(2)
		return minf(0.9, (Time.get_ticks_msec() - nav_ms) / 30000.0)
	return 1.0


## The way from one place to another. (Asked for like this because map_get_path() gives up after 4096 polygons, short
## of the far side of a town.)
static var _ask: NavigationPathQueryParameters3D
static var _answer: NavigationPathQueryResult3D
static func way(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	if _ask == null:
		_ask = NavigationPathQueryParameters3D.new()
		_ask.path_search_max_polygons = 0
		_answer = NavigationPathQueryResult3D.new()
	_ask.map = map
	_ask.start_position = from
	_ask.target_position = to
	NavigationServer3D.query_path(_ask, _answer)
	return _answer.path


var routes: TownRoutes                    # Stage 2.26: by the streets (null in a town that has none laid out)

## Somebody's way from one place to another. lane: which side of the street he keeps to (-1 .. 1).
func route(map: RID, from: Vector3, to: Vector3, lane := 0.0) -> PackedVector3Array:
	return routes.way(map, from, to, lane) if routes else way(map, from, to)


## Standing places that turned out to be shut in by furniture are left out.
func prune() -> void:
	if plan.layout and routes == null: routes = TownRoutes.new(self)
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_force_update(map)
	var from: Vector3 = ship_at.spawn
	if way(map, from, folk_data.keepers.values()[0].pos).is_empty():
		push_warning("town: the ways about aren't laid yet; standing places not checked")
		return
	var there := func(v: Dictionary, reach := 0.9) -> bool:
		var path := way(map, from, v.pos)
		return not path.is_empty() and _flat(path[-1]).distance_to(_flat(v.pos)) < reach and absf(path[-1].y - v.pos.y) < 1.0
	folk_data.gather = folk_data.gather.filter(func(g): return there.call(g.spots[0]) and there.call(g.spots[2]))
	for i in folk_data.gather.size():
		for v in folk_data.gather[i].spots: v.ring = i
	for h in folk_data.homes.values():
		h.spots = h.spots.filter(there)
		var beds: Array = h.beds.filter(func(v): return there.call(v, 1.8))
		if not beds.is_empty(): h.beds = beds


# ------------------------------------------------------------------ while one walks about
## The building someone is in, and the storey: {} outside.
func room_at(p: Vector3) -> Dictionary:
	var n := plan.building_at(Vector2(p.x, p.z))
	for d: Vector2 in [Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
		if n >= 0: break
		n = plan.building_at(Vector2(p.x, p.z) + d)
	if n < 0: return {}
	var b: Dictionary = plan.buildings[n]
	var l: Vector3 = b.inv * p
	var lv := 0
	for k in (b.meta.levels as Array).size():
		if l.y > float(b.meta.levels[k]) - 0.9: lv = k
	var i: Array = _room_of(b, l) if lv == 0 and b.meta.has("rooms") else b.meta.inners[lv] if b.meta.has("inners") else b.meta.inner
	if l.x < i[0] or l.x > i[2] or -l.z < i[1] - 0.15 or -l.z > i[3] or l.y < -0.5 or l.y > float(b.meta.height) + 0.5: return {}
	if b.meta.has("solid") and -l.z > 11.4 and Vector2(l.x, -l.z - 12.0).length() > 4.1: return {}       # (Stage 2.25: beside its round apse is out in the street)
	return {"b": b, "level": lv}


## Stage 2.64: of a house round a court, the wing that is (at l, in the house's own measure), or else the main room.
static func _room_of(b: Dictionary, l: Vector3) -> Array:
	for w: Array in b.meta.rooms: if l.x >= w[0] and l.x <= w[2] and -l.z >= w[1] and -l.z <= w[3]: return w
	return b.meta.inner


## Stage 2.25: the room the captain himself is in. He is in when he has come through the doorway into the room, and out again when he is
## out of the door: not while he brushes past an open one outside.
func room_of_player(p: Vector3) -> Dictionary:
	var r := room_at(p)
	if r.is_empty() or r.b.n == _in or r.level > 0: return r
	var i: Array = _room_of(r.b, r.b.inv * p) if r.b.meta.has("rooms") else r.b.meta.inners[0] if r.b.meta.has("inners") else r.b.meta.inner
	return r if -(r.b.inv * p as Vector3).z > float(i[1]) + 0.28 else {}


## Under a palace's loggia or in the gallery over it: open to the square, so seen from there.
func in_loggia(b: Dictionary, p: Vector3) -> bool:
	if not b.meta.has("hall_x"): return false
	var l: Vector3 = b.inv * p
	return l.x > float(b.meta.hall_x) and l.z > float(b.front) - float(b.meta.porch) and l.y < 8.0


# ------------------------------------------------------------------ low doors and eaves (Stage 2.48)
const LOW_CELL := 8.0
const LETTERS := "0123456789abcdefghijk"
var _low := {}                   # square of the town -> the low houses that reach into it: those whose kit has a "head" (tools/towns/kits/doorway.py)

func _is_low(b: Dictionary) -> void:
	var h: Dictionary = b.meta.head
	var w: float = (h.rows[0] as String).length() * float(h.c)
	var d: float = (h.rows as Array).size() * float(h.c)
	var box: AABB = b.at * AABB(Vector3(h.x, 0, -float(h.y) - d), Vector3(w, 1, d))
	for j in range(floori(box.position.z / LOW_CELL), floori(box.end.z / LOW_CELL) + 1):
		for i in range(floori(box.position.x / LOW_CELL), floori(box.end.x / LOW_CELL) + 1):
			(_low.get_or_add(Vector2i(i, j), []) as Array).append(b)


func any_low() -> bool: return not _low.is_empty()


## How high it is over the head of someone at p (his feet) who goes that way (a level direction, or nothing), under him, behind him and a little ahead: INF where there is nothing to mind.
func headroom(p: Vector3, way := Vector3.ZERO) -> float:
	var out := INF
	if _low.is_empty(): return out
	for f: float in [0.0, 0.3, 0.65, -0.25]:
		if f != 0.0 and way == Vector3.ZERO: break
		var q := p + way * f
		for b: Dictionary in _low.get(Vector2i(floori(q.x / LOW_CELL), floori(q.z / LOW_CELL)), []):
			var h: Dictionary = b.meta.head
			var l: Vector3 = b.inv * q
			if l.y > float(b.meta.get("sill", b.meta.levels[0])) + 1.2: continue                      # (upstairs)
			var j := floori((-l.z - float(h.y)) / float(h.c))
			if j < 0 or j >= (h.rows as Array).size(): continue
			var row: String = h.rows[j]
			var i := floori((l.x - float(h.x)) / float(h.c))
			if i < 0 or i >= row.length() or row[i] == ".": continue
			out = minf(out, LETTERS.find(row[i]) * 0.1)
	return out


var _in := -1
var _in_level := -1
var _uncut := false
## Cut the roof and the storeys above away from the building the player is in. whole (Stage 2.38): he looks about in there with his own eyes, so all of it stays, ceilings and all.
func show_room(r: Dictionary, whole := false) -> void:
	var n: int = r.b.n if not r.is_empty() else -1
	var lv: int = r.level if not r.is_empty() else -1
	if n == _in and lv == _in_level and whole == _uncut: return
	_uncut = whole
	for k in [_in, n]:
		if k < 0: continue
		var b: Dictionary = plan.buildings[k]
		var here: bool = k == n
		if whole and here:
			var all: Array = [b.roof] if b.roof else []
			for e: MeshInstance3D in all + b.levels + b.get("sides", []): e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			for c in b.node.get_children():
				if c.name in ["Sign", "Bracket"]: c.visible = true
			if b.room:
				for f: Node3D in b.room.floors: f.visible = true
			continue
		if b.roof: b.roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if here else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for j in b.levels.size():
			b.levels[j].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if here and j > lv else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for e: MeshInstance3D in b.get("sides", []): e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if here else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if b.has("signs"):                    # (Stage 2.26: a sign goes with the storey it is fixed to)
			var cut: float = b.meta.levels[lv + 1] if lv + 1 < b.meta.levels.size() else float(b.meta.get("height", 99.0))
			for c in b.node.get_children(): if c.name in ["Sign", "Bracket"]: c.visible = not here or c.position.y + 0.1 < cut
		if b.room:
			for j in b.room.floors.size(): b.room.floors[j].visible = not here or j <= lv
	_in = n
	_in_level = lv


## Furnish the rooms near the player, one building a call, and clear those far behind. `all`: everything near, at once.
func tend(p: Vector3, all := false) -> void:
	var q := Vector2(p.x, p.z)
	while true:
		var best := {}
		var bd := NEAR_ROOMS
		for b in plan.buildings:
			var d: float = (b.c as Vector2).distance_to(q) - (b.he as Vector2).x
			if b.room == null and d < bd:
				bd = d
				best = b
			elif b.room and d > FAR_ROOMS:
				b.room.node.queue_free()
				b.room = null
		if best.is_empty(): return
		_furnish(best)
		if not all: return


func _furnish(b: Dictionary) -> void:
	var node := Node3D.new()
	b.node.add_child(node)
	var body := StaticBody3D.new()
	add_child(body)
	node.tree_exited.connect(body.queue_free)
	var floors: Array = []
	var lights: Array = []
	for k in (b.meta.levels as Array).size():
		var fl := Node3D.new()
		node.add_child(fl)
		floors.append(fl)
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.8, 0.56)
		o.omni_range = 16.0 if b.meta.type in ["church", "warehouse", "mosque"] or b.meta.get("hall", false) else (12.0 if b.meta.type == "chapel" else 8.5)
		o.omni_attenuation = 0.7
		o.position = Vector3(0, float(b.meta.levels[k]) + (5.0 if b.meta.type == "church" else 3.4 if b.meta.type == "mosque" else (3.6 if b.meta.type == "chapel" else 2.4)), 0)
		if b.meta.has("inners"):
			var i: Array = b.meta.inners[k]
			o.omni_range = 19.0
			o.position = Vector3((float(i[0]) + float(i[2])) * 0.5, float(b.meta.levels[k]) + 3.7, -(float(i[1]) + float(i[3])) * 0.5)
		o.visible = false
		fl.add_child(o)
		lights.append(o)
	for it in b.fit.items:
		if it[0] == "chain":                    # (Stage 2.64: what a mosque's lamps hang by, as long as it has to be)
			var c := MeshInstance3D.new()
			c.mesh = _chain()
			c.position = it[1] + Vector3(0, float(it[3]) * 0.5, 0)
			c.scale.y = float(it[3])
			c.visibility_range_end = 45.0
			floors[0].add_child(c)
			continue
		var fm: Dictionary = TownPlan.furn(it[0])
		var lv := 0
		for k in floors.size():
			if it[1].y > float(b.meta.levels[k]) - 0.5: lv = k
		var mi := MeshInstance3D.new()
		mi.mesh = TownThings.mesh(it[0]) if TownThings.is_thing(it[0]) else _furn[it[0]]
		mi.transform = Transform3D(Basis(Vector3.UP, it[2]), it[1])
		mi.visibility_range_end = 45.0
		floors[lv].add_child(mi)
		if fm.solid and TownSolids.has(_room_name(it[0])): TownSolids.stand(body, _room_name(it[0]), b.at * mi.transform)
		elif fm.solid:
			var bx := _box_of(fm)
			var x: Transform3D = b.at * mi.transform
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = bx.size * x.basis.get_scale()
			cs.shape = bs
			cs.transform = Transform3D(x.basis.orthonormalized(), x * bx.get_center())
			body.add_child(cs)
	b.room = {"node": node, "floors": floors, "lights": lights}
	if b.n == _in:
		for j in floors.size(): floors[j].visible = j <= _in_level


static var _chain_: Mesh

static func _chain() -> Mesh:
	if _chain_ == null:
		var c := CylinderMesh.new()
		c.height = 1.0
		c.top_radius = 0.012
		c.bottom_radius = 0.012
		c.radial_segments = 4
		c.rings = 0
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.30, 0.25, 0.16)
		c.material = mt
		_chain_ = c
	return _chain_


## Doors: opened by whoever comes near (townsfolk call at_door as they walk), closing behind them.
## Somebody of the town at a door: he opens it for himself, and shuts it behind him.
func at_door(p: Vector3, reach := 1.9) -> void:
	var q := Vector2(p.x, p.z)
	var n := plan.building_at(q)
	for d: Vector2 in [Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, 1.6), Vector2(0, -1.6)]:
		if n >= 0: break
		n = plan.building_at(q + d)
	if n < 0: return
	var b: Dictionary = plan.buildings[n]
	if (b.sill as Vector2).distance_to(q) < reach + float(b.meta.door[1]) * 0.5 and absf(p.y - b.y) < 1.6:
		b.want = 1.2
		b.ajar = false


## Stage 2.55: the door the captain has before him ({}: none): one he looks at, within reach.
func door_before(p: Vector3, facing: float) -> Dictionary:
	var q := Vector2(p.x, p.z)
	var ahead := Vector2(-sin(facing), -cos(facing))
	var best := {}
	var most := 0.25
	for d: Vector2 in [Vector2.ZERO, Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, 1.6), Vector2(0, -1.6)]:
		var n := plan.building_at(q + d)
		if n < 0: continue
		var b: Dictionary = plan.buildings[n]
		if (b.leaves as Array).is_empty() or absf(p.y - b.y - float(b.meta.levels[0]) * 0.5) > 1.3: continue
		var to: Vector2 = (b.sill as Vector2) - (b.az as Vector2) * 0.15 - q
		if to.length() > 1.5 + float(b.meta.door[1]) * 0.5: continue
		var s := (to.normalized().dot(ahead) if to.length() > 0.5 else 0.6) - to.length() * 0.1
		if s > most:
			most = s
			best = b
	return best


signal door_moved(b: Dictionary, opening: bool)


func door_at(b: Dictionary) -> Vector3:
	return Vector3(b.sill.x, float(b.y) + float(b.meta.levels[0]) + 1.0, b.sill.y)


## Is he within, for the lock's sake: on the house's side of its door.
func within_door(b: Dictionary, p: Vector3) -> bool:
	return plan.building_at(Vector2(p.x, p.z)) == int(b.n) and (Vector2(p.x, p.z) - (b.sill as Vector2)).dot(b.az) < -0.05


## A mesh of the same shape in one piece, for shadows.
static func shade_mesh(mesh: Mesh) -> ArrayMesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(i)
		var o := v.size()
		v.append_array(a[Mesh.ARRAY_VERTEX])
		if a[Mesh.ARRAY_INDEX] == null: for k in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(): ix.append(o + k)
		else: for k: int in a[Mesh.ARRAY_INDEX]: ix.append(o + k)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if _plain == null:
		_plain = StandardMaterial3D.new()
		_plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.surface_set_material(0, _plain)
	return out

static var _plain: StandardMaterial3D


func _draw_whole(b: Dictionary, yes: bool) -> void:
	if b.whole.visible == yes: return
	b.whole.visible = yes
	for n: MeshInstance3D in b.levels: n.visible = not yes
	if b.roof: b.roof.visible = not yes
	for l in b.leaves: l[0].visible = not yes


## Is the camera in this house, or nearly? (Indoors it may stand in the next one: that mustn't hide everything from it.)
func _eye_in(b: Dictionary, eye: Vector3) -> bool:
	if eye.x == INF: return false
	var v := Vector2(eye.x, eye.z) - (b.c as Vector2)
	return absf(v.dot(b.ax)) < b.he.x + 2.5 and absf(v.dot(b.az)) < b.he.y + 2.5 and eye.y < b.y + float(b.meta.get("height", 6.0)) + 3.0


func doors(delta: float, p: Vector3, indoors_light: float) -> void:
	var q := Vector2(p.x, p.z)
	var eye := Vector3(INF, INF, INF)
	if is_inside_tree() and get_viewport().get_camera_3d(): eye = get_viewport().get_camera_3d().global_position
	for b in plan.buildings:
		b.want = maxf(0.0, b.want - delta)
		if b.ajar and (b.sill as Vector2).distance_to(q) > 26.0: b.ajar = false          # (somebody has shut it)
		var goal := 1.0 if b.want > 0.0 or b.ajar or b.get("stay_open", false) else 0.0
		if b.shutter:
			if goal == 0.0 and b.open > 0.0 and absf((q - (b.sill as Vector2)).dot(b.az) + 0.15) < 0.45 and absf((q - (b.sill as Vector2)).dot(b.ax)) < float(b.meta.door[1]) * 0.6 + 0.3 and absf(p.y - b.y) < 2.0: goal = maxf(b.open, 0.5)          # (he is standing in it)
			var off: bool = goal > 0.0 or b.open > 0.3
			if b.shutter.disabled != off: b.shutter.disabled = off
		if b.open != goal:
			if b.open == 0.0: door_moved.emit(b, true)
			elif goal == 0.0 and b.open >= 0.999: door_moved.emit(b, false)
			b.open = move_toward(b.open, goal, delta * 2.6)
			var a := smoothstep(0.0, 1.0, b.open) * 1.8
			for l in b.leaves: l[0].rotation.y = a if l[1] > 0.0 else PI - a
		if b.has("occluder"): b.occluder.visible = b.n != _in and b.open <= 0.0 and (_in < 0 or (b.c as Vector2).distance_to(plan.buildings[_in].c) > 16.0) and not _eye_in(b, eye)
		_draw_whole(b, b.n != _in and b.open <= 0.0 and (b.c as Vector2).distance_to(q) > WHOLE_AT + (0.0 if b.whole.visible else 5.0))
		if b.room:
			var lit: bool = b.n == _in or (b.open > 0.05 and (b.c as Vector2).distance_to(q) < 16.0)
			for k in b.room.lights.size():
				var o: OmniLight3D = b.room.lights[k]
				o.visible = lit and indoors_light > 0.4 and (b.n != _in or k == _in_level) and (b.n == _in or k == 0)
				o.light_energy = indoors_light * (1.0 if b.n == _in else 0.45)
