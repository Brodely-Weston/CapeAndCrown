extends SceneTree
## Stage 2.33: the small things kept for every culture's houses and streets.
##   every thing listed is in its file, at the size, and with the count of triangles, the list gives; it is one draw call, or a few where it also burns, shines or has leaves;
##   what stands against a wall has its back at the wall; what one sits or lies on is there; what one can walk into stands in the way;
##   every culture has what its street plans ask for, and enough to furnish its rooms;
##   and a build of the game has those of the towns that can be walked (Stage 2.34), and no others.
## godot --headless -s tests/town_things_test.gd

const LISTS := "res://data/town_things/"
const FILES := "res://assets/towns/things/"
const PLANS := "res://data/town_plans/"
const KINDS := ["free", "wall", "hang", "rug", "lamp"]
const ROOM := ["sit", "bed", "store", "hearth", "cook", "water", "food", "light", "wall", "drink", "honour", "arms", "music"]

var bad := 0


func fail(s: String) -> void:
	bad += 1
	if bad <= 40: print("FAIL ", s)


func read(f: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(f))
	return d if d is Dictionary else {}


func _init() -> void:
	await process_frame
	var asked := {}                            # culture -> what its streets ask for
	for f in DirAccess.get_files_at(PLANS):
		if not f.ends_with(".json"): continue
		for plan in _plans(read(PLANS + f)):
			var a: Dictionary = asked.get_or_add(plan.culture, {})
			for p in plan.pieces: a[p if p is String else (p[0] if p is Array else p.get("kind", ""))] = true
	var meshes := {}                           # file -> node -> mesh
	var cultures := 0
	var seen := {}
	var most := 0
	for f in DirAccess.get_files_at(LISTS):
		if not f.ends_with(".json"): continue
		var j := read(LISTS + f)
		cultures += 1
		var has := {}
		for id in j.things:
			var t: Dictionary = j.things[id]
			var at: String = "%s: %s" % [j.culture, id]
			for u in t["for"]: has[u] = true
			if not meshes.has(t.file):
				var s := load(FILES + t.file + ".glb") as PackedScene
				meshes[t.file] = {}
				if s:
					var n := s.instantiate()
					for m in n.find_children("*", "MeshInstance3D", true, false): meshes[t.file][String(m.name)] = m.mesh
					n.free()
			var m: Mesh = meshes[t.file].get(t.node)
			if m == null:
				fail(at + " is not in " + t.file)
				continue
			if not t.kind in KINDS: fail(at + ": kind " + str(t.kind))
			if t.solid and (t.boxes as Array).is_empty(): fail(at + " is solid without anything in the way")
			if t.kind == "wall" and absf(m.get_aabb().position.z) > 0.05: fail(at + ": its back is not at the wall (%.2f)" % m.get_aabb().position.z)
			if "sit" in t["for"] and t.kind != "rug" and not t.has("seats"): fail(at + ": nowhere to sit")
			if t["for"][0] == "bed" and not t.has("lie") and t.node != "cradle" and not "cradle" in String(t.node): fail(at + ": nowhere to lie")
			var key: String = t.file + "/" + t.node
			if seen.has(key): continue
			seen[key] = true
			var b := m.get_aabb().size
			if absf(b.x - t.w) > 0.03 or absf(b.z - t.d) > 0.03 or (absf(b.y - t.h) > 0.03 and absf(m.get_aabb().end.y - t.h) > 0.03): fail("%s is %.2f by %.2f by %.2f, listed %.2f by %.2f by %.2f" % [key, b.x, b.z, b.y, t.w, t.d, t.h])
			if m.get_surface_count() > 4: fail("%s has %d surfaces" % [key, m.get_surface_count()])
			var n := 0
			for i in m.get_surface_count(): n += (m.surface_get_array_index_len(i) if m.surface_get_array_index_len(i) else m.surface_get_array_len(i)) / 3
			most = maxi(most, n)
			if absi(n - int(t.tris)) > 8: fail("%s has %d triangles, listed %d" % [key, n, t.tris])          # (slivers are dropped)
			for i in m.get_surface_count():
				var mat := m.surface_get_material(i) as BaseMaterial3D
				if mat == null or (mat.resource_name.contains("Things") and (mat.albedo_texture == null or mat.normal_texture == null)): fail(key + ": no picture on surface %d" % i)
		for u in (asked.get(j.culture, {}) as Dictionary).keys() + ROOM: if not has.has(u): fail("%s has nothing for %s" % [j.culture, u])
		if not has.has("altar") and not has.has("worship"): fail(j.culture + " has nothing to worship at")
	for c in asked: if not FileAccess.file_exists(LISTS + c + ".json"): fail("no things for " + c)
	var stale := 0
	for f in meshes: for n in meshes[f]: if not seen.has(f + "/" + n): stale += 1
	if stale: fail("%d models no list names" % stale)
	# a build of the game has the things of those towns that can be walked, and no others (tools/towns/export_filter.py)
	var out := FileAccess.get_file_as_string("res://export_presets.cfg").get_slice("exclude_filter=\"", 1).get_slice("\"", 0).split(", ")
	var layouts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_layouts.json"))
	var used := {}
	for p in layouts: if layouts[p] is Dictionary and layouts[p].has("plan"): used[layouts[p].plan] = true
	for f in DirAccess.get_files_at(LISTS):
		if not f.ends_with(".json"): continue
		var c := f.get_basename()
		if used.has(c) == out.has("data/town_things/" + f) or used.has(c) == out.has("data/town_plans/" + f): fail("export_presets.cfg: %s (run tools/towns/export_filter.py)" % c)
		if used.has(c): for g in read_files(LISTS + f): if out.has("assets/towns/things/%s.glb" % g): fail("export_presets.cfg leaves out " + g)
	print("%d cultures, %d things, at most %d triangles" % [cultures, seen.size(), most])
	print("ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(0 if bad == 0 else 1)


## The plans in a file: one, or several by port.
func _plans(d: Dictionary) -> Array:
	if d.has("culture") and d.has("pieces"): return [d]
	var o := []
	for k in d: if d[k] is Dictionary and (d[k] as Dictionary).has("culture"): o.append(d[k])
	return o


func read_files(path: String) -> Array:
	return (JSON.parse_string(FileAccess.get_file_as_string(path)).files as Dictionary).keys()
