extends Node3D
## Stage 1.72: the sound of the world's shores, over the sea's own (sea_audio.gd). Near land, a seamless bed for its
## kind and the hour (woods, jungle, palms, desert, ice; crickets and frogs after dark) and a harbour's bustle near a
## town by day; now and then a single sound from somewhere about the ship -- gulls, parrots, seals, a whale's blow, ice
## cracking, a church or temple bell; and, when no tune is playing, a phrase of the country's own music from the shore.
## What is heard where: scripts/regions.gd. Everything is on the Ambience bus; it is the scene's, so it holds in a pause.

const DIR := "res://assets/audio/region/%s.ogg"
const LAND_NEAR := 70.0          # metres off the coast: the land at its loudest
const LAND_FAR := 1100.0         # and no longer heard
const TOWN_NEAR := 90.0          # metres off the quay: the harbour at its loudest (Stage 1.90: and gone a little way out)
const TOWN_FAR := {"capital": 230.0, "port": 200.0, "village": 150.0}
const TOWN_LOUD := {"capital": 1.0, "port": 0.8, "village": 0.35}
const BED_DB := -3.0
const KIND_REST := 100.0         # seconds before a kind of sound is as likely again as it was...
const KIND_LEAST := 30.0         # ...and before it is heard again at all, if there is anything else
const SEABIRDS := 10             # Stage 2.59: calls of gulls (tools/audio/build_seabirds.py), one now and then under way, none again till the others have been heard
const SEABIRD_WAIT := Vector2(40.0, 110.0)
const SHORE_MUSIC_WAIT := Vector2(45.0, 130.0)

var camera: Camera3D
var ashore := false              # on foot in a town scene: `port` is where we are, not the camera's place
var port := {}
var indoors := false
var near_quay := 1.0             # ashore: 1 on the quay, 0 well inland of it (Stage 1.82: no harbour crowd in the market square)
var tavern := 0.0                # ashore: how full the tavern is that we are in
var region := "ocean"
var land := "woods"
var near_land := 0.0             # 0..1
var near_town := 0.0
var town := {}                   # the nearest port, town_d metres off
var town_d := INF
var _beds := {}                  # name -> AudioStreamPlayer
var _look := 0.0
var _call := 4.0
var _music := 12.0
var _bird := 18.0
var _birds_left: Array = []
var _heard := {}                 # kind (its first take) and take -> when it was last heard (seconds)
var _t := 0.0
var _duck := 1.0                 # 0 while there is a tune
var _shore: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func _here() -> Vector2:
	if ashore: return Vector2(port.dock[0], port.dock[1])
	var c := camera.global_position
	return Vector2(c.x, c.z)


## Where are we, and what is near? (Four times a second is plenty.)
func look() -> void:
	var at := _here()
	var n := Regions.nearest_port(at)
	town = n[0]
	town_d = n[1]
	region = Regions.at_place(at)
	land = Regions.habitat(at, region)
	near_land = 0.45 if ashore else 1.0 - smoothstep(LAND_NEAR, LAND_FAR, World.coast_distance(at.x, at.y))
	if land == "ice": near_land = maxf(near_land, 0.6)      # the ice is land enough
	var far: float = TOWN_FAR.get(town.kind, 500.0)
	near_town = (1.0 if ashore else 1.0 - smoothstep(TOWN_NEAR, far, town_d)) * float(TOWN_LOUD.get(town.kind, 0.6))


static func hour_kind(minutes: float) -> String:
	var h := minutes / 60.0
	if h < 4.8 or h >= 20.5: return "n"
	return "t" if h < 7.5 or h >= 18.0 else "d"


## The beds wanted now: {name: loudness 0..1}
func wanted() -> Dictionary:
	var out := {}
	var night := hour_kind(Game.minutes) == "n"
	var calm := 1.0 - 0.75 * clampf(World.storm, 0.0, 1.0)     # rain and gale drown the birds and the crickets
	match land:
		"woods": out["woods_night" if night else "woods_day"] = near_land * calm
		"jungle": out["jungle_night" if night else "jungle_day"] = near_land * calm
		"palm":
			out["palm_shore"] = near_land * calm
			if night: out["jungle_night"] = near_land * calm * 0.35
		"dry":
			out["dry_wind"] = near_land
			if night: out["woods_night"] = near_land * calm * 0.35
		"ice": out["ice_wind"] = near_land
	if near_town > 0.0 and not night:
		out["harbour"] = near_town * (near_quay if ashore else 1.0) * (1.0 if hour_kind(Game.minutes) == "d" else 0.6) * lerpf(0.5, 1.0, calm)
	for k in out.keys():
		if out[k] < 0.02: out.erase(k)
		elif indoors: out[k] *= 0.3
	if tavern > 0.0: out["tavern"] = lerpf(0.3, 1.0, tavern)
	return out


func _process(delta: float) -> void:
	if camera == null: return
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		look()
	_t += delta
	_duck = move_toward(_duck, 0.0 if Music.playing() else 1.0, delta * 0.5)
	var want := wanted()
	for k in want:
		if not _beds.has(k):
			var s: AudioStreamOggVorbis = load(DIR % k)
			s.loop = true
			var p := AudioStreamPlayer.new()
			p.bus = "Ambience"
			p.stream = s
			p.volume_db = -60.0
			add_child(p)
			p.play(_rng.randf() * 30.0)
			_beds[k] = p
	for k in _beds.keys():
		var p: AudioStreamPlayer = _beds[k]
		var v := db_to_linear(p.volume_db)
		v = move_toward(v, float(want.get(k, 0.0)) * _duck * db_to_linear(BED_DB), delta * (0.6 if k in ["tavern", "harbour"] else 0.25))
		if v <= 0.001 and not want.has(k):
			p.queue_free()
			_beds.erase(k)
		else:
			p.volume_db = linear_to_db(maxf(v, 0.001))
	_call -= delta
	if _call <= 0.0:
		_call = _rng.randf_range(6.0, 21.0)
		var c := pick_call() if Music.let_ambient() else {}
		if not c.is_empty(): _sound(c)
	_bird -= delta
	if _bird <= 0.0:
		_bird = _rng.randf_range(SEABIRD_WAIT.x, SEABIRD_WAIT.y)
		if hour_kind(Game.minutes) != "n" and World.storm < 0.6 and not indoors and Music.let_ambient(): seabird()
	_music -= delta
	if _music <= 0.0:
		_music = _rng.randf_range(SHORE_MUSIC_WAIT.x, SHORE_MUSIC_WAIT.y)
		if near_town > 0.12 and World.storm < 0.35 and not indoors and Music.let_ambient():
			_from_shore()


## The single sounds that belong here and now.
func calls_here() -> Array:
	var out: Array = []
	var now := hour_kind(Game.minutes)
	var at := _here()
	var lat := World.latitude(at.y)
	var coast := 60.0 if ashore else World.coast_distance(at.x, at.y)
	for c in Regions.CALLS:
		if not (now in String(c.when)): continue
		if c.has("in") and not (region in c["in"]): continue
		if c.has("not_in") and region in c.not_in: continue
		if c.has("habitat") and c.habitat != land: continue
		if c.has("lat") and (lat < c.lat[0] or lat > c.lat[1]): continue
		if c.has("abslat") and (absf(lat) < c.abslat[0] or absf(lat) > c.abslat[1]): continue
		if c.has("calm") and World.storm > 0.2: continue
		match c.where:
			"shore": if coast > c.within or land == "ice" and not c.has("high"): continue
			"town": if (0.0 if ashore else town_d) > minf(c.within, 330.0) or c.get("not_village", false) and town.kind == "village": continue
			"sea": if ashore or coast < c.off or land == "ice": continue
			"ice": if land != "ice": continue
		out.append(c)
	return out


func pick_call() -> Dictionary:
	if World.storm > 0.6: return {}
	var pool := calls_here()
	var total := 1.0                               # (a share of silence: a lone kind of sound mustn't tick like a clock)
	for c in pool: total += c.w * fresh(c.s[0])
	var r := _rng.randf() * total
	for c in pool:
		r -= c.w * fresh(c.s[0])
		if r <= 0.0: return c
	return {}


## How likely a kind of sound is again (0..1), by how long since it was heard.
func fresh(kind: String) -> float:
	var ago: float = _t - float(_heard.get("*" + kind, -1000.0))
	return 0.0 if ago < KIND_LEAST else clampf(ago / KIND_REST, 0.05, 1.0)


## A take of it: the one not heard for longest, or the next to that.
func take_of(names: Array) -> String:
	var l := names.duplicate()
	l.sort_custom(func(a: String, b: String) -> bool: return float(_heard.get(a, -1000.0 - hash(a) % 97)) < float(_heard.get(b, -1000.0 - hash(b) % 97)))
	return l[_rng.randi() % maxi(1, mini(2, l.size() - 1))]


func _sound(c: Dictionary) -> void:
	var names: Array = c.s
	var id := take_of(names)
	_heard["*" + String(names[0])] = _t
	_heard[id] = _t
	var p := _player3d(id)
	Music.ambient(p.stream.get_length())
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(18.0, 60.0)
	var from := camera.global_position
	var to := Vector3(from.x + cos(a) * d, _rng.randf_range(8.0, 22.0) if c.get("high", false) else 2.0, from.z + sin(a) * d)
	if c.where == "town" and not ashore and not id.begins_with("timber"):
		to = from + (Vector3(town.town[0], 0, town.town[1]) - from).limit_length(d + 10.0)      # from the town's side
	elif c.where == "shore" and not c.get("high", false) and not ashore:
		var g := Vector2.ZERO                             # from the land's side
		for k in 8:
			var u := Vector2.from_angle(k * TAU / 8.0)
			g -= u * World.coast_distance(from.x + u.x * 150.0, from.z + u.y * 150.0)
		if g.length() > 1.0: to = from + Vector3(g.normalized().x, 0, g.normalized().y) * d
	p.volume_db = _rng.randf_range(-13.0, -6.0) - (8.0 if indoors else 0.0)
	p.pitch_scale = _rng.randf_range(0.93, 1.07) if not (c.where == "town") else 1.0
	add_child(p)
	p.global_position = to
	p.play()


## One of the ten, from somewhere about the masts or off across the water.
func seabird() -> String:
	if _birds_left.is_empty():
		_birds_left = range(SEABIRDS)
		_birds_left.shuffle()
		if _birds_left[-1] == _heard.get("seabird", -1): _birds_left.push_front(_birds_left.pop_back())
	var k: int = _birds_left.pop_back()
	_heard["seabird"] = k
	_heard["*gull_0"] = _t                          # (and the shore's own gulls hold their peace awhile)
	var id := "seabird_%d" % k
	var p := _player3d(id)
	Music.ambient(p.stream.get_length())
	var a := _rng.randf() * TAU
	p.volume_db = _rng.randf_range(-15.0, -9.0)
	p.pitch_scale = _rng.randf_range(0.94, 1.06)
	add_child(p)
	p.global_position = camera.global_position + Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(16.0, 50.0) + Vector3(0.0, _rng.randf_range(5.0, 20.0), 0.0)
	p.play()
	return id


func _player3d(id: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "Ambience"
	p.stream = load(DIR % id)
	p.unit_size = 22.0
	p.max_distance = 600.0
	p.finished.connect(p.queue_free)
	return p


## Someone is playing ashore. (The next tune of the background music waits until they have done.)
func _from_shore() -> void:
	var r := Regions.of_port(town)
	if not Regions.SHORE.has(r) or is_instance_valid(_shore): return
	_shore = _player3d("shore_" + Regions.SHORE[r])
	_shore.unit_size = 30.0
	_shore.volume_db = lerpf(-16.0, -7.0, clampf(near_town, 0.0, 1.0))
	add_child(_shore)
	var from := camera.global_position
	if ashore:
		var a := _rng.randf() * TAU
		_shore.global_position = from + Vector3(cos(a), 0.1, sin(a)) * 40.0
	else:
		_shore.global_position = from + (Vector3(town.town[0], 4.0, town.town[1]) - from).limit_length(45.0)
	_shore.play()
	Music.guest(_shore, _shore.stream.get_length())
	Music.ambient(_shore.stream.get_length())
