extends Node
## Stage 1.86: quests (autoload "Quests"). Requests pinned to a port's board, rumours asked of its tavern keeper, and scripted
## quests for the introduction and the story, all of the same make: a list of steps, taken in order. What kinds there are, how
## often they turn up, their words and their pay are in data/quests.json.
##
## A quest: {uid, type, from: board|rumor|story, title, text, giver, port, pay, until, steps: [...], at: the step now}. A step:
##   {do: "hand",  port, goods: {}, text}     come to a port and hand over (goods, or only a report): the captain says when
##   {do: "reach", x, z, radius, text}        sail to a place
##   {do: "all",   goals: [...], text}        several things, in whatever order (Stage 1.87): done when every one of them holds together
##   {do: <anything else>, match: {}, n, text}  that thing is to happen n times: see note()
## A goal: {kind: days, n} food and water for so many days, all hands · {kind: crew, n} · {kind: aboard, good, n} · {kind: sold, port,
## good, n}, each with its text. Any step may also have: skip (another thing that will do as well: {do, match}), item (a paper he must
## have, and hands over), give (papers he gets when it is done: data/items.json), place (a house in the town it leads to, or "Ship"), lost (said if
## the hold is lost meanwhile), scene (what is said by whoever is to be talked to: scripts/town.gd). A quest's keeper (keeper: "Tavern")
## waits up for the captain until it is over.
## with `told` said when the step is done. note(what, data) is how the rest of the game says what has happened; a step with that
## `do` counts it when every key in its `match` agrees. Told so far:
##   dock {port} · sail {port} · ashore {port} · set_sail {sail} · buy/sell {port, good, n} · hire {port, type, n} · beat {kind} (a corsair
##   sunk or taken) · take {kind} · enter/leave {place} · agree {who} · ambush {} · clear {} (scripts/ambush.gd) · talk {who} · read_board {port} · ask_rumor {port} · clothes {} · buy_item {shop, item, n} · use {item} · rest {} · done {id}
## A story quest is started with start_story(id) and may name the `next` one.

signal changed                       # the list, or how far along something is
signal told(text: String)            # something the captain should be told now

const FILE := "res://data/quests.json"
const SPEED := 14.0                  # metres a second made good, for reckoning how long a voyage takes
const ROUNDABOUT := 1.6              # sailed over straight

var D: Dictionary
var active: Array = []
var boards := {}                     # port id -> {seen: minutes, offers: [quests]}
var rumors := {}                     # port id -> {since: minutes, told: how many, open: [quests told of and not yet answered]}
var finished := {}                   # story ids done; and how many of each type
var _uid := 0
var tracked := -1                    # Stage 2.44: the uid of the one he follows: it alone has the gold mark (is_tracked)
var _rng := RandomNumberGenerator.new()
var _t := 0.0


func _ready() -> void:
	D = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	_rng.randomize()
	Merchants.ship_sunk.connect(func(f: Dictionary, s: Dictionary, _cause: String):
		if f.has("quest") and Skills.by_us(s): note("catch", {"quest": "q%d" % int(f.quest)})
		if f.get("role", "") == "pirate" and Time.get_ticks_msec() - int(s.get("our_shot", -1000000)) < 240000: note("beat", {"kind": s.type}))


func new_game() -> void:
	active = []
	boards = {}
	rumors = {}
	finished = {}
	leads = {"ports": 0, "profit": 0, "pirates": 0}
	_uid = 0
	tracked = -1
	changed.emit()


func save_state() -> Dictionary:
	return {"leads": leads, "active": active, "boards": boards, "rumors": rumors, "finished": finished, "uid": _uid, "tracked": tracked}


func load_state(d: Dictionary) -> void:
	new_game()
	active = (d.get("active", []) as Array).duplicate(true)
	boards = (d.get("boards", {}) as Dictionary).duplicate(true)
	rumors = (d.get("rumors", {}) as Dictionary).duplicate(true)
	finished = (d.get("finished", {}) as Dictionary).duplicate(true)
	leads.merge(d.get("leads", {}), true)
	_uid = int(d.get("uid", 0))
	tracked = int(d.get("tracked", -1))
	changed.emit()


# ------------------------------------------------------------------ where they are to be had
## The house where such things are heard in this port: a tavern in Christendom, elsewhere what they have.
func house(pid: String) -> Dictionary:
	return D.houses[_house(pid)]


func _house(pid: String) -> String:
	var r := Regions.of_port(World.port_by_id(pid))
	for h in D.houses:
		if r in D.houses[h].regions: return h
	return "meeting"


## What is pinned to the board at a port now. Papers go up now and then and come down again, whether anyone looks or not.
func board(pid: String) -> Array:
	var B: Dictionary = D.board
	var now: float = Game.total_minutes()
	var places := int(B.places.get(World.port_by_id(pid).get("kind", "port"), 3))
	if not boards.has(pid):
		boards[pid] = {"seen": now, "offers": []}
		for i in places:
			if _rng.randf() < float(B.first): _pin(pid)
	var b: Dictionary = boards[pid]
	b.offers = (b.offers as Array).filter(func(q: Dictionary) -> bool: return float(q.stays) > now)
	var step: float = float(B.every_hours) * 60.0
	var turns := mini(int((now - float(b.seen)) / step), 120)
	for i in turns:
		if (b.offers as Array).size() < places and _rng.randf() < float(B.chance): _pin(pid)
	b.seen = now if turns >= 120 else float(b.seen) + turns * step
	return b.offers


func _pin(pid: String) -> void:
	for i in 4:
		var q := make(_pick("board"), pid, "board")
		if q.is_empty() or _alike(q): continue
		q.stays = Game.total_minutes() + _rng.randf_range(D.board.stays[0], D.board.stays[1]) * 1440.0
		(boards[pid].offers as Array).append(q)
		return


## Nobody asks twice for the same thing.
func _alike(q: Dictionary) -> bool:
	var pid: String = q.port
	for o: Dictionary in active + (boards.get(pid, {}).get("offers", []) as Array) + (rumors.get(pid, {}).get("open", []) as Array):
		if o.port == pid and (o.title == q.title or (o.type == q.type and o.type in ["hunt", "supply"] and o.get("key", "") == q.get("key", ""))): return true
	return false


func _pick(source: String) -> String:
	var sum := 0.0
	for t in D.types: sum += float(D.types[t][source])
	var r := _rng.randf() * sum
	for t in D.types:
		r -= float(D.types[t][source])
		if r < 0.0: return t
	return "passage"


## How many more rumours the keeper has in him, and the days until he has heard new ones.
func rumors_left(pid: String) -> Array:
	var r: Dictionary = rumors.get(pid, {"since": -INF, "told": 0})
	var over: float = float(r.since) + float(D.rumor.days) * 1440.0 - Game.total_minutes()
	if over <= 0.0: return [int(D.rumor.limit), 0.0]
	return [maxi(0, int(D.rumor.limit) - int(r.told)), over / 1440.0]


## Ask the keeper of the house for rumours. Three of them, of whatever kind, and then no more until the days are up
## (data/quests.json: rumor). Returns {text, quest ({} if none)}.
func ask(pid: String) -> Dictionary:
	note("ask_rumor", {"port": pid})
	var left := rumors_left(pid)
	if int(left[0]) <= 0:
		var d := int(ceil(float(left[1])))
		return {"text": _tell(D.nothing).format({"days": "a day" if d <= 1 else "%d days" % d}), "mood": _mood, "quest": {}}
	if float(left[1]) <= 0.0: rumors[pid] = {"since": Game.total_minutes(), "told": 0, "open": rumors.get(pid, {}).get("open", [])}
	for i in 12:
		var q := make(_pick("rumor"), pid, "rumor")
		if q.is_empty() or _alike(q): continue
		q.stays = Game.total_minutes() + float(D.rumor.stays) * 1440.0
		rumors[pid].told = int(rumors[pid].told) + 1
		(rumors[pid].open as Array).append(q)
		changed.emit()
		return {"text": q.text, "mood": q.mood, "quest": q}
	return {"text": _tell(D.quiet), "mood": _mood, "quest": {}}


## Rumours told here and not yet taken up.
func open_rumors(pid: String) -> Array:
	if not rumors.has(pid): return []
	var now: float = Game.total_minutes()
	rumors[pid].open = (rumors[pid].open as Array).filter(func(q: Dictionary) -> bool: return float(q.stays) > now)
	return rumors[pid].open


# ------------------------------------------------------------------ making one up
func _one(a: Array): return a[_rng.randi() % a.size()]


## One of these things to say; how it is said is then in _mood (scripts/moods.gd).
var _mood := ""
func _tell(a: Array) -> String:
	var m := Moods.split(_one(a))
	_mood = m[0]
	return m[1]


static func _dock(p: Dictionary) -> Vector2:
	return Vector2(p.dock[0], p.dock[1])


## Whether a ship can lie there and look about her: deep enough, and all round it too (Stage 1.92: a search off Suakin led onto the shore).
static func _open_water(at: Vector2) -> bool:
	if World.height_at(at.x, at.y) > -4.0: return false
	for i in 8:
		var q := at + Vector2.from_angle(i * TAU / 8.0) * 160.0
		if World.height_at(q.x, q.y) > -2.5: return false
	return true


static func _way(a: Vector2, b: Vector2) -> float:
	return Vector2(World.wrap_dx(b.x - a.x), b.y - a.y).length()


## Days at sea for so many metres (as the crow flies), at the clock the player has set.
static func voyage(metres: float) -> float:
	return metres * ROUNDABOUT / SPEED * maxf(8.0, Settings.sea_clock()) / 1440.0


## A port to send him to from `p`: mostly a near one. ok: Callable(port) -> bool.
func _elsewhere(p: Dictionary, ok := Callable()) -> Dictionary:
	var r := _rng.randf()
	var tiers: Array = D.near
	var first := 0
	for i in tiers.size():
		r -= float(tiers[i][0])
		if r < 0.0:
			first = i
			break
	for i in range(first, tiers.size()) + range(first - 1, -1, -1):
		var list: Array = []
		for o: Dictionary in World.ports:
			if o.id == p.id or not Merchants.same_sea(p, o): continue
			var km := _way(_dock(p), _dock(o)) / 1000.0
			if km >= float(tiers[i][1]) and km <= float(tiers[i][2]) and (not ok.is_valid() or ok.call(o)): list.append(o)
		if not list.is_empty(): return _one(list)
	return {}


## A quest of this type from this port, or {} if there is no occasion for one.
func make(type: String, pid: String, source: String) -> Dictionary:
	var T: Dictionary = D.types[type]
	var p := World.port_by_id(pid)
	if p.is_empty(): return {}
	var hold := maxi(2, int(Economy.hold_capacity() * 0.45))
	var f := {"port": p.name, "giver": _one(D.givers[_house(pid)])}
	var steps: Array = []
	var km := 0.0
	var worth := 0.0
	var extra := 0.0
	var there_and_back := false
	var key := ""
	match type:
		"delivery":
			var to := _elsewhere(p)
			if to.is_empty(): return {}
			var list: Array = (p.sells as Array).filter(func(g: String) -> bool: return not Economy.is_supply(g))
			if list.is_empty() or _rng.randf() < 0.3: list = Economy.order.filter(func(g: String) -> bool: return Economy.trades(pid, g) and not Economy.is_specialty(g))
			if list.is_empty(): return {}
			var g: String = _one(list)
			var n := _rng.randi_range(mini(3, hold), mini(24, hold))
			km = _way(_dock(p), _dock(to)) / 1000.0
			worth = float(Economy.goods[g].base) * n
			f.merge({"to": to.name, "goods": Economy.good_name(g).to_lower(), "n": n})
			key = g
			steps = [{"do": "hand", "port": to.id, "goods": {g: n}, "ours": true, "text": "Deliver %d %s to %s" % [n, f.goods, to.name]}]
		"passage":
			var to := _elsewhere(p)
			if to.is_empty(): return {}
			km = _way(_dock(p), _dock(to)) / 1000.0
			f.to = to.name
			steps = [{"do": "hand", "port": to.id, "text": "Take the letter to %s" % to.name}]
		"supply":
			var wants: Array = (p.demand as Dictionary).keys() if _rng.randf() < 0.7 else Economy.order.filter(func(g: String) -> bool: return not Economy.is_specialty(g))
			wants = wants.filter(func(g: String) -> bool: return Economy.goods.has(g) and not Economy.is_supply(g) and not g in p.sells)
			for i in 8:
				if wants.is_empty(): return {}
				var g: String = _one(wants)
				var from := _elsewhere(p, func(o: Dictionary) -> bool: return g in o.sells)
				if from.is_empty():
					wants.erase(g)
					continue
				var n := _rng.randi_range(mini(3, hold), mini(20, hold))
				km = _way(_dock(p), _dock(from)) / 1000.0
				worth = float(Economy.goods[g].base) * maxf(1.0, float(p.demand.get(g, 1.0))) * n
				f.merge({"goods": Economy.good_name(g).to_lower(), "n": n, "source": from.name})
				key = g
				steps = [{"do": "hand", "port": pid, "goods": {g: n}, "text": "Bring %d %s to %s (made in %s)" % [n, f.goods, p.name, from.name]}]
				break
			if steps.is_empty(): return {}
			there_and_back = true
		"hunt":
			var near: Array = []
			for l: Array in Merchants._lairs:
				var lp := World.port_by_id(l[0])
				if Merchants.same_sea(p, lp) and _way(_dock(p), l[1]) < 45000.0: near.append([_way(_dock(p), l[1]), lp])
			if near.is_empty(): return {}
			near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			var l: Array = _one(near.slice(0, 4))
			var n := 1 if _rng.randf() < 0.7 else 2
			km = float(l[0]) / 1000.0
			extra = float(T.each) * n
			f.merge({"lair": l[1].name, "n": ["", "one", "two"][n]})
			steps = [{"do": "beat", "match": {}, "n": n, "text": "Sink or take %d corsair ship%s (seen off %s)" % [n, "" if n == 1 else "s", l[1].name], "told": "That is what the shipowners of %s wanted to hear." % p.name},
				{"do": "hand", "port": pid, "text": "Claim the purse at %s" % p.name}]
			there_and_back = true
		"search":
			if not Merchants.ready_done: return {}
			var at := Vector2.INF
			for i in 40:
				var out := _dock(p) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(2500.0, 13000.0)
				out = Merchants._sea_point_near(out, 1200.0)
				var d := _way(_dock(p), out)
				if d < 2000.0 or d > 16000.0 or not _open_water(out): continue
				var close: Array = Regions.nearest_port(out)
				if not close.is_empty() and not Merchants.same_sea(p, close[0]): continue
				at = out
				break
			if at == Vector2.INF: return {}
			km = _way(_dock(p), at) / 1000.0
			f.dir = _bearing(_dock(p), at)
			steps = [{"do": "reach", "x": at.x, "z": at.y, "radius": 320.0, "text": "Search the water %s of %s (marked on the chart)" % [f.dir, p.name], "told": _one(T.found)},
				{"do": "hand", "port": pid, "text": "Tell them at %s what you found" % p.name}]
			there_and_back = true
		"smuggler":                                            # Stage 2.39
			if not Merchants.ready_done: return {}
			var near: Array = Lairs.L.keys().filter(func(id: String) -> bool: return _way(_dock(p), Lairs.L[id].roads) < 60000.0)
			near.sort_custom(func(a: String, b: String) -> bool: return _way(_dock(p), Lairs.L[a].roads) < _way(_dock(p), Lairs.L[b].roads))
			if near.is_empty(): return {}
			var lair: String = near[0]
			var from: Vector2 = Lairs.L[lair].roads
			var at := Vector2.INF
			for i in 40:
				var out := from + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(3000.0, 8500.0)
				out = Merchants._sea_point_near(out, 1200.0)
				if _way(from, out) < 2500.0 or not _open_water(out): continue
				var leg := Merchants._leg(from, out, 0.0)
				if leg.size() < 2 or Merchants._path_len(leg) > 13000.0: continue          # (not round to the other side of a cape or a strait)
				at = out
				break
			if at == Vector2.INF: return {}
			var radius := _rng.randf_range(1500.0, 2400.0)
			var list: Array = (p.sells as Array).filter(func(g: String) -> bool: return not Economy.is_supply(g))
			if list.is_empty() or _rng.randf() < 0.4: list = Economy.order.filter(func(g: String) -> bool: return Economy.trades(pid, g) and not Economy.is_specialty(g))
			if list.is_empty(): return {}
			var g: String = _one(list)
			var n := _rng.randi_range(mini(4, hold), mini(16, hold))
			km = _way(_dock(p), at) / 1000.0
			worth = float(Economy.goods[g].base) * n
			key = g
			f.merge({"dir": _bearing(_dock(p), at), "goods": Economy.good_name(g).to_lower(), "n": n})
			steps = [{"do": "catch", "x": at.x, "z": at.y, "radius": radius, "lair": lair, "goods": {g: n}, "match": {"quest": "q%d" % (_uid + 1)},
					"text": "Find the smuggler %s of %s (the circle on the chart), and sink or take her. Look the ships over (T): from close by she can be told from an honest trader" % [f.dir, p.name], "told": _one(T.found)},
				{"do": "hand", "port": pid, "goods": {g: n}, "text": "Bring the stolen %s back to %s (%d)" % [f.goods, p.name, n]}]
			there_and_back = true
		"news":
			var to := _elsewhere(p)
			if to.is_empty(): return {}
			km = _way(_dock(p), _dock(to)) / 1000.0
			f.to = to.name
			steps = [{"do": "dock", "match": {"port": to.id}, "text": "Hear how things stand in %s" % to.name, "told": String(_one(T.found)).format(f)},
				{"do": "hand", "port": pid, "text": "Bring the news back to %s" % p.name}]
			there_and_back = true
	var pay := float(T.pay[0]) + float(T.pay[1]) * km + float(T.pay[2]) * worth + extra
	pay = snappedf(pay * _rng.randf_range(0.88, 1.15), 5.0)
	var days := ceilf(voyage(km * 1000.0) * (2.0 if there_and_back else 1.0) * float(T.slack) * 0.5 + float(T.spare))
	_uid += 1
	var words: Array = T.get("rumors", []) if source == "rumor" else T.get("texts", [])
	var fill := func(s: String) -> String:
		var o := s.format(f).replace("one corsair ship(s)", "one corsair ship").replace("two corsair ship(s)", "two corsair ships").replace("one hull(s)", "one hull").replace("two hull(s)", "two hulls")
		return o.substr(0, 1).to_upper() + o.substr(1)
	var text := _sentences(fill.call(_tell(words)))
	var mood := _mood
	var done := _sentences(fill.call(_tell(T.done)))
	return {"uid": _uid, "type": type, "from": source, "port": pid, "giver": f.giver, "key": key, "title": fill.call(_one(T.titles)), "text": text, "mood": mood, "pay": int(pay), "days": int(days),
		"km": snappedf(km, 0.1), "steps": steps, "at": 0, "done": done, "done_mood": _mood}


## (a giver such as "a friar" may stand at the head of a later sentence too)
static func _sentences(s: String) -> String:
	for mark: String in [". ", "? ", "! "]:
		var parts := s.split(mark)
		for i in range(1, parts.size()): parts[i] = parts[i].substr(0, 1).to_upper() + parts[i].substr(1)
		s = mark.join(parts)
	return s


static func _bearing(a: Vector2, b: Vector2) -> String:
	var d := Vector2(World.wrap_dx(b.x - a.x), b.y - a.y)
	return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(d.angle() / (PI / 4.0)), 8)]


# ------------------------------------------------------------------ taking them up
func step(q: Dictionary) -> Dictionary:
	return q.steps[mini(int(q.at), (q.steps as Array).size() - 1)]


## Goods put into our hold when it is taken up.
static func consigned(q: Dictionary) -> Dictionary:
	for s: Dictionary in q.steps:
		if s.get("ours", false): return s.goods
	return {}


## Why he can't take it on ("" if he can).
func why_not(q: Dictionary) -> String:
	if active.filter(func(o: Dictionary) -> bool: return o.from != "story").size() >= int(D.active_limit): return "You have %d errands in hand already." % int(D.active_limit)
	var need := 0
	var c := consigned(q)
	for g in c: need += int(c[g])
	if need > int(floor(Economy.hold_free() + 0.001)): return "No room: %d units of hold wanted, %d free." % [need, int(floor(Economy.hold_free() + 0.001))]
	return ""


func accept(q: Dictionary) -> String:
	var why := why_not(q)
	if why != "": return why
	_forget(q)
	q.until = Game.total_minutes() + float(q.days) * 1440.0
	var c := consigned(q)
	for g in c: Game.cargo[g] = Economy.carried(g) + int(c[g])
	if not c.is_empty(): Economy.player_money_changed.emit()
	active.append(q)
	if now_tracked().is_empty(): tracked = int(q.uid)
	note("accept", {"type": q.type, "from": q.from})
	changed.emit()
	return ""


## Off the board, or out of the rumours not answered.
func decline(q: Dictionary) -> void:
	_forget(q)
	changed.emit()


func _forget(q: Dictionary) -> void:
	for l: Array in [boards.get(q.port, {}).get("offers", []), rumors.get(q.port, {}).get("open", [])]:
		for i in range(l.size() - 1, -1, -1):
			if int(l[i].uid) == int(q.uid): l.remove_at(i)


## A scripted quest (data/quests.json: story). Its steps are as written; it has no day by which it must be done, and can't be dropped.
func start_story(id: String) -> bool:
	if not D.story.has(id) or finished.has(id): return false
	for q: Dictionary in active:
		if q.get("id", "") == id: return false
	var q: Dictionary = (D.story[id] as Dictionary).duplicate(true)
	_uid += 1
	q.merge({"uid": _uid, "id": id, "type": "story", "from": "story", "port": "lisbon", "giver": "", "text": "", "pay": 0, "at": 0, "done": ""})
	var last := Moods.split(q.done)
	q.done_mood = last[0]
	q.done = last[1]
	active.push_front(q)
	tracked = int(q.uid)
	told.emit("%s\n%s" % [q.title, step(q).text])
	changed.emit()
	return true


# ------------------------------------------------------------------ Stage 2.42: what else there is to do
## Once the first errand is done the journal suggests how a captain might go on (quest_view.gd), and keeps count of what he has done of it since.
const LEADS := {"ports": 5, "profit": 2000, "pirates": 3}
var leads := {"ports": 0, "profit": 0, "pirates": 0}


func at_large() -> bool: return finished.has("first_errand")


func count(what: String, n := 1.0) -> void:
	if not at_large() or n <= 0.0: return
	var was := float(leads[what])
	leads[what] = was + n
	if was < float(LEADS[what]) and float(leads[what]) >= float(LEADS[what]):
		told.emit("%s" % {"ports": "Five new harbours on your chart. There are hundreds more.", "profit": "2,000 ducats made in trade: you have the makings of a merchant.", "pirates": "Three corsairs beaten. They will be telling each other about you."}[what])
	changed.emit()


## [title, what it is about, how far along] of each.
func suggestions(at: Vector2) -> Array:
	var out: Array = []
	var best := {}
	var bd := INF
	for p: Dictionary in World.ports:
		if Game.knows(p.id): continue
		var d := Vector2(World.wrap_dx(float(p.dock[0]) - at.x), float(p.dock[1]) - at.y).length()
		if d < bd:
			bd = d
			best = p
	out.append(["Look for new ports", "Follow the coast and see what harbours lie along it. Every port you put into goes on your chart (M), teaches you something as an explorer, and has goods and prices of its own.%s" % (
		" Sailors here speak of a harbour you haven't seen, away to the %s." % _bearing(at, _dock(best)) if not best.is_empty() else ""), "New ports found: %d of %d" % [mini(int(leads.ports), LEADS.ports), LEADS.ports], int(leads.ports) >= LEADS.ports])
	out.append(["Make some money by trading", "Buy what a port has plenty of, and sell it where it is scarce. The Market shows whether a price is low or high for its goods. Start with a short passage, fill the hold, and keep enough back for wages and provisions.",
		"Profit made: %d of %d ducats" % [mini(int(leads.profit), LEADS.profit), LEADS.profit], int(leads.profit) >= LEADS.profit])
	var hunt := {}
	bd = INF
	for f: Dictionary in Merchants.fleets:
		if f.get("role", "") != "pirate" or (f.ships as Array).size() != 1: continue
		var d := Vector2(World.wrap_dx(Merchants.lead_pos(f).x - at.x), Merchants.lead_pos(f).y - at.y).length()
		if d < bd:
			bd = d
			hunt = f
	out.append(["Hunt a lone pirate", "A corsair sailing alone is fair game for a small ship with a steady crew. Look her over before you close: leave the big ones and the packs for later. Beating her brings fame, and what is in her hold.%s" % (
		" The last one seen was to the %s, about %s away." % [_bearing(at, Merchants.lead_pos(hunt)), QuestView._days(maxf(1.01, voyage(bd)))] if not hunt.is_empty() else ""), "Corsairs beaten: %d of %d" % [mini(int(leads.pirates), LEADS.pirates), LEADS.pirates], int(leads.pirates) >= LEADS.pirates])
	return out


# ------------------------------------------------------------------ getting on with them
## Stage 2.34: what is done in a town counts only in the town it was to be done in: there is a tavern in Lagos too.
const IN_TOWN := ["leave", "enter", "talk", "agree", "rest"]

func _here(q: Dictionary) -> bool:
	return String(step(q).get("port", q.get("port", ""))) in ["", Game.port_id]


## Something has happened: whatever quest is waiting for it gets a step on.
func note(what: String, data := {}) -> void:
	if what == "beat": count("pirates")
	for q: Dictionary in active.duplicate():
		var s := step(q)
		if what in IN_TOWN and not _here(q): continue
		if s.do == "all":
			if what == "sell":
				for g: Dictionary in s.goals:
					if g.kind == "sold" and g.good == data.get("good", "") and g.port == data.get("port", ""): g.have = int(g.get("have", 0)) + int(data.get("n", 1))
			if what == "sail" and s.get("early", "") != "" and s.get("port", "") == data.get("port", ""): told.emit("%s\n%s" % [q.title, s.early])
			_look(q)
			continue
		var m: Dictionary = s.get("match", {})
		if s.do != what:
			if (s.get("skip", {}) as Dictionary).get("do", "") != what: continue
			m = s.skip.get("match", {})
		if m.keys().any(func(k) -> bool: return str(data.get(k, "")) != str(m[k])): continue
		s.have = int(s.get("have", 0)) + int(data.get("n", 1))
		if int(s.have) >= int(s.get("n", 1)): _next(q)
		else:
			told.emit("%s: %d of %d." % [q.title, int(s.have), int(s.get("n", 1))])
			changed.emit()


## Stage 1.87: how far along a goal is.
func have(g: Dictionary) -> float:
	match String(g.kind):
		"days": return minf(Economy.days_left("food"), Economy.days_left("water")) if CrewTypes.count(Game.crew_mix) > 0 else 0.0
		"crew": return float(CrewTypes.count(Game.crew_mix))
		"aboard": return aboard(g.good)
	return float(g.get("have", 0))


func met(g: Dictionary) -> bool:
	return have(g) + 0.001 >= float(g.n)


## A goal as a line for a list: ticked, or how far along.
func goal_line(g: Dictionary) -> String:
	return "%s  %s   (%d of %d)" % ["✓" if met(g) else "·", g.text, mini(int(have(g) + 0.001), int(g.n)), int(g.n)]


## A step of several goals is done once they all hold, and he is in port.
func _look(q: Dictionary) -> void:
	if not Game.at_sea and (step(q).goals as Array).all(met): _next(q)
	else: changed.emit()


func has_item(id: String) -> bool:
	return Inventory.count(id) > 0


func give_item(id: String) -> void:
	if not has_item(id): Inventory.add(id)
	changed.emit()


## Whoever is waiting up for the captain: the keeper of this house stays at his counter, whatever the hour (townsfolk.gd).
func awaited() -> String:
	for q: Dictionary in active:
		if step(q).get("who", "") != "" and step(q).get("port", "") == Game.port_id: return step(q).who
	for q: Dictionary in active:
		if q.get("keeper", "") != "" and q.get("port", "") == Game.port_id: return q.keeper
	return ""


## The story quest that has something to say through this person now ({} if none).
func scene_with(who: String) -> Dictionary:
	for q: Dictionary in active:
		var s := step(q)
		if s.has("scene") and _here(q) and (s.get("match", {}) as Dictionary).get("who", "") == who: return q
	return {}


## Where in the town he is wanted: a building's role, "Ship", or "".
func town_place() -> String:
	for q: Dictionary in [now_tracked()]:                    # (Stage 2.44: of the one he follows)
		if q.is_empty(): break
		if step(q).get("place", "") == "" and step(q).do == "hand" and step(q).port == Game.port_id: return "Tavern"          # (errands from the board are settled there)
		if step(q).get("place", "") != "": return step(q).place if _here(q) and not (step(q).has("goods") and why_not_hand(q, Game.port_id) != "") else "Ship"          # (elsewhere: back aboard)
	return ""


func _next(q: Dictionary) -> void:
	var s := step(q)
	if s.has("item"): Inventory.remove(s.item)
	for i: String in s.get("give", []): give_item(i)
	q.at = int(q.at) + 1
	if int(q.at) >= (q.steps as Array).size():
		_finish(q)
		return
	told.emit("%s%s\nNow: %s." % [q.title, ("\n" + String(s.told)) if s.get("told", "") != "" else "", step(q).text])
	if step(q).do == "all": _look(q)         # (it may all be done already)
	else: changed.emit()


## Stage 2.44: the errand he follows, of all those he has in hand ({}: none). There is one as long as there are any, unless he has said he wants none.
func now_tracked() -> Dictionary:
	for q: Dictionary in active: if int(q.uid) == tracked: return q
	return {}


func is_tracked(q: Dictionary) -> bool: return int(q.get("uid", -2)) == tracked


## Follow this one (and so no other); once more, and he follows none.
func track(q: Dictionary) -> void:
	tracked = -1 if is_tracked(q) else int(q.uid)
	changed.emit()


## One is over and done with: if it was the one he followed, he follows the next (the story first, then what is due soonest).
func _untrack(q: Dictionary) -> void:
	if not is_tracked(q): return
	tracked = -1
	var l := active.filter(func(o: Dictionary) -> bool: return not is_same(o, q))
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.from == "story" and b.from != "story") or (a.from == b.from and days_left(a) < days_left(b)))
	if not l.is_empty(): tracked = int(l[0].uid)


func _finish(q: Dictionary) -> void:
	active.erase(q)
	_untrack(q)
	Game.gold += int(q.pay)
	if int(q.pay) != 0: Economy.player_money_changed.emit()
	finished[q.type] = int(finished.get(q.type, 0)) + 1
	told.emit("%s — done.%s%s" % [q.title, ("\n" + String(q.done)) if q.done != "" else "", "\nPaid: %d ducats." % int(q.pay) if int(q.pay) > 0 else ""])
	if q.from == "story":
		finished[q.id] = 1
		if q.get("next", "") != "": start_story(q.next)
	note("done", {"id": q.get("id", ""), "type": q.type})
	changed.emit()


## Those that can be seen to at this port, now or when the goods are aboard.
## who: with whom ("": with whoever keeps the house where errands are settled). Stage 2.35: what is for somebody in particular (a step's "who": a
## building's use) is for him alone, and he is to be found ashore.
func business(pid: String, who := "") -> Array:
	return active.filter(func(q: Dictionary) -> bool: return step(q).do == "hand" and step(q).port == pid and (String(step(q).get("who", "")) == who or who == "" and not Game.has_town(pid)))


## Why it can't be handed over here ("" if it can).
func why_not_hand(q: Dictionary, pid: String) -> String:
	var s := step(q)
	if s.do != "hand" or s.port != pid: return "Not here."
	if s.has("item") and not has_item(s.item): return "You haven't got it."
	var g: Dictionary = s.get("goods", {})
	for k in g:
		if aboard(k) + 0.001 < float(g[k]): return "%d of %d %s aboard." % [int(aboard(k)), int(g[k]), Economy.good_name(k).to_lower()]
	return ""


func hand(q: Dictionary, pid: String) -> bool:
	if why_not_hand(q, pid) != "": return false
	var g: Dictionary = step(q).get("goods", {})
	for k in g: _unload(k, float(g[k]))
	if step(q).get("paid", false):                          # (bought at the market's price, on top of what the errand pays)
		var sum := 0
		for k in g: sum += Economy.give(pid, k, int(g[k]))
		Game.gold += sum
		told.emit("%s\nPaid for the goods: %d ducats." % [q.title, sum])
	if not g.is_empty(): Economy.player_money_changed.emit()
	_next(q)
	return true


## What the whole fleet carries of a good: a consignment may lie in any of our ships.
func aboard(g: String) -> float:
	var n := Economy.carried(g)
	for s: Dictionary in Fleet.ships: if not s.has("away"): n += float((s.get("cargo", {}) as Dictionary).get(g, 0.0))
	return n


func _unload(g: String, n: float) -> void:
	var mine := minf(n, Economy.carried(g))
	Economy._set_cargo(g, Economy.carried(g) - mine)
	n -= mine
	for s: Dictionary in Fleet.ships:
		if s.has("away"): continue
		var c: Dictionary = s.get("cargo", {})
		var t := minf(n, float(c.get(g, 0.0)))
		if t <= 0.0: continue
		n -= t
		c[g] = float(c[g]) - t
		if float(c[g]) <= 0.0001: c.erase(g)


## How much of a good aboard is not ours: carried for somebody, and not to be sold.
func held(g: String) -> float:
	var n := 0.0
	for q: Dictionary in active: n += float(consigned(q).get(g, 0.0))
	return n


## Give it up. Goods carried for others are put ashore for their owner.
func abandon(q: Dictionary) -> void:
	if q.from == "story": return
	_drop(q)
	told.emit("%s — given up." % q.title)


func _drop(q: Dictionary) -> void:
	active.erase(q)
	_untrack(q)
	_let_go(q)
	var c := consigned(q)
	for g in c: _unload(g, minf(float(c[g]), aboard(g)))
	if not c.is_empty(): Economy.player_money_changed.emit()
	changed.emit()


## The hold has been emptied (sunk, taken, plundered): what we carried for others is lost, and their errands with it.
func cargo_lost() -> void:
	for q: Dictionary in active.duplicate():
		var c := consigned(q)
		if c.keys().any(func(g) -> bool: return aboard(g) + 0.001 < held(g)):
			_drop(q)
			told.emit("%s — the goods are lost, and the errand with them." % q.title)
		elif step(q).get("lost", "") != "": told.emit("%s\n%s" % [q.title, step(q).lost])


func days_left(q: Dictionary) -> float:
	return INF if not q.has("until") else (float(q.until) - Game.total_minutes()) / 1440.0


## Where the errands lead: [{pos, title, radius}], for the charts.
func places() -> Array:
	var out: Array = []
	for q: Dictionary in active:
		var s := step(q)
		if s.do in ["reach", "catch"]: out.append({"pos": Vector2(s.x, s.z), "title": q.title, "radius": float(s.radius), "tracked": is_tracked(q)})
		else:
			var pid: String = s.get("port", (s.get("match", {}) as Dictionary).get("port", ""))
			if pid != "": out.append({"pos": _dock(World.port_by_id(pid)), "title": q.title, "radius": 0.0, "tracked": is_tracked(q)})
	return out


## Stage 2.39: the smuggler this errand is about, wherever she is ({} if she isn't).
func _smuggler(q: Dictionary) -> Dictionary:
	for f: Dictionary in Merchants.fleets: if int(f.get("quest", -1)) == int(q.uid): return f
	return {}


## Nobody is after her any more: she goes and sells her goods.
func _let_go(q: Dictionary) -> void:
	var f := _smuggler(q)
	if f.is_empty(): return
	f.erase("beat")
	f.erase("quest")


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.5 or active.is_empty(): return
	_t = 0.0
	for q: Dictionary in active.duplicate():
		if days_left(q) <= 0.0:
			_drop(q)
			told.emit("%s — too late. Nobody is waiting for it any more." % q.title)
			continue
		var s := step(q)
		if s.do == "catch" and Merchants.ready_done and _smuggler(q).is_empty():          # (Stage 2.39: she is put to sea, or put back: after a load, or if somebody else sank her)
			Lairs.smuggler(s.lair, (s.goods as Dictionary).duplicate(), {"c": Vector2(s.x, s.z), "r": float(s.radius)}, int(q.uid))
		if s.do == "all" and not Game.at_sea and (s.goals as Array).all(met): _next(q)
		if s.do == "reach" and is_instance_valid(Merchants.player) and Game.at_sea:
			var me: Vector3 = Merchants.player.position
			if _way(Vector2(me.x, me.z), Vector2(s.x, s.z)) <= float(s.radius): _next(q)
