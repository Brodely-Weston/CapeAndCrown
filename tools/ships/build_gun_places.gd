extends SceneTree
## Stage 2.23: where every ship's guns stand and which way they look, from the places in her model -> godot/data/gun_places.json. Combat works out from it how far each set can be
## trained (scripts/guns.gd: set_arc()), aboard ships that are not to be seen as well as those that are. Run it when a ship's gun mounts change:
##   godot --headless --path godot -s ../tools/ships/build_gun_places.gd
## Each place, in the order they are filled: [what, how far forward (0 stern .. 1 stem), how many degrees she looks forward of straight out (bow: to starboard of straight ahead)].
## what: deck (an open port in the bulwark), lid (a port with a lid), low (the same, under a deck), castle (a fighting tower in the bow), centre (between a galley's rambades: on
## a sled, along the keel), flank (beside that one).

func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var W = root.get_node("World")
	var out := {}
	for id: String in W.ships:
		if int(W.ships[id].get("cannons", 0)) <= 0: continue
		var f: String = load("res://scripts/ship.gd").model_path(id)
		if not ResourceLoader.exists(f):
			print("no model: ", id)
			continue
		var model: Node3D = (load(f) as PackedScene).instantiate()
		root.add_child(model)
		var G = load("res://scripts/ship_guns.gd").arm(model, {"cannon": []})
		if G == null:
			print("no mounts: ", id)
			model.free()
			continue
		var L: float = W.ships[id].L if W.ships[id].has("L") else 20.0
		var z0 := INF; var z1 := -INF
		for mi: MeshInstance3D in model.find_children("*Hull*", "MeshInstance3D", true, false):
			var t: Transform3D = G._in_model(mi); var b: AABB = t * mi.get_aabb()
			z0 = minf(z0, b.position.z); z1 = maxf(z1, b.end.z)
		if z0 == INF: z0 = -L * 0.5; z1 = L * 0.5
		var by := {}
		var keel := INF                                                      # (a great gun on the keel; not the swivels over it)
		for m: Dictionary in G._mounts.get("B", []): keel = minf(keel, G._in_model(m.at).origin.y)
		for side: String in G._mounts:
			var list: Array = []
			for m: Dictionary in G._mounts[side]:
				var t: Transform3D = G._in_model(m.at)
				var look := -t.basis.z
				var fwd := Vector2(-look.z, look.x)                     # (x: ahead; y: to starboard)
				var a := 0.0
				if side == "B": a = rad_to_deg(atan2(fwd.y, fwd.x))
				else: a = rad_to_deg(asin(clampf(fwd.normalized().x, -1.0, 1.0)))
				var what := "deck"
				var below: bool = (m.open != null and m.at.find_child("OnDeck*", false, false) == null) or m.at.find_child("Below*", false, false) != null
				if side == "B":
					var tower: bool = int(W.ships[id].get("bow_guns", 0)) > 0
					what = "castle" if tower else ("centre" if absf(t.origin.x) < 0.45 and t.origin.y < keel + 0.3 else "flank")
				elif below: what = "low"
				elif m.open != null: what = "lid"
				list.append([what, snappedf(inverse_lerp(z1, z0, t.origin.z), 0.01), roundi(a)])
			if not list.is_empty(): by[side] = list
		out[id] = by
		model.free()
	var lines: Array = []
	for id: String in out: lines.append("%s: %s" % [JSON.stringify(id), JSON.stringify(out[id]).replace('.0,', ',').replace('.0]', ']')])
	FileAccess.open("res://data/gun_places.json", FileAccess.WRITE).store_string("{\n" + ",\n".join(lines) + "\n}\n")
	print(out.size(), " ships")
	quit()
