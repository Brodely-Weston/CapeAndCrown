extends Node3D
## Streams terrain chunks around the player. Heights are upsampled 2x from the 12 m heightmap with a
## Catmull-Rom filter (6 m mesh, smooth coastlines). Each chunk scatters regional vegetation and rocks.
## Stage 1.55: levels of detail -- near chunks the 6 m mesh, further ones the 12 m heightmap itself, the furthest
## every other sample (24 m), without trees past the trees' range; every chunk hangs a skirt from its edges so no
## crack shows where a finer chunk meets a coarser one.

const CHUNK := 48                 # source cells per chunk side (48 * 12 m = 576 m)
const SUB := 2                    # mesh vertices per source cell
@export var view_radius := 2300.0
@export var tree_range := 1500.0

var _chunks := {}
var _lod := {}                     # chunk key -> how it was built: level * 2 + (1 with trees)
const LOD_DIST := [800.0, 1500.0]  # chunk centres nearer than these are built at level 0 (6 m), 1 (12 m); beyond, 2 (24 m)
const LOD_HYST := 100.0            # a chunk changes level only this far past the boundary
const SKIRT := [3.0, 8.0, 20.0]    # skirt depth (m) at each level
var tris := 0                      # triangles in the terrain now (for the tests)
var NO_LOD := OS.has_environment("TW_NOLOD")    # (for comparisons: every chunk in full)
var dig := Callable()              # Stage 1.78: (x, z) -> metres to lower the drawn ground there (a town on foot lays its own)
var tree_ok := Callable()          # ... and (x, z) -> whether a tree may stand there
var pits := {}                     # Stage 2.29: name -> [Rect2, metres]: ground a town lays for itself (scripts/sea_town.gd): the terrain is lowered beneath it
var _mat: ShaderMaterial
var _queue: Array = []


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/terrain.gdshader")
	for t in ["grass", "dry", "dirt", "sand", "rock", "snow"]:
		_mat.set_shader_parameter("tex_" + t, load("res://assets/textures/terrain_%s.png" % t))
	_mat.set_shader_parameter("tex_noise", load("res://assets/textures/foam_noise.png"))
	# (Stage 1.66) the Arctic's ice and glaciers
	if World.ice_mask_tex:
		_mat.set_shader_parameter("tex_ice", World.ice_mask_tex)
		_mat.set_shader_parameter("ice_origin", Vector2(World.x0, World.z0))
		_mat.set_shader_parameter("ice_size", Vector2(World.ice_mask_tex.get_width(), World.ice_mask_tex.get_height()) * World.ice_mask_cell)
	_mat.set_shader_parameter("shade_softness", 0.35)
	_mat.set_shader_parameter("wrap", 0.05)
	_mat.set_shader_parameter("rim_amount", 0.0)


## Stage 1.71: places whose ground is kept standing wherever the view goes (the prologue's locations).
var pins: Array = []


func _pinned(key: Vector2i) -> bool:
	if pins.is_empty():
		return false
	var size := CHUNK * World.cell
	var c := Vector2(World.x0 + (key.x + 0.5) * size, World.z0 + (key.y + 0.5) * size)
	for q: Vector2 in pins:
		if c.distance_to(q) < view_radius + size * 0.7:
			return true
	return false


## Stage 1.71: build the ground round each of these places, a chunk a call (for the loading screen); the share done.
var _prime_i := 0
var _prime_n := 0
func prime(places: Array) -> float:
	if _prime_i >= places.size():
		_prime_i = 0
		return 1.0
	var q: Vector2 = places[_prime_i]
	var left := update_around(Vector3(q.x, 0.0, q.y))
	_prime_n = maxi(_prime_n, left)
	var part := 1.0 - float(left) / maxf(1.0, _prime_n)
	if left == 0:
		_prime_i += 1
		_prime_n = 0
		part = 0.0
	return 0.99 * minf(1.0, (_prime_i + part) / places.size())


## Build/free chunks around a position. `sync` builds everything in range immediately (game start). Returns how many
## chunks are still to be built.
func update_around(p: Vector3, sync := false) -> int:
	var size := CHUNK * World.cell
	var r := int(ceil(view_radius / size))
	var cx := int(floor((p.x - World.x0) / size))
	var cz := int(floor((p.z - World.z0) / size))
	var wanted := {}
	var order := []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var key := Vector2i(cx + dx, cz + dz)
			var center := Vector2(World.x0 + (key.x + 0.5) * size, World.z0 + (key.y + 0.5) * size)
			var d := center.distance_to(Vector2(p.x, p.z))
			if d < view_radius + size * 0.7:
				wanted[key] = true
				var cur := int(_lod.get(key, -1))
				var lod := lod_for(d, cur / 2 if cur >= 0 else -1)
				# trees where the chunk's nearest part is within their range
				var had := int(_lod.get(key, 0)) % 2 == 1
				var trees := d - size * 0.71 < tree_range + (60.0 if had else 0.0)
				if cur >= 0 and _pinned(key):
					lod = mini(lod, cur / 2)          # (kept as fine as any of the pinned places wants it)
					trees = trees or had
				var state := lod * 2 + (1 if trees else 0)
				if not _chunks.has(key):
					order.append([d, key, state])
				elif int(_lod.get(key, -1)) != state:
					order.append([d + (0.0 if state / 2 < int(_lod[key]) / 2 or trees and not had else 600.0), key, state])     # finer first
	order.sort_custom(func(a, b): return a[0] < b[0])
	var budget := 1000 if sync else 1
	for item in order:
		if budget <= 0:
			break
		var key: Vector2i = item[1]
		if _chunks.get(key):
			tris -= int(_chunks[key].get_meta("tris", 0))
			_chunks[key].queue_free()
		_chunks[key] = _build_chunk(key, int(item[2]) / 2, int(item[2]) % 2 == 1)
		_lod[key] = item[2]
		if _chunks[key]:
			tris += int(_chunks[key].get_meta("tris", 0))
		budget -= 1
	for key in _chunks.keys():
		if not wanted.has(key) and not _pinned(key):
			if _chunks[key]:
				tris -= int(_chunks[key].get_meta("tris", 0))
				_chunks[key].queue_free()
			_chunks.erase(key)
			_lod.erase(key)
	return maxi(0, order.size() - (1000 if sync else 1))


## The level of detail for a chunk this far off (its centre), given the level it has now (-1: none).
func lod_for(d: float, now := -1) -> int:
	var lod := 0
	if NO_LOD:
		return 0
	for k in LOD_DIST.size():
		var edge: float = LOD_DIST[k]
		if now > k: edge -= LOD_HYST          # coarser now: stays coarse until well inside
		elif now >= 0 and now <= k: edge += LOD_HYST
		if d >= edge: lod = k + 1
	return lod


## Stage 1.51: the player has been moved round the world by dx metres (main.gd): move the chunks with him, so the ones
## already built stay where they are on screen.
func shift(dx: float) -> void:
	var size := CHUNK * World.cell
	var dk := int(round(dx / size))
	var moved := {}
	var lods := {}
	for key: Vector2i in _chunks.keys():
		var node: Node3D = _chunks[key]
		if node:
			node.position.x += dk * size
		moved[Vector2i(key.x + dk, key.y)] = node
		lods[Vector2i(key.x + dk, key.y)] = _lod.get(key, 0)
	_chunks = moved
	_lod = lods


## Stage 2.29: lower the ground here (or, with [], put it back): the chunks there that are up are built again.
func set_pit(name: String, pit: Array) -> void:
	var r: Rect2 = pit[0] if not pit.is_empty() else (pits[name][0] if pits.has(name) else Rect2())
	if pit.is_empty(): pits.erase(name)
	else: pits[name] = pit
	for key: Vector2i in _keys_in(r):
		var state: int = _lod[key]
		if _chunks[key]:
			tris -= int(_chunks[key].get_meta("tris", 0))
			_chunks[key].queue_free()
		_chunks[key] = _build_chunk(key, state / 2, state % 2 == 1)
		if _chunks[key]: tris += int(_chunks[key].get_meta("tris", 0))


## ... or only see to the trees again (a town has gone up there).
func replant(r: Rect2) -> void:
	for key: Vector2i in _keys_in(r):
		if _chunks[key] == null or int(_lod[key]) % 2 == 0: continue
		for n in _chunks[key].get_children():
			if n is MultiMeshInstance3D:
				_chunks[key].remove_child(n)
				n.free()
		_scatter(_chunks[key], key.x * CHUNK, key.y * CHUNK)


func _keys_in(r: Rect2) -> Array:
	var size := CHUNK * World.cell
	return _chunks.keys().filter(func(k: Vector2i) -> bool: return Rect2(World.x0 + k.x * size, World.z0 + k.y * size, size, size).intersects(r))


## Lower the vertices over a pit; `step`: metres between them (the edge of the pit stays a step inside, so that no gap opens beside it).
func _sink(hh: PackedFloat32Array, on: int, ox: float, oz: float, step: float) -> void:
	for p: Array in pits.values():
		var r: Rect2 = (p[0] as Rect2).grow(-step * 1.42 - 0.5)
		if not r.intersects(Rect2(ox, oz, (on - 1) * step, (on - 1) * step)): continue
		for j in range(maxi(0, ceili((r.position.y - oz) / step)), mini(on - 1, floori((r.end.y - oz) / step)) + 1):
			for i in range(maxi(0, ceili((r.position.x - ox) / step)), mini(on - 1, floori((r.end.x - ox) / step)) + 1):
				hh[j * on + i] -= float(p[1])


## Rebuild every chunk (after a quality setting that changes them).
func rebuild(p: Vector3) -> void:
	for key in _chunks.keys():
		if _chunks[key]:
			_chunks[key].queue_free()
	_chunks.clear()
	_lod.clear()
	tris = 0
	update_around(p, true)


func _h(ix: int, iz: int) -> float:
	return World.cell_height(ix, iz)     # (clamped to the map; Stage 1.34: from the tiled terrain)


func _build_chunk(key: Vector2i, lod := 0, trees := true) -> Node3D:
	var ix0 := key.x * CHUNK
	var iz0 := key.y * CHUNK
	if iz0 >= World.th or iz0 + CHUNK < 0:
		return null
	if World.wrap_w == 0.0 and (ix0 >= World.tw or ix0 + CHUNK < 0):
		return null                      # (Stage 1.51: a wrapping map has no east or west edge -- cell_height wraps)
	# source block with a 2-cell apron for the cubic filter
	var sn := CHUNK + 5
	var src := PackedFloat32Array()
	src.resize(sn * sn)
	var maxh := -100.0
	for j in sn:
		for i in sn:
			var h := _h(ix0 + i - 2, iz0 + j - 2)
			src[j * sn + i] = h
			if i >= 2 and j >= 2 and i <= CHUNK + 2 and j <= CHUNK + 2:
				maxh = maxf(maxh, h)
	if maxh < -1.0:
		return null
	if lod > 0:
		return _build_coarse(key, src, sn, lod, trees)
	# upsample x then z (Catmull-Rom half-sample weights: -1/16, 9/16, 9/16, -1/16)
	var on := CHUNK * SUB + 1
	var rows := PackedFloat32Array()
	rows.resize(sn * on)
	for j in sn:
		for i in on:
			var si := i / 2 + 2
			var v: float
			if i % 2 == 0:
				v = src[j * sn + si]
			else:
				var b := j * sn + si
				v = (-src[b - 1] + 9.0 * src[b] + 9.0 * src[b + 1] - src[b + 2]) / 16.0
			rows[j * on + i] = v
	var hh := PackedFloat32Array()
	hh.resize(on * on)
	for j in on:
		var sj := j / 2 + 2
		for i in on:
			var v: float
			if j % 2 == 0:
				v = rows[sj * on + i]
			else:
				v = (-rows[(sj - 1) * on + i] + 9.0 * rows[sj * on + i] + 9.0 * rows[(sj + 1) * on + i] - rows[(sj + 2) * on + i]) / 16.0
			hh[j * on + i] = v
	var step := World.cell / SUB
	var ox := World.x0 + ix0 * World.cell
	var oz := World.z0 + iz0 * World.cell
	if dig.is_valid():
		for j in on:
			for i in on: hh[j * on + i] -= dig.call(ox + i * step, oz + j * step)
	if not pits.is_empty(): _sink(hh, on, ox, oz, step)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize(on * on)
	norms.resize(on * on)
	for j in on:
		for i in on:
			var k := j * on + i
			verts[k] = Vector3(ox + i * step, hh[k], oz + j * step)
			var hl := hh[k - 1] if i > 0 else hh[k]
			var hr := hh[k + 1] if i < on - 1 else hh[k]
			var hu := hh[k - on] if j > 0 else hh[k]
			var hd := hh[k + on] if j < on - 1 else hh[k]
			norms[k] = Vector3(hl - hr, 2.0 * step, hu - hd).normalized()
	var cells := on - 1
	for j in cells:
		for i in cells:
			var a := j * on + i
			idx.append_array([a, a + 1, a + on, a + 1, a + on + 1, a + on])
	_skirt(verts, norms, idx, on, SKIRT[0])
	return _finish(verts, norms, idx, ix0, iz0, trees)


## Level 1 (the 12 m heightmap as it is) or 2 (every other sample, 24 m): normals from the samples round each one
## (the apron reaches past the chunk's edge, so neighbouring chunks shade alike).
func _build_coarse(key: Vector2i, src: PackedFloat32Array, sn: int, lod: int, trees: bool) -> Node3D:
	var ix0 := key.x * CHUNK
	var iz0 := key.y * CHUNK
	var st := 1 if lod == 1 else 2             # source cells per vertex
	var on := CHUNK / st + 1
	var step := World.cell * st
	var ox := World.x0 + ix0 * World.cell
	var oz := World.z0 + iz0 * World.cell
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize(on * on)
	norms.resize(on * on)
	for j in on:
		for i in on:
			var si := i * st + 2
			var sj := j * st + 2
			var h := src[sj * sn + si]
			verts[j * on + i] = Vector3(ox + i * step, h, oz + j * step)
			var hl := src[sj * sn + si - st]
			var hr := src[sj * sn + si + st]
			var hu := src[(sj - st) * sn + si]
			var hd := src[(sj + st) * sn + si]
			norms[j * on + i] = Vector3(hl - hr, 2.0 * step, hu - hd).normalized()
	if not pits.is_empty():
		var hh := PackedFloat32Array()
		hh.resize(on * on)
		_sink(hh, on, ox, oz, step)
		for k in on * on: verts[k].y += hh[k]
	for j in on - 1:
		for i in on - 1:
			var a := j * on + i
			idx.append_array([a, a + 1, a + on, a + 1, a + on + 1, a + on])
	_skirt(verts, norms, idx, on, SKIRT[lod])
	return _finish(verts, norms, idx, ix0, iz0, trees)


## A skirt hanging `depth` metres down from all four edges of an on x on grid (front faces outward).
func _skirt(verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array, on: int, depth: float) -> void:
	var edges: Array = []
	var e0: Array = []
	var e1: Array = []
	var e2: Array = []
	var e3: Array = []
	for i in on:
		e0.append(i)                          # north edge, west to east
		e1.append(i * on + on - 1)            # east edge, north to south
		e2.append((on - 1) * on + (on - 1 - i))   # south edge, east to west
		e3.append((on - 1 - i) * on)          # west edge, south to north
	for e: Array in [e0, e1, e2, e3]:
		var base := verts.size()
		for k in e:
			verts.append(verts[k] - Vector3(0, depth, 0))
			norms.append(norms[k])
		for n in e.size() - 1:
			var a: int = e[n]
			var b: int = e[n + 1]
			var a2 := base + n
			var b2 := base + n + 1
			idx.append_array([a, a2, b, b, a2, b2])
			idx.append_array([a, b, a2, b, b2, a2])     # (both faces: a skirt is seen from whichever side the gap is)


func _finish(verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array, ix0: int, iz0: int, trees: bool) -> Node3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var node := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	node.set_meta("tris", idx.size() / 3)
	if trees:
		_scatter(node, ix0, iz0)
	add_child(node)
	return node


func _rand(x: int, z: int, salt: int) -> float:
	return fposmod(sin(x * 12.9898 + z * 78.233 + salt * 37.719) * 43758.5453, 1.0)


## Regional vegetation: Atlantic Iberia = stone pines, cypresses, olives; the south and the islands
## (Morocco, Madeira, Canaries) = palms and olives; the North (Stage 1.22) = oaks and other broadleaves, with
## firs and pines growing commoner northward until they rule Norway and the far isles. Rocks on steep or high ground.
func _scatter(node: Node3D, ix0: int, iz0: int) -> void:
	var lists := {}
	for j in range(0, CHUNK, 2):
		for i in range(0, CHUNK, 2):
			var gx := ix0 + i
			var gz := iz0 + j
			var h := _h(gx, gz)
			if h < 2.5 or h > 150.0:
				continue
			var slope := absf(_h(gx + 1, gz) - _h(gx - 1, gz)) + absf(_h(gx, gz + 1) - _h(gx, gz - 1))
			var r := _rand(gx, gz, 1)
			var cluster := _rand(gx / 7, gz / 7, 2)
			var x := World.x0 + (gx + _rand(gx, gz, 3) * 2.0 - 1.0) * World.cell
			var z := World.z0 + (gz + _rand(gx, gz, 4) * 2.0 - 1.0) * World.cell
			var name := ""
			# (Stage 1.66) nothing grows on the ice, nor north of the tree line (a few bushes on the tundra)
			if World.on_ice(x, z):
				continue
			if World.latitude(z) > 69.5 and (slope <= 9.0 and h <= 110.0):
				if r < 0.03 * cluster:
					name = "Bush"
			elif slope > 9.0 or h > 110.0:
				if r < 0.10:
					name = "Rock_A" if r < 0.05 else "Rock_B"
			elif r < 0.05 + 0.22 * cluster * cluster:
				var lat := World.latitude(z)
				var pick := _rand(gx, gz, 5)
				var cl := World.climate(World.longitude(x), lat) if lat < 32.0 else Vector2.ZERO
				if cl.y > 0.5:
					# (Stage 1.34) desert: a few palms near the water, scrub, little else
					name = ("Tree_Palm" if h < 12.0 else "Bush") if pick < 0.25 else ""
				elif (lat < 14.0 and lat > -26.0) or (World.longitude(x) > 66.0 and lat < 27.0):
					# the tropics and the savanna: palms along the shore, broad-leaved trees and bush inland
					name = ("Tree_Palm" if h < 20.0 or pick < 0.3 else ("Tree_Oak" if pick < 0.7 - cl.x * 0.4 else "Bush"))
				elif lat > 46.5:
					var firs := clampf((lat - 50.0) / 9.0, 0.08, 0.85)        # Brittany mostly oak, Norway mostly fir
					name = "Tree_Fir" if pick < firs else ("Tree_Oak" if pick < 0.86 else "Bush")
				elif lat < 34.8 and lat > -26.0:
					name = "Tree_Palm" if pick < 0.45 else ("Tree_Olive" if pick < 0.8 else "Bush")
				elif lat > 40.5:
					name = "Tree_StonePine" if pick < 0.5 else ("Tree_Cypress" if pick < 0.62 else ("Tree_Olive" if pick < 0.75 else "Bush"))
				else:
					name = "Tree_StonePine" if pick < 0.36 else ("Tree_Olive" if pick < 0.66 else ("Tree_Cypress" if pick < 0.8 else "Bush"))
			if name == "" or (tree_ok.is_valid() and not tree_ok.call(x, z)):
				continue
			if not name.begins_with("Rock") and _rand(gx, gz, 7) > Settings.vegetation():
				continue                       # thinned out at lower quality settings
			var s := 0.75 + _rand(gx, gz, 6) * 0.6
			var b := Basis().rotated(Vector3.UP, r * 60.0).scaled(Vector3(s, s * (0.9 + cluster * 0.25), s))
			if name.begins_with("Rock"):
				b = Basis().rotated(Vector3.UP, r * 60.0).scaled(Vector3(s * 1.4, s, s * 1.2))
			if not lists.has(name):
				lists[name] = []
			lists[name].append(Transform3D(b, Vector3(x, World.height_at(x, z) - 0.3, z)))
	for name in lists:
		node.add_child(Props.multimesh(name, lists[name], [], false, tree_range))
