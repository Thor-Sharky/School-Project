extends "res://tests/test_case.gd"
## Stage 1: every generated asset loads and SpriteFrames match the manifest.

const KNIGHT_ANIMS := {
	"idle": 4, "walk": 4, "attack": 4, "hurt": 2,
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
	check(not frames.get_animation_loop("attack_down"), "attack does not loop")
	check(frames.get_animation_loop("walk_down"), "walk loops")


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
