extends "res://tests/rules_spec.gd"
## Visions, see the part `visions`: when a light comes, how one sees it, what each of the five is a sign of, and what is kept.

const KN := 15
## A quiet evening with that many people of that rank, the houses in place. -> [sim, what was said, the part]
func dusk_(crew := 1, level := 5) -> Array:
	var q := calm_(crew, level); var s: Sim = q[0]; s.old_hub(); s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.raid_t = 0.0; run(s, 1.1); s.days = 6; s.clock = 0.5; q[1].clear(); return [s, q[1], s.parts.visions]
## They walk to the light, kneel and see all of it.
func kneel_(s: Sim, sec := 14.0, peers := [1]) -> void:
	var v: Visions = s.parts.visions; var at: Vector2 = v.light.at
	for k in peers: to_(s, at + Vector2(k - 1.0, 0.5), k); s.players[k].hp = 100.0; s.players[k].hurt_t = 0.0; s.players[k].anim = KN
	run(s, sec); for k in peers: s.players[k].anim = 0
func vision_(s: Sim, kind: String, at := Vector2(0, 80)) -> Dictionary:
	var why: String = s.parts.visions.force(kind, at); ok(why == "", "%s can be shown: %s" % [kind, why]); if why: return {}
	kneel_(s); return s.parts.visions.signs.get(kind, {})

## At dusk, every third night at most, from rank 3 on, and it is gone in the morning. Whoever does not go loses nothing.
func test_vision_comes() -> void:
	var q := dusk_(); var s: Sim = q[0]; var v: Visions = q[2]; var nights := []; var kinds := {}; var was := [s.storage.duplicate(), s.credits, s.rep.duplicate()]
	for i in 24:
		s.clock = 0.7; run(s, 1.2); ok(v.light.is_empty(), "not by day"); s.clock = 0.82; run(s, 1.2)
		if v.light:
			nights.append(s.days); kinds[v.light.kind] = true; var d: float = v.light.at.distance_to(s.players[1].p2()); ok(d >= 60.0 and d <= 150.0 and not s.terrain.wet(v.light.at.x, v.light.at.y) and s.building_at(v.light.at) == null, "%.0f m off, dry and free" % d)
			s.clock = 0.98; run(s, 0.2); ok(not v.light.is_empty(), "it stands all night")
		s.days += 1; s.clock = 0.21; run(s, 1.2); s.clock = 0.23; run(s, 0.3); ok(v.light.is_empty(), "gone in the morning")
	print("  nights %s, %s" % [nights, kinds.keys()]); ok(nights.size() >= 7 and range(1, nights.size()).all(func(i): return nights[i] - nights[i - 1] >= 3), "every third night: %s" % [nights])
	var y: Years = s.parts.years; y.phase = "told"; y.time_left = 1e9; s.days += 6; s.clock = 0.82; run(s, 1.2); ok(v.light.is_empty(), "none while a dream waits"); y.phase = ""; run(s, 1.2); ok(not v.light.is_empty(), "but then"); v.light = {}; s.clock = 0.7; run(s, 0.2); nights.append(s.days)
	ok(v.signs.is_empty() and v.fast == 0.0 and was[1] == s.credits and was[2] == s.rep, "nothing was lost"); ok(told_(q[1], "toast").filter(func(x): return "light" in x[1][0]).size() == nights.size(), "said once each")
	var t: Sim = dusk_(1, 2)[0]; t.clock = 0.82; run(t, 1.2); ok(t.parts.visions.light.is_empty(), "not before rank 3")
	# the same for the same garden
	var a: Sim = dusk_()[0]; var b: Sim = dusk_()[0]; for x: Sim in [a, b]: x.rng.randf(); x.clock = 0.82; run(x, 1.2)
	ok(a.parts.visions.light == b.parts.visions.light and a.parts.visions.light.size() > 0, "decided by the garden and the day")
	for why in ["raid", "storm", "rest"]:
		var x: Sim = dusk_()[0]; if why == "raid": x.start_raid(0)
		elif why == "storm": x.storming = true
		else: x.parts.sabbath.phase = "rest"
		x.storm_t = 1e9; x.clock = 0.82; x.parts.visions.second(); ok(x.parts.visions.light.is_empty(), "not now: %s" % why)

## Kneeling begins it, friends see it with you, one may get up and leave, and an enemy or a blow ends it for now.
func test_vision_seen() -> void:
	var q := dusk_(3); var s: Sim = q[0]; var v: Visions = q[2]; ok(v.force("wheels", Vector2(0, 80)) == "", "there"); var at: Vector2 = v.light.at
	to_(s, at, 1); run(s, 2.0); ok(v.run == 0.0, "standing there is not enough"); s.players[1].anim = KN; run(s, 1.5); ok(v.run > 0.0 and v.seers.keys() == [1] and told_(q[1], "vision").size() == 1, "one sees it")
	to_(s, at + Vector2(9, 0), 2); s.players[2].anim = KN; run(s, 0.3); ok(v.seers.size() == 2 and told_(q[1], "vision")[1][2] == 2 and told_(q[1], "vision")[1][1][3] > 0.4, "a friend beside them sees the rest of it"); to_(s, at + Vector2(9, 3), 3); run(s, 0.5); ok(not v.seers.has(3), "not who only stands there")
	s.players[1].anim = 0; run(s, 1.0); ok(v.seers.size() == 2, "one may stand up"); to_(s, at + Vector2(50, 0), 1); run(s, 0.2); ok(v.seers.keys() == [2] and told_(q[1], "vision_off").size() == 1, "and leave")
	s.players[2].hurt_t = 3.0; run(s, 0.2); ok(v.run == 0.0 and v.seers.is_empty() and not v.light.is_empty(), "a blow ends it, the light stays"); s.players[2].hurt_t = 0.0; to_(s, at + Vector2(3, 0), 2); s.players[2].hp = 100.0; run(s, 5.0); ok(v.run > 0.0, "and it begins again")
	var e := s.spawn("enemy", at + Vector2(20, 0), "raider"); e.maxhp = 1e6; e.hp = 1e6; e.state = "walk"; s.tick(); ok(v.run == 0.0, "an enemy ends it"); s.ents.erase(e.id); s.players[2].anim = 0; to_(s, Vector2(0, 20), 2); run(s, 4.0)
	q[1].clear(); kneel_(s, 14.0, [1, 2, 3]); ok(v.light.is_empty() and v.signs.has("wheels") and v.seers.is_empty(), "seen"); ok(told_(q[1], "vision").size() == 3 and told_(q[1], "toast").size() == 1, "one line for all: %s" % [told_(q[1], "toast")])

func test_vision_bones() -> void:
	var q := dusk_(2); var s: Sim = q[0]; var v: Visions = q[2]; var w: Wrath = s.parts.wrath; s.rep = [-50.0, 0.0, 0.0, -40.0]; ok(v.truth("bones", Vector2.ZERO, v._dice(1)).is_empty(), "nobody is about to come")
	w.full_of = [w.need(0) * 0.7, 0.0, 0.0, w.need(3) * 0.4]; var d := vision_(s, "bones"); ok(d.house == 0 and not d.dark, "who it is: %s" % d); var words_: String = told_(q[1], "toast")[-1][1][0]; ok(Data.HOUSES[0].name in words_ and Visions.way(d.ang) in words_, words_)
	w.full_of = [w.need(0) * 1.1, 0.0, 0.0, w.need(3) * 2.0]; s.days = 6; s.clock = 0.9; run(s, 3.0); ok(s.raid.is_empty() and w.coming < 0, "not before the hour"); s.days = 7; s.clock = 0.4; run(s, 3.0); ok(s.raid.is_empty() and w.coming < 0, "nor in the morning")
	for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(4 * p.peer, 24))
	s.clock = 0.51; run(s, 2.2); ok(w.coming == 0, "the house that was shown, though another is angrier: %d" % w.coming); run(s, 63.0); ok(s.raid.get("house") == 0 and s.raid.ang == d.ang, "from that side: %s" % s.raid); s.raid.t = 0.5; run(s, 1.2)
	var host := s.ents.values().filter(func(e): return e.kind == "guard" and e.sub == "light"); ok(s.raid.state == "fight" and host.size() == 4, "two for each player: %d" % host.size()); ok(host.all(func(e): return absf(angle_difference(e.pos.angle(), d.ang)) < 0.4 and e.pos.length() < 90.0), "between them and home")
	var men := s.parts.raids.men() as Array; var enemy: Sim.Ent = men[0]; enemy.pos = host[0].pos + Vector2(3, 0); enemy.maxhp = 1e6; enemy.hp = 1e6; for i in 40: s.tick(); s.players[1].hp = 100.0; s.players[2].hp = 100.0
	ok(enemy.hp < 1e6, "they fight"); s.end_raid(true); run(s, 0.2); ok(s.ents.values().all(func(e): return e.sub != "light") and told_(q[1], "fx").any(func(x): return x[1][0] == "light_dust") and not v.signs.has("bones"), "and are dust again")
	# won over meanwhile, and one that comes by night
	s = dusk_()[0]; s.rep = [-50.0, 0.0, 0.0, 0.0]; s.parts.wrath.full_of[0] = 1e3; vision_(s, "bones"); s.rep[0] = 0.0; run(s, 1.2); ok(s.parts.visions.signs.is_empty(), "peace was made")
	s = dusk_()[0]; s.rep = [-50.0, 0.0, 0.0, 0.0]; s.parts.wrath.full_of[0] = 1e3; vision_(s, "bones"); s.parts.parley.pacts.append([0, "peace", 3600.0, -1]); run(s, 1.2); ok(s.parts.visions.signs.is_empty() and s.parts.wrath.coming < 0 and s.rep[0] < 0.0, "a peace pact counts as well: %s" % s.parts.visions.signs)
	s = dusk_()[0]; s.rep = [0.0, -50.0, 0.0, 0.0]; s.parts.wrath.full_of[1] = 1e3; d = vision_(s, "bones"); ok(d.dark, "by night"); s.start_raid(1); s.raid.t = 0.5; to_(s, Vector2(30, 30)); run(s, 1.2); host = s.ents.values().filter(func(e): return e.sub == "light"); ok(host.size() == 2 and host.all(func(e): return e.pos.distance_to(Vector2(30, 30)) < 25.0), "beside whom they hunt: %s" % [host.map(func(e): return e.pos)])
	# after loading they stand up again
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.visions.signs.has("bones"), "kept")

func test_vision_wheels() -> void:
	var q := dusk_(1, 3); var s: Sim = q[0]; var d := vision_(s, "wheels"); var at: Vector2 = d.place; ok(at.distance_to(Vector2(0, 80)) >= 120.0 and s.building_at(at) == null and not s.terrain.wet(at.x, at.y), "out there, on dry ground"); var had: int = s.storage.get("plate", 0)
	to_(s, at + Vector2(1, 0)); run(s, 8.0); ok(s.parts.visions.signs.has("wheels"), "nobody digs"); s.players[1].mine = true; run(s, 3.0); ok(s.parts.visions.state().wheels[2] > 0.3, "one digs"); run(s, 4.0); s.players[1].mine = false
	ok(not s.parts.visions.signs.has("wheels") and s.storage.plate == had + 30 and told_(q[1], "fx").any(func(x): return x[1][0] == "jars"), "thirty plates at rank 3: %s" % s.storage.plate)
	s = dusk_(1, 9)[0]; had = s.storage.get("motor", 0); d = vision_(s, "wheels"); to_(s, d.place); s.players[1].mine = true; run(s, 7.0); ok(s.storage.motor == had + 8, "what fits the rank"); d = vision_(s, "wheels", Vector2(0, 90)); s.days += 2; run(s, 1.2); ok(s.parts.visions.signs.is_empty(), "only until the next day is over")

func test_vision_statue() -> void:
	for kept in [1, 2]:
		var q := dusk_(); var sim_: Sim = q[0]; var v: Visions = q[2]; var h: Strongholds = sim_.parts.strongholds; for f in [1, 2]: if f != kept: h.list[3 + f].broken = true
		var d := vision_(sim_, "statue"); ok(d.field == kept, "the one that stands: %s" % d); var m: Vector2 = Forts.WEAK[kept][0]; var away := m.normalized() if kept == 1 else Vector2.RIGHT; var out := Forts.out(sim_.terrain, kept, m + away * 3.0); var inside := Forts.out(sim_.terrain, kept, m - away * 3.0)
		ok(not h.fort.shut(out) and not h.fort.shut(inside) and not h.sees(out, inside), "%d: a wall %s" % [kept, [h.fort.shut(out), h.fort.shut(inside), h.sees(out, inside)]]); sim_.request(1, "vision_blow", []); ok(d.blows == 4, "not from afar"); to_(sim_, out)
		for i in 9:
			ok(d.open == (i >= 4), "%d blows" % i); sim_.request(1, "vision_blow", []); run(sim_, 0.4); if d.open and i > 3: break
		ok(d.open and h.fort.connected(out, inside) and h.sees(out, inside) and not h.fort.shut(Forts.out(sim_.terrain, kept, m)), "%d: open" % kept); var by := m.rotated(PI) if kept == 2 else m.rotated(-0.6); ok(not h.sees(Forts.out(sim_.terrain, kept, by * 1.12), Forts.out(sim_.terrain, kept, by * 0.88)), "%d: the rest of it stands" % kept)
		var t := Sim.from_save(bytes_to_var(var_to_bytes(sim_.to_save()))); t.join(1, "A"); run(t, 0.2); ok(t.parts.strongholds.sees(out, inside), "%d: also after loading" % kept)
		sim_.days += 2; run(sim_, 1.2); ok(h.sees(out, inside), "no wall rises before your eyes"); to_(sim_, Vector2(0, 20)); run(sim_, 1.2); ok(not h.sees(out, inside) and v.signs.is_empty(), "%d: whole again" % kept)
	var s: Sim = dusk_()[0]; for f in [1, 2]: s.parts.strongholds.list[3 + f].broken = true
	ok(s.parts.visions.force("statue", Vector2(0, 80)) != "", "the ruin of Euphrates has gaps enough")

func test_vision_writing() -> void:
	var q := dusk_(); var s: Sim = q[0]; var v: Visions = q[2]; ok(v.lack().is_empty(), "nothing is short: %s" % v.lack()); var l := []
	for i in 4: var b := s.fac.add("smelter", Vector2i(12 + i * 3, 14), 0); s.fac.set_recipe(b, "plate"); l.append(b)
	for i in 10: s.fac.add("solar", Vector2i(12 + i * 4, 30), 0)
	s.clock = 0.5; run(s, 20.0); var d := v.lack(); print("  %s sat %.2f" % [d, s.fac.sat]); if d.get("what") == "power": s.fac.nat.gen_kw = 0; ok(false, "no power here")
	ok(d.what == "ore_fe" and d.n == 4, "four wait for ore: %s" % d); vision_(s, "writing"); ok("iron ore" in told_(q[1], "toast")[-1][1][0], "said"); ok(s.mod("machines") == 1.0, "not yet"); s.clock = 0.5
	for i in 60:
		s.clock = 0.5; for b in l: b.inv = {ore_fe = 6}; b.out = {}
		run(s, 1.0)
	print("  %s %s" % [v.waiting("ore_fe"), v.signs]); ok(is_equal_approx(s.mod("machines"), 1.06) and v.signs.is_empty(), "put right, and all machines are faster: %.2f" % s.mod("machines")); s.days += 1; s.clock = 0.6; run(s, 1.2); ok(s.mod("machines") == 1.0, "for a day")

func test_vision_ladder() -> void:
	var q := dusk_(2); var s: Sim = q[0]; var v: Visions = q[2]; var far := Vector2(0, 420); ok(v.truth("ladder", far, v._dice(1)).is_empty(), "nobody has a bed"); var b := s.fac.add("bed", Vector2i(10, 10), 0); s.beds["A"] = b.id
	ok(v.truth("ladder", Vector2(0, 90), v._dice(1)).is_empty() and v.force("ladder", far) == "", "only far from it"); kneel_(s); ok(v.signs.has("ladder") and s.players[1].p2().distance_to(far) < 5.0, "whoever still kneels stays there"); run(s, 0.2)
	s.players[1].anim = KN; run(s, 2.3); ok(s.players[1].p2().distance_to(b.center()) < 2.0 and told_(q[1], "spawn").size() == 1, "at the bed"); run(s, 5.0); ok(s.players[1].p2().distance_to(b.center()) < 2.0, "and stays, still on their knees")
	s.players[1].anim = 0; run(s, 0.3); s.players[1].anim = KN; run(s, 2.3); ok(s.players[1].p2().distance_to(far) < 3.0, "and back"); s.players[1].anim = 0; to_(s, far, 2); run(s, 0.3); s.players[2].anim = KN; run(s, 2.3); ok(s.players[2].p2().distance_to(far) < 1.0, "without a bed there is nowhere to go")
	to_(s, far); run(s, 0.3); var e := s.spawn("enemy", far + Vector2(20, 0), "raider"); e.maxhp = 1e6; e.hp = 1e6; s.players[1].anim = KN; s.players[1].hp = 1e6; run(s, 2.2); ok(s.players[1].p2().distance_to(far) < 2.0, "nobody flees that way"); s.ents.erase(e.id); s.days += 2; run(s, 1.2); ok(v.signs.is_empty(), "for one day")

## What was promised comes back after loading, and nonsense in a save is let go.
func test_vision_kept() -> void:
	var s: Sim = dusk_()[0]; ok(not s.to_save().parts.has("visions"), "nothing to keep"); var b := s.fac.add("bed", Vector2i(10, 10), 0); s.beds["A"] = b.id; s.rep[0] = -50.0; s.parts.wrath.full_of[0] = 1e3
	for k in ["bones", "wheels", "statue"]: vision_(s, k)
	vision_(s, "ladder", Vector2(0, 420)); ok(s.parts.visions.force("wheels", Vector2(0, 80)) == "", "one more stands"); var v: Visions = s.parts.visions; v.fast = v.now() + 0.5
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var u: Visions = t.parts.visions; ok(u.signs.keys().size() == v.signs.size() and u.light.kind == "wheels" and u.state() == v.state().merged({ladder = [0.0, 420.0, {}]}, true), "all there: %s\n%s" % [u.state(), v.state()]); ok(is_equal_approx(t.mod("machines"), 1.06), "still faster"); ok(t.views.welcome(0).size() > 0 and u.hello(null) == u.state(), "whoever joins hears it")
	for bad: Variant in [{light = 3, signs = [1]}, {light = {at = Vector2.INF, kind = "bones", data = {}}, signs = {bones = {house = 9, dark = 1}, wheels = {place = Vector2(NAN, 0)}, statue = {field = 77}, writing = {what = "x", n = 1}, ladder = 4, more = {}}, last = "x", fast = INF}, {signs = {statue = {field = 1, blows = -5, until = "x"}, writing = {what = "power", n = -4}}}]:
		u.take(bad); run(t, 1.2)
	ok(u.light.is_empty() and u.signs.is_empty() and SimSaveCheck.sound(t.to_save()), "%s" % [u.signs])
