extends Feature
## Somebody points at something, and everybody sees where. Hold the key, look, let go. Your own light stands there at once. The rules are in
## scripts/sim/parts/beckon.gd.

const B := Data.BECKON
const PART := preload("res://scripts/sim/parts/beckon.gd")
const SLOTS := 8                ## one for each of a full crew
const HUES := ["3f93e6", "e8553d", "1b9a5c", "d99a1c", "9b5fd0", "d4478c", "159c9c", "8a6a2a"]   ## for whoever wears a robe without a colour
var stood := {}                 ## peer -> {what, id, pos, t, seen}: the lights there are
var holding := false
var aimed := {}                 ## what would be pointed at, {what, id, pos} or {}
var _now := 0.0; var _said: Array[float] = []
var _mesh: ArrayMesh; var _lights: Array[MeshInstance3D] = []

func _ready() -> void:
	_mesh = _make()
	for i in SLOTS:
		var n := MeshInstance3D.new(); n.mesh = _mesh; var m := ShaderMaterial.new(); m.shader = load("res://shaders/beckon.gdshader"); n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 34, 16)); n.visible = false; add_child(n); _lights.append(n)
static func _make() -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var kind := PackedVector2Array(); var ix := PackedInt32Array()
	for k in 3:
		for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(Vector3(q.x - 0.5, 0.5 - q.y, 0)); uv.append(q); kind.append(Vector2(k, 0))
		for i in [0, 1, 2, 0, 2, 3]: ix.append(k * 4 + i)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = kind; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
func warm(stand_: Node3D) -> void:
	var n: MeshInstance3D = _lights[0].duplicate(); n.visible = true; n.scale = Vector3.ONE * 0.05; stand_.add_child(n)

# ---------------------------------------------------------------- your own
func may() -> bool:
	var p := w.player; return p.control and w.hud.win == null and not w.title and not p.puppet and not p.idle() and not (p.on > 0 and SimSeats.inner(p.seat))
func command(a: String) -> bool:
	if a != "beckon": return false
	if may(): holding = true; aimed = pick()
	return true
func released(a: String) -> void:
	if a != "beckon" or not holding: return
	holding = false; if not may() or not _free(): return
	aimed = pick(); if aimed.is_empty(): return
	_said.append(_now); _put(w.my_id, aimed.what, aimed.id, aimed.pos); Net.send("beckon", [aimed.what, aimed.id, aimed.pos]); aimed = {}
func tip() -> String: return "{beckon} look here" if w.st.get("players", []).size() > 1 and may() else ""
func dropped(a: String) -> void: if a == "beckon": holding = false
func _free() -> bool:
	while _said and _now - _said[0] >= B.per: _said.pop_front()
	return _said.size() < B.most
func on(m: String, d: Variant) -> bool:
	if m != "beckon": return false
	if not w.hidden(d[0]): _put(d[0], d[1], d[2], d[3])   # whoever hides gives nothing away
	return true
func _put(peer: int, what: int, id_: int, pos: Vector3) -> void:
	stood[peer] = {what = what, id = id_, pos = pos, t = 0.0, seen = false}; _show(0.0)
	Sfx.play("bell3", null, 0.4, 1.35)

# ---------------------------------------------------------------- what is under the crosshair
## As far as this machine shows the world, and no more than the cap.
func reach() -> float: return minf(B.reach, float(Settings.v.view))
## How far along a way of length `far` one sees before ground, a wall, a roof or a building is in it, and the piece of a room that is, or null.
func blocked(o: Vector3, d: Vector3, far: float) -> Array:
	var hit: Vector3 = w.terrain.nat.raycast(o, d, far); if hit.is_finite(): far = o.distance_to(hit)
	far = minf(far, KeepWalls.reach_at(w.terrain, o, d, far))
	var t := 0.0
	while t < far:   # the native shapes look a hundred metres at a time
		var span := minf(100.0, far - t); var r: float = w.player.solid.reach(o + d * t, d, span); if r < span - 0.01: far = t + r; break
		t += span
	var f: Factory = w.fac
	if not f.shell.is_empty():
		var a := o
		for i in int(ceilf(far * 2.0)):
			var b := o + d * minf((i + 1) * 0.5, far); var wall := f.wall(a, b)
			if wall: return [o.distance_to(a), wall]
			var u := Factory.tile(b)
			for slot in [1, 0]:
				var q := f.piece(u, slot); var top: float = q.level + (Data.ROOM_H if slot == 1 else 0.0) if q else 0.0
				if q and (a.y - top) * (b.y - top) < 0.0: return [o.distance_to(a.lerp(b, (top - a.y) / (b.y - a.y))), q]
			a = b
	return [far, null]
## Whether the line from one to the other is clear. Everything that may hide something from whoever points is in here.
func sees(from: Vector3, to: Vector3) -> bool:
	var v := to - from; var far := v.length() - 0.5
	if not KeepWalls.between(w.terrain, from + Vector3.DOWN * 1.2, to + Vector3.DOWN * 1.2): return false   # `between` asks from the eyes of who stands there
	return far <= 0.0 or blocked(from, v.normalized(), far)[0] >= far - 0.01

## {what, id, pos} for what you look at, or {} for the sky.
func pick() -> Dictionary:
	var p := w.player; return along(p.sky.ray()[0], p.sky.ray()[1])
func along(o: Vector3, d: Vector3) -> Dictionary:
	var max_ := reach() + o.distance_to(w.player.pos); var s := blocked(o, d, max_); var far: float = s[0]
	var best := {}; var least := INF
	for c: Array in _things():   # [what, id, feet, height, girth]
		var feet: Vector3 = c[2]; var near := Geometry3D.get_closest_points_between_segments(o, o + d * max_, feet, feet + Vector3.UP * float(c[3]))
		var t := (near[0] - o).dot(d); if t >= least or t < 0.5 or t > far + float(c[4]) or near[0].distance_to(near[1]) > float(c[4]) + t * 0.012 or feet.distance_to(w.player.pos) > reach(): continue
		if not sees(o, near[1] + Vector3.UP * 0.3) and not sees(o, feet + Vector3.UP * float(c[3])): continue
		least = t; best = _found(c[0], c[1], feet)
	if best: return best
	var hit := o + d * far; if far >= max_ - 0.5 or hit.distance_to(w.player.pos) > reach(): return {}
	var b: Factory.B = s[1]
	if b == null: b = w.fac.at(Factory.tile(hit + d * 0.3))
	if b and (s[1] or hit.y < _base(b) + float(Data.TOP.get(b.type, 2.0)) + 1.0): return _found(PART.BUILDING, b.id, hit - d * 0.15)
	return _found(PART.PLACE, 0, hit)
func _found(what: int, id_: int, pos: Vector3) -> Dictionary: return {what = what, id = id_, pos = pos, t = 0.0, seen = false}
func _base(b: Factory.B) -> float:
	var f := w.fac.level_at(b.pos); return w.terrain.height(b.center().x, b.center().y) if is_nan(f) else f
## Everything that moves and can be pointed at, as this machine shows it.
func _things() -> Array:
	var r := []; var own := w.ents.steered(); var lurks = w.feature("wrath")
	for e: Dictionary in w.ents.view.values():
		if e.id == own or e.id == w.player.on or lurks and lurks.hides(e): continue
		var z := _size(e); r.append([PART.THING, e.id, _feet(e), z.x, z.y])
	for q: int in w.ents.people:
		var a: Dictionary = w.ents.people[q]; if q != w.my_id and not w.hidden(q) and a.has("at") and not a.vehicle and not a.worm: r.append([PART.FRIEND, q, a.at, 1.9, 0.5])
	var beasts = w.feature("beasts")
	if beasts and not w.player.within:
		for i in range(0, beasts.near.size(), 6): var k := int(beasts.near[i + 1]); var h := NativeHerdView.tall(k); r.append([PART.BEAST, k, Vector3(beasts.near[i + 2], beasts.near[i + 3], beasts.near[i + 4]), h * 1.3, maxf(0.4, h * 0.7)])
	return r
## Height and half the width.
func _size(e: Dictionary) -> Vector2:
	if Data.GIANTS.has(e.sub): return Vector2(18.0, Data.GIANTS[e.sub].half.x)
	if Data.BIRDS.has(e.kind): return Vector2(2.0, 1.5)
	if e.kind == "boat": return Vector2(1.2, 1.4)
	return {worm = Vector2(5.0, 4.0), enemy = Vector2(1.9, 0.6), guard = Vector2(1.9, 0.6), harvester = Vector2(4.0, 3.0), thopter = Vector2(2.5, 2.5), airlifter = Vector2(9.0, 8.0), ark = Vector2(8.0, 7.0), wreck = Vector2(3.0, 3.0)}.get(e.kind, Vector2(2.0, 1.5))
func _feet(e: Dictionary) -> Vector3:
	if e.get("node") and is_instance_valid(e.node): return e.node.global_position
	var g: float = w.terrain.height(e.pos.x, e.pos.y); return Vector3(e.pos.x, float(e.get("up", g)) if e.kind == "enemy" else g, e.pos.y)

# ---------------------------------------------------------------- what is seen of a mark
## [where on the ground, metres above it that the light stands], or [] when what was pointed at is gone.
func stands(m: Dictionary) -> Array:
	match m.what:
		PART.THING:
			var e: Dictionary = w.ents.view.get(m.id, {}); if e.is_empty(): return [] if m.seen or m.t > 1.0 else [m.pos, 2.8]
			m.seen = true; m.pos = _feet(e); return [m.pos, _size(e).x + 0.9]
		PART.FRIEND:
			var a: Dictionary = w.ents.people.get(m.id, {}); if m.id == w.my_id: return [w.player.pos, 2.9]
			if a.has("at"): m.pos = a.at
			return [m.pos, 2.9] if not a.is_empty() else []
		PART.BEAST: return [m.pos, NativeHerdView.tall(m.id) + 0.9]
		PART.BUILDING:
			var b: Factory.B = w.fac.all.get(m.id); if b == null: return [] if m.seen or m.t > 1.0 else [m.pos, 1.5]
			m.seen = true
			if b.kind == "shell":
				if b.def.layer == 1 and m.pos.y > b.level + Data.ROOM_H - 0.05 and w.player.cam.global_position.y > b.level + Data.ROOM_H: return [m.pos, 1.5]
				return [Vector3(m.pos.x, b.level, m.pos.z), clampf(m.pos.y - b.level, 1.2, Data.ROOM_H - 0.5)]
			var c := b.center(); return [Vector3(c.x, _base(b), c.y), float(Data.TOP.get(b.type, 2.0)) + 0.9]
	return [m.pos, 2.0]
## What it is, in the words of this machine.
func words(what: int, id_: int) -> String:
	match what:
		PART.BUILDING:
			var b: Factory.B = w.fac.all.get(id_); if b == null: return "Here"
			var bad := w.trouble(b); return b.def.name + (", " + bad if bad else "")
		PART.THING:
			var e: Dictionary = w.ents.view.get(id_, {}); if e.is_empty(): return "Here"
			if e.kind == "enemy": return Data.ENEMIES[e.sub].name
			if e.kind == "worm": return "The old serpent" if e.sub == "old" else "The crooked serpent" if e.sub == "crooked" else "Serpent of the brood" if e.sub == "brood" else "Serpent"
			if Data.GIANTS.has(e.sub): return Data.GIANTS[e.sub].name
			if Data.BIRDS.has(e.kind): return Data.BIRDS[e.kind].name
			if e.kind == "boat": return Data.BOAT.name
			return {harvester = "Harvester", thopter = "Wheel of eyes", airlifter = "Cherub", guard = "Watchman", wreck = "Lost harvester", chariot = "Chariot", ark = "Gopher ark"}.get(e.kind, "Here")
		PART.FRIEND: return String(w.stat(id_)[Rows.Crew.NAME])
		PART.BEAST:
			var k: String = Beasts.KINDS[id_]; var given: String = w.feature("beasts").called(k); return given if given else k.capitalize()
	return "Here"
## Their robe, made strong enough to read. Where it has no colour, or somebody else wears the same, one of their own.
func colour(peer: int) -> Color:
	var robe := func(q: int) -> Color: return Look.robe_of(World.mine() if q == w.my_id else Look.clean(w.looks.get(q)))
	var c: Color = robe.call(peer); var l: Array = w.st.get("players", []); var at := 0; var alone := true
	for i in l.size():
		if l[i][Rows.Crew.PEER] == peer: at = i
		elif robe.call(l[i][Rows.Crew.PEER]) == c: alone = false
	return Color.from_hsv(c.h, clampf(c.s, 0.55, 0.9), clampf(c.v, 0.7, 0.92)) if c.s >= 0.3 and alone else Color(HUES[at % HUES.size()] as String)

func step(dt: float) -> void:
	_now += dt
	if holding and not may(): holding = false
	aimed = pick() if holding else {}
	_show(dt)
func _show(dt: float) -> void:
	var i := 0
	for q: int in stood.keys():
		var m: Dictionary = stood[q]; m.t += dt; var at := stands(m)
		if at.is_empty() or m.t >= B.life or q != w.my_id and (not w.ents.people.has(q) or w.hidden(q)): stood.erase(q); continue
		if i >= SLOTS: break
		var n := _lights[i]; i += 1; n.visible = true; n.global_position = at[0]; var mat: ShaderMaterial = n.material_override
		mat.set_shader_parameter("col", colour(q)); mat.set_shader_parameter("stand", at[1]); mat.set_shader_parameter("shown", clampf(minf(m.t * 6.0, B.life - m.t), 0.0, 1.0))
	for k in range(i, SLOTS): _lights[k].visible = false
## Over each light: who sent it and what it is. While you hold the key: what it would be, quietly.
func marks() -> Array:
	var r := []
	for q: int in stood: var m: Dictionary = stood[q]; var at := stands(m); if at: r.append([_over(at), "%s: %s" % [w.stat(q)[Rows.Crew.NAME], words(m.what, m.id)], colour(q)])
	if holding and aimed: var at := stands(aimed); if at: r.append([_over(at), words(aimed.what, aimed.id), Color(UI.DIM, 0.8) if _free() else UI.FAINT])
	return r
func _over(at: Array) -> Vector3: var far: float = w.player.cam.global_position.distance_to(at[0]); return (at[0] as Vector3) + Vector3.UP * (float(at[1]) + maxf(0.55, far * 0.11))
func map(c: Control, to: Callable) -> void:
	for q: int in stood:
		var p: Vector3 = stood[q].pos; var at: Vector2 = to.call(Vector2(p.x, p.z)); if not at.is_finite(): continue
		var col := colour(q); var k := fmod(_now * 0.9, 1.0); c.draw_circle(at, 5.2, Color(UI.INK, 0.9), true, -1, true); c.draw_circle(at, 3.8, col, true, -1, true); c.draw_arc(at, 5.0 + 8.0 * k, 0, TAU, 24, Color(col, 1.0 - k), 2.0, true)
