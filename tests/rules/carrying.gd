extends "res://tests/rules_spec.gd"
## What friends do to each other: carried, thrown, struck with the jawbone, rung at.

## Carried by a friend or sitting on something: one to a place, no circles, and nobody hangs on to what is gone.
func test_held() -> void:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; var got := []; s.emit = func(m, d, to = 0): if m == "held": got.append([d, to])
	var a := s.join(1, "A"); var b := s.join(2, "B"); var c := s.join(3, "C"); var out := Vector2(70, 70); for p: Sim.P in [a, b, c]: p.pos = s.terrain.at(out)
	var stands := func(p: Sim.P) -> bool: var t := Factory.tile(p.pos); return p.on == 0 and p.seat == 0 and p.pos.is_finite() and (s.fac.at(t) == null or Factory.beltlike(s.fac.at(t))) and absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z)) < 0.01
	# a friend
	ok(s.seats.hold(b, -1, 0) and b.on == -1 and b.seat == 0 and got == [[[-1, 0, b.pos, 0], 2]], "carried, and only they are told"); ok(not s.seats.hold(c, -1, 0) and c.on == 0, "one to a place"); ok(s.seats.held_by(-1) == [b], "who is held")
	ok(not s.seats.hold(a, -2, 0) and a.on == 0, "no circle of two"); ok(s.seats.hold(c, -2, 0) and not s.seats.hold(a, -3, 0), "nor of three"); ok(not s.seats.hold(a, -1, 0) and not s.seats.hold(a, -9, 0) and not s.seats.hold(a, 0, 0) and not s.seats.hold(a, 999, 0) and not s.seats.hold(a, -2, -1) and not s.seats.hold(a, -2, 256), "not oneself, nobody, nothing, nowhere")
	a.pos = s.terrain.at(Vector2(90, 70)); run(s, 0.2); ok(b.p2().distance_to(a.p2()) < 0.1 and c.p2().distance_to(a.p2()) < 0.1, "they come along"); s.seats.let_go(c); s.request(2, "leave_seat", []); ok(b.on == -1, "a friend's shoulder is not a seat to leave")
	got.clear(); s.seats.let_go(b, Vector3(80, 40, 80)); ok(b.on == 0 and b.pos == Vector3(80, 40, 80) and got == [[[0, 0, b.pos, b.seq], 2]], "let go just there"); s.seats.let_go(b); ok(got.size() == 1, "once")
	# whoever goes, by whatever way
	s.seats.hold(b, -1, 0); s.harm.kill_player(a); ok(stands.call(b), "the carrier fell"); ok(not s.seats.hold(b, -1, 0), "the fallen carry nobody"); ok(not s.seats.hold(a, -2, 0) and s.seats.hold(a, -2, 1), "and are only carried home"); run(s, 7.0); ok(a.on == -2 and a.pos.distance_to(b.pos) < 3.0, "all the way"); a.dead = 1.0; run(s, 1.5); ok(a.dead == 0.0 and a.on == 0 and a.pos == s.roster.arrival(1), "waking at home ends it")
	s.seats.hold(b, -1, 0); s.harm.kill_player(b); ok(b.on == 0 and s.seats.held_by(-1).is_empty(), "the carried fell"); s.request(2, "wake", []); run(s, 9.0)
	a.pos = s.terrain.at(out); s.seats.hold(b, -1, 0); s.seats.hold(c, -2, 0); s.leave(1); ok(stands.call(b) and b.p2().distance_to(out) < 3.0 and c.on == -2, "the carrier left"); s.leave(2); ok(stands.call(c), "both in one tick")
	a = s.join(1, "A"); ok(a.on == 0 and s.seats.held_by(-1).is_empty(), "a number used again begins free"); b = s.join(2, "B"); a.pos = s.terrain.at(out); s.seats.hold(b, -1, 0); s.leave(2); s.leave(1); run(s, 0.1); ok(s.seats.held_by(-1).is_empty() and s.seats.held_by(-2).is_empty(), "the other way round")
	# a prank ends when somebody does not want it, help does not
	a = s.join(1, "A"); b = s.join(2, "B"); for q in [2, 1]: s.seats.hold(b, -1, 0); s.request(q, "fair", [false]); ok(b.on == 0, "%d opts out" % q); s.request(q, "fair", [true])
	s.seats.hold(b, -1, 0); s.request(3, "rule", ["pranks", false]); s.request(s.chief().peer, "rule", ["pranks", false]); ok(b.on == 0, "the host forbids it"); s.seats.hold(b, -1, 1); s.request(2, "fair", [false]); ok(b.on == -1, "being helped is no prank"); s.seats.let_go(b)
	# a seat
	var h := s.spawn("harvester", out); h.maxhp = 600.0; h.hp = 600.0; ok(s.seats.hold(b, h.id, 0) and not s.seats.hold(c, h.id, 0) and s.seats.hold(c, h.id, 1), "two seats"); ok(s.seats.held_by(h.id) == [c, b], "who sits there")
	s.request(2, "enter", [h.id]); ok(b.vehicle == 0 and h.driver == 0, "not in two places"); s.request(1, "enter", [h.id]); a.pos = s.terrain.at(out); s.request(1, "enter", [h.id]); ok(a.vehicle == h.id and not s.seats.hold(a, h.id, 2), "who drives has no seat")
	h.pos += Vector2(30, 0); run(s, 0.1); ok(b.p2() == h.pos and b.pos == s.seats.seat_pos(b), "along with it"); s.harm.hurt_player(b, 1e9, Vector2.ZERO); ok(b.on == 0 and c.on == h.id, "one falls, the other rides on"); ok(not s.seats.hold(b, h.id, 0), "the fallen do not ride"); s.request(2, "wake", []); run(s, 9.0)
	ok(s.seats.hold(b, h.id, 0) and s.seats.hold(b, h.id, 5) and s.seats.held_by(h.id).size() == 2, "from seat to seat"); s.request(2, "leave_seat", []); ok(stands.call(b) and b.p2().distance_to(h.pos) > 4.0 and b.p2().distance_to(h.pos) < 12.0, "off, beside it: %.1f m" % b.p2().distance_to(h.pos)); s.request(2, "leave_seat", []); ok(b.on == 0, "nothing to leave")
	s.seats.hold(b, h.id, 0); s.fac.add("smelter", Vector2i(floori(h.pos.x * 0.5) - 1, floori(h.pos.y * 0.5) - 1), 0); var last := h.pos; s.request(1, "exit", []); s.ents.erase(h.id); s.tick(); ok(stands.call(b) and stands.call(c) and b.p2().distance_to(last) < 6.0, "it is gone: beside the smelter that stands there"); ok(not s.seats.hold(b, h.id, 0), "and holds nobody")
	var fly := s.spawn("thopter", out); fly.y = 90.0; s.seats.hold(b, fly.id, 0); ok(b.pos.y > 90.0, "up there"); s.ents.erase(fly.id); s.seats.holder_gone(fly.id); ok(stands.call(b), "and down again")
	# a serpent has seats and a belly. 255 is for walking about, for as many as like
	var w := s.spawn("worm", Data.erg_center(0), "brood"); w.state = "circle"; s.seats.hold(b, w.id, 100); s.seats.hold(c, w.id, 2); s.request(2, "leave_seat", []); s.request(3, "leave_seat", []); ok(b.on == w.id and c.on == 0, "nobody walks out of a belly"); s.request(2, "mount", [w.id]); ok(b.worm == 0 and w.driver == 0, "nor rides from in there"); s.seats.let_go(b)
	var g := s.spawn("harvester", out, "behemoth"); ok(s.seats.hold(a, g.id, 255) and s.seats.hold(b, g.id, 255) and s.seats.held_by(g.id).size() == 2, "room for all")
	a.mine = true; a.pos = s.terrain.at(Data.erg_center(0)); g.pos = Data.erg_center(0); run(s, 3.0); ok(a.pack.is_empty(), "nobody digs from a seat")
## Who drives has no shoulder to offer, who rides or sits has. And whoever asks for a seat hears how it stands, whatever came of it.
func test_held_by() -> void:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; var got := []; s.emit = func(m, entry, to = 0): if m == "held": got.append([entry, to])
	var a := s.join(1, "A"); var b := s.join(2, "B"); var c := s.join(3, "C"); var out := Vector2(70, 70); for p: Sim.P in [a, b, c]: p.pos = s.terrain.at(out)
	var h := s.spawn("harvester", out + Vector2(9, 0)); h.maxhp = 600.0; h.hp = 600.0; var h2 := s.spawn("harvester", out - Vector2(9, 0)); h2.driver = 9
	s.seats.hold(b, -1, 0); s.seats.hold(c, -2, 0); s.request(1, "enter", [h2.id]); ok(b.on == -1, "the wheel was taken: nothing happens"); s.request(1, "enter", [h.id]); ok(a.vehicle == h.id and b.on == 0, "whoever drives sets down whom they carry"); var d := b.p2().distance_to(a.p2()); ok(d > 0.5 and d < 2.5 and absf(b.pos.y - s.terrain.height(b.pos.x, b.pos.z)) < 0.01, "beside them: %.1f m" % d); ok(c.on == -2, "who carries on")
	ok(not s.seats.hold(b, -1, 0) and not s.seats.hold(b, -1, 1) and b.on == 0, "a driver carries nobody"); s.request(1, "exit", []); ok(s.seats.hold(b, -1, 0), "on foot again")
	s.seats.hold(a, h.id, 0); ok(b.on == -1 and not s.seats.hold(c, h.id, 0) and s.seats.hold(b, -1, 1), "from a seat one may"); s.seats.let_go(a)
	var w := s.spawn("worm", Data.erg_center(0)); w.state = "ride"; w.driver = 1; a.worm = w.id; s.seats.let_go(b); ok(s.seats.hold(b, -1, 0), "and from a serpent"); run(s, 0.3); ok(a.worm == w.id and b.p2().distance_to(w.pos) < 3.0, "along with it")
	got.clear(); s.request(3, "seated", []); ok(got == [[[-2, 0, c.pos, c.seq], 3]], "asked, told: %s" % [got]); s.seats.let_go(c); ok(got.back() == [[0, 0, c.pos, c.seq], 3], "with how many requests that takes in"); s.request(3, "seated", []); ok(got.back() == [[0, 0, c.pos, c.seq], 3], "also that there is nothing")
## Every rest is over now, and the row goes on.
func rested_(part: Part) -> void: part.rest.clear(); for r: Array in part.row.values(): r[1] = minf(r[1], part.s.time)
func carriers(got: Array, news := [], calm := true) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.emit = func(m, d, to = 0): if m not in ["ents", "fx", "held"]: (news if m == "toast" and " picked up " in d[0] else got).append([m, d, to])
	for i in 3: s.join(i + 1, "ABC"[i]).pos = s.terrain.at(Vector2(70, 70 + 2 * i))
	if calm: s.add_part("calm", Calm_.new())
	got.clear(); return s
func test_carry() -> void:
	var got := []; var s := carriers(got); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var c: Sim.P = s.players[3]; var part = s.parts.carry
	var of := func(m: String) -> Array: return got.filter(func(g): return g[0] == m).map(func(g): return g[1])
	var clean := func(p: Sim.P) -> bool: return p.on == 0 and p.seat == 0 and s.seats.held_by(-p.peer).is_empty()
	s.request(1, "lift", [2]); ok(b.on == -1 and b.seat == 0, "lifted"); ok(got.is_empty(), "nobody is told more than `held`")
	s.request(3, "lift", [2]); s.request(3, "lift", [1]); s.request(2, "lift", [3]); s.request(1, "lift", [3]); s.request(1, "lift", [1]); ok(b.on == -1 and a.on == 0 and c.on == 0, "no second lift, no chain")
	for i in 5: s.request(2, "kick", [])
	ok(b.on == -1 and of.call("kicked") == [[2, 1], [2, 2], [2, 3], [2, 4], [2, 5]], "five kicks hold"); s.request(2, "kick", []); ok(clean.call(b) and of.call("kicked").size() == 5 and of.call("loose") == [[2]], "the sixth frees"); s.request(2, "kick", []); ok(of.call("kicked").size() == 5, "nothing to kick against")
	run(s, 5.8); s.request(1, "lift", [2]); ok(b.on == 0, "six seconds of rest"); run(s, 0.4); s.request(1, "lift", [2]); ok(b.on == -1, "and then again")
	run(s, 7.8); ok(b.on == -1, "held for 7.8 s"); run(s, 0.4); ok(clean.call(b) and of.call("loose").size() == 2, "free after 8 s"); s.request(1, "lift", [2]); ok(b.on == 0, "that is a rest too"); run(s, 6.2)
	# thrown
	got.clear(); s.request(1, "throw", [a.pos, Vector3.UP]); s.request(1, "set_down", [a.pos]); ok(got.is_empty(), "nobody to throw"); s.request(1, "lift", [2]); s.request(2, "throw", [b.pos, Vector3.UP]); ok(b.on == -1 and got.is_empty(), "not oneself")
	var at := a.pos + Vector3.UP * 1.5; var v := Vector3(0, 6, -14.2); s.request(1, "throw", [at, v]); ok(got == [["thrown", [2, 1, at, v], 0]] and clean.call(b) and b.pos == at, "thrown as asked: %s" % [got])
	b.pos = a.pos; got.clear(); s.request(1, "lift", [2]); ok(b.on == -1, "no rest after a throw"); s.request(1, "throw", [a.pos + Vector3(500, 0, 0), Vector3(900, 900, 0)]); var d: Array = of.call("thrown")[0]; ok(d[2].distance_to(a.pos) < 4.01 and d[3].is_equal_approx(Vector3(20, 10, 0)), "no throw across the map: %s" % [d])
	b.pos = a.pos; s.request(1, "lift", [2]); got.clear(); s.request(1, "throw", [at, Vector3(3, -9, 0)]); ok(of.call("thrown")[0][3] == Vector3(3, 0, 0), "never into the ground")
	for junk in [[], ["x"], [at], [at, "x"], [Vector3.INF, v], [at, Vector3(NAN, 0, 0)], [at, null]]: b.pos = a.pos; s.request(1, "lift", [2]); got.clear(); s.request(1, "throw", junk); ok(b.on == -1 and got.is_empty(), "nonsense: %s" % [junk])
	# set down
	for junk in [[], ["x"], [Vector3.INF]]: s.request(1, "set_down", junk); ok(b.on == -1, "nonsense: %s" % [junk])
	s.request(1, "set_down", [a.pos + Vector3(0, 0, 1)]); ok(clean.call(b) and b.pos == a.pos + Vector3(0, 0, 1) and got == [["rests", [2, 6.0], 0]], "set down just there, and all hear of the rest: %s" % [got]); s.request(1, "lift", [2]); ok(b.on == 0, "that is a rest too, or eight seconds would have no end"); run(s, 5.8); s.request(1, "lift", [2]); ok(b.on == 0, "just as long"); run(s, 0.4); s.request(1, "lift", [2]); ok(b.on == -1, "and up again"); s.request(1, "set_down", [a.pos + Vector3(0, 0, 300)]); ok(b.on == 0 and b.pos.distance_to(a.pos) < 4.01, "not far away"); run(s, 6.2)
	# who may not be lifted
	b.pos = a.pos + Vector3(4.4, 0, 0); s.request(1, "lift", [2]); ok(b.on == 0, "out of reach"); b.pos = a.pos + Vector3(2, 0, 0)
	for junk in [[], ["x"], [9], [0], [-2], [null], [2.5]]: s.request(1, "lift", junk); ok(clean.call(a) and clean.call(b) and clean.call(c), "nonsense: %s" % [junk])
	for q in [1, 2]:
		s.request(q, "fair", [false]); s.request(1, "lift", [2]); ok(b.on == 0, "%d has opted out" % q); s.request(q, "fair", [true]); s.request(1, "lift", [2]); ok(b.on == -1, "and in again"); s.request(q, "fair", [false]); s.tick(); ok(clean.call(b), "opting out frees"); s.request(q, "fair", [true])
	var h := s.spawn("harvester", Vector2(60, 60)); h.maxhp = 600.0; h.hp = 600.0
	for q: Sim.P in [a, b]: q.vehicle = h.id; s.request(1, "lift", [2]); ok(b.on == 0, "not with a vehicle"); q.vehicle = 0; q.worm = 77; s.request(1, "lift", [2]); ok(b.on == 0, "nor a serpent"); q.worm = 0; s.seats.hold(q, h.id, 0); var from: int = q.on; s.request(1, "lift", [2]); ok(q.on == from and s.seats.held_by(-1).is_empty(), "nor from a seat"); s.seats.let_go(q); q.pos = s.terrain.at(Vector2(70, 70))
	# hit, fallen, gone
	for q: Sim.P in [a, b]: s.request(1, "lift", [2]); ok(b.on == -1, "up"); s.harm.take_hit(q, 5.0, Vector2.ZERO, true, "parry"); ok(b.on == -1, "a parry hurts nobody"); s.harm.take_hit(q, 5.0, Vector2.ZERO, true, ""); s.tick(); ok(clean.call(a) and clean.call(b), "%s is hit: both stand" % q.name)
	s.request(1, "lift", [2]); s.harm.kill_player(a); s.tick(); ok(clean.call(a) and clean.call(b), "the carrier fell"); s.request(1, "lift", [2]); s.request(2, "lift", [1]); ok(a.on == 0 and b.on == 0, "nobody lifts the fallen for fun, nor do they lift"); s.request(1, "wake", []); run(s, 9.0)
	a.pos = b.pos; s.request(1, "lift", [2]); for i in 6: s.request(2, "kick", [])
	run(s, 6.2); s.request(1, "lift", [2]); s.leave(1); s.tick(); ok(clean.call(b), "the carrier left"); a = s.join(1, "A"); a.pos = b.pos; s.request(1, "lift", [2]); s.request(1, "throw", [a.pos, v]); s.request(1, "lift", [2]); s.leave(2); s.tick(); ok(s.seats.held_by(-1).is_empty(), "the carried left")
	for k in ["chain", "rest", "row", "blame", "gone"]: ok(part.get(k).is_empty(), "nothing is kept of them in " + k)
	# help is no prank
	b = s.join(2, "B"); b.pos = a.pos; s.request(2, "fair", [false]); s.harm.kill_player(b); b.dead = 1e9; ok(part.lift(a, b, true) and b.on == -1 and b.seat == Sim.HELPED, "the fallen are carried home, whatever they think of pranks"); got.clear(); for i in 9: s.request(2, "kick", [])
	run(s, 60.0); ok(b.on == -1 and of.call("kicked").is_empty() and of.call("loose").is_empty(), "as far as it takes"); s.request(1, "throw", [a.pos, v]); ok(b.on == -1, "and never thrown"); s.request(1, "set_down", [a.pos]); ok(b.on == 0 and not part.rest.has(2), "but set down, and help needs no rest"); c.pos = a.pos + Vector3(9, 0, 0); ok(not part.lift(a, c, true) and part.lift(a, b, true), "not from afar"); s.seats.let_go(b)
	ok(part.keep().is_empty() and not s.to_save().parts.has("carry"), "nothing of it is saved")
## Twenty pieces of silver for a friend, once in two minutes, and they come back with everything they had.
## A prank says who did it, by name, to everybody, once. Help and what is refused say nothing.
func test_carry_news() -> void:
	var got := []; var news := []; var s := carriers(got, news); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry; var v := Vector3(0, 6, 0)
	s.request(1, "lift", [2]); ok(news == [["toast", ["A picked up B", "info"], 0]], "both names, to everybody, in the quiet list: %s" % [news])
	s.request(1, "lift", [2]); s.request(3, "lift", [2]); s.request(2, "lift", [1]); s.request(1, "throw", [a.pos, v]); s.request(2, "lay", []); ok(news.size() == 1 and b.on == 0, "nothing more for the throw, the stream or who came too late")
	for i in 5: b.pos = a.pos; s.request(1, "lift", [2]); s.request(1, "throw", [a.pos, v])
	ok(news.size() == 1, "caught and thrown again and again: said once"); b.pos = a.pos; s.request(3, "lift", [2]); ok(news.size() == 2 and news[1][1][0] == "C picked up B", "somebody else is news"); s.request(3, "throw", [a.pos, v])
	run(s, 6.2); b.pos = a.pos; s.request(1, "lift", [2]); ok(news.size() == 3, "and so is the same one after the rest"); s.request(1, "set_down", [a.pos]); s.request(1, "lift", [2]); ok(b.on == 0 and news.size() == 3, "not while they rest"); run(s, 6.2)
	s.request(2, "fair", [false]); s.request(1, "lift", [2]); s.request(2, "fair", [true]); s.rules.pranks = false; s.request(1, "lift", [2]); s.rules.pranks = true; b.pos = a.pos + Vector3(9, 0, 0); s.request(1, "lift", [2]); s.request(1, "lift", [9]); ok(b.on == 0 and news.size() == 3, "nor for who opted out, a world without pranks, or who is far away")
	b.pos = a.pos; ok(part.lift(a, b, true) and news.size() == 3, "help is no prank"); s.seats.let_go(b); s.request(1, "lift", [2]); ok(news.size() == 4, "a prank again"); s.leave(1); ok(part.told.keys() == [[3, 2]], "nothing is kept of who left: %s" % [part.told])
## Lifted again within C.rest after a throw, by whomever: that is one prank, or two friends could keep a third in the air for ever.
func test_carry_chain() -> void:
	var C := Data.CARRY; var got := []; var news := []; var s := carriers(got, news); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry; var v := Vector3(0, 6, 0); var fall := 1.1   # so long a throw from the shoulder is in the air
	var of := func(m: String) -> Array: return got.filter(func(g): return g[0] == m).map(func(g): return g[1])
	var up := func(by: int) -> bool: b.pos = a.pos; s.request(by, "lift", [2]); return b.on == -by
	# as fast as they can for a minute: [longest stretch in somebody's hands or in the air, shortest freedom between two such, lifts]
	var minute := func(who: Array, hold: float) -> Array:
		var from := s.time; var stuck := -1.0; var free := s.time; var down := 0.0; var r := [0.0, 1e9, 0]; var next := 0; var since := 0.0
		while s.time < from + 60.0:
			if b.on < 0 and s.time - since >= hold: s.request(-b.on, "throw", [a.pos + Vector3.UP * 1.5, v]); down = s.time + fall
			elif b.on == 0 and s.time >= down and up.call(who[next % who.size()]):
				next += 1; r[2] += 1; since = s.time
				if stuck < 0.0: stuck = s.time; if r[2] > 1: r[1] = minf(r[1], s.time - free)
			run(s, 0.1)
			# free is who stands for a second and nobody has them again
			if stuck >= 0.0 and b.on == 0 and s.time >= down + 1.0: free = maxf(down, since); r[0] = maxf(r[0], free - stuck); stuck = -1.0
		if stuck >= 0.0: r[0] = maxf(r[0], s.time - stuck)
		return r
	for who in [[1, 3], [1]]:
		for hold in [0.0, 0.5, 2.0]:
			var r: Array = minute.call(who, hold); ok(r[2] > 3 and r[0] <= C.most + fall + 0.3 and r[1] >= C.rest - fall - 0.3, "%s, a throw every %.1f s for a minute: at most %.1f s without freedom, then at least %.1f s of it, %d lifts" % [who, hold, r[0], r[1], r[2]]); run(s, 14.0)
	# the time runs on from the first lift, in the air as well, and the kicks add up
	got.clear(); ok(up.call(1), "up"); for i in 3: s.request(2, "kick", [])
	run(s, 1.0); s.request(1, "throw", [a.pos, v]); run(s, 3.0); news.clear(); ok(up.call(3) and news.size() == 1 and news[0][1][0] == "C picked up B", "somebody else in the same prank is news"); s.request(2, "kick", []); s.request(2, "kick", []); ok(b.on == -3 and of.call("kicked").back() == [2, 5], "the kicks go on: %s" % [of.call("kicked")]); s.request(2, "kick", []); ok(b.on == 0 and of.call("loose") == [[2]], "the sixth of them all frees"); run(s, 5.8); ok(not up.call(1), "a rest after it"); run(s, 0.4)
	got.clear(); ok(up.call(1), "a new one"); s.request(2, "kick", []); ok(of.call("kicked") == [[2, 1]], "from the first kick: %s" % [of.call("kicked")]); run(s, 1.0); s.request(1, "throw", [a.pos, v]); run(s, 3.0); ok(up.call(3), "caught"); run(s, 3.8); ok(b.on == -3, "7.8 s after the first lift"); run(s, 0.4); ok(b.on == 0 and of.call("loose") == [[2]], "8 s, whoever holds them"); run(s, 6.2)
	# thrown just before the end: nobody until the rest after that throw is over. Who joins late is told as well
	ok(s.parts.carry.state().is_empty() and up.call(1), "forgotten, and up"); run(s, 7.5); s.request(1, "throw", [a.pos, v]); ok(up.call(3), "a last time"); s.request(3, "throw", [a.pos, v]); run(s, 0.8); ok(not up.call(1) and not up.call(3), "8 s are over")
	var told: Dictionary = s.views.welcome(4).stats.parts.carry; ok(told.get("rest", [[0, 0.0]])[0][0] == 2 and absf(told.get("rest", [[0, 0.0]])[0][1] - 5.2) < 0.2 and not told.has("chain"), "who, and how long yet: %s" % [told])
	c_help(s, part, a, b); run(s, 4.9); ok(not up.call(1), "not before 6 s"); run(s, 0.5); ok(up.call(1), "and then again"); s.request(1, "throw", [a.pos, v]); run(s, 6.2); ok(part.chain.is_empty(), "nothing is kept")
	# a blow or opting out in between ends no prank, or it would start anew
	ok(up.call(1), "up"); run(s, 7.0); s.harm.take_hit(b, 1.0, Vector2.ZERO, true, ""); ok(b.on == 0 and up.call(3), "hit and lifted again"); run(s, 1.2); ok(b.on == 0 and of.call("loose").size() > 0 and not up.call(1), "the same 8 s"); run(s, 6.2)
	# a throw the host refuses is answered, or the thrower would watch it to its end
	ok(up.call(1), "up"); got.clear(); s.harm.take_hit(b, 1.0, Vector2.ZERO, true, ""); s.request(1, "throw", [a.pos, v, 2]); ok(of.call("missed") == [[2]] and got.filter(func(g): return g[0] == "missed")[0][2] == 1 and of.call("thrown").is_empty(), "told that it never was: %s" % [got])
	got.clear(); ok(up.call(1), "up again"); s.request(1, "throw", [a.pos, v, 3]); ok(b.on == -1 and of.call("missed") == [[3]], "another one than they think"); s.request(1, "throw", [a.pos, v, 2]); ok(b.on == 0 and of.call("thrown").size() == 1, "the right one")
## The rest after a prank doubles with every one that follows within a minute. However many want it, and however they do it, nobody loses an evening to them.
func test_carry_rests() -> void:
	var C := Data.CARRY; var got := []; var s := carriers(got, [], false); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry; var spot := a.pos; s.join(4, "Dan")
	var up := func(by: int) -> bool: b.pos = a.pos; s.players[by].pos = a.pos; s.request(by, "lift", [2]); return b.on == -by
	var strike := func(by: int) -> bool:
		for i in [1, 3, 4]: s.players[i].pos = spot + (Vector3.ZERO if i == by else Vector3(0.3 * (i - 2), 0, 0.5))
		b.pos = spot + Vector3(0, 0, -1); got.clear(); s.request(by, "smite", [0.0, [], []]); return got.any(func(g): return g[0] == "smitten" and g[2] == 2)
	# seconds of rest until somebody has them again
	var till := func(what: Callable) -> float:
		var from := s.time; while s.time < from + 130.0 and not what.call(1): run(s, 0.1)
		return s.time - from
	var put := func() -> void: s.request(1, "set_down", [b.pos])
	ok(up.call(1), "up"); for count in [6, 12, 24, 48, 96, 96]: put.call(); ok(absf(part.state().rest[0][1] - count) < 0.01 and s.views.welcome(4).stats.parts.carry.rest[0] == part.state().rest[0] and absf(got.filter(func(g): return g[0] == "rests" and g[1][0] == 2 and g[2] == 0).back()[1][1] - count) < 0.01, "all are told of %d s: %s" % [count, part.state()]); var t: float = till.call(up); ok(absf(t - count) < 0.21, "%d s of rest: %.1f" % [count, t])
	put.call(); run(s, 96.0 + 59.0); ok(up.call(1), "59 s of peace"); put.call(); ok(absf(till.call(up) - 96.0) < 0.21, "are not enough"); put.call(); run(s, 96.0 + 60.1); ok(up.call(1), "after a minute"); put.call(); ok(absf(till.call(up) - 6.0) < 0.21, "it begins at 6 s again"); part.row.clear(); part.rest.clear()
	# whatever ends it: the kicks, the time, a throw nobody follows, a blow, the sale, a chariot or a serpent, which only count
	var ends := {kicks = func(): for i in C.kicks: s.request(2, "kick", []), time = func(): run(s, C.most + 0.1), thrown = func(): s.request(1, "throw", [a.pos, Vector3.UP * 6.0]); run(s, C.rest + 0.1)}
	if b.on == 0: up.call(1)
	for k: String in ends:
		ends[k].call(); ok(b.on == 0 and part.row[2][0] == 1, "%s: one rest: %s" % [k, part.row]); till.call(up)
		put.call(); ok(part.row[2][0] == 2, "and two"); part.row.clear(); part.rest.clear(); up.call(1)
	put.call(); part.row.clear(); part.rest.clear(); part.count(b); run(s, C.rest + 0.1); ok(part.row[2][0] == 1 and not part.weary(b), "counted, and free after 6 s"); part.count(b); run(s, C.rest + 0.1); ok(part.row[2][0] == 2 and part.weary(b), "but not the next time"); run(s, 5.7); ok(part.weary(b), "until 12 s"); run(s, 0.4); ok(not part.weary(b), "are over")
	# nobody was lifted: blows alone
	part.row.clear(); part.rest.clear(); part.chain.clear(); ok(strike.call(1), "struck"); run(s, 6.1); ok(strike.call(3), "one blow, six seconds"); run(s, 6.1); ok(part.weary(b) and not strike.call(4), "then twelve"); run(s, 5.7); ok(not strike.call(4), "all of them"); run(s, 0.4); ok(strike.call(4), "and over")
	# help is no prank and asks for no rest
	part.row.clear(); part.rest.clear(); part.chain.clear(); b.pos = a.pos; a.pos = spot; ok(part.lift(a, b, true) and part.chain.is_empty(), "borne"); run(s, 3.0); s.request(1, "set_down", [b.pos]); ok(part.row.is_empty() and part.rest.is_empty(), "and nothing counted")
	# sold: from the landing on
	var tower := s.fac.add("seller", Vector2i(40, 40), 0); up.call(1); put.call(); rested_(part); up.call(1); b.pos = s.terrain.at(tower.center() + Vector2(6, 0)); s.request(1, "throw", [a.pos, Vector3.UP]); b.pos = s.terrain.at(tower.center() + Vector2(6, 0)); s.request(2, "sell", [tower.id]); ok(part.gone.has(2), "sold"); run(s, C.gone + 0.05)
	ok(part.row[2][0] == 2 and absf(part.rest[2] - s.time - C.fall - 12.0) < 0.15, "one prank with the throw before it, and the rest begins on the ground: %s, %.1f" % [part.row, part.rest[2] - s.time])
## Going does not shorten a rest, nor does a save, a garden further on or a prank that was going on.
func test_carry_rests_stay() -> void:
	var got := []; var s := carriers(got, [], false); s.leave(2); var id := "00112233445566aa"; var b := s.join(2, "Bo", id); var a: Sim.P = s.players[1]; var part = s.parts.carry; b.fair = true; run(s, 0.1)
	var put := func() -> void: b.pos = a.pos; s.request(1, "lift", [2]); s.request(1, "set_down", [b.pos])
	for i in 3: put.call(); rested_(part)
	put.call(); run(s, 8.0); s.leave(2); ok(not part.rest.has(2), "gone"); run(s, 10.0); b = s.join(5, "Bo", id); b.fair = true; ok(absf(part.rest[5] - s.time - 30.0) < 0.2 and part.row[5][0] == 4 and part.weary(b), "18 of 48 s later: %s" % [part.state()]); ok(s.views.welcome(5).stats.parts.carry.rest[0][0] == 5, "and who comes hears it")
	b = s.join(6, "Bo", id); ok(part.rest.has(6) and not part.rest.has(5), "their game crashed and nobody had noticed")
	var o := again_(s); var p := o.join(9, "Bo", id); ok(absf(o.parts.carry.rest.get(9, 0.0) - o.time - 30.0) < 0.2 and o.parts.carry.row[9][0] == 4, "saved: %s" % [o.parts.carry.state()]); var no := o.join(10, "Cy"); ok(not o.parts.carry.weary(no) and o.parts.carry.weary(p), "theirs alone")
	var world: Sim = s.parts.flood.heir(); world.join(6, "Bo", "", s.players[6]); ok(absf(world.parts.carry.rest.get(6, 0.0) - world.time - 30.0) < 0.2, "in the next garden, too")
	# in the middle of it
	part.row.clear(); part.rest.clear(); b = s.players[6]; b.fair = true; b.pos = a.pos; s.request(1, "lift", [6]); ok(b.on == -1, "up"); run(s, 1.0); s.leave(6); b = s.join(7, "Bo", id); ok(absf(part.rest.get(7, 0.0) - s.time - 6.0) < 0.2, "out of a prank: %s" % [part.state()])
	run(s, 70.0); s.leave(7); ok(part.keep().is_empty(), "and nothing is kept for ever: %s" % [part.keep()])
	for bad in [{away = 3}, {away = {x = 1}}, {away = {x = [1]}}, {away = {x = [INF, NAN, 3]}}, {away = {x = [1e9, 99, 1e9]}}, {away = {3: [1.0, 1, 1.0]}}]: part.take(bad); part.away.clear()
	part.take({away = {b.id: [1e9, 99, 1e9]}}); b = s.join(8, "Bo", id); ok(part.rest.get(8, 0.0) <= s.time + 96.0, "no save makes anybody untouchable")
## Whoever plays keeps the six seconds, and what happens in a game counts for nothing outside it. Nor does the time in there: what was left of a rest
## is left after it, and so is what was left of the minute of peace.
func test_carry_rests_play() -> void:
	var s := seventh(3); var part = s.parts.carry; for p: Sim.P in s.players.values(): p.fair = true
	var b: Sim.P = s.players[2]
	var put := func(s_: Sim) -> bool: var a: Sim.P = s_.players[1]; var q: Sim.P = s_.players[2]; q.pos = a.pos; s_.request(1, "lift", [2]); var was := q.on == -1; s_.request(1, "set_down", [q.pos]); return was
	for i in 4: ok(put.call(s), "a prank before it"); rested_(part)
	ok(put.call(s) and part.rest[2] - s.time > 90.0, "a long rest"); var row: Array = part.row[2].duplicate(); var from := s.time; play(s, "hide"); from += Data.GAMES.soon; ok(not part.weary(b), "in the game it is six seconds")
	for i in 3: ok(put.call(s) and absf(part.rest[2] - s.time - 6.0) < 0.01, "as before, and six again: %.1f" % (part.rest[2] - s.time)); run(s, 6.2)
	ok(part.row[2][0] == row[0], "none of it is counted: %s" % [part.row]); var had: float = row[1] - from; var left := func(s_: Sim, k: int) -> float: return s_.parts.carry.rest.get(k, 0.0) - s_.time
	var o := again_(s); var c := o.join(2, "B"); ok(absf(o.parts.carry.rest.get(2, 0.0) - o.time - had) < 0.3 and o.parts.carry.weary(c), "a save in the middle of it has all that was left: %s of %.1f" % [o.parts.carry.state(), had])
	run(s, 100.0); s.request(2, "game_leave", []); run(s, 0.1); ok(absf(left.call(s, 2) - had) < 0.4 and part.weary(b) and not put.call(s), "and so have they after it: %.1f of %.1f s" % [left.call(s, 2), had])
	run(s, had + 0.3); ok(put.call(s) and part.row[2][0] == row[0] + 1 and left.call(s, 2) > 95.0, "then the row goes on: %s" % [part.row])
	# gone in the middle of a game, and a minute of peace that a game interrupts
	s = seventh(3); part = s.parts.carry; for p: Sim.P in s.players.values(): p.fair = true
	put.call(s); rested_(part); put.call(s); rested_(part); put.call(s); play(s, "hide"); run(s, 30.0); s.leave(2); b = s.join(4, "B"); b.fair = true; ok(left.call(s, 4) > 19.5, "who goes keeps it as well: %.1f" % left.call(s, 4))
	s = seventh(3); part = s.parts.carry; for p: Sim.P in s.players.values(): p.fair = true
	put.call(s); run(s, 36.0); play(s, "hide"); run(s, 50.0); s.request(2, "game_leave", []); run(s, 1.0); put.call(s); ok(part.row[2][0] == 2, "half a minute of peace before the game is not a whole one after it: %s" % [part.row])
## What it comes to: three against one who does nothing, and two who like it.
func test_carry_evening() -> void:
	for hold in [99.0, 2.0, 0.5]:
		var world := carriers([], [], false); var ada: Sim.P = world.players[1]; var bo: Sim.P = world.players[2]; world.join(4, "Dan"); world.players[4].fair = true; var held := 0.0; var since := 0.0; var down := -1.0; var lifts := 0
		while world.time < 600.0:
			if bo.on < 0 and world.time - since >= hold: world.request(-bo.on, "throw", [ada.pos, Vector3(0, 6, 0)]); down = world.time + 1.1
			for by in [1, 3, 4]:
				if bo.on == 0 and world.time >= down: world.players[by].pos = ada.pos; bo.pos = ada.pos; world.request(by, "lift", [2]); if bo.on: since = world.time; lifts += 1
			held += 0.1 if bo.on < 0 or world.time < down else 0.0; world.tick()
		print("  three against one, thrown after %.1f s: held for %.0f of 600 s, %d lifts" % [hold, held, lifts]); ok(held > 30.0 and held < 110.0, "well under a fifth: %.0f s" % held)
	var s := carriers([], [], false); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var throws := 0; var next := 0.0
	while s.time < 300.0:
		if s.time >= next: for q in [[a, b], [b, a]]:
			if a.on == 0 and b.on == 0: q[1].pos = q[0].pos; s.request(q[0].peer, "lift", [q[1].peer]); if q[1].on: s.tick(); s.request(q[0].peer, "throw", [q[0].pos, Vector3(0, 6, 0)]); throws += 1; next = s.time + 2.5; break
		s.tick()
	print("  two friends, turn about: %d throws in 5 minutes" % throws); ok(throws > 20, "%d throws" % throws)
## A lift and a throw between two ticks counts as well, or whoever is quick enough starts anew every time.
## Whoever is lifted with the stone in hand keeps it, whatever happens to them, until somebody throws them.
func test_carry_stone() -> void:
	var got := []; var s := carriers(got); var b: Sim.P = s.players[2]; var t = s.parts.tablets; Stage.belt(s, "belt1", Vector2i(200, 0), Vector2i(202, 0)); t._add(Pattern.take(s.fac, Rect2i(200, 0, 3, 1)), "A")
	var broke := func() -> int: return got.filter(func(g): return g[0] == "tablet_broke").size()
	s.request(2, "tablet_up", [1]); ok(t.up == {2: 1}, "in their hands"); s.request(1, "lift", [2]); run(s, 1.0); ok(b.on == -1 and t.up == {2: 1}, "on a shoulder they still hold it"); s.request(1, "set_down", [b.pos]); run(s, 0.5); ok(b.on == 0 and t.up == {2: 1} and t.list[0].whole and broke.call() == 0, "set down gently they keep it")
	run(s, 6.0); s.request(1, "lift", [2]); run(s, 0.5); s.request(1, "throw", [b.pos, Vector3(0, 6, -11), 2]); ok(t.up.is_empty() and not t.list[0].whole and broke.call() == 1, "thrown it breaks: %s, %d" % [t.up, broke.call()]); run(s, 1.0); ok(broke.call() == 1, "once")
	run(s, 6.0); t.list[0].whole = true; s.request(2, "tablet_up", [1]); s.request(1, "lift", [2]); run(s, 0.5); for i in Data.CARRY.kicks: s.request(2, "kick", [])
	run(s, 0.5); ok(b.on == 0 and t.up == {2: 1} and t.list[0].whole, "who breaks free keeps it"); run(s, 6.0); s.request(1, "lift", [2]); run(s, 0.3); var count: int = broke.call(); s.harm.kill_player(b); run(s, 0.3); ok(b.on == 0 and t.up.is_empty() and not t.list[0].whole and broke.call() == count + 1, "who falls up there breaks it, once: %d" % (broke.call() - count))
func test_carry_quick() -> void:
	var C := Data.CARRY; var s := carriers([]); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry; var from := s.time; var last := from; var by := 1; var count := 0; var most := 0.0; var free := s.time
	while s.time < from + 60.0:
		b.pos = a.pos; s.request(by, "lift", [2])
		if b.on:
			if s.time - last > 3.0: free = s.time
			last = s.time; most = maxf(most, last - free); s.request(by, "throw", [a.pos, Vector3(0, 6, 0), 2]); by = 4 - by; count += 1
		run(s, 0.9)
	ok(count > 20 and most <= C.most, "thrown %d times in a minute, before any tick: %.1f s in one go" % [count, most])
	# help is no part of the prank: neither does its time count, nor does it end
	run(s, 14.0); var up := func(q: int) -> bool: b.pos = a.pos; s.request(q, "lift", [2]); return b.on == -q
	ok(up.call(1), "up"); run(s, 2.0); s.request(2, "kick", []); s.request(1, "throw", [a.pos, Vector3(0, 6, 0)]); run(s, 1.0); b.pos = a.pos; ok(part.lift(a, b, true), "help"); run(s, 20.0)
	var told: Array = part.state().chain[0]; ok(absf(told[1] - 3.0) < 0.2 and told[2] == 1 and absf(told[3] - 5.0) < 0.2, "after 20 s of help it stands where it stood: %s" % [told]); s.request(1, "set_down", [a.pos]); ok(up.call(3), "lifted again"); run(s, 4.8); ok(b.on == -3, "7.8 s without the help"); run(s, 0.4); ok(b.on == 0 and not up.call(1), "8 s: free")
## Help in the middle of it is still help.
func c_help(s: Sim, part: Part, a: Sim.P, b: Sim.P) -> void: b.pos = a.pos; ok(part.lift(a, b, true), "help comes at any time"); s.request(1, "set_down", [a.pos]); ok(b.on == 0, "and is over when they are set down")
func test_sold() -> void:
	var got := []; var s := carriers(got); var told := Probe_.new(); s.add_part("probe", told); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry
	var of := func(msg: String) -> Array: return got.filter(func(g): return g[0] == msg).map(func(g): return g[1])
	var heard := func() -> Array: return of.call("toast").map(func(t): return t[0])
	var tower := s.fac.add("seller", Vector2i(40, 40), 0); var mast := s.fac.add("mast", Vector2i(30, 45), 0); s.fac.add("mast", Vector2i(60, 60), 0); var crate := s.fac.add("crate", Vector2i(48, 40), 0); var near := s.terrain.at(tower.center() + Vector2(6, 0)); var v := Vector3(0, 6, 5)
	var silver: int = Data.CARRY.silver; b.pack = {plate = 7}; b.pos = a.pos; s.request(1, "lift", [2]); s.request(1, "throw", [a.pos, v]); ok(told.told.back() == ["thrown", "A", ["B"]], "who threw whom"); b.pos = near; got.clear(); var had := s.credits; var from := s.time
	for junk in [[], ["x"], [999], [null], [crate.id], [mast.id]]: s.request(2, "sell", junk); ok(got.is_empty() and s.credits == had, "nonsense: %s" % [junk])
	b.pos = s.terrain.at(tower.center() + Vector2(14.1, 0)); s.request(2, "sell", [tower.id]); ok(got.is_empty(), "from 10 m away"); b.pos = near; b.dead = 5.0; s.request(2, "sell", [tower.id]); b.dead = 0.0; s.seats.hold(b, -1, 0); s.request(2, "sell", [tower.id]); s.seats.let_go(b, near); b.vehicle = 9; s.request(2, "sell", [tower.id]); b.vehicle = 0; ok(got.is_empty() and s.credits == had, "not the fallen, the carried nor who drives")
	s.request(2, "sell", [tower.id]); ok(s.credits == had + silver and silver == 20, "twenty for the crew"); ok(of.call("sold") == [[2, "A", tower.id]] and heard.call() == ["And A sold B for twenty pieces of silver."] and of.call("ach").is_empty(), "everybody hears who did it: %s" % [got]); ok(got.all(func(g): return g[2] == 0), "everybody"); ok(told.told.back() == ["friend_sold", "A", ["B"]], "worth telling")
	s.request(2, "sell", [tower.id]); a.pos = near; s.request(1, "lift", [2]); s.request(2, "lift", [1]); ok(of.call("sold").size() == 1 and of.call("spat").is_empty() and b.on == 0 and a.on == 0, "whoever is gone is gone"); got.clear()
	# nothing reaches them on the way, whatever their own machine thinks
	for how in ["", "block", "parry"]: s.harm.take_hit(b, 60.0, Vector2.ZERO, false, how)
	s.request(2, "took", [400.0, Vector2.ZERO, true, ""]); s.harm.hurt_player(b, 400.0, Vector2.ZERO); s.trust = true; s.harm.hurt_player(b, 400.0, Vector2.ZERO); s.trust = false
	ok(b.hp == Data.PLAYER_HP and b.dead == 0.0 and b.parries == 0 and b.pack == {plate = 7} and got.is_empty(), "nobody is hurt on the way: %s" % [got])
	run(s, 2.8); ok(of.call("thrown").is_empty(), "for three seconds"); run(s, 0.4); var m := mast.center(); var top := Vector3(m.x, s.terrain.height(m.x, m.y) + 60.0, m.y); ok(of.call("thrown") == [[2, 0, top, Vector3.ZERO]] and b.pos == top, "out of the sky over the first mast: %s" % [got]); ok(b.pack == {plate = 7} and b.hp == Data.PLAYER_HP, "with all they had"); s.harm.take_hit(b, 5.0, Vector2.ZERO, true, ""); ok(b.hp == Data.PLAYER_HP - 5.0, "and then the world is as hard as ever"); b.hp = Data.PLAYER_HP; ok(told.told.back()[0] == "friend_sold", "nobody threw them")
	# once in two minutes, whoever they are by then
	b.pos = near; got.clear(); run(s, from + 60.0 - s.time); had = s.credits; s.request(2, "sell", [tower.id]); ok(of.call("spat") == [[tower.id]] and got[-1][2] == 2 and s.credits == had, "spat out: %s" % [got]); s.leave(2); b = s.join(2, "B"); b.pos = near; got.clear(); s.request(2, "sell", [tower.id]); ok(of.call("spat").size() == 1 and of.call("sold").is_empty(), "coming back makes nobody new")
	a.pos = near; s.request(1, "lift", [2]); s.request(1, "set_down", [near]); run(s, from + 119.0 - s.time); got.clear(); had = s.credits; s.request(2, "sell", [tower.id]); ok(of.call("spat").size() == 1 and s.credits == had, "not after 119 s"); run(s, from + 121.0 - s.time); had = s.credits; s.request(2, "sell", [tower.id]); ok(s.credits == had + silver and of.call("sold") == [[2, "A", tower.id]], "after 121 s, and whoever set them down did it")
	run(s, 125.0); b.pos = near; got.clear(); s.request(2, "sell", [tower.id]); ok(of.call("sold") == [[2, "", tower.id]] and heard.call() == ["And they sold B for twenty pieces of silver."], "the blame is two minutes old: %s" % [got]); ok(told.told.back() == ["friend_sold", "", ["B"]], "nobody's deed")
	# oneself
	run(s, 130.0); b.pos = a.pos; s.request(1, "lift", [2]); s.request(1, "throw", [a.pos, v]); s.request(2, "lay", []); b.pos = near; got.clear(); s.fac.remove(mast); for x: Factory.B in s.fac.machines.duplicate(): if x.type == "mast": s.fac.remove(x)
	s.request(2, "sell", [tower.id]); ok(of.call("sold") == [[2, "", tower.id]] and got.any(func(g): return g == ["ach", "self_sold", 2]), "a deed of one's own"); run(s, 3.2); var o := s.home(); ok(of.call("thrown") == [[2, 0, Vector3(o.x, s.terrain.height(o.x, o.y) + 60.0, o.y), Vector3.ZERO]], "without a mast above home: %s" % [of.call("thrown")])
	# whoever falls or leaves meanwhile, and whoever they had on their shoulder
	run(s, 130.0); var c: Sim.P = s.players[3]; b.pos = near; c.pos = near; s.request(2, "lift", [3]); ok(c.on == -2, "up"); s.request(2, "sell", [tower.id]); ok(c.on == 0, "nobody is sold along with them"); got.clear(); s.harm.kill_player(b); run(s, 4.0); ok(of.call("thrown").is_empty() and part.gone.is_empty(), "the fallen stay where they are")
	c.pos = near; s.request(3, "sell", [tower.id]); s.leave(3); run(s, 4.0); ok(of.call("thrown").is_empty() and part.gone.is_empty(), "who left does not come down")
	# the way home is no part of the rest, and another name earns nothing new
	b = s.join(2, "Zadok"); b.pos = near; a.pos = near; s.request(2, "sell", [tower.id]); ok(part.gone.has(2), "sold"); run(s, Data.CARRY.gone + 0.1); from = s.time + Data.CARRY.fall; ok(part.gone.is_empty(), "on the way down")
	for q in [["in the air", -0.2], ["when they land", 0.1], ["5.7 s after it", 5.7]]: run(s, from + q[1] - s.time); b.pos = near; s.request(1, "lift", [2]); ok(b.on == 0, "nobody lifts them " + q[0])
	run(s, 0.6); s.request(1, "lift", [2]); ok(b.on == -1, "after 6 s on the ground they do"); s.seats.let_go(b); s.leave(2); got.clear(); had = s.credits
	for called in ["D", "E", "F"]:
		s.trust = true; var id := "%016x" % 5; var d := s.join(7, called, id); d.pos = near; s.request(7, "sell", [tower.id]); s.leave(7)
	ok(of.call("sold").size() == 1 and of.call("spat").size() == 2, "three names on one machine are sold once: %d" % of.call("sold").size())
	for called in ["G", "H"]: var d := s.join(7, called, "%016x" % (9 + called.unicode_at(0))); d.pos = near; s.request(7, "sell", [tower.id]); s.leave(7)
	ok(of.call("sold").size() == 3, "two people are two")
## The jawbone. Ada stands 2 m south of Bo and looks at him, on open rock.
func smiters(got: Array) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.emit = func(m, d, p = 0): if m == "smitten" or m == "toast" and "jawbone" in d[0]: got.append([m, d, p])
	s.join(1, "Ada").pos = s.terrain.at(Vector2(60, 60)); s.join(2, "Bo").pos = s.terrain.at(Vector2(60, 58)); s.add_part("calm", Calm_.new()); got.clear(); return s
func test_jawbone() -> void:
	var got := []; var s := smiters(got); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var told := Probe_.new(); s.add_part("probe", told); var bone: Jawbone = s.parts.jawbone; b.pack = {plate = 3}
	s.request(1, "smite", [0.0, [], []]); var v: Vector3 = got[0][1][2]
	ok(got[0][0] == "smitten" and got[0][2] == 2 and is_equal_approx(Vector2(v.x, v.z).length(), 14.0) and v.y == 8.0 and v.z < 0.0, "14 away and 8 up"); ok(got[0][1][0] == 1 and got[0][1][1] == a.p2() and not got[0][1][3], "and who it was: %s" % [got[0]])
	ok(got[1][1][0] == "Ada smote Bo with the jawbone of an ass." and got[1][2] == 0 and b.hp == 100.0 and b.pack == {plate = 3}, "said by name to everybody, unhurt"); ok(s.views.slow_state().parts.jawbone == {rest = [[2, 5.0]]}, "nobody is shown a blow that will not come: %s" % [s.views.slow_state().parts.get("jawbone")]); ok(told.told.slice(-2) == [["swung", "Ada", [0.0]], ["smote", "Ada", ["Bo"]]], "worth telling: %s" % [told.told])
	got.clear(); run(s, 4.0); s.request(1, "smite", [0.0, [], []]); ok(got.is_empty() and told.told.back()[0] == "swung", "five seconds of rest"); run(s, 1.2); ok(not s.views.slow_state().parts.has("jawbone"), "over"); s.request(1, "smite", [0.0, [], []]); ok(got.size() == 2, "and again")
	got.clear(); told.told.clear(); run(s, 6.0); b.block = true; b.block_t = 0.1; b.yaw = PI; s.request(1, "smite", [0.0, [], []])
	ok(got[0][2] == 1 and got[0][1][2].z > 0.0 and got[0][1][3] and got[0][1][0] == 2, "a parry throws the striker"); ok(got.size() == 2 and got[1][1][0] == "Bo turned the jawbone upon Ada." and told.told.back() == ["smote", "Bo", ["Ada"]], "and is said the other way round: %s" % [got])
	for q in [["too late", 1.0, PI], ["from behind", 0.1, 0.0]]: run(s, 13.0); got.clear(); b.block_t = q[1]; b.yaw = q[2]; s.request(1, "smite", [0.0, [], []]); ok(got.size() == 2 and got[0][2] == 2, "a guard %s stops nothing" % q[0])
	b.block = false
	# whom it does not meet
	var refused := func(why: String, yaw := 0.0) -> void: got.clear(); s.request(1, "smite", [yaw, [2], []]); ok(got.is_empty(), why); run(s, 0.5)
	run(s, 13.0); refused.call("behind the striker", PI); refused.call("just outside the arc", 1.38); b.pos = s.terrain.at(Vector2(60, 56.6)); refused.call("3.4 m away"); b.pos = s.terrain.at(Vector2(60, 58))
	var wall := s.fac.add("panel", Vector2i(30, 30), 1); refused.call("through a wall"); s.fac.remove(wall)
	b.fair = false; refused.call("opted out"); b.fair = true; a.fair = false; refused.call("nor by who opted out"); a.fair = true; s.rules.pranks = false; refused.call("a world without pranks"); s.rules.pranks = true
	var h := s.spawn("harvester", Vector2(80, 60)); h.maxhp = 600.0; h.hp = 600.0
	for q: Sim.P in [a, b]:
		var at := q.pos; q.vehicle = h.id; refused.call("%s drives" % q.name); q.vehicle = 0; q.worm = 77; refused.call("%s rides" % q.name); q.worm = 0; s.seats.hold(q, h.id, 0); a.pos = s.terrain.at(Vector2(60, 60)); b.pos = s.terrain.at(Vector2(60, 58)); s.request(1, "smite", [0.0, [2], []]); ok(got.is_empty(), "%s sits on something" % q.name); s.seats.let_go(q); q.pos = at; run(s, 0.5)
		s.harm.kill_player(q); refused.call("%s has fallen" % q.name); q.dead = 0.0; q.hp = 100.0
	s.gear = {}; told.told.clear(); refused.call("without the gear"); ok(told.told.is_empty(), "not even a swing"); s.gear["Ada"] = ["jawbone"]
	for junk in [[], [0.0], [0.0, []], ["x", [], []], [NAN, [], []], [0.0, 2, 3], [null, null, null]]: s.request(1, "smite", junk); ok(got.is_empty(), "nonsense: %s" % [junk])
	s.request(1, "smite", [1.36, [], []]); ok(got.size() == 2, "inside the arc"); run(s, 13.0); got.clear(); told.told.clear(); a.pos = b.pos; s.request(1, "smite", [PI, [], []]); s.request(1, "smite", [PI, [], []]); ok(got[0][1][2].z > 13.9 and told.told.size() == 2, "standing in one place: where the striker looks, and one swing at a time")
	s.leave(1); ok(bone._swung.is_empty(), "nothing is kept of who left"); s.leave(2); ok(bone._rest.is_empty() and not s.to_save().parts.has("jawbone"), "nor saved")
## Online the one who is struck says whether they parried. One line at most, whatever becomes of their word.
func test_jawbone_trust() -> void:
	var got := []; var s := smiters(got); s.trust = true; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var bone: Jawbone = s.parts.jawbone; var told := Probe_.new(); s.add_part("probe", told)
	var smite := func(peers: Array) -> void: run(s, 13.0); got.clear(); told.told.clear(); s.request(1, "smite", [0.0, peers, []])
	var smotes := func() -> int: return told.told.filter(func(t): return t[0] == "smote").size()
	smite.call([2]); ok(got.size() == 1 and got[0][0] == "smitten" and smotes.call() == 0, "no word before they have answered"); s.request(2, "smitten_as", [7, ""]); s.request(1, "smitten_as", [2, ""]); s.request(2, "smitten_as", [1, "x"]); ok(got.size() == 1, "not by another, of another or in other words")
	s.request(2, "smitten_as", [1, ""]); ok(got.size() == 2 and got[1][1][0] == "Ada smote Bo with the jawbone of an ass." and smotes.call() == 1, "now"); s.request(2, "smitten_as", [1, ""]); s.request(2, "smitten_as", [1, "parry"]); ok(got.size() == 2 and smotes.call() == 1, "once")
	smite.call([2]); s.request(2, "smitten_as", [1, "parry"]); ok(got.size() == 3 and got[1][0] == "smitten" and got[1][2] == 1 and got[1][1][0] == 2 and got[1][1][1] == b.p2() and got[1][1][2].is_equal_approx(Vector3(0, 8, 14)) and got[1][1][3] and got[2][1][0] == "Bo turned the jawbone upon Ada.", "parried: %s" % [got]); s.request(1, "smitten_as", [2, ""]); s.request(1, "smitten_as", [2, "parry"]); ok(got.size() == 3, "a parry is not parried")
	smite.call([2]); run(s, 4.0); ok(bone._open.is_empty(), "no answer for 4 s"); s.request(2, "smitten_as", [1, ""]); ok(got.size() == 1, "then it says nothing")
	# somebody opts out, falls or leaves, or the rule goes, before the answer
	var ends := {"the struck opts out": func(): b.fair = false, "the striker opts out": func(): a.fair = false, "the rule goes": func(): s.rules.pranks = false, "the struck falls": func(): b.dead = 5.0, "the striker falls": func(): a.dead = 5.0}
	for why in ends:
		for answered in [true, false]:
			smite.call([2]); ok(bone._open.size() == 1, "open"); ends[why].call()
			if answered: s.request(2, "smitten_as", [1, "parry"])
			else: s.tick()
			ok(got.size() == 1 and smotes.call() == 0 and bone._open.is_empty(), "%s: no line and no way back" % why); a.fair = true; b.fair = true; s.rules.pranks = true; a.dead = 0.0; b.dead = 0.0
	smite.call([2]); s.leave(1); ok(bone._open.is_empty(), "the striker left"); s.request(2, "smitten_as", [1, "parry"]); ok(got.size() == 1, "nobody to throw"); a = s.join(1, "Ada"); a.pos = s.terrain.at(Vector2(60, 60)); smite.call([2]); s.leave(2); ok(bone._open.is_empty() and got.size() == 1, "the struck left"); b = s.join(2, "Bo"); b.pos = s.terrain.at(Vector2(60, 58))
	# the striker's machine says whom it met, within reason
	smite.call([]); ok(got.is_empty(), "a miss is a miss"); b.pos = s.terrain.at(Vector2(60, 71)); smite.call([2]); ok(got.size() == 1, "11 m on a slow line"); b.pos = s.terrain.at(Vector2(60, 80)); smite.call([2, 9, -1, "x", null]); ok(got.is_empty(), "nobody 20 m away, and no strangers")
	b.pos = s.terrain.at(Vector2(60, 58)); b.fair = false; smite.call([2]); ok(got.is_empty(), "nobody who is still loading")
## One swing at several friends is one line, whenever their machines answer. Whoever sits on something by then is not spoken of.
func test_jawbone_many() -> void:
	var got := []; var s := smiters(got); s.trust = true; var a: Sim.P = s.players[1]; var fx := []; s.emit = func(m, d, p = 0):
		if m == "toast" and "jawbone" in d[0]: got.append(d[0])
		elif m == "fx" or m == "smitten": fx.append([m, d, p])
	for i in [3, 4]: s.join(i, ["Cid", "Dan"][i - 3]).pos = s.terrain.at(Vector2(60, 58))
	var smite := func() -> void: run(s, 13.0); got.clear(); fx.clear(); s.request(1, "smite", [0.0, [2, 3, 4], []])
	var say := func(who: int, how := "") -> void: s.request(who, "smitten_as", [1, how])
	smite.call(); for i in [2, 3, 4]: ok(got.is_empty(), "not yet"); say.call(i)
	ok(got == ["Ada smote Bo, Cid and Dan with the jawbone of an ass."], "one line for all: %s" % [got]); ok(fx.filter(func(f): return f[0] == "fx" and f[1][0] == "smite" and f[2] == -1).map(func(f): return f[1][2]) == [2, 3, 4], "everybody else sees each blow: %s" % [fx]); run(s, 4.0); ok(got.size() == 1, "once")
	smite.call(); say.call(2); say.call(4); run(s, 0.8); ok(got.is_empty(), "waiting for Cid"); run(s, 0.35); ok(got == ["Ada smote Bo and Dan with the jawbone of an ass."], "a second at most: %s" % [got]); say.call(3); ok(got.size() == 2 and got[1] == "Ada smote Cid with the jawbone of an ass.", "who answers late is named as well: %s" % [got])
	smite.call(); say.call(2); say.call(3, "parry"); say.call(4); ok(got == ["Ada smote Bo and Dan with the jawbone of an ass.", "Cid turned the jawbone upon Ada."], "and one for whoever turned it: %s" % [got])
	smite.call(); for i in [2, 3, 4]: say.call(i, "parry")
	ok(got == ["Bo, Cid and Dan turned the jawbone upon Ada."] and fx.filter(func(f): return f[0] == "smitten" and f[2] == 1).size() == 1, "three turn it, Ada flies once: %s" % [got])
	smite.call(); say.call(2); s.leave(1); run(s, 1.2); ok(got == ["Ada smote Bo with the jawbone of an ass."], "said though the striker has left: %s" % [got]); a = s.join(1, "Ada"); a.pos = s.terrain.at(Vector2(60, 60))
	# lifted, or at a wheel, before the answer is here
	var h := s.spawn("harvester", Vector2(80, 60)); h.maxhp = 600.0; h.hp = 600.0; var part = s.parts.carry
	smite.call(); s.seats.hold(s.players[2], h.id, 0); s.players[3].vehicle = h.id; part.blame.clear(); fx.clear(); for i in [2, 3, 4]: say.call(i)
	ok(got == ["Ada smote Dan with the jawbone of an ass."] and part.blame.keys() == [4] and fx.size() == 1, "who did not fly is not spoken of: %s" % [got]); s.seats.let_go(s.players[2]); s.players[3].vehicle = 0; s.players[2].pos = s.players[4].pos
	smite.call(); s.seats.hold(a, h.id, 0); fx.clear(); say.call(2, "parry"); say.call(3); run(s, 1.2); ok(got == ["Ada smote Cid with the jawbone of an ass."] and not fx.any(func(f): return f[0] == "smitten"), "nor a striker who sits by then: %s" % [got]); s.seats.let_go(a)
	# without trust all of it is known at once
	s.trust = false; a.pos = s.terrain.at(Vector2(60, 60)); for i in [2, 3, 4]: s.players[i].pos = s.terrain.at(Vector2(60, 58))
	smite.call(); ok(got == ["Ada smote Bo, Cid and Dan with the jawbone of an ass."], "at once: %s" % [got])
## Who plays on the machine that keeps the world answers inside the message, before the others are struck: still one line.
func test_jawbone_host() -> void:
	for host in [1, 2, 3]:
		var got := []; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.gear = {"*": ["jawbone"]}; s.trust = true; var who := ["Ada", "Bo", "Cid", "Dan"]; for i in 4: s.join(i + 1, who[i]).pos = s.terrain.at(Vector2(60 + i * 0.4, 60))
		s.emit = func(m, d, p = 0):
			if m == "toast" and "jawbone" in d[0]: got.append(d[0])
			if m == "smitten" and p == host and not d[3]: s.request(p, "smitten_as", [d[0], ""])
		s.request(4, "smite", [0.0, [1, 2, 3], []]); ok(got.is_empty(), "%s was struck first and answers at once: nothing yet: %s" % [who[host - 1], got])
		for i in [1, 2, 3]: if i != host: s.request(i, "smitten_as", [4, ""])
		run(s, 2.0); ok(got.size() == 1 and got[0].begins_with("Dan smote ") and got[0].count("Ada") + got[0].count("Bo") + got[0].count("Cid") == 3, "one line of all three: %s" % [got]); ok(s.parts.jawbone._swings.is_empty(), "nothing left over")
## Blows, lifts and throws are one prank: three against one get no more out of it than two carriers do.
func test_jawbone_chain() -> void:
	var C := Data.CARRY; var got := []; var s := smiters(got); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var spot := a.pos; for i in [3, 4]: s.join(i, "Cy" if i == 3 else "Dan")
	var stand := func(by: int) -> void: for i in [1, 3, 4]: s.players[i].pos = spot + (Vector3.ZERO if i == by else Vector3(0.3 * (i - 2), 0, 0.5))   # the others behind them, or one swing would send them flying as well
	var strike := func(by: int) -> bool: stand.call(by); got.clear(); b.pos = spot + Vector3(0, 0, -1); s.request(by, "smite", [0.0, [], []]); return got.any(func(g): return g[0] == "smitten" and g[2] == 2)
	var up := func(by: int) -> bool: stand.call(by); b.pos = spot + Vector3(0, 0, -1); s.request(by, "lift", [2]); return b.on == -by
	for hold in [0.0, 0.5, 2.0]:
		var first := s.time; var last := -1e9; var worst := 0.0; var others := 1e9; var blows := 0; var lifts := 0; var bouts := 0; var since := 0.0; var from := s.time
		while s.time < from + 90.0:
			var now := b.on < 0
			if now and s.time - since >= hold: s.request(-b.on, "throw", [a.pos, Vector3(0, 6, 0)])
			for by in [1, 3, 4]:
				if b.on == 0 and strike.call(by): blows += 1; now = true
				if b.on == 0 and up.call(by): lifts += 1; since = s.time; now = true
			if now:
				if s.time - last > C.rest - 0.15: bouts += 1; if last > 0.0: others = minf(others, s.time - last)
				if s.time - last > C.rest - 0.15: first = s.time
				last = s.time; worst = maxf(worst, last - first)
			run(s, 0.1)
		ok(blows > 5 and lifts > 5 and bouts > 4 and worst <= C.most + 0.1 and others >= C.rest - 0.11, "held for %.1f s: %d blows, %d lifts, at most %.1f s in one go, then at least %.1f s of rest" % [hold, blows, lifts, worst, others]); if b.on: s.seats.let_go(b)
		run(s, 14.0)
	# a blow begins it, a lift goes on with it
	ok(strike.call(1), "struck"); run(s, 2.0); ok(not strike.call(3), "one jawbone in five seconds, whoever's"); ok(up.call(3), "lifted"); run(s, 5.8); ok(b.on == -3, "7.8 s after the blow"); run(s, 0.4); ok(b.on == 0, "8 s"); ok(not strike.call(4), "nobody strikes who rests"); run(s, 5.5); ok(not strike.call(4) and not up.call(4), "just as long as nobody lifts"); run(s, 0.6); ok(strike.call(4), "and then again"); run(s, 14.0)
	ok(strike.call(1), "struck"); run(s, 5.2); ok(strike.call(3), "and once more"); run(s, 1.6); ok(up.call(4), "and lifted"); run(s, 0.8); ok(b.on == -4, "still the prank that the first blow began"); run(s, 0.8); ok(b.on == 0, "its 8 s"); run(s, 14.0)
	ok(up.call(1), "up"); s.request(1, "set_down", [b.pos]); ok(not strike.call(3), "set down is a rest as well"); run(s, 6.2); ok(strike.call(3), "over"); run(s, 14.0)
	# struck last of all: no lift until six seconds after it
	ok(up.call(1), "up"); run(s, 7.5); s.request(1, "throw", [a.pos, Vector3(0, 6, 0)]); ok(strike.call(3), "a last blow"); run(s, 1.0); ok(not up.call(4), "8 s are over"); run(s, 4.8); ok(not up.call(4), "not before 6 s"); run(s, 0.4); ok(up.call(4), "and then"); s.seats.let_go(b); run(s, 14.0)
	# on a shoulder nobody is struck, and whom they carry stands again when they fly
	ok(up.call(1) and not strike.call(3) and b.on == -1, "not off a shoulder"); s.seats.let_go(b); run(s, 14.0); var cy: Sim.P = s.players[3]; cy.pos = b.pos; s.request(2, "lift", [3]); ok(cy.on == -2, "Bo carries Cy"); ok(strike.call(4) and cy.on == 0, "until Bo flies"); run(s, 14.0)
	# the Tower knows whose doing it was
	var tower := s.fac.add("seller", Vector2i(40, 40), 0); ok(strike.call(3), "struck"); b.pos = s.terrain.at(tower.center() + Vector2(6, 0)); var heard := []; s.emit = func(m, d, _p = 0): if m == "sold": heard.append(d)
	s.request(2, "sell", [tower.id]); ok(heard == [[2, "Cy", tower.id]], "sold by who smote them there: %s" % [heard])
## The stone in their hands breaks by a blow as it does by a throw.
func test_jawbone_stone() -> void:
	var got := []; var s := smiters(got); var b: Sim.P = s.players[2]; var t = s.parts.tablets; Stage.belt(s, "belt1", Vector2i(200, 0), Vector2i(202, 0)); t._add(Pattern.take(s.fac, Rect2i(200, 0, 3, 1)), "Ada"); var heard := []; s.emit = func(m, d, p = 0): if m in ["toast", "tablet_broke"]: heard.append([m, d, p])
	s.request(2, "tablet_up", [1]); b.fair = false; s.request(1, "smite", [0.0, [], []]); ok(t.up == {2: 1} and t.list[0].whole, "who opted out keeps it"); b.fair = true; run(s, 0.5); s.request(1, "smite", [0.0, [], []])
	ok(t.up.is_empty() and not t.list[0].whole and heard.filter(func(m): return m[0] == "tablet_broke").size() == 1 and "And Ada brake them beneath the mount." in heard.map(func(m): return m[1][0]), "struck it breaks: %s" % [heard])
	run(s, 13.0); t.list[0].whole = true; s.request(1, "tablet_up", [1]); b.block = true; b.block_t = 0.1; b.yaw = PI; heard.clear(); s.request(1, "smite", [0.0, [], []]); ok(not t.list[0].whole and "And Bo brake them beneath the mount." in heard.map(func(m): return m[1][0]), "and the striker's by a parry"); b.block = false
	run(s, 13.0); s.trust = true; t.list[0].whole = true; s.request(2, "tablet_up", [1]); s.request(1, "smite", [0.0, [2], []]); ok(t.list[0].whole, "online not before they have answered"); s.request(2, "smitten_as", [1, ""]); ok(not t.list[0].whole and t.up.is_empty(), "then it does")
## A raider flies into whatever stands there, and never through it.
func test_jawbone_raider() -> void:
	var s := smiters([]); var a: Sim.P = s.players[1]; s.players[2].pos = s.terrain.at(Vector2(-60, -60)); var bone: Jawbone = s.parts.jawbone; var out := Vector2(60, 57.5)
	var enemy := func(sub: String) -> Sim.Ent:
		run(s, 1.0); s.ents.clear()
		var mob := s.spawn("enemy", out, sub); mob.maxhp = Data.ENEMIES[sub].hp; mob.hp = mob.maxhp; mob.state = "walk"; mob.cd = 99.0; return mob
	var smite := func() -> void: a.pos = s.terrain.at(Vector2(60, 60)); a.hp = 100.0; s.request(1, "smite", [0.0, [], []])
	var e: Sim.Ent = enemy.call("raider"); smite.call(); ok(e.hp == 54.0 and e.state == "thrown", "6 damage: %.0f" % e.hp); run(s, 0.35); ok(e.state == "thrown" and e.pos.distance_to(out) > 4.0 and e.pos.distance_to(out) < 7.0, "in the air")
	run(s, 0.25); ok(e.state == "walk" and absf(e.pos.distance_to(out) - 9.0) < 0.3 and e.cd >= 0.8 and bone._flying.is_empty(), "9 m away and walking again: %.1f m, %s" % [e.pos.distance_to(out), e.state])
	for kind in ["wall", "crate", "panel", "study"]:
		e = enemy.call("raider"); var b := s.fac.add(kind, Vector2i(30, 26 - Data.BUILDINGS[kind].size + 1), 1); var hp := b.hp; smite.call(); run(s, 0.5); ok(e.hp == 9.0 and e.state == "stagger", "%s: 45 more and a stagger: %.0f %s" % [kind, e.hp, e.state]); ok(s.building_at(e.pos) == null and e.pos.distance_to(out) > 2.0 and e.pos.distance_to(out) < 6.0 and b.hp == hp, "%s: before it, and it is whole: %.1f m" % [kind, e.pos.distance_to(out)]); run(s, 1.0); ok(e.state != "stagger" and e.state != "thrown", "and up again"); s.fac.remove(b)
	var stream := s.fac.add("belt1", Vector2i(30, 26), 0); e = enemy.call("raider"); smite.call(); run(s, 0.5); ok(absf(e.pos.distance_to(out) - 9.0) < 0.3 and e.hp == 54.0, "over a stream"); s.fac.remove(stream)
	e = enemy.call("champion"); smite.call(); run(s, 0.5); ok(absf(e.pos.distance_to(out) - 2.0) < 0.1 and e.hp == e.maxhp - 6.0, "a champion 2 m, halo or not"); e = enemy.call("duelist"); smite.call(); ok(e.hp == e.maxhp - 6.0 and e.state == "thrown", "a halo does not stop it")
	e = enemy.call("raider"); e.hp = 5.0; smite.call(); ok(not s.ents.has(e.id) and bone._flying.is_empty(), "killed by the blow"); e = enemy.call("raider"); smite.call(); run(s, 0.2); s.fight.hurt_enemy(e, 1e9); run(s, 0.1); ok(bone._flying.is_empty() and not s.ents.has(e.id), "killed in the air")
	var hard := s.fac.add("crate", Vector2i(30, 25), 0); e = enemy.call("raider"); e.hp = 40.0; smite.call(); run(s, 0.6); ok(not s.ents.has(e.id) and bone._flying.is_empty(), "killed by what stands there"); e = enemy.call("raider"); smite.call(); s.leave(1); run(s, 0.6); ok(e.hp == 9.0 and e.state != "thrown", "though who threw it has left"); s.fac.remove(hard)
	a = s.join(1, "Ada"); a.pos = s.terrain.at(Vector2(60, 60)); e = enemy.call("raider"); smite.call(); run(s, 0.25); s.request(1, "attack", [true, 0.0]); e.state = "stagger"; e.t = 0.0; run(s, 0.1); ok(bone._flying.is_empty(), "struck down in the air it stays there"); run(s, 1.0); ok(e.state != "stagger" and e.state != "thrown", "and gets up")
	# the crash is for everybody, the striker as well, who has only shown the blow
	s.trust = true; hard = s.fac.add("crate", Vector2i(30, 25), 0); e = enemy.call("raider"); var fx := []; s.emit = func(m, d, p = 0): if m == "fx" and d[0] == "bash": fx.append(p)
	s.request(1, "smite", [0.0, [], [e.id]]); ok(fx.is_empty(), "not yet"); run(s, 0.6); ok(e.hp == 9.0 and fx == [0], "a crash for all: %s" % [fx]); s.fac.remove(hard); s.trust = false
	# never beyond the edge of the world, nor out of a building it already stood in
	ok(Jawbone.path(s.terrain, s.fac, Vector2(1299.5, 0), Vector2.RIGHT, 9.0)[0].x <= 1300.0, "the world ends at 1300 m"); var in_: Factory.B = s.fac.add("smelter", Vector2i(60, 60), 0); ok(Jawbone.path(s.terrain, s.fac, in_.center(), Vector2.RIGHT, 9.0) == [in_.center(), true], "stuck stays stuck")
	# online the striker's machine says whom it met
	s.trust = true; e = enemy.call("raider"); s.request(1, "smite", [0.0, [], []]); ok(e.hp == 60.0, "a miss is a miss"); run(s, 0.5); s.request(1, "smite", [PI, [], [e.id]]); ok(e.hp == 54.0 and e.state == "thrown", "a hit is a hit"); e = enemy.call("raider"); e.pos = out + Vector2(0, -20); s.request(1, "smite", [0.0, [], [e.id, 999, "x"]]); ok(e.hp == 60.0, "not from afar")
## In the air a raider neither walks nor turns nor strikes, whatever the others are told by native/src/foes.rs, and those still keep out of their way.
func test_jawbone_flight() -> void:
	var s := smiters([]); var a: Sim.P = s.players[1]; var out := Vector2(60, 57.5); a.pos = s.terrain.at(Vector2(60, 60)); a.hp = 100.0; run(s, 1.0); s.ents.clear(); var e := s.spawn("enemy", out, "raider"); var by := s.spawn("enemy", out + Vector2(0.6, -5.4), "raider")
	for q: Sim.Ent in [e, by]: q.hp = 60.0; q.maxhp = 60.0; q.state = "walk"
	e.state = "wind"; e.t = 0.3; e.dist = 1.0; by.cd = 99.0; by.state = "stagger"; var yaw := e.yaw; var was := by.pos; s.players[2].pos = s.terrain.at(out + Vector2(-1.0, -9.0)); s.players[2].hp = 100.0; s.request(1, "smite", [0.0, [], [e.id]]); a.pos = s.terrain.at(Vector2(60, 58))
	for i in 4:
		s.tick(); ok(e.state == "thrown" and is_equal_approx(e.t, (i + 1) * Data.TICK) and e.yaw == yaw and e.pos.distance_to(out + Vector2(0, -9.0 * (i + 1) / 5.0)) < 0.02, "%.1f s in the air: %s %.2f %.2f %s" % [(i + 1) * Data.TICK, e.state, e.t, e.yaw, e.pos - out])
	ok(by.state == "stagger" and by.pos.x > was.x + 0.1, "the one on the way steps aside: %s" % [by.pos - was]); s.tick(); ok(e.state == "walk" and absf(e.pos.distance_to(out) - 9.0) < 0.1 and is_equal_approx(e.cd, 0.8), "down after half a second: %s %s, %.1f s" % [e.state, e.pos - out, e.cd])
	run(s, 0.6); ok(a.hp == 100.0 and s.players[2].hp == 100.0, "and nobody was struck meanwhile, though there was somebody at both ends"); run(s, 2.0); ok(s.players[2].hp < 100.0, "only later")
## Bells. Ada stands behind Bo, both on open ground, in broken steps and with three bells in hand.
func ringers(got: Array, hands := []) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; var at := Data.erg_center(0); s.emit = func(m, d, p = 0): (hands if m == "bells" else got).append([m, d, p])   # hands: who is told how many they carry
	s.join(1, "Ada").pos = s.terrain.at(at + Vector2(0, 1.2)); s.join(2, "Bo").pos = s.terrain.at(at); s.players[1].sneak = true; s.parts.bells.have[1] = 3; got.clear(); hands.clear(); return s
func test_bells() -> void:
	var got := []; var hands := []; var s := ringers(got, hands); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part: Bells = s.parts.bells; var told := Probe_.new(); s.add_part("probe", told); var row := ["toast", ["Ada had hanged bells upon Bo.", "info"], 0]
	var lines := func() -> int: return got.count(row)
	# pressed at the shop
	var shop := s.fac.add("workshop", Vector2i(40, 40), 0); var here := a.pos; part.have.clear(); s.storage.plate = 3; s.request(1, "cast_bells", []); ok(part.have.is_empty() and s.storage.plate == 3 and got.size() == 1 and got[0][2] == 1, "not away from the shop: %s" % [got])
	a.pos = s.terrain.at(shop.center() + Vector2(0, 6)); s.request(1, "cast_bells", []); ok(part.have == {1: 3} and s.storage.plate == 1 and hands == [["bells", [0], 1], ["bells", [3], 1]], "2 plates, 3 bells, and only they are told: %s" % [hands]); got.clear(); s.request(1, "cast_bells", []); ok(part.have == {1: 3} and s.storage.plate == 1 and got == [["toast", ["You carry bells already", "bad"], 1]], "not while they carry some: %s" % [got]); part.have = {1: 1}; s.request(1, "cast_bells", []); ok(part.have == {1: 1} and s.storage.plate == 1, "nor while one is left")
	part.have = {}; got.clear(); s.request(1, "cast_bells", []); ok(part.have.is_empty() and s.storage.plate == 1 and got == [["toast", [s.economy.missing(Data.BELLS.cost), "bad"], 1]], "one plate is too few"); s.storage.plate = 9; s.request(1, "cast_bells", []); a.pos = here
	# from behind, on broken steps
	var refused := func(why: String) -> void: got.clear(); hands.clear(); s.request(1, "pin_bells", [2]); ok(part.worn.is_empty() and part.have == {1: 3} and got.is_empty() and hands == [["bells", [3], 1]], "refused in silence, they still have three: " + why)
	b.yaw = PI; refused.call("from the front"); b.yaw = PI * 0.5; refused.call("from the side"); b.yaw = 0.0; a.sneak = false; refused.call("upright"); a.sneak = true; a.pos = s.terrain.at(b.p2() + Vector2(0, 2.0)); refused.call("2 m away"); a.pos = here
	b.fair = false; refused.call("opted out, or still loading"); b.fair = true; a.fair = false; refused.call("by who opted out"); a.fair = true; s.rules.pranks = false; refused.call("a world without pranks"); s.rules.pranks = true
	for q: Sim.P in [a, b]: q.vehicle = 7; refused.call("%s drives" % q.name); q.vehicle = 0; q.worm = 7; refused.call("%s rides" % q.name); q.worm = 0; q.on = 7; refused.call("%s sits" % q.name); q.on = 0; q.dead = 5.0; refused.call("%s has fallen" % q.name); q.dead = 0.0
	for junk in [[], ["x"], [9], [null], [2.0], [1]]: s.request(1, "pin_bells", junk); ok(part.worn.is_empty() and got.is_empty(), "nonsense: %s" % [junk])
	s.request(1, "pin_bells", [2]); ok(part.worn.keys() == [2] and part.have == {1: 2} and got.is_empty(), "pinned, two left, and nobody is told: %s" % [got]); ok(s.views.slow_state().parts.bells == {worn = [2]} and hands.back() == ["bells", [2], 1], "nor who it was, nor who has bells left"); ok(s.views.welcome(1).parts.bells == {n = 2} and s.views.welcome(2).parts.bells == {n = 0}, "each only of their own"); ok(told.told.is_empty(), "no chronicle either")
	s.request(1, "pin_bells", [2]); ok(part.have == {1: 2}, "one set to a person"); ok(not s.to_save().parts.has("bells") and s.to_save().storage.plate == s.storage.plate, "nothing of it is saved")
	# heard on open ground, with every step
	var rings := func() -> Array: ok(not s.serpents.noises().any(func(count): return count.size() > 3), "the works' serpents hear none"); return s.serpents.noises(true)
	ok(rings.call().is_empty(), "standing still they are silent"); b.moving = true; ok(rings.call() == [[b.p2(), 8.0, 0, 2]], "ringing: %s" % [rings.call()]); b.sneak = true; ok(rings.call().size() == 1, "broken steps ring too"); b.sneak = false
	b.vehicle = 7; ok(rings.call().is_empty(), "not at a wheel"); b.vehicle = 0; b.pos.y += 4.0; ok(rings.call().is_empty(), "nor high above it"); var sand := s.terrain.at(b.p2()); b.pos = s.terrain.at(Vector2(60, 60)); ok(rings.call().is_empty(), "nor on rock"); b.pos = sand; b.moving = false
	# the end of them, and the line, once
	var pin := func() -> void: s.tick(); part.have[1] = 3; got.clear(); told.told.clear(); s.request(1, "pin_bells", [2]); ok(part.worn.has(2) and lines.call() == 0, "pinned"); s.tick()
	var over := func(why: String) -> void: ok(part.worn.is_empty() and lines.call() == 1 and told.told.filter(func(t): return t[0] == "belled") == [["belled", "Ada", ["Bo"]]], "%s: off, and said once: %s" % [why, got.filter(func(g): return g[0] == "toast")]); run(s, 1.0); ok(lines.call() == 1, "once")
	part.worn.clear(); pin.call(); run(s, 178.9); ok(part.worn.has(2) and lines.call() == 0, "there after 179 s"); run(s, 1.2); over.call("180 s")
	pin.call(); b.anim = 15; run(s, 1.55); ok(part.worn.has(2), "there after 1.5 s on the knees"); b.anim = 0; run(s, 0.25); b.anim = 15 | 1 << 5; run(s, 1.55); ok(part.worn.has(2), "from the beginning after getting up"); run(s, 0.65); over.call("two seconds on the knees")
	part.have[1] = 3; s.request(1, "pin_bells", [2]); run(s, 4.0); ok(part.worn.has(2), "pinned on who is kneeling: they stand up first"); b.anim = 0; got.clear(); told.told.clear(); s.tick(); b.anim = 15; run(s, 2.15); over.call("and kneel again"); b.anim = 0
	pin.call(); b.fair = false; s.tick(); over.call("opted out"); b.fair = true; pin.call(); s.rules.pranks = false; s.tick(); over.call("the rule is gone"); s.rules.pranks = true
	pin.call(); a.fair = false; s.tick(); ok(part.worn.has(2), "that the pinner wants no more of it does not matter"); a.fair = true; part.worn.clear(); pin.call(); s.harm.kill_player(b); s.tick(); over.call("fallen"); s.request(2, "wake", []); run(s, 9.0); b.pos = sand
	pin.call(); s.leave(2); over.call("left"); b = s.join(2, "Bo"); b.pos = sand; pin.call(); s.leave(1); ok(not part.have.has(1) and part.worn.has(2), "the pinner may be long gone"); s.request(2, "fair", [false]); s.tick(); over.call("and is still named")
	# on oneself, whatever the rules for pranks
	part.have = {2: 1}; b.anim = 0; s.request(2, "pin_bells", [2]); ok(part.worn.is_empty(), "not on one's feet"); s.rules.pranks = false; b.anim = 15; s.request(2, "pin_bells", [2]); got.clear(); told.told.clear(); ok(part.worn.has(2) and part.have.is_empty() and s.views.slow_state().parts.bells == {worn = [2]}, "kneeling")
	run(s, 5.0); ok(part.worn.has(2), "still there after 5 s: they knelt to pin them"); b.anim = 0; run(s, 0.25); b.anim = 15; run(s, 1.55); ok(part.worn.has(2), "stood up, knelt again"); run(s, 0.65); ok(part.worn.is_empty() and lines.call() == 0 and got.filter(func(g): return g[0] == "toast").is_empty() and told.told.is_empty(), "gone, and nobody hears of it: %s" % [got])
	s.trust = true; s.rules.pranks = true; b.fair = true; b.anim = 0; a = s.join(1, "Ada"); a.sneak = true; part.have = {1: 3}; a.pos = s.terrain.at(b.p2() + Vector2(0, -3.5)); s.request(1, "pin_bells", [2]); ok(part.worn.has(2), "online the pinner's machine saw their back"); part.worn.clear(); a.pos = s.terrain.at(b.p2() + Vector2(0, 4.5)); s.request(1, "pin_bells", [2]); ok(part.worn.is_empty(), "within 4 m"); a.pos = b.pos; a.sneak = false; s.request(1, "pin_bells", [2]); ok(part.worn.has(2), "and that they came on broken steps: word that they stand up again may arrive first")
	part.worn.clear(); part.have = {2: 1}; s.request(2, "pin_bells", [2]); ok(part.worn.has(2) and part.worn[2].by == "", "the same on one's own knees")
## A serpent the bells have called rushes past, roars and circles. It takes nobody's life for a joke, whoever wears them by then.
func test_bells_serpent() -> void:
	var got := []; var s := ringers(got); s.players[1].pos = s.terrain.at(Vector2(60, 60)); s.gear = {}; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part: Bells = s.parts.bells; var pin := func() -> void: part.worn[2] = {by = "Ada", t = 0.0, knelt = 0.0, stood = true}
	s.parts.jonah.bites = 1; pin.call(); b.moving = true; b.pack = {plate = 5}; var worms := func() -> Array: return s.ents.values().filter(func(e): return e.kind == "worm")
	var from := s.time; var most := 0.0; while worms.call().is_empty() and s.time < from + 200.0: s.tick(); most = maxf(most, s.threat)
	ok(worms.call().size() == 1 and absf(s.time - from - 90.0) < 1.6, "a serpent comes after %.0f s" % (s.time - from)); if worms.call().is_empty(): return
	var w: Sim.Ent = worms.call()[0]; ok(w.home == 2 and most < 10.0, "called by the bells, and what the works read is their own noise: %.1f" % most); var news := got.filter(func(g): return g[0] == "warn"); ok(news.size() == 1 and news[0][1].slice(0, 2) == ["serpent", []] and news[0][2] == 2, "the wearer is warned as ever, and nobody else has to stop work: %s" % [news])
	pin.call(); var states := []; got.clear(); from = s.time
	while w.state != "circle" and s.time < from + 70.0: s.tick(); if not w.state in states: states.append(w.state)
	ok(states == ["approach", "circle"] and w.pos.distance_to(b.p2()) < 6.0, "it rushes past: %s, %.1f m away" % [states, w.pos.distance_to(b.p2())]); ok(got.filter(func(g): return g[0] == "fx" and g[1][0] == "roar").size() == 1 and w.home == 2, "and roars once")
	var least := b.hp; while s.ents.has(w.id) and s.time < from + 140.0: s.tick(); least = minf(least, b.hp); if not w.state in states: states.append(w.state)
	ok(states == ["approach", "circle", "leave"] and least >= 25.0 and b.dead == 0.0 and b.pack == {plate = 5}, "circles and goes, nobody is hurt below 25: %s, %.0f" % [states, least])
	# one at a time, and the meter forgets as the other one does
	part.worn.clear(); s.ents.clear(); s.tick(); run(s, 2.0); ok(part.call_ == 0.0, "no bells, nothing begun"); pin.call(); run(s, 60.0); var had: float = part.call_; b.moving = false; run(s, 20.0); ok(absf(had - 60.0) < 1.6 and part.call_ == had, "it stays while they stand: %.0f, %.0f" % [had, part.call_])
	b.moving = true; pin.call(); part.call_ = 89.9; run(s, 1.1); part.call_ = 89.9; run(s, 5.0); ok(worms.call().size() == 1, "one at a time: %d" % worms.call().size())
	# what is called by steps is as it was, bells or not
	s.ents.clear(); w = s.serpents.spawn_worm(b.p2()); pin.call(); w.pos = b.p2() + Vector2(40, 0); w.yaw = PI * 0.5; from = s.time; while w.state == "approach" and s.time < from + 70.0: s.tick()
	ok(w.home == 0 and w.state == "emerge", "for steps it comes up: %s" % w.state); s.ents.clear()
	# what reaches people of one the bells called, and of an ordinary one
	w = s.spawn("worm", b.p2()); w.state = "emerge"; w.home = 2; pin.call()
	for q in [[100.0, 25.0], [30.0, 25.0], [20.0, 20.0]]: b.hp = q[0]; s.jaws.bite(w); ok(b.hp == q[1] and b.dead == 0.0 and b.pack == {plate = 5}, "bitten at %.0f: %.0f" % [q[0], b.hp])
	b.hp = 20.0; got.clear(); s.jaws.bite(w); ok(not got.any(func(g): return g[0] == "hurt"), "a blow of nothing is none"); a.pos = b.pos; a.hp = 100.0; s.jaws.bite(w); ok(a.hp == 25.0, "nor does whoever stands beside die of it"); part.worn.clear(); b.hp = 60.0; s.jaws.bite(w); ok(b.hp == 25.0, "nor whoever wore them"); pin.call()
	w.home = 0; a.hp = 100.0; b.hp = 100.0; s.jaws.bite(w); ok(a.hp == 15.0 and b.hp == 15.0, "an ordinary one bites whoever wears bells as anybody else: %.0f %.0f" % [a.hp, b.hp]); w.home = 2; a.pos = s.terrain.at(Vector2(60, 60))
	b.hp = 10.0; s.harm.hurt_player(b, 5.0, Vector2.ZERO); ok(b.hp == 5.0, "raiders are not softened")
	# on the wheel of a harvester that is bitten to pieces
	b.hp = 50.0; var h := s.spawn("harvester", b.p2()); h.maxhp = 300.0; h.hp = 300.0; h.driver = 2; b.vehicle = h.id; s.jaws.bite(w); ok(not s.ents.has(h.id) and b.vehicle == 0 and b.hp == 25.0, "out of a broken harvester alive: %.0f" % b.hp)
	# online the answer to the first blow is still on its way when the second comes, for as long as a line may stand still
	s.trust = true; b.hp = 30.0; got.clear(); s.jaws.bite(w); s.jaws.bite(w); run(s, 5.0); b.hp = 30.0; s.jaws.bite(w); var blows := got.filter(func(g): return g[0] == "strike"); ok(blows.size() == 1 and blows[0][1][0] == 5.0, "5, and then nothing: %s" % [blows]); s.request(2, "took", [5.0, w.pos, true, ""]); ok(b.hp == 25.0, "25 stay")
	b.pos = s.terrain.at(Vector2(60, 60)); run(s, 26.0); pin.call(); b.hp = 40.0; b.pos = s.terrain.at(w.pos); got.clear(); s.jaws.bite(w); blows = got.filter(func(g): return g[0] == "strike"); ok(blows.size() == 1 and blows[0][1][0] == 15.0, "later it counts anew: %s" % [blows]); s.trust = false
	# and no use for riding
	w.state = "circle"; w.t = 0.0; s.gear = {Bo = ["hooks"]}; s.request(2, "mount", []); ok(b.worm == 0 and w.driver == 0, "no crook lets anybody onto a serpent of the grass")
## A serpent hears either the bells or the works, for its whole life: nobody draws one off the harvesters with bells, nor one onto them.
func test_bells_works() -> void:
	var s := ringers([]); s.gear = {}; var b: Sim.P = s.players[2]; s.players[1].pos = s.terrain.at(Vector2(60, 60)); var part: Bells = s.parts.bells; var c := Data.erg_center(0); var far := s.terrain.at(c + Vector2(30, 0))
	var ring := func() -> void: part.worn[2] = {by = "Ada", t = 0.0, knelt = 0.0, stood = true}; b.moving = true; b.sneak = true; b.hp = 100.0
	for sub in ["", "behemoth"]:
		s.ents.clear(); var ent := s.spawn("harvester", c, sub); ent.maxhp = 5000.0; ent.hp = 5000.0; ent.state = "stage"; ent.dig = true; ent.quiet = 1e9; b.pos = far; ring.call()
		var worm := s.serpents.spawn_worm(c, false, false, "old" if sub else ""); worm.pos = c + Vector2(0, 200); worm.yaw = 0.0; var from := s.time; while worm.state == "approach" and s.time < from + 80.0: s.tick(); ring.call(); b.pos = s.terrain.at(c + (worm.pos - c).normalized() * 30.0)
		ok(worm.state == "emerge" and worm.pos.distance_to(ent.pos) < 8.0, "%s: bells on its way do not draw it off: %s" % [sub, worm.state]); run(s, 1.5); ok(ent.hp < 5000.0, "and it bites")
	# threat grows by the works alone, and a called one takes no place among those the works call
	for bells in [false, true]:
		s = ringers([]); s.players[1].pos = s.terrain.at(Vector2(60, 60)); b = s.players[2]; b.pos = far; b.sneak = true; b.moving = true; part = s.parts.bells; if bells: part.worn[2] = {by = "", t = 0.0, knelt = 0.0, stood = true}; s.serpents.spawn_worm(b.p2(), false, false, "", "", 2)
		var ent := s.spawn("harvester", c); ent.maxhp = 600.0; ent.hp = 600.0; ent.state = "stage"; ent.dig = true; s.worm_cd = 1e9; s.level = 1; run(s, 30.05); ok(absf(s.threat - 30 * 5.0 * 0.083 * s.parts.fertile.stir([[c, 1.0, 0]])) < 0.5, "bells %s: %.1f after half a minute of digging" % [bells, s.threat])
	# the one the bells called goes by whatever stands on its way, and leaves it as it was
	s = ringers([]); s.gear = {}; b = s.players[2]; b.pos = s.terrain.at(c); part = s.parts.bells; part.worn[2] = {by = "", t = 0.0, knelt = 0.0, stood = true}; b.moving = true; s.players[1].pos = s.terrain.at(Vector2(60, 60)); var w := s.serpents.spawn_worm(b.p2(), false, false, "", "", 2); var h := s.spawn("harvester", c + (w.pos - c).normalized() * 12.0); h.maxhp = 100.0; h.hp = 100.0; h.state = "stage"; h.dig = true; var horn := s.fac.add("thumper", Vector2i((c + (w.pos - c).normalized() * 30.0) * 0.5), 0); horn.timer = 60.0; var hp := horn.hp
	@warning_ignore("standalone_ternary")
	while s.ents.has(w.id): s.tick(); ok(w.state != "emerge", "never comes up") if w.state == "emerge" else null; if w.state == "emerge": break
	ok(not s.ents.has(w.id) and h.hp == 100.0 and horn.hp == hp, "harvester and horn untouched: %.0f %.0f" % [h.hp, horn.hp])
## Whatever becomes of the bells while it is on its way or circles, and whoever stands beside: nobody falls, no pack is lost, and it leaves.
func test_bells_mercy() -> void:
	var ran := RandomNumberGenerator.new(); var c := Data.erg_center(0); var bad := []; var hurt := 0; var ways := {}
	for seed_ in 30:
		ran.seed = seed_; var q := []; var s := ringers([]); s.rng.seed = seed_; s.gear = {}; s.trust = seed_ % 2 == 1; s.emit = func(m, d, p = 0): if m == "strike": q.append([s.time + (0.3 if seed_ % 4 == 1 else ran.randf_range(0.1, 6.0)), p, d])
		s.join(3, "Cy"); s.players[1].pos = s.terrain.at(Vector2(60, 60)); var b: Sim.P = s.players[2]; var y: Sim.P = s.players[3]; b.pack = {plate = 5}; y.pack = {plate = 3}; y.hp = ran.randf_range(30.0, 100.0); b.hp = ran.randf_range(30.0, 100.0)
		s.parts.bells.worn[2] = {by = "Ada", t = 0.0, knelt = 0.0, stood = true}; b.pos = s.terrain.at(c); b.moving = true; var w := s.serpents.spawn_worm(c, false, false, "", "", 2); var from := s.time; var stop := ran.randf_range(0.0, 60.0); var way: String = ["time", "kneel", "fair", "rule", "run"][ran.randi() % 5]; ways[way] = 1
		while s.ents.has(w.id) and s.time < from + 160.0:
			var on: bool = s.parts.bells.worn.has(2); var a := s.time * 0.4
			if on and s.time - from > stop: match_(s, b, way)
			else: b.anim = 0; b.run = way == "run" and not on
			for p: Sim.P in [b, y]: p.pos = s.terrain.at(c + Vector2.from_angle(a) * 8.0 if s.time - from < 25.0 else w.pos + Vector2(2, 0)); p.moving = p.anim != 15   # and then they stay right beside it
			while q and q.any(func(x): return x[0] <= s.time): for x in q.filter(func(o): return o[0] <= s.time): q.erase(x); s.request(x[1], "took", [x[2][0], x[2][1], true, ""]); hurt += 1
			s.tick(); for p: Sim.P in [b, y]: if p.dead > 0.0 or p.hp < 25.0 or p.pack.is_empty(): bad.append([seed_, way, p.name, p.hp, w.state])
			if bad: break
		for x in q: s.request(x[1], "took", [x[2][0], x[2][1], true, ""])
		if b.dead > 0.0 or y.dead > 0.0 or b.hp < 25.0 or y.hp < 25.0: bad.append([seed_, "the last answers", b.hp, y.hp])
		if s.ents.has(w.id): bad.append([seed_, "it never left", w.state])
	ok(bad.is_empty() and hurt > 20 and ways.size() > 3, "30 runs, %d blows answered online, %s: %s" % [hurt, ways.keys(), bad.slice(0, 5)])
func match_(s: Sim, b: Sim.P, way: String) -> void:
	match way:
		"kneel": b.anim = 15
		"fair": b.fair = false
		"rule": s.rules.pranks = false
		_: s.parts.bells.worn[2].t = 1e9
## Bone and bells in the book and before the crew: each blow by name, whoever hung the bells not before they are off, and nobody blamed for either.
func test_pranks_told() -> void:
	var s := smiters([]); s.parts.chronicles._log.clear(); s.players[1].fair = true; s.players[2].fair = true; var read := []; s.emit = func(m, d, _to = 0): if m in ["chronicle", "vote", "page"]: read.append([m, d])
	for i in 12: s.players[1].pos = s.terrain.at(Vector2(60, 60)); s.players[2].pos = s.terrain.at(Vector2(60, 58)); s.request(1, "smite", [0.0, [], []]); run(s, 13.0)
	var lines: Dictionary = s.parts.chronicles._log; ok(lines.has(["smote", "Ada"]) and lines[["smote", "Ada"]].n >= 10 and lines[["smote", "Ada"]].data == ["Bo"] and not lines.has(["swung", "Ada"]), "blows are noted, swings are not: %s" % [lines.keys()])
	ok(s.parts.scapegoat._lost.is_empty() and s.parts.scapegoat.goat == "" and not s.parts.scapegoat._grave and s.parts.votes.now() == null and read.is_empty(), "and nobody is asked who bears the blame for it: %s" % [read])
	dusk(s); ok(read.size() == 1 and read[0][1][1].map(kind_of).has("smote"), "read at dusk: %s" % [read])
	var b := ringers([]); b.players[1].fair = true; b.players[2].fair = true; b.players[2].pos = b.terrain.at(Vector2(60, 60)); b.players[1].pos = b.terrain.at(Vector2(60, 61.2)); b.players[2].yaw = 0.0; b.players[2].fair = true; b.parts.chronicles._log.clear(); read.clear(); b.emit = func(m, d, _to = 0): if m in ["chronicle", "page"]: read.append([m, d])
	b.request(1, "pin_bells", [2]); ok(b.parts.bells.worn.has(2), "pinned"); b.clock = 0.7499; b.tick(); b.tick(); run(b, 0.4)
	ok(b.parts.bells.worn.has(2) and read.size() == 1 and read[0][1][1].map(kind_of) == [""] and not str(read).contains("bell") and b.parts.chronicles._log.is_empty() and not str(b.views.slow_state().parts.keys().filter(func(k): return k != "arms").map(func(k): return b.views.slow_state().parts[k])).contains("Ada"), "the evening they hang there nothing is read of it, nor noted: %s" % [read]); read.clear()
	run(b, Data.BELLS.time); ok(not b.parts.bells.worn.has(2) and b.parts.chronicles._log.has(["belled", "Ada"]) and read.is_empty(), "off they are noted"); dusk(b); ok(read.size() == 1 and read[0][1][1].map(kind_of).has("belled"), "and read the next evening: %s" % [read])
