extends "res://tests/view_spec.gd"
## The day of rest: its games, votes and what is put back.

## A game of the day of rest takes you from wherever you are, and puts you back to the metre, whatever you were in the middle of.
func test_put_back() -> void:
	var s := Sim.new(5); s.trust = true; s.days = 6; s.clock = 0.4; var a := s.join(1, "A"); s.join(2, "B"); var w := Hall.new(); w.terrain = s.terrain; w.fac = s.fac; w.ents.w = w; w.player.w = w; w.nat.setup(8); var p := w.player; Net.sim = s; s.parts.sabbath.begin()
	s.emit = func(m, d, to = 0):
		if to == 1 and m == "held": p.seating.told(d)
		elif to == 1 and m == "ride": p.riding.ridden(d)
		elif to == 1 and m == "drive": p.riding.driven(d)
	for id in ["race", "derby", "hide"]:
		var at := s.terrain.at(Vector2(70, 70)); a.pos = at; p.pos = at; p.bound = true; p.manner = Figures.TUMBLE; p.tumbling = true; p.seating.asked = 99; p.riding.asked = 99; s.request(1, "game_call", [id]); s.request(2, "game_join", []); for i in 31: s.tick()
		var g: Games = s.parts.games; ok(g.phase == "set" and p.worm == a.worm and p.vehicle == a.vehicle and p.worm + p.vehicle == g.who[1].ent and not p.bound, "%s: on what is lent" % id); if id == "hide": ok(p.pos == a.pos and p.pos != at and not p.tumbling and p.manner == 0, "on your own feet, elsewhere")
		p.pos = Vector3(300, 50, 300); s.request(2, "game_leave", []); ok(g.phase == "" and p.worm == 0 and p.vehicle == 0 and p.pos == at and p.vel == Vector3.ZERO, "%s: back where you stood: %s" % [id, p.pos])
	Net.sim = null; s.emit = func(_m, _d, _p = 0): pass

# ---------------------------------------------------------------- the seventh day
## What a game shows, and what it must not: who hides is on no list of anybody who could look for them.
func test_games_view() -> void:
	var G: GDScript = load("res://scripts/client/features/games.gd"); var at := Vector2(100, 40)
	ok(G.gate_passed(Vector2(100.5, 26.5), Vector2(99.5, 26.5), at), "a step past it, 13.5 m from its middle"); ok(not G.gate_passed(Vector2(100.5, 25.0), Vector2(99.5, 25.0), at), "15 m away it is not"); ok(G.gate_passed(Vector2(80, 38), Vector2(120, 38), at), "nor does a long step jump over it")
	var r: Dictionary = await _rest(["Ada", "Bo", "Cy"]); var s: Sim = r.s; var w: World = r.w; var f: Feature = r.f; var h = w.hud
	ok(not w.resting() and f.page() == [] and w.command("games") == null, "a day of work: no games"); s.parts.sabbath.begin(); r.go.call(0.3); ok(w.resting() and f.page() == ["games", "Games"], "rest"); ok(h.seen().size() == 3, "everybody is shown")
	s.request(2, "game_call", ["hide"]); r.go.call(0.2); ok(h.toasts.get_child(-1) != null and _words(h.toasts).contains("Bo calls hide and seek"), "called: %s" % _words(h.toasts)); s.request(1, "game_join", []); s.request(3, "game_join", []); ok(not f.playing(), "not yet"); r.go.call(20.2); ok(f.playing() and s.parts.games.phase == "set", "it begins")
	s.parts.games.seeker = [1]; s.parts.games._tell(); r.go.call(0.1); ok(w.hidden(2) and w.hidden(3) and not w.hidden(1), "two hide"); ok(h.seen() == [1], "on no radar and no map: %s" % [h.seen()]); var names: Array = h._marks().map(func(m): return m[1]); ok(not "Bo" in names and not "Cy" in names, "without names: %s" % [names])
	w.aura._process(0.02); ok(w.aura.multimesh.visible_instance_count <= 2, "and no light round them"); ok(f._dark.visible and not w.player.control, "who seeks sees nothing yet"); r.go.call(25.0); ok(not f._dark.visible and w.player.control and s.parts.games.phase == "run", "and then may look")
	s.parts.games.seeker = [2]; s.parts.games._tell(); r.go.call(0.1); ok(not w.hidden(1) and not w.hidden(2) and w.hidden(3) and h.seen() == [1, 2], "you know where you are, the finder is seen, others stay hidden from each other"); s.parts.games._found(3); r.go.call(0.1); ok(not w.hidden(3), "found is found"); _leave(r); w.free()
## While you play, a beast is nothing you could name, tame or send away, and has nothing for you. A field that is open closes.
func test_games_beasts() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo", "Cy"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var g: Games = s.parts.games; var f: Feature = w.feature("beasts"); var b: Beasts = s.parts.beasts; b.open(); s.parts.sabbath.begin(); r.go.call(0.3)
	var see := func(sec: float) -> void: for i in roundi(sec / 0.2): r.go.call(0.2); f.swift(b.swift(s.players[1]))
	var look := func(id: int) -> void: var d: Vector3 = f._place_of(id) + Vector3.UP * 0.6 - (p.pos + Vector3.UP * 1.66); p.view.first_person = true; p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.pos = s.terrain.at(Vector2(200, 0)); see.call(0.4); b.given.hart = ["Bucky", "Ada", 1]; f.given = b.given.duplicate(true); s.players[1].pack = {raw_spice = 5}; var hart := b.bring("hart", p.p2() + Vector2(0, 2), 1); s.request(1, "tame", [hart]); see.call(1.0); ok(f.mine == [hart, "hart"] and f.pace() > 1.1, "a hart of her own: %s, %.2f" % [f.mine, f.pace()])
	s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); s.request(3, "game_join", []); var fox := b.bring("fox", p.p2() + Vector2(0, -3), 1); see.call(0.6); f._open("fox"); Net.send("name_ask", [fox]); see.call(0.2); ok(f.open_ and b.asks.has("fox"), "a field is open while it is called")
	g.time_left = 0.0; see.call(0.4); ok(g.phase == "set" and not f.open_ and b.asks.is_empty(), "it closes when it begins"); g.seeker = [2]; g._tell(); g.time_left = 0.0; see.call(0.4); ok(g.phase == "run" and p.control and w.playing(), "she hides")
	var back: Vector3 = g.who[1].back; ok(beast_(b, hart).distance_to(Vector2(back.x, back.z)) < 6.0 and p.p2().distance_to(Vector2(back.x, back.z)) > 60.0, "the hart is where she was")
	for one in [["lamb", ""], ["ass", "Bill"]]:
		if one[1]: b.given[one[0]] = [one[1], "Bo", 1]; f.given = b.given.duplicate(true)
		var id := b.bring(one[0], p.p2() + Vector2(0, -3), 1); see.call(0.8); ok(f._place_of(id).is_finite(), "seen: " + one[0]); look.call(id); r.go.call(0.1); ok(not p.target.get("use", "") in ["name", "send"] and not str(p.target.get("text", "")).begins_with("Bill"), "no word over it: %s" % p.target)
	s.request(1, "send_off", []); s.players[1].pack = {raw_spice = 9}; f.mine = []; r.key.call(KEY_ALT, true); see.call(4.0); ok(not f._tamer.visible and not f.kneels() and b.mine.is_empty(), "on her knees nothing happens"); r.key.call(KEY_ALT, false)
	f.mine = [int(f.near[0]), "hart"]; ok(f.pace() == 1.0, "nor does a hart make her faster"); g._over([]); see.call(0.6); ok(not w.playing(), "over"); _leave(r); w.free()
## Your own machine says when you went through a gate, and says it again until the host has heard.
func test_games_race() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; s.parts.sabbath.begin(); r.go.call(0.3); var home := p.pos
	s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); r.go.call(0.2); ok(f._plate.visible and f._a.text == "Serpent race", "who joined sees how long it takes"); g.time_left = 0.0; r.go.call(0.3)
	ok(p.worm != 0 and w.ents.view[p.worm].sub == "young", "on a serpent"); ok(absf(angle_difference(p.yaw, w.ents.view[p.worm].yaw)) < 0.05, "looking the way it goes"); var at: Vector2 = p.vpos; r.go.call(1.0); ok(p.vpos.distance_to(at) < 0.01, "nobody moves before the start"); ok(f._count.visible and f._count.text in ["1", "2"], "counted down: %s" % f._count.text)
	r.go.call(2.2); ok(g.phase == "run" and not f._count.visible and p.vpos.distance_to(at) > 1.0, "off it goes"); ok(w.hud.goal()[0] == g._gates[0] and f._next == 0 and w.hud._marks().size() <= 1, "the first gate is lit and has the only mark"); var all_: Array = f.now.who; f.now.who = all_.filter(func(q): return q[0] != 1); ok(not f.playing() and not "Gate" in w.hud.goal(), "who only watches is sent to no gate: %s" % [w.hud.goal()]); f.now.who = all_; w.hud._hint(); ok(w.hud.hint.text == "", "no keys to read")
	var there := func(q: Vector2) -> void: var e: Dictionary = w.ents.view[p.worm]; e.pos = q; p.vpos = q; s.ents[g.who[1].ent].pos = q; f._was = q
	there.call(g._gates[0] - Vector2(0, 5)); r.go.call(0.9); ok(f._times.size() == 1 and g.who[1].score == 1 and f._next == 1, "through the first: %s %s" % [f._times, g.who[1].score])
	there.call(g._gates[1]); s.ents[g.who[1].ent].pos = Vector2.ZERO; g.who[1].score = 1; var away: Vector2 = g._gates[1]; f._times.append(f._t); f._asked = 0; r.go.call(0.1, 0.05); r.said.clear(); f._tell = 0.0; f._run_race(0.0); ok(f._times.size() == 2, "yours is seen before the host agrees")
	p.set_physics_process(false); for i in 8: f._clock += 0.6; g.who[1].score = 1; s.ents[g.who[1].ent].pos = Vector2.ZERO; f.now.who[0][1] = 1; f._run_race(0.0)
	ok(f._times.size() == 1 and away == g._gates[1], "and if it never does, once more through that one: %s" % [f._times])
	ok(w.hud.pad_mode() == "ride", "in the saddle"); p.deeds.command("use"); r.go.call(0.2); ok(p.worm != 0 and f._leave.visible, "a tap says how to leave"); ok(g.who.has(1), "and does nothing else")
	f._held = false; p.input.kept.clear(); p.deeds.command("use"); p.input.kept.clear(); f._held = true; r.go.call(1.1); ok(not g.who.has(1) or g.phase == "", "held it leads out"); r.go.call(0.4); ok(p.worm == 0 and p.pos.distance_to(home) < 3.0 and not f._plate.visible, "back where you stood: %s %s" % [p.pos, home]); ok(w.ents.view.values().all(func(e): return e.sub != "young"), "without a ghost"); _leave(r); w.free()
## The line stands still for seconds. What the host says no to is ridden again, what it only says late is not: nobody is ever behind the host.
func test_games_late() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; s.parts.sabbath.begin(); r.go.call(0.3)
	s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.time_left = 0.0; r.go.call(0.3); p.set_physics_process(false); var me: Dictionary = g.who[1]; var e: Sim.Ent = s.ents[me.ent]
	var on := s.emit; var held := [false]; var kept := []; s.emit = func(m, d, to = 0):
		if held[0] and m in ["game", "gate_no"]: kept.append([m, d.duplicate(true), to])
		else: on.call(m, d, to)
	e.pos = Vector2(0, 0); f._through(0); held[0] = true; for i in 14: f._clock += 0.6; f._t += 0.6; f._run_race(0.0)   # 8 s and not a word
	ok(f._times.size() == 1 and me.score == 0, "silence is no answer: %s" % [f._times]); e.pos = g._gates[0]; f._clock += 0.6; f._run_race(0.0); ok(me.score == 1, "heard at last")
	held[0] = false; for q in kept: on.call(q[0], q[1], q[2])
	f._clock += 0.6; f._run_race(0.0); ok(f._times.size() == 1 and f._mine()[1] == 1 and f._asked == 0, "and nobody is sent back: %s %s" % [f._times, f._mine()])
	f._through(1); var t1: float = f._times[1]; f._t += 4.0; f._through(2); e.pos = Vector2.ZERO; for i in 9: f._clock += 0.6; f._run_race(0.0)
	ok(f._times.size() == 1, "refused is refused"); e.pos = g._gates[1]; s.request(1, "gate", [1, t1]); f._run_race(0.0); ok(f._mine()[1] == 2 and f._times == [f._times[0], t1], "counted after all: the time comes back: %s" % [f._times])
	for i in range(2, 7): e.pos = g._gates[i]; f._t += 5.0; f._through(i); f._clock += 0.6; f._run_race(0.0)
	e.pos = Vector2.ZERO; f._t += 5.0; f._through(7); var t: float = f._t; for i in 9: f._clock += 0.6; f._run_race(0.6)
	ok(f._times.size() == 7 and f._t > t + 5.0, "the clock went on while the last one was asked for: %.1f, then %.1f" % [t, f._t]); ok(f._home == 0.0, "nor is that a time"); f._t += 1.0; e.pos = g._gates[7]; f._through(7); w._process(0.02); ok(f._b.text == f.tenths(f._times[7]), "on the plate stands what counts: %s" % f._b.text); var last: String = f.tenths(f._times[7]); w.on_message("game", [{}]); w.on_message("game_end", ["race", [], 0.0]); ok(w.hud._later.any(func(q): return q[0] == last), "alone and slower than before: your time is told all the same: %s" % [w.hud._later]); _leave(r); w.free()
## A whole race over a line that drops everything for a while, places too, and is slow to say what it held back. Nothing is taken back, and the faster one wins.
func test_games_outage() -> void:
	for q in [[[2, 20.0, 3.0]], [[2, 20.0, 6.0]], [[1, 10.0, 6.0], [5, 60.0, 4.0]], [[7, 20.0, 3.0]]]:   # before which gate it begins, how many metres before it, seconds
		var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; s.parts.sabbath.begin(); r.go.call(0.3)
		s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.time_left = 0.0; r.go.call(0.1); p.set_physics_process(false); f._t = 0.0; f._times.clear(); f._was = Vector2.INF
		var e: Sim.Ent = s.ents[g.who[1].ent]; var way := [e.pos] + Array(g._gates); way.append(way[-1] + (way[-1] - way[-2]).normalized() * 90.0); var sum := [0.0]; for i in range(1, way.size()): sum.append(sum[-1] + (way[i] as Vector2).distance_to(way[i - 1]))
		var dead: Array = q.map(func(o): var from: float = (sum[o[0] + 1] - o[1]) / Data.WORM_RIDE; return [from, from + o[2]]); var most := 0; var back := false; var kept := []; var on := s.emit; var out := [false]; s.emit = func(m, d, to = 0):
			if out[0]: kept.append([m, d.duplicate(true) if d is Array else d, to])
			else: on.call(m, d, to)
		var home: float = sum[8] / Data.WORM_RIDE; var t := 0.0; while g.phase == "run" and t < home + 15.0:
			t += 0.05; var u := minf(t * Data.WORM_RIDE, sum[-1]); var i := 1; while sum[i] < u: i += 1
			var at: Vector2 = way[i - 1].lerp(way[i], (u - sum[i - 1]) / (sum[i] - sum[i - 1])); p.vpos = at; w.ents.view[p.worm].pos = at; var gone: bool = dead.any(func(o): return t > o[0] and t < o[1]); out[0] = dead.any(func(o): return t > o[0] and t < o[1] + 1.0)
			if not out[0]: for k in kept: on.call(k[0], k[1], k[2])
			if not out[0]: kept.clear()
			if not gone: e.pos = at
			f._clock += 0.05; Net.sim = null if out[0] else s; f._run_race(0.05); Net.sim = s; back = back or f._times.size() < most; most = maxi(most, f._times.size()); if roundi(t * 20.0) % 2 == 0: s.time += 0.1; g.tick(0.1)
			for j in 8: if g.phase == "run" and g.who[2].score == j and t >= sum[j + 1] / Data.WORM_RIDE + 1.3: s.ents[g.who[2].ent].pos = g._gates[j]; s.request(2, "gate", [j, t])
		ok(not back and most == 8, "%s: no gate taken back, %d" % [q, most]); ok(g.wreaths.keys() == ["Ada"] and absf(g.best.get("Ada", 0.0) - home) < 0.8, "%s: the faster one has the wreath: %s, %s, ridden in %.1f s" % [q, g.wreaths.keys(), g.best, home]); _leave(r); w.free()
## The mark of a gate comes down its stem rather than leave the picture, at every size of the interface.
func test_gate_mark() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var g: Games = s.parts.games; var h = w.hud; s.parts.sabbath.begin(); s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.time_left = 0.0; r.go.call(0.3); p.set_physics_process(false); var l := g._gates; var size := get_window().content_scale_factor
	for ui in [1.0, 1.2, 1.4]:
		get_window().content_scale_factor = ui; await get_tree().process_frame; var jump := 0.0; var lost := 0; var count := 0
		for i in range(1, 8):
			r.f._times.resize(i); var a := l[i - 1]; var d := (l[i] - a).normalized(); var last := Vector2.INF; var e: Dictionary = w.ents.view[p.worm]; e.yaw = atan2(-d.x, -d.y)
			for k in 280:
				e.pos = a + d * k * 0.35; if e.pos.distance_to(l[i]) < 26.0: break
				p.vpos = e.pos; p.pos = w.terrain.at(e.pos); p.yaw = e.yaw + 0.22 * sin(k * 0.05); p.pitch = -0.1 + 0.06 * sin(k * 0.031); p.camera.update(1.0 / 60.0); var m: Array = h._gate_mark(h.goal(), (e.pos as Vector2).distance_to(l[i])); if k < 60: continue   # the camera has come to rest
				count += 1; lost += int(m[1] == Vector2.INF); if last.is_finite(): jump = maxf(jump, last.distance_to(m[0]))
				last = m[0]
		ok(count > 500 and lost == 0 and jump < 30.0 / ui, "size %.1f: %d of %d without its stem, largest step %.0f px" % [ui, lost, count, jump])
	get_window().content_scale_factor = size; _leave(r); w.free()
## What can still be had is offered, what cannot is grey. And a time is remembered whoever won.
func test_games_late_calls() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; var h = w.hud; s.parts.sabbath.begin(); r.go.call(0.3); h.toggle("games")
	var free := func(says: String) -> bool: var l: Array = h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == says and not q.disabled); return not l.is_empty()
	for q in [[21.0, true, true], [19.0, false, true], [14.0, false, false]]: s.parts.sabbath.time_left = q[0]; w.on_message("state", s.views.slow_state()); h.run_live(); ok(free.call("Call") == q[1] and free.call("Work on") == q[2], "%.0f s left: %s" % [q[0], q])
	h.close(); s.parts.sabbath.time_left = 192.0; var own := s.spawn("harvester", Vector2(30, 260)); own.maxhp = 600.0; own.hp = 600.0; p.pos = s.terrain.at(Vector2(33, 260)); r.go.call(0.3); p.riding.enter(own.id, own.pos, 0.0); Net.send("enter", [own.id]); r.go.call(0.3); h._hint(); ok(h.hint.text.ends_with("Rests for another " + UI.clock(w.feature("sabbath").rest)), "how long it rests: " + h.hint.text); p.deeds.command("use"); r.go.call(0.3)
	f.best = {}; s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.time_left = 0.0; r.go.call(0.3); p.set_physics_process(false); var ada: Sim.Ent = s.ents[g.who[1].ent]; var bo: Sim.Ent = s.ents[g.who[2].ent]; var emit := s.emit
	s.emit = func(m, d, to = 0): emit.call(m, d.duplicate(true) if d is Array else d, to)
	f.best = {}; for i in 8: ada.pos = g._gates[i]; f._t = 6.0 * (i + 1); f._through(i); f._clock += 0.6; f._run_race(0.0); bo.pos = g._gates[i]; s.request(2, "gate", [i, 5.0 * (i + 1)])
	r.go.call(1.5); ok(g.phase == "" and g.wreaths.keys() == ["Bo"] and f.best == {Ada = 48.0, Bo = 40.0}, "second, and your best is written down: %s" % [f.best]); _leave(r); w.free()
## A digit is a sword until the question has been read, and nobody answers what is covered.
func test_votes_digit() -> void:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f = w.feature("votes"); var h = w.hud; s.parts.votes.ask("x", "Yes?", ["Yes", "No"], [1], 30.0, func(_r, _v): pass); r.go.call(0.1); ok(f.asks(), "asked")
	var one := func() -> int: p.weapon = 0; r.key.call(KEY_1, true); r.key.call(KEY_1, false); return f.picked
	ok(one.call() == -1 and p.weapon == 1, "pressed a moment too early it is a sword"); r.go.call(0.4); ok(one.call() == -1, "0.5 s"); h.covered = true; r.go.call(0.02); w.feature("games")._dark.visible = true; var under: bool = f.asks(); ok(not under and one.call() == -1, "nor under covered eyes"); w.feature("games")._dark.visible = false; h.covered = false; r.go.call(0.5); ok(one.call() == 0 and p.weapon == 0, "read, and answered"); _leave(r); w.free()
## Whoever lies fallen answers like everybody else, but calls no game. And whoever plays does not kneel over the fallen.
func test_fallen_games() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo", "Cy"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f = w.feature("votes"); var h = w.hud; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; s.parts.sabbath.begin(); r.go.call(0.3)
	s.harm.kill_player(a); r.go.call(0.3); ok(p.dead and w.feature("lazarus").bodies.has(1), "fallen"); s.parts.votes.ask("x", "Yes?", ["Yes", "No"], [1, 2], 30.0, func(_r, _v): pass); r.go.call(1.0); ok(f.hears(), "still asked"); r.key.call(KEY_1, true); r.key.call(KEY_1, false); ok(f.picked == 0, "and answers")
	var call_ := func() -> Array: return h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == "Call")
	s.parts.votes.drop("x"); h.toggle("games"); r.go.call(0.1); ok(h.win and call_.call().size() == 4 and call_.call().all(func(q): return q.disabled), "nothing to call"); s.parts.lazarus.raise(a, b, 1); r.go.call(1.5); ok(not p.dead and call_.call().any(func(q): return not q.disabled), "until they are up"); h.close()
	s.harm.kill_player(b); b.pos = p.pos + Vector3(0.8, 0, 0); r.go.call(0.3); ok(w.feature("lazarus").beside() == 2, "one lies there"); s.request(1, "game_call", ["hide"]); s.request(3, "game_join", []); s.parts.games.time_left = 0.0; r.go.call(0.3); ok(w.playing(), "a game")
	p.pos = b.pos + Vector3(0.8, 0, 0); r.go.call(0.2); ok(w.feature("lazarus").beside() == 0 and p.target.get("use", "") != "bear", "in which nobody is borne")
## What you ask for shows at once, and only where it can be had.
func test_games_window() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; var h = w.hud; s.parts.sabbath.begin(); r.go.call(0.3); s.request(1, "game_call", ["hide"])
	var sky = w.sky; sky.gold = 0.0; var moon: Color = sky._tint(0.0, -0.5); sky.gold = 1.0; ok(sky._tint(0.0, -0.5) == moon and sky._tint(0.0, 0.5) != moon, "the gold of the day is not in the night")
	g._clear(); g._tell(); r.go.call(0.2); h.toggle("games"); var line := "Pranks are always allowed in games."; ok(_words(h.win).contains(line), "said where it is so"); var b: Array = h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == "Call")
	var sent := s.emit; s.emit = func(_m, _d, _to = 0): pass
	b[0].pressed.emit(); r.go.call(0.02); ok(b[0].text == "Joined" and b[0].disabled, "called and in it, before the host has said so: %s" % b[0].text); s.emit = sent; g._clear(); g._tell(); r.go.call(2.0)
	s.rules.pranks = false; w.on_message("state", s.views.slow_state()); h.rebuild(); await get_tree().process_frame; ok(not _words(h.win).contains(line), "not where the host has none"); h.close()
	s.request(1, "game_call", ["derby"]); s.request(2, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.time_left = 0.0; r.go.call(0.3); ok(f.playing() and f.both(2), "both in it"); ok(not s.may_prank(s.players[1], s.players[2]) and not w.may_prank(2), "and a game brings none in there")
	s.rules.pranks = true; w.on_message("state", s.views.slow_state()); ok(s.may_prank(s.players[1], s.players[2]) and w.may_prank(2), "but elsewhere it does")
	ok(h._where("harvester").is_empty() or not w.ents.view.values().any(func(e): return e.sub == "lent" and e.pos == h._where("harvester")[0]), "no guide leads there"); ok(not Discord.works(w).contains("harvester"), "nor does the crew own it: " + Discord.works(w))
	w.command("games"); ok(h.win == null, "no window in a game"); h.open("airfield"); var cards := _words(h.win); ok(w.ents.view.values().any(func(e): return e.sub == "lent") and not cards.contains("m away"), "what is lent is nobody's: %s" % cards); h.close()
	s.emit = func(_m, _d, _to = 0): pass
	p.deeds.command("use"); p.input.kept.clear(); f._held = true; r.go.call(1.1); ok(not g.who.has(1) and f._leave.visible and f._ring.value >= 1.0, "led out, and shown: %.2f" % f._ring.value); f.use({}); r.go.call(0.3); ok(not f._held and f._leave.visible, "asked once"); s.emit = sent; g._tell(); r.go.call(0.1); ok(not f._leave.visible, "until it is so"); _leave(r); w.free()
func test_games_derby() -> void:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; var own := s.spawn("harvester", Vector2(30, 260)); own.maxhp = 600.0; own.hp = 600.0
	p.pos = s.terrain.at(Vector2(33, 260)); r.go.call(0.3); p.riding.enter(own.id, own.pos, 0.0); Net.send("enter", [own.id]); r.key.call(KEY_W, true); var at := p.vpos; r.go.call(1.0); ok(p.vpos.distance_to(at) > 1.0, "it drives on a day of work"); s.parts.sabbath.begin(); r.go.call(3.0); at = p.vpos; r.go.call(0.6); ok(p.vpos.distance_to(at) < 0.05, "and rests on the seventh: %.2f m" % p.vpos.distance_to(at)); w.hud._hint(); ok(w.hud.hint.text.contains("Rests for another"), "it says so")
	var old := s.serpents.spawn_worm(own.pos); old.state = "approach"; old.pos = p.vpos + Vector2(60, 0); r.go.call(0.8); ok(p.vpos.distance_to(at) > 0.5, "but not with a serpent behind you"); s.ents.erase(old.id); r.key.call(KEY_W, false)
	s.request(1, "game_call", ["derby"]); g.time_left = 0.0; r.go.call(0.4); ok(p.vehicle == g.who[1].ent and p.vehicle != own.id, "in a borrowed one"); r.go.call(3.0); ok(g.phase == "run" and f._b.text == "4 left", f._b.text)
	var foe: Dictionary = {}; for e in w.ents.view.values(): if e.sub == "lent" and e.id != p.vehicle: foe = e
	for m: Dictionary in g._marks.values(): m.pace = 0.0
	var me: Dictionary = w.ents.view[p.vehicle]; f._seen = {me.id: [p.vpos, Vector2(0, -8)], foe.id: [foe.pos, Vector2.ZERO]}; foe.pos = p.vpos + Vector2(0, -4.0); var was := p.trauma; var x := p.vpos; f._bump(me, foe, 0.02); ok(p.trauma > was + 0.2, "you feel it at once"); for i in 10: w.ents.ride.crawl(0.0, 0.0, 9.5, true, 5.0, 0.02)
	p.riding.drive(0.02); ok(p.vpos.y > x.y + 0.05, "and are thrown back: %.2f m" % (p.vpos.y - x.y)); r.said.clear(); p.vpos = g.spot + Vector2(0, 60); w.ents.view[p.vehicle].pos = p.vpos; w.ents.ride.take(p.vpos, 0.0, 0.0); r.go.call(0.9); ok(p.vehicle == 0 and (g.phase == "" or g.who[1].out), "out of the ring is out"); r.go.call(0.4); _leave(r); w.free()
func test_games_seek() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo", "Cy"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; s.parts.sabbath.begin(); r.go.call(0.3)
	s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); s.request(3, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.seeker = [1]; g._tell(); g.time_left = 0.0; r.go.call(0.3); ok(g.phase == "run" and f._a.text == "2 hidden", f._a.text)
	var bo: Sim.P = s.players[2]; var cy: Sim.P = s.players[3]; var T := Vector2(30, 40); for i in 40: if s.terrain.is_rock(T.x, T.y) and s.fac.at(Factory.tile(s.terrain.at(T + Vector2(0, -2)))) == null: break
	cy.pos = s.terrain.at(T + Vector2(20, 0)); bo.pos = s.terrain.at(T + Vector2(0, -4)); p.pos = s.terrain.at(T); p.view.first_person = true; p.view.own_blend = 1.0; r.go.call(0.6); f._look = 0.0
	var look := func(to: Vector3) -> void: var d: Vector3 = to - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.normalized().y, -1, 1))
	# whoever seeks has only their own eyes, whatever they chose, and has it back afterwards
	var eyes: bool = Settings.v.eyes; var off := func() -> float: return p.cam.global_position.distance_to(p.pos + Vector3.UP * 1.6)
	g.seeker = [2]; g._tell(); p.view.see(false); p.view.dist = 9.0; p.deeds.command("overview"); r.go.call(1.0); ok(off.call() > 15.0, "who hides may look from above: %.1f m" % off.call()); g.seeker = [1]; g._tell(); r.go.call(0.1); ok(p.view.seeing() and p.view.inside() and off.call() < 0.7, "who seeks may not, from that moment: %.1f m" % off.call())
	for q in ["overview", "V", "wheel", "farther", "likeness", "focus", "carve"]:
		match q:
			"overview": p.deeds.command("overview")
			"V": r.key.call(KEY_V, true); r.key.call(KEY_V, false)
			"wheel": for i in 6: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_WHEEL_DOWN; e.pressed = true; p._unhandled_input(e)
			"farther": p.gamepad.pad_do("farther", true)
			"likeness": w.hud.open("likeness")
			"focus": p.focus = p.pos + Vector3.UP * 9.0
			"carve": w.feature("tablets")._carve()
		r.go.call(0.6); ok(off.call() < 0.7, "%s shows no more: %.1f m" % [q, off.call()]); ok(w.hud.hint.text.find("{overview}") < 0 and w.hud.hint.text.find("above") < 0, "nor is it offered: " + w.hud.hint.text)
		if q == "carve": w.feature("tablets").unhang()
		w.hud.close(); p.focus = Vector3.INF; p.control = true; g.who[3].t = 0.0   # Cy stands far out
	ok(p.view.dist == 9.0 and p.overview and not p.view.first_person and not Settings.v.eyes, "none of it is forgotten: %.1f %s %s" % [p.view.dist, p.overview, p.view.first_person])
	var was := s.emit; s.emit = func(_m, _d, _to = 0): pass
	f.now = {}; r.go.call(1.0); ok(off.call() > 15.0, "and it is back when the game is gone, however it went: %.1f m" % off.call()); s.emit = was; g._tell(); p.overview = false; p.view.see(eyes); p.view.first_person = true; r.go.call(0.6); f._look = 0.0; g.who[3].t = 0.0
	look.call(bo.pos + Vector3.UP); p.yaw += 0.6; r.go.call(0.3); look.call(bo.pos + Vector3.UP); p.yaw += 0.6; r.go.call(1.0); ok(f._look == 0.0 and w.hidden(2), "beside him it says nothing")
	look.call(bo.pos + Vector3.UP); r.go.call(0.4); ok(f._look > 0.1 and f._eye.visible and w.hidden(2), "a ring closes: %.2f" % f._look); r.go.call(0.6); ok(not w.hidden(2) and 2 in g.seeker, "found"); ok(_words(w.hud.toasts).contains("You found Bo"), "and said once: %s" % _words(w.hud.toasts))
	var toasts := []; w.hud.toasts.child_entered_tree.connect(func(t): toasts.append(t)); f._find(3); ok(w.hud.seen().has(3) and not 3 in g.seeker, "20 m away for the host"); r.go.call(0.3); ok(not 3 in g.seeker and w.hud.seen().has(3), "refused, and still found for me"); r.go.call(1.5); ok(g.phase == "", "asked again until the host agrees"); ok(toasts.size() == 1, "said once: %d" % toasts.size())
	# once more, and touched
	s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); s.request(3, "game_join", []); g.time_left = 0.0; r.go.call(0.1); g.time_left = 0.0; r.go.call(0.1); g.seeker = [1, 2]; g._tell(); p.pos = s.terrain.at(T); cy.pos = s.terrain.at(T + Vector2(20, 0)); r.go.call(0.3); ok(g.phase == "run" and w.hidden(3), "hidden again")
	p.yaw += 2.0; cy.pos = s.terrain.at(p.p2() + Vector2(0.8, 0)); r.go.call(0.3); r.go.call(0.4); ok(g.phase == "" and "Bo" not in g.wreaths and toasts.size() > 1, "touched is found, too: %s %s" % [g.phase, g.wreaths]); _leave(r); w.free()
