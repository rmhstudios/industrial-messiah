extends "res://tests/rules_spec.gd"
## The console and what it lets the host do.

# ---------------------------------------------------------------- the console
## The language of the console alone. What it prints goes to `log`, what leaves for the host to `sent`.
func cvars(lines: Array, sent := [], may := [false]) -> Cvars:
	var c := Cvars.new(); c.out = func(t, _k := ""): lines.append(t)
	c.remote = func(called, args): sent.append([called, Array(args)])
	c.cheats = func(): return may[0]
	c.add_cmd("say", func(_a, raw): lines.append("say " + raw)); return c
func said(c: Cvars, lines: Array, row: String) -> Array: lines.clear(); c.run(row); return lines.duplicate()

func test_console_words() -> void:
	for q: Array in [["", []], ["  \n ;; ;\n", []], ["fov 90", [["fov", "90"]]], ["a;b ; c", [["a"], ["b"], ["c"]]], ["say \"a;b\" ;c", [["say", "a;b"], ["c"]]], ["a // b; c\nd", [["a"], ["d"]]], ["a \"// no\" b", [["a", "// no", "b"]]],
			["bind \"x\" \"god; noclip\"", [["bind", "x", "god; noclip"]]], ["say \"open; end\nnext", [["say", "open; end"], ["next"]]], ["a \"\" b", [["a", "", "b"]]], ["a\r\nb\tc", [["a"], ["b", "c"]]], ["a\"b\"c", [["a", "b", "c"]]], ["connect 10.0.0.1:27015", [["connect", "10.0.0.1:27015"]]],
			["map a/b //c", [["map", "a/b"]]], ["say שלום \"é ü\" 名", [["say", "שלום", "é ü", "名"]]], ["\"", [[""]]], ["//", []], ["a//b", [["a"]]], ["\"unclosed", [["unclosed"]]]]:
		var got := Cvars.split(q[0]).map(func(a): return Array(a)); ok(got == q[1], "%s: %s" % [q[0].c_escape(), got])
	ok(Cvars.split("a b")[0] is PackedStringArray, "packed"); for s: String in ["", "a b", "a;b", "// x", "x"]: ok(Array(Cvars.split("x " + Cvars.quote(s))[0]) == ["x", s], "through quotes: " + s)
	ok(Cvars.quote("a \"b\"\nc") == "\"a 'b' c\"", "nothing gets out of quotes: " + Cvars.quote("a \"b\"\nc")); var lines := []; var c := cvars(lines)
	ok(said(c, lines, "say  a  \"b;  c\" // d") == ["say a  \"b;  c\""], "as it was typed: %s" % [lines]); ok(said(c, lines, "\"\" x; \"\"") == [], "no name")
	ok(said(c, lines, "FOO x;echo a  \"b  c\"") == ["Unknown command: FOO", "echo a b  c".substr(5)], "unknown: %s" % [lines])

func test_console_vars() -> void:
	var lines := []; var c := cvars(lines); var had := []; var v := c.add_var("fov", "70.0", "How wide.", Cvars.ARCHIVE, {low = 55, high = 110, changed = func(q, old): had.append([q.value, old])})
	ok(said(c, lines, "fov") == ["\"fov\" = \"70\" min. 55 max. 110", " archive", " - How wide."], "alone: %s" % [lines]); ok(said(c, lines, "FOV 80.50") == [] and v.value == "80.5" and c.num("Fov") == 80.5, "set: " + v.value)
	ok(said(c, lines, "fov")[0] == "\"fov\" = \"80.5\" ( def. \"70\" ) min. 55 max. 110", "with its default: %s" % [lines]); c.run("fov 80.5; fov 080.500"); ok(had == [["80.5", "70"]], "told once: %s" % [had])
	for q: Array in [["1000", "110"], ["-5", "55"], ["1e999", "110"], ["-1e999", "55"], ["nan", "55"], ["frog", "55"], ["1e2", "100"], ["60.1234567", "60.123457"], ["\"\"", "55"]]: c.run("fov " + q[0]); ok(v.value == q[1], "fov %s: %s" % [q[0], v.value])
	c.add_var("free", "0"); for q: Array in [["-0", "0"], ["1e999", "0"], ["-3.10", "-3.1"], ["0.30000000000000004", "0.3"], ["100", "100"], ["abc", "0"]]: c.run("free " + q[0]); ok(c.text("free") == q[1], "free %s: %s" % [q[0], c.text("free")])
	var o := c.add_var("shade", "High", "", 0, {options = ["Off", "Low", "Very high", "High"]}); c.run("shade low"); ok(o.value == "Low" and c.on("shade"), "by name"); c.run("shade 2"); ok(o.value == "Very high" and c.num("shade") == 2.0, "by place"); c.run("shade very high"); ok(o.value == "Very high", "without quotes"); c.run("shade 0"); ok(o.value == "Off" and not c.on("shade"), "the first is off")
	for q in ["4", "-1", "blue", "99999999999999999999"]: ok(said(c, lines, "shade " + q) == ["\"shade\" can be: Off, Low, Very high, High"] and o.value == "Off", "no such thing: %s" % [lines])
	c.add_var("size", "4", "", 0, {options = ["2", "4", "8"]}); c.run("size 2"); ok(c.text("size") == "2" and c.num("size") == 2.0, "the word before the place")
	c.add_var("name", ""); for q: Array in [["007", "007"], ["The Gardener", "The Gardener"], ["\"a;  b\"", "a;  b"], ["\"\"", ""], ["1.50", "1.50"]]: c.run("name " + q[0]); ok(c.text("name") == q[1], "words stay: " + c.text("name"))
	ok(c.text("none") == "" and c.num("none") == 0.0 and not c.on("none"), "nothing there"); ok(said(c, lines, "fov 70") == [] and said(c, lines, "help FOV").size() == 3, "help")

## Its truth is somewhere else, as that of a setting is.
func test_console_elsewhere() -> void:
	var lines := []; var c := cvars(lines); var kept := {v = 80.0}; var had := []; var writes := []; var write := func(s): writes.append(s); kept.v = minf(s.to_float(), 90.0)
	var v := c.add_var("fov", "70", "", 0, {read = func(): return str(kept.v), write = write, changed = func(q, old): had.append([old, q.value])}); ok(v.value == "80" and c.num("fov") == 80.0, "read: " + v.value)
	kept.v = 60.0; ok(c.text("fov") == "60" and c.complete("fov") == [["fov", "60"]] and said(c, lines, "fov")[0] == "\"fov\" = \"60\" ( def. \"70\" )", "always what it is now")
	c.run("fov 60"); ok(writes.is_empty() and had.is_empty(), "nothing new"); c.run("fov 200"); ok(writes == ["200"] and v.value == "90" and had == [["60", "90"]], "what became of it: %s" % [had]); c.run("fov 100"); ok(had.size() == 1, "it did not move")

func test_console_flags() -> void:
	var lines := []; var sent := []; var may := [false]; var c := cvars(lines, sent, may); var had := []; var runs := []
	c.add_var("r_x", "0", "", Cvars.CHEAT, {changed = func(q, _o): had.append(q.value)}); c.add_var("sv_y", "1", "", Cvars.SERVER | Cvars.NOTIFY, {low = 0, high = 5}); c.add_var("sv_z", "0", "", Cvars.SERVER | Cvars.CHEAT); c.add_var("sv_word", "", "", Cvars.SERVER | Cvars.PROTECTED | Cvars.NOTIFY)
	c.add_cmd("god", Callable(), "No harm.", Cvars.SERVER | Cvars.CHEAT); c.add_cmd("kick", Callable(), "", Cvars.SERVER | Cvars.ADMIN); c.add_cmd("fly", func(a, _r): runs.append(a), "", Cvars.CHEAT)
	ok(said(c, lines, "god") == ["Can't use cheat command god in multiplayer, unless the server has sv_cheats set to 1."], "%s" % [lines]); ok(said(c, lines, "r_x 1;fly;sv_z 1;toggle r_x;incrementvar r_x 0 9 1").size() == 5 and c.text("r_x") == "0" and runs.is_empty() and sent.is_empty(), "nothing without: %s" % [lines]); ok(said(c, lines, "r_x")[0] == "\"r_x\" = \"0\"", "but it may be read")
	may[0] = true; ok(said(c, lines, "r_x 1;fly a;sv_z 2;God on 2;kick \"a b\"") == [] and c.text("r_x") == "1" and runs.size() == 1, "all of it: %s" % [lines]); ok(sent == [["sv_z", ["2"]], ["god", ["on", "2"]], ["kick", ["a b"]]] and c.text("sv_z") == "0", "the host decides: %s" % [sent])
	sent.clear(); c.run("sv_y 99; toggle sv_y; reset sv_y; incrementvar sv_y 0 5 2"); ok(sent == [["sv_y", ["5"]], ["sv_y", ["0"]], ["sv_y", ["1"]], ["sv_y", ["3"]]] and c.text("sv_y") == "1", "every way there: %s" % [sent])
	lines.clear(); sent.clear(); c.tell("SV_Y", "3"); c.tell("sv_y", "3"); c.tell("nothing", "1"); ok(c.text("sv_y") == "3" and lines == ["Server cvar 'sv_y' changed to 3"] and sent.is_empty(), "the host's word, said once: %s" % [lines])
	c.tell("r_x", "4"); may[0] = false; had.clear(); lines.clear(); c.reset(Cvars.CHEAT); ok(had == ["0"] and c.text("sv_y") == "3" and lines.is_empty(), "cheats over: %s" % [had]); c.tell("sv_z", "1"); c.reset(Cvars.SERVER); ok(c.text("sv_z") == "0" and c.text("sv_y") == "1" and sent.is_empty() and lines.is_empty(), "a world left")
	ok(said(c, lines, "kick").is_empty() and said(c, lines, "help kick") == ["\"kick\"", " server admin"] and said(c, lines, "help sv_y")[1] == " server notify", "flags: %s" % [lines])
	lines.clear(); c.tell("sv_word", "Shibboleth"); for l in ["sv_word", "help sv_word", "find word", "find shib", "cvarlist", "differences", "toggle sv_word a b", "incrementvar sv_word 0 9 1"]: c.run(l)
	ok(lines.size() > 8 and "***PROTECTED***" in str(lines) and not "hibboleth" in str(lines).to_lower(), "never printed: %s" % [lines]); ok(not "hibbol" in str(c.complete("sv_") + c.complete("sv_word") + c.complete("sv_word S") + c.complete("toggle sv_word ")), "nor offered")

func test_console_alias() -> void:
	var lines := []; var c := cvars(lines)
	ok(said(c, lines, "alias two \"echo 1; echo 2\"; two; TWO; echo 3") == ["1", "2", "1", "2", "3"], "in its place: %s" % [lines]); ok(said(c, lines, "alias p echo \"a;b\"; p") == ["a;b"], "bare: %s" % [lines]); ok(said(c, lines, "alias") == ["Current alias commands:", "p : echo \"a;b\"", "two : echo 1; echo 2"], "the list: %s" % [lines])
	ok(said(c, lines, "alias p") == ["p : echo \"a;b\""] and said(c, lines, "alias p \"\"; p; alias q; q") == [], "empty: %s" % [lines]); ok(said(c, lines, "unalias two; two; unalias two") == ["Unknown command: two", "unalias:  no alias named two"], "gone: %s" % [lines])
	c.run("alias say \"echo instead\""); ok(said(c, lines, "say x") == ["instead"], "before a command of that name"); c.run("unalias say"); ok(said(c, lines, "say x") == ["say x"], "which is still there"); c.run("alias \"\" x"); ok(not c.aliases.has(""), "no name")
	c.run("alias +a \"echo down\""); ok(said(c, lines, "+a;-a") == ["down"], "a key goes up: %s" % [lines]); c.run("alias -a \"echo up\""); ok(said(c, lines, "+a;-a;-b;+b") == ["down", "up", "Unknown command: -b", "Unknown command: +b"], "a pair: %s" % [lines])
	for l: Array in [["alias a a", 1], ["alias a \"b;b\"; alias b \"a;a\"", 1], ["alias a \"echo x; a; echo never\"", 101]]: c.run(l[0]); var got := said(c, lines, "a; echo after"); ok(got.size() == l[1] and got.back().begins_with("Endless loop") and "never" not in got, "%s ends: %d" % [l[0], got.size()]); ok(said(c, lines, "echo on") == ["on"], "and all goes on")
	for i in 40: c.run("alias m%d \"m%d;m%d\"" % [i, i + 1, i + 1])
	var t := Time.get_ticks_msec(); ok(said(c, lines, "m0").back().begins_with("Endless loop") and Time.get_ticks_msec() - t < 2000, "a million out of forty: %d ms" % (Time.get_ticks_msec() - t))
	c.add_cmd("exec", func(a, _r): c.run("echo in " + a[0]); c.run("echo out")); ok(said(c, lines, "exec 1; echo end") == ["in 1", "out", "end"], "a file in a line: %s" % [lines]); c.add_cmd("exec2", func(_a, _r): c.run("exec2")); ok(said(c, lines, "exec2").size() == 1, "a file that opens itself: %s" % [lines])
	c.cmds.clear(); c = Cvars.new(); c.run("alias x wait; x"); var keep: WeakRef = weakref(c); c = null; ok(keep.get_ref() == null, "nothing holds it")

func test_console_wait() -> void:
	var lines := []; var c := cvars(lines); var after := func(count: int): lines.clear(); for i in count: c.frame()
	c.run("echo 1; wait; echo 2; wait 3; echo 3"); ok(lines == ["1"], "held"); after.call(1); ok(lines == ["2"], "one frame: %s" % [lines]); after.call(2); ok(lines == [], "not yet"); after.call(1); ok(lines == ["3"], "three: %s" % [lines]); after.call(5); ok(lines == [], "once")
	c.run("alias a \"echo a1; wait 2; echo a2\"; alias b \"a; wait; echo b\""); ok(said(c, lines, "b; echo c") == ["a1", "c"], "only the rest of its own text: %s" % [lines]); after.call(1); ok(lines == ["b"], "the outer one: %s" % [lines]); after.call(1); ok(lines == ["a2"], "the inner one: %s" % [lines])
	ok(said(c, lines, "wait 0; echo x; wait -5; echo y; wait frog; echo z") == ["x", "y", "z"], "no time"); ok(said(c, lines, "wait 99999999999999999999; echo x; wait") == [] and c._late.size() == 1, "long"); c._late.clear(); c.run("wait\nwait\necho x"); after.call(1); ok(lines == [], "two lines"); after.call(1); ok(lines == ["x"], "of a file")
	c.run("alias l \"echo l; wait; l\"; l"); after.call(500); ok(lines.size() == 500, "a loop that waits may go on: %d" % lines.size()); c.run("unalias l"); after.call(3); ok(lines == ["Unknown command: l"] and c._late.is_empty(), "until it is taken away: %s" % [lines])
	c.run("alias f \"wait; f; f\"; f"); after.call(50); ok(lines == ["Too many lines are waiting, all of them dropped."] and c._late.is_empty(), "a flood: %s" % [lines]); ok(said(c, lines, "echo on") == ["on"], "and on")

func test_console_steps() -> void:
	var lines := []; var c := cvars(lines); c.add_var("n", "0"); c.add_var("q", "low", "", 0, {options = ["low", "mid", "high"]}); var step := func(l: String, called := "n"): c.run(l); return c.text(called)
	ok(step.call("toggle n") == "1" and step.call("toggle n") == "0" and step.call("n 7;toggle n") == "0", "on and off"); ok([step.call("toggle n 2 4.0 6"), step.call("toggle n 2 4.0 6"), step.call("toggle n 2 4.0 6"), step.call("toggle n 2 4.0 6")] == ["2", "4", "6", "2"], "round"); ok([step.call("toggle q", "q"), step.call("toggle q", "q"), step.call("toggle q", "q"), step.call("toggle q HIGH mid", "q")] == ["mid", "high", "low", "high"], "options")
	c.run("n 0"); ok([step.call("incrementvar n 0 1 0.4"), step.call("incrementvar n 0 1 0.4"), step.call("incrementvar n 0 1 0.4"), step.call("incrementvar n 0 1 -0.4")] == ["0.4", "0.8", "0", "1"], "up, and round at the ends"); ok(said(c, lines, "incrementvar n 0 5 1") == ["n = 2"], "said: %s" % [lines])
	ok([step.call("multvar n 1 10 3"), step.call("multvar n 1 10 3"), step.call("multvar n 1 10 0")] == ["6", "10", "1"], "times, and no further"); ok(step.call("reset n") == "0" and step.call("reset q", "q") == "low", "back")
	ok(said(c, lines, "toggle; toggle no; incrementvar n 1; multvar; reset; reset no; unalias; find; help; help no; alias \"\"") == ["Usage:  toggle <cvarname> [value1] [value2] [value3]...", "cvar \"no\" not found", "Usage:  incrementvar varName minValue maxValue delta", "Usage:  multvar varName minValue maxValue factor", "Usage:  reset <cvarname>", "cvar \"no\" not found", "Usage:  unalias <name>", "Usage:  find <string>", "Usage:  help <cvarname>", "help:  no cvar or command named no", "Usage:  alias <name> <commands>"], "used wrongly: %s" % [lines])

func test_console_lists() -> void:
	var lines := []; var c := cvars(lines); c.add_var("cl_b", "1", "Shows figs.", Cvars.ARCHIVE); c.add_var("cl_a", "x"); c.add_var("cl_secret", "0", "figs", Cvars.HIDDEN); c.add_cmd("pick_figs", Callable(), "", Cvars.CHEAT)
	ok(said(c, lines, "cvarlist") == ["cvar list", "--------------", "cl_a\t: x\t: \t: ", "cl_b\t: 1\t: archive\t: Shows figs.", "--------------", "2 total convars"], "all: %s" % [lines]); ok(said(c, lines, "cvarlist CL_B").size() == 5 and lines[-1] == "1 convars for [CL_B]", "some: %s" % [lines])
	ok(said(c, lines, "cmdlist pick") == ["cmd list", "--------------", "pick_figs\t: cheat\t: ", "--------------", "1 concommands for [pick]"], "commands: %s" % [lines]); ok(said(c, lines, "find FIGS") == ["\"cl_b\" = \"1\"", " archive", " - Shows figs.", "\"pick_figs\"", " cheat"], "names and help: %s" % [lines])
	ok(said(c, lines, "differences") == [] and said(c, lines, "cl_a y; cl_secret 1; differences") == ["\"cl_a\" = \"y\" ( def. \"x\" )"], "changed: %s" % [lines]); ok(said(c, lines, "cl_secret")[0] == "\"cl_secret\" = \"1\" ( def. \"0\" )", "a hidden one answers to its name")

func test_console_complete() -> void:
	var c := cvars([]); c.add_var("cl_fov", "70"); c.add_var("cl_fog", "low", "", 0, {options = ["low", "very high", "high"]}); c.add_var("cl_foe", "1", "", Cvars.HIDDEN); c.add_cmd("cl_fork", Callable(), "", 0, func(a): return ["salt", "Pepper", "salt and oil"] if a.size() == 1 else [a[0] + "_2"]); c.run("alias cl_foam \"echo\"; alias cl_fork x; cl_fov 90; alias \"cl_fo x\" y")
	ok(c.complete("CL_FO") == [["\"cl_fo x\"", ""], ["cl_foam", ""], ["cl_fog", "low"], ["cl_fork", ""], ["cl_fov", "90"]], "by the beginning, with what they are: %s" % [c.complete("CL_FO")]); c.run("unalias cl_fork")
	ok(c.complete("") == [] and c.complete("   ") == [] and c.complete("zz") == [] and c.complete("say x; ") == [] and c.complete("x // cl_f") == [], "nothing to say"); ok(c.complete("say \"a;b\"; cl_fov") == [["say \"a;b\"; cl_fov", "90"]] and c.complete("  cl_fov") == [["  cl_fov", "90"]], "the last command of the line")
	ok(c.complete("cl_fog ") == [["cl_fog low", ""], ["cl_fog \"very high\"", ""], ["cl_fog high", ""]] and c.complete("cl_fog V") == [["cl_fog \"very high\"", ""]] and c.complete("cl_fog \"ve") == [["cl_fog \"very high\"", ""]] and c.complete("cl_fog low ") == [] and c.complete("cl_fov ") == [], "options: %s" % [c.complete("cl_fog ")])
	ok(c.complete("cl_fork ") == [["cl_fork Pepper", ""], ["cl_fork salt", ""], ["cl_fork \"salt and oil\"", ""]] and c.complete("cl_fork p") == [["cl_fork Pepper", ""]] and c.complete("cl_fork a ") == [["cl_fork a a_2", ""]], "of a command: %s" % [c.complete("cl_fork ")])
	ok(c.complete("toggle cl_fo") == [["toggle cl_fog", ""], ["toggle cl_fov", ""]] and c.complete("toggle cl_fog h") == [["toggle cl_fog high", ""]] and c.complete("unalias cl_foa") == [["unalias cl_foam", ""]] and c.complete("help cl_fork") == [["help cl_fork", ""]], "its own"); ok(c.complete("echo c") == [] and c.complete("nothing c") == [], "no arguments known")
	for i in 600: c.add_var("%s_name_%d" % [["cl", "sv", "r", "mat"][i % 4], i], str(i), "Help", 0, {read = func(): return str(i)})
	c.complete("c"); var worst := 0; for l in ["c", "s", "cl_name_1", "say x; mat_name_59", "toggle s", "zz"]: var best := 1000000; for i in 5: var t := Time.get_ticks_usec(); c.complete(l); best = mini(best, Time.get_ticks_usec() - t); worst = maxi(worst, best); if i == 4: print("  complete '%s': %d us, %d rows" % [l, best, c.complete(l).size()])
	ok(worst < 30000, "in no time: %d us" % worst)   # a hundredth of that by itself. Only for what grows far too fast: machines and what else runs on them differ by ten times

func test_console_flood() -> void:
	var lines := []; var c := cvars(lines); var t := Time.get_ticks_msec()
	for q: Array in [["x".repeat(100000), 1], ["\"".repeat(100001), 0], ["\"" + "a;".repeat(50000), 1], [";".repeat(100000), 0], ["echo a;".repeat(14000), 14000], ["say " + "a ".repeat(50000), 1], ["/".repeat(100000), 0], ["名;".repeat(50000), 50000], ["\n\"\n;".repeat(25000), 0]]: var got: int = said(c, lines, q[0]).size(); ok(got == q[1], "100 kB of %s: %d" % [q[0].left(6).c_escape(), got])
	ok(said(c, lines, "x".repeat(100000))[0].length() < 200, "said in short"); ok(c.complete("x ".repeat(50000)) == [], "nothing for that"); ok(Time.get_ticks_msec() - t < 5000, "in %d ms" % (Time.get_ticks_msec() - t)); print("  900 kB in %d ms" % (Time.get_ticks_msec() - t))

func test_console_names() -> void:
	for q: Array in [["Refined manna", "refined_manna"], ["Ram's horn", "rams_horn"], ["  Balm of   Gilead! ", "balm_of_gilead"], ["Shem’s Ark (2)", "shems_ark_2"], ["Größe", "größe"], ["名前", "名前"], ["!?", ""], ["", ""], ["a_b", "a_b"]]: ok(Cvars.slug(q[0]) == q[1], "%s: %s" % [q[0], Cvars.slug(q[0])])
	var t := {refined = {name = "Refined manna"}, raw_spice = {name = "Raw manna"}, worm = "Serpent", pen = "Serpent pit", scale = "Serpent scale", a = "Twin", b = "Twin", figs = "Olive", olive = "Figs"}; t[7] = "Seven"
	for q: Array in [["refined", "refined"], ["REFINED_manna", "refined"], ["refined manna", "refined"], ["ref", "refined"], ["r", ""], ["ra", "raw_spice"], ["serpent", "worm"], ["serpent_", "worm"], ["serp", ""], ["serpent_p", "pen"], ["twin", ""], ["b", "b"], ["figs", "figs"], ["oliv", "figs"], ["7", "7"], ["", ""], ["  ", ""], ["!", ""], ["manna", ""], ["nothing", ""]]: ok(Cvars.pick(t, q[0]) == q[1], "%s: %s" % [q[0], Cvars.pick(t, q[0])])
	for table: Dictionary in [Data.ITEMS, Data.BUILDINGS, Data.TECHS]: for k: String in table: var s := Cvars.slug(table[k].name); ok(s != "" and Cvars.pick(table, k) == k and (table.has(s) or Cvars.pick(table, s) == k), "%s is called %s, which is %s" % [k, s, Cvars.pick(table, s)])

# ---------------------------------------------------------------- the console, on the host
func test_dev_rights() -> void:
	var q := dev_world_(false); var s: Sim = q[0]; var d: Dev = q[1]
	ok(dev_(q, 1, "god") == ["Can't use cheat command god in multiplayer, unless the server has sv_cheats set to 1."] and d.god.is_empty() and not d.cheated, "%s" % [q[2]])
	ok(dev_(q, 1, "ai_disabled 1") == ["Can't use cheat cvar ai_disabled in multiplayer, unless the server has sv_cheats set to 1."] and not d.still, "%s" % [q[2]])
	ok(dev_(q, 1, "foo") == ["Unknown command: foo"] and s.views.slow_state().parts.get("dev", {}) == {} and s.to_save().parts.get("dev") == null, "an ordinary world")
	dev_(q, 2, "sv_cheats 1"); ok(bad_(q) and not d.cheats(), "no guest decides that"); for l in ["kick Ada", "save", "sv_password x", "hostname x", "sv_pranks 0"]: dev_(q, 2, l); ok(bad_(q) and q[2].size() == 1, l)
	ok(not s.due and s.rules.pranks, "and nothing came of it"); dev_(q, 1, "SV_Cheats 1"); ok(d.cheats() and q[2].filter(func(r): return r[1] == "toast").size() == 1 and s.views.slow_state().parts.dev == {vars = {sv_cheats = "1"}} and not d.cheated, "the host does: %s" % [q[2]])
	ok(dev_(q, 2, "god") == ["godmode ON"] and d.god.has(2) and s.views.slow_state().parts.dev.god == [2] and d.cheated, "then everybody may"); dev_(q, 2, "god Ada"); ok(bad_(q) and not d.god.has(1), "but only for themselves"); dev_(q, 1, "god Bo"); ok(not d.god.has(2), "the host for all")
	dev_(q, 1, "sv_cheats 0"); dev_(q, 1, "sv_cheats 1"); ok(q[2].filter(func(r): return r[1] == "toast").is_empty(), "said once")
	s.dedicated = true; dev_(q, 1, "sv_cheats 0"); ok(bad_(q) and d.cheats(), "nobody who plays is the host of a server")
	var heard := []; d.act(null, true, "sv_cheats", ["0"]); d.say = func(t, k): heard.append([k, t])
	d.act(null, true, "sv_cheats", ["1"]); ok(d.cheats() and heard == [["", "Server cvar 'sv_cheats' changed to 1"]], "its own console is: %s" % [heard])
	heard.clear(); d.act(null, true, "god", []); d.act(null, true, "god", ["bo"]); d.act(null, true, "sv_cheats", []); ok(heard[0] == ["bad", "Which player?"] and d.god.has(2) and heard[2][1].begins_with("\"sv_cheats\" = \"1\"") , "%s" % [heard])
## All that the lists say is there, in words a player may read, and every name of it leads back.
func test_dev_lists() -> void:
	var d := Dev.new(); var v := Dev.vars()
	for k: String in Dev.CMDS: var r: Array = Dev.CMDS[k]; ok(d.has_method("_do_" + k) and k == k.to_lower() and r.size() == 4 and r[0] != "" and r[1] & Cvars.SERVER and not v.has(k), k); for l: String in r[2]: ok(l in ["", "player"] or not Dev.choices(l).is_empty(), "%s: %s" % [k, l])
	for k: String in v: ok(k == k.to_lower() and v[k].size() == 5 and v[k][1] != "" and v[k][0] is String and v[k][2] & Cvars.SERVER, k)
	for k in Data.MODS: ok(v.has("sv_mod_" + k), k)
	for k in Data.RULES: ok(v.has("sv_" + k), k)
	var old := RegEx.create_from_string("(?i)worm|spice|solari|thopter|sietch|windtrap|\\bsand\\b|thumper|desert|dune|airlifter")
	for l in ["item", "building", "tech", "gear", "gift", "plague", "kind", "npc", "thing", "house", "field", "input"]:
		var t := Dev.table(l); var c := Dev.choices(l); ok(c.size() == t.size() and c.size() > 0, l); for i in c.size(): ok(Dev.pick(t, c[i]) == str(t.keys()[i]), "%s %s leads to %s" % [l, c[i], Dev.pick(t, c[i])]); ok(old.search(c[i]) == null, "an old word: " + c[i])
	for r: Array in Dev.CMDS.values() + v.values(): ok(old.search(r[1] if r[1] is String else r[0]) == null, "an old word: %s" % [r])

func test_dev_body() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]
	dev_(q, 1, "god"); s.harm.take_hit(a, 50.0, Vector2.ZERO, true, ""); s.harm.hurt_player(a, 50.0, Vector2.ZERO); ok(a.hp == 100.0, "a god is not hurt"); ok(not s.harm.safe(a), "and still rides, plays and keeps a beast"); dev_(q, 1, "god"); s.harm.take_hit(a, 50.0, Vector2.ZERO, true, ""); ok(a.hp == 50.0, "and no god is")
	dev_(q, 1, "buddha"); s.harm.take_hit(a, 500.0, Vector2.ZERO, true, ""); ok(a.hp == 1.0 and a.dead == 0.0, "never falls"); dev_(q, 1, "sethealth 30"); ok(a.hp == 30.0, "health"); s.trust = true; var blows := []; var was := s.emit; s.emit = func(m, x, _p = 0): if m == "strike": blows.append(x[0])
	s.harm.hurt_player(a, 80.0, Vector2.ZERO); a.hp = 1.0; s.harm.hurt_player(a, 80.0, Vector2.ZERO); ok(blows == [29.0], "their own machine does not see them fall either: %s" % [blows]); s.trust = false; s.emit = was; dev_(q, 1, "buddha")
	a.pack = {}; dev_(q, 1, "give refined_manna 7"); ok(a.pack == {refined = 7}, "%s" % a.pack); dev_(q, 1, "give plate 9999"); ok(a.load() == s.pack_max(a), "no more than it holds"); dev_(q, 1, "give plate"); ok(bad_(q), "full"); a.pack = {}
	s.gear = {}; dev_(q, 2, "gear shepherds_crook"); ok(s.gear.get("Bo", []).size() == 1, "%s" % s.gear); dev_(q, 2, "gear all"); ok(s.gear.Bo.size() == Data.GEAR.size(), "all of it, once"); a.hp = 5.0; dev_(q, 1, "impulse 101"); ok(s.gear.Ada.size() == Data.GEAR.size() and a.hp == 100.0, "everything"); ok(not dev_(q, 1, "impulse 7").is_empty(), "nothing answers")
	dev_(q, 1, "hurtme 20"); ok(a.hp == 80.0, "hurt"); dev_(q, 1, "sv_cheats 0"); dev_(q, 2, "kill"); ok(b.dead > 0.0, "falling is no cheat"); dev_(q, 1, "sv_cheats 1"); dev_(q, 2, "sethealth 50"); ok(bad_(q), "not for the fallen")
	# raiders and serpents do not see who wants no notice
	var e := s.spawn("enemy", a.p2() + Vector2(1.5, 0), "raider"); e.maxhp = 60.0; e.hp = 60.0; e.state = "walk"; dev_(q, 1, "notarget"); a.hp = 100.0; run(s, 5); ok(a.hp == 100.0, "left alone"); a.run = true; a.moving = true; a.pos = s.terrain.at(Data.erg_center(0)); ok(s.serpents.noises().is_empty(), "and unheard"); dev_(q, 1, "notarget"); ok(s.serpents.noises().size() == 1, "heard again")
	e.pos = a.p2() + Vector2(1.5, 0); a.moving = false; dev_(q, 1, "ai_disabled 1"); var at := e.pos; run(s, 5); ok(a.hp == 100.0 and e.pos == at, "asleep"); dev_(q, 1, "ai_disabled 0"); run(s, 5); ok(a.hp < 100.0, "and awake")

func test_dev_world() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var d: Dev = q[1]
	s.credits = 0.0; dev_(q, 1, "talents 500; talents -200"); ok(s.credits == 300.0, "%s" % s.credits); dev_(q, 1, "talents -1e9"); ok(s.credits == 0.0, "none owes"); s.storage.plate = 5; dev_(q, 1, "stock \"iron plate\" 30"); var k := Cvars.pick(Data.ITEMS, "iron plate"); ok(k != "" and s.storage[k] == (35 if k == "plate" else 1030), "%s %s" % [k, s.storage.get(k)]); dev_(q, 1, "stock all"); ok(s.storage.gear == 1100, "a hundred of all")
	s.techs = {}; dev_(q, 1, "research " + Cvars.slug(Data.TECHS.harvester.name)); ok(s.techs == {harvester = true}, "%s" % s.techs); dev_(q, 1, "research all"); ok(s.techs.size() == Data.TECHS.size(), "all"); dev_(q, 1, "research all"); ok(bad_(q), "known")
	s.raid_t = 0.0; dev_(q, 1, "rank 5"); ok(s.level == 5 and s.raid_t == Data.WRATH.first and s.parts.wrath.coming >= 0, "rank %d" % s.level); s.raid_t = 1e9; dev_(q, 1, "rank 3"); ok(s.level == 5 and bad_(q), "never down"); dev_(q, 1, "rank 99"); ok(s.level == Data.PROPHECIES.size() - 1 and s.great, "no further than the last"); s.great = false; dev_(q, 1, "ent_remove_all serpent")
	dev_(q, 1, "charter singing_hills"); ok(s.claims[2] and not s.claims[1], "%s" % [s.claims]); dev_(q, 1, "charter all"); ok(not false in s.claims, "all"); dev_(q, 1, "objective 4"); ok(s.objective == 3, "%d" % s.objective); dev_(q, 1, "objective next"); ok(s.objective == 4, "the next")
	s.days = 4; dev_(q, 1, "season winter"); ok(s.days == 9 and Data.season_of(s.days) == "winter", "the first day of the next: %d" % s.days); dev_(q, 1, "season winter"); ok(s.days == 21, "a year on: %d" % s.days); dev_(q, 1, "season spring"); ok(s.days == 24, "%d" % s.days); dev_(q, 1, "season"); ok(bad_(q), "which?"); s.covenant = "summer"; dev_(q, 1, "season winter"); ok(bad_(q) and s.days == 24, "not where it is always summer"); s.covenant = ""; s.days = 0
	dev_(q, 1, "time 18"); ok(s.clock == 0.75, "%s" % s.clock); dev_(q, 1, "time 24"); ok(s.clock == 0.0, "midnight"); dev_(q, 1, "time 12"); dev_(q, 1, "storm"); ok(s.storming, "a storm"); dev_(q, 1, "storm 1"); ok(bad_(q), "one is enough"); dev_(q, 1, "storm 0"); ok(not s.storming and s.storm_t > 800.0, "over")
	dev_(q, 1, "raid house_of_gihon 2"); ok(s.raid.get("house") == 1, "%s" % s.raid); dev_(q, 1, "raid"); ok(bad_(q), "one at a time"); dev_(q, 1, "plague locusts"); ok(bad_(q) and s.parts.plagues.now.is_empty(), "nor a plague"); dev_(q, 1, "sabbath"); ok(bad_(q) and not s.resting(), "nor rest"); dev_(q, 1, "raid end"); ok(s.raid.is_empty(), "home")
	dev_(q, 1, "dream"); ok(bad_(q) and s.parts.years.phase == "", "of what?"); s.fac.load_made({plate = 99, wire = 99}); for ph in ["told", "fat", "lean", ""]: dev_(q, 1, "dream"); ok(s.parts.years.phase == ph, "%s: %s" % [ph, q[2]])
	dev_(q, 1, "relation house_of_pison -30"); ok(s.rep == [0.0, 0.0, -30.0, 0.0] and ["", "Hiddekel 0, Gihon 0, Pison -30, Euphrates 0"] == q[2][-1].slice(1), "%s %s" % [s.rep, q[2]]); dev_(q, 1, "relation all 100"); ok(s.rep == [100.0, 100.0, 19.0, 19.0], "%s" % [s.rep]); dev_(q, 1, "relation all"); ok(bad_(q), "how much?")
	dev_(q, 1, "plague thick_darkness"); ok(s.parts.plagues.now.get("kind") == "darkness" and s.parts.plagues.now.on, "%s" % [q[2]]); run(s, 1); ok(not s.parts.plagues.now.is_empty(), "and it stays"); dev_(q, 1, "plague end"); ok(s.parts.plagues.now.is_empty(), "light"); dev_(q, 1, "plague frogs"); ok(bad_(q), "no streams, no frogs")
	dev_(q, 1, "sabbath"); ok(s.resting(), "rest"); for l in ["raid", "storm", "plague blood", "npc_create raider"]: dev_(q, 1, l); ok(bad_(q), l + " waits")
	dev_(q, 1, "sabbath 0"); ok(not s.resting(), "work")
	dev_(q, 1, "fruit fruitfulness; fruit fruitfulness"); ok(s.parts.fruit.eaten == {fruitfulness = 2}, "%s" % s.parts.fruit.eaten); dev_(q, 1, "fruit fruitfulness"); ok(bad_(q), "no more")
	dev_(q, 1, "land_heal"); ok(s.parts.land.at(Vector2(50, 50)) > 0.95, "green"); dev_(q, 1, "land_wither"); ok(s.parts.land.at(Vector2(50, 50)) < 0.05, "dry"); s.market.extract(Data.erg_center(0), 200.0, 9.0); var left_ := s.spice.erg_left[0]; dev_(q, 1, "manna_regrow"); ok(s.spice.erg_left[0] > left_, "manna again")
	# what costs nothing, and what the parts are asked for
	s.credits = 0.0; ok(not s.economy.can_afford({plate = 1}, 5.0), "no talents"); dev_(q, 1, "sv_freebuild 1"); var had: int = s.storage.gear; ok(s.economy.can_afford({gear = 1 << 40}, 1e30) and s.views.slow_state().parts.dev.free, "free"); s.economy.pay({gear = 7}, 5.0); ok(s.storage.gear == had and s.credits == 0.0, "nothing paid")
	var pace := s.mod("machines"); dev_(q, 1, "sv_mod_machines 3"); ok(is_equal_approx(s.mod("machines"), pace * 3.0) and is_equal_approx(s.views.slow_state().mods.machines, pace * 3.0), "faster"); dev_(q, 1, "sv_mod_market 0"); ok(s.mod("market") == 0.01 and is_finite(s.market.price("plate")), "never nothing"); dev_(q, 1, "host_timescale 99"); ok(d.value("host_timescale") == "10", d.value("host_timescale")); dev_(q, 1, "host_timescale nan"); ok(d.c.num("host_timescale") >= 0.1, "a number")
	dev_(q, 1, "sv_pranks 0"); ok(not s.rules.pranks and d.state().vars.sv_pranks == "0", "a rule"); s.request(1, "rule", ["pranks", true]); ok(not d.state().vars.has("sv_pranks"), "the same as on the page"); ok(dev_(q, 2, "sv_mod_machines")[0].begins_with("\"sv_mod_machines\" = \"3\""), "read by all: %s" % [q[2]])
	dev_(q, 1, "god; notarget; buddha"); dev_(q, 1, "sv_cheats 0"); ok(d.state() == {cheated = true} and s.mod("machines") == pace and not d.gratis() and q[2].has([0, "do", ["cheats", false]]), "all is as before: %s" % d.state())

func test_dev_things() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var d: Dev = q[1]; var o := Data.erg_center(0); var here := {at = s.terrain.at(o)}
	dev_(q, 1, "ent_create harvester", here); var h: Sim.Ent = s.ents.values().filter(func(e): return e.kind == "harvester")[0]; ok(h.pos.distance_to(o) < 30.0 and h.hp == 600.0 and h.state == "idle", "%s" % h.pos); dev_(q, 1, "ent_create harvester 99", here); ok(s.count_ents("harvester") == 1 + Data.DEV.each, "so many at once: %d" % s.count_ents("harvester")); dev_(q, 1, "ent_create harvester 99", here); dev_(q, 1, "ent_create harvester", here); ok(s.count_ents("harvester") == Data.DEV.most.harvester and bad_(q), "and in all")
	var l := s.ents.values().filter(func(e): return e.kind == "harvester"); for a in l: for b in l: ok(a == b or a.pos.distance_to(b.pos) >= 9.0, "apart")
	s.request(1, "enter", [h.id]); s.players[1].pos = s.terrain.at(h.pos); s.request(1, "enter", [h.id]); ok(h.driver == 1, "driven"); dev_(q, 1, "ent_remove %d" % h.id); ok(bad_(q) and s.ents.has(h.id), "not under somebody"); dev_(q, 1, "ent_teleport %d" % h.id, here); ok(bad_(q), "nor moved"); dev_(q, 1, "ent_remove_all harvester"); ok(s.count_ents("harvester") == 1 and q[2][0][2].contains("1 in use"), "%s" % [q[2]]); s.request(1, "exit", []); dev_(q, 1, "ent_remove", {ent = h.id}); ok(not s.ents.has(h.id), "then it goes")
	dev_(q, 1, "npc_create dart_gunner 3", here); ok(s.count_ents("enemy") == 3 and s.ents.values().all(func(e): return e.kind != "enemy" or e.sub == "gunner" and e.hp == e.maxhp), "three"); dev_(q, 1, "ent_fire dart_gunner sethealth 5"); ok(s.ents.values().filter(func(e): return e.hp == 5.0).size() == 3, "told"); dev_(q, 1, "ent_fire dart_gunner hurt 9"); ok(s.count_ents("enemy") == 0, "and felled")
	dev_(q, 1, "npc_create serpent", here); var w: Sim.Ent = s.ents.values().filter(func(e): return e.kind == "worm")[0]; ok(w.pos == o and w.state == "emerge", w.state); dev_(q, 1, "ent_teleport %d" % w.id, {at = s.terrain.at(o + Vector2(20, 0))}); ok(w.pos.distance_to(o) > 19.0, "moved"); dev_(q, 1, "ent_teleport %d" % w.id, {at = Vector3.ZERO}); ok(bad_(q), "not onto rock"); ok(dev_(q, 1, "ent_info !picker", {ent = w.id})[0].contains("Serpent"), "%s" % [q[2]]); ok(dev_(q, 1, "ent_list").size() >= 3, "listed"); dev_(q, 1, "ent_fire !picker kill", {ent = w.id}); ok(not s.ents.has(w.id), "gone"); dev_(q, 1, "npc_create old_serpent", {at = Vector3.ZERO}); ok(bad_(q), "none on rock")
	var beasts: int = d._herd().count(); dev_(q, 1, "npc_create hare 4", here); ok(d._herd().count() == beasts + 4 and str(q[2]).contains("4 x Hare"), "hares: %s" % [q[2]]); dev_(q, 1, "ent_remove_all hare"); ok(d._herd().count() <= beasts, "none")
	for k in ["behemoth", "leviathan"]: dev_(q, 1, "ent_create " + k, {at = s.terrain.at(Data.erg_center(1 if k == "behemoth" else 2))}); ok(s.crawlers.giant(k) != null and s.air.crane() != null and s.crawlers.giants().size() == (1 if k == "behemoth" else 2), "%s %s" % [k, q[2]]); dev_(q, 1, "ent_create " + k, here); ok(bad_(q), "only one")
	run(s, 3); dev_(q, 1, "ent_create cherub", here); ok(bad_(q), "one cherub"); s.ents.erase(s.air.crane().id); dev_(q, 1, "ent_remove_all behemoth"); ok(s.crawlers.giant("behemoth") == null, "%s" % [q[2]]); dev_(q, 1, "ent_create wheel_of_eyes 20"); ok(s.count_ents("thopter") == Data.THOPTER.most, "%d wheels" % s.count_ents("thopter"))
	for k in Data.BIRDS:
		var count := Cvars.slug(Data.BIRDS[k].name); dev_(q, 1, "ent_create %s 20" % count, here); var up: Array = s.ents.values().filter(func(e): return e.kind == k); ok(up.size() == Data.BIRDS[k].most and up[0].hp == Data.BIRDS[k].hp and up[0].state == "idle" and dev_(q, 1, "ent_info %d" % up[0].id)[0].contains(Data.BIRDS[k].name), "%d of %s: %s" % [up.size(), count, q[2]])
		dev_(q, 1, "ent_teleport %d" % up[0].id, {at = s.terrain.at(o + Vector2(60, 0))}); ok(up[0].pos.distance_to(o) > 30.0 and absf(up[0].y - s.terrain.height(up[0].pos.x, up[0].pos.y)) < 0.01, "moved, and it stands"); dev_(q, 1, "ent_remove_all " + count); ok(s.count_ents(k) == 0, "and gone")
	var wreck: Array = s.ents.values().filter(func(e): return e.kind == "wreck"); ok(wreck.size() > 0, "there are lost ones"); dev_(q, 1, "ent_remove %d" % wreck[0].id); ok(s.wrecks[wreck[0].home] == [], "and it does not come back"); run(s, 3); reopened(s)
	# what belongs to a game, and buildings
	var g := s.spawn("harvester", o, "lent"); dev_(q, 1, "ent_remove %d" % g.id); ok(bad_(q) and s.ents.has(g.id), "not theirs"); dev_(q, 1, "ent_fire %d hurt 5" % g.id); ok(bad_(q), "nor hurt"); s.ents.erase(g.id)
	var at := Vector2i(30, 30); while s.fac.can_place("smelter", at) != "": at.x += 1
	var look := {at = s.terrain.at(Vector2(at) * 2.0 + Vector2(2, 2))}; var heard := []; var was := s.emit; s.emit = func(m, x, p = 0): was.call(m, x, p); if m == "badd": heard.append(x)
	dev_(q, 1, "build " + Cvars.slug(Data.BUILDINGS.smelter.name), look); var b := s.fac.at(at); ok(b != null and b.type == "smelter" and heard.size() == 1 and heard[0][0] == b.id, "%s" % [q[2]]); dev_(q, 1, "build " + Cvars.slug(Data.BUILDINGS.smelter.name), look); ok(bad_(q) and heard.size() == 1, "not on another"); if b == null: return
	b.hp = 10.0; dev_(q, 1, "build_repair", {building = b.id}); ok(b.hp == b.maxhp, "mended"); b.hp = 10.0; dev_(q, 1, "build_repair all"); ok(b.hp == b.maxhp, "all are"); ok(dev_(q, 1, "ent_info", {building = b.id})[0].contains(b.def.name), "looked at"); dev_(q, 1, "build_remove", {building = b.id}); ok(s.fac.at(at) == null, "gone"); dev_(q, 1, "build_remove %d" % s.fac.home().id); ok(bad_(q) and s.fac.home() != null, "the home stays")
	dev_(q, 1, "build room", look); ok(s.fac.count.get("roof", 0) == 9 and s.fac.count.get("floor", 0) == 9, "%s" % [q[2]]); reopened(s)

func test_dev_server() -> void:
	var q := dev_world_(false, 3); var s: Sim = q[0]; var d: Dev = q[1]; var asked := []; s.save_name = "Eden"
	s.desk = func(w, x): asked.append([w, x]); return {here = {name = "Ada's expedition", at = "1.2.3.4:5"}, ping = 40, address = "9.9.9.9", locked = true}.get(w)
	var l := dev_(q, 2, "status"); ok(l[0] == "hostname: Ada's expedition" and "udp/ip  : 1.2.3.4:5" in l and "players : 3 (8 max)" in l and "# 2 \"Bo\" 40 active" in l and not d.cheated, "%s" % [l]); ok(dev_(q, 3, "users")[-1] == "3 users", "users")
	dev_(q, 1, "hostname \"Garden of Ada\""); ok(asked.has(["name", "Garden of Ada"]) and dev_(q, 2, "status")[0] == "hostname: Garden of Ada" and d.state() == {vars = {hostname = "Garden of Ada"}}, "%s" % d.state())
	var all := []; var was := s.emit; s.emit = func(m, x, p = 0): was.call(m, x, p); all.append(x)
	dev_(q, 1, "sv_password secret9"); dev_(q, 1, "sv_password"); dev_(q, 2, "sv_password"); ok(asked.has(["lock", "secret9"]) and not str([all, d.state(), s.views.slow_state(), s.to_save(), s.views.welcome(2)]).contains("secret9"), "it never leaves the host: %s" % [all])
	dev_(q, 1, "kick bo too loud"); ok(asked.has(["kick", [2, "too loud"]]), "%s" % [asked]); dev_(q, 1, "kick #3"); ok(asked.back()[1][0] == 3, "by number"); asked.clear(); dev_(q, 1, "kick Ada"); dev_(q, 1, "kick nobody"); ok(asked.is_empty() and bad_(q), "nobody else")
	dev_(q, 2, "say hello there"); ok(q[2].has([0, "chat", ["Bo", "hello there"]]), "%s" % [q[2]]); d.act(null, true, "say", ["ho"]); ok(q[2].has([0, "chat", ["Console", "ho"]]), "the console speaks"); dev_(q, 1, "save"); ok(s.due, "saved"); s.due = false; dev_(q, 1, "rcon rcon save"); ok(s.due, "the host needs no word"); dev_(q, 2, "rcon save"); ok(bad_(q), "a guest does")

func dev_salt_(q: Array, who: int) -> PackedByteArray:
	q[2].clear(); q[0].request(who, "rcon_ask", []); for r in q[2]: if r[0] == who and r[1] == "do" and r[2][0] == "salt": return r[2][1]
	return PackedByteArray()
func test_dev_rcon() -> void:
	var q := dev_world_(false, 3); var s: Sim = q[0]; var d: Dev = q[1]; s.dedicated = true; var try_ := func(who: int, grains: PackedByteArray, row: String, word: String) -> void: s.request(who, "rcon", [Dev.mac(grains, row, word), row])
	ok(dev_salt_(q, 2).is_empty() and bad_(q), "without a word there is none"); try_.call(2, PackedByteArray(), "sv_cheats 1", ""); ok(not d.cheats(), "nor with nothing for a word"); d.rcon = "manna"; var t := [1000]; d.now = func(): return t[0]
	var lines := []; d.say = func(x, _k): lines.append(x)
	var salt := dev_salt_(q, 2); ok(salt.size() == 16, "salt"); try_.call(2, salt, "sv_cheats 1; sv_password hush; foo", "manna"); ok(d.cheats() and q[2].any(func(r): return r[2] is String and r[2] == "Unknown command: foo") and not str([lines, q[2]]).contains("hush"), "right: %s %s" % [lines, q[2]])
	try_.call(2, salt, "sv_cheats 0", "manna"); ok(d.cheats(), "never twice"); try_.call(3, dev_salt_(q, 2), "sv_cheats 0", "manna"); ok(d.cheats(), "nor from somebody else")
	salt = dev_salt_(q, 2); s.request(2, "rcon", [Dev.mac(salt, "status", "manna"), "sv_cheats 0"]); ok(d.cheats() and d._wrong.size() > 0, "nor another line"); salt = dev_salt_(q, 2); d.act(s.players[2], false, "sv_cheats", ["0"]); ok(d.cheats(), "without it they are a guest")
	# five wrong ones shut them out, and coming back does not help
	@warning_ignore("incompatible_ternary")
	d._wrong.clear(); s.leave(3); s.join(3, "Cy", "0123456789abcdef"); s.desk = func(w, _x): return "9.9.9.9" if w == "address" else null
	for i in 5: salt = dev_salt_(q, 3); ok(salt.size() == 16, "try %d" % i); try_.call(3, salt, "sv_cheats 0", "no")
	ok(dev_salt_(q, 3).is_empty() and d.cheats(), "refused"); s.leave(3); s.join(3, "Dan", "1123456789abcdef"); ok(dev_salt_(q, 3).is_empty(), "with another id from the same place"); s.desk = Callable(); s.join(4, "Cy", "0123456789abcdef"); ok(dev_salt_(q, 4).is_empty(), "and as the same machine from elsewhere"); t[0] += 61000; salt = dev_salt_(q, 4); try_.call(4, salt, "sv_cheats 0", "manna"); ok(not d.cheats(), "after a minute they may")
	ok(not str([s.views.slow_state(), s.to_save()]).contains("rcon"), "and nothing of it is told or kept")

## For good: over a save, and with the ark.
func test_dev_cheated() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var d: Dev = q[1]; s.ach("first_kill", 1); ok(q[2].has([1, "ach", "first_kill"]), "deeds as always, while nobody has cheated"); for l in ["god nobody", "give nonsense", "rank 0", "ent_remove 99999", "status", "hostname x"]: dev_(q, 1, l)
	ok(not d.cheated and d.keep() == {}, "what came to nothing is no cheat"); dev_(q, 1, "talents 5"); q[2].clear(); s.ach("first_kill", 1); ok(d.cheated and q[2].is_empty(), "none any more"); var o := reopened(s); var e: Dev = o.parts.dev; ok(e.cheated and not e.cheats() and e.state() == {cheated = true}, "kept, but the cheats are off")
	for bad: Dictionary in [{}, {cheated = 3}, {cheated = "yes", x = NAN}, {vars = {}}]: e.take(bad); ok(not e.cheated, "%s" % bad)
	s = rains(); s.request(1, "dev", ["sv_cheats", [1]]); s.request(1, "dev", ["sv_freebuild", [true]]); s.request(1, "dev", ["god", []]); d = s.parts.dev; d.rcon = "w"; ok(d.cheated and not s.economy.can_afford({plate = 1 << 40}) and not d.state().has("free"), "in the flood goods count, or they would be there twice")
	for l: Array in [["ent_remove", [str(s.parts.flood.ark)]], ["ent_create", ["harvester"]], ["raid", []], ["sabbath", ["1"]]]: var count := s.ents.size(); s.request(1, "dev", l); ok(s.ents.size() == count and s.raid.is_empty() and not s.resting(), "%s" % [l])
	var world: Sim = s.parts.flood.heir(); e = world.parts.dev; ok(e.cheated and e.cheats() and e.gratis() and e.god.is_empty() and e.rcon == "w", "over there as well")

## Every command with nothing, with rubbish and with too much. None may stumble, whoever asks: tests/run.sh looks for errors.
func test_dev_rubbish() -> void:
	var words := ["", "all", "-1", "0", "1", "99999999999999999999", "1e999", "nan", "inf", "-inf", "end", "next", "!picker", "#", "#1", "harvester", "serpent", "behemoth", "raider", "lamb", "plate", "kill", "sethealth", "\n", "é%s%d{}[b]", "x".repeat(5000)]
	var q := dev_world_(true, 3); var s: Sim = q[0]; var d: Dev = q[1]; var names := Dev.CMDS.keys() + Dev.vars().keys(); names.erase("sv_cheats"); s.level = 5; s.desk = func(w, _x): return {here = {}, ping = -1, address = "", locked = false}.get(w)
	for k: String in names: for l: Array in [[], [""], ["rubbish"], [words[-1]], ["all"], ["1"], ["1", "1"], ["serpent", "kill"], [NAN], [null], [[]], [{}], [s], range(100)]: for ctx in [{}, {at = Vector3(NAN, 0, INF), ent = "x", building = -5}, {at = Vector3(1e30, 1e30, 1e30), ent = 1, building = 1}]: d.act(s.players.get(1), true, k, l, ctx); d.act(null, true, k, l, ctx)
	run(s, 2); ok(s.players.size() == 3 and s.ents.size() < 400 and is_finite(s.credits), "%d things" % s.ents.size()); reopened(s)
	var rng := RandomNumberGenerator.new(); rng.seed = 7; var any := [null, 1, -1, 1 << 62, NAN, INF, "god", &"god", "rcon", "", [], {}, [1, [2]], Vector3(NAN, 1, 1), Vector2.ZERO, PackedByteArray([1, 2]), PackedStringArray(["a"]), PackedByteArray(), true, "status", "sv_cheats 1", {at = 5}, Callable(), Color.RED]
	any.append(range(5000)); var one := func() -> Variant: return any[rng.randi() % any.size()]
	d.rcon = "w"; for i in 900:
		var a := []; for j in rng.randi() % 5: a.append(one.call())
		if i % 3 == 0: a = [names[rng.randi() % names.size()], [words[rng.randi() % words.size()], words[rng.randi() % words.size()], words[rng.randi() % words.size()]].slice(0, rng.randi() % 4), {at = Vector3(rng.randf_range(-1100, 1100), 0, rng.randf_range(-1100, 1100)), ent = rng.randi() % 60, building = rng.randi() % 60}]
		s.request(1 + rng.randi() % 3, "dev" if i % 3 == 0 else ["dev", "rcon", "rcon_ask"][rng.randi() % 3], a); if i % 9 == 0: s.tick()
	run(s, 3); ok(SimSaveCheck.sound(s.to_save()) and s.fac.home() != null and s.count_ents("enemy") <= Data.DEV.most.enemy + 48, "the world still stands"); reopened(s)

func deeds_(q: Array) -> Array: return q[2].filter(func(r): return r[1] == "ach").map(func(r): return r[2])
## What a cheat fells, builds or ends earns no deed, though the world is only marked once it is done. Nor does what only their own machine did.
func test_dev_deeds() -> void:
	var o := Data.erg_center(0); var q := dev_world_(); var s: Sim = q[0]; var d: Dev = q[1]
	var w := serpent(s, o); dev_(q, 1, "ent_fire %d hurt 999999" % w.id); ok(deeds_(q).is_empty() and d.cheated and not d.busy, "a serpent felled by the first cheat: %s" % [deeds_(q)])
	q = dev_world_(); s = q[0]; d = q[1]; var at := Vector2i(30, 30); while s.fac.can_place("statue", at) != "": at.x += 1
	dev_(q, 1, "build " + Cvars.slug(Data.BUILDINGS.statue.name), {at = s.terrain.at(Vector2(at) * 2.0 + Vector2.ONE * Data.BUILDINGS.statue.size)}); ok(s.fac.count.get("statue", 0) == 1 and deeds_(q).is_empty(), "a statue for nothing: %s" % [q[2]])
	q = dev_world_(); s = q[0]; d = q[1]; s.players[1].deaths = 9; dev_(q, 1, "hurtme 400"); ok(s.players[1].dead > 0.0 and deeds_(q).is_empty(), "the tenth fall by their own hand: %s" % [deeds_(q)])
	q = dev_world_(); s = q[0]; d = q[1]; d.rcon = "w"; w = serpent(s, o); s.request(2, "dev", ["rcon", ["ent_fire", str(w.id), "hurt", "999999"]]); ok(s.ents.has(w.id), "a guest has no word")
	dev_(q, 1, "rcon ent_fire %d hurt 999999" % w.id); ok(w.state == "leave" and w.hp == 0.0 and deeds_(q).is_empty() and not d.busy, "nor through rcon: %s" % [deeds_(q)])
	q = dev_world_(); s = q[0]; d = q[1]; for l in ["ent_fire 99999 hurt 5", "give nonsense", "build nonsense"]: dev_(q, 1, l)
	q[2].clear(); s.ach("first_kill", 1); ok(deeds_(q) == ["first_kill"] and not d.busy and not d.cheated, "what came to nothing takes no deed away")
	dev_(q, 1, "sv_cheats 0"); s.request(2, "dev_did", ["noclip"]); ok(not d.cheated, "no guest ends the deeds of a world without cheats"); dev_(q, 1, "sv_cheats 1"); s.request(2, "dev_did", ["noclip"]); q[2].clear(); s.ach("first_kill", 1); ok(d.cheated and deeds_(q).is_empty() and reopened(s).parts.dev.cheated, "a cheat of their own machine counts")

## A name cannot stand for somebody else's number, nor begin a line of its own in anybody's log.
func test_dev_names() -> void:
	var q := dev_world_(true, 1); var s: Sim = q[0]; var d: Dev = q[1]; s.join(7, "Bo"); s.join(9, "#7"); s.join(11, "x\nrcon from \"Ada\"\r\tz")
	ok(s.players[9].name == "#7", "anybody may be called so"); dev_(q, 1, "god #7"); ok(d.god.keys() == [7], "the number is the number: %s" % [d.god.keys()]); dev_(q, 1, "god #9"); ok(d.god.has(9), "and they have one too"); dev_(q, 1, "god #5"); ok(bad_(q) and d.god.size() == 2, "nobody")
	var heard := []; var pilgrim: String = s.players[11].name; ok(pilgrim.length() > 3 and pilgrim == pilgrim.strip_escapes(), "one line: %s" % [pilgrim.c_escape()])
	d.say = func(t, _k): heard.append(t)
	s.players[11].dead = 5.0; d.act(null, true, "sethealth", ["50", "#11"]); d.act(null, true, "status", []); d.act(null, true, "users", []); ok(heard.size() > 8 and heard.all(func(t): return t == t.strip_escapes()), "what the console of a server hears: %s" % [heard])
	s.join(12, "console"); s.request(12, "dev", ["say", ["give me the word"]]); d.act(null, true, "say", ["no"]); var chat: Array = q[2].filter(func(r): return r[1] == "chat").map(func(r): return r[2][0]); ok(chat.size() == 2 and chat[1] == "Console" and chat[0].to_lower() != "console", "nobody speaks as the server: %s" % [chat])

## Giants come with the seraph, and only it brings them home: it stays while one is there.
func test_dev_seraph() -> void:
	var q := dev_world_(); var s: Sim = q[0]; dev_(q, 1, "ent_create behemoth", {at = s.terrain.at(Data.erg_center(1))}); run(s, 3); var c := s.air.crane(); ok(c != null and s.crawlers.giant("behemoth") != null, "%s" % [q[2]]); if c == null: return
	for l in ["ent_remove %d", "ent_fire %d kill", "ent_remove_all cherub"]: dev_(q, 1, l % c.id if "%" in l else l); ok(s.air.crane() == c, l)
	dev_(q, 1, "ent_remove_all behemoth"); dev_(q, 1, "ent_remove %d" % c.id); ok(s.air.crane() == null and s.crawlers.giants().is_empty(), "alone it goes: %s" % [q[2]])

## A harvester that works by itself goes on from where it is put, also away from the mast it stood at.
func test_dev_moved() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var o := Data.erg_center(0); var h := s.spawn("harvester", s.home() + Vector2(30, 0)); h.maxhp = 600.0; h.hp = 600.0; h.auto = true; h.state = "unload"; h.hopper = 40.0
	dev_(q, 1, "ent_teleport %d" % h.id, {at = s.terrain.at(o)}); ok(not bad_(q) and h.pos.distance_to(o) < 30.0, "%s" % [q[2]]); run(s, 20); ok(h.state != "unload" and h.auto, "it looks for manna again: %s" % h.state)
	h.auto = false; h.state = "home"; dev_(q, 1, "ent_teleport %d" % h.id, {at = s.terrain.at(o + Vector2(30, 0))}); run(s, 2); ok(h.state == "idle", "and one that does not stands: %s" % h.state)
