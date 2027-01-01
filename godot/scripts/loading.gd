extends CanvasLayer
## Stage 1.71: the loading screen (autoload "Loading", first in the list): a title, a progress bar and a line saying what
## is being done. Shown as the game starts up (scenes/boot.tscn), and whenever the scene changes -- a new game, a save
## loaded, going ashore and coming back aboard (Game.travel).
##
## The work is a list of steps, [text, weight, callable]. A step's callable does a small piece of its work and returns how
## far it has got (0..1, called again until it reaches 1), or anything else when it is done in one go. A frame is drawn
## between pieces, so the bar moves and the window answers.
##
## At start-up the autoloads with much to read (World, Economy, Weather, Merchants) hand over their load_steps() to be run
## behind this screen. A scene launched directly (the tests, the editor's "run this scene", a debug command line) has
## no boot scene to do that: there `staged` is false and each of them loads in its own _ready(), as before.

signal finished

const BG := Color(0.05, 0.09, 0.14)
const TEXT := Color(0.96, 0.9, 0.76)
const GOLD := Color(0.8, 0.62, 0.28)
const STALL_MS := 20000           # a step that gets no further for this long is given up: what it was to have ready is
                                  # loaded when it is wanted, as it would have been without the screen
const WORK_MS := 40               # small pieces of work done between frames: the bar moves some 20 times a second (a
                                  # frame after every piece spent longer waiting for the screen than working)

var staged := false               # the game was started from its boot scene
var active := false               # the screen is up and work is going on behind it
var progress := 0.0               # what the bar is making for (0..1)
var keep := {}                    # path -> resource loaded up front and held (the sea and town scenes, the chart)

## Stage 1.75: the sounds of the world (everything but the music) are heard only when the world is seen: not behind this
## screen, where the scene already runs for a few frames to be ready, nor where the prologue says so.
var film_sound := 1.0             # set by the prologue: 0 from its first shot to its last (Stage 1.81)
var world_sound := 1.0            # how loud the world is now, 0..1 (the "World" bus)

var _shown := 0.0
var _root: Control
var _title: Label
var _what: Label
var _fill: ColorRect
var _bar: Control
var log_steps: Array = []         # [text, ms] of the last run (for the tests and TW_PROFILE)


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	staged = _from_boot(OS.get_cmdline_args())
	_build_ui()
	visible = false
	if staged:
		active = true
		get_tree().paused = true         # nothing runs on a world that isn't there yet
		_open("Cape & Crown")
		_root.modulate.a = 1.0
		world_sound = 0.0


## Whether these arguments start the game itself rather than a script or some other scene.
static func _from_boot(args: PackedStringArray) -> bool:
	var main_scene := String(ProjectSettings.get_setting("application/run/main_scene", ""))
	for a in args:
		if a in ["-s", "--script", "--import", "-e", "--editor"] or a.begins_with("--export"):
			return false
		var p := a
		if p.begins_with("uid://"):
			p = ResourceUID.get_id_path(ResourceUID.text_to_id(p)) if ResourceUID.has_id(ResourceUID.text_to_id(p)) else p
		if p.ends_with(".tscn") or p.ends_with(".scn"):
			return p.get_file() == main_scene.get_file()
	return true


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	_title = _label(40, TEXT, 0.40, 0.50)
	_what = _label(17, Color(TEXT, 0.75), 0.575, 0.62)
	_bar = Control.new()
	_bar.anchor_left = 0.3; _bar.anchor_right = 0.7
	_bar.anchor_top = 0.545; _bar.anchor_bottom = 0.545
	_bar.offset_bottom = 12
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bar)
	for spec in [[GOLD, -2.0], [Color(0.09, 0.15, 0.22), 0.0]]:
		var r := ColorRect.new()
		r.color = spec[0]
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(spec[1]))
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(r)
	_fill = ColorRect.new()
	_fill.color = GOLD
	_fill.anchor_bottom = 1.0
	_fill.anchor_right = 0.0
	_fill.offset_left = 2; _fill.offset_top = 2; _fill.offset_bottom = -2
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_fill)


func _label(size: int, col: Color, top: float, bottom: float) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.anchor_right = 1.0
	l.anchor_top = top
	l.anchor_bottom = bottom
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l


func _open(title: String) -> void:
	_title.text = title
	_what.text = ""
	progress = 0.0
	_shown = 0.0
	_fill.anchor_right = 0.0
	visible = true


func _hear(delta: float) -> void:
	var want := 0.0 if active else film_sound
	world_sound = move_toward(world_sound, want, minf(delta, 0.1) / (1.2 if want > world_sound else 0.25))
	var bus := AudioServer.get_bus_index("World")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(world_sound, 0.0001)))
		AudioServer.set_bus_mute(bus, world_sound <= 0.001)


func _process(delta: float) -> void:
	_hear(delta)
	if not visible:
		return
	# the bar runs up to where the work has got, never back
	_shown = maxf(_shown, lerpf(_shown, progress, 1.0 - exp(-minf(delta, 0.1) * 14.0)))
	if progress >= 1.0: _shown = 1.0
	_fill.anchor_right = _shown
	_fill.offset_right = -2.0 * _shown


## Do the steps, the bar going from `from` to `to`. (`needed`: there is no going on without them.)
func run(steps: Array, from := 0.0, to := 1.0, needed := false) -> void:
	var total := 0.0
	for s in steps: total += float(s[1])
	var done := 0.0
	for s in steps:
		_what.text = String(s[0])
		await get_tree().process_frame
		var t0 := Time.get_ticks_msec()
		var last := -1.0
		var since := t0
		var moved := t0
		while true:
			var r = (s[2] as Callable).call()
			if not (r is float) or r >= 1.0:
				break
			progress = maxf(progress, from + (to - from) * (done + float(s[1]) * clampf(r, 0.0, 1.0)) / total)
			# (no further than before: it is waiting for a background load)
			if r <= last or Time.get_ticks_msec() - since >= WORK_MS:
				await get_tree().process_frame
				since = Time.get_ticks_msec()
			if r > last: moved = Time.get_ticks_msec()
			elif Time.get_ticks_msec() - moved > STALL_MS and not needed:
				push_warning("loading: gave up on '%s' at %.2f" % [s[0], r])
				break
			last = maxf(last, r)
		done += float(s[1])
		progress = maxf(progress, from + (to - from) * done / total)
		log_steps.append([String(s[0]), Time.get_ticks_msec() - t0])
		if OS.has_environment("TW_PROFILE"): print("PROFILE loading: %-44s %5d ms" % [s[0], Time.get_ticks_msec() - t0])


## The same steps at once, with no screen (a scene launched directly).
static func run_now(steps: Array) -> void:
	for s in steps:
		while true:
			var r = (s[2] as Callable).call()
			if not (r is float) or r >= 1.0:
				break


## Load resources in the background and hold them in `keep`; returns the share that is in.
func fetch(paths: Array) -> float:
	if paths.is_empty():
		return 1.0
	var got := 0.0
	for p: String in paths:
		if keep.has(p):
			got += 1.0
			continue
		var part: Array = []
		match ResourceLoader.load_threaded_get_status(p, part):
			ResourceLoader.THREAD_LOAD_LOADED:
				keep[p] = ResourceLoader.load_threaded_get(p)
				got += 1.0
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				got += 0.95 * float(part[0]) if not part.is_empty() else 0.0
			_:
				if ResourceLoader.load_threaded_request(p) != OK:
					keep[p] = load(p)
	return got / maxf(1.0, paths.size())


const SEA := "res://scenes/main.tscn"
const TOWN := "res://scenes/town.tscn"
const CHART := "res://assets/textures/world_map.png"


## The start of the game: everything that every game needs, then the menu.
func boot() -> void:
	log_steps.clear()
	var steps: Array = []
	steps.append_array(World.load_steps())
	steps.append(["Filling the warehouses…", 1.0, Economy.load_data])
	steps.append(["Watching the skies…", 0.2, Weather.load_data])
	steps.append_array(Merchants.load_steps())
	var towns: Node3D = preload("res://scripts/towns.gd").new()
	steps.append(["Raising the houses…", 1.5, func(): Props.mesh("Pier")])
	steps.append(["Laying out the harbours…", 5.0, towns.lay_harbours])
	steps.append(["Unrolling the charts…", 6.0, fetch.bind([SEA, TOWN, CHART])])
	await run(steps, 0.0, 0.85, true)
	towns.free()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = true
	var menu := get_tree().current_scene                           # (Stage 2.83: what is seen behind it is made ready too)
	if menu and menu.has_method("load_steps"): await run(menu.load_steps(), 0.85, 0.99)
	get_tree().paused = false
	if menu and menu.has_method("warm_up"): await menu.warm_up()
	progress = 1.0
	for i in 3:
		await get_tree().process_frame
	active = false
	finished.emit()
	await _fade(0.0, 0.5)


## Change the scene behind the screen: its resources first, then the scene, then whatever it asks to have ready before
## it is seen (its load_steps()), then a few frames of it drawn unseen (its warm_up()).
func travel(path: String, title: String) -> void:
	log_steps.clear()
	active = true
	_open(title)
	_bar.visible = title != ""
	await _fade(1.0, 0.3)
	get_tree().paused = true
	await run([["Loading…", 1.0, fetch.bind([path])]], 0.0, 0.25, true)
	var packed: PackedScene = keep[path]
	if not (path in [SEA, TOWN]):
		keep.erase(path)
	get_tree().change_scene_to_packed(packed)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = true
	progress = maxf(progress, 0.35)
	var sc := get_tree().current_scene
	if sc and sc.has_method("load_steps"):
		await run(sc.load_steps(), 0.35, 0.95)
	get_tree().paused = false
	if sc and sc.has_method("warm_up"):
		_what.text = "Making ready…"
		await sc.warm_up()
	else:
		for i in 3:
			await get_tree().process_frame
	progress = 1.0
	await get_tree().process_frame
	active = false
	finished.emit()
	await _fade(0.0, 0.5)


func _fade(to: float, secs: float) -> void:
	if to > 0.0:
		_root.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_root, "modulate:a", to, secs)
	await t.finished
	if to <= 0.0:
		visible = false
