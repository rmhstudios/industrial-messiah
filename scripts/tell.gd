class_name Tell
## What the game tells RMH Studios about itself, each behind a switch of its own that is off until the player turns it on: reports of crashes and errors,
## and statistics of a session. docs/game-reports.md in the site's repo says what the site takes and how long it keeps it. Both sides and the page "When something goes wrong" in the wiki change together.
## Neither holds a name, a world, an account, an address or an id. What is to be sent lies in BOX first, as one file each, so nothing waits for the line:
## it goes out when the menu is there.

const BOX := "user://unsent/"; const MOST := 10   ## of one kind. What is older goes
const PATHS := {crashes = "/api/game/reports", statistics = "/api/game/play"}   ## the setting -> where to
const ROOM := 32000; const ERRORS := 20; const CALLS := 12   ## bytes of a report, and what may be in it
static var _busy := false

static func on(kind: String) -> bool: return Settings.v[kind] and not Settings.temp
static func put(kind: String, body: Dictionary, box := BOX) -> void:
	DirAccess.make_dir_recursive_absolute(box); var f := FileAccess.open(box + "%s-%016d.json" % [kind, Time.get_unix_time_from_system() * 1000000.0], FileAccess.WRITE); if f == null: Note.warn("TELL", "cannot keep what is to be sent: " + error_string(FileAccess.get_open_error())); return
	f.store_string(JSON.stringify(body)); f.close(); var l := _waiting(kind, box); for n in l.slice(0, maxi(0, l.size() - MOST)): DirAccess.remove_absolute(box + n)
static func _waiting(kind: String, box: String) -> Array: var l: Array = Array(DirAccess.get_files_at(box)).filter(func(n: String): return n.begins_with(kind + "-")) if DirAccess.dir_exists_absolute(box) else []; l.sort(); return l
## Everything that waits, one after the other. What the site took or never will take is gone, the rest waits for the next time.
## Each file is taken away before it is sent: two games on one computer must not both send it.
static func flush(at: Dictionary, box := BOX) -> void:
	if _busy or Settings.temp and box == BOX: return
	_busy = true
	for kind: String in PATHS:
		for n: String in _waiting(kind, box):
			var t := FileAccess.get_file_as_string(box + n); DirAccess.remove_absolute(box + n); if t == "" or not Settings.v[kind]: continue
			var a := Errand.send(at, HTTPClient.METHOD_POST, PATHS[kind], PackedStringArray(["Content-Type: application/json"]), t.to_utf8_buffer(), 4096); await Account.until(a.done, 20000)
			if a.done() and a.code == 204: Note.info("TELL", "sent to RMH Studios: " + t); continue
			Note.warn("TELL", "%s: %s" % [PATHS[kind], a.why()])
			if a.done() and a.code in [400, 413]: continue
			a.stop(); var f := FileAccess.open(box + n, FileAccess.WRITE); if f: f.store_string(t); f.close()
			_busy = false; return
	_busy = false

# ---------------------------------------------------------------- a crash, or errors in a game that ended by itself
static func crash(line: String) -> void: var b := report(Report.log_of(line), line, "broke", all_names()) if on("crashes") else {}; if b: put("crashes", b)
## The errors of this game, when it ends.
static func errors() -> void:
	if not on("crashes"): return
	var b := report(Report.log_of(), "", "error", all_names()); if b and b.errors: put("crashes", b)
## Whoever this computer knows by name: the player, their worlds and the crews in them.
static func all_names() -> Array:
	var r := [Settings.profile.name]
	for s: Dictionary in Saves.list(): r.append_array([s.name, s.title]); for q in s.sum.get("who", []): r.append(q[0])
	return r
## Everything comes out of the log, as the game that broke off may have been another version. {} if it is not one of ours. line: its first line, for when there is no log.
static func report(lines: String, line: String, kind: String, names := []) -> Dictionary:
	var first := _find("(?m)^.*\\d\\d:\\d\\d:\\d\\d GAME (\\d+\\.\\d+\\.\\d+(?: of [0-9a-f]+)?.*)$", lines); if line != "": first = line
	var v := RegEx.create_from_string("^(\\d{1,3}\\.\\d{1,3}\\.\\d{1,3})(?: of ([0-9a-f]{1,9}))?").search(first); var p := first.split(", ", false); if v == null or p.size() < 6 + int("not a released build" in first): return {}
	var i := 2 + int("not a released build" in first); var drive := _last("(?m) GAME driver (.+)$", lines)
	var r := {version = v.get_string(1), commit = v.get_string(2), os = _cut(p[i], 80, names), processor = _cut(", ".join(p.slice(i + 1, -2)), 80, names), graphics = _cut(_find("Using Device[^:]*: (.+)", lines), 120, names), driver = _cut(drive, 80, names),
		preset = _cut(_last("(?m) GAME preset ([^,\\n]+)", lines), 20, names), kind = kind, seconds = _ran(lines), errors = _errors(lines, names)}
	while JSON.stringify(r).to_utf8_buffer().size() > ROOM: r.errors.pop_back()
	return r
static func _find(re: String, t: String) -> String: var m := RegEx.create_from_string(re).search(t); return m.get_string(1).strip_edges() if m else ""
static func _last(re: String, t: String) -> String: var l := RegEx.create_from_string(re).search_all(t); return l[-1].get_string(1).strip_edges() if l else ""
## From the first line with a time to the last one. A day longer than that is not seen.
static func _ran(lines_: String) -> int:
	var l := RegEx.create_from_string("(?m)^(\\d\\d):(\\d\\d):(\\d\\d) ").search_all(lines_); if l.size() < 2: return 0
	var at := func(m: RegExMatch) -> int: return int(m.get_string(1)) * 3600 + int(m.get_string(2)) * 60 + int(m.get_string(3))
	return posmod(at.call(l[-1]) - at.call(l[0]), 86400)
## Those of the engine, of our scripts and of the Rust core, each once: [{text, at: [calls]}]. Our own lines stay out, they may say how a world is called.
static func _errors(lines: String, names: Array) -> Array:
	var r := []; var seen := {}; var now := {}
	for l: String in lines.split("\n"):
		var m := RegEx.create_from_string("^(?:SCRIPT |SHADER |USER )?ERROR: (.+)").search(l); var bare := l.strip_edges()
		if m:
			now = {text = _cut(m.get_string(1), 300, names), at = []}; if seen.has(now.text) or r.size() >= ERRORS: now = {}
			else: seen[now.text] = true; r.append(now)
		elif not l.begins_with(" ") and not l.begins_with("\t"): now = {}
		elif now and now.at.size() < CALLS and not bare.begins_with("GDScript backtrace"): var c := _cut(bare.trim_prefix("at: "), 200, names); if c != "" and c.get_slice("] ", 1) not in now.at: now.at.append(c)
	return r
## Without whoever and whatever has a name. What stands in quotes is left only if it looks like a word of the code.
static func _cut(t: String, most: int, names: Array) -> String:
	t = Report.plain(t); t = RegEx.create_from_string("user://(saves|reports)/(?:.*\\.(?:sav|zip|bak|tmp|new)|[^\"':]*)").sub(t, "user://$1/*", true)
	for n: String in names: if n.length() > 1: t = RegEx.create_from_string("(?i)(?<![\\w])" + Report.as_it_is(n) + "(?![\\w])").sub(t, "*", true)
	var word := RegEx.create_from_string("^(?:[A-Za-z_][\\w.]*(?:\\([\\w, ]*\\))?|(?:res|user)://.*|)$"); var out := ""; var from := 0
	for m in RegEx.create_from_string("\"([^\"]*)\"|(?<!\\w)'([^']*)'").search_all(t):
		if not word.search(m.get_string(1) + m.get_string(2)): out += t.substr(from, m.get_start() + 1 - from) + "*"; from = m.get_end() - 1
	t = out + t.substr(from); return t.strip_escapes().strip_edges().left(most)

# ---------------------------------------------------------------- a session
## ran: how long somebody looked at it, in s. steps: of the guide -> playing time, those finished meanwhile.
static func session(ran: float, fps: int, slow: int, crew: int, planet: int, steps: Dictionary) -> Dictionary:
	var g := []; for k: String in steps: g.append({step = k, at = int(steps[k])})
	return {version = Data.VERSION, commit = str(ProjectSettings.get_setting("application/config/commit", "")).left(9), os = "%s %s" % [OS.get_distribution_name(), OS.get_version()], preset = Settings.PRESETS[Settings.preset] if Settings.preset >= 0 else "Custom",
		minutes = clampi(roundi(ran / 60.0), 1, 1440), fps = clampi(fps, 0, 1000), slow = clampi(slow, 0, 1000), crew = clampi(crew, 1, 8), planet = clampi(planet, 1, 100), guide = g.slice(0, 60)}
