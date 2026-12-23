extends Node3D
## Stage 1.90: life aboard. The ship's own noises -- timbers, canvas, blocks, water along her side -- and now and then her crew: a few
## words, a call along the deck, a laugh, a pull on a rope, somebody whistling. Quieter than people are in a town; from the captain's
## own eyes, among them, a good deal nearer. Only when no tune is playing (Music.let_ambient), never the same one twice in a while.

const SHIP := {"ship_creak": 4, "hull_lap": 3, "block": 2, "sail_flap": 3}
const CREW := {"crew_talk": 6, "crew_call": 2, "crew_laugh": 2, "crew_whistle": 2, "crew_haul": 1}
const LIKELY := {"ship_creak": 3.0, "hull_lap": 2.0, "block": 1.0, "sail_flap": 1.0, "crew_talk": 5.0, "crew_call": 1.2, "crew_laugh": 1.2, "crew_whistle": 0.8, "crew_haul": 0.8}
const CREW_DB := -17.0           # from outside; a word in the street is -9
const CREW_DB_NEAR := -10.5      # from his own eyes
const SHIP_DB := -19.0
const SHIP_DB_NEAR := -12.0

var main: Node3D
var ship: Ship
var _crew_in := 14.0
var _ship_in := 5.0
var _recent: Array = []
var _rng := RandomNumberGenerator.new()
var said := 0                    # (tests)


func _ready() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	if ship.docked or ship.wrecked or main.cine_focus != null or main.boarding.active: return
	_crew_in -= delta
	_ship_in -= delta
	if _ship_in <= 0.0:
		_ship_in = _rng.randf_range(7.0, 19.0) * lerpf(1.1, 0.6, clampf(World.storm, 0.0, 1.0))
		if Music.let_ambient(): play(SHIP)
	if _crew_in <= 0.0:
		_crew_in = _rng.randf_range(24.0, 70.0)
		if ship.crew_count >= 3 and World.storm < 0.75 and Music.let_ambient(): play(CREW)


func play(from: Dictionary) -> void:
	var all: Array = []
	var total := 0.0
	for kind: String in from:
		if kind == "sail_flap" and (ship.sail_set < 0.1 or ship.efficiency > 0.75 and World.storm < 0.3): continue      # (a sail that draws is quiet)
		if kind == "hull_lap" and absf(ship.speed) < 1.0: continue
		if kind == "crew_haul" and ship.sail_set > ship.sail / 3.0 - 0.02: continue                              # (they pull when there is something to pull on)
		for i in int(from[kind]):
			var id := "%s_%d" % [kind, i] if int(from[kind]) > 1 else kind
			if id in _recent: continue
			var w: float = LIKELY[kind] / float(from[kind])
			all.append([id, w])
			total += w
	var r := _rng.randf() * total
	for e: Array in all:
		r -= e[1]
		if r <= 0.0:
			_sound(e[0], from == CREW)
			return


func _sound(id: String, crew: bool) -> void:
	_recent.append(id)
	if _recent.size() > 9: _recent.pop_front()
	var p := AudioStreamPlayer3D.new()
	p.bus = "Ambience"
	p.stream = load("res://assets/audio/region/%s.ogg" % id)
	p.unit_size = 80.0
	p.max_distance = 600.0
	var near: bool = main.rig.first_person
	p.volume_db = ((CREW_DB_NEAR if near else CREW_DB) if crew else (SHIP_DB_NEAR if near else SHIP_DB)) + _rng.randf_range(-2.5, 1.0)
	p.pitch_scale = _rng.randf_range(0.92, 1.08)
	add_child(p)
	p.global_position = ship.global_position + ship.forward() * _rng.randf_range(-0.4, 0.4) * ship.length + ship.left() * _rng.randf_range(-0.4, 0.4) * ship.beam + Vector3.UP * 2.5
	p.finished.connect(p.queue_free)
	p.play()
	Music.ambient(p.stream.get_length())
	if crew: said += 1
