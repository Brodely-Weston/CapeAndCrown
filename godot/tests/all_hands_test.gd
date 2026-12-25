extends SceneTree
## Stage 2.14: all hands on deck. Every ship with her full complement and her guns, called to quarters and sent below again.
## Is everybody to be seen, on the deck, and nobody in anybody else? Then the same with a third of them lost.
##   godot --headless --path godot -s tests/all_hands_test.gd [-- ship ...]
class Hull:
	var type_id := ""
	var tiller: Node3D
	var whipstaff: Node3D
	var beam := 5.0
	var rowing := false
	var stamina := 1.0
	var oar_speed := 0.0
	var speed := 0.0

## Boats whose people cannot all sit down in them (they carry more than their length allows; as they always have in data/ships.json).
const LESS := {"barkcanoe": 6, "masawa": 6, "birchbark": 3, "tomoko": 6, "proa": 1}
var bad := 0
var pair := ""


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var W = root.get_node("World")
	var CrewS = load("res://scripts/crew.gd")
	var SG = load("res://scripts/ship_guns.gd")
	var G = load("res://scripts/guns.gd")
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty(): ids = W.ships.keys()
	print("%-18s %5s %5s %5s %5s %6s %6s  %s" % ["ship", "aboard", "seen", "seats", "gap", "ms", "secs", ""])
	for id: String in ids:
		for mine: bool in [true, false]:
			var st: Dictionary = W.ships[id]
			if int(st.crew_max) <= 1: continue
			var path := "res://assets/models/ships/%s.glb" % id
			var S = load("res://scripts/ship.gd")
			var model: Node3D = load(S.model_path(id)).instantiate()
			root.add_child(model)
			SG.arm(model, G.fit_out({"type": id, "uid": 1}))
			var h := Hull.new()
			h.type_id = id
			h.tiller = model.find_child("Tiller", true, false)
			h.whipstaff = model.find_child("Whipstaff", true, false)
			h.beam = float(st.beam)
			var crew: Node3D = CrewS.new()
			model.add_child(crew)
			crew.setup(h, {} if mine else {"rowers": false, "region": "iberia", "seed": 5})
			crew.set_manning(1.0)
			var quiet := _seen(crew)
			var t0 := Time.get_ticks_usec()
			crew.quarters(true)
			var worst := 0
			var secs := 0.0
			while secs < 60.0:
				var t1 := Time.get_ticks_usec()
				for i in 30: if crew.muster._want < 0: crew.muster._process(0.0)
				crew.muster._process(0.05)
				worst = maxi(worst, Time.get_ticks_usec() - t1)
				crew._process(0.05)
				secs += 0.05
				if crew.muster._still and crew.extra.all(func(m): return m.aboard and m.mode == "work") and secs > 1.0: break
			var full := int(st.crew_max)
			var seen := _seen(crew)
			var why := ""
			var near := _nearest(crew)
			if seen < full and full - seen > int(LESS.get(id, 0)): why += " %d short" % (full - seen)
			for m in crew.muster.men:
				if crew.space.at(m.p) == 0 and not m.sit: why += " off the deck"; break
			if near < (0.19 if id == "tomoko" else 0.38): why += " too close %.2f (%s)" % [near, pair]
			if secs >= 60.0: why += " still running"
			# men lost
			crew.set_manning(0.66)
			for i in 300:
				crew.muster._process(0.05)
				crew._process(0.05)
			var two := _seen(crew)
			if two < mini(seen, int(crew.hands)) - 1 or two > maxi(quiet, int(crew.hands)) + 1: why += " after losses %d of %d" % [two, crew.hands]
			crew.set_manning(1.0)
			crew.quarters(false)
			for i in 1200:
				crew.muster._process(0.05)
				crew._process(0.05)
				if crew.muster.men.is_empty() and crew.extra.is_empty(): break
			if _seen(crew) != quiet: why += " afterwards %d, before %d" % [_seen(crew), quiet]
			print("%-18s %5d %5d %5d %5.2f %6.1f %6.1f %5d %s%s" % [id if mine else "  (another's)", full, seen, crew.muster.men.size(), near, worst / 1000.0, secs, quiet, "", why])
			if why != "": bad += 1
			model.free()
	print("ALL HANDS: ", "ALL OK" if bad == 0 else "%d BAD" % bad)
	quit(0 if bad == 0 else 1)


func _seen(crew: Node3D) -> int:
	var n := 0
	for m in [crew.captain] + crew.rowers + crew.sailors:
		if m.node.visible: n += 1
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
