extends Page
## The stores, with the press of the shack. The other pages of the window are drawn by features.

const STORES := ["", "ledger", "alerts", "idle"] ## whose page each tab is, the first is made here

var tab := 0 ## Stores, Ledger, Marks, Idle


func size() -> Vector2:
	return Vector2(1040 if tab == 1 else 876, 604)


func key() -> String:
	return w.feature(STORES[tab]).key() if tab else "%d" % w.st.cap


func slot() -> String:
	return "stores%d" % tab


func keeps() -> bool:
	return true


func draw(c: Control) -> void:
	hud.header(
			c,
			"Stores",
			UI.tabs(
					["Stores", "Ledger", "Marks", "Idle"],
					tab,
					func(i):
						tab = i
						hud.rebuild(),
					UI.NOTE,
					true
			)
	)
	if tab == 0:
		var cap := Hud.count_label("Capacity %s of each" % UI.short(w.st.cap))
		var head_ := UI.band(c)
		head_.add_child(cap)
		head_.move_child(cap, 3)
	if tab in [1, 3]:
		w.feature(STORES[tab]).sheet(c)
		return # no list of goods: no field
	var se := hud.add_search(c)
	if tab == 2:
		w.feature(STORES[2]).sheet(c, se)
		hud.live.append(se.sift)
		return
	_press(c)
	var body := UI.v(10)
	var grid := UI.grid(3, 10)
	body.add_child(se.none)
	body.add_child(grid)
	hud.add_scroll(c, body, Vector2(796, 350))
	se.scroll = hud.scroller
	se.group(grid, null, false)
	hud.live.append(se.sift)
	hud.fill_rows(
			Data.ITEMS.keys(),
			func(item):
				var card := UI.card(12)
				card.custom_minimum_size = Vector2(252, 60)
				var row := UI.h(12)
				card.add_child(row)
				row.add_child(UI.Chip.make(item, 28))
				var column := UI.v(0)
				row.add_child(column)
				column.add_child(UI.label(Data.ITEMS[item].name, UI.NOTE))
				var words := UI.label("", UI.NOTE, UI.DIM)
				column.add_child(words)
				row.add_child(UI.gap())
				var button := UI.button("Take 20", func(): w.guess.act("withdraw", [item, 20]), false, UI.NOTE)
				row.add_child(button)
				hud.live.append(
						func():
							var more: int = w.yard().get(item, 0)
							var shared: String = " + %s from friends" % Data.fmt(more) if more else ""
							var stock := [Data.fmt(w.st.storage.get(item, 0)), shared, UI.short(w.st.made.get(item, 0))]
							words.text = "%s%s   made %s" % stock
							button.visible = w.fac.store_near(w.player.p2()) != null and w.st.storage.get(item, 0) > 0
							card.modulate.a = 1.0 if w.have(item) > 0 else 0.45,
				)
				hud.live.back().call()
				Search.mark(card, [Data.ITEMS[item].name])
				grid.add_child(card)
				se.sift(),
	)


## The hand press in the shack: three cards above the stores, while you stand there.
func _press(c: Control) -> void:
	var cards := UI.h(10)
	c.add_child(cards)
	hud.live.append(func(): cards.visible = w.fac.store_near(w.player.p2()) != null)
	hud.live.back().call()
	for item in Data.PRESS:
		var card := UI.card(10)
		card.custom_minimum_size = Vector2(252, 54)
		var row := UI.h(8)
		card.add_child(row)
		cards.add_child(card)
		var from: String = Data.PRESS[item].keys()[0]
		for pair in [[from, Data.PRESS[item][from]], [item, Data.PRESS_MAKES]]:
			row.add_child(UI.label(str(pair[1]), UI.NOTE))
			row.add_child(UI.Chip.make(pair[0], 22))
			if pair[0] == from:
				row.add_child(UI.label("→", UI.TEXT, UI.DIM))
		row.add_child(UI.gap())
		var button := UI.button("Press", func(): Net.send("press", [item]), true, UI.NOTE)
		button.custom_minimum_size.x = 70
		row.add_child(button)
		hud.live.append(
				func():
					var me := w.my_stat()
					var busy: String = me[Rows.Crew.PRESS] if me.size() > Rows.Crew.PRESS_T else ""
					button.disabled = busy != "" or w.have(from) < Data.PRESS[item][from]
					button.text = "%d s" % ceili(me[Rows.Crew.PRESS_T]) if busy == item else "Press",
		)
		hud.live.back().call()
