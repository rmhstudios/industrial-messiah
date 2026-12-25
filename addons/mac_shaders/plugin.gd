@tool
extends EditorPlugin
## Only a Mac can compile shaders for Metal. They are filed under a fingerprint of their code, so a Mac build made elsewhere
## takes them from the last release. tools/ci/mac_shaders.sh puts them into `mac_shaders/`. A changed one is compiled at the first start.
var _pack: Pack
func _enter_tree() -> void: _pack = Pack.new(); add_export_plugin(_pack)
func _exit_tree() -> void: remove_export_plugin(_pack)
class Pack extends EditorExportPlugin:
	func _get_name() -> String: return "MacShaders"
	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		if not "macos" in features or OS.get_name() == "macOS": return
		var n := _add("res://mac_shaders"); print("MAC SHADERS ", n)
	func _add(dir: String) -> int:
		var n := 0; var d := DirAccess.open(dir)
		if d == null: return 0
		for s in d.get_directories(): n += _add(dir + "/" + s)
		for f in d.get_files():
			if f.ends_with(".cache"): add_file((dir + "/" + f).replace("res://mac_shaders", "res://.godot/shader_cache"), FileAccess.get_file_as_bytes(dir + "/" + f), false); n += 1
		return n
