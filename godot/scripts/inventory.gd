extends Node
## Stage 1.89: what the captain has about him (autoload "Inventory"): stacks of things, one to a place. What the things are, how many
## of each lie in one stack and what they do is in data/items.json. There is no limit to how many stacks of a thing he may have.
## The places come in rows of ROW, LEAST of them to begin with; when the last is filled there is another row, up to MOST -- far more
## than anybody comes to carry, but an end to it.

signal changed

const FILE := "res://data/items.json"
const ROW := 6
const LEAST := 24
const MOST := 1200

var D: Dictionary
var stacks: Array = []               # [{id, n}], in the order they lie
var share := 1.0                     # of the price, from who is selling to him now (Stage 2.55: Friends.share)
var sold := {}                       # "day:shop:item" -> bought there that day


func _ready() -> void:
	D = JSON.parse_string(FileAccess.get_file_as_string(FILE))


func new_game() -> void:
	stacks = []
	sold = {}
	add("bread", 2)                  # (what was in the house)
	add("water", 1)


func save_state() -> Dictionary:
	return {"stacks": stacks, "sold": sold}


func load_state(d: Dictionary) -> void:
	stacks = []
	for s: Dictionary in d.get("stacks", []):
		if known(s.id): stacks.append({"id": String(s.id), "n": int(s.n)})
	sold = (d.get("sold", {}) as Dictionary).duplicate()
	changed.emit()


# ------------------------------------------------------------------ things
func known(id: String) -> bool:
	return D.items.has(id) or id.begins_with("good:") and Friends.GOODS.has(id.substr(5)) or id.begins_with("coin:") and not Money.coin(id.substr(5)).is_empty()


func item(id: String) -> Dictionary:
	if id.begins_with("good:"):                      # (Stage 2.55: measures out of the hold)
		if not _goods.has(id): _goods[id] = Friends.good_item(id.substr(5))
		return _goods[id]
	if id.begins_with("coin:"):                      # (Stage 2.86: money of other countries)
		if not _goods.has(id): _goods[id] = Money.as_item(id.substr(5))
		return _goods[id]
	return D.items.get(id, {"name": id, "cat": "papers", "stack": 1, "price": 0, "text": "", "effect": {}})


static var _goods := {}
static var _icons := {}
func icon(id: String) -> Texture2D:
	var f := "res://assets/items/%s.png" % item(id).get("icon", id)
	if not _icons.has(f): _icons[f] = load(f) if ResourceLoader.exists(f) else null
	return _icons[f]


## The places there are to fill now: a row more than is full.
func places() -> int:
	return clampi((stacks.size() / ROW + 1) * ROW, LEAST, MOST)


func count(id: String) -> int:
	var n := 0
	for s: Dictionary in stacks:
		if s.id == id: n += int(s.n)
	return n


## How many more of a thing there is room for.
func room(id: String) -> int:
	var each := int(item(id).stack)
	var n := (MOST - stacks.size()) * each
	for s: Dictionary in stacks:
		if s.id == id: n += each - int(s.n)
	return n


## Put n of a thing by: onto the stacks of it there are, then on new ones. Returns how many went in.
func add(id: String, n := 1) -> int:
	if not known(id) or n <= 0: return 0
	var each := int(item(id).stack)
	var left := n
	for s: Dictionary in stacks:
		if s.id != id: continue
		var t := mini(left, each - int(s.n))
		s.n = int(s.n) + t
		left -= t
	while left > 0 and stacks.size() < MOST:
		var t := mini(left, each)
		stacks.append({"id": id, "n": t})
		left -= t
	changed.emit()
	return n - left


## Take n of a thing out, from the last stack back. False (and nothing taken) if there aren't so many.
func remove(id: String, n := 1) -> bool:
	if n <= 0 or count(id) < n: return false
	for i in range(stacks.size() - 1, -1, -1):
		if stacks[i].id == id: n -= _take(i, n)
		if n <= 0: break
	changed.emit()
	return true


func _take(i: int, n: int) -> int:
	var t := mini(n, int(stacks[i].n))
	stacks[i].n = int(stacks[i].n) - t
	if int(stacks[i].n) <= 0: stacks.remove_at(i)
	return t


## In order of kind, then as the list has them, and the odd stacks put together.
func tidy() -> void:
	var all := {}
	for s: Dictionary in stacks: all[s.id] = int(all.get(s.id, 0)) + int(s.n)
	var cats: Array = (D.categories as Array).map(func(c: Array) -> String: return c[0])
	var order: Array = D.items.keys()
	var ids: Array = all.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ca := cats.find(item(a).cat)
		var cb := cats.find(item(b).cat)
		return ca < cb if ca != cb else (order.find(a) < order.find(b) if order.find(a) != order.find(b) else a < b))
	stacks = []
	for id: String in ids:
		var left: int = all[id]
		while left > 0:
			stacks.append({"id": id, "n": mini(left, int(item(id).stack))})
			left -= int(item(id).stack)
	changed.emit()


## Eat it, drink it, put it on, copy it out: one from stack i. Returns what is to be said, and whether anything came of it.
func use(i: int) -> Dictionary:
	if i < 0 or i >= stacks.size(): return {"done": false, "text": ""}
	var id: String = stacks[i].id
	var r: Dictionary = Captain.apply(item(id))
	if r.done:
		_take(i, 1)
		changed.emit()
		Quests.note("use", {"item": id})
	return r


func throw_away(i: int, n := 1) -> void:
	if i < 0 or i >= stacks.size() or item(stacks[i].id).get("keep", false): return
	_take(i, n)
	changed.emit()


## What a thing does, in a line or two.
func effects(id: String) -> Array:
	var e: Dictionary = item(id).get("effect", {})
	var out: Array = []
	if id.begins_with("coin:"): return Money.about(id.substr(5))
	if not (item(id).get("gift", []) as Array).is_empty(): out.append("A present for who is fond of %s" % Friends._list(item(id).gift).replace(", ", " or "))
	if e.has("food"): out.append("Food for %d hours" % int(e.food))
	if e.has("drink"): out.append("Drink for %d hours" % int(e.drink))
	if e.has("health"): out.append("Health +%d" % int(e.health))
	if e.has("stamina"): out.append("Stamina +%d" % int(e.stamina))
	if e.get("dress", false): out.append("Dresses wounds")
	for k: String in e.get("cure", []): out.append("Cures %s" % String(D.ills[k].name).to_lower())
	if e.has("chart"):
		var names: Array = (e.chart as Array).map(func(p: String) -> String: return World.port_by_id(p).name)
		out.append("Marks %d ports on your chart: %s" % [names.size(), ", ".join(names)])
	return out


func verb(id: String) -> String:
	var it := item(id)
	return {"food": "Eat", "drink": "Drink", "medicine": "Use", "chart": "Copy into your chart"}.get(it.cat, "") if not (it.get("effect", {}) as Dictionary).is_empty() else ""


# ------------------------------------------------------------------ buying (scripts/shop_panel.gd)
## What a shop has out today: [[item, how many are left]].
func stock(shop: String) -> Array:
	return (D.shops[shop].stock as Array).map(func(s: Array) -> Array: return [s[0], maxi(0, int(s[1]) - int(sold.get(_key(shop, s[0]), 0)))])


func _key(shop: String, id: String) -> String:
	return "%d:%s:%s" % [Game.day, shop, id]


func price(id: String) -> int:
	return maxi(1, roundi(float(item(id).price) * share))


## Why he can't buy n of it ("" if he can).
func why_not_buy(shop: String, id: String, n: int) -> String:
	for s: Array in stock(shop):
		if s[0] != id: continue
		if int(s[1]) < n: return "Sold out today." if int(s[1]) == 0 else "Only %d left today." % int(s[1])
		if Money.purse(Game.port_id) < n * price(id): return "Not enough ducats." if not Money.barters(Game.port_id) else "They take no money. Trade them something out of your hold first, at the market."
		if room(id) < n: return "Nowhere left to put it."
		var c: Array = item(id).effect.get("chart", [])
		if not c.is_empty() and c.all(Game.knows): return "All of it is on your chart already."
		if not c.is_empty() and count(id) > 0: return "You have one."
		return ""
	return "Not sold here."


func buy(shop: String, id: String, n: int) -> bool:
	if why_not_buy(shop, id, n) != "": return false
	Money.pay(Game.port_id, n * price(id))
	add(id, n)
	for k: String in sold.keys():                       # (yesterday's trade is forgotten)
		if not k.begins_with("%d:" % Game.day): sold.erase(k)
	sold[_key(shop, id)] = int(sold.get(_key(shop, id), 0)) + n
	Economy.player_money_changed.emit()
	Quests.note("buy_item", {"shop": shop, "item": id, "n": n})
	return true
