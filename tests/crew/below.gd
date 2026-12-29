extends CrewScene
## A chariot drives through beneath the shell while it crosses its track, with the guest on its back: both go their way, whoever is on them stays.

const X := 24   ## tiles of track to either side
func _row(s: Sim) -> int:
	for y in range(20, 70): if range(-X, X + 1).all(func(x): return s.fac.can_place("track", Vector2i(x, y)) == "") and [-X, X - 2].all(func(x): return s.fac.can_place("stop", Vector2i(x, y - 4), 1) == ""): return y
	return -1

func host(b) -> void:
	var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var q: Sim.P = s.players[g]; s.techs.merge({chariots = true, autopilot = true}); s.credits = 50000.0; for k in Data.ITEMS: s.storage[k] = 2000
	var y := _row(s); if not b.ok(y > 0, "room for a track"): return
	b.w.guess.act("line", ["track", range(-X, X + 1).map(func(x): return [Vector2i(x, y), 1])]); for x in [-X, X - 2]: b.w.guess.act("build", ["stop", Vector2i(x, y - 4), 1])
	var c = s.parts.chariots; await b.until(func(): return c.stops.size() == 2, 3, "two stops"); await b.put_at((s.fac.all[c.stops.keys()[0]] as Factory.B).center() + Vector2(0, 10)); await b.wait(0.4); Net.send("chariot_buy", [c.stops.keys()[0]]); await b.until(func(): return not c.list.is_empty(), 3, "a chariot"); var id: int = c.list[0].id; c.of(id).orders = [[c.stops.keys()[1], 0, 1], [c.stops.keys()[0], 0, 1]]; c._sync()
	# across the track, as long as the chariot goes to and fro on it
	var e := shell(b, Vector2(0, y * 2.0 + 44.0), 0.0); await aboard_(b, e); b.mark("there"); await b.until(func(): return q.on == e.id and Deck.on_top(q.deck), 40, "the guest up there"); b.key(KEY_W, true); var under := [INF, 0.0, true]; var o: Sim.Ent = s.ents[id]; var hp := e.hp; var was := [o.pos]; var way := [0.0]; var pieces: int = s.fac.all.size()
	await b.until(func(): under[0] = minf(under[0], absf(o.pos.x - e.pos.x) + maxf(0.0, absf(o.pos.y - e.pos.y) - 38.0)); way[0] += o.pos.distance_to(was[0]); was[0] = o.pos; under[2] = under[2] and q.on == e.id and p.vehicle == e.id; return e.pos.y < y * 2.0 - 30.0 or under[0] < 4.0 and e.pos.y < y * 2.0, 30, "the track to be behind")
	b.key(KEY_W, false); b.ok(under[0] < 17.0, "the chariot has been beneath the shell: %.1f m from its middle" % under[0]); b.ok(under[2] and e.hp == hp and s.fac.all.size() == pieces and c.of(id) != null and way[0] > 40.0, "nobody is thrown, nothing is harmed, and it has gone %.0f m" % way[0]); b.ok(b.w.ents.people[g].on == e.id, "the guest is seen up there"); b.mark("over")

func guest(b) -> void: await b.wait_mark("there", 40); await climb(b, Vector3(3, 0, 8)); await b.wait_mark("over", 60); b.ok(b.w.player.on == b.w.ents.hull and Deck.on_top(b.w.feature("village").q), "up there all the way")
