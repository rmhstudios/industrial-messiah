extends SceneTree
## godot --headless --path . -s tests/boons_test.gd: the rules of what beating the captains and the crooked serpent gives, see the part `boons`. tests/run.sh runs it with the unit tests.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var only := Array(OS.get_cmdline_user_args()); var pool := ""; preload("res://tests/tidy.gd").start(); if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	var mine: Array = get_method_list().map(func(m): return m.name).filter(func(m): return m.begins_with("test_") and (only.is_empty() or m in only))
	for m: String in mine:
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m]) != OK: continue
		var t := Time.get_ticks_msec(); call(m); print("DONE %s %d ms" % [m, Time.get_ticks_msec() - t]); preload("res://tests/tidy.gd").up()
	print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0]); quit(1 if fails else 0)

# ---------------------------------------------------------------- helpers
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func world(covenant := "") -> Array:
	var s := Sim.new(5, 0, 2, covenant); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 100000
	s.raid_t = 0.0; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.rules.plagues = false; s.join(1, "A"); var said := []
	s.emit = func(m, d, _to = 0): said.append([m, d])
	run(s, 1.2); return [s, said]
func again(s: Sim) -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))
func toasts(said: Array) -> Array: return said.filter(func(q): return q[0] == "toast").map(func(q): return str(q[1][0]))
func k_(s: Sim, id: String) -> KeepRules.Held: return s.parts.keep.list[Keeps.IDS.find(id)]
## The captain of that keep is up, and falls. What the altar asks then is answered, so that it takes calls again.
func fell(s: Sim, id: String) -> void: k_(s, id).cap = KeepRules.FIGHTS; s.parts.keep.fallen(id, [1]); k_(s, id).asking = false; s.parts.votes.drop("keep_" + id)
func at_altar(s: Sim, id: String) -> void: var p: Sim.P = s.players[1]; p.pos = s.terrain.at(KeepRules.altar_at(s.terrain, id) + Vector2(0, 1.5)); p.hp = 1e9; p.dead = 0.0
func call_(s: Sim, id: String) -> void: at_altar(s, id); s.request(1, "altar", [id, "call"])
func near(a: float, b: float) -> bool: return absf(a - b) < 1e-6

# ---------------------------------------------------------------- the gains
func test_boons_gains_and_steps() -> void:
	var q := world(); var s: Sim = q[0]; var b: Boons = s.parts.boons
	for id: String in Data.BOONS.of:
		var d: Dictionary = Data.BOONS.of[id]; ok(d.key in Data.MODS and d.say.contains("%d") and near(s.mod(d.key), 1.0), "nothing yet: " + id)
		b.win(id); ok(near(s.mod(d.key), 1.0 + d.gain), "the first win over %s: %.3f" % [id, s.mod(d.key)])
		b.win(id); b.win(id); var want: float = pow(1.0 + d.gain, 1.5) if d.gain < 0.0 else 1.0 + d.gain * 1.5
		ok(near(s.mod(d.key), want) and b.wins(id) == 3, "two more, a quarter each: %s %.3f" % [id, s.mod(d.key)])
	ok(toasts(q[1]).count("Won for the works: Stores hold 20% more") == 1 and "Won for the works: Stores hold 30% more" in toasts(q[1]), "told what the crew has: %s" % [toasts(q[1])])
	b.win("nobody"); ok(b.won.size() == Data.BOONS.of.size(), "no such boss")
func test_boons_never_nothing() -> void:
	var s: Sim = world()[0]; var b: Boons = s.parts.boons; b.won.agag = Boons.MOST; s.mods_changed(); ok(s.mod("draw") > 0.0 and s.mod("draw") < 0.01, "less, never none: %s" % s.mod("draw"))
	b.win("agag"); ok(b.wins("agag") == Boons.MOST, "counted no further")
func test_boons_reach_the_works() -> void:
	var s: Sim = world()[0]; var cap := s.hub_cap(); var had: float = s.storage.plate
	s.parts.boons.win("og"); ok(near(s.hub_cap(), cap * 1.2) and near(s._cap, cap * 1.2) and s.storage.plate == had, "stores hold more: %s %s" % [s._cap, cap])

# ---------------------------------------------------------------- the keep
func test_boons_every_fall_counts_and_the_price_rises() -> void:
	var q := world(); var s: Sim = q[0]; var b: Boons = s.parts.boons
	fell(s, "og"); ok(b.wins("og") == 1 and near(s.mod("stores"), 1.2), "the first fall")
	for i in range(1, 4):
		var price := 5 * i; s.storage.seal = price - 1; call_(s, "og"); ok(not k_(s, "og").called and s.storage.seal == price - 1, "call %d wants %d seals" % [i, price])
		ok(toasts(q[1])[-1] == "Missing: 1 seal of wrath", "and says so: %s" % toasts(q[1])[-1])
		s.storage.seal = price + 2; call_(s, "og"); ok(k_(s, "og").called and s.storage.seal == 2, "paid: %s" % s.storage.seal)
		var e: Sim.Ent = s.parts.captains.fights.og.e; var want: float = Data.CAPTAINS.og.hp * s.difficulty * (1.0 + 0.25 * i)
		ok(near(e.maxhp, want) and e.hp == e.maxhp, "a quarter more health for each win: %s %s" % [e.maxhp, want])
		var f = s.parts.captains.fights.og; s.parts.captains._scale(f, 2); ok(near(e.maxhp, want + Data.CAPTAINS.og.hp * s.difficulty * Data.CAPTAINS.og.crew * (1.0 + 0.25 * i)), "also of what more people add")
		s.parts.captains.sleep("og"); fell(s, "og"); ok(b.wins("og") == i + 1, "a fight that was called for counts too")
func test_boons_first_fight_is_as_ever() -> void:
	var s: Sim = world()[0]; s.parts.boons.win("og"); s.parts.captains.wake("og"); ok(near(s.parts.captains.fights.og.e.maxhp, Data.CAPTAINS.og.hp * s.difficulty), "not called back")
func test_boons_a_fight_cut_short_gives_back_what_was_paid() -> void:
	var s: Sim = world()[0]; fell(s, "og"); fell_again(s); s.storage.seal = 13; call_(s, "og"); ok(s.storage.seal == 3, "ten paid: %s" % s.storage.seal)
	var t := again(s); ok(t.storage.seal == 13 and not k_(t, "og").called and t.parts.boons.wins("og") == 2, "ten back: %s" % t.storage.seal)
	var d := s.to_save(); d.parts.keep.og.erase("paid"); ok(Sim.from_save(d.duplicate(true)).storage.seal == 8, "a save from before says nothing: five")
	for bad in ["x", -7, NAN, 1e30]: d.parts.keep.og.paid = bad; var u := Sim.from_save(d.duplicate(true)); ok(u.storage.seal >= 3 and u.storage.seal <= 3 + Boons.price(Boons.MOST), "rubbish paid %s: %s" % [bad, u.storage.seal])
func fell_again(s: Sim) -> void: k_(s, "og").called = true; fell(s, "og")

# ---------------------------------------------------------------- the serpent
func test_boons_serpent_tamed() -> void:
	var s: Sim = world()[0]; var w: Part = s.parts.serpent; s.gear["*"] = ["hooks"]; var p: Sim.P = s.players[1]
	w.act = "lay"; w.to = w.middle() + Vector2(w.D.ring - 10.0, 0); p.pos = s.terrain.at(w.to); p.hp = 1e9
	ok(w.tame(p) and s.parts.boons.wins("crooked") == 1 and near(s.mod("regrow"), 1.25), "overcome: %s %.2f" % [s.parts.boons.won, s.mod("regrow")])

# ---------------------------------------------------------------- saved, and what goes on
func test_boons_saved() -> void:
	var s: Sim = world()[0]; s.parts.boons.win("og"); s.parts.boons.win("og"); s.parts.boons.win("crooked")
	var t := again(s); ok(t.parts.boons.won == {og = 2, crooked = 1} and near(t.mod("stores"), 1.25) and near(t.mod("regrow"), 1.25) and near(t._cap, s._cap), "as they were: %s %s" % [t.parts.boons.won, t._cap])
	ok(t.parts.boons.hello(null).won == t.parts.boons.won, "whoever joins is told")
func test_boons_old_world() -> void:
	var s: Sim = world()[0]; k_(s, "agag").given = true; k_(s, "agag").fallen = true; k_(s, "nimrod").given = true; s.parts.serpent.tamed = true
	var d := s.to_save(); d.parts.erase("boons"); var t := Sim.from_save(bytes_to_var(var_to_bytes(d)))
	ok(t.parts.boons.won == {agag = 1, nimrod = 1, crooked = 1} and near(t.mod("draw"), 0.85), "one win for each: %s" % [t.parts.boons.won])
	ok(again(t).parts.boons.won == t.parts.boons.won, "and only once")
	d = s.to_save(); d.parts.erase("boons"); d.parts.keep.agag.erase("given"); d.parts.keep.nimrod = 7; d.parts.erase("serpent"); ok(Sim.from_save(bytes_to_var(var_to_bytes(d))).parts.boons.won == {agag = 1}, "who has fallen counts, rubbish does not")
	ok(again(world()[0]).parts.boons.won.is_empty(), "nothing where nothing was beaten")
func test_boons_rubbish() -> void:
	var s: Sim = world()[0]; var b: Boons = s.parts.boons
	for bad in [{}, {won = 3}, {won = []}, {won = {og = "x", agag = -2, nimrod = NAN, tubal = INF, crooked = 0, moon = 4}}, {won = {3: 4}}]: b.take(bad); ok(b.won.is_empty() and near(s.mod("stores"), 1.0), "nothing out of %s" % bad)
	b.take({won = {og = 1e30, agag = 2.7}}); ok(b.won == {og = Boons.MOST, agag = 2}, "held within bounds: %s" % [b.won])
func test_boons_next_garden() -> void:
	var s: Sim = world()[0]; fell(s, "og"); var t := s.parts.flood.heir() as Sim
	ok(t.parts.boons.wins("og") == 1 and near(t.mod("stores"), 1.2) and near(t._cap, t.hub_cap()), "go along: %s" % [t.parts.boons.won])
	t.join(1, "A"); t.raid_t = 0.0; run(t, 1.2); fell(t, "og"); ok(t.parts.boons.wins("og") == 2 and near(t.mod("stores"), 1.25), "and the first fall there adds a step: %s" % [t.parts.boons.won])

# ---------------------------------------------------------------- the guide
func test_boons_guide() -> void:
	var i := Data.step("captain"); ok(i == Data.step("circuit") + 1 and i == Data.step("serpent") - 1 and Data.step_rank(i) == 8 and Data.OBJECTIVES[i].mark == "keep", "between the circuits and the serpent")
	var s: Sim = world()[0]; s.objective = i; s.obj_n = 0.0; s._obj_look(); ok(s.objective == i, "not done yet")
	ok(again(s).objective == i and again(s).parts.boons.won.is_empty(), "a save stays on its step")
	s.objective = Data.step("serpent"); ok(again(s).objective == Data.step("serpent"), "also beyond it")
	s.objective = i; fell(s, "og"); s._obj_look(); ok(s.objective > i, "a captain beaten")
	var t: Sim = world("swords")[0]; t.objective = i; t.obj_n = 0.0; t._obj_look(); ok(t.objective > i, "where nobody fights, it counts as done")

# ---------------------------------------------------------------- the ranks that ask for a fight
const ASKS := {10: 1, 12: 2, 14: 3}
## At the rank before, with all the goods and the manna that the next one asks. told: what the crew has heard of it since.
func ready_(s: Sim, rank: int) -> void:
	s.level = rank - 1; s.spice.nat.extracted = s.spice.reserve * (Data.PROPHECIES[rank].pct + 0.000001)
	var o: Offering = s.parts.offering; o.given(); o._given = s.offer(rank).duplicate()
## Keeps that this world never gets.
func never_(s: Sim, count: int) -> void: s.parts.keep._fill(); for i in count: var k: KeepRules.Held = s.parts.keep.list[i]; k.never = true; k.stood = false; k.stands = false
func up_(s: Sim) -> bool: var was := s.level; s._progress(); return s.level == was + 1
## Any of them, in the order of `ids`.
func beaten_(s: Sim, ids: Array) -> void: for id: String in ids: fell(s, id)
func test_boons_gate_each_rank() -> void:
	for order: Array in [["og", "agag", "nimrod", "tubal"], ["tubal", "nimrod", "agag", "og"], ["agag", "tubal", "og", "nimrod"]]:
		for rank: int in ASKS:
			var s: Sim = world()[0]; ready_(s, rank)
			for i in ASKS[rank]:
				ok(not up_(s) and s.parts.offering.wanted(rank) == {captains = ASKS[rank] - i}, "rank %d wants more after %d: %s" % [rank, i, s.parts.offering.wanted(rank)])
				fell(s, order[i])
			ok(up_(s), "rank %d with %d captains, %s first" % [rank, ASKS[rank], order[0]])
	for rank in range(2, Data.PROPHECIES.size()): ok(Data.PROPHECIES[rank].has("captains") == (rank in ASKS) and Data.PROPHECIES[rank].has("serpent") == (rank == 16), "rank %d" % rank)
func test_boons_gate_the_same_one_twice_is_one() -> void:
	var s: Sim = world()[0]; beaten_(s, ["og", "og", "og"]); ready_(s, 12); ok(not up_(s) and s.parts.offering.wanted(12) == {captains = 1}, "only distinct ones")
func test_boons_gate_never_a_fourth_then_the_serpent() -> void:
	var s: Sim = world()[0]; beaten_(s, ["og", "agag", "nimrod"])
	for rank in range(2, 16): ok(s.parts.offering.wanted(rank).is_empty(), "three are enough for rank %d" % rank)
	ready_(s, 15); ok(up_(s), "rank 15 asks for none"); ready_(s, 16); ok(not up_(s) and s.parts.offering.wanted(16) == {serpent = true}, "the last wants the serpent")
	s.parts.serpent.tamed = true; ok(up_(s), "tamed")
	var t: Sim = world()[0]; t.parts.serpent.tamed = true; ready_(t, 16); ok(up_(t), "and only the serpent")
func test_boons_gate_without_fights() -> void:
	var s: Sim = world("swords")[0]; ok(s.parts.keep.foes() == 0, "none to fight"); for rank in [10, 12, 14, 16]: ready_(s, rank); ok(up_(s), "under the covenant: rank %d" % rank)
	var t: Sim = world()[0]; t.raid_t = 1e9; run(t, 0.3); ready_(t, 14); ok(up_(t), "where nobody ever comes")
func test_boons_gate_keeps_that_never_rise() -> void:
	for gone in 5:
		var s: Sim = world()[0]; never_(s, gone); var can: int = 4 - gone; ok(s.parts.keep.foes() == can, "%d to fight" % can)
		for rank: int in ASKS:
			var count: int = mini(ASKS[rank], can); ok(s.parts.offering.wanted(rank) == ({captains = count} if count else {}), "%d never, rank %d: %s" % [gone, rank, s.parts.offering.wanted(rank)])
		ok(s.parts.offering.wanted(16) == ({serpent = true} if can >= 3 else {}), "%d never, the serpent: %s" % [gone, s.parts.offering.wanted(16)])
		s.objective = Data.step("captain"); s.obj_n = 0.0; s._obj_look(); ok((s.objective > Data.step("captain")) == (can == 0), "%d never: the captain step" % gone)
		s.objective = Data.step("serpent"); s.obj_n = 0.0; s._obj_look(); ok((s.objective > Data.step("serpent")) == (can < 3), "%d never: the serpent step" % gone)
		var ids := Keeps.IDS.slice(gone, gone + mini(3, can)); beaten_(s, ids); ready_(s, 14); ok(up_(s), "%d never: rank 14 with all that can be" % gone)
		if gone == 2: var u := again(s); ok(u.parts.keep.foes() == 2, "known again after loading: %d" % u.parts.keep.foes())
func test_boons_gate_no_slipping_through_the_flood() -> void:
	var s: Sim = world()[0]; s.parts.flood.phase = 1; run(s, 0.3); ok(s.parts.keep.state().is_empty() and s.parts.offering.wanted(10) == {captains = 1}, "nothing is waived because they are gone for a while")
	var t := again(world()[0]); ok(t.parts.offering.wanted(14) == {captains = 3}, "nor just after loading, before anybody is there: %s" % t.parts.offering.wanted(14))
func test_boons_gate_old_saves() -> void:
	for at in [9, 13, 15]:
		var s: Sim = world()[0]; s.level = at; var d := s.to_save(); d.parts.erase("boons"); d.parts.erase("offering")
		var t := Sim.from_save(bytes_to_var(var_to_bytes(d))); t.join(1, "A"); t.raid_t = 0.0; run(t, 1.2); ok(t.level == at, "the rank stays: %d" % t.level)
		ready_(t, at + 1); var want := {9: {captains = 1}, 13: {captains = 3}, 15: {serpent = true}}
		ok(not up_(t) and t.parts.offering.wanted(at + 1) == want[at], "only the next asks at %d: %s" % [at, t.parts.offering.wanted(at + 1)])
func test_boons_gate_next_garden() -> void:
	var s: Sim = world()[0]; beaten_(s, ["og", "agag", "nimrod"]); s.parts.serpent.tamed = true; var t := s.parts.flood.heir() as Sim; t.join(1, "A"); t.raid_t = 0.0; run(t, 1.2)
	ok(t.parts.offering.wanted(10) == {captains = 1} and t.parts.offering.wanted(16) == {serpent = true}, "what was won before does not count: %s" % t.parts.offering.wanted(10))
func test_boons_gate_rank_follows_at_once_and_is_told_once() -> void:
	var q := world(); var s: Sim = q[0]; ready_(s, 10); run(s, 3.5); ok(s.level == 9, "waits"); var line := "Next rank: %s. Defeat a captain in his keep" % Data.PROPHECIES[10].title
	ok(toasts(q[1]).count(line) == 1, "told once: %s" % [toasts(q[1])]); ok(again(s).parts.offering.told_foe == 10, "and not again after loading")
	fell(s, "nimrod"); run(s, 1.1); ok(s.level == 10, "follows within a second: %d" % s.level)
	# goods first, then the fight, each said once
	var w := world(); var t: Sim = w[0]; ready_(t, 12); t.parts.offering._given = {}; run(t, 2.5); ok(toasts(w[1]).filter(func(x): return x.begins_with("Next rank")).size() == 1 and toasts(w[1]).any(func(x): return x.ends_with("scriptorium")), "goods first: %s" % [toasts(w[1])])
	t.parts.offering._given = t.offer(12).duplicate(); run(t, 2.5); ok(toasts(w[1]).count("Next rank: %s. Defeat 2 captains in their keeps" % Data.PROPHECIES[12].title) == 1, "then the fight: %s" % [toasts(w[1])])
func test_boons_gate_what_the_clients_hear() -> void:
	var s: Sim = world()[0]; never_(s, 1); beaten_(s, ["agag"])
	var want := {can = 3, felled = ["agag"], tamed = false}; ok(s.parts.offering.state() == want and s.slow_state().parts.offering == want, "said: %s" % s.parts.offering.state())
	var h: Dictionary = s.parts.offering.hello(s.players[1]); ok(h.can == 3 and h.felled == ["agag"] and h.has("given"), "and to who joins")
	for rank in Data.PROPHECIES.size() + 1: ok(Offering.foe(rank, h.felled.size(), h.can, h.tamed) == s.parts.offering.wanted(rank), "judged the same from what was said: rank %d" % rank)

# ---------------------------------------------------------------- hardier
func test_boons_risen_keep_is_hardier_too() -> void:
	var s: Sim = world()[0]; fell(s, "og"); var k := k_(s, "og"); s.parts.keep._raise(k); s.parts.captains.wake("og")
	ok(not k.called and near(s.parts.captains.fights.og.e.maxhp, Data.CAPTAINS.og.hp * s.difficulty * 1.25), "risen, not called: %s" % s.parts.captains.fights.og.e.maxhp)
	var t := s.parts.flood.heir() as Sim; t.join(1, "A"); t.raid_t = 0.0; run(t, 1.2); t.parts.captains.wake("og"); ok(near(t.parts.captains.fights.og.e.maxhp, Data.CAPTAINS.og.hp * t.difficulty), "the first in a new garden is as ever")
