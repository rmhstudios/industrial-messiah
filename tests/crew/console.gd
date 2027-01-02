extends "res://tests/crew/flood.gd"
## Both have the developer console, and all they do goes through it as if typed (`Con.run`). The guest may not cheat, then may: they fly through a granary and up, and stand on
## their feet again when the host ends it, in the air and in the middle of the granary. They are a god to a raider, and no more. Time goes by four times as fast for both.
## The guest builds for nothing, brings a harvester and hares and takes them away again, and is hit while their console stands open. In the end the host sends them away by `kick`.
## Every scene has a world of its own, so nobody misses the deeds that this one no longer gives.

const PACE := 16.0      ## m/s, of whoever flies, see scripts/client/features/dev.gd
const HIGH := 25.0
const WHY := "The scene is over"

# ---------------------------------------------------------------- the console
func _rows(from: int) -> Array: return Con.log.slice(maxi(0, Con.log.size() - (Con.total - from))).filter(func(q): return q[1] != "echo").map(func(q): return q[0])
func _answers(from: int, what: String) -> bool: return _rows(from).any(func(t): return t.contains(what))
## A line, and what has to be answered within `limit`. The host may be far away.
func _cmd(b, line: String, answer: String, limit := 4.0) -> void:
	var n: int = Con.total; var end: float = b.t + limit; Con.run(line)
	while not _answers(n, answer) and b.t < end: await b.get_tree().process_frame
	await b.until(func(): return _answers(n, answer), 0.1, "\"%s\" to be answered with \"%s\", it was %s" % [line, answer, _rows(n)])
func _cheats(b, on: bool) -> void: await b.until(func(): return Con.c.on("sv_cheats") == on, 4, "sv_cheats %d here" % int(on))
func _dev(b) -> Feature: return b.w.feature("dev")
func _hp(b) -> float: return b.w.my_stat()[Rows.Crew.HP]
## By the clock on the wall: the bot's own goes with the world's.
func _wall(b, sec: float, each := Callable()) -> void:
	var end := Net.ms() + sec * 1000.0
	while Net.ms() < end:
		if each.is_valid(): each.call()
		await b.get_tree().process_frame
func _steps(b, yaw: float, far: float) -> void:
	var p: Player = b.w.player; var from := p.p2(); p.yaw = yaw; p.pitch = 0.0; b.key(KEY_W, true); await b.until(func(): return p.p2().distance_to(from) > far, 8, "to walk %.0f m" % far); b.key(KEY_W, false)
	await b.until(func(): return p.grounded and p.vel.length() < 0.1, 4, "to stand")
func _granary(b) -> Factory.B: var l: Array = b.w.fac.all.values().filter(func(x): return x.type == "silo"); return l[0] if l else null
func _inside(b) -> bool: var p: Player = b.w.player; var s := p.ground.surface(p.pos); return s.size() > 2 and s[1].type == "silo"

# ---------------------------------------------------------------- 1. who may
func _host_may(b) -> void:
	var d: Dev = b.sim.parts.dev; var g: int = b.friend(); await b.wait_mark("refused"); b.ok(not d.cheats() and d.god.is_empty() and not d.cheated, "the guest came to nothing with it")
	Con.run("sv_cheats 1"); b.ok(d.cheats() and Con.c.on("sv_cheats"), "the host sets it"); await b.wait_mark("god"); b.ok(d.god.has(g) and not d.god.has(b.w.my_id) and d.cheated, "a god, and only they"); b.mark("seen"); await b.wait_mark("man"); b.ok(d.god.is_empty(), "and no more")
func _guest_may(b) -> void:
	var p: Player = b.w.player; var no := "unless the server has sv_cheats set to 1"; await _cmd(b, "god", no); await _cmd(b, "noclip", no); await _cmd(b, "sv_freebuild 1", no); b.ok(not p.guide.is_valid(), "nobody flies")
	await _cmd(b, "sv_cheats 1", "Can't change replicated ConVar sv_cheats"); var n: int = Con.total; Net.send("dev", ["god", [], {}]); await b.until(func(): return _answers(n, no), 4, "the host to refuse what this machine did not"); b.ok(not Con.c.on("sv_cheats") and b.w.ward == 0, "all is as it was")
	n = Con.total; b.mark("refused"); await _cheats(b, true); b.ok(_answers(n, "Server cvar 'sv_cheats' changed to 1"), "and it is said"); await _cmd(b, "god", "godmode ON"); await b.until(func(): return b.w.ward == 2, 3, "to be a god here"); b.mark("god"); await b.wait_mark("seen")
	b.ok(b.w.st.parts.dev.get("cheated") == true, "the world bears the mark"); await _cmd(b, "god", "godmode OFF"); await b.until(func(): return b.w.ward == 0, 3, "to be none"); b.mark("man")

# ---------------------------------------------------------------- 2. through everything
func _host_flight(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); var q: Sim.P = s.players[g]; var x: Dictionary = b.w.ents.people[g]; var t: Vector2i = b.nearest("silo", Vector2i(8, 8)); var mid := (Vector2(t) + Vector2(1.5, 1.5)) * 2.0
	await b.put_at(mid + Vector2(0, 9)); await b.look_at(b.w.terrain.at(mid)); Con.run("build granary"); var o := _granary(b); if not b.ok(o != null and o.center().distance_to(mid) < 3.0, "a granary where the host looks"): return
	# in the picture of the host, at one moment of the guest's clock
	var steps_said := []; var silent := silences(g); var steps := []; var last := Vector3.INF; b.mark("fly"); await b.wait_mark("off", 10); var was: float = b.t
	while not b.heard("up") and not b.over:
		await b.get_tree().process_frame; var dt: float = b.t - was; was = b.t; if last.is_finite(): steps.append([now(), x.at.distance_to(last) - PACE * maxf(dt, 1.0 / 60.0)])
		last = x.at; steps_said.append([x.beat.t, x.track.pos, now()])
	await b.wait_mark("up"); await b.until(func(): return x.at.distance_to(b.kept("top")) < 0.3 and q.pos.distance_to(b.kept("top")) < 0.3, 3, "them to be up there for the host as well"); var own: Array = b.kept("flight"); var off := 0.0; var gap := 0.0; var n := 0; var i := 0
	for r: Array in steps_said:
		while i < own.size() - 2 and own[i + 1][0] < r[0]: i += 1
		var u: Array = own[i]; var v: Array = own[i + 1]; if r[0] < u[0] or r[0] > v[0]: continue
		n += 1; var far: float = (u[1] as Vector3).lerp(v[1], inverse_lerp(u[0], v[0], r[0])).distance_to(r[1]); if silent.call(r[2]): gap = maxf(gap, far)
		else: off = maxf(off, far)
	b.ok(n > 40 and off < 1.0, "at one moment of their clock %.2f m apart at most, in %d pictures. Where it heard nothing: %.2f m" % [off, n, gap]); var leap := 0.0; for j in steps: if not silent.call(j[0]): leap = maxf(leap, j[1])
	b.ok(leap < 1.0, "no leap: %.2f m more than they fly at most" % leap)
	var most := [0.0]; await _wall(b, 1.0, func(): most[0] = maxf(most[0], maxf(x.at.distance_to(b.kept("top")), q.pos.distance_to(b.kept("top"))))); b.ok(most[0] < 0.3, "they stay up there: %.2f m" % most[0])
	Con.run("sv_cheats 0"); await b.wait_mark("landed", 15); await _host_sees(b, "stand", "on the ground"); b.ok(absf(x.at.y - s.terrain.height(x.at.x, x.at.z)) < 0.2, "which is the ground")
	# and once more, in the middle of the granary
	Con.run("sv_cheats 1"); await b.wait_mark("inside", 15); await b.until(func(): return x.at.distance_to(b.kept("mid")) < 0.3 and q.pos.distance_to(b.kept("mid")) < 0.3, 3, "them inside of it"); Con.run("sv_cheats 0"); await b.wait_mark("roof", 10); await _host_sees(b, "roof", "on its roof"); b.mark("down"); await b.wait_mark("grass", 15); await _host_sees(b, "stand", "on the ground beside it"); Con.run("sv_cheats 1")
func _host_sees(b, where: String, what: String) -> void:
	var x: Dictionary = b.w.ents.people[b.friend()]; var q: Sim.P = b.sim.players[b.friend()]; var at: Vector3 = b.kept(where); await b.until(func(): return x.at.distance_to(at) < 0.2 and q.pos.distance_to(at) < 0.2 and q.on == 0 and x.on == 0, 4, "the guest to be seen " + what)
func _guest_flight(b) -> void:
	var p: Player = b.w.player; await b.wait_mark("fly"); await b.until(func(): return _granary(b) != null and _granary(b).data.has("xf"), 3, "the granary"); var mid := _granary(b).center(); await b.put_at(mid + Vector2(12, 0)); var floor_ := p.pos.y; await b.wait(0.5)
	Con.run("noclip"); b.ok(p.guide.is_valid() and _dev(b)._flies(), "in the air at once"); var trail := []; var note := func() -> void: trail.append([p.clock, p.pos])
	b.get_tree().process_frame.connect(note); b.mark("off"); p.yaw = PI * 0.5; p.pitch = 0.0; var within := [0]; b.key(KEY_W, true); await b.until(func(): within[0] += int(_inside(b)); return p.pos.x < mid.x - 10.0, 6, "to come out on the other side"); b.key(KEY_W, false); b.ok(within[0] >= 3 and absf(p.pos.z - mid.y) < 0.5, "through the granary, %d pictures inside of it" % within[0])
	b.key(KEY_SPACE, true); await b.until(func(): return p.pos.y > floor_ + HIGH, 6, "%.0f m up" % HIGH); b.key(KEY_SPACE, false); await b.until(func(): return p.vel.length() < 0.01, 3, "to hang there"); await b.wait(0.3); b.get_tree().process_frame.disconnect(note)
	var back := 0.0; for i in range(1, trail.size()): back = maxf(back, trail[i][1].distance_to(trail[i - 1][1]) - PACE * (trail[i][0] - trail[i - 1][0]))
	b.ok(back < 0.05, "nobody puts them anywhere: %.3f m" % back); b.keep("flight", trail); b.keep("top", p.pos); var had := _hp(b); b.mark("up"); await _cheats(b, false); await _feet(b); b.ok(absf(p.pos.y - b.w.terrain.height(p.pos.x, p.pos.z)) < 0.1 and _hp(b) == had, "on the ground, unharmed: %.0f" % _hp(b)); await _steps(b, 0.0, 3.0); b.keep("stand", p.pos); b.mark("landed")
	await _cheats(b, true); Con.run("noclip"); Con.run("setpos %f %f %f" % [mid.x, mid.y, floor_ + 1.5]); b.ok(_dev(b)._flies() and _inside(b), "inside of the granary"); await b.wait(0.3); b.keep("mid", p.pos); b.mark("inside"); await _cheats(b, false); await _feet(b); var s := p.ground.surface(p.pos)
	b.ok(s.size() == 2 and s[1] == _granary(b) and p.pos.y > floor_ + 4.0, "on its roof, %.1f m up" % (p.pos.y - floor_)); b.keep("roof", p.pos); b.mark("roof"); await b.wait_mark("down"); await _steps(b, 0.0, 7.0); b.ok(p.ground.surface(p.pos)[1] == null and absf(p.pos.y - b.w.terrain.height(p.pos.x, p.pos.z)) < 0.1, "and down from it"); b.keep("stand", p.pos); b.mark("grass"); await _cheats(b, true)
func _feet(b) -> void:
	var p: Player = b.w.player; await b.until(func(): return not p.guide.is_valid(), 1, "nobody to lead them any more"); await b.until(func(): return p.grounded, 8, "ground under your feet"); b.ok(not _dev(b)._on and p.control and p.hands() and not _inside(b), "free, and nothing around them")

# ---------------------------------------------------------------- 3. a blow
func _host_god(b) -> void:
	var s: Sim = b.sim; var d: Dev = s.parts.dev; var g: int = b.friend(); var q: Sim.P = s.players[g]; await b.wait_mark("holy"); var at := q.p2(); await b.put_at(at + Vector2(0, 7)); Con.run("notarget"); await b.look_at(b.w.terrain.at(at + Vector2(0, 3))); Con.run("npc_create raider")
	var l: Array = s.ents.values().filter(func(ent): return ent.kind == "enemy"); if not b.ok(l.size() == 1, "a raider"): return
	var e: Sim.Ent = l[0]; var blows := [0, e.cd]; var count := func() -> bool: blows[0] += int(e.cd > blows[1] + 0.5); blows[1] = e.cd; return blows[0] >= 2
	await b.until(count, 15, "two of its blows"); s.emit.call("strike", [20.0, e.pos, true, 0, 0.0, s.time], g); await b.wait(0.5); b.ok(q.hp == Data.PLAYER_HP and d.god.has(g), "unharmed after %d blows" % blows[0]); b.mark("blows"); await b.wait_mark("whole")
	await b.put_at(at + Vector2(0, 45)); Con.run("sv_cheats 0"); b.ok(d.god.is_empty() and d.unseen.is_empty(), "nobody is a god"); await b.until(func(): return q.hp < Data.PLAYER_HP, 12, "a blow that tells"); await b.wait_mark("hurt"); Con.run("sv_cheats 1"); await _cmd(b, "ent_remove_all raider", "1 removed"); b.mark("alone"); await b.wait_mark("mended"); b.ok(q.hp == Data.PLAYER_HP and q.dead == 0.0, "whole again")
func _guest_god(b) -> void:
	var p: Player = b.w.player; p.weapon = 0; await _cmd(b, "god", "godmode ON"); await b.until(func(): return b.w.ward == 2, 3, "to be a god"); var least := [100.0]; b.mark("holy"); await b.until(func(): least[0] = minf(least[0], _hp(b)); return b.heard("blows"), 25, "the blows"); await b.wait_mark("blows"); b.ok(least[0] == Data.PLAYER_HP, "none of them did anything: %.0f" % least[0]); b.mark("whole")
	await _cheats(b, false); await b.until(func(): return b.w.ward == 0, 3, "to be none any more"); await b.until(func(): return _hp(b) < Data.PLAYER_HP, 12, "a blow that tells"); b.ok(not p.dead, "hurt: %.0f" % _hp(b)); b.mark("hurt"); await b.wait_mark("alone"); await _cheats(b, true); Con.run("sethealth 100"); await b.until(func(): return _hp(b) == Data.PLAYER_HP, 3, "to be whole"); b.mark("mended")

# ---------------------------------------------------------------- 4. an open console
func _host_open(b) -> void:
	var q: Sim.P = b.sim.players[b.friend()]; await b.wait_mark("open", 20); var from := q.pos; b.sim.harm.hurt_player(q, 20.0, q.p2() + Vector2(1, 0)); Con.run("say Lift up thine eyes"); await b.until(func(): return q.hp < Data.PLAYER_HP, 4, "the blow to be told of"); await b.wait_mark("typed", 10); b.ok(q.pos.distance_to(from) < 0.05 and q.hp >= 80.0 and q.hp < 90.0, "they stand where they stood, with %.0f" % q.hp); b.mark("shut"); await b.wait_mark("walks", 10)
func _guest_open(b) -> void:
	var p: Player = b.w.player; Con.deaf = false; await b.press(KEY_QUOTELEFT); b.ok(Con.shown() and not p.control, "the key left of 1 opens it"); await _type(b, "god"); await b.press(KEY_ENTER); await b.until(func(): return b.w.ward == 2, 4, "to be a god, typed by hand"); await _type(b, "god"); await b.press(KEY_ENTER); await b.until(func(): return b.w.ward == 0, 4, "to be none")
	var from := p.pos; var lines := [];
	var hear := func(m: String, d: Variant) -> void: if m == "chat" and not String(d[1]).begins_with("crew:"): lines.append(d[1])
	Net.message.connect(hear); b.key(KEY_W, true); b.mark("open"); await b.until(func(): return _hp(b) < Data.PLAYER_HP and lines.has("Lift up thine eyes"), 5, "a blow, and what the host says"); b.key(KEY_W, false); await _type(b, "wasdbmec "); await b.press(KEY_SPACE); await b.wait(0.3)
	b.ok(Con.shown() and Con.view.entry.text.begins_with("wasdbmec") and b.w.hud.win == null and p.builder.build == "" and not p.control and p.grounded and p.pos.distance_to(from) < 0.05, "only the console has heard the keys: \"%s\"" % Con.view.entry.text); b.mark("typed"); await b.wait_mark("shut"); Net.message.disconnect(hear)
	await b.press(KEY_ESCAPE); if Con.shown(): await b.press(KEY_ESCAPE)   # the first one shuts the list, if there is one
	b.ok(not Con.shown() and p.control and b.w.hud.win == null, "shut, and you have control"); Con.deaf = true; await _steps(b, p.yaw, 2.0); await b.press(KEY_B); b.ok(b.w.hud.win != null, "B builds"); await b.press(KEY_ESCAPE); b.ok(b.w.hud.win == null and p.control, "and Escape shuts it"); Con.run("sethealth 100"); b.mark("walks")

# ---------------------------------------------------------------- 5. how time goes by
## [clock on the wall, clock of the world], for so long.
func _clock(b, sec: float) -> Array:
	var l := []; var look := func() -> void: var t: float = b.sim.time if b.sim else b.w.st.time; if l.is_empty() or l[-1][1] != t: l.append([b.now(), t])
	await _wall(b, sec, look)
	return l
static func _pace(l: Array) -> float: return (l[-1][1] - l[0][1]) / (l[-1][0] - l[0][0])
func _host_time(b) -> void:
	await b.wait_mark("clock", 20)
	for f in [4, 1]:
		Con.run("host_timescale %d" % f); b.ok(Con.c.num("host_timescale") == f, "%d times as fast" % f); await b.wait_mark("pace", 20); var l := await _clock(b, 5.0); await b.wait_mark("clocked", 40); var o: Array = b.kept("clock%d" % f); var most := 0.0; var i := 0; var n := 0
		for q: Array in o:
			while i < l.size() - 2 and l[i + 1][0] < q[0]: i += 1
			if q[0] >= l[i][0] and q[0] <= l[i + 1][0]: n += 1; most = maxf(most, absf(lerpf(l[i][1], l[i + 1][1], inverse_lerp(l[i][0], l[i + 1][0], q[0])) - q[1]))
		b.ok(_pace(l) > f * 0.85 and _pace(l) < f * 1.05 and absf(_pace(o) / _pace(l) - 1.0) < 0.15, "a second of the host is %.2f, of the guest %.2f" % [_pace(l), _pace(o)]); b.ok(n > 5 and most < 0.7 * f + 0.3, "the two are %.2f s apart at most, in %d looks" % [most, n]); b.mark("next")
	b.ok(b.friend() != 0 and b.sim.players.size() == 2, "both are still there")
func _guest_time(b) -> void:
	b.mark("clock")
	for f in [4, 1]:
		await b.until(func(): return Con.c.num("host_timescale") == f and b.w.speed == f, 16, "%d times as fast here" % f); var quiet := [0.0]; var look := func() -> void: quiet[0] = maxf(quiet[0], Net.quiet)
		b.get_tree().process_frame.connect(look); b.mark("pace"); var l := await _clock(b, 5.0); b.get_tree().process_frame.disconnect(look); b.keep("clock%d" % f, l); b.ok(quiet[0] < 2.0, "the host was never silent for more than %.2f s" % quiet[0]); b.ok(absf(b.w.ents.beat.t - b.w.st.time) < 1.0 * f + 0.5, "what moves goes by the same clock: %.2f s" % (b.w.ents.beat.t - b.w.st.time)); b.mark("clocked"); await b.wait_mark("next", 40)

# ---------------------------------------------------------------- 6. for nothing
func _host_free(b) -> void:
	var s: Sim = b.sim; s.storage.plate = 3; await b.until(func(): return b.w.st.storage.plate == 3, 2, "nearly empty stores"); var had := s.storage.duplicate(); b.mark("poor"); var odd := []
	while not b.heard("built") and not b.over:
		if s.storage != had: odd.append(s.storage.duplicate())
		await b.get_tree().process_frame
	await b.wait_mark("built"); b.ok(odd.is_empty() and s.fac.count.get("crate", 0) == 1 and s.fac.count.get("smelter", 0) == 1, "it cost nothing: %s" % [odd.slice(0, 2)])
	await b.wait_mark("paid", 20); await b.until(func(): return s.storage.plate == 33, 2, "a chest that costs 20, %d" % s.storage.plate)
func _guest_free(b) -> void:
	await b.wait_mark("poor", 10); await b.until(func(): return b.w.st.storage.plate == 3, 3, "nearly empty stores"); var had: Dictionary = b.w.st.storage.duplicate(); var odd := []; var look := func() -> void: if b.w.st.storage != had: odd.append(b.w.st.storage.duplicate())
	b.get_tree().process_frame.connect(look); Con.run("sv_freebuild 1"); await b.until(func(): return b.w.gratis, 4, "to build for nothing"); await _build(b, "Logistics", "Treasure chest", "crate"); var t: Vector2i = b.nearest("smelter", Factory.tile(b.w.player.pos + Vector3(8, 0, 0))); b.w.guess.act("build", ["smelter", t, 0]); await b.until(func(): return b.w.fac.count.get("smelter", 0) == 1 and b.w.guess._temps.is_empty(), 4, "a smelter that the host knows of"); await b.wait(1.0)
	b.get_tree().process_frame.disconnect(look); b.ok(odd.is_empty(), "the stores never changed: %s" % [odd.slice(0, 2)]); b.mark("built"); Con.run("sv_freebuild 0"); await b.until(func(): return not b.w.gratis, 4, "to pay again"); await _cmd(b, "stock iron_plate 50", "53 iron plate"); await b.until(func(): return b.w.st.storage.plate == 53, 3, "53 plates")
	t = b.nearest("crate", Factory.tile(b.w.player.pos + Vector3(-6, 0, 0))); b.w.guess.act("build", ["crate", t, 0]); await b.until(func(): return b.w.fac.count.get("crate", 0) == 2 and b.w.st.storage.plate == 33 and b.w.guess._temps.is_empty(), 4, "to have paid for the second one"); b.mark("paid")

# ---------------------------------------------------------------- 7. things
func _seen_of(b, kind: String) -> Array: return b.w.ents.view.values().filter(func(e): return e.kind == kind)
func _host_things(b) -> void:
	var s: Sim = b.sim; var q: Sim.P = s.players[b.friend()]; await b.wait_mark("plain", 10); await b.put_at(q.p2() + Vector2(4, 4)); b.mark("near"); await b.wait_mark("made", 15); await b.until(func(): return _seen_of(b, "harvester").size() == 1, 2, "to see the harvester"); var e: Dictionary = _seen_of(b, "harvester")[0]; var o: Array = b.kept("harvester"); b.ok(e.id == o[0] and e.pos.distance_to(o[1]) < 1.0 and e.node != null, "the same one in the same place"); b.mark("sees")
	await b.wait_mark("removed", 15); await b.until(func(): return _seen_of(b, "harvester").is_empty() and not s.ents.has(e.id), 3, "it to be gone"); await b.wait_mark("hares", 10); await b.until(func(): return _spot(b, "hare").is_finite(), 5, "the hares"); var herd = s.parts.beasts.herd; var n := Array(herd.near(b.kept("hares"), 12.0)).filter(func(i): return Beasts.KINDS[int(herd.row(i)[0])] == "hare").size(); b.ok(n == 2, "two of them: %d" % n); b.mark("hops"); await b.wait_mark("none", 10); await b.until(func(): return not _spot(b, "hare").is_finite(), 5, "no hare")
func _guest_things(b) -> void:
	var p: Player = b.w.player; await b.put_at(_lawn(b)); b.mark("plain"); await b.wait_mark("near"); var at := p.p2() + Vector2(0, -14); await b.look_at(b.w.terrain.at(at)); await _cmd(b, "ent_create harvester", "Harvester"); await b.until(func(): return _seen_of(b, "harvester").size() == 1, 3, "the harvester"); var e: Dictionary = _seen_of(b, "harvester")[0]
	b.ok(e.pos.distance_to(at) < 12.0, "%.1f m from where you look" % e.pos.distance_to(at)); await b.wait(0.5); b.keep("harvester", [e.id, e.pos]); b.mark("made"); await b.wait_mark("sees"); await b.look_at(b.w.terrain.at(e.pos) + Vector3.UP * 1.5); b.ok(_dev(b).look().ent == e.id, "it is what you look at"); await _cmd(b, "ent_info", "#%d  Harvester" % e.id); await _cmd(b, "ent_remove", "Harvester removed"); await b.until(func(): return _seen_of(b, "harvester").is_empty(), 3, "it to be gone"); b.mark("removed")
	await b.look_at(b.w.terrain.at(at)); await _cmd(b, "ent_create hare 2", "2 x Hare"); await b.until(func(): return _spot(b, "hare").is_finite(), 5, "the hares"); b.keep("hares", at); b.mark("hares"); await b.wait_mark("hops"); await _cmd(b, "ent_remove_all hare", " removed"); await b.until(func(): return not _spot(b, "hare").is_finite(), 5, "no hare"); b.mark("none")

# ---------------------------------------------------------------- 8. the end
func _host_end(b) -> void:
	var d: Dev = b.sim.parts.dev; var g: int = b.friend(); Con.run("sv_cheats 0"); await b.wait_mark("honest"); b.ok(d.state() == {cheated = true} and b.w.speed == 1.0 and not b.w.gratis, "nothing is left but the mark: %s" % d.state()); await b.wait_mark("last"); await _cmd(b, "kick Nobody", "No player Nobody here"); Con.run("kick Guest %s" % WHY)
	await b.until(func(): return b.sim.players.size() == 1 and not Net.ready_peers.has(g) and not b.w.ents.people.has(g) and b.friend() == 0, 8, "the guest to be gone")
func _guest_end(b) -> void:
	await _cheats(b, false); await b.until(func(): return b.w.st.parts.get("dev", {}).get("vars", {}).is_empty(), 3, "no variable of the host's"); b.ok(Con.c.vars.values().all(func(v): return not v.flags & Cvars.CHEAT or v.value == v.def) and b.w.ward == 0 and not b.w.gratis and b.w.speed == 1.0, "all are as at first"); b.mark("honest"); await _cmd(b, "kick Host", "Only the host can use kick")
	# from here on it is right that the other game is gone, so the bot does not look for a while
	var why := []; var lost := func(t: String) -> void: why.append(t)
	Net.failed.connect(lost); b.mark("last"); b.over = true; var end := Net.ms() + 8000; while why.is_empty() and Net.ms() < end: await b.get_tree().process_frame
	await _wall(b, 0.5); Net.failed.disconnect(lost); b.over = false; b.ok(why == [WHY] and b.w == null and Net.reached == Net.AWAY, "sent away, and told why: %s" % [why]); b.ok(b.get_parent().menu != null and b.get_parent().menu.note.text == WHY, "in the menu it stands")

func host(b) -> void: _listen(b); await _host_may(b); await _host_flight(b); await _host_god(b); await _host_open(b); await _host_time(b); await _host_free(b); await _host_things(b); await _host_end(b)
func guest(b) -> void: _listen(b); await _guest_may(b); await _guest_flight(b); await _guest_god(b); await _guest_open(b); await _guest_time(b); await _guest_free(b); await _guest_things(b); await _guest_end(b)
