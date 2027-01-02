extends SceneTree
## godot --headless --path . -s tests/prayer_test.gd: the prayer before a raid and the sword of light, see the part `prayer`. tests/run.sh runs it with the unit tests.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var only := Array(OS.get_cmdline_user_args()); var pool := ""; if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	var mine: Array = get_method_list().map(func(m): return m.name).filter(func(m): return m.begins_with("test_") and (only.is_empty() or m in only))
	for m: String in mine:
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m]) != OK: continue
		var t := Time.get_ticks_msec(); call(m); print("DONE %s %d ms" % [m, Time.get_ticks_msec() - t])
	print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0]); quit(1 if fails else 0)



func run(s: Sim, sec: float) -> void: for i in roundi(sec / Data.TICK): s.tick()
## Players at home by day, nothing that could happen, stores empty but for `refined`. [sim, what it said]
func crew_(names: Array, refined := 100) -> Array:
	var s := Sim.new(5); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 0
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.rules.plagues = false; s.level = 8; s.raids_won = 1; s.clock = 0.4; s.storage.refined = refined
	var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for i in names.size(): s.join(i + 1, names[i]).pos = s.terrain.at(s.home() + Vector2(16 + i * 2, 16)); s.players[i + 1].fair = false
	return [s, said]
func told_(said: Array, what: String) -> Array: return said.filter(func(q): return q[0] == what)
func bad_(said: Array) -> Array: return told_(said, "toast").filter(func(q): return q[1][1] == "bad").map(func(q): return q[1][0])
func horn_(s: Sim, state := "warn", more := {}) -> void:
	s.raid = {house = 0, state = state, t = 45.0 if state == "warn" else Raids.LAST, ang = 0.0, budget = 5.0, n = 0, band = 1, style = "plain"}; s.raid.merge(more, true)
func kneel_(s: Sim, peer: int, on := true) -> void: s.players[peer].anim = Prayer.KNEEL if on else 0; s.players[peer].hp = 100.0
## Somebody who stands still beside the first player.
func foe_(s: Sim, sub: String, off := Vector2(10, 0), hp := -1.0) -> Sim.Ent:
	var e := s.spawn("enemy", s.players[1].p2() + off, sub); e.house = 0; e.maxhp = hp if hp > 0.0 else Data.ENEMIES[sub].hp; e.hp = e.maxhp; e.state = "stagger"; e.t = -1e6; return e
func fall_(s: Sim) -> void: var P: Prayer = s.parts.prayer; for i in 12: P.tick(Data.TICK)

func test_prayer_heard() -> void:
	var c := crew_(["Ada", "Ben"]); var s: Sim = c[0]; var P: Prayer = s.parts.prayer; var a: Sim.P = s.players[1]; kneel_(s, 1)
	for i in 100: P.tick(0.1)
	ok(P.blessed.is_empty() and P.open() == 0.0 and P.state().is_empty(), "no raid, nothing to pray for"); horn_(s); ok(P.open() == 45.0, "from the horn on")
	for i in 79: P.tick(0.1)
	ok(P.blessed.is_empty() and absf(P.state().knees[1] - 7.9) < 0.01, "not yet: %s" % P.state()); P.tick(0.1); ok(P.has(a) and P.gift.has("Ada") and told_(c[1], "blessed") == [["blessed", [1, 1], 0]], "after eight seconds, once"); P.tick(0.1); ok(told_(c[1], "blessed").size() == 1 and P.knelt.is_empty(), "and not again")
	ok(is_equal_approx(P.ward(a), 0.85) and is_equal_approx(P.might(a), 1.1), "%.2f %.2f" % [P.ward(a), P.might(a)]); ok(P.ward(s.players[2]) == 1.0 and P.might(s.players[2]) == 1.0, "whoever did not pray loses nothing")
	kneel_(s, 2); for i in 40: P.tick(0.1)
	kneel_(s, 2, false); P.tick(0.1); kneel_(s, 2); for i in 50: P.tick(0.1)
	ok(not P.has(s.players[2]), "whoever rises begins again"); for i in 31: P.tick(0.1)
	ok(is_equal_approx(P.ward(a), 0.82) and is_equal_approx(P.might(s.players[2]), 1.13), "stronger together"); s.raid.state = "fight"; P.tick(0.1); ok(P.has(a), "while they fight"); s.raid = {}; P.tick(0.1); ok(P.blessed.is_empty() and P.gift.is_empty() and P.ward(a) == 1.0, "until it is over")
	ok(is_equal_approx(Prayer.more(4), 0.09) and is_equal_approx(Prayer.more(8), 0.09) and Prayer.more(1) == 0.0 and Prayer.more(0) == 0.0, "nine at most")
func test_prayer_when() -> void:
	var c := crew_(["Ada"]); var s: Sim = c[0]; var P: Prayer = s.parts.prayer; var a: Sim.P = s.players[1]; kneel_(s, 1)
	horn_(s, "warn", {hush = true}); ok(P.open() == 0.0, "nobody betrays an ambush"); ok(not P.state().has("open"), "nor does the state"); horn_(s, "fight", {hush = true}); ok(P.open() == Data.PRAYER.late, "but one may pray when they have come"); s.raid.t = Raids.LAST - 21.0; ok(P.open() == 0.0, "for a while")
	horn_(s, "fight"); ok(P.open() == 0.0, "after a horn it is too late"); horn_(s, "warn", {price = 5}); ok(P.open() == 0.0, "a toll is no raid yet"); horn_(s); ok(P.kneels(a), "at home")
	a.pos = s.terrain.at(s.home() + Vector2(130, 0)); ok(not P.kneels(a), "not far from it"); a.pos = s.terrain.at(s.home() + Vector2(16, 16)); a.dead = 3.0; ok(not P.kneels(a), "nor dead"); a.dead = 0.0; a.vehicle = 5; ok(not P.kneels(a), "nor in a vehicle"); a.vehicle = 0; a.anim = 3; ok(not P.kneels(a), "nor on one's feet")
	a.anim = Prayer.KNEEL | 1 << 5; ok(P.kneels(a), "whatever is in the hand")
## The harm itself and the blow itself, not only the numbers.
func test_prayer_counts() -> void:
	var c := crew_(["Ada"]); var s: Sim = c[0]; var P: Prayer = s.parts.prayer; var a: Sim.P = s.players[1]; horn_(s)
	var hurt := func() -> float: a.hp = 100.0; s.hurt_player(a, 20.0, a.p2() + Vector2(0, 1)); return 100.0 - a.hp
	var hit := func() -> float: var e := foe_(s, "champion", Vector2(0, -2), 1e5); e.state = "open"; e.sub = "raider"; a.cd = 0.0; a.yaw = 0.0; s.request(1, "attack", [false, 0.0, [e.id]]); var n := e.maxhp - e.hp; s.ents.erase(e.id); return n
	var h0: float = hurt.call(); var b0: float = hit.call(); P.blessed["Ada"] = true; var h1: float = hurt.call(); var b1: float = hit.call(); print("  harm %.2f -> %.2f, blow %.2f -> %.2f" % [h0, h1, b0, b1])
	ok(h0 > 0.0 and absf(h1 / h0 - 0.85) < 0.02, "less harm"); ok(b0 > 0.0 and absf(b1 / b0 - 1.1) < 0.001, "harder blows")
func test_sword_cost() -> void:
	var c := crew_(["Ada"], 25); var s: Sim = c[0]; var P: Prayer = s.parts.prayer; var a: Sim.P = s.players[1]; a.pack = {refined = 4, plate = 2}; var e := foe_(s, "raider")
	s.request(1, "sword", [e.id]); ok(not a.pack.has("refined") and a.pack.plate == 2 and s.storage.refined == 19, "the pack first: %s %d" % [a.pack, s.storage.refined]); ok(s.ents.has(e.id) and told_(c[1], "sword").size() == 1, "it is on its way"); fall_(s); ok(not s.ents.has(e.id) and s.stats.kills == 1, "and he is down")
	e = foe_(s, "raider"); s.request(1, "sword", [e.id]); ok(bad_(c[1]).size() == 1 and "ready in" in bad_(c[1])[0] and s.storage.refined == 19 and told_(c[1], "sword_no").size() == 1, "it rests: %s" % [bad_(c[1])]); s.time += 31.0; s.request(1, "sword", [e.id]); ok(s.storage.refined == 9, "and comes again"); fall_(s)
	s.time += 31.0; e = foe_(s, "raider"); s.request(1, "sword", [e.id]); ok("10 refined manna" in bad_(c[1])[-1] and s.storage.refined == 9 and P.falling.is_empty() and s.ents.has(e.id), "too little: %s" % bad_(c[1])[-1])
	P.gift["Ada"] = true; s.request(1, "sword", [e.id]); fall_(s); ok(s.storage.refined == 9 and P.gift.is_empty() and not s.ents.has(e.id), "the first after a prayer costs nothing")
	a.pack = {refined = 30}; s.time += 31.0; e = foe_(s, "raider"); s.request(1, "sword", [e.id]); ok(a.pack.refined == 20 and s.storage.refined == 9, "all of it out of the pack"); ok(Prayer.pause(1) == 30.0 and Prayer.pause(4) == 42.0, "a crew waits longer")
func test_sword_whom() -> void:
	var c := crew_(["Ada", "Ben"], 1000); var s: Sim = c[0]; var P: Prayer = s.parts.prayer; var a: Sim.P = s.players[1]; var no := func(id: Variant, what: String) -> void: s.time += 60.0; var n: int = told_(c[1], "sword").size(); s.request(1, "sword", [id]); ok(told_(c[1], "sword").size() == n and s.storage.refined == 1000, what)
	no.call(0, "nobody"); no.call("x", "nonsense"); no.call(2, "not a friend"); s.request(1, "sword", []); var g := s.spawn("guard", a.p2() + Vector2(5, 0)); no.call(g.id, "nor a guard"); no.call(foe_(s, "works").id, "nor a building"); no.call(foe_(s, "raider", Vector2(70, 0)).id, "nor one far away")
	var e := foe_(s, "raider"); e.state = "seized"; no.call(e.id, "nor one in the talons"); e.state = "stagger"; a.dead = 5.0; no.call(e.id, "not when dead"); a.dead = 0.0; a.vehicle = 9; no.call(e.id, "not at a wheel"); a.vehicle = 0; var p := a.pos; a.pos.x += 5000.0; e.pos.x += 5000.0; no.call(e.id, "not under the earth"); a.pos = p
	s.ents.clear(); for q: Array in [["raider", 1.0], ["duelist", 1.0], ["gunner", 1.0], ["saboteur", 1.0], ["champion", 0.35], ["chief0", 0.35], ["chief3", 0.35], ["cover", -1.0]]:
		s.time += 60.0; e = foe_(s, q[0]); var hp: float = e.hp; s.request(1, "sword", [e.id]); fall_(s); var took: float = hp - (e.hp if s.ents.has(e.id) else 0.0); if q[1] > 0.0: ok(absf(took / hp - q[1]) < 0.01, "%s: %.0f of %.0f" % [q[0], took, hp])
		else: ok(took > 0.0, "%s: %.0f of %.0f" % [q[0], took, hp])
		s.ents.erase(e.id)
	ok(Prayer.harm("og", 1e6, 1e6) == Data.SWORD.captain and Prayer.harm("agag", 1e6, 1e6) < Data.CAPTAINS.agag.hp * 0.05, "a captain takes a small part")
## He fell while it was on its way: it takes who stands beside him, and nobody at all when there is none.
func test_sword_late() -> void:
	var c := crew_(["Ada"], 1000); var s: Sim = c[0]; var e := foe_(s, "raider"); var o := foe_(s, "raider", Vector2(13, 0)); var far := foe_(s, "raider", Vector2(30, 0)); s.request(1, "sword", [e.id]); s.ents.erase(e.id); fall_(s); ok(not s.ents.has(o.id) and s.ents.has(far.id), "the next one")
	s.time += 60.0; s.request(1, "sword", [far.id]); s.ents.erase(far.id); fall_(s); ok(s.parts.prayer.falling.is_empty() and s.stats.kills == 1, "nobody"); s.time += 60.0; e = foe_(s, "raider"); s.request(1, "sword", [e.id]); s.leave(1); fall_(s); ok(not s.ents.has(e.id), "whoever called it may be gone")
func test_prayer_saved() -> void:
	var c := crew_(["Ada"]); var s: Sim = c[0]; var P: Prayer = s.parts.prayer; ok(P.keep().is_empty(), "nothing to keep"); horn_(s); P.blessed["Ada"] = true; P.gift["Ada"] = true; var q: Dictionary = bytes_to_var(var_to_bytes(P.keep())); P.blessed.clear(); P.gift.clear(); P.take(q); ok(P.has(s.players[1]) and P.gift.has("Ada"), "there again")
	for bad in [{}, {who = 5}, {who = [1, 2], gift = "x"}]: P.take(bad); ok(P.blessed.is_empty() and P.gift.is_empty(), "a broken save has none")
	P.rest["Ada"] = s.time + 5.0; ok(P.state().rest == {Ada = 5.0}, "how long it rests"); s.time += 6.0; ok(not P.state().has("rest") and P.rest.is_empty(), "and no more")
## A real raid from its horn to its end, with one who kneels.
func test_prayer_raid() -> void:
	var c := crew_(["Ada"]); var s: Sim = c[0]; s.raids_won = 0; s.start_raid(3); ok(s.raid.state == "warn", "%s" % s.raid); kneel_(s, 1); var n := 0; while s.raid and s.raid.state == "warn" and n < 900: kneel_(s, 1); s.tick(); n += 1
	ok(s.parts.prayer.has(s.players[1]) and s.raid.get("state") == "fight", "prayed and they are here: %s" % s.raid.get("state")); s._end_raid(true); s.tick(); ok(s.parts.prayer.blessed.is_empty(), "over")
