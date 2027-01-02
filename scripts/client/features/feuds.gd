extends Feature
## Whose land each field is, as this machine knows it, and on the map two swords above the name of the field that the houses fight for: while they ask the crew to take a side, see
## features/demands.gd, and while they fight. The rules are in scripts/sim/parts/feuds.gd.

const Seal := preload("res://scripts/client/features/parley.gd")

var owners: Array = Feuds.defaults()   ## of each field, the house whose land it is. Not `owner`: a node has one of its own
var fight := {}                        ## {attacker, defender, field, left}, {} : none

func state(d: Dictionary) -> void: owners = d.get("owner", Feuds.defaults()); fight = d.get("fight", {})
func of(field: int) -> int: return owners[field]
## The field that is claimed or fought over, or -1.
func fought() -> int:
	var m: Dictionary = w.feature("demands").matter
	return m.field if m.get("kind") == "side" else fight.get("field", -1)

## emit("feud", [attacker, defender, field, won, side]): it is decided. The words are the host's toast.
func on(m: String, d: Variant) -> bool:
	if m != "feud": return false
	Sfx.play("horn" if d[3] else "bell2", null, 0.4); return true

func on_map(m: Control, to_map: Callable, _k: float) -> void:
	var f := fought(); if f < 0: return
	var q: Vector2 = to_map.call(Data.erg_center(f)) + Vector2(0, -17); m.draw_circle(q, 10.0, Color(UI.INK, 0.85), true, -1, true); Seal.Swords.blades(m, q)
