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
		ok(toasts(q[1])[-1] == "%d seals of wrath call him back" % price, "and says so: %s" % toasts(q[1])[-1])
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
