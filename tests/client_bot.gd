extends Node
## Plays through the real client: synthesized key and mouse events, camera aim, build ghosts, windows.
## `--bot opening` walks the first objectives. `--bot net` wanders and builds beside seven others, then reports.
## `--bot feel` measures what a player on a bad line notices: how long actions take and how evenly others move.

var w: World; var mode := ""; var out := ""; var log_: Array = []; var t := 0.0
func _ready() -> void: call_deferred("run")
func _process(dt: float) -> void: t += dt
func run() -> void:
	var ok := false
	if mode == "opening": ok = await opening()
	elif mode == "feel": ok = await feel()
	elif mode == "greet": await until(func(): return not w.hud.askers.is_empty(), 90.0); await wait(0.5); await tap(KEY_Y); return
	else: ok = await net()
	print("BOT %s %s" % [mode, "OK" if ok else "FAILED"]); for l in log_: print("  ", l)
	await wait(0.3); get_tree().quit(0 if ok else 1)
func note(s: String) -> void: log_.append("%6.1f s  %s" % [t, s])
func wait(s: float) -> void:
	var e := t + s; while t < e: await get_tree().process_frame
func key(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
func tap(k: Key) -> void: key(k, true); await get_tree().process_frame; key(k, false); await get_tree().process_frame
func mouse(down: bool, b := MOUSE_BUTTON_LEFT) -> void: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.position = Vector2(200, 200); w.player._unhandled_input(e)
func until(f: Callable, limit: float) -> bool:
	var e := t + limit
	while t < e:
		if f.call(): return true
		await get_tree().process_frame
	return false
func walk(to: Vector2, near := 1.2, limit := 90.0) -> bool:
	var p := w.player; key(KEY_W, true); key(KEY_SHIFT, true); var e := t + limit; var last := p.p2(); var stuck := 0.0; var side := 0.0
	while t < e and p.p2().distance_to(to) > near:
		var d := to - p.p2(); side = maxf(0.0, side - 0.033); p.yaw = atan2(-d.x, -d.y) + (1.2 if side > 0.0 else 0.0); stuck = stuck + 0.033 if p.p2().distance_to(last) < 0.02 else 0.0; last = p.p2(); if stuck > 0.5: side = 1.0; stuck = 0.0
		await get_tree().process_frame
	key(KEY_W, false); key(KEY_SHIFT, false); await wait(0.2); return p.p2().distance_to(to) <= near + 0.6
func look(to: Vector3) -> void:
	for i in 8: var d := to - w.player.cam.global_position; w.player.yaw = atan2(-d.x, -d.z); w.player.pitch = asin(clampf(d.normalized().y, -1, 1)); await get_tree().process_frame
func place(type: String, tile: Vector2i, rot := 0, to := Vector2i(9999, 0)) -> bool:
	var n: int = Data.BUILDINGS[type].size; var c := (Vector2(tile) + Vector2(n, n) * 0.5) * 2.0; var goal := (Vector2(to) + Vector2(0.5, 0.5)) * 2.0 if to.x != 9999 else c
	if not await walk((c + goal) * 0.5 + (Vector2(0, 7) if to.x == 9999 else Vector2(0, 9)), 2.5): note("could not reach " + type)
	w.player.set_build(type); w.player.rot = rot; await look(w.terrain.at(c)); if w.player.why != "": note("%s: %s at %s, wanted %s" % [type, w.player.why, w.player.path, tile])
	mouse(true); if to.x != 9999: await look(w.terrain.at(goal))
	mouse(false); await wait(0.4); w.player.set_build(""); var b := w.fac.at(tile); if b == null or b.type != type: note("%s was not placed" % type); return false
	return true
func step(name: String, ok: bool) -> bool: note(("ok    " if ok else "FAIL  ") + name); return ok

func opening() -> bool:
	var s := Net.sim; var ok := true; var p := w.player; await wait(0.5); s.raid_t = 1e9
	var start := p.p2(); await tap(KEY_SPACE); await wait(0.2); ok = step("jump leaves the ground", not p.grounded) and ok; await wait(1.0)
	var c := Data.erg_center(0); var edge := c; for i in 60: var q := start.lerp(c, i / 60.0); if s.spice.amount_at(q) > 0.05: edge = q; break
	ok = step("walk %d m to the spice" % start.distance_to(edge), await walk(edge + (c - edge).normalized() * 8.0)) and ok
	mouse(true); var done := await until(func(): return w.pack_load() >= 40, 75.0); mouse(false); ok = step("sift spice: pack %d" % w.pack_load(), done) and ok
	ok = step("walk home", await walk(Vector2(0, 13), 3.0)) and ok; await wait(0.3); await tap(KEY_E); await wait(0.6); ok = step("unload: stores hold %d" % s.storage.get("raw_spice", 0), s.storage.get("raw_spice", 0) >= 40) and ok
	var o = null; for q in w.terrain.ores: if q.item == "ore_fe" and (o == null or q.pos.length() < o.pos.length()): o = q
	ok = step("walk to ferrite", await walk(o.pos, 2.0)) and ok; mouse(true); done = await until(func(): return w.my_stat()[3].get("ore_fe", 0) >= 60, 90.0); mouse(false); ok = step("dig ore", done) and ok
	await tap(KEY_P); await wait(0.3); ok = step("P opens the hub market", w.hud.win != null and w.hud.tab == "market") and ok; Net.send("sell", ["raw_spice", 40]); await wait(0.6); ok = step("sell: %.0f solars" % s.credits, s.credits > 0) and ok; await tap(KEY_ESCAPE)
	var sp := Vector2i(floori(o.pos.x / 2), floori(o.pos.y / 2)); ok = step("place miner", await place("miner", sp - Vector2i(1, 1), 0)) and ok
	s.storage.plate = 400; s.storage.gear = 60; s.storage.wire = 60; await wait(0.6)
	# find clear ground for a smelter and run belts miner -> smelter -> hub
	var mb := w.fac.at(sp); var out_t := mb.pos + Vector2i(mb.size, 1) if mb else sp; ok = step("drag a belt line", await place("belt1", out_t, 0, out_t + Vector2i(5, 0))) and ok; ok = step("line has %d belts" % w.fac.belts, w.fac.belts >= 6) and ok
	ok = step("place smelter", await place("smelter", out_t + Vector2i(6, -1), 0)) and ok; ok = step("place turbine", await place("turbine", out_t + Vector2i(0, 4), 0)) and ok; ok = step("second turbine", await place("turbine", out_t + Vector2i(4, 4), 0)) and ok
	done = await until(func(): return s.fac.made.get("plate", 0) >= 3, 120.0); ok = step("factory smelted %d plates" % s.fac.made.get("plate", 0), done) and ok; ok = step("client belt view matches server (%d)" % w.fac.belts, w.fac.belts == s.fac.belts) and ok
	for win in [[KEY_B, "build"], [KEY_T, "research"], [KEY_M, "map"], [KEY_I, "stores"], [KEY_J, "deeds"]]: await tap(win[0]); await wait(0.7); ok = step("window " + win[1], w.hud.win != null and w.hud.tab == win[1]) and ok; await tap(KEY_ESCAPE)
	for i in 5: w.hud.market_tab = i; w.hud.open("market"); await wait(0.6)
	w.hud.close(); for i in 5: w.hud.set_tab = i; w.hud.open("settings"); await wait(0.2)
	w.hud.close(); w.hud.open_machine(w.fac.at(out_t + Vector2i(6, -1))); await wait(0.6); ok = step("machine window", w.hud.win != null) and ok; w.hud.close()
	# drive a harvester
	s.techs.harvester = true; var h := s.spawn("harvester", p.p2() + Vector2(9, 0)); await wait(0.5); await walk(h.pos, 7.0); await tap(KEY_E); await wait(0.5); ok = step("enter harvester", p.vehicle == h.id) and ok
	var from := h.pos; key(KEY_W, true); p.yaw = 0; await wait(6.0); key(KEY_W, false); ok = step("drove %.0f m" % h.pos.distance_to(from), h.pos.distance_to(from) > 15.0) and ok; h.pos = c; w.ents.view[h.id].pos = c; p.vpos = c; await wait(0.2); mouse(true); await wait(0.1); mouse(false); key(KEY_W, true); await wait(8.0); key(KEY_W, false); ok = step("harvested %d into the hopper" % h.hopper, h.hopper > 10) and ok; await tap(KEY_E); await wait(0.5); ok = step("leave harvester", p.vehicle == 0) and ok
	var th := s.spawn("thopter", p.p2() + Vector2(8, 0)); await wait(0.5); await walk(th.pos, 4.0); await tap(KEY_E); await wait(0.5); key(KEY_SPACE, true); await wait(3.0); key(KEY_W, true); await wait(4.0); ok = step("thopter at %.0f m, %.0f m/s" % [p.vy, p.vspd], p.vehicle == th.id and p.vy - w.terrain.height(p.vpos.x, p.vpos.y) > 15.0) and ok; key(KEY_SPACE, false); key(KEY_W, false)
	await tap(KEY_E); ok = step("step out mid-air and survive the fall", await until(func(): return p.grounded and not p.vehicle, 12.0)) and ok
	# fight
	p.weapon = 1; var e := s.spawn("enemy", p.p2() + Vector2(2, 0), "raider"); e.house = 0; done = await until(duel.bind(e), 25.0); ok = step("sword fight: raider hp %.0f, mine %.0f" % [e.hp, w.my_stat()[2]], e.hp <= 0) and ok
	# save and load round trip
	var d := s.to_save(); var s2 := Sim.from_save(bytes_to_var(var_to_bytes(d))); ok = step("save round trip", s2.fac.save() == s.fac.save() and s2.storage == d.storage and absf(s2.spice.extracted - s.spice.extracted) < 1.0) and ok; return ok

func duel(e: Sim.Ent) -> bool:
	var p := w.player; var q: Vector2 = e.pos - p.p2(); p.yaw = atan2(-q.x, -q.y)
	if fmod(t, 0.6) < 0.034: mouse(true); mouse(false)
	return e.hp <= 0 or not Net.sim.ents.has(e.id) or p.dead

func net() -> bool:
	var me := w.my_id; seed(me); await wait(1.5); var p := w.player; var ang := (String(Net.my_name).to_int() - 1) * TAU / 8.0; await walk(Vector2.from_angle(ang) * 46.0, 3.0, 14.0); await until(func(): return t > 17.0, 20.0); var base := Vector2i(floori(p.pos.x * 0.5) - 3, floori(p.pos.z * 0.5) + 2)
	Net.send("chat", ["hello from %d" % me]); for i in 6: w.guess.act("build", ["belt1", base + Vector2i(i, 0), 0])
	w.guess.act("remove", [w.fac.at(base + Vector2i(5, 0)).id if w.fac.at(base + Vector2i(5, 0)) else 0]); await wait(1.5)   # taken back before the host has even heard of it
	var turn := w.fac.at(base + Vector2i(4, 0)); if turn: for i in 3: w.guess.act("rotate", [turn.id])
	key(KEY_W, true)
	for i in 14:
		p.yaw = randf() * TAU; p.weapon = 1
		if i == 5: await tap(KEY_SPACE)
		if i % 3 == 0: p.attack(i % 2 == 0)
		await wait(1.0)
	key(KEY_W, false); await wait(4.0); var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify({id = me, players = w.ents.people.size(), names = w.st.players.size(), buildings = w.fac.all.size(), hash = hash(w.fac.nat.belt_ids()), credits = w.st.credits, rots = hash(w.fac.nat.belt_ids().duplicate() as Array + Array(w.fac.nat.belt_ids()).map(func(q): return w.fac.all[q].rot)), guesses = w.guess._temps.size() + w.guess._spent.size(), ext = w.st.ext})); f.close(); await wait(3.0); return w.ents.people.size() >= 8

## Two clients. Bot1 walks a circle and drives, Bot2 watches it and times its own actions. See tests/feel.sh.
func feel() -> bool:
	var p := w.player; var lead := Net.my_name == "Bot1"; await until(func(): return w.ents.people.size() >= 2, 20.0); var r := {}; var dt := func() -> float: return get_process_delta_time()
	if lead:
		for i in 2: Net.send("harvester")
		await walk(Vector2(30, 20), 2.0, 8.0); key(KEY_W, true); key(KEY_SHIFT, true); var e := t + 12.0
		while t < e: p.yaw += 0.35 * dt.call(); await get_tree().process_frame
		key(KEY_W, false); key(KEY_SHIFT, false); var h := _nearest(); await walk(h.pos, 7.0, 15.0); await wait(0.2); p._use(); await until(func(): return p.vehicle != 0, 3.0); key(KEY_W, true); key(KEY_A, true); await wait(14.0); key(KEY_A, false); key(KEY_W, false)
	else:
		await wait(6.0); var id: int = w.ents.people.keys().filter(func(k): return k != w.my_id)[0]; r.walk = await _even(func(): var q: Vector3 = w.ents.people[id].pos; return Vector2(q.x, q.z), 8.0)
		var b := Vector2i(floori(p.pos.x * 0.5) + 3, floori(p.pos.z * 0.5) + 3); p.set_build("belt1"); await look(w.terrain.at((Vector2(b) + Vector2(0.5, 0.5)) * 2.0)); r.build = await _time(func(): b = p.path[0][0]; mouse(true); mouse(false); return w.fac.at(b) == null, func(): return w.fac.at(p.tile_at(p.cursor)) != null); p.set_build("")
		var car := func(): return w.ents.view.values().filter(func(q): return q.driver == id)
		await until(func(): return car.call().size() > 0, 25.0); await wait(3.0)
		if car.call().size() > 0: var c: Dictionary = car.call()[0]; r.drive = await _even(func(): return c.pos, 7.0)
		# a refused building must vanish again and give its price back
		var plates: int = w.st.storage.plate; w.guess.act("build", ["silo", Vector2i(floori(p.pos.x * 0.5) + 60, floori(p.pos.z * 0.5)), 0]); r.guessed = w.fac.all.keys().any(func(k): return k >= Guess.TEMP); await wait(1.2); r.refused = not w.fac.all.keys().any(func(k): return k >= Guess.TEMP) and w.st.storage.plate >= plates
		await walk(_nearest().pos, 7.0, 20.0); await wait(0.3); r.enter = await _time(func(): p._use(), func(): return p.vehicle != 0); await wait(0.6); r.leave = await _time(func(): p._use(), func(): return p.vehicle == 0); await wait(1.0); r.stayed = p.vehicle == 0 and not p.dead
	if out != "" and not lead: var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify(r)); f.close()
	return true
func _nearest() -> Dictionary:
	var h := {}; for q in w.ents.view.values(): if q.kind == "harvester" and q.driver == 0 and (h.is_empty() or q.pos.distance_to(w.player.p2()) < h.pos.distance_to(w.player.p2())): h = q
	return h
func _time(f: Callable, done: Callable) -> float:
	var a := Time.get_ticks_usec(); f.call(); await until(done, 5.0); return (Time.get_ticks_usec() - a) / 1000.0
## Share of frames in which something that moves steadily stands still or jumps, and how much its speed varies.
func _even(at: Callable, secs: float) -> Dictionary:
	var v := []; var last: Vector2 = at.call(); var e := t + secs
	while t < e: await get_tree().process_frame; var q: Vector2 = at.call(); v.append(q.distance_to(last) / maxf(get_process_delta_time(), 0.001)); last = q
	var s := v.duplicate(); s.sort(); var m: float = s[s.size() / 2]; var bad := 0; var dev := 0.0
	for x in v: bad += int(x < m * 0.3 or x > m * 2.0); dev += absf(x - m)
	return {speed = m, stutter = 100.0 * bad / v.size(), uneven = 100.0 * dev / v.size() / maxf(m, 0.01)}
