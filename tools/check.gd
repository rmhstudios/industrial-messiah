extends SceneTree
func _init() -> void: call_deferred("go")
func scan(d: String) -> Array:
	var r := []
	for f in DirAccess.get_files_at(d): if f.ends_with(".gd") or f.ends_with(".gdshader"): r.append(d + "/" + f)
	for q in DirAccess.get_directories_at(d): r += scan(d + "/" + q)
	return r
func go() -> void:
	var bad := 0
	for f in scan("res://scripts") + ["res://tests/client_bot.gd", "res://tests/pad_bot.gd", "res://tests/crew_bot.gd", "res://tests/crew_pair.gd", "res://tools/trailer/shots.gd"] + scan("res://tests/crew") + scan("res://shaders"): var x = load(f); if x == null or (x is GDScript and not x.can_instantiate()): bad += 1; print("BAD ", f)
	print("scripts ok" if bad == 0 else "%d scripts failed" % bad)
	if bad == 0: for m: String in load("res://tools/lint_saves.gd").run(): bad += 1; print("scripts and saves: ", m)   # check.sh shows lines that begin so, and what saves of the published version hold
	quit(1 if bad else 0)
