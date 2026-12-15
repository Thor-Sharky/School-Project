extends Node
## Plays sound effects and music (autoloaded as `AudioManager`).
##
##  * Sound effects come from res://Assets/Audio/SFX/<name>.wav and play on a
##    small pool of players on the "SFX" bus. A sound that is already playing
##    several times at once, or was started a moment ago, is skipped so that
##    e.g. a burst of ten coins does not clip.
##  * Music comes from res://Assets/Audio/Music/<name>.wav (imported as loops)
##    and cross-fades between two players on the "Music" bus.
##  * Room ambience comes from res://Assets/Audio/Ambience/<name>.wav (loops)
##    and cross-fades quietly on the "SFX" bus, so the Sounds slider sets it.
## Runs while the tree is paused so menus keep their sounds and music.

const SFX_DIR := "res://Assets/Audio/SFX/"
const MUSIC_DIR := "res://Assets/Audio/Music/"
const AMBIENCE_DIR := "res://Assets/Audio/Ambience/"
## Ambience sits well under the effects.
const AMBIENCE_DB := -13.0
const POOL_SIZE := 10
const MAX_SAME_SOUND := 3
const MIN_REPEAT_MSEC := 30
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

var current_track: String = ""
var current_ambience: String = ""

var _pool: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}            # name -> AudioStream (or null if missing)
var _last_played: Dictionary = {}      # name -> ticks msec
var _music: Array[AudioStreamPlayer] = []
var _active_music: int = 0
var _music_tween: Tween
var _ambience: Array[AudioStreamPlayer] = []
var _active_ambience: int = 0
var _ambience_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		p.bus = SFX_BUS
		add_child(p)
		_pool.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.name = "Music%d" % i
		m.bus = MUSIC_BUS
		m.volume_db = -80.0
		add_child(m)
		_music.append(m)
	for i in 2:
		var a := AudioStreamPlayer.new()
		a.name = "Ambience%d" % i
		a.bus = SFX_BUS
		a.volume_db = -80.0
		add_child(a)
		_ambience.append(a)


## Stops everything and drops every stream reference.
func release_all() -> void:
	if _music_tween:
		_music_tween.kill()
	if _ambience_tween:
		_ambience_tween.kill()
	current_track = ""
	current_ambience = ""
	for p in _pool + _music + _ambience:
		p.stop()
		p.stream = null
	_cache.clear()


## Quits the game once the audio server has let go of every playing sound
## (it frees stopped playbacks on its next mix + update).
func quit_game() -> void:
	release_all()
	await get_tree().create_timer(0.1, true, false, true).timeout
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		release_all()
		OS.delay_msec(60)


# ------------------------------------------------------------------------ sfx
## Plays a one-shot sound. `pitch_variation` randomises the pitch by up to
## +/- that fraction; `volume_db` is added to the clip's level.
## Returns the player used, or null if the sound was skipped.
func play_sfx(sfx_name: String, pitch_variation: float = 0.0, volume_db: float = 0.0) -> AudioStreamPlayer:
	var stream := get_sfx(sfx_name)
	if stream == null:
		return null
	var now := Time.get_ticks_msec()
	if _last_played.has(sfx_name) and now - int(_last_played[sfx_name]) < MIN_REPEAT_MSEC:
		return null
	if _count_playing(stream) >= MAX_SAME_SOUND:
		return null
	var player := _free_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.play()
	_last_played[sfx_name] = now
	return player


## Loads (and caches) a sound effect. Missing sounds warn once and return null.
func get_sfx(sfx_name: String) -> AudioStream:
	if not _cache.has(sfx_name):
		var path := SFX_DIR + sfx_name + ".wav"
		if ResourceLoader.exists(path):
			_cache[sfx_name] = load(path)
		else:
			push_warning("AudioManager: missing sound effect '%s'" % sfx_name)
			_cache[sfx_name] = null
	return _cache[sfx_name]


func has_sfx(sfx_name: String) -> bool:
	return ResourceLoader.exists(SFX_DIR + sfx_name + ".wav")


func stop_all_sfx() -> void:
	for p in _pool:
		p.stop()


func _count_playing(stream: AudioStream) -> int:
	var n := 0
	for p in _pool:
		if p.playing and p.stream == stream:
			n += 1
	return n


## A free player, or the one that has been playing the longest.
func _free_player() -> AudioStreamPlayer:
	var oldest := _pool[0]
	for p in _pool:
		if not p.playing:
			return p
		if p.get_playback_position() > oldest.get_playback_position():
			oldest = p
	return oldest


# ---------------------------------------------------------------------- music
## Cross-fades to the named track. Does nothing if it is already playing.
func play_music(track_name: String, fade_time: float = 1.0) -> void:
	if track_name == current_track and _music[_active_music].playing:
		return
	var path := MUSIC_DIR + track_name + ".wav"
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: missing music track '%s'" % track_name)
		return
	current_track = track_name
	var old := _music[_active_music]
	_active_music = 1 - _active_music
	var new := _music[_active_music]
	new.stream = load(path)
	new.volume_db = -40.0
	new.play()
	_fade(old, new, fade_time)


## Fades the current track out.
func stop_music(fade_time: float = 1.0) -> void:
	current_track = ""
	_fade(_music[_active_music], null, fade_time)


func is_music_playing() -> bool:
	return current_track != "" and _music[_active_music].playing


func get_music_player() -> AudioStreamPlayer:
	return _music[_active_music]


func _fade(out_player: AudioStreamPlayer, in_player: AudioStreamPlayer, fade_time: float) -> void:
	if _music_tween:
		_music_tween.kill()
	# Any player that is neither fading in nor out is silenced right away.
	for m in _music:
		if m != out_player and m != in_player:
			m.stop()
	if fade_time <= 0.0:
		if out_player:
			out_player.stop()
		if in_player:
			in_player.volume_db = 0.0
		return
	_music_tween = create_tween().set_parallel(true)
	if in_player:
		_music_tween.tween_property(in_player, "volume_db", 0.0, fade_time * 0.8) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if out_player and out_player.playing:
		_music_tween.tween_property(out_player, "volume_db", -60.0, fade_time) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_music_tween.chain().tween_callback(out_player.stop)
	elif not in_player:
		_music_tween.kill()


# ------------------------------------------------------------------- ambience
## Cross-fades the room ambience to `amb_name` ("" fades it out).
func play_ambience(amb_name: String, fade_time: float = 1.5) -> void:
	if amb_name == current_ambience:
		return
	var path := AMBIENCE_DIR + amb_name + ".wav"
	if amb_name != "" and not ResourceLoader.exists(path):
		push_warning("AudioManager: missing ambience '%s'" % amb_name)
		return
	current_ambience = amb_name
	var old := _ambience[_active_ambience]
	_active_ambience = 1 - _active_ambience
	var new := _ambience[_active_ambience]
	if _ambience_tween:
		_ambience_tween.kill()
		_ambience_tween = null
	new.stop()
	if amb_name != "":
		new.stream = load(path)
		new.volume_db = -50.0
		new.play()
	if fade_time <= 0.0:
		old.stop()
		new.volume_db = AMBIENCE_DB
		return
	_ambience_tween = create_tween().set_parallel(true)
	if amb_name != "":
		_ambience_tween.tween_property(new, "volume_db", AMBIENCE_DB, fade_time) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old.playing:
		_ambience_tween.tween_property(old, "volume_db", -60.0, fade_time)
		_ambience_tween.chain().tween_callback(old.stop)
	elif amb_name == "":
		_ambience_tween.kill()


func stop_ambience(fade_time: float = 1.0) -> void:
	play_ambience("", fade_time)


func is_ambience_playing() -> bool:
	return current_ambience != "" and _ambience[_active_ambience].playing


## Muffles the music (low-pass on the Music bus), e.g. while paused.
func set_music_muffled(on: bool) -> void:
	var bus := AudioServer.get_bus_index(MUSIC_BUS)
	if bus >= 0 and AudioServer.get_bus_effect_count(bus) > 0:
		AudioServer.set_bus_effect_enabled(bus, 0, on)


func is_music_muffled() -> bool:
	var bus := AudioServer.get_bus_index(MUSIC_BUS)
	return bus >= 0 and AudioServer.get_bus_effect_count(bus) > 0 \
			and AudioServer.is_bus_effect_enabled(bus, 0)
