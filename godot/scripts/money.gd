extends Node
## Stage 2.86 (autoload "Money"): every sort of money but the ducats in his purse (Game.gold), which all the rest are reckoned in.
##   the moneys      data/currencies.json: what passes where. He carries them among his belongings (Inventory, as "coin:<id>")
##   their rates     each wanders from day to day, and a changer's own price moves with what one changes there
##   markets         pay and be paid in the money of the place, or in ducats with something put on for the trouble
##   barter          where there is no money: goods for goods, by what they have need of. What he gives over and above is remembered (tally)
##   banks           money left with a nation's banks for interest, and money borrowed of them, by his fame and his standing there
## The numbers are in data/bank.json.

signal changed

var D: Dictionary                # data/currencies.json: currencies
var B: Dictionary                # data/bank.json
var drift := {}                  # money -> log of its rate against what it is worth in the ordinary way
var news := {}                   # money -> {text, day}
var push := {}                   # "port:money" -> log of what his own dealings have done to the price there
var spent := {}                  # port -> [day, ducats' worth changed there that day]
var tally := {}                  # port -> ducats' worth they owe him, where they barter
var helped := {}                 # port -> the day they fed him for nothing
var savings := {}                # nation -> {"call": ducats, "bound": [{sum, rate, from, days}]}
var loans := {}                  # nation -> {sum, owed, rate, from, due, credit}
var closed := {}                 # nation -> the day they will lend to him again
var in_ducats := true            # how he pays at a market
var _of_nation := {}
var _of_port := {}
var _homes := {}                 # money -> [Vector2]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data/currencies.json"))
	B = JSON.parse_string(FileAccess.get_file_as_string("res://data/bank.json"))
	for id: String in D.currencies:
		for n: String in D.currencies[id].nations: _of_nation[n] = id
		for p: String in D.currencies[id].ports: _of_port[p] = id
	for p: String in D.barter.ports: _of_port[p] = ""
	_rng.randomize()
	Game.day_changed.connect(_day)
	start_rates()


func new_game() -> void:
	for d: Dictionary in [push, spent, tally, helped, savings, loans, closed]: d.clear()
	in_ducats = true
	start_rates()
	changed.emit()


func start_rates() -> void:
	drift = {}
	news = {}
	for id: String in D.currencies: if id != "ducat": drift[id] = clampf(_rng.randfn(0.0, 0.045), -0.12, 0.12)


func save_state() -> Dictionary:
	return {"drift": drift, "news": news, "push": push, "spent": spent, "tally": tally, "helped": helped, "savings": savings, "loans": loans, "closed": closed, "in_ducats": in_ducats}


func load_state(d: Dictionary) -> void:
	new_game()
	for id: String in d.get("drift", {}): if drift.has(id): drift[id] = float(d.drift[id])
	news = d.get("news", {})
	push = d.get("push", {})
	spent = d.get("spent", {})
	tally = d.get("tally", {})
	helped = d.get("helped", {})
	savings = d.get("savings", {})
	loans = d.get("loans", {})
	closed = d.get("closed", {})
	in_ducats = bool(d.get("in_ducats", true))
	changed.emit()


# ------------------------------------------------------------------ the moneys
func coin(id: String) -> Dictionary: return D.currencies.get(id, {})


## The money of a place; "" where they barter.
func of(port_id: String) -> String:
	if _of_port.has(port_id): return _of_port[port_id]
	return _of_nation.get(World.port_by_id(port_id).get("nation", ""), "")


func barters(port_id: String) -> bool: return of(port_id) == ""


func item_id(id: String) -> String: return "coin:" + id


func have(id: String) -> int: return Game.gold if id == "ducat" else Inventory.count(item_id(id))


func named(id: String, n: int) -> String: return "%s %s" % [PortScreen._thousands(n), coin(id).name if n == 1 else coin(id).plural]


## As the belongings have it (Inventory.item).
func as_item(id: String) -> Dictionary:
	var c := coin(id)
	return {"name": _cap(c.name), "cat": "coin", "stack": 10000, "price": 0, "text": c.text, "effect": {}, "icon": "coin_" + id, "model": "res://assets/coins/%s.glb" % id}


static func _cap(s: String) -> String: return s.left(1).to_upper() + s.substr(1)


func model(id: String) -> String: return "res://assets/coins/%s.glb" % id


## Where one of them passes, in a few words.
func passes(id: String) -> String:
	var c := coin(id)
	var out: Array = (c.nations as Array).filter(func(n: String) -> bool: return World.ports.any(func(p: Dictionary) -> bool: return p.nation == n)).map(func(n: String) -> String: return TownNames.the_realm(n))
	for p: String in c.ports: out.append(World.port_by_id(p).name)
	if out.size() > 6: out = out.slice(0, 5) + ["%d other countries" % (out.size() - 5)]
	return ", ".join(out)


## What is to be said of one among his belongings.
func about(id: String) -> Array:
	var k := roundi(lean(id) * 100.0)
	return ["Worth %s ducats today%s" % [short(rate(id)) if rate(id) >= 0.1 else "%.3f" % rate(id), "" if k == 0 else " (%d%% %s the ordinary)" % [absi(k), "over" if k > 0 else "under"]], "Passes in %s" % passes(id)]


## His purse, as if it were one of his belongings: how much of it, and what is his or theirs elsewhere.
func of_purse() -> String:
	var out: Array = []
	for n: String in savings: out.append("%s left with %s, in %s" % [PortScreen._thousands(int(balance(n))), house(n), TownNames.the_realm(n)])
	for n: String in loans: out.append("%s owed to %s, in %s (%s)" % [PortScreen._thousands(int(ceil(float(loans[n].owed)))), house(n), TownNames.the_realm(n), BankCounter.due_words(n)])
	return "\n".join(out)


# ------------------------------------------------------------------ rates
## Ducats to one of them today.
func rate(id: String) -> float: return 1.0 if id == "ducat" else float(coin(id).worth) * exp(float(drift.get(id, 0.0)))


## By how much it stands above its ordinary worth, or below (0.05: five in the hundred).
func lean(id: String) -> float: return exp(float(drift.get(id, 0.0))) - 1.0


func _day(day: int) -> void:
	var w: Dictionary = B.drift
	for id: String in drift:
		drift[id] = clampf(float(drift[id]) * (1.0 - float(w.back)) + _rng.randfn(0.0, float(w.step)), -float(w.most), float(w.most))
		if news.has(id) and day - int(news[id].day) > 12: news.erase(id)
	if _rng.randf() < float(w.event):
		var id: String = drift.keys()[_rng.randi() % drift.size()]
		var up := _rng.randf() < 0.5
		drift[id] = clampf(float(drift[id]) + _rng.randf_range(w.size[0], w.size[1]) * (1.0 if up else -1.0), -float(w.most), float(w.most))
		var lines: Array = B.news["up" if up else "down"]
		news[id] = {"text": _cap(String(lines[_rng.randi() % lines.size()]) % coin(id).plural), "day": day}
	for k: String in push.keys():
		push[k] = float(push[k]) * (1.0 - float(B.change.forget))
		if absf(push[k]) < 0.001: push.erase(k)
	_banks(day)
	changed.emit()


# ------------------------------------------------------------------ changing it
func changer(port_id: String) -> bool: return not barters(port_id)


## The changer's cut.
func cut(port_id: String, id: String) -> float:
	var c: Dictionary = B.change
	var k := float(c.own)
	if of(port_id) != id:
		k = float(c.strange)
		if id != "ducat": k += float(c.far) * minf(1.0, _off(port_id, id) / float(c.reach))
	return k * (1.0 - float(c.friend) * clampf(Renown.standing(World.port_by_id(port_id).nation) / 100.0, -1.0, 1.0))


## How far it is from a port to the nearest place where a money is at home.
func _off(port_id: String, id: String) -> float:
	if not _homes.has(id):
		_homes[id] = World.ports.filter(func(p: Dictionary) -> bool: return of(p.id) == id).map(func(p: Dictionary) -> Vector2: return Vector2(p.dock[0], p.dock[1]))
	var d: Array = World.port_by_id(port_id).dock
	var best := INF
	for h: Vector2 in _homes[id]: best = minf(best, h.distance_to(Vector2(d[0], d[1])))
	return best


## What a changer has in his trays: the money of the place, that of the countries nearest, and whatever one brings him.
func offered(port_id: String) -> Array:
	var own := of(port_id)
	if own == "": return []
	var near: Array = drift.keys().filter(func(id: String) -> bool: return id != own and _off(port_id, id) < float(B.change.reach))
	near.sort_custom(func(a: String, b: String) -> bool: return _off(port_id, a) < _off(port_id, b))
	if World.port_by_id(port_id).kind == "village": near = []
	var out: Array = ([] if own == "ducat" else [own]) + near.slice(0, 5)
	for s: Dictionary in Inventory.stacks:
		if String(s.id).begins_with("coin:") and not s.id.substr(5) in out: out.append(s.id.substr(5))
	return out


func _depth(port_id: String) -> float: return float(B.change.depth[World.port_by_id(port_id).get("kind", "port")])


## Ducats' worth he can still change there today.
func left_today(port_id: String) -> int:
	var s: Array = spent.get(port_id, [-1, 0])
	return maxi(0, int(_depth(port_id) * float(B.change.day)) - (int(s[1]) if int(s[0]) == Game.day else 0))


## Ducats asked for n of a money (buy), or given for them. His price goes against one as one goes on.
func quote(port_id: String, id: String, n: int, buy: bool) -> int:
	if n <= 0: return 0
	var k := push_of(port_id, id)
	var flat := n * rate(id) * exp(k)
	var way := 1.0 if buy else -1.0
	var moved := flat / _depth(port_id)
	var d := flat * exp(way * moved * 0.5) * (1.0 + way * cut(port_id, id))
	return int(ceil(d - 0.001)) if buy else int(floor(d + 0.001))


func push_of(port_id: String, id: String) -> float: return float(push.get(port_id + ":" + id, 0.0))


## The most of a money that so many ducats will buy there.
func worth_of(port_id: String, id: String, ducats: int) -> int:
	var lo := 0
	var hi := int(ducats / rate(id) * 1.6) + 2
	while lo < hi:
		var m := (lo + hi + 1) / 2
		if quote(port_id, id, m, true) <= ducats: lo = m
		else: hi = m - 1
	return lo


## "" if it is done.
func change(port_id: String, id: String, n: int, buy: bool) -> String:
	var d := quote(port_id, id, n, buy)
	if n <= 0 or d <= 0: return "That comes to less than a ducat."
	if d > left_today(port_id): return "He hasn't so much in the house. Come back tomorrow for the rest."
	if buy:
		if d > Game.gold: return "Not enough ducats."
		if Inventory.room(item_id(id)) < n: return "Nowhere left to put them."
		Game.gold -= d
		Inventory.add(item_id(id), n)
	else:
		if not Inventory.remove(item_id(id), n): return "You haven't so many."
		Game.gold += d
	var key := port_id + ":" + id
	push[key] = push_of(port_id, id) + n * rate(id) / _depth(port_id) * (1.0 if buy else -1.0)
	var s: Array = spent.get(port_id, [-1, 0])
	spent[port_id] = [Game.day, (int(s[1]) if int(s[0]) == Game.day else 0) + d]
	Quests.note("change", {"port": port_id, "money": id, "n": n})
	changed.emit()
	Economy.player_money_changed.emit()
	return ""


# ------------------------------------------------------------------ at a market, where there is money
## What is put on there for being paid in ducats, or kept back for paying in them.
func over(port_id: String) -> float:
	var id := of(port_id)
	if id in ["", "ducat"]: return 0.0
	return float(B.change.over[0 if coin(id).metal == "gold" and float(coin(id).worth) > 0.5 else 1])


## The money he deals in there: the one of the place, or ducats.
func paying(port_id: String) -> String: return "ducat" if in_ducats or of(port_id) in ["", "ducat"] else of(port_id)


## A sum in ducats, in the money he deals in there. up: to pay, otherwise to be paid.
func asked(port_id: String, d: float, up := true) -> float:
	var id := paying(port_id)
	if id == "ducat": return d * (1.0 + over(port_id) * (1.0 if up else -1.0))
	return d / rate(id)


static func short(v: float) -> String: return PortScreen._thousands(roundi(v)) if v >= 99.5 or absf(v - roundf(v)) < 0.005 else ("%.1f" % v if v >= 9.95 else "%.2f" % v)


## What he can spend there, in ducats before anything is put on.
func funds(port_id: String) -> float:
	var id := paying(port_id)
	return Game.gold / (1.0 + over(port_id)) if id == "ducat" else have(id) * rate(id)


## Economy.player_buy in the money he deals in. Returns how many were bought.
func buy_goods(port_id: String, g: String, n: int) -> int:
	n = mini(n, int(floor(Economy.hold_free() + 0.001)))
	n = mini(n, Economy.affordable(port_id, g, funds(port_id), n))
	if n <= 0: return 0
	var d := Economy.quote_buy(port_id, g, n)
	var id := paying(port_id)
	if id == "ducat":
		Game.gold -= mini(roundi(d * over(port_id)), maxi(0, Game.gold - d))
		return Economy.player_buy(port_id, g, n)
	var coins := mini(have(id), int(ceil(d / rate(id) - 0.0001)))
	Inventory.remove(item_id(id), coins)
	Game.gold += d + maxi(0, int(floor(coins * rate(id) - d + 0.001)))          # (the change is given in ducats, where a coin is worth more than one)
	return Economy.player_buy(port_id, g, n)


func sell_goods(port_id: String, g: String, n: int) -> int:
	var was := Game.gold
	n = Economy.player_sell(port_id, g, n)
	var got := Game.gold - was
	if got <= 0: return n
	var id := paying(port_id)
	if id == "ducat": Game.gold -= roundi(got * over(port_id))
	else:
		var coins := int(floor(got / rate(id) + 0.0001))
		coins = Inventory.add(item_id(id), coins)
		Game.gold -= mini(got, int(ceil(coins * rate(id) - 0.5)))
	Economy.player_money_changed.emit()
	return n


# ------------------------------------------------------------------ where there is none
## What they are asking for just now, besides what they always want: the same for some days.
func asking(port_id: String) -> Array:
	var p := World.port_by_id(port_id)
	var b: Dictionary = B.barter
	var of_: Array = p.demand.keys().filter(func(g: String) -> bool: return Economy.trades(port_id, g) and not g in p.sells)
	if of_.size() < int(b.count): of_ = Economy.order.filter(func(g: String) -> bool: return Economy.trades(port_id, g) and not g in p.sells and g != "trophy")
	of_.sort_custom(func(a: String, c: String) -> bool: return hash("%s%s%d" % [port_id, a, Game.day / int(b.days)]) < hash("%s%s%d" % [port_id, c, Game.day / int(b.days)]))
	return of_.slice(0, int(b.count))


## What they make of a thing, times its price, with so many more of it in their stores; 0: they won't have it.
func need(port_id: String, g: String, more := 0.0, asks: Array = asking(port_id)) -> float:
	var p := World.port_by_id(port_id)
	if not Economy.trades(port_id, g) or g in p.sells or g == "water": return 0.0
	var b: Dictionary = B.barter
	var r := (Economy.stock(port_id, g) + more) / maxf(1.0, float(Economy._eq[port_id][g]))
	if r >= float(b.full): return 0.0
	return float(b.asked if g in asks else (b.wanted if p.demand.has(g) or g in b.prized else b.common)) * clampf(1.3 - 0.3 * r, 0.6, 1.2)


func need_word(port_id: String, g: String) -> String:
	if not Economy.trades(port_id, g) or g == "water": return "no use for it"
	if g in World.port_by_id(port_id).sells: return "they have their own"
	if need(port_id, g) <= 0.0: return "they have all they can use"
	if g in asking(port_id): return "they are asking for it"
	return "wanted" if World.port_by_id(port_id).demand.has(g) or g in B.barter.prized else "it will do"


## What they will give him credit for, for n of a thing.
func give_value(port_id: String, g: String, n: int) -> int:
	var st := Economy.stock(port_id, g)
	var asks := asking(port_id)
	var total := 0.0
	for i in n: total += float(Economy.goods[g].base) * Economy._factor(port_id, g, st + 1.0 + i) * Economy.SELL_SPREAD * need(port_id, g, float(i), asks)
	return int(floor(total + 0.001))


## ... and how many they would take at all.
func give_most(port_id: String, g: String) -> int:
	if need(port_id, g) <= 0.0: return 0
	return mini(Economy.sellable(g), int(ceil(float(Economy._eq[port_id][g]) * float(B.barter.full) - Economy.stock(port_id, g))))


## What they reckon n of their own things at. Water is anybody's.
func take_value(port_id: String, g: String, n: int) -> int: return 0 if g == "water" else Economy.quote_buy(port_id, g, n)


## ... and how many they will part with: of what they make, and of food, so long as they have enough themselves.
func take_most(port_id: String, g: String) -> int:
	var st := Economy.stock(port_id, g)
	if g == "food": st -= float(B.barter.keep_food) * float(Economy._eq[port_id][g])
	return maxi(0, int(floor(st)))


func owed_here(port_id: String) -> int: return int(tally.get(port_id, 0))


## Why they won't do it ("" if they will). give, take: good -> units.
func why_not_barter(port_id: String, give: Dictionary, take: Dictionary) -> String:
	var g_ := 0
	var t_ := 0
	var room := Economy.hold_free()
	for g: String in give:
		if int(give[g]) > give_most(port_id, g): return "They won't take so much %s." % Economy.good_name(g).to_lower()
		g_ += give_value(port_id, g, int(give[g]))
		room += int(give[g])
	for g: String in take:
		if int(take[g]) > take_most(port_id, g): return "They won't part with so much %s." % Economy.good_name(g).to_lower()
		t_ += take_value(port_id, g, int(take[g]))
		room -= int(take[g])
	if g_ + owed_here(port_id) < t_: return "They want more for it."
	if room < -0.001 and not take.is_empty(): return "There is no room for it in the hold."
	return ""


func barter(port_id: String, give: Dictionary, take: Dictionary) -> String:
	give = _some(give)
	take = _some(take)
	if give.is_empty() and take.is_empty(): return "Nothing for nothing."
	var no := why_not_barter(port_id, give, take)
	if no != "": return no
	var left := owed_here(port_id)
	var glad := 0
	for g: String in give:
		var n := int(give[g])
		var v := give_value(port_id, g, n)
		if need(port_id, g) > 1.0: glad += v
		Economy.give(port_id, g, n)
		Economy._set_cargo(g, Economy.carried(g) - n)
		Skills.sold(g, n, v)
		left += v
	for g: String in take:
		var n := int(take[g])
		var v := take_value(port_id, g, n)
		Economy.take(port_id, g, n)
		Game.cargo[g] = Economy.carried(g) + n
		if v > 0: Skills.bought(g, n, v)
		left -= v
	tally[port_id] = left
	if left <= 0: tally.erase(port_id)
	if glad >= 100 and int(helped.get("glad:" + port_id, -1)) != Game.day:          # (they think the better of who brings what they need: once a day)
		helped["glad:" + port_id] = Game.day
		Renown.add_standing(World.port_by_id(port_id).nation, float(B.barter.goodwill))
	for g: String in give: Quests.note("sell", {"port": port_id, "good": g, "n": int(give[g])})
	for g: String in take: Quests.note("buy", {"port": port_id, "good": g, "n": int(take[g])})
	changed.emit()
	Economy.player_money_changed.emit()
	return ""


static func _some(d: Dictionary) -> Dictionary:
	var out := {}
	for g: String in d: if int(d[g]) > 0: out[g] = int(d[g])
	return out


## What of his they would take against all that: what they need most first. {} if it can't be made up.
func make_up(port_id: String, take: Dictionary, give := {}) -> Dictionary:
	var want := -owed_here(port_id)
	for g: String in take: want += take_value(port_id, g, int(take[g]))
	var out: Dictionary = give.duplicate()
	for g: String in out: want -= give_value(port_id, g, int(out[g]))
	var mine: Array = Game.cargo.keys().filter(func(g: String) -> bool: return not Economy.is_supply(g) and int(take.get(g, 0)) == 0 and give_most(port_id, g) > int(out.get(g, 0)))
	mine.sort_custom(func(a: String, b: String) -> bool: return need(port_id, a) > need(port_id, b))
	for g: String in mine:
		if want <= 0: break
		var was := int(out.get(g, 0))
		var n := was
		var had := give_value(port_id, g, was)
		while n < give_most(port_id, g) and give_value(port_id, g, n) - had < want: n += maxi(1, int((want - (give_value(port_id, g, n) - had)) / float(Economy.goods[g].base) * 0.5))
		n = mini(n, give_most(port_id, g))
		out[g] = n
		want -= give_value(port_id, g, n) - had
	return out if want <= 0 else {}


## They won't see him starve: food for some days, once in a while, when he has neither food nor anything they would take.
func may_ask_help(port_id: String) -> bool:
	if not barters(port_id) or Renown.standing(World.port_by_id(port_id).nation) < -15.0: return false
	if helped.has(port_id) and Game.day - int(helped[port_id]) < int(B.barter.help_every): return false
	return Economy.days_left("food") < 3.0 and owed_here(port_id) <= 0 and not Game.cargo.keys().any(func(g: String) -> bool: return not Economy.is_supply(g) and give_most(port_id, g) > 0)


func ask_help(port_id: String) -> int:
	if not may_ask_help(port_id): return 0
	var n := mini(maxi(1, Economy.provision_need("food", float(B.barter.help_days))), int(floor(Economy.hold_free() + 0.001)))
	n = mini(n, int(Economy.stock(port_id, "food")))
	if n <= 0: return 0
	Economy.take(port_id, "food", n)
	Game.cargo["food"] = Economy.carried("food") + n
	helped[port_id] = Game.day
	Economy.player_money_changed.emit()
	return n


## Small things ashore (a meal, a bed, a stall): in ducats, or out of what they owe him where they barter.
func purse(port_id: String) -> int: return owed_here(port_id) if barters(port_id) else Game.gold


func pay(port_id: String, d: int) -> void:
	if barters(port_id): tally[port_id] = owed_here(port_id) - d
	else: Game.gold -= d
	Economy.player_money_changed.emit()


# ------------------------------------------------------------------ the banks
func bank_at(port_id: String) -> String:
	var p := World.port_by_id(port_id)
	return p.get("nation", "") if not barters(port_id) and p.get("kind", "") in ["capital", "port"] else ""


func house(nation: String) -> String: return B.houses.get(nation, B.houses[""])


## His credit with a nation's banks: 0 for none, then a step up B.credit for each.
func credit(nation: String) -> int:
	var n := 0
	if Renown.infamy >= float(B.infamy): return 0
	for c: Dictionary in B.credit:
		if Renown.fame < float(c.fame) or Renown.standing(nation) < float(c.standing): break
		n += 1
	return n


func keeps(nation: String) -> int:
	var c := credit(nation)
	return int(B.keep) if c == 0 else int(B.credit[c - 1].keep)


func owed() -> int:
	var t := 0.0
	for n: String in loans: t += float(loans[n].owed)
	return int(ceil(t - 0.001))


func saved() -> int:
	var t := 0.0
	for n: String in savings: t += balance(n)
	return int(t)


## All of his that a nation's banks hold, without the interest on what is still bound.
func balance(nation: String) -> float:
	var s: Dictionary = savings.get(nation, {})
	var t := float(s.get("call", 0.0))
	for b: Dictionary in s.get("bound", []): t += float(b.sum)
	return t


func saving_rate(nation: String, i: int) -> float: return float(B.savings[i][1]) + float(B.better) * credit(nation)


## Leave so much with them: B.savings[i].
func deposit(nation: String, i: int, n: int) -> String:
	n = mini(n, Game.gold)
	if n <= 0: return "You have nothing to leave with them."
	if Renown.refuses(nation): return "They will have nothing to do with you."
	if balance(nation) + n > keeps(nation) + 0.5: return "They will hold no more than %s ducats for you, until they think better of you." % PortScreen._thousands(keeps(nation))
	Game.gold -= n
	if not savings.has(nation): savings[nation] = {"call": 0.0, "bound": []}
	if int(B.savings[i][0]) == 0: savings[nation].call = float(savings[nation].call) + n
	else: (savings[nation].bound as Array).append({"sum": n, "rate": saving_rate(nation, i), "from": Game.day, "days": int(B.savings[i][0])})
	_told()
	return ""


func withdraw(nation: String, n: int) -> String:
	if not savings.has(nation): return "They hold nothing of yours."
	n = mini(n, int(float(savings[nation].call) + 0.001))
	if n <= 0: return "They hold nothing of yours that isn't bound."
	savings[nation].call = float(savings[nation].call) - n
	Game.gold += n
	_empty(nation)
	_told()
	return ""


## What bound money has come to, and when it is free.
func bound_worth(b: Dictionary, at_end := false) -> float: return float(b.sum) * (1.0 + float(b.rate) * (float(b.days) if at_end else clampf(float(Game.day - int(b.from)), 0.0, float(b.days))) / 30.0)


func free_in(b: Dictionary) -> int: return maxi(0, int(b.from) + int(b.days) - Game.day)


## Bound money back before its day: what he put in, and not a ducat more.
func break_bond(nation: String, i: int) -> void:
	var l: Array = savings.get(nation, {}).get("bound", [])
	if i < 0 or i >= l.size(): return
	Game.gold += int(l[i].sum)
	l.remove_at(i)
	_empty(nation)
	_told()


func _empty(nation: String) -> void:
	if savings.has(nation) and float(savings[nation].call) < 1.0 and (savings[nation].bound as Array).is_empty(): savings.erase(nation)


## The most they would lend him now (what he owes elsewhere is known, and is taken off).
func may_borrow(nation: String) -> int:
	var c := credit(nation)
	return 0 if c == 0 else maxi(0, int(B.credit[c - 1].loan) - owed())


func loan_rate(nation: String, term: int) -> float:
	var c := credit(nation)
	return 0.0 if c == 0 else float(B.credit[c - 1].rate) * float(B.terms[term][1])


## Why they won't lend him anything ("" if they will).
func why_no_loan(nation: String) -> String:
	if loans.has(nation): return "You owe them already. Pay that first."
	if closed.has(nation) and Game.day < int(closed[nation]): return "They waited for their money once. They won't lend to you again for %d days." % (int(closed[nation]) - Game.day)
	if Renown.infamy >= float(B.infamy): return "Nobody lends to a man with your name. Your infamy must be below %d." % int(B.infamy)
	if credit(nation) == 0: return "They don't know you well enough. They ask for %d fame, and a standing of %d with %s. You have %d and %d." % [int(B.credit[0].fame), int(B.credit[0].standing), TownNames.the_realm(nation), int(Renown.fame), int(Renown.standing(nation))]
	if may_borrow(nation) <= 0: return "You owe as much elsewhere as they would ever lend you."
	return ""


func borrow(nation: String, n: int, term: int) -> String:
	var no := why_no_loan(nation)
	if no != "": return no
	n = mini(n, may_borrow(nation))
	if n <= 0: return "Nothing was asked for."
	loans[nation] = {"sum": n, "owed": float(n), "rate": loan_rate(nation, term), "from": Game.day, "due": Game.day + int(B.terms[term][0]), "credit": credit(nation)}
	Game.gold += n
	_told()
	return ""


## What a loan will have come to on its day, if nothing is paid before.
func loan_end(n: float, r: float, days: int) -> int: return int(ceil(n * pow(1.0 + r / 30.0, days) - 0.001))


func repay(nation: String, n: int) -> String:
	if not loans.has(nation): return "You owe them nothing."
	var l: Dictionary = loans[nation]
	n = mini(mini(n, int(ceil(float(l.owed) - 0.001))), Game.gold)
	if n <= 0: return "Not enough ducats."
	Game.gold -= n
	l.owed = float(l.owed) - n
	if float(l.owed) <= 0.001: _clear(nation)
	_told()
	return ""


func _clear(nation: String) -> void:
	var l: Dictionary = loans[nation]
	loans.erase(nation)
	if Game.day > int(l.due): closed[nation] = Game.day + int(B.late.closed)
	elif Game.day - int(l.from) >= 30:
		Renown.add_standing(nation, float(B.paid.standing))
		Renown.add_fame(float(B.paid.fame) * int(l.credit))
		Renown.told.emit("Your debt to %s is paid, and in good time. They will speak well of you." % house(nation))


func _told() -> void:
	changed.emit()
	Economy.player_money_changed.emit()


func late(nation: String) -> int: return maxi(0, Game.day - int(loans[nation].due)) if loans.has(nation) else 0


func _banks(day: int) -> void:
	for n: String in savings.keys():
		var s: Dictionary = savings[n]
		s.call = float(s.call) * (1.0 + saving_rate(n, 0) / 30.0)
		var l: Array = s.bound
		for i in range(l.size() - 1, -1, -1):
			if free_in(l[i]) > 0: continue
			s.call = float(s.call) + bound_worth(l[i], true)
			Renown.told.emit("The %s ducats you bound with %s are free, and have come to %s." % [PortScreen._thousands(int(l[i].sum)), house(n), PortScreen._thousands(int(bound_worth(l[i], true)))])
			l.remove_at(i)
	var w: Dictionary = B.late
	for n: String in loans.keys():
		var l: Dictionary = loans[n]
		var over_ := day - int(l.due)
		l.owed = float(l.owed) * (1.0 + float(l.rate) * (float(w.rate) if over_ > 0 else 1.0) / 30.0)
		var sum := PortScreen._thousands(int(ceil(float(l.owed))))
		if over_ == -14 or over_ == -3: Renown.told.emit("You owe %s ducats to %s in %s, to be paid in %d days." % [sum, house(n), TownNames.the_realm(n), -over_])
		elif over_ == 0: Renown.told.emit("%s ducats are due to %s in %s today." % [sum, house(n), TownNames.the_realm(n)])
		elif over_ == 1:
			Renown.told.emit("You haven't paid %s. The interest is doubled, and %s will hear of it." % [house(n), TownNames.the_realm(n)])
			Renown.add_standing(n, float(w.standing))
		elif over_ > 1 and (over_ - 1) % int(w.every) == 0: Renown.add_standing(n, float(w.again))
		if over_ == int(w.purse): Renown.add_infamy(float(w.infamy))
		if over_ >= int(w.seize) and savings.has(n): _seize_savings(n)


func _seize_savings(nation: String) -> void:
	var s: Dictionary = savings[nation]
	for b: Dictionary in s.bound: s.call = float(s.call) + float(b.sum)
	s.bound = []
	var t := minf(float(s.call), float(loans[nation].owed))
	if t < 1.0: return
	s.call = float(s.call) - t
	loans[nation].owed = float(loans[nation].owed) - t
	_empty(nation)
	Renown.told.emit("%s has taken %s ducats of your savings against what you owe." % [_cap(house(nation)), PortScreen._thousands(int(t))])
	if float(loans[nation].owed) < 1.0: _clear(nation)


## He has come into port: a debt long overdue is taken out of his purse.
func docked(port_id: String) -> void:
	var n: String = World.port_by_id(port_id).get("nation", "")
	if not loans.has(n) or late(n) < int(B.late.purse) or Game.gold <= 0: return
	var t := mini(Game.gold, int(ceil(float(loans[n].owed))))
	repay(n, t)
	Renown.told.emit("The harbour master comes aboard with a paper from %s, and takes %s ducats against your debt." % [house(n), PortScreen._thousands(t)])
