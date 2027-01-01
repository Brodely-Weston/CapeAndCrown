extends Node
## Stage 2.55: how the people ashore stand with the captain (autoload "Friends"). Each he has spoken to is remembered by town and number, with a score: a little for a talk (once a day), a good
## deal for a present, most for one that person has a liking for. What it is good for: scripts/town.gd (let in at night, a bite to eat or a small gift, a shopkeeper's better price and his
## counter opened after hours) and the "People" page of the captain's belongings (scripts/people_page.gd). What sort of present a thing is stands in data/items.json ("gift").

signal changed

const TALK := 2.0
const MOST := 120.0
const LEVELS := [[0.0, "A stranger"], [4.0, "An acquaintance"], [18.0, "Friendly"], [40.0, "On good terms"], [85.0, "A dear friend"]]
const GOOD := 40.0               # from here on they do one a kindness
const DEAR := 85.0
const OFF := {40.0: 0.93, 85.0: 0.88}          # a shopkeeper's price to somebody he is on good terms with

const WORDS := {"sweet": "sweet things", "drink": "good drink", "food": "good food", "jewel": "jewels", "cloth": "fine cloth and finery", "devout": "devout things", "book": "books", "curio": "curiosities", "spice": "spices",
	"tool": "good tools", "arms": "blades", "music": "music", "physic": "physic", "toy": "toys", "game": "games"}
## What somebody is glad of by what he does, beside what his nature is after (Personality "likes").
const BY_TRADE := {"Church": ["devout", "book"], "Tavern": ["spice", "game"], "Inn": ["spice", "cloth"], "Foundry": ["drink", "arms"], "Shipyard": ["tool", "drink"], "Bank": ["jewel", "book"], "Apothecary": ["spice", "book"], "Chartmaker": ["book", "curio"],
	"Palace": ["jewel", "book"], "Guild": ["spice", "book"], "Outfitter": ["cloth", "jewel"], "Hospital": ["physic", "devout"], "Council": ["book", "drink"], "Store": ["drink", "food"], "Timber": ["drink", "tool"], "Quay": ["drink", "food"], "Guard": ["drink", "game"]}
const BY_TITLE := {"Baker": ["spice", "sweet"], "Weaver": ["cloth", "tool"], "Seamstress": ["cloth", "tool"], "Spinner": ["cloth", "devout"], "Shoemaker": ["tool", "drink"], "Blacksmith": ["drink", "arms"], "Cooper": ["drink", "tool"], "Potter": ["curio", "food"],
	"Fisherman": ["drink", "tool"], "Chandler": ["devout", "game"], "Cloth Merchant": ["cloth", "jewel"], "Palace Guard": ["arms", "drink"], "Watchman": ["game", "drink"], "Town Guard": ["arms", "game"], "Royal Cosmographer": ["book", "curio"], "Gentleman of the Court": ["jewel", "arms"], "Serving Girl": ["cloth", "sweet"]}
const MUSLIM := ["levant", "maghreb", "arabia", "swahili", "gujarat", "java", "spice"]
## Trade goods out of the hold: the captain opens one lot of it and has LOT measures to give away. good -> [what it is as a present, the picture]
const LOT := 12
const GOODS := {"pepper": [["spice"], "good_sack"], "sugar": [["sweet", "spice"], "good_box"], "silk": [["cloth"], "good_bale"], "wine": [["drink"], "good_cask"], "beer": [["drink"], "good_cask"], "coral": [["jewel"], "good_box"], "cloth": [["cloth"], "good_bale"],
	"linen": [["cloth"], "good_bale"], "furs": [["cloth"], "good_bale"], "spices": [["spice", "physic"], "good_sack"], "saffron": [["spice", "cloth"], "good_box"], "cinnamon": [["spice", "sweet"], "good_box"], "ginger": [["spice", "sweet"], "good_sack"],
	"fruit": [["sweet", "food"], "good_box"], "dates": [["sweet", "food"], "good_box"], "glass": [["curio"], "good_box"], "carpets": [["cloth", "curio"], "good_bale"], "incense": [["devout", "physic"], "good_box"], "ivory": [["curio", "jewel"], "good_box"], "malagueta": [["spice"], "good_sack"],
	"ambergris": [["physic", "curio"], "good_box"], "calico": [["cloth"], "good_bale"], "pearls": [["jewel"], "good_box"], "porcelain": [["curio"], "good_box"], "lacquerware": [["curio"], "good_box"], "amber": [["jewel", "devout"], "good_box"], "wax": [["devout"], "good_box"],
	"soap": [["cloth", "physic"], "good_box"], "oil": [["food"], "good_cask"], "butter": [["food"], "good_cask"], "caviar": [["food", "curio"], "good_cask"], "tortoiseshell": [["curio", "jewel"], "good_box"], "feathers": [["curio"], "good_box"], "cacao": [["drink", "curio"], "good_sack"],
	"vanilla": [["spice", "curio"], "good_box"], "gems": [["jewel"], "good_box"], "aloeswood": [["devout", "curio"], "good_box"], "swords": [["arms", "curio"], "good_box"], "mastic": [["sweet", "physic"], "good_box"], "ginseng": [["physic"], "good_box"], "camphor": [["physic"], "good_box"]}

var known := {}                  # "port:number" -> {pts, name, title, sex, nature, role, key, port, home, look, face, day, met, gave, likes: [], asked, treat, night}


func new_game() -> void:
	known = {}
	sought = ""
	changed.emit()


## Stage 2.76: whom the captain is looking for (id_of), shown on the plan of the town he is in; "": nobody.
var sought := ""


func save_state() -> Dictionary: return {"known": known, "sought": sought}


func load_state(d: Dictionary) -> void:
	known = (d.get("known", {}) as Dictionary).duplicate(true)
	sought = d.get("sought", "")
	changed.emit()


# ------------------------------------------------------------------ people
static func id_of(p: Dictionary) -> String:
	return "%s:%d" % [Game.port_id, int(p.get("id", -1))]


## What is remembered of him; `meet`: made if it isn't yet.
func of(p: Dictionary, meet := false) -> Dictionary:
	var k := id_of(p)
	var r: Dictionary = known.get(k, {})
	if not r.is_empty() and r.name != p.name: r = {}          # (the town has other people in it than it had)
	if r.is_empty() and meet:
		r = {"pts": 0.0, "name": p.name, "title": p.title, "sex": p.sex, "nature": p.get("nature", "gentle"), "role": p.role, "key": p.key, "port": Game.port_id, "home": p.get("home", ""), "look": var_to_str(p.look), "face": p.get("face_from", ["0", ""]),
			"met": Game.day, "day": -1, "gave": -1, "likes": [], "asked": -1, "treat": -1, "night": -1, "goer": p.get("tavern_goer", false), "trade": p.get("trade", "")}
		known[k] = r
	return r


func points(p: Dictionary) -> float: return float(of(p).get("pts", 0.0))
func good(p: Dictionary) -> bool: return points(p) >= GOOD


static func level(pts: float) -> int:
	var n := 0
	for i in LEVELS.size(): if pts >= float(LEVELS[i][0]): n = i
	return n


static func word(pts: float) -> String: return LEVELS[level(pts)][1]


func add(p: Dictionary, n: float) -> void:
	var r := of(p, true)
	var was := level(r.pts)
	r.pts = clampf(float(r.pts) + n, 0.0, MOST)
	if level(r.pts) != was and level(r.pts) >= 3: told.emit("%s: %s now." % [r.name, String(word(r.pts)).left(1).to_lower() + String(word(r.pts)).substr(1)])
	changed.emit()
signal told(text: String)


## He has spoken with him: a little, the first time in a day. Returns whether it counted.
func talked(p: Dictionary) -> bool:
	var r := of(p, true)
	if int(r.day) == Game.day: return false
	r.day = Game.day
	add(p, TALK)
	return true


# ------------------------------------------------------------------ presents
## {"love": [..], "like": [..], "cold": what leaves him cold}
func tastes(p: Dictionary) -> Dictionary:
	var h := absi(hash("%s %s" % [p.name, p.get("title", "")]))
	var own: Array = Personality.KINDS.get(p.get("nature", "gentle"), Personality.KINDS.gentle).likes
	var child: bool = p.get("role", "") == "child"
	if child: own = ["toy", "sweet", "music"] if h % 2 == 0 else ["sweet", "toy", "game"]
	var trade: Array = BY_TITLE.get(p.get("title", ""), BY_TRADE.get(p.get("key", ""), ["cloth", "jewel", "sweet", "devout"] if p.get("sex", "M") == "W" else ["drink", "tool", "food", "game"]))
	var love: Array = [own[h % own.size()], trade[(h / 7) % trade.size()] if not child else "toy"]
	var like: Array = (own + trade).filter(func(t: String) -> bool: return not t in love)
	var rest: Array = WORDS.keys().filter(func(t: String) -> bool: return not t in love and not t in like)
	return {"love": love, "like": like, "cold": rest[(h / 31) % rest.size()]}


## Why he won't take it at all ("" if he would).
func refuses(p: Dictionary, id: String) -> String:
	var it := Inventory.item(id)
	var tags: Array = it.get("gift", [])
	var child: bool = p.get("role", "") == "child"
	if child and (it.get("alcohol", false) or "arms" in tags or id in ["table_knife", "scissors"]): return "[surprised] For me? Mother would skin me. And you, Captain!"
	var from: String = (p.look as Dictionary).get("region", "iberia") if p.has("look") and p.look is Dictionary else "iberia"
	if from in MUSLIM and it.get("alcohol", false): return "[smile] You mean it kindly, Captain, but wine is not for us. Drink it yourself, and think of me."
	if from in MUSLIM and it.get("pork", false): return "[smile] You mean it kindly, Captain, but that is swine's flesh. I may not."
	return ""


## What he would think of it: "love", "like", "fine" or "cold"; and how much it would count for.
func worth(p: Dictionary, id: String) -> Array:
	var it := Inventory.item(id)
	var tags: Array = it.get("gift", [])
	var t := tastes(p)
	var price := sqrt(float(it.get("price", 1)))
	if tags.any(func(g: String) -> bool: return g in t.love): return ["love", 12.0 + minf(10.0, price * 0.8)]
	if tags.any(func(g: String) -> bool: return g in t.like): return ["like", 7.0 + minf(6.0, price * 0.5)]
	if tags.size() > 0 and tags.all(func(g: String) -> bool: return g == t.cold): return ["cold", 1.0]
	return ["fine", 3.0 + minf(4.0, price * 0.35)]


const THANKS := {
	"love": ["[happy] For me? How did you know? I'll not forget this, Captain.", "[surprised] Oh! There is nothing I'd sooner have had. Thank you, Captain. Truly.", "[happy] Now that is a present! You have an eye, Captain."],
	"like": ["[smile] That's kind of you, Captain. I'll make good use of it.", "[smile] Very handsome. You shouldn't have, and I'm glad you did."],
	"fine": ["[smile] Thank you, Captain. That was a kind thought.", "[thoughtful] For me? Well. Thank you."],
	"cold": ["[thoughtful] Ah. Well. It's the thought, they say.", "Hm. I'm sure somebody will be glad of it."]}

## One from the captain's things is given to him. {"done", "says", "how", "pts"}
func give(p: Dictionary, id: String) -> Dictionary:
	var no := refuses(p, id)
	if no != "": return {"done": false, "says": no, "how": "no", "pts": 0.0}
	var r := of(p, true)
	if int(r.gave) == Game.day: return {"done": false, "says": "[smile] Another? No, Captain, you'll shame me. Not two in one day.", "how": "no", "pts": 0.0}
	if not Inventory.remove(id): return {"done": false, "says": "", "how": "no", "pts": 0.0}
	r.gave = Game.day
	var w := worth(p, id)
	var t := tastes(p)
	for g: String in Inventory.item(id).get("gift", []): if (g in t.love or g in t.like) and not g in r.likes: (r.likes as Array).append(g)
	add(p, w[1])
	var some: Array = THANKS[w[0]]
	return {"done": true, "says": some[(int(p.get("id", 0)) + Game.day) % some.size()], "how": w[0], "pts": w[1]}


## He tells what he is fond of (somebody the captain is at least acquainted with): one thing a day.
func ask(p: Dictionary) -> String:
	var r := of(p, true)
	var t := tastes(p)
	if float(r.pts) < float(LEVELS[1][0]): return "[thoughtful] That's a curious thing to ask of somebody you've hardly met, Captain."
	var left: Array = (t.love + t.like).filter(func(g: String) -> bool: return not g in r.likes)
	if left.is_empty() or int(r.asked) == Game.day: return "[smile] I've told you that, Captain: %s." % _list(r.likes) if not (r.likes as Array).is_empty() else "[smile] Another day, Captain."
	r.asked = Game.day
	(r.likes as Array).append(left[0])
	changed.emit()
	return ("[happy] If you must know: %s. I can't get enough of it." if left[0] in ["music", "physic"] else "[happy] If you must know: %s. I never could resist them.") % WORDS[left[0]] if left[0] in t.love else "[thoughtful] Well, %s, now and then." % WORDS[left[0]]


static func _list(l: Array) -> String:
	return ", ".join(l.map(func(g: String) -> String: return WORDS.get(g, g)))


## What he offers the captain who has come by at night: something to eat, or some small thing (an item's id).
func treat(p: Dictionary) -> String:
	var h := absi(hash("%s %d" % [p.name, Game.day]))
	var by: Dictionary = {"Baker": "queijada", "Fisherman": "sardines", "Chandler": "beeswax_candles", "Cloth Merchant": "silk_ribbons", "Seamstress": "silk_ribbons", "Weaver": "silk_ribbons", "Fishwife": "sardines"}
	if by.has(p.title) and h % 2 == 0: return by[p.title]
	var l: Array = ["bread", "cheese", "figs", "olives", "marmelada", "honey", "queijada", "lemons"]
	if not ((p.look as Dictionary).get("region", "iberia") in MUSLIM): l.append_array(["red_wine", "chourico"])
	if points(p) >= DEAR: l.append_array(["silk_ribbons", "fine_soap", "beeswax_candles", "playing_cards"])
	return l[h % l.size()]


# ------------------------------------------------------------------ trade
## What a shopkeeper takes of the price from this captain (1: all of it).
func share(p: Dictionary) -> float:
	var out := 1.0
	for k: float in OFF: if points(p) >= k: out = OFF[k]
	return out


## Measures of what is in the hold, to give away: one lot of it opened. False if there is none of his own, or it is nothing one would give.
func open_lot(g: String) -> bool:
	if not GOODS.has(g) or Economy.sellable(g) < 1 or Inventory.room("good:" + g) < LOT: return false
	Game.cargo[g] = float(Game.cargo[g]) - 1.0
	if float(Game.cargo[g]) <= 0.001: Game.cargo.erase(g)
	Inventory.add("good:" + g, LOT)
	return true


static func good_item(g: String) -> Dictionary:
	var e: Array = GOODS.get(g, [[], "good_box"])
	var price := maxi(1, roundi(float(Economy.goods.get(g, {}).get("base", 12)) / LOT))
	return {"name": "%s, a measure of it" % Economy.good_name(g), "cat": "gift", "stack": 20, "price": price, "text": "Out of your own hold. %s" % Economy.goods.get(g, {}).get("blurb", ""), "effect": {}, "gift": e[0], "icon": e[1], "alcohol": g in ["wine", "beer"]}
