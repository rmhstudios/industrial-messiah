class_name Crossing
extends CanvasLayer
## The light between two gardens. It holds the last picture of the old one, lies over everything while the next is made, and fades once that is
## warm. On the root, because it outlives both. See `_cross` in main.gd.

const FADE := 2.0   ## seconds
static var now: Crossing
var fade := FADE; var line: Label   ## line: what is going on, where that is not plain to see. Another machine takes over the garden, see Online
var leaving := false; var all := Control.new()

static func lies() -> bool: return is_instance_valid(now) and not now.leaving
static func open(tree: SceneTree) -> Crossing:
	if lies(): return now
	now = Crossing.new(); now._hold(tree.root); tree.root.add_child(now); return now
static func say(t: String) -> void:
	if not lies(): return
	if now.line == null: now.line = UI.label("", UI.TITLE, UI.BONE, "slant", 500); now.line.add_theme_color_override("font_outline_color", UI.INK); now.line.add_theme_constant_override("outline_size", 10); now.line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; now.line.anchor_right = 1.0; now.line.anchor_top = 0.86; now.line.anchor_bottom = 0.86; now.all.add_child(now.line)
	now.line.text = t
static func done() -> void: if is_instance_valid(now): now.leaving = true; now.all.mouse_filter = Control.MOUSE_FILTER_IGNORE
func _hold(from: Viewport) -> void:
	layer = 96; process_mode = Node.PROCESS_MODE_ALWAYS; var light := ColorRect.new(); light.color = UI.BONE; var pic := TextureRect.new(); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var i := from.get_texture().get_image() if DisplayServer.get_name() != "headless" else null; if i and not i.is_empty(): pic.texture = ImageTexture.create_from_image(i)
	add_child(all); all.set_anchors_preset(Control.PRESET_FULL_RECT)
	for c: Control in [light, pic]: c.mouse_filter = Control.MOUSE_FILTER_IGNORE; all.add_child(c); c.set_anchors_preset(Control.PRESET_FULL_RECT)
func _process(dt: float) -> void:
	if leaving: all.modulate.a -= minf(dt, 0.05) / fade; if all.modulate.a <= 0.0: queue_free()
