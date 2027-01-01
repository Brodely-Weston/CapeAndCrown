extends Node
## Player settings (autoload "Settings"), kept in user://settings.cfg and applied at start and whenever changed.
## Audio: master, music, sound effects, sea (Stage 2.21) and ambience volumes (separate audio buses; every sound in the game plays
## on one of them). Display: window mode, vertical sync, frame-rate cap, 3D render scale and anti-aliasing.
## Quality: shadows, ambient occlusion, glow, view distance, vegetation and weather particles — with Low, Medium
## and High presets for less capable machines. Scenes read the scene-level values through the helpers below and
## re-apply them on `changed`.

signal changed

const PATH := "user://settings.cfg"
const BUSES := ["Music", "World", "SFX", "Ambience", "Sea"]      # (SFX, Ambience and Sea go through World: Loading hushes it, Stage 1.75)
const FPS_CAPS := [0, 30, 60, 90, 120, 144, 165, 240]      # 0 = no cap
const PRESETS := {
	"low":    {"render_scale": 0.67, "msaa": 0, "shadows": "off", "ssao": false, "glow": false, "view": "near", "vegetation": 0.3, "weather_particles": 0.35, "wildlife": "few"},
	"medium": {"render_scale": 0.85, "msaa": 0, "shadows": "low", "ssao": false, "glow": true, "view": "normal", "vegetation": 0.7, "weather_particles": 0.7, "wildlife": "usual"},
	"high":   {"render_scale": 1.0, "msaa": 2, "shadows": "high", "ssao": true, "glow": true, "view": "normal", "vegetation": 1.0, "weather_particles": 1.0, "wildlife": "usual"},
}
## View distance: terrain drawn (m), trees drawn (m), ships drawn (m), towns drawn (m)
const VIEW := {
	"near":   {"terrain": 1500.0, "trees": 800.0, "ships": 1700.0, "towns": 2200.0},
	"normal": {"terrain": 2300.0, "trees": 1500.0, "ships": 2600.0, "towns": 3400.0},
	"far":    {"terrain": 3000.0, "trees": 2000.0, "ships": 3200.0, "towns": 4200.0},
}

var data := {
	"master": 0.4, "music": 0.4, "sfx": 0.4, "sea": 0.4, "ambience": 0.4,          # (Stage 1.90; were 0.8, 0.7, 0.8, 0.8)
	"mute_away": false,                                                             # Stage 2.84: silent while another program has the keyboard
	"window": "windowed", "vsync": true, "fps_cap": 0,
	"preset": "high", "render_scale": 1.0, "msaa": 2, "shadows": "high", "ssao": true, "glow": true,
	"view": "normal", "vegetation": 1.0, "weather_particles": 1.0, "wildlife": "usual",
	"sea_clock": 8,
}
## Gameplay (Stage 1.59): game minutes that pass per real second while the ship is under way (ashore and in port the
## clock runs at 1). 8 makes ocean crossings take about their historical weeks.
const SEA_CLOCKS := [4, 6, 8, 10, 12]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "World" if b in ["SFX", "Ambience", "Sea"] else "Master")
	load_settings()
	apply()


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	var fresh := data.duplicate()
	for k in data.keys():
		data[k] = cf.get_value("settings", k, data[k])
	if not cf.has_section_key("settings", "volumes"):          # (a file from before 1.90 has the old volumes in it, chosen or not: once more from the start)
		for k in ["master", "music", "sfx", "sea", "ambience"]: data[k] = fresh[k]
		save_settings()


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in data:
		cf.set_value("settings", k, data[k])
	cf.set_value("settings", "volumes", 2)
	cf.save(PATH)


## Change one setting (and save). Picking a preset sets all the quality values; changing a quality value by hand
## makes the preset "custom".
func set_value(key: String, value) -> void:
	data[key] = value
	if key == "preset" and PRESETS.has(value):
		for k in PRESETS[value]:
			data[k] = PRESETS[value][k]
	elif PRESETS.high.has(key):
		data.preset = "custom"
	save_settings()
	apply()


## Stage 2.44: F11 (or Alt+Enter), anywhere: between a window and the whole screen without a frame. (Whoever has chosen exclusive full screen goes back to that.)
var _full := "borderless"

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	if event.keycode == KEY_F11 or event.keycode == KEY_ENTER and event.alt_pressed:
		toggle_full()
		get_viewport().set_input_as_handled()


func toggle_full() -> void:
	if String(data.window) != "windowed": _full = data.window
	set_value("window", "windowed" if String(data.window) != "windowed" else _full)


## Game minutes per real second at sea.
func sea_clock() -> float:
	return clampf(float(data.get("sea_clock", 8)), 1.0, 24.0)


func apply() -> void:
	# audio
	_bus_volume("Master", float(data.master))
	_bus_volume("Music", float(data.music))
	_bus_volume("SFX", float(data.sfx))
	_bus_volume("Ambience", float(data.ambience))
	_bus_volume("Sea", float(data.sea))
	# display (skipped where there is no real window: headless runs and tests)
	if DisplayServer.get_name() != "headless":
		if String(data.window) != _window:
			_show_window(String(data.window))
			_window = data.window
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if data.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(data.fps_cap)
	var vp := get_tree().root
	vp.scaling_3d_scale = clampf(float(data.render_scale), 0.5, 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}.get(int(data.msaa), Viewport.MSAA_DISABLED)
	match String(data.shadows):
		"high": RenderingServer.directional_shadow_atlas_set_size(4096, true)
		"low": RenderingServer.directional_shadow_atlas_set_size(2048, true)
	changed.emit()


# ------------------------------------------------------------------ the window (Stage 2.84)
var _window := "windowed"                 # as it is now
var _size := Vector2i.ZERO                # and how large it was when it last was one with a frame

## Borderless is an ordinary window without a frame that covers the screen, and one row of pixels more (below its edge). One that fits the screen exactly is taken for exclusive full screen by
## Godot, and by the graphics driver too, which then gives the whole screen to the game, and what other programs would show over it (Steam's and Discord's overlays, the volume) stays underneath.
func _show_window(how: String) -> void:
	var was_frame := _window == "windowed"
	if was_frame and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED: _size = DisplayServer.window_get_size()
	if how == "fullscreen":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		return
	if how == "borderless" and OS.get_name() != "Windows" and not OS.has_environment("TW_BORDERLESS"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var screen := DisplayServer.window_get_current_screen()
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var at := DisplayServer.screen_get_position(screen)
	var whole := DisplayServer.screen_get_size(screen)
	if how == "borderless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, false)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_size(whole + Vector2i(0, 1))
		DisplayServer.window_set_position(at)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	if was_frame: return
	var size := _size if _size.x > 0 and _size.x < whole.x and _size.y < whole.y else Vector2i(whole * 0.8)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(at + (whole - size) / 2)


## Stage 2.84: another program has the keyboard, or we have it again.
var _away := false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		_bus_volume("Master", float(data.master))


func _bus_volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001 or bus == "Master" and _away and bool(data.mute_away))


## Scene helpers ------------------------------------------------------------------------------------------------
## Apply shadows / ambient occlusion / glow to a scene's sun and environment. `shadow_far` is the scene's own
## shadow distance at High quality (Low draws shadows only nearer).
func apply_lighting(env: Environment, sun: DirectionalLight3D, shadow_far: float) -> void:
	if env:
		env.ssao_enabled = bool(data.ssao)
		env.glow_enabled = bool(data.glow)
	if sun:
		sun.shadow_enabled = String(data.shadows) != "off"
		sun.directional_shadow_max_distance = shadow_far * (0.6 if String(data.shadows) == "low" else 1.0)


func view(kind: String) -> float:
	return float(VIEW.get(String(data.view), VIEW.normal)[kind])


func vegetation() -> float:
	return float(data.vegetation)


func weather_particles() -> float:
	return float(data.weather_particles)
