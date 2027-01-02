extends "res://tests/view_spec.gd"
## The flood as it is seen, and swimming.

func test_flood_refused() -> void:
	var net = Net.get_script().new(); var s := Sim.new(1); var got := []; s.emit = func(m, d, to = 0): if m in ["chat", "toast"]: got.append([m, to]); d.size()
	net.sim = s; var p := s.join(7, "A"); got.clear(); for i in 50: net._asks(7, "chat", ["hello"])
	ok(got.count(["chat", 0]) == 10 and got.count(["toast", 7]) == 1, "the crew reads ten, the writer is told: %s" % [got]); ok(p.seq == 50, "every one is counted: %d" % p.seq); net.sim = null; net.free()
## Without a graphics card that traces, asking for rays changes nothing.
## The water of the flood as you meet it: it rises by itself between two words of the host, carries you, and nothing drives or stands in it.
func test_flood_swim() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("flood"); s.worm_cd = 1e9; ok(w.fac.water == -INF and w.garden.level == w.terrain.level, "no flood yet"); Stage.flood(s, 1000.0); w.stat(2)
	var until := func(q: Callable, sec := 4.0) -> bool:
		var till := now() + int(sec * 1000.0); while now() < till and not q.call(): await get_tree().process_frame
		return q.call()
	ok(await until.call(func(): return f.now == Flood.RAIN), "told"); await seconds(1.0); var y: float = Data.flood_level(s.parts.flood.t, w.terrain.level); ok(absf(w.fac.water - y) < 0.1 and absf(w.garden.water.position.y - w.fac.water) < 0.001 and absf(w.garden.nat.level - w.garden.level) < 0.001, "as high as there: %.2f %.2f" % [w.fac.water, y])
	ok(absf(f.ship.position.y - (w.fac.water - Data.ARK.draft)) < 0.15 , "the ark swims on it: %.2f" % (w.fac.water - f.ship.position.y))
	w.rt._build(); w.rt._frame(); ok(absf(w.rt.fx.sea - w.fac.water) < 0.1, "rays know how high: %s" % w.rt.fx.sea); ok(f.rain.now > 0.0 and f.rain.visible and w.sky.rain > 0.0 and w.sky.deep > 0.5, "it rains, and the day is dusky"); ok(w.garden.wet_material.get_shader_parameter("flood") > 0.0, "the river is painted as a flood")
	# far lightning: the light swells once and goes, and not again for a while
	f.rain._next = 0.0; var shone := []; for i in 180: await frames(1); shone.append(w.sky.flash)
	ok(shone.max() > 0.3 and shone.max() < 0.65 and shone[-1] == 0.0 and range(1, 179).filter(func(i): return shone[i] > shone[i - 1] and shone[i] >= shone[i + 1]).size() == 1, "one soft swell: %.2f" % shone.max()); ok(range(1, 180).all(func(i): return absf(shone[i] - shone[i - 1]) < 0.06), "never a jump"); ok(f.rain._next - f.rain._t > 30.0, "%s" % (f.rain._next - f.rain._t))
	var seen := []; for i in 30: seen.append(w.fac.water); await frames(1)
	ok(range(29).all(func(i): return seen[i + 1] > seen[i] and seen[i + 1] - seen[i] < 0.02), "a little in every picture")
	var low := Vector2.INF; var bank := Vector2.INF
	for i in 40000:
		var q := Vector2.from_angle(i * 2.4) * (60.0 + sqrt(i) * 3.0); var deep: float = w.fac.water - w.terrain.height(q.x, q.y); var clear := w.garden.nat.round(q, 0.3) == q
		if clear and deep > 3.0 and deep < 5.0 and low == Vector2.INF and range(8).all(func(k): var o: Vector2 = q + Vector2.from_angle(k * 0.8) * 9.0; return w.fac.water - w.terrain.height(o.x, o.y) > 2.0): low = q
		if clear and deep > 0.4 and deep < 0.7 and bank == Vector2.INF: bank = q
		if low != Vector2.INF and bank != Vector2.INF: break
	p.view.first_person = true; p.weapon = 1; p.pos = w.terrain.at(low); p.control = true; ok(await until.call(func(): return p.swims and absf(p.pos.y - w.fac.water + Data.FLOOD.eyes) < 0.05, 2.0), "carried up: %.2f under %.2f" % [p.pos.y, w.fac.water]); ok(p.anim == Figures.SWIM, "swims, with empty hands: %d" % p.anim); ok(p.cam.global_position.y > w.fac.water + 0.1, "eyes above: %.2f" % (p.cam.global_position.y - w.fac.water))
	ok(w.pool.nat.deep(p.pos).x > 2.0 and absf(w.pool.nat.deep(p.pos).y - w.fac.water) < 0.1, "the water round you knows too: %s" % w.pool.nat.deep(p.pos)); var press := func(k: Key, down: bool) -> void: var event := InputEventKey.new(); event.physical_keycode = k; event.keycode = k; event.pressed = down; Input.parse_input_event(event)
	p.deeds.command("jump"); p.deeds.command("roll"); p.builder.set_build("crate"); p.deeds.command("remove"); await frames(3); ok(p.vel.y < 1.0 and p.dodge_t == 0.0 and p.builder.build == "" and not p.builder.removing and not p.hands(), "no jump, no tool")
	var from := p.p2(); for k in [KEY_W, KEY_SHIFT]: press.call(k, true)
	await seconds(2.0); ok(p.ground_speed > 2.2 and p.ground_speed <= Data.SWIM.run + 0.01 and p.p2().distance_to(from) > 3.0, "slowly: %.2f" % p.ground_speed); for k in [KEY_W, KEY_SHIFT]: press.call(k, false)
	p.pos = w.terrain.at(bank); await seconds(0.3); ok(not p.swims and p.pos.y > w.fac.water - Data.FLOOD.stand and p.hands(), "it wades near the bank"); p.flight.fling(Vector3(0, 9, 0), w.terrain.at(low) + Vector3.UP * 6.0); ok(await until.call(func(): return p.swims and not p.tumbling, 5.0) and p.pos.y > w.fac.water - 2.0, "flung into it you do not hit the ground")
	p.pos = w.terrain.at(low); p.dead = true; await frames(4); var me: Dictionary = w.ents.people[w.my_id]; ok(me.act == Figures.FLOAT and absf(me.at.y - w.fac.water) < 0.2, "who falls floats where friends see them: %.2f" % (me.at.y - w.fac.water)); p.dead = false
	# what drives stands in it, and lets you out at the top
	var e := s.spawn("harvester", low); w.stat(2); ok(await until.call(func(): return w.ents.view.has(e.id)), "a harvester"); p.riding.enter(e.id, low, 0.0); press.call(KEY_W, true); await seconds(1.0); ok(p.vehicle == e.id and p.vpos.distance_to(low) < 0.5, "it does not drive: %.1f m" % p.vpos.distance_to(low)); press.call(KEY_W, false); p.deeds.command("use"); ok(p.vehicle == 0 and p.pos.y > w.fac.water - 1.3, "out, and up")
	var v := w.feature("village"); p.swims = false; p.pos = w.terrain.at(low); ok(v._drowned(w.ents.view[e.id]) and not v.aim(Vector3.ZERO, Vector3.ZERO).has("id"), "nobody is offered a seat under water")
	s.parts.flood.take({}); s.parts.flood.phase = Flood.NONE; w.stat(2); ok(await until.call(func(): return f.now == Flood.NONE), "over"); await frames(3); ok(w.fac.water == -INF and w.garden.level == w.terrain.level and w.garden.water.position.y == w.garden.level and not p.swims, "as it was")
	ok(w.garden.wet_material.get_shader_parameter("flood") == -99.0, "the river is painted as one again: %s" % w.garden.wet_material.get_shader_parameter("flood")); ok(await until.call(func(): return f.rain.now == 0.0 and w.sky.rain == 0.0, 6.0) and not f.rain.visible and w.sky.deep == 0.0 and Sfx.rain == Vector2.ZERO, "the rain is over: %.2f" % f.rain.now); w.rt._frame(); ok(w.rt.fx.sea == -INF, "rays know that, too")
	# both move over the land as if there had never been a flood
	var goes := func(id: int) -> Array:
		w.ents.ride.take(low, 0.0, w.terrain.height(low.x, low.y) + 1.0); var r := PackedFloat32Array(); for i in 60: r = w.ents.ride.fly(0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 0.05)
		var x: Transform3D; for i in 40: x = w.ents.worms.step(id, "roam", i * 0.05, low, 0.0, 1.0, 0.05)
		w.ents.worms.forget(id); return [r[4], x.origin.y]
	var after: Array = goes.call(987654); w.ents.ride.sea(-INF); w.ents.worms.sea(-INF); var plain: Array = goes.call(987654); ok(absf(after[0] - plain[0]) < 0.01, "a wheel of eyes comes down to the grass again: %.2f, not %.2f" % [plain[0], after[0]]); ok(absf(after[1] - plain[1]) < 0.01, "and a serpent goes through the ground: %.2f, not %.2f" % [plain[1], after[1]]); leave(w)
func test_swim_lake() -> void:
	var w := world(); await frames(3); var p := w.player; var y: float = w.garden.level; var low := Vector2.INF; Net.sim.worm_cd = 1e9
	for i in 60000: var q := Vector2.from_angle(i * 2.4) * (60.0 + sqrt(i) * 3.0); if w.garden.nat.round(q, 0.3) == q and y - w.terrain.height(q.x, q.y) > 4.0 and range(8).all(func(k): var o: Vector2 = q + Vector2.from_angle(k * 0.8) * 7.0; return y - w.terrain.height(o.x, o.y) > 2.5): low = q; break
	ok(low != Vector2.INF, "a lake"); var press := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
	p.view.first_person = true; p.weapon = 1; p.pos = w.terrain.at(low); p.vel = Vector3.ZERO; p.control = true; await seconds(2.5); ok(p.swims and absf(p.pos.y - y + Data.SWIM.eyes) < 0.05 and p.cam.global_position.y > y + 0.1, "up from the bed: %.2f" % (p.pos.y - y)); p.builder.set_build("crate"); ok(p.builder.build == "" and not p.hands(), "no tool")
	w.hud._hint(); ok(w.hud.hint.text.contains("{sneak} dive") and w.hud.hint.text.contains("leap"), "it says how: %s" % w.hud.hint.text); var me: Dictionary = w.ents.people[w.my_id]; press.call(KEY_C, true); await seconds(1.0); press.call(KEY_C, false)
	ok(me.act == Figures.SWIM and me.at.y < y - 3.0 and p.cam.global_position.y < y - 1.0, "below: %.2f, the eye %.2f" % [me.at.y - y, p.cam.global_position.y - y]); w.hud._hint(); ok(w.hud.hint.text.contains("rise"), "and up: %s" % w.hud.hint.text); ok(not p.signs.loud(), "unheard")
	p.gait.spend(9.0); w.hud._gasp = 0.0; press.call(KEY_CTRL, true); await frames(1); ok(p.dodge_t == 0.0 and w.hud._gasp > 0.5, "without breath no dash, and the pips say so: %.2f" % w.hud._gasp); press.call(KEY_CTRL, false); await frames(40); p.gait.spend(-9.0); press.call(KEY_CTRL, true); await frames(1); ok(p.dodge_t > 0.0 and w.hud._gasp == 0.0, "with it there is one: %.2f" % w.hud._gasp); press.call(KEY_CTRL, false)
	p.dead = true; await frames(4); ok(me.act == Figures.FLOAT and absf(me.at.y - y) < 0.2, "who falls floats where friends see them: %.2f" % (me.at.y - y)); p.dead = false
	var s: Sim = Net.sim; ok(absf(y - s.seats.ground(w.terrain.at(low)).y - Data.FLOOD.swim) < 0.01, "for the host, too"); p.riding.enter(0, low, 0.0); ok(p.pos.y > y - 1.3, "nobody gets out onto the bed: %.2f" % (p.pos.y - y)); leave(w)
## Winter on a lake: somebody stands on it, walks across it, and swims again when it thaws. Whoever is under it as it forms comes up onto it.
func test_ice_walk() -> void:
	var w := world(); await frames(3); var p := w.player; var t := w.terrain; var y := t.level; var low := Vector2.INF; Net.sim.worm_cd = 1e9
	var deep := func(o: Vector2) -> bool: return t.still(o) and y - t.bed_height(o.x, o.y) > 2.0 and w.garden.nat.round(o, 0.3) == o
	for i in 60000: var q := Vector2.from_angle(i * 2.4) * (60.0 + sqrt(i) * 3.0); if deep.call(q) and range(24).all(func(k): return deep.call(q + Vector2.from_angle(k % 8 * 0.8) * (3.0 + (k / 8) * 3.0))): low = q; break
	ok(low != Vector2.INF, "a still lake"); if low == Vector2.INF: leave(w); return
	var press := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
	p.view.first_person = true; p.weapon = 1; p.control = true; p.vel = Vector3.ZERO; p.pos = t.at(low); await seconds(2.5); ok(p.swims, "it swims there in summer")
	t.freeze(true); w.garden.ice(1.0); await frames(2); ok(not p.swims and p.pos.y < y - 0.02, "no leap out of it: %.2f" % (p.pos.y - y)); await seconds(2.0); ok(absf(p.pos.y - y) < 0.05 and p.grounded and not p.swims, "up onto the ice: %.2f" % (p.pos.y - y))
	ok(w.pool.deep(p.pos) == 0.0 and not w.depths.covers(p.pos + Vector3.DOWN * 0.1) and w.garden.wet_material.get_shader_parameter("ice") == 1.0, "no water on it, nothing under water, and it is painted")
	var from := p.p2(); press.call(KEY_W, true); var off := 0.0; var end := now() + 1200; while now() < end: await get_tree().process_frame; if t.frozen(p.p2()): off = maxf(off, absf(p.pos.y - y))
	press.call(KEY_W, false); ok(p.p2().distance_to(from) > 3.0 and off < 0.1 and not p.swims, "walks across: %.1f m, %.2f off" % [p.p2().distance_to(from), off])
	p.pos = t.at(low); p.vel = Vector3.ZERO; await seconds(0.5); t.freeze(false); w.garden.ice(0.0); await seconds(3.0); ok(p.swims and p.pos.y < y - 0.3, "it thaws, and you swim: %.2f" % (p.pos.y - y)); leave(w)
## The table, the ark one climbs aboard, and its window. What you do shows before the host has said anything.
func test_flood_ark() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("flood"); s.worm_cd = 1e9; s.finished = true; s.rules.plagues = false; var b := s.join(2, "Benjamin"); w.stat(2); for i in 90: if f._table == null: await frames(1)
	var at: Vector2 = s.parts.flood.table(); p.view.first_person = true; ok(f._table != null and f._table.visible and f._spot == at, "the table stands: %s" % at); ok(f.round(at, 0.3).distance_to(at) > 1.3, "and is in the way")
	var look := func(to: Vector3) -> void: var o := p.cam.global_position; var d := (to - o).normalized(); p.yaw = atan2(-d.x, -d.z); p.pitch = asin(d.y); await frames(3)
	p.control = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(at + Vector2(0, 2.6)); s.players[1].pos = p.pos; await frames(3); await look.call(w.terrain.at(at) + Vector3.UP * 0.5); ok(p.target.get("use", "") == "rain", "offered: %s %s %s" % [p.target, p.p2().distance_to(at), -p.cam.global_basis.z]); p.deeds.command("use"); ok(s.parts.votes.of("rain") != null, "asked"); await frames(2); var v := w.feature("votes"); ok(v._rows[0].n.text == "The garden goes under within 20 minutes, for good. A copy is kept" and v._rows[0].names.visible and v._rows[1].n.text == "", "what it costs: %s" % v._rows[0].n.text); s.parts.votes.drop("rain")
	Stage.flood(s, 60.0); s.parts.flood.have = {}; w.stat(2); for i in 90: if f.now == Flood.NONE or not f._id: await frames(1)
	await frames(3); var ship: Ark = f.ship; ok(ship.visible and ship.stage == 0 and not f._table.visible, "a raft, and no table"); ok(w.ents.view.has(f._id), "it is there"); ok(f.line().begins_with("The door shuts in 1"), f.line()); ok(not f.goal().is_empty(), "the way to it")
	for q: Vector2 in [Vector2(0, 0), Vector2(5, 12), Vector2(-6.5, -3), Vector2(0, 19), Vector2(9, 7)]: var o: Vector2 = ship.at + q.rotated(-ship.yaw); var to: Vector2 = f.round(o, 0.3); ok(to.distance_to(f.round(to, 0.3)) < 0.01 and to.distance_to(o) > 0.3 and to.distance_to(o) < 9.0, "nobody stands in it: %s %s" % [q, to - o])
	var far: Vector2 = ship.at + Vector2(30, 0).rotated(-ship.yaw); ok(f.round(far, 0.3) == far, "beside it you do")
	# up and off
	var by: Vector2 = Flood.beside(w.fac, ship.at, ship.yaw); p.pos = w.terrain.at(by); s.players[1].pos = p.pos; b.pos = p.pos; await frames(3); await look.call(ship.to_global(Vector3(0, 2.0, 0))); ok(p.target.get("text", "") == "Come aboard", "offered: %s" % p.target); s.request(2, "ark_in", []); w.stat(2); await frames(2)
	p.deeds.command("use"); ok(p.on == f._id, "aboard at once"); await frames(4); ok(p.on == f._id and p.seat != b.seat and p.pos.distance_to(f.seat(p.seat).origin) < 0.2, "on a bench of your own: %d %d" % [p.seat, b.seat]); ok(p.anim & 31 in [Figures.IDLE, Figures.SIT], "and sit: %d" % p.anim); ok(f.sits() and p.target.get("text", "") in ["Step off", "Open the hold"], "%s" % p.target)
	await look.call(ship.to_global(Vector3(0, 4.5, 3.0))); ok(p.target.get("text", "") == "Open the hold", "%s" % p.target); p.deeds.command("use"); ok(w.hud.win != null and w.hud.tab == "flood", "its window")
	var shown := func(t: String) -> Array: return w.hud.win.find_children("*", "Button", true, false).filter(func(label_): return label_.text == t and label_.is_visible_in_tree())
	await frames(20); ok(shown.call("Hand over").size() == 7, "seven kinds are wanted: %d" % shown.call("Hand over").size()); ok(f.offer.size() > 10, "and much could come along: %d" % f.offer.size())
	s.storage.plate = 5000; s.storage.frame = 5000; w.stat(2); shown.call("Hand over")[0].pressed.emit(); ok(f.have.get("plate") == 2000 and s.parts.flood.have.plate == 2000 and s.storage.plate == 3000, "handed over: %s" % f.have); shown.call("Hand over")[0].pressed.emit(); ok(f.storeys()[0] and ship.stage == 1 and f.room() == 6, "the first storey stands: %s" % ship.stage)
	var q: Array = f.offer.filter(func(o): return o[1] == "building")[0]; f.stow(q); ok(f.rows.size() == 1 and f.rows[0][5] == q[2] and s.parts.flood.rows.size() == 1, "stowed: %s" % [f.rows]); w.stat(2); await frames(12); ok(f.rows.size() == 1 and shown.call("✕").size() == 2, "it has a place, and can be taken out")
	f.take_out(f.rows[0]); ok(f.rows.is_empty() and s.parts.flood.rows.is_empty(), "out again"); w.stat(2); await frames(12); ok(w.hud.win.find_children("*", "Control", true, false).any(func(c): return c is UI.Switch), "the switch of the door"); f.shut(true); ok(s.parts.flood.ready == {1: true} and f.willing == [1], "you are ready"); w.hud.close()
	await frames(3); ok(w.hud.command("stores") and w.hud.tab == "flood", "the key of the stores opens the hold here"); w.hud.close(); await look.call(ship.to_global(Vector3(0, 4.0, -60.0))); ok(p.target.get("text", "") == "Step off", "%s" % p.target); p.deeds.command("use"); ok(p.on == 0 and p.p2().distance_to(by) < 0.5 and s.players[1].on == 0, "off, beside it: %s" % p.p2().distance_to(by))
	# into the hull on foot: it is as hard as a wall
	var least := INF; for a in [0.0, 0.5, -0.6]:
		p.pos = w.terrain.at(by); p.yaw = atan2(-(ship.at.x - by.x), -(ship.at.y - by.y)) + a; key_(KEY_W, true); for i in 150: await frames(1); least = minf(least, ship.gap(p.p2()))
		key_(KEY_W, false); await frames(2)
	ok(least > 0.2 and least < 1.0, "you walk up to the hull and not into it: %.2f" % least)
	# and out of the water
	s.parts.flood.t = 1040.0; w.stat(2); for i in 240: if ship.afloat < 1.0 or not p.swims: await frames(1)
	ok(p.swims, "in the water: %.1f" % ship.afloat); var ramp: Node3D = ship.stages[ship.stage].get_node("ramp"); ok(ship.afloat > 0.7 and ramp.visible and absf(ramp.rotation.z - 0.42) < 0.01, "the ramp drawn up level: %.2f" % ramp.rotation.z); await look.call(ship.to_global(Vector3(0, 3.0, 0))); ok(p.target.get("text", "") == "Come aboard", "offered to whoever swims: %s" % p.target); s.players[1].pos = p.pos; p.deeds.command("use"); await frames(6); ok(p.on == f._id and not p.swims and s.players[1].on == f._id, "aboard out of the water: %d %s" % [p.on, p.swims]); leave(w)
## Friends load the ark while your button is down, while you have scrolled, or while a controller stands on a card: what you do still reaches what you meant.
func test_flood_page() -> void:
	var until := func(q: Callable, sec := 4.0) -> bool:
		var e := now() + int(sec * 1000.0); while now() < e and not q.call(): await get_tree().process_frame
		return q.call()
	var w := world(true); await frames(3); var s: Sim = Net.sim; var f := w.feature("flood"); s.worm_cd = 1e9; s.finished = true; s.rules.plagues = false; s.join(2, "Benjamin"); Stage.flood(s, 300.0, 3); for k in Data.ITEMS: s.storage[k] = 100000
	w.stat(2); await until.call(func(): return f.now == Flood.RAIN and f._id != 0)
	w.hud.open("flood"); await until.call(func(): return not f.offer.is_empty() and w.hud.nxt.is_empty()); f.page_.group = "item"; w.hud.rebuild(); await until.call(func(): return w.hud.nxt.is_empty()); await frames(3); var all: Array = f.offer.filter(func(q): return q[1] == "item"); ok(all.size() > 15, "%d goods" % all.size())
	var card := func(q: Array) -> Button: var l: Array = w.hud.win.find_children("*", "Label", true, false).filter(func(count): return count.text.ends_with(" " + q[3]) and count.get_parent().get_parent() is Button); return l[0].get_parent().get_parent() if l else null
	var mouse := func(aim_at: Vector2, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = get_viewport().get_final_transform() * aim_at; e.global_position = e.position; Input.parse_input_event(e); await frames(2)
	var load_ := func(q: Array) -> void: var had: int = s.parts.flood.rows.size(); s.storage[q[2]] = 100000; s.request(2, "ark_load", [q[0], q[2]]); ok(s.parts.flood.rows.size() == had + 1, "a friend loads %s" % q[3]); w.stat(2); await until.call(func(): return f.rows.size() > had); await frames(4)
	var spot: Vector2 = card.call(all[0]).get_global_rect().get_center(); await mouse.call(spot, true); await mouse.call(spot, false); await frames(3); ok(f.row_of(all[0][0], all[0][2]) >= 0, "a click alone")
	# a window that was half made when the button went down comes once it is up
	var old: Control = w.hud.win; w.hud.rebuild(); ok(not w.hud.nxt.is_empty(), "not made in one frame"); await mouse.call(Vector2(5, 5), true); for i in 60: await frames(1)
	ok(w.hud.win == old and w.hud.nxt.jobs.is_empty(), "ready, and waits"); await mouse.call(Vector2(5, 5), false); await frames(2); ok(w.hud.win != old and w.hud.nxt.is_empty(), "then it is there")
	# and it is scrolled to where you pulled the old one meanwhile
	w.hud.rebuild(); ok(not w.hud.nxt.is_empty(), "half made again"); await mouse.call(Vector2(5, 5), true); w.hud.cur.scroller.scroll_vertical = 90; for i in 30: await frames(1)
	old = w.hud.win; await mouse.call(Vector2(5, 5), false); await frames(4); ok(w.hud.win != old and w.hud.scroller.scroll_vertical == 90, "pulled to 90, and there it stays: %d" % w.hud.scroller.scroll_vertical); w.hud.scroller.scroll_vertical = 0; await frames(2)
	# the button is down when it comes. Yours is the fifth, so it moves up by one
	var at: Vector2 = card.call(all[4]).get_global_rect().get_center(); old = w.hud.win; await mouse.call(at, true); await load_.call(all[1]); ok(w.hud.win == old and w.hud.nxt.is_empty(), "nothing is made anew under your hand"); await mouse.call(at, false); await frames(4)
	ok(f.row_of(all[4][0], all[4][2]) >= 0 and f.row_of(all[5][0], all[5][2]) < 0, "the click arrives, and at what it was meant for: %s" % [f.rows.map(func(r): return r[1])]); await until.call(func(): return w.hud.nxt.is_empty() and card.call(all[1]) == null); ok(card.call(all[1]) == null and card.call(all[4]) == null and card.call(all[5]) != null, "then the window shows it")
	# scrolled, and in a group of your own choice
	w.hud.scroller.scroll_vertical = 110; await frames(2); await load_.call(all[2]); await until.call(func(): return w.hud.nxt.is_empty() and card.call(all[2]) == null); await frames(3); ok(w.hud.scroller.scroll_vertical == 110 and f.page_.group == "item", "where you were: %d %s" % [w.hud.scroller.scroll_vertical, f.page_.group])
	# a controller stands on the ninth
	w.hud.scroller.scroll_vertical = 0; var was := [Pad.host, Pad.on]; Pad.host = w.hud; Pad.on = true; await frames(3); Pad.focus(card.call(all[9])); await load_.call(all[3]); await until.call(func(): return w.hud.nxt.is_empty() and card.call(all[3]) == null); await frames(3); ok(Pad.at != null and Pad.at == card.call(all[9]), "still on the same thing: %s" % [Pad.at])
	Pad._press(); await frames(3); ok(f.row_of(all[9][0], all[9][2]) >= 0, "and that is what goes aboard: %s" % [f.rows.map(func(r): return r[1])]); await until.call(func(): return is_instance_valid(Pad.at)); ok(is_instance_valid(Pad.at), "then on the next one"); Pad.host = was[0]; Pad.on = was[1]
	# few cards are there at once, not after some frames. That click must arrive, too
	s.parts.flood.rows = []; for k in s.storage: s.storage[k] = 0
	for q in all.slice(0, 3): s.storage[q[2]] = 100000
	w.stat(2); await until.call(func(): return f.rows.is_empty()); f._mine.clear(); f.page_._ask(); await until.call(func(): return f.offer.filter(func(q): return q[1] == "item").size() == 3 and w.hud.nxt.is_empty()); await frames(4); all = f.offer.filter(func(q): return q[1] == "item")
	at = card.call(all[1]).get_global_rect().get_center(); await mouse.call(at, true); await load_.call(all[0]); await mouse.call(at, false); await frames(4); ok(f.row_of(all[1][0], all[1][2]) >= 0 and f.row_of(all[2][0], all[2][2]) < 0, "a short list, the same: %s" % [f.rows.map(func(r): return r[1])]); w.hud.close(); leave(w)
## From the shut door to the new land: the bench in the dark, what stands in the stalls, the dove, the question with its meanings, and the white picture at the end.
func test_flood_hold() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("flood"); s.worm_cd = 1e9; s.finished = true; s.rules.plagues = false; var b := s.join(2, "Benjamin"); Stage.flood(s, 300.0, 3); s.parts.beasts.given = {lamb = ["Fluff", "A", 1]}
	for q in [["flood", "silo"], ["beasts", "lamb"]]: var r: Dictionary = s.parts[q[0]].cargo().filter(func(c): return c.id == q[1])[0]; r.part = q[0]; r.who = "A"; s.parts.flood.rows.append(r)
	for i in 90: if not f._id: await frames(1)
	var hold: Hold = f.hold; ok(not hold.in_ and w.sky.dim == 1.0 and not f.busy(), "not yet"); w.hud.open("flood"); s.request(1, "ark_in", []); s.request(2, "ark_in", []); w.stat(2); await frames(4); s.parts.flood.t = Data.FLOOD.time - 0.05
	for i in 200: if not f._going: await frames(1)
	ok(f._going and not hold.in_, "the door falls to"); p.deeds.command("use"); w.hud.command("map"); await frames(3); ok(p.on == f._id and w.hud.win == null, "too late to get up: %d" % p.on)
	for i in 400: if not hold.in_: await frames(1)
	await frames(3); ok(hold.in_ and p.within and p.on == f._id and p.on > 0, "down there: %s %s" % [hold.in_, p.on]); ok(w.hud.win == null and not w.hud.main.visible and w.hud.root.visible, "no window and no signs, but room for talk"); ok(not w.hud.overlay.visible, "nor any signs over the picture")
	var round_ := func() -> float: var k: Variant = ((w.aura.multimesh.mesh as QuadMesh).material as ShaderMaterial).get_shader_parameter("strength"); return 1.0 if k == null else k
	ok(round_.call() < 0.5, "the lanterns give the light, not the crew"); ok(p.pos.distance_to(hold.seat(p.seat).origin) < 0.3 and absf(p.pos.y - Hold.DEEP) < 1.0, "on your bench: %s" % p.pos)
	var o: Dictionary = w.ents.people[2]; ok(o.at.distance_to(hold.seat(b.seat).origin) < 0.3 and b.seat != p.seat, "and your friend on theirs"); ok(hold._load.get_child_count() == 2 and hold._load.get_child(1).get_child_count() == 2, "a granary, and two lambs"); ok(w.sky.dim < 0.2, "dark"); ok(not hold._dove.visible and not hold._day.visible and hold._model.get_node("bar").visible, "shut and barred")
	await seconds(2.0); ok(f._lid.color.a < 0.02 and not f._lid.visible, "the lid is open again: %.2f" % f._lid.color.a)
	# whatever is pressed here, keys or a controller: you stay on your bench, and nothing lies on the picture
	var high := []; var bad := []
	var tried := func(what: String) -> void:
		high.append(p.pos.y); if p.on != f._id: bad.append(what)
		for i in 3: await frames(1); high.append(p.pos.y); high.append(w.cam_pos().y); if p.on != f._id or w.hud.win or p.vehicle or p.builder.build != "" or p.builder.removing or p.overview or not hold.in_: bad.append(what); w.hud.close()
	var sent := Net.sent; p.deeds.command("use"); p.gamepad.pad_do("use", true); p.gamepad.pad_do("use", false); ok(Net.sent == sent and p.on == f._id, "nobody even asks to get up, for a host far away would answer late: %d" % (Net.sent - sent))
	for a: String in ["use", "turn", "swap", "remove", "auto", "shield", "plant", "lifter", "overview", "jump", "roll"] + Pad.EXTRA.keys(): p.deeds.command(a); await tried.call(a); p.gamepad.pad_do(a, true); await tried.call("pad " + a); p.gamepad.pad_do(a, false)
	for a: String in ["build", "research", "market", "map", "stores", "deeds"] + Pad.EXTRA.keys(): w.hud.command(a); await tried.call(a); w.hud.pad_do(a, true); await tried.call("pad " + a)
	for k: Key in [KEY_E, KEY_B, KEY_T, KEY_P, KEY_M, KEY_I, KEY_J, KEY_V, KEY_TAB, KEY_SPACE, KEY_CTRL, KEY_1, KEY_X, KEY_F, KEY_G, KEY_H, KEY_L, KEY_Q, KEY_R]: key_(k, true); await frames(1); key_(k, false); await tried.call(OS.get_keycode_string(k))
	ok(bad.is_empty(), "keys that do something: %s" % [bad]); ok(high.size() > 300 and high.max() < Hold.DEEP + 5.0, "never outside: %.1f" % high.max()); s.request(1, "leave_seat", []); await frames(3); ok(s.players[1].on == f._id and p.on == f._id, "the host lets nobody get up either")
	w.hud.command("chat"); ok(w.hud.chat.visible, "talk goes on"); w.hud._chat(false); w.hud.pad_do("pause", true); ok(w.hud.tab == "pause" and w.hud.win != null, "and one may pause"); w.hud.close(); await frames(2)
	ok(f.busy() and f.press() and f.guard(true), "nothing to strike here"); var yaw := p.yaw; p.yaw += 1.0; await frames(3); ok(absf(p.yaw - yaw - 1.0) < 0.01, "but you may look round"); var out := w.cam_pos(); ok(out.y < Hold.DEEP + 3.0 and out.y > Hold.DEEP + 0.5, "from there: %s" % out)
	var fl: Flood = s.parts.flood; fl._go(Flood.LIGHT);
	for i in 200: if not w.feature("votes").open_ or f._vows.is_empty(): await frames(1)
	var v := w.feature("votes"); ok(v.open_ and v._rows[0].n.text == Data.COVENANTS[f._vows[0]].say and v._rows[0].names.visible, "what each of them means: %s" % v._rows[0].n.text); ok(v.asks(), "and it can be answered")
	hold.show_at(Flood.LIGHT, Hold.COMES + 0.7); ok(hold._dove.visible and hold._dove.get_node("wing_l").visible and hold._day.visible, "she comes"); hold.show_at(Flood.LIGHT, 12.0); ok(hold._dove.visible and hold._dove.get_node("rest").visible and not hold._dove.get_node("wing_l").visible, "and sits")
	fl.chosen = f._vows[0]; s.parts.votes.drop(Flood.VOW); fl._go(Flood.LAND); s.hush = false; f.state(fl.state()); f.t = 1.3; f.step(0.01); ok(absf(hold._model.get_node("door").rotation.x + PI * 0.5) < 0.01 and not hold._model.get_node("bar").visible, "the door has fallen"); f.t = 2.9; f.step(0.01); ok(f._lid.visible and f._lid.color.a == 1.0 and f._lid.color.v > 0.9, "all light: %s" % f._lid.color)
	f.state({}); await frames(1); ok(not hold.in_ and not p.within and w.sky.dim == 1.0 and not f._lid.visible and not w.hud.still and not p.shut and round_.call() == 1.0, "and if it were not so, everything is as it was"); Net.quiet = 0.0; leave(w)
## Whoever comes when the door is shut already sits with the others, and gets up in the same land.
func test_flood_late() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.finished = true; s.rules.plagues = false; Stage.flood(s, 300.0, 3); w.stat(2); await frames(4); s.request(1, "ark_in", []); s.parts.flood.t = Data.FLOOD.time - 0.05; for i in 400: if s.parts.flood.phase != Flood.DARK or s.parts.flood.t < 4.0: await frames(1)
	w.free(); s.seats.let_go(s.players[1]); s.parts.flood.joined(s.players[1]); var d := s.views.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); var f := w.feature("flood"); ok(s.parts.flood.phase == Flood.DARK, "still dark"); for i in 240: if not f.hold.in_: await frames(1)
	await frames(3); ok(f.hold.in_ and w.player.within and w.player.on == f._id and w.player.pos.distance_to(f.hold.seat(w.player.seat).origin) < 0.3, "brought down: %s %s" % [f.hold.in_, w.player.pos]); ok(absf(f.t - s.parts.flood.t) < 0.6, "at the same hour: %.1f %.1f" % [f.t, s.parts.flood.t]); await seconds(2.0); ok(not f._lid.visible, "and it can be seen"); leave(w)
