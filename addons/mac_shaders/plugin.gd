@tool
extends EditorPlugin
## Only a Mac can compile shaders for Metal. They are filed under a fingerprint of their code, so a Mac build made elsewhere
## takes them from an earlier one. tools/ci/mac_shaders.sh puts them into `mac_shaders/`. Changed ones are compiled by the job Mac.
## There (tools/ci/mac_bake.sh sets METAL_XCRUN) one at a time: Godot gives two threads the same temporary file now and then, and one of them packs an
## empty shader. The editor heeds no setting for its threads, so all but one of those that may pack shaders wait here until the export is done.
var _pack: Pack
func _enter_tree() -> void: _pack = Pack.new(); add_export_plugin(_pack)
func _exit_tree() -> void: remove_export_plugin(_pack)
class Pack extends EditorExportPlugin:
	var _free := Semaphore.new(); var _held: Array[int] = []
	func _get_name() -> String: return "MacShaders"
	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		if OS.has_environment("METAL_XCRUN"): _one_thread()
		if not "macos" in features or OS.get_name() == "macOS": return
		var n := _add("res://mac_shaders"); print("MAC SHADERS ", n)
	func _export_end() -> void:
		if _held: _free.post(_held.size())
		for i in _held: WorkerThreadPool.wait_for_task_completion(i)
		_held.clear()
	func _one_thread() -> void:   # as many as Godot's editor lets work on tasks of low priority: main.cpp, WorkerThreadPool::init(-1, 0.75)
		var n := OS.get_processor_count()
		for i in clampi(int(n * 0.75), 1, maxi(n - 1, 1)) - 1: _held.append(WorkerThreadPool.add_task(_free.wait))
		print("ONE THREAD packs shaders, ", _held.size(), " wait")
	func _add(dir: String) -> int:
		var n := 0; var d := DirAccess.open(dir)
		if d == null: return 0
		for s in d.get_directories(): n += _add(dir + "/" + s)
		for f in d.get_files():
			if f.ends_with(".cache"): add_file((dir + "/" + f).replace("res://mac_shaders", "res://.godot/shader_cache"), FileAccess.get_file_as_bytes(dir + "/" + f), false); n += 1
		return n
