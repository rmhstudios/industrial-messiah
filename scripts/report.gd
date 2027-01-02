class_name Report
## What a player can send us when something went wrong, see "The log" in docs/ARCHITECTURE.md. Nothing leaves this computer by itself: it becomes one file,
## the player reads beforehand what is in it, and hands it in on GitHub, where everybody can read it. So no name of the computer's user, no address and
## no account may be in it. And it notices at the start that an earlier game on this computer never came to its end.

const FORM := "https://github.com/rmhstudios/industrial-messiah/issues/new?template=problem.yml&version="
const RUNS := "user://running/"   ## one file for each game that runs, locked by it. One that nobody holds is from a game that broke off
const LOGS := "user://logs/"; const TO := "user://reports/"
static var _lock: NativeInstall; static var _mine := ""
static var broke := {}   ## {line}: the first line in the log of a game that broke off, until the player has answered

static func begin(line: String, sessions := RUNS) -> void:
	broke = left(sessions); _mine = sessions + "%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]; var f := FileAccess.open(_mine, FileAccess.WRITE); if f == null: _mine = ""; return
	f.store_string(line); f.close(); _lock = NativeInstall.new(); _lock.take(PackedStringArray([ProjectSettings.globalize_path(_mine)]), true)
	if broke: Note.warn("GAME", "an earlier game broke off: " + broke.line)
static func runs() -> bool: return _mine != ""
static func end() -> void:
	if _lock: _lock.leave(); _lock = null
	if _mine != "": DirAccess.remove_absolute(_mine); _mine = ""
## The newest game that is gone without having said so, {} if there is none. Each is told of once.
static func left(sessions := RUNS) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(sessions); var r := {}; var newest := 0
	for n in DirAccess.get_files_at(sessions):
		var l := NativeInstall.new(); var at := FileAccess.get_modified_time(sessions + n); if not l.take(PackedStringArray([ProjectSettings.globalize_path(sessions + n)]), true): continue
		l.leave(); var t := FileAccess.get_file_as_string(sessions + n); DirAccess.remove_absolute(sessions + n); if t != "" and at >= newest: newest = at; r = {line = t}
	return r

## The log of that game, or of this one. Godot gives the older ones another name at each start, so it is known by its first line.
static func log_of(line := "") -> String:
	if line == "": return FileAccess.get_file_as_string(LOGS + "godot.log")
	for n in DirAccess.get_files_at(LOGS): var t := FileAccess.get_file_as_string(LOGS + n); if line in t: return t
	return ""
const LONGEST := 100000   ## letters of a log. What is too long loses its middle: the start says what ran, the end what happened
static func text(line := "") -> String:
	var t := log_of(line); if t.length() > LONGEST: t = t.left(20000) + "\n\n[...]\n\n" + t.right(LONGEST - 20000)
	if t == "": t = line + "\n(no log of it is left)"
	var o := PackedStringArray(); for k: String in Settings.DEFS: o.append("%s = %s" % [k, Settings.v[k]])
	return plain("LOG\n%s\n\nSETTINGS\npreset = %s%s\n%s\n" % [t.strip_edges(), Settings.preset, ", automatic" if Settings.auto else "", "\n".join(o)])
## Without what says who and where somebody is: folders with the name of the user, that name by itself, addresses on the network.
static func plain(t: String) -> String:
	for q in [["(?i)([a-z]:[\\\\/]+users[\\\\/]+|/home/|/users/)[^\\\\/\\s\"']+", "$1USER"], ["(?<![\\d.])(?:(?:25[0-5]|2[0-4]\\d|1?\\d?\\d)\\.){3}(?:25[0-5]|2[0-4]\\d|1?\\d?\\d)(?![\\d.]*\\d)", "ADDRESS"], ["(?i)(?<![0-9a-z:])(?:[0-9a-f]{1,4}:){3,7}:?[0-9a-f:]*", "ADDRESS"]]: t = RegEx.create_from_string(q[0]).sub(t, q[1], true)
	for k in ["USER", "USERNAME", "LOGNAME", "COMPUTERNAME", "HOSTNAME"]: var n := OS.get_environment(k); if n.length() > 2 and n.to_lower() not in ["root", "user"]: t = RegEx.create_from_string("(?i)\\b" + _as_it_is(n) + "\\b").sub(t, "USER", true)
	return t
static func _as_it_is(t: String) -> String: return RegEx.create_from_string("([^\\w\\s])").sub(t, "\\$1", true)
## One file with all of it. "" and why, or where it is.
static func pack(t: String, save := "", to := TO) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(to); var at := to + "IndustrialMessiah-%s.zip" % Time.get_datetime_string_from_system().replace(":", "-"); var z := ZIPPacker.new(); var e := z.open(at); if e != OK: return {error = error_string(e)}
	var parts := [["report.txt", t.to_utf8_buffer()]]; if save != "": parts.append([save.get_file(), FileAccess.get_file_as_bytes(save)])
	for p: Array in parts: for q: int in [z.start_file(p[0]), z.write_file(p[1]), z.close_file()]: if q != OK: e = q as Error
	var q := z.close(); if e == OK: e = q
	if e != OK: DirAccess.remove_absolute(at); return {error = error_string(e)}
	return {at = ProjectSettings.globalize_path(at)}
## Shows the file in its folder, and the form that takes it in the browser.
static func hand_in(at: String) -> void: OS.shell_show_in_file_manager(at); OS.shell_open(FORM + Data.VERSION.uri_encode())
