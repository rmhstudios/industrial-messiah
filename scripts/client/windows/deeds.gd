extends Page
## Every deed, done or not.


func key() -> String:
	return "%d" % Settings.achievements.size()


func keeps() -> bool:
	return true


func draw(c: Control) -> void:
	var far := UI.h(16)
	far.add_child(Hud.count_label("%d of %d" % [Settings.achievements.size(), Data.ACHIEVEMENTS.size()]))
	far.add_child(UI.button("Beasts", hud.open.bind("beasts")))
	hud.header(c, "Deeds", far)
	var grid := UI.grid(3, 10)
	hud.add_scroll(c, grid, Vector2(976, 520))
	hud.fill_rows(
			Data.ACHIEVEMENTS.keys(),
			func(deed):
				var info: Dictionary = Data.ACHIEVEMENTS[deed]
				var got: bool = Settings.achievements.has(deed)
				var card := UI.card(12)
				card.custom_minimum_size = Vector2(310, 66)
				card.modulate.a = 1.0 if got else 0.78
				var column := UI.v(2)
				card.add_child(column)
				column.add_child(
						UI.label(
								("✦  " if got else "")
								+ (info.name if got or not info.has("secret") else "Hidden deed"),
								UI.NOTE,
								UI.AMBER if got else UI.BONE,
								"body",
								600
						)
				)
				if got or not info.has("secret"):
					column.add_child(UI.wrap(UI.label(info.desc, UI.NOTE, UI.DIM), 280))
				grid.add_child(card),
	)
