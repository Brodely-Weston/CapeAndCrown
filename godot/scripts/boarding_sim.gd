class_name BoardingSim
extends RefCounted
## Stage 1.31: the hand-to-hand fight of a boarding, as numbers (scripts/boarding.gd shows it and decides when
## to stop). Two crews (crew type id -> hands; data/crew_types.json hp / stamina / melee) fight across the line
## where the ships touch. Only so many men can come to blows at once (the frontage: how much rail the ships share);
## the rest press behind and step in as the front rank falls or tires, and weight of numbers tells (PRESS). Each man in the fight deals his melee
## damage a second, less as he tires; a man falls when the blows he has taken reach his health. Fighting tires
## men (stamina sets how fast); those waiting get their wind back. The defenders fight from their own deck, and
## from higher up if their rail stands higher than the boarders' (climbing up a carrack's side is hard work).
##
## The fight runs in bouts (BOUT seconds), and fortune swings from bout to bout (a rush that carries the
## waist, a rank that breaks). While the losses stay close the fight goes on (up to MAX_BOUTS); once they are
## not, or at the last bout, the side that has lost more men overall is losing:
## boarders who are losing are thrown back; defenders who are losing may try to cut loose (if they are still
## strong enough against the boarders: BREAK_MIN), fight on, or surrender.

const BOUT := 14.0             # seconds of fighting before the fight is weighed up
const K := 0.4                 # damage scale (tuned so a bout costs a fair share, not a whole crew)
const BREAK_MIN := 0.6         # defenders need this much of the boarders' strength to try to cut loose
const BREAK_LOSS := 0.06       # share of the defenders cut down when a try to cut loose fails
const MAN_SPACE := 1.25        # metres of rail a man needs to fight
const PRESS := 0.4             # how much the weight of numbers pushes: damage x (our men / theirs) ^ PRESS
const MAX_BOUTS := 4           # bouts fought while the losses are close, before the fight is decided anyway

var a_mix: Dictionary          # the boarders
var d_mix: Dictionary          # the defenders
var a_start := 0
var d_start := 0
var a_lost := 0
var d_lost := 0
var a_stam := 1.0              # how fresh each side is (0..1)
var d_stam := 1.0
var frontage := 8              # men a side that can fight at once
var def_bonus := 1.1           # the defenders' advantage (own deck, height)
var tried_break := false
var bouts := 1
var a_luck := 1.0              # this bout's fortune for each side
var d_luck := 1.0
var t := 0.0                   # seconds fought
var bout_t := 0.0
var _a_acc := 0.0              # damage dealt to each side not yet enough to fell a man
var _d_acc := 0.0
var rng := RandomNumberGenerator.new()


## `rail` = metres of rail along which the ships touch; `height` = how much higher the defenders' rail stands (m).
func _init(attackers: Dictionary, defenders: Dictionary, rail: float, height := 0.0, seed := 0) -> void:
	a_mix = _clean(attackers)
	d_mix = _clean(defenders)
	a_start = CrewTypes.count(a_mix)
	d_start = CrewTypes.count(d_mix)
	frontage = clampi(int(rail / MAN_SPACE), 3, 40)
	def_bonus = 1.03 + clampf(height * 0.07, 0.0, 0.2)
	if seed != 0:
		rng.seed = seed
	else:
		rng.randomize()
	_roll_luck()


func _roll_luck() -> void:
	a_luck = rng.randf_range(0.75, 1.3)
	d_luck = rng.randf_range(0.75, 1.3)


static func _clean(m: Dictionary) -> Dictionary:
	var out := {}
	for k in m:
		if int(m[k]) > 0: out[k] = int(m[k])
	return out


func men(side: String) -> int:
	return CrewTypes.count(a_mix if side == "a" else d_mix)


func lost(side: String) -> int:
	return a_lost if side == "a" else d_lost


## Fighting strength now: men x melee x health, less as they tire.
func strength(side: String) -> float:
	var st := CrewTypes.melee_stats(a_mix if side == "a" else d_mix)
	var stam := a_stam if side == "a" else d_stam
	return float(st.strength) * (0.45 + 0.55 * stam) * (def_bonus if side == "d" else 1.0)


## The defenders' strength against the boarders' (> 1: the defenders are stronger).
func ratio() -> float:
	var a := strength("a")
	return INF if a <= 0.0 else strength("d") / a


## Fight for dt seconds. Returns [boarders fallen, defenders fallen] in that time.
func step(dt: float) -> Array:
	t += dt
	bout_t += dt
	var na := men("a")
	var nd := men("d")
	if na <= 0 or nd <= 0:
		return [0, 0]
	var ea := mini(na, frontage)
	var ed := mini(nd, frontage)
	var sa := CrewTypes.melee_stats(a_mix)
	var sd := CrewTypes.melee_stats(d_mix)
	var push := clampf(pow(float(na) / nd, PRESS), 0.5, 2.0)
	var dmg_a := push * ea * float(sa.melee) * (0.45 + 0.55 * a_stam) * rng.randf_range(0.7, 1.3) * K * dt * a_luck
	var dmg_d := ed / push * float(sd.melee) * (0.45 + 0.55 * d_stam) * rng.randf_range(0.7, 1.3) * K * dt * def_bonus * d_luck
	# tiring: the share of a crew in the fight tires, the rest get their wind back
	a_stam = clampf(a_stam - dt * 0.03 * (float(ea) / na) * 100.0 / float(sa.stamina) + dt * 0.012 * (1.0 - float(ea) / na), 0.15, 1.0)
	d_stam = clampf(d_stam - dt * 0.03 * (float(ed) / nd) * 100.0 / float(sd.stamina) + dt * 0.012 * (1.0 - float(ed) / nd), 0.15, 1.0)
	_d_acc += dmg_a
	_a_acc += dmg_d
	var fell_a := 0
	var fell_d := 0
	while men("d") > 0:
		var tt := CrewTypes.pick_hand(d_mix, rng)
		var hp := float(CrewTypes.info(tt).get("hp", 100.0))
		if _d_acc < hp: break
		_d_acc -= hp
		_kill(d_mix, tt)
		d_lost += 1
		fell_d += 1
	while men("a") > 0:
		var tt2 := CrewTypes.pick_hand(a_mix, rng)
		var hp2 := float(CrewTypes.info(tt2).get("hp", 100.0))
		if _a_acc < hp2: break
		_a_acc -= hp2
		_kill(a_mix, tt2)
		a_lost += 1
		fell_a += 1
	return [fell_a, fell_d]


static func _kill(mix: Dictionary, tt: String) -> void:
	mix[tt] = int(mix[tt]) - 1
	if int(mix[tt]) <= 0:
		mix.erase(tt)


func bout_over() -> bool:
	return bout_t >= BOUT or men("a") <= 0 or men("d") <= 0


## After a bout: is the fight decided (the losses clearly apart, a side gone, or the last bout fought)?
func decided() -> bool:
	if men("a") <= 0 or men("d") <= 0 or bouts >= MAX_BOUTS:
		return true
	var margin := maxi(2, int(ceil(mini(a_start, d_start) * 0.08)))
	return absi(a_lost - d_lost) >= margin


func next_bout() -> void:
	bout_t = 0.0
	bouts += 1
	_roll_luck()


## Who is losing after a bout: "a" (the boarders lost more men overall, or as many: they have failed to carry the
## deck) or "d".
func losing() -> String:
	if men("d") <= 0: return "d"
	if men("a") <= 0: return "a"
	return "a" if a_lost >= d_lost else "d"


## Whether the defenders can try to cut loose, and their chance if they do.
func can_break() -> bool:
	return not tried_break and men("d") > 0 and ratio() >= BREAK_MIN


func break_chance() -> float:
	if not can_break():
		return 0.0
	return clampf(0.3 + (ratio() - BREAK_MIN) * 1.1, 0.3, 0.9)


## The defenders try to cut the grapnels and push off. Returns [success, defenders cut down in the attempt].
func try_break() -> Array:
	var p := break_chance()
	tried_break = true
	if rng.randf() < p:
		return [true, 0]
	var n := maxi(1, int(round(men("d") * BREAK_LOSS)))
	n = mini(n, men("d"))
	for i in n:
		_kill(d_mix, CrewTypes.pick_hand(d_mix, rng))
	d_lost += n
	return [false, n]


## The boarders fall back to their own ship: a few are cut down as they go.
func withdraw() -> int:
	var n := mini(men("a"), maxi(0, int(round(men("a") * 0.05))))
	for i in n:
		_kill(a_mix, CrewTypes.pick_hand(a_mix, rng))
	a_lost += n
	return n


## How an NPC crew decides after a bout it lost: "break", "surrender" or "fight".
func defender_choice() -> String:
	if can_break():
		return "break"
	if men("d") <= int(ceil(d_start * 0.4)) or ratio() < 0.35:
		return "surrender"
	return "fight"
