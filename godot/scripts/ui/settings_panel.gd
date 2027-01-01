extends Control
## The settings screen (used by the start menu and the in-game pause menu). Every change applies at once and is
## saved (Settings autoload). Tabs: Audio, Display, Graphics, Gameplay.

signal closed

var _rows := {}          # setting key -> control, to refresh after a preset changes several values


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIKit.dim(self)
	var p := UIKit.panel(640)
	add_child(p)
	var v := UIKit.vbox(p, 12)
	UIKit.label(v, "Settings", 34, UIKit.NAVY)
	var tabs := TabContainer.new()
	_tabs = tabs
	tabs.custom_minimum_size = Vector2(0, 380)
	var page := StyleBoxFlat.new()
	page.bg_color = Color(0.99, 0.96, 0.88)
	page.border_color = UIKit.EDGE
	page.set_border_width_all(1)
	page.set_corner_radius_all(6)
	page.content_margin_left = 16; page.content_margin_right = 16; page.content_margin_top = 12; page.content_margin_bottom = 12
	tabs.add_theme_stylebox_override("panel", page)
	tabs.add_theme_font_size_override("font_size", 16)
	v.add_child(tabs)
	# --- audio
	var a := _page(tabs, "Audio")
	var quiet := UIKit.label(a, "Is the game too quiet? Every volume starts at 40%. Turn up the master volume first, then the others to taste.", 15, UIKit.NAVY)
	quiet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slider(a, "Master volume", "master", 0.0, 1.0, 0.05, true)
	_slider(a, "Music", "music", 0.0, 1.0, 0.05, true)
	_slider(a, "Sound effects", "sfx", 0.0, 1.0, 0.05, true)
	_slider(a, "Sea (waves, splashing)", "sea", 0.0, 1.0, 0.05, true)
	_slider(a, "Ambience (wind, shore, crew)", "ambience", 0.0, 1.0, 0.05, true)
	_check(a, "Silent while another window is in front", "mute_away")          # Stage 2.84
	UIKit.label(a, "The sea is heard all the time you are on it, whatever else there is to hear. Music plays now and then, each region of the world with its own tunes; the shore, the wildlife, the towns and your crew take turns with it. No new tune starts in a heavy storm.", 13, Color(0.45, 0.33, 0.12)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# --- display
	var d := _page(tabs, "Display")
	_choice(d, "Window", "window", [["windowed", "In a window"], ["borderless", "Borderless full screen"], ["fullscreen", "Exclusive full screen"]])
	UIKit.label(d, "F11 changes between a window and full screen at any time. Borderless lets you switch to other programs at once, and lets the Steam and Discord overlays show over the game; exclusive full screen does not.", 13, Color(0.45, 0.33, 0.12))
	_check(d, "Vertical sync", "vsync")
	var caps: Array = []
	for c in Settings.FPS_CAPS: caps.append([c, "No cap" if c == 0 else "%d FPS" % c])
	_choice(d, "Frame-rate cap", "fps_cap", caps)
	_slider(d, "3D render scale", "render_scale", 0.5, 1.0, 0.05, true)
	UIKit.label(d, "A lower render scale draws the 3D world at a lower resolution (the menus stay sharp).", 13, Color(0.45, 0.33, 0.12))
	# --- graphics
	var g := _page(tabs, "Graphics")
	_choice(g, "Quality preset", "preset", [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["custom", "Custom"]])
	_choice(g, "Shadows", "shadows", [["off", "Off"], ["low", "Low"], ["high", "High"]])
	_choice(g, "Anti-aliasing", "msaa", [[0, "Off"], [2, "MSAA 2x"], [4, "MSAA 4x"]])
	_check(g, "Ambient occlusion", "ssao")
	_check(g, "Glow", "glow")
	_choice(g, "Sea animals and birds", "wildlife", [["none", "None"], ["few", "Few"], ["usual", "Usual"]])          # Stage 2.39
	_choice(g, "View distance", "view", [["near", "Near"], ["normal", "Normal"], ["far", "Far"]])
	_slider(g, "Trees and bushes", "vegetation", 0.0, 1.0, 0.1, true)
	_slider(g, "Rain particles", "weather_particles", 0.1, 1.0, 0.05, true)
	# --- gameplay
	var gp := _page(tabs, "Gameplay")
	var clocks: Array = []
	for c in Settings.SEA_CLOCKS:
		clocks.append([c, "%dx  (a day at sea: %s real min)%s" % [c, str(snappedf(24.0 / c, 0.1)).trim_suffix(".0"), "  — historical" if c == 8 else ""]])
	_choice(gp, "Time at sea", "sea_clock", clocks)
	UIKit.label(gp, "How fast days pass while the ship is under way. Ashore and in port, a day lasts 24 real minutes. Faster time at sea makes voyages longer in days: more food, water and wages.", 13, Color(0.45, 0.33, 0.12))
	# Stage 2.19: the encyclopedia, a button like no other here
	var book := UIKit.button(v, "Encyclopedia  —  the ships, places and peoples of 1502", func(): add_child(preload("res://scripts/ui/encyclopedia.gd").new()), 58.0)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": UIKit.NAVY, "hover": UIKit.NAVY.lightened(0.15), "pressed": UIKit.NAVY.darkened(0.2), "focus": Color(0, 0, 0, 0)}[state]
		sb.border_color = Color(0.86, 0.68, 0.28)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(8)
		book.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: book.add_theme_color_override(c, Color(0.98, 0.88, 0.58))
	book.icon = preload("res://assets/encyclopedia/book.webp")
	book.expand_icon = true
	book.add_theme_constant_override("icon_max_width", 48)
	UIKit.button(v, "Back", func(): closed.emit(); queue_free())
	Settings.changed.connect(_refresh)


var _tabs: TabContainer


func show_tab(i: int) -> void:
	_tabs.current_tab = i


func _page(tabs: TabContainer, title: String) -> VBoxContainer:
	var m := MarginContainer.new()
	m.name = title
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	tabs.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	return v


func _row(parent: Node, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := UIKit.label(h, text, 15)
	l.custom_minimum_size = Vector2(240, 0)
	return h


func _slider(parent: Node, text: String, key: String, lo: float, hi: float, step: float, percent: bool) -> void:
	var h := _row(parent, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Settings.data[key])
	s.custom_minimum_size = Vector2(220, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(s)
	var val := UIKit.label(h, "", 15)
	val.custom_minimum_size = Vector2(60, 0)
	var show := func(x: float): val.text = ("%d%%" % roundi(x * 100.0)) if percent else str(x)
	show.call(s.value)
	s.value_changed.connect(func(x: float):
		show.call(x)
		Settings.set_value(key, x))
	_rows[key] = s


func _check(parent: Node, text: String, key: String) -> void:
	var h := _row(parent, text)
	var c := CheckBox.new()
	c.button_pressed = bool(Settings.data[key])
	c.toggled.connect(func(on: bool): Settings.set_value(key, on))
	h.add_child(c)
	_rows[key] = c


func _choice(parent: Node, text: String, key: String, options: Array) -> void:
	var h := _row(parent, text)
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(220, 0)
	for i in options.size():
		o.add_item(options[i][1], i)
		o.set_item_metadata(i, options[i][0])
	_select(o, Settings.data[key])
	o.item_selected.connect(func(i: int): Settings.set_value(key, o.get_item_metadata(i)))
	h.add_child(o)
	_rows[key] = o


func _select(o: OptionButton, value) -> void:
	for i in o.item_count:
		if str(o.get_item_metadata(i)) == str(value):
			o.select(i)
			return


## After a preset (or anything) changed: show the current values without re-triggering changes.
func _refresh() -> void:
	for key in _rows:
		var c: Control = _rows[key]
		var v = Settings.data[key]
		if c is HSlider:
			(c as HSlider).set_value_no_signal(float(v))
		elif c is CheckBox:
			(c as CheckBox).set_pressed_no_signal(bool(v))
		elif c is OptionButton:
			_select(c, v)
