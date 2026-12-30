class_name Saves extends RefCounted
## Saves, their copies and which of them to open. native/src/saves.rs puts them on disk. See docs/ARCHITECTURE.md, "Saves".
## An object of this class writes one save at a time. The static part lists and opens them.

static var dir := "user://saves/"
static var gap := 60   ## seconds between two copies at least
enum { IDLE, BUSY, DONE }
var error := ""
var _disk := NativeSaves.new(); var _task := -1; var _pack := []; var _to := ""; var _meta := PackedByteArray()

static func _os(p: String) -> String: return ProjectSettings.globalize_path(p)
## A name that is a whole path, "user://online/ID", lies there and not among the player's own: the copy of a world that lives on the site.
static func file(n: String) -> String: return (n if n.begins_with("user://") else dir + n) + ".sav"
static func shelf(n: String) -> String: return n + "/" if n.begins_with("user://") else dir + "backups/" + n + "/"

# ---------------------------------------------------------------- writing
## The world is copied at once, between two ticks. Packing and writing happen elsewhere and need nothing from the game.
## staying: whose place and pack are kept for them, because the world goes on with them, see Sim.to_pass.
func start(s: Sim, n: String, staying := []) -> void:
	finish(); var d := _whole(s, staying).duplicate(true); var b := s.fac.capture(); _to = n; _meta = var_to_bytes({v = Data.VERSION, format = Sim.FORMAT, time = s.time, part = s.spice.fraction()})
	_task = WorkerThreadPool.add_task(func(): d.buildings = Factory.rows(b); var raw := var_to_bytes(d); _pack = [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)])
static func _whole(s: Sim, staying: Array) -> Dictionary: return s.to_save(false) if staying.is_empty() else s.to_pass(staying, false)   # without the buildings, `start` adds them
## Call every frame. DONE comes once per save, then error says how it went, empty is good.
func poll(wait := false) -> int:
	if _to == "": return IDLE
	if _task >= 0:
		if not wait and not WorkerThreadPool.is_task_completed(_task): return BUSY
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _disk.start(_os(file(_to)), _os(shelf(_to)), _pack[0], _meta, _pack[1], gap); _pack = []
	if not wait and _disk.busy(): return BUSY
	error = _disk.finish(); _to = ""; return DONE
func finish() -> String: return "" if poll(true) == IDLE else error
func writing() -> bool: return _to != ""
## False when another running game has this save open.
func claim(n: String) -> bool: return _disk.lock(_os(shelf(n).trim_suffix("/") + ".lock"))
func release() -> void: finish(); _disk.unlock()
## A name nothing is saved under yet, so that a new expedition never replaces an old one. It is ours afterwards.
func fresh(n: String) -> String:
	n = n.validate_filename().strip_edges().left(60).trim_suffix("."); if n == "": n = "Expedition"
	var r := n; var i := 2
	while exists(r) or not claim(r): r = "%s %d" % [n, i]; i += 1
	return r

## This world a second time, as a save of its own under a name nothing is saved under yet, and opened once to see that it is good. That first one stays, however long somebody plays on in it. The world itself goes on under its own name. "" or what went wrong. `kept_as` then says which name it was.
static func aside(s: Sim, n: String) -> String:
	var w := Saves.new(); var to := w.fresh(n); w.start(s, to); var why := w.finish()
	if why == "":
		var r := Saves.open(to); why = r.get("error", r.get("note", "")); var o: Sim = r.get("sim")
		if why == "" and (o.seed != s.seed or o.planet != s.planet or o.time != s.time or o.fac.all.size() != s.fac.all.size()): why = "That save is damaged"
		if o: o.forget()
		if why == "" and not NativeSaves.seal(_os(file(to)), _os(shelf(to))): why = "No second copy could be written"
	if why == "": s.kept_as = to
	w.release(); return why

# ---------------------------------------------------------------- finding
static func exists(n: String) -> bool: return FileAccess.file_exists(file(n)) or not copies(n).is_empty()
static func _entry(n: String, f: String, at: int) -> Dictionary:
	var m = bytes_to_var(NativeSaves.peek(_os(f))) if NativeSaves.peek(_os(f)).size() >= 4 else null
	return {name = n, file = f, at = at, time = float(m.time) if m is Dictionary and m.has("time") else -1.0, v = str(m.get("v", "")) if m is Dictionary else ""}
## Every expedition, last played first. One whose file is gone is listed as long as it has a copy.
static func list() -> Array:
	var r := []; var seen := {}
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray(): if f.ends_with(".sav"): var n := f.trim_suffix(".sav"); seen[n] = true; r.append(_entry(n, dir + f, FileAccess.get_modified_time(dir + f)))
	for n in DirAccess.get_directories_at(dir + "backups") if DirAccess.dir_exists_absolute(dir + "backups") else PackedStringArray():
		if not seen.has(n): var c := copies(n); if c.size() > 0: r.append(c[0])
	r.sort_custom(func(a, b): return a.at > b.at); return r
## Copies of one expedition, newest first.
static func copies(n: String) -> Array:
	var r := []; if not DirAccess.dir_exists_absolute(shelf(n)): return r
	for f in DirAccess.get_files_at(shelf(n)): if f.ends_with(".sav") and not f.contains("-damaged"): r.append(_entry(n, shelf(n) + f, int(f)))
	r.sort_custom(func(a, b): return a.at > b.at); return r

# ---------------------------------------------------------------- opening
## {sim, note} or {error}. copy: the file of a copy the player chose. Without one it takes the newest that can be read.
static func open(n: String, copy := "") -> Dictionary:
	var main := file(n); var tries := [copy] if copy != "" else [main] + copies(n).map(func(c): return c.file); var why := ""
	for f in tries:
		var r := _open(f)
		if r.has("sim"):
			if (f == copy or (f == main and (r.v != Data.VERSION or r.format < Sim.FORMAT))) and not NativeSaves.read(_os(main)).is_empty(): NativeSaves.pin(_os(main), _os(shelf(n)))   # what this one replaces stays, whatever comes. So does the last one that an older game can read
			elif r.format < Sim.FORMAT: NativeSaves.pin(_os(f), _os(shelf(n)))   # also when that is a copy, because the main file is damaged or gone
			if f != main and copy == "": r.note = "The last save was %s. This one is from %s." % ["damaged" if FileAccess.file_exists(main) else "missing", when(int(f.get_file()))]
			return r
		if r.newer: return {error = "That save needs a newer version of the game"}   # an older copy would quietly throw progress away
		if why == "": why = "That save is damaged" if FileAccess.file_exists(f) else "That save is missing"
	return {error = why}
## The file as it is, or that of the newest copy if it cannot be read: for the site, see Online.
static func bytes(n: String) -> PackedByteArray:
	for f: String in [file(n)] + copies(n).map(func(c): return c.file): if FileAccess.file_exists(f) and not NativeSaves.read(_os(f)).is_empty(): return FileAccess.get_file_as_bytes(f)
	return PackedByteArray()
## Such bytes as a save of our own, under this name or the next one that is free. Says which, or "".
static func keep(n: String, b: PackedByteArray) -> String:
	var w := Saves.new(); n = w.fresh(n); var t := file(n) + ".in"; DirAccess.make_dir_recursive_absolute(dir); var f := FileAccess.open(t, FileAccess.WRITE); if f: f.store_buffer(b); f.close()
	var r := NativeSaves.read(_os(t)) if f else []; if f: DirAccess.remove_absolute(t)
	var why := "damaged"; if r.size() > 2: w._disk.start(_os(file(n)), _os(shelf(n)), r[0], r[1], r[2], gap); why = w._disk.finish()
	w.release(); return n if why == "" else ""
## What such bytes say of themselves: {v, format, time}, {} if a single bit is wrong. Older ones do not name their format outside, so they are looked into.
static func about(b: PackedByteArray) -> Dictionary:
	var r := NativeSaves.parts(b); if r.size() < 3: return {}
	var m = bytes_to_var(r[1]) if r[1].size() >= 4 else null; if not m is Dictionary: m = {}
	if not m.get("format") is int:
		if r[0] <= 0 or r[0] > 1 << 28: return {}
		var d = bytes_to_var(r[2].decompress(r[0], FileAccess.COMPRESSION_ZSTD)); if not d is Dictionary or not d.get("format") is int: return {}
		m.format = d.format; m.time = d.get("time", 0.0)
	return {v = str(m.get("v", "")), format = m.format, time = float(m.get("time", 0.0))}
## Such bytes in the place of the save of this name. hold: that one stays for good among the copies, for nobody else has it. "" or what went wrong.
static func replace(n: String, b: PackedByteArray, hold := false) -> String:
	var r := NativeSaves.parts(b); if r.size() < 3: return "That save is damaged"
	var w := Saves.new(); if not w.claim(n): return "That expedition is already running in another window"
	var why := "" if not hold or not FileAccess.file_exists(file(n)) or NativeSaves.seal(_os(file(n)), _os(shelf(n))) else "No second copy could be written"
	if why == "": w._disk.start(_os(file(n)), _os(shelf(n)), r[0], r[1], r[2], gap); why = w._disk.finish()
	w.release(); return why
## Such bytes among the copies of a save, for good. at: when they were written. False if the disk does not take them.
static func shelve(n: String, b: PackedByteArray, at: int) -> bool: return NativeSaves.shelve(b, _os(shelf(n)), at)
static func _open(f: String) -> Dictionary:
	var bad := {newer = false}; var r := NativeSaves.read(_os(f)); if r.size() < 3 or r[0] <= 0 or r[0] > 1 << 28: return bad
	var b: PackedByteArray = r[2].decompress(r[0], FileAccess.COMPRESSION_ZSTD); if b.size() != r[0]: return bad
	var d = bytes_to_var(b); if d is Dictionary and d.get("format") is int and (d.format > Sim.FORMAT or Sim.strange(d)): return {newer = true}
	if not Sim.sound(d): return bad
	var s = Sim.from_save(d); var m = bytes_to_var(r[1]) if r[1].size() >= 4 else {}
	return {sim = s, note = "", newer = false, format = d.get("format", 0), v = m.get("v", "") if m is Dictionary else ""} if s is Sim else bad

## A time of day for today, with the date for older ones.
static func when(at: int) -> String:
	var off := int(Time.get_time_zone_from_system().bias) * 60; var t := Time.get_datetime_dict_from_unix_time(at + off); var now := int(Time.get_unix_time_from_system()) + off; var days := now / 86400 - (at + off) / 86400
	var hm := "%d:%02d" % [t.hour, t.minute]; if days == 0: return hm
	return "yesterday %s" % hm if days == 1 else "%d %s %s" % [t.day, ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][t.month - 1], hm if days < 300 else str(t.year)]
