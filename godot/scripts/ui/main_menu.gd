extends Control
## The start menu: Continue (the newest save), New Game, Load Game, Settings, Quit. Behind it, the chart of the
## known world, slowly drifting.

var _bg: TextureRect
var _menu: Control
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	var sea := ColorRect.new()
	sea.color = Color(0.10, 0.22, 0.36)
	sea.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sea)
	_bg = TextureRect.new()
	# (Stage 1.34: the chart now runs to the Cape; the menu shows Europe and the Mediterranean, as before)
	var chart := load("res://assets/textures/world_map.png") as Texture2D
	var at := AtlasTexture.new()
	at.atlas = chart
	var px := func(lon: float, lat: float) -> Vector2:
		return Vector2(((lon + 20.0) * World.DEG - World.x0) / World.map_cell, (-(lat - 36.0) * World.DEG - World.z0) / World.map_cell)
	var a0: Vector2 = px.call(-20.0, 63.0)
	var a1: Vector2 = px.call(42.0, 26.0)
	at.region = Rect2(a0, a1 - a0)
	_bg.texture = at
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.modulate = Color(0.75, 0.78, 0.85, 0.85)
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_bg)
	UIKit.dim(self, 0.35).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	var p := UIKit.panel(420)
	_menu.add_child(p)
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


func _process(delta: float) -> void:
	_t += delta
	_debug_shot()
	# the chart drifts gently behind the menu
	_bg.position = Vector2(sin(_t * 0.05) * 40.0, cos(_t * 0.037) * 30.0) - Vector2(40, 30)
	_bg.size = size + Vector2(80, 60)


## New Game (Stage 1.35): choose a scenario -- the story (the default), or a test start docked in another capital.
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
	var story: Array = Game.SCENARIOS[0]
	var sb := UIKit.button(v, "%s  —  Lisbon, 1502" % story[1], func(): Game.start_scenario(String(story[0])), 56)
	sb.tooltip_text = String(story[4])
	sb.grab_focus()
	var note := UIKit.label(v, "Test scenarios: begin docked in a capital with a local ship, a full crew of experienced hands and "
		+ "150,000 ducats. No prologue or introduction.", 14, UIKit.GOLD)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(690, 0)
	# Stage 1.61: the starting ports (70-odd now) in a scrolling list sized to the window, with a filter box
	var find := LineEdit.new()
	find.placeholder_text = "Filter ports (name or description)…"
	find.clear_button_enabled = true
	find.custom_minimum_size = Vector2(0, 36)
	find.add_theme_font_size_override("font_size", 16)
	v.add_child(find)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	# the panel's other rows (title, story button, note, filter, back) and its margins take about 360 px
	var room := get_viewport_rect().size.y - 380.0
	scroll.custom_minimum_size = Vector2(696, clampf(room, 160.0, 520.0))
	v.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	var buttons: Array = []
	for i in range(1, Game.SCENARIOS.size()):
		var sc: Array = Game.SCENARIOS[i]
		var b := UIKit.button(grid, String(sc[1]), func(): Game.start_scenario(String(sc[0])), 44)
		b.custom_minimum_size = Vector2(220, 44)
		b.add_theme_font_size_override("font_size", 16)
		b.tooltip_text = String(sc[4])
		b.clip_text = true
		buttons.append([b, (String(sc[1]) + " " + String(sc[4])).to_lower()])
	var none := UIKit.label(v, "No starting port matches.", 14, UIKit.GOLD)
	none.visible = false
	find.text_changed.connect(func(q: String):
		var key := q.strip_edges().to_lower()
		var shown := 0
		for e in buttons:
			var ok: bool = key == "" or String(e[1]).contains(key)
			(e[0] as Button).visible = ok
			if ok: shown += 1
		none.visible = shown == 0
		scroll.scroll_vertical = 0)
	UIKit.button(v, "Back", func():
		layer.queue_free()
		_menu.visible = true, 40)


func _open_load() -> void:
	var sp := preload("res://scripts/ui/save_panel.gd").new()
	sp.mode = "load"
	sp.chose.connect(func(slot: int): SaveGame.load_slot(slot))
	add_child(sp)


## Debug: --panel=settings|load, --shot=path (written after a few frames, then quit).
var _frames := 0
func _debug_shot() -> void:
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
