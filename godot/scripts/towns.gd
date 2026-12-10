extends Node3D
## Builds each port town: stone quay along the shore, a wooden pier out to deep water (with collision),
## warehouses, a street grid of houses (style by region), a church or minaret, fort towers with wall
## stretches, windmills on the hills, cargo on the quays and a glowing ring at the berth.
## Port data gains computed fields: out, pier_end, berth_side (used by World.find_berth).

const STYLE := {
	"Portugal": {"houses": ["House_A", "House_B", "House_C", "House_D"], "tints": [Color(1, 1, 1), Color(1, 0.94, 0.82), Color(0.98, 0.86, 0.78), Color(0.92, 0.95, 1.0), Color(1, 0.97, 0.88)]},
	"Castile": {"houses": ["House_A", "House_B", "House_D", "House_Flat_B", "House_C"], "tints": [Color(1, 1, 1), Color(1, 0.93, 0.80), Color(1, 0.97, 0.9), Color(0.97, 0.88, 0.74)]},
	"Aragon": {"houses": ["House_A", "House_D", "House_Flat_A", "House_C"], "tints": [Color(1, 0.95, 0.85), Color(1, 0.9, 0.76), Color(1, 1, 1)]},
	"Morocco": {"houses": ["House_Flat_A", "House_Flat_B"], "tints": [Color(1, 1, 1), Color(1, 0.92, 0.80), Color(0.96, 0.86, 0.72), Color(0.92, 0.95, 1.0)], "minaret": true},
	"Tlemcen": {"houses": ["House_Flat_A", "House_Flat_B", "House_Flat_A"], "tints": [Color(1, 1, 1), Color(0.98, 0.97, 0.94), Color(0.95, 0.9, 0.8)], "minaret": true},
	# the North (Stage 1.23): each nation's own buildings (they carry their own colours, so the tints only vary
	# them a little). "landmark" and "warehouse" replace the Iberian church and warehouse.
	"England": {"houses": ["House_Tudor_A", "House_Tudor_B", "House_Tudor_A", "Cottage_Thatch"], "tints": [Color(1, 1, 1), Color(0.97, 0.95, 0.9), Color(0.93, 0.92, 0.9)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},
	"Scotland": {"houses": ["House_Scots_A", "House_Scots_B", "Cottage_Thatch"], "tints": [Color(1, 1, 1), Color(0.95, 0.95, 0.93), Color(0.9, 0.9, 0.9)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},
	"Netherlands": {"houses": ["House_Dutch_A", "House_Dutch_B", "House_Dutch_A"], "tints": [Color(1, 1, 1), Color(0.95, 0.9, 0.88), Color(1, 0.96, 0.9), Color(0.9, 0.86, 0.84)],
		"landmark": "Church_Brick", "warehouse": "Warehouse_North"},
	"France": {"houses": ["House_French_A", "House_French_B", "House_French_A"], "tints": [Color(1, 1, 1), Color(0.97, 0.95, 0.9), Color(0.93, 0.93, 0.92)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},
	"Hanse": {"houses": ["House_Hanse", "House_Dutch_A", "House_Hanse"], "tints": [Color(1, 1, 1), Color(0.94, 0.9, 0.88), Color(0.9, 0.86, 0.84)],
		"landmark": "Church_Brick", "warehouse": "Warehouse_North"},
	"Denmark": {"houses": ["House_Nordic_A", "House_Nordic_B", "House_Nordic_A"], "tints": [Color(1, 1, 1), Color(0.95, 0.95, 0.95), Color(0.9, 0.92, 0.95)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},
}
## Town size by the port's kind (data/ports.json): capitals, ordinary ports, fishing villages. "radius" overrides.
const RADIUS := {"capital": 190.0, "port": 120.0, "village": 60.0}

var rings: Array = []
var _sails: Array = []


## Towns further than the view-distance setting (Settings.view("towns")) aren't drawn (fading out over 300 m).


func build() -> void:
	for p in World.ports:
		_build_port(p)
	# with 22 towns spread over a big map, only the near ones need drawing
	_view_ranged = []
	for gi: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if gi.visibility_range_end <= 0.0:
			_view_ranged.append(gi)
			gi.visibility_range_end_margin = 300.0
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	apply_view()
	Settings.changed.connect(apply_view)


var _view_ranged: Array = []
func apply_view() -> void:
	var d := Settings.view("towns")
	for gi in _view_ranged:
		if is_instance_valid(gi):
			(gi as GeometryInstance3D).visibility_range_end = d


func _process(delta: float) -> void:
	var a := 0.35 + 0.25 * sin(World.time * 3.0)
	for r in rings:
		(r.material_override as StandardMaterial3D).albedo_color.a = a
	for s in _sails:
		s.rotate_object_local(Vector3(0, 0, 1), delta * 0.6)


func _flat_ok(pos: Vector2, r: float, hmin := 1.4, hmax := 60.0) -> bool:
	var h := World.height_at(pos.x, pos.y)
	if h < hmin or h > hmax:
		return false
	var mx := h
	var mn := h
	for o: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		var hh := World.height_at(pos.x + o.x, pos.y + o.y)
		mx = maxf(mx, hh)
		mn = minf(mn, hh)
	return mn > 0.6 and mx - mn < r * 0.55


func _build_port(p: Dictionary) -> void:
	var town := Vector2(p.town[0], p.town[1])
	var dock := Vector2(p.dock[0], p.dock[1])
	var out := (dock - town).normalized()
	var side := Vector2(-out.y, out.x)
	var face := atan2(out.x, out.y)          # rotation.y that turns a prop's front (+Z) toward the sea
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p.id)
	var style: Dictionary = STYLE.get(p.nation, STYLE.Portugal)
	var big: bool = p.big
	var kind: String = p.get("kind", "capital" if big else "port")
	var village := kind == "village"

	# shoreline point between town and dock
	var shore := town
	for k in 200:
		var q := town + out * k * 2.0
		if World.height_at(q.x, q.y) < 0.3:
			shore = q
			break

	# pier (6 m segments) out to deep water, with collision
	var seg := 6.0
	var n_seg := clampi(int(ceil(shore.distance_to(dock) * 0.85 / seg)), 3 if village else 4, 12)
	var pier_len := n_seg * seg
	var pier_xf := []
	for k in n_seg:
		var c := shore + out * (k * seg + seg * 0.5 - 3.0)
		pier_xf.append(Transform3D(Basis().rotated(Vector3.UP, face), Vector3(c.x, 0.0, c.y)))
	add_child(Props.multimesh("Pier", pier_xf))
	var pier_end := shore + out * (pier_len - 3.0)
	World.add_obstacle(shore + out * (pier_len * 0.5 - 3.0), out, pier_len * 0.5 + 0.5, 3.2)

	# berth side: whichever side of the pier has more open water
	var open_l := 0
	var open_r := 0
	for k in range(1, 6):
		for s: float in [1.0, -1.0]:
			var q := pier_end - out * k * 6.0 + side * s * 10.0
			if not World.is_blocked(q.x, q.y):
				if s > 0: open_l += 1
				else: open_r += 1
	p["out"] = [out.x, out.y]
	p["pier_end"] = [pier_end.x, pier_end.y]
	p["berth_side"] = 1 if open_l >= open_r else -1

	# quay segments along the shoreline either side of the pier
	var quay_xf := []
	var cargo_xf := []
	var kind0: String = p.get("kind", "capital" if p.big else "port")
	var quay_n := 6 if (kind0 == "capital" and p.id == "lisbon") or p.nation != "Portugal" else (0 if kind0 == "village" else 2 + rng.randi() % 3)
	for k in range(-quay_n, quay_n + 1):
		if absi(k) < 1:
			continue
		var base := shore + side * k * 10.0
		var found := Vector2.INF
		for m in range(-25, 26):
			var q := base + out * m * 2.0
			if World.height_at(q.x, q.y) < 0.3 and World.height_at(q.x - out.x * 4.0, q.y - out.y * 4.0) > 0.3:
				found = q
				break
		if found == Vector2.INF:
			continue
		if World.height_at(found.x - out.x * 8.0, found.y - out.y * 8.0) > 6.0:
			continue  # cliffs: no quay
		var c := found - out * 2.0
		quay_xf.append(Transform3D(Basis().rotated(Vector3.UP, face), Vector3(c.x, 0.0, c.y)))
		World.add_obstacle(c, side, 5.0, 2.6)
		if rng.randf() < 0.4:
			var cc := c - out * 1.0 + side * rng.randf_range(-3, 3)
			cargo_xf.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU), Vector3(cc.x, 1.6, cc.y)))
	if not quay_xf.is_empty():
		add_child(Props.multimesh("Quay", quay_xf))
	var pc := pier_end - out * 4.0 + side * 1.2
	cargo_xf.append(Transform3D(Basis().rotated(Vector3.UP, face + 0.3), Vector3(pc.x, 1.6, pc.y)))
	add_child(Props.multimesh("Cargo", cargo_xf))

	var occupied := []  # [pos, radius]
	var place := func(pos: Vector2, rad: float) -> bool:
		for o in occupied:
			if pos.distance_to(o[0]) < rad + o[1]:
				return false
		if _dist_to_segment(pos, shore - out * 4.0, pier_end) < rad + 6.0:
			return false
		occupied.append([pos, rad])
		return true

	if p.nation == "Portugal" and p.id != "lisbon":
		_portuguese_town(p, shore, out, side, face, rng, place, style, pier_end)
	else:
		# warehouses behind the quay
		var wh_xf := []
		for s: float in ([1.0] if village else [-1.0, 1.0]):
			var c := shore - out * 16.0 + side * s * 20.0
			if _flat_ok(c, 9.0, 1.0, 20.0) and place.call(c, 10.0):
				wh_xf.append(Transform3D(Basis().rotated(Vector3.UP, face), Vector3(c.x, World.height_at(c.x, c.y) - 0.3, c.y)))
		if not wh_xf.is_empty():
			add_child(Props.multimesh(String(style.get("warehouse", "Warehouse")), wh_xf, [], true))

		# church (or minaret) a little inland
		var landmark: String = style.get("landmark", "Minaret" if style.get("minaret", false) else "Church")
		for t in 12:
			var c := shore - out * (55.0 + t * 8.0) + side * rng.randf_range(-20, 20)
			if _flat_ok(c, 12.0) and place.call(c, 18.0):
				add_child(Props.multimesh(landmark, [Transform3D(Basis().rotated(Vector3.UP, face), Vector3(c.x, World.height_at(c.x, c.y) - 0.4, c.y))]))
				break

		# fort towers flanking the harbour, with wall stretches running inland
		var tower_xf := []
		var wall_xf := []
		for s: float in ([] if village else [-1.0, 1.0]):      # villages have no fort
			for t in 10:
				var c := shore + side * s * (70.0 + t * 6.0) - out * 6.0
				if World.height_at(c.x, c.y) > 1.2 and place.call(c, 6.0):
					tower_xf.append(Transform3D(Basis(), Vector3(c.x, World.height_at(c.x, c.y) - 0.5, c.y)))
					if big:
						for w in range(1, 5):
							var wc := c - out * (w * 12.0 - 5.0)
							if World.height_at(wc.x, wc.y) > 1.0:
								wall_xf.append(Transform3D(Basis().rotated(Vector3.UP, face + PI / 2.0), Vector3(wc.x, World.height_at(wc.x, wc.y) - 1.0, wc.y)))
					break
		if not tower_xf.is_empty():
			add_child(Props.multimesh("Tower", tower_xf))
		if not wall_xf.is_empty():
			add_child(Props.multimesh("Wall", wall_xf))

		# houses on a street grid facing the water
		var houses := {}
		var tints := {}
		var radius: float = p.get("radius", RADIUS.get(kind, 120.0))
		var origin := shore - out * 26.0
		var cell := 14.0
		for gi in range(-int(radius / cell), int(radius / cell) + 1):
			for gj in range(0, int(radius * 1.1 / cell)):
				if gi % 4 == 0 or gj % 3 == 2:
					continue  # streets
				var c := origin + side * gi * cell - out * gj * cell + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
				var dist := c.distance_to(origin) / radius
				if dist > 1.0 or rng.randf() < dist * dist * 0.7:
					continue
				if not _flat_ok(c, 6.0) or not place.call(c, 6.0):
					continue
				var name: String = style.houses[rng.randi() % style.houses.size()]
				var rot := face + (PI if rng.randf() < 0.15 else 0.0) + rng.randf_range(-0.05, 0.05)
				var sc := rng.randf_range(0.9, 1.1)
				if not houses.has(name):
					houses[name] = []
					tints[name] = []
				houses[name].append(Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3(sc, rng.randf_range(0.95, 1.08), sc)), Vector3(c.x, World.height_at(c.x, c.y) - 0.35, c.y)))
				tints[name].append((style.tints[rng.randi() % style.tints.size()] as Color).srgb_to_linear())
		for name in houses:
			add_child(Props.multimesh(name, houses[name], tints[name]))

		# windmills on high ground behind the town
		var mills := 0
		for t in 40:
			if mills >= (3 if big else (1 if village else 2)):
				break
			var c := origin - out * rng.randf_range(radius * 0.8, radius * 1.6) + side * rng.randf_range(-radius, radius)
			if World.height_at(c.x, c.y) > 14.0 and _flat_ok(c, 5.0, 10.0, 120.0) and place.call(c, 8.0):
				var xf := Transform3D(Basis().rotated(Vector3.UP, face + rng.randf_range(-0.6, 0.6)), Vector3(c.x, World.height_at(c.x, c.y) - 0.4, c.y))
				add_child(Props.multimesh("Windmill", [xf]))
				var sails := MeshInstance3D.new()
				sails.mesh = Props.mesh("Windmill_Sails")
				sails.transform = xf * Props.local_transform("Windmill_Sails")
				add_child(sails)
				_sails.append(sails)
				mills += 1

	# berth ring (where to press F)
	var berth: Dictionary = World.find_berth(p, 18.0, 5.0)
	p["ring"] = [berth.pos.x, berth.pos.y]
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 24.0
	tm.outer_radius = 26.5
	tm.rings = 48
	tm.ring_segments = 6
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(1.0, 0.88, 0.45, 0.55)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rm
	ring.scale = Vector3(1, 0.05, 1)
	ring.position = Vector3(berth.pos.x, 1.2, berth.pos.y)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	rings.append(ring)


# ------------------------------------------------------------------ Portugal's smaller towns and villages
## Each Portuguese town besides Lisbon has its own size and character: houses strung along lanes that follow
## the ground (climbing the hill at Porto and Funchal, along the beach at Nazaré), its own landmarks (a castle
## keep on the height at Tavira and Sines, town walls at Lagos and Asilah, a sea wall across the isthmus at
## Ceuta, a chapel on Nazaré's headland), and local trades (salt pans, boats hauled up the beach, sugar terraces).
const PT_LAYOUTS := {
	"porto": {"houses": 34, "lanes": 3, "uphill": true, "spread": 95.0, "kinds": ["House_Tall", "House_Tall", "House_C", "House_A", "House_D", "Cottage_B"],
		"top": "Church", "warehouses": 2, "walls": "arc", "towers": 3, "mills": 1, "drop": 3.6},
	"lagos": {"houses": 30, "lanes": 4, "spread": 72.0, "kinds": ["House_A", "House_B", "House_C", "Cottage_A", "House_Flat_A"],
		"church": true, "warehouses": 1, "walls": "ring", "towers": 5, "harbour_fort": true, "mills": 2},
	"tavira": {"houses": 22, "lanes": 3, "spread": 64.0, "kinds": ["House_B", "Cottage_A", "Cottage_B", "House_A", "House_Flat_A"],
		"top": "Castle_Keep", "church": true, "saltpans": 6, "mills": 1},
	"ceuta": {"houses": 15, "lanes": 2, "spread": 52.0, "kinds": ["House_A", "House_Flat_A", "House_Flat_B", "House_B"],
		"church": true, "walls": "across", "towers": 3, "top": "Castle_Keep", "warehouses": 1},
	"asilah": {"houses": 11, "lanes": 2, "spread": 40.0, "kinds": ["House_Flat_A", "House_Flat_B", "Cottage_A"],
		"walls": "square", "towers": 4, "church": true, "keep": true},
	"funchal": {"houses": 24, "lanes": 3, "uphill": true, "spread": 78.0, "kinds": ["House_A", "House_C", "House_B", "Cottage_A", "Cottage_B"],
		"church": true, "terraces": 14, "harbour_fort": true, "palms": 7, "drop": 3.4},
	"nazare": {"houses": 9, "lanes": 0, "strip": true, "spread": 48.0, "kinds": ["Cottage_A", "Cottage_B", "Cottage_A", "House_B"],
		"headland_chapel": true, "boats": 7, "mills": 1},
	"sines": {"houses": 10, "lanes": 2, "spread": 40.0, "kinds": ["Cottage_A", "Cottage_B", "House_B"],
		"top": "Castle_Keep", "boats": 3, "chapel": true},
}


## Ground at a site: its lowest corner height, or -INF if it is too steep or not dry land.
func _site(pos: Vector2, r: float, max_drop := 2.4, hmin := 1.1, hmax := 90.0) -> float:
	var mn := INF
	var mx := -INF
	for o: Vector2 in [Vector2.ZERO, Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
		var h := World.height_at(pos.x + o.x, pos.y + o.y)
		mn = minf(mn, h)
		mx = maxf(mx, h)
	if mn < hmin or mx > hmax or mx - mn > max_drop:
		return -INF
	return mn


func _xf(pos: Vector2, y: float, rot: float, sc := 1.0) -> Transform3D:
	return Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3(sc, sc, sc)), Vector3(pos.x, y, pos.y))


func _portuguese_town(p: Dictionary, shore: Vector2, out: Vector2, side: Vector2, face: float, rng: RandomNumberGenerator,
		place: Callable, style: Dictionary, pier_end: Vector2) -> void:
	var L: Dictionary = PT_LAYOUTS.get(p.id, {"houses": 14, "lanes": 2, "spread": 50.0, "kinds": ["Cottage_A", "House_B", "House_A"], "church": true})
	var spread: float = L.spread
	var inland := -out
	var origin := shore - out * 14.0
	var groups := {}        # prop name -> [transforms]
	var tints := {}
	var add := func(name: String, xf: Transform3D, tint := Color(1, 1, 1)) -> void:
		if not groups.has(name):
			groups[name] = []
			tints[name] = []
		groups[name].append(xf)
		tints[name].append(tint.srgb_to_linear())
	# lanes that wander inland, picking their way along (or up) the ground
	var lanes: Array = []
	if L.get("strip", false):
		var pts: Array = []
		var t := -spread
		while t <= spread:
			var q := shore + side * t - out * 11.0
			for k in 6:
				if World.height_at(q.x, q.y) >= 1.3: break
				q -= out * 3.0
			pts.append(q)
			t += 7.0
		lanes.append(pts)
	for k in int(L.lanes):
		var start := shore - out * rng.randf_range(9.0, 16.0) + side * rng.randf_range(-spread * 0.45, spread * 0.45)
		var dir := inland.rotated(rng.randf_range(-0.7, 0.7))
		var pts: Array = [start]
		for step in 16:
			var prev: Vector2 = pts[-1]
			var hp := World.height_at(prev.x, prev.y)
			var best := Vector2.INF
			var best_score := -INF
			for turn: float in [-0.5, 0.0, 0.5]:
				var d2 := dir.rotated(turn + rng.randf_range(-0.12, 0.12))
				var q := prev + d2 * 9.0
				var h := World.height_at(q.x, q.y)
				if h < 1.0 or h > 85.0 or q.distance_to(origin) > spread * 1.25:
					continue
				var score := (h - hp) if L.get("uphill", false) else -absf(h - hp) * 2.0
				score += rng.randf() * 1.5 - absf(turn) * 0.8
				if score > best_score:
					best_score = score
					best = q
			if best == Vector2.INF:
				break
			dir = (best - prev).normalized()
			pts.append(best)
		lanes.append(pts)
	# provisional centre of the town: the middle of its lanes (landmarks are sited first, houses fill in after)
	var centre := origin
	var lane_n := 0
	var lane_sum := Vector2.ZERO
	for pts in lanes:
		for q in pts:
			lane_sum += q
			lane_n += 1
	if lane_n > 0:
		centre = lane_sum / lane_n
	var town_r := spread * 0.6
	var drop: float = L.get("drop", 2.4)
	# landmarks
	var site_near := func(c0: Vector2, r_search: float, r_site: float, highest: bool) -> Vector2:
		var best := Vector2.INF
		var best_h := -INF
		for k in 70:
			var c := c0 + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * r_search
			if (c - shore).dot(inland) < 12.0: continue
			var y := _site(c, r_site, maxf(3.2, drop * 1.8))
			if y == -INF: continue
			var sc := y if highest else -c.distance_to(c0)
			if sc > best_h:
				best_h = sc
				best = c
		return best
	if L.has("top"):
		var c := site_near.call(centre - out * spread * 0.3, spread * 0.9, 7.0, true) as Vector2
		if c != Vector2.INF and place.call(c, 10.0):
			add.call(L.top, _xf(c, World.height_at(c.x, c.y) - 0.6, face + rng.randf_range(-0.3, 0.3)))
	if L.get("church", false):
		var c := site_near.call(centre, spread * 0.5, 9.0, false) as Vector2
		if c != Vector2.INF and place.call(c, 14.0):
			add.call("Church", _xf(c, World.height_at(c.x, c.y) - 0.5, face + rng.randf_range(-0.4, 0.4)))
	if L.get("chapel", false):
		var c := site_near.call(centre - out * 20.0, spread * 0.7, 4.0, false) as Vector2
		if c != Vector2.INF and place.call(c, 7.0):
			add.call("Chapel", _xf(c, World.height_at(c.x, c.y) - 0.3, face + rng.randf_range(-0.6, 0.6)))
	if L.get("headland_chapel", false):
		# the highest ground close to the sea on either side: Nazaré's chapel on its cliff
		var best := Vector2.INF
		var best_h := -INF
		for k in 120:
			var c := shore + side * rng.randf_range(-spread * 3.0, spread * 3.0) - out * rng.randf_range(5.0, 45.0)
			var y := _site(c, 4.0, 3.0, 3.0)
			if y > best_h:
				best_h = y
				best = c
		if best != Vector2.INF and place.call(best, 7.0):
			add.call("Chapel", _xf(best, best_h - 0.3, face + PI))
	if L.get("keep", false):
		var c := site_near.call(centre, town_r, 6.0, false) as Vector2
		if c != Vector2.INF and place.call(c, 8.0):
			add.call("Castle_Keep", _xf(c, World.height_at(c.x, c.y) - 0.6, face))
	# houses along the lanes, fronts turned to the lane, set into the slope
	var kinds: Array = L.kinds
	var target: int = L.houses
	var placed: Array = []
	var guard := 0
	while placed.size() < target and guard < 14:
		guard += 1
		for pts in lanes:
			for i in pts.size():
				if placed.size() >= target: break
				var q: Vector2 = pts[i]
				var d: Vector2 = ((pts[mini(i + 1, pts.size() - 1)] as Vector2) - (pts[maxi(i - 1, 0)] as Vector2)).normalized()
				if d == Vector2.ZERO: d = inland
				var perp := Vector2(-d.y, d.x)
				for sgn: float in [1.0, -1.0]:
					if rng.randf() < 0.35 or (perp * sgn).dot(out) > 0.5: continue     # never on the seaward side of a beach lane
					var c := q + perp * sgn * rng.randf_range(5.5, 8.0) + d * rng.randf_range(-2.5, 2.5)
					var y := _site(c, 4.2, drop)
					if y == -INF or not place.call(c, 5.5): continue
					var to_lane := q - c
					var name: String = kinds[rng.randi() % kinds.size()]
					add.call(name, _xf(c, y - 0.25, atan2(to_lane.x, to_lane.y) + rng.randf_range(-0.08, 0.08), rng.randf_range(0.92, 1.06)), style.tints[rng.randi() % style.tints.size()])
					placed.append(c)
	# fill in: where the lanes ran out of good ground, houses gather in small clusters around the ones placed
	var tries := 0
	while placed.size() < target and tries < 600:
		tries += 1
		var c: Vector2
		if L.get("strip", false):
			c = shore - out * rng.randf_range(8.0, 34.0) + side * rng.randf_range(-spread, spread)
		elif not placed.is_empty() and rng.randf() < 0.7:
			c = (placed[rng.randi() % placed.size()] as Vector2) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(10.0, 15.0)
		else:
			c = centre + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * spread * 0.7
		if (c - shore).dot(inland) < 7.0 or c.distance_to(centre) > spread * 1.1: continue
		var y := _site(c, 4.2, drop)
		if y == -INF or not place.call(c, 5.5): continue
		var look := (centre - c) if not L.get("strip", false) else out
		var rot := atan2(look.x, look.y) + (PI if rng.randf() < 0.2 else 0.0) + rng.randf_range(-0.25, 0.25)
		var name: String = kinds[rng.randi() % kinds.size()]
		add.call(name, _xf(c, y - 0.25, rot, rng.randf_range(0.92, 1.06)), style.tints[rng.randi() % style.tints.size()])
		placed.append(c)
	if not placed.is_empty():
		centre = Vector2.ZERO
		for c in placed: centre += c
		centre /= placed.size()
	town_r = 12.0
	for c in placed: town_r = maxf(town_r, (c as Vector2).distance_to(centre) + 9.0)
	town_r = minf(town_r, spread * 0.95)
	# walls: a ring, a square enclosure, an arc on the landward side, or a line across the isthmus
	var walls: String = L.get("walls", "")
	var tower_name := "Tower_Square" if walls == "square" else "Tower"
	var wall_pts: Array = []        # [pos, tangent]
	if walls == "ring" or walls == "arc":
		var R := town_r + 6.0
		var n := int(TAU * R / 12.0)
		for k in n:
			var a := float(k) / n * TAU
			var dvec := Vector2(cos(a), sin(a))
			if walls == "arc" and dvec.dot(inland) < 0.1: continue
			wall_pts.append([centre + dvec * R, Vector2(-dvec.y, dvec.x)])
	elif walls == "square":
		var R := town_r + 4.0
		for e in 4:
			var nrm: Vector2 = [inland, -inland, side, -side][e]
			var tan := Vector2(-nrm.y, nrm.x)
			var k := -R + 6.0
			while k <= R - 6.0:
				wall_pts.append([centre + nrm * R + tan * k, tan])
				k += 12.0
	elif walls == "across":
		var base := centre - out * (town_r + 6.0)
		var k := -town_r - 18.0
		while k <= town_r + 18.0:
			wall_pts.append([base + side * k, side])
			k += 12.0
	var seg_i := 0
	var tower_every := maxi(2, int(wall_pts.size() / maxf(1.0, float(L.get("towers", 3)))))
	for wp in wall_pts:
		var c: Vector2 = wp[0]
		var tan: Vector2 = wp[1]
		seg_i += 1
		var h := World.height_at(c.x, c.y)
		if h < 1.0 or _dist_to_segment(c, shore - out * 6.0, pier_end) < 14.0:
			continue
		if not place.call(c, 3.0):
			continue
		if seg_i % tower_every == 0:
			add.call(tower_name, _xf(c, h - 0.6, 0.0))
		else:
			add.call("Wall", _xf(c, h - 1.2, atan2(-tan.y, tan.x)))
	# harbour fort, warehouses, windmills
	if L.get("harbour_fort", false):
		for sgn: float in [1.0, -1.0]:
			var c := shore + side * sgn * (spread * 0.8) - out * 4.0
			if World.height_at(c.x, c.y) > 1.0 and place.call(c, 7.0):
				add.call("Tower_Square" if p.id == "funchal" else "Tower", _xf(c, World.height_at(c.x, c.y) - 0.5, face))
				break
	for k in int(L.get("warehouses", 0)):
		var c := shore - out * 15.0 + side * (k * 2 - 1) * rng.randf_range(18.0, 26.0)
		var y := _site(c, 8.0, 2.5, 1.0, 20.0)
		if y != -INF and place.call(c, 10.0):
			add.call("Warehouse", _xf(c, y - 0.3, face))
	# windmills on the highest open ground behind the town (low rises will do on flat coasts)
	var mill_sites: Array = []
	for t in 160:
		var c := centre - out * rng.randf_range(spread * 0.5, spread * 2.0) + side * rng.randf_range(-spread * 1.3, spread * 1.3)
		var h := World.height_at(c.x, c.y)
		if h > 3.0 and _flat_ok(c, 5.0, 2.5, 140.0):
			mill_sites.append([h + rng.randf() * 2.0, c])
	mill_sites.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var mills := 0
	for ms in mill_sites:
		if mills >= int(L.get("mills", 0)): break
		var c: Vector2 = ms[1]
		if not place.call(c, 14.0): continue
		var xf := _xf(c, World.height_at(c.x, c.y) - 0.4, face + rng.randf_range(-0.6, 0.6))
		add_child(Props.multimesh("Windmill", [xf]))
		var sails := MeshInstance3D.new()
		sails.mesh = Props.mesh("Windmill_Sails")
		sails.transform = xf * Props.local_transform("Windmill_Sails")
		add_child(sails)
		_sails.append(sails)
		mills += 1
	# local trades: salt pans on the flats, boats hauled up the beach, terraced fields on the slopes, palms
	var pans := 0
	for t in 80:
		if pans >= int(L.get("saltpans", 0)): break
		var sgn := -1.0 if t % 2 else 1.0
		var c := shore + side * sgn * rng.randf_range(spread + 15.0, spread + 110.0) - out * rng.randf_range(4.0, 40.0)
		var y := _site(c, 8.0, 1.2, 0.5, 4.0)
		if y != -INF and place.call(c, 9.5):
			add.call("SaltPan", _xf(c, y + 0.05, face + rng.randf_range(-0.05, 0.05)))
			pans += 1
	var boats := 0
	for t in 120:
		if boats >= int(L.get("boats", 0)): break
		var c := shore + side * rng.randf_range(-spread * 1.3, spread * 1.3) - out * rng.randf_range(1.0, 9.0)
		var h := World.height_at(c.x, c.y)
		if h < 0.35 or h > 2.2 or _dist_to_segment(c, shore - out * 6.0, pier_end) < 8.0: continue
		if place.call(c, 3.0):
			add.call("Boat_Beach", _xf(c, h - 0.15, face + rng.randf_range(-0.25, 0.25)), Color(1, 1, 1))
			boats += 1
	# terraced fields stepping up the slopes around the town, each turned to face downhill
	var fields := 0
	if int(L.get("terraces", 0)) > 0:
		# every suitable spot on a 6 m grid round the town, then a random pick of them
		var spots: Array = []
		var gx := -150.0
		while gx <= 150.0:
			var gz := -150.0
			while gz <= 150.0:
				var c := centre + Vector2(gx, gz) + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
				gz += 6.0
				if (c - shore).dot(inland) < 10.0: continue
				var h := World.height_at(c.x, c.y)
				if h < 3.0 or h > 95.0: continue
				var g := Vector2(World.height_at(c.x + 2, c.y) - World.height_at(c.x - 2, c.y), World.height_at(c.x, c.y + 2) - World.height_at(c.x, c.y - 2)) / 4.0
				if g.length() < 0.08 or g.length() > 1.6: continue
				if _site(c, 6.0, 13.0, 2.0, 98.0) == -INF: continue
				spots.append([c, h, g])
			gx += 6.0
		for i in range(spots.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var tmp = spots[i]
			spots[i] = spots[j]
			spots[j] = tmp
		for sp in spots:
			if fields >= int(L.terraces): break
			var c: Vector2 = sp[0]
			if place.call(c, 7.5):
				var down := -(sp[2] as Vector2).normalized()
				add.call("Terrace", _xf(c, float(sp[1]) - 1.0, atan2(down.x, down.y)))
				fields += 1
	var palms := 0
	for t in 60:
		if palms >= int(L.get("palms", 0)): break
		var c := shore - out * rng.randf_range(6.0, 30.0) + side * rng.randf_range(-spread, spread)
		if World.height_at(c.x, c.y) > 1.0 and place.call(c, 2.5):
			add.call("Tree_Palm", _xf(c, World.height_at(c.x, c.y) - 0.2, rng.randf() * TAU, rng.randf_range(0.8, 1.15)))
			palms += 1
	if OS.get_cmdline_user_args().has("--townlog"):
		var counts := {}
		for name in groups: counts[name] = (groups[name] as Array).size()
		print("TOWN %s mills=%d %s" % [p.id, mills, counts])
	for name in groups:
		var house_like := String(name).begins_with("House") or String(name).begins_with("Cottage")
		add_child(Props.multimesh(name, groups[name], tints[name] if house_like else []))


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)
