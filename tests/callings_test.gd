extends SceneTree
## godot --headless --path . -s tests/callings_test.gd: the callings and their gifts, see the part `callings`. tests/run.sh runs it with the unit tests.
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


const C := Data.CALLING
const FOOT := Vector2i(10, 10)
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func crew_(names: Array, ids: Array = []) -> Array:   # [a sim, what it said: [message, data, to whom]]
	var s := Sim.new(5); s.old_hub(); s.storage = {}; for k in Data.ITEMS: s.storage[k] = 1000
	for t in Data.TECHS: s.techs[t] = true
	s.parts.land.fix(0.45); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.gear = {}; s.level = 9
	var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for i in names.size(): s.join(i + 1, names[i], ids[i] if ids else "")
	return [s, said]
func one_() -> Sim: return crew_(["A"])[0]
func p_(s: Sim, peer := 1) -> Sim.P: return s.players[peer]
func toasts_(said: Array) -> Array: return said.filter(func(q): return q[0] == "toast").map(func(q): return q[1][0])
func part_(s: Sim) -> Callings: return s.parts.callings
## Somebody is a `k` who has learned so much of it.
func be_(s: Sim, k: String, had := 0.0, peer := 1) -> void: part_(s).folk[Pins.key(p_(s, peer))] = {now = k, had = {k: had}}
## Two sims: one where somebody has just reached the step of gift `i` of `k`, one where they are short of it (no calling, for the first). Short by more than one
## thing that happens can teach, see `C.bank`: what the test does teaches them too.
func both_(k: String, i: int) -> Array:
	var with := one_(); be_(with, k, C.steps[i]); var without := one_(); if i > 0: be_(without, k, C.steps[i] - 20.0)
	return [with, without]
func stand_(s: Sim, at: Vector2, peer := 1) -> void: p_(s, peer).pos = s.terrain.at(at)
func worm_(s: Sim, at: Vector2, sub := "", state_ := "circle") -> Sim.Ent: var w := s.spawn("worm", at, sub); w.state = state_; w.maxhp = 900.0; w.hp = 900.0; return w
func damaged_(s: Sim, type: String, tile: Vector2i, hp := 0.1) -> Factory.B: var b := s.fac.add(type, tile, 0); b.hp = b.maxhp * hp; s._upd(b); return b
func spent_(had: Dictionary, s: Sim) -> int:
	var r := 0
	for k in had: r += had[k] - s.storage.get(k, 0)
	return r

func test_callings_choose() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var said: Array = q[1]; var c := part_(s); var p := p_(s); var bed := s.fac.add("bed", Vector2i(100, 100), 0); stand_(s, bed.center() + Vector2(60, 0))
	ok(c.now(p) == "" and c.gift(p, "mend") == Data.MEND_REACH, "nobody has one at first"); for a in [[], ["x"], [1], ["smith", 2], [null]]: s.request(1, "calling", a)
	ok(c.now(p) == "", "nonsense changes nothing"); said.clear(); s.request(1, "calling", ["smith"]); ok(c.now(p) == "smith", "the first one anywhere")
	ok(said.any(func(m): return m[0] == "calling" and m[2] == 1 and m[1][0] == "smith"), "told to who asked"); ok(said.any(func(m): return m[0] == "callings" and m[2] == 0 and m[1] == {1: ["smith", 1]}), "and everybody what the others may know")
	ok(toasts_(said) == ["A is a smith now"], "told: %s" % [toasts_(said)]); c.learn(p, "smith", 9.0); ok(c.had(p, "smith") == 9.0, "learned")
	said.clear(); s.request(1, "calling", ["scribe"]); ok(c.now(p) == "smith" and toasts_(said) == ["Change your calling at a bed"], "not away from a bed: %s" % [toasts_(said)])
	stand_(s, bed.center() + Vector2(C.bed + 0.5, 0)); s.request(1, "calling", ["scribe"]); ok(c.now(p) == "smith", "nor from just too far")
	p.dead = 3.0; stand_(s, bed.center()); s.request(1, "calling", ["scribe"]); ok(c.now(p) == "smith", "nor the fallen"); p.dead = 0.0
	stand_(s, bed.center() + Vector2(C.bed - 0.5, 0)); s.request(1, "calling", ["scribe"]); ok(c.now(p) == "scribe" and c.had(p, "smith") == 9.0 and c.had(p, "scribe") == 0.0, "at a bed"); c._room = {}; c.learn(p, "scribe", 5.0)
	s.request(1, "calling", ["smith"]); ok(c.now(p) == "smith" and c.had(p, "smith") == 9.0 and c.had(p, "scribe") == 5.0, "what was learned stays and comes back")

func test_callings_learning() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var said: Array = q[1]; var c := part_(s); var p := p_(s); s.request(1, "calling", ["watchman"]); said.clear()
	c.learn(p, "smith", 5.0); ok(c.had(p, "smith") == 0.0 and c.had(p, "watchman") == 0.0, "only of the own calling"); c.learn(null, "watchman", 5.0)
	c.learn(p, "watchman", 1000.0); ok(c.had(p, "watchman") == C.bank, "no more than is saved up: %s" % c.had(p, "watchman")); c.learn(p, "watchman", 1.0); ok(c.had(p, "watchman") == C.bank, "and nothing more at once")
	for i in 60: c.second()
	c.learn(p, "watchman", 1000.0); ok(is_equal_approx(c.had(p, "watchman"), C.bank + C.pace), "then so much a minute: %s" % c.had(p, "watchman"))
	for i in 600: c.second()
	c.learn(p, "watchman", 1000.0); ok(is_equal_approx(c.had(p, "watchman"), 2.0 * C.bank + C.pace), "the saving is capped, too")
	said.clear(); for i in 200:
		for k in 180: c.second()
		c.learn(p, "watchman", 1000.0)
	ok(c.had(p, "watchman") == C.steps[-1], "stops at the last step: %s" % c.had(p, "watchman")); var t := toasts_(said).filter(func(x): return x.begins_with("Watchman"))
	ok(t == ["Watchman II: watching eyes within 30 m of you strike a quarter harder", "Watchman III: you take a fifth less damage"], "each step is told once: %s" % [t])
	ok(Callings.grade(0.0) == 1 and Callings.grade(C.steps[1]) == 2 and Callings.grade(C.steps[2]) == 3 and Callings.numeral("smith", C.steps[2]) == "Smith III", "steps")

func test_callings_taught() -> void:
	var s := one_(); var c := part_(s); var p := p_(s); var T: Dictionary = C.teach
	var taught := func(k: String, what: String, data := [], who := "A") -> float: be_(s, k); c._room = {}; s.happen(what, who, data); return c.had(p, k)
	ok(is_equal_approx(taught.call("smith", "built", ["crate"]), T.built), "building"); ok(is_equal_approx(taught.call("smith", "raised", [4]), 4.0 * T.raised), "raising")
	ok(taught.call("smith", "built", ["crate", 30]) == 0.0, "a tablet teaches no smith"); ok(is_equal_approx(taught.call("scribe", "built", ["crate", 30]), 3.0 * T.built), "but a scribe")
	ok(taught.call("watchman", "built", ["crate"]) == 0.0, "nor others"); ok(taught.call("shepherd", "felled") == 0.0, "nor what is not theirs"); ok(taught.call("watchman", "felled", [], "B") == 0.0 and taught.call("watchman", "felled", [], "") == 0.0, "nor what somebody else did")
	for k: String in Data.CALLINGS:
		for what: String in Data.CALLINGS[k].get("hears", []): ok(is_equal_approx(taught.call(k, what), minf(T[what], C.bank)), "%s learns by %s" % [k, what])
	ok(is_equal_approx(taught.call("watchman", "raid_won", [], ""), minf(T.raid_won, C.bank)), "a raid that is won"); ok(taught.call("scribe", "raid_won", [], "") == 0.0, "only the watchmen")
	be_(s, "smith"); c._room = {}; damaged_(s, "assembler", Vector2i(30, 30)); stand_(s, s.fac.at(Vector2i(30, 30)).center()); s._mend(p); ok(c.had(p, "smith") == 1.0, "mending: %s" % c.had(p, "smith"))
	be_(s, "pilot"); c._room = {}; var h := s.spawn("harvester", Vector2(60, 60)); h.maxhp = 600.0; h.hp = 600.0; p.vehicle = h.id; h.driver = 1; c.second(); h.pos += Vector2(75, 0); c.second(); ok(is_equal_approx(c.had(p, "pilot"), 75.0 / C.metres), "driving: %s" % c.had(p, "pilot"))
	h.dig = true; c.second(); ok(is_equal_approx(c.had(p, "pilot"), 75.0 / C.metres + C.digs), "and digging"); p.vehicle = 0; c.second(); ok(is_equal_approx(c.had(p, "pilot"), 75.0 / C.metres + C.digs), "not on foot")
	s = one_(); c = part_(s); p = p_(s); be_(s, "husbandman"); var f := s.fac.add("field", FOOT, 0); stand_(s, f.center() + Vector2(3, 0)); f.out = {wheat = 24}; s.request(1, "tend", [f.id]); ok(c.had(p, "husbandman") > 0.0, "tending")

## Smith.
func test_callings_mend() -> void:
	for q in [true, false]:
		var s: Sim = both_("smith", 0)[0 if q else 1]; var p := p_(s); var b := damaged_(s, "crate", Vector2i(30, 30)); stand_(s, b.center() + Vector2(20, 0)); s.request(1, "mend", [])
		ok((b.hp == b.maxhp) == q, "mending from 20 m: %s" % q); ok(part_(s).gift(p, "mend") == (Data.GIFTS.mend[0] if q else Data.MEND_REACH), "reach")
		if q: var far := damaged_(s, "crate", Vector2i(60, 30)); stand_(s, far.center() + Vector2(29, 0)); s.request(1, "mend", []); ok(far.hp < far.maxhp, "not from 29 m")
func test_callings_thrift() -> void:
	var cost := []; var rubble := []
	for q in [false, true]:
		var s: Sim = both_("smith", 1)[0 if q else 1]; var b := damaged_(s, "harpoon", Vector2i(30, 30)); stand_(s, b.center() + Vector2(5, 0)); var had := s.storage.duplicate(); s.request(1, "mend", []); ok(b.hp == b.maxhp, "mended"); cost.append(spent_(had, s))
		var r := s.fac.add("harpoon", Vector2i(30, 40), 0); s.hurt_building(r, 1e9); ok(s.fac.at(Vector2i(30, 40)) == null, "broken"); stand_(s, Vector2(30, 40) * Data.TILE + Vector2(6, 0)); had = s.storage.duplicate(); s.request(1, "mend", []); ok(s.fac.at(Vector2i(30, 40)) != null, "rebuilt"); rubble.append(spent_(had, s))
	ok(cost[1] > 0 and cost[0] > cost[1] * 1.5 and cost[0] <= cost[1] * 2, "mending costs half: %s" % [cost]); ok(rubble[1] > 0 and rubble[0] > rubble[1] * 1.5 and rubble[0] <= rubble[1] * 2, "rubble too: %s" % [rubble])
func test_callings_forge() -> void:
	for q in [true, false]:
		var s: Sim = both_("smith", 2)[0 if q else 1]; var b := damaged_(s, "harpoon", Vector2i(30, 30), 0.5); var far := damaged_(s, "harpoon", Vector2i(80, 30), 0.5); stand_(s, b.center() + Vector2(18, 0))
		var was := b.hp; var h := s.spawn("harvester", b.center() + Vector2(18, 5)); h.maxhp = 600.0; h.hp = 100.0; for i in 5: part_(s).second()
		ok((b.hp > was) == q and (h.hp > 100.0) == q, "what is worn within 20 m mends by itself: %s %s %s" % [q, b.hp - was, h.hp]); ok(far.hp == far.maxhp * 0.5, "not what is far")
		if q: was = b.hp; p_(s).vehicle = h.id; h.driver = 1; part_(s).second(); ok(b.hp == was, "not from a wheel")

## Shepherd.
func test_callings_calm() -> void:
	var s := one_(); var at := Data.erg_center(0); var w := worm_(s, at + Vector2(40, 0)); stand_(s, at); s.request(1, "calm", [w.id]); ok(w.state == "circle", "only a shepherd calms")
	be_(s, "scribe", C.steps[-1]); s.request(1, "calm", [w.id]); ok(w.state == "circle", "not another calling"); be_(s, "shepherd"); w.pos = at + Vector2(Data.GIFTS.calm[0] + 2.0, 0); s.request(1, "calm", [w.id]); ok(w.state == "circle", "not from beyond 60 m")
	for a in [[], [999999], ["x"], [1.5]]: s.request(1, "calm", a)
	w.pos = at + Vector2(Data.GIFTS.calm[0] - 2.0, 0); p_(s).dead = 3.0; s.request(1, "calm", [w.id]); ok(w.state == "circle", "not the fallen"); p_(s).dead = 0.0
	for r in [["old", "circle", 0, "the old one"], ["brood", "circle", 0, "one that carries people"], ["", "ride", 0, "one that is ridden"], ["", "leave", 0, "one that leaves"], ["", "circle", 7, "one of the works, that hunts a lure"]]:
		var v := worm_(s, at + Vector2(10, 0), r[0], r[1]); v.home = r[2]; part_(s)._calm = {}; s.request(1, "calm", [v.id]); ok(v.state == r[1], "not %s" % r[3])
	var full := worm_(s, at + Vector2(10, 0)); s.parts.jonah._full[full.id] = {}; s.request(1, "calm", [full.id]); ok(full.state == "circle", "not one that has swallowed somebody"); s.parts.jonah._full.clear()
	s.request(1, "calm", [w.id]); ok(w.state == "leave" and not w.rogue, "it turns and goes")
func test_callings_lull() -> void:
	for q in [false, true]:
		var s: Sim = both_("shepherd", 1)[0 if q else 1]
		var at := Data.erg_center(0); stand_(s, at); var wait: float = Data.GIFTS.lull[0] if q else Data.GIFTS.lull[1]
		var calm := func() -> bool: var w := worm_(s, at + Vector2(10, 0)); s.request(1, "calm", [w.id]); var r := w.state == "leave"; s.ents.erase(w.id); return r
		s.time = 100.0; ok(calm.call(), "one"); ok(not calm.call(), "not the next at once"); s.time = 100.0 + wait - 3.0; ok(not calm.call(), "not before %d s" % wait); s.time = 100.0 + wait; ok(calm.call(), "after %d s" % wait)
func test_callings_scales() -> void:
	for q in [true, false]:
		var s: Sim = both_("shepherd", 2)[0 if q else 1]
		var at := Data.erg_center(0); stand_(s, at); s.storage.tooth = 0; var w := worm_(s, at + Vector2(10, 0)); s.request(1, "calm", [w.id]); ok(s.storage.tooth == (int(Data.GIFTS.scales[0]) if q else 0), "scales: %s" % s.storage.tooth)

## Watchman.
func test_callings_might() -> void:
	var dealt := []; var serpent := []
	for q in [true, false]:
		var s: Sim = both_("watchman", 0)[0 if q else 1]; var p := p_(s); p.pos = Vector3(30, 5, 0); var e := s.spawn("enemy", Vector2(30, -2), "raider"); e.maxhp = 1000.0; e.hp = 1000.0; e.cd = 99.0; s.request(1, "attack", [false, 0.0]); dealt.append(1000.0 - e.hp)
		s.ents.erase(e.id); var w := worm_(s, Vector2(30, -8)); p.cd = 0.0; s.request(1, "attack", [false, 0.0]); serpent.append(900.0 - w.hp)
	ok(dealt[1] > 0.0 and is_equal_approx(dealt[0] / dealt[1], Data.GIFTS.might[0]), "raiders: %s" % [dealt]); ok(serpent[1] > 0.0 and is_equal_approx(serpent[0] / serpent[1], Data.GIFTS.might[0]), "serpents: %s" % [serpent])
func eyes_(s: Sim, far: float) -> float:
	var b := s.fac.add("turret", Vector2i(30, 30), 0); var at := b.center(); stand_(s, at + Vector2(far, 0)); var e := s.spawn("enemy", at + Vector2(0, 10), "raider"); e.maxhp = 1000.0; e.hp = 1000.0
	s.watch([b], 1.0, func(o): return s.terrain.at(o.center()), func(_o, _to): pass); s.fac.remove(b); s.ents.erase(e.id); return 1000.0 - e.hp
func test_callings_eyes() -> void:
	var near := []; for q in [true, false]: near.append(eyes_(both_("watchman", 1)[0 if q else 1], 20.0))
	ok(near[1] > 0.0 and is_equal_approx(near[0] / near[1], Data.GIFTS.eyes[0]), "eyes near a watchman: %s" % [near]); ok(is_equal_approx(eyes_(both_("watchman", 1)[0], C.post + 3.0), near[1]), "not from further than %d m" % C.post)
	var s: Sim = both_("watchman", 1)[0]; p_(s).dead = 3.0; ok(part_(s).posts() == [], "the fallen guard nothing")
func test_callings_ward() -> void:
	var left := []
	for q in [true, false]:
		var s: Sim = both_("watchman", 2)[0 if q else 1]; var p := p_(s); p.pos = Vector3(30, 5, 0); s.hurt_player(p, 20.0, Vector2(30, -2)); left.append(100.0 - p.hp)
	ok(is_equal_approx(left[1], 20.0) and is_equal_approx(left[0], 20.0 * Data.GIFTS.ward[0]), "blows take a fifth less: %s" % [left])

## Scribe.
func tablet_(s: Sim) -> void: s.parts.tablets._add({name = "One", size = Vector2i.ONE, rows = [["crate", 0, 0, 0, "", ""]]}, "A")
func test_callings_lay() -> void:
	var far: float = Data.TABLET.reach + 100.0
	for q in [true, false]:
		var s: Sim = both_("scribe", 0)[0 if q else 1]; tablet_(s); var to := Vector2i(FOOT.x + 150, FOOT.y); stand_(s, Vector2(to) * Data.TILE - Vector2(far, 0)); s.request(1, "tablet_lay", [1, to, 0]); run(s, 0.3)
		ok((s.fac.at(to) != null) == q, "laid from %d m: %s" % [far, q])
	ok(Data.TABLET.reach < far and far < Data.GIFTS.lay[0], "the far one is in between")
func test_callings_back() -> void:
	for q in [true, false]:
		var s: Sim = both_("scribe", 1)[0 if q else 1]
		tablet_(s); stand_(s, Vector2(FOOT) * Data.TILE); s.request(1, "tablet_lay", [1, FOOT, 0]); run(s, 0.2); ok(s.fac.at(FOOT) != null, "laid"); run(s, Data.TABLET.back + 2.0); s.request(1, "tablet_back", []); run(s, 0.3)
		ok((s.fac.at(FOOT) == null) == q, "taken back after %d s: %s" % [Data.TABLET.back + 2.0, q])
		if q: s.request(1, "tablet_lay", [1, FOOT, 0]); run(s, Data.GIFTS.back[0] + 2.0); s.request(1, "tablet_back", []); run(s, 0.3); ok(s.fac.at(FOOT) != null, "not after %d s" % Data.GIFTS.back[0])
## Whoever laid it may be gone by the time the last piece stands.
func test_callings_layer_gone() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; tablet_(s); stand_(s, Vector2(FOOT) * Data.TILE, 2); s.request(2, "tablet_lay", [1, FOOT, 0]); s.leave(2); run(s, 0.3); ok(s.fac.at(FOOT) != null and s.parts.tablets.jobs.is_empty(), "it is laid all the same: %s" % [s.parts.tablets.jobs])
func test_callings_learn() -> void:
	for q in [true, false]:
		var s: Sim = both_("scribe", 2)[0 if q else 1]
		var id := "harvester"; s.techs.erase(id); var b := s.fac.add("study", Vector2i(12, 8), 0); stand_(s, b.center() + Vector2(4, 0)); var price := s.tech_cost(id); ok(price > 0.0, "it costs talents")
		s.credits = price * Data.GIFTS.learn[0]; s.request(1, "research", [id]); ok(s.techs.has(id) == q, "a tenth less: %s" % q); if q: ok(is_zero_approx(s.credits), "and no more is paid: %s" % s.credits)
		s.techs.erase(id); s.credits = price * Data.GIFTS.learn[0] - 1.0; s.request(1, "research", [id]); ok(not s.techs.has(id), "with too little it is refused")

## Husbandman.
func farm_(s: Sim, far: float) -> Factory.B: var b := s.fac.add("field", FOOT, 0); s._count_buildings(); stand_(s, b.center() + Vector2(b.def.size * Data.TILE * 0.5 + far, 0)); b.out = {wheat = 40}; p_(s).pack = {}; return b
func test_callings_tend() -> void:
	for q in [true, false]:
		var s: Sim = both_("husbandman", 0)[0 if q else 1]; var b := farm_(s, 6.0); s.request(1, "tend", [b.id]); ok((p_(s).pack.get("wheat", 0) > 0) == q, "tending from 6 m: %s" % q)
		if q: b = farm_(both_("husbandman", 0)[0], 9.0)
	var t: Sim = both_("husbandman", 0)[0]; var c := farm_(t, 9.0); t.request(1, "tend", [c.id]); ok(p_(t).pack.is_empty(), "not from 9 m")
func test_callings_glean() -> void:
	for q in [true, false]:
		var s: Sim = both_("husbandman", 1)[0 if q else 1]
		var b := farm_(s, 1.0); s.request(1, "tend", [b.id]); ok(p_(s).pack.get("wheat", 0) == (50 if q else 40), "a quarter more: %s" % p_(s).pack)
		if q: b.out = {wheat = 40}; p_(s).pack = {plate = s.pack_max(p_(s)) - 44}; s.request(1, "tend", [b.id]); ok(p_(s).load() == s.pack_max(p_(s)) and p_(s).pack.wheat == 44, "no more than the pack holds: %s" % p_(s).pack)
func test_callings_feast() -> void:
	var T := Data.FEAST
	for q in [true, false]:
		var s: Sim = crew_(["A", "B"])[0]; if q: be_(s, "husbandman", C.steps[2], 1)
		else: be_(s, "husbandman", C.steps[2] - 20.0, 1)
		var b := s.fac.add("table", FOOT, 0); s._count_buildings(); for i in [1, 2]: stand_(s, b.center() + Vector2(4, 0), i)
		s.storage.fish = 0; s.request(1, "feast", [b.id]); var k: float = Data.GIFTS.feast[0] if q else 1.0; ok(is_equal_approx(s.parts.farm.fed.A, T.time * k), "lasts longer: %s" % s.parts.farm.fed.A)
		s.storage.fish = T.fish; s.request(2, "feast", [b.id]); var all: float = (T.time + T.more + T.longer) * k; ok(is_equal_approx(s.parts.farm.fed.A, all) and is_equal_approx(s.parts.farm.fed.B, all), "for everybody at the table: %s" % s.parts.farm.fed)
		var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.farm.fed == s.parts.farm.fed, "kept at full length")
## A guest may leave while the table is still laid.
func test_callings_guest_gone() -> void:
	var s: Sim = crew_(["A", "B"])[0]; var b := s.fac.add("table", FOOT, 0); s._count_buildings(); for i in [1, 2]: stand_(s, b.center() + Vector2(4, 0), i)
	s.request(2, "feast", [b.id]); s.leave(2); s.request(1, "feast", [b.id]); ok(s.parts.farm.fed.has("A"), "the one who stays eats all the same: %s" % s.parts.farm.fed)

## Pilot. `drive` is for the client alone.
func test_callings_drive() -> void:
	for q in [true, false]:
		var s: Sim = both_("pilot", 0)[0 if q else 1]; ok(part_(s).gift(p_(s), "drive") == (Data.GIFTS.drive[0] if q else 1.0), "worth: %s" % q)
func wheel_(s: Sim) -> Sim.Ent:
	var e := s.spawn("harvester", Data.erg_center(0)); e.maxhp = 600.0; e.hp = 600.0; e.state = "idle"; e.driver = 1; p_(s).vehicle = e.id; stand_(s, e.pos); return e
func test_callings_dig() -> void:
	var got := []
	for q in [true, false]:
		var world: Sim = both_("pilot", 1)[0 if q else 1]
		var wheel := wheel_(world); wheel.dig = true; world._harvester(wheel, 1.0); got.append(wheel.hopper)
	ok(got[1] > 0.0 and is_equal_approx(got[0] / got[1], Data.GIFTS.dig[0]), "digs a fifth faster: %s" % [got])
	var s: Sim = both_("pilot", 1)[0]; var e := wheel_(s); e.driver = 0; ok(part_(s).wheel(e, "dig") == 1.0, "not without them")
func test_callings_hull() -> void:
	var lost := []
	for q in [true, false]:
		var s: Sim = both_("pilot", 2)[0 if q else 1]
		var e := wheel_(s); s._bite(worm_(s, e.pos + Vector2(3, 0))); lost.append(600.0 - e.hp)
	ok(lost[1] > 0.0 and is_equal_approx(lost[0] / lost[1], Data.GIFTS.hull[0]), "a bite takes half: %s" % [lost])

func test_callings_kept() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var c := part_(s); s.request(1, "calling", ["smith"]); c.learn(p_(s), "smith", 7.0); be_(s, "scribe", 100.0); c.folk[Pins.key(p_(s))].had["smith"] = 7.0
	var again := func() -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))
	var t: Sim = again.call(); ok(t.parts.callings.folk == c.folk, "kept: %s" % [t.parts.callings.folk]); t.join(1, "A"); ok(t.parts.callings.now(p_(t)) == "scribe" and t.parts.callings.had(p_(t), "smith") == 7.0, "and theirs again")
	ok(t.welcome(1).parts.callings.mine[0] == "scribe", "told on joining")
	var d: Dictionary = s.to_save(); d.parts.erase("callings"); var old := Sim.from_save(bytes_to_var(var_to_bytes(d))); ok(old.parts.callings.folk == {}, "a save without callings loads")
	ok(not crew_(["A"])[0].to_save().parts.has("callings"), "nothing to keep is not saved")
	for bad in [{}, {folk = 5}, {folk = {4: {now = "smith"}, "x": 5, "y": {now = "nope"}, "z": {now = 7}, "q".repeat(41): {now = "smith"}}}]: c.take(bad); ok(c.folk == {}, "not believed: %s" % [bad])
	c.take({folk = {"a": {now = "smith", had = {"smith": INF, "scribe": "x", "nope": 3.0, "pilot": -5.0, "watchman": 1e9, 4: 1.0}}, "b": {now = "pilot", had = 9}}}); ok(c.folk == {"a": {now = "smith", had = {smith = 0.0, scribe = 0.0, pilot = 0.0, watchman = C.steps[-1]}}, "b": {now = "pilot", had = {}}}, "and cleaned: %s" % [c.folk])
func test_callings_follow() -> void:
	var s := one_(); be_(s, "pilot", 90.0); var n_: Sim = s.parts.flood.heir(); ok(n_.parts.callings.folk == part_(s).folk, "into the next garden: %s" % [n_.parts.callings.folk]); n_.parts.callings.folk.clear(); ok(part_(s).folk.size() == 1, "a copy")
## Two who came with no name are told apart by their machine.
func test_callings_ids() -> void:
	var q := crew_(["", ""], ["aaaaaaaaaaaaaaaa", "bbbbbbbbbbbbbbbb"]); var s: Sim = q[0]; var c := part_(s); ok(Pins.key(p_(s, 1)) != Pins.key(p_(s, 2)), "two keys"); s.request(1, "calling", ["smith"]); s.request(2, "calling", ["pilot"]); ok(c.now(p_(s, 1)) == "smith" and c.now(p_(s, 2)) == "pilot", "each their own")
	ok(c.crew() == {1: ["smith", 1], 2: ["pilot", 1]}, "%s" % [c.crew()]); s.leave(1); s.join(3, "Other", "aaaaaaaaaaaaaaaa"); ok(c.now(p_(s, 3)) == "smith", "whoever comes back has theirs")
func test_callings_hint() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var said: Array = q[1]; var told := func() -> int: return toasts_(said).filter(func(t): return t.contains("calling")).size()
	for i in C.hint + 20: part_(s).second()
	ok(told.call() == 1, "somebody without one hears of them once: %d" % told.call())
