extends Node

signal day_changed(day: int)
## Game-wide state that survives scene changes (sea <-> town), plus the loading overlay used between them.

var ship_type := ""            # the player's current ship type ("" = default)
var ship_hp := -1.0            # the player's hull durability, carried between scenes (-1 = undamaged)
var crew_taken: Dictionary = {}  # "port:day" -> {crew type: hands signed on there that day} (stock already taken)
var crew_mix: Dictionary = {}  # the player's crew by type (data/crew_types.json); empty = not set yet (a full complement)
var wreck: Dictionary = {}     # the player's foundered ship, left where she sank: {type, pos, heading, port}
var port_id := "lisbon"        # the port the player is in or last visited
const START_CREW := 6
var arrival := "start"         # "start" = new game (begins ashore in Lisbon), "in_town", "from_town" = back aboard after going ashore
var gold := 150000               # ducats (the one currency for now; Economy.START_GOLD for a new game)
var cargo: Dictionary = {}     # the player's hold: good id -> units (food and water may be part-eaten)
var arrears := 0.0             # wages owed and unpaid
var day := 0                   # days since the game began
var play_time := 0.0           # seconds played (saved with the game)
var pending_load: Dictionary = {}  # the scene state of a save being loaded (read by the scene on arrival "load")
var debug_trips := 0           # used by the --roundtrip test flag

## Time of day, in minutes after midnight. One real second = one game minute (a day lasts 24 real minutes).
var minutes := 8.0 * 60.0
var time_scale := 1.0


func _process(delta: float) -> void:
	minutes += delta * time_scale
	while minutes >= 1440.0:
		minutes -= 1440.0
		day += 1
		day_changed.emit(day)
	play_time += delta


## Game minutes since the game began.
func total_minutes() -> float:
	return day * 1440.0 + minutes


## A fresh game: the player's own state back to the start (the sea's traffic carries on as it is).
func new_game() -> void:
	ship_type = "barca"                       # Stage 1.28: an old barca bought with years of savings...
	ship_hp = -1.0
	crew_mix = {"novice": START_CREW}         # ...and a handful of lads he grew up with
	crew_taken = {}
	wreck = {}
	port_id = "lisbon"
	arrival = "start"
	minutes = 8.0 * 60.0
	day = 0
	play_time = 0.0
	pending_load = {}
	Economy.new_game()
	Fleet.new_game()


func clock_text() -> String:
	var m := int(minutes)
	return "%02d:%02d" % [m / 60, m % 60]


func period() -> String:
	var h := minutes / 60.0
	if h < 5.0: return "Night"
	if h < 7.0: return "Dawn"
	if h < 12.0: return "Morning"
	if h < 17.0: return "Afternoon"
	if h < 20.5: return "Evening"
	return "Night"

const TOWN_SCENES := {"lisbon": "res://scenes/town.tscn"}


func has_town(id: String) -> bool:
	return TOWN_SCENES.has(id)


## Swap scenes behind a short "loading" card so the change isn't a hard cut.
var _travelling := false


func travel(path: String, text: String) -> void:
	if _travelling:
		return          # a second press while the screen is already fading: one trip only
	_travelling = true
	var layer := CanvasLayer.new()
	layer.layer = 100
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.09, 0.14)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.9, 0.76))
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(lbl)
	bg.modulate.a = 0.0
	lbl.modulate.a = 0.0
	get_tree().root.add_child(layer)
	var t := create_tween().set_parallel()
	t.tween_property(bg, "modulate:a", 1.0, 0.3)
	t.tween_property(lbl, "modulate:a", 1.0, 0.3)
	await t.finished
	await get_tree().process_frame
	get_tree().change_scene_to_file(path)
	for i in 4:
		await get_tree().process_frame
	var t2 := create_tween().set_parallel()
	t2.tween_property(bg, "modulate:a", 0.0, 0.5)
	t2.tween_property(lbl, "modulate:a", 0.0, 0.5)
	await t2.finished
	layer.queue_free()
	_travelling = false
