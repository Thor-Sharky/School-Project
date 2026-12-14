extends SceneTree
## Renders the whole dungeon (Scenes/Rooms/Dungeon.tscn) to one PNG, fully lit,
## for reviewing the architecture as a whole.
## Usage (needs a display): xvfb-run godot --path . --rendering-driver opengl3 \
##        -s res://tools/render_map.gd -- out=docs/map.png [scale=1] [lights=0] [labels=1]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var dungeon: Node2D = load("res://Scenes/Rooms/Dungeon.tscn").instantiate()
	var rect := Rect2()
	for room in dungeon.get_children():
		var r := Rect2(room.position, Vector2(room.get("size_in_tiles")) * 16.0)
		rect = r if rect.size == Vector2.ZERO else rect.merge(r)
	var vp := SubViewport.new()
	vp.size = Vector2i(rect.size)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(vp)
	var holder := Node2D.new()
	holder.position = -rect.position
	vp.add_child(holder)
	holder.add_child(dungeon)
	if args.get("lights", "0") == "1":
		var cm := CanvasModulate.new()
		cm.color = Color(0.36, 0.32, 0.47)
		holder.add_child(cm)
	else:
		for l in dungeon.find_children("*", "PointLight2D", true, false):
			l.visible = false
	# Freeze AI: nothing should move while we render.
	for e in get_nodes_in_group("enemies"):
		e.set("active", false)
	if args.get("labels", "1") == "1":
		for room in dungeon.get_children():
			var lab := Label.new()
			lab.text = "%s  (%s)" % [room.get("display_name"), room.name]
			lab.position = room.position + Vector2(20, 4)
			lab.z_index = 50
			lab.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
			holder.add_child(lab)
			var box := ReferenceRect.new()
			box.position = room.position
			box.size = Vector2(room.get("size_in_tiles")) * 16.0
			box.border_color = Color(1, 0.85, 0.3, 0.8)
			box.border_width = 2
			box.editor_only = false
			box.z_index = 50
			holder.add_child(box)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var s := float(args.get("scale", "1"))
	if s != 1.0:
		img.resize(int(img.get_width() * s), int(img.get_height() * s), Image.INTERPOLATE_NEAREST)
	var out: String = args.get("out", "tests/output/map.png")
	img.save_png(ProjectSettings.globalize_path("res://").path_join(out))
	print("saved ", out, " ", img.get_size())
	var audio := root.get_node_or_null("AudioManager")
	if audio:
		audio.release_all()
	for i in 3:
		OS.delay_msec(30)
		await process_frame
	quit()
