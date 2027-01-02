extends SceneTree
## Run by tools/published.sh: -- VERSION DATA SIM WORLD. DATA and SIM are data.gd, with all that it extends as one script, and sim.gd of that release, WORLD a save that its build wrote.
## Writes tests/data/published.json and tests/data/worlds/VERSION.sav, or nothing.
const Lint := preload("res://tools/lint_saves.gd")
func _init() -> void: call_deferred("go")
func fail(why: String) -> void: printerr(why); quit(1)
func go() -> void:
	var a := OS.get_cmdline_user_args(); var v := a[0]
	var bytes := FileAccess.get_file_as_bytes(a[3]); var parts := NativeSaves.parts(bytes)
	if parts.size() < 3: return fail("The save is damaged or was never written")
	var meta: Variant = bytes_to_var(parts[1]); if not meta is Dictionary or meta.get("v") != v: return fail("The save says it is of %s, not %s: was it the right build, or did it update itself?" % [meta.get("v") if meta is Dictionary else "?", v])
	var format := RegEx.create_from_string("(?m)^const FORMAT := (\\d+)").search(FileAccess.get_file_as_string(a[2]))
	if format == null: return fail("No FORMAT in sim.gd of " + v)
	var d: Variant = bytes_to_var(parts[2].decompress(parts[0], FileAccess.COMPRESSION_ZSTD))
	if not d is Dictionary or d.get("format") != int(format.get_string(1)): return fail("The save is not of format %s" % format.get_string(1))
	var data := GDScript.new(); data.source_code = FileAccess.get_file_as_string(a[1])
	if data.reload() != OK: return fail("data.gd of %s does not load here" % v)
	var out := {version = v, format = int(format.get_string(1)), ids = Lint.ids(data)}
	if DirAccess.copy_absolute(a[3], ProjectSettings.globalize_path("res://tests/data/worlds/%s.sav" % v)) != OK: return fail("The world could not be copied")
	var f := FileAccess.open(Lint.PUBLISHED, FileAccess.WRITE); f.store_string(JSON.stringify(out, "\t", false) + "\n"); f.close()
	print("%s and tests/data/worlds/%s.sav written, format %d" % [Lint.PUBLISHED.trim_prefix("res://"), v, out.format]); quit()
