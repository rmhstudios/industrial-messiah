extends Feature
## The page of the stores window about everything that stands still: by cause, the worst first. Nothing is asked of the host for it: what machines lack
## is told all the time, see `World.stuck`, and harvesters are in view anyway.

enum { DANGER, POWER, LACK, FULL, REST }   ## how bad it is. DANGER: something is lost if nobody comes. FULL: there is plenty of it. REST: you wanted it so
const WIDE := Vector2(796, 440); const NAME := 300.0; const TALL := 32.0; const LEAD := 60.0; const NEAR := 10.0   ## "Show" leads to a harvester for so many seconds, or until you are so near
var causes := {}                   ## words -> {bad, good: what is lacking or "", kinds: {type -> [name, ids]}, n}
var follow := 0                    ## the harvester that "Show" leads to, or 0
var _order := []; var _left := 0.0; var _look := 0.0; var _was := false

func shown() -> bool: return w.hud != null and w.hud.win != null and w.hud.tab == "stores" and w.hud.pages.stores.tab == 3
func _process(dt: float) -> void:
	if follow: _left -= dt; var e: Dictionary = w.ents.view.get(follow, {}); if e.is_empty() or _left <= 0.0 or e.pos.distance_to(w.player.p2()) < NEAR: follow = 0
	var now := shown(); _look -= dt; if now and not _was: _look = 1.0
	_was = now; if not now or _look > 0.0 or not w.hud.nxt.is_empty() or w.hud.cur.get("slot") != "stores3": return
	_look = 1.0; if w.hud.cur.key != key(): w.hud.renew()
func goal() -> Array: return [w.ents.view[follow].pos, _called(w.ents.view[follow])] if follow and w.ents.view.has(follow) else []

# ---------------------------------------------------------------- what stands still
static func _called(e: Dictionary) -> String: return "Harvester" if e.sub == "" else String(e.sub).capitalize()
func _put(why: String, bad: int, type: String, name_: String, bid: int, good := "") -> void:
	why = why.left(1).to_upper() + why.substr(1); var c: Dictionary = causes.get_or_add(why, {bad = bad, good = good, kinds = {}, n = 0})
	c.bad = mini(c.bad, bad); c.n += 1; c.kinds.get_or_add(type, [name_, []])[1].append(bid)
func look() -> void:
	causes = {}; var law := w.feature("law"); var off := w.feature("switches")
	for b: Factory.B in w.fac.machines:
		var rest: String = off.rests(b); if rest == "" and law.on_: rest = law.rests(b)
		if rest: _put(rest, REST, b.type, b.def.name, b.id)
		elif w.stuck.has(b.id):
			var why: int = w.stuck[b.id]; var bad := FULL if why in [-1, -4] else LACK if why < 0 else DANGER if b.type == "worm_pen" else POWER if b.kind == "burner" else LACK
			_put(w.trouble(b), bad, b.type, b.def.name, b.id, Data.KEYS[why] if why > 0 else "")
	var chained: Dictionary = w.feature("wrath").chained
	for e: Dictionary in w.ents.view.values():
		if e.kind != "harvester" or e.sub in Data.LENT: continue
		var why: String = "Chained by raiders" if chained.has(e.id) else w.hud.halted(e)
		if why: _put(why, DANGER if chained.has(e.id) else LACK, "/" + e.sub, _called(e), e.id)
func _worse(a: String, b: String) -> bool:
	var p: Dictionary = causes[a]; var q: Dictionary = causes[b]; return p.bad < q.bad if p.bad != q.bad else p.n > q.n if p.n != q.n else a < b
## [[cause, its kinds of machines], ...]. While the page is open it stays in its order as long as the same things are on it: rows do not move away
## under your hand because a number changed.
func order() -> Array:
	look(); var l := causes.keys(); l.sort_custom(_worse)
	var now := l.map(func(k: String): var m: Dictionary = causes[k].kinds; var t := m.keys(); t.sort_custom(func(a, b): return m[a][1].size() > m[b][1].size() if m[a][1].size() != m[b][1].size() else a < b); return [k, t])
	if not shown() or not _was or _same(now) != _same(_order): _order = now
	return _order
static func _same(l: Array) -> Array: var r := l.map(func(q): var t: Array = q[1].duplicate(); t.sort(); return [q[0], t]); r.sort(); return r
## Changes when the window has to be made anew.
func key() -> String: return str(order())
func lead(why: String, type: String) -> void:
	look(); var ids: Array = causes[why].kinds[type][1] if causes.has(why) and causes[why].kinds.has(type) else []; if ids.is_empty(): return
	follow = 0; w.feature("ledger").mark = 0
	if not type.begins_with("/"): w.feature("ledger").lead(ids); return
	var p := w.player.p2(); ids.sort_custom(func(a, b): return w.ents.view[a].pos.distance_to(p) < w.ents.view[b].pos.distance_to(p)); follow = ids[0]; _left = LEAD; w.hud.close()

# ---------------------------------------------------------------- the page
## Fills the window under its title, see windows/stores.gd.
func sheet(c: Control) -> void:
	var list := UI.v(8); w.hud.add_scroll(c, list, WIDE); var l := _order
	if l.is_empty(): list.add_child(UI.label("Everything is at work.", UI.NOTE, UI.DIM))
	w.hud.fill_rows(l, func(q: Array): list.add_child(_card(q[0], q[1])))
func _card(why: String, types: Array) -> PanelContainer:
	@warning_ignore("incompatible_ternary")
	var d: Dictionary = causes[why]; var p := UI.card(9); var h := UI.h(12); p.add_child(h); var badge: Control = UI.Chip.make(d.good, 24) if d.good else UI.mark("warn", 24.0, UI.BAD if d.bad == DANGER else UI.DIM if d.bad >= FULL else UI.AMBER)
	var name_ := UI.label(why, UI.NOTE, UI.BONE, "body", 600); name_.custom_minimum_size.x = NAME; name_.clip_text = true; name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for q in [badge, name_]: q.custom_minimum_size.y = TALL; q.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; h.add_child(q)
	name_.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; var v := UI.v(4); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(v)
	for t: String in types:
		var r := UI.h(12); r.custom_minimum_size.y = TALL; var n := UI.label("", UI.NOTE); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(n); r.add_child(UI.gap()); v.add_child(r)
		var b := UI.button("Show", lead.bind(why, t), false, UI.NOTE); b.set_meta("what", "idle%s%s" % [why, t]); r.add_child(b)
		var f := func() -> void: if causes.has(why) and causes[why].kinds.has(t): n.text = "%d × %s" % [causes[why].kinds[t][1].size(), causes[why].kinds[t][0]]
		f.call(); w.hud.live.append(f)
	return p
