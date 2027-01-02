extends SceneTree
## godot --headless --path . -s tests/crowns_test.gd: the three ways to win the game of houses, see the part `crowns`, and the trial of arms, see the part `war`.
## tests/run.sh runs it with the unit tests.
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

const C := Data.CROWNS; const T := Data.TRIAL
var said: Array = []; var deeds: Array = []
func world_(rank := 9, crew := 1) -> Sim:
	var s := Sim.new(5); s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.council.still = true; s.parts.feuds.still = true; s.parts.fealty.still = true
	for i in crew: s.join(i + 1, char(65 + i))
	s.level = rank; s.raid_t = 0.0; s.storm_t = 1e9; s.rogue_t = 1e9; s.credits = 1e9; said = []; deeds = []
	var heard := said; var done := deeds; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d[0]) elif m == "ach": done.append(d)
	return s
func cro_(s: Sim) -> Victories: return s.parts.crowns
func pass_(s: Sim, sec: int) -> void: for i in sec: cro_(s).second()
func swear_(s: Sim, many: int) -> void: for h in many: s.parts.fealty.swear(h, "A")
## Seconds that the days of peace take at this hour of the day.
func days_(s: Sim, days: float) -> int: return ceili(days / Data.day_step(s.clock, 1.0, s.mod("day"))) + 2

func test_crowns_sword() -> void:
	var s := world_(7); var was := s.mod("machines"); swear_(s, C.sworn - 1); pass_(s, 2); ok(cro_(s).here.is_empty(), "two are not enough")
	s.parts.fealty.swear(C.sworn - 1, "A"); pass_(s, 2); ok(cro_(s).here == ["sword"] and cro_(s).won == {sword = 1} and is_equal_approx(s.mod("machines"), was * 1.08) and deeds == ["crown_sword"], "by the sword: %s %s %s" % [cro_(s).here, s.mod("machines"), deeds])
	ok("Won by the sword. Machines work 8% faster" in said, "told: %s" % [said])
	s.parts.fealty.oath.clear(); swear_(s, C.sworn); pass_(s, 2); ok(cro_(s).won.sword == 1 and deeds.size() == 1, "once in a garden, and it stays")
func test_crowns_gold() -> void:
	var s := world_(3); var was := s.value("raw_spice"); s.parts.envoys.owed = [1, 1, 1, 0]; pass_(s, 2); ok(cro_(s).here.is_empty(), "three are not enough")
	s.parts.envoys.owed[3] = 2; pass_(s, 2); ok(cro_(s).here == ["gold"] and is_equal_approx(s.value("raw_spice"), was * 1.1), "by gold: %s" % [cro_(s).here])
func test_crowns_peace() -> void:
	var s := world_(C.rank); s.clock = 0.4; var was := s.mod("digging"); pass_(s, days_(s, 6.0)); ok(cro_(s).here.is_empty() and cro_(s).calm > 5.9, "not yet: %s" % cro_(s).calm)
	pass_(s, days_(s, 1.0)); ok(cro_(s).here == ["peace"] and is_equal_approx(s.mod("digging"), was * 1.08), "by peace: %s" % [cro_(s).here])
func test_crowns_peace_broken() -> void:
	var s := world_(C.rank - 1); pass_(s, 100); ok(cro_(s).calm == 0.0, "not before rank %d" % C.rank); s.level = C.rank; pass_(s, 100); ok(cro_(s).calm > 0.0, "counted")
	s.rep[2] = -1.0; pass_(s, 1); ok(cro_(s).calm == 0.0, "a house below nothing"); s.rep[2] = 0.0
	for what: String in ["raid_lost", "treachery"]: pass_(s, 100); s.happen(what); ok(cro_(s).calm == 0.0, what)
	pass_(s, 100); s.happen("raid_won"); ok(cro_(s).calm > 0.0, "a raid that is won breaks nothing")
	s.parts.war.declare(0, "A"); s.rep = [0.0, 0.0, 0.0, 0.0]; pass_(s, 1); ok(cro_(s).calm == 0.0, "war, declared is enough"); s.parts.war.over(0)
	pass_(s, 100); var had := cro_(s).calm; s.parts.flood.phase = 1; pass_(s, 100); s.parts.flood.phase = 0; var p: Dictionary = s.players.duplicate(); s.players.clear(); pass_(s, 100); s.players.merge(p)
	ok(cro_(s).calm == had, "time stands in the flood and with nobody there")
	ok(cro_(s).state().calm == floorf(had * 4.0) / 4.0, "told in quarters")
func test_crowns_save() -> void:
	var s := world_(); swear_(s, C.sworn); pass_(s, 2); var c := cro_(s); c.calm = 2.5; var d := c.keep().duplicate(true)
	var t := world_(); cro_(t).take(d); ok(cro_(t).won == {sword = 1} and cro_(t).here == ["sword"] and cro_(t).calm == 2.5 and is_equal_approx(t.mod("machines"), s.mod("machines")), "kept: %s" % [cro_(t).keep()])
	for x: Variant in [null, -5, "x", {won = 5, here = 3, calm = "x"}, {won = {nothing = 1, sword = "a", gold = -1, peace = 1.5}, here = ["sword", 4, "peace"], calm = INF}]:
		cro_(t).take(x if x is Dictionary else {won = x, here = x, calm = x}); ok(cro_(t).won.is_empty() and cro_(t).here.is_empty() and cro_(t).calm == 0.0 and t.mod("machines") == 1.0, "nonsense: %s" % [x])
	cro_(t).take({won = {gold = 1000000}, here = ["gold", "gold"]}); ok(cro_(t).won == {gold = Victories.MOST} and cro_(t).here == ["gold"], "no more than there can be")
	var next := world_(); cro_(next).follow(c); ok(cro_(next).won == {sword = 1} and cro_(next).here.is_empty() and cro_(next).calm == 0.0 and next.mod("machines") > 1.0, "into the next garden")
	swear_(next, C.sworn); pass_(next, 2); ok(cro_(next).won.sword == 2 and is_equal_approx(next.mod("machines"), 1.0 + 0.08 * 1.25), "a quarter on top: %s" % next.mod("machines"))

## A world in which the keeps stand and the house is an ally.
func keep_world_(crew := 1) -> Sim:
	var s := world_(9, crew); s.raid_t = 0.0; s.parts.keep.tick(0.1); s.rep = [0.0, T.favour, 0.0, 0.0]; return s
func war_(s: Sim) -> War: return s.parts.war
func ask_(s: Sim, h: int, peer := 1) -> void: s.request(peer, "trial", [h])
func inside_(s: Sim, peer: int, h: int) -> void: var at := Keeps.middle(s.terrain, Keeps.IDS[h]); s.players[peer].pos = Vector3(at.x, s.terrain.height(at.x, at.y), at.y)

func test_trial_asked() -> void:
	var s := keep_world_(); ok(s.parts.keep.awaits(1), "he sits there")
	for a: Array in [[], [4], [-1], [1.0], ["1"], [1, 1], [null]]: s.request(1, "trial", a); ok(war_(s).trial.is_empty(), "nonsense: %s" % [a])
	s.rep[1] = T.favour - 1.0; ask_(s, 1); ok(war_(s).trial.is_empty() and said[-1].begins_with("They agree as your ally"), "not below ally: %s" % said[-1]); s.rep[1] = T.favour
	war_(s).declare(1, "A"); s.rep[1] = T.favour; ask_(s, 1); ok(said[-1] == "You are at war with them", said[-1]); war_(s).over(1)
	s.raid = {house = 1}; ask_(s, 1); ok(war_(s).trial.is_empty(), "not while they raid"); s.raid = {}
	s.parts.flood.phase = 1; s.mods_changed(); ask_(s, 1); ok(war_(s).trial.is_empty(), "not in the flood"); s.parts.flood.phase = 0
	ask_(s, 1); ok(war_(s).tried(1) and war_(s).trial.left == T.time and said[-1].contains("agrees to a trial"), "an ally agrees: %s" % said[-1])
	s.rep[2] = T.favour; ask_(s, 2); ok(war_(s).tried(1) and said[-1].begins_with("One trial at a time"), said[-1])
	s = keep_world_(); s.parts.fealty.swear(3, "A"); s.rep[3] = 0.0; ask_(s, 3); ok(war_(s).tried(3), "a sworn house agrees, whatever it thinks")
func test_trial_crew() -> void:
	var s := keep_world_(2); ask_(s, 1); ok(war_(s).trial.is_empty() and s.parts.votes.of("trial1") != null, "the crew is asked first")
	for p in [1, 2]: s.request(p, "vote", ["trial1", 0])
	for i in int(Data.FEALTY.ask * 10) + 5: s.parts.votes.tick(0.1)
	ok(war_(s).tried(1), "agreed")
func test_trial_won() -> void:
	var s := keep_world_(); ask_(s, 1); inside_(s, 1, 1); var K: KeepRules = s.parts.keep; var k: KeepRules.Held = K._find(Keeps.IDS[1]); k.cap = KeepRules.FIGHTS
	var other: float = s.rep[3]; K.fallen(k.id, [1])
	ok(war_(s).trial.is_empty() and not war_(s).at_war(1) and not war_(s).league and s.rep[1] == T.favour + T.honour and s.rep[3] == other and s.parts.wrath.truce[1] == 0.0, "no war, no treachery, no truce: %s %s" % [s.rep, s.parts.wrath.truce])
	ok(Keeps.IDS[1] in K.felled() and s.parts.boons.wins(k.id) == 1, "he counts: %s" % [K.felled()])
	ok(Wrath.WHY.has("trial") and Data.OPINIONS.last.has("trial"), "the keys")
	K._decided(1, Vote.new(), k.id); ask_(s, 1); ok(war_(s).trial.is_empty(), "not a second time")
func test_trial_only_the_keep() -> void:
	var s := keep_world_(); ask_(s, 1); ok(war_(s).struck(1), "works and fortress stay under the old rule"); war_(s).second(); ok(war_(s).trial.is_empty(), "and treachery ends the trial")
func test_trial_ends() -> void:
	var s := keep_world_(); ask_(s, 1); var w := war_(s)
	for i in 10: w.second()
	ok(w.trial.left == T.time - 10.0, "time runs"); var p: Dictionary = s.players.duplicate(); s.players.clear(); w.second(); s.players.merge(p); ok(w.trial.left == T.time - 10.0, "not with nobody there")
	w.trial.left = 1.0; var k: KeepRules.Held = s.parts.keep._find(Keeps.IDS[1]); k.shut = true; w.second(); w.second(); ok(w.tried(1), "a fight that has begun is fought to its end")
	ok(w.trial.left == 120.0, "and the time stands still"); k.shut = false; for i in 120: w.second()
	ok(w.trial.is_empty() and said[-1].begins_with("The time for the trial"), said[-1])
	ask_(s, 1); inside_(s, 1, 1); w.second(); ok(w.tried(1), "inside and well"); s.players[1].dead = 5.0; w.second(); ok(w.trial.is_empty() and said[-1].begins_with("You were beaten"), said[-1])
func test_trial_save() -> void:
	var s := keep_world_(); ask_(s, 1); var w := war_(s); w.trial.left = 100.0; var d := w.keep().duplicate(true); ok(w.state().trial == [1, 120], "told in minutes: %s" % [w.state()])
	w.take(d); ok(w.trial == {house = 1, left = 100.0}, "kept: %s" % [w.trial])
	for x: Variant in [5, "x", {}, {house = 9, left = 5.0}, {house = "1", left = 5.0}, {house = 1, left = "x"}, {house = 1, left = -3.0}]: w.take({trial = x}); ok(w.trial.is_empty(), "nonsense: %s" % [x])
	w.take({at = [1], trial = {house = 1, left = 5.0}}); ok(w.trial.is_empty(), "no trial in a war")
