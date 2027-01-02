extends Feature
## What beating a captain or the crooked serpent would give, beside the large map. The rules are in scripts/sim/parts/boons.gd.

var won := {}   ## id of Data.BOONS.of -> wins, as the host says

func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void: won = d.get("won", {})
func wins(boss: String) -> int: return won.get(boss, 0)
## What the crew would have of this one after beating it once more.
func next(boss: String) -> String: return Boons.says(boss, wins(boss) + 1)
## Who can still be beaten in this garden: [id, name, colour of the mark].
func left() -> Array:
	var out := []; var keeps: Feature = w.feature("keep")
	for k in Keeps.IDS:
		if keeps.stands(k) and not keeps.own(k): var h := Keeps.IDS.find(k); out.append([k, Data.KEEPS.captains[h], h])
	if not w.feature("serpent").tamed: out.append(["crooked", "Crooked serpent", -1])
	return out
## Beside the large map, under its layers, each with the mark that it has there. `mark`: how the map makes one, from words and a colour.
func list(at: VBoxContainer, mark: Callable) -> void:
	var v := UI.v(1); at.add_child(v)
	for q: Array in left():
		var r := UI.h(9); r.add_child(Hues.legend(q[2]) if q[2] >= 0 else mark.call("Deep grass", UI.WATER)); r.add_child(UI.label(q[1], UI.NOTE)); r.add_child(UI.gap())
		r.add_child(UI.label(Boons.says(q[0], wins(q[0]) + 1, "short"), UI.NOTE, UI.GOOD)); v.add_child(r)
