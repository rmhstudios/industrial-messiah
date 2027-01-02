extends Feature
## Your own line to the host, in the corner under the compass, only while it is bad. That it is silent altogether is said by `HUD.silent`. No rules: what it
## shows is measured by `Net.ping`. The numbers of the others stand on the Crew page.

const BAD := 400.0    ## ms there and back that are felt whatever the line can do at its best
const SHOWN := 3.0    ## seconds it stays at least, so that it does not flicker
var tag: UI.Plate; var _text: Label; var _feel := Narrow.new(); var _t := 0.0; var _left := 0.0
func _ready() -> void:
	tag = UI.tag(Vector4(12, 7, 14, 8), UI.BAD); tag.size_flags_horizontal = Control.SIZE_SHRINK_END; tag.mouse_filter = Control.MOUSE_FILTER_IGNORE; tag.visible = false
	_text = UI.label("", UI.NOTE, UI.BONE, "body", 600); tag.add_child(_text); w.hud.right.add_child(tag)
func step(dt: float) -> void:
	_left -= dt; _t += dt; if _t < 0.5: return
	_t = 0.0; feel(Net.ping(), Time.get_ticks_msec() * 0.001)
## ms: -1 for whoever has no line, the host and someone alone.
func feel(ms: int, now: float) -> void:
	var bad := ms >= 0 and (_feel.feel(ms, now) or ms > BAD)
	if bad: _left = SHOWN; _text.text = "Slow connection, %d ms" % ms
	tag.visible = _left > 0.0 and ms >= 0 and not Net.unanswered()
