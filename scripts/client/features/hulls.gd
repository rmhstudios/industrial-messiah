extends Feature
## Harvesters and giants are solid for whoever walks: one goes round them, and one that rolls up pushes you aside.

const HIGH := 4.5        ## metres over the ground from which one is above a harvester
const TAIL := 18.5       ## metres behind the middle of the Behemoth where its stair begins, see the feature `village`
const IN := 0.4          ## metres its side is drawn in, for the plates of the tracks stand out from the hull

func round(p: Vector2, r: float) -> Vector2:
	var me := w.player; if me.on or me.vehicle or me.worm: return p
	for e: Dictionary in w.ents.view.values():
		if e.kind != "harvester" and e.kind != "wreck" or p.distance_squared_to(e.pos) > 2400.0 or not w.ents.grounded(e): continue
		var giant: bool = Data.GIANTS.has(e.sub); if me.pos.y > w.terrain.height(p.x, p.y) + (HIGH if not giant else 9.0): continue
		var h := Tracks.half(e.kind, e.sub) - Vector2(IN, IN); var f := Vector2(-sin(e.yaw), -cos(e.yaw)); var side := Vector2(-f.y, f.x); var d: Vector2 = p - e.pos; var l := Vector2(d.dot(side), d.dot(f))
		var back := TAIL if e.sub == "behemoth" else h.y; var o := out(l, h.x + r, h.y + r, back + r); if o != l: p = e.pos + side * o.x + f * o.y
	return p
## Out of a box by the shortest way. ahead and back: how far it reaches from the middle.
static func out(l: Vector2, wide: float, ahead: float, back: float) -> Vector2:
	if absf(l.x) >= wide or l.y >= ahead or l.y <= -back: return l
	var s := wide - absf(l.x); var a := ahead - l.y; var b := l.y + back
	if s <= a and s <= b: return Vector2(wide if l.x >= 0.0 else -wide, l.y)
	return Vector2(l.x, ahead if a <= b else -back)
