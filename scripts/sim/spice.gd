class_name SpiceField
extends RefCounted
## Spice in the sand, 256 x 256 cells of 8 m. It grows back. `extracted` is everything ever taken, `reserve` what the planet held at the start. Thin wrapper: storage and searches live in native/src/spice.rs.

var nat := NativeSpice.new()
var reserve: float: get = _reserve
var extracted: float: get = _extracted
var erg_left: PackedFloat32Array: get = _left

## fields: the only ones that bear any, all of it. Empty: every one its share.
func _init(t: Terrain, total: float, fields: Array = []) -> void:
	_t = t; var sum := 0.0; for i in fields: sum += float(Data.ERGS[i].share)
	for i in Data.ERGS.size(): var c := Data.erg_center(i); var part := float(Data.ERGS[i].share); _ergs.append_array([c.x, c.y, float(Data.ERGS[i].r), part if fields.is_empty() else (part / sum if i in fields else 0.0)])
	_lay(total)
var _t: Terrain; var _ergs := PackedFloat32Array(); var _total_ := 0.0
func _lay(total: float) -> void:
	_total_ = total; nat.setup(_t.nat, _t.seed, total, _ergs)
	var f: Dictionary = Data.FERTILE
	nat.fertilize(_t.seed, _t.outposts, PackedFloat32Array([f.base, f.noise, f.meadow, f.meadow_noise, f.rich, f.rich_noise, f.full, f.none, Terrain.OUTPOST_R + 12.0, f.held]))
## `k` times as much of everything: what lies there, what was taken and what there was at the start. So every share stays what it was. Whoever holds `nat`
## keeps it. The claims have to be set again.
func widen(k: float) -> void:
	var a := nat.amounts(); var had := nat.extracted; _lay(_total_ * k); for i in a.size(): a[i] *= k
	nat.load_amounts(a); nat.extracted = had * k; for e: int in _hold: nat.set_held(e, _hold[e])

func _reserve() -> float: return nat.reserve
func _extracted() -> float: return nat.extracted
func _left() -> PackedFloat32Array: return nat.left_all()
var erg_total: PackedFloat32Array: get = _total
func _total() -> PackedFloat32Array:
	var r := PackedFloat32Array(); for i in Data.ERGS.size(): r.append(nat.erg_total(i))
	return r
## Whether there is any at all: a field without manna has no charter.
func bears(i: int) -> bool: return nat.erg_total(i) > 0.0
@warning_ignore("integer_division")
static func center(i: int) -> Vector2: return Vector2((i % 256 + 0.5) * Data.CELL - 1024.0, (i / 256 + 0.5) * Data.CELL - 1024.0)
func set_claims(c: Array) -> void: for i in c.size(): nat.set_claim(i, c[i])
func fraction() -> float: return clampf(nat.extracted / nat.reserve, 0.0, 1.0)
func amount_at(p: Vector2) -> float: return nat.amount_at(p)
func erg_at(p: Vector2) -> int: return nat.erg_at(p)
## How many times as fast manna is dug at p right now, see `Data.FERTILE`. rich_soil: by nature, whoever holds it.
func fat_at(p: Vector2) -> float: return nat.fat_at(p)
func rich_soil(p: Vector2) -> float: return nat.rich_soil(p)
var _hold := {}   ## fields whose rock a house holds, for `widen`
func set_held(e: int, on: bool) -> void: _hold[e] = on; nat.set_held(e, on)
## Take up to `want` from claimed cells around p.
func take(p: Vector2, want: float, radius: float) -> float: return nat.take(p, want, radius)
func grow(part: float) -> void: nat.grow(part)
## The same on land that is alive in some places, where more of it comes back.
func grow_on(part: float, land: NativeLand) -> void: nat.grow_on(part, land, Data.LAND.field)
## only: the one field to look on, or -1. shut: a bit for each field to leave out.
func seek(p: Vector2, avoid: Array, only := -1, shut := 0) -> int: return nat.seek(p, PackedVector2Array(avoid), only, shut)
