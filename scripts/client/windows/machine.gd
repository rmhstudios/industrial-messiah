extends Page
## The window of `hud.machine`: its recipes, or what its feature lays out, and the row under them.

func size() -> Vector2: return Vector2(652, w.feature("flow").high(hud.machine) if hud.machine else 504.0)

func draw(c: Control) -> void:
	var b: Factory.B = hud.machine; if b == null or not w.fac.all.has(b.id): hud.close.call_deferred(); return
	hud._head(c, b.def.name, w.of_machine(b)); var tip: String = b.def.get("panel", b.def.desc); var v := UI.v(8)
	if tip != "": c.add_child(UI.wrap(UI.label(tip, 14, UI.DIM), 556))
	w.feature("trowel").window(c, b, hud, UI.band(c))
	if b.kind == "crafter":
		for k in Writings.beside(b.type):
			var d: Dictionary = Data.RECIPES[k]; if not w.can_make(k): continue
			var bt := Button.new(); bt.custom_minimum_size = Vector2(546, 54); bt.focus_mode = Control.FOCUS_NONE; var on: bool = b.recipe == k; UI.faces(bt, on)
			var r := UI.h(8); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.offset_left = 14; r.offset_right = -14; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; bt.add_child(r)
			for i in d.input: r.add_child(UI.label("%d" % d.input[i], 14)); r.add_child(UI.Chip.make(i, 24))
			r.add_child(UI.label("→", 18, UI.DIM)); for i in d.output: r.add_child(UI.label("%d" % d.output[i], 14)); r.add_child(UI.Chip.make(i, 24))
			r.add_child(UI.label(d.get("name", Data.ITEMS[d.output.keys()[0]].name), 14)); r.add_child(UI.gap()); r.add_child(UI.label("%.0f / min" % (60.0 / d.time * d.output.values()[0] * b.def.get("rate", 1.0) * (Data.psalm(w.st.psalms, "skill") if b.tier > 1 else 1.0)), 13, UI.DIM)); bt.pressed.connect(func(): w.guess.act("recipe", [b.id, k]); b.recipe = k; Sfx.play("click"); hud._rebuild()); v.add_child(bt); if on or not hud._making.win.has_meta("first"): hud._making.win.set_meta("first", bt)
			if d.has("of") and Data.RECIPES[d.of].machine != b.type: v.add_child(w.feature("writings").usual(d.of))
	elif b.kind != "port": w.feature("flow").fill(v, b)
	else:
		var g := UI.grid(9, 8); for k in Data.ITEMS: var bt := UI.button("", func(): w.guess.act("filter", [b.id, k]); b.filter = k; hud._rebuild(), b.filter == k); bt.custom_minimum_size = Vector2(52, 52); bt.tooltip_text = Data.ITEMS[k].name; var ch := UI.Chip.make(k, 30); ch.position = Vector2(11, 11); ch.size = Vector2(30, 30); bt.add_child(ch); g.add_child(bt)
		v.add_child(g); if b.filter: v.add_child(UI.label(Data.ITEMS[b.filter].name, 14))
		var r := UI.h(12); r.add_child(UI.label("Leaves in your stores", 14)); r.add_child(UI.gap()); var e := UI.typed(Factory.keeps(b), Data.PORT_MOST, _leaves.bind(b)); r.add_child(e); r.add_child(UI.tabs(Data.PORT_KEEP.map(func(n): return str(n)), Data.PORT_KEEP.find(Factory.keeps(b)), func(i: int): e.release_focus(); _leaves(Data.PORT_KEEP[i], b))); v.add_child(r)
	var rows := minf(250.0, w.feature("flow").high(b) - 206.0); if rows > 200.0 and hud.root.size.y < 600.0 and Switches.may(b): rows -= 40.0   # the row to rest it needs that on a small screen
	hud._scroll(c, v, Vector2(568, rows)); var f := UI.h(10); f.add_child(UI.button("Rotate", func(): w.guess.act("rotate", [b.id]))); w.feature("moving").window(f, b, hud); f.add_child(UI.gap()); if Factory.draws(b.type): f.add_child(w.feature("flow").power(b)); f.add_child(UI.gap())
	w.feature("switches").window(c, b, hud); f.add_child(UI.button("Dismantle", func(): w.guess.act("remove", [b.id]); hud.close())); c.add_child(f)
## How much a port leaves in the stores. A field that closes with the window says so as well, and then there is nothing to draw again.
func _leaves(n: int, b: Factory.B) -> void:
	if w.fac.all.get(b.id) != b: return
	w.fac.set_recipe(b, str(n)); w.guess.act("recipe", [b.id, str(n)]); if hud.win != null and hud.tab == "machine" and hud.machine == b: hud._rebuild()
