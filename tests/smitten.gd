extends SceneTree
## godot --headless --path . -s tests/smitten.gd   The jawbone in your hands and against you, and bells on somebody's back, by the real client. Its tests are in cockpit_test.gd. tests/run.sh runs it.
func _initialize() -> void:
	await process_frame; var t = load("res://tests/cockpit_test.gd").new(); root.add_child(t); await t.test_jawbone(); await t.test_smitten(); await t.test_bells_hands(); print("%d checks, %d failed" % [t.n, t.fails]); quit(1 if t.fails or t.n < 40 else 0)
