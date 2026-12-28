extends CanvasLayer
## Stage 1.87: the corsair who lies in wait for the captain on his first errand (a quest step {do: "ambush", from: port}). Once he is a
## little way beyond the waters that port's patrols keep safe, a lone corsair barca, short of hands and foul below, puts out for
## him. Stage 2.42: a short scene shows her from close by, and then he is asked how he will fight her: with his guns, or by boarding. There is no running from this one: the next step
## ({do: "clear"}) lasts until she is sunk or taken, or has fled for good; if he leaves her behind, puts in somewhere or is wrecked, she is waiting when he comes out again. She has four men
## left, a rotten hull and nothing to lose (Merchants: a fleet that is "desperate" does not weigh the odds, and runs only when she is badly hurt; and then not fast).

signal chosen(guns: bool)

const BEYOND := 70.0            # metres past the edge of the safe waters
const AWAY := 430.0             # how far off she is when she is seen
const HANDS := 4                # aboard her: barely enough to sail her (Stage 2.42; there were seven)
const HULL := 0.6               # her planks are not what they were
const SLOW := 0.95              # her speed for her type as she comes on
const LEFT := 1100.0            # so far off, she has lost us: she will turn up again
const AGAIN := 25.0             # seconds till then

var main: Node3D
var ship: Ship
var fleet_id := -1
var guns_first := true
var film: Cine                  # her entrance, while it plays
var hurry := false              # (tests: it is over at once)
var _ran := false               # she has turned to run
var _again := 0.0
var _t := 0.0
var _asking := false
var _text: Label
var _fight: Button
var _board: Button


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
	p.offset_bottom = -34.0
	p.offset_top = -34.0
	var v := UIKit.vbox(p, 10)
	UIKit.label(v, "A corsair!", 28, Color(0.62, 0.16, 0.1))
	_text = UIKit.label(v, "", 17)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(630, 0)
	_fight = UIKit.button(v, "", choose.bind(true))
	_board = UIKit.button(v, "", choose.bind(false))
	for b: Button in [_fight, _board]:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 17)


## The quest with this step now ({} if none).
func _quest(what: String) -> Dictionary:
	for q: Dictionary in Quests.active:
		if Quests.step(q).do == what: return q
	return {}


func _process(delta: float) -> void:
	if get_tree().paused or _asking or film != null: return
	_t += delta
	_again = maxf(0.0, _again - delta)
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
func spring(first := true) -> bool:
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
		s.laden = SLOW
	f.desperate = true
	fleet_id = int(f.id)
	_ran = false
	if first: _enter(at)
	else: main.hud.message("“Sail ho! It's her again, Captain, the corsair!”")
	return true


## Stage 2.42: she makes her entrance: first as she is seen from our deck, then from close by.
func _enter(at: Vector2) -> void:
	_close_all()
	film = Cine.new()
	film.allow_pause = false
	film.hurry = hurry
	add_child(film)
	main.prologue = film                                  # (nothing to be saved meanwhile, nor is the captain at the helm's business)
	main.hud.visible = false
	var cam: Camera3D = main.rig.cam
	var fov := cam.fov
	var fp: bool = main.rig.first_person
	if fp: main.rig.set_first_person(false)
	main.rig.set_process(false)
	main.rig.set_process_unhandled_input(false)
	film.bars(true)
	var d := at - _here()
	var she := func() -> Array:                           # where she is now, and which way she heads
		var f := Merchants.fleet_by_id(fleet_id)
		if f.is_empty(): return [at, atan2(d.x, d.y)]
		return [f.ships[0].pos, float(f.ships[0].heading)]
	var v3 := func(q: Vector2, up: float) -> Vector3: return Vector3(q.x, up, q.y)
	# from our own deck, as through a glass
	film.say("“Sail to the %s, Captain! She's slipped her anchorage, and that's the corsairs' black and red she's flying.”" % Quests._bearing(_here(), at), 4.6)
	await film.over(4.8, func(u: float) -> void:
		var to: Vector2 = she.call()[0]
		var dir := (to - _here()).normalized()
		var side := Vector2(-dir.y, dir.x)
		cam.fov = lerpf(58.0, 13.0, Cine.ease_io(clampf(u * 1.35 - 0.2, 0.0, 1.0)))
		cam.global_position = v3.call(_here() - dir * 15.0 + side * 6.5, 7.5)
		cam.look_at(v3.call(to, 4.0), Vector3.UP))
	# close by: round her bow and along her side
	film.say("But she comes on slowly, and there are only four men to be seen aboard her, where there should be twenty.", 6.6)
	await film.over(7.0, func(u: float) -> void:
		var s: Array = she.call()
		var fwd := Vector2(-sin(s[1]), -cos(s[1]))
		var side := Vector2(-fwd.y, fwd.x)
		var k := Cine.ease_io(u)
		cam.fov = 46.0
		cam.global_position = v3.call((s[0] as Vector2) + fwd * lerpf(24.0, 5.0, k) + side * lerpf(9.0, 15.0, k), lerpf(3.2, 6.0, k))
		cam.look_at(v3.call((s[0] as Vector2) + fwd * lerpf(2.0, -0.5, k), lerpf(3.4, 2.6, k)), Vector3.UP))
	film.bars(false, 0.3)
	await film.over(0.4)                                  # (gone before all stands still)
	_ask(at)
	await chosen
	cam.fov = fov
	main.rig.set_process(true)
	main.rig.set_process_unhandled_input(true)
	var f := Merchants.fleet_by_id(fleet_id)
	if not f.is_empty() and not main.rig.on_foot:         # (and look her way, over our own ship's shoulder)
		var to: Vector2 = (f.ships[0].pos as Vector2) - _here()
		main.rig.yaw = clampf(angle_difference(ship.heading, atan2(-to.x, -to.y)) + 0.2, -2.4, 2.4)
		main.rig.pitch = 0.34
	if fp: main.rig.set_first_person(true)
	main.rig._process(1.0)
	main.hud.visible = true
	main.prologue = null
	film.queue_free()
	film = null


## (nothing between him and her)
func _close_all() -> void:
	for p: CanvasLayer in [main.world_map, main.journal, main.inventory, main.wardrobe, main.fleet_panel, main.fittings_panel, main.officers, main.captains_panel, main.record]:
		if p.visible: p.close()


func _ask(_at: Vector2) -> void:
	_asking = true
	if film != null:
		film._hint.visible = false
		film.black(false)                                 # (Stage 2.45: skipped: it had gone black)
		film.hold_keys = false              # (Stage 2.44: the film kept every key and click to itself, the answer's too, and the game stood still for good)
	_close_all()
	var guns: bool = not Combat.player_batteries().is_empty()
	_text.text = "This pirate looks weakened and desperate. Her hull is half rotten, and the four men left aboard her can hardly work the sail and a gun at once. She can't outfight you and she is too slow to get away, but she is hungry enough to try you all the same.\n\nThe King's patrols are behind you and the lads are all looking at you. How will you take her, Captain?"
	_fight.text = "1   Run out the guns, and shoot her down.   " + ("(hold Shift and look over your side to lay the guns, left button to fire)" if guns else "(you have no guns aboard)")
	_fight.disabled = not guns
	_board.text = "2   Lay her alongside, and board her.   (come close, slow down, and press B)"
	visible = true
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func _input(event: InputEvent) -> void:
	if not _asking or not (event is InputEventKey): return
	get_viewport().set_input_as_handled()                 # (an answer first)
	if event.pressed and not event.echo:
		if event.physical_keycode in [KEY_1, KEY_KP_1] and not _fight.disabled: choose(true)
		elif event.physical_keycode in [KEY_2, KEY_KP_2]: choose(false)


## With his guns, or by boarding. It binds him to nothing: he may do the other after all.
func choose(guns: bool) -> void:
	if not _asking: return
	_asking = false
	visible = false
	get_tree().paused = false
	guns_first = guns
	var q := _quest("ambush")
	Quests.note("ambush")
	if not q.is_empty() and Quests.step(q).do == "clear":
		Quests.step(q).text = "Sink the corsair with your guns (hold Shift to aim, left button to fire), or board her after all (B, close alongside)" if guns else "Board the corsair: come close alongside, slow down, and press B (or sink her with your guns)"
		Quests.changed.emit()
	main.hud.message("“Run out the guns! Hold your fire till she's close!”" if guns else "“Grapples ready! Lay us alongside her, and over the rail on my word!”")
	chosen.emit(guns)


## Is she done for? If we have only lost each other, she will be back.
func _watch() -> void:
	var f := Merchants.fleet_by_id(fleet_id) if fleet_id >= 0 else {}
	var away: bool = ship.docked or ship.wrecked
	if fleet_id < 0:                                       # (a game loaded in the middle of it, or she had lost us)
		if not away and _again <= 0.0 and not main.boarding.active and main.cine_focus == null and _sea_room(): spring(false)
		return
	if main.boarding.active: return
	var how := ""
	if f.is_empty() or (f.ships as Array).all(func(s: Dictionary) -> bool: return s.state == "sinking"): how = "beaten"
	elif f.mode == "flee": _ran = true
	elif _ran and not (f.mode in ["hunt", "fight"]): how = "driven"
	if how == "":
		var far := Merchants.lead_pos(f).distance_to(_here())
		if away or far > LEFT:
			Merchants.fleets.erase(f)
			fleet_id = -1
			_again = AGAIN
			if away and not ship.wrecked: main.hud.message("The corsair is still out there. She will be waiting when you put to sea.")
			elif not away: main.hud.message("The corsair has dropped astern, but nobody aboard thinks you have seen the last of her.")
		elif not f.mode in ["hunt", "fight", "flee"]: Merchants._start(f, "player", "hunt")
		return
	fleet_id = -1
	main.hud.message("She's done for! The lads are cheering themselves hoarse." if how == "beaten" else "She has had enough: what is left of the corsair limps away, and won't be back.")
	Quests.note("clear", {"how": how})


## Far enough from any harbour for her to show herself.
func _sea_room() -> bool:
	if not Merchants.ready_done or Merchants.coast_dist(_here()) < 150.0: return false
	return float(Regions.nearest_port(_here())[1]) > 260.0
