extends Node
## Stage 1.28: background music (autoload "Music"). Mild instrumentals from assets/audio/music/ (made by
## tools/audio/build_music.py and build_world_music.py), one at a time with a quiet spell between them, so the sea and
## the wind are heard too. Stage 1.72: the tunes are those of the region the ship is in, by day or by night
## (scripts/regions.gd), with one of the crew's own now and then. A tune begun is played out when a border is crossed;
## only a jump across the world (a loaded game, a new one) cuts it short. No new tune starts in a heavy storm. Plays on
## the Music bus (Settings: Music volume) and carries on across scene changes. Silent while the game is paused.

const THEME := "cape_and_crown"      # Stage 1.76: the main theme, for the prologue film (tools/audio/build_theme.py)
const JUMP := 6000.0         # metres between two looks: no ship sails that far in a second
const GAP_MIN := 25.0        # seconds of silence between tunes
const GAP_MAX := 70.0
const FIRST_GAP := 4.0

var enabled := true
var _player: AudioStreamPlayer
var _wait := FIRST_GAP
var _last := ""
var _at = null               # where we were at the last look (Vector2; null in the menus)
var _look := 0.0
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


func playing() -> bool:
	return _player.playing and not _player.stream_paused


## The main theme, now: the prologue film opens (scripts/prologue.gd), which it is scored to. It plays to its
## end, the last chord dying away as the town appears.
func theme() -> void:
	if enabled:
		_player.stop()
		_play(THEME)


## We are about to be somewhere else for a good reason (the film is over): not a jump that cuts a tune short.
func forget_place() -> void:
	_at = null


## Start no tune for this many seconds yet (someone is playing on the shore: scripts/region_audio.gd).
func hold(seconds: float) -> void:
	_wait = maxf(_wait, seconds)


## Where the music is to be from: the ship (or where a cutscene's camera has gone), the port we are ashore in, or null
## in the menus.
func place():
	var s := get_tree().current_scene
	if s == null:
		return null
	if s.scene_file_path.ends_with("main.tscn"):
		var f = s.cine_focus
		var p: Vector3 = f if f != null else s.ship.position
		return Vector2(p.x, p.z)
	if s.scene_file_path.ends_with("town.tscn"):
		var p := World.port_by_id(Game.port_id)
		if not p.is_empty():
			return Vector2(p.dock[0], p.dock[1])
	return null


func region() -> String:
	var at = place()
	return "home" if at == null else Regions.at_place(at)


## Carried across the world with a tune playing that isn't heard there: let it go and begin afresh.
func _watch_jump() -> void:
	var at = place()
	if at != null and _at != null and Vector2(World.wrap_dx(at.x - _at.x), at.y - _at.y).length() > JUMP and get_tree().current_scene.get("cine_focus") == null:
		if _player.playing and not Regions.tunes(Regions.at_place(at), Game.period() == "Night").has(_last):
			stop(2.5)
			_wait = FIRST_GAP
	if at != null:
		_at = at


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
	_look -= delta
	if _look <= 0.0 and not Loading.active:
		_look = 1.0
		_watch_jump()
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
	_play(pick(region(), Game.period() == "Night"))


## A tune for a region, never the same twice running.
func pick(where: String, night: bool) -> String:
	var total := 0.0
	var pool: Array = []
	var tunes := Regions.tunes(where, night)
	for id in tunes:
		if id == _last:
			continue
		var w: float = tunes[id]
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
