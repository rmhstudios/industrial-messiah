extends Feature
## What is seen of a raid beyond the raiders themselves: the banner of their leader, the shields on wheels, the colours of a house that comes to help, and
## the lamps that burn low before an ambush. The rules are in scripts/sim/parts/raids.gd.

const POLE := 0.62; const PENNON := 0.38   ## how large the banner of a camp is on the back of their leader, and on that of a friend
const BACK := Vector3(0.0, 0.42, 0.24)     ## where its foot is on whoever carries it, from the ground between their feet. A small one sits higher, clear of the head
const STAFF := ["twig", "steel", "pit", "gild", "house", "band"]   ## what of it they carry. The stones at its foot stay in the camp
const LOW := 0.13                          ## of the light that is left
var low: Array = []; var _k := 0.0; var _was: Array = []; var _t := 0.0   ## places where lamps burn low, how far they are down, 0 to 1, and where that was last
var flag: Many; var pennon: Many; var cover: Many

func _ready() -> void:
	flag = Many.new("chief", _banner(), 2); pennon = Many.new("friend", _banner(), 8); cover = Many.new("cover", _shield(), 16)
	for m: Many in [flag, pennon, cover]: add_child(m)
func state(d: Dictionary) -> void: low = d.get("low", []); if low: _was = low

func step(dt: float) -> void:
	_t += dt; var led := []; var helps := []; var covers := []; var foe := 0; var friend := 0
	for e: Dictionary in w.ents.view.values():
		if e.kind == "guard" and e.house >= 0 and e.sub != "light": helps.append(_on(e, PENNON)); friend = e.house
		elif e.kind == "enemy" and Data.ENEMIES[e.sub].get("lead", false): led.append(_on(e, POLE)); foe = e.house
		elif e.sub == "cover": covers.append(_stand(e)); foe = e.house
	flag.show_(led, foe); pennon.show_(helps, friend); cover.show_(covers, foe); _dim(dt)
## On their back, upright, and it leans a little with every step.
func _on(e: Dictionary, k: float) -> Transform3D:
	var b := Basis(Vector3.UP, e.yaw); return Transform3D(b * Basis(Vector3.RIGHT, 0.06 + minf(e.spd, 6.0) * 0.012 * (1.0 + 0.5 * sin(_t * 9.0 + e.id))) * Basis.from_scale(Vector3.ONE * k), Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y), e.pos.y) + b * (BACK + Vector3.UP * (POLE - k) * 2.4))
## It rolls over the ground as it lies, and gives way to a blow.
func _stand(e: Dictionary) -> Transform3D:
	var n := w.terrain.normal(e.pos.x, e.pos.y); var f := Vector3(-sin(e.yaw), 0, -cos(e.yaw)); var side := f.cross(n).normalized(); var b := Basis(side, n, side.cross(n)).orthonormalized()
	return Transform3D(b * Basis(Vector3.RIGHT, -0.14 * e.flash), Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y), e.pos.y))
## After `BuildView` has set them, so what it set is taken down from.
func _dim(dt: float) -> void:
	_k = move_toward(_k, 1.0 if low else 0.0, dt * (0.5 if low else 1.5)); if _k <= 0.0: return
	for q: Dictionary in w.builds.lamps:
		if not q.l.visible: continue
		for at: Vector2 in _was: if Vector2(q.l.position.x, q.l.position.z).distance_to(at) < Data.RAIDS.dim: q.l.light_energy *= lerpf(1.0, LOW * (1.0 + 0.6 * sin(_t * 11.0 + q.id) * sin(_t * 4.7)), _k); break
func warm(stand: Node3D) -> void: for l: Array in [_banner(), _shield()]: var m := Many.new("", l, 1); stand.add_child(m); m.show_([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.01), Vector3.ZERO)], 0)

# ---------------------------------------------------------------- what they are made of
static func _banner() -> Array:
	var r := []; for q in Mats.model("camps/banner"): for i in q.mesh.get_surface_count(): var n := Mats.kind(q.mesh.surface_get_material(i)); if n in STAFF: r.append([n, q.mesh, i, q.xf, 25 if q.name == "cloth" else 0])
	return r
## Of hide over a frame, as high as a man, on two wheels. Its front looks to -Z.
static func _shield() -> Array:
	var by := {}; var put := func(slot: String, m: Mesh, i: int, x: Transform3D) -> void:
		var a := m.surface_get_arrays(i); var o: Array = by.get_or_add(slot, [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]); var from: int = o[0].size(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var turn := x.basis.inverse().transposed()
		for q in v: o[0].append(x * q)
		for q: Vector3 in a[Mesh.ARRAY_NORMAL]: o[1].append((turn * q).normalized())
		if a[Mesh.ARRAY_COLOR] != null and a[Mesh.ARRAY_COLOR].size() == v.size(): o[2].append_array(a[Mesh.ARRAY_COLOR])
		else: for q in v.size(): o[2].append(Color.WHITE)
		for q: int in a[Mesh.ARRAY_INDEX]: o[3].append(from + q)
	var beam := func(a: Vector3, b: Vector3, r: float) -> void: var c := CylinderMesh.new(); c.top_radius = r * 0.8; c.bottom_radius = r; c.height = a.distance_to(b); c.radial_segments = 7; c.rings = 1; var y := a.direction_to(b); var x := y.cross(Vector3(0.3, 0.1, 1.0)).normalized(); put.call("twig", c, 0, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))
	var lean := func(x: float, y: float) -> Vector3: return Vector3(x, y, -0.30 + 0.16 * (y - 0.3) + 0.26 * pow(absf(x) / 1.15, 2.0))   # it bellies out to the front, and leans back
	for q in [["leather", 0.0, 1.0], ["pit", 0.045, -1.0]]:   # outside and inside
		const N := 10; const M := 7; var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var n := PackedVector3Array(); var t := PackedInt32Array()
		for j in M + 1: for i in N + 1:
			var x := (i / float(N) * 2.0 - 1.0) * 1.15; var top := 2.05 + 0.12 * absf(sin(i * 1.57)) - 0.16 * pow(absf(x) / 1.15, 3.0); var y := lerpf(0.26, top, j / float(M)); var at: Vector3 = lean.call(x, y); v.append(at + Vector3(0, 0, q[1] + 0.018 * sin(x * 7.0 + y * 5.0))); n.append(Vector3(-0.45 * x, 0.16, -1.0).normalized() * q[2])
		for j in M: for i in N: var k := j * (N + 1) + i; t.append_array(PackedInt32Array([k, k + 1, k + N + 2, k, k + N + 2, k + N + 1] if q[2] > 0.0 else [k, k + N + 2, k + 1, k, k + N + 1, k + N + 2]))
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = t; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); put.call(q[0], m, 0, Transform3D.IDENTITY)
	for x in [-1.12, -0.42, 0.42, 1.12]: beam.call(lean.call(x, 0.16) + Vector3(0, 0, 0.08), lean.call(x, 2.32) + Vector3(0, 0, 0.08), 0.05)
	for y in [0.5, 1.75]: for x in [-1, 1]: beam.call(lean.call(x * 1.25, y) + Vector3(0, 0, 0.12), lean.call(0.0, y) + Vector3(0, 0, 0.12), 0.045)
	for x in [-0.55, 0.55]: beam.call(Vector3(x, 0.44, 1.05), lean.call(x, 1.7) + Vector3(0, 0, 0.1), 0.045); beam.call(Vector3(x, 0.44, 1.05), lean.call(x, 0.44), 0.045)   # what they push it by
	beam.call(Vector3(-1.42, 0.44, 0.25), Vector3(1.42, 0.44, 0.25), 0.055)
	for x in [-1.38, 1.38]: for q in Mats.model("chariot_wheel"): for i in q.mesh.get_surface_count(): if Mats.kind(q.mesh.surface_get_material(i)) == "gild": put.call("dark", q.mesh, i, Transform3D(Basis.from_scale(Vector3.ONE * 0.8), Vector3(x, 0.44, 0.25)) * q.xf)
	for q in Mats.model("keeps/shield"): for i in q.mesh.get_surface_count(): put.call(Mats.kind(q.mesh.surface_get_material(i)), q.mesh, i, Transform3D(Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, 0.16) * Basis.from_scale(Vector3.ONE * 0.62), Vector3(0, -0.78, 0.20)) * q.xf)
	var r := []; for slot: String in by: var o: Array = by[slot]; var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = o[0]; a[Mesh.ARRAY_NORMAL] = o[1]; a[Mesh.ARRAY_COLOR] = o[2]; a[Mesh.ARRAY_INDEX] = o[3]; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); r.append([slot, m, 0, Transform3D.IDENTITY, 0])
	return r

## Many of one thing, drawn at once, its cloth in the colour of one house.
class Many extends Node3D:
	var mm: Array = []; var dyed: Array = []; var house := -1; var n := 0
	func _init(id: String, parts: Array, cap: int) -> void:
		name = "many_" + id
		for q: Array in parts:
			var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (q[1] as Mesh).surface_get_arrays(q[2])); var mat := Mats.slot(q[0], q[4])
			if q[0] == "house": mat = mat.duplicate(); dyed.append(mat)
			mesh.surface_set_material(0, mat); var m := Mats.multi(mesh, cap, false); m.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(m); mm.append([m.multimesh, q[3]])
	func show_(l: Array, of: int) -> void:
		if l and of != house: house = of; for m: ShaderMaterial in dyed: m.set_shader_parameter("tint", (Data.HOUSES[of].color as Color).lightened(0.12))
		if n == 0 and l.is_empty(): return
		n = mini(l.size(), mm[0][0].instance_count); for q: Array in mm: q[0].visible_instance_count = n; for i in n: q[0].set_instance_transform(i, l[i] * (q[1] as Transform3D))
