extends Node
## Global world state (autoload "World"): terrain heights, coast distance, waves, wind, ports,
## harbour collision shapes, ship types and game time.
## Coordinates: x = east, z = south (so -Z is north), 1 unit ~ 1 metre, sea level y = 0.

const DEG := 1500.0  # world units per degree of longitude/latitude (tools/terrain/build_terrain.py K * SCALE; Stage 1.44: was 750)
# Waves (Stage 1.33). Six wave trains, one every 60 degrees, each a long swell and a shorter wind sea; the sea map
# (data/sea.dat, tools/terrain/build_sea.py) says which way the swell runs at each spot and how exposed it is, and
# the trains are blended to suit (cos^2 weights over six directions always sum to 1.5). The wind sea follows the
# wind where the player is (sea_wind). Each train is a second-order Stokes wave: sharper crests, flatter troughs.
# Everything here MUST match wave_fn() in shaders/ocean.gdshader.
# Stage 2.27: every train has a length of its own, so the seas come in sets (they were all 105 m and all 44 m). MUST match shaders/waves.gdshaderinc
const LONG_L: Array[float] = [105.0, 91.0, 120.0, 98.0, 113.0, 127.0]          # swell: metres crest to crest ...
const SHORT_L: Array[float] = [44.0, 38.0, 50.0, 41.0, 47.0, 53.0]             # ... and wind sea; each at deep-water speed (omega = sqrt(g k))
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
# Terrain (Stage 1.34, data format 2 -- tools/terrain/build_terrain.py): a 15 m grid stored only in 64 x 64 tiles along
# the coasts, and a 60 m grid over the whole map that stands in everywhere else (the open sea and the far inland).
# Two channels per cell: height and signed coast distance (positive inland).
const TILE := 64
const TILE_CELLS := TILE * TILE
var tw := 0                             # the map in 15 m cells
var th := 0
var cell := 15.0
var x0 := 0.0
var z0 := 0.0
var map_cell := 30.0                    # world_map.png: metres per pixel
var ice_mask_cell := 0.0                # Stage 1.66: ice_mask.png's metres per pixel (0: none)
var ice_mask_tex: Texture2D
var _ice_img: Image
var _tiles_w := 0
var _tiles_h := 0
var _tidx := PackedInt32Array()         # tile -> index into _fine, or -1 (coarse)
var _fine := PackedByteArray()          # fine tiles one after another, (height, coast) pairs, row-major within a tile:
                                        # Stage 1.67 kept as on disk, float16 (2 bytes a value, read by decode_half) --
                                        # half the memory of float32, now that every coast has its fine tiles
var _cs := 4                            # fine cells per coarse cell (terrain.json "coarse"; Stage 1.44: 8, i.e. 120 m)
var _cw := 0                            # the coarse grid: points every _cs cells, (height, coast) pairs
var _ch := 0
var _coarse := PackedFloat32Array()
var height_texture: ImageTexture        # RG float: height, coast distance round the camera (for the ocean shader)
var height_window_rect := Vector4(0, 0, 1, 1)   # what height_texture covers: x, z, width, depth (m)
const WINDOW_TILES := 16                # height_texture is 16 x 16 tiles (15.4 km) ...
const WINDOW_SHIFT := 3500.0            # ... rebuilt when the camera is this far from its centre
# Stage 1.51: the world wraps round. When the terrain spans the whole globe (360 degrees; its last few cells past the
# seam repeat the first), every lookup takes x modulo wrap_w; the player is moved back by wrap_w on crossing the seam
# (main.gd _wrap_player), so everything else always stays in [x0, x0 + wrap_w).
var wrap_w := 0.0                       # metres round the world (0 = the map does not wrap)
var _wrap_cells := 0                    # ...in 15 m cells
var _sea_wrap := 0                      # ...in sea-map cells
var ports: Array = []
var ships: Dictionary = {}
var ship_classes: Dictionary = {}   # adventure / cargo / combat / courier (data/ship_classes.json)
var wind_base := 0.0
var obstacles: Array = []              # harbour structures: {c: Vector2, ax: Vector2, he: Vector2}
var _ob_grid: Dictionary = {}          # Stage 1.29: Vector2i bucket (OB_CELL m) -> the obstacles touching it
var obstacle_tag := ""                 # Stage 1.54: the port whose harbour is being laid (see remove_obstacles)
var harbours_laid := false              # Stage 1.71: every port's harbour is laid out (Towns.lay_harbours): once a session
var berth_hook := Callable()           # Stage 1.54: Towns.ensure_town -- a port's town is built before a berth is found there
const OB_CELL := 120.0


func _ready() -> void:
	randomize()
	wind_base = randf() * TAU
	if Loading.staged:
		return                           # (Stage 1.71: read behind the loading screen, a piece at a time)
	var t0 := Time.get_ticks_msec()
	Loading.run_now(load_steps())
	if OS.has_environment("TW_PROFILE"): print("PROFILE world terrain %d ms" % (Time.get_ticks_msec() - t0))


func load_steps() -> Array:
	return [["Sounding the coasts…", 2.0, _load_terrain], ["Drawing the shores…", 6.0, _load_tiles],
		["Reading the winds and currents…", 3.0, _load_sea], ["Listing ports and ships…", 0.5, _load_lists]]


func _load_lists() -> void:
	ports = JSON.parse_string(FileAccess.get_file_as_string("res://data/ports.json"))
	ships = JSON.parse_string(FileAccess.get_file_as_string("res://data/ships.json"))
	ships.erase("_doc")
	ship_classes = JSON.parse_string(FileAccess.get_file_as_string("res://data/ship_classes.json"))
	_lay_shelves()
	update_height_window(Vector2(x0 + tw * cell * 0.5, z0 + th * cell * 0.5), true)


# ------------------------------------------------------------------ level ground for the towns (Stage 2.29)
## The world is drawn small, and its islands steep: at some sixty ports -- the Aegean, Hawaii, the Moluccas, the Antilles -- the height map
## has a mountainside where the town was, though every one of these towns stood on a strip of level ground by the shore with the heights
## behind it (that is why it was there). Where most of a town's ground is too steep to build on, it is eased down to such a strip, rising
## gently inland, and the hill takes up again behind. The waterline shifts by a few metres at most, and nothing at sea does. Towns that did climb a hill are
## left to climb it.
const HILL_TOWNS := ["lisbon", "porto"]
const SHELF := {"capital": 150.0, "port": 105.0, "village": 62.0}
const SHELF_RISE := 0.085              # metres up for each metre inland
var shelves := {}                      # port -> [middle, radius]


func _lay_shelves() -> void:
	shelves.clear()
	for p in ports:
		if p.id == "lisbon": continue          # (its ground is graded street by street: scripts/sea_town.gd)
		var town := Vector2(p.town[0], p.town[1])
		var out := (Vector2(p.dock[0], p.dock[1]) - town).normalized()
		var shore := town
		for k in 200:
			var q := town + out * k * 2.0
			if height_at(q.x, q.y) < 0.3:
				shore = q
				break
		var r: float = SHELF.get(p.get("kind", "capital" if p.big else "port"), 105.0)
		var c := shore - out * r * 0.45
		var land := 0
		var steep := 0
		for j in range(-6, 7):
			for i in range(-6, 7):
				var q := c + Vector2(i, j) * r / 6.0
				if q.distance_to(c) > r or coast_distance(q.x, q.y) > -8.0: continue
				land += 1
				var g := Vector2(height_at(q.x + 7, q.y) - height_at(q.x - 7, q.y), height_at(q.x, q.y + 7) - height_at(q.x, q.y - 7)) / 14.0
				if g.length() > 0.2: steep += 1
		if land > 0 and not p.id in HILL_TOWNS and float(steep) / land > 0.35:
			_ease(c, r)
			shelves[p.id] = [c, r]
		if _steep_strand(shore, 130.0): _ease(shore, 0.0, 130.0, town)


## Does the land rise from the water's edge higher than a quay stands?
func _steep_strand(c: Vector2, r: float) -> bool:
	for j in range(-8, 9):
		for i in range(-8, 9):
			var q := c + Vector2(i, j) * r / 8.0
			var d := -coast_distance(q.x, q.y)
			if d > 1.0 and d < 11.0 and height_at(q.x, q.y) > 1.75: return true
	return false


## Level ground of radius r round c; or with `strand` only the water's edge that far along: no higher there than a quay's deck, which a
## steep shore would otherwise stand up through.
func _ease(c: Vector2, r: float, strand := 0.0, dry := Vector2.INF) -> void:
	var far := r * 2.0 + strand
	for iz in range(floori((c.y - far - z0) / cell), ceili((c.y + far - z0) / cell) + 1):
		for ix in range(floori((c.x - far - x0) / cell), ceili((c.x + far - x0) / cell) + 1):
			var d := Vector2(x0 + ix * cell, z0 + iz * cell).distance_to(c)
			if d >= far or iz < 0 or iz >= th: continue
			var jx := posmod(ix, _wrap_cells) if _wrap_cells > 0 else clampi(ix, 0, tw - 1)
			var t := _tidx[(iz >> 6) * _tiles_w + (jx >> 6)]
			if t < 0: continue
			var k := (((t << 12) + ((iz & 63) << 6) + (jx & 63)) * 2) * 2
			var h := _fine.decode_half(k)
			if h < 0.35: continue
			var inland := maxf(0.0, _fine.decode_half(k + 2))
			if strand > 0.0:
				# (the town's own spot, where it lies right on the water, stays as dry as the deck allows)
				var by_town := Vector2(x0 + ix * cell, z0 + iz * cell).distance_to(dry) < cell * 1.5
				if inland < 18.0: _fine.encode_half(k, minf(h, 1.5 if by_town else clampf(0.4 + inland * 0.13, 0.4, 1.5)))
				continue
			if h < 2.0: continue
			var level := maxf(2.4, 1.6 + SHELF_RISE * inland * (1.0 + 0.25 * sin(ix * 0.9 + iz * 0.5) * cos(iz * 0.7 - ix * 0.3)))
			if h > level: _fine.encode_half(k, lerpf(level, h, smoothstep(r, far, d)))


func _process(delta: float) -> void:
	time += delta


func _load_terrain() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/terrain.json"))
	tw = int(meta.width)
	th = int(meta.height)
	cell = float(meta.cell)
	x0 = float(meta.x0)
	z0 = float(meta.z0)
	map_cell = float(meta.get("map_cell", cell))
	# Stage 1.66: the Arctic's ice and glaciers (white on the terrain; no trees)
	ice_mask_cell = float(meta.get("ice_mask_cell", 0.0))
	if ice_mask_cell > 0.0 and ResourceLoader.exists("res://assets/textures/ice_mask.png"):
		ice_mask_tex = load("res://assets/textures/ice_mask.png")
		_ice_img = ice_mask_tex.get_image()
		if _ice_img.is_compressed():
			_ice_img.decompress()
	_tiles_w = int(meta.tiles_w)
	_tiles_h = int(meta.tiles_h)
	_tidx = PackedInt32Array(meta.tiles)
	_cw = int(meta.coarse_width)
	_ch = int(meta.coarse_height)
	_cs = int(meta.get("coarse", 4))
	# float16 on disk; Image converts to float32 natively (a per-cell script loop would take seconds)
	var cimg := Image.create_from_data(_cw, _ch, false, Image.FORMAT_RGH, read_parts(meta.get("coarse_files", ["terrain_c.dat"])))
	cimg.convert(Image.FORMAT_RGF)
	_coarse = cimg.get_data().to_float32_array()
	_fine = PackedByteArray()
	_tile_files = meta.tile_files
	_tiles_read = 0


var _tile_files: Array = []
var _tiles_read := 0


## The fine tiles, a file at a time; returns the share read.
func _load_tiles() -> float:
	if _tiles_read < _tile_files.size():
		_fine.append_array(FileAccess.get_file_as_bytes("res://data/" + str(_tile_files[_tiles_read])))
		_tiles_read += 1
		return 0.99 * _tiles_read / _tile_files.size()
	wrap_w = 0.0
	_wrap_cells = 0
	if tw * cell >= 360.0 * DEG - 0.5:
		wrap_w = 360.0 * DEG
		_wrap_cells = int(round(wrap_w / cell))
	height_texture = null
	update_height_window(Vector2(x0 + tw * cell * 0.5, z0 + th * cell * 0.5), true)
	return 1.0


## Stage 1.51: x brought into the map's one turn of the globe, [x0, x0 + wrap_w).
func wrap_x(x: float) -> float:
	return x0 + fposmod(x - x0, wrap_w) if wrap_w > 0.0 else x


## The shortest way east (+) or west (-) from one x to another, round the seam if that is nearer.
func wrap_dx(dx: float) -> float:
	return wrapf(dx, -wrap_w * 0.5, wrap_w * 0.5) if wrap_w > 0.0 else dx


## The coarse grid interpolated at coarse coordinates (cx, cz); ch 0 = height, 1 = coast distance.
func _coarse_at(cx: float, cz: float, ch: int) -> float:
	var j := clampi(int(cz), 0, _ch - 2)
	var tz := cz - j
	var r := _cw * 2
	if _wrap_cells > 0:
		var pc := _wrap_cells / _cs
		var fi := floorf(cx)
		var tx0 := cx - fi
		var i0 := posmod(int(fi), pc)
		var i1 := (i0 + 1) % pc
		var k0 := (j * _cw + i0) * 2 + ch
		var k1 := (j * _cw + i1) * 2 + ch
		return lerpf(lerpf(_coarse[k0], _coarse[k1], tx0), lerpf(_coarse[k0 + r], _coarse[k1 + r], tx0), tz)
	var i := clampi(int(cx), 0, _cw - 2)
	var tx := cx - i
	var k := (j * _cw + i) * 2 + ch
	return lerpf(lerpf(_coarse[k], _coarse[k + 2], tx), lerpf(_coarse[k + r], _coarse[k + r + 2], tx), tz)


## One 15 m cell's value (from its fine tile, or interpolated from the coarse grid).
func _cellv(ix: int, iz: int, ch: int) -> float:
	ix = posmod(ix, _wrap_cells) if _wrap_cells > 0 else clampi(ix, 0, tw - 1)
	iz = clampi(iz, 0, th - 1)
	var t := _tidx[(iz >> 6) * _tiles_w + (ix >> 6)]
	if t >= 0:
		return _fine.decode_half((((t << 12) + ((iz & 63) << 6) + (ix & 63)) * 2 + ch) * 2)
	return _coarse_at(float(ix) / _cs, float(iz) / _cs, ch)


## Terrain height of one 15 m cell (scripts/terrain.gd builds its meshes from these).
func cell_height(ix: int, iz: int) -> float:
	return _cellv(ix, iz, 0)


## Rebuild height_texture round `p` if it has moved far enough from the current window's centre (or `force`).
## Returns true when it was rebuilt (the ocean shader then needs the new height_window_rect).
func update_height_window(p: Vector2, force := false) -> bool:
	var c := Vector2(height_window_rect.x + height_window_rect.z * 0.5, height_window_rect.y + height_window_rect.w * 0.5)
	if not force and height_texture != null and p.distance_to(c) < WINDOW_SHIFT:
		return false
	var n := WINDOW_TILES * TILE
	var t0x := int(floor((p.x - x0) / cell / TILE)) - WINDOW_TILES / 2
	var t0z := int(floor((p.y - z0) / cell / TILE)) - WINDOW_TILES / 2
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGF)
	img.fill(Color(-20.0, -3000.0, 0.0))
	# Stage 1.51: the window's columns may run across the seam -- then it is filled in two runs, each from its own
	# stretch of the map
	var c0 := t0x * TILE
	if _wrap_cells > 0:
		var s := posmod(c0, _wrap_cells)
		var first := mini(n, _wrap_cells - s)
		_fill_window(img, s, 0, first, t0z)
		if first < n:
			_fill_window(img, 0, first, n - first, t0z)
	else:
		_fill_window(img, c0, 0, n, t0z)
	height_window_rect = Vector4(x0 + t0x * TILE * cell, z0 + t0z * TILE * cell, n * cell, n * cell)
	if height_texture == null:
		height_texture = ImageTexture.create_from_image(img)
	else:
		height_texture.update(img)
	return true


## Copy map columns [sc, sc + count) into the window image from column dc on (the window's rows start at tile row t0z):
## the coarse layer first (a block of the coarse grid, resized up _cs times), then the fine tiles over it.
func _fill_window(img: Image, sc: int, dc: int, count: int, t0z: int) -> void:
	var n := img.get_height()
	var r0 := t0z * TILE                                   # first cell row
	# coarse: points ci0 .. ci1 cover columns sc .. sc + count
	var ci0 := floori(float(sc) / _cs)
	var ci1 := ceili(float(sc + count) / _cs) + 1
	var cj0 := floori(float(r0) / _cs)
	var cj1 := ceili(float(r0 + n) / _cs) + 1
	var a0 := clampi(ci0, 0, _cw - 1)
	var a1 := clampi(ci1, 0, _cw)
	var b0 := clampi(cj0, 0, _ch - 1)
	var b1 := clampi(cj1, 0, _ch)
	if a1 - a0 > 1 and b1 - b0 > 1:
		var block := PackedFloat32Array()
		for j in range(b0, b1):
			block.append_array(_coarse.slice((j * _cw + a0) * 2, (j * _cw + a1) * 2))
		var cimg := Image.create_from_data(a1 - a0, b1 - b0, false, Image.FORMAT_RGF, block.to_byte_array())
		cimg.resize((a1 - a0) * _cs, (b1 - b0) * _cs, Image.INTERPOLATE_BILINEAR)
		# resized pixel (u, v) is cell (a0 * _cs + u, b0 * _cs + v); blit where that meets the window's columns and rows
		var lo := maxi(sc, a0 * _cs)
		var hi := mini(sc + count, a1 * _cs)
		var lr := maxi(r0, b0 * _cs)
		var hr := mini(r0 + n, b1 * _cs)
		if hi > lo and hr > lr:
			img.blit_rect(cimg, Rect2i(lo - a0 * _cs, lr - b0 * _cs, hi - lo, hr - lr), Vector2i(dc + lo - sc, lr - r0))
	# fine tiles
	var gx0 := sc >> 6
	var gx1 := (sc + count - 1) >> 6
	for tz in WINDOW_TILES:
		var gz := t0z + tz
		if gz < 0 or gz >= _tiles_h: continue
		for gx in range(gx0, gx1 + 1):
			if gx < 0 or gx >= _tiles_w: continue
			var t := _tidx[gz * _tiles_w + gx]
			if t < 0: continue
			var col0 := maxi(gx * TILE, sc)
			var col1 := mini(gx * TILE + TILE, sc + count)
			if col1 <= col0: continue
			var timg := Image.create_from_data(TILE, TILE, false, Image.FORMAT_RGH, _fine.slice(t * TILE_CELLS * 4, (t + 1) * TILE_CELLS * 4))
			timg.convert(Image.FORMAT_RGF)
			img.blit_rect(timg, Rect2i(col0 - gx * TILE, 0, col1 - col0, TILE), Vector2i(dc + col0 - sc, tz * TILE))


## Stage 1.44: a data file written in parts (tools/terrain/parts.py), joined in order: the names come from its JSON.
static func read_parts(names: Array) -> PackedByteArray:
	if names.size() == 1:
		return FileAccess.get_file_as_bytes("res://data/" + str(names[0]))
	var out := PackedByteArray()
	for nm in names:
		out.append_array(FileAccess.get_file_as_bytes("res://data/" + str(nm)))
	return out


func _load_sea() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sea.json"))
	sea_w = int(meta.width)
	sea_h = int(meta.height)
	sea_cell = float(meta.cell)
	sea_x0 = float(meta.x0)
	sea_z0 = float(meta.z0)
	# Stage 1.34: float16 on disk (converted natively through Image), the texture's channels in their own file
	var bytes := read_parts(meta.get("sea_files", ["sea.dat"]))
	var n := sea_w * sea_h * 2
	_sea.clear()
	for c in 5:
		var ch := Image.create_from_data(sea_w, sea_h, false, Image.FORMAT_RH, bytes.slice(c * n, (c + 1) * n))
		ch.convert(Image.FORMAT_RF)
		_sea.append(ch.get_data().to_float32_array())
	_sea_wrap = int(round(wrap_w / sea_cell)) if wrap_w > 0.0 else 0
	var img := Image.create_from_data(sea_w, sea_h, false, Image.FORMAT_RGBAH, read_parts(meta.get("tex_files", ["sea_tex.dat"])))
	sea_texture = ImageTexture.create_from_image(img)


## The sea map's rectangle for the shader: origin, size.
func sea_rect() -> Vector4:
	return Vector4(sea_x0, sea_z0, sea_w * sea_cell, sea_h * sea_cell)


func _sea_sample(c: int, x: float, z: float, outside: float) -> float:
	var fx := (x - sea_x0) / sea_cell
	var fz := (z - sea_z0) / sea_cell
	if _sea_wrap > 0:
		fx = fposmod(fx, _sea_wrap)
		if fz < 0.0 or fz >= sea_h - 1:
			return outside
	elif fx < 0.0 or fz < 0.0 or fx >= sea_w - 1 or fz >= sea_h - 1:
		return outside
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * sea_w + ix
	var i1 := i + 1
	if _sea_wrap > 0 and ix + 1 >= _sea_wrap:
		i1 = iz * sea_w                 # (Stage 1.51: round the seam)
	var a: PackedFloat32Array = _sea[c]
	return lerpf(lerpf(a[i], a[i1], tx), lerpf(a[i + sea_w], a[i1 + sea_w], tx), tz)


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


## Bilinear sample of channel ch (0 height, 1 coast distance) at a world position. Must match sample() in
## tools/terrain/build_terrain.py (the routing grid and the ports are worked out there with the same numbers).
func _sample(ch: int, x: float, z: float, outside: float) -> float:
	var fx := (x - x0) / cell
	var fz := (z - z0) / cell
	if _wrap_cells > 0:
		fx = fposmod(fx, _wrap_cells)
		if fz < 0.0 or fz >= th - 1:
			return outside
	elif fx < 0.0 or fz < 0.0 or fx >= tw - 1 or fz >= th - 1:
		return outside
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	if (ix & 63) != 63 and (iz & 63) != 63 and (_wrap_cells == 0 or ix < _wrap_cells - 1):
		# all four cells in one tile (63 times in 64): one lookup
		var t := _tidx[(iz >> 6) * _tiles_w + (ix >> 6)]
		if t < 0:
			return _coarse_at(fx / _cs, fz / _cs, ch)     # bilinear of the coarse grid is exact here
		var k := (((t << 12) + ((iz & 63) << 6) + (ix & 63)) * 2 + ch) * 2         # byte offset (float16 values)
		return lerpf(lerpf(_fine.decode_half(k), _fine.decode_half(k + 4), tx), lerpf(_fine.decode_half(k + 256), _fine.decode_half(k + 260), tx), tz)
	return lerpf(lerpf(_cellv(ix, iz, ch), _cellv(ix + 1, iz, ch), tx), lerpf(_cellv(ix, iz + 1, ch), _cellv(ix + 1, iz + 1, ch), tx), tz)


## Terrain height at a world position (bilinear). Off-map returns open sea.
func height_at(x: float, z: float) -> float:
	return _sample(0, x, z, -20.0)


## Distance from the coastline in metres: positive at sea, negative inland.
func coast_distance(x: float, z: float) -> float:
	return -_sample(1, x, z, -3000.0)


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
	var o := {"c": center, "ax": axis.normalized(), "he": Vector2(half_along, half_across), "tag": obstacle_tag}
	obstacles.append(o)
	var r := Vector2(half_along, half_across).length()
	for i in range(floori((center.x - r) / OB_CELL), floori((center.x + r) / OB_CELL) + 1):
		for j in range(floori((center.y - r) / OB_CELL), floori((center.y + r) / OB_CELL) + 1):
			var k := Vector2i(i, j)
			if not _ob_grid.has(k): _ob_grid[k] = []
			_ob_grid[k].append(o)


## Take away a port's harbour obstacles (Stage 1.54: before its town is built again, which lays them afresh).
func remove_obstacles(tag: String) -> void:
	if tag == "":
		return
	obstacles = obstacles.filter(func(o): return o.tag != tag)
	for k in _ob_grid.keys():
		var arr: Array = _ob_grid[k]
		for i in range(arr.size() - 1, -1, -1):
			if arr[i].tag == tag: arr.remove_at(i)
		if arr.is_empty(): _ob_grid.erase(k)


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
	# (the points of hull_points(), without making a list of them: this is asked for every ship under way, every frame)
	var fx := -sin(heading) * length
	var fz := -cos(heading) * length
	var rx := -fz / length * beam * 0.5
	var rz := fx / length * beam * 0.5
	for k: float in [0.5, -0.5, 0.25, -0.25, 0.0]:
		if is_blocked(pos.x + fx * k, pos.y + fz * k): return true
	for k: float in [0.3, -0.3, 0.0]:
		if is_blocked(pos.x + fx * k + rx, pos.y + fz * k + rz) or is_blocked(pos.x + fx * k - rx, pos.y + fz * k - rz): return true
	return false


## Wave height: swell and wind sea offshore (sized by the sea map and the storm), breaking waves toward the coast.
## Matches shaders/waves.gdshaderinc.
func wave_height(x: float, z: float, t: float = -1.0) -> float:
	var d := coast_distance(x, z)
	_trains_at(x, z, d, time if t < 0.0 else t)
	return _wave(x, z) + (_shore_wave(x, z, d) if d < 380.0 else 0.0)


## Stage 2.27: the sea under a whole hull at once: amidships, at bow and stern (`a` metres ahead and astern) and to port and starboard (`b` metres). What
## waves run here is looked up once for the five.
func hull_heights(x: float, z: float, fx: float, fz: float, a: float, b: float) -> PackedFloat32Array:
	var d := coast_distance(x, z)
	_trains_at(x, z, d, time)
	var out := PackedFloat32Array()
	out.resize(5)
	out[0] = _wave(x, z)
	out[1] = _wave(x + fx * a, z + fz * a)
	out[2] = _wave(x - fx * a, z - fz * a)
	out[3] = _wave(x + fz * b, z - fx * b)                 # (port: Ship.left())
	out[4] = _wave(x - fz * b, z + fx * b)
	if d < 380.0 + a:
		for i in 5:
			var px: float = x + [0.0, fx * a, -fx * a, fz * b, -fz * b][i]
			var pz: float = z + [0.0, fz * a, -fz * a, -fx * b, fx * b][i]
			var e := coast_distance(px, pz)
			if e < 380.0: out[i] += _shore_wave(px, pz, e)
	return out


var _tr := PackedFloat64Array()          # the trains running at the place last asked for: k x, k z, phase, amplitude, share of the second harmonic
var _tr_n := 0
var _tr_t := -1.0                         # the time _ph is for
var _ph := PackedFloat64Array()           # their phases at x = z = 0: swell, wind sea
var _kx := PackedFloat64Array()
var _kz := PackedFloat64Array()
var _om := PackedFloat64Array()
var _short := PackedFloat64Array()        # the wind sea's share of each direction, for _short_w
var _short_w := Vector2(INF, INF)


func _phases(t: float) -> void:
	if _kx.is_empty():
		_tr.resize(60)
		for a: PackedFloat64Array in [_kx, _kz, _om, _ph]: a.resize(12)
		_short.resize(6)
		for i in 12:
			var k: float = TAU / (LONG_L[i] if i < 6 else SHORT_L[i - 6])
			_kx[i] = k * cos(TAU * (i % 6) / 6.0)
			_kz[i] = k * sin(TAU * (i % 6) / 6.0)
			_om[i] = sqrt(9.81 * k)
	if t != _tr_t:
		_tr_t = t
		for i in 12: _ph[i] = fposmod((i * 1.7 if i < 6 else (i - 6) * 2.9) - _om[i] * t, TAU)
	if _short_w != sea_wind:
		_short_w = sea_wind
		for i in 6:
			var w := maxf(0.0, cos(TAU * i / 6.0) * sea_wind.x + sin(TAU * i / 6.0) * sea_wind.y)
			_short[i] = w * w / 1.5


func _trains_at(x: float, z: float, d: float, t: float) -> void:
	_phases(t)
	var sx := _sea_sample(0, x, z, 0.92)
	var sz := _sea_sample(1, x, z, 0.4)
	var l := sqrt(sx * sx + sz * sz)
	if l > 0.01:
		sx /= l
		sz /= l
	else:
		sx = 0.917
		sz = 0.399
	var e := _sea_sample(2, x, z, 1.0)
	var al := e * (0.42 + 2.0 * storm) * smoothstep(0.0, 60.0, d)
	var as_ := (0.10 + 1.25 * storm) * clampf(e * 1.4, 0.25, 1.0) * smoothstep(0.0, 40.0, d)
	var n := 0
	for i in 6:
		var k: float = TAU / LONG_L[i]
		var w: float = (_kx[i] * sx + _kz[i] * sz) / k
		if w > 0.02:
			_tr[n] = _kx[i]
			_tr[n + 1] = _kz[i]
			_tr[n + 2] = _ph[i]
			_tr[n + 3] = w * w / 1.5 * al
			_tr[n + 4] = 0.5 * k * al
			n += 5
		if _short[i] > 0.0005:
			_tr[n] = _kx[i + 6]
			_tr[n + 1] = _kz[i + 6]
			_tr[n + 2] = _ph[i + 6]
			_tr[n + 3] = _short[i] * as_
			_tr[n + 4] = 0.5 * (TAU / SHORT_L[i]) * as_
			n += 5
	_tr_n = n


func _wave(x: float, z: float) -> float:
	var h := 0.0
	var i := 0
	while i < _tr_n:
		var c := cos(_tr[i] * x + _tr[i + 1] * z + _tr[i + 2])
		h += _tr[i + 3] * (c + _tr[i + 4] * (2.0 * c * c - 1.0))
		i += 5
	return h


func _shore_wave(x: float, z: float, d: float) -> float:
	return 0.6 * (1.0 + storm) * smoothstep(380.0, 140.0, d) * smoothstep(6.0, 45.0, d) * (0.65 + 0.35 * sin(x * 0.011 + z * 0.007)) * sin(d * SHORE_K + _tr_t * SHORE_W)


## Stage 2.27: hand a material that uses shaders/waves.gdshaderinc the sea as it is now, seen from an origin near the camera.
func set_waves(m: ShaderMaterial, ox: float, oz: float) -> void:
	_phases(time)
	var tr := PackedVector4Array()
	tr.resize(6)
	for i in 6:
		tr[i] = Vector4(fposmod(_kx[i] * ox + _kz[i] * oz + _ph[i], TAU), fposmod(_kx[i + 6] * ox + _kz[i + 6] * oz + _ph[i + 6], TAU), _short[i], 0.0)
	m.set_shader_parameter("trains", tr)
	m.set_shader_parameter("storm", storm)
	m.set_shader_parameter("shore_phase", Vector2(fposmod(time * SHORE_W, TAU), fposmod(ox * 0.011 + oz * 0.007, TAU)))
	m.set_shader_parameter("terrain_rect", Vector4(ox - height_window_rect.x, oz - height_window_rect.y, height_window_rect.z, height_window_rect.w))
	m.set_shader_parameter("sea_rect", Vector4(ox - sea_x0, oz - sea_z0, sea_w * sea_cell, sea_h * sea_cell))


## What of it never changes.
func set_wave_maps(m: ShaderMaterial) -> void:
	m.set_shader_parameter("height_map", height_texture)
	m.set_shader_parameter("sea_map", sea_texture)
	m.set_shader_parameter("sea_period", wrap_w)
	m.set_shader_parameter("sea_size", Vector2(sea_w, sea_h))


## Wind at a position: x = direction the wind blows TOWARD (ship-heading convention), y = strength.
## NE trade winds dominate south-west of Madeira.
func wind_at(x: float, z: float) -> Vector2:
	var lat := 36.0 - z / DEG
	var lon := longitude(x)
	var drift := wind_base + sin(time * 0.011) * 0.9 + sin(time * 0.0037 + 2.0) * 0.6
	var dir := drift
	var strength := 0.9 + 0.2 * sin(time * 0.02 + 1.0) + storm * 0.5
	if lon < -6.0 and lat < 33.0 and lat > 6.0:
		# the north-east trades (off Morocco, the Canaries and down past Cape Verde)
		var k := minf(1.0, (33.0 - lat) / 2.5) * minf(1.0, (lat - 6.0) / 3.0)
		var trade := 0.75 * PI + sin(time * 0.01) * 0.4
		dir = drift + angle_difference(drift, trade) * k
		strength += 0.15 * k
	if lat < 30.0:
		var r := _african_wind(lon, lat)
		if r.z > 0.0:
			dir = dir + angle_difference(dir, r.x) * r.z
			strength += r.y * r.z
	# Stage 1.32: the meltemi (etesian winds) of the Aegean, fresh from the north much of the sailing season
	if lon > 22.0 and lon < 28.8 and lat > 35.0 and lat < 41.0:
		var km := minf(1.0, minf(minf(lon - 22.0, 28.8 - lon), minf(lat - 35.0, 41.0 - lat)) / 0.8) * (0.55 + 0.35 * sin(time * 0.006))
		var meltemi := PI - 0.15 + sin(time * 0.013) * 0.25        # blowing toward the south (a little west of it)
		dir = dir + angle_difference(dir, meltemi) * km
		strength += 0.2 * km
	return Weather.modify_wind(Vector2(x, z), dir, strength - storm * 0.5)


## The game opens on 1 March 1502 (Stage 1.34: the date matters now for the Indian Ocean monsoon).
const START_DAY_OF_YEAR := 59


## Day of the year (0 = 1 January) now.
func day_of_year() -> int:
	return (START_DAY_OF_YEAR + Game.day) % 365


## Stage 1.34: the winds of Africa's seas -- [direction the wind blows toward (radians, as wind_at), extra strength,
## weight 0..1]. Directions: 0 toward north, PI/2 toward west, PI toward south, -PI/2 toward east.
func _african_wind(lon: float, lat: float) -> Vector3:
	var wob := sin(time * 0.009) * 0.25
	# the Red Sea: north-north-westerlies the year round in its northern half
	if lon > 32.0 and lon < 43.6 and lat > 12.6:
		var k := clampf((lat - 17.0) / 3.0, 0.0, 1.0)
		if k > 0.0:
			return Vector3(PI + 0.35 + wob, 0.2, k)
	# (Stage 1.36) the Persian Gulf: the shamal, from the north-west down the Gulf much of the year
	if lon > 47.5 and lon < 57.0 and lat > 24.3:
		return Vector3(-0.75 * PI + wob, 0.25, clampf((lat - 24.3) / 1.0, 0.0, 1.0) * clampf((57.0 - lon) / 0.8, 0.0, 1.0))
	# the monsoon: the Arabian Sea, the Gulf of Aden, the southern Red Sea and the coast down to Kilwa. North-east
	# (toward the south-west) from November to March, south-west (toward the north-east) from May to September,
	# light and shifting between
	if lon > 38.0 and lat > -10.0 and lat < 25.0:
		var d := day_of_year()
		var ne := 1.0 if (d >= 305 or d < 90) else 0.0
		var sw := 1.0 if (d >= 135 and d < 270) else 0.0
		var k := clampf((lat + 10.0) / 3.0, 0.0, 1.0) * clampf((lon - 38.0) / 1.5, 0.0, 1.0)
		if ne > 0.0:
			return Vector3(0.75 * PI + wob, 0.25, k)
		if sw > 0.0:
			return Vector3(-0.2 * PI + wob, 0.35, k)        # on the Swahili coast it blows up the coast from the south
		return Vector3(0.0, -0.25, k * 0.5)
	# south of the line: the south-east trades on both oceans, the westerlies of the Cape below 34 S
	if lat < -34.0:
		return Vector3(-0.5 * PI + wob, 0.35, clampf((-34.0 - lat) / 1.5, 0.0, 1.0))
	if lat < -2.0:
		var k := clampf((-2.0 - lat) / 3.0, 0.0, 1.0) * clampf((lat + 34.0) / 3.0, 0.0, 1.0)
		return Vector3(0.25 * PI + wob, 0.15, k)
	# the Gulf of Guinea: the south-westerly sea breeze onshore, and the doldrums out to the west
	if lon > -10.0 and lon < 12.0 and lat < 7.0:
		return Vector3(-0.25 * PI + wob, -0.1, clampf((7.0 - lat) / 2.0, 0.0, 1.0))
	if lat < 6.0:
		return Vector3(dir_doldrums(), -0.45, clampf((6.0 - lat) / 2.0, 0.0, 1.0))
	return Vector3.ZERO


## Stage 1.34: dryness and desert at a place (0..1 each). Must match climate() in shaders/terrain.gdshader.
func climate(lon: float, lat: float) -> Vector2:
	var med := smoothstep(36.2, 32.0, lat) * (1.0 - smoothstep(14.0, 10.0, lat)) * (1.0 - 0.55 * smoothstep(-13.7, -16.7, lon)) * (1.0 - smoothstep(67.0, 71.0, lon))
	var sahel := smoothstep(8.5, 11.0, lat) * (1.0 - smoothstep(15.0, 17.0, lat)) * (1.0 - smoothstep(40.0, 43.0, lon)) * 0.7
	var savanna := smoothstep(32.5, 34.0, lon) * smoothstep(-26.0, -23.0, lat) * (1.0 - smoothstep(-4.0, -1.0, lat)) * (1.0 - smoothstep(52.0, 54.0, lon)) * 0.5
	var karoo := smoothstep(16.0, 17.5, lon) * smoothstep(-35.0, -33.5, lat) * (1.0 - smoothstep(-25.0, -23.0, lat)) * (1.0 - smoothstep(28.0, 30.0, lon)) * 0.8
	var sahara := smoothstep(14.5, 17.0, lat) * (1.0 - smoothstep(29.5, 31.5, lat)) * (1.0 - smoothstep(32.0, 33.5, lon))
	var arabia := smoothstep(32.5, 34.0, lon) * smoothstep(11.5, 13.0, lat) * (1.0 - smoothstep(29.8, 31.0, lat)) * (1.0 - smoothstep(69.0, 71.0, lon))
	var horn := smoothstep(40.5, 42.0, lon) * smoothstep(1.0, 3.0, lat) * (1.0 - smoothstep(11.0, 12.5, lat)) * (1.0 - smoothstep(52.0, 54.0, lon))
	var namib := (1.0 - smoothstep(16.0, 19.0, lon)) * smoothstep(-30.0, -28.0, lat) * (1.0 - smoothstep(-18.0, -16.0, lat))
	var desert := clampf(maxf(maxf(sahara, arabia), maxf(horn, namib)), 0.0, 1.0)
	var ow := smoothstep(-32.0, -28.0, lon)          # Stage 1.51: the Old World's climates only (not the Americas)
	# Stage 1.52: the coastal desert of Peru and northern Chile
	var peru := smoothstep(-82.5, -80.5, lon) * (1.0 - smoothstep(-70.5, -68.5, lon)) * smoothstep(-31.0, -28.5, lat) * (1.0 - smoothstep(-5.0, -3.0, lat))
	var old := Vector2(clampf(maxf(maxf(med, sahel), maxf(savanna, karoo)) + desert, 0.0, 1.0), desert) * ow
	return Vector2(maxf(old.x, peru), maxf(old.y, peru))


func dir_doldrums() -> float:
	return wind_base + time * 0.03                  # light airs boxing the compass


static func bearing_deg(angle: float) -> float:
	return fposmod(rad_to_deg(-angle), 360.0)


static func compass_name(deg: float) -> String:
	var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	return names[int(round(deg / 45.0)) % 8]


func longitude(x: float) -> float:
	return wrap_x(x) / DEG - 20.0


## Stage 1.66: is (x, z) under the Arctic's ice or a glacier (ice_mask.png)?
func on_ice(x: float, z: float) -> bool:
	if _ice_img == null:
		return false
	var i := posmod(int((x - x0) / ice_mask_cell), _ice_img.get_width())
	var j := int((z - z0) / ice_mask_cell)
	if j < 0 or j >= _ice_img.get_height():
		return false
	return _ice_img.get_pixel(i, j).r > 0.5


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
	return "%s  ·  %s%s\nDurability %d   Hold %d   Guns up to %d   %s%s\nCrew %d–%d   Price %s\nComponent slots: %s" % [st.name, ship_class_name(id), era,
		int(st.hull_hp), int(st.cargo), int(st.cannons), sail,
		("   Oars %.1f kn" % (float(st.oar_speed) * 0.5)) if float(st.oar_speed) > 0 else "", int(st.crew_min), int(st.crew_max),
		"free" if int(st.price) == 0 else "%d ducats" % int(st.price), ShipFittings.slots_text(id)]


func port_by_id(id: String) -> Dictionary:
	for p in ports:
		if p.id == id:
			return p
	return {}


## Find a clear berth for a hull of the given size: beside the pier where there is one, else just off the quay.
## Returns {pos, heading}.
# ------------------------------------------------------------------ Stage 2.40: coming alongside
## A port can be put in at from anywhere along its water front, not from one spot off it: port.front is the edge of its quays and pier as runs of points (towns.gd _water_front),
## and she is near enough when some part of her hull is within DOCK_REACH of it (or, as before, she lies by the berth, port.ring).
const DOCK_REACH := 75.0

## How far the nearest part of a hull is from a port's water front (0 length: a point).
func quay_distance(port: Dictionary, pos: Vector2, heading := 0.0, length := 0.0) -> float:
	var best := INF
	var f := Vector2(-sin(heading), -cos(heading)) * length * 0.5
	for run: PackedVector2Array in port.get("front", []):
		for i in run.size():
			var a := run[i]
			if a.distance_squared_to(pos) > 250000.0: continue
			var b := run[i + 1] if i + 1 < run.size() else a
			if length <= 0.0: best = minf(best, Geometry2D.get_closest_point_to_segment(pos, a, b).distance_to(pos))
			else:
				var c := Geometry2D.get_closest_points_between_segments(a, b, pos - f, pos + f)
				best = minf(best, c[0].distance_to(c[1]))
	return best


## The port she can put in at from where she lies, or {}.
func port_alongside(pos: Vector2, heading := 0.0, length := 0.0) -> Dictionary:
	var found := {}
	var bd := INF
	for p: Dictionary in ports:
		if not p.has("ring"): continue
		var r := Vector2(p.ring[0], p.ring[1]).distance_to(pos)
		if r > 700.0: continue
		var d := quay_distance(p, pos, heading, length)
		if d > DOCK_REACH and r >= 70.0: continue
		d = minf(d, r)
		if d < bd:
			bd = d
			found = p
	return found


## Room at the quay by where she is: bow to seaward, as near as may be to the piece of it that is nearest to her. {} if there is none.
func _berth_by(port: Dictionary, length: float, beam: float, near: Vector2) -> Dictionary:
	var spots: Array = []                                 # [how far from her, the edge, its way out]
	for run: PackedVector2Array in port.get("quay", []):
		for i in run.size() - 1:
			var ab := run[i + 1] - run[i]
			if ab.length_squared() < 0.01: continue
			var n := Vector2(ab.y, -ab.x).normalized()
			var m := (run[i] + run[i + 1]) * 0.5
			if coast_distance(m.x + n.x * 8.0, m.y + n.y * 8.0) < coast_distance(m.x - n.x * 8.0, m.y - n.y * 8.0): n = -n
			spots.append([m.distance_squared_to(near), m, n])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if not spots.is_empty() and not port.get("no_pier", false) and Vector2(port.pier_end[0], port.pier_end[1]).distance_squared_to(near) < float(spots[0][0]): return {}          # (she came to the pier)
	for k in mini(14, spots.size()):
		var n: Vector2 = spots[k][2]
		var h := atan2(-n.x, -n.y)
		for off in 9:
			var q: Vector2 = (spots[k][1] as Vector2) + n * (length * 0.5 + 5.0 + off * 3.0)
			if not hull_blocked(q, h, length + 2.0, beam + 1.0): return {"pos": q, "heading": h}
	return {}


## near (Stage 2.40): where she has come alongside; she is moored at the piece of quay there, not at the middle of the harbour, if there is room for her.
func find_berth(port: Dictionary, length: float, beam: float, near := Vector2.INF) -> Dictionary:
	if near != Vector2.INF:
		if berth_hook.is_valid(): berth_hook.call(port.id)
		var b := _berth_by(port, length, beam, near)
		if not b.is_empty(): return b
	if berth_hook.is_valid():
		berth_hook.call(port.id)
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
