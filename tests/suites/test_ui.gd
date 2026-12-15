extends "res://tests/test_case.gd"
## Stage 7: audio (sound effects, looping music, cross-fades, volume
## settings), the HUD, sign dialogue, the pause menu, the main menu, the end
## screens and the full scene flow between them.

const MAIN := "res://Main.tscn"
const MENU := "res://Scenes/MainMenu/MainMenu.tscn"
const GAME_OVER := "res://Scenes/UI/GameOver.tscn"
const VICTORY := "res://Scenes/UI/Victory.tscn"

var _saved_music: float
var _saved_sfx: float


func run() -> void:
	_saved_music = Settings.music_volume
	_saved_sfx = Settings.sfx_volume
	_test_every_sound_exists()
	await _test_sfx_playback()
	await _test_music()
	_test_volume_settings()
	await _test_hud()
	await _test_sign_dialog()
	await _test_pause_menu()
	await _test_main_menu()
	await _test_end_screens()
	await _test_run_end_flow()
	# Leave the player's settings as they were.
	Settings.set_music_volume(_saved_music)
	Settings.set_sfx_volume(_saved_sfx)
	Settings.save_settings()
	AudioManager.stop_music(0.0)


# ------------------------------------------------------------------- helpers
func _scene() -> Node:
	return tree.current_scene


## Waits (up to `timeout` seconds) for the current scene to come from `path`.
func _wait_for_scene(path: String, timeout: float = 3.0) -> bool:
	var t := 0.0
	while t < timeout:
		var s := tree.current_scene
		if s != null and s.scene_file_path == path and s.is_node_ready() and not SceneFader.is_busy():
			return true
		await wait_seconds(0.1)
		t += 0.1
	return false


func _tap_key(action: StringName) -> void:
	await tap(action)
	await wait_frames(2)


# --------------------------------------------------------------------- audio
func _test_every_sound_exists() -> void:
	# Every literal sound name used by the game's scripts must have a file.
	var names := {}
	var re := RegEx.new()
	re.compile("play_sfx(?:\\.bind)?\\(\"(\\w+)\"")
	var ternary := RegEx.new()
	ternary.compile("play_sfx\\(\"(\\w+)\" if .* else \"(\\w+)\"\\)")
	for path in _gd_files("res://Scripts"):
		var src := FileAccess.get_file_as_string(path)
		for m in re.search_all(src):
			names[m.get_string(1)] = path
		for m in ternary.search_all(src):
			names[m.get_string(2)] = path
	# Sounds picked at runtime (UI helper) are listed explicitly.
	for n in ["ui_move", "ui_select", "ui_back", "pause", "game_over", "door_unlock", "gate_open", "room_clear"]:
		names[n] = "explicit"
	check(names.size() >= 20, "found the game's sound names (%d)" % names.size())
	var missing := []
	for n in names:
		if not AudioManager.has_sfx(n):
			missing.append("%s (%s)" % [n, names[n]])
	check(missing.is_empty(), "every sound effect used in code has a WAV file %s" % str(missing))
	for track in ["title", "dungeon", "ending", "gameover"]:
		var s: AudioStreamWAV = load("res://Assets/Audio/Music/%s.wav" % track)
		check(s != null and s.loop_mode == AudioStreamWAV.LOOP_FORWARD, "music '%s' is imported as a forward loop" % track)
		check(s != null and s.get_length() > 10.0, "music '%s' is longer than 10 s" % track)


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_gd_files(dir.path_join(d)))
	return out


func _test_sfx_playback() -> void:
	AudioManager.stop_all_sfx()
	OS.delay_msec(40)
	var p: AudioStreamPlayer = AudioManager.play_sfx("key_appear")
	check(p != null and p.playing, "play_sfx starts a sound")
	check(p != null and p.bus == &"SFX", "sound effects play on the SFX bus")
	check(AudioManager.play_sfx("key_appear") == null, "the same sound is not restarted within a few ms (no stacking)")
	var p2: AudioStreamPlayer = AudioManager.play_sfx("chest_open", 0.2)
	check(p2 != null and p2 != p, "a different sound uses another pooled player")
	check(p2 != null and p2.pitch_scale >= 0.8 and p2.pitch_scale <= 1.2, "pitch variation stays in range")
	check(AudioManager.process_mode == Node.PROCESS_MODE_ALWAYS, "audio keeps running while the game is paused")
	AudioManager.stop_all_sfx()


func _test_music() -> void:
	AudioManager.play_music("title", 0.0)
	await wait_frames(2)
	check_eq(AudioManager.current_track, "title", "play_music sets the current track")
	var first: AudioStreamPlayer = AudioManager.get_music_player()
	check(first.playing and first.bus == &"Music", "music plays on the Music bus")
	AudioManager.play_music("title", 0.5)
	check(AudioManager.get_music_player() == first, "asking for the playing track again does not restart it")
	AudioManager.play_music("dungeon", 0.5)
	var second: AudioStreamPlayer = AudioManager.get_music_player()
	check(second != first and second.playing, "a new track starts on the other music player")
	await wait_seconds(0.8)
	check(not first.playing and second.playing, "cross-fade finishes: old track stopped, new one playing")
	check(second.volume_db > -1.0, "new track faded fully in")
	AudioManager.set_music_muffled(true)
	check(AudioManager.is_music_muffled(), "music can be muffled (low-pass) for the pause menu")
	AudioManager.set_music_muffled(false)
	check(not AudioManager.is_music_muffled(), "muffle switches off again")
	AudioManager.stop_music(0.3)
	await wait_seconds(0.5)
	check(not AudioManager.is_music_playing(), "stop_music fades the music out")


func _test_volume_settings() -> void:
	var music_bus := AudioServer.get_bus_index(&"Music")
	var sfx_bus := AudioServer.get_bus_index(&"SFX")
	check(music_bus > 0 and sfx_bus > 0, "Music and SFX buses exist")
	Settings.set_music_volume(0.5)
	check(is_equal_approx(AudioServer.get_bus_volume_db(music_bus), Settings.bus_db(&"Music", 0.5)), "music slider sets the Music bus level")
	check(AudioServer.get_bus_volume_db(music_bus) < Settings.bus_db(&"Music", 1.0), "half volume is quieter than full volume")
	Settings.set_sfx_volume(0.0)
	check(AudioServer.is_bus_mute(sfx_bus), "sound volume 0 mutes the SFX bus")
	Settings.set_sfx_volume(0.7)
	check(not AudioServer.is_bus_mute(sfx_bus), "raising the volume unmutes it")
	Settings.set_music_volume(_saved_music)
	Settings.set_sfx_volume(_saved_sfx)


# ----------------------------------------------------------------------- HUD
func _test_hud() -> void:
	var main: Node = await load_scene(MAIN)
	main.auto_advance = false
	var hud: HUD = main.hud
	var player: Player = main.player
	check(hud != null and hud.layer > 0, "HUD is a CanvasLayer above the world (not tinted by CanvasModulate)")
	check_eq(hud.hearts_box.get_child_count(), player.health.max_health, "one heart per hit point")
	check(AudioManager.current_track == "dungeon", "the dungeon theme plays in game")
	await wait_frames(2)
	check_eq(hud.banner_label.text, main.current_room.display_name, "room banner shows the starting room's name")
	# health
	player.health.take_damage(2)
	await wait_frames(2)
	check_eq(hud.health, 3, "HUD follows damage")
	check(hud._hearts[2].texture == HUD.HEART_FULL and hud._hearts[3].texture == HUD.HEART_EMPTY, "lost hearts turn empty")
	check(not hud.is_in_danger(), "no danger pulse above 1 HP")
	player.health.take_damage(2)
	await wait_frames(2)
	check(hud.is_in_danger(), "danger pulse on the last heart")
	player.heal(4)
	await wait_frames(2)
	check(hud.health == 5 and not hud.is_in_danger(), "healing refills the hearts and stops the pulse")
	# coins and keys
	GameState.add_coins(12)
	await wait_frames(1)
	check_eq(hud.coin_label.text, "12", "coin counter follows GameState")
	check(not hud.key_rows["iron"].visible, "no key icon without keys")
	GameState.add_key("iron")
	await wait_frames(1)
	check(hud.key_rows["iron"].visible and hud.key_rows["iron"].get_node("Count").text == "x1", "iron key icon appears with its count")
	check(hud.toast.visible and hud.toast_label.text == "Got the Iron Key!", "picking up a key is announced")
	GameState.use_key("iron")
	await wait_frames(1)
	check(not hud.key_rows["iron"].visible, "key icon disappears once the key is used")
	# notices fade out on their own
	Events.show_message("Test notice")
	await wait_frames(1)
	check(hud.toast.visible and hud.toast_label.text == "Test notice", "Events.show_message reaches the HUD")
	await wait_seconds(HUD.TOAST_HOLD + 0.6)
	check(not hud.toast.visible, "notice hides after a few seconds")
	# room banner on room change
	var cavern: Room = null
	for r in main.rooms:
		if r.room_id == "Room02_SlimeCavern":
			cavern = r
	main.room_entered.emit(cavern)
	await wait_frames(1)
	check_eq(hud.banner_label.text, "Flooded Cistern", "banner shows the new room's name")
	await unload_scene(main)


func _test_sign_dialog() -> void:
	var main: Node = await load_scene(MAIN)
	main.auto_advance = false
	var hud: HUD = main.hud
	var player: Player = main.player
	var sign: Node = main.dungeon.find_child("Sign_7_12", true, false)
	check(sign != null, "start room has a tutorial sign")
	if sign == null:
		await unload_scene(main)
		return
	check(not hud.is_dialog_open(), "no dialogue at the start")
	player.global_position = sign.global_position + Vector2(0, 14)
	await wait_physics(4)
	check(hud.is_dialog_open() and hud.dialog.visible, "standing next to a sign opens the dialogue box")
	check_eq(hud.dialog_label.text, sign.text, "dialogue box shows the sign's text")
	player.global_position = sign.global_position + Vector2(0, 90)
	await wait_physics(4)
	await wait_seconds(0.3)
	check(not hud.is_dialog_open() and not hud.dialog.visible, "walking away closes the dialogue box")
	await unload_scene(main)


# --------------------------------------------------------------------- pause
func _test_pause_menu() -> void:
	var main: Node = await load_scene(MAIN)
	main.auto_advance = false
	var menu: PauseMenu = main.pause_menu
	var player: Player = main.player
	check(menu.process_mode == Node.PROCESS_MODE_ALWAYS, "pause menu runs while paused")
	await _tap_key(&"pause")
	check(tree.paused and menu.is_open and menu.root.visible, "pause key opens the menu and pauses the game")
	check(AudioManager.is_music_muffled(), "music is muffled while paused")
	check(menu.resume_button.has_focus(), "Resume has keyboard focus")
	var pos := player.global_position
	press(&"move_right")
	await wait_seconds(0.3)
	release_all()
	check(player.global_position == pos, "the player cannot move while paused")
	# options sub-menu, then back with the pause key
	menu.options_button.pressed.emit()
	await wait_frames(2)
	check(menu.options.visible and not menu.panel.visible, "Options opens inside the pause menu")
	await _tap_key(&"pause")
	check(menu.is_open and not menu.options.visible and menu.panel.visible, "pause key backs out of Options first")
	menu.controls_button.pressed.emit()
	await wait_frames(2)
	check(menu.controls.visible, "Controls opens inside the pause menu")
	await _tap_key(&"ui_cancel")
	check(menu.is_open and not menu.controls.visible, "Esc closes Controls")
	await _tap_key(&"pause")
	check(not tree.paused and not menu.is_open, "pause key again resumes")
	check(not AudioManager.is_music_muffled(), "music is clear again")
	# resume button
	menu.open()
	menu.resume_button.pressed.emit()
	await wait_frames(2)
	check(not tree.paused and not menu.root.visible, "Resume closes the menu")
	# no pausing once the run is over
	main.finished = true
	await _tap_key(&"pause")
	check(not tree.paused and not menu.is_open, "cannot pause after the run ended")
	main.finished = false
	# Restart reloads the game
	menu.open()
	menu.restart_button.pressed.emit()
	check(await _wait_for_scene(MAIN), "Restart reloads the game")
	check(not tree.paused, "the reloaded game is not paused")
	check(_scene() != main, "Restart builds a fresh game scene")
	# Main Menu leaves the game
	_scene().pause_menu.open()
	_scene().pause_menu.menu_button.pressed.emit()
	check(await _wait_for_scene(MENU), "Main Menu returns to the title screen")
	await unload_scene(_scene())


# ----------------------------------------------------------------- main menu
func _test_main_menu() -> void:
	var menu: Node = await load_scene(MENU)
	await wait_frames(2)
	check_eq(AudioManager.current_track, "title", "title music on the main menu")
	check(not menu.continue_button.visible, "no Continue without a save")
	check(menu.start_button.has_focus(), "New Game has keyboard focus")
	var buttons: Array = menu.menu.get_children().filter(func(n: Node) -> bool: return n is Button and n.visible)
	check(buttons.size() == 4, "menu offers New Game / Options / Controls / Quit")
	check(menu.backdrop.get_alive_enemy_count() > 0 and not menu.backdrop.is_active, "backdrop room is shown but asleep")
	var cam_x: float = menu.camera.position.x
	await wait_seconds(1.0)
	check(menu.camera.position.x != cam_x, "background camera drifts")
	# keyboard navigation
	await _tap_key(&"ui_down")
	check(menu.options_button.has_focus(), "down arrow moves focus to Options")
	await _tap_key(&"ui_accept")
	check(menu.options.visible and not menu.menu.visible, "Enter opens Options")
	check(menu.options.music_slider.has_focus(), "music slider is focused in Options")
	var before: float = Settings.music_volume
	await _tap_key(&"ui_left")
	check(Settings.music_volume < before, "left arrow lowers the music volume")
	check_eq(menu.options.music_value.text, "%d%%" % roundi(Settings.music_volume * 100), "volume label follows the slider")
	await _tap_key(&"ui_cancel")
	check(not menu.options.visible and menu.menu.visible and menu.options_button.has_focus(), "Esc closes Options and returns focus")
	menu.controls_button.pressed.emit()
	await wait_frames(2)
	check(menu.controls.visible, "Controls panel opens")
	menu.controls.back_button.pressed.emit()
	await wait_frames(2)
	check(not menu.controls.visible and menu.menu.visible, "Back closes Controls")
	# start the game
	menu.start_button.pressed.emit()
	check(await _wait_for_scene(MAIN), "New Game loads the dungeon")
	check(GameState.run_active and GameState.coins == 0, "a fresh run starts")
	await unload_scene(_scene())


# --------------------------------------------------------------- end screens
func _test_end_screens() -> void:
	GameState.coins = 42
	GameState.enemies_defeated = 17
	GameState.run_time = 125.4
	var over: Node = await load_scene(GAME_OVER)
	await wait_frames(2)
	check(not over.victory, "Game Over screen")
	check_eq(over.coins_value.text, "42", "game over shows coins")
	check_eq(over.kills_value.text, "17", "game over shows monsters slain")
	check_eq(over.time_value.text, "2:05", "game over shows the run time")
	check_eq(AudioManager.current_track, "gameover", "game over music")
	check(over.retry_button.has_focus(), "Try Again has focus")
	over.retry_button.pressed.emit()
	check(await _wait_for_scene(MAIN), "Try Again starts a new run")
	await unload_scene(_scene())

	GameState.coins = 5
	var win: Node = await load_scene(VICTORY)
	await wait_frames(2)
	check(win.victory and win.title.text == "VICTORY", "Victory screen")
	check_eq(AudioManager.current_track, "ending", "ending music")
	check_eq(win.coins_value.text, "5", "victory shows coins")
	win.menu_button.pressed.emit()
	check(await _wait_for_scene(MENU), "Main Menu from the victory screen")
	await unload_scene(_scene())


func _test_run_end_flow() -> void:
	# Death -> Game Over screen, automatically.
	var main: Node = await load_scene(MAIN)
	main.player.health.take_damage(99)
	check(await _wait_for_scene(GAME_OVER, 4.0), "dying leads to the Game Over screen")
	await unload_scene(_scene())
	# Reaching the exit -> Victory screen.
	main = await load_scene(MAIN)
	GameState.trigger_victory()
	check(await _wait_for_scene(VICTORY, 4.0), "reaching the exit leads to the Victory screen")
	await unload_scene(_scene())
