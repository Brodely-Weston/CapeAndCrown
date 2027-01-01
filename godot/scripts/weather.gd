extends Node
## Weather (autoload "Weather"). A slowly drifting background cloud cover (clear ↔ overcast) plus a handful of
## travelling weather cells — rain bands, squalls and thunderstorms — each with a position, a heading and speed,
## a size and a lifetime: they build up, drift across the map with the steering winds, and break up again.
## Everything is sampled by position, so a storm can be raging ten miles off while it is fair where you are,
## and the same weather goes on while you are ashore (a town reads the weather over its own port).
##
## intensity_at(p): 0 = clear … 1 = full storm. Bands (see KINDS): clear, overcast, light showers, rain,
## heavy rain, storm (thunder and lightning). Cells run on real time: they last ~6–15 minutes and move 2–7 m/s.
##
## Stage 2.82: there is weather wherever the player is, not only over Europe: cells form round about him, and go when they are far behind. How often, and how bad, goes by the country and the season (wetness()): the
## desert coasts are clear, the line is wet, the monsoon breaks over India in June, the Mediterranean is dry in summer. What the sky, the sea and the land show of it, they have from here (shaders/sky_weather.gdshaderinc).

const KINDS := ["Clear", "Overcast", "Light showers", "Rain", "Heavy rain", "Storm"]
const BANDS := [0.0, 0.14, 0.30, 0.46, 0.62, 0.80]     # lower edge of each band
const MAX_CELLS := 16
const NEAR := 3500.0             # cells that aren't bound for the player form from here ...
const FAR := 11000.0             # ... to here from him
const GONE := 17000.0            # and are forgotten when they are as far as this
const JUMP := 6000.0             # he who is suddenly farther off than this has other weather about him
const CLOUD_SCALE := 0.085 / 900.0       # as WX_SCALE in sky_weather.gdshaderinc

signal lightning(pos: Vector2, power: float)            # a strike at sea level (x, z)

var cells: Array = []        # {id, pos: Vector2, vel: Vector2, radius, peak, age, life, bolt_t}
var base := 0.1              # background cloud cover 0..~0.3
var focus := Vector2(8150.0, -1950.0)   # where the player is (set by the sea scene / town)
var local := 0.0             # smoothed intensity at the focus
var local_kind := 0
var _t := 0.0
var _spawn_t := 20.0
var _next_id := 0
var _rng := RandomNumberGenerator.new()
var _base_phase := 0.0
var base_override := -1.0   # developer tool (and the film): pins the background cover
var steer := Vector2(0.0, 5.0)           # the wind aloft at the focus, metres a second: clouds and cells go with it
var wet := 1.0                           # how wet the country is at this season
var _drift := Vector2.ZERO               # of the clouds, in pictures
var _was := Vector2.INF                  # the focus, last time
var _seeded := false
var _slow := 0.0
var _shown: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
const CELL: Array[StringName] = [&"wx_cell_0", &"wx_cell_1", &"wx_cell_2", &"wx_cell_3"]


func _ready() -> void:
	_rng.randomize()
	_base_phase = _rng.randf() * 100.0
	if not Loading.staged:
		load_data()


func load_data() -> void:
	_was = Vector2.INF


## The world starts with weather already about, and so does every other part of it one comes to: a few cells part-way through their lives, none of them over the player.
func _seed() -> void:
	_seeded = true
	_look_round()
	steer = _wind_aloft()
	for i in 3:
		if _rng.randf() > wet: continue
		var c := _spawn_random(false)
		c.age = _rng.randf_range(0.1, 0.6) * c.life


func _process(delta: float) -> void:
	_t += delta
	if not _was.is_finite() or _was.distance_squared_to(focus) > JUMP * JUMP:
		if base_override < 0.0:
			cells.clear()
			_seeded = false
		_slow = 0.0
		local = -1.0
	_was = focus
	_slow -= delta
	if _slow <= 0.0:
		_slow = 1.0
		_look_round()
		if not _seeded and base_override < 0.0: _seed()
		steer = steer.lerp(_wind_aloft(), 0.04)
	base = base_override if base_override >= 0.0 else clampf((0.13 + 0.11 * sin((_t + _base_phase) * 0.0045) + 0.06 * sin((_t + _base_phase) * 0.0117 + 1.3)) * lerpf(0.35, 1.15, minf(wet, 1.3)), 0.0, 0.29)
	_drift -= steer * delta * CLOUD_SCALE
	for i in range(cells.size() - 1, -1, -1):
		var c: Dictionary = cells[i]
		c.age += delta
		if c.age >= c.life or focus.distance_squared_to(c.pos) > GONE * GONE:
			cells.remove_at(i)
			continue
		c.pos += c.vel * delta
		if float(c.peak) <= BANDS[5]: continue
		# thunderstorms throw lightning; the stronger the cell, the more often
		var s := strength(c)
		if s > BANDS[5]:
			c.bolt_t -= delta
			if c.bolt_t <= 0.0:
				c.bolt_t = _rng.randf_range(2.0, 9.0) / (0.5 + (s - BANDS[5]) * 4.0)
				var a := _rng.randf() * TAU
				var r: float = sqrt(_rng.randf()) * float(c.radius) * 0.55
				lightning.emit(c.pos + Vector2(cos(a), sin(a)) * r, s)
	_spawn_t -= delta * wet
	if _spawn_t <= 0.0:
		_spawn_t = _rng.randf_range(140.0, 320.0)
		if cells.size() < MAX_CELLS and base_override < 0.0:
			# often the new weather forms upwind of the player, so that it comes to them
			_spawn_random(_rng.randf() < 0.25)
	var target := intensity_at(focus)
	local = lerpf(local, target, 1.0 - exp(-delta * 0.8)) if local >= 0.0 else target
	local_kind = kind_index(local)
	_show()


## Hand the shaders the weather (shaders/sky_weather.gdshaderinc): the cover everywhere, and the four cells nearest the player.
func _show() -> void:
	var near: Array = []
	for c in cells:
		var d := focus.distance_to(c.pos)
		var w := strength(c) * (1.0 - smoothstep(10000.0, 13000.0, d))
		if w > 0.001: near.append([d - float(c.radius), c, w])
	if near.size() > 4: near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in 4:
		var v := Vector4.ZERO
		if i < near.size():
			var c: Dictionary = near[i][1]
			v = Vector4(c.pos.x, c.pos.y, 1.0 / float(c.radius), near[i][2])
		if v == _shown[i]: continue
		_shown[i] = v
		RenderingServer.global_shader_parameter_set(CELL[i], v)
	RenderingServer.global_shader_parameter_set("wx_sky", Vector4(_drift.x, _drift.y, base, local))


## How wet it is at p at this time of the year: 1 as off Portugal in spring; next to nothing on the desert coasts.
func wetness(p: Vector2) -> float:
	var lat := 36.0 - p.y / World.DEG
	var lon: float = World.longitude(p.x)
	var day: int = World.day_of_year()
	var winter := cos(TAU * (day - 15) / 365.0)                  # 1 in the middle of January, -1 in that of July
	var dry: Vector2 = World.climate(lon, lat)
	var w := 0.85
	if lat > 29.0 and lat < 46.0 and lon > -12.0 and lon < 42.0: w += 0.35 * winter          # the Mediterranean's wet winters and dry summers
	elif absf(lat) > 40.0: w += 0.35 + 0.15 * winter * signf(lat)                            # the roaring latitudes
	if absf(lat) < 12.0: w += 0.55 * (1.0 - smoothstep(5.0, 12.0, absf(lat - 5.0 * -winter)))          # the rains at the line, which go with the sun
	if lon > 66.0 and lon < 128.0 and lat > 6.0 and lat < 30.0: w = lerpf(0.45, 1.6, smoothstep(0.1, 0.7, -winter))          # the monsoon
	return clampf(w * (1.0 - 0.25 * dry.x) * (1.0 - 0.75 * dry.y), 0.12, 1.7)


func _look_round() -> void:
	wet = wetness(focus)


## The wind the clouds go with.
func _wind_aloft() -> Vector2:
	var w: Vector2 = World.wind_at(focus.x, focus.y)
	return Vector2(-sin(w.x), -cos(w.x)) * clampf(3.0 + w.y * 3.0, 3.0, 9.0)


## The player has been moved round the world by its whole circumference (Main._wrap_player): so is his weather.
func shift(dx: float) -> void:
	for c in cells: c.pos.x += dx
	focus.x += dx
	_was.x += dx
	_drift.x -= dx * CLOUD_SCALE


## Life curve of a cell: builds over the first fifth, holds, then dies away over the last quarter.
static func envelope(c: Dictionary) -> float:
	var u: float = c.age / c.life
	return smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.72, 1.0, u))


static func strength(c: Dictionary) -> float:
	return float(c.peak) * envelope(c)


func intensity_at(p: Vector2) -> float:
	var w := base
	for c in cells:
		var d: float = p.distance_to(c.pos) / float(c.radius)
		if d < 1.0:
			var s := strength(c) * (1.0 - smoothstep(0.3, 1.0, d))
			w = 1.0 - (1.0 - w) * (1.0 - s)
	return clampf(w, 0.0, 1.0)


static func kind_index(w: float) -> int:
	var k := 0
	for i in BANDS.size():
		if w >= BANDS[i]:
			k = i
	return k


func kind_name(w: float) -> String:
	return KINDS[kind_index(w)]


## Rain amount 0..1 (none below light showers).
static func rain_amount(w: float) -> float:
	return smoothstep(BANDS[2] - 0.04, 0.95, w)


## Sea state 0..1 for the wave functions (World.storm): overcast skies leave the sea calm, storms pile it up.
static func sea_state(w: float) -> float:
	return smoothstep(BANDS[2], 1.0, w)


## Darkening of sky and light 0..1.
static func gloom(w: float) -> float:
	return smoothstep(0.05, 0.85, w)


## Bend the prevailing wind round each cell (counter-clockwise inflow, as round a northern-hemisphere low)
## (clockwise south of the line) and strengthen it with gusts. dir uses the ship-heading convention (the direction the wind blows toward).
func modify_wind(p: Vector2, dir: float, strength_in: float) -> Vector2:
	var out_dir := dir
	var out_s := strength_in
	var clear := 1.0 - base                                   # (Stage 2.82: how strong the weather is here is worked out on the way; it had been asked for again)
	var south := p.y > 36.0 * World.DEG                       # (and south of the line it goes round the other way)
	for c in cells:
		var off: Vector2 = p - c.pos
		var r: float = c.radius
		var d := off.length_squared()
		if d > r * r * 1.96:
			continue
		d = sqrt(d)
		var st := strength(c)
		if d < r: clear *= 1.0 - st * (1.0 - smoothstep(0.3, 1.0, d / r))
		var k := st * (1.0 - smoothstep(0.15, 1.4, d / r))
		if k <= 0.0:
			continue
		var rad := off / maxf(d, 1.0)
		# counter-clockwise seen from above with north up (x east, z south): tangent = (rad.z, -rad.x)
		var v := (Vector2(-rad.y, rad.x) if south else Vector2(rad.y, -rad.x)) - rad * 0.35
		var h := atan2(-v.x, -v.y)
		out_dir = out_dir + angle_difference(out_dir, h) * clampf(k * 1.3, 0.0, 0.9)
		out_s += k * 0.75
	var w := 1.0 - clear
	if w > BANDS[3]:
		# squally gusts in rain and storms
		var g := sin(_t * 0.9 + p.x * 0.01) * sin(_t * 0.37 + p.y * 0.013 + 2.0)
		out_s += g * (w - BANDS[3]) * 0.45
		out_dir += sin(_t * 0.23 + p.y * 0.002) * (w - BANDS[3]) * 0.35
	return Vector2(out_dir, maxf(0.25, out_s))


func _spawn_random(near_focus: bool) -> Dictionary:
	# most cells are showers or rain bands; about one in four grows into a thunderstorm
	var roll := clampf(_rng.randf() + (wet - 1.0) * 0.22, 0.0, 1.0)
	var peak := _rng.randf_range(0.34, 0.56) if roll < 0.42 else (_rng.randf_range(0.56, 0.79) if roll < 0.76 else _rng.randf_range(0.83, 1.0))
	var radius := _rng.randf_range(450.0, 1300.0) * lerpf(0.8, 1.2, peak)
	var speed := _rng.randf_range(2.5, 7.0)
	var vel := steer.normalized().rotated(_rng.randf_range(-0.6, 0.6)) * speed
	var life := _rng.randf_range(360.0, 900.0)
	var pos: Vector2
	if near_focus:
		# upwind, so that it arrives some minutes into its life
		var lead := speed * life * _rng.randf_range(0.25, 0.45)
		pos = focus - vel.normalized() * lead + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * radius * 0.6
	else:
		var a := _rng.randf() * TAU
		pos = focus + Vector2(cos(a), sin(a)) * sqrt(lerpf(NEAR * NEAR, FAR * FAR, _rng.randf()))
	var c := {"id": _next_id, "pos": pos, "vel": vel, "radius": radius, "peak": peak, "age": 0.0, "life": life, "bolt_t": _rng.randf_range(1.0, 5.0)}
	_next_id += 1
	cells.append(c)
	return c


## Developer tool: set the weather at the focus to a band (0 clear … 5 storm), with a mature cell parked over it.
func force(level: int) -> void:
	cells.clear()
	base_override = 0.05
	if level <= 0:
		local = 0.05
		return
	if level == 1:
		base_override = 0.24
	else:
		var peak: float = [0.0, 0.0, 0.38, 0.54, 0.71, 0.97][clampi(level, 0, 5)]
		cells.append({"id": _next_id, "pos": focus + Vector2(150, -100), "vel": Vector2(2.0, 1.0), "radius": 1300.0, "peak": peak, "age": 300.0, "life": 1200.0, "bolt_t": 2.0})
	_next_id += 1
	base = base_override
	local = intensity_at(focus)
	local_kind = kind_index(local)
