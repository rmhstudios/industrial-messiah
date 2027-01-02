extends Page
## The window of `hud.machine`: its recipes, or what its feature lays out, and the row under them.


func size() -> Vector2:
	return Vector2(652, w.feature("flow").high(hud.machine) if hud.machine else 504.0)


func draw(c: Control) -> void:
	var building: Factory.B = hud.machine
	if building == null or not w.fac.all.has(building.id):
		hud.close.call_deferred()
		return
	hud._head(c, building.def.name, w.of_machine(building))
	var tip: String = building.def.get("panel", building.def.desc)
	var column := UI.v(8)
	if tip != "":
		c.add_child(UI.wrap(UI.label(tip, UI.NOTE, UI.DIM), 556))
	w.feature("trowel").window(c, building, hud, UI.band(c))
	if building.kind == "crafter":
		for key_ in Writings.beside(building.type):
			var recipe: Dictionary = Data.RECIPES[key_]
			if not w.can_make(key_):
				continue
			var bt := Button.new()
			bt.custom_minimum_size = Vector2(546, 54)
			bt.focus_mode = Control.FOCUS_NONE
			var on: bool = building.recipe == key_
			UI.faces(bt, on)
			var row := UI.h(8)
			row.set_anchors_preset(Control.PRESET_FULL_RECT)
			row.offset_left = 14
			row.offset_right = -14
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bt.add_child(row)
			for item in recipe.input:
				row.add_child(UI.label("%d" % recipe.input[item], UI.NOTE))
				row.add_child(UI.Chip.make(item, 24))
			row.add_child(UI.label("→", UI.LEAD, UI.DIM))
			for item in recipe.output:
				row.add_child(UI.label("%d" % recipe.output[item], UI.NOTE))
				row.add_child(UI.Chip.make(item, 24))
			row.add_child(UI.label(recipe.get("name", Data.ITEMS[recipe.output.keys()[0]].name), UI.NOTE))
			row.add_child(UI.gap())
			var faster: float = Data.psalm(w.st.psalms, "skill") if building.tier > 1 else 1.0
			var speed: float = building.def.get("rate", 1.0) * faster
			var rate: float = 60.0 / recipe.time * recipe.output.values()[0] * speed
			row.add_child(UI.label("%.0f / min" % rate, UI.NOTE, UI.DIM))
			bt.pressed.connect(
					func():
						w.guess.act("recipe", [building.id, key_])
						building.recipe = key_
						Sfx.play("click")
						hud._rebuild(),
			)
			column.add_child(bt)
			if on or not hud._making.win.has_meta("first"):
				hud._making.win.set_meta("first", bt)
			if recipe.has("of") and Data.RECIPES[recipe.of].machine != building.type:
				column.add_child(w.feature("writings").usual(recipe.of))
	elif building.kind != "port":
		w.feature("flow").fill(column, building)
	else:
		var grid := UI.grid(9, 8)
		for key_ in Data.ITEMS:
			var bt := UI.button(
					"",
					func():
						w.guess.act("filter", [building.id, key_])
						building.filter = key_
						hud._rebuild(),
					building.filter == key_
			)
			bt.custom_minimum_size = Vector2(52, 52)
			bt.tooltip_text = Data.ITEMS[key_].name
			var ch := UI.Chip.make(key_, 30)
			ch.position = Vector2(11, 11)
			ch.size = Vector2(30, 30)
			bt.add_child(ch)
			grid.add_child(bt)
		column.add_child(grid)
		if building.filter:
			column.add_child(UI.label(Data.ITEMS[building.filter].name, UI.NOTE))
		var row := UI.h(12)
		row.add_child(UI.label("Leaves in your stores", UI.NOTE))
		row.add_child(UI.gap())
		var field := UI.typed(Factory.keeps(building), Data.PORT_MOST, _leaves.bind(building))
		row.add_child(field)
		row.add_child(
				UI.tabs(
						Data.PORT_KEEP.map(func(n): return str(n)),
						Data.PORT_KEEP.find(Factory.keeps(building)),
						func(item: int):
							field.release_focus()
							_leaves(Data.PORT_KEEP[item], building),
				)
		)
		column.add_child(row)
	var rows := minf(250.0, w.feature("flow").high(building) - 206.0)
	if rows > 200.0 and hud.root.size.y < 600.0 and Switches.may(building):
		rows -= 40.0 # the row to rest it needs that on a small screen
	hud._scroll(c, column, Vector2(568, rows))
	var foot := UI.h(10)
	foot.add_child(UI.button("Turn", func(): w.guess.act("rotate", [building.id])))
	w.feature("moving").window(foot, building, hud)
	foot.add_child(UI.gap())
	if Factory.draws(building.type):
		foot.add_child(w.feature("flow").power(building))
		foot.add_child(UI.gap())
	w.feature("switches").window(c, building, hud)
	foot.add_child(
			UI.button(
					"Take down",
					func():
						w.guess.act("remove", [building.id])
						hud.close(),
			)
	)
	c.add_child(foot)


## How much a port leaves in the stores. A field that closes with the window says so as well, and then there is nothing
## to draw again.
func _leaves(n: int, b: Factory.B) -> void:
	if w.fac.all.get(b.id) != b:
		return
	w.fac.set_recipe(b, str(n))
	w.guess.act("recipe", [b.id, str(n)])
	if hud.win != null and hud.tab == "machine" and hud.machine == b:
		hud._rebuild()
