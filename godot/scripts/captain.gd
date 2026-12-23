extends Node
## Stage 1.89: how the captain himself is (autoload "Captain"): his health and his stamina, and what wears on them.
##
## Each has a most it can ever be (max_health, max_stamina: 100, never touched here) and a most it can be now (health_cap, stamina_cap).
## The second falls when he neglects himself, and comes back at once when he sees to it:
##   no food        health    a day 95%, two days 88%, three 78%, five 55%
##   no drink       stamina   (sooner: half a day tells a little, a day 92%, two 75%)
##   no sleep       stamina   (from eighteen hours up: a day 95%, two 80%)
##   an ill         either    (data/items.json: ills)
## Neither goes below FLOOR, and he doesn't die of it: he is only fit for less and less.
##
## It counts ashore. Aboard he eats and drinks with the crew, out of the ship's stores, and has his bunk: it counts there only when the
## stores are out. In port, at the ship, nothing runs. `where` is set by the scene that is running.
##
## Stamina is spent running, and comes back in seconds; health comes back slowly (faster asleep), and not while he is wounded or ill.

signal changed                       # an ill caught or cured, or he has eaten, drunk or slept
signal told(text: String)

const FLOOR := 20.0
const LEAST_HEALTH := 5.0
const DAY := 1440.0
const HUNGER := [[0.7, 0.0], [1.0, 5.0], [2.0, 12.0], [3.0, 22.0], [5.0, 45.0], [7.0, 65.0]]      # [days without, points off]
const THIRST := [[0.4, 0.0], [0.6, 3.0], [1.0, 8.0], [2.0, 25.0], [3.0, 50.0], [4.0, 65.0]]
const TIRED := [[0.75, 0.0], [1.0, 5.0], [2.0, 20.0], [3.0, 40.0], [4.0, 55.0]]
const RUN_COST := 2.4                # stamina a second at a run
const BREATH := 5.0                  # and back again, a second, standing or walking
const WINDED := 12.0                 # once spent he must have this much back before he can run
const MEND := 1.5                    # health an hour, awake
const MEND_ASLEEP := 5.0

var where := ""                      # "ashore", "sea", "port", or "" when nobody is playing
var max_health := 100.0
var max_stamina := 100.0
var health := 100.0
var stamina := 100.0
var hunger := 0.0                    # minutes since he last had enough to eat, to drink, to sleep
var thirst := 0.0
var tired := 0.0
var salted := 0.0                    # minutes at sea with nothing fresh
var ills := {}                       # ill -> minutes it has still to run if nothing is done
var _winded := false
var _said := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func new_game() -> void:
	health = max_health
	stamina = max_stamina
	hunger = 0.0
	thirst = 0.0
	tired = 0.0
	salted = 0.0
	ills = {}
	_winded = false
	_said = {}
	changed.emit()


const KEPT := ["max_health", "max_stamina", "health", "stamina", "hunger", "thirst", "tired", "salted", "ills"]


func save_state() -> Dictionary:
	var out := {}
	for k: String in KEPT: out[k] = get(k)
	return out.duplicate(true)


func load_state(d: Dictionary) -> void:
	new_game()
	for k: String in KEPT:
		if not d.has(k): continue
		set(k, (d[k] as Dictionary).duplicate() if k == "ills" else float(d[k]))
	changed.emit()


# ------------------------------------------------------------------ how much he is good for
static func loss(table: Array, minutes: float) -> float:
	var d := minutes / DAY
	if d <= float(table[0][0]): return 0.0
	for i in range(1, table.size()):
		if d <= float(table[i][0]): return lerpf(table[i - 1][1], table[i][1], (d - float(table[i - 1][0])) / (float(table[i][0]) - float(table[i - 1][0])))
	return table[-1][1]


func _ill(what: String) -> float:
	var n := 0.0
	for k: String in ills: n += float(Inventory.D.ills[k].get(what, 0.0))
	return n


func health_cap() -> float:
	return maxf(FLOOR, max_health * (1.0 - (loss(HUNGER, hunger) + _ill("health")) / 100.0))


func stamina_cap() -> float:
	return maxf(FLOOR, max_stamina * (1.0 - (loss(THIRST, thirst) + loss(TIRED, tired) + _ill("stamina")) / 100.0))


## How he is, in words, worst first: [[text, bad?]].
func state() -> Array:
	var out: Array = []
	for k: String in ills: out.append([Inventory.D.ills[k].name, true])
	for e: Array in [[HUNGER, hunger, "Hungry", "Starving"], [THIRST, thirst, "Thirsty", "Parched"], [TIRED, tired, "Tired", "Exhausted"]]:
		var l := loss(e[0], e[1])
		if l > 0.0: out.append([e[3] if l >= 20.0 else e[2], l >= 20.0])
	return out


# ------------------------------------------------------------------ time
func _process(delta: float) -> void:
	if where == "": return
	live(delta * Game.rate())
	health = minf(health, health_cap())
	stamina = minf(stamina, stamina_cap())


## So many minutes of his life.
func live(mins: float, asleep := false) -> void:
	if where == "port" and not asleep: return
	var h := mins / 60.0
	if where == "sea":
		hunger = maxf(0.0, hunger - mins * 6.0) if Economy.carried("food") > 0.0 else hunger + mins
		thirst = maxf(0.0, thirst - mins * 6.0) if Economy.carried("water") > 0.0 else thirst + mins
		tired = maxf(0.0, tired - mins * 2.0)
		salted += mins
	else:
		var k := 0.5 if asleep else 1.0
		hunger += mins * k
		thirst += mins * k * (2.0 if ills.has("flux") else 1.0)
		tired = maxf(0.0, tired - mins * 4.0) if asleep else tired + mins
		salted = 0.0
	# mending, or not
	if ills.has("wound"): health = maxf(minf(health, LEAST_HEALTH), health - float(Inventory.D.ills.wound.bleed) * h)
	elif ills.is_empty(): health = minf(health_cap(), health + (MEND_ASLEEP if asleep else MEND) * h)
	for k: String in ills.keys():
		ills[k] = float(ills[k]) - mins * (1.5 if asleep else 1.0)
		if float(ills[k]) <= 0.0: _well(k)
	# what neglect brings on
	var low := loss(HUNGER, hunger) + loss(THIRST, thirst) + loss(TIRED, tired)
	if low > 15.0: _risk("fever", 0.008 * low / 60.0 * h, "You are shivering in the sun: a fever has hold of you.")
	if thirst > DAY * (0.5 if where == "sea" else 1.0): _risk("flux", 0.006 * h, "It was bad water, whatever it was. The flux.")
	if salted > DAY * 60.0: _risk("scurvy", 0.0017 * h, "Your gums are bleeding. It is the scurvy.")
	_warn()


func _risk(ill: String, chance: float, text: String) -> void:
	if not ills.has(ill) and _rng.randf() < chance: catch_ill(ill, text)


func catch_ill(ill: String, text := "") -> void:
	if ills.has(ill): return
	ills[ill] = float(Inventory.D.ills[ill].days) * DAY
	if text != "": told.emit(text)
	changed.emit()


func _well(ill: String) -> void:
	ills.erase(ill)
	told.emit({"wound": "The wound has closed.", "fever": "The fever has broken.", "flux": "The flux has passed.", "scurvy": "The scurvy is leaving you."}.get(ill, "You are well again."))
	changed.emit()


const WARNINGS := {"hunger": [[5.0, "You haven't eaten for a day. You're not at your best."], [20.0, "You are weak with hunger."]],
	"thirst": [[3.0, "Your mouth is dry. Find something to drink."], [20.0, "You are parched, and your legs are lead."]],
	"tired": [[5.0, "You've been on your feet a day and a night. A tavern has beds."], [20.0, "You can hardly keep your eyes open."]]}
func _warn() -> void:
	for k: String in WARNINGS:
		var l := loss({"hunger": HUNGER, "thirst": THIRST, "tired": TIRED}[k], get(k))
		var level := 0
		for w: Array in WARNINGS[k]:
			if l >= float(w[0]): level += 1
		if level > int(_said.get(k, 0)): told.emit(WARNINGS[k][level - 1][1])
		_said[k] = level


## Hurt: points of health, and the chance that it leaves a wound to be dressed.
func hurt(points: float, wound := 0.0, text := "") -> void:
	health = maxf(LEAST_HEALTH, health - points)
	if text != "": told.emit(text)
	if _rng.randf() < wound: catch_ill("wound", "You are wounded. It wants dressing.")
	changed.emit()


# ------------------------------------------------------------------ running
## Asked every frame he would run, or not. Whether he can.
func breath(wants: bool, delta: float) -> bool:
	if stamina <= 0.5: _winded = true
	elif stamina >= minf(WINDED, stamina_cap() * 0.6): _winded = false
	if wants and not _winded:
		stamina = maxf(0.0, stamina - RUN_COST * delta)
		return true
	stamina = minf(stamina_cap(), stamina + BREATH * delta)
	return false


# ------------------------------------------------------------------ seeing to himself
## Use a thing (an entry of data/items.json). {done, text}: nothing is used up if it would do nothing.
func apply(it: Dictionary) -> Dictionary:
	var e: Dictionary = it.get("effect", {})
	var did: Array = []
	if e.has("chart"):
		var new := Game.chart(e.chart)
		if new == 0: return {"done": false, "text": "All of it is on your chart already."}
		return {"done": true, "text": "You copy it into your own chart: %d port%s you didn't know of." % [new, "" if new == 1 else "s"]}
	var cured: Array = (e.get("cure", []) as Array).filter(func(k: String) -> bool: return ills.has(k))
	var wounded: bool = e.get("dress", false) and ills.has("wound")
	var hungry: bool = e.has("food") and hunger > 120.0
	var dry: bool = e.has("drink") and thirst > 120.0
	var tonic: bool = (e.has("health") and health < health_cap() - 0.5) or (e.has("stamina") and stamina < stamina_cap() - 5.0 and not (e.has("food") and not hungry))
	if cured.is_empty() and not wounded and not hungry and not dry and not tonic:
		return {"done": false, "text": {"food": "You're not hungry.", "drink": "You're not thirsty."}.get(it.cat, "It would do you no good now.")}
	hunger = maxf(0.0, hunger - float(e.get("food", 0.0)) * 60.0)
	thirst = maxf(0.0, thirst - float(e.get("drink", 0.0)) * 60.0)
	if e.has("cure") and "scurvy" in e.cure: salted = 0.0
	if wounded:
		ills.erase("wound")
		did.append("the wound is clean and bound")
	for k: String in cured:
		ills.erase(k)
		did.append("the %s is leaving you" % String(Inventory.D.ills[k].name).to_lower())
	health = minf(health_cap(), health + float(e.get("health", 0.0)))
	stamina = minf(stamina_cap(), stamina + float(e.get("stamina", 0.0)))
	if did.is_empty(): did.append({"food": "that's better", "drink": "that goes down well"}.get(it.cat, "you feel the better for it"))
	_warn()
	changed.emit()
	return {"done": true, "text": "%s: %s." % [it.name, ", and ".join(did)]}


## A meal at a table: as much as he wants.
func dine() -> void:
	hunger = 0.0
	thirst = 0.0
	stamina = minf(stamina_cap(), stamina + 30.0)
	_warn()
	changed.emit()


## How long he would sleep now, in minutes: till seven in the morning if it is evening or night, else some hours.
func night() -> float:
	var m: float = Game.minutes
	if m >= 18.0 * 60.0: return DAY - m + 7.0 * 60.0
	if m < 4.0 * 60.0: return 7.0 * 60.0 - m
	return 8.0 * 60.0


## Sleep it off: the clock goes on, and he wakes rested.
func sleep(mins: float) -> void:
	live(mins, true)
	tired = 0.0
	health = minf(health_cap(), health + 10.0)
	stamina = stamina_cap()
	Game.pass_time(mins)
	_warn()
	changed.emit()
