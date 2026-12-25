class_name Warm
extends CanvasLayer
## Shows everything once behind a cover before play starts, so that no model is loaded and no shader is compiled at the
## moment it first appears. Leaves by itself.

const FRAMES := 24; const TABS := ["build", "research", "market", "map", "stores", "deeds"]
var w: World; var cover := ColorRect.new(); var stand := Node3D.new(); var n := 0

func _ready() -> void:
	layer = 90; cover.color = Color.BLACK; if not _skip(): Loading.open(get_tree())
	cover.set_anchors_preset(Control.PRESET_FULL_RECT); cover.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(cover); w.add_child(stand)
	for f in ResourceLoader.list_directory("res://assets/models"):
		var m := f.get_basename(); if f.ends_with(".glb") and not m in ["worker", "trooper", "champion"]: var k := Mats.node(m); k.scale = Vector3.ONE * 0.01; stand.add_child(k)
	var sp := MeshInstance3D.new(); sp.mesh = w.tv.spray_mesh(); sp.scale = Vector3.ONE * 0.05; stand.add_child(sp)
	var b := w.ents._bubble(Color.WHITE); if b.get_parent(): b.reparent(stand)
	else: stand.add_child(b)
func _process(_dt: float) -> void:
	n += 1; var c := get_viewport().get_camera_3d(); if c == null: return
	var at := c.global_position - c.global_basis.z * 12.0; stand.position = at
	if n == 2: for k in Fx.BURSTS: w.fx.burst(k, at)
	if n == 2: w.fx.sparks(at); w.fx.beam(at, at + Vector3.UP, Color.BLACK); w.fx.flash(at, Color.BLACK, 0.1, 5.0, 0.2)
	if n >= 4 and n - 4 < TABS.size() and not _skip(): w.hud.rehearse(TABS[n - 4])
	if n == 3: _letters()
	if n == FRAMES or _skip():
		Loading.done()
		stand.queue_free(); set_process(false); for l in cover.get_children(): l.queue_free()   # letters would stay behind while the cover fades
		var t := create_tween(); t.tween_property(cover, "color:a", 0.0, 0.0); t.tween_callback(queue_free)
## Drawing a letter for the first time in a size is slow. These are the sizes that pop up during play, outside of windows.
func _letters() -> void:
	var all := ""; for i in range(32, 127): all += char(i)
	for q in [[14, "body", 400, 0], [13, "body", 400, 0], [16, "body", 600, 0], [18, "body", 300, 0], [58, "title", 200, 22], [9, "body", 500, 0], [10, "body", 700, 0], [12, "body", 700, 0]]: var l := UI.label(all + "✦◎", q[0], Color.BLACK, q[1], q[2], q[3]); cover.add_child(l)
func _skip() -> bool: return w.director != null and not Probe.on
