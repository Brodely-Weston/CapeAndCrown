extends Node
## Stage 1.28: background music (autoload "Music"). Mild instrumentals from assets/audio/music/ (made by
## tools/audio/build_music.py and build_world_music.py), one at a time with a quiet spell between them, so the sea and
## the wind are heard too. Stage 1.72: the tunes are those of the region the ship is in, by day or by night
## (scripts/regions.gd), with one of the crew's own now and then. A tune begun is played out when a border is crossed;
## only a jump across the world (a loaded game, a new one) cuts it short. No new tune starts in a heavy storm. Plays on
## the Music bus (Settings: Music volume) and carries on across scene changes. Silent while the game is paused.
## Stage 1.90: music and the sounds about it take turns. There is one tune at a time, whatever starts it: a new one takes over from
## the last in a short crossfade, and somebody playing on the shore (region_audio.gd) falls silent for it. While a tune plays nothing
## else is begun -- no birds, bells, voices or creaking timbers (but the sea goes on: Stage 2.21, sea_audio.gd); a while after it they come in again
## (let_ambient). And a tune whose time has come waits for the sound that is in the air (ambient).

const THEME := "cape_and_crown"      # Stage 1.76: the main theme, for the prologue film (tools/audio/build_theme.py)
const JUMP := 6000.0         # metres between two looks: no ship sails that far in a second
const GAP_MIN := 60.0        # seconds between tunes: the world's own sounds have the air then
const GAP_MAX := 150.0
const CROSS := 1.6           # seconds one tune takes to give way to another
const AFTER := 5.0           # ...and of quiet after a tune before anything else is heard
const BEFORE := 2.5          # ...and after anything else before a tune
const FIRST_GAP := 4.0

var enabled := true
var _player: AudioStreamPlayer
var _old: AudioStreamPlayer      # the one giving way
var _guest: AudioStreamPlayer3D  # somebody playing on the shore
var _since := 1000.0             # seconds since the last tune ended
var _air := 0.0                  # seconds more that some other sound is in the air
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
	_old = AudioStreamPlayer.new()
	_old.bus = _player.bus
	add_child(_old)
	for p: AudioStreamPlayer in [_player, _old]: p.finished.connect(_ended.bind(p))
	if DisplayServer.get_name() == "headless":
		enabled = false


## Fade the current tune out (a cutscene with its own sound, say); another follows after the usual quiet spell.
func stop(fade := 2.0) -> void:
	_fade = -1.0 / maxf(fade, 0.01)
	_wait = _rng.randf_range(GAP_MIN, GAP_MAX)


func playing() -> bool:
	return _player.playing and not _player.stream_paused


func _ended(p: AudioStreamPlayer) -> void:
	if p != _player: return
	_since = 0.0
	_wait = maxf(_wait, _rng.randf_range(GAP_MIN, GAP_MAX))


## May some other sound be begun now? Not while there is a tune, nor just after it, nor when the next is only waiting for quiet.
func let_ambient() -> bool:
	return not enabled or (not _player.playing and _since > AFTER and _wait > 0.0)


## Some other sound has begun, so many seconds long.
func ambient(seconds: float) -> void:
	_air = maxf(_air, seconds)


## Somebody is playing on the shore: he has the air, till a tune takes it.
func guest(p: AudioStreamPlayer3D, seconds: float) -> void:
	_guest = p
	hold(seconds + 10.0)


## How many tunes can be heard now (tests: never more than one but in the moment of a change).
func sounding() -> int:
	var n := 0
	for p in [_player, _old, _guest if is_instance_valid(_guest) else null]:
		if p != null and p.playing and p.volume_db > -40.0: n += 1
	return n


## The main theme, now: the prologue film opens (scripts/prologue.gd), which it is scored to. It plays to its
## end, the last chord dying away as the town appears.
func theme() -> void:
	if enabled:
		_player.stop()
		_old.stop()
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
	if at == null: return "home"
	return "sea:%s:%s" % [Regions.sea_at(at), Regions.at_place(at)] if offshore(at) else Regions.at_place(at)


## Stage 2.56: out on the open sea (the tunes of the seas are for there and nowhere else): under way, with no coast near.
const OFFSHORE := 1500.0         # metres
func offshore(at: Vector2) -> bool:
	var s := get_tree().current_scene
	return s != null and s.scene_file_path.ends_with("main.tscn") and not s.ship.docked and s.cine_focus == null and World.coast_distance(at.x, at.y) > OFFSHORE


## Carried across the world with a tune playing that isn't heard there: let it go and begin afresh.
func _watch_jump() -> void:
	var at = place()
	if at != null and _at != null and Vector2(World.wrap_dx(at.x - _at.x), at.y - _at.y).length() > JUMP and get_tree().current_scene.get("cine_focus") == null:
		if _player.playing and not Regions.tunes(region(), Game.period() == "Night").has(_last):
			_play(pick(region(), Game.period() == "Night"))      # (a quick change, one into the other)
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
		_old.stream_paused = paused
	if paused:
		return
	_look -= delta
	if _look <= 0.0 and not Loading.active:
		_look = 1.0
		_watch_jump()
	if _old.playing:
		_old.volume_db -= 45.0 / CROSS * delta
		if _old.volume_db <= -44.0: _old.stop()
	_air = maxf(0.0, _air - delta)
	if _player.playing:
		if _fade >= 0.0 and _player.volume_db < 0.0: _player.volume_db = minf(0.0, _player.volume_db + 45.0 / CROSS * delta)
		if _fade < 0.0:
			_player.volume_db = maxf(-60.0, _player.volume_db + _fade * 60.0 * delta)
			if _player.volume_db <= -59.0:
				_player.stop()
				_fade = 1.0
				_since = 0.0
		return
	_since += delta
	_wait -= delta
	if _wait > 0.0 or _hush(delta):
		return
	if World.storm > 0.7:
		_wait = 15.0                              # in a gale the sea is the music
		return
	_play(pick(region(), Game.period() == "Night"))


## The tune is due but something else is still in the air: wait for it, and a moment more.
var _held := 0.0
func _hush(delta: float) -> bool:
	_held = 0.0 if _air > 0.0 else _held + delta
	return _held < BEFORE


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
	if _player.playing:                          # the one playing gives way
		var p := _old
		_old = _player
		_player = p
		_player.stop()
		_player.volume_db = -30.0
	else: _player.volume_db = 0.0
	if is_instance_valid(_guest):                # and so does whoever was playing on the shore
		var g := _guest
		var tw := g.create_tween()
		tw.tween_property(g, "volume_db", -60.0, CROSS)
		tw.tween_callback(g.queue_free)
		_guest = null
	_held = 0.0
	_player.stream = load(path)
	_fade = 1.0
	_player.play()
