extends SceneTree
## Headless test runner.
## Usage: godot --headless --path . --fixed-fps 60 -s res://tests/test_runner.gd [-- suite_name ...]
## Runs every res://tests/suites/test_*.gd (or only the named suites) and exits
## with code 0 when all checks pass, 1 otherwise.

const SUITE_DIR := "res://tests/suites"


func _initialize() -> void:
	_run_all.call_deferred()


func _run_all() -> void:
	# Never touch the player's real save file.
	var save_game := root.get_node("SaveGame")
	save_game.path = "user://test_savegame.json"
	# ...nor their settings and key bindings.
	var settings := root.get_node("Settings")
	settings.path = "user://test_settings.cfg"
	var wanted := OS.get_cmdline_user_args()
	var files: Array[String] = []
	for f in DirAccess.get_files_at(SUITE_DIR):
		if f.begins_with("test_") and f.ends_with(".gd"):
			var suite := f.get_basename()
			if wanted.is_empty() or suite in wanted:
				files.append(f)
	files.sort()
	var total_checks := 0
	var total_fail := 0
	for f in files:
		var script: GDScript = load(SUITE_DIR.path_join(f))
		if script == null or not script.can_instantiate():
			# A parse error must fail the run, not hang it.
			print("[ERROR] could not load suite ", f)
			total_fail += 1
			continue
		save_game.erase()
		save_game.pending = {}
		settings.reset_to_defaults()
		DirAccess.remove_absolute(settings.path)
		var suite = script.new()
		suite.tree = self
		suite.suite_name = f.get_basename()
		print("=== ", suite.suite_name, " ===")
		await suite.run()
		total_checks += suite.checks
		total_fail += suite.failures.size()
		for msg in suite.failures:
			print("  FAIL: ", msg)
		print("  %d checks, %d failures" % [suite.checks, suite.failures.size()])
		for a in ["move_up", "move_down", "move_left", "move_right", "attack", "interact", "pause", "map"]:
			Input.action_release(a)
		paused = false
		Engine.time_scale = 1.0
	save_game.erase()
	settings.reset_to_defaults()
	DirAccess.remove_absolute(settings.path)
	print("TOTAL: %d checks, %d failures" % [total_checks, total_fail])
	# Let the audio server free sounds that are still playing before exiting.
	var audio := root.get_node_or_null("AudioManager")
	if audio:
		audio.release_all()
	for i in 3:
		OS.delay_msec(30)
		await process_frame
	quit(0 if total_fail == 0 else 1)
