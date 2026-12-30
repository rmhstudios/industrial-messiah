class_name Forts extends RefCounted
## The fortresses of the houses, on the rocks of their fields: what stands where. Rows [model of assets/models, x, z, yaw in degrees], in metres in the
## fortress's own frame: the banner at (0, 0), the field and the main gate towards -z, x to the right. A piece looks to -z, yaw 90 turns that to -x.
## Angles here are counted from the main gate to the right. Nothing is kept or sent: every machine computes the same.

const R := 33.0       ## nothing reaches farther from the middle
const OUTER := 30.0   ## the circle of Gihon's outer wall
const INNER := 11.7   ## and of the inner one

## -> [x, z] at so many degrees from the gate, so far from the middle.
static func at(deg: float, r: float) -> Vector2: return Vector2(sin(deg_to_rad(deg)), -cos(deg_to_rad(deg))) * r
static func _row(l: Array, m: String, deg: float, r: float, yaw: float) -> void: var p := at(deg, r); l.append([m, snappedf(p.x, 0.001), snappedf(p.y, 0.001), yaw])
## On a circle and looking out, from in, or (side 90) lying along the way from the middle.
static func _ring(l: Array, m: String, deg: float, r: float, side := 0.0) -> void: _row(l, m, deg, r, wrapf(side - deg, -180.0, 180.0))

## By house number, see Data.HOUSES. Pison (2) and Euphrates (3) are still to be built.
static func rows(house: int) -> Array:
	match house:
		1: return _gihon()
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

## The fortress of whoever holds that field (number in Data.ERGS), in the world: [[model, place, heading], ...]. A heading as in `Strongholds.camp`.
static func stands(ter: Terrain, field: int) -> Array:
	var c: Vector2 = ter.outposts[field]; var way := Data.erg_center(field) - c; var h := atan2(-way.x, -way.y)
	return rows(field % Data.HOUSES.size()).map(func(q: Array) -> Array: return [q[0], c + Vector2(q[1], q[2]).rotated(-h), wrapf(h + deg_to_rad(q[3]), -PI, PI)])

## Where guards stand, in the fortress's own frame.
static func posts(house: int) -> Array:
	if house != 1: return []
	return [[-3.0, -24.8], [3.0, -24.8], [16.1, -13.5], [-18.0, -16.0], [-16.9, 14.1], [21.3, 5.7], [-8.0, 20.0], [12.0, 18.5],
		[-3.6, 15.0], [3.6, 15.0], [-7.0, 2.0], [7.0, 2.0], [-2.0, -5.6], [0.0, 7.5]].map(func(q: Array) -> Vector2: return Vector2(q[0], q[1]))
