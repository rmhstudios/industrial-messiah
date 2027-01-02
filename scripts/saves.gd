class_name Saves extends RefCounted
## Saves, their copies and which of them to open. native/src/saves.rs puts them on disk. See docs/architecture/saves.md, "Saves".
## An object of this class writes one save at a time. The static part lists and opens them.

static var dir := "user://saves/"
static var gap := 180   ## seconds between two copies at least
enum { IDLE, BUSY, DONE }
var error := ""
const MENDED := "A number in this world went wrong. It was set back to what it was at the last save"
const UNFIT := "Something in this world went wrong. Your last save is kept. Leave and open the world again to go on from there"   ## follows "Could not save: "
const REFUSED := "This version could not open that save. It is kept, and another version may open it"
const DAMAGED := "Some things in this save were damaged and are gone. It is kept as it was among the earlier saves."
var _sim: WeakRef; var _staying := []; var _retried := false; var _fault := ""; var _seen := {}   ## of the save on its way. Its world is not held on to
var _disk := NativeSaves.new(); var _of := ""; var _name := ""; var _born := 0; var view := PackedByteArray(); var _task := -1; var _pack := []; var _to := ""; var _meta := PackedByteArray()

# ---------------------------------------------------------------- what a world is called
## The name of a world stands in its save, and a player may type anything. The file has a name of its own: made from that one once, of letters every disk
## can take, and it stays when the world gets another name. In the code a world goes by its file. `title` is what people read.
static var _odd := RegEx.create_from_string("[\\p{Cc}\\p{Cf}\\p{Zl}\\p{Zp}]"); static var _far := RegEx.create_from_string("[^A-Za-z0-9 _()-]")
const RESERVED := "^(con|prn|aux|nul|com[0-9]|lpt[0-9])$"   ## Windows keeps these for itself
## What somebody typed, or what stood in a file from elsewhere, as one line that the site takes too. "" if nothing is left.
static func called(t: Variant) -> String:
	if not t is String: return ""
	var r := " ".join(_odd.sub(t.left(400), "", true).replace("\t", " ").split(" ", false)).strip_edges()
	while r.to_utf16_buffer().size() > 120: r = r.left(-1).strip_edges()
	return r
static func key(t: String) -> String:
	t = " ".join(_far.sub(called(t), "", true).split(" ", false)).left(48).strip_edges(); return "World" if t == "" or RegEx.create_from_string(RESERVED).search(t.to_lower()) else t
## The file of the world that is called so, "" if there is none.
static func named(t: String) -> String:
	if t == t.validate_filename() and exists(t): return t
	for s in list(): if s.title == called(t): return s.name
	return ""
## Such a name, or with a number if another world has it.
static func apart(t: String) -> String:
	t = called(t); if t == "": t = "Expedition"
	var l := list().map(func(s): return s.title); var r := t; var i := 2
	while r in l: r = "%s %d" % [t, i]; i += 1
	return r
## What stands outside of the packed world, for lists: {v, format, time, name, born, at, sum, view}, whatever of it is there.
static func _outside(b: PackedByteArray) -> Dictionary: var m = bytes_to_var(b) if b.size() >= 4 else null; return m if m is Dictionary else {}
static func _day(m: Dictionary, k: String) -> int: return m[k] if m.get(k) is int and m[k] > 0 else 0
## Both go from save to save. An older one does not have them: then the file says the name, and the oldest copy the day.
func _know(s: Sim, n: String) -> void:
	if n.begins_with("user://"): _name = s.save_name   # a world of the site, which has the name
	if n == _of: return
	if _of != "": _name = ""
	_of = n; var m := {}; for f in [file(n)] + copies(n).map(func(c): return c.file): if m.is_empty() and FileAccess.file_exists(f): m = _outside(NativeSaves.peek(_os(f)))
	if called(m.get("name")) != "" and not n.begins_with("user://"): _name = called(m.name)
	elif _name == "": _name = n
	if view.is_empty() and m.get("view") is PackedByteArray: view = m.view
	_born = _day(m, "born"); if _born == 0: _born = entry(n, file(n), int(Time.get_unix_time_from_system())).born

static func _os(p: String) -> String: return ProjectSettings.globalize_path(p)
## A name that is a whole path, "user://online/ID", lies there and not among the player's own: the copy of a world that lives on the site.
static func file(n: String) -> String: return (n if n.begins_with("user://") else dir + n) + ".sav"
static func shelf(n: String) -> String: return n + "/" if n.begins_with("user://") else dir + "backups/" + n + "/"

# ---------------------------------------------------------------- writing
## The world is copied at once, between two ticks. Packing and writing happen elsewhere and need nothing from the game.
## staying: whose place and pack are kept for them, because the world goes on with them, see Sim.saving.to_pass.
## What could not be opened afterwards is never written, see `poll`.
func start(s: Sim, n: String, staying := []) -> void:
	finish(); _know(s, n); _sim = weakref(s); _staying = staying; _to = n; _retried = false; _copy()
func _copy() -> void:
	var s: Sim = _sim.get_ref(); var d := _whole(s, _staying).duplicate(true); var b := s.fac.capture(); _seen = s.saving.numbers(); _meta = var_to_bytes({v = Data.VERSION, format = Sim.FORMAT, time = s.time, part = s.spice.fraction(), name = _name, born = _born, at = int(Time.get_unix_time_from_system()), sum = s.parts.tally.sum(), view = PackedByteArray() if _to.begins_with("user://") else view})
	_task = WorkerThreadPool.add_task(func(): d.buildings = Factory.rows(b); _fault = SimSaveCheck.fault(d); if _fault == "": var raw := var_to_bytes(d); _pack = [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)])
static func _whole(s: Sim, staying: Array) -> Dictionary: return s.to_save(false) if staying.is_empty() else s.saving.to_pass(staying, false)   # without the buildings, `start` adds them
## Call every frame. DONE comes once per save, then error says how it went, empty is good.
## A world that fails `SimSaveCheck.fault` is not written. Its numbers that went bad are put back and it is tried once more, or nobody could ever save it again.
func poll(wait := false) -> int:
	if _to == "": return IDLE
	if _task >= 0:
		if not wait and not WorkerThreadPool.is_task_completed(_task): return BUSY
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1; var s: Sim = _sim.get_ref()
		if _fault != "":
			Note.error("SAVE", "check failed: %s" % _fault)
			if not _retried and s and not s.parts.is_empty():   # a world that was let go of has no parts to save any more
				_retried = true; if s.saving.mend(): s.toast(MENDED, "bad")
				_copy(); return poll(wait)
			error = UNFIT; _to = ""; return DONE
		_disk.start(_os(file(_to)), _os(shelf(_to)), _pack[0], _meta, _pack[1], gap); _pack = []
	if not wait and _disk.busy(): return BUSY
	error = _disk.finish(); _to = ""; var q: Sim = _sim.get_ref(); if error == "" and q: q.good = _seen
	return DONE
func finish() -> String: return "" if poll(true) == IDLE else error
func writing() -> bool: return _to != ""
## False when another running game has this save open.
func claim(n: String) -> bool: _of = ""; _name = ""; view = PackedByteArray(); return _disk.lock(_os(shelf(n).trim_suffix("/") + ".lock"))
## What the world is called whose file we hold.
func title(n: String) -> String:
	_know(null, n); return _name
func release() -> void: finish(); _disk.unlock()
## A name nothing is saved under yet, so that a new expedition never replaces an old one. It is ours afterwards.
func fresh(n: String) -> String:
	var l := list().map(func(s): return s.title); n = called(n); if n == "": n = "Expedition"
	for i in range(1, 100000):
		var t := n if i == 1 else "%s %d" % [n, i]; if t in l: continue
		var r := key(t); var j := 2; while exists(r): r = "%s %d" % [key(t), j]; j += 1
		if claim(r): _name = t; return r
	return ""

## This world a second time, as a save of its own under a name nothing is saved under yet, and opened once to see that it is good. That first one stays, however long somebody plays on in it. The world itself goes on under its own name. "" or what went wrong. `kept_as` then says which name it was.
static func aside(s: Sim, n: String, picture := PackedByteArray()) -> String:
	var w := Saves.new(); var to := w.fresh(n); w.view = picture; w.start(s, to); var why := w.finish()
	if why == "":
		var r := Saves.open(to); why = r.get("error", r.get("note", "")); var o: Sim = r.get("sim")
		if why == "" and (o.seed != s.seed or o.planet != s.planet or o.time != s.time or o.fac.all.size() != s.fac.all.size()): why = "The copy was damaged while it was written. Try again"
		if o: o.forget()
		if why == "" and not NativeSaves.seal(_os(file(to)), _os(shelf(to))): why = "No second copy could be written. Free some space on this disk and try again"
	if why == "": s.kept_as = w._name
	w.release(); return why

# ---------------------------------------------------------------- finding
static func exists(n: String) -> bool: return FileAccess.file_exists(file(n)) or not copies(n).is_empty()
static func entry(n: String, f: String, at: int) -> Dictionary:
	var m := _outside(NativeSaves.peek(_os(f))); var born := _day(m, "born"); if f == file(n) and _day(m, "at") > 0: at = mini(at, m.at)   # another name does not make it the last one played
	if born == 0: born = at; for c in DirAccess.get_files_at(shelf(n)) if DirAccess.dir_exists_absolute(shelf(n)) else PackedStringArray(): if int(c) > 0: born = mini(born, int(c))
	return {name = n, sum = Tally.read(m.get("sum")), view = m.view if m.get("view") is PackedByteArray else PackedByteArray(), title = called(m.get("name")) if called(m.get("name")) != "" else n, file = f, at = at, born = born, time = float(m.time) if m.get("time") is float or m.get("time") is int else -1.0, v = str(m.get("v", ""))}
## Every expedition, last played first. One whose file is gone is listed as long as it has a copy.
static func list() -> Array:
	var r := []; var found := {}
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray(): if f.ends_with(".sav"): var n := f.trim_suffix(".sav"); found[n] = true; r.append(entry(n, dir + f, FileAccess.get_modified_time(dir + f)))
	for n in DirAccess.get_directories_at(dir + "backups") if DirAccess.dir_exists_absolute(dir + "backups") else PackedStringArray():
		if not found.has(n): var c := copies(n); if c.size() > 0: r.append(c[0])
	r.sort_custom(func(a, b): return a.at > b.at); return r
## Copies of one expedition, newest first.
static func copies(n: String) -> Array:
	var r := []; if not DirAccess.dir_exists_absolute(shelf(n)): return r
	for f in DirAccess.get_files_at(shelf(n)): if f.ends_with(".sav") and not f.contains("-damaged"): r.append(entry(n, shelf(n) + f, int(f)))
	r.sort_custom(func(a, b): return a.at > b.at); return r

# ---------------------------------------------------------------- opening
## {sim, note, lost} or {error}. lost: what was damaged in it and is gone, see `SimSaveClean.cleaned`. copy: the file of a copy the player chose. Without one it takes the newest that can be read.
## A file that is whole and still cannot be opened is not damaged, and another version may well open it: it is kept for good.
static func open(n: String, copy := "") -> Dictionary:
	var main := file(n); var tries := [copy] if copy != "" else [main] + copies(n).map(func(c): return c.file); var why := ""; var refused := false
	for f in tries:
		var r := open_file(f)
		if r.has("sim"):
			if (f == copy or (f == main and (r.v != Data.VERSION or r.format < Sim.FORMAT))) and not NativeSaves.read(_os(main)).is_empty(): NativeSaves.pin_but(_os(main), _os(shelf(n)), _os(f))   # what this one replaces stays, whatever comes. So does the last one that an older game can read
			elif r.format < Sim.FORMAT: NativeSaves.pin(_os(f), _os(shelf(n)))   # also when that is a copy, because the main file is damaged or gone
			if f != main and copy == "": r.note = ("This version could not open the last save. This one is from %s." if refused else "The last save was damaged. This one is from %s." if FileAccess.file_exists(main) else "The last save was missing. This one is from %s.") % when(int(f.get_file()))
			if r.lost:   # the world is there, but not all of it: the file stays as it was
				SimSaveClean.tell_lost(r.lost); if not f.contains("-first") and not NativeSaves.seal(_os(f), _os(shelf(n))): Note.error("SAVE", f + " could not be kept for good")
				if r.note == "": r.note = DAMAGED
			return r
		if r.newer: return {error = "This world was saved by a newer version of the game. Update the game to open it"}   # an older copy would quietly throw progress away
		if r.has("refused"):
			refused = true; Note.error("SAVE", "%s could not be opened: %s" % [f, r.refused])
			if not f.contains("-first") and not NativeSaves.seal(_os(f), _os(shelf(n))): Note.error("SAVE", f + " could not be kept for good")
		if why == "": var there := FileAccess.file_exists(f); why = ("This save is damaged. Choose another one under Earlier saves" if there else "This save is missing. Choose another one under Earlier saves") if copy != "" else "This save is damaged, and no earlier one could be opened" if there else "This save is missing, and no earlier one could be opened"
	return {error = REFUSED if refused else why}
## The file as it is, or that of the newest copy if it cannot be read: for the site, see Online.
static func bytes(n: String) -> PackedByteArray:
	for f: String in [file(n)] + copies(n).map(func(c): return c.file): if FileAccess.file_exists(f) and not NativeSaves.read(_os(f)).is_empty(): return FileAccess.get_file_as_bytes(f)
	return PackedByteArray()
## Such bytes as a file anywhere, to give away or to put aside. False if they are not there afterwards, every one of them.
static func put_out(b: PackedByteArray, path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE) if not b.is_empty() else null; if f == null or not f.store_buffer(b): return false
	f.close(); return FileAccess.get_file_as_bytes(path) == b
## A small text file of any kind, as carefully as a save: beside it, onto the disk, read back, then in its place. Waits for the end. "" or what went wrong.
## secret: only its owner may read it.
static func put(path: String, text: String, secret := false) -> String:
	var e := NativeSaves.put_small(_os(path), text.to_utf8_buffer(), secret); if e != "": Note.error("DISK", "%s could not be written: %s" % [path.get_file(), e])
	return e
## Such bytes as a save of our own, in a file made from this name. Says which, or "". say: what it shall say of itself instead of what it says, {name, born}.
static func keep(n: String, b: PackedByteArray, say := {}) -> String:
	var r := NativeSaves.parts(b); if r.size() < 3: return ""
	if say.is_empty() and called(_outside(r[1]).get("name")) == "": say = {name = called(n)}   # from 0.5.7 and before, when only the file had one
	var w := Saves.new(); n = w.fresh(n); var why := w._again(n, b, r, say); w.release(); return n if why == "" else ""
func _again(n: String, b: PackedByteArray, r: Array, say: Dictionary) -> String:
	var m := _outside(r[1]); if not say.is_empty(): if m.is_empty(): m = about(b)
	m.merge(say, true); _disk.start(_os(file(n)), _os(shelf(n)), r[0], r[1] if say.is_empty() else var_to_bytes(m), r[2], gap); return _disk.finish()
# ---------------------------------------------------------------- how a world looked
const VIEW := Vector2i(320, 180); const VIEW_MOST := 24576
## A small picture for the save, out of one of any size. Slow, so on a worker.
static func small(from: Image) -> PackedByteArray:
	@warning_ignore("integer_division")
	var i: Image = from.duplicate(); i.clear_mipmaps(); i.convert(Image.FORMAT_RGB8); var high := mini(i.get_height(), i.get_width() * VIEW.y / VIEW.x); i = i.get_region(Rect2i(0, (i.get_height() - high) / 2, i.get_width(), high)); i.resize(VIEW.x, VIEW.y, Image.INTERPOLATE_LANCZOS)
	for q in [0.7, 0.45, 0.2]: var b := i.save_webp_to_buffer(true, q); if b.size() <= VIEW_MOST: return b
	return PackedByteArray()
## And back. Somebody else may have made the file, so nothing of another kind or size is unpacked.
static func seen(b: PackedByteArray) -> Image:
	if b.size() < 30 or b.size() > VIEW_MOST or b.slice(0, 4).get_string_from_ascii() != "RIFF" or b.slice(8, 16).get_string_from_ascii() != "WEBPVP8 " or b.decode_u16(26) != VIEW.x or b.decode_u16(28) != VIEW.y: return null
	var i := Image.new(); return i if i.load_webp_from_buffer(b) == OK and i.get_size() == VIEW else null

## Another name for a world. Its file stays where it is, and so does the time it was played. "" or what went wrong.
static func rename(n: String, t: String) -> String:
	t = called(t); if t == "": return "Enter a name first"
	var w := Saves.new(); if not w.claim(n): return "This world is open in another window. Close it there first"
	var b := bytes(n); var r := NativeSaves.parts(b); var e := entry(n, file(n), FileAccess.get_modified_time(file(n)) if FileAccess.file_exists(file(n)) else int(Time.get_unix_time_from_system()))
	var why := w._again(n, b, r, {name = t, born = e.born, at = e.at}) if r.size() > 2 else "This save is damaged and could not be renamed. Open an earlier one under Earlier saves"; w.release(); return why
## Takes a world off this computer with all its copies. The bin of the system gets it, where there is one. "" or what went wrong.
static func remove(n: String) -> String:
	var w := Saves.new(); if not w.claim(n): return "This world is open in another window. Close it there first"
	w.release(); for p in [_os(file(n)), _os(shelf(n)).trim_suffix("/")]:
		if not FileAccess.file_exists(p) and not DirAccess.dir_exists_absolute(p) or OS.move_to_trash(p) == OK: continue
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
		else: for f in DirAccess.get_files_at(p): DirAccess.remove_absolute(p + "/" + f)
		if DirAccess.dir_exists_absolute(p): DirAccess.remove_absolute(p)
	if FileAccess.file_exists(shelf(n).trim_suffix("/") + ".lock"): DirAccess.remove_absolute(shelf(n).trim_suffix("/") + ".lock")
	return "" if not exists(n) else "The world could not be deleted. Check that no other program has its files open"
## What such bytes say of themselves: {v, format, time, name}, {} if a single bit is wrong. Older ones do not name their format outside, so they are looked into.
static func about(b: PackedByteArray) -> Dictionary:
	var r := NativeSaves.parts(b); if r.size() < 3: return {}
	var m := _outside(r[1])
	if not m.get("format") is int:
		if r[0] <= 0 or r[0] > 1 << 28: return {}
		var d = bytes_to_var(r[2].decompress(r[0], FileAccess.COMPRESSION_ZSTD)); if not d is Dictionary or not d.get("format") is int: return {}
		m.format = d.format; m.time = d.get("time", 0.0)
	return {v = str(m.get("v", "")), format = m.format, time = float(m.get("time", 0.0)), name = called(m.get("name")), sum = Tally.read(m.get("sum")), view = m.view if m.get("view") is PackedByteArray else PackedByteArray()}
## Such bytes in the place of the save of this name. hold: that one stays for good among the copies, for nobody else has it. "" or what went wrong.
static func replace(n: String, b: PackedByteArray, gripped := false) -> String:
	var r := NativeSaves.parts(b); if r.size() < 3: return "The new save is damaged, so the old one was kept. Try again"
	var w := Saves.new(); if not w.claim(n): return "This world is open in another window. Close it there first"
	var why := "" if not gripped or not FileAccess.file_exists(file(n)) or NativeSaves.seal(_os(file(n)), _os(shelf(n))) else "No second copy could be written. Free some space on this disk and try again"
	if why == "": w._disk.start(_os(file(n)), _os(shelf(n)), r[0], r[1], r[2], gap); why = w._disk.finish()
	w.release(); return why
## The save as it lies there stays for good among the copies. False if there is none or the disk does not take it.
static func hold(n: String) -> bool: return FileAccess.file_exists(file(n)) and NativeSaves.seal(_os(file(n)), _os(shelf(n)))
## Such bytes among the copies of a save, for good. at: when they were written. False if the disk does not take them.
static func shelve(n: String, b: PackedByteArray, at: int) -> bool: return NativeSaves.shelve(b, _os(shelf(n)), at)
static func open_file(f: String) -> Dictionary:
	var bad := {newer = false}; var r := NativeSaves.read(_os(f)); if r.size() < 3 or r[0] <= 0 or r[0] > 1 << 28: return bad
	var b: PackedByteArray = r[2].decompress(r[0], FileAccess.COMPRESSION_ZSTD); if b.size() != r[0]: return bad
	var d = bytes_to_var(b); if d is Dictionary and d.get("format") is int and (d.format > Sim.FORMAT or SimSaveCheck.strange(d)): return {newer = true}
	var why := SimSaveCheck.fault(d); var was: int = d.format if why == "" else 0; var lost := []; var s = Sim.from_save(d, lost) if why == "" else null; var m = bytes_to_var(r[1]) if r[1].size() >= 4 else {}
	if not s is Sim: return {newer = false, refused = why if why != "" else "no world came of it"}
	return {sim = s, note = "", lost = lost, newer = false, format = was, v = m.get("v", "") if m is Dictionary else ""}

## A time of day for today, with the date for older ones.
static func when(at: int) -> String:
	@warning_ignore("integer_division")
	var off := int(Time.get_time_zone_from_system().bias) * 60; var t := Time.get_datetime_dict_from_unix_time(at + off); var now := int(Time.get_unix_time_from_system()) + off; var days := now / 86400 - (at + off) / 86400
	var hm := "%d:%02d" % [t.hour, t.minute]; if days == 0: return hm
	return "yesterday %s" % hm if days == 1 else "%d %s %s" % [t.day, ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][t.month - 1], hm if days < 300 else str(t.year)]
