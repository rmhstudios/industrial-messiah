extends SceneTree
## godot --headless --path . -s tests/cockpit.gd   The view from the seat. Not in unit.gd: it needs the settings, which come up only after that has run.
func _initialize() -> void:
	await process_frame; var t = load("res://tests/cockpit_test.gd").new(); root.add_child(t); t.test_cockpit(); print("%d checks, %d failed" % [t.n, t.fails]); quit(1 if t.fails or t.n < 40 else 0)
