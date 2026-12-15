extends "res://tests/test_case.gd"
## Stage 1: every generated asset loads and SpriteFrames match the manifest.

const KNIGHT_ANIMS := {
	"idle": 4, "walk": 4, "attack1": 5, "attack2": 5, "roll": 5, "hurt": 2,
}


func run() -> void:
	_check_all_textures("res://Assets/Sprites")
	var frames: SpriteFrames = load("res://Resources/SpriteFrames/knight_frames.tres")
	if not check(frames != null, "knight SpriteFrames loads"):
		return
	for anim in KNIGHT_ANIMS:
		for dir in ["down", "up", "left", "right"]:
			var n: String = "%s_%s" % [anim, dir]
			if check(frames.has_animation(n), "knight has animation " + n):
				check_eq(frames.get_frame_count(n), KNIGHT_ANIMS[anim], "frame count of " + n)
				var tex: Texture2D = frames.get_frame_texture(n, 0)
				check(tex != null and tex.get_size() == Vector2(32, 32), "32x32 frame in " + n)
	check(frames.has_animation("death") and frames.get_frame_count("death") == 6, "knight death 6 frames")
	check(not frames.get_animation_loop("attack1_down"), "attack does not loop")
	check(not frames.get_animation_loop("roll_down"), "roll does not loop")
	check(frames.get_animation_loop("walk_down"), "walk loops")
	_check_frames("items_frames", {"coin": [6, 16, true], "heart": [4, 16, true],
			"key_iron": [4, 16, true], "key_gold": [4, 16, true]})
	_check_frames("chest_frames", {"wood_closed": [1, 16, false], "wood_open": [3, 16, false],
			"wood_opened": [1, 16, false], "ornate_closed": [1, 16, false],
			"ornate_open": [3, 16, false], "ornate_opened": [1, 16, false]})
	var doors := {"exit": [4, 32, true]}
	for kind in ["iron", "gold", "gate"]:
		doors[kind + "_closed"] = [1, 32, false]
		doors[kind + "_open"] = [3, 32, false]
		doors[kind + "_opened"] = [1, 32, false]
	_check_frames("door_frames", doors)


## spec: anim -> [frame count, square frame size, loops]
func _check_frames(res_name: String, spec: Dictionary) -> void:
	var frames: SpriteFrames = load("res://Resources/SpriteFrames/%s.tres" % res_name)
	if not check(frames != null, res_name + " loads"):
		return
	for anim in spec:
		var want: Array = spec[anim]
		if not check(frames.has_animation(anim), "%s has %s" % [res_name, anim]):
			continue
		check_eq(frames.get_frame_count(anim), want[0], "%s/%s frame count" % [res_name, anim])
		var tex := frames.get_frame_texture(anim, 0)
		check(tex != null and tex.get_size() == Vector2(want[1], want[1]),
				"%s/%s frames are %dx%d" % [res_name, anim, want[1], want[1]])
		check_eq(frames.get_animation_loop(anim), want[2], "%s/%s loop flag" % [res_name, anim])


func _check_all_textures(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if not check(dir != null, "can open " + dir_path):
		return
	for sub in dir.get_directories():
		_check_all_textures(dir_path.path_join(sub))
	for f in dir.get_files():
		if f.ends_with(".png"):
			var path := dir_path.path_join(f)
			var tex: Texture2D = load(path)
			if check(tex != null, "texture loads: " + path):
				check(tex.get_width() > 0 and tex.get_height() > 0, "texture has size: " + path)
