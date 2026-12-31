class_name Personality
## Stage 2.54: what sort of person somebody is. It keeps nobody from anything: everyone walks, works, laughs and frowns as before; it only makes some of it likelier. By it are chosen
## the way he goes about (CharacterRig.GAITS), the look he has when nothing is the matter (Moods), what he does with himself when he has nothing to do (TownPoses.act), how fast he works,
## how long he stands about after a talk, the voice he has, and what he likes to be given (scripts/friends.gd).

const KINDS := {
	"cheerful": {"word": "Cheerful", "face": "cheerful", "gaits": ["easy", "brisk", "graceful"], "child": ["skip", "skip", "skip", "scamper"], "moods": {"smile": 5, "happy": 3, "": 2}, "does": ["wave", "dance", "hips", "stretch"], "child_does": ["hop", "dance", "wave", "toss"],
		"tempo": 1.08, "pace": 1.05, "linger": 5.5, "voice": 1, "says": "smile", "likes": ["sweet", "drink", "music"]},
	"lively": {"word": "Lively", "face": "genki", "gaits": ["brisk", "brisk", "swagger"], "child": ["scamper", "scamper", "skip"], "moods": {"happy": 4, "smile": 3, "surprised": 1, "": 2}, "does": ["bounce", "wave", "hips", "dance"], "child_does": ["hop", "bounce", "toss", "dance"],
		"tempo": 1.25, "pace": 1.16, "linger": 3.5, "voice": 3, "says": "happy", "likes": ["curio", "drink", "arms"]},
	"gentle": {"word": "Gentle", "face": "gentle", "gaits": ["easy", "stroll", "graceful"], "child": ["easy", "skip"], "moods": {"smile": 4, "": 5, "thoughtful": 1}, "does": ["clasp", "clasp", "", "think"], "child_does": ["clasp", "crouch", ""],
		"tempo": 0.96, "pace": 0.95, "linger": 6.5, "voice": 2, "says": "smile", "likes": ["cloth", "devout", "sweet"]},
	"shy": {"word": "Shy", "face": "gentle", "gaits": ["demure", "easy"], "child": ["easy", "easy", "scamper"], "moods": {"": 6, "worried": 2, "smile": 2}, "does": ["fidget", "clasp", "fidget", "behind"], "child_does": ["fidget", "crouch", "kick"],
		"tempo": 0.95, "pace": 1.02, "linger": 3.0, "voice": 2, "says": "", "likes": ["cloth", "book", "sweet"]},
	"grumpy": {"word": "Grumpy", "face": "stern", "gaits": ["swagger", "weary", "brisk"], "child": ["easy", "scamper"], "moods": {"stern": 5, "angry": 2, "": 3, "sad": 1}, "does": ["crossed", "crossed", "hips", "kick"], "child_does": ["crossed", "kick", "kick", "sulk"],
		"tempo": 0.98, "pace": 1.0, "linger": 2.5, "voice": 0, "says": "stern", "likes": ["drink", "food", "tool"]},
	"weary": {"word": "Listless", "face": "sleepy", "gaits": ["weary", "weary", "stroll"], "child": ["easy"], "moods": {"sad": 4, "": 4, "thoughtful": 2}, "does": ["yawn", "slump", "slump", "stretch", "brow"], "child_does": ["yawn", "sulk", "crouch"],
		"tempo": 0.68, "pace": 0.80, "linger": 7.0, "voice": 0, "says": "", "likes": ["drink", "food", "spice"]},
	"proud": {"word": "Proud", "face": "cool", "gaits": ["stately", "swagger", "graceful"], "child": ["easy", "skip"], "moods": {"": 5, "stern": 2, "sly": 1, "smile": 2}, "does": ["hips", "behind", "hips"], "child_does": ["hips", "crossed", "wave"],
		"tempo": 1.0, "pace": 0.94, "linger": 3.5, "voice": 0, "says": "", "likes": ["jewel", "cloth", "curio"]},
	"nervous": {"word": "Nervous", "face": "calm", "gaits": ["brisk", "easy"], "child": ["scamper", "easy"], "moods": {"worried": 5, "surprised": 1, "": 4}, "does": ["fidget", "fidget", "lookout", "brow"], "child_does": ["fidget", "bounce", "clasp"],
		"tempo": 1.15, "pace": 1.12, "linger": 2.5, "voice": 3, "says": "worried", "likes": ["devout", "physic", "food"]},
	"stern": {"word": "Stern", "face": "stern", "gaits": ["stately", "brisk"], "child": ["easy"], "moods": {"stern": 5, "": 5, "thoughtful": 1}, "does": ["behind", "crossed", "clasp"], "child_does": ["crossed", "behind", "clasp"],
		"tempo": 1.03, "pace": 1.0, "linger": 3.0, "voice": 0, "says": "stern", "likes": ["book", "arms", "devout"]},
	"sly": {"word": "Sly", "face": "cool", "gaits": ["swagger", "easy", "stroll"], "child": ["scamper", "skip"], "moods": {"sly": 5, "smile": 2, "": 3}, "does": ["think", "hips", "crossed", "lean_back"], "child_does": ["toss", "crouch", "wave", "kick"],
		"tempo": 1.0, "pace": 0.98, "linger": 4.5, "voice": 3, "says": "sly", "likes": ["jewel", "drink", "spice"]},
	"dreamy": {"word": "Dreamy", "face": "sleepy", "gaits": ["stroll", "stroll", "graceful"], "child": ["skip", "easy"], "moods": {"thoughtful": 5, "smile": 2, "": 3, "sad": 1}, "does": ["think", "gaze", "gaze", "clasp"], "child_does": ["gaze", "crouch", "hop"],
		"tempo": 0.84, "pace": 0.86, "linger": 6.0, "voice": 2, "says": "thoughtful", "likes": ["book", "curio", "music"]},
}
## Stage 2.65: when he gets up and goes to bed: how likely early, as most do, or late.
const HOURS := {"cheerful": {"early": 3, "usual": 5, "late": 2}, "lively": {"early": 1.5, "usual": 5, "late": 4}, "gentle": {"early": 4, "usual": 5, "late": 1}, "shy": {"early": 3.5, "usual": 5, "late": 1.5}, "grumpy": {"early": 3.5, "usual": 5, "late": 1.5}, "weary": {"early": 0.8, "usual": 4, "late": 5.2}, "proud": {"early": 1.5, "usual": 5, "late": 3.5}, "nervous": {"early": 3, "usual": 5, "late": 2}, "stern": {"early": 6, "usual": 4, "late": 0.5}, "sly": {"early": 1, "usual": 4, "late": 5}, "dreamy": {"early": 1, "usual": 4, "late": 5}}


## [how much later than most he rises, and how much later he goes to bed], in minutes.
static func hours(kind: String, rng: RandomNumberGenerator) -> Array:
	match pick(HOURS.get(kind, HOURS.gentle), rng.randf()):
		"early": return [rng.randf_range(-125.0, -45.0), rng.randf_range(-110.0, -30.0)]
		"late": return [rng.randf_range(60.0, 185.0), rng.randf_range(70.0, 230.0)]
	return [rng.randf_range(-25.0, 30.0), rng.randf_range(-25.0, 45.0)]


## How likely each is, by what somebody is.
const SHARE := {
	"child": {"cheerful": 4, "lively": 4, "gentle": 1, "shy": 2, "grumpy": 1, "weary": 0.6, "proud": 0.6, "nervous": 1, "stern": 0.2, "sly": 1.5, "dreamy": 1.6},
	"old": {"cheerful": 1.5, "lively": 0.4, "gentle": 3, "shy": 0.6, "grumpy": 2.6, "weary": 2.4, "proud": 1, "nervous": 0.8, "stern": 1.4, "sly": 1, "dreamy": 1.6},
	"guard": {"cheerful": 0.5, "lively": 0.6, "gentle": 0.3, "shy": 0.2, "grumpy": 1.6, "weary": 1.2, "proud": 2, "nervous": 0.6, "stern": 4, "sly": 0.6, "dreamy": 0.4},
	"keeper": {"cheerful": 2.4, "lively": 1.2, "gentle": 1.8, "shy": 0.4, "grumpy": 1.1, "weary": 0.6, "proud": 1.8, "nervous": 0.6, "stern": 1.4, "sly": 1.8, "dreamy": 0.6},
	"dock": {"cheerful": 1.6, "lively": 1.8, "gentle": 0.6, "shy": 0.4, "grumpy": 2, "weary": 2.4, "proud": 1, "nervous": 0.4, "stern": 0.8, "sly": 1.2, "dreamy": 0.6},
	"": {"cheerful": 2, "lively": 1.4, "gentle": 2, "shy": 1.2, "grumpy": 1.4, "weary": 1.3, "proud": 1.1, "nervous": 1.2, "stern": 0.9, "sly": 1.2, "dreamy": 1.2},
}
const MOOD_FOR := 17.0          # seconds he keeps one look


## Which he is (rng: his own).
static func choose(job: Dictionary, old: bool, rng: RandomNumberGenerator) -> String:
	var s: Dictionary = SHARE["child" if job.role == "child" else "guard" if job.title in ["Palace Guard", "Watchman", "Night Watchman", "Town Guard"] else "keeper" if job.role == "keeper" else "dock" if job.role == "dock" else "old" if old else ""]
	return pick(s, rng.randf())


## One of {name: weight} by a number from 0 to 1.
static func pick(s: Dictionary, r: float) -> String:
	var all := 0.0
	for k in s: all += float(s[k])
	r *= all
	for k in s:
		r -= float(s[k])
		if r < 0.0: return k
	return s.keys()[0]


static func of(p: Dictionary) -> Dictionary:
	return KINDS.get(p.get("nature", ""), KINDS.gentle)


## A way of walking that suits him, or the one he would have had.
static func gait(kind: String, child: bool, else_: String, rng: RandomNumberGenerator) -> String:
	if else_ in ["march", "laden", "shuffle"] or rng.randf() > (0.8 if child else 0.62): return else_
	var l: Array = KINDS[kind]["child" if child else "gaits"]
	return l[rng.randi() % l.size()]


## The look he has just now, with nothing the matter.
static func mood(p: Dictionary, t: float) -> String:
	var n := int(t / MOOD_FOR + float(p.get("id", 0)) * 0.37)
	return pick(of(p).moods, float(absi(hash([p.get("id", 0), n])) % 1000) / 1000.0)


## Something he does with himself when he has nothing to do ("": nothing in particular).
static func idle(p: Dictionary, rng: RandomNumberGenerator) -> String:
	var l: Array = of(p)["child_does" if p.get("role", "") == "child" else "does"]
	return l[rng.randi() % l.size()]
