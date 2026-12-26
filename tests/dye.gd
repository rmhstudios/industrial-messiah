extends SceneTree
## tests/dye.sh   What the eye of the dye reads from a real window. Needs a screen, software Vulkan will do.
func _initialize() -> void:
	await process_frame; var t = load("res://tests/dye_test.gd").new(); root.add_child(t); await t.test_eye(); print("%d checks, %d failed" % [t.n, t.fails]); quit(1 if t.fails or t.n < 13 else 0)
