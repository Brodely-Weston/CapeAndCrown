extends Node3D
## Builds each port town: stone quay along the shore, a wooden pier out to deep water (with collision),
## warehouses, a street grid of houses (style by region), a church or minaret, fort towers with wall
## stretches, windmills on the hills, cargo on the quays and a glowing ring at the berth.
## Port data gains computed fields: out, pier_end, berth_side (used by World.find_berth).

const STYLE := {
	"Portugal": {"houses": ["House_A", "House_B", "House_C", "House_D"], "tints": [Color(1, 1, 1), Color(1, 0.94, 0.82), Color(0.98, 0.86, 0.78), Color(0.92, 0.95, 1.0), Color(1, 0.97, 0.88)]},
	"Castile": {"houses": ["House_A", "House_B", "House_D", "House_Flat_B", "House_C"], "tints": [Color(1, 1, 1), Color(1, 0.93, 0.80), Color(1, 0.97, 0.9), Color(0.97, 0.88, 0.74)]},
	"Aragon": {"houses": ["House_A", "House_D", "House_Flat_A", "House_C"], "tints": [Color(1, 0.95, 0.85), Color(1, 0.9, 0.76), Color(1, 1, 1)]},
	"Morocco": {"houses": ["House_Flat_A", "House_Flat_B"], "tints": [Color(1, 1, 1), Color(1, 0.92, 0.80), Color(0.96, 0.86, 0.72), Color(0.92, 0.95, 1.0)]},
}

var rings: Array = []
var _sails: Array = []


func build() -> void:
	for p in World.ports:
		_build_port(p)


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

	# shoreline point between town and dock
	var shore := town
	for k in 200:
		var q := town + out * k * 2.0
		if World.height_at(q.x, q.y) < 0.3:
			shore = q
			break

	# pier (6 m segments) out to deep water, with collision
	var seg := 6.0
	var n_seg := clampi(int(ceil(shore.distance_to(dock) * 0.85 / seg)), 4, 12)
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
	for k in range(-6, 7):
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

	# warehouses behind the quay
	var wh_xf := []
	for s: float in [-1.0, 1.0]:
		var c := shore - out * 16.0 + side * s * 20.0
		if _flat_ok(c, 9.0, 1.0, 20.0) and place.call(c, 10.0):
			wh_xf.append(Transform3D(Basis().rotated(Vector3.UP, face), Vector3(c.x, World.height_at(c.x, c.y) - 0.3, c.y)))
	if not wh_xf.is_empty():
		add_child(Props.multimesh("Warehouse", wh_xf, [], true))

	# church (or minaret) a little inland
	var landmark := "Minaret" if p.nation == "Morocco" else "Church"
	for t in 12:
		var c := shore - out * (55.0 + t * 8.0) + side * rng.randf_range(-20, 20)
		if _flat_ok(c, 12.0) and place.call(c, 18.0):
			add_child(Props.multimesh(landmark, [Transform3D(Basis().rotated(Vector3.UP, face), Vector3(c.x, World.height_at(c.x, c.y) - 0.4, c.y))]))
			break

	# fort towers flanking the harbour, with wall stretches running inland
	var tower_xf := []
	var wall_xf := []
	for s: float in [-1.0, 1.0]:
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
	var radius := 190.0 if big else 120.0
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
		if mills >= (3 if big else 2):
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


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)
