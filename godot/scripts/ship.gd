class_name Ship
extends Node3D
## A ship: wind (and oar) driven movement with momentum, steering, hull collision against land and
## harbour structures, wave motion and sail/flag animation. Handling comes from data/ships.json.
## Heading convention: rotation.y; forward is -Z, i.e. Vector3(-sin(h), 0, -cos(h)).

signal ran_aground

var type_id := "lightCaravel"
var stats: Dictionary = {}
var length := 18.0
var beam := 5.0
var rig := "lateen"
var max_speed := 22.0
var oar_speed := 0.0

var heading := 0.0
var speed := 0.0
var sail := 0                 # ordered sail: 0 = furled ... 3 = full
var sail_set := 0.0           # actual sail deployed 0..1 (crew takes time to set or furl sail)
var turn_input := 0.0         # helm input: +1 = wheel to port (left), -1 = to starboard (right)
var helm := 0.0               # helm (tiller / whipstaff) position -1..1; drifts back amidships when released
var rudder := 0.0             # rudder angle -1..1, lags behind the wheel
var yaw_rate := 0.0           # current turning speed (rad/s): the hull swings round with inertia
var steering := "tiller"      # historical steering gear for this hull (see data/ships.json)
var rowing := false
var stamina := 1.0            # rowers' strength 0..1
var efficiency := 0.0
var wind_rel := 0.0
var docked := false
var placeholder := false      # true when the model is a stand-in for this hull type

var _heel := 0.0
var _bump_cd := 0.0
var _sails: Array = []
var _flag_pole: Node3D
var _ensign_pole: Node3D
var _belly := 1.0
var _rudder: Node3D
var _rudder_basis := Basis()
var tiller: Node3D
var crew: Node3D

const HELM_RATE := 0.75       # helm travel per second while A/D is held (full over in ~1.3 s)
const HELM_RETURN := 0.45     # helm drifts back amidships this fast when released
const RUDDER_RATE := 0.8      # rudder follows the helm this fast
const RUDDER_MAX := 0.6       # rudder angle at full helm (rad, ~34 degrees)

const POINTS_OF_SAIL := {
	"square": [[0, 0.85], [45, 1.0], [90, 0.85], [115, 0.5], [135, 0.15], [180, 0.06]],
	"lateen": [[0, 0.68], [45, 0.85], [90, 1.0], [120, 0.82], [140, 0.48], [160, 0.14], [180, 0.06]],
}


func _ready() -> void:
	var model := $Model
	ToonMaterials.apply(model)
	for n in ["Main", "Mizzen"]:
		var piv := model.find_child("Pivot_" + n, true, false) as Node3D
		var s := model.find_child("Sail_" + n, true, false) as Node3D
		if piv and s:
			_sails.append({"pivot": piv, "sail": s})
	_flag_pole = model.find_child("FlagPole", true, false)
	_rudder = model.find_child("Rudder", true, false)
	if _rudder:
		_rudder_basis = _rudder.basis
	tiller = model.find_child("Tiller", true, false)
	_ensign_pole = model.find_child("EnsignPole", true, false)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		if nm.begins_with("Sail") or nm.begins_with("Flag") or nm.begins_with("Pennant") or nm.begins_with("Ensign"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	crew = preload("res://scripts/crew.gd").new()
	model.add_child(crew)
	crew.setup(self)
	configure(type_id)


## Apply a ship type from data/ships.json. Types without their own model use the caravel scaled to size.
func configure(id: String) -> void:
	type_id = id
	stats = World.ships[id]
	length = float(stats.length)
	beam = float(stats.beam)
	rig = stats.rig
	max_speed = float(stats.speed)
	oar_speed = float(stats.oar_speed)
	steering = stats.get("steering", "tiller")
	if oar_speed <= 0.0:
		rowing = false
	placeholder = id != "lightCaravel"
	var sx := beam / 5.0
	var sz := length / 18.0
	$Model.scale = Vector3(sx, minf(1.35, (sx + sz) * 0.5), sz)
	if crew:
		crew.scale = Vector3.ONE / $Model.scale  # keep people life-size on stand-in hulls


static func sail_efficiency(rig_type: String, rel: float) -> float:
	if rig_type == "mixed":
		return (sail_efficiency("square", rel) + sail_efficiency("lateen", rel)) * 0.5
	var deg := absf(rad_to_deg(rel))
	var table: Array = POINTS_OF_SAIL[rig_type]
	for i in range(1, table.size()):
		if deg <= table[i][0]:
			var a: Array = table[i - 1]
			var b: Array = table[i]
			return lerpf(a[1], b[1], (deg - a[0]) / float(b[0] - a[0]))
	return table[-1][1]


static func point_of_sail_name(rel: float) -> String:
	var deg := absf(rad_to_deg(rel))
	if deg < 30: return "Running"
	if deg < 70: return "Broad reach"
	if deg < 110: return "Beam reach"
	if deg < 140: return "Close-hauled"
	return "In irons!"


func forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func left() -> Vector3:
	return Vector3(-cos(heading), 0.0, sin(heading))


func toggle_oars() -> bool:
	if oar_speed <= 0.0 or docked:
		return false
	rowing = not rowing
	return true


func _physics_process(delta: float) -> void:
	var w := World.wind_at(position.x, position.z)
	wind_rel = angle_difference(w.x, heading)
	efficiency = sail_efficiency(rig, wind_rel)
	if docked:
		speed = 0.0
		sail_set = 0.0
	else:
		_move(delta, w)
	_update_pose(delta)
	_update_rigging(delta)


func _move(delta: float, w: Vector2) -> void:
	# the crew sets or furls sail gradually
	sail_set = move_toward(sail_set, sail / 3.0, delta * float(stats.sail_rate))
	var v_sail := max_speed * efficiency * sail_set * w.y
	var v_oar := 0.0
	if rowing:
		v_oar = oar_speed * (0.45 + 0.55 * stamina)
		stamina = maxf(0.0, stamina - delta / float(stats.oar_endurance))
	elif oar_speed > 0.0:
		stamina = minf(1.0, stamina + delta / (float(stats.oar_endurance) * 0.6))
	var target := maxf(v_sail, v_oar) + 0.25 * minf(v_sail, v_oar)
	# momentum: heavier hulls gain and lose way more slowly
	var rate := float(stats.accel) if target > speed else float(stats.accel) * 0.55
	speed = lerpf(speed, target, 1.0 - exp(-rate * delta))
	# helm -> rudder -> yaw rate -> heading, each with its own delay
	if turn_input != 0.0:
		helm = clampf(helm + turn_input * HELM_RATE * delta, -1.0, 1.0)
	else:
		helm = move_toward(helm, 0.0, HELM_RETURN * delta)
	rudder = move_toward(rudder, helm, RUDDER_RATE * delta)
	# steering needs water flowing past the rudder; oars let galleys pivot at low speed
	var authority := clampf(absf(speed) / (0.35 * max_speed), 0.15, 1.0)
	if rowing:
		authority = maxf(authority, 0.8) * 1.25
	var target_rate := rudder * float(stats.turn) * 0.45 * authority
	var inertia := 1.5 / (1.0 + float(stats.tons) / 120.0)   # heavy hulls are slow to start (and stop) turning
	if rowing:
		inertia *= 1.6
	yaw_rate = lerpf(yaw_rate, target_rate, 1.0 - exp(-inertia * delta))
	heading = wrapf(heading + yaw_rate * delta, -PI, PI)
	var fwd := forward()
	var next := Vector2(position.x + fwd.x * speed * delta, position.z + fwd.z * speed * delta)
	_bump_cd -= delta
	if World.hull_blocked(next, heading, length, beam):
		if absf(speed) > 6.0 and _bump_cd <= 0.0:
			_bump_cd = 2.0
			ran_aground.emit()
		speed = -signf(speed) * minf(absf(speed) * 0.2, 1.5)
		# ease out of the obstacle if we are already touching it
		var back := Vector2(position.x - fwd.x * 0.4, position.z - fwd.z * 0.4)
		if not World.hull_blocked(back, heading, length, beam):
			position.x = back.x
			position.z = back.y
	else:
		position.x = next.x
		position.z = next.y


func _update_pose(delta: float) -> void:
	var t := World.time
	var fwd := forward()
	var lft := left()
	var x := position.x
	var z := position.z
	var wh := World.wave_height(x, z, t)
	var hf := World.wave_height(x + fwd.x * length * 0.4, z + fwd.z * length * 0.4, t)
	var hb := World.wave_height(x - fwd.x * length * 0.4, z - fwd.z * length * 0.4, t)
	var hl := World.wave_height(x + lft.x * beam, z + lft.z * beam, t)
	var hr := World.wave_height(x - lft.x * beam, z - lft.z * beam, t)
	_heel = lerpf(_heel, clampf(-yaw_rate * speed * 0.04, -0.12, 0.12), minf(1.0, delta * 1.5))
	position.y = lerpf(position.y, wh * 0.8 - 0.3, minf(1.0, delta * 4.0))
	var pitch := atan2(hf - hb, length * 0.8) * 0.8
	var roll := atan2(hr - hl, beam * 2.0) * 0.5 + _heel
	rotation = Vector3(lerp_angle(rotation.x, pitch, minf(1.0, delta * 3.0)), heading, lerp_angle(rotation.z, roll, minf(1.0, delta * 3.0)))


func _update_rigging(delta: float) -> void:
	var reef := 0.12 + 0.88 * sail_set
	var s_rel := sin(wind_rel)
	if absf(s_rel) > 0.15:
		_belly = signf(s_rel)
	for s in _sails:
		var node: Node3D = s.sail
		var sc := node.scale
		sc.y = reef
		sc.x = move_toward(sc.x, _belly, delta * 1.5)
		if absf(sc.x) < 0.05:
			sc.x = 0.05 * _belly
		node.scale = sc
		var brace := _belly * lerpf(0.12, 1.05, 1.0 - absf(wind_rel) / PI)
		var piv: Node3D = s.pivot
		piv.rotation.y = lerp_angle(piv.rotation.y, brace, minf(1.0, delta * 1.5))
	if _rudder:
		# blade swings to port for a port turn; the tiller (same stock) swings the other way
		_rudder.basis = _rudder_basis * Basis(Vector3.UP, -rudder * RUDDER_MAX)
	var flag_angle := -wind_rel + PI / 2.0
	if _flag_pole:
		_flag_pole.rotation.y = lerp_angle(_flag_pole.rotation.y, flag_angle, minf(1.0, delta * 3.0))
	if _ensign_pole:
		_ensign_pole.rotation.y = lerp_angle(_ensign_pole.rotation.y, flag_angle, minf(1.0, delta * 3.0))


## Berth beside a port's pier, bow to seaward, sails furled.
func dock_at_port(port: Dictionary) -> void:
	var b: Dictionary = World.find_berth(port, length, beam)
	heading = b.heading
	position = Vector3(b.pos.x, World.wave_height(b.pos.x, b.pos.y) * 0.8 - 0.3, b.pos.y)
	rotation = Vector3(0, heading, 0)
	speed = 0.0
	sail = 0
	sail_set = 0.0
	rowing = false
	helm = 0.0
	rudder = 0.0
	yaw_rate = 0.0
	docked = true
