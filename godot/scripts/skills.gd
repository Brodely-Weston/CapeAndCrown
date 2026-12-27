extends Node
## Stage 2.39: what the captain has learnt (autoload "Skills"; data/skills.json): three trees -- adventure, trade, combat -- each with experience of its own, levels, and a point a level to
## put into its small passive skills. gain() is how the rest of the game says that something was learnt from; bonus()/factor() what it comes to. All of it is meant to stay small beside a
## good crew and good officers.

signal changed
signal told(text: String)

var D: Dictionary
var xp := {}                    # tree -> experience
var ranks := {}                 # node -> points in it
var seen := {}                  # "x:y" -> true: the waters he has been in (squares of data xp.cell_size)
var basis := {}                 # good -> what a unit of it aboard cost him, on average
var _t := 0.0


func _init() -> void:
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills.json"))


func _ready() -> void:
	new_game()
	Combat.struck.connect(func(_at: Vector3, _hull: float, _crew: int, _rig: float, _on_player: bool, by_player: bool): if by_player: gain("combat", float(D.xp.hit), false))
	Merchants.ship_sunk.connect(func(f: Dictionary, s: Dictionary, _cause: String):
		if by_us(s) and not f.get("role", "") in ["escort"] and not f.has("venture"): gain("combat", float(D.xp.sunk[0]) + float(D.xp.sunk[1]) * sqrt(float(s.tons))))


## Was it our guns that did it (within the last four minutes)?
static func by_us(s: Dictionary) -> bool:
	return Time.get_ticks_msec() - int(s.get("our_shot", -1000000)) < 240000


func new_game() -> void:
	xp = {"adventure": 0.0, "trade": 0.0, "combat": 0.0}
	ranks = {}
	seen = {}
	basis = {}
	changed.emit()


func save_state() -> Dictionary:
	return {"xp": xp, "ranks": ranks, "seen": seen.keys(), "basis": basis}


func load_state(d: Dictionary) -> void:
	new_game()
	for t: String in d.get("xp", {}): if xp.has(t): xp[t] = float(d.xp[t])
	for n: String in d.get("ranks", {}): if D.nodes.has(n): ranks[n] = mini(int(d.ranks[n]), int(D.nodes[n].max))
	for k in d.get("seen", []): seen[k] = true
	for g: String in d.get("basis", {}): basis[g] = float(d.basis[g])
	changed.emit()


## Experience it takes from nothing to this level.
func total(level_: int) -> float:
	var s := 0.0
	for k in level_: s += float(D.need) * pow(float(D.growth), k)
	return s


func level(tree: String) -> int:
	var n := 0
	while n < int(D.top) and float(xp[tree]) >= total(n + 1) - 0.001: n += 1
	return n


## How far on the way to the next level: [have, need] ([0, 0] at the top).
func progress(tree: String) -> Array:
	var n := level(tree)
	return [0.0, 0.0] if n >= int(D.top) else [float(xp[tree]) - total(n), total(n + 1) - total(n)]


func points(tree: String) -> int:
	var used := 0
	for n: String in D.trees[tree].nodes: used += int(ranks.get(n, 0))
	return level(tree) - used


func gain(tree: String, x: float, say := true) -> void:
	if x <= 0.0: return
	var was := level(tree)
	xp[tree] = float(xp[tree]) + x
	var now := level(tree)
	if now > was: told.emit("You have learnt something: %s, level %d. There is a point to spend (U)." % [String(D.trees[tree].name), now])
	if say or now > was: changed.emit()


func tree_of(node: String) -> String:
	for t: String in D.trees: if node in D.trees[t].nodes: return t
	return ""


func can_learn(node: String) -> bool:
	return int(ranks.get(node, 0)) < int(D.nodes[node].max) and points(tree_of(node)) > 0


func learn(node: String) -> bool:
	if not can_learn(node): return false
	ranks[node] = int(ranks.get(node, 0)) + 1
	_apply()
	changed.emit()
	return true


func _apply() -> void:
	var pl := Merchants.player
	if pl and is_instance_valid(pl): pl.set_crew_mix(pl.crew_mix)
	Economy.player_money_changed.emit()


func bonus(key: String) -> float:
	var s := 0.0
	for n: String in ranks: if D.nodes[n].key == key: s += float(D.nodes[n].each) * int(ranks[n])
	return s


func factor(key: String) -> float:
	return 1.0 + bonus(key)


# ------------------------------------------------------------------ what is learnt from
func new_port(p: Dictionary) -> void:
	Quests.count("ports")
	gain("adventure", float(D.xp.port.get(p.get("kind", "port"), 30)))


func bought(g: String, n: int, cost: int) -> void:
	var had := Economy.carried(g) - n
	basis[g] = (float(basis.get(g, Economy.goods[g].base)) * maxf(0.0, had) + cost) / maxf(1.0, maxf(0.0, had) + n)


## Sold: what it brought over what it cost him. (What he never bought -- a prize's cargo, wreckage -- is reckoned at its ordinary price.)
func sold(g: String, n: int, got: int) -> void:
	Quests.count("profit", got - float(basis.get(g, Economy.goods[g].base)) * n)
	profit(got - float(basis.get(g, Economy.goods[g].base)) * n)


func profit(ducats: float, share := 1.0) -> void:
	if ducats > 0.0: gain("trade", float(D.xp.profit[0]) * pow(ducats, float(D.xp.profit[1])) * share)


func taken(tons: float) -> void:
	gain("combat", float(D.xp.taken[0]) + float(D.xp.taken[1]) * sqrt(tons))


func _process(delta: float) -> void:
	_t += delta
	if _t < 2.0: return
	_t = 0.0
	var pl := Merchants.player
	if pl == null or not is_instance_valid(pl) or not Game.at_sea: return
	var c := float(D.xp.cell_size)
	var k := "%d:%d" % [floori(World.wrap_x(pl.position.x) / c), floori(pl.position.z / c)]
	if seen.has(k): return
	seen[k] = true
	if seen.size() > 1: gain("adventure", float(D.xp.cell))
