extends SceneTree
## Stage 1.80: a boarding on ships of several sizes: every man has a place of his own on a deck, before, during and after the
## fight; nobody stands in anybody, nobody is off the deck, and they do get to blows.
##   godot --headless --path godot --fixed-fps 30 -s tests/melee_space_test.gd

var bad := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var W: Node = root.get_node("World")
	var M: Node = root.get_node("Merchants")
	G.arrival = "from_town"
	G.port_id = "lisbon"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10: await process_frame
	var m: Node = current_scene
	var B: Node = m.boarding
	var s: Node3D = m.ship
	var k := 0
	for pair: Array in [["nau", 60, "fusta"], ["barca", 14, "fusta"], ["galley", 60, "lightCaravel"], ["bergantim", 14, "bergantim"], ["galleon", 90, "carraque"], ["pinasse", 16, "barca"]]:
		k += 1
		m.port_screen.open(W.port_by_id("lisbon"), s.type_id)
		m.port_screen._select(pair[0])
		s.set_crew_mix({"veteran": pair[1]})
		m.port_screen.close()
		m._on_set_sail()
		s.position = Vector3(6200.0 + k * 700.0, 0.0, -1500.0)
		s.heading = 0.0
		s.speed = 0.0
		s.sail = 0
		s.hp = maxf(s.hp, 100.0)
		var pf: Dictionary = M.debug_pirates_at("fusta", Vector2(s.position.x + 12.0, s.position.z), 0.0, true)
		var ps: Dictionary = pf.ships[0]
		pf.ships.resize(1)
		ps.type = pair[2]
		for q: String in ["L", "B"]: ps[q] = float(W.ships[pair[2]]["length" if q == "L" else "beam"])
		ps.pos = Vector2(s.position.x, s.position.z) + Vector2(float(s.beam) * 0.5 + float(ps.B) * 0.5 + 2.5, 0.0)
		ps.heading = 0.0
		ps.speed = 0.0
		ps.held = true
		for i in 40: await process_frame
		ps.erase("held")
		B.start(k % 2 == 1, pf, ps)
		if not B.active:
			ok("%s and %s: a boarding begins" % [pair[0], pair[2]], false, "wrecked %s hp %s docked %s afloat %s visual %s dist %.0f state %s" % [s.wrecked, s.hp, s.docked, B._afloat(ps), not m.npcs.visual(int(ps.uid)).is_empty() if "npcs" in m else "?", Vector2(s.position.x, s.position.z).distance_to(ps.pos), ps.state])
			continue
		var frames := 0
		var touching := 0
		var deepest := 0.0
		var off := 0
		var blows := 0
		var melee := 0
		var most := 0
		var leaps := 0
		var was := {}
		while B.active and frames < 30 * 150:
			await process_frame
			ps.speed = 0.0
			s.speed = 0.0
			if not B.active or not is_instance_valid(B.A.model) or not is_instance_valid(B.D.model): break
			if B.phase == "choice": B._choose("fight" if frames < 30 * 60 else "surrender")
			frames += 1
			var hit := false
			for info: Dictionary in [B.A, B.D]:
				var men: Array = B._men_on(info)
				most = maxi(most, men.size())
				for i in men.size():
					var a: Dictionary = men[i]
					if a.has("lp"):
						if info.space.at(a.bp) == 0: off += 1
						var want: float = info.space.height(a.bp, B._deck_y(info, a.bp.y))
						if absf(a.m.node.position.y - want) > 0.02: off += 1
						var key: String = "%d %s" % [(B._fighters + B._bowmen).find(a), a.on]
						if was.has(key) and (was[key] as Vector2).distance_to(a.bp) > 0.15: leaps += 1
						was[key] = a.bp
					for j in range(i + 1, men.size()):
						var o: float = float(a.br) + float(men[j].br) - (a.bp as Vector2).distance_to(men[j].bp)
						deepest = maxf(deepest, o)
						if o > 0.12: hit = true
			if hit: touching += 1
			if B.phase == "melee":
				melee += 1
				if B._fighters.any(func(f: Dictionary) -> bool: return f.state == "fight"): blows += 1
		ok("%s and %s: everyone keeps his own place on deck" % [pair[0], pair[2]], off == 0 and touching <= frames * 0.02 and deepest < 0.35 and leaps == 0,
			"%d men on one deck; %.1f s; touching %.1f%% of it (deepest %.2f m); off the deck %d; leaps %d" % [most, frames / 30.0, 100.0 * touching / maxi(1, frames), deepest, off, leaps])
		ok("... and they come to blows (%s)" % B.outcome, melee == 0 or blows > melee * 0.6, "%d of %d frames" % [blows, melee])
		G.gold = 1000
		for i in 500: await process_frame      # (a lost ship is a while being mourned)
	print("MELEE SPACE TEST ", "PASSED" if bad == 0 else "FAILED (%d)" % bad)
	quit(1 if bad else 0)
