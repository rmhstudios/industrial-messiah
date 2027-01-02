extends Node
## Marks and pins as the client has them, see features/alerts.gd, and settings painted onto machines, see features/copy.gd. Run by tests/client.gd.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
var _now := 0.0
func _process(dt: float) -> void: _now += dt / maxf(Engine.time_scale, 0.01)
func seconds(x: float) -> void: var e := _now + x; while _now < e: await get_tree().process_frame
func frames(k: int) -> void: for i in k: await get_tree().process_frame
## A world as a host has it, with everything learnt and nobody coming.
func world() -> World:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9; s.threat = -1e9; s.parts.strongholds._look()
	s.old_hub(); s.level = Data.PROPHECIES.size() - 1; for t in Data.TECHS.keys() + Data.TROPHIES.keys(): s.techs[t] = true
	for k in Data.ITEMS: s.storage[k] = 0
	for k in ["plate", "gear", "wire", "ore_fe", "sand", "glass"]: s.storage[k] = 400
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); return w
func leave(w: World) -> void: Net.stop(false); w.free()
func rows(w: World) -> Array: return w.hud.win.find_children("*", "LineEdit", true, false).filter(func(e): return e.has_meta("done"))
func named(w: World, what: String) -> Control:
	for q: Control in w.hud.win.find_children("*", "Control", true, false): if q.get_meta("what", "") == what: return q
	return null
## As a hand would: written, then Enter.
func type(w: World, what: String, t: String) -> void: var e: LineEdit = named(w, what); e.text = t; e.text_submitted.emit(t); await frames(2)

func test_marks_page() -> void:
	var had: Array = Settings.profile.pins.duplicate(); Settings.profile.pins = []
	var w := world(); await frames(3); var s: Sim = Net.sim; var f = w.feature("alerts"); var part = s.parts.alerts; await seconds(0.6)
	w.hud.open("stores"); w.hud.pages.stores.tab = 2; w.hud._rebuild(); await seconds(0.8)
	ok(f.listed().has("plate") and not f.listed().has("motor"), "what the crew has: %s" % [f.listed()]); ok(rows(w).size() == f.listed().size() * 2, "two fields a row: %d" % rows(w).size())
	await type(w, "plate0", "100"); ok(part.marks.get("plate") == [100, -1] and f.limits.plate == [100, -1], "a low mark: %s %s" % [part.marks, f.limits])
	await type(w, "plate1", "500"); ok(part.marks.get("plate") == [100, 500], "and a high one: %s" % [part.marks])
	await type(w, "plate1", "50"); var e: LineEdit = named(w, "plate1"); ok(part.marks.plate == [100, 500] and f.limits.plate == [100, 500], "low not below high is not sent: %s" % [part.marks]); ok(e.text == "50", "and stays to be seen: %s" % e.text)
	ok(w.hud.win.find_children("*", "Label", true, false).any(func(q): return q.text == "Low must be below high"), "said at the field")
	await type(w, "plate1", "900"); ok(part.marks.plate == [100, 900] and not w.hud.win.find_children("*", "Label", true, false).any(func(q): return q.text == "Low must be below high"), "put right: %s" % [part.marks])
	await type(w, "plate1", "rubbish"); ok(named(w, "plate1").text == "900" and part.marks.plate == [100, 900], "letters change nothing")
	await type(w, "plate0", ""); await type(w, "plate1", ""); ok(not part.marks.has("plate") and not f.limits.has("plate"), "empty is none")
	# a guess at once, on a guest
	var sim: Sim = Net.sim; Net.sim = null; await type(w, "gear0", "7"); ok(f.limits.get("gear") == [7, -1], "at once: %s" % [f.limits]); Net.sim = sim
	# somebody else sets one
	s.request(1, "alert", ["wire", 3, 4]); await seconds(0.8); ok(named(w, "wire0").text == "3" and named(w, "wire1").text == "4", "theirs show: %s %s" % [named(w, "wire0").text, named(w, "wire1").text])
	# typing is not taken away by a new good, nor by the word of others
	var wire: LineEdit = named(w, "wire0"); wire.grab_focus(); wire.text = "12"; var win: Control = w.hud.win; s.storage.motor = 5; await seconds(1.2); ok(w.hud.win == win and wire.text == "12" and wire.has_focus(), "not while you write: %s" % wire.text)
	wire.release_focus(); await seconds(1.2); ok(part.marks.wire == [12, -1] or part.marks.wire == [3, 4], "left: %s" % [part.marks.wire]); ok(named(w, "motor0") != null, "then the new good has its row")
	w.hud.close(); leave(w); Settings.profile.pins = had

func test_marks_pins() -> void:
	var had: Array = Settings.profile.pins.duplicate(); Settings.profile.pins = []
	var w := world(); await frames(3); var s: Sim = Net.sim; var f = w.feature("alerts"); await seconds(0.6); ok(not f.card.visible, "nothing pinned, no card")
	w.hud.open("stores"); w.hud.pages.stores.tab = 2; w.hud._rebuild(); await seconds(0.8)
	for k in ["plate", "gear", "wire", "ore_fe", "sand", "glass"]: (named(w, "pin" + k) as UI.Switch).flip()
	await frames(2); ok(Settings.profile.pins == ["plate", "gear", "wire", "ore_fe", "sand", "glass"], "kept: %s" % [Settings.profile.pins])
	s.storage.motor = 3; s.storage.steel = 3; w.hud._rebuild(); await seconds(1.2); var sw: UI.Switch = named(w, "pinmotor"); sw.flip(); await frames(3); ok(not sw.on and f.pins().size() == Data.ALERT.pins and not "motor" in f.pins(), "no seventh: %s" % [f.pins()])
	(named(w, "pinglass") as UI.Switch).flip(); await frames(2); ok(not "glass" in f.pins(), "off again")
	s.request(1, "alert", ["plate", 500, -1]); s.request(1, "alert", ["gear", -1, 300]); w.hud.close(); await seconds(1.6)
	ok(f.card.visible and f.card.get_parent() == w.hud.right, "the card hangs under the compass"); var shown := func(i: int) -> Array: var q: Array = f._slots[i]; return [q[1].item, q[2].text, q[2].get_theme_color("font_color")]
	ok(shown.call(0) == ["plate", "400", UI.BAD], "under the low mark: %s" % [shown.call(0)]); ok(shown.call(1) == ["gear", "400", UI.GOOD], "at the high one: %s" % [shown.call(1)]); ok(shown.call(2) == ["wire", "400", UI.BONE], "no mark: %s" % [shown.call(2)])
	ok(f._slots[4][0].visible and not f._slots[5][0].visible, "one for each")
	s.storage.plate = 600; await seconds(1.6); ok(shown.call(0) == ["plate", "600", UI.BONE], "it follows the stores: %s" % [shown.call(0)])
	s.request(1, "alert", ["gear", -1, 1000000]); s.storage.gear = int(s.hub_cap()); await seconds(1.6); ok(shown.call(1)[2] == UI.GOOD, "full stores are full: %s" % [shown.call(1)])
	await frames(2); var r: Rect2 = f.card.get_global_rect(); for c: Control in [w.hud.tr, w.hud.radar, w.hud.hint_box, w.hud.vit, w.hud.obj_card, w.hud.top]: ok(not c.is_visible_in_tree() or not c.get_global_rect().intersects(r), "clear of %s: %s %s" % [c.name, r, c.get_global_rect()])
	ok(f.card.is_visible_in_tree(), "seen"); w.hud.root.visible = false; ok(not f.card.is_visible_in_tree(), "gone with the rest of the picture"); w.hud.root.visible = true
	leave(w); Settings.profile.pins = had

# ---------------------------------------------------------------- painting
## A row of fires, one hall, and the eye on them.
func row_() -> Array:
	var w := world(); await frames(3); var s: Sim = Net.sim; var p := w.player
	p.pos = w.terrain.at(Vector2(81, 81)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; p.first_person = true; await seconds(0.7)
	var put := func(type: String, at: Vector2i) -> Factory.B: s.request(1, "build", [type, at, 0]); await frames(2); return w.fac.at(at)
	var aim := func(at: Vector3) -> void:
		for i in 12: var d := at - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.normalized().y, -1.0, 1.0)); await frames(1)
	return [w, s, p, w.feature("copy"), put, aim]
func spot(w: World, b: Factory.B) -> Vector3: return w.terrain.at(b.center()) + Vector3.UP * 0.8

func test_paint_row() -> void:
	var h: Array = await row_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var f = h[3]; var put: Callable = h[4]; var aim: Callable = h[5]
	var fires := []; for i in 5: fires.append(await put.call("smelter", Vector2i(34 + i * 3, 36)))
	var hall: Factory.B = await put.call("assembler", Vector2i(49, 36)); ok(fires.all(func(b): return b != null) and hall != null, "five fires and a hall: %s" % [s.fac.all.values().map(func(b): return b.type)])
	s.request(1, "recipe", [fires[0].id, "wire"]); await frames(3); await aim.call(spot(w, fires[0])); p.command("copy"); ok(p.build == "smelter" and f.along == ["wire", ""], "in hand: %s %s" % [p.build, f.along])
	await aim.call(spot(w, fires[1])); ok(f.busy() and w.busy() == f, "aimed at another"); w.hud._hint(); ok(w.hud.hint.text.begins_with("{hit} paint, drag for more"), "said: %s" % w.hud.hint.text)
	ok(f._glow.size() > 0 and p._ghosts.all(func(g): return not g.visible), "it glows, and no ghost stands in it"); ok(not w.feature("trowel")._card.visible, "nor the price of one")
	var built := s.fac.all.size(); p._press(); ok(f.painting and w.fac.all[fires[1].id].recipe == "wire", "at once")
	await aim.call(spot(w, fires[2])); await aim.call(spot(w, hall)); await aim.call(spot(w, fires[3])); await aim.call(spot(w, fires[4])); await frames(3)
	ok(fires.all(func(b): return s.fac.all[b.id].recipe == "wire"), "the row is painted: %s" % [fires.map(func(b): return s.fac.all[b.id].recipe)])
	ok(s.fac.all[hall.id].recipe == Data.recipes_for("assembler")[0], "another type is left alone")
	s.request(1, "recipe", [fires[1].id, "plate"]); await frames(2); await aim.call(spot(w, fires[1])); await frames(3); ok(s.fac.all[fires[1].id].recipe == "plate", "once a press each")
	p._release(); ok(not f.painting and s.fac.all.size() == built, "nothing was built")
	# as a guest, with a controller
	await aim.call(spot(w, fires[1])); var sim: Sim = Net.sim; Net.sim = null; p.pad_do("hit", true); ok(w.fac.all[fires[1].id].recipe == "wire", "a guest sees it at once"); p.pad_do("hit", false); ok(not f.painting, "let go"); Net.sim = sim
	# nothing differs, nothing sent
	await frames(3); var sent := Net.sent; await aim.call(spot(w, fires[2])); p._press(); p._release(); ok(Net.sent == sent, "nothing to say: %d %d" % [sent, Net.sent])
	# building goes on beside it
	await aim.call(w.terrain.at(Vector2(73, 80))); ok(not f.busy() and p.why == "" and p.path.size() == 1, "a plan on open ground: %s %s %s" % [f.busy(), p.why, p.path]); var at: Vector2i = p.path[0][0]; p._press(); p._release(); await frames(3)
	ok(s.fac.at(at) != null and s.fac.at(at).type == "smelter" and s.fac.at(at).recipe == "wire", "built as ever")
	p.set_build(""); ok(not f.busy() and f.hint() == "", "empty hands"); f.chose(); p.set_build("smelter"); await aim.call(spot(w, fires[0])); ok(not f.busy(), "a fresh one from the menu paints nothing")
	leave(w)

func test_paint_ports() -> void:
	var h: Array = await row_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var f = h[3]; var put: Callable = h[4]; var aim: Callable = h[5]
	var ports := []; for i in 3: ports.append(await put.call("port", Vector2i(36 + i * 3, 37)))
	var keep := str(Data.PORT_KEEP[3]); s.request(1, "filter", [ports[0].id, "glass"]); s.request(1, "recipe", [ports[0].id, keep]); s.request(1, "filter", [ports[2].id, "plate"]); await frames(3)
	var bare: Factory.B = w.fac.all[ports[1].id]; await aim.call(spot(w, bare)); p.command("copy"); p._press(); ok(not f.busy(), "one never set gives nothing"); p._release(); p.set_build("")
	await aim.call(spot(w, w.fac.all[ports[0].id])); p.command("copy"); ok(f.along == [keep, "glass"], "in hand: %s" % [f.along])
	await aim.call(spot(w, w.fac.all[ports[1].id])); p._press(); await aim.call(spot(w, w.fac.all[ports[2].id])); p._release(); await frames(3)
	for i in [1, 2]: var b: Factory.B = s.fac.all[ports[i].id]; ok(b.filter == "glass" and Factory.keeps(b) == Data.PORT_KEEP[3], "port %d: %s %s" % [i, b.filter, b.recipe])
	leave(w)

# ---------------------------------------------------------------- what stands still
func test_idle_page() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; var f = w.feature("idle"); var p := w.player; w.stuck = {}
	var ids := [9000]; var put := func(type: String, at: Vector2i) -> int: ids[0] += 1; w.placed([ids[0], type, at, 0, 100.0, "", ""], false); return ids[0]
	var says := func() -> Array: return w.hud.win.find_children("*", "Label", true, false).filter(func(q): return q.is_visible_in_tree()).map(func(q): return q.text)
	p.unbind(); p.pos = w.terrain.at(Vector2(140, 140)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos
	w.hud.open("stores"); w.hud.pages.stores.tab = 3; w.hud._rebuild(); await seconds(0.5); ok("Everything is at work." in says.call(), "nothing stands still: %s" % [says.call()])
	var full: Array = range(3).map(func(i): return put.call("smelter", Vector2i(36 + i * 3, 36))); var hungry: Array = range(2).map(func(i): return put.call("smelter", Vector2i(36 + i * 3, 40)))
	var fire: int = put.call("generator", Vector2i(36, 44)); var pen: int = put.call("worm_pen", Vector2i(46, 44))
	for i in full: w.stuck[i] = -1
	for i in hungry: w.stuck[i] = Data.IDX.ore_fe
	w.stuck[fire] = Data.IDX.fuel; w.stuck[pen] = Data.IDX.feed; await seconds(2.5)
	var causes: Array = f.order().map(func(q): return q[0]); ok(causes == ["Needs %s" % Data.ITEMS.feed.name.to_lower(), "Needs %s" % Data.ITEMS.fuel.name.to_lower(), "Needs iron ore", "Output is full"], "the worst first, plenty last: %s" % [causes])
	ok("2 × Refiner's fire" in says.call() and "3 × Refiner's fire" in says.call() and causes[0] in says.call(), "how many of what: %s" % [says.call()])
	# another number changes in its place, another cause makes the page anew
	var win: Control = w.hud.win; w.stuck.erase(full[2]); w.stuck.erase(full[1]); await seconds(1.6); w.hud._live(); ok(w.hud.win == win and "1 × Refiner's fire" in says.call(), "counted on: %s" % [says.call()])
	w.stuck.erase(pen); await seconds(2.5); ok(f.order().size() == 3 and not causes[0] in says.call(), "mended, it is gone")
	# Show goes to the nearest one that still stands
	var near: Factory.B = w.fac.all[hungry[1]]; p.pos = w.terrain.at(near.center() + Vector2(30, 0)); await frames(2)
	var b: Control = named(w, "idleNeeds iron oresmelter"); ok(b != null, "a button"); b.pressed.emit(); await frames(3); ok(w.hud.win == null and w.hud.goal() == [near.center(), near.def.name], "it leads there: %s" % [w.hud.goal()])
	# harvesters are on it as well
	w.feature("ledger").mark = 0; w.stuck = {}; var e := s.spawn("harvester", Vector2(200, 60)); e.maxhp = 600.0; e.hp = 600.0; e.state = "idle"; e.auto = false; e.hopper = s.harv().cap; await seconds(1.0)
	w.hud.open("stores"); await seconds(1.5); ok(f.order().any(func(q): return q[0] == "Hopper full" and q[1] == ["/"]), "a full harvester: %s" % [f.order()])
	b = named(w, "idleHopper full/"); if b: b.pressed.emit()
	await frames(3); var g: Array = w.hud.goal(); ok(b != null and f.follow == e.id and g and g[0].distance_to(e.pos) < 3.0, "led to it: %s" % [g])
	p.pos = w.terrain.at(e.pos + Vector2(4, 0)); await frames(3); ok(f.follow == 0, "until you are there"); leave(w)

# ---------------------------------------------------------------- the same garden opened twice
## What stands still is only told when it changes. The second time it has to be told all the same, and at its own time.
func test_stuck_twice() -> void:
	for i in 2:
		var w := world(); ok(Net._ta == 0.0 and Net._stuck == 0, "nothing left of the one before: %s %s" % [Net._ta, Net._stuck]); var s: Sim = Net.sim; var b: Factory.B = s.fac.add("smelter", Vector2i(36, 36), 0)
		ok(b != null, "a fire with no ore"); w.stuck = {}; for k in 400: if w.stuck.is_empty(): await frames(1)
		ok(w.stuck.has(b.id), "told that it stands still, game %d: %s" % [i + 1, w.stuck]); leave(w)

# ---------------------------------------------------------------- what the large map shows
func test_map_layers() -> void:
	var had: Array = Settings.profile.hidden.duplicate(); Settings.profile.hidden = ["idle"]; var w := world(); await frames(3); var f = w.feature("layers"); var L: GDScript = f.get_script(); var hud = w.hud
	var rows_: Array = L.ROWS.map(func(q): return q[0]); ok(Data.BUILDINGS.keys().all(func(t): return L.layer(t) in rows_ and Hues.SETS.all(func(q): return q.plot.has(L.layer(t)))), "a colour for every building")
	ok(["belt1", "sorter", "tunnel", "track", "stop", "smelter", "turbine", "wall", "field", "crate"].map(L.layer) == ["stream", "stream", "stream", "track", "track", "make", "power", "guard", "farm", "rest"], "the right one")
	w.placed([9001, "smelter", Vector2i(36, 36), 0, 100.0, "", ""], false); w.stuck = {9001: Data.IDX.ore_fe}; var b: Factory.B = w.fac.all[9001]
	hud.open("map"); await frames(3); ok(f.shows("stream") and not f.shows("idle") and f.spots().is_empty(), "idle ones are not shown at first")
	var s: UI.Switch = named(w, "layer_idle"); ok(s != null and not s.on, "a switch"); s.flip(); await frames(2); ok(f.shows("idle") and Settings.profile.hidden.is_empty(), "switched on")
	ok(f.spots().is_empty(), "from far away a press is one on the ground"); hud.chart.zoom = Chart.NEAR; hud.chart.at = b.center(); hud.chart.fit(); await frames(2)
	var at: Array = hud.pages.map._spot_at(hud.chart.spot(b.center())); ok(at.size() > 1 and at[1] == "%s: needs iron ore" % b.def.name, "it says why: %s" % [at]); hud.pages.map._press_map(hud.chart.spot(b.center())); await frames(2); ok(hud.win == null and w.feature("ledger").mark == 9001, "and leads there")
	hud.open("map"); await frames(2); for k in ["guard", "track", "stream", "names"]: s = named(w, "layer_" + k); s.flip()
	await frames(3); ok(Settings.profile.hidden == ["guard", "track", "stream", "names"], "all put out: %s" % [Settings.profile.hidden]); Settings.profile.hidden = had; Settings.save(); leave(w)
