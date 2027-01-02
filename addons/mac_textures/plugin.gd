@tool
extends EditorPlugin
## Godot packs every texture twice into a build for Apple chips: for the graphics of a PC (s3tc, bptc) and for those of a phone (etc2, astc). A Mac reads the
## first of them that it can, and those for a PC stand first and every Mac can. So the others were 100 MB that nobody ever read. They stay out.
var _pack := Pack.new()
func _enter_tree() -> void: add_export_plugin(_pack)
func _exit_tree() -> void: remove_export_plugin(_pack)
class Pack extends EditorExportPlugin:
	const TWIN := {etc2 = "s3tc", astc = "bptc"}
	var _on := false; var _n := 0
	func _get_name() -> String: return "MacTextures"
	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void: _on = "macos" in features; _n = 0
	func _export_end() -> void: if _on: print("MAC TEXTURES ", _n, " packed once")
	func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
		if not _on or not FileAccess.file_exists(path + ".import"): return
		var c := ConfigFile.new(); if c.load(path + ".import") != OK: return
		var twice := TWIN.keys().filter(func(k: String) -> bool: return c.has_section_key("remap", "path." + k) and c.has_section_key("remap", "path." + TWIN[k])); if twice.is_empty(): return
		for k: String in twice: c.erase_section_key("remap", "path." + k)
		for k: String in ["deps", "params"]: if c.has_section(k): c.erase_section(k)   # as Godot does
		skip(); add_file(path + ".import", c.encode_to_text().to_utf8_buffer(), false); _n += 1
		for k: String in c.get_section_keys("remap"): if k.begins_with("path."): var f: String = c.get_value("remap", k); add_file(f, FileAccess.get_file_as_bytes(f), false)
