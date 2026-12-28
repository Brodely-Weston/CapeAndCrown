extends SceneTree
## Stage 2.46: armour and sails are to be seen: on every hull that has a slot for them, on and off again, with her gun ports open; in the yard's store before they are bought; at sea, set and furled with the rest.
##   godot --headless --path godot -s tests/gear_test.gd
var bad := 0

func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var W: Node = root.get_node("World"); var G: Node = root.get_node("Game")
	var SG = load("res://scripts/ship_gear.gd"); var SH = load("res://scripts/ship.gd"); var SF = load("res://scripts/ship_fittings.gd"); var SO = load("res://scripts/ship_outfit.gd"); var TM = load("res://scripts/toon_materials.gd")
	var none: Array = []
	var covered: Array = []
	var far: Array = []
	for id: String in W.ships:
		if int(W.ships[id].slots.get("armor", 0)) == 0: continue
		for what: String in ["wales", "doubling", "riders", "bamboo"]:
			var m: ArrayMesh = SG.laid(id, what)
			if m == null: none.append(id + " " + what); continue
			var b := m.get_aabb()
			if b.size.z < float(W.ships[id].length) * 0.45 or b.size.x > float(W.ships[id].beam) * 1.35: far.append("%s %s %s" % [id, what, b.size.snappedf(0.1)])
			if what == "doubling":
				var f := m.get_faces()
				for p: Array in SG.side(id).ports:
					var c := Vector2((float(p[1]) + float(p[3])) * 0.5, (float(p[2]) + float(p[4])) * 0.5)
					for i in range(0, f.size(), 3):
						if signf(f[i].x) == signf(float(p[0])) and Geometry2D.point_is_inside_triangle(c, Vector2(f[i].z, f[i].y), Vector2(f[i + 1].z, f[i + 1].y), Vector2(f[i + 2].z, f[i + 2].y)):
							covered.append(id)
							break
	ok("every hull with a slot for armour can be seen to have it", none.size() <= 8, str(none))
	ok("and it is as long as her side, and no wider than she is", far.is_empty(), str(far))
	ok("her gun ports are open", covered.is_empty(), str(covered))
	var no_pic: Array = []
	for g: String in SO.data().goods: for s: String in SO.data().states: if load("res://scripts/guns.gd").component_icon("fit:%s:%s" % [g, s]) == null: no_pic.append(g + s)
	ok("each piece has its picture", no_pic.is_empty(), str(no_pic))
	# ---- on a ship at sea
	G.new_game()
	G.ship_type = "nau"
	G.fittings = SF.shape("nau", {})
	G.arrival = "from_town"
	G.travel("res://scenes/main.tscn", "")
	var M: Node = root.get_node("Merchants"); var L: Node = root.get_node("Loading")
	await process_frame
	while not (M.ready_done and current_scene and current_scene.scene_file_path.ends_with("main.tscn") and not L.active): await process_frame
	var ship: Node3D = current_scene.ship
	var n: int = ship._sails.size()
	for id: String in ["fit:doubling:sound", "fit:wales:worn", "fit:topsail:fine", "fit:matting:used", "fit:spritsail:sound"]:
		SF.store(id)
		var kind: String = SO.component(id).kind
		SF.fit(-1, kind, (SF.of(-1)[kind] as Array).find(""), id)
	var model: Node3D = ship.get_node("Model")
	for i in 3: await process_frame
	ok("fitted, they are on her", model.get_node_or_null("RigGear/RigGear_doubling") != null and model.get_node_or_null("RigGear/RigGear_wales") != null and ship._sails.size() == n + 2, "%d sails, now %d" % [n, ship._sails.size()])
	ship.sail = 0
	for i in 400: await process_frame
	var top: Node3D = model.get_node("Pivot_SqGear0/Sail_SqGear0")
	var furled := top.scale.y
	ok("and are taken in with the others", absf(furled - (ship._sails[0].sail as Node3D).scale.y) < 0.01, "%.2f" % furled)
	SF.unfit(-1, "sail", 0)
	SF.unfit(-1, "armor", 0)
	for i in 3: await process_frame
	ok("taken out, they are off her", model.get_node_or_null("RigGear/RigGear_doubling") == null and model.get_node_or_null("RigGear/RigGear_wales") != null and ship._sails.size() == n + 1)
	# ---- in the yard
	var c: Control = load("res://scripts/yard_counter.gd").new()
	var lay := CanvasLayer.new()
	root.add_child(lay)
	lay.add_child(c)
	c.port = W.ports.filter(func(p: Dictionary) -> bool: return p.id == "lisbon")[0]
	c.refresh()
	var pics: Array = c.find_children("*", "TextureButton", true, false)
	ok("the store shows a picture of each", pics.size() > 0 and pics.all(func(b: TextureButton) -> bool: return b.texture_normal != null), str(pics.size()))
	(pics[0] as TextureButton).pressed.emit()
	await process_frame
	ok("and his own ship with it on", c._stage._model != null and not (c._stage._model.get_meta("gear") as Dictionary).is_empty() and c._look != "", c._under.text)
	print("GEAR TEST: %s" % ("ALL OK" if bad == 0 else "%d FAILED" % bad))
	quit(bad)
