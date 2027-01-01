class_name Ship
extends Node3D
## A ship: wind (and oar) driven movement with momentum, steering, hull collision against land and
## harbour structures, wave motion and sail/flag animation. Handling comes from data/ships.json.
## Heading convention: rotation.y; forward is -Z, i.e. Vector3(-sin(h), 0, -cos(h)).

signal ran_aground
signal damaged(amount: float)
signal sank
signal slammed(at: Vector3, hard: float)                     # Stage 2.84: her bow has come down on the water
signal struck(at: Vector3, impact: float, damage: float)   # hull hit land or a harbour structure

var type_id := "barca"           # the starter ship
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
var hp := 100.0               # hull durability left (data/ships.json hull_hp); repaired in port
var max_hp := 100.0
var crew_count := 0           # hands aboard (crew_min..crew_max in data/ships.json); the deck shows that share
var crew_mix: Dictionary = {}  # who they are: crew type id -> hands (data/crew_types.json); crew_count is their sum
var crew_sail := 1.0          # how quickly sail is set or furled (crew skill)
var crew_turn := 1.0          # how smartly she is put about (crew skill)
var rig_state := 1.0         # her sails and rigging: 1 whole, less as shot tears them (Combat, Stage 1.93)
var tow_drag := 1.0           # Stage 2.63: what is left of her way with a wreck behind her (Wrecks.drag)
var crew_speed := 1.0         # speed multiplier from how well she is manned (crew_effect)
var crew_reload := 1.0        # gun reload time multiplier from manning and skill
var undermanned := false      # fewer than CREW_TO_SAIL of her complement: she cannot make sail or row
var wrecked := false          # hull stove in: she wallows low in the water, dead in the water, until rescued
var placeholder := false      # every hull type has its own model now; kept for the HUD

var _heel := 0.0               # (kept for saves and the HUD) the steady heel the ship is settling toward
var _roll := 0.0               # Stage 1.33: the hull rolls, pitches and heaves as a damped spring toward what the
var _roll_v := 0.0             # waves, the wind in her sails and the turn ask of her, so she lists, swings back
var _pitch := 0.0              # past upright and sways on, instead of sitting glued to the water
var _pitch_v := 0.0
var _heave_v := 0.0
var held := false              # Stage 1.31: lashed alongside another ship in a boarding (scripts/boarding.gd)
var _gun := 1.0                # her rail's height above the waterline amidships (Ship.gunwale)
var _yaw_sway := 0.0           # a little yaw that comes with the rolling (only the model; the course is unchanged)
var drift := Vector2.ZERO      # the current she is being carried by (world units/s), for the HUD
var _sink := 0.0              # 0 = afloat .. 1 = settled as a wreck
var _jolt := Vector2.ZERO     # pitch, roll kick from an impact, dying away
var _bump_cd := 0.0
var _sails: Array = []
var _flag_pole: Node3D
var _flag_poles: Array = []
var _ensign_pole: Node3D
var whipstaff: Node3D
var wheel: Node3D              # Stage 2.24: a steering wheel (ships of the 18th century)
var _lines: Array = []        # {A, B (model space), r, group}: shrouds, stays, masts the cloth must clear
var _shrouds := {}            # "Main_L" -> shroud mesh (lateen masts cast off the set on the sail's side)
var _ropes: ShipRopes
var _flag_yaw := {}
var _belly := 1.0
var _rudder: Node3D
var _rudder_basis := Basis()
var tiller: Node3D
var crew: Node3D

const LAND_DAMAGE_K := 1.3    # hull points per (m/s over 3)^2 when striking land
const LAND_DAMAGE_CAP := 0.3  # Stage 1.70: ...but never more than this share of her hull at one blow
const SINK_TIME := 9.0        # seconds for a stove-in hull to settle
const HELM_RATE := 0.75       # helm travel per second while A/D is held (full over in ~1.3 s)
const HELM_RETURN := 0.45     # helm drifts back amidships this fast when released
const RUDDER_RATE := 0.8      # rudder follows the helm this fast
const RUDDER_MAX := 0.6       # rudder angle at full helm (rad, ~34 degrees)
const ROLL_MAX := 0.32         # ~18 degrees: the most she will ever heel; no sea in this game can capsize her
const PITCH_MAX := 0.2
const HULL_MASK := Vector2(0.47, 0.45)   # the waterline footprint, as a share of length and beam (a little inside the hull)
const HEEL_K := {"lateen": 0.11, "square": 0.075, "mixed": 0.09, "junk": 0.085}   # heel under full sail with the wind abeam

const POINTS_OF_SAIL := {
	"square": [[0, 0.85], [45, 1.0], [90, 0.85], [115, 0.5], [135, 0.15], [180, 0.06]],
	"lateen": [[0, 0.68], [45, 0.85], [90, 1.0], [120, 0.82], [140, 0.48], [160, 0.14], [180, 0.06]],
	# Stage 1.46: the battened junk sail -- fore-and-aft, so it points nearly as high as a lateen, but the battens hold
	# it flat and square to the wind when running, so it does not lose the lateen's drive before the wind
	"junk": [[0, 0.82], [45, 0.93], [90, 1.0], [120, 0.8], [140, 0.44], [160, 0.13], [180, 0.06]],
}


func _ready() -> void:
	process_priority = -10
	# (Stage 1.35) the player's own ship type, not the scene's default: configure() records its type and crew in Game,
	# and this runs before the sea scene reads them -- the default here was turning every ship back into a barca
	configure(Game.ship_type if World.ships.has(Game.ship_type) else type_id)
	Fleet.changed.connect(show_guns)
	Game.officers_changed.connect(func(): set_crew_mix(crew_mix))


static var _gunwales := {}

## How high her rail stands amidships above the model's waterline (the lowest part of the sheer, from the hull
## mesh; masts and rigging excluded). Cached per type.
static func gunwale(type_id: String, model: Node3D) -> float:
	if _gunwales.has(type_id):
		return _gunwales[type_id]
	var st: Dictionary = World.ships.get(type_id, {})
	var half_b := float(st.get("beam", 5.0)) * 0.5
	var mid := float(st.get("length", 18.0)) * 0.15
	var top := 0.0
	for mi: MeshInstance3D in model.find_children("Hull", "MeshInstance3D", true, false):
		var t := Transform3D()
		var p: Node = mi
		while p != model and p != null:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		for si in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				var w := t * v
				if absf(w.z) < mid and absf(w.x) > half_b * 0.6 and w.y < 6.0:
					top = maxf(top, w.y)
	if top <= 0.0:
		top = 1.0
	_gunwales[type_id] = top
	return top


## The plane of her rail amidships, for the ocean (see hull_masks): height at her centre, and its slope in x and z.
static func rail_plane(node: Node3D, gun: float) -> Vector4:
	var g0 := node.global_transform * Vector3(0.0, gun, 0.0)
	var n := node.global_transform.basis.y.normalized()
	return Vector4(g0.y, n.x / n.y, n.z / n.y, gun)


## The glb for a ship type (data/ships.json "model"): the caravel's own, or one from assets/models/ships/.
static func model_path(id: String) -> String:
	var st: Dictionary = World.ships.get(id, World.ships.lightCaravel)
	return "res://assets/models/%s.glb" % st.get("model", "caravel")


## Apply a ship type from data/ships.json, swapping in that hull's model (and its crew) when it changes.
func configure(id: String) -> void:
	type_id = id
	if Game.ship_type != id:                    # (another ship than the one he had, and nobody has said what she is built of)
		Game.ship_build = {}
		Game.ship_name = ""
		Game.ship_relic = ""
	stats = Shipwright.stats(id, Game.ship_build)
	length = float(stats.length)
	beam = float(stats.beam)
	rig = stats.rig
	max_speed = float(stats.speed)
	oar_speed = float(stats.oar_speed)
	steering = stats.get("steering", "tiller")
	if oar_speed <= 0.0:
		rowing = false
	placeholder = false
	var own: Dictionary = ShipFittings.shape(id, Game.fittings) if Game.ship_type == id else {}          # (Stage 2.44: her armour and sails)
	max_speed = float(stats.speed) * (1.0 + float(ShipFittings.real(own).sail_speed))
	max_hp = ShipFittings.hull(id, Game.ship_build, own)
	hp = minf(Game.ship_hp, max_hp) if Game.ship_hp > 0.0 and Game.ship_type == id else max_hp
	wrecked = false
	_sink = 0.0
	# a full complement for a new ship; the same hands if she is the ship we had
	# a full complement (the starting mix) for a new ship; the same hands if she is the ship we had
	if not Game.crew_mix.is_empty() and Game.ship_type == id:
		crew_mix = Game.crew_mix.duplicate()
	else:
		crew_mix = CrewTypes.make_mix(int(stats.crew_max), "start")
	crew_count = CrewTypes.count(crew_mix)
	Game.crew_mix = crew_mix.duplicate()
	Game.ship_type = id            # the player's ship (this is the only Ship in a game)
	var path := model_path(id)
	var model := get_node_or_null("Model") as Node3D
	if model == null or model.scene_file_path != path or crew == null:
		if model and model.scene_file_path != path:
			remove_child(model)
			model.queue_free()
			model = null
		if model == null:
			model = (load(path) as PackedScene).instantiate() as Node3D
			model.name = "Model"
			add_child(model)
		_bind_model(model)
	# Stage 1.24b: the new crew's handling (speed, sail setting, turning, reloads, whether she can sail at all) —
	# without this a swapped-in ship kept the previous hull's crew factors
	set_crew_mix(crew_mix)
	Shipwright.dress(get_node("Model"), id, Game.ship_build)
	show_gear()
	show_guns()


## Stage 2.44: armour or a sail has been put in or taken out: her figures, with as much of her hull whole as before.
func refit() -> void:
	if Game.ship_type != type_id: return                  # (another hull is on its way: configure)
	var whole := hp / maxf(1.0, max_hp)
	var own := ShipFittings.of(-1)
	max_speed = float(stats.speed) * (1.0 + float(ShipFittings.real(own).sail_speed))
	max_hp = ShipFittings.hull(type_id, Game.ship_build, own)
	hp = max_hp * whole
	Game.ship_hp = hp
	show_gear()


## Stage 1.94: the guns in her cannon slots, on her deck (if her model has places for them); the crew keep clear of them.
func show_guns() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null: return
	var guns := ShipGuns.arm(model, ShipFittings.of(-1), "player")
	if crew: crew.space = DeckSpace.of(type_id, guns, ShipGear.stands(model))


func _bind_model(model: Node3D) -> void:
	_gun = gunwale(type_id, model)
	ToonMaterials.apply(model)
	_sails.clear()
	_flag_yaw.clear()
	_lines.clear()
	_shrouds.clear()
	_lines = SailClear.lines(model)          # standing rigging and masts the sail cloth must stay clear of
	for sh: Node3D in model.find_children("Shrouds_*", "", true, false):
		_shrouds[String(sh.name).substr(8)] = sh                      # "Main_L"
	for piv: Node3D in model.find_children("Pivot_*", "", true, false): _bind_sail(piv)
	if _ropes:
		_ropes.queue_free()
		_ropes = null
	_reeve(model)
	_flag_poles.clear()
	for fp: Node3D in model.find_children("FlagPole*", "", true, false):
		_flag_poles.append(fp)
	_ensign_pole = model.find_child("EnsignPole", true, false)
	if _ensign_pole:
		_flag_poles.append(_ensign_pole)
	_flag_pole = model.find_child("FlagPole", true, false)
	_rudder = model.find_child("Rudder", true, false)
	if _rudder:
		_rudder_basis = _rudder.basis
	tiller = model.find_child("Tiller", true, false)
	whipstaff = model.find_child("Whipstaff", true, false)
	wheel = model.find_child("Wheel", true, false)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		if nm.begins_with("Sail") or nm.begins_with("Flag") or nm.begins_with("Pennant") or nm.begins_with("Ensign") or nm.begins_with("Awning"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	crew = preload("res://scripts/crew.gd").new()
	model.add_child(crew)
	crew.setup(self)
	set_crew_mix(crew_mix)


## Her running rigging, as it is now.
func _reeve(model: Node3D) -> void:
	if _ropes:
		if _ropes.phys: _ropes.phys.free()
		_ropes.free()
	for s: Dictionary in _sails: s.erase("skin_sim")
	_ropes = ShipRopes.new()
	model.add_child(_ropes)
	_ropes.setup(model)
	_ropes.sails = _sails
	_ropes.swing = true                                              # (Stage 2.56)
	_ropes.phys = RigSim.on(model, type_id, _ropes, _sails, _lines)          # (Stage 2.68)


func _bind_sail(piv: Node3D) -> void:
	var n := String(piv.name).substr(6)
	var s := piv.find_child("Sail_" + n, false, false) as MeshInstance3D
	if s == null:
		return
	var square := n.begins_with("Sq")
	var lim_node := piv.find_child("BraceLimit_" + n, false, false) as Node3D
	var off_node := piv.find_child("SideOffset_" + n, false, false) as Node3D
	var mat := s.get_surface_override_material(0)
	if mat:
		s.set_meta("own_sail", true)
		mat = mat.duplicate()          # each ship's sails fill on their own
		s.set_surface_override_material(0, mat)
		mat.set_shader_parameter("billow_axis", Vector3(0, 0, -1) if square else Vector3(1, 0, 0))
	_sails.append({"pivot": piv, "sail": s, "yard": piv.find_child("Yard_" + n, false, false), "name": n,
		"square": square, "sprit": n == "SqSprit" or n == "SqGear1", "mat": mat,
		"limit": lim_node.position.x if lim_node else (0.55 if square else 1.05),
		"offset": off_node.position.x if off_node else 0.0, "side": 1.0, "fill": 1.0, "flutter": 0.0,
		"clew": s.find_child("Clew_" + n, false, false), "aabb": s.get_aabb()})


## Stage 2.46: her armour and the sails put on her in a yard, to be seen (ShipGear).
func show_gear() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null: return
	var had := ShipGear.spars(model).size() + ShipGear.sails(model).size() * 10
	ShipGear.show(model, type_id, Game.ship_build, ShipFittings.of(-1))
	if crew: crew.space = DeckSpace.of(type_id, ShipGuns.on(model), ShipGear.stands(model))
	_sails = _sails.filter(func(s: Dictionary) -> bool: return is_instance_valid(s.pivot))
	for piv: Node3D in ShipGear.sails(model):
		if not _sails.any(func(s: Dictionary) -> bool: return s.pivot == piv): _bind_sail(piv)
	if had > 0 or not ShipGear.sails(model).is_empty():                # (Stage 2.68: with their topmasts, which the canvas has to keep clear of, and their own ropes)
		_lines = SailClear.lines(model) + ShipGear.spars(model)
		for s: Dictionary in _sails: s.erase("stood")
		_reeve(model)


## Manning, as a share of the full complement -> {speed, reload, can_sail}.
## Under 20 % she cannot be sailed or rowed at all. From 20 % to 60 % she is short-handed: slower (75 % of her
## speed at 20 %, rising to full at 60 %) and slow at the guns (reloads take 1.5x as long at 20 %). From 60 % to
## 80 % she is properly manned. Above 80 % hands to spare make her a little smarter: up to +5 % speed and
## reloads 10 % quicker with a full complement.
const CREW_TO_SAIL := 0.2
const CREW_FULL := 0.6
const CREW_WELL := 0.8
static func crew_effect(frac: float) -> Dictionary:
	frac = clampf(frac, 0.0, 1.0)
	if frac < CREW_TO_SAIL:
		return {"speed": 0.0, "reload": 1.8, "can_sail": false}
	if frac < CREW_FULL:
		var u := (frac - CREW_TO_SAIL) / (CREW_FULL - CREW_TO_SAIL)
		return {"speed": lerpf(0.75, 1.0, u), "reload": lerpf(1.5, 1.0, u), "can_sail": true}
	if frac <= CREW_WELL:
		return {"speed": 1.0, "reload": 1.0, "can_sail": true}
	var v := (frac - CREW_WELL) / (1.0 - CREW_WELL)
	return {"speed": lerpf(1.0, 1.05, v), "reload": lerpf(1.0, 0.9, v), "can_sail": true}


## Hands needed to sail at all.
func crew_to_sail() -> int:
	return int(ceil(float(stats.crew_max) * CREW_TO_SAIL))


## Set the hands aboard by type (crew type id -> number); capped at the full complement, least skilled dropped.
## Manning (how many) and skill (who) together set speed, reloads, sail handling and turning (CrewTypes.effect);
## the deck shows that share of the ship's full complement.
func set_crew_mix(mix: Dictionary) -> void:
	var m := mix.duplicate()
	var over := CrewTypes.count(m) - int(stats.crew_max)
	if over > 0:
		m = CrewTypes.trim(m, over)
	crew_mix = m
	crew_count = CrewTypes.count(m)
	Game.crew_mix = m.duplicate()
	var e := CrewTypes.effect(m, float(stats.crew_max))
	crew_speed = e.speed * Officers.factor("speed") * Skills.factor("speed")          # (Stage 2.38: and what her officers make of them)
	crew_reload = e.reload * Officers.factor("reload") * Skills.factor("reload")
	crew_sail = e.sail * Officers.factor("sail")
	crew_turn = e.turn * Officers.factor("turn") * Skills.factor("turn")
	undermanned = not e.can_sail
	if undermanned:
		sail = 0
		rowing = false
	if crew:
		crew.set_manning(float(crew_count) / maxf(1.0, float(stats.crew_max)))


## Set the number of hands aboard (dropping the least skilled, or signing on novices, to reach it).
func set_crew_count(n: int) -> void:
	n = clampi(n, 0, int(stats.crew_max))
	var cur := CrewTypes.count(crew_mix)
	var m := crew_mix.duplicate()
	if n < cur:
		m = CrewTypes.trim(m, cur - n)
	elif n > cur:
		m["novice"] = int(m.get("novice", 0)) + n - cur
	set_crew_mix(m)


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
	if oar_speed <= 0.0 or docked or undermanned:
		return false
	rowing = not rowing
	return true


## Stage 1.70: she moves on the drawn frame, not the physics tick. Moved 60 times a second while the screen was drawn
## at its own rate, she advanced in uneven jumps against the sea -- none on one frame, two ticks' worth on the next --
## which the eye reads as judder, worst from her own deck (first person) and at a galley's pace under oars. The step
## is cut into pieces of at most 1/60 s, so a long frame is sailed as before; and she goes first each frame, before
## the camera, her crew and the HUD read where she is.
const SIM_STEP := 1.0 / 60.0


func _process(delta: float) -> void:
	if crew:
		crew.quarters(Combat.in_fight)          # (Stage 2.14: all hands on deck)
		if not Combat.in_fight and crew.cheer_t <= 0.0: crew.stand_by(delta)          # (Stage 2.25: and got ready for it beforehand)
	if has_node("Model"): ShipGuns.wear(get_node("Model"), hp / maxf(1.0, max_hp), rig_state)
	sim(minf(delta, 0.25))


## Stage 2.27: her way through the water is stepped finely, as before; what the wind and the sea are where she is, and how her rigging is trimmed to
## them, is worked out once a frame (at 30 frames a second everything was done twice, at 20 three times: the slower the computer the more it had to do).
func sim(delta: float) -> void:
	_wind = World.wind_at(position.x, position.z)
	_swell = World.swell_at(position.x, position.z)
	_current = World.current_at(position.x, position.z)
	var n := maxi(1, ceili(delta / SIM_STEP - 0.001))
	for i in n: _sail_on(delta / n)
	_update_pose(delta)
	_update_rigging(delta)


var _wind := Vector2(0.0, 1.0)            # the wind where she is, this frame; the swell (World.swell_at), the current
var _swell := Vector3(0.0, 1.0, 1.0)
var _current := Vector2.ZERO
var _slope := Vector2.ZERO                # Stage 2.84: how the sea lies under her: up toward her bow, up toward her port side
var _slam := {}
var _shove := 0.0                         # m/s the seas push her sideways (to port: +)
const STEM := 0.44                        # of her length, from amidships to where her stem meets the water
# how the waves work on her way, her side and her head
const SURGE := 3.4
const SHOVE := 3.0
const YAW := 0.18

func _sail_on(delta: float) -> void:
	var w := _wind
	wind_rel = angle_difference(w.x, heading)
	efficiency = sail_efficiency(rig, wind_rel)
	if docked:
		speed = 0.0
		sail_set = 0.0
	elif held:
		# grappled: the two hulls lie together, way off them, until the lines are cut
		speed = move_toward(speed, 0.0, delta * 3.0)
		rowing = false
		yaw_rate = lerpf(yaw_rate, 0.0, 1.0 - exp(-2.0 * delta))
	elif wrecked:
		# dead in the water: way comes off her, the canvas hangs in rags, the helm is useless
		speed = move_toward(speed, 0.0, delta * 1.5)
		sail = 0
		sail_set = move_toward(sail_set, 0.0, delta * 0.2)
		rowing = false
		yaw_rate = lerpf(yaw_rate, 0.0, 1.0 - exp(-0.6 * delta))
		heading = wrapf(heading + yaw_rate * delta, -PI, PI)
		var f := forward()
		drift = _current
		var nx := Vector2(position.x + (f.x * speed + drift.x) * delta, position.z + (f.z * speed + drift.y) * delta)
		if not World.hull_blocked(nx, heading, length, beam):
			position.x = nx.x
			position.z = nx.y
		else:
			speed = 0.0
	else:
		_move(delta, w)


func _move(delta: float, w: Vector2) -> void:
	# the crew sets or furls sail gradually
	if undermanned:
		sail = 0
		rowing = false
	sail_set = move_toward(sail_set, sail / 3.0, delta * float(stats.sail_rate) * crew_sail * (crew.rigging.sail_pace() if crew and crew.rigging else 1.0))
	var v_sail := max_speed * efficiency * sail_set * w.y * rig_state
	var v_oar := 0.0
	if rowing:
		v_oar = oar_speed * (0.45 + 0.55 * stamina)
		stamina = maxf(0.0, stamina - delta / float(stats.oar_endurance))
	elif oar_speed > 0.0:
		stamina = minf(1.0, stamina + delta / (float(stats.oar_endurance) * 0.6))
	var target := (maxf(v_sail, v_oar) + 0.25 * minf(v_sail, v_oar)) * crew_speed * tow_drag
	# heavy seas on the bow knock the way off her; running before them costs nothing
	var sw := _swell
	var head := maxf(0.0, -(forward().x * sw.x + forward().z * sw.y))
	# Stage 2.84: .. by how high they run here; and they shove her, each as it passes under her (the slope of the sea along her and across her was looked up for her own rising and
	# falling, so this costs next to nothing): she labours up the face of one and runs down its back, is set to leeward, and her head swings as a quartering sea lifts her
	var amp := World.wave_amplitudes(position.x, position.z)
	var high := clampf(amp.x + amp.y * 0.5, 0.0, 3.2)
	var along := forward().x * sw.x + forward().z * sw.y
	var light := 1.0 / (1.0 + float(stats.tons) / 260.0)             # (a big ship minds it less)
	target *= 1.0 - 0.085 * high * head * lerpf(0.75, 1.15, light) + 0.022 * high * maxf(0.0, along)
	# momentum: heavier hulls gain and lose way more slowly
	var rate := float(stats.accel) if target > speed else float(stats.accel) * 0.55
	speed = lerpf(speed, target, 1.0 - exp(-rate * delta))
	speed -= clampf(_slope.x, -0.35, 0.35) * SURGE * (0.55 + 0.45 * light) * delta * clampf(absf(speed) / 3.0, 0.0, 1.0)
	var side := left().x * sw.x + left().z * sw.y
	_shove += (-clampf(_slope.y, -0.35, 0.35) * SHOVE * (0.4 + 0.6 * light) + side * high * 0.16 * (0.5 + light) - _shove * 0.8) * delta
	# helm -> rudder -> yaw rate -> heading, each with its own delay
	if turn_input != 0.0:
		helm = clampf(helm + turn_input * HELM_RATE * delta, -1.0, 1.0)
	else:
		helm = move_toward(helm, 0.0, HELM_RETURN * delta)
	rudder = move_toward(rudder, helm, RUDDER_RATE * delta)
	# steering needs water flowing past the rudder; oars let galleys pivot at low speed
	var authority := clampf(absf(speed) / (0.35 * maxf(max_speed, oar_speed)), 0.15, 1.0)   # (a rowboat has no sail)
	if rowing:
		authority = maxf(authority, 0.8) * 1.25
	var target_rate := rudder * float(stats.turn) * crew_turn * 0.45 * authority * lerpf(0.55, 1.0, tow_drag)
	var inertia := 1.5 / (1.0 + float(stats.tons) / 120.0)   # heavy hulls are slow to start (and stop) turning
	if rowing:
		inertia *= 1.6
	target_rate += clampf(_slope.y, -0.3, 0.3) * along * YAW * (0.35 + 0.65 * light)
	yaw_rate = lerpf(yaw_rate, target_rate, 1.0 - exp(-inertia * delta))
	heading = wrapf(heading + yaw_rate * delta, -PI, PI)
	var fwd := forward()
	# the current carries her along whatever she is doing (Stage 1.33: data/sea.dat)
	drift = _current + Vector2(left().x, left().z) * _shove          # (and the seas: Stage 2.84)
	var next := Vector2(position.x + (fwd.x * speed + drift.x) * delta, position.z + (fwd.z * speed + drift.y) * delta)
	_bump_cd -= delta
	if World.hull_blocked(next, heading, length, beam):
		if absf(speed) > 1.5 and _bump_cd <= 0.0:
			_bump_cd = 1.5
			var impact := absf(speed)
			var bow := position + fwd * signf(speed) * length * 0.5
			# running onto rocks or a quay: nothing at a crawl, real damage at speed (less than ramming a ship)
			var dmg := LAND_DAMAGE_K * pow(maxf(0.0, impact - 3.0), 2.0)
			# (Stage 1.70) at most LAND_DAMAGE_CAP of her hull at one blow: running up a beach at full speed stove in
			# a small hull outright (a galley under oars strikes at 12-14 m/s: 100-160 points). She grounds, takes it
			# hard, and backs off; it takes a second and a third such blow to sink her.
			dmg = minf(dmg, max_hp * LAND_DAMAGE_CAP) * float(stats.get("ground", 1.0))
			jolt(Vector3(fwd.x, 0, fwd.z) * signf(speed), impact)
			struck.emit(bow, impact, dmg)
			if impact > 6.0:
				ran_aground.emit()
			if dmg > 0.0:
				apply_damage(dmg)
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
	var fwd := forward()
	var lft := left()
	var x := position.x
	var z := position.z
	var sea := World.hull_heights(x, z, fwd.x, fwd.z, length * 0.4, beam)
	var wh := sea[0]
	var hf := sea[1]
	var hb := sea[2]
	var hl := sea[3]
	var hr := sea[4]
	_sink = move_toward(_sink, 1.0 if wrecked else 0.0, delta / SINK_TIME)
	var settle := _sink * _sink * (3.0 - 2.0 * _sink)              # eases in and out
	_jolt = _jolt * exp(-3.5 * delta)
	# what she heels to: outward in a turn, to leeward with the wind on her sails (most with it abeam)
	var turn_heel := clampf(-yaw_rate * speed * 0.05, -0.14, 0.14)
	var w := _wind
	var push := Vector2(-sin(w.x), -cos(w.x)).dot(Vector2(lft.x, lft.z))      # wind pushing her to port (+) or starboard (-)
	var wind_heel := push * sail_set * clampf(w.y, 0.0, 1.6) * float(HEEL_K.get(rig, 0.09)) * (0.0 if docked else 1.0)
	_heel = turn_heel + wind_heel
	var wave_roll := atan2(hr - hl, beam * 2.0) * 0.9
	var wave_pitch := atan2(hf - hb, length * 0.8) * 0.85
	# springs: a roll period of 5-7 s (longer for bigger hulls), lightly damped, more so with sail set; pitch quicker
	var wr := TAU / (4.0 + length * 0.07)
	var zr := 0.1 + 0.15 * sail_set + 0.3 * settle
	var wp := TAU / (2.6 + length * 0.045)
	# Stage 1.28: she floats on the water under her whole length, not just amidships; a small hull rides the
	# waves like a cork (all of their height, quickly), a big one averages them out and lags a little
	var big := clampf((length - 5.0) / 30.0, 0.0, 1.0)
	var bob := lerpf(1.0, 0.86, big) - 0.45 * settle                   # waterlogged: she rides the swell sluggishly
	var wh_ := TAU / (1.3 + length * 0.05)
	var y_target := (wh * 2.0 + hf + hb + hl + hr) / 6.0 * bob - 0.3 * lerpf(0.35, 1.0, big) - settle * sink_depth()
	var steps := maxi(1, ceili(delta / SIM_STEP - 0.001))              # (fine steps, so that she sways alike at any frame rate)
	var d := delta / steps
	for i in steps:
		_roll_v += (wr * wr * (wave_roll + _heel + settle * 0.2 - _roll) - 2.0 * zr * wr * _roll_v) * d
		_roll += _roll_v * d
		if absf(_roll) > ROLL_MAX:
			_roll = signf(_roll) * ROLL_MAX
			_roll_v *= -0.3
		_pitch_v += (wp * wp * (wave_pitch - settle * 0.07 - _pitch) - 2.0 * 0.32 * wp * _pitch_v) * d
		_pitch = clampf(_pitch + _pitch_v * d, -PITCH_MAX, PITCH_MAX)
		_heave_v += (wh_ * wh_ * (y_target - position.y) - 2.0 * 0.55 * wh_ * _heave_v) * d
		position.y += _heave_v * d
	# (Stage 2.84) what the sea under her is like, for the next frame's sailing; and her bow, when it comes down off a wave
	_slope = Vector2((hf - hb) / (length * 0.8), (hl - hr) / (beam * 2.0))
	if not docked and settle <= 0.0:
		var hard := BowSpray.slam(_slam, hf - (position.y + sin(_pitch) * length * 0.4), speed, delta)
		if hard > 0.0:
			var stem := Vector3(x + fwd.x * length * STEM, hf, z + fwd.z * length * STEM)
			BowSpray.burst(stem, fwd, beam * 0.45, speed, hard)
			slammed.emit(stem, hard)
	_yaw_sway = lerpf(_yaw_sway, clampf(-_roll_v * 0.12, -0.035, 0.035), minf(1.0, delta * 3.0))
	rotation = Vector3(_pitch + _jolt.x, heading + _yaw_sway, _roll + _jolt.y)


## Where the ocean must not be drawn: inside her hull (scripts/ocean.gd). [centre x, z, forward x, z], [half length,
## half beam]. A ship going down lets the sea in.
func hull_masks() -> Array:
	if _sink > 0.0:
		return []
	return masks(type_id, $Model, self, forward(), length, beam, _gun)


## Stage 2.10: a double canoe has two hulls, and an outrigger canoe one that is far narrower than she is: her model says where they are, by markers
## Dry_<n>_<half length, cm>_<half beam, cm> at the height of the gunwale. Any other ship is one hull, as long and broad as her figures say.
static var _dry := {}
static func masks(type: String, model: Node3D, node: Node3D, f: Vector3, len_: float, beam_: float, gun: float) -> Array:
	if not _dry.has(type):
		var list: Array = []
		for e: Node3D in model.find_children("Dry_*", "", true, false):
			var p := String(e.name).split("_")
			list.append([e.position, float(p[2]) / 100.0, float(p[3]) / 100.0])
		_dry[type] = list
	var d: Array = _dry[type]
	if d.is_empty():
		return [[Vector4(node.position.x, node.position.z, f.x, f.z), Vector2(len_ * HULL_MASK.x, beam_ * HULL_MASK.y), rail_plane(node, gun), HullShape.of(type)]]
	var out: Array = []
	for h: Array in d:
		var c := node.global_transform * (h[0] as Vector3)
		var plane := rail_plane(node, (h[0] as Vector3).y)
		plane.x = c.y
		var q := HullShape.of(type, out.size())
		plane.w = q.w
		out.append([Vector4(c.x, c.z, f.x, f.z), Vector2(h[1], h[2]), plane, q])
	return out


func _update_rigging(delta: float) -> void:
	var reef := 0.12 + 0.88 * sail_set
	var s_rel := sin(wind_rel)
	if absf(s_rel) > 0.15:
		_belly = signf(s_rel)
	var w := _wind
	var strength := clampf(w.y, 0.3, 2.0)
	var ar := absf(wind_rel)                       # 0 = wind dead astern, PI = dead ahead
	var model := $Model as Node3D
	var to_model := model.global_transform.affine_inverse()
	var hands: SailWork = crew.rigging if crew else null                # (Stage 2.84: the yards come round as they are hauled)
	var haul := hands.brace_pace() if hands else 1.0
	var off := 0.0
	for s in _sails:
		var node: MeshInstance3D = s.sail
		var piv: Node3D = s.pivot
		if absf(node.scale.y - reef) > 0.0005: node.scale = Vector3(1.0, reef, 1.0)
		var lim: float = s.limit
		var target_fill := 1.0
		var target_flutter := 0.0
		if s.square:
			# square sails fill from astern and on the beam; with the wind coming ahead they shiver, then go aback
			target_fill = 1.0 - smoothstep(1.85, 2.55, ar) * 1.7
			target_flutter = clampf(1.0 - absf(ar - 2.2) / 0.45, 0.0, 1.0)
			if s.sprit: target_fill = maxf(target_fill, 0.06)          # (it has the bowsprit close behind it)
			var brace := clampf(wind_rel * 0.55, -lim, lim)     # (the spritsail too, within its own limit)
			piv.rotation.y = lerp_angle(piv.rotation.y, brace, minf(1.0, delta * 1.2 * haul))
			off = maxf(off, absf(angle_difference(piv.rotation.y, brace)))
		else:
			# lateens belly to leeward; in irons they luff and flap; going about, the yard swings across the mast
			var luff := smoothstep(2.45, 2.9, ar)
			target_fill = _belly * lerpf(0.75 + 0.25 * minf(1.0, strength), 0.12, luff)
			target_flutter = luff
			var brace: float = _belly * lerpf(0.12, minf(lim, 1.05), 1.0 - ar / PI)
			piv.rotation.y = lerp_angle(piv.rotation.y, brace, minf(1.0, delta * 1.5 * haul))
			off = maxf(off, absf(angle_difference(piv.rotation.y, brace)))
		if sail_set < 0.05:
			target_fill *= 0.3
			target_flutter = 0.0
		var fill: float = move_toward(s.fill, target_fill, delta * 0.9)
		# a sail passing through slack (going about, or coming aback) shakes
		var crossing := clampf(1.0 - absf(fill) * 2.0, 0.0, 1.0) * (1.0 if absf(target_fill - fill) > 0.05 else 0.3)
		s.fill = fill
		s.flutter = lerpf(s.flutter, maxf(target_flutter, crossing) * (0.3 + 0.7 * sail_set), minf(1.0, delta * 3.0))
		if s.mat:
			_tell(s, "fill", fill)
			_tell(s, "flutter", s.flutter)
			_tell(s, "wind", strength * (0.4 + 0.6 * sail_set))
		if not s.square and s.offset > 0.0:
			# the lateen yard hangs on the side of the mast the sail bellies to
			s.side = move_toward(s.side, signf(fill) if absf(fill) > 0.08 else s.side, delta * 1.4)
			var ox: float = s.offset * s.side
			node.position.x = ox
			if s.yard:
				(s.yard as Node3D).position.x = ox
	if hands: hands.yards_off = off
	_cast_off_shrouds(to_model)
	var gone := {}
	for k: String in _shrouds: if not (_shrouds[k] as Node3D).visible: gone[k.replace("_", "")] = true
	for s in _sails: SailClear.mind(s, model, _lines, gone)
	if _ropes:
		_ropes.wind_dir = Vector3(-sin(w.x), 0.0, -cos(w.x)) * strength
		if _ropes.phys:
			_ropes.phys.wind = _ropes.wind_dir
			if _ropes.phys.gone.hash() != gone.hash():
				_ropes.phys.gone = gone
				_ropes.moved_yards = true
	if _rudder:
		# blade swings to port for a port turn; the tiller (same stock) swings the other way
		_rudder.basis = _rudder_basis * Basis(Vector3.UP, -rudder * RUDDER_MAX)
	if wheel:
		wheel.rotation.z = lerpf(wheel.rotation.z, rudder * 4.4, minf(1.0, delta * 4.0))      # (some three quarters of a turn to hard over)
	if whipstaff:
		# the whipstaff leans over to the side its tiller below is pushed
		whipstaff.rotation.z = lerp_angle(whipstaff.rotation.z, rudder * 0.42, minf(1.0, delta * 6.0))
	# flags stream downwind (set in world space: some flags fly from yards that brace round)
	var flag_yaw := rotation.y - wind_rel + PI / 2.0
	for fp: Node3D in _flag_poles:
		var cur: float = _flag_yaw.get(fp, flag_yaw)
		cur = lerp_angle(cur, flag_yaw, minf(1.0, delta * 3.0))
		_flag_yaw[fp] = cur
		fp.global_basis = Basis(Vector3.UP, cur)


## Tell a sail's material something, if it is news (scripts/npc_ships.gd too).
static func _tell(s: Dictionary, what: String, v: float) -> void:
	if absf(v - float(s.get(what + "_told", INF))) < 0.003: return
	s[what + "_told"] = v
	(s.mat as ShaderMaterial).set_shader_parameter(what, v)


## Lateen rigs: the shrouds on the side the sail lies are cast off, so the yard and sail swing clear of them.
func _cast_off_shrouds(to_model: Transform3D) -> void:
	for s in _sails:
		if s.square or s.clew == null:
			continue
		var n: String = s.name
		var x: float = (to_model * (s.clew as Node3D).global_position).x
		var l: Node3D = _shrouds.get(n + "_L")
		var r: Node3D = _shrouds.get(n + "_R")
		if l and r:
			l.visible = x > -0.4
			r.visible = x < 0.4


func apply_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	Game.ship_hp = hp
	damaged.emit(amount)
	if hp <= 0.0:
		wrecked = true
		sank.emit()


## Mend so many points of her hull.
func mend(points: float) -> void:
	hp = minf(max_hp, hp + points)
	Game.ship_hp = hp


func repair() -> void:
	hp = max_hp
	rig_state = 1.0
	Game.ship_hp = hp
	wrecked = false
	_sink = 0.0


## How far a wreck settles: deck awash, the hull well under, masts and upperworks still showing.
func sink_depth() -> float:
	return clampf(beam * 0.42 + length * 0.03, 1.8, 4.2)


## A knock from an impact: `push` is the direction the blow drives the hull (world space), `impact` its speed.
func jolt(push: Vector3, impact: float) -> void:
	var f := forward()
	var l := left()
	var k := clampf(impact * 0.012, 0.0, 0.16)
	_jolt += Vector2(-push.dot(f) * k, push.dot(l) * k * 1.4)


## Berth at a port (beside the pier, or off the quay), bow to seaward, sails furled.
## near (Stage 2.40): the part of the quay she came to.
func dock_at_port(port: Dictionary, near := Vector2.INF) -> void:
	rig_state = 1.0                         # (new canvas and cordage are found on any quay)
	Combat._burn = 0.0
	var b: Dictionary = World.find_berth(port, length, beam, near)
	heading = b.heading
	position = Vector3(b.pos.x, World.wave_height(b.pos.x, b.pos.y) * 0.8 - 0.3, b.pos.y)
	rotation = Vector3(0, heading, 0)
	speed = 0.0
	sail = 0
	sail_set = 0.0
	rowing = false
	if hp <= 0.0: repair()
	_sink = 0.0
	wrecked = false
	Game.ship_hp = hp         # (Stage 1.90: as she came in; the shipwright is paid for mending her: port_screen.gd)
	helm = 0.0
	rudder = 0.0
	yaw_rate = 0.0
	docked = true
