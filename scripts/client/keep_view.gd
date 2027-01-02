class_name KeepView
extends Node3D
## One keep as it is seen: where every piece of it goes (`lay`, which tools/keep.gd uses as well), and the pieces that move. It stands at
## `Keeps.frame` and `Keeps.floor_y`, and everything in it is in the metres of its map. What happens to it, the feature `keep` tells it.

## What a keep is built of. `walls` are faces in a chamber, `outer` towards the field and the open sky, one is drawn by lot. ceil: how high the ceiling is, lift: how much higher with each tile from the walls, beam: every which row has one.
## buttress: what leans on the outside, on every which tile. Fires: [model, how far before the wall, how high, how large] on a wall and in the open. light and shade: of its flames, and what is left of the day under a roof.
const STYLE := {
	og = {pre = "", walls = ["wall_a", "wall_a", "wall_a", "wall_b", "wall_c", "wall_a", "wall_d", "wall_a"], outer = ["wall_a", "wall_a", "wall_c"], ceil = 5.25, lift = 0.7, beam = 3, buttress = ["horn", 3], pole = "horn", wallfire = ["wallfire", 0.38, 2.72, 0.75], hearth = ["hearth", 0.0, 2.1, 1.35], light = Color(1.0, 0.62, 0.32), shade = Color(0.62, 0.50, 0.95), dim = 0.26},
	agag = {pre = "agag_", walls = ["wall_a", "wall_b", "wall_a", "wall_b", "wall_a", "wall_c", "wall_a", "wall_b"], outer = ["wall_a"], ceil = 7.4, lift = 0.0, beam = 0, buttress = ["", 1], pole = "agag_mast", wallfire = ["agag_lamp", 0.38, 2.95, 0.55], hearth = ["agag_censer", 0.0, 2.15, 1.0], light = Color(1.0, 0.80, 0.52), shade = Color(0.52, 0.66, 1.0), dim = 0.40},
	nimrod = {pre = "nimrod_", walls = ["wall_a", "wall_b", "wall_a", "wall_c", "wall_b", "wall_a", "wall_d", "wall_b"], outer = ["wall_a"], ceil = 5.25, lift = 0.0, beam = 0, buttress = ["nimrod_brace", 4], pole = "nimrod_post", wallfire = ["nimrod_torch", 0.42, 2.75, 0.6], hearth = ["nimrod_fire", 0.0, 0.45, 1.5], light = Color(1.0, 0.70, 0.30), shade = Color(0.95, 0.76, 0.66), dim = 0.75, power = 8.0},
	tubal = {pre = "tubal_", walls = ["wall_a", "wall_a", "wall_b", "wall_a", "wall_c", "wall_a", "wall_b", "wall_a"], outer = ["wall_a", "wall_b", "wall_a"], ceil = 6.0, lift = 0.6, beam = 3, buttress = ["tubal_buttress", 3], pole = "tubal_pylon", wallfire = ["tubal_cresset", 0.38, 2.75, 0.7], hearth = ["tubal_crucible", 0.0, 1.75, 1.15], light = Color(1.0, 0.50, 0.20), shade = Color(1.0, 0.62, 0.62), dim = 1.0, power = 9.0},
}
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)]   ## north, and on to the left
static func dice(c: int, r: int, of: int) -> int: return absi(hash(Vector3i(c, r, 7))) % of
static func put(o: Dictionary, n: String, p: Vector2, turn: float, y := 0.0, k := Vector3.ONE) -> void:
	if not o.has(n): o[n] = []
	o[n].append(Transform3D(Basis(Vector3.UP, turn * PI * 0.5) * Basis.from_scale(k), Vector3(p.x, y, p.y)))
## How many tiles to the nearest wall, up to 3: the ceiling climbs with it.
static func deep(keep_id: String, c: int, r: int) -> int:
	for w in range(1, 3): for b in range(-w, w + 1): for a in range(-w, w + 1): if Keeps.at(keep_id, c + a, r + b) in ["#", " ", "D", "U"]: return w
	return 3
## -> {model: [where each stands]}, and under "keeps/fire" where the flames are.
static func lay(keep_id: String) -> Dictionary:
	var o := {}; var u: Dictionary = STYLE[keep_id]; var pre: String = "keeps/" + u.pre
	for r in Keeps.N:
		for c in Keeps.N:
			var k := Keeps.at(keep_id, c, r); var p := Keeps.spot(c, r); var d := dice(c, r, 840)
			if k == " ": continue
			if k == "#" or k == "U": _wall(o, keep_id, c, r, d); continue
			var roof := Keeps.roofed(keep_id, c, r); var lift: float = u.lift * (deep(keep_id, c, r) - 1)
			if k == "~":
				put(o, "keeps/slime", p, d % 4)
				for s in 4: if not Keeps.at(keep_id, c + SIDES[s].x, r + SIDES[s].y) in ["~"]: put(o, "keeps/brink", p, s)
			elif "^+".contains(k): _fall(o, keep_id, c, r)
			elif "=s/".contains(k): _ledge(o, keep_id, c, r)
			elif Keeps.at(keep_id, c + (1 if c < 8 else 0), r) != " ": put(o, pre + ("floor_c" if keep_id == "nimrod" and not roof else "floor_b" if keep_id == "og" and d % (9 if roof else 3) == 0 else "floor_a"), p, d % 4 if keep_id != "nimrod" else 0)
			if roof and k != "D" and not HALLS.has(keep_id): var gap: bool = d % 23 == 0 and (lift > 0.0 or keep_id == "agag"); put(o, pre + ("roof_gap" if gap else "roof"), p, d % 4, lift); if gap and keep_id == "agag": put(o, "keeps/agag_shaft", p, 0.0)
			if roof and k != "D" and u.beam and r % u.beam == 0: put(o, pre + "beam", p, 0.0, lift)
			if keep_id == "agag" and roof and k != "D" and c % 4 == 1: put(o, "keeps/agag_swag", p, 0.0)
			for i in 4: if Keeps.at(keep_id, c + SIDES[i].x, r + SIDES[i].y) == "#" and Keeps.at(keep_id, c + SIDES[(i + 1) % 4].x, r + SIDES[(i + 1) % 4].y) == "#": put(o, pre + "post", p + Vector2(SIDES[i] + SIDES[(i + 1) % 4]) * 1.04, 0.0)
			if k == "P" and roof: put(o, pre + "pillar", p, d % 2, 0.0, Vector3(1.0, (u.ceil + lift) / u.ceil, 1.0))
			elif k == "P": put(o, "keeps/" + u.pole, p, 1.0 if p.x < Keeps.spot(17, 0).x else -1.0)
			elif k == "f": _fire(o, keep_id, c, r)
			elif k == "c": put(o, "keeps/casket", p, _away(keep_id, c, r))
	for q: Array in Keeps.pairs(keep_id, "D"): put(o, pre + "door", q[0], 0.0 if q[1] else 1.0)
	for q: Array in Keeps.pairs(keep_id, "G"): put(o, pre + "door", q[0], 1.0); put(o, "camps/gate" if keep_id == "og" else pre + "gate", q[0] + Vector2(-2.1, 0), 1.0)
	for q: Array in Keeps.pairs(keep_id, "I"): put(o, pre + "door", q[0], 1.0); put(o, pre + "leaf", q[0], 1.0); put(o, "keeps/bar", q[0], 1.0, 1.55); put(o, "keeps/bar", q[0], 1.0, 3.25)
	for q: Array in Keeps.pairs(keep_id, "A"): put(o, "camps/altar", q[0], 1.0)
	for q: Array in Keeps.pairs(keep_id, "a"):
		var door: Array = Keeps.cell(keep_id); var s := 0; for i in 4: if (door[0] - q[0]).normalized().dot(Vector2(SIDES[i])) > 0.9: s = i
		put(o, "keeps/bonds", q[0], s); for e in [-1.0, 1.0]: put(o, "keeps/grate", door[0] + Vector2(SIDES[s]).orthogonal() * -1.76 * e, s + (0.0 if e > 0.0 else 2.0))
	for x: Array in HALLS.get(keep_id, []): _hall(o, x)
	for q: Array in Keeps.PROPS[keep_id]: put(o, "keeps/" + q[0], Keeps.spot(q[1], q[2]), q[3], q[4] if q.size() > 4 else 0.7 * (deep(keep_id, roundi(q[1]), roundi(q[2])) - 1) if q[0] == "chain" else 0.0, Vector3.ONE * (q[5] if q.size() > 5 else 1.0))
	return o
static func _away(keep_id: String, c: int, r: int) -> int:   ## the side that looks away from a wall, or -1
	for s in 4: if Keeps.at(keep_id, c - SIDES[s].x, r - SIDES[s].y) == "#": return s
	return -1
static func _fire(o: Dictionary, keep_id: String, c: int, r: int) -> void:
	var s := _away(keep_id, c, r); var p := Keeps.spot(c, r); var free := s < 0 or not Keeps.roofed(keep_id, c, r); var q: Array = STYLE[keep_id].hearth if free else STYLE[keep_id].wallfire
	put(o, "keeps/" + q[0], p, 0.0 if free else float(s)); put(o, "keeps/fire", p - (Vector2.ZERO if free else Vector2(SIDES[s]) * q[1]), 0.0, q[2], Vector3(1.0, 0.93 if free else 1.0, 1.0) * q[3])
## A channel of fire, straight, round a corner or with an arm to one side, and the grating over it.
static func _fall(o: Dictionary, keep_id: String, c: int, r: int) -> void:
	var on := []; for s in 4: on.append("^+U".contains(Keeps.at(keep_id, c + SIDES[s].x, r + SIDES[s].y)))
	var along: bool = on[1] or on[3]; var n := on.count(true); var name_ := "channel"; var turn := 0 if along else 1
	if n == 3 or on[0] != on[2]:   # round a corner the side that is open for nothing lies against a wall
		name_ = "tee"; for s in 4: if not on[s] and on[(s + 2) % 4] and (n == 3 or not on[(s + 1) % 4] and Keeps.at(keep_id, c + SIDES[(s + 1) % 4].x, r + SIDES[(s + 1) % 4].y) == "#" or not on[(s + 3) % 4] and Keeps.at(keep_id, c + SIDES[(s + 3) % 4].x, r + SIDES[(s + 3) % 4].y) == "#"): turn = (s + 2) % 4
	put(o, "keeps/tubal_" + name_, Keeps.spot(c, r), turn)
	if Keeps.at(keep_id, c, r) == "+": put(o, "keeps/tubal_grating", Keeps.spot(c, r), 0.0 if along else 1.0)
## A ledge looks to where the floor is. A stair is one piece for both its tiles, its foot to +z before it is turned.
static func _ledge(o: Dictionary, keep_id: String, c: int, r: int) -> void:
	var p := Keeps.spot(c, r); put(o, "keeps/nimrod_floor_" + ("a" if Keeps.roofed(keep_id, c, r) else "c"), p, 0.0)
	if Keeps.at(keep_id, c, r) != "/":
		for s in 4: if ",.123456789K".contains(Keeps.at(keep_id, c + SIDES[s].x, r + SIDES[s].y)): put(o, "keeps/nimrod_ledge", p, s); break
		return
	for s in 4: if "=s".contains(Keeps.at(keep_id, c + SIDES[s].x, r + SIDES[s].y)): put(o, "keeps/nimrod_stair", p - Vector2(SIDES[s]) * Keeps.TILE * 0.5, s)
static func _wall(o: Dictionary, keep_id: String, c: int, r: int, d: int) -> void:
	var p := Keeps.spot(c, r); var q: Dictionary = STYLE[keep_id]; var pre: String = "keeps/" + q.pre; var open := []; var under := false
	for s in 4: var n := Keeps.at(keep_id, c + SIDES[s].x, r + SIDES[s].y); open.append(n != "#" and n != "U"); under = under or n != "#" and n != " " and n != "U" and Keeps.roofed(keep_id, c + SIDES[s].x, r + SIDES[s].y) or n in ["D", "G", "I"]
	var torn: bool = keep_id == "og" and not under and open[0] == open[2] and open[1] == open[3] and open[0] != open[1] and d % 5 == 0
	var hall := false; for x in HALLS.get(keep_id, []): hall = hall or c >= x[0] - 1 and c <= x[2] + 1 and r >= x[1] - 1 and r <= x[3] + 1
	@warning_ignore("incompatible_ternary")
	if not torn: put(o, pre + ("plate" if hall else "cap"), p, d % 4 if not hall else (1.0 if open[1] or open[3] else 0.0))
	for s in 4:
		if not open[s]: continue
		var n := Keeps.at(keep_id, c + SIDES[s].x, r + SIDES[s].y); var face: String = q.outer[d % q.outer.size()] if n == " " else q.walls[(d + s) % 8]
		if Keeps.at(keep_id, c, r) == "U": face = "sluice"
		put(o, "keeps/wall_torn" if torn else pre + face, p, s)
		if open[(s + 1) % 4]: put(o, pre + "post", p + (Vector2(SIDES[s]) + Vector2(SIDES[(s + 1) % 4])) * 0.88, 0.0)
		if n == " " and q.buttress[0] != "" and (c + r) % q.buttress[1] == 0 and not torn and absf(p.y) > 8.0 and Keeps.at(keep_id, c, r) == "#": put(o, "keeps/" + q.buttress[0], p, s)
## Pitched roofs: [column and row of the first and the last tile of the hall, does its ridge run from west to east]. They reach over the walls round it.
const HALLS := {nimrod = [[3, 5, 24, 9, true], [26, 1, 34, 9, false], [23, 2, 24, 3, true], [26, 11, 34, 16, true], [3, 26, 24, 30, true], [26, 26, 34, 34, false], [5, 1, 9, 3, true], [14, 32, 19, 34, true], [5, 11, 6, 11, false], [5, 24, 6, 24, false]]}
const EAVE := 6.05; const SLOPE := 0.62
static func _hall(o: Dictionary, x: Array) -> void:
	var a := Keeps.spot(x[0] - 1.5, x[1] - 1.5); var b := Keeps.spot(x[2] + 1.5, x[3] + 1.5); var m := (a + b) * 0.5; var ew: bool = x[4]
	var half := (b.y - a.y if ew else b.x - a.x) * 0.5; var long := (b.x - a.x if ew else b.y - a.y) * 0.5; var al := Vector3.RIGHT if ew else Vector3.BACK; var ac := Vector3.BACK if ew else Vector3.LEFT; var top := EAVE + SLOPE * half
	var mid := Vector3(m.x, 0, m.y); var add := func(n: String, t: Transform3D) -> void: n = "keeps/nimrod_" + n; o.get_or_add(n, []).append(t)
	for s: float in [-1.0, 1.0]:
		var dn := ac * s - Vector3.UP * SLOPE; var z := dn.cross((ac * s * SLOPE + Vector3.UP).normalized()).normalized(); var e := 0.0
		while e < half + 0.6:   # from the ridge down, and a little over the eaves
			var w: float = half + 0.6 - e if half + 0.6 - e < 2.7 else 2.0
			for i in int(long): add.call("roof", Transform3D(Basis(dn * w * 0.5, (ac * s * SLOPE + Vector3.UP).normalized(), z), mid + al * (i * 2.0 + 1.0 - long) + ac * s * (e + w * 0.5) + Vector3.UP * (top - SLOPE * (e + w * 0.5))))
			e += w
		for i in range(1, int(long), 2): add.call("rafter", Transform3D(Basis(dn * half, (ac * s * SLOPE + Vector3.UP).normalized(), z), mid + al * (i * 2.0 - long) + ac * s * half * 0.5 + Vector3.UP * (top - SLOPE * half * 0.5)))
		var way := al * -s; var x_ := Vector3.UP.cross(way); add.call("gable", Transform3D(Basis(x_ * half, Vector3.UP * SLOPE * half, way), mid + al * s * (long - 1.0) + Vector3.UP * EAVE))
		if half > 6.0: add.call("crown", Transform3D(Basis(x_, Vector3.UP, way), mid + al * s * (long + 0.1) + Vector3.UP * (top + 0.1)))
	for i in range(1, int(long), 2): if half > 5.0: add.call("rafter", Transform3D(Basis(ac * (half - 1.0) * 2.0, Vector3.UP * 1.2, ac.cross(Vector3.UP) * 1.4), mid + al * (i * 2.0 - long) + Vector3.UP * 6.5))
	for i in int(long): add.call("ridge", Transform3D(Basis(al, Vector3.UP, al.cross(Vector3.UP)), mid + al * (i * 2.0 + 1.0 - long) + Vector3.UP * top))

# ---------------------------------------------------------------- one keep in the world
const CELL := 12.0        ## metres a side of the squares a keep is cut into, so that what is behind you is not drawn
const RARE := 10          ## a model with no more pieces than this is not cut: a draw for each square would cost more than it saves
const FLAT: Array[String] = ["floor", "shaft", "post", "bones", "rubble", "hanging", "shield", "chain", "slime", "brink", "drop", "line", "swag"]   ## what lies or hangs so close that its shadow is not worth a draw
const INNER := 110.0     ## metres to a square beyond which what lies under its roofs is left out
const MOVES: Array[String] = ["bar", "leaf", "grate", "bonds", "bonds_broken", "casket", "veil", "veil_cut", "veil_burnt", "hammer", "bellows_skin", "wheel", "shutter", "mantlet", "fire"]   ## kinds that do not stand still
const PACE := {bar = 1.8, leaf = 0.55, grate = 0.8, bonds = 8.0, lid = 1.4, shutter = 2.2, fall = 0.3}   ## how much of each way is gone in a second
const BEAT := {hammer = 3.2, breath = 4.4}   ## seconds of one round of a hammer and of the fire under the gratings, on `NativeEnts.beat`, the clock everybody shares

var id := ""; var house := 0; var near := Node3D.new(); var far := Node3D.new()
var lamps := []           ## [where in the world, colour, reach, energy, "fire", "channel" or "angel"]
var pieces := {}          ## kind -> where each of those that move stands, as `lay` says
var down := false         ## its walls have fallen: the court and the altar stay
var angel_p := Vector2.ZERO; var altar_p := Vector2.ZERO; var gate_p := Vector2.ZERO; var caskets: Array[Vector2i] = []   ## in map metres and tiles, looked up once
var _gate := Transform3D.IDENTITY
var _mm := {}             ## kind -> [[MultiMesh, the part it shows]]
var _far_fire: Array[MultiMeshInstance3D] = []
var _rest: Array = []     ## [node, how late it falls]: everything but the court
var _now := {}; var _want := {}   ## what is under way: "bar0", "leaf", "lid2" and so on -> 0 to 1
var _veil: Array = []     ## how each veil is: 0 hangs, 1 cut, 2 burnt
var _burns := {}          ## veil -> seconds it still burns
var _jets: Array[Vector3] = []
static var _meshes := {}

## The parts of a model in the colour of a house. The meshes of `Mats` are shared with the camps, so they are not written to.
static func parts(model: String, house_: int) -> Array:
	var key := "%s/%d" % [model, house_]; if _meshes.has(key): return _meshes[key]
	var o := []
	for q: Dictionary in Mats.model(model):
		var mesh: Mesh = q.mesh
		for i in mesh.get_surface_count():
			if Mats.kind(mesh.surface_get_material(i)) != "house": continue
			if mesh == q.mesh: mesh = q.mesh.duplicate()
			var m: ShaderMaterial = q.mesh.surface_get_material(i).duplicate(); Hues.dye(m, house_); mesh.surface_set_material(i, m)
		o.append({name = q.name, mesh = mesh, xf = q.xf})
	_meshes[key] = o; return o
static func _there(model: String) -> bool: return ResourceLoader.exists("res://assets/models/%s.glb" % model)
## What stands for a piece in the distance, "" for nothing: only the shape against the sky is kept.
static func distant(model: String) -> String:
	if _there(model + "_far"): return model + "_far"
	var n := model.get_slice("/", 1); var pre := n.get_slice("_", 0) + "_" if n.get_slice("_", 0) in ["agag", "nimrod", "tubal"] else ""; var k := n.trim_prefix(pre)
	if k.begins_with("wall_"): return "keeps/" + pre + "wall_a_far"
	if k == "roof_gap": return "keeps/" + pre + "roof_far"
	return model if k in ["plate", "ridge", "fire", "floor_a", "floor_b", "floor_c"] else ""
static var _roofs := {}
## Is that tile inside and under a roof? As `Keeps` has it, asked once: it looks around itself for the answer, and is asked every frame.
static func under_roof(keep: String, t: Vector2i) -> bool:
	if not _roofs.has(keep):
		var b := PackedByteArray(); b.resize(Keeps.N * Keeps.N)
		for r in Keeps.N: for c in Keeps.N: b[r * Keeps.N + c] = int(Keeps.inside(Keeps.at(keep, c, r)) and Keeps.roofed(keep, c, r))
		_roofs[keep] = b
	return t.x >= 0 and t.y >= 0 and t.x < Keeps.N and t.y < Keeps.N and _roofs[keep][t.y * Keeps.N + t.x] == 1
## Is it under a roof, so that nobody sees it from outside?
static func covered(keep: String, model: String, t: Transform3D) -> bool:
	for w: String in ["rafter", "beam", "swag", "chain"]: if model.ends_with(w): return true
	for w: String in ["roof", "gable", "ridge", "crown", "tower", "cap", "plate", "shaft"]: if model.contains(w): return false
	if t.origin.y > 4.5: return false
	var p := Vector2(t.origin.x, t.origin.z); var z := Vector2(t.basis.z.x, t.basis.z.z).normalized()
	var at: Array[Vector2] = [p]
	if model.contains("wall_") or model.contains("sluice") or model.ends_with("buttress") or model.ends_with("brace") or model.ends_with("horn"): at = [p - z * Keeps.TILE]
	elif model.ends_with("door") or model.ends_with("gate"): at = [p + z * Keeps.TILE, p - z * Keeps.TILE]
	for q in at: if not under_roof(keep, Keeps.tile(q)): return false
	return true
## The tiles of the court, found from the altar.
static func court(keep: String) -> Dictionary:
	var seen := {}; var todo := Keeps.all(keep, "A")
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back(); if seen.has(t) or "#DIG ".contains(Keeps.at(keep, t.x, t.y)): continue
		seen[t] = true; for d: Vector2i in SIDES: todo.append(t + d)
	return seen
const RULES := "res://scripts/sim/parts/keep.gd"   ## whose `plan` says which chamber a tile belongs to, so that its numbers and the ones seen here are the same
## Chamber number -> its tiles. The numbers are the bits of `awake`, `cleared` and `caskets` in what the host says.
static func chambers(keep: String) -> Dictionary:
	var of: Dictionary = load(RULES).plan(keep).of if ResourceLoader.exists(RULES) else _plain(keep); var o := {}
	for t: Vector2i in of: if of[t] > 0: o.get_or_add(of[t], []).append(t)
	return o
## Without rules: the number that stands in a room, whatever lies between doors.
static func _plain(keep: String) -> Dictionary:
	var o := {}
	for r in Keeps.N:
		for c in Keeps.N:
			var todo: Array[Vector2i] = [Vector2i(c, r)]; var room := []; var n := 9
			while not todo.is_empty():
				var t: Vector2i = todo.pop_back(); var k := Keeps.at(keep, t.x, t.y); if o.has(t) or " #UDGI".contains(k): continue
				o[t] = 0; room.append(t); if k >= "1" and k <= "9": n = mini(n, int(k))
				for d: Vector2i in SIDES: todo.append(t + d)
			for t: Vector2i in room: o[t] = n
	return o
## How high the head of a hammer hangs at `t` seconds of the shared clock. `late`: it goes half a round after the others.
static func hammer(t: float, late: bool) -> float:
	var p := fposmod(t / BEAT.hammer + (0.5 if late else 0.0), 1.0); var lift: float = Keeps.HAZARD.tubal_hammer.lift
	if p < 0.50: return lift * smoothstep(0.08, 0.50, p)
	if p < 0.78: return lift
	return lift * (1.0 - pow(clampf((p - 0.78) / 0.07, 0.0, 1.0), 2.0))
## How high the fire stands over the gratings at `t`, 0 to 1. It hurts above a half.
static func breath(t: float) -> float: var p := fposmod(t / BEAT.breath, 1.0); return smoothstep(0.60, 0.68, p) * (1.0 - smoothstep(0.93, 1.0, p))

func leaf_open() -> bool: return _want.get("leaf", 0.0) > 0.5
## What of a keep never moves, the same in every world, so it is made once and its instances are shared. L: what `lay` says. still: [MultiMesh, casts a shadow,
## lies under a roof, how late it falls or -1], away, for the distance: [MultiMesh, how late or -1, is it fire].
static var _plans := {}
static func _plan(keep: String, house_: int) -> Dictionary:
	if _plans.has(keep): return _plans[keep]
	var L := lay(keep); var pre: String = STYLE[keep].pre; L["keeps/bonds_broken"] = L["keeps/bonds"]; if L.has("keeps/agag_veil"): L["keeps/agag_veil_cut"] = L["keeps/agag_veil"]; L["keeps/agag_veil_burnt"] = L["keeps/agag_veil"]
	var yard := court(keep); var still := {}; var away := {}; var o := {L = L, still = [], away = []}
	for n: String in L:
		var k := n.trim_prefix("keeps/").trim_prefix(pre)
		for t: Transform3D in L[n]:
			var c := Keeps.tile(Vector2(t.origin.x, t.origin.z)); var stays := n == "camps/altar" or k.begins_with("floor") and yard.has(c); var hid := covered(keep, n, t)
			if not k in MOVES: still.get_or_add([n, Vector2i((Vector2(t.origin.x, t.origin.z) / CELL).floor()) if L[n].size() > RARE else Vector2i.ZERO, stays, hid], []).append(t)
			var d := distant(n); if d != "" and not hid and (not k in MOVES or k == "fire"): away.get_or_add([d, stays, k == "fire"], []).append(t)
	for key: Array in still:
		var l: Array = still[key]; var shade := not FLAT.any(func(f): return key[0].contains(f))
		for q: Dictionary in parts(key[0], house_): o.still.append([_many(q.mesh, l.map(func(t): return t * q.xf)), shade, key[3] and L[key[0]].size() > RARE, -1.0 if key[2] else _late(null, l[0].origin)])
	for key: Array in away:
		var l: Array = away[key]
		for q: Dictionary in parts(key[0], house_): o.away.append([_many(q.mesh, l.map(func(t): return t * q.xf)), -1.0 if key[1] else _late(null, l[0].origin), key[2]])
	_plans[keep] = o; return o
static func _many(mesh: Mesh, at: Array) -> MultiMesh:
	var i := Mats.multi(mesh, at.size()); var m := i.multimesh; i.free(); for n in at.size(): m.set_instance_transform(n, at[n]); m.set_instance_custom_data(n, Color(0, 1, fmod(n * 0.618, 1.0), 0))
	m.visible_instance_count = at.size(); return m
func build(ter: Terrain, keep: String) -> void:
	id = keep; house = Keeps.IDS.find(id); var u: Dictionary = STYLE[id]; var m := Keeps.middle(ter, id)
	transform = Transform3D(Basis(Vector3.UP, -Keeps.turn(id) * PI * 0.5), Vector3(m.x, Keeps.floor_y(ter, id), m.y)); add_child(near); add_child(far); far.visible = false
	angel_p = Keeps.pairs(id, "a")[0][0]; altar_p = Keeps.pairs(id, "A")[0][0]; gate_p = Keeps.pairs(id, "G")[0][0]; caskets = Keeps.all(id, "c"); _gate = transform * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(gate_p.x, 0, gate_p.y))
	var P := _plan(id, house); var L: Dictionary = P.L
	if L.has("keeps/agag_veil"): _veil.resize(L["keeps/agag_veil"].size()); _veil.fill(0)
	for n: String in L:
		var k := n.trim_prefix("keeps/").trim_prefix(u.pre); if not k in MOVES: continue
		pieces[k] = L[n].duplicate(); _mm[k] = []
		for q: Dictionary in parts(n, house): var i := _multi(near, q.mesh, L[n].map(func(t): return t * q.xf), k != "fire"); _mm[k].append([i.multimesh, q]); _rest.append([i, _late(i, L[n][0].origin)])
	for q: Array in P.still:
		var i := MultiMeshInstance3D.new(); i.multimesh = q[0]; near.add_child(i); if not q[1]: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if q[2]: Levels.between(i, 0.0, INNER); i.visibility_range_end_margin = 6.0
		if q[3] >= 0.0: _rest.append([i, q[3]])
	for q: Array in P.away:
		var i := MultiMeshInstance3D.new(); i.multimesh = q[0]; far.add_child(i); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; if q[1] >= 0.0: _rest.append([i, q[1]])
		if q[2]: _far_fire.append(i)
	_light(L, u)
	for p: Vector2i in Keeps.all(id, "+"): var s := Keeps.spot(p.x, p.y); _jets.append(Vector3(s.x, 0.02, s.y))
	if _jets: _mm.jet = []; for q: Dictionary in parts("keeps/fire", house): var i := _multi(near, q.mesh, _jets.map(func(s): return Transform3D(Basis.from_scale(Vector3.ZERO), s)), false); _mm.jet.append([i.multimesh, q]); _rest.append([i, 0.0])
	if _veil: _mm.burn = []; for q: Dictionary in parts("keeps/fire", house): var i := _multi(near, q.mesh, range(24).map(func(_i): return Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)), false); _mm.burn.append([i.multimesh, q]); _rest.append([i, 0.0])
## Those nearer the gate fall first.
static func _late(_i: Node, p: Vector3) -> float: return clampf((p.x + 36.0) / 72.0, 0.0, 1.0) * 0.6
func _multi(under: Node3D, mesh: Mesh, at: Array, shade: bool) -> MultiMeshInstance3D:
	var i := Mats.multi(mesh, at.size()); under.add_child(i)
	for n in at.size(): i.multimesh.set_instance_transform(n, at[n]); i.multimesh.set_instance_custom_data(n, Color(0, 1, fmod(n * 0.618, 1.0), 0))
	i.multimesh.visible_instance_count = at.size(); if not shade: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return i
## Every flame that lights: on the walls and in the open, along the channels, out of the furnace, and the light of the angel.
func _light(L: Dictionary, u: Dictionary) -> void:
	var add := func(p: Vector3, c: Color, r: float, e: float, kind: String) -> void: lamps.append([transform * p, c, r, e, kind])
	for t: Transform3D in L["keeps/fire"]: add.call(t.origin + Vector3.UP * (1.6 if t.basis.y.length() > 1.0 else 0.7), u.light, 15.0, u.get("power", 5.0), "fire")   # over the tusks of a hearth, or they shade half the chamber
	for t in Keeps.all(id, "^"): if (t.x + t.y) % 3 == 0: var s := Keeps.spot(t.x, t.y); add.call(Vector3(s.x, 0.7, s.y), Color(1.0, 0.36, 0.10), 11.0, 6.0, "channel")
	for t: Transform3D in L.get("keeps/tubal_furnace", []): add.call(t * Vector3(0, 2.6, -3.4), Color(1.0, 0.42, 0.12), 22.0, 7.0, "fire")
	for q: Array in Keeps.pairs(id, "a"): add.call(Vector3(q[0].x, 2.6, q[0].y - 0.9), Color(1.0, 0.93, 0.78), 13.0, 5.0, "angel")

# ---------------------------------------------------------------- what happens to it
## Sends a thing towards `to`, 0 to 1. With `at_once` it is there: that is how you find it when you come.
func _go(key: String, to: float, at_once: bool) -> void:
	if at_once: _now[key] = to; _want[key] = to; _apply(key)
	elif _want.get(key, 0.0) != to: _want[key] = to; if not _now.has(key): _now[key] = 0.0
## Which of the two bars before the inner gate have fallen: bit 0 the lower, bit 1 the upper.
func bars(mask: int, at_once := false) -> void: for i in 2: _go("bar%d" % i, float(mask & 1 << i != 0), at_once)
## The leaves of the inner gate: they sink into the ground to open.
func gate(open: bool, at_once := false) -> void: _go("leaf", float(open), at_once)
func angel(free: bool, at_once := false) -> void: _go("grate", float(free), at_once); _go("bonds", float(free), at_once)
## The casket number `i`, in the order of `Keeps.all(id, "c")`.
func casket(i: int, open: bool, at_once := false) -> void: _go("lid%d" % i, float(open), at_once)
## The shutter or hatch number `i`, in the order of `Keeps.things(id, "nimrod_shutter")`.
func shutter(i: int, open: bool, at_once := false) -> void: _go("shutter%d" % i, float(open), at_once)
## Where a shield on wheels stands now, in map metres, and how it is turned. `i` as in `Keeps.things(id, "nimrod_mantlet")`.
func mantlet(i: int, at: Vector2, turn: float) -> void: if pieces.has("mantlet") and i < pieces.mantlet.size(): _pose("mantlet", i, Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, 0, at.y)))
## The veil number `i`, in the order of `Keeps.things(id, "agag_veil")`: "hang", "cut" or "burn".
func veil(i: int, how: String, at_once := false) -> void:
	if i < 0 or i >= _veil.size(): return
	var h: int = {hang = 0, cut = 1, burn = 2}[how]; if _veil[i] == h: return
	_veil[i] = h
	if h == 2 and not at_once: _burns[i] = 1.4; return
	_burns.erase(i); _show_veil(i, h)
func _show_veil(i: int, h: int) -> void:
	var t: Transform3D = pieces.veil[i]; var none := Transform3D(Basis.from_scale(Vector3.ZERO), t.origin)
	for n in 3: _pose(["veil", "veil_cut", "veil_burnt"][n], i, t if n == h else none)
var _stirs := {}          ## veil -> seconds it still billows, before a blow through it
## Something moves behind veil `i`.
func stir(i: int) -> void: if i >= 0 and i < _veil.size() and _veil[i] == 0: _stirs[i] = 0.9
## How far veil `i` swings, in radians about its rod.
func _sway(i: int, t: float, dt: float) -> float:
	var a := 0.018 * sin(t * 0.9 + i * 1.7) + 0.008 * sin(t * 2.3 + i)
	if _stirs.has(i): _stirs[i] -= dt; a += 0.3 * sin(clampf(_stirs[i] / 0.9, 0.0, 1.0) * PI); if _stirs[i] <= 0.0: _stirs.erase(i)
	return a
var _rolls := {}          ## shield -> [where it is seen, turn, where it rolls to, turn]
## Shield `i` rolls to a new place (map metres), or is gone when it is broken.
func shove(i: int, at: Vector2, turn: float, whole := true, at_once := false) -> void:
	if not pieces.has("mantlet") or i >= pieces.mantlet.size(): return
	if not whole: _rolls.erase(i); _pose("mantlet", i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(at.x, 0, at.y))); return
	var t: Transform3D = pieces.mantlet[i]; var was: Array = _rolls.get(i, [Vector2(t.origin.x, t.origin.z), t.basis.get_euler().y])
	_rolls[i] = [at if at_once else was[0], turn if at_once else was[1], at, turn]; mantlet(i, _rolls[i][0], _rolls[i][1])
func _roll(dt: float) -> void:
	for i: int in _rolls:
		var r: Array = _rolls[i]; if r[0] == r[2] and r[1] == r[3]: continue
		r[0] = (r[0] as Vector2).move_toward(r[2], dt * 3.0); r[1] = rotate_toward(r[1], r[3], dt * 5.0); mantlet(i, r[0], r[1])
var snuffed := false      ## its captain has put the lamps out, and no news of the keep lights them again
var _lit: Array = []      ## the strength of each lamp before that
func snuff(on: bool) -> void:
	if on == snuffed: return
	snuffed = on
	if on: _lit = lamps.map(func(l): return l[3])
	for i in lamps.size(): if lamps[i][4] == "fire": lamps[i][3] = _lit[i] * (0.2 if on else 1.0)
	fires(not on)
func fires(on_: bool) -> void:
	var on := on_ and not snuffed
	for q: Array in _mm.get("fire", []): for i in q[0].instance_count: q[0].set_instance_transform(i, pieces.fire[i] * q[1].xf if on else Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	for i in _far_fire: i.visible = on
## The wall falls down flat, or stands again.
func fall(fallen: bool, at_once := false) -> void: down = fallen; _go("fall", float(fallen), at_once)
func falling() -> bool: return _now.get("fall", 0.0) != _want.get("fall", 0.0)

## Where things are, in the world, for whoever puts something there.
func world_at(p: Vector2, up := 0.0) -> Vector3: return transform * Vector3(p.x, up, p.y)
func angel_at() -> Transform3D: var q: Array = Keeps.pairs(id, "a")[0]; var d: Vector2 = Keeps.cell(id)[0] - q[0]; return transform * Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), Vector3(q[0].x, 0, q[0].y))
func altar_at() -> Vector3: return world_at(altar_p)
func captain_at() -> Vector3: var t: Vector2i = Keeps.all(id, "B")[0]; return world_at(Keeps.spot(t.x, t.y))
## The middle of the gate, looking in.
func gate_at() -> Transform3D: return _gate

func _pose(kind: String, i: int, t: Transform3D, only := "", extra := Transform3D.IDENTITY) -> void:
	for q: Array in _mm.get(kind, []): q[0].set_instance_transform(i, t * q[1].xf * (extra if only == "" or q[1].name == only else Transform3D.IDENTITY))
func _apply(key: String) -> void:
	var v: float = _now[key]; var k := smoothstep(0.0, 1.0, v); var none := Basis.from_scale(Vector3.ZERO)
	if key.begins_with("bar"):
		var i := int(key.substr(3)); var t: Transform3D = pieces.bar[i]; t.origin.y = lerpf(t.origin.y, 0.42, v * v); _pose("bar", i, t * Transform3D(Basis(Vector3.RIGHT, v * v * (0.25 + 0.2 * i)), Vector3.ZERO))
	elif key == "leaf":
		for i in pieces.leaf.size(): var t: Transform3D = pieces.leaf[i]; t.origin.y -= k * (5.55 if id == "agag" else 4.65); _pose("leaf", i, t)
	elif key == "grate":
		for i in pieces.grate.size(): _pose("grate", i, pieces.grate[i] * Transform3D(Basis(Vector3.UP, deg_to_rad(-96.0 if i % 2 == 0 else 96.0) * k), Vector3.ZERO))
	elif key == "bonds":
		for i in pieces.bonds.size(): var t: Transform3D = pieces.bonds[i]; var x := Transform3D(none, t.origin); _pose("bonds", i, x if v > 0.5 else t); _pose("bonds_broken", i, t if v > 0.5 else x)
	elif key.begins_with("lid"):
		var i := int(key.substr(3)); if i < pieces.get("casket", []).size(): _pose("casket", i, pieces.casket[i], "lid", Transform3D(Basis(Vector3.RIGHT, deg_to_rad(105.0) * k), Vector3.ZERO))
	elif key.begins_with("shutter"):
		var i := int(key.substr(7)); if i < pieces.get("shutter", []).size(): _pose("shutter", i, pieces.shutter[i] * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(100.0) * k), Vector3.ZERO))
	elif key == "fall":
		for q: Array in _rest:
			var y := 1.0 - pow(clampf(v * 1.6 - q[1], 0.0, 1.0), 2.0); q[0].visible = y > 0.02; q[0].transform = Transform3D(Basis.from_scale(Vector3(1.0, maxf(y, 0.02), 1.0)), Vector3.ZERO)

## `t`: the shared clock. `by`: metres from the camera to the middle of the keep.
func step(dt: float, t: float, by: float) -> void:
	for key: String in _now:
		var to: float = _want[key]; if _now[key] == to: continue
		_now[key] = move_toward(_now[key], to, dt * PACE[key.rstrip("0123456789")]); _apply(key)
	if by > 75.0: return
	for i in pieces.get("hammer", []).size(): var x: Transform3D = pieces.hammer[i]; var late := x.origin.y > 1.0; x.origin.y = hammer(t, late); _pose("hammer", i, x)
	for i in pieces.get("bellows_skin", []).size(): var x: Transform3D = pieces.bellows_skin[i]; _pose("bellows_skin", i, x * Transform3D(Basis.from_scale(Vector3(1.0, 0.78 + 0.26 * sin(t * TAU / BEAT.breath + i * 0.7), 1.0)), Vector3.ZERO))
	for i in pieces.get("wheel", []).size(): _pose("wheel", i, pieces.wheel[i] * Transform3D(Basis(Vector3.BACK, fmod(t * (0.35 if i % 2 else -0.5), TAU)), Vector3.ZERO))
	for i in pieces.get("veil", []).size():   # they hang from 5.15 and stir
		if _veil[i] == 0: _pose("veil", i, pieces.veil[i] * Transform3D(Basis.IDENTITY, Vector3(0, 5.15, 0)) * Transform3D(Basis(Vector3.RIGHT, _sway(i, t, dt)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -5.15, 0)))
	var b := breath(t)
	for i in _jets.size(): _pose("jet", i, Transform3D(Basis.from_scale(Vector3(1.5, 2.3 * b * (1.0 + 0.12 * sin(t * 17.0 + i * 3.0)), 0.9) if b > 0.01 else Vector3.ZERO), _jets[i]))
	_roll(dt); _burn(dt)
func _burn(dt: float) -> void:
	var n := 0
	for i: int in _burns.keys():
		_burns[i] -= dt; var t: Transform3D = pieces.veil[i]; var left: float = _burns[i]; if left < 0.7 and left + dt >= 0.7: _show_veil(i, 2)
		if left <= 0.0: _burns.erase(i)
		else: for x in [-1.2, -0.4, 0.4, 1.2]: if n < 24: var s := sin(left / 1.4 * PI); _pose("burn", n, t * Transform3D(Basis.from_scale(Vector3(1.0, 1.8, 0.6) * s), Vector3(x, 0.4 + (1.4 - left) * 2.0 + absf(x) * 0.3, 0))); n += 1
	for i in range(n, 24): _pose("burn", i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
