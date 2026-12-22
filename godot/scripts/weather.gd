extends Node
## Weather (autoload "Weather"). A slowly drifting background cloud cover (clear ↔ overcast) plus a handful of
## travelling weather cells — rain bands, squalls and thunderstorms — each with a position, a heading and speed,
## a size and a lifetime: they build up, drift across the map with the steering winds, and break up again.
## Everything is sampled by position, so a storm can be raging ten miles off while it is fair where you are,
## and the same weather goes on while you are ashore (a town reads the weather over its own port).
##
## intensity_at(p): 0 = clear … 1 = full storm. Bands (see KINDS): clear, overcast, light showers, rain,
## heavy rain, storm (thunder and lightning). Cells run on real time: they last ~6–15 minutes and move 2–7 m/s.

const KINDS := ["Clear", "Overcast", "Light showers", "Rain", "Heavy rain", "Storm"]
const BANDS := [0.0, 0.14, 0.30, 0.46, 0.62, 0.80]     # lower edge of each band
const MAX_CELLS := 16
# where weather may form away from the player: Europe and the Mediterranean (Stage 1.22: the North added, up to 63°N),
# in degrees (Stage 1.44: so the box follows the map's scale); near the player, cells form anywhere
var MAP_MIN := Vector2((-22.0 + 20.0) * World.DEG, -(64.67 - 36.0) * World.DEG)
var MAP_MAX := Vector2((13.0 + 20.0) * World.DEG, -(24.33 - 36.0) * World.DEG)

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
var base_override := -1.0   # developer tool: pins the background cover


func _ready() -> void:
	_rng.randomize()
	_base_phase = _rng.randf() * 100.0
	if not Loading.staged:
		load_data()


func load_data() -> void:
	# the world starts with weather already about: a few cells part-way through their lives, away from Lisbon
	for i in 3:
		var c := _spawn_random(false)
		c.age = _rng.randf_range(0.1, 0.6) * c.life


func _process(delta: float) -> void:
	_t += delta
	base = base_override if base_override >= 0.0 else clampf(0.13 + 0.11 * sin((_t + _base_phase) * 0.0045) + 0.06 * sin((_t + _base_phase) * 0.0117 + 1.3), 0.0, 0.29)
	for c in cells:
		c.age += delta
		c.pos += c.vel * delta
		# thunderstorms throw lightning; the stronger the cell, the more often
		var s := strength(c)
		if s > BANDS[5]:
			c.bolt_t -= delta
			if c.bolt_t <= 0.0:
				c.bolt_t = _rng.randf_range(2.0, 9.0) / (0.5 + (s - BANDS[5]) * 4.0)
				var a := _rng.randf() * TAU
				var r: float = sqrt(_rng.randf()) * float(c.radius) * 0.55
				lightning.emit(c.pos + Vector2(cos(a), sin(a)) * r, s)
	cells = cells.filter(func(c: Dictionary) -> bool: return c.age < c.life)
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = _rng.randf_range(140.0, 320.0)
		if cells.size() < MAX_CELLS:
			# often the new weather forms upwind of the player, so that it comes to them
			_spawn_random(_rng.randf() < 0.3)
	var target := intensity_at(focus)
	local = lerpf(local, target, 1.0 - exp(-delta * 0.8))
	local_kind = kind_index(local)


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
## and strengthen it with gusts. dir uses the ship-heading convention (the direction the wind blows toward).
func modify_wind(p: Vector2, dir: float, strength_in: float) -> Vector2:
	var out_dir := dir
	var out_s := strength_in
	for c in cells:
		var off: Vector2 = p - c.pos
		var d := off.length()
		var r: float = c.radius
		if d > r * 1.4:
			continue
		var k := strength(c) * (1.0 - smoothstep(0.15, 1.4, d / r))
		if k <= 0.0:
			continue
		var rad := off / maxf(d, 1.0)
		# counter-clockwise seen from above with north up (x east, z south): tangent = (rad.z, -rad.x)
		var v := Vector2(rad.y, -rad.x) - rad * 0.35
		var h := atan2(-v.x, -v.y)
		out_dir = out_dir + angle_difference(out_dir, h) * clampf(k * 1.3, 0.0, 0.9)
		out_s += k * 0.75
	var w := intensity_at(p)
	if w > BANDS[3]:
		# squally gusts in rain and storms
		var g := sin(_t * 0.9 + p.x * 0.01) * sin(_t * 0.37 + p.y * 0.013 + 2.0)
		out_s += g * (w - BANDS[3]) * 0.45
		out_dir += sin(_t * 0.23 + p.y * 0.002) * (w - BANDS[3]) * 0.35
	return Vector2(out_dir, maxf(0.25, out_s))


func _spawn_random(near_focus: bool) -> Dictionary:
	# most cells are showers or rain bands; about one in four grows into a thunderstorm
	var roll := _rng.randf()
	var peak := _rng.randf_range(0.34, 0.56) if roll < 0.42 else (_rng.randf_range(0.56, 0.79) if roll < 0.76 else _rng.randf_range(0.83, 1.0))
	var radius := _rng.randf_range(450.0, 1300.0) * lerpf(0.8, 1.2, peak)
	var drift := World.wind_base + _rng.randf_range(-0.6, 0.6)
	var speed := _rng.randf_range(2.5, 7.0)
	var vel := Vector2(-sin(drift), -cos(drift)) * speed
	var life := _rng.randf_range(360.0, 900.0)
	var pos: Vector2
	if near_focus:
		# upwind, so that it arrives some minutes into its life
		var lead := speed * life * _rng.randf_range(0.25, 0.45)
		pos = focus - vel.normalized() * lead + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * radius * 0.6
	else:
		pos = Vector2(_rng.randf_range(MAP_MIN.x, MAP_MAX.x), _rng.randf_range(MAP_MIN.y, MAP_MAX.y))
		if pos.distance_to(focus) < radius * 1.5:
			pos += (pos - focus).normalized() * radius * 2.0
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
