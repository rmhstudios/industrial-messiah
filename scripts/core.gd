extends Node
## Windows as one single file, made by `tools/ci/pck.py one`: the Rust core lies inside the exe, but Windows loads a library only from the disk.
## So the first start puts it into user://native/, under a name made of its content, and begins again. Every later one finds it there by itself. Loading it
## here instead is too late: scripts only know the classes that were there before them, and low latency has to come before the graphics card.
## In all other builds this does nothing. Has to be the first autoload and may name no script or class of ours: they need the core.

const IN := "res://native/bin/"; const TO := "user://native/"; const AGAIN := "MESSIAH_AGAIN"

func _init() -> void:
	if not FileAccess.file_exists(IN + "one"): return
	var h := FileAccess.get_file_as_string(IN + "one")
	if GDExtensionManager.is_extension_loaded(TO + h + "/messiah.gdextension"): _tidy(h); return
	var e := "Windows did not load it" if OS.has_environment(AGAIN) else put(TO + h)
	if e == "":
		OS.set_environment(AGAIN, "1"); var user := OS.get_cmdline_user_args()   # the next one inherits it, so nobody begins again for ever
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
