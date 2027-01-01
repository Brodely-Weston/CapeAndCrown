class_name Address
## Stage 2.84: what people ashore call the captain. Nobody knows who he is until he says so, or until his fame has come before him; and "Captain" is for a man whose name is known:
##   a stranger to them                                  "stranger", "friend", "sir" ...
##   he has told them his name (Friends: told), but it says nothing to them          his name
##   he has told them, and they have heard of him (fame HEARD)                         "Captain"
##   all the world knows him (fame FAMED)                                       "Captain", whether he has told them or not
## His own crew call him Captain always. Every line is written with "Captain" in it, and turned into what that person would say here (say), so no writer need think of it.
## {name}, {first} in a line: his name; {captain}: the word itself, whoever says it.

const HEARD := 40.0               # data/renown.json: "Heard of"
const FAMED := 120.0              # ... "Well known"
const NAME := "Duarte Vaz"        # unless the player says otherwise (New Game)
const OPEN := ["stranger", "friend", "sir", "traveller"]
const BY_NATURE := {"grumpy": ["stranger", "you"], "stern": ["stranger", "sir"], "proud": ["stranger", "sir"], "cheerful": ["friend", "traveller"], "lively": ["friend", "stranger"], "gentle": ["friend", "sir"], "shy": ["sir"], "nervous": ["sir"],
	"sly": ["friend", "stranger"], "weary": ["friend", "sir"], "dreamy": ["traveller", "friend"]}
## What only somebody who knew him for a captain would say.
const ELSE := {"you're a captain, so it's": "you've a kind face, so it's", "you’re a captain, so it’s": "you’ve a kind face, so it’s", "What does a captain want": "What does a stranger want", "A captain ought": "A seafaring man ought",
	"A captain may bring": "A visitor may bring"}

static var _re: RegEx


static func name_() -> String: return Game.captain_name if Game.captain_name.strip_edges() != "" else NAME
static func first() -> String: return name_().get_slice(" ", 0)


## "Master Vaz"; of one name only, that.
static func formal() -> String:
	var n := name_().split(" ", false)
	return "Master " + n[-1]


## Has he told this person who he is? (Nor does one who is fond of him need telling, nor the keeper of the tavern at home, who has known him since he was a boy.)
static func known_to(p: Dictionary) -> bool:
	if p.get("role", "") == "crew": return true
	if Game.port_id == "lisbon" and p.get("key", "") == "Tavern" and p.get("role", "") == "keeper": return true
	var r: Dictionary = Friends.of(p)
	return bool(r.get("told", false)) or float(r.get("pts", 0.0)) >= 18.0


## Is he a captain to this person?
static func is_captain(p: Dictionary) -> bool:
	return p.get("role", "") == "crew" or Renown.fame >= FAMED or Renown.fame >= HEARD and known_to(p)


## What this person calls him to his face.
static func word(p: Dictionary) -> String:
	if is_captain(p): return "Captain"
	if p.get("role", "") == "child": return "mister"
	if known_to(p):
		return first() if Friends.points(p) >= 18.0 or p.get("nature", "") in ["cheerful", "lively"] or p.get("key", "") == "Tavern" else formal()
	var some: Array = BY_NATURE.get(p.get("nature", ""), OPEN)
	if p.get("role", "") == "keeper": some = ["sir", "friend"]
	return some[absi(int(p.get("id", 0))) % some.size()]


## A line as this person would say it to him.
static func say(p: Dictionary, text: String) -> String:
	if not is_captain(p):
		for k: String in ELSE: text = text.replace(k, ELSE[k])
		if text.contains("Captain"):
			if _re == null: _re = RegEx.create_from_string("(?<!the )(?<!War )(?<!The )\\bCaptain\\b(?!( \\p{Lu}|’s|'s| of))")
			var w := word(p)
			var out := ""
			var at := 0
			for m: RegExMatch in _re.search_all(text):
				var before := text.substr(0, m.get_start())
				var tail := before.strip_edges(false, true)
				var opens := tail == "" or tail.right(1) in [".", "!", "?", "…", "]", "“", "\"", ":"] or before.ends_with("\n")
				out += text.substr(at, m.get_start() - at) + (w.left(1).to_upper() + w.substr(1) if opens else w)
				at = m.get_end()
			text = out + text.substr(at)
	return text.replace("{name}", name_()).replace("{first}", first()).replace("{captain}", "Captain")


# ------------------------------------------------------------------ telling them
## May he introduce himself to this person? (Not to one who knows him already, by acquaintance or by fame.)
static func can_tell(p: Dictionary) -> bool:
	return not known_to(p) and Renown.fame < FAMED


static func tells() -> String:
	return "My name is %s%s." % [name_(), ", of the %s" % Game.ship_name if Game.ship_name != "" else ""]


## He does; and what is said to it.
static func tell(p: Dictionary) -> String:
	Friends.of(p, true).told = true
	Friends.add(p, 1.0)
	var he := String(p.get("name", "")).get_slice(" ", 0)
	if p.get("role", "") == "child": return "[happy] I'm %s! Is that your ship?" % he
	if Renown.fame >= HEARD:
		return ["[surprised] %s? The one they talk of on the quay? Then it's Captain, I think." % name_(), "[thoughtful] %s… I have heard that name. Welcome, Captain." % name_(),
			"[smile] So you are %s. I'd pictured you taller, Captain." % name_()][absi(int(p.get("id", 0))) % 3]
	match String(p.get("nature", "")):
		"grumpy": return "[calm] %s. If you say so. It's nothing to me, but I'll know you again." % name_()
		"stern", "proud": return "[calm] %s. The name is new to me. I shall remember it, for good or ill." % formal()
		"shy", "nervous": return "[smile] Oh. I'm… %s. Good day, %s." % [he, formal()]
		"sly": return "[sly] %s. I'll remember that. A name is always worth something." % name_()
		"cheerful", "lively": return "[happy] Well met, %s! %s, they call me." % [first(), he]
	return ["[smile] %s. I don't know the name, but I do now. I am %s." % [formal(), he], "[calm] Well met, %s. I'm %s." % [formal(), he], "[smile] Then you're no stranger any more. %s, at your service." % he][absi(int(p.get("id", 0))) % 3]
