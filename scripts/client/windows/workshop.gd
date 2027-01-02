extends Page
## The carpenter's shop: weapons and gear, and what features lay out under them.


func size() -> Vector2:
	return Vector2(940, 610)


func key() -> String:
	return "%s%d,%d" % [Data.GEAR.keys().filter(w.has_gear), w.st.techs.size(), Binds.version]


func keeps() -> bool:
	return true


func draw(c: Control) -> void:
	var head := UI.h(10)
	var tabs := UI.tabs(["Weapons", "Gear"], Armoury.page, func(i: int): Armoury.page = i, UI.NOTE, true)
	tabs.set_meta("main", true)
	head.add_child(tabs)
	head.add_child(hud.build_button("workshop"))
	hud.header(c, Data.BUILDINGS.workshop.name, head)
	var pages := UI.v(0)
	hud.add_scroll(c, pages, Vector2(860, 480))
	var arms := UI.v(8)
	pages.add_child(arms)
	var gear := UI.v(8)
	pages.add_child(gear)
	gear.set_meta("arms", arms) # what features lay out here goes with the gear, the armoury on the first page
	hud.live.append(
			func():
				arms.visible = Armoury.page == 0
				gear.visible = not arms.visible
				for i in 2:
					var button: Button = tabs.get_child(0).get_child(i)
					button.add_theme_stylebox_override(
							"normal",
							UI.box(UI.SPICE, 6, UI.LOW) if i == Armoury.page else UI.clear_box(UI.LOW)
					),
	)
	hud.live.back().call()
	var arming: Feature = w.feature("arms")
	arming.bench("workshop", gear) # at once: it is what you see first, and the highlight of a controller looks for it
	var ids := Data.GEAR.keys().filter(func(piece): return Data.GEAR[piece].has("tech") or w.has_gear(piece))
	ids.sort_custom(func(a, button): return _gear_order(a) < _gear_order(button))
	hud.fill_rows(
			ids,
			func(piece):
				var info: Dictionary = Data.GEAR[piece]
				var known_: bool = not info.has("tech") or w.st.techs.has(info.tech)
				var have: bool = w.has_gear(piece)
				var card := UI.card(12)
				if not known_:
					card.modulate.a = 0.42
				var row := UI.h(20)
				card.add_child(row)
				row.add_child(UI.icon("gear_" + piece, 84))
				var words := UI.v(5)
				row.add_child(words)
				words.add_child(UI.label(info.name, UI.LEAD, UI.BONE, "body", 600))
				words.add_child(UI.label(Pad.say(info.say), UI.NOTE, UI.DIM))
				row.add_child(UI.gap())
				gear.add_child(card)
				if have:
					row.add_child(UI.label("Owned", UI.NOTE, UI.GOOD))
					return
				if known_:
					words.add_child(UI.cost(info.cost, w.stock(), 0.0, w.st.credits))
				var button := UI.button("", _make.bind(piece), true)
				button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(button)
				hud.live.append(
						func():
							var here := hud.off("workshop") == 0.0
							var what := "Make" if here else hud.station_hint("workshop")
							if not known_:
								what = "Rank %d: %s" % [Data.TECHS[info.tech].level, Data.TECHS[info.tech].name]
							button.text = what
							button.disabled = not known_ or here and w.cant_afford(info.cost) != "",
				)
				hud.live.back().call(),
	)
	hud.fill_rows(w.features.values().filter(func(f): return f != arming), func(f: Feature): f.bench("workshop", gear))


## First what can be made now, then what is done, then what nobody knows yet.
func _gear_order(k: String) -> int:
	var place := Data.GEAR.keys().find(k)
	if Data.GEAR[k].has("tech") and not w.st.techs.has(Data.GEAR[k].tech):
		return place + 20
	return place + (10 if w.has_gear(k) else 0)


func _make(k: String) -> void:
	if hud.off("workshop") != 0.0:
		hud.go_to("workshop")
		return
	Net.send("craft", [k])
