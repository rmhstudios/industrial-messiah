class_name Dive
## A stream drawn across something goes under it by itself: which tiles of a line become the two ends of a burrow. Only the line is changed, nothing
## is laid here. A row of the line that is a burrow has its tier as a third value, see "line" in `Sim._request`.

const BEFORE := "No room for a burrow in front of it"; const BEHIND := "No room to come up behind it"; const LONG := "Too wide for a burrow: %d tiles at most" % (Factory.SPAN - 1); const OTHER := "It would join another burrow"

## `path` as Player draws it, [tile, turn] each. Gives {path, under: the tiles it passes below, as [tile, turn], why}. With a `why`, or where nothing is in the
## way, `path` is as it was. "" together with something in the way: the line ends before it could come up again.
static func plan(fac: Factory, type: String, path: Array, grade: int) -> Dictionary:
	var no := func(why: String) -> Dictionary: return {path = path, under = [], why = why}
	var r := []; var under := []; var i := 0; var n := path.size()
	while i < n:
		var past := _along(fac, path, i); if past > i: i = past; continue   # over a burrow of this very line: it stays, and the stream goes on behind it
		if not _shut(fac, type, path[i]): r.append(path[i]); i += 1; continue
		if i == 0: return no.call("")
		var from: Array = path[i - 1]; var way: int = from[1]
		if r.is_empty() or r[-1] != from or not _free(fac, from[0]): return no.call(BEFORE)
		var last := Factory.near_burrow(fac, from[0], way, -1); if last and not Factory.comes_up(fac, last): return no.call(OTHER)
		var up := -1; var j := i
		while j < n and up < 0:
			if path[j - 1][1] != way: return no.call(BEHIND)
			if j - i + 1 > Factory.SPAN: return no.call(LONG)
			var b := fac.at(path[j][0]); if b and b.kind == "tunnel" and b.rot == way: return no.call(OTHER)
			if path[j][1] == way and _free(fac, path[j][0]) and (j == n - 1 or not _shut(fac, type, path[j + 1])): up = j
			j += 1
		if up < 0: return no.call(BEHIND if path[-1][1] != way else "")
		r[-1] = [from[0], way, grade]; under.append_array(path.slice(i, up)); r.append([path[up][0], way, grade]); i = up + 1
	return {path = r if r else path, under = under, why = ""}
## Behind a burrow that runs the way of the line: where it goes on. The same number if there is none.
static func _along(fac: Factory, path: Array, i: int) -> int:
	var b := fac.at(path[i][0]); if b == null or b.kind != "tunnel" or b.rot != path[i][1]: return i
	var up := null if Factory.comes_up(fac, b) else Factory.near_burrow(fac, b.pos, b.rot, 1); if up == null: return i + 1
	var k := absi(up.pos.x - b.pos.x) + absi(up.pos.y - b.pos.y); return i + k + 1 if i + k < path.size() and path[i + k][0] == up.pos else i + 1
## No stream can be laid through there. Partings and eyes stay as they are, and the line goes on behind them.
static func _shut(fac: Factory, type: String, q: Array) -> bool:
	var b := fac.at(q[0]); if b == null: return fac.can_place(type, q[0]) != ""
	return b.rot != q[1] if b.kind in ["belt", "tunnel"] else not b.kind in ["splitter", "sorter"]
static func _free(fac: Factory, t: Vector2i) -> bool: return fac.at(t) == null and fac.can_place("tunnel", t) == ""
## The first tier that lets as much through as the stream does, or the highest that this crew knows.
static func tier(type: String, techs: Variant) -> int:
	var r := 1; for t in range(2, Tiers.count("tunnel") + 1): if Tiers.row("tunnel", r).speed < Data.BUILDINGS[type].speed and Tiers.known("tunnel", t, techs): r = t
	return r
