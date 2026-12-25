extends SceneTree
## Stage 1.83: people and their clothes. Everyone in every region is fully and decently dressed in things that exist, of a height
## and build that were to be met with; no two in a crowd are alike; the captain changes only where he may, loses nothing by it,
## never goes without shirt and hose, and a save brings all of it back.
##   godot --headless -s tests/people_test.gd
var bad := 0

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var G = root.get_node("Game")
	var CL = load("res://scripts/clothing.gd"); var CR = load("res://scripts/character_rig.gd"); var P = load("res://scripts/people.gd")
	var D: Dictionary = CL.data()
	var slots: Array = D.slots.map(func(s): return s.id)
	# every garment named in the data is there, for those who are to wear it, with a colour for each part
	var lost: Array = []
	var used := {}
	var lists := {}
	for r in D.regions:
		for k in D.regions[r]:
			if k == "crew":
				for j in D.regions[r].crew: lists["%s/%s" % [r, j]] = D.regions[r].crew[j]
			elif k != "people": lists["%s/%s" % [r, k]] = D.regions[r][k]
	for k in D.special: lists["special/" + k] = D.special[k]
	for where: String in lists:
		var who := where.get_slice("/", 1)
		var kind := "child" if who in ["boy", "girl"] else ("woman" if "woman" in who else "man")
		for o: Array in lists[where]:
			for line: String in o:
				var id := line.get_slice(" ", 0)
				used[id] = true
				if not P.has(kind, id): lost.append("%s: %s for a %s" % [where, id, kind])
				for t: String in line.split(" ").slice(1):
					if not t.begins_with("?") and t != "-" and not D.palettes.has(t.get_slice("#", 0)): lost.append("%s: colour %s" % [where, t])
	ok(lost.is_empty(), "%d outfits of %d garments, all of them to be had %s" % [lists.values().reduce(func(a, o): return a + o.size(), 0), used.size(), lost.slice(0, 6)])
	var SR = load("res://scripts/regions.gd")
	# thousands of people
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bare: Array = []
	var lo := {"man": 9.0, "woman": 9.0, "child": 9.0}
	var hi := {"man": 0.0, "woman": 0.0, "child": 0.0}
	var sum := {"man": 0.0, "woman": 0.0, "child": 0.0}
	var num := {"man": 0, "woman": 0, "child": 0}
	var stout := 0
	var seen := {}
	for r in D.regions:
		for who in ["man", "woman", "boy", "girl"]:
			for role in ["", "sailor", "rich"] if who in ["man", "woman"] else [""]:
				for i in 25:
					var L: Dictionary = CL.look(r, who, role, rng)
					lo[L.kind] = minf(lo[L.kind], L.tall); hi[L.kind] = maxf(hi[L.kind], L.tall); sum[L.kind] += L.tall; num[L.kind] += 1
					if L.fat > 0.6: stout += 1
					seen[str(L)] = true
					var low := false
					var chest := false
					for s in L.wear:
						if not s in slots: bare.append("slot " + s)
						var e: Dictionary = P.entry(L.kind, L.wear[s].id)
						var c: Array = e.covers
						if s == "legs" or (s in ["body", "over"] and c[1] < 0.5): low = true
						if s in ["shirt", "body", "over"] and c[2] > 0.70 and c[1] < 0.76: chest = true
					if not low or (L.kind == "woman" and not chest): bare.append("%s %s %s: %s" % [r, who, role, L.wear.values().map(func(g): return g.id)])
	var n: int = num.man + num.woman + num.child
	ok(bare.is_empty(), "%d people, none of them short of clothes %s" % [n, bare.slice(0, 5)])
	ok(seen.size() == n, "no two the same")
	ok(lo.man > 1.42 and hi.man < 1.90 and lo.woman > 1.33 and hi.woman < 1.78 and lo.child > 1.1 and hi.child < 1.42, "men %.2f-%.2f m (mean %.2f), women %.2f-%.2f m (%.2f), children %.2f-%.2f m" % [lo.man, hi.man, sum.man / num.man, lo.woman, hi.woman, sum.woman / num.woman, lo.child, hi.child])
	ok(stout > 0 and stout < n * 0.08, "%.1f%% of them stout" % (100.0 * stout / n))
	# on the figure
	var m: Dictionary = CR.spawn(CL.look("iberia", "man", "", rng, {"wear": {}}))
	root.add_child(m.node)
	var before: int = m.meshes.size()
	CR.wear(m, "body", CL.garment("doublet", ["804020", "202020", "202020", "c0a040"]))
	ok(m.meshes.has("body") and m.meshes.size() == before + 1 and m.pal[16].is_equal_approx(Color("804020")), "a doublet goes on, in its colours")
	CR.wear(m, "head", CL.garment("barrete", ["202020", "303030"]))
	ok(m.meshes.has("head") and m.meshes.has("hair"), "a cap over his hair")
	CR.wear(m, "body", {})
	ok(not m.meshes.has("body") and m.mat.get_shader_parameter("cover")[4].x == 0.0, "and comes off again")
	var far: MeshInstance3D = CR.far_mesh(m)
	ok(far.mesh.get_surface_count() == 1 and far.mesh.surface_get_array_index_len(0) < 7500, "seen from afar he is one mesh of %d faces" % (far.mesh.surface_get_array_index_len(0) / 3))
	far.free()
	m.node.free()
	# the captain
	G.new_game()
	var count := func() -> int: return G.clothes.size() + G.wardrobe.size()
	var all: int = count.call()
	ok(G.clothes.shirt.id == "shirt" and not G.clothes.has("head") and all == 14, "he begins in %s, with %d things in his chest" % [", ".join(G.clothes.values().map(func(g): return CL.label(g.id).to_lower())), G.wardrobe.size()])
	var panel: CanvasLayer = load("res://scripts/wardrobe_panel.gd").new()
	root.add_child(panel)
	var where := [""]
	panel.place = func() -> String: return where[0]
	var told := [0]
	panel.changed.connect(func(): told[0] += 1)
	panel.open()
	var press := func(text: String) -> bool:
		for b in panel._chest.find_children("*", "Button", true, false):
			if b.text.begins_with(text) and not b.disabled:
				b.pressed.emit()
				return true
		return false
	panel._choose("over")
	ok(not press.call("Put on") and not press.call("Take off") and panel._note.visible, "at sea he may look but not change: " + panel._note.text)
	where[0] = "outfitter"
	panel.refresh()
	ok(press.call("Put on") and G.clothes.over.id == "cloak" and count.call() == all and told[0] == 1, "at the outfitter's his jerkin gives way to the cloak, and goes into the chest")
	ok(panel._figure.meshes.has("over") and panel._figure.look.wear.over.id == "cloak", "and he is seen in it")
	ok(press.call("Take off") and not G.clothes.has("over") and count.call() == all, "off with the cloak")
	panel._choose("legs")
	ok(not press.call("Take off") and press.call("Put on") and G.clothes.legs.id == "hose" and count.call() == all, "breeches for hose, but never without")
	panel.close()
	var pack: Dictionary = JSON.parse_string(JSON.stringify(CL.save_state()))
	var was := JSON.stringify(CL.save_state())
	G.clothes = {}; G.wardrobe = []
	CL.load_state(pack)
	ok(JSON.stringify(CL.save_state()) == was and G.clothes.legs.col[0] is Color, "a save brings it all back")
	panel.queue_free()
	await process_frame
	print("ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(0 if bad == 0 else 1)
