extends SceneTree
## Headless check of the player-blocking failsafe and the fleet's scatter/regroup, plus one-by-one departure.
## A caravel convoy leaves Lisbon; once it is clear of the roads a stationary stand-in for the player's ship is
## put square across the leader's bows. Reports: how the followers launched, how long the leader was held,
## whether it detoured round, whether the fleet scattered and came back into line, and any contact.
##   godot --headless -s tests/block_test.gd
class FakePlayer extends Node3D:
	var heading := 0.0
	var speed := 0.0
	var length := 24.0
	var beam := 7.0
	var stats := {"tons": 120.0}
	var hp := 400.0
	var wrecked := false
	var held := false
	var rig_state := 1.0
	var docked := false
	var type_id := "barca"
	func apply_damage(a: float) -> void: hp -= a


func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	M.fleets.clear()        # an empty sea, to watch one fleet
	var lisbon: Dictionary
	for p in W.ports:
		if p.id == "lisbon": lisbon = p
	var f: Dictionary = M.debug_fleet_from("lisbon", "caravels", 3)
	# departure: when does each ship weigh anchor?
	var launched := {}
	var t := 0.0
	var roads: Vector2 = M.roads(lisbon)
	while t < 400.0 and not ((f.ships[0].pos as Vector2).distance_to(roads) > 350.0 and float(f.ships[0].speed) > 3.0 and f.ships[2].state == "sail"):
		M._process(0.25)
		t += 0.25
		for i in (f.ships as Array).size():
			if not launched.has(i) and f.ships[i].state == "sail":
				launched[i] = t
	print("departure: ships weighed anchor at ", launched, " (s)")
	# block the leader
	var fp := FakePlayer.new()
	root.add_child(fp)
	var lp: Vector2 = M.lead_pos(f)
	var nxt: Vector2 = (f.path as PackedVector2Array)[int(f.seg)]
	var fw := (nxt - lp).normalized()
	var lh := atan2(-fw.x, -fw.y)
	var at := lp + fw * minf(110.0, lp.distance_to(nxt) * 0.5)
	print("leader at ", lp, " heading for ", nxt, " (", lp.distance_to(nxt), " m); obstruction at ", at)
	fp.position = Vector3(at.x, 0, at.y)
	fp.heading = lh + PI / 2.0
	M.player = fp
	var hits := []
	M.collision.connect(func(a, b, c, da, db, pl): hits.append([a, b, c, da, db, pl]))
	var held := 0.0
	var max_blocked := 0.0
	var scattered := false
	var passed_at := -1.0
	var regroup_at := -1.0
	var min_gap := INF
	var t_block := t
	for k in 2400:
		M._process(0.25)
		t += 0.25
		max_blocked = maxf(max_blocked, float(f.blocked))
		if float(f.scatter) > 0.0: scattered = true
		var l: Vector2 = M.lead_pos(f)
		for s in f.ships:
			min_gap = minf(min_gap, (s.pos as Vector2).distance_to(at) - (float(s.L) + 24.0) * 0.5)
		if k % 40 == 0 and k < 600:
			var off := []
			for i in range(1, (f.ships as Array).size()):
				off.append("%.0fm %.1f/%s" % [(f.ships[i].pos as Vector2).distance_to(M._slot(f, i)[0]), f.ships[i].speed, f.ships[i].blocker])
			print("  t+%3.0f lead (%.0f,%.0f) spd %.1f thr %.2f blk %s blocked %.1f scatter %.0f seg %d  followers %s" % [t - t_block, l.x, l.y, f.ships[0].speed, f.ships[0].throttle, f.ships[0].blocker, f.blocked, f.scatter, f.seg, off])
		if passed_at < 0.0 and (l - at).dot(fw) > 40.0:
			passed_at = t - t_block
		if passed_at > 0.0 and regroup_at < 0.0 and float(f.scatter) <= 0.0:
			# back in line: every follower within 30 m of its station
			var ok := true
			for i in range(1, (f.ships as Array).size()):
				if (f.ships[i].pos as Vector2).distance_to(M._slot(f, i)[0]) > 30.0: ok = false
			if ok: regroup_at = t - t_block
	print("blocked: leader held up to %.1f s, detours %d, scattered %s, leader past the obstruction after %.0f s, fleet back in line after %.0f s, closest hull gap %.1f m, contacts %s" % [
		max_blocked, int(f.detours), scattered, passed_at, regroup_at, min_gap, hits])
	quit()
