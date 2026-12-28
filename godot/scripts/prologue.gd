extends CanvasLayer
## The prologue (Stage 1.28): a short film played in the sea scene before a new game begins. The camera flies through
## the real world (terrain, towns, the sea's own traffic) over a list of shots, with fleets staged for the story and
## captions at the foot of a letterboxed screen; one shot is an old chart drawn in 2D. It ends on the player's barca at
## the Lisbon quay and hands over to the town, where the game starts.
##
## It plays from first to last, in time with its music (Stage 1.76-1.77). Esc: the pause menu.
## Shots are data (SHOTS, built in _build_shots): where, what time of day, a camera path, staged ships and captions.

signal finished

const INK := Color(0.96, 0.92, 0.82)
const SHADOW := Color(0.04, 0.03, 0.02, 0.9)
const LEAD := 1.2                  # seconds before a shot's first caption
const TAIL := 1.4                  # ...and after its last
const FADE := 0.7

var main: Node3D                   # the sea scene (main.gd)
var which := ""                    # Stage 2.42: "": the prologue; "free": the film at the end of the first errand (_free_shots)
var cam: Camera3D

var _shots: Array = []
var _i := -1
var _t := 0.0                      # seconds into the current shot
var _len := 1.0
var _cap_times: Array = []         # start time of each caption in the shot
var _cap_i := -1
var _cam_u := 0.0
var _busy := false                 # fading between shots
var _done := false
var _staged: Array = []            # {v: npc visual, type, at, heading, speed, sailing, uid}
var _uid := 900000
var _debug_jumped := false

var _black: ColorRect
var _bars: Array = []
var _caption: Label
var _title: Label
var _subtitle: Label
var _chart: Control
var _title_bg: ColorRect
var _hint: Label


func _ready() -> void:
	layer = 50
	Music.stop(1.5)                      # Stage 1.76: the menu's tune dies away behind the loading screen...
	Music.hold(120.0)
	_build_ui()
	_build_shots()
	# Stage 1.71: every place in the film stays built from first to last, and the towns on camera stay in full detail:
	# they had changed to and from their far versions in plain sight as the camera swept in
	main.terrain.pins = places()
	main.towns.film(places())
	main.npcs.min_draw = 6000.0          # (Stage 1.70) the film's wide shots over the ports: their ships drawn from afar
	main.rig.set_process(false)


## Where the film goes.
func places() -> Array:
	var out: Array = []
	for s: Dictionary in _shots:
		if s.has("place"): out.append(s.place)
	return out


## The hulls it stages.
func hulls() -> Array:
	var out: Array = []
	for s: Dictionary in _shots:
		for sh: Dictionary in s.get("ships", []):
			if not (sh.type in out): out.append(sh.type)
	return out


## Stage 1.71: a couple of frames of every shot, drawn unseen behind the loading screen, so its meshes, textures and
## shaders are on the graphics card before the film opens on it.
func warm_up() -> void:
	main.npcs.sync_load = true
	for i in _shots.size():
		var s: Dictionary = _shots[i]
		if not s.has("place"): continue
		_go_to(s)
		for sh: Dictionary in s.get("ships", []):
			_stage(sh)
		for u in [0.0, 1.0]:
			_place(s, u)
			_pose_staged(0.0)
			await get_tree().process_frame
			await get_tree().process_frame
		_clear_staged()


func start() -> void:
	main.hud.visible = false
	main.rig.set_process(false)
	main.rig.set_process_unhandled_input(false)
	Weather.base_override = 0.06
	_black.modulate.a = 1.0
	Loading.film_sound = 0.0             # Stage 1.81: the film has its music to itself: no sea, gulls or harbour till it is over
	Music.theme()                        # ...and the main theme opens with the film
	_next_shot()


func _exit_tree() -> void:
	Loading.film_sound = 1.0


# ------------------------------------------------------------------ the film
func _hours(h: float) -> float:
	return h * 60.0


static func geo(lon: float, lat: float) -> Vector2:
	return Vector2((lon + 20.0) * World.DEG, -(lat - 36.0) * World.DEG)


## The nearest open water to p (a spiral search), so staged ships never sit on land.
static func sea_near(p: Vector2, depth := -3.0) -> Vector2:
	if World.height_at(p.x, p.y) < depth:
		return p
	for r in range(10, 1200, 10):
		for k in 24:
			var a := TAU * k / 24.0
			var q := p + Vector2(cos(a), sin(a)) * r
			if World.height_at(q.x, q.y) < depth:
				return q
	return p


static func dock(id: String) -> Vector2:
	var p := World.port_by_id(id)
	return Vector2(p.dock[0], p.dock[1])


static func town(id: String) -> Vector2:
	var p := World.port_by_id(id)
	return Vector2(p.town[0], p.town[1])


## A fleet in line ahead (each ship astern and a little to one side of the one before).
func _line(types: Array, nation: String, lead: Vector2, heading: float, speed: float, gap := 46.0, role := "trade") -> Array:
	var out: Array = []
	var back := -Vector2(-sin(heading), -cos(heading))
	var side := Vector2(-cos(heading), sin(heading))
	for i in types.size():
		var at := sea_near(lead + back * gap * i + side * (18.0 if i % 2 == 1 else -6.0) * (1 + i / 2))
		out.append({"type": types[i], "nation": nation, "at": at, "heading": heading, "speed": speed, "sailing": true, "role": role})
	return out


## Ships moored one behind another down a river or estuary from a port's quay.
func _river(port_id: String, ships: Array) -> Array:
	var d := dock(port_id)
	var out_dir := (d - town(port_id)).normalized()
	var out: Array = []
	var at := d
	for i in ships.size():
		var L := float(World.ships[ships[i][0]].length)
		at = sea_near(at + out_dir * (L * 1.6 + 30.0), -4.0)
		var side := Vector2(-out_dir.y, out_dir.x) * (14.0 if i % 2 == 0 else -14.0)
		var h := atan2(out_dir.x, out_dir.y) + (0.15 if i % 2 == 0 else -0.15)
		out.append({"type": ships[i][0], "nation": ships[i][1], "at": sea_near(at + side, -4.0), "heading": h, "speed": 0.0, "sailing": false, "role": "trade"})
	return out


## Ships riding at anchor off a port, in the anchorage the traffic uses.
func _anchored(port_id: String, ships: Array, first := 0) -> Array:
	var p := World.port_by_id(port_id)
	var spots: Array = Merchants.anchorage(p, ships.size(), first)
	var d := dock(port_id)
	var out: Array = []
	for i in ships.size():
		var at: Vector2 = spots[i]
		var h := atan2(-(d.x - at.x), -(d.y - at.y)) + 0.6 * (1.0 if i % 2 == 0 else -1.0)
		out.append({"type": ships[i][0], "nation": ships[i][1], "at": at, "heading": h, "speed": 0.0, "sailing": false, "role": "trade"})
	return out


## Stage 2.42: the end of the first errand: Lisbon from the air, and glimpses of what lies beyond, for a captain who may now go where he likes.
func _free_shots() -> void:
	_shots = [
		_over("lisbon", 17.6, 1.0, ["Your first cargo is delivered, your first corsair is behind you, and the Ribeira knows your name.", "From here on, nobody will tell you where to sail."]),
		_over("venice", 9.0, -1.0, ["In Venice, the galleys come home from Alexandria with half the spices they used to carry, and the Rialto wants to know why."]),
		_over("kilwa", 15.5, 1.0, ["Beyond the Cape, the gold of Sofala passes through the sultan's port of Kilwa."]),
		_over("calicut", 7.6, -1.0, ["At Calicut, pepper lies in heaps on the quay for whoever can carry it away."]),
		_over("guangzhou", 11.0, 1.0, ["Farther still are the silk and porcelain of China, where no ship of Portugal has ever dropped anchor."]),
		_over("cuzamil", 18.6, -1.0, ["And in the west lie shores that are on no map in Christendom."]),
		{"title": "The world lies open", "subtitle": "Trade, explore, or hunt the hunters: the course is yours to set, Captain", "len": 6.5},
	]


## Once round a town from the air, coming in from the sea. turn: 1 or -1, which way about.
func _over(id: String, hour: float, turn: float, captions: Array) -> Dictionary:
	var t := town(id)
	var n := (dock(id) - t).normalized()
	var s := Vector2(-n.y, n.x) * turn
	var at := func(out: float, along: float, up: float) -> Vector3: return Vector3(t.x + n.x * out + s.x * along, up, t.y + n.y * out + s.y * along)
	return {"place": t, "time": _hours(hour), "captions": captions, "keys": [
		[at.call(430.0, 230.0, 120.0), at.call(0.0, 0.0, 12.0)],
		[at.call(270.0, -60.0, 85.0), at.call(-20.0, -10.0, 10.0)],
		[at.call(170.0, -330.0, 135.0), at.call(-40.0, 30.0, 6.0)]]}


func _build_shots() -> void:
	if which == "free":
		_free_shots()
		return
	var lis := town("lisbon")
	var lisd := dock("lisbon")
	# the India fleet stands out of the Tagus, bound south-west for the Cape
	var sw := PI * 0.78
	var fleet_lead := sea_near(lisd + Vector2(-260.0, 40.0), -5.0)
	var india := _line(["nau", "nau", "caravelaRedonda", "nau", "nau", "lightCaravel"], "Portugal", fleet_lead, sw, 7.0, 52.0)
	var fl3 := Vector3(fleet_lead.x, 0, fleet_lead.y)
	var f3 := Vector3(-sin(sw), 0, -cos(sw))
	var s3 := Vector3(-cos(sw), 0, sin(sw))
	# Seville: the Indies fleet's sister ships at anchor in the river
	var sev := dock("seville")
	var sev_ships := _anchored("seville", [["nau", "Castile"], ["caravelaRedonda", "Castile"], ["nau", "Castile"], ["lightCaravel", "Castile"], ["nau", "Castile"]])
	# Antwerp: the Scheldt crowded with northern hulls, and a Portuguese nau with pepper
	var ant := dock("antwerp")
	var ant_ships := _river("antwerp", [["nau", "Portugal"], ["hulk", "Hanse"], ["carraque", "Netherlands"], ["cog", "Hanse"], ["crayer", "England"]])
	# Barbary: corsairs close on a lone Aragonese trader
	var alg := sea_near(dock("algiers") + Vector2(-700.0, -260.0), -6.0)
	var prey := {"type": "barinel", "nation": "Aragon", "at": alg, "heading": PI * 0.5, "speed": 6.0, "sailing": true, "role": "trade"}
	var hunters := _line(["galiot", "fusta", "galiot"], "Corsairs", alg + Vector2(30.0, -140.0), 2.0, 6.8, 34.0, "pirate")
	var alg3 := Vector3(alg.x, 0, alg.y)
	# off Cape St Vincent at sunset, a single caravel
	var cape := sea_near(geo(-9.25, 36.95), -6.0)
	var lone := [{"type": "lightCaravel", "nation": "Portugal", "at": cape, "heading": PI * 0.55, "speed": 6.0, "sailing": true, "role": "trade"}]
	var cape3 := Vector3(cape.x, 0, cape.y)
	var berth: Vector3 = main.ship.global_position
	var bfwd: Vector3 = main.ship.forward()
	var bside := bfwd.cross(Vector3.UP).normalized()

	_shots = [
		{"title": "Anno Domini 1502", "subtitle": "The world is growing wider", "len": 5.5},
		{"chart": true, "captions": [
			"For a thousand years, the edge of the known world lay just beyond these shores.",
			"Ten years ago a Genoese captain, sailing for Castile, crossed the Ocean Sea and found new lands in the west.",
			"At Tordesillas, Castile and Portugal drew a line down the middle of the Ocean Sea, and divided the undiscovered world between them.",
			"Portugal looked south and east. In 1498 Vasco da Gama rounded Africa and reached India by sea."]},
		{"place": fleet_lead, "time": _hours(9.5), "ships": india, "keys": [
			[fl3 + f3 * 150.0 + s3 * 45.0 + Vector3(0, 7, 0), fl3 + f3 * 40.0 + Vector3(0, 12, 0)],
			[fl3 + f3 * 270.0 + s3 * -30.0 + Vector3(0, 26, 0), fl3 + f3 * 70.0 + Vector3(0, 8, 0)],
			[fl3 + f3 * 420.0 + s3 * -150.0 + Vector3(0, 95, 0), fl3 + f3 * 60.0 + Vector3(0, 0, 0)]], "captions": [
			"When his ships came home, their holds were heavy with pepper.",
			"This February he sailed again for the Indies, with twenty ships.",
			"Every year now, the India fleets stand out of the Tagus, and every year fewer come back than went."]},
		{"place": lis, "time": _hours(10.5), "keys": [
			[Vector3(lis.x + 420, 210, lis.y + 260), Vector3(lis.x, 10, lis.y)],
			[Vector3(lis.x + 60, 150, lis.y + 420), Vector3(lis.x - 20, 10, lis.y)],
			[Vector3(lis.x - 330, 130, lis.y + 300), Vector3(lis.x + 30, 10, lis.y - 20)]], "captions": [
			"Lisbon has become the spice market of Christendom.",
			"Genoese, Florentines, Flemings and Germans crowd its quays to buy what the King's ships bring home."]},
		{"place": sev, "time": _hours(12.0), "ships": sev_ships, "keys": [
			[Vector3(sev.x - 260, 140, sev.y + 200), Vector3(sev.x, 4, sev.y)],
			[Vector3(sev.x - 120, 70, sev.y + 260), Vector3(sev.x + 40, 4, sev.y - 20)]], "captions": [
			"Castile looks west. From Seville, thirty ships sailed this winter to settle the islands Columbus found.",
			"Its captains swear the passage to the true Indies lies somewhere beyond them."]},
		{"place": ant, "time": _hours(13.0), "ships": ant_ships, "keys": [
			[Vector3(ant.x + 230, 120, ant.y - 230), Vector3(ant.x, 4, ant.y)],
			[Vector3(ant.x + 60, 55, ant.y - 300), Vector3(ant.x - 30, 4, ant.y + 10)]], "captions": [
			"In the North, English wool and Flemish cloth, Baltic grain and timber, Norway's stockfish change hands.",
			"And at Antwerp, Portuguese pepper is sold on to half of Europe."]},
		{"place": alg, "time": _hours(15.5), "ships": [prey] + hunters, "keys": [
			[alg3 + Vector3(45, 4, 30), alg3 + Vector3(-10, 6, -80)],
			[alg3 + Vector3(-10, 5, 42), alg3 + Vector3(-50, 6, -62)],
			[alg3 + Vector3(-55, 8, 48), alg3 + Vector3(-88, 5, -55)]], "captions": [
			"But the sea is no safe road.",
			"Corsairs hunt from the Barbary coast, and no flag will save a captain who cannot outrun them, or outfight them."]},
		{"place": cape, "time": _hours(19.9), "ships": lone, "keys": [
			[cape3 + Vector3(28, 5, 26), cape3 + Vector3(-20, 9, 0)],
			[cape3 + Vector3(-30, 10, 40), cape3 + Vector3(-110, 9, 0)],
			[cape3 + Vector3(-40, 22, 70), cape3 + Vector3(-190, 6, -10)]], "captions": [
			"Still, for a man of no great name, the sea is the one road to fortune.",
			"A captain who comes home rich, and famous for what he has done, may yet win the King's favour.",
			"And with it, a title of nobility."]},
		{"place": Vector2(berth.x, berth.z), "time": _hours(7.6), "keys": [
			[berth + bside * 150.0 + bfwd * 120.0 + Vector3(0, 70, 0), berth + Vector3(0, 4, 0)],
			[berth + bside * 34.0 + bfwd * 18.0 + Vector3(0, 12, 0), berth + Vector3(0, 3, 0)]], "captions": [
			"Lisbon, the Ribeira quay.",
			"You are young, Portuguese, and born to no great house.",
			"Years of saving have bought you a barca: small, old, and yours. A handful of lads you grew up with have signed on with you.",
			"Someday, perhaps, a title. For now, a living: cargoes to carry, crew to pay, and a sea full of chances.",
			"Your story begins."]},
	]


func _next_shot() -> void:
	_clear_staged()
	_i += 1
	if _i >= _shots.size():
		_finish()
		return
	var s: Dictionary = _shots[_i]
	_t = 0.0
	_cam_u = 0.0
	_cap_i = -1
	_cap_times = []
	var tt := LEAD
	for c: String in s.get("captions", []):
		_cap_times.append(tt)
		tt += _read_time(c)
	_len = float(s.get("len", tt + TAIL))
	_caption.text = ""
	_caption.modulate.a = 0.0
	_title.visible = s.has("title")
	# Stage 1.81: something dark behind the chart too: it comes up over a second, and the sea scene had shown through it for
	# a moment -- the Lisbon quay, where the loading screen's last look round (warm_up) leaves the camera
	_title_bg.visible = not s.has("place")
	_subtitle.visible = s.has("title")
	if s.has("title"):
		_title.text = s.title
		_subtitle.text = s.get("subtitle", "")
		_title.modulate.a = 0.0
		_subtitle.modulate.a = 0.0
	_chart.visible = s.get("chart", false)
	if _chart.visible:
		_chart.set("t", 0.0)
	if s.has("place"):
		_go_to(s)
		for sh: Dictionary in s.get("ships", []):
			_stage(sh)
		_place_camera(0.0)
	_set_bars(not s.has("title"))
	if main._debug.has("pt") and not _debug_jumped:
		_debug_jumped = true                     # --prologue --pshot=N --pt=secs: look at one moment of one shot
		_t = float(main._debug.pt)
		_cam_u = clampf(_t / _len, 0.0, 1.0)
		if s.has("keys"): _place_camera(_cam_u)
	_reveal()


## Stage 1.70: the screen opens on a shot only once its ships are there. The sea's traffic is drawn by NpcShips on
## its next frames (and a hull not seen before is loaded from disk then, which can take a moment): fading in at once
## let a ship or two appear after the picture had come up. The shot's clock waits, black, for two frames -- the
## staged ships posed, the traffic round the camera built -- and then the picture fades in.
## Stage 1.71: and the ships lying at the quays, which are drawn by the towns' code, not NpcShips: they had gone on
## appearing two at a time, every half second, as the picture came up.
var _holding := false


func _go_to(s: Dictionary) -> void:
	var place: Vector2 = s.place
	main.cine_focus = Vector3(place.x, 0.0, place.y)
	Merchants.cine_focus = place
	Weather.focus = place
	Game.minutes = float(s.get("time", Game.minutes))
	main.terrain.update_around(main.cine_focus, true)
	main.towns.settle(place)
	main._update_sky(0.0, true)


func _reveal() -> void:
	_holding = true
	main.npcs.sync_load = true           # their models loaded before the shot opens, not a frame or two after
	_pose_staged(0.0)
	for k in 2:
		await get_tree().process_frame
	_pose_staged(0.0)
	_holding = false
	main.npcs.sync_load = false          # (one that comes into range during the shot must not hold it up)
	_fade(0.0)


func _read_time(c: String) -> float:
	return 2.3 + c.length() * 0.052


func _process(delta: float) -> void:
	if _i < 0 or _i >= _shots.size() or _done:
		return
	var s: Dictionary = _shots[_i]
	if _holding:
		return
	_t += delta
	Weather.local = 0.04
	if main._debug.has("pskip") and not _busy and _i < _shots.size() and Engine.get_process_frames() >= int(main._debug.pskip):
		_skip()                                   # debug: --prologue --pskip=frame tests the hand-over to the town
	# captions
	var k := -1
	for j in _cap_times.size():
		if _t >= float(_cap_times[j]): k = j
	if k != _cap_i and k >= 0:
		_cap_i = k
		_caption.text = s.captions[k]
		_caption.modulate.a = 0.0
	if _cap_i >= 0:
		var t0: float = _cap_times[_cap_i]
		var t1: float = _cap_times[_cap_i + 1] if _cap_i + 1 < _cap_times.size() else _len - 0.4
		_caption.modulate.a = clampf(minf((_t - t0) / 0.5, (t1 - _t) / 0.4), 0.0, 1.0)
	if s.has("title"):
		_title.modulate.a = clampf(minf((_t - 0.5) / 1.2, (_len - 0.6 - _t) / 0.8), 0.0, 1.0)
		_subtitle.modulate.a = clampf(minf((_t - 1.6) / 1.2, (_len - 0.6 - _t) / 0.8), 0.0, 1.0)
	if _chart.visible:
		_chart.set("t", _t / _len)
		_chart.set("stage", _cap_i)
		_chart.queue_redraw()
	# the camera eases along its path; staged ships sail on
	if s.has("keys"):
		_cam_u = lerpf(_cam_u, clampf(_t / _len, 0.0, 1.0), 1.0 - exp(-delta * 3.0))
		_place_camera(_cam_u)
	_pose_staged(delta)
	if _t >= _len and not _busy:
		_busy = true
		_fade(1.0, _next_shot)


func _place_camera(u: float) -> void:
	_place(_shots[_i], u)


func _place(s: Dictionary, u: float) -> void:
	var keys: Array = s.keys
	var e := u * u * (3.0 - 2.0 * u)
	var n := keys.size() - 1
	var f := e * n
	var a := mini(int(f), n - 1)
	var w := f - a
	var pos := _catmull(keys, a, w, 0)
	var look := _catmull(keys, a, w, 1)
	pos.y = maxf(pos.y, maxf(World.height_at(pos.x, pos.z), 0.0) + 3.0)
	cam.global_position = pos
	cam.look_at(look, Vector3.UP)


static func _catmull(keys: Array, a: int, w: float, k: int) -> Vector3:
	var p1: Vector3 = keys[a][k]
	var p2: Vector3 = keys[a + 1][k]
	var p0: Vector3 = keys[a - 1][k] if a > 0 else p1 * 2.0 - p2
	var p3: Vector3 = keys[a + 2][k] if a + 2 < keys.size() else p2 * 2.0 - p1
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * w + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * w * w + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * w * w * w)


# ------------------------------------------------------------------ staged ships (drawn by the sea's own NPC renderer)
func _stage(sh: Dictionary) -> void:
	var v: Dictionary = main.npcs._make_ship(sh.type, sh.nation)
	_uid += 1
	var d := sh.duplicate()
	d.v = v
	d.uid = _uid
	d.crew_put = false
	_staged.append(d)


func _pose_staged(delta: float) -> void:
	var c := cam.global_position
	for d: Dictionary in _staged:
		var h: float = d.heading
		var p: Vector2 = d.at + Vector2(-sin(h), -cos(h)) * float(d.speed) * _t
		# a steady breeze on the quarter, whatever the real wind, so the sails always draw
		var w := Vector2(h + 0.5, 1.2)
		main.npcs._pose_ship(d.v, p, h, d.sailing, 0.0, w, delta, c)
		if not d.crew_put and p.distance_to(Vector2(c.x, c.z)) < 260.0:
			d.crew_put = true
			var st: Dictionary = World.ships[d.type]
			var f := {"role": d.role, "ships": [{"uid": d.uid, "crew": int(st.crew_max)}]}
			main.npcs._man(d.v, f, d.uid, 0.0)


func _clear_staged() -> void:
	for d: Dictionary in _staged:
		(d.v.node as Node3D).queue_free()
	_staged.clear()


# ------------------------------------------------------------------ input
## Esc opens the pause menu, which holds picture and music together; Space goes straight to the end (Stage 2.45: till the films were known to work they could not be skipped). Every other key and
## click does nothing while it runs.
func _input(event: InputEvent) -> void:
	if Cine.skips(event) and _i >= 0 and not _done and not get_tree().paused:
		get_viewport().set_input_as_handled()
		_skip()
		return
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		if _done or not event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()


## Straight to the end.
func _skip() -> void:
	if _busy and _i >= _shots.size() - 1:
		return
	_busy = true
	_i = _shots.size()
	_hint.visible = false
	Music.stop(FADE)
	_fade(1.0, _finish)


func _finish() -> void:
	if _done:
		return
	_done = true
	main.npcs.min_draw = 0.0
	main.npcs.sync_load = false
	main.terrain.pins = []
	main.towns.film([])
	_clear_staged()
	main.cine_focus = null
	Music.forget_place()
	Merchants.cine_focus = Vector2.INF
	Weather.base_override = -1.0
	Game.minutes = 8.0 * 60.0
	finished.emit()


func _fade(to: float, then := Callable()) -> void:
	var tw := create_tween()
	tw.tween_property(_black, "modulate:a", to, FADE)
	tw.tween_callback(func():
		_busy = false
		if then.is_valid(): then.call())


func _set_bars(on: bool) -> void:
	for b: Control in _bars:
		b.visible = on


# ------------------------------------------------------------------ the overlay
func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_title_bg = ColorRect.new()
	_title_bg.color = Color(0.02, 0.02, 0.03)
	_title_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_title_bg)
	_chart = preload("res://scripts/prologue_chart.gd").new()
	_chart.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chart.visible = false
	root.add_child(_chart)
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color(0, 0, 0)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.anchor_left = 0.0; b.anchor_right = 1.0
		b.anchor_top = 0.0 if top else 0.88; b.anchor_bottom = 0.12 if top else 1.0
		root.add_child(b)
		_bars.append(b)
	_caption = _text(root, 25)
	_caption.anchor_left = 0.12; _caption.anchor_right = 0.88
	_caption.anchor_top = 0.885; _caption.anchor_bottom = 0.995
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title = _text(root, 64)
	_title.anchor_left = 0.0; _title.anchor_right = 1.0; _title.anchor_top = 0.38; _title.anchor_bottom = 0.5
	_title.add_theme_color_override("font_color", Color(0.95, 0.82, 0.52))
	_subtitle = _text(root, 24)
	_subtitle.anchor_left = 0.0; _subtitle.anchor_right = 1.0; _subtitle.anchor_top = 0.5; _subtitle.anchor_bottom = 0.57
	_subtitle.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_black)
	_hint = Cine.hint(root)


func _text(parent: Control, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	l.add_theme_color_override("font_outline_color", SHADOW)
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	parent.add_child(l)
	return l
