extends Node3D
## The sound of the open sea round the camera: a seamless bed of distant surf (assets/audio/sea_loop.wav), with single waves washing and breaking now here, now there
## (wave_0..4.wav, swell_0..3.ogg), never the same twice running, at random pitch and loudness. Rougher weather and a stronger wind bring bigger, more frequent waves.
## Stage 2.21: the sea is always there. It is on a bus of its own (Sea; Settings: Sea) and takes no turns with the music, the birds or the crew: whatever else is heard, the waves are.
## And the ship is heard in it: the rush of water along her side, louder and higher the faster she goes (bow_wash.wav), its lapping (hull_lap), and her bow plunging when it blows (plunge_*).
## Sounds are made by tools/audio/build_sea_sounds.py.

const BED := preload("res://assets/audio/sea_loop.wav")
const WASH := preload("res://assets/audio/bow_wash.wav")
const WAVES := [preload("res://assets/audio/wave_0.wav"), preload("res://assets/audio/wave_1.wav"), preload("res://assets/audio/wave_2.wav"),
	preload("res://assets/audio/wave_3.wav"), preload("res://assets/audio/wave_4.wav")]
const SWELLS := 4
const LAPS := 3
const PLUNGES := 3

var camera: Camera3D
var ship: Node3D                 # ours (scripts/ship.gd); null: only the sea
var heard := 0                   # (tests: single waves so far)
var heard_bow := 0
var _bed: AudioStreamPlayer
var _wash: AudioStreamPlayer
var _next := 1.0
var _lap := 3.0
var _recent: Array = []          # the last few waves
var _all: Array = []             # the waves and the swells
var _lapping: Array = []
var _plunging: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_all = WAVES + range(SWELLS).map(func(i: int) -> AudioStream: return load("res://assets/audio/region/swell_%d.ogg" % i))
	_lapping = range(LAPS).map(func(i: int) -> AudioStream: return load("res://assets/audio/region/hull_lap_%d.ogg" % i))
	_plunging = range(PLUNGES).map(func(i: int) -> AudioStream: return load("res://assets/audio/plunge_%d.wav" % i))
	_bed = _loop(BED, -13.0)
	_wash = _loop(WASH, -60.0)
	if ship and ship.has_signal("slammed"): ship.slammed.connect(_plunge)


func _loop(s: AudioStreamWAV, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Sea"
	p.stream = Looping.loop(s)
	p.volume_db = db
	add_child(p)
	p.play(_rng.randf() * 15.0)
	return p


## 0 = glassy calm .. 1 = full storm, from the weather and wind where the camera is.
func _roughness() -> float:
	if camera == null:
		return 0.3
	var c := camera.global_position
	var w := World.wind_at(c.x, c.z)
	return clampf(Weather.local * 0.6 + smoothstep(0.4, 1.9, w.y) * 0.5, 0.0, 1.0)


func _process(delta: float) -> void:
	var r := _roughness()
	_bed.volume_db = lerpf(_bed.volume_db, lerpf(-13.0, -4.0, r), minf(1.0, delta))
	_along_her_side(delta, r)
	_next -= delta
	if _next > 0.0 or camera == null: return
	# the next wave: sooner and louder in rough water; never the same sound twice in a row
	_next = _rng.randf_range(2.2, 6.5) * lerpf(1.25, 0.55, r)
	var k := _rng.randi() % _all.size()
	while k in _recent: k = (k + 1) % _all.size()
	_recent.append(k)
	if _recent.size() > 4: _recent.pop_front()
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(10.0, 45.0)
	var c := camera.global_position
	_once(_all[k], Vector3(c.x + cos(a) * d, 0.0, c.z + sin(a) * d), 18.0, _rng.randf_range(-9.0, -2.0) + r * 4.0, _rng.randf_range(0.85, 1.12))
	heard += 1


## How loud the water is along her side (dB), and at what pitch, at this speed (m/s): nothing while she lies still.
static func wash(speed: float) -> Array:
	var v := absf(speed)
	return [-60.0, 0.8] if v < 0.4 else [lerpf(-27.0, -9.0, clampf(sqrt(v / 14.0), 0.0, 1.0)), lerpf(0.80, 1.18, clampf(v / 14.0, 0.0, 1.0))]


func _along_her_side(delta: float, r: float) -> void:
	var here: bool = ship != null and is_instance_valid(ship) and camera != null and not bool(ship.get("docked"))
	var far: float = camera.global_position.distance_to(ship.global_position) if here else INF
	var w := wash(float(ship.get("speed")) if here else 0.0)
	var want: float = float(w[0]) - 14.0 * smoothstep(40.0, 220.0, far) if far < 300.0 else -60.0
	_wash.volume_db = move_toward(_wash.volume_db, maxf(want, -60.0), delta * 14.0)
	_wash.pitch_scale = move_toward(_wash.pitch_scale, float(w[1]), delta * 0.12)
	_lap -= delta
	if _lap > 0.0 or far > 200.0: return
	_lap = _rng.randf_range(3.5, 9.0) * lerpf(1.2, 0.6, r)
	var L := float(ship.get("length"))
	var fwd := Vector3(-sin(ship.rotation.y), 0.0, -cos(ship.rotation.y))
	_once(_lapping[_rng.randi() % LAPS], ship.global_position + fwd * L * _rng.randf_range(-0.4, 0.4), 45.0, -11.0 + _rng.randf_range(-3.0, 1.0), _rng.randf_range(0.9, 1.1))


## Her bow comes down on the water (Ship.slammed, Stage 2.84: it had been heard at random moments).
func _plunge(at: Vector3, hard: float) -> void:
	if camera == null or camera.global_position.distance_to(at) > 220.0: return
	heard_bow += 1
	_once(_plunging[_rng.randi() % PLUNGES], at, 45.0, lerpf(-17.0, -4.0, clampf(hard, 0.0, 1.0)) + _rng.randf_range(-1.5, 1.0), _rng.randf_range(0.85, 1.1) * clampf(1.25 - float(ship.get("length")) * 0.007, 0.8, 1.2))


func _once(s: AudioStream, at: Vector3, size: float, db: float, pitch: float) -> void:
	var p := AudioStreamPlayer3D.new()
	p.bus = "Sea"
	p.stream = s
	p.unit_size = size
	p.max_distance = 400.0
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
