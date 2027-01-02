extends SceneTree
## Stage 2.87: how the crew get about the deck in quiet weather, on every ship, with the guns she would carry and with the longest she can: each man's body (waist, chest and shoulders)
## is tried against her real timbers and guns ten times a second. Does he walk through a gun, a rail, a bulkhead? Does he take the ladder by its steps? Is he ever stuck?
##   godot --headless --path godot -s tests/deck_ways_test.gd [-- [secs=120] [why] ship ...]
class Hull:
	var type_id := ""
	var tiller: Node3D
	var whipstaff: Node3D
	var wheel: Node3D
	var beam := 5.0
	var rowing := false
	var stamina := 1.0
	var sail := 1

func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var W = root.get_node("World")
	var CrewS = load("res://scripts/crew.gd"); var SG = load("res://scripts/ship_guns.gd"); var G = load("res://scripts/guns.gd"); var S = load("res://scripts/ship.gd"); var SF = load("res://scripts/ship_fittings.gd"); var U = load("res://scripts/unstuck.gd"); var DS = load("res://scripts/deck_space.gd")
	var ids: Array = Array(OS.get_cmdline_user_args())
	var secs := 120.0
	var why := ids.has("why")
	ids.erase("why")
	for a: String in ids.duplicate():
		if a.begins_with("secs="): secs = float(a.substr(5)); ids.erase(a)
	if ids.is_empty(): ids = W.ships.keys()
	seed(287)
	var all := {"gun": 0.0, "wood": 0.0, "caught": 0, "jumped": 0, "walked": 0.0, "up": 0}
	var loose := ""
	print("%-18s %-5s %6s | %7s %7s %6s %6s | %s" % ["ship", "guns", "men", "in gun", "in wood", "caught", "put by", "ladders used"])
	for id: String in ids:
		var st: Dictionary = W.ships[id]
		if int(st.crew_max) <= 1: continue
		for long: bool in [false, true]:
			var model: Node3D = load(S.model_path(id)).instantiate()
			root.add_child(model)
			if long and not SG.has_mounts(model):
				model.free()
				continue
			var fit: Dictionary = G.fit_out({"type": id, "uid": 1, "guns_new": true})
			if long:
				var kinds: Array = G.data().guns.keys().filter(func(k): return not G.gun(k).has("later"))
				kinds.sort_custom(func(a, b): return float(SG._gun(a).get("back", 0)) > float(SG._gun(b).get("back", 0)))
				for i in (fit.cannon as Array).size():
					if fit.cannon[i] == "": continue
					for k in kinds:
						if G.unfit(id, k) == "": fit.cannon[i] = _as(fit.cannon[i], k); break
			var h := Hull.new()
			h.type_id = id
			h.tiller = model.find_child("Tiller", true, false); h.whipstaff = model.find_child("Whipstaff", true, false); h.wheel = model.find_child("Wheel", true, false)
			h.beam = float(st.beam)
			var guns = SG.arm(model, fit) if not long else null
			var crew: Node3D = CrewS.new()
			model.add_child(crew)
			crew.setup(h, {"rowers": true, "region": "iberia", "seed": 5})
			crew.set_manning(1.0)
			if long:                                               # (as in the player's own ship: the guns are changed while the men are aboard)
				guns = SG.arm(model, fit)
				if crew.has_method("lay_out"): crew.lay_out()
				else: crew.space = DS.of(id, guns)
			crew.set_process(false)
			var body := StaticBody3D.new(); body.collision_layer = 1; root.add_child(body)
			var gunb := StaticBody3D.new(); gunb.collision_layer = 2; root.add_child(gunb)
			for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				if crew.is_ancestor_of(mi) or mi.mesh == null: continue
				var nm := String(mi.name)
				var is_gun: bool = guns != null and guns.is_ancestor_of(mi)
				if not is_gun and not (nm.begins_with("Hull") or nm.begins_with("Props")): continue
				if not mi.is_visible_in_tree(): continue
				var sh := ConcavePolygonShape3D.new(); sh.backface_collision = true; sh.set_faces(mi.global_transform * mi.mesh.get_faces())
				var cs := CollisionShape3D.new(); cs.shape = sh; (gunb if is_gun else body).add_child(cs)
			if guns != null:
				for e: Dictionary in guns._guns:
					if e.below or e.mesh == null: continue
					var sh := (e.mesh as Mesh).create_trimesh_shape(); sh.backface_collision = true
					var cs := CollisionShape3D.new(); cs.shape = sh; cs.transform = e.rest; gunb.add_child(cs)
			await physics_frame
			await physics_frame
			var sp := root.get_world_3d().direct_space_state
			var cap := CapsuleShape3D.new(); cap.radius = 0.15; cap.height = 0.95
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap
			U.caught = 0; U.jumped = 0
			var in_gun := 0; var in_wood := 0; var up := 0; var n := 0
			var at := {}
			var was := {}
			for k in int(secs * 20.0):
				for m: Dictionary in crew.sailors: m.work_t = minf(float(m.get("work_t", 1.0)), 3.0)
				crew._process(0.05)
				if k % 2 == 1: continue
				for m: Dictionary in crew.sailors:
					if not m.get("aboard", true) or not m.has("bp") or not (m.node as Node3D).visible: continue
					var p: Vector3 = m.node.position
					n += 1
					if was.has(m.node) and absf(p.y - float(was[m.node])) > 0.9: up += 1
					if not was.has(m.node) or absf(p.y - float(was[m.node])) > 0.9: was[m.node] = p.y
					q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 1.0, 0))
					for L: int in [1, 2]:
						q.collision_mask = L
						if sp.intersect_shape(q, 1).is_empty(): continue
						if L == 1: in_wood += 1
						else: in_gun += 1
						var c := "%s %.1f,%.1f %s" % ["wood" if L == 1 else "gun", snappedf(p.x, 0.4), snappedf(p.z, 0.4), m.get("mode", "")]
						at[c] = int(at.get(c, 0)) + 1
			var men: int = crew.sailors.filter(func(m): return m.get("aboard", true)).size()
			print("%-18s %-5s %6d | %6.2f%% %6.2f%% %6d %6d | %d" % [id, "long" if long else "own", men, 100.0 * in_gun / maxi(1, n), 100.0 * in_wood / maxi(1, n), U.caught, U.jumped, up])
			all.gun += in_gun; all.wood += in_wood; all.caught += U.caught; all.jumped += U.jumped; all.walked += n; all.up += up
			for k: int in crew.space.ladders.size():                          # (every ladder leads from one deck to another)
				var l: Array = crew.space.ladders[k]
				if l.size() >= 7 and not _through(crew.space, l): loose += " %s: ladder at %.1f leads nowhere;" % [id, l[1]]
			if why:
				var ks: Array = at.keys(); ks.sort_custom(func(a, b): return at[a] > at[b])
				for c: String in ks.slice(0, 10): print("       %5d  %s" % [at[c], c])
			body.free(); gunb.free(); model.free()
	print("ALL: in a gun %.3f%%, in timber %.3f%%, caught %d, put by %d, up or down %d" % [100.0 * all.gun / maxf(1, all.walked), 100.0 * all.wood / maxf(1, all.walked), all.caught, all.jumped, all.up])
	var ok: bool = all.gun < 0.003 * all.walked and all.wood < 0.03 * all.walked and all.jumped <= 8 and all.up > 0 and loose == ""
	print("DECK WAYS: %s" % ("ALL OK" if ok else "BAD " + loose))
	quit(0 if ok else 1)


## From somewhere well abaft of a ladder to somewhere well forward of it: does the way go by it, or by another?
func _through(sp, l: Array) -> bool:
	var ends := [0, 0]
	var reach: PackedByteArray = sp.within_reach([Vector2(l[0], (float(l[1]) + float(l[2])) * 0.5)])
	for j in sp.nz:
		for i in sp.nx:
			if reach[j * sp.nx + i] == 1: ends[0 if sp.z0 + j * sp.cell < float(l[1]) - 0.5 else (1 if sp.z0 + j * sp.cell > float(l[2]) + 0.5 else 0)] += 1
	return ends[0] > 20 and ends[1] > 20


func _as(id: String, kind: String) -> String:
	var p := id.split(":")
	p[1] = kind
	return ":".join(p)
