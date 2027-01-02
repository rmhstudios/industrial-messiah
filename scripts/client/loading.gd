class_name Loading
extends CanvasLayer
## Black, and one line of white. It comes into focus, stays while the world is made and goes when `done` is called.
const LINES := ["the garden was already finished.", "nothing here has a name yet. be careful what you call it.", "the serpent only asked a question.", "every colour you take leaves a grey place behind.", "we built a stair because we were tired of looking up.", "it was enough. that was the trouble with it.", "someone kept this gate. ask why they left.", "the first machine was a hand.", "four rivers, and not one of them was thirsty.", "they were waiting for you. they did not say what for."]
const STAY := 2.4; const IN := 0.5   ## seconds: it stays, and it has come up
static var now: Loading; static var line := -1
var q := Quote.new(); var bg := ColorRect.new(); var t := 0.0; var leaving := false
class Quote extends Control:
	var text := ""; var k := 0.0   ## 0 a blur, 1 sharp
	func _draw() -> void:
		var f := UI.font("body", 400, 1); var px := int(size.y * 0.026); var z := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px); var at := Vector2((size.x - z.x) * 0.5, size.y * 0.5 + px * 0.35); var r := (1.0 - k) * px * 0.55
		if r < 0.3: draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE); return
		for i in 24: draw_string(f, at + Vector2.from_angle(i * 2.4) * r * sqrt(i / 23.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, 0.09 * clampf(k * 2.5, 0.0, 1.0)))
static func open(tree: SceneTree) -> Loading:
	if is_instance_valid(now) and not now.leaving: return now
	now = Loading.new(); tree.root.add_child.call_deferred(now); return now
static func done() -> void: if is_instance_valid(now): now.leaving = true
func _ready() -> void:
	layer = 95; bg.color = Color.BLACK; for c: Control in [bg, q]: c.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(c)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP; q.mouse_filter = Control.MOUSE_FILTER_IGNORE; if line < 0: line = randi()
	line += 1; q.text = LINES[line % LINES.size()]
func _process(dt: float) -> void:
	t += minf(dt, 0.05); if leaving and t > STAY: bg.color.a = maxf(0.0, bg.color.a - dt * 1.6); q.modulate.a = maxf(0.0, bg.color.a * 2.0 - 1.0); if bg.color.a <= 0.0: queue_free(); return
	q.k = ease(clampf(t / 0.8, 0.0, 1.0), 0.35); q.queue_redraw()
