class_name Moods
## Stage 1.92: how a thing is said. Any line somebody speaks may begin with a mood in square brackets -- "[worried] There's been a light on the water" -- which is never
## shown: it is on his face while he says it, and on his picture beside the words. What has none is said the way he is: a guard sternly, most people with a smile.

const ALL := ["", "calm", "smile", "happy", "surprised", "thoughtful", "worried", "sad", "sly", "stern", "angry"]
## What a listener looks like when he hears something said that way.
const HEARD := {"smile": ["smile", ""], "happy": ["happy", "smile", "happy"], "surprised": ["surprised", "thoughtful", ""], "thoughtful": ["thoughtful", ""], "worried": ["worried", "thoughtful", "surprised"],
	"sad": ["sad", "worried", "sad"], "sly": ["happy", "surprised", "smile"], "stern": ["", "worried"], "angry": ["surprised", "angry", "worried"], "": ["", "smile"]}


## [the mood ("" if it isn't said), the words without it]
static func split(text: String) -> Array:
	if text.begins_with("["):
		var to := text.find("]")
		if to > 1 and text.substr(1, to - 1) in ALL: return [text.substr(1, to - 1), text.substr(to + 1).strip_edges(true, false)]
	return ["", text]


static func words(text: String) -> String:
	return split(text)[1]


## The mood of a line as said by this person: the line's own, or his usual one.
static func of(p: Dictionary, mood: String) -> String:
	if mood == "calm": return ""
	if mood != "": return mood
	if p.get("title", "") in ["Palace Guard", "Watchman", "Night Watchman", "Town Guard"]: return "stern"
	if p.has("nature") and (int(p.get("id", 0)) + Time.get_ticks_msec() / 8000) % 3 != 0: return Personality.of(p).says      # (Stage 2.54: mostly as he is, not always)
	return "" if p.get("archetype", "") in ["stern", "cool"] else "smile"
