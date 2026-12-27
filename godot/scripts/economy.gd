extends Node
## The economy (autoload "Economy", Stage 1.21). One currency everywhere for now: the ducat.
##
## Every settlement — walkable or not yet — has a market (Stage 1.27: tools/data/build_trade.py). It deals in food and
## water, in every general good (grain, salt, fish, timber...; data/goods.json kind "general") bar any it shuns (wine
## and beer in the Muslim ports), and in the specialties it makes or wants — no others. A port's stock drifts back toward its own equilibrium hour by hour: high for what it makes ("sells" in
## data/ports.json), low for what it wants ("demand"), middling for the rest; capitals hold the most, villages the
## least. Prices follow the stock: a full warehouse sells cheap, an empty one dear. Selling to a port fills its
## stock (each unit fetches a little less); buying empties it (each unit costs a little more). Merchant fleets
## (Merchants autoload) trade through the same stocks, so their traffic moves prices too.
##
## The player: ducats in Game.gold, cargo (goods and provisions) in Game.cargo, by good id -> units (food and water
## may be fractional: they are eaten at sea). Stage 1.90: wages mount up by the day (Game.arrears) and are paid out of the captain's
## purse when he comes into port, or when he chooses. What he can't pay he owes: some of the unpaid hands leave there and then,
## and those who stay will not wait for ever (scripts/mutiny.gd). Slaves are paid nothing and are owed nothing.

signal stocks_changed(port_id: String)
signal player_money_changed
signal supplies_low(what: String, days: float)      # under SUPPLY_WARN days of food or water left at sea
signal supplies_out(what: String, lost: int)        # out at sea: hands lost this hour
signal wages_paid(paid: int, owed: float)

const RATIONS := 100.0             # hands fed for a day by one unit of food (or watered by one of water); Stage 1.59:
                                   # was 30 -- with the sea clock (Game.rate) voyages last weeks, not days
const SIZE := {"capital": 1.0, "port": 0.6, "village": 0.3}
const MADE_STOCK := 800.0          # equilibrium stock of a good a capital makes (x SIZE)
const OTHER_STOCK := 200.0         # ...of a good it neither makes nor especially wants
const REF_STOCK := 300.0           # the stock at which a good sells at its base price (x SIZE)
const SUPPLY_STOCK := {"food": 900.0, "water": 1400.0}
const PRICE_EXP := 0.4             # how strongly price answers stock
const PRICE_MIN := 0.45
const PRICE_MAX := 2.6
const SELL_SPREAD := 0.85          # a port pays this share of its own selling price
const RELAX_PER_HOUR := 1.0 / 36.0 # fraction of the gap to equilibrium closed each "hour" (60 real seconds)
const SUPPLY_WARN := 3.0           # days of provisions left at sea before the crew grumbles (9 real minutes at 8x)
const STARVE_SHARE := 0.01         # with no food or no water, this share of the crew is lost each game hour (~a fifth a day)
const START_GOLD := 150000         # test builds: plenty to try the bigger ships (was 3000)
const START_SUPPLY_DAYS := 30.0    # a new game's provisions: this many days for a full crew of the barca

var goods: Dictionary = {}         # id -> data/goods.json entry
var order: Array = []              # trade goods (not provisions), in data order
var _traded: Dictionary = {}       # port id -> {good id: true} for every good its market deals in
var stocks: Dictionary = {}        # port id -> {good id: units}
var _eq: Dictionary = {}           # port id -> {good id: equilibrium units}
var _hour_acc := 0.0
var _last_warn := {}               # "food"/"water" -> game minute last warned
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if not Loading.staged:
		load_data()


func load_data() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/goods.json"))
	for k in g:
		if k.begins_with("_"): continue
		goods[k] = g[k]
		if not g[k].get("supply", false) and g[k].get("kind", "") != "trophy":
			order.append(k)
	for p in World.ports:
		var t := {}
		for gid in goods:
			if _deals_in(p, gid): t[gid] = true
		_traded[p.id] = t
		_eq[p.id] = _equilibrium(p)
	reset_stocks()
	Game.day_changed.connect(_on_new_day)
	if Game.cargo.is_empty():          # launched straight into a scene (editor / debug): a new game's provisions
		var units := ceilf(float(World.ships.barca.crew_max) * START_SUPPLY_DAYS / RATIONS)
		Game.cargo = {"food": units, "water": units}


## A fresh world economy: every port at its equilibrium, give or take a little.
func reset_stocks() -> void:
	stocks.clear()
	for p in World.ports:
		var s := {}
		for g in goods:
			s[g] = roundf(float(_eq[p.id][g]) * _rng.randf_range(0.8, 1.2))
		stocks[p.id] = s


func _deals_in(p: Dictionary, g: String) -> bool:
	match String(goods[g].get("kind", "general")):
		"supply": return true
		"trophy": return false                 # (Stage 2.39: for the authorities, not the market)
		"specialty": return g in p.sells or (p.demand as Dictionary).has(g)
	return not (g in p.get("shuns", []))


## Does this port's market buy and sell this good?
func trades(port_id: String, g: String) -> bool:
	return _traded.get(port_id, {}).has(g)


func is_specialty(g: String) -> bool:
	return String(goods.get(g, {}).get("kind", "")) == "specialty"


func _equilibrium(p: Dictionary) -> Dictionary:
	var size: float = SIZE.get(p.get("kind", "port"), 0.6)
	var sells: Array = p.sells
	var demand: Dictionary = p.demand
	var out := {}
	for g in goods:
		var e := OTHER_STOCK
		if not _deals_in(p, g):
			e = 0.0
		elif goods[g].get("supply", false):
			e = float(SUPPLY_STOCK[g])
			if g == "food" and "fish" in sells: e *= 1.25
		elif g in sells:
			e = MADE_STOCK
		elif demand.has(g):
			e = OTHER_STOCK / maxf(1.0, float(demand[g])) / maxf(1.0, float(demand[g]))   # wanted: little on hand
		out[g] = e * size
	return out


func _process(delta: float) -> void:
	# stocks drift back toward equilibrium once every 60 real seconds. Stage 1.59: on real time, not the game clock --
	# the merchant traffic that moves the stocks sails in real time, so the markets keep its pace whether the
	# player's clock runs at the sea's rate or the port's
	_hour_acc += delta
	while _hour_acc >= 60.0:
		_hour_acc -= 60.0
		for pid in stocks:
			var s: Dictionary = stocks[pid]
			var e: Dictionary = _eq[pid]
			for g in s:
				var target := float(e[g])
				var cur := float(s[g])
				s[g] = maxf(0.0, cur + (target - cur) * RELAX_PER_HOUR * _rng.randf_range(0.7, 1.3))


# ------------------------------------------------------------------ prices
func good_name(g: String) -> String:
	return String(goods.get(g, {}).get("name", g))


func is_supply(g: String) -> bool:
	return bool(goods.get(g, {}).get("supply", false))


func stock(port_id: String, g: String) -> float:
	return float(stocks.get(port_id, {}).get(g, 0.0))


func _factor(port_id: String, g: String, st: float) -> float:
	var p := World.port_by_id(port_id)
	var size: float = SIZE.get(p.get("kind", "port"), 0.6)
	var ref := REF_STOCK * size
	if is_supply(g):
		ref = float(SUPPLY_STOCK[g]) * size
	return clampf(pow(ref / maxf(1.0, st), PRICE_EXP), PRICE_MIN, PRICE_MAX)


## What the port charges for its next unit.
func buy_price(port_id: String, g: String) -> int:
	return maxi(1, roundi(float(goods[g].base) * _factor(port_id, g, stock(port_id, g))))


## What the port pays for the next unit brought to it (0: it doesn't deal in that good).
func sell_price(port_id: String, g: String) -> int:
	if not trades(port_id, g):
		return 0
	return maxi(1, roundi(float(goods[g].base) * _factor(port_id, g, stock(port_id, g) + 1.0) * SELL_SPREAD))


## Total cost of buying n units here now (each unit dearer than the last). n is capped by the stock.
func quote_buy(port_id: String, g: String, n: int) -> int:
	var st := stock(port_id, g)
	n = mini(n, int(floor(st)))
	var total := 0
	for i in n:
		total += maxi(1, roundi(float(goods[g].base) * _factor(port_id, g, st - i)))
	return total


## Total paid for selling n units here now (each unit fetches a little less).
func quote_sell(port_id: String, g: String, n: int) -> int:
	if not trades(port_id, g):
		return 0
	var st := stock(port_id, g)
	var total := 0
	for i in n:
		total += maxi(1, roundi(float(goods[g].base) * _factor(port_id, g, st + 1.0 + i) * SELL_SPREAD))
	return total


## The most units affordable with `money` (and in stock).
func affordable(port_id: String, g: String, money: float, cap: int) -> int:
	var st := stock(port_id, g)
	var total := 0
	var n := 0
	while n < cap and n < int(floor(st)):
		var c := maxi(1, roundi(float(goods[g].base) * _factor(port_id, g, st - n)))
		if total + c > money: break
		total += c
		n += 1
	return n


## Take n units out of a port's stock for `cost` (merchants and the player both trade through these).
func take(port_id: String, g: String, n: int) -> int:
	var cost := quote_buy(port_id, g, n)
	n = mini(n, int(floor(stock(port_id, g))))
	stocks[port_id][g] = stock(port_id, g) - n
	stocks_changed.emit(port_id)
	return cost


func give(port_id: String, g: String, n: int) -> int:
	if not trades(port_id, g):
		return 0
	var pay := quote_sell(port_id, g, n)
	stocks[port_id][g] = stock(port_id, g) + n
	stocks_changed.emit(port_id)
	return pay


# ------------------------------------------------------------------ the player's hold and purse
func hold_capacity() -> int:
	var t: String = Game.ship_type if World.ships.has(Game.ship_type) else "barca"
	return int(float(World.ships[t].cargo) * Skills.factor("hold") + 0.001)


func hold_used() -> float:
	var u := 0.0
	for g in Game.cargo:
		u += float(Game.cargo[g])
	return u


func hold_free() -> float:
	return float(hold_capacity()) - hold_used()


func carried(g: String) -> float:
	return float(Game.cargo.get(g, 0.0))


## Whole units of g in our hold that are ours to sell (not carried for somebody else: Quests).
func sellable(g: String) -> int:
	var kept := Quests.held(g)
	if kept > 0.0: kept = maxf(0.0, kept - (Quests.aboard(g) - carried(g)))
	return maxi(0, int(floor(carried(g) - kept + 0.001)))


## Player buys n units of g at a port. Returns the number actually bought.
func player_buy(port_id: String, g: String, n: int) -> int:
	n = mini(n, int(floor(hold_free() + 0.001)))
	n = mini(n, affordable(port_id, g, Game.gold, n))
	if n <= 0:
		return 0
	var cost := take(port_id, g, n)
	Game.gold -= cost
	Game.cargo[g] = carried(g) + n
	Skills.bought(g, n, cost)
	player_money_changed.emit()
	Quests.note("buy", {"port": port_id, "good": g, "n": n})
	return n


## Player sells n units of g (whole units only; a part-eaten unit of food stays aboard). Returns units sold.
func player_sell(port_id: String, g: String, n: int) -> int:
	if not trades(port_id, g):
		return 0
	n = mini(n, sellable(g))
	if n <= 0:
		return 0
	var got := give(port_id, g, n)
	Game.gold += got
	Skills.sold(g, n, got)
	_set_cargo(g, carried(g) - n)
	player_money_changed.emit()
	Quests.note("sell", {"port": port_id, "good": g, "n": n})
	return n


func _set_cargo(g: String, v: float) -> void:
	if v <= 0.0001:
		Game.cargo.erase(g)
	else:
		Game.cargo[g] = v


## Food and water the crew eats in a day (cargo units).
func daily_rations(mix: Dictionary = Game.crew_mix) -> Dictionary:
	var f := CrewTypes.mix_factors(mix)
	var by := Officers.factor("rations") * Skills.factor("rations") if mix == Game.crew_mix else 1.0          # (Stage 2.38: the quartermaster has the keys)
	return {"food": float(f.food) / RATIONS * by, "water": float(f.water) / RATIONS * by}


## Days the provisions aboard last at the present crew (INF with no crew).
func days_left(g: String, mix: Dictionary = Game.crew_mix) -> float:
	var r: float = daily_rations(mix)[g]
	return INF if r <= 0.0 else carried(g) / r


## Units of food and water to buy here to have `days` of each aboard (whole units, at least 0).
func provision_need(g: String, days: float, mix: Dictionary = Game.crew_mix, hold: Dictionary = Game.cargo) -> int:
	return maxi(0, int(ceil(float(daily_rations(mix)[g]) * days - float(hold.get(g, 0.0)) - 0.001)))


## The crew eats and drinks at sea: `minutes` game minutes. Returns hands lost to hunger or thirst (the caller
## takes them off the ship). Warns once a game hour when under SUPPLY_WARN days.
var _starve_acc := 0.0
var _starve_frac := 0.0
func consume(minutes: float, mix: Dictionary) -> int:
	var r := daily_rations(mix)
	var out := false
	for g in ["food", "water"]:
		var left := carried(g) - float(r[g]) * minutes / 1440.0
		_set_cargo(g, maxf(0.0, left))
		if left <= 0.0:
			out = true
		else:
			var d := left / maxf(0.0001, float(r[g]))
			if d < SUPPLY_WARN and Game.total_minutes() - float(_last_warn.get(g, -1e9)) > 60.0:
				_last_warn[g] = Game.total_minutes()
				supplies_low.emit(g, d)
	if not out:
		_starve_acc = 0.0
		_starve_frac = 0.0
		return 0
	_starve_acc += minutes
	if _starve_acc < 60.0:
		return 0
	_starve_acc -= 60.0
	var n := CrewTypes.count(mix)
	if n <= 0:
		return 0
	_starve_frac += n * STARVE_SHARE
	var lost := int(floor(_starve_frac))
	_starve_frac -= lost
	supplies_out.emit("food" if carried("food") <= 0.0 else "water", lost)
	return lost


## Ducats the crew draws a day.
func daily_wages(mix: Dictionary = Game.crew_mix) -> int:
	var w := 0
	for t in mix:
		w += int(CrewTypes.info(t).get("wage", 0)) * int(mix[t])
	return w


func _on_new_day(_day: int) -> void:
	var due := daily_wages() + Officers.wages() + Fleet.daily_wages()       # the flagship's hands and every other ship's (Stage 1.31)
	if due <= 0:
		return
	Game.arrears += due


## Payday: all that is owed, as far as the purse goes. [paid, still owed]. What stays unpaid is a debt from today (Game.unpaid).
func pay_wages() -> Array:
	var due := int(ceil(Game.arrears - 0.001))
	if due <= 0: return [0, 0]
	var paid := mini(Game.gold, due)
	Game.gold -= paid
	Game.arrears = float(due - paid)
	if Game.arrears <= 0.0:
		Game.unpaid = 0.0
		Game.promised = false
	else:
		if Game.unpaid <= 0.0: Game.unpaid_since = Game.day
		Game.unpaid = Game.arrears
	player_money_changed.emit()
	wages_paid.emit(paid, Game.arrears)
	return [paid, due - paid]


## Unpaid hands leave when the ship comes into port and isn't paid off: a quarter of the paid hands at most, by how many days are owed.
## Returns the crew mix after they go; what was owed to those who left goes with them.
func settle_arrears(mix: Dictionary) -> Dictionary:
	if Game.arrears <= 0.0:
		return mix
	var daily := float(daily_wages(mix))
	var n := paid_hands(mix)
	var share := 1.0 if daily <= 0.0 else minf(1.0, Game.arrears / (daily * 5.0))
	var leave := mini(n, int(ceil(0.25 * n * share)))
	if leave <= 0:
		return mix
	Game.arrears = floorf(Game.arrears * (1.0 - float(leave) / n))
	Game.unpaid = minf(Game.unpaid, Game.arrears)
	return _remove_paid_hands(mix, leave)


## Hands who draw wages.
func paid_hands(mix: Dictionary) -> int:
	var n := 0
	for t in mix:
		if int(CrewTypes.info(t).get("wage", 0)) > 0: n += int(mix[t])
	return n


# ------------------------------------------------------------------ the shipwright (Stage 1.90)
const REPAIR_SHARE := 0.30          # of a ship's price: the most a repair can come to, with nothing left of her but a few planks
const REPAIR_LEAST := 400.0         # (what the smallest boats are reckoned at)


## Ducats to mend so many hull points of a ship of this type. It goes by her price and by how much of her hull is gone.
func repair_cost(type: String, points: float) -> int:
	var st: Dictionary = World.ships[type]
	if st.has("later"): return 0          # (Stage 2.20: free while they are tried)
	return int(ceil(maxf(REPAIR_LEAST, float(st.price)) * REPAIR_SHARE * clampf(points / float(st.hull_hp), 0.0, 1.0) - 0.001))


## Hull points that so many ducats will mend.
func repair_worth(type: String, ducats: int, points: float) -> float:
	var all := repair_cost(type, points)
	return points if ducats >= all or all <= 0 else points * float(ducats) / float(all)


## Paid hands leave (slaves don't), the least skilled first.
func _remove_paid_hands(mix: Dictionary, n: int) -> Dictionary:
	var out := mix.duplicate()
	for t in CrewTypes.order():
		if int(CrewTypes.info(t).get("wage", 0)) <= 0: continue
		while n > 0 and int(out.get(t, 0)) > 0:
			out[t] -= 1
			n -= 1
		if out.has(t) and int(out[t]) <= 0: out.erase(t)
	return out


## A new game's purse and hold.
func new_game() -> void:
	Game.gold = START_GOLD
	Game.arrears = 0.0
	Game.unpaid = 0.0
	Game.promised = false
	var crew := float(CrewTypes.count(Game.crew_mix)) if not Game.crew_mix.is_empty() else float(World.ships.barca.crew_max)
	var units := ceilf(crew * START_SUPPLY_DAYS / RATIONS)
	Game.cargo = {"food": units, "water": units}
	reset_stocks()
	player_money_changed.emit()


## Save / load (port stocks; the player's purse and hold are saved with Game's fields).
func save_state() -> Dictionary:
	return stocks.duplicate(true)


func load_state(d: Dictionary) -> void:
	if d.is_empty():
		return
	for pid in d:
		if stocks.has(pid):
			for g in d[pid]:
				if goods.has(g) and trades(pid, g):      # a good this market no longer deals in stays at 0
					stocks[pid][g] = float(d[pid][g])
