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
	_bg.texture = load("res://assets/textures/world_map.png")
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


func _new_game() -> void:
	Game.new_game()
	Game.arrival = "prologue"                 # the prologue film first (Esc skips it), then ashore in Lisbon
	Game.travel("res://scenes/main.tscn", "Anno Domini 1502…")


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
			if which == "load":
				_open_load()
			else:
				var sp := preload("res://scripts/ui/settings_panel.gd").new()
				add_child(sp)
				if which.begins_with("settings:"):
					sp.call_deferred("show_tab", int(which.get_slice(":", 1)))
		if a.begins_with("--shot=") and _frames == 8:
			get_viewport().get_texture().get_image().save_png(a.get_slice("=", 1))
			get_tree().quit()
