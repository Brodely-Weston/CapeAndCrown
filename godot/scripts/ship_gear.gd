class_name ShipGear
## Stage 2.46: the armour and the sails of a ship's slots (ShipOutfit), to be seen on her. Armour is timber (or bamboo) laid on her own side, as that was measured from her model (tools/ships_sides.py,
## data/hull_sides.json): so any hull can have it, and her gun ports stay open. Of the sails, matting and a bonnet change the sails she has (shaders/toon_sail.gdshader); a spritsail and a topsail are sails
## more, each with its spar, braced and filled like the others. How good a piece is shows in it.

const FILE := "res://data/hull_sides.json"
const LOOKS := "res://assets/textures/gear/"
const RANK := ["worn", "used", "sound", "fine"]
const TINT := {"worn": Color(1, 1, 1), "used": Color(0.80, 0.79, 0.77), "sound": Color(1, 1, 1), "fine": Color(1.16, 1.06, 0.94)}
const CANVAS := {"worn": Color(0.80, 0.76, 0.66), "used": Color(0.90, 0.86, 0.76), "sound": Color(0.97, 0.94, 0.86), "fine": Color(1.0, 0.99, 0.95)}

static var _sides := {}
static var _maps := {}                       # ship type -> her half breadths, unpacked
static var _made := {}                       # what has been laid on which hull -> ArrayMesh
static var _mats := {}


static func side(type: String) -> Dictionary:
	if _sides.is_empty(): _sides = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not _sides.ships.has(type): return {}
	var s: Dictionary = _sides.ships[type]
	if not _maps.has(type): _maps[type] = Marshalls.base64_to_raw(s.x)
	return s


## What of a ship's fittings is to be seen: {what: the best state it is there in}.
static func worn_by(f: Dictionary) -> Dictionary:
	var out := {}
	for k: String in ["armor", "sail"]:
		for id: String in f.get(k, []):
			if ShipOutfit.component(id).is_empty(): continue
			var what := id.get_slice(":", 1)
			var st := ShipOutfit.state_of(id)
			if not out.has(what) or RANK.find(st) > RANK.find(out[what]): out[what] = st
	for k: String in ["figurehead", "special"]:                         # (Stage 2.63)
		for id: String in f.get(k, []): if id != "": out[id] = "sound"
	return out


## Put on a model what these fittings are, and take off what was on it before. (After Shipwright.dress: the sails' cloth is that of the build, unless there are mats.)
static func show(model: Node3D, type: String, build: Dictionary, f: Dictionary) -> void:
	var has := worn_by(f)
	var was: Dictionary = model.get_meta("gear", {})
	if has == was and not has.has("matting"): return
	if was.keys().any(func(k: String) -> bool: return k.begins_with("eq_")): model.remove_meta("gear_stands")
	var old := model.get_node_or_null("RigGear")
	if old:
		model.remove_child(old)
		old.free()
	for p: Node3D in sails(model):
		model.remove_child(p)
		p.free()
	for p: Node3D in model.find_children("Rope_9??_*", "", true, false): if p.has_meta("gear"): p.free()
	model.remove_meta("gear_spars")
	model.set_meta("gear_type", type)
	for p: Node3D in model.find_children("FlagPole*", "", true, false):
		if p.has_meta("stood"):
			p.position = p.get_meta("stood")
			p.remove_meta("stood")
	if was.has("matting") and not has.has("matting"): Shipwright.dress(model, type, build)
	model.set_meta("gear", has)
	var own := model.find_child("OwnFigure", true, false) as Node3D
	if own: own.visible = true
	_cloth(model, has)
	if has.is_empty(): return
	var g := Node3D.new()
	g.name = "RigGear"                                       # (Limbs: nothing of it is in anybody's way)
	model.add_child(g)
	var lift := 0.055 if has.has("doubling") else 0.0
	model.remove_meta("gear_stands")
	for what: String in has:
		if what.begins_with("fig_"): _figurehead(model, g, type, what)
		elif what.begins_with("eq_"): _special(model, g, type, what, lift)
	for what: String in ["doubling", "wales", "riders", "bamboo"]:
		if not has.has(what): continue
		var m := laid(type, what, lift if what != "doubling" else 0.0)
		if m == null: continue
		var mi := MeshInstance3D.new()
		mi.name = "RigGear_" + what
		mi.mesh = m
		mi.material_override = material(what, has[what])
		g.add_child(mi)
	if has.has("topsail"): _topsail(model, g, has.topsail)
	if has.has("spritsail"): _spritsail(model, g, type, has.spritsail)


static func _to(model: Node3D, n: Node3D) -> Transform3D:
	var x := n.transform
	var p: Node = n.get_parent()
	while p != model and p is Node3D:
		x = (p as Node3D).transform * x
		p = p.get_parent()
	return x


## The sails that were put on her: Pivot_SqGear..., for Ship to brace and fill.
static func sails(model: Node3D) -> Array:
	return model.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Pivot_SqGear"))


# ------------------------------------------------------------------ Stage 2.63: figureheads and special equipment (models: tools/build_gear_models.py)
const MODELS := "res://assets/models/gear/"
## Of what stands on her deck: how much of it is fore and aft, and how much athwart, halved; and which way it is turned (its own +z to the side, or its +x).
const STAND := {"eq_salvage": [1.18, 0.86, true], "eq_iron_shot": [0.54, 0.34, false], "eq_grapnels": [0.52, 0.36, false], "eq_surgeon": [0.58, 0.32, false], "eq_hearth": [0.58, 0.44, false]}

static var _stems := {}


static func piece(id: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not _made.has(id):
		var sc := (load(MODELS + id + ".glb") as PackedScene).instantiate()
		_made[id] = (sc.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		sc.free()
	mi.mesh = _made[id]
	if not _mats.has("piece"): _mats["piece"] = ToonMaterials.make(Color.WHITE, true, true)
	mi.material_override = _mats.piece
	mi.name = "RigGear_" + id
	return mi


## How far forward she reaches at that height (INF: not so high).
static func stem(type: String, y: float) -> float:
	if _stems.is_empty(): _stems = JSON.parse_string(FileAccess.get_file_as_string("res://data/stems.json"))
	var a: Array = _stems.get(type, [])
	var i := int(y / 0.1)
	return lerpf(a[i], a[i + 1], y / 0.1 - i) if y >= 0.0 and i < a.size() - 1 else INF


## [how high, how far forward, how large, how far it leans]: as far forward on her stem as it can be, its head clear of her forecastle and under her bowsprit; where the forecastle hangs far out
## over the stem it is laid along under the spar.
static func figure_at(model: Node3D, type: String) -> Array:
	var full := clampf(float(World.ships[type].beam) * 0.20, 0.42, 1.55)
	var spar: Array = _lines(model, "sprit")
	var s := side(type)
	var high := 8.8
	if not s.is_empty() and spar.is_empty(): high = float(s.rail[mini(3, s.rail.size() - 1)]) * 0.01 + 2.2          # (not up a post, or a yard's crutch)
	var best := []
	var least := INF
	for part: float in [1.0, 0.8, 0.64, 0.5]:
		var size := full * part
		for lean: float in [0.0, 0.3, 0.6, 0.85]:
			for k in range(4, 88):
				var y := k * 0.1
				var z := stem(type, y)
				if z == INF or y > high: break
				if y - 0.55 * size < 0.35: continue
				var score := z - y * 0.35 + lean * 1.2 + (1.0 - part) * 3.0          # (far forward, and high)
				if score >= least: continue
				var way := Vector2(cos(lean + 0.24), -sin(lean + 0.24))              # (up it, and forward)
				var ok := true
				for h: float in [0.3, 0.55, 0.8, 1.05]:
					var at := Vector2(y, z) + way * h * size
					var hull := stem(type, at.x)
					if not spar.is_empty():
						var a: Vector3 = spar[0][0]
						var b: Vector3 = spar[0][1]
						var u := clampf((at.y - a.z) / (b.z - a.z), 0.0, 1.0) if absf(b.z - a.z) > 0.1 else 0.0
						var under := lerpf(a.y, b.y, u) - at.x
						if at.y < a.z + 0.3 and under < float(spar[0][2]) + 0.17 * size: ok = false; break
						if hull != INF and absf(lerpf(a.y, b.y, clampf((hull - a.z) / minf(-0.1, b.z - a.z), 0.0, 1.0)) - at.x) < float(spar[0][2]) + 0.25: hull = INF          # (that is the spar itself)
					if hull != INF and hull < at.y + 0.04 * size: ok = false; break
				if not ok: continue
				least = score
				best = [y, z, size, lean]
	return best


static func _figurehead(model: Node3D, g: Node3D, type: String, id: String) -> void:
	var own := model.find_child("OwnFigure", true, false) as Node3D           # (Stage 2.76: one carved on her when she was built makes way for it)
	var at := figure_at(model, type)
	if own:
		var c := _to(model, model.find_child("FigureAt", true, false)).origin
		at = [c.y - 0.2, c.z + 0.1, 1.55, 0.35]
		own.visible = false
	if at.is_empty(): return
	var mi := piece(id)
	g.add_child(mi)
	mi.scale = Vector3.ONE * float(at[2])
	mi.position = Vector3(0, at[0], float(at[1]) + 0.05 * float(at[2]))
	mi.rotation.x = -float(at[3])


static func stands(model: Node3D) -> Array: return model.get_meta("gear_stands", []) if model != null else []


static func _special(model: Node3D, g: Node3D, type: String, id: String, lift: float) -> void:
	match id:
		"eq_ram":
			var z := stem(type, 0.2)
			if z == INF: return
			var mi := piece(id)
			g.add_child(mi)
			var k := clampf(float(World.ships[type].beam) * 0.20, 0.8, 1.7)
			mi.scale = Vector3.ONE * k
			mi.position = Vector3(0, 0.12, z + 0.42 * k)
		"eq_ice":
			var m := laid(type, "ice", lift)
			if m == null: return
			var mi := MeshInstance3D.new()
			mi.name = "RigGear_ice"
			mi.mesh = m
			mi.material_override = material("ice", "sound").duplicate()
			(mi.material_override as ShaderMaterial).set_shader_parameter("albedo", Color(0.80, 0.86, 0.90))
			g.add_child(mi)
		"eq_nets": _nets(model, g, type)
		_:
			var spot := _deck_spot(model, type, id)
			if spot.is_empty(): return
			var mi := piece(id)
			g.add_child(mi)
			mi.scale = Vector3.ONE * float(spot[4])
			mi.position = spot[0]
			mi.rotation.y = spot[1]
			model.set_meta("gear_stands", stands(model) + [[spot[2], spot[3]]])


## A place on her deck for it, against her side, out of the way of guns, ladders and those who work her: [where, how turned, the middle of it, half its size, how large]; [] if there is none.
static func _deck_spot(model: Node3D, type: String, id: String) -> Array:
	var D := DeckSpace.of(type, ShipGuns.on(model), stands(model))
	var kind: Array = STAND[id]
	var keep: Array = []
	for n: Node3D in model.find_children("Crew_*", "", true, false) + model.find_children("Ladder_*", "", true, false) + model.find_children("Station_*", "", true, false):
		var p := n.position
		var q: Node = n.get_parent()
		while q != model and q is Node3D:
			p = (q as Node3D).transform * p
			q = q.get_parent()
		keep.append(Vector2(p.x, p.z))
	var ways: Dictionary = DockLife.ways(type)
	for s: String in ways:
		if not (ways[s] as Array).is_empty(): keep.append(Vector2(ways[s][0][1], ways[s][0][0]))
	var long := float(World.ships[type].length)
	var all := D.within_reach([D.nearest(Vector2(0, 0), 2, long * 0.4)]).count(1)
	for size: float in [1.0, 0.86, 0.72]:
		var hz: float = float(kind[0]) * size
		var hx: float = float(kind[1]) * size
		var best := []
		var score := INF
		for j in D.nz:
			var z := D.z0 + j * D.cell
			for e: float in [1.0, -1.0]:
				# the outermost place along here where all of it is on deck
				for i in range(int(9.0 / D.cell), -1, -1):
					var x := e * i * D.cell
					if D.at(Vector2(x, z)) != 2: continue
					var ok := true
					for u: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
						for v: float in [-1.0, 0.0, 0.7]:
							if D.at(Vector2(x + e * hx * v * (0.75 if kind[2] else 1.0), z + hz * u)) == 0 or D.over(Vector2(x, z + hz * u)) == 2: ok = false
					if not ok: continue
					var c := Vector2(x, z)
					var s := absf(z) / long * 2.0 + absf(D.nearest(c + Vector2(e * (hx + 0.3), 0), 2, 0.3).x - x) * 0.0
					if D.at(Vector2(x + e * (hx + 0.35), z)) == 2: s += 2.0                   # (not in the middle of the deck)
					for k: Vector2 in keep:
						var d := (k - c).abs() - Vector2(hx, hz)
						if maxf(d.x, d.y) < 0.35: s += 3.0
					if s < score:
						score = s
						best = [c, e]
					break
		if best.is_empty() or score > 4.9 and size > 0.75: continue
		var c: Vector2 = best[0]
		var after := DeckSpace.of(type, ShipGuns.on(model), stands(model) + [[c, Vector2(hx, hz)]])
		if after.within_reach([after.nearest(Vector2(0, 0), 2, long * 0.4)]).count(1) < all * 0.62: continue
		var y := deck_y(model, c)
		return [Vector3(c.x, y, c.y), (0.0 if best[1] > 0.0 else PI) if kind[2] else best[1] * PI * 0.5, c, Vector2(hx, hz), size]
	return []


static func deck_y(model: Node3D, at: Vector2) -> float:
	var near := INF
	var y := 1.0
	var dp := model.find_child("DeckProfile", true, false)
	if dp:
		for c: Node3D in dp.get_children():
			var p: Vector3 = (dp as Node3D).transform * c.position
			if absf(p.z - at.y) < near:
				near = absf(p.z - at.y)
				y = p.y
	return y


## Netting on stanchions above her rail, all along the waist.
static func _nets(_model: Node3D, g: Node3D, type: String) -> void:
	var s := side(type)
	if s.is_empty(): return
	var high := 1.15 if float(World.ships[type].tons) > 200.0 else 0.95
	var net := SurfaceTool.new()
	net.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rods := SurfaceTool.new()
	rods.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(s.n[0])
	var dz := float(_sides.dz)
	var step := maxi(1, int(0.5 / dz))
	for e: float in [-1.0, 1.0]:
		var run: Array = []
		for i in range(0, n, step):
			var z := float(s.z) + i * dz
			var y := float(s.rail[i]) * 0.01
			var x := breadth(type, z, y - 0.22)
			var ok := x > 0.5 and y < float(s.mid) + 0.55 and y > 0.4 and i > n * 0.10 and i < n * 0.92
			if ok: run.append(Vector3(e * (x + 0.02), y, z))
			if (not ok or i + step >= n) and run.size() > 2:
				var along := 0.0
				for k in run.size():
					var a: Vector3 = run[k]
					if k % 4 == 0 or k == run.size() - 1: HandProps._tube(rods, [a - Vector3(0, 0.15, 0), a + Vector3(e * 0.10, high + 0.05, 0)], 0.028, HandProps.WOOD, 6)
					if k == run.size() - 1: break
					var b: Vector3 = run[k + 1]
					var up := Vector3(e * 0.10, high, 0)
					var u1 := along + a.distance_to(b)
					var sag := [0.05 * sin(k % 4 / 4.0 * PI), 0.05 * sin((k % 4 + 1) / 4.0 * PI)]
					HandProps._tube(rods, [a + up - Vector3(0, sag[0], 0), b + up - Vector3(0, sag[1], 0)], 0.018, HandProps.HEMP, 5)
					for t: Array in [[a, 0.0, along], [b, 0.0, u1], [b + up - Vector3(0, sag[1], 0), high, u1], [a, 0.0, along], [b + up - Vector3(0, sag[1], 0), high, u1], [a + up - Vector3(0, sag[0], 0), high, along]]:
						net.set_uv(Vector2(t[2], t[1]) / 0.16)
						net.set_normal(Vector3(e, 0.2, 0).normalized())
						net.add_vertex(t[0])
					along = u1
				run = []
			elif not ok: run = []
	var mi := MeshInstance3D.new()
	mi.name = "RigGear_nets"
	mi.mesh = rods.commit()
	mi.material_override = HandProps._material()
	g.add_child(mi)
	var mn := MeshInstance3D.new()
	mn.name = "RigGear_netting"
	mn.mesh = net.commit()
	if not _mats.has("net"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(LOOKS + "net.png")
		m.albedo_color = Color(0.62, 0.52, 0.36)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.42
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 1.0
		_mats["net"] = m
	mn.material_override = _mats.net
	mn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mn.visibility_range_end = 160.0
	g.add_child(mn)


# ------------------------------------------------------------------ armour
static func material(what: String, state: String) -> ShaderMaterial:
	var key := what + state
	if not _mats.has(key):
		var m := ToonMaterials.make(TINT[state], false, true)
		m.set_shader_parameter("albedo_texture", load(LOOKS + {"ice": "planks", "doubling": "planks", "wales": "wale", "riders": "rider", "bamboo": "bamboo"}[what] + ("_worn" if state == "worn" else "") + ".png"))
		m.set_shader_parameter("use_texture", true)
		if state == "fine": m.set_shader_parameter("specular_amount", 0.35)
		_mats[key] = m
	return _mats[key]


## Her half breadth at z along her and y above the water; 0 where she has no side.
static func breadth(type: String, z: float, y: float) -> float:
	var s := side(type)
	var nz: int = s.n[0]
	var ny: int = s.n[1]
	var u := (z - float(s.z)) / float(_sides.dz)
	var v := (y - float(_sides.low)) / float(_sides.dy)
	var i := int(floor(u))
	var j := int(floor(v))
	if i < 0 or j < 0 or i >= nz - 1 or j >= ny - 1: return 0.0
	var b: PackedByteArray = _maps[type]
	var q := [b.decode_u16((i * ny + j) * 2), b.decode_u16(((i + 1) * ny + j) * 2), b.decode_u16((i * ny + j + 1) * 2), b.decode_u16(((i + 1) * ny + j + 1) * 2)]
	if q.min() == 0: return 0.0
	return lerpf(lerpf(q[0], q[1], u - i), lerpf(q[2], q[3], u - i), v - j) * 0.001


## How high up her side the armour goes there: a hand under her rail, and not up her castles.
static func top(type: String, z: float) -> float:
	var s := side(type)
	var u := clampf((z - float(s.z)) / float(_sides.dz), 0.0, float(s.n[0]) - 1.001)
	var i := int(u)
	return minf(lerpf(float(s.rail[i]), float(s.rail[i + 1]), u - i) * 0.01 - 0.14, float(s.mid) + (0.75 if World.ships[type].hull != "galley" else -0.14))          # (a galley's: under her outrigger)


static func _port(s: Dictionary, side_: float, z0: float, z1: float, y0: float, y1: float, room := 0.06) -> bool:
	for p: Array in s.ports:
		if (int(p[0]) == 0 or signf(float(p[0])) == side_) and z1 > float(p[1]) - room and z0 < float(p[3]) + room and y1 > float(p[2]) - room and y0 < float(p[4]) + room: return true
	return false


## The mesh of it on that hull (null: she has no side to put it on).
static func laid(type: String, what: String, lift := 0.0) -> ArrayMesh:
	var key := "%s %s %s" % [type, what, lift > 0.0]
	if _made.has(key): return _made[key]
	var s := side(type)
	if s.is_empty() or float(s.mid) < 0.5: return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := float(s.z)
	var z1 := z0 + (int(s.n[0]) - 1) * float(_sides.dz)
	for e: float in [-1.0, 1.0]:
		match what:
			"doubling":                                        # a second skin
				var up := int(ceil((float(s.mid) + 1.2) / 0.2))
				var rows := func(z: float) -> Array:
					var t := top(type, z)
					var out: Array = [[-0.30, 0.0, -0.30]]
					for k in up + 1: out.append([minf(-0.28 + k * 0.2, t - 0.02), 0.055, -0.28 + k * 0.2])
					out.append([t, 0.0, -0.28 + up * 0.2])
					return out
				_run(st, type, s, e, z0, z1, 0.25, rows, Vector2(0.5, 1.0), 0.0)
			"ice":                                             # (Stage 2.63: a belt of oak along the waterline, thickest where she meets the floe)
				var rows := func(z: float) -> Array:
					var u := clampf((z - z0) / (z1 - z0), 0.0, 1.0)
					var t := minf(lerpf(1.55, 1.05, smoothstep(0.0, 0.35, u)), top(type, z) - 0.05)
					var th := lerpf(0.105, 0.065, smoothstep(0.0, 0.3, u)) * lerpf(0.15, 1.0, smoothstep(0.0, 0.05, u))
					var out: Array = [[-0.29, 0.0, -0.29]]
					for k in 13: out.append([minf(-0.28 + k * 0.16, t - 0.02), th, -0.28 + k * 0.16])
					out.append([t, 0.0, 1.66])
					return out
				_run(st, type, s, e, z0, z1, 0.25, rows, Vector2(0.5, 1.0), lift)
			"wales":                                           # three great strakes, sheering with her rail
				for q: float in [0.20, 0.52, 0.84]:
					var rows := func(z: float) -> Array:
						var c := lerpf(0.12, top(type, z), q)
						return [[c - 0.15, 0.0, 0.0], [c - 0.125, 0.10, 0.08], [c + 0.125, 0.10, 0.92], [c + 0.15, 0.0, 1.0]]
					_run(st, type, s, e, z0, z1, 0.25, rows, Vector2(0.5, 1.0), lift)
			"bamboo":                                          # pole over pole, from the water to where men look over them
				var n := int(clampf((float(s.mid) + 0.30) * 0.80 / 0.15, 4, 14))
				for k in n:
					var rows := func(z: float) -> Array:
						var c := lerpf(0.10, top(type, z), (k + 0.5) / (n / 0.84))
						var r := (top(type, z) - 0.10) * 0.84 / n * 0.52
						return [[c - r, 0.0, 0.0], [c - r * 0.8, 0.075, 0.12], [c, 0.135, 0.5], [c + r * 0.8, 0.075, 0.88], [c + r, 0.0, 1.0]]
					_run(st, type, s, e, z0, z1, 0.25, rows, Vector2(0.5, 1.0), lift)
			"riders":                                          # great frames up her side, strapped with iron
				var L := z1 - z0
				var n := int(clampf(L / 1.9, 5, 30))
				for k in n:
					var z := z0 + L * (0.10 + 0.80 * k / (n - 1))
					for turn: float in [0.0, 0.35, -0.35, 0.6, -0.6]:
						if not _port(s, e, z + turn - 0.17, z + turn + 0.17, 0.0, 9.0, 0.02):
							z += turn
							break
					var hi := top(type, z)
					var y := 0.02
					while y < hi - 0.01:
						var y2 := minf(y + 0.2, hi)
						if not _port(s, e, z - 0.17, z + 0.17, y, y2, 0.0):
							var P: Array = [[-0.165, 0.0, 0.0], [-0.135, 0.125, 0.08], [0.135, 0.125, 0.92], [0.165, 0.0, 1.0]]
							for i in 3:
								_quad(st, type, e, [[z + P[i][0], y, P[i][1], P[i][2]], [z + P[i + 1][0], y, P[i + 1][1], P[i + 1][2]], [z + P[i + 1][0], y2, P[i + 1][1], P[i + 1][2]], [z + P[i][0], y2, P[i][1], P[i][2]]], lift, true)
							if y2 >= hi - 0.001: _quad(st, type, e, [[z - 0.135, y2, 0.125, 0.1], [z + 0.135, y2, 0.125, 0.9], [z + 0.15, y2 + 0.015, 0.0, 0.9], [z - 0.15, y2 + 0.015, 0.0, 0.1]], lift, true)
						y = y2
	st.generate_tangents()
	var m := st.commit()
	_made[key] = m if m.get_surface_count() > 0 else null
	return _made[key]


## Something that runs along her: rows(z) gives [[height, how far it stands off her, v]...] from below.
static func _run(st: SurfaceTool, type: String, s: Dictionary, e: float, z0: float, z1: float, step: float, rows: Callable, uv: Vector2, lift: float) -> void:
	var z := z0
	var a: Array = rows.call(z)
	while z < z1 - 0.01:
		var b: Array = rows.call(z + step)
		for i in a.size() - 1:
			if absf(float(a[i + 1][0]) - float(a[i][0])) < 0.004 and absf(float(b[i + 1][0]) - float(b[i][0])) < 0.004: continue
			if _port(s, e, z, z + step, minf(a[i][0], b[i][0]), maxf(a[i + 1][0], b[i + 1][0])): continue
			_quad(st, type, e, [[z, a[i][0], a[i][1], a[i][2]], [z + step, b[i][0], b[i][1], b[i][2]], [z + step, b[i + 1][0], b[i + 1][1], b[i + 1][2]], [z, a[i + 1][0], a[i + 1][1], a[i + 1][2]]], lift, false, uv)
		a = b
		z += step


## Four corners [z, y, off, v] on her side, looking out of it.
static func _quad(st: SurfaceTool, type: String, e: float, c: Array, lift: float, upright: bool, uv := Vector2.ONE) -> void:
	var p: Array[Vector3] = []
	var t: Array[Vector2] = []
	for q: Array in c:
		var x := breadth(type, q[0], q[1])
		if x < 0.10: return
		p.append(Vector3(e * (x + float(q[2]) + (lift if float(q[2]) > 0.0 else 0.0)), q[1], q[0]))
		t.append(Vector2(q[3], -float(q[1])) if upright else Vector2(float(q[0]) * uv.x, -float(q[3]) * uv.y))
	for i in 4: if absf(absf(p[i].x) - absf(p[(i + 1) % 4].x))  > 0.85: return                          # (round a corner of her: not there)
	for tri: Array in [[0, 1, 2], [0, 2, 3]]:
		var a := p[tri[0]]
		var b := p[tri[1]]
		var d := p[tri[2]]
		var n := (b - a).cross(d - a)
		if n.length_squared() < 1e-10: continue
		n = n.normalized()
		var out := n.x * e > 0.0 or (absf(n.x) < 0.05 and n.y > 0.0)
		var order: Array = [tri[0], tri[2], tri[1]] if out else [tri[0], tri[1], tri[2]]
		if not out: n = -n
		for k: int in order:
			st.set_normal(n)
			st.set_uv(t[k])
			st.add_vertex(p[k])


# ------------------------------------------------------------------ the sails she has
static func _cloth(model: Node3D, has: Dictionary) -> void:
	for mi: MeshInstance3D in model.find_children("Sail_*", "MeshInstance3D", true, false):
		var m := mi.get_surface_override_material(0) as ShaderMaterial
		if m == null or m.shader != ToonMaterials.TOON_SAIL: continue
		if not mi.has_meta("own_sail"):
			m = m.duplicate()
			mi.set_surface_override_material(0, m)
			mi.set_meta("own_sail", true)
		if has.has("matting"):
			m.set_shader_parameter("cloth", true)
			m.set_shader_parameter("cloth_map", load(LOOKS + ("matting_worn.png" if has.matting == "worn" else "matting.png")))
		m.set_shader_parameter("bonnet", has.has("bonnet") and not mi.name.contains("Top") and not mi.name.contains("Sprit"))
		if has.has("bonnet"):
			m.set_shader_parameter("foot", _foot(mi))
			m.set_shader_parameter("bonnet_map", load(LOOKS + ("canvas_worn.png" if has.bonnet == "worn" else "canvas.png")))
			m.set_shader_parameter("bonnet_tint", CANVAS[has.bonnet] * Color(0.94, 0.90, 0.80))


## Where the foot of a sail is: [height at the mast, how high the sail is, how the foot rises along it]. A square sail's is level; a lateen's goes from the clew to the tack.
static func _foot(mi: MeshInstance3D) -> Vector3:
	var b := mi.mesh.get_aabb()
	if String(mi.name).begins_with("Sail_Sq"): return Vector3(b.position.y, b.size.y, 0.0)
	var clew := Vector2(0, INF)                              # (a lateen is drawn along its yard: z along that, from the tack to the peak; y out from it to the clew)
	var tack := Vector2(INF, 0)
	for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if v.y < clew.y: clew = Vector2(v.z, v.y)
		if v.z < tack.x: tack = Vector2(v.z, v.y)
	if clew.x - tack.x < 0.2 or absf(clew.y - tack.y) < 0.05: return Vector3(b.position.y, b.size.y, 0.0)
	var s := (clew.y - tack.y) / (clew.x - tack.x)
	return Vector3(clew.y - s * clew.x, 0.5 * tack.distance_to(clew) * sqrt(1.0 + s * s), s)


# ------------------------------------------------------------------ sails more
static func _spar(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, name: String) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = a.distance_to(b)
	c.radial_segments = 10
	c.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = c
	if not _mats.has("spar"): _mats["spar"] = ToonMaterials.make(Color(0.66, 0.49, 0.30), false, true)
	mi.material_override = _mats.spar
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
	parent.add_child(mi)
	return mi


## A square sail on its yard, hung at `at`: w0 wide at the foot, w1 at the head, h deep. rake: how her mast leans (Stage 2.68: the sail hangs along it, not through it). sheets: [port, starboard]:
## where the ropes from its lower corners are made fast ([node, place in it]). (tools/blender/ship_rig.py has the same for the sails she was built with, down to the names.)
static func _square(model: Node3D, name: String, at: Vector3, w0: float, w1: float, h: float, state: String, rake := 0.0, sheets: Array = []) -> void:
	var piv := Node3D.new()
	piv.name = "Pivot_Sq" + name
	piv.position = at
	piv.rotation.x = rake
	model.add_child(piv)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX := 12
	const NY := 8
	for j in NY + 1:
		for i in NX + 1:
			var u := float(i) / NX
			var v := float(j) / NY                                # (from the yard down)
			var w := lerpf(w1, w0, v)
			var full := sin(PI * u) * sin(PI * minf(1.0, v * 0.92 + 0.02))
			var rise := 0.10 * h * sin(PI * u) * v * v              # (the foot cut hollow)
			st.set_uv(Vector2(u, v) * 0.36)
			st.set_uv2(Vector2(full, 1.0 - v * (1.0 if i > 0 and i < NX else 0.4)))
			st.set_normal(Vector3(cos(PI * u) * -0.45, 0.35 * cos(PI * v), -1.0).normalized())
			st.add_vertex(Vector3((u - 0.5) * w, -v * h + rise, -0.17 * minf(h, w0) * full - 0.02))
	for j in NY:
		for i in NX:
			var a := j * (NX + 1) + i
			for k in [a, a + 1, a + NX + 2, a, a + NX + 2, a + NX + 1]: st.add_index(k)
	var s := MeshInstance3D.new()
	s.name = "Sail_Sq" + name
	s.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = ToonMaterials.TOON_SAIL
	m.set_shader_parameter("wear_map", load(ToonMaterials.SAIL_WEAR))
	m.set_shader_parameter("wrap", 0.4)
	m.set_shader_parameter("albedo", CANVAS[state])
	m.set_shader_parameter("cloth", true)
	m.set_shader_parameter("cloth_map", load(LOOKS + ("canvas_worn.png" if state == "worn" else "canvas.png")))
	m.set_shader_parameter("billow_axis", Vector3(0, 0, -1))
	s.set_surface_override_material(0, m)
	s.set_meta("own_sail", true)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	piv.add_child(s)
	for e in sheets.size():
		var clew := Node3D.new()
		clew.name = "Clew%s_Sq%s" % [["L", "R"][e], name]
		clew.position = Vector3((float(e) - 0.5) * w0, -h, -0.02)
		s.add_child(clew)
		_line(model, 900 + e + (10 if name == "Gear1" else 0), s, clew.position, sheets[e][0], sheets[e][1], 30, 17)
	var yard := _spar(piv, Vector3(-w1 * 0.58, 0.05, 0.02), Vector3(w1 * 0.58, 0.05, 0.02), 0.03 + w1 * 0.010, 0.03 + w1 * 0.010, "Yard_Sq" + name)
	yard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## A rope from here to there, for ShipRopes: slack in thousandths, thick in millimetres.
static func _line(model: Node3D, n: int, a: Node3D, pa: Vector3, b: Node3D, pb: Vector3, slack: int, r: int) -> void:
	for e: Array in [["A", a, pa], ["B", b, pb]]:
		var m := Node3D.new()
		m.name = "Rope_%d_%d_%d_%s" % [n, slack, r, e[0]]
		m.set_meta("gear", true)
		(e[1] as Node3D).add_child(m)
		m.position = e[2]


## The masts that were set up for these sails, as SailClear knows those she was built with: [{A, B, r, group}].
static func spars(model: Node3D) -> Array:
	return model.get_meta("gear_spars", [])


## [foot, head, radius] of her masts, the tallest first; and of her bowsprit ("sprit"), its inner end first.
static func _lines(model: Node3D, group: String) -> Array:
	var at := {}
	for e: Node3D in model.find_children("Line_*_%s_*" % group, "", true, false):
		var p := String(e.name).split("_")
		if p.size() >= 5: at.get_or_add(p[1], {})[p[4]] = e.position
		if p.size() >= 5: at[p[1]]["r"] = float(p[2]) / 1000.0
	var out: Array = []
	for k: String in at:
		var l: Dictionary = at[k]
		if l.has("A") and l.has("B"): out.append([l.A, l.B, l.r] if (l.A.y < l.B.y) else [l.B, l.A, l.r])
	out.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as Vector3).y > (b[1] as Vector3).y)
	return out


## On a topmast of its own, over the head of her tallest mast.
static func _topsail(model: Node3D, g: Node3D, state: String) -> void:
	var masts := _lines(model, "mast")
	if masts.is_empty(): return
	var foot: Vector3 = masts[0][0]
	var head: Vector3 = masts[0][1]
	var up := (head - foot).normalized()
	var tall := foot.distance_to(head)
	var h := clampf(tall * 0.20, 0.9, 4.2)
	var w := h * 1.55
	var fore := Vector3(0, 0, -(0.10 + float(masts[0][2]) * 0.35))
	var tip := head + up * (h + 0.9)
	var r := 0.05 + tall * 0.0045
	_spar(g, head - up * minf(1.6, tall * 0.2) + fore, tip + fore, r, 0.035 + tall * 0.002, "RigTopmast")
	model.set_meta("gear_spars", spars(model) + [{"A": head - up * minf(1.6, tall * 0.2) + fore, "B": tip + fore, "r": r, "group": "mast"}])
	# (its yard goes before the topmast, clear of it, and the canvas hangs as the mast leans. On a mast that rakes forward it had hung plumb, and so with its foot behind the mast)
	var yard_r := 0.03 + w * 0.66 * 0.010
	var sheets: Array = []
	var low: MeshInstance3D = null                                        # the yard below it, if that is a square sail's: its corners are hauled out to the ends of that; else the ropes come down to the deck
	for y: MeshInstance3D in model.find_children("Yard_Sq*", "MeshInstance3D", true, false):
		var q := _to(model, y).origin
		if y.name.contains("Gear") or q.y > head.y + 0.5 or Vector2(q.x - head.x, q.z - head.z).length() > 2.2 + tall * 0.1: continue
		if low == null or q.y > _to(model, low).origin.y: low = y
	for e: float in [-1.0, 1.0]:
		if low: sheets.append([low, Vector3(e * minf(low.get_aabb().size.x * 0.46, w * 0.56), 0.06, 0)])
		else: sheets.append([model, Vector3(foot.x + e * float(World.ships[model.get_meta("gear_type")].beam) * 0.40, foot.y + tall * 0.10, foot.z + 0.6)])
	_square(model, "Gear0", head + up * (h + 0.45) + fore + Vector3(0, 0, -(r + yard_r + 0.05)), w, w * 0.66, h, state, atan2(up.z, up.y), sheets)
	for p: Node3D in model.find_children("FlagPole*", "", true, false):
		if p.get_parent() == model and Vector2(p.position.x - head.x, p.position.z - head.z).length() < 1.2 and p.position.y > head.y - tall * 0.25:
			p.set_meta("stood", p.position)
			p.position = tip + fore + Vector3(0, p.position.y - head.y if p.position.y > head.y else 0.0, 0)


## Under her bowsprit; and if she has none, under one that is run out for it.
static func _spritsail(model: Node3D, g: Node3D, type: String, state: String) -> void:
	var beam: float = float(World.ships[type].beam)
	var l := _lines(model, "sprit")
	var a: Vector3
	var b: Vector3
	var out := 0.62
	if l.is_empty():
		var s := side(type)
		var z := float(s.z) if not s.is_empty() else -float(World.ships[type].length) * 0.5
		var y := (float(s.rail[3]) * 0.01 if float(s.rail[3]) > 30.0 else float(s.mid)) if not s.is_empty() else 1.0
		var L := float(World.ships[type].length)
		a = Vector3(0.10, y + 0.05, z + L * 0.10)
		b = a + Vector3(0, L * 0.075, -L * 0.27)
		_spar(g, a, b, 0.05 + L * 0.002, 0.03 + L * 0.0012, "RigSprit")
		out = 0.86
	else:
		a = l[0][0]
		b = l[0][1]
		if model.find_child("Pivot_SqSprit", true, false): out = 0.94                                  # (she has one: another before it)
	var at := a.lerp(b, out) - Vector3(0, 0.14, 0)
	var h := minf(beam * (0.42 if out < 0.9 else 0.30), at.y - 0.7)
	if out > 0.9:                                                                                      # (over the end of it, on a little mast)
		_spar(g, b - Vector3(0, 0.3, 0), b + Vector3(0, h + 0.7, 0), 0.07, 0.045, "RigSpritTop")
		at = b + Vector3(0, h + 0.45, -0.14)
	if h < 0.35:                                                                                       # (too near the water to hang there: it is set above the spar)
		h = beam * 0.34
		at.y += h + 0.10
	var ends: Array = []
	var L_ := float(World.ships[type].length)
	for e: float in [-1.0, 1.0]: ends.append([model, Vector3(e * beam * 0.30, a.y - 0.1, a.z + L_ * 0.06)])
	_square(model, "Gear1", at, h * 1.75, h * 1.6, h, state, 0.0, ends)
