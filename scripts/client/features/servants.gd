extends Feature
## The servants of clay as they are seen, and the windows at the potter's house and at a chest within reach of one. What moves comes in packets, and
## NativeClayView in native/src/clay.rs plays it back. The rules are in scripts/sim/parts/servants.gd.

const C := Data.CLAY
const ALL_ := AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200))   ## unused places in a MultiMesh lie in the middle of the world
const JOBS := ["Carry goods between chests", "Lay what is planned", "Raise what lies broken", "Fill the defences"]   ## in the order of Servants.HAUL and those after it
var view := NativeClayView.new(); var _body: MultiMeshInstance3D; var _loads: Array[MultiMeshInstance3D] = []; var _n := 0
var houses := {}                   ## id of a potter's house -> [what they may do, how many, water in its jar]
var chests := {}                    ## id of a chest -> [item, how many it shall hold], or ["", 0] for one they empty
var b: Factory.B                   ## whose window is open
var _own := {}                     ## id of a house -> [until when, its row as I left it]: the next word of the host may still be an old one

func _ready() -> void:
	view.level = w.garden.level; _body = Mats.multi(Mats.model("servant")[0].mesh, NativeClayView.ROOM); _body.custom_aabb = ALL_; add_child(_body)
	var shape := PackedInt32Array([0]); var tone := PackedColorArray([Color.WHITE])
	for k: String in Data.ITEMS: shape.append(w.builds.SHAPES.get(k, 0)); tone.append((Data.ITEMS[k].color as Color).lightened(0.22).srgb_to_linear())
	view.goods(shape, tone)
	for i in w.builds.item_nodes.size():   # as they ride on a stream, but without the leaf they float on
		var from: Mesh = Mats.model(BuildView.MODELS[i])[0].mesh; var had: Mesh = w.builds.item_nodes[i].multimesh.mesh; var mesh := ArrayMesh.new()
		for j in from.get_surface_count():
			if Mats.kind(from.surface_get_material(j)) in ["stem", "marble"]: continue
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, had.surface_get_arrays(j)); mesh.surface_set_material(mesh.get_surface_count() - 1, had.surface_get_material(j))
		var m := Mats.multi(mesh, NativeClayView.ROOM, false, true); m.custom_aabb = ALL_; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); _loads.append(m)
func hello(d: Dictionary) -> void: chests = d.get("marks", {}).duplicate(true)
func state(d: Dictionary) -> void:
	houses = d.duplicate(); var now := Time.get_ticks_msec()
	for id_: int in _own.keys():
		if now > _own[id_][0] or not houses.has(id_): _own.erase(id_)
		else: houses[id_] = [_own[id_][1][0], maxi(houses[id_][1], _own[id_][1][1]), houses[id_][2]]
func swift(q: PackedByteArray) -> void: view.heard(q)
func on(m: String, d: Variant) -> bool:
	match m:
		"clay_mark":
			if d[1]: chests[d[0]] = d[1]
			else: chests.erase(d[0])
			if w.hud.tab == id and b and b.id == d[0]: w.hud.renew()
		"clay_woke": var h: Factory.B = w.fac.all.get(d[0]); if h: Sfx.play("clay_wake", w.terrain.at(h.center()) + Vector3.UP)
		"clay_broke": w.fx.burst("clod", d[0] + Vector3.UP * 0.6); Sfx.play("clay_break", d[0])
		_: return false
	return true

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	if _n == 0 and houses.is_empty(): return
	view.step(dt, w.terrain.nat); _n = view.count(); visible = not w.player.within; _body.visible = _n > 0
	if _n: _body.multimesh.buffer = view.buffer(); _body.multimesh.visible_instance_count = _n
	for i in _loads.size():
		var k := view.loads(i); _loads[i].visible = k > 0; if k: _loads[i].multimesh.buffer = view.load(i); _loads[i].multimesh.visible_instance_count = k
func warm(stand: Node3D) -> void: stand.add_child(Mats.node("servant"))
func bodies(from: Vector3, reach: float) -> Array: return view.bodies(from, reach) if _n and visible else []

# ---------------------------------------------------------------- where you look
func aim(_o: Vector3, dir: Vector3) -> Dictionary:
	if houses.is_empty() or w.player.within: return {}
	var p := w.player
	for i in 10:
		var q := p.pos + Vector3.UP * 1.2 + dir * i * 0.6; var at: Factory.B = w.fac.at(Vector2i(floori(q.x * 0.5), floori(q.z * 0.5))); if at == null: continue
		if Factory.gap(at, p.p2()) > C.wake or not (at.kind == "potter" or Servants.served(w.fac, at)): return {}
		return {use = "clay", b = at, text = at.def.name + w.feature("trowel").numeral(at) + ("   " + _said(at) if _said(at) else "")}
	return {}
func _said(at: Factory.B) -> String:
	if at.kind == "potter": var h: Array = houses.get(at.id, [0, 0, 0]); return "no water" if h[2] == 0 and h[1] > 0 else "nobody woken yet" if h[1] == 0 else ""
	if not chests.has(at.id): return ""
	var m: Array = chests[at.id]; return "servants empty it" if m[0] == "" else "servants keep %d %s here" % [m[1], String(Data.ITEMS[m[0]].name).to_lower()]
func use(t: Dictionary) -> bool:
	if t.get("use", "") != "clay": return false
	b = t.b; w.player.tools.gesture(Figures.USE); w.hud.open(id); return true

# ---------------------------------------------------------------- the window
func page_size() -> Vector2: return Vector2(620, 420) if b == null or b.kind == "potter" else Vector2(620, 480 if _way() == 2 else 170)
func rehearse(on_: bool) -> void:
	b = Factory.B.new() if on_ else null; if on_: b.type = "potter"; b.def = Data.BUILDINGS.potter; b.kind = "potter"
func draw_page(c: Control) -> void:
	if b == null or not is_instance_valid(b) or b.id and not w.fac.all.has(b.id): w.hud.close.call_deferred(); return
	w.hud.header(c, b.def.name)
	if b.kind == "potter": _house(c)
	else: _chest(c)
func _row() -> Array: return houses.get(b.id, [Servants.ALL, 0, 0])
func _house(c: Control) -> void:
	var hud: Node = w.hud; var top := UI.h(14); c.add_child(top); var pips := UI.pips(0, C.most); top.add_child(pips); var n := UI.label("", UI.NOTE); top.add_child(n); top.add_child(UI.gap())
	var cost := UI.h(6); top.add_child(cost); var wake := UI.button("Wake a servant", _wake, true); top.add_child(wake)
	var jar := UI.h(12); c.add_child(jar); jar.add_child(UI.Chip.make("water", 24)); var g := UI.Gauge.new(UI.Gauge.BAR, Vector2(200, 10), Data.ITEMS.water.color); g.size_flags_vertical = Control.SIZE_SHRINK_CENTER; jar.add_child(g); var dry := UI.label("", UI.NOTE, UI.BAD); jar.add_child(dry)
	c.add_child(UI.line())
	for i in JOBS.size():
		var r := UI.h(16); r.custom_minimum_size.y = 40; r.add_child(UI.label(JOBS[i], UI.TEXT)); if i == 0: r.add_child(UI.label("as you set it at each chest", UI.NOTE, UI.DIM))
		r.add_child(UI.gap()); r.add_child(UI.toggle(_row()[0] >> i & 1 == 1, _job.bind(i))); c.add_child(r)
	var f := func() -> void:
		var h := _row(); pips.have = h[1]; pips.queue_redraw(); n.text = "%d of %d awake" % [h[1], C.most]; g.value = h[2] / 20.0; dry.text = "They work at half their pace, and crack in the sun on withered land" if h[2] == 0 else ""
		var full: bool = h[1] >= C.most; wake.visible = not full; cost.visible = not full; hud.fill_cost(cost, {} if w.gratis else C.cost); wake.disabled = not w.gratis and w.cant_afford(C.cost) != ""
	f.call(); hud.live.append(f)
func _wake() -> void:
	var h := _row(); if h[1] >= C.most: return
	h = [h[0], h[1] + 1, h[2]]; _keep(h); Net.send("clay_wake", [b.id])
func _job(on_: bool, i: int) -> void:
	var h := _row(); _keep([h[0] | 1 << i if on_ else h[0] & ~(1 << i), h[1], h[2]]); Net.send("clay_jobs", [b.id, houses[b.id][0]])
func _keep(h: Array) -> void: houses[b.id] = h; _own[b.id] = [Time.get_ticks_msec() + 1000, h]
## 0: they leave this chest alone, 1: they empty it, 2: they keep something in it.
func _way() -> int: return 0 if not chests.has(b.id) else 1 if chests[b.id][0] == "" else 2
func _chest(c: Control) -> void:
	var way := _way(); var r := UI.h(14); r.add_child(UI.label("Servants of clay", UI.TEXT)); r.add_child(UI.gap()); r.add_child(UI.tabs(["Leave it alone", "Empty it into the stores", "Keep it filled"], way, _set_way)); c.add_child(r)
	if way != 2: return
	var m: Array = chests[b.id]; var g := UI.grid(9, 8)
	for k: String in Data.ITEMS:
		var bt := UI.button("", _choose.bind([k, m[1]]), m[0] == k); bt.custom_minimum_size = Vector2(52, 52); bt.tooltip_text = Data.ITEMS[k].name; var ch := UI.Chip.make(k, 30); ch.position = Vector2(11, 11); bt.add_child(ch); g.add_child(bt)
	w.hud.add_scroll(c, g, Vector2(560, 236)); var q := UI.h(12); q.add_child(UI.label(Data.ITEMS[m[0]].name, UI.TEXT)); q.add_child(UI.gap())
	q.add_child(UI.number(m[1], [10, int(b.def.cap), 10], func(x: float) -> String: return str(int(x)), 1.0, _amount)); c.add_child(q)
func _set_way(i: int) -> void: _choose([[], ["", 0], ["plate", 100]][i])
func _choose(m: Array) -> void: _tell(m); w.hud.rebuild()
func _amount(x: float) -> void: _tell([chests[b.id][0], int(x)])
func _tell(m: Array) -> void:
	if m: chests[b.id] = m
	else: chests.erase(b.id)
	Net.send("clay_chest", [b.id] + m)
