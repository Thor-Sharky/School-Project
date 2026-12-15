extends RefCounted
## Screenshot setup for the value (grayscale) audit, see docs/VALUE_AUDIT.md.
## Teleports the knight like room_view.gd (ROOM, TX, TY, ACTIVE), hides the HUD,
## freezes the game and writes the on-screen pixel mask of every gameplay actor
## (knight, enemies, pickups, chests, doors, shrines, levers, exit) to
## tests/output/audit_<ROOM>.json. tools/value_audit.py measures the screenshot with it.

const KINDS := {
	"Player": "player", "Enemy": "enemy", "Pickup": "pickup", "Chest": "interactable",
	"Door": "interactable", "Shrine": "interactable", "Lever": "interactable",
	"ExitStairs": "interactable",
}


func run(tree: SceneTree, scene: Node) -> void:
	await tree.process_frame
	var id := OS.get_environment("ROOM")
	var tx := int(OS.get_environment("TX"))
	var ty := int(OS.get_environment("TY"))
	var room: Room = scene.current_room
	for r in scene.rooms:
		if r.room_id == id:
			scene.current_room.set_active(false)
			scene.current_room = r
			room = r
			scene.player.global_position = r.global_position + Vector2(tx * 16 + 8, ty * 16 + 12)
			scene.camera.bounds = r.get_world_rect()
			scene.camera.snap_to_target()
			r.set_active(OS.get_environment("ACTIVE") == "1")
	for i in 20:
		await tree.physics_frame
	scene.hud.visible = false
	tree.paused = true
	await tree.process_frame
	var actors: Array = [scene.player]
	for e in room.get_node("Entities").get_children():
		actors.append(e)
	var out := []
	var view := Rect2(Vector2.ZERO, Vector2(640, 360))
	for a in actors:
		var kind := _kind_of(a)
		if kind == "" or not a.visible:
			continue
		var spr := a.get_node_or_null("Sprite") as AnimatedSprite2D
		if spr == null or not spr.is_visible_in_tree():
			continue
		var pts := _mask(spr, view)
		if pts.size() < 12:
			continue
		out.append({"name": String(a.name), "kind": kind, "class": _class_of(a), "points": pts})
	var path := ProjectSettings.globalize_path("res://tests/output/audit_%s.json" % id)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"room": id, "actors": out}))
	f.close()
	print("audit actors: ", out.size())


func _kind_of(n: Node) -> String:
	for cls in KINDS:
		if _is(n, cls):
			if cls == "Enemy" and n.get("ai_state") == Enemy.AIState.DEAD:
				return ""
			return KINDS[cls]
	return ""


func _class_of(n: Node) -> String:
	var s: Script = n.get_script()
	while s != null:
		if s.get_global_name() != &"":
			return String(s.get_global_name())
		s = s.get_base_script()
	return n.get_class()


func _is(n: Node, cls: String) -> bool:
	var s: Script = n.get_script()
	while s != null:
		if String(s.get_global_name()) == cls:
			return true
		s = s.get_base_script()
	return false


## Viewport pixels covered by the sprite's current frame (alpha >= 0.5).
func _mask(spr: AnimatedSprite2D, view: Rect2) -> Array:
	var tex := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	if tex == null:
		return []
	var img := tex.get_image()
	if img == null:
		return []
	if img.is_compressed():
		img.decompress()
	var size := Vector2(img.get_width(), img.get_height())
	var origin := spr.offset - (size / 2.0 if spr.centered else Vector2.ZERO)
	var xf := spr.get_global_transform_with_canvas()
	var seen := {}
	var pts := []
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a < 0.5:
				continue
			var lx := (img.get_width() - 1 - x) if spr.flip_h else x
			var ly := (img.get_height() - 1 - y) if spr.flip_v else y
			var p := xf * (origin + Vector2(lx + 0.5, ly + 0.5))
			var q := Vector2i(floori(p.x), floori(p.y))
			if not view.has_point(Vector2(q)) or seen.has(q):
				continue
			seen[q] = true
			pts.append([q.x, q.y])
	return pts
