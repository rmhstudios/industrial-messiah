class_name Tidings extends Feature
## All that was said since the game was started, news and chat, to be read again. What happened somewhere can be shown: the guide's mark leads there.

const MOST := 300; const NEAR := 10.0      ## lines that are kept, metres at which you are there
const PAGES := ["All", "News", "Dangers", "Chat"]; const LONG := 36   ## letters that fit beside the mark
static var lines: Array[Dictionary] = []   ## {text, kind, at, t, n}, newest last. at: where, or INF. t: ms, n: how often in a row
static var _of := 0                        ## whose garden the places in it belong to
var _to := []; var _page := 0              ## [place, a word]: where the mark leads

func _ready() -> void:
	if w.title: return
	if _of == w.terrain.seed: return
	if not w.over: lines.clear()
	for l in lines: l.at = Vector2.INF   # told in the garden before this one
	_of = w.terrain.seed
## kind: as for `HUD.toast`, and "rank" and "deed".
func put(text: String, kind: String, at := Vector2.INF) -> void:
	if kind != "chat": var head := text.get_slice(":", 0); if head.length() > 3 and head == head.to_upper(): text = head[0] + head.substr(1).to_lower() + text.substr(head.length())   # what stands large in the picture needs no capitals here
	var last: Dictionary = lines[-1] if lines else {}
	if last and last.text == text and last.kind == kind and kind != "chat": last.n += 1; last.t = Time.get_ticks_msec(); last.at = at
	else: lines.append({text = text, kind = kind, at = at, t = Time.get_ticks_msec(), n = 1}); if lines.size() > MOST: lines.pop_front()
	if w.hud.tab == id and w.hud.win: w.hud._rebuild.call_deferred()
static func page_of(l: Dictionary) -> int: return 3 if l.kind == "chat" else 2 if l.kind in ["worm", "raid"] or l.kind == "bad" and l.at != Vector2.INF else 1
@warning_ignore("integer_division")
static func since(ms: int) -> String: var m := ms / 60000; return "now" if m < 1 else "%d min" % m if m < 60 else "%d h %02d" % [m / 60, m % 60]

var _pin := 0   ## the pin that was followed then. Whoever follows another one now wants to go there
func lead(at: Vector2, word_: String) -> void: _to = [at, word_]; _pin = w.feature("pins").follow
func _show(l: Dictionary) -> void:
	if _to and _to[0] == l.at: _to = []; w.hud._rebuild(); return
	var say: String = l.text.get_slice(".", 0).get_slice(":", 0); lead(l.at, say if say.length() <= LONG else "It was here"); w.hud.close()
func goal() -> Array:
	var f: int = w.feature("pins").follow; if f != _pin: _pin = f; if f: _to = []
	return _to
func step(_dt: float) -> void: if _to and w.player.p2().distance_to(_to[0]) < NEAR: _to = []

func command(a: String) -> bool:
	if a != id: return false
	w.hud.toggle(id); return true
func page() -> Array: return [id, "News"]
func page_size() -> Vector2: return Vector2(820, 640)
func pick(i: int) -> void: _page = i; w.hud._rebuild()
func draw_page(c: Control) -> void:
	w.hud._head(c, "News", UI.tabs(PAGES, _page, pick, 13, true)); var some := lines.filter(func(l): return _page == 0 or page_of(l) == _page); some.reverse()
	if some.is_empty(): c.add_child(UI.label("Nothing yet", 15, UI.DIM)); return
	var v := UI.v(6); w.hud._scroll(c, v, Vector2(760, 500)); w.hud._rows(some, func(l): v.add_child(_line(l)))
func _line(l: Dictionary) -> Control:
	var r := UI.h(14); r.custom_minimum_size.y = 32; var t := UI.label(since(Time.get_ticks_msec() - int(l.t)), 14, UI.DIM); t.custom_minimum_size.x = 64; r.add_child(t)
	var tone: Color = {good = UI.GOOD, bad = UI.BAD, worm = UI.AMBER, raid = UI.BAD, faith = UI.EYES, rank = UI.AMBER, deed = UI.AMBER}.get(l.kind, UI.BONE)
	var s := UI.wrap(UI.label(l.text + ("   ×%d" % l.n if l.n > 1 else ""), 15, UI.BONE.lerp(tone, 0.45), "body", 500), 540); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(s)
	var feature_id: String = l.get("page", ""); if feature_id != "" and w.feature(feature_id).page(): var go := UI.button("Show", w.hud.open.bind(feature_id), false, 13); go.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(go)
	if l.at != Vector2.INF: var b := UI.button("Stop" if _to and _to[0] == l.at else "Show", _show.bind(l), false, 13); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b)
	return r
var _kept: Array[Dictionary] = []
func rehearse(start: bool) -> void:
	if start: _kept = lines; lines = []; put("A serpent", "worm", Vector2.ONE); put("Peace", "good")
	else: lines = _kept
