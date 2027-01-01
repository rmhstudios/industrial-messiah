extends Page
## The stores, with the press of the shack. The other pages of the window are drawn by features.

var tab := 0   ## Stores, Ledger, Marks, Idle

func size() -> Vector2: return Vector2(1040 if tab == 1 else 876, 604)
func key() -> String: return w.feature(STORES[tab]).key() if tab else "%d" % w.st.cap
func slot() -> String: return "stores%d" % tab
func keeps() -> bool: return true

const STORES := ["", "ledger", "alerts", "idle"]   ## whose page each tab is, the first is made here
func draw(c: Control) -> void:
	hud._head(c, "Stores", UI.tabs(["Stores", "Ledger", "Marks", "Idle"], tab, func(i): tab = i; hud._rebuild(), 13, true))
	if tab == 0: var cap := Hud._count("Capacity %s of each" % UI.short(w.st.cap)); var head_ := UI.band(c); head_.add_child(cap); head_.move_child(cap, 3)
	if tab in [1, 3]: w.feature(STORES[tab]).sheet(c); return   # no list of goods: no field
	var se := hud._search(c); if tab == 2: w.feature(STORES[2]).sheet(c, se); hud.live.append(se.sift); return
	_press(c); var body := UI.v(10); var g := UI.grid(3, 10); body.add_child(se.none); body.add_child(g); hud._scroll(c, body, Vector2(796, 350)); se.scroll = hud.scroller; se.group(g, null, false); hud.live.append(se.sift)
	hud._rows(Data.ITEMS.keys(), func(k): var p := UI.card(12); p.custom_minimum_size = Vector2(252, 60); var r := UI.h(12); p.add_child(r); r.add_child(UI.Chip.make(k, 28)); var t := UI.v(0); r.add_child(t); t.add_child(UI.label(Data.ITEMS[k].name, 15)); var l := UI.label("", 13, UI.DIM); t.add_child(l); r.add_child(UI.gap()); var b := UI.button("Take 20", func(): w.guess.act("withdraw", [k, 20]), false, 13); r.add_child(b); hud.live.append(func(): var more: int = w._yard().get(k, 0); l.text = "%s%s   made %s" % [Data.fmt(w.st.storage.get(k, 0)), " + %s from friends" % Data.fmt(more) if more else "", UI.short(w.st.made.get(k, 0))]; b.visible = w.fac.store_near(w.player.p2()) != null and w.st.storage.get(k, 0) > 0; p.modulate.a = 1.0 if w.have(k) > 0 else 0.45); hud.live.back().call(); Search.mark(p, [Data.ITEMS[k].name]); g.add_child(p); se.sift())
## The hand press in the shack: three cards above the stores, while you stand there.
func _press(c: Control) -> void:
	var r := UI.h(10); c.add_child(r); hud.live.append(func(): r.visible = w.fac.store_near(w.player.p2()) != null); hud.live.back().call()
	for k in Data.PRESS:
		var p := UI.card(10); p.custom_minimum_size = Vector2(252, 54); var q := UI.h(8); p.add_child(q); r.add_child(p); var from: String = Data.PRESS[k].keys()[0]
		for i in [[from, Data.PRESS[k][from]], [k, Data.PRESS_MAKES]]: q.add_child(UI.label(str(i[1]), 14)); q.add_child(UI.Chip.make(i[0], 22)); if i[0] == from: q.add_child(UI.label("→", 16, UI.DIM))
		q.add_child(UI.gap()); var b := UI.button("Press", func(): Net.send("press", [k]), true, 13); b.custom_minimum_size.x = 70; q.add_child(b)
		hud.live.append(func():
			var me := w.my_stat(); var busy: String = me[8] if me.size() > 9 else ""; b.disabled = busy != "" or w.have(from) < Data.PRESS[k][from]; b.text = "%d s" % ceili(me[9]) if busy == k else "Press"); hud.live.back().call()
