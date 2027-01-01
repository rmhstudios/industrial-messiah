class_name RayTracing
extends Node
## Mirrors the scene for hardware rays and drives RTEffect. Costs nothing while the setting is off.
## Main thread: collects meshes once, scenery when it changes, everything that moves each frame. Render thread: everything on the GPU.

const MODEL := {worm = "serpent_head", wreck = "harvester"}   ## which model a kind of thing wears, where the names differ
const NEAR_BUILD := 260.0; const NEAR_BELT := 70.0; const NEAR_ROCK := 200.0; const NEAR_TREE := 110.0; const NEAR_RUNG := 120.0; const MAX := 4000
const STILL := [0, 6, 7, 8, 9, 10, 20, 22]   ## clockwork that stays where the tracer has it, see ANIM in Mats. All other kinds, trees and flowers move through their own still copy
var _split := {}   ## part -> [names its still and its moving triangles go by]
var w: World; var fx: RTEffect; var comp: Compositor; var _key := []; var on := false; var _rocks := {}; var _sent := {}; var _cells := {}; var known := {}   ## models that can be traced
func _ready() -> void: process_priority = 100; Settings.changed.connect(_opts); _opts()
func _opts() -> void:
	on = Settings.v.rt > 0 and RT.supported(); RenderingServer.global_shader_parameter_set("rays", float(on)); if on and fx == null: _build()
	if w.player.cam: w.player.cam.compositor = comp if on else null
	if fx: fx.level = Settings.v.rt; fx.half = Settings.v.rays == 0 and fx.level < 7; fx.reset = true; _key = []
## What light bounces off the ground takes its colour: white in winter, tawny in autumn.
var _ground := Color("c6cbb6"); var _year := Vector4.ZERO
func season(weights: Vector4) -> void:
	if weights.distance_to(_year) < 0.02 and weights != Vector4.ZERO: return
	_year = weights; _ground = Color("c6cbb6").lerp(Color("cdb083"), weights.z).lerp(Color("eef1fb"), weights.w); if fx: fx.ground(_ground.srgb_to_linear())
func _exit_tree() -> void: if fx: RenderingServer.call_on_render_thread(fx.release)

func _build() -> void:
	fx = RTEffect.new(); comp = Compositor.new(); comp.compositor_effects = [fx]; var t: Array = w.terrain.nat.rt_mesh(2); var sand := _ground.srgb_to_linear(); var rock := Color("a08fae").srgb_to_linear()
	fx.add_mesh("terrain", [[t[0], t[1], t[2], sand, 1.0, Color.BLACK, 0.0, 1]]); fx.mats.append([rock, 1.0, Color.BLACK, 0.0, 1, 0, 0]); fx.add_mesh("person/", [_person()])
	var moving := func(m: ShaderMaterial, kind: int) -> bool: var form = m.get_shader_parameter("form"); return not kind in STILL or (form != null and int(form) in [1, 2, 3])
	for f in ResourceLoader.list_directory("res://assets/models"):
		var n := f.get_basename(); if not f.ends_with(".glb") or n in ["worker", "trooper", "champion", "pilgrim", "pilgrim_far", "pilgrim_shade"]: continue
		var parts := Mats.model(n); known[n] = true
		for p in parts:
			if p.name == "cloud": continue   # the one over the Tower of Babel throws no shadow, with rays or without
			var geo := []; var loose := []; var kind: int = Mats.ANIM.get(n + "/" + p.name, 0); var all := false; for i in p.mesh.get_surface_count():
				var a: Array = p.mesh.surface_get_arrays(i); var m: ShaderMaterial = p.mesh.surface_get_material(i)
				if Mats.kind(m) == "gleam": continue   # light round an eye, nothing solid
				var gl = m.get_shader_parameter("glow"); var e: Color = (gl * float(m.get_shader_parameter("glow_power"))) if gl is Color else Color.BLACK
				all = all or moving.call(m, kind); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var turns := PackedInt32Array()
				if kind == 9 and a[Mesh.ARRAY_TEX_UV]:   # small wheels in a hull: they go by themselves, uv.x is what they do
					var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var rest := PackedInt32Array()
					for k in range(0, ix.size(), 3): (turns if uv[ix[k]].x > 0.5 else rest).append_array(ix.slice(k, k + 3))
					ix = rest
				var one := [a[Mesh.ARRAY_VERTEX].to_byte_array(), a[Mesh.ARRAY_NORMAL].to_byte_array(), ix.to_byte_array(), (m.get_shader_parameter("tint") as Color).srgb_to_linear() * 1.25, m.get_shader_parameter("rough"), e, m.get_shader_parameter("metallic"), 0]
				if not ix.is_empty(): geo.append(one)
				if not turns.is_empty(): var two := one.duplicate(); two[2] = turns.to_byte_array(); loose.append(two)
			var name: String = n + "/" + p.name; var by := []
			if not geo.is_empty(): fx.add_mesh(name, geo); by.append(name); if all: fx.layer[name] = 16 if kind == 32 else 8
			if not loose.is_empty(): fx.add_mesh(name + "~", loose); fx.layer[name + "~"] = 8; by.append(name + "~")
			_split[name] = by
func _person() -> Array:
	var st := SurfaceTool.new(); for b in [[Vector3(0, 1.62, 0), Vector3(0.24, 0.30, 0.26)], [Vector3(0, 1.18, 0), Vector3(0.44, 0.62, 0.28)], [Vector3(-0.12, 0.44, 0), Vector3(0.18, 0.88, 0.2)], [Vector3(0.12, 0.44, 0), Vector3(0.18, 0.88, 0.2)], [Vector3(-0.31, 1.1, 0), Vector3(0.12, 0.66, 0.14)], [Vector3(0.31, 1.1, 0), Vector3(0.12, 0.66, 0.14)], [Vector3(0, 0.95, 0.16), Vector3(0.52, 1.1, 0.05)]]: var q := BoxMesh.new(); q.size = b[1]; st.append_from(q, 0, Transform3D(Basis(), b[0]))
	var a := st.commit_to_arrays(); return [a[0].to_byte_array(), a[1].to_byte_array(), a[Mesh.ARRAY_INDEX].to_byte_array(), Color("e9dccb").srgb_to_linear(), 0.9, Color.BLACK, 0.0, 0]

func _process(_d: float) -> void:
	if w.between and w.between.n > 1 and not w.between.fresh: return
	if on and fx.failed != "": RT.broken = fx.failed; Settings.changed.emit()   # back to ordinary shadows, for this session
	if on: Probe.go(); _frame(); Probe.lap("ray tracing")
func _frame() -> void:
	var c := w.cam_pos(); fx.enabled = not Data.apart(c.x); if not fx.enabled: return   # it knows nothing of the caverns and the clouds
	var key := [w.builds.changes, w.garden.changes, Vector3i(c / 24.0)]; var names = null; _cells = {}; if key != _key: _key = key; names = _statics(c)
	var dyn: Array = []
	for e in w.ents.view.values():
		if e.get("node") and (e.kind != "worm" or e.node.visible): _node(dyn, e.sub if Data.GIANTS.has(e.sub) else MODEL.get(e.kind, String(e.kind)), e.node)
		if e.get("lift"): _node(dyn, e.lift.kind, e.lift.body)
		if not e.get("node") and e.kind != "chariot" and e.pos.distance_to(Vector2(c.x, c.z)) < 120.0: dyn.append(["person/", Transform3D(Basis(Vector3.UP, e.yaw).scaled(Vector3.ONE * (1.18 if e.sub == "champion" else 1.0)), Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y), e.pos.y))])
	for q in w.feature("village").traced(c, NEAR_BUILD, NEAR_RUNG): for m: String in _split.get(q[0], []): dyn.append([m, q[1]])
	var fire: Feature = w.feature("chariots"); if fire: for q in fire.bodies(): if q[1].origin.distance_to(c) < 200.0: for p in Mats.model(q[0]): dyn.append([q[0] + "/" + p.name, q[1] * p.xf])
	var clay: Feature = w.feature("servants"); if clay: for x: Transform3D in clay.bodies(c, 90.0): dyn.append(["servant/body", x])
	var beasts: Feature = w.feature("beasts"); if beasts: for q in beasts.bodies(c, 120.0): for p in Mats.model(q[0]): dyn.append([q[0] + "/" + p.name, q[1] * p.xf])
	if w.ents.worm_mm.visible: for x: Transform3D in w.ents.worms.rings(): if x.origin.distance_to(c) < 500.0: for p in Mats.model("serpent_seg"): dyn.append(["serpent_seg/" + p.name, x * p.xf])
	for id in w.ents.people: var p: Dictionary = w.ents.people[id]; if id != w.my_id and p.has("at") and p.at.distance_to(c) < 120.0: dyn.append(["person/", Transform3D(Basis(Vector3.UP, p.yaw), p.at)])
	var flood: Feature = w.feature("flood"); if flood: for q in flood.bodies(): _node(dyn, q[0], q[1])
	var temple: Feature = w.feature("temple"); if temple: for q in temple.bodies(): _node(dyn, q[0], q[1])
	var many: Feature = w.feature("multitude"); if many: for x: Transform3D in many.bodies(c): dyn.append(["person/", x])
	var me := w.player; if me.vehicle == 0 and not me.dead: dyn.append(["person/", Transform3D(Basis(Vector3.UP, me.body_yaw), me.pos)])
	var cm := get_viewport().get_camera_3d(); fx.near_far = Vector2(cm.near, cm.far); fx.sea = w.fac.water if not w.player.within else -INF; fx.submit(_cells, names, dyn, w.sky)
func _node(out: Array, model: String, n: Node3D) -> void:
	if model in Lifter.KIT: for k: Node3D in n.get_children(): out.append([model + "/" + String(k.get_meta("part", k.name)), k.global_transform]) # arms and fans are copies
	if model in Lifter.KIT: return
	if model == "harvester": for u in EntView.UNITS: out.append(["harvester/tread", n.global_transform * Transform3D(Basis.IDENTITY, u)])   # drawn four times
	if known.has(model): for p in Mats.model(model): var k: Node3D = null if p.name == "tread" else n.get_node_or_null(NodePath(p.name)); if k and (k.visible or not model.begins_with("ark")): out.append([model + "/" + p.name, k.global_transform])
## Scenery goes over in cells of 64 m, the same ones BuildView draws. Only cells that changed are sent again.
func _statics(c: Vector3) -> Array:
	var out := {}; var near: Array = [[-1.0, "terrain"]]; var c2 := Vector2(c.x, c.z)
	if _rocks.is_empty():
		out.terrain = [["terrain", Transform3D.IDENTITY]]; _rocks.none = [Vector2.INF, 0.0]
		for s in w.statics:
			var o: Vector3 = s[1].origin; var g := Vector2i(floori(o.x / 64.0), floori(o.z / 64.0)); var k := "r%d,%d" % [g.x, g.y]; if not out.has(k): out[k] = []; _rocks[k] = [(Vector2(g) + Vector2(0.5, 0.5)) * 64.0, NEAR_ROCK]
			if not String(s[0]).begins_with("rock"): _rocks[k][1] = 400.0
			for p in Mats.model(s[0]): out[k].append([s[0] + "/" + p.name, s[1] * p.xf])
	for k in _rocks: var d: float = _rocks[k][0].distance_to(c2) - 32.0; if d < _rocks[k][1]: near.append([d, k])
	for k: String in w.builds.cells:
		var b: Dictionary = w.builds.cells[k]; var n := k.split(","); var d := ((Vector2(n[0].to_int(), n[1].to_int()) + Vector2(0.5, 0.5)) * 64.0).distance_to(c2) - 32.0; if d > (NEAR_BELT if n[2] in BuildView.SMALL or n[2].begins_with("corner") else NEAR_BUILD): continue
		near.append([d, k]); if _sent.get(k) == b.ver: continue
		_sent[k] = b.ver; var L := []; for p in Mats.model(n[2]): for m: String in _split.get(n[2] + "/" + p.name, []): for i in b.xf.size(): var high := w.builds.stands(b.ids[i], n[2] + "/" + p.name); if high > 0.0: L.append([m, b.xf[i] * p.xf.scaled_local(Vector3(1.0, high, 1.0))])
		out[k] = L
	for k: String in w.garden.trees:   # fields of trees, see Garden
		var b: Dictionary = w.garden.trees[k]; var n := k.trim_prefix("t").split(","); var d := ((Vector2(n[0].to_int(), n[1].to_int()) + Vector2(0.5, 0.5)) * Garden.LAYERS[4][0]).distance_to(c2) - 26.0; if d > NEAR_TREE: continue
		near.append([d + 20.0, k]); if _sent.get(k) == b.ver: continue
		_sent[k] = b.ver; var L := []; for x in b.xf: for p in Mats.model(x[0]): L.append([x[0] + "/" + p.name, x[1] * p.xf])
		out[k] = L
	near.sort_custom(func(a, b): return a[0] < b[0]); _cells = out; return near.map(func(a): return a[1])
