extends SceneTree
## Renders a scene and saves a screenshot (needs a display; use xvfb-run).
## Usage: godot --path . -s res://tests/screenshot.gd -- scene=res://X.tscn out=tests/output/x.png \
##        [frames=60] [hold=move_right,attack] [hold_frames=20] [setup=res://tests/shots/foo.gd]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("SaveGame").path = "user://screenshot_savegame.json"
	var settings := root.get_node("Settings")
	settings.path = "user://screenshot_settings.cfg"
	settings.reset_to_defaults()
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var scene: PackedScene = load(args.get("scene", "res://Main.tscn"))
	var inst := scene.instantiate()
	root.add_child(inst)
	current_scene = inst
	if args.has("setup"):
		var setup = load(args["setup"]).new()
		await setup.run(self, inst)
	var holds: PackedStringArray = args.get("hold", "").split(",", false)
	for h in holds:
		Input.action_press(h)
	for i in int(args.get("hold_frames", "0")):
		await process_frame
	for h in holds:
		Input.action_release(h)
	for i in int(args.get("frames", "30")):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var out: String = args.get("out", "tests/output/shot.png")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://").path_join(out.get_base_dir()))
	img.save_png(ProjectSettings.globalize_path("res://").path_join(out))
	print("saved ", out, " ", img.get_size())
	var audio := root.get_node_or_null("AudioManager")
	if audio:
		audio.release_all()
	for i in 3:
		OS.delay_msec(30)
		await process_frame
	quit()
