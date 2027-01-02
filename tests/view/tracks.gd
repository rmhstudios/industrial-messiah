extends "res://tests/view_spec.gd"
## Golden tracks, chariots on them and the cords one rides on.

## Through a burrow the picture goes over the ground, over the mounds at both ends and whatever stands between them, and never cuts.
func test_burrow() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; p.weapon = 0
	var O := Vector2i(30, 42)
	for q in [["belt1", ""], ["belt2", ""], ["belt1", "smelter"], ["belt3", "smelter"]]:
		O.y += 8; for x in 16: if x <= 4 or x >= 9: r.put.call("tunnel" if x in [4, 9] else q[0], O + Vector2i(x, 0))
		if q[1]: r.put.call(q[1], O + Vector2i(5, -1))
		r.go.call(0.3)
		for eyes in [true, false]: for pitch in [-0.1, -0.5]:
			if f.drift: f._stand(Vector3.ZERO)
			p.view.first_person = eyes; p.view.own_blend = float(eyes); p.view.dist = 4.4; p.pitch = pitch; p.yaw = -PI * 0.5; p.body_yaw = p.yaw; p.pos = s.terrain.at((Vector2(O) + Vector2(0.6, 0.5)) * 2.0) + Vector3.UP * 0.4; p.vel = Vector3.ZERO; r.go.call(0.6); f._into(true); r.go.call(0.3, Callable(), 1.0 / 60.0)
			var saw := {last = p.cam.global_position, most = 0.0, where = 0.0, low = INF, within = 0, deep = 0}; var mouth := (O.x + 4.5) * 2.0
			while f.drift and p.pos.x < mouth + 14.0:
				r.go.call(1.0 / 60.0, Callable(), 1.0 / 60.0); var c: Vector3 = p.cam.global_position; var d: float = c.distance_to(saw.last); saw.last = c; if d > saw.most: saw.most = d; saw.where = p.pos.x - mouth
				saw.low = minf(saw.low, c.y - s.terrain.height(c.x, c.z)); saw.within += int(p.ground.surface(c, 0.0).size() > 2); saw.deep += int(f.drift != null and f.drift.under)
			var fast: float = Data.BUILDINGS[q[0]].speed * 20.0 / 60.0; var what := "%s%s, eyes %s, looking %.1f" % [q[0], " under a machine" if q[1] else "", eyes, pitch]
			ok(saw.deep > 5 and saw.most < fast + 0.4, "%s: %.2f m in a frame at %.1f m from the mouth" % [what, saw.most, saw.where]); ok(saw.low > 0.2 and saw.within == 0, "%s: %.2f m above the ground, %d frames inside something" % [what, saw.low, saw.within])
	_leave(r); r.w.queue_free(); await get_tree().process_frame
## Head and tail change places, up to 14 m apart: whoever holds the reins glides there, over the ground and without being turned round.
## The page of a stop that is still a guess: what is clicked there waits for the number the host gives it.
## The host says nothing while it is one, as on a line. What you ask goes through Net: only then is its word known to be older than yours.
func _asked_early(w: World, s: Sim, f, new: int, pump: Callable) -> void:
	var b: Factory.B = w.fac.all[new]; var guess := Guess.TEMP + 7; var row := [guess, b.type, b.pos, b.rot, b.hp, "", ""]; var press := func(t: String) -> void: for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == t: q.pressed.emit(); return
	var part = s.parts.chariots; Net.hold = true; w.gone(new, false, true); f.stops.erase(new); w.placed(row, true); f.open(guess); await frames(2); ok(f.at == guess and w.hud.win != null, "the page of a stop nobody has confirmed"); var sent := Net.sent
	press.call("Unload"); await frames(2); press.call("Turn"); await frames(2); ok(Net.sent == sent and part.stops[new].mode == 0 and f.stops[guess][1] == 1, "asks nobody yet, and shows what was chosen: %s" % [f.stops])
	w.gone(guess, false, true); row[0] = new; w.placed(row, true); Net.hold = false; Net._ts = 1.0; await frames(3); ok(f.at == new and not f.stops.has(guess) and f.stops[new][1] == 1, "the page goes on with the real number, whatever the host says before it has heard of it: %d %s" % [f.at, f.stops]); await pump.call(30)
	ok(part.stops[new].mode == 1 and f.stops[new][1] == 1 and s.fac.all[new].rot == (row[3] + 1) % 4, "and the host has heard both: %s %d" % [part.stops[new], s.fac.all[new].rot]); w.hud.close()
	guess += 1; f._new[guess] = Vector2i(1, 1); f.stops[guess] = ["", 0, ""]; sent = Net.sent; f._ask("stop_set", [guess, "", 1, ""]); f._ask("chariot_orders", [f.list.keys()[0], [[new, 2, 30], [guess, 0, 30]]]); await frames(2); ok(not f.stops.has(guess) and f._later.is_empty() and Net.sent == sent + 1, "one that was refused is asked nothing, the rest goes out"); await pump.call(30); ok(part.list[0].orders == [[new, 2, 30]], "without it: %s" % [part.list[0].orders])
	guess += 1; var c: int = f.list.keys()[0]; f._new[guess] = Vector2i(1, 1); sent = Net.sent; f._ask("chariot_orders", [c, [[new, 2, 30], [guess, 0, 30]]]); f._ask("chariot_orders", [c, [[new, 1, 30]]]); ok(f._later.is_empty() and Net.sent == sent + 1, "newer orders take the place of those that wait"); await pump.call(30); ok(part.list[0].orders == [[new, 1, 30]], "and stay: %s" % [part.list[0].orders])
	guess += 1; f._new[guess] = Vector2i(1, 1); f._ask("stop_set", [guess, "", 1, ""]); f._named(); ok(not f.stops.has(guess) and f._later.is_empty(), "one that is taken down does not come back for a moment")
	Net.send("chariot_orders", [c, []]); await pump.call(12)
## What the window and the row of keys say of limits nobody can see.
func _told_why(w: World, f, id: int) -> void:
	var says := func(t: String) -> bool: return w.hud.win.find_children("*", "Label", true, false).any(func(l): return l.text == t and l.is_visible_in_tree())
	var kept: Array = [f.list.duplicate(true), f.stops.duplicate(true)]; var asked: int = f._asked; f._asked = 1 << 40; var stop: int = f.stops.keys()[0]; for k: int in f.stops: f.stops[k][1] = 0
	var c: Dictionary = f.list[id]; c.say = ""; c.load = {plate = Data.CHARIOT.cart * 4}; c.orders = f.stops.keys().slice(0, 2).map(func(k): return [k, 0, 30]); c.at = 0; f.open(id); await frames(3); ok(says.call("No stop unloads"), "full, and nowhere to leave it")
	c.load = {plate = 1}; await get_tree().create_timer(0.7).timeout; ok(not says.call("No stop unloads"), "not while it fills"); c.load = {plate = 800}; f.stops[f.stops.keys()[1]][1] = 1; await get_tree().create_timer(0.7).timeout; ok(not says.call("No stop unloads"), "nor with a stop that unloads")
	c.say = "Bitten, 9 s left"; for k: int in f.stops: f.stops[k][1] = 0
	await get_tree().create_timer(0.7).timeout; ok(says.call("Bitten, 9 s left"), "what the host says comes first"); var many := "%d / %d" % [Data.CHARIOT.max, Data.CHARIOT.max]
	f.open(stop); await frames(3); ok(not says.call(many), "room for more"); for i in Data.CHARIOT.max: f.list[-100 - i] = {name = "X", load = {}, orders = [], at = 0, with = 0, say = ""}
	await get_tree().create_timer(0.7).timeout; ok(says.call(many), "why there are no more"); w.hud.close(); f.list.clear(); f.list.merge(kept[0]); f.stops.clear(); f.stops.merge(kept[1]); f._asked = asked
	var was := Pad.on; for on: bool in [false, true]:
		Pad.on = on; w.hud._hint(); var t: String = w.hud.hint.text; ok("{walk} drive, steer" in t and "{auto} orders" in t and "{use} get out" in t, "all one can do at the reins: %s" % t); ok(w.hud.hint._rows.size() == 1, "in one line")
	@warning_ignore("static_called_on_instance")
	Pad.on = was; w.hud._hint(); for i in [0, 3, 8]: ok(Voice._room(0, 7, i) == 0, "voices on seat %d are not muffled" % i)
func _turned_round(_s: Sim, w: World, f, id: int) -> void:
	var p: Player = w.player; for i in 3: Net.send("chariot_cart", [id, 1])
	for i in 30: Net._process(0.05); await get_tree().process_frame
	p.yaw = 0.7; var from := p.pos; var last := from; var most := 0.0; var low := INF; var seen := false; f._rails().turn(id); var then: float = f._clock; var end := then + 8.0
	while f._clock < end and not (seen and f._turned.is_empty()):
		await get_tree().process_frame; most = maxf(most, p.pos.distance_to(last) / maxf(f._clock - then, 1.0 / 60.0) / 60.0); last = p.pos; then = f._clock; low = minf(low, p.pos.y - w.terrain.height(p.pos.x, p.pos.z)); if f._turned.has(id): seen = true
	ok(seen and last.distance_to(from) > 5.0, "it turned, and the reins are %.1f m from where they were" % last.distance_to(from)); ok(most < 0.75, "at most 0.75 m in a sixtieth of a second: %.2f" % most); ok(low > 0.4, "never in the ground: %.2f" % low); ok(absf(angle_difference(p.yaw, 0.7)) < 0.01, "you look where you looked: %.2f" % p.yaw)
	ok(f._wall.multimesh.visible_instance_count == 0, "and the fire is out")
	# once more: it turned a moment ago and does so again, and the place on the bench has been empty since a ride far away
	var again := func() -> void: var r: PackedFloat32Array = f._stood[id].duplicate(); r[4] += PI; f._stood[id] = r
	f._turned[id] = {t = 0.2, from = {8: Transform3D(Basis(), p.pos + Vector3(12, 0, 0))}, walls = [], rows = [], own = 8}; await get_tree().process_frame; last = p.pos; ok(last.distance_to(f._car(id, 0).origin) > 3.0, "on the way to the reins"); again.call(); await get_tree().process_frame
	ok(f._turned[id].t < 0.1 and p.pos.distance_to(last) < 1.0, "a second turn goes on from there: %.2f m" % p.pos.distance_to(last)); while not f._turned.is_empty(): await get_tree().process_frame
	# and in pictures that never take equally long: whoever sits there is known to have sat there, and the fire stands as long as ever
	var go := uneven_(w); var no := []; for k in 4:
		for i in k + 1: go.call()
		again.call(); go.call(); var knew: bool = f._turned.has(id) and f._turned[id].from.has(8); var t := 0.0; while f._turned.has(id) and t < 5.0: t += go.call()
		if not knew or absf(t - f.TURN.fire) > 0.06: no.append([knew, t])
	ok(no.is_empty(), "however long a picture takes, you glide, and it burns for %.2f s: %s" % [f.TURN.fire, no]); w.set_process(true); Net.set_process(true)
	f._sat[id * 16 + 1] = Transform3D(Basis(), p.pos + Vector3(120, 0, 90)); again.call(); await get_tree().process_frame; ok(f._turned.has(id) and f.use({use = "chariot", id = id, seat = 1}), "climbs on while it turns"); most = 0.0
	for i in 8: await get_tree().process_frame; most = maxf(most, p.pos.distance_to(f._car(id, 1).origin))
	ok(most < 12.0, "and is on that bench, not where it was last used: %.1f m" % most)
## Two chariots face to face: one of them is seen to rise, with fire beneath it and nobody climbing on, to pass over the other and to come down again.
func test_chariot_overhead() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("chariots"); var p: Player = w.player; var c = s.parts.chariots; var pump := func(k: int, seen: bool) -> void: for i in k: Net._process(0.05); if seen: await get_tree().process_frame
	s.credits = 1e7; p.pos = w.terrain.at(Vector2(92, 86)); s.players[1].pos = p.pos; for x in range(10, 83): s.fac.add("beacon" if x in [28, 46, 64] else "track", Vector2i(x, 40), 0)
	var a := s.fac.add("stop", Vector2i(12, 36), 1); var b := s.fac.add("stop", Vector2i(78, 36), 1); c._sync(); var l := []; for x in [37, 55]: if s.fac.rails.put(s.next_ent, x, 40, 1): l.append(c._add("Jehu" if x == 37 else "Joram", 1))
	ok(l.size() == 2, "two of them"); if l.size() < 2: leave(w); return
	l[0].orders = [[b.id, 2, 60]]; l[1].orders = [[a.id, 2, 60]]; w.free(); var d := s.views.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); await frames(3); f = w.feature("chariots"); p = w.player
	var count := 0; while count < 1200 and not l.any(func(rider): return s.ents[rider.id].state == "fly"): await pump.call(1, count % 10 == 0); count += 1
	var up: int = l.filter(func(rider): return s.ents[rider.id].state == "fly").map(func(rider): return rider.id).pop_back() if count < 1200 else 0; ok(up > 0, "one rises"); if not up: leave(w); return
	var high := func(k: int) -> float: var x: Vector3 = f._car(up, k).origin; return x.y - w.terrain.height(x.x, x.z)
	await get_tree().create_timer(1.6).timeout; var e: Dictionary = w.ents.view[up]; ok(high.call(0) > 5.0 and high.call(1) > 5.0, "chariot and cart are seen up there: %.1f and %.1f m" % [high.call(0), high.call(1)]); ok(f._was[up][0] == "fly" and f._whirls[0].emitting and f._whirls[0].position.y < f._car(up, 0).origin.y - 5.0, "it was heard, and the fire turns beneath it")
	ok(f._seat(up, 0, e) == -1 and f._seat(up, 1, e) == -1, "no place to climb on"); ok(f.seat(up, 0).origin.y > w.terrain.height(e.pos.x, e.pos.y) + 5.0, "who sits on it goes with it"); count = 0; while count < 600 and s.ents[up].state == "fly": await pump.call(1, count % 10 == 0); count += 1
	await get_tree().create_timer(2.5).timeout; ok(count < 600 and high.call(0) < 0.5 and high.call(1) < 0.5 and f._was[up][0] != "fly" and not f._whirls[0].emitting, "down again: %.1f m" % high.call(0))
	# taken apart while it is seen up there, in the fire of a turn: nothing of it stays
	while s.ents[up].state == "fly": Net._process(0.05)
	await frames(2); var end := now() + 8000; while now() < end and f._rails().height(up, 1) < 5.4: var x: PackedFloat32Array = f._rails().row(up); f._rails().hear(up, int(x[5]), x[0], 0.0, true); await get_tree().process_frame
	ok(high.call(0) > 5.0 and f._whirls[0].emitting, "up once more"); ok(f._twist.multimesh.visible_instance_count == 2, "a whirl of fire under each car"); var r: PackedFloat32Array = f._stood[up].duplicate(); r[4] += PI; f._stood[up] = r; await frames(3)
	ok(f._turned.has(up) and f._turned[up].walls.all(func(x): return x.y > 5.0), "what turns up there burns up there: %s" % [f._turned.get(up, {}).get("walls", [])]); s.request(1, "chariot_away", [up]); await pump.call(3, true); await frames(3)
	ok(not s.ents.has(up) and not f._whirls[0].emitting and f._wall.multimesh.visible_instance_count + f._twist.multimesh.visible_instance_count == 0 and f._rein.multimesh.visible_instance_count == 2, "gone, and its fire with it. One with reins is left: %d" % f._rein.multimesh.visible_instance_count); leave(w)
## Fire in the air ends however the flight ends: two at once, who joins while they are up, seen from far off, and the track torn out beneath them.
func test_chariot_whirl_ends() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var c = s.parts.chariots; s.credits = 1e7; for x in range(10, 83): s.fac.add("beacon" if x in [28, 46, 64] else "track", Vector2i(x, 40), 0)
	var a := s.fac.add("stop", Vector2i(12, 36), 1); var b := s.fac.add("stop", Vector2i(78, 36), 1); c._sync(); var l := []; for x in [37, 55]: if s.fac.rails.put(s.next_ent, x, 40, 1): l.append(c._add("Jehu" if x == 37 else "Joram", 1))
	ok(l.size() == 2, "two of them"); if l.size() < 2: leave(w); return
	l[0].orders = [[b.id, 2, 60]]; l[1].orders = [[a.id, 2, 60]]; var count := 0; while count < 1200 and not l.any(func(r): return s.ents[r.id].state == "fly"): Net._process(0.05); count += 1
	for i in 30: Net._process(0.05)
	var up: int = l.filter(func(r): return s.ents[r.id].state == "fly").map(func(r): return r.id).pop_back() if count < 1200 else 0; ok(up > 0, "one is up"); if not up: leave(w); return
	w.free(); var at: Vector2 = s.ents[up].pos + Vector2(0, 14); s.players[1].pos = Vector3(at.x, 0, at.y); var d := s.views.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); var f = w.feature("chariots"); Net.set_process(false)   # from here on the host goes on only when it is told to, however slow this machine is
	var fires := func() -> Array: return [f._twist.multimesh.visible_instance_count, int(f._whirls[0].emitting) + int(f._whirls[1].emitting)]
	var hold := func(ids: Array, done: Callable) -> void: var k := 0; while k < 400 and not done.call(): k += 1; for id: int in ids: var x: PackedFloat32Array = f._rails().row(id); if x: f._rails().hear(id, int(x[5]), x[0], 0.0, true); await get_tree().process_frame
	for i in 10: Net._process(0.05); await get_tree().process_frame
	await hold.call([up], func(): return f._rails().height(up, 0) > 5.0 and fires.call() == [2, 1]); ok(f._rails().height(up, 0) > 5.0 and fires.call() == [2, 1], "who joins sees it up there: %s" % [fires.call()])
	await hold.call([l[0].id, l[1].id], func(): return fires.call() == [4, 2]); ok(fires.call() == [4, 2], "two at once, a whirl under each car: %s" % [fires.call()])
	var p: Player = w.player; var back := p.pos; p.pos = w.terrain.at(Vector2(back.x, back.z + 340.0)); await frames(4); ok(w.cam_pos().distance_to(back) > 310.0 and fires.call() == [0, 0], "from far off none: %s" % [fires.call()]); p.pos = back; await frames(4)
	var other: int = l.filter(func(r): return r.id != up)[0].id; var way: float = signf(s.ents[other].pos.x - s.ents[up].pos.x)   # right above the other it would hang there until there is track again
	count = 0; while count < 600 and (s.ents[up].pos.x - s.ents[other].pos.x) * way < 4.0: Net._process(0.05); count += 1
	ok(s.ents[up].state == "fly", "past the other, and still in the air")
	for x in range(10, 83): var t: Factory.B = s.fac.at(Vector2i(x, 40)); if t: s.construction.destroy(t, true)
	count = 0; while count < 1200 and l.any(func(r): return s.ents[r.id].state == "fly"): Net._process(0.05); count += 1; if count % 10 == 0: await get_tree().process_frame
	ok(count < 1200, "no track, so it came down"); count = 0; while count < 400 and not (fires.call() == [0, 0] and f._rails().height(up, 0) == 0.0): Net._process(0.05); count += 1; await get_tree().process_frame
	Net.set_process(true)
	ok(fires.call() == [0, 0] and f._rails().height(up, 0) == 0.0, "and its fire is out: %s" % [fires.call()]); leave(w)
## On the day of rest, and while its fire burns low, a chariot under your reins stays where the host has it, and the screen says for how long.
func test_chariot_reins_rest() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var c = s.parts.chariots; var f = w.feature("chariots"); var p: Player = w.player; s.credits = 1e7; s.raid_t = 1e9; var pump := func(k: int) -> void: for i in k: Net._process(0.05); if i % 5 == 0: await get_tree().process_frame
	s.players[1].pos = w.terrain.at(Vector2(60, 86)); p.pos = s.players[1].pos; s.request(1, "line", ["track", range(40).map(func(x): return [Vector2i(10 + x, 40), 0])]); s.request(1, "build", ["stop", Vector2i(12, 36), 1]); await pump.call(30); s.request(1, "chariot_buy", [f.stops.keys()[0]]); await pump.call(30); ok(c.list.size() == 1, "one"); if c.list.is_empty(): leave(w); return
	var id: int = c.list[0].id; p.pos = f.seat(id, 8).origin + Vector3(0, 0, 2.5); s.players[1].pos = p.pos; f.use({use = "chariot", id = id, seat = 8}); await pump.call(10); ok(f.mine() == id and s.players[1].seat == 8, "at the reins")
	for why in ["rest", "low"]:
		if why == "rest": s.parts.sabbath.begin()
		else: s.parts.sabbath.finish(false); c.list[0].low = 50.0
		await pump.call(30); await frames(2); var at: float = f._rails().row(id)[0]; var held := InputEventKey.new(); held.physical_keycode = KEY_W; held.keycode = KEY_W; held.pressed = true; Input.parse_input_event(held); await get_tree().create_timer(1.2).timeout; await pump.call(10); await frames(3)
		ok(f._pull[0] == 1.0, "%s: pulled: %s" % [why, f._pull]); var row_now: PackedFloat32Array = f._rails().row(id); ok(absf(row_now[0] - at) < 0.1 and row_now[1] == 0.0, "%s: it stands: %.2f m on, %.1f m/s" % [why, row_now[0] - at, row_now[1]]); ok(("Rests for another" in f.hint()) == (why == "rest"), "%s: %s" % [why, f.hint()])
		held = held.duplicate(); held.pressed = false; Input.parse_input_event(held); await frames(2)
	c.list[0].low = 0.0; await pump.call(10); ok(f._rails().row(id).size() > 0 and s.ents[id].state != "low", "and again as ever"); leave(w)
## Golden tracks and chariots on the player's side: each piece lies where its neighbours ask it to, what is bought is drawn, one climbs on
## at once and is driven off the track by nobody's word but one's own, and each page of the window stands.
func test_chariots_seen() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("chariots"); var p: Player = w.player; var from := Vector2i(20, 40); var pump := func(k: int) -> void: for i in k: Net._process(0.05); await get_tree().process_frame
	s.credits = 1e7; p.pos = w.terrain.at(Vector2(60, 86)); s.players[1].pos = p.pos; ok(f.page().is_empty(), "no page before there is anything")
	Net.send("line", ["track", range(20).map(func(x): return [from + Vector2i(x, 0), 0])]); Net.send("line", ["track", range(1, 5).map(func(y): return [from + Vector2i(9, y), 1])]); Net.send("build", ["stop", from + Vector2i(2, -4), 1]); Net.send("build", ["beacon", from + Vector2i(14, 0), 0]); await pump.call(30)   # what is yours comes once a second
	var shapes := {}; for b: Factory.B in w.fac.all.values(): if b.kind in Factory.RAILS: var k: String = w.builds.shape(b); shapes[k] = shapes.get(k, 0) + 1
	ok(shapes == {track = 20, track_end = 3, track_switch = 1}, "a line, three ends and a switch: %s" % shapes); ok(f.stops.size() == 1, "the stop has a name: %s" % f.stops)
	if f.stops.is_empty(): leave(w); return
	Net.send("chariot_buy", [f.stops.keys()[0]]); await pump.call(30); ok(f.list.size() == 1, "one chariot: %s" % f.list); if f.list.is_empty(): leave(w); return
	var id: int = f.list.keys()[0]; ok(f._mm.map(func(m): return m.multimesh.visible_instance_count).slice(0, 6) == [1, 2, 2, 8, 1, 2], "a car, two horses with four legs each, a cart, four wheels: %s" % [f._mm.map(func(m): return m.multimesh.visible_instance_count)])
	for count in [0, 1, 8]: var x: Transform3D = f.seat(id, count); ok(x.is_finite() and absf(x.origin.z - 81.0) < 1.0 and x.origin.y > w.terrain.height(x.origin.x, x.origin.z), "seat %d is on the track: %s" % [count, x.origin])
	p.pos = f.seat(id, 8).origin + Vector3(0, 0, 2.5); s.players[1].pos = p.pos; ok(f.use({use = "chariot", id = id, seat = 8}) and p.on == id and f.mine() == id, "at the reins at once"); await pump.call(6); ok(p.on == id, "and the host agrees")
	ok(f.command("auto") and w.hud.tab == "chariots" and f.at == id, "its page"); await frames(3); f._adding = true; f._again(); await frames(3); ok(is_instance_valid(w.hud.win), "choosing a stop"); f._show(f.stops.keys()[0]); await frames(3); ok(is_instance_valid(w.hud.win) and f.at != id, "the stop's page"); w.hud.close()
	var had: Array = s.fac.all.keys(); Net.send("build", ["stop", from + Vector2i(12, -4), 1]); var new: int = s.fac.all.keys().filter(func(q): return not had.has(q))[0]; for i in 20: if not w.fac.all.has(new): await pump.call(1)
	Net.hold = true; f.stops.erase(new); f.open(new); await frames(3); Net.hold = false; ok(f.at == new and is_instance_valid(w.hud.win) and w.hud.making.win.get_meta("first").get_child(0).get_child(1).text == Data.BUILDINGS.stop.name, "a stop that has no name yet shows its own page"); await pump.call(30); ok(f.at == new and f.stops[new][0] in Data.STOP_NAMES, "and keeps it: %s" % f.stops); w.hud.close()
	await _asked_early(w, s, f, new, pump)
	await _told_why(w, f, id)
	var knew := [f.list.size(), f.stops.size(), f.at]; f.rehearse(true); ok(f.list.size() == 1 and f.stops.size() == 1 and f._sham != null, "something to show behind the loading cover"); w.hud.rehearse("chariots"); f.rehearse(false); ok(knew == [f.list.size(), f.stops.size(), f.at] and f._sham == null and w.hud.win == null, "and nothing of it stays: %s" % [knew])
	await _turned_round(s, w, f, id)
	w.free(); var d := s.views.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); await frames(3); f = w.feature("chariots"); ok(w.builds.posts.size() == 1 and f.list.size() == 1 and f._mm[0].multimesh.visible_instance_count == 1, "who comes later sees the lamp and the chariot too: %s %s" % [w.builds.posts.size(), f.list]); leave(w)

## One list of orders for several chariots: taken and given up in the window, seen at once while the host says nothing, and asked in the order it was meant.
func test_chariot_share_seen() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("chariots"); var c = s.parts.chariots; var pump := func(k: int) -> void: for i in k: Net._process(0.05); await get_tree().process_frame
	var press := func(t: String) -> bool:
		for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == t and q.is_visible_in_tree() and not q.is_queued_for_deletion(): q.pressed.emit(); return true
		return false
	var says := func(t: String) -> bool: return w.hud.win.find_children("*", "Label", true, false).any(func(l): return l.text == t and l.is_visible_in_tree())
	s.credits = 1e7; s.players[1].pos = w.terrain.at(Vector2(60, 86)); w.player.pos = s.players[1].pos
	s.request(1, "line", ["track", range(40).map(func(i): return [Vector2i(10 + i, 40), 0])]); for x in [12, 42]: s.request(1, "build", ["stop", Vector2i(x, 36), 1])
	for x in [20, 30]: s.request(1, "build", ["beacon", Vector2i(x, 40), 0])
	await pump.call(30); s.request(1, "chariot_buy", [s.fac.at(Vector2i(12, 36)).id]); for x in [28, 38]: ok(s.fac.rails.put(s.next_ent, x, 40, 1), "room"); c._add(c.free_name(Data.CHARIOT_NAMES, c._names(c.list)), 1)
	ok(c.list.size() == 3, "three"); if c.list.size() != 3: leave(w); return
	var x: int = c.list[0].id; var y: int = c.list[1].id; var z: int = c.list[2].id; var a: int = s.fac.at(Vector2i(12, 36)).id; var b: int = s.fac.at(Vector2i(42, 36)).id
	await pump.call(30); f.open(y); await frames(3); ok(not press.call("Copy orders"), "nobody has orders to give")
	s.request(1, "chariot_orders", [x, [[a, 2, 5], [b, 2, 5]]]); await pump.call(30); f.open(y); await frames(3); ok(press.call("Copy orders"), "somebody has"); await frames(3); var mine: String = f.list[x].name
	ok(says.call(mine) and says.call("Bethel, Shiloh") and not press.call("Add a stop"), "who, and where it goes, in place of the stops to add")
	# seen at once, while the host says nothing
	Net.hold = true; ok(press.call("Share"), "share"); await frames(3); ok(f.list[y].with == 1 and f.list[x].with == 1 and f.list[y].orders == f.list[x].orders and not is_same(f.list[y].orders, f.list[x].orders), "at once: %s" % f.list[y]); ok(says.call("Shared with " + mine) and not press.call("Copy orders"), "and said so, with nothing left to copy")
	f._edit(y, func(rows): rows.remove_at(0)); ok(f.list[x].orders == [[b, 2, 5]] and f.list[y].orders == [[b, 2, 5]], "a change shows for both: %s" % [f.list[x].orders])
	Net.hold = false; Net._ts = 1.0; await pump.call(30); ok(c.of(x).with == 1 and c.of(y).with == 1 and c.of(x).orders == [[b, 2, 5]] and c.of(y).orders == [[b, 2, 5]] and f.list[y].with == 1 and f.list[y].orders == [[b, 2, 5]] and f.list[y].at == c.of(y).at, "the host agrees: %s %s" % [c.of(y).orders, f.list[y]])
	f.open(y); await frames(3); Net.hold = true; ok(press.call("Own orders"), "own"); await frames(3); ok(f.list[x].with == 0 and f.list[y].with == 0 and f.list[y].orders == [[b, 2, 5]], "on its own at once, and so is the other")
	Net.hold = false; Net._ts = 1.0; await pump.call(30); ok(c.of(x).with == 0 and c.of(y).with == 0 and f.list[y].with == 0, "the host too")
	f.open(z); await frames(3); press.call("Copy orders"); await frames(3); Net.hold = true; ok(press.call("Copy"), "copy"); await frames(3); ok(f.list[z].orders == [[b, 2, 5]] and f.list[z].with == 0, "a copy at once: %s" % [f.list[z].orders]); Net.hold = false; Net._ts = 1.0; await pump.call(30); ok(c.of(z).orders == [[b, 2, 5]] and c.of(z).with == 0, "and there")
	w.hud.close()
	# orders that wait for a stop's number are not overtaken, and do not overtake
	var guess := Guess.TEMP + 7; f._new[guess] = Vector2i(1, 1); f.stops[guess] = ["", 0, ""]; var sent := Net.sent
	f._order(x, [[a, 2, 30], [guess, 2, 30]]); f._copy(z, x, false); ok(f._later.map(func(q): return q[0]) == ["chariot_orders", "chariot_copy"] and Net.sent == sent, "the copy waits behind them: %s" % [f._later])
	f._order(x, [[a, 1, 30]]); f._order(x, [[a, 0, 30]]); ok(f._later.map(func(q): return q[0]) == ["chariot_orders", "chariot_copy", "chariot_orders"] and f._later[2][1][1] == [[a, 0, 30]] and Net.sent == sent, "newer orders wait behind the copy, and only they replace each other: %s" % [f._later])
	f._own(z); ok(f._later.size() == 4 and Net.sent == sent, "so does leaving"); f._named(); ok(f._later.is_empty() and Net.sent == sent + 4, "all go out"); await pump.call(30); ok(c.of(z).orders == [[a, 2, 30]] and c.of(x).orders == [[a, 0, 30]], "in the order they were asked: %s %s" % [c.of(z).orders, c.of(x).orders])
	# the last word counts for all who share
	f._copy(y, x, true); await pump.call(30); guess += 1; f._new[guess] = Vector2i(1, 1); f.stops[guess] = ["", 0, ""]; sent = Net.sent; f._order(x, [[b, 2, 30], [guess, 2, 30]]); f._order(y, [[b, 1, 30], [guess, 2, 30]]); ok(f._later.size() == 1 and f._later[0][1][0] == y, "the other's newer ones take their place: %s" % [f._later])
	f._order(y, [[b, 0, 30]]); ok(f._later.is_empty() and Net.sent == sent + 1, "and newest ones that need not wait go at once"); await pump.call(30); ok(c.of(x).orders == [[b, 0, 30]] and c.of(y).orders == [[b, 0, 30]], "and stay: %s" % [c.of(x).orders])
	leave(w)

# ---------------------------------------------------------------- the scarlet cord
## A world with a post on each of these tiles, tied one after the other, in which nothing moves by itself: [world, you, the feature, its rules].
func cords_(l: Array) -> Array:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var c: Cords = s.parts.cords
	for t: Vector2i in l: s.players[1].pos = s.terrain.at(Vector2(t) * 2.0 + Vector2(1, 4)); Net.send("build", ["cord", t, 0]); ok(s.fac.at(t) != null, "a post at %s" % t)
	c.sync(); c.ties.clear(); for i in l.size() - 1: c.ties[Cords.key(l[i], l[i + 1])] = true
	c._tell(); await frames(3); for count: Node in [w, w.player, w.ents, Net]: count.set_process(false)
	w.figs.set_process(false); var f = w.feature("cords"); ok(f.lines.size() == l.size() - 1, "the cords: %d" % f.lines.size()); return [w, w.player, f, c]
## You beneath a cord, looking along it.
func under_(w: World, p: Player, a: Vector2i, b: Vector2i, u: float) -> void:
	var x := Vector2(a) * 2.0 + Vector2.ONE; var y := Vector2(b) * 2.0 + Vector2.ONE; p.unbind(); p.pos = w.terrain.at(x.lerp(y, u)); p.vel = Vector3.ZERO; p.grounded = true; p.yaw = atan2(-(y - x).x, -(y - x).y); p.body_yaw = p.yaw; p.pitch = 0.0
const LINE: Array[Vector2i] = [Vector2i(18, 24), Vector2i(38, 24), Vector2i(38, 42)]
func test_cord_ride() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; ok(Cords.HANG == Figures.HANG, "the rules know the same number"); var go := func(sec: float, dt := 1.0 / 60.0) -> void: for i in roundi(sec / dt): p.tick(dt); f.step(dt)
	under_(w, p, LINE[0], LINE[1], 0.3); go.call(0.05); ok(p.target.get("use", "") == "cord_hold" and p.target.text == "Take hold", "under a cord: %s" % [p.target]); var from := p.pos; p.deeds.command("use"); ok(p.bound and p.manner == Figures.HANG and p.guide.is_valid() and f.busy(), "it takes hold at once"); p.tick(1.0 / 60.0); ok(p.pos.distance_to(from) < 0.5, "and is drawn up, not thrown: %.2f" % p.pos.distance_to(from))
	go.call(0.6); var c: Vector3 = f.near(p.pos + Vector3.UP * 1.2)[2]; ok(absf(c.y - p.pos.y - Data.CORD.hang) < 0.1 + f._legs and p.anim & 31 == Figures.HANG, "hangs below it: %.2f" % (c.y - p.pos.y)); ok(p.vel.x > 11.0 and p.ground_speed > 11.0 and absf(p.vel.z) < 0.5, "goes the way it looks: %s" % p.vel); go.call(0.5); ok(absf(p.ground_speed - 14.0) < 1.5, "at 14 m/s: %.1f" % p.ground_speed)
	# over the post onto the next one, looking there
	p.yaw = atan2(0.0, -1.0); var worst := 0.0; var bend := 0.0; var was := p.pos; var post := Vector2(LINE[1]) * 2.0 + Vector2.ONE; var close := INF
	for i in 150: p.tick(1.0 / 60.0); f.step(1.0 / 60.0); worst = maxf(worst, p.pos.distance_to(was)); bend = maxf(bend, absf(p.pos.y - was.y)); was = p.pos; close = minf(close, Vector2(p.pos.x, p.pos.z).distance_to(post)); if p.pos.z > post.y + 12.0: break
	ok(f._key == Cords.key(LINE[1], LINE[2]) and p.vel.z > 11.0, "it goes over to the other cord: %s" % p.vel); ok(worst < 0.5 and bend < 0.12, "without a jump: %.2f, %.2f up or down" % [worst, bend]); ok(close > 0.3, "and round the post: %.2f" % close)
	# letting go keeps it all
	var v := p.vel; p.deeds.command("jump"); ok(not p.bound and p.manner == 0 and not p.guide.is_valid() and not f.busy(), "a leap ends it"); ok(Vector2(p.vel.x - v.x, p.vel.z - v.z).length() < 0.01 and is_equal_approx(p.vel.y, maxf(v.y, 0.0) + Data.CORD.leap) and not p.grounded, "with all the speed: %s, %s" % [v, p.vel]); p.tick(1.0 / 60.0); f.step(1.0 / 60.0); ok(p.target.get("use", "") != "cord_hold", "nor is it offered in the same breath")
	go.call(0.3); ok(p.target.get("use", "") == "cord_hold" or p.grounded, "but soon, also in the air"); go.call(2.0)
	# at the last post, or with nothing ahead, one flies on
	under_(w, p, LINE[1], LINE[2], 0.7); f.hold(Cords.key(LINE[1], LINE[2]), 0.7 if LINE[1] < LINE[2] else 0.3); for i in 200: p.tick(1.0 / 60.0); f.step(1.0 / 60.0); if not p.bound: break
	ok(not p.bound and p.vel.z > 11.0 and absf(p.pos.z - LINE[2].y * 2.0 - 1.0) < 1.0, "at the end it lets go with its speed: %s at %s" % [p.vel, p.pos]); go.call(2.0)
	# who takes hold at the last post looking out
	under_(w, p, LINE[2], LINE[1], 0.02); p.yaw += PI; f._free = 0.0; go.call(0.02); f.hold(Cords.key(LINE[1], LINE[2]), 0.98); go.call(0.3); ok(p.bound and p.vel.z < -5.0, "goes back along it: %s" % p.vel)
	# pulling back turns one round
	var z := p.vel.z; p.yaw = PI; key_(KEY_W, true); await frames(1); go.call(0.2); ok(p.bound and p.vel.z < 0.0 and p.vel.z > z + 3.0, "against the way it brakes: %s" % p.vel); go.call(0.5); ok(p.bound and p.vel.z > 4.0, "and turns: %s" % p.vel); key_(KEY_W, false); await frames(1); f.let_go(true)
	Net.set_process(true); leave(w)
## What ends it: the cord is gone, a fall, a blow, something in the way.
func test_cord_ends() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; var rules: Cords = h[3]; var go := func(sec: float) -> void: for i in roundi(sec * 60.0): p.tick(1.0 / 60.0); f.step(1.0 / 60.0)
	var k := Cords.key(LINE[0], LINE[1]); var up := func() -> void: under_(w, p, LINE[0], LINE[1], 0.2); f.hold(k, 0.2); go.call(0.5)
	up.call(); ok(p.bound, "rides"); var v := p.vel; w.on_message("cords", Cords.flat({Cords.key(LINE[1], LINE[2]): true})); f.step(0.0); p.tick(1.0 / 60.0); ok(not p.bound and p.manner == 0 and p.vel.x > 10.0 and absf(p.vel.y - v.y) < 1.0, "the cord is gone, the speed is not: %s" % p.vel); go.call(1.5); w.on_message("cords", Cords.flat(rules.ties)); f.step(0.0)
	up.call(); p.flight.fling(Vector3(0, 6, 9)); go.call(0.1); ok(f._key == Vector4i.ZERO and p.tumbling and p.bound, "whoever is thrown falls off"); go.call(3.0); ok(not p.tumbling and not p.bound, "and lands")
	up.call(); p.fall(); go.call(0.1); ok(f._key == Vector4i.ZERO and not p.guide.is_valid() and p.dead, "whoever falls lets go"); p.dead = false
	up.call(); p.seating.be_held(0, 0, p.pos); p.on = 0; p.unbind(); go.call(0.1); ok(not f.busy(), "whoever is taken somewhere else too")
	# a post that is taken down
	up.call(); w.gone(w.fac.at(LINE[1]).id, true); f.step(0.0); p.tick(1.0 / 60.0); ok(not p.bound and f.lines.is_empty(), "the post is gone"); w.placed([Net.sim.fac.at(LINE[1]).id, "cord", LINE[1], 0, 80.0, "", ""], false); f.step(0.0); go.call(2.0)
	# full hands
	under_(w, p, LINE[0], LINE[1], 0.5); go.call(0.05); ok(p.target.get("use", "") == "cord_hold", "with empty hands"); p.tools.armful = 7; f.hold(k, 0.5); ok(not p.bound and f.aim(p.cam.global_position, p.fwd()).is_empty(), "not with full ones"); p.tools.armful = 0; p.tools.extra = 3; ok(f.aim(p.cam.global_position, p.fwd()).is_empty(), "nor with a load"); p.tools.extra = 0
	# from the water
	p.swims = true; ok(f.aim(p.cam.global_position, p.fwd()).get("use", "") == "cord_hold", "but out of the water"); f.hold(k, 0.5); ok(p.bound, "it takes you"); go.call(0.3); ok(p.bound, "and you ride"); p.deeds.command("use"); ok(not p.bound, "the use key lets go as well"); ok(not p.swims, "and out of the water nobody swims")
	# a machine in the way: over a low one with the legs drawn up, before a high one one drops
	var low := Vector2i(28, 24); w.placed([900001, "port", low, 0, 80.0, "", ""], false); up.call(); var clear := true; var over := false
	for i in 90: p.tick(1.0 / 60.0); f.step(1.0 / 60.0); if Factory.tile(p.pos) == low: over = true; clear = clear and p.pos.y >= w.fac.at(low).data.xf.origin.y + Data.TOP.port
	ok(over and clear and p.bound, "over a wellhouse: %s %s %s" % [over, clear, p.bound]); f.let_go(false); w.gone(900001, false, true); w.placed([900002, "silo", Vector2i(27, 23), 0, 500.0, "", ""], false); up.call(); var inside := false
	for i in 120: p.tick(1.0 / 60.0); f.step(1.0 / 60.0); var b: Factory.B = w.fac.at(Factory.tile(p.pos)); inside = inside or b != null and b.type == "silo" and p.pos.y < b.data.xf.origin.y + 5.5 and w.solid.caught(p.pos, Solid.STEP)
	ok(not p.bound and not inside and p.pos.x < 54.6, "a granary stops you, and you are not in it: %s" % p.pos); under_(w, p, LINE[0], LINE[1], 0.52); p.grounded = false; ok(f.near(p.pos + Vector3.UP * 1.2).is_empty() or f.near(p.pos + Vector3.UP * 1.2)[1] < 0.42, "nor can one take hold there"); Net.set_process(true); leave(w)
## The same ride however many pictures there are, and however fast one comes.
func test_cord_smooth() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; var k := Cords.key(LINE[0], LINE[1]); var got := []
	for fps: float in [30.0, 60.0, 144.0, 240.0]:
		under_(w, p, LINE[0], LINE[1], 0.1); p.vel = Vector3(21, 0, 0); f.hold(k, 0.1); var left := 1.4
		while left > 0.0001: var dt := minf(left, 1.0 / fps); left -= dt; f._glide(dt); if not p.bound: break
		got.append([p.pos, p.vel]); ok(p.bound, "still on it at %d" % fps); f.let_go(false)
	for i in 3: ok((got[i][0] as Vector3).distance_to(got[3][0]) < 0.6 and (got[i][1] as Vector3).distance_to(got[3][1]) < 0.5, "as at 240: %s, %s" % [got[i], got[3]])
	ok(got[3][0].x > 37.0 + 4.0 + 25.0, "who comes fast stays fast: %s" % [got[3]])
	# 60 m/s over a post
	under_(w, p, LINE[0], LINE[1], 0.1); p.vel = Vector3(60, 0, 0); f.hold(k, 0.1); p.yaw = PI; for i in 40: f._glide(1.0 / 30.0); if not p.bound: break
	ok(not p.bound and p.vel.length() > 45.0 and p.vel.z > 45.0, "60 m/s, round a corner and off its end: %s" % p.vel); Net.set_process(true); leave(w)
## With the key ahead held, and the one for jumping: off the end of a ride, letting go anywhere near a post and falling past one, nobody climbs onto the thin air above it.
func test_cord_posts() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; var k := Cords.key(LINE[1], LINE[2]); var end := Vector2(LINE[2]) * 2.0 + Vector2.ONE; var over := []; key_(KEY_W, true); key_(KEY_SPACE, true); Input.flush_buffered_events(); ok(p.walk.wish().length() > 0.9, "the keys are down")
	for i in 12:
		under_(w, p, LINE[1], LINE[2], 0.6); f.hold(k, 0.6 if LINE[1] < LINE[2] else 0.4)
		for j in 260:
			p.tick(1.0 / 60.0); f.step(1.0 / 60.0); if p.climbing.way_over: over.append(["ride", i, p.pos]); break
			if p.bound and i and p.pos.z > end.y - i * 0.4: f.let_go(i % 2 == 0)
			if not p.bound and p.pos.z > end.y + 3.0: break
	for i in 60:   # past it, falling
		var d := Vector2.from_angle(i * 0.7); under_(w, p, LINE[1], LINE[2], 0.6); var c := end - d * (0.6 + i % 3 * 0.3); p.pos = Vector3(c.x, w.terrain.height(end.x, end.y) + 1.6 + i % 10 * 0.25, c.y); p.vel = Vector3(d.x * 3.0, -2.0, d.y * 3.0); p.grounded = false; p.yaw = atan2(-d.x, -d.y)
		for j in 30: p.tick(1.0 / 60.0); if p.climbing.way_over: over.append(["fall", i, p.pos]); break
	key_(KEY_W, false); key_(KEY_SPACE, false); ok(over.is_empty(), "there is nothing to stand on: %d, %s" % [over.size(), over.slice(0, 5)]); Net.set_process(true); leave(w)
## At 60 m/s and few pictures a second a wall across the cord stops whoever hangs on it as at 14. A horn that was about to be planted is forgotten.
func test_cord_wall() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; var k := Cords.key(LINE[0], LINE[1]); var t := LINE[0] + Vector2i(12, 0); w.fac.add("panel", t, 0); w.fac.add("floor", t, 0); var through := []
	for fast: float in [14.0, 33.0, 60.0]: for fps: float in [12.0, 20.0, 30.0, 60.0]: for i in 6:
		under_(w, p, LINE[0], LINE[1], 0.1); p.vel = Vector3(fast, 0, 0); f.hold(k, 0.1 + i * 0.004)
		for j in 200: f._glide(1.0 / fps); if not p.bound or p.pos.x > t.x * 2.0 + 4.0: break
		if p.pos.x > t.x * 2.0: through.append([fast, fps, i, p.pos.x - t.x * 2.0])
		f.let_go(false)
	ok(through.is_empty(), "nobody through a wall: %d, %s" % [through.size(), through.slice(0, 6)])
	under_(w, p, LINE[0], LINE[1], 0.1); p.tools.stake = Vector2i(20, 25); p.tools.kneel_t = 0.9; p.blade.due = 0.3; p.tools.do_t = 0.4; p.dodge_t = 0.3; f.hold(k, 0.1); ok(p.tools.stake.x == 9999 and p.tools.kneel_t == 0.0 and p.blade.due < 0.0 and p.tools.do_t == 0.0 and p.dodge_t == 0.0, "the hands are full"); f.let_go(false); Net.set_process(true); leave(w)
## Up and down a slope.
func test_cord_slope() -> void:
	var w := world(true); await frames(2); var t := w.terrain; var pair := []
	for i in 6000:
		var a := Vector2i(Vector2.from_angle(i * 2.4) * (50.0 + i * 0.03)); var b := a + Vector2i(Vector2.from_angle(i * 0.7) * 24.0); if w.fac.can_place("cord", a) != "" or w.fac.can_place("cord", b) != "": continue
		var x := Cords.ring(w.fac, a); var y := Cords.ring(w.fac, b); if y.y - x.y < 7.0 or Cords.bars(t, x, y) != "": continue
		pair = [a, b]; break
	ok(pair.size() == 2, "a slope"); if pair.is_empty(): leave(w); return
	leave(w); var h: Array = await cords_(pair); w = h[0]; var p: Player = h[1]; var f = h[2]; var k := Cords.key(pair[0], pair[1]); var at := func(q: float) -> float: return q if Vector2i(k.x, k.y) == pair[0] else 1.0 - q
	under_(w, p, pair[0], pair[1], 0.1); f.hold(k, at.call(0.1)); for i in 90: if p.bound: f._glide(1.0 / 60.0)
	var up := p.vel.length(); ok(p.vel.y > 0.5 and up >= 7.9 and up < 13.9, "slower uphill, never too slow: %.1f" % up); if p.bound: f.let_go(false)
	under_(w, p, pair[1], pair[0], 0.1); f.hold(k, at.call(0.9)); for i in 90: if p.bound: f._glide(1.0 / 60.0)
	ok(p.vel.y < 0.0 and p.vel.length() > 15.0, "faster downhill: %.1f" % p.vel.length()); Net.set_process(true); leave(w)
## Tying by hand, and what a guest sees of it before the host has said a word.
func test_cord_tie() -> void:
	var h: Array = await cords_(LINE); var w: World = h[0]; var p: Player = h[1]; var f = h[2]; var rules: Cords = h[3]; var s := Net.sim; var tile := func(t: Vector2i) -> void: var q := w.terrain.at(Vector2(t) * 2.0 + Vector2(1.0, 3.2)); p.pos = q; s.players[1].pos = q; p.vel = Vector3.ZERO; p.grounded = true; p.yaw = 0.0; p.pitch = -0.35; for i in 4: p.tick(1.0 / 60.0); f.step(1.0 / 60.0)
	p.view.own_blend = 1.0; tile.call(LINE[0]); ok(p.target.get("use", "") == "cord_from" and p.target.text == "Tie a cord", "at the foot of a post: %s" % [p.target]); p.deeds.command("use"); ok(f.busy() and f.hint() != "", "a cord in the hand"); f.step(0.0); ok(f._dream.multimesh.visible_instance_count == 1, "it is seen")
	tile.call(LINE[0]); ok(p.target.get("use", "") == "cord_end", "at the same one it can be left"); tile.call(LINE[2]); ok(p.target.get("use", "") == "cord_tie", "at another it can be tied: %s" % [p.target]); p.deeds.command("use"); f.step(0.0); ok(rules.ties.size() == 3 and f.lines.size() == 3 and not f.busy(), "and is")
	tile.call(LINE[2]); p.deeds.command("use"); ok(f.busy(), "from the other end"); tile.call(LINE[0]); ok(p.target.get("use", "") == "cord_untie", "the same way it comes off: %s" % [p.target]); p.deeds.command("use"); f.step(0.0); ok(rules.ties.size() == 2 and f.lines.size() == 2, "untied")
	tile.call(LINE[0]); p.deeds.command("use"); ok(f.busy(), "again"); p.deeds.press(); ok(not f.busy(), "a click lets it lie"); p.deeds.release()
	# a guest: seen at once, taken back when the host says no
	Net.sim = null; f._want(Cords.key(LINE[0], LINE[2]), true); f.step(0.0); ok(f.lines.size() == 3, "seen before it is true"); w.my_stat()[Rows.Crew.SEQ] = Net.sent; f.state({}); for i in 40: f.step(1.0 / 60.0)
	ok(f.lines.size() == 2 and f._wish.is_empty(), "and gone when the host has done nothing about it"); f._want(Cords.key(LINE[0], LINE[1]), false); f.step(0.0); ok(f.lines.size() == 1, "the same for one that is untied"); f._wish.clear(); f._due = true; f.step(0.0)
	w.placed([Guess.TEMP + 5, "cord", Vector2i(28, 34), 0, 80.0, "", ""], false); f.step(0.0); ok(f.lines.size() == 3, "a post of yours is tied at once"); w.gone(Guess.TEMP + 5, false, true); f.step(0.0); ok(f.lines.size() == 2, "and goes with its cord"); Net.sim = s
	# the ghost says to which
	f._wish.clear(); p.pos = w.terrain.at(Vector2(57, 74)); p.builder.build = "cord"; p.builder.why = ""; p.builder.path = [[Vector2i(28, 34), 0]]; f._dreams(); ok(f._dream.multimesh.visible_instance_count == 1, "a ghost cord"); p.builder.path = [[Vector2i(-200, 34), 0]]; f._dreams(); ok(f._dream.multimesh.visible_instance_count == 0, "none where there is nobody to tie to"); p.builder.build = ""
	# nobody walks through it
	var c := Vector2(LINE[0]) * 2.0 + Vector2.ONE; ok(f.round(c + Vector2(0.1, 0), 0.3).distance_to(c) > 0.45 and f.round(c + Vector2(0.9, 0), 0.3) == c + Vector2(0.9, 0), "round the stem"); Net.set_process(true); leave(w)
