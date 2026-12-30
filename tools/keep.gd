extends Node3D
## A whole keep laid out from its map, to walk through with the camera: tools/keep.sh OUT_PREFIX [view ...]. Without a view all of them, one picture each.
## KEEP=og, agag, nimrod or tubal. The view `check` only says what is wrong with the map and what the whole of it costs.
## OPEN=1: the bars gone, the inner gate and the cell open, the bonds broken. FAR=1: made of what stands for it in the distance. `lay` is where every piece goes. The game's own view of a keep can take it as it is.

## name: [camera x, y, z, looks at x, y, z, hour 0 to 1, angle, [[x, z, yaw in degrees, kind of figure], ...]], metres from the middle of the keep
const VIEWS := {og = {
	above = [[-46, 62, 34], [-2, 0, 1], 0.40, 50.0, []],
	field = [[-185, 3.2, 26], [0, 7, 0], 0.40, 26.0, []],
	approach = [[-53, 1.75, 5.5], [-30, 4.6, 0], 0.43, 62.0, [[-39, -3.0, 90, 1], [-39.5, 3.2, 80, 1]]],
	forecourt = [[-28, 1.75, 4], [-15, 2.9, -0.4], 0.40, 70.0, [[-19, -5, 100, 1]]],
	pits = [[-19.2, 1.75, -21.5], [-31, 0.9, -26], 0.40, 72.0, [[-20, -17.5, -60, 1]]],
	keeper = [[-15.2, 1.75, -22.4], [-1, 2.6, -24.5], 0.40, 74.0, [[-4, -26.6, 90, 2], [-9.3, -20.8, 100, 1]]],
	cell = [[-0.6, 1.75, 17.4], [0.2, 2.3, 30.0], 0.40, 66.0, [[-3.6, 23.5, 160, 2]]],
	bonds = [[0.7, 1.75, 29.9], [0, 2.1, 33.0], 0.40, 72.0, []],
	passage = [[24.7, 1.75, -26.2], [23.5, 2.0, -10], 0.40, 74.0, [[23.4, -19.5, 170, 1]]],
	plan = [[-6, 74, 34], [-1.5, 0, 1.5], 0.40, 50.0, []],   # with the roofs taken off
	hall = [[17.4, 1.75, -10.6], [26, 2.3, 5], 0.40, 76.0, [[20.6, -5.4, 150, 1], [25.9, -3.4, 190, 1], [17.2, -1.5, 175, 1], [18.2, 5.0, 170, 1]]],
	skypits = [[21, 1.75, 22.6], [11, 0.6, 19], 0.40, 72.0, [[11.5, 24.5, -70, 1]]],
	court = [[-11.8, 1.75, 2.6], [6, 3.0, -0.4], 0.40, 74.0, [[-4.5, 0, 90, 2]]],
	bed = [[4.4, 1.75, 4.2], [9.8, 1.9, 0.2], 0.40, 66.0, []],
	casket = [[-25.0, 1.75, -21.6], [-27, 0.7, -25], 0.40, 60.0, []],
	altar = [[-3.2, 1.75, 7.5], [8.5, 2.2, -0.6], 0.40, 66.0, []],
	night = [[-53, 1.75, 5.5], [-30, 4.6, 0], 0.90, 62.0, [[-39, -3.0, 90, 1], [-39.5, 3.2, 80, 1]]],
},
agag = {
	above = [[-46, 62, 34], [-2, 0, 1], 0.40, 50.0, []],
	plan = [[-6, 78, 34], [-0.5, 0, 1.5], 0.40, 50.0, []],
	field = [[-185, 3.2, 26], [0, 8, 0], 0.40, 26.0, []],
	approach = [[-54, 1.75, 6.5], [-30, 6.2, 0], 0.43, 62.0, [[-40, -3.0, 90, 1], [-39.5, 3.2, 80, 1]]],
	forecourt = [[-30, 1.75, 5.6], [-14, 3.4, -1.2], 0.40, 74.0, [[-19, -3, 100, 1]]],
	bones = [[-22.0, 1.75, -12.6], [-28, 2.4, -23], 0.40, 76.0, [[-24, -18.5, 160, 1]]],
	gallery = [[-14.6, 1.75, -17.6], [6, 2.6, -20.2], 0.40, 72.0, [[-9.5, -19.4, 90, 1], [0.6, -20.6, 100, 1]]],
	keeper = [[-9.6, 1.75, -25.8], [6, 3.2, -30.5], 0.40, 76.0, [[0, -29, 90, 2]]],
	lattice = [[22.2, 1.75, -11.0], [27.5, 3.0, -23], 0.40, 76.0, [[25.4, -20, 190, 1]]],
	east = [[30.5, 1.75, -4.0], [22.5, 2.6, 7], 0.40, 76.0, [[24, 3.5, -150, 1]]],
	southeast = [[21.6, 1.75, 12.8], [29.5, 2.2, 25], 0.40, 76.0, [[27.6, 20.4, 170, 1]]],
	south = [[16.4, 1.75, 19.8], [-6, 2.6, 18.6], 0.40, 72.0, [[7.4, 18.6, -90, 1]]],
	keeper2 = [[-12.6, 1.75, 26.4], [6, 3.0, 30.4], 0.40, 76.0, [[4.6, 29, -90, 2]]],
	bonds = [[10.6, 1.75, -30.6], [17.0, 2.3, -29.8], 0.40, 66.0, []],
	court = [[-7.6, 1.75, 4.0], [12, 3.6, -0.4], 0.40, 76.0, [[4, 0, 90, 2]]],
	couch = [[8.4, 1.75, 4.6], [15.6, 2.6, 0.0], 0.40, 68.0, []],
	night = [[-54, 1.75, 6.5], [-30, 6.2, 0], 0.90, 62.0, [[-40, -3.0, 90, 1], [-39.5, 3.2, 80, 1]]],
	courtnight = [[-7.6, 1.75, 4.0], [12, 3.6, -0.4], 0.90, 76.0, [[4, 0, 90, 2]]],
},
nimrod = {
	above = [[-46, 62, 34], [-2, 0, 1], 0.40, 50.0, []],
	plan = [[-6, 78, 34], [0.5, 0, 1.5], 0.40, 50.0, []],
	field = [[-185, 3.2, 26], [0, 8, 0], 0.40, 26.0, []],
	approach = [[-56, 1.75, 6.5], [-30, 6.0, 0], 0.43, 62.0, [[-41, -3.0, 90, 1], [-40.5, 3.2, 80, 1]]],
	yard = [[-28.8, 1.75, 6.6], [-15, 3.2, -4.0], 0.40, 76.0, [[-20, -4, 110, 1]]],
	gallery = [[-24.0, 1.75, -18.6], [2, 2.8, -22.6], 0.40, 74.0, [[-9, -24.6, 180, 1], [-14.4, -19.4, 90, 1], [1, -24.6, 180, 1]]],
	ledge = [[10.0, 4.15, -24.6], [-14, 1.8, -21.0], 0.40, 74.0, [[-9, -24.6, -90, 1], [-6, -19.6, 0, 1]]],
	keeper = [[17.6, 1.75, -22.0], [28, 3.4, -26], 0.40, 78.0, [[25, -25, 160, 2]]],
	antlers = [[32.6, 1.75, -4.0], [20, 2.8, -12], 0.40, 76.0, [[23.6, -9.6, -60, 1]]],
	flayers = [[20.6, 1.75, 1.8], [32, 2.2, 9.6], 0.40, 76.0, [[33, 7, -90, 1], [27, 9.4, 90, 1]]],
	south = [[12.4, 1.75, 19.0], [-14, 2.8, 23.2], 0.40, 74.0, [[5, 24.8, 0, 1], [-1.4, 19.0, -90, 1], [-11, 24.8, 0, 1]]],
	keeper2 = [[18.0, 1.75, 20.4], [28, 3.4, 29], 0.40, 78.0, [[25, 25.6, -30, 2]]],
	bonds = [[18.6, 1.75, -30.0], [11.0, 2.3, -30.0], 0.40, 72.0, []],
	court = [[-4.6, 1.75, 6.2], [9, 3.0, -2.0], 0.40, 78.0, [[2, 0, 90, 2]]],
	stair = [[-23.4, 1.75, -18.4], [-17.0, 2.4, -25], 0.40, 72.0, []],
	night = [[-56, 1.75, 6.5], [-30, 6.0, 0], 0.90, 62.0, [[-41, -3.0, 90, 1], [-40.5, 3.2, 80, 1]]],
	courtnight = [[-4.6, 1.75, 6.2], [9, 3.0, -2.0], 0.90, 78.0, [[2, 0, 90, 2]]],
}, tubal = {
	above = [[-46, 62, 34], [-2, 0, 1], 0.40, 50.0, []],
	plan = [[-6, 78, 34], [0.0, 0, 1.5], 0.40, 50.0, []],
	field = [[-185, 3.2, 26], [0, 8, 0], 0.40, 26.0, []],
	approach = [[-54, 1.75, 6.5], [-28, 6.0, 0], 0.43, 62.0, [[-39, -3.0, 90, 1], [-38.5, 3.2, 80, 1]]],
	yard = [[-26.0, 1.75, 5.0], [-14, 3.0, -7.0], 0.40, 76.0, [[-17, -4, 110, 1]]],
	smithy = [[-16.6, 1.75, -17.4], [-26, 2.0, -26.5], 0.40, 78.0, [[-23, -22, 140, 1]]],
	hammers = [[-13.4, 1.75, -18.8], [8, 2.2, -21.6], 0.40, 74.0, [[2.0, -19.6, 90, 1]]],
	keeper = [[14.6, 1.75, -21.4], [30, 2.6, -25.6], 0.40, 78.0, [[21, -24.6, 130, 2]]],
	east = [[22.4, 1.75, -1.6], [30, 1.6, -11], 0.40, 76.0, [[27, -11.6, 180, 1]]],
	east2 = [[31.6, 1.75, 12.0], [22, 1.8, 4], 0.40, 76.0, [[24.6, 2.4, -40, 1]]],
	keeper2 = [[14.4, 1.75, 31.0], [27, 3.0, 22], 0.40, 78.0, [[21, 25.4, 60, 2]]],
	south = [[9.0, 1.75, 21.6], [-14, 2.2, 22.4], 0.40, 74.0, [[-2, 22.2, -90, 1]]],
	bonds = [[13.2, 1.75, -29.4], [7.4, 2.3, -30.0], 0.40, 72.0, []],
	court = [[-6.6, 1.75, 4.6], [13, 4.4, -0.6], 0.40, 76.0, [[4, -1, 90, 2]]],
	anvil = [[5.0, 1.75, 4.6], [12, 2.6, -1.4], 0.40, 70.0, []],
	night = [[-54, 1.75, 6.5], [-28, 6.0, 0], 0.90, 62.0, [[-39, -3.0, 90, 1], [-38.5, 3.2, 80, 1]]],
	courtnight = [[-6.6, 1.75, 4.6], [13, 4.4, -0.6], 0.90, 76.0, [[4, -1, 90, 2]]],
},
}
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
static func deep(id: String, c: int, r: int) -> int:
	for w in range(1, 3): for b in range(-w, w + 1): for a in range(-w, w + 1): if Keeps.at(id, c + a, r + b) in ["#", " ", "D", "U"]: return w
	return 3
## -> {model: [where each stands]}, and under "keeps/fire" where the flames are.
static func lay(id: String) -> Dictionary:
	var o := {}; var u: Dictionary = STYLE[id]; var pre: String = "keeps/" + u.pre
	for r in Keeps.N:
		for c in Keeps.N:
			var k := Keeps.at(id, c, r); var p := Keeps.spot(c, r); var d := dice(c, r, 840)
			if k == " ": continue
			if k == "#" or k == "U": _wall(o, id, c, r, d); continue
			var roof := Keeps.roofed(id, c, r); var lift: float = u.lift * (deep(id, c, r) - 1)
			if k == "~":
				put(o, "keeps/slime", p, d % 4)
				for s in 4: if not Keeps.at(id, c + SIDES[s].x, r + SIDES[s].y) in ["~"]: put(o, "keeps/brink", p, s)
			elif "^+".contains(k): _fall(o, id, c, r)
			elif "=s/".contains(k): _ledge(o, id, c, r)
			elif Keeps.at(id, c + (1 if c < 8 else 0), r) != " ": put(o, pre + ("floor_c" if id == "nimrod" and not roof else "floor_b" if id == "og" and d % (9 if roof else 3) == 0 else "floor_a"), p, d % 4 if id != "nimrod" else 0)
			if roof and k != "D" and not HALLS.has(id): var gap: bool = d % 23 == 0 and (lift > 0.0 or id == "agag"); put(o, pre + ("roof_gap" if gap else "roof"), p, d % 4, lift); if gap and id == "agag": put(o, "keeps/agag_shaft", p, 0.0)
			if roof and k != "D" and u.beam and r % u.beam == 0: put(o, pre + "beam", p, 0.0, lift)
			if id == "agag" and roof and k != "D" and c % 4 == 1: put(o, "keeps/agag_swag", p, 0.0)
			for i in 4: if Keeps.at(id, c + SIDES[i].x, r + SIDES[i].y) == "#" and Keeps.at(id, c + SIDES[(i + 1) % 4].x, r + SIDES[(i + 1) % 4].y) == "#": put(o, pre + "post", p + Vector2(SIDES[i] + SIDES[(i + 1) % 4]) * 1.04, 0.0)
			if k == "P" and roof: put(o, pre + "pillar", p, d % 2, 0.0, Vector3(1.0, (u.ceil + lift) / u.ceil, 1.0))
			elif k == "P": put(o, "keeps/" + u.pole, p, 1.0 if p.x < Keeps.spot(17, 0).x else -1.0)
			elif k == "f": _fire(o, id, c, r)
			elif k == "c": put(o, "keeps/casket", p, _away(id, c, r))
	for q: Array in Keeps.pairs(id, "D"): put(o, pre + "door", q[0], 0.0 if q[1] else 1.0)
	for q: Array in Keeps.pairs(id, "G"): put(o, pre + "door", q[0], 1.0); put(o, "camps/gate" if id == "og" else pre + "gate", q[0] + Vector2(-2.1, 0), 1.0)
	for q: Array in Keeps.pairs(id, "I"): put(o, pre + "door", q[0], 1.0); put(o, pre + "leaf", q[0], 1.0); put(o, "keeps/bar", q[0], 1.0, 1.55); put(o, "keeps/bar", q[0], 1.0, 3.25)
	for q: Array in Keeps.pairs(id, "A"): put(o, "camps/altar", q[0], 1.0)
	for q: Array in Keeps.pairs(id, "a"):
		var door: Array = Keeps.cell(id); var s := 0; for i in 4: if (door[0] - q[0]).normalized().dot(Vector2(SIDES[i])) > 0.9: s = i
		put(o, "keeps/bonds", q[0], s); for e in [-1.0, 1.0]: put(o, "keeps/grate", door[0] + Vector2(SIDES[s]).orthogonal() * -1.76 * e, s + (0.0 if e > 0.0 else 2.0))
	for x: Array in HALLS.get(id, []): _hall(o, x)
	for q: Array in Keeps.PROPS[id]: put(o, "keeps/" + q[0], Keeps.spot(q[1], q[2]), q[3], q[4] if q.size() > 4 else 0.7 * (deep(id, roundi(q[1]), roundi(q[2])) - 1) if q[0] == "chain" else 0.0, Vector3.ONE * (q[5] if q.size() > 5 else 1.0))
	return o
static func _away(id: String, c: int, r: int) -> int:   ## the side that looks away from a wall, or -1
	for s in 4: if Keeps.at(id, c - SIDES[s].x, r - SIDES[s].y) == "#": return s
	return -1
static func _fire(o: Dictionary, id: String, c: int, r: int) -> void:
	var s := _away(id, c, r); var p := Keeps.spot(c, r); var free := s < 0 or not Keeps.roofed(id, c, r); var q: Array = STYLE[id].hearth if free else STYLE[id].wallfire
	put(o, "keeps/" + q[0], p, 0.0 if free else float(s)); put(o, "keeps/fire", p - (Vector2.ZERO if free else Vector2(SIDES[s]) * q[1]), 0.0, q[2], Vector3(1.0, 0.93 if free else 1.0, 1.0) * q[3])
## A channel of fire, straight, round a corner or with an arm to one side, and the grating over it.
static func _fall(o: Dictionary, id: String, c: int, r: int) -> void:
	var on := []; for s in 4: on.append("^+U".contains(Keeps.at(id, c + SIDES[s].x, r + SIDES[s].y)))
	var along: bool = on[1] or on[3]; var n := on.count(true); var name_ := "channel"; var turn := 0 if along else 1
	if n == 3 or on[0] != on[2]:   # round a corner the side that is open for nothing lies against a wall
		name_ = "tee"; for s in 4: if not on[s] and on[(s + 2) % 4] and (n == 3 or not on[(s + 1) % 4] and Keeps.at(id, c + SIDES[(s + 1) % 4].x, r + SIDES[(s + 1) % 4].y) == "#" or not on[(s + 3) % 4] and Keeps.at(id, c + SIDES[(s + 3) % 4].x, r + SIDES[(s + 3) % 4].y) == "#"): turn = (s + 2) % 4
	put(o, "keeps/tubal_" + name_, Keeps.spot(c, r), turn)
	if Keeps.at(id, c, r) == "+": put(o, "keeps/tubal_grating", Keeps.spot(c, r), 0.0 if along else 1.0)
## A ledge looks to where the floor is. A stair is one piece for both its tiles, its foot to +z before it is turned.
static func _ledge(o: Dictionary, id: String, c: int, r: int) -> void:
	var p := Keeps.spot(c, r); put(o, "keeps/nimrod_floor_" + ("a" if Keeps.roofed(id, c, r) else "c"), p, 0.0)
	if Keeps.at(id, c, r) != "/":
		for s in 4: if ",.123456789K".contains(Keeps.at(id, c + SIDES[s].x, r + SIDES[s].y)): put(o, "keeps/nimrod_ledge", p, s); break
		return
	for s in 4: if "=s".contains(Keeps.at(id, c + SIDES[s].x, r + SIDES[s].y)): put(o, "keeps/nimrod_stair", p - Vector2(SIDES[s]) * Keeps.TILE * 0.5, s)
static func _wall(o: Dictionary, id: String, c: int, r: int, d: int) -> void:
	var p := Keeps.spot(c, r); var q: Dictionary = STYLE[id]; var pre: String = "keeps/" + q.pre; var open := []; var under := false
	for s in 4: var n := Keeps.at(id, c + SIDES[s].x, r + SIDES[s].y); open.append(n != "#" and n != "U"); under = under or n != "#" and n != " " and n != "U" and Keeps.roofed(id, c + SIDES[s].x, r + SIDES[s].y) or n in ["D", "G", "I"]
	var torn: bool = id == "og" and not under and open[0] == open[2] and open[1] == open[3] and open[0] != open[1] and d % 5 == 0
	var hall := false; for x in HALLS.get(id, []): hall = hall or c >= x[0] - 1 and c <= x[2] + 1 and r >= x[1] - 1 and r <= x[3] + 1
	if not torn: put(o, pre + ("plate" if hall else "cap"), p, d % 4 if not hall else (1.0 if open[1] or open[3] else 0.0))
	for s in 4:
		if not open[s]: continue
		var n := Keeps.at(id, c + SIDES[s].x, r + SIDES[s].y); var face: String = q.outer[d % q.outer.size()] if n == " " else q.walls[(d + s) % 8]
		if Keeps.at(id, c, r) == "U": face = "sluice"
		put(o, "keeps/wall_torn" if torn else pre + face, p, s)
		if open[(s + 1) % 4]: put(o, pre + "post", p + (Vector2(SIDES[s]) + Vector2(SIDES[(s + 1) % 4])) * 0.88, 0.0)
		if n == " " and q.buttress[0] != "" and (c + r) % q.buttress[1] == 0 and not torn and absf(p.y) > 8.0 and Keeps.at(id, c, r) == "#": put(o, "keeps/" + q.buttress[0], p, s)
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

func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var id := OS.get_environment("KEEP"); if id == "": id = "og"
	var out: String = a[0]; var L := lay(id); var open := OS.get_environment("OPEN") != ""; if open: _opened(L)
	var draws := 0; var tris := 0; var corners := 0; var kinds := 0
	for n: String in L:
		var m_ := n + "_far" if OS.get_environment("FAR") != "" and ResourceLoader.exists("res://assets/models/%s_far.glb" % n) else n
		for q: Dictionary in Mats.model(m_):
			var mesh: Mesh = q.mesh
			for i in mesh.get_surface_count(): if Mats.kind(mesh.surface_get_material(i)) == "house": var h: ShaderMaterial = mesh.surface_get_material(i).duplicate(); h.set_shader_parameter("tint", Data.HOUSES[STYLE.keys().find(id)].color); mesh.surface_set_material(i, h)
			var mm := Mats.multi(mesh, L[n].size()); add_child(mm); if ["roof", "beam", "chain", "swag", "shaft", "rafter", "gable", "tie", "ridge", "crown"].any(func(w): return n.contains(w)): mm.add_to_group("roof")
			draws += mesh.get_surface_count(); kinds += 1
			for i in L[n].size(): mm.multimesh.set_instance_transform(i, L[n][i] * q.xf * (Transform3D(Basis(Vector3.RIGHT, deg_to_rad(105.0)), Vector3.ZERO) if open and q.name == "lid" else Transform3D.IDENTITY)); mm.multimesh.set_instance_custom_data(i, Color(0, 1, fmod(i * 0.618, 1.0), 0))
			if n == "keeps/fire" or n.contains("shaft"): mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mm.multimesh.visible_instance_count = L[n].size(); for i in mesh.get_surface_count(): var ar := mesh.surface_get_arrays(i); corners += ar[Mesh.ARRAY_VERTEX].size() * L[n].size(); tris += (ar[Mesh.ARRAY_INDEX].size() / 3) * L[n].size()
	print("LOOK %d kinds of mesh, %d draws, %d pieces, %d corners, %d triangles, %d fires" % [kinds, draws, L.values().reduce(func(s, v): return s + v.size(), 0), corners, tris, L["keeps/fire"].size()])
	if a.has("check"): for n: String in L: print("KIND %s x%d: %s" % [n.trim_prefix("keeps/"), L[n].size(), ", ".join(Mats.model(n).map(func(q): return "%d %s" % [q.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() if q.mesh.get_surface_count() == 1 else range(q.mesh.get_surface_count()).reduce(func(z, i): return z + q.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size(), 0), "+".join(range(q.mesh.get_surface_count()).map(func(i): return Mats.kind(q.mesh.surface_get_material(i))))]))])
	print("LOOK flaws: ", Keeps.flaws(id)); if a.size() > 1 and a[1] == "check": get_tree().quit(); return
	var lamps := []
	for i in L["keeps/fire"].size():
		var t: Transform3D = L["keeps/fire"][i]
		var l := OmniLight3D.new(); l.light_color = STYLE[id].light; l.omni_range = 15.0; l.omni_attenuation = 1.1; l.light_energy = STYLE[id].get("power", 5.0); l.light_specular = 0.4; l.position = t.origin + Vector3.UP * (1.6 if t.basis.y.length() > 1.0 else 0.7)   # over the tusks of a hearth, or they shade half the chamber
		add_child(l); lamps.append(l)
	for t in Keeps.all(id, "^"): if (t.x + t.y) % 3 == 0: var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.36, 0.10); l.omni_range = 11.0; l.light_energy = 6.0; l.light_specular = 0.3; l.position = Vector3(Keeps.spot(t.x, t.y).x, 0.7, Keeps.spot(t.x, t.y).y); add_child(l); lamps.append(l)
	for t: Transform3D in L.get("keeps/tubal_furnace", []): var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.42, 0.12); l.omni_range = 22.0; l.light_energy = 7.0; l.position = t * Vector3(0, 2.6, -3.4); add_child(l); lamps.append(l)
	for q: Array in Keeps.pairs(id, "a"): var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.93, 0.78); l.omni_range = 13.0; l.light_energy = 5.0; l.position = Vector3(q[0].x, 2.6, q[0].y - 0.9); add_child(l); lamps.append(l); var st := MeshInstance3D.new(); var cy := CapsuleMesh.new(); cy.radius = 0.36; cy.height = 2.4; st.mesh = cy; st.material_override = Mats.slot("holy"); st.position = Vector3(q[0].x, 1.26, q[0].y); add_child(st)   # somebody else models the angel: this only stands in for its height and light
	var sky := SkyView.new(); add_child(sky); sky.sun.shadow_enabled = true; sky.sun.directional_shadow_max_distance = 130.0; var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.far = 3000.0
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); g.mesh = pm; var m: ShaderMaterial = Mats.slot("stem").duplicate(); for k in ["tint", "tint2", "through"]: m.set_shader_parameter(k, Color("4aa866"))
	m.set_shader_parameter("rough", 1.0); g.material_override = m; add_child(g); var figs := Figures.new(); add_child(figs)
	var ly := CanvasLayer.new(); ly.layer = 0; add_child(ly); var post := ColorRect.new(); var ps := ShaderMaterial.new(); ps.shader = load("res://shaders/post.gdshader"); ps.set_shader_parameter("noise_t", Mats.tex("noise")); post.material = ps; post.set_anchors_preset(Control.PRESET_FULL_RECT); ly.add_child(post)
	var qm := QuadMesh.new(); var im := ShaderMaterial.new(); im.shader = load("res://shaders/ink.gdshader"); im.set_shader_parameter("noise_t", Mats.tex("noise")); im.render_priority = -128; qm.material = im; var ink := MeshInstance3D.new(); ink.mesh = qm; ink.extra_cull_margin = 16384.0; ink.position.z = -1.0; cam.add_child(ink)
	for v: String in a.slice(1) if a.size() > 1 else VIEWS[id].keys():
		var q: Array = VIEWS[id][v]; cam.fov = q[3]; cam.position = Vector3(q[0][0], q[0][1], q[0][2]); cam.look_at(Vector3(q[1][0], q[1][1], q[1][2])); sky.clock = q[2]; get_tree().set_group("roof", "visible", v != "plan"); var F := []; for f in q[4]: F.append([figs.nat.spawn(f[3], 1.0), f])
		var t := Keeps.tile(Vector2(q[0][0], q[0][2])); var within := Keeps.inside(Keeps.at(id, t.x, t.y)) and Keeps.roofed(id, t.x, t.y); lamps.sort_custom(func(x, y): return x.position.distance_to(cam.position) < y.position.distance_to(cam.position))
		for i in lamps.size(): lamps[i].visible = i < 14; lamps[i].shadow_enabled = i < 6
		for k in 4 if v != (a[1] if a.size() > 1 else "above") else 9:   # the sky lights the scene only after some frames
			for f in F: figs.nat.put(f[0], Vector3(f[1][0], 0, f[1][1]), -deg_to_rad(f[1][2]), -deg_to_rad(f[1][2]), Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
			figs.update(0.05, cam.position); sky.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; sky.env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; sky._last = -1.0; sky.update()
			if within: _shade(sky, STYLE[id])
			await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_window().get_texture().get_image().save_png("%s%s.png" % [out, v]); print("LOOK ", v); for f in F: figs.nat.put(f[0], Vector3(0, -50, 0), 0, 0, Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
	get_tree().quit()
static func _opened(L: Dictionary) -> void:
	L["keeps/bonds_broken"] = L["keeps/bonds"]; for n in ["keeps/bonds", "keeps/bar"]: L.erase(n)
	for n: String in L:
		if n.ends_with("leaf"):
			for i in L[n].size(): L[n][i].origin.y = -5.55 if "agag" in n else -4.65
	for i in L["keeps/grate"].size(): L["keeps/grate"][i].basis = L["keeps/grate"][i].basis * Basis(Vector3.UP, deg_to_rad(-96.0 if i % 2 == 0 else 96.0))
## Under a roof the sky gives almost nothing. SkyView knows only the open air and the closed hold of the ark, so this is what the keep still asks of it.
func _shade(sky: SkyView, q: Dictionary) -> void:
	if OS.get_environment("RAW") != "": return
	sky._last = -1.0; sky.update(); var e := sky.env; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = q.shade; e.ambient_light_energy = q.dim; e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; e.tonemap_exposure = 0.85; e.ssao_enabled = true
