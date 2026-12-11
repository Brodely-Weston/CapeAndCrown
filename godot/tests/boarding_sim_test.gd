extends SceneTree
## Stage 1.31: the boarding fight as numbers, for typical matchups (BoardingSim). Each is fought 200 times:
## how often each side carries it, how long it takes and what it costs. AI on both sides (defenders try to cut
## loose, then surrender when beaten; boarders are thrown back when they lose a bout).
##   godot --headless -s tests/boarding_sim_test.gd
func _initialize() -> void:
	await process_frame
	var BS = load("res://scripts/boarding_sim.gd")
	var cases := [
		["barca 20 novices+exp vs corsair barca 18", {"novice": 12, "experienced": 8}, {"corsair_novice": 7, "corsair": 8, "corsair_veteran": 3}, 10.0, 0.0],
		["corsair fusta 80 vs merchant caravel 20", {"corsair_novice": 32, "corsair": 36, "corsair_veteran": 12}, {"novice": 9, "experienced": 8, "slave": 3}, 14.0, 0.5],
		["galley 200 (slaves) vs nau 60", {"slave": 120, "novice": 50, "experienced": 30}, {"novice": 27, "experienced": 24, "veteran": 3, "slave": 6}, 18.0, 2.2],
		["player 40 veterans vs corsair fusta 80", {"veteran": 40}, {"corsair_novice": 32, "corsair": 36, "corsair_veteran": 12}, 14.0, 0.0],
		["equal 30 v 30 experienced", {"experienced": 30}, {"experienced": 30}, 12.0, 0.0],
	]
	for c in cases:
		var wins := 0; var rep := 0; var brk := 0; var sur := 0; var wiped := 0
		var tsum := 0.0; var al := 0; var dl := 0
		for k in 200:
			var sim = BS.new(c[1], c[2], c[3], c[4], 1000 + k)
			var res := ""
			while res == "":
				sim.step(0.25)
				if sim.men("d") <= 0: res = "taken"; break
				if sim.men("a") <= 0: res = "repulsed"; break
				if sim.bout_over():
					if not sim.decided():
						sim.next_bout()
						continue
					if sim.losing() == "a":
						sim.withdraw(); res = "repulsed"; break
					var ch: String = sim.defender_choice()
					if ch == "break":
						var r: Array = sim.try_break()
						if r[0]: res = "broke"; break
					elif ch == "surrender":
						res = "surrendered"; break
					sim.next_bout()
				if sim.t > 600.0: res = "timeout"
			match res:
				"taken": wins += 1; wiped += 1
				"surrendered": wins += 1; sur += 1
				"repulsed": rep += 1
				"broke": brk += 1
			tsum += sim.t; al += sim.a_lost; dl += sim.d_lost
		print("SIM %-42s boarders win %3d%% (surrender %3d, wiped %3d)  repulsed %3d%%  cut loose %3d%%  avg %4.0f s  losses %.1f / %.1f" % [c[0], wins / 2, sur, wiped, rep / 2, brk / 2, tsum / 200.0, al / 200.0, dl / 200.0])
	quit()
