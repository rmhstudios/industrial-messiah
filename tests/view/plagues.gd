extends "res://tests/view_spec.gd"
## The plagues on your own machine.

## Frogs, bitter wood and what is said about all four plagues, on your own machine first and by the host's rules after it.
func test_plague_hands() -> void:
	ok(Data.RULES.has("plagues"), "a crew can do without them")
	var r: Dictionary = await _shore(Vector2(20, 60)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("plagues"); var q: Plagues = s.parts.plagues; var me: Sim.P = s.players[1]; s.raid_t = 1e9; s.storm_t = 1e9; s.level = 9; ok(f != null, "there is a feature"); if f == null: return
	s.emit = func(msg, d, goal = 0): if goal in [0, 1] or goal < -1: w.on_message(msg, d)
	# everything it asks for is known to the rules
	var asked := {}; for m in RegEx.create_from_string("(?:_ask|_do)\\(\"(\\w+)\"").search_all(FileAccess.get_file_as_string("res://scripts/client/features/plagues.gd")): asked[m.get_string(1)] = true
	for a: String in asked: ok(q.request(me, a, []) and q.request(me, a, ["x"]) and q.request(me, a, [null, {}]), "the rules answer " + a)
	ok(asked.size() == 8, "eight requests: %s" % [asked.keys()])
	# what is said, from made-up states
	w.st.shares = PackedFloat32Array([1.0, 1.0, 1.0]); var says := func(d: Dictionary, t: String) -> void: f.state(d); ok(f.line() == t, "%s, not %s" % [t, f.line()])
	says.call({}, ""); says.call({kind = "frogs", on = false, left = 40.0, n = 0}, "")
	says.call({kind = "frogs", on = true, left = 380.0, n = 0}, "Frogs   ·   6:20"); f.on("frogs", range(9).map(func(i): return [i + 1, 0, 0, false, 0.0, 0.0]) + [[10, 0, 2, true, 0.0, 0.0]]); says.call({kind = "frogs", on = true, left = 380.0, n = 0}, "Frogs   ·   9 left   ·   6:20"); f.on("frogs", []); says.call({kind = "locusts", on = true, left = 310.0, n = 1}, "Locusts   ·   driven off 1 of 3   ·   5:10")
	ok(w.fac.horn_anywhere, "a horn can be set up on rock"); var stand := w.fac.add("lampstand", Vector2i(60, 60), 0); var was: int = w.fac.count.lampstand - 1; w.fac.count.lampstand = 4
	says.call({kind = "darkness", on = true, left = 210.0, n = 4}, "Darkness   ·   4 of 7 lampstands burn   ·   3:30"); ok(not w.fac.horn_anywhere, "but not after them")
	w.st.shares = PackedFloat32Array([1.0, 0.2, 0.2]); says.call({kind = "darkness", on = true, left = 210.0, n = 0}, "Darkness   ·   lampstands lack power   ·   3:30"); w.st.shares = PackedFloat32Array([1.0, 1.0, 1.0]); w.fac.count.lampstand = was + 1; w.fac.remove(stand)
	var springs := [[0.0, 0.0, true], [30.0, 0.0, false], [60.0, 0.0, false]]
	says.call({kind = "blood", on = true, left = 480.0, n = 1, springs = springs, wood = {1: 10}}, "Blood   ·   1 of 3 springs healed   ·   10 wood   ·   8:00"); says.call({kind = "blood", on = true, left = 480.0, n = 1, springs = springs, wood = {}}, "Blood   ·   1 of 3 springs healed   ·   8:00")
	ok(f.marks().filter(func(msg): return msg[1] == "Spring").size() == 2, "the two that are left are marked"); f.state({})
	r.go.call(0.6); ok(f.line() == "" and w.hud.rank.text != "", "over, and the rank is back")
	# a frog
	var a: Factory.B = r.put.call("crate", Vector2i(-32, 20)); a.inv = {plate = 2000}; for i in 60: r.put.call("belt1", Vector2i(i - 30, 20))
	r.put.call("crate", Vector2i(30, 20)); for i in 300: s.tick()
	q.begin("frogs"); r.go.call(0.6); ok(w.hud.rank.text.begins_with("Frogs   ·   ") and f.frogs.size() == q.frogs.size() and f.mine.is_empty(), "seen: %s, %d of %d" % [w.hud.rank.text, f.frogs.size(), q.frogs.size()])
	var to := func(spot: Vector3) -> void:   # beside it, with an eye on it
		p.pos = w.terrain.at(Vector2(spot.x, spot.z) + Vector2(0, 2.0)); p.vel = Vector3.ZERO; for i in 8: _look_at(p, spot); r.go.call(0.04)
	var take := func() -> int:
		var l: Array = f.frogs.keys().filter(func(i): return f.frogs[i].at != 0); for i: int in l: to.call(f.frogs[i].pos); if p.target.get("use", "") == "frog": break
		ok(p.target.get("text", "") == "Take the frog", "offered: %s" % p.target); var count: int = f.mine.size(); p.lmb = true; p.use.now(); ok(f.mine.size() == count + 1 and not p.lmb, "in hand at once"); r.go.call(0.3); ok(f.mine.size() == count + 1 and q._in_hand(me).size() == count + 1, "and by the host's word"); return f.mine[-1]
	p.weapon = 1; take.call(); ok(p.able() and not p.hands() and p.tools.tool() == Figures.ARMFUL, "both arms full, blade put away")
	p.builder.set_build("belt1"); ok(p.builder.build == "", "no building"); p.deeds.command("remove"); ok(not p.builder.removing, "no digging"); p.deeds.command("swap"); ok(p.weapon == 1, "no other tool"); w.hud.open("stores"); ok(w.hud.win != null, "windows open"); w.hud.close(); p.control = true
	var pad_: bool = Pad.on; Pad.on = true; p.running = true; p.stopped_for = 0.0; p.gamepad.update(0.02); Pad.on = pad_; ok(p.running, "whoever runs with a controller runs on")
	take.call(); p.deeds.press(); ok(f.mine.is_empty() and p.act == 0, "one press lets both go and strikes nobody"); p.lmb = false; r.go.call(0.4); ok(q._in_hand(me).is_empty() and f.frogs.values().all(func(o): return o.at != 0), "back on streams"); ok(p.hands() and p.tools.tool() == 1, "the blade is back")
	take.call(); p.deeds.raise_guard(true); ok(f.mine.is_empty() and p.act != Figures.BLOCK, "so does the other button"); p.deeds.raise_guard(false); r.go.call(0.4)
	for i in 4: take.call()
	to.call(f.frogs.values().filter(func(o): return o.at != 0)[0].pos); ok(p.target.get("use", "") != "frog", "four are enough")
	# on a bad line an older word comes after what you did, and one that is refused goes back
	var some: Dictionary = f._said.duplicate(true); var there: int = some.keys().filter(func(i): return some[i].at != 0)[0]; f._wish[there] = [1000, {at = 0, by = 1, head = false, pos = p.pos}]; f._lay(); ok(f.mine.size() == 5, "one more, asked for")
	q._told(); ok(f.mine.size() == 5, "the host has not heard of it yet"); for a_ in w.st.players: if a_[0] == 1: a_[7] = 1000
	f.state(q.state()); ok(f.mine.size() == 4, "now it has, and has not agreed")
	# with somebody over your shoulder there is no hand left
	p.deeds.press(); p.lmb = false; r.go.call(0.4); var ann := s.join(3, "Ann"); ann.pos = w.terrain.at(p.p2() + Vector2(0, 1.0)); s.seats.hold(ann, -1, 0); r.go.call(0.4); ok(w.ents.load_() == 3, "carried"); to.call(f.frogs.values().filter(func(o): return o.at != 0)[0].pos); ok(p.target.get("use", "") != "frog", "no frog with a friend in your arms: %s" % p.target); s.seats.let_go(ann); s.leave(3); r.go.call(0.4)
	for i in 4: take.call()
	# on a friend's head
	var bo := s.join(2, "Bo {x}"); bo.fair = true; me.fair = true; s.rules.pranks = true; bo.pos = w.terrain.at(p.p2() + Vector2(0, -2.0)); r.go.call(0.6); to.call(bo.pos + Vector3.UP); ok(p.target.get("text", "") == "Set a frog on Bo x's head", "offered: %s" % p.target)
	bo.fair = false; r.go.call(0.6); ok(p.target.get("use", "") != "head", "not to whoever wants no pranks"); bo.fair = true; r.go.call(0.6); p.use.now(); ok(f.mine.size() == 3, "gone at once"); r.go.call(0.3); ok(q.heads.has(2) and f.frogs.values().any(func(o): return o.head and o.by == 2) and p.target.get("use", "") != "head", "there it sits, and one is enough"); s.leave(2)
	# the jawbone, while the host is far away: gone where you see them, and it takes your word, though it has you a little behind
	p.deeds.press(); p.lmb = false; r.go.call(0.4); s.gear["*"] = Data.GEAR.keys(); p.weapon = Figures.JAWBONE; var one: Dictionary = f.frogs.values().filter(func(o): return o.at != 0)[0]; to.call(one.pos); p.yaw = 0.0
	var i_: int = f.frogs.find_key(one); var had_: Array = q.frogs.map(func(o): return o.i); var old: Vector3 = w.terrain.at(p.p2() + Vector2(0, 3.0)); me.pos = old; Net.sim = null; var asks: int = Net.sent; w.blow(p.pos, p.fwd(), 3); var flung: Array = had_.filter(func(i): return not f.frogs.has(i)); ok(i_ in flung and Net.sent == asks + 1 and flung.all(func(i): return f._wish[i] == [asks + 1, {}]), "gone at the blow: %s" % [flung]); ok(q.frogs.size() == had_.size(), "of which the host knows nothing yet")
	q._told(); ok(flung.all(func(i): return not f.frogs.has(i)), "an older word does not bring them back"); me.pos = old; s.request(1, "frog_smite", [flung]); ok(q.frogs.size() == had_.size() - flung.size() and w.fac.hindered.size() == q.frogs.size(), "and it takes your word"); Net.sim = s
	for a_ in w.st.players: if a_[0] == 1: a_[7] = asks + 1
	f.state(q.state()); ok(f._wish.is_empty() and flung.all(func(i): return not f.frogs.has(i)), "both agree")
	p.weapon = 1; var all_: int = f.frogs.size(); w.blow(p.pos, p.fwd()); ok(f.frogs.size() == all_, "a blade does nothing to them")
	take.call()
	# at a wheel nobody holds frogs
	var h_ := s.spawn("harvester", p.p2() + Vector2(4, 0)); w.ents.snapshot(s.time, s.views.ent_snapshot(), 0, 1); r.go.call(0.04); p.riding.enter(h_.id, h_.pos, h_.yaw); r.go.call(0.04); ok(f.mine.is_empty(), "entering lets them go"); p.riding.enter(0, h_.pos, 0.0); s.ents.erase(h_.id); r.go.call(0.4); ok(q._in_hand(me).is_empty(), "by the host's word too")
	# at the water
	take.call(); var h: Array = q._waters()[0]; p.pos = w.terrain.at(Vector2(h[0], h[1])); p.vel = Vector3.ZERO; r.go.call(0.1); ok(p.target.get("text", "") == "Let them go", "offered at the water: %s" % p.target)
	var by_ := Vector2(0, -1) if s.fac.can_place("smelter", Factory.tile(p.pos + Vector3(-1, 0, -6))) == "" else Vector2(0, 1); var oven: Factory.B = r.put.call("smelter", Factory.tile(p.pos + Vector3(-1, 0, by_.y * 5.0 - 1.0))); for i in 4: _look_at(p, w.terrain.at(oven.center()) + Vector3.UP); r.go.call(0.04)
	ok(p.target.get("use", "") == "panel", "but not in front of a machine: %s" % p.target); w.fac.remove(w.fac.at(oven.pos)); s.fac.remove(oven); r.go.call(0.1); ok(p.target.get("use", "") == "free", "and then again: %s" % p.target); var many: int = q.frogs.size(); p.use.now(); ok(f.mine.is_empty() and f.frogs.values().filter(func(o): return not o.head).size() == many - 1, "one less at once"); r.go.call(0.3); ok(q.frogs.size() == many - 1, "for good"); q.finish(false); r.go.call(0.6); ok(w.fac.hindered.is_empty() and f.line() == "", "nothing stands after them")
	# blood
	s.parts.land.fix(1.0); w.garden.nat.follow(s.parts.land.nat); q.begin("blood"); r.go.call(0.6); var trees: Array = []; for i in 200: r.go.call(0.02); trees = f.marks().filter(func(msg): return msg[1] == "Tree"); if trees and f._woods.size() >= 81: break
	ok(f.marks().filter(func(msg): return msg[1] == "Spring").size() == 3 and trees.size() == 1, "three springs and a tree to find: %s" % [f.marks()]); if trees.is_empty(): _leave(r); w.free(); return
	var at: Vector2 = f._nearest(); f._ver = -1; f._near = [w.terrain.at(at)]; f._ver = w.garden.changes; to.call(w.terrain.at(at) + Vector3.UP); f._near = [w.terrain.at(at)]; f._ver = w.garden.changes; r.go.call(0.02); ok(p.target.get("text", "") == "Cut bitter wood", "offered: %s" % p.target)
	for why: String in ["blow", "plan", "swap"]:
		p.use.now(); r.go.call(0.2); ok(not f._cutting.is_empty(), "cutting")
		match why:
			"blow": p.blade.attack(false)
			"plan": p.builder.set_build("belt1")
			"swap": p.deeds.command("swap")
		r.go.call(0.9); ok(f._cutting.is_empty() and f.wood() == 0 and p.tools.extra == 0, why + " ends it"); p.builder.set_build(""); p.weapon = 1; r.go.call(0.4)
	p.use.now(); r.go.call(0.5); ok(f.wood() == 0 and p.tools.tool() == Figures.PICK, "not before the second blow"); r.go.call(0.4); ok(f.wood() == 10 and p.tools.tool() != Figures.PICK, "then it falls"); r.go.call(0.6); ok(f.wood() == 10 and q._wood(me) == 10, "by the host's word: %d" % q._wood(me)); ok(p.target.get("use", "") != "cut" and f._nearest() != at, "that tree is done with"); ok(f.line().contains("   ·   10 wood   ·   "), f.line())
	f._cut[Vector2i(5, 5)] = 0; f._cut[Vector2i(6, 6)] = 1 << 40; f.state(q.state()); ok(f._cut.has(f._tile(at)) and not f._cut.has(Vector2i(5, 5)) and f._cut.has(Vector2i(6, 6)), "a cut the host refused gives the tree back, one it has not heard of does not"); f._cut.erase(Vector2i(6, 6))
	p.pos = w.terrain.at(Vector2(h[0], h[1])); r.go.call(0.1); ok(p.target.get("text", "") == "Cast the wood in", "offered: %s" % p.target); p.use.now(); ok(f.wood() == 0 and f.line().begins_with("Blood   ·   1 of 3 springs healed"), "healed at once: %s" % f.line()); r.go.call(0.6); ok(f.wood() == 0 and q.now.springs[0][2] and f.line().begins_with("Blood   ·   1 of 3"), "and by the host's word")
	# the trade mast sells it, as much as one can carry
	s.credits = 5000.0; var m: Factory.B = r.put.call("mast", Vector2i(0, 34)); r.go.call(0.6); p.pos = w.terrain.at(m.center() + Vector2(0, 5.0)); p.vel = Vector3.ZERO; for i in 8: _look_at(p, w.terrain.at(m.center()) + Vector3.UP); r.go.call(0.04)
	ok(p.target.get("text", "") == "Buy 10 bitter wood   ◎ %s" % Data.fmt(600.0 * s.cost_mul()), "offered: %s" % p.target); for i in 3: p.use.now()
	ok(f.wood() == 30, "at once: %d" % f.wood()); r.go.call(0.6); ok(f.wood() == 30 and q._wood(me) == 30 and s.credits < 5000.0 - 1799.0 * s.cost_mul() + 100.0, "and paid"); ok(p.target.get("use", "") != "buy", "no more than that")
	q.finish(false); r.go.call(0.6)
	# what is said before one comes waits for other news, but not for long
	w.hud.toast("News"); w.on_message("plague", ["frogs", 0, 60.0, ["Frogs", "And the frogs came up, and covered the land."]]); f.step(1.0); ok(not f._omen.is_empty(), "it waits"); f.step(20.0); ok(f._omen.is_empty() and w.hud.banner.visible, "then it is said")
	# who comes in the middle, or opens a save
	r.go.call(7.0); w.hud.banner.visible = false; f.hello({kind = "frogs", on = false, left = 40.0, n = 0, omen = ["Frogs", "And the frogs came up, and covered the land."]}); f.step(21.0); ok(w.hud.banner.visible and w.hud.ban_t.text == "Frogs", "an omen is not lost: %s" % w.hud.ban_t.text)
	f.hello({kind = "darkness", on = true, left = 40.0, n = 0, say = "Seven burning lampstands near home end it"}); f.step(0.02); ok(w.hud.toasts.get_child(-1).find_children("*", "Label", true, false)[0].text.begins_with("Seven burning"), "nor what to do")
	# the horn is offered where it is needed
	f.state({kind = "locusts", on = true, left = 100.0, n = 0}); w.st.techs = ["thumpers"]; p.pos = w.terrain.at(Vector2(20, 60)); p.weapon = 0; p.target = {}; w.hud._hint(); ok(w.terrain.is_rock(p.pos.x, p.pos.z) and w.hud.hint.text.contains("ram's horn"), "on rock: %s" % w.hud.hint.text); f.state({}); w.hud._hint(); ok(not w.hud.hint.text.contains("ram's horn"), "but not without locusts")
	_leave(r); w.free()
## The mark you set yourself is back once your hands are empty, and in the darkness only lampstands that count are marked.
func test_plague_marks() -> void:
	var r: Dictionary = await _shore(Vector2(20, 60)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("plagues"); var q: Plagues = s.parts.plagues; s.raid_t = 1e9; s.storm_t = 1e9; s.level = 9
	var asked := []; var pic := Control.new(); add_child(pic); var where := func(at: Vector2) -> Vector2: asked.append(at); return Vector2.INF
	r.put.call("study", Vector2i(-30, 40)); w.hud.go_to("study"); var own: Array = w.hud.goal(); ok(w.hud.way == "study" and own.size() > 1 and own[1] == Data.BUILDINGS.study.name, "your own mark: %s" % [own]); if own.is_empty(): return
	r.put.call("belt1", Vector2i(10, 32)); q.begin("frogs"); q.frogs = [{i = 1, at = 0, by = 1, x = p.pos.x, z = p.pos.z}]; q._told(); r.go.call(0.6); ok(f.mine.size() == 1 and w.hud.goal() == f.goal() and not f.goal().is_empty() and f.goal() != own, "with a frog in hand the way to be rid of it: %s" % [w.hud.goal()])
	f._let_go(); r.go.call(0.4); ok(f.mine.is_empty() and w.hud.goal() == own, "then yours again: %s" % [w.hud.goal()]); q.finish(false); r.go.call(0.4)
	r.put.call("generator", Vector2i(30, 40)).inv = {fuel = 500}; var by: Factory.B = r.put.call("lampstand", Vector2i(4, 24)); var off: Factory.B = r.put.call("lampstand", Vector2i(4, 44)); ok(off.center().distance_to(s.home()) > Data.PLAGUE.darkness.near and by.center().distance_to(s.home()) < Data.PLAGUE.darkness.near, "one near home, one not")
	r.go.call(1.0); q.begin("darkness"); r.go.call(0.4); asked.clear(); f.map(pic, where); ok(f._unlit.size() == 2 and asked == [by.center()], "both are out, one is marked: %s" % [asked]); pic.free(); _leave(r); w.free()
## Where the harm is and where to go with it, lampstands lit by hand, how far one sees in the darkness, and what answers a blow at the swarm.
func test_plague_signs() -> void:
	var r: Dictionary = await _shore(Vector2(20, 60)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("plagues"); var q: Plagues = s.parts.plagues; s.raid_t = 1e9; s.storm_t = 1e9; s.level = 9; var view: PlagueView = f.view
	s.emit = func(m, d, goal = 0): if goal in [0, 1] or goal < -1: w.on_message(m, d)
	var asked := []; var pic := Control.new(); add_child(pic); pic.size = Vector2(400, 400); var where := func(at: Vector2) -> Vector2: asked.append(at); return Vector2.INF   # what is asked for is drawn, where it can be seen
	var on_map := func() -> Array: asked.clear(); f.map(pic, where); return asked
	r.put.call("crate", Vector2i(-32, 20)).inv = {plate = 2000}; for i in 60: r.put.call("belt1", Vector2i(i - 30, 20))
	r.put.call("crate", Vector2i(30, 20)); for i in 300: s.tick()
	# frogs: all of those on streams, and with some in hand the way to the water
	ok(on_map.call().is_empty() and w.hud.goal().size() < 3, "nothing without a plague"); q.begin("frogs"); r.go.call(0.6); var sit: Array = q.frogs.map(func(other): return Vector2(other.x, other.z)); ok(on_map.call().size() == sit.size() and sit.all(func(c): return asked.any(func(a): return a.distance_to(c) < 0.1)), "every frog is on the map: %d of %d" % [asked.size(), sit.size()])
	var o: Dictionary = q.frogs[0]; p.pos = w.terrain.at(Vector2(o.x, o.z)); r.go.call(0.2); f._do("frog_take", [o.i], [o.i], {at = 0, by = w.my_id, head = false, pos = p.pos}); r.go.call(0.6); ok(f.mine.size() == 1 and on_map.call().size() == sit.size() - 1, "not the one in hand")
	var g: Array = w.hud.goal(); var best := INF; for i in 72: for d in range(2, 270, 2): var c := p.p2() + Vector2.from_angle(i * TAU / 72.0) * d; if w.terrain.wet(c.x, c.y): best = minf(best, d); break
	var rim: float = Data.PLATEAU_R - p.p2().length(); ok(g.size() == 2 and f._away(g[0]) and p.p2().distance_to(g[0]) < minf(best, rim + 3.0) + 8.0, "the nearest place they do not come back from: %s, water at %.0f m, the edge at %.0f m" % [g, best, rim]); if g.size() != 2: return
	ok(g[1] == ("Water" if best < rim else "Edge"), "by its name"); ok(f.hint() == ("To the water" if best < rim else "Over the edge") + "     {hit} let them go", f.hint())
	var level: float = w.terrain.level; w.terrain.level = -1e3; f._from = Vector2.INF; for i in 40: f.step(0.02)
	ok(f.goal()[1] == "Edge" and absf(f.goal()[0].length() - Data.PLATEAU_R) < 4.0 and f.hint().begins_with("Over the edge"), "a dry world has an edge: %s" % [f.goal()]); w.terrain.level = level
	p.pos = w.terrain.at(Vector2(Data.PLATEAU_R + 4.0, 0)); p.vel = Vector3.ZERO; f.step(0.02); ok(f.goal().is_empty() and f.hint() == "{hit} let them go", "there it is enough to let go: %s" % f.hint()); f._let_go(); r.go.call(0.4); ok(f.goal().is_empty(), "and with empty hands there is nowhere to go")
	# what is drawn keeps its place while others go
	p.pos = w.terrain.at(Vector2(20, 60)); r.go.call(0.4); var kept: Dictionary = view._seats._of.duplicate(); ok(kept.size() == q.frogs.size() and view._seats.drawn() == kept.size(), "each has a place: %d, %d" % [kept.size(), view._seats.drawn()]); var l: Array = q.frogs.slice(0, 5); for x: Dictionary in l: q.frogs.erase(x)
	q._changed(); r.go.call(1.2); ok(view._seats.drawn() == q.frogs.size() and q.frogs.all(func(x): return view._seats._of[x.i] == kept[x.i]), "none has moved into another's: %d drawn" % view._seats.drawn()); r.go.call(1.0); ok(view._lively.is_empty() and view._calm.size() == q.frogs.size(), "who sits still is not asked again with every picture: %d of %d" % [view._lively.size(), q.frogs.size()]); ok(q.frogs.all(func(x): return view.frogs[x.i].x.origin.distance_to(f.frogs[x.i].pos) < 0.02 and view._seats._rest.has(kept[x.i])), "all are where they sit"); var last: Dictionary = q.frogs.filter(func(x): return kept[x.i] == view._frogs.multimesh.visible_instance_count - 1)[0]; q.frogs.erase(last); q._changed(); r.go.call(1.2); var top_: int = q.frogs.map(func(x): return kept[x.i]).max() + 1; ok(view._frogs.multimesh.visible_instance_count == top_, "nor is the place of the last to go still counted: %d, not %d" % [view._frogs.multimesh.visible_instance_count, top_]); q.finish(false); r.go.call(1.0); ok(view._seats.drawn() == 0 and view._frogs.multimesh.visible_instance_count == 0, "all gone")
	# what goes is made too small to see while it still counts as visible: what does not is never sent to the graphics card, and would be back with the next one
	var field := Mats.multi(QuadMesh.new(), 8); var few := PlagueView.Places.new(field.multimesh); for count in 4: few.put(count, Transform3D(Basis.IDENTITY, Vector3(count, 0, 0)))
	few.close(); ok(few.mm.visible_instance_count == 4 and few.drawn() == 4, "four"); few.put(1, Transform3D.IDENTITY); few.close(); ok(few.drawn() == 1 and few.mm.visible_instance_count == 4, "three go, and that is still drawn"); few.put(1, Transform3D.IDENTITY); few.close(); ok(few.mm.visible_instance_count == 2 and not few.idle(), "then they are not")
	few.close(); ok(few.drawn() == 0 and few.mm.visible_instance_count == 2 and not few.idle(), "the last one as well"); few.close(); ok(few.mm.visible_instance_count == 0 and few.idle(), "then nothing is")
	few.put(2, Transform3D.IDENTITY); few.close(); few.rest(2, Transform3D.IDENTITY); for count in 3: few.close()
	ok(few.drawn() == 1 and few.mm.visible_instance_count == 3, "one that rests stays without a word"); few.rise(2); few.close(); ok(few.drawn() == 0 and not few.idle(), "until it rises"); few.close(); ok(few.idle(), "and is gone"); field.free()
	# the swarm: a ring, and a blow at it is answered
	r.put.call("turbine", Vector2i(10, 40)); q.begin("locusts"); r.go.call(0.3); ok(on_map.call().size() == 41 and asked.all(func(a): return absf(a.distance_to(f.swarm()) - Data.PLAGUE.locusts.wide) < 0.1), "a ring as wide as the swarm, round it")
	p.pos = w.terrain.at(q.now.cloud.to + Vector2(0, 6.0)); p.yaw = 0.0; w.blow(p.pos, p.fwd()); ok(view._stir == 0.0, "nothing while it flies"); r.go.call(20.0); ok(q._settled() and view._lift == 0.0, "it sits: %.2f" % view._lift); w.blow(p.pos, p.fwd()); ok(view._stir > 0.0, "at once"); r.go.call(0.4); ok(view._lift > 0.2, "they rise: %.2f" % view._lift); r.go.call(2.0); ok(view._lift == 0.0, "and sit again")
	p.tools.mine_t = 0.3; w.blow(p.pos, p.fwd()); ok(view._stir == 0.0, "a shovel is no blow"); p.tools.mine_t = 0.0; p.pos = w.terrain.at(q.now.cloud.to + Vector2(0, 26.0)); w.blow(p.pos, p.fwd()); ok(view._stir == 0.0, "nor one from outside"); q.finish(false); r.go.call(0.4)
	# springs
	q.begin("blood"); q.now.springs[1][2] = true; r.go.call(0.6); ok(on_map.call() == [f._spring(0), f._spring(2)], "the two red ones: %s" % [asked]); ok(w.fx.dust_for.water.get_shader_parameter("blood") > 0.05 and w.fx.dust_for.water.get_shader_parameter("healed").size() == 3, "what splashes out of it is red as well"); q.finish(false); r.go.call(6.0); ok(w.fx.dust_for.water.get_shader_parameter("blood") == 0.0, "and blue again")
	# lampstands: out as it falls, lit by hand and at once
	r.put.call("generator", Vector2i(30, 40)).inv = {fuel = 500}; var lamps := []; for i in 3: lamps.append(r.put.call("lampstand", Vector2i(i * 4, 24))); r.go.call(3.0); ok(view._lit.size() == i + 1 and view._flames.drawn() == i + 1, "by day as well each has its flame, whether others burned before or not: %d of %d" % [view._flames.drawn(), i + 1])
	ok(view._lit.size() == 3, "they burn by day: %d" % view._lit.size()); var place: Dictionary = view._flames._of.duplicate(); q.begin("darkness"); r.go.call(0.4); ok(view._lit.is_empty() and view._flames.drawn() == 0, "all out"); ok(on_map.call().size() == 3, "and on the map: %s" % [asked]); ok(f.line().begins_with("Darkness   ·   0 of 7 lampstands burn"), f.line())
	var to := func(b: Factory.B) -> void: p.pos = w.terrain.at(b.center() + Vector2(0, 2.0)); p.vel = Vector3.ZERO; for i in 8: _look_at(p, w.terrain.at(b.center()) + Vector3.UP * 1.3); r.go.call(0.04)
	to.call(lamps[1]); ok(p.target.get("text", "") == "Light the lampstand", "offered: %s" % p.target); r.key.call(KEY_E, true); r.key.call(KEY_E, false); f.step(0.02); ok(f.burns(lamps[1].id) and view._lit.keys() == [lamps[1].id] and f.line().begins_with("Darkness   ·   1 of 7"), "it burns at once: %s" % f.line()); r.go.call(0.7); ok(q.now.deeds == {Asher = 1} and f._lit.is_empty() and f.burns(lamps[1].id) and f.line().begins_with("Darkness   ·   1 of 7") and on_map.call().size() == 2, "and by the host's word: %s" % f.line()); ok(p.target.get("use", "") != "light", "one that burns is not lit")
	ok(view._flames._of.get(lamps[1].id) == place.get(lamps[1].id), "it has the place it had")
	# by pad: the button for using things
	to.call(lamps[2]); var pad_: bool = Pad.on; ok(p.target.get("use", "") == "light" and Pad.FOOT.x == "use", "offered again"); w.hud._hint(); Pad.on = true; w.hud._frame(0.02); ok(w.hud.prompt.visible and w.hud.prompt_b.visible, "with the button's sign"); p.deeds.command("use"); Pad.on = pad_; ok(f.burns(lamps[2].id), "lit"); r.go.call(0.6)
	# refused: it goes out again
	Net.sim = null; f._lit[lamps[0].id] = 1000; ok(f.burns(lamps[0].id), "asked for"); f.state(q.state()); ok(f.burns(lamps[0].id), "the host has not heard of it"); for a_ in w.st.players: if a_[0] == 1: a_[7] = 1000
	f.state(q.state()); ok(not f.burns(lamps[0].id), "it has, and has not agreed"); Net.sim = s; for a_ in w.st.players: if a_[0] == 1: a_[7] = 0
	to.call(lamps[0]); w.st.shares = PackedFloat32Array([1.0, 0.1, 0.1]); ok(f.aim(p.cam.global_position, -p.cam.global_basis.z).is_empty(), "without power there is nothing to light"); w.st.shares = PackedFloat32Array([1.0, 1.0, 1.0])
	var new: Factory.B = r.put.call("lampstand", Vector2i(-6, 24)); r.go.call(3.0); ok(view._lit.has(new.id) and f.line().begins_with("Darkness   ·   3 of 7"), "one set up in the dark burns: %s" % f.line())
	# how far one sees counts from the person, wherever the camera stands
	p.pos = w.terrain.at(Vector2(-60, 60)); p.vel = Vector3.ZERO; p.view.first_person = true; r.go.call(4.0); ok(p.view.inside() and absf(w.sky.sight - Data.PLAGUE.darkness.sight) < 0.01, "9 m through their eyes: %.1f" % w.sky.sight); p.view.first_person = false; p.view.dist = 12.0; r.go.call(3.0); var back: float = p.cam.global_position.distance_to(p.pos + Vector3.UP * 1.6); ok(back > 6.0 and absf(w.sky.sight - back - Data.PLAGUE.darkness.sight) < 0.6, "9 m from the person, %.1f from a camera %.1f behind" % [w.sky.sight, back]); var mist: float = w.sky.env.fog_density; ok(absf(mist - 3.0 / w.sky.sight) < 0.02, "in the fog as well: %.3f" % mist)
	var cab_: bool = Settings.v.cab; Settings.v.cab = false; var big := s.spawn("harvester", Vector2(-60, 60), "leviathan"); w.ents.snapshot(s.time, s.views.ent_snapshot(), 0, 1); r.go.call(0.04); p.riding.enter(big.id, big.pos, 0.0); p.view.dist = 5.0; r.go.call(3.0); back = p.cam.global_position.distance_to(p.pos + Vector3.UP * 1.6); var bow: float = Data.GIANTS.leviathan.half.y
	ok(back > 20.0 and absf(w.sky.sight - back - bow - Data.PLAGUE.darkness.sight) < 1.0, "at the wheel of a giant 9 m from its bow: %.1f from a camera %.1f behind" % [w.sky.sight, back]); p.riding.enter(0, big.pos, 0.0); s.ents.erase(big.id); Settings.v.cab = cab_; r.go.call(0.5); p.view.dist = 12.0
	p.pos = w.terrain.at(lamps[1].center() + Vector2(0, 12.0)); p.yaw = 0.0; p.pitch = -0.1; r.go.call(3.0); back = p.cam.global_position.distance_to(p.pos + Vector3.UP * 1.6); ok(p.cam.global_position.distance_to(w.terrain.at(lamps[1].center())) > 16.0 and w.sky.sight - back > Data.PLAGUE.darkness.light - 0.6, "a lampstand 12 m from the person gives its light, though the camera is further: %.1f" % (w.sky.sight - back))
	ok(w.ink.get_shader_parameter("murk") > 0.05, "outlines go under in it"); w.sky.dim = 0.5; r.go.call(0.1); ok(w.ink.get_shader_parameter("murk") == 0.0, "but not in a belly, where there is no fog: %.3f" % w.ink.get_shader_parameter("murk")); w.sky.dim = 1.0
	pic.free(); _leave(r); w.free()
func _look_at(p: Player, at: Vector3) -> void:
	var d := at - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
