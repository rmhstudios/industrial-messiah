class_name Warm
extends CanvasLayer
## Shows everything once behind a cover before play starts, so that no model is loaded and no shader is compiled at the
## moment it first appears. Leaves by itself.

const FRAMES := 24; const TABS := ["build", "deck", "research", "market", "map", "stores", "deeds", "garage", "airfield", "nest", "jetty", "workshop", "orders", "pins", "tasks"]
var w: World; var cover := ColorRect.new(); var stand := Node3D.new(); var n := 0

static var up := false   ## the cover is there: pictures take as long as they like, see Between
func _enter_tree() -> void: up = true
func _exit_tree() -> void: up = false
func _ready() -> void:
	layer = 90; cover.color = Color.BLACK; if not Net.title and not Crossing.lies(): Loading.open(get_tree())
	cover.set_anchors_preset(Control.PRESET_FULL_RECT); cover.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(cover); w.add_child(stand)
	if _skip(): return   # staged pictures wait for nothing they do not show
	if Net.title: return   # a picture, see tools/trailer/still.gd
	for f in ResourceLoader.list_directory("res://assets/models"):   # of the temple only the bare site: its feature shows the stages this world has
		var m := f.get_basename(); if f.ends_with(".glb") and not m in ["worker", "trooper", "champion", "pilgrim", "pilgrim_far", "pilgrim_shade"] and (m == "temple" or not m.begins_with("temple")): var k := Mats.node(m); k.scale = Vector3.ONE * 0.01; stand.add_child(k); for p: Dictionary in Mats.model(m): if p.has("shade"): var d := MeshInstance3D.new(); d.mesh = p.shade; d.transform = p.xf; d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; k.add_child(d)
	w.player.cab.rehearse(stand); PlayerGhosts.rehearse(stand); var sp := MeshInstance3D.new(); sp.mesh = w.tv.spray_mesh(); sp.scale = Vector3.ONE * 0.05; stand.add_child(sp)
	var b := w.ents._bubble(Color.WHITE); if b.get_parent(): b.reparent(stand)
	else: stand.add_child(b)
	Goods.warm()
	for f: Feature in w.features.values(): f.warm(stand)
func _page(t: String) -> void:
	var f: Feature = w.feature(t); if f: f.rehearse(true)
	w.hud.rehearse(t); if f: f.rehearse(false)
func _process(_dt: float) -> void:
	n += 1; var c := get_viewport().get_camera_3d(); if c == null: return
	var at := c.global_position - c.global_basis.z * 12.0; stand.position = at
	if n == 2: for k in Fx.BURSTS: w.fx.burst(k, at)
	if n == 2: w.fx.sparks(at); w.fx.beam(at, at + Vector3.UP, Color.BLACK); w.fx.flash(at, Color.BLACK, 0.1, 5.0, 0.2)
	var tabs: Array = TABS + w.features.keys(); if n >= 4 and n - 4 < tabs.size() and not _skip(): _page(tabs[n - 4])
	if n == 3: _letters()
	if n == FRAMES + w.features.size() and Settings.auto and not _skip() and not Probe.on and not Net.title and DisplayServer.get_name() != "headless": Settings.trying = true
	if Settings.trying and not _skip(): if _try(): return
	if n >= FRAMES + w.features.size() or _skip():
		Ahead.forget(); Loading.done(); Crossing.done(); if _skip() and is_instance_valid(Loading.now): Loading.now.queue_free()
		stand.queue_free(); set_process(false); for l in cover.get_children(): l.queue_free()   # letters would stay behind while the cover fades
		var t := create_tween(); t.tween_property(cover, "color:a", 0.0, 0.0); t.tween_callback(queue_free)
## Times some pictures, and again after every change of the preset. The models stay up for the first ones, so that new shaders are ready too.
var _k := 0; var _took: Array[float] = []; var _was := 0; var _blind := false
func _try() -> bool:
	var now := Time.get_ticks_usec(); var g := Settings.spent(); _k += 1; stand.visible = _k < 6
	if _k == 6: _blind = g <= 0.0; _free(_blind)   # a driver that tells no time: the pictures must not wait for the screen
	if _k > 12: _took.append((now - _was) / 1000.0 if _blind else g)
	_was = now; if _k < 26: return true
	@warning_ignore("integer_division")
	_took.sort(); var ms: float = _took[_took.size() / 2]; _took.clear(); _k = 0; _tries += 1; if _blind: _free(false)
	if Settings.tried(ms, _tries >= TRIES) and _tries < TRIES: return true
	Settings.trying = false; return false
var _tries := 0; const TRIES := 5
func _free(x: bool) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if x else Settings.v.vsync); Engine.max_fps = 0; if not x: Settings.cap()
## Drawing a letter for the first time in a size is slow. These are the sizes that pop up during play, outside of windows.
func _letters() -> void:
	var all := ""; for i in range(32, 127): all += char(i)
	for q in [[14, "body", 400, 0, 0], [15, "body", 400, 0, 0], [15, "body", 500, 0, 0], [16, "body", 500, 0, 0], [14, "body", 500, 0, 0], [14, "body", 700, 0, 0], [13, "body", 700, 0, 0], [15, "body", 700, 0, 0], [17, "body", 600, 0, 0], [13, "body", 600, 0, 5], [14, "body", 600, 0, 5], [15, "body", 600, 0, 5], [22, "num", 700, 0, 0], [26, "num", 700, 0, 0], [44, "num", 300, 5, 0], [46, "title", 300, 14, 0], [29, "title", 600, 0, 0], [15, "slant", 500, 0, 0], [14, "num", 700, 0, 0], [28, "num", 600, 0, 0], [100, "num", 600, 0, 6], [90, "num", 500, 0, 0], [36, "title", 400, 10, 0]]:   # the last is the dark edge of letters that stand on the desert
		var l := UI.label(all + "✦◎", q[0], Color.BLACK, q[1], q[2], q[3]); l.add_theme_constant_override("outline_size", q[4]); cover.add_child(l)
func _skip() -> bool: return w.director != null and not Probe.on
