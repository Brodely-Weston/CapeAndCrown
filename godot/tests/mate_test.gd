extends SceneTree
## Stage 2.44: the officer at the helm and an enemy: a trader runs, a ship that can fight weighs it first: guns from a distance, or alongside and over the rail, or away. And at the end of a
## passage he brings her in to the quay himself.
##   godot --headless --fixed-fps 15 --path godot -s tests/mate_test.gd [-- case ...]
var bad := 0
var G: Node; var M: Node; var W: Node; var C: Node; var O

func _initialize() -> void: _run.call_deferred()

func ok(good: bool, what: String, more := "") -> void:
	print(("ok    " if good else "FAIL  ") + what + ("  --  " + more if more != "" else ""))
	if not good: bad += 1

## A ship at sea with a pilot at her helm: guns = component ids, shot, crew by type.
func sea(type: String, guns: Array, shot: Dictionary, mix: Dictionary) -> Node:
	G.new_game()
	G.ship_type = type
	G.crew_mix = mix
	G.cargo = {"food": 60.0, "water": 60.0}
	G.port_id = "lisbon"
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 4: await process_frame
	while not M.ready_done: await process_frame
	var s: Node = current_scene
	s._on_set_sail()
	s.port_screen.visible = false
	var own: Dictionary = load("res://scripts/ship_fittings.gd").of(-1)
	for i in guns.size(): own.cannon[i] = guns[i]
	G.shot = shot.duplicate()
	M.fleets.clear()
	O.hire({"id": "x", "role": "pilot", "name": "Pêro Dias", "region": "iberia", "skill": 4, "fee": 0, "wage": 8, "seed": 11})
	# well out from the coast
	var at: Vector2 = M._sea_point_near(Vector2(s.ship.position.x - 9000.0, s.ship.position.z + 3000.0), 2500.0)
	s.ship.position = Vector3(at.x, 0, at.y)
	s.ship.sail = 2
	s.ship.sail_set = 0.66
	s.ship.speed = 6.0
	for i in 20: await process_frame
	s.leave_helm()
	return s

func pirates(s: Node, kind: String, d: float) -> Dictionary:
	var p := Vector2(s.ship.position.x, s.ship.position.z)
	var a := 0.7
	while W.height_at(p.x + cos(a) * d, p.y + sin(a) * d) > -4.0: a += 0.4
	return M.debug_pirates_at(kind, p + Vector2.from_angle(a) * d, 0.0)

func _run() -> void:
	await process_frame
	G = root.get_node("Game"); M = root.get_node("Merchants"); W = root.get_node("World"); C = root.get_node("Combat")
	O = load("res://scripts/officers.gd")
	seed(3)
	var iron := {"iron": 400, "stone": 400, "lead": 400}
	var cases := [
		["nau", ["gun:saker:4", "gun:saker:4"], iron, {"experienced": 60}, "skiff", 300.0, "run", "a cargo ship runs, guns or no guns"],
		["fragata", [], {}, {"experienced": 12}, "skiff", 300.0, "run", "a courier runs"],
		["caravelaRedonda", ["gun:saker:4", "gun:saker:4"], iron, {"experienced": 40}, "skiff", 350.0, "guns", "a caravel with sakers against a lone barca: from a distance"],
		["caravelaRedonda", ["gun:saker:4", "gun:saker:4"], {"iron": 6}, {"soldier": 20, "experienced": 25}, "skiff", 260.0, "board", "the same with next to no shot, and soldiers: alongside"],
		["caravelaRedonda", [], {}, {"soldier": 20, "experienced": 25}, "skiff", 260.0, "board", "without guns, and soldiers: alongside"],
		["caravelaRedonda", ["gun:berco:4"], iron, {"soldier": 20, "experienced": 25}, "skiff", 260.0, "board", "with swivels only: alongside"],
		["barca", ["gun:falconet:4"], iron, {"experienced": 12}, "squadron", 420.0, "run", "a barca before three fustas: away"],
		["barca", [], {}, {"novice": 5}, "skiff", 260.0, "run", "neither guns nor men: away"]]
	var pick: Array = Array(OS.get_cmdline_user_args())
	for i in cases.size():
		var c: Array = cases[i]
		if not pick.is_empty() and not str(i) in pick: continue
		var s := await sea(c[0], c[1], c[2], c[3])
		var f := pirates(s, c[4], c[5])
		f.desperate = true                              # (or she would weigh us too, and run)
		var T = s.helmsman.tactics
		var first := ""
		var near := INF
		var far := 0.0
		var hp0 := 0.0
		for e in f.ships: hp0 += float(e.hp)
		var boarded := false
		var secs := 0.0
		var mean := 0.0
		var n := 0
		while secs < 150.0:
			await process_frame
			secs += 1.0 / 15.0
			if s.boarding.active: boarded = true; break
			if s.ship.wrecked or not s.off_helm(): break
			if first == "" and T.mode != "": first = T.mode
			var live: Array = f.ships.filter(func(e: Dictionary) -> bool: return e.state != "sinking")
			if live.is_empty(): break
			var d: float = (live[0].pos as Vector2).distance_to(Vector2(s.ship.position.x, s.ship.position.z))
			near = minf(near, d); far = maxf(far, d)
			if secs > 40.0: mean += d; n += 1
		var hp1 := 0.0
		for e in f.ships: if e.state != "sinking": hp1 += float(e.hp)
		ok(first == c[6], c[7], "%s; %d s; between %d and %d m off, mostly %d; %d broadsides, their hull %d of %d, ours %d of %d%s" % [first, secs, near, far, mean / maxf(1, n), T.fired, hp1, hp0, s.ship.hp, s.ship.max_hp, "; alongside" if boarded else ""])
		if c[6] == "guns": ok(T.fired >= 3 and hp1 < hp0 * 0.8 and not boarded, "... and he hits them")
		if c[6] == "board": ok(boarded and s.boarding.player_boards, "... and over the rail")
	if pick.is_empty() or "dock" in pick:
		var s := await sea("caravelaRedonda", [], {}, {"experienced": 40})
		var p: Dictionary = W.port_by_id("lagos")
		s.take_helm(true)
		s.ship.position = Vector3(float(p.ring[0]) + float(p.out[0]) * 700.0, 0, float(p.ring[1]) + float(p.out[1]) * 700.0)
		s.helmsman.set_destination("lagos")
		s.leave_helm()
		var secs := 0.0
		while not s.ship.docked and secs < 400.0:
			await process_frame
			secs += 1.0 / 15.0
		ok(s.ship.docked and s.port_screen.visible and s._current_port.id == "lagos" and not s.off_helm() and G.destination == "", "he brings her in to Lagos himself", "%d s" % secs)
	print("MATE TEST: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
