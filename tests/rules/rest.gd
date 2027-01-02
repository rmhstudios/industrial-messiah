extends "res://tests/rules_spec.gd"
## The seventh day and the games that are played on it.

## Every seventh day one question, to whoever is there, and only if the time is quiet.
func test_sabbath_question() -> void:
	for d in [6, 7, 8, 14]:
		var world := sim(); world.raid_t = 1e9; world.join(1, "A"); world.join(2, "B"); world.days = d - 1; world.clock = 0.2699; run(world, 3.0); ok((world.parts.votes.now() != null) == (d % 7 == 0), "day %d" % d)
	for q in [[[0, 1], false], [[0, -1], true], [[-1, -1], false], [[1, 1], false], [[0, 0], true], [[0], true], [[1], false]]:   # what each says: 0 yes, 1 no, -1 nothing
		var world := morning(q[0].size()); run(world, 3.0); ok(world.parts.votes.now().question == "The seventh day. Let the machines rest 5\u00a0minutes, and run 8% faster for a week?" and world.parts.votes.now().options == ["Yes", "No"] and world.parts.sabbath.phase == "ask", "asked"); say_(world, "sabbath", q[0]); run(world, 0.3)
		ok(world.resting() == (q[1] and not -1 in q[0]), "at once when all have spoken: %s" % [q]); run(world, 60.0); ok(world.resting() == q[1], "%s: %s" % [q[0], world.resting()]); if q[1]: continue
		run(world, 20.0); ok(not open_(world, "sabbath") and world.parts.sabbath.phase == "" and world.parts.sabbath.asked == 7, "answered once, not asked again that day"); world.days = 13; world.clock = 0.2699; run(world, 3.0); ok(open_(world, "sabbath"), "but on the next seventh")
	var s := morning(2); s.clock = 0.76; run(s, 3.0); ok(not open_(s, "sabbath"), "not after dusk"); s.clock = 0.6; run(s, 3.0); ok(open_(s, "sabbath"), "late is not too late")
	s = morning(2); s.start_raid(0); run(s, 5.0); ok(not open_(s, "sabbath"), "nobody asks during a raid"); s.end_raid(true); run(s, 2.0); ok(open_(s, "sabbath"), "but after it")
	s.start_raid(0); ok(not open_(s, "sabbath") and s.parts.sabbath.phase == "", "a raid takes the question back"); s.end_raid(true); run(s, 2.0); ok(open_(s, "sabbath"), "it comes again")
	var t := again_(s); ok(not t.resting() and t.parts.sabbath.phase == "", "it is not saved"); t.join(1, "A"); run(t, 3.0); ok(open_(t, "sabbath"), "a question that was open when the world was saved is asked again")
	s = morning(2); run(s, 3.0); say_(s, "sabbath", [0]); s.leave(1); ok(open_(s, "sabbath"), "one of them left"); s.leave(2); ok(not open_(s, "sabbath"), "both did"); run(s, 3.0); ok(s.parts.sabbath.asked == 0, "that is no answer"); s.join(3, "C"); run(s, 3.0); ok(open_(s, "sabbath") and s.parts.votes.now().voters == [3], "asked again when somebody comes")
	s.join(4, "D"); s.leave(3); run(s, 2.0); ok(open_(s, "sabbath") and s.parts.votes.now().voters == [4], "who came during the question is asked when all it was put to have left")
	s = morning(2); s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2], 20.0, func(_r, _v): pass); run(s, 3.0); ok(s.parts.votes.now().question == "?" and s.parts.sabbath.phase == "ask", "it waits for its turn"); run(s, 26.0); ok(s.parts.votes.now().question.begins_with("The seventh"), "and gets it")
## A works of fires, a harvester at work and every clock running. Nothing of it moves until the rest is over, then all of it goes on where it stood.
func test_rest() -> void:
	var heard := []; var s := morning(2, 7, heard); s.level = 8; var b := s.fac.add("smelter", Vector2i(10, 10), 0); s.fac.set_recipe(b, "plate"); b.inv = {ore_fe = 5000}; s.fac.add("belt3", Vector2i(12, 10), 0); s.fac.add("seller", Vector2i(13, 10), 0)
	var c := SpiceField.center(s.spice.seek(Data.erg_center(0), [])); var h := s.spawn("harvester", c); h.maxhp = 1e4; h.hp = 1e4; h.dig = true; h.driver = 9; var o := s.spawn("harvester", c + Vector2(30, 0)); o.maxhp = 1e4; o.hp = 1e4; o.auto = true; o.state = "seek"
	var big := s.spawn("harvester", c + Vector2(-40, 0), "behemoth"); big.maxhp = 1e4; big.hp = 1e4; big.auto = true; big.state = "seek"; big.quiet = 1e9; s.spawn("airlifter", s.home() + Vector2(0, 60)).state = "idle"
	var a: Sim.P = s.players[1]; a.pos = s.terrain.at(c + Vector2(0, 40)); a.moving = true; a.run = true; s.parts.fruit.curses = {thorns = 700.0}; s.parts.fruit.eaten = {fruitfulness = 1}; s.parts.scapegoat.goat = "B"; s.parts.scapegoat.time_left = 900.0; s.worm_cd = 1e9
	s.raid_t = 500.0; s.rogue_t = 500.0; s.storm_t = 200.0; s.contract_t = 100.0; s.contracts = [{house = 0, item = "plate", n = 5, pay = 5.0, left = 100.0, on = true}]; var horn := s.fac.add("thumper", Vector2i(c * 0.5) + Vector2i(8, 8), 0); horn.timer = 100.0; run(s, 3.0); ok(s.views.active_ids().size() >= 2 and h.t > 0.0, "all at work: %d" % s.views.active_ids().size())
	say_(s, "sabbath", [0, 0]); run(s, 0.2); ok(s.resting() and is_equal_approx(s.parts.sabbath.time_left, 299.8), "they rest: %.2f" % s.parts.sabbath.time_left); s.threat = 40.0; h.hopper = 50.0
	var clocks := func() -> Array: return [s.fac.made.get("plate", 0), h.hopper, o.hopper, o.pos, big.pos, big.hopper, s.raid_t, s.rogue_t, s.storm_t, s.contract_t, s.contracts[0].left, s.threat, horn.timer, s.parts.fruit.curses.thorns, s.parts.scapegoat.time_left, s.spice.extracted]
	var was: Array = clocks.call(); ok(s.mod("machines") == 1.03, "no curse acts, a gift does: %s" % s.mod("machines")); ok(s.views.slow_state().parts.sabbath == {rest = s.parts.sabbath.time_left}, "everybody knows")
	heard.clear(); s.request(1, "thump", [horn.id]); ok(horn.timer == was[12] and heard == [["toast", ["Not today. The serpents rest too", "info"], 1]], "no horn is sounded: %s" % [heard]); heard.clear()
	var quiet := true; for i in 298: run(s, 1.0); quiet = quiet and s.views.active_ids().is_empty() and s.raid.is_empty() and s.count_ents("worm") == 0
	ok(s.resting() and clocks.call() == was, "all as it was: %s, %s" % [was, clocks.call()]); ok(quiet, "nothing hums, nobody comes"); ok(h.t == 0.0, "no drum turns"); ok(told_(heard, "toast").is_empty(), "and nothing is said: %s" % [told_(heard, "toast")]); var p := Probe_.new(); s.add_part("probe", p); var finished := [0]; s.parts.sabbath.on_end.append(func(): finished[0] += 1)
	run(s, 2.0); ok(not s.resting() and str(p.told) == str([["rested", "", []]]) and finished == [1], "over: %s" % [p.told]); run(s, 20.0); var now: Array = clocks.call()
	for i in was.size(): ok(str(now[i]) != str(was[i]), "%d goes on" % i)
	ok(s.views.active_ids().size() >= 2 and is_equal_approx(s.mod("machines"), 0.75 * 1.03 * Data.SABBATH.bless), "thorns act again, and the blessing")
	# working on
	s = morning(2); s.request(1, "work_on", []); ok(not open_(s, "work_on"), "nobody rests"); s.parts.sabbath.begin(); s.add_part("probe", Probe_.new()); finished = [0]; s.parts.sabbath.on_end.append(func(): finished[0] += 1); run(s, 100.0); s.request(1, "work_on", []); s.request(2, "work_on", []); ok(s.parts.votes.now().question.begins_with("Work on, "), "asked"); say_(s, "work_on", [0, 1]); run(s, 0.3); ok(s.resting(), "one against one: they rest on"); run(s, 7.0); s.request(1, "work_on", []); say_(s, "work_on", [0]); run(s, 61.0); ok(s.resting() and not open_(s, "work_on"), "silence is no")
	run(s, 7.0); s.request(2, "work_on", []); say_(s, "work_on", [0, 0]); run(s, 0.3); ok(not s.resting() and not s.parts.sabbath.blessed() and s.parts.probe.told.is_empty() and finished == [1], "both want to: no blessing, nothing to tell"); run(s, 5.0); ok(s.parts.sabbath.phase == "" and not open_(s, "sabbath") and not s.views.slow_state().parts.has("sabbath"), "nor another question")
	s = morning(1); s.parts.sabbath.begin(); run(s, 280.0); s.request(1, "work_on", []); ok(open_(s, "work_on"), "20 s are enough to ask"); run(s, 21.0); ok(not open_(s, "work_on") and s.parts.sabbath.blessed(), "the end of the rest takes the question back"); s = morning(1); s.parts.sabbath.begin(); run(s, 286.0); s.request(1, "work_on", []); ok(not open_(s, "work_on"), "14 are not")
	# saved in the middle
	s = morning(1); s.parts.sabbath.begin(); run(s, 180.05); var t := again_(s); ok(t.resting() and absf(t.parts.sabbath.time_left - 120.0) < 0.11 and t.views.active_ids().is_empty(), "%.1f s left" % t.parts.sabbath.time_left); t.join(1, "A"); run(t, 119.0); ok(t.resting(), "it goes on"); run(t, 2.0); ok(not t.resting() and t.parts.sabbath.blessed() and t.parts.sabbath.till == 14, "to its end")
	for bad in [{}, {phase = 7, left = "x", asked = [], till = NAN}, {phase = "rest", left = NAN}, {phase = "rest", left = -5.0}, {phase = "rest", left = 9e9, till = 9999999, asked = 14}, {phase = "ask"}]: t.parts.sabbath.take(bad); ok(t.parts.sabbath.phase == ("rest" if bad.has("till") and bad.has("left") and bad.phase is String else "") and t.parts.sabbath.time_left <= 300.0 and t.parts.sabbath.till == 0 and t.parts.sabbath.asked == 0, "it bears %s" % [bad])
	ok(sim().parts.sabbath.keep() == {}, "nothing to keep")
## What is under way when the rest begins comes to its end first, and nothing is lost because of it.
func test_rest_under_way() -> void:
	var s := morning(1); var c := Data.erg_center(0); s.threat = -1e6; var h := s.spawn("harvester", c); h.maxhp = 1000.0; h.hp = 1000.0; h.auto = true; h.state = "dig"; h.target = c; s.parts.sabbath.begin(); var w := s.serpents.spawn_worm(c); var ran := false
	for i in 1500: s.tick(); ran = ran or h.state == "away"
	ok(ran and s.ents.has(h.id) and h.hp == 1000.0 and s.terrain.is_rock(h.pos.x, h.pos.y), "a harvester still runs from the serpent that was on its way: %s" % h.state); ok(not s.ents.has(w.id), "which goes home"); var at := h.pos; run(s, 20.0); ok(h.pos == at and s.resting(), "then it rests, too")
	s = morning(1); var g := s.spawn("harvester", c, "behemoth"); g.maxhp = 1000.0; g.hp = 1000.0; g.auto = true; g.state = "home"; g.hopper = 500.0; s.spawn("airlifter", s.home() + Vector2(0, 60)).state = "idle"; g.lift = 0.6; g.span = 20.0; g.from = c; g.to = s.air.yard(Data.GIANTS.behemoth); s.parts.sabbath.begin(); run(s, 20.0); ok(g.lift == 0.0 and g.pos.distance_to(g.to) < 1.0 and g.hopper == 500.0, "what hangs under the cherub is set down, and not unloaded")
	s = morning(1); var called := s.spawn("harvester", c, "leviathan"); called.maxhp = 1000.0; called.hp = 1000.0; s.spawn("airlifter", s.home() + Vector2(0, 60)).state = "idle"; called.call = 5.0; called.to = s.air.yard(Data.GIANTS.leviathan); s.parts.sabbath.begin(); run(s, 60.0); ok(called.call == 0.0 and called.lift == 0.0 and called.pos.distance_to(called.to) < 1.0, "a cherub that was called still comes")
	s = morning(1); var out := s.spawn("harvester", Vector2(30, 30)); out.state = "out"; out.to = Vector2(50, 30); s.parts.sabbath.begin(); run(s, 10.0); ok(out.state == "idle", "nothing stands in the gate of the ark for five minutes")
	# bells: theirs go home, and none is called
	s = morning(1); s.players[1].pos = s.terrain.at(c); s.players[1].moving = true; s.parts.bells.worn[1] = {by = "", t = 0.0, knelt = 0.0, stood = false}; s.parts.bells.call_ = 88.0; var bell := s.serpents.spawn_worm(c, false, true, "", "", 1); s.parts.sabbath.begin(); run(s, 10.0); ok(not s.ents.has(bell.id), "the serpent that bells called turns away"); run(s, 100.0); ok(s.count_ents("worm") == 0 and s.parts.bells.call_ == 88.0, "and bells call none")
	# a horn that is planted meanwhile
	var word := []; s = morning(1, 7, word); s.techs.thumpers = true; s.storage.plate = 90; s.storage.gear = 90; var field := Data.erg_center(0); s.players[1].pos = s.terrain.at(field); s.parts.sabbath.begin(); word.clear(); s.request(1, "build", ["thumper", Vector2i(field * 0.5), 0]); var by: Factory.B = s.fac.of("thumper")[0]
	ok(by.timer == 0.0 and told_(word, "toast") == [["toast", ["Not today. The serpents rest too", "info"], 1]], "it stays silent: %.0f, %s" % [by.timer, word]); s.parts.sabbath.finish(true); s.request(1, "build", ["thumper", Vector2i(field * 0.5) + Vector2i(6, 0), 0]); ok(s.fac.of("thumper")[1].timer == Data.DRUM_TIME, "on any other day it sounds")
	# a pit that is hungry says so once, and nobody is blamed for fires that rest
	var heard := []; s = morning(1, 7, heard); var pen := s.fac.add("worm_pen", Vector2i(12, 12), 0); s.fac.nat.set_mstate(pen.id, PackedFloat32Array([0, 0, 0, Data.PEN.warn + 0.5, 0])); s.parts.sabbath.begin(); heard.clear(); run(s, 30.0); ok(told_(heard, "toast").size() <= 1 and s.fac.all.has(pen.id), "%d warnings" % told_(heard, "toast").size())
	s = morning(1); s.parts.chronicles._cuts = [[s.time, "A", 20]]; s.parts.sabbath.begin(); run(s, 30.0); ok(not s.parts.chronicles._log.has(["starved", "A"]), "who took a stream away before is not blamed for the rest")
	# the last rank brings a raid and a serpent, so it waits
	s = morning(1); s.level = 14; s.spice.nat.extracted = s.spice.reserve; s.parts.offering._given = Data.offer(15, 0); s.parts.offering._for = 15; s.parts.sabbath.begin(); run(s, 5.0); ok(s.level == 14 and s.raid.is_empty(), "the last rank waits"); s.parts.sabbath.time_left = 1.0; run(s, 3.0); ok(s.level >= 15 and not s.raid.is_empty(), "until after it")
	s = morning(1); s.players[1].pos = s.terrain.at(c); s.parts.sabbath.begin(); run(s, 20.0); s.request(1, "build", ["belt1", Factory.tile(s.players[1].pos), 0]); s.clock = 0.99; s.parts.sabbath.time_left = 30.0; run(s, 31.0); ok(s.day() == 8 and s.parts.sabbath.till == 14 and s.parts.sabbath.next_day() == 14, "a rest that ends after midnight is blessed until the same day")
## For 300 seconds of rest: machines 8 % faster until first light of the next seventh day.
func test_blessing() -> void:
	var made := func(blessed: bool) -> int:
		var world := morning(1, 8); world.techs.erase("mk3"); for i in 5: var b := world.fac.add("smelter", Vector2i(10, 10 + i * 3), 0); world.fac.set_recipe(b, "plate"); b.inv = {ore_fe = 20000}; world.fac.add("belt3", Vector2i(12, 10 + i * 3), 0); world.fac.add("seller", Vector2i(13, 10 + i * 3), 0)
		if blessed: world.parts.sabbath.till = 14
		run(world, 1200.0); return world.fac.made.get("plate", 0)
	var plain: int = made.call(false); var more: int = made.call(true); ok(plain > 1000 and absf(float(more) / plain - Data.SABBATH.bless) < 0.01, "%d plates, blessed %d: %.3f" % [plain, more, float(more) / maxi(plain, 1)])
	var s := morning(1); s.parts.sabbath.begin(); run(s, 301.0); var sab: Sabbath = s.parts.sabbath; ok(sab.till == 14 and sab.blessed() and s.views.slow_state().parts.sabbath == {days = 7} and s.views.slow_state().mods == {machines = Data.SABBATH.bless}, "seven days: %s" % [s.views.slow_state().parts])
	var t := again_(s); ok(t.parts.sabbath.blessed() and t.parts.sabbath.asked == 7, "kept"); for d in range(8, 14): s.days = d - 1; s.clock = 0.5; run(s, 1.1); ok(s.mod("machines") == Data.SABBATH.bless and s.views.slow_state().parts.sabbath.days == 14 - d, "day %d" % d)
	s.days = 13; s.clock = 0.2; run(s, 1.1); ok(sab.blessed() and s.views.slow_state().parts.sabbath.days == 1 and sab.next_day() == 14, "until first light"); s.clock = 0.2699; run(s, 1.1); ok(not sab.blessed() and s.mod("machines") == 1.0 and open_(s, "sabbath"), "then it ends, and they are asked again"); say_(s, "sabbath", [1]); run(s, 1.0); ok(not s.views.slow_state().parts.has("sabbath") and sab.next_day() == 21, "no rest, no blessing")
func test_games() -> void:
	var s := morning(2); s.request(1, "game_call", ["race"]); ok(s.parts.games.phase == "", "only on the day of rest"); var heard := []; s = seventh(2, heard); var g: Games = s.parts.games; for bad in [[], [7], ["call"], ["x"]]: s.request(1, "game_call", bad); ok(g.phase == "", "no game: %s" % [bad])
	s.request(1, "game_call", ["race"]); ok(g.phase == "call" and g.who.keys() == [1] and heard[-1][0] == "game" and heard[-1][1][0].who == [[1, 0, false]] and heard[-1][1][0].id == "race", "called: %s" % [heard[-1]]); s.request(2, "game_call", ["derby"]); ok(g.game == "race" and g.who.size() == 1, "one at a time"); ok(g.hello(s.players[2]).game.left == 20.0, "whoever comes now knows")
	s.request(1, "game_leave", []); ok(g.phase == "" and heard[-1] == ["game", [{}], 0], "called off"); s.request(1, "game_leave", []); s.request(1, "game_join", []); ok(g.who.is_empty(), "nothing to join")
	for id in ["race", "derby", "hide"]:
		s = seventh(3); var at := places_(s); var e := s.spawn("harvester", Vector2(34, 40)); e.maxhp = 600.0; e.hp = 600.0; s.request(1, "enter", [e.id]); ok(s.players[1].vehicle == e.id, "at the wheel"); g = play(s, id, func(): s.seats.hold(s.players[3], -2, 0); s.seats.tick()); at[1] = g.who[1].back; at[3] = g.who[3].back
		ok(e.driver == 0 and Vector2(at[1].x, at[1].z).distance_to(e.pos) > 2.0 and at[3].distance_to(at[2]) < 2.5, id + ": out of everything they were in"); var price := s.count_ents("harvester"); ok(price == 1 and s.serpents.count() == 0 and s.serpents.noises().is_empty(), "%s: %d harvesters, %s" % [id, price, s.serpents.noises()])
		if id != "hide": ok(s.players[1].vehicle + s.players[1].worm == g.who[1].ent and s.ents[g.who[1].ent].driver == 1, "on what they were lent"); s.request(1, "exit" if id == "derby" else "dismount", []); ok(s.players[1].vehicle + s.players[1].worm == g.who[1].ent, "which they keep")
		else: s.request(1, "enter", [e.id]); ok(s.players[1].vehicle == 0, "nobody hides in a harvester")
		ok(s.to_save().harvesters.size() == 1 and again_(s).parts.games.phase == "" and again_(s).ents.size() == 1, id + ": not saved")
		var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; a.fair = false; b.fair = false; ok(s.may_prank(a, b), "they play, so it is fair"); s.rules.pranks = false; ok(not s.may_prank(a, b), "but not against the rule of the world"); s.rules.pranks = true; s.request(3, "game_leave", []); ok(not s.may_prank(a, s.players[3]) and g.who.size() == 2 and s.players[3].pos == at[3], "not with one who does not")
		s.request(1, "game_leave", []); over_(s, at, id + ", one left"); ok(g.wreaths == {B = 14} and s.views.slow_state().parts.games == {wreaths = ["B"]}, "%s: whoever stays wins: %s" % [id, g.wreaths]); ok(not s.may_prank(a, b), "and it is over with that")
		s = seventh(3); at = places_(s); g = play(s, id); s.leave(3); s.leave(1); over_(s, at, id + ", the others are gone"); ok(g.wreaths == {B = 14}, "%s: B wins" % id)
		s = seventh(2); at = places_(s); g = play(s, id); s.parts.sabbath.time_left = 0.05; if id == "race": s.request(2, "gate", [0, 5.0])
		if id == "race": s.ents[g.who[2].ent].pos = g._gates[0]; s.request(2, "gate", [0, 5.0])
		if id == "derby": s.ents[g.who[2].ent].pos = g.spot
		var lead: Array = g._hidden() if id == "hide" else [2]; s.tick(); over_(s, at, id + ", the rest is over"); ok(g.wreaths.keys() == lead.map(func(q): return "AB"[q - 1]) and g.wreaths.values() == [14], "%s: whoever leads wins: %s" % [id, g.wreaths])
		s = seventh(2); at = places_(s); g = play(s, id); s.players[1].hp = 0.0; s.harm.kill_player(s.players[1]); s.tick(); ok(g.phase == "" and g.wreaths == {B = 14} and s.players[2].pos.distance_to(at[2]) < 1.0, id + ": whoever falls is out of it")
	for id in ["race", "derby"]: s = seventh(1); var at := places_(s); g = play(s, id); s.request(1, "game_leave", []); over_(s, at, id + " alone, left"); ok(g.wreaths.is_empty(), "nobody won")
	# wreaths
	s = seventh(2); g = s.parts.games; g.wreaths["A"] = 14; g.best["A"] = 44.5; var t := again_(s); ok(t.parts.games.wreaths == {A = 14} and t.parts.games.best == {A = 44.5}, "kept"); for bad in [{wreaths = 7, best = []}, {wreaths = {A = "x", B = 900, C = -1}, best = {A = NAN, B = "x", C = -4.0}}]: t.parts.games.take(bad); ok(t.parts.games.wreaths.is_empty() and t.parts.games.best.is_empty(), "it bears %s" % [bad])
	s.parts.sabbath.finish(false); s.days = 13; s.clock = 0.2; run(s, 1.1); ok(g.wreaths.size() == 1, "still green"); s.clock = 0.2699; run(s, 1.1); ok(g.wreaths.is_empty(), "withered")
	# from the air and from the bottom of what is under way
	s = seventh(1); var w := s.spawn("thopter", Vector2(40, 60)); w.maxhp = 100.0; w.hp = 100.0; s.request(1, "enter", [w.id]); w.y = s.terrain.height(40, 60) + 80.0; s.players[1].pos = Vector3(40, w.y, 60); g = play(s, "race"); var back: Vector3 = g.who[1].back; ok(absf(back.y - s.terrain.height(back.x, back.z)) < 1.0, "back on the ground, not in the sky"); run(s, 30.0); ok(w.state == "idle" and w.y < s.terrain.height(w.pos.x, w.pos.y) + 2.0, "the wheel of eyes comes down by itself")
	s = seventh(2); s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); s.players[2].dead = 50.0; run(s, 3.1); ok(s.parts.games.phase == "" and s.players[1].pos.distance_to(s.terrain.at(Vector2(34, 30))) < 0.1, "one is no crew to hide from")
## Nobody waits for somebody who is not there, and nothing is called that the end of the rest would swallow.
## The contest of houses: two sides as even as they can be, a banner taken and brought counts, and nobody takes one from afar.
func contest_(count := 2) -> Sim:
	var s := seventh(count); play(s, "contest"); return s
func at_(s: Sim, peer: int, q: Vector2) -> void: s.players[peer].pos = s.terrain.at(q)
func test_contest() -> void:
	var s := morning(1, 7); s.trust = true; s.parts.sabbath.begin(); s.request(1, "game_call", ["contest"]); ok(s.parts.games.phase == "", "not alone")
	s = seventh(2); s.rules.blades = false; s.request(1, "game_call", ["contest"]); ok(s.parts.games.phase == "", "not without blades")
	s = contest_(5); var g: Games = s.parts.games; var a := g._side(0); var b := g._side(1); ok(absi(a.size() - b.size()) == 1 and a.size() + b.size() == 5 and g.houses[0] != g.houses[1], "dealt: %s %s, houses %s" % [a, b, g.houses])
	ok(absf(g.bases[0].distance_to(g.bases[1]) - Data.GAMES.contest.apart) < 0.1 and s.players.values().all(func(pilgrim): return pilgrim.p2().distance_to(g.bases[g.who[pilgrim.peer].score]) < 8.0), "everybody at home")
	var me: int = a[0]; var p: Sim.P = s.players[me]; ok(g.foes(p, s.players[b[0]]) and not g.foes(p, s.players[a[1]]), "the other side only")
	s.request(me, "flag_take", [0.0]); ok(g.bear == [0, 0], "too far from it")
	at_(s, me, g.bases[1]); s.request(me, "flag_take", [0.0]); ok(g.bear == [0, me], "taken"); at_(s, b[0], g.bases[0]); s.request(b[0], "flag_home", [0.0]); ok(g.points == [0, 0], "what one does not carry")
	s.request(me, "flag_home", [0.0]); ok(g.points == [0, 0], "not from over there"); at_(s, me, g.bases[0]); s.request(me, "flag_home", [0.0]); ok(g.points == [1, 0] and g.bear == [0, 0], "brought: %s" % [g.points])
	for i in 2: at_(s, me, g.bases[1]); s.request(me, "flag_take", [0.0]); at_(s, me, g.bases[0]); s.request(me, "flag_home", [0.0])
	ok(g.phase == "" and g.wreaths.size() == a.size(), "three win, and all of the side wear it: %s" % g.wreaths)
func test_contest_yield() -> void:
	var s := contest_(2); var g: Games = s.parts.games; var me: int = g._side(0)[0]; var enemy: int = g._side(1)[0]; var p: Sim.P = s.players[me]
	at_(s, me, g.bases[1]); s.request(me, "flag_take", [0.0]); g.yielded(s.players[enemy], p); ok(g.bear == [0, 0] and p.p2().distance_to(g.bases[0]) < 8.0, "the banner and the carrier go home: %s" % p.p2())
	at_(s, me, g.bases[1]); s.request(me, "flag_take", [0.0]); p.vehicle = 99; s.tick(); ok(g.bear == [0, 0], "not from a seat"); p.vehicle = 0
	var at: Vector3 = g.who[enemy].back; s.request(enemy, "game_leave", []); ok(g.phase == "" and g.wreaths.keys() == [p.name] and s.players[enemy].pos.distance_to(at) < 1.0, "a side left empty: the other wins: %s" % g.wreaths)
	s = contest_(2); g = s.parts.games; g.time_left = 0.05; s.tick(); ok(g.phase == "" and g.wreaths.is_empty() and g.bear == [0, 0] and g.points == [0, 0] and g.houses == [], "time over and even: nobody")
	s = contest_(4); g = s.parts.games; g.points = [1, 2]; var won := g._side(1).map(func(q): return s.players[q].name); g.time_left = 0.05; s.tick(); ok(g.wreaths.keys() == won, "most points: %s" % g.wreaths)
func test_games_call() -> void:
	var heard := []; var s := seventh(3, heard); var g: Games = s.parts.games; s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); run(s, 5.0); ok(g.phase == "call" and absf(g.time_left - 15.0) < 0.11, "one may still come: %.1f s" % g.time_left)
	s.leave(3); run(s, 0.2); ok(g.phase == "call" and g.time_left <= 3.0 and heard[-1][0] == "game" and heard[-1][1][0].left == 3.0, "all who are here are in it, and read that: %.1f s" % g.time_left); run(s, 3.0); ok(g.phase == "set", "so it begins")
	s = seventh(2); g = s.parts.games; s.request(1, "game_call", ["race"]); run(s, 18.5); s.request(2, "game_join", []); run(s, 1.6); ok(g.phase == "set", "never later than it was going to")
	for left in [20.0, 8.0, 20.5]: s = seventh(1); s.parts.sabbath.time_left = left; s.request(1, "game_call", ["race"]); ok((s.parts.games.phase == "call") == (left > 20.0), "%.1f s of rest left" % left)
	s = seventh(1); s.request(1, "work_on", []); ok(s.parts.votes.now().question == "Work on, and lose the 8% blessing?", s.parts.votes.now().question)
## What the host knows of a rider are places. A gate counts when it lies anywhere near the way between two of them, or where they may be since the last.
func test_race_way() -> void:
	var s := seventh(2); var g := play(s, "race"); var a: Sim.Ent = s.ents[g.who[1].ent]; var w: Dictionary = g.who[1]; var l := g._gates; var on := (l[1] - l[0]).normalized()
	a.pos = l[0] - on * 20.0; run(s, 0.1); run(s, 3.0); a.pos = l[0] + on * 43.0; run(s, 0.3); s.request(1, "gate", [0, 4.0]); ok(w.score == 1, "ridden through while the line was dead")
	a.pos = l[1] - (l[2] - l[1]).normalized() * 20.0; run(s, 0.1); run(s, 9.0); a.pos = l[2] + (l[3] - l[2]).normalized() * 50.0; run(s, 0.3); s.request(1, "gate", [1, 9.0]); s.request(1, "gate", [2, 14.0]); ok(w.score == 3, "two of them in one outage: %d" % w.score)
	run(s, 2.0); a.pos = Vector2.ZERO; run(s, 0.1); s.request(1, "gate", [3, 20.0]); ok(w.score == 3, "far from all of it is refused"); for i in 20: a.pos = l[2].lerp(l[3], i / 40.0); run(s, 0.1)
	s.request(1, "gate", [3, 20.0]); ok(w.score == 3, "nor half way"); s.request(1, "gate", [7, 20.0]); ok(w.score == 3, "nor the last one, where they began")
	# the first one is home while the line of another is dead before the last gate
	s = seventh(2); g = play(s, "race"); a = s.ents[g.who[1].ent]; var b: Sim.Ent = s.ents[g.who[2].ent]; for e: Sim.Ent in [a, b]: for i in 7: e.pos = l[i]; s.request(e.driver, "gate", [i, 5.0 + i])
	a.pos = l[7] - on * 30.0; run(s, 0.2); run(s, 1.5); b.pos = l[7]; s.request(2, "gate", [7, 14.0]); run(s, 1.5); ok(g.phase == "run", "it waits for whoever may have been there first"); a.pos = l[7] + on * 40.0; run(s, 1.5); ok(g.phase == "run", "and for what they say of it"); s.request(1, "gate", [7, 12.5]); run(s, 1.1); ok(g.phase == "" and g.wreaths.keys() == ["A"], "whoever was faster wins: %s" % [g.wreaths])
	s = seventh(2); g = play(s, "race"); a = s.ents[g.who[1].ent]; b = s.ents[g.who[2].ent]; for e: Sim.Ent in [a, b]: for i in 7: e.pos = l[i]; s.request(e.driver, "gate", [i, 5.0 + i])
	a.pos = l[7] - on * 30.0; run(s, 0.2); run(s, 1.5); b.pos = l[7]; s.request(2, "gate", [7, 14.0]); run(s, 11.2); ok(g.phase == "" and g.wreaths.keys() == ["B"], "but not for ever")
	# whoever stands still is heard all the same, and is where they are. Only silence leaves room for more
	for there in [true, false]:
		s = seventh(2); g = play(s, "race"); a = s.ents[g.who[1].ent]; b = s.ents[g.who[2].ent]; for i in 4: a.pos = l[i]; s.request(1, "gate", [i, 5.0 + i])
		for i in 7: b.pos = l[i]; s.request(2, "gate", [i, 5.0 + i])
		var ticks := func(count: int) -> void: for i in count: s.players[1].stamp += 0.1 if there else 0.0; s.tick()
		ticks.call(300); b.pos = l[7]; s.request(2, "gate", [7, 35.0]); ticks.call(12); ok((g.phase == "") == there, "A stands half way round and is %s: %s" % ["heard" if there else "silent", "over" if g.phase == "" else "it waits"]); ticks.call(100); ok(g.phase == "" and g.wreaths.keys() == ["B"], "B has won")
func test_race() -> void:
	for count in range(1, 6):
		var ter := Terrain.of(count); var list := Games.gates(ter); ok(list == Games.gates(ter) and list.size() == 8, "the same twice")
		for i in 8: var d := list[i].distance_to(list[(i + 1) % 8]); ok(not ter.is_rock(list[i].x, list[i].y) and d > 90.0 and d < 190.0, "world %d, gate %d: %.0f m to the next" % [count, i, d])
		# ridden by somebody who only ever looks at the next gate
		var p := list[7]; var yaw := 0.0; var gate_at := 0; var t := 0.0; var near := 1e9
		while gate_at < 8 and t < 150.0: var to := list[gate_at] - p; var v := SimWorms.steer_worm(ter, p, yaw, atan2(-to.x, -to.y), 0.05, false); p = Vector2(v.x, v.y); yaw = v.z; t += 0.05; gate_at += int(p.distance_to(list[gate_at]) < Data.GAMES.race.wide); if ter.is_rock(p.x, p.y): near = minf(near, p.length())
		ok(gate_at == 8 and near > 141.0, "world %d is ridden in %.1f s, rock at %.0f" % [count, t, near])
	var s := seventh(2); var at := places_(s); var g := play(s, "race"); var a: Sim.Ent = s.ents[g.who[1].ent]; var b: Sim.Ent = s.ents[g.who[2].ent]; ok(a.pos.distance_to(b.pos) > 8.9 and a.pos.distance_to(g._gates[7]) < 60.0 and not s.terrain.is_rock(a.pos.x, a.pos.y) and a.sub == "young" and a.state == "ride", "side by side")
	var go := func(e: Sim.Ent, i: int, t: float): e.pos = g._gates[i]; s.request(e.driver, "gate", [i, t])
	s.request(1, "gate", [0, 5.0]); ok(g.who[1].score == 0, "too far away"); go.call(a, 1, 5.0); ok(g.who[1].score == 0, "out of order"); go.call(a, 0, NAN); s.request(1, "gate", ["x", {}]); s.request(1, "gate", []); ok(g.who[1].score == 0, "nonsense"); go.call(a, 0, 5.0); s.request(1, "gate", [0, 6.0]); ok(g.who[1].score == 1 and g.who[1].t == 5.0, "once")
	for i in range(1, 8): go.call(a, i, 6.0 + i)
	for i in 7: go.call(b, i, 5.5 + i)
	run(s, 0.5); ok(g.phase == "run", "it waits for the line of the other"); go.call(b, 7, 12.8); run(s, 0.6); over_(s, at, "race"); ok(g.wreaths.keys() == ["B"] and g.best == {A = 13.0, B = 12.8}, "B was faster: %s, %s" % [g.wreaths, g.best])
	var heard := []; s = seventh(1, heard); g = s.parts.games; for q in [[30.0, true, 30.0], [31.0, false, 30.0], [29.0, true, 29.0]]:
		s.parts.sabbath.time_left = 300.0; g.wreaths.clear(); s.add_part("probe", Probe_.new()); play(s, "race"); for i in 8: s.ents[g.who[1].ent].pos = g._gates[i]; s.request(1, "gate", [i, q[0] - 7.0 + i])
		run(s, 1.1); ok(g.phase == "" and g.wreaths.has("A") == q[1] and g.best.A == q[2], "alone in %.0f s: %s, best %.0f" % [q[0], g.wreaths, g.best.A]); ok(told_(heard, "game_end")[-1][1] == (["race", ["A"], q[0]] if q[1] else ["race", [], 0.0]), "told"); ok(s.parts.probe.told.has(["game", "A", ["race"]]) == q[1], "to all parts")
	s = seventh(2); g = play(s, "race"); s.ents[g.who[2].ent].pos = g._gates[0] * 1.02; run(s, 150.1); ok(g.phase == "" and g.wreaths.keys() == ["B"], "time over: the nearest to the next gate")
	s = seventh(8); g = play(s, "race"); var l := s.ents.values(); ok(l.all(func(e): return not s.terrain.is_rock(e.pos.x, e.pos.y) and l.all(func(o): return o == e or o.pos.distance_to(e.pos) > 8.9)), "room for eight")
## Remembers who won, for nobody is told which of those that drive by themselves it was.
class Derby_ extends Games:
	var last := 0
	func _lead() -> Array: var l := _ring(); l.sort_custom(func(a, b): return a.pos.distance_to(spot) < b.pos.distance_to(spot)); last = l[0].id; return super()
func test_derby() -> void:
	ok(Games.ring(0.0) == 45.0 and Games.ring(90.0) == 15.0 and Games.ring(200.0) == 15.0 and Games.ring(45.0) == 30.0, "the ring"); var hit := Games.bump(Vector2(5.6, 0), Vector2.ZERO, Vector2.ZERO, Vector2(9, 0), 1.0, 1.0); ok(hit.is_equal_approx(Vector2(5.85, 0)), "hit at 9 m/s: %s" % hit); hit = Games.bump(Vector2(5.6, 0), Vector2.ZERO, Vector2.ZERO, Vector2(9, 0), 1.0, 1.6); ok(is_equal_approx(hit.x, 7.2), "by a braced one: %s" % hit); ok(Games.bump(Vector2(5.6, 0), Vector2.ZERO, Vector2(9, 0), Vector2.ZERO, 1.0, 1.0).length() < 0.01 and is_equal_approx(Games.bump(Vector2(5.1, 0), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 1.0, 1.0).x, 1.0) and Games.bump(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 1.0, 1.0).is_finite(), "nothing when they part, a little when they overlap")
	var won := {}; var long := 0.0; var s: Sim; var g: Games; var heard := []
	for count in 20:
		heard = []; s = seventh(1, heard); s.rng.seed = count * 7919 + 1; var d := Derby_.new(); s.add_part("games", d); g = play(s, "derby"); var ids: Array = g._marks.keys(); ok(ids.size() == 4 and g._ring().all(func(e): return absf(e.pos.distance_to(g.spot) - 31.5) < 3.0), "four stand in the ring"); s.request(1, "derby_out", []); s.tick(); ok(g.who[1].out and s.players[1].vehicle == 0 and absf(s.players[1].p2().distance_to(g.spot) - 51.0) < 6.0 and g._marks.size() == 3, "out, and beside the ring")
		var t := 0.0; while g.phase == "run" and t < 151.0: s.tick(); t += 0.1
		ok(t < 150.1 and g.phase == "" and g.wreaths.is_empty() and told_(heard, "toast")[-1][1][0] == "Nobody won the derby", "one of them won after %.1f s" % t); long = maxf(long, t); var k := ids.find(d.last); won[k] = won.get(k, 0) + 1
	ok(won.values().max() <= 14, "anybody's game: %s, the longest took %.0f s" % [won, long])
	s = seventh(2); var at := places_(s); g = play(s, "derby"); var a: Sim.Ent = s.ents[g.who[1].ent]; var b: Sim.Ent = s.ents[g.who[2].ent]; a.dig = true; run(s, 0.1); ok(s.views.ent_snapshot().filter(func(r): return r[0] == a.id)[0][12], "everybody sees who braces"); var w := s.spawn("worm", a.pos); s.jaws.bite(w); s.ents.erase(w.id); ok(a.hp == a.maxhp and s.ents.has(a.id), "no serpent harms what is lent")
	b.pos = g.spot + Vector2(0, 47.0); run(s, 1.0); ok(g.phase == "run", "a little over the line is for their own machine to say"); b.pos = g.spot + Vector2(0, 50.5); s.tick(); over_(s, at, "derby"); ok(g.wreaths.keys() == ["A"], "the last one in it wins")
	s = seventh(2); g = play(s, "derby"); s.ents[g.who[2].ent].pos = g.spot + Vector2(3, 0); s.ents[g.who[1].ent].pos = g.spot + Vector2(0, 14); run(s, 150.1); ok(g.phase == "" and g.wreaths.keys() == ["B"], "time over: the nearest to the middle")
	s = seventh(3); g = play(s, "derby"); for q in [1, 2]: s.ents[g.who[q].ent].pos = g.spot + Vector2(60 + q, 0)
	s.tick(); ok(g.wreaths.keys() == ["C"], "two at once"); s = seventh(2); g = play(s, "derby"); for q in [1, 2]: s.ents[g.who[q].ent].pos = g.spot + Vector2(60 + q, 0)
	s.tick(); ok(g.wreaths.keys() == ["A"], "all at once: whoever was nearer"); s = seventh(4); g = play(s, "derby"); for q in [1, 2]: s.request(q, "derby_out", [])
	s.tick(); s.request(3, "game_leave", []); s.request(4, "game_leave", []); s.tick(); ok(g.phase == "", "nobody watches an empty ring"); ok(g._field() == Data.erg_center(0), "in the First Meadow"); for i in 3: s.fac.add("derrick", Factory.tile(s.terrain.at(Data.erg_center(0))) + Vector2i(i * 3, 0), 0)
	ok(g._field() != Data.erg_center(0) and g._field() in Array(s.terrain.deeps), "or where nothing stands")
func test_hide() -> void:
	var heard := []; var s := seventh(1, heard); s.request(1, "game_call", ["hide"]); ok(s.parts.games.phase == "" and told_(heard, "toast")[-1][1][0] == "This game needs two players", "not alone")
	s = seventh(3); var at := places_(s); s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); s.request(3, "game_join", []); run(s, 3.1); var g: Games = s.parts.games; ok(g.phase == "set" and absf(g.time_left - 25.0) < 0.11 and g.seeker.size() == 1 and s.players.values().all(func(pilgrim): return pilgrim.p2().distance_to(s.home()) < 14.0), "they begin at home")
	var it: int = g.seeker[0]; var l: Array = [1, 2, 3].filter(func(q): return q != it); var close := func(q: int, d: float): s.players[q].pos = s.players[it].pos + Vector3(d, 0, 0)
	for q in l: close.call(q, 2.0)
	s.request(it, "found", [l[0]]); ok(g.seeker.size() == 1, "not while they still count"); run(s, 25.1); ok(g.phase == "run", "they come"); s.request(l[1], "found", [l[0]]); ok(g.seeker.size() == 1, "a hider finds nobody"); close.call(l[0], 9.0); s.request(it, "found", [l[0]]); s.request(it, "found", ["x"]); s.request(it, "found", [99]); s.request(it, "found", [it]); s.request(it, "found", [l[0], NAN]); s.request(it, "found", [l[0], -5.0]); ok(g.seeker.size() == 1, "nor from 9 m"); close.call(l[0], 7.0); s.request(it, "found", [l[0]]); ok(g.seeker == [it, l[0]], "found, and seeks too")
	s.request(l[0], "found", [l[1]]); s.tick(); over_(s, at, "hide"); ok(g.wreaths.keys() == ["ABC"[it - 1]], "all found: whoever sought first wins")
	s = seventh(3); g = play(s, "hide"); it = g.seeker[0]; var far: int = [1, 2, 3].filter(func(q): return q != it)[0]; s.players[far].pos = s.players[it].pos + Vector3(30, 0, 0); s.request(it, "found", [far, 1.0]); ok(g.seeker.size() == 1, "nobody runs 30 m in a second"); s.request(it, "found", [far, 3.0]); ok(far in g.seeker, "in three they do, each their way")
	s = seventh(3); at = places_(s); g = play(s, "hide"); it = g.seeker[0]; run(s, 180.1); over_(s, at, "hide, time over"); ok(g.wreaths.size() == 2 and not g.wreaths.has("ABC"[it - 1]), "both who still hide wear one: %s" % [g.wreaths])
	heard = []; s = seventh(3, heard); g = play(s, "hide"); it = g.seeker[0]; var p: Sim.P = s.players[[1, 2, 3].filter(func(q): return q != it)[0]]; p.pos = s.terrain.at(s.home() + Vector2(61, 0)); run(s, 4.0); ok(g.seeker.size() == 1, "4 s outside"); p.pos = s.terrain.at(s.home() + Vector2(59, 0)); run(s, 1.0); p.pos = s.terrain.at(s.home() + Vector2(61, 0)); run(s, 4.8); ok(g.seeker.size() == 1, "back in between"); run(s, 0.5); ok(g.seeker == [it, p.peer] and told_(heard, "toast")[-1][1][0] == p.name + " went too far away", "5 s are too long: %s" % [[g.seeker, told_(heard, "toast").back()]])
	s = seventh(3); at = places_(s); g = play(s, "hide"); s.parts.carry.gone[1] = s.time + 1.0; s.request(2, "game_leave", []); s.request(3, "game_leave", []); run(s, 4.0); over_(s, at, "sold while it ended")
	s = seventh(3); g = play(s, "hide"); it = g.seeker[0]; s.request(it, "game_leave", []); ok(g.phase == "run" and g.seeker.size() == 1 and g.seeker[0] != it, "somebody must seek")
func test_shove() -> void:
	var ter := Terrain.of(1); var c := Data.erg_center(0); var far := []
	for loose: float in [0.8, 0.0]:
		var r := NativeRide.new(); r.setup(ter.nat); r.take(c, 0.0, 0.0); r.shove(Vector2(5.85, 0.0), loose); var a := PackedFloat32Array(); for i in 120: a = r.crawl(0.0, 0.0, 9.5, true, 5.0, 1.0 / 60.0)
		far.append(Vector2(a[0], a[1]).distance_to(c))
	ok(far[0] > 2.5 and far[0] < 4.0 and far[1] < 1.5, "shoved %.1f m, with its tracks firm %.1f m" % far)
func test_keep_out() -> void:
	var s := sim(); s.fac.keep_out = [[Vector2(41, 41), 7.0]]; ok(s.fac.kept(Vector2(47.9, 41)) and not s.fac.kept(Vector2(48.1, 41)) and not s.fac.kept(Vector2(41, 33.9)), "a square of 14 m")
	for q in [[Vector2i(20, 20), true], [Vector2i(23, 20), true], [Vector2i(24, 20), false]]: for k in ["crate", "floor"]: var no := s.fac.can_place(k, q[0]); ok((no == "Nothing may stand by the tree") == q[1] and (q[1] or no == ""), "%s on %s: %s" % [k, q[0], no])
	ok(s.fac.can_place("room", Vector2i(21, 20)) != "", "no room either"); ok(not s.fac.kept(s.vehicles.apron(Vector2(41, 41))), "nothing is delivered there"); ok(s.air.fits(Vector2(60, 60), 0.0, Data.THOPTER.merged({half = Vector2(3, 3)})) and not s.air.fits(Vector2(44, 44), 0.0, Data.THOPTER.merged({half = Vector2(3, 3)})), "nor does a giant come down on it")
