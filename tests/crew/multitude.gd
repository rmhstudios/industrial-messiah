extends CrewScene
## Five shrines, and the guest feeds the pilgrims of one. All fifty follow the guest on both machines, kneel after them from the front to the back,
## carry what they gather to the stores, walk home when they drive off and come again, until they leave the game.

const MID := Vector2i(12, 34)   ## the tile the shrines stand around
func _crowd(b) -> NativeCrowd: return b.w.feature("multitude").crowd
## How many of them are so near to whoever that is.
func _near(b, who: int, r: float) -> int: return _by(b, b.w.ents.people[who].pos, r)
func _by(b, at: Vector3, r: float) -> int: var c := _crowd(b); return range(c.count()).filter(func(i): return c.place(i).distance_to(at) < r).size()
func _kneel(b, l: Array) -> int: var c := _crowd(b); return l.filter(func(i): return c.act_of(i) == 5).size()

## What was so nearest to that moment.
func _then(been: Array, t: float) -> Array: return been.reduce(func(x, y): return y if absf(y[0] - t) < absf(x[0] - t) else x)

func host(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); var q: Sim.P = s.players[g]; var m: Multitude = s.parts.multitude; var c := _crowd(b); var people: Dictionary = b.w.ents.people; Stage.rich(s, 9, false); s.parts.land.fix(1.0); var had := s.fac.all.keys(); Stage.put(s, "shack", MID + Vector2i(-16, 0)); Stage.shrines(s, 5, MID, 6.0)
	for id in s.fac.all: if id not in had: var x: Factory.B = s.fac.all[id]; s.emit.call("badd", [x.id, x.type, x.pos, x.rot, x.hp, "", ""], 0)
	s.storage.canned = 10; await b.until(func(): return c.count() == 50, 4, "fifty pilgrims"); b.ok(m.shrines.size() == 5 and m.lead == 0, "at five shrines, and they follow nobody")
	# where the guest sees each of them, against where they were here in the same moment. The word of it comes later, over a bad line half a second, and they have walked on by then
	var been := []; var off := {}; var hear := func(what, d): if what == "chat" and String(d[1]).begins_with("crew:guest:at "):
		var l := String(d[1]).get_slice("at ", 1).split_floats(" "); var then := _then(been, l[0]); for i in range(1, l.size(), 3): off[int(l[i])] = Vector2(l[i + 1], l[i + 2]).distance_to(then[1][int(l[i])])
	Net.message.connect(hear); b.mark("ready"); await b.until(func(): been.append([Time.get_unix_time_from_system(), range(50).map(func(i): var o := c.place(i); return Vector2(o.x, o.z))]); return off.size() == 50, 12, "the guest to say where it sees all fifty"); Net.message.disconnect(hear)
	b.ok(off.values().max() < 1.0, "each of them within a metre of where they are here: %.2f at worst" % off.values().max())
	# fed
	await b.until(func(): return s.storage.canned == 0, 40, "ten pots to be eaten"); await b.until(func(): return m.best == "Guest" and m.lead == g, 3, "them to follow the guest")
	# behind them
	await b.wait_mark("there", 40); await b.until(func(): return m.followers() == 50, 3, "all fifty of them"); await b.until(func(): return _near(b, g, 25.0) >= 45, 15, "them to have come along"); b.ok(c.count() == 50, "%d of %d stand within 25 m of the guest" % [_near(b, g, 25.0), c.count()]); await b.until(func(): return range(50).all(func(i): return c.act_of(i) == 0), 15, "all of them to stand still")
	# the wave
	var far := range(50); var at: Vector3 = people[g].pos; far.sort_custom(func(i, j): return c.place(i).distance_to(at) < c.place(j).distance_to(at)); b.ok(_kneel(b, far) == 0, "nobody kneels"); b.mark("kneel"); await b.until(func(): return people[g].anim & 31 == Figures.KNEEL, 4, "the guest to kneel"); var t0: float = b.t
	await b.until(func(): return b.t - t0 >= 1.0, 3, "a second")
	if b.t - t0 > 1.2: print("CREW host left out: whether the last eight wait. The picture came %.2f s after the guest knelt" % (b.t - t0))
	else: b.ok(_kneel(b, far.slice(42)) == 0, "of the last eight nobody kneels after %.2f s, of the first eight %d" % [b.t - t0, _kneel(b, far.slice(0, 8))])
	b.ok(_kneel(b, far) > 0, "but some do"); await b.until(func(): return b.t - t0 >= 2.5, 3, "more seconds"); b.ok(_kneel(b, far) >= 45, "%d kneel after %.2f s" % [_kneel(b, far), b.t - t0]); b.mark("up")
	# what they gather
	var brought := []; Net.message.connect(func(what, d): if what == "bring": brought.append(d)); s.storage.plate = 100; q.pack = {plate = 20}; await b.until(func(): return q.pack.is_empty(), 5, "the pack to be empty"); b.ok(s.storage.plate == 120, "all of it in the stores: %d" % s.storage.plate); await b.until(func(): return range(50).any(func(i): return c.place(i).distance_to(people[g].pos) > 9.0 and c.act_of(i) == 11), 3, "somebody on the way to the cottage")
	# wheels, and back
	var h := s.spawn("harvester", q.p2() + Vector2(6, 0)); h.maxhp = 600.0; h.hp = 600.0; b.mark("wheels"); await b.until(func(): return q.vehicle == h.id, 15, "the guest at the wheel"); var sat: Vector3 = people[g].pos; await b.until(func(): return m.lead == 0, 1.5, "them to follow nobody"); await b.until(func(): return b.w.feature("multitude").lead == 0, 1, "it to be known here")
	await b.wait_mark("home", 30); await b.until(func(): return _by(b, sat, 10.0) <= 12, 3, "them to go home here, too, away from where the guest sat down"); await b.until(func(): return m.lead == g, 25, "them to follow again")
	# gone
	await b.wait_mark("_done", 20); b.ok(m.lead == g, "until the last moment"); b.multiplayer.multiplayer_peer.disconnect_peer(g); await b.until(func(): return m.lead == 0 and m.best == "", 1.5, "nobody to be followed once the guest has left"); await b.until(func(): return b.w.feature("multitude").lead == 0, 1, "it to be known here"); await b.wait(1.0); b.ok(c.count() == 50, "they are all there")

func guest(b) -> void:
	await b.wait_mark("ready", 30); var f: Feature = b.w.feature("multitude"); var c := _crowd(b); var me: int = b.w.my_id; var p: Player = b.w.player; await b.until(func(): return c.count() == 50 and f.shrines.size() == 5, 3, "fifty pilgrims"); await b.wait(1.0); var o := p.p2(); var s: Vector2 = f.shrines[0]
	for k in 7: b.mark("at %.3f " % Time.get_unix_time_from_system() + " ".join(range(k * 8, mini(50, k * 8 + 8)).map(func(i): return "%d %.1f %.1f" % [i, c.place(i).x, c.place(i).z])))
	for q in f.shrines: if q.distance_to(o) < s.distance_to(o): s = q
	await b.walk_to(s + (o - s).normalized() * 5.0, 0.8); await b.look_at(b.w.terrain.at(s) + Vector3.UP * 1.2); await b.until(func(): return p.target.get("use", "") == "feed", 3, "the words \"Feed the pilgrims\""); b.ok(p.target.text == "Feed the pilgrims" and p.target.cost == {canned = 10}, "for ten pots: %s" % p.target); await b.press(KEY_E); b.ok(b.w.st.storage.canned == 0, "gone at once here: %s" % b.w.st.storage.get("canned"))
	await b.until(func(): return f.lead == me, 5, "them to follow"); var mid := Vector2.ZERO; for q in f.shrines: mid += q / 5.0
	await b.walk_to(mid + Vector2(-14, 4), 1.5); await b.walk_to(mid + Vector2(-20, 34), 1.5); b.mark("there"); await b.until(func(): return _near(b, me, 25.0) >= 45, 15, "them to have come along"); b.ok(c.count() == 50, "%d of %d stand within 25 m" % [_near(b, me, 25.0), c.count()])
	await b.wait_mark("kneel", 30); b.key(KEY_C, true); await b.until(func(): return _kneel(b, range(50)) >= 45, 4, "them to kneel"); await b.wait_mark("up", 20); b.key(KEY_C, false); await b.until(func(): return _kneel(b, range(50)) == 0, 5, "them to stand up")
	await b.wait_mark("wheels", 30); await b.until(func(): return b.w.ents.view.values().any(func(e): return e.kind == "harvester"), 3, "a harvester"); var h: Dictionary = b.w.ents.view.values().filter(func(e): return e.kind == "harvester")[0]; await b.walk_to(h.pos, 7.0); await b.press(KEY_E); b.ok(p.vehicle == h.id, "at the wheel"); await b.until(func(): return f.lead == 0, 3, "them to follow nobody")
	await b.until(func(): return _near(b, me, 10.0) <= 12, 20, "them to go home"); b.mark("home"); await b.wait(0.5); await b.press(KEY_E); b.ok(p.vehicle == 0, "on foot again"); await b.walk_to(mid + Vector2(-14, 4), 1.5); await b.until(func(): return f.lead == me, 30, "them to follow again")
