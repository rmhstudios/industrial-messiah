extends "res://tests/view_spec.gd"
## What a player can report or lets be sent: crashes, faults and how smoothly it ran.

# ---------------------------------------------------------------- the game keeps itself up to date. With real files and a real build: tests/update.sh
func test_report_names_nobody() -> void:
	var t := "at C:\\Users\\Ada Byron\\AppData\\x.log and /home/ada/saves, /Users/ada.b/Library, calling 192.168.1.20:24545, or [2001:db8:0:1::7]. Driver 31.0.15.3623, 2027-01-01T21:00:42 UTC, 0.6.3"
	var p := Report.plain(t); for w in ["Ada\\", "ada/", "ada.b", "192.168", "2001:db8"]: ok(not w in p, "%s is out: %s" % [w, p])
	for w in ["AppData\\x.log", "/saves", "/Library", ":24545", "31.0.15.3623", "21:00:42", "0.6.3"]: ok(w in p, "%s stays: %s" % [w, p])
	var me := OS.get_environment("USER"); OS.set_environment("USER", "ilyra.b"); ok(Report.plain("so Ilyra.B says, ilyraxb too") == "so USER says, ilyraxb too", "nor the name of the user: " + Report.plain("so Ilyra.B says, ilyraxb too")); OS.set_environment("USER", me)
	ok("[...]" not in Report.text("no such line") and "preset = " in Report.text("no such line"), "without a log it still says what it can")
func test_report_file() -> void:
	var to := "user://report_test/"; var save := to + "Eden.sav"; DirAccess.make_dir_recursive_absolute(to); _put_file(save, "a garden")
	for with in ["", save]:
		var r := Report.pack("what happened", with, to); ok(not r.has("error"), str(r)); var z := ZIPReader.new(); ok(z.open(r.at) == OK and z.read_file("report.txt").get_string_from_utf8() == "what happened" and z.get_files().size() == (1 if with == "" else 2), "%s" % z.get_files())
		if with != "": ok(z.read_file("Eden.sav").get_string_from_utf8() == "a garden", "the save as it is")
		z.close(); DirAccess.remove_absolute(r.at)
	DirAccess.remove_absolute(save); DirAccess.remove_absolute(to)
## A game that ends says so. One that breaks off leaves its file behind, and only the next one tells of it.
func test_broke_off() -> void:
	var at := "user://running_test/"; Report.begin("one", at); ok(Report.broke.is_empty() and DirAccess.get_files_at(at).size() == 1, "nothing before the first")
	ok(Report.left(at).is_empty() and DirAccess.get_files_at(at).size() == 1, "one that still runs is left alone"); Report.end(); ok(DirAccess.get_files_at(at).is_empty(), "it ended by itself")
	_put_file(at + "77-1", "gone"); Report.begin("two", at); ok(Report.broke == {line = "gone"}, "that one broke off: %s" % Report.broke); Report.end(); Report.begin("three", at); ok(Report.broke.is_empty(), "told once"); Report.end(); DirAccess.remove_absolute(at)
const BROKEN := """Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org
Vulkan 1.4.354 - Forward+ - Using Device #0: NVIDIA - NVIDIA GeForce RTX 3060

23:59:33 GAME 0.6.4 of 0123abcde, 2027-01-01T23:59:33 UTC, Windows 10.0.19045, AMD Ryzen 5, 3600, 12 cores, 16 GB
23:59:34 GAME driver 31.0.15.3623 x
23:59:34 GAME preset High, automatic
ERROR: cannot load user://saves/Ada's Nod.sav for 'Ada Byron', key "amt" on a base object of type 'Dictionary' near C:\\Users\\ada\\x
   at: push_error (core/variant/variant_utility.cpp:1024)
   GDScript backtrace (most recent call first):
       [0] _open (res://scripts/saves.gd:3)
       [1] go (res://scripts/client/menu.gd:5)
00:01:02 ERROR SAVE Nod could not be written
SCRIPT ERROR: Cannot call method 'close' on a null value.
          at: go (res://a.gd:5)
SCRIPT ERROR: Cannot call method 'close' on a null value.
          at: go (res://a.gd:5)
00:01:33 GAME menu
"""
## A crash report holds what the site takes and nothing that says who it was.
func test_tell_crash() -> void:
	var b := Tell.report(BROKEN, "", "broke", ["Ada Byron", "Nod"]); var l: String = BROKEN.split("\n")[3].substr(14); ok(Tell.report(BROKEN, l, "broke", ["Ada Byron", "Nod"]) == b and Tell.report("", "junk", "broke") == {}, "known by its first line")
	ok([b.version, b.commit, b.os, b.processor, b.graphics, b.driver, b.preset, b.kind, b.seconds] == ["0.6.4", "0123abcde", "Windows 10.0.19045", "AMD Ryzen 5, 3600", "NVIDIA - NVIDIA GeForce RTX 3060", "31.0.15.3623 x", "High", "broke", 120], str(b))
	ok(b.errors.size() == 2 and b.errors[0].at == ["push_error (core/variant/variant_utility.cpp:1024)", "[0] _open (res://scripts/saves.gd:3)", "[1] go (res://scripts/client/menu.gd:5)"] and b.errors[1] == {text = "Cannot call method 'close' on a null value.", at = ["go (res://a.gd:5)"]}, "each error once, with where: %s" % [b.errors])
	var t := JSON.stringify(b).to_lower(); for w in ["ada", "byron", "nod"]: ok(w not in t, "%s is out: %s" % [w, b.errors[0].text]); ok('"amt" on a base object of type \'Dictionary\'' in b.errors[0].text, "words of the code stay: " + b.errors[0].text)
	var long := "\n".join(BROKEN.split("\n").slice(0, 6)) + "\n"; for i in 40: long += "ERROR: %d %s\n" % [i, "ä".repeat(400)] + "   at: %s\n".repeat(30) % range(30).map(func(k): return "%d%s" % [k, "x".repeat(300)])
	b = Tell.report(long, "", "error"); ok(JSON.stringify(b).to_utf8_buffer().size() <= 32768 and b.errors.size() > 3 and b.errors.all(func(e): return e.text.length() <= 300 and e.at.size() <= 30 and e.at.all(func(c): return c.length() <= 200)), "no more than the site takes: %d" % b.errors.size())
## What waits goes out once, stays if the line is dead, and goes unsent once the switch is off.
func test_tell_sends() -> void:
	var box := "user://tell_test/"; var t := TCPServer.new(); t.listen(0, "127.0.0.1"); var at := {tls = false, host = "127.0.0.1", port = t.get_local_port()}; var was := [Settings.v.crashes, Settings.v.statistics]
	ok(not Settings.DEFS.crashes[3] and not Settings.DEFS.statistics[3] and not Tell.on("crashes"), "nobody sends anything unasked"); Settings.v.statistics = true; Settings.v.crashes = false
	var s := Tell.session(754.0, 61, 38, 9, 2, {reach = 90.4}); ok(s.minutes == 13 and s.crew == 8 and s.guide == [{step = "reach", at = 90}] and s.keys().map(str) == ["version", "commit", "os", "preset", "minutes", "fps", "slow", "crew", "planet", "guide"], str(s))
	for i in 12: Tell.put("statistics", s, box)
	Tell.put("crashes", {}, box); ok(DirAccess.get_files_at(box).size() == 11, "no more than ten wait")
	var asked := []; var serve := func(code: String) -> void:
		var end := Time.get_ticks_msec() + 30000   # by the clock: without a picture thousands of frames go by while the thread that asks waits for its turn
		while Time.get_ticks_msec() < end:
			if t.is_connection_available():
				var c := t.take_connection(); var h := ""
				while not h.ends_with("}"):
					c.poll(); var count := c.get_available_bytes()
					if count > 0: h += c.get_utf8_string(count)
					else: await get_tree().process_frame
				asked.append(h); c.put_data(("HTTP/1.1 %s\r\nContent-Length: 0\r\n\r\n" % code).to_utf8_buffer())
			if not Tell._busy and asked: return
			await get_tree().process_frame
	Tell.flush(at, box); await serve.call("503 No"); ok(asked.size() == 1 and DirAccess.get_files_at(box).size() == 10, "the site is away: %d asked, all wait" % asked.size()); ok(asked[0].begins_with("POST /api/game/play HTTP/1.1") and JSON.parse_string(asked[0].get_slice("\r\n\r\n", 1)).minutes == 13 and "cookie" not in asked[0].to_lower() and "authorization" not in asked[0].to_lower(), asked[0].left(300))
	asked.clear(); Tell.flush(at, box); await serve.call("204 No Content"); ok(asked.size() == 10 and DirAccess.get_files_at(box).is_empty(), "then each once: %d, %s" % [asked.size(), DirAccess.get_files_at(box)])
	Settings.v.crashes = was[0]; Settings.v.statistics = was[1]; DirAccess.remove_absolute(box)
func test_how_smooth() -> void:
	var p := Smooth.new(); for i in 900: p.count(16.6)
	ok(p.line() == "", "fifteen seconds say nothing: " + p.line()); for i in 980: p.count(16.6)
	for i in 20: p.count(40.0)
	for i in 2: p.count(900.0)
	ok(p.line().begins_with("ran 33 s at ") and p.line().ends_with("the slowest 1 in 100 at 25, 2 pictures took over 50 ms"), p.line()); p.tell(); ok(p.line() == "", "then from the start"); p.free()
## After a fault in the Rust core the player is told once, and the save from before it stays for good.
func test_fault_told() -> void:
	var w := world(true); await frames(2); var dir := Saves.dir; var temp: bool = Settings.temp; var name_: String = Net.save_name; Settings.temp = false; Saves.dir = "user://test_fault_%d/" % OS.get_process_id(); Net.save_name = "Fault"; Net._faults = 0
	var held := func() -> int: return Saves.copies("Fault").filter(func(c): return "-first" in c.file).size()
	ok(Net.save_now() == "" and held.call() == 0, "saved, and nothing is held"); Engine.print_error_messages = false; _at_fault([]); Engine.print_error_messages = true; w.hud._faulty = false; for x in w.hud.toasts.get_children(): x.free()
	await frames(3); ok(w.hud.toasts.get_child_count() == 1, "told once: %d" % w.hud.toasts.get_child_count()); Net.sim.credits += 5.0; ok(Net.save_now() == "" and held.call() == 1, "the one from before is"); Net.sim.credits += 5.0; ok(Net.save_now() == "" and held.call() == 1, "and no other")
	OS.execute("rm", ["-rf", ProjectSettings.globalize_path(Saves.dir)]); Saves.dir = dir; Settings.temp = temp; Net.save_name = name_; leave(w)
func _at_fault(back: Array) -> void: back.append(NativeFaults.cause())
