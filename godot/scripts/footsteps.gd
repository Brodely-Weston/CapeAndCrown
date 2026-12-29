class_name Footsteps
extends Node3D
## Stage 2.53: footsteps. Each time somebody's foot comes down (tread) it is heard: shod or bare by what he has on his feet, on stone, earth, boards or through leaves by where he goes, walking or running
## (assets/audio/region/step_*, tools/audio/build_town_sounds.py). A crowd is not to add up to a din: every step heard makes the next ones for a moment quieter, past a certain number they
## are not heard at all, and there are only so many voices (VOICES) however many people walk. The captain's own have two voices to themselves and count for nothing in that.

const DIR := "res://assets/audio/region/step_%s_%s_%s_%d.ogg"
const TAKES := 4
const NEAR := 15.0              # metres: further off nobody's steps are heard
const VOICES := 7
const COOL := 10.0              # how fast it is forgotten that somebody has just been heard (1/s)
const QUIETER := 3.2            # dB off for each step still ringing
const FULL := 3.4               # so many ringing: no more
const OWN_DB := -13.0
const THEIR_DB := -15.0

var surface := Callable()       # (at: Vector3) -> "stone" | "earth" | "wood" | "leaf"
var heard := 0                  # (tests) steps heard, those left out for the crowd, and the most voices at once
var left_out := 0
var most := 0
var last := ""
var _heat := 0.0
var _own: Array = []
var _all: Array = []
var _last := {}
static var _kept := {}


func _ready() -> void:
	for i in VOICES + 2:
		var a := AudioStreamPlayer3D.new()
		a.bus = "Ambience"
		a.unit_size = 3.0 if i >= 2 else 6.0
		a.max_distance = NEAR + 5.0
		a.attenuation_filter_cutoff_hz = 9000.0
		add_child(a)
		(_own if i < 2 else _all).append(a)


func _process(delta: float) -> void:
	_heat = maxf(0.0, _heat - delta * COOL)


## Which foot he stands on, by how far on he is in his step: a new number each time one comes down.
static func foot(phase: float) -> int:
	return floori((phase / TAU - 0.25) * 2.0)


static func shod(m: Dictionary) -> bool:
	return (m.look.wear as Dictionary).has("feet")


## A foot of his comes down. d: metres from the captain's ears; own: it is the captain's; soft: 0..1, how lightly he goes.
func tread(m: Dictionary, at: Vector3, run: bool, d := 0.0, own := false, soft := 0.0) -> void:
	if not own:
		if d > NEAR: return
		if _heat > FULL * (1.0 - 0.6 * d / NEAR):                # (the nearer ones before those further off)
			left_out += 1
			return
	var on: String = surface.call(at) if surface.is_valid() else "stone"
	var kind := "%s_%s_%s" % ["shoe" if shod(m) else "bare", on, "run" if run else "walk"]
	var take := randi() % TAKES
	if take == int(_last.get(kind, -1)): take = (take + 1) % TAKES
	_last[kind] = take
	last = kind
	var a: AudioStreamPlayer3D = null
	for v: AudioStreamPlayer3D in (_own if own else _all): if not v.playing: a = v; break
	if a == null:
		if not own:
			left_out += 1
			return
		a = _own[heard % 2]
	var name := DIR % ["shoe" if shod(m) else "bare", on, "run" if run else "walk", take]
	if not _kept.has(name): _kept[name] = load(name)
	a.stream = _kept[name]
	a.global_position = at
	a.pitch_scale = randf_range(0.93, 1.07) * (1.18 if m.get("sex", "M") in ["B", "G"] else 1.0)
	a.volume_db = (OWN_DB if own else THEIR_DB - QUIETER * _heat - (4.0 if m.get("sex", "M") in ["B", "G"] else 0.0)) - 9.0 * soft
	a.play()
	heard += 1
	if not own: _heat += 1.0
	var n := 0
	for v: AudioStreamPlayer3D in _all: if v.playing: n += 1
	most = maxi(most, n)
