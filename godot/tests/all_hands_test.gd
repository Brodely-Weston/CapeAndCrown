extends SceneTree
## Stages 2.14, 2.16, 2.17: to quarters, and aloft. Every ship with her full complement and her guns: a few quiet minutes with men aloft, then called to quarters, two rounds
## fired and loaded, a third of them lost, and sent below again. Do as many come up as should, do they reach their places, is nobody off the deck or in anybody else,
## is every gun served, does nobody jump, and is all as it was afterwards?
##   godot --headless --path godot -s tests/all_hands_test.gd [-- ship ...]
class Hull:
	var type_id := ""
	var tiller: Node3D
	var whipstaff: Node3D
	var beam := 5.0
	var rowing := false
	var stamina := 1.0
	var sail := 0

var bad := 0
var pair := ""
var jump := 0.0
var jumper := ""
var put_down := 0
var done := {}


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var W = root.get_node("World")
	var CrewS = load("res://scripts/crew.gd")
	var SG = load("res://scripts/ship_guns.gd")
	var G = load("res://scripts/guns.gd")
	var S = load("res://scripts/ship.gd")
	var MU = load("res://scripts/muster.gd")
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty(): ids = W.ships.keys()
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 228)          # (Stage 2.28: the same every time; SEED=n for another)
	print("%-18s %5s %5s %5s %5s %5s %5s %5s %6s %6s" % ["ship", "aboard", "quiet", "seen", "plain", "aloft", "guns", "gap", "ms", "secs"])
	for id: String in ids:
		for mine: bool in [true, false]:
			var st: Dictionary = W.ships[id]
			if int(st.crew_max) <= 1: continue
			var model: Node3D = load(S.model_path(id)).instantiate()
			root.add_child(model)
			var guns = SG.arm(model, G.fit_out({"type": id, "uid": 1}))
			var h := Hull.new()
			h.type_id = id
			h.tiller = model.find_child("Tiller", true, false)
			h.whipstaff = model.find_child("Whipstaff", true, false)
			h.beam = float(st.beam)
			var crew: Node3D = CrewS.new()
			model.add_child(crew)
			crew.setup(h, {} if mine else {"rowers": false, "region": "iberia", "seed": 5})
			crew.set_manning(1.0)
			var why := ""
			var quiet := _seen(crew)
			done.clear()
			jump = 0.0
			if crew.aloft:
				h.sail = 1
				for i in 2400:
					_step(crew, guns, 0.05)
					for m in crew.aloft.men: done[m.act] = true
				for a in ["up", "work", "down"]:
					if crew.aloft.men.any(func(m): return m.job == "topman") and not done.has(a) and not (a == "work" and done.has("yard")): why += " nobody ever: " + a
			if jump > 0.30: why += " aloft: jumps %.2f (%s)" % [jump, jumper]
			jump = 0.0
			_relieve(crew, MU)
			through = 0
			passed = 0
			crew.pushed = 0
			crew.quarters(true)
			var worst := 0
			var secs := 0.0
			while secs < 90.0:
				var t1 := Time.get_ticks_usec()
				crew.muster._process(0.05)
				worst = maxi(worst, Time.get_ticks_usec() - t1)
				_step(crew, guns, 0.05, false)
				secs += 0.05
				_pass(crew)
				if secs > 2.0 and crew.muster._still and crew.sailors.all(func(m): return not m.has("fight") or (m.get("aboard", true) and m.mode == "work")) and crew.sailors.all(func(m): return m.mode == "work"): break
			if secs >= 90.0: why += " still running"
			if OS.has_environment("SEED"): print("   between the others for %d steps, in somebody for %d; pushed through %d times" % [passed, through, crew.pushed])
			if through > 12: why += " through the others for %.1f s" % (through * 0.05)
			var seen := _seen(crew)
			var near := _nearest(crew)
			var served := {}
			for m in crew.sailors:
				if m.has("fight") and m.fight.has("gun"): served[str(m.fight.gun.rest.origin)] = true
			var left := int(st.crew_max) - quiet
			var want: int = quiet + (0 if left <= 0 else clampi(ceili(left * MU.SHARE), mini(left, 5), MU.MOST))
			if absi(seen - want) > 1: why += " %d, not %d" % [seen, want]
			for m in crew.muster.men:
				if crew.space.at(m.p) == 0 and not m.sit: why += " off the deck"; break
			for m in crew.sailors:
				if not crew.space.serves(m.bp) and m.has("fight"): why += " %s off the deck at %s" % [m.get("fight", {}).get("job", m.job), m.bp]
			if near < (0.19 if id == "tomoko" else 0.36): why += " too close %.2f (%s)" % [near, pair]
			# two rounds: is everything done that should be?
			if guns and guns.count() > 0:
				if served.is_empty() and guns._guns.any(func(g): return not g.below): why += " no gun is served"
				var ball := false
				var staff := false
				var ran := 0.0
				for round_ in 2:
					for g in guns._guns: guns.kick({"P": "port", "S": "starboard", "B": "bow"}[g.side], g.slot, 11.0)
					for i in 240:
						_step(crew, guns, 0.05)
						for g in guns._guns: ran = maxf(ran, g.off)
						for m in crew.sailors:
							if m.get("kit", {}).get("ball") and m.kit.ball.visible: ball = true
							if m.get("kit", {}).get("staff") and m.kit.staff.visible: staff = true
				if not served.is_empty() and crew.sailors.any(func(m): return m.has("fight") and m.fight.job == "loader") and not ball: why += " no ball put in"
				if guns._guns.any(func(g): return float(g.T) > 0.0 or float(g.off) > 0.0): why += " a gun not run out"
				if ran < 0.15 and guns._guns.any(func(g): return not g.swivel): why += " no recoil"
			for m in crew.sailors:
				if crew.space.at(m.bp) == 0 and m.has("fight") and not m.fight.has("gun"): why += " %s ran off the deck" % m.get("fight", {}).get("job", m.job)
			if jump > 0.32: why += " jumps %.2f (%s)" % [jump, jumper]
			crew.set_manning(0.66)
			for i in 100: _step(crew, guns, 0.05)
			crew.set_manning(1.0)
			crew.quarters(false)
			for i in 1600:
				_step(crew, guns, 0.05)
				if crew.cheer_t <= 0.0 and crew.muster.men.is_empty() and crew.extra.is_empty() and crew.sailors.all(func(m): return m.mode == "work"): break
			if _seen(crew) != quiet: why += " afterwards %d, before %d" % [_seen(crew), quiet]
			if crew.sailors.any(func(m): return m.has("fight") or m.has("kit")): why += " still at quarters"
			print("%-18s %5d %5d %5d %5d %5d %5d %5.2f %6.1f %6.1f %s" % [id if mine else "  (another's)", int(st.crew_max), quiet, seen, crew.muster.men.size(), crew.aloft.count() if crew.aloft else 0, served.size(), near, worst / 1000.0, secs, why])
			if why != "": bad += 1
			model.free()
	print("caught %d times, put down %d" % [Unstuck.caught, put_down])
	print("ALL HANDS: ", "ALL OK" if bad == 0 else "%d BAD" % bad)
	quit(0 if bad == 0 else 1)


var _was := {}

func _step(crew: Node3D, guns, dt: float, muster := true) -> void:
	if muster and crew.muster: crew.muster._process(dt)
	if guns: guns._process(dt)
	var put: int = Unstuck.jumped
	crew._process(dt)
	put_down += Unstuck.jumped - put
	for m in crew.sailors + (crew.aloft.men if crew.aloft else []):
		var p: Vector3 = m.node.position
		if m.get("aboard", true) and not p.is_finite():
			jump = 99.0
			jumper = "not anywhere: " + String(m.get("act", m.job))
		var k := str(m.node.get_instance_id())
		if _was.has(k) and m.node.visible and _was[k][1]:
			var d: float = p.distance_to(_was[k][0])
			if m.get("act", "walk") == "walk": d = Vector2(p.x, p.z).distance_to(Vector2(_was[k][0].x, _was[k][0].z))          # (they step from one deck to the next)
			if d > 0.3 and Unstuck.jumped > put:
				_was[k] = [p, m.node.visible]
				continue          # (Stage 2.43: somebody who could not get past after two attempts is put down where he was going)
			if d > jump:
				jump = d
				jumper = "%s %s" % [m.get("act", m.get("fight", {}).get("job", m.job)), m.get("mode", "")]
		_was[k] = [p, m.node.visible]


## Stage 2.28: the worst time for the drum to beat: those at the halyards and at the masthead are just being relieved by whoever is furthest off.
func _relieve(crew: Node3D, MU) -> void:
	for m in crew.sailors.duplicate():
		if m.mode != "work" or not m.station.job in MU.KEEP: continue
		var o = null
		for q in crew.sailors: if q.mode == "work" and not q.station.job in MU.KEEP and (o == null or q.bp.distance_to(m.bp) > o.bp.distance_to(m.bp)): o = q
		if o == null: continue
		var a = m.station
		var b = o.station
		if crew._walk_to(o, a): crew._walk_to(m, b)


var passed := 0                 # steps in which one of them was among those who stand in their places already ..
var through := 0                # .. and in which he was in one of them

func _pass(crew: Node3D) -> void:
	if crew.muster == null: return
	for m in crew.sailors:
		if m.mode != "walk" or m.has("fight") or not m.get("aboard", true): continue
		var near := 9.0
		for o in crew.muster.men: if o.out and o.path is Array and o.path.is_empty(): near = minf(near, m.bp.distance_to(o.p))
		if near < 1.2: passed += 1
		if near < 0.30: through += 1


func _seen(crew: Node3D) -> int:
	var n := 0
	for m in [crew.captain] + crew.rowers + crew.sailors + (crew.aloft.men if crew.aloft else []):
		if m.node.visible or (m.get("plain", false) and m.get("aboard", true)): n += 1          # (Stage 2.20: or is seen as a figure)
	if crew.muster and crew.muster.visible: n += crew.muster.men.filter(func(m): return m.out).size()
	return n


## How near any two of them stand.
func _nearest(crew: Node3D) -> float:
	var at: Array = []
	var who: Array = []
	for m in crew.rowers + crew.sailors:
		if m.node.visible:
			at.append(Vector2(m.node.position.x, m.node.position.z))
			who.append(("extra" if m.has("extra") else String(m.job)) + " " + String(m.get("mode", "")))
	if crew.muster:
		for m in crew.muster.men:
			at.append(m.p)
			who.append("man sitting" if m.sit else "man standing")
	var best := 9.0
	for i in at.size():
		for j in i:
			if (at[i] as Vector2).distance_to(at[j]) < best:
				best = (at[i] as Vector2).distance_to(at[j])
				pair = "%s and %s %s" % [who[i], who[j], at[i]]
	return best
