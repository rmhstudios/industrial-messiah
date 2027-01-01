extends Feature
## What beating a captain or the crooked serpent would give, on the large map beside where they are. The rules are in scripts/sim/parts/boons.gd.

var won := {}   ## id of Data.BOONS.of -> wins, as the host says

func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void: won = d.get("won", {})
func wins(id: String) -> int: return won.get(id, 0)
## What the crew would have of this one after beating it once more.
func next(id: String) -> String: return Boons.says(id, wins(id) + 1)
## [place in the garden, id, lines] for all that can still be told of on the map.
func told() -> Array:
	var out := []; var keeps: Feature = w.feature("keep")
	for k in Keeps.IDS:
		if keeps.stands(k) and not keeps.own(k): out.append([Keeps.middle(w.terrain, k), k, [Data.KEEPS.captains[Keeps.IDS.find(k)], next(k)]])
	var serpent: Feature = w.feature("serpent")
	if not serpent.tamed: out.append([serpent.mid, "crooked", [next("crooked")]])   # its name stands there already
	return out
## On top of all else, and only on the large map: the radar has no room for words.
func map(c: Control, to: Callable) -> void:
	if c == w.hud.radar: return
	var font := UI.font("body", 600, 1)
	for q: Array in told():
		var o: Vector2 = to.call(q[0]); if not Rect2(Vector2.ZERO, c.size).has_point(o): continue
		var y := 30.0 if q[1] == "crooked" else 0.0   # under the name of the deep and its own
		for line: String in q[2]:
			var half := font.get_string_size(line, 0, -1, 13).x * 0.5 + 4.0
			w.hud._name(c, Vector2(clampf(o.x, half, maxf(half, c.size.x - half)), o.y + y), line, 13, UI.GOOD if line == q[2][-1] else UI.BONE); y += 15.0
