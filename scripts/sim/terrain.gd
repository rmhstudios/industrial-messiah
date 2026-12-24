class_name Terrain
extends RefCounted
## Deterministic planet surface. Same seed gives the same planet on server and clients,
## so terrain is never sent over the network. The heavy lifting is in native/src/terrain.rs.

const N := 1025
const STEP := 2.0
const HALF := 1024.0
const OUTPOST_R := 40.0
const PLATEAU_H := 5.0

var seed := 1
var nat := NativeTerrain.new()
var ores: Array = []               ## {item, pos: Vector2, r}
var outposts := PackedVector2Array() ## one per erg
var landmarks: Dictionary = {}     ## easter egg places
static var _cache := {}

## Planets are immutable, so the host's server and client share one.
static func of(s: int) -> Terrain:
	if not _cache.has(s):
		if _cache.size() > 2: _cache.clear()
		_cache[s] = Terrain.new(s)
	return _cache[s]

func _init(s := 1) -> void:
	seed = s; var e := PackedFloat32Array()
	for i in Data.ERGS.size():
		var c := Data.erg_center(i); var d: Dictionary = Data.ERGS[i]
		outposts.append(c.normalized() * (float(d.dist) - float(d.r) - OUTPOST_R - 12.0) if i > 0 else Vector2.ZERO)
		e.append_array([c.x, c.y, float(d.r), outposts[i].x, outposts[i].y])
	nat.generate(s, Data.PLATEAU_R, PLATEAU_H, OUTPOST_R, e)
	_place_ores()
	landmarks = {
		peak = nat.peak(), duck = outposts[4] + Vector2(27, 9), pyramid = Data.erg_center(3) + Vector2.from_angle(1.9) * 172.0,
		box = outposts[2] + Vector2(-24, 14), monkey = Data.erg_center(5) + Vector2.from_angle(4.4) * 196.0,
	}

func height(x: float, z: float) -> float: return nat.height(x, z)
func at(p: Vector2) -> Vector3: return Vector3(p.x, nat.height(p.x, p.y), p.y)
func normal(x: float, z: float) -> Vector3: return nat.normal(x, z)
func is_rock(x: float, z: float) -> bool: return nat.is_rock(x, z)

func _place_ores() -> void:
	for o in [["ore_fe", 58, 40], ["ore_fe", 66, 170], ["ore_fe", 92, 255], ["ore_cu", 60, 330], ["ore_cu", 88, 120], ["ore_cu", 94, 205], ["ore_fe", 95, 10]]:
		ores.append({item = o[0], pos = (Vector2.from_angle(deg_to_rad(o[2])) * o[1]).snapped(Vector2(2, 2)), r = 7.0})
	for e in range(1, outposts.size()):
		var d: Vector2 = outposts[e].normalized().orthogonal() * 20.0
		ores.append({item = "ore_fe", pos = (outposts[e] + d).snapped(Vector2(2, 2)), r = 7.0})
		ores.append({item = "ore_cu", pos = (outposts[e] - d).snapped(Vector2(2, 2)), r = 7.0})

func ore_at(p: Vector2) -> String:
	for o in ores:
		if o.pos.distance_squared_to(p) < o.r * o.r: return o.item
	return ""
