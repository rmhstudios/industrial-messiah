extends Node
## Plays through the real client: synthesized key and mouse events, camera aim, build ghosts, windows.
## `--bot opening` walks the first objectives. `--bot net` wanders and builds beside seven others, then reports.
## `--bot status` goes through every situation the Discord status knows.
## `--bot flood` lets it rain and goes over into the next garden with everybody. See tests/flood.sh.
## `--bot feel` measures what a player on a bad line notices: how long actions take and how evenly others move.

var w: World; var mode := ""; var out := ""; var log_: Array = []; var t := 0.0
func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; call_deferred("run")   # goes on while the world stands still
func _process(dt: float) -> void: t += minf(dt, 1.0 / 30.0) if mode == "flood" else dt   # there it waits for others whose machine is as slow, so it counts its pictures
func run() -> void:
	var ok := false
	if Net.sim and mode in ["crawl", "wing"]: print("BOT begins")   # tests/leviathan.sh: the world stands, so a guest can come
	if mode == "opening": ok = await opening()
	elif mode == "play": ok = await play()
	elif mode == "tow": ok = await tow()
	elif mode == "feel": ok = await feel()
	elif mode == "raid": ok = await raid()
	elif mode in Data.GIANTS: big = mode; ok = await leviathan()
	elif mode == "crawl": ok = await crawl()
	elif mode == "pilot": big = "behemoth"; ok = await pilot()
	elif mode == "wing" and Net.sim != null: big = "behemoth"; ok = await wing_pilot()
	elif mode == "wing": big = "behemoth"; ok = await wing_driver()
	elif mode == "smooth": big = "behemoth"; ok = await smooth()
	elif mode == "voice": ok = await voices()
	elif mode == "status": ok = await status()
	elif mode == "flood": ok = await flood()
	elif mode == "rays": ok = await rays()
	else: ok = await net()
	print("BOT %s %s" % [mode, "OK" if ok else "FAILED"]); for l in log_: print("  ", l)
	await wait(0.3); get_tree().quit(0 if ok else 1)
## What this game has worked so far: its pictures, and the seconds of a core. Those are the same beside other work.
static func _work() -> Array: var l := FileAccess.open("/proc/self/stat", FileAccess.READ).get_line().get_slice(") ", 1).split(" "); return [Engine.get_process_frames(), (int(l[11]) + int(l[12])) / 100.0]
## Everything that is drawn has to be in the traced scene too, or it throws no shadow. Needs no card that can trace: it compares names.
func rays() -> bool:
	var s: Sim = Net.sim; Stage.rich(s, 9, false); Stage.stations(s, false); var c: Vector2 = Vector2(w.player.pos.x, w.player.pos.z); var i := 0
	for k in ["harvester", "leviathan", "behemoth", "thopter"]: s.spawn("thopter" if k == "thopter" else "harvester", c + Vector2(60 + i * 70, 60), k if k in Data.GIANTS else ""); i += 1
	w.fac.load_from(s.views.welcome().buildings); for b in w.fac.all.values(): w.builds.touch(b)
	@warning_ignore("integer_division")
	i = 0; for k: String in Deck.kinds(): s.parts.village.deck.put(k, Vector2i(i % 3 * 2, i / 3 * 2), 0); i += 1   # one of each on the back of the Behemoth
	w.on_message("deck", s.parts.village.deck.rows())
	await wait(1.5); for g in ["leviathan", "behemoth"]: for e in s.ents.values(): if e.sub == g: e.call = 12.0; e.to = e.pos + Vector2(200, 0)
	await wait(4.0); w.rt._build(); w.rt._frame(); var fx: RTEffect = w.rt.fx; var seen := {}; var lost := {}; var kinds := {}
	for d in fx._dy: seen[d[0]] = true
	for k in w.rt._cells: for d in w.rt._cells[k]: seen[d[0]] = true
	for k in seen: if not fx.geos.has(k): lost[k] = true
	for k in seen: kinds[k.get_slice("/", 0)] = true
	note("%d parts of %d models traced, unknown: %s" % [seen.size(), kinds.size(), lost.keys()]); note(" ".join(kinds.keys())); note("cells %d of builds, camera %s, buildings %d" % [w.builds.cells.size(), w.cam_pos(), s.fac.all.size()]); note("around: " + str(w.ents.view.values().map(func(e): return e.kind + "/" + str(e.sub) + (" lifted" if e.get("lift") else ""))))
	var up: Array = w.feature("village").traced(w.cam_pos(), RayTracing.NEAR_BUILD, RayTracing.NEAR_RUNG); note("%d parts on the deck" % up.size()); return lost.is_empty() and seen.size() > 60 and up.size() > 11 and up.all(func(x): return fx._dy.any(func(d): return d[0].trim_suffix("~") == x[0]))
## Something like speech: a buzzing tone that glides, loud and quiet four times a second.
var _ph := 0.0; var _sp := 0.0
func speech(dt: float) -> PackedVector2Array:
	var x := PackedVector2Array(); x.resize(int(dt * 48000.0))
	for i in x.size():
		_sp += 1.0 / 48000.0; _ph += (130.0 + 30.0 * sin(TAU * 0.4 * _sp)) / 48000.0; var s := 0.0; for k in range(1, 9): s += sin(TAU * _ph * k) / k
		s *= 0.14 * (0.55 - 0.45 * cos(TAU * 4.0 * _sp)); x[i] = Vector2(s, s)
	return x
## tests/voice.sh. Everyone has a part, by name: Mouth speaks, Ear and Far listen, Deaf has voices off, Flood misbehaves.
var _got := {}
func voices() -> bool:
	var me := Net.my_name; var ok := true; var ids := {}; Net.voice.connect(func(who: int, b: PackedByteArray): var g: Dictionary = _got.get_or_add(who, {n = 0, odd = 0, plain = 0, tongue = 0, bytes = 0}); g.n += 1; g.bytes += b.size(); g["tongue" if b[0] & 1 else "plain"] += 1; g.odd += int(not NativeEar.sane(b)))
	Voice.fake = speech; ok = step("all are here", await until(func(): return w.st.players.size() >= 5, 90.0)) and ok; for p in w.st.players: ids[p[1]] = p[0]
	var id: int = ids.get("Mouth", -1)
	match me:
		"Mouth":
			ok = step("someone listens", await until(Voice.company, 10.0)) and ok; await wait(3.0); ok = step("the microphone is closed", not Voice._open) and ok; var h := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).host; _sent(h); _sum = [0.0, 0.0]; await wait(4.0); var before := _sent(h)
			key(KEY_N, true); await wait(4.0); ok = step("it is open while the key is down", Voice._open and Voice.live and Voice.speaking().size() > 0) and ok; var with := _sent(h); key(KEY_N, false); note("speaking adds %.1f kbit/s and %.0f packets/s with all headers" % [(with[0] - before[0] * 2.0 + (with[1] - before[1] * 2.0) * 28) * 8 / 4000.0, (with[1] - before[1] * 2.0) / 4.0])
			await wait(1.0); ok = step("nothing goes out with the key up", not Voice.live) and ok; w.player.pos = w.terrain.at(w.player.p2() + Vector2(220, 0)); await wait(1.5); await tap(KEY_K); ok = step("K: the tongue of angels", Settings.v.tongue) and ok; key(KEY_N, true); await wait(4.0); key(KEY_N, false); await wait(1.0)
			w.hud._chat(true); key(KEY_N, true); await wait(0.5); ok = step("typing an n does not speak", not Voice.live) and ok; key(KEY_N, false); w.hud._chat(false); Settings.put("voice", 0); await wait(0.3); ok = step("voice off closes the microphone", not Voice._open) and ok; await wait(2.0)
		"Flood":
			var m := NativeMouth.at(48000.0, 1); var good := []; while good.size() < 40: good.append_array(m.feed(speech(0.1), true, false))
			await until(func(): return _got.has(id), 90.0); var e := t + 8.0; var sent := 0; var odd := [PackedByteArray(), PackedByteArray([1, 2, 3]), good[0] + good[1] + good[2]]; var bad := PackedByteArray(); bad.resize(120); odd.append(bad)
			while t < e:
				@warning_ignore("integer_division")
				for i in 12: Net.talk(good[(sent + i) % good.size()] if i % 3 else odd[i / 3]); sent += 1
				await get_tree().process_frame
			note("sent %d packets" % sent)
		_:
			var seen := {near = false, afar = false, plain = false, angels = false}
			if me != "Deaf": await until(func(): return _got.has(id), 90.0)   # from the first word on: on a busy machine Mouth is in long before its world stands and it speaks
			await until(func():
				for s in Voice.speaking(): if s[0] == id: seen["angels" if s[2] else "plain"] = true
				for s in Voice.slots: if s.who == id and s.ear.speaking(): seen.near = seen.near or s.g.x > 0.8 and s.g.y < 0.1; seen.afar = seen.afar or s.g.y > 0.5 and s.g.x < 0.05
				if me == "Far" and Voice.slots.any(func(s): return s.who == ids.Flood) and not Voice.muted.has(ids.Flood): Voice.mute(ids.Flood, true)
				return false, 28.0 if me == "Deaf" else 21.0)
			var g: Dictionary = _got.get(id, {n = 0, odd = 0, plain = 0, tongue = 0, bytes = 1}); var f: Dictionary = _got.get(ids.get("Flood", 0), {n = 0, odd = 0}); var c := []; for s in Voice.slots: c.append(Array(s.ear.count()))
			if me == "Ear": await until(func(): return w.st.players.size() < 2, 40.0)   # the others are not done yet, and whoever is still here when the host goes never reports
			if me == "Deaf": return step("voices off: nothing arrives", _got.is_empty()) and ok
			note("from Mouth %s, %d bytes each. Flood %s. Ears %s" % [g, g.bytes / maxi(1, g.n), f, c]); ok = step("heard plain and in the tongue of angels, near and from afar: %s" % seen, not false in seen.values()) and ok; ok = step("two times 4 s of packets", g.plain > 85 and g.plain < 115 and g.tongue > 85 and g.tongue < 115) and ok
			ok = step("no malformed packet came through", g.odd + f.odd == 0) and ok; ok = step("the flood is held back", f.n > 100 and f.n < 32 * 9 + 20) and ok
	return ok
func _sent(h: ENetConnection) -> Array: _sum[0] += h.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA); _sum[1] += h.pop_statistic(ENetConnection.HOST_TOTAL_SENT_PACKETS); return _sum.duplicate()
var _sum := [0.0, 0.0]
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
	var p := w.player; key(KEY_W, true); key(KEY_SHIFT, true); var e := t + limit; var last := p.p2(); var stuck := 0.0; var side := 0.0; var turn := 1.2; var most := 1.0; var back := 0.0
	while t < e and p.p2().distance_to(to) > near:
		var d := to - p.p2(); side = maxf(0.0, side - 0.033); back = maxf(0.0, back - 0.033); p.yaw = atan2(-d.x, -d.y) + (PI if back > 0.0 else turn if side > 0.0 else 0.0); stuck = stuck + 0.033 if p.p2().distance_to(last) < 0.02 else 0.0; last = p.p2(); if stuck > 0.5: back = 0.4; side = most + back; most += 0.7; turn = -turn if most > 3.0 else turn; stuck = 0.0   # a step back, out from between the pillars, then further to the side each time, then the other way
		await get_tree().process_frame
	key(KEY_W, false); key(KEY_SHIFT, false); await wait(0.2); return p.p2().distance_to(to) <= near + 0.6
func look(to: Vector3) -> void:
	if w.player.sky.on(): await until(func(): return w.player.sky.up == 1.0, 1.0)
	for i in 8: var d := to - w.player.cam.global_position; w.player.yaw = atan2(-d.x, -d.z); w.player.pitch = asin(clampf(d.normalized().y, -1, 1)); await get_tree().process_frame
	if w.player.sky.points(): await point(w.player.cam.unproject_position(to))
## The pointer goes there, in the picture.
func point(at: Vector2) -> void: var q: Vector2 = get_viewport().get_final_transform() * at; var m := InputEventMouseMotion.new(); m.position = q; m.global_position = q; Input.parse_input_event(m); Input.flush_buffered_events(); await get_tree().process_frame
## The tile nearest to one where it may stand: the tree of the forbidden fruit is somewhere else in every world.
func nearest(type: String, to: Vector2i) -> Vector2i:
	var best := to; var far := INF
	for y in range(-8, 9): for x in range(-8, 9): var o := Vector2i(x, y); if o.length() < far and w.fac.can_place(type, to + o) == "": best = to + o; far = o.length()
	return best
func place(type: String, cell: Vector2i, rot := 0, to := Vector2i(9999, 0)) -> bool:
	var n: int = Data.BUILDINGS[type].size; var c := (Vector2(cell) + Vector2(n, n) * 0.5) * 2.0; var goal := (Vector2(to) + Vector2(0.5, 0.5)) * 2.0 if to.x != 9999 else c
	if not await walk((c + goal) * 0.5 + (Vector2(0, 7) if to.x == 9999 else Vector2(0, 9)), 2.5): note("could not reach " + type)
	w.player.builder.set_build(type); w.player.builder.rot = rot; await look(w.terrain.at(c)); if w.player.builder.why != "": note("%s: %s at %s, wanted %s" % [type, w.player.builder.why, w.player.builder.path, cell])
	mouse(true); if to.x != 9999: await look(w.terrain.at(goal))
	var placed: Vector2i = w.player.builder.path[0][0] if w.player.builder.path else cell; mouse(false); await wait(0.4); w.player.builder.set_build(""); var b := w.fac.at(cell if to.x == 9999 or mode != "play" else placed); if b == null or b.type != type: note("%s was not placed" % type); return false
	return true
func step(what: String, ok: bool) -> bool: note(("ok    " if ok else "FAIL  ") + what); return ok

func opening() -> bool:
	var s := Net.sim; var ok := true; var p := w.player; await wait(0.5); s.raid_t = 1e9
	var start := p.p2(); await tap(KEY_SPACE); await wait(0.2); ok = step("jump leaves the ground", not p.grounded) and ok; await wait(1.0)
	ok = step("nothing stands but the wreck you came in: %d buildings" % w.fac.all.size(), w.fac.all.is_empty()) and ok; ok = step("pitch the shack", await place("shack", Vector2i(-2, -2))) and ok
	var c := Data.erg_center(0); var edge := c; for i in 60: var q := start.lerp(c, i / 60.0); if s.spice.amount_at(q) > 0.05: edge = q; break
	ok = step("walk %d m to the manna" % start.distance_to(edge), await walk(edge + (c - edge).normalized() * 8.0)) and ok
	mouse(true); var done := await until(func(): return w.pack_load() >= 40, 75.0); mouse(false); ok = step("sift manna: pack %d" % w.pack_load(), done) and ok
	ok = step("walk home", await walk(Vector2(0, 9), 3.0)) and ok; await wait(0.3); await tap(KEY_E); await wait(0.6); ok = step("unload: stores hold %d" % s.storage.get("raw_spice", 0), s.storage.get("raw_spice", 0) >= 40) and ok
	var o = null; for q in w.terrain.ores: if q.item == "ore_fe" and (o == null or q.pos.length() < o.pos.length()): o = q
	ok = step("walk to ferrite", await walk(o.pos, 2.0)) and ok; mouse(true); done = await until(func(): return w.my_stat()[Rows.Crew.PACK].get("ore_fe", 0) >= 60, 90.0); mouse(false); ok = step("dig ore", done) and ok
	await tap(KEY_P); await wait(0.3); ok = step("no market without a mast", w.hud.win == null) and ok; ok = step("raise the mast", await place("mast", nearest("mast", Vector2i(-6, 2)))) and ok
	await tap(KEY_P); await wait(0.3); ok = step("P opens the market", w.hud.win != null and w.hud.tab == "market") and ok; Net.send("sell", ["raw_spice", 40]); await wait(0.6); ok = step("sell: %.0f talents" % s.credits, s.credits > 0) and ok; await tap(KEY_ESCAPE)
	var sp := Vector2i(floori(o.pos.x / 2), floori(o.pos.y / 2)); ok = step("place miner", await place("miner", sp - Vector2i(1, 1), 0)) and ok
	s.storage.plate = 400; s.storage.gear = 60; s.storage.wire = 60; await wait(0.6)
	# find clear ground for a smelter and run belts miner -> smelter -> hub
	var mb := w.fac.at(sp); var out_t := mb.pos + Vector2i(mb.size, 1) if mb else sp; ok = step("drag a belt line", await place("belt1", out_t, 0, out_t + Vector2i(5, 0))) and ok; ok = step("line has %d belts" % w.fac.belts, w.fac.belts >= 6) and ok
	ok = step("place smelter", await place("smelter", out_t + Vector2i(6, -1), 0)) and ok; ok = step("place turbine", await place("turbine", out_t + Vector2i(0, 4), 0)) and ok; ok = step("second turbine", await place("turbine", out_t + Vector2i(4, 4), 0)) and ok
	done = await until(func(): return s.fac.made.get("plate", 0) >= 3, 120.0); ok = step("factory smelted %d plates" % s.fac.made.get("plate", 0), done) and ok; ok = step("client belt view matches server (%d)" % w.fac.belts, w.fac.belts == s.fac.belts) and ok
	for win in [[KEY_B, "build"], [KEY_T, "research"], [KEY_M, "map"], [KEY_I, "stores"], [KEY_J, "deeds"]]: await tap(win[0]); await wait(0.7); ok = step("window " + win[1], w.hud.win != null and w.hud.tab == win[1]) and ok; await tap(KEY_ESCAPE)
	for i in 5: w.hud.pages.market.tab = i; w.hud.open("market"); await wait(0.6)
	w.hud.close(); for i in 5: w.hud.pages.settings.tab = i; w.hud.open("settings"); await wait(0.2)
	w.hud.close(); w.hud.open_machine(w.fac.at(out_t + Vector2i(6, -1))); await wait(0.6); ok = step("machine window", w.hud.win != null) and ok; w.hud.close()
	# a room: walls stop you, the doorway does not, a bunk goes in and what breaks can be mended
	await walk(Vector2(-10, -20), 3.0); var rt := Vector2i(-7, -16); p.builder.set_build("room"); p.builder.rot = 1; await look(w.terrain.at((Vector2(rt) + Vector2(1.5, 1.5)) * 2.0)); mouse(true); await wait(0.1); mouse(false); await wait(0.5); p.builder.set_build(""); ok = step("place a whole room: %d pieces" % w.fac.shell.size(), w.fac.shell.size() == 30) and ok
	var dr: Factory.B = null; for b in w.fac.shell.values(): if b.type == "door": dr = b
	if dr: var inn := dr.center() + Vector2(0, -3); await walk(dr.center() + Vector2(0, 3), 0.6); ok = step("walk in through the doorway", await walk(inn, 0.9, 6.0) and w.fac.indoors(Factory.tile(p.pos))) and ok; p.yaw = PI * 0.5; key(KEY_W, true); await wait(1.5); key(KEY_W, false); ok = step("a wall stops you", w.fac.indoors(Factory.tile(p.pos))) and ok
	Net.send("build", ["bed", rt, 0]); await wait(0.4); ok = step("a bunk of your own", s.beds.size() == 1) and ok; var pl := w.fac.piece(rt + Vector2i(0, 1), 2)
	if pl: s.construction.hurt(s.fac.all[pl.id], 9999.0); await wait(0.5); ok = step("a broken wall leaves rubble", s.ruins.size() == 1 and w.near_ruin(s.ruins[0][5])) and ok; Net.send("mend"); await wait(0.5); ok = step("and can be mended", s.ruins.is_empty() and w.fac.shell.size() == 30) and ok
	if dr: await walk(dr.center() + Vector2(0, -2), 0.8); await walk(dr.center() + Vector2(0, 4), 1.0)
	# drive a harvester
	s.techs.harvester = true; var h := s.spawn("harvester", p.p2() + Vector2(9, 0)); await wait(0.5); await walk(h.pos, 7.0); await tap(KEY_E); await wait(0.5); ok = step("enter harvester", p.vehicle == h.id) and ok
	var from := h.pos; key(KEY_W, true); p.yaw = 0; await wait(6.0); key(KEY_W, false); ok = step("drove %.0f m" % h.pos.distance_to(from), h.pos.distance_to(from) > 15.0) and ok; h.pos = c; w.ents.view[h.id].pos = c; p.vpos = c; w.ents.ride.take(c, p.vyaw, 0.0); await wait(0.2); mouse(true); await wait(0.1); mouse(false); key(KEY_W, true); await wait(8.0); key(KEY_W, false); ok = step("harvested %d into the hopper" % h.hopper, h.hopper > 10) and ok; await tap(KEY_E); await wait(0.5); ok = step("leave harvester", p.vehicle == 0) and ok
	var th := s.spawn("thopter", p.p2() + Vector2(8, 0)); await wait(0.5); await walk(th.pos, 4.0); await tap(KEY_E); await wait(0.5); key(KEY_SPACE, true); await wait(3.0); key(KEY_W, true); await wait(4.0); ok = step("thopter at %.0f m, %.0f m/s" % [p.vy, p.vspd], p.vehicle == th.id and p.vy - w.terrain.height(p.vpos.x, p.vpos.y) > 15.0) and ok; key(KEY_SPACE, false); key(KEY_W, false)
	await tap(KEY_E); ok = step("step out mid-air and survive the fall", await until(func(): return p.grounded and not p.vehicle, 12.0)) and ok
	# fight
	p.weapon = 1; var e := s.spawn("enemy", p.p2() + Vector2(2, 0), "raider"); e.house = 0; done = await until(duel.bind(e), 25.0); ok = step("sword fight: raider hp %.0f, mine %.0f" % [e.hp, w.my_stat()[Rows.Crew.HP]], e.hp <= 0) and ok
	# save and load round trip
	var d := s.to_save(); var s2 := Sim.from_save(bytes_to_var(var_to_bytes(d))); ok = step("save round trip", s2.fac.save() == s.fac.save() and s2.storage == d.storage and absf(s2.spice.extracted - s.spice.extracted) < 1.0) and ok; return ok

## `--bot play` is a new player: nothing is given to it, it does what the card says and walks where the marker points.
## Prints how long each step took and what it had to wait for. With `--out DIR` it leaves a save at the start of every step.
func play() -> bool:
	var s := Net.sim; var p := w.player; var ok := true; await wait(0.5); var last := t; var total := t; var tm := Timer.new(); add_child(tm); tm.timeout.connect(_meet); tm.start(1.0)
	while s.objective <= Data.step("stake"):
		var o := s.objective; var id: String = Data.OBJECTIVES[o].id; var g: Array = w.hud.goal(); if out: _keep(id)
		var m := Callable(self, "_do_" + id); await m.call(g); var done := await until(func(): return s.objective > o, 900.0)
		ok = step("%-15s %5.0f s   plates %d wire %d gears %d talents %.0f manna taken %.0f rank %d power %d/%d" % [id, t - last, s.storage.get("plate", 0), s.storage.get("wire", 0), s.storage.get("gear", 0), s.credits, s.spice.extracted, s.level, s.fac.draw, s.fac.gen], done) and ok; last = t
		if not done: note("the card says: %s   player at %s, stuck machines %s" % [Data.OBJECTIVES[o].text, p.p2(), w.stuck.keys().map(func(k): return [w.fac.all[k].type, w.fac.all[k].pos, w.stuck[k]])]); note(" ".join(w.fac.all.values().filter(func(b): return not b.type.begins_with("belt") or b.pos.x in [13, 14, 15] and b.pos.y > 14).map(func(b): return "%s%s/%d" % [b.type, b.pos, b.rot]))); break
		await wait(1.5)
	note("%.1f minutes in all" % ((t - total) / 60.0)); var early := _met.values().filter(func(q): return q[0] - total < 600.0).size()
	ok = step("%d beasts within %d m in the first ten minutes, %d in all, %d of them of %d kinds near enough to be named" % [early, Data.HERD.near, _met.size(), _met.values().filter(func(q): return q[1] >= 0.0).size(), _kinds.size()], early > 0) and ok
	var first: float = _met.values().reduce(func(m, q): return minf(m, q[1]) if q[1] >= 0.0 else m, INF) - total; ok = step("the first of them near enough after %.0f s, in ten minutes at the most" % first, first < 600.0) and ok; return ok
## The beasts that came near the player: number -> [when the first time, when E would have asked for a name, or -1].
var _met := {}; var _kinds := {}
func _meet() -> void:
	var part: Beasts = Net.sim.parts.beasts; if part.herd == null: return
	for far: float in [Data.HERD.near, Data.HERD.name]:
		for id in part.herd.near(w.player.p2(), far):
			var q: Array = _met.get_or_add(id, [t, -1.0]); if far == Data.HERD.name and q[1] < 0.0: q[1] = t
			if far == Data.HERD.name: _kinds[int(part.herd.row(id)[0])] = true
func _keep(id: String) -> void: DirAccess.make_dir_recursive_absolute(out); var f := FileAccess.open(out + "/" + id + ".step", FileAccess.WRITE); f.store_var([Net.sim.to_save(), w.player.pos, w.player.yaw])
func have(cost: Dictionary, n := 1) -> void:
	var t0 := t; await until(func(): return w.cant_afford(cost, n) == "", 600.0); if t - t0 > 3.0: note("        waited %.0f s for %s" % [t - t0, cost])
## Places it as soon as it can be paid for. Lines are drawn from inside one machine to inside the other.
func put(type: String, cell: Vector2i, rot := 0, to := Vector2i(9999, 0)) -> void: await have(Data.BUILDINGS[type].cost, 1 if to.x == 9999 else absi(to.x - cell.x) + absi(to.y - cell.y) + 1); await place(type, cell, rot, to)
func tile(v: Vector2) -> Vector2i: return Vector2i(floori(v.x / 2), floori(v.y / 2))
func _do_reach(g: Array) -> void: await walk(g[0], 3.0)
## The nearest camp of squatters, by hand: fight whoever gets up, then hold {use} at the banner.
func _do_squat(g: Array) -> void:
	var s := Net.sim; var p := w.player; var at: Vector2 = g[0]; var back := p.weapon; await walk(at + (p.p2() - at).normalized() * 9.0, 2.0); p.weapon = 1; var from := t
	while t - from < 120.0 and not p.dead:
		var near: Sim.Ent = null; for e: Sim.Ent in s.ents.values(): if e.kind == "enemy" and e.hp > 0.0 and e.pos.distance_to(at) < 40.0 and (near == null or e.pos.distance_to(p.p2()) < near.pos.distance_to(p.p2())): near = e
		if near == null: break
		key(KEY_W, near.pos.distance_to(p.p2()) > 1.9); duel(near); await get_tree().process_frame
	for q: Key in [KEY_W, KEY_S, KEY_SHIFT]: key(q, false)
	mouse(false); mouse(false, MOUSE_BUTTON_RIGHT); p.weapon = back
	await walk(at + (p.p2() - at).normalized() * 2.0, 0.6); await look(w.terrain.at(at) + Vector3.UP * 1.6); await wait(0.5); key(KEY_E, true); await wait(Data.HELD.hold + 0.6); key(KEY_E, false)
func _do_sift(_g: Array) -> void: mouse(true); await until(func(): return w.pack_load() >= 42, 90.0); mouse(false)
func _do_deposit(g: Array) -> void: await walk(g[0], 10.0); await tap(KEY_E)
func _do_shack(_g: Array) -> void: await put("shack", Vector2i(-2, -2))
func _do_mast(_g: Array) -> void: await put("mast", nearest("mast", Vector2i(-6, -6)))
func _do_room(_g: Array) -> void:
	var o := Vector2i(-12, -12); var c := (Vector2(o) + Vector2(1.5, 1.5)) * 2.0; await have(w.fac.kit_cost(o, 1)); await walk(c + Vector2(0, 9), 2.0); w.player.builder.set_build("room"); w.player.builder.rot = 1; await look(w.terrain.at(c)); mouse(true); await wait(0.1); mouse(false); await wait(0.5); w.player.builder.set_build("")
func _do_sell(_g: Array) -> void: await tap(KEY_P); await wait(1.0); w.guess.act("sell", ["raw_spice", 999999]); await wait(0.6); await tap(KEY_ESCAPE)
func _do_ore(g: Array) -> void: await walk(g[0], 2.0); mouse(true); await until(func(): return w.my_stat()[Rows.Crew.PACK].get("ore_fe", 0) >= 20, 60.0); mouse(false)
var fe := Vector2i.ZERO; var cu := Vector2i.ZERO
func _do_miner(g: Array) -> void: fe = tile(g[0]) - Vector2i(1, 1); await put("miner", fe)
func _do_smelter(_g: Array) -> void: await put("smelter", fe + Vector2i(-6, 0))
func _do_belt(_g: Array) -> void: await put("belt1", fe + Vector2i(0, 1), 0, fe + Vector2i(-5, 1))
func _do_feed_hub(_g: Array) -> void: await put("belt1", fe + Vector2i(-6, 1), 0, Vector2i(0, 0))
func _do_wire(g: Array) -> void:
	cu = tile(g[0]) - Vector2i(1, 1); await put("miner", cu); await put("smelter", cu + Vector2i(-6, 0)); w.hud.open_machine(w.fac.at(cu + Vector2i(-6, 0))); await wait(0.5); w.guess.act("recipe", [w.fac.at(cu + Vector2i(-6, 0)).id, "wire"]); w.hud.close()
	await put("belt1", cu + Vector2i(0, 1), 0, cu + Vector2i(-5, 1)); await put("belt1", cu + Vector2i(-6, 1), 0, Vector2i(0, -1))
func _do_more(_g: Array) -> void: await put("miner", fe + Vector2i(0, 3)); await put("smelter", fe + Vector2i(-6, 3)); await put("belt1", fe + Vector2i(0, 4), 0, fe + Vector2i(-5, 4)); await put("belt1", fe + Vector2i(-6, 4), 0, fe + Vector2i(-8, 4)); await put("belt1", fe + Vector2i(-8, 4), 0, Vector2i(fe.x - 8, 0))
func _do_port(_g: Array) -> void: await put("port", Vector2i(-14, 0)); w.guess.act("filter", [w.fac.at(Vector2i(-14, 0)).id, "plate"])
func _do_gear(_g: Array) -> void: await put("assembler", Vector2i(-12, -1)); await put("belt1", Vector2i(-13, 0)); await put("belt1", Vector2i(-9, 0), 0, Vector2i(-9, -1)); await put("belt1", Vector2i(-9, -1), 0, Vector2i(-3, -1))
func _do_tech_harvester(_g: Array) -> void:
	if Net.sim.level < 1: note("        rank 1 is still away: %.0f manna of %.0f" % [Net.sim.spice.extracted, Net.sim.spice.reserve * Data.PROPHECIES[1].pct])
	while Net.sim.level < 1: await _trip()
	await have(Data.TECHS.harvester.items); await learn("harvester")
## One walk to the spice and back with a full pack.
func _trip() -> void:
	var c := Data.erg_center(0); var q := w.spot_of_spice(); await walk(q + (c - q).normalized() * 6.0, 3.0); mouse(true); await until(func(): return w.pack_load() >= Data.PACK, 60.0); mouse(false); await walk(Vector2(-1, -1), 10.0); await tap(KEY_E); await wait(0.3)
func _do_harvester(_g: Array) -> void:
	await have(Data.HARVESTER_COST); await until(func(): return Net.sim.credits >= Data.harvester_price(0, w.crew) * Data.CREWS[w.crew].cost, 60.0); await visit("garage"); await tap(KEY_E); await wait(0.5); note("        window at the garage: %s" % w.hud.tab); Net.send("harvester"); await wait(0.6); await tap(KEY_ESCAPE)
	var h := _nearest(); await until(func(): return Net.sim.ents[h.id].state != "out", 20.0); await walk(h.pos, 7.0); await tap(KEY_E); await wait(0.4)
## Walks to the station until its window would do something, and looks at it.
func visit(type: String) -> void:
	var b: Factory.B = w.fac.station(type, w.player.p2()); if b == null: note("no %s stands" % type); return
	var f := Vector2(Factory.DIRS[b.rot]); await walk(b.center() + f * (b.size + 3.0), 1.5, 40.0); await look(w.terrain.at(b.center()) + Vector3.UP * 1.2); await wait(0.1)
	if w.hud.off(type) != 0.0: note("the %s is %.0f m off" % [type, w.hud.off(type)])
## An airfield out of nothing, for the bots that only want to fly.
func field() -> void:
	var s := Net.sim; if s.fac.station("airfield", w.player.p2()) == null: var q := spot("airfield", Factory.tile(w.player.pos), 0); var b := s.fac.add("airfield", q, 0); w.placed([b.id, "airfield", q, 0, b.hp, "", ""], false); await wait(0.3)
	await visit("airfield")
func learn(id: String) -> void:
	await visit("study"); await tap(KEY_E); await wait(0.4); if w.hud.tab != "research" or w.hud.win == null: note("no research window at the station: %s" % [w.player.target])
	Net.send("research", [id]); await wait(0.4)
	if not Net.sim.techs.has(id): note("not learned %s: %.1f m, %s, talents %.0f, %s" % [id, w.hud.off("study"), w.player.p2(), Net.sim.credits, Net.sim.economy.tech_items(id)])
	await tap(KEY_ESCAPE); await wait(0.2)
## The closest free ground to a tile that leaves the places alone the later steps use, and with an open lane in front of it.
func spot(type: String, near: Vector2i, rot: int, lane := 0) -> Vector2i:
	var n: int = Data.BUILDINGS[type].size; var keep := [Rect2i(-22, 10, 22, 8), Rect2i(-16, -3, 18, 6), Rect2i(-13, -13, 6, 6), Rect2i(-19, 5, 5, 5), Rect2i(2, -13, 10, 7), Rect2i(-7, -7, 3, 3)]
	for i in 1500:
		var q := near + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i)); if w.fac.can_place(type, q, rot) != "" or keep.any(func(r): return r.intersects(Rect2i(q - Vector2i.ONE, Vector2i(n + 2, n + 2)))): continue
		if lane == 0 or Net.sim.shop.lane((Vector2(q) + Vector2(n, n) * 0.5) * 2.0, Vector2(Factory.DIRS[rot]), lane): return q
	note("no spot for " + type); return near
func _do_study(_g: Array) -> void: await put("study", spot("study", Vector2i(-6, -10), 1), 1)
func _do_garage(_g: Array) -> void: await put("garage", spot("garage", Vector2i(-6, 6), 1, 16), 1)
var pad_at := Vector2i(-9, 12)
var track: Array[Vector2] = []   ## where the harvester went, to come back the same way
func steer(to: Vector2, near: float) -> void:
	var p := w.player; var e := t + 120.0; key(KEY_W, true); var last := p.vpos; var hung := 0.0
	while t < e and p.vpos.distance_to(to) > near and p.vehicle and not _chained():
		var d := to - p.vpos; var off := angle_difference(p.vyaw, atan2(-d.x, -d.y)); key(KEY_A, off > 0.06); key(KEY_D, off < -0.06); await get_tree().process_frame
		hung = hung + 0.05 if p.vpos.distance_to(last) < 0.1 and not p.dig else 0.0; last = p.vpos; if track.is_empty() or p.vpos.distance_to(track[-1]) > 18.0: track.append(p.vpos)
		if hung > 1.5:   # nose against a rock: back off and go round
			hung = 0.0; key(KEY_W, false); key(KEY_D, false); key(KEY_S, true); key(KEY_A, true); await wait(3.0); key(KEY_S, false); key(KEY_A, false); key(KEY_W, true); await wait(2.5)
	for k in [KEY_W, KEY_A, KEY_D]: key(k, false)
	if _chained(): await _break_chains(); await steer(to, near); return
	await wait(0.3)
## A party holds what we drive. Get out, run up and swing as in `raid`, climb in again and go on. Whoever cannot win waits until they have the load.
func _chained() -> bool: var e: Sim.Ent = Net.sim.ents.get(w.player.vehicle) if Net.sim else null; return e != null and e.chain != 0
func _break_chains() -> void:
	var s := Net.sim; var p := w.player; var car := p.vehicle; var from := t; var falls := 0; var was := false; var dug := p.dig; if dug: mouse(true); mouse(false)
	await tap(KEY_E); await wait(0.4); p.weapon = 1
	while s.ents.has(car) and s.ents[car].chain and t - from < 240.0:
		var near: Sim.Ent = null; for e: Sim.Ent in s.parts.wrath.of_band(s.ents[car].chain): if near == null or e.pos.distance_to(p.p2()) < near.pos.distance_to(p.p2()): near = e
		if p.dead and not was: falls += 1
		was = p.dead; if near == null or p.dead: key(KEY_W, false); await get_tree().process_frame; continue
		key(KEY_W, near.pos.distance_to(p.p2()) > 1.9); duel(near); await get_tree().process_frame
	key(KEY_W, false); mouse(false); note("        chained: free after %.0f s, fell %d times, %.0f manna left in it" % [t - from, falls, s.ents[car].hopper]); await until(func(): return not p.dead, 30.0)
	await walk(w.ents.view[car].pos, 6.0); if p.target.get("use", "") != "enter": await walk(w.ents.view[car].pos, 4.5)
	await tap(KEY_E); await wait(0.4); if dug and p.vehicle: mouse(true); mouse(false)
func haul(n: float) -> void:
	var p := w.player; var s := Net.sim; var goal: float = s.stats.get("unloaded", 0.0) + n; var pad := (Vector2(pad_at) + Vector2(2, 2)) * 2.0
	while s.stats.get("unloaded", 0.0) < goal and p.vehicle:
		var c := Data.erg_center(0); await steer(c + Vector2(-22, -30), 12.0); if not p.dig: mouse(true); mouse(false)
		var a := 0.0; var e := t + 160.0
		while t < e and w.ents.view[p.vehicle].hopper < w.hud.harvester_spec(w.ents.view[p.vehicle]).cap * 0.97: a += 0.9; await steer(c + Vector2.from_angle(a) * 34.0, 8.0)
		if p.dig: mouse(true); mouse(false)
		await steer(pad, 4.0); await until(func(): return not w.ents.view.has(p.vehicle) or w.ents.view[p.vehicle].hopper < 1.0, 30.0)
func _do_pad(_g: Array) -> void:
	await tap(KEY_E); await wait(0.4); await put("pad", pad_at); await put("belt1", pad_at + Vector2i(4, 1), 0, Vector2i(-2, 1)); var h := _nearest(); await walk(h.pos, 7.0); await tap(KEY_E); await wait(0.4); await haul(301.0)
func _do_power(_g: Array) -> void:
	if w.player.vehicle: await tap(KEY_E); await wait(0.4)
	await put("turbine", Vector2i(-18, 6))
## Only the way to the lost harvester and back, on any world.
func tow() -> bool:
	var s := Net.sim; await wait(1.0); s.fac.add("shack", Vector2i(-2, -2), 0); s.emit.call("built", [s.fac.at(Vector2i(-2, -2)).id, "shack", Vector2i(-2, -2), 0, {}], 0); var h := s.spawn("harvester", Vector2(-12, 24)); h.maxhp = 600.0; h.hp = 600.0; h.state = "idle"; await wait(1.0)
	s.fac.add("refinery", Vector2i(-2, 12), 0); s.emit.call("built", [s.fac.at(Vector2i(-2, 12)).id, "refinery", Vector2i(-2, 12), 0, {}], 0); await wait(0.3); await walk(Vector2(-12, 24), 7.0); await tap(KEY_E); await wait(0.4)
	w.player.vyaw = 0.0; await tap(KEY_E); await wait(0.5); var out_ok := w.player.vehicle == 0 and w.player.ground.surface(w.player.pos).size() < 3; step("get out beside a wall, not in it", out_ok)
	var t0 := t; await _do_wreck([]); note("        there and back in %.0f s" % (t - t0)); return step("lost harvester brought home", out_ok and s.wrecks[0].is_empty() and w.player.vehicle != 0 and s.spice.extracted >= 1000.0)
func _do_wreck(_g: Array) -> void:
	var s := Net.sim; var p := w.player; var lost: Dictionary = {}; for e in w.ents.view.values(): if e.kind == "wreck" and (lost.is_empty() or e.pos.length() < lost.pos.length()): lost = e
	if not p.vehicle: await walk(_nearest().pos, 7.0); await tap(KEY_E); await wait(0.4)
	var car := p.vehicle; var gate := Data.erg_center(0).normalized() * 95.0; track.clear(); await steer(gate, 12.0); await steer(lost.pos, 15.0); var back := track.duplicate(); back.reverse(); await tap(KEY_E); await wait(0.5); await walk(lost.pos, 5.5); await wait(0.3); note("        at the wreck: %s, harvester %.0f m away" % [p.target.get("text", "nothing"), w.ents.view[car].pos.distance_to(lost.pos)]); await tap(KEY_E); await wait(0.4)
	note("        hooked: %s, %.0f m from home, serpent %.0f" % [w.ents.pulls(car), p.p2().length(), s.threat]); await walk(w.ents.view[car].pos, 6.5); await wait(0.2)
	if p.target.get("use", "") != "enter": await walk(w.ents.view[car].pos, 4.5)
	await tap(KEY_E); await wait(0.4); var n := 0; for q in back: await steer(q, 9.0)
	while s.wrecks[0] and n < 6: await steer(Vector2(-13, 28), 8.0); await wait(0.5); n += 1
	note("        home: serpent %.0f, manna taken %.0f, driving %s" % [s.threat, s.spice.extracted, p.vehicle == car])
func _do_refine(_g: Array) -> void:
	var s := Net.sim; var p := w.player; note("        rank 2 needs %.0f manna, has %.0f" % [s.spice.reserve * Data.PROPHECIES[2].pct, s.spice.extracted])
	if not p.vehicle: await walk(_nearest().pos, 7.0); await tap(KEY_E); await wait(0.4)
	var n := 0; while s.level < 2 and n < 40: await haul(280.0); n += 1
	note("        %d trips to rank 2" % n); await tap(KEY_E); w.guess.act("sell", ["raw_spice", 999999]); await wait(0.5); note("        talents %.0f of 1500" % s.credits); await have({plate = 60, wire = 40}); await learn("refining"); await wait(0.6)
	var a := pad_at + Vector2i(-6, 0); await put("refinery", a); await put("belt1", pad_at + Vector2i(-1, 1), 0, pad_at + Vector2i(-3, 1)); await put("belt1", a + Vector2i(2, -1), 0, Vector2i(a.x + 2, 2)); await put("belt1", Vector2i(a.x + 2, 2), 0, Vector2i(-7, 2)); await put("belt1", Vector2i(-7, 2), 0, Vector2i(-7, 0)); await put("belt1", Vector2i(-7, 0), 0, Vector2i(-3, 0))
	var made := func() -> bool: return s.fac.made.get("refined", 0) >= 50
	if not await until(made, 60.0): note("        the pad is empty: one more load"); await walk(_nearest().pos, 7.0); await tap(KEY_E); await wait(0.4); await haul(200.0)
func _do_lift(_g: Array) -> void:
	await _earn(3500); await tap(KEY_E)
	await have({plate = 120, gear = 40}); await learn("orbital"); await wait(0.6); await put("seller", Vector2i(6, -12)); await put("port", Vector2i(3, -10)); w.guess.act("filter", [w.fac.at(Vector2i(3, -10)).id, "refined"]); await put("belt1", Vector2i(4, -10), 0, Vector2i(7, -10))
## Drives and sells until there is enough money. Gets into a harvester for it and stays there.
func _earn(n: float) -> void:
	var s := Net.sim; var k := 0; if not w.player.vehicle: await walk(_nearest().pos, 7.0); await tap(KEY_E); await wait(0.4)
	while s.credits < n and k < 40: await haul(280.0); k += 1; w.guess.act("sell", ["raw_spice", 999999]); w.guess.act("sell", ["refined", 999999]); w.guess.act("sell", ["gear", maxi(0, s.storage.get("gear", 0) - 100)]); await wait(0.4)
	note("        %d trips for %.0f talents" % [k, n])
func _do_stake(_g: Array) -> void:
	await _earn(900); await have({gear = 20}); await tap(KEY_E); await learn("thumpers"); await wait(0.6); await have(Data.BUILDINGS.thumper.cost); await walk(w.hud.goal()[0], 6.0); await tap(KEY_H)
	await until(func(): return w.fac.count.get("thumper", 0) > 0, 6.0); note("        ram's horns standing: %d" % w.fac.count.get("thumper", 0))

## Every world has the forbidden tree somewhere else near home. Where fixed places are built on, it goes out of the way first.
static func make_room(s: Sim) -> void: s.parts.fruit.uproot(); s.parts.fruit._root(Vector2(-90, -90))
## One person alone against raids at one rank, all of one house if `--house` says so, else each by another, with the blade one has by then, and at rank 12 with a halo, and the machines of a base of that
## rank. `--who swing` only runs up and swings, `--who guard` raises the blade in time, now and then too early, leaves a raised guard alone and strikes whoever is open, runs at archers and goes for
## whoever burns machines first, and steps back from whoever is behind them. Whoever falls or loses the cottage has lost. `--rank 0` is the very first raid. See tests/raid.sh.
func raid() -> bool:
	var a := {who = "swing", rank = "5", tries = "5", seed = "1", house = "-1", skip = "0"}; var l := Array(OS.get_cmdline_user_args()); for i in l.size() - 1: if l[i].begins_with("--"): a[l[i].trim_prefix("--")] = l[i + 1]
	var s := Net.sim; var p := w.player; var me: Sim.P = s.players[1]; var rank := int(a.rank); await wait(0.5); s.raid_t = 1e9; s.rogue_t = 1e9; s.storm_t = 1e9; s.storage.plate = 900; make_room(s)
	Net.send("build", ["shack", Vector2i(-2, -2), 0]); await wait(0.3); Net.send("build", ["room", Vector2i(3, -1), 1]); await wait(0.3); s.fac.add("miner", Vector2i(-8, 0), 0); s.construction.recount()
	s.level = maxi(rank, 3); s.gear["*"] = ["blade3", "shield"] if rank >= 12 else ["blade3"] if rank >= 9 else ["blade2"] if rank >= 5 else []; await wait(1.2); var held := 0; var tries := int(a.tries); var works := _works(rank * 3)
	for k in range(int(a.skip), int(a.skip) + tries):
		var house := int(a.house) if int(a.house) >= 0 else k % 4; seed(int(a.seed) * 1000 + k * 10 + house); s.rng.seed = int(a.seed) * 1000 + k * 10 + house
		for q: Array in works: if s.fac.at(q[1]) == null: var b := s.fac.add(q[0], q[1], 0); w.placed([b.id, q[0], q[1], 0, b.hp, "", ""], false)
		s.construction.recount()
		me.hp = 100.0; me.parries = 0; me.shield = rank >= 12; me.shield_hp = 60.0; s.clock = 0.4; p.pos = w.terrain.at(Vector2(0, 14)); p.weapon = 1; for b: Factory.B in s.fac.all.values(): b.hp = b.maxhp
		s.raids_won = 1 if rank else 0; var won := s.raids_won; s.start_raid(house); s.raid.t = 0.5; await wait(1.8); var n := s.count_ents("enemy"); var low := 100.0; var from := t; var had := 0; _coming = {}; _from = -1.0; _stuck = 0.0; _side = 0.0; var stood := s.fac.all.size()
		while not s.raid.is_empty() and not p.dead and t - from < 160.0:
			low = minf(low, w.my_stat()[Rows.Crew.HP]); if a.who == "guard": _fence()
			else:
				var near: Sim.Ent = null; for e: Sim.Ent in s.ents.values(): if e.kind == "enemy" and e.hp > 0.0 and (near == null or e.pos.distance_to(p.p2()) < near.pos.distance_to(p.p2())): near = e
				if near: duel(near); _go(near.pos.distance_to(p.p2()) > 1.9 and near.pos.length() < 70.0, false)   # round the cottage, not against its wall for as long as they burn it
			if me.parries > had: _parried += 1
			had = me.parries; await get_tree().process_frame
		var left := {}; for e: Sim.Ent in s.ents.values(): if e.kind == "enemy": left[e.sub] = left.get(e.sub, 0) + 1
		var well: bool = s.raids_won > won and not p.dead; held += int(well); for q: Key in [KEY_W, KEY_S, KEY_SHIFT]: key(q, false)
		mouse(false); mouse(false, MOUSE_BUTTON_RIGHT)
		var why := "won" if well else "fell" if p.dead else "out of time" if t - from >= 160.0 else "lost the cottage"
		note("%s: %d raiders of house %d, %s after %.0f s, lowest health %.0f, %d parries, %d of %d buildings gone%s" % ["first raid" if rank == 0 else "rank %d" % rank, n, house, why, t - from, 0.0 if p.dead else low, _parried, stood - s.fac.all.size(), stood, "" if left.is_empty() else ", left %s" % left]); _parried = 0
		if s.raid: s.parts.raids.end(false)
		s.ruins.clear(); if p.dead: me.dead = 0.05
		await until(func(): return not p.dead, 20.0); await wait(1.0)
	print("RAID %s %d %d %d" % [a.who, rank, held, tries]); return true
## A base has machines by then, three for each rank: furnaces, halls and wind flowers in the open round the cottage. -> [type, tile].
func _works(n: int) -> Array:
	var around := []; var cells := []; for y in range(-5, 6): for x in range(-5, 6): cells.append(Vector2i(x * 6, y * 6))
	cells.sort_custom(func(a, b): return a.length_squared() * 1000 + a.x * 13 + a.y < b.length_squared() * 1000 + b.x * 13 + b.y)
	for q: Vector2i in cells:
		var type: String = ["smelter", "assembler", "turbine", "smelter"][around.size() % 4]
		if around.size() < n and q.length() > 8.0 and Net.sim.fac.can_place(type, q) == "": around.append([type, q])
	return around
var _wound := {}; var _coming := {}; var _from := -1.0; var _early := 0.1; var _whom := 0; var _parried := 0   ## who has drawn back: when that blow lands. When a slow blow was begun, how long before it lands the blade is raised
var _out := 0.0; var _most := 0.6; var _free := 0.0; var _last := Vector2.ZERO; var _stuck := 0.0; var _side := 0.0; var _way := 1.2; var _back := false
## One picture of somebody who knows how to fight, by what they see and no more.
func _fence() -> void:
	var p := w.player; var o := p.p2(); var best := {}; var least := INF
	for e: Dictionary in w.ents.view.values():
		if e.kind != "enemy" or Data.ENEMIES[e.sub].range <= 0.0: continue
		var k: Dictionary = Data.ENEMIES[e.sub]; var gap_ := o.distance_to(e.pos); var at_me: bool = gap_ < k.range + 0.8 and absf(angle_difference(e.yaw, atan2(e.pos.x - o.x, e.pos.y - o.y))) < 0.6
		if e.state == "wind" and at_me and not _coming.has(e.id): _coming[e.id] = t + k.wind - e.t + w.ents.beat.lag
		# one archer is chased to the end, and whoever burns machines cannot wait
		var worth := gap_ + (4.0 if e.state == "guard" and gap_ < 4.0 else -3.0 if e.state in ["open", "stagger"] else 0.0) - ((6.0 if k.range > 6.0 else 0.5) if e.id == _whom else 0.0) + (3.0 if e.pos.length() > 70.0 else 0.0) - (15.0 if e.sub in ["saboteur", "chief3"] else 0.0); if worth < least: least = worth; best = e
	# whoever has just struck gets their breath, and that is when a slow blade has time
	for e: Dictionary in w.ents.view.values(): if e.kind == "enemy": if e.state == "wind": _wound[e.id] = t + Data.ENEMIES[e.sub].wind - e.t
	var window: bool = w.ents.view.values().all(func(e): return e.kind != "enemy" or Data.ENEMIES[e.sub].range <= 0.0 or o.distance_to(e.pos) > 3.2 or e.state in ["stagger", "open"] or t - _wound.get(e.id, -9.0) < 0.9)
	var next := 0; for id: int in _coming.keys():
		if t > _coming[id] + 0.06 or not w.ents.view.has(id) or w.ents.view[id].state in ["stagger", "aside", "thrown"]: _coming.erase(id); continue
		if next == 0 or _coming[id] < _coming[next]: next = id
	var soon: float = _coming[next] - t if next else INF; var face := func(e: Dictionary) -> void: var d: Vector2 = e.pos - o; p.yaw = atan2(-d.x, -d.y)
	if soon < (0.3 if p.rmb else _early) and (p.act == 0 or p.rmb):
		if not p.rmb: _early = randf_range(0.1, 0.35); _from = -1.0; p.lmb = false; mouse(true, MOUSE_BUTTON_RIGHT)
		face.call(w.ents.view[next]); _go(o.distance_to(w.ents.view[next].pos) > 8.0, false); return   # a dart is met on the way
	if p.rmb: mouse(false, MOUSE_BUTTON_RIGHT)
	if best.is_empty(): _go(false, false); return
	_whom = best.id; face.call(best); var far := o.distance_to(best.pos); var behind: bool = w.ents.view.values().any(func(e): return e.kind == "enemy" and Data.ENEMIES[e.sub].range > 0.0 and o.distance_to(e.pos) < 3.0 and absf(angle_difference(p.yaw, atan2(o.x - e.pos.x, o.y - e.pos.y))) > 1.4)
	_go(far > 1.9 and not behind, far > 5.0); key(KEY_S, behind); if far > 3.0: return
	var slow: bool = Data.ENEMIES[best.sub].shield or best.state == "guard"
	if _from >= 0.0:   # held until whoever crouched has jumped
		if soon > 0.7 and t - _from > 0.3 and (window or t - _from > 0.9) and best.state != "aside" and (not best.auto or t - _from > 0.9): mouse(false); _from = -1.0
	elif p.act == 0 and slow and soon > 0.9: _from = t; mouse(true)
	elif p.act == 0 and not slow and soon > 0.45: mouse(true); mouse(false)
## Forward or not, at a run or not, and round whatever is in the way: further to the side each time, and if that is no good into the open, by the door or away from the base in turn.
func _go(on: bool, sprint: bool) -> void:
	var p := w.player; key(KEY_S, false); key(KEY_W, on or _out > 0.0); key(KEY_SHIFT, sprint or _out > 0.0); _side = maxf(0.0, _side - 1.0 / 30.0); _out = maxf(0.0, _out - 1.0 / 30.0); _free += 1.0 / 30.0
	_stuck = _stuck + 1.0 / 30.0 if (on or _out > 0.0) and p.p2().distance_to(_last) < 0.04 else 0.0; _last = p.p2(); if _free > 4.0: _most = 0.6
	if _stuck > 0.3: _stuck = 0.0; _free = 0.0; _side = _most; _most += 0.6; _way = -_way if _most > 1.8 else _way; if _most > 3.0: _most = 0.6; _out = 4.0; _back = not _back
	if _out > 0.0: var d := Vector2(0, 14) - p.p2() if _back else p.p2(); p.yaw = atan2(-d.x, -d.y)
	if _side > 0.0: p.yaw += _way
func duel(e: Sim.Ent) -> bool:
	var p := w.player; var q: Vector2 = e.pos - p.p2(); p.yaw = atan2(-q.x, -q.y)
	if Data.ENEMIES.get(e.sub, {}).get("shield", false):   # only a slow blade gets through a shield
		if fmod(t, 1.4) < 0.034: mouse(true)
		elif fmod(t, 1.4) > 0.7 and w.player.lmb: mouse(false)
	elif fmod(t, 0.6) < 0.034: mouse(true); mouse(false)
	return e.hp <= 0 or not Net.sim.ents.has(e.id) or p.dead

var big := "leviathan"
func _big() -> Dictionary:
	for q in w.ents.view.values(): if q.sub == big: return q
	return {}
## Bought, landed and entered through the real client.
func _board() -> bool:
	var s := Net.sim; var ok := true; var p := w.player; await wait(1.0); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.level = 14; s.techs[big] = true; s.credits = 1e6; ok = step("pitch the shack", await place("shack", Vector2i(-2, -2))) and ok
	for k in Data.GIANTS[big].cost: s.storage[k] = 100
	await wait(0.6); w.hud.pages.market.tab = 2; w.hud.open("market"); await wait(0.4); w.hud.close(); await field(); await tap(KEY_E); await wait(0.4); ok = step("the airfield has a window", w.hud.win != null and w.hud.tab == "airfield") and ok; w.hud.close(); Net.send(big); ok = step("bought", await until(func(): return s.crawlers.giant(big) != null and not _big().is_empty(), 3.0)) and ok
	var e := s.crawlers.giant(big); if e == null: return false
	ok = step("lands %.0f m from the shack" % e.to.distance_to(s.home()), await until(func(): return e.lift <= 0.0 and s.terrain.is_rock(e.pos.x, e.pos.y), 40.0)) and ok; await wait(1.5)
	var side := Vector2(cos(e.yaw), -sin(e.yaw)); if side.dot(p.p2() - e.pos) < 0.0: side = -side
	await walk(e.pos + side * (Data.GIANTS[big].half.x + 1.0), 1.2); await tap(KEY_E); ok = step("climbs in", await until(func(): return p.vehicle == e.id, 3.0)) and ok; return ok
## The whole round of the big crawler: field, full hold, airlifter, stores, and a worm that comes too late.
func leviathan() -> bool:
	var ok := await _board(); var s := Net.sim; var p := w.player; var e := s.crawlers.giant(big); if not ok: return false
	await tap(KEY_L); ok = step("L calls the cherub: %.0f s" % e.call, await until(func(): return e.call > 0.0, 2.0)) and ok
	ok = step("carried to the manna", await until(func(): return e.lift <= 0.0 and e.call <= 0.0 and s.spice.amount_at(e.pos) > 0.0, 90.0)) and ok; await wait(1.0); ok = step("still at the wheel, client and host agree to %.1f m" % p.vpos.distance_to(e.pos), p.vehicle == e.id and p.vpos.distance_to(e.pos) < 1.0) and ok
	e.quiet = 1e9; mouse(true); await wait(0.1); mouse(false); var t0 := t; var way := 0.0; var ran := false
	while t - t0 < 400.0 and not ran:   # towards the nearest spice, like somebody at the wheel
		var k := s.spice.seek(e.pos, []); if k < 0: break
		var to := SpiceField.center(k) - e.pos; var off := angle_difference(p.vyaw, atan2(-to.x, -to.y)) if to.length() > 6.0 else 0.0
		key(KEY_W, to.length() > 6.0 and absf(off) < 1.2); key(KEY_A, off > 0.1); key(KEY_D, off < -0.1); var was := e.pos; await wait(0.25); way += was.distance_to(e.pos); ran = e.hopper >= Data.GIANTS[big].cap - 1.0
	key(KEY_W, false); key(KEY_A, false); key(KEY_D, false)
	ok = step("hold %.0f after %.0f s and %.0f m" % [e.hopper, t - t0, way], ran) and ok; ok = step("client shows it: %d" % _big().hopper, absf(_big().hopper - e.hopper) < 5.0) and ok; if p.dig: mouse(true); await wait(0.1); mouse(false)
	var item := "refined" if Data.GIANTS[big].refines else "raw_spice"; var had: float = s.storage.get(item, 0); var hold := e.hopper; await tap(KEY_L); ok = step("carried home", await until(func(): return e.lift <= 0.0 and e.call <= 0.0 and s.terrain.is_rock(e.pos.x, e.pos.y), 90.0)) and ok; await wait(12.0)
	var got: float = s.storage.get(item, 0) - had; ok = step("stores full at %d, the rest stays on board: %.0f" % [s.storage[item], e.hopper], s.storage[item] == int(s.cap) and absf(got + e.hopper + e.dist - hold) < 1.0) and ok
	s.techs.silos = true; var placed := 0; for k in Data.BUILDINGS.silo.cost: s.storage[k] = 9999
	for y in range(-40, 40): for x in range(-40, 40): if placed < 12 and Vector2(x, y).length() > 12 and s.fac.can_place("silo", Vector2i(x, y)) == "" and e.pos.distance_to(Vector2(x, y) * 2.0) > 40.0: s.fac.add("silo", Vector2i(x, y), 0); placed += 1
	s.construction.recount(); s.cap = s.hub_cap(); await until(func(): return e.hopper <= 0.5, 40.0); ok = step("with %d silos the hold empties: %.1f left" % [placed, e.hopper], e.hopper <= 0.5) and ok; got = s.storage[item] - had; ok = step("nothing lost: %.0f of %.0f" % [got + e.hopper + e.dist, hold], absf(got + e.hopper + e.dist - hold) < 1.0) and ok
	await tap(KEY_L); await until(func(): return e.lift <= 0.0 and e.call <= 0.0 and s.spice.amount_at(e.pos) > 0.0, 90.0); await wait(1.0); e.quiet = 3.0; mouse(true); await wait(0.1); mouse(false); ok = step("an old serpent comes", await until(func(): return s.crawlers.hunter(e) != null, 12.0)) and ok
	await wait(1.0); await tap(KEY_L); ok = step("lifted out at once called", await until(func(): return e.lift > 0.0, 30.0)) and ok; ok = step("safe on the rock", await until(func(): return e.lift <= 0.0 and s.terrain.is_rock(e.pos.x, e.pos.y), 60.0) and s.crawlers.giant(big) == e and not p.dead) and ok
	await wait(1.0); await tap(KEY_E); await wait(0.5); return step("climbs out", p.vehicle == 0 and not p.dead) and ok
## At the controls of a flyer: nose to the place, height by the keys. Done when it is over it, slow, at that height above the ground.
func fly_to(to: Vector2, up: float, near: float, limit := 90.0) -> bool:
	var p := w.player; var e := t + limit; var done := false
	while t < e and p.vehicle and not done:
		var d := to - p.vpos; var far := d.length(); var high := p.vy - w.terrain.height(p.vpos.x, p.vpos.y); var want := maxf(up, 28.0) if far > 25.0 else (maxf(up, 9.0) if far > near else up)
		if far > 3.0: p.yaw = atan2(-d.x, -d.y)
		p.pitch = 0.0; var on := far > near * 0.6 and absf(angle_difference(p.vyaw, p.yaw)) < 0.6; var v := p.vspd; var top := clampf(far * 0.22, 1.5, 40.0)
		key(KEY_W, on and v < top); key(KEY_S, v > top + 1.0 or not on and v > 0.6); key(KEY_SPACE, high < want - 1.0); key(KEY_CTRL, high > want + 1.0 or up <= 0.0 and far < near and high > 0.1)
		done = far < near and absf(high - up) < 1.6 and absf(v) < 1.5; await get_tree().process_frame
	for k: Key in [KEY_W, KEY_S, KEY_SPACE, KEY_CTRL]: key(k, false)
	return done
## The airlifter by hand: climb in, hook the giant, out to the spice, set it down, home again.
func pilot() -> bool:
	var s := Net.sim; var p := w.player; var ok := true; await wait(1.0); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.level = 14; s.techs[big] = true; s.credits = 1e6; ok = step("pitch the shack", await place("shack", Vector2i(-2, -2))) and ok
	for k in Data.GIANTS[big].cost: s.storage[k] = 100
	await field(); Net.send(big); ok = step("bought", await until(func(): return s.crawlers.giant(big) != null and not _big().is_empty(), 3.0)) and ok; var g := s.crawlers.giant(big); if g == null: return false
	ok = step("the cherub parks", await until(func(): return s.air.crane() != null and s.air.crane().state == "idle", 60.0)) and ok; var e := s.air.crane(); await wait(1.0); var v: Dictionary = w.ents.view.get(e.id, {}); if v.is_empty(): return step("the client sees it", false)
	ok = step("stands %.0f m from the giant, seen %.1f m above the ground" % [e.pos.distance_to(g.pos), v.node.position.y - w.terrain.height(e.pos.x, e.pos.y)], v.node.visible and absf(v.node.position.y - w.terrain.height(e.pos.x, e.pos.y) - Data.AIRLIFTER.perch) < 0.5) and ok
	await walk(e.pos + (p.p2() - e.pos).normalized() * 7.0, 2.0); await tap(KEY_E); ok = step("climbs in", await until(func(): return p.vehicle == e.id, 3.0)) and ok; if p.vehicle != e.id: return false
	ok = step("over the giant", await fly_to(g.pos, 14.0, 9.0)) and ok; ok = step("prompt: %s" % w.hud._lift_hint(v).get_slice("     ", 3), "hook" in w.hud._lift_hint(v)) and ok
	await tap(KEY_E); ok = step("hooks on", await until(func(): return g.lift > 0.0 and v.dock >= 1.0, 8.0)) and ok; await wait(0.5); var erg: Vector2 = SpiceField.center(s.spice.seek(g.pos, [])); var most := 0.0
	var gv := _big(); var hang := func() -> float: return gv.node.position.distance_to(v.node.position - v.node.basis.orthonormalized().y * Data.AIRLIFTER.high)
	var claws := func() -> float:   # how far the worst of the four is from where it bites
		var h: Dictionary = Lifter.HOLD[big]; var far := 0.0
		for i in 2: for side in [-1.0, 1.0]: var at: Vector2 = h.back if i else h.front; far = maxf(far, (gv.node.global_transform * (Vector3((at.x + 1.7) * side, at.y + 1.7, h.z[i]) * float(h.size))).distance_to(v.node.body.get_node("claw%s%d" % ["L" if side < 0.0 else "R", i]).global_position))
		return far
	ok = step("the claws hold on: %.2f m off" % claws.call(), claws.call() < 1.0) and ok
	var lag := [0.0]; var watch_lag := func() -> void: lag[0] = maxf(lag[0], Vector2(v.node.position.x, v.node.position.z).distance_to(p.vpos))
	get_tree().process_frame.connect(watch_lag)
	var t0 := t; ok = step("over the manna %.0f m away" % erg.distance_to(g.pos), await fly_to(erg, 25.0, 8.0, 120.0)) and ok; most = hang.call(); ok = step("%.0f s in the air; the hull hangs %.2f m off its hooks, host and client %.1f m apart" % [t - t0, most, g.pos.distance_to(p.vpos)], most < 0.1 and g.pos.distance_to(p.vpos) < 1.5) and ok
	get_tree().process_frame.disconnect(watch_lag); ok = step("drawn where it is flown: %.2f m behind at most" % lag[0], lag[0] < 0.05) and ok
	ok = step("and still do in the air: %.2f m off" % claws.call(), claws.call() < 1.0) and ok
	await tap(KEY_E); await wait(0.3); ok = step("too high to let go", int(e.hopper) == g.id) and ok
	ok = step("comes down", await fly_to(p.vpos, 0.0, 9.0, 40.0)) and ok; var top: float = v.node.position.y; await tap(KEY_E); ok = step("set down on manna", await until(func(): return e.hopper == 0.0 and g.lift == 0.0, 3.0) and s.spice.amount_at(g.pos) > 0.0) and ok; await wait(0.3); ok = step("without a jump: %.1f m" % absf(v.node.position.y - top), absf(v.node.position.y - top) < 2.5) and ok
	var nest := s.air.perch(e); var back := await fly_to(nest, 0.0, 6.0, 120.0); ok = step("flies home empty, %.1f m off, %.1f m up, %.1f m/s, %.0f m from the shack" % [p.vpos.distance_to(nest), p.vy - w.terrain.height(p.vpos.x, p.vpos.y), p.vspd, nest.distance_to(s.home())], back) and ok; await tap(KEY_E); await wait(0.6); ok = step("gets out", p.vehicle == 0 and not p.dead and e.driver == 0) and ok
	await wait(2.0); return step("and it stays there: %s" % e.state, e.state == "idle" and e.pos.distance_to(v.pos) < 1.0) and ok
## Host and one client write down where they see the crawler, by the wall clock. See tests/leviathan.sh.
func crawl() -> bool:
	var r := []; var host := Net.sim != null; var ok := true; var note_ := func(): var b := _big(); if not b.is_empty(): r.append([Time.get_unix_time_from_system(), b.pos.x, b.pos.y, b.yaw, b.x, w.ents.high(b), b.node.position.y])
	get_tree().process_frame.connect(note_)
	if host:
		ok = await until(func(): return w.ents.people.size() >= 1 or w.st.players.size() >= 2, 40.0); ok = await _board() and ok; await tap(KEY_L); await wait(2.0); await until(func(): return Net.sim.crawlers.giant(big).lift <= 0.0 and Net.sim.crawlers.giant(big).call <= 0.0, 90.0); await wait(1.0); key(KEY_W, true); await wait(4.0); key(KEY_A, true); await wait(5.0); key(KEY_A, false); key(KEY_W, false); await wait(4.0); Net.send("chat", ["done"]); await wait(1.0)
	else:
		var end := func() -> bool: return not _big().is_empty() and _big().driver != 0 and _big().x <= 0.0 and not w.terrain.is_rock(_big().pos.x, _big().pos.y)
		ok = await until(end, 100.0); await wait(13.0)
	var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify(r)); f.close(); return ok

## A crew of two: the host flies, the other sits at the wheel of the giant, is carried out, and digs.
func _aboard() -> Dictionary:
	for q in w.ents.view.values(): if q.kind == "airlifter": return q
	return {}
func wing_pilot() -> bool:
	var s := Net.sim; var p := w.player; var ok := await until(func(): return s.players.size() >= 2, 60.0); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.level = 14; s.techs[big] = true; s.credits = 1e6; ok = step("pitch the shack", await place("shack", Vector2i(-2, -2))) and ok
	for k in Data.GIANTS[big].cost: s.storage[k] = 100
	await field(); Net.send(big); ok = step("bought and parked", await until(func(): return s.crawlers.giant(big) != null and s.air.crane() != null and s.air.crane().state == "idle" and s.crawlers.giant(big).lift <= 0.0, 90.0)) and ok; var g := s.crawlers.giant(big); var e := s.air.crane(); g.quiet = 1e9; await wait(1.0); await walk(e.pos + (p.p2() - e.pos).normalized() * 7.0, 2.0); await tap(KEY_E); ok = step("pilot in", await until(func(): return p.vehicle == e.id, 3.0)) and ok; if p.vehicle != e.id: return false
	ok = step("the other one is at the wheel", await until(func(): return g.driver != 0 and g.driver != 1, 60.0)) and ok; var who := g.driver
	ok = step("over the giant", await fly_to(g.pos, 14.0, 9.0)) and ok; await tap(KEY_E); ok = step("hooked", await until(func(): return g.lift > 0.0, 8.0)) and ok; await wait(0.5); var erg: Vector2 = SpiceField.center(s.spice.seek(g.pos, []))
	ok = step("over the manna", await fly_to(erg, 25.0, 8.0, 120.0)) and ok; ok = step("still at the wheel", g.driver == who) and ok; ok = step("down", await fly_to(p.vpos, 0.0, 9.0, 40.0)) and ok; await tap(KEY_E); ok = step("set down", await until(func(): return g.lift == 0.0 and e.hopper == 0.0, 3.0)) and ok; var from := g.pos
	await fly_to(p.vpos + Vector2(60, 0), 20.0, 10.0, 30.0); ok = step("it drives off by itself and digs: %.0f m, %.0f on board" % [g.pos.distance_to(from), g.hopper], await until(func(): return g.pos.distance_to(from) > 5.0 and g.hopper > 20.0, 40.0)) and ok; await wait(3.0); return ok
func wing_driver() -> bool:
	var p := w.player; var ok := step("sees both on the ground", await until(func(): return not _big().is_empty() and _big().x <= 0.0 and not _aboard().is_empty() and _aboard().driver != 0, 150.0)); var g := _big(); await wait(0.5)
	var side := Vector2(cos(g.yaw), -sin(g.yaw)); if side.dot(p.p2() - g.pos) < 0.0: side = -side
	await walk(g.pos + side * (Data.GIANTS[big].half.x + 1.0), 1.2); await tap(KEY_E); ok = step("at the wheel", await until(func(): return p.vehicle == g.id, 4.0)) and ok; if p.vehicle != g.id: return false
	ok = step("lifted", await until(func(): return g.x > 0.0, 60.0)) and ok; await wait(1.5); var c := _aboard(); var most := 0.0; var gap := 0.0; var jump := 0.0; var was: Vector3 = p.pos; var top := 0.0; var t0 := t; var up := func() -> Vector3: return c.node.position - c.node.basis.orthonormalized().y * Data.AIRLIFTER.high
	while g.x > 0.0 and t - t0 < 150.0:
		await get_tree().process_frame; most = maxf(most, g.node.position.distance_to(up.call())) if g.x > 0.0 else most; gap = maxf(gap, p.pos.distance_to(g.node.position)) if g.x > 0.0 else gap; var d := p.pos.distance_to(was); jump = maxf(jump, d); was = p.pos; top = maxf(top, p.pos.y - w.terrain.height(p.pos.x, p.pos.z))
	ok = step("carried for %.0f s, up to %.0f m high" % [t - t0, top], top > 15.0 and t - t0 > 5.0) and ok; ok = step("hangs %.2f m off the hooks at most, rider %.2f m from the hull, largest step %.1f m" % [most, gap, jump], most < 0.5 and gap < 1.5 and jump < 6.0) and ok
	await wait(1.0); ok = step("still at the wheel, on the sand", p.vehicle == g.id and not p.dead and absf(p.pos.y - w.terrain.height(p.pos.x, p.pos.z)) < 1.0) and ok; var from := p.vpos; mouse(true); await wait(0.1); mouse(false); key(KEY_W, true); ok = step("drives and digs", await until(func(): return p.vpos.distance_to(from) > 8.0 and g.hopper > 20.0, 40.0)) and ok; key(KEY_W, false); await wait(4.0); return ok
func net() -> bool:
	var herd := [0, 0]; Net.swift.connect(func(id: String, b: PackedByteArray): herd[0] += int(id == "beasts"); herd[1] = maxi(herd[1], b.size()))
	Net.message.connect(func(m: String, d: Variant): if m == "chat" and d[1] == "looked": _looked[d[0]] = true)
	Net.message.connect(func(m: String, d: Variant): if m == "chat" and d[1] == "carried": _carry[d[0]] = true)
	var asked := {}; var took := []; var seen := [Net.sent]; get_tree().process_frame.connect(func(): if Net.sent > seen[0]: for i in range(seen[0] + 1, Net.sent + 1): asked[i] = Time.get_ticks_msec(); seen[0] = i)
	Net.message.connect(func(m: String, d: Variant): if m == "me": for i in asked.keys(): if i <= d[5]: took.append(Time.get_ticks_msec() - asked[i]); asked.erase(i))   # how long until the host has done it and we know
	var me := w.my_id; seed(me); await wait(1.5); var p := w.player; var ang := (String(Net.my_name).to_int() - 1) * TAU / 8.0; await walk(Vector2.from_angle(ang) * 46.0, 3.0, 14.0); await until(func(): return t > 17.0, 20.0); var base := Vector2i(floori(p.pos.x * 0.5) - 3, floori(p.pos.z * 0.5) + 2)
	Net.send("chat", ["hello from %d" % me]); for i in 6: w.guess.act("build", ["belt1", base + Vector2i(i, 0), 0])
	w.guess.act("remove", [w.fac.at(base + Vector2i(5, 0)).id if w.fac.at(base + Vector2i(5, 0)) else 0]); await wait(1.5)   # taken back before the host has even heard of it
	var turn := w.fac.at(base + Vector2i(4, 0)); if turn: for i in 3: w.guess.act("rotate", [turn.id])
	await _fallen(String(Net.my_name).to_int()); key(KEY_W, true)
	for i in 14:
		p.yaw = randf() * TAU; p.weapon = 1
		if i == 5: await tap(KEY_SPACE)
		if i % 3 == 0: p.blade.attack(i % 2 == 0)
		await wait(1.0)
	key(KEY_W, false); Settings.profile.look = Look.to_text(Look.any(w.my_id)); Net.send("look", [World.mine()]); var worn := func(i: int): return World.mine() if i == w.my_id else w.looks.get(i)
	# the bots are seconds apart. Everybody's look is the last thing they do and comes after all their other news, so then the worlds can be compared
	var late := func() -> Array: return w.ents.people.keys().filter(func(i): return worn.call(i) != Look.any(i))
	await until(func(): return late.call().is_empty(), 40.0); var looks: Array = w.ents.people.keys().map(func(i): return [i, worn.call(i)])
	looks.sort(); var r := {id = me, players = w.ents.people.size(), names = w.st.players.size(), buildings = w.fac.all.size(), hash = hash(w.fac.nat.belt_ids()), credits = w.st.credits, looks = hash(looks), late = late.call().size(), rots = hash(w.fac.nat.belt_ids().duplicate() as Array + Array(w.fac.nat.belt_ids()).map(func(q): return w.fac.all[q].rot)), guesses = w.guess._temps.size() + w.guess.spent.size(), ext = w.st.ext, took = took, lying = w.ents.people.values().filter(func(q): return q.get("dead", false)).size(), herd = herd}; var all := w.ents.people.size() >= 8
	await _carried(r); var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify(r)); f.close(); if r.get("left", false): return all
	await until(func(): return Array(DirAccess.get_files_at(out.get_base_dir())).filter(func(q): return q.ends_with(".json")).size() >= 8, 25.0); return all   # nobody leaves before the slowest has looked around

## Two fall where they built. Bot5 bears Bot3 for 4 s and sets them down, so Bot3 lies there until everybody has compared the worlds. Bot4 wakes.
func _fallen(num: int) -> void:
	if w.st.players.size() < 5 or num not in [3, 4, 5]: return
	var p := w.player; var f := w.feature("lazarus")
	if num < 5: Net.send("took", [200.0, p.p2(), false, ""]); step("fallen", await until(func(): return f.mine(), 10.0))
	if num == 4: step("awake", await until(func(): return p.target.get("use", "") == "wake", 3.0)); await tap(KEY_E); step("up again", await until(func(): return not p.dead, 12.0))
	if num != 5: return
	var id := 0; for q in w.st.players: if q[1] == "Bot3": id = q[0]
	step("a body", await until(func(): return f.bodies.has(id), 30.0)); var there := func() -> Vector3: return w.ents.people[id].pos
	await walk(Vector2(there.call().x, there.call().z), 2.0, 40.0); p.weapon = 0; var e := t + 15.0
	var since := t
	while t < e and w.ents.load_() != id:
		if t - since > 2.0: await _around(there.call()); since = t
		var d: Vector3 = there.call() - p.pos; p.yaw = atan2(-d.x, -d.z); p.pitch = -0.5; key(KEY_W, d.length() > 1.6); await get_tree().process_frame
		if p.target.get("use", "") == "bear" and p.target.id == id: key(KEY_W, false); await tap(KEY_E); await wait(0.6)   # longer than a guess lasts: the host agrees
	key(KEY_W, false); bore = w.ents.load_() == id; p.yaw += PI * 0.5; key(KEY_W, true); await wait(4.0); key(KEY_W, false); bore = bore and w.ents.load_() == id; await tap(KEY_E); step("borne and set down", bore and await until(func(): return w.ents.load_() == 0, 3.0))
var bore := false
## From where you stand somebody else is nearer, or a machine behind them is what you point at: a few steps to the side, and look again from there.
func _around(at: Vector3) -> void: var p := w.player; var d := at - p.pos; p.yaw = atan2(-d.x, -d.z) + 1.3; key(KEY_W, true); await wait(0.5); key(KEY_W, false)

## Every second bot lifts the one before it and throws them after 2 s. The last one leaves the game with its friend on the shoulder. Then
## nobody may hang on somebody who is gone, and all can walk. Only once everybody has compared the worlds: from then on somebody is missing.
var _looked := {}; var _carry := {}
func _carried(r: Dictionary) -> void:
	var p := w.player; var n: int = w.st.players.size(); var num := String(Net.my_name).to_int(); var ids := {}; for q in w.st.players: ids[String(q[1]).to_int()] = q[0]
	Net.send("chat", ["looked"]); await until(func(): return _looked.size() >= n, 40.0); p.weapon = 0; r.lifts = num % 2 == 0; r.bore = bore
	if p.dead: await tap(KEY_E); step("Bot3 up", await until(func(): return not p.dead, 10.0))
	if num == 6: await wait(32.0)
	if r.lifts:
		var id: int = ids.get(num - 1, 0); var there := func() -> Vector3: return w.ents.people[id].pos if w.ents.people.has(id) else p.pos
		await until(func(): return not w.ents.people.get(id, {}).get("dead", false), 15.0); await walk(Vector2(there.call().x, there.call().z), 2.0, 20.0); var e := t + 25.0
		var since := t
		while t < e and w.ents.load_() != id:
			if t - since > 2.0: await _around(there.call()); since = t
			var d: Vector3 = there.call() - p.pos; p.yaw = atan2(-d.x, -d.z); p.pitch = -0.15; key(KEY_W, d.length() > 1.6); await get_tree().process_frame
			if p.target.get("use", "") == "lift" and p.target.id == id: key(KEY_W, false); await tap(KEY_E); await wait(0.6)   # longer than a guess lasts: the host agrees
		key(KEY_W, false); r.lifted = w.ents.load_() == id
		if num == n: r.left = r.lifted; Net.send("chat", ["carried"]); await wait(0.5); return   # said before they are gone
		await wait(1.4); mouse(true); mouse(false); Net.send("chat", ["carried"])
	@warning_ignore("integer_division")
	await until(func(): return _carry.size() >= n / 2, 60.0)   # a friend stands still until whoever has the longest way was there
	if n % 2 == 0: await until(func(): return not w.ents.people.has(ids.get(n, 0)), 45.0)
	await wait(3.0)
	r.attached = w.ents.people.values().filter(func(q): return q.on < 0 and not w.ents.people.has(-q.on)).size(); r.moved = 0.0
	for i in 4: var from := p.p2(); p.yaw += PI * 0.5; key(KEY_W, true); await wait(1.0); key(KEY_W, false); r.moved = maxf(r.moved, p.p2().distance_to(from))

## Two clients. Bot1 walks a circle and drives, Bot2 watches it and times its own actions. See tests/feel.sh.
func feel() -> bool:
	var p := w.player; var lead := Net.my_name == "Bot1"; await until(func(): return w.ents.people.size() >= 2, 20.0); var r := {}; var dt := func() -> float: return get_process_delta_time()
	if lead:
		for i in 2: Net.send("harvester")
		await walk(Vector2(30, 20), 2.0, 8.0); key(KEY_W, true); key(KEY_SHIFT, true); var e := t + 12.0
		while t < e: p.yaw += 0.35 * dt.call(); await get_tree().process_frame
		key(KEY_W, false); key(KEY_SHIFT, false); var h := _nearest()
		for q in w.ents.view.values(): if q.kind == "harvester" and q.pos.x < h.pos.x: h = q   # the western one. The other one has this one in its way, and which is nearer hangs on how fast the machine is
		await walk(h.pos, 7.0, 15.0); await wait(0.2); p.use.now(); await until(func(): return p.vehicle != 0, 3.0); key(KEY_W, true); key(KEY_A, true); await wait(3.0); key(KEY_A, false); await wait(3.5); key(KEY_A, true); await wait(8.5); key(KEY_A, false); key(KEY_W, false)
	else:
		await wait(6.0); var id: int = w.ents.people.keys().filter(func(k): return k != w.my_id)[0]; r.walk = await _even(func(): var q: Vector3 = w.ents.people[id].pos; return Vector2(q.x, q.z), 8.0)
		var b := Vector2i((p.p2() * 0.5).floor()); b += [Vector2i(3, 3), Vector2i(-3, 3), Vector2i(3, -3), Vector2i(-3, -3), Vector2i(-6, 0)].filter(func(q): return w.fac.can_place("belt1", b + q) == "")[0]; p.builder.set_build("belt1"); await look(w.terrain.at((Vector2(b) + Vector2(0.5, 0.5)) * 2.0)); r.build = await _time(func(): var laid: Vector2i = p.builder.path[0][0]; mouse(true); mouse(false); return w.fac.at(laid) == null, func(): return w.fac.at(p.builder.tile_at(p.builder.cursor)) != null); p.builder.set_build("")   # every world has its tree somewhere else
		var car := func(): return w.ents.view.values().filter(func(q): return q.driver == id)
		await until(func(): return car.call().size() > 0, 25.0); await wait(3.0)
		if car.call().size() > 0: var c: Dictionary = car.call()[0]; r.drive = await _even(func(): return c.pos, 7.0)
		# a refused building must vanish again and give its price back
		# so far off that the host will not have it, and on ground where it could stand: every garden has water and slopes elsewhere
		var far := Vector2i((p.p2() * 0.5).floor()); var spots := range(240).map(func(i): return far + Vector2i((Vector2.from_angle(i * TAU / 24.0) * (60.0 + i / 24 * 3.0)).round())).filter(func(q): return w.fac.can_place("silo", q) == "")
		r.spots = spots.size(); var plates: int = w.st.storage.plate; w.guess.act("build", ["silo", spots[0] if spots else far, 0]); r.guessed = w.fac.all.keys().any(func(k): return k >= Guess.TEMP); await wait(1.2); r.refused = not w.fac.all.keys().any(func(k): return k >= Guess.TEMP) and w.st.storage.plate >= plates
		await walk(_nearest().pos, 7.0, 20.0); await wait(0.3); r.enter = await _time(func(): p.use.now(), func(): return p.vehicle != 0); await wait(0.6); r.leave = await _time(func(): p.use.now(), func(): return p.vehicle == 0); await wait(1.0); r.stayed = p.vehicle == 0 and not p.dead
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
	@warning_ignore("integer_division")
	var s := v.duplicate(); s.sort(); var m: float = s[s.size() / 2]; var bad := 0; var dev := 0.0
	for x in v: bad += int(x < m * 0.3 or x > m * 2.0); dev += absf(x - m)
	return {speed = m, stutter = 100.0 * bad / v.size(), uneven = 100.0 * dev / v.size() / maxf(m, 0.01)}

# ---------------------------------------------------------------- Discord status
var _missed := 0
## Waits until the status reads like this.
func says(want: String) -> void:
	var re := RegEx.create_from_string("^" + want + "$"); var good := await until(func(): return re.search(Discord.it.activity().details) != null, 5.0)
	var a := Discord.it.activity(); step("%s   |   %s   |   %s   |   %s" % [a.details, a.state, a.assets.large_text, a.assets.get("small_text", "")] + ("" if good else "      WANTED " + want), good); if not good: _missed += 1
func put_at(v: Vector2) -> void: w.player.pos = w.terrain.at(v); w.player.vel = Vector3.ZERO; await wait(0.2)
func add(type: String, at: Vector2i) -> void: Net.sim.storage.plate = 500; Net.sim.storage.gear = 500; Net.send("build", [type, at, 0])
func status() -> bool:
	var s := Net.sim; var p := w.player; await wait(1.0); s.raid_t = 1e9; s.rogue_t = 1e9; s.storm_t = 1e9; s.worm_cd = 1e9; s.clock = 0.4; var erg := Data.erg_center(0); var deep: Vector2 = w.terrain.deeps[0]; make_room(s)
	await until(func(): return s.players.size() > 1, 60.0)   # the friend may need long to load, and has to be here while there is something to show
	await says("Just landed, no roof yet")
	p.builder.set_build("shack"); await says("Building at the landing"); p.builder.set_build(""); add("shack", Vector2i(-2, -2)); await says("Settling in at home"); add("smelter", Vector2i(8, 8)); await says("Running the works at home")
	s.clock = 0.95; await says("Running the works at home at night"); s.clock = 0.4
	await put_at(erg); await says("On foot in the First Meadow"); key(KEY_C, true); await says("Treading softly in the First Meadow"); key(KEY_C, false); await wait(0.3)
	p.weapon = 2; mouse(true); await says("Sifting manna by hand in the First Meadow"); mouse(false); p.builder.set_build("belt1"); await says("Building in the First Meadow"); p.builder.set_build(""); await says("Sifting manna by hand in the First Meadow")   # still counts
	Discord.it.seen.left = 0.0; w.hud.open("map"); await says("Reading the map"); w.hud.close()
	var o = w.terrain.ores[0]; await put_at(o.pos); p.weapon = 2; p.pitch = -0.6; mouse(true); await says("Digging %s by hand .*" % Data.ITEMS[o.item].name.to_lower()); mouse(false); await wait(0.3); Discord.it.seen.left = 0.0
	Discord.it.seen.still = 1e3; await says("Taking a break .*"); p.yaw += 0.5; await says("On foot .*|Running .*")
	# storm, with and without a roof
	s.storming = true; s.storm_t = 1e9; s.storm = 1.0; await put_at(erg); await says("Out in a whirlwind in the First Meadow"); s.storming = false; s.storm = 0.0; s.storm_t = 1e9; await says("On foot in the First Meadow")
	await put_at(Vector2(0, 8)); await wait(0.3); s.storage.plate = 900; Net.send("build", ["room", Vector2i(3, -1), 1]); await wait(0.6); await put_at(Vector2(9, -1)); await says("Indoors at home"); s.storming = true; s.storm = 1.0; await says("Sheltering from a whirlwind at home"); s.storming = false; s.storm = 0.0; await wait(0.6)
	await put_at(Vector2(0, 8)); p.tools.kneel_t = 0.9; await says("Mending at home"); await wait(1.0); Discord.it.seen.left = 0.0; await put_at(erg)
	# vehicles
	var h := s.spawn("harvester", erg + Vector2(6, 0)); h.maxhp = 600.0; h.hp = 600.0; h.state = "idle"; await until(func(): return w.ents.view.has(h.id), 5.0); p.riding.enter(h.id, h.pos, 0.0); Net.send("enter", [h.id]); await says("Driving a harvester in the First Meadow")
	mouse(true); p.dig = true; await says("Harvesting manna in the First Meadow"); p.dig = false; mouse(false); s.storming = true; s.storm = 1.0; await says("Driving a harvester in the First Meadow, in a whirlwind"); s.storming = false; s.storm = 0.0; h.hopper = 300.0; await says("Hauling a full hopper in the First Meadow"); h.hopper = 0.0
	var worm := s.serpents.spawn_worm(h.pos); worm.pos = h.pos + Vector2(110, 0); await says("Driving a harvester in the First Meadow, a serpent close by"); s.ents.erase(worm.id)
	h.lift = 1.0; await says("Lifted out by a seraph"); h.lift = 0.0; var lost := s.spawn("wreck", h.pos + Vector2(8, 0)); lost.home = 0; lost.hopper = h.id; await says("Towing a lost harvester in the First Meadow"); s.ents.erase(lost.id); await wait(0.3); await tap(KEY_E); await wait(0.5)
	var g := s.spawn("harvester", erg + Vector2(0, 40), "leviathan"); g.maxhp = 9e5; g.hp = 9e5; g.state = "idle"; g.quiet = 1e9; await until(func(): return w.ents.view.has(g.id), 5.0); p.riding.enter(g.id, g.pos, 0.0); Net.send("enter", [g.id]); await says("Driving the leviathan in the First Meadow"); g.lift = 0.6; g.from = g.pos; g.to = g.pos; g.span = 1e6; await says("In the air with the leviathan")
	g.lift = 0.0; p.riding.enter(0, p.vpos, p.vyaw); Net.send("exit", [p.vpos, p.vy, p.vyaw]); await wait(0.5); s.ents.erase(g.id)
	var f := s.spawn("thopter", Vector2(20, 20)); f.maxhp = 100.0; f.hp = 100.0; await until(func(): return w.ents.view.has(f.id), 5.0); await put_at(Vector2(22, 22)); p.riding.enter(f.id, f.pos, 0.0); Net.send("enter", [f.id]); await says("In a wheel of eyes at home")
	key(KEY_SPACE, true); await says("Flying over home"); key(KEY_SPACE, false); p.riding.enter(0, p.vpos, p.vyaw); Net.send("exit", [p.vpos, p.vy, p.vyaw]); await wait(0.5)
	# worms
	s.techs.thumpers = true; s.techs.hooks = true; s.gear["*"] = ["hooks"]; await put_at(deep); s.storage.plate = 500; s.storage.gear = 500; await wait(0.5); await tap(KEY_H); await wait(1.5); p.pitch = -0.5; for b: Factory.B in s.fac.machines: if b.kind == "thumper": Net.send("thump", [b.id])
	await says("Calling a serpent in .*"); worm = s.serpents.spawn_worm(deep, false, true, "brood"); worm.pos = deep + Vector2(20, 0); worm.state = "circle"; worm.t = 0.0; await says("Waiting to climb a serpent in .*"); p.riding.ride(worm.id); Net.send("mount", [worm.id]); await says("Riding a serpent in .*")
	p.riding.ride(0); Net.send("dismount"); await wait(0.5); s.ents.erase(worm.id); s.players[1].hp = 100.0; await wait(1.0)
	# raids
	await put_at(Vector2(0, 12)); s.level = 3; s.start_raid(1); await says("Running the works at home, House of Gihon on its way"); s.raid.t = 0.5; await says("Defending home against House of Gihon, \\d+ left"); await put_at(erg); await says("On foot in the First Meadow, House of Gihon attacking home|Fighting House of Gihon, \\d+ left")
	for e: Sim.Ent in s.ents.values(): if e.kind == "enemy": e.pos = Vector2(10, 14); e.hp = 1e5; e.maxhp = 1e5
	await put_at(Vector2(0, 12)); await says("Fighting House of Gihon, \\d+ left"); s.players[1].shield_hp = 0.0; s.harm.hurt_player(s.players[1], 1e4, Vector2(3, 12), false); await says("Returned to dust.*"); for e: Sim.Ent in s.ents.values(): if e.kind == "enemy": s.ents.erase(e.id)
	# ranks: on the way, and beyond the last one
	s.spice.nat.extracted = s.spice.reserve * 1.32; s.level = Data.PROPHECIES.size() - 1; var end := await until(func(): return Discord.it.activity().state == "Keeper of Eden 7, 39% to the next step" or Discord.it.activity().state == "Keeper of Eden 7, 40% to the next step", 5.0); step("beyond the last rank: %s" % Discord.it.activity().state, end); if not end: _missed += 1
	await until(func(): return s.players.size() == 1, 20.0); await wait(6.0)   # the pipe is slower than this bot
	for i in 40: if Discord.it._n < 8: s.spice.nat.extracted *= 1.05; await wait(1.0)   # a quick run has said too little to show that it keeps to five in 20 s
	return _missed == 0

## Is a giant carried smoothly? Writes down hull, crane and camera in every frame of a whole flight, and looks for jerks: changes of
## speed within one frame, in m/s for places and degrees/s for turns. Something this heavy has none.
func smooth() -> bool:
	var tape := []; var p := w.player; var ok: bool = await _board(); var g := _big(); if not ok or g.is_empty(): return false
	var rec := func() -> void:
		var l: Node3D = g.get("lift") if g.get("lift") else null; var q: Basis = g.node.basis.orthonormalized(); var c: Basis = p.cam.global_basis
		tape.append([t, g.node.position, q, l.position if l and l.visible else Vector3.INF, l.basis.orthonormalized() if l and l.visible else Basis(), p.cam.global_position, c, g.x, g.node.position.y - w.terrain.height(g.pos.x, g.pos.y)])
	await wait(1.0); get_tree().process_frame.connect(rec); await tap(KEY_L); ok = step("in the air", await until(func(): return g.x > 0.0 and g.x <= 1.0, 40.0)) and ok; ok = step("and down again", await until(func(): return g.x <= 0.0, 90.0)) and ok; await wait(6.0); get_tree().process_frame.disconnect(rec)
	var slow := maxf(1.0, (tape[-1][0] - tape[0][0]) / tape.size() * 60.0)   # the limits are meant for 60 frames a second, longer frames hold more of the same movement
	for q in [["hull", 1, 2, 4.0, 25.0], ["airlifter", 3, 4, 5.0, 45.0], ["camera", 5, 6, 4.0 if p.cab.on else 2.5, 25.0 if p.cab.on else 5.0]]:   # in the cab it goes with the hull
		var worst := 0.0; var at := 0.0; var spin := 0.0; var spin_at := 0.0; var sum := 0.0; var n := 0
		for i in range(2, tape.size()):
			var a: Array = tape[i - 2]; var b: Array = tape[i - 1]; var c: Array = tape[i]; if not (a[q[1]].is_finite() and b[q[1]].is_finite() and c[q[1]].is_finite()) or q[0] == "camera" and c[7] < 0.005: continue   # it may shake as the thing touches down
			var d1: float = maxf(b[0] - a[0], 0.001); var d2: float = maxf(c[0] - b[0], 0.001); var j: float = ((c[q[1]] - b[q[1]]) / d2 - (b[q[1]] - a[q[1]]) / d1).length(); sum += j; n += 1
			if j > worst: worst = j; at = c[7]
			var r: float = rad_to_deg((_turn(b[q[2]], c[q[2]]) / d2 - _turn(a[q[2]], b[q[2]]) / d1).length()); if r > spin: spin = r; spin_at = c[7]
		ok = step("%s: at most %.2f m/s and %.1f degrees/s of jerk in one frame (at %.2f, %.2f of the lift), %.3f m/s on average" % [q[0], worst, spin, at, spin_at, sum / maxi(n, 1)], n > 600 and worst < q[3] * slow and spin < q[4]) and ok
	var low := INF; for q in tape: if q[7] > 0.25 and q[7] < 0.7: low = minf(low, q[8])
	ok = step("never lower than %.0f m over the hills on the way" % low, low > 30.0) and ok
	if out: var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify(tape.map(func(q): return [q[0], q[1].x, q[1].y, q[1].z, q[3].x if q[3].is_finite() else 0.0, q[3].y if q[3].is_finite() else 0.0, q[3].z if q[3].is_finite() else 0.0, q[5].x, q[5].y, q[5].z, q[7], q[8]]))); f.close()
	return ok
func _turn(a: Basis, b: Basis) -> Vector3: var q := (b * a.inverse()).get_rotation_quaternion(); var an := wrapf(q.get_angle(), -PI, PI); return q.get_axis() * an if absf(an) > 1e-5 else Vector3.ZERO

# ---------------------------------------------------------------- the flood
## A crew lets it rain, loads the ark and goes over. `main._on` makes a new bot with every welcome, so what has happened so far is in `_f`, and
## `_watch` looks on while there is no world at all. --crew: how many let it rain, --full: how many make the covenant and land, --lead x: asks and gives without being the host.
## --die now: the host is killed in the first frame after the landing, --die written: once the new garden is on the disk, at the latest when its own world stands.
static var _f := {}
static func _fails(what: String) -> void: _f.failed.append(what)
static func _hears(m: String, d: Variant) -> void:
	if m == "me": _f.seq = d[5]
	if m == "welcome": _f.welcomes += 1; _f.looks = d.looks.size(); _f.asked = Time.get_ticks_msec(); _f.work = _work(); _f.pos = {}
static func _watch() -> void:
	var m = _f.main; if m.args.has("die") and Net.sim and Net.sim.planet == 2 and (m.args.die == "now" or not Net.saver.writing() or not Net.hold): print("KILLED, its own world %s" % ("still to come" if Net.hold else "there")); OS.kill(OS.get_process_id())
	_f.menu += int(m.menu != null); _f.mute += int(Net.unanswered()); var sh = _f.shown.get_script() if is_instance_valid(_f.shown) else null; if sh: _f.covers[sh.get_global_name()] = true
	for c in m.get_tree().root.get_children(): if c is CanvasLayer and c.get_script(): _f.shown = c
	var x: World = m.world; if not is_instance_valid(x) or not x.is_inside_tree() or not x.hud: return
	var ph: int = x.st.get("parts", {}).get("flood", {}).get("phase", 0); if ph != _f.phase: _f.phase = ph; print("PHASE %d" % ph)
	if x.planet == 1: return
	var at := {}; for id: int in x.ents.people: at[id] = x.player.pos if id == x.my_id else x.ents.people[id].get("at", x.ents.people[id].pos)
	for id in at: if _f.pos.has(id): _f.jump = maxf(_f.jump, (at[id] as Vector3).distance_to(_f.pos[id]))
	_f.pos = at
func flood() -> bool:
	var first := _f.is_empty(); if first: _f = {main = w.get_parent(), menu = 0, mute = 0, failed = [], seq = -1, welcomes = 1, looks = 0, asked = 0, work = [0, 0.0], pos = {}, phase = 0, jump = 0.0, covers = {}, shown = null, had = 0}; Net.failed.connect(_fails); Net.message.connect(_hears); get_tree().process_frame.connect(_watch); print("BOT stands")
	if first: Settings.profile.look = Look.to_text(Look.any(w.my_id)); Net.send("look", [World.mine()])
	if first and w.planet > 1: _f.welcomes = 2; _f.looks = -1; _f.asked = Time.get_ticks_msec(); _f.work = _work(); print("BOT never saw the old garden")   # so slow that the ark had landed before its first world stood
	var a: Dictionary = _f.main.args; var full := int(a.get("full", "1")); if w.planet > 1: return await _over(full)
	await until(func(): return not is_instance_valid(Loading.now), 90.0); var p := w.player
	var ark := func() -> Dictionary: return w.st.get("parts", {}).get("flood", {})
	var lead := Net.sim != null or a.has("lead"); var v := w.feature("votes"); var me := Net.my_name
	await until(func(): return w.st.players.size() >= int(a.get("crew", "1")) or ark.call().get("phase", 0) > 0, 120.0)
	if ark.call().get("phase", 0) < 2:
		if lead: _f.had = w.fac.all.size(); p.pos = w.terrain.at(ark.call().table + Vector2(2, 2)); await wait(1.0); Net.send("rain")
		await until(func():
			if v.key == "rain" and v.may and v.picked < 0: v._choose(0)
			return ark.call().get("phase", 0) > 0, 90.0)
		var side := Vector2(0, 1) if ark.call().yaw != 0.0 else Vector2(1, 0); p.pos = w.terrain.at(ark.call().at + side * 10.0 + side.orthogonal() * 3.0 * ["Eden", "Abel", "Enoch"].find(me)); await wait(0.5)
		if lead: for q in Data.ARK.storeys: for k: String in q: Net.send("ark_give", [k, Flood.need(k)])
		var kinds := func() -> Array: return ark.call().rows.map(func(r): return r[0])
		var alone := int(a.get("crew", "1")) == 1; await until(func(): return ark.call().room == Data.ARK.most, 10.0)
		if me == "Abel" or alone: Net.send("ark_load", ["flood", "silo"]); Net.send("ark_load", ["flood", "labour"])
		if me == "Enoch" or alone: await until(func(): return "psalm" in kinds.call(), 10.0); Net.send("ark_unload", ["flood", "labour"]); Net.send("ark_load", ["flood", "plate"])
		_said(step("loaded", await until(func(): return kinds.call() == ["building", "item"], 20.0)), ark.call()); Net.send("ark_in"); _said(step("aboard", await until(func(): return p.on > 0, 5.0)), ark.call()); Net.send("ark_ready", [true])
	await until(func():
		if ark.call().get("phase", 0) == 3 and v.key == "covenant" and v.may and v.picked < 0 and w.st.players.size() >= full and w.st.players.all(func(q): return q[0] == w.my_id or w.looks.has(q[0])): v._choose(1)   # when their first world stands, too, they say what they look like
		return false, 120.0)
	return step("a new garden", false)
## This bot is gone before anybody reads its notes.
func _said(well: bool, about: Variant) -> void: if not well: print("BOT FAIL ", log_.back(), " ", about)
## In the new garden: walks, builds a chest, waits until everybody's stands there, and writes down what it sees.
func _over(full: int) -> bool:
	var took: int = Time.get_ticks_msec() - _f.asked; var now := _work(); var work := [now[0] - _f.work[0], now[1] - _f.work[1]]; var p := w.player; await until(func(): return w.st.players.size() >= full and w.ents.people.size() >= full, 40.0); var moved := 0.0; var out_ := Vector2(p.pos.x, p.pos.z).angle()
	for i in 4:
		var from := p.p2(); p.yaw = -out_ - PI * 0.5 + PI * 0.5 * i; key(KEY_W, true); await wait(1.5); key(KEY_W, false); moved = maxf(moved, p.p2().distance_to(from)); if moved > 5.0: break
	var chests := func() -> Array: return w.fac.all.values().filter(func(b): return b.type == "crate")
	var turn := mini(["Eden", "Abel", "Enoch", "Seth"].find(Net.my_name), full - 1); await until(func(): return chests.call().size() >= turn, 15.0)   # two may arrive on one spot, and would want the same tile
	var crate_at := nearest("crate", Vector2i((p.p2() * 0.5).floor()) + Vector2i(2, 2)); w.guess.act("build", ["crate", crate_at, 0])
	_said(step("everybody's chest", await until(func(): return chests.call().size() >= full and w.guess._temps.is_empty(), 40.0)), [crate_at, chests.call().map(func(b): return b.pos)]); await wait(maxf(0.0, 10.0 - t)); await until(func(): return _f.seq == Net.sent, 5.0)
	var worn := func(i: int) -> PackedByteArray: return World.mine() if i == w.my_id else w.looks.get(i, PackedByteArray())
	var all: Array = w.fac.all.values().map(func(b): return [b.id, b.type, b.pos, b.rot]); all.sort()
	var r := {name = Net.my_name, mine = w.my_stat()[Rows.Crew.NAME], id = w.my_id, seed = w.terrain.seed, planet = w.planet, covenant = w.covenant, buildings = all.size(), hash = hash(all), chests = chests.call().size(), gifts = w.st.gifts, plates = w.st.storage.get("plate", 0), psalms = w.st.psalms, names = w.st.players.map(func(q): return q[1]), naked = w.ents.people.keys().filter(func(i): return worn.call(i) != Look.any(i)).size(),
		looks = _f.looks, sent = Net.sent, seq = _f.seq, jump = _f.jump, moved = moved, menu = _f.menu, mute = _f.mute, failed = _f.failed, covers = _f.covers.keys(), took = took, work = work, welcomes = _f.welcomes, had = _f.had, planets = Settings.profile.planets, ng = Settings.achievements.has("ng_plus"), temps = w.guess._temps.size(), phase = _f.phase}
	var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify(r)); f.close(); print("REPORT")
	await until(func(): return Array(DirAccess.get_files_at(out.get_base_dir())).filter(func(q): return q.ends_with(".json")).size() >= full, 60.0); if Net.sim: await until(func(): return w.st.players.size() < 2 and not Net.saver.writing(), 8.0)
	return true
