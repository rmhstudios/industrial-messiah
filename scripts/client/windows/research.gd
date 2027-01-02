extends Page
## Research, the psalms, and on top of both the goals of the crew.


func key() -> String:
	var s := w.st
	var t: int = s.techs.size()
	return "%d,%d%s%s%s" % [t, s.level, hud.pick(), s.psalms, w.mod("research") * w.gift("learn")]


func keeps() -> bool:
	return true


func _fill_tech(holder: Control, button: Button, it: Dictionary, co: float) -> void:
	if not hud.changed_since(holder, it.keys().map(func(i): return w.have(i) >= it[i]) + [w.st.credits >= co]):
		return
	for old in holder.get_children():
		old.queue_free()
	holder.add_child(UI.cost(it, w.stock(), co, w.st.credits))
	button.disabled = w.cant_afford(it) != "" or w.st.credits < co


func draw(c: Control) -> void:
	var hr := UI.h(16)
	hr.add_child(hud.build_button("study"))
	hr.add_child(Hud.count_label("%d of %d researched" % [Data.TECHS.keys().filter(w.st.techs.has).size(), Data.TECHS.size()]))
	hud.header(c, "Research", hr)
	var se := hud.add_search(c, true)
	var column := UI.v(20)
	hud.add_scroll(c, column, Vector2(976, 470))
	se.scroll = hud.scroller
	column.add_child(se.none)
	se.group(column, null, false)
	var goals := _aims(column)
	se.group(goals)
	w.feature("offering").card(column, hud)
	w.feature("writings").card(column, hud, se)
	_psalms(column, se)
	hud.live.append(se.sift)
	hud.fill_rows(
			range(1, Data.PROPHECIES.size()),
			func(lv):
				var grid := UI.grid(3, 12)
				var count := 0
				for tech in Data.TECHS:
					var info: Dictionary = Data.TECHS[tech]
					if info.level != lv:
						continue
					count += 1
					var done: bool = w.st.techs.has(tech)
					var open_: bool = w.st.level >= lv
					var card := UI.card(12, tech == hud.pick())
					card.custom_minimum_size = Vector2(310, 112)
					card.modulate.a = 1.0 if open_ else 0.5
					var body := UI.v(5)
					card.add_child(body)
					var line := UI.h()
					body.add_child(line)
					line.add_child(UI.label(info.name, UI.NOTE, UI.GOOD if done else UI.BONE, "body", 600))
					var pp: UI.Pips = w.feature("trowel").fleet_pips(tech)
					if pp:
						line.add_child(pp)
					line.add_child(UI.gap())
					if done:
						line.add_child(UI.label("Researched", UI.NOTE, UI.GOOD))
					if info.desc != "":
						body.add_child(UI.wrap(UI.label(info.desc, UI.NOTE, UI.DIM), 276))
					body.add_child(UI.gap())
					if not done:
						var it := w.tech_items(tech)
						var co := w.learn_cost(tech)
						var row := UI.h(8)
						body.add_child(row)
						var holder := UI.h(0)
						row.add_child(holder)
						row.add_child(UI.gap())
						var button := UI.button("Research", _learn.bind(tech, it, co), true, UI.NOTE)
						if open_:
							row.add_child(button)
						for update in [_fill_tech.bind(holder, button, it, co), _learner.bind(button, it, co, tech)]:
							update.call()
							hud.live.append(update)
					Search.mark(
							card,
							[info.name, info.desc] + _teaches(tech),
							_payable.bind(lv, tech, w.tech_items(tech), w.learn_cost(tech)) if not done else Callable()
					)
					grid.add_child(card)
				if count == 0:
					return
				var hd := UI.h(12)
				hd.add_child(UI.caps(Data.PROPHECIES[lv].title, UI.TEXT, UI.AMBER if w.st.level >= lv else UI.DIM))
				if w.st.level < lv:
					var asks := w.offer(lv)
					var opens := "opens at %s manna"
					if asks:
						opens += " and an offering of"
					hd.add_child(UI.label(opens % Data.fmt(ceilf(Data.PROPHECIES[lv].pct * w.st.reserve)), UI.NOTE, UI.DIM))
					if asks:
						hd.add_child(UI.cost(asks, asks))
					var fight: Dictionary = w.feature("offering").foe(lv)
					if fight:
						hd.add_child(UI.label(Offering.besides(fight), UI.NOTE, UI.DIM))
				column.add_child(hd)
				column.add_child(grid)
				se.group(grid, hd)
				se.sift(),
	)


## What learning a thing gives the crew, by name: machines, pieces and vehicles.
func _teaches(tech: String) -> Array:
	var l := Data.BUILDINGS.values().filter(func(d): return d.get("tech", "") == tech).map(func(d): return d.name)
	for k in Data.SOLD_AT:
		if Data.goal_needs("buy", k) == tech:
			l.append(Data.ware(k).name)
	return l


## Open at your rank, not known yet, and the stores and the purse have it.
func _payable(rank_: int, tech: String, it: Dictionary, co: float) -> bool:
	return w.st.level >= rank_ and not w.st.techs.has(tech) and w.cant_afford(it) == "" and w.st.credits >= co


## Verses that can be learned for ever. Shown first, for they are what a crew comes back for.
func _psalms(list: Control, se: Search) -> void:
	var grid := UI.grid(3, 12)
	for psalm in Data.PSALMS:
		var info: Dictionary = Data.PSALMS[psalm]
		if w.st.level < info.level:
			continue
		var had: int = w.st.psalms.get(psalm, 0)
		var it := w.psalm_items(psalm, had)
		var co := Data.psalm_cost(psalm, had, w.crew)
		var card := UI.card(12)
		card.custom_minimum_size = Vector2(310, 112)
		var body := UI.v(5)
		card.add_child(body)
		var line := UI.h()
		body.add_child(line)
		line.add_child(UI.label(info.name, UI.NOTE, UI.BONE, "body", 600))
		line.add_child(UI.gap())
		if had:
			line.add_child(UI.label("%d" % had, UI.NOTE, UI.GOOD, "body", 600))
		body.add_child(UI.wrap(UI.label(info.desc % roundi(info.gain * (had + 1) * 100.0), UI.NOTE, UI.DIM), 276))
		body.add_child(UI.gap())
		var row := UI.h(8)
		body.add_child(row)
		var holder := UI.h(0)
		row.add_child(holder)
		row.add_child(UI.gap())
		var button := UI.button("Learn", func(): Net.send("psalm", [psalm]), true, UI.NOTE)
		row.add_child(button)
		var update := func():
			_fill_tech(holder, button, it, co)
			button.disabled = not _can_learn(it, co)
		update.call()
		hud.live.append(update)
		Search.mark(
				card,
				[info.name, info.desc % roundi(info.gain * (had + 1) * 100.0)],
				_payable.bind(info.level, "", it, co)
		)
		grid.add_child(card)
	if grid.get_child_count():
		list.add_child(grid)
		se.group(grid)


## At the station a card teaches. Anywhere else, or while something is missing, it sets the goal the crew saves up for.
func _can_learn(it: Dictionary, co: float) -> bool:
	return hud.off("study") == 0.0 and w.cant_afford(it) == "" and w.st.credits >= co


func _learner(b: Button, it: Dictionary, co: float, k: String) -> void:
	b.disabled = false
	b.text = "Research" if _can_learn(it, co) else ("Drop goal" if hud.has_goal("tech", k) else "Set goal")


func _learn(k: String, it: Dictionary, co: float) -> void:
	if _can_learn(it, co):
		Net.send("research", [k])
		return
	hud.toggle_goal("tech", k)


## All goals of the crew in their order, on top of the research.
func _aims(list: Control) -> Control:
	var grid := UI.grid(3, 12)
	list.add_child(grid)
	hud.live.append(
			func():
				var goals: Array = w.st.get("goals", [])
				grid.visible = goals.size() > 0
				if not hud.changed_since(grid, [goals]):
					return
				for old in grid.get_children():
					grid.remove_child(old)
					old.queue_free()
				for place in goals.size():
					var goal: Array = goals[place]
					var card := UI.card(8, place == 0)
					card.custom_minimum_size.x = 310
					var row := UI.h(8)
					card.add_child(row)
					row.add_child(UI.mark("goal", 15, UI.AMBER if place == 0 else UI.DIM))
					var title := UI.label(Data.goal_name(goal[0], goal[1]), UI.NOTE)
					title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					title.clip_text = true
					title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
					row.add_child(title)
					if place > 0:
						row.add_child(UI.button("First", hud.toggle_goal.bind(goal[0], goal[1], true), false, UI.NOTE))
					row.add_child(UI.button("Drop", hud.toggle_goal.bind(goal[0], goal[1]), false, UI.NOTE))
					Search.mark(card, [Data.goal_name(goal[0], goal[1])])
					grid.add_child(card),
	)
	hud.live.back().call()
	return grid
