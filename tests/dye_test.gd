extends Node
## A window that is grey in the nine by nine pixels of its middle and red everywhere else, with the ring and the drop of the HUD over it.
const GREY := Color("808080"); const SIZES := [Vector2i(640, 360), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1280, 800)]
var fails := 0; var n := 0; var _px := PackedByteArray()
func ok(c: bool, what: String) -> void:
	n += 1; print("  %s %s" % ["ok  " if c else "FAIL", what]); if not c: fails += 1
func _got(px: PackedByteArray) -> void: _px = px
func test_eye() -> void:
	var win := get_tree().root; ok(DyeEye.sees(), "there is a screen"); if not DyeEye.sees(): return
	var hud: CanvasLayer = load("res://scripts/client/hud.gd").new(); var dye: Feature = load("res://scripts/client/features/dye.gd").new(); dye.known = true; dye.colour = Color("7bc598"); var plate := Control.new(); plate.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(plate); add_child(dye.eye if dye.eye.get_parent() == null else dye); hud.overlay = plate
	@warning_ignore("integer_division")
	plate.draw.connect(func():
		var px := win.get_final_transform().affine_inverse(); plate.draw_rect(Rect2(Vector2.ZERO, plate.size), Color.RED); plate.draw_rect(px * Rect2((win.size - Vector2i(9, 9)) / 2, Vector2(9, 9)), GREY); hud._draw_dye(plate.size * 0.5, dye))
	for size: Vector2i in SIZES:
		for ui: float in [0.7, 1.0, 1.6]:
			win.size = size; win.content_scale_factor = ui; plate.queue_redraw(); for i in 5: await get_tree().process_frame
			_px = PackedByteArray(); dye.eye.open(); for i in 2: await get_tree().process_frame   # as in the game: opened after the window has changed, and the first answer counts
			dye.eye.ask(_got); for i in 12: if _px.is_empty(): await get_tree().process_frame
			dye.eye.shut(); var bad := 0; for i in range(0, _px.size(), 4): if absi(_px[i] - 128) + absi(_px[i + 1] - 128) + absi(_px[i + 2] - 128) > 6: bad += 1
			@warning_ignore("integer_division")
			ok(win.size == size and _px.size() == 324 and bad == 0, "%s, interface %.1f: %d of %d pixels are not the plate" % [win.size, ui, bad, _px.size() / 4])
	win.content_scale_factor = 1.0; plate.free(); hud.free(); dye.free()
