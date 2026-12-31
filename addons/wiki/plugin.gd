@tool
extends EditorPlugin
## The player wiki is read inside the game, also offline. docs/ and media/ have a .gdignore and exports leave them out, so this puts its pages in by hand, at their own
## paths. Their pictures too, made small and as WebP to keep downloads small: the path keeps its ending, the reader looks at the bytes. Icons are resources and there already.
var _pack: Pack
func _enter_tree() -> void: _pack = Pack.new(); add_export_plugin(_pack)
func _exit_tree() -> void: remove_export_plugin(_pack)
class Pack extends EditorExportPlugin:
	const DIR := "res://docs/wiki/"
	const WIDE := 960   # no picture is wider
	const GOOD := 0.8   # WebP, lossy
	var _paths: Array[String] = []; var _made: Array[PackedByteArray] = []
	func _get_name() -> String: return "Wiki"
	func _export_begin(_features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		var named := RegEx.create_from_string("(?:\\]\\(|src=\")((?:img|\\.\\./\\.\\./media)/[^)\"\\s]+)")
		var pages := Array(DirAccess.get_files_at(DIR)).filter(func(f: String) -> bool: return f.ends_with(".md")); pages.sort()
		var found := {}; var size := 0
		for f: String in pages:
			var b := FileAccess.get_file_as_bytes(DIR + f); add_file(DIR + f, b, false); size += b.size()
			for m in named.search_all(b.get_string_from_utf8()): found[(DIR + m.get_string(1)).simplify_path()] = true
		_paths.assign(found.keys()); _paths.sort(); _made.resize(_paths.size())
		if _paths: WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_small, _paths.size(), -1, true))   # side by side, in high priority: addons/mac_shaders holds the low one
		for i in _paths.size():
			if _made[i]: add_file(_paths[i], _made[i], false); size += _made[i].size()
			else: push_error("The wiki names a picture that cannot be read: " + _paths[i])
		print("WIKI %d pages, %d pictures, %d KB" % [pages.size(), _paths.size(), roundi(size / 1024.0)])
		_paths.clear(); _made.clear()
	func _small(i: int) -> void:
		var b := FileAccess.get_file_as_bytes(_paths[i]); var p := Image.new()
		if b.is_empty() or (p.load_png_from_buffer(b) if b[0] == 0x89 else p.load_jpg_from_buffer(b)) != OK: return
		if p.get_width() > WIDE: p.resize(WIDE, maxi(roundi(p.get_height() * float(WIDE) / p.get_width()), 1), Image.INTERPOLATE_LANCZOS)
		_made[i] = p.save_webp_to_buffer(true, GOOD)
