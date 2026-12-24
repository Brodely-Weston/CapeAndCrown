extends CanvasLayer
## Stage 1.87: the corsair who lies in wait for the captain on his first errand (a quest step {do: "ambush", from: port}). Once he is a
## little way beyond the waters that port's patrols keep safe, a lone corsair barca, short of hands and foul below, puts out for
## him; everything stands still while he is asked: fight, or run? Either way the step is done, and the next ({do: "clear"}) lasts until
## she is sunk, taken, driven off or left behind (or he is in port, or in the water himself).

signal chosen(fight: bool)

const BEYOND := 70.0            # metres past the edge of the safe waters
const AWAY := 430.0             # how far off she is when she is seen
const HANDS := 7                # aboard her: enough to be dangerous to ten green lads, not more
const HULL := 0.7               # her planks are not what they were
const SLOW_CHASE := 0.74        # her speed for her type if he runs...
const SLOW_FIGHT := 0.9         # ...or stands
const GIVES_UP := 640.0         # how far she will follow one who runs

var main: Node3D
var ship: Ship
var fleet_id := -1
var fled := false
var _t := 0.0
var _asking := false
var _text: Label
var _fight: Button
var _run: Button


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 9
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIKit.dim(self, 0.28)
	var p := UIKit.panel(700.0)
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.position.y -= 40.0
	var v := UIKit.vbox(p, 10)
	UIKit.label(v, "A corsair!", 28, Color(0.62, 0.16, 0.1))
	_text = UIKit.label(v, "", 17)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(630, 0)
	_fight = UIKit.button(v, "", choose.bind(true))
	_run = UIKit.button(v, "", choose.bind(false))
	for b: Button in [_fight, _run]:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 17)


## The quest with this step now ({} if none).
func _quest(what: String) -> Dictionary:
	for q: Dictionary in Quests.active:
		if Quests.step(q).do == what: return q
	return {}


func _process(delta: float) -> void:
	if get_tree().paused or _asking: return
	_t += delta
	if _t < 0.4: return
	_t = 0.0
	if not _quest("clear").is_empty(): _watch()
	elif not ship.docked and not ship.wrecked and not main.boarding.active and main.cine_focus == null:
		var q := _quest("ambush")
		if not q.is_empty() and out_of_safety(Quests.step(q)): spring()


func _here() -> Vector2:
	return Vector2(ship.position.x, ship.position.z)


## Beyond the port's safe waters, and not just then at another's quay. (The villages down the coast keep no patrol; to slip into one
## is as good a way out as any.)
func out_of_safety(s: Dictionary) -> bool:
	return Merchants.ready_done and Merchants.roads(World.port_by_id(s.from)).distance_to(_here()) > Merchants.SAFE_RADIUS + BEYOND and Merchants.coast_dist(_here()) > 150.0


## She appears: ahead of us if there is water there, else wherever there is.
func spring() -> bool:
	var at := Vector2.INF
	for a: float in [0.6, -0.6, 0.95, -0.95, 0.25, -0.25, 1.4, -1.4, 1.9, -1.9, 2.5, -2.5, PI]:
		var to := ship.heading + a
		var dir := Vector2(-sin(to), -cos(to))
		var open := true
		for k in range(1, 13):
			var q := _here() + dir * (AWAY + 60.0) * k / 12.0
			if World.height_at(q.x, q.y) > -3.0: open = false
		if open:
			at = _here() + dir * AWAY
			break
	if at == Vector2.INF: return false                    # (hemmed in: wait for sea room)
	var f := {}
	for i in 6:
		var to_us := _here() - at
		f = Merchants.debug_pirates_at("skiff", at, atan2(-to_us.x, -to_us.y))
		if not f.is_empty(): break
	if f.is_empty(): return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502
	for s: Dictionary in f.ships:
		s.crew = HANDS
		s.mix = CrewTypes.make_mix(HANDS, "pirate", rng)
		s.erase("_eff")
		s.hp = float(s.max_hp) * HULL
	fleet_id = int(f.id)
	_ask(at)
	return true


func _ask(at: Vector2) -> void:
	_asking = true
	for p: CanvasLayer in [main.world_map, main.journal, main.inventory, main.wardrobe, main.fleet_panel, main.fittings_panel]:
		if p.visible: p.close()                            # (nothing between him and her)
	var guns: bool = not Combat.player_batteries().is_empty()
	var d := at - _here()
	_text.text = "A barca has slipped her anchorage to the %s and is steering straight for you, no colours flying and too many men at her rail. The King's patrols are behind you. The lads are all looking at you.\n\nWhat are your orders, Captain?" % Quests._bearing(_here(), at)
	_fight.text = "1   Stand and fight.   " + ("(hold Shift and look over your side to lay the guns, left button to fire; B boards her)" if guns else "(no guns aboard: B boards her, close alongside)")
	_run.text = "2   Run for it.   (all sail with W: her bottom is foul, and you are faster)"
	if not main.rig.first_person:                         # look her way
		main.rig.yaw = clampf(angle_difference(ship.heading, atan2(-d.x, -d.y)) + 0.2, -2.4, 2.4)          # (over our own ship's shoulder)
		main.rig.pitch = 0.34
		main.rig._process(1.0)
	visible = true
	get_tree().paused = true


func _input(event: InputEvent) -> void:
	if not _asking or not (event is InputEventKey): return
	get_viewport().set_input_as_handled()                 # (an answer first)
	if event.pressed and not event.echo:
		if event.physical_keycode in [KEY_1, KEY_KP_1]: choose(true)
		elif event.physical_keycode in [KEY_2, KEY_KP_2]: choose(false)


func choose(fight: bool) -> void:
	if not _asking: return
	_asking = false
	visible = false
	get_tree().paused = false
	fled = not fight
	var f := Merchants.fleet_by_id(fleet_id)
	if not f.is_empty():
		for s: Dictionary in f.ships: s.laden = SLOW_FIGHT if fight else SLOW_CHASE
		if fled: f.chase = GIVES_UP
	var q := _quest("ambush")
	Quests.note("ambush")
	if not q.is_empty() and Quests.step(q).do == "clear":
		Quests.step(q).text = "Drive the corsair off: Q and E fire the guns, B boards her" if fight else "Outrun the corsair: all sail (W), away from her, with the wind behind you"
		Quests.changed.emit()
	main.hud.message("“Run out the guns! Hold your fire till she's close!”" if fight else "“All hands, make sail! Put her stern to them!”")
	chosen.emit(fight)


## Is she still after us?
func _watch() -> void:
	var f := Merchants.fleet_by_id(fleet_id)
	var how := ""
	if ship.docked or ship.wrecked: how = "in"
	elif main.boarding.active: return
	elif f.is_empty() or (f.ships as Array).all(func(s: Dictionary) -> bool: return s.state == "sinking"): how = "beaten"
	elif f.mode == "flee": how = "driven"
	elif not (f.mode in ["hunt", "fight"] and f.target is String): how = "lost"
	if how == "": return
	if fleet_id < 0 and how == "beaten": how = "lost"      # (a game loaded in the middle of it: she is gone)
	fleet_id = -1
	match how:
		"beaten": main.hud.message("She's done for! The lads are cheering themselves hoarse.")
		"driven": main.hud.message("She has had enough: the corsair bears away.")
		"lost": main.hud.message("The corsair falls astern and gives it up.")
	Quests.note("clear", {"how": how})
