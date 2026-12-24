extends SceneTree
## Judges pictures of traced light. One picture, taken with --set-rt 8: it has to be green, where a ray met what the screen shows.
## Two pictures, with rays and without: they have to be alike but not the same, and not dark. usage: godot --headless -s tools/ci/rays.gd -- PICTURE [PLAIN]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var p := Image.load_from_file(a[0]); var o := Image.load_from_file(a[1]) if a.size() > 1 else null
	if p == null or a.size() > 1 and o == null: print("RAYS no picture"); quit(1); return
	var good := 0; var off := 0.0; var light := 0.0; var n := 0
	for y in range(p.get_height() / 3, p.get_height(), 2):
		for x in range(0, p.get_width(), 2):
			var c := p.get_pixel(x, y); n += 1
			if o: var d := c - o.get_pixel(x, y); light += minf(c.get_luminance(), o.get_pixel(x, y).get_luminance()); off += (absf(d.r) + absf(d.g) + absf(d.b)) / 3.0
			elif c.g > c.r * 1.5 and c.g > 0.1: good += 1
	if o: print("RAYS %s differs by %.2f %%, light %.2f" % [a[0], 100.0 * off / n, light / n]); quit(0 if off > n * 0.003 and off < n * 0.05 and light > n * 0.15 else 1)
	else: print("RAYS right %.1f %%" % (100.0 * good / n)); quit(0 if good > n * 0.9 else 1)
