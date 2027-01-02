extends "res://tests/rules_spec.gd"
## Blows given and taken.

## Nobody dies of one blow: not at the last rank, not by the one who carries a charge for your walls.
func test_blows() -> void:
	for k in Data.ENEMIES:
		if Data.ENEMIES[k].get("thing", false) or Data.ENEMIES[k].get("captain", false): continue
		var s := sim(); s.raid_t = 1e9; s.join(1, "A"); s.level = Data.PROPHECIES.size() - 1; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(60, 60)); p.hp = Data.PLAYER_HP; p.shield = false
		var e := s.spawn("enemy", p.p2() + Vector2(0, 2.0), k); e.yaw = 0.0; e.dist = 1.0; e.target = p.p2(); s.raiders.strike(e, Data.ENEMIES[k]); ok(p.hp < Data.PLAYER_HP and p.hp >= 40.0, "%s leaves %.0f of 100" % [k, p.hp])

func test_combat() -> void:
	var s := sim(); var p := s.join(1, "A"); p.pos = Vector3(30, 5, 0); s.gear = {}
	var e := s.spawn("enemy", Vector2(30, -2), "duelist"); e.maxhp = 85; e.hp = 85; e.cd = 99
	s.request(1, "attack", [false, 0.0]); ok(e.hp == 85, "shield stops fast blade"); p.cd = 0; s.request(1, "attack", [true, 0.0]); ok(e.hp < 85, "slow blade cuts through")
	p.block = true; p.block_t = 0.1; p.yaw = 0.0; s.harm.hurt_player(p, 20, Vector2(30, -2)); ok(p.hp == 100, "parry"); p.block_t = 1.0; s.harm.hurt_player(p, 20, Vector2(30, -2)); ok(p.hp == 95, "block %.0f" % p.hp)
	p.block = false; s.harm.hurt_player(p, 200, Vector2(30, -2)); ok(p.dead > 0, "dies"); run(s, 9); ok(p.dead == 0 and p.hp == 100, "comes back")
	var r := sim(); r.join(1, "A"); r.level = 4
	for i in 8: r.fac.add("turret", Vector2i(40 + i % 2 * 2, -8 + i * 2), 0); r.fac.add("generator", Vector2i(20, -20 + i * 2), 0).inv = {fuel = 20}
	r.start_raid(0); r.raid.ang = 0.0; run(r, 50); ok(r.count_ents("enemy") > 3, "raid spawned %d" % r.count_ents("enemy")); run(r, 110); ok(r.raids_won == 1, "turrets win: %d left" % r.count_ents("enemy"))

## Open ground far from everything, somebody who looks to -z, and nothing else that could happen. -> [sim, them, where they stand]
func ring_(won := 1) -> Array:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; s.level = 4; s.raids_won = won; s.clock = 0.4; var p := s.join(1, "A"); var o := open_ground(s, Vector2(300, 0), 40.0); p.pos = s.terrain.at(o); p.look = 0.0; p.yaw = 0.0; return [s, p, o]
func blow_(s: Sim, heavy: bool) -> void: var p: Sim.P = s.players[1]; p.cd = 0.0; p.hp = 100.0; s.request(1, "attack", [heavy, 0.0])
## Ticks that long, nobody dies of it. each: called after every tick.
func on_(s: Sim, sec: float, each := Callable()) -> void:
	for i in roundi(sec / Data.TICK):
		s.tick(); for p: Sim.P in s.players.values(): p.hp = 100.0
		if each.is_valid(): each.call()

## A slow blow staggers once, then they stand firm for a while. The heavy ones only a parry staggers.
func test_fight_firm() -> void:
	var q := ring_(); var s: Sim = q[0]; var o: Vector2 = q[2]; var e := foe_(s, "raider", o + Vector2(0, -2)); e.cd = 99.0; e.heart = 0.0
	blow_(s, true); ok(e.state == "stagger" and e.hp < 1e6, "the first staggers"); on_(s, 1.0); ok(e.state == "walk", "up again"); var hp := e.hp; blow_(s, true); ok(e.state != "stagger" and e.hp < hp, "the second only hurts: %s" % e.state)
	s.players[1].hp = 100.0; s.harm.take_hit(s.players[1], 5.0, e.pos, true, "parry"); ok(e.state == "stagger" and s.players[1].hp == 100.0, "a parry does it at any time"); on_(s, 3.0); blow_(s, true); ok(e.state != "stagger", "firm after that as well"); on_(s, 1.2); e.pos = o + Vector2(0, -2); blow_(s, true); ok(e.state == "stagger", "%.0f s later no more" % Data.FIGHT.firm)
	s.ents.clear(); e = foe_(s, "champion", o + Vector2(0, -2)); var struck := [0, 0]
	for i in 12: blow_(s, true); on_(s, 0.6, func(): struck[0] += int(e.state == "stagger"); struck[1] += int(e.state == "wind"))
	ok(struck[0] == 0 and struck[1] > 8, "a champion struck by slow blows alone strikes back: %s" % [struck]); s.harm.take_hit(s.players[1], 5.0, e.pos, true, "parry"); ok(e.state == "stagger" and e.cd >= 2.5, "a parry staggers him")
	ok(SimFight.steadfast("champion") and not SimFight.steadfast("raider") and not SimFight.steadfast("duelist"), "who is steadfast")
	e = foe_(s, "raider", o + Vector2(9, 0)); ok(SimFight.reel(e, false, s.time) and not SimFight.reel(e, false, s.time + 3.9) and SimFight.reel(e, false, s.time + 4.0) and SimFight.reel(e, true, s.time + 4.1), "one rule for whatever staggers")
## Two quick blows in a row, and the guard is up. Whoever strikes it gets an answer. After that they are open. A slow blow breaks it.
func test_fight_guard() -> void:
	var F := Data.FIGHT; var q := ring_(); var s: Sim = q[0]; var o: Vector2 = q[2]; var seen := []; var e := foe_(s, "raider", o + Vector2(0, -2)); e.cd = 99.0
	var look := func() -> void: for x: Sim.Ent in s.ents.values(): if x.kind == "enemy" and (seen.is_empty() or seen[-1] != x.state): seen.append(x.state)
	var fresh := func(sub: String) -> Sim.Ent: s.ents.clear(); seen.clear(); var x := foe_(s, sub, o + Vector2(0, -2)); x.cd = 99.0; return x
	blow_(s, false); ok(e.state == "walk", "not at the first"); on_(s, 0.3); blow_(s, false); ok(e.state == "guard", "at the second: %s" % e.state); on_(s, F.up - 0.2); ok(e.state == "guard", "it stays up"); on_(s, 0.3); ok(e.state == "open", "then they are open: %s" % e.state)
	var hp := e.hp; for i in 2: blow_(s, false); on_(s, 0.2)
	ok(e.hp < hp - 60.0 and e.state == "open", "and are struck as you like"); on_(s, F.open); ok(e.state == "walk", "that is over")
	e = fresh.call("raider"); for i in 2: blow_(s, false)
	hp = e.hp; blow_(s, false); ok(e.hp == hp and e.state == "guard", "a quick blow at a guard does nothing"); on_(s, F.up + 1.8, look); ok(seen.slice(0, 4) == ["guard", "wind", "open", "walk"], "and is answered: %s" % [seen])
	e = fresh.call("raider"); for i in 2: blow_(s, false)
	hp = e.hp; blow_(s, true); ok(e.hp < hp and e.state == "stagger", "a slow one breaks it"); e = fresh.call("raider"); e.firm = s.time + 9.0; for i in 2: blow_(s, false)
	hp = e.hp; blow_(s, true); ok(e.hp < hp and e.state == "open", "also of those who stand firm: %s" % e.state)
	e = fresh.call("raider"); for i in 3: blow_(s, false); on_(s, 1.8); e.pos = o + Vector2(0, -2)
	ok(e.state == "walk", "blows far apart are no row"); e = fresh.call("raider"); e.heart = 0.0; for i in 6: blow_(s, false)
	ok(e.state == "walk", "without heart they guard no more"); for sub in ["gunner", "saboteur", "duelist", "champion"]: e = fresh.call(sub); for i in 6: blow_(s, false); ok(e.state == "walk", "%s: no guard" % sub)
	# online the striker's machine has seen whose guard was up
	e = fresh.call("raider"); s.trust = true; s.request(1, "attack", [false, 0.0, [e.id], [e.id]]); ok(e.hp == 1e6 and e.state == "walk", "it was for them, a moment ago"); for i in 2: s.request(1, "attack", [false, 0.0, [e.id], []])
	hp = e.hp; s.request(1, "attack", [false, 0.0, [e.id], []]); ok(e.state == "guard" and e.hp < hp, "it was not yet for them"); s.request(1, "attack", [false, 0.0, [e.id], "x"]); ok(e.state == "guard", "nonsense is passed over")
	s = ring_(0)[0]; ok(foe_(s, "raider", o).heart == 0.0, "nobody knows how to before your first raid is won")
## Whoever crouches before somebody that draws back is out of reach before the blow lands, once in a while.
func test_fight_aside() -> void:
	var q := ring_(); var s: Sim = q[0]; var p: Sim.P = q[1]; var o: Vector2 = q[2]; var L := {}; for k in [["raider", Vector2(0, -2)], ["duelist", Vector2(1.4, -2)], ["champion", Vector2(-1.6, -2.4)], ["gunner", Vector2(-2.4, -1.2)], ["raider", Vector2(0, 2.2)]]: var one := foe_(s, k[0], o + k[1]); one.cd = 99.0; L["back" if k[1].y > 0 else k[0]] = one
	on_(s, 0.2); ok(L.raider.auto and L.duelist.auto and L.back.auto and not L.champion.auto and not L.gunner.auto, "who crouches"); var was: Vector2 = L.back.pos; p.anim = 10; on_(s, 0.1); ok(L.raider.state == "aside" and L.duelist.state == "aside" and not L.raider.auto, "off they go: %s" % L.raider.state)
	ok([L.champion, L.gunner, L.back].all(func(ent): return ent.state != "aside"), "not those who stand firm, shoot or are behind you"); on_(s, 0.4); ok(L.raider.pos.distance_to(o) > 4.1 and L.duelist.pos.distance_to(o) > 4.1, "out of reach: %.1f and %.1f m" % [L.raider.pos.distance_to(o), L.duelist.pos.distance_to(o)]); ok(L.back.pos.distance_to(was) < 2.0, "he only goes round")
	var hp: float = L.raider.hp; blow_(s, true); ok(L.raider.hp == hp, "it goes by"); s.ents.clear(); p.anim = 0; var e := foe_(s, "raider", o + Vector2(0, -2)); e.cd = 99.0; e.again = 2.0
	on_(s, 0.2); p.anim = 10; on_(s, 0.3); ok(not e.auto and e.state == "walk", "once, then he stands upright"); e.pos = o + Vector2(0, -2); on_(s, 1.8, func(): if e.state == "walk": e.pos = o + Vector2(0, -2)); ok(e.state == "aside" and e.again > 4.5, "until he has his breath again: %s %.1f" % [e.state, e.again])
	s.ents.clear(); e = foe_(s, "raider", o + Vector2(0, -2)); e.heart = 0.0; on_(s, 0.5); ok(not e.auto and e.state != "aside", "not without heart")
	s.ents.clear(); e = foe_(s, "raider", o + Vector2(0, -2)); e.state = "wind"; on_(s, 0.3); ok(e.state == "wind", "nor while he strikes himself")
	p.anim = 5; s.ents.clear(); on_(s, 0.4); e = foe_(s, "raider", o + Vector2(0, -2)); e.cd = 99.0; on_(s, 0.2); ok(e.state == "walk", "the blade is down already")
## No more than two strike at one person, the others go round to the back. All of them get their turn.
func test_fight_ring() -> void:
	var F := Data.FIGHT; var q := ring_(); var s: Sim = q[0]; var o: Vector2 = q[2]; var L := []; for i in 9: L.append(foe_(s, "raider", o + Vector2(i * 1.9 - 8.0, -14)))
	var most := [0]; var who := {}; var back := [0, 0]; var near := [INF];
	var watch := func() -> void:
		var at := L.filter(func(e): return e.state == "wind"); most[0] = maxi(most[0], at.size()); for e in at: who[e.id] = true
		if s.time > 6.0: for e in L.filter(func(x): return x.turn <= 0.0): back[0] += int(e.pos.y > o.y); back[1] += 1; near[0] = minf(near[0], e.pos.distance_to(o))
	on_(s, 25.0, watch)
	ok(most[0] == F.ring, "%d at a time" % most[0]); ok(who.size() == 9, "%d of 9 had their turn" % who.size()); ok(back[0] > back[1] * 0.75, "%d of %d behind you" % back); ok(near[0] > 1.2, "%.1f m" % near[0])
	var b := s.join(2, "B"); b.pos = s.terrain.at(o + Vector2(24, 0)); most[0] = 0; for e in L.slice(0, 5): e.pos = o + Vector2(24 + e.id % 3, -5)
	var each := {1: 0, 2: 0}; var two := func() -> void: for p: Sim.P in s.players.values(): each[p.peer] = maxi(each[p.peer], L.filter(func(e): return e.state == "wind" and e.target.distance_to(p.p2()) < 1.0).size())
	on_(s, 10.0, two); ok(each == {1: F.ring, 2: F.ring}, "as many at each of two: %s" % each)
	for e: Sim.Ent in L: e.sub = "gunner"; e.state = "walk"; e.turn = 0
	each[1] = 0; each[2] = 0; on_(s, 10.0, two); ok(each.values().max() == F.ring, "nor do more shoot at one: %s" % each)
	# the very first raid comes one after the other
	q = ring_(0); s = q[0]; o = q[2]; L = range(4).map(func(i): return foe_(s, "raider", o + Vector2(i * 2.0, -5))); s.raid = {house = 0, state = "fight", t = 400.0, band = 0, budget = 3.0, lost = 0, n = 4}; most[0] = 0; for i in 80: s.raiders.tick(0.1); most[0] = maxi(most[0], L.filter(func(e): return e.state == "wind").size())
	ok(most[0] == 1, "one at a time: %d" % most[0])
## Each way of fighting, by its number in Raids.WAYS.
func test_fight_ways() -> void:
	var q := ring_(); var s: Sim = q[0]; var p: Sim.P = q[1]; var o: Vector2 = q[2]; var tile := func(v: Vector2) -> Vector2i: return Vector2i((v / 2.0).floor())
	var way := func(ent: Sim.Ent, w: String) -> Sim.Ent: ent.way = Raids.WAYS.find(w); return ent
	var crate := s.fac.add("crate", tile.call(o + Vector2(0, -20)), 0); var smelter := s.fac.add("smelter", tile.call(o + Vector2(-14, -24)), 0); var wall := s.fac.add("wall", tile.call(o + Vector2(14, -28)), 0); s.raiders._aim_t = [-1e9, -1e9]
	p.pos = s.terrain.at(o + Vector2(30, 30)); var from := o + Vector2(0, -34); var aim := {}
	for w: String in ["plain", "wall", "sap"]: s.ents.clear(); s.raiders._aim_t = [-1e9, -1e9]; var enemy: Sim.Ent = way.call(foe_(s, "raider", from), w); on_(s, 0.5); aim[w] = enemy.tid
	ok(aim == {plain = crate.id, wall = wall.id, sap = smelter.id}, "what they go for: %s, crate %d wall %d smelter %d" % [aim, crate.id, wall.id, smelter.id])
	# a wall: slow and level
	s.ents.clear(); var L := range(5).map(func(i): return way.call(foe_(s, "raider", from + Vector2(i * 2.0 - 4.0, -30.0 - (i % 3) * 3.0)), "wall")); on_(s, 6.0); var ys := L.map(func(one): return (wall.center() - one.pos).length()); ok(ys.max() - ys.min() < 3.6, "side by side: %s" % [ys]); var was: Vector2 = L[0].pos; on_(s, 1.0); ok(L[0].pos.distance_to(was) < 4.0 and L[0].pos.distance_to(was) > 0.8, "slowly: %.1f m in a second" % L[0].pos.distance_to(was))
	# the hunt: people, however far
	s.ents.clear(); var e: Sim.Ent = way.call(foe_(s, "raider", from), "hunt"); var d := e.pos.distance_to(p.p2()); on_(s, 3.0); ok(e.tid == 0 and e.pos.distance_to(p.p2()) < d - 8.0, "after you from %.0f m" % d); p.dead = 1e9; on_(s, 0.3); ok(e.tid != 0, "a building, if there is nobody"); p.dead = 0.0
	# sap: past people, also if they strike
	s.ents.clear(); p.pos = s.terrain.at(o + Vector2(-7, -29)); e = way.call(foe_(s, "raider", from), "sap"); on_(s, 9.0); ok(s.fac.all.get(smelter.id) == null or smelter.hp < smelter.maxhp, "to the machine past you: %.0f" % smelter.hp)
	# shoot: keeps its distance
	s.ents.clear(); for b in [crate, smelter, wall]: if s.fac.all.has(b.id): s.fac.remove(b)
	p.pos = s.terrain.at(o); e = way.call(foe_(s, "gunner", o + Vector2(0, -25)), "shoot"); var shots := [0]; on_(s, 6.0, func(): shots[0] += int(e.state == "wind")); d = e.pos.distance_to(o); ok(d > 17.5 and d < 22.5 and shots[0] > 8, "%.1f m, %d" % [d, shots[0]])
	p.pos = s.terrain.at(e.pos + Vector2(0, 10)); on_(s, 2.0); ok(e.pos.distance_to(p.p2()) > 13.0, "goes back from you: %.1f m" % e.pos.distance_to(p.p2()))
	# what never strikes goes along and stops: a shield on wheels
	var count := NativeFoes.new(); count.setup(PackedFloat32Array([4.0, 0.0, 1.0, 1.0, 26.0, 0.0, 0.0, 1.0]), PackedFloat32Array([1.1, 0.9, 2.4, 5.0, 2.0, 4.5])); var row := PackedFloat32Array([7, 0, o.x, o.y - 40.0]); row.resize(SimRaiders.ROW); row[19] = 3; row[20] = 1; var no := PackedVector3Array(); var at := 0.0; var struck := false
	var mill := s.fac.add("smelter", tile.call(o), 0)
	for k in 2:
		row[2] = o.x; row[3] = o.y - 40.0
		for i in 120: row = count.step(0.1, row, PackedVector3Array([Vector3(o.x, o.y, 0)]) if k else no, PackedByteArray([0]) if k else PackedByteArray(), PackedVector2Array(), Vector3(0, 0, -1), no, PackedInt32Array(), no, no, s.fac.nat, s.terrain.nat); struck = struck or row[5] != 0.0
		at = Vector2(row[2], row[3]).distance_to(o); ok(at > 17.0 and at < 22.5 and not struck, "it stops %.1f m off and strikes nobody" % at)
	s.fac.remove(mill)
	# a post counts for all of them
	for w: String in Raids.WAYS: s.ents.clear(); p.pos = s.terrain.at(o + Vector2(0, 30)); e = way.call(foe_(s, "raider", o + Vector2(0, -8)), w); e.post = o; e.leash = 12.0; on_(s, 4.0); ok(e.pos.distance_to(o) < 2.0, "%s: back at the post: %.1f" % [w, e.pos.distance_to(o)])
## A watchman goes no further than his ground. An archer does not stand out there shooting at him, but goes on to what they all came for.
func test_fight_archer_and_watchman() -> void:
	for way: float in [0.0, float(Raids.WAYS.find("shoot"))]:
		var q := ring_(); var s: Sim = q[0]; var o: Vector2 = q[2]; s.players[1].pos = s.terrain.at(o + Vector2(0, 300)); var b := s.fac.add("smelter", Factory.tile(Vector3(o.x, 0, o.y)), 0); var c := b.center(); var from := c + Vector2(0, -44)
		@warning_ignore("narrowing_conversion")
		var e := foe_(s, "gunner", from); e.way = way; var g := s.spawn("guard", from); g.home = b.id; g.hp = 1e6; b.maxhp = 1e6; b.hp = 1e6
		on_(s, 12.0, func(): g.hp = 1e6; g.pos = from + Vector2(0, 14))
		ok(e.pos.distance_to(c) < 26.0, "way %d: %.0f m from the building, not %.0f" % [way, e.pos.distance_to(c), from.distance_to(c)])
## The new words fit through the line, and who crouches or has lost heart is told.
func test_fight_wire() -> void:
	var s: Sim = ring_()[0]; for st in ["guard", "open", "aside"]: var e := foe_(s, "raider", Vector2(100, 5)); e.state = st; e.auto = st == "guard"; e.heart = float(st != "open")
	var rows: Array = []; for b in Wire.pack_ents(1.0, s.views.ent_snapshot()): rows.append_array(Wire.unpack_ents(b)[1])
	rows = rows.filter(func(r): return r[1] == "enemy"); ok(rows.map(func(r): return [r[6], r[14], r[12]]) == [["guard", true, false], ["open", false, true], ["aside", false, false]], "%s" % [rows])
