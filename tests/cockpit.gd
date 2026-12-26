extends SceneTree
## godot --headless --path . -s tests/cockpit.gd   The view from the seat, and being held or seated. Not in unit.gd: they need the settings, which come up only after that has run.
func _initialize() -> void:
	await process_frame; var t = load("res://tests/cockpit_test.gd").new(); root.add_child(t); t.test_cockpit(); t.test_held(); t.test_seats(); t.test_again(); await t.test_carry(); await t.test_streams(); await t.test_hello(); await t.test_gone(); await t.test_full(); await t.test_word(); print("%d checks, %d failed" % [t.n, t.fails]); quit(1 if t.fails or t.n < 334 else 0)
