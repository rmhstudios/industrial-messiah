extends Feature
## The wiki in a window, see WikiView, and its key: it opens the page on what you look at, hold, drive or have a window of. It is only a window: no Part.

const KIND := preload("res://scripts/sim/parts/beckon.gd")
const TABS := {market = ["prices", "buying", "contracts", "", "buying"], stores = ["stores", "the-ledger", "marks", "what-stands-still"]}   ## headings for the pages of a window
var view: WikiView

func page() -> Array: return [id, "Wiki"]
func page_size() -> Vector2: return Vector2(1156, 704)
func draw_page(c: Control) -> void: w.hud.header(c, "Wiki"); view = WikiView.new(576.0, maxf(0.0, 1190.0 - w.hud.root.size.x)); c.add_child(view)
func rehearse(start: bool) -> void: if start: Wiki.ready_()
func command(a: String) -> bool:
	if a != "wiki": return false
	var to := subject(); var open_: bool = w.hud.win != null and w.hud.tab == id
	if open_ and to.is_empty(): w.hud.close(); return true
	if open_: view.go(to[0], to[1], to[2]); return true
	if to: if to != WikiView.here: WikiView.past.append([WikiView.here[0], 0.0])
	if to: WikiView.here = to
	w.hud.open(id); return true
## [page, heading, row] on what is before you, or [] when there is nothing to tell of it. Then the wiki opens where you left it.
func subject() -> Array:
	var h = w.hud; var good := UI.Chip.under(get_viewport()); if good: return Wiki.about("item", good)
	if h.win: return _of_window(h)
	var p := w.player; if p.builder.build != "": return Wiki.about("building", p.builder.build)
	if w.feature("trowel").out: return ["tiers", "the-trowel", ""]
	if p.vehicle or p.worm: return _thing(p.vehicle if p.vehicle else p.worm)
	var t: Dictionary = p.target; if t.get("b") is Factory.B: return Wiki.about("building", t.b.type)
	var q: Dictionary = w.feature("beckon").pick()
	match q.get("what", -1):
		KIND.BUILDING: if w.fac.all.has(q.id): return Wiki.about("building", w.fac.all[q.id].type)
		KIND.THING: return _thing(q.id)
		KIND.BEAST: return Wiki.about("beast", Beasts.KINDS[q.id])
	return Wiki.about("feature", t.get("by", ""))
func _of_window(h) -> Array:
	if h.tab == id: return []
	if h.tab == "machine" and h.machine: return Wiki.about("building", h.machine.type)
	if h.tab == "build" and h.open_shelf() and h.open_shelf().pointed(): return Wiki.about("building", h.open_shelf().pointed())
	var to := Wiki.about("window", h.tab); var parts: Array = TABS.get(h.tab, []); var i: int = h.pages.market.tab if h.tab == "market" else h.pages.stores.tab; var part: String = parts[i] if i < parts.size() else ""
	if h.tab == "market" and h.pages.market.tab == 3: return ["manna-and-ranks", "fields", ""]
	if part: to[1] = part
	return to
func _thing(i: int) -> Array:
	var e: Dictionary = w.ents.view.get(i, {}); if e.is_empty(): return []
	var r := Wiki.about("thing", String(e.get("sub", ""))); return r if r else Wiki.about("thing", String(e.kind))
