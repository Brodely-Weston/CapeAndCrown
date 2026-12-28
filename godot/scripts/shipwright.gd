class_name Shipwright
## Stage 2.12: ships built to order (data/materials.json). What a ship is built of is her "build", {part: option} with only what isn't
## ordinary written down: Game.ship_build for the flagship, `build` in the ship's own dictionary for the rest of the fleet. It changes her
## figures (stats: a copy of her type's, for whoever used World.ships[type] before) and her looks (dress: other textures laid over her own;
## the model is the same).
##
## An order is paid for when it is given. What goes into her can come out of the player's own hold; the yard finds the rest, at a price.
## The orders are in Game.yard: {type, build, name, port, ready (day)}; a finished ship waits at her yard till she is fetched (deliver).

const FILE := "res://data/materials.json"
const LOOKS := "res://assets/textures/shipbuilding/"
const SHIP := preload("res://shaders/toon_ship.gdshader")

static var _data := {}
static var _stats := {}


static func data() -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func parts() -> Array: return data().parts.keys()


static func options(part: String) -> Dictionary: return data().parts[part].options


static func ordinary(part: String) -> String: return options(part).keys()[0]


static func option(part: String, id: String) -> Dictionary: return options(part).get(id, options(part)[ordinary(part)])


## Does this port's yard build to order?
static func builds_at(port: String) -> bool: return port in data().yards


## The hulls that can be ordered here, smallest first.
static func hulls(port: String) -> Array:
	var out: Array = World.port_by_id(port).get("ships", []).filter(func(t: String) -> bool: return int(World.ships[t].price) > 0 and not World.ships[t].get("hidden", false))
	out.sort_custom(func(a: String, b: String) -> bool: return float(World.ships[a].tons) < float(World.ships[b].tons))
	return out


## Can this ship be had with another choice of that part? A dugout is what it is, and mats are not cut from canvas.
static func can(type: String, part: String) -> bool:
	if not data().layouts.has(type): return false
	return part != "sail" or not type in data().mat_sails


## A build in order: only parts this ship has a choice of, only options there are, nothing that is ordinary anyway.
static func clean(type: String, build: Dictionary) -> Dictionary:
	var out := {}
	for p: String in parts():
		var o := String(build.get(p, ""))
		if o != ordinary(p) and options(p).has(o) and can(type, p): out[p] = o
	return out


## All its effects together: {hull: 0.22, speed: -0.03, ...}.
static func effects(type: String, build: Dictionary) -> Dictionary:
	var out := {}
	var b := clean(type, build)
	for p: String in b:
		var e: Dictionary = option(p, b[p]).effects
		for s: String in e: out[s] = snappedf(float(out.get(s, 0.0)) + float(e[s]), 0.0001)
	return out


## The figures of a ship of this type built like that (data/ships.json, changed). `rig` is her sail plan: damage to it is under "tear".
static func stats(type: String, build: Dictionary) -> Dictionary:
	var b := clean(type, build)
	if b.is_empty(): return World.ships[type]
	var key := type + str(b)
	if not _stats.has(key):
		var st: Dictionary = World.ships[type].duplicate()
		var e := effects(type, b)
		st.hull_hp = roundi(float(st.hull_hp) * (1.0 + float(e.get("hull", 0.0))))
		for s: String in ["turn", "accel", "sail_rate", "speed"]: st[s] = float(st[s]) * (1.0 + float(e.get(s, 0.0)))
		st.tear = 1.0 + float(e.get("rig", 0.0))
		st.ground = 1.0 + float(e.get("ground", 0.0))
		_stats[key] = st
	return _stats[key]


## "+5% hull durability, -2% speed", and whether each is to the good.
static func effects_text(e: Dictionary) -> String:
	var out: Array = []
	for s: String in data().stats:
		if absf(float(e.get(s, 0.0))) > 0.0001: out.append("%s %s" % [percent(float(e[s])), String(data().stats[s][0]).to_lower()])
	return ", ".join(out) if not out.is_empty() else "as she is commonly built"


static func _sentence(s: String) -> String: return s.substr(0, 1).to_upper() + s.substr(1) + "."


static func percent(x: float) -> String:
	return ("%+.1f%%" if absf(x * 100.0 - roundf(x * 100.0)) > 0.05 else "%+.0f%%") % (x * 100.0)


## "Oak, flax canvas" ("" for an ordinary ship).
static func build_text(type: String, build: Dictionary) -> String:
	var b := clean(type, build)
	var out: Array = b.keys().map(func(p: String) -> String: return String(option(p, b[p]).name).to_lower())
	return ", ".join(out)


# ------------------------------------------------------------------ what she costs
## The goods that go into her: {good: units}.
static func bill(type: String, build: Dictionary) -> Dictionary:
	var price := float(World.ships[type].price)
	var worth := {"iron": float(data().iron)}
	for p: String in parts():
		var g: Dictionary = option(p, String(build.get(p, "")) if can(type, p) else "").goods
		for k: String in g: worth[k] = float(worth.get(k, 0.0)) + float(g[k])
	var out := {}
	for k: String in worth: out[k] = maxi(1, roundi(float(worth[k]) * price / float(Economy.goods[k].base)))
	return out


## What the yard asks for a unit of something the player hasn't brought.
static func yard_price(g: String) -> int: return ceili(float(Economy.goods[g].base) * float(data().markup))


## How much of the bill is in the hold and is his to give: {good: units}.
static func from_hold(type: String, build: Dictionary) -> Dictionary:
	var b := bill(type, build)
	var out := {}
	for g: String in b:
		var n := mini(int(b[g]), Economy.sellable(g))
		if n > 0: out[g] = n
	return out


## {work, goods, total}: ducats. `mine`: he brings what he has.
static func quote(type: String, build: Dictionary, mine: bool) -> Dictionary:
	var price := float(World.ships[type].price)
	var fee := float(data().labour)
	for p: String in parts():
		if can(type, p): fee += float(option(p, String(build.get(p, ""))).fee)
	var b := bill(type, build)
	var have := from_hold(type, build) if mine else {}
	var sum := 0
	for g: String in b: sum += (int(b[g]) - int(have.get(g, 0))) * yard_price(g)
	var work := roundi(price * fee)
	return {"work": work, "goods": sum, "total": work + sum}


static func days(type: String, build: Dictionary) -> int:
	var d := 6.0 + 1.3 * pow(float(World.ships[type].tons), 0.55)
	for p: String in parts():
		if can(type, p): d *= float(option(p, String(build.get(p, ""))).days)
	return roundi(d)


# ------------------------------------------------------------------ orders
static func orders(port := "") -> Array:
	return Game.yard.filter(func(o: Dictionary) -> bool: return port == "" or o.port == port)


static func is_ready(o: Dictionary) -> bool: return Game.day >= int(o.ready)


static func ready_at(port: String) -> int: return orders(port).filter(is_ready).size()


## Why she can't be ordered ("" if she can).
static func why_not(port: String, type: String, build: Dictionary, mine: bool) -> String:
	if not builds_at(port) or not type in hulls(port): return "This yard doesn't build her."
	if orders(port).size() >= int(data().slips): return "Both slips are taken. Fetch a finished ship, or wait for one."
	if Game.gold < int(quote(type, build, mine).total): return "Not enough ducats."
	return ""


static func order(port: String, type: String, build: Dictionary, given: String, mine: bool) -> bool:
	if why_not(port, type, build, mine) != "": return false
	build = clean(type, build)
	var cost: int = quote(type, build, mine).total
	if mine:
		var h := from_hold(type, build)
		for g: String in h: Economy._set_cargo(g, float(Game.cargo.get(g, 0.0)) - float(h[g]))
	Game.gold -= cost
	Game.yard.append({"type": type, "build": build, "name": given.strip_edges().left(24), "port": port, "ready": Game.day + days(type, build)})
	Economy.player_money_changed.emit()
	return true


## She is his: into the fleet, with just the hands it takes to sail her and their bread for three weeks. No guns.
static func deliver(o: Dictionary) -> Dictionary:
	if not Game.yard.has(o) or not is_ready(o) or Game.port_id != o.port: return {}
	if Fleet.ships.size() >= Renown.fleet_limit(): return {}          # (Stage 2.39: she waits)
	Game.yard.erase(o)
	var s: Dictionary = Merchants._new_ship(o.type)
	s.build = o.build
	s.given = o.name
	s.fittings = {}
	s.mix = {"novice": ceili(float(World.ships[o.type].crew_max) * Ship.CREW_TO_SAIL)}
	var d := World.port_by_id(o.port)
	if d.has("dock"): s.pos = Vector2(d.dock[0], d.dock[1])
	fit_out(s)
	Fleet.add_ship(s, {"food": float(Economy.provision_need("food", 21.0, s.mix, {})), "water": float(Economy.provision_need("water", 21.0, s.mix, {}))})
	return s


## A ship's own dictionary (Merchants._new_ship) brought into line with what she is built of; she keeps the share of her hull that is whole.
static func fit_out(s: Dictionary) -> void:
	var st := stats(s.type, s.get("build", {}))
	var whole := float(s.hp) / maxf(1.0, float(s.max_hp))
	var f: Dictionary = s.get("fittings", {})                  # (Stage 2.44: and with her armour and sails)
	s.max_hp = ShipFittings.hull(s.type, s.get("build", {}), f)
	s.hp = s.max_hp * whole
	s.quick = float(st.speed) / maxf(0.01, float(World.ships[s.type].speed)) * (1.0 + float(ShipFittings.real(f).sail_speed))
	s.tear = float(st.get("tear", 1.0))


# ------------------------------------------------------------------ her looks
## Other textures over her own: planks, bottom, sails and ropes. Call it after ToonMaterials.apply; calling it again changes her again.
static func dress(model: Node3D, type: String, build: Dictionary) -> void:
	var b := clean(type, build)
	if b.is_empty() and not model.has_meta("dressed"): return
	model.set_meta("dressed", true)
	var made := {}                                   # (one new material for each of hers, however many meshes share it)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count() if mi.mesh else 0:
			var src := mi.mesh.surface_get_material(i)
			if src == null: continue
			var nm := src.resource_name
			if nm.begins_with("Sail_"):
				var m := mi.get_surface_override_material(i) as ShaderMaterial
				if m == null: continue
				if not mi.has_meta("own_sail"):          # (npc ships' and the player's sails are each their own already; a moored ship's are not)
					m = m.duplicate()
					mi.set_surface_override_material(i, m)
					mi.set_meta("own_sail", true)
				var look: Variant = option("sail", b.get("sail", "")).look
				m.set_shader_parameter("cloth", String(look) != "")
				if String(look) != "": m.set_shader_parameter("cloth_map", load(LOOKS + "cloth_%s.png" % look))
			elif nm == "Hull" or nm.begins_with("Rope"):
				if not made.has(src): made[src] = _planks(src, type, b) if nm == "Hull" else _rope(src, b)
				mi.set_surface_override_material(i, made[src])
	for r: Node in model.find_children("*", "", true, false):
		if r is ShipRopes: r.colour(rope_colour(b))
		elif r is OarBank: r.rebuilt()
		elif r is ShipGuns: r.rebuilt(str(b) if not b.is_empty() else "")


static func rope_colour(b: Dictionary) -> Color:
	var c: Variant = option("rope", b.get("rope", "")).look
	return Color(c[0], c[1], c[2]) if c is Array else ShipRopes.HEMP


static func _rope(src: Material, b: Dictionary) -> Material:
	var m := ToonMaterials.convert_material(src)
	if not b.has("rope") or not option("rope", b.rope).look is Array: return m
	m = m.duplicate()
	m.set_shader_parameter("albedo", rope_colour(b))
	return m


static func _planks(src: Material, type: String, b: Dictionary) -> Material:
	var m := ToonMaterials.convert_material(src)
	if not b.has("wood") and not b.has("bottom"): return m
	m = m.duplicate()
	m.shader = SHIP
	if b.has("wood"):
		m.set_shader_parameter("wood", true)
		m.set_shader_parameter("wood_map", load(LOOKS + "planks_%s_%d.png" % [option("wood", b.wood).look, int(data().layouts[type])]))
	if b.has("bottom"):
		m.set_shader_parameter("bottom", true)
		m.set_shader_parameter("bottom_map", load(LOOKS + "bottom_%s.png" % option("bottom", b.bottom).look))
	return m
