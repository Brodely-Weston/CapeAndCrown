extends SceneTree
## Preliminary look at how crew make-up changes a ship's handling (data/crew_types.json, CT.effect).
##  1. For a few hulls, at full complement and at 60 %: top speed, time to set full sail, turning and gun reload
##     for crews of one type each and for the mixes used in the game.
##  2. The NPC fleets as they are generated: average speed and reload factors by role, and the merchant / corsair
##     crew make-up.
##  3. A short sailing trial with the real Ship physics: distance covered from a standstill in 60 s, by crew.
##   godot --headless -s tests/crew_test.gd
func _initialize() -> void:
	await process_frame
	var W = root.get_node("World")
	var M = root.get_node("Merchants")
	var CT = load("res://scripts/crew_types.gd")     # loaded at run time (after the autoloads), not at parse time
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var crews := {"all slaves": {"slave": 1}, "all novices": {"novice": 1}, "all experienced": {"experienced": 1}, "all veterans": {"veteran": 1},
		"start mix": "start", "merchant mix": "trade", "galley merchant": "trade_galley", "patrol mix": "patrol", "corsairs": "pirate", "corsair elite": "pirate_strong"}
	for hull in ["barca", "caravelaRedonda", "nau", "fusta"]:
		var st: Dictionary = W.ships[hull]
		print("\n%s (crew %d–%d, speed %.1f kn, sail rate %.2f/s, reload %.0f s)" % [st.name, int(st.crew_min), int(st.crew_max), float(st.speed) * 0.5, float(st.sail_rate), 9.0])
		print("  %-16s %6s | %9s %9s %8s %8s %8s | %9s %8s" % ["crew", "hands", "speed kn", "sail-set", "turn", "reload", "fight", "60%: kn", "reload"])
		for name in crews:
			var row := []
			for frac in [1.0, 0.6]:
				var n := int(round(float(st.crew_max) * frac))
				var mix: Dictionary
				if crews[name] is String:
					mix = CT.make_mix(n, crews[name])
				else:
					mix = {(crews[name] as Dictionary).keys()[0]: n}
				row.append([n, CT.effect(mix, float(st.crew_max))])
			var e: Dictionary = row[0][1]
			var e6: Dictionary = row[1][1]
			print("  %-16s %6d | %9.2f %8.1fs %8.2f %7.1fs %8.2f | %9.2f %7.1fs" % [name, row[0][0], float(st.speed) * 0.5 * float(e.speed), 1.0 / (float(st.sail_rate) * float(e.sail)),
				float(st.turn) * float(e.turn), 9.0 * float(e.reload), float(e.fight), float(st.speed) * 0.5 * float(e6.speed), 9.0 * float(e6.reload)])
	# 2. NPC fleets
	print("\nNPC fleets as generated (%d fleets):" % M.fleets.size())
	var by := {}
	for f in M.fleets:
		for s in f.ships:
			var r: String = f.role
			if not by.has(r): by[r] = {"n": 0, "speed": 0.0, "reload": 0.0, "manning": 0.0, "mix": {}}
			var e: Dictionary = M.manning(s)
			by[r].n += 1
			by[r].speed += float(e.speed)
			by[r].reload += float(e.reload)
			by[r].manning += float(e.get("manning", 1.0))
			for t in s.get("mix", {}):
				by[r].mix[t] = int(by[r].mix.get(t, 0)) + int(s.mix[t])
	for r in by:
		var b: Dictionary = by[r]
		var tot := 0
		for t in b.mix: tot += int(b.mix[t])
		var shares := []
		for t in CT.order():
			if b.mix.has(t): shares.append("%s %.0f%%" % [t, 100.0 * int(b.mix[t]) / maxf(1, tot)])
		print("  %-7s ships %3d: manned %.0f%% of full, speed x%.3f, reload x%.3f   crew: %s" % [r, b.n, 100.0 * b.manning / b.n, b.speed / b.n, b.reload / b.n, ", ".join(shares)])
	# 3. sailing trial with the real Ship physics
	print("\nSailing trial (caravela redonda, full crew, full sail, steady breeze at 90 % sail efficiency, from a standstill):")
	var ship_scene: Script = load("res://scripts/ship.gd")
	for name in ["all slaves", "all novices", "all experienced", "all veterans", "start mix"]:
		var ship: Node3D = ship_scene.new()
		root.add_child(ship)
		ship.configure("caravelaRedonda")
		var n := int(ship.stats.crew_max)
		var mix: Dictionary = CT.make_mix(n, crews[name]) if crews[name] is String else {(crews[name] as Dictionary).keys()[0]: n}
		ship.set_crew_mix(mix)
		var w: Vector2 = W.wind_at(3000.0, -1200.0)
		ship.position = Vector3(3000.0, 0.0, -1200.0)
		ship.heading = wrapf(w.x + PI * 0.5, -PI, PI)
		ship.docked = false
		ship.sail = 3
		var dist := 0.0
		var t_full := -1.0
		for k in 3600:          # 60 s at 60 Hz
			var p0: Vector3 = ship.position
			ship.efficiency = 0.9            # a good point of sail, steady fresh breeze
			ship._move(1.0 / 60.0, Vector2(w.x, 1.0))
			ship.heading = wrapf(w.x + PI * 0.5, -PI, PI)
			ship.position = Vector3(3000.0, 0.0, -1200.0) + Vector3(0, 0, 0)    # stay in open water; count the way made
			dist += float(ship.speed) / 60.0
			if t_full < 0.0 and float(ship.sail_set) >= 0.999:
				t_full = k / 60.0
		print("  %-16s %5.0f m in 60 s, full sail set after %.1f s, speed at 60 s %.2f kn" % [name, dist, t_full, float(ship.speed) * 0.5])
		ship.queue_free()
	quit()
