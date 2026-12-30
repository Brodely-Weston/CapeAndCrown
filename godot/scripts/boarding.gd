extends Node3D
## Stage 1.31: boarding — hand-to-hand fighting between two ships lashed together (galleys' way of war).
##
## Who may board whom: the two ships must be hostile (pirates always are; anyone else once guns have been fired
## between you), lie within MAX_GAP metres of each other, both going no faster than MAX_SPEED (about 4 knots),
## and each must have the other on her bow or beam: a ship's stern quarter (STERN_ARC off the bow) cannot be
## boarded from, nor boarded across. The player boards with B (the prompt says what is missing); corsairs and
## hostile patrols whose crews outmatch the player's hand to hand (NPC_RATIO) come alongside and board her.
##
## What it looks like: grapnels are thrown across and the ships drawn together, boarding nets spread between the
## rails; then the boarders jump across and the two crews fight on the boarded deck, each side shown by up to SHOWN
## men (the ships' own deck crews stand aside meanwhile). Of a crew of six or more a few of the boarders stay behind at
## their own rail with crossbows and shoot into the fight, where none of their own is in the way (_archers, Stage 2.35;
## what they bring down is part of the sim's losses, not on top of them). BoardingSim decides who falls; after each bout the side
## that has lost more men overall is losing (see boarding_sim.gd). Boarders who lose are thrown back to their own
## ship. Defenders who lose may cut loose (if still strong enough against the boarders), fight on, or strike
## their colours before they are cut down to the last man. The player chooses in the panel when it is her deck;
## when she boards, she can fall back at any time.
##
## A ship that strikes to the player (or whose crew is wiped out) is a prize: she joins the player's fleet
## (Fleet autoload) with a prize crew from the boarders and her share of her fleet's cargo and purse; her
## surviving crew are let go. Striking to corsairs costs the player her cargo and half her purse; losing every
## hand loses the ship (command passes to another ship of the fleet, or the captain is put ashore).

const MAX_GAP := 6.0            # m between the hulls
const MAX_SPEED := 8.0          # world units/s (4 knots) for either ship
const STERN_ARC := 2.36         # radians off the bow beyond which the other ship lies on your stern quarter
const SHOWN := 10               # men drawn a side
const NPC_RATIO := 1.25         # corsairs board when their crews are this much stronger hand to hand
const COOLDOWN := 120.0         # seconds before a ship thrown back tries again
const LINGER := 3.5             # seconds the end of the fight stays on view before the lines are cleared
const ROPES := 5

var main: Node                  # the sea scene (scripts/main.gd)
var ship: Node3D                # the player's Ship
var npcs: Node3D                # scripts/npc_ships.gd
var hud: Node

var active := false
var phase := ""                 # grapple, cross, melee, choice, retreat, over
var phase_t := 0.0
var player_boards := true
var f: Dictionary = {}          # the NPC ship's fleet and the ship
var s: Dictionary = {}
var sim                         # BoardingSim
var outcome := ""
var A: Dictionary = {}          # the boarding ship (see _side_info)
var D: Dictionary = {}          # the boarded ship
var log_counts := {}            # for tests

var _fighters: Array = []
var _bowmen: Array = []         # Stage 2.35: those of the boarders who hold back on their own deck with crossbows
var _bolts: Array = []          # their bolts in the air: [node, from, to, seconds]
var _ropes: Array = []
var _net: MeshInstance3D
var _net_im: ImmediateMesh
var _t := 0.0
var _think_t := 0.0
var _cd := {}                   # NPC ship uid -> seconds before she may board again
var _rng := RandomNumberGenerator.new()
var _sim_acc := 0.0
var _shown_a := 0
var _archers := 0
var _shown_d := 0
var _end_t := 0.0
var _lines_cut := false
var _low_asked := false         # the defenders, cut down to a remnant, have been asked to decide (once)
var _prompt := ""

# the panel
var _layer: CanvasLayer
var _panel: PanelContainer
var _title: Label
var _cols: Array = []           # [{name, men, bar, wind}] for us and them
var _status: Label
var _buttons: HBoxContainer
var _btn_key := ""

const SIM := preload("res://scripts/boarding_sim.gd")
const NET_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 col : source_color = vec4(0.62, 0.52, 0.36, 1.0);
uniform vec2 cells = vec2(16.0, 7.0);
void fragment() {
	vec2 g = fract(UV * cells);
	float d = min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y));
	if (d > 0.12) { discard; }
	ALBEDO = col.rgb;
	ROUGHNESS = 1.0;
}
"""


func _ready() -> void:
	_rng.randomize()
	_build_panel()


# ------------------------------------------------------------------ who may board whom

## Hostile to the player: corsairs always; anyone else she has fired on, or who has fired on her.
static func hostile(fl: Dictionary) -> bool:
	if fl.is_empty() or fl.get("role", "") == "escort":
		return false
	if fl.get("role", "") == "pirate":
		return true
	if (fl.get("foes", {}) as Dictionary).has("player"):
		return true
	return fl.get("target") is String and String(fl.get("target")) == "player"


func _geo_player() -> Dictionary:
	return {"pos": Vector2(ship.position.x, ship.position.z), "heading": float(ship.heading), "L": float(ship.length),
		"B": float(ship.beam), "speed": absf(float(ship.speed))}


static func _geo_npc(sh: Dictionary) -> Dictionary:
	return {"pos": sh.pos, "heading": float(sh.heading), "L": float(sh.L), "B": float(sh.B), "speed": absf(float(sh.speed))}


static func _line(g: Dictionary) -> Array:
	var fwd := Vector2(-sin(g.heading), -cos(g.heading))
	var h := maxf(0.0, float(g.L) * 0.5 - float(g.B) * 0.5)
	return [(g.pos as Vector2) - fwd * h, (g.pos as Vector2) + fwd * h]


## Where the hulls come closest: [point on a's keel line, point on b's, gap between the hulls (m)].
static func contact(a: Dictionary, b: Dictionary) -> Array:
	var la := _line(a)
	var lb := _line(b)
	var cp: Array = Merchants._segment_closest(la[0], la[1], lb[0], lb[1])
	# lying (nearly) parallel, the hulls touch all along their overlap: take its middle, not an end
	var da: Vector2 = (la[1] as Vector2) - (la[0] as Vector2)
	var db: Vector2 = (lb[1] as Vector2) - (lb[0] as Vector2)
	if da.length() > 0.1 and db.length() > 0.1 and absf(da.normalized().cross(db.normalized())) < 0.35:
		var n2 := da.length_squared()
		var t0 := ((lb[0] as Vector2) - (la[0] as Vector2)).dot(da) / n2
		var t1 := ((lb[1] as Vector2) - (la[0] as Vector2)).dot(da) / n2
		var lo := maxf(0.0, minf(t0, t1))
		var hi := minf(1.0, maxf(t0, t1))
		if hi >= lo:
			var qa: Vector2 = (la[0] as Vector2) + da * ((lo + hi) * 0.5)
			var u := clampf((qa - (lb[0] as Vector2)).dot(db) / db.length_squared(), 0.0, 1.0)
			cp = [qa, (lb[0] as Vector2) + db * u]
	var gap := (cp[0] as Vector2).distance_to(cp[1]) - (float(a.B) + float(b.B)) * 0.5
	return [cp[0], cp[1], gap]


## "" if ship a can board ship b now; otherwise what is missing: "far", "fast" or "stern".
static func check(a: Dictionary, b: Dictionary) -> String:
	var c := contact(a, b)
	if float(c[2]) > MAX_GAP:
		return "far"
	if float(a.speed) > MAX_SPEED or float(b.speed) > MAX_SPEED:
		return "fast"
	for pair in [[a, c[1]], [b, c[0]]]:
		var g: Dictionary = pair[0]
		var to := (pair[1] as Vector2) - (g.pos as Vector2)
		if to.length() < 0.5:
			continue
		var rel := absf(angle_difference(float(g.heading), atan2(-to.x, -to.y)))
		if rel > STERN_ARC:
			return "stern"
	return ""


const WHY := {"far": "Close alongside her (within a few metres) to board",
	"fast": "Slow to under 4 knots to board — and she must be slow too",
	"stern": "Bring your bow or side against her bow or side to board (not across a stern)"}


## The prompt line for the HUD ("" when there is nothing to board nearby).
func prompt() -> String:
	return _prompt


## The nearest hostile ship close by: {f, s, why} (why "" = she can be boarded now), or {}.
func candidate() -> Dictionary:
	if ship == null or ship.docked or ship.wrecked or active:
		return {}
	var me := _geo_player()
	var best: Dictionary = {}
	var bd := 60.0
	for fl in Merchants.fleets:
		if not hostile(fl):
			continue
		for sh in fl.ships:
			if not _afloat(sh) or sh.get("held", false): continue
			if (sh.pos as Vector2).distance_to(me.pos) > 120.0: continue
			var g := _geo_npc(sh)
			var gap := float(contact(me, g)[2])
			if gap < bd:
				bd = gap
				best = {"f": fl, "s": sh, "why": check(me, g)}
	return best


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if ship == null:
		return
	_t += delta
	if not active:
		_prompt = ""
		var c := candidate()
		if not c.is_empty():
			var nm: String = World.ships[c.s.type].name.to_lower()
			_prompt = ("B  —  Board the %s" % nm) if c.why == "" else WHY[c.why]
		_think_t -= delta
		if _think_t <= 0.0:
			_think_t = 0.5
			_npc_think()
		for k in _cd.keys():
			_cd[k] = float(_cd[k]) - delta
			if float(_cd[k]) <= 0.0: _cd.erase(k)
		return
	_prompt = ""
	_step(delta)


## Stage 1.64: an NPC ship still afloat (not sinking, hull not gone) -- the only kind that can board or be boarded.
func _afloat(sh: Dictionary) -> bool:
	return sh.state != "sinking" and float(sh.get("hp", 1.0)) > 0.0


## The player presses B.
func try_board() -> String:
	var c := candidate()
	if c.is_empty():
		return "There is no enemy ship alongside to board."
	if c.why != "":
		return WHY[c.why] + "."
	start(true, c.f, c.s)
	if active: Renown.attacked(c.f, c.s, "fired")          # (Stage 2.39)
	return ""


## Corsairs (and patrols at war with us) whose crews outmatch ours come alongside and board.
func _npc_think() -> void:
	if ship.docked or ship.wrecked or ship.held:
		# Stage 1.64: nobody comes alongside to board a wreck (or a ship in port, or one already lashed to another).
		# Was: this returned with each crew's last "boarders" still set, so a corsair that had rammed and sunk us went
		# on steering alongside the wreck to board her.
		for fl in Merchants.fleets:
			fl.boarders = false
		return
	var ours := float(CrewTypes.melee_stats(Game.crew_mix).strength)
	var me := _geo_player()
	for fl in Merchants.fleets:
		var role: String = fl.get("role", "")
		if role != "pirate" and role != "patrol":
			continue
		if not (fl.get("target") is String and String(fl.target) == "player" and fl.get("mode", "") == "fight"):
			fl.boarders = false
			continue
		var theirs := 0.0
		for sh in fl.ships:
			if sh.state != "sinking": theirs += float(CrewTypes.melee_stats(sh.get("mix", {})).strength)
		fl.boarders = theirs >= ours * NPC_RATIO and float(fl.get("board_cd", 0.0)) <= 0.0
		fl.board_cd = maxf(0.0, float(fl.get("board_cd", 0.0)) - 0.5)
		if not fl.boarders:
			continue
		for sh in fl.ships:
			if not _afloat(sh) or sh.get("held", false) or _cd.has(int(sh.uid)): continue
			if check(_geo_npc(sh), me) == "":
				start(false, fl, sh)
				return


# ------------------------------------------------------------------ starting

func start(by_player: bool, fl: Dictionary, sh: Dictionary) -> void:
	# Stage 1.64: never board a ship that has gone down (or is going down), nor from one
	if not _afloat(sh) or ship.wrecked or ship.hp <= 0.0:
		return
	var v: Dictionary = npcs.visual(int(sh.uid)) if npcs else {}
	if v.is_empty() and npcs:
		# (Stage 1.71: her model still loading in the background -- the boarding had come to nothing, without a word)
		npcs.draw_now()
		v = npcs.visual(int(sh.uid))
	if v.is_empty():
		return
	active = true
	player_boards = by_player
	f = fl
	s = sh
	outcome = ""
	_lines_cut = false
	_low_asked = false
	ship.held = true
	s.held = true
	ship.sail = 0
	var P := _side_info(ship, ship.get_node("Model"), ship.crew, ship.type_id, true)
	var N := _side_info(v.node, v.model, v.get("crew"), String(sh.type), false)
	A = P if by_player else N
	D = N if by_player else P
	A.tag = "A"
	D.tag = "D"
	# where they touch, in each ship's own frame
	var c := contact(_geo_player() if by_player else _geo_npc(sh), _geo_npc(sh) if by_player else _geo_player())
	_frame_contact(A, c[0], c[1])
	_frame_contact(D, c[1], c[0])
	var side_on := absf(float(A.along)) < float(A.L) * 0.36 and absf(float(D.along)) < float(D.L) * 0.36
	var rail := minf(float(A.L), float(D.L)) * 0.5 if side_on else 5.0
	var att_mix: Dictionary = Game.crew_mix if by_player else sh.get("mix", {})
	var def_mix: Dictionary = sh.get("mix", {}) if by_player else Game.crew_mix
	sim = SIM.new(att_mix, def_mix, rail, float(D.gun) - float(A.gun))
	_shown_a = clampi(sim.a_start, 1, SHOWN) if sim.a_start > 0 else 0
	_shown_d = clampi(sim.d_start, 1, SHOWN) if sim.d_start > 0 else 0
	# Stage 1.80: no more than there is room for: both crews have to stand on the defenders' deck
	_shown_a = mini(_shown_a, mini(_room_for(A), maxi(1, _room_for(D) / 2)))
	_shown_d = mini(_shown_d, maxi(1, _room_for(D) - _shown_a))
	# the deck crews stand aside (the fighters stand in for them)
	for crew in [A.crew, D.crew]:
		if crew and is_instance_valid(crew):
			crew.set_manning(0.0)
			crew.oars_in = true              # a galley runs her oars in before she lays alongside
	_archers = 0
	if A.crew and is_instance_valid(A.crew) and sim.a_start >= 6:
		_archers = mini(clampi(int(sim.a_start / 5.0), 1, 4), _room_for(A) - 1)
		_shown_a = maxi(1, mini(_shown_a, sim.a_start - _archers))
	_make_ropes()
	_spawn_fighters()
	phase = "grapple"
	phase_t = 0.0
	_sim_acc = 0.0
	log_counts.started = int(log_counts.get("started", 0)) + 1
	var nm: String = World.ships[sh.type].name.to_lower()
	var who := Merchants.short_name(fl)
	if by_player:
		_title.text = "Boarding the %s  (%s)" % [nm, who]
		hud.message("Grapnels away! Your men make ready to board the %s." % nm)
	else:
		_title.text = "The %s is boarding you!  (%s)" % [nm, who]
		hud.message("Grapnels! The %s lays alongside to board you — all hands to repel boarders!" % nm)
	_layer.visible = true
	_refresh_panel(true)


## What we need to know of one of the two ships: its node and model, deck crew, size, rail height, deck profile.
func _side_info(node: Node3D, model: Node3D, crew, type_id: String, is_player: bool) -> Dictionary:
	var st: Dictionary = World.ships[type_id]
	var info := {"node": node, "model": model, "crew": crew, "L": float(st.length), "B": float(st.beam),
		"gun": Ship.gunwale(type_id, model), "player": is_player, "type": type_id, "deck": [], "z0": 0.0, "dz": 1.0,
		"space": DeckSpace.of(type_id, ShipGuns.on(model), ShipGear.stands(model)), "corsair": not is_player and f.get("role", "") == "pirate", "tag": ""}
	var dp := model.find_child("DeckProfile", true, false)
	if dp:
		var pts: Array = []
		for c in dp.get_children():
			var p := model.to_local((c as Node3D).global_position)
			pts.append(Vector2(p.z, p.y))
		pts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		if pts.size() >= 2:
			info.z0 = pts[0].x
			info.dz = (pts[-1].x - pts[0].x) / float(pts.size() - 1)
			var ys: Array = []
			for p in pts: ys.append(p.y)
			info.deck = ys
	return info


static func _deck_y(info: Dictionary, z: float) -> float:
	var ys: Array = info.deck
	if ys.is_empty():
		return float(info.gun) - 0.9
	var i := clampi(roundi((z - float(info.z0)) / float(info.dz)), 0, ys.size() - 1)
	return float(ys[i])


static func _half(info: Dictionary, z: float) -> float:
	var u := clampf(2.0 * z / float(info.L), -1.0, 1.0)
	return float(info.B) * 0.5 * sqrt(maxf(0.0, 1.0 - pow(u, 4.0))) * 0.92


## Contact along the ship (model z) and the side the other ship lies on (+1 = model +x).
func _frame_contact(info: Dictionary, mine: Vector2, theirs: Vector2) -> void:
	var m: Node3D = info.model
	var lp := m.to_local(Vector3(mine.x, m.global_position.y, mine.y))
	var lo := m.to_local(Vector3(theirs.x, m.global_position.y, theirs.y))
	info.along = clampf(lp.z, -float(info.L) * 0.45, float(info.L) * 0.45)
	info.side = 1.0 if lo.x >= 0.0 else -1.0
	info.spread = minf(6.5, float(info.L) * 0.28)


## A point on the rail (model space), k of n along the contact.
func _rail_local(info: Dictionary, k: int, n: int) -> Vector3:
	var z := float(info.along) + (float(k) / maxf(1.0, n - 1.0) - 0.5) * 2.0 * float(info.spread)
	z = clampf(z, -float(info.L) * 0.46, float(info.L) * 0.46)
	return Vector3(float(info.side) * _half(info, z), float(info.gun), z)


func _g(info: Dictionary, lp: Vector3) -> Vector3:
	return (info.model as Node3D).to_global(lp)


# ------------------------------------------------------------------ the fight, frame by frame

func _step(delta: float) -> void:
	phase_t += delta
	# a ship going down, or the player's wrecked: the lines part
	if phase != "over" and (not _afloat(s) or ship.wrecked or not is_instance_valid(A.model) or not is_instance_valid(D.model)):
		outcome = "abandoned"
		_over()
	if phase == "grapple":
		_draw_together(delta)
		if phase_t > 2.6:
			phase = "cross"
			phase_t = 0.0
			for k in _fighters.size():
				var fi: Dictionary = _fighters[k]
				if fi.side == "a":
					_jump(fi, D, float(k) * 0.22)
	elif phase == "cross":
		if phase_t > 2.4 + _shown_a * 0.22:
			phase = "melee"
			phase_t = 0.0
			_pair_up()
	elif phase == "melee":
		_sim_acc += delta
		while _sim_acc >= 0.25 and phase == "melee":
			_sim_acc -= 0.25
			sim.step(0.25)
			_casualties()
			_after_tick()
	elif phase == "retreat":
		if phase_t > 2.2 + _shown_a * 0.15:
			_over()
	elif phase == "over":
		_end_t += delta
		if _end_t > LINGER:
			_cleanup()
			return
	# (Stage 1.69: a hull gone from the scene -- sunk and taken away while the lines were still being cut -- leaves
	# nothing to draw the ropes and the men between: done at once)
	if not is_instance_valid(A.model) or not is_instance_valid(D.model):
		if phase != "over":
			outcome = "abandoned"
			_over()
		_cleanup()
		return
	_update_ropes(delta)
	_update_fighters(delta)
	_refresh_panel(false)


## Over the first seconds the grapnels haul the NPC ship in until the hulls lie a couple of metres apart.
func _draw_together(delta: float) -> void:
	var me := _geo_player()
	var them := _geo_npc(s)
	var c := contact(me, them)
	var gap := float(c[2])
	if gap > 3.0:
		var n := ((c[0] as Vector2) - (c[1] as Vector2)).normalized()
		s.pos = (s.pos as Vector2) + n * minf(gap - 3.0, 1.6 * delta)


func _after_tick() -> void:
	if sim.men("d") <= 0:
		outcome = "taken"
		_over()
		return
	if sim.men("a") <= 0:
		outcome = "repulsed"
		_over()
		return
	# cut down to a remnant in mid-bout: the defenders decide now, before they are all killed
	if not _low_asked and sim.men("d") <= maxi(1, int(ceil(sim.d_start * 0.35))) and sim.losing() == "d":
		_low_asked = true
		if not player_boards:
			phase = "choice"
			_refresh_panel(true)
			return
		var ch: String = sim.defender_choice()
		if ch != "fight":
			_defender_decides(ch)
			return
	if not sim.bout_over():
		return
	if not sim.decided():
		sim.next_bout()
		return
	if sim.losing() == "a":
		sim.withdraw()
		_casualties()
		outcome = "repulsed"
		_retreat()
		return
	# the defenders are losing: cut loose, fight on, or strike
	if not player_boards:
		phase = "choice"                   # it is our deck: the captain decides (see the panel)
		_refresh_panel(true)
		return
	_defender_decides(sim.defender_choice())


func _defender_decides(choice: String) -> void:
	match choice:
		"break":
			var r: Array = sim.try_break()
			_casualties()
			if r[0]:
				outcome = "broke"
				_retreat()
				return
			hud.message(("The %s's crew try to cut the grapnels — and are beaten back!" % World.ships[s.type].name.to_lower()) if player_boards
				else "We try to cut loose — but the boarders hold the lines! (%d cut down)" % int(r[1]))
			phase = "melee"
			sim.next_bout()
		"surrender":
			outcome = "surrendered"
			_over()
		_:
			phase = "melee"
			sim.next_bout()
	_refresh_panel(true)


## Boarders go back to their own ship (thrown back, falling back, or the defenders have cut loose).
func _retreat() -> void:
	phase = "retreat"
	phase_t = 0.0
	var k := 0
	for fi in _fighters:
		if fi.side == "a" and fi.state != "dead" and fi.on == "D":
			_jump(fi, A, float(k) * 0.15)
			k += 1
	_refresh_panel(true)


func _over() -> void:
	if phase == "over":
		return
	phase = "over"
	phase_t = 0.0
	_end_t = 0.0
	log_counts[outcome] = int(log_counts.get(outcome, 0)) + 1
	for fi in _fighters + _bowmen:
		if fi.state == "dead": continue
		if outcome == "surrendered" and fi.side == "d":
			fi.state = "surrender"
		elif (outcome == "surrendered" or outcome == "taken") and fi.side == "a":
			fi.state = "cheer"
		elif fi.state == "fight" or fi.state == "bow":
			fi.state = "idle"
	_refresh_panel(true)
	_status.text = _outcome_text()


# ------------------------------------------------------------------ the panel's buttons

func _fall_back() -> void:
	if not active or not player_boards or phase != "melee" and phase != "cross":
		return
	sim.withdraw()
	_casualties()
	outcome = "withdrawn"
	_retreat()


func _choose(choice: String) -> void:
	if phase != "choice":
		return
	_defender_decides(choice)


# ------------------------------------------------------------------ the end: results, and clearing away

func _outcome_text() -> String:
	var nm: String = World.ships[s.type].name.to_lower()
	match outcome:
		"taken": return ("The %s's crew are cut down to the last man. She is ours!" % nm) if player_boards else "Our last men fall... the ship is taken."
		"surrendered": return ("The %s strikes her colours!" % nm) if player_boards else "We strike our colours."
		"repulsed": return "Our boarders are thrown back!" if player_boards else "The boarders are thrown back into their ship!"
		"withdrawn": return "Our men fall back to the ship."
		"broke": return ("The %s cuts the grapnels and pulls clear!" % nm) if player_boards else "We cut the grapnels and pull clear!"
		"abandoned": return "The lines part."
	return ""


func _cleanup() -> void:
	active = false
	phase = ""
	_layer.visible = false
	for fi in _fighters + _bowmen:
		if is_instance_valid(fi.m.node):
			if (fi.m as Dictionary).has("kit") and is_instance_valid(fi.m.kit.root): BattleStations.drop(fi.m)
			(fi.m.node as Node3D).queue_free()
	_fighters.clear()
	_bowmen.clear()
	for b in _bolts: if is_instance_valid(b[0]): (b[0] as Node3D).queue_free()
	_bolts.clear()
	for r in _ropes:
		for seg in r.segs:
			if is_instance_valid(seg): (seg as Node3D).queue_free()
	_ropes.clear()
	if _net:
		_net.queue_free()
		_net = null
	ship.held = false
	s.erase("held")
	if ship.crew:
		ship.crew.oars_in = false
	_apply()


## The results: crews as the fight left them, then whatever the outcome brings.
func _apply() -> void:
	var player_mix: Dictionary = sim.a_mix if player_boards else sim.d_mix
	var npc_mix: Dictionary = sim.d_mix if player_boards else sim.a_mix
	var our_lost: int = sim.a_lost if player_boards else sim.d_lost
	var their_lost: int = sim.d_lost if player_boards else sim.a_lost
	if our_lost > 0 and Officers.effect("spare") != 0.0:                 # (Stage 2.38: the surgeon's part: some of them get up again; under a bad one, fewer than would have)
		var back := our_lost - Officers.lost(our_lost)
		if back < 0: player_mix = CrewTypes.trim(player_mix, mini(-back, maxi(0, CrewTypes.count(player_mix) - 1)))
		else:
			player_mix = player_mix.duplicate()
			for t: String in Game.crew_mix:
				var n := mini(back, int(Game.crew_mix[t]) - int(player_mix.get(t, 0)))
				if n > 0:
					player_mix[t] = int(player_mix.get(t, 0)) + n
					back -= n
		our_lost = Officers.lost(our_lost)
	ship.set_crew_mix(player_mix)
	if our_lost > 0 and randf() < clampf(0.2 + our_lost * 0.03, 0.0, 0.6): Captain.hurt(randf_range(8.0, 22.0), 0.65, "A blade found you in the press.")      # Stage 1.89
	s.mix = npc_mix
	s.crew = CrewTypes.count(npc_mix)
	s.erase("_eff")
	var v: Dictionary = npcs.visual(int(s.uid))
	if not v.is_empty() and v.get("crew") and is_instance_valid(v.crew):
		v.crew.set_manning(float(s.crew) / maxf(1.0, float(World.ships[s.type].crew_max)))
	var nm: String = World.ships[s.type].name.to_lower()
	var tally := "  (our dead %d, theirs %d)" % [our_lost, their_lost]
	if player_boards:
		match outcome:
			"taken", "surrendered":
				_capture(tally)
				return
			"broke":
				_push_apart()
				hud.message("The %s cut loose and got clear.%s" % [nm, tally])
			_:
				_push_apart()
				hud.message("%s%s" % [_outcome_text(), tally])
		return
	# they boarded us
	_cd[int(s.uid)] = COOLDOWN
	f.board_cd = COOLDOWN
	match outcome:
		"surrendered":
			_plunder(tally)
		"taken":
			_ship_lost(tally)
		_:
			_push_apart()
			hud.message("%s%s" % [_outcome_text(), tally])


func _push_apart() -> void:
	var me := Vector2(ship.position.x, ship.position.z)
	var away := ((s.pos as Vector2) - me).normalized()
	s.pos = (s.pos as Vector2) + away * 4.0
	s.speed = 0.0


## The NPC ship is ours: off her fleet, into ours, with a prize crew and her share of the cargo and purse.
func _capture(tally: String) -> void:
	var st: Dictionary = World.ships[s.type]
	var role: String = f.get("role", "trade")
	var tons := 0.0
	for o in f.ships:
		if o.state != "sinking": tons += float(o.tons)
	var share := float(s.tons) / maxf(1.0, tons)
	var cargo := {}
	var fc: Dictionary = f.get("cargo" if role == "trade" else "booty", {})
	for g in fc:
		var q := floorf(float(fc[g]) * share)
		if q > 0.0:
			cargo[g] = q
			fc[g] = float(fc[g]) - q
	if role == "pirate": cargo.trophy = 3 if f.get("bounty", false) else 1          # (Stage 2.39: her flag)
	Renown.attacked(f, s, "lost")
	if role == "pirate" or f.has("smuggler"): Renown.beaten(s)
	if f.has("quest"): Quests.note("catch", {"quest": "q%d" % int(f.quest)})
	Skills.taken(float(s.tons))
	var gold := 0
	match role:
		"trade":
			gold = int(float(f.get("wallet", 0.0)) * share * 0.6)
			f.wallet = float(f.get("wallet", 0.0)) - gold
		"pirate":
			gold = int(_rng.randf_range(150.0, 450.0) * sqrt(float(s.tons) / 30.0))
		_:
			gold = int(_rng.randf_range(20.0, 120.0))
	Game.gold += gold
	Economy.player_money_changed.emit()
	if Fleet.ships.size() >= Renown.fleet_limit():
		_strip(cargo, gold, tally)
		return
	# off her old fleet (it sails on without her, or is gone)
	f.ships.erase(s)
	if (f.ships as Array).is_empty():
		Merchants.fleets.erase(f)
		if not f.has("smuggler") and not f.has("venture"): Merchants._respawn.append([_rng.randf_range(150.0, 360.0), "pirate" if role == "pirate" else ("patrol:" + String(f.from) if role == "patrol" else "trade")])
	else:
		f.trail = [(f.ships[0] as Dictionary).pos]
		(f.get("foes", {}) as Dictionary)["player"] = 120.0
	# her people are let go; a prize crew from ours takes her
	s.mix = {}
	var prize_need := int(ceil(float(st.crew_max) * Ship.CREW_TO_SAIL))
	var spare: int = CrewTypes.count(Game.crew_mix) - int(ship.crew_to_sail())
	var n := clampi(mini(prize_need, spare), 0, prize_need)
	if n > 0:
		var r := CrewTypes.move_hands(Game.crew_mix, {}, n, false)
		ship.set_crew_mix(r[0])
		s.mix = r[1]
	Fleet.add_ship(s, cargo)
	Merchants.forget_visual(int(s.uid))
	Quests.note("take", {"kind": s.type})
	if role == "pirate": Quests.note("beat", {"kind": s.type})
	var goods := 0.0
	for g in cargo: goods += float(cargo[g])
	var line := "The %s is yours! %s" % [String(st.name).to_lower(), tally.strip_edges()]
	line += "\nPrize crew: %d hand%s put aboard%s. Found aboard: %d ducats%s." % [n, "" if n == 1 else "s",
		"" if n >= prize_need else " (too few to sail her — send more from the Fleet screen)", gold,
		(", %d units of cargo" % int(goods)) if goods > 0.0 else ""]
	line += "  Press G for your fleet."
	hud.message(line)
	log_counts.captured = int(log_counts.get("captured", 0)) + 1


## Stage 2.39: with as many ships as will follow him, he keeps none: what she has is taken out of her as far as there is room, the rest thrown over the side, and she is let sink.
func _strip(cargo: Dictionary, gold: int, tally: String) -> void:
	var left := {}
	var got := {}
	var goods: Array = cargo.keys()
	goods.sort_custom(func(a: String, b: String) -> bool: return float(Economy.goods[a].base) > float(Economy.goods[b].base))
	for g: String in goods:
		var n := minf(float(cargo[g]), floorf(Economy.hold_free() + 0.001))
		if n > 0.0:
			Game.cargo[g] = Economy.carried(g) + n
			got[g] = n
		if float(cargo[g]) - n > 0.0: left[g] = float(cargo[g]) - n
	Loot.drop(s.pos, left, float(s.L))
	Economy.player_money_changed.emit()
	s.mix = {}
	s.crew = 0
	s.state = "sinking"
	s.hp = 0.0
	if f.get("role", "") == "pirate": Quests.note("beat", {"kind": s.type})
	hud.message("The %s is taken! %s\nYou have as many ships as will follow you, so she is stripped and scuttled: %d ducats%s." % [String(World.ships[s.type].name).to_lower(), tally.strip_edges(), gold,
		(", " + Loot.text(got)) if not got.is_empty() else ""])
	log_counts.captured = int(log_counts.get("captured", 0)) + 1


## We struck to corsairs (or a patrol): they strip the hold and take half the purse, then let us go.
func _plunder(tally: String) -> void:
	var taken := 0.0
	for g in Game.cargo.keys():
		if Economy.is_supply(g): continue
		taken += float(Game.cargo[g])
		Game.cargo.erase(g)
	Quests.cargo_lost.call_deferred()
	var gold := Game.gold / 2
	Game.gold -= gold
	Economy.player_money_changed.emit()
	_push_apart()
	(f.get("foes", {}) as Dictionary).erase("player")
	if f.get("role", "") == "pirate" or f.get("role", "") == "patrol":
		Merchants._end_fight(f, "won")
	f.board_cd = 600.0
	hud.message("We strike our colours. %s strip the hold (%d units) and take %d ducats, then cast us off.%s" % [Merchants.short_name(f), int(taken), gold, tally])


## Every hand lost: the ship is theirs. Command passes to another ship of the fleet if one is near; otherwise the
## captain alone is put over the side and picked up, and landed at the nearest port.
func _ship_lost(tally: String) -> void:
	(f.get("foes", {}) as Dictionary).erase("player")
	if f.get("role", "") == "pirate" or f.get("role", "") == "patrol":
		Merchants._end_fight(f, "won")
	for i in Fleet.ships.size():
		if Fleet.is_near(Fleet.ships[i]):
			var lost_type: String = ship.type_id
			if Fleet.take_command(i):
				# the old flagship (now the last ship of the fleet) stays with the corsairs
				Fleet.remove_ship(Fleet.ships[-1])
				hud.message("Our ship is taken!%s You escape across to the %s and take command." % [tally, String(World.ships[ship.type_id].name).to_lower()])
				log_counts.ship_lost = int(log_counts.get("ship_lost", 0)) + 1
				return
			Game.ship_type = lost_type
	log_counts.ship_lost = int(log_counts.get("ship_lost", 0)) + 1
	main.lose_ship("Your ship is taken by %s.\nYou are thrown into the sea, picked up by fishermen\nand landed at %%s." % Merchants.short_name(f).to_lower())


# ------------------------------------------------------------------ the crews, drawn

func _spawn_fighters() -> void:
	_fighters.clear()
	for k in _shown_a:
		_fighters.append(_new_fighter("a", A, k, _shown_a))
	for k in _shown_d:
		_fighters.append(_new_fighter("d", D, k, _shown_d))
	for k in _archers:
		var fi := _new_fighter("a", A, k, maxi(2, _archers))
		(fi.sword as Node3D).visible = false
		var z := clampf(float(A.along) + (float(k) / maxf(1.0, _archers - 1.0) - 0.5) * 1.5 * float(A.spread), -float(A.L) * 0.42, float(A.L) * 0.42)
		fi.lp = _spot(A, Vector2(float(A.side) * _half(A, z) * 0.85, z), fi)
		fi.home = fi.lp
		fi.state = "bow"
		fi.t0 = float(k) * 9.5 / _archers + _rng.randf_range(0.0, 1.2)
		_place(fi)
		_bowmen.append(fi)


## Whose men they are (Stage 1.83): dressed and looking as in their part of the world.
func _region_of(info: Dictionary) -> String:
	return "iberia" if info.player else preload("res://scripts/npc_ships.gd").region_of(f)


func _new_fighter(side: String, info: Dictionary, k: int, n: int) -> Dictionary:
	var corsair: bool = info.corsair
	var m := CharacterRig.spawn(Clothing.look(_region_of(info), "man", ["soldier", "sailor", "sailor", "soldier", "gunner", "boatswain"][k % 6], _rng))
	CharacterRig.shadows(m, true)
	CharacterRig.randomize_face(m, _rng)
	(info.model as Node3D).add_child(m.node)
	var sword := _make_sword()
	(m.parts.ForeR as Node3D).add_child(sword)
	sword.position = Vector3(0, -float(m.fore) * 0.85, 0.02)
	var z := float(info.along) + (float(k) / maxf(1.0, n - 1.0) - 0.5) * 2.0 * float(info.spread) + _rng.randf_range(-0.4, 0.4)
	z = clampf(z, -float(info.L) * 0.42, float(info.L) * 0.42)
	var x := float(info.side) * _half(info, z) * _rng.randf_range(0.15, 0.6)
	var lp := _spot(info, Vector2(x, z))
	var fi := {"bp": Vector2(lp.x, lp.z), "br": BodySpace.R, "bw": 1.0, "held": 0.0, "way": [], "way_t": 0.0,
		"m": m, "side": side, "on": info.tag, "lp": lp, "home": lp, "yaw": -float(info.side) * PI * 0.5,
		"state": "idle", "goal": lp, "partner": null, "ph": _rng.randf() * TAU, "rate": _rng.randf_range(2.2, 3.4),
		"walk": 0.0, "fall": 0.0, "jump": {}, "sword": sword, "t0": _rng.randf() * 10.0}
	_place(fi)
	return fi


static func _make_sword() -> Node3D:
	var root := Node3D.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.78, 0.8, 0.84)
	steel.metallic = 0.6
	steel.roughness = 0.35
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.25, 0.18, 0.12)
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.008, 0.62)
	blade.mesh = bm
	blade.material_override = steel
	blade.position = Vector3(0, 0, -0.38)
	root.add_child(blade)
	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.14, 0.025, 0.025)
	guard.mesh = gm
	guard.material_override = dark
	guard.position = Vector3(0, 0, -0.06)
	root.add_child(guard)
	return root


func _info_of(fi: Dictionary) -> Dictionary:
	return A if fi.on == "A" else D


func _place(fi: Dictionary) -> void:
	var node: Node3D = fi.m.node
	if not fi.jump.is_empty():
		return
	var info := _info_of(fi)
	var lp: Vector3 = fi.lp
	lp.y = (info.space as DeckSpace).height(Vector2(lp.x, lp.z), _deck_y(info, lp.z))
	fi.lp = lp
	fi.bp = Vector2(lp.x, lp.z)
	node.position = lp
	node.rotation = Vector3(0, float(fi.yaw), 0)


## Over the rails: from wherever he stands to the other ship's deck by her rail, after `delay` seconds.
func _jump(fi: Dictionary, to: Dictionary, delay: float) -> void:
	var z := float(to.along) + _rng.randf_range(-1.0, 1.0) * float(to.spread)
	z = clampf(z, -float(to.L) * 0.42, float(to.L) * 0.42)
	var x := float(to.side) * _half(to, z) * _rng.randf_range(0.35, 0.65)
	if to.tag == "A" and fi.has("home") and fi.on == "D":
		x = fi.home.x
		z = fi.home.z
	var land := _spot(to, Vector2(x, z), fi)
	fi.jump = {"to": to, "land": land, "t": -delay, "dur": 0.75}
	fi.state = "jump"


# ------------------------------------------------------------------ Stage 1.80: a place for everybody
# Every man has a body (body_space.gd) and stays on the deck of the ship he is on (deck_space.gd).

## How many men the deck will hold with room to swing a sword.
static func _room_for(info: Dictionary) -> int:
	var sp: DeckSpace = info.space
	return clampi(int((sp.grid.size() - sp.grid.count(0)) * sp.cell * sp.cell / 1.3), 1, SHOWN * 2)


## The free place on a ship's deck nearest to `want`: nobody stands there, nobody is about to land there.
func _spot(info: Dictionary, want: Vector2, me := {}) -> Vector3:
	var sp: DeckSpace = info.space
	var taken: Array = _fixed_on(info).map(func(o: Dictionary) -> Vector2: return o.bp)
	for o: Dictionary in _fighters + _bowmen:
		if is_same(o, me): continue
		if not (o.jump as Dictionary).is_empty():
			if is_same(o.jump.to, info): taken.append(Vector2(o.jump.land.x, o.jump.land.z))
			if o.on == info.tag and float(o.jump.t) < 0.0: taken.append(o.bp)
		elif o.on == info.tag: taken.append(o.bp)
	var best := sp.nearest(want, 1, 6.0)
	for gap: float in [0.75, BodySpace.R * 2.0 + 0.02]:
		var bd := 7.0
		for j in sp.nz:
			for i in sp.nx:
				var g := sp.at_cell(Vector2i(i, j))
				if g == 0: continue
				var p := sp.point(Vector2i(i, j))
				var d := p.distance_to(want) + (0.8 if g == 1 else 0.0)
				if d >= bd: continue
				var free := true
				for q: Vector2 in taken:
					if absf(q.x - p.x) < gap and absf(q.y - p.y) < gap and q.distance_to(p) < gap:
						free = false
						break
				if free:
					bd = d
					best = p
		if bd < 7.0: break
	return Vector3(best.x, sp.height(best, _deck_y(info, best.y)), best.y)


## The helmsman, who stays at his post through it all.
func _fixed_on(info: Dictionary) -> Array:
	var crew = info.crew
	if crew and is_instance_valid(crew) and not crew.captain.is_empty() and (crew.captain.node as Node3D).visible:
		return [crew.captain]
	return []


func _men_on(info: Dictionary, dead := false) -> Array:
	var out: Array = _fixed_on(info)
	for o: Dictionary in _fighters + _bowmen:
		if o.on == info.tag and (dead or o.state != "dead") and ((o.jump as Dictionary).is_empty() or float(o.jump.t) < 0.0): out.append(o)
	return out


func _on_deck(from: Vector2, to: Vector2, fi: Dictionary) -> bool:
	var sp: DeckSpace = _info_of(fi).space
	return sp.at(to) > 0 or sp.at(from) == 0 and to.distance_to(sp.nearest(from)) < from.distance_to(sp.nearest(from))


## All who touch are moved apart, on each deck.
func _make_room(delta: float) -> void:
	for info: Dictionary in [A, D]:
		var men := _men_on(info)
		BodySpace.relax(men, delta, _on_deck)
		for fi: Dictionary in men:
			if not fi.has("lp"): continue
			var p: Vector2 = fi.bp
			if p.x == (fi.lp as Vector3).x and p.y == (fi.lp as Vector3).z: continue
			fi.lp = Vector3(p.x, 0.0, p.y)
			fi.lp.y = (info.space as DeckSpace).height(p, _deck_y(info, p.y))
			(fi.m.node as Node3D).position = fi.lp


## A step toward the man he means to fight, round masts and other men. Returns how far he got.
func _advance(fi: Dictionary, foe: Vector2, delta: float) -> float:
	var info := _info_of(fi)
	var sp: DeckSpace = info.space
	fi.way_t = float(fi.way_t) - delta
	if float(fi.way_t) <= 0.0 or (fi.way as Array).is_empty():
		fi.way_t = 0.8
		fi.way = sp.way(fi.bp, foe, _men_on(info).filter(func(o: Dictionary) -> bool: return o.get("state", "") == "fight" and not is_same(o, fi)), _fixed_on(info))
	var goal: Vector2 = fi.way[0] if not (fi.way as Array).is_empty() else foe
	var from: Vector2 = fi.bp
	var p := BodySpace.steer(fi, goal, 1.9 * delta, _men_on(info), _on_deck)
	if p.distance_to(goal) < 0.15 and not (fi.way as Array).is_empty(): (fi.way as Array).pop_front()
	fi.lp = Vector3(p.x, 0.0, p.y)
	fi.bp = p
	var went := from.distance_to(p)
	fi.held = 0.0 if went > 0.5 * delta else float(fi.held) + delta
	fi.bpush = 0.15 if float(fi.held) > 0.4 else 0.0
	return went


func _nearest_foe(fi: Dictionary) -> Dictionary:
	var best := {}
	var bd := INF
	for o: Dictionary in _fighters:
		if o.side == fi.side or o.state == "dead" or o.on != fi.on or not (o.jump as Dictionary).is_empty(): continue
		var d: float = (o.bp as Vector2).distance_to(fi.bp) + (1.5 if o.partner != null and not is_same(o.partner, fi) else 0.0)
		if d < bd:
			bd = d
			best = o
	return best


func _pair_up() -> void:
	var defenders: Array = []
	for fi in _fighters:
		if fi.side == "d" and fi.state != "dead": defenders.append(fi)
	if defenders.is_empty():
		return
	var k := 0
	for fi in _fighters:
		if fi.side != "a" or fi.state == "dead" or fi.on != "D": continue
		var foe: Dictionary = _nearest_foe(fi)
		if foe.is_empty(): foe = defenders[k % defenders.size()]
		k += 1
		fi.partner = foe
		if foe.partner == null:
			foe.partner = fi
		fi.state = "close"
		foe.state = "close" if foe.state != "dead" else foe.state


## Fallen men: as many of the shown men fall as the crew's losses call for.
func _casualties() -> void:
	for side in ["a", "d"]:
		var shown := _shown_a if side == "a" else _shown_d
		var start: int = sim.a_start if side == "a" else sim.d_start
		var men: int = sim.men(side)
		var target := 0 if men <= 0 else clampi(int(ceil(float(shown) * men / maxf(1.0, start))), 1, shown)
		var alive: Array = []
		for fi in _fighters:
			if fi.side == side and fi.state != "dead": alive.append(fi)
		alive.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.state == "fight") > int(b.state == "fight"))
		while alive.size() > target:
			var fi: Dictionary = alive.pop_front()
			fi.state = "dead"
			fi.fall = 0.0
			fi.fall_dir = -1.0 if _rng.randf() < 0.6 else 1.0
			if fi.partner is Dictionary and is_same((fi.partner as Dictionary).get("partner"), fi):
				(fi.partner as Dictionary).partner = null
	# survivors whose foe fell find another
	if phase == "melee":
		for fi in _fighters:
			if fi.side == "a" and fi.state != "dead" and fi.on == "D" and (fi.partner == null or (fi.partner as Dictionary).state == "dead"):
				var o := _nearest_foe(fi)
				if not o.is_empty():
					fi.partner = o
					fi.state = "close"


## A crossbowman at his own rail: he picks out a man on the other deck with none of his own before him, and shoots when he has spanned.
func _bow(fi: Dictionary, delta: float) -> void:
	var m: Dictionary = fi.m
	_place(fi)
	var t := _t + float(fi.t0)
	var f := fposmod(t, 9.5) / 9.5
	var mine := (m.node as Node3D).global_position
	if f < 0.46 or not fi.get("mark") is Dictionary or fi.mark.state == "dead" or not is_instance_valid(fi.mark.m.node):
		fi.mark = null
		var bd := INF
		for o: Dictionary in _fighters:
			if o.side != "d" or o.state == "dead" or not is_instance_valid(o.m.node): continue
			var at := (o.m.node as Node3D).global_position
			var d := at.distance_to(mine)
			for w: Dictionary in _fighters:
				if w.side == "a" and w.state != "dead" and is_instance_valid(w.m.node) and Geometry3D.get_closest_point_to_segment((w.m.node as Node3D).global_position, mine, at).distance_to((w.m.node as Node3D).global_position) < 0.7: d += 20.0
			if d < bd:
				bd = d
				fi.mark = o
		fi.clear = bd < 20.0
	if fi.mark is Dictionary:
		var q := (A.model as Node3D).to_local((fi.mark.m.node as Node3D).global_position) - (fi.lp as Vector3)
		fi.yaw = lerp_angle(float(fi.yaw), atan2(-q.x, -q.z), minf(1.0, delta * 4.0))
	# (no clear shot, or nobody to shoot at: the bow stays spanned and lowered, and he waits)
	var ready: bool = phase in ["cross", "melee"] and fi.mark is Dictionary and fi.get("clear", false)
	if not ready and f >= 0.46:
		fi.t0 = float(fi.t0) - delta
		t = _t + float(fi.t0)
		if f > 0.50: t = floorf(t / 9.5) * 9.5 + 0.47 * 9.5; fi.t0 = t - _t
	var post := {"job": "shooter", "yaw": float(fi.yaw), "still": true}
	BattleStations._shoot(A.crew, m, post, t, delta)
	var g := fposmod(t, 9.5) / 9.5
	if float(fi.get("was", 0.0)) < 0.90 and g >= 0.90 and ready:
		var from: Vector3 = ((m.kit.bow as Node3D).global_transform) * Vector3(0, 0.02, -0.4)
		var to := (fi.mark.m.node as Node3D).global_position + Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(0.8, 1.35), _rng.randf_range(-0.25, 0.25))
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.014, 0.014, 0.36)
		b.mesh = bm
		var bt := StandardMaterial3D.new()
		bt.albedo_color = Color(0.42, 0.30, 0.18)
		b.material_override = bt
		add_child(b)
		b.look_at_from_position(from, to)
		_bolts.append([b, from, to, 0.0])
		log_counts.bolts = int(log_counts.get("bolts", 0)) + 1
	fi.was = g


func _fly_bolts(delta: float) -> void:
	for b: Array in _bolts.duplicate():
		b[3] = float(b[3]) + delta
		var u := float(b[3]) * 38.0 / maxf(0.5, (b[1] as Vector3).distance_to(b[2]))
		if u >= 1.0:
			(b[0] as Node3D).queue_free()
			_bolts.erase(b)
		else: (b[0] as Node3D).global_position = (b[1] as Vector3).lerp(b[2], u)


func _update_fighters(delta: float) -> void:
	_fly_bolts(delta)
	for fi: Dictionary in _bowmen:
		if not is_instance_valid(fi.m.node): continue
		if fi.state == "bow" and sim.men("a") <= 0: fi.state = "surrender"
		if fi.state != "bow": BattleStations.drop(fi.m)
		if fi.state == "bow": _bow(fi, delta)
		CharacterRig.cloth_update(fi.m)
		if fi.state == "bow": CharacterRig.face_update(fi.m, delta, _t + float(fi.t0), "stern")
	for fi in _fighters + _bowmen.filter(func(o: Dictionary) -> bool: return o.state != "bow"):
		var m: Dictionary = fi.m
		if not is_instance_valid(m.node):
			continue
		var node: Node3D = m.node
		var tt := _t + float(fi.t0)
		match String(fi.state):
			"jump":
				var j: Dictionary = fi.jump
				j.t = float(j.t) + delta
				if float(j.t) < 0.0:
					_stance(m, tt, 0.0)
					continue
				if not j.has("from"):
					j.from = node.global_position
					var gp := node.global_transform
					node.get_parent().remove_child(node)
					add_child(node)
					node.global_transform = gp
				var to: Dictionary = j.to
				var dest := (to.model as Node3D).to_global(j.land)
				var u := clampf(float(j.t) / float(j.dur), 0.0, 1.0)
				node.global_position = (j.from as Vector3).lerp(dest, u) + Vector3(0, 1.5 * sin(PI * u), 0)
				var dirv := dest - (j.from as Vector3)
				node.rotation = Vector3(0, atan2(-dirv.x, -dirv.z), 0)
				CharacterRig.pose(m, Vector3(1.2, 0, 0.5), Vector3(1.8, 0, -0.4), 0.9, -0.2, Vector3(-0.2, 0, 0), Vector3.ZERO, 0.0, -1.3, -0.6, 0.4, 0.5, false)
				if u >= 1.0:
					node.get_parent().remove_child(node)
					(to.model as Node3D).add_child(node)
					fi.on = to.tag
					fi.lp = j.land
					# boarders landing on the enemy deck face inboard; men back aboard their own face the enemy
					fi.yaw = float(to.side) * PI * 0.5 if to.tag == "D" else -float(to.side) * PI * 0.5
					fi.jump = {}
					fi.state = "idle" if phase != "melee" else "close"
					_place(fi)
			"close":
				var p = fi.partner
				if p == null or (p as Dictionary).state == "dead" or (p as Dictionary).on != fi.on:
					fi.state = "idle"
					continue
				var q: Vector3 = (p as Dictionary).lp
				var me: Vector3 = fi.lp
				var d := Vector2(q.x - me.x, q.z - me.z)
				var dist := d.length()
				if dist > 1.15:
					var step := _advance(fi, Vector2(q.x, q.z), delta)
					fi.walk = float(fi.walk) + CharacterRig.steps(m, step, step / maxf(delta, 0.001))
					if float(fi.held) < 0.3: CharacterRig.walk_pose(m, float(fi.walk), 1.0, tt)
					else: _stance(m, tt, 1.0)
					if float(fi.held) > 1.5:
						# he can't get at him for the press: whoever is nearest, then
						fi.held = 0.0
						fi.way = []
						var o := _nearest_foe(fi)
						if not o.is_empty(): fi.partner = o
						if not o.is_empty() and (o.bp as Vector2).distance_to(fi.bp) < 1.8: fi.state = "fight"
				else:
					fi.state = "fight"
					fi.held = 0.0
					fi.bpush = 0.0
					if (p as Dictionary).state == "idle" or (p as Dictionary).state == "close":
						(p as Dictionary).state = "fight"
						(p as Dictionary).partner = fi
				if dist > 0.01:
					fi.yaw = atan2(-d.x, -d.y)
				_place(fi)
			"fight":
				var p2 = fi.partner
				if p2 == null or (p2 as Dictionary).state == "dead":
					fi.state = "idle"
					continue
				var q2: Vector3 = (p2 as Dictionary).lp
				var d2 := Vector2(q2.x - (fi.lp as Vector3).x, q2.z - (fi.lp as Vector3).z)
				if d2.length() > 0.01:
					fi.yaw = atan2(-d2.x, -d2.y)
				if d2.length() > 2.0:
					fi.state = "close"
				fi.ph = float(fi.ph) + delta * float(fi.rate)
				_swing(m, float(fi.ph), tt)
				_place(fi)
			"dead":
				fi.fall = minf(1.0, float(fi.fall) + delta * 1.8)
				var e := float(fi.fall)
				e = e * e * (3.0 - 2.0 * e)
				CharacterRig.pose(m, Vector3(0.4 + e * 1.2, 0, 0.6), Vector3(0.3 + e * 1.6, 0, -0.6), 0.2 * e, -0.1 * e, Vector3.ZERO, Vector3(0.3 * e, 0, 0), 0.0, -0.3 * e, -0.1 * e, 0.15, 0.15, false)
				node.position = (fi.lp as Vector3) + Vector3(0, 0.12 * e, 0)
				node.rotation = Vector3(float(fi.get("fall_dir", -1.0)) * 1.5 * e, float(fi.yaw), 0)
			"surrender":
				(fi.sword as Node3D).visible = false
				CharacterRig.pose(m, Vector3(2.8, 0, 0.35), Vector3(2.8, 0, -0.35), 0.0, 0.0, Vector3(0.05, 0, 0), Vector3(-0.25, 0, 0), 0.0, 0.0, 0.0, 0.3, 0.3)
				_place(fi)
			"cheer":
				var w := maxf(0.0, sin(tt * 5.0))
				CharacterRig.pose(m, Vector3(0.3, 0, 0.3), Vector3(2.4 + w * 0.5, 0, -0.2), 0.0, 0.0, Vector3(0.1, 0, 0), Vector3(0.25, 0, 0), 0.0, -0.12 * (1.0 - w), -0.12 * (1.0 - w), 0.2, 0.3)
				_place(fi)
			_:
				_stance(m, tt, 1.0)
				_place(fi)
		CharacterRig.cloth_update(m)
		CharacterRig.face_update(m, delta, tt, {"fight": "angry", "close": "stern", "surrender": "worried", "cheer": "happy", "dead": "sleep"}.get(fi.state, ""))
	_make_room(delta)


## Ready, blade up, weight on the balls of the feet.
static func _stance(m: Dictionary, t: float, ready: float) -> void:
	var sway := sin(t * 1.9) * 0.05
	CharacterRig.pose(m, Vector3(0.5 * ready, 0, 0.35), Vector3(0.9 * ready + sway, 0, -0.2), 0.3 * ready, -0.25 * ready,
		Vector3(-0.08 * ready, sway, 0), Vector3(0.05, 0, 0), 0.0, -0.3 * ready, -0.25 * ready, 0.3, 0.8 * ready + 0.15)


## Cut and parry: the sword arm rises and strikes down; the body turns into the blow.
static func _swing(m: Dictionary, ph: float, t: float) -> void:
	var s := sin(ph)
	var up := maxf(0.0, s)
	CharacterRig.pose(m, Vector3(0.7 - 0.2 * s, 0, 0.35), Vector3(1.55 + 1.05 * s, 0, -0.25 - 0.15 * up), 0.35, -0.3,
		Vector3(-0.1 - 0.1 * (1.0 - up), 0.25 * s, 0), Vector3(0.05, -0.2 * s, 0), 0.0, -0.35, -0.3, 0.5, 0.35 + 0.45 * up)


# ------------------------------------------------------------------ grapnels and boarding nets

func _make_ropes() -> void:
	_ropes.clear()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.33, 0.2)
	mat.roughness = 1.0
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.04
	cyl.bottom_radius = 0.04
	cyl.height = 1.0
	cyl.radial_segments = 5
	cyl.rings = 1
	var hook := SphereMesh.new()
	hook.radius = 0.09
	hook.height = 0.18
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.2, 0.22)
	for k in ROPES:
		var segs: Array = []
		for i in 7:
			var mi := MeshInstance3D.new()
			mi.mesh = cyl
			mi.material_override = mat
			mi.visible = false
			add_child(mi)
			segs.append(mi)
		var h := MeshInstance3D.new()
		h.mesh = hook
		h.material_override = iron
		h.visible = false
		add_child(h)
		segs.append(h)
		_ropes.append({"segs": segs, "t0": 0.15 + k * 0.28, "k": k, "wob": _rng.randf() * TAU})
	_net_im = ImmediateMesh.new()
	_net = MeshInstance3D.new()
	_net.mesh = _net_im
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = NET_SHADER
	sm.shader = sh
	_net.material_override = sm
	_net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_net)


func _update_ropes(_delta: float) -> void:
	var t := _t
	var since := phase_t if phase == "grapple" else 99.0
	var fade := 1.0
	if phase == "over" and outcome in ["repulsed", "withdrawn", "broke", "abandoned"]:
		fade = clampf(1.0 - _end_t / 1.2, 0.0, 1.0)            # the lines are cut
	for r in _ropes:
		var segs: Array = r.segs
		var a := _g(A, _rail_local(A, int(r.k), ROPES))
		var d := _g(D, _rail_local(D, int(r.k), ROPES))
		var u := clampf((since - float(r.t0)) / 0.55, 0.0, 1.0)
		var visible := since > float(r.t0) and fade > 0.0
		var end := a.lerp(d, u) + Vector3(0, 1.8 * sin(PI * u), 0)
		var sag := (0.35 + 0.12 * sin(t * 1.3 + float(r.wob))) * (1.0 if u >= 1.0 else 0.1)
		if fade < 1.0:
			end = d + Vector3(0, -2.0 * (1.0 - fade), 0)
		var prev := a
		for i in 7:
			var mi: MeshInstance3D = segs[i]
			var v := float(i + 1) / 7.0
			var p := a.lerp(end, v) - Vector3(0, sag * 4.0 * v * (1.0 - v), 0)
			_segment(mi, prev, p, visible)
			prev = p
		var h: MeshInstance3D = segs[7]
		h.visible = visible
		h.global_position = end
	# the boarding net, spread from the boarders' rail once the grapnels hold
	_net_im.clear_surfaces()
	var p_net := clampf((since - 1.7) / 0.8, 0.0, 1.0) * fade
	if p_net <= 0.0:
		return
	var a0 := _g(A, _rail_local(A, 0, 2))
	var a1 := _g(A, _rail_local(A, 1, 2))
	var d0 := _g(D, _rail_local(D, 0, 2))
	var d1 := _g(D, _rail_local(D, 1, 2))
	var cols := 8
	var rows := 5
	_net_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in cols:
		for j in rows:
			var quad: Array = []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var uu := float(c[0]) / cols
				var vv := float(c[1]) / rows * p_net
				var ra := a0.lerp(a1, uu)
				var rd := d0.lerp(d1, uu)
				# thrown up and over: the net arches across the gap from rail to rail, weighted down at the far side
				var pos := ra.lerp(rd, vv) + Vector3(0, 1.1 * sin(PI * vv) * p_net, 0)
				quad.append([pos, Vector2(uu, vv)])
			for idx in [0, 1, 2, 0, 2, 3]:
				_net_im.surface_set_uv(quad[idx][1])
				_net_im.surface_add_vertex(quad[idx][0])
	_net_im.surface_end()


static func _segment(mi: MeshInstance3D, a: Vector3, b: Vector3, show: bool) -> void:
	var d := b - a
	var len := d.length()
	mi.visible = show and len > 0.01
	if not mi.visible:
		return
	var y := d / len
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.global_transform = Transform3D(Basis(x, y * len, z), (a + b) * 0.5)


# ------------------------------------------------------------------ the panel

func _build_panel() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 6
	_layer.visible = false
	add_child(_layer)
	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_top", 14)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(top)
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(cc)
	_panel = UIKit.panel(620.0)
	cc.add_child(_panel)
	var v := UIKit.vbox(_panel, 8)
	_title = UIKit.label(v, "", 20, UIKit.NAVY)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	v.add_child(row)
	_cols.clear()
	for who in ["Our crew", "Theirs"]:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		var nm := UIKit.label(c, who, 16, UIKit.INK)
		var men := UIKit.label(c, "", 15, UIKit.INK)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 14)
		bar.show_percentage = false
		c.add_child(bar)
		var wind := UIKit.label(c, "", 13, UIKit.INK)
		_cols.append({"name": nm, "men": men, "bar": bar, "wind": wind})
	_status = UIKit.label(v, "", 15, UIKit.INK)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 10)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_buttons)


func _refresh_panel(force: bool) -> void:
	if sim == null:
		return
	var sides := ["a", "d"] if player_boards else ["d", "a"]
	for k in 2:
		var sd: String = sides[k]
		var c: Dictionary = _cols[k]
		var start: int = sim.a_start if sd == "a" else sim.d_start
		(c.men as Label).text = "%d men  ·  %d fallen" % [sim.men(sd), sim.lost(sd)]
		(c.bar as ProgressBar).max_value = maxf(1.0, start)
		(c.bar as ProgressBar).value = sim.men(sd)
		var stam: float = sim.a_stam if sd == "a" else sim.d_stam
		(c.wind as Label).text = "strength %d  ·  %s" % [int(sim.strength(sd)), "fresh" if stam > 0.8 else ("tiring" if stam > 0.5 else "exhausted")]
	if phase != "over":
		match phase:
			"grapple": _status.text = "Grapnels thrown — the ships are hauled together."
			"cross": _status.text = ("Our boarders swarm across!" if player_boards else "Their boarders swarm across!")
			"melee": _status.text = "Hand to hand on %s deck  ·  bout %d" % ["the enemy's" if player_boards else "our", int(sim.bouts)]
			"choice": _status.text = "We are losing the deck. Cut loose (%d%% chance), fight on, or strike our colours?" % int(round(sim.break_chance() * 100.0)) if sim.can_break() \
				else "We are losing the deck, and too weak to cut loose. Fight on, or strike our colours?"
			"retreat": _status.text = _outcome_text()
	var key := phase + ("p" if player_boards else "n")
	if not force and key == _btn_key:
		return
	_btn_key = key
	for b in _buttons.get_children():
		b.queue_free()
	if player_boards and (phase == "melee" or phase == "cross"):
		UIKit.button(_buttons, "Fall back", _fall_back, 38.0)
	elif phase == "choice":
		UIKit.button(_buttons, "Fight on", _choose.bind("fight"), 38.0)
		var b := UIKit.button(_buttons, "Cut loose (%d%%)" % int(round(sim.break_chance() * 100.0)), _choose.bind("break"), 38.0)
		b.disabled = not sim.can_break()
		UIKit.button(_buttons, "Strike our colours", _choose.bind("surrender"), 38.0)
