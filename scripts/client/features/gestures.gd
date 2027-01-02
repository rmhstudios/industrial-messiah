class_name Gestures extends Feature
## A sign to the others without a word: hold the key, point the mouse or the right stick at it, let go. No Part: it goes with the pose, see `PlayerTools.mime`, and
## the pilgrims who follow you copy it, see `Multitude.act_of`.

const G := Data.GESTURES
const WIDE := 150.0; const HOLE := 52.0; const OUT := 10.0   ## pixels: the rim of the wheel, the empty middle, how far the chosen one stands out
var open := false
var chosen := -1          ## which sector, -1: none yet
var ring := Control.new()

func _ready() -> void:
	if w.title: return
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; ring.visible = false; w.hud.anchor(ring, 0.5, 0.5, -Vector2.ONE * (WIDE + OUT), Vector2.ONE * (WIDE + OUT) * 2.0); ring.pivot_offset = Vector2.ONE * (WIDE + OUT); ring.draw.connect(_draw_ring)

func may() -> bool: var p := w.player; return p.control and w.hud.win == null and not w.title and not p.puppet and p.tools.may_stay() and p.grounded
func command(a: String) -> bool:
	if a != "gesture" or not may(): return false
	open = true; chosen = -1; w.player.tools.picking = true; w.player.tools.picked = Vector2.ZERO; var k := minf(1.0, w.hud.root.size.y / 560.0); ring.scale = Vector2(k, k); ring.visible = true; ring.queue_redraw(); return true
func released(_a: String) -> void:
	if open: take(chosen)
## A window, the controller gone: nothing is made.
func dropped(_a: String) -> void: _shut()
## The sector `i` it is, and the wheel is gone. Below nought: nothing.
func take(i: int) -> void:
	if not open: return
	var go := may(); _shut()
	if i >= 0 and go: w.player.tools.make_mime(Figures.WAVE + i)
func _shut() -> void: open = false; chosen = -1; ring.visible = false; w.player.tools.picking = false
## The mouse or the stick has the hands while it is open: nothing is struck, and the other button puts it away.
func busy() -> bool: return open
func press() -> bool: return open
func guard(down: bool) -> bool:
	if not open or not down: return false
	_shut(); return true

## Which of the six a way from the middle points at, the first one up, then round with the clock.
static func sector(v: Vector2) -> int: return posmod(roundi(atan2(v.x, -v.y) / (TAU / 6.0)), 6)
func step(_dt: float) -> void:
	if not open: return
	if not may(): _shut(); return
	var was := chosen; var stick := Pad.aim()
	if stick.length() > 0.5: chosen = sector(stick)   # a stick that springs back keeps what it pointed at
	elif not Pad.on: chosen = sector(w.player.tools.picked) if w.player.tools.picked.length() >= G.least else -1
	if chosen != was: ring.queue_redraw()

func _draw_ring() -> void:
	var mid := Vector2.ONE * (WIDE + OUT); var font := UI.font("body", 700); var size := UI.LEAD
	for i in 6:
		var a := -PI * 0.5 + i * TAU / 6.0; var lit := i == chosen; var off := Vector2.from_angle(a) * (OUT if lit else 0.0); var p := PackedVector2Array()
		var half := TAU / 12.0 - 0.025
		for k in 9: p.append(mid + off + Vector2.from_angle(a - half + k * half * 0.25) * WIDE)
		for k in 9: p.append(mid + off + Vector2.from_angle(a + half - k * half * 0.25) * HOLE)
		ring.draw_colored_polygon(p, Color(UI.WARM if lit else UI.IRON, 1.0 if lit else 0.9)); p.append(p[0]); ring.draw_polyline(p, UI.BONE if lit else Color(UI.BONE, 0.35), 3.0 if lit else 1.5, true)
		var t: String = G.names[i]; var wide := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		ring.draw_string(font, mid + off + Vector2.from_angle(a) * (WIDE + HOLE) * 0.5 + Vector2(-wide * 0.5, size * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UI.BONE)
