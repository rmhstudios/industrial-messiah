class_name Forts extends RefCounted
## The fortresses of the houses, on the rocks of their fields: what stands where. Rows [model of assets/models, x, z, yaw in degrees], in metres in the
## fortress's own frame: the banner at (0, 0), the field and the main gate towards -z, x to the right. A piece looks to -z, yaw 90 turns that to -x.
## Angles here are counted from the main gate to the right. Nothing is kept or sent: every machine computes the same.

const R := 33.0       ## nothing reaches farther from the middle
const OUTER := 30.0   ## the circle of Gihon's outer wall
const INNER := 11.7   ## and of the inner one
## What a body walks through here besides `Data.SOFT.all`: cloth, and moss. A hanging that closes the way stops it like a wall. THROUGH: plants.
const CLOTH := ["house", "laurel", "sepal"]
const HANGING := ["forts/gihon_screen"]
const THROUGH := ["forts/euphrates_reeds", "forts/euphrates_creeper"]
const CELLS := 140                               ## across a plan, half a metre each
## The stretch of wall that a vision of the statue shows, by house: [its middle, how wide on both sides, how deep] in the fortress's own frame. The House of Euphrates has none: its ruin has two gaps already.
static var WEAK := {1: [at(78.75, OUTER), 5.4, 2.4], 2: [Vector2(28.5, 0.0), 3.3, 2.2]}
const PLANS := "res://assets/forts/plans.txt"   ## walls for the raiders, baked from the models: tools/forts_plan.gd

## -> [x, z] at so many degrees from the gate, so far from the middle.
static func at(deg: float, r: float) -> Vector2: return Vector2(sin(deg_to_rad(deg)), -cos(deg_to_rad(deg))) * r
static func _row(l: Array, m: String, deg: float, r: float, yaw: float) -> void: var p := at(deg, r); l.append([m, snappedf(p.x, 0.001), snappedf(p.y, 0.001), yaw])
## On a circle and looking out, from in, or (side 90) lying along the way from the middle.
static func _ring(l: Array, m: String, deg: float, r: float, side := 0.0) -> void: _row(l, m, deg, r, wrapf(side - deg, -180.0, 180.0))

## By house number, see Data.HOUSES.
static func rows(house: int) -> Array:
	match house:
		1: return _gihon()
		2: return _pison()
		3: return _euphrates()
	return []

## Two round walls, one within the other. The way: in at the gate, half round between the walls, in at the back. A second way in is folded into the outer
## wall at the back and to the right.
static func _gihon() -> Array:
	var l := []
	for k in 48:   # the outer wall, but for the gate and the fold
		var a := wrapf((k + 0.5) * 7.5, -180.0, 180.0)
		if absf(a) < 7.5 or a > 97.5 and a < 150.0: continue
		_ring(l, "forts/gihon_wall_b" if k % 3 == 1 else "forts/gihon_wall", a, OUTER)
	# towers of two heights, so that no two crowns beside each other are alike; the two at the gate are high ones
	for q: Array in [[-150.0, "b"], [-97.5, ""], [-52.5, "b"], [-9.0, "b"], [9.0, "b"], [52.5, ""], [97.5, "b"], [150.0, ""]]:
		var a: float = q[0]; var p := at(a, OUTER + (0.1 if absf(a) > 10.0 else 0.0))
		l.append(["forts/gihon_tower_b" if q[1] == "b" else "forts/gihon_tower", p.x, p.y, -a])
	_row(l, "forts/gihon_gate", 0.0, OUTER - 0.15, 0.0)
	l.append(["forts/gihon_fold_out", 0.0, 0.0, 0.0]); l.append(["forts/gihon_fold_in", 0.0, 0.0, 0.0])
	for k in 24:   # the inner wall, its gate at the back
		var a := (k + 0.5) * 15.0
		if absf(a - 180.0) > 15.0: _ring(l, "forts/gihon_iwall_t" if k in [4, 7, 16, 19] else "forts/gihon_iwall_b" if k in [2, 9, 14, 21] else "forts/gihon_iwall", wrapf(a, -180.0, 180.0), INNER)
	_row(l, "forts/gihon_igate", 180.0, INNER, 180.0)
	_row(l, "forts/gihon_needle", -33.0, 9.7, 45.0)
	for a: float in [-40.0, -23.0, 23.0, 40.0, -72.0, 72.0, -122.0, 180.0, 128.0]: _ring(l, "forts/gihon_banner", a, OUTER + 1.02)
	# between the walls: hangings and short walls that stand out from one side and then from the other, so that nobody sees far
	for q: Array in [[-38.0, 24.9], [40.0, 17.1], [-118.0, 17.1], [158.0, 24.9]]: _ring(l, "forts/gihon_screen", q[0], q[1], 90.0)
	for q: Array in [[-64.0, 15.9], [66.0, 25.4], [-145.0, 25.4], [137.0, 15.9]]: _ring(l, "forts/gihon_spur", q[0], q[1], 90.0)
	for a: float in [-24.0, -118.0, 24.0, 128.0]: _ring(l, "forts/gihon_lines", a, 20.9, -90.0)
	for q: Array in [["hut", 30.0], ["hut_b", -28.0], ["hut", -52.0], ["hut_b", 57.0], ["hut", -128.0], ["hut_b", -166.0], ["hut", 171.0], ["hut_b", -112.0]]:
		_row(l, "forts/gihon_" + q[0], q[1], OUTER - 2.1, wrapf(180.0 - q[1], -180.0, 180.0))
	for q: Array in [["wares", 36.0, 26.4], ["wares", -44.0, 27.4], ["wares", -158.0, 27.0], ["wares", -120.0, 26.8], ["wares", 163.0, 26.6]]:
		_ring(l, "forts/gihon_" + q[0], q[1], q[2], 180.0)
	for q: Array in [[-6.5, 26.6], [6.5, 14.2], [-46.0, 21.0], [50.0, 13.6], [-60.0, 27.6], [96.0, 27.6], [-135.0, 20.0], [150.0, 19.0], [170.0, 13.8]]:
		_ring(l, "forts/gihon_lamp", q[0], q[1])
	for q: Array in [[52.0, 9.6], [-128.0, 9.4]]: _ring(l, "forts/gihon_wares", q[0], q[1], 180.0)
	for q: Array in [[24.0, 10.3], [-110.0, 10.3], [135.0, 10.3]]: _ring(l, "forts/gihon_lamp", q[0], q[1])
	for q: Array in [[-77.0, 27.3], [47.0, 26.9], [-152.0, 26.6]]: _ring(l, "forts/gihon_dye", q[0], q[1], 180.0)
	for a: float in [82.0, -100.0]: _ring(l, "forts/gihon_awning", a, 10.0, 180.0)
	for q: Array in [["wares", -20.0, 13.3, 0.0], ["dye", -55.0, 14.0, 0.0], ["wares", 118.0, 13.4, 0.0]]: _ring(l, "forts/gihon_" + q[0], q[1], q[2], q[3])
	for q: Array in [[-40.0, 26.6, 90.0], [-119.0, 14.6, 90.0], [39.0, 15.2, 90.0], [159.0, 27.0, 90.0]]: _ring(l, "forts/gihon_wares", q[0], q[1], q[2])   # behind the hangings
	for q: Array in [[-14.0, 27.4, 180.0], [59.0, 14.1, 0.0], [-103.0, 27.3, 180.0], [146.0, 27.0, 180.0], [-138.0, 14.0, 0.0]]: _ring(l, "forts/gihon_shrine", q[0], q[1], q[2])
	for q: Array in [[14.0, 27.8], [-22.0, 27.6], [33.0, 13.8], [-33.0, 13.4], [62.0, 27.2], [-70.0, 13.6], [101.0, 28.0], [-108.0, 13.2], [127.0, 14.4], [-157.0, 13.4], [164.0, 13.6], [-66.0, 26.0], [44.0, 14.0], [-176.0, 27.4]]:
		_ring(l, "forts/gihon_shrub", q[0], q[1], q[0] * 3.0)
	# out in the ring: what stands free, so that the ground between the walls is not bare
	for q: Array in [["shrub", 30.0, 18.5, 210.0], ["lines", 58.0, 20.9, -90.0], ["shrub", -28.0, 23.0, -196.0], ["wares", -55.0, 20.5, 70.0], ["lines", -143.0, 20.9, -90.0], ["shrine", -146.0, 17.0, 180.0], ["shrub", 52.0, 27.0, 360.0], ["shrub", -58.0, 17.5, -40.0], ["dye", -18.0, 22.0, 110.0], ["shrub", -131.0, 26.0, -30.0], ["shrub", 152.0, 14.6, 100.0]]:
		_ring(l, "forts/gihon_" + q[0], q[1], q[2], q[3])
	# the worn way: in at the front, round both sides, in at the back
	for i in 6: l.append(["forts/gihon_flags", (i % 2) * 0.5 - 0.25, -28.0 + i * 2.1, 0.0])
	for i in range(-15, 16): if i: _ring(l, "forts/gihon_flags", i * 11.0, 18.6 + 1.3 * sin(i * 2.3), i * 37.0)
	for i in 5: l.append(["forts/gihon_flags", (i % 2) * 0.4 - 0.2, 6.0 + i * 2.0, 90.0 * (i % 2)])
	return l

## A square in terraces: walls at 28 m, four broad towers at its corners, the walls stepping back to them. The toll house with its two ways is the gate,
## a small door is at the back. Inside a market, and behind the banner the counting house under its golden dome.
static func _pison() -> Array:
	var l := []
	var lay := func(m: String, x: float, z: float, yaw: float) -> void: l.append(["forts/pison_" + m, x, z, yaw])
	for i in 8:   # the long walls: the sides, the back but for the small door, the front beside the toll house
		var s := -12.6 + i * 3.6
		lay.call("wall_b" if i % 2 else "wall", 28.5, s, -90.0); lay.call("wall" if i % 2 else "wall_b", -28.5, s, 90.0)
		if i != 1 and i != 2: lay.call("wall_b" if i % 2 else "wall", s, 28.0, 180.0)
	lay.call("postern", -7.2, 28.0, 180.0)
	for s: float in [-13.4, -9.8, 9.8, 13.4]: lay.call("wall_b" if absf(s) > 11.0 else "wall", s, -28.0, 0.0)
	lay.call("gate", 0.0, -28.0, 0.0)
	for q: Array in [[20.5, -20.5, 0.0], [-20.5, -20.5, 90.0], [-20.5, 20.5, 180.0], [20.5, 20.5, -90.0]]: lay.call("tower", q[0], q[1], q[2])
	for q: Array in [[15.0, -28.0, 17.4, -24.6], [28.2, -14.0, 24.8, -17.2], [14.4, 28.0, 17.4, 24.6], [28.2, 14.0, 24.8, 17.2]]:   # the steps back, mirrored to the left
		for side: float in [1.0, -1.0]:
			var a := Vector2(q[0] * side, q[1]); var b := Vector2(q[2] * side, q[3]); var m := (a + b) * 0.5; var n := (b - a).orthogonal().normalized()
			if n.dot(m) < 0.0: n = -n
			lay.call("step", snappedf(m.x, 0.001), snappedf(m.y, 0.001), snappedf(rad_to_deg(atan2(-n.x, -n.y)), 0.1))
	lay.call("house", 0.0, 14.5, 0.0)
	var market := {
		stall = [[-10.5, -17.0, -90.0], [-10.5, -9.5, -90.0], [10.5, -17.0, 90.0], [-19.5, -10.5, 90.0], [17.0, -14.0, -90.0], [-22.0, 11.0, 0.0], [20.0, 12.0, 90.0], [-20.0, 12.0, -90.0], [11.0, 23.0, 180.0]],
		awning = [[-24.5, -10.0, -90.0], [23.5, -10.5, 90.0], [11.0, -23.0, 0.0], [-13.5, 23.0, 180.0]],
		table = [[7.6, -20.5, 90.0], [-7.4, -13.5, -90.0], [-6.5, 7.6, 0.0], [6.5, 7.6, 0.0], [18.5, -11.0, -20.0]],
		scales = [[9.6, -9.0, 25.0], [-17.5, -19.0, 45.0]],
		chests = [[8.8, 12.5, 90.0], [-8.8, 12.5, -90.0], [-8.6, 17.6, -90.0], [8.6, 17.8, 90.0], [-25.0, 11.0, -90.0], [-10.8, -23.6, 0.0]],
		bales = [[-25.5, -13.0, -80.0], [25.5, 11.5, 100.0], [15.5, -23.6, 10.0], [-3.5, 24.8, 0.0], [4.5, 24.6, 185.0]],
		jars = [[-25.8, 9.0, -90.0], [25.8, -12.0, 90.0], [-14.8, -23.4, 0.0], [12.0, 9.0, 90.0], [-12.0, 9.0, -90.0]],
		lamp = [[-5.8, -22.6, 0.0], [5.8, -22.6, 0.0], [-8.6, 8.8, 0.0], [8.6, 8.8, 0.0], [-3.8, 24.0, 0.0], [-15.0, -10.0, 0.0], [15.0, 10.0, 0.0]],
		pillar = [[-5.2, -16.0, 0.0], [5.2, -16.0, 0.0], [-5.2, -7.5, 0.0], [5.2, -7.5, 0.0]],
		toll = [[-6.2, -25.0, 0.0], [6.2, -25.0, 180.0]],
		banner = [[-12.0, -26.7, 180.0], [12.0, -26.7, 180.0], [-27.3, -5.4, -90.0], [-27.3, 5.4, -90.0], [27.3, -5.4, 90.0], [27.3, 5.4, 90.0], [5.4, 26.7, 0.0]],
	}
	for n: String in market: for q: Array in market[n]: lay.call(n, q[0], q[1], q[2])
	for i in 13: for k in [-1, 0, 1]: lay.call("flags", k * 2.45, -24.6 + i * 2.45, 0.0)   # the way, and the square before the counting house
	for i in [-4, -3, -2, 2, 3, 4]: for k in 5: lay.call("flags", i * 2.45, -4.6 + k * 2.45, 0.0)
	for i in 3: lay.call("flags", -7.2 + i * 0.4, 25.2 - i * 2.5, 0.0)
	return l

## A ruin that a garden has broken and a house has made its own. Leaning, cracked walls held by roots, a great tree grown up through the back of it, halls of
## reeds, water through the yard. The way in: the gate between two broken towers, or one of two gaps broken into the wall, to the right at the back and
## to the left.
static func _euphrates() -> Array:
	var l := []
	for n: String in ["wall_east", "wall_back", "wall_west", "tree", "channel"]: l.append(["forts/euphrates_" + n, 0.0, 0.0, 0.0])   # built where they stand
	_row(l, "forts/euphrates_gate", 0.0, 29.3, 0.0)
	for q: Array in [["hall", 8.6, -16.0, 24.0], ["hall", 17.0, 14.5, -50.0], ["hall_small", -17.5, 14.0, 52.0], ["hall_small", -14.5, -16.0, -36.0]]:
		l.append(["forts/euphrates_" + q[0], q[1], q[2], q[3]])
	for q: Array in [[24.0, 26.0], [-24.0, 26.0], [66.0, 26.0], [160.0, 25.5], [-145.0, 24.5]]: _ring(l, "forts/euphrates_perch", q[0], q[1], 180.0)
	for q: Array in [["pillar_fallen", 5.5, -10.5, 32.0], ["pillar_fallen", -6.0, 24.0, -12.0], ["pillar_fallen", 10.0, 9.0, 40.0],
			["pillar", 7.5, -22.0, 0.0], ["pillar", 10.5, -5.5, 70.0], ["pillar", -10.8, -5.0, 200.0], ["pillar", -12.3, 7.0, 130.0],
			["boat", -13.5, 21.0, 40.0], ["wares", 21.5, -12.0, 120.0], ["wares", -9.0, -20.5, 40.0], ["wares", 11.0, 23.5, 200.0], ["wares", -22.0, -11.5, 250.0]]:
		l.append(["forts/euphrates_" + q[0], q[1], q[2], q[3]])
	for q: Array in [[9.0, 25.6], [-13.0, 25.0], [97.0, 28.0], [220.0, 26.0]]: _ring(l, "forts/euphrates_fire", q[0], q[1])
	for q: Array in [[8.0, 9.0], [-52.0, 8.0], [50.0, 26.5], [130.0, 24.5], [228.0, 25.0], [-55.0, 26.5]]: _ring(l, "forts/euphrates_standard", q[0], q[1], 180.0 if q[1] > 10.0 else 0.0)
	for q: Array in [[102.0, 30.0], [126.0, 30.0], [229.0, 29.8], [254.0, 29.6]]: _ring(l, "forts/euphrates_rubble", q[0], q[1], 90.0)   # the gaps
	for a: float in [17.0, -17.0, 40.0, -38.0, 60.0, 130.0, -132.0, 146.0, 172.0, -166.0]: _ring(l, "forts/euphrates_stakes", a, 31.4)
	for a: float in [28.0, -36.0, 62.0, -72.0, 96.0, -99.0, 144.0, -148.0, 188.0]: _ring(l, "forts/euphrates_thorns", a, 30.9)
	for q: Array in [[-8.9, -12.0], [-11.8, 10.5], [-6.4, -20.5], [-11.0, 20.5], [-6.4, 20.0], [-10.4, -3.0], [-6.0, 4.5]]: l.append(["forts/euphrates_reeds", q[0], q[1], q[0] * 37.0])
	for q: Array in [[-18.0, -13.5], [-3.0, -18.5], [13.5, -13.0], [19.0, 13.5], [-21.0, 13.0], [9.0, 4.0], [-9.5, 9.5], [3.0, 23.0], [-6.0, 14.0], [-15.0, -23.0], [18.0, -20.0]]:
		l.append(["forts/euphrates_creeper", q[0], q[1], q[0] * 29.0 + q[1] * 11.0])
	for q: Array in [[-13.0, 24.0], [22.0, 17.0], [-20.0, -19.0], [2.5, 26.0]]: l.append(["forts/euphrates_reeds", q[0], q[1], q[0] * 37.0])
	# the worn way: in at the gate and on to the banner, and in at the gaps
	for i in 12: l.append(["forts/euphrates_flags", 0.5 * sin(i * 2.1), -26.5 + i * 1.85, i * 47.0])
	for a: float in [113.0, 241.5]:
		for i in 7: var p := at(a + 3.0 * sin(i * 1.7), 25.5 - i * 2.9); l.append(["forts/euphrates_flags", p.x, p.y, i * 61.0])
	return l

## The fortress of whoever holds that field (number in Data.ERGS), in the world: [[model, place, heading], ...]. A heading as in `Strongholds.camp`.
static func stands(ter: Terrain, field: int) -> Array:
	var h := heading(ter, field)
	return rows(field % Data.HOUSES.size()).map(func(q: Array) -> Array: return [q[0], out(ter, field, Vector2(q[1], q[2])), wrapf(h + deg_to_rad(q[3]), -PI, PI)])

## Does a body walk through that material of that model?
static func soft(model: String, material: String) -> bool:
	return model in THROUGH or material in Data.SOFT.all or material in CLOTH and not model in HANGING

## The plan of each house's walls, by house number: see native/src/fort.rs.
static func plans() -> Dictionary:
	var l := FileAccess.get_file_as_string(PLANS).split("\n\n", false); var r := {}
	for i in l.size(): r[i + 1] = l[i]
	return r

## The heading of the fortress of that field, as `stands` turns it.
static func heading(ter: Terrain, field: int) -> float: var way: Vector2 = Data.erg_center(field) - ter.outposts[field]; return atan2(-way.x, -way.y)
## From the fortress's own frame into the world.
static func out(ter: Terrain, field: int, p: Vector2) -> Vector2: return ter.outposts[field] + p.rotated(-heading(ter, field))

## Where p, in the fortress's own frame, lies from the weak stretch of that house: x along the wall, y through it.
static func _along(house: int, p: Vector2) -> Vector2: var m: Vector2 = WEAK[house][0]; var out_ := m.normalized() if house == 1 else Vector2.RIGHT; var d := p - m; return Vector2(d.dot(out_.orthogonal()), d.dot(out_))
## Does that row of `rows` belong to it?
static func weak(house: int, q: Array) -> bool:
	if not WEAK.has(house) or not ("wall" in q[0] or "banner" in q[0]): return false
	var d := _along(house, Vector2(q[1], q[2])); return absf(d.x) < WEAK[house][1] and absf(d.y) < WEAK[house][2]
## The same for what stands at that place of the world.
static func weak_at(ter: Terrain, field: int, n: String, p: Vector2) -> bool: var v := (p - ter.outposts[field]).rotated(heading(ter, field)); return weak(field % Data.HOUSES.size(), [n, v.x, v.y])
## Does somebody at p stand before it, or behind?
static func at_weak(ter: Terrain, field: int, p: Vector2, reach: float) -> bool:
	var house := field % Data.HOUSES.size(); if not WEAK.has(house): return false
	var d := _along(house, (p - ter.outposts[field]).rotated(heading(ter, field))); return absf(d.x) < WEAK[house][1] + 1.0 and absf(d.y) < reach
## The plan of its walls with that stretch lying down.
static func broken(house: int) -> String:
	var l: PackedStringArray = plans()[house].strip_edges().split("\n")
	for y in l.size(): for x in l[y].length(): var d := _along(house, Vector2(x, y) * 0.5 - Vector2.ONE * (CELLS * 0.25 - 0.25)); if absf(d.x) < WEAK[house][1] and absf(d.y) < WEAK[house][2]: l[y][x] = "."
	return "\n".join(l) + "\n"

## Where guards stand, in the fortress's own frame.
static func posts(house: int) -> Array:
	var q := []
	match house:
		1: q = [[-3.0, -24.8], [3.0, -24.8], [16.1, -13.5], [-18.0, -16.0], [-16.9, 14.1], [21.3, 5.7], [-8.0, 20.0], [12.0, 18.5],
		[-3.6, 15.0], [3.6, 15.0], [-7.0, 2.0], [7.0, 2.0], [-2.0, -5.6], [0.0, 7.5]]
		2: q = [[-2.6, -23.0], [2.6, -23.0],   # inside the toll house
			[-14.5, -15.5], [14.0, -13.5], [-6.0, -20.0],   # between the stalls
			[-3.4, 7.0], [3.4, 7.0], [-11.2, 16.0], [11.2, 16.0], [-7.2, 22.0],   # by the counting house
			[-14.0, 20.0], [14.0, 20.0], [-22.0, -14.0], [22.0, -14.0]]   # archers at the feet of the towers
		3: q = [[-2.9, -24.6], [2.1, -24.1], [21.4, -9.4], [-19.0, -11.4], [12.6, -16.9], [19.6, 11.9], [-14.6, 11.4], [-16.6, -13.1], [18.4, -18.1],
			[-4.1, 19.4], [14.4, 10.9], [5.9, 1.4], [-4.1, -6.1], [-0.1, 6.4]]
	return q.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
