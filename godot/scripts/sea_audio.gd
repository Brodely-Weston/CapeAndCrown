extends Node3D
## The sound of the open sea round the camera: a seamless bed of distant surf (assets/audio/sea_loop.wav),
## with single waves washing and breaking now here, now there (wave_0..4.wav), never the same twice running,
## at random pitch and loudness. Rougher weather and a stronger wind bring bigger, more frequent waves.
## Sounds are made by tools/audio/build_sea_sounds.py.

const BED := preload("res://assets/audio/sea_loop.wav")
const WAVES := [preload("res://assets/audio/wave_0.wav"), preload("res://assets/audio/wave_1.wav"), preload("res://assets/audio/wave_2.wav"),
	preload("res://assets/audio/wave_3.wav"), preload("res://assets/audio/wave_4.wav")]

var camera: Camera3D
var _bed: AudioStreamPlayer
var _next := 1.0
var _recent: Array = []          # the last few waves
var _more: Array = []            # Stage 1.90: four more of them
var _duck := 0.0                 # dB the sea draws back while there is a tune
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_more = WAVES + range(4).map(func(i: int) -> AudioStream: return load("res://assets/audio/region/swell_%d.ogg" % i))
	_bed = AudioStreamPlayer.new()
	_bed.bus = "Ambience"
	_bed.stream = Looping.loop(BED)
	_bed.volume_db = -14.0
	add_child(_bed)
	_bed.play(_rng.randf() * 20.0)


## 0 = glassy calm .. 1 = full storm, from the weather and wind where the camera is.
func _roughness() -> float:
	if camera == null:
		return 0.3
	var c := camera.global_position
	var w := World.wind_at(c.x, c.z)
	return clampf(Weather.local * 0.6 + smoothstep(0.4, 1.9, w.y) * 0.5, 0.0, 1.0)


func _process(delta: float) -> void:
	var r := _roughness()
	_bed.volume_db = lerpf(_bed.volume_db, lerpf(-16.0, -6.0, r) + _duck, minf(1.0, delta))
	_duck = move_toward(_duck, -7.0 if Music.playing() else 0.0, delta * 4.0)
	_next -= delta
	if _next > 0.0 or camera == null or Music.playing():
		return
	# the next wave: sooner and louder in rough water; never the same sound twice in a row
	_next = _rng.randf_range(2.2, 6.5) * lerpf(1.25, 0.55, r)
	var k := _rng.randi() % _more.size()
	while k in _recent: k = (k + 1) % _more.size()
	_recent.append(k)
	if _recent.size() > 4: _recent.pop_front()
	var p := AudioStreamPlayer3D.new()
	p.bus = "Ambience"
	p.stream = _more[k]
	p.unit_size = 18.0
	p.max_distance = 400.0
	p.volume_db = _rng.randf_range(-10.0, -3.0) + r * 4.0
	p.pitch_scale = _rng.randf_range(0.85, 1.12)
	add_child(p)
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(10.0, 45.0)
	var c := camera.global_position
	p.global_position = Vector3(c.x + cos(a) * d, 0.0, c.z + sin(a) * d)
	p.play()
	p.finished.connect(p.queue_free)
