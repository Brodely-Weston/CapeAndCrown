extends Node
## Stage 1.28: background music (autoload "Music"). Mild instrumentals from assets/audio/music/ (made by
## tools/audio/build_music.py), one at a time with a quiet spell between them, so the sea and the wind are heard
## too. At night the quiet night piece is the likelier choice; no new tune starts in a heavy storm. Plays on the
## Music bus (Settings: Music volume) and carries on across scene changes. Silent while the game is paused.

const TRACKS := {
	"leaving_the_tagus": {"day": 1.0, "night": 0.3},
	"the_long_swell": {"day": 1.0, "night": 0.8},
	"saltwater_reel": {"day": 1.0, "night": 0.2},
	"lantern_watch": {"day": 0.4, "night": 1.6},
}
const GAP_MIN := 25.0        # seconds of silence between tunes
const GAP_MAX := 70.0
const FIRST_GAP := 4.0

var enabled := true
var _player: AudioStreamPlayer
var _wait := FIRST_GAP
var _last := ""
var _fade := 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # (it watches the pause itself, below)
	_rng.randomize()
	_player = AudioStreamPlayer.new()
	_player.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	add_child(_player)
	_player.finished.connect(func(): _wait = _rng.randf_range(GAP_MIN, GAP_MAX))
	if DisplayServer.get_name() == "headless":
		enabled = false


## Fade the current tune out (a cutscene with its own sound, say); another follows after the usual quiet spell.
func stop(fade := 2.0) -> void:
	_fade = -1.0 / maxf(fade, 0.01)
	_wait = _rng.randf_range(GAP_MIN, GAP_MAX)


func _process(delta: float) -> void:
	if not enabled:
		return
	# Stage 1.63: the game paused (the pause menu, and the settings or saves opened from it): the tune holds where
	# it is and goes on from there when play resumes; the quiet spell between tunes waits too. (The port screen
	# doesn't pause the game, so the music plays on there.)
	# (Stage 1.71: behind the loading screen the game is held too, but that is no pause: the tune plays on)
	var paused := get_tree().paused and not Loading.active
	if _player.stream_paused != paused:
		_player.stream_paused = paused
	if paused:
		return
	if _player.playing:
		if _fade < 0.0:
			_player.volume_db = maxf(-60.0, _player.volume_db + _fade * 60.0 * delta)
			if _player.volume_db <= -59.0:
				_player.stop()
				_fade = 1.0
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if World.storm > 0.7:
		_wait = 15.0                              # in a gale the sea is the music
		return
	_play(_pick())


func _pick() -> String:
	var night := Game.period() == "Night"
	var total := 0.0
	var pool: Array = []
	for id in TRACKS:
		if id == _last:
			continue
		var w: float = TRACKS[id]["night" if night else "day"]
		pool.append([id, w])
		total += w
	var r := _rng.randf() * total
	for p in pool:
		r -= p[1]
		if r <= 0.0:
			return p[0]
	return pool[-1][0]


func _play(id: String) -> void:
	var path := "res://assets/audio/music/%s.ogg" % id
	if not ResourceLoader.exists(path):
		_wait = 60.0
		return
	_last = id
	_player.stream = load(path)
	_player.volume_db = 0.0
	_fade = 1.0
	_player.play()
