extends Node
## Global world state (autoload "World"): terrain heights, coast distance, waves, wind, ports,
## harbour collision shapes, ship types and game time.
## Coordinates: x = east, z = south (so -Z is north), 1 unit ~ 1 metre, sea level y = 0.

const DEG := 750.0  # world units per degree of longitude/latitude (tools/terrain/build_terrain.py K * SCALE)
# Waves (Stage 1.33). Six wave trains, one every 60 degrees, each a long swell and a shorter wind sea; the sea map
# (data/sea.dat, tools/terrain/build_sea.py) says which way the swell runs at each spot and how exposed it is, and
# the trains are blended to suit (cos^2 weights over six directions always sum to 1.5). The wind sea follows the
# wind where the player is (sea_wind). Each train is a second-order Stokes wave: sharper crests, flatter troughs.
# Everything here MUST match wave_fn() in shaders/ocean.gdshader.
const WAVE_DIRS := 6
const LONG_K := TAU / 105.0            # swell: 105 m crest to crest ...
const LONG_W := 0.765                  # ... travelling at deep-water speed (omega = sqrt(g k))
const SHORT_K := TAU / 44.0            # wind sea: 44 m
const SHORT_W := 1.18
const SHORE_K := TAU / 36.0
const SHORE_W := 1.15

var time := 0.0
var storm := 0.0                       # sea state where the player is: 0 = calm ... 1 = full storm (set from Weather)
var sea_wind := Vector2(0.0, 1.0)      # which way the wind sea runs (unit vector, x east, z south): the wind where the player is
var sea_w := 0                          # the sea map (data/sea.dat): size, cell and origin
var sea_h := 0
var sea_cell := 60.0
var sea_x0 := 0.0
var sea_z0 := 0.0
var sea_texture: ImageTexture          # RGBA float: swell direction x, z, exposure (for the ocean shader)
var _sea: Array = []                    # five PackedFloat32Arrays: swell x, swell z, exposure, current x, current z
var _wave_dir: Array = []               # the six wave-train directions
var heights := PackedFloat32Array()    # terrain height per cell
var coast := PackedFloat32Array()      # signed distance to coastline per cell (positive inland)
var tw := 0
var th := 0
var cell := 12.0
var x0 := 0.0
var z0 := 0.0
var height_texture: ImageTexture       # RG float: height, coast distance (for shaders)
var ports: Array = []
var ships: Dictionary = {}
var ship_classes: Dictionary = {}   # adventure / cargo / combat / courier (data/ship_classes.json)
var wind_base := 0.0
var obstacles: Array = []              # harbour structures: {c: Vector2, ax: Vector2, he: Vector2}
var _ob_grid: Dictionary = {}          # Stage 1.29: Vector2i bucket (OB_CELL m) -> the obstacles touching it
const OB_CELL := 120.0


func _ready() -> void:
	randomize()
	var t0 := Time.get_ticks_msec()
	wind_base = randf() * TAU
	_load_terrain()
	_load_sea()
	if OS.has_environment("TW_PROFILE"): print("PROFILE world terrain %d ms" % (Time.get_ticks_msec() - t0))
	ports = JSON.parse_string(FileAccess.get_file_as_string("res://data/ports.json"))
	ships = JSON.parse_string(FileAccess.get_file_as_string("res://data/ships.json"))
	ships.erase("_doc")
	ship_classes = JSON.parse_string(FileAccess.get_file_as_string("res://data/ship_classes.json"))


func _process(delta: float) -> void:
	time += delta


func _load_terrain() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/terrain.json"))
	tw = int(meta.width)
	th = int(meta.height)
	cell = float(meta.cell)
	x0 = float(meta.x0)
	z0 = float(meta.z0)
	# (Stage 1.32: the map comes in two files, northern rows then southern, so neither passes 25 MB)
	var bytes := FileAccess.get_file_as_bytes("res://data/terrain.dat")
	bytes.append_array(FileAccess.get_file_as_bytes("res://data/terrain_s.dat"))
	var img := Image.create_from_data(tw, th, false, Image.FORMAT_RGF, bytes)
	height_texture = ImageTexture.create_from_image(img)
	# split the interleaved (height, coast) pairs without a per-cell script loop (the map is 1.2 M cells):
	# the image's red channel is the height; shifting the bytes by one float makes the coast the red channel
	var hi := img.duplicate() as Image
	hi.convert(Image.FORMAT_RF)
	heights = hi.get_data().to_float32_array()
	var shifted := bytes.slice(4)
	shifted.append_array(PackedByteArray([0, 0, 0, 0]))
	var ci := Image.create_from_data(tw, th, false, Image.FORMAT_RGF, shifted)
	ci.convert(Image.FORMAT_RF)
	coast = ci.get_data().to_float32_array()


func _load_sea() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sea.json"))
	sea_w = int(meta.width)
	sea_h = int(meta.height)
	sea_cell = float(meta.cell)
	sea_x0 = float(meta.x0)
	sea_z0 = float(meta.z0)
	var bytes := FileAccess.get_file_as_bytes("res://data/sea.dat")
	var n := sea_w * sea_h * 4
	_sea.clear()
	for c in 5:
		_sea.append(bytes.slice(c * n, (c + 1) * n).to_float32_array())
	var img := Image.create_from_data(sea_w, sea_h, false, Image.FORMAT_RGBAF, bytes.slice(5 * n, 9 * n))
	sea_texture = ImageTexture.create_from_image(img)
	_wave_dir.clear()
	for i in WAVE_DIRS:
		var a := TAU * i / WAVE_DIRS
		_wave_dir.append(Vector2(cos(a), sin(a)))


## The sea map's rectangle for the shader: origin, size.
func sea_rect() -> Vector4:
	return Vector4(sea_x0, sea_z0, sea_w * sea_cell, sea_h * sea_cell)


func _sea_sample(c: int, x: float, z: float, outside: float) -> float:
	var fx := (x - sea_x0) / sea_cell
	var fz := (z - sea_z0) / sea_cell
	if fx < 0.0 or fz < 0.0 or fx >= sea_w - 1 or fz >= sea_h - 1:
		return outside
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * sea_w + ix
	var a: PackedFloat32Array = _sea[c]
	return lerpf(lerpf(a[i], a[i + 1], tx), lerpf(a[i + sea_w], a[i + sea_w + 1], tx), tz)


## Which way the swell runs here (x, y: unit vector, x east, z south) and how exposed the water is (z: 0 .. ~1.1).
func swell_at(x: float, z: float) -> Vector3:
	var d := Vector2(_sea_sample(0, x, z, 0.92), _sea_sample(1, x, z, 0.4))
	d = d.normalized() if d.length() > 0.01 else Vector2(0.92, 0.4)
	return Vector3(d.x, d.y, _sea_sample(2, x, z, 1.0))


## The surface current here, world units per second (x east, z south; the HUD's knots are half).
func current_at(x: float, z: float) -> Vector2:
	return Vector2(_sea_sample(3, x, z, 0.0), _sea_sample(4, x, z, 0.0))


## Swell and wind-sea amplitudes here (metres), as used by wave_height().
func wave_amplitudes(x: float, z: float) -> Vector2:
	var d := coast_distance(x, z)
	var e := _sea_sample(2, x, z, 1.0)
	return Vector2(e * (0.42 + 2.0 * storm) * smoothstep(0.0, 60.0, d), (0.10 + 1.25 * storm) * clampf(e * 1.4, 0.25, 1.0) * smoothstep(0.0, 40.0, d))


func terrain_rect() -> Vector4:
	return Vector4(x0, z0, tw * cell, th * cell)


func _sample(arr: PackedFloat32Array, x: float, z: float, outside: float) -> float:
	var fx := (x - x0) / cell
	var fz := (z - z0) / cell
	if fx < 0.0 or fz < 0.0 or fx >= tw - 1 or fz >= th - 1:
		return outside
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * tw + ix
	return lerpf(lerpf(arr[i], arr[i + 1], tx), lerpf(arr[i + tw], arr[i + tw + 1], tx), tz)


## Terrain height at a world position (bilinear). Off-map returns open sea.
func height_at(x: float, z: float) -> float:
	return _sample(heights, x, z, -20.0)


## Distance from the coastline in metres: positive at sea, negative inland.
func coast_distance(x: float, z: float) -> float:
	return -_sample(coast, x, z, -3000.0)


## True where a ship cannot go: shallows/land or a harbour structure.
func is_blocked(x: float, z: float) -> bool:
	if height_at(x, z) > -1.2:
		return true
	var p := Vector2(x, z)
	for o in _ob_grid.get(Vector2i(floori(x / OB_CELL), floori(z / OB_CELL)), []):
		var d: Vector2 = p - o.c
		var ax: Vector2 = o.ax
		if absf(d.dot(ax)) <= o.he.x and absf(d.dot(Vector2(-ax.y, ax.x))) <= o.he.y:
			return true
	return false


## True where a harbour structure stands (the obstacles only, not the shallows).
func obstacle_at(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for o in _ob_grid.get(Vector2i(floori(x / OB_CELL), floori(z / OB_CELL)), []):
		var d: Vector2 = p - o.c
		var ax: Vector2 = o.ax
		if absf(d.dot(ax)) <= o.he.x and absf(d.dot(Vector2(-ax.y, ax.x))) <= o.he.y:
			return true
	return false


## Register an oriented rectangle (centre, axis direction, half extents along axis / across).
func add_obstacle(center: Vector2, axis: Vector2, half_along: float, half_across: float) -> void:
	var o := {"c": center, "ax": axis.normalized(), "he": Vector2(half_along, half_across)}
	obstacles.append(o)
	var r := Vector2(half_along, half_across).length()
	for i in range(floori((center.x - r) / OB_CELL), floori((center.x + r) / OB_CELL) + 1):
		for j in range(floori((center.y - r) / OB_CELL), floori((center.y + r) / OB_CELL) + 1):
			var k := Vector2i(i, j)
			if not _ob_grid.has(k): _ob_grid[k] = []
			_ob_grid[k].append(o)


## Sample points around a hull footprint (heading convention: forward = (-sin h, -cos h)).
static func hull_points(pos: Vector2, heading: float, length: float, beam: float) -> Array:
	var f := Vector2(-sin(heading), -cos(heading))
	var r := Vector2(-f.y, f.x)
	var pts := []
	for k: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
		pts.append(pos + f * length * k)
	for k: float in [-0.3, 0.0, 0.3]:
		for s: float in [-0.5, 0.5]:
			pts.append(pos + f * length * k + r * beam * s)
	return pts


func hull_blocked(pos: Vector2, heading: float, length: float, beam: float) -> bool:
	for p in hull_points(pos, heading, length, beam):
		if is_blocked(p.x, p.y):
			return true
	return false


## Wave height: swell and wind sea offshore (sized by the sea map and the storm), breaking waves toward the coast.
## Matches ocean.gdshader.
func wave_height(x: float, z: float, t: float = -1.0) -> float:
	if t < 0.0:
		t = time
	var d := coast_distance(x, z)
	var sea := Vector2(_sea_sample(0, x, z, 0.92), _sea_sample(1, x, z, 0.4))
	sea = sea.normalized() if sea.length() > 0.01 else Vector2(0.92, 0.4)
	var amps := wave_amplitudes(x, z)
	var h := 0.0
	for i in WAVE_DIRS:
		var dir: Vector2 = _wave_dir[i]
		var wl := maxf(0.0, dir.dot(sea))
		var ws := maxf(0.0, dir.dot(sea_wind))
		var ph := dir.x * x + dir.y * z
		if wl > 0.0:
			var f := LONG_K * ph - LONG_W * t + i * 1.7
			h += wl * wl / 1.5 * amps.x * (cos(f) + 0.5 * LONG_K * amps.x * cos(2.0 * f))
		if ws > 0.0:
			var g := SHORT_K * ph - SHORT_W * t + i * 2.9
			h += ws * ws / 1.5 * amps.y * (cos(g) + 0.5 * SHORT_K * amps.y * cos(2.0 * g))
	var amp := 0.6 * (1.0 + storm) * smoothstep(380.0, 140.0, d) * smoothstep(6.0, 45.0, d) * (0.65 + 0.35 * sin(x * 0.011 + z * 0.007))
	h += amp * sin(d * SHORE_K + t * SHORE_W)
	return h


## Wind at a position: x = direction the wind blows TOWARD (ship-heading convention), y = strength.
## NE trade winds dominate south-west of Madeira.
func wind_at(x: float, z: float) -> Vector2:
	var lat := 36.0 - z / DEG
	var lon := x / DEG - 20.0
	var drift := wind_base + sin(time * 0.011) * 0.9 + sin(time * 0.0037 + 2.0) * 0.6
	var dir := drift
	var strength := 0.9 + 0.2 * sin(time * 0.02 + 1.0) + storm * 0.5
	if lon < -6.0 and lat < 33.0:
		var k := minf(1.0, (33.0 - lat) / 2.5)
		var trade := 0.75 * PI + sin(time * 0.01) * 0.4
		dir = drift + angle_difference(drift, trade) * k
		strength += 0.15 * k
	# Stage 1.32: the meltemi (etesian winds) of the Aegean, fresh from the north much of the sailing season
	if lon > 22.0 and lon < 28.8 and lat > 35.0 and lat < 41.0:
		var km := minf(1.0, minf(minf(lon - 22.0, 28.8 - lon), minf(lat - 35.0, 41.0 - lat)) / 0.8) * (0.55 + 0.35 * sin(time * 0.006))
		var meltemi := PI - 0.15 + sin(time * 0.013) * 0.25        # blowing toward the south (a little west of it)
		dir = dir + angle_difference(dir, meltemi) * km
		strength += 0.2 * km
	return Weather.modify_wind(Vector2(x, z), dir, strength - storm * 0.5)


static func bearing_deg(angle: float) -> float:
	return fposmod(rad_to_deg(-angle), 360.0)


static func compass_name(deg: float) -> String:
	var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	return names[int(round(deg / 45.0)) % 8]


func longitude(x: float) -> float:
	return x / DEG - 20.0


func latitude(z: float) -> float:
	return 36.0 - z / DEG


## "Adventure", "Cargo", ... for a ship type.
func ship_class_name(id: String) -> String:
	var c: String = ships.get(id, {}).get("class", "adventure")
	return ship_classes.get(c, {}).get("name", c.capitalize())


## One line of a ship type's numbers, for menus.
func ship_summary(id: String) -> String:
	var st: Dictionary = ships[id]
	var sail := ("Speed %.1f kn" % (float(st.speed) * 0.5)) if float(st.speed) > 0.0 else "No sail"
	var era := ("   ·   an older design (%s)" % st.era) if st.has("era") else ""
	return "%s  ·  %s%s\nDurability %d   Hold %d   Guns %d   %s%s\nCrew %d–%d   Price %s" % [st.name, ship_class_name(id), era,
		int(st.hull_hp), int(st.cargo), int(st.cannons), sail,
		("   Oars %.1f kn" % (float(st.oar_speed) * 0.5)) if float(st.oar_speed) > 0 else "", int(st.crew_min), int(st.crew_max),
		"free" if int(st.price) == 0 else "%d ducats" % int(st.price)]


func port_by_id(id: String) -> Dictionary:
	for p in ports:
		if p.id == id:
			return p
	return {}


## Find a clear berth for a hull of the given size: beside the pier where there is one, else just off the quay.
## Returns {pos, heading}.
func find_berth(port: Dictionary, length: float, beam: float) -> Dictionary:
	var out := Vector2(port.out[0], port.out[1])
	var side := Vector2(-out.y, out.x) * float(port.berth_side)
	var heading := atan2(-out.x, -out.y)
	if port.get("no_pier", false):
		# no pier: lie in the open water off the quay front, bow to seaward
		var front := Vector2(port.pier_end[0], port.pier_end[1])
		var across := Vector2(-out.y, out.x)
		for step in 50:
			for lateral: float in [0.0, 8.0, -8.0, 16.0, -16.0]:
				var q := front + out * (length * 0.5 + 5.0 + step * 3.0) + across * lateral
				if not hull_blocked(q, heading, length + 2.0, beam + 1.0):
					return {"pos": q, "heading": heading}
	var base := Vector2(port.pier_end[0], port.pier_end[1]) - out * length * 0.35
	for step in 40:
		for lateral: float in [0.0, 3.0, 6.0, 10.0]:
			var p := base + out * step * 3.0 + side * (3.6 + beam * 0.5 + 1.5 + lateral)
			if not hull_blocked(p, heading, length + 2.0, beam + 1.0):
				return {"pos": p, "heading": heading}
	return {"pos": base + out * 60.0, "heading": heading}
