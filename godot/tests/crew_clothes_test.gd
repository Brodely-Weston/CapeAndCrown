extends SceneTree
## Stage 2.22: seamen, gunners, soldiers, pilots ... of every people have clothes, and a crew wears them.
##   godot --headless --path godot -s tests/crew_clothes_test.gd
var bad := 0
func ok(c: bool, what: String) -> void:
	print(("  ok   " if c else "  FAIL ") + what)
	if not c: bad += 1


func _initialize() -> void: _run()


func _run() -> void:
	await process_frame
	var CL = load("res://scripts/clothing.gd"); var P = load("res://scripts/people.gd")
	var D: Dictionary = CL.data()
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var missing := {}; var bare: Array = []; var twice: Array = []; var ways := 0; var least := 99; var dressed := {}
	for r in D.regions:
		var R: Dictionary = D.regions[r]
		var all := {"sailor": R.sailor}; all.merge(R.crew)
		var n := 0
		for k in all:
			for o: Array in all[k]:
				n += 1
				var sl := {}; var below := false
				for g: String in o:
					var id := g.get_slice(" ", 0)
					if not P.has("man", id): missing[id] = r; continue
					var e: Dictionary = P.entry("man", id)
					dressed[id] = true
					if sl.has(e.slot) and not "?" in g and not e.slot == "head": twice.append([r, k, g])
					sl[e.slot] = id
					below = below or e.slot == "legs" or id == "hakama" or "robe" in id or "tunic" in id
				if not below: bare.append([r, k, o])
		ways += n; least = mini(least, n)
	ok(missing.is_empty(), "every garment is made %s" % [missing])
	ok(bare.is_empty(), "nobody goes without anything on his legs %s" % [bare])
	ok(twice.is_empty(), "nor in two of a kind %s" % [twice])
	ok(least >= 3 and D.regions.size() == 33, "%d outfits for 33 peoples, %d or more each, of %d garments" % [ways, least, dressed.size()])
	for id in ["slops", "calf_trousers", "sea_smock", "leather_apron", "sleeveless_jacket", "brigandine", "breastplate", "quilted_coat", "rain_cape", "whistle", "powder_horn", "hood", "thrum_cap", "head_wrap", "kettle_hat", "spired_helm", "breechcloth"]:
		if not dressed.has(id): ok(false, "nobody wears a %s" % id)
	# no guns, no gunners
	for r in ["polynesia", "aotearoa", "melanesia", "mexico", "andes", "antilles", "woodlands", "northwest", "cape", "kongo", "japan"]:
		if D.regions[r].crew.has("gunner"): ok(false, "gunners in %s in 1502" % r)
	var a: Dictionary = CL.look("japan", "man", "gunner", rng)
	ok(a.trade == "gunner" and not a.wear.is_empty(), "who has no dress for it wears a sailor's")
	ok(CL.look("iberia", "woman", "boatswain", rng).trade == "", "and a woman her own")
	# aboard
	var seen := {}
	for r in ["iberia", "china", "japan"]:
		var model: Node3D = load("res://assets/models/ships/galleon.glb").instantiate()
		root.add_child(model)
		var h = load("res://scripts/npc_ships.gd").Hull.new()
		h.type_id = "galleon"; h.beam = 9.0
		var crew: Node3D = load("res://scripts/crew.gd").new()
		model.add_child(crew)
		crew.setup(h, {"rowers": false, "seed": 4, "region": r, "captain": "shipmaster"})
		var t := {}
		for m in crew.sailors: t[m.look.trade] = int(t.get(m.look.trade, 0)) + 1
		seen[r] = t
		model.free()
	ok(seen.iberia.size() >= 4 and seen.iberia.get("sailor", 0) >= 3, "aboard a galleon: %s" % [seen])
	print("CREW CLOTHES: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(0 if bad == 0 else 1)
