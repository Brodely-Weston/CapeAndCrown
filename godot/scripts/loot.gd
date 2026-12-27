extends Node
## Stage 2.39: what is left floating where a ship went down (autoload "Loot"): her cargo, and of a corsair sunk by the captain or by one of his ships a battle trophy besides. It drifts with
## the current for some minutes. Whoever comes slowly alongside with room in the hold may have it: the captain, his other ships, and corsairs (Lairs). scripts/loot_view.gd draws it.

signal changed
signal told(text: String)

const LASTS := 420.0                 # seconds afloat
const REACH := 32.0                  # metres from the ship's side
const SLOW := 11.0                   # no faster than this (world units a second; some five and a half knots), or it can't be got aboard

var items: Array = []                # {id, pos, goods: {}, left, L}
var _next := 1
var _t := 0.0
var _full := -100.0


func _ready() -> void:
	Merchants.ship_sunk.connect(_on_sunk)


func new_game() -> void:
	items = []
	changed.emit()


func drop(pos: Vector2, goods: Dictionary, L := 18.0) -> void:
	var g := {}
	for k: String in goods: if float(goods[k]) >= 1.0: g[k] = floorf(float(goods[k]))
	if g.is_empty(): return
	items.append({"id": _next, "pos": pos, "goods": g, "left": LASTS, "L": L})
	_next += 1
	changed.emit()


func _on_sunk(f: Dictionary, s: Dictionary, _cause: String) -> void:
	var goods := {}
	match String(f.get("role", "")):
		"pirate":
			goods = share(f, s, f.get("booty", {}))
			if Skills.by_us(s): goods.trophy = 3 if f.get("bounty", false) else 1
		"patrol":
			if f.has("venture"): goods = share(f, s, f.get("booty", {}))
			else: goods = {"food": randi_range(1, 4), "water": randi_range(1, 4)}
		"trade":
			if not s.get("escort", false):
				goods = share(f, s, f.get("cargo", {}))
				f.loaded_cap = maxf(0.0, float(f.get("loaded_cap", 0.0)) - float(World.ships[s.type].cargo))
		"escort": goods = (s.get("cargo", {}) as Dictionary).duplicate()
	drop(s.pos, goods, float(s.L))


## Her part, by tons, of what her fleet carries (and carries no longer).
static func share(f: Dictionary, s: Dictionary, cargo: Dictionary) -> Dictionary:
	var tons := float(s.tons)
	for o: Dictionary in f.ships: if not is_same(o, s) and o.state != "sinking" and not o.get("escort", false): tons += float(o.tons)
	var out := {}
	for g: String in cargo.keys():
		var q := floorf(float(cargo[g]) * float(s.tons) / tons + 0.001)
		if q <= 0.0: continue
		out[g] = q
		cargo[g] = float(cargo[g]) - q
		if float(cargo[g]) <= 0.001: cargo.erase(g)
	return out


## Whatever of it there is room for, off item k. Trophies first, then what is worth most.
func take(k: int, room: float) -> Dictionary:
	var it: Dictionary = items[k]
	var order: Array = it.goods.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return float(Economy.goods[a].base) + (1e6 if a == "trophy" else 0.0) > float(Economy.goods[b].base) + (1e6 if b == "trophy" else 0.0))
	var got := {}
	for g: String in order:
		var n := minf(float(it.goods[g]), floorf(room + 0.001))
		if n <= 0.0: break
		got[g] = n
		room -= n
		it.goods[g] = float(it.goods[g]) - n
		if float(it.goods[g]) <= 0.0: it.goods.erase(g)
	if it.goods.is_empty(): items.remove_at(k)
	if not got.is_empty(): changed.emit()
	return got


## The nearest to a place, within `reach`: its index, or -1. ok: Callable(item) -> bool.
func nearest(pos: Vector2, reach: float, ok := Callable()) -> int:
	var best := -1
	var bd := reach
	for k in items.size():
		var d := (items[k].pos as Vector2).distance_to(pos)
		if d <= bd and (not ok.is_valid() or ok.call(items[k])):
			bd = d
			best = k
	return best


static func text(goods: Dictionary) -> String:
	return ", ".join(goods.keys().map(func(g: String) -> String: return "%d %s" % [int(goods[g]), Economy.good_name(g).to_lower()]))


func _process(delta: float) -> void:
	if items.is_empty(): return
	_t += delta
	if _t < 0.5: return
	var dt := _t
	_t = 0.0
	for k in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[k]
		it.left = float(it.left) - dt
		if float(it.left) <= 0.0:
			items.remove_at(k)
			changed.emit()
			continue
		var c := World.current_at(it.pos.x, it.pos.y)
		var q: Vector2 = it.pos + c * dt * 0.7
		if World.height_at(q.x, q.y) < -1.0: it.pos = q
	var pl := Merchants.player
	if pl and is_instance_valid(pl) and not pl.docked and not pl.wrecked and not pl.held and absf(pl.speed) <= SLOW:
		var at := Vector2(pl.position.x, pl.position.z)
		var k := nearest(at, REACH + float(pl.length) * 0.5)
		if k >= 0:
			var got := take(k, Economy.hold_free())
			if got.is_empty():
				if Time.get_ticks_msec() / 1000.0 - _full > 25.0:
					_full = Time.get_ticks_msec() / 1000.0
					told.emit("There are goods in the water here, and no room for them in the hold.")
			else:
				for g: String in got: Game.cargo[g] = Economy.carried(g) + float(got[g])
				Economy.player_money_changed.emit()
				Quests.note("salvage", {})
				told.emit("Hauled aboard: %s." % text(got))
	for s: Dictionary in Fleet.ships:
		if s.state == "sinking" or s.has("away") or items.is_empty(): continue
		var k := nearest(s.pos, REACH + float(s.L) * 0.5)
		if k < 0: continue
		var got := take(k, float(Fleet.capacity(s)) - Fleet.hold_used(s))
		if got.is_empty(): continue
		for g: String in got: s.cargo[g] = float(s.cargo.get(g, 0.0)) + float(got[g])
		told.emit("The %s hauls aboard: %s." % [String(s.name), text(got)])
		Fleet.changed.emit()
