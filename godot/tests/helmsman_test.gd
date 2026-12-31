extends SceneTree
## Stage 2.38: the officers and the helm given to one of them.
##  1. Officers: what is on offer in the ports, what each does to the ship, their pay; saved and loaded.
##  2. The captain leaves the helm, walks the deck without ever leaving it, goes up into the crow's nest (if she has one) and down, and comes back to the helm.
##  3. The officer takes the ship from port to port: does he get there, how long is the way against the straight line, does he touch ground?
##   godot --headless --fixed-fps 15 --path godot -s tests/helmsman_test.gd [-- ship:from:to ...]
var bad := 0

func _initialize() -> void: _run.call_deferred()

func _say(ok: bool, what: String) -> void:
	print(("ok    " if ok else "WRONG ") + what)
	if not ok: bad += 1

func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var M: Node = root.get_node("Merchants")
	var W: Node = root.get_node("World")
	var Eco: Node = root.get_node("Economy")
	var O = load("res://scripts/officers.gd")
	seed(3)
	# ---- 1
	var by := {}
	var least := 99
	for p: Dictionary in W.ports:
		var l: Array = O.market(p, 3)
		by[p.get("kind", "port")] = int(by.get(p.get("kind", "port"), 0)) + l.size()
		if p.get("kind", "") == "capital":
			least = mini(least, l.filter(func(m): return O.info(m.role).helm).size())
	print("      on offer in all the ports, by kind: ", by)
	_say(least >= 1, "somebody who can steer in every capital")
	_say(str(O.market(W.port_by_id("lisbon"), 3)) == str(O.market(W.port_by_id("lisbon"), 4)), "the same men next day")
	for m: Dictionary in O.market(W.port_by_id("lisbon"), 0): print("      Lisbon: %s, %s, skill %d, %d ducats, %d a day: %s" % [m.name, m.role, m.skill, m.fee, m.wage, O.does(m.role, m.skill)])
	var trips: Array = Array(OS.get_cmdline_user_args())
	if trips.is_empty(): trips = ["caravelaRedonda:lisbon:lagos", "barca:lagos:lisbon", "galiot:genoa:livorno", "nau:lisbon:funchal"]
	var first := true
	for trip: String in trips:
		var c := trip.split(":")
		G.new_game()
		G.ship_type = c[0]
		G.crew_mix = {"experienced": int(W.ships[c[0]].crew_max)}
		G.cargo = {"food": 60.0, "water": 60.0}
		G.port_id = c[1]
		G.arrival = "from_town"
		G.visit(c[2])
		change_scene_to_file("res://scenes/main.tscn")
		for i in 4: await process_frame
		var s: Node = current_scene
		while not M.ready_done: await process_frame
		var ship: Node3D = s.ship
		s._on_set_sail()
		s.port_screen.visible = false
		_say(ship.crew.walk != null, "%s: he can leave the helm" % c[0])
		if first:
			var was := [ship.crew_sail, ship.crew_turn, ship.crew_speed, ship.crew_reload]
			s.leave_helm()
			_say(s.off_helm(), "with nobody aboard to steer he may leave it while she lies to")
			s.take_helm(true)
			ship.sail = 2
			s.leave_helm()
			_say(not s.off_helm(), "... but not under sail")
			for k in [5, 1]:
				for r: String in O.order(): O.hire({"id": "t:" + r + str(k), "role": r, "name": "Somebody", "region": "iberia", "skill": k, "fee": 0, "wage": 4, "seed": 5})
				print("      skill %d: sail x%.2f turn x%.2f speed x%.2f reload x%.2f rations x%.2f" % [k, ship.crew_sail / was[0], ship.crew_turn / was[1], ship.crew_speed / was[2], ship.crew_reload / was[3], O.factor("rations")])
				_say((ship.crew_sail > was[0]) == (k == 5) and (ship.crew_reload < was[3]) == (k == 5), "officers of skill %d %s" % [k, "help" if k == 5 else "hinder"])
			_say(O.wages() == 32 and int(Eco.daily_wages()) > 0, "and draw their pay")
			var J = JSON.parse_string(JSON.stringify(G.officers))
			_say(J.size() == 8, "they can be written down")
			for r: String in O.order(): O.dismiss(r)
			ship.sail = 0
		O.hire({"id": "x", "role": "pilot", "name": "Pêro Dias", "region": "iberia", "skill": 3, "fee": 0, "wage": 8, "seed": 11})
		_say(not ship.crew.mate.is_empty(), "the pilot stands on deck")
		for i in 60: await process_frame
		s.helmsman.set_destination(c[2])
		var hits := [0]
		ship.struck.connect(func(_a, _b, _c): hits[0] += 1)
		s.leave_helm()
		_say(s.off_helm() and s.helmsman.on, "%s: the pilot has the helm" % c[0])
		# ---- 2 (while she sails)
		await _walk(s)
		# ---- 3
		var from := Vector2(ship.position.x, ship.position.z)
		for i in 40: if s.helmsman.left() == INF: await process_frame          # (Stage 2.72: he has just been given the helm again, and works the way out at his next look)
		var plan: float = s.helmsman.left()
		var secs := 0.0
		var gone := 0.0
		var last := from
		var t0 := Time.get_ticks_msec()
		var limit := plan / 4.0 + 400.0
		var said := 0.0
		root.get_node("Combat").in_fight = false
		while not ship.docked and secs < limit and Time.get_ticks_msec() - t0 < 420000:
			await process_frame
			secs += 1.0 / 15.0
			var now := Vector2(ship.position.x, ship.position.z)
			gone += now.distance_to(last)
			last = now
			if ship.docked: break                                  # (Stage 2.44: he brings her in himself)
			if not s.off_helm():
				if root.get_node("Combat").in_fight or ship.wrecked or s.boarding.active:
					print("      (a fight: the captain was called to the helm)")
					break
				s.leave_helm()
			if secs - said > 60.0 and OS.has_environment("LOG"):
				said = secs
				print("      %4.0f s  %s  sail %d  %.1f m/s  wind rel %.0f°  oars %s  stuck %.0f" % [secs, s.helmsman.status().substr(0, 140), ship.sail, ship.speed, rad_to_deg(ship.wind_rel), ship.rowing, s.helmsman._stuck])
		_say(ship.docked and s._current_port.id == c[2] and s.port_screen.visible, "%s: docked (%s) in %.0f s; %.0f m sailed, the way was %.0f; touched ground %d times; wind %s" % [trip, s.helmsman.state, secs, gone, plan, hits[0], "%.1f" % W.wind_at(last.x, last.y).y])
		_say(hits[0] <= 1, "without running aground")
		s.take_helm(true)
		_say(not s.helmsman.on and not s.off_helm(), "and the captain has the helm again")
		first = false
	print("HELMSMAN TEST %s" % ("ALL OK" if bad == 0 else "%d WRONG" % bad))
	quit(bad)


func _walk(s: Node) -> void:
	var crew: Node3D = s.ship.crew
	var walk = crew.walk
	var off := 0
	var worst := 0.0
	var far := 0.0
	var start: Vector2 = walk.at()
	var last: Vector3 = crew.captain.node.position
	for k in 8:
		for i in 60:
			await process_frame
			walk.input = Vector2.ZERO
			if walk.mode != "deck": continue
			var h := k * TAU / 8.0 + 0.3
			walk.yaw = 0.0
			walk.input = Vector2(sin(h), cos(h))
			walk.update(1.0 / 15.0)
			var p: Vector3 = crew.captain.node.position
			if crew.space.at(Vector2(p.x, p.z)) == 0: off += 1
			worst = maxf(worst, absf(p.y - last.y))
			last = p
			far = maxf(far, walk.at().distance_to(start))
	_say(off == 0 and far > 1.0, "he walks the deck: up to %.1f m from the helm, never off it; the highest step %.2f m" % [far, worst])
	if walk.has_top():
		var w: Dictionary = {}
		for q: Dictionary in crew.aloft._ways: if not walk.top_of(q).is_empty() and not crew.aloft._cast_off(q): w = q
		if w.is_empty():
			print("      (every way up is cast off just now)")
			return
		_say(not crew.space.way(walk.at(), w.foot).is_empty(), "there is a way to the shrouds")
		crew.captain.node.position = walk._deck(w.foot)
		var said: String = walk.act()
		var jump := 0.0
		last = crew.captain.node.position
		var n := 0
		while walk.mode != "top" and n < 1200:
			await process_frame
			n += 1
			jump = maxf(jump, crew.captain.node.position.distance_to(last))
			last = crew.captain.node.position
		_say(walk.mode == "top", "up into the top in %.0f s, %.1f m over the deck, no step longer than %.2f m %s" % [n / 15.0, crew.captain.node.position.y - walk._deck(w.foot).y, jump, said])
		s.take_helm()
		n = 0
		jump = 0.0
		while walk.on and n < 1800:
			await process_frame
			n += 1
			if crew.captain.node.position.distance_to(last) > 0.4: print("      a long step (%s): %s to %s" % [walk.mode, last, crew.captain.node.position])
			jump = maxf(jump, crew.captain.node.position.distance_to(last))
			last = crew.captain.node.position
		_say(not walk.on, "and back to the helm by himself in %.0f s, no step longer than %.2f m" % [n / 15.0, jump])
		s.leave_helm()
	else: print("      (she has no crow's nest he could get into)")
