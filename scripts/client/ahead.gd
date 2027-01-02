class_name Ahead
extends Node
## Reads from disk what a game will need while you are still in the menu, off the main thread and one thing at a time, so that neither the
## menu nor the start of a game stands still. Under the loading picture nobody minds a busy disk, then it takes several at once.

const FIRST := ["worker", "trooper", "champion"]   ## with assets/models/wear what "Your likeness" shows
static var _kept := {}; static var _left := PackedStringArray(); static var _listed := false; static var hurry := false
var _on := PackedStringArray()

func _ready() -> void:
	if _listed: return
	_listed = true; var seen := {}
	var models := FIRST + Array(Models.names("wear")); var textures := Array(ResourceLoader.list_directory("res://assets/textures")).filter(func(f: String): return f.get_extension() in ["glb", "png"])
	var rest := Array(Models.names()).filter(func(n: String): return not n.begins_with("temple"))
	for p: String in models.map(Models.path) + textures.map(func(f: String): return "res://assets/textures/" + f) + rest.map(Models.path):
		if not seen.has(p): seen[p] = true; _left.append(p)
	_left.reverse()
func _process(_dt: float) -> void:
	for p in _on.duplicate():
		var s := ResourceLoader.load_threaded_get_status(p); if s == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		_on.remove_at(_on.find(p)); if s == ResourceLoader.THREAD_LOAD_LOADED: _kept[p] = ResourceLoader.load_threaded_get(p); if not hurry: return   # one a frame, handing it over takes a moment
	while _left and _on.size() < (4 if hurry else 1): var p := _left[-1]; _left.resize(_left.size() - 1); if ResourceLoader.load_threaded_request(p) == OK: _on.append(p)
	if done(): hurry = false; set_process(false)
func done() -> bool: return _left.is_empty() and _on.is_empty()
## Is everything here that "Your likeness" shows?
func folk() -> bool: return not Array(_left).any(func(p: String): return p.contains("/wear/")) and not Array(_on).any(func(p: String): return p.contains("/wear/"))
## The world is up and holds what it uses.
static func forget() -> void: _kept.clear()
