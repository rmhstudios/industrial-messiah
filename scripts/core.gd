extends Node
## Windows as one single file, made by `tools/ci/pck.py one`: the Rust core lies inside the exe, but Windows loads a library only from the disk.
## So the first start puts it into user://native/, under a name made of its content, and begins again. Every later one finds it there by itself. Loading it
## here instead is too late: scripts only know the classes that were there before them, and low latency has to come before the graphics card.
## In all other builds that does nothing. Has to be the first autoload and may name no script or class of ours: they need the core.
## And it is here that a newer version, which scripts/update.gd has laid down beside the game, takes the place of this one: nothing else is read from
## our files yet. See "Updates" in docs/architecture/updates.md.

const IN := "res://native/bin/"; const TO := "user://native/"; const AGAIN := "MESSIAH_AGAIN"

func _init() -> void:
	var one := FileAccess.file_exists(IN + "one"); var h := FileAccess.get_file_as_string(IN + "one") if one else ""; var core := not one or GDExtensionManager.is_extension_loaded(TO + h + "/messiah.gdextension")
	var u := OS.get_cmdline_user_args(); if u.size() == 2 and u[0] == "--trial" and OS.has_feature("template"): _trial(u[1], core, h); return
	if core:
		if OS.has_feature("template") and ClassDB.class_exists("NativeInstall"): _renew()
		if one: _tidy(h)
		return
	var e := "Windows did not load it" if OS.has_environment(AGAIN) else put(TO + h)
	if e == "":
		OS.set_environment(AGAIN, "1"); var user := u   # the next one inherits it, so nobody begins again for ever
		var own := PackedStringArray(["--headless"] if DisplayServer.get_name() == "headless" else []) + OS.get_cmdline_args()   # the engine keeps what it understood to itself, so --resolution and the like are only there from the next start on
		if OS.create_process(OS.get_executable_path(), own + (PackedStringArray(["--"]) + user if user else user)) < 0: e = "Windows did not start it again"
	if e != "":
		e = "Could not put a part of the game into\n%s\n%s" % [ProjectSettings.globalize_path(TO), e]; printerr("ERROR: ", e)
		if DisplayServer.get_name() != "headless": OS.alert(e, "Industrial Messiah")
	OS.kill(OS.get_process_id())   # at once: every script after this one would fail

## Those of older versions. One that still runs keeps its own.
func _tidy(h: String) -> void:
	for d in DirAccess.get_directories_at(TO):
		if d == h: continue
		for f in DirAccess.get_files_at(TO + d): DirAccess.remove_absolute(TO + d + "/" + f)
		DirAccess.remove_absolute(TO + d)

## Two games may start at once, so each writes under a name of its own and then renames. The .gdextension comes last: the engine looks for that.
static func put(to: String) -> String:
	DirAccess.make_dir_recursive_absolute(to)
	for q in [["messiah_native.dll", FileAccess.get_file_as_bytes(IN + "messiah_native.dll")], ["messiah.gdextension", "[configuration]\nentry_symbol = \"gdext_rust_init\"\ncompatibility_minimum = 4.5\n\n[libraries]\nwindows.x86_64 = \"messiah_native.dll\"\n".to_utf8_buffer()]]:
		var t := "%s/%d.tmp" % [to, OS.get_process_id()]; var f := FileAccess.open(t, FileAccess.WRITE); if f == null: return error_string(FileAccess.get_open_error())
		var ok := f.store_buffer(q[1]); f.close(); var e := DirAccess.rename_absolute(t, to + "/" + q[0]) if ok else ERR_FILE_CANT_WRITE
		if e != OK: DirAccess.remove_absolute(t); if not FileAccess.file_exists(to + "/" + q[0]): return error_string(e)   # the other game was quicker and has it open
	return ""

# ---------------------------------------------------------------- a newer version takes over
const BESIDE := "IndustrialMessiah-update"; const NOTES := "user://installs/"
var nat   ## NativeInstall, null where this game is no released build. Holds the lock that says that somebody plays from these files
var exe := ""; var here := {}   ## read before anything is renamed: on Linux the path of a program follows its file

## Before `ready` is written, update.gd starts the new version like this from where it lies, so that nothing takes over that does not run on this
## machine. Every later version has to answer it, or no older one will ever let it in.
func _trial(to: String, core: bool, h: String) -> void:
	if not core:   # the single exe the first time: its core is on the disk only now, so a second start has to tell whether Windows loads it
		if not OS.has_environment("MESSIAH_TRIAL") and put(TO + h) == "":
			OS.set_environment("MESSIAH_TRIAL", "1"); var id := OS.create_process(OS.get_executable_path(), ["--headless", "--log-file", to.get_base_dir() + "/trial2.log", "--", "--trial", to]); var e := Time.get_ticks_msec() + 50000
			while id > 0 and OS.is_process_running(id):
				if Time.get_ticks_msec() > e: OS.kill(id)
				OS.delay_msec(20)
	elif ClassDB.class_exists("NativeInstall") and load("res://scripts/data.gd") != null: var f := FileAccess.open(to, FileAccess.WRITE); if f: f.store_string("runs"); f.close()
	_end()
func _end() -> void: DirAccess.remove_absolute("user://swift.try"); OS.kill(OS.get_process_id())   # that file says that a start has failed, see swift.rs, and this one has not

func _renew() -> void:
	nat = ClassDB.instantiate("NativeInstall"); exe = OS.get_executable_path(); here = place(exe, OS.get_name()); var r := staged(here)
	if r:
		if _take(true, 10):
			r = staged(here)   # looked at again: another game may have done it meanwhile
			if r: _go_over(r)
		else: print("UPDATE waits: another game runs from this folder")
	share()
## All games that run hold this lock together. Who takes over needs it alone: the others would read a new .pck by the table of the old one.
func _take(alone_: bool, tries: int) -> bool:
	var l := PackedStringArray([ProjectSettings.globalize_path(NOTES + exe.md5_text() + ".lock")]); if OS.get_name() != "Windows": l.append(exe)   # the game itself too: another user, or a server with files of its own, has other notes. Windows would not let it be read then
	for i in tries:
		if i: OS.delay_msec(100)
		if nat.take(l, alone_): return true
	return false
func share() -> void:
	if not _take(false, 100): return
	var now := Time.get_unix_time_from_system(); var at: float = noted(exe).get("at", 0.0)
	if at > now - Time.get_ticks_msec() * 0.001 and at <= now: again()   # someone else has taken over since we were started, so what we read does not fit any more
## Whether nobody else runs from these files. If so, nobody can begin to either: end soon.
func alone() -> bool:
	if _take(true, 1): return true
	share(); return false
## The same game from the beginning, with everything it was started with, or with `a`. Only comes back if that fails, with a word why.
func again(a: PackedStringArray = nat.args()) -> String:
	OS.unset_environment(AGAIN); DirAccess.remove_absolute("user://swift.try")
	if OS.get_name() == "Linux": return nat.go_over(exe, a)
	if OS.create_process(here.app if here.app else exe, a) < 0: return "the system did not start it"
	_end(); return ""

func _go_over(r: Dictionary) -> void:
	var v: String = load("res://scripts/data.gd").VERSION; var b: String = here.beside
	if r.by != v or not newer(r.version, v) or noted(exe).tags.get(r.tag) == "installed": nat.clear(b); return   # the player has replaced the game by hand, or all was done and only this file stayed
	var why := swap(nat, b, here.dir, r.files)
	if why == "":
		note(exe, r.tag, "installed"); for f in DirAccess.get_files_at(b): nat.clear(b + "/" + f)
		nat.clear(b + "/new"); print("UPDATE %s takes over from %s" % [r.version, v]); why = again(); if why == "": return
		if not undo(nat, b, here.dir, r.files): why = "!" + why
	printerr("UPDATE %s could not take over: %s" % [r.version, why])
	if why.begins_with("!"): return   # not even back. The next start goes on from there
	note(exe, r.tag, "failed"); nat.clear(b)

## Puts every file of the new version in its place and what was there into old/. files: [name in new/, name in the game, weight], the .pck last: until
## then the old rules are the ones that start, and they go on with this. "" when all is done. Else all is as it was, or with a "!" in front not even that.
static func swap(n, beside: String, dir: String, files: Array) -> String:
	var why := ""; DirAccess.make_dir_recursive_absolute(beside + "/old")
	for f: Array in files: if weight(beside + "/new/" + f[0]) != int(f[2]) and not _done(beside, dir, f): why = f[0] + " is not whole"
	if files.is_empty(): why = "nothing is there"
	for f: Array in files: if why == "" and not _done(beside, dir, f): why = n.trade(beside + "/new/" + f[0], dir + "/" + f[1], beside + "/old/" + f[1])
	return why if why == "" or undo(n, beside, dir, files) else "!" + why
static func _done(beside: String, dir: String, f: Array) -> bool:   # by an earlier start that was cut off
	var o: String = beside + "/old/" + f[1]; return weight(beside + "/new/" + f[0]) < 0 and weight(dir + "/" + f[1]) == int(f[2]) and maxi(weight(o), weight(o + ".none")) >= 0
static func undo(n, beside: String, dir: String, files: Array) -> bool:
	var ok := true; for i in files.size(): var f: Array = files[-1 - i]; ok = n.back(beside + "/new/" + f[0], dir + "/" + f[1], beside + "/old/" + f[1]) == "" and ok
	return ok
## Bytes in a file or a whole folder, -1 if there is none.
static func weight(p: String) -> int:
	if FileAccess.file_exists(p): var f := FileAccess.open(p, FileAccess.READ); return f.get_length() if f else -1
	if not DirAccess.dir_exists_absolute(p): return -1
	var s := 0; for f in DirAccess.get_files_at(p): s += weight(p + "/" + f)
	for d in DirAccess.get_directories_at(p): s += weight(p + "/" + d)
	return s

## Where a game lies: `dir` holds what is replaced, `app` is its bundle on a Mac, `own` its name in `dir`, `beside` where the new one waits.
static func place(program: String, system: String) -> Dictionary:
	var app := program.get_base_dir().get_base_dir().get_base_dir() if system == "macOS" else ""; var dir := (app if app else program).get_base_dir()
	return {dir = dir, app = app, own = program.trim_prefix(dir).trim_prefix("/"), beside = dir.path_join(BESIDE)}
## What waits there for this game, {} if nothing does. Another one may lie in the same folder.
static func staged(at: Dictionary) -> Dictionary:
	if not FileAccess.file_exists(at.beside + "/ready"): return {}
	var r = JSON.parse_string(FileAccess.get_file_as_string(at.beside + "/ready")); if not r is Dictionary or r.get("own") != at.own or not r.get("files") is Array: return {}
	for k in ["version", "tag", "by"]: if not r.get(k) is String: return {}
	for f in r.files: if not f is Array or f.size() != 3 or not is_plain_name(f[0]) or not is_plain_name(f[1]) or not f[2] is float: return {}
	return r
static func is_plain_name(f) -> bool: return f is String and f != "" and f.is_valid_filename() and not f.contains("..")
## 0.10.0 is newer than 0.9.9. Whatever is no version is never newer.
static func newer(a: String, b: String) -> bool:
	var x := RegEx.create_from_string("^\\d{1,6}(\\.\\d{1,6}){0,4}\\z"); if not x.search(a) or not x.search(b): return false
	var p := a.split("."); var q := b.split(".")
	for i in maxi(p.size(), q.size()): var d := (int(p[i]) if i < p.size() else 0) - (int(q[i]) if i < q.size() else 0); if d != 0: return d > 0
	return false

## What became of each version that was to take over here: "installed" or "failed". None of them is loaded twice, whatever it calls itself. at: when the last one did.
static func noted(program: String) -> Dictionary:
	var f := NOTES + program.md5_text() + ".txt"; var d = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null; return d if d is Dictionary and d.get("tags") is Dictionary and d.get("at") is float else {tags = {}, at = 0.0}
static func note(program: String, tag: String, how: String) -> void:
	var d := noted(program); d.tags[tag] = how; d.path = program; d.at = Time.get_unix_time_from_system() if how == "installed" else 0.0
	DirAccess.make_dir_recursive_absolute(NOTES); var to := NOTES + program.md5_text() + ".txt"; var f := FileAccess.open(to + ".tmp", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d)); f.close(); DirAccess.rename_absolute(to + ".tmp", to)

## The new version removes the old one. On Windows that one may live a moment longer, and then nobody can.
func _ready() -> void:
	for i in 20:
		if nat == null or not DirAccess.dir_exists_absolute(here.beside + "/old") or FileAccess.file_exists(here.beside + "/ready"): return
		if nat.clear(here.beside + "/old"): DirAccess.remove_absolute(here.beside); return   # the folder only if nothing else is in it
		await get_tree().create_timer(1.0, true, false, true).timeout   # by the clock on the wall, whatever `host_timescale` says
