class_name SpiceField
extends RefCounted
## The finite resource. One float per 8 m cell. Total across all cells == the planet's reserve.

const W := 256
const HALF := 1024.0

var amt := PackedFloat32Array()
var first := PackedFloat32Array()
var erg := PackedByteArray()       ## erg index + 1, 0 = none
var reserve := 0.0
var extracted := 0.0
var erg_left := PackedFloat32Array()
var erg_total := PackedFloat32Array()
var dirty := {}

func _init(t: Terrain, total: float) -> void:
	reserve = total
	amt.resize(W * W); first.resize(W * W); erg.resize(W * W)
	erg_left.resize(Data.ERGS.size()); erg_total.resize(Data.ERGS.size())
	var noise := FastNoiseLite.new(); noise.seed = t.seed + 77; noise.frequency = 0.016
	for e in Data.ERGS.size():
		var c := Data.erg_center(e); var r := float(Data.ERGS[e].r); var sum := 0.0; var cells := []
		for j in range(int((c.y - r + HALF) / Data.CELL), int((c.y + r + HALF) / Data.CELL) + 1):
			for i in range(int((c.x - r + HALF) / Data.CELL), int((c.x + r + HALF) / Data.CELL) + 1):
				var p := center(j * W + i); var q := p.distance_to(c) / r + noise.get_noise_2d(p.x, p.y) * 0.35
				if q >= 1.0 or t.is_rock(p.x, p.y): continue
				var v := 0.35 + (1.0 - q); amt[j * W + i] = v; erg[j * W + i] = e + 1; sum += v; cells.append(j * W + i)
		var k: float = total * float(Data.ERGS[e].share) / sum
		for ci in cells: amt[ci] *= k; first[ci] = amt[ci]
		erg_total[e] = total * float(Data.ERGS[e].share); erg_left[e] = erg_total[e]

static func center(i: int) -> Vector2: return Vector2((i % W + 0.5) * Data.CELL - HALF, (i / W + 0.5) * Data.CELL - HALF)
static func index(p: Vector2) -> int:
	var x := int((p.x + HALF) / Data.CELL); var y := int((p.y + HALF) / Data.CELL)
	return -1 if x < 0 or y < 0 or x >= W or y >= W else y * W + x

func fraction() -> float: return clampf(extracted / reserve, 0.0, 1.0)
func amount_at(p: Vector2) -> float:
	var i := index(p); return 0.0 if i < 0 else amt[i]

## Take up to `want` from cells around p. claims[e] must be true for the erg to be workable.
func take(p: Vector2, want: float, radius: float, claims: Array) -> float:
	var got := 0.0; var c := index(p)
	if c < 0: return 0.0
	var rr := int(ceil(radius / Data.CELL)); var cx := c % W; var cy := c / W
	for ring in rr + 1:
		for j in range(cy - ring, cy + ring + 1):
			for i in range(cx - ring, cx + ring + 1):
				if maxi(absi(i - cx), absi(j - cy)) != ring or i < 0 or j < 0 or i >= W or j >= W: continue
				var k := j * W + i
				if amt[k] <= 0.0 or not claims[erg[k] - 1]: continue
				if ring > 0 and center(k).distance_to(p) > radius + 4.0: continue
				var n := minf(want - got, amt[k]); _sub(k, n); got += n
				if got >= want - 0.0001: return got
	return got

func _sub(k: int, n: float) -> void:
	amt[k] -= n
	if amt[k] < first[k] * 0.02: n += amt[k]; amt[k] = 0.0   # wind takes the last dusting, still counts
	extracted += n; erg_left[erg[k] - 1] -= n; dirty[k] = true

func sweep(e: int) -> void:
	for k in amt.size():
		if erg[k] == e + 1 and amt[k] > 0.0: extracted += amt[k]; amt[k] = 0.0; dirty[k] = true
	erg_left[e] = 0.0

## Best nearby cell for an automatic harvester.
func seek(p: Vector2, claims: Array, avoid: Array) -> int:
	var best := -1; var bs := 1e18; var dens := reserve * 0.00002
	for e in erg_left.size():
		if not claims[e] or erg_left[e] <= 0.0: continue
		var c := Data.erg_center(e); var r := float(Data.ERGS[e].r) + 24.0; var far := maxf(0.0, c.distance_to(p) - r)
		if far > sqrt(bs): continue
		for j in range(maxi(0, int((c.y - r + HALF) / Data.CELL)), mini(W, int((c.y + r + HALF) / Data.CELL) + 1)):
			for i in range(maxi(0, int((c.x - r + HALF) / Data.CELL)), mini(W, int((c.x + r + HALF) / Data.CELL) + 1)):
				var k := j * W + i
				if amt[k] <= 0.0: continue
				var q := center(k); var s := q.distance_to(p) * (1.0 + dens / (amt[k] + 0.1)); s *= s
				if s >= bs: continue
				var ok := true
				for a in avoid:
					if a.distance_squared_to(q) < 400.0: ok = false; break
				if ok: bs = s; best = k
	return best
