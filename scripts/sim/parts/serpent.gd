class_name Serpent extends Part
## The crooked serpent: its waking, its fight and how it bows. Contract: docs/superpowers/plans/2026-12-30-32-crooked-serpent.md. Numbers in Data.SERPENT.

const D := Data.SERPENT
var act := ""                     ## what it does, a key of Data.SERPENT.acts. "": it sleeps
var since := 0.0                  ## seconds it has been doing that
var tamed := false                ## once in a garden, for everybody

## The middle of the deep it lies under: the one with the most open ground about it, the farther of two alike. The same on every machine.
static func bed(ter: Terrain) -> Vector2:
	var best := Vector2.ZERO; var most := -1.0
	for d: Vector2 in ter.deeps:
		var n := d.length() * 0.0001; for i in 96: var q := d + Vector2.from_angle(i * 2.4) * sqrt(i / 96.0) * 130.0; n += float(not ter.is_rock(q.x, q.y))
		if n > most: most = n; best = d
	return best
## A blow of somebody: `part` is where their machine saw it land, "head", "body" or "back" where it swims, "coal" beside its coals. -> did it do anything.
func struck(_p: Sim.P, _weapon: String, _blow: int, _part: String, _dashed: bool) -> bool: return false
