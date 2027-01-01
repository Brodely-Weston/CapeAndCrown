extends SceneTree
## Stages 2.31 and 2.32: the street plans kept for the other ports, and the kits of buildings they are made of.
##   every port but those walkable already has a plan; every building in it is in its culture's kit, at the size the plan gave it;
##   every kit loads, and each of its buildings has its floors, roof and door as the walkable town wants them;
##   and none of it is in use yet: no town but Lisbon and Lagos (Stage 2.34) can be walked.
## godot --headless -s tests/town_plans_test.gd [culture...]

const PLANS := "res://data/town_plans/"
const KITS := "res://data/town_kits/"
const TYPES := ["residential", "commercial", "industrial", "fishery", "civic", "worship", "harbour", "defence"]

var bad := 0


func fail(s: String) -> void:
	bad += 1
	if bad <= 40: print("FAIL ", s)


func read(f: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(f))
	return d if d is Dictionary else {}


func _init() -> void:
	await process_frame
	var layout = load("res://scripts/town_layout.gd")
	var ports := {}
	for p in root.get_node("World").ports: ports[p.id] = p
	var plans := {}
	for f in DirAccess.get_files_at(PLANS): if f.ends_with(".json"): plans.merge(read(PLANS + f))
	var kits := {}
	for f in DirAccess.get_files_at(KITS): if f.ends_with(".json"): kits[f.get_basename()] = read(KITS + f)
	var iberia: Dictionary = read("res://data/kits/iberia_models.json").buildings          # Lisbon's own kit serves its sister ports too
	iberia.merge(read("res://data/walkable.json").buildings)
	kits["iberia"] = {"model": "", "types": {}, "buildings": iberia}
	var walk := []
	var opened: Dictionary = read("res://data/town_layouts.json")
	for id in ports:
		if layout.has(id): walk.append(id)
		if layout.has(id) and not (opened[id] as Dictionary).has("plan"): continue          # (drawn by hand)
		if not plans.has(id): fail("no plan for " + id)
	for id in plans: if not ports.has(id): fail("a plan for no port: " + id)
	walk.sort()
	var open_: Array = ["lisbon"]
	for c: String in ["iberia", "italy", "venetia", "aegean", "britain", "scotland", "france", "lowlands", "hanse", "nordic", "rus", "maghreb", "mashriq", "ottoman", "arabia", "gujarat", "malabar", "coromandel", "bengal", "maldives", "swahili", "guinea", "benin", "kongo", "khoikhoi", "burma", "siam", "vietnam", "malay", "java", "eastisles", "ming", "joseon", "japan", "ryukyu", "ainu", "mexico", "maya", "taino", "tierrafirme", "brazil", "manteno", "andes", "chango", "mapuche", "patagonia", "algonquian", "iroquois", "florida", "chumash", "nwcoast", "tonga", "fiji", "polynesia", "hawaii", "rapanui", "maori", "micronesia", "melanesia"]: open_ += (read("res://data/town_plans/%s.json" % c) as Dictionary).keys()          # (Stages 2.49 and 2.52)
	open_.sort()
	walk.sort()
	if walk != open_: fail("walkable: %s" % [walk])                          # (and no other, until it is asked for)
	var scenes: Array = load("res://scripts/game.gd").TOWN_SCENES.keys()
	scenes.sort()
	if scenes != walk: fail("game.gd opens %s" % [scenes])

	var used := {}
	var houses := 0
	for id in plans:
		var p: Dictionary = plans[id]
		if not kits.has(p.kit):
			fail("%s: no kit %s" % [id, p.kit])
			continue
		var has: Dictionary = kits[p.kit].buildings
		var last: int = p.zones.size()
		for b in p.buildings:
			houses += 1
			if not has.has(b[0]): fail("%s: %s is not in the kit %s" % [id, b[0], p.kit])
			if int(b[4]) < 0 or int(b[4]) >= last: fail("%s: %s stands in no district" % [id, b[0]])
			used[b[0]] = true
		if p.squares.is_empty(): fail(id + " has no square")
	print("%d ports, %d plans, %d buildings of %d types stand in them; walkable: %s" % [ports.size(), plans.size(), houses, used.size(), walk])

	var idle := []
	for c in kits: for b in kits[c].buildings: if not used.has(b): idle.append(b)
	print("in no plan: ", ", ".join(idle))

	var only := OS.get_cmdline_user_args()
	var n := 0
	var tris := 0
	for c in kits:
		if not only.is_empty() and not c in only: continue
		var k: Dictionary = kits[c]
		var found := {}
		if c == "iberia": continue
		var scene = load(k.model)
		if scene == null:
			fail("%s: %s does not load" % [c, k.model])
			continue
		var all: Node = scene.instantiate()
		for type in k.types:
			if not type in TYPES: fail("%s: what is %s?" % [c, type])
			var top: Node = all.get_node_or_null(type.capitalize())
			if top == null:
				fail("%s has no %s" % [c, type])
				continue
			for q in top.find_children("*", "MeshInstance3D", true, false):
				var s := String(q.name)
				var i := s.rfind("_")
				var of: Dictionary = found.get_or_add(s.left(i), {"type": type, "box": AABB()})
				if not q.transform.is_equal_approx(Transform3D.IDENTITY): fail("%s is moved or scaled in its file" % s)
				of[s.substr(i + 1)] = true
				of.box = q.get_aabb() if of.box.size == Vector3.ZERO else of.box.merge(q.get_aabb())
				for j in q.mesh.get_surface_count():
					tris += q.mesh.surface_get_array_index_len(j) / 3
					var m = q.mesh.surface_get_material(j)
					if m == null: fail("%s has no material" % s)
		all.free()
		for name in k.buildings:
			var m: Dictionary = k.buildings[name]
			n += 1
			if not found.has(name):
				fail("%s: no model of %s" % [c, name])
				continue
			var f: Dictionary = found[name]
			if not f.has("L0"): fail(name + " has no ground floor")
			if f.type != m.group: fail(name + " is in the wrong file")
			var over: float = maxf(f.box.size.x - m.size[0], f.box.size.z - m.size[1])
			if over > 4.0: fail("%s is %.1f m wider than its plot (%s on %s)" % [name, over, f.box.size, m.size])
			if f.box.position.y < -6.0 or f.box.size.y < 0.3: fail("%s: %s" % [name, f.box])
	print("%d kits, %d buildings, %d triangles" % [kits.size(), n, tris])
	print("ALL OK" if bad == 0 else "PROBLEMS %d" % bad)
	quit(1 if bad else 0)
