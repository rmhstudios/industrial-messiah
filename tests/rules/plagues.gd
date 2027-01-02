extends "res://tests/rules_spec.gd"
## The plagues of the garden.

## The scenes that are staged for pictures go on as in play.
func test_staged_plagues() -> void:
	for kind: String in ["frogs", "locusts", "darkness", "blood"]:
		var s := Sim.new(3, 1); s.join(1, "A"); Stage.rich(s); Stage.plague(s, kind); if kind == "locusts": ok(s.parts.plagues.now.cloud.has("back"), "a swarm as `_fly` makes it: %s" % s.parts.plagues.now.cloud)
		run(s, 3.0); ok(s.parts.plagues.now.get("kind", "") == kind, "%s are still there" % kind)

# ---------------------------------------------------------------- the plagues
## Only the clock of the plagues, for hours.
func pass_(s: Sim, sec: int, until := Callable()) -> int:
	for i in sec:
		s.time += 1.0; s.parts.plagues.second(); if until.is_valid() and until.call(): return i + 1
	return sec
class Rests_ extends Sim:
	var rest := false
	func resting() -> bool: return rest
func test_plague_when() -> void:
	var P := Data.PLAGUE; var s := sim(); var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	works(s); var q = s.parts.plagues; s.level = 3; pass_(s, 8 * 3600); ok(told_(heard, "plague").is_empty() and q.state() == {} and q.wait < 0.0, "nothing before its rank")
	s.level = 4; var omen := func(): return q.now and not q.now.on
	var count := pass_(s, 9000, omen); ok(count >= P.every.x and count <= P.every.y + 1.0, "the first omen after %d s" % count); var kind: String = q.now.kind; ok(q.state() == {kind = kind, on = false, left = P.omen, n = 0}, "an omen: %s" % q.state())
	var first: Array = told_(heard, "plague")[0]; ok(first[1].slice(0, 3) == [kind, 0, P.omen] and first[1][3].size() == 2 and first[2] == 0, "everybody sees which: %s" % [first]); ok(s.fac.hindered.is_empty() and s.sunlight() == s.sunlight(), "no harm yet")
	count = pass_(s, 200, func(): return q.now and q.now.on); ok(count == P.omen, "%d s after its omen" % count)
	# twelve in a row
	var kinds := [kind]; for i in 11: q.finish(false); pass_(s, 9000, omen); kinds.append(q.now.kind); pass_(s, 70, func(): return q.now.on)
	for i in 11: ok(kinds[i] != kinds[i + 1], "never the same twice: %s" % [kinds.slice(i, i + 2)])
	ok(kinds.has("frogs") and kinds.has("locusts") and kinds.has("darkness") and kinds.has("blood"), "each of them comes: %s" % [kinds])
	# only while somebody has been on for ten minutes
	q.finish(false); var wait: float = q.wait; s.leave(1); pass_(s, 3000); ok(q.wait == wait, "nobody is on"); s.join(1, "A"); pass_(s, 599); ok(q.wait == wait, "nor for so long yet"); pass_(s, 11); ok(absf(wait - q.wait - 10.0) < 1.1, "now it falls: %.0f" % (wait - q.wait))
	# a raid holds it back, also in the middle of the omen
	s.raid = {state = "warn", t = 50.0}; pass_(s, 9000); ok(q.now == {} and q.wait <= 0.0, "not during a raid"); s.raid = {}; pass_(s, 1); ok(q.now and not q.now.on, "right after it"); pass_(s, 30); s.raid = {state = "fight", t = 50.0}; pass_(s, 300); ok(not q.now.on and q.now.t <= 1.0, "the last second waits"); s.raid = {}; pass_(s, 2); ok(q.now.on, "and then it is here")
	# switched off
	q.finish(false); q.begin("blood"); ok(not s.fac.hindered.is_empty(), "blood"); s.request(1, "rule", ["plagues", false]); run(s, 1.0); ok(q.now == {} and s.fac.hindered.is_empty(), "switched off, it is over"); pass_(s, 20000); ok(q.now == {}, "and none comes")
	ok(Data.RULES.get("plagues") == "Plagues", "with a switch")
	# only darkness is possible, and it was the last
	s = sim(); s.level = 4; s.raid_t = 1e9; s.join(1, "A"); q = s.parts.plagues; q._springs = []; q._looked = s.home(); q.last = "darkness"; pass_(s, 3 * 7200); ok(q.now == {}, "no plague that cannot be: %s" % [q.now]); q.last = "frogs"; pass_(s, 7300, func(): return q.now); ok(q.now.kind == "darkness", "darkness always can")
	# a rest stops all clocks
	var r := Rests_.new(5); r.old_hub(); r.level = 4; r.raid_t = 1e9; r.join(1, "A"); q = r.parts.plagues; pass_(r, 1000); wait = q.wait; r.rest = true; pass_(r, 20000); ok(q.wait == wait and q.now == {}, "nothing begins during a rest"); r.rest = false; q.begin("darkness"); pass_(r, 5); var left: float = q.state().left; r.rest = true; pass_(r, 900); ok(q.state().left == left, "nor goes on: %.0f" % left)
	# but whoever has a frog in hand or on their head is not left with it
	r.rest = false; q.finish(false); var a := works(r); var two := r.join(2, "B"); q.begin("frogs"); r.rest = true
	var take := func(k: int) -> void: for i in k: var o: Dictionary = q.frogs.filter(func(e): return e.at != 0)[0]; a.pos = r.terrain.at(r.fac.all[o.at].center() + Vector2(0, 2)); r.request(1, "frog_take", [o.i])
	take.call(2); two.pos = a.pos + Vector3(2, 0, 0); r.request(1, "frog_head", [2]); ok(q.heads.has(2) and q._in_hand(a).size() == 1, "one on a head, one in hand"); a.vehicle = r.spawn("harvester", Vector2(0, 34)).id; run(r, 0.2); ok(q._in_hand(a).is_empty() and q.frogs.all(func(o): return r.fac.pace(o.at) == 0.0), "a wheel empties the hands, resting or not"); a.vehicle = 0
	left = q.state().left; run(r, 61.0); ok(q.heads.is_empty() and q.state().left == left, "the head is free after a minute, and the plague waits"); var gone: int = q.frogs[0].at; r.construction.destroy(r.fac.all[gone], false); run(r, 0.2); ok(q.frogs.all(func(o): return r.fac.all.has(o.at)), "no frog without a stream")
	r.request(1, "rule", ["plagues", false]); run(r, 0.2); ok(q.now == {} and r.fac.hindered.is_empty(), "switched off in a rest, it is over")
	# the cloud waits, too
	r.rules.plagues = true; q.begin("locusts"); var fly: Vector2 = q.now.cloud.at; run(r, 3.0); ok(q.now.cloud.at == fly, "in a rest it does not fly"); r.rest = false; run(r, 1.0); ok(q.now.cloud.at != fly, "then it does")

## The day of rest and the plagues: neither asks for anybody while the other has them.
func test_plague_sabbath() -> void:
	var ends := func(world: Sim) -> void: world.parts.sabbath.time_left = 0.05; run(world, 0.2)
	var crew := func() -> Sim: var world := morning(2); world.clock = 0.2; works(world); world.level = 4; world.clock = 0.2699; return world   # a base, and in a moment first light
	for omen in [true, false]:
		var world: Sim = crew.call(); var plagues_ = world.parts.plagues; plagues_.begin("darkness", omen); run(world, 5.0); ok(not open_(world, "sabbath") and world.parts.sabbath.phase == "", "nobody is asked to rest in the middle of a plague"); plagues_.finish(false); run(world, 2.0); ok(open_(world, "sabbath"), "but after it")
	ok(Data.PLAGUE.omen + ["frogs", "locusts", "darkness", "blood"].map(func(k): return Data.PLAGUE[k].last).max() < (Data.SABBATH.till - Data.SABBATH.clock) * 1440.0 - 1.0, "the longest one leaves enough of the day to ask")
	# nor does one begin while they are asked, while they rest, or in the minute after it
	var s: Sim = crew.call(); var q = s.parts.plagues; var sab: Sabbath = s.parts.sabbath; run(s, 3.0); ok(open_(s, "sabbath"), "asked"); q._since = {1: -1e4, 2: -1e4}; q.wait = 0.0; run(s, 5.0); ok(q.now == {}, "no omen over the question")
	say_(s, "sabbath", [0, 0]); run(s, 0.3); ok(s.resting(), "they rest"); run(s, 100.0); ok(q.now == {} and s.resting(), "none in a rest"); s.great = true; run(s, 3.0); ok(s.raid.is_empty() and s.great, "nor the raid of rank 15")
	s.great = false; ends.call(s); ok(not s.resting(), "over"); run(s, 55.0); ok(q.now == {}, "a minute to go back to work"); run(s, 10.0); ok(q.now and not q.now.on, "then the omen")
	q.finish(false); sab.begin(); s.great = true; run(s, 3.0); ok(s.raid.is_empty(), "still not"); ends.call(s); run(s, 1.2); ok(s.raid.get("state") == "warn" and not s.great, "that raid has waited for the end of it")
	# one that is here when a rest begins all the same waits, with its harm
	s = crew.call(); q = s.parts.plagues; sab = s.parts.sabbath; sab.asked = 7; q.begin("locusts"); run(s, 2.0); sab.begin(); var was: Array = [q.now.t, q.now.cloud.at]; run(s, 30.0); ok([q.now.t, q.now.cloud.at] == was, "its clocks stand"); ends.call(s); run(s, 2.0); ok(q.now.t < was[0] and q.now.cloud.at != was[1], "and go on"); q.finish(false)
	# a game takes the frogs out of everybody's hands, not off their heads
	var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; q.begin("frogs"); sab.begin(); var take := func() -> void: var o: Dictionary = q.frogs.filter(func(e): return e.at != 0)[0]; a.pos = s.terrain.at(s.fac.all[o.at].center() + Vector2(0, 2)); s.request(1, "frog_take", [o.i])
	for i in 3: take.call()
	a.fair = true; b.fair = true; b.pos = a.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2]); ok(q._in_hand(a).size() == 2 and q.heads.has(2), "two in hand, one on a head"); var count: int = q.frogs.size()
	s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); ok(q._in_hand(a).size() == 2, "nothing has begun"); var i := 0; while s.parts.games.phase == "call" and i < 400: s.tick(); i += 1
	s.tick(); ok(s.parts.games.plays(a) and q._in_hand(a).is_empty(), "the game empties the hands"); ok(q.frogs.size() == count and q.frogs.all(func(o): return s.fac.all.has(o.at)), "each back on a stream"); ok(q.heads.has(2), "it stays on the head"); take.call(); ok(q._in_hand(a).is_empty(), "and none is taken up in a game")

func test_plague_frogs() -> void:
	var P: Dictionary = Data.PLAGUE.frogs; var s := sim(); var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	var p := works(s); var q = s.parts.plagues; var f := s.fac; var b := s.join(2, "B")
	var on := func() -> Array: return q.frogs.filter(func(frog): return frog.at != 0).map(func(frog): return frog.at)
	var sound_ := func(what: String) -> void:   # what every moment must hold
		var at: Array = on.call(); ok(at.all(func(num): return f.all.has(num) and f.pace(num) == 0.0) and f.hindered.size() == at.size(), "%s: only streams with a frog stand: %d of %d" % [what, f.hindered.size(), at.size()]); var each := {}; for ident in at: each[ident] = true
		var last_: Array = told_(heard, "frogs").filter(func(m): return m[2] == 0); if last_: var names: Array = last_[-1][1].map(func(e): return e[1]).filter(func(e): return e != 0); names.sort(); at.sort(); ok(names == at, "%s: all know which stand" % what)
		ok(each.size() == at.size(), what + ": one on each")
	q.begin("frogs"); ok(q.frogs.size() == 14 and on.call().size() == 14 and q.state() == {kind = "frogs", on = true, left = P.last, n = 14}, "14 at rank 4: %s" % q.state()); sound_.call("sat down")
	var tiles: Array = on.call().map(func(ident): return f.all[ident].pos.x); tiles.sort(); ok(on.call().all(func(num): return f.nat.belt_state(num).x > 0.0), "on running ones")
	var last: Factory.B = f.at(Vector2i(30, 20)); run(s, 30.0); var had: int = last.inv.get("plate", 0); run(s, 20.0); ok(last.inv.get("plate", 0) == had, "nothing arrives at the last chest"); ok(told_(heard, "frogs")[-1][1].size() == 14, "all are told where they sit")
	# by hand, four at once
	var near := func(frog: Dictionary, who: Sim.P) -> void: who.pos = s.terrain.at(f.all[frog.at].center() + Vector2(0, 2))
	var five: Array = q.frogs.slice(0, 5); var were: Array = five.map(func(frog): return frog.at); p.pos = s.terrain.at(f.all[were[0]].center() + Vector2(0, 5.0)); s.request(1, "frog_take", [five[0].i]); ok(five[0].by == 0, "too far")
	for i in 5: near.call(five[i], p); heard.clear(); s.request(1, "frog_take", [five[i].i]); if i < 4: ok(told_(heard, "frogs").size() == 1, "told at once, before the stream runs")
	ok(five.map(func(thing): return thing.by) == [1, 1, 1, 1, 0], "four at once, no fifth"); run(s, 0.2); ok(were.slice(0, 4).all(func(ident): return f.pace(ident) == 1.0) and f.pace(were[4]) == 0.0, "their streams run"); sound_.call("four taken"); ok(told_(heard, "frogs")[-1][2] == 1, "who was refused learns it alone")
	near.call(five[4], b); s.request(2, "frog_take", [five[0].i]); ok(five[0].by == 1, "not out of another's hands"); s.request(2, "frog_take", ["x"]); s.request(2, "frog_take", []); s.request(2, "frog_take", [99]); s.request(2, "frog_head", [{}]); s.request(2, "wood_cut", ["x", NAN]); s.request(2, "wood_cast", [0]); s.request(2, "wood_buy", []); s.request(2, "frog_free", []); ok(q.state().n == 14, "nonsense is nothing")
	# let go on dry ground, they sit again
	p.pos = s.terrain.at(Vector2(0, 30)); ok(not s.terrain.wet(0, 30), "dry"); s.request(1, "frog_free", []); ok(q.state().n == 14 and on.call().size() == 14, "they hop back"); sound_.call("let go")
	# the stream goes from under it
	var o: Dictionary = q.frogs[6]; var id: int = o.at; s.construction.destroy(f.all[id], false); run(s, 1.1); ok(o.at != 0 and o.at != id and f.all.has(o.at), "to another stream"); sound_.call("dismantled")
	id = o.at; s.construction.destroy(f.all[id], true); run(s, 1.1); ok(o.at != id and f.all.has(o.at), "destroyed as well"); id = o.at; var tile: Vector2i = f.all[id].pos; f.add("belt2", tile, 0); run(s, 0.1); ok(f.all[o.at].pos == tile and o.at != id, "a better one: it stays where it is"); sound_.call("replaced")
	for i in 60: if f.at(Vector2i(i - 30, 20)) == null: f.add("belt1", Vector2i(i - 30, 20), 0)
	# thorn and frog on one stream
	id = o.at; s.parts.land._thorn(id); ok(f.pace(id) == 0.0, "the worst counts"); near.call(o, p); s.request(1, "frog_take", [o.i]); ok(f.pace(id) == Data.LAND.thorn.pace, "the thorn stays"); s.parts.land.clear([id]); ok(f.pace(id) == 1.0, "and gives it back"); p.pos = s.terrain.at(Vector2(0, 30)); s.request(1, "frog_free", [])
	# whatever takes them off their feet: the frogs are loose again
	var hand := func(count: int, who: Sim.P) -> void: for k in count: var l: Array = q.frogs.filter(func(e): return e.at != 0); near.call(l[0], who); s.request(who.peer, "frog_take", [l[0].i])
	for why: String in ["held", "ride", "drive", "fallen", "leave"]:
		hand.call(3, p); p.pos = s.terrain.at(Vector2(0, 30)); ok(on.call().size() == 11, "%s: three in hand, %d sit" % [why, on.call().size()]); var car := 0
		match why:
			"held": s.seats.hold(p, -2, 0)
			"ride": p.worm = s.spawn("worm", Vector2(0, 60)).id
			"drive": car = s.spawn("harvester", Vector2(0, 34)).id; p.vehicle = car
			"fallen": s.harm.kill_player(p)
			"leave": s.leave(1)
		if why != "leave": run(s, 0.1)
		ok(q.state().n == 14 and on.call().size() == 14, "%s: they sit again, %d" % [why, on.call().size()]); sound_.call(why)
		p.worm = 0; p.vehicle = 0; p.dead = 0.0; p.hp = 100.0; if p.on: s.seats.let_go(p)
		if car: s.ents.erase(car)
		for e: Sim.Ent in s.ents.values(): if e.kind == "worm": s.ents.erase(e.id)
	p = s.join(1, "A")
	# gone for good: over the edge or in the water
	hand.call(4, p); p.pos = s.terrain.at(Vector2(Data.PLATEAU_R + 5.0, 0)); s.request(1, "frog_free", []); ok(q.state().n == 10 and q.frogs.size() == 10, "beyond the edge"); var pool: Array = q._waters()[0]; hand.call(1, p); p.pos = s.terrain.at(Vector2(pool[0], pool[1])); s.request(1, "frog_free", []); ok(q.state().n == 9, "in the water")
	# flung by the jawbone
	var left: Array = q.frogs.filter(func(e): return e.at != 0); var c: Vector2 = f.all[left[0].at].center(); ok(not Plagues.struck(c + Vector2(0, 5), Vector2(0, -1), c), "out of reach"); ok(not Plagues.struck(c + Vector2(0, 2), Vector2(0, 1), c), "behind them"); ok(Plagues.struck(c + Vector2(0, 2), Vector2(0, -1), c) and Plagues.struck(c, Vector2(0, 1), c), "before them, and under them")
	var before: int = q.state().n; s.gear = {}; p.pos = s.terrain.at(c + Vector2(0, 2)); s.request(1, "frog_smite", [[left[0].i]]); ok(q.state().n == before, "not without a jawbone"); s.gear[p.name] = ["jawbone"]; p.pos = s.terrain.at(c + Vector2(0, 5)); s.request(1, "frog_smite", [[left[0].i]]); ok(q.state().n == before, "too far")
	for bad: Array in [[], [3], [["x", {}, 99]], [null]]: s.request(1, "frog_smite", bad)
	ok(q.state().n == before, "nonsense flings none"); s.trust = true; s.request(1, "frog_smite", [[left[0].i, 99]]); ok(q.state().n == before - 1, "online by the word of who struck it, from where they were a moment ago"); s.trust = false; sound_.call("flung")
	# let go at the water, by the word of who did, though the host sees them a little behind
	var bank := Vector2(pool[0], pool[1]); while Plagues.shore(s.terrain, bank): bank.x += 0.5
	for off: float in [0.6, 3.0]: hand.call(1, p); p.pos = s.terrain.at(bank + Vector2(off, 0)); before = q.state().n; s.trust = true; s.request(1, "frog_free", [bank.x - 0.5, bank.y]); ok(q.state().n == before - 1, "gone, %.1f m behind" % off); s.trust = false
	hand.call(1, p); p.pos = s.terrain.at(Vector2(0, 30)); before = q.state().n; s.trust = true; s.request(1, "frog_free", [bank.x - 0.5, bank.y]); s.request(1, "frog_free", [NAN, 1.0]); s.trust = false; ok(q.state().n == before and on.call().size() == before, "but not from anywhere"); sound_.call("at the bank")
	# who carries a friend has no hands for them
	hand.call(1, p); s.seats.hold(b, -1, 0); run(s, 0.1); ok(on.call().size() == before, "lifting a friend lets them go"); near.call(q.frogs[0], p); s.request(1, "frog_take", [q.frogs[0].i]); ok(q.frogs[0].by == 0, "and none is taken"); s.seats.let_go(b)
	# no stream at all: nothing to sit on, so nothing to answer
	while q.now and q.frogs: hand.call(1, p); p.pos = s.terrain.at(Vector2(Data.PLATEAU_R + 5.0, 0)); s.request(1, "frog_free", [])
	ok(q.now == {} and told_(heard, "plague")[-1][1].slice(0, 2) == ["frogs", 3] and f.hindered.is_empty(), "all gone: answered"); run(s, 60); had = last.inv.get("plate", 0); run(s, 10); ok(last.inv.get("plate", 0) > had, "it runs again")
	s.level = Data.PROPHECIES.size() - 1; q.begin("frogs"); ok(q.frogs.size() == mini(P.most, P.base + P.rank * s.level), "%d at the last rank" % q.frogs.size()); sound_.call("many"); q.finish(false)

func test_plague_head() -> void:
	var s := sim(); var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	var p := works(s); var b := s.join(2, "B"); var q = s.parts.plagues; q.begin("frogs"); var take := func() -> Dictionary: var frog: Dictionary = q.frogs.filter(func(e): return e.at != 0)[0]; p.pos = s.terrain.at(s.fac.all[frog.at].center() + Vector2(0, 2)); s.request(1, "frog_take", [frog.i]); return frog
	var head := func() -> bool: return q.heads.has(2)
	var o: Dictionary = take.call(); b.pos = p.pos + Vector3(5, 0, 0); s.request(1, "frog_head", [2]); ok(not head.call(), "5 m away"); b.pos = p.pos + Vector3(2, 0, 0)
	b.fair = false; s.request(1, "frog_head", [2]); ok(not head.call(), "they take no part"); b.fair = true; s.rules.pranks = false; s.request(1, "frog_head", [2]); ok(not head.call(), "no pranks here"); s.rules.pranks = true; s.request(1, "frog_head", [1]); s.request(1, "frog_head", [7]); ok(q.heads.is_empty() and o.by == 1, "nobody else")
	s.parts.carry.rest[2] = s.time + 5.0; s.request(1, "frog_head", [2]); ok(not head.call(), "they rest from pranks"); s.parts.carry.rest.clear(); heard.clear()
	s.request(1, "frog_head", [2]); ok(head.call() and not s.parts.carry.chain.has(2), "there it sits, and holds nobody up"); ok(toasts_(heard) == ["A set a frog upon the head of B."] and told_(heard, "toast")[0][2] == 0, "said by name: %s" % [toasts_(heard)]); ok(q.state().n == 13 and told_(heard, "frogs")[-1][1].any(func(e): return e[2] == 2 and e[3]), "answered at once")
	take.call(); b.pos = p.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2]); ok(q.heads.size() == 1 and q.frogs.any(func(e): return e.by == 1), "one is enough"); p.pos = s.terrain.at(Vector2(0, 30)); s.request(1, "frog_free", [])
	run(s, 59.0); ok(head.call(), "a minute"); run(s, 1.2); ok(not head.call() and told_(heard, "frogs")[-1][1].all(func(e): return not e[3]) and q.state().n == 13, "then it is gone for good")
	take.call(); b.pos = p.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2]); heard.clear(); s.leave(2); var l := told_(heard, "frogs"); ok(l.size() > 0 and l[-1][2] == 0 and l[-1][1].size() == q.frogs.size() and l[-1][1].all(func(e): return not e[3]), "who leaves takes it along, and everybody is told: %d" % l.size()); b = s.join(2, "B"); b.fair = true
	for why: String in ["fair", "fallen", "rule", "plague"]:
		take.call(); b.pos = p.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2]); ok(head.call(), why)
		match why:
			"fair": b.fair = false
			"fallen": s.harm.kill_player(b)
			"rule": s.request(1, "rule", ["pranks", false])
			"plague": q.finish(false)
		run(s, 0.1); ok(head.call() == (why == "plague"), why + " ends it" if why != "plague" else "the end of the plague does not take it off"); b.fair = true; b.dead = 0.0; b.hp = 100.0; s.rules.pranks = true
	run(s, 60.0); ok(q.heads.is_empty() and told_(heard, "frogs")[-1][1].is_empty(), "nothing is left of it"); q.begin("frogs"); take.call(); b.pos = p.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2]); s.leave(2); run(s, 0.1); ok(q.heads.is_empty(), "nor of who left")

func test_plague_locusts() -> void:
	var L: Dictionary = Data.PLAGUE.locusts; var s := sim(); var heard := []; s.emit = func(msg, d, to = 0): heard.append([msg, d, to])
	s.raid_t = 1e9; s.level = 4; var p := s.join(1, "A"); var q = s.parts.plagues; var f := s.fac; for b: Factory.B in f.of("hub").duplicate(): f.remove(b)
	var wind := f.add("turbine", Vector2i(20, -20), 0); var mid := wind.center(); run(s, 0.2); var gen := f.gen; ok(absf(gen - 24.0) < 0.2, "24 kW: %.1f" % gen); ok(f.can_place("thumper", Vector2i(10, 10)) == "Needs open ground", "no horn on rock")
	q.begin("locusts"); ok(q.now.cloud.at.distance_to(mid) > 60.0 and q.now.cloud.to == mid, "it comes from afar"); run(s, 1.0); ok(absf(f.gen - 24.0) < 0.2, "no harm while it flies"); var at: Vector2 = q.now.cloud.at; run(s, 1.0); ok(absf(q.now.cloud.at.distance_to(at) - L.speed) < 0.6, "10 m a second"); ok(f.can_place("thumper", Vector2i(10, 10)) == "", "a horn anywhere: %s" % f.can_place("thumper", Vector2i(10, 10)))
	var settled := func() -> bool: return q.now and q.now.cloud.at == q.now.cloud.to
	var until := func(done_when: Callable, sec: float) -> float:
		var count := 0; while count < sec * 10.0 and not done_when.call(): s.tick(); count += 1
		return count * 0.1
	until.call(settled, 60); run(s, 0.2); ok(absf(f.gen - 2.4) < 0.1, "a tenth: %.2f" % f.gen)
	# a lily gives a tenth as well
	var lily := f.add("windtrap", Vector2i(16, -20), 0); f.add("belt1", Vector2i(16, -18), 1); f.add("silo", Vector2i(15, -17), 0); f.add("hub", Vector2i(-3, -3), 0); s.construction.recount(); run(s, 1.1); var m: int = f.made.get("water", 0); run(s, 30.0); ok(absi(f.made.get("water", 0) - m) <= 3 and f.made.get("water", 0) > m, "four a minute: %d in half" % (f.made.get("water", 0) - m)); ok(f.pace(lily.id) == L.gives, "a new one is caught, too")
	# it moves on
	f.remove(lily); var other := f.add("solar", Vector2i(-30, -20), 0); heard.clear(); var t: float = until.call(func(): return q.now.cloud.to == other.center(), 60); ok(t < L.stay, "moves on: after %.0f more" % t); ok(told_(heard, "locusts")[-1][1] == [mid, other.center(), 0] and f.pace(wind.id) == 1.0, "and lets it go: %s" % [told_(heard, "locusts")]); until.call(settled, 60); run(s, 0.1); ok(f.pace(other.id) == L.gives and f.pace(wind.id) == 1.0, "only what is under it")
	# smoke
	var bush := f.add("generator", Vector2i(-15, -20), 0); bush.inv = {fuel = 50}; run(s, 8.0); ok(q.now.driven == 0 and bush.active, "30 m are too far"); f.remove(bush); bush = f.add("generator", Vector2i(-20, -20), 0); bush.inv = {fuel = 50}; run(s, 2.0); ok(q.now.driven == 1 and q.now.cloud.to == mid, "20 m drive it off, to where there is no smoke: %s" % [q.now.cloud])
	# blows
	until.call(settled, 60); run(s, 5.5); p.pos = s.terrain.at(mid + Vector2(10, 0)); for i in 3: s.request(1, "attack", [false, 0.0, []]); run(s, 0.4)
	run(s, 1.0); ok(q.now.driven == 1, "three are not enough"); p.pos = s.terrain.at(mid + Vector2(25, 0)); s.request(1, "attack", [false, 0.0, []]); run(s, 1.0); ok(q.now.driven == 1, "nor one from outside"); p.pos = s.terrain.at(mid + Vector2(10, 0)); s.request(1, "attack", [true, 0.0, []]); run(s, 0.1); ok(q.now.driven == 2, "four are")
	# the horn, where the third time is the last
	f.remove(bush); until.call(func(): return settled.call() and q.now.cloud.stay > 1.0, 90); var c: Vector2 = q.now.cloud.at; f.add("thumper", Factory.tile(Vector3(c.x + 9, 0, c.y)), 0); ok(not s.serpents.noises().any(func(count): return count[1] == 28.0), "a horn on rock calls no serpent"); run(s, 6.0); ok(q.now == {} and told_(heard, "plague")[-1][1].slice(0, 2) == ["locusts", 3], "three times: answered"); ok(f.hindered.is_empty() and f.can_place("thumper", Vector2i(10, 10)) == "Needs open ground", "as before")

## Where the cloud goes next, in a base of hundreds: the only flower without smoke, and at no cost anybody notices.
func test_plague_next() -> void:
	var s := sim(); var q = s.parts.plagues; s.join(1, "A"); var flowers := []; var bushes := []
	@warning_ignore("integer_division")
	for i in 500: flowers.append(Factory.B.new()); flowers[i].pos = Vector2i(i % 25 * 2, i / 25 * 2); flowers[i].size = 2
	@warning_ignore("integer_division")
	for i in 100: bushes.append(Factory.B.new()); bushes[i].pos = Vector2i(i % 10 * 5, i / 10 * 4); bushes[i].size = 2
	var smoke := {}; for b in bushes: smoke.get_or_add(Vector2i((b.center() / Data.PLAGUE.locusts.bush).floor()), []).append(b.center())
	var slow := func(at: Vector2) -> bool: return bushes.any(func(b): return b.center().distance_to(at) <= Data.PLAGUE.locusts.bush)
	var same := 0; for i in 400: var at := Vector2(s.rng.randf_range(-60, 160), s.rng.randf_range(-60, 160)); same += int(Plagues._smokes(smoke, at) == slow.call(at))
	ok(same == 400, "the squares know what every bush by itself knows: %d" % same)
	var best := INF
	for k in 5:
		var t0 := Time.get_ticks_usec(); for b in flowers: Plagues._smokes(smoke, b.center())
		best = minf(best, Time.get_ticks_usec() - t0)
	print("  500 flowers among 100 bushes %d us" % best); ok(best < 6000.0, "not 25 ms: %.0f us" % best)
	var f := s.fac; for i in 6: f.add("turbine", Vector2i(-40 + i * 3, -30), 0)
	for i in 3: f.add("generator", Vector2i(-40 + i * 6, -26), 0).inv = {fuel = 50}
	run(s, 1.0)
	var free := f.add("solar", Vector2i(30, 30), 0); for i in 30: ok(q._next(Vector2.INF) == free.center(), "to where no smoke is")
	f.remove(free); var into: Vector2 = q._next(Vector2.INF); ok(f.of("turbine").any(func(b): return b.center() == into), "and into it when it is everywhere")

func test_plague_darkness() -> void:
	var s := sim(); var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	var p := works(s); var q = s.parts.plagues; var f := s.fac; s.clock = 0.5; s.storm = 0.0; ok(s.sunlight() == 1.0, "noon"); var lamp := func(i: int, distance := 20.0) -> Factory.B: return f.add("lampstand", Factory.tile(Vector3(distance, 0, i * 4.0 - 12.0)), 0)
	var eye := f.add("turret", Vector2i(-20, 0), 0); f.add("generator", Vector2i(-10, -20), 0).inv = {fuel = 100}; run(s, 0.5)
	s.raid_t = 500.0; q.begin("darkness"); ok(s.sunlight() == 0.0, "no sun"); var enemy := s.spawn("enemy", eye.center() + Vector2(-20, 0), "raider"); enemy.maxhp = 1e6; enemy.hp = 1e6; s.defence.second(); ok(enemy.hp == 1e6, "20 m: unseen"); enemy.pos = eye.center() + Vector2(-12, 0); s.defence.second(); ok(enemy.hp < 1e6, "12 m: seen"); s.ents.erase(enemy.id); run(s, 5); ok(s.raid_t == 500.0, "no raid comes nearer: %.1f" % s.raid_t)
	s.great = true; run(s, 5); ok(s.raid.is_empty(), "nor the one of rank 15"); var kept := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(kept.great, "which is not forgotten in a save"); kept.parts.plagues.finish(false); run(kept, 1.1); ok(kept.raid.get("state") == "warn" and not kept.great and kept.raid.budget > kept.raid_budget() * 2.1, "it comes with the light"); s.great = false
	# six, one more too far away, then the seventh
	for i in 6: lamp.call(i)
	run(s, 1.1); ok(q.now and q.state().n == 6, "six are not enough: %s" % q.state()); var far: Factory.B = lamp.call(6, 74.0); run(s, 1.1); ok(q.now and q.state().n == 6, "too far from home"); f.remove(far); heard.clear(); lamp.call(6); run(s, 1.1); ok(q.now == {} and told_(heard, "plague")[-1][1].slice(0, 2) == ["darkness", 3], "seven end it"); ok(s.sunlight() > 0.9 and s.mod("sight") == 1.0, "light again"); run(s, 5); ok(s.raid_t < 500.0, "raids as well")
	# without power
	for b: Factory.B in f.of("generator") + f.of("turbine") + f.of("solar") + f.of("hub"): f.remove(b)
	run(s, 0.5); ok(f.sat < 0.3, "no power: %.2f" % f.sat); q.begin("darkness"); for b: Factory.B in f.of("lampstand"): p.pos = s.terrain.at(b.center() + Vector2(0, 1.5)); s.request(1, "lamp_light", [b.id])
	run(s, 3.0); ok(q.now and q.state().n == 0 and q.state().out.is_empty(), "seven lit without power are none"); f.add("shack", Vector2i(-3, -3), 0); s.construction.recount(); f.add("generator", Vector2i(-10, -20), 0).inv = {fuel = 100}; run(s, 1.2); ok(q.now == {}, "with it they are")
	ok(p.hp == Data.PLAYER_HP and not Data.BUILDINGS.lampstand.has("tech") and f.can_place("lampstand", Vector2i(0, 40)) == "", "anybody may build one")
	s.credits = 0.0; q.begin("darkness"); for b: Factory.B in f.of("lampstand").duplicate(): f.remove(b)
	p.pos = s.terrain.at(Vector2(30, 0)); s.request(1, "build", ["lampstand", Vector2i(18, 0), 0]); ok(f.count.lampstand == 1 and q.now.deeds.get("A") == 1, "a lamp set up in the dark is a deed: %s" % [q.now.deeds]); p.pos = s.terrain.at(Vector2(0, 74)); s.request(1, "build", ["lampstand", Vector2i(0, 37), 0]); ok(f.count.lampstand == 2 and q.now.deeds.get("A") == 1, "not one that does not count: %s" % [q.now.deeds]); q.finish(false)
	q.begin("darkness"); for x: Factory.B in f.of("lampstand"): p.pos = s.terrain.at(x.center() + Vector2(0, 1.5)); s.request(1, "lamp_light", [x.id])
	ok(q.state().out.is_empty() and q.now.deeds == {A = 1}, "it may be lit for its light, and that is no deed either: %s" % [q.now.deeds]); q.finish(false)
	ok(["water", "edge"].all(func(x): return Plagues.WORDS.frogs[2].contains(x)), "both ways to be rid of frogs are named")

## It puts every lampstand out as it falls. Each has to be lit again, one that is set up in the dark burns already.
func test_plague_lamps() -> void:
	var s := sim(); var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	var p := works(s); var b := s.join(2, "B"); var q = s.parts.plagues; var f := s.fac; f.add("generator", Vector2i(-10, -20), 0).inv = {fuel = 100}; s.raid_t = 1e9; var need: int = Data.PLAGUE.darkness.stands
	var l := []; for i in need + 1: l.append(f.add("lampstand", Factory.tile(Vector3(20.0, 0, i * 4.0 - 12.0)), 0))
	run(s, 0.5); heard.clear(); q.begin("darkness"); var ids: Array = l.map(func(x): return x.id); ok(told_(heard, "plague")[0][1] == ["darkness", 1, Data.PLAGUE.darkness.last, ids], "all of them go out, and everybody is told which: %s" % [told_(heard, "plague")]); run(s, 2.1); ok(not q.now.is_empty() and q.state().get("out") == ids and q.state().n == 0, "seven that stood there end nothing: %s" % q.state())
	if q.now.is_empty(): return
	var by := func(who: Sim.P, i: int, off := 2.0) -> void: who.pos = s.terrain.at(l[i].center() + Vector2(off, 0)); s.request(who.peer, "lamp_light", [l[i].id])
	by.call(p, 0, 9.0); ok(q.state().n == 0, "not from there"); p.dead = 5.0; by.call(p, 0); p.dead = 0.0; ok(q.state().n == 0, "nor by the fallen"); s.seats.hold(p, -2, 0); by.call(p, 0); s.seats.let_go(p); ok(q.state().n == 0, "nor from the belly or a shoulder")
	for bad: Array in [[], [null], ["x"], [99999], [f.of("hub")[0].id if f.of("hub") else 0]]: s.request(1, "lamp_light", bad)
	by.call(p, 0); by.call(p, 0); ok(q.state().n == 1 and q.state().out == ids.slice(1) and q.now.deeds == {A = 1}, "lit, once: %s" % q.now.deeds); by.call(b, 0); ok(q.now.deeds == {A = 1}, "one that burns is nobody's deed"); by.call(b, 1); by.call(b, 2); ok(q.now.deeds == {A = 1, B = 2}, "by whoever lights it")
	# in the middle of it: saved, and seen by who joins
	var t := again_(s); t.join(1, "A"); ok(t.parts.plagues.state().get("out") == ids.slice(3) and t.parts.plagues._lamps() == 3 and t.views.welcome(1).parts.plagues.out == ids.slice(3), "saved with it: %s" % t.parts.plagues.state())
	for bad: Variant in [null, 5, [1], {"x": true, 1.5: 1, 99999: true, ids[0]: true}]: t.parts.plagues.take({now = {kind = "darkness", on = true, t = 50.0, out = bad}}); ok(t.parts.plagues.state().out == ([ids[0]] if bad is Dictionary else []), "strange: %s" % t.parts.plagues.state())
	# one goes, one is new
	s.construction.destroy(l[7], false); ok(q.state().out == ids.slice(3, 7), "one that is gone is not out: %s" % q.state()); var new := f.add("lampstand", Factory.tile(Vector3(26.0, 0, 0)), 0); ok(q.state().n == 4 and not new.id in q.state().out, "one set up in the dark burns at once")
	# a power cut: none burns, and each is as it was when it is over
	for x: Factory.B in f.of("generator") + f.of("turbine") + f.of("solar") + f.of("hub"): f.remove(x)
	run(s, 0.5); ok(f.sat < 0.3 and q.state().n == 0 and q.state().out.size() == 4, "a power cut: %s" % q.state()); f.add("hub", Vector2i(-3, -3), 0); s.construction.recount(); f.add("generator", Vector2i(-10, -20), 0).inv = {fuel = 100}; run(s, 0.5); ok(q.state().n == 4 and q.state().out.size() == 4, "after it each is as it was: %s" % q.state())
	# on a day of rest nothing goes on, but a hand may light a lamp
	s.parts.sabbath.phase = "rest"; s.parts.sabbath.time_left = 60.0; for i in [3, 4, 5, 6]: by.call(p, i)
	run(s, 2.0); ok(q.now and q.state().n == 8, "the darkness waits like everything else: %s" % q.state()); s.parts.sabbath.phase = ""; run(s, 2.1); ok(q.now.is_empty() and s.parts.games.wreaths.has("A"), "and ends after it: %s" % s.parts.games.wreaths)
	run(s, 1.0); ok(q._lamps() == 8, "with it gone all burn"); s.request(1, "lamp_light", [l[0].id])

## Great bows see no further than eyes do.
func test_plague_bows() -> void:
	var s := sim(); works(s); var q = s.parts.plagues; var bow := s.fac.add("harpoon", Vector2i(-30, 30), 0); run(s, 0.5); var far: float = bow.def.range
	var hit := func(at: float) -> bool: var e := s.spawn("worm", bow.center() + Vector2(0, at)); e.rogue = true; var had := e.hp; s.defence.second(); var r: bool = e.hp < had; s.ents.erase(e.id); return r
	ok(hit.call(far * 0.8) and hit.call(far * 0.4), "by day"); q.begin("darkness"); ok(not hit.call(far * 0.8) and hit.call(far * 0.4), "half as far in the darkness"); q.finish(false); ok(hit.call(far * 0.8), "and as before")

## All flowers in one place: the cloud flies off, and comes back to them.
func test_plague_cluster() -> void:
	var L: Dictionary = Data.PLAGUE.locusts; var s := sim(); s.raid_t = 1e9; s.level = 4; var p := s.join(1, "A"); var q = s.parts.plagues; var f := s.fac; var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	for i in 4: f.add("turbine", Vector2i(20 + i * 3, -20), 0)
	var mid := f.of("turbine")[0].center() as Vector2; q.begin("locusts"); var until := func(c: Callable, sec: float) -> float:
		var count := 0; while count < sec * 10.0 and not c.call(): s.tick(); count += 1
		return count * 0.1
	var sits := func() -> bool: return q.now.is_empty() or q._settled()
	for count in 2:
		until.call(sits, 60); run(s, 5.5); ok(f.hindered.size() == 4, "over all four: %d" % f.hindered.size()); p.pos = s.terrain.at(q.now.cloud.at + Vector2(0, 8)); heard.clear(); for i in 4: s.request(1, "attack", [false, 0.0, []]); run(s, 0.4)
		var from: Vector2 = heard.filter(func(m): return m[0] == "locusts")[0][1][0] if told_(heard, "locusts") else Vector2.ZERO; ok(q.now.driven == count + 1 and not q._settled() and f.hindered.is_empty(), "driven off, they rise: %s" % q.now.cloud); var far := [0.0]; if q._settled(): return
		if count == 0: var t := again_(s); ok(t.parts.plagues.now.cloud == q.now.cloud, "saved on its way: %s" % t.parts.plagues.now.cloud)
		var harm := [0]; var look := func() -> bool: far[0] = maxf(far[0], q.now.cloud.at.distance_to(from)); harm[0] += 0 if q._settled() else f.hindered.size(); return q._settled()
		var took: float = until.call(look, 60); ok(far[0] >= L.away - 1.5 and harm[0] == 0, "off some way: %.0f m" % far[0]); ok(took > 10.0 and took < 25.0 and q.now.cloud.at.distance_to(mid) < 20.0, "and back after %.0f s" % took); ok(told_(heard, "locusts").size() == 2, "each way is told")
	run(s, 5.5); p.pos = s.terrain.at(q.now.cloud.at + Vector2(0, 8)); for i in 4: s.request(1, "attack", [false, 0.0, []]); run(s, 0.4)
	ok(q.now.is_empty(), "the third time for good")

func test_plague_blood() -> void:
	var B: Dictionary = Data.PLAGUE.blood; var s := sim(); var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	var p := works(s); var q = s.parts.plagues; var f := s.fac; f.remove(f.of("solar")[0]); f.add("generator", Vector2i(-10, -20), 0).inv = {fuel = 100}
	var lily: Factory.B = f.of("windtrap")[0]; f.add("belt1", lily.pos + Vector2i(0, 2), 1); f.add("crate", lily.pos + Vector2i(0, 3), 0); var dry := f.add("refinery", Vector2i(0, -30), 0); f.set_recipe(dry, "refined"); var wet := f.add("refinery", Vector2i(6, -30), 0); f.set_recipe(wet, "fuel"); for b in [dry, wet]: b.inv = {raw_spice = 9, residue = 6, water = 3}
	run(s, 6.0); q.begin("blood"); var water: int = f.made.water; var fuel: int = wet.inv.water; run(s, 5.0); var made: int = f.made.get("fuel", 0); run(s, 15.0); ok(f.made.water == water, "lilies stand still: %d" % f.made.water); ok(f.made.refined >= 2, "a recipe without water works on: %s" % f.made.refined); ok(f.made.get("fuel", 0) == made and wet.inv.water == fuel and fuel > 0 and not wet.active, "one with water stands, and keeps it: %d" % wet.inv.water)
	ok(Array(f.nat.stuck()).slice(Array(f.nat.stuck()).find(wet.id)).slice(0, 2) == [wet.id, Data.IDX.water], "and says why"); var new := f.add("windtrap", Vector2i(-36, -30), 0); run(s, 1.1); ok(f.pace(new.id) == 0.0, "a new lily as well")
	p.pos = s.terrain.at(s.home() + Vector2(8, 0)); run(s, 93.0)
	# the springs
	var at: Array = q.now.springs.map(func(o): return Vector2(o[0], o[1])); ok(at.size() == B.springs and at.all(func(o): return s.terrain.wet(o.x, o.y) and s.terrain.height(o.x, o.y) < s.terrain.level - 0.29), "three, in the water"); ok(at[0].distance_to(at[1]) >= 25.0 and at[0].distance_to(at[2]) >= 25.0 and at[1].distance_to(at[2]) >= 25.0, "apart: %s" % [at]); var twin := sim(); works(twin); twin.parts.plagues.begin("blood"); ok(twin.parts.plagues.state().springs == q.state().springs, "the same in the same world")
	var by := func(x: Vector2, off := 0.0) -> void: p.pos = s.terrain.at(x + Vector2(off, 0))
	by.call(at[0]); s.request(1, "wood_cast", [0]); ok(q.state().n == 0, "with empty hands"); by.call(Vector2(200, 200)); s.request(1, "wood_cut", [205.0, 200.0]); ok(q.state().wood == {1: B.wood}, "from a tree: %s" % q.state().wood); s.request(1, "wood_cut", [205.4, 200.4]); ok(q.state().wood == {1: B.wood}, "not twice from one"); s.request(1, "wood_cut", [208.0, 200.0]); ok(q.state().wood == {1: B.wood}, "nor from afar"); s.request(1, "wood_cut", [195.0, 200.0]); ok(q.state().wood == {1: B.wood * 2}, "another")
	s.credits = B.price * s.cost_mul() * 2.0; var mast := f.add("mast", Vector2i(30, 0), 0); by.call(mast.center(), 12.0); s.request(1, "wood_buy", []); ok(q.state().wood == {1: B.wood * 2}, "not from there"); by.call(mast.center(), 4.0); s.request(1, "wood_buy", []); ok(q.state().wood == {1: B.carry} and is_equal_approx(s.credits, B.price * s.cost_mul()), "bought"); s.request(1, "wood_buy", []); ok(q.state().wood == {1: B.carry} and s.credits > 0.0, "no more than one can carry"); s.request(1, "wood_cut", [mast.center().x + 6.0, mast.center().y]); ok(q.state().wood == {1: B.carry}, "from a tree neither")
	by.call(at[0], 8.0); s.request(1, "wood_cast", [0]); ok(q.state().n == 0, "too far"); by.call(at[0], 4.0); s.request(1, "wood_cast", [0]); s.request(1, "wood_cast", [0]); ok(q.state().n == 1 and q.state().wood == {1: B.carry - B.wood} and q.state().springs[0][2] and not q.state().springs[1][2], "one healed, once"); s.request(1, "wood_cast", [9]); s.request(1, "wood_cast", [-1])
	by.call(at[1]); s.request(1, "wood_cast", [1]); by.call(at[2]); s.request(1, "wood_cast", [2]); ok(q.now == {} and told_(heard, "plague")[-1][1].slice(0, 2) == ["blood", 3], "three: answered"); water = f.made.water; run(s, 5.0); ok(f.made.water > water and f.pace(new.id) == 1.0, "the waters are healed"); by.call(s.home(), 8.0); run(s, 3.0); ok(q.state() == {} and f.made.get("fuel", 0) > made, "and burns")

func test_plague_ends() -> void:
	var last := {frogs = 600, locusts = 480, darkness = 360, blood = 600}
	for kind: String in last:
		var world := sim(); var heard := []; world.emit = func(m, d, to = 0): heard.append([m, d, to])
		var p := works(world); var plagues_ = world.parts.plagues; var f := world.fac; f.add("worm_pen", Vector2i(-60, 0), 0); world.clock = 0.4; world.storm_t = 1e9; world.rogue_t = 1e9; world.contract_t = 1e9; var told := Probe_.new(); world.add_part("probe", told)
		var look := func() -> Array: return [f.hindered.duplicate(true), world.mod("sun"), world.mod("sight"), world.mod("raids"), f.horn_anywhere]
		var before: Array = look.call(); var all := f.all.size(); plagues_.begin(kind); ok(look.call() != before or kind == "locusts", "%s: harm" % kind); heard.clear(); f.nat.set_mstate(f.of("worm_pen")[0].id, PackedFloat32Array([0, 0, 0, 100, 0]))
		world.storage.erase("plate"); var had: Dictionary = world.storage.duplicate(); var t := 0; while plagues_.now and t < 700: run(world, 1.0); t += 1
		ok(absi(t - last[kind]) <= 1, "%s: by itself after %d s" % [kind, t]); ok(told_(heard, "plague")[-1][1].slice(0, 2) == [kind, 2] and look.call() == before, "%s: as before" % kind); ok(f.all.size() == all and world.storage == had, "%s: nothing is lost: %d of %d" % [kind, f.all.size(), all])
		var end: Array = told.told.filter(func(h): return h[0] == "plague"); ok(end == [["plague", "", [kind]]], "told once: %s" % [end])
		# answered: no talents, but whoever did most wears a wreath
		world.stats.earned = 1e5; plagues_.begin(kind); plagues_.now.deeds = {A = 1, B = 2}; told.told.clear(); heard.clear(); var purse := world.credits; var got_: Games = world.parts.games; ok(got_.wreaths.is_empty(), "none for one that ended by itself"); plagues_.finish(true)
		ok(world.credits == purse and world.stats.earned == 1e5, "%s: it pays nothing" % kind); ok(told_(heard, "plague")[-1][1].slice(0, 2) == [kind, 3] and look.call() == before, "%s: answered" % kind); ok(got_.wreaths == {B = 7} and world.views.slow_state().parts.games == {wreaths = ["B"]}, "until the seventh day: %s" % [got_.wreaths])
		ok(told.told == [["plague", "B", [kind]]], "who did most, and no game was won: %s" % [told.told]); ok(told_(heard, "game_end").is_empty() and toasts_(heard).back().ends_with(". B wears a wreath"), toasts_(heard).back())
		world.leave(2); run(world, 2.0); ok(got_.wreaths == {B = 7} and world.join(2, "B").name == "B" and world.views.slow_state().parts.games.wreaths == ["B"], "it waits for whoever has left"); world.leave(2)
		plagues_.begin(kind); plagues_.now.deeds = {A = 1}; heard.clear(); plagues_.finish(true); ok(toasts_(heard).back().ends_with(". You wear a wreath") and got_.wreaths.has("A"), "alone, too: %s" % toasts_(heard).back()); got_.wreaths.clear()
		plagues_.begin(kind); plagues_.now.deeds = {A = 1, B = 2}; heard.clear(); plagues_.finish(true); ok(toasts_(heard).back().ends_with(". B wears a wreath") and got_.wreaths.keys() == ["B"], "who has left did most: %s" % toasts_(heard).back()); got_.wreaths.clear()
		plagues_.begin(kind); heard.clear(); plagues_.finish(true); ok(got_.wreaths.is_empty() and toasts_(heard).back() == Plagues.WORDS[kind][3], "nobody's doing: %s" % toasts_(heard).back()); ok(p.name == "A", "both")
	# one wreath each, and the later end counts
	var s := sim(); works(s); var q = s.parts.plagues; var g: Games = s.parts.games; s.raid_t = 1e9; var won := func(day: int, clock: float) -> int: s.days = day - 1; s.clock = clock; q.begin("darkness"); q.now.deeds = {A = 1}; q.finish(true); run(s, 1.1); return g.wreaths.get("A", 0)
	g.wreaths.A = 7; ok(won.call(3, 0.5) == 7, "from a game and from a plague alike"); ok(won.call(7, 0.2) == 14, "not one that withers within minutes"); g.wreaths.clear(); s.parts.sabbath.asked = 0; ok(won.call(7, 0.5) == 14, "on the seventh day, before the question"); s.parts.sabbath.asked = 7; ok(won.call(7, 0.5) == 14, "and after it")
	ok(again_(s).parts.games.wreaths == {A = 14}, "kept"); s.days = 13; s.clock = 0.2699; run(s, 1.1); ok(g.wreaths.is_empty(), "withered")

func test_plague_save() -> void:
	for kind: String in ["frogs", "locusts", "darkness", "blood"]:
		var world := sim(); var p := works(world); var b := world.join(2, "B"); var q = world.parts.plagues; q.last = "blood"; q.begin(kind); run(world, 45.0)
		if kind == "frogs":
			for i in 2: var o: Dictionary = q.frogs.filter(func(e): return e.at != 0)[0]; p.pos = world.terrain.at(world.fac.all[o.at].center() + Vector2(0, 2)); world.request(1, "frog_take", [o.i])
			b.pos = p.pos + Vector3(2, 0, 0); world.request(1, "frog_head", [2])
		if kind == "blood": p.pos = world.terrain.at(Vector2(200, 200)); world.request(1, "wood_cut", [203.0, 200.0]); q.now.springs[1][2] = true
		var t := Sim.from_save(bytes_to_var(var_to_bytes(world.to_save()))); var r = t.parts.plagues; ok(r.now and r.now.kind == kind and r.now.on and absf(r.now.t - q.now.t) < 0.2 and r.last == "blood" and r.wait == q.wait, "%s goes on: %s" % [kind, r.state()]); t.join(1, "A"); t.raid_t = 1e9; run(t, 1.1)
		match kind:
			"frogs": ok(r.state().n == 14 and r.frogs.all(func(o): return o.at != 0 and o.by == 0 and t.fac.pace(o.at) == 0.0) and t.fac.hindered.size() == 14, "whoever was held sits: %d" % r.state().n)
			"locusts": ok(r.now.cloud.to == q.now.cloud.to and t.fac.horn_anywhere, "the cloud"); t.fac.tick(0.1); ok(t.fac.hindered.keys() == world.fac.hindered.keys() and not t.fac.hindered.is_empty(), "and what it sits on")
			"darkness": ok(t.sunlight() == 0.0, "dark")
			"blood": ok(r.state().n == 1 and r.state().wood == {1: 10} and r.state().springs == q.state().springs, "springs and wood: %s" % r.state()); t.players[1].pos = t.terrain.at(Vector2(200, 200)); t.request(1, "wood_cut", [203.0, 200.0]); ok(r.state().wood == {1: 10}, "that tree is cut")
		ok(t.views.welcome(1).parts.plagues.kind == kind and t.views.welcome(1).parts.plagues.say == Plagues.WORDS[kind][2], "who joins sees it, and what to do")
		var u := sim(); works(u); u.parts.plagues.begin(kind, true); u = Sim.from_save(bytes_to_var(var_to_bytes(u.to_save()))); u.join(1, "A"); var hi: Dictionary = u.views.welcome(1).parts.plagues; ok(not hi.on and hi.omen == Plagues.WORDS[kind].slice(0, 2) and not hi.has("say"), "nor is an omen lost: %s" % hi)
		for bad: Variant in [{now = 5, wait = "x"}, {}, {now = {}}, {now = {kind = "hail", on = true}}, {now = {kind = kind}, last = 3, wait = INF}, {now = {kind = kind, on = 1, t = NAN, frogs = [1, [2], ["x", 0, 0]], cloud = 7, driven = "a", blows = [], springs = [[1]], cut = {}, wood = [3], deeds = {a = "b", c = 4}}},
				{now = {kind = kind, on = true, t = 1e9, frogs = [[99999, 1e9, NAN]], cloud = {at = Vector2(NAN, 0), to = 1}, springs = {}, cut = [1], wood = {A = -5, B = 1e9}, deeds = 1}}]:
			r.take(bad); run(t, 1.2); ok(r.state() == {} or r.state().left <= Data.PLAGUE[kind].last, "strange: %s" % r.state())
		r.take({}); ok(r.now == {} and t.fac.hindered.is_empty() and t.mod("sun") == 1.0 and not t.fac.horn_anywhere, "nothing is left")
	var s := sim(); var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.parts.erase("plagues"); ok(Sim.from_save(d).parts.plagues.state() == {}, "a save without")
