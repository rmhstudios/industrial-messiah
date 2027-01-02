extends "res://tests/rules_spec.gd"
## Questions to the crew, disasters and who bears them.

func test_vote() -> void:
	var v := Vote.open("Q", ["A", "B", "Nobody"], [1, 2, 3], 30.0, 2); ok(v.cast(1, 0) and v.cast(2, 0), "cast"); ok(not v.cast(9, 0) and not v.cast(1, 3) and not v.cast(1, -1), "strangers and wrong options")
	ok(v.result() == 0, "two against one silent"); v.cast(2, 1); ok(v.result() == -1, "1 1 1 is a tie"); ok(not v.tick(29.0) and v.tick(1.1) and not v.tick(1.0), "closes once"); ok(not v.cast(1, 1), "closed")
	v = Vote.open("Q", ["Yes", "No"], [1, 2, 3], 60.0); ok(v.result() == -1, "silence decides nothing"); v.cast(1, 0); ok(v.result() == 0, "one yes, two silent"); v.leave(1); ok(v.result() == -1, "a leaver takes the voice along")
	v.cast(2, 0); v.cast(3, 1); ok(v.tick(0.1) and v.result() == -1, "all have spoken: closes early, a tie")
	v = Vote.open("Q", ["Yes", "No"], [1], 60.0); v.cast(1, 1); ok(v.tick(0.1) and v.result() == 1, "one alone"); v = Vote.open("Q", ["A", "B"], [1, 2], 9.0); v.cast(1, 0); v.void_option(0); ok(v.result() == -1, "a void option cannot win")
	v = Vote.open("Q", ["A", "B", "Nobody"], [3, 1, 2], 9.0, 2); v.names = {1: "Ada", 2: "Bo", 3: "Cy"}; v.cast(1, 0); v.cast(2, 0); v.cast(3, 1); v.void_option(0); ok(v.result() == 2, "voices for what is void are silent ones"); ok(v.who() == [["Cy", 1], ["Ada", 2], ["Bo", 2]], "who said what, in the order of the voters: %s" % [v.who()])
	ok(not v.tick(0.1) and not v.cast(1, 0) and v.cast(1, 1), "whoever stood for it may choose again, but not that"); v.leave(3); ok(v.who() == [["Ada", 1], ["Bo", 2]], "a leaver is not told"); v.leave(9); v.leave(1); v.leave(2); ok(v.tick(0.1) and v.result() == -1, "nobody left to ask")
## Several features ask, one after another, and every player hears only what is theirs.
func test_votes_part() -> void:
	var s := sim(); var heard := []; var over := []; s.emit = func(m, d, to = 0): if m.begins_with("vote"): heard.append([m, d, to])
	s.join(1, "Ada"); s.join(2, "Bo"); var t: Votes = s.parts.votes; var done := func(r: int, v: Vote) -> void: over.append([r, v.question])
	ok(t.now() == null, "nothing is asked"); ok(t.ask("a", "First?", ["X", "Y"], [1, 2], 30.0, done), "asked"); ok(not t.ask("a", "Again?", ["X", "Y"], [1, 2], 30.0, done), "not twice")
	ok(heard == [["vote", ["a", "First?", ["X", "Y"], 30.0, true], 1], ["vote", ["a", "First?", ["X", "Y"], 30.0, true], 2]], "each hears it: %s" % [heard]); heard.clear()
	ok(t.ask("b", "Second?", ["X", "Y", "Nobody"], [1, 2], 20.0, done, 2) and not t.ask("b", "Again?", ["X", "Y"], [1, 2], 20.0, done) and heard.is_empty(), "the next one waits")
	ok(not t.ask("c", "?", ["X"], [1], 9.0, done) and not t.ask("c", "?", range(10).map(str), [1], 9.0, done), "one key per option, and a choice")
	s.join(3, "Cy"); s.request(3, "vote", ["a", 0]); s.request(1, "vote", ["a", "x"]); s.request(1, "vote", []); s.request(1, "vote", ["b", 0]); s.request(1, "vote", [5, 0]); s.request(1, "vote", ["a", 7]); ok(t.now().question == "First?" and t.now().said.is_empty() and heard.is_empty(), "a newcomer and nonsense change nothing")
	s.request(1, "vote", ["a", 1]); run(s, 1.0); ok(over.is_empty() and heard.is_empty(), "one is missing"); s.leave(2); s.tick()
	ok(over == [[1, "First?"]], "the last one who had not spoken left: %s" % [over]); ok(heard == [["vote_end", ["a", 1, [["Ada", 1]]], 0]] and t.now() == null, "everybody may read who said what: %s" % [heard]); ok(not t.ask("b", "Again?", ["X", "Y"], [1], 9.0, done), "the next one waits as before"); run(s, Data.VOTE_SHOWN - 0.3); ok(heard.size() == 1, "for six seconds"); run(s, 0.6); ok(heard == [["vote_end", ["a", 1, [["Ada", 1]]], 0], ["vote", ["b", "Second?", ["X", "Y", "Nobody"], 20.0, true], 1], ["vote", ["b", "Second?", ["X", "Y", "Nobody"], 20.0, false], 3]], "then the next is asked, with its whole time, and the newcomer only watches: %s" % [heard])
	heard.clear(); over.clear(); t.ask("c", "Third?", ["X", "Y"], [1, 3], 9.0, done); t.drop("c"); t.ask("d", "Fourth?", ["X", "Y"], [1, 3], 9.0, done); ok(heard.is_empty(), "dropped before anybody heard of it"); t.drop("b")
	ok(over.is_empty() and heard.size() == 3 and heard[0] == ["vote_end", ["b", -2, []], 0] and heard[1][1][0] == "d", "dropped, and nobody is told a result: %s" % [heard]); heard.clear(); t.drop("z"); ok(heard.is_empty() and t.now().question == "Fourth?", "no such question")
	run(s, 9.2); ok(over == [[-1, "Fourth?"]] and t.now() == null, "nobody spoke"); ok(heard == [["vote_end", ["d", -1, [["Ada", -1], ["Cy", -1]]], 0]], "names, no peers: %s" % [heard])
	heard.clear(); ok(t.ask("g", "Seventh?", ["X", "Y"], [1], 9.0, done) and heard.is_empty(), "nor does a new one wipe a result away"); t.drop("g"); run(s, Data.VOTE_SHOWN + 0.3); ok(heard.is_empty() and t.now() == null, "dropped while it waited"); t.ask("h", "Eighth?", ["X", "Y"], [1], 9.0, done); ok(heard.size() == 2, "after that it is asked at once"); t.drop("h")
	over.clear(); var again := func(_r: int, _v: Vote) -> void: over.append(t.ask("e", "Once more?", ["X", "Y"], [1], 9.0, done))
	t.ask("e", "Fifth?", ["X", "Y"], [1], 9.0, again); t.ask("f", "Sixth?", ["X", "Y"], [1], 9.0, done); s.request(1, "vote", ["e", 0]); run(s, Data.VOTE_SHOWN + 0.3); ok(over == [true] and t.now().question == "Sixth?", "who asks again at the end stands in line behind the others")
	ok(not s.to_save().parts.has("votes") and not s.views.slow_state().parts.has("votes"), "nothing of it is kept")
## Evil has come over the crew, and somebody is to bear it: one question, to whoever takes part in pranks, and never two at once.
func test_disaster() -> void:
	var asked := []; var over := []; var fresh := func(names: Array) -> Sim:
		var world := sim(); world.raid_t = 1e9; asked.clear(); over.clear(); world.emit = func(m, d, to = 0): (asked if m == "vote" else over if m == "vote_end" else []).append([d, to] if m == "vote" else d)
		for i in names.size(): world.join(i + 1, names[i])
		return world
	var s: Sim = fresh.call(["A", "B"]); var g: Scapegoat = s.parts.scapegoat; s.happen("raid_lost"); ok(asked == [[["goat", Data.GOAT.ask, ["A", "B", "Nobody"], 30.0, true], 1], [["goat", Data.GOAT.ask, ["A", "B", "Nobody"], 30.0, true], 2]], "a raid lost: %s" % [asked]); ok(s.parts.votes.now().silent == 2, "silence is for nobody")
	run(s, 1.0); s.happen("giant_lost", "", ["behemoth"]); for i in 9: s.happen("lost", "", ["wall"])
	run(s, 1.0); ok(asked.size() == 2 and s.parts.votes._line.size() == 1, "one question at a time"); run(s, 29.0); ok(over.size() == 1 and over[0][1] == 2 and g.goat == "" and g.state().is_empty() and g.keep().size() == 1 and g.keep().has("rest"), "silent: nobody bears it, only the pause is kept: %s %s" % [over, g.keep()]); run(s, 7.0); ok(asked.size() == 2, "nor is it asked again for what fell meanwhile")
	s = fresh.call(["A", "B"]); for i in 7: s.happen("lost", "", ["wall"])
	run(s, 1.0); ok(asked.is_empty(), "seven are no disaster"); s.happen("lost", "", ["wall"]); ok(asked.size() == 2, "the eighth is"); s = fresh.call(["A", "B"])
	for i in 8: s.happen("lost", "", ["wall"]); s.time += 121.0 / 7.0
	ok(asked.is_empty(), "spread over two minutes and a second they are none"); s = fresh.call(["A", "B"]); for i in 8: s.happen("lost", "", ["wall"]); s.time += 119.0 / 7.0
	ok(asked.size() == 2, "a little faster they are"); s = fresh.call(["A", "B"]); s.happen("giant_lost", "", ["leviathan"]); ok(asked.size() == 2, "a giant lost is")
	s = fresh.call(["A", "B"]); for i in 20: s.happen("lost", "", ["wall"])
	s.happen("giant_lost", "", ["leviathan"]); s.happen("raid_lost"); ok(asked.size() == 2 and s.parts.votes._line.size() == 1, "all of it at once is one"); s.start_raid(0); s._end_raid(false); ok(asked.size() == 2, "and so with a real one")
	s = fresh.call(["A"]); s.happen("raid_lost"); ok(asked.is_empty(), "alone there is nobody to blame"); s = fresh.call(["A", "B"]); s.request(1, "rule", ["pranks", false]); s.happen("raid_lost"); ok(asked.is_empty(), "the host does not want it")
	s = fresh.call(["A", "B"]); s.request(2, "fair", [false]); s.happen("raid_lost"); ok(asked.is_empty(), "one alone takes part"); s.join(3, "C"); s.happen("raid_lost"); ok(asked.map(func(q): return [q[0][2], q[0][4], q[1]]) == [[["A", "C", "Nobody"], true, 1], [["A", "C", "Nobody"], false, 2], [["A", "C", "Nobody"], true, 3]], "who opted out is neither asked nor named: %s" % [asked])
	s = fresh.call(["A", "B"]); s.happen("raid_lost"); s.request(1, "rule", ["pranks", false]); run(s, 0.2); ok(over == [["goat", -2, []]] and s.parts.votes.now() == null, "forbidden meanwhile: taken back"); s.request(1, "rule", ["pranks", true]); s.happen("raid_lost"); ok(asked.size() == 4, "and asked again another time")
	s = fresh.call(["A", "B"]); s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2], 5.0, func(_r, _v): pass); s.happen("raid_lost"); s.request(1, "rule", ["pranks", false]); run(s, 0.2); ok(s.parts.votes._line.size() == 1 and over.is_empty(), "also while it stands in line, and nobody hears of it")
	s = fresh.call(["A", "B"]); s.happen("raid_lost"); s.leave(2); run(s, 0.2); ok(over == [["goat", -2, []]], "one is left: no question"); s = fresh.call(range(9).map(str)); s.happen("raid_lost"); ok(asked.is_empty(), "more than the plate can show"); s.happen("raid_lost"); run(s, 0.2); ok(s.parts.scapegoat.goat == "", "and nothing hangs")
## No question while a raid is on, one after it at the most, and outside raids a pause between two.
func test_blame() -> void:
	var log_ := []; var fresh := func(raid: bool) -> Sim:
		var world := sim(); world.raid_t = 1e9; world.storm_t = 1e9; log_.clear(); world.emit = func(m, d, to = 0): if m == "vote" and to == 1 or m == "vote_end": log_.append([m, world.time, d])
		world.join(1, "A"); world.join(2, "B"); if raid: world.start_raid(0); world.raid.t = 1e9
		return world
	var asked := func() -> int: return log_.filter(func(q): return q[0] == "vote").size()
	var lose := func(world: Sim, count: int, every := 0.0) -> void: for i in count: world.happen("lost", "", ["wall"]); if every > 0.0: run(world, every)
	var after := func(world: Sim, voices: Array, sec: float) -> void:   # votes on whatever is asked
		var count: int = asked.call(); for i in voices.size(): world.request(i + 1, "vote", ["goat", voices[i]])
		for i in int(sec): run(world, 1.0); if asked.call() > count: count = asked.call(); for k in voices.size(): world.request(k + 1, "vote", ["goat", voices[k]])
	for q in [["a tie", [1, 0], ""], ["silence", [], ""], ["agreement", [0, 0], "A"]]:
		for won: bool in [false, true]:
			var world: Sim = fresh.call(true); lose.call(world, 40, 4.0); ok(asked.call() == 0, "nothing while they fight: %d" % asked.call()); var end := world.time; world._end_raid(won); ok(asked.call() == 1 and log_[0][1] >= end, "%s, won %s: asked when it is over" % [q[0], won])
			after.call(world, q[1], 200.0); ok(asked.call() == 1 and world.parts.scapegoat.goat == q[2], "and once: %d, %s" % [asked.call(), world.parts.scapegoat.goat])
	for count in [7, 8]: var world: Sim = fresh.call(true); lose.call(world, count, 1.0); world._end_raid(true); run(world, 1.0); ok(asked.call() == int(count == 8), "won, %d lost: %d" % [count, asked.call()])
	var s: Sim = fresh.call(true); lose.call(s, 8, 18.0); s._end_raid(true); run(s, 1.0); ok(asked.call() == 0, "won, eight lost one by one"); s = fresh.call(false); lose.call(s, 5); s.start_raid(0); lose.call(s, 5); s._end_raid(true); lose.call(s, 5); run(s, 1.0); ok(asked.call() == 0, "what fell before and after is not the raid's")
	s = fresh.call(true); s.happen("giant_lost", "", ["leviathan"]); run(s, 1.0); ok(asked.call() == 0, "a giant lost in it waits, too"); s._end_raid(true); ok(asked.call() == 1, "and is asked about")
	s = fresh.call(true); s._end_raid(false); ok(asked.call() == 1, "lost without a wall broken"); s = fresh.call(false); s.happen("giant_lost", "", ["leviathan"]); after.call(s, [0, 0], 5.0); s.start_raid(0); s.raid.t = 1e9; lose.call(s, 20); s._end_raid(false); run(s, 320.0); ok(asked.call() == 1 and s.parts.scapegoat.goat == "", "a goat bore it: nobody is asked")
	# one that is open when the raid begins
	s = fresh.call(false); lose.call(s, 8); s.start_raid(0); s.raid.t = 1e9; run(s, 10.0); ok(asked.call() == 1 and s.parts.votes.now() != null, "goes on"); lose.call(s, 9); s._end_raid(false); run(s, 60.0); ok(asked.call() == 1, "and stands for that raid")
	s = fresh.call(false); s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2], 5.0, func(_r, _v): pass); lose.call(s, 8); log_.clear(); s.start_raid(0); s.raid.t = 1e9; run(s, 30.0); ok(asked.call() == 0, "one that stands in line when a raid begins waits for its end"); run(s, 300.0); s._end_raid(true); ok(asked.call() == 1, "and is asked then")
	# outside raids
	for voices in [[], [1, 0], [2, 2]]:
		s = fresh.call(false); lose.call(s, 8); after.call(s, voices, 35.0); var closed: float = log_[-1][1]; ok(log_[-1][0] == "vote_end" and asked.call() == 1, "asked and answered"); lose.call(s, 60, 4.0); ok(asked.call() == 1, "peace for a while: %d" % asked.call()); s.happen("giant_lost", "", ["behemoth"]); ok(asked.call() == 1, "from everything")
		run(s, closed + Data.GOAT.rest + 125.0 - s.time); lose.call(s, 7); ok(asked.call() == 1, "what fell long ago does not count"); lose.call(s, 1); ok(asked.call() == 2, "then again: %d" % asked.call())
	s = fresh.call(false); lose.call(s, 8); run(s, 40.0); s.start_raid(0); s._end_raid(false); ok(asked.call() == 2, "a raid lost is asked about whatever was before")
	s = fresh.call(false); lose.call(s, 8); run(s, 40.0); s.start_raid(0); lose.call(s, 9); s._end_raid(true); ok(asked.call() == 2, "and so is a grave one that was won"); run(s, 40.0); lose.call(s, 9); ok(asked.call() == 2, "but the pause goes on outside")
	s = fresh.call(false); for i in 2: s.start_raid(0); s.raid.t = 1e9; lose.call(s, 9, 2.0); s._end_raid(true); run(s, 60.0); ok(asked.call() == i + 1, "each of two grave raids brings one: %d" % asked.call())
	for sec in [20.0, 60.0, 200.0]: s = fresh.call(false); s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2], 5.0, func(_r, _v): pass); lose.call(s, 8); log_.clear(); s.start_raid(0); s.raid.t = 1e9; run(s, sec); ok(asked.call() == 0, "in line, and then a raid"); s._end_raid(true); run(s, 60.0); ok(asked.call() == 1, "won after %d s: asked once: %d" % [sec, asked.call()])
	# saved in the middle
	var again := func(from: Sim) -> Sim:
		var world := Sim.from_save(bytes_to_var(var_to_bytes(from.to_save()))); world.raid_t = 1e9; log_.clear(); world.emit = func(m, d, to = 0): if m == "vote" and to == 1 or m == "vote_end": log_.append([m, world.time, d])
		run(world, 60.0); ok(asked.call() == 0, "nobody is there yet"); world.join(1, "A"); run(world, 60.0); ok(asked.call() == 0, "one alone"); world.join(2, "B"); world.join(3, "C"); return world
	s = fresh.call(true); lose.call(s, 9); s = again.call(s); run(s, Data.GOAT.gather + 1.0); ok(s.raid.is_empty() or asked.call() == 0, "not during the raid"); s._end_raid(true); run(s, Data.GOAT.gather + 1.0); ok(asked.call() == 1 and log_[-1][2][2] == ["A", "B", "C", "Nobody"], "a base burnt before the save is asked about after it"); run(s, 400.0); ok(asked.call() == 1, "once")
	s = fresh.call(true); lose.call(s, 7); s = again.call(s); run(s, 60.0); ok(asked.call() == 0, "seven are none after it either"); s = fresh.call(false); lose.call(s, 8); run(s, 5.0); s = again.call(s); run(s, 60.0); ok(asked.call() == 1, "an open question is put again")
	s = fresh.call(false); lose.call(s, 8); run(s, 5.0); s = again.call(s); run(s, 5.0); s.start_raid(0); s.raid.t = 1e9; run(s, 60.0); ok(asked.call() == 0, "owed from the save, and a raid comes first"); s._end_raid(true); run(s, 60.0); ok(asked.call() == 1, "asked after it: %d" % asked.call())
	s = fresh.call(false); lose.call(s, 8); run(s, 40.0); s = again.call(s); lose.call(s, 9); run(s, 60.0); ok(asked.call() == 0, "an answered one is not, and the pause goes on"); run(s, 300.0); lose.call(s, 8); ok(asked.call() == 1, "until it is over")
	for d: Dictionary in [{rest = "x"}, {rest = NAN}, {rest = 1e9}, {rest = -5.0}, {due = 7}, {due = "yes", rest = {}}]: s = fresh.call(false); s.parts.scapegoat.take(d); run(s, 60.0); ok(asked.call() == 0, "bears %s" % d); run(s, 300.0); lose.call(s, 8); ok(asked.call() == 1, "and asks as ever")
	s = fresh.call(true); s.request(1, "rule", ["pranks", false]); lose.call(s, 9); s._end_raid(false); ok(asked.call() == 0, "forbidden")
	# a player with the name of the last answer
	s = sim(); s.raid_t = 1e9; log_.clear(); s.emit = func(m, d, to = 0): if m == "vote" and to == 1: log_.append([m, 0.0, d])
	s.join(1, "nobody"); s.join(2, "B"); s.happen("raid_lost"); var o: Array = log_[0][2][2]; ok(o.size() == 3 and o[0] == "nobody" and o[2].to_lower() != "nobody" and o[2].length() > 20, "told apart, by what no name can be: %s" % [o]); s.request(1, "vote", ["goat", 0]); s.request(2, "vote", ["goat", 0]); run(s, 0.3); ok(s.parts.scapegoat.goat == "nobody", "and Nobody bears it")
## Who left or stays out of it is not offered when a question's turn comes, and whoever sees it hears what changes.
func test_votes_void() -> void:
	var s := sim(); var heard := []; s.raid_t = 1e9; for i in 4: s.join(i + 1, "ABCD"[i])
	s.emit = func(m, d, to = 0): if m.begins_with("vote"): heard.append([m, d, to])
	s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2, 3, 4], 5.0, func(_r, _v): pass); s.happen("raid_lost"); s.leave(1); s.request(3, "fair", [false]); run(s, 5.2); heard.clear(); run(s, Data.VOTE_SHOWN + 0.3)
	ok(heard.filter(func(q): return q[0] == "vote").map(func(q): return [q[1][2], q[1][4], q[2]]) == [[["B", "D", "Nobody"], true, 2], [["B", "D", "Nobody"], false, 3], [["B", "D", "Nobody"], true, 4]], "only who is there: %s" % [heard])
	heard.clear(); s.request(2, "vote", ["goat", 1]); s.request(4, "vote", ["goat", 1]); run(s, 0.2); ok(s.parts.scapegoat.goat == "D", "the second of them is D: %s" % s.parts.scapegoat.goat); ok(heard == [["vote_end", ["goat", 1, [["B", 1], ["D", 1]]], 0]], "told by what was shown: %s" % [heard])
	s = sim(); s.raid_t = 1e9; for i in 4: s.join(i + 1, "ABCD"[i])
	s.emit = func(m, d, to = 0): if m.begins_with("vote"): heard.append([m, d, to])
	s.happen("raid_lost"); run(s, 0.3); heard.clear(); run(s, 1.0); ok(heard.is_empty(), "nothing new, nothing told"); s.request(1, "vote", ["goat", 2]); s.request(3, "fair", [false]); run(s, 0.3)
	ok(heard == [["vote_left", ["goat", [2], true], 1], ["vote_left", ["goat", [2], true], 2], ["vote_left", ["goat", [2], false], 3], ["vote_left", ["goat", [2], true], 4]], "opted out: neither offered nor asked: %s" % [heard]); heard.clear(); s.leave(4); run(s, 0.3); ok(heard.map(func(q): return [q[1][1], q[2]]) == [[[2, 3], 1], [[2, 3], 2], [[2, 3], 3]], "gone: %s" % [heard])
## Whoever is chosen wears horns: raiders want them most, they are harder to hurt and hit harder, until the next raid is over.
func test_goat() -> void:
	var heard := []; var fresh := func(count: int) -> Sim:
		var world := sim(); world.raid_t = 1e9; world.storm_t = 1e9; heard.clear(); world.emit = func(m, d, _to = 0): if m == "chronicle": heard.append_array(d[1].slice(d[2]))
		for i in count: var p := world.join(i + 1, "ABCD"[i]); p.pos = world.terrain.at(Vector2(200, 200 + i * 3))
		return world
	var pick := func(world: Sim, voices: Array) -> void: world.happen("raid_lost"); run(world, 0.1); for i in voices.size(): if voices[i] >= 0: world.request(i + 1, "vote", ["goat", voices[i]])
	var crown := func(count: int) -> Sim: var world: Sim = fresh.call(count); pick.call(world, range(count).map(func(_i): return 0)); run(world, 0.3); heard.clear(); return world
	var s: Sim = fresh.call(3); var g: Scapegoat = s.parts.scapegoat; pick.call(s, [1, 0, 0]); run(s, 0.3); ok(g.goat == "A" and is_equal_approx(g.time_left, 3600.0) == false and g.time_left > 3599.0, "two of three: %s" % g.goat); ok(heard.size() == 1 and heard[0] in Verses.fit("goat", "A", [], 1).map(func(t): return Verses.fill(t, Verses.words("goat", "A", [], 1, s.day()))), "the chronicle says so: %s" % [heard]); ok(s.views.slow_state().parts.scapegoat == {goat = "A", left = g.time_left}, "all see it")
	s.happen("giant_lost", "", ["behemoth"]); for i in 15: s.happen("lost", "", ["wall"])
	run(s, 7.0); ok(s.parts.votes.now() == null and g.goat == "A", "no second question while somebody bears it"); s.happen("raid_lost"); s.happen("lost", "", ["wall"]); run(s, 7.0); ok(s.parts.votes.now() == null and g.goat == "", "a raid that ends takes the horns, and brings no new question")
	s = fresh.call(2); pick.call(s, [0, 1]); run(s, 0.3); ok(s.parts.scapegoat.goat == "", "a tie is nobody"); s = fresh.call(3); pick.call(s, [2, 3, 3]); run(s, 0.3); ok(s.parts.scapegoat.goat == "" and heard.is_empty(), "nobody is nobody")
	s = fresh.call(3); pick.call(s, [2, 2, -1]); s.leave(3); run(s, 0.2); ok(s.parts.votes.now() != null, "who voted for a leaver may choose again"); run(s, 31.0); ok(s.parts.scapegoat.goat == "", "and a leaver is not chosen")
	s = fresh.call(3); pick.call(s, [2, 2, -1]); s.request(3, "fair", [false]); run(s, 31.0); ok(s.parts.scapegoat.goat == "", "nor who opts out"); s = fresh.call(3); pick.call(s, [2, 2, -1]); s.request(3, "fair", [false]); s.request(3, "fair", [true]); run(s, 31.0); ok(s.parts.scapegoat.goat in ["", "C"], "nothing odd when they change their mind")
	s = fresh.call(3); pick.call(s, [-1, 0, 0]); run(s, 0.2); s.request(1, "vote", ["goat", 1]); s.request(1, "fair", [false]); s.tick(); ok(s.parts.scapegoat.goat == "", "nor in the very tick it closes")
	# what it does
	s = crown.call(2); g = s.parts.scapegoat; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; ok(g.goat == "A", "A it is"); var o := Vector2(300, 300); var e := s.spawn("enemy", o, "raider"); e.hp = 1e6; e.maxhp = 1e6; e.house = 0; a.pos = s.terrain.at(o + Vector2(40, 0)); b.pos = s.terrain.at(o + Vector2(0, 5))
	var goes := func() -> String: e.pos = o; e.state = "walk"; e.cd = 9.0; s.raiders.tick(0.1); var d := e.pos - o; return "" if d.length() < 0.01 else ("A" if d.normalized().dot((a.p2() - o).normalized()) > 0.9 else ("B" if d.normalized().dot((b.p2() - o).normalized()) > 0.9 else "?"))
	ok(goes.call() == "A", "they go for the goat: %s" % goes.call()); a.pos = s.terrain.at(o + Vector2(46, 0)); ok(goes.call() == "B", "not from too far"); a.pos = s.terrain.at(o + Vector2(40, 0)); a.vehicle = 7; ok(goes.call() == "B", "nor in a vehicle"); a.vehicle = 0; a.dead = 3.0; ok(goes.call() == "B", "nor fallen"); a.dead = 0.0; ok(goes.call() == "A", "up again")
	var br := s.spawn("guard", o + Vector2(0, 5)); ok(goes.call() == "A", "past a watchman"); e.sub = "saboteur"; ok(goes.call() == "A", "also who burns houses"); a.pos = s.terrain.at(o + Vector2(1, 0)); e.pos = o; e.state = "walk"; e.cd = 0.0; s.raiders.tick(0.1); ok(e.state == "wind" and e.dist == 1.0 and e.target.distance_to(a.p2()) < 0.01, "and lifts the hand against them"); s.ents.erase(br.id); s.ents.erase(e.id)
	for p: Sim.P in [a, b]: p.shield = false; p.block = false; p.dodge = 0.0; p.hp = 100.0; s.harm.hurt_player(p, 40.0, o, false)
	ok(is_equal_approx(a.hp, 70.0) and is_equal_approx(b.hp, 60.0), "a quarter less: %.1f and %.1f" % [a.hp, b.hp]); s.trust = true; var struck := []; s.emit = func(m, d, _to = 0): if m == "strike": struck.append(d[0])
	s.harm.hurt_player(a, 40.0, o, false); s.harm.hurt_player(b, 40.0, o, false); ok(struck == [30.0, 40.0], "their own machine hears the same: %s" % [struck]); s.trust = false; s.emit = func(_m, _d, _to = 0): pass
	var dealt := func(p: Sim.P) -> float: var x := s.spawn("enemy", p.p2() + Vector2(0, -1.5), "raider"); x.hp = 1e6; p.cd = 0.0; s.fight.player_attack(p, false, 0.0, []); s.ents.erase(x.id); return 1e6 - x.hp
	a.pos = s.terrain.at(Vector2(100, 300)); b.pos = s.terrain.at(Vector2(300, 100)); ok(dealt.call(b) > 0.0 and is_equal_approx(dealt.call(a), dealt.call(b) * 1.25), "a quarter harder: %.2f and %.2f" % [dealt.call(a), dealt.call(b)])
	# how it ends
	for won: bool in [true, false]:
		s = crown.call(2); s.start_raid(0); s._end_raid(won); ok(s.parts.scapegoat.goat == "" and s.views.slow_state().parts.get("scapegoat", {}).is_empty() and heard.size() == 1 and heard[0] in Verses.fit("vindicated", "A", [], 1).map(func(t): return Verses.fill(t, Verses.words("vindicated", "A", [], 1, s.day()))), "standing at the end: %s" % [heard]); run(s, 7.0); ok(s.parts.votes.now() == null, "and no new blame for this raid")
		s = crown.call(2); s.start_raid(0); s.harm.kill_player(s.players[1]); s._end_raid(won); ok(s.parts.scapegoat.goat == "" and heard.is_empty(), "fallen: nothing is told"); s = crown.call(2); s.start_raid(0); s.leave(1); s._end_raid(won); ok(s.parts.scapegoat.goat == "" and heard.is_empty(), "away: nothing is told")
	s = crown.call(2); s.parts.scapegoat.time_left = 1.0; run(s, 0.8); ok(s.parts.scapegoat.goat == "A", "nearly an hour"); run(s, 0.4); ok(s.parts.scapegoat.goat == "" and heard.is_empty(), "an hour"); s = crown.call(2); s.request(1, "fair", [false]); run(s, 0.1); ok(s.parts.scapegoat.goat == "", "whoever opts out is free at once"); s = crown.call(2); s.request(2, "rule", ["pranks", false]); s.request(1, "rule", ["pranks", false]); run(s, 0.1); ok(s.parts.scapegoat.goat == "", "so is everybody when the host forbids it")
	# by name, and by nobody else's
	s = crown.call(2); g = s.parts.scapegoat; var q := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var h: Scapegoat = q.parts.scapegoat; ok(h.goat == "A" and h.time_left == g.time_left, "saved"); ok(h.state().is_empty() and h.bait().z < 0.0, "but nobody is there to wear them"); q.join(7, "A"); ok(h.state() == {goat = "A", left = g.time_left} and h.ward(q.players[7]) == Data.GOAT.ward, "back under another number, still A"); q.join(8, "B"); ok(h.ward(q.players[8]) == 1.0 and h.might(q.players[8]) == 1.0, "nobody else")
	s.leave(1); run(s, 1.0); ok(g.goat == "A" and g.state().is_empty(), "gone for a while"); s.join(5, "Zed"); ok(g.ward(s.players[5]) == 1.0, "another name bears nothing"); s.join(6, "A"); ok(g.might(s.players[6]) == 1.25, "back")
	# whoever comes back takes no part until their own word is in, see Net._welcome. That is not opting out
	s = crown.call(3); g = s.parts.scapegoat; s.leave(1); var back := s.join(1, "A"); back.fair = false; run(s, 5.0); ok(g.goat == "A" and g.state().goat == "A" and g.might(back) == 1.25, "the horns outlive the loading"); ok(g.bait().z < 0.0, "but nobody goes for them there"); s.request(1, "fair", [true]); run(s, 0.3); ok(g.goat == "A" and g.bait() == Vector3(back.pos.x, back.pos.z, Data.GOAT.near), "and they are back"); s.request(1, "fair", [false]); run(s, 0.1); ok(g.goat == "", "opted out: gone")
	s = crown.call(3); g = s.parts.scapegoat; s.leave(1); s.join(1, "A").fair = false; run(s, 0.3); s.request(1, "fair", ["x"]); run(s, 0.3); ok(g.goat == "A", "nonsense is no word"); s.request(1, "fair", [false]); run(s, 0.1); ok(g.goat == "", "opted out while away: gone with their first word"); s.request(1, "fair", [true]); run(s, 0.3); ok(g.goat == "", "and stay gone")
	s = fresh.call(0); var one := "00000000000000aa"; s.join(1, "A", one); s.join(2, "B"); pick.call(s, [0, 0]); run(s, 0.3); g = s.parts.scapegoat; ok(g.goat == "A", "with an id"); s.leave(1); s.join(3, "A", "00000000000000bb"); ok(g.state().is_empty() and g.ward(s.players[3]) == 1.0 and g.bait().z < 0.0, "a stranger of the same name does not inherit them"); s.leave(3); q = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); q.join(4, "A", "00000000000000bb"); ok(q.parts.scapegoat.state().is_empty(), "nor after loading"); q.leave(4); q.join(1, "A", one); ok(q.parts.scapegoat.ward(q.players[1]) == 0.75, "the one who had them does")
	for d: Dictionary in [{}, {goat = 5}, {goat = "A"}, {goat = "A", left = "x"}, {goat = "A", left = NAN}, {goat = "A", left = -3.0}, {goat = "A", left = INF}, {goat = "A", left = 1e9, id = 7}, {left = 9.0}]: s = fresh.call(1); g = s.parts.scapegoat; g.take(d); run(s, 0.3); ok(g.time_left >= 0.0 and g.time_left <= 3600.0 and (g.goat == "") == (g.time_left == 0.0), "bears %s: %s %s" % [d, g.goat, g.time_left])
## Every wording with everything it can be filled with. Whatever a rule can find wrong, it finds here. The rest wants reading aloud.
## What sits on a head sits on the one that is drawn, not on the bare joint.
func test_crowns() -> void:
	var f := NativeFigures.new(); f.setup(2); var top := func(tall: float, broad: float, eyes: bool) -> Transform3D:
		var id := f.spawn(0, 1.0); f.dress(id, [0, 0, 0, 0, 0, 0], 0, tall, broad); f.eyes(id, eyes, 0.0, 0.0); for i in 30: f.put(id, Vector3(4, 2, 4), 0.0, 0.0, 0, 0.0, 0.0, 0, 0.0, 0.0); f.update(1.0 / 60, Vector3.ZERO, 100.0, [], 2)
		var x: Transform3D = f.shown(id, 2); f.release(id); return x
	var a: Transform3D = top.call(1.0, 1.0, false); var b: Transform3D = top.call(1.1, 1.0, false); var c: Transform3D = top.call(1.0, 1.1, false); var d: Transform3D = top.call(1.1, 1.0, true)
	ok(a.origin.y > 3.5 and a.origin.y < 3.75, "the base of the skull is at %.2f" % (a.origin.y - 2.0)); var near := func(x: float, y: float) -> bool: return absf(x - y) < 0.01   # they breathe
	ok(near.call(b.origin.y - 2.0, (a.origin.y - 2.0) * 1.1), "taller, and it is higher: %.3f to %.3f" % [a.origin.y, b.origin.y])
	ok(near.call(c.basis.x.length(), a.basis.x.length() * 1.1) and near.call(c.origin.y, a.origin.y), "broader, and it is wider: %.3f to %.3f" % [a.basis.x.length(), c.basis.x.length()]); ok(near.call(d.origin.y, a.origin.y), "through their own eyes everybody is the same"); ok(f.shown(99, 2) == Transform3D(), "nobody has no head")
	var plain := Look.plain(); plain[Look.HAIR] = 10; var full := Look.plain(); full[Look.HAIR] = 8; ok(Look.bulk(full) > Look.bulk(plain) + 0.01, "curls lift a crown: %.3f, %.3f" % [Look.bulk(plain), Look.bulk(full)])
