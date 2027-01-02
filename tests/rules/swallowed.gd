extends "res://tests/rules_spec.gd"
## Whoever a serpent swallows or who falls, and how friends get them back.

## The serpent swallows whole, never who is alone, the first time in a world and then every second time. After 50 s it gives them back by itself.
func test_jonah() -> void:
	var s := sim(); s.raid_t = 1e9; s.gear = {}; var a := s.join(1, "Ada"); a.pos = s.terrain.at(Data.erg_center(0)); var w := serpent(s, a.p2()); s.jaws.bite(w); ok(a.hp == 15.0 and a.on == 0 and s.parts.jonah.bites == 0 and not s.to_save().parts.has("jonah"), "alone: bitten as ever, and nothing is counted")
	var got := []; var q := pair(got); s = q[0]; a = q[1]; var b: Sim.P = q[2]; w = q[3]; var part: Part = s.parts.jonah; var told := Probe_.new(); s.add_part("probe", told); var had := a.load(); var at := w.pos
	s.jaws.bite(w); ok(a.on == w.id and a.seat == 100 and s.seats.in_belly(a) and a.hp == 100.0 and a.load() == had, "the first bite swallows, unhurt"); ok(b.on == 0 and b.hp == 100.0, "not the friend far away"); ok(part.bites == 1 and part.full(w.id) and s.to_save().parts.jonah == {bites = 1}, "counted")
	ok(said_(got, "swallowed") == [[1, w.id]] and said_(got, "toast") == [["Ada is swallowed. Wound it or sound a horn", "bad"], ["Wait, or friends wound it or sound a horn", "info"]] and got.all(func(g): return g[2] == (0 if g[0] != "toast" else 1 if g[1][0].begins_with("Wait, or") else 2)) and ["swallowed", "Ada", []] in told.told, "all are told, who can help hears how, and who is in there what may help: %s" % [got])
	# in there nothing reaches them, and nothing they do reaches the garden
	a.moving = true; a.shield = true; a.shield_hp = 60.0; s.clock = 0.5; ok(not s.afoot(a) and s.serpents.noises().is_empty(), "nobody hears them"); s.harm.hurt_player(a, 50.0, Vector2.ZERO); s.request(1, "took", [50.0, Vector2.ZERO, true, ""]); s.jaws.bite(w); s.request(1, "leave_seat", []); s.request(1, "attack", [true, 0.0]); ok(a.hp == 100.0 and a.on == w.id and w.hp == 900.0 and part.bites == 1, "nor hurts them, nor do they wound it from inside")
	s.parts.bells.worn[1] = {by = "Bo", t = 0.0, knelt = 0.0, stood = true}; ok(s.serpents.noises(true).is_empty(), "bells are silent in there"); s.parts.bells.worn.clear(); a.shield = false
	got.clear(); for t in 6: s.request(1, "writhe", []); s.request(2, "writhe", []); if t < 5: s.tick()
	ok(said_(got, "writhe") == [[w.id, 1], [w.id, 1]], "every half second a blow on the wall is shown to all: %s" % [said_(got, "writhe")])
	var states := {}; var slow := 0.0; for i in 390: var was := w.pos; s.tick(); states[w.state] = 1; slow = maxf(slow, w.pos.distance_to(was))
	ok(states.keys() == ["circle"] and w.t <= 10.0 and w.pos.distance_to(at) < 90.0 and a.on == w.id, "it stays near: %s, %.0f m" % [states.keys(), w.pos.distance_to(at)]); ok(absf(slow - 0.45) < 0.01, "at half its pace: %.2f" % slow); ok(a.p2() == w.pos, "and goes where it goes")
	w.pos = at + Vector2(0, 130); w.yaw = PI; run(s, 6.0); ok(w.pos.distance_to(at) < 125.0, "and turns back from far away: %.0f m" % w.pos.distance_to(at)); got.clear()
	run(s, 3.0); ok(a.on == w.id, "49 s"); run(s, 2.0); ok(a.on == 0 and s.terrain.is_rock(a.pos.x, a.pos.z) and not part.full(w.id) and w.state == "leave", "after 50 s on dry land"); var c: Array = said_(got, "coughed"); ok(c.size() == 1 and c[0][0] == 1 and c[0][1] == a.pos and c[0][3] == "land" and Vector2(c[0][2].x, c[0][2].z).length() < 3.01 and c[0][2].y == 4.0, "gently: %s" % [c])
	ok(["And it vomited out Ada upon the dry land.", "faith"] in said_(got, "toast") and ["freed", "Ada", ["land"]] in told.told and a.hp == 100.0 and a.load() == had, "as it is written: %s" % [said_(got, "toast")]); run(s, 8.0); ok(not s.ents.has(w.id), "and it is gone")
	# every second time
	var bite := func() -> Sim.Ent: a.pos = s.terrain.at(at); a.hp = 100.0; var v := serpent(s, at + Vector2(3, 0)); s.jaws.bite(v); return v
	bite.call(); ok(a.on == 0 and a.hp == 15.0 and part.bites == 2, "the second bites"); w = bite.call(); ok(a.on == w.id and a.hp == 100.0 and part.bites == 3, "the third swallows"); part.out(w.id, "wound"); run(s, 5.0)
## Who is swallowed together, and who is not at all.
func test_jonah_who() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; var part: Part = s.parts.jonah
	var again := func(count: int) -> Sim.Ent:
		for id in s.ents.keys(): if s.ents[id].kind == "worm": s.ents.erase(id)
		run(s, 5.0); part.bites = count; for p: Sim.P in s.players.values(): p.hp = 100.0; p.dead = 0.0; p.dodge = 0.0; p.pos = s.terrain.at(Data.erg_center(0) + Vector2(80, 0))
		a.pos = s.terrain.at(Data.erg_center(0)); return serpent(s, a.p2())
	b.pos = a.pos; s.jaws.bite(w); ok([a.seat, b.seat] == [100, 101] and a.on == w.id and b.on == w.id and part.bites == 1, "two in one bite"); run(s, 7.8); ok(a.on == w.id and b.on == w.id, "nobody is outside to help: as long as somebody alone waits"); run(s, 0.5); ok(a.on == 0 and b.on == 0 and s.ents[w.id].state == "leave", "both are let out")
	w = again.call(1); b.pos = a.pos; s.jaws.bite(w); ok(a.hp == 15.0 and b.hp == 15.0 and a.on == 0 and b.on == 0 and part.bites == 2, "two bitten in one bite, counted once"); b.pos.x += 80.0; a.pos.x += 80.0; run(s, 5.0); a.hp = 100.0; a.pos = s.terrain.at(w.pos); s.jaws.bite(w); ok(a.on == w.id, "its next bite is another one")
	w = again.call(0); b.dead = 5.0; s.jaws.bite(w); ok(a.hp == 15.0 and a.on == 0 and part.bites == 0, "the only friend has fallen: bitten, and not counted")
	w = again.call(0); a.dodge = 0.3; s.jaws.bite(w); ok(a.on == 0 and a.hp == 100.0 and part.bites == 0, "rolled away, and it does not count"); a.dodge = 0.0; var v := serpent(s, w.pos); s.jaws.bite(v); ok(a.on == v.id, "the next one swallows")
	w = again.call(1); a.dodge = 0.3; s.jaws.bite(w); ok(a.hp == 100.0 and part.bites == 1, "nor does a bite nobody was hurt by"); a.dodge = 0.0; a.block = true; a.block_t = 0.1; a.yaw = 0.0; w.pos = a.p2() + Vector2(0, -3); s.jaws.bite(serpent(s, w.pos)); ok(a.hp == 100.0 and part.bites == 1, "or that was turned aside"); a.block = false
	# the serpent of the bells has nothing to do with it, an ordinary one takes whoever wears them like anybody else
	w = again.call(0); w.home = 1; s.parts.bells.worn[1] = {by = "", t = 0.0, knelt = 0.0, stood = true}; s.jaws.bite(w); ok(a.on == 0 and a.hp == 25.0 and part.bites == 0, "bells: spared by their own, and not counted"); s.jaws.bite(serpent(s, w.pos)); ok(s.seats.in_belly(a), "swallowed by another"); s.parts.bells.worn.clear()
	# out of a harvester
	for odd in [0, 1]:
		w = again.call(odd); var h := s.spawn("harvester", w.pos + Vector2(4, 0)); h.maxhp = 100.0; h.hp = 100.0; a.pos = s.terrain.at(h.pos); a.vehicle = h.id; h.driver = 1; s.jaws.bite(w); ok(not s.ents.has(h.id) and a.vehicle == 0 and part.bites == odd + 1, "a harvester cast down")
		ok(a.on == w.id and a.hp == 100.0 if odd == 0 else a.on == 0 and a.dead > 0.0, "its driver is swallowed the first time, and as ever the second")
	# whoever carries and is carried
	w = again.call(0); b.pos = a.pos + Vector3(20, 0, 0); s.seats.hold(b, -1, 0); s.jaws.bite(w); ok(a.on == w.id and b.on != -1 and s.seats.held_by(-1).is_empty(), "nobody is carried into it"); w = again.call(0); a.pos = b.pos; s.seats.hold(a, -2, 0); s.tick(); w.pos = b.p2() + Vector2(9.5, 0); a.pos = s.terrain.at(w.pos); s.jaws.bite(w); ok(a.on == w.id and s.seats.held_by(-2).is_empty(), "off a friend's shoulder")
	# eight, and no more
	w = again.call(0); for i in range(3, 11): s.join(i, "P%d" % i).pos = a.pos
	b.pos = a.pos; s.jaws.bite(w); var seats := s.seats.held_by(w.id).map(func(p): return p.seat); seats.sort(); ok(seats == range(100, 108) and s.players.values().filter(func(p): return p.hp == 15.0).size() == 2 and part.bites == 1, "eight have room, the others are bitten: %s" % [seats])
## Wounded, startled by a horn, by its rider or slain it coughs them up, over open ground, and does not hurt them again at once.
func test_jonah_out() -> void:
	for sub in ["", "old"]:
		var found := []; var setup := pair(found); var world: Sim = setup[0]; var a: Sim.P = setup[1]; var b: Sim.P = setup[2]; var w: Sim.Ent; var part: Part = world.parts.jonah; var c := Data.erg_center(0)
		var open := func(p: Vector2) -> bool: var t := Factory.tile(world.terrain.at(p)); return world.fac.at(t) == null and not world.terrain.is_rock(p.x, p.y)
		var into := func() -> Sim.Ent: world.ents.clear(); run(world, 5.0); part.bites = 0; a.hp = 100.0; a.pos = world.terrain.at(c); var v := serpent(world, c + Vector2(3, 0), sub); world.jaws.bite(v); world.tick(); found.clear(); ok(a.on == v.id, "%s swallowed" % sub); return v
		var free := func(how: String) -> Array:
			var list := said_(found, "coughed"); ok(list.size() == 1 and list[0][0] == 1 and list[0][3] == how and a.on == 0 and part._full.is_empty() and a.hp == 100.0, "%s %s: %s" % [sub, how, list]); if list.is_empty(): return [Vector3.ZERO, Vector3.ZERO]
			var v: Vector3 = list[0][2]; ok(absf(v.length() - 12.0) < 0.01 and absf(v.y - 6.9) < 0.1 and a.pos == list[0][1] and absf(a.pos.y - world.terrain.height(a.pos.x, a.pos.z) - 3.0) < 0.01 and open.call(a.p2()) and open.call(a.p2() + Vector2(v.x, v.z).normalized() * 9.0), "%s %s: thrown well, %s" % [sub, how, v]); return list[0].slice(1, 3)
		w = into.call(); world.fight.hurt_worm(w, 79.0); ok(a.on == w.id, "79 do nothing"); world.fight.hurt_worm(w, 1.0); free.call("wound"); ok(w.state == "leave" and ["The serpent coughed up Ada", "good"] in said_(found, "toast"), "it has had enough")
		w = into.call(); var tail := w.pos; world.fight.hurt_worm(w, 1e9); free.call("slain"); ok(w.state == "leave" and w.hp == 0.0 and a.p2().distance_to(tail) < 7.0, "slain with somebody inside")
		# a horn, from the moment it is blown
		var horn := world.fac.add("thumper", Vector2i((c + Vector2(0, 40)) * 0.5), 0); horn.timer = 100.0; w = into.call(); run(world, 1.0); ok(a.on == w.id, "one that sounds already does not count")
		w.pos = horn.center() + Vector2(61.2, 0); world.request(2, "thump", [horn.id]); world.tick(); ok(a.on == w.id, "not from 61 m"); horn.timer = 50.0; world.tick(); w.pos = horn.center() + Vector2(59, 0); world.tick(); ok(a.on == w.id, "nor by coming near"); world.request(2, "thump", [horn.id]); world.tick(); free.call("horn"); world.fac.remove(horn)
		# its rider
		w = into.call(); w.sub = "brood"; world.request(2, "cough", [w.id]); world.request(1, "cough", [w.id]); ok(a.on == w.id, "nobody else's word"); world.gear = {Bo = ["hooks"]}; b.pos = world.terrain.at(w.pos); world.request(2, "mount", [w.id]); ok(b.worm == w.id and w.state == "ride", "it can be climbed"); world.request(2, "cough", [w.id + 1]); world.request(2, "cough", []); world.request(2, "dismount", []); world.tick(); ok(a.on == w.id and w.state == "circle", "let go of, it circles on"); world.request(2, "mount", [w.id]); world.request(2, "cough", [w.id]); free.call("rider"); ok(w.state == "ride" and b.worm == w.id, "and rides on"); world.request(2, "dismount", []); world.gear = {}; b.pos = world.terrain.at(c + Vector2(80, 0))
		# not into what stands ahead
		w = into.call(); var ahead := Vector2(-sin(w.yaw), -cos(w.yaw)); for i in range(-4, 5): var t := Vector2i(((w.pos + ahead * 12.0 + ahead.orthogonal() * i * 2.0) * 0.5).floor()); if world.fac.at(t) == null: world.fac.add("crate", t, 0)
		var l: Array = []; world.fight.hurt_worm(w, 80.0); l = free.call("wound"); ok(absf(angle_difference(atan2(-l[1].x, -l[1].z), w.yaw)) > 0.4, "past a row of chests"); for x: Factory.B in world.fac.of("crate").duplicate(): world.fac.remove(x)
		# the body that lets them go does not hurt them, for a moment
		@warning_ignore("standalone_ternary")
		w = into.call(); world.fight.hurt_worm(w, 80.0); w.state = "circle"; w.t = 0.0; for i in 39: a.pos = world.terrain.at(w.pos); world.jaws.bite(w) if i % 10 == 0 else null; world.tick()
		ok(a.hp == 100.0 and a.on == 0 and part.bites == 1, "four seconds of mercy: %.0f" % a.hp); for i in 14: a.pos = world.terrain.at(w.pos); world.tick()
		ok(a.hp < 100.0, "and no more")
	# several at once, each their own way
	var got := []; var q := pair(got); var s: Sim = q[0]; q[2].pos = q[1].pos; for i in [3, 4]: s.join(i, "P%d" % i).pos = q[1].pos
	s.jaws.bite(q[3]); s.fight.hurt_worm(q[3], 80.0); var ways := said_(got, "coughed").map(func(d): return atan2(d[2].x, d[2].z)); ok(ways.size() == 4 and range(4).all(func(i): return range(i).all(func(k): return absf(angle_difference(ways[i], ways[k])) > 0.24)), "four ways: %s" % [ways]); ok(["The serpent coughed up Ada, Bo, P3 and P4", "good"] in said_(got, "toast"), "one line")
## Among buildings, in the base, a rogue serpent finds the best way there is.
func test_jonah_base() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var part: Part = s.parts.jonah; var bad := []
	for i in range(8, 20, 2): for k in range(-8, 9, 4): s.fac.add("crate", Vector2i(i, k), 0)
	for i in 24:
		@warning_ignore("integer_division")
		s.ents.clear(); run(s, 5.0); part.bites = 0; got.clear(); var at := Vector2(20 + i % 6 * 3 + 0.5, -14 + i / 6 * 7 + 0.5); a.pos = s.terrain.at(at); var w := serpent(s, at); w.yaw = i * 1.1; s.jaws.bite(w); part.out(w.id, "wound" if i % 2 else "land"); var d: Array = said_(got, "coughed")[0]; var t := Factory.tile(d[1]); var to := Factory.tile(d[1] + Vector3(d[2].x, 0, d[2].z).normalized() * 9.0)
		if s.fac.at(t) != null or i % 2 and s.fac.at(to) != null: bad.append([i, t, to])
	ok(bad.is_empty(), "never into a chest: %s" % [bad])
## Nobody is left in there: not by the last friend, not by a save, not by leaving.
func test_jonah_ends() -> void:
	for how in ["leaves", "falls"]:
		var setup := pair(); var world: Sim = setup[0]; var pilgrim: Sim.P = setup[1]; world.jaws.bite(setup[3]); run(world, 3.0); if how == "leaves": world.leave(2)
		else: world.harm.kill_player(setup[2])
		run(world, 0.9); ok(pilgrim.on == 0 and world.terrain.is_rock(pilgrim.pos.x, pilgrim.pos.z) and pilgrim.hp == 100.0 and pilgrim.load() == 8 and setup[3].state == "leave", "the last friend %s: on the shore at once" % how)
	var q := pair(); var s: Sim = q[0]; var w: Sim.Ent = q[3]; s.jaws.bite(w); var plates: int = s.storage.plate; run(s, 1.0); s.leave(1); ok(s.storage.plate == plates + 7 and s.seats.held_by(w.id).is_empty(), "who leaves has the pack in the stores"); run(s, 0.2); ok(w.state == "leave" and not s.parts.jonah.full(w.id), "it is empty and goes"); var a := s.join(1, "Ada"); ok(a.on == 0 and a.hp == 100.0 and a.pack.is_empty() and a.pos == s.roster.arrival(1), "and comes back at home")
	q = pair(); s = q[0]; s.jaws.bite(q[3]); q[2].pos = q[1].pos; s.leave(1); s.leave(2); s.tick(); ok(not s.parts.jonah.full(q[3].id), "all leave in one tick")
	q = pair(); s = q[0]; s.jaws.bite(q[3]); s.ents.erase(q[3].id); s.tick(); ok(q[1].on == 0 and not s.parts.jonah.full(q[3].id), "a serpent that is simply gone holds nobody")
	q = pair(); s = q[0]; s.jaws.bite(q[3]); var d := s.to_save(); ok(d.storage.plate == s.storage.plate + 12, "saved with every pack in the stores"); var o := Sim.from_save(d); ok(o.parts.jonah.bites == 1 and o.players.is_empty() and o.parts.jonah._full.is_empty() and not o.ents.values().any(func(e): return e.kind == "worm"), "opened again: the count, and nobody inside")
	for junk in ["x", -3, 2.5, null, [1]]: o.parts.jonah.bites = 9; o.parts.jonah.take({bites = junk, other = 1}); ok(o.parts.jonah.bites == 0, "strange: %s" % [junk])
## Online their own machine says whether they rolled out of it.
func test_jonah_trust() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; var part: Part = s.parts.jonah; s.trust = true
	s.jaws.bite(w); ok(got == [["gulp", [w.id, 12.0, s.time, w.pos], 1]] and a.on == 0 and a.hp == 100.0 and part.bites == 0 and not part.full(w.id), "only asked: %s" % [got]); got.clear()
	for junk in [[], ["x"], [w.id + 1], [null]]: s.request(1, "gulped", junk)
	s.request(2, "gulped", [w.id]); ok(a.on == 0 and b.on == 0, "who was not asked is not believed"); run(s, 2.8); s.request(1, "gulped", [w.id]); ok(a.on == w.id and part.bites == 1, "within three seconds"); got.clear(); s.request(1, "gulped", [w.id]); ok(got.is_empty() and part.bites == 1, "once"); part.out(w.id, "wound"); s.request(1, "gulped", [w.id]); ok(a.on == 0, "and never again")
	run(s, 13.0); part.bites = 0; a.pos = s.terrain.at(Data.erg_center(0)); w = serpent(s, a.p2()); s.jaws.bite(w); run(s, 3.2); s.request(1, "gulped", [w.id]); ok(a.on == 0 and a.hp == 100.0 and part.bites == 0, "too late, or rolled away: nothing happened"); a.pos = s.terrain.at(w.pos); w.t = 0.0; run(s, 2.0); a.pos = s.terrain.at(w.pos); s.jaws.bite(w); s.request(1, "gulped", [w.id]); ok(a.on == w.id, "so the next one swallows"); part.out(w.id, "wound"); run(s, 13.0)
	# a real bite counts when their machine says that it hurt
	a.hp = 100.0; a.pos = s.terrain.at(Data.erg_center(0)); w = serpent(s, a.p2()); got.clear(); s.jaws.bite(w); ok(said_(got, "strike").size() == 1 and part.bites == 1, "a blow, not counted yet"); s.request(1, "took", [9.0, w.pos + Vector2(5, 5), true, ""]); ok(part.bites == 1, "another blow is not this one"); s.request(1, "took", [85.0, w.pos, true, ""]); ok(part.bites == 2 and a.hp == 6.0, "hurt: counted"); a.hp = 100.0; s.request(1, "took", [15.0, w.pos, true, ""]); ok(part.bites == 2, "once")
	s.ents.clear(); w = serpent(s, a.p2()); got.clear(); s.jaws.bite(w); s.ents.erase(w.id); s.request(1, "gulped", [w.id]); ok(a.on == 0 and part.bites == 2, "a serpent that is slain by then swallows nobody")
	# out of a harvester there is no way to roll, and they are asked once
	a.hp = 100.0; w = serpent(s, a.p2()); var h := s.spawn("harvester", w.pos); h.maxhp = 100.0; h.hp = 100.0; a.vehicle = h.id; h.driver = 1; got.clear(); s.jaws.bite(w); ok(said_(got, "gulp") == [[w.id, 0.0, s.time, w.pos]] and said_(got, "strike").is_empty() and a.vehicle == 0, "swept away: %s" % [said_(got, "gulp")]); s.request(1, "gulped", [w.id]); ok(a.on == w.id and a.hp == 100.0, "swallowed")
	# an old one reaches further
	s.leave(1); a = s.join(1, "Ada"); a.pos = s.terrain.at(Data.erg_center(0)); part.bites = 0; w = serpent(s, a.p2() + Vector2(20, 0), "old"); got.clear(); s.jaws.bite(w); ok(said_(got, "gulp") == [[w.id, 28.0, s.time, w.pos]], "the old serpent: %s" % [said_(got, "gulp")])
## Without water nobody grows weaker in there either.
func test_jonah_dry() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; s.jaws.bite(q[3]); run(s, 45.0); ok(s.seats.in_belly(a) and a.hp == 100.0, "unhurt: %.0f" % a.hp)
## Vomited out upon the dry land, wherever on the shore it is: they come down on rock, not only start there.
func test_jonah_land() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var part: Part = s.parts.jonah; var count := 0; var wet := []; var r := RandomNumberGenerator.new(); r.seed = 3
	for i in 150:
		s.ents.clear(); s.time += 10.0; part.bites = 0; got.clear(); var at := Data.erg_center(i % 3) + Vector2(r.randf_range(-90, 90), r.randf_range(-90, 90)); if s.terrain.is_rock(at.x, at.y): continue
		a.pos = s.terrain.at(at); var w := serpent(s, at); w.yaw = r.randf() * TAU; s.jaws.bite(w); part.out(w.id, "land"); var c: Array = said_(got, "coughed")[0]; var o: Vector3 = c[1]; var v: Vector3 = c[2]; count += 1
		while o.y > s.terrain.height(o.x, o.z): v.y -= 19.0 / 60.0; o += v / 60.0   # as Player falls
		if not s.terrain.is_rock(o.x, o.z): wet.append([at, c[1], c[2]])
	ok(count > 100 and wet.is_empty(), "%d of %d came down on the grass: %s" % [wet.size(), count, wet.slice(0, 3)])
## Ridden home and let go of with somebody inside, it goes on to the grass, never turns on the spot, and is no danger on the way.
func test_jonah_edge() -> void:
	var stuck := []
	for i in 24:
		var q := pair(); var s: Sim = q[0]; var w: Sim.Ent = q[3]; s.jaws.bite(w); var out := Vector2.from_angle(i * TAU / 24.0); w.pos = out * (138.0 if i % 2 else Data.PLATEAU_R + 3.0); w.yaw = atan2(out.x, out.y); w.state = "leave"; w.t = 0.0; var from := w.pos; var b: Sim.P = q[2]; var rock := s.terrain.is_rock(from.x, from.y); b.pos = s.terrain.at(from + out.orthogonal() * 3.0) if rock else s.roster.arrival(2); var far := 0.0
		for k in 100: s.tick(); far = maxf(far, w.pos.distance_to(from))
		if far < 15.0 or not s.seats.in_belly(q[1]) or b.hp < 100.0: stuck.append([i, far, w.state, b.hp])
	ok(stuck.is_empty(), "none turns on the spot: %s" % [stuck])
## When nobody living is outside any more nobody can help: then it lets them go after the time a lone player waits for the morning.
func test_jonah_all() -> void:
	for count in [2, 8]:
		var setup := pair(); var world: Sim = setup[0]; setup[2].pos = setup[1].pos; for i in range(3, count + 1): world.join(i, "P%d" % i).pos = setup[1].pos
		world.jaws.bite(setup[3]); ok(world.players.values().all(world.seats.in_belly), "%d of %d in one bite" % [count, count]); let_out(world, "%d of %d" % [count, count])
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.jaws.bite(q[3]); run(s, 20.0); bite_too(s, b); ok(s.seats.in_belly(a) and s.seats.in_belly(b) and a.on != b.on, "in two serpents"); let_out(s, "two serpents")
	q = pair(); s = q[0]; a = q[1]; b = q[2]; s.jaws.bite(q[3]); run(s, 45.0); bite_too(s, b); run(s, 4.8); ok(s.seats.in_belly(a), "whoever has less left"); run(s, 0.4); ok(a.on == 0 and s.seats.in_belly(b), "keeps less"); run(s, 12.0); ok(s.seats.in_belly(b), "and then there is somebody to help the other")
	for how in ["falls", "leaves", "lay there before"]:
		q = pair(); s = q[0]; a = q[1]; q[2].pos = a.pos; var c := s.join(3, "Cy"); c.pos = s.terrain.at(Vector2(60, 60)); if how == "lay there before": s.harm.kill_player(c)
		s.jaws.bite(q[3]); if c.dead == 0.0: run(s, 10.0); ok(s.seats.in_belly(a), "one is outside: no hurry")
		if how == "falls": s.harm.kill_player(c)
		elif how == "leaves": s.leave(3)
		let_out(s, "the last one outside " + how); ok(how == "leaves" or c.dead > 100.0, "and they can come for whoever lies")
	q = pair(); s = q[0]; a = q[1]; q[2].pos = a.pos; s.jaws.bite(q[3]); run(s, 5.0); s.join(3, "Cy"); run(s, 40.0); ok(s.seats.in_belly(a), "somebody comes: there is time again"); s.leave(3); let_out(s, "and goes, with little left", 5.0)
## Everybody who is in a belly now is out after that long, and not sooner.
func let_out(s: Sim, what: String, sec: float = Data.LAZARUS.soon) -> void:
	var l: Array = s.players.values().filter(s.seats.in_belly); run(s, sec - 0.2); ok(l.size() > 0 and l.all(s.seats.in_belly), "%s: %d wait" % [what, l.size()]); run(s, 0.5); ok(l.all(func(p): return p.on == 0 and p.hp == 100.0 and s.terrain.is_rock(p.pos.x, p.pos.z)), "%s: let out after %.0f s" % [what, sec])
## A second serpent has the other one, 80 m away.
func bite_too(s: Sim, b: Sim.P) -> void: s.parts.jonah.bites = 0; b.pos = s.terrain.at(Data.erg_center(0) + Vector2(80, 0)); s.jaws.bite(serpent(s, b.p2()))
## The day of rest holds nobody up who is in a belly or lies where they fell: their seconds run on. They have a voice, but no part in the games.
func test_rest_fallen() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var cy := s.join(3, "Cy"); var di := s.join(4, "Di"); cy.pos = s.terrain.at(Data.erg_center(0) + Vector2(60, 60)); di.pos = cy.pos; var g: Games = s.parts.games; var heard := []
	s.jaws.bite(q[3]); run(s, 10.0); s.harm.kill_player(b); s.parts.sabbath._ask("sabbath", "Rest?", func(i, v): heard.append([i, v.voters.size()]); s.parts.sabbath.begin()); for i in 4: s.request(i + 1, "vote", ["sabbath", 0])
	s.tick(); ok(heard == [[0, 4]] and s.resting(), "whoever is swallowed or has fallen is asked with the others: %s" % [heard])
	for i in 2: s.request(i + 1, "game_call", ["race"])
	ok(g.phase == "", "and calls no game")
	s.request(3, "game_call", ["race"]); for i in 2: s.request(i + 1, "game_join", [])
	ok(g.who.keys() == [3], "nor joins one"); s.request(3, "game_leave", [])
	run(s, 39.0); ok(s.seats.in_belly(a), "nearly 50 s"); run(s, 1.5); ok(a.on == 0 and s.terrain.is_rock(a.pos.x, a.pos.z) and s.resting(), "let go of on the dry land while all rests"); ok(absf(b.dead - 79.4) < 0.5, "and the other's count runs: %.1f" % b.dead)
	s.harm.kill_player(cy); s.harm.kill_player(di); s.harm.kill_player(a); ok([a, b, cy, di].all(func(p): return p.dead > 0.0 and p.dead <= Data.LAZARUS.soon), "nobody left to help"); run(s, Data.LAZARUS.soon + 0.2); ok(a.dead == 0.0 and s.resting(), "up in their bed as soon as ever")
	# a serpent that swallowed somebody before the rest can still be made to cough
	q = pair(got); s = q[0]; a = q[1]; s.jaws.bite(q[3]); s.parts.sabbath.begin(); got.clear(); s.parts.jonah.hurt(q[3], Data.JONAH.harm); ok(a.on == 0, "wounded, it coughs")
	q = pair(got); s = q[0]; s.parts.sabbath.begin(); got.clear(); s.jaws.bite(q[3]); ok(s.seats.in_belly(q[1]) and said_(got, "toast") == [["Ada is swallowed. Wound it", "bad"], ["Wait, or friends wound it", "info"]], "no horn sounds on that day: %s" % [said_(got, "toast")])
## A game that begins takes nobody's friend along, and no serpent takes anybody out of it.
func test_games_fallen() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; var g: Games = s.parts.games; var part = s.parts.lazarus; var cy := s.join(3, "Cy"); cy.pos = s.terrain.at(Vector2(60, 0)); w.pos = Data.erg_center(0) + Vector2(0, 100); s.parts.sabbath.begin()
	var begin := func(what: String) -> void: s.request(1, "game_call", [what]); s.request(3, "game_join", []); g.time_left = 0.01; s.tick()
	for what in ["race", "derby", "hide"]:
		a.pos = s.terrain.at(Vector2(30, 0)); b.pos = a.pos; b.dead = 0.0; b.pack = {plate = 5}; s.harm.kill_player(b); s.request(1, "bear", [2]); ok(b.on == -1, "carried home"); s.request(1, "game_call", [what]); ok(g.phase == "call" and b.on == -1, "%s: until it begins" % what); s.request(3, "game_join", []); g.time_left = 0.01; s.tick()
		ok(g.plays(a) and b.on == 0 and part.bodies.has(2) and b.pack == {plate = 5} and b.p2().distance_to(Vector2(30, 0)) < 3.0 and s.fac.at(Factory.tile(b.pos)) == null, "%s: set down where the carrier was, on: %d, %.1f m" % [what, b.on, b.p2().distance_to(Vector2(30, 0))]); var left := b.dead
		run(s, 5.0); ok(absf(left - b.dead - 5.0) < 0.2, "%s: and the count runs" % what); if what == "hide": a.pos = b.pos; s.request(1, "bear", [2]); s.request(1, "call", [2]); ok(b.on == 0 and b.dead > 0.0, "whoever plays does not carry")
		g._over([]); ok(a.p2().distance_to(Vector2(30, 0)) < 0.1 and a.on == 0, "%s: back beside them" % what); s.request(1, "bear", [2]); ok(b.on == -1, "%s: and up again" % what); s.request(1, "set_down", [a.pos])
	b.dead = 0.0; part.bodies.clear(); b.pos = s.terrain.at(Vector2(0, 60)); a.pos = s.terrain.at(Vector2(30, 0)); begin.call("hide"); a.pos = s.terrain.at(w.pos); s.jaws.bite(w); ok(a.on == 0 and a.hp == 100.0 and s.parts.jonah.bites == 0, "no serpent swallows whoever plays, nor counts it"); g._over([])
	a.pos = s.terrain.at(w.pos); s.request(1, "game_call", ["hide"]); s.request(3, "game_join", []); s.request(2, "game_join", []); s.jaws.bite(w); ok(s.seats.in_belly(a), "but while it is only called"); g.time_left = 0.01; s.tick(); ok(g.phase == "set" and g.who.keys() == [3, 2] and s.seats.in_belly(a), "it begins without them")
## Let go of at the plateau it comes up at the nearest open field, soon, and stays up there: a friend can cut it or mount it.
func test_jonah_up() -> void:
	var bad := []
	for i in 48:
		var q := pair(); var s: Sim = q[0]; var w: Sim.Ent = q[3]; s.jaws.bite(w); var out := Vector2.from_angle(i * TAU / 48.0); w.pos = out * 138.0; w.yaw = atan2(out.x, out.y); w.state = "leave"; w.t = 0.0; var from := w.pos; var below := 0.0; var turns := 0; var was := "leave"
		for k in 300: s.tick(); below += Data.TICK * float(w.state != "circle"); turns += int(w.state != was); was = w.state
		if below > 7.0 or turns > 1 or not s.seats.in_belly(q[1]) or s.terrain.is_rock(w.pos.x, w.pos.y): bad.append([i, "%.1f s under" % below, turns, w.state, w.pos.distance_to(from)])
	ok(bad.is_empty(), "up within 7 s, once and for good: %d of 48 not, %s" % [bad.size(), bad.slice(0, 6)])
## Whoever rides a serpent is out in the open as ever: seen and struck by raiders.
func test_rider() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; b.pos = s.terrain.at(Vector2(0, 14)); s.gear = {Ada = ["hooks"]}; s.clock = 0.5; w.state = "stage"; a.worm = w.id; w.driver = 1; s.tick();
	var e := s.spawn("enemy", w.pos + Vector2(20, 0), "raider"); e.maxhp = 60.0; e.hp = 60.0; e.state = "walk"; run(s, 1.0); ok(e.pos.distance_to(w.pos) < 18.5, "raiders come for them: %.1f m" % e.pos.distance_to(w.pos))
	e.pos = w.pos + Vector2(0, 1); e.yaw = 0.0; e.dist = 1.0; a.hp = 100.0; s.raiders.strike(e, Data.ENEMIES.raider); ok(a.hp < 100.0, "and strike them"); a.worm = 0; w.driver = 0; var h := s.spawn("harvester", w.pos); a.vehicle = h.id; h.driver = 1; a.hp = 100.0; s.raiders.strike(e, Data.ENEMIES.raider); ok(a.hp < 100.0, "whoever drives as well")
## A body lies on the ground, from wherever it was let go of.
func test_lazarus_air() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); b.pos = a.pos; s.harm.kill_player(b); var low := a.pos; var flat := func(what: String) -> void: ok(b.on == 0 and absf(b.pos.y - s.terrain.height(b.pos.x, b.pos.z)) < 0.01 and s.fac.at(Factory.tile(b.pos)) == null, "%s: %.1f m up" % [what, b.pos.y - s.terrain.height(b.pos.x, b.pos.z)]); a.pos = s.terrain.at(b.p2() + Vector2(1, 0)); b.dead = 120.0; s.request(1, "bear", [2]); ok(b.on == -1, "%s: and taken up again" % what)
	s.request(1, "bear", [2]); a.pos.y += 20.0; s.tick(); s.request(1, "set_down", [a.pos]); flat.call("set down in the air")
	a.pos.y += 20.0; s.tick(); a.hp = 100.0; s.harm.take_hit(a, 5.0, Vector2.ZERO, true, ""); flat.call("dropped in the air")
	var w := serpent(s, a.p2()); w.state = "stage"; s.gear = {Ada = ["hooks"]}; a.worm = w.id; w.driver = 1; s.tick(); s.request(1, "set_down", [a.pos]); a.worm = 0; w.driver = 0; flat.call("from a serpent's back"); s.ents.clear()
	var t := Factory.tile(low) + Vector2i(1, 0); var crate := s.fac.add("crate", t, 0); s.request(1, "set_down", [s.terrain.at(crate.center()) + Vector3.UP * 2.0]); flat.call("onto a chest"); s.fac.remove(crate)
	var h := s.spawn("harvester", a.p2()); a.vehicle = h.id; h.driver = 1; s.tick(); a.vehicle = 0; h.driver = 0; flat.call("by who climbs into something"); s.ents.clear()
	# a floor that is taken away
	s.request(1, "set_down", [low]); s.credits = 1e9; a.pos = s.terrain.at(Vector2(24, 24)); s.request(1, "build", ["room", Vector2i(16, 16), 0]); var floor_: Factory.B = s.fac.piece(Vector2i(17, 17), 0); b.pos = Vector3(35, floor_.level, 35); s.tick(); ok(absf(b.pos.y - floor_.level) < 0.01, "on a floor"); s.fac.remove(floor_); s.tick(); ok(absf(b.pos.y - s.terrain.height(35, 35)) < 0.01, "and on the ground when it is gone: %.2f" % (b.pos.y - s.terrain.height(35, 35)))
## Whoever bears the blame, inside a serpent or as a body: no bait, nothing lost, and the horns stay on. Nor does anybody bite a fruit from in there.
func test_belly_goat() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var g: Scapegoat = s.parts.scapegoat; g.goat = "Ada"; g._id = a.id; g.time_left = 3600.0; ok(g.bait().z > 0.0, "bait on their feet"); s.jaws.bite(q[3]); ok(s.seats.in_belly(a) and g.bait().z < 0.0, "none in a belly")
	var f: Fruit = s.parts.fruit; f.at = a.p2(); f.hang = ["abundance", "thorns", 3]; s.request(1, "bite", [3]); ok(f.eaten.is_empty(), "no fruit reaches in there"); f.hang = []; run(s, 5.0); ok(g.state().goat == "Ada", "horns stay on"); s.parts.jonah.out(q[3].id, "wound"); s.ents.clear(); ok(g.bait().z > 0.0, "bait again")
	s.harm.kill_player(a); run(s, 3.0); ok(a.dead > 100.0 and g.bait().z < 0.0 and g.state().goat == "Ada", "a body is no bait"); b.pos = a.pos; s.request(2, "call", [1]); ok(a.dead == 0.0 and g.bait().z > 0.0 and g.ward(a) == Data.GOAT.ward, "raised: as before")
	s.harm.kill_player(a); s.parts.votes.ask("x", "?", ["1", "2"], [1, 2], 20.0, func(_i, _v): pass); s.request(1, "vote", ["x", 1]); ok(s.parts.votes.now().who().any(func(w): return w[0] == "Ada"), "whoever has fallen may still answer")
## Raiders and blows go for people on their feet, not for who is inside something or lies fallen.
func test_afoot() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; ok(s.afoot(a), "on foot"); for k in ["vehicle", "worm", "on"]: a.set(k, 7); ok(not s.afoot(a), k); a.set(k, 0)
	a.on = -2; ok(s.afoot(a), "carried people can be hit"); a.on = 0; b.pos = s.terrain.at(Data.erg_center(0) + Vector2(24, 0)); s.jaws.bite(w); w.hp = 1e9; w.maxhp = 1e9
	var e := s.spawn("enemy", w.pos + Vector2(3, 0), "raider"); e.maxhp = 60.0; e.hp = 60.0; e.state = "walk"; w.state = "stage"; run(s, 1.0); ok(e.pos.distance_to(b.p2()) < 20.0 and a.hp == 100.0, "past the belly to the one outside: %.1f m" % e.pos.distance_to(b.p2()))
	e.pos = w.pos + Vector2(0, 1); e.yaw = 0.0; e.dist = 1.0; s.players.erase(2); s.raiders.strike(e, Data.ENEMIES.raider); ok(a.hp == 100.0 and a.on == w.id, "no blow reaches in there")
## Whoever falls beside a friend lies there with the pack, until the friend has carried them home and calls, or raises them on the spot.
func test_lazarus() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); var part: Part = s.parts.lazarus; var told := Probe_.new(); s.add_part("probe", told); var full := {plate = 7, gear = 1}
	var out := Data.erg_center(0); var fall := func(at := out) -> void: s.ents.clear(); b.dead = 0.0; b.hp = 100.0; a.pos = s.terrain.at(at + Vector2(3, 0)); b.pos = s.terrain.at(at); b.pack = full.duplicate(); s.harm.kill_player(b)
	s.harm.kill_player(b); b.dead = 0.0; got.clear(); told.told.clear(); fall.call()
	ok(b.dead == 120.0 and b.pack == full and part.bodies.has(2) and s.views.slow_state().parts.lazarus == {bodies = [2], linen = {}}, "the body stays, the pack on it"); ok(said_(got, "laid") == [[2, b.pos]] and said_(got, "died").size() == 1 and told.told == [["fell", "Bo", []]], "all are told where: %s" % [got])
	# home over a shoulder
	s.request(1, "bear", [2]); ok(b.on == -1 and b.seat == Sim.HELPED, "carried"); s.request(2, "kick", []); run(s, 20.0); ok(b.on == -1 and absf(b.dead - 100.0) < 0.2, "for as long as it takes"); got.clear(); s.request(1, "call", [2]); ok(b.dead > 0.0 and b.on == -1 and got.is_empty(), "not out there with a body on the shoulder")
	var bed := s.fac.add("bed", Vector2i(30, 0), 0); a.pos = s.terrain.at(bed.center() + Vector2(4, 0)); run(s, 0.2); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == 60.0 and b.pack == full and b.on == 0 and part.bodies.is_empty(), "come forth")
	ok(b.p2().distance_to(a.p2()) < 1.5 and part.state().linen[2] > 59.0, "beside the friend, in linen"); ok(said_(got, "spawn") == [b.pos] and said_(got, "risen") == [[2, 1, 1]] and said_(got, "toast") == [["Bo, come forth.", "faith"]] and told.told.slice(-2) == [["called", "Ada", ["Bo"]], ["rose", "Bo", []]], "said: %s" % [got])
	run(s, 59.5); ok(part.state().linen.has(2), "for a minute"); run(s, 1.0); ok(part.state().is_empty() and not s.views.slow_state().parts.has("lazarus"), "and no longer")
	a.yaw = PI * 0.5; for i in 4: fall.call(); s.request(1, "bear", [2]); a.pos = s.terrain.at(bed.center() + Vector2.from_angle(i * PI * 0.5) * 1.9); s.request(1, "call", [2]); ok(s.fac.at(Factory.tile(b.pos)) == null and b.p2().distance_to(a.p2()) < 1.5, "never into the bed: %s" % b.pos)
	# what counts as home
	fall.call(); s.request(1, "bear", [2]); a.pos = s.terrain.at(bed.center() + Vector2(6, 0)); s.request(1, "set_down", [s.terrain.at(bed.center() + Vector2(7, 0))]); ok(b.on == 0 and b.dead > 0.0, "set down"); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == 60.0 and b.pack == full, "beside a bed it need not be on the shoulder")
	var c := bed.center(); ok(part.place(c + Vector2(9.4, 0)) and not part.place(c + Vector2(9.6, 0)), "8 m from a bed, and a little for the line"); var h := s.fac.home().center(); ok(part.place(h + Vector2(0, 15.4)) and not part.place(h + Vector2(0, 15.6)), "14 m from the cottage")
	# where they fell
	fall.call(); part.linen.clear(); told.told.clear(); got.clear(); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == 25.0 and b.pack == {plate = 3} and b.p2() == out and part.linen.is_empty(), "on the spot, with half of it: %s" % [b.pack]); ok(said_(got, "risen") == [[2, 2, 1]] and said_(got, "toast") == [["Ada raised Bo up", "good"]] and told.told == [["called", "Ada", ["Bo"]], ["rose", "Bo", []]], "said: %s" % [got])
	for near in [["enemy", "walk"], ["worm", "circle"], ["worm", "emerge"]]:
		fall.call(); var e := s.spawn(near[0], out + Vector2(0, 11.9), "raider" if near[0] == "enemy" else ""); e.state = near[1]; got.clear(); s.request(1, "call", [2]); ok(b.dead > 0.0 and got == [["toast", ["An enemy is too close", "bad"], 1]], "not with a %s there: %s" % [near[0], got]); e.pos.y = out.y + 12.1; s.request(1, "call", [2]); ok(b.dead == 0.0, "12.1 m are enough")
	fall.call(); var deep := s.spawn("worm", out); deep.state = "approach"; s.request(1, "call", [2]); ok(b.dead == 0.0, "one under the ground is no matter")
	# help is no prank, and only a friend on their own feet beside them can give it
	b.fair = false; a.fair = false; s.rules.pranks = false; fall.call(); s.request(1, "bear", [2]); ok(b.on == -1, "nobody opts out of help"); s.request(2, "wake", []); b.fair = true; a.fair = true
	for acts in ["bear", "call"]:
		fall.call(); var no := func(why: String) -> void: s.request(1, acts, [2]); ok(b.on == 0 and b.dead > 0.0, "%s: %s" % [acts, why])
		a.pos = b.pos + Vector3(3.8, 0, 0); no.call("from 3.8 m"); a.pos = b.pos + Vector3(1, 0, 0); for k in ["vehicle", "worm", "on"]: a.set(k, 77); no.call(k); a.set(k, 0)
		a.dead = 5.0; no.call("fallen oneself"); a.dead = 0.0; for junk in [[], ["x"], [9], [null], [1]]: s.request(1, acts, junk); ok(b.on == 0 and b.dead > 0.0 and a.on == 0, "nonsense: %s" % [junk])
		a.pos = b.pos + Vector3(3.6, 0, 0); s.request(1, acts, [2]); ok(b.on == -1 or b.dead == 0.0, "%s from 3.6 m" % acts); s.request(1, acts, [2]); s.request(2, "wake", [])
	b.dead = 0.0; b.hp = 100.0; b.on = 0; part.bodies.clear(); s.request(1, "bear", [2]); s.request(1, "call", [2]); ok(b.on == 0 and b.hp == 100.0, "nobody who stands is borne or called")
	# a friend who carries can be struck, and the body lies there again
	fall.call(); s.request(1, "bear", [2]); a.hp = 100.0; s.harm.take_hit(a, 5.0, Vector2.ZERO, true, ""); ok(b.on == 0 and part.bodies.has(2) and b.pack == full, "dropped, no more"); s.request(1, "bear", [2]); ok(b.on == -1, "and taken up again")
## Bodies are left alone, and lie where a friend can get at them.
func test_lazarus_place() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; b.pos = a.pos + Vector3(6, 0, 0); s.harm.kill_player(b); w.pos = b.p2(); a.pos = s.terrain.at(a.p2() + Vector2(-60, 0)); s.jaws.bite(w); ok(b.dead == 120.0 and b.on == 0 and b.pack == {plate = 5} and s.parts.jonah.bites == 0, "a serpent does not eat them"); s.ents.clear()
	var at := Vector2(60, 60); b.dead = 0.0; b.pos = s.terrain.at(at); s.harm.kill_player(b); a.pos = s.terrain.at(Vector2(-60, 60)); var crate := s.fac.add("crate", Vector2i(35, 30), 0); var e := s.spawn("enemy", at + Vector2(2, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.state = "walk"; run(s, 6.0); ok(b.dead > 100.0 and b.pack == {plate = 5} and crate.hp < crate.maxhp, "a raider beside a body burns what stands there: %.0f of %.0f" % [crate.hp, crate.maxhp]); s.ents.clear()
	var ground := func(p: Sim.P) -> bool: return absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z)) < 0.01 and (s.fac.at(Factory.tile(p.pos)) == null) and p.vehicle == 0 and p.worm == 0 and p.on == 0
	var c := Data.erg_center(0); var up := func() -> void: s.ents.clear(); b.dead = 0.0; b.hp = 100.0; b.on = 0; b.seat = 0
	# beside what they drove, rode or flew
	up.call(); w = serpent(s, c); s.parts.jonah.bites = 1; var h := s.spawn("harvester", c + Vector2(4, 0)); h.maxhp = 100.0; h.hp = 100.0; h.yaw = 0.7; h.driver = 2; b.vehicle = h.id; b.pos = s.terrain.at(h.pos); b.hp = 60.0; s.jaws.bite(w); ok(b.dead == 120.0 and not s.ents.has(h.id) and ground.call(b) and absf(b.p2().distance_to(h.pos) - 5.5) < 0.01, "a harvester cast down: beside its place, %.1f m" % b.p2().distance_to(h.pos))
	up.call(); var g := s.spawn("harvester", c, "leviathan"); g.maxhp = 100.0; g.hp = 100.0; g.driver = 2; b.vehicle = g.id; b.pos = s.terrain.at(c); s.harm.kill_player(b); ok(ground.call(b) and absf(b.p2().distance_to(c) - Data.GIANTS.leviathan.half.x - 1.5) < 0.01 and g.driver == 0, "a giant is wide: %.1f m" % b.p2().distance_to(c))
	up.call(); var fly := s.spawn("thopter", c); fly.y = 90.0; fly.driver = 2; b.vehicle = fly.id; b.pos = Vector3(c.x, 90.0, c.y); s.harm.kill_player(b); ok(ground.call(b) and b.p2().distance_to(c) < 6.0, "fallen from the sky: on the ground")
	up.call(); w = serpent(s, c); w.driver = 2; w.state = "ride"; b.worm = w.id; b.pos = s.terrain.at(c) + Vector3.UP * 5.0; s.harm.kill_player(b); ok(ground.call(b) and b.p2().distance_to(c) > 5.0 and w.state == "leave", "off a serpent's back")
	up.call(); b.pos = s.terrain.at(c) + Vector3.UP * 6.0; s.harm.kill_player(b); ok(ground.call(b) and b.p2() == c, "out of the air"); up.call(); s.seats.hold(b, -1, 0); s.harm.kill_player(b); ok(ground.call(b) and s.seats.held_by(-1).is_empty(), "off a shoulder"); up.call(); fly = s.spawn("thopter", c); fly.y = 90.0; s.seats.hold(b, fly.id, 1); s.harm.kill_player(b); ok(ground.call(b) and b.pack == {plate = 5}, "off a seat")
	# on a floor
	up.call(); s.credits = 1e9; a.pos = s.terrain.at(Vector2(24, 24)); s.request(1, "build", ["room", Vector2i(16, 16), 0]); var floor_: Factory.B = s.fac.piece(Vector2i(17, 17), 0); ok(floor_ != null, "a room"); b.pos = Vector3(35, floor_.level + 1.0, 35); s.harm.kill_player(b); ok(absf(b.pos.y - floor_.level) < 0.01, "indoors on the floor")
## It never takes longer than today for somebody whom nobody can raise.
func test_lazarus_ends() -> void:
	var got := []; var s: Sim; var a: Sim.P; var b: Sim.P; var part: Part
	var up_after := func(s_: Sim, p: Sim.P) -> float:
		var t := 0.0; while p.dead > 0.0 and t < 200.0: s_.tick(); t += 0.1
		return t
	for q in [[3.0, true, 5.0], [30.0, true, 0.05], [0.0, false, 120.0]]:
		got.clear(); var setup := pair(got); s = setup[0]; b = setup[2]; part = s.parts.lazarus; s.ents.clear(); s.harm.kill_player(b); run(s, q[0]); if q[1]: s.request(2, "wake", []); ok(part.bodies.is_empty() and b.pack.is_empty() and s.seats.held_by(-1).is_empty(), "no body any more"); s.request(2, "wake", [])
		var t: float = up_after.call(s, b); ok(absf(t - q[2]) < 0.15 and b.hp == 100.0 and b.pos == s.roster.arrival(2) and b.pack.is_empty() and part.bodies.is_empty() and said_(got, "risen") == [[2, 0, 0]], "%s: up after %.1f s more" % [q, t])
	s.request(2, "wake", []); ok(b.dead == 0.0 and b.hp == 100.0, "nobody wakes who is up")
	# alone it is as ever
	s = sim(); s.raid_t = 1e9; got.clear(); s.emit = func(m, d, p = 0): got.append([m, d, p])
	a = s.join(1, "Ada"); a.pack = {plate = 7}; s.harm.kill_player(a); ok(a.dead == 8.0 and a.pack.is_empty() and s.parts.lazarus.bodies.is_empty() and said_(got, "laid").is_empty(), "alone: 8 s, the pack gone"); ok(absf(up_after.call(s, a) - 8.0) < 0.15, "and up")
	# the last friend falls or leaves
	for k in 6:
		@warning_ignore("integer_division")
		var how: String = ["falls", "leaves", "leaves with them on the shoulder"][k / 2]; var late: float = [2.0, 30.0][k % 2]
		var setup := pair(); s = setup[0]; a = setup[1]; b = setup[2]; part = s.parts.lazarus; s.ents.clear(); s.harm.kill_player(b); a.pos = b.pos; run(s, late); if how.ends_with("shoulder"): s.request(1, "bear", [2]); ok(b.on == -1, "carried")
		if how == "falls": s.harm.kill_player(a); ok(a.dead == 8.0 and a.pack.is_empty(), "the last one: as ever")
		else: s.leave(1)
		ok(part.bodies.is_empty() and b.on == 0 and b.pack.is_empty(), "%s: nobody waits" % how); var t: float = up_after.call(s, b); ok(absf(t - maxf(0.05, 8.0 - late)) < 0.15 and b.p2().distance_to(s.roster.arrival(2).x * Vector2.RIGHT + s.roster.arrival(2).z * Vector2.DOWN) < 0.1, "%s after %.0f s: up after %.1f s" % [how, late, t])
	# a third friend is still there. One in a belly comes out for it
	var o := pair(); s = o[0]; a = o[1]; b = o[2]; part = s.parts.lazarus; var c := s.join(3, "Cy"); c.pos = s.terrain.at(Vector2(60, 60)); s.harm.kill_player(b); s.harm.kill_player(a); ok(part.bodies.keys() == [2, 1] and a.dead == 120.0, "two lie, one can raise them"); s.leave(3); ok(part.bodies.is_empty() and a.dead == 8.0 and b.dead == 8.0, "until that one leaves")
	o = pair(); s = o[0]; a = o[1]; b = o[2]; s.jaws.bite(o[3]); s.harm.kill_player(b); s.tick(); ok(a.on == 0 and b.dead > 119.0 and s.parts.lazarus.bodies.has(2), "who sits in a belly is out at once and can come")
	# whoever leaves while lying
	o = pair(); s = o[0]; b = o[2]; var had: int = s.storage.plate; s.ents.clear(); s.harm.kill_player(b); s.leave(2); ok(s.parts.lazarus.state().is_empty() and s.storage.plate == had + 5, "their pack is in the stores, once"); run(s, 130.0); b = s.join(2, "Bo"); ok(b.dead == 0.0 and b.pack.is_empty() and s.parts.lazarus.state().is_empty(), "and they come back whole")
	# carried when the time is up
	o = pair(); s = o[0]; a = o[1]; b = o[2]; s.ents.clear(); s.harm.kill_player(b); a.pos = b.pos; s.request(1, "bear", [2]); run(s, 121.0); ok(b.dead == 0.0 and b.on == 0 and b.pos == s.roster.arrival(2), "off the shoulder and into bed")
## In a belly and lying dead the land above gives nothing and takes nothing, from the first moment on. A friend is called back from withered land as from any.
func test_jonah_withered() -> void:
	for v in [0.0, 1.0]:
		var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var l: Land = s.parts.land; l.fix(v); s.clock = 0.5; s.ents.clear(); run(s, 1.5); ok(a.land == v, "the land reaches you")
		var w := serpent(s, a.p2()); s.jaws.bite(w); a.hp = 50.0; a.hurt_t = 99.0; got.clear(); run(s, 20.0); ok(s.seats.in_belly(a) and a.hp == 50.0 and said_(got, "toast").is_empty(), "swallowed on land at %.0f: %.2f health" % [v, a.hp])
		a.hurt_t = 0.0; s.parts.jonah.out(w.id, "sick"); s.ents.clear(); run(s, 1.5); ok(a.land == v, "out again you do")
		s.harm.kill_player(b); got.clear(); run(s, 20.0); ok(b.hp <= 0.0, "nor does the body heal: %.2f" % b.hp)
		a.pos = b.pos + Vector3(1, 0, 0); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == 25.0, "and it can be called where it lies: %.0f" % b.hp)
## Nothing can be built over somebody who lies there, nor do they lie on top of a machine: a friend has to reach them.
func test_lazarus_built() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); b.pos = s.terrain.at(Vector2(61, 61)); s.harm.kill_player(b); got.clear(); run(s, 1.0); ok(said_(got, "laid").is_empty() and b.p2() == Vector2(61, 61), "they lie still"); s.fac.add("shack", Vector2i(29, 29), 0); s.tick()
	ok(s.fac.at(Factory.tile(b.pos)) == null and b.p2().distance_to(Vector2(61, 61)) < 6.0 and s.parts.lazarus.bodies.has(2), "beside what was built: %s" % b.p2()); ok(said_(got, "laid") == [[2, b.pos]], "and their own machine knows"); got.clear(); run(s, 1.0); ok(said_(got, "laid").is_empty(), "once"); a.pos = s.terrain.at(b.p2() + (b.p2() - Vector2(61, 61)).normalized()); s.request(1, "bear", [2]); ok(b.on == -1, "within reach")
	q = pair(got); s = q[0]; b = q[2]; s.ents.clear(); s.fac.add("crate", Vector2i(30, 30), 0); b.pos = s.terrain.at(Vector2(61, 61)) + Vector3.UP * 2.1; got.clear(); s.harm.kill_player(b); ok(s.fac.at(Factory.tile(b.pos)) == null and said_(got, "laid") == [[2, b.pos]], "fallen on top of a chest: beside it")
## What they carried is counted once, whatever happens to them.
func test_lazarus_pack() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; a.pack = {plate = 7}; b.pack = {plate = 5}; var all := func() -> int: return s.storage.plate + a.pack.get("plate", 0) + b.pack.get("plate", 0)
	var sum: int = all.call()
	s.join(3, "Cy").pos = s.terrain.at(Vector2(60, 60)); s.jaws.bite(q[3]); s.harm.kill_player(b); ok(s.seats.in_belly(a) and b.dead > 0.0 and all.call() == sum, "one in a belly, one fallen"); var d := s.to_save(); ok(d.storage.plate == sum, "saved: each pack once"); var o := Sim.from_save(d); ok(o.storage.plate == sum and o.parts.lazarus.state().is_empty(), "and opened")
	s.parts.jonah.out(q[3].id, "wound"); s.ents.clear(); a.pos = b.pos; s.request(1, "bear", [2]); a.pos = s.terrain.at(Vector2(0, 14)); s.request(1, "call", [2]); ok(b.dead == 0.0 and all.call() == sum, "called forth: nothing lost, nothing won"); s.harm.kill_player(b); s.leave(2); b.pack = {}; ok(all.call() == sum, "and into the stores when they leave")
## The way of somebody lying in a stream: as goods go, round bends, by partings, under burrows, and always out again.
func test_drift() -> void:
	var s := sim(); var f := s.fac; var none := Vector2.ZERO; var mid := func(x: int, y: int) -> Vector2: return Vector2(x, y) * 2.0 + Vector2.ONE
	var go := func(entry: Drift, sec: float, look := Vector2.ZERO) -> int:
		for i in roundi(sec / 0.05): var r := entry.step(0.05, look); if r != Drift.RUN: return r
		return Drift.RUN
	# round and round: 6 x 4 with four bends
	var ring := []; for x in range(20, 25): ring.append([x, 20, 0])
	for y in range(20, 23): ring.append([25, y, 1])
	for x in range(25, 20, -1): ring.append([x, 23, 2])
	for y in range(23, 20, -1): ring.append([20, y, 3])
	for q in ring: f.add("belt1", Vector2i(q[0], q[1]), q[2])
	ok(ring.size() == 16, "a ring"); var d := Drift.start(f, mid.call(22, 20)); var from: Vector2 = d.at; var last := from; var far := 0.0; var jump := 0.0; var turn := 0.0; var all := true; var laps := []; var way := d.dir
	for i in 1200:
		all = all and d.step(0.05, Vector2(0.6, 0.8)) == Drift.RUN; var t := Vector2(floorf(d.at.x * 0.5), floorf(d.at.y * 0.5)) * 2.0 + Vector2.ONE; far = maxf(far, d.at.distance_to(t)); jump = maxf(jump, d.at.distance_to(last)); turn = maxf(turn, absf(way.angle_to(d.dir))); way = d.dir
		if d.at.x >= from.x and last.x < from.x and absf(d.at.y - from.y) < 0.2: laps.append((i + 1) * 0.05)
		last = d.at; all = all and absf(d.dir.length() - 1.0) < 0.001 and not d.under and d.speed == 4.0
	ok(all, "a minute in a ring"); ok(far < 1.01, "never out of the water: %.3f m" % far); ok(jump < 4.0 * 0.05 * 1.05, "no jump: %.3f m" % jump); ok(turn < 0.2, "nor any sudden turn: %.2f" % turn); ok(laps.size() == 7 and absf(laps[0] - 8.0) < 0.1 and absf(laps[6] - 56.0) < 0.1, "a round takes 8 s: %s" % [laps])
	# where one may lie down
	f.add("splitter", Vector2i(30, 10), 0); f.add("sorter", Vector2i(32, 10), 0); f.add("tunnel", Vector2i(34, 10), 0); f.add("crate", Vector2i(36, 10), 0)
	ok(Drift.start(f, mid.call(30, 10)) != null and Drift.start(f, mid.call(32, 10)) != null, "a parting and an eye too"); ok(Drift.start(f, mid.call(34, 10)) == null and Drift.start(f, mid.call(36, 10)) == null and Drift.start(f, mid.call(50, 50)) == null, "no burrow, no crate, no grass"); ok(Drift.start(f, mid.call(22, 20) + Vector2(0.5, 0.7)).at.is_equal_approx(mid.call(22, 20) + Vector2(0.5, 0.0)), "where they fell, in the middle of the water")
	# a parting: the look chooses, else the first exit from its own direction on
	for kind in ["splitter", "sorter"]:
		var y := 30 if kind == "splitter" else 40; for x in 3: f.add("belt1", Vector2i(20 + x, y), 0)
		f.add(kind, Vector2i(23, y), 0); f.add("belt1", Vector2i(24, y), 0); f.add("belt1", Vector2i(23, y - 1), 3); f.add("belt1", Vector2i(23, y + 1), 1)
		for q in [["left", Vector2(0, -1)], ["right", Vector2(0, 1)], ["ahead", Vector2(1, 0)], ["back", Vector2(-1, 0), Vector2(1, 0)], ["nowhere", none, Vector2(1, 0)], ["left and up, still left", Vector2(0.3, -0.7), Vector2(0, -1)]]:
			d = Drift.start(f, mid.call(20, y)); var r: int = go.call(d, 9.0, q[1]); ok(r == Drift.OUT and d.at.is_equal_approx(mid.call(23, y) + q[-1] * 3.0) and d.dir.is_equal_approx(q[-1]), "%s, looking %s: %s" % [kind, q[0], d.at - mid.call(23, y)])
	f.set_rot(f.at(Vector2i(23, 30)), 1); d = Drift.start(f, mid.call(20, 30)); go.call(d, 9.0); ok(d.dir == Vector2(0, 1), "its own direction comes first"); f.set_rot(f.at(Vector2i(23, 30)), 0)
	f.remove(f.at(Vector2i(24, 30))); f.add("belt1", Vector2i(24, 30), 2); d = Drift.start(f, mid.call(20, 30)); go.call(d, 9.0, Vector2(1, 0)); ok(d.dir == Vector2(0, 1), "not against a stream that flows in"); f.remove(f.at(Vector2i(24, 30))); f.add("crate", Vector2i(24, 30), 0); d = Drift.start(f, mid.call(20, 30)); go.call(d, 9.0, Vector2(1, 0)); ok(d.dir == Vector2(0, 1), "nor into a machine while there is a stream")
	for y in [29, 31]: f.remove(f.at(Vector2i(23, y)))
	d = Drift.start(f, mid.call(20, 30)); ok(go.call(d, 9.0) == Drift.SPIT and d.into == f.at(Vector2i(24, 30)), "else into the machine"); f.remove(f.at(Vector2i(24, 30))); d = Drift.start(f, mid.call(20, 30)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(23, 30)), "no way on")
	d = Drift.start(f, mid.call(23, 40) + Vector2(0.8, 0.0)); ok(go.call(d, 9.0, Vector2(0, 1)) == Drift.OUT and d.dir == Vector2(0, 1), "lying down past the middle of it"); d = Drift.start(f, mid.call(23, 40) + Vector2(0.8, 0.0)); d.step(0.01, Vector2(1, 0)); ok(d.at.x > mid.call(23, 40).x + 0.8, "or straight on from there")
	# burrows
	for q in [[60, 6], [64, 7], [68, 1]]:
		var y: int = q[0]; var count: int = q[1]; f.add("belt2", Vector2i(20, y), 0); f.add("tunnel", Vector2i(21, y), 0); f.add("tunnel", Vector2i(21 + count, y), 0); f.add("belt2", Vector2i(22 + count, y), 0); d = Drift.start(f, mid.call(20, y)); var below := 0.0; var r: int = Drift.RUN; var side := 0.0; var prev := d.at; jump = 0.0
		while r == Drift.RUN and below < 9.0: r = d.step(0.02, none); below += 0.02 if d.under else 0.0; side = maxf(side, absf(d.at.y - y * 2.0 - 1.0)); jump = maxf(jump, d.at.distance_to(prev)); prev = d.at
		if count == 7: ok(r == Drift.OUT and below == 0.0 and d.at.distance_to(mid.call(21, y)) < 1.01, "too far: out at the mouth"); continue
		ok(absf(below - count * 0.2) < 0.06, "%d tiles, below for %.2f s" % [count, below]); ok(r == Drift.OUT and not d.under and d.at.is_equal_approx(mid.call(22 + count, y) + Vector2(1, 0)) and side < 0.001 and jump < 0.21, "up again and on")
	f.remove(f.at(Vector2i(28, 60))); f.add("tunnel", Vector2i(28, 60), 0); f.add("tunnel", Vector2i(31, 60), 0); f.add("belt2", Vector2i(32, 60), 0); d = Drift.start(f, mid.call(20, 60)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(32, 60) + Vector2(1, 0)), "one burrow after another")
	f.add("belt2", Vector2i(27, 59), 1); d = Drift.start(f, mid.call(27, 59)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(27, 59) + Vector2(0, 1)), "an exit is no way in"); f.add("belt2", Vector2i(21, 59), 1); d = Drift.start(f, mid.call(21, 59)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(32, 60) + Vector2(1, 0)), "a mouth is, from the side too")
	f.add("belt2", Vector2i(22, 70), 2); f.add("tunnel", Vector2i(21, 70), 0); f.add("tunnel", Vector2i(19, 70), 0); d = Drift.start(f, mid.call(22, 70)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(22, 70) - Vector2(1, 0)), "not in by the wrong end")
	for gone in [21, 27]:
		d = Drift.start(f, mid.call(20, 60)); go.call(d, 0.7); ok(d.under, "below"); f.remove(f.at(Vector2i(gone, 60))); var r: int = go.call(d, 9.0); ok(r == Drift.OUT and not d.under and d.at.distance_to(mid.call(27, 60)) < 14.0 and (gone == 21 or d.at.is_equal_approx(mid.call(27, 60))), "the burrow breaks: never left below"); f.add("tunnel", Vector2i(gone, 60), 0)
	# ends
	f.add("belt1", Vector2i(20, 80), 0); d = Drift.start(f, mid.call(20, 80)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(20, 80) + Vector2(1, 0)) and d.into == null, "in the open")
	f.add("crate", Vector2i(21, 80), 0); d = Drift.start(f, mid.call(20, 80)); ok(go.call(d, 9.0) == Drift.SPIT and d.into == f.at(Vector2i(21, 80)) and d.at.is_equal_approx(mid.call(20, 80) + Vector2(1, 0)), "machines take nobody")
	var tower := f.add("seller", Vector2i(21, 84), 0); f.add("belt1", Vector2i(20, 85), 0); d = Drift.start(f, mid.call(20, 85)); ok(go.call(d, 9.0) == Drift.SOLD and d.into == tower, "the Tower does")
	f.add("belt1", Vector2i(39, 85), 0); f.add("splitter", Vector2i(40, 85), 0); tower = f.add("seller", Vector2i(41, 84), 0); d = Drift.start(f, mid.call(39, 85)); ok(tower != null and go.call(d, 9.0, Vector2(0, 1)) == Drift.SOLD and d.into == tower and d.at.is_equal_approx(mid.call(40, 85) + Vector2(1, 0)), "so does one at the only exit of a parting, wherever they look")
	f.add("belt1", Vector2i(20, 90), 0); f.add("belt1", Vector2i(21, 90), 2); d = Drift.start(f, mid.call(20, 90)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(20, 90) + Vector2(1, 0)), "two streams head on")
	# changed underneath
	for x in 6: f.add("belt1", Vector2i(20 + x, 94), 0)
	d = Drift.start(f, mid.call(20, 94)); ok(go.call(d, 1.0) == Drift.RUN, "on its way"); var here := d.at; f.remove(f.at(Vector2i(22, 94))); ok(d.step(0.05, none) == Drift.OUT and d.at == here, "taken away: out where they are"); f.add("belt1", Vector2i(22, 94), 0)
	d = Drift.start(f, mid.call(20, 94)); go.call(d, 1.0); f.set_rot(f.at(Vector2i(22, 94)), 1); ok(d.step(0.05, none) == Drift.RUN and d.dir == Vector2(0, 1), "turned: the new way"); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(22, 94) + Vector2(0, 1)), "to its end")
	d = Drift.start(f, mid.call(20, 60)); go.call(d, 0.15); f.set_rot(f.at(Vector2i(21, 60)), 1); ok(d.step(0.05, none) == Drift.OUT, "a mouth that turns lets go"); f.set_rot(f.at(Vector2i(21, 60)), 0)
	# the size of a step does not matter
	for x in 14: f.add("belt3", Vector2i(20 + x, 98), 0)
	var a := Drift.start(f, mid.call(20, 98)); var b := Drift.start(f, mid.call(20, 98)); a.step(1.0, none); for i in 20: b.step(0.05, none)
	ok(a.at.distance_to(b.at) < 0.05 and absf(a.at.x - mid.call(20, 98).x - 20.0) < 0.05 and a.speed == 20.0, "one long step or twenty short ones: %s, %s" % [a.at, b.at])
	a = Drift.start(f, mid.call(20, 20)); ok(a.step(1e6, none) == Drift.RUN, "a step without end ends")
	b = Drift.start(f, mid.call(20, 98)); var e := mid.call(20 + Drift.MOST, 98) + Vector2(1, 0) as Vector2; ok(b.step(5.0, none) == Drift.RUN and b.at.is_equal_approx(e) and b.dir == Vector2(1, 0), "stopped after %d tiles, in the water and between two of them: %s" % [Drift.MOST, b.at]); ok(go.call(b, 9.0) == Drift.OUT and b.at.is_equal_approx(mid.call(33, 98) + Vector2(1, 0)), "and it goes on from there")
