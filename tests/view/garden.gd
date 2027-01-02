extends "res://tests/view_spec.gd"
## Seasons, dreams, thorns, wonders, the temple and the pilgrims.

## A line or a field is as good as its worst tile, not as its first.
func test_line() -> void:
	var s := Sim.new(5); s.fac.keep_out = [[Vector2(41, 41), 7.0]]; var w := Hall.new(); w.fac = s.fac; w.terrain = s.terrain; var p := w.player; p.w = w; var no := "Nothing may stand by the tree"
	p.builder.build = "belt1"; p.builder.path = []; for x in range(14, 28): p.builder.path.append([Vector2i(x, 20), 0])
	ok(s.fac.can_place("belt1", Vector2i(14, 20)) == "" and p.line.blocked() == no, "a stream drawn past the tree: \"%s\"" % p.line.blocked()); p.builder.path = p.builder.path.slice(0, 3); ok(p.line.blocked() == "", "beside it: \"%s\"" % p.line.blocked())
	s.fac.add("belt1", Vector2i(15, 20), 0); ok(p.line.blocked() == "", "over a stream that runs the same way"); s.fac.add("crate", Vector2i(16, 20), 0); ok(p.line.blocked() == "Something is in the way", "not through a chest"); s.fac.remove(s.fac.at(Vector2i(16, 20)))
	p.builder.build = "floor"; p.builder.path = []; for y in 2: for x in range(10, 19): p.builder.path.append([Vector2i(x, 14 + y * 4), 0])
	ok(s.fac.can_place("floor", Vector2i(10, 14)) == "" and p.line.unfit() == no, "a floor into its square: \"%s\"" % p.line.unfit()); p.builder.path = p.builder.path.filter(func(q): return q[0].x < 17); ok(p.line.unfit() == "", "and outside: \"%s\"" % p.line.unfit())
	for y in range(8, 11): for x in range(8, 11): s.fac.add("floor", Vector2i(x, y), 0)
	s.fac.add("panel", Vector2i(8, 8), 0); p.builder.build = "roof"; p.builder.path = []; for y in range(8, 11): for x in range(8, 11): p.builder.path.append([Vector2i(x, y), 0])
	ok(p.line.unfit() == "", "a roof rests on what is laid before it: \"%s\"" % p.line.unfit()); p.builder.path.append([Vector2i(11, 8), 0]); ok(p.line.unfit() == "Needs a mosaic floor", "not over nothing: \"%s\"" % p.line.unfit()); p.free()

## In a garden with a covenant, with something from the ark: what you see at once is what the host will say.
func test_guess_covenant() -> void:
	var w := world(true); await frames(2); var g := w.guess; var sim: Sim = Net.sim; Net.sim = null; w.covenant = "narrow"; w.st = w.st.duplicate(true); w.st.gifts = {refinery = 1}; w.st.brought = ["refinery"]; w.st.techs = w.st.techs.filter(func(t): return String(t) not in ["refining", "fuel"]); w.st.mods = {price = 0.5, scales = 2.0}
	var had: Dictionary = w.st.storage.duplicate(); g._put(5, "refinery", Vector2i(40, 40), 0); g._put(6, "refinery", Vector2i(46, 40), 0); var b: Factory.B = w.fac.at(Vector2i(40, 40)); ok(b != null and Factory.given(b) and w.fac.at(Vector2i(46, 40)) == null and w.st.storage == had, "the one gift stands, no second, and nothing was paid: %s %s %s" % [b, w.fac.at(Vector2i(46, 40)), w.fac.can_place("refinery", Vector2i(40, 40))])
	ok(w.may_build("refinery") and w.can_make("fuel") and not Data.knows(Data.RECIPES.fuel, w.st.techs), "it can do what it does"); w.on_message("badd", [4711, "refinery", Vector2i(40, 40), 0, 1.0, "", Factory.GIFT]); b = w.fac.at(Vector2i(40, 40)); ok(b.id == 4711 and Factory.given(b), "the host's"); g._gone(8, b); ok(w.st.storage == had, "taken down it gives nothing")
	g._put(7, "belt1", Vector2i(50, 50), 0); ok(had.plate - w.st.storage.plate == 2 and w.line_cost("belt1", [[Vector2i(1, 1), 0], [Vector2i(2, 1), 0]]) == {plate = 4}, "a stream costs double: %d" % (had.plate - w.st.storage.plate)); w.player.on = 9; w.player.seat = Sim.WALKS; ok(not w.may_build("refinery") and w.build_cost("refinery") == Data.BUILDINGS.refinery.cost, "on a deck no gift counts"); w.player.on = 0; w.player.seat = 0; ok(w.may_build("refinery") and w.build_cost("refinery").is_empty(), "on the ground it does"); w.st.gifts.belt1 = 1; ok(w.line_cost("belt1", [[Vector2i(1, 1), 0], [Vector2i(2, 1), 0]]) == {plate = 2}, "less the gift")
	w.st.gifts = {}; w.on_message("badd", [4712, "belt1", Vector2i(52, 50), 0, 40.0, "", ""]); w.on_message("badd", [4713, "belt2", Vector2i(53, 50), 0, 60.0, "", ""]); var over := range(3).map(func(i): return [Vector2i(52 + i, 50), 0]); ok(w.line_cost("belt2", over) == {plate = 2, gear = 4}, "over a slow stream only the difference, over its own kind nothing: %s" % w.line_cost("belt2", over))
	ok(w.value("plate") == 1.25 and w.value("tooth") == 150.0, "prices"); Net.sim = sim; w.covenant = ""; leave(w)
## A dream waits: beds say so. It stands before the eyes of the dreamer, not over a window nor over news, and is read again from the beginning after one.
## The year on this side: the host says which season it is, the look glides into it, and what one reads says the same as the host's rules.
func test_seasons() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("seasons"); var G: float = Data.SEASONS.glide
	ok(f.now == "spring" and f.left == 3 and f.weights == Vector4(1, 0, 0, 0), "a world begins in spring: %s %d %s" % [f.now, f.left, f.weights])
	s.parts.land.fix(1.0); var at := Vector2i(60, 60); var id := 1 << 20; for q in [["field", at], ["fold", at + Vector2i(7, 0)], ["generator", at + Vector2i(14, 0)]]: id += 1; w.placed([id, q[0], q[1], 0, 9.0, "", ""], false)
	w.set_process(false); f.state({now = "winter", left = 2, ice = true}); var field: Factory.B = w.fac.of("field")[0]; var fold: Factory.B = w.fac.of("fold")[0]
	ok(f.weights == Vector4(1, 0, 0, 0), "not at once"); f.step(G * 0.5); ok(f.weights.is_equal_approx(Vector4(0.5, 0, 0, 0.5)) and is_equal_approx(f.winter(), 0.5), "half way: %s" % f.weights); f.step(G); ok(f.weights == Vector4(0, 0, 0, 1), "there: %s" % f.weights); ok(w.garden._iced == 1.0 and w.year == f.weights and w.garden.rush == 1.0, "the garden shows it")
	ok(f.fallow(field) and not f.fallow(fold) and f.thirst("generator") == 1.5 and f.thirst("reactor") == 1.0 and f.title() == "Winter", "what rests and what eats more")
	var farm = w.feature("farm"); ok("rests in winter" in farm.word(field) and not "rests" in farm.word(fold), "%s / %s" % [farm.word(field), farm.word(fold)]); w.stuck = {field.id: -7}; ok(w.trouble(field) == "rests in winter" and w.hud.signs().is_empty(), "it says so, and no sign stands over it all winter")
	f.hello({now = "autumn", left = 1}); ok(f.weights == Vector4(0, 0, 1, 0), "at once for whoever comes in: %s" % f.weights); ok(w.garden._iced == 0.0, "no ice in autumn"); w.set_process(true); w.stuck = {}
	s.days = 9; await seconds(1.5); ok(f.now == "winter" and f.left == 3 and s.parts.seasons.state().ice, "the host's word: %s %d" % [f.now, f.left]); ok("Winter" in w.hud.clock.text, "beside the clock: " + w.hud.clock.text)
	w.hud.open("seasons"); await frames(3); var read: Array = w.hud.win.find_children("*", "Label", true, false).map(func(l): return l.text); ok("Winter" in read and "3 days left" in read and Data.SEASONS.rows.spring.say in read, "the journal: %s" % read); w.hud.close()
	var d := s.views.welcome(1); d.you = 1; d.pos = s.players[1].pos; w.free(); w = World.new(); add_child(w); w.setup(d); f = w.feature("seasons"); ok(f.now == "winter" and f.weights == Vector4(0, 0, 0, 1), "joining in the middle: %s %s" % [f.now, f.weights]); leave(w)
func test_dream_seen() -> void:
	var w := world(true); await frames(2); var f = w.feature("years"); w.set_process(false); w.player.dead = false
	f.state({sleep = true}); ok(f.sleep and f.phase == "" and w.season("glass") == 1.0, "it waits")
	ok(w.feature("village").DO.bed[1] == "Make this bed yours", "what a bed says otherwise")
	f.state({}); ok(not f.sleep, "it waits no longer"); ok(not f._label.visible and not f._veil.visible, "nothing to be seen")
	w.on_message("dream", [["glass", "gear"], [0, 1]]); w.hud.banner.visible = false; w.hud.win = null; w.hud.toast("News"); f.step(0.01); ok(not f._label.visible, "first the news"); for x in w.hud.toasts.get_children(): x.free()
	f.step(0.01); ok(f._label.visible and f._veil.visible and Verses.DREAMS.glass[0] in f._label.text and Verses.DREAMS.gear[1] in f._label.text, "the dream: %s" % f._label.text)
	f.step(3.0); ok(is_equal_approx(f._label.modulate.a, 1.0) and f._veil.color.a > 0.3 and f._veil.mouse_filter == Control.MOUSE_FILTER_IGNORE, "clear to read"); ok(f._long() > 10.0 and f._long() < 30.0, "%.0f s to read it" % f._long())
	w.hud.open("stores"); f.step(0.1); ok(w.hud.win != null and not f._label.visible and f._dream != "", "not over a window"); w.hud.close(); w.hud.win = null; f.step(0.01); ok(f._label.visible and f._t < 0.1, "and from the beginning")
	w.hud.banner.visible = true; f.step(0.1); ok(not f._label.visible, "nor over news"); w.hud.banner.visible = false; w.player.dead = true; f.step(0.1); ok(not f._label.visible, "nor for the dead"); w.player.dead = false
	f.step(0.01); for i in 300: f.step(0.1)
	ok(f._dream == "" and not f._label.visible and not f._veil.visible, "gone when it was read"); w.set_process(true); leave(w)
## The prompt of a bed on the ground while a dream waits.
func test_dream_bed() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("years"); var p := w.player; var y: Part = s.parts.years; y.wait = 1e9
	var c := Vector2i(60, 60); while s.fac.at(c) or not s.terrain.is_rock(c.x * 2.0 + 1.0, c.y * 2.0 + 1.0): c.x -= 1
	s.request(1, "build", ["bed", c, 0]); await frames(4); if w.fac.at(c) == null: var b: Factory.B = s.fac.add("bed", c, 0); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false)
	var at := Vector2(c) * 2.0 + Vector2.ONE; p.control = true; p.dead = false; p.weapon = 0; p.builder.build = ""
	var look := func() -> String:
		for i in 6: p.pos = w.terrain.at(at + Vector2(0, 2.2)); p.yaw = 0.0; p.pitch = -0.75; await get_tree().process_frame
		return p.target.get("text", "")
	var said: String = await look.call(); ok(said.begins_with("Make this bed yours"), "as ever: %s" % said)
	s.fac.load_made({glass = 1000, gear = 1000, plate = 1000})
	y.wait = 0.0; f.state(y.state()); ok(f.sleep, "the host says that one waits: %s" % y.state()); said = await look.call(); ok(said.begins_with("Sleep here"), "a dream waits: %s" % said)
	p.deeds.command("use"); await seconds(2.5); ok(y.phase == "told" and f.phase == "told", "and it is dreamed: %s, %s" % [y.phase, f.phase]); ok(f._dream != "", "by you"); said = await look.call(); ok(said.begins_with("Take up a calling"), "once, and the bed is yours now: %s" % said); leave(w)
## The market says who dreamed what, then which years these are, and marks the two goods. No bar grows past its end.
func test_market_years() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.fac.add("mast", Vector2i(60, 60), 0); var y: Part = s.parts.years; var f = w.feature("years"); y.goods = ["glass", "steel"]; y.signs = [0, 1]; y.who = "Dana"
	for phase in ["", "told", "fat", "lean"]:
		y.phase = phase; y.time_left = 500.0; w.st = s.views.slow_state(); f.state(y.state()); w.hud.open("market"); w.hud.pages.market.tab = 0; w.hud.rebuild(); await frames(40); ok(w.hud.win != null, "the market"); if w.hud.win == null: break
		var ls: Array = w.hud.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()); var all: Array = ls.map(func(l): return l.text); var head: String = {told = "Dana dreamed", fat = "Seven fat years", lean = "Seven lean years"}.get(phase, "")
		ok(all.any(func(t): return "Dana dreamed" in t) == (phase != "") and (head == "" or head in all), "%s: %s" % [phase, all.slice(0, 14)]); ok(all.any(func(t): return t.ends_with(" left")) == (phase in ["fat", "lean"]), "how long, once it began")
		var word: String = {fat = "plenty", lean = "famine"}.get(phase, ""); ok(all.count("plenty") + all.count("famine") == (2 if word else 0) and (word == "" or all.count(word) == 2), "%s: the goods are named only when it is so" % phase); if word: ok(all.find(Data.ITEMS.glass.name) < all.find(Data.ITEMS.plate.name) and all.find(Data.ITEMS.steel.name) < all.find(Data.ITEMS.raw_spice.name), "and stand on top")
		for l: Label in ls:
			if l.text not in [Data.ITEMS.glass.name, Data.ITEMS.steel.name, Data.ITEMS.plate.name]: continue
			var k: String = Data.ITEMS.find_key(Data.ITEMS.values().filter(func(d): return d.name == l.text)[0]); var row := l.get_parent(); ok("◎ %.2f" % s.market.price(k) in row.get_children().filter(func(q): return q is Label).map(func(q): return q.text), "%s %s sells for %.2f" % [phase, k, s.market.price(k)])
			ok(row.get_combined_minimum_size().x <= row.size.x + 0.5, "%s fits: %.0f of %.0f" % [l.text, row.get_combined_minimum_size().x, row.size.x]); for g: UI.Gauge in row.get_children().filter(func(q): return q is UI.Gauge): ok(g.size.x <= 90.0 * Data.CARAVAN.high + 0.5 and g.value <= 1.0, "%s %s: a bar of %.0f" % [phase, k, g.size.x])
		for k in Data.ITEMS: ok(is_equal_approx(w.season(k), s.market.season(k)), "%s %s: both say the same" % [phase, k]); ok(is_equal_approx(f.deep(k), y.deep(k)), "%s %s: and how much of it is wanted" % [phase, k])
		w.hud.close()
	# what the merchants could do is what the host lets them do, and time goes on between two words of the host
	y.phase = "fat"; f.state(y.state()); w.st = s.views.slow_state(); var c = w.feature("caravan"); ok(is_equal_approx(c.price("glass"), s.market.price("glass")) and is_equal_approx(c.worth("glass"), s.market.value("glass") * Data.YEARS.fat), "in fat years: %.2f" % c.worth("glass"))
	y.phase = "lean"; y.time_left = 500.0; y.thin = Data.YEARS.thin; f.state(y.state()); ok(f.deep("glass") == Data.YEARS.thin and f.deep("plate") == 1.0, "less of it is wanted"); ok(is_equal_approx(c.worth("glass"), s.market.value("glass")), "in lean years: %.2f" % c.worth("glass")); f.step(2.0); ok(is_equal_approx(f.left, 498.0), "%.1f s left" % f.left); f.state({}); ok(f.phase == "" and w.season("glass") == 1.0 and f.mark("glass") == "", "over"); leave(w)
## The day is as long in the sky as with the host.
func test_day_covenant() -> void:
	for k: float in [1.0, 3.0]:
		var w := world(); await frames(2); w.st.mods = {day = k}; w.sky.clock = 0.4; w.st.clock = 0.4; w._process(0.1); var step := 0.1 / 1440.0 / k; ok(absf((w.sky.clock - 0.4) / (step * exp(-0.06)) - 1.0) < 0.02, "%.0f times: %.4f of a second in its day" % [k, (w.sky.clock - 0.4) * 1440.0]); leave(w)
## What the build menu says of track under a covenant that makes it cheaper, and the card of the guide when a step is left out.
func test_words_covenant() -> void:
	ok(Data.about("track", "").begins_with("The price is for 2 tiles") and Data.about("track", "narrow").begins_with("The price is for 4 tiles") and Data.about("silo", "narrow") == Data.BUILDINGS.silo.desc, Data.about("track", "narrow"))
	var w := world(true); w.covenant = "narrow"; w.hud.open("build"); w.hud.pages.build.cat = Data.CATS.find("Logistics"); w.hud.rebuild(); await frames(40); ok(w.hud.win.find_children("*", "Button", true, false).any(func(b): return b.tooltip_text == Data.about("track", "narrow")), "in the menu"); w.hud.close(); w.covenant = ""
	var was: bool = Settings.v.guide; Settings.v.guide = true; w.hud._step = Data.step("raid"); w.hud._done_t = 0.0; w.obj = [Data.step("raid"), 0.0]; w.hud._card_now(); w.obj = [Data.step("auto"), 0.0]; w.hud._card_now(); ok(w.hud.obj_text.text == Pad.say(Data.OBJECTIVES[Data.step("raid")].text), "what was done is told, not what was left out: " + w.hud.obj_text.text); Settings.v.guide = was; leave(w)
## Microseconds, the best of many: the neighbours on this machine say nothing about it.
func _cheapest(q: Callable) -> float:
	var best := INF; for i in 25: var t := Time.get_ticks_usec(); q.call(); best = minf(best, Time.get_ticks_usec() - t)
	return best
## Thorns stand where the host says, over their streams whichever way these turn, and go with them. Yours goes at once, and comes back when the host never heard of your blow.
func test_thorns_seen() -> void:
	@warning_ignore("integer_division")
	var w := world(); await frames(2); var f = w.feature("land"); var at := Vector2i(150, 60); var ids := PackedInt32Array(); var none := PackedInt32Array(); for i in 40: ids.append((1 << 20) + i); w.placed([ids[i], "belt1", at + Vector2i(i % 20, i / 20 * 2), 0, 1.0, "", ""], false)
	var seen := func() -> Array: var k: Array = f._row.keys(); k.sort_custom(func(x, y): return f._row[x][0] < f._row[y][0]); return k   # in the order of their rows
	var right := func() -> bool: var k: Array = seen.call(); return f._mm.multimesh.visible_instance_count == k.size() and range(k.size()).all(func(i): return f._row[k[i]][0] == i and f._row[k[i]][1].is_equal_approx(f._place(k[i])))
	w.on_message("thorns", [ids, none]); await frames(2); ok(seen.call().size() == 40 and right.call(), "all of them: %d" % seen.call().size())
	var paces := func(id: int) -> Array: return [w.fac.pace(id), w.builds.belt_view.pace(id)]   # by the rules here, and as the view of the goods has it
	w.builds.snapshot(w.fac.nat.belt_bytes()); ok(paces.call(ids[8]) == [0.5, 0.5], "goods under one go at half pace: %s" % [paces.call(ids[8])])
	var had: Array = seen.call(); w.on_message("thorns", [none, PackedInt32Array([had[0]])]); await frames(2); ok(seen.call() == [had[39]] + had.slice(1, 39) and right.call(), "one goes, the last one takes its place and no other row changes")
	# its stream turns, another is laid over one, one is taken away
	var was: Transform3D = f._row[ids[5]][1]; w.on_message("bupd", [ids[5], 1, 1.0, "", "", 2, 0]); await frames(2); ok(not f._row[ids[5]][1].is_equal_approx(was) and right.call(), "it turns with its stream"); ok(paces.call(ids[5]) == [0.5, 0.5], "which stays as slow")
	w.placed([1 << 21, "belt2", w.fac.all[ids[6]].pos, 0, 1.0, "", ""], false); await frames(2); ok(not ids[6] in seen.call() and right.call(), "another stream in its place has none"); w.on_message("thorns", [PackedInt32Array([1 << 21]), PackedInt32Array([ids[6]])]); await frames(2); ok(1 << 21 in seen.call() and right.call(), "until one grows there"); w.builds.snapshot(w.fac.nat.belt_bytes()); ok(paces.call(1 << 21) == [0.5, 0.5] and paces.call(ids[6]) == [1.0, -1.0], "the slow one is the new one: %s, %s" % [paces.call(1 << 21), paces.call(ids[6])])
	w.gone(ids[7], false); await frames(2); ok(not ids[7] in seen.call() and right.call(), "nor has one that is gone")
	# a blow. The host refuses all of them without a word, as it does with the dead
	Net.sim.players[1].dead = 1e9; var a := w.terrain.at(w.fac.all[ids[30]].center() + Vector2(0, 1.2)); var many: int = seen.call().size()
	f.blow(a + Vector3(0, 0, 0.5), Vector3(0, 0, 1), 1); ok(seen.call().size() == many, "nothing behind you"); f.blow(a, Vector3(0, 0, -1), 1); await frames(1); ok(not ids[30] in seen.call() and not f.stands(ids[30]) and seen.call().size() == many - 1 and right.call(), "the one before you, at once"); ok(paces.call(ids[30]) == [0.5, 0.5], "goods wait for the host's word")
	f.blow(a, Vector3(0, 0, -1), 1); await frames(1); ok(seen.call().size() == many - 2, "then the next one beside it"); f.blow(a, Vector3(0, 0, -1), 3); await frames(1); ok(seen.call().size() == many - 3, "and what is left in reach: %d" % (many - seen.call().size()))
	w.on_message("thorns", [none, PackedInt32Array([ids[30]])]); ok(paces.call(ids[30]) == [1.0, 1.0], "then they rush on: %s" % [paces.call(ids[30])]); f.step(f.TRUST - 0.5); ok(seen.call().size() == many - 3, "it stays away while the host may be on its way"); f.step(1.0); ok(seen.call().size() == many - 1 and not ids[30] in seen.call() and right.call(), "refused: the others stand again, the one he cleared does not")
	# as many as are ever shown, and more: a stroke and a change cost no more than with a few
	@warning_ignore("integer_division")
	var row := PackedInt32Array(); for i in 560: row.append((1 << 22) + i); w.placed([row[i], "belt1", Vector2i(-260 + i % 100, 150 + i / 100 * 2), 0, 1.0, "", ""], false)
	var hit := func() -> void: f.blow(a + Vector3(0, 0, 60), Vector3(0, 0, -1), 1)
	var pick := []; var turn := func() -> void: var one := PackedInt32Array([pick.pop_back()]); w.on_message("thorns", [none, one]); f.step(0.001); w.on_message("thorns", [one, none]); f.step(0.001)
	pick.assign(seen.call()); var few := [_cheapest(hit), _cheapest(turn)]; w.on_message("thorns", [row, none]); await frames(2); ok(seen.call().size() == f.MOST and right.call(), "%d of %d are shown" % [seen.call().size(), f.thorns.size()]); pick.assign(seen.call()); var lots := [_cheapest(hit), _cheapest(turn)]
	print("  a stroke ", few[0], " us, among 512 thorns ", lots[0], ", a change ", few[1], ", ", lots[1]); ok(lots[0] < few[0] * 3.0 + 40.0, "a stroke among them: %.0f us, %.0f before" % [lots[0], few[0]]); ok(lots[1] < few[1] * 3.0 + 60.0, "a change: %.0f us, %.0f before" % [lots[1], few[1]])
	w.on_message("thorns", [none, PackedInt32Array(seen.call().slice(0, 20))]); await frames(2); ok(seen.call().size() == f.MOST and right.call(), "where some go, those that waited come: %d" % seen.call().size())
	f.hello({thorns = PackedInt32Array([ids[2], 77])}); await frames(2); ok(seen.call() == [ids[2]] and right.call(), "greeted anew: %s" % [seen.call()]); ok(w.fac.hindered.keys() == [ids[2]] and paces.call(ids[2]) == [0.5, 0.5] and paces.call(ids[8]) == [1.0, 1.0], "and nothing else is slow"); leave(w)
## Whoever stands on a thorn cuts it with a real blow, though the lunge and the stream carry them past its middle before the blade lands.
func test_thorn_underfoot() -> void:
	var w := world(); await frames(4); var s: Sim = Net.sim; var l: Land = s.parts.land; var f = w.feature("land"); var p := w.player; var mid: Factory.B
	for i in 9: var b := s.fac.add("belt1", Vector2i(-10, 10 + i), 0); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); if i == 4: mid = b
	await frames(4); var c := mid.center(); p.control = true; p.weapon = 1
	for heavy: bool in [false, true]: for look: float in [0.0, PI * 0.5, PI]: for past: float in [0.0, 0.4, 0.9]:
		l._thorn(mid.id); w.on_message("thorns", [PackedInt32Array([mid.id]), PackedInt32Array()]); p.pos = w.terrain.at(c + Vector2(-sin(look), -cos(look)) * past); p.vel = Vector3.ZERO; p.act = 0; p.yaw = look; p.body_yaw = look; p.grounded = true
		await frames(2); p.blade.attack(heavy); var t := now(); while f.stands(mid.id) and now() - t < 1500: await frames(1)
		ok(not f.stands(mid.id), "%s blow, looking %.1f, %.1f m past its middle" % ["a slow" if heavy else "a quick", look, past]); await frames(3); ok(not l.thorns.has(mid.id), "and the host knows"); l.clear([mid.id]); w.on_message("thorns", [PackedInt32Array(), PackedInt32Array([mid.id])])
	leave(w)
## A fast stream carries whoever stands on it metres on before the blade lands: what stood before them when they swung goes all the same.
func test_thorn_carried() -> void:
	var w := world(); await frames(4); var s: Sim = Net.sim; var l: Land = s.parts.land; var f = w.feature("land"); var p := w.player; var mid: Factory.B
	for i in 9: var b := s.fac.add("belt2", Vector2i(-10, 10 + i), 1); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); if i == 2: mid = b
	await frames(4); var c := mid.center(); p.control = true; p.weapon = 1; var far := 0.0
	for heavy: bool in [false, true]: for from: float in [1.2, 1.8, 2.4]:
		l._thorn(mid.id); w.on_message("thorns", [PackedInt32Array([mid.id]), PackedInt32Array()]); p.pos = w.terrain.at(c + Vector2(0, from)); p.vel = Vector3.ZERO; p.act = 0; p.yaw = 0.0; p.body_yaw = 0.0; p.grounded = true; p.blade.attack(heavy)
		while p.blade.due >= 0.0: await frames(1)
		far = maxf(far, p.p2().distance_to(c)); await frames(3); ok(not f.stands(mid.id) and not l.thorns.has(mid.id), "%s blow from %.1f m, landed at %.1f m" % ["a slow" if heavy else "a quick", from, p.p2().distance_to(c)]); l.clear([mid.id])
	ok(far > Data.LAND.thorn.reach, "it did carry them out of reach: %.1f m" % far); leave(w)
## A thorn on a stream that lies hidden under another, as in worlds of older versions, and one the host knows nothing of: whatever is seen can be cut, and stays away.
func test_thorn_hidden() -> void:
	var w := world(); await frames(4); var s: Sim = Net.sim; var l: Land = s.parts.land; var f = w.feature("land"); var p := w.player; var at := Vector2i(-10, 14); var none := PackedInt32Array(); p.control = true; p.weapon = 1
	var lay := func(type: String) -> Factory.B: var b := s.fac.add(type, at, 0); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); return b
	var swing := func() -> void: p.pos = w.terrain.at(Vector2(at) * 2.0 + Vector2(1.0, 2.4)); p.vel = Vector3.ZERO; p.act = 0; p.yaw = 0.0; p.body_yaw = 0.0; p.grounded = true; await frames(2); p.blade.attack(false); await seconds(0.8)
	var low: Factory.B = lay.call("belt1"); var over: Factory.B = lay.call("crate"); ok(s.fac.all.has(low.id) and s.fac.at(at) == over, "a stream under a crate"); s.construction.destroy(over, false); await frames(2); var top: Factory.B = lay.call("belt1"); await frames(2)
	ok(s.fac.at(at) == top and w.fac.at(at).id == top.id and w.fac.all.has(low.id), "and then under another stream"); l._thorn(low.id); w.on_message("thorns", [PackedInt32Array([low.id]), none]); await frames(2); ok(f._row.has(low.id), "its thorn is seen")
	await swing.call(); ok(not f._row.has(low.id) and not l.thorns.has(low.id), "one blow clears it"); await seconds(f.TRUST + 0.5); ok(f._row.is_empty(), "for good")
	w.on_message("thorns", [PackedInt32Array([top.id]), none]); await swing.call(); ok(f._row.is_empty(), "one that only you see"); await seconds(f.TRUST + 0.5); ok(f._row.is_empty() and not f.thorns.has(top.id), "does not come back either")
	s.fac.load_from([]); ok(not s.fac.all.has(low.id) and s.fac.all.has(top.id) and s.fac.at(at) == top, "a world that is opened has no hidden streams")
	leave(w)
## In a lake one dives: what is said about it, what is drawn of you there, and where you are put when you fall or get out of a seat over it.
## A place on a bank from which one looks over a river, its yaw, and the road there.
func _bank(w: World) -> Array:
	for i in 20000:
		var q := Vector2.from_angle(i * 2.39996) * (60.0 + sqrt(i) * 5.0); var yaw := i * 0.7; var l := Wonders.crossing(w.terrain, q, yaw); if not l or l[0].distance_to(l[1]) > 45.0: continue
		var m: Vector2 = (l[0] + l[1]) * 0.5; if w.garden.level - w.terrain.height(m.x, m.y) > 2.5: return [q, yaw, l]
	return []
func test_wonders_road() -> void:
	var w := world(true); var s: Sim = Net.sim; s.worm_cd = 1e9; await frames(3); var p := w.player; var f = w.feature("wonders"); var part: Wonders = s.parts.wonders; var k := _bank(w); ok(not k.is_empty(), "a river"); if not k: leave(w); return
	p.control = true; p.dead = false; p.vel = Vector3.ZERO; p.pos = w.terrain.at(k[0]); p.yaw = k[1]; s.players[1].pos = p.pos; await frames(2); ok(f.aim(p.pos, p.fwd()).is_empty(), "nothing waits, nothing is offered on the bank")
	part.ready.waters = true; f.state(part.state()); await seconds(0.4); ok(f.aim(p.pos, p.fwd()).get("text", "") == "Part the waters", "it says so on the bank"); p.yaw += PI; await seconds(0.4); ok(f.aim(p.pos, p.fwd()).is_empty(), "not with your back to it"); p.yaw = k[1]
	var m: Vector2 = (k[2][0] + k[2][1]) * 0.5; var bed := w.terrain.at(m); var eye := bed + Vector3.UP; var plane: Mesh = w.garden.water.mesh; ok(w.depths.covers(eye) and p.swim.water(bed) == w.garden.level, "deep water before")
	s.players[1].pos = p.pos; f.summon("waters"); await seconds(2.5); ok(part.on.has("waters") and f.on_.has("waters") and f.view.open == Data.WONDERS.waters.wide and w.dry(bed), "it is open: %s" % f.view.open); ok(not w.depths.covers(eye) and p.swim.water(bed) == -INF and w.garden.water.mesh != plane, "no water there, and a hole in the river")
	var side: Vector2 = (k[2][1] - k[2][0]).normalized().orthogonal() * 6.0; ok(w.depths.covers(w.terrain.at(m + side) + Vector3.UP * 0.3) and p.swim.water(w.terrain.at(m + side)) == w.garden.level, "beside it stands the river")
	p.pos = bed; p.vel = Vector3.ZERO; await seconds(1.0); ok(not p.swims and p.grounded and absf(p.pos.y - w.terrain.height(p.pos.x, p.pos.z)) < 0.1 and p.p2().distance_to(m) < 0.2, "dry feet on the bed, and no current"); ok(w.pool.deep(p.pos) == 0.0, "the living water knows"); ok(s.tide(m) == -INF, "and the host")
	ok(f._plates.waters[0].visible and f._plates.waters[1].text.begins_with("0:"), "how long it lasts: %s" % f._plates.waters[1].text); ok(not f.view.heard(p.pos).is_empty(), "it is heard")
	part.on.waters.t = 0.2; await seconds(4.0); ok(f.view.open == 0.0 and w.road.is_empty() and w.garden.water.mesh == plane and w.garden.water.position.x == 0.0 and w.depths.roof.mesh != w.garden.water.mesh and not f._plates.waters[0].visible, "all as it was"); ok(p.swims and w.garden.level - p.pos.y < 2.0, "and you swim: %.2f" % (w.garden.level - p.pos.y)); leave(w)
func test_wonders_called() -> void:
	var w := world(true); var s: Sim = Net.sim; s.worm_cd = 1e9; await frames(3); var p := w.player; var f = w.feature("wonders"); var part: Wonders = s.parts.wonders; p.control = true; p.dead = false; p.grounded = true
	var altar := Vector2i(9999, 0); for i in 900: var q := Vector2i(Vector2.from_angle(i * 2.4) * (6.0 + i * 0.05)); if s.fac.can_place("altar", q, 0) == "": altar = q; break
	s.request(1, "build", ["altar", altar, 0]); await frames(2); var b: Factory.B = w.fac.at(altar); ok(b != null and b.type == "altar", "an altar"); ok(f.page() == ["wonders", "Signs and wonders"], "in the pause menu")
	var buttons := func(t: String) -> Array: return w.hud.win.find_children("*", "Button", true, false).filter(func(x): return x.text == t)
	p.pos = w.terrain.at(b.center() + Vector2(60, 0)); w.hud.open_station(b); await frames(3); ok(w.hud.tab == "wonders" and buttons.call("Offer").size() == 4 and buttons.call("Offer").all(func(x): return x.disabled), "far from it none can be offered for"); w.hud.close()
	p.pos = w.terrain.at(b.center() + Vector2(0, 3.0)); s.players[1].pos = p.pos; w.hud.open_station(b); await seconds(0.5); ok(buttons.call("Offer").all(func(x): return not x.disabled), "at the altar all can"); var had: int = s.storage.glass; buttons.call("Offer")[2].pressed.emit(); await seconds(0.8)
	ok(part.ready.has("rock") and "rock" in f.ready_ and s.storage.glass < had, "offered for the rock"); ok(buttons.call("Call it").size() == 1 and buttons.call("Offer").size() == 3, "and it waits"); w.hud.close()
	# as a guest: it is there at once, a no takes it back
	var at := Vector2.INF; for i in 5000: var q := Vector2.from_angle(i * 2.4) * (150.0 + sqrt(i) * 4.0); if Wonders.site(s.fac, s.terrain, q, 0.3).is_finite(): at = q; break
	p.pos = w.terrain.at(at); p.yaw = 0.3; var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; f.summon("rock"); ok(f.on_.has("rock") and not "rock" in f.ready_ and "rock" in f.spent, "at once"); f.state(part.state()); ok(f.on_.has("rock"), "the host's older word does not take it away"); f.view.step(0.1); ok(f.view.rock.visible and w.statics.any(func(q): return q[0] == "horeb"), "there it rises")
	f.on("wonder_no", "rock"); f.view.step(0.1); ok(not f.on_.has("rock") and "rock" in f.ready_ and not f.view.rock.visible and not w.statics.any(func(q): return q[0] == "horeb"), "the host said no"); f.summon("rock"); f.step(f.HOLD + 0.1); f.state(part.state()); ok(not f.on_.has("rock") and "rock" in f.ready_, "or never heard of it"); f.view.step(0.1); Net.sim = s; Net.multiplayer.multiplayer_peer = line
	s.players[1].pos = p.pos; f.summon("rock"); await seconds(2.0); ok(part.on.has("rock") and f.view._rose == 1.0, "it stands"); var o: Vector2 = part.on.rock.at; ok(f.round(o, 0.3).distance_to(o) > 1.0 or f.round(o + Vector2(0.1, 0), 0.3).distance_to(o) > 1.0, "nobody walks through it"); ok(w.fac.kept(o), "nor builds on it"); p.pos = w.terrain.at(o + Vector2(60, 0)); ok(f.marks().size() == 1, "marked from afar")
	# the cloud goes with you, and away
	part.ready.cloud = true; f.state(part.state()); s.players[1].pos = p.pos; f.summon("cloud"); await seconds(4.0); ok(f.view.cloud.visible and Vector2(f.view.cloud.position.x, f.view.cloud.position.z).distance_to(p.p2()) < 2.0, "over your head"); p.pos = w.terrain.at(p.p2() + Vector2(30, 0)); s.players[1].pos = p.pos; await seconds(6.0); ok(Vector2(f.view.cloud.position.x, f.view.cloud.position.z).distance_to(p.p2()) < 4.0, "it comes after you: %.1f" % Vector2(f.view.cloud.position.x, f.view.cloud.position.z).distance_to(p.p2()))
	part.on.cloud.t = 0.1; await seconds(6.0); ok(not f.view.cloud.visible, "and it is gone"); leave(w)

# ---------------------------------------------------------------- the multitude
## What they see somebody do, and which of their movements that is.
func test_crowd_acts() -> void:
	var f = load("res://scripts/client/features/multitude.gd"); var tools := 32
	for q in [[Figures.IDLE, 0.0, 0.0, 0], [Figures.IDLE, 0.2, 0.0, 0], [Figures.IDLE, 0.4, 0.0, 1], [Figures.IDLE, 3.3, 0.0, 1], [Figures.IDLE, 3.5, 0.0, 2], [Figures.IDLE + tools, 3.5, 0.0, 2], [Figures.KNEEL, 0.0, 0.0, 5], [Figures.KNEEL + tools, 0.0, 0.4, 5], [Figures.FLOAT, 1.0, 2.0, 6],
			[Figures.FALL, 0.0, 0.0, 7], [Figures.IDLE, 4.0, 0.24, 2], [Figures.IDLE, 4.0, 0.25, 7], [Figures.SNEAK, 2.0, 0.0, 8], [Figures.SNEAK, 0.0, 0.0, 8], [Figures.SNEAK, 2.0, 0.6, 7], [Figures.SMITE, 0.0, 0.0, 9], [Figures.SMITE + 6 * tools, 0.0, 0.5, 9], [Figures.BLOCK + Figures.JAWBONE * tools, 0.0, 0.0, 9], [Figures.BLOCK + tools, 0.0, 0.0, 0], [Figures.BLOCK, 2.0, 0.0, 1],
			[Figures.LIGHT, 0.0, 0.0, 0], [Figures.POUND, 0.0, 0.0, 0], [Figures.VAULT, 6.0, 0.8, 7], [Figures.HANG + 7 * tools, 14.0, 3.0, 9], [Figures.SLIDE + tools, 9.0, 0.0, 2], [Figures.SLIDE, 0.0, 0.0, 0], [Figures.WALL_L, 9.0, 3.0, 2], [Figures.WALL_R, 3.0, 3.0, 1], [Figures.DODGE, 9.0, 0.0, 2], [Figures.DODGE, 13.0, 2.0, 7]]: ok(f.act_of(q[0], q[1], q[2]) == q[3], "pose %d at %.1f m/s, %.2f m up is %d, not %d" % [q[0], q[1], q[2], q[3], f.act_of(q[0], q[1], q[2])])
	ok(Figures.JAWBONE == 6, "the jawbone is the sixth tool")
## Whoever joined over a bad line heard the time late. What the host says twice a second puts it right.
func test_multitude_clock() -> void:
	var w := world(true); var f: Feature = w.feature("multitude"); var s: Sim = Net.sim; f.hello({m = [0, PackedVector2Array(), 0, PackedInt32Array(), 0.0, 100.0, false, PackedInt32Array(), 0.0, false]}); f._now = 100.0
	for i in 4: w.st.time = 103.0 + i * 0.5; w._tell_features(); f.step(0.5)
	ok(absf(f._now - w.st.time - 0.5) < 0.6, "three seconds behind the host: %.2f, host %.2f" % [f._now, w.st.time]); var was: float = f._now; w.st.time = was - 0.3; w._tell_features(); ok(f._now == was, "a little late is only the line: %.2f" % f._now); w.st.time = was + 0.4; w._tell_features(); ok(f._now == was + 0.4, "no line brings a time that has not been yet: %.2f, not %.2f" % [f._now, was + 0.4]); w.st.time = was - 4.0; w._tell_features(); ok(f._now == was - 4.0, "ahead is as wrong: %.2f" % f._now); ok(s != null, "a host"); leave(w)
## Those of a new shrine know from the first picture on what stands there, or for seconds they would walk elsewhere than where others see them who heard of it a little sooner.
func test_multitude_new() -> void:
	var w := world(true); var s: Sim = Net.sim; var f: Feature = w.feature("multitude"); Stage.shrines(s, 5, Vector2i(0, 40), 6.0); s.parts.land.fix(1.0); s.parts.multitude._gather(); w.player.control = false; for b: Factory.B in s.fac.all.values(): if not w.fac.all.has(b.id): w.on_message("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""])
	var g: Feature = load(World.FEATURES.multitude).new(); g.w = w; w.add_child(g); var worst := 0.0; var walk := 0
	for k in 12:
		var m: Array = s.parts.multitude._multi(); m[5] = 100.0 + k * 37.0; w.st.time = m[5]; for q in [f, g]: var none := m.duplicate(); none[0] = 0; none[1] = PackedVector2Array(); q._take(none); q._now = m[5]; q.step(0.1)
		for i in 40: f.step(0.1); g.step(0.1)   # those of before have faded
		m[5] += 4.0 + 2 * 0.1; w.st.time = m[5]; g.hello({m = m}); f.on("multi", m); f._now = g._now
		for i in 20: f.step(0.1); g.step(0.1)
		for i in 50: worst = maxf(worst, f.crowd.place(i).distance_to(g.crowd.place(i))); walk += int(f.crowd.act_of(i) == 1)
	ok(walk > 20, "%d were on their way" % walk); ok(worst < 0.05, "at worst %.2f m apart two seconds later" % worst); leave(w)
## In the darkness nobody of them stirs or sings, their time stands still, and afterwards it goes on from there and not from where the host's is.
func test_multitude_dark() -> void:
	var w := world(true); var f: Feature = w.feature("multitude"); var c: NativeCrowd = f.crowd; w.player.control = false; w.sky.clock = 0.8; w.sky.storm = 0.0
	var m := func(t: float, behind: float, dark: bool) -> Array: return [30, PackedVector2Array([Vector2(0, 90), Vector2(30, 90), Vector2(60, 90)]), 0, PackedInt32Array(), 0.0, t, false, PackedInt32Array(), behind, dark]
	w.st.time = 100.0; f.hello({m = m.call(100.0, 0.0, false)}); for i in 300: f.step(0.1)
	ok(c.choir().w == 30.0, "they sing: %s" % c.choir()); w.st.time = 130.3; w.on_message("multi", m.call(130.3, 0.0, true)); f.step(0.1); var had := range(30).map(func(i): return c.place(i)); ok(absf(f._now - 130.3) < 0.01 and c.choir().w == 0.0, "all at once silent: %s, %.2f" % [c.choir(), f._now])
	for i in 100: w.st.time += 0.1; f.step(0.1); w._tell_features()
	ok(range(30).all(func(i): return c.place(i) == had[i]) and absf(f._now - 130.3) < 0.01 and f.heard_at()[0][1] == 0.0, "nobody moves: %.2f" % f._now); w.st.time += 0.1; w.on_message("multi", m.call(w.st.time, w.st.time - 130.3, false)); w._tell_features(); ok(absf(f._now - 130.3) < 0.01, "their time goes on from there: %.2f" % f._now)
	for i in 100: w.st.time += 0.1; f.step(0.1); w._tell_features()
	ok(absf(f._now - 140.3) < 0.1 and c.choir().w == 30.0, "%.2f, and they sing again: %s" % [f._now, c.choir()]); leave(w)
## Loops of a world end with it, also where nothing calls `Sfx.scene` any more.
func test_loops_end() -> void:
	var w := world(true); var p := AudioStreamPlayer3D.new(); var g := AudioStreamGenerator.new(); p.stream = g; Sfx.add_child(p); Sfx.loops.choir = p; p.play(); ok(p.playing, "they sing"); leave(w); ok(not p.playing, "and stop with the world"); Sfx.loops.erase("choir"); p.queue_free()
## In the flood they don't sing, and they hear how high the water stands.
func test_multitude_flood() -> void:
	var w := world(true); var s: Sim = Net.sim; var f: Feature = w.feature("multitude"); Stage.shrines(s, 3, Vector2i(0, 40)); s.parts.land.fix(1.0); s.parts.multitude._gather(); w.on_message("multi", s.parts.multitude._multi()); w.player.control = false; w.sky.clock = 0.8; w.sky.storm = 0.0
	var sings := func() -> bool: return range(f.crowd.count()).any(func(i): return f.crowd.act_of(i) == 10)
	for i in 300: f.step(0.1)
	ok(sings.call(), "at dusk they sing"); w.feature("flood").state({phase = Flood.RAIN, t = 100.0}); ok(is_equal_approx(w.fac.water, Data.flood_level(100.0, w.terrain.level)), "the water here: %.2f" % w.fac.water)
	for i in 20: f.step(0.1)
	ok(f.crowd.count() == 30 and not sings.call(), "nobody sings in the rain"); w.feature("flood").state({phase = Flood.DARK, t = 1.0}); for i in 20: f.step(0.1)
	ok(w.fac.water == 84.0 and not f._mms.any(func(m): return m.visible), "nor is anybody seen when all is under water"); w.feature("flood").state({}); ok(w.fac.water == -INF, "and dry again"); leave(w)

## Whoever joins while they walk up from the water sees them where everybody else does. One cannot feed them then.
func test_multitude_flood_late() -> void:
	var w := world(true); var s: Sim = Net.sim; var f: Feature = w.feature("multitude"); Stage.shrines(s, 3, Vector2i(0, 40)); s.parts.land.fix(1.0); s.parts.multitude._gather(); w.player.control = false; w.on_message("multi", s.parts.multitude._multi()); var flood: Feature = w.feature("flood"); var low := INF; var high := -INF
	for q in f.shrines: var h := w.terrain.height(q.x, q.y); low = minf(low, h); high = maxf(high, h)
	var t := 0.0; while Data.flood_level(t, w.terrain.level) < low - 1.0: t += 1.0
	var late: Array = []; var worst := 0.0; var walk := 0; t = maxf(0.0, t - 20.0); var from: float = w.st.time - t
	for k in 1200:
		if k % 5 == 0:
			w.st.time = from + t; flood.state({phase = Flood.RAIN, t = t}); f.state({}); for g in late: g.state({})
		if k in [230, 330, 500]: var g: Feature = load(World.FEATURES.multitude).new(); g.w = w; w.add_child(g); var m: Array = s.parts.multitude._multi(); m[5] = w.st.time; g.hello({m = m}); g.state({}); g._now = f._now; late.append(g)
		t += 0.1; f.step(0.1); walk += range(30).filter(func(i): return f.crowd.act_of(i) == 1).size()
		for g in late: g.step(0.1); for i in 30: worst = maxf(worst, g.crowd.place(i).distance_to(f.crowd.place(i)))
	ok(walk > 0 and late.size() == 3, "they went up"); ok(worst < 3.0, "at worst %.1f m from where the others see them" % worst); leave(w)

func test_multitude_seen() -> void:
	var was: int = Settings.v.pilgrims; Settings.v.pilgrims = 3; var far: float = Settings.v.shadow_dist; Settings.v.shadow_dist = 260.0; var w := world(true); var s: Sim = Net.sim; var f: Feature = w.feature("multitude"); var c: NativeCrowd = f.crowd; ok(not f._mms.any(func(m): return m.visible) and c.count() == 0 and f.heard_at()[0][0] == Vector3.INF, "nobody without shrines")
	s.raid_t = 1e9; s.parts.strongholds.tick(0.0)   # nobody holds the ground they stand on
	Stage.shrines(s, 6, Vector2i(0, 40)); s.parts.land.fix(1.0); s.parts.multitude._gather(); for b: Factory.B in s.fac.all.values(): if b.type == "shrine" and not w.fac.all.has(b.id): w.on_message("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""])
	var told: Array = s.parts.multitude._multi(); w.on_message("multi", told); w.player.control = false; w.sky.clock = 0.4; f.step(0.1); ok(c.count() == 60 and f._mms[2].visible and f._mms[2].multimesh.visible_instance_count == 60, "sixty at six shrines, and their shadows: %d" % c.count()); for i in 8: f.step(0.1)
	ok(f._solid.size() >= 6 and f._todo.is_empty(), "they know what stands there: %d" % f._solid.size()); ok(not f._look(), "and do not look again before something is built")
	var one: Factory.B = s.fac.of("shrine")[0]; var near := Factory.B.new(); near.pos = one.pos + Vector2i(6, 0); near.def = Data.BUILDINGS.crate; w.builds.changed.emit(near, true); var by := range(6).filter(func(i): var d: Vector2i = Factory.tile(Vector3(f.shrines[i].x, 0, f.shrines[i].y)) - near.pos; return maxi(absi(d.x), absi(d.y)) <= 10).size(); ok(by > 1 and by < 6 and f._todo.size() == by, "%d look where something is built among them: %d" % [by, f._todo.size()]); while f._look(): pass
	near.pos = one.pos + Vector2i(400, 0); w.builds.changed.emit(near, true); ok(f._todo.is_empty() and not f._look(), "none of them far away"); near.pos = one.pos - Vector2i(Data.BUILDINGS.crate.size + 9, 0); w.builds.changed.emit(near, true); ok(f._todo.size() >= 1 and f._todo.size() < 6, "only the nearest at the edge: %d" % f._todo.size()); while f._look(): pass
	# fewer by the setting
	Settings.v.pilgrims = 0; f.step(0.1); ok(c.count() == 0 and f._mms[2].visible, "0 pilgrims, and they do not go in one picture: %d" % c.count()); for i in 9: f.step(0.1)
	ok(not f._mms.any(func(m): return m.visible), "but soon"); Settings.v.pilgrims = 1; f.step(0.1); ok(c.count() == 60, "60 at most"); Settings.v.pilgrims = 3
	# the feed
	var b: Factory.B = s.fac.of("shrine")[0]; var p := w.player; p.control = true; p.pos = w.terrain.at(b.center() + Vector2(0, 6.0)); var at := func() -> Dictionary: return f.aim(p.pos + Vector3.UP * 1.6, Vector3(0, 0, -1))
	s.storage.canned = 15; w.st.storage.canned = 15; w.st.credits = s.credits; var t: Dictionary = at.call(); ok(t.get("use") == "feed" and t.what == b.id and t.cost == {canned = 10}, "ten pots: %s" % t)
	ok(f.aim(p.pos, Vector3(0, 0, 1)).is_empty(), "nothing behind you"); var seen: PackedVector2Array = f.shrines; f.shrines = PackedVector2Array([Vector2(9, 9)]); ok(at.call().is_empty(), "nor where nobody lives"); f.shrines = seen; p.pos.z += 3.0; ok(at.call().is_empty(), "nor from 7 m"); p.pos.z -= 3.0
	told[7] = PackedInt32Array([b.id]); w.on_message("multi", told); ok(at.call().is_empty() and w.feature("land").word(b) == "10 of 10 pilgrims", "whoever has eaten needs nothing, and one reads how many they are"); w.fac.water = 0.0; told[7] = PackedInt32Array(); w.on_message("multi", told); ok(at.call().is_empty(), "nor does anybody in the flood"); w.fac.water = -INF; told[7] = PackedInt32Array(); w.on_message("multi", told); ok(at.call().get("use") == "feed", "until they are hungry")
	Net.sim = null; ok(f.use(t) and w.st.storage.canned == 5, "a guest sees them gone at once: %s" % w.st.storage.canned); f.use(t); ok(w.st.storage.canned == 5, "not what is not there"); ok(at.call().is_empty(), "nor does it ask again at once"); f.step(4.0); ok(at.call().get("use") == "feed", "but when the host did not hear of it"); Net.sim = s; ok(not f.use({use = "mount"}), "nothing else is theirs")
	# at dusk
	w.sky.clock = 0.8; w.sky.dark = 0.8; w.sky.storm = 0.0; for i in 400: f.step(0.1)
	ok(c.choir().w > 40.0, "they sing: %s" % c.choir()); ok(f._lamps.filter(func(l): return l.visible and l.light_energy > 0.3).size() == 4, "four lights stand by them: %s" % [f._lamps.map(func(l): return l.light_energy)]); var h: Array = f.heard_at(); ok(h[0][1] > 0.0 and h[0][0].distance_to(w.cam_pos()) < 110.0, "and one hears it: %s" % [h])
	var lit := func() -> Array: return f._lamps.map(func(l): return l.light_energy)
	var had: Array = lit.call(); f.alarm = true; c.alarm(true); f.step(0.5); var left: Array = lit.call(); ok(had.max() > 0.8 and range(4).all(func(i): return absf(left[i] - maxf(0.0, had[i] - 0.4)) < 0.001), "a light goes out in its own time, however long a picture is: %s, %s" % [had, left]); for i in 300: f.step(0.1)
	ok(c.choir().w == 0.0 and f.heard_at()[0][1] == 0.0 and not f._lamps.any(func(l): return l.visible), "not in danger"); f.alarm = false; c.alarm(false); w.sky.clock = 0.4
	# rays, and games
	var q := c.place(0); ok(f.bodies(q).size() > 0 and f.bodies(q + Vector3(5000, 0, 0)).is_empty(), "rays meet those who are near"); var g: Feature = w.feature("games"); g.now = {id = "hide", phase = "run", left = 60.0, spot = Vector2(q.x, q.z), seeker = 1, who = {}}; for i in 12: f.step(0.1)
	ok(f.bodies(q).is_empty() and c.around(q, 40.0).w == 0.0, "nobody stands where people hide"); g.now = {}; for i in 12: f.step(0.1)
	ok(f.bodies(q).size() > 0, "they come back"); g.now = {id = "race", phase = "run", left = 60.0, spot = Vector2.ZERO, seeker = 0, who = {}}; f.step(0.1); ok(f._race.size() > 60, "the way of a race is free"); g.now = {}; f.step(0.1); ok(f._race.is_empty(), "until it is over"); Settings.v.pilgrims = was; Settings.v.shadow_dist = far; leave(w)

# ---------------------------------------------------------------- the temple of Solomon
## A world in which it stands so far, with everything of it there.
func temple_(stage: int, of := 0.0, rot := 2) -> World:
	var w := world(true); w.player.control = false; await frames(2); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; s.rules.plagues = false; var b := Stage.temple(s, stage, of, Vector2i(30, 30), rot); ok(b != null, "there is room for it"); if b == null: return w
	w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); w.stat(2); w.feature("temple").hello(s.parts.temple.state()); await frames(2); return w
func test_temple_rises() -> void:
	var w: World = await temple_(0); var s: Sim = Net.sim; var f := w.feature("temple"); var p := w.player; var t: Temple = s.parts.temple; var b: Factory.B = f.site(); var told := func() -> void: f.state(t.state())
	var till := func(q: Callable, limit := 12.0) -> bool:
		var e := now() + int(limit * 1000.0); while now() < e and not q.call(): await frames(1)
		return q.call()
	ok(b != null and b.data.get("firm", false) and f.visible and f._up.is_empty() and not f._works.visible and not f._rise.visible, "a bare site, firm at once"); ok(not b.data.stays and not b.data.begun and w.fac.held(b) == "" and Factory.turns(b), "that can go and turn"); ok(f.bodies().is_empty(), "nothing for the rays")
	for count in f._tri: ok(not f._tri[count].is_empty() and load(Models.path(count)).instantiate().has_meta("firm"), "%s brings what is firm of it, see tools/solid_import.gd" % count)
	for i in range(1, 8): for count in ["temple%d", "temple_works%d"]: var q: Node = load(Models.path(count % i)).instantiate(); ok(q.has_meta("firm"), count % i); q.free()
	# half of the goods: walls as high as that, firm in steps, and not a floor of the finished thing
	var c := Data.temple_cost(0, s.crew); for k in c: t.have[k] = int(c[k] * 0.6)
	t._look(); told.call(); ok(b.data.begun and not b.data.stays and not Factory.turns(b), "begun: it keeps its place"); await frames(2); ok(f._works.visible and f._shown < 0.1, "scaffolding at once, walls slowly"); var was: float = f._shown; ok(await till.call(func(): return absf(f._shown - 0.6 * f.OPEN) < 0.01), "up to where the goods are: %.2f" % f._shown); ok(was < f._shown, "they rose")
	ok(await till.call(func(): return f._firm == [0, 2, true]), "firm so far: %s" % [f._firm]); var top := -INF; var o: Vector3 = b.data.xf.origin; for x in range(-14, 15): for z in range(-14, 15): var g: float = w.solid.ground(o + Vector3(x, 90, z), 0.0).x; if g < o.y + f._high(0.5) + 0.02: top = maxf(top, g)
	ok(absf(top - o.y - f._high(0.5)) < 0.05, "as high as half of it: %.2f of %.2f" % [top - o.y, f._high(0.5)]); ok(f.bodies().size() == 1, "rays see the scaffolding")
	# somebody stands on the site as the floor comes
	var in_: Vector3 = b.data.xf * Vector3(0, 0, 4); ok(f.word(b) == "%s  %d%%" % [Data.TEMPLE.stages[0].name, floori(f.share() * 100.0)], f.word(b)); put_(w, in_); p.pos.y = w.solid.ground(in_ + Vector3.UP * 9.0, 0.0).x; p.grounded = true; p.feet.loose = 0
	t.next = "feet"; for k in c: t.have[k] = c[k]
	t._look(); ok(t.stage == 1, "it stands"); ok(f.stage == 1 and f._joy, "told at once"); told.call(); ok(await till.call(func(): return f._up.size() == 1 and f._firm == [1, 0, false]), "drawn and firm: %s" % [f._firm]); ok(not f._works.visible and f._at == 1, "its scaffolding is gone")
	await seconds(1.0); ok(p.feet.loose == 0 and p.ground.surface(p.pos).size() == 2 and p.pos.y > in_.y + 0.4, "who stood there stands on it: %.2f %d" % [p.pos.y - in_.y, p.feet.loose]); ok(b.data.stays and w.fac.held(b) != "", "and it stays"); ok(f.bodies()[0][0] == "temple1", "rays see it")
	for k: String in Data.TEMPLE.gifts: if k not in t.given: t.next = k; t.have = Data.temple_cost(t.stage, s.crew); t._look()
	told.call(); ok(t.done() and f._joy, "all of it"); ok(await till.call(func(): return f._firm == [7, 0, false] and f._joy.is_empty(), 25.0), "stands and was praised: %s" % [f._firm]); ok(f._rise == null and f._works == null and f._up.size() == 7 and f.bodies().size() == 7, "nothing is left of the work")
	f.state({}); f.step(0.0); ok(not f.visible and f.bodies().is_empty(), "and a world without one shows none"); leave(w)   # at once, for the host goes on telling of it
func test_temple_plans() -> void:
	var w: World = await temple_(2); var s: Sim = Net.sim; var f := w.feature("temple"); var p := w.player; var t: Temple = s.parts.temple; var b: Factory.B = f.site(); var h = w.hud; p.control = true; p.view.first_person = true; p.view.own_blend = 1.0
	var at := Temple.desk(b); var from := at + (at - b.center()).normalized() * 2.2; p.pos = w.terrain.at(from); s.players[1].pos = p.pos; await frames(3); var d := (Vector3(at.x, b.data.xf.origin.y + 1.1, at.y) - p.cam.global_position).normalized(); p.yaw = atan2(-d.x, -d.z); p.pitch = asin(d.y); await frames(3)
	ok(p.target.get("text", "") == "Read the plans", "at the desk: %s" % p.target); p.deeds.command("use"); ok(h.win != null and h.tab == "temple", "its window"); if h.win == null: leave(w); return
	var says := func(x: String) -> Array: return h.win.find_children("*", "Label", true, false).filter(func(l): return l.text == x and l.is_visible_in_tree())
	var card := func(k: String) -> Button: return h.win.find_children("*", "Button", true, false).filter(func(q): return q.get_meta("what", "") == k)[0]
	var give: Button = h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == "Hand over your pack")[0]; var c := Data.temple_cost(2, s.crew); await frames(4)
	for q in Data.TEMPLE.stages: ok(says.call(q.name).size() == 1, q.name)
	for k in c: ok(says.call("0 of %s" % Data.fmt(c[k])).size() >= 1, "wants %s" % k)
	for k: String in Data.TEMPLE.gifts: ok(card.call(k).disabled == (k in t.given), "%s can be chosen once" % k)
	ok(give.disabled, "nothing to give"); s.players[1].pack = {wire = 30, plate = 5}; w.my_stat()[Rows.Crew.PACK] = {wire = 30, plate = 5}; f.page_.fresh(); ok(not give.disabled, "now there is"); give.pressed.emit(); ok(t.have.get("wire") == 30 and f.have.get("wire") == 30 and s.players[1].pack == {plate = 5}, "handed over: %s %s" % [t.have, s.players[1].pack]); ok(says.call("30 of %s" % Data.fmt(c.wire)).size() == 1, "and shown")
	card.call("quiet").pressed.emit(); ok(t.next == "quiet" and f.next == "quiet", "chosen"); await frames(3); f.carry(true); ok(t.haul and f.haul, "they carry")
	t.next = ""; for k in c: t.have[k] = c[k]
	f._mine.clear(); f.state(t.state()); await frames(4); ok(says.call("Everything is there. Choose the gift, and it stands").size() == 1 and says.call("Hand over your pack").is_empty(), "only the gift is missing"); card.call("lamps").pressed.emit(); await frames(4); ok(t.stage == 3 and f.stage == 3 and h.win != null, "it stands")
	ok(card.call("lamps").disabled, "and has given that"); for k: String in Data.TEMPLE.gifts: if k not in t.given and not t.done(): t.next = k; for i in Data.temple_cost(t.stage, s.crew): t.have[i] = Data.temple_cost(t.stage, s.crew)[i]
	t._look(); h.close(); t.stage = 7; t.given = Data.TEMPLE.gifts.keys(); f.state(t.state()); h.open("temple"); await frames(3); for k: String in Data.TEMPLE.gifts: ok(says.call(Data.temple_says(k)).size() == 1, "all stand: %s" % k)
	ok(h.win.find_children("*", "Button", true, false).size() == 1, "nothing left to do"); h.close(); ok(f.word(b) == "", "and its name is enough"); leave(w)
## Goes through all of these places one after the other, in the frame of the building, on foot and without a jump. -> where they got no further, or "".
func through_(w: World, x: Transform3D, way: Array) -> String:
	var p := w.player; put_(w, x * (way[0] as Vector3)); p.pos.y = w.terrain.height(p.pos.x, p.pos.z) if way[0].y == 0.0 else x.origin.y + way[0].y; for i in 4: pace_(w, Vector3.ZERO)
	for q: Vector3 in way.slice(1):
		var to := x * q; var count := 0; while count < 260 and Vector2(to.x - p.pos.x, to.z - p.pos.z).length() > 0.35: count += 1; pace_(w, (to - p.pos) * Vector3(1, 0, 1) / maxf(0.01, Vector2(to.x - p.pos.x, to.z - p.pos.z).length()) * Data.PACE.walk)
		var at := x.affine_inverse() * p.pos; if count == 260 or absf(at.y - q.y) > 0.3: return "to %s, but came to %s" % [q, at.snappedf(0.01)]
	return ""
func test_temple_walks() -> void:
	const C := 0.9; const H := 1.8; const AHEAD := [Vector3(0, 0, -21), Vector3(0, C, -11)]   # floors of court and house
	const WAYS := {
		1: {"up the stair and onto the floor of the house" = AHEAD + [Vector3(0, H, -5), Vector3(0, H, 8)]},
		2: {"through the left gate, along both cloisters, out on the right" = [Vector3(-21, 0, 0), Vector3(-10, C, 0), Vector3(-10, C, 5), Vector3(-13.6, C, 5), Vector3(-13.6, C, -5), Vector3(-10, C, -5), Vector3(-6.2, C, -8.4), Vector3(-6, C, -11), Vector3(5.4, C, -11), Vector3(5.6, C, -8.4), Vector3(10, C, -6), Vector3(10, C, 5), Vector3(13.6, C, 5), Vector3(13.6, C, -5), Vector3(10, C, -5), Vector3(10, C, 0), Vector3(16.6, 0, 0)]},
		3: {"past the altar and behind the sea" = AHEAD + [Vector3(-6.2, C, -10), Vector3(-9.6, C, -6.6), Vector3(0, C, -9.4), Vector3(5.6, C, -10), Vector3(9, C, -6.8), Vector3(12.2, C, -10)]},
		4: {"through the porch" = AHEAD + [Vector3(0, H, -7), Vector3(0, H, -3), Vector3(0, H, 3)]},
		5: {"round the hall and through its far door" = AHEAD + [Vector3(0, H, -3), Vector3(-1.6, H, 1), Vector3(-1.6, H, 5), Vector3(1.6, H, 5), Vector3(1.6, H, 1), Vector3(0, H, 5), Vector3(0, H, 8.4)]},
		6: {"before the cherubim" = AHEAD + [Vector3(0, H, 5), Vector3(0, H, 9.4), Vector3(-2, H, 9.4), Vector3(2, H, 9.4), Vector3(0, H, 9.4), Vector3(0, H, 3)]}, 7: {}}
	var w := await temple_(1); var f := w.feature("temple"); var p := w.player; var t: Temple = Net.sim.parts.temple; var x: Transform3D = f.site().data.xf; var done_ := {}
	for i in range(1, 8):
		done_.merge(WAYS[i]); for of: float in ([0.0, 0.7] if i < 7 else [0.0]):   # and with the next one half up between its scaffolding: the way into the house stays open, in the yards lie heaps to walk round
			t.stage = i; t.given = Data.TEMPLE.gifts.keys().slice(0, i); t.have = {}; var c := Data.temple_cost(i, Net.sim.crew); for k in c: if of > 0.0: t.have[k] = int(c[k] * of)
			f.hello(t.state()); ok(f._firm == [i, 2 if of > 0.0 else 0, of > 0.0], "%d and %.1f: %s" % [i, of, f._firm])
			for count: String in done_: if of == 0.0 or not count in WAYS[2] and not count in WAYS[3]: var bad := through_(w, x, done_[count]); ok(bad == "", "%d stand, %.1f of the next: %s %s" % [i, of, count, bad])
	# inside, seen from behind: the picture stays between the walls
	p.view.first_person = false; for q: Vector3 in [Vector3(0, H, 3), Vector3(0, H, 9.6), Vector3(0, H, -3), Vector3(-13.6, C, 3)]:
		for yaw in 8: put_(w, x * q + Vector3.UP * 0.05); p.yaw = yaw * TAU / 8.0; p.pitch = -0.1; await frames(12); var cam := x.affine_inverse() * p.cam.global_position; var side := p.cam.global_basis.x; ok(cam.y > q.y and [0.0, 0.6, -0.6].any(func(k: float) -> bool: var eye := p.pos + Vector3.UP * 1.5 + side * k; var way := p.cam.global_position - eye; return w.solid.reach(eye, way, way.length()) >= way.length() - 0.02), "from %s, %d: picture from %s" % [q, yaw, cam.snappedf(0.1)])
	leave(w)
