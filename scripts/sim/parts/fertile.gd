class_name Fertile extends Part
## Fertile land, see `Data.FERTILE` and native/src/fertile.rs. Here: serpents hear more on rich ground, and a house that holds the
## stronghold beside a field takes its share of what is dug there, unless its manna works there are broken. The part `strongholds` says who holds, where there is one.

var held: Array = []   ## fields whose stronghold a house holds

## Which of `Data.FERTILE.grades` a yield is.
static func grade(yield_: float) -> int:
	var g := 0
	for i in Data.FERTILE.grades.size(): if yield_ >= float(Data.FERTILE.grades[i].from) - 0.0001: g = i
	return g
## By how much these noises, [place, loudness, ..], fill the serpent gauge faster: what the ground of each adds, weighted by loudness.
func stir(noises: Array) -> float:
	var sum := 0.0; var loud := 0.0
	for n in noises: sum += n[1] * maxf(1.0, 1.0 + Data.FERTILE.ear * (s.spice.rich_soil(n[0]) - 1.0)); loud += n[1]
	return sum / loud if loud > 0.0 else 1.0
func second() -> void:
	var who: Part = s.parts.get("strongholds")
	held = []
	for e in Data.ERGS.size():
		var works: Part = s.parts.get("diggings"); var on: bool = (who != null and who.holds(e) or s.parts.has("keep") and s.parts.keep.holds(e)) and not (works != null and works.down(e))   # fields 4 to 7 have a keep besides
		s.spice.set_held(e, on)
		if on: held.append(e)
func state() -> Dictionary: return {held = held} if held else {}
