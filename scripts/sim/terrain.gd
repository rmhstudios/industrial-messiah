class_name Terrain
extends RefCounted
## Deterministic planet surface. Same seed gives the same planet on server and clients,
## so terrain is never sent over the network.

const N := 1025
const STEP := 2.0
const HALF := 1024.0
const OUTPOST_R := 40.0
const PLATEAU_H := 5.0

var seed := 1
var h := PackedFloat32Array()      ## heights, N*N
var rock := PackedByteArray()      ## 0 sand .. 255 rock
var ores: Array = []               ## {item, pos: Vector2, r}
var outposts := PackedVector2Array() ## one per erg
var landmarks: Dictionary = {}     ## easter egg places
var _n := {}
var _rows_h: Array = []
var _rows_r: Array = []
var _cx := PackedVector2Array(); var _cr := PackedFloat32Array()
static var _cache := {}

## Planets are immutable, so the host's server and client share one.
static func of(s: int) -> Terrain:
	if not _cache.has(s):
		if _cache.size() > 2: _cache.clear()
		_cache[s] = Terrain.new(s)
	return _cache[s]

func _init(s := 1) -> void:
	seed = s
	for d in [["warp", 0.0022, 3], ["ridge", 0.0085, 2], ["dune", 0.0036, 2], ["fine", 0.035, 2], ["rock", 0.012, 4], ["mesa", 0.0032, 2]]:
		var f := FastNoiseLite.new(); f.seed = s * 31 + hash(d[0]) % 1000; f.frequency = d[1]
		f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; f.fractal_octaves = d[2]; _n[d[0]] = f
	for i in Data.ERGS.size():
		var c := Data.erg_center(i); var e: Dictionary = Data.ERGS[i]
		outposts.append(c.normalized() * (float(e.dist) - float(e.r) - OUTPOST_R - 12.0) if i > 0 else Vector2.ZERO)
		_cx.append(c); _cr.append(float(e.r))
	_rows_h.resize(N); _rows_r.resize(N)
	var g := WorkerThreadPool.add_group_task(_row, N); WorkerThreadPool.wait_for_group_task_completion(g)
	for r in _rows_h: h.append_array(r)
	for r in _rows_r: rock.append_array(r)
	_rows_h.clear(); _rows_r.clear()
	_place_ores(); _place_landmarks()

func _row(j: int) -> void:
	var rh := PackedFloat32Array(); var rr := PackedByteArray(); rh.resize(N); rr.resize(N)
	var warp: FastNoiseLite = _n.warp; var ridge: FastNoiseLite = _n.ridge; var dune: FastNoiseLite = _n.dune
	var fine: FastNoiseLite = _n.fine; var rk: FastNoiseLite = _n.rock; var mesa: FastNoiseLite = _n.mesa
	var z := j * STEP - HALF
	for i in N:
		var x := i * STEP - HALF
		var d := sqrt(x * x + z * z)
		# dunes: long crests across the wind, gentle windward side, sharp lee side
		var w := warp.get_noise_2d(x, z) * 95.0
		var u := (x * 0.86 + z * 0.51 + w) / 92.0
		var f := u - floorf(u)
		var crest := f / 0.72 if f < 0.72 else (1.0 - f) / 0.28
		crest = crest * crest * (3.0 - 2.0 * crest)
		var amp := 3.0 + 9.0 * clampf(dune.get_noise_2d(x, z) + 0.45, 0.0, 1.0)
		amp *= lerpf(0.55, 1.35, smoothstep(150.0, 700.0, d))
		var y := crest * amp + (dune.get_noise_2d(x + 900.0, z) * 10.0) + ridge.get_noise_2d(x, z) * 1.6
		var rm := 0.0
		# scattered mesas between ergs (noise first: the distance checks are the slow part)
		var ms := 0.0; var m := mesa.get_noise_2d(x + 5000.0, z - 3000.0)
		if m > 0.31 and d > Data.PLATEAU_R + 25.0:
			ms = smoothstep(0.42, 0.50, m + rk.get_noise_2d(x, z) * 0.10)
			if ms > 0.0:
				ms *= smoothstep(Data.PLATEAU_R + 25.0, Data.PLATEAU_R + 80.0, d)
				for e in _cx.size():
					var ed := Vector2(x, z).distance_to(_cx[e])
					ms *= smoothstep(_cr[e] * 1.02, _cr[e] * 1.02 + 50.0, ed)
					if e > 0: ms *= smoothstep(OUTPOST_R + 10.0, OUTPOST_R + 45.0, Vector2(x, z).distance_to(outposts[e]))
		if ms > 0.0:
			var layers := (0.5 + 0.5 * rk.get_noise_2d(x * 0.4, z * 0.4)) * 34.0 + 14.0
			layers = lerpf(layers, floorf(layers / 6.0) * 6.0, 0.6)
			y += ms * layers + ms * rk.get_noise_2d(x * 3.0, z * 3.0) * 3.0; rm = maxf(rm, smoothstep(0.05, 0.4, ms))
		# shield wall at the edge of the world
		var edge := maxf(absf(x), absf(z)); var wall := 0.0
		if edge > 895.0: wall = smoothstep(945.0, 1005.0, edge + rk.get_noise_2d(x, z) * 45.0)
		if wall > 0.0: y += wall * (75.0 + 40.0 * rk.get_noise_2d(x * 0.7, z * 0.7)); rm = maxf(rm, smoothstep(0.03, 0.3, wall))
		# flat rock: hub plateau and outposts
		var pn := 0.0; var p := 0.0
		if d < Data.PLATEAU_R + 30.0: pn = rk.get_noise_2d(x * 1.4, z * 1.4) * 10.0; p = 1.0 - smoothstep(Data.PLATEAU_R - 22.0, Data.PLATEAU_R + 14.0, d + pn)
		if p > 0.0: y = lerpf(y, PLATEAU_H, p); rm = maxf(rm, smoothstep(0.25, 0.6, p))
		for e in range(1, _cx.size()):
			var od := Vector2(x, z).distance_to(outposts[e])
			if od < OUTPOST_R + 30.0:
				pn = rk.get_noise_2d(x * 1.4, z * 1.4) * 10.0
				var o := 1.0 - smoothstep(OUTPOST_R - 6.0, OUTPOST_R + 18.0, od + pn * 0.5)
				y = lerpf(y, PLATEAU_H, o); rm = maxf(rm, smoothstep(0.25, 0.6, o))
		y += fine.get_noise_2d(x, z) * 0.22 * (1.0 - p)
		rh[i] = y; rr[i] = int(clampf(rm, 0.0, 1.0) * 255.0)
	_rows_h[j] = rh; _rows_r[j] = rr

func height(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / STEP, 0.0, N - 1.001); var fz := clampf((z + HALF) / STEP, 0.0, N - 1.001)
	var i := int(fx); var j := int(fz); fx -= i; fz -= j; var k := j * N + i
	return lerpf(lerpf(h[k], h[k + 1], fx), lerpf(h[k + N], h[k + N + 1], fx), fz)

func at(p: Vector2) -> Vector3: return Vector3(p.x, height(p.x, p.y), p.y)

func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 1.5, z) - height(x + 1.5, z), 3.0, height(x, z - 1.5) - height(x, z + 1.5)).normalized()

func is_rock(x: float, z: float) -> bool:
	var i := clampi(int((x + HALF) / STEP + 0.5), 0, N - 1); var j := clampi(int((z + HALF) / STEP + 0.5), 0, N - 1)
	return rock[j * N + i] > 110

func _place_ores() -> void:
	for o in [["ore_fe", 58, 40], ["ore_fe", 66, 170], ["ore_fe", 92, 255], ["ore_cu", 60, 330], ["ore_cu", 88, 120], ["ore_cu", 94, 205], ["ore_fe", 95, 10]]:
		ores.append({item = o[0], pos = (Vector2.from_angle(deg_to_rad(o[2])) * o[1]).snapped(Vector2(2, 2)), r = 7.0})
	for e in range(1, outposts.size()):
		var d: Vector2 = outposts[e].normalized().orthogonal() * 20.0
		ores.append({item = "ore_fe", pos = (outposts[e] + d).snapped(Vector2(2, 2)), r = 7.0})
		ores.append({item = "ore_cu", pos = (outposts[e] - d).snapped(Vector2(2, 2)), r = 7.0})

func _place_landmarks() -> void:
	var best := -1e9; var peak := Vector2.ZERO
	for j in range(80, N - 80, 6):
		for i in range(80, N - 80, 6):
			if h[j * N + i] > best: best = h[j * N + i]; peak = Vector2(i * STEP - HALF, j * STEP - HALF)
	landmarks = {
		peak = peak, duck = outposts[4] + Vector2(27, 9), pyramid = Data.erg_center(3) + Vector2.from_angle(1.9) * 172.0,
		box = outposts[2] + Vector2(-24, 14), monkey = Data.erg_center(5) + Vector2.from_angle(4.4) * 196.0,
	}

func ore_at(p: Vector2) -> String:
	for o in ores:
		if o.pos.distance_squared_to(p) < o.r * o.r: return o.item
	return ""
