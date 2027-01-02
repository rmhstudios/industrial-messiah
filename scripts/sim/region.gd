class_name Region extends RefCounted
## What stands inside a frame of tiles, and what of it can go together. Only pure questions, for both sides.

## What stands at each tile of the frame and on its edges, walls on the border too: [what, x, y], counted from the corner. A building that reaches out over the far side does not count.
static func walk(fac: Factory, rect: Rect2i) -> Array:
	var l := []
	for y in rect.size.y + 1: for x in rect.size.x + 1:
		var t := rect.position + Vector2i(x, y); var here := []; var on := x < rect.size.x and y < rect.size.y
		if on: var b := fac.at(t); if b and b.pos == t and x + b.size <= rect.size.x and y + b.size <= rect.size.y: here.append(b)
		if on: here.append_array([fac.piece(t, 0), fac.piece(t, 1)])
		if y < rect.size.y: here.append(fac.piece(t, 2))
		if x < rect.size.x: here.append(fac.piece(t, 3))
		for b: Factory.B in here: if b: l.append([b, x, y])
	return l
## Everything wholly inside, walls on the border too, as for a tablet. `below`: ids from there on are left out, the host does not know them yet.
static func inside(fac: Factory, rect: Rect2i, below := 1 << 62) -> Array:
	return walk(fac, rect).map(func(q: Array): return q[0]).filter(func(b: Factory.B): return b.id < below)
## In the order in which they come down: what stands on floors, roofs, walls, floors.
static func order(l: Array) -> Array:
	var by := [[], [], [], []]; for b: Factory.B in l: by[{-1: 0, 1: 1, 2: 2, 0: 3}[Pattern.layer(b.type)]].append(b)
	return by[0] + by[1] + by[2] + by[3]
## What of it comes down, in that order: not what is farther than `far` from `from`, not what nobody takes down, nor a floor that still carries something, but also roofs beside it which only rested on its walls. may: what else has to be true of each.
static func clear(fac: Factory, rect: Rect2i, from: Vector2, far: float, below := 1 << 62, may := Callable()) -> Array:
	var l := inside(fac, rect, below).filter(func(b: Factory.B): return (not may.is_valid() or may.call(b)) and b.type not in ["hub", "hatch"] and b.center().distance_to(from) <= far and not b.data.get("stays", false) and not (b.type == "track" and fac.rails.over(b.pos.x, b.pos.y)))
	if fac.shell.is_empty(): return l
	var go := {}; for b in l: go[b] = true
	for r in _falling(fac, l): if r.id < below and not go.has(r): go[r] = true; l.append(r)
	return order(l.filter(func(b: Factory.B): return b.kind != "shell" or b.def.layer != 0 or _on(fac, b).all(func(o): return go.has(o))))
## What comes down with one press on `b`: it, and the roofs that rest on it. Nothing, if it cannot.
static func one(fac: Factory, b: Factory.B) -> Array:
	if b.type in ["hub", "hatch"] or fac.held(b) != "" or b.type == "track" and fac.rails.over(b.pos.x, b.pos.y): return []
	return [b] + _falling(fac, [b])
static func _on(fac: Factory, b: Factory.B) -> Array: return ([fac.at(b.pos), fac.piece(b.pos, 1)] + fac.edges(b.pos)).filter(func(o): return o != null)
## Roofs that nothing holds once the walls and roofs of `l` are gone.
static func _falling(fac: Factory, l: Array) -> Array:
	var off := {}; for b: Factory.B in l: if b.kind == "shell" and b.def.layer > 0: off[Factory.key(b.type, b.pos, b.rot)] = b
	if not off.values().any(func(b): return b.def.layer == 2): return []
	for k in off: fac.shell.erase(k)
	var r := fac.falling(); fac.shell.merge(off); return r
