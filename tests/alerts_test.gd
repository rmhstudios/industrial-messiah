extends SceneTree
## godot --headless --path . -s tests/alerts_test.gd: low and high marks of goods, see the part `alerts`. tests/run.sh runs it with the unit tests.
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


func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func crew_(names: Array) -> Array:   # [a sim, what it said: [message, data, to whom]]
	var s := Sim.new(5); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 0
	for t in Data.TECHS: s.techs[t] = true
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.level = 3
	var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for i in names.size(): s.join(i + 1, names[i])
	return [s, said]
func told_(said: Array, what: String) -> Array: return said.filter(func(q): return q[0] == what)
func toasts_(said: Array) -> Array: return told_(said, "toast").map(func(m): return m[1][0]).filter(func(t): return " left" in t or "in the stores" in t)
func again_(s: Sim) -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))

func test_alert_low() -> void:
	var c := crew_(["A", "B"]); var s: Sim = c[0]; var said: Array = c[1]; s.storage.plate = 500; s.request(2, "alert", ["plate", 100, 0]); ok(told_(said, "alerts") == [["alerts", {plate = [100, -1]}, 0]], "all know: %s" % [told_(said, "alerts")]); run(s, 2.0); said.clear()
	s.storage.plate = 99; run(s, 3.0); ok(toasts_(said).size() == 1 and "99" in toasts_(said)[0], "once: %s" % [toasts_(said)]); s.storage.plate = 101; run(s, 2.0); s.storage.plate = 98; run(s, 2.0); ok(toasts_(said).size() == 1, "not again for a hair's breadth"); s.storage.plate = 120; run(s, 2.0); s.storage.plate = 90; run(s, 2.0); ok(toasts_(said).size() == 2, "but once it had recovered")
func test_alert_high() -> void:
	var c := crew_(["A"]); var s: Sim = c[0]; var said: Array = c[1]; s.request(1, "alert", ["plate", 0, 300]); run(s, 2.0); s.storage.plate = 299; run(s, 2.0); ok(toasts_(said).is_empty(), "not yet"); s.storage.plate = 300; run(s, 3.0); ok(toasts_(said).size() == 1, "%s" % [toasts_(said)]); s.request(1, "alert", ["sand", 0, 1 << 50]); s.storage.sand = s.hub_cap(); run(s, 2.0); ok(toasts_(said).size() == 2, "full is full, however high the mark")
func test_alert_nonsense() -> void:
	var c := crew_(["A"]); var s: Sim = c[0]; var A = s.parts.alerts; for a in [[], ["plate"], ["plate", 1], ["none", 1, 2], ["plate", 5, 5], ["plate", 9, 5], ["plate", "1", 2], ["plate", 1.5, 2], [7, 1, 2], ["plate", 1, 2, 3]]: s.request(1, "alert", a)
	ok(A.marks.is_empty(), "%s" % [A.marks]); s.request(1, "alert", ["plate", -5, 0]); ok(A.marks.is_empty(), "none is none"); s.request(1, "alert", ["plate", 5, 10]); s.request(1, "alert", ["plate", 0, 0]); ok(A.marks.is_empty(), "taken off")
func test_alert_saved() -> void:
	var c := crew_(["A"]); var s: Sim = c[0]; s.storage.plate = 500; s.request(1, "alert", ["plate", 100, 900]); s.storage.plate = 50; run(s, 2.0); var a := again_(s); var said := []; a.emit = func(m, d, to = 0): said.append([m, d, to])
	ok(a.parts.alerts.marks == {plate = [100, 900]}, "there again"); a.join(1, "A"); run(a, 2.0); ok(toasts_(said).filter(func(t): return "left" in t).is_empty(), "nobody is told twice: %s" % [toasts_(said)]); ok(a.welcome(1).parts.alerts == {marks = {plate = [100, 900]}}, "told to who comes in")
	for bad in [{marks = 5}, {marks = {plate = [1]}}, {marks = {plate = [1, "x"], none = [1, 2]}, side = 7}]: a.parts.alerts.take(bad); ok(a.parts.alerts.marks.is_empty(), "a broken save has none")
