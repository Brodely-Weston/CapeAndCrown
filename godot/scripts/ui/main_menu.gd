extends Control
## The start menu: Continue (the newest save), New Game, Load Game, Settings, Quit. Behind it a barca off Lisbon, live (scripts/menu_view.gd, Stage 2.83; before, the chart of the world went slowly to and fro).

var _menu: Control
var _view: MenuView           # null with no screen to show it on (the tests)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	if DisplayServer.get_name() != "headless" or "--menuview" in OS.get_cmdline_user_args():
		_view = MenuView.new()
		add_child(_view)
	else:
		var sea := ColorRect.new()
		sea.color = Color(0.10, 0.22, 0.36)
		sea.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(sea)
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	var p := UIKit.panel(420)
	_menu.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)          # (the captain is on the right)
	p.grow_horizontal = Control.GROW_DIRECTION_END
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.offset_left = 70
	p.offset_right = 490
	var v := UIKit.vbox(p, 12)
	var t := UIKit.label(v, "Cape & Crown", 54, UIKit.NAVY)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := UIKit.label(v, "Lisbon, 1502", 18, UIKit.GOLD)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var latest := SaveGame.latest()
	if latest >= 0:
		var c := UIKit.button(v, "Continue", func(): SaveGame.load_slot(latest), 52)
		c.tooltip_text = SaveGame.describe(SaveGame.peek(latest))
	UIKit.button(v, "New Game", _new_game, 52)
	var lb := UIKit.button(v, "Load Game", _open_load)
	lb.disabled = latest < 0
	UIKit.button(v, "Settings", func(): add_child(preload("res://scripts/ui/settings_panel.gd").new()))
	UIKit.button(v, "Quit", func(): get_tree().quit())
	# the build's version (project setting application/config/version), so testers can say which one they ran
	var ver := UIKit.label(self, "Test build %s  ·  Godot %s" % [ProjectSettings.get_setting("application/config/version", "?"), Engine.get_version_info().string], 12, Color(0.9, 0.9, 0.85, 0.7))
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_right = -14
	ver.offset_bottom = -10


func _process(_delta: float) -> void:
	_debug_shot()


## What the loading screen has to do before the menu is seen, and a few frames of it drawn behind that (Loading).
func load_steps() -> Array: return _view.load_steps() if _view else []


func warm_up() -> void:
	if _view: await _view.warm_up()


## New Game (Stage 1.35): the story (the default), or, for testing, a start docked in any port (Stage 2.50).
func _new_game() -> void:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	UIKit.dim(layer, 0.5)
	_menu.visible = false
	var p := UIKit.panel(760)
	layer.add_child(p)
	var v := UIKit.vbox(p, 10)
	var t := UIKit.label(v, "New Game", 34, UIKit.NAVY)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Stage 2.84: what he is called; nobody ashore knows it till he tells them (scripts/address.gd)
	var called := HBoxContainer.new()
	called.add_theme_constant_override("separation", 12)
	v.add_child(called)
	UIKit.label(called, "Your name", 18, UIKit.NAVY)
	var who := LineEdit.new()
	who.name = "Name"
	who.text = Game.captain_name if Game.captain_name != "" else Address.NAME
	who.placeholder_text = Address.NAME
	who.max_length = 28
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.custom_minimum_size = Vector2(0, 36)
	who.add_theme_font_size_override("font_size", 18)
	who.text_changed.connect(func(t: String) -> void: Game.captain_name = t.strip_edges())
	called.add_child(who)
	var story: Array = Game.SCENARIOS[0]
	var sb := UIKit.button(v, "%s  —  Lisbon, 1502" % story[1], func(): Game.start_scenario(String(story[0])), 56)
	sb.tooltip_text = String(story[4])
	sb.grab_focus()
	var note := UIKit.label(v, "For testing: begin docked in any port, with a ship of its yard, a full crew of experienced hands and "
		+ "150,000 ducats. No prologue or introduction. Choose a nation to see its ports.", 14, UIKit.GOLD)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(690, 0)
	# Stage 2.50: every port, by the nation that rules it; each nation drops down (one at a time), its capitals first, then its port towns, then its villages
	var find := LineEdit.new()
	find.name = "Find"
	find.placeholder_text = "Find a nation or a port…"
	find.clear_button_enabled = true
	find.custom_minimum_size = Vector2(0, 36)
	find.add_theme_font_size_override("font_size", 16)
	v.add_child(find)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	# the panel's other rows (title, story button, note, filter, back) and its margins take about 380 px
	var room := get_viewport_rect().size.y - 426.0
	scroll.custom_minimum_size = Vector2(696, clampf(room, 160.0, 560.0))
	v.add_child(scroll)
	var list := UIKit.vbox(scroll, 6)
	list.name = "Nations"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows: Array = []                                      # [nation, its ports, header, grid]
	for n: Array in by_nation():
		var head := UIKit.button(list, "", Callable(self, "_unfold").bind(rows, rows.size(), scroll), 42)
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.add_theme_font_size_override("font_size", 18)
		var fold := GridContainer.new()
		fold.columns = 2
		fold.visible = false
		fold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fold.add_theme_constant_override("h_separation", 8)
		fold.add_theme_constant_override("v_separation", 6)
		list.add_child(fold)
		rows.append([n[0], n[1], head, fold])
		_head(rows[-1])
	var none := UIKit.label(v, "No nation or port of that name.", 14, UIKit.GOLD)
	none.visible = false
	find.text_changed.connect(func(q: String):
		var key := q.strip_edges().to_lower()
		var shown := 0
		for r: Array in rows:
			var whole: bool = key != "" and String(r[0]).to_lower().contains(key)
			var hits := {}
			if key != "" and not whole:
				for port: Dictionary in r[1]: if String(port.name).to_lower().contains(key): hits[port.id] = true
			var yes: bool = key == "" or whole or not hits.is_empty()
			(r[2] as Button).visible = yes
			(r[3] as Control).visible = yes and (key != "" or r[0] == _nation)
			if (r[3] as Control).visible: _fill(r)
			for b in (r[3] as Control).get_children(): b.visible = key == "" or whole or hits.has(b.get_meta("port"))
			_head(r)
			if yes: shown += 1
		none.visible = shown == 0
		scroll.scroll_vertical = 0)
	for i in rows.size(): if rows[i][0] == _nation: _unfold(rows, i, scroll, true)
	UIKit.button(v, "Back", func():
		layer.queue_free()
		_menu.visible = true, 40)


static var _nation := "Portugal"                            # the one that is open (and was last, when one comes back)
const SIZES := {"capital": "Capital", "port": "Port town", "village": "Village"}

## Every port there is, by nation: [[nation, [ports]]], the nations by the alphabet, the ports from capitals to villages and by the alphabet among their like.
static func by_nation() -> Array:
	var of := {}
	for p: Dictionary in World.ports: of.get_or_add(nation_name(p.nation), []).append(p)
	var names: Array = of.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	var order: Array = SIZES.keys()
	for n: String in names:
		(of[n] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var x := order.find(a.get("kind", "port"))
			var y := order.find(b.get("kind", "port"))
			return x < y if x != y else String(a.name).naturalnocasecmp_to(b.name) < 0)
	return names.map(func(n: String) -> Array: return [n, of[n]])


## (the data write some names in one word: DaiViet)
static func nation_name(n: String) -> String:
	return n.replace("DaiViet", "Dai Viet")


## What stands on a nation's row: an arrow, its name, and what it has.
func _head(r: Array) -> void:
	var count := {}
	for p: Dictionary in r[1]: count[p.get("kind", "port")] = int(count.get(p.get("kind", "port"), 0)) + 1
	var has: Array = []
	for k: String in SIZES: if count.has(k): has.append("%d %s" % [count[k], {"capital": "capital", "port": "port town", "village": "village"}[k] + ("" if count[k] == 1 else "s")])
	(r[2] as Button).text = "%s   %s   ·   %s" % ["▼" if (r[3] as Control).visible else "►", r[0], ", ".join(has)]


func _fill(r: Array) -> void:
	if (r[3] as Control).get_child_count() > 0: return
	for p: Dictionary in r[1]:
		var id := String(p.id)
		var b := UIKit.button(r[3], "%s  (%s)" % [p.name, SIZES[p.get("kind", "port")]], func(): Game.start_scenario(id), 40)
		b.set_meta("port", id)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(330, 40)
		b.add_theme_font_size_override("font_size", 16)
		b.tooltip_text = String(p.blurb)
		b.clip_text = true


## A nation's row was chosen: its ports drop down below it, and those of the last one fold up again.
func _unfold(rows: Array, i: int, scroll: ScrollContainer, open := false) -> void:
	var yes: bool = open or not (rows[i][3] as Control).visible
	for r: Array in rows: (r[3] as Control).visible = false
	if yes: _fill(rows[i])
	(rows[i][3] as Control).visible = yes
	for b in (rows[i][3] as Control).get_children(): b.visible = true
	_nation = rows[i][0] if yes else ""
	for r: Array in rows: _head(r)
	await get_tree().process_frame
	await get_tree().process_frame
	if yes and is_instance_valid(scroll) and is_instance_valid(rows[i][2]): scroll.scroll_vertical = int((rows[i][2] as Control).position.y)


func _open_load() -> void:
	var sp := preload("res://scripts/ui/save_panel.gd").new()
	sp.mode = "load"
	sp.chose.connect(func(slot: int): SaveGame.load_slot(slot))
	add_child(sp)


## Debug: --panel=settings|load, --shot=path (written after a few frames, then quit).
var _frames := 0
func _debug_shot() -> void:
	if Loading.active: return
	_frames += 1
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--panel=") and _frames == 2:
			var which := a.get_slice("=", 1)
			if which == "newgame":
				_new_game()
			elif which == "load":
				_open_load()
			else:
				var sp := preload("res://scripts/ui/settings_panel.gd").new()
				add_child(sp)
				if which.begins_with("settings:"):
					sp.call_deferred("show_tab", int(which.get_slice(":", 1)))
		if a.begins_with("--shot=") and _frames == 8:
			get_viewport().get_texture().get_image().save_png(a.get_slice("=", 1))
			get_tree().quit()
