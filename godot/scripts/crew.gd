extends Node3D
## The crew aboard a ship: the captain (the player) at the helm, sailors doing deck work and, on oared hulls,
## a rower at every oar. Characters come from assets/models/crew.glb via CharacterRig (jointed parts with knees,
## elbows, animated faces). Positions are in the ship model's local space (Godot axes: +X starboard, -Z toward the bow).
## Each model built by tools/blender/build_ships.py carries markers: Crew_<job>_<n>[_A|_B] stations, a DeckProfile
## (deck height every 0.25 m), Rower_<L|R>_<n> seats and Oar_<L|R>_<n> oars with an OarGrip. The light caravel
## (build_caravel.py) has none, so it keeps the hand-placed stations below.

const MAIN_DECK := 1.25
const TOLDA_DECK := 2.55

# caravel: job, start (x, z), end (x, z) for walkers, facing (rad) for stationary jobs
const STATIONS := [
	{"job": "swab", "a": Vector2(-0.95, 2.3), "b": Vector2(-0.95, -1.7)},
	{"job": "haul", "a": Vector2(0.3, -1.9), "face": 0.0},
	{"job": "lookout", "a": Vector2(0.0, -7.3), "face": 0.0},
	{"job": "carry", "a": Vector2(0.85, -4.1), "b": Vector2(0.85, -1.0)},
	{"job": "repair", "a": Vector2(1.95, 0.6), "face": -PI / 2.0},
	{"job": "coil", "a": Vector2(-0.9, 8.0), "face": PI},
]

var ship: Object          # the player's Ship, or an NPC hull description (npc_ships.gd Hull)
var captain: Dictionary = {}
var _tube: Node3D             # the tubeboat's red tube (see setup)
var sailors: Array = []
var rowers: Array = []
var oar_bank: OarBank       # Stage 2.20: the oars drawn together
var oarsmen: Oarsmen        # ... and those who pull them, if they are many
var _t := 0.0
var _row_phase := 0.0
var _deck: PackedFloat32Array = PackedFloat32Array()   # deck heights from DeckProfile, every _deck_dz metres from _deck_z0
var _deck_z0 := 0.0
var _deck_dz := 0.25
var _grip: Node3D
var _stand_home := Vector3.ZERO
var _helm_room := -1.0
var opts := {}            # NPC crews: {"captain": [root, prefix], "sailor": [root, prefix], "rowers": bool, "parrot": bool, "merchant": bool, "seed": int}
var parrot: Dictionary = {}
var stations: Array = []  # work stations {job, a, b, face, who (sailor or null)}
const WORK_MIN := 25.0    # seconds a sailor keeps at one task before he may go to another
const WORK_MAX := 70.0
const WALK_SPEED := 0.85  # m/s along the deck between tasks
var hands := 0             # how many are aboard, the captain with them (set_manning)
var extra: Array = []     # Stage 2.14: of the sailors, those who have come up only for a fight (scripts/muster.gd)
var muster: Muster
var aloft: Aloft          # Stage 2.17: the lookout in her top, and the topmen
var rigging: SailWork     # Stage 2.84: the hands at the ropes (the player's own ship)
var walk: DeckWalk        # Stage 2.38: the captain away from the helm (the player's own ship)
var mate := {}            # ... and the officer who would have it then
var cheer_t := 0.0        # Stage 2.16: seconds they cheer yet, after a fight
var duck_t := 0.0         # ... and keep their heads down
var _hp := -1.0
var manning := 1.0        # share of the ship's full complement aboard (see set_manning)
const FULL_DECK := 5      # a ship showing this many people or fewer always shows them all


func deck_height(z: float) -> float:
	if not _deck.is_empty():
		var i := clampi(roundi((z - _deck_z0) / _deck_dz), 0, _deck.size() - 1)
		return _deck[i]
	var t := (-z + 9.0) / 18.0     # 0 = stern, 1 = bow (caravel hull parameter)
	if t < 0.28:
		return TOLDA_DECK
	return MAIN_DECK + 0.12 * pow(maxf(0.0, t - 0.6) / 0.4, 2.0)


func _model_pos(n: Node3D) -> Vector3:
	return (get_parent() as Node3D).to_local(n.global_position)


func _read_deck_profile(model: Node3D) -> void:
	var dp := model.find_child("DeckProfile", true, false)
	if dp == null:
		return
	var pts: Array = []
	for c: Node3D in dp.get_children():
		var p := _model_pos(c)
		pts.append(Vector2(p.z, p.y))
	if pts.size() < 2:
		return
	pts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	_deck_z0 = pts[0].x
	_deck_dz = (pts[-1].x - pts[0].x) / float(pts.size() - 1)
	_deck.resize(pts.size())
	for i in pts.size():
		_deck[i] = pts[i].y


## Crew stations from the model's Crew_* markers (falls back to the caravel's hand-placed list).
func _read_stations(model: Node3D) -> Array:
	var found := {}
	var model_basis_inv := model.global_basis.orthonormalized().inverse()
	for e: Node3D in model.find_children("Crew_*", "", true, false):
		var parts := String(e.name).split("_")
		if parts.size() < 3:
			continue
		var key := parts[1] + "_" + parts[2]
		var st: Dictionary = found.get(key, {"job": parts[1], "n": int(parts[2])})
		var p := _model_pos(e)
		if parts.size() >= 4 and parts[3] == "B":
			st["b"] = Vector2(p.x, p.z)
		else:
			st["a"] = Vector2(p.x, p.z)
			st["face"] = (model_basis_inv * e.global_basis.orthonormalized()).get_euler().y
		found[key] = st
	if found.is_empty():
		# only the light caravel's model has no markers of its own (a boat with no deck crew has none either)
		return STATIONS if String(ship.get("type_id")) == "lightCaravel" else []
	var list := found.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.n < b.n)
	return list


## Man the ship. `s` is the player's Ship, or for NPC ships any object with type_id, tiller, whipstaff, beam,
## rowing and stamina. `o` picks the outfits (see `opts`); the player's ship takes the defaults.
## gently (Stage 2.25): one man a frame, unseen until all of them are there; await it. (A strange ship's whole crew at once was felt as she came near.)
func setup(s: Object, o := {}, gently := false) -> void:
	ship = s
	if gently:
		visible = false
		set_process(false)
	opts = o
	var model := get_parent() as Node3D
	_read_deck_profile(model)
	space = DeckSpace.of(String(ship.get("type_id")), ShipGuns.on(model), ShipGear.stands(model))
	# captain at the helm
	var stand := model.find_child("HelmStand", true, false) as Node3D
	var pos := Vector3(0, TOLDA_DECK, 7.4)
	if stand:
		pos = _model_pos(stand)
	_stand_home = pos
	var room := model.find_child("HelmRoom", true, false) as Node3D
	_helm_room = room.position.x if room else -1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502 + hash(String(ship.get("type_id"))) % 1000 + int(opts.get("seed", 0))
	# (Stage 1.83) who they are: opts.region (scripts/regions.gd), the captain's role and the hands' (Clothing.look)
	var region: String = opts.get("region", "iberia")
	var hand := func(role := "sailor") -> Dictionary: return Clothing.look(region, "man", opts.get("sailor", role), rng)      # (Stage 2.22: dressed for what they do aboard)
	var armed := int(World.ships.get(String(ship.get("type_id")), {}).get("cannons", 0)) > 0
	captain = _spawn(Clothing.look_of_captain() if opts.is_empty() else Clothing.look(region, "man", opts.get("captain", "shipmaster"), rng))
	captain.node.position = pos
	_grip = model.find_child("TillerGrip", true, false) as Node3D
	# sailors at their stations
	CharacterRig.randomize_face(captain, rng, "calm" if opts.is_empty() else "")
	if opts.get("parrot", false):
		# the corsair captain's parrot, on his right shoulder
		var pb := CharacterRig.attach(captain, "Parrot", "Torso", Vector3(0.165, 0.345, 0.0), Vector3(0, -0.2, 0))
		parrot = {"body": pb, "head": pb.find_child("Parrot_Head", true, false), "wl": pb.find_child("Parrot_WingL", true, false),
			"wr": pb.find_child("Parrot_WingR", true, false), "look": 0.0, "look_t": 0.0, "flap": 0.0, "flap_t": randf_range(3.0, 9.0)}
	# Stage 1.25: a one-man boat (the rowboat): no deck crew; the captain himself sits at the oars
	var solo := int(World.ships.get(String(ship.get("type_id")), {}).get("crew_max", 2)) <= 1
	_solo = solo
	if solo:
		captain.node.visible = false
	# the tubeboat (an easter egg): the captain rows from inside the red tube, so nobody is seen at all
	var hidden_rower := bool(World.ships.get(String(ship.get("type_id")), {}).get("crew_hidden", false))
	_tube = model.find_child("Tube", true, false) as Node3D
	for st: Dictionary in ([] if solo else _read_stations(model)):
		if not st.has("a"):
			continue
		if gently: await get_tree().process_frame
		var station := {"job": st.job, "a": st.a, "b": st.get("b", st.a), "a0": st.a, "b0": st.get("b", st.a), "face": st.get("face", 0.0), "who": null}
		stations.append(station)
		var m := _spawn(hand.call(Clothing.hand(sailors.size(), armed)))
		m["offset"] = rng.randf() * 40.0                  # each sailor's own place in the work rhythm
		CharacterRig.set_gait(m, ["swagger", "swagger", "easy", "brisk", "stroll", "weary"][rng.randi() % 6], rng)      # (Stage 1.92)
		m["wphase"] = 0.0                                  # stride phase, advanced by distance walked
		m["dir"] = 1.0
		m["props"] = {}
		CharacterRig.randomize_face(m, rng)
		_take_station(m, station)
		m["node"].rotation.y = m.yaw
		m["work_t"] = rng.randf_range(10.0, WORK_MAX)      # first change of task comes at a different time for each
		m["rank"] = rng.randf()                            # who stays aboard when the crew is short (lowest first)
		sailors.append(m)
	# a rower on every bench, hands on the loom of his oar
	var seats: Array = model.find_children("Rower_*", "", true, false) if opts.get("rowers", true) else []
	var alike := {}                                        # (Stage 2.20: the oarsmen of a big galley are dressed in so many ways: scripts/oarsmen.gd)
	for seat: Node3D in seats:
		if gently: await get_tree().process_frame
		var tag := String(seat.name).substr(6)            # "L_3"
		var oar := model.find_child("Oar_" + tag, true, false) as Node3D
		if oar == null:
			continue
		var ghost := solo and (not tag.begins_with("L") or hidden_rower)
		var look_no := rowers.size() / 2 % Oarsmen.LOOKS * 2 + (1 if tag.begins_with("L") else 0)
		if Oarsmen.wanted(seats.size()) and not alike.has(look_no): alike[look_no] = hand.call("rower")
		var m := _spawn(Clothing.look_of_captain() if solo and not ghost and opts.is_empty() else ((alike[look_no] as Dictionary).duplicate(true) if alike.has(look_no) else hand.call("rower")))
		m["look_no"] = look_no
		m["ghost"] = ghost                                 # pulls the other oar of a one-man boat, unseen
		m["job"] = "row"
		m["oar"] = oar
		m["grip"] = oar.find_child("OarGrip_" + tag, true, false)
		m["oar_rest"] = oar.rotation
		var gp: Vector3 = (m.grip as Node3D).position if m.grip else Vector3(-1.5, 0.6, 0)
		m["level"] = atan2(gp.y, -gp.x) + 0.05           # lift that brings the loom level, blade clear of the water
		m["side"] = -1.0 if tag.begins_with("L") else 1.0
		# (Stage 1.70) where the blade's tip is, and how far the oar must be dipped from its rest to bury the blade:
		# on some hulls the oars rest with their blades above the water and never touched it
		m["tip"] = _oar_tip(oar, gp)
		var tip_m := _model_pos_of(oar, m.tip)
		var piv := _model_pos(oar)
		var horiz := maxf(0.5, Vector2(tip_m.x - piv.x, tip_m.z - piv.z).length())
		m["dip"] = clampf(atan2(tip_m.y - BLADE_DEPTH, horiz), 0.0, 0.45)
		m["swing"] = 0.36 * minf(1.0, 1.25 / maxf(0.5, Vector2(gp.x, gp.z).length()))      # (Stage 2.20: the longer the loom, the less it is swung: his arms are no longer for that)
		m["phase"] = rng.randf() * TAU
		m["node"].position = _model_pos(seat)
		m["paddle"] = oar.find_child("Paddle_" + tag, true, false)      # (Stage 2.10) a canoe's people have paddles, and look where they are going
		if m.paddle:
			m["tip"] = (m.paddle as Node3D).position
			m["hand"] = oar.position
			m["to"] = Vector3(0, 1, 0)
		m["node"].rotation.y = 0.0 if m.paddle else PI     # rowers face aft
		CharacterRig.randomize_face(m, rng)
		m["rank"] = rng.randf()
		_body(m, 0.24, 0.0)
		rowers.append(m)
	if not rowers.is_empty() and not rowers[0].paddle:
		oar_bank = OarBank.gather(model)
		if Oarsmen.wanted(rowers.size()):
			oarsmen = Oarsmen.new()
			oarsmen.name = "Oarsmen"
			oarsmen.crew = self
			add_child(oarsmen)
	# Stage 1.80: everybody in a place of his own
	_body(captain, BodySpace.R, 0.0)
	_gather()
	_place_stations()
	for m: Dictionary in sailors:
		m.a = m.station.a
		m.b = m.station.b
		m.node.position = Vector3(m.a.x, 0.0, m.a.y)
		_body(m, BodySpace.R, 1.0)
	if gently: await get_tree().process_frame
	if not solo:
		aloft = Aloft.new()
		aloft.name = "Aloft"
		add_child(aloft)
		aloft.setup(self)
		if aloft.men.is_empty():
			aloft.queue_free()
			aloft = null
	if opts.is_empty() and not solo:
		walk = DeckWalk.new(self)
		rigging = SailWork.new(self)
		sign_mate()
		Game.officers_changed.connect(sign_mate)
	_settle(0.0)
	if gently:
		visible = true
		set_process(true)


## Stage 2.87: her guns, or something else on her deck, have been changed while they are aboard: where they can go now, and every man's place of work looked out afresh. (They had kept the
## places they were given on her bare deck, and some of those were now under a gun: they walked against it as long as the ship was at sea.)
func lay_out() -> void:
	var model := get_parent() as Node3D
	var now := DeckSpace.of(String(ship.get("type_id")), ShipGuns.on(model), ShipGear.stands(model))
	if is_same(now, space): return
	space = now
	if _solo: return
	_helm.clear()
	_gather()
	for st: Dictionary in stations:
		if not st.has("a0"): continue
		st.a = st.a0
		st.b = st.b0
	_place_stations()
	if aloft: aloft.find_feet()
	if rigging: rigging.forget()
	for m: Dictionary in sailors:
		if m.has("fight") or m.get("station") == null: continue
		for k: String in ["leg", "post_path", "next_station", "un", "held_at"]: m.erase(k)
		for st: Dictionary in stations: if is_same(st.who, m) and not is_same(st, m.station): st.who = null
		m.path = []
		_take_station(m, m.station)
		m.bp = m.a
		m.node.position = Vector3(m.a.x, space.height(m.a, deck_height(m.a.y)), m.a.y)


## Show as many of the people aboard as the ship's crew can fill: with half her complement, half the sailors and
## half the rowers (on benches picked at random along the ship). The captain is always aboard; a small ship
## (FULL_DECK people or fewer) always shows everyone.
func set_manning(frac: float) -> void:
	manning = clampf(frac, 0.0, 1.0)
	hands = roundi(manning * float(World.ships.get(String(ship.get("type_id")), {}).get("crew_max", 1)))
	var own: Array = sailors.filter(func(m: Dictionary) -> bool: return not m.has("extra"))
	var total := 1 + own.size() + rowers.size()
	var keep_s := own.size()
	var keep_r := rowers.size()
	if total > FULL_DECK:
		var keep := clampi(roundi(total * manning), 1, total) - 1
		if to_quarters and manning > 0.0: keep = clampi(hands - 1, 0, total - 1)          # (in a fight, everybody there is)
		keep_r = mini(roundi(rowers.size() * (1.0 if to_quarters and manning > 0.0 else manning)), keep)
		keep_s = mini(keep - keep_r, own.size())
		keep_r = mini(keep - keep_s, rowers.size())
	elif not opts.is_empty() and manning > 0.0 and hands < total:          # (Stage 2.42: a small ship shows whoever there is, but no more than that)
		keep_s = clampi(hands - 1, 0, own.size())
		keep_r = clampi(hands - 1 - keep_s, 0, rowers.size())
	for m: Dictionary in sailors: if m.has("kit"): (m.kit.root as Node3D).visible = manning > 0.0
	for m: Dictionary in extra:
		m.aboard = manning > 0.0 and float(m.come) <= 0.0
		(m.node as Node3D).visible = m.aboard
	for group: Array in [[own, keep_s], [rowers, keep_r]]:
		var list: Array = (group[0] as Array).duplicate()
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.rank) < float(b.rank))
		for k in list.size():
			var m: Dictionary = list[k]
			var was: bool = m.get("aboard", true)
			m.aboard = k < int(group[1]) or m.get("ghost", false)
			if m.aboard and not was and m.has("station") and m.station and not is_same(m.station.who, m):
				# back on deck: his own post again, or another if someone has taken it
				var post: Dictionary = m.station
				if post.who != null:
					for st: Dictionary in stations:
						if st.who == null: post = st
				_take_station(m, post)
				m.bp = post.a
			if not m.aboard and m.has("sw"): rigging.release(m)
			(m.node as Node3D).visible = m.aboard and not m.get("ghost", false)
			if not m.aboard and m.has("station"):
				for st: Dictionary in stations:
					if is_same(st.who, m): st.who = null


## Stage 2.14: a fight, or the end of one: all hands on deck, or below again.
var to_quarters := false
func quarters(on: bool) -> void:
	if on == to_quarters or _solo: return
	if on and rigging: rigging.release_all()
	to_quarters = on
	if not on:                              # (a cheer first; then they go below)
		cheer_t = 2.8 if muster and manning > 0.0 else 0.0
		if cheer_t <= 0.0 and muster: muster.call_up(false)
		set_manning(manning)
		return
	cheer_t = 0.0
	stood_by = false
	if muster == null: _make_muster()
	set_manning(manning)
	var guns := ShipGuns.on(get_parent())
	if guns: _give_room(guns)
	muster.call_up(true)


## Whole people for these places (Muster.places), coming up at the nearest of `doors`. Those already up move over.
## at_once (Stage 2.20): make no more of them than bring them to so many now; call more_extra() for the others.
func call_extra(spots: Array, doors: Array, at_once := 999) -> void:
	while extra.size() > spots.size(): _lose(extra.back())
	for i in spots.size():
		var s: Dictionary = spots[i]
		var st := {"job": "arms", "a": s.at, "b": s.at, "face": s.yaw, "who": null}
		if i < extra.size():
			BattleStations.drop(extra[i])
			extra[i].fight = s
			var m: Dictionary = extra[i]
			m.leaving = false
			if (m.station.a as Vector2).distance_to(s.at) > 0.1:
				stations.erase(m.station)
				stations.append(st)
				if not _walk_to(m, st): _take_station(m, st)
			continue
		if i >= at_once: return
		_call_one(i, s, st, doors)


## The next few of them (spots as given to call_extra).
func more_extra(spots: Array, doors: Array, n: int) -> void:
	for i in range(extra.size(), mini(spots.size(), extra.size() + n)):
		_call_one(i, spots[i], {"job": "arms", "a": spots[i].at, "b": spots[i].at, "face": spots[i].yaw, "who": null}, doors)


func _call_one(i: int, s: Dictionary, st: Dictionary, doors: Array) -> void:
	doors.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(s.at) < b.distance_squared_to(s.at))
	var from: Vector2 = doors[0]
	for d: Vector2 in doors:
		if not space.way(d, s.at, [], _benches + _helm).is_empty():
			from = d
			break
	var rng := RandomNumberGenerator.new()
	rng.seed = 214 + i * 7 + int(opts.get("seed", 0))
	var trade := _trade_of(i, s)
	var k := spare.find_custom(func(q: Array) -> bool: return q[0] == trade)
	var m: Dictionary = (spare.pop_at(k) as Array)[1] if k >= 0 else _dress_one(trade, rng)
	m.merge({"offset": rng.randf() * 40.0, "wphase": 0.0, "dir": 1.0, "props": {}, "work_t": INF, "rank": 2.0 + i, "extra": true, "arms": i, "from": from, "fight": s, "come": 0.35 * i, "leaving": false}, true)
	stations.append(st)
	_take_station(m, st)
	m.node.position = Vector3(from.x, space.height(from, deck_height(from.y)), from.y)
	_body(m, BodySpace.R, 0.0)
	Muster.stand_to(m, i + 1 if s.get("low", false) and i % 3 == 1 else i, 0.0)
	m.arms = i + 1 if s.get("low", false) and i % 3 == 1 else i
	if s.job == "boatswain": m.arms = 0
	m.weapon = Muster.give_arms(m, m.arms) if s.job in ["arms", "boatswain"] else null
	m.aboard = false                       # (till it is his turn to come up)
	(m.node as Node3D).visible = false
	sailors.append(m)
	extra.append(m)


## What the i-th of them is, by his post.
func _trade_of(i: int, s: Dictionary) -> String:
	return opts.get("sailor", "sailor" if s.job == "arms" and i % 3 == 2 else Clothing.AT_QUARTERS.get(s.job, "sailor"))


func _dress_one(trade: String, rng: RandomNumberGenerator) -> Dictionary:
	var m := _spawn(Clothing.look(opts.get("region", "iberia"), "man", trade, rng))
	CharacterRig.set_gait(m, "brisk", rng)
	CharacterRig.randomize_face(m, rng)
	(m.node as Node3D).visible = false
	return m


## Stage 2.25: those who will come up in a fight, dressed beforehand: [trade, man], below and out of sight.
var spare: Array = []

## One more of them for these posts. True when they are all there.
func dress_spare(for_posts: Array) -> bool:
	var have := {}
	for q: Array in spare: have[q[0]] = int(have.get(q[0], 0)) + 1
	for i in for_posts.size():
		var trade := _trade_of(i, for_posts[i])
		if int(have.get(trade, 0)) > 0:
			have[trade] -= 1
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 214 + (i + spare.size() * 31) * 7
		spare.append([trade, _dress_one(trade, rng)])
		return false
	return true


var _by_t := 0.0
var planning := false                     # the places are being worked out as they will be in a fight
var stood_by := false                     # everything is ready for a fight
## Called in every quiet frame (scripts/ship.gd), and over and over behind the loading screen (`now`): a little of what a fight will need is done.
func stand_by(delta: float, now := false) -> bool:
	if to_quarters or _solo or ship == null or manning <= 0.0: return true
	_by_t -= delta
	if _by_t > 0.0 and not now: return stood_by
	_by_t = 1.5 if stood_by else 0.12
	if muster == null: _make_muster()
	var guns := ShipGuns.on(get_parent())
	if guns and not stood_by: _give_room(guns)
	planning = true
	stood_by = muster.stand_by()
	planning = false
	return stood_by


func _give_room(guns: ShipGuns) -> void:
	var k := "%s %d" % [guns._sig, stations.size()]
	if k == _room_for: return
	_room_for = k
	guns.give_room(stations.filter(func(s: Dictionary) -> bool: return s.job in Muster.KEEP).map(func(s: Dictionary) -> Vector2: return s.a))


var _room_for := ""


func _make_muster() -> void:
	muster = Muster.new()
	muster.name = "Muster"
	muster.crew = self
	muster.whole = opts.is_empty()
	muster.region = opts.get("region", "iberia")
	add_child(muster)


func dismiss_extra() -> void:
	for m: Dictionary in extra: m.leaving = true
	for m: Dictionary in sailors:
		if m.has("fight") and not m.has("extra"): _stand_down(m)


## Stage 2.16: one of the sailors leaves what he does in quiet weather for his place in a fight ..
func man_post(m: Dictionary, post: Dictionary) -> void:
	if m.mode == "walk": m.station = m.next_station
	m.quiet = m.station
	m.fight = post
	m.bw = 0.0
	if post.job == "boatswain":
		Muster.stand_to(m, 0, 0.0)
		m.weapon = Muster.give_arms(m, 0)
	var st := {"job": "arms", "a": post.at, "b": post.at, "face": post.yaw, "who": null}
	stations.append(st)
	if not _walk_to(m, st):
		m.bp = post.at
		_take_station(m, st)


## .. and goes back to it.
func _stand_down(m: Dictionary) -> void:
	BattleStations.drop(m)
	if m.get("weapon") != null: (m.weapon as Node).queue_free()
	m.erase("weapon")
	m.erase("fight")
	m.erase("run")
	m.bw = 1.0
	var was: Dictionary = m.next_station if m.mode == "walk" else m.station
	if not _walk_to(m, m.quiet):
		m.bp = m.quiet.a
		_take_station(m, m.quiet)
	stations.erase(was)
	m.erase("quiet")


func _lose(m: Dictionary) -> void:
	extra.erase(m)
	sailors.erase(m)
	BattleStations.drop(m)
	stations.erase(m.station)
	if m.has("next_station"): stations.erase(m.next_station)
	(m.node as Node).queue_free()


## Coming up, standing to, going below.
func _animate_extra(m: Dictionary, delta: float) -> void:
	if m.mode == "walk":
		if (m.path as Array).is_empty() or _follow_run(m, delta):
			if m.get("leaving", false):
				_lose(m)
				return
			m.bp = m.next_station.a
			_take_station(m, m.next_station)
		return
	if m.get("leaving", false):
		BattleStations.drop(m)
		var st := {"job": "arms", "a": m.from, "b": m.from, "face": 0.0, "who": null}
		stations.erase(m.station)
		if _walk_to(m, st): stations.append(st)
		else: _lose(m)
		return
	if _near: BattleStations.act(self, m, delta)
	if m.has("kit"): (m.kit.root as Node3D).visible = _near and manning > 0.0


func _follow_run(m: Dictionary, delta: float) -> bool:
	# (he has been told where to go: he runs straight there, and nobody shoves him off his place)
	var left := Muster.RUN * delta
	while left > 0.0 and not (m.path as Array).is_empty():
		var to: Vector2 = m.path[0]
		var d := (m.bp as Vector2).distance_to(to)
		if d > 0.001: m.node.rotation.y = lerp_angle(m.node.rotation.y, atan2(-(to.x - m.bp.x), -(to.y - m.bp.y)), minf(1.0, delta * 8.0))
		var go := minf(d, left)
		m.bp = (m.bp as Vector2).move_toward(to, go)
		_stride(m, go, Muster.RUN)
		left -= go
		if d <= go + 0.0001: m.path.pop_front()
	CharacterRig.walk_pose(m, float(m.wphase), float(m.get("gait_amt", 1.0)), _t + float(m.offset), true)
	return (m.path as Array).is_empty()


func _spawn(look: Dictionary) -> Dictionary:
	var m := CharacterRig.spawn(look)
	add_child(m.node)
	CharacterRig.shadows(m, true)
	return m


## (Stage 2.20) A man some way off casts the shadow of his coat, his legs and his hat, not of every piece he has on: half of what he costs to draw is his shadow.
const FULL_SHADOW := 14.0
func _shadow_of(m: Dictionary, eye: Vector3) -> void:
	var near: bool = (m.node as Node3D).position.distance_squared_to(eye) < FULL_SHADOW * FULL_SHADOW
	if m.get("shadow", true) == near: return
	m["shadow"] = near
	if near: CharacterRig.shadows(m, true)
	else:
		var coat := "skin"
		for s: String in ["shirt", "body", "over"]: if m.meshes.has(s): coat = s
		for s: String in m.meshes: if s != coat and s != "legs": (m.meshes[s] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The captain has changed his clothes: whoever stands for him aboard wears the new ones.
func redress() -> void:
	if not opts.is_empty(): return
	for m: Dictionary in [pov()] + ([] if _solo else [captain]):
		m.look.wear = Game.clothes.duplicate(true)
		CharacterRig._dress(m)
		CharacterRig.shadows(m, true)
		if pov_hidden and is_same(m, pov()): CharacterRig.headless(m, true)


## Stage 1.28: the captain's own eyes, for the first-person view: the person who is the captain (on a one-man boat,
## the man at the oars). Hidden while we look out through them.
var pov_hidden := false
var oars_in := false             # Stage 1.31: oars run in alongside the hull (a galley laid alongside to board)
var _solo := false

func pov() -> Dictionary:
	if _solo:
		for m in rowers:
			if not m.get("ghost", false):
				return m
	return captain


func eye_position() -> Vector3:
	var m := pov()
	var head := (m.parts as Dictionary).get("Head") as Node3D if m.has("parts") else null
	var model := get_parent() as Node3D
	if head:
		return head.global_position + model.global_basis.orthonormalized() * Vector3(0.0, 0.12, 0.0) - (m.node as Node3D).global_basis.z.normalized() * 0.11          # (Stage 2.84: his eyes, not the middle of his head: he sees the rest of himself now)
	return (m.node as Node3D).global_position + model.global_basis.orthonormalized() * Vector3(0.0, 1.6, 0.0)


func hide_pov(on: bool) -> void:
	if on == pov_hidden:
		return
	var m := pov()
	pov_hidden = on
	CharacterRig.headless(m, on)                             # (Stage 2.84: he had been out of sight altogether)


func _process(delta: float) -> void:
	if ship == null:
		return
	_t += delta
	for m: Dictionary in extra.duplicate():
		if m.aboard: continue
		if m.leaving:
			_lose(m)
			continue
		if manning > 0.0: m.come = float(m.come) - delta
		if float(m.come) <= 0.0:
			m.aboard = manning > 0.0
			(m.node as Node3D).visible = m.aboard
			if not m.aboard: continue
			var post: Dictionary = m.station
			m.bp = m.from
			if not _walk_to(m, post): m.bp = post.a
	if cheer_t > 0.0:
		cheer_t -= delta
		if cheer_t <= 0.0 and not to_quarters and muster: muster.call_up(false)
	duck_t = maxf(0.0, duck_t - delta)
	if to_quarters:
		var guns := ShipGuns.on(get_parent())
		if guns and guns.fired_t < 0.12: duck_t = maxf(duck_t, 0.8)
		var hp = ship.get("hp")
		if hp != null:
			if _hp >= 0.0 and float(hp) < _hp - 0.8: duck_t = 1.2
			_hp = float(hp)
	_solid_things()
	_animate_captain(delta)
	if ship == null: return
	_gather()
	if aloft: aloft.update(delta, _near)
	if not parrot.is_empty():
		_animate_parrot(delta)
	CharacterRig.face_update(captain, delta, _t)
	_hold_arms(captain, "" if walk and walk.on else _held_helm())
	CharacterRig.cloth_update(captain)
	if not mate.is_empty():
		CharacterRig.face_update(mate, delta, _t + 7.0)
		_hold_arms(mate, _held_helm() if walk and walk.on else "")
		CharacterRig.cloth_update(mate)
	if rigging: rigging.update(delta)
	for m: Dictionary in sailors.duplicate():
		if not m.get("aboard", true): continue
		if m.has("fight"): _animate_extra(m, delta)
		elif m.has("sw"): rigging.act(m, delta)
		else: _animate_sailor(m, delta)
	_settle(delta)
	for m in sailors:
		if not m.get("aboard", true): continue
		TownPoses.put_away(m)
		_hold_arms(m, m.get("busy", ""))
		CharacterRig.cloth_update(m)
		CharacterRig.face_update(m, delta, _t + float(m.offset), "happy" if cheer_t > 0.0 and m.has("fight") else ("stern" if m.job == "haul" or m.has("fight") else ""), m.has("fight") and (cheer_t > 0.0 or BattleStations.shouting(m)))
	if not rowers.is_empty():
		_animate_rowers(delta)


## All oars pull together to the stroke; between strokes (or with the oars not manned) they are held level, blades clear.
## Stage 1.70: the stroke the right way round -- the blade goes in toward the bow (the catch), is pulled aft through
## the water (the drive), then lifted and swung forward again. It had been pulled toward the bow under water and
## carried aft in the air: rowing astern while the boat went ahead. And the blades now go into the water on the drive
## (BLADE_DEPTH below the waterline), with a splash where each goes in and a little white water where it comes out.
const BLADE_DEPTH := -0.3
var _prev_c := 1.0


func _animate_rowers(delta: float) -> void:
	var rowing: bool = ship.get("rowing")
	var stamina: float = ship.get("stamina")
	if rowing:
		_row_phase += delta * lerpf(1.6, 2.6, stamina)
	var cc := cos(_row_phase)
	var catch_now := rowing and _prev_c >= 0.0 and cc < 0.0 and not oars_in
	var release_now := rowing and _prev_c < 0.0 and cc >= 0.0 and not oars_in
	_prev_c = cc
	if catch_now or release_now:
		_splash_blades(catch_now)
	if _tube:
		# the tube leans into every stroke, as the man inside it would
		var lean_t := (-0.16 * sin(_row_phase)) if rowing else 0.0
		_tube.rotation.x = lerpf(_tube.rotation.x, lean_t, minf(1.0, delta * 8.0))
	for m in rowers:
		var oar: Node3D = m.oar
		var rest: Vector3 = m.oar_rest
		var c := cos(_row_phase)
		var s := sin(_row_phase)
		var sweep := 0.0
		var lift: float = m.level                  # oars held level between spells at the oar
		var lean := 0.0
		if m.paddle:
			_paddle(m, delta, rowing, c, s)
			continue
		if oars_in:
			var stow := Vector3(0.0, rest.y - float(m.side) * PI * 0.5, float(m.level) - 0.05)
			oar.rotation = oar.rotation.lerp(stow, minf(1.0, delta * 2.5))
			if m.get("aboard", true) and (m.node as Node3D).visible:
				CharacterRig.sit_pose(m, _t + float(m.phase))
				CharacterRig.cloth_update(m)
			continue
		if not m.get("aboard", true):
			# an empty bench: its oar is held level, out of the stroke
			oar.rotation = oar.rotation.lerp(rest + Vector3(0.0, 0.0, lift), minf(1.0, delta * 10.0))
			continue
		if rowing:
			sweep = (s * 0.84 - 0.22) * float(m.swing)                        # blade forward (toward the bow) at the catch, aft through the drive
			# buried on the drive (dipped from rest far enough to wet the blade), lifted clear on the recovery
			lift = -float(m.get("dip", 0.0)) * clampf(-c * 3.0, 0.0, 1.0) if c < 0.0 else 0.16 * c
			lean = 0.25 * s                         # the rower leans forward to the catch, back on the pull
		var target := rest + Vector3(0.0, sweep * m.side, lift)
		oar.rotation = oar.rotation.lerp(target, minf(1.0, delta * 10.0))
		if m.get("plain", false): continue                    # (seen as a figure, who pulls by himself)
		CharacterRig.sit_pose(m, _t + float(m.phase))
		var P: Dictionary = m.parts
		if rowing:
			# (Stage 2.38) the whole man rows: out over his knees to the catch, back with the legs and the trunk, and the arms last, drawn in to the ribs
			var pull := clampf(-s, 0.0, 1.0)
			lean = (0.46 * s if s > 0.0 else 0.26 * s) * clampf(float(m.swing) / 0.38, 0.45, 1.0)
			var feet: Array = []
			for i in 2:
				var f: Transform3D = (P.Hips as Node3D).transform * (P["LegL" if i == 0 else "LegR"] as Node3D).transform * (P["ShinL" if i == 0 else "ShinR"] as Node3D).transform * (P["FootL" if i == 0 else "FootR"] as Node3D).transform
				feet.append(f)
			(P.Hips as Node3D).position += Vector3(0, 0.018 * absf(s), 0.075 * pull - 0.035 * maxf(s, 0.0))
			(P.Hips as Node3D).rotation.x = -lean * 0.30
			for i in 2: CharacterRig._reach(m, i, (feet[i] as Transform3D).origin, (feet[i] as Transform3D).basis.get_euler().x, 0.10)
			lean *= 0.78
		P.Torso.rotation = Vector3(0.05 - lean, 0, 0)
		P.Head.rotation = Vector3(lean * 0.75, 0.10 * sin(_t * 0.31 + float(m.phase)), 0)
		if m.grip:
			var g := _model_pos(m.grip)
			var axis := ((get_parent() as Node3D).global_basis.orthonormalized().inverse() * oar.global_basis.orthonormalized().x)
			var across: Vector3 = axis * 0.16 * float(m.side)
			# (never over his head or behind his shoulder: at the end of the pull he has it before his chest)
			var sh := _model_pos_of(P.Torso, (P.ArmL as Node3D).position * Vector3(0, 1, 1))
			# (Stage 2.68: by taking hold of it farther along, not by letting go of it)
			var near_ := sh.z + 0.19 - g.z
			if near_ > 0.0 and absf(axis.z) > 0.15: g += axis * clampf(near_ / axis.z, -0.45, 0.45)
			g.y = minf(g.y, sh.y + 0.10)
			var far := g + across * (1.0 if across.z > 0.0 else -1.0) - sh                 # (as far out over his knees as it takes to have it in both hands)
			var more := clampf((Vector2(far.y, far.z).length() - 0.47 * float(m.scale)) / (0.46 * float(m.scale)), 0.0, 0.75)
			if more > 0.0:
				P.Torso.rotation.x -= more
				P.Head.rotation.x += more * 0.7
			if _solo and rowers.size() == 2 and not m.ghost:                             # (Stage 2.38: a hand to each oar of his own boat)
				for o: Dictionary in rowers:
					var h := _model_pos(o.grip)
					h.z = maxf(h.z, sh.z + 0.19)
					_grasp(m, "R" if float(o.side) < 0.0 else "L", h, (get_parent() as Node3D).global_basis.orthonormalized().inverse() * (o.oar as Node3D).global_basis.orthonormalized().x, 0.030, 1.4)
			else:
				_grasp(m, "L", g + across, axis, 0.036, 1.4)
				_grasp(m, "R", g - across, axis, 0.036, 1.4)
			if rowing:                                    # (his wrists drop as the blade comes out and is turned, and straighten for the catch)
				var turn := clampf(c * 2.0, 0.0, 1.0) * smoothstep(1.0, -0.6, s)
				m.hands[4] = lerpf(0.05, -0.50, turn)
				m.hands[10] = m.hands[4]
		m["posed"] = true
		CharacterRig.cloth_update(m)
		CharacterRig.face_update(m, delta, _t + float(m.phase), "stern" if rowing else "")
	if oar_bank: oar_bank.update()
	if oarsmen: oarsmen.update(_row_phase, 1.0 if rowing and not oars_in else 0.0)


## Stage 2.10: a man (or a woman) with a paddle: the lower hand by the gunwale, the upper on the grip. The blade goes in ahead of him, comes aft past his hip,
## and is lifted out and swung forward again; between spells it lies across his knees. All of them dig together.
func _paddle(m: Dictionary, delta: float, rowing: bool, c: float, s: float) -> void:
	var oar: Node3D = m.oar
	oar.visible = m.get("aboard", true)
	if not oar.visible or not (m.node as Node3D).visible: return
	var side: float = m.side
	var hand: Vector3 = m.hand
	var to := Vector3(-side, 0.16, 0.10)                     # (the way the shaft points, from the lower hand to the grip)
	var lean := 0.0
	if rowing and not oars_in:
		var deep := clampf(-c * 3.0, 0.0, 1.0)
		hand += Vector3(side * 0.10 * (1.0 - deep), lerpf(0.10 + 0.20 * c, 0.0, deep), -s * 0.26)
		to = Vector3(-side * lerpf(0.55, 0.20, deep), 1.0, s * 0.38)
		lean = 0.10 + 0.16 * s
	else:
		hand += Vector3(-side * 0.16, 0.10, 0.02)
	var k := minf(1.0, delta * 9.0)
	oar.position = oar.position.lerp(hand, k)
	m.to = (m.to as Vector3).lerp(to.normalized(), k)
	var y := (m.to as Vector3).normalized()
	var z := (Vector3.BACK - y * y.z).normalized()
	oar.basis = Basis(y.cross(z), y, z)
	CharacterRig.sit_pose(m, _t + float(m.phase))
	var P: Dictionary = m.parts
	P.Torso.rotation = Vector3(0.03 - lean, -side * 0.16 * s if rowing else 0.0, 0)
	P.Head.rotation = Vector3(lean * 0.6, 0, 0)
	_grasp(m, "R" if side > 0.0 else "L", _model_pos_of(oar, Vector3.ZERO), oar.basis.y, 0.020, 0.6)
	_bend_arm(m, "L" if side > 0.0 else "R", _model_pos_of(oar, (m.grip as Node3D).position if m.grip else Vector3(0, 0.7, 0)))
	CharacterRig.cloth_update(m)
	CharacterRig.face_update(m, delta, _t + float(m.phase), "stern" if rowing else "")


## A hand brought to a point in the model's space, the elbow bent as far as it needs to be, down and back.
func _bend_arm(m: Dictionary, s: String, target: Vector3, how := "grip") -> void:
	CharacterRig.hand(m, s, how)
	var to := (m.parts["Arm" + s] as Node3D).get_parent() as Node3D
	Limbs.place(m, s, to.to_local((get_parent() as Node3D).to_global(target)), Vector3(-0.30 if s == "L" else 0.30, -1.0, 0.25))          # (Stage 2.46: his elbow outside of him)


## Stage 2.68: .. and closed round a bar there. along: the way it runs, in the model's space too.
func _grasp(m: Dictionary, s: String, target: Vector3, along: Vector3, r: float, prefer := 1.2) -> void:
	var x := (get_parent() as Node3D).global_transform
	CharacterRig.wrap(m, s, x * target, x.basis * along, r, prefer)


## The far end of an oar's blade, in the oar's own space: the corner of its meshes furthest out from the loom.
func _oar_tip(oar: Node3D, gp: Vector3) -> Vector3:
	var dir := -Vector3(gp.x, 0.0, gp.z).normalized() if Vector2(gp.x, gp.z).length() > 0.01 else Vector3(1, 0, 0)
	var best := dir * 2.0
	var bd := -INF
	var meshes: Array = oar.find_children("*", "MeshInstance3D", true, false)
	if oar is MeshInstance3D: meshes.append(oar)
	var inv := oar.global_transform.affine_inverse()
	for mi: MeshInstance3D in meshes:
		var xf := inv * mi.global_transform
		var ab := mi.get_aabb()
		for k in 8:
			var p := xf * ab.get_endpoint(k)
			if p.dot(dir) > bd:
				bd = p.dot(dir)
				best = p
	return best


## A point in some node's own space, in the ship model's space.
func _model_pos_of(n: Node3D, local: Vector3) -> Vector3:
	return (get_parent() as Node3D).to_local(n.to_global(local))


## Splashes where the blades of the manned oars go into the water (`entering`), or a little white water where they
## come out: one short burst of drops for the whole ship, from every blade at once.
static var _splash_mesh: Mesh
static var _splash_ramp: Gradient


func _splash_blades(entering: bool) -> void:
	var model := get_parent() as Node3D
	if model == null or not model.is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	if cam and cam.global_position.distance_to(model.global_position) > 450.0:
		return                                       # (too far off to see a splash)
	if _splash_mesh == null:
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		sm.radial_segments = 5
		sm.rings = 2
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		sm.material = mat
		_splash_mesh = sm
		_splash_ramp = Gradient.new()
		_splash_ramp.set_color(0, Color(1, 1, 1, 0.9))
		_splash_ramp.set_color(1, Color(0.85, 0.93, 1.0, 0.0))
	var pts := PackedVector3Array()
	var origin := model.global_position
	for m in rowers:
		if not m.get("aboard", true) and not m.get("ghost", false): continue
		var tip: Vector3 = (m.oar as Node3D).to_global(m.get("tip", Vector3(2, 0, 0)))
		pts.append(Vector3(tip.x - origin.x, World.wave_height(tip.x, tip.z) + 0.05, tip.z - origin.z))
	if pts.is_empty():
		return
	var p := CPUParticles3D.new()
	p.top_level = true
	p.local_coords = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = clampi(pts.size() * (4 if entering else 2), 4, 800)
	p.lifetime = 0.9 if entering else 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	p.emission_points = pts
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 1.6 if entering else 0.6
	p.initial_velocity_max = 3.2 if entering else 1.4
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	p.mesh = _splash_mesh
	p.color_ramp = _splash_ramp
	add_child(p)
	p.global_position = Vector3(origin.x, 0.0, origin.z)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)


## Aim a rigid arm (which hangs along -Y at rest) at a point given in the model's space.
func _aim_arm(m: Dictionary, part: String, target_model: Vector3) -> void:
	CharacterRig.hand(m, part.right(1), "oar")
	var arm: Node3D = m.parts[part]
	var parent: Node3D = arm.get_parent()
	var local_target := parent.to_local(get_parent().to_global(target_model)) - arm.position
	if local_target.length() < 0.01:
		return
	arm.basis = Basis(Quaternion(Vector3.DOWN, local_target.normalized()))


## Stage 2.43: her solid parts, for arms to stop at (Limbs). Only our own ship has them.
var _things: PhysicsDirectSpaceState3D
var _to_ship := Transform3D()
var _eye := Vector3.ZERO

func _solid_things() -> void:
	_things = null
	if not opts.is_empty() or _solo or not is_inside_tree() or not (get_parent() is Node3D): return
	if limbs == null:
		var lo := INF
		var hi := -INF
		for y: float in [deck_height(_stand_home.z), deck_height(0.0), deck_height(-float(ship.get("beam")))]:
			lo = minf(lo, y)
			hi = maxf(hi, y)
		limbs = Limbs.new()
		limbs.setup(get_parent(), String(ship.get("type_id")), lo - 0.3, hi + 2.3)
	limbs.guns(ShipGuns.on(get_parent()))
	_things = limbs.state()
	_to_ship = (get_parent() as Node3D).global_transform.affine_inverse()
	var cam := get_viewport().get_camera_3d()
	_eye = to_local(cam.global_position) if cam else Vector3.ZERO


func _held_helm() -> String: return "LR" if captain.get("at_helm", true) else ""


func _hold_arms(m: Dictionary, free := "") -> void:
	if _things == null or limbs.left <= 0 or m.get("is_far", false): return
	var n: Node3D = m.node
	if n.position.distance_squared_to(_eye) > Limbs.REACH * Limbs.REACH: return
	limbs.left -= 1
	var beside: Array = []
	for o: Dictionary in _bodies:
		if not is_same(o, m) and o.has("node") and (o.node as Node3D).position.distance_squared_to(n.position) < 1.0: beside.append(transform * (o.node as Node3D).position)
	Limbs.hold(m, _things, transform * n.transform, beside, free)


func _exit_tree() -> void:
	if limbs: limbs.free_all()
	limbs = null


## The captain at the helm; or wherever his feet have taken him, with somebody else at it (Stage 2.38).
func _animate_captain(delta: float) -> void:
	if walk and walk.on: walk.update(delta)
	else: _at_helm(captain, delta)
	if not mate.is_empty(): _animate_mate(delta)


## The best helmsman among the officers: by the captain's side, and at the helm when the captain has left it to him.
func _animate_mate(delta: float) -> void:
	var n: Node3D = mate.node
	n.visible = manning > 0.0
	if not n.visible: return
	if walk.on:
		_at_helm(mate, delta)
		return
	if _go_to_post(mate, mate.post, 0.06, 1.0, delta): pass
	else:
		n.rotation.y = lerp_angle(n.rotation.y, 0.25 * sin(_t * 0.11), minf(1.0, delta * 2.0))
		TownPoses.act(mate, "behind", _t)


## He is taken aboard, or another in his place, or nobody (Officers): on the deck by the helm, where there is room for him.
func sign_mate() -> void:
	if not opts.is_empty() or _solo: return
	var role := Officers.helm_role()
	var who: Dictionary = Officers.aboard(role) if role != "" else {}
	if not mate.is_empty():
		if not who.is_empty() and mate.id_ == who.id: return
		(mate.node as Node3D).queue_free()
		mate = {}
	if who.is_empty(): return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(who.seed)
	var m := _spawn(Clothing.look(String(who.region), "man", String(Officers.info(role).look), rng))
	CharacterRig.set_gait(m, "easy", rng)
	CharacterRig.randomize_face(m, rng)
	m.id_ = who.id
	m.wphase = 0.0
	var home := Vector2(_stand_home.x, _stand_home.z)
	var taken: Array = _helm.map(func(o: Dictionary) -> Vector2: return o.bp) + _benches.map(func(o: Dictionary) -> Vector2: return o.bp)
	for st: Dictionary in stations: taken.append(st.a)
	var best := home
	var bd := INF
	for want: int in [2, 1]:
		for j in range(-14, 15):
			for i in range(-14, 15):
				var c := space.cell_of(home) + Vector2i(i, j)
				if space.at_cell(c) < want: continue
				var q := space.point(c)
				if q.distance_to(home) < bd and q.distance_to(home) > 0.6 and _clear(q, taken, -0.04):
					bd = q.distance_to(home)
					best = q
		if bd < INF: break
	m.post = best
	(m.node as Node3D).position = Vector3(best.x, space.height(best, deck_height(best.y)), best.y)
	_body(m, BodySpace.R, 0.0)
	mate = m


## Whoever has the helm (the captain, or the officer he has given it to), at whatever she is steered with.
func _at_helm(m: Dictionary, delta: float) -> void:
	var breathe := sin(_t * 1.6) * 0.012
	var look := sin(_t * 0.35) * 0.45 + sin(_t * 0.9) * 0.1
	var tiller: Node3D = ship.get("tiller")
	var whip: Node3D = ship.get("whipstaff")
	var wheel_: Node3D = ship.get("wheel")
	var model := get_parent() as Node3D
	var node: Node3D = m.node
	var off_post := Vector2(_stand_home.x - node.position.x, _stand_home.z - node.position.z)
	if off_post.length() > (0.35 if whip or wheel_ else 1.7):                    # (Stage 2.38: he is coming to it from elsewhere on the deck)
		if not m.has("wphase"): m.wphase = 0.0
		m.at_helm = false
		_go_to_post(m, Vector2(_stand_home.x, _stand_home.z), 0.05, 1.3, delta)
		return
	m.at_helm = true
	if whip:
		# whipstaff: stand behind the lever and work it from side to side with both hands
		var top := _model_pos(whip) + (model.global_basis.orthonormalized().inverse() * whip.global_basis.orthonormalized()) * Vector3(0, 1.3, 0)
		var stand_w := Vector3(lerpf(_stand_home.x, top.x * 0.6, 0.5), _stand_home.y, _stand_home.z)
		node.position = node.position.lerp(stand_w, minf(1.0, delta * 3.0))
		node.rotation.y = lerp_angle(node.rotation.y, 0.0, minf(1.0, delta * 3.0))
		CharacterRig.pose(m, Vector3.ZERO, Vector3.ZERO, 0.05, -0.05, Vector3(-0.1 + breathe, 0, 0), Vector3(-0.05, look * 0.6, 0), 0.0, 0.0, 0.0, 0.0, 0.0)
		var up_ := (model.global_basis.orthonormalized().inverse() * whip.global_basis.orthonormalized()).y
		_grasp(m, "L", top + up_ * 0.07, up_, 0.030, 0.0)
		_grasp(m, "R", top - up_ * 0.08, up_, 0.030, 0.0)
		return
	var wheel: Node3D = ship.get("wheel")
	if wheel:
		# Stage 2.24: behind the wheel, hand over hand on its rim as it turns
		var hub := _model_pos(wheel)
		node.position = node.position.lerp(Vector3(_stand_home.x, _stand_home.y, minf(_stand_home.z, hub.z + 0.50 + 0.36)), minf(1.0, delta * 4.0))          # (Stage 2.68: within reach of it)
		node.rotation.y = lerp_angle(node.rotation.y, 0.0, minf(1.0, delta * 3.0))
		CharacterRig.stand_pose(m, _t, Vector3(0.7, 0, 0.1), Vector3(0.7, 0, -0.1), 0.5, 0.5, Vector3(-0.10 + breathe, 0, 0), Vector3(-0.04, look * 0.7, 0))
		for s: float in [-1.0, 1.0]:
			var a := fposmod(wheel.rotation.z + (0.0 if s < 0.0 else 0.39), 0.785) - 0.39          # (he takes the next spoke when one has gone too far round)
			var q := (0.95 if s < 0.0 else -0.95) + a
			_grasp(m, "L" if s < 0.0 else "R", hub + Vector3(-sin(q) * 0.72, cos(q) * 0.72, 0.50), Vector3(-cos(q), -sin(q), 0), 0.028, 0.5)
		return
	if tiller == null:
		CharacterRig.pose(m, Vector3(0.1, 0, 0.1), Vector3(0.1, 0, -0.1), 0.0, 0.0, Vector3(breathe, 0, 0), Vector3(0, look, 0))
		return
	# the helmsman stands beside the tiller's end and steps sideways as it swings
	var end_local := Vector3(0.0, -0.18, -2.55)
	if _grip:
		end_local = _grip.position
	var grip_end := model.to_local(tiller.to_global(end_local))
	var grip_mid := model.to_local(tiller.to_global(end_local + Vector3(0.0, 0.03, 0.24)))
	# stand on the inboard side of the tiller so the helmsman stays on deck when it is hard over
	var side := -1.0 if grip_end.x > 0.15 else 1.0
	m["side"] = lerpf(m.get("side", side), side, minf(1.0, delta * 2.0))
	var stand := grip_end + Vector3(0.47 * m.side, 0.0, 0.26)
	var half := clampf(ship.get("beam") * 0.25, 0.6, 1.25)
	if _stand_home.x > 0.05 and _stand_home.x < 0.4: half = _stand_home.x + 0.05         # (Stage 2.02: a narrow stern under an awning: he keeps his head clear of its side)
	if _helm_room >= 0.0: half = _helm_room                                             # (Stage 2.10: a canoe is no wider than this where he stands)
	stand.x = clampf(stand.x, -half, half)
	if space.at(Vector2(stand.x, stand.z)) == 0:
		var on := space.nearest(Vector2(stand.x, stand.z), 1, 0.5)
		stand.x = on.x
		stand.z = on.y
	stand.y = deck_height(stand.z)
	# he steps across at a walking pace (not a sprint) and only once the tiller has moved a little way from him;
	# his legs keep time with the ground covered
	var off := Vector2(stand.x - node.position.x, stand.z - node.position.z)
	var moving: bool = m.get("stepping", false)
	if off.length() > 0.12:
		moving = true
	elif off.length() < 0.02:
		moving = false
	m.stepping = moving
	var moved := 0.0
	if moving:
		var go := minf(off.length(), 0.9 * delta)
		var d := off.normalized() * go
		node.position.x += d.x
		node.position.z += d.y
		moved = go
	node.position.y = lerpf(node.position.y, stand.y, minf(1.0, delta * 8.0))
	# Stage 2.43: turned half toward it, both hands before him, and his eyes ahead (he had stood square to the bow, one arm behind his back)
	node.rotation.y = lerp_angle(node.rotation.y, 0.80 * float(m.side), minf(1.0, delta * 3.0))
	m["walk"] = float(m.get("walk", 0.0)) + CharacterRig.steps(m, moved, 0.45)
	m["stride_amt"] = lerpf(float(m.get("stride_amt", 0.0)), 1.0 if moving else 0.0, minf(1.0, delta * 6.0))
	CharacterRig.walk_pose(m, float(m.walk) if float(m.stride_amt) > 0.02 else 0.0, float(m.stride_amt), _t)
	m.parts.Torso.rotation += Vector3(-0.10, -0.12 * float(m.side), 0)
	m.parts.Head.rotation = Vector3(-0.02, -0.55 * float(m.side) + look * 0.7, 0)
	CharacterRig.arms(m, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0)
	var bar := grip_mid - grip_end
	_grasp(m, "R" if float(m.side) > 0.0 else "L", grip_end + bar * 0.15, bar, 0.034, 1.3)
	_grasp(m, "L" if float(m.side) > 0.0 else "R", grip_mid, bar, 0.034, 1.3)


## The parrot bobs, cocks its head this way and that in sudden jerks, and now and then flaps to keep its balance.
func _animate_parrot(delta: float) -> void:
	var P := parrot
	P.look_t = float(P.look_t) - delta
	if float(P.look_t) <= 0.0:
		P.look_t = randf_range(0.4, 2.2)
		P.look = randf_range(-1.1, 1.1)
		P.tilt = randf_range(-0.35, 0.35)
	var head: Node3D = P.head
	head.rotation.y = lerp_angle(head.rotation.y, float(P.look), minf(1.0, delta * 14.0))
	head.rotation.z = lerp_angle(head.rotation.z, float(P.get("tilt", 0.0)), minf(1.0, delta * 10.0))
	head.rotation.x = sin(_t * 3.1) * 0.08
	P.flap_t = float(P.flap_t) - delta
	if float(P.flap_t) <= 0.0:
		P.flap_t = randf_range(4.0, 11.0)
		P.flap = 1.2
	P.flap = maxf(0.0, float(P.flap) - delta)
	var beat := sin(_t * 28.0) * 0.9 * minf(1.0, float(P.flap)) if float(P.flap) > 0.0 else 0.0
	(P.wl as Node3D).rotation.z = -0.15 - maxf(0.0, beat) - (0.5 if float(P.flap) > 0.0 else 0.0)
	(P.wr as Node3D).rotation.z = 0.15 + maxf(0.0, beat) + (0.5 if float(P.flap) > 0.0 else 0.0)
	(P.body as Node3D).position.y = 0.355 + absf(sin(_t * 1.6)) * 0.006


## Sailors at work and changing tasks.
func _take_station(m: Dictionary, st: Dictionary) -> void:
	if m.has("station") and m.station and is_same(m.station.who, m):
		m.station.who = null
	st.who = m
	m.station = st
	m.job = st.job
	m.a = st.a
	m.b = st.b
	m.yaw = st.face
	m.dir = 1.0
	m.mode = "work"
	m.erase("leg")
	m.back = false
	m.held = 0.0
	m.bpush = 0.0
	m.rerouted = false


## Done with this task for now: go and take up another one that nobody is doing (or carry on, now and then).
func _change_task(m: Dictionary) -> void:
	m.work_t = randf_range(WORK_MIN, WORK_MAX)
	if to_quarters: return                    # (nobody wanders about in a fight)
	if randf() < 0.25:
		return
	var free: Array = []
	for st in stations:
		if st.who == null and not is_same(st, m.station):
			free.append(st)
	if free.is_empty():
		# every task is taken: trade places with a shipmate who is at work (both walk over)
		var mates: Array = []
		for o in sailors:
			if not is_same(o, m) and o.get("aboard", true) and o.get("mode", "work") == "work" and o.station and not o.has("sw"):
				mates.append(o)
		if mates.is_empty():
			return
		var o: Dictionary = mates[randi() % mates.size()]
		var mine: Dictionary = m.station
		var theirs: Dictionary = o.station
		if _way(o, mine.a).is_empty() or not _walk_to(m, theirs): return
		_walk_to(o, mine)
		o.work_t = randf_range(WORK_MIN, WORK_MAX)
		return
	free.shuffle()
	for st: Dictionary in free:
		if _walk_to(m, st): return


## Release the old station and walk to the new one, round the masts, the hatches and the people in between.
## False if he can't get there (a mast in the gangway, oarsmen on either side of it): then he stays where he is.
func _walk_to(m: Dictionary, st: Dictionary) -> bool:
	var w := _way(m, st.a)
	if w.is_empty(): return false
	m.path = w
	if m.station and is_same(m.station.who, m):
		m.station.who = null
	st.who = m                     # reserved on the way
	m.next_station = st
	m.mode = "walk"
	m.held = 0.0
	return true


## Stage 2.28: the drum beats while he is on his way to the halyards or the masthead, which are manned in a fight as at any time (Muster.KEEP): he runs
## like all the others, round those who have taken their places by now. (He strolled on, and through the plain hands of scripts/muster.gd, whom he did not
## see, for as long as half a minute.) Only where they stand so close that there is no way round does he push through. True when he is there.
var pushed := 0                   # (for the tests)

func _hurry(m: Dictionary, delta: float) -> bool:
	if (m.get("path", []) as Array).is_empty(): m.path = [m.next_station.a]
	if not _near or float(m.get("push_t", 0.0)) > 0.0:
		m.push_t = float(m.get("push_t", 0.0)) - delta
		return _follow_run(m, delta)
	var them: Array = muster.standing() if muster else []
	_follow(m, m.path, Muster.RUN, delta, them)
	CharacterRig.walk_pose(m, float(m.wphase), float(m.get("gait_amt", 1.0)), _t + float(m.offset), true)
	on_rungs(m)
	if float(m.held) > 0.25 and not (m.path as Array).is_empty():
		m.held_at = Vector2.INF
		m.held = 0.0
		var w: Array = space.way(m.bp, m.next_station.a, them + _bodies.filter(func(o: Dictionary) -> bool: return not is_same(o, m)), _benches + _helm) if not m.get("rerouted", false) else []
		m.rerouted = true
		if not w.is_empty(): m.path = w
		else:
			m.push_t = 0.4
			pushed += 1
			m.rerouted = false
	return (m.path as Array).is_empty()


## Walk along his path at a steady pace; returns true on arrival.
func _walk_path(m: Dictionary, delta: float) -> bool:
	if (m.get("path", []) as Array).is_empty(): m.path = [m.next_station.a]
	_follow(m, m.path, WALK_SPEED, delta)
	CharacterRig.walk_pose(m, float(m.wphase), float(m.get("gait_amt", 1.0)), _t + float(m.offset))
	on_rungs(m)
	return (m.path as Array).is_empty()


# ------------------------------------------------------------------ Stage 1.80: keeping clear of each other
# Everyone aboard has a body (see body_space.gd): sailors make way, the helmsman and the rowers stay where they are.
# Nobody is ever put anywhere but on the deck (deck_space.gd).

const NEAR := 70.0                # metres from the camera within which the crew mind each other
var space: DeckSpace
var limbs: Limbs                  # Stage 2.43: what the arms of our own crew may not go through
var _bodies: Array = []           # everyone aboard and in sight
var _fixed: Array = []            # of those, the ones who do not move: helmsman, rowers
var _near := true
var _benches: Array = []         # the rowers aboard
var _helm: Array = []            # where the helmsman may be as he goes from side to side with the tiller


func _body(m: Dictionary, r: float, w: float) -> void:
	m.br = r
	m.bw = w
	m.bp = Vector2(m.node.position.x, m.node.position.z)


## May he step from one place to another? On the deck, yes; off it never (but he may come back on, if ever he were).
func _on_deck(from: Vector2, to: Vector2, m: Dictionary) -> bool:
	if space.at(to) > 0: return true
	var goal: Vector2 = m.get("goal", from)
	var d := to.distance_to(goal)
	return space.at(from) == 0 and d < from.distance_to(goal)


func _way(m: Dictionary, to: Vector2, round_them := false) -> Array:
	var them: Array = []
	if round_them:
		them = _bodies.filter(func(o: Dictionary) -> bool: return not is_same(o, m) and float(o.bw) > 0.0)
	return space.way(m.bp, to, them, _benches + _helm)


## One frame's walking along `path` (the points he passes are taken off it). Returns the distance covered.
func _follow(m: Dictionary, path: Array, speed: float, delta: float, more: Array = []) -> float:
	var others: Array = _bodies + more if _near else []
	var from: Vector2 = m.bp
	if Unstuck.busy(m): return _get_free(m, path, delta, others)
	var goal: Vector2 = path[0]
	m.goal = goal
	# (Stage 2.87) a ladder: one at a time, face to it both ways, and slowly
	var rung := space.lane(from)
	if rung < 0 and _wait_for_ladder(m, path, delta, others): return 0.0
	if not space.bumps.is_empty() and space.bumps.has(space.cell_of(from)): speed *= 0.55
	if rung >= 0 and space.steep(rung): speed = minf(speed, WALK_SPEED * 1.5) * RUNGS
	var step := speed * delta
	var p := BodySpace.steer(m, goal, step, others, _on_deck)
	m.bp = p
	var went := from.distance_to(p)
	var near := 0.03 if path.size() == 1 or rung >= 0 or space.lane(goal) >= 0 else 0.12
	if p.distance_to(goal) <= near: path.pop_front()
	if went > 0.0001:
		var d := (p - from) / went
		if rung >= 0 and space.steep(rung) and space.height(from + d * 0.1, deck_height(from.y)) < space.height(from, deck_height(from.y)) - 0.03: d = -d
		m.node.rotation.y = lerp_angle(m.node.rotation.y, atan2(-d.x, -d.y), minf(1.0, delta * 5.0))
	_stride(m, went, went / maxf(delta, 0.001))
	# held up? (standing still, or going to and fro without getting nearer)
	var left := p.distance_to(goal)
	if m.get("held_at", Vector2.INF) != goal:
		m.held_at = goal
		m.held_d = left
		m.held = 0.0
	elif left < float(m.held_d) - 0.05:
		m.held_d = left
		m.held = 0.0
	else:
		m.held = float(m.get("held", 0.0)) + delta
	m.bpush = 0.12 if float(m.held) > 0.5 else 0.0
	m.gait_amt = move_toward(float(m.get("gait_amt", 1.0)), 1.0 if went > 0.15 * step else 0.0, delta * 4.0)          # (Stage 2.43: who doesn't get on stands; he doesn't hang in mid-stride)
	if Unstuck.watch(m, delta) and not path.is_empty() and not Unstuck.begin(m, path[0]): _put_down(m, path, others)
	return went


## Stage 2.87: somebody is on the ladder he is coming to: he stands back from the foot of it (or the head) till it is clear.
const RUNGS := 0.5                # of his pace, on a ladder (along the deck: he goes up half as fast again)
func _wait_for_ladder(m: Dictionary, path: Array, delta: float, others: Array) -> bool:
	if space.lanes.is_empty(): return false
	var p: Vector2 = m.bp
	var at := p
	var far := 0.0
	var to := -1
	var end := p
	for q: Vector2 in path:                            # (is there one within a few steps of him, on his way?)
		far += at.distance_to(q)
		at = q
		to = space.lane(q)
		end = q
		if to >= 0 or far > 1.6: break
	if to < 0 or p.distance_to(end) > 1.2 or not others.any(func(o: Dictionary) -> bool: return not is_same(o, m) and space.lane(o.bp) == to):
		m.ladder_t = maxf(0.0, float(m.get("ladder_t", 0.0)) - delta * 0.2)
		return false
	m.ladder_t = float(m.get("ladder_t", 0.0)) + delta
	if float(m.ladder_t) > 20.0: return false
	m.held = 0.0
	Unstuck.reset(m)
	# not in the way of whoever is coming off it
	var went := 0.0
	if p.distance_to(end) < 0.95:
		var off := (p - end).normalized() if p.distance_to(end) > 0.05 else Vector2(1, 0)
		for a: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var q := p + off.rotated(a) * 0.45 * delta
			if space.at(q) > 0 and space.at(p + off.rotated(a) * 0.2) > 0 and q.distance_to(end) >= p.distance_to(end) - 0.001:
				m.bp = q
				went = 0.45 * delta
				break
	var look := end - p
	m.node.rotation.y = lerp_angle(m.node.rotation.y, atan2(-look.x, -look.y), minf(1.0, delta * 3.0))
	_stride(m, -went, went / maxf(delta, 0.001))
	m.gait_amt = move_toward(float(m.get("gait_amt", 1.0)), 0.6 if went > 0.0 else 0.0, delta * 4.0)
	return true


## His hands on the ladder, and his feet going up it: after the walking pose.
func on_rungs(m: Dictionary, phase := INF) -> void:
	if space == null: return
	var p := Vector2(m.node.position.x, m.node.position.z)
	var k := space.lane(p)
	if k < 0 or not space.steep(k): return
	var l: Array = space.ladders[k]
	var y := space.height(p, deck_height(p.y))
	if y < minf(l[3], l[4]) + 0.08: return
	CharacterRig.rungs(m, float(m.wphase) if phase == INF else phase, clampf((maxf(l[3], l[4]) - y - 0.45) / 0.6, 0.0, 1.0))


## Stage 2.43: he has walked against something for three seconds: a step back, one aside, and a new way from there (Unstuck).
func _get_free(m: Dictionary, path: Array, delta: float, others: Array) -> float:
	var s: Dictionary = Unstuck.step(m, delta, others, _on_deck)
	var f: Vector2 = s.face
	m.node.rotation.y = lerp_angle(m.node.rotation.y, atan2(-f.x, -f.y), minf(1.0, delta * 6.0))
	_stride(m, s.went, absf(s.went) / maxf(delta, 0.001))
	m.gait_amt = move_toward(float(m.get("gait_amt", 1.0)), 0.75 if absf(s.went) > 0.0 else 0.0, delta * 4.0)
	m.bpush = 0.0
	if s.done and not path.is_empty():
		var to: Vector2 = path[-1]
		var w: Array = space.way(m.bp, to, others.filter(func(o: Dictionary) -> bool: return not is_same(o, m) and float(o.bw) > 0.0), _benches + _helm)
		if w.is_empty(): w = space.way(space.nearest(m.bp), to, [], _benches + _helm)
		if not w.is_empty():
			path.clear()
			path.append_array(w)
		m.held = 0.0
		m.held_at = Vector2.INF
	return absf(s.went)


## ... and that twice for nothing: he is put down where he was going.
func _put_down(m: Dictionary, path: Array, others: Array) -> void:
	var q: Vector2 = Unstuck.landing(m, path, others, func(at: Vector2) -> bool: return space.at(at) > 0)
	if q != Vector2.INF:
		m.bp = q
		m.was = q
		m.node.position = Vector3(q.x, space.height(q, deck_height(q.y)), q.y)
		path.clear()
	Unstuck.reset(m)
	m.held = 0.0
	m.held_at = Vector2.INF


## Stage 2.43: to the helm, or back to his place beside it, by way of the deck: the captain and the mate had gone straight there, through the guns and whatever else stood between.
## True while he is on his way.
func _go_to_post(m: Dictionary, to: Vector2, near: float, speed: float, delta: float) -> bool:
	m.bp = Vector2(m.node.position.x, m.node.position.z)
	if not m.has("br"): _body(m, BodySpace.R, 0.0)
	var path: Array = m.get("post_path", [])
	if (m.bp as Vector2).distance_to(to) <= near or space == null:
		m.post_path = []
		Unstuck.reset(m)
		return false
	if path.is_empty() or (m.get("post_to", Vector2.INF) as Vector2).distance_to(to) > 0.5:
		path = space.way(space.nearest(m.bp), space.nearest(to), [], [])
		if path.is_empty() or (path[-1] as Vector2).distance_to(to) > 0.05: path.append(to)
		m.post_path = path
		m.post_to = to
		m.held = 0.0
		m.held_at = Vector2.INF
	var last: bool = path.size() == 1 and (m.bp as Vector2).distance_to(to) < 0.8          # (the last step, to a place that is the helm's own)
	if last:
		var on: Vector2 = (m.bp as Vector2).move_toward(to, speed * delta)
		m.post_wait = float(m.get("post_wait", 0.0)) + delta if _bodies.any(func(o: Dictionary) -> bool: return not is_same(o, m) and (o.bp as Vector2).distance_to(on) < BodySpace.R * 1.8 and (o.bp as Vector2).distance_to(on) < (o.bp as Vector2).distance_to(m.bp)) else 0.0
		if float(m.post_wait) > 0.0 and float(m.post_wait) < 2.5: on = m.bp          # (whoever is still standing there is given time to go)
		var d: Vector2 = on - (m.bp as Vector2)
		if d.length() > 0.0001: m.node.rotation = Vector3(0, lerp_angle(m.node.rotation.y, atan2(-d.x, -d.y), minf(1.0, delta * 7.0)), 0)
		_stride(m, d.length(), speed)
		m.bp = on
		m.gait_amt = move_toward(float(m.get("gait_amt", 1.0)), 1.0 if d.length() > 0.0001 else 0.0, delta * 5.0)
	else: _follow(m, path, speed, delta)
	var p: Vector2 = m.bp
	m.node.position = Vector3(p.x, lerpf(m.node.position.y, space.height(p, deck_height(p.y)), minf(1.0, delta * 12.0)), p.y)
	CharacterRig.walk_pose(m, float(m.wphase), float(m.get("gait_amt", 1.0)), _t)
	return true


## He has been held up a while: try a way round; if someone stands in the only way, change places with him in the work
## (each takes up what the other was going to do), which always gets both of them on; else do something else.
func _held_up(m: Dictionary) -> void:
	var h: float = m.held
	if h > 1.2 and not m.get("rerouted", false):
		m.rerouted = true
		var w := _way(m, m.next_station.a, true)
		if not w.is_empty():
			m.path = w
			# (Stage 2.30: squarely in front of the gap first: between two benches there is no going through aslant)
			var square := space.point(space.cell_of(space.nearest(m.bp)))
			if square.distance_to(m.bp) > 0.04: m.path.push_front(square)
		m.held_at = Vector2.INF
		m.held = 0.6
		return
	if h < 2.2: return
	m.rerouted = false
	m.held = 0.0
	var goal: Vector2 = m.path[0] if not (m.path as Array).is_empty() else m.next_station.a
	var dir: Vector2 = (goal - (m.bp as Vector2)).normalized()
	var o: Dictionary = {}
	var od := 1.0
	for q: Dictionary in sailors:
		if is_same(q, m) or not q.get("aboard", true) or q.get("station") == null or q.has("sw"): continue
		var to: Vector2 = (q.bp as Vector2) - (m.bp as Vector2)
		if to.length() < od and to.dot(dir) > 0.0:
			od = to.length()
			o = q
	if not o.is_empty():
		var mine: Dictionary = m.next_station
		var theirs: Dictionary = o.next_station if o.mode == "walk" else o.station
		if is_same(theirs.who, o):
			theirs.who = null
			mine.who = null
			if not _walk_to(m, theirs): m.next_station = theirs
			if not _walk_to(o, mine): o.next_station = mine
			o.mode = "walk"
			theirs.who = m
			mine.who = o
			swaps += 1
			return
	for st: Dictionary in stations:
		if st.who == null and randf() < 0.5 and _walk_to(m, st): return

var swaps := 0                    # (for the tests)


## A man at a post he does not leave (hauling, coiling...), pushed off it by someone passing: he steps back when the way
## is clear. True while he is about it.
func _back_to_post(m: Dictionary, delta: float) -> bool:
	var home: Vector2 = m.a
	var d := (m.bp as Vector2).distance_to(home)
	m.give_way = float(m.get("give_way", 0.0)) - delta
	if d < (0.04 if m.get("back", false) else 0.2):
		m.back = false
		return false
	if float(m.give_way) > 0.0:
		if float(m.get("shoved", 0.0)) > 0.15 * delta:
			_stride(m, float(m.shoved), float(m.shoved) / maxf(delta, 0.001))
			CharacterRig.walk_pose(m, float(m.wphase), float(m.get("gait_amt", 1.0)), _t + float(m.offset))
			return true
		return false
	for o: Dictionary in _bodies:
		if not is_same(o, m) and (o.bp as Vector2).distance_to(home) < float(m.br) + float(o.br) + 0.05:
			m.back = false
			return false
	m.back = true
	var path: Array = [home]
	if space.along(m.bp, home) == 0 and d > 0.6: path = _way(m, home)
	if path.is_empty(): return false
	_follow(m, path, WALK_SPEED * 0.8, delta)
	CharacterRig.walk_pose(m, float(m.wphase), float(m.get("gait_amt", 1.0)), _t + float(m.offset))
	return true


## Before anyone moves: who is where.
func _gather() -> void:
	_bodies.clear()
	_fixed.clear()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_near = cam == null or cam.global_position.distance_to(global_position) < NEAR
	if not _solo:
		captain.bp = Vector2(captain.node.position.x, captain.node.position.z)
		if walk == null or not walk.aloft(): _fixed.append(captain)
		if not mate.is_empty():
			mate.bp = Vector2(mate.node.position.x, mate.node.position.z)
			_fixed.append(mate)
	for m: Dictionary in rowers:
		if m.get("aboard", true) and not m.get("ghost", false): _fixed.append(m)
	_benches = _fixed.filter(func(o: Dictionary) -> bool: return o.has("oar"))
	if aloft: _fixed.append_array(aloft.on_deck())
	_bodies.append_array(_fixed)
	# (Stage 1.83) from further off than that each is one simple figure; made one a frame as they draw away
	for m: Dictionary in ([captain] if mate.is_empty() else [captain, mate]) + (rowers if oarsmen == null else []) + sailors:
		if m.get("is_far", false) == _near and not m.get("ghost", false):
			CharacterRig.cloth_update(m)
			CharacterRig.set_far(m, not _near)
			if not _near: break
	var eye: Vector3 = to_local(cam.global_position) if cam else Vector3.ZERO
	for m: Dictionary in sailors:
		if not m.get("aboard", true): continue
		_bodies.append(m)
		_shadow_of(m, eye)
	for m: Dictionary in rowers: if not m.get("plain", false): _shadow_of(m, eye)


## After everyone has moved: those who touch are moved apart, and all are set down on the deck.
func _settle(delta: float) -> void:
	if _near:
		for m: Dictionary in sailors: m.was = m.bp
		BodySpace.relax(_bodies, delta, _on_deck)
	for m: Dictionary in sailors:
		if not m.get("aboard", true): continue
		var p: Vector2 = m.bp
		if _near:
			m.shoved = p.distance_to(m.was)
			if float(m.shoved) > 0.0005: m.give_way = 0.8
		var y := space.height(p, deck_height(p.y))
		var was_y: float = m.node.position.y
		if absf(y - was_y) < 1.0 and delta > 0.0: y = move_toward(was_y, y, 1.6 * delta)          # (Stage 2.87: up on to a thing, and down off it, by a step and not at a blow)
		m.node.position = Vector3(p.x, y, p.y)


## Posts moved, if need be, onto the deck and clear of the helmsman, the rowers and each other.
func _place_stations() -> void:
	var taken: Array = _fixed.map(func(o: Dictionary) -> Vector2: return o.bp)
	if not _solo:
		# (the helmsman goes from side to side with the tiller)
		var half := clampf(float(ship.get("beam")) * 0.25, 0.6, 1.25)
		if ship.get("whipstaff") or ship.get("wheel"): half = 0.45
		var zs: Array = [_stand_home.z]
		var tiller: Node3D = ship.get("tiller")
		if tiller and ship.get("whipstaff") == null:
			var z := (get_parent() as Node3D).to_local(tiller.to_global(_grip.position if _grip else Vector3(0.0, -0.18, -2.55))).z
			zs.append(z + 0.1)
		for z: float in zs:
			for x: float in [-half, -half * 0.5, 0.0, half * 0.5, half]:
				taken.append(Vector2(x, z))
				_helm.append({"bp": Vector2(x, z), "br": BodySpace.R})
		_helm_z = zs[-1]
	for st: Dictionary in stations:
		var moves: bool = (st.a as Vector2).distance_to(st.b) >= 0.3
		for k: String in ["a", "b"]:
			if k == "b" and not moves:
				st.b = st.a
				break
			var p: Vector2 = st[k]
			if space.at(p) > 0 and not space.by_ladder(p) and _clear(p, taken) and _can_get_to(p): continue
			var best := p
			var bd := 2.6
			var c := space.cell_of(p)
			for room: float in [0.04, -BodySpace.TUCK]:           # (Stage 2.30: in a canoe full of paddlers, closer to them if there is no other place)
				for j in range(-12, 13):
					for i in range(-12, 13):
						var q := c + Vector2i(i, j)
						var g := space.at_cell(q)
						if g == 0: continue
						var w := space.point(q)
						if space.by_ladder(w): continue
						var d := w.distance_to(p) + (0.3 if g == 1 else 0.0)
						if d < bd and _clear(w, taken, room) and _can_get_to(w):
							bd = d
							best = w
				if bd < 2.6: break
			st[k] = best
		taken.append(st.a)


## (Abaft the helmsman in a narrow stern, nobody could come or go.)
func _can_get_to(p: Vector2) -> bool:
	return _solo or p.y < _helm_z - 0.4 or not space.way(space.nearest(Vector2(0.0, _helm_z - 1.4)), p, [], _benches + _helm).is_empty()

var _helm_z := 0.0


func _clear(p: Vector2, taken: Array, room := 0.04) -> bool:
	for q: Vector2 in taken:
		if q.distance_to(p) < BodySpace.R * 2.0 + room: return false
	return true


func _stride(m: Dictionary, dist: float, speed: float) -> void:
	m.wphase = float(m.wphase) + CharacterRig.steps(m, dist, speed)


## Back and forth between a station's two ends (swabbing, carrying), paced by distance.
func _pace(m: Dictionary, delta: float, speed: float) -> float:
	var a: Vector2 = m.a
	var b: Vector2 = m.b
	if a.distance_to(b) < 0.3:
		m.gait_amt = 0.0
		return float(m.wphase)       # a station without a second end: work on the spot
	if (m.get("leg", []) as Array).is_empty() or float(m.get("held", 0.0)) > 1.5:
		# at the end, or someone is in the way and stays there: back the other way
		if m.has("leg"): m.dir = -float(m.dir)
		m.leg = _way(m, b if float(m.dir) > 0.0 else a)
		m.held = 0.0
		m.held_at = Vector2.INF
		if (m.leg as Array).is_empty():                    # (no way there: he stands to his work; he had walked on the spot)
			m.gait_amt = move_toward(float(m.get("gait_amt", 1.0)), 0.0, delta * 3.0)
			return float(m.wphase)
	_follow(m, m.leg, speed, delta)
	return float(m.wphase)


func _animate_sailor(m: Dictionary, delta: float) -> void:
	if m.get("mode", "work") == "walk":
		if to_quarters:
			if _hurry(m, delta): _take_station(m, m.next_station)
			return
		if _walk_path(m, delta):
			_take_station(m, m.next_station)
		elif float(m.held) > 1.2:
			_held_up(m)
		return
	if m.a == m.b and _back_to_post(m, delta):
		return
	m.work_t = float(m.get("work_t", WORK_MAX)) - delta
	if float(m.work_t) <= 0.0:
		_change_task(m)
		if m.mode == "walk":
			return
	# turn to face the work, at a natural rate
	var t: float = _t + float(m.offset)
	match m.job:
		"idle":
			m.node.rotation.y = lerp_angle(m.node.rotation.y, m.yaw, minf(1.0, delta * 3.0))
			CharacterRig.stand_pose(m, t, Vector3(0.1, 0, 0.05), Vector3(-0.15, 0, -0.05), 0.15, 0.15, Vector3(0, sin(t * 0.3) * 0.2, 0), Vector3(0, sin(t * 0.45) * 0.5, 0))
		"swab":
			var ph: float = _pace(m, delta, 0.3)
			CharacterRig.walk_pose(m, ph, float(m.get("gait_amt", 1.0)), t)
			var at: Vector2 = (m.bp as Vector2) + Vector2(0, -0.70).rotated(-(m.node as Node3D).rotation.y)
			var here: float = space.height(m.bp, deck_height((m.bp as Vector2).y)) if space else 0.0
			TownPoses.swab(m, t, clampf(space.height(at, deck_height(at.y)) - here, -0.15, 0.15) if space else 0.0)
		"carry":
			var ph: float = _pace(m, delta, 0.75)
			CharacterRig.walk_pose(m, ph, float(m.get("gait_amt", 1.0)), t)
			if m.dir > 0.0: TownPoses.load_up(m)
		_:                                        # (haul, lookout, repair, coil: scripts/town_poses.gd)
			m.node.rotation.y = lerp_angle(m.node.rotation.y, m.yaw, minf(1.0, delta * 3.0))
			TownPoses.act(m, m.job, t)
			if m.job == "haul": _halyard(m)


## Stage 2.46: what he hauls on: a rope from the deck at his feet through his hands and up to the mast by him, two thirds of the way to its top. (They had pulled at the air.)
func _halyard(m: Dictionary, hands := Vector3(0, 1.80, -0.28)) -> void:
	var at: Vector3 = (m.node as Node3D).position
	if not m.has("mast") or (m.mast_for as Vector2).distance_to(m.bp) > 0.6:
		m.mast_for = m.bp
		m.mast = Vector3.INF
		var best := 3.0
		var lines: Variant = ship.get("_lines") if ship else null
		for l: Dictionary in (lines if lines is Array else []):
			if l.group != "mast": continue
			var lo: Vector3 = l.A if l.A.y < l.B.y else l.B
			var hi: Vector3 = l.B if l.A.y < l.B.y else l.A
			if hi.y < at.y + 3.0: continue
			var foot := lo.lerp(hi, clampf((at.y - lo.y) / maxf(0.1, hi.y - lo.y), 0.0, 1.0))
			var d := Vector2(foot.x - at.x, foot.z - at.z).length()
			if d < best:
				best = d
				var up := foot.lerp(hi, 0.66)
				m.mast = up + Vector3(at.x - up.x, 0, at.z - up.z).normalized() * float(l.r) * 0.8
	if not (m.mast as Vector3).is_finite(): return
	var n: Node3D = m.node
	var top := n.transform.affine_inverse() * (m.mast as Vector3)
	for k in 2:
		var a := Vector3(0.02, 0.02, -0.24) if k == 0 else hands
		var b := hands if k == 0 else top
		var it := TownPoses.hold(m, ["line_low", "line"][k], "Torso", Vector3.ZERO)
		it.global_transform = n.global_transform * Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())) * Basis.from_scale(Vector3(1, a.distance_to(b), 1)), a)
