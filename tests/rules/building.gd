extends "res://tests/rules_spec.gd"
## Putting up and taking down, rooms, power, switches and what a base needs to go on.

func test_power_groups() -> void:
	var s := sim(); for i in 5: s.fac.add("crate", Vector2i(10 + i * 3, 20), 0)
	for b: Factory.B in s.fac.machines.duplicate(): if b.kind == "hub": s.fac.remove(b)
	s.fac.add("turbine", Vector2i(0, 10), 0); s.fac.add("turbine", Vector2i(0, 14), 0); var eye := s.fac.add("turret", Vector2i(10, 10), 0); var bow := s.fac.add("harpoon", Vector2i(12, 10), 0); var pad := s.fac.add("lampstand", Vector2i(15, 10), 0); s.storm = 0.0; s.fac.tick(0.1)
	ok(s.fac.gen == 48.0 and s.fac.sat == 1.0 and [eye, bow, pad].all(func(b): return s.fac.fed(b) == 1.0), "enough for all: %.1f of %.1f" % [s.fac.draw, s.fac.gen]); var flames := []; for i in 4: var f := s.fac.add("dock", Vector2i(20 + i * 5, 10), 0); flames.append(f)
	s.fac.tick(0.1); var had := s.fac.draw; var none: float = s.fac.fed(flames[0]); ok(s.fac.sat < 1.0 and s.fac.fed(eye) > none, "what defends comes first by itself: %.2f, %.2f" % [s.fac.fed(eye), none])
	s.fac.set_filter(eye, "normal"); s.fac.set_filter(bow, "normal"); s.fac.tick(0.1); ok(is_equal_approx(s.fac.fed(eye), s.fac.sat) and is_equal_approx(s.fac.fed(flames[0]), s.fac.sat) and s.fac.draw == had, "in one group all slow down alike: %.3f" % s.fac.sat)
	for f in flames: s.fac.set_filter(f, "last")
	s.fac.set_filter(pad, "first"); s.fac.tick(0.1); ok(s.fac.fed(pad) == 1.0 and s.fac.fed(eye) > s.fac.fed(flames[0]) and s.fac.fed(flames[0]) < 0.3, "the last go short: %s" % [s.fac.nat.shares()]); ok(s.fac.lit("lampstand") and not s.fac.lit("dock"), "and stand still")
	s.fac.set_filter(eye, ""); ok(Factory.group(eye) == 0, "nobody chose")
	# a machine runs as fast as its group is fed, and what rests asks for nothing
	var u := sim(); var made := []; u.fac.add("harpoon", Vector2i(30, 10), 0); u.fac.add("harpoon", Vector2i(33, 10), 0); for i in 6: u.fac.add("dock", Vector2i(-40 + i * 5, 30), 0)
	for i in 2: var f := u.fac.add("smelter", Vector2i(10 + i * 4, 10), 0); f.inv = {ore_fe = 400}; u.fac.set_filter(f, ["first", "last"][i]); u.fac.add("belt1", Vector2i(10 + i * 4, 12), 1); u.fac.add("crate", Vector2i(10 + i * 4, 13), 0); made.append(f)
	run(u, 30); var count := made.map(func(f): return u.fac.at(f.pos + Vector2i(0, 3)).inv.get("plate", 0)); ok(count[0] >= 13 and count[1] <= count[0] / 3, "first %d, last %d of %.2f" % [count[0], count[1], u.fac.sat])
	var d0 := u.fac.draw; u.fac.hinder(made[0].id, "rest", 0.0); u.fac.tick(0.1); ok(u.fac.draw < d0, "resting draws nothing: %.1f after %.1f" % [u.fac.draw, d0]); u.fac.hinder(made[0].id, "rest", 1.0)
	# what somebody asks for, gifts, saves and tablets
	var w := crew_(["A"])[0] as Sim; var g := w.fac.add("smelter", Vector2i(10, 10), 0); w.fac.present(g); w.request(1, "filter", [g.id, "last"]); ok(Factory.given(g) and Factory.group(g) == 2, "a gift that comes last: " + g.filter); w.request(1, "filter", [g.id, "gear"]); ok(Factory.given(g) and Factory.group(g) == 1, "rubbish is normal")
	w.request(1, "filter", [g.id, "last"]); var o := reopened(w); ok(Factory.group(o.fac.all[g.id]) == 2 and Factory.given(o.fac.all[g.id]), "opened again"); ok(Pattern.take(w.fac, Rect2i(10, 10, 2, 2)).rows[0][5] == "last", "carved without the gift"); ok(Pattern.sound({name = "x", size = Vector2i(4, 4), rows = [["smelter", 0, 0, 0, "plate", "last"]]})[0].rows[0][5] == "last", "and read")

## Ride at every rock on the map: the worm must keep going, whatever the rider looks at.
func _stones(f: Factory) -> Array:
	var c := [0, 0, 0]
	@warning_ignore("integer_division")
	for i in 196: for q in f.stonework(Vector2i(i % 14, i / 14)): c[["crest", "talus", "bastion"].find(q[0])] += 1
	return c
func test_stonework() -> void:
	var f := Sim.new(5).fac; for q in Factory.kit(Vector2i(4, 4), 1): f.add(q[0], q[1], q[2])
	ok(_stones(f) == [12, 11, 4], "a lone room: 12 parapets, 11 feet, 4 corners, got %s" % [_stones(f)])
	f.remove(f.piece(Vector2i(4, 4), 2)); ok(_stones(f)[0] == 11 and _stones(f)[2] == 3, "a lost wall takes its stonework along, got %s" % [_stones(f)])
	f.add("panel", Vector2i(4, 4), 0); for q in Factory.kit(Vector2i(7, 4), 1): if f.can_place(q[0], q[1], q[2]) == "": f.add(q[0], q[1], q[2])
	ok(_stones(f)[0] == 18 and _stones(f)[2] == 6, "two rooms share one outline, got %s" % [_stones(f)])
	for q in f.stonework(Vector2i(4, 5)): ok((q[1] as Transform3D).basis.z.x < -0.9, "%s faces out" % q[0])
func test_refund() -> void:
	var s := Sim.new(5); var p := s.join(1, "A"); s.fac.add("shack", Vector2i(-2, -2), 0); s.construction.recount(); s.storage = {plate = 400}
	s.request(1, "build", ["mast", Vector2i(-6, 2), 0]); var m: Factory.B = s.fac.at(Vector2i(-6, 2)); s.storage.plate = 400; s.request(1, "remove", [m.id])
	ok(s.storage.plate == 415, "taking down with full stores loses nothing, got %d" % s.storage.plate)
	ok(s.economy.deposit("plate", 5) == 0, "stores above their limit take nothing new")
	p.pack = {raw_spice = 30}; s.storage.raw_spice = 400; s.leave(1); ok(s.storage.raw_spice == 430, "leaving with full stores loses no pack")
	s.join(1, "A"); s.storage = {plate = 100}; var b := s.fac.add("mast", Vector2i(-6, 2), 0); b.hp = b.maxhp * 0.2; var back := Factory.worth(b); s.request(1, "remove", [b.id])
	ok(back.plate < 15 and back.plate > 0 and s.storage.plate == 100 + back.plate, "tearing down a broken one is no free repair, got %d" % back.plate)
## A room that is only built in part costs what stands, at the price of the day.
func test_room_part() -> void:
	for k: float in [1.0, 1.1, 1.5]:
		var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; var t := Mods_.new(); s.add_part("ma", t); t.m = {build_cost = k}; s.mods_changed(); var p := s.join(1, "A"); for i in Data.ITEMS: s.storage[i] = 5000
		var had: Dictionary = s.storage.duplicate(); p.pos = s.terrain.at((Vector2(10, 10) + Vector2(1.5, 1.5)) * 2.0 + Vector2(59.5, 0)); s.request(1, "build", ["room", Vector2i(10, 10), 1]); var count := s.fac.shell.size(); ok(count > 0 and count < 30, "%d of 30 pieces, the rest is too far away" % count)
		var stands := {}; for b: Factory.B in s.fac.shell.values(): for i in b.def.cost: stands[i] = stands.get(i, 0) + b.def.cost[i]
		var due := Data.scaled(stands, k); for i in Data.ITEMS: ok(had[i] - s.storage[i] == due.get(i, 0), "at %.1f %s costs %d, paid %d" % [k, i, due.get(i, 0), had[i] - s.storage[i]])
		for go in 40: for b: Factory.B in s.fac.shell.values().filter(func(o): return s.fac.held(o) == ""): p.pos = s.terrain.at(b.center()); s.request(1, "remove", [b.id])
		ok(s.fac.shell.is_empty() and Data.ITEMS.keys().all(func(i): return s.storage[i] <= had[i]), "and nothing is gained by taking it down")
## A spire over empty ground says so, and not that its output is full.
func test_spire_dry() -> void:
	var s := sim(); s.raid_t = 1e9; var c := SpiceField.center(s.spice.seek(Data.erg_center(0), [])); var t := Vector2i((c * 0.5).floor()); var b := s.fac.add("derrick", t, 0); s.fac.add("belt1", t + Vector2i(2, 0), 0); var why := func() -> int: var l := Array(s.fac.nat.stuck()); var i := l.find(b.id); return l[i + 1] if i >= 0 else 0
	run(s, 60); ok(why.call() == -1, "its stream is full: %d" % why.call()); s.fac.add("crate", t + Vector2i(3, 0), 0); run(s, 6); ok(why.call() == 0, "it digs: %d" % why.call())
	s.progress.grow_wind = -1e9; s.spice.nat.take(c, 1e6, 60.0); run(s, 20)   # nothing grows back
	ok(why.call() == -5, "empty ground: %d" % why.call())
## Raiders cannot break a station, so they must not stand in front of one for ever.
func test_raid_station() -> void:
	for spot in [Vector2i(20, -1), Vector2i(20, -3), Vector2i(20, 1)]:
		var s := base_sim(); s.players[1].pos = s.terrain.at(Vector2(-60, -60)); s.fac.add("study", spot, 0); s.fac.add("study", spot + Vector2i(0, 2), 0); s.raid = {state = "fight", t = 400.0, house = 0, budget = 5.0, lost = 0, n = 1, ang = 0.0}
		var e := s.spawn("enemy", Vector2(60, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.state = "walk"; e.house = 0; run(s, 40); ok(e.pos.length() < 12.0, "a raider gets round it: at %s" % e.pos)
func test_airfield() -> void:
	var s := base_sim(); var p: Sim.P = s.players[1]; var heard := []; s.emit = func(m, d, _t = 0): if m == "toast": heard.append(d[0])
	ok(not s.economy.has_tech(Data.BUILDINGS.airfield), "not from the start"); s.techs.behemoth = true; ok(s.economy.has_tech(Data.BUILDINGS.airfield), "a crew that only wants a giant may build one, too"); s.request(1, "behemoth", []); ok(s.crawlers.giant("behemoth") == null and "landing flower" in heard[-1], "no giant without it: %s" % heard[-1])
	s.techs.thopter = true; s.request(1, "thopter", []); ok(s.count_ents("thopter") == 0, "no wheel of eyes either")
	var at := Vector2i(9999, 0); for i in 900: var q := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 1.6); if at.x == 9999 and s.fac.can_place("airfield", q, 0) == "": at = q
	ok(at.x != 9999, "there is room at home"); s.request(1, "build", ["airfield", at, 0]); var b: Factory.B = s.fac.at(at); if b == null: ok(false, "airfield stands"); return
	p.pos = s.terrain.at(b.center() + Vector2(0, 9)); s.request(1, "thopter", []); var t: Sim.Ent = null; for e in s.ents.values(): if e.kind == "thopter": t = e
	ok(t != null and t.state == "land" and t.pos.distance_to(b.center()) > 200.0 and t.y > s.terrain.height(t.pos.x, t.pos.y) + 40.0, "it comes from far away and high"); if t == null: return
	s.request(1, "enter", [t.id]); ok(p.vehicle == 0, "nobody enters it up there"); var sv := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(sv.ents[t.id].pos == t.to and sv.ents[t.id].state != "land", "saved on its way, it has landed")
	var jump := 0.0; var sec := 0.0; var was := Vector3(t.pos.x, t.y, t.pos.y)
	while t.state == "land" and sec < 60.0: s.tick(); sec += Data.TICK; var now := Vector3(t.pos.x, t.y, t.pos.y); jump = maxf(jump, now.distance_to(was)); was = now
	ok(t.state == "idle" and sec < 40.0 and jump < 45.0 * Data.TICK, "lands in %.0f s without a jump (%.2f m a tick)" % [sec, jump]); ok(t.pos.distance_to(b.center()) < 0.2 and absf(t.y - s.fac.floor_at(t.pos, -99.0)) < 0.05 and t.y > s.terrain.height(t.pos.x, t.pos.y) + 0.2, "wheels on the deck")
	s.request(1, "thopter", []); var u: Sim.Ent = null; for e in s.ents.values(): if e.kind == "thopter" and e != t: u = e
	ok(u != null and u.to.distance_to(t.pos) > 8.9, "the next one lands beside the first"); s.request(1, "behemoth", []); var g := s.crawlers.giant("behemoth"); ok(g != null, "a giant is bought here: %s" % heard[-1]); run(s, 60)
	var up := s.air.crane(); ok(up != null and up.state == "idle", "the cherub is there"); if up: note_("cherub %.0f m from the airfield" % up.pos.distance_to(b.center())); ok(s.air.fits(up.pos, -up.yaw, Data.AIRLIFTER, true, up), "and stands clear of buildings")
	var o := old_world(); ok(o.gifts.has("airfield"), "a world that already flies gets its first airfield free")
## Gear is made by hand, once, by everyone for themselves.
func test_workshop() -> void:
	var s := base_sim(); var a: Sim.P = s.players[1]; var b := s.join(2, "Bo"); var heard := []; s.emit = func(m, d, _t = 0): if m == "toast": heard.append(d[0])
	for k in Data.GEAR: ok((k == "hooks" and not Data.GEAR[k].has("tech") or Data.TECHS.has(Data.GEAR[k].get("tech", ""))) and ResourceLoader.exists("res://assets/icons/gear_%s.png" % k), k + " has a technology and a picture"); for i in Data.GEAR[k].get("cost", {}): ok(Data.ITEMS.has(i), "%s needs %s" % [k, i])
	for k in Data.GEAR: var m := RegEx.create_from_string("\\{(\\w+)\\}").search(Data.GEAR[k].say); ok(m == null or FileAccess.get_file_as_string("res://scripts/client/pad.gd").contains("\t" + m.get_string(1) + " = [") or FileAccess.get_file_as_string("res://scripts/client/keys.gd").contains(m.get_string(1) + " = "), "a key with a name: " + k)
	ok(not s.economy.has_tech(Data.BUILDINGS.workshop), "nothing to make yet"); s.request(1, "research", ["blade2"]); ok(not s.techs.has("blade2"), "needs the station"); s.techs.shield = true; ok(s.economy.has_tech(Data.BUILDINGS.workshop), "any plan for gear opens it"); s.techs.blade2 = true; s.storage.circuit = 100; s.techs.hooks = true
	s.request(1, "craft", ["shield"]); ok(s.gear.is_empty() and "carpenter's shop" in heard[-1], "nowhere to make it: %s" % heard[-1]); s.request(1, "shield", [true]); ok(not a.shield and "Make a halo" in heard[-1], "a plan is not a shield")
	s.request(1, "build", ["workshop", Vector2i(4, -1), 1]); a.pos = s.terrain.at(Vector2(10, 6)); s.storage.glass = 100; s.request(1, "craft", ["shield"]); ok(s.economy.has_gear(a, "shield") and not s.economy.has_gear(b, "shield") and s.storage.glass == 90, "one halo for one person"); s.request(1, "craft", ["shield"]); ok(s.storage.glass == 90, "never twice")
	s.request(1, "craft", ["blade2"]); ok(not s.economy.has_gear(a, "blade2"), "the blades are weapons now, see the part `arms`"); s.request(1, "craft", ["nonsense"]); s.request(1, "shield", [true]); ok(a.shield, "now the shield works"); s.storage.steel = 0; s.request(1, "craft", ["hooks"]); ok(not s.economy.has_gear(a, "hooks"), "no material, no hooks"); s.storage.steel = 100
	var w := s.serpents.spawn_worm(Vector2(300, 0), false, false, "brood"); w.state = "circle"; w.t = 0.0; w.pos = a.p2(); s.request(1, "mount", []); ok(a.worm == 0, "no ride without hooks"); s.request(1, "craft", ["hooks"]); ok(not s.economy.has_gear(a, "hooks"), "the crook is not made"); s.gear[a.name] = s.gear.get(a.name, []) + ["hooks"]; s.request(1, "mount", []); ok(a.worm == w.id, "and one with them")
	s.techs.erase("blade2"); s.request(1, "craft", ["jawbone"]); ok(not s.economy.has_gear(a, "jawbone"), "no jawbone without the plan for a blade"); s.techs.blade2 = true; var stock := [s.storage.gear, s.storage.steel]; for i in 2: s.request(1, "craft", ["jawbone"])
	ok(s.economy.has_gear(a, "jawbone") and not s.economy.has_gear(b, "jawbone") and [s.storage.gear, s.storage.steel] == [stock[0] - 20, stock[1] - 10], "a jawbone for 20 gearsets and 10 steel, once"); ok(not old_world().gear["*"].has("jawbone"), "no old world has one")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); t.join(7, "Ada"); t.join(8, "Bo"); ok(t.economy.has_gear(t.players[7], "shield") and not t.economy.has_gear(t.players[8], "shield"), "saved by name"); t.harm.hurt_player(t.players[7], 1e9, Vector2.ZERO); ok(t.economy.has_gear(t.players[7], "shield"), "not lost in death")
	# whoever had it before there were workshops keeps it, and so does everyone who joins that world
	var o := old_world(); var ada := o.join(1, "Ada"); var neu := o.join(2, "Somebody new"); for k in ["blade2", "shield", "hooks"]: ok(o.economy.has_gear(ada, k) and o.economy.has_gear(neu, k), "old world keeps " + k)
	ok(not o.economy.has_gear(ada, "blade3") and o.gifts.has("workshop"), "only the new things have to be made, and the first bench is free"); var p := Sim.from_save(bytes_to_var(var_to_bytes(o.to_save()))); p.join(1, "Ada"); ok(p.economy.has_gear(p.players[1], "hooks"), "still so after the next save")
## A crew that has spent every plate can still get going again.
func test_press() -> void:
	var s := base_sim(); var p: Sim.P = s.players[1]; s.storage = {ore_fe = 40, ore_cu = 10}
	for k in Data.PRESS:
		var from: String = Data.PRESS[k].keys()[0]; var all := Data.RECIPES.values().filter(func(q): return q.output.has(k) and q.input.has(from)); var r: Dictionary = all[0] if all else {}
		if r: ok(float(Data.PRESS[k][from]) / Data.PRESS_MAKES > float(r.input[from]) / r.output[k], "a machine makes %s from less" % k)
	p.pos = s.terrain.at(Vector2(60, 60)); s.request(1, "press", ["plate"]); ok(p.press == "", "only at the shack"); p.pos = s.terrain.at(Vector2(0, 8)); s.request(1, "press", ["bile"]); ok(p.press == "", "only simple things")
	s.request(1, "press", ["plate"]); s.request(1, "press", ["plate"]); ok(s.storage.ore_fe == 25 and p.press == "plate", "paid once, one job at a time"); var d := s.to_save(); ok(d.storage.ore_fe == 40, "saved halfway, the ore is back in the stores"); p.pos = s.terrain.at(Vector2(60, 60)); run(s, 11); ok(s.storage.get("plate", 0) == 5 and p.press == "", "five plates, wherever you went meanwhile")
	p.pos = s.terrain.at(Vector2(0, 8)); s.request(1, "press", ["plate"]); s.leave(1); ok(s.storage.ore_fe == 25, "whoever leaves gives it back")
## A shack may stand anywhere: harvesters unload there, not at the landing point.
func test_far_shack() -> void:
	var s := Sim.new(5); s.join(1, "A"); s.raid_t = 1e9; s.storm_t = 1e9; var at := Vector2i(9999, 0); for i in 900: var q := Vector2i(Vector2(30, 0).rotated(i * 0.7) * (1.0 + i * 0.0006)); if at.x == 9999 and s.fac.can_place("shack", q) == "": at = q
	ok(at.x != 9999, "a place for it"); s.storage = {plate = 500, wire = 500, gear = 500}; s.players[1].pos = s.terrain.at(Vector2(at) * 2.0); s.request(1, "build", ["shack", at, 0]); ok(s.fac.home() != null, "pitched")
	var h := s.spawn("harvester", Vector2(0, 3)); h.maxhp = 600; h.hp = 600; h.hopper = 100; h.state = "idle"; run(s, 5); ok(h.hopper == 100.0, "nothing vanishes at the empty landing point"); h.pos = s.home() + Vector2(9, 0); run(s, 5); ok(h.hopper == 0.0 and s.storage.get("raw_spice", 0) >= 99, "unloads at the shack: %d" % s.storage.get("raw_spice", 0))
## Rust knows as well as the rules whether a tile is indoors.
func test_rooms_twice() -> void:
	var s := sim(); var f := s.fac; for i in 4: for q in Factory.kit(Vector2i(100 + i * 3, 40 + i % 2), i): f.add(q[0], q[1], q[2])
	var same := func(why: String) -> int:
		var inside := 0; var off := 0; for y in range(36, 60): for x in range(96, 125): var t := Vector2i(x, y); inside += int(f.indoors(t)); off += int(f.indoors(t) != f.nat.indoors(x, y))
		ok(off == 0, "%s: %d tiles differ, %d are indoors" % [why, off, inside]); return inside
	var all: int = same.call("four rooms"); ok(all >= 27, "rooms there are"); var door: Factory.B = f.shell.values().filter(func(b): return b.type == "door")[0]; f.remove(door); var less: int = same.call("a doorway is gone"); ok(less < all, "open now"); f.add("door", door.pos, door.rot); ok(same.call("and back") == all, "closed again")
	for k in f.shell.keys().slice(0, 60): if f.shell.has(k): f.remove(f.shell[k]); same.call("one piece less"); if fails: break
	for q in Factory.kit(Vector2i(110, 50), 0): f.suppose(q[0], q[1], q[2])
	f.wake(); same.call("a dream leaves nothing")
## By hand as much goes into the stores as fits. The rest stays in the pack.
func test_unload_full() -> void:
	var got := []; var s := quiet_sim(["A"]); shrines(s, 1); s.emit = func(kind: String, d, _peer): if kind == "toast": got.append(d)
	var a: Sim.P = s.players[1]; var hub := s.fac.home(); a.pos = s.terrain.at(hub.center() + Vector2(0, -float(hub.def.reach) + 2.0)); var cap := int(s._cap)
	s.storage.plate = cap - 5; s.storage.wire = 0; s.storage.gear = cap + 40; a.pack = {plate = 20, wire = 9, gear = 3}; s.request(1, "deposit", [])
	ok(a.pack == {plate = 15, gear = 3} and s.storage.plate == cap and s.storage.wire == 9 and s.storage.gear == cap + 40, "nothing is lost: %s" % a.pack); ok(got == [["Unloaded 14 items. No room for 18", "good"]], "and told: %s" % [got])
	got.clear(); s.request(1, "deposit", []); ok(a.pack == {plate = 15, gear = 3} and got == [["Your stores are full of what you carry", "bad"]], "nothing fits: %s %s" % [a.pack, got])
	got.clear(); s.storage.plate = 0; s.storage.gear = 0; s.request(1, "deposit", []); ok(a.pack.is_empty() and s.storage.plate == 15 and s.storage.gear == 3 and got == [["Unloaded 18 items", "good"]], "with room again all of it goes: %s %s" % [a.pack, got])
## What the menu says of a whole room is what one costs that stands alone.
func test_room_price() -> void: var s := Sim.new(5); ok(Data.BUILDINGS.room.cost == s.fac.kit_cost(Vector2i(4, 1), 1), "%s, not %s" % [s.fac.kit_cost(Vector2i(4, 1), 1), Data.BUILDINGS.room.cost])
## In a save and in the next garden.
## Machines switched off one by one.
func test_switches() -> void:
	var q := undo_crew_(); var s: Sim = q[0]; var heard: Array = q[1]; var f := s.fac; var iron := f.add("smelter", Vector2i(14, 14), 0); var more := f.add("smelter", Vector2i(18, 14), 0); var wall := f.add("wall", Vector2i(24, 14), 0); var fire := f.add("generator", Vector2i(26, 14), 0);
	for b: Factory.B in [iron, more]: b.inv = {ore_fe = 12}
	fire.inv = {Data.BUILDINGS.generator.burn: 9}; run(s, 1.0); ok(iron.active and more.active, "both work"); var had := f.draw; var gen := f.gen
	s.request(1, "rest", [[iron.id, wall.id, 99999, "x"], true]); ok(f.rested == {iron.id: "A"} and told_(heard, "rested") == [["rested", [PackedInt32Array([iron.id]), "A"], 0]], "only what is a machine: %s" % [told_(heard, "rested")])
	run(s, 1.0); var left: int = iron.inv.get("ore_fe", 0); run(s, 6.0); ok(stands_(s, iron) and not iron.active and iron.inv.get("ore_fe", 0) == left and more.active and f.draw < had, "it stands and takes no power: %s %s" % [f.draw, had]); ok(iron.id not in f.nat.stuck(), "and lacks nothing")
	s.request(2, "rest", [PackedInt32Array([fire.id]), true]); run(s, 1.0); ok(f.gen < gen - 100.0, "a fire gives nothing: %s %s" % [f.gen, gen]); left = fire.inv.values()[0]; run(s, 5.0); ok(fire.inv.values()[0] == left, "and burns nothing")
	# kept, told to who comes, and still so after it came back
	ok(s.views.welcome(2).parts.switches == {off = {iron.id: "A", fire.id: "B"}}, "whoever comes knows"); var t := again_(s); ok(t.fac.rested == f.rested and stands_(t, t.fac.all[iron.id]) and not stands_(t, t.fac.all[more.id]), "saved")
	s.request(1, "remove", [iron.id]); run(s, 2.0); s.request(1, "undo", []); run(s, 1.1); ok(f.all.has(iron.id) and stands_(s, f.all[iron.id]) and f.rested[iron.id] == "A", "taken down and back, it rests")
	iron = f.all[iron.id]; s.construction.destroy(iron); run(s, 2.0); ok(f.rested.has(iron.id), "ruins remember"); s.repair.raise_ruin(s.ruins[0]); run(s, 1.1); ok(f.all.has(iron.id) and stands_(s, f.all[iron.id]), "raised, it rests")
	s.request(1, "remove", [more.id]); s.request(1, "rest", [[iron.id], false]); run(s, 1.1); ok(not f.rested.has(iron.id) and not stands_(s, f.all[iron.id]), "awake")
	s.request(1, "rest", [[iron.id], true]); f.remove(f.all[iron.id]); s.parts.undo.deeds.clear(); run(s, 1.1); ok(not f.rested.has(iron.id), "gone for good is forgotten")
	# who may not
	s.fac.hinder(fire.id, "frogs", 0.5); s.request(1, "rest", [[fire.id], false]); ok(f.pace(fire.id) == 0.5, "other causes stay")
	var p: Sim.P = q[2]; p.pos = s.terrain.at(Vector2(40, 300)); heard.clear(); s.request(1, "rest", [[fire.id], true]); ok(not f.rested.has(fire.id) and told_(heard, "rested") == [["rested", [PackedInt32Array([fire.id]), ""], 0]], "not from afar, and they hear so")
	for bad in [[], [[]], [1, true], [[fire.id], 1], [{}, true]]: s.request(2, "rest", bad)
	ok(f.rested.is_empty(), "nonsense")
	# what the rules themselves do for a machine
	var u := undo_crew_(); s = u[0]; var eye := s.fac.add("turret", Vector2i(14, 14), 0); ok(s.fac.fed(eye) > 0.0, "an eye"); s.request(1, "rest", [[eye.id], true]); ok(s.fac.fed(eye) == 0.0 and not s.fac.lit("turret"), "sees nothing")

## Ids are never given twice, not even when the last building fell before the world was saved. A broken stop would become whatever is built next.
func test_ids_once() -> void:
	var s := sim(); s.raid_t = 1e9; s.fac.add("wall", Vector2i(20, 20), 0); var b := s.fac.add("wall", Vector2i(24, 20), 0); s.construction.hurt(b, 1e6); ok(not s.fac.all.has(b.id), "it fell")
	var t := reopened(s); ok(t.fac.add("wall", Vector2i(28, 20), 0).id > b.id, "the next one is another"); var d := s.to_save(); d.erase("next_id"); ok(Sim.from_save(d).fac.next_id > 1, "older worlds open as well")

## What fell with something else does not fall a second time.
func test_falls_once() -> void:
	var s := sim(); s.raid_t = 1e9; var b := s.fac.add("wall", Vector2i(20, 20), 0); s.ruins = []; s.stats.lost = 0; s.construction.hurt(b, 1e6); s.construction.hurt(b, 1e6); ok(s.ruins.size() == 1 and s.stats.lost == 1, "%d ruins, %d lost" % [s.ruins.size(), s.stats.lost])
