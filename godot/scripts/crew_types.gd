class_name CrewTypes
## Crew types and crew mixes (data/crew_types.json). A crew is a Dictionary type id -> number of hands.
## Its handling factors are the head-weighted average of its types' factors (experienced sailors = 1.0), applied
## on top of the manning curve (Ship.crew_effect: how many hands against the full complement).

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/crew_types.json"))
	return _data


static func types() -> Dictionary:
	return data().types


static func order() -> Array:
	return data().order


static func info(id: String) -> Dictionary:
	return types().get(id, {})


static func count(mix: Dictionary) -> int:
	var n := 0
	for k in mix: n += int(mix[k])
	return n


## Head-weighted averages of the crew's factors, plus daily rations for the whole crew.
static func mix_factors(mix: Dictionary) -> Dictionary:
	var out := {"speed": 1.0, "sail": 1.0, "turn": 1.0, "reload": 1.0, "fight": 1.0, "food": 0.0, "water": 0.0}
	var n := count(mix)
	if n <= 0:
		return out
	for key in ["speed", "sail", "turn", "reload", "fight"]:
		var s := 0.0
		for t in mix:
			s += float(info(t).get(key, 1.0)) * int(mix[t])
		out[key] = s / n
	for t in mix:
		out.food += float(info(t).get("food", 1.0)) * int(mix[t])
		out.water += float(info(t).get("water", 1.0)) * int(mix[t])
	return out


## Everything a crew does to a ship of `crew_max` hands: the manning curve times the mix.
## -> {speed, reload, sail, turn, fight, can_sail, manning, food, water}
static func effect(mix: Dictionary, crew_max: float) -> Dictionary:
	var n := count(mix)
	var m := Ship.crew_effect(float(n) / maxf(1.0, crew_max))
	var f := mix_factors(mix)
	return {"speed": float(m.speed) * float(f.speed), "reload": float(m.reload) * float(f.reload), "sail": f.sail, "turn": f.turn,
		"fight": f.fight, "can_sail": m.can_sail, "manning": float(n) / maxf(1.0, crew_max), "food": f.food, "water": f.water}


## `n` hands split by a named mix from the data (largest remainders, so the parts add up to n).
static func make_mix(n: int, mix_name: String, rng: RandomNumberGenerator = null) -> Dictionary:
	var shares: Dictionary = data().mixes.get(mix_name, {"experienced": 1.0})
	var out := {}
	var rem: Array = []
	var given := 0
	for t in shares:
		var exact := float(shares[t]) * n
		if rng:
			exact *= rng.randf_range(0.75, 1.25)
		out[t] = int(floor(exact))
		given += int(out[t])
		rem.append([exact - floor(exact), t])
	rem.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var k := 0
	while given < n and not rem.is_empty():
		out[rem[k % rem.size()][1]] += 1
		given += 1
		k += 1
	while given > n:
		for t in out:
			if given > n and int(out[t]) > 0:
				out[t] -= 1
				given -= 1
	for t in out.keys():
		if int(out[t]) <= 0: out.erase(t)
	return out


## Remove `n` hands, the least skilled first (for reducing a crew to a head count).
static func trim(mix: Dictionary, n: int) -> Dictionary:
	var out := mix.duplicate()
	for t in order():
		while n > 0 and int(out.get(t, 0)) > 0:
			out[t] -= 1
			n -= 1
		if out.has(t) and int(out[t]) <= 0: out.erase(t)
	return out


## What a settlement offers today: [{type, count, price}]. Novices on every quay; experienced and veteran sailors
## only in a capital's tavern, a few at a time; slaves only at the African markets. Stock changes daily.
static func market(port: Dictionary, day: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(port.id)) + day * 7919
	var kind: String = port.get("kind", "port")
	var african: bool = String(port.id) in (data().markets as Array)
	var out: Array = []
	for t in order():
		var T := info(t)
		if not T.get("hireable", false): continue
		var ok := false
		match String(T.where):
			"port": ok = true
			"tavern_large": ok = kind == "capital"
			"market": ok = african
		if not ok: continue
		var n := rng.randi_range(int(T.stock[0]), int(T.stock[1]))
		if kind == "village": n = int(n / 2)
		if t == "novice" and kind != "village": n += 4                # "in slightly greater number" on the quays
		if n > 0:
			out.append({"type": t, "count": n, "price": int(T.price), "where": String(T.where)})
	return out


## "12 novice, 6 experienced" style summary.
static func describe(mix: Dictionary) -> String:
	var parts: Array = []
	for t in order():
		if int(mix.get(t, 0)) > 0:
			parts.append("%d %s" % [int(mix[t]), String(info(t).name).to_lower()])
	return ", ".join(parts) if not parts.is_empty() else "no crew"


## Stage 1.31: a crew's fighting figures, head-weighted: {men, hp, stamina, melee, strength}. hp is health per man,
## stamina his staying power (100 = an experienced sailor), melee the damage he deals per second of fighting;
## strength = men x melee x health (a fresh crew's worth in a boarding fight, before tiring).
static func melee_stats(mix: Dictionary) -> Dictionary:
	var n := count(mix)
	var out := {"men": n, "hp": 100.0, "stamina": 100.0, "melee": 10.0, "strength": 0.0}
	if n <= 0:
		return out
	for key in ["hp", "stamina", "melee"]:
		var s := 0.0
		for t in mix:
			s += float(info(t).get(key, out[key])) * int(mix[t])
		out[key] = s / n
	out.strength = n * float(out.melee) * float(out.hp) / 100.0
	return out


## Move `n` hands from mix `a` to mix `b` (best hands first when `best`, else the least skilled first).
## Returns [a, b] (new dictionaries).
static func move_hands(a: Dictionary, b: Dictionary, n: int, best := true) -> Array:
	var from := a.duplicate()
	var to := b.duplicate()
	var seq: Array = order().duplicate()
	if best:
		seq.reverse()
	for t in seq:
		while n > 0 and int(from.get(t, 0)) > 0:
			from[t] -= 1
			to[t] = int(to.get(t, 0)) + 1
			n -= 1
		if from.has(t) and int(from[t]) <= 0: from.erase(t)
	return [from, to]


## One hand of a given type out of a crew (for casualties): picked at random, weighted by numbers.
static func pick_hand(mix: Dictionary, rng: RandomNumberGenerator) -> String:
	var n := count(mix)
	if n <= 0:
		return ""
	var r := rng.randi_range(1, n)
	for t in mix:
		r -= int(mix[t])
		if r <= 0:
			return t
	return mix.keys()[0]
