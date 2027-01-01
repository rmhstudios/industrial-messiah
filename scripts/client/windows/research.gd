extends Page
## Research, the psalms, and on top of both the goals of the crew.

func key() -> String:
	var s := w.st; var t: int = s.techs.size()
	return "%d,%d%s%s%s" % [t, s.level, hud.pick(), s.psalms, w.mod("research") * w.gift("learn")]
func keeps() -> bool: return true

func _fill_tech(holder: Control, b: Button, it: Dictionary, co: float) -> void:
	if not hud._changed(holder, it.keys().map(func(i): return w.have(i) >= it[i]) + [w.st.credits >= co]): return
	for z in holder.get_children(): z.queue_free()
	holder.add_child(UI.cost(it, w.stock(), co, w.st.credits)); b.disabled = w.cant_afford(it) != "" or w.st.credits < co
func draw(c: Control) -> void:
	var hr := UI.h(16); hr.add_child(hud._place("study")); hr.add_child(Hud._count("%d of %d known" % [Data.TECHS.keys().filter(w.st.techs.has).size(), Data.TECHS.size()])); hud._head(c, "Research", hr); var se := hud._search(c, true); var v := UI.v(20); hud._scroll(c, v, Vector2(976, 470)); se.scroll = hud.scroller; v.add_child(se.none); se.group(v, null, false)
	var goals := _aims(v); se.group(goals); w.feature("offering").card(v, hud); w.feature("writings").card(v, hud, se); _psalms(v, se); hud.live.append(se.sift)
	hud._rows(range(1, Data.PROPHECIES.size()), func(lv):
		var g := UI.grid(3, 12); var n := 0
		for k in Data.TECHS:
			var d: Dictionary = Data.TECHS[k]; if d.level != lv: continue
			n += 1; var done: bool = w.st.techs.has(k); var open_: bool = w.st.level >= lv; var p := UI.card(12, k == hud.pick()); p.custom_minimum_size = Vector2(310, 112); p.modulate.a = 1.0 if open_ else 0.5
			var q := UI.v(5); p.add_child(q); var h := UI.h(); q.add_child(h); h.add_child(UI.label(d.name, 15, UI.GOOD if done else UI.BONE, "body", 600)); var pp: UI.Pips = w.feature("trowel").fleet_pips(k); if pp: h.add_child(pp)
			h.add_child(UI.gap()); if done: h.add_child(UI.label("Known", 13, UI.GOOD))
			if d.desc != "": q.add_child(UI.wrap(UI.label(d.desc, 13, UI.DIM), 276))
			q.add_child(UI.gap())
			if not done:
				var it := w.tech_items(k); var co := w.learn_cost(k); var row := UI.h(8); q.add_child(row); var holder := UI.h(0); row.add_child(holder); row.add_child(UI.gap()); var b := UI.button("Learn", _learn.bind(k, it, co), true, 13); if open_: row.add_child(b)
				for f in [_fill_tech.bind(holder, b, it, co), _learner.bind(b, it, co, k)]: f.call(); hud.live.append(f)
			Search.mark(p, [d.name, d.desc] + _teaches(k), _payable.bind(lv, k, w.tech_items(k), w.learn_cost(k)) if not done else Callable()); g.add_child(p)
		if n == 0: return
		var hd := UI.h(12); hd.add_child(UI.caps(Data.PROPHECIES[lv].title, 15, UI.AMBER if w.st.level >= lv else UI.DIM)); if w.st.level < lv:
			var asks := w.offer(lv); hd.add_child(UI.label(("opens at %s manna" if asks.is_empty() else "opens at %s manna and an offering of") % Data.fmt(ceilf(Data.PROPHECIES[lv].pct * w.st.reserve)), 14, UI.DIM))
			if asks: hd.add_child(UI.cost(asks, asks))
		v.add_child(hd); v.add_child(g); se.group(g, hd); se.sift())
## What learning a thing gives the crew, by name: machines, pieces and vehicles.
func _teaches(tech: String) -> Array:
	var l := Data.BUILDINGS.values().filter(func(d): return d.get("tech", "") == tech).map(func(d): return d.name)
	for k in Data.SOLD_AT: if Data.goal_needs("buy", k) == tech: l.append(Data.ware(k).name)
	return l
## Open at your rank, not known yet, and the stores and the purse have it.
func _payable(rank_: int, tech: String, it: Dictionary, co: float) -> bool: return w.st.level >= rank_ and not w.st.techs.has(tech) and w.cant_afford(it) == "" and w.st.credits >= co
## Verses that can be learned for ever. Shown first, for they are what a crew comes back for.
func _psalms(v: Control, se: Search) -> void:
	var g := UI.grid(3, 12)
	for k in Data.PSALMS:
		var d: Dictionary = Data.PSALMS[k]; if w.st.level < d.level: continue
		var had: int = w.st.psalms.get(k, 0); var it := w.psalm_items(k, had); var co := Data.psalm_cost(k, had, w.crew); var p := UI.card(12); p.custom_minimum_size = Vector2(310, 112); var q := UI.v(5); p.add_child(q)
		var h := UI.h(); q.add_child(h); h.add_child(UI.label(d.name, 15, UI.BONE, "body", 600)); h.add_child(UI.gap()); if had: h.add_child(UI.label("%d" % had, 15, UI.GOOD, "body", 600))
		q.add_child(UI.wrap(UI.label(d.desc % roundi(d.gain * (had + 1) * 100.0), 13, UI.DIM), 276)); q.add_child(UI.gap())
		var row := UI.h(8); q.add_child(row); var holder := UI.h(0); row.add_child(holder); row.add_child(UI.gap()); var b := UI.button("Learn", func(): Net.send("psalm", [k]), true, 13); row.add_child(b)
		var f := func(): _fill_tech(holder, b, it, co); b.disabled = not _can_learn(it, co)
		f.call(); hud.live.append(f); Search.mark(p, [d.name, d.desc % roundi(d.gain * (had + 1) * 100.0)], _payable.bind(d.level, "", it, co)); g.add_child(p)
	if g.get_child_count(): v.add_child(g); se.group(g)
## At the station a card teaches. Anywhere else, or while something is missing, it sets the goal the crew saves up for.
func _can_learn(it: Dictionary, co: float) -> bool: return hud.off("study") == 0.0 and w.cant_afford(it) == "" and w.st.credits >= co
func _learner(b: Button, it: Dictionary, co: float, k: String) -> void: b.disabled = false; b.text = "Learn" if _can_learn(it, co) else ("Drop goal" if hud._goal_is("tech", k) else "Set goal")
func _learn(k: String, it: Dictionary, co: float) -> void:
	if _can_learn(it, co): Net.send("research", [k]); return
	hud._aim("tech", k)
## All goals of the crew in their order, on top of the research.
func _aims(v: Control) -> Control:
	var g := UI.grid(3, 12); v.add_child(g); hud.live.append(func():
		var l: Array = w.st.get("goals", []); g.visible = l.size() > 0; if not hud._changed(g, [l]): return
		for q in g.get_children(): g.remove_child(q); q.queue_free()
		for i in l.size():
			var a: Array = l[i]; var p := UI.card(8, i == 0); p.custom_minimum_size.x = 310; var r := UI.h(8); p.add_child(r); r.add_child(UI.mark("goal", 15, UI.AMBER if i == 0 else UI.DIM)); var n := UI.label(Data.goal_name(a[0], a[1]), 15); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; r.add_child(n)
			if i > 0: r.add_child(UI.button("First", hud._aim.bind(a[0], a[1], true), false, 13))
			r.add_child(UI.button("Drop", hud._aim.bind(a[0], a[1]), false, 13)); Search.mark(p, [Data.goal_name(a[0], a[1])]); g.add_child(p)); hud.live.back().call(); return g
