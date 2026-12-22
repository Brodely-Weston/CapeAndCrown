class_name Townsfolk
extends Node3D
## Lisbon's residents. Everyone has a home (a bed in one of the townhouses) and a job, and follows the clock:
##   night          asleep in bed (tavern and inn staff keep late hours and sleep through the morning instead)
##   early morning  pottering about at home
##   day            at work: shopkeepers at their counters, guards, shipwrights, clerks, vendors, stevedores…
##                  or, for townsfolk without a trade, shopping at the market and hearing Mass at midday
##   evening        home again, or a cup of wine at the tavern or the inn first
## Walking uses a navigation mesh baked from the town's collision, so people use doors and stairs.
## Stage 1.78: for a whole town (some 160 people). Those indoors out of the player's sight aren't drawn, and those far
## off move and are posed less often, so the number about costs little.

const FIRST := ["João", "Pedro", "Afonso", "Diogo", "Duarte", "Fernão", "Gonçalo", "Lopo", "Martim", "Nuno", "Rodrigo", "Vasco",
	"Álvaro", "Bartolomeu", "Estêvão", "Gil", "Henrique", "Lourenço", "Rui", "Tomé", "Simão", "Jorge", "Brás", "Aires"]
const LAST := ["Pires", "Eanes", "Fernandes", "Gonçalves", "Lopes", "Martins", "Dias", "Vaz", "Correia", "Barbosa", "Teixeira",
	"Coelho", "Soares", "Rodrigues", "Cabral", "Nunes", "Mendes", "Rocha", "Pacheco", "Serrão"]
const FIRST_F := ["Maria", "Inês", "Catarina", "Isabel", "Beatriz", "Leonor", "Joana", "Brites", "Filipa", "Guiomar", "Violante",
	"Margarida", "Constança", "Branca", "Teresa", "Mécia", "Clara", "Ana", "Antónia", "Helena"]
const TOWN_TITLES := ["Townsman", "Cooper", "Rope-maker", "Sailmaker", "Carpenter", "Fisherman", "Water-carrier", "Mason"]
const WOMEN_TITLES := ["Townswoman", "Laundress", "Seamstress", "Fishwife", "Baker", "Spinner", "Water-seller"]
## character model per kind: [root name in crew.glb, part prefix]. Sailors are men only (here: the stevedores).
const MODELS := {"M": ["Townsman", "M"], "W": ["Woman", "W"], "B": ["Boy", "B"], "G": ["Girl", "G"], "S": ["Sailor", "S"], "N": ["Captain", "C"]}
const SPEED := 1.6
const ADULTS := 130
const CHILDREN := 30
const FAR_FROM := 18.0           # metres past which a person is drawn as one simple mesh
const DRAW_TO := 150.0          # metres past which nobody is drawn
const NIGHT_KEYS := ["Tavern", "Inn"]          # these keepers (and the tavern maid) work late and sleep in the morning

var walk: TownWalk
var nav_map: RID
var titles := {}                                # building key -> keeper title
var rng := RandomNumberGenerator.new()
var people: Array = []
var homes := {}                                 # key -> {beds: [], spots: [], residents: [], role, trade}
var places := {}                                # empty name -> {pos, yaw, pose, key, taken}
var keeper_places := {}
var shop_points: Array = []
var dock_points: Array = []
var serve_points: Array = []
var play_points: Array = []
var _t := 0.0
var _check := 0
var teleports := 0              # people who couldn't find a path (debug)
var trips := 0
var speed_mul := 1.0            # testing: walk faster along with a sped-up clock


func setup(data: Dictionary, p_nav: RID, p_titles: Dictionary) -> void:
	nav_map = p_nav
	titles = p_titles
	rng.seed = 1502
	homes = data.homes
	places = data.places
	keeper_places = data.keepers
	shop_points = data.shop
	dock_points = data.dock
	serve_points = data.serve
	play_points = data.play
	_assign()


## A few people a call (the loading screen); returns the share who are up and about.
func spawn_some(minutes: float) -> float:
	for i in 4:
		if _coming.is_empty(): return 1.0
		var c: Array = _coming.pop_front()
		var p := _add_person(c[0], c[1])
		_set_activity(p, _activity(p, minutes), true)
	return 0.99 * people.size() / maxf(1.0, people.size() + _coming.size())


var _coming: Array = []         # [job, {home, bed}] yet to be made


func _assign() -> void:
	var keys := homes.keys()
	keys.sort()
	for i in range(keys.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = keys[i]; keys[i] = keys[j]; keys[j] = tmp
	var free := {}                              # home -> its beds still empty
	for k in keys: free[k] = (homes[k].beds as Array).duplicate()
	var heads := {}                             # home -> the surname of whoever came first
	var settle := func(job: Dictionary, key: String) -> void:
		if not heads.has(key): heads[key] = LAST[rng.randi() % LAST.size()]
		job["surname"] = heads[key]
		_coming.append([job, {"home": key, "bed": free[key].pop_front()}])
	# jobs, and who does them in Lisbon c. 1502 (sex: M man, W woman, S sailor-dressed man, N noble)
	var jobs: Array = []
	for key in ["Palace", "Shipyard", "Guild", "Market", "Tavern", "Inn", "Church", "Outfitter", "Bank"]:
		if keeper_places.has(key):
			var sex := "N" if key == "Palace" else ("W" if key in ["Market", "Inn"] else "M")
			jobs.append({"role": "keeper", "key": key, "place": key + "_Keeper", "title": titles.get(key, "Keeper"), "sex": sex, "live": key})
	var place_names := places.keys()
	place_names.sort()
	var vendor := 0
	for nm in place_names:
		var pl: Dictionary = places[nm]
		if not String(nm).contains("_Work_"): continue
		match pl.key:
			"Palace": jobs.append({"role": "post", "key": "Palace", "place": nm, "title": pl.get("title", "Palace Guard"), "sex": "N" if pl.get("title", "") in ["Gentleman of the Court", "Royal Cosmographer"] else "M"})
			"Shipyard": jobs.append({"role": "post", "key": "Shipyard", "place": nm, "title": "Shipwright", "sex": "M"})
			"Guild": jobs.append({"role": "post", "key": "Guild", "place": nm, "title": "Clerk of the Casa", "sex": "M"})
			"Guard": jobs.append({"role": "post", "key": "Guard", "place": nm, "title": "Watchman", "sex": "M"})
			"Store", "Timber": jobs.append({"role": "post", "key": pl.key, "place": nm, "title": "Warehouseman" if pl.key == "Store" else "Sawyer", "sex": "M"})
			"Trade":
				var w: bool = pl.trade == "weaver" or (pl.trade == "baker" and rng.randf() < 0.5)
				jobs.append({"role": "post", "key": "Trade", "place": nm, "title": TownRooms.TRADE_TITLE[pl.trade], "sex": "W" if w else "M", "live": pl.home})
			"Market":
				var w := vendor % 3 != 2
				jobs.append({"role": "post", "key": "Market", "place": nm, "title": "Market Woman" if w else "Market Vendor", "sex": "W" if w else "M"})
				vendor += 1
	for i in 2: jobs.append({"role": "serve", "key": "Tavern", "title": "Serving Girl", "sex": "W"})
	for i in 10:
		jobs.append({"role": "dock", "key": "Quay", "title": "Stevedore", "sex": "S"})
	while jobs.size() < ADULTS:
		var w := rng.randf() < 0.62
		jobs.append({"role": "shopper", "key": "", "sex": "W" if w else "M",
			"title": (WOMEN_TITLES[rng.randi() % WOMEN_TITLES.size()] if w else TOWN_TITLES[rng.randi() % TOWN_TITLES.size()])})
	# those whose work is where they live move in first; then somebody into every house, then a second, a third
	var rest: Array = []
	for j in jobs:
		if j.has("live") and not (free.get(j.live, []) as Array).is_empty(): settle.call(j, j.live)
		else: rest.append(j)
	for round_ in 6:
		for k in keys:
			if rest.is_empty(): break
			var n: int = (homes[k].beds as Array).size() - (free[k] as Array).size()
			if n <= round_ and not (free[k] as Array).is_empty(): settle.call(rest.pop_front(), k)
	# children in the beds left over
	var children := 0
	for k in keys:
		if children >= CHILDREN: break
		if (free[k] as Array).is_empty() or homes[k].role != "": continue
		for c in (2 if (free[k] as Array).size() > 1 and rng.randf() < 0.4 else 1):
			var girl := rng.randf() < 0.5
			settle.call({"role": "child", "key": "", "sex": "G" if girl else "B", "title": "Girl" if girl else "Boy"}, k)
			children += 1


func _add_person(job: Dictionary, b: Dictionary) -> Dictionary:
	var model: Array = MODELS[job.sex]
	var m := CharacterRig.spawn(model[0], model[1])
	add_child(m.node)
	match job.sex:
		"N":
			var hat := m.node.find_child("C_Hat", true, false) as Node3D
			if hat: hat.visible = false
		"M": CharacterRig.dress(m, rng, 0.0 if job.role == "post" and job.key == "Shipyard" else 0.75)
		"B": CharacterRig.dress(m, rng, 0.5)
		"S": CharacterRig.dress(m, rng, 0.3)
		_: CharacterRig.dress(m, rng)
	var looks := {"Palace Guard": "stern", "Clerk of the Casa": "cool"}
	CharacterRig.randomize_face(m, rng, looks.get(job.title, ""))
	var female: bool = job.sex in ["W", "G"]
	var first: String = (FIRST_F if female else FIRST)[rng.randi() % (FIRST_F if female else FIRST).size()]
	var p := m
	p.merge({
		"id": people.size(), "name": "%s %s" % [first, job.get("surname", LAST[rng.randi() % LAST.size()])],
		"title": job.title, "role": job.role, "key": job.key, "place": job.get("place", ""), "sex": job.sex,
		"home": b.home, "bed": b.bed, "night": job.key in NIGHT_KEYS and job.role in ["keeper", "serve"],
		"jitter": rng.randf_range(-25.0, 25.0), "tavern_goer": rng.randf() < 0.4 and job.sex in ["M", "S"] and job.role != "keeper",
		"act": "", "target": {}, "path": PackedVector3Array(), "pi": 0, "arrived": true, "idle_t": 0.0,
		"wait": 0.0, "tries": 0, "seat": "", "talk_t": 0.0, "phase": rng.randf() * TAU, "crate": null,
		"acc": 0.0, "skip": 1, "at": -1, "seen": true,
		"speed": 1.15 if job.role == "child" else 1.0,
	}, true)
	if job.role == "dock":
		p.crate = CharacterRig.attach(p, "Crate_Small", "Torso", Vector3(0, 0.22, -0.2), Vector3.ZERO)
	# seen from beyond FAR_FROM he is one mesh in one material (CharacterRig.far_mesh)
	CharacterRig.walk_pose(p, 0.0, 0.0, 0.0)
	if p.crate:
		for k in ["ArmL", "ArmR"]: (p.parts[k] as Node3D).rotation = Vector3(0.4, 0, 0.25 if k == "ArmL" else -0.25)
		for k in ["ForeL", "ForeR"]: (p.parts[k] as Node3D).rotation = Vector3(1.2, 0, 0)
	p["far"] = CharacterRig.far_mesh(p)
	p["is_far"] = false
	# (near to, it stands in for his shadow: one thing to draw, not forty)
	for mi: MeshInstance3D in (p.parts.Hips as Node3D).find_children("*", "MeshInstance3D", true, false) + [p.parts.Hips]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(p.far as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	p.node.add_child(p.far)
	homes[b.home].residents.append(p)
	people.append(p)
	return p


# ------------------------------------------------------------------ the daily round
func _activity(p: Dictionary, minutes: float) -> String:
	var t := fposmod(minutes - float(p.jitter), 1440.0)
	if p.night:
		if t >= 240.0 and t < 630.0: return "sleep"          # 04:00–10:30
		if t >= 630.0 and t < 690.0: return "home"
		return "work"
	if p.role == "child":
		if t < 390.0 or t >= 1260.0: return "sleep"          # 21:00–06:30
		if t < 480.0 or (t >= 720.0 and t < 810.0) or t >= 1080.0: return "home"
		return "play"
	if t < 330.0 or t >= 1320.0: return "sleep"              # 22:00–05:30
	if t < 450.0: return "home"                              # 05:30–07:30
	var work_end := 1140.0 if p.role == "keeper" else 1110.0
	if p.role == "keeper" and p.key == "Church":
		if t < 1200.0: return "work"
	elif p.role == "shopper":
		if t < 510.0: return "home"
		if t < 690.0: return "shop"
		if t < 780.0: return "church"
		if t < 840.0: return "home"
		if t < 1050.0: return "shop"
	elif t < work_end:
		return "work"
	if p.tavern_goer and t < 1290.0: return "tavern"
	return "home"


func _target_for(p: Dictionary, act: String) -> Dictionary:
	var h: Dictionary = homes[p.home]
	match act:
		"sleep":
			return p.bed
		"home":
			return h.spots[rng.randi() % h.spots.size()] if not h.spots.is_empty() else p.bed
		"work":
			match p.role:
				"keeper": return keeper_places[p.key]
				"post": return places[p.place]
				"dock": return dock_points[rng.randi() % dock_points.size()]
				"serve": return serve_points[rng.randi() % serve_points.size()]
		"shop":
			return shop_points[rng.randi() % shop_points.size()]
		"play":
			return play_points[rng.randi() % play_points.size()]
		"church", "tavern":
			var prefixes := ["Church_Patron"] if act == "church" else ["Tavern_Patron", "Inn_Patron"]
			var free: Array = []
			for nm in places:
				if places[nm].key == "Trade": continue
				for pre in prefixes:
					if String(nm).begins_with(pre) and places[nm].taken == -1:
						free.append(nm)
			if not free.is_empty():
				var nm: String = free[rng.randi() % free.size()]
				places[nm].taken = p.id
				p.seat = nm
				return places[nm]
			return shop_points[rng.randi() % shop_points.size()] if act == "church" else serve_points[rng.randi() % serve_points.size()]
	return p.bed


func _set_activity(p: Dictionary, act: String, instant: bool) -> void:
	if p.seat != "":
		places[p.seat].taken = -1
		p.seat = ""
	p.act = act
	p.target = _target_for(p, act)
	if instant:
		_arrive(p)
	else:
		_go(p)


func _go(p: Dictionary) -> void:
	var node: Node3D = p.node
	node.rotation.x = 0.0
	p.arrived = false
	var from := node.global_position
	var to: Vector3 = p.target.pos
	var path := PackedVector3Array()
	if NavigationServer3D.map_get_iteration_id(nav_map) > 0:
		path = TownWalk.way(nav_map, from, to)
	if path.size() < 2:
		p.tries += 1
		if p.tries > 3:
			teleports += 1
			if OS.is_debug_build() and OS.get_cmdline_user_args().has("--log"):
				print("  no path: %s (%s) %s -> %s  %s" % [p.name, p.act, from, to, p.target.pose])
			_arrive(p)                    # can't find a way (or not ready yet): just be there
			return
		p.wait = 1.0
		p.path = PackedVector3Array()
		return
	p.tries = 0
	trips += 1
	if path[path.size() - 1].distance_to(to) > 0.05:
		path.append(to)                  # last step onto the bench / into the bed
	p.path = path
	p.pi = 1


func _arrive(p: Dictionary) -> void:
	var node: Node3D = p.node
	p.arrived = true
	p.tries = 0
	p.path = PackedVector3Array()
	node.global_position = p.target.pos
	p.at = walk.plan.building_at(Vector2(p.target.pos.x, p.target.pos.z)) if walk else -1
	if p.target.pose == "sleep":
		node.rotation = Vector3(PI / 2.0, float(p.target.yaw) + PI, 0.0)    # on his back, head on the pillow
	else:
		node.rotation = Vector3(0.0, p.target.yaw, 0.0)
	p.idle_t = rng.randf_range(8.0, 25.0)


## Call every frame with the clock, the captain's position, and the building and storey he is in (-1: out of doors).
func update(delta: float, minutes: float, player_pos: Vector3, room := -1, level := 0) -> void:
	_t += delta
	_n += 1
	# re-check a few people's schedules per frame
	for k in mini(3, people.size()):
		_check = (_check + 1) % people.size()
		var q: Dictionary = people[_check]
		var act := _activity(q, minutes)
		if act != q.act:
			_set_activity(q, act, false)
	drawn = 0
	for p in people:
		p.acc += delta
		if (_n + int(p.id)) % int(p.skip) != 0 and p.talk_t <= 0.0: 
			if p.seen: drawn += 1
			continue
		var d: float = p.acc
		p.acc = 0.0
		_see(p, player_pos, room, level)
		if p.seen: drawn += 1
		_step(p, d, player_pos)


var _n := 0
var drawn := 0                  # how many are drawn now (tests)


## Whether someone can be seen from where the captain is, and so how often he need be moved.
func _see(p: Dictionary, player_pos: Vector3, room: int, level: int) -> void:
	var node: Node3D = p.node
	var at := node.global_position
	var d := at.distance_to(player_pos)
	var seen := d < DRAW_TO
	if p.at >= 0 and seen:
		var b: Dictionary = walk.plan.buildings[p.at]
		if p.at == room:
			var lv: Array = b.meta.levels
			seen = level + 1 >= lv.size() or at.y < b.y + float(lv[level + 1]) - 0.4
		else:
			seen = walk.in_loggia(b, at) or d < 22.0 and b.open > 0.02 or not p.arrived and (b.sill as Vector2).distance_to(Vector2(at.x, at.z)) < 2.2
	if seen != p.seen:
		p.seen = seen
		node.visible = seen
	var far: bool = d > FAR_FROM + (0.0 if p.is_far else 2.0) and not (p.arrived and p.target.pose in ["sit", "sleep"])
	if far != p.is_far:
		p.is_far = far
		(p.parts.Hips as Node3D).visible = not far
	(p.far as MeshInstance3D).visible = far or not (p.arrived and p.target.pose in ["sit", "sleep"])
	(p.far as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if not far else (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d < 50.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	p.skip = (1 if d < 28.0 else (2 if d < 60.0 else 4)) if seen else (3 if d < 40.0 else 8)


func _step(p: Dictionary, delta: float, player_pos: Vector3) -> void:
	var node: Node3D = p.node
	if p.talk_t > 0.0:
		p.talk_t -= delta
		var d := player_pos - node.global_position
		if p.target.pose != "sleep" and p.target.pose != "sit":
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 5.0))
		_pose(p, true, delta)
		return
	if p.arrived:
		# roaming activities pick somewhere new after a while
		if p.act in ["home", "shop", "play"] or (p.act == "work" and p.role in ["dock", "serve"]):
			p.idle_t -= delta * (2.5 if p.act == "play" else 1.0)
			if p.idle_t <= 0.0:
				p.target = _target_for(p, p.act)
				_go(p)
		if p.seen: _pose(p, false, delta)
		return
	if p.path.is_empty():
		p.wait -= delta
		if p.wait <= 0.0:
			_go(p)
		if p.seen: _pose(p, false, delta)
		return
	var pos := node.global_position
	var left: float = SPEED * speed_mul * float(p.speed) * delta
	p.phase += left * 2.4
	var y := pos.y
	while left > 0.0 and p.pi < p.path.size():
		var nxt: Vector3 = p.path[p.pi]
		var to := Vector3(nxt.x - pos.x, 0.0, nxt.z - pos.z)
		var dist := to.length()
		if dist <= left:
			y = nxt.y
			pos.x = nxt.x
			pos.z = nxt.z
			p.pi += 1
			left -= maxf(dist, 0.001)
		else:
			y = lerpf(y, nxt.y, left / dist)
			pos += to / dist * left
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 6.0))
			left = 0.0
	if p.seen or (_n / 8 + int(p.id)) % 4 == 0:
		# feet on the real floor (the navigation mesh floats a little above it)
		var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, pos.y + 0.9, pos.z), Vector3(pos.x, pos.y - 1.2, pos.z), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		pos.y = hit.position.y if hit else y
	else: pos.y = y
	node.global_position = pos
	if walk:
		p.at = walk.plan.building_at(Vector2(pos.x, pos.z))
		walk.at_door(pos)
	if p.pi >= p.path.size():
		_arrive(p)
	if not p.seen: return
	(p.far as MeshInstance3D).set_instance_shader_parameter("stride", p.phase)
	(p.far as MeshInstance3D).set_instance_shader_parameter("swing", 0.0 if p.arrived or p.crate else 0.85)
	if p.is_far: return
	CharacterRig.walk_pose(p, p.phase, 0.85, _t)
	if p.crate:
		(p.parts.ArmL as Node3D).rotation = Vector3(0.4, 0, 0.25)
		(p.parts.ArmR as Node3D).rotation = Vector3(0.4, 0, -0.25)
		(p.parts.ForeL as Node3D).rotation = Vector3(1.2, 0, 0)
		(p.parts.ForeR as Node3D).rotation = Vector3(1.2, 0, 0)
	_face(p, _t + p.phase * 3.0, false, delta)
	CharacterRig.cloth_update(p)


func _pose(p: Dictionary, talking: bool, delta: float) -> void:
	if p.is_far: return
	var t: float = _t + p.phase * 3.0
	if p.crate:
		(p.crate as Node3D).visible = p.act == "work"
	var pose_name: String = p.target.pose if p.arrived else "walk"
	# a few variations: some shipwrights work kneeling, boys at play squat down to look at things
	if pose_name == "work" and int(p.id) % 2 == 1:
		pose_name = "kneel"
	if p.act == "play" and p.arrived and p.sex == "B" and sin(t * 0.37 + float(p.id)) > 0.2:
		pose_name = "crouch"
	match pose_name:
		"sleep":
			CharacterRig.pose(p, Vector3(0.2, 0, 0.3), Vector3(0.2, 0, -0.3), 0, 0, Vector3(sin(t * 0.8) * 0.02, 0, 0), Vector3(0, 0.3, 0), 0.0, -0.08, -0.15, 1.35, 1.3)   # hands folded on the belly
		"sit":
			CharacterRig.sit_pose(p, t, 1.0 if (talking or p.act == "tavern") else 0.0)
		"work":
			var hit := pow(maxf(0.0, sin(t * 4.0)), 3.0)
			CharacterRig.pose(p, Vector3(0.55, 0, 0.25), Vector3(0.4 + hit * 0.8, 0, -0.1), 0.25, -0.05, Vector3(-0.3, 0, 0), Vector3(-0.35, 0, 0), -0.06, -0.35, -0.12, 0.8, 0.6 + hit * 1.1)
		"kneel":
			CharacterRig.kneel_pose(p, pow(maxf(0.0, sin(t * 4.0)), 3.0))
		"crouch":
			CharacterRig.crouch_pose(p, t)
		"walk":
			CharacterRig.walk_pose(p, p.phase, 0.0, t)
		_:
			# standing about: keepers and vendors keep their hands together in front, others let them hang;
			# talking gestures come from the forearms
			var g := maxf(0.0, sin(t * 3.0)) * 0.8 if talking else 0.0
			var front: bool = p.target.pose in ["keeper", "stand", "browse"]
			var shift := sin(t * 0.25) * 0.5 + 0.5                      # weight shifts from foot to foot
			CharacterRig.pose(p, Vector3(0.18 if front else 0.08, 0, 0.32 if front else 0.12), Vector3(0.18 if front else 0.08 + g * 0.3, 0, -0.32 if front else -0.12),
				0.03 * shift, 0.03 * (1.0 - shift), Vector3(0, sin(t * 0.3) * 0.1, 0),
				Vector3(-0.05 if p.target.pose != "browse" else -0.25, sin(t * 0.45) * 0.35, 0), sin(t * 1.6) * 0.01, -0.12 * shift, -0.12 * (1.0 - shift),
				(1.25 if front else 0.2), (1.25 if front else 0.2) + g)
	_face(p, t, talking, delta)
	CharacterRig.cloth_update(p)


func _face(p: Dictionary, t: float, talking: bool, delta: float) -> void:
	var mood := ""
	var chat := talking
	if p.arrived and p.target.pose == "sleep":
		mood = "sleep"
	elif talking:
		mood = "smile" if p.title != "Palace Guard" else "stern"
	elif p.title == "Palace Guard":
		mood = "stern"
	elif p.act == "tavern":
		var c := sin(t * 0.31 + float(p.id))
		mood = "happy" if c > 0.55 else "smile"
		chat = sin(t * 0.53 + float(p.id) * 1.7) > 0.25                      # chatting across the table
	elif p.act == "play":
		var c := sin(t * 0.43 + float(p.id) * 2.1)
		mood = "happy" if c > 0.3 else ("surprised" if c < -0.75 else "smile")
	elif p.act == "work" and p.role == "dock":
		mood = "angry" if sin(t * 0.2 + float(p.id)) > 0.85 else ""          # the odd grumble under a heavy crate
	CharacterRig.face_update(p, delta, t, mood, chat)


# ------------------------------------------------------------------ queries for the town scene
func nearest(pos: Vector3, radius: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := radius
	for p in people:
		if (p.act == "sleep" and p.arrived) or not p.seen:
			continue
		var d := (p.node as Node3D).global_position.distance_to(pos)
		if d < bd and absf((p.node as Node3D).global_position.y - pos.y) < 1.5:
			bd = d
			best = p
	return best


func keeper_present(key: String) -> bool:
	for p in people:
		if p.role == "keeper" and p.key == key:
			return p.act == "work" and p.arrived
	return false


func talk(p: Dictionary) -> void:
	p.talk_t = 5.0


func home_label(key: String) -> String:
	var res: Array = homes.get(key, {}).get("residents", [])
	if res.is_empty():
		return "A townhouse (to let)"
	var surname := String(res[0].name).get_slice(" ", 1)
	return "Home of the %s household" % surname


func line(p: Dictionary, minutes: float) -> String:
	var h := minutes / 60.0
	var work_place := {"Palace": "the palace", "Shipyard": "the shipyard", "Guild": "the Casa da Índia", "Market": "the market",
		"Tavern": "the tavern", "Inn": "the inn", "Church": "the Sé", "Outfitter": "the outfitter's", "Bank": "the money changer's", "Quay": "the quay", "Guard": "the walls", "Store": "the warehouse", "Timber": "the timber shed", "Trade": "the workshop", "": "the market"}
	var wp: String = work_place.get(p.key, "work")
	if p.role == "child":
		match p.act:
			"play": return ["Are you a real sea captain? Have you seen a sea serpent?", "Catch me if you can!",
				"My father says the ships bring elephants from India one day!", "I'm going to sail to Calicut when I'm big."][int(p.id) % 4]
			_: return "Mother says I mustn't talk to strangers… but you're a captain, so it's all right."
	match p.act:
		"home":
			if h < 12.0:
				return "Bom dia, Captain! A bite of bread and I'm off to %s." % wp if p.role != "shopper" else "Bom dia, Captain! I'll be at the market once the stalls are up."
			return "Boa noite, Captain. A long day at %s — my bed is calling." % wp
		"shop":
			if p.sex == "W" and int(p.id) % 2 == 0:
				return ["Bread, oil and a little salt fish — that's supper sorted.", "The washing won't do itself, but the market comes first!"][int(p.id) % 4 / 2]
			return ["Sardines this fresh, and the price they ask! Still, it's Lisbon.", "They say pepper from Calicut is coming in on the next fleet.",
				"Good cloth from Flanders today, Captain. Feel the weave.", "Oranges from the Algarve — sweet as honey."][int(p.id) % 4]
		"church":
			return "Shh, Captain — Mass is about to begin."
		"tavern":
			return "Sit with us, Captain! To fair winds and full holds!"
		"work":
			match p.role:
				"post":
					match p.title:
						"Gentleman of the Court": return "The King still sleeps up at the Alcáçova, but the business is done here now. Nearer the ships, and nearer the pepper."
						"Clerk of the Storehouses": return "Guinea on this side, India on that. Every sack is weighed twice, Captain, and written down three times."
						"Royal Cosmographer": return "Look all you like, but copy nothing. A man was hanged for less than this chart, or so they tell us."
						"Palace Guard": return "Move along, Captain. Only those summoned may approach His Majesty."
						"Shipwright": return "Oak from the Alentejo, pine from Leiria. She'll be a fine nau when she's done."
						"Watchman": return "All quiet on the walls, Captain. The gates shut at nightfall."
						"Warehouseman": return "Sugar from Madeira, wool from England, pepper from God knows where. Mind the bales."
						"Sawyer": return "Two men, one saw, and a pine as long as a caravel. We'll be at it till Christmas."
						"Weaver": return "Wool from the Alentejo, Captain. This piece is promised to the mercer by Sunday."
						"Baker": return "Bread for the houses and biscuit for the ships. The oven's never cold."
						"Shoemaker": return "A deck ruins good leather, Captain. Bring them to me when the soles go."
						"Blacksmith": return "Nails, hinges, bolts -- the shipyard eats iron faster than I can beat it."
						"Cooper": return "A cask that leaks has killed more sailors than any storm. Mine don't leak."
						"Chandler": return "Rope, pitch, canvas and tallow: all a ship eats that her crew doesn't."
						"Fisherman": return "The nets want mending before the tide. Sit, if you don't mind the smell."
						"Clerk of the Casa": return "Every peppercorn is weighed and written down, Captain. Every one."
						_: return "Fresh today, Captain! Have a look, have a look."
				"dock": return "Mind your back, Captain — salt for Flanders, coming through!"
				"serve": return "Wine, Captain? We've a good red from Ribatejo tonight."
	return "Good day, Captain."
