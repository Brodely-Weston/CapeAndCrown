extends CanvasLayer
## Sailing HUD: heading, speed, sails, wind and point of sail, compass, minimap, prompts, messages, help.

signal rescue_requested

var ship: Ship
var _wreck_panel: PanelContainer
const MINIMAP_SPAN := 7200.0     # metres across the minimap (Stage 1.44: twice the old 3.6 km, as the world doubled)
const MINIMAP_PX := 230.0        # its width on screen (the World Map's closest zoom matches this scale)
var _lbl_crew: Label
var _lbl_stores: Label
var _lbl_purse: Label
var _stores_t := 0
var _lbl_crew_state: Label
var _guns := {}              # "port"/"starboard" -> [Label, ProgressBar]
var _wreck_text: Label
var _lbl_heading: Label
var _lbl_speed: Label
var _lbl_wind: Label
var _lbl_pos: Label
var _lbl_ship: Label
var _lbl_hull: Label
var _hull_bar: ProgressBar
var _lbl_weather: Label
var _helm: Control
var _oars_box: VBoxContainer
var _lbl_oars: Label
var _stamina: ProgressBar
var _pips: Array = []
var _prompt: Label
var _log: VBoxContainer
var _help: PanelContainer
var _compass: Control
var _minimap: Control
var _map_tex: Texture2D

const NAVY := Color(0.09, 0.20, 0.32, 0.88)
const GOLD := Color(0.79, 0.65, 0.35)
const INK := Color(0.96, 0.93, 0.85)


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# bottom panel
	var bottom := _panel()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.position.y -= 16
	root.add_child(bottom)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	bottom.add_child(row)
	_lbl_heading = _stat(row, "HEADING")
	_lbl_speed = _stat(row, "SPEED")
	var hull_box := _stat_box(row, "HULL")
	_lbl_hull = Label.new()
	_lbl_hull.add_theme_font_size_override("font_size", 15)
	_lbl_hull.add_theme_color_override("font_color", INK)
	hull_box.add_child(_lbl_hull)
	_hull_bar = ProgressBar.new()
	_hull_bar.custom_minimum_size = Vector2(80, 8)
	_hull_bar.show_percentage = false
	hull_box.add_child(_hull_bar)
	var me := _stat_box(row, "CAPTAIN")                          # Stage 1.89: his health and stamina
	me.add_child(ConditionBars.new(true))
	var crew_box := _stat_box(row, "CREW")
	_lbl_crew = Label.new()
	_lbl_crew.add_theme_font_size_override("font_size", 15)
	_lbl_crew.add_theme_color_override("font_color", INK)
	crew_box.add_child(_lbl_crew)
	_lbl_crew_state = Label.new()
	_lbl_crew_state.add_theme_font_size_override("font_size", 11)
	crew_box.add_child(_lbl_crew_state)
	var stores_box := _stat_box(row, "STORES")
	_lbl_stores = Label.new()
	_lbl_stores.add_theme_font_size_override("font_size", 13)
	_lbl_stores.add_theme_color_override("font_color", INK)
	stores_box.add_child(_lbl_stores)
	_lbl_purse = Label.new()
	_lbl_purse.add_theme_font_size_override("font_size", 11)
	_lbl_purse.add_theme_color_override("font_color", INK)
	stores_box.add_child(_lbl_purse)
	var helm_box := _stat_box(row, "HELM  A / D")
	_helm = Control.new()
	_helm.custom_minimum_size = Vector2(120, 44)
	_helm.draw.connect(_draw_helm)
	helm_box.add_child(_helm)
	var sails_box := _stat_box(row, "SAILS  W / S")
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 5)
	sails_box.add_child(pips)
	for i in 3:
		var p := ColorRect.new()
		p.custom_minimum_size = Vector2(14, 22)
		pips.add_child(p)
		_pips.append(p)
	var guns_box := _stat_box(row, "GUNS  Shift")
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 6)
	guns_box.add_child(gh)
	for side in ["port", "bow", "starboard"]:       # (the bow's between them: only for a ship that has both)
		var gv := VBoxContainer.new()
		gh.add_child(gv)
		var gl := Label.new()
		gl.add_theme_font_size_override("font_size", 12)
		gl.add_theme_color_override("font_color", INK)
		gv.add_child(gl)
		var gb := ProgressBar.new()
		gb.custom_minimum_size = Vector2(52, 8)
		gb.show_percentage = false
		gb.max_value = 1.0
		gv.add_child(gb)
		_guns[side] = [gl, gb]
		if side == "bow": gv.visible = false
	_oars_box = _stat_box(row, "OARS  R")
	_lbl_oars = Label.new()
	_lbl_oars.add_theme_font_size_override("font_size", 15)
	_lbl_oars.add_theme_color_override("font_color", INK)
	_oars_box.add_child(_lbl_oars)
	_stamina = ProgressBar.new()
	_stamina.custom_minimum_size = Vector2(80, 8)
	_stamina.show_percentage = false
	_stamina.max_value = 1.0
	_oars_box.add_child(_stamina)
	var wind_box := _stat_box(row, "WIND")
	_lbl_wind = Label.new()
	_lbl_wind.add_theme_font_size_override("font_size", 15)
	_lbl_wind.add_theme_color_override("font_color", INK)
	wind_box.add_child(_lbl_wind)

	# compass + minimap (top right)
	var tr := VBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr.position = Vector2(-16, 16)
	tr.add_theme_constant_override("separation", 10)
	root.add_child(tr)
	_minimap = Control.new()
	_minimap.custom_minimum_size = Vector2(MINIMAP_PX, MINIMAP_PX)
	_minimap.draw.connect(_draw_minimap)
	tr.add_child(_minimap)
	_compass = Control.new()
	_compass.custom_minimum_size = Vector2(230, 120)
	_compass.draw.connect(_draw_compass)
	tr.add_child(_compass)
	var qt := preload("res://scripts/quest_tracker.gd").new()
	qt.custom_minimum_size = Vector2(MINIMAP_PX, 0)
	tr.add_child(qt)
	_build_map_texture()

	# title + position (top left)
	var tl := _panel()
	tl.position = Vector2(16, 16)
	root.add_child(tl)
	var tlv := VBoxContainer.new()
	tl.add_child(tlv)
	var title := Label.new()
	title.text = "Cape & Crown  ·  Stage 1"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", INK)
	tlv.add_child(title)
	_lbl_ship = Label.new()
	_lbl_ship.add_theme_font_size_override("font_size", 14)
	_lbl_ship.add_theme_color_override("font_color", INK)
	tlv.add_child(_lbl_ship)
	_lbl_pos = Label.new()
	_lbl_pos.add_theme_font_size_override("font_size", 13)
	_lbl_pos.add_theme_color_override("font_color", GOLD)
	tlv.add_child(_lbl_pos)
	_lbl_weather = Label.new()
	_lbl_weather.add_theme_font_size_override("font_size", 13)
	_lbl_weather.add_theme_color_override("font_color", INK)
	tlv.add_child(_lbl_weather)
	var hint := Label.new()
	hint.text = "H — controls"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(INK, 0.7))
	tlv.add_child(hint)

	# prompt + messages
	_prompt = Label.new()
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.position.y -= 130
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_prompt.add_theme_constant_override("outline_size", 6)
	root.add_child(_prompt)
	_log = VBoxContainer.new()
	_log.position = Vector2(16, 130)
	_log.custom_minimum_size = Vector2(420, 0)
	root.add_child(_log)

	# foundered: the ship lies low in the water; one button to be taken off and landed at the nearest port
	_wreck_panel = _panel()
	_wreck_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wreck_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_wreck_panel.position.y += 110
	_wreck_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 10)
	_wreck_panel.add_child(wv)
	var wt := Label.new()
	wt.text = "YOUR SHIP HAS SUNK"
	wt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wt.add_theme_font_size_override("font_size", 22)
	wt.add_theme_color_override("font_color", Color(1.0, 0.62, 0.5))
	wv.add_child(wt)
	_wreck_text = Label.new()
	_wreck_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wreck_text.add_theme_font_size_override("font_size", 15)
	_wreck_text.add_theme_color_override("font_color", INK)
	wv.add_child(_wreck_text)
	var rb := Button.new()
	rb.text = "  Call for Rescue  (F)  "
	rb.add_theme_font_size_override("font_size", 18)
	rb.pressed.connect(func(): rescue_requested.emit())
	rb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	wv.add_child(rb)
	_wreck_panel.visible = false
	root.add_child(_wreck_panel)

	# help overlay
	_help = _panel()
	_help.set_anchors_preset(Control.PRESET_CENTER)
	_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help.grow_vertical = Control.GROW_DIRECTION_BOTH
	var hl := Label.new()
	hl.text = "CAPTAIN'S HANDBOOK\n\nA / D  or  ← / →     Put the helm over (tiller, whipstaff or wheel); it eases back when released\nW / S  or  ↑ / ↓     Raise / lower sail (the crew sets it gradually)\nR                    Oars out / in (galleys only)\nShift (hold)         Lay the guns on the side you look over (a galley's bow guns): how far each set can be trained, range, and the odds of a hit\n   + left button     Fire          + wheel or 1-6     Change the shot\nF                    Enter port (inside the gold ring)\nB                    Board an enemy ship alongside (both slow, bow or side to bow or side)\nG                    Your fleet: move crew and cargo between ships\nK                    Your officers: who has each berth (signed on in port), and the port to make for\nU                    Your record: what you have learnt (points to spend), your fame, and what the nations think of you\nE                    Leave the helm to an officer and walk about the ship (WASD, Shift hurries); again: back to the helm\n   + F at the shrouds   Climb to the crow's nest, if she has one, and down again\nI                     Ship components: what is fitted in her slots\nO                    The captain's clothes (he changes in port or at an outfitter's)\nJ                    Your journal: errands in hand\nP                    Your belongings: food, physic, charts and letters\nT / click a ship     What is known of her: who she is, where bound, how strong\nM                    World map (drag to move, wheel to zoom)\nMouse drag           Orbit camera\nMouse wheel          Zoom\nC                    Reset camera\nV                    Captain's eyes (first person; drag to look around, wheel out to leave)\nH                    Close this panel\n\nOn the small chart the marks are ships, the bigger the greater: a broad hull (carracks, cogs), an arrowhead\n(lateen sail), a long one with oars (galleys), a box (junks), a drop (boats). Red rim: corsairs. Blue rim: patrols.\n\nYour speed depends on the angle to the wind.\nLateen sails are fastest on a beam reach;\nnever point straight into the wind (in irons)."
	hl.add_theme_font_size_override("font_size", 16)
	hl.add_theme_color_override("font_color", INK)
	_help.add_child(hl)
	_help.visible = false
	root.add_child(_help)


func toggle_help() -> void:
	_help.visible = not _help.visible


## Days of provisions as the stores readout shows them.
func _days(d: float) -> String:
	if d == INF: return "∞"
	return "%.1fd" % d if d < 10.0 else "%dd" % int(d)


func set_weather(text: String) -> void:
	_lbl_weather.text = text


## Show or hide the foundered panel; `port_name` is where a rescue would land the crew.
func show_wreck(on: bool, port_name := "") -> void:
	_wreck_panel.visible = on
	if on:
		_wreck_text.text = "She lies awash and will not answer the helm.\nSignal for rescue and the crew will be taken off\nand landed at %s, with only a rowboat left to you." % port_name


## Fade to a card and back, running `mid` while the screen is dark.
func fade_through(text: String, mid: Callable) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.09, 0.14)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.9, 0.76))
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bg.add_child(lbl)
	bg.modulate.a = 0.0
	add_child(bg)
	var t := create_tween()
	t.tween_property(bg, "modulate:a", 1.0, 0.6)
	t.tween_callback(mid)
	t.tween_interval(1.6)
	t.tween_property(bg, "modulate:a", 0.0, 0.8)
	t.tween_callback(bg.queue_free)


## Stage 2.38: who has the helm while the captain is away from it, and where she is bound.
var _at_helm: Label
func set_helm(text: String) -> void:
	if _at_helm == null:
		if text == "": return
		_at_helm = Label.new()
		_at_helm.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		_at_helm.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_at_helm.position.y = 14.0
		_at_helm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_at_helm.add_theme_font_size_override("font_size", 17)
		_at_helm.add_theme_color_override("font_color", INK)
		_at_helm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		_at_helm.add_theme_constant_override("outline_size", 6)
		_prompt.get_parent().add_child(_at_helm)
	if _at_helm.text != text: _at_helm.text = text


func set_prompt(text: String) -> void:
	_prompt.text = text


var _last_msg := ""
var _last_msg_t := -10.0


func message(text: String) -> void:
	# the same message again within a second (a key held or hammered) is not repeated
	var now := Time.get_ticks_msec() / 1000.0
	if text == _last_msg and now - _last_msg_t < 1.0:
		return
	_last_msg = text
	_last_msg_t = now
	var p := _panel()
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", INK)
	p.add_child(l)
	_log.add_child(p)
	# keep the last five (remove at once: queue_free alone leaves the count unchanged until the frame ends,
	# which made this loop spin forever once a sixth message arrived — the freeze on repeated "still loading")
	while _log.get_child_count() > 5:
		var old := _log.get_child(0)
		_log.remove_child(old)
		old.queue_free()
	var tw := p.create_tween()          # bound to the message, so it dies with it if it is pushed out early
	tw.tween_interval(6.0)
	tw.tween_property(p, "modulate:a", 0.0, 1.5)
	tw.tween_callback(p.queue_free)


var _figures_t := 0.0

func _process(delta: float) -> void:
	if ship == null or not visible:
		return
	# Stage 2.27: the needles move with the picture; the figures and the chart a dozen times a second (on the chart she takes a second to cross one point)
	_compass.queue_redraw()
	_helm.queue_redraw()
	_figures_t -= delta
	if _figures_t > 0.0: return
	_figures_t = 0.08
	_minimap.queue_redraw()
	var b := World.bearing_deg(ship.heading)
	_lbl_heading.text = "%03d° %s" % [int(round(b)) % 360, World.compass_name(b)]
	_lbl_speed.text = "%.1f kn" % (maxf(0.0, ship.speed) * 0.5)
	for i in 3:
		var fill := clampf(ship.sail_set * 3.0 - i, 0.0, 1.0)
		_pips[i].color = Color(1, 1, 1, 0.15).lerp(INK, fill) if ship.sail > i else Color(1, 1, 1, 0.15).lerp(Color(INK, 0.6), fill)
	_lbl_ship.text = "%s  ·  %s" % [ship.stats.name, World.ship_class_name(ship.type_id)]
	_lbl_hull.text = "%d / %d" % [int(ceil(ship.hp)), int(ship.max_hp)]
	_lbl_crew.text = "%d / %d" % [ship.crew_count, int(ship.stats.crew_max)]
	var frac := float(ship.crew_count) / maxf(1.0, float(ship.stats.crew_max))
	var state := "Well manned +%d%%" % roundi((ship.crew_speed - 1.0) * 100.0)
	var col := Color(0.55, 0.9, 0.55)
	if ship.undermanned:
		state = "Too few to sail"
		col = Color(1.0, 0.45, 0.4)
	elif frac < Ship.CREW_FULL:
		state = "Short-handed −%d%%" % roundi((1.0 - ship.crew_speed) * 100.0)
		col = Color(1.0, 0.75, 0.35)
	elif frac <= Ship.CREW_WELL:
		state = "Manned"
		col = INK
	_stores_t -= 5
	if _stores_t <= 0:
		_stores_t = 15
		var df := Economy.days_left("food", ship.crew_mix)
		var dw := Economy.days_left("water", ship.crew_mix)
		var low := minf(df, dw)
		_lbl_stores.text = "Food %s · Water %s" % [_days(df), _days(dw)]
		_lbl_stores.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if low < 3.0 else (Color(1.0, 0.75, 0.35) if low < 7.0 else INK))
		_lbl_purse.text = "%d ducats · hold %d/%d%s" % [Game.gold, int(ceil(Economy.hold_used() - 0.001)), Economy.hold_capacity(), ("\nwages %s %d" % ["overdue" if Game.unpaid > 0.0 else "due", int(ceil(Game.arrears))]) if Game.arrears > 0.0 else ""]
	_lbl_crew_state.text = state
	if _lbl_crew_state.get_theme_color("font_color") != col: _lbl_crew_state.add_theme_color_override("font_color", col)
	var bat := Combat.player_batteries()
	for side in _guns:
		var battery: String = "bow" if bat.has("bow") and not bat.has("port") else side
		if side == "bow":
			(_guns[side][1] as Control).get_parent().visible = bat.has("bow") and bat.has("port")
		var n := 0
		for p: Dictionary in bat.get(battery, []): n += int(p.n)
		var gl: Label = _guns[side][0]
		var gb: ProgressBar = _guns[side][1]
		if n == 0:
			gl.text = "none" if side == "port" else ""
			gb.value = 0.0
			continue
		var r := Combat.player_ready(battery)
		var nm := "Bow" if battery == "bow" else ("Port" if side == "port" else "Stbd")
		gl.text = "%s %d%s" % [nm, n, " ✓" if r >= 1.0 else ""]
		gb.value = r
	_hull_bar.max_value = ship.max_hp
	_hull_bar.value = ship.hp
	_oars_box.visible = ship.oar_speed > 0.0
	_lbl_oars.text = ("Rowing" if ship.rowing else "Shipped") + ("  · tired" if ship.stamina < 0.25 else "")
	_stamina.value = ship.stamina
	var w := World.wind_at(ship.position.x, ship.position.z)
	var from_deg := World.bearing_deg(w.x + PI)
	var strength := "Strong" if w.y > 1.05 else ("Fresh" if w.y > 0.9 else "Light")
	# the sea (wave size where she is) and the current setting her along (Stage 1.33)
	var am := World.wave_amplitudes(ship.position.x, ship.position.z)
	var wave := am.x + am.y
	var sea := "Calm sea" if wave < 0.45 else ("Slight sea" if wave < 0.9 else ("Moderate sea" if wave < 1.6 else ("Rough sea" if wave < 2.4 else "Heavy sea")))
	var cur := ship.drift
	var set_txt := ""
	if cur.length() * 0.5 >= 0.1:
		set_txt = " · current %.1f kn %s" % [cur.length() * 0.5, World.compass_name(World.bearing_deg(atan2(-cur.x, -cur.y)))]
	_lbl_wind.text = "from %s · %s\n%s · %d%%\n%s%s" % [World.compass_name(from_deg), strength, Ship.point_of_sail_name(ship.wind_rel), int(ship.efficiency * 100), sea, set_txt]
	var lon := ship.position.x / World.DEG - 20.0
	var lat := 36.0 - ship.position.z / World.DEG
	_lbl_pos.text = "%.2f°%s  %.2f°%s" % [absf(lat), "N" if lat >= 0 else "S", absf(lon), "W" if lon < 0 else "E"]


# ---------------------------------------------------------------- drawing
## The chart: drawn by tools/terrain/build_terrain.py (one pixel per World.map_cell metres), loaded once and kept.
static var _chart: Texture2D
func _build_map_texture() -> void:
	if _chart == null:
		_chart = load("res://assets/textures/world_map.png")
	_map_tex = _chart


## Each nation's mark on the chart. (Stage 2.27: once and for all; it was written out anew for every fleet in sight, every frame.)
static var FLEET_COLOURS := {"Portugal": Color(1, 1, 1), "Castile": Color(1.0, 0.75, 0.3), "Aragon": Color(1.0, 0.9, 0.3),
	"England": Color(0.95, 0.6, 0.6), "Scotland": Color(0.6, 0.75, 1.0), "Netherlands": Color(1.0, 0.65, 0.35),
	"France": Color(0.55, 0.65, 1.0), "Hanse": Color(0.9, 0.9, 0.75), "Denmark": Color(1.0, 0.55, 0.55),
	"Venice": Color(1.0, 0.82, 0.35), "Genoa": Color(0.95, 0.95, 0.95), "Florence": Color(1.0, 0.7, 0.7), "Papal States": Color(1.0, 0.95, 0.6),
	"Ragusa": Color(0.85, 0.85, 1.0), "Ottoman": Color(0.5, 0.85, 0.55), "Hospitallers": Color(1.0, 0.6, 0.5), "Mamluk": Color(0.95, 0.85, 0.4),
	"Hafsid": Color(0.75, 0.9, 0.75), "Kilwa": Color(0.95, 0.5, 0.75), "Mombasa": Color(0.85, 0.4, 0.4), "Malindi": Color(0.5, 0.9, 0.9),
	"Swahili": Color(0.9, 0.75, 0.95), "Mogadishu": Color(0.55, 0.75, 1.0), "Adal": Color(0.45, 0.8, 0.45), "Tahirid": Color(0.9, 0.55, 0.3),
	"Ethiopia": Color(1.0, 0.95, 0.4),
	"Hormuz": Color(1.0, 0.55, 0.55), "Kathiri": Color(0.7, 0.95, 0.7), "Mahra": Color(0.8, 0.8, 0.65), "Samma": Color(0.55, 0.9, 0.6),
	"Gujarat": Color(1.0, 0.8, 0.35), "Ahmadnagar": Color(0.45, 0.75, 0.5), "Bijapur": Color(0.85, 0.95, 0.4), "Vijayanagara": Color(1.0, 0.65, 0.25),
	"Kolathiri": Color(1.0, 0.6, 0.45), "Calicut": Color(1.0, 0.45, 0.6), "Cochin": Color(0.55, 0.7, 1.0), "Venad": Color(1.0, 0.85, 0.5),
	"Kotte": Color(0.95, 0.7, 0.4), "Jaffna": Color(0.8, 0.65, 0.9), "Maldives": Color(1.0, 0.75, 0.75), "Bengal": Color(0.4, 0.85, 0.85),
	"Malacca": Color(1.0, 0.55, 0.3),
	"Mushasha": Color(0.5, 0.85, 0.55), "Jabrid": Color(0.9, 0.6, 0.45), "Gajapati": Color(1.0, 0.7, 0.3), "Arakan": Color(0.9, 0.85, 0.55),
	"Pegu": Color(1.0, 0.8, 0.35), "Ayutthaya": Color(1.0, 0.45, 0.45), "Aceh": Color(0.45, 0.8, 0.55), "Pedir": Color(1.0, 0.55, 0.4),
	"Pasai": Color(0.75, 1.0, 0.75), "Aru": Color(0.75, 0.75, 0.85), "Barus": Color(0.6, 0.85, 0.5),
	"Patani": Color(0.5, 0.9, 0.7), "Cambodia": Color(0.7, 0.6, 1.0), "Champa": Color(1.0, 0.65, 0.35), "DaiViet": Color(0.95, 0.9, 0.4),
	"Demak": Color(0.45, 0.85, 0.5), "Tuban": Color(0.55, 0.65, 1.0), "Gresik": Color(0.75, 0.95, 0.8), "Majapahit": Color(0.9, 0.4, 0.35),
	"Sunda": Color(0.85, 0.8, 0.3), "Palembang": Color(0.95, 0.5, 0.45), "Bali": Color(0.9, 0.9, 0.9), "Brunei": Color(1.0, 0.85, 0.3),
	"Sulu": Color(0.5, 0.6, 1.0), "Cebu": Color(1.0, 0.5, 0.4), "Butuan": Color(0.85, 0.65, 0.4), "Ternate": Color(1.0, 0.8, 0.45),
	"Tidore": Color(0.55, 0.9, 0.55), "Banda": Color(0.8, 0.55, 0.35), "Hitu": Color(0.6, 0.75, 1.0),
	"Ming": Color(1.0, 0.85, 0.25), "Joseon": Color(0.5, 0.65, 1.0), "Ashikaga": Color(0.95, 0.95, 0.95), "Hosokawa": Color(0.8, 0.8, 0.85),
	"Ouchi": Color(0.95, 0.6, 0.6), "Shimazu": Color(0.75, 0.9, 0.75), "So": Color(0.7, 0.85, 1.0), "Matsura": Color(0.6, 0.9, 0.9),
	"Hojo": Color(0.9, 0.75, 0.55), "Ryukyu": Color(1.0, 0.7, 0.3),
	"Muscovy": Color(0.95, 0.4, 0.3), "Poland": Color(1.0, 0.75, 0.75), "Lithuania": Color(0.85, 0.7, 0.3), "Teutonic Order": Color(0.8, 0.8, 0.8),
	"Livonia": Color(0.6, 0.6, 0.65), "Pomerania": Color(0.95, 0.6, 0.5), "Hungary": Color(0.6, 0.85, 0.55), "Crimea": Color(0.5, 0.75, 1.0),
	"Sweden": Color(0.55, 0.7, 1.0), "Norway": Color(1.0, 0.75, 0.45),
	"Tonga": Color(0.85, 0.6, 0.4), "Fiji": Color(0.95, 0.45, 0.4), "Samoa": Color(0.8, 0.65, 0.45), "Society Islands": Color(1.0, 0.85, 0.3),
	"Hawaii": Color(1.0, 0.5, 0.3), "Maui": Color(1.0, 0.8, 0.3), "Oahu": Color(0.95, 0.7, 0.35), "Maori": Color(0.8, 0.35, 0.3),
	"Pohnpei": Color(0.75, 0.75, 0.7), "Kosrae": Color(0.5, 0.8, 0.6), "Chamorro": Color(0.45, 0.75, 0.95), "Motu": Color(0.95, 0.55, 0.5),
	"Kiriwina": Color(0.95, 0.45, 0.35), "Dobu": Color(0.7, 0.3, 0.3), "New Georgia": Color(0.6, 0.6, 0.6), "Malaita": Color(0.95, 0.7, 0.4),
	"Efate": Color(0.5, 0.8, 0.5), "Kanak": Color(0.85, 0.65, 0.3), "Ainu": Color(0.55, 0.6, 0.95), "Kakizaki": Color(0.9, 0.9, 0.9),
	"Rarotonga": Color(0.9, 0.7, 0.4), "Marquesas": Color(0.6, 0.6, 0.6), "Tuamotu": Color(0.5, 0.85, 0.9), "Mangareva": Color(0.85, 0.85, 0.6),
	"Rapa Nui": Color(0.75, 0.55, 0.4), "Haida": Color(0.9, 0.35, 0.3), "Makah": Color(0.55, 0.7, 0.8), "Chumash": Color(0.85, 0.75, 0.5),
	"Zapotec": Color(0.95, 0.4, 0.55), "Aztec": Color(0.35, 0.8, 0.6), "Cueva": Color(1.0, 0.85, 0.3), "Manteno": Color(0.95, 0.5, 0.35),
	"Inca": Color(1.0, 0.75, 0.2),
	"Xaragua": Color(0.95, 0.6, 0.4), "Higuey": Color(0.85, 0.5, 0.3), "Boriken": Color(0.95, 0.8, 0.45), "Cuba": Color(0.6, 0.85, 0.5),
	"Jamaica": Color(0.5, 0.8, 0.75), "Lucayans": Color(0.6, 0.8, 1.0), "Kalinago": Color(0.9, 0.3, 0.3),
	"Ecab": Color(0.4, 0.8, 0.85), "Cozumel": Color(0.75, 0.9, 0.95), "Chetumal": Color(0.85, 0.65, 0.35), "Champoton": Color(0.95, 0.7, 0.3),
	"Campeche": Color(0.95, 0.45, 0.4), "Chontal": Color(0.45, 0.85, 0.5), "Coatzacualco": Color(1.0, 0.85, 0.35), "Totonac": Color(1.0, 0.55, 0.5),
	"Huastec": Color(0.8, 0.8, 0.8), "Calusa": Color(0.5, 0.7, 0.95), "Tocobaga": Color(0.9, 0.85, 0.7), "Pech": Color(0.9, 0.4, 0.55),
	"Veragua": Color(1.0, 0.8, 0.2),
	"Potiguara": Color(0.95, 0.4, 0.3), "Caete": Color(0.95, 0.85, 0.4), "Tupinamba": Color(1.0, 0.35, 0.35), "Tupiniquim": Color(0.85, 0.85, 0.85),
	"Carijo": Color(0.5, 0.85, 0.45), "Arua": Color(0.9, 0.6, 0.5), "Guaiqueri": Color(0.6, 0.8, 1.0), "Cumanagoto": Color(1.0, 0.6, 0.25),
	"Iere": Color(0.45, 0.9, 0.6), "Caquetio": Color(1.0, 0.8, 0.3), "Anu": Color(0.6, 0.85, 0.95), "Tairona": Color(0.95, 0.75, 0.2),
	"Kalamari": Color(0.9, 0.7, 0.45),
	"Beothuk": Color(0.9, 0.45, 0.35), "Mikmaq": Color(1.0, 0.5, 0.45), "Innu": Color(0.95, 0.7, 0.6), "Stadacona": Color(0.75, 0.55, 0.85),
	"Hochelaga": Color(0.55, 0.8, 0.5), "Wabanaki": Color(1.0, 0.8, 0.35), "Wampanoag": Color(0.8, 0.6, 0.9), "Lenape": Color(0.5, 0.85, 0.6),
	"Chesapeake": Color(0.85, 0.6, 0.4), "Roanoke": Color(0.85, 0.75, 0.6), "Guale": Color(0.85, 0.85, 0.85), "Timucua": Color(1.0, 0.45, 0.4),
	"Tequesta": Color(0.6, 0.75, 1.0),
	"Charrua": Color(0.85, 0.75, 0.5), "Guarani": Color(0.9, 0.6, 0.3), "Querandi": Color(0.6, 0.85, 0.5), "Tehuelche": Color(0.95, 0.5, 0.4),
	"Selknam": Color(1.0, 0.45, 0.45), "Yaghan": Color(0.75, 0.75, 0.8), "Kawesqar": Color(0.5, 0.85, 0.8), "Chono": Color(0.6, 0.75, 0.85),
	"Huilliche": Color(0.65, 0.75, 1.0), "Mapuche": Color(0.5, 0.65, 1.0), "Chango": Color(0.9, 0.8, 0.55)}


func _draw_minimap() -> void:
	var s := _minimap.size
	var span := MINIMAP_SPAN / World.map_cell
	var cx := (ship.position.x - World.x0) / World.map_cell
	var cz := (ship.position.z - World.z0) / World.map_cell
	_minimap.draw_rect(Rect2(Vector2.ZERO, s), Color(0.16, 0.42, 0.66))
	_minimap.draw_texture_rect_region(_map_tex, Rect2(Vector2.ZERO, s), Rect2(cx - span / 2, cz - span / 2, span, span))
	var to_px := func(x: float, z: float) -> Vector2:
		return s / 2 + Vector2(x - ship.position.x, z - ship.position.z) * (s.x / MINIMAP_SPAN)
	for p in World.ports:
		if not Game.knows(p.id): continue          # (Stage 1.88: not on his chart until he has been there, or has it from a map)
		var q: Vector2 = to_px.call(p.dock[0], p.dock[1])
		if Rect2(Vector2.ZERO, s).has_point(q):
			if Game.visited.has(p.id): _minimap.draw_circle(q, 5, Color(1, 0.88, 0.45))
			else: _minimap.draw_arc(q, 4, 0.0, TAU, 16, Color(1, 0.88, 0.45), 1.6)
			_minimap.draw_string(ThemeDB.fallback_font, q + Vector2(8, 5), p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	# merchant fleets: a small sail mark per fleet, tinted by nation
	for fl in Merchants.fleets:
		var flp: Vector2 = Merchants.lead_pos(fl)
		var fq: Vector2 = to_px.call(flp.x, flp.y)
		if Rect2(Vector2.ZERO, s).has_point(fq):
			var col: Color = FLEET_COLOURS.get(fl.nation, Color(1.0, 0.45, 0.4))
			var flh := Merchants.lead_heading(fl)
			# (Stage 1.90: each kind of ship has a mark of her own, as big as she is: scripts/ship_icon.gd)
			var lead: String = fl.ships[0].type
			for q: Dictionary in fl.ships:
				if q.state != "sinking" and float(World.ships[q.type].tons) > float(World.ships[lead].tons): lead = q.type
			if fl.get("role", "") == "pirate":
				# corsairs: a black mark ringed in red, larger, and pulsing while they chase or fight
				ShipIcon.draw(_minimap, fq, flh, lead, Color(0.08, 0.07, 0.07), Color(1.0, 0.25, 0.2), 1.6, 1.12 + (0.2 * sin(Time.get_ticks_msec() / 150.0) if fl.mode != "prowl" else 0.0))
				if fl.get("bounty", false):
					_minimap.draw_arc(fq, 9.0, 0.0, TAU, 20, Color(1.0, 0.8, 0.25), 1.5)
			elif fl.get("role", "") == "patrol":
				# coastal patrols: in their nation's colour, rimmed in blue
				ShipIcon.draw(_minimap, fq, flh, lead, col, Color(0.2, 0.45, 1.0), 1.7)
			else:
				ShipIcon.draw(_minimap, fq, flh, lead, col, Color(0.08, 0.1, 0.14, 0.9))
	# where she is bound (Stage 2.38)
	var bound := World.port_by_id(Game.destination) if Game.destination != "" else {}
	if not bound.is_empty():
		var bq: Vector2 = to_px.call(ship.position.x + World.wrap_dx(float(bound.dock[0]) - ship.position.x), bound.dock[1])
		var edge := bq.clamp(Vector2(9, 9), s - Vector2(9, 9))                  # (off the map: which way it lies, at its edge)
		_minimap.draw_arc(edge, 8.0 if edge == bq else 4.0, 0.0, TAU, 20, Color(0.35, 1.0, 0.75), 2.5)
	# goods in the water, and the lairs we know (Stage 2.39)
	for it: Dictionary in Loot.items:
		var gq: Vector2 = to_px.call(it.pos.x, it.pos.y)
		if Rect2(Vector2.ZERO, s).has_point(gq): _minimap.draw_colored_polygon(PackedVector2Array([gq + Vector2(0, -5), gq + Vector2(4, 0), gq + Vector2(0, 5), gq + Vector2(-4, 0)]), Color(1.0, 0.86, 0.45))
	for id: String in Lairs.known:
		var lq: Vector2 = to_px.call(Lairs.L[id].at.x, Lairs.L[id].at.y)
		if not Rect2(Vector2.ZERO, s).has_point(lq): continue
		_minimap.draw_circle(lq, 6.0, Color(0.1, 0.05, 0.05))
		_minimap.draw_line(lq + Vector2(-3, -3), lq + Vector2(3, 3), Color(0.95, 0.35, 0.28), 2.0)
		_minimap.draw_line(lq + Vector2(-3, 3), lq + Vector2(3, -3), Color(0.95, 0.35, 0.28), 2.0)
	# where our errands lead
	for e: Dictionary in Quests.places():
		if not e.tracked: continue                    # (Stage 2.44: the one he follows)
		var eq: Vector2 = to_px.call(ship.position.x + World.wrap_dx(e.pos.x - ship.position.x), e.pos.y)
		if Rect2(Vector2.ZERO, s).has_point(eq):
			_minimap.draw_arc(eq, maxf(8.0, float(e.radius) * s.x / MINIMAP_SPAN), 0.0, TAU, 24, Color(1.0, 0.85, 0.3), 2.0)
	for w: Dictionary in Game.wrecks:                 # Stage 2.63: those he knows of
		if not w.known or w.own or not w.state in ["down", "port"]: continue
		var kq: Vector2 = to_px.call(ship.position.x + World.wrap_dx(w.pos.x - ship.position.x), w.pos.y)
		if not Rect2(Vector2.ZERO, s).has_point(kq): continue
		var kc := Color(0.86, 0.72, 0.45)
		_minimap.draw_line(kq + Vector2(-4, -4), kq + Vector2(4, 4), kc, 2.0)
		_minimap.draw_line(kq + Vector2(-4, 4), kq + Vector2(4, -4), kc, 2.0)
	# where our old ship foundered
	if not Game.wreck.is_empty():
		var wp: Vector2 = Game.wreck.pos
		var wq: Vector2 = to_px.call(wp.x, wp.y)
		if Rect2(Vector2.ZERO, s).has_point(wq):
			var wc := Color(1.0, 0.4, 0.3)
			_minimap.draw_line(wq + Vector2(-4, -4), wq + Vector2(4, 4), wc, 2.0)
			_minimap.draw_line(wq + Vector2(-4, 4), wq + Vector2(4, -4), wc, 2.0)
	var f := Vector2(-sin(ship.heading), -cos(ship.heading))
	var r := Vector2(-f.y, f.x)
	var c := s / 2
	_minimap.draw_colored_polygon(PackedVector2Array([c + f * 10, c - f * 7 + r * 6, c - f * 3, c - f * 7 - r * 6]), Color.WHITE)
	_minimap.draw_rect(Rect2(Vector2.ZERO, s), GOLD, false, 3.0)
	_minimap.draw_string(ThemeDB.fallback_font, Vector2(s.x / 2 - 5, 16), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GOLD)


func _draw_helm() -> void:
	# top-down sketch of the stern: rudder blade (gold) and tiller (ink) pivoting on the stock
	var c := Vector2(22, 30)
	var ang := -ship.rudder * 0.6
	var fwd := Vector2(sin(ang), -cos(ang))
	_helm.draw_arc(c, 20, PI * 1.15, PI * 1.85, 12, Color(INK, 0.3), 1.5)
	_helm.draw_line(c, c - fwd * 12, GOLD, 4.0)
	_helm.draw_line(c, c + fwd * 24, INK, 3.0)
	_helm.draw_circle(c, 3, INK)
	var x0 := 48.0
	var w := 66.0
	_helm.draw_rect(Rect2(x0, 18, w, 8), Color(1, 1, 1, 0.15))
	_helm.draw_line(Vector2(x0 + w / 2, 14), Vector2(x0 + w / 2, 30), Color(INK, 0.5), 1.0)
	var r := x0 + w / 2 - ship.rudder * w / 2
	_helm.draw_rect(Rect2(minf(r, x0 + w / 2), 18, absf(r - (x0 + w / 2)), 8), GOLD)
	var hx := x0 + w / 2 - ship.helm * w / 2
	_helm.draw_line(Vector2(hx, 14), Vector2(hx, 30), INK, 2.0)
	_helm.draw_string(ThemeDB.fallback_font, Vector2(x0, 42), ship.steering, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, 0.6))


func _draw_compass() -> void:
	var s := _compass.size
	_compass.draw_style_box(_style(), Rect2(Vector2.ZERO, s))
	var c := Vector2(60, s.y / 2)
	var rad := 44.0
	_compass.draw_arc(c, rad, 0, TAU, 48, GOLD, 2.0)
	for i in 8:
		var a := i * TAU / 8.0
		var d := Vector2(sin(a), -cos(a))
		_compass.draw_line(c + d * (rad - 6), c + d * rad, GOLD, 2.0)
	_compass.draw_string(ThemeDB.fallback_font, c + Vector2(-5, -rad - 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)
	# wind arrow (pointing where the wind blows)
	var w := World.wind_at(ship.position.x, ship.position.z)
	var wd := Vector2(-sin(w.x), -cos(w.x))
	_compass.draw_line(c - wd * (rad - 8), c + wd * (rad - 14), Color(0.6, 0.85, 1.0), 3.0)
	_compass.draw_colored_polygon(PackedVector2Array([c + wd * (rad - 6), c + wd * (rad - 18) + Vector2(-wd.y, wd.x) * 6, c + wd * (rad - 18) - Vector2(-wd.y, wd.x) * 6]), Color(0.6, 0.85, 1.0))
	# ship heading
	var hd := Vector2(-sin(ship.heading), -cos(ship.heading))
	_compass.draw_line(c, c + hd * (rad - 10), INK, 4.0)
	_compass.draw_circle(c, 4, INK)
	_compass.draw_string(ThemeDB.fallback_font, Vector2(118, 46), "Wind", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.6, 0.85, 1.0))
	_compass.draw_string(ThemeDB.fallback_font, Vector2(118, 70), "Heading", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)


# ---------------------------------------------------------------- widgets
func _style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = NAVY
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _stat_box(parent: Node, caption: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var c := Label.new()
	c.text = caption
	c.add_theme_font_size_override("font_size", 11)
	c.add_theme_color_override("font_color", GOLD)
	v.add_child(c)
	parent.add_child(v)
	return v


func _stat(parent: Node, caption: String) -> Label:
	var v := _stat_box(parent, caption)
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", INK)
	v.add_child(l)
	return l
