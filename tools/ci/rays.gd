extends SceneTree
## Judges a picture taken with --set-rt 8: green where a ray met what the screen shows. usage: godot --headless -s tools/ci/rays.gd -- PICTURE
func _init() -> void:
	var p := Image.load_from_file(OS.get_cmdline_user_args()[0]); if p == null: print("RAYS no picture"); quit(1); return
	var green := 0; var red := 0; var n := 0
	for y in range(p.get_height() * 2 / 3, p.get_height(), 2):
		for x in range(0, p.get_width(), 2):
			var c := p.get_pixel(x, y); n += 1
			if c.g > c.r * 1.5 and c.g > 0.1: green += 1
			elif c.r > c.g * 1.5: red += 1
	print("RAYS right %.1f %% missed %.1f %%" % [100.0 * green / n, 100.0 * red / n]); quit(0 if green > n * 0.9 else 1)
