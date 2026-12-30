class_name TownVisits
extends Node
## Stage 2.55: doors and good neighbours. Which doors are locked, and when; knocking, and who gets up for it; what those who like the captain do for him after dark (scripts/friends.gd); and
## presents. Of a walkable town (scripts/town.gd: `s`).

const OPEN_ALL_NIGHT := ["Tavern", "Inn", "Church", "Captain"]          # (a church is open to whoever comes; and his own house to himself)
const SHUT := [1230.0, 345.0]     # minutes: a shop with nobody in it is locked from the one to the other
const ABED := [1320.0, 330.0]     # and a house where people live
const WAIT := 14.0                # seconds a man who has got up stands at an open door with nobody before it

var s: Node3D
var let_in := {}                  # building -> the night he has been let in there
var waiting := {}                 # {b, p, t, been}: who is on his way down to the door
var _sounds: Array = []


func _init(town_scene: Node3D) -> void:
	s = town_scene


func _ready() -> void:
	for i in 4:
		var a := AudioStreamPlayer3D.new()
		a.bus = "Ambience"
		a.unit_size = 5.0
		a.max_distance = 28.0
		add_child(a)
		_sounds.append(a)
	s.town.door_moved.connect(func(b: Dictionary, opening: bool): sound("door_open" if opening else "door_shut", s.town.door_at(b), -7.0))


func sound(name: String, at: Vector3, db := -4.0) -> void:
	if at.distance_to(s.player.global_position) > 26.0: return
	for a: AudioStreamPlayer3D in _sounds:
		if a.playing: continue
		a.stream = load("res://assets/audio/region/%s.ogg" % name)
		a.global_position = at
		a.volume_db = db
		a.pitch_scale = randf_range(0.94, 1.06)
		a.play()
		return


static func between(hours: Array) -> bool:
	return Game.minutes >= float(hours[0]) or Game.minutes < float(hours[1])


## The night by number: from noon to noon.
static func night() -> int:
	return floori((Game.day * 1440.0 + Game.minutes - 720.0) / 1440.0)


# ------------------------------------------------------------------ locks
func locked(b: Dictionary) -> bool:
	if (b.leaves as Array).is_empty() or b.role in OPEN_ALL_NIGHT: return false
	if float(b.open) > 0.3 or int(let_in.get(b.key, -99)) == night() or Quests.awaited() == b.role and b.role != "": return false
	if s.town.within_door(b, s.player.global_position): return false          # (the bolt is on his side)
	if b.role != "" and s.folk.keeper_present(b.role, b.key): return false
	var live: Array = s.folk.homes.get(b.key, {}).get("residents", [])
	if live.any(func(p: Dictionary) -> bool: return p.act == "sleep" and p.arrived and int(p.at) == int(b.n)): return true
	if b.role == "" and b.trade == "": return between(ABED) and not live.is_empty()
	return between(SHUT)


## What F does at this door, as a line ("" if there is nothing to do).
func prompt(b: Dictionary) -> String:
	if b.ajar: return "F  —  Shut the door"
	if float(b.open) > 0.3: return ""
	if not waiting.is_empty() and waiting.b.key == b.key: return "Somebody is coming…"
	return "F  —  Knock   (the door is locked)" if locked(b) else "F  —  Open the door"


func use(b: Dictionary) -> void:
	if b.ajar:
		b.ajar = false
		return
	if float(b.open) > 0.3: return
	if locked(b): knock(b)
	else: b.ajar = true


# ------------------------------------------------------------------ knocking
## Who would come down: somebody grown who is in; he the captain knows best before the others.
func who_comes(b: Dictionary) -> Dictionary:
	var best := {}
	var most := -1.0
	for p: Dictionary in s.folk.homes.get(b.key, {}).get("residents", []):
		if p.role == "child" or not p.arrived or int(p.at) != int(b.n): continue
		var v := Friends.points(p) + (0.5 if p.role == "keeper" else 0.0)
		if v > most:
			most = v
			best = p
	return best


func knock(b: Dictionary) -> void:
	if not waiting.is_empty(): return
	sound("door_knock", s.town.door_at(b), 0.0)
	var p := who_comes(b)
	waiting = {"b": b, "p": p, "t": 0.0, "been": 0.0, "there": false}
	if p.is_empty(): return
	var az: Vector2 = b.az
	var at := Vector3(b.sill.x - az.x * 1.15, float(b.y) + float(b.meta.levels[0]), b.sill.y - az.y * 1.15)
	s.folk.rouse(p, at, atan2(-az.x, -az.y))


func _process(delta: float) -> void:
	if waiting.is_empty() or not s.ready_to_play: return
	var w := waiting
	w.t = float(w.t) + delta
	if (w.p as Dictionary).is_empty():
		if float(w.t) > 2.2:
			sound("door_locked", s.town.door_at(w.b), -6.0)
			s.hud.banner("Nobody answers.")
			waiting = {}
		return
	var p: Dictionary = w.p
	if p.act != "door":                                     # (called away)
		waiting = {}
		return
	var near: bool = s.player.global_position.distance_to(s.town.door_at(w.b)) < 4.5
	if not p.arrived:
		if float(w.t) > 28.0: s.folk._arrive(p)                # (he has had long enough to find his way down)
		return
	w.been = float(w.been) + delta
	(w.b as Dictionary).want = 0.6                          # he has it open
	if near and float(w.been) > 0.7 and not s.hud.dialog_open() and not s._asleep:
		waiting = {}
		at_the_door(p, w.b)
	elif float(w.been) > WAIT:
		p.up_till = 0.0
		waiting = {}


## He opens, and says what he thinks of it.
func at_the_door(p: Dictionary, b: Dictionary) -> void:
	b.want = 8.0
	Friends.talked(p)
	Quests.note("talk", {"who": String(p.title)})
	_greet(p, b)


func _greet(p: Dictionary, b: Dictionary) -> void:
	b.want = maxf(b.want, 8.0)
	var late := between([1290.0, 345.0])
	if Friends.good(p):
		var hello: String = {"grumpy": "[smile] It's you. Anybody else I'd have emptied the pot over. Come in, then.", "weary": "[smile] Captain… No, no, I wasn't asleep. Well, I was. Come in.", "stern": "[calm] It is late, Captain. But the door is open to you.",
			"nervous": "[surprised] Oh! Captain! I thought it was the watch, or worse. Quick, come in."}.get(p.nature, "[happy] Captain! At this hour? Come in, come in, before you wake the whole street.")
		s._say(p, hello if late else "[happy] Captain! Come in, come in.", _host(p, b))
	else:
		var cross: String = {"lively": "[surprised] Who's there? Captain! Is there a ship on fire?", "cheerful": "[surprised] Bless me, a caller! It's the middle of the night, Captain. Has something happened?", "gentle": "[worried] Is somebody hurt? No? Then it will surely keep till morning, Captain.", "shy": "[worried] Who's there? We… we're all abed, sir.",
			"nervous": "[worried] What is it? Is it fire? Is it %s?" % ("the Franks" if s.folk.muslim() else "the Moors"), "sly": "[sly] At this hour it's either trouble or money. Which are you, Captain?", "dreamy": "[thoughtful] I was dreaming there was a knocking…", "proud": "[angry] Do you know at whose door you are beating, sir, and at what hour?"}.get(p.nature, "[angry] Do you know what o'clock it is? Decent people are asleep!")
		s._say(p, cross if late else "[thoughtful] Yes? What is it, Captain?", [["I've brought you something.", _present.bind(p, b)], ["May I come in?", func():
			s._say(p, "[stern] I hardly know you, Captain. Come back by daylight.", [["Forgive me. Good night.", s._good_day]])], ["Forgive me. Good night.", s._good_day]])


## What a friend's door is good for.
func _host(p: Dictionary, b: Dictionary) -> Array:
	var out: Array = [["Thank you. I'll come in.", _enter.bind(p, b)]]
	out.append_array(after_hours(p))
	out.append(["I've brought you something.", _present.bind(p, b)])
	out.append(["It will keep. Good night.", s._good_day])
	return out


func _enter(p: Dictionary, b: Dictionary) -> void:
	let_in[b.key] = night()
	b.ajar = true
	var r := Friends.of(p, true)
	if int(r.treat) == night():
		s._say(p, "[smile] Make yourself at home. Pull the door to when you go, and mind the cat.", [["Good night, and thank you.", s._good_day]])
		return
	r.treat = night()
	var id := Friends.treat(p)
	Inventory.add(id)
	var it := Inventory.item(id)
	var eat: bool = it.cat in ["food", "drink"]
	s._say(p, ("[happy] Sit down, sit down. And here, take this: nobody leaves my house hungry.\n\n(%s: it's among your belongings.)" if eat else "[smile] Wait, I put this by for you. No, take it, take it.\n\n(%s: it's among your belongings.)") % it.name, [["You are too good to me.", s._good_day]])


## A shopkeeper who likes him opens the counter for him at any hour: [[what he asks, what comes of it]].
func after_hours(p: Dictionary) -> Array:
	if not Friends.good(p) or p.act == "work" and p.arrived: return []
	var out: Array = []
	match p.key if p.role == "keeper" else "":
		"Foundry": out.append(["Could I see your guns, late as it is?", s._counter.bind(p, "guns", 2)])
		"Shipyard":
			out.append(["Could I see your ships, late as it is?", s._counter.bind(p, "yard", 0)])
			out.append(["Armour, or sails? Late as it is.", s._counter.bind(p, "yard", 1)])
	var what: String = s.shop_kind(p)
	if what != "": out.append(["Could I buy something, late as it is?", s._shop.bind(p, what)])
	return out


# ------------------------------------------------------------------ presents
func _present(p: Dictionary, b := {}) -> void:
	s.hud.hide_dialog()
	s.gifts.open(p, func(id: String) -> void:
		if id == "":
			if b.is_empty(): s._say(p, "[smile] Something on your mind, Captain?", s._talk_of(p))
			else: _greet(p, b)
			return
		var was := Friends.good(p)
		var g := Friends.give(p, id)
		var more: Array = _host(p, b) if not b.is_empty() and Friends.good(p) else (s._talk_of(p) if b.is_empty() else [["Good night.", s._good_day]])
		var says: String = g.says
		if g.done:
			var how: String = {"love": "It is just what %s would have wished for", "like": "%s is pleased with it", "fine": "%s takes it kindly", "cold": "It means little to %s"}[g.how] % ("she" if p.sex in ["W", "G"] else "he") 
			says += "\n\n(%s:  +%d.  %s.)" % [how.left(1).to_upper() + how.substr(1), int(round(g.pts)), Friends.word(Friends.points(p))]
			if not was and Friends.good(p) and not b.is_empty(): says += "\n\nWell, don't stand there in the street. Come in."
		s._say(p, says, more))
