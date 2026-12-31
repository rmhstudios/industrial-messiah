class_name Shelf extends RefCounted
## Tablets of your own, for every garden: each a text file in `dir`, as `Pattern.to_text` writes it, so that one can hand them round and drop more
## in. A folder is a directory, one level deep. They are read once on a thread, up to 5 ms each, from then on all of them are in memory. Writes are
## single, on the main thread, and under a name on the side first, so that a full disk or a crash loses nothing. A file that cannot be read as a
## tablet is never changed and never deleted.

static var dir := "user://tablets/"   ## tests set one of their own
const PART := ".part"                 ## what is being written
var trouble := ""                     ## why the last write failed
var begun := false
var _list: Array = []                 ## {name, folder, tablet, file, at: [time, size]}, by name
var _task := -1; var _out := []; var _seen := 0

## Every file there is, as [path, folder, time, size].
static func _listing() -> Array:
	var r := []
	if not DirAccess.dir_exists_absolute(dir): return r
	for folder: String in [""] + Array(DirAccess.get_directories_at(dir)):
		for f in DirAccess.get_files_at(_in(folder)):
			var path := _in(folder).path_join(f)
			if not f.ends_with(PART): r.append([path, folder, FileAccess.get_modified_time(path), FileAccess.get_size(path)])
	return r
static func _in(folder: String) -> String: return dir.path_join(folder) if folder else dir.trim_suffix("/")
## The tablet in that file, or {}. Its size is looked at first: nobody reads a film to find out that it is none.
static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ); if f == null or f.get_length() > Data.TABLET.text * 2: return {}
	var b := f.get_buffer(f.get_length()); return Pattern.from_text(b.get_string_from_utf8())[0] if Pattern._utf8(b) else {}
## Whether two are the very same, the quick things first.
static func same(a: Dictionary, b: Dictionary) -> bool: return a.name == b.name and a.size == b.size and a.rows.size() == b.rows.size() and a.rows == b.rows

# ---------------------------------------------------------------- reading
## Reads anew if a file came, went or changed since. What did not change is not read again.
func look() -> void:
	if _task >= 0: return
	var now := _listing(); if begun and now.hash() == _seen: return
	begun = true; _seen = now.hash(); var old := {}; for e in _list: old[e.file] = e
	_out = []; _task = WorkerThreadPool.add_task(_work.bind(now, old, _out))
static func _work(files: Array, old: Dictionary, out: Array) -> void:
	var r := []
	for q in files:
		if r.size() >= Data.TABLET.shelf: break
		var e: Variant = old.get(q[0])
		if e == null or e.at != [q[2], q[3]]: var t := read(q[0]); e = {name = t.name, folder = q[1], tablet = t, file = q[0], at = [q[2], q[3]]} if t else null
		if e: r.append(e)
	r.sort_custom(_before); out.append(r)
static func _before(a: Dictionary, b: Dictionary) -> bool: var c: int = a.name.naturalnocasecmp_to(b.name); return c < 0 or c == 0 and a.file < b.file
func reading() -> bool: return _task >= 0
## True when what was read has just come in.
func poll() -> bool:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task): return false
	settle(); return true
## Waits for the reading to end.
func settle() -> void:
	if _task < 0: return
	WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	if _out: _list = _out[0]
func _at_hand() -> void:
	settle()
	if not begun: look(); settle()

# ---------------------------------------------------------------- what there is
func all() -> Array: return _list
func folders() -> Array:
	var r := {}; for e in _list: if e.folder: r[e.folder] = true
	var l := r.keys(); l.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0); return l
func has(t: Dictionary) -> bool:   # the page asks for every tablet it shows, again and again
	for e in _list: if e.name == t.name and same(e.tablet, t): return true
	return false
func find(file: String) -> Dictionary:
	for e in _list: if e.file == file: return e
	return {}

# ---------------------------------------------------------------- names
const RESERVED := ["CON", "PRN", "AUX", "NUL", "CONIN$", "CONOUT$"]
## A name of a file or folder that every system takes, and that leads nowhere else.
static func safe(name: String) -> String:
	var r := ""; for c in Pattern.seen(name): r += " " if c in "<>:\"/\\|?*" else c
	r = r.strip_edges(); while r.begins_with(".") or r.ends_with("."): r = r.trim_prefix(".").trim_suffix(".").strip_edges()
	var stem := r.get_slice(".", 0).strip_edges().to_upper()
	if stem in RESERVED or stem.length() == 4 and stem.left(3) in ["COM", "LPT"] and stem[3] in "0123456789¹²³": r = "_" + r
	return r if r else "Tablet"
## The folder of that name: one that is there, under any case, else what it will be called. "": none.
static func folder_for(name: String) -> String:
	if name.strip_edges() == "": return ""
	var there := Array(DirAccess.get_directories_at(dir)) if DirAccess.dir_exists_absolute(dir) else []
	if name in there: return name
	var want := safe(Pattern.clean(name))
	for d: String in there: if d.to_lower() == want.to_lower(): return d
	return want
## A path in `at` that nothing has, whatever the case. own: the file it has now, which is no hindrance.
static func _free(at: String, base: String, own := "") -> String:
	var taken := {}; for n in Array(DirAccess.get_files_at(at)) + Array(DirAccess.get_directories_at(at)): taken[n.to_lower()] = true
	if own.get_base_dir() == at: taken.erase(own.get_file().to_lower())
	var n := base + ".txt"; var i := 1
	while taken.has(n.to_lower()): i += 1; n = "%s %d.txt" % [base, i]
	return at.path_join(n)

# ---------------------------------------------------------------- writing
func _fail(why: String) -> bool: trouble = why; return false
func _write(path: String, text: String) -> bool:
	var tmp := path + PART; var f := FileAccess.open(tmp, FileAccess.WRITE); if f == null: return _fail(error_string(FileAccess.get_open_error()))
	f.store_string(text); f.flush(); var err := f.get_error(); f.close()
	if err == OK: err = DirAccess.rename_absolute(tmp, path)
	if err != OK: DirAccess.remove_absolute(tmp); return _fail(error_string(err))
	return true
func _make(folder: String) -> bool:
	var err := DirAccess.make_dir_recursive_absolute(_in(folder))
	if err != OK: return _fail(error_string(err))
	return true if DirAccess.dir_exists_absolute(_in(folder)) else _fail(error_string(ERR_CANT_CREATE))
## A folder with nothing in it is gone. One that holds anything else stays.
func _tidy(folder: String) -> void: if folder: DirAccess.remove_absolute(_in(folder))
func _entry(path: String, folder: String, t: Dictionary) -> void:
	_list.append({name = t.name, folder = folder, tablet = t, file = path, at = [FileAccess.get_modified_time(path), FileAccess.get_size(path)]}); _list.sort_custom(_before)
## Its file is still there and still a tablet. Else it is left alone and no longer listed.
func _mine(e: Dictionary) -> bool:
	if not read(e.file).is_empty(): return true
	_list.erase(e); return _fail("the file has changed or is gone")
func put(t: Dictionary, folder := "") -> bool:
	_at_hand()
	if _list.size() >= Data.TABLET.shelf: return _fail("your shelf is full")
	folder = folder_for(folder); if not _make(folder): return false
	var q := {name = Pattern.clean(t.name), size = t.size, rows = t.rows.duplicate(true)}; var path := _free(_in(folder), safe(q.name))
	if not _write(path, Pattern.to_text(q)): _tidy(folder); return false
	_entry(path, folder, q); return true
## The new name stands in the text, and the file is called after it.
func rename(file: String, name: String) -> bool:
	_at_hand(); var e := find(file); if e.is_empty(): return _fail("it is gone")
	if not _mine(e): return false
	name = Pattern.clean(name); if name == e.name: return true
	var path := _free(file.get_base_dir(), safe(name), file); var q: Dictionary = e.tablet.duplicate(); q.name = name
	var here := path.to_lower() == file.to_lower()   # the same file where the case does not count
	if not _write(file if here else path, Pattern.to_text(q)): return false
	if here and path != file:
		if DirAccess.rename_absolute(file, path) != OK: path = file
	elif not here:
		var err := DirAccess.remove_absolute(file)
		if err != OK: DirAccess.remove_absolute(path); return _fail(error_string(err))
	_list.erase(e); _entry(path, e.folder, q); return true
func move(file: String, folder: String) -> bool:
	_at_hand(); var e := find(file); if e.is_empty(): return _fail("it is gone")
	if not _mine(e): return false
	folder = folder_for(folder); if folder == e.folder: return true
	if not _make(folder): return false
	var path := _free(_in(folder), file.get_file().get_basename()); var err := DirAccess.rename_absolute(file, path)
	if err != OK: _tidy(folder); return _fail(error_string(err))
	_list.erase(e); _entry(path, folder, e.tablet); _tidy(e.folder); return true
func erase(file: String) -> bool:
	_at_hand(); var e := find(file); if e.is_empty(): return _fail("it is gone")
	if not _mine(e): return false
	var err := DirAccess.remove_absolute(file); if err != OK: return _fail(error_string(err))
	_list.erase(e); _tidy(e.folder); return true
